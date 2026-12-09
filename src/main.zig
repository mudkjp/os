const std = @import("std");
const limine = @import("limine.zig");
const keyboard = @import("keyboard.zig");

// IBM VGA 8x16 font
const font = @embedFile("font.bin");
const font_width = 8;
const font_height = 16;

const Color = u24;

fn isPrintable(character: u8) bool {
    return !(character < 32 or character > 127);
}

const Text = struct {
    column: usize,
    row: usize,
    text: []const u8,
    color: Color = 0xFFFFFF,
    background_color: Color = 0x000000,
    scale: usize = 2,
};

fn drawCharacter(framebuffer: *limine.Framebuffer, column: usize, row: usize, scale: usize, foreground_color: Color, background_color: Color, character: u8) void {
    if (!isPrintable(character)) {
        return;
    }

    for (0..font_height) |y| {
        const bits = font[@as(usize, character) * font_height + y];

        for (0..font_width) |x| {
            const on = ((bits >> @intCast(7 - x)) & 1) != 0;
            const starting_x = column * (font_width + 1) * scale;
            const starting_y = row * font_height * scale;

            for (0..scale) |dy| {
                for (0..scale) |dx| {
                    framebuffer.setPixel(starting_x + x * scale + dx, starting_y + y * scale + dy, if (on) foreground_color else background_color);
                }
            }
        }
    }
}

fn drawText(framebuffer: *limine.Framebuffer, text: Text) void {
    for (text.text, 0..) |character, index| {
        drawCharacter(framebuffer, text.column + index, text.row, text.scale, text.color, text.background_color, character);
    }
}

export fn _start() callconv(.c) noreturn {
    const framebuffer = limine.getFramebuffer() orelse halt();
    drawText(framebuffer, Text{ .column = 0, .row = 0, .text = "mudkipOS v0.1.0", .color = 0xFFFF00 });
    drawText(framebuffer, Text{ .column = 0, .row = 1, .text = "> ", .color = 0xAAAAAA });

    var buffer: [256]u8 = undefined;
    var text = std.ArrayList(u8).initBuffer(&buffer);

    var left_shift = false;
    var right_shift = false;
    var caps_lock = false;

    while (true) {
        const status = keyboard.readByte(0x64);

        // nothing happening
        if ((status & 0x01) == 0) {
            asm volatile ("pause");
            continue;
        }

        const scancode = keyboard.readByte(0x60);

        // mouse event
        if ((status & 0x20) != 0) {
            continue;
        }

        switch (scancode) {
            0x2A => {
                left_shift = true;
                continue;
            },

            0xAA => {
                left_shift = false;
                continue;
            },

            0x36 => {
                right_shift = true;
                continue;
            },

            0xB6 => {
                right_shift = false;
                continue;
            },

            0x3A => {
                caps_lock = !caps_lock;
                continue;
            },

            else => {},
        }

        const key = keyboard.convertScancodeToCharacter(scancode, (left_shift or right_shift) != caps_lock) orelse continue;

        if (key == 0x08) {
            _ = text.pop();
            drawText(framebuffer, Text{ .column = 2 + text.items.len, .row = 1, .text = " " });
        } else {
            text.appendBounded(key) catch {};
            drawText(framebuffer, Text{ .column = 2 + text.items.len - 1, .row = 1, .text = &[1]u8{key} });
        }
    }
}

fn halt() noreturn {
    while (true) asm volatile ("cli; hlt");
}

fn onPanic(_: []const u8, _: ?usize) noreturn {
    halt();
}

pub const panic = std.debug.FullPanic(onPanic);
