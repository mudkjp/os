const std = @import("std");
const pmm = @import("memory/pmm.zig");
const heap = @import("memory/heap.zig");
const getUptime = @import("drivers/pit.zig").getUptime;
const sleep = @import("drivers/pit.zig").sleep;
const getTime = @import("drivers/rtc.zig").getTime;
const Colors = @import("console.zig").Colors;
const Console = @import("console.zig").Console;

const Command = struct {
    name: []const u8,
    description: []const u8,
    run: *const fn (console: *Console, arguments: []const u8) void,
};

const commands = [_]Command{
    .{ .name = "allocate", .description = "Allocate a block of memory", .run = allocateCommand },
    .{ .name = "clear", .description = "Clear the screen", .run = clearCommand },
    .{ .name = "crash", .description = "Trigger a kernel panic", .run = crashCommand },
    .{ .name = "date", .description = "Print the date", .run = dateCommand },
    .{ .name = "echo", .description = "Print text", .run = echoCommand },
    .{ .name = "free", .description = "Free a block of memory", .run = freeCommand },
    .{ .name = "help", .description = "List all commands", .run = helpCommand },
    .{ .name = "memory", .description = "Prints memory statistics", .run = memoryCommand },
    .{ .name = "sleep", .description = "Sleep for a number of seconds", .run = sleepCommand },
    .{ .name = "time", .description = "Print the time", .run = timeCommand },
    .{ .name = "uptime", .description = "Print the system uptime", .run = uptimeCommand },
};

var allocations: std.ArrayList(?[]u8) = .empty;

pub fn executeCommand(console: *Console, input: []const u8) void {
    const trimmedInput = std.mem.trim(u8, input, " ");

    if (trimmedInput.len == 0) {
        return;
    }

    const space_index = std.mem.indexOfScalar(u8, trimmedInput, ' ');
    const name = if (space_index) |index| trimmedInput[0..index] else trimmedInput;
    const arguments = if (space_index) |index| std.mem.trimStart(u8, trimmedInput[index + 1 ..], " ") else "";

    for (commands) |command| {
        if (std.mem.eql(u8, command.name, name)) {
            command.run(console, arguments);
            return;
        }
    }

    console.color = Colors.red;
    console.writeLine("Unknown command!");
    console.color = Colors.white;
}

fn allocateCommand(console: *Console, arguments: []const u8) void {
    const amount = std.fmt.parseInt(usize, arguments, 10) catch {
        console.color = Colors.red;
        console.writeLine("Failed to parse amount!");
        console.color = Colors.white;
        return;
    };

    if (amount == 0) {
        console.color = Colors.red;
        console.writeLine("Amount must be positive!");
        console.color = Colors.white;
        return;
    }

    const allocator = heap.allocator();

    const id = for (allocations.items, 0..) |slot, index| {
        if (slot == null) break index;
    } else allocations.items.len;

    if (id == allocations.items.len) {
        allocations.append(allocator, null) catch {
            console.color = Colors.red;
            console.writeLine("Out of memory!");
            console.color = Colors.white;
            return;
        };
    }

    const memory = allocator.alloc(u8, amount) catch {
        console.color = Colors.red;
        console.writeLine("Out of memory!");
        console.color = Colors.white;
        return;
    };

    allocations.items[id] = memory;

    console.writeFormattedLine("Allocated {d} bytes at 0x{X} (ID: {d})", .{
        memory.len,
        @intFromPtr(memory.ptr),
        id,
    });
}

fn clearCommand(console: *Console, _: []const u8) void {
    console.clear();
}

fn crashCommand(_: *Console, _: []const u8) void {
    // x86 instruction that triggers invalid opcode exception
    asm volatile ("ud2");
}

fn dateCommand(console: *Console, _: []const u8) void {
    var buffer: [18]u8 = undefined;

    getTime().formatDate(&buffer) catch {
        console.color = Colors.red;
        console.writeLine("Failed to get the date!");
        console.color = Colors.white;
        return;
    };

    console.writeLine(&buffer);
}

fn echoCommand(console: *Console, arguments: []const u8) void {
    console.writeLine(arguments);
}

fn freeCommand(console: *Console, arguments: []const u8) void {
    const id = std.fmt.parseInt(usize, arguments, 10) catch {
        console.color = Colors.red;
        console.writeLine("Invalid block ID!");
        console.color = Colors.white;
        return;
    };

    if (id >= allocations.items.len) {
        console.color = Colors.red;
        console.writeLine("Invalid block ID!");
        console.color = Colors.white;
        return;
    }

    const memory = allocations.items[id] orelse {
        console.color = Colors.red;
        console.writeLine("Allocation doesn't exist!");
        console.color = Colors.white;
        return;
    };

    heap.allocator().free(memory);
    allocations.items[id] = null;
    console.writeFormattedLine("Freed {d} bytes", .{memory.len});
}

fn helpCommand(console: *Console, _: []const u8) void {
    for (commands) |command| {
        console.color = Colors.cyan;
        console.write(command.name);
        console.color = Colors.white;
        console.write(" - ");
        console.writeLine(command.description);
    }
}

fn memoryCommand(console: *Console, _: []const u8) void {
    console.writeFormattedLine("Total memory: {Bi:.1}\nUsed memory: {Bi:.1}\nFree memory: {Bi:.1}", .{
        pmm.getTotalMemory(),
        pmm.getUsedMemory(),
        pmm.getFreeMemory(),
    });

    console.writeLine("");

    var total: usize = 0;
    var count: usize = 0;

    for (allocations.items, 0..) |slot, id| {
        const memory = slot orelse continue;

        console.writeFormattedLine("[{d}] 0x{X} - {d} bytes", .{
            id,
            @intFromPtr(memory.ptr),
            memory.len,
        });

        total += memory.len;
        count += 1;
    }

    console.writeFormattedLine("{d} allocations ({Bi:.1})", .{ count, total });
}

fn sleepCommand(console: *Console, arguments: []const u8) void {
    const seconds = std.fmt.parseInt(i64, arguments, 10) catch {
        console.color = Colors.red;
        console.writeLine("Failed to parse duration!");
        console.color = Colors.white;
        return;
    };

    if (seconds < 0) {
        console.color = Colors.red;
        console.writeLine("Duration cannot be negative!");
        console.color = Colors.white;
        return;
    }

    sleep(.fromSeconds(seconds));
}

fn timeCommand(console: *Console, _: []const u8) void {
    var buffer: [18]u8 = undefined;

    getTime().formatTime(&buffer) catch {
        console.color = Colors.red;
        console.writeLine("Failed to get the time!");
        console.color = Colors.white;
        return;
    };

    console.writeLine(&buffer);
}

fn uptimeCommand(console: *Console, _: []const u8) void {
    const uptime: u64 = @intCast(getUptime().toSeconds());
    const hours = uptime / 60 / 60;
    const minutes = uptime / 60 % 60;
    const seconds = uptime % 60;

    if (hours > 0) {
        console.writeFormatted("{d} hour", .{hours});
        if (hours != 1) console.writeCharacter('s');
        console.write(", ");
    }

    if (minutes > 0) {
        console.writeFormatted("{d} minute", .{minutes});
        if (minutes != 1) console.writeCharacter('s');
        console.write(", ");
    }

    console.writeFormatted("{d} second", .{seconds});
    if (seconds != 1) console.writeCharacter('s');
    console.writeCharacter('\n');
}
