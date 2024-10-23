const std = @import("std");
const math = std.math;

const gll = @import("glloader.zig");
const gl = gll.gl;
const wgl = gll.wgl;

const win = @import("windows.zig");

const irsdk = @import("irsdk.zig");

const W = std.unicode.utf8ToUtf16LeStringLiteral;

var window_width: i64 = undefined;
var window_height: i64 = undefined;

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

pub export fn wWinMain(instance: win.HINSTANCE, prev_instance: ?win.HINSTANCE, cmd_line: win.PWSTR, cmd_show: win.INT) callconv(.C) win.INT {
    _ = prev_instance;
    _ = cmd_line;

    zmain(instance, cmd_show) catch |err| {
        std.log.err("{s}", .{@errorName(err)});
        if (@errorReturnTrace()) |trace| {
            std.debug.dumpStackTrace(trace.*);
        }
        return 1;
    };

    return 0;
}

pub fn zmain(instance: win.HINSTANCE, cmd_show: win.INT) !void {
    irsdk.init(&var_watches[0..]);

    try init_gl_extensions(instance);

    const window_class = win.WNDCLASSEXW{
        .style = .{ .HREDRAW = 1, .VREDRAW = 1, .OWNDC = 1 },
        .lpfnWndProc = window_proc,
        .hInstance = instance,
        .hbrBackground = @ptrFromInt(@intFromEnum(win.COLOR_WINDOW)),
        .lpszClassName = W("IRZOVWC"),
    };

    if (win.RegisterClassExW(&window_class) == 0) {
        try win.report_error();
    }

    const style = win.WINDOW_STYLE{ .VISIBLE = 1, .POPUP = 1 };

    const screen_width = win.GetSystemMetrics(.CXSCREEN);
    const screen_height = win.GetSystemMetrics(.CYSCREEN);

    const window_handle = win.CreateWindowExW(.{ .TRANSPARENT = 1 }, window_class.lpszClassName, W("ZOverlay"), style, 10, 10, screen_width - 20, screen_height - 20, null, null, instance, null);
    if (window_handle == null) {
        try win.report_error();
    }

    _ = win.ShowWindow(window_handle, @bitCast(cmd_show));
    _ = win.ShowWindow(window_handle, .{ .SHOWNORMAL = 1 });

    _ = win.SetWindowPos(window_handle, win.HWND_TOPMOST, 0, 0, 0, 0, .{ .NOMOVE = 1, .NOSIZE = 1 });

    const dc = win.GetDC(window_handle).?;

    const pixel_format_attribs = [_]c_int{ wgl.DRAW_TO_WINDOW_ARB, gl.TRUE, wgl.SUPPORT_OPENGL_ARB, gl.TRUE, wgl.DOUBLE_BUFFER_ARB, gl.TRUE, wgl.ACCELERATION_ARB, wgl.FULL_ACCELERATION_ARB, wgl.PIXEL_TYPE_ARB, wgl.TYPE_RGBA_ARB, wgl.COLOR_BITS_ARB, 32, wgl.DEPTH_BITS_ARB, 24, wgl.STENCIL_BITS_ARB, 8, 0 };

    var pixel_format: i32 = undefined;
    var num_formats: c_uint = undefined;

    if (wgl.choosePixelFormatARB(dc, @ptrCast(&pixel_format_attribs), null, 1, @ptrCast(&pixel_format), &num_formats) == win.FALSE) {
        std.log.err("wglChoosePixelFormat failed", .{});
        return error.GL_Error;
    }
    if (num_formats <= 0) {
        std.log.err("Failed to set modern gl pixelformat", .{});
        return error.GL_Error;
    }

    var pfd: win.PIXELFORMATDESCRIPTOR = undefined;
    _ = win.DescribePixelFormat(dc, pixel_format, @sizeOf(@TypeOf(pfd)), &pfd);
    if (win.SetPixelFormat(dc, pixel_format, &pfd) == win.FALSE) {
        std.log.err("Failed to set modern gl pixelformat", .{});
        return error.GL_Error;
    }

    const gl41_attribs = [_]c_int{
        wgl.CONTEXT_MAJOR_VERSION_ARB, 4,
        wgl.CONTEXT_MINOR_VERSION_ARB, 1,
        wgl.CONTEXT_PROFILE_MASK_ARB,  wgl.CONTEXT_CORE_PROFILE_BIT_ARB,
        0,
    };

    const gl_context = wgl.createContextAttribsARB(dc, null, @ptrCast(&gl41_attribs));
    if (gl_context == null) {
        std.log.err("Failed to create modern gl context", .{});
        return error.GL_Error;
    }

    if (win.wglMakeCurrent(dc, gl_context) == 0) {
        std.log.err("Failed to activate modern gl context", .{});
        return error.GL_Error;
    }

    var gl_lib: win.HMODULE = undefined;
    if (win.LoadLibraryW(W("Opengl32"))) |lib| {
        gl_lib = lib;
    } else {
        std.log.err("Failed to load Opengl library", .{});
        return error.GL_Error;
    }
    defer _ = win.FreeLibrary(gl_lib);

    try gl.load_procs(gl_lib);

    const gl_vendor_str = gl.getString(gl.VENDOR).?;
    std.log.info("GL_VENDOR: {s}", .{gl_vendor_str});
    const gl_renderer_str = gl.getString(gl.RENDERER).?;
    std.log.info("GL_RENDERER: {s}", .{gl_renderer_str});
    const gl_version_str = gl.getString(gl.VERSION).?;
    std.log.info("GL_VERSION: {s}", .{gl_version_str});
    const glsl_version_str = gl.getString(gl.SHADING_LANGUAGE_VERSION).?;
    std.log.info("GLSL_VERSION: {s}", .{glsl_version_str});

    var msg: win.MSG = undefined;
    while (win.PeekMessageW(&msg, null, 0, 0, .{ .REMOVE = 1 }) != 0) {
        _ = win.TranslateMessage(&msg);
        _ = win.DispatchMessageW(&msg);

        irsdk.update();

        try draw(dc);
    }
}

