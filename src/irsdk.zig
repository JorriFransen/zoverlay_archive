const std = @import("std");
const dlog = std.log.debug;
const W = std.unicode.utf8ToUtf16LeStringLiteral;

const win = @import("windows/windows.zig");

const SHARED_MEM_FILE_NAME = W("Local\\IRSDKMemMapFileName");
const DATA_VALID_EVENT_NAME = W("Local\\IRSDKDataValidEvent");
const MAX_BUFS = 4;
const MAX_STRING = 32;
const MAX_DESC = 64;

const UNLIMITED_LAPS = 32767;
const UNLIMITED_TIME: f32 = 604800;

const IRSDK_VER = 2;

var initialized = false; // True after init() has been called
var shared_mem_initialized = false; // True when the shared memory is opened, after the first call to update
var connected = false;
var last_tick_count: i32 = std.math.maxInt(i32);
var var_watches: *const []Watched_Var = undefined;

var shared_mem_file_handle: ?win.HANDLE = null;
var data_valid_event_handle: ?win.HANDLE = null;

var shared_mem: ?*anyopaque = null;
var header: ?*Header = null;

const StatusField = enum(i32) {
    Invalid = 0,
    Connected = 1,
};

const VarType = enum(i32) {
    // 1 byte
    Char,
    Bool,

    // 4 bytes
    Int,
    BitField,
    Float,

    // 8 bytes
    Double,

    // index, don't use
    ETCount,
};

const Header = struct {
    ver: i32,
    status: StatusField,
    tickRate: i32,

    sessionInfoUpdate: i32,
    sessionInfoLen: i32,
    sessionInfoUpOffset: i32,

    numVars: i32,
    varHeaderOffset: i32,

    numBuf: i32,
    bufLen: i32,

    pad1: [2]i32,
    varBuf: [MAX_BUFS]VarBuf,
};

pub const VarHeader = struct {
    type: VarType,
    offset: i32,
    count: i32,

    countAsTime: bool,
    pad: [3]u8,

    name: [MAX_STRING]u8,
    desc: [MAX_DESC]u8,
    unit: [MAX_STRING]u8,
};

const VarBuf = struct {
    tickCount: i32,
    bufOffset: i32,
    pad: [2]i32,
};

pub const Watched_Var = struct {
    name: []const u8,
    type: VarType,
    offset: i32 = -1,

    value: f32 = 0.0,
};

pub fn init(watches: *const []Watched_Var) void {
    initialized = true;
    var_watches = watches;
}

pub fn init_shared_memory() bool {
    if (!initialized) {
        std.debug.print("init_shared_memory() called before init()", .{});
        return false;
    }

    if (shared_mem_file_handle) |handle| {
        _ = win.CloseHandle(handle);
        shared_mem_file_handle = null;
    }

    if (shared_mem) |handle| {
        _ = win.UnmapViewOfFile(handle);
        shared_mem = null;
    }

    if (data_valid_event_handle) |handle| {
        _ = win.CloseHandle(handle);
        data_valid_event_handle = null;
    }

    if (win.OpenFileMappingW(win.FILE_MAP_READ, win.TRUE, SHARED_MEM_FILE_NAME)) |handle| {
        shared_mem_file_handle = handle;
    } else {
        shared_mem_initialized = false;
        return shared_mem_initialized;
    }

    if (win.MapViewOfFile(shared_mem_file_handle, win.FILE_MAP_READ, 0, 0, 0)) |ptr| {
        shared_mem = ptr;
    } else {
        // std.debug.print("!! Failed to map IRSDK shared memory file\n", .{});
        shared_mem_initialized = false;
        return shared_mem_initialized;
    }

    header = @ptrCast(@alignCast(shared_mem));

    if (win.OpenEventW(win.SYNCHRONIZE, win.FALSE, DATA_VALID_EVENT_NAME)) |handle| {
        data_valid_event_handle = handle;
        last_tick_count = std.math.maxInt(i32);
        shared_mem_initialized = true;
        return shared_mem_initialized;
    }

    shared_mem_initialized = false;
    return shared_mem_initialized;
}

pub fn update() void {
    if (!shared_mem_initialized and !init_shared_memory()) return;

    if (header) |h| {
        if (!connected and h.status == .Connected) {
            connected = true;

            dlog("IRSDK connected!", .{});

            if (h.ver != IRSDK_VER) @panic("Mismatching IRSDK_VER");

            update_watch_offsets();
        } else if (connected and h.status != .Connected) {
            connected = false;

            std.debug.print("IRSDK disconnected!\n", .{});
        }

        if (connected) {
            update_variables();
        }
    } else unreachable;
}

pub fn has_connection() bool {
    if (connected) {
        std.debug.assert(shared_mem_initialized);
        return true;
    }

    return false;
}

fn update_watch_offsets() void {
    const h = header.?;
    const header_bytes: [*]u8 = @ptrCast(h);
    const first_var_info: [*]VarHeader = @ptrCast(@alignCast(&header_bytes[@intCast(h.varHeaderOffset)]));
    const var_info = first_var_info[0..@intCast(h.numVars)];

    for (var_watches.*) |*vw| {
        if (vw.offset != -1) continue;

        // std.debug.print("Checking variable {s}\n", .{vw.name});

        for (var_info) |vi| {
            const info_name = std.mem.span(@as([*:0]const u8, @ptrCast(&vi.name)));

            if (std.mem.eql(u8, vw.name, info_name)) {
                vw.offset = vi.offset;
                std.debug.assert(vw.type == vi.type);
            }
        }

        if (vw.offset == -1) @panic("Failed to find variable!");
    }
}

fn update_variables() void {
    std.debug.assert(header != null);
    std.debug.assert(connected);

    if (new_data_available()) |var_buf| {
        const res = update_watch_values(var_buf);
        std.debug.assert(res);
        return;
    }

    std.os.windows.WaitForSingleObject(data_valid_event_handle.?, 16) catch |err| switch (err) {
        error.WaitTimeOut => {}, // This is ok, continue
        else => {
            @panic("WaitForSingleObject failure...");
        },
    };

    if (new_data_available()) |var_buf| {
        const res = update_watch_values(var_buf);
        std.debug.assert(res);
        return;
    }
}

fn new_data_available() ?*const VarBuf {
    const h = header.?;

    var latest: usize = 0;
    for (0..@intCast(h.numBuf)) |i| {
        if (h.varBuf[latest].tickCount < h.varBuf[i].tickCount) {
            latest = i;
        }
    }

    if (last_tick_count < h.varBuf[latest].tickCount) {
        return &h.varBuf[latest];
    } else if (last_tick_count > h.varBuf[latest].tickCount) {
        last_tick_count = h.varBuf[latest].tickCount;
        return &h.varBuf[latest];
    }

    return null;
}

fn update_watch_values(var_buf: *const VarBuf) bool {
    const h = header.?;
    const header_bytes: [*]u8 = @ptrCast(h);
    const buf: [*]u8 = @ptrCast(&header_bytes[@intCast(var_buf.bufOffset)]);

    // Try twice...
    for (0..2) |_| {
        const cur_tick_count = var_buf.tickCount;

        for (var_watches.*) |*watch| {
            std.debug.assert(watch.type == .Float);

            watch.value = @as(*f32, @ptrCast(@alignCast(&buf[@intCast(watch.offset)]))).*;
        }

        if (cur_tick_count == var_buf.tickCount) {
            last_tick_count = cur_tick_count;
            return true;
        }
    }

    // Data changed out from under us...
    return false;
}
