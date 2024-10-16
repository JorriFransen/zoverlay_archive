const std = @import("std");
const math = std.math;
const win = std.os.windows;

const c = @cImport(@cInclude("windows.h"));
const rl = @cImport(@cInclude("raylib.h"));

const dprint = std.debug.print;

const memMapFileName = "Local\\IRSDKMemMapFileName";

const IRSDKError = error{
    CantOpenMemMapFile,
};

const Vector2 = struct {
    x: f32,
    y: f32,
};

const window_size = Vector2{ .x = 960, .y = 540 };
const bar_width = 50;
var bar_offset: i32 = 0;

var brake_percentage: f32 = 1.0;
var throttle_percentage: f32 = 0.75;

var frame_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
const frame_allocator = frame_arena.allocator();

pub fn main() !void {
    // const memMapFileHandle = c.OpenFileMapping(c.FILE_MAP_READ, win.TRUE, memMapFileName);
    //
    // if (memMapFileHandle == null) {
    //     // return IRSDKError.CantOpenMemMapFile;
    //     dprint("Failed to open IR memory mapped file.\n", .{});
    // } else {
    //     dprint("Found IR memory mapped file!\n", .{});
    // }

    rl.InitWindow(window_size.x, window_size.y, "Test");
    rl.SetTargetFPS(60);
    defer rl.CloseWindow();

    while (!rl.WindowShouldClose()) {
        input();
        try draw();

        _ = frame_arena.reset(.retain_capacity);
    }
}

pub fn input() void {
    const shift = rl.IsKeyDown(rl.KEY_LEFT_SHIFT) or rl.IsKeyDown(rl.KEY_RIGHT_SHIFT);

    const pedal_percent_target = if (shift) &throttle_percentage else &brake_percentage;

    if (key_press_or_repeat(rl.KEY_LEFT_BRACKET)) {
        pedal_percent_target.* -= 0.05;
    }
    if (key_press_or_repeat(rl.KEY_RIGHT_BRACKET)) {
        pedal_percent_target.* += 0.05;
    }

    pedal_percent_target.* = math.clamp(pedal_percent_target.*, 0, 1);
}

pub fn draw() !void {
    rl.BeginDrawing();
    rl.ClearBackground(rl.BLACK);

    bar_offset = 0;
    draw_pedal_bar(brake_percentage, rl.RED);
    draw_pedal_bar(throttle_percentage, rl.GREEN);

    // rl.DrawRectangle(0, window_size.y / 2, window_size.x, 1, rl.YELLOW);

    bar_offset += bar_width;
    const text_size = 75;
    var text_y_pos: c_int = (window_size.y / 2) - text_size;

    const brakestr = try std.fmt.allocPrintZ(frame_allocator, "Brake: {d}%", .{@round(brake_percentage * 100)});
    rl.DrawText(brakestr.ptr, bar_offset, text_y_pos, text_size, rl.WHITE);

    text_y_pos += text_size;
    const throttlestr = try std.fmt.allocPrintZ(frame_allocator, "Throttle: {d}%", .{@round(throttle_percentage * 100)});
    rl.DrawText(throttlestr.ptr, bar_offset, text_y_pos, text_size, rl.WHITE);

    rl.EndDrawing();
}

pub fn draw_pedal_bar(percentage: f32, color: rl.Color) void {
    const height_in_window_space: c_int = @intFromFloat(percentage * window_size.y);
    const inverted_y = @as(c_int, window_size.y) - height_in_window_space;

    rl.DrawRectangle(bar_offset, inverted_y, bar_width, height_in_window_space, color);

    bar_offset += bar_width;
}

fn key_press_or_repeat(key: c_int) bool {
    if (rl.IsKeyPressed(key)) return true;
    return rl.IsKeyPressedRepeat(key);
}
