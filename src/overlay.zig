const std = @import("std");
const assert = std.debug.assert;
const dlog = std.log.debug;
const elog = std.log.err;
const ilog = std.log.info;
const W = std.unicode.utf8ToUtf16LeStringLiteral;
const zeroinit = std.mem.zeroes;

const builtin = @import("builtin");

pub const irsdk = @import("irsdk.zig");

pub const renderer = @import("renderer/renderer.zig");
pub const Color = renderer.Color;
pub const Vector2i = renderer.Vector2i;
pub const Recti = renderer.Recti;

const win = @import("windows/windows.zig");

const gll = @import("glloader.zig");
const gl = gll.gl;

const serializer = @import("serialize.zig");

const util = @import("util.zig");

pub var edit_mode = false;
pub var current_cursor: win.HCURSOR = undefined;

const box_color = Color.BLACK.set_alpha(0.8);
const edit_border_width = 4;

var edit_type = Edit_Type.None;
var active_widget: ?*Widget = null;
var move_offset: Vector2i = undefined;
var resize_side: Intersect_Result.Type = .Invalid;

var var_watches = [_]irsdk.Watched_Var{
    .{ .name = "Clutch", .type = .Float },
    .{ .name = "Brake", .type = .Float },
    .{ .name = "Throttle", .type = .Float },
};

const clutch_percentage: *f32 = &var_watches[0].value;
const brake_percentage: *f32 = &var_watches[1].value;
const throttle_percentage: *f32 = &var_watches[2].value;

const SAMPLE_COUNT = 64 * 6;
const Input_Sample_Buffer = Sample_Buffer(f32, SAMPLE_COUNT);

var graph_points: [SAMPLE_COUNT]Vector2i = undefined;
var sample_buffer = Input_Sample_Buffer.init();

var hwnd: win.HWND = undefined;
var window_size: Vector2i = undefined;
var window_rect: Recti = undefined;

var default_cursor: win.HCURSOR = undefined;
var move_cursor: win.HCURSOR = undefined;
var resize_cursor_ns: win.HCURSOR = undefined;
var resize_cursor_we: win.HCURSOR = undefined;

pub const Input_State = struct {
    mouse_pos: Vector2i = .{},

    lbutton_down: bool = true,
    lbutton_pressed: bool = false,
    lbutton_released: bool = false,

    debug_pause_graph: bool = false,

    /// Should be called after the overlay had a chance to handle presses/releases
    pub fn reset(this: *Input_State) void {
        this.lbutton_pressed = false;
        this.lbutton_released = false;
    }
};

var last_input_state: Input_State = undefined;

const Edit_Type = enum {
    None,
    Move,
    Resize,
};

const Widget = struct {
    const Update_FN = *const fn (widget: *const Widget, dt: f64, input: *const Input_State) void;
    const Draw_FN = *const fn (widget: *const Widget) void;

    const MAX_NAME_LEN = 64;

    name: []const u8,
    rect: Recti,

    update_fn: ?Update_FN,
    draw_fn: ?Draw_FN,

    fn update(widget: *const Widget, dt: f64, input: *const Input_State) void {
        if (widget.update_fn) |wupd| wupd(widget, dt, input);
    }
    fn draw(widget: *const Widget) void {
        if (widget.draw_fn) |wdraw| wdraw(widget);
    }

    fn min_size(_: *const Widget) Vector2i {
        return .{ .x = 50, .y = 50 };
    }

    fn border_rect(this: *const Widget) Recti {
        const r = this.rect;

        return .{
            .left = r.left - edit_border_width,
            .right = r.right + edit_border_width,
            .bottom = r.bottom - edit_border_width,
            .top = r.top + edit_border_width,
        };
    }

    fn deserialize(this: *Widget) void {
        const name = util.stack_wide_string(MAX_NAME_LEN, this.name);
        this.rect = serializer.read_rect(name, W("rect"), &this.rect);
    }

    fn serialize(this: *const Widget) void {
        const name = util.stack_wide_string(MAX_NAME_LEN, this.name);
        serializer.write_rect(name, W("rect"), &this.rect);
    }
};

var widgets = [_]Widget{
    .{
        .name = "graph1",
        .rect = .{ .left = 50, .bottom = 50, .right = 400, .top = 400 },
        .update_fn = update_graph,
        .draw_fn = draw_graph,
    },
    .{
        .name = "graph2",
        .rect = .{ .left = 510, .bottom = 510, .right = 800, .top = 800 },
        .update_fn = null,
        .draw_fn = draw_widget_2,
    },
};

var test_texture: renderer.Texture = undefined;
var default_mono_font: renderer.Font = undefined;
var default_font: renderer.Font = undefined;
var ttf_font: renderer.Font = undefined;

pub const Overlay_Init_Error = serializer.Serializer_Init_Error || renderer.Resource_Load_Error;

