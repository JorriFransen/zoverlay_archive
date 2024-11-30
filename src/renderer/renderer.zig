const font = @import("font.zig");
pub const Font = font.Font;
pub const Font_Load_Error = font.Font_Load_Error;

const std = @import("std");
const assert = std.debug.assert;
const dlog = std.log.debug;
const elog = std.log.err;
const ilog = std.log.info;

const win = @import("../windows/windows.zig");

const gll = @import("../glloader.zig");
pub const gl = gll.gl;
pub const int = gl.GLint;
pub const uint = gl.GLuint;
pub const float = gl.GLfloat;

const stbi = @import("../stb.zig").image;

const m = @import("../math.zig");
pub const Vector2 = m.Vector2;
pub const Vector2i = Vector2(int);
pub const Vector2f = Vector2(float);
pub const Recti = m.Rect(int);
pub const Rectf = m.Rect(float);

const util = @import("../util.zig");

const builtin = @import("builtin");

pub var _debug_render = false;
pub const _DEBUG_RENDER_FONT = true;
pub inline fn DEBUG_RENDER_FONT() bool {
    return builtin.mode == .Debug and _DEBUG_RENDER_FONT and _debug_render;
}

var dc: win.HDC = undefined;

pub var screen_width: uint = undefined;
pub var screen_height: uint = undefined;

pub const Color = struct {
    r: f32 = 0,
    g: f32 = 0,
    b: f32 = 0,
    a: f32 = 1,

    pub fn set_alpha(this: *const @This(), a: f32) @This() {
        var result = this.*;
        result.a = a;
        return result;
    }

    pub const RED = Color{ .r = 1, .g = 0, .b = 0, .a = 1 };
    pub const GREEN = Color{ .r = 0, .g = 1, .b = 0, .a = 1 };
    pub const BLUE = Color{ .r = 0, .g = 0, .b = 1, .a = 1 };
    pub const WHITE = Color{ .r = 1, .g = 1, .b = 1, .a = 1 };
    pub const BLACK = Color{ .r = 0.004, .g = 0.004, .b = 0.004, .a = 1 }; // Pure black will be transparent in edit mode!
    pub const YELLOW = Color{ .r = 1, .g = 1, .b = 0 };
};

pub const Resource_Load_Error = Font_Load_Error || error{
    File_Doesnt_Exist,
    Read_Error,
    Texture_Data_Load_Error,
    Resource_Arena_Out_Of_Memory,
};

pub const Texture_Data = struct {
    width: u32,
    height: u32,
    channels: u32,
    data: [*]const u8,

    pub fn load_path(path: []const u8) Resource_Load_Error!Texture_Data {
        const abs_path = util.stack_fullpathZ(path);

        std.fs.accessAbsolute(abs_path, .{}) catch {
            elog("Invalid texture path: {s}", .{path});
            return error.File_Doesnt_Exist;
        };

        var w: c_int = undefined;
        var h: c_int = undefined;
        var c: c_int = undefined;

        stbi.set_flip_vertically_on_load(1);

        if (stbi.load(@ptrCast(abs_path), &w, &h, &c, 0)) |image| {
            ilog("Loaded texture: {s}", .{path});

            return .{
                .width = @intCast(w),
                .height = @intCast(h),
                .channels = @intCast(c),
                .data = image,
            };
        } else {
            elog("Failed to load texture: {s}", .{abs_path});
            return error.Texture_Data_Load_Error;
        }
    }

    pub fn from_slice(width: u32, height: u32, channels: u32, data: []const u8) Texture_Data {
        assert(width * height * channels == data.len);

        return .{
            .width = width,
            .height = height,
            .channels = channels,
            .data = data.ptr,
        };
    }

    pub fn free(this: *const Texture_Data) void {
        stbi.free(this.data);
    }
};

pub const Texture = struct {
    // TODO: Vector
    width: uint = 0,
    height: uint = 0,

    handle: uint = 0,

    pub fn load(data: *const Texture_Data) Texture {
        var handle: gl.GLuint = undefined;

        gl.genTextures(1, &handle);
        gl.bindTexture(gl.TEXTURE_2D, handle);

        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.REPEAT);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.REPEAT);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);

        var format: gl.GLuint = undefined;

        var swizzle_params: []const gl.GLint = &.{0};

        switch (data.channels) {
            1 => {
                format = gl.RED;
                swizzle_params = &.{ gl.RED, gl.RED, gl.RED, gl.RED, 0 };
            },
            2 => {
                format = gl.RG;
                swizzle_params = &.{ gl.RED, gl.RED, gl.RED, gl.ALPHA, 0 };
            },
            3 => {
                format = gl.RGB;
            },
            else => {
                assert(data.channels == 4);
                format = gl.RGBA;
            },
        }

        if (swizzle_params.len > 1) gl.texParameteriv(gl.TEXTURE_2D, gl.TEXTURE_SWIZZLE_RGBA, swizzle_params.ptr);

        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, @intCast(data.width), @intCast(data.height), 0, format, gl.UNSIGNED_BYTE, data.data);
        gl.generateMipmap(gl.TEXTURE_2D);

        return .{
            .width = data.width,
            .height = data.height,
            .handle = handle,
        };
    }

    pub fn load_path(path: []const u8) Resource_Load_Error!Texture {
        const data = try Texture_Data.load_path(path);
        defer data.free();
        return Texture.load(&data);
    }

    pub fn bind(this: *const Texture) void {
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, this.handle);
    }
    pub fn unbind(_: *const Texture) void {
        gl.bindTexture(gl.TEXTURE_2D, 0);
    }
};

