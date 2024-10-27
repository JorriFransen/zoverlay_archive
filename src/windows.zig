const std = @import("std");
const zeroinit = std.mem.zeroes;

const win_c = @cImport(@cInclude("windows.h"));

pub const ZOverlay_Error = error{
    Win32_Error,
    GL_Error,
};

pub const WORD = i16;
pub const DWORD = i32;
pub const CHAR = u8;
pub const WCHAR = u16;
pub const INT = c_int;
pub const SIZE_T = usize;
pub const BOOL = i32;
pub const LONG_PTR = i64;
pub const COLORREF = DWORD;
pub const BYTE = u8;

pub const LANGID = u16;

pub const LPCSTR = [*:0]const CHAR;
pub const PWSTR = [*:0]WCHAR;
pub const LPCWSTR = [*:0]const WCHAR;

pub const HMODULE = *opaque {};
pub const HANDLE = *opaque {};
pub const HINSTANCE = *opaque {};
pub const HWND = *opaque {};
pub const HDC = *opaque {};
pub const HGLRC = *opaque {};
pub const HICON = *opaque {};
pub const HCURSOR = HICON;
pub const HBRUSH = *opaque {};
pub const HMENU = *opaque {};
pub const HRESULT = i32;
pub const HGDIOBJ = *opaque {};
pub const HRGN = HGDIOBJ;

pub const WPARAM = usize;
pub const LPARAM = isize;
pub const LRESULT = isize;

pub const PROC = *const fn () callconv(.C) isize;
pub const FARPROC = PROC;
pub const WNDPROC = *const fn (p0: ?HWND, p1: u32, p2: WPARAM, p3: LPARAM) callconv(.C) LRESULT;

pub const TRUE: BOOL = 1;
pub const FALSE: BOOL = 0;
pub const FORMAT_MESSAGE_FROM_SYSTEM = 0x00001000;
pub const FORMAT_MESSAGE_IGNORE_INSERTS = 0x00000200;
pub const LANG_NEUTRAL = 0;
pub const SUBLANG_DEFAULT = 1;
pub const CW_USEDEFAULT = @as(i32, -2147483648);
pub const HWND_TOPMOST = std.zig.c_translation.cast(HWND, -1);

pub const FILE_MAP_WRITE = FILE_MAP{ .WRITE = 1 };
pub const FILE_MAP_READ = FILE_MAP{ .READ = 1 };
pub const FILE_MAP_ALL_ACCESS = FILE_MAP{ .COPY = 1, .WRITE = 1, .READ = 1, ._3 = 1, ._4 = 1, ._16 = 1, ._17 = 1, ._18 = 1, ._19 = 1 };

pub const FILE_MAP_EXECUTE = FILE_MAP{ .EXECUTE = 1 };
pub const FILE_MAP_COPY = FILE_MAP{ .COPY = 1 };
pub const FILE_MAP_RESERVE = FILE_MAP{ .RESERVE = 1 };
pub const FILE_MAP_TARGETS_INVALID = FILE_MAP{ .TARGETS_INVALID = 1 };
pub const FILE_MAP_LARGE_PAGES = FILE_MAP{ .LARGE_PAGES = 1 };
pub const SYNCHRONIZE: DWORD = 0x00100000;

pub const COLOR_WINDOW = SYS_COLOR_INDEX.WINDOW;

pub const S_OK: HRESULT = 0x00000000;
pub const E_ABORT: HRESULT = 0x80004004;
pub const E_ACCESSDENIED: HRESULT = 0x80070005;
pub const E_FAIL: HRESULT = 0x80004005;
pub const E_HANDLE: HRESULT = 0x80070006;
pub const E_INVALIDARG: HRESULT = 0x80070057;
pub const E_NOINTERFACE: HRESULT = 0x80004002;
pub const E_NOTIMPL: HRESULT = 0x80004001;
pub const E_OUTOFMEMORY: HRESULT = 0x8007000E;
pub const E_POINTER: HRESULT = 0x80004003;
pub const E_UNEXPECTED: HRESULT = 0x8000FFFF;

pub const IDC_ARROW = std.zig.c_translation.cast(LPCWSTR, 32512);
pub const IDC_IBEAM = std.zig.c_translation.cast(LPCWSTR, 32513);
pub const IDC_WAIT = std.zig.c_translation.cast(LPCWSTR, 32514);
pub const IDC_CROSS = std.zig.c_translation.cast(LPCWSTR, 32515);
pub const IDC_UPARROW = std.zig.c_translation.cast(LPCWSTR, 32516);
pub const IDC_SIZEWSE = std.zig.c_translation.cast(LPCWSTR, 32642);
pub const IDC_SIZEESW = std.zig.c_translation.cast(LPCWSTR, 32643);
pub const IDC_SIZEWE = std.zig.c_translation.cast(LPCWSTR, 32644);
pub const IDC_SIZES = std.zig.c_translation.cast(LPCWSTR, 32645);
pub const IDC_SIZEALL = std.zig.c_translation.cast(LPCWSTR, 32646);
pub const IDC_NO = std.zig.c_translation.cast(LPCWSTR, 32648);
pub const IDC_HAND = std.zig.c_translation.cast(LPCWSTR, 32649);
pub const IDC_APPSTARTING = std.zig.c_translation.cast(LPCWSTR, 32650);
pub const IDC_HELP = std.zig.c_translation.cast(LPCWSTR, 32650);
pub const IDC_PIN = std.zig.c_translation.cast(LPCWSTR, 32671);
pub const IDC_PERSON = std.zig.c_translation.cast(LPCWSTR, 32762);

pub const DWM_BB_ENABLE: u32 = 1;
pub const DWM_BB_BLURREGION: u32 = 2;

pub const GWL_EXSTYLE: c_int = -20;
pub const HTNOWHERE = 0;

