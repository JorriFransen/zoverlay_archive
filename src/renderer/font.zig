const std = @import("std");
const fmt = std.fmt;
const mem = std.mem;
const assert = std.debug.assert;

const log = std.log.scoped(.font);
const dlog = log.debug;
const elog = log.err;
const ilog = log.info;

const util = @import("../util.zig");
const streq = util.streq;

const allocators = @import("../allocators.zig");

const renderer = @import("renderer.zig");
const Color = renderer.Color;
const Texture = renderer.Texture;
const Texture_Data = renderer.Texture_Data;
const Resource_Load_Error = renderer.Resource_Load_Error;
const gl = renderer.gl;
const Vector2i = renderer.Vector2i;
const Vector2f = renderer.Vector2f;
const Rectf = renderer.Rectf;
const Recti = renderer.Recti;
const int = renderer.int;
const uint = renderer.uint;
const float = renderer.float;

const stbtt = @import("../stb.zig").truetype;
const stbi = @import("../stb.zig").image;

pub const Font_Load_Error = error{
    Font_Bitmap_Not_Square,
    Font_Cell_Size_To_Large,
    Font_File_Without_Fnt_Extension,
    Font_Invalid_Fnt_File,
    Font_Invalid_Fnt_Key_Value_Pair,
    Font_Invalid_Fnt_File_Integer_Value,
};

const Parsed_Fnt_Data = struct {
    size: uint,
    data: Font.Bitmap_Data,
    bitmap_file_name: []const u8,
    texture_size: Vector2i,

    pub fn destroy(this: *@This()) void {
        allocators.gpa.free(this.bitmap_file_name);
    }
};

