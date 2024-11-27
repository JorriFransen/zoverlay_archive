const std = @import("std");
const assert = std.debug.assert;

const win = @import("windows/windows.zig");

pub inline fn stack_wide_string(comptime buf_size: usize, str: []const u8) []const u16 {
    var wide_buf: [buf_size]u16 = undefined;
    const len = std.unicode.utf8ToUtf16Le(&wide_buf, str) catch {
        @panic("Buffer too small");
    };
    assert(len == str.len);
    assert(len + 1 < buf_size);
    wide_buf[len] = 0;

    return wide_buf[0..len];
}

pub inline fn stack_narrow_string(comptime buf_size: usize, wide_str: []const u16) []const u8 {
    var buf: [buf_size]u8 = undefined;
    const len = std.unicode.utf16LeToUtf8(&buf, wide_str) catch {
        @panic("Buffer too small");
    };
    assert(len == wide_str.len);
    assert(len + 1 < buf_size);
    buf[len] = 0;

    return buf[0..len];
}

pub inline fn stack_fullpath(path: []const u8) []u8 {
    var buf: [win.MAX_PATH * 2]u8 = undefined;
    const cwd = std.process.getCwd(&buf) catch @panic("std.process.getCwd() failed!");

    assert(buf.len - cwd.len >= path.len);
    std.mem.copyForwards(u8, buf[cwd.len .. cwd.len + path.len], path);
    const abs_path = buf[0 .. cwd.len + path.len];
    assert(abs_path.len < buf.len);
    buf[abs_path.len] = 0;

    return abs_path;
}

pub inline fn stack_fullpathZ(path: []const u8) []u8 {
    var buf: [win.MAX_PATH * 2]u8 = undefined;
    var cwd = std.process.getCwd(&buf) catch @panic("std.process.getCwd() failed!");

    assert(cwd.len < buf.len);
    buf[cwd.len] = '\\';
    cwd = buf[0 .. cwd.len + 1];

    assert(buf.len - cwd.len >= path.len);
    std.mem.copyForwards(u8, buf[cwd.len .. cwd.len + path.len], path);
    const abs_path = buf[0 .. cwd.len + path.len];
    assert(abs_path.len < buf.len);
    buf[abs_path.len] = 0;

    return abs_path;
}

pub inline fn stack_bufprint(comptime buf_size: usize, comptime fmt: []const u8, args: anytype) []u8 {
    var buf: [buf_size]u8 = undefined;
    return std.fmt.bufPrint(&buf, fmt, args) catch @panic("Buffer too small!");
}

pub inline fn stack_bufprintZ(comptime buf_size: usize, comptime fmt: []const u8, args: anytype) []u8 {
    var buf: [buf_size]u8 = undefined;
    return std.fmt.bufPrintZ(&buf, fmt, args) catch @panic("Buffer too small!");
}

pub inline fn streq(a: []const u8, b: []const u8) bool {
    return std.mem.eql(u8, a, b);
}