pub extern "kernel32" fn CloseHandle(hObject: ?HANDLE) callconv(.C) BOOL;
pub extern "kernel32" fn LoadLibraryW(lpLibFileName: ?LPCWSTR) callconv(.C) ?HMODULE;
pub extern "kernel32" fn FreeLibrary(hLibModule: ?HMODULE) callconv(.C) BOOL;
pub extern "kernel32" fn GetProcAddress(hModule: ?HMODULE, lpProcName: ?LPCSTR) callconv(.C) ?FARPROC;
pub extern "kernel32" fn OpenFileMappingW(dwDesiredAccess: FILE_MAP, bInheritHandle: BOOL, lpName: ?LPCWSTR) callconv(.C) ?HANDLE;
pub extern "kernel32" fn MapViewOfFile(hFileMappingObject: ?HANDLE, dwDesiredAccess: FILE_MAP, dwFileOffsetHigh: DWORD, dwFileOffsetLow: DWORD, dwNumberOfBytesToMap: SIZE_T) callconv(.C) ?*anyopaque;
pub extern "kernel32" fn UnmapViewOfFile(lpBaseAddress: ?*const anyopaque) callconv(.C) BOOL;
pub extern "kernel32" fn OpenEventW(dwDesiredAccess: DWORD, bInheritHandle: BOOL, lpName: ?LPCWSTR) callconv(.C) ?HANDLE;
pub extern "user32" fn DefWindowProcW(hHwnd: ?HWND, Msg: u32, wParam: WPARAM, lParam: LPARAM) callconv(.C) LRESULT;
pub extern "user32" fn GetLastError() callconv(.C) DWORD;
pub extern "user32" fn RegisterClassW(lpWndClass: ?*const WNDCLASSW) callconv(.C) u16;
pub extern "user32" fn RegisterClassExW(param0: ?*const WNDCLASSEXW) callconv(.C) u16;
pub extern "user32" fn CreateWindowExW(dwExStyle: WINDOW_EX_STYLE, lpClassName: ?LPCWSTR, lpWindowName: ?LPCWSTR, dwStyle: WINDOW_STYLE, X: i32, Y: i32, nWidth: i32, nHeight: i32, hWndParent: ?HWND, hMenu: ?HMENU, hInstance: ?HINSTANCE, lpParam: ?*anyopaque) callconv(.C) ?HWND;
pub extern "user32" fn DestroyWindow(hWnd: ?HWND) callconv(.C) BOOL;
pub extern "user32" fn ShowWindow(hWnd: ?HWND, nCmdShow: SHOW_WINDOW_CMD) callconv(.C) BOOL;
pub extern "user32" fn SetWindowPos(hWnd: ?HWND, hWndInsertAfter: ?HWND, X: i32, Y: i32, cx: i32, cy: i32, uFlags: SET_WINDOW_POS_FLAGS) callconv(.C) BOOL;
pub extern "user32" fn PeekMessageW(lpMsg: ?*MSG, hWnd: ?HWND, wMsgFilterMin: u32, wMsgFilterMax: u32, wRemoveMsg: PEEK_MESSAGE_REMOVE_TYPE) callconv(.C) BOOL;
pub extern "user32" fn TranslateMessage(lpMsg: ?*const MSG) callconv(.C) BOOL;
pub extern "user32" fn DispatchMessageW(lpMsg: ?*const MSG) callconv(.C) LRESULT;
pub extern "user32" fn PostQuitMessage(nExitCode: i32) callconv(.C) void;
pub extern "user32" fn GetDC(hHwnd: ?HWND) callconv(.C) ?HDC;
pub extern "user32" fn ReleaseDC(hWnd: ?HWND, hDC: ?HDC) callconv(.C) i32;
pub extern "user32" fn GetSystemMetrics(nIndex: SYSTEM_METRICS_INDEX) callconv(.C) i32;
pub extern "user32" fn LoadCursorW(hInstance: ?HINSTANCE, lpCursorName: LPCWSTR) callconv(.C) ?HCURSOR;
pub extern "user32" fn GetWindowLongPtrW(hWnd: HWND, nIndex: c_int) callconv(.C) LONG_PTR;
pub extern "user32" fn SetWindowLongPtrW(hWnd: HWND, nIndex: c_int, dwNewLong: LONG_PTR) callconv(.C) LONG_PTR;
pub extern "user32" fn SetLayeredWindowAttributes(hWnd: HWND, crKey: COLORREF, bAlpha: BYTE, dwFlags: DWORD) callconv(.C) BOOL;
pub extern "dwmapi" fn DwmIsCompositionEnabled(pfEnabled: ?*BOOL) callconv(.C) HRESULT;
pub extern "dwmapi" fn DwmGetColorizationColor(pcrColorization: *DWORD, pfOpaqueBlend: *BOOL) callconv(.C) HRESULT;
pub extern "dwmapi" fn DwmEnableBlurBehindWindow(hWnd: HWND, pBlurBehind: *const DWM_BLURBEHIND) callconv(.C) HRESULT;
pub extern "gdi32" fn ChoosePixelFormat(hdc: ?HDC, ppfd: ?*const PIXELFORMATDESCRIPTOR) callconv(.C) i32;
pub extern "gdi32" fn SetPixelFormat(hdc: ?HDC, format: i32, ppfd: ?*const PIXELFORMATDESCRIPTOR) callconv(.C) BOOL;
pub extern "gdi32" fn DescribePixelFormat(hdc: ?HDC, iPixelFormat: i32, nBytes: u32, ppfd: ?*PIXELFORMATDESCRIPTOR) callconv(.C) i32;
pub extern "gdi32" fn SwapBuffers(param0: ?HDC) callconv(.C) BOOL;
pub extern "gdi32" fn CreateRectRgn(x1: c_int, y1: c_int, x2: c_int, y2: c_int) callconv(.C) HRGN;
pub extern "gdi32" fn DeleteObject(ho: HGDIOBJ) callconv(.C) BOOL;

pub fn report_error() ZOverlay_Error!void {
    const err: std.os.windows.Win32Error = @enumFromInt(GetLastError());
    var buf_wstr: [614:0]WCHAR = undefined;

    const len = std.os.windows.kernel32.FormatMessageW(FORMAT_MESSAGE_FROM_SYSTEM | FORMAT_MESSAGE_IGNORE_INSERTS, null, err, MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT), &buf_wstr, buf_wstr.len, null);

    const err_str = std.unicode.fmtUtf16Le(buf_wstr[0 .. len - 2]); // Strip newline and carriage return from end.

    std.debug.print("Windows error: {}:{s}: {s}\n", .{ @intFromEnum(err), @tagName(err), err_str });

    return error.Win32_Error;
}

inline fn MAKELANGID(p: c_ushort, s: c_ushort) LANGID {
    return (s << 10) | p;
}

pub const DWM_BLURBEHIND = extern struct {
    dwFlags: u32 align(1) = zeroinit(u32),
    fEnable: BOOL align(1) = zeroinit(BOOL),
    hRgnBlur: ?HRGN align(1) = zeroinit(?HRGN),
    fTransitionOnMaximized: BOOL align(1) = zeroinit(BOOL),
};

pub const MSG = extern struct {
    hwnd: ?HWND,
    message: u32,
    wParam: WPARAM,
    lParam: LPARAM,
    time: u32,
    pt: POINT,
};

pub const POINT = extern struct {
    x: i32,
    y: i32,
};

pub const PEEK_MESSAGE_REMOVE_TYPE = packed struct(u32) {
    REMOVE: u1 = 0,
    NOYIELD: u1 = 0,
    _2: u1 = 0,
    _3: u1 = 0,
    _4: u1 = 0,
    _5: u1 = 0,
    _6: u1 = 0,
    _7: u1 = 0,
    _8: u1 = 0,
    _9: u1 = 0,
    _10: u1 = 0,
    _11: u1 = 0,
    _12: u1 = 0,
    _13: u1 = 0,
    _14: u1 = 0,
    _15: u1 = 0,
    _16: u1 = 0,
    _17: u1 = 0,
    _18: u1 = 0,
    _19: u1 = 0,
    _20: u1 = 0,
    QS_PAINT: u1 = 0,
    QS_SENDMESSAGE: u1 = 0,
    _23: u1 = 0,
    _24: u1 = 0,
    _25: u1 = 0,
    _26: u1 = 0,
    _27: u1 = 0,
    _28: u1 = 0,
    _29: u1 = 0,
    _30: u1 = 0,
    _31: u1 = 0,
};

pub const WNDCLASS_STYLES = packed struct(u32) {
    VREDRAW: u1 = 0,
    HREDRAW: u1 = 0,
    _2: u1 = 0,
    DBLCLKS: u1 = 0,
    _4: u1 = 0,
    OWNDC: u1 = 0,
    CLASSDC: u1 = 0,
    PARENTDC: u1 = 0,
    _8: u1 = 0,
    NOCLOSE: u1 = 0,
    _10: u1 = 0,
    SAVEBITS: u1 = 0,
    BYTEALIGNCLIENT: u1 = 0,
    BYTEALIGNWINDOW: u1 = 0,
    GLOBALCLASS: u1 = 0,
    _15: u1 = 0,
    IME: u1 = 0,
    DROPSHADOW: u1 = 0,
    _18: u1 = 0,
    _19: u1 = 0,
    _20: u1 = 0,
    _21: u1 = 0,
    _22: u1 = 0,
    _23: u1 = 0,
    _24: u1 = 0,
    _25: u1 = 0,
    _26: u1 = 0,
    _27: u1 = 0,
    _28: u1 = 0,
    _29: u1 = 0,
    _30: u1 = 0,
    _31: u1 = 0,
};

pub const WINDOW_STYLE = packed struct(u32) {
    ACTIVECAPTION: u1 = 0,
    _1: u1 = 0,
    _2: u1 = 0,
    _3: u1 = 0,
    _4: u1 = 0,
    _5: u1 = 0,
    _6: u1 = 0,
    _7: u1 = 0,
    _8: u1 = 0,
    _9: u1 = 0,
    _10: u1 = 0,
    _11: u1 = 0,
    _12: u1 = 0,
    _13: u1 = 0,
    _14: u1 = 0,
    _15: u1 = 0,
    TABSTOP: u1 = 0,
    GROUP: u1 = 0,
    THICKFRAME: u1 = 0,
    SYSMENU: u1 = 0,
    HSCROLL: u1 = 0,
    VSCROLL: u1 = 0,
    DLGFRAME: u1 = 0,
    BORDER: u1 = 0,
    MAXIMIZE: u1 = 0,
    CLIPCHILDREN: u1 = 0,
    CLIPSIBLINGS: u1 = 0,
    DISABLED: u1 = 0,
    VISIBLE: u1 = 0,
    MINIMIZE: u1 = 0,
    CHILD: u1 = 0,
    POPUP: u1 = 0,
    // MINIMIZEBOX (bit index 17) conflicts with GROUP
    // MAXIMIZEBOX (bit index 16) conflicts with TABSTOP
    // ICONIC (bit index 29) conflicts with MINIMIZE
    // SIZEBOX (bit index 18) conflicts with THICKFRAME
    // CHILDWINDOW (bit index 30) conflicts with CHILD
};

