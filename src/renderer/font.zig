const std = @import("std");
const fmt = std.fmt;
const mem = std.mem;

const log = std.log.scoped(.font);
const dlog = log.debug;
const elog = log.err;

const util = @import("../util.zig");
const streq = util.streq;

const allocators = @import("../allocators.zig");

const renderer = @import("renderer.zig");
const Texture = renderer.Texture;
const Resource_Load_Error = renderer.Resource_Load_Error;
const gl = renderer.gl;
const Vector2i = renderer.Vector2i;
const Vector2f = renderer.Vector2f;
const int = renderer.int;
const uint = renderer.uint;
const float = renderer.float;

const m = @import("../math.zig");

pub const Font_Load_Error = error{
    Font_Bitmap_Not_Square,
    Font_Cell_Size_To_Large,
    Font_File_Without_Fnt_Extension,
    Font_Invalid_Fnt_File,
    Font_Invalid_Fnt_Key_Value_Pair,
    Font_Invalid_Fnt_File_Integer_Value,
};

pub const Font = struct {
    size: float = 0,
    texture: Texture = .{},

    data: union(enum) {
        Invalid: void,
        Mono_Bitmap: struct {
            advance: float,
        },
        Bitmap: struct {
            line_height: uint,
            base: uint,
        },
    },

    /// Load font bitmap with fixed glyph size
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

        return .{
            .size = size,
            .texture = texture,
            .data = .{ .Mono_Bitmap = .{
                .advance = advance,
            } },
        };
    }

    inline fn readline(buf: []u8, reader: *const std.fs.File.Reader) !?[]const u8 {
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

    pub fn load_bitmap_path(path: []const u8) Resource_Load_Error!Font {
        const Inv_Font_Err = Font_Load_Error.Font_Invalid_Fnt_File;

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

        var size: uint = 0;
        var line_height: uint = 0;
        var base: uint = 0;
        var bitmap_file_name: []const u8 = undefined;
        var glyph_count: uint = 0;

        const reader = file.reader();
        var buf: [1024]u8 = undefined;
        {
            const info_line = try readline(&buf, &reader) orelse return Inv_Font_Err;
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
            const common_line = try readline(&buf, &reader) orelse return Inv_Font_Err;
            var common_line_it = mem.splitScalar(u8, common_line, ' ');

            if (common_line_it.next()) |first| {
                if (!streq(first, "common")) return Inv_Font_Err;
            } else return Inv_Font_Err;

            var found_line_height = false;
            var found_base = false;

            while (common_line_it.next()) |key_val| {
                const kv = try parse_key_val(key_val);

                if (streq("lineHeight", kv.key)) {
                    found_line_height = true;
                    line_height = try parse_int(uint, kv.value);
                } else if (streq("base", kv.key)) {
                    found_base = true;
                    base = try parse_int(uint, kv.value);
                } else if (streq("scaleW", kv.key)) {
                    // Ignored
                } else if (streq("scaleH", kv.key)) {
                    // Ignored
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
        }

        {
            const page_line = try readline(&buf, &reader) orelse return Inv_Font_Err;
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
        defer allocators.gpa.free(name_copy);
        mem.copyForwards(u8, name_copy, bitmap_file_name);
        bitmap_file_name = name_copy;

        {
            const chars_line = try readline(&buf, &reader) orelse return Inv_Font_Err;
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

        var parsed_chars: uint = 0;

        while (try readline(&buf, &reader)) |char_line| {
            if (parsed_chars >= glyph_count) {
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
                var xadvance: ?int = null;

                while (char_line_it.next()) |key_value| {
                    if (streq("", key_value)) continue;

                    const kv = try parse_key_val(key_value);
                    const n = try parse_int(int, kv.value);

                    if (streq("id", kv.key)) {
                        id = n;
                    } else if (streq("x", kv.key)) {
                        x = n;
                    } else if (streq("y", kv.key)) {
                        y = n;
                    } else if (streq("width", kv.key)) {
                        width = n;
                    } else if (streq("height", kv.key)) {
                        height = n;
                    } else if (streq("xoffset", kv.key)) {
                        // ignored
                    } else if (streq("yoffset", kv.key)) {
                        // ignored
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

                parsed_chars += 1;
            }
        }

        if (parsed_chars != glyph_count) {
            elog("Parsed character count ({}) does not match expected character count ({})", .{ parsed_chars, glyph_count });
            return Inv_Font_Err;
        }

        return .{
            .size = @floatFromInt(size),
            .data = .{ .Bitmap = .{
                .line_height = line_height,
                .base = base,
            } },
        };
    }

    pub inline fn draw(this: *const Font, pos: Vector2i, str: []const u8) void {
        var cpos = pos.to(float);

        switch (this.data) {
            .Invalid => unreachable,
            .Bitmap => {},
            .Mono_Bitmap => |font| {
                const advance: uint = @intFromFloat(font.advance);

                const x_max: uint = @intCast(@divTrunc(this.texture.width, advance));
                const f_tw: float = @floatFromInt(this.texture.width);
                const f_th: float = @floatFromInt(this.texture.height);
                const uv_w = font.advance / f_tw;
                const uv_h = this.size / f_th;

                gl.begin(gl.TRIANGLES);
                {
                    for (str) |cc| {

                        // TODO: FIXME: ' ' and '_' are swapped in the bitmap
                        const c = if (cc == ' ') '_' else if (cc == '_') ' ' else cc;
                        const i = c - 32;

                        const uv_x = (@as(float, @floatFromInt(i % x_max)) * font.advance) / f_tw;
                        const uv_y = (@as(float, @floatFromInt(i / x_max)) * this.size) / f_th;

                        const uv1 = Vector2f{ .x = uv_x, .y = uv_y };
                        const uv2 = uv1.add(.{ .y = uv_h });
                        const uv3 = uv2.add(.{ .x = uv_w });
                        const uv4 = uv1.add(.{ .x = uv_w });

                        const p1 = cpos.add(.{ .y = this.size });
                        const p2 = cpos;
                        const p3 = cpos.add(.{ .x = font.advance });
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

                        cpos.x += font.advance;
                    }
                }
                gl.end();
            },
        }
    }
};

inline fn parse_int(comptime T: type, str: []const u8) !T {
    return fmt.parseInt(T, str, 10) catch return Font_Load_Error.Font_Invalid_Fnt_File_Integer_Value;
}
