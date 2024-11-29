const std = @import("std");
const assert = std.debug.assert;
const dlog = std.log.debug;
const elog = std.log.err;
const ilog = std.log.info;
const math = std.math;
const W = std.unicode.utf8ToUtf16LeStringLiteral;

const overlay = @import("overlay.zig");
const renderer = overlay.renderer;

const builtin = @import("builtin");

const gll = @import("glloader.zig");
const gl = gll.gl;
const wgl = gll.wgl;

const win = @import("windows/windows.zig");
const WM_APP_NOTIFYCALLBACK = win.WM_APP + 1;

const allocators = @import("allocators.zig");
const frame_allocator = allocators.frame_allocator;
const gpa = allocators.gpa;

const Hotkey_Action = enum(c_int) {
    Toggle_Edit,
    Quit,
    Pause_Graph,
    Toggle_Debug_Render,

    pub fn as_int(this: @This()) c_int {
        return @intFromEnum(this);
    }

    pub fn from_int(v: anytype) @This() {
        return @enumFromInt(v);
    }
};

var window_width: c_int = undefined;
var window_height: c_int = undefined;

const bar_width = 50;
var bar_offset: i32 = 0;

var g_instance: win.HINSTANCE = undefined;
var icon: win.HICON = undefined;
var icon_mono: win.HICON = undefined;

var nid = win.NOTIFYICONDATAW{
    .uFlags = win.NIF_ICON | win.NIF_MESSAGE | win.NIF_TIP | win.NIF_SHOWTIP | win.NIF_GUID,
    .uCallbackMessage = WM_APP_NOTIFYCALLBACK,
    .uID = 0,
    .DUMMYUNIONNAME = .{ .uVersion = win.NOTIFYICON_VERSION_4 },
};

var gl_context: ?win.HGLRC = null;

var input_state = overlay.Input_State{};

pub export fn wWinMain(instance: win.HINSTANCE, prev_instance: ?win.HINSTANCE, cmd_line: win.PWSTR, cmd_show: win.INT) callconv(.C) win.INT {
    _ = prev_instance;
    _ = cmd_line;

    g_instance = instance;

    if (win.AttachConsole(win.ATTACH_PARENT_PROCESS) == 0) {
        if (win.CreateFileW(W("nul"), win.GENERIC_READ | win.GENERIC_WRITE, 0, null, win.OPEN_EXISTING, win.FILE_ATTRIBUTE_NORMAL, null)) |nul_handle| {
            _ = win.SetStdHandle(win.STD_INPUT_HANDLE, nul_handle);
            _ = win.SetStdHandle(win.STD_OUTPUT_HANDLE, nul_handle);
            _ = win.SetStdHandle(win.STD_ERROR_HANDLE, nul_handle);
        } else {
            _ = win.MessageBoxW(null, W("Failed to attach default streams"), W("Error"), win.MB_ICONERROR);
            return 1;
        }
    }

    zmain(instance, cmd_show) catch |err| {
        elog("{s}", .{@errorName(err)});
        if (@errorReturnTrace()) |trace| {
            std.debug.dumpStackTrace(trace.*);
        }
        return 1;
    };

    return 0;
}

