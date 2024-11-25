const renderer = @import("renderer.zig");
const Texture = renderer.Texture;
const Resource_Load_Error = renderer.Resource_Load_Error;

const m = @import("../math.zig");

pub const Font_Load_Error = error{
    Font_Bitmap_Not_Square,
    Font_Cell_Size_To_Large,
};

pub const Font = struct {
    size: m.Vector2(u32),
    texture: Texture,

    /// Load font data from .fnt file (including bitmap path)
    // pub fn load_path(path: []const u8) Resource_Load_Error!Font {
    //
    // }

    /// Load font bitmap with fixed glyph size
    pub fn load_bitmap_path(path: []const u8, advance: u32, size: u32) Resource_Load_Error!Font {
        const texture = try Texture.load_path(path);

        if (texture.width != texture.height) {
            return Font_Load_Error.Font_Bitmap_Not_Square;
        }

        if (advance > texture.width or size > texture.height) {
            return Font_Load_Error.Font_Cell_Size_To_Large;
        }

        return .{
            .size = .{ .x = advance, .y = size },
            .texture = texture,
        };
    }
};
