//https://stackoverflow.com/questions/45518843/initializing-opengl-without-libraries
const std = @import("std");
const math = std.math;
const win = std.os.windows;

const util = @import("util.zig");
const c = util.c;

const irsdk = @import("irsdk.zig");

const gl = @import("gl");

const W = std.unicode.utf8ToUtf16LeStringLiteral;

var gl_procs: gl.ProcTable = undefined;

const WGLCREATECONTEXTATTRIBSARB = *const fn (hdc: c.HDC, gl_context: c.HGLRC, attrib_list: [*]c_int) callconv(.C) c.HGLRC;
const WGLCHOOSEPIXELFORMATARB = *const fn (hdc: c.HDC, int_attrib_list: [*]const c_int, float_attrib_list: ?[*]const f32, max_formats: c_uint, formats: [*]c_int, num_formats: *c_uint) callconv(.C) c.BOOL;

const GL_TRUE = 1;
const GL_FLALSE = 0;
const WGL_DRAW_TO_WINDOW_ARB = 0x2001;
const WGL_ACCELERATION_ARB = 0x2003;
const WGL_SUPPORT_OPENGL_ARB = 0x2010;
const WGL_DOUBLE_BUFFER_ARB = 0x2011;
const WGL_PIXEL_TYPE_ARB = 0x2013;
const WGL_COLOR_BITS_ARB = 0x2014;
const WGL_DEPTH_BITS_ARB = 0x2022;
const WGL_STENCIL_BITS_ARB = 0x2023;
const WGL_FULL_ACCELERATION_ARB = 0x2027;
const WGL_TYPE_RGBA_ARB = 0x202B;

var wglCreateContextAttribsARB: WGLCREATECONTEXTATTRIBSARB = undefined;
var wglChoosePixelFormatARB: WGLCHOOSEPIXELFORMATARB = undefined;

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
    _ = cmd_show;

    irsdk.init(&var_watches[0..]);

    try init_gl_extensions(instance);

    const window_class = c.WNDCLASSW{
        .style = c.CS_HREDRAW | c.CS_VREDRAW | c.CS_OWNDC,
        .lpfnWndProc = window_proc,
        .hInstance = instance,
        .hbrBackground = 0,
        .lpszClassName = W("IRZOVWC"),
    };

    if (c.RegisterClassW(&window_class) == 0) {
        try util.report_windows_error();
    }

    const window_handle = c.CreateWindowExW(0, window_class.lpszClassName, W("ZOverlay"), c.WS_OVERLAPPEDWINDOW, c.CW_USEDEFAULT, c.CW_USEDEFAULT, c.CW_USEDEFAULT, c.CW_USEDEFAULT, 0, 0, instance, null);
    if (window_handle == null) {
        try util.report_windows_error();
    }

    const dc = c.GetDC(window_handle);

    const pixel_format_attribs = [_]c_int{ WGL_DRAW_TO_WINDOW_ARB, GL_TRUE, WGL_SUPPORT_OPENGL_ARB, GL_TRUE, WGL_DOUBLE_BUFFER_ARB, GL_TRUE, WGL_ACCELERATION_ARB, WGL_FULL_ACCELERATION_ARB, WGL_PIXEL_TYPE_ARB, WGL_TYPE_RGBA_ARB, WGL_COLOR_BITS_ARB, 32, WGL_DEPTH_BITS_ARB, 24, WGL_STENCIL_BITS_ARB, 8, 0 };

    var pixel_format: c_int = undefined;
    var num_formats: c_uint = undefined;

    if (wglChoosePixelFormatARB(dc, &pixel_format_attribs, null, 1, @ptrCast(&pixel_format), &num_formats) == c.FALSE) {
        std.log.err("wglChoosePixelFormat failed", .{});
        return error.GL_Error;
    }
    if (num_formats <= 0) {
        std.log.err("Failed to set modern gl pixelformat", .{});
        return error.GL_Error;
    }

    var pfd: c.PIXELFORMATDESCRIPTOR = undefined;
    _ = c.DescribePixelFormat(dc, pixel_format, @sizeOf(@TypeOf(pfd)), &pfd);
    if (c.SetPixelFormat(dc, pixel_format, &pfd) == c.FALSE) {
        std.log.err("Failed to set modern gl pixelformat", .{});
        return error.GL_Error;
    }

    // const class_name = W("");

    // var msg: c.MSG = undefined;
    // while (c.GetMessageW(&msg, null, 0, 0) > 0) {
    //     _ = c.TranslateMessage(&msg);
    //     _ = c.DispatchMessageW(&msg);
    //
    //     irsdk.update();
    //
    //     try draw();
    // }
}

