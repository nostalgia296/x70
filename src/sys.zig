const std = @import("std");
const linux = std.os.linux;

pub const allocator = std.heap.c_allocator;

pub const O_RDONLY: c_int = 0;
pub const O_WRONLY: c_int = 1;
pub const O_RDWR: c_int = 2;
pub const O_CREAT: c_int = 0o100;
pub const O_TRUNC: c_int = 0o1000;
pub const O_NONBLOCK: c_int = 0o4000;
pub const O_DIRECTORY: c_int = 0o40000;
pub const O_CLOEXEC: c_int = 0o2000000;

pub const SEEK_SET: c_int = 0;
pub const SEEK_END: c_int = 2;

pub const F_DUPFD: c_int = 0;

pub const AF_UNIX: c_int = 1;
pub const SOCK_STREAM: c_int = 1;
pub const SOL_SOCKET: c_int = 1;
pub const SO_SNDBUF: c_int = 7;
pub const SO_RCVBUF: c_int = 8;
pub const MSG_DONTWAIT: c_int = 0x40;
pub const POLLIN: i16 = 0x001;
pub const WNOHANG: c_int = 1;
pub const SIGKILL: c_int = 9;
pub const CLOCK_MONOTONIC: c_int = 1;

pub const EPERM: c_int = 1;
pub const ENOENT: c_int = 2;
pub const EINTR: c_int = 4;
pub const EAGAIN: c_int = 11;
pub const ENOMEM: c_int = 12;
pub const EACCES: c_int = 13;
pub const EEXIST: c_int = 17;
pub const ENOTDIR: c_int = 20;
pub const EINVAL: c_int = 22;
pub const EKEYREJECTED: c_int = 129;

pub const Timespec = extern struct {
    sec: i64,
    nsec: i64,
};

pub const PollFd = extern struct {
    fd: c_int,
    events: i16,
    revents: i16,
};

pub const Utsname = extern struct {
    sysname: [65]u8,
    nodename: [65]u8,
    release: [65]u8,
    version: [65]u8,
    machine: [65]u8,
    domainname: [65]u8,
};

pub const CpuMask = [16]u64;

pub const c = struct {
    pub extern "c" fn open(path: [*:0]const u8, flags: c_int, mode: c_uint) c_int;
    pub extern "c" fn read(fd: c_int, buf: [*]u8, n: usize) isize;
    pub extern "c" fn write(fd: c_int, buf: [*]const u8, n: usize) isize;
    pub extern "c" fn close(fd: c_int) c_int;
    pub extern "c" fn lseek(fd: c_int, off: i64, whence: c_int) i64;
    pub extern "c" fn unlink(path: [*:0]const u8) c_int;
    pub extern "c" fn rename(old: [*:0]const u8, new: [*:0]const u8) c_int;
    pub extern "c" fn mkdir(path: [*:0]const u8, mode: c_uint) c_int;
    pub extern "c" fn chmod(path: [*:0]const u8, mode: c_uint) c_int;
    pub extern "c" fn fchmod(fd: c_int, mode: c_uint) c_int;
    pub extern "c" fn symlink(target: [*:0]const u8, linkpath: [*:0]const u8) c_int;
    pub extern "c" fn readlink(path: [*:0]const u8, buf: [*]u8, size: usize) isize;
    pub extern "c" fn access(path: [*:0]const u8, mode: c_int) c_int;
    pub extern "c" fn getuid() u32;
    pub extern "c" fn geteuid() u32;
    pub extern "c" fn getgid() u32;
    pub extern "c" fn getpid() c_int;
    pub extern "c" fn fork() c_int;
    pub extern "c" fn _exit(code: c_int) noreturn;
    pub extern "c" fn execv(path: [*:0]const u8, argv: [*:null]const ?[*:0]const u8) c_int;
    pub extern "c" fn waitpid(pid: c_int, status: ?*c_int, options: c_int) c_int;
    pub extern "c" fn kill(pid: c_int, sig: c_int) c_int;
    pub extern "c" fn pipe(fds: *[2]c_int) c_int;
    pub extern "c" fn dup2(old: c_int, new: c_int) c_int;
    pub extern "c" fn fcntl(fd: c_int, cmd: c_int, arg: c_int) c_int;
    pub extern "c" fn socketpair(domain: c_int, typ: c_int, protocol: c_int, sv: *[2]c_int) c_int;
    pub extern "c" fn setsockopt(fd: c_int, level: c_int, opt: c_int, val: *const anyopaque, len: c_uint) c_int;
    pub extern "c" fn recv(fd: c_int, buf: [*]u8, len: usize, flags: c_int) isize;
    pub extern "c" fn ioctl(fd: c_int, req: c_ulong, arg: c_ulong) c_int;
    pub extern "c" fn clock_gettime(clk: c_int, ts: *Timespec) c_int;
    pub extern "c" fn nanosleep(req: *const Timespec, rem: ?*Timespec) c_int;
    pub extern "c" fn uname(buf: *Utsname) c_int;
    pub extern "c" fn getenv(name: [*:0]const u8) ?[*:0]u8;
    pub extern "c" fn setenv(name: [*:0]const u8, value: [*:0]const u8, overwrite: c_int) c_int;
    pub extern "c" fn poll(fds: *PollFd, nfds: c_ulong, timeout: c_int) c_int;
    pub extern "c" fn lsetxattr(path: [*:0]const u8, name: [*:0]const u8, value: *const anyopaque, size: usize, flags: c_int) c_int;
    pub extern "c" fn fsync(fd: c_int) c_int;
};

