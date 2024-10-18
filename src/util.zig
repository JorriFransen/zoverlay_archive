pub const c = @cImport({
    @cInclude("windows.h");
});

const std = @import("std");
const win = std.os.windows;

pub const ZOverlay_Error = error{
    Win32_Error,
};

pub fn report_windows_error() ZOverlay_Error!void {
    const err = win.GetLastError();
    var buf_wstr: [614:0]win.WCHAR = undefined;

    const len = win.kernel32.FormatMessageW(win.FORMAT_MESSAGE_FROM_SYSTEM | win.FORMAT_MESSAGE_IGNORE_INSERTS, null, err, c.MAKELANGID(win.LANG.NEUTRAL, win.SUBLANG.DEFAULT), &buf_wstr, buf_wstr.len, null);

    const err_str = std.unicode.fmtUtf16Le(buf_wstr[0 .. len - 2]); // Strip newline and carriage return from end.

    std.debug.print("Windows error: {}:{s}: {s}\n", .{ @intFromEnum(err), @tagName(err), err_str });

    return error.Win32_Error;
}