fn init_gl_extensions(instance: c.HINSTANCE) !void {

    // Create a dummy window to load gl extensions
    const window_class = c.WNDCLASSW{
        .style = c.CS_HREDRAW | c.CS_VREDRAW | c.CS_OWNDC,
        .lpfnWndProc = c.DefWindowProcW,
        .hInstance = instance,
        .lpszClassName = W("DUMMY-IRZVWC"),
    };

    if (c.RegisterClassW(&window_class) == 0) {
        try util.report_windows_error();
    }

    const dummy_window = c.CreateWindowExW(0, window_class.lpszClassName, W("Dummy window"), 0, c.CW_USEDEFAULT, c.CW_USEDEFAULT, c.CW_USEDEFAULT, c.CW_USEDEFAULT, 0, 0, window_class.hInstance, null);

    if (dummy_window == null) {
        try util.report_windows_error();
    }

    const dummy_dc = c.GetDC(dummy_window);
    const pfd = c.PIXELFORMATDESCRIPTOR{
        .nSize = @sizeOf(c.PIXELFORMATDESCRIPTOR),
        .nVersion = 1,
        .iPixelType = c.PFD_TYPE_RGBA,
        .dwFlags = c.PFD_DRAW_TO_WINDOW | c.PFD_SUPPORT_OPENGL | c.PFD_DOUBLEBUFFER,
        .cColorBits = 32,
        .cAlphaBits = 32,
        .iLayerType = c.PFD_MAIN_PLANE,
        .cDepthBits = 24,
        .cStencilBits = 8,
    };

    const pixel_format = c.ChoosePixelFormat(dummy_dc, &pfd);
    if (pixel_format == 0) {
        std.log.err("Unable to find suitable pixel format", .{});
        try util.report_windows_error();
    }

    if (c.SetPixelFormat(dummy_dc, pixel_format, &pfd) == c.FALSE) {
        std.log.err("Unable to set pixel format", .{});
        try util.report_windows_error();
    }

    const dummy_context = c.wglCreateContext(dummy_dc);
    if (dummy_context == null) {
        std.log.err("OpenGL dummy context creation failed", .{});
        return error.GL_Error;
    }

    if (c.wglMakeCurrent(dummy_dc, dummy_context) == 0) {
        std.log.err("OpenGL dummy context current.", .{});
        return error.GL_Error;
    }

    wglCreateContextAttribsARB = @ptrCast(c.wglGetProcAddress("wglCreateContextAttribsARB").?);
    wglChoosePixelFormatARB = @ptrCast(c.wglGetProcAddress("wglChoosePixelFormatARB").?);

    _ = c.wglMakeCurrent(dummy_dc, 0);
    _ = c.wglDeleteContext(dummy_context);
    _ = c.ReleaseDC(dummy_window, dummy_dc);
    _ = c.DestroyWindow(dummy_window);
}

fn window_proc(hwnd: c.HWND, uMsg: c_uint, wParam: c.WPARAM, lParam: c.LPARAM) callconv(.C) c_longlong {
    switch (uMsg) {
        c.WM_SIZE => {
            window_width = util.LOWORD(lParam);
            window_height = util.HIWORD(lParam);
            return 1;
        },

        c.WM_PAINT => {
            // gl.ClearColor(1, 1, 1, 1);
            // gl.Clear(gl.COLOR_BUFFER_BIT);
            return 1;
        },

        c.WM_KEYDOWN => {
            if (wParam == c.VK_F7 or wParam == c.VK_ESCAPE) {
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
