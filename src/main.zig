const std = @import("std");
const isPrintable = @import("console.zig").isPrintable;
const Colors = @import("console.zig").Colors;
const Console = @import("console.zig").Console;
const halt = @import("cpu/cpu.zig").halt;
const idt = @import("cpu/idt.zig");
const Keyboard = @import("drivers/keyboard.zig").Keyboard;
const kernel_panic = @import("panic.zig").panic;
const executeCommand = @import("shell.zig").executeCommand;

export fn _start() callconv(.c) noreturn {
    var console = Console.init() catch halt();
    var keyboard = Keyboard{};
    idt.initialize();

    console.color = Colors.yellow;
    console.writeLine("mudkipOS v0.1.0");
    console.color = Colors.gray;
    console.write("> ");
    console.color = Colors.white;

    var buffer: [256]u8 = undefined;
    var text = std.ArrayList(u8).initBuffer(&buffer);

    while (true) {
        const key = keyboard.poll() orelse continue;

        if (key == 0x08) {
            if (text.pop() != null) {
                console.writeCharacter(0x08);
            }
        } else if (isPrintable(key)) {
            text.appendBounded(key) catch continue;
            console.writeCharacter(key);
        } else if (key == '\n') {
            console.writeCharacter('\n');
            executeCommand(&console, text.items);
            text.clearRetainingCapacity();
            console.color = Colors.gray;
            console.write("> ");
            console.color = 0xFFFFFF;
        }
    }
}

fn onPanic(message: []const u8, return_address: ?usize) noreturn {
    kernel_panic(message, .{ .return_address = return_address });
}

pub const panic = std.debug.FullPanic(onPanic);
