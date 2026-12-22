const std = @import("std");
const sys = @import("sys.zig");

const SHT_NOBITS: u32 = 8;
const SHN_ABS: u16 = 0xFFF1;
const ELF_SHDR_SIZE: u64 = 64;
const ELF_SYM_SIZE: u64 = 24;

const Section = struct {
    name_off: u32,
    type: u32,
    flags: u64,
    addr: u64,
    off: u64,
    size: u64,
    link: u32,
    info: u32,
    alignment: u64,
    entsize: u64,
};

const ElfFile = struct {
    data: []u8,
    sections: []Section,
    shoff: u64,
    shentsize: u16,
    shnum: u16,
    shstr_off: u64,
    shstr_size: usize,

    fn deinit(self: *ElfFile) void {
        sys.allocator.free(self.sections);
    }

    fn secName(self: *const ElfFile, s: *const Section) ?[]const u8 {
        if (s.name_off >= self.shstr_size) return null;
        const blob = self.data[self.shstr_off + s.name_off .. self.shstr_off + self.shstr_size];
        const n = std.mem.indexOfScalar(u8, blob, 0) orelse return null;
        return blob[0..n];
    }

    fn find(self: *const ElfFile, name: []const u8) ?usize {
        var i: usize = 0;
        while (i < self.sections.len) : (i += 1) {
            if (self.secName(&self.sections[i])) |n| {
                if (std.mem.eql(u8, n, name)) return i;
            }
        }
        return null;
    }
};

fn rd16(b: []const u8, o: usize) u16 {
    return std.mem.readInt(u16, b[o..][0..2], .little);
}

fn rd32(b: []const u8, o: usize) u32 {
    return std.mem.readInt(u32, b[o..][0..4], .little);
}

fn rd64(b: []const u8, o: usize) u64 {
    return std.mem.readInt(u64, b[o..][0..8], .little);
}

fn wr16(b: []u8, o: usize, v: u16) void {
    std.mem.writeInt(u16, b[o..][0..2], v, .little);
}

fn wr64(b: []u8, o: usize, v: u64) void {
    std.mem.writeInt(u64, b[o..][0..8], v, .little);
}

fn rangeOk(len: usize, off: u64, size: u64) bool {
    return off <= len and size <= len - off;
}

fn strAt(blob: []const u8, off: u32) ?[]const u8 {
    if (off >= blob.len) return null;
    const rest = blob[off..];
    const n = std.mem.indexOfScalar(u8, rest, 0) orelse return null;
    return rest[0..n];
}

fn parseElf(data: []u8) !ElfFile {
    if (data.len < 64) return error.ElfTooSmall;
    if (data[0] != 0x7f or data[1] != 'E' or data[2] != 'L' or data[3] != 'F') return error.ElfMagic;
    if (data[4] != 2) return error.ElfNot64;
    if (data[5] != 1) return error.ElfNotLE;

    const shoff = rd64(data, 0x28);
    const shentsize = rd16(data, 0x3a);
    const shnum = rd16(data, 0x3c);
    const shstrndx = rd16(data, 0x3e);
    if (shentsize != ELF_SHDR_SIZE or shnum == 0 or shstrndx >= shnum) return error.ElfHeader;
    if (shoff > data.len or @as(u64, shnum) * shentsize > data.len - shoff) return error.ElfSections;

    const secs = try sys.allocator.alloc(Section, shnum);
    errdefer sys.allocator.free(secs);
    var i: usize = 0;
    while (i < shnum) : (i += 1) {
        const p: usize = @intCast(shoff + @as(u64, i) * shentsize);
        secs[i] = .{
            .name_off = rd32(data, p),
            .type = rd32(data, p + 4),
            .flags = rd64(data, p + 8),
            .addr = rd64(data, p + 16),
            .off = rd64(data, p + 24),
            .size = rd64(data, p + 32),
            .link = rd32(data, p + 40),
            .info = rd32(data, p + 44),
            .alignment = rd64(data, p + 48),
            .entsize = rd64(data, p + 56),
        };
        if (secs[i].type != SHT_NOBITS and !rangeOk(data.len, secs[i].off, secs[i].size)) return error.ElfSectionBounds;
    }
    const shstr = secs[shstrndx];
    if (shstr.type == SHT_NOBITS or !rangeOk(data.len, shstr.off, shstr.size)) return error.ElfShstr;
    return .{
        .data = data,
        .sections = secs,
        .shoff = shoff,
        .shentsize = shentsize,
        .shnum = shnum,
        .shstr_off = shstr.off,
        .shstr_size = @intCast(shstr.size),
    };
}

