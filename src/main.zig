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

var window_width: i64 = undefined;
var window_height: i64 = undefined;

const bar_width = 50;
var bar_offset: i32 = 0;

const frame_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
const frame_allocator = frame_arena.allocator();

var gpa = std.heap.GeneralPurposeAllocator(.{}){};
const allocator = gpa.allocator();

const notify_icon_guid = win.GUID.init("3aa4079d-a9fe-4ebe-bede-686ea4077cdf");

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

    var window_icon: win.HICON = undefined;
    if (win.LoadImageW(instance, win.MAKEINTRESOURCEW(win.IDI_TRAY_ICON), win.IMAGE_ICON, 0, 0, win.LR_DEFAULTSIZE)) |ihandle| {
        window_icon = @ptrCast(ihandle);
    } else {
        std.log.err("Failed to load icon", .{});
        return error.Win32_Error;
    }

    const window_class = win.WNDCLASSEXW{
        .style = .{ .HREDRAW = 1, .VREDRAW = 1, .OWNDC = 1 },
        .lpfnWndProc = window_proc,
        .hInstance = instance,
        .hbrBackground = @ptrFromInt(0),
        .lpszClassName = W("IRZOVWC"),
        .hCursor = win.LoadCursorW(null, win.IDC_ARROW),
        .hIcon = window_icon,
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
        .TOOLWINDOW = 1,
    };
    const style = win.WINDOW_STYLE{
        .POPUP = 1,
    };

    var window_handle: win.HWND = undefined;

    try win.report_error();

    if (win.CreateWindowExW(ex_style, window_class.lpszClassName, W("ZOverlay"), style, 0, 0, screen_width - 1, screen_height, null, null, instance, null)) |handle| {
        window_handle = handle;
    } else {
        try win.report_error();
    }

    var nid = win.NOTIFYICONDATAW{
        .hWnd = window_handle,
        .uFlags = win.NIF_ICON | win.NIF_MESSAGE | win.NIF_TIP | win.NIF_SHOWTIP | win.NIF_GUID,
        .uCallbackMessage = WM_APP_NOTIFYCALLBACK,
        .hIcon = window_icon,
        .guidItem = notify_icon_guid,
        .DUMMYUNIONNAME = .{ .uVersion = win.NOTIFYICON_VERSION_4 },
    };

    // If we crashed previously, the shell icon might still be there and we will crash trying to recreate it...
    // So try to remove it just in case.
    _ = win.Shell_NotifyIconW(win.NIM_DELETE, &nid);

    _ = win.LoadStringW(instance, win.IDS_TRAY_TIP, @ptrCast(&nid.szTip), nid.szTip.len);

    var icon_result = win.Shell_NotifyIconW(win.NIM_ADD, &nid);
    std.debug.assert(icon_result != 0);

    icon_result = win.Shell_NotifyIconW(win.NIM_SETVERSION, &nid);
    std.debug.assert(icon_result != 0);

    defer _ = win.Shell_NotifyIconW(win.NIM_DELETE, &nid);

    _ = win.SetLayeredWindowAttributes(window_handle, 0, 0, 0);

    try update_window_transparency(window_handle);

    _ = win.ShowWindow(window_handle, @bitCast(cmd_show));
    _ = win.ShowWindow(window_handle, .{ .SHOWNORMAL = 1 });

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
        wgl.CONTEXT_MINOR_VERSION_ARB, 1,
        wgl.CONTEXT_PROFILE_MASK_ARB,  wgl.CONTEXT_COMPATIBILITY_PROFILE_BIT_ARB,
        0,                             0,
    };

    var gl_context: win.HGLRC = undefined;
    if (wgl.createContextAttribsARB(dc, null, @ptrCast(&attribs))) |context| {
        gl_context = context;
    } else {
        std.debug.assert(false);
    }

    if (wgl.makeCurrent(dc, gl_context) == win.FALSE) {
        std.log.err("Failed to make gl context current", .{});
        return error.GL_Error;
    }

    try gl.load_procs(gl_lib);
    try win.report_error();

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

    running: while (true) {
        while (win.PeekMessageW(&msg, null, 0, 0, .{ .REMOVE = 1 }) == win.TRUE) {
            _ = win.TranslateMessage(&msg);
            _ = win.DispatchMessageW(&msg);

            if (msg.message == win.WM_QUIT) {
                break :running;
            }
        }

        irsdk.update();
        try draw(window_handle);
    }

    if (builtin.mode == .Debug) {
        _ = gpa.detectLeaks();
    }
}