pub const WINDOW_EX_STYLE = packed struct(u32) {
    DLGMODALFRAME: u1 = 0,
    _1: u1 = 0,
    NOPARENTNOTIFY: u1 = 0,
    TOPMOST: u1 = 0,
    ACCEPTFILES: u1 = 0,
    TRANSPARENT: u1 = 0,
    MDICHILD: u1 = 0,
    TOOLWINDOW: u1 = 0,
    WINDOWEDGE: u1 = 0,
    CLIENTEDGE: u1 = 0,
    CONTEXTHELP: u1 = 0,
    _11: u1 = 0,
    RIGHT: u1 = 0,
    RTLREADING: u1 = 0,
    LEFTSCROLLBAR: u1 = 0,
    _15: u1 = 0,
    CONTROLPARENT: u1 = 0,
    STATICEDGE: u1 = 0,
    APPWINDOW: u1 = 0,
    LAYERED: u1 = 0,
    NOINHERITLAYOUT: u1 = 0,
    NOREDIRECTIONBITMAP: u1 = 0,
    LAYOUTRTL: u1 = 0,
    _23: u1 = 0,
    _24: u1 = 0,
    COMPOSITED: u1 = 0,
    _26: u1 = 0,
    NOACTIVATE: u1 = 0,
    _28: u1 = 0,
    _29: u1 = 0,
    _30: u1 = 0,
    _31: u1 = 0,
};

pub const WNDCLASSW = extern struct {
    style: WNDCLASS_STYLES = zeroinit(WNDCLASS_STYLES),
    lpfnWndProc: ?WNDPROC,
    cbClsExtra: i32 = zeroinit(i32),
    cbWndExtra: i32 = zeroinit(i32),
    hInstance: ?HINSTANCE,
    hIcon: ?HICON = zeroinit(?HICON),
    hCursor: ?HCURSOR = zeroinit(?HCURSOR),
    hbrBackground: ?HBRUSH = zeroinit(?HBRUSH),
    lpszMenuName: ?LPCWSTR = zeroinit(?LPCWSTR),
    lpszClassName: LPCWSTR,
};

pub const WNDCLASSEXW = extern struct {
    cbSize: u32 = @sizeOf(@This()),
    style: WNDCLASS_STYLES = zeroinit(WNDCLASS_STYLES),
    lpfnWndProc: ?WNDPROC = zeroinit(?WNDPROC),
    cbClsExtra: i32 = zeroinit(i32),
    cbWndExtra: i32 = zeroinit(i32),
    hInstance: ?HINSTANCE = zeroinit(?HINSTANCE),
    hIcon: ?HICON = zeroinit(?HICON),
    hCursor: ?HCURSOR = zeroinit(?HCURSOR),
    hbrBackground: ?HBRUSH = zeroinit(?HBRUSH),
    lpszMenuName: ?LPCWSTR = zeroinit(?LPCWSTR),
    lpszClassName: ?LPCWSTR = zeroinit(?LPCWSTR),
    hIconSm: ?HICON = zeroinit(?HICON),
};

pub const PFD_FLAGS = packed struct(u32) {
    DOUBLEBUFFER: u1 = 0,
    STEREO: u1 = 0,
    DRAW_TO_WINDOW: u1 = 0,
    DRAW_TO_BITMAP: u1 = 0,
    SUPPORT_GDI: u1 = 0,
    SUPPORT_OPENGL: u1 = 0,
    GENERIC_FORMAT: u1 = 0,
    NEED_PALETTE: u1 = 0,
    NEED_SYSTEM_PALETTE: u1 = 0,
    SWAP_EXCHANGE: u1 = 0,
    SWAP_COPY: u1 = 0,
    SWAP_LAYER_BUFFERS: u1 = 0,
    GENERIC_ACCELERATED: u1 = 0,
    SUPPORT_DIRECTDRAW: u1 = 0,
    DIRECT3D_ACCELERATED: u1 = 0,
    SUPPORT_COMPOSITION: u1 = 0,
    _16: u1 = 0,
    _17: u1 = 0,
    _18: u1 = 0,
    _19: u1 = 0,
    _20: u1 = 0,
    _21: u1 = 0,
    _22: u1 = 0,
    _23: u1 = 0,
    _24: u1 = 0,
    _25: u1 = 0,
    _26: u1 = 0,
    _27: u1 = 0,
    _28: u1 = 0,
    DEPTH_DONTCARE: u1 = 0,
    DOUBLEBUFFER_DONTCARE: u1 = 0,
    STEREO_DONTCARE: u1 = 0,
};

pub const PFD_PIXEL_TYPE = enum(i8) {
    RGBA = 0,
    COLORINDEX = 1,
};

pub const PFD_LAYER_TYPE = enum(i8) {
    UNDERLAY_PLANE = -1,
    MAIN_PLANE = 0,
    OVERLAY_PLANE = 1,
};

pub const PIXELFORMATDESCRIPTOR = extern struct {
    nSize: u16 = @sizeOf(@This()),
    nVersion: u16 = zeroinit(u16),
    dwFlags: PFD_FLAGS = zeroinit(PFD_FLAGS),
    iPixelType: PFD_PIXEL_TYPE = zeroinit(PFD_PIXEL_TYPE),
    cColorBits: u8 = zeroinit(u8),
    cRedBits: u8 = zeroinit(u8),
    cRedShift: u8 = zeroinit(u8),
    cGreenBits: u8 = zeroinit(u8),
    cGreenShift: u8 = zeroinit(u8),
    cBlueBits: u8 = zeroinit(u8),
    cBlueShift: u8 = zeroinit(u8),
    cAlphaBits: u8 = zeroinit(u8),
    cAlphaShift: u8 = zeroinit(u8),
    cAccumBits: u8 = zeroinit(u8),
    cAccumRedBits: u8 = zeroinit(u8),
    cAccumGreenBits: u8 = zeroinit(u8),
    cAccumBlueBits: u8 = zeroinit(u8),
    cAccumAlphaBits: u8 = zeroinit(u8),
    cDepthBits: u8 = zeroinit(u8),
    cStencilBits: u8 = zeroinit(u8),
    cAuxBuffers: u8 = zeroinit(u8),
    iLayerType: PFD_LAYER_TYPE = zeroinit(PFD_LAYER_TYPE),
    bReserved: u8 = zeroinit(u8),
    dwLayerMask: u32 = zeroinit(u32),
    dwVisibleMask: u32 = zeroinit(u32),
    dwDamageMask: u32 = zeroinit(u32),
};

pub const SYSTEM_METRICS_INDEX = enum(u32) {
    ARRANGE = 56,
    CLEANBOOT = 67,
    CMONITORS = 80,
    CMOUSEBUTTONS = 43,
    CONVERTIBLESLATEMODE = 8195,
    CXBORDER = 5,
    CXCURSOR = 13,
    CXDLGFRAME = 7,
    CXDOUBLECLK = 36,
    CXDRAG = 68,
    CXEDGE = 45,
    // CXFIXEDFRAME = 7, this enum value conflicts with CXDLGFRAME
    CXFOCUSBORDER = 83,
    CXFRAME = 32,
    CXFULLSCREEN = 16,
    CXHSCROLL = 21,
    CXHTHUMB = 10,
    CXICON = 11,
    CXICONSPACING = 38,
    CXMAXIMIZED = 61,
    CXMAXTRACK = 59,
    CXMENUCHECK = 71,
    CXMENUSIZE = 54,
    CXMIN = 28,
    CXMINIMIZED = 57,
    CXMINSPACING = 47,
    CXMINTRACK = 34,
    CXPADDEDBORDER = 92,
    CXSCREEN = 0,
    CXSIZE = 30,
    // CXSIZEFRAME = 32, this enum value conflicts with CXFRAME
    CXSMICON = 49,
    CXSMSIZE = 52,
    CXVIRTUALSCREEN = 78,
    CXVSCROLL = 2,
    CYBORDER = 6,
    CYCAPTION = 4,
    CYCURSOR = 14,
    CYDLGFRAME = 8,
    CYDOUBLECLK = 37,
    CYDRAG = 69,
    CYEDGE = 46,
    // CYFIXEDFRAME = 8, this enum value conflicts with CYDLGFRAME
    CYFOCUSBORDER = 84,
    CYFRAME = 33,
    CYFULLSCREEN = 17,
    CYHSCROLL = 3,
    CYICON = 12,
    CYICONSPACING = 39,
    CYKANJIWINDOW = 18,
    CYMAXIMIZED = 62,
    CYMAXTRACK = 60,
    CYMENU = 15,
    CYMENUCHECK = 72,
    CYMENUSIZE = 55,
    CYMIN = 29,
    CYMINIMIZED = 58,
    CYMINSPACING = 48,
    CYMINTRACK = 35,
    CYSCREEN = 1,
    CYSIZE = 31,
    // CYSIZEFRAME = 33, this enum value conflicts with CYFRAME
    CYSMCAPTION = 51,
    CYSMICON = 50,
    CYSMSIZE = 53,
    CYVIRTUALSCREEN = 79,
    CYVSCROLL = 20,
    CYVTHUMB = 9,
    DBCSENABLED = 42,
    DEBUG = 22,
    DIGITIZER = 94,
    IMMENABLED = 82,
    MAXIMUMTOUCHES = 95,
    MEDIACENTER = 87,
    MENUDROPALIGNMENT = 40,
    MIDEASTENABLED = 74,
    MOUSEPRESENT = 19,
    MOUSEHORIZONTALWHEELPRESENT = 91,
    MOUSEWHEELPRESENT = 75,
    NETWORK = 63,
    PENWINDOWS = 41,
    REMOTECONTROL = 8193,
    REMOTESESSION = 4096,
    SAMEDISPLAYFORMAT = 81,
    SECURE = 44,
    SERVERR2 = 89,
    SHOWSOUNDS = 70,
    SHUTTINGDOWN = 8192,
    SLOWMACHINE = 73,
    STARTER = 88,
    SWAPBUTTON = 23,
    SYSTEMDOCKED = 8196,
    TABLETPC = 86,
    XVIRTUALSCREEN = 76,
    YVIRTUALSCREEN = 77,
};

