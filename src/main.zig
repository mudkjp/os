const std = @import("std");
const isPrintable = @import("console.zig").isPrintable;
const Colors = @import("console.zig").Colors;
const Console = @import("console.zig").Console;
const limine = @import("limine.zig");
const cpu = @import("cpu/cpu.zig");
const gdt = @import("cpu/gdt.zig");
const idt = @import("cpu/idt.zig");
const io = @import("cpu/io.zig");
const pic = @import("cpu/pic.zig");
const pit = @import("drivers/pit.zig");
const keyboard = &@import("drivers/keyboard.zig").keyboard;
const pmm = @import("memory/pmm.zig");
const vmm = @import("memory/vmm.zig");
const heap = @import("memory/heap.zig");
const kernel_panic = @import("panic.zig").panic;
const executeCommand = @import("shell.zig").executeCommand;

export fn _start() callconv(.c) noreturn {
    cpu.disableInterrupts();
    gdt.initialize();
    idt.initialize();
    pic.initialize();
    pit.initialize();
    pmm.initialize();
    vmm.initialize();
    heap.initialize();

    // unmask the PIT and keyboard so we get interrupts for them
    pic.setMask(0, false);
    pic.setMask(1, false);
    cpu.enableInterrupts();

    var console = Console.init() catch cpu.halt();

    console.color = Colors.yellow;
    console.writeLine("mudkipOS v0.1.0");
    console.color = Colors.gray;
    console.write("> ");
    console.color = Colors.white;

    const allocator = heap.allocator();
    var text = std.ArrayList(u8).initCapacity(allocator, 256) catch @panic("Out of memory");
    defer text.deinit(allocator);

    while (true) {
        const key = keyboard.read();

        if (key == 0x08) {
            if (text.pop() != null) {
                console.writeCharacter(0x08);
            }
        } else if (isPrintable(key)) {
            text.append(allocator, key) catch continue;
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