fn init_gl_extensions(instance: win.HINSTANCE) !void {

    // Create a dummy window to load gl extensions
    const window_class = win.WNDCLASSW{
        .style = .{ .HREDRAW = 1, .VREDRAW = 1, .OWNDC = 1 },
        .lpfnWndProc = win.DefWindowProcW,
        .hInstance = instance,
        .lpszClassName = W("DUMMY-IRZVWC"),
    };

    if (win.RegisterClassW(&window_class) == 0) {
        try win.report_error();
    }

    const dummy_window = win.CreateWindowExW(.{}, window_class.lpszClassName, W("Dummy window"), .{}, win.CW_USEDEFAULT, win.CW_USEDEFAULT, win.CW_USEDEFAULT, win.CW_USEDEFAULT, null, null, window_class.hInstance, null);

    if (dummy_window == null) {
        try win.report_error();
    }

    const dummy_dc = win.GetDC(dummy_window);
    const pfd = win.PIXELFORMATDESCRIPTOR{
        .nVersion = 1,
        .dwFlags = .{ .DRAW_TO_WINDOW = 1, .SUPPORT_OPENGL = 1, .DOUBLEBUFFER = 1 },
        .iPixelType = .RGBA,
        .cColorBits = 32,
        .cAlphaBits = 32,
        .iLayerType = .MAIN_PLANE,
        .cDepthBits = 24,
        .cStencilBits = 8,
    };

    const pixel_format = win.ChoosePixelFormat(dummy_dc, &pfd);
    if (pixel_format == 0) {
        std.log.err("Unable to find suitable pixel format", .{});
        try win.report_error();
    }

    if (win.SetPixelFormat(dummy_dc, pixel_format, &pfd) == win.FALSE) {
        std.log.err("Unable to set pixel format", .{});
        try win.report_error();
    }

    const dummy_context = win.wglCreateContext(dummy_dc);
    if (dummy_context == null) {
        std.log.err("OpenGL dummy context creation failed", .{});
        return error.GL_Error;
    }

    if (win.wglMakeCurrent(dummy_dc, dummy_context) == 0) {
        std.log.err("OpenGL dummy context current.", .{});
        return error.GL_Error;
    }

    try wgl.load_procs();

    _ = win.wglMakeCurrent(dummy_dc, null);
    _ = win.wglDeleteContext(dummy_context);
    _ = win.ReleaseDC(dummy_window, dummy_dc);
    _ = win.DestroyWindow(dummy_window);
}

fn window_proc(hwnd: ?win.HWND, uMsg: u32, wParam: win.WPARAM, lParam: win.LPARAM) callconv(.C) isize {
    switch (uMsg) {
        win.WM_SIZE => {
            const new_size: packed struct { height: win.WORD, width: win.WORD, pad: win.DWORD } = @bitCast(lParam);

            window_width = new_size.width;
            window_height = new_size.height;

            return 1;
        },

        win.WM_PAINT => {
            return 1;
        },

        win.WM_KEYDOWN => {
            const vk: win.VIRTUAL_KEY = @enumFromInt(wParam);
            if (vk == win.VK_F7 or vk == win.VK_ESCAPE) {
                _ = win.DestroyWindow(hwnd);
            }
            return 1;
        },

        win.WM_DESTROY => {
            win.PostQuitMessage(0);
            return 0;
        },

        else => {
            return win.DefWindowProcW(hwnd, uMsg, wParam, lParam);
        },
    }
}

pub fn draw(dc: win.HDC) !void {
    gl.clearColor(0.5, 0.5, 0.5, 0.5);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

    _ = win.SwapBuffers(dc);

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