pub fn zmain(instance: win.HINSTANCE, cmd_show: win.INT) !void {
    var gl_lib: win.HMODULE = undefined;
    if (win.LoadLibraryW(W("Opengl32"))) |lib| {
        gl_lib = lib;
    } else {
        elog("Failed to load Opengl library", .{});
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
        .hCursor = @ptrCast(win.LoadImageW(null, win.IDC_ARROW, win.IMAGE_CURSOR, 0, 0, win.LR_DEFAULTSIZE | win.LR_SHARED)),
        .hIcon = null,
    };

    if (win.RegisterClassExW(&window_class) == 0) {
        try win.report_error();
    }

    const screen_width = win.GetSystemMetrics(.CXSCREEN);
    const screen_height = win.GetSystemMetrics(.CYSCREEN);

    dlog("Screen dimensions: {},{}", .{ screen_width, screen_height });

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

    if (win.CreateWindowExW(ex_style, window_class.lpszClassName, W("ZOverlay"), style, 0, 0, screen_width + 1, screen_height, null, null, instance, null)) |handle| {
        window_handle = handle;
    } else {
        try win.report_error();
    }

    if (win.LoadImageW(instance, win.MAKEINTRESOURCEW(win.IDI_TRAY_ICON), win.IMAGE_ICON, 0, 0, win.LR_DEFAULTSIZE | win.LR_SHARED)) |ihandle| {
        icon = @ptrCast(ihandle);
    } else {
        elog("Failed to load icon", .{});
        return error.Win32_Error;
    }

    if (win.LoadImageW(instance, win.MAKEINTRESOURCEW(win.IDI_TRAY_ICON_MONO), win.IMAGE_ICON, 0, 0, win.LR_DEFAULTSIZE | win.LR_SHARED)) |ihandle| {
        icon_mono = @ptrCast(ihandle);
    } else {
        elog("Failed to load icon", .{});
        return error.Win32_Error;
    }

    // If we crashed previously, the shell icon might still be there and we will crash trying to recreate it...
    // So try to remove it just in case.
    _ = win.Shell_NotifyIconW(win.NIM_DELETE, &nid);

    nid.hWnd = window_handle;
    nid.hIcon = icon_mono;
    _ = win.LoadStringW(instance, win.IDS_TRAY_TIP, @ptrCast(&nid.szTip), nid.szTip.len);

    var icon_result = win.Shell_NotifyIconW(win.NIM_ADD, &nid);
    assert(icon_result != 0);

    icon_result = win.Shell_NotifyIconW(win.NIM_SETVERSION, &nid);
    assert(icon_result != 0);

    defer _ = win.Shell_NotifyIconW(win.NIM_DELETE, &nid);

    _ = win.SetLayeredWindowAttributes(window_handle, 0, 0, 0);

    _ = win.ShowWindow(window_handle, @bitCast(cmd_show));
    _ = win.ShowWindow(window_handle, .{ .SHOWNOACTIVATE = 1 });

    // Handle transparency when EX_TRANSPARENT is set
    const margins = win.MARGINS.init(-1);
    _ = win.DwmExtendFrameIntoClientArea(window_handle, &margins);

    const dc = win.GetDC(window_handle).?;

    const pixel_format = try wgl.choose_pixel_format(dc, .{});
    if (pixel_format == 0) {
        return error.GL_Error;
    }

    var pfd: win.PIXELFORMATDESCRIPTOR = undefined;
    if (win.DescribePixelFormat(dc, pixel_format, @sizeOf(@TypeOf(pfd)), &pfd) == 0) {
        elog("WGL: Failed to retrieve PFD for selected pixel format", .{});
        return error.GL_Error;
    }

    // dlog("Chosen pixel format: {}", .{pfd});

    if (win.SetPixelFormat(dc, pixel_format, &pfd) == win.FALSE) {
        elog("WGL: Failed to set selected pixel format", .{});
        return error.GL_Error;
    }

    assert(wgl.ARB_create_context);
    assert(wgl.ARB_create_context_profile);

    const attribs = [_]c_int{
        wgl.CONTEXT_MAJOR_VERSION_ARB, 4,
        wgl.CONTEXT_MINOR_VERSION_ARB, 3,
        wgl.CONTEXT_PROFILE_MASK_ARB,  wgl.CONTEXT_COMPATIBILITY_PROFILE_BIT_ARB,
        0,                             0,
    };

    if (wgl.createContextAttribsARB(dc, null, @ptrCast(&attribs))) |context| {
        gl_context = context;
    } else {
        assert(false);
    }

    if (wgl.makeCurrent(dc, gl_context) == win.FALSE) {
        elog("Failed to make gl context current", .{});
        return error.GL_Error;
    }

    _ = win.ReleaseDC(window_handle, dc);

    try gl.load_procs(gl_lib);
    try win.report_error();

    gl.enable(gl.DEBUG_OUTPUT);
    gl.debugMessageCallback(gl_debug_callback, null);

    // First time WM_SIZE is send there is no gl context yet, so foce the resize now
    window_width = screen_width;
    window_height = screen_height;
    handle_window_resize(window_width, window_height);

    var profile: gl.GLint = undefined;
    gl.getIntegerv(gl.CONTEXT_PROFILE_MASK, &profile);
    ilog("GL_CONTEXT_PROFILE_MASK: {}", .{profile});

    const gl_vendor_str = gl.getString(gl.VENDOR).?;
    ilog("GL_VENDOR: {s}", .{gl_vendor_str});
    const gl_renderer_str = gl.getString(gl.RENDERER).?;
    ilog("GL_RENDERER: {s}", .{gl_renderer_str});
    const gl_version_str = gl.getString(gl.VERSION).?;
    ilog("GL_VERSION: {s}", .{gl_version_str});
    const glsl_version_str = gl.getString(gl.SHADING_LANGUAGE_VERSION).?;
    ilog("GLSL_VERSION: {s}", .{glsl_version_str});

    var sample_count: gl.GLint = undefined;
    gl.getIntegerv(gl.SAMPLES, &sample_count);
    dlog("GL_SAMPLES: {}", .{sample_count});

    gl.getIntegerv(gl.SAMPLE_BUFFERS, &sample_count);
    dlog("GL_SAMPLE_BUFFERS: {}", .{sample_count});

    if (wgl.swapIntervalEXT(-1) == win.FALSE) return error.Swap_Interval_Error;

    var hotkey_res = win.RegisterHotKey(window_handle, Hotkey_Action.Toggle_Edit.as_int(), win.MOD_CONTROL | win.MOD_NOREPEAT, win.VK_F7);
    assert(hotkey_res != 0);
    hotkey_res = win.RegisterHotKey(window_handle, Hotkey_Action.Quit.as_int(), win.MOD_CONTROL | win.MOD_NOREPEAT, win.VK_F8);
    assert(hotkey_res != 0);

    hotkey_res = win.RegisterHotKey(window_handle, Hotkey_Action.Pause_Graph.as_int(), win.MOD_NOREPEAT, win.VK_F11);
    assert(hotkey_res != 0);

    hotkey_res = win.RegisterHotKey(window_handle, Hotkey_Action.Toggle_Debug_Render.as_int(), win.MOD_NOREPEAT, win.VK_F10);
    assert(hotkey_res != 0);

    renderer.init(@intCast(screen_width - 1), @intCast(screen_height));
    try overlay.init(window_handle, .{ .x = screen_width - 1, .y = screen_height });

    var msg: win.MSG = undefined;
    var was_connected = false;

    var qpf_int: i64 = undefined;
    const qpf_res = win.QueryPerformanceFrequency(&qpf_int);
    assert(qpf_res != 0);
    const qpf: f64 = @as(f64, @floatFromInt(qpf_int)) / 1000.0;

    var last_update_time: i64 = undefined;
    var qpc_res = win.QueryPerformanceCounter(&last_update_time);
    assert(qpc_res != 0);

    running: while (true) {
        while (win.PeekMessageW(&msg, null, 0, 0, .{ .REMOVE = 1 }) == win.TRUE) {
            _ = win.TranslateMessage(&msg);
            _ = win.DispatchMessageW(&msg);

            if (msg.message == win.WM_QUIT) {
                break :running;
            }
        }

        var current_time: i64 = undefined;
        qpc_res = win.QueryPerformanceCounter(&current_time);
        assert(qpc_res != 0);
        const dt = (@as(f64, @floatFromInt(current_time - last_update_time)) / qpf) / 1000;
        last_update_time = current_time;

        overlay.update(dt, &input_state);

        input_state.reset();

        const is_connected = overlay.irsdk.has_connection();
        if (is_connected != was_connected) {
            update_tray_icon(is_connected);
        }
        was_connected = is_connected;

        renderer.begin(window_handle);
        overlay.draw();
        renderer.end(window_handle);
    }

    overlay.deinit();

    if (builtin.mode == .Debug) {
        _ = allocators.detectLeaks();
    }
}

