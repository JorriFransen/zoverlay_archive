pub const image = struct {
    pub const c = @cImport(@cInclude("stb_image.h"));

    pub const load = f("stbi_load", fn (path: [*:0]const u8, x: *c_int, y: *c_int, c: *c_int, desired_c: c_int) callconv(.C) ?[*]const u8);
    pub const free = f("stbi_image_free", fn (data: [*]const u8) callconv(.C) void);
};

pub const truetype = struct {
    pub const c = @cImport({
        @cInclude("stb_rect_pack.h");
        @cInclude("stb_truetype.h");
    });

    pub const Baked_Char = extern struct {
        x0: c_ushort,
        y0: c_ushort,
        x1: c_ushort,
        y1: c_ushort,
        xoff: f32,
        yoff: f32,
        xadvance: f32,
    };

    pub const Aligned_Quad = extern struct {
        x0: f32, // top-left
        y0: f32,
        s0: f32,
        t0: f32,
        x1: f32, // bottom-right
        y1: f32,
        s1: f32,
        t1: f32,
    };

    pub const bake_font_bitmap = f("stbtt_BakeFontBitmap", fn (data: [*c]const u8, offset: c_int, pixel_height: f32, pixels: [*c]u8, pw: c_int, ph: c_int, first_char: c_int, num_chars: c_int, char_data: [*c]Baked_Char) callconv(.C) c_int);
    pub const get_baked_quad = f("stbtt_GetBakedQuad", fn (char_data: [*c]const Baked_Char, char_index: c_int, x_pos: *f32, y_pos: *f32, out_quad: *Aligned_Quad, opengl_fillrule: c_int) callconv(.C) void);
};

fn f(comptime name: []const u8, comptime T: type) *const T {
    return @extern(*const T, .{ .name = name, .library_name = "c" });
}
