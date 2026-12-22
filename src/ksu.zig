const std = @import("std");
const linux = std.os.linux;
const sys = @import("sys.zig");
const config = @import("config.zig");

pub var preloaded: bool = false;

fn moduleLive() bool {
    const data = sys.readFileAlloc("/proc/modules") orelse return false;
    defer sys.allocator.free(data);
    var lines = std.mem.splitScalar(u8, data, '\n');
    while (lines.next()) |line| {
        if (std.mem.startsWith(u8, line, "kernelsu ") or
            std.mem.startsWith(u8, line, "kernelsu_lkm ") or
            std.mem.startsWith(u8, line, "maplesu_vr ")) return true;
    }
    return false;
}

fn setKsuLabel(path: [*:0]const u8) bool {
    const label = "u:object_r:ksu_file:s0";
    if (sys.c.lsetxattr(path, "security.selinux", label.ptr, label.len + 1, 0) != 0) {
        sys.log("[!] ksu: relabel {s} failed: errno={d}\n", .{ std.mem.span(path), sys.errno() });
        return false;
    }
    return true;
}

fn fileSize(path: [*:0]const u8) i64 {
    return sys.fileSize(path);
}

fn filesEqual(a: [*:0]const u8, b: [*:0]const u8) bool {
    const sa = fileSize(a);
    if (sa <= 0 or sa != fileSize(b)) return false;
    const da = sys.readFileAlloc(a) orelse return false;
    defer sys.allocator.free(da);
    const db = sys.readFileAlloc(b) orelse return false;
    defer sys.allocator.free(db);
    return std.mem.eql(u8, da, db);
}

fn managerSwitchBlocked(staged: [*:0]const u8) bool {
    if (!moduleLive() or staged[0] == 0) return false;
    if (fileSize(staged) <= 0 or fileSize("/data/adb/ksud") <= 0) return false;
    if (filesEqual(staged, "/data/adb/ksud")) return false;
    sys.log("[-] ksu: live KernelSU userspace differs from selected manager; full reboot required before switching managers\n", .{});
    return true;
}

fn replaceFile(src: [*:0]const u8, dst: [*:0]const u8, mode: c_uint) bool {
    var tmp_buf: [512]u8 = undefined;
    const tmp = std.mem.printSentinel(&tmp_buf, "{s}.new", .{std.mem.span(dst)}, 0) catch return false;
    _ = sys.c.unlink(tmp);
    if (!sys.copyFile(src, tmp, mode)) {
        _ = sys.c.unlink(tmp);
        return false;
    }
    if (sys.c.rename(tmp, dst) != 0) {
        _ = sys.c.unlink(tmp);
        return false;
    }
    return true;
}

fn ensureKsud(staged: [*:0]const u8) bool {
    if (staged[0] != 0 and fileSize(staged) > 0) {
        if (!replaceFile(staged, "/data/adb/ksud", 0o755)) {
            sys.log("[-] ksu: cannot copy staged ksud (errno={d})\n", .{sys.errno()});
            return false;
        }
        sys.log("[ksu] staged ksud {s} -> /data/adb/ksud (refreshed)\n", .{std.mem.span(staged)});
        return setKsuLabel("/data/adb/ksud");
    }
    if (fileSize("/data/adb/ksud") > 0) {
        _ = setKsuLabel("/data/adb/ksud");
        return true;
    }
    sys.log("[-] ksu: no staged ksud and no /data/adb/ksud\n", .{});
    return false;
}

fn ensureKsuDir(path: [*:0]const u8) void {
    var link_buf: [256]u8 = undefined;
    var is_bad = false;
    if (sys.c.readlink(path, &link_buf, link_buf.len) >= 0) {
        is_bad = true;
    } else {
        const dfd = sys.c.open(path, sys.O_RDONLY | sys.O_DIRECTORY | sys.O_CLOEXEC, 0);
        if (dfd >= 0) {
            _ = sys.c.close(dfd);
        } else if (sys.errno() == sys.ENOTDIR or sys.errno() == sys.ENOENT) {
            if (sys.errno() == sys.ENOTDIR) is_bad = true;
        }
    }
    if (is_bad) {
        var bak_buf: [256]u8 = undefined;
        const bak = std.mem.printSentinel(&bak_buf, "{s}.bak", .{std.mem.span(path)}, 0) catch null;
        if (bak) |b| {
            if (sys.c.rename(path, b) == 0) {
                sys.log("[ksu] moved non-directory {s} -> {s}\n", .{ std.mem.span(path), b });
            } else if (sys.c.unlink(path) == 0) {
                sys.log("[ksu] removed non-directory {s}\n", .{std.mem.span(path)});
            }
        }
    }
    if (sys.c.mkdir(path, 0o700) != 0 and sys.errno() != sys.EEXIST) {
        sys.log("[!] ksu: mkdir {s} errno={d}\n", .{ std.mem.span(path), sys.errno() });
    }
}

