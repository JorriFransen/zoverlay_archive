const std = @import("std");
const math = std.math;

const builtin = @import("builtin");

const gll = @import("glloader.zig");
const gl = gll.gl;
const wgl = gll.wgl;

const win = @import("windows/windows.zig");
const WM_APP_NOTIFYCALLBACK = win.WM_APP + 1;

const irsdk = @import("irsdk.zig");

const W = std.unicode.utf8ToUtf16LeStringLiteral;

var window_width: c_int = undefined;
var window_height: c_int = undefined;

const bar_width = 50;
var bar_offset: i32 = 0;

const frame_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
const frame_allocator = frame_arena.allocator();

var gpa = std.heap.GeneralPurposeAllocator(.{}){};
const allocator = gpa.allocator();

var var_watches = [_]irsdk.Watched_Var{
    .{ .name = "Clutch", .type = .Float },
    .{ .name = "Brake", .type = .Float },
    .{ .name = "Throttle", .type = .Float },
};

const clutch_percentage: *f32 = &var_watches[0].value;
const brake_percentage: *f32 = &var_watches[1].value;
var tp: f32 = 0.5;
const throttle_percentage: *f32 = &tp;

var g_instance: win.HINSTANCE = undefined;
var icon: win.HICON = undefined;
var icon_mono: win.HICON = undefined;

var nid = win.NOTIFYICONDATAW{
    .uFlags = win.NIF_ICON | win.NIF_MESSAGE | win.NIF_TIP | win.NIF_SHOWTIP | win.NIF_GUID,
    .uCallbackMessage = WM_APP_NOTIFYCALLBACK,
    .guidItem = win.GUID.init("3aa4079d-a9fe-4ebe-bede-686ea4077cdf"),
    .DUMMYUNIONNAME = .{ .uVersion = win.NOTIFYICON_VERSION_4 },
};

var gl_context: ?win.HGLRC = null;