pub const Render_Flags = packed struct {
    aa: bool = false,
    smooth: bool = false,

    pub inline fn apply(this: @This()) void {
        if (this.aa) gl.enable(gl.MULTISAMPLE) else gl.disable(gl.MULTISAMPLE);
        if (this.smooth) gl.enable(gl.LINE_SMOOTH) else gl.disable(gl.LINE_SMOOTH);
    }
};

pub fn init(width: uint, height: uint) void {
    screen_width = width;
    screen_height = height;

    gl.clearColor(0, 0, 0, 0.0);

    gl.enable(gl.BLEND);
    gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ONE, gl.ONE_MINUS_SRC_ALPHA);

    gl.enable(gl.TEXTURE_2D);

    gl.enable(gl.CULL_FACE);
    gl.frontFace(gl.CCW);
    gl.cullFace(gl.BACK);
}

pub fn begin(hwnd: win.HWND) void {
    dc = win.GetDC(hwnd).?;

    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

    gl.loadIdentity();
    gl.bindTexture(gl.TEXTURE_2D, 0);

    gl.disable(gl.MULTISAMPLE);
    gl.disable(gl.LINE_SMOOTH);
}

pub fn end(hwnd: win.HWND) void {
    _ = win.SwapBuffers(dc);
    _ = win.ReleaseDC(hwnd, dc);
}

pub inline fn im_color(c: *const Color) void {
    gl.color4fv(@ptrCast(c));
}

pub inline fn im_vertexi(v: *const Vector2i) void {
    gl.vertex2iv(@ptrCast(v));
}

pub inline fn im_vertexf(v: *const Vector2f) void {
    gl.vertex2fv(@ptrCast(v));
}

// TODO: Vector
pub inline fn im_uv(s: gl.GLfloat, t: gl.GLfloat) void {
    gl.texCoord2f(s, t);
}

pub const Triangle_Params = struct {
    color: Color = .{},
};

pub fn im_triangle(p1: Vector2i, p2: Vector2i, p3: Vector2i, params: Triangle_Params) void {
    Render_Flags.apply(.{});

    gl.begin(gl.TRIANGLES);
    {
        im_color(&params.color);

        im_vertexi(&p1);
        im_vertexi(&p2);
        im_vertexi(&p3);
    }
    gl.end();
}

// TODO: im_quad
pub fn im_rect(r: Recti, c: Color) void {
    const p1 = Vector2i{ .x = r.left, .y = r.top };
    const p2 = Vector2i{ .x = r.left, .y = r.bottom };
    const p3 = Vector2i{ .x = r.right, .y = r.bottom };
    const p4 = Vector2i{ .x = r.right, .y = r.top };

    Render_Flags.apply(.{});

    gl.begin(gl.TRIANGLES);
    {
        im_color(&c);

        im_vertexi(&p1);
        im_vertexi(&p2);
        im_vertexi(&p4);

        im_vertexi(&p4);
        im_vertexi(&p2);
        im_vertexi(&p3);
    }
    gl.end();
}

pub const Texture_Params = struct {
    color: Color = Color.WHITE,
};

// TODO: im_texture_uv (or store in params?)
pub fn im_texture(r: Recti, t: *const Texture, params: Texture_Params) void {
    const p1 = Vector2i{ .x = r.left, .y = r.top };
    const p2 = Vector2i{ .x = r.left, .y = r.bottom };
    const p3 = Vector2i{ .x = r.right, .y = r.bottom };
    const p4 = Vector2i{ .x = r.right, .y = r.top };

    Render_Flags.apply(.{});

    t.bind();
    defer t.unbind();

    im_color(&params.color);

    gl.begin(gl.TRIANGLES);
    {
        im_uv(0, 1);
        im_vertexi(&p1);
        im_uv(0, 0);
        im_vertexi(&p2);
        im_uv(1, 1);
        im_vertexi(&p4);

        im_uv(1, 1);
        im_vertexi(&p4);
        im_uv(0, 0);
        im_vertexi(&p2);
        im_uv(1, 0);
        im_vertexi(&p3);
    }
    gl.end();
}

pub const String_Params = struct {
    color: Color = Color.WHITE,
    flags: Render_Flags = .{},
};

pub inline fn im_string(pos: Vector2i, f: *const Font, str: []const u8, params: String_Params) void {
    if (str.len <= 0) return;

    params.flags.apply();

    im_color(&params.color);

    f.texture.bind();
    defer f.texture.unbind();

    f.draw(pos, str);
}

pub const Line_Params = struct {
    color: Color = Color.WHITE,
    width: i32 = 2,
    flags: Render_Flags = .{},
};

pub fn im_lines(points: []const Vector2i, params: Line_Params) void {
    assert(points.len % 2 == 0);

    params.flags.apply();

    gl.lineWidth(@floatFromInt(params.width));
    gl.begin(gl.LINES);
    {
        im_color(&params.color);
        for (0..points.len / 2) |i| {
            im_vertexi(&points[i * 2]);
            im_vertexi(&points[i * 2 + 1]);
        }
    }
    gl.end();
}

pub fn im_lines_strip(comptime T: type, verts: []const Vector2(T), params: Line_Params) void {
    if (T != int and T != float) {
        @compileError("Expected renderer.int or renderer.float");
    }

    params.flags.apply();

    gl.lineWidth(@floatFromInt(params.width));
    gl.begin(gl.LINE_STRIP);
    {
        im_color(&params.color);

        for (verts) |vertex| {
            switch (T) {
                float => im_vertexf(&vertex),
                int => im_vertexi(&vertex),
                else => unreachable,
            }
        }
    }
    gl.end();
}
