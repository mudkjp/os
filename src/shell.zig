const std = @import("std");
const getTime = @import("drivers/rtc.zig").getTime;
const Colors = @import("console.zig").Colors;
const Console = @import("console.zig").Console;

const Command = struct {
    name: []const u8,
    description: []const u8,
    run: *const fn (console: *Console, arguments: []const u8) void,
};

const commands = [_]Command{
    .{ .name = "clear", .description = "Clear the screen", .run = clearCommand },
    .{ .name = "crash", .description = "Trigger a kernel panic", .run = crashCommand },
    .{ .name = "date", .description = "Print the date", .run = dateCommand },
    .{ .name = "echo", .description = "Print text", .run = echoCommand },
    .{ .name = "help", .description = "List all commands", .run = helpCommand },
    .{ .name = "time", .description = "Print the time", .run = timeCommand },
};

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

fn helpCommand(console: *Console, _: []const u8) void {
    for (commands) |command| {
        console.color = Colors.cyan;
        console.write(command.name);
        console.color = Colors.white;
        console.write(" - ");
        console.writeLine(command.description);
    }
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