pub fn errno() c_int {
    return std.c._errno().*;
}

pub fn setErrno(v: c_int) void {
    std.c._errno().* = v;
}

pub fn log(comptime fmt: []const u8, args: anytype) void {
    var buf: [4096]u8 = undefined;
    const s = std.fmt.bufPrint(&buf, fmt, args) catch return;
    _ = writeAll(1, s);
}

pub fn writeAll(fd: c_int, data: []const u8) bool {
    var off: usize = 0;
    while (off < data.len) {
        const n = c.write(fd, data.ptr + off, data.len - off);
        if (n < 0) {
            if (errno() == EINTR) continue;
            return false;
        }
        if (n == 0) return false;
        off += @intCast(n);
    }
    return true;
}

pub fn readFull(fd: c_int, buf: []u8) bool {
    var off: usize = 0;
    while (off < buf.len) {
        const n = c.read(fd, buf.ptr + off, buf.len - off);
        if (n < 0) {
            if (errno() == EINTR) continue;
            return false;
        }
        if (n == 0) return false;
        off += @intCast(n);
    }
    return true;
}

pub fn readFullTo(fd: c_int, buf: []u8, timeout_ms: c_int) bool {
    var off: usize = 0;
    while (off < buf.len) {
        var pfd = PollFd{ .fd = fd, .events = POLLIN, .revents = 0 };
        const pr = c.poll(&pfd, 1, timeout_ms);
        if (pr <= 0) return false;
        const n = c.read(fd, buf.ptr + off, buf.len - off);
        if (n < 0) {
            const e = errno();
            if (e == EINTR or e == EAGAIN) continue;
            return false;
        }
        if (n == 0) return false;
        off += @intCast(n);
    }
    return true;
}

pub fn sleepMs(ms: i64) void {
    if (ms <= 0) return;
    var req = Timespec{
        .sec = @divTrunc(ms, 1000),
        .nsec = @rem(ms, 1000) * 1_000_000,
    };
    var rem: Timespec = undefined;
    while (c.nanosleep(&req, &rem) != 0 and errno() == EINTR) {
        req = rem;
    }
}