pub fn init(hWnd: win.HWND, w_size: Vector2i) Overlay_Init_Error!void {
    hwnd = hWnd;
    window_size = w_size;
    window_rect = .{ .left = 0, .right = window_size.x, .bottom = 0, .top = window_size.y };

    try serializer.init();

    for (&widgets) |*widget| widget.deserialize();

    irsdk.init(&var_watches[0..]);

    default_cursor = load_cursor(win.IDC_ARROW);
    move_cursor = load_cursor(win.IDC_SIZEALL);
    resize_cursor_ns = load_cursor(win.IDC_SIZENS);
    resize_cursor_we = load_cursor(win.IDC_SIZEWE);

    current_cursor = default_cursor;

    test_texture = try renderer.Texture.load_path("res\\test.png");
    default_mono_font = try renderer.Font.load_mono_bitmap_path("res\\profont-mono-72_0.png", 72, 36, 18, '!', '~' - '!');
    default_font = try renderer.Font.load_bitmap_path("res\\arial-72.fnt");
    ttf_font = try renderer.Font.load_truetype_path("res\\ProFontWindows.ttf", 72);
}

pub fn deinit() void {
    for (widgets) |widget| widget.serialize();
}

inline fn load_cursor(cursor: win.ResourceNamePtrW) win.HCURSOR {
    if (win.LoadImageW(null, cursor, win.IMAGE_CURSOR, 0, 0, win.LR_DEFAULTSIZE | win.LR_SHARED)) |handle| {
        return @ptrCast(handle);
    } else {
        @panic("Failed to load windows cursor!");
    }
}

var last_dt: f64 = undefined;
var acc: f64 = 0;

pub fn update(dt: f64, input: *const Input_State) void {
    last_input_state = input.*;
    const mp = input.mouse_pos;

    if (!edit_mode) {
        irsdk.update();

        last_dt = dt;
        acc += last_dt;

        for (widgets) |widget| widget.update(dt, input);
    } else {
        var widget: *Widget = undefined;
        if (active_widget) |w| widget = w;

        switch (edit_type) {
            .Move => {
                const mrect = &widget.rect;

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
            },

            .Resize => {
                const rrect = &widget.rect;
                var sized_rect = rrect.*;

                const min_size = widget.min_size();

                switch (resize_side) {
                    .Border_Left => sized_rect.left = @min(mp.x, sized_rect.right - min_size.x),
                    .Border_Right => sized_rect.right = @max(mp.x, sized_rect.left + min_size.x),
                    .Border_Bottom => sized_rect.bottom = @min(mp.y, sized_rect.top - min_size.y),
                    .Border_Top => sized_rect.top = @max(mp.y, sized_rect.bottom + min_size.y),
                    else => {},
                }

                rrect.* = sized_rect;
            },

            .None => {
                const old_cursor = current_cursor;
                current_cursor = default_cursor;

                if (update_intersections(input)) |is| {
                    if (input.lbutton_pressed) {
                        active_widget = is.widget;

                        switch (is.type) {
                            .Client => {
                                move_offset = input.mouse_pos.sub(is.widget.rect.pos_bl());
                                edit_type = .Move;
                            },

                            .Border_Left, .Border_Right, .Border_Bottom, .Border_Top => {
                                resize_side = is.type;
                                edit_type = .Resize;
                            },
                            else => @panic("update_intersections() returned invalid type"),
                        }
                    }
                    switch (is.type) {
                        .Client => current_cursor = move_cursor,
                        .Border_Left => current_cursor = resize_cursor_we,
                        .Border_Right => current_cursor = resize_cursor_we,
                        .Border_Bottom => current_cursor = resize_cursor_ns,
                        .Border_Top => current_cursor = resize_cursor_ns,
                        .Invalid => {},
                    }
                }

                if (current_cursor != old_cursor) {
                    _ = win.PostMessageW(hwnd, win.WM_SETCURSOR, 0, 0);
                }
            },
        }

        if (input.lbutton_released) {
            edit_type = .None;
        }
    }
}

const Intersect_Result = struct {
    const Type = enum {
        Invalid,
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
            renderer.im_rect(widget.border_rect(), .{ .r = 0.5, .g = 0.5, .b = 0.5, .a = 0.9 });

            renderer.im_rect(widget.rect, .{ .r = 0.3, .g = 0.3, .b = 0.3, .a = 0.9 });
        }
    } else if (irsdk.has_connection() or builtin.mode == .Debug) {
        for (&widgets) |*widget| {
            widget.draw();
        }
    }
}

const target_sample_rate = 1.0 / 60.0;
var sin_elapsed_time: f64 = 0;
var sample_delta: f64 = 0;

fn update_graph(_: *const Widget, dt: f64, input: *const Input_State) void {
    if (!edit_mode) {
        sample_delta += dt;

        while (sample_delta >= target_sample_rate) {
            sample_delta -= target_sample_rate;

            if (irsdk.has_connection()) {
                sample_buffer.put(.{
                    .throttle = throttle_percentage.*,
                    .brake = brake_percentage.*,
                    .clutch = 1 - clutch_percentage.*,
                });

                irsdk.update();
            } else if (comptime builtin.mode == .Debug) {
                if (input.debug_pause_graph) break;
                sin_elapsed_time += target_sample_rate;
                if (sin_elapsed_time >= std.math.tau) sin_elapsed_time -= std.math.tau;

                const ts = (@sin(sin_elapsed_time) + 1) * 0.5;
                const bs = (@sin(sin_elapsed_time + 1) + 1) * 0.5;
                const cs = (@sin(sin_elapsed_time - 1) + 1) * 0.5;

                sample_buffer.put(.{
                    .throttle = @as(f32, @floatCast(ts)),
                    .brake = @as(f32, @floatCast(bs * 0.75)),
                    .clutch = @as(f32, @floatCast(cs * 0.5)),
                });
            }
        }
    }
}