pub const Font = struct {
    const Glyph = struct {
        uv_rect: Rectf,
        advance: float,
        offset: Vector2f,
        size: Vector2f,
    };

    const Mono_Bitmap_Data = struct {
        advance: float,
    };

    const Bitmap_Data = struct {
        line_height: uint,
        base: uint,

        invalid_glyph: bool,
        first_glyph: u8,
        valid_glyphs: u32,

        glyphs: []const Glyph,
    };

    const Truetype_Data = struct {
        base: float,

        first_glyph: u8,
        valid_glyphs: u32,

        chardata: []stbtt.Packed_Char,
    };

    size: float,
    texture: Texture,

    data: union(enum) {
        Invalid: void,
        Mono_Bitmap: Mono_Bitmap_Data,
        Bitmap: Bitmap_Data,
        Truetype: Truetype_Data,
    },

    pub fn load_mono_bitmap_path(path: []const u8, size: f32, advance: f32) Resource_Load_Error!Font {
        const texture = try Texture.load_path(path);

        if (texture.width != texture.height) {
            return Resource_Load_Error.Font_Bitmap_Not_Square;
        }

        if (advance > @as(@TypeOf(advance), @floatFromInt(texture.width)) or
            size > @as(@TypeOf(size), @floatFromInt(texture.height)))
        {
            return Resource_Load_Error.Font_Cell_Size_To_Large;
        }

        ilog("Loaded bitmap font: '{s}'", .{path});

        return .{
            .size = size,
            .texture = texture,
            .data = .{ .Mono_Bitmap = .{
                .advance = advance,
            } },
        };
    }

    pub fn load_bitmap_path(path: []const u8) Resource_Load_Error!Font {
        const expected_ext = ".fnt";

        if (path.len < expected_ext.len or !streq(expected_ext, path[path.len - expected_ext.len ..])) {
            elog("Font path with invalid extension: '{s}'", .{path});
            return Resource_Load_Error.Font_File_Without_Fnt_Extension;
        }

        const file = std.fs.cwd().openFile(path, .{}) catch {
            elog("openFile failed with relative path: '{s}'", .{path});

            var cbuf: [1024]u8 = undefined;
            if (std.process.getCwd(&cbuf)) |cwd| {
                elog("    cwd: '{s}'", .{cwd});
            } else |_| {}

            return Resource_Load_Error.File_Doesnt_Exist;
        };
        defer file.close();

        var buf = std.io.bufferedReader(file.reader());
        const reader = buf.reader().any();

        var parsed_fnt = try parse_fnt_data(&reader);
        defer parsed_fnt.destroy();

        const fnt_folder = std.fs.path.dirname(path) orelse "";
        const bitmap_path = std.fs.path.join(allocators.gpa, &.{ fnt_folder, parsed_fnt.bitmap_file_name }) catch unreachable;
        defer allocators.gpa.free(bitmap_path);
        dlog("Bitmap path: {s}", .{bitmap_path});

        const texture = try Texture.load_path(bitmap_path);
        dlog("Loaded bitmap dimensions: {}, {}", .{ texture.width, texture.height });
        assert(parsed_fnt.texture_size.x == texture.width);
        assert(parsed_fnt.texture_size.y == texture.height);

        ilog("Loaded font: '{s}'", .{path});
        ilog("  base: {}", .{parsed_fnt.data.base});

        return .{
            .size = @floatFromInt(parsed_fnt.size),
            .texture = texture,
            .data = .{ .Bitmap = parsed_fnt.data },
        };
    }

    pub fn load_truetype_path(path: []const u8, size: float) Resource_Load_Error!Font {
        const expected_ext = ".ttf";

        if (path.len < expected_ext.len or !streq(expected_ext, path[path.len - expected_ext.len ..])) {
            elog("Font path with invalid extension: '{s}'", .{path});
            return Resource_Load_Error.Font_File_Without_Fnt_Extension;
        }

        const file = std.fs.cwd().openFile(path, .{}) catch {
            elog("openFile failed with relative path: '{s}'", .{path});

            var cbuf: [1024]u8 = undefined;
            if (std.process.getCwd(&cbuf)) |cwd| {
                elog("    cwd: '{s}'", .{cwd});
            } else |_| {}

            return Resource_Load_Error.File_Doesnt_Exist;
        };
        defer file.close();

        dlog("Loading ttf font: '{s}'", .{path});

        const file_data = file.readToEndAlloc(allocators.gpa, 1 << 20) catch |err| switch (err) {
            error.FileTooBig => @panic("Font too big"),
            else => unreachable,
        };
        defer allocators.gpa.free(file_data);

        // TODO: Allocate big buffer, bit try packing with smaller sizes first.
        const bitmap_width = 512;
        const bitmap_height = 512;
        const bitmap_data = allocators.gpa.alloc(u8, bitmap_width * bitmap_height) catch unreachable;
        defer allocators.gpa.free(bitmap_data);

        const first_char = ' ';
        const last_char = '~';
        const char_count = (last_char - first_char) + 2;

        var font_info: stbtt.Font_Info = undefined;
        const finit_res = stbtt.init_font(&font_info, file_data.ptr, 0);
        assert(finit_res != 0);

        const scale = stbtt.scale_for_pixel_height(&font_info, size);
        dlog("scale: {}", .{scale});

        var ascent: c_int = undefined;
        stbtt.get_font_vmetrics(&font_info, &ascent, null, null);
        const baseline = @as(f32, @floatFromInt(ascent)) * scale;
        dlog("baseline: {}", .{baseline});

        const chardata = allocators.resource_allocator.alloc(stbtt.Packed_Char, char_count) catch unreachable;

        var pack_context: stbtt.Pack_Context = undefined;
        const pack_begin_res = stbtt.pack_begin(&pack_context, bitmap_data.ptr, bitmap_width, bitmap_height, 0, 1, null);
        assert(pack_begin_res == 1);
        {
            stbtt.pack_set_oversampling(&pack_context, 1, 1);
            const pack_res = stbtt.pack_font_range(&pack_context, file_data.ptr, 0, size, first_char, char_count, chardata.ptr);
            dlog("Pack res: {}", .{pack_res});
            assert(pack_res == 1);
        }
        stbtt.pack_end(&pack_context);

        var max_y: u32 = 0;
        for (chardata) |cd| {
            if (cd.y1 > max_y) {
                max_y = cd.y1;
                // dlog("max y char: '{c}' {}", .{ @as(u8, @intCast(i)) + ' ', cd });
            }
        }

        if (renderer._DEBUG_RENDER_FONT) {
            const bitmap_path = util.stack_bufprintZ(1024, "{s}.png", .{path});
            _ = stbi.write_png(@ptrCast(bitmap_path.ptr), bitmap_width, @intCast(max_y), 1, bitmap_data.ptr, 0);
        }

        const texture_data = Texture_Data{
            .width = bitmap_width,
            .height = max_y,
            .channels = 1,
            .data = bitmap_data.ptr,
        };
        const texture = Texture.load(&texture_data);

        return .{
            .size = size,
            .texture = texture,
            .data = .{
                .Truetype = .{
                    .base = size - baseline,
                    .first_glyph = first_char,
                    .valid_glyphs = char_count - 1,
                    .chardata = chardata,
                },
            },
        };
    }

    pub fn draw(this: *const Font, pos: Vector2i, str: []const u8) void {
        switch (this.data) {
            .Invalid => unreachable,

            .Mono_Bitmap => |data| {
                var cpos = pos.to(float);
                const advance: uint = @intFromFloat(data.advance);

                const x_max: uint = @intCast(@divTrunc(this.texture.width, advance));
                const f_tw: float = @floatFromInt(this.texture.width);
                const f_th: float = @floatFromInt(this.texture.height);
                const uv_w = data.advance / f_tw;
                const uv_h = this.size / f_th;

                gl.begin(gl.TRIANGLES);
                {
                    for (str) |cc| {

                        // TODO: FIXME: ' ' and '_' are swapped in the bitmap
                        const c = if (cc == ' ') '_' else if (cc == '_') ' ' else cc;

                        const i = if (c >= 32 and c <= 126) c - 32 else 127 - 32;

                        const uv_x = (@as(float, @floatFromInt(i % x_max)) * data.advance) / f_tw;
                        const uv_y = (@as(float, @floatFromInt(i / x_max)) * this.size) / f_th;

                        const uv1 = Vector2f{ .x = uv_x, .y = uv_y };
                        const uv2 = uv1.add(.{ .y = uv_h });
                        const uv3 = uv2.add(.{ .x = uv_w });
                        const uv4 = uv1.add(.{ .x = uv_w });

                        const p1 = cpos.add(.{ .y = this.size });
                        const p2 = cpos;
                        const p3 = cpos.add(.{ .x = data.advance });
                        const p4 = p3.add(.{ .y = this.size });

                        // TODO: Use im_texture_uv
                        renderer.im_uv(uv1.x, uv1.y);
                        renderer.im_vertexf(&p1);
                        renderer.im_uv(uv2.x, uv2.y);
                        renderer.im_vertexf(&p2);
                        renderer.im_uv(uv4.x, uv4.y);
                        renderer.im_vertexf(&p4);

                        renderer.im_uv(uv4.x, uv4.y);
                        renderer.im_vertexf(&p4);
                        renderer.im_uv(uv2.x, uv2.y);
                        renderer.im_vertexf(&p2);
                        renderer.im_uv(uv3.x, uv3.y);
                        renderer.im_vertexf(&p3);

                        if (renderer.DEBUG_RENDER_FONT()) {
                            gl.end();
                            defer gl.begin(gl.TRIANGLES);

                            this.texture.unbind();
                            defer this.texture.bind();

                            var color: Color = undefined;
                            gl.getFloatv(gl.CURRENT_COLOR, @ptrCast(&color));
                            defer renderer.im_color(&color);

                            renderer.im_lines_strip(float, &.{ p1, p2, p3, p4, p1 }, .{
                                .color = Color.BLUE,
                                .width = 1,
                            });
                        }

                        cpos.x += data.advance;
                    }
                }
                gl.end();
            },

            .Bitmap => |data| {
                var cpos = pos.to(float);
                gl.begin(gl.TRIANGLES);
                {
                    for (str) |c| {
                        const i = if (c >= data.first_glyph and c < data.first_glyph + data.valid_glyphs) (c - data.first_glyph) + 1 else 0;
                        const glyph = data.glyphs[i];

                        const left = cpos.x + glyph.offset.x;
                        const right = left + glyph.size.x;
                        const top = cpos.y + @as(float, @floatFromInt(data.line_height)) - glyph.offset.y;
                        const bottom = top - glyph.size.y;

                        const p1 = Vector2f{ .x = left, .y = top };
                        const p2 = Vector2f{ .x = left, .y = bottom };
                        const p3 = Vector2f{ .x = right, .y = bottom };
                        const p4 = Vector2f{ .x = right, .y = top };

                        const uv1 = glyph.uv_rect.pos_tl();
                        const uv2 = glyph.uv_rect.pos_bl();
                        const uv3 = glyph.uv_rect.pos_br();
                        const uv4 = glyph.uv_rect.pos_tr();

                        // TODO: Use im_texture_uv
                        renderer.im_uv(uv1.x, uv1.y);
                        renderer.im_vertexf(&p1);
                        renderer.im_uv(uv2.x, uv2.y);
                        renderer.im_vertexf(&p2);
                        renderer.im_uv(uv4.x, uv4.y);
                        renderer.im_vertexf(&p4);

                        renderer.im_uv(uv4.x, uv4.y);
                        renderer.im_vertexf(&p4);
                        renderer.im_uv(uv2.x, uv2.y);
                        renderer.im_vertexf(&p2);
                        renderer.im_uv(uv3.x, uv3.y);
                        renderer.im_vertexf(&p3);

                        if (renderer.DEBUG_RENDER_FONT()) {
                            gl.end();
                            defer gl.begin(gl.TRIANGLES);

                            this.texture.unbind();
                            defer this.texture.bind();

                            var color: Color = undefined;
                            gl.getFloatv(gl.CURRENT_COLOR, @ptrCast(&color));
                            defer renderer.im_color(&color);

                            renderer.im_lines_strip(float, &.{ p1, p2, p3, p4, p1 }, .{
                                .color = Color.RED,
                                .width = 1,
                            });

                            const dp2 = cpos;
                            const dp1 = dp2.add(.{ .y = @floatFromInt(data.line_height) });
                            const dp3 = dp2.add(.{ .x = glyph.advance });
                            const dp4 = dp1.add(.{ .x = glyph.advance });

                            renderer.im_lines_strip(float, &.{ dp1, dp2, dp3, dp4, dp1 }, .{
                                .color = Color.BLUE,
                                .width = 1,
                            });

                            const base1 = cpos.to(int).add(.{ .y = @intCast(data.line_height - data.base) });
                            const base2 = base1.add(.{ .x = @intFromFloat(glyph.advance) });
                            renderer.im_lines(&.{ base1, base2 }, .{ .color = Color.GREEN, .width = 1 });
                        }

                        cpos.x += glyph.advance;
                    }
                }
                gl.end();
            },

            .Truetype => |data| {
                const shf = @as(float, @floatFromInt(renderer.screen_height));

                var fpos = pos.to(float);
                const y_offset_base = fpos.y + data.base;

                gl.begin(gl.TRIANGLES);
                {
                    for (str) |c| {
                        const i: c_int = if (c >= data.first_glyph and c < data.first_glyph + data.valid_glyphs) (c - data.first_glyph) else @intCast(data.valid_glyphs);

                        var quad: stbtt.Aligned_Quad = undefined;

                        var stb_pos = Vector2f{ .x = fpos.x, .y = shf - y_offset_base };
                        stbtt.get_packed_quad(data.chardata.ptr, @intCast(this.texture.width), @intCast(this.texture.height), i, &stb_pos.x, &stb_pos.y, &quad, 0);
                        assert(stb_pos.y == shf - y_offset_base);

                        const y0 = shf - quad.y0;
                        const y1 = shf - quad.y1;

                        const p1 = Vector2f{ .x = quad.x0, .y = y0 };
                        const p2 = Vector2f{ .x = quad.x0, .y = y1 };
                        const p3 = Vector2f{ .x = quad.x1, .y = y1 };
                        const p4 = Vector2f{ .x = quad.x1, .y = y0 };

                        renderer.im_uv(quad.s0, quad.t0);
                        renderer.im_vertexf(&p1);
                        renderer.im_uv(quad.s0, quad.t1);
                        renderer.im_vertexf(&p2);
                        renderer.im_uv(quad.s1, quad.t0);
                        renderer.im_vertexf(&p4);

                        renderer.im_uv(quad.s1, quad.t0);
                        renderer.im_vertexf(&p4);
                        renderer.im_uv(quad.s0, quad.t1);
                        renderer.im_vertexf(&p2);
                        renderer.im_uv(quad.s1, quad.t1);
                        renderer.im_vertexf(&p3);

                        if (renderer.DEBUG_RENDER_FONT()) {
                            gl.end();
                            defer gl.begin(gl.TRIANGLES);

                            this.texture.unbind();
                            defer this.texture.bind();

                            var color: Color = undefined;
                            gl.getFloatv(gl.CURRENT_COLOR, @ptrCast(&color));
                            defer renderer.im_color(&color);

                            renderer.im_lines_strip(float, &.{ p1, p2, p3, p4, p1 }, .{
                                .color = Color.RED,
                                .width = 1,
                            });

                            const advance = stb_pos.x - fpos.x;
                            const dp1 = Vector2f{ .x = fpos.x, .y = fpos.y + this.size };
                            const dp2 = Vector2f{ .x = fpos.x, .y = fpos.y };
                            const dp3 = Vector2f{ .x = fpos.x + advance, .y = fpos.y };
                            const dp4 = Vector2f{ .x = fpos.x + advance, .y = fpos.y + this.size };

                            renderer.im_lines_strip(float, &.{ dp1, dp2, dp3, dp4, dp1 }, .{
                                .color = Color.BLUE,
                                .width = 1,
                            });

                            const base1 = Vector2f{ .x = fpos.x, .y = fpos.y + data.base };
                            const base2 = Vector2f{ .x = fpos.x + advance, .y = fpos.y + data.base };
                            renderer.im_lines(&.{ base1.to(int), base2.to(int) }, .{ .color = Color.GREEN, .width = 1 });
                        }

                        fpos.x = stb_pos.x;
                    }
                }
                gl.end();
            },
        }
    }
};