pub fn nowMs() i64 {
    var ts: Timespec = undefined;
    if (c.clock_gettime(CLOCK_MONOTONIC, &ts) != 0) return 0;
    return ts.sec * 1000 + @divTrunc(ts.nsec, 1_000_000);
}

pub fn readFileInto(path: [*:0]const u8, buf: []u8) ?usize {
    const fd = c.open(path, O_RDONLY | O_CLOEXEC, 0);
    if (fd < 0) return null;
    defer _ = c.close(fd);
    var total: usize = 0;
    while (total < buf.len) {
        const n = c.read(fd, buf.ptr + total, buf.len - total);
        if (n < 0) {
            if (errno() == EINTR) continue;
            return null;
        }
        if (n == 0) break;
        total += @intCast(n);
    }
    return total;
}

pub fn readFileAlloc(path: [*:0]const u8) ?[]u8 {
    const fd = c.open(path, O_RDONLY | O_CLOEXEC, 0);
    if (fd < 0) return null;
    defer _ = c.close(fd);

    var list: std.ArrayList(u8) = .empty;
    var tmp: [65536]u8 = undefined;
    while (true) {
        const n = c.read(fd, &tmp, tmp.len);
        if (n < 0) {
            if (errno() == EINTR) continue;
            list.deinit(allocator);
            return null;
        }
        if (n == 0) break;
        list.appendSlice(allocator, tmp[0..@intCast(n)]) catch {
            list.deinit(allocator);
            return null;
        };
    }
    return list.toOwnedSlice(allocator) catch {
        list.deinit(allocator);
        return null;
    };
}

pub fn fileSize(path: [*:0]const u8) i64 {
    const fd = c.open(path, O_RDONLY | O_CLOEXEC, 0);
    if (fd < 0) return -1;
    defer _ = c.close(fd);
    return c.lseek(fd, 0, SEEK_END);
}

pub fn writeAllFile(path: [*:0]const u8, data: []const u8, mode: c_uint) bool {
    const fd = c.open(path, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, mode);
    if (fd < 0) return false;
    defer _ = c.close(fd);
    if (!writeAll(fd, data)) return false;
    return c.fchmod(fd, mode) == 0;
}

pub fn copyFile(src: [*:0]const u8, dst: [*:0]const u8, mode: c_uint) bool {
    const in = c.open(src, O_RDONLY | O_CLOEXEC, 0);
    if (in < 0) return false;
    defer _ = c.close(in);
    const out = c.open(dst, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, mode);
    if (out < 0) return false;
    defer _ = c.close(out);
    var buf: [65536]u8 = undefined;
    while (true) {
        const n = c.read(in, &buf, buf.len);
        if (n < 0) {
            if (errno() == EINTR) continue;
            return false;
        }
        if (n == 0) break;
        if (!writeAll(out, buf[0..@intCast(n)])) return false;
    }
    return c.fchmod(out, mode) == 0;
}

pub fn readIntFile(path: [*:0]const u8) ?i64 {
    var buf: [64]u8 = undefined;
    const n = readFileInto(path, &buf) orelse return null;
    const s = std.mem.trim(u8, buf[0..n], " \t\r\n");
    return std.fmt.parseInt(i64, s, 10) catch null;
}

pub fn writeTextFile(path: [*:0]const u8, s: []const u8) bool {
    const fd = c.open(path, O_WRONLY | O_CLOEXEC, 0);
    if (fd < 0) return false;
    defer _ = c.close(fd);
    return writeAll(fd, s);
}

pub fn unlink(path: [*:0]const u8) void {
    _ = c.unlink(path);
}