fn readData(path: [*:0]const u8) ![]u8 {
    return sys.readFileAlloc(path) orelse error.ReadFailed;
}

fn kmiMatches(data: []const u8, release: []const u8) bool {
    var kmi: usize = 0;
    var dots: usize = 0;
    var i: usize = 0;
    while (i < release.len) : (i += 1) {
        if (release[i] == '.') {
            dots += 1;
            if (dots == 2) {
                kmi = i + 1;
                break;
            }
        }
    }
    if (kmi < 3) return false;
    const needle = "vermagic=";
    var j: usize = 0;
    while (j + needle.len + kmi <= data.len) : (j += 1) {
        if (std.mem.eql(u8, data[j .. j + needle.len], needle)) {
            return std.mem.eql(u8, data[j + needle.len .. j + needle.len + kmi], release[0..kmi]);
        }
    }
    return false;
}

fn renameModule(data: []u8, new_name: []const u8) !void {
    if (new_name.len == 0 or new_name.len >= 56) return error.BadModuleName;
    var ef = try parseElf(data);
    defer ef.deinit();
    const idx = ef.find(".gnu.linkonce.this_module") orelse return error.NoThisModule;
    const sec = ef.sections[idx];
    if (sec.type == SHT_NOBITS or !rangeOk(data.len, sec.off, sec.size) or sec.size < 24 + 56) return error.ThisModuleBounds;
    const dst = data[@intCast(sec.off + 24)..@intCast(sec.off + 24 + 56)];
    @memset(dst, 0);
    @memcpy(dst[0..new_name.len], new_name);
}

fn patchSymbols(ef: *ElfFile, syms_path: [*:0]const u8, slide: u64, patched_out: *usize, missing_out: *usize) !void {
    const sym_idx = ef.find(".symtab") orelse return error.NoSymtab;
    const symtab = ef.sections[sym_idx];
    if (symtab.type == SHT_NOBITS or symtab.entsize != ELF_SYM_SIZE or symtab.link >= ef.shnum) return error.SymtabBad;
    const str_idx: usize = symtab.link;
    const strtab = ef.sections[str_idx];
    if (strtab.type == SHT_NOBITS or !rangeOk(ef.data.len, strtab.off, strtab.size)) return error.StrtabBad;

    const sym_count: usize = @intCast(symtab.size / ELF_SYM_SIZE);
    const str_blob = ef.data[@intCast(strtab.off)..@intCast(strtab.off + strtab.size)];

    const syms_data = sys.readFileAlloc(syms_path) orelse return error.SymsRead;
    defer sys.allocator.free(syms_data);

    var variant: i32 = 0;
    var variant0_count: usize = 0;
    var patched: usize = 0;
    var lines = std.mem.splitScalar(u8, syms_data, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0) continue;
        if (std.mem.startsWith(u8, line, "#variant ")) {
            variant = std.fmt.parseInt(i32, std.mem.trim(u8, line[9..], " \t"), 10) catch 0;
            continue;
        }
        if (line[0] == '#') continue;
        if (variant != 0) continue;

        var it = std.mem.tokenizeAny(u8, line, " \t");
        const name = it.next() orelse continue;
        const hex = it.next() orelse continue;
        const link = std.fmt.parseInt(u64, hex, 0) catch continue;
        variant0_count += 1;
        const addr = link +% slide;

        var i: usize = 1;
        while (i < sym_count) : (i += 1) {
            const e: usize = @intCast(symtab.off + @as(u64, i) * ELF_SYM_SIZE);
            if (rd16(ef.data, e + 6) != 0) continue;
            const name_off = rd32(ef.data, e);
            const sname = strAt(str_blob, name_off) orelse continue;
            if (!std.mem.eql(u8, sname, name)) continue;
            wr16(ef.data, e + 6, SHN_ABS);
            wr64(ef.data, e + 8, addr);
            patched += 1;
            break;
        }
    }
    if (variant0_count == 0) return error.SymsVariantMissing;

    var missing: usize = 0;
    var i: usize = 1;
    while (i < sym_count) : (i += 1) {
        const e: usize = @intCast(symtab.off + @as(u64, i) * ELF_SYM_SIZE);
        if (rd16(ef.data, e + 6) == 0 and rd32(ef.data, e) != 0) {
            const sname = strAt(str_blob, rd32(ef.data, e)) orelse "<bad-name>";
            sys.log("MISSING_SYM={s}\n", .{sname});
            missing += 1;
        }
    }
    patched_out.* = patched;
    missing_out.* = missing;
}