fn update_tray_icon(connected: bool) void {
    nid.hIcon = if (connected) icon else icon_mono;
    const icon_result = win.Shell_NotifyIconW(win.NIM_MODIFY, &nid);
    assert(icon_result != 0);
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

            dlog("Resized window to: {},{}", .{ window_width, window_height });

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

        win.WM_HOTKEY => {
            const action = Hotkey_Action.from_int(wParam);
            switch (action) {
                .Toggle_Edit => overlay.toggle_edit_mode(),
                .Quit => win.PostQuitMessage(0),
                .Pause_Graph => input_state.debug_pause_graph = !input_state.debug_pause_graph,
                .Toggle_Debug_Render => renderer._debug_render = !renderer._debug_render,
            }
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

                else => {},
            }
            return 0;
        },

        win.WM_COMMAND => {
            if (win.HIWORD(wParam) == 0) { // Menu command
                const command = win.LOWORD(wParam);
                switch (command) {
                    win.IDM_EXIT => {
                        win.PostQuitMessage(0);
                    },

                    win.IDM_EDIT => {
                        overlay.toggle_edit_mode();
                    },

                    win.IDM_SETTINGS => {
                        const rsp = win.MessageBoxW(hwnd, W("No"), W("Settings"), win.MB_YESNO | win.MB_ICONHAND);
                        switch (rsp) {
                            win.IDYES => _ = win.MessageBoxW(hwnd, W("OK"), W("OK"), win.MB_OK | win.MB_ICONQUESTION),
                            win.IDNO => _ = win.MessageBoxW(hwnd, W("YES"), W("NO"), win.MB_OKCANCEL),
                            else => dlog("Unexpected result from messagebox: {}", .{rsp}),
                        }
                    },

                    else => {
                        dlog("Unknown menu command: {}", .{command});
                    },
                }
            }
            return 0;
        },

        win.WM_SETCURSOR => {
            _ = win.SetCursor(overlay.current_cursor);
            return win.TRUE;
        },

        win.WM_LBUTTONDOWN => {
            input_state.lbutton_down = true;
            input_state.lbutton_pressed = true;
            return 0;
        },

        win.WM_LBUTTONUP => {
            input_state.lbutton_pressed = false;
            input_state.lbutton_released = true;
            return 0;
        },

        win.WM_MOUSEMOVE => {
            input_state.mouse_pos = .{ .x = win.GET_X_LPARAM(lParam), .y = window_height - win.GET_Y_LPARAM(lParam) };
            return 0;
        },

        // win.WM_NCHITTEST => {
        //     return win.HTNOWHERE;
        // },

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

            const checked_flag: win.UINT = if (overlay.edit_mode) win.MF_CHECKED else win.MF_UNCHECKED;

            _ = win.CheckMenuItem(sub_menu, win.IDM_EDIT, win.MF_BYCOMMAND | checked_flag);

            var uflags: win.UINT = win.TPM_RIGHTBUTTON;
            if (win.GetSystemMetrics(.MENUDROPALIGNMENT) != 0) {
                uflags |= win.TPM_RIGHTALIGN;
            } else {
                uflags |= win.TPM_LEFTALIGN;
            }

            _ = win.TrackPopupMenuEx(sub_menu, uflags, pos.x, pos.y, hwnd, null);
        }
    } else {
        dlog("Failed to load menu", .{});
    }
}

fn gl_debug_callback(source: gl.GLenum, msg_type: gl.GLenum, id: gl.GLuint, severity: gl.GLenum, length: gl.GLsizei, message: [*:0]const gl.GLchar, userParam: ?*const anyopaque) callconv(.C) void {
    _ = source;
    _ = id;
    _ = length;
    _ = userParam;

    dlog("GL DEBUG CALLBACK: {s} type = 0x{x}, severity = 0x{x}, message = \"{s}\"", .{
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
