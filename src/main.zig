const std = @import("std");
const math = std.math;
const rl = @cImport(@cInclude("raylib.h"));
const irsdk = @import("irsdk.zig");

const Vector2 = struct {
    x: f32,
    y: f32,
};

const window_size = Vector2{ .x = 960, .y = 540 };
const bar_width = 50;
var bar_offset: i32 = 0;

var frame_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
const frame_allocator = frame_arena.allocator();

var var_watches = [_]irsdk.Watched_Var{
    .{ .name = "Clutch", .type = .Float },
    .{ .name = "Brake", .type = .Float },
    .{ .name = "Throttle", .type = .Float },
};

const clutch_percentage: *f32 = &var_watches[0].value;
const brake_percentage: *f32 = &var_watches[1].value;
const throttle_percentage: *f32 = &var_watches[2].value;

pub fn main() !void {
    rl.SetTraceLogLevel(rl.LOG_WARNING);
    rl.SetConfigFlags(rl.FLAG_WINDOW_TOPMOST);

    rl.InitWindow(window_size.x, window_size.y, "Test");
    rl.SetTargetFPS(60);
    defer rl.CloseWindow();

    irsdk.init(&var_watches[0..]);

    while (!rl.WindowShouldClose()) {
        irsdk.update();

        try draw();

        _ = frame_arena.reset(.retain_capacity);
    }
}

pub fn draw() !void {
    rl.BeginDrawing();
    rl.ClearBackground(rl.BLACK);

    bar_offset = 0;
    draw_pedal_bar(clutch_percentage.*, rl.BLUE);
    draw_pedal_bar(brake_percentage.*, rl.RED);
    draw_pedal_bar(throttle_percentage.*, rl.GREEN);

    bar_offset += bar_width;
    const text_size = 50;
    var text_y_pos: i32 = 0;

    var constr: []const u8 = "Status: Disconnected";
    var constr_col = rl.RED;
    if (irsdk.has_connection()) {
        constr = "IRSDK: Connected";
        constr_col = rl.GREEN;
    }
    rl.DrawText(constr.ptr, bar_offset, text_y_pos, text_size, constr_col);
    text_y_pos += text_size * 2;

    const clutchstr = try std.fmt.allocPrintZ(frame_allocator, "clutch: {d}%", .{@round(clutch_percentage.* * 100)});
    rl.DrawText(clutchstr.ptr, bar_offset, text_y_pos, text_size, rl.BLUE);
    text_y_pos += text_size;

    const brakestr = try std.fmt.allocPrintZ(frame_allocator, "brake: {d}%", .{@round(brake_percentage.* * 100)});
    rl.DrawText(brakestr.ptr, bar_offset, text_y_pos, text_size, rl.RED);
    text_y_pos += text_size;

    const throttlestr = try std.fmt.allocPrintZ(frame_allocator, "throttle: {d}%", .{@round(throttle_percentage.* * 100)});
    rl.DrawText(throttlestr.ptr, bar_offset, text_y_pos, text_size, rl.GREEN);
    text_y_pos += text_size;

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
