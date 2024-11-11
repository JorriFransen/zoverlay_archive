const std = @import("std");
const assert = std.debug.assert;
const dlog = std.log.debug;
const ilog = std.log.info;
const W = std.unicode.utf8ToUtf16LeStringLiteral;

const win = @import("windows/windows.zig");

const overlay = @import("overlay.zig");
const Rect = overlay.Rect;

const util = @import("util.zig");

const PRIVATE_PROFILE_FILE_NAME = W(".\\zoverlay.ini");
const RECT_MAX_STRING_LENGTH = 256;

var ppfn_buf: [win.MAX_PATH]u16 = undefined;
var ppfn: [*:0]const u16 = undefined;

pub fn init() void {
    const len = win.GetFullPathNameW(PRIVATE_PROFILE_FILE_NAME, win.MAX_PATH, @ptrCast(&ppfn_buf), null);
    assert(len > 0);
    assert(len >= PRIVATE_PROFILE_FILE_NAME.len);
    ppfn = @ptrCast(&ppfn_buf);

    const attribs = win.GetFileAttributesW(@ptrCast(&ppfn_buf));
    if (attribs == win.INVALID_FILE_ATTRIBUTES and win.GetLastError() == win.ERROR_FILE_NOT_FOUND) {
        dlog("Creating ini file...", .{});
        const handle = win.CreateFileW(@ptrCast(&ppfn_buf), win.GENERIC_READ | win.GENERIC_WRITE, win.FILE_SHARE_READ, null, win.CREATE_NEW, win.FILE_ATTRIBUTE_NORMAL, null);
        win.CloseHandle(handle.?);
    }
}

pub fn read_rect(section_name: []const u16, key_name: []const u16, default: *const Rect) Rect {
    const buf_max = RECT_MAX_STRING_LENGTH;

    const default_str = rect_to_wide_string(default);
    var buf: [buf_max]u16 = undefined;

    const len = win.GetPrivateProfileStringW(@ptrCast(section_name), @ptrCast(key_name), @ptrCast(default_str.ptr), @ptrCast(&buf), buf_max, ppfn);

    return rect_from_wide_string(buf[0..len]);
}

pub fn write_rect(section_name: []const u16, key_name: []const u16, rect: *const Rect) void {
    const rect_str = rect_to_wide_string(rect);

    if (win.WritePrivateProfileStringW(@ptrCast(section_name), @ptrCast(key_name), @ptrCast(rect_str.ptr), ppfn) == win.FALSE) {
        @panic("Failed to write to private profile");
    }
}

inline fn rect_to_wide_string(rect: *const Rect) []const u16 {
    const buf_max = RECT_MAX_STRING_LENGTH;
    var buf: [buf_max]u8 = undefined;

    const str = std.fmt.bufPrint(&buf, "{} {} {} {}", .{ rect.left, rect.right, rect.bottom, rect.top }) catch {
        @panic("Buffer to small");
    };

    return util.stack_wide_string(buf_max, str);
}

inline fn rect_from_wide_string(wide_str: []const u16) Rect {
    const str = util.stack_narrow_string(RECT_MAX_STRING_LENGTH, wide_str);

    var it = std.mem.splitScalar(u8, str, ' ');
    var numbers: [4]Rect.Type = undefined;

    for (&numbers) |*n| {
        if (it.next()) |num_str| {
            n.* = std.fmt.parseInt(Rect.Type, num_str, 10) catch {
                @panic("Invalid rect string");
            };
        } else {
            @panic("Invalid rect string");
        }
    }

    assert(it.next() == null);
    assert(@sizeOf(@TypeOf(numbers)) == @sizeOf(Rect));
    return @bitCast(numbers);
}
