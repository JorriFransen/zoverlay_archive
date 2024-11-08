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
pub var current_cursor: win.HCURSOR = undefined;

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
var window_rect: Rect = undefined;

var default_cursor: win.HCURSOR = undefined;
var move_cursor: win.HCURSOR = undefined;
var resize_cursor_ns: win.HCURSOR = undefined;
var resize_cursor_we: win.HCURSOR = undefined;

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

    fn border_rect(this: *const Widget) Rect {
        const r = this.rect;

        return .{
            .left = r.left - edit_border_width,
            .right = r.right + edit_border_width,
            .bottom = r.bottom - edit_border_width,
            .top = r.top + edit_border_width,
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
    window_rect = .{ .left = 0, .right = window_size.x, .bottom = 0, .top = window_size.y };

    irsdk.init(&var_watches[0..]);

    default_cursor = load_cursor(win.IDC_ARROW);
    move_cursor = load_cursor(win.IDC_SIZEALL);
    resize_cursor_ns = load_cursor(win.IDC_SIZENS);
    resize_cursor_we = load_cursor(win.IDC_SIZEWE);

    current_cursor = default_cursor;
}

inline fn load_cursor(cursor: win.ResourceNamePtrW) win.HCURSOR {
    if (win.LoadImageW(null, cursor, win.IMAGE_CURSOR, 0, 0, win.LR_DEFAULTSIZE | win.LR_SHARED)) |handle| {
        return @ptrCast(handle);
    } else {
        @panic("Failed to load windows cursor!");
    }
}

pub fn update(dt: f64, input: *const Input_State) void {
    _ = dt;

    if (!edit_mode) {
        irsdk.update();
    } else {
        if (move_rect) |mrect| {
            if (input.lbutton_released) {
                move_rect = null;
            }

            const mp = input.mouse_pos;

            var moved_rect = mrect.moved_bl_to(mp.sub(move_offset));

            // Clamp client rect to window rect
            if (moved_rect.left < window_rect.left) {
                const d = window_rect.left - moved_rect.left;
                moved_rect = moved_rect.move(.{ .x = d });
                move_offset.x -= d;
            }
            if (moved_rect.right > window_rect.right) {
                const d = window_rect.right - moved_rect.right;
                moved_rect = moved_rect.move(.{ .x = d });
                move_offset.x -= d;
            }
            if (moved_rect.bottom < window_rect.bottom) {
                const d = window_rect.bottom - moved_rect.bottom;
                moved_rect = moved_rect.move(.{ .y = d });
                move_offset.y -= d;
            }
            if (moved_rect.top > window_rect.top) {
                const d = window_rect.top - moved_rect.top;
                moved_rect = moved_rect.move(.{ .y = d });
                move_offset.y -= d;
            }
            mrect.* = moved_rect;
        } else {
            const old_cursor = current_cursor;
            current_cursor = default_cursor;

            if (update_intersections(input)) |is| {
                if (input.lbutton_pressed) {
                    switch (is.type) {
                        .Client => {
                            move_rect = &is.widget.rect;
                            move_offset = input.mouse_pos.sub(is.widget.rect.pos_bl());
                        },

                        .Border_Left => {},
                        .Border_Right => {},
                        .Border_Bottom => {},
                        .Border_Top => {},
                    }
                }
                switch (is.type) {
                    .Client => current_cursor = move_cursor,
                    .Border_Left => current_cursor = resize_cursor_we,
                    .Border_Right => current_cursor = resize_cursor_we,
                    .Border_Bottom => current_cursor = resize_cursor_ns,
                    .Border_Top => current_cursor = resize_cursor_ns,
                }
            }

            if (current_cursor != old_cursor) {
                _ = win.PostMessageW(hwnd, win.WM_SETCURSOR, 0, 0);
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
        Border_Left,
        Border_Right,
        Border_Bottom,
        Border_Top,
    };

    type: Type,
    widget: *Widget,
};

fn update_intersections(input: *const Input_State) ?Intersect_Result {
    var result: ?Intersect_Result = null;

    if (edit_mode) {
        const mp = input.mouse_pos;

        for (&widgets) |*widget| {
            if (widget.rect.intersects_point(mp)) {
                result = .{ .type = .Client, .widget = widget };
                break;
            }

            if (widget.border_rect().intersects_point(mp)) {
                result = .{
                    .widget = widget,
                    .type = if (mp.x <= widget.rect.left)
                        .Border_Left
                    else if (mp.x >= widget.rect.right)
                        .Border_Right
                    else if (mp.y <= widget.rect.bottom)
                        .Border_Bottom
                    else
                        .Border_Top,
                };
                break;
            }
        }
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
        _ = win.SetCapture(hwnd);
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
            renderer.im_rect(widget.border_rect(), .{ .red = 0.5, .green = 0.5, .blue = 0.5, .alpha = 0.9 });

            renderer.im_rect(widget.rect, .{ .red = 0.3, .green = 0.3, .blue = 0.3, .alpha = 0.9 });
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
