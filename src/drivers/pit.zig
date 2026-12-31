const std = @import("std");
const cpu = @import("../cpu/cpu.zig");
const io = @import("../cpu/io.zig");

pub const frequency = 1000;

// the frequency of the PIT clock (standardized)
// https://wiki.osdev.org/Programmable_Interval_Timer#The_Oscillator
const base_frequency = 1_193_182;

const divisor: u16 = (base_frequency + frequency / 2) / frequency;

var ticks = std.atomic.Value(u64).init(0);

// https://wiki.osdev.org/Programmable_Interval_Timer#I/O_Ports
pub fn initialize() void {
    // channel = 0 (0b00)
    // access mode = low/high byte (0b11)
    // operating mode = 2 (0b010)
    // binary (0b0)
    io.writeByte(0x43, 0b00110100);

    // 0x40 is channel 0
    // write the divisor in two parts since the data port only accepts 8 bits at a time
    io.writeByte(0x40, @truncate(divisor));
    io.writeByte(0x40, @truncate(divisor >> 8));
}

pub fn handleInterrupt() void {
    _ = ticks.fetchAdd(1, .monotonic);
}

pub fn getUptime() std.Io.Duration {
    return .fromMilliseconds(@intCast(ticks.load(.monotonic) * divisor * 1000 / base_frequency));
}

pub fn sleep(duration: std.Io.Duration) void {
    const milliseconds = duration.toMilliseconds();

    if (milliseconds <= 0) {
        return;
    }

    const startTime = getUptime().toMilliseconds();

    while (true) {
        cpu.disableInterrupts();

        const elapsedTime = getUptime().toMilliseconds() - startTime;

        if (elapsedTime >= milliseconds) {
            cpu.enableInterrupts();
            return;
        }

        asm volatile ("sti; hlt" ::: .{ .memory = true });
    }
}
