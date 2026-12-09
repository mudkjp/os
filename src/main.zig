const std = @import("std");
const limine = @import("limine.zig");
const font_data = @import("font.zig").font_data;

fn isPrintable(character: u8) bool {
    return !(character < 32 or character > 127);
}

fn drawCharacter(framebuffer: *limine.Framebuffer, x: usize, y: usize, character: u8) void {
    const glyph = font_data[character - 32];
    if (!isPrintable(character)) return;

    for (0..8) |row| {
        for (0..8) |column| {
            const isWhitePixel = ((glyph[row] >> @intCast(7 - column)) & 1) != 0;
            framebuffer.setPixel(x + column, y + row, if (isWhitePixel) 0xFFFFFF else 0x000000);
        }
    }
}

export fn _start() callconv(.c) noreturn {
    const framebuffer = limine.getFramebuffer() orelse halt();
    const text = "Hello world!";

    // https://zig.guide/language-basics/for-loops
    for (text, 0..) |character, index| {
        drawCharacter(framebuffer, index * 8, 0, character);
    }

    halt();
}

fn halt() noreturn {
    while (true) asm volatile ("cli; hlt");
}

fn onPanic(_: []const u8, _: ?usize) noreturn {
    halt();
}

pub const panic = std.debug.FullPanic(onPanic);
