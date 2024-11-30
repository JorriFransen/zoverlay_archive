pub const image = struct {
    pub const c = @cImport({
        @cInclude("stb_image.h");
        @cInclude("stb_image_write.h");
    });

    pub const set_flip_vertically_on_load = f("stbi_set_flip_vertically_on_load", fn (v: c_int) callconv(.C) void);
    pub const load = f("stbi_load", fn (path: [*:0]const u8, x: *c_int, y: *c_int, c: *c_int, desired_c: c_int) callconv(.C) ?[*]const u8);
    pub const free = f("stbi_image_free", fn (data: [*]const u8) callconv(.C) void);

    pub const write_png = f("stbi_write_png", fn (path: [*:0]const u8, w: c_int, h: c_int, comp: c_int, data: *const anyopaque, stride_in_bytes: c_int) callconv(.C) c_int);
};

pub const truetype = struct {
    pub const c = @cImport({
        @cInclude("stb_rect_pack.h");
        @cInclude("stb_truetype.h");
    });

    const Buf = extern struct {
        data: [*c]u8,
        cursor: c_int,
        size: c_int,
    };

    pub const Font_Info = extern struct {
        userdata: *anyopaque,
        data: [*c]u8,
        fontstart: c_int,

        numGlyphs: c_int,

        loca: c_int,
        head: c_int,
        glyf: c_int,
        hhea: c_int,
        hmtx: c_int,
        kern: c_int,
        gpos: c_int,
        svg: c_int,

        index_map: c_int,
        indexToLocFormat: c_int,

        cff: Buf,
        charstrings: Buf,
        gsubrs: Buf,
        subrs: Buf,
        fontdicts: Buf,
        fdselect: Buf,
    };

    pub const Pack_Context = extern struct {
        user_allocator_context: *anyopaque,
        pack_info: *anyopaque,
        width: c_int,
        height: c_int,
        stride_in_bytes: c_int,
        padding: c_int,
        skip_missing: c_int,
        h_oversample: c_uint,
        v_oversample: c_uint,
        pixels: [*c]u8,
        nodes: *anyopaque,
    };

    pub const Packed_Char = extern struct {
        x0: c_ushort,
        y0: c_ushort,
        x1: c_ushort,
        y1: c_ushort,
        xoff: f32,
        yoff: f32,
        xadvance: f32,
        xoff2: f32,
        yoff2: f32,
    };

    pub const Pack_Range = extern struct {
        font_size: f32,
        first_unicode_codepoint_in_range: c_int,
        array_of_unicode_codepoints: [*c]c_int,
        num_chars: c_int,
        chardata_for_range: [*c]Packed_Char,
        h_oversample: u8,
        v_oversample: u8,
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

    pub const init_font = f("stbtt_InitFont", fn (info: *Font_Info, data: [*c]u8, offset: c_int) callconv(.C) c_int);
    pub const pack_begin = f("stbtt_PackBegin", fn (spc: *Pack_Context, pixels: [*c]u8, width: c_int, height: c_int, stride_in_bytes: c_int, padding: c_int, alloc_context: ?*anyopaque) callconv(.C) c_int);
    pub const pack_end = f("stbtt_PackEnd", fn (spc: *Pack_Context) callconv(.C) void);
    pub const pack_set_oversampling = f("stbtt_PackSetOversampling", fn (spc: *Pack_Context, h_oversample: c_uint, v_oversample: c_uint) callconv(.C) void);
    pub const pack_font_ranges = f("stbtt_PackFontRanges", fn (spc: *Pack_Context, fontdata: [*c]const u8, font_index: c_int, ranges: [*c]Pack_Range, num_ranges: c_int) callconv(.C) c_int);
    pub const pack_font_range = f("stbtt_PackFontRange", fn (spc: *Pack_Context, fontdata: [*c]const u8, font_index: c_int, font_size: f32, first_unicode_char_in_range: c_int, num_chars_in_range: c_int, chardata_for_range: [*c]Packed_Char) callconv(.C) c_int);
    pub const get_packed_quad = f("stbtt_GetPackedQuad", fn (chardata: [*]Packed_Char, pw: c_int, ph: c_int, char_index: c_int, xpos: *f32, ypos: *f32, q: *Aligned_Quad, align_to_integer: c_int) callconv(.C) void);
    pub const scale_for_pixel_height = f("stbtt_ScaleForPixelHeight", fn (info: *const Font_Info, pixels: f32) callconv(.C) f32);
    pub const get_font_vmetrics = f("stbtt_GetFontVMetrics", fn (info: *const Font_Info, ascent: ?*c_int, descent: ?*c_int, line_gap: ?*c_int) callconv(.C) void);
};

fn f(comptime name: []const u8, comptime T: type) *const T {
    return @extern(*const T, .{ .name = name, .library_name = "c" });
}
