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
};

pub const Font = struct {
    size: float,
    texture: Texture,

    data: union(enum) {
        Mono_Bitmap: struct {
            advance: float,
        },
        Bitmap: struct {},
    },

    /// Load font data from .fnt file (including bitmap path)
    // pub fn load_path(path: []const u8) Resource_Load_Error!Font {
    //
    // }

    /// Load font bitmap with fixed glyph size
    pub fn load_mono_bitmap_path(path: []const u8, size: f32, advance: f32) Resource_Load_Error!Font {
        const texture = try Texture.load_path(path);

        if (texture.width != texture.height) {
            return Font_Load_Error.Font_Bitmap_Not_Square;
        }

        if (advance > @as(@TypeOf(advance), @floatFromInt(texture.width)) or
            size > @as(@TypeOf(size), @floatFromInt(texture.height)))
        {
            return Font_Load_Error.Font_Cell_Size_To_Large;
        }

        return .{
            .size = size,
            .texture = texture,
            .data = .{ .Mono_Bitmap = .{
                .advance = advance,
            } },
        };
    }

    pub inline fn draw(this: *const Font, pos: Vector2i, str: []const u8) void {
        var cpos = pos.to(float);

        switch (this.data) {
            .Bitmap => unreachable,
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
