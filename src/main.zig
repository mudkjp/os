const std = @import("std");
const isPrintable = @import("console.zig").isPrintable;
const Colors = @import("console.zig").Colors;
const Console = @import("console.zig").Console;
const Keyboard = @import("keyboard.zig").Keyboard;
const executeCommand = @import("shell.zig").executeCommand;

export fn _start() callconv(.c) noreturn {
    var console = Console.init() catch halt();
    var keyboard = Keyboard{};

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

fn halt() noreturn {
    while (true) asm volatile ("cli; hlt");
}

fn onPanic(_: []const u8, _: ?usize) noreturn {
    halt();
}

pub const panic = std.debug.FullPanic(onPanic);
