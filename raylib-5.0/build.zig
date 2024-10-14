const std = @import("std");
pub const raylib = @import("src/build.zig");

// This has been tested to work with zig 0.11.0
pub fn build(b: *std.Build) void {
    raylib.build(b);
}
