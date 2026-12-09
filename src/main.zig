const std = @import("std");
const limine = @import("limine.zig");

export fn _start() callconv(.c) noreturn {
    halt();
}

fn halt() noreturn {
    while (true) asm volatile ("cli; hlt");
}

fn onPanic(_: []const u8, _: ?usize) noreturn {
    halt();
}

pub const panic = std.debug.FullPanic(onPanic);
