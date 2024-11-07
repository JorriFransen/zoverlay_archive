const std = @import("std");
const assert = std.debug.assert;

pub fn Vector2(comptime T: type) type {
    return struct {
        x: T = 0,
        y: T = 0,

        fn init(x: T, y: T) @This() {
            return @This(){ .x = x, .y = y };
        }
    };
}

pub fn Rect(comptime T: type) type {
    return struct {
        left: T,
        right: T,
        top: T,
        bottom: T,

        fn init(left: T, right: T, top: T, bottom: T) @This() {
            return @This(){ .left = left, .right = right, .top = top, .bottom = bottom };
        }
    };
}
