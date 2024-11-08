const std = @import("std");
const assert = std.debug.assert;

pub fn Vector2(comptime T: type) type {
    return struct {
        x: T = 0,
        y: T = 0,

        pub fn init(x: T, y: T) @This() {
            return @This(){ .x = x, .y = y };
        }

        pub fn sub(this: *const @This(), other: @This()) @This() {
            return .{ .x = this.x - other.x, .y = this.y - other.y };
        }
    };
}

pub fn Rect(comptime T: type) type {
    return struct {
        left: T,
        right: T,
        top: T,
        bottom: T,

        pub fn init(left: T, right: T, top: T, bottom: T) @This() {
            return @This(){ .left = left, .right = right, .top = top, .bottom = bottom };
        }

        pub fn moved_bl_to(this: *const @This(), new_bl: Vector2(T)) @This() {
            const width = this.right - this.left;
            const height = this.top - this.bottom;
            return .{
                .left = new_bl.x,
                .bottom = new_bl.y,
                .right = new_bl.x + width,
                .top = new_bl.y + height,
            };
        }

        pub fn move(this: *const @This(), d: Vector2(T)) @This() {
            return .{
                .left = this.left + d.x,
                .right = this.right + d.x,
                .bottom = this.bottom + d.y,
                .top = this.top + d.y,
            };
        }

        pub fn pos_bl(this: *const @This()) Vector2(T) {
            return .{ .x = this.left, .y = this.bottom };
        }

        pub fn intersects_point(this: *const @This(), p: Vector2(T)) bool {
            return p.x >= this.left and p.x <= this.right and p.y >= this.bottom and p.y <= this.top;
        }
    };
}
