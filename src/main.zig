const std = @import("std");
const math = std.math;
const win = std.os.windows;

const util = @import("util.zig");
const c = util.c;

const irsdk = @import("irsdk.zig");

const W = std.unicode.utf8ToUtf16LeStringLiteral;

var window_width: i32 = undefined;
var window_height: i32 = undefined;

const bar_width = 50;
var bar_offset: i32 = 0;

var frame_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
const frame_allocator = frame_arena.allocator();

var var_watches = [_]irsdk.Watched_Var{
    .{ .name = "Clutch", .type = .Float },
    .{ .name = "Brake", .type = .Float },
    .{ .name = "Throttle", .type = .Float },
};

const clutch_percentage: *f32 = &var_watches[0].value;
const brake_percentage: *f32 = &var_watches[1].value;
var tp: f32 = 0.5;
const throttle_percentage: *f32 = &tp;

pub export fn wWinMain(instance: c.HINSTANCE, prev_instance: c.HINSTANCE, cmd_line: c.PWSTR, cmd_show: c.INT) callconv(win.WINAPI) c.INT {
    zmain(instance, prev_instance, cmd_line, cmd_show) catch |err| {
        std.log.err("{s}", .{@errorName(err)});
        if (@errorReturnTrace()) |trace| {
            std.debug.dumpStackTrace(trace.*);
        }
        return 1;
    };

    return 0;
}

pub fn zmain(instance: c.HINSTANCE, prev_instance: c.HINSTANCE, cmd_line: c.PWSTR, cmd_show: c.INT) util.ZOverlay_Error!void {
    _ = prev_instance;
    _ = cmd_line;

    irsdk.init(&var_watches[0..]);

    const class_name = W("IRZOVWC");

    var window_class = std.mem.zeroes(c.WNDCLASSEXW);
    window_class.cbSize = @sizeOf(c.WNDCLASSEXW);
    window_class.style = c.CS_HREDRAW | c.CS_VREDRAW;
    window_class.lpfnWndProc = window_proc;
    window_class.hInstance = instance;
    window_class.lpszClassName = class_name;

    const register_result = c.RegisterClassExW(&window_class);
    std.debug.assert(register_result != 0);

    const window_handle = c.CreateWindowExW(c.WS_EX_OVERLAPPEDWINDOW, class_name, W("Window title..."), c.WS_OVERLAPPEDWINDOW, c.CW_USEDEFAULT, c.CW_USEDEFAULT, c.CW_USEDEFAULT, c.CW_USEDEFAULT, null, null, instance, null);

    if (window_handle == null) {
        try util.report_windows_error();
    }

    defer _ = c.DestroyWindow(window_handle);

    _ = c.ShowWindow(window_handle, cmd_show);

    var msg: c.MSG = undefined;
    while (c.GetMessageW(&msg, null, 0, 0) > 0) {
        _ = c.TranslateMessage(&msg);
        _ = c.DispatchMessageW(&msg);

        irsdk.update();

        try draw();
    }
}

const cast = std.zig.c_translation.cast;

inline fn LOWORD(l: anytype) c.WORD {
    _ = &l;
    return cast(c.WORD, cast(c.DWORD_PTR, l) & 0xffff);
}
inline fn HIWORD(l: anytype) c.WORD {
    _ = &l;
    return cast(c.WORD, (cast(c.DWORD_PTR, l) >> @as(c_int, 16)) & 0xffff);
}

fn window_proc(hwnd: c.HWND, uMsg: c_uint, wParam: c.WPARAM, lParam: c.LPARAM) callconv(.C) c_longlong {
    switch (uMsg) {
        c.WM_SIZE => {
            window_width = LOWORD(lParam);
            window_height = HIWORD(lParam);
            return 1;
        },

        c.WM_PAINT => {
            var ps: c.PAINTSTRUCT = undefined;
            const hdc = c.BeginPaint(hwnd, &ps);

            const brush = c.CreateSolidBrush(c.RGB(255, 0, 0));

            _ = c.FillRect(hdc, &ps.rcPaint, brush);

            _ = c.EndPaint(hwnd, &ps);
            return 1;
        },

        c.WM_KEYDOWN => {
            if (wParam == c.VK_F7) {
                _ = c.DestroyWindow(hwnd);
            }
            return 1;
        },

        c.WM_DESTROY => {
            c.PostQuitMessage(0);
            return 0;
        },

        else => {
            return c.DefWindowProcW(hwnd, uMsg, wParam, lParam);
        },
    }
}

pub fn draw() !void {
    // rl.BeginDrawing();
    // rl.ClearBackground(.{ .r = 0, .g = 0, .b = 0, .a = 0 });
    //
    // bar_offset = 0;
    // draw_pedal_bar(clutch_percentage.*, rl.BLUE);
    // draw_pedal_bar(brake_percentage.*, rl.RED);
    // draw_pedal_bar(throttle_percentage.*, rl.GREEN);
    //
    // bar_offset += bar_width;
    // const text_size = 50;
    // var text_y_pos: i32 = 0;
    //
    // var constr: []const u8 = "Status: Disconnected";
    // var constr_col = rl.RED;
    // if (irsdk.has_connection()) {
    //     constr = "Status: Connected";
    //     constr_col = rl.GREEN;
    // }
    // rl.DrawText(constr.ptr, bar_offset, text_y_pos, text_size, constr_col);
    // text_y_pos += text_size * 2;
    //
    // const clutchstr = try std.fmt.allocPrintZ(frame_allocator, "clutch: {d}%", .{@round(clutch_percentage.* * 100)});
    // rl.DrawText(clutchstr.ptr, bar_offset, text_y_pos, text_size, rl.BLUE);
    // text_y_pos += text_size;
    //
    // const brakestr = try std.fmt.allocPrintZ(frame_allocator, "brake: {d}%", .{@round(brake_percentage.* * 100)});
    // rl.DrawText(brakestr.ptr, bar_offset, text_y_pos, text_size, rl.RED);
    // text_y_pos += text_size;
    //
    // const throttlestr = try std.fmt.allocPrintZ(frame_allocator, "throttle: {d}%", .{@round(throttle_percentage.* * 100)});
    // rl.DrawText(throttlestr.ptr, bar_offset, text_y_pos, text_size, rl.GREEN);
    // text_y_pos += text_size;
    //
    // rl.EndDrawing();
}

// pub fn draw_pedal_bar(percentage: f32, color: rl.Color) void {
//     const height_in_window_space: c_int = @intFromFloat(@round(percentage * @as(f32, @floatFromInt(window_height))));
//     const inverted_y = height_in_window_space;
//
//     rl.DrawRectangle(bar_offset, inverted_y, bar_width, height_in_window_space, color);
//
//     bar_offset += bar_width;
// }
