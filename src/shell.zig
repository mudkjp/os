const std = @import("std");
const Colors = @import("console.zig").Colors;
const Console = @import("console.zig").Console;

const Command = struct {
    name: []const u8,
    description: []const u8,
    run: *const fn (console: *Console, arguments: []const u8) void,
};

const commands = [_]Command{
    .{ .name = "help", .description = "List all commands", .run = helpCommand },
    .{ .name = "clear", .description = "Clear the screen", .run = clearCommand },
    .{ .name = "echo", .description = "Print text", .run = echoCommand },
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

fn helpCommand(console: *Console, _: []const u8) void {
    for (commands) |command| {
        console.color = Colors.cyan;
        console.write(command.name);
        console.color = Colors.white;
        console.write(" - ");
        console.writeLine(command.description);
    }
}

fn clearCommand(console: *Console, _: []const u8) void {
    console.clear();
}

fn echoCommand(console: *Console, arguments: []const u8) void {
    console.writeLine(arguments);
}
