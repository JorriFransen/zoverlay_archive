const std = @import("std");
const assert = std.debug.assert;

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