fn update_window_transparency(window_handle: win.HWND) !void {
    var composition: win.BOOL = undefined;
    if (win.DwmIsCompositionEnabled(&composition) != win.S_OK or composition == win.FALSE) {
        std.log.err("Dwm composition not enabled", .{});
        return error.Win32_Error;
    }

    var colorization: win.DWORD = undefined;
    var opaque_blend: win.BOOL = undefined;

    if (win.DwmGetColorizationColor(&colorization, &opaque_blend) != win.S_OK or opaque_blend == win.FALSE) {
        std.log.err("Dwm failed to get colorization color", .{});
        return error.Win32_Error;
    }

    const region = win.CreateRectRgn(0, 0, -1, -1);
    var bb = win.DWM_BLURBEHIND{
        .dwFlags = win.DWM_BB_ENABLE | win.DWM_BB_BLURREGION,
        .hRgnBlur = region,
        .fEnable = win.TRUE,
    };
    _ = win.DwmEnableBlurBehindWindow(window_handle, &bb);
    _ = win.DeleteObject(region);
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
            const new_size: packed struct { height: win.WORD, width: win.WORD, pad: win.DWORD } = @bitCast(lParam);

            window_width = new_size.width;
            window_height = new_size.height;

            return 1;
        },

        win.WM_PAINT => {
            _ = win.ValidateRect(hwnd, null);
            return 0;
        },

        win.WM_KEYDOWN => {
            const vk: win.VIRTUAL_KEY = @enumFromInt(wParam);
            if (vk == win.VK_F7 or vk == win.VK_ESCAPE) {
                _ = win.DestroyWindow(hwnd);
            }
            return 1;
        },

        win.WM_SYSKEYDOWN => {
            std.log.debug("Syskey down", .{});
            return 0;
        },

        win.WM_DESTROY => {
            win.PostQuitMessage(0);
            return 0;
        },

        win.WM_DWMCOMPOSITIONCHANGED, win.WM_DWMCOLORIZATIONCOLORCHANGED => {
            update_window_transparency(hwnd) catch {
                @panic("Unable to update window transparency");
            };
            return 0;
        },

        WM_APP_NOTIFYCALLBACK => {
            const event = win.LOWORD(lParam);

            switch (event) {
                win.WM_CONTEXTMENU => {
                    show_tray_context_menu(hwnd, win.POINT{ .x = win.LOWORD(wParam), .y = win.HIWORD(wParam) });
                },

                win.NIN_SELECT => {
                    _ = win.SetForegroundWindow(hwnd);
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
                    },

                    else => {
                        std.log.debug("Unknown menu command: {}", .{command});
                    },
                }
            }
            return 0;
        },

        win.WM_LBUTTONDOWN => {
            std.log.debug("Mouse down", .{});
            return 0;
        },

        win.WM_MOUSEMOVE => {
            const x = win.LOWORD(lParam);
            const y = win.HIWORD(lParam);
            std.log.debug("Mouse move: {},{}", .{ x, y });
            return 0;
        },

        win.WM_NOTIFY => {
            std.log.debug("WM_NOTIFY...", .{});
            return 0;
        },

        win.WM_CONTEXTMENU => {
            std.log.debug("WM_CONTEXTMENU...", .{});
            return 0;
        },

        else => {
            return win.DefWindowProcW(hwnd, uMsg, wParam, lParam);
        },
    }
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
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

    gl.begin(gl.TRIANGLES);
    gl.color4f(1.0, 0.0, 0.0, 0.8);
    gl.vertex2f(0, 1);
    gl.color3f(0.0, 1.0, 0.0);
    gl.vertex2f(0.87, -0.5);
    gl.color3f(0.0, 0.0, 1.0);
    gl.vertex2f(-0.87, -0.5);
    gl.end();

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

test {
    std.testing.refAllDeclsRecursive(@This());
}