pub export fn wWinMain(instance: win.HINSTANCE, prev_instance: ?win.HINSTANCE, cmd_line: win.PWSTR, cmd_show: win.INT) callconv(.C) win.INT {
    _ = prev_instance;
    _ = cmd_line;

    g_instance = instance;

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

    var gl_lib: win.HMODULE = undefined;
    if (win.LoadLibraryW(W("Opengl32"))) |lib| {
        gl_lib = lib;
    } else {
        std.log.err("Failed to load Opengl library", .{});
        return error.GL_Error;
    }
    defer _ = win.FreeLibrary(gl_lib);

    try init_gl_extensions(instance, gl_lib);

    const window_class = win.WNDCLASSEXW{
        .style = .{ .HREDRAW = 1, .VREDRAW = 1, .OWNDC = 1 },
        .lpfnWndProc = window_proc,
        .hInstance = instance,
        .hbrBackground = @ptrFromInt(0),
        .lpszClassName = W("IRZOVWC"),
        .hCursor = win.LoadCursorW(null, win.IDC_ARROW),
        .hIcon = null,
    };

    if (win.RegisterClassExW(&window_class) == 0) {
        try win.report_error();
    }

    const screen_width = win.GetSystemMetrics(.CXSCREEN);
    const screen_height = win.GetSystemMetrics(.CYSCREEN);

    std.log.debug("Screen dimensions: {},{}", .{ screen_width, screen_height });

    const ex_style = win.WINDOW_EX_STYLE{
        .TOPMOST = 1,
        .LAYERED = 1,
        .TRANSPARENT = 1,
        .NOACTIVATE = 1,
    };
    const style = win.WINDOW_STYLE{
        .POPUP = 1,
    };

    var window_handle: win.HWND = undefined;

    try win.report_error();

    if (win.CreateWindowExW(ex_style, window_class.lpszClassName, W("ZOverlay"), style, 0, 0, screen_width, screen_height, null, null, instance, null)) |handle| {
        window_handle = handle;
    } else {
        try win.report_error();
    }

    if (win.LoadImageW(instance, win.MAKEINTRESOURCEW(win.IDI_TRAY_ICON), win.IMAGE_ICON, 0, 0, win.LR_DEFAULTSIZE)) |ihandle| {
        icon = @ptrCast(ihandle);
    } else {
        std.log.err("Failed to load icon", .{});
        return error.Win32_Error;
    }

    if (win.LoadImageW(instance, win.MAKEINTRESOURCEW(win.IDI_TRAY_ICON_MONO), win.IMAGE_ICON, 0, 0, win.LR_DEFAULTSIZE)) |ihandle| {
        icon_mono = @ptrCast(ihandle);
    } else {
        std.log.err("Failed to load icon", .{});
        return error.Win32_Error;
    }

    // If we crashed previously, the shell icon might still be there and we will crash trying to recreate it...
    // So try to remove it just in case.
    _ = win.Shell_NotifyIconW(win.NIM_DELETE, &nid);

    nid.hWnd = window_handle;
    nid.hIcon = icon_mono;
    _ = win.LoadStringW(instance, win.IDS_TRAY_TIP, @ptrCast(&nid.szTip), nid.szTip.len);

    var icon_result = win.Shell_NotifyIconW(win.NIM_ADD, &nid);
    std.debug.assert(icon_result != 0);

    icon_result = win.Shell_NotifyIconW(win.NIM_SETVERSION, &nid);
    std.debug.assert(icon_result != 0);

    defer _ = win.Shell_NotifyIconW(win.NIM_DELETE, &nid);

    _ = win.SetLayeredWindowAttributes(window_handle, 0, 0, 0);

    _ = win.ShowWindow(window_handle, @bitCast(cmd_show));
    _ = win.ShowWindow(window_handle, .{ .SHOWNOACTIVATE = 1 });

    try update_window_transparency(window_handle);

    const dc = win.GetDC(window_handle).?;

    const pixel_format = try wgl.choose_pixel_format(&allocator, dc);
    if (pixel_format == 0) {
        return error.GL_Error;
    }

    var pfd: win.PIXELFORMATDESCRIPTOR = undefined;
    if (win.DescribePixelFormat(dc, pixel_format, @sizeOf(@TypeOf(pfd)), &pfd) == 0) {
        std.log.err("WGL: Failed to retrieve PFD for selected pixel format", .{});
        return error.GL_Error;
    }

    if (win.SetPixelFormat(dc, pixel_format, &pfd) == win.FALSE) {
        std.log.err("WGL: Failed to set selected pixel format", .{});
        return error.GL_Error;
    }

    std.debug.assert(wgl.ARB_create_context);
    std.debug.assert(wgl.ARB_create_context_profile);

    const attribs = [_]c_int{
        wgl.CONTEXT_MAJOR_VERSION_ARB, 4,
        wgl.CONTEXT_MINOR_VERSION_ARB, 3,
        wgl.CONTEXT_PROFILE_MASK_ARB,  wgl.CONTEXT_COMPATIBILITY_PROFILE_BIT_ARB,
        0,                             0,
    };

    if (wgl.createContextAttribsARB(dc, null, @ptrCast(&attribs))) |context| {
        gl_context = context;
    } else {
        std.debug.assert(false);
    }

    if (wgl.makeCurrent(dc, gl_context) == win.FALSE) {
        std.log.err("Failed to make gl context current", .{});
        return error.GL_Error;
    }

    _ = win.ReleaseDC(window_handle, dc);

    try gl.load_procs(gl_lib);
    try win.report_error();

    gl.enable(gl.DEBUG_OUTPUT);
    gl.debugMessageCallback(gl_debug_callback, null);

    // First time WM_SIZE is send there is no gl context yet, so foce the resize now
    std.debug.assert(window_width == screen_width);
    std.debug.assert(window_height == screen_height);
    handle_window_resize(window_width, window_height);

    var profile: gl.GLint = undefined;
    gl.getIntegerv(gl.CONTEXT_PROFILE_MASK, &profile);
    std.log.info("GL_CONTEXT_PROFILE_MASK: {}", .{profile});

    const gl_vendor_str = gl.getString(gl.VENDOR).?;
    std.log.info("GL_VENDOR: {s}", .{gl_vendor_str});
    const gl_renderer_str = gl.getString(gl.RENDERER).?;
    std.log.info("GL_RENDERER: {s}", .{gl_renderer_str});
    const gl_version_str = gl.getString(gl.VERSION).?;
    std.log.info("GL_VERSION: {s}", .{gl_version_str});
    const glsl_version_str = gl.getString(gl.SHADING_LANGUAGE_VERSION).?;
    std.log.info("GLSL_VERSION: {s}", .{glsl_version_str});

    var msg: win.MSG = undefined;

    var was_connected = false;

    running: while (true) {
        while (win.PeekMessageW(&msg, null, 0, 0, .{ .REMOVE = 1 }) == win.TRUE) {
            _ = win.TranslateMessage(&msg);
            _ = win.DispatchMessageW(&msg);

            if (msg.message == win.WM_QUIT) {
                break :running;
            }
        }

        irsdk.update();

        const is_connected = irsdk.has_connection();
        if (is_connected != was_connected) {
            update_tray_icon(is_connected);
        }
        was_connected = is_connected;

        try draw(window_handle);
    }

    if (builtin.mode == .Debug) {
        _ = gpa.detectLeaks();
    }
}