pub const SHOW_WINDOW_CMD = packed struct(u32) {
    SHOWNORMAL: u1 = 0,
    SHOWMINIMIZED: u1 = 0,
    SHOWNOACTIVATE: u1 = 0,
    SHOWNA: u1 = 0,
    SMOOTHSCROLL: u1 = 0,
    _5: u1 = 0,
    _6: u1 = 0,
    _7: u1 = 0,
    _8: u1 = 0,
    _9: u1 = 0,
    _10: u1 = 0,
    _11: u1 = 0,
    _12: u1 = 0,
    _13: u1 = 0,
    _14: u1 = 0,
    _15: u1 = 0,
    _16: u1 = 0,
    _17: u1 = 0,
    _18: u1 = 0,
    _19: u1 = 0,
    _20: u1 = 0,
    _21: u1 = 0,
    _22: u1 = 0,
    _23: u1 = 0,
    _24: u1 = 0,
    _25: u1 = 0,
    _26: u1 = 0,
    _27: u1 = 0,
    _28: u1 = 0,
    _29: u1 = 0,
    _30: u1 = 0,
    _31: u1 = 0,
    // NORMAL (bit index 0) conflicts with SHOWNORMAL
    // PARENTCLOSING (bit index 0) conflicts with SHOWNORMAL
    // OTHERZOOM (bit index 1) conflicts with SHOWMINIMIZED
    // OTHERUNZOOM (bit index 2) conflicts with SHOWNOACTIVATE
    // SCROLLCHILDREN (bit index 0) conflicts with SHOWNORMAL
    // INVALIDATE (bit index 1) conflicts with SHOWMINIMIZED
    // ERASE (bit index 2) conflicts with SHOWNOACTIVATE
};

pub const SET_WINDOW_POS_FLAGS = packed struct(u32) {
    NOSIZE: u1 = 0,
    NOMOVE: u1 = 0,
    NOZORDER: u1 = 0,
    NOREDRAW: u1 = 0,
    NOACTIVATE: u1 = 0,
    DRAWFRAME: u1 = 0,
    SHOWWINDOW: u1 = 0,
    HIDEWINDOW: u1 = 0,
    NOCOPYBITS: u1 = 0,
    NOOWNERZORDER: u1 = 0,
    NOSENDCHANGING: u1 = 0,
    _11: u1 = 0,
    _12: u1 = 0,
    DEFERERASE: u1 = 0,
    ASYNCWINDOWPOS: u1 = 0,
    _15: u1 = 0,
    _16: u1 = 0,
    _17: u1 = 0,
    _18: u1 = 0,
    _19: u1 = 0,
    _20: u1 = 0,
    _21: u1 = 0,
    _22: u1 = 0,
    _23: u1 = 0,
    _24: u1 = 0,
    _25: u1 = 0,
    _26: u1 = 0,
    _27: u1 = 0,
    _28: u1 = 0,
    _29: u1 = 0,
    _30: u1 = 0,
    _31: u1 = 0,
    // FRAMECHANGED (bit index 5) conflicts with DRAWFRAME
    // NOREPOSITION (bit index 9) conflicts with NOOWNERZORDER
};

pub const FILE_MAP = packed struct(DWORD) {
    COPY: u1 = 0,
    WRITE: u1 = 0,
    READ: u1 = 0,
    _3: u1 = 0,
    _4: u1 = 0,
    EXECUTE: u1 = 0,
    _6: u1 = 0,
    _7: u1 = 0,
    _8: u1 = 0,
    _9: u1 = 0,
    _10: u1 = 0,
    _11: u1 = 0,
    _12: u1 = 0,
    _13: u1 = 0,
    _14: u1 = 0,
    _15: u1 = 0,
    _16: u1 = 0,
    _17: u1 = 0,
    _18: u1 = 0,
    _19: u1 = 0,
    _20: u1 = 0,
    _21: u1 = 0,
    _22: u1 = 0,
    _23: u1 = 0,
    _24: u1 = 0,
    _25: u1 = 0,
    _26: u1 = 0,
    _27: u1 = 0,
    _28: u1 = 0,
    LARGE_PAGES: u1 = 0,
    TARGETS_INVALID: u1 = 0,
    RESERVE: u1 = 0,
};

pub const SYS_COLOR_INDEX = enum(u32) {
    @"3DDKSHADOW" = 21,
    @"3DFACE" = 15,
    @"3DHIGHLIGHT" = 20,
    // @"3DHILIGHT" = 20, this enum value conflicts with @"3DHIGHLIGHT"
    @"3DLIGHT" = 22,
    @"3DSHADOW" = 16,
    ACTIVEBORDER = 10,
    ACTIVECAPTION = 2,
    APPWORKSPACE = 12,
    BACKGROUND = 1,
    // BTNFACE = 15, this enum value conflicts with @"3DFACE"
    // BTNHIGHLIGHT = 20, this enum value conflicts with @"3DHIGHLIGHT"
    // BTNHILIGHT = 20, this enum value conflicts with @"3DHIGHLIGHT"
    // BTNSHADOW = 16, this enum value conflicts with @"3DSHADOW"
    BTNTEXT = 18,
    CAPTIONTEXT = 9,
    // DESKTOP = 1, this enum value conflicts with BACKGROUND
    GRADIENTACTIVECAPTION = 27,
    GRADIENTINACTIVECAPTION = 28,
    GRAYTEXT = 17,
    HIGHLIGHT = 13,
    HIGHLIGHTTEXT = 14,
    HOTLIGHT = 26,
    INACTIVEBORDER = 11,
    INACTIVECAPTION = 3,
    INACTIVECAPTIONTEXT = 19,
    INFOBK = 24,
    INFOTEXT = 23,
    MENU = 4,
    MENUHILIGHT = 29,
    MENUBAR = 30,
    MENUTEXT = 7,
    SCROLLBAR = 0,
    WINDOW = 5,
    WINDOWFRAME = 6,
    WINDOWTEXT = 8,
};

