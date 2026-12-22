pub const AvcReply = extern struct {
    nodes: [16]u64,
    last: u64,
    n: u32,
    open_ok: u32,
    oerr: u32,
    fsuid: u32,
    wok: u32,
    werr: u32,
    enf0: u32,
    probe: u32,
};

pub const ModuleReply = extern struct {
    rc: i64,
    err: u32,
    open_ok: u32,
    n: u32,
    last: u64,
    nodes: [16]u64,
};