fn update_tray_icon(connected: bool) void {
    nid.hIcon = if (connected) icon else icon_mono;
    const icon_result = win.Shell_NotifyIconW(win.NIM_MODIFY, &nid);
    std.debug.assert(icon_result != 0);
}

fn update_window_transparency(window_handle: win.HWND) !void {
    const margins = win.MARGINS.init(-1);
    _ = win.DwmExtendFrameIntoClientArea(window_handle, &margins);
}

fn init_gl_extensions(instance: win.HINSTANCE, gl_lib: win.HMODULE) !void {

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

    try wgl.init(dummy_window.?, gl_lib);

    _ = win.DestroyWindow(dummy_window);
}

fn window_proc(_hwnd: ?win.HWND, uMsg: u32, wParam: win.WPARAM, lParam: win.LPARAM) callconv(.C) isize {
    const hwnd = _hwnd.?;

    switch (uMsg) {
        win.WM_SIZE => {
            window_width = win.LOWORD(lParam);
            window_height = win.HIWORD(lParam);

            std.log.debug("Resized window to: {},{}", .{ window_width, window_height });

            if (gl_context != null) {
                handle_window_resize(window_width, window_height);
            }
            return 1;
        },

        win.WM_PAINT => {
            _ = win.ValidateRect(hwnd, null);
            return 0;
        },

        win.WM_DESTROY => {
            win.PostQuitMessage(0);
            return 0;
        },

        WM_APP_NOTIFYCALLBACK => {
            const event = win.LOWORD(lParam);

            switch (event) {
                win.WM_CONTEXTMENU => {
                    show_tray_context_menu(hwnd, win.POINT{ .x = win.LOWORD(wParam), .y = win.HIWORD(wParam) });
                },

                win.NIN_SELECT => {
                    _ = win.SetActiveWindow(hwnd);
                },

                else => {
                    // const x = win.GET_X_LPARAM(wParam);
                    // if (event != win.WM_MOUSEMOVE) std.log.debug("Tray event: {}, x: {}", .{ event, x });
                },
            }
            return 0;
        },

        win.WM_COMMAND => {
            if (win.HIWORD(wParam) == 0) { // Menu command
                const command = win.LOWORD(wParam);
                switch (command) {
                    win.IDM_QUIT => {
                        win.PostQuitMessage(0);
                    },

                    win.IDM_SETTINGS => {
                        const rsp = win.MessageBoxW(hwnd, W("No"), W("Settings"), win.MB_YESNO | win.MB_ICONHAND);
                        switch (rsp) {
                            win.IDYES => _ = win.MessageBoxW(hwnd, W("OK"), W("OK"), win.MB_OK | win.MB_ICONQUESTION),
                            win.IDNO => _ = win.MessageBoxW(hwnd, W("YES"), W("NO"), win.MB_OKCANCEL),
                            else => std.log.debug("Unexpected result from messagebox: {}", .{rsp}),
                        }

                        _ = win.ShowWindow(hwnd, .{});
                        _ = win.ShowWindow(hwnd, .{ .SHOWNOACTIVATE = 1 });
                    },

                    else => {
                        std.log.debug("Unknown menu command: {}", .{command});
                    },
                }
            }
            return 0;
        },

        win.WM_NCHITTEST => {
            return win.HTNOWHERE;
        },

        else => {
            return win.DefWindowProcW(hwnd, uMsg, wParam, lParam);
        },
    }
}