pub const WM = enum(u32) {
    NULL = 0,
    CREATE = 1,
    DESTROY = 2,
    MOVE = 3,
    SIZE = 5,
    ACTIVATE = 6,
    SETFOCUS = 7,
    KILLFOCUS = 8,
    ENABLE = 10,
    SETREDRAW = 11,
    SETTEXT = 12,
    GETTEXT = 13,
    GETTEXTLENGTH = 14,
    PAINT = 15,
    CLOSE = 16,
    QUERYENDSESSION = 17,
    QUIT = 18,
    QUERYOPEN = 19,
    ERASEBKGND = 20,
    SYSCOLORCHANGE = 21,
    ENDSESSION = 22,
    SYSTEMERROR = 23,
    SHOWWINDOW = 24,
    CTLCOLOR = 25,
    WININICHANGE = 26,
    // SETTINGCHANGE = 26,
    DEVMODECHANGE = 27,
    ACTIVATEAPP = 28,
    FONTCHANGE = 29,
    TIMECHANGE = 30,
    CANCELMODE = 31,
    SETCURSOR = 32,
    MOUSEACTIVATE = 33,
    CHILDACTIVATE = 34,
    QUEUESYNC = 35,
    GETMINMAXINFO = 36,
    PAINTICON = 38,
    ICONERASEBKGND = 39,
    NEXTDLGCTL = 40,
    SPOOLERSTATUS = 42,
    DRAWITEM = 43,
    MEASUREITEM = 44,
    DELETEITEM = 45,
    VKEYTOITEM = 46,
    CHARTOITEM = 47,

    SETFONT = 48,
    GETFONT = 49,
    SETHOTKEY = 50,
    GETHOTKEY = 51,
    QUERYDRAGICON = 55,
    COMPAREITEM = 57,
    COMPACTING = 65,
    WINDOWPOSCHANGING = 70,
    WINDOWPOSCHANGED = 71,
    POWER = 72,
    COPYDATA = 74,
    CANCELJOURNAL = 75,
    NOTIFY = 78,
    INPUTLANGCHANGEREQUEST = 80,
    INPUTLANGCHANGE = 81,
    TCARD = 82,
    HELP = 83,
    USERCHANGED = 84,
    NOTIFYFORMAT = 85,
    CONTEXTMENU = 123,
    STYLECHANGING = 124,
    STYLECHANGED = 125,
    DISPLAYCHANGE = 126,
    GETICON = 127,
    SETICON = 128,

    NCCREATE = 129,
    NCDESTROY = 130,
    NCCALCSIZE = 131,
    NCHITTEST = 132,
    NCPAINT = 133,
    NCACTIVATE = 134,
    GETDLGCODE = 135,

    UAHDESTROYWINDOW = 144,
    UAHDRAWMENU = 145,
    UAHDRAWMENUITEM = 146,
    UAHINITMENU = 147,
    UAHMEASUREMENUITEM = 148,
    UAHNCPAINTMENUPOPUP = 149,

    NCMOUSEMOVE = 160,
    NCLBUTTONDOWN = 161,
    NCLBUTTONUP = 162,
    NCLBUTTONDBLCLK = 163,
    NCRBUTTONDOWN = 164,
    NCRBUTTONUP = 165,
    NCRBUTTONDBLCLK = 166,
    NCMBUTTONDOWN = 167,
    NCMBUTTONUP = 168,
    NCMBUTTONDBLCLK = 169,

    // KEYFIRST = 256,
    KEYDOWN = 256,
    KEYUP = 257,
    CHAR = 258,
    DEADCHAR = 259,
    SYSKEYDOWN = 260,
    SYSKEYUP = 261,
    SYSCHAR = 262,
    SYSDEADCHAR = 263,
    KEYLAST = 264,

    IME_STARTCOMPOSITION = 269,
    IME_ENDCOMPOSITION = 270,
    IME_COMPOSITION = 271,
    // IME_KEYLAST = 271,

    INITDIALOG = 272,
    COMMAND = 273,
    SYSCOMMAND = 274,
    TIMER = 275,
    HSCROLL = 276,
    VSCROLL = 277,
    INITMENU = 278,
    INITMENUPOPUP = 279,
    MENUSELECT = 287,
    MENUCHAR = 288,
    ENTERIDLE = 289,

    CTLCOLORMSGBOX = 306,
    CTLCOLOREDIT = 307,
    CTLCOLORLISTBOX = 308,
    CTLCOLORBTN = 309,
    CTLCOLORDLG = 310,
    CTLCOLORSCROLLBAR = 311,
    CTLCOLORSTATIC = 312,

    // MOUSEFIRST = 512,
    MOUSEMOVE = 512,
    LBUTTONDOWN = 513,
    LBUTTONUP = 514,
    LBUTTONDBLCLK = 515,
    RBUTTONDOWN = 516,
    RBUTTONUP = 517,
    RBUTTONDBLCLK = 518,
    MBUTTONDOWN = 519,
    MBUTTONUP = 520,
    MBUTTONDBLCLK = 521,
    MOUSEWHEEL = 522,
    MOUSEHWHEEL = 526,

    PARENTNOTIFY = 528,
    ENTERMENULOOP = 529,
    EXITMENULOOP = 530,
    NEXTMENU = 531,
    SIZING = 532,
    CAPTURECHANGED = 533,
    MOVING = 534,
    POWERBROADCAST = 536,
    DEVICECHANGE = 537,

    MDICREATE = 544,
    MDIDESTROY = 545,
    MDIACTIVATE = 546,
    MDIRESTORE = 547,
    MDINEXT = 548,
    MDIMAXIMIZE = 549,
    MDITILE = 550,
    MDICASCADE = 551,
    MDIICONARRANGE = 552,
    MDIGETACTIVE = 553,
    MDISETMENU = 560,
    ENTERSIZEMOVE = 561,
    EXITSIZEMOVE = 562,
    DROPFILES = 563,
    MDIREFRESHMENU = 564,

    IME_SETCONTEXT = 641,
    IME_NOTIFY = 642,
    IME_CONTROL = 643,
    IME_COMPOSITIONFULL = 644,
    IME_SELECT = 645,
    IME_CHAR = 646,
    IME_KEYDOWN = 656,
    IME_KEYUP = 657,

    MOUSEHOVER = 673,
    NCMOUSELEAVE = 674,
    MOUSELEAVE = 675,

    CUT = 768,
    COPY = 769,
    PASTE = 770,
    CLEAR = 771,
    UNDO = 772,

    RENDERFORMAT = 773,
    RENDERALLFORMATS = 774,
    DESTROYCLIPBOARD = 775,
    DRAWCLIPBOARD = 776,
    PAINTCLIPBOARD = 777,
    VSCROLLCLIPBOARD = 778,
    SIZECLIPBOARD = 779,
    ASKCBFORMATNAME = 780,
    CHANGECBCHAIN = 781,
    HSCROLLCLIPBOARD = 782,
    QUERYNEWPALETTE = 783,
    PALETTEISCHANGING = 784,
    PALETTECHANGED = 785,

    HOTKEY = 786,
    PRINT = 791,
    PRINTCLIENT = 792,

    DWMCOMPOSITIONCHANGED = 798,
    DWMNCRENDERINGCHANGED = 799,
    DWMCOLORIZATIONCOLORCHANGED = 800,

    HANDHELDFIRST = 856,
    HANDHELDLAST = 863,
    PENWINFIRST = 896,
    PENWINLAST = 911,
    COALESCE_FIRST = 912,
    COALESCE_LAST = 927,
    // DDE_FIRST = 992,
    DDE_INITIATE = 992,
    DDE_TERMINATE = 993,
    DDE_ADVISE = 994,
    DDE_UNADVISE = 995,
    DDE_ACK = 996,
    DDE_DATA = 997,
    DDE_REQUEST = 998,
    DDE_POKE = 999,
    DDE_EXECUTE = 1000,
    // DDE_LAST = 1000,

    USER = 1024,
    APP = 32768,
};

