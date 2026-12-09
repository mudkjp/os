const std = @import("std");
const limine = @import("limine.zig");

// IBM VGA 8x16 font
const font = @embedFile("font.bin");
const font_width = 8;
const font_height = 16;

const Color = u24;

fn isPrintable(character: u8) bool {
    return !(character < 32 or character > 127);
}

const Text = struct {
    x: usize,
    y: usize,
    text: []const u8,
    color: Color = 0xFFFFFF,
    background_color: Color = 0x000000,
    scale: usize = 2,
};

fn drawCharacter(framebuffer: *limine.Framebuffer, x: usize, y: usize, scale: usize, foreground_color: Color, background_color: Color, character: u8) void {
    if (!isPrintable(character)) {
        return;
    }

    for (0..font_height) |row| {
        const row_bits = font[@as(usize, character) * font_height + row];

        for (0..font_width) |column| {
            const on = ((row_bits >> @intCast(7 - column)) & 1) != 0;

            for (0..scale) |dy| {
                for (0..scale) |dx| {
                    framebuffer.setPixel(x + column * scale + dx, y + row * scale + dy, if (on) foreground_color else background_color);
                }
            }
        }
    }
}

fn drawText(framebuffer: *limine.Framebuffer, text: Text) void {
    for (text.text, 0..) |character, index| {
        drawCharacter(framebuffer, text.x + (index * (font_width + 1) * text.scale), text.y, text.scale, text.color, text.background_color, character);
    }
}

export fn _start() callconv(.c) noreturn {
    const framebuffer = limine.getFramebuffer() orelse halt();
    drawText(framebuffer, Text{ .x = 0, .y = 0, .text = "mudkipOS v0.1.0", .color = 0xFFFF00 });
    halt();
}

fn halt() noreturn {
    while (true) asm volatile ("cli; hlt");
}

fn onPanic(_: []const u8, _: ?usize) noreturn {
    halt();
}

pub const panic = std.debug.FullPanic(onPanic);
