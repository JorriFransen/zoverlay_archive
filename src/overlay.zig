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

pub const box_color = Color.BLACK.set_alpha(0.8);

pub var edit_mode = false;
pub var cursor: win.HCURSOR = undefined;
pub var graph_rect = Rect{ .left = 50, .right = 400, .bottom = 50, .top = 400 };

var move_rect: ?*Rect = null;
var move_offset: Vector2i = undefined;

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

var hwnd: win.HWND = undefined;
var window_size: Vector2i = undefined;

var default_cursor: win.HCURSOR = undefined;
var move_cursor: win.HCURSOR = undefined;
var resize_cursor: win.HCURSOR = undefined;

pub const Input_State = struct {
    mouse_pos: Vector2i = .{},

    lbutton_down: bool = true,
    lbutton_pressed: bool = false,
    lbutton_released: bool = false,

    /// Should be called after the overlay had a chance to handle presses/releases
    pub fn reset(this: *Input_State) void {
        this.lbutton_pressed = false;
        this.lbutton_released = false;
    }
};

pub fn init(hWnd: win.HWND, w_size: Vector2i) void {
    hwnd = hWnd;
    window_size = w_size;

    irsdk.init(&var_watches[0..]);

    default_cursor = @ptrCast(win.LoadImageW(null, win.IDC_ARROW, win.IMAGE_CURSOR, 0, 0, win.LR_DEFAULTSIZE | win.LR_SHARED));
    move_cursor = @ptrCast(win.LoadImageW(null, win.IDC_SIZEALL, win.IMAGE_CURSOR, 0, 0, win.LR_DEFAULTSIZE | win.LR_SHARED));
    resize_cursor = @ptrCast(win.LoadImageW(null, win.IDC_SIZEWE, win.IMAGE_CURSOR, 0, 0, win.LR_DEFAULTSIZE | win.LR_SHARED));

    cursor = default_cursor;
}

pub fn update(dt: f64, input: *Input_State) void {
    _ = dt;

    const hover_rect = update_intersections(input);

    if (!edit_mode) {
        irsdk.update();
        throttle_sample_buffer.put(.{ .value = throttle_percentage.* });
    } else {
        if (hover_rect) |hrect| {
            if (input.lbutton_pressed) {
                move_rect = hrect;
                move_offset = input.mouse_pos.sub(hrect.pos_bl());
            }
        }

        if (input.lbutton_released) {
            move_rect = null;
        }

        if (move_rect) |mrect| {
            mrect.move_bl(input.mouse_pos.sub(move_offset));
        }
    }
}

pub fn update_intersections(input: *const Input_State) ?*Rect {
    var result: ?*Rect = null;

    const old_cursor = cursor;
    cursor = default_cursor;

    if (edit_mode) {
        if (graph_rect.intersects_point(input.mouse_pos)) {
            cursor = move_cursor;
            result = &graph_rect;
        }
    }

    if (cursor != old_cursor) {
        _ = win.PostMessageW(hwnd, win.WM_SETCURSOR, 0, 0);
    }

    return result;
}

pub fn toggle_edit_mode() void {
    edit_mode = !edit_mode;

    var ex_style: win.WINDOW_EX_STYLE = @bitCast(@as(i32, @intCast(win.GetWindowLongPtrW(hwnd, win.GWL_EXSTYLE))));

    if (edit_mode) {
        ex_style.TRANSPARENT = 0;
        _ = win.ShowWindow(hwnd, .{ .SHOWNORMAL = 1 });
        _ = win.SetLayeredWindowAttributes(hwnd, 0x00000000, 0, win.LWA_COLORKEY);
    } else {
        ex_style.TRANSPARENT = 1;
        _ = win.ShowWindow(hwnd, .{ .SHOWNOACTIVATE = 1 });
        _ = win.SetLayeredWindowAttributes(hwnd, 0, 0, 0);

        // Handle transparency when EX_TRANSPARENT is set
        const margins = win.MARGINS.init(-1);
        _ = win.DwmExtendFrameIntoClientArea(hwnd, &margins);
    }

    _ = win.SetWindowLongPtrW(hwnd, win.GWL_EXSTYLE, @intCast(@as(i32, @bitCast(ex_style))));
}

pub fn draw() void {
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
