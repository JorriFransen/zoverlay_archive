const assert = @import("std").debug.assert;

const win = @import("windows/windows.zig");

const gll = @import("glloader.zig");
const gl = gll.gl;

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

pub fn start(hwnd: win.HWND) void {
    dc = win.GetDC(hwnd).?;

    gl.clearColor(0, 0, 0, 0.0);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);

    gl.loadIdentity();

    gl.enable(gl.BLEND);
    gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ONE, gl.ONE_MINUS_SRC_ALPHA);

    gl.enable(gl.MULTISAMPLE);
    gl.enable(gl.TEXTURE_2D);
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
