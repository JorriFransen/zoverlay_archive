const std = @import("std");

// const frame_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
// pub const frame_allocator = frame_arena.allocator();

var resource_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
pub const resource_allocator = resource_arena.allocator();

var gpa_allocator = std.heap.GeneralPurposeAllocator(.{}){};
pub const gpa = gpa_allocator.allocator();

pub fn detectLeaks() bool {
    return gpa_allocator.detectLeaks();
}