fn patchVermagic(ef: *ElfFile, magic: []const u8) !void {
    const idx = ef.find(".modinfo") orelse return error.NoModinfo;
    const sec = ef.sections[idx];
    if (sec.type == SHT_NOBITS or !rangeOk(ef.data.len, sec.off, sec.size)) return error.ModinfoBounds;

    const old_off: usize = @intCast(sec.off);
    const old_size: usize = @intCast(sec.size);
    const new_size = old_size + 10 + magic.len;
    const old_len = ef.data.len;

    const grown = try sys.allocator.alloc(u8, old_len + new_size);
    @memcpy(grown[0..old_len], ef.data);
    sys.allocator.free(ef.data);
    ef.data = grown;

    const new_off = old_len;
    const blob = grown[new_off .. new_off + new_size];
    @memcpy(blob[0..old_size], grown[old_off .. old_off + old_size]);
    var i: usize = 0;
    while (i + 9 <= old_size) : (i += 1) {
        if (std.mem.eql(u8, blob[i .. i + 9], "vermagic=")) {
            @memcpy(blob[i .. i + 9], "zermagic=");
        }
    }
    @memcpy(blob[old_size .. old_size + 9], "vermagic=");
    @memcpy(blob[old_size + 9 .. old_size + 9 + magic.len], magic);
    blob[old_size + 9 + magic.len] = 0;

    const hdr: usize = @intCast(ef.shoff + @as(u64, idx) * ef.shentsize);
    wr64(grown, hdr + 24, new_off);
    wr64(grown, hdr + 32, new_size);
}

fn writeAtomic(out_path: [*:0]const u8, data: []const u8) bool {
    var tmp_buf: [512]u8 = undefined;
    const tmp = std.mem.printSentinel(&tmp_buf, "{s}.tmp.{d}", .{ std.mem.span(out_path), sys.c.getpid() }, 0) catch return false;
    _ = sys.c.unlink(tmp);
    if (!sys.writeAllFile(tmp, data, 0o644)) {
        _ = sys.c.unlink(tmp);
        return false;
    }
    if (sys.c.rename(tmp, out_path) != 0) {
        _ = sys.c.unlink(tmp);
        return false;
    }
    return true;
}

pub fn patchKo(in_path: [*:0]const u8, out_path: [*:0]const u8, syms_path: [*:0]const u8, slide: u64, release: []const u8, rename_to: ?[]const u8) !void {
    const data = try readData(in_path);

    if (!kmiMatches(data, release)) {
        sys.log("[-] ko KMI does not match {s}\n", .{release});
        sys.allocator.free(data);
        return error.KmiMismatch;
    }
    if (rename_to) |name| {
        renameModule(data, name) catch |err| {
            sys.allocator.free(data);
            return err;
        };
    }

    var ef = parseElf(data) catch |err| {
        sys.allocator.free(data);
        return err;
    };
    var patched: usize = 0;
    var missing: usize = 0;
    patchSymbols(&ef, syms_path, slide, &patched, &missing) catch |err| {
        ef.deinit();
        sys.allocator.free(ef.data);
        return err;
    };
    if (missing != 0) {
        sys.log("[-] module patch has {d} missing symbols\n", .{missing});
        ef.deinit();
        sys.allocator.free(ef.data);
        return error.MissingSymbols;
    }

    var vbuf: [512]u8 = undefined;
    const vermagic = std.fmt.bufPrint(&vbuf, "{s} SMP preempt mod_unload modversions aarch64", .{release}) catch {
        ef.deinit();
        sys.allocator.free(ef.data);
        return error.BadRelease;
    };
    patchVermagic(&ef, vermagic) catch |err| {
        ef.deinit();
        sys.allocator.free(ef.data);
        return err;
    };
    const out_data = ef.data;
    ef.deinit();

    if (!writeAtomic(out_path, out_data)) {
        sys.allocator.free(out_data);
        return error.WriteFailed;
    }
    sys.log("PATCHED={d} MISSING={d} VERMAGIC={s}\n", .{ patched, missing, vermagic });
    sys.allocator.free(out_data);
}
