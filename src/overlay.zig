const std = @import("std");
const assert = std.debug.assert;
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
pub var cursor: win.HCURSOR = undefined;

const box_color = Color.BLACK.set_alpha(0.8);
const edit_border_width = 2;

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

const Widget = struct {
    const Update_FN = *const fn (widget: *const Widget, dt: f64, input: *const Input_State) void;
    const Draw_FN = *const fn (widget: *const Widget) void;

    rect: Rect,

    update: Update_FN,
    draw: Draw_FN,

    fn edit_client_rect(this: *const Widget) Rect {
        const r = this.rect;
        assert(r.right - r.left > edit_border_width * 2);
        assert(r.top - r.bottom > edit_border_width * 2);

        return .{
            .left = r.left + edit_border_width,
            .right = r.right - edit_border_width,
            .bottom = r.bottom + edit_border_width,
            .top = r.top - edit_border_width,
        };
    }
};

var widgets = [_]Widget{
    .{
        .rect = .{ .left = 50, .bottom = 50, .right = 400, .top = 400 },
        .update = update_graph,
        .draw = draw_graph,
    },
    .{
        .rect = .{ .left = 510, .bottom = 510, .right = 800, .top = 800 },
        .update = update_graph,
        .draw = draw_graph,
    },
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

pub fn update(dt: f64, input: *const Input_State) void {
    _ = dt;

    const intersection = update_intersections(input);

    if (!edit_mode) {
        irsdk.update();
    } else {
        if (intersection) |is| {
            if (input.lbutton_pressed) {
                move_rect = if (is.type == .Client) is.rect else null;
                move_offset = input.mouse_pos.sub(is.rect.pos_bl());
            }
        }

        if (move_rect) |mrect| {
            if (input.lbutton_released) {
                move_rect = null;
            } else {
                mrect.move_bl(input.mouse_pos.sub(move_offset));
            }
        }
    }
}

fn update_graph(_: *const Widget, _: f64, _: *const Input_State) void {
    if (!edit_mode) throttle_sample_buffer.put(.{ .value = throttle_percentage.* });
}

const Intersect_Result = struct {
    const Type = enum {
        Client,
        Border,
    };

    type: Type,
    rect: *Rect,
};

fn update_intersections(input: *const Input_State) ?Intersect_Result {
    var result: ?Intersect_Result = null;

    const old_cursor = cursor;
    cursor = default_cursor;

    if (edit_mode) {
        for (&widgets) |*widget| {
            if (widget.edit_client_rect().intersects_point(input.mouse_pos)) {
                cursor = move_cursor;
                result = .{ .type = .Client, .rect = &widget.rect };
                break;
            }

            if (widget.rect.intersects_point(input.mouse_pos)) {
                cursor = resize_cursor;
                result = .{ .type = .Border, .rect = &widget.rect };
                break;
            }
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
    if (edit_mode) {
        for (&widgets) |widget| {
            // border rect
            renderer.im_rect(widget.rect, .{ .red = 0.5, .green = 0.5, .blue = 0.5, .alpha = 0.9 });

            renderer.im_rect(widget.edit_client_rect(), .{ .red = 0.3, .green = 0.3, .blue = 0.3, .alpha = 0.9 });
        }
    } else {
        for (&widgets) |*widget| {
            widget.draw(widget);
        }
    }
}

fn draw_graph(widget: *const Widget) void {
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

    renderer.im_rect(widget.rect, box_color);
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
