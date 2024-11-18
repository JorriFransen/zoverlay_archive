const std = @import("std");
const assert = std.debug.assert;
const dlog = std.log.debug;
const elog = std.log.err;
const ilog = std.log.info;

const win = @import("windows/windows.zig");

const gll = @import("glloader.zig");
const gl = gll.gl;

const stbi = @import("stb.zig").image;

const m = @import("math.zig");
pub const Vector2i = m.Vector2(gl.GLint);
pub const Rect = m.Rect(gl.GLint);

var dc: win.HDC = undefined;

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

pub const Texture_Error = error{
    Texture_Data_Load_Error,
};

pub const Texture_Data = struct {
    width: i32,
    height: i32,
    channels: i32,
    data: [*]const u8,

    pub fn load(path: []const u8) Texture_Error!Texture_Data {
        var result: Texture_Data = undefined;
        if (stbi.load(@ptrCast(path), &result.width, &result.height, &result.channels, 0)) |image| {
            result.data = image;
            ilog("Loaded texture: {s}", .{path});
            return result;
        } else {
            elog("Failed to load texture: {s}", .{path});
            return error.Texture_Data_Load_Error;
        }
    }

    pub fn free(this: *const Texture_Data) void {
        stbi.free(this.data);
    }
};

pub const Texture = struct {
    handle: gl.GLuint,

    pub fn load(data: *const Texture_Data) Texture {
        var result: Texture = undefined;

        gl.genTextures(1, &result.handle);
        result.bind();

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

        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, data.width, data.height, 0, format, gl.UNSIGNED_BYTE, data.data);
        gl.generateMipmap(gl.TEXTURE_2D);

        return result;
    }

    pub fn load_path(path: []const u8) Texture_Error!Texture {
        const data = try Texture_Data.load(path);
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

pub fn init() void {
    gl.clearColor(0, 0, 0, 0.0);

    gl.enable(gl.BLEND);
    gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ONE, gl.ONE_MINUS_SRC_ALPHA);

    gl.enable(gl.MULTISAMPLE);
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
}

pub fn end(hwnd: win.HWND) void {
    _ = win.SwapBuffers(dc);
    _ = win.ReleaseDC(hwnd, dc);
}

inline fn im_color(c: *const Color) void {
    gl.color4fv(@ptrCast(c));
}

inline fn im_vertex(v: *const Vector2i) void {
    gl.vertex2iv(@ptrCast(v));
}

inline fn im_uv(s: gl.GLfloat, t: gl.GLfloat) void {
    gl.texCoord2f(s, t);
}

pub const Triangle_Params = struct {
    color: Color = .{},
};

pub fn im_triangle(p1: Vector2i, p2: Vector2i, p3: Vector2i, params: Triangle_Params) void {
    gl.begin(gl.TRIANGLES);
    {
        im_color(&params.color);

        im_vertex(&p1);
        im_vertex(&p2);
        im_vertex(&p3);
    }
    gl.end();
}

pub fn im_rect(r: Rect, c: Color) void {
    const p1 = Vector2i{ .x = r.left, .y = r.top };
    const p2 = Vector2i{ .x = r.left, .y = r.bottom };
    const p3 = Vector2i{ .x = r.right, .y = r.bottom };
    const p4 = Vector2i{ .x = r.right, .y = r.top };

    gl.begin(gl.TRIANGLES);
    {
        im_color(&c);

        im_vertex(&p1);
        im_vertex(&p2);
        im_vertex(&p4);

        im_vertex(&p4);
        im_vertex(&p2);
        im_vertex(&p3);
    }
    gl.end();
}

pub const Texture_Params = struct {
    color: Color = Color.WHITE,
};

pub fn im_texture(r: Rect, t: Texture, params: Texture_Params) void {
    const p1 = Vector2i{ .x = r.left, .y = r.top };
    const p2 = Vector2i{ .x = r.left, .y = r.bottom };
    const p3 = Vector2i{ .x = r.right, .y = r.bottom };
    const p4 = Vector2i{ .x = r.right, .y = r.top };

    t.bind();
    defer t.unbind();

    im_color(&params.color);

    gl.begin(gl.TRIANGLES);
    {
        im_uv(0, 0);
        im_vertex(&p1);
        im_uv(0, 1);
        im_vertex(&p2);
        im_uv(1, 0);
        im_vertex(&p4);

        im_uv(1, 0);
        im_vertex(&p4);
        im_uv(0, 1);
        im_vertex(&p2);
        im_uv(1, 1);
        im_vertex(&p3);
    }
    gl.end();
}

pub const Line_Params = struct {
    color: Color = Color.WHITE,
    width: i32 = 2,
};

pub fn im_lines(points: []const Vector2i, params: Line_Params) void {
    assert(points.len % 2 == 0);

    gl.lineWidth(@floatFromInt(params.width));
    gl.begin(gl.LINES);
    {
        im_color(&params.color);
        for (0..points.len / 2) |i| {
            im_vertex(&points[i * 2]);
            im_vertex(&points[i * 2 + 1]);
        }
    }
    gl.end();
}

pub fn im_lines_strip(points: []Vector2i, params: Line_Params) void {
    gl.lineWidth(@floatFromInt(params.width));
    gl.begin(gl.LINE_STRIP);
    {
        im_color(&params.color);

        for (points) |point| {
            im_vertex(&point);
        }
    }
    gl.end();
}
