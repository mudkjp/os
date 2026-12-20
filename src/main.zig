const std = @import("std");
const isPrintable = @import("console.zig").isPrintable;
const Colors = @import("console.zig").Colors;
const Console = @import("console.zig").Console;
const cpu = @import("cpu/cpu.zig");
const gdt = @import("cpu/gdt.zig");
const idt = @import("cpu/idt.zig");
const pic = @import("cpu/pic.zig");
const pit = @import("drivers/pit.zig");
const keyboard = &@import("drivers/keyboard.zig").keyboard;
const kernel_panic = @import("panic.zig").panic;
const executeCommand = @import("shell.zig").executeCommand;

export fn _start() callconv(.c) noreturn {
    cpu.disableInterrupts();

    var console = Console.init() catch cpu.halt();

    gdt.initialize();
    idt.initialize();
    pic.initialize();
    pit.initialize();

    // unmask the PIT and keyboard so we get interrupts for them
    pic.setMask(0, false);
    pic.setMask(1, false);
    cpu.enableInterrupts();

    console.color = Colors.yellow;
    console.writeLine("mudkipOS v0.1.0");
    console.color = Colors.gray;
    console.write("> ");
    console.color = Colors.white;

    var buffer: [256]u8 = undefined;
    var text = std.ArrayList(u8).initBuffer(&buffer);

    while (true) {
        const key = keyboard.read();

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