pub const VIRTUAL_KEY = enum(u16) {
    @"0" = 48,
    @"1" = 49,
    @"2" = 50,
    @"3" = 51,
    @"4" = 52,
    @"5" = 53,
    @"6" = 54,
    @"7" = 55,
    @"8" = 56,
    @"9" = 57,
    A = 65,
    B = 66,
    C = 67,
    D = 68,
    E = 69,
    F = 70,
    G = 71,
    H = 72,
    I = 73,
    J = 74,
    K = 75,
    L = 76,
    M = 77,
    N = 78,
    O = 79,
    P = 80,
    Q = 81,
    R = 82,
    S = 83,
    T = 84,
    U = 85,
    V = 86,
    W = 87,
    X = 88,
    Y = 89,
    Z = 90,
    LBUTTON = 1,
    RBUTTON = 2,
    CANCEL = 3,
    MBUTTON = 4,
    XBUTTON1 = 5,
    XBUTTON2 = 6,
    BACK = 8,
    TAB = 9,
    CLEAR = 12,
    RETURN = 13,
    SHIFT = 16,
    CONTROL = 17,
    MENU = 18,
    PAUSE = 19,
    CAPITAL = 20,
    KANA = 21,
    // HANGEUL = 21, this enum value conflicts with KANA
    // HANGUL = 21, this enum value conflicts with KANA
    IME_ON = 22,
    JUNJA = 23,
    FINAL = 24,
    HANJA = 25,
    // KANJI = 25, this enum value conflicts with HANJA
    IME_OFF = 26,
    ESCAPE = 27,
    CONVERT = 28,
    NONCONVERT = 29,
    ACCEPT = 30,
    MODECHANGE = 31,
    SPACE = 32,
    PRIOR = 33,
    NEXT = 34,
    END = 35,
    HOME = 36,
    LEFT = 37,
    UP = 38,
    RIGHT = 39,
    DOWN = 40,
    SELECT = 41,
    PRINT = 42,
    EXECUTE = 43,
    SNAPSHOT = 44,
    INSERT = 45,
    DELETE = 46,
    HELP = 47,
    LWIN = 91,
    RWIN = 92,
    APPS = 93,
    SLEEP = 95,
    NUMPAD0 = 96,
    NUMPAD1 = 97,
    NUMPAD2 = 98,
    NUMPAD3 = 99,
    NUMPAD4 = 100,
    NUMPAD5 = 101,
    NUMPAD6 = 102,
    NUMPAD7 = 103,
    NUMPAD8 = 104,
    NUMPAD9 = 105,
    MULTIPLY = 106,
    ADD = 107,
    SEPARATOR = 108,
    SUBTRACT = 109,
    DECIMAL = 110,
    DIVIDE = 111,
    F1 = 112,
    F2 = 113,
    F3 = 114,
    F4 = 115,
    F5 = 116,
    F6 = 117,
    F7 = 118,
    F8 = 119,
    F9 = 120,
    F10 = 121,
    F11 = 122,
    F12 = 123,
    F13 = 124,
    F14 = 125,
    F15 = 126,
    F16 = 127,
    F17 = 128,
    F18 = 129,
    F19 = 130,
    F20 = 131,
    F21 = 132,
    F22 = 133,
    F23 = 134,
    F24 = 135,
    NAVIGATION_VIEW = 136,
    NAVIGATION_MENU = 137,
    NAVIGATION_UP = 138,
    NAVIGATION_DOWN = 139,
    NAVIGATION_LEFT = 140,
    NAVIGATION_RIGHT = 141,
    NAVIGATION_ACCEPT = 142,
    NAVIGATION_CANCEL = 143,
    NUMLOCK = 144,
    SCROLL = 145,
    OEM_NEC_EQUAL = 146,
    // OEM_FJ_JISHO = 146, this enum value conflicts with OEM_NEC_EQUAL
    OEM_FJ_MASSHOU = 147,
    OEM_FJ_TOUROKU = 148,
    OEM_FJ_LOYA = 149,
    OEM_FJ_ROYA = 150,
    LSHIFT = 160,
    RSHIFT = 161,
    LCONTROL = 162,
    RCONTROL = 163,
    LMENU = 164,
    RMENU = 165,
    BROWSER_BACK = 166,
    BROWSER_FORWARD = 167,
    BROWSER_REFRESH = 168,
    BROWSER_STOP = 169,
    BROWSER_SEARCH = 170,
    BROWSER_FAVORITES = 171,
    BROWSER_HOME = 172,
    VOLUME_MUTE = 173,
    VOLUME_DOWN = 174,
    VOLUME_UP = 175,
    MEDIA_NEXT_TRACK = 176,
    MEDIA_PREV_TRACK = 177,
    MEDIA_STOP = 178,
    MEDIA_PLAY_PAUSE = 179,
    LAUNCH_MAIL = 180,
    LAUNCH_MEDIA_SELECT = 181,
    LAUNCH_APP1 = 182,
    LAUNCH_APP2 = 183,
    OEM_1 = 186,
    OEM_PLUS = 187,
    OEM_COMMA = 188,
    OEM_MINUS = 189,
    OEM_PERIOD = 190,
    OEM_2 = 191,
    OEM_3 = 192,
    GAMEPAD_A = 195,
    GAMEPAD_B = 196,
    GAMEPAD_X = 197,
    GAMEPAD_Y = 198,
    GAMEPAD_RIGHT_SHOULDER = 199,
    GAMEPAD_LEFT_SHOULDER = 200,
    GAMEPAD_LEFT_TRIGGER = 201,
    GAMEPAD_RIGHT_TRIGGER = 202,
    GAMEPAD_DPAD_UP = 203,
    GAMEPAD_DPAD_DOWN = 204,
    GAMEPAD_DPAD_LEFT = 205,
    GAMEPAD_DPAD_RIGHT = 206,
    GAMEPAD_MENU = 207,
    GAMEPAD_VIEW = 208,
    GAMEPAD_LEFT_THUMBSTICK_BUTTON = 209,
    GAMEPAD_RIGHT_THUMBSTICK_BUTTON = 210,
    GAMEPAD_LEFT_THUMBSTICK_UP = 211,
    GAMEPAD_LEFT_THUMBSTICK_DOWN = 212,
    GAMEPAD_LEFT_THUMBSTICK_RIGHT = 213,
    GAMEPAD_LEFT_THUMBSTICK_LEFT = 214,
    GAMEPAD_RIGHT_THUMBSTICK_UP = 215,
    GAMEPAD_RIGHT_THUMBSTICK_DOWN = 216,
    GAMEPAD_RIGHT_THUMBSTICK_RIGHT = 217,
    GAMEPAD_RIGHT_THUMBSTICK_LEFT = 218,
    OEM_4 = 219,
    OEM_5 = 220,
    OEM_6 = 221,
    OEM_7 = 222,
    OEM_8 = 223,
    OEM_AX = 225,
    OEM_102 = 226,
    ICO_HELP = 227,
    ICO_00 = 228,
    PROCESSKEY = 229,
    ICO_CLEAR = 230,
    PACKET = 231,
    OEM_RESET = 233,
    OEM_JUMP = 234,
    OEM_PA1 = 235,
    OEM_PA2 = 236,
    OEM_PA3 = 237,
    OEM_WSCTRL = 238,
    OEM_CUSEL = 239,
    OEM_ATTN = 240,
    OEM_FINISH = 241,
    OEM_COPY = 242,
    OEM_AUTO = 243,
    OEM_ENLW = 244,
    OEM_BACKTAB = 245,
    ATTN = 246,
    CRSEL = 247,
    EXSEL = 248,
    EREOF = 249,
    PLAY = 250,
    ZOOM = 251,
    NONAME = 252,
    PA1 = 253,
    OEM_CLEAR = 254,
};

