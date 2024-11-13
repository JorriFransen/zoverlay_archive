const std = @import("std");
const assert = std.debug.assert;
const dlog = std.log.debug;
const ilog = std.log.info;
const W = std.unicode.utf8ToUtf16LeStringLiteral;

const win = @import("windows/windows.zig");

const overlay = @import("overlay.zig");
const Rect = overlay.Rect;

const util = @import("util.zig");
const allocators = @import("allocators.zig");

const PRIVATE_PROFILE_FILE_NAME = "zoverlay.ini";
const RECT_MAX_STRING_LENGTH = 256;

var ppfn_buf: [win.MAX_PATH]u16 = undefined;
var ppfn: [*:0]const u16 = undefined;
var ppfn_valid = false;

pub const Serializer_Init_Error = error{
    AppDataDirUnavailable,
    InvalidUtf8,
};

pub fn init() Serializer_Init_Error!void {
    var buf: [win.MAX_PATH * 2]u8 = undefined;
    var cwd = std.process.getCwd(&buf) catch unreachable;
    assert(cwd.len < buf.len);
    buf[cwd.len] = '\\';
    cwd = buf[0 .. cwd.len + 1];
    dlog("cwd: {s}", .{cwd});

    assert(buf.len - cwd.len >= PRIVATE_PROFILE_FILE_NAME.len);
    @memcpy(buf[cwd.len .. cwd.len + PRIVATE_PROFILE_FILE_NAME.len], PRIVATE_PROFILE_FILE_NAME);
    const local_ini_path = buf[0 .. cwd.len + PRIVATE_PROFILE_FILE_NAME.len];
    dlog("local ini path: {s}", .{local_ini_path});

    if (std.fs.accessAbsolute(local_ini_path, .{})) {
        _ = try std.unicode.utf8ToUtf16Le(&ppfn_buf, local_ini_path);
        ppfn = @ptrCast(&ppfn_buf);
        ppfn_valid = true;
        return;
    } else |err| {
        dlog("Local ini file not found, err: {}", .{err});
    }

    var appdata_dir = std.fs.getAppDataDir(allocators.gpa, "zoverlay") catch |err| switch (err) {
        error.AppDataDirUnavailable => return error.AppDataDirUnavailable,
        error.OutOfMemory => @panic("String buffer to small"),
    };
    const appdata_dir_len = appdata_dir.len;
    @memcpy(buf[0..appdata_dir_len], appdata_dir);
    allocators.gpa.free(appdata_dir);
    appdata_dir = buf[0..appdata_dir_len];

    _ = std.fs.openDirAbsolute(appdata_dir, .{}) catch |err| switch (err) {
        error.FileNotFound => {
            dlog("Creating appdata_dir", .{});

            std.fs.makeDirAbsolute(appdata_dir) catch {
                const fmt = "Failed to create appdata directory: \"{s}\".\nYour preferences will not be saved.\n\nDo you want to continue?";
                const msg = std.fmt.allocPrint(allocators.gpa, fmt, .{appdata_dir}) catch @panic("Out of memory!");
                defer allocators.gpa.free(msg);

                const msg_w = util.stack_wide_string(fmt.len + win.MAX_PATH, msg);

                switch (win.MessageBoxW(null, @ptrCast(msg_w.ptr), W("Error"), win.MB_YESNO | win.MB_SETFOREGROUND | win.MB_TOPMOST | win.MB_ICONERROR)) {
                    win.IDNO => win.PostQuitMessage(0),
                    else => {},
                }

                return;
            };
        },
        else => {
            dlog("err: {}", .{err});
        },
    };

    assert(appdata_dir.len < buf.len);
    buf[appdata_dir.len] = '\\';
    appdata_dir = buf[0 .. appdata_dir.len + 1];
    dlog("appdata_dir: {s}", .{appdata_dir});

    assert(buf.len - appdata_dir.len >= PRIVATE_PROFILE_FILE_NAME.len);
    @memcpy(buf[appdata_dir.len .. appdata_dir.len + PRIVATE_PROFILE_FILE_NAME.len], PRIVATE_PROFILE_FILE_NAME);
    const appdata_ini_path = buf[0 .. appdata_dir.len + PRIVATE_PROFILE_FILE_NAME.len];
    dlog("Appdata ini path: {s}", .{appdata_ini_path});

    _ = try std.unicode.utf8ToUtf16Le(&ppfn_buf, appdata_ini_path);

    ppfn = @ptrCast(&ppfn_buf);
    ppfn_valid = true;
}

pub fn read_rect(section_name: []const u16, key_name: []const u16, default: *const Rect) Rect {
    const buf_max = RECT_MAX_STRING_LENGTH;

    const default_str = rect_to_wide_string(default);
    var buf: [buf_max]u16 = undefined;

    const len = win.GetPrivateProfileStringW(@ptrCast(section_name), @ptrCast(key_name), @ptrCast(default_str.ptr), @ptrCast(&buf), buf_max, ppfn);

    const result = rect_from_wide_string(buf[0..len]);
    return result;
}

pub fn write_rect(section_name: []const u16, key_name: []const u16, rect: *const Rect) void {
    if (!ppfn_valid) return;

    const rect_str = rect_to_wide_string(rect);

    if (win.WritePrivateProfileStringW(@ptrCast(section_name), @ptrCast(key_name), @ptrCast(rect_str.ptr), ppfn) == win.FALSE) {
        @panic("Failed to write to private profile");
    }
}

inline fn rect_to_wide_string(rect: *const Rect) []const u16 {
    assert(rect.valid());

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

    const result: Rect = @bitCast(numbers);
    assert(result.valid());
    return result;
}