fn runCapture(argv: []const [*:0]const u8, out: []u8, timeout_ms: i64) i32 {
    if (out.len > 0) out[0] = 0;
    var pfd: [2]c_int = undefined;
    if (sys.c.pipe(&pfd) != 0) return -1;
    const p = sys.c.fork();
    if (p < 0) {
        _ = sys.c.close(pfd[0]);
        _ = sys.c.close(pfd[1]);
        return -1;
    }
    if (p == 0) {
        _ = sys.c.dup2(pfd[1], 1);
        _ = sys.c.dup2(pfd[1], 2);
        _ = sys.c.close(pfd[0]);
        _ = sys.c.close(pfd[1]);
        _ = sys.execvZ(argv[0], argv);
        sys.c._exit(127);
    }
    _ = sys.c.close(pfd[1]);
    var used: usize = 0;
    var timed_out = false;
    const deadline = sys.nowMs() + timeout_ms;
    while (out.len > 1 and used + 1 < out.len) {
        const left = deadline - sys.nowMs();
        if (left <= 0) {
            timed_out = true;
            break;
        }
        var pf = sys.PollFd{ .fd = pfd[0], .events = sys.POLLIN, .revents = 0 };
        const pr = sys.c.poll(&pf, 1, @intCast(@min(left, 1000)));
        if (pr <= 0) continue;
        const n = sys.c.read(pfd[0], out.ptr + used, out.len - used - 1);
        if (n <= 0) break;
        used += @intCast(n);
    }
    _ = sys.c.close(pfd[0]);
    if (timed_out) _ = sys.c.kill(p, sys.SIGKILL);
    var st: c_int = 0;
    _ = sys.c.waitpid(p, &st, 0);
    out[used] = 0;
    if (timed_out) return -1;
    const exited = (st & 0x7f) == 0;
    const code = (st >> 8) & 0xff;
    return if (exited and code == 0) 0 else -1;
}

fn grantRoot() bool {
    var fd: c_int = -1;
    const raw = linux.syscall4(.reboot, config.KSU_MAGIC1, config.KSU_MAGIC2, 0, @intFromPtr(&fd));
    const d = sys.decodeSys(raw);
    sys.log("[ksu] GRANT_ROOT fd: rc={d} errno={d} fd={d}\n", .{ d.rc, d.err, fd });
    if (d.err != 0 or fd < 0) return false;
    sys.setErrno(0);
    const g = sys.c.ioctl(fd, config.KSU_IOCTL_GRANT_ROOT, 0);
    const e = sys.errno();
    _ = sys.c.close(fd);
    sys.log("[ksu] GRANT_ROOT ioctl: rc={d} errno={d}\n", .{ g, e });
    return g == 0;
}

fn installUserspace(staged_ksud: [*:0]const u8) i32 {
    var fails: i32 = 0;
    _ = sys.c.mkdir("/data/adb", 0o700);
    ensureKsuDir("/data/adb/ksu");
    ensureKsuDir("/data/adb/ksu/bin");
    _ = sys.c.mkdir("/data/adb/modules", 0o700);
    if (!ensureKsud(staged_ksud)) return -1;
    _ = sys.c.chmod("/data/adb/ksud", 0o755);
    _ = sys.c.unlink("/data/adb/ksu/bin/su");
    _ = sys.c.unlink("/data/adb/ksu/bin/ksud");
    _ = sys.c.symlink("/data/adb/ksud", "/data/adb/ksu/bin/su");
    _ = sys.c.symlink("/data/adb/ksud", "/data/adb/ksu/bin/ksud");

    var out: [1024]u8 = undefined;
    sys.log("[ksu] stage: /data/adb/ksud install\n", .{});
    const argv = [_][*:0]const u8{ "/data/adb/ksud", "install" };
    if (runCapture(&argv, &out, 60000) != 0) {
        sys.log("[!] ksu: install rc!=0: {s}\n", .{std.mem.sliceTo(&out, 0)});
        fails += 1;
    }
    if (!grantRoot()) sys.log("[!] ksu: GRANT_ROOT failed\n", .{});
    return fails;
}

fn readSelfContext(out: *[128]u8) []const u8 {
    const n = sys.readFileInto("/proc/self/attr/current", out) orelse return out[0..0];
    var len = n;
    while (len > 0 and (out[len - 1] == '\n' or out[len - 1] == 0)) len -= 1;
    return out[0..len];
}

