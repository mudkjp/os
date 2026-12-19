const Console = @import("console.zig").Console;
const Colors = @import("console.zig").Colors;
const cpu = @import("cpu/cpu.zig");
const InterruptStackFrame = @import("cpu/idt.zig").InterruptStackFrame;

pub const PanicInfo = struct {
    return_address: ?usize = null,
    stack_frame: ?*const InterruptStackFrame = null,
    error_code: ?u64 = null,
};

pub fn panic(message: []const u8, info: PanicInfo) noreturn {
    cpu.disableInterrupts();

    var console = Console.init() catch cpu.halt();
    console.clear();

    console.color = Colors.red;
    console.writeLine("Kernel panic!\n");

    console.color = Colors.white;
    console.writeLine(message);
    console.writeCharacter('\n');
    console.color = Colors.gray;

    if (info.return_address) |return_address| {
        console.writeFormatted("Return address: 0x{X:0>16}", .{return_address});
    }

    if (info.error_code) |error_code| {
        console.writeFormatted("Error code: 0x{X:0>16}\n", .{error_code});
    }

    if (info.stack_frame) |stack_frame| {
        console.writeFormattedLine("RIP:    0x{X:0>16}", .{stack_frame.rip});
        console.writeFormattedLine("CS:     0x{X:0>16}", .{stack_frame.cs});
        console.writeFormattedLine("RFLAGS: 0x{X:0>16}", .{stack_frame.rflags});
        console.writeFormattedLine("RSP:    0x{X:0>16}", .{stack_frame.rsp});
        console.writeFormattedLine("SS:     0x{X:0>16}", .{stack_frame.ss});
    }

    cpu.halt();
}
