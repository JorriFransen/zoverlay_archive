const std = @import("std");
const zeroinit = std.mem.zeroes;

pub const irsdk = @import("irsdk.zig");

const m = @import("math.zig");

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

const Input_Sample_Buffer = Sample_Buffer(f32, 120);
var throttle_sample_buffer = Input_Sample_Buffer.init();

var elapsed_time: f64 = 0;

pub fn init() void {
    irsdk.init(&var_watches[0..]);
}

pub fn update(dt: f64) void {
    elapsed_time += dt;
    // irsdk.update();

    throttle_sample_buffer.put(.{ .value = (@sin(@as(f32, @floatCast(elapsed_time * 10))) + 1) / 2 });
}

pub fn draw(window_size: m.Vector2(i32)) void {
    const wwidth = @as(gl.GLfloat, @floatFromInt(window_size.x));
    const wheight = @as(gl.GLfloat, @floatFromInt(window_size.y));

    gl.loadIdentity();

    // gl.enable(gl.LINE_SMOOTH);
    gl.lineWidth(2);

    var x_cur: f32 = 0;
    const x_step = wwidth / @as(f32, @floatFromInt(Input_Sample_Buffer.capacity));

    gl.begin(gl.LINE_STRIP);
    {
        gl.color3f(0, 1, 0);
        // gl.color3f(1, 0, 0);

        var idx = throttle_sample_buffer.head;

        for (0..Input_Sample_Buffer.capacity) |_| {
            if (idx >= Input_Sample_Buffer.capacity) idx = 0;
            gl.vertex2f(x_cur, throttle_sample_buffer.samples[idx].value * wheight);
            x_cur += x_step;
            idx += 1;
        }
    }
    gl.end();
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