const Parse_Error = Font_Load_Error || error{
    Read_Error,
    Resource_Arena_Out_Of_Memory,
};

fn parse_fnt_data(reader: *const std.io.AnyReader) Parse_Error!Parsed_Fnt_Data {
    const Inv_Font_Err = Font_Load_Error.Font_Invalid_Fnt_File;

    var size: uint = 0;
    var line_height: uint = 0;
    var base: uint = 0;
    var bitmap_file_name: []const u8 = undefined;
    var glyph_count: uint = 0;

    var scale_w: int = 1;
    var scale_h: int = 1;

    var buf: [1024]u8 = undefined;

    {
        const info_line = try readline(&buf, reader) orelse return Inv_Font_Err;
        var info_line_it = mem.splitScalar(u8, info_line, ' ');

        if (info_line_it.next()) |first| {
            if (!streq(first, "info")) return Inv_Font_Err;
        } else return Inv_Font_Err;

        var found_size = false;

        while (info_line_it.next()) |key_val| {
            const kv = try parse_key_val(key_val);

            if (streq("face", kv.key)) {
                dlog("loading face: {s}", .{kv.value});
            } else if (streq("size", kv.key)) {
                found_size = true;
                size = try parse_int(uint, kv.value);
            } else if (streq("bold", kv.key)) {
                // Ignored
            } else if (streq("italic", kv.key)) {
                // Ignored
            } else if (streq("charset", kv.key)) {
                // Ignored
            } else if (streq("unicode", kv.key)) {
                // Ignored
            } else if (streq("stretchH", kv.key)) {
                // Ignored
            } else if (streq("smooth", kv.key)) {
                // Ignored
            } else if (streq("aa", kv.key)) {
                // Ignored
            } else if (streq("padding", kv.key)) {
                var p_it = mem.splitScalar(u8, kv.value, ',');
                while (p_it.next()) |n_str| {
                    const n = try parse_int(int, n_str);
                    if (n != 0) {
                        elog("Expected 0 padding", .{});
                        return Inv_Font_Err;
                    }
                }
            } else if (streq("spacing", kv.key)) {
                var s_it = mem.splitScalar(u8, kv.value, ',');
                while (s_it.next()) |n_str| {
                    const n = try parse_int(int, n_str);
                    if (n != 0) {
                        elog("Expected 0 spacing", .{});
                        return Inv_Font_Err;
                    }
                }
            } else if (streq("outline", kv.key)) {
                const n = try parse_int(int, kv.value);
                if (n != 0) {
                    elog("Expected 0 outline", .{});
                    return Inv_Font_Err;
                }
            } else {
                elog("Unexpected key: '{s}'", .{kv.key});
                return Inv_Font_Err;
            }
        }

        if (!found_size) {
            elog("Missing expected key 'face' in info line", .{});
            return Inv_Font_Err;
        }
    }

    {
        const common_line = try readline(&buf, reader) orelse return Inv_Font_Err;
        var common_line_it = mem.splitScalar(u8, common_line, ' ');

        if (common_line_it.next()) |first| {
            if (!streq(first, "common")) return Inv_Font_Err;
        } else return Inv_Font_Err;

        var found_line_height = false;
        var found_base = false;
        var found_scale_w = false;
        var found_scale_h = false;

        while (common_line_it.next()) |key_val| {
            const kv = try parse_key_val(key_val);

            if (streq("lineHeight", kv.key)) {
                found_line_height = true;
                line_height = try parse_int(uint, kv.value);
            } else if (streq("base", kv.key)) {
                found_base = true;
                base = try parse_int(uint, kv.value);
            } else if (streq("scaleW", kv.key)) {
                found_scale_w = true;
                scale_w = try parse_int(int, kv.value);
            } else if (streq("scaleH", kv.key)) {
                found_scale_h = true;
                scale_h = try parse_int(int, kv.value);
            } else if (streq("pages", kv.key)) {
                const n = try parse_int(uint, kv.value);
                if (n != 1) {
                    elog("Expected exactly 1 font page!", .{});
                    return Inv_Font_Err;
                }
            } else if (streq("packed", kv.key)) {
                // Ignored
            } else if (streq("alphaChnl", kv.key)) {
                const n = try parse_int(uint, kv.value);
                if (n != 1) {
                    elog("Expected alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0", .{});
                    return Inv_Font_Err;
                }
            } else if (streq("redChnl", kv.key)) {
                const n = try parse_int(uint, kv.value);
                if (n != 0) {
                    elog("Expected alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0", .{});
                    return Inv_Font_Err;
                }
            } else if (streq("greenChnl", kv.key)) {
                const n = try parse_int(uint, kv.value);
                if (n != 0) {
                    elog("Expected alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0", .{});
                    return Inv_Font_Err;
                }
            } else if (streq("blueChnl", kv.key)) {
                const n = try parse_int(uint, kv.value);
                if (n != 0) {
                    elog("Expected alphaChnl=1 redChnl=0 greenChnl=0 blueChnl=0", .{});
                    return Inv_Font_Err;
                }
            } else {
                elog("Unexpected key: '{s}'", .{kv.key});
                return Inv_Font_Err;
            }
        }

        if (!found_line_height) {
            elog("Missing expected key 'lineHeight' in common line", .{});
            return Inv_Font_Err;
        }
        if (!found_base) {
            elog("Missing expected key 'base' in common line", .{});
            return Inv_Font_Err;
        }
        if (!found_scale_w) {
            elog("Missing expected key 'scale_w' in common line", .{});
            return Inv_Font_Err;
        }
        if (!found_scale_h) {
            elog("Missing expected key 'scale_h' in common line", .{});
            return Inv_Font_Err;
        }
    }

    {
        const page_line = try readline(&buf, reader) orelse return Inv_Font_Err;
        var page_line_it = mem.splitScalar(u8, page_line, ' ');

        if (page_line_it.next()) |first| {
            if (!streq(first, "page")) return Inv_Font_Err;
        } else return Inv_Font_Err;

        var bitmap_file_name_found = false;

        while (page_line_it.next()) |key_val| {
            const kv = try parse_key_val(key_val);

            if (streq("id", kv.key)) {
                const n = try parse_int(u8, kv.value);
                if (n != 0) {
                    elog("Expected id=0", .{});
                    return Inv_Font_Err;
                }
            } else if (streq("file", kv.key)) {
                bitmap_file_name_found = true;
                bitmap_file_name = kv.value;
            } else {
                elog("Unexpected key: '{s}'", .{kv.key});
                return Inv_Font_Err;
            }
        }

        if (!bitmap_file_name_found) {
            elog("Missing expected key 'file' in page line", .{});
            return Inv_Font_Err;
        }
    }

    const name_copy = allocators.gpa.alloc(u8, bitmap_file_name.len) catch unreachable;
    mem.copyForwards(u8, name_copy, bitmap_file_name);
    bitmap_file_name = name_copy;

    {
        const chars_line = try readline(&buf, reader) orelse return Inv_Font_Err;
        var chars_line_it = mem.splitScalar(u8, chars_line, ' ');

        if (chars_line_it.next()) |first| {
            if (streq(first, "page")) {
                elog("Multi page fonts are not supported", .{});
                return Inv_Font_Err;
            }

            if (!streq(first, "chars")) return Inv_Font_Err;
        } else return Inv_Font_Err;

        var found_glyph_count = false;

        while (chars_line_it.next()) |key_value| {
            const kv = try parse_key_val(key_value);

            if (streq("count", kv.key)) {
                found_glyph_count = true;
                glyph_count = try parse_int(uint, kv.value);
            } else {
                elog("Unexpected key '{s}'", .{kv.key});
            }
        }

        if (!found_glyph_count) {
            elog("Missing expected key 'count' in chars line", .{});
            return Inv_Font_Err;
        }
    }

    const glyphs = allocators.resource_allocator.alloc(Font.Glyph, glyph_count) catch
        return Resource_Load_Error.Resource_Arena_Out_Of_Memory;

    var found_invalid_glyph = false;
    var glyph_idx: usize = 0;
    var first_char: ?u8 = null;

    while (try readline(&buf, reader)) |char_line| : (glyph_idx += 1) {
        if (glyph_idx >= glyph_count) {
            elog("unparsed line: {s}", .{char_line});
        } else {
            var char_line_it = mem.splitScalar(u8, char_line, ' ');

            if (char_line_it.next()) |first| {
                if (!streq(first, "char")) return Inv_Font_Err;
            } else return Inv_Font_Err;

            var id: ?int = null;
            var x: ?int = null;
            var y: ?int = null;
            var width: ?int = null;
            var height: ?int = null;
            var xoffset: ?int = null;
            var yoffset: ?int = null;
            var xadvance: ?int = null;

            while (char_line_it.next()) |key_value| {
                if (streq("", key_value)) continue;

                const kv = try parse_key_val(key_value);
                const n = try parse_int(int, kv.value);

                if (streq("id", kv.key)) {
                    id = n;
                    if (n == -1) {
                        assert(!found_invalid_glyph);
                        found_invalid_glyph = true;
                    } else if (first_char == null) {
                        first_char = @intCast(n);
                    }
                } else if (streq("x", kv.key)) {
                    x = n;
                } else if (streq("y", kv.key)) {
                    y = n;
                } else if (streq("width", kv.key)) {
                    width = n;
                } else if (streq("height", kv.key)) {
                    height = n;
                } else if (streq("xoffset", kv.key)) {
                    xoffset = n;
                } else if (streq("yoffset", kv.key)) {
                    yoffset = n;
                } else if (streq("xadvance", kv.key)) {
                    xadvance = n;
                } else if (streq("page", kv.key)) {
                    // ignored
                } else if (streq("chnl", kv.key)) {
                    // ignored
                }
            }

            if (id == null) {
                elog("Missing expected key 'id' in char line", .{});
                return Inv_Font_Err;
            }
            if (x == null) {
                elog("Missing expected key 'x' in char line", .{});
                return Inv_Font_Err;
            }
            if (y == null) {
                elog("Missing expected key 'y' in char line", .{});
                return Inv_Font_Err;
            }
            if (width == null) {
                elog("Missing expected key 'width' in char line", .{});
                return Inv_Font_Err;
            }
            if (height == null) {
                elog("Missing expected key 'height' in char line", .{});
                return Inv_Font_Err;
            }
            if (xadvance == null) {
                elog("Missing expected key 'xadvance' in char line", .{});
                return Inv_Font_Err;
            }

            const scale_wf: float = @floatFromInt(scale_w);
            const scale_hf: float = @floatFromInt(scale_h);

            const leftf = @as(float, @floatFromInt(x.?)) / scale_wf;
            const rightf = @as(float, @floatFromInt(x.? + width.?)) / scale_wf;
            const topf = @as(float, @floatFromInt(y.?)) / scale_hf;
            const bottomf = @as(float, @floatFromInt(y.? + height.?)) / scale_hf;

            glyphs[glyph_idx] = .{
                .uv_rect = .{ .left = leftf, .right = rightf, .bottom = bottomf, .top = topf },
                .advance = @floatFromInt(xadvance.?),
                .offset = .{ .x = @floatFromInt(xoffset.?), .y = @floatFromInt(yoffset.?) },
                .size = .{ .x = @floatFromInt(width.?), .y = @floatFromInt(height.?) },
            };
        }
    }

    if (glyph_idx != glyph_count) {
        elog("Parsed character count ({}) does not match expected character count ({})", .{ glyph_idx, glyph_count });
        return Inv_Font_Err;
    }

    const valid_glyphs = if (found_invalid_glyph) glyph_count - 1 else glyph_count;
    dlog("invalid_char_glyph: {}, first_glyph: {}, valid_glyphs: {}", .{ found_invalid_glyph, first_char.?, valid_glyphs });

    return .{
        .size = size,
        .data = .{
            .line_height = line_height,
            .base = base,
            .invalid_glyph = found_invalid_glyph,
            .first_glyph = first_char.?,
            .valid_glyphs = valid_glyphs,
            .glyphs = glyphs,
        },
        .bitmap_file_name = bitmap_file_name,
        .texture_size = .{ .x = scale_w, .y = scale_h },
    };
}