fn handle_window_resize(width: c_int, height: c_int) void {
    gl.viewport(0, 0, width, height);
    gl.matrixMode(gl.PROJECTION);
    gl.loadIdentity();
    gl.ortho(0, @floatFromInt(width), 0, @floatFromInt(height), -1, 1);
    gl.matrixMode(gl.MODELVIEW);
}

fn show_tray_context_menu(hwnd: win.HWND, pos: win.POINT) void {
    if (win.LoadMenuW(g_instance, win.MAKEINTRESOURCEW(win.IDC_TRAY_CONTEXT_MENU))) |menu| {
        defer _ = win.DestroyMenu(menu);

        if (win.GetSubMenu(menu, 0)) |sub_menu| {
            _ = win.SetForegroundWindow(hwnd);

            var uflags: win.UINT = win.TPM_RIGHTBUTTON;
            if (win.GetSystemMetrics(.MENUDROPALIGNMENT) != 0) {
                uflags |= win.TPM_RIGHTALIGN;
            } else {
                uflags |= win.TPM_LEFTALIGN;
            }

            _ = win.TrackPopupMenuEx(sub_menu, uflags, pos.x, pos.y, hwnd, null);
        }
    } else {
        std.log.debug("Failed to load menu", .{});
    }
}

pub fn draw(hwnd: win.HWND) !void {
    gl.clearColor(0, 0, 0, 0.0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

    const wwidth = @as(gl.GLfloat, @floatFromInt(window_width));
    const wheight = @as(gl.GLfloat, @floatFromInt(window_height));

    gl.loadIdentity();

    gl.enable(gl.LINE_SMOOTH);
    gl.lineWidth(10);

    gl.begin(gl.LINES);
    {
        gl.vertex2f(wwidth * 0.1, wheight * 0.4);
        gl.vertex2f(wwidth * 0.9, wheight * 0.6);
    }
    gl.end();

    gl.flush();

    const dc = win.GetDC(hwnd);
    defer _ = win.ReleaseDC(hwnd, dc);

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
    // text_y_pos += text_size;/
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

fn gl_debug_callback(source: gl.GLenum, msg_type: gl.GLenum, id: gl.GLuint, severity: gl.GLenum, length: gl.GLsizei, message: [*:0]const gl.GLchar, userParam: ?*const anyopaque) callconv(.C) void {
    _ = source;
    _ = id;
    _ = length;
    _ = userParam;

    std.log.debug("GL DEBUG CALLBACK: {s} type = 0x{x}, severity = 0x{x}, message = \"{s}\"", .{
        if (msg_type == gl.DEBUG_TYPE_ERROR) "** GL ERROR **" else "",
        msg_type,
        severity,
        message,
    });

    @panic("GL error");
}

test {
    std.testing.refAllDeclsRecursive(@This());
}