pub fn listDirPrefix(path: [*:0]const u8, prefix: []const u8, names: [][32]u8, lens: []usize) usize {
    const fd = c.open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC, 0);
    if (fd < 0) return 0;
    defer _ = c.close(fd);

    var buf: [8192]u8 = undefined;
    var count: usize = 0;
    while (true) {
        const raw = linux.syscall3(.getdents64, @intCast(fd), @intFromPtr(&buf), buf.len);
        const n: isize = @bitCast(raw);
        if (n <= 0) break;
        var pos: usize = 0;
        const total: usize = @intCast(n);
        while (pos + 19 <= total) {
            const reclen = std.mem.readInt(u16, buf[pos + 16 ..][0..2], .little);
            if (reclen < 19 or pos + reclen > total) break;
            const name_bytes = buf[pos + 19 .. pos + reclen];
            const name = name_bytes[0 .. std.mem.indexOfScalar(u8, name_bytes, 0) orelse name_bytes.len];
            if (std.mem.startsWith(u8, name, prefix) and count < names.len and name.len < 32) {
                @memcpy(names[count][0..name.len], name);
                lens[count] = name.len;
                count += 1;
            }
            pos += reclen;
        }
    }
    return count;
}

pub fn decodeSys(raw: usize) struct { rc: i64, err: c_int } {
    const signed: i64 = @bitCast(raw);
    if (signed < 0 and signed >= -4095) {
        return .{ .rc = -1, .err = @intCast(-signed) };
    }
    return .{ .rc = signed, .err = 0 };
}

pub fn schedSetAffinity(pid: c_int, mask: *const CpuMask) bool {
    const r = linux.syscall3(.sched_setaffinity, @intCast(pid), @sizeOf(CpuMask), @intFromPtr(mask));
    return decodeSys(r).err == 0;
}

pub fn schedGetAffinity(pid: c_int, mask: *CpuMask) bool {
    const r = linux.syscall3(.sched_getaffinity, @intCast(pid), @sizeOf(CpuMask), @intFromPtr(mask));
    return decodeSys(r).err == 0;
}

pub fn schedGetCpu() u32 {
    var cpu: u32 = 0;
    _ = linux.syscall3(.getcpu, @intFromPtr(&cpu), 0, 0);
    return cpu;
}

pub fn setSingleCpu(cpu: u32) bool {
    var mask: CpuMask = std.mem.zeroes(CpuMask);
    if (cpu >= 1024) return false;
    mask[cpu / 64] |= @as(u64, 1) << @intCast(cpu % 64);
    return schedSetAffinity(0, &mask);
}

const Sigevent = extern struct {
    value: usize,
    signo: c_int,
    notify: c_int,
    pad: [48]u8,
};

pub fn timerKick() c_int {
    var sev = std.mem.zeroes(Sigevent);
    sev.notify = 1; // SIGEV_NONE
    var tid: u64 = 0;
    const r = linux.syscall3(.timer_create, CLOCK_MONOTONIC, @intFromPtr(&sev), @intFromPtr(&tid));
    const d = decodeSys(r);
    if (d.err != 0) return d.err;
    _ = linux.syscall1(.timer_delete, @intCast(tid));
    return 0;
}

pub fn kernelRelease(out: *[128]u8) []const u8 {
    var u: Utsname = undefined;
    if (c.uname(&u) != 0) return out[0..0];
    const raw = u.release[0 .. std.mem.indexOfScalar(u8, &u.release, 0) orelse u.release.len];
    const n = @min(raw.len, out.len);
    @memcpy(out[0..n], raw[0..n]);
    return out[0..n];
}

pub fn execvZ(path: [*:0]const u8, argv: []const [*:0]const u8) c_int {
    var buf: [16]?[*:0]const u8 = undefined;
    if (argv.len + 1 > buf.len) return -1;
    for (argv, 0..) |a, i| buf[i] = a;
    buf[argv.len] = null;
    return c.execv(path, @ptrCast(&buf));
}

pub fn sleepUs(us: i64) void {
    if (us <= 0) return;
    var req = Timespec{
        .sec = @divTrunc(us, 1_000_000),
        .nsec = @rem(us, 1_000_000) * 1000,
    };
    var rem: Timespec = undefined;
    while (c.nanosleep(&req, &rem) != 0 and errno() == EINTR) {
        req = rem;
    }
}
