const std = @import("std");
const assert = std.debug.assert;
const dlog = std.log.debug;
const elog = std.log.err;
const ilog = std.log.info;

const win = @import("../windows/windows.zig");

const gll = @import("../glloader.zig");
const gl = gll.gl;

const stbi = @import("../stb.zig").image;

const m = @import("../math.zig");
pub const Vector2i = m.Vector2(gl.GLint);
pub const Vector2f = m.Vector2(gl.GLfloat);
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

pub const Resource_Load_Error = error{
    Texture_Data_Load_Error,
    Font_Bitmap_Not_Square,
    Font_Cell_Size_To_Large,
};

pub const Texture_Data = struct {
    width: u32,
    height: u32,
    channels: i32,
    data: [*]const u8,

    pub fn load(path: []const u8) Resource_Load_Error!Texture_Data {
        var w: c_int = undefined;
        var h: c_int = undefined;
        var c: c_int = undefined;

        if (stbi.load(@ptrCast(path), &w, &h, &c, 0)) |image| {
            ilog("Loaded texture: {s}", .{path});

            return .{
                .width = @intCast(w),
                .height = @intCast(h),
                .channels = @intCast(c),
                .data = image,
            };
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
    // TODO: Vector
    width: u32,
    height: u32,

    handle: gl.GLuint,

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

pub const Font = struct {
    // TODO: Vector
    cell_width: u32,
    cell_height: u32,

    texture: Texture,

    pub fn load_bitmap_path(path: []const u8, width: u32, height: u32) Resource_Load_Error!Font {
        const texture = try Texture.load_path(path);

        if (texture.width != texture.height) {
            return Resource_Load_Error.Font_Bitmap_Not_Square;
        }

        if (width > texture.width or height > texture.height) {
            return Resource_Load_Error.Font_Cell_Size_To_Large;
        }

        return .{
            .cell_width = width,
            .cell_height = height,
            .texture = texture,
        };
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

pub fn init() void {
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

inline fn im_color(c: *const Color) void {
    gl.color4fv(@ptrCast(c));
}

inline fn im_vertex(v: *const Vector2i) void {
    gl.vertex2iv(@ptrCast(v));
}

// TODO: Vector
inline fn im_uv(s: gl.GLfloat, t: gl.GLfloat) void {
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

        im_vertex(&p1);
        im_vertex(&p2);
        im_vertex(&p3);
    }
    gl.end();
}

// TODO: im_quad
pub fn im_rect(r: Rect, c: Color) void {
    const p1 = Vector2i{ .x = r.left, .y = r.top };
    const p2 = Vector2i{ .x = r.left, .y = r.bottom };
    const p3 = Vector2i{ .x = r.right, .y = r.bottom };
    const p4 = Vector2i{ .x = r.right, .y = r.top };

    Render_Flags.apply(.{});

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

// TODO: im_texture_uv (or store in params?)
pub fn im_texture(r: Rect, t: *const Texture, params: Texture_Params) void {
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

pub const String_Params = struct {
    color: Color = Color.WHITE,
    flags: Render_Flags = .{},
};

pub fn im_string(pos: Vector2i, f: *const Font, str: []const u8, params: String_Params) void {
    if (str.len <= 0) return;

    params.flags.apply();

    im_color(&params.color);

    f.texture.bind();
    defer f.texture.unbind();

    var cpos = pos;

    const x_max = f.texture.width / f.cell_width;
    const f_tw: f32 = @floatFromInt(f.texture.width);
    const f_th: f32 = @floatFromInt(f.texture.height);
    const uv_w = @as(f32, @floatFromInt(f.cell_width)) / f_tw;
    const uv_h = @as(f32, @floatFromInt(f.cell_height)) / f_th;

    gl.begin(gl.TRIANGLES);
    {
        for (str) |cc| {

            // TODO: FIXME: ' ' and '_' are swapped in the bitmap
            const c = if (cc == ' ') '_' else if (cc == '_') ' ' else cc;
            const i = c - 32;

            const uv_x = @as(f32, @floatFromInt((i % x_max) * f.cell_width)) / f_tw;
            const uv_y = @as(f32, @floatFromInt((i / x_max) * f.cell_height)) / f_th;

            const uv1 = Vector2f{ .x = uv_x, .y = uv_y };
            const uv2 = Vector2f{ .x = uv_x, .y = uv_y + uv_h };
            const uv3 = Vector2f{ .x = uv_x + uv_w, .y = uv_y + uv_h };
            const uv4 = Vector2f{ .x = uv_x + uv_w, .y = uv_y };

            const p1 = cpos.add(.{ .y = @intCast(f.cell_height) });
            const p2 = cpos;
            const p3 = cpos.add(.{ .x = @intCast(f.cell_width) });
            const p4 = p3.add(.{ .y = @intCast(f.cell_height) });

            // TODO: Use im_texture_uv
            im_uv(uv1.x, uv1.y);
            im_vertex(&p1);
            im_uv(uv2.x, uv2.y);
            im_vertex(&p2);
            im_uv(uv4.x, uv4.y);
            im_vertex(&p4);

            im_uv(uv4.x, uv4.y);
            im_vertex(&p4);
            im_uv(uv2.x, uv2.y);
            im_vertex(&p2);
            im_uv(uv3.x, uv3.y);
            im_vertex(&p3);

            cpos.x += @intCast(f.cell_width);
        }
    }
    gl.end();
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
            im_vertex(&points[i * 2]);
            im_vertex(&points[i * 2 + 1]);
        }
    }
    gl.end();
}

pub fn im_lines_strip(points: []Vector2i, params: Line_Params) void {
    params.flags.apply();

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
