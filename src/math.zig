const std = @import("std");
const assert = std.debug.assert;

pub fn Vector2(comptime T: type) type {
    return packed struct {
        x: T = 0,
        y: T = 0,

        pub inline fn init(x: T, y: T) @This() {
            return @This(){ .x = x, .y = y };
        }

        pub inline fn add(this: *const @This(), other: @This()) @This() {
            return .{ .x = this.x + other.x, .y = this.y + other.y };
        }

        pub inline fn sub(this: *const @This(), other: @This()) @This() {
            return .{ .x = this.x - other.x, .y = this.y - other.y };
        }
    };
}

pub fn Rect(comptime T: type) type {
    return packed struct {
        left: T,
        right: T,
        bottom: T,
        top: T,

        pub const Type = T;

        pub fn init(left: T, right: T, bottom: T, top: T) @This() {
            assert(right > left);
            assert(top > bottom);
            return @This(){ .left = left, .right = right, .bottom = bottom, .top = top };
        }

        pub inline fn width(this: *const @This()) T {
            assert(this.right > this.left);
            return this.right - this.left;
        }

        pub inline fn height(this: *const @This()) T {
            assert(this.top > this.bottom);
            return this.top - this.bottom;
        }

        pub fn moved_bl_to(this: *const @This(), new_bl: Vector2(T)) @This() {
            return .{
                .left = new_bl.x,
                .bottom = new_bl.y,
                .right = new_bl.x + this.width(),
                .top = new_bl.y + this.height(),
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

        pub fn pos_tl(this: *const @This()) Vector2(T) {
            return .{ .x = this.left, .y = this.top };
        }

        pub fn pos_br(this: *const @This()) Vector2(T) {
            return .{ .x = this.right, .y = this.bottom };
        }

        pub fn pos_tr(this: *const @This()) Vector2(T) {
            return .{ .x = this.right, .y = this.top };
        }

        pub fn intersects_point(this: *const @This(), p: Vector2(T)) bool {
            return p.x >= this.left and p.x <= this.right and p.y >= this.bottom and p.y <= this.top;
        }

        pub fn valid(this: *const @This()) bool {
            return this.left < this.right and this.bottom < this.top;
        }
    };
}
