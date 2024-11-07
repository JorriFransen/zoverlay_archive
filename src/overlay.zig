const std = @import("std");
const dlog = std.log.debug;
const zeroinit = std.mem.zeroes;

pub const irsdk = @import("irsdk.zig");

pub const renderer = @import("renderer.zig");
pub const Color = renderer.Color;
pub const Vector2i = renderer.Vector2i;
pub const Rect = renderer.Rect;

const win = @import("windows/windows.zig");

const gll = @import("glloader.zig");
const gl = gll.gl;

pub var edit_mode = false;
pub const box_color = Color.BLACK.set_alpha(0.8);
pub var graph_rect = Rect{ .left = 50, .right = 400, .bottom = 50, .top = 400 };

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

pub const Input_State = struct {
    mouse_pos: Vector2i = .{},
};

pub fn init() void {
    irsdk.init(&var_watches[0..]);
}

pub fn update(dt: f64, input: *const Input_State) void {
    elapsed_time += dt;
    irsdk.update();

    throttle_sample_buffer.put(.{ .value = throttle_percentage.* });

    if (edit_mode) {
        if (graph_rect.intersects_point(input.mouse_pos)) {
            dlog("Mouse over rect!", .{});
        }
    }
}

pub fn toggle_edit_mode(hwnd: win.HWND) void {
    edit_mode = !edit_mode;

    var ex_style: win.WINDOW_EX_STYLE = @bitCast(win.GetWindowLongW(hwnd, win.GWL_EXSTYLE));

    if (edit_mode) {
        ex_style.TRANSPARENT = 0;
        _ = win.ShowWindow(hwnd, .{ .SHOWNORMAL = 1 });
        _ = win.SetForegroundWindow(hwnd);
        _ = win.SetLayeredWindowAttributes(hwnd, 0x00000000, 0, win.LWA_COLORKEY);
    } else {
        ex_style.TRANSPARENT = 1;
        _ = win.ShowWindow(hwnd, .{ .SHOWNOACTIVATE = 1 });
        _ = win.SetLayeredWindowAttributes(hwnd, 0, 0, 0);

        // Handle transparency when EX_TRANSPARENT is set
        const margins = win.MARGINS.init(-1);
        _ = win.DwmExtendFrameIntoClientArea(hwnd, &margins);
    }

    _ = win.SetWindowLongW(hwnd, win.GWL_EXSTYLE, @bitCast(ex_style));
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

    const bc = if (edit_mode) Color.BLUE else box_color;
    renderer.im_rect(graph_rect, bc);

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