pub fn bootInline(slide: u64, ko_path: [*:0]const u8, ksud_path: [*:0]const u8) i32 {
    if (managerSwitchBlocked(ksud_path)) return -1;
    sys.log("[ksu] inline uid={d} euid={d} slide=0x{x} ko={s} ksud={s} enforce={d}\n", .{
        sys.c.getuid(),                                       sys.c.geteuid(), slide, std.mem.span(ko_path), std.mem.span(ksud_path),
        sys.readIntFile("/sys/fs/selinux/enforce") orelse -1,
    });
    _ = sys.c.fsync(1);

    if (!preloaded and !moduleLive()) {
        const fd = sys.c.open(ko_path, sys.O_RDONLY | sys.O_CLOEXEC, 0);
        if (fd < 0) {
            sys.log("[-] ksu: open patched ko errno={d}\n", .{sys.errno()});
            _ = sys.writeTextFile("/sys/fs/selinux/enforce", "1");
            return -1;
        }
        const raw = linux.syscall3(.finit_module, @intCast(fd), @intFromPtr("allow_shell=1"), 0);
        const d = sys.decodeSys(raw);
        _ = sys.c.close(fd);
        sys.log("[ksu] finit_module={d} errno={d}\n", .{ d.rc, d.err });
        _ = sys.c.fsync(1);
        if (d.err != 0) {
            _ = sys.writeTextFile("/sys/fs/selinux/enforce", "1");
            sys.log("[ksu] enforcing restored: {d}\n", .{sys.readIntFile("/sys/fs/selinux/enforce") orelse -1});
            return -1;
        }
        var dom_buf: [128]u8 = undefined;
        const dom = readSelfContext(&dom_buf);
        if (std.mem.indexOf(u8, dom, ":ksu:") != null) {
            _ = sys.writeTextFile("/sys/fs/selinux/enforce", "1");
            sys.log("[ksu] enforcing restored after finit_module: {d}\n", .{sys.readIntFile("/sys/fs/selinux/enforce") orelse -1});
        } else {
            sys.log("[ksu] caller domain={s} not ksu; keeping permissive for userspace install\n", .{dom});
        }
    } else {
        sys.log("[ksu] kernelsu already live{s}, skipping finit_module\n", .{if (preloaded) " (module_load grant)" else ""});
        _ = sys.writeTextFile("/sys/fs/selinux/enforce", "1");
    }
    sys.log("[ksu] module live\n", .{});
    const fails = installUserspace(ksud_path);
    _ = sys.writeTextFile("/sys/fs/selinux/enforce", "1");
    sys.log("[ksu] userspace failures={d} module={d} enforce={d}\n", .{
        fails,                                                @as(i32, if (moduleLive()) 1 else 0),
        sys.readIntFile("/sys/fs/selinux/enforce") orelse -1,
    });
    return if (fails == 0) 0 else -1;
}

pub fn childStage() void {
    var cb: [256]u8 = undefined;
    const n = sys.readFileInto(config.CFG_PATH, &cb) orelse {
        sys.log("[-] ksu: cfg missing\n", .{});
        return;
    };
    sys.unlink(config.CFG_PATH);
    const s = std.mem.trim(u8, cb[0..n], " \t\r\n");
    var it = std.mem.tokenizeAny(u8, s, " \t");
    const mode = it.next() orelse {
        sys.log("[-] ksu: cfg mode missing\n", .{});
        return;
    };
    const slide_s = it.next() orelse {
        sys.log("[-] ksu: cfg slide missing\n", .{});
        return;
    };
    const ko_s = it.next() orelse {
        sys.log("[-] ksu: cfg ko path missing\n", .{});
        return;
    };
    const ksud_s = it.next() orelse {
        sys.log("[-] ksu: cfg ksud path missing\n", .{});
        return;
    };
    const slide = std.fmt.parseInt(u64, slide_s, 0) catch {
        sys.log("[-] ksu: bad cfg slide {s}\n", .{slide_s});
        return;
    };

    var ko_buf: [256]u8 = undefined;
    var ks_buf: [256]u8 = undefined;
    const ko = std.mem.printSentinel(&ko_buf, "{s}", .{ko_s}, 0) catch return;
    const ks = std.mem.printSentinel(&ks_buf, "{s}", .{ksud_s}, 0) catch return;
    sys.log("KSU mode={s} slide=0x{x}\n", .{ mode, slide });
    _ = sys.c.fsync(1);
    const rc = bootInline(slide, ko, ks);
    sys.log("KSU_DONE rc={d}\n", .{rc});
    _ = sys.c.fsync(1);
}
