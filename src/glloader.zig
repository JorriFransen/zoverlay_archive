const std = @import("std");
const log = std.log;
const mem = std.mem;
const meta = std.meta;
const W = std.unicode.utf8ToUtf16LeStringLiteral;

const cgl = @cImport(@cInclude("GL/gl.h"));
const w = @import("windows.zig");

pub const gl = struct {
    pub usingnamespace @import("gl4v1.zig");

    pub fn load_procs(gl_lib: w.HMODULE) !void {
        try gl.load(gl_lib, get_proc_address);
    }
};

pub const wgl = struct {
    pub const CONTEXT_MAJOR_VERSION_ARB = 0x2091;
    pub const CONTEXT_MINOR_VERSION_ARB = 0x2092;
    pub const CONTEXT_PROFILE_MASK_ARB = 0x9126;
    pub const CONTEXT_CORE_PROFILE_BIT_ARB = 0x00000001;
    pub const DRAW_TO_WINDOW_ARB = 0x2001;
    pub const ACCELERATION_ARB = 0x2003;
    pub const SUPPORT_OPENGL_ARB = 0x2010;
    pub const DOUBLE_BUFFER_ARB = 0x2011;
    pub const PIXEL_TYPE_ARB = 0x2013;
    pub const COLOR_BITS_ARB = 0x2014;
    pub const DEPTH_BITS_ARB = 0x2022;
    pub const STENCIL_BITS_ARB = 0x2023;
    pub const FULL_ACCELERATION_ARB = 0x2027;
    pub const TYPE_RGBA_ARB = 0x202B;

    pub var choosePixelFormatARB: *const fn (hdc: w.HDC, attrib_int_list: ?[*:0]const c_int, attrib_float_list: ?[*:0]const f32, max_formats: c_uint, formats: ?[*]w.PFD_PIXEL_TYPE, num_formats: *c_uint) callconv(.C) w.BOOL = undefined;
    pub var createContextAttribsARB: *const fn (hdc: w.HDC, hglrc: ?w.HGLRC, attrib_list: ?[*:0]const c_int) callconv(.C) ?w.HGLRC = undefined;

    pub fn load_procs() w.ZOverlay_Error!void {
        if (w.wglGetProcAddress("wglChoosePixelFormatARB")) |proc| {
            wgl.choosePixelFormatARB = @ptrCast(proc);
        } else {
            log.err("entry point wglChoosePixelFormatARB not found!", .{});
            return error.GL_Error;
        }

        if (w.wglGetProcAddress("wglCreateContextAttribsARB")) |proc| {
            wgl.createContextAttribsARB = @ptrCast(proc);
        } else {
            log.err("entry point wglCreateContextAttribsARB not found!", .{});
            return error.GL_Error;
        }
    }
};

fn get_proc_address(gl_lib: w.HMODULE, name: [:0]const u8) ?gl.FunctionPointer {
    if (w.wglGetProcAddress(name)) |proc| {
        return proc;
    } else {
        return w.GetProcAddress(gl_lib, name);
    }
    return null;
}