inline fn parse_int(comptime T: type, str: []const u8) !T {
    return fmt.parseInt(T, str, 10) catch return Font_Load_Error.Font_Invalid_Fnt_File_Integer_Value;
}

inline fn readline(buf: []u8, reader: *const std.io.AnyReader) error{Read_Error}!?[]const u8 {
    if (reader.readUntilDelimiterOrEof(buf, '\n')) |line| {
        if (line) |l| {
            if (l[l.len - 1] == '\r') return l[0 .. l.len - 1];
        }
        return line;
    } else |err| switch (err) {
        error.StreamTooLong => @panic("load_bitmap_path(): line buffer too small"),
        else => return Resource_Load_Error.Read_Error,
    }
}

const Key_Val = struct {
    key: []const u8,
    value: []const u8,
};

fn parse_key_val(key_val: []const u8) error{Font_Invalid_Fnt_Key_Value_Pair}!Key_Val {
    const err = Font_Load_Error.Font_Invalid_Fnt_Key_Value_Pair;
    const eq_idx = mem.indexOfScalar(u8, key_val, '=') orelse return err;

    if (eq_idx < 1 or eq_idx == key_val.len - 1) return err;

    var value = key_val[eq_idx + 1 ..];
    if (value[0] == '"') {
        if (value[value.len - 1] != '"') {
            dlog("Expected closing '\"'", .{});
            return err;
        }
        value = value[1 .. value.len - 1];
    }

    return .{
        .key = key_val[0..eq_idx],
        .value = value,
    };
}
