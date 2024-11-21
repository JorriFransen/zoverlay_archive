const std = @import("std");
const log = std.log;
const mem = std.mem;
const meta = std.meta;
const ArrayList = std.ArrayList;
const W = std.unicode.utf8ToUtf16LeStringLiteral;

const cgl = @cImport({
    @cInclude("GL/gl.h");
});
const w = @import("windows/windows.zig");

const allocators = @import("allocators.zig");

pub const gl = struct {
    pub usingnamespace @import("gl4v3-compat.zig");

    pub fn load_procs(gl_lib: w.HMODULE) !void {
        try gl.load(gl_lib, get_proc_address);
    }
};

pub const wgl = struct {
    pub const CONTEXT_CORE_PROFILE_BIT_ARB = gl.CONTEXT_CORE_PROFILE_BIT;
    pub const CONTEXT_COMPATIBILITY_PROFILE_BIT_ARB = gl.CONTEXT_COMPATIBILITY_PROFILE_BIT;
    pub const NUMBER_PIXEL_FORMATS_ARB = 0x2000;
    pub const DRAW_TO_WINDOW_ARB = 0x2001;
    pub const ACCELERATION_ARB = 0x2003;
    pub const TRANSPARENT_ARB = 0x200a;
    pub const SUPPORT_OPENGL_ARB = 0x2010;
    pub const DOUBLE_BUFFER_ARB = 0x2011;
    pub const STEREO_ARB = 0x2012;
    pub const PIXEL_TYPE_ARB = 0x2013;
    pub const COLOR_BITS_ARB = 0x2014;
    pub const RED_BITS_ARB = 0x2015;
    pub const RED_SHIFT_ARB = 0x2016;
    pub const GREEN_BITS_ARB = 0x2017;
    pub const GREEN_SHIFT_ARB = 0x2018;
    pub const BLUE_BITS_ARB = 0x2019;
    pub const BLUE_SHIFT_ARB = 0x201a;
    pub const ALPHA_BITS_ARB = 0x201b;
    pub const ALPHA_SHIFT_ARB = 0x201c;
    pub const ACCUM_BITS_ARB = 0x201d;
    pub const ACCUM_RED_BITS_ARB = 0x201e;
    pub const ACCUM_GREEN_BITS_ARB = 0x201f;
    pub const ACCUM_BLUE_BITS_ARB = 0x2020;
    pub const ACCUM_ALPHA_BITS_ARB = 0x2021;
    pub const DEPTH_BITS_ARB = 0x2022;
    pub const STENCIL_BITS_ARB = 0x2023;
    pub const AUX_BUFFERS_ARB = 0x2024;
    pub const NO_ACCELERATION_ARB = 0x2025;
    pub const FULL_ACCELERATION_ARB = 0x2027;
    pub const TYPE_RGBA_ARB = 0x202B;
    pub const SAMPLE_BUFFERS_ARB = 0x2041;
    pub const SAMPLES_ARB = 0x2042;
    pub const CONTEXT_MAJOR_VERSION_ARB = 0x2091;
    pub const CONTEXT_MINOR_VERSION_ARB = 0x2092;
    pub const FRAMEBUFFER_SRGB_CAPABLE_ARB = 0x20a9;
    pub const CONTEXT_PROFILE_MASK_ARB = 0x9126;

    pub var createContext: *const fn (hdc: w.HDC) callconv(.C) ?w.HGLRC = undefined;
    pub var deleteContext: *const fn (hglrc: w.HGLRC) callconv(.C) w.BOOL = undefined;
    pub var getProcAddress: *const fn (name: w.LPCSTR) callconv(.C) ?w.PROC = undefined;
    pub var getCurrentDC: *const fn () callconv(.C) ?w.HDC = undefined;
    pub var getCurrentContext: *const fn () callconv(.C) ?w.HGLRC = undefined;
    pub var makeCurrent: *const fn (hdc: ?w.HDC, hglrc: ?w.HGLRC) callconv(.C) w.BOOL = undefined;

    pub var getExtensionsStringEXT: ?*const fn () callconv(.C) [*:0]const u8 = undefined;
    pub var getExtensionsStringARB: ?*const fn (hdc: w.HDC) callconv(.C) [*:0]const u8 = undefined;
    pub var createContextAttribsARB: *const fn (hdc: w.HDC, hglrc: ?w.HGLRC, attrib_list: [*:0]const c_int) callconv(.C) ?w.HGLRC = undefined;
    pub var swapIntervalEXT: *const fn (interval: c_int) callconv(.C) w.BOOL = undefined;
    pub var getPixelFormatAttribivARB: *const fn (hdc: w.HDC, pixel_format: c_int, layer_plane: c_int, num_attribs: c_uint, attribs: [*c]const c_int, values: [*c]c_int) callconv(.C) w.BOOL = undefined;

    pub var ARB_multisample = false;
    pub var ARB_framebuffer_sRGB = false;
    pub var EXT_framebuffer_sRGB = false;
    pub var ARB_create_context = false;
    pub var ARB_create_context_profile = false;
    pub var EXT_create_context_es2_profile = false;
    pub var ARB_create_context_robustness = false;
    pub var ARB_create_context_no_error = false;
    pub var EXT_swap_control = false;
    pub var EXT_colorspace = false;
    pub var ARB_pixel_format = false;
    pub var ARB_context_flush_control = false;

    pub fn init(dwindow: w.HWND, gl_lib: w.HMODULE) !void {
        wgl.createContext = @ptrCast(w.GetProcAddress(gl_lib, "wglCreateContext").?);
        wgl.deleteContext = @ptrCast(w.GetProcAddress(gl_lib, "wglDeleteContext").?);
        wgl.getProcAddress = @ptrCast(w.GetProcAddress(gl_lib, "wglGetProcAddress").?);
        wgl.getCurrentDC = @ptrCast(w.GetProcAddress(gl_lib, "wglGetCurrentDC").?);
        wgl.getCurrentContext = @ptrCast(w.GetProcAddress(gl_lib, "wglGetCurrentContext").?);
        wgl.makeCurrent = @ptrCast(w.GetProcAddress(gl_lib, "wglMakeCurrent").?);

        const dc = w.GetDC(dwindow).?;
        const pfd = w.PIXELFORMATDESCRIPTOR{
            .nVersion = 1,
            .dwFlags = .{ .DRAW_TO_WINDOW = 1, .SUPPORT_OPENGL = 1, .DOUBLEBUFFER = 1 },
            .iPixelType = .RGBA,
            .cColorBits = 24,
        };

        const pixel_format = w.ChoosePixelFormat(dc, &pfd);
        if (pixel_format == 0) {
            std.log.err("Unable to find suitable pixel format", .{});
            try w.report_error();
        }

        if (w.SetPixelFormat(dc, pixel_format, &pfd) == w.FALSE) {
            std.log.err("Unable to set pixel format", .{});
            try w.report_error();
        }

        var rc: w.HGLRC = undefined;
        if (wgl.createContext(dc)) |c| {
            rc = c;
        } else {
            std.log.err("Unable to create dummy gl context", .{});
            return error.GL_Error;
        }

        const pdc = wgl.getCurrentDC();
        const prc = wgl.getCurrentContext();

        if (wgl.makeCurrent(dc, rc) == w.FALSE) {
            _ = wgl.makeCurrent(pdc, prc);
            _ = wgl.deleteContext(rc);
            std.log.err("Unable to activate dummy gl context", .{});
            return w.report_error();
        }

        wgl.getExtensionsStringEXT = @ptrCast(wgl.getProcAddress("wglGetExtensionsStringEXT"));
        wgl.getExtensionsStringARB = @ptrCast(wgl.getProcAddress("wglGetExtensionsStringARB"));
        wgl.createContextAttribsARB = @ptrCast(wgl.getProcAddress("wglCreateContextAttribsARB").?);
        wgl.swapIntervalEXT = @ptrCast(wgl.getProcAddress("wglSwapIntervalEXT").?);
        wgl.getPixelFormatAttribivARB = @ptrCast(wgl.getProcAddress("wglGetPixelFormatAttribivARB").?);

        wgl.ARB_multisample = wgl_extension_supported("WGL_ARB_multisample");
        wgl.ARB_framebuffer_sRGB = wgl_extension_supported("WGL_ARB_framebuffer_sRGB");
        wgl.EXT_framebuffer_sRGB = wgl_extension_supported("WGL_EXT_framebuffer_sRGB");
        wgl.ARB_create_context = wgl_extension_supported("WGL_ARB_create_context");
        wgl.ARB_create_context_profile = wgl_extension_supported("WGL_ARB_create_context_profile");
        wgl.EXT_create_context_es2_profile = wgl_extension_supported("WGL_EXT_create_context_es2_profile");
        wgl.ARB_create_context_robustness = wgl_extension_supported("WGL_ARB_create_context_robustness");
        wgl.ARB_create_context_no_error = wgl_extension_supported("WGL_ARB_create_context_no_error");
        wgl.EXT_swap_control = wgl_extension_supported("WGL_EXT_swap_control");
        wgl.EXT_colorspace = wgl_extension_supported("WGL_EXT_colorspace");
        wgl.ARB_pixel_format = wgl_extension_supported("WGL_ARB_pixel_format");
        wgl.ARB_context_flush_control = wgl_extension_supported("WGL_ARB_context_flush_control");

        _ = wgl.makeCurrent(pdc, prc);
        _ = wgl.deleteContext(rc);
    }

    inline fn aa(attribs: *[40]c_int, idx: *c_uint, a: c_int) void {
        attribs[@intCast(idx.*)] = a;
        idx.* += 1;
    }

    inline fn av(attribs: *[40]c_int, values: *[40]c_int, a: c_int) c_int {
        for (0..attribs.len) |i| {
            if (attribs[i] == a) return values[i];
        }

        std.log.err("WGL: Unknown pixel format attribute requested", .{});
        return 0;
    }

    pub const Choose_Pixel_Format_Error = error{
        Missing_Required_Extension,
        OutOfMemory,
    };

    pub fn choose_pixel_format(dc: w.HDC, wanted_config: FB_Config) Choose_Pixel_Format_Error!c_int {
        var native_count = w.DescribePixelFormat(dc, 1, @sizeOf(w.PIXELFORMATDESCRIPTOR), null);

        var attribs = std.mem.zeroes([40]c_int);
        var values: [attribs.len]c_int = undefined;
        var attrib_count: c_uint = 0;

        if (!wgl.ARB_pixel_format) return error.Missing_Required_Extension;
        if (!wgl.EXT_swap_control) return error.Missing_Required_Extension;

        aa(&attribs, &attrib_count, SUPPORT_OPENGL_ARB);
        aa(&attribs, &attrib_count, DRAW_TO_WINDOW_ARB);
        aa(&attribs, &attrib_count, PIXEL_TYPE_ARB);
        aa(&attribs, &attrib_count, ACCELERATION_ARB);
        aa(&attribs, &attrib_count, RED_BITS_ARB);
        aa(&attribs, &attrib_count, RED_SHIFT_ARB);
        aa(&attribs, &attrib_count, GREEN_BITS_ARB);
        aa(&attribs, &attrib_count, GREEN_SHIFT_ARB);
        aa(&attribs, &attrib_count, BLUE_BITS_ARB);
        aa(&attribs, &attrib_count, BLUE_SHIFT_ARB);
        aa(&attribs, &attrib_count, ALPHA_BITS_ARB);
        aa(&attribs, &attrib_count, ALPHA_SHIFT_ARB);
        aa(&attribs, &attrib_count, DEPTH_BITS_ARB);
        aa(&attribs, &attrib_count, STENCIL_BITS_ARB);
        aa(&attribs, &attrib_count, ACCUM_BITS_ARB);
        aa(&attribs, &attrib_count, ACCUM_RED_BITS_ARB);
        aa(&attribs, &attrib_count, ACCUM_GREEN_BITS_ARB);
        aa(&attribs, &attrib_count, ACCUM_BLUE_BITS_ARB);
        aa(&attribs, &attrib_count, ACCUM_ALPHA_BITS_ARB);
        aa(&attribs, &attrib_count, AUX_BUFFERS_ARB);
        aa(&attribs, &attrib_count, STEREO_ARB);
        aa(&attribs, &attrib_count, DOUBLE_BUFFER_ARB);

        if (wgl.ARB_multisample) {
            aa(&attribs, &attrib_count, SAMPLE_BUFFERS_ARB);
            aa(&attribs, &attrib_count, SAMPLES_ARB);
        }

        std.debug.assert(wgl.ARB_framebuffer_sRGB or wgl.EXT_framebuffer_sRGB);
        aa(&attribs, &attrib_count, FRAMEBUFFER_SRGB_CAPABLE_ARB);

        const attrib: c_int = wgl.NUMBER_PIXEL_FORMATS_ARB;
        var ext_count: c_int = undefined;

        if (wgl.getPixelFormatAttribivARB(dc, 1, 0, 1, &attrib, &ext_count) == w.FALSE) {
            std.log.err("WGL: Failed to retreive pixel format attribute", .{});
            return 0;
        }

        native_count = @min(native_count, ext_count);
        // std.log.debug("Native pixel formats: {}", .{native_count});

        var usable_count: usize = 0;

        var configs = try ArrayList(FB_Config).initCapacity(allocators.gpa, usable_count);
        defer configs.deinit();

        std.debug.assert(wgl.ARB_multisample);

        for (0..@intCast(native_count)) |i| {
            const pixel_format: c_int = @intCast(i + 1);

            if (wgl.getPixelFormatAttribivARB(dc, pixel_format, 0, attrib_count, &attribs, &values) == w.FALSE) {
                std.log.err("WGL: Failed to retrieve pixel format attributes", .{});
                return 0;
            }

            if (av(&attribs, &values, SUPPORT_OPENGL_ARB) == 0) continue;
            if (av(&attribs, &values, DRAW_TO_WINDOW_ARB) == 0) continue;

            if (av(&attribs, &values, PIXEL_TYPE_ARB) != TYPE_RGBA_ARB) continue;

            if (av(&attribs, &values, ACCELERATION_ARB) == NO_ACCELERATION_ARB) continue;

            if (av(&attribs, &values, DOUBLE_BUFFER_ARB) == 0) continue;

            var u = FB_Config{ .double_buffer = true };

            u.red_bits = @intCast(av(&attribs, &values, RED_BITS_ARB));
            u.green_bits = @intCast(av(&attribs, &values, GREEN_BITS_ARB));
            u.blue_bits = @intCast(av(&attribs, &values, BLUE_BITS_ARB));
            u.alpha_bits = @intCast(av(&attribs, &values, ALPHA_BITS_ARB));

            u.depth_bits = @intCast(av(&attribs, &values, DEPTH_BITS_ARB));
            u.stencil_bits = @intCast(av(&attribs, &values, STENCIL_BITS_ARB));

            u.accum_red_bits = @intCast(av(&attribs, &values, ACCUM_RED_BITS_ARB));
            u.accum_green_bits = @intCast(av(&attribs, &values, ACCUM_GREEN_BITS_ARB));
            u.accum_blue_bits = @intCast(av(&attribs, &values, ACCUM_BLUE_BITS_ARB));
            u.accum_alpha_bits = @intCast(av(&attribs, &values, ACCUM_ALPHA_BITS_ARB));

            u.aux_buffer = @intCast(av(&attribs, &values, AUX_BUFFERS_ARB));
            u.samples = av(&attribs, &values, SAMPLES_ARB);

            if (av(&attribs, &values, AUX_BUFFERS_ARB) != 0) u.stereo = true;

            if (av(&attribs, &values, FRAMEBUFFER_SRGB_CAPABLE_ARB) != 0) u.sRGB = true;

            usable_count += 1;
            u.handle = pixel_format;

            try configs.append(u);
        }

        if (usable_count < 1) {
            std.log.err("WGL: No suitable pixel format found", .{});
            return 0;
        }

        var closest_config: ?*FB_Config = null;

        var missing: u32 = std.math.maxInt(u32);
        var least_missing: u32 = std.math.maxInt(u32);

        var color_diff: u32 = std.math.maxInt(u32);
        var least_color_diff: u32 = std.math.maxInt(u32);

        var extra_diff: u32 = std.math.maxInt(u32);
        var least_extra_diff: u32 = std.math.maxInt(u32);

        // std.log.debug("Usable pixel formats: {}", .{usable_count});

        for (configs.items) |*config| {

            // Count missing buffers
            {
                missing = 0;

                if (config.alpha_bits == 0) missing += 1;
                if (config.depth_bits == 0) missing += 1;
                if (config.stencil_bits == 0) missing += 1;
            }

            // Calculate difference in color channels
            {
                color_diff = 0;

                const red_diff = wanted_config.red_bits - @as(i32, @intCast(config.red_bits));
                color_diff += @intCast(red_diff * red_diff);

                const green_diff = wanted_config.green_bits - @as(i32, @intCast(config.green_bits));
                color_diff += @intCast(green_diff * green_diff);

                const blue_diff = wanted_config.blue_bits - @as(i32, @intCast(config.blue_bits));
                color_diff += @intCast(blue_diff * blue_diff);
            }

            // Calculate non-color channel size difference value
            {
                extra_diff = 0;

                const alpha_diff = wanted_config.alpha_bits - @as(i32, @intCast(config.alpha_bits));
                extra_diff += @intCast(alpha_diff * alpha_diff);

                const depth_diff = wanted_config.depth_bits - @as(i32, @intCast(config.depth_bits));
                extra_diff += @intCast(depth_diff * depth_diff);

                const stencil_diff = wanted_config.stencil_bits - @as(i32, @intCast(config.stencil_bits));
                extra_diff += @intCast(stencil_diff * stencil_diff);

                const acc_red_diff = wanted_config.accum_red_bits - @as(i32, @intCast(config.accum_red_bits));
                extra_diff += @intCast(acc_red_diff * acc_red_diff);

                const acc_green_diff = wanted_config.accum_green_bits - @as(i32, @intCast(config.accum_green_bits));
                extra_diff += @intCast(acc_green_diff * acc_green_diff);

                const acc_blue_diff = wanted_config.accum_blue_bits - @as(i32, @intCast(config.accum_blue_bits));
                extra_diff += @intCast(acc_blue_diff * acc_blue_diff);

                const acc_alpha_diff = wanted_config.accum_alpha_bits - @as(i32, @intCast(config.accum_alpha_bits));
                extra_diff += @intCast(acc_alpha_diff * acc_alpha_diff);

                const sample_diff = wanted_config.samples - @as(i32, @intCast(config.samples));
                extra_diff += @intCast(sample_diff * sample_diff);

                if (config.sRGB) extra_diff += 1;
            }

            if (missing < least_missing) {
                closest_config = config;
            } else if (missing == least_missing) {
                if ((color_diff < least_color_diff) or (color_diff == least_color_diff and extra_diff < least_extra_diff)) {
                    closest_config = config;
                }
            }

            if (config == closest_config) {
                least_missing = missing;
                least_color_diff = color_diff;
                least_extra_diff = extra_diff;
            }
        }

        std.debug.assert(closest_config != null);
        // std.log.debug("Using pixelformat: {}", .{closest_config.?.handle});
        // std.log.debug("PF: {}", .{closest_config.?});
        return closest_config.?.handle;
    }
};

