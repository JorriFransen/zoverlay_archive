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
