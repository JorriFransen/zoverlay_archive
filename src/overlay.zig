const std = @import("std");
const zeroinit = std.mem.zeroes;

pub const irsdk = @import("irsdk.zig");

pub const renderer = @import("renderer.zig");
pub const Color = renderer.Color;
pub const Vector2i = renderer.Vector2i;
pub const Rect = renderer.Rect;

const gll = @import("glloader.zig");
const gl = gll.gl;

var var_watches = [_]irsdk.Watched_Var{
    .{ .name = "Clutch", .type = .Float },
    .{ .name = "Brake", .type = .Float },
    .{ .name = "Throttle", .type = .Float },
};

const clutch_percentage: *f32 = &var_watches[0].value;
const brake_percentage: *f32 = &var_watches[1].value;
const throttle_percentage: *f32 = &var_watches[2].value;

const SAMPLE_COUNT = 60 * 4;
const Input_Sample_Buffer = Sample_Buffer(f32, SAMPLE_COUNT);

var graph_points: [SAMPLE_COUNT]Vector2i = undefined;
var throttle_sample_buffer = Input_Sample_Buffer.init();

var elapsed_time: f64 = 0;

pub fn init() void {
    irsdk.init(&var_watches[0..]);
}

pub fn update(dt: f64) void {
    elapsed_time += dt;
    irsdk.update();

    throttle_sample_buffer.put(.{ .value = throttle_percentage.* });
}

pub fn draw(window_size: Vector2i) void {
    // if (!irsdk.has_connection()) return;

    const wwidth = @as(gl.GLfloat, @floatFromInt(window_size.x));
    const wheight = @as(gl.GLfloat, @floatFromInt(window_size.y));

    var x_cur: f32 = 0;
    const x_step = wwidth / @as(f32, @floatFromInt(Input_Sample_Buffer.capacity - 1));

    var sample_idx = throttle_sample_buffer.head;

    for (0..SAMPLE_COUNT) |i| {
        if (sample_idx >= SAMPLE_COUNT) sample_idx = 0;

        graph_points[i] = .{
            .x = @intFromFloat(x_cur),
            .y = @intFromFloat(throttle_sample_buffer.samples[sample_idx].value * wheight),
        };
        x_cur += x_step;
        sample_idx += 1;
    }

    renderer.im_rect(.{ .left = 50, .right = 400, .bottom = 50, .top = 400 }, Color.BLUE);

    renderer.im_lines(&graph_points, .{ .color = Color.GREEN, .width = 2 });
}

pub fn Sample_Buffer(comptime T: type, comptime cap: usize) type {
    return struct {
        const Sample = struct {
            value: T,
            pub fn format(value: @This(), comptime _: []const u8, _: std.fmt.FormatOptions, writer: anytype) !void {
                return writer.print("{}", .{value.value});
            }
        };

        const capacity = cap;

        samples: [cap]Sample = [_]Sample{.{ .value = 0 }} ** cap,
        head: usize = 0,

        pub fn init() @This() {
            return @This(){};
        }

        pub fn put(this: *@This(), sample: Sample) void {
            if (this.head >= capacity) this.head = 0;

            this.samples[this.head] = sample;
            this.head += 1;
        }
    };
}