fn draw_graph(widget: *const Widget) void {
    const rect = widget.rect;
    const wwidth: gl.GLfloat = @floatFromInt(rect.width());
    const wheight: gl.GLfloat = @floatFromInt(rect.height());
    const bl = rect.pos_bl();

    renderer.im_rect(rect, box_color);

    const hq = @divTrunc(rect.height(), 4);
    const q1y = rect.bottom + hq;
    const q2y = rect.bottom + @divTrunc(rect.height(), 2);
    const q3y = rect.bottom + (hq * 3);

    renderer.im_lines(&.{
        .{ .x = rect.left, .y = q1y },
        .{ .x = rect.right, .y = q1y },
        .{ .x = rect.left, .y = q2y },
        .{ .x = rect.right, .y = q2y },
        .{ .x = rect.left, .y = q3y },
        .{ .x = rect.right, .y = q3y },
    }, .{ .width = 1, .color = .{ .r = 0.2, .g = 0.2, .b = 0.2 } });

    const x_step = wwidth / @as(f32, @floatFromInt(Input_Sample_Buffer.capacity - 1));

    const field_names = comptime std.meta.fieldNames(Input_Sample_Buffer.Sample_Type);
    const colors = [_]Color{ Color.GREEN, Color.RED, Color.BLUE };

    inline for (field_names, colors) |field_name, color| {
        var x_cur: f32 = 0;
        var sample_idx = sample_buffer.head;

        for (0..SAMPLE_COUNT) |pi| {
            if (sample_idx >= SAMPLE_COUNT) sample_idx = 0;

            graph_points[pi] = Vector2i.init(
                @intFromFloat(x_cur),
                @intFromFloat(@field(sample_buffer.samples[sample_idx], field_name) * wheight),
            ).add(bl);

            x_cur += x_step;
            sample_idx += 1;
        }

        renderer.im_lines_strip(renderer.int, &graph_points, .{ .color = color, .width = 2, .flags = .{ .smooth = true } });
    }
}

var dt_buf: [64]u8 = undefined;
var fps_buf: [64]u8 = undefined;

var dt_str: []const u8 = "";
var fps_str: []const u8 = "";

fn draw_widget_2(w: *const Widget) void {
    if (acc >= 0.05) {
        acc = 0;

        const fps = 1 / last_dt;

        dt_str = std.fmt.bufPrint(&dt_buf, "dt:  {d:.4}", .{last_dt}) catch unreachable;
        fps_str = std.fmt.bufPrint(&fps_buf, "fps: {d: >6.2}", .{fps}) catch unreachable;
    }

    renderer.im_rect(w.rect, box_color);

    var p = w.rect.pos_tl();
    // const line_height: renderer.int = @intFromFloat(default_font.size);
    const pad: renderer.int = @intFromFloat(default_font.size / 4);

    p = p.sub(.{ .y = @as(renderer.int, @intFromFloat(default_mono_font.size)) + @divTrunc(pad, 2) });
    p = p.add(.{ .x = pad });

    renderer.im_string(p, &default_mono_font, dt_str, .{});

    p = p.sub(.{ .y = @intFromFloat(default_font.size) });
    renderer.im_string(p, &default_font, dt_str, .{});

    p = p.sub(.{ .y = @intFromFloat(ttf_font.size) });
    renderer.im_string(p, &ttf_font, fps_str, .{});
    // renderer.im_string(p, &ttf_font, dt_str, .{});

    const trect = Recti{ .left = 500, .bottom = 500, .right = @intCast(500 + test_texture.width), .top = @intCast(500 + test_texture.height) };
    // renderer.im_rect(trect, Color.BLACK);
    renderer.im_texture(trect, &test_texture, .{});
}

pub fn Sample(comptime T: type) type {
    return struct {
        throttle: T = 0,
        brake: T = 0,
        clutch: T = 0,

        pub fn format(value: @This(), comptime _: []const u8, _: std.fmt.FormatOptions, writer: anytype) !void {
            return writer.print("{}", .{value.value});
        }
    };
}

pub fn Sample_Buffer(comptime T: type, comptime cap: usize) type {
    return struct {
        const Sample_Type = Sample(T);
        const capacity = cap;

        samples: [cap]Sample_Type = [_]Sample_Type{.{}} ** cap,
        head: usize = 0,

        pub fn init() @This() {
            return @This(){};
        }

        pub fn put(this: *@This(), sample: Sample_Type) void {
            if (this.head >= capacity) this.head = 0;

            this.samples[this.head] = sample;
            this.head += 1;
        }
    };
}