pub const FB_Config = struct {
    red_bits: u8 = 8,
    green_bits: u8 = 8,
    blue_bits: u8 = 8,
    alpha_bits: u8 = 8,
    depth_bits: u8 = 24,
    stencil_bits: u8 = 8,
    accum_red_bits: u8 = 0,
    accum_green_bits: u8 = 0,
    accum_blue_bits: u8 = 0,
    accum_alpha_bits: u8 = 0,
    aux_buffer: u8 = 0,
    stereo: bool = false,
    samples: i32 = 4,
    sRGB: bool = true,
    double_buffer: bool = true,
    handle: c_int = 0,
};

fn wgl_extension_supported(extension: [*c]const u8) bool {
    var extensions: ?[*:0]const u8 = null;

    if (wgl.getExtensionsStringARB) |func| {
        extensions = func(wgl.getCurrentDC().?);
    } else if (wgl.getExtensionsStringEXT) |func| {
        extensions = func();
    }

    if (extensions) |ext| {
        var start = ext;

        while (true) {
            const where = cgl.strstr(start, extension);
            if (where == null) {
                return false;
            }

            const terminator = where + cgl.strlen(extension);
            if (where == start or (where - 1).* == ' ') {
                if (terminator.* == ' ' or terminator.* == 0) break;
            }

            start = terminator;
        }

        return true;
    } else {
        return false;
    }
}

fn get_proc_address(gl_lib: w.HMODULE, name: [:0]const u8) ?gl.FunctionPointer {
    if (wgl.getProcAddress(name)) |proc| {
        return proc;
    } else if (w.GetProcAddress(gl_lib, name)) |proc| {
        w.SetLastError(0);
        return proc;
    } else {
        return null;
    }
}
