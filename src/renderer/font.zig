const std = @import("std");
const elog = std.log.err;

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
            return line;
        } else |err| switch (err) {
            error.StreamTooLong => @panic("load_bitmap_path(): line buffer too small"),
            else => return Resource_Load_Error.Read_Error,
        }
    }

    pub fn load_bitmap_path(path: []const u8) Resource_Load_Error!Font {
        const expected_ext = ".fnt";

        if (path.len < expected_ext.len or !std.mem.eql(u8, expected_ext, path[path.len - expected_ext.len ..])) {
            elog("Font path with invalid extension: '{s}'", .{path});
            return Resource_Load_Error.Font_File_Without_Fnt_Extension;
        }

        const size: uint = 0;
        const line_height: uint = 0;

        const file = std.fs.cwd().openFile(path, .{}) catch {
            elog("openFile failed with relative path: '{s}'", .{path});

            var cbuf: [1024]u8 = undefined;
            if (std.process.getCwd(&cbuf)) |cwd| {
                elog("    cwd: '{s}'", .{cwd});
            } else |_| {}

            return Resource_Load_Error.File_Doesnt_Exist;
        };
        defer file.close();

        const reader = file.reader();

        var buf: [1024]u8 = undefined;

        const Inv_Font_Err = Font_Load_Error.Font_Invalid_Fnt_File;

        const info_line = try readline(&buf, &reader) orelse return Inv_Font_Err;
        var info_line_it = std.mem.splitScalar(u8, info_line, ' ');
        if (info_line_it.next()) |first| {
            if (!std.mem.eql(u8, first, "info")) return Inv_Font_Err;
        } else return Inv_Font_Err;
        elog("info: {s}", .{info_line_it.rest()});

        const common_line = try readline(&buf, &reader) orelse return Inv_Font_Err;
        var common_line_it = std.mem.splitScalar(u8, common_line, ' ');
        if (common_line_it.next()) |first| {
            if (!std.mem.eql(u8, first, "common")) return Inv_Font_Err;
        } else return Inv_Font_Err;
        elog("common: {s}", .{common_line_it.rest()});

        const page_line = try readline(&buf, &reader) orelse return Inv_Font_Err;
        var page_line_it = std.mem.splitScalar(u8, page_line, ' ');
        if (page_line_it.next()) |first| {
            if (!std.mem.eql(u8, first, "page")) return Inv_Font_Err;
        } else return Inv_Font_Err;
        elog("page: {s}", .{page_line_it.rest()});

        const chars_line = try readline(&buf, &reader) orelse return Inv_Font_Err;
        var chars_line_it = std.mem.splitScalar(u8, chars_line, ' ');
        if (chars_line_it.next()) |first| {
            if (std.mem.eql(u8, first, "page")) {
                elog("Multi page fonts are not supported", .{});
                return Inv_Font_Err;
            }

            if (!std.mem.eql(u8, first, "chars")) return Inv_Font_Err;
        } else return Inv_Font_Err;
        elog("chars: {s}", .{chars_line_it.rest()});

        while (try readline(&buf, &reader)) |line| {
            elog("{s}", .{line});
        }

        return .{
            .size = size,
            .data = .{ .Bitmap = .{
                .line_height = line_height,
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