pub const VK_0 = VIRTUAL_KEY.@"0";
pub const VK_1 = VIRTUAL_KEY.@"1";
pub const VK_2 = VIRTUAL_KEY.@"2";
pub const VK_3 = VIRTUAL_KEY.@"3";
pub const VK_4 = VIRTUAL_KEY.@"4";
pub const VK_5 = VIRTUAL_KEY.@"5";
pub const VK_6 = VIRTUAL_KEY.@"6";
pub const VK_7 = VIRTUAL_KEY.@"7";
pub const VK_8 = VIRTUAL_KEY.@"8";
pub const VK_9 = VIRTUAL_KEY.@"9";
pub const VK_A = VIRTUAL_KEY.A;
pub const VK_B = VIRTUAL_KEY.B;
pub const VK_C = VIRTUAL_KEY.C;
pub const VK_D = VIRTUAL_KEY.D;
pub const VK_E = VIRTUAL_KEY.E;
pub const VK_F = VIRTUAL_KEY.F;
pub const VK_G = VIRTUAL_KEY.G;
pub const VK_H = VIRTUAL_KEY.H;
pub const VK_I = VIRTUAL_KEY.I;
pub const VK_J = VIRTUAL_KEY.J;
pub const VK_K = VIRTUAL_KEY.K;
pub const VK_L = VIRTUAL_KEY.L;
pub const VK_M = VIRTUAL_KEY.M;
pub const VK_N = VIRTUAL_KEY.N;
pub const VK_O = VIRTUAL_KEY.O;
pub const VK_P = VIRTUAL_KEY.P;
pub const VK_Q = VIRTUAL_KEY.Q;
pub const VK_R = VIRTUAL_KEY.R;
pub const VK_S = VIRTUAL_KEY.S;
pub const VK_T = VIRTUAL_KEY.T;
pub const VK_U = VIRTUAL_KEY.U;
pub const VK_V = VIRTUAL_KEY.V;
pub const VK_W = VIRTUAL_KEY.W;
pub const VK_X = VIRTUAL_KEY.X;
pub const VK_Y = VIRTUAL_KEY.Y;
pub const VK_Z = VIRTUAL_KEY.Z;
pub const VK_LBUTTON = VIRTUAL_KEY.LBUTTON;
pub const VK_RBUTTON = VIRTUAL_KEY.RBUTTON;
pub const VK_CANCEL = VIRTUAL_KEY.CANCEL;
pub const VK_MBUTTON = VIRTUAL_KEY.MBUTTON;
pub const VK_XBUTTON1 = VIRTUAL_KEY.XBUTTON1;
pub const VK_XBUTTON2 = VIRTUAL_KEY.XBUTTON2;
pub const VK_BACK = VIRTUAL_KEY.BACK;
pub const VK_TAB = VIRTUAL_KEY.TAB;
pub const VK_CLEAR = VIRTUAL_KEY.CLEAR;
pub const VK_RETURN = VIRTUAL_KEY.RETURN;
pub const VK_SHIFT = VIRTUAL_KEY.SHIFT;
pub const VK_CONTROL = VIRTUAL_KEY.CONTROL;
pub const VK_MENU = VIRTUAL_KEY.MENU;
pub const VK_PAUSE = VIRTUAL_KEY.PAUSE;
pub const VK_CAPITAL = VIRTUAL_KEY.CAPITAL;
pub const VK_KANA = VIRTUAL_KEY.KANA;
pub const VK_HANGEUL = VIRTUAL_KEY.KANA;
pub const VK_HANGUL = VIRTUAL_KEY.KANA;
pub const VK_IME_ON = VIRTUAL_KEY.IME_ON;
pub const VK_JUNJA = VIRTUAL_KEY.JUNJA;
pub const VK_FINAL = VIRTUAL_KEY.FINAL;
pub const VK_HANJA = VIRTUAL_KEY.HANJA;
pub const VK_KANJI = VIRTUAL_KEY.HANJA;
pub const VK_IME_OFF = VIRTUAL_KEY.IME_OFF;
pub const VK_ESCAPE = VIRTUAL_KEY.ESCAPE;
pub const VK_CONVERT = VIRTUAL_KEY.CONVERT;
pub const VK_NONCONVERT = VIRTUAL_KEY.NONCONVERT;
pub const VK_ACCEPT = VIRTUAL_KEY.ACCEPT;
pub const VK_MODECHANGE = VIRTUAL_KEY.MODECHANGE;
pub const VK_SPACE = VIRTUAL_KEY.SPACE;
pub const VK_PRIOR = VIRTUAL_KEY.PRIOR;
pub const VK_NEXT = VIRTUAL_KEY.NEXT;
pub const VK_END = VIRTUAL_KEY.END;
pub const VK_HOME = VIRTUAL_KEY.HOME;
pub const VK_LEFT = VIRTUAL_KEY.LEFT;
pub const VK_UP = VIRTUAL_KEY.UP;
pub const VK_RIGHT = VIRTUAL_KEY.RIGHT;
pub const VK_DOWN = VIRTUAL_KEY.DOWN;
pub const VK_SELECT = VIRTUAL_KEY.SELECT;
pub const VK_PRINT = VIRTUAL_KEY.PRINT;
pub const VK_EXECUTE = VIRTUAL_KEY.EXECUTE;
pub const VK_SNAPSHOT = VIRTUAL_KEY.SNAPSHOT;
pub const VK_INSERT = VIRTUAL_KEY.INSERT;
pub const VK_DELETE = VIRTUAL_KEY.DELETE;
pub const VK_HELP = VIRTUAL_KEY.HELP;
pub const VK_LWIN = VIRTUAL_KEY.LWIN;
pub const VK_RWIN = VIRTUAL_KEY.RWIN;
pub const VK_APPS = VIRTUAL_KEY.APPS;
pub const VK_SLEEP = VIRTUAL_KEY.SLEEP;
pub const VK_NUMPAD0 = VIRTUAL_KEY.NUMPAD0;
pub const VK_NUMPAD1 = VIRTUAL_KEY.NUMPAD1;
pub const VK_NUMPAD2 = VIRTUAL_KEY.NUMPAD2;
pub const VK_NUMPAD3 = VIRTUAL_KEY.NUMPAD3;
pub const VK_NUMPAD4 = VIRTUAL_KEY.NUMPAD4;
pub const VK_NUMPAD5 = VIRTUAL_KEY.NUMPAD5;
pub const VK_NUMPAD6 = VIRTUAL_KEY.NUMPAD6;
pub const VK_NUMPAD7 = VIRTUAL_KEY.NUMPAD7;
pub const VK_NUMPAD8 = VIRTUAL_KEY.NUMPAD8;
pub const VK_NUMPAD9 = VIRTUAL_KEY.NUMPAD9;
pub const VK_MULTIPLY = VIRTUAL_KEY.MULTIPLY;
pub const VK_ADD = VIRTUAL_KEY.ADD;
pub const VK_SEPARATOR = VIRTUAL_KEY.SEPARATOR;
pub const VK_SUBTRACT = VIRTUAL_KEY.SUBTRACT;
pub const VK_DECIMAL = VIRTUAL_KEY.DECIMAL;
pub const VK_DIVIDE = VIRTUAL_KEY.DIVIDE;
pub const VK_F1 = VIRTUAL_KEY.F1;
pub const VK_F2 = VIRTUAL_KEY.F2;
pub const VK_F3 = VIRTUAL_KEY.F3;
pub const VK_F4 = VIRTUAL_KEY.F4;
pub const VK_F5 = VIRTUAL_KEY.F5;
pub const VK_F6 = VIRTUAL_KEY.F6;
pub const VK_F7 = VIRTUAL_KEY.F7;
pub const VK_F8 = VIRTUAL_KEY.F8;
pub const VK_F9 = VIRTUAL_KEY.F9;
pub const VK_F10 = VIRTUAL_KEY.F10;
pub const VK_F11 = VIRTUAL_KEY.F11;
pub const VK_F12 = VIRTUAL_KEY.F12;
pub const VK_F13 = VIRTUAL_KEY.F13;
pub const VK_F14 = VIRTUAL_KEY.F14;
pub const VK_F15 = VIRTUAL_KEY.F15;
pub const VK_F16 = VIRTUAL_KEY.F16;
pub const VK_F17 = VIRTUAL_KEY.F17;
pub const VK_F18 = VIRTUAL_KEY.F18;
pub const VK_F19 = VIRTUAL_KEY.F19;
pub const VK_F20 = VIRTUAL_KEY.F20;
pub const VK_F21 = VIRTUAL_KEY.F21;
pub const VK_F22 = VIRTUAL_KEY.F22;
pub const VK_F23 = VIRTUAL_KEY.F23;
pub const VK_F24 = VIRTUAL_KEY.F24;
pub const VK_NAVIGATION_VIEW = VIRTUAL_KEY.NAVIGATION_VIEW;
pub const VK_NAVIGATION_MENU = VIRTUAL_KEY.NAVIGATION_MENU;
pub const VK_NAVIGATION_UP = VIRTUAL_KEY.NAVIGATION_UP;
pub const VK_NAVIGATION_DOWN = VIRTUAL_KEY.NAVIGATION_DOWN;
pub const VK_NAVIGATION_LEFT = VIRTUAL_KEY.NAVIGATION_LEFT;
pub const VK_NAVIGATION_RIGHT = VIRTUAL_KEY.NAVIGATION_RIGHT;
pub const VK_NAVIGATION_ACCEPT = VIRTUAL_KEY.NAVIGATION_ACCEPT;
pub const VK_NAVIGATION_CANCEL = VIRTUAL_KEY.NAVIGATION_CANCEL;
pub const VK_NUMLOCK = VIRTUAL_KEY.NUMLOCK;
pub const VK_SCROLL = VIRTUAL_KEY.SCROLL;
pub const VK_OEM_NEC_EQUAL = VIRTUAL_KEY.OEM_NEC_EQUAL;
pub const VK_OEM_FJ_JISHO = VIRTUAL_KEY.OEM_NEC_EQUAL;
pub const VK_OEM_FJ_MASSHOU = VIRTUAL_KEY.OEM_FJ_MASSHOU;
pub const VK_OEM_FJ_TOUROKU = VIRTUAL_KEY.OEM_FJ_TOUROKU;
pub const VK_OEM_FJ_LOYA = VIRTUAL_KEY.OEM_FJ_LOYA;
pub const VK_OEM_FJ_ROYA = VIRTUAL_KEY.OEM_FJ_ROYA;
pub const VK_LSHIFT = VIRTUAL_KEY.LSHIFT;
pub const VK_RSHIFT = VIRTUAL_KEY.RSHIFT;
pub const VK_LCONTROL = VIRTUAL_KEY.LCONTROL;
pub const VK_RCONTROL = VIRTUAL_KEY.RCONTROL;
pub const VK_LMENU = VIRTUAL_KEY.LMENU;
pub const VK_RMENU = VIRTUAL_KEY.RMENU;
pub const VK_BROWSER_BACK = VIRTUAL_KEY.BROWSER_BACK;
pub const VK_BROWSER_FORWARD = VIRTUAL_KEY.BROWSER_FORWARD;
pub const VK_BROWSER_REFRESH = VIRTUAL_KEY.BROWSER_REFRESH;
pub const VK_BROWSER_STOP = VIRTUAL_KEY.BROWSER_STOP;
pub const VK_BROWSER_SEARCH = VIRTUAL_KEY.BROWSER_SEARCH;
pub const VK_BROWSER_FAVORITES = VIRTUAL_KEY.BROWSER_FAVORITES;
pub const VK_BROWSER_HOME = VIRTUAL_KEY.BROWSER_HOME;
pub const VK_VOLUME_MUTE = VIRTUAL_KEY.VOLUME_MUTE;
pub const VK_VOLUME_DOWN = VIRTUAL_KEY.VOLUME_DOWN;
pub const VK_VOLUME_UP = VIRTUAL_KEY.VOLUME_UP;
pub const VK_MEDIA_NEXT_TRACK = VIRTUAL_KEY.MEDIA_NEXT_TRACK;
pub const VK_MEDIA_PREV_TRACK = VIRTUAL_KEY.MEDIA_PREV_TRACK;
pub const VK_MEDIA_STOP = VIRTUAL_KEY.MEDIA_STOP;
pub const VK_MEDIA_PLAY_PAUSE = VIRTUAL_KEY.MEDIA_PLAY_PAUSE;
pub const VK_LAUNCH_MAIL = VIRTUAL_KEY.LAUNCH_MAIL;
pub const VK_LAUNCH_MEDIA_SELECT = VIRTUAL_KEY.LAUNCH_MEDIA_SELECT;
pub const VK_LAUNCH_APP1 = VIRTUAL_KEY.LAUNCH_APP1;
pub const VK_LAUNCH_APP2 = VIRTUAL_KEY.LAUNCH_APP2;
pub const VK_OEM_1 = VIRTUAL_KEY.OEM_1;
pub const VK_OEM_PLUS = VIRTUAL_KEY.OEM_PLUS;
pub const VK_OEM_COMMA = VIRTUAL_KEY.OEM_COMMA;
pub const VK_OEM_MINUS = VIRTUAL_KEY.OEM_MINUS;
pub const VK_OEM_PERIOD = VIRTUAL_KEY.OEM_PERIOD;
pub const VK_OEM_2 = VIRTUAL_KEY.OEM_2;
pub const VK_OEM_3 = VIRTUAL_KEY.OEM_3;
pub const VK_GAMEPAD_A = VIRTUAL_KEY.GAMEPAD_A;
pub const VK_GAMEPAD_B = VIRTUAL_KEY.GAMEPAD_B;
pub const VK_GAMEPAD_X = VIRTUAL_KEY.GAMEPAD_X;
pub const VK_GAMEPAD_Y = VIRTUAL_KEY.GAMEPAD_Y;
pub const VK_GAMEPAD_RIGHT_SHOULDER = VIRTUAL_KEY.GAMEPAD_RIGHT_SHOULDER;
pub const VK_GAMEPAD_LEFT_SHOULDER = VIRTUAL_KEY.GAMEPAD_LEFT_SHOULDER;
pub const VK_GAMEPAD_LEFT_TRIGGER = VIRTUAL_KEY.GAMEPAD_LEFT_TRIGGER;
pub const VK_GAMEPAD_RIGHT_TRIGGER = VIRTUAL_KEY.GAMEPAD_RIGHT_TRIGGER;
pub const VK_GAMEPAD_DPAD_UP = VIRTUAL_KEY.GAMEPAD_DPAD_UP;
pub const VK_GAMEPAD_DPAD_DOWN = VIRTUAL_KEY.GAMEPAD_DPAD_DOWN;
pub const VK_GAMEPAD_DPAD_LEFT = VIRTUAL_KEY.GAMEPAD_DPAD_LEFT;
pub const VK_GAMEPAD_DPAD_RIGHT = VIRTUAL_KEY.GAMEPAD_DPAD_RIGHT;
pub const VK_GAMEPAD_MENU = VIRTUAL_KEY.GAMEPAD_MENU;
pub const VK_GAMEPAD_VIEW = VIRTUAL_KEY.GAMEPAD_VIEW;
pub const VK_GAMEPAD_LEFT_THUMBSTICK_BUTTON = VIRTUAL_KEY.GAMEPAD_LEFT_THUMBSTICK_BUTTON;
pub const VK_GAMEPAD_RIGHT_THUMBSTICK_BUTTON = VIRTUAL_KEY.GAMEPAD_RIGHT_THUMBSTICK_BUTTON;
pub const VK_GAMEPAD_LEFT_THUMBSTICK_UP = VIRTUAL_KEY.GAMEPAD_LEFT_THUMBSTICK_UP;
pub const VK_GAMEPAD_LEFT_THUMBSTICK_DOWN = VIRTUAL_KEY.GAMEPAD_LEFT_THUMBSTICK_DOWN;
pub const VK_GAMEPAD_LEFT_THUMBSTICK_RIGHT = VIRTUAL_KEY.GAMEPAD_LEFT_THUMBSTICK_RIGHT;
pub const VK_GAMEPAD_LEFT_THUMBSTICK_LEFT = VIRTUAL_KEY.GAMEPAD_LEFT_THUMBSTICK_LEFT;
pub const VK_GAMEPAD_RIGHT_THUMBSTICK_UP = VIRTUAL_KEY.GAMEPAD_RIGHT_THUMBSTICK_UP;
pub const VK_GAMEPAD_RIGHT_THUMBSTICK_DOWN = VIRTUAL_KEY.GAMEPAD_RIGHT_THUMBSTICK_DOWN;
pub const VK_GAMEPAD_RIGHT_THUMBSTICK_RIGHT = VIRTUAL_KEY.GAMEPAD_RIGHT_THUMBSTICK_RIGHT;
pub const VK_GAMEPAD_RIGHT_THUMBSTICK_LEFT = VIRTUAL_KEY.GAMEPAD_RIGHT_THUMBSTICK_LEFT;
pub const VK_OEM_4 = VIRTUAL_KEY.OEM_4;
pub const VK_OEM_5 = VIRTUAL_KEY.OEM_5;
pub const VK_OEM_6 = VIRTUAL_KEY.OEM_6;
pub const VK_OEM_7 = VIRTUAL_KEY.OEM_7;
pub const VK_OEM_8 = VIRTUAL_KEY.OEM_8;
pub const VK_OEM_AX = VIRTUAL_KEY.OEM_AX;
pub const VK_OEM_102 = VIRTUAL_KEY.OEM_102;
pub const VK_ICO_HELP = VIRTUAL_KEY.ICO_HELP;
pub const VK_ICO_00 = VIRTUAL_KEY.ICO_00;
pub const VK_PROCESSKEY = VIRTUAL_KEY.PROCESSKEY;
pub const VK_ICO_CLEAR = VIRTUAL_KEY.ICO_CLEAR;
pub const VK_PACKET = VIRTUAL_KEY.PACKET;
pub const VK_OEM_RESET = VIRTUAL_KEY.OEM_RESET;
pub const VK_OEM_JUMP = VIRTUAL_KEY.OEM_JUMP;
pub const VK_OEM_PA1 = VIRTUAL_KEY.OEM_PA1;
pub const VK_OEM_PA2 = VIRTUAL_KEY.OEM_PA2;
pub const VK_OEM_PA3 = VIRTUAL_KEY.OEM_PA3;
pub const VK_OEM_WSCTRL = VIRTUAL_KEY.OEM_WSCTRL;
pub const VK_OEM_CUSEL = VIRTUAL_KEY.OEM_CUSEL;
pub const VK_OEM_ATTN = VIRTUAL_KEY.OEM_ATTN;
pub const VK_OEM_FINISH = VIRTUAL_KEY.OEM_FINISH;
pub const VK_OEM_COPY = VIRTUAL_KEY.OEM_COPY;
pub const VK_OEM_AUTO = VIRTUAL_KEY.OEM_AUTO;
pub const VK_OEM_ENLW = VIRTUAL_KEY.OEM_ENLW;
pub const VK_OEM_BACKTAB = VIRTUAL_KEY.OEM_BACKTAB;
pub const VK_ATTN = VIRTUAL_KEY.ATTN;
pub const VK_CRSEL = VIRTUAL_KEY.CRSEL;
pub const VK_EXSEL = VIRTUAL_KEY.EXSEL;
pub const VK_EREOF = VIRTUAL_KEY.EREOF;
pub const VK_PLAY = VIRTUAL_KEY.PLAY;
pub const VK_ZOOM = VIRTUAL_KEY.ZOOM;
pub const VK_NONAME = VIRTUAL_KEY.NONAME;
pub const VK_PA1 = VIRTUAL_KEY.PA1;
pub const VK_OEM_CLEAR = VIRTUAL_KEY.OEM_CLEAR;
