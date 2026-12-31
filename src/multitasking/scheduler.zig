const std = @import("std");
const fiber = std.Io.fiber;
const cpu = @import("../cpu/cpu.zig");
const RingBuffer = @import("../utility/ring_buffer.zig").RingBuffer;

pub const Thread = struct {
    context: fiber.Context = undefined,
    entry: *const fn () noreturn = undefined,
};

// 2048 * u64 = 16 KiB
pub const Stack = [2048]u64;

var main_thread = Thread{};
var current_thread: *Thread = &main_thread;
var queue: RingBuffer(*Thread, 64) = .{};
var preemption_count = std.atomic.Value(usize).init(0);

fn threadEntry() callconv(.c) noreturn {
    const entry = current_thread.entry;
    cpu.enableInterrupts();
    entry();
}

pub noinline fn tick() callconv(.c) void {
    if (preemption_count.load(.monotonic) != 0) {
        return;
    }

    const next_thread = queue.pop() orelse return;
    const previous_thread = current_thread;

    queue.push(previous_thread) catch unreachable;
    current_thread = next_thread;

    _ = fiber.contextSwitch(&.{
        .old = &previous_thread.context,
        .new = &next_thread.context,
    });
}

pub fn spawn_thread(thread: *Thread, stack: *align(16) Stack, entry: *const fn () noreturn) !void {
    const return_address = &stack[stack.len - 1];
    return_address.* = 0;

    thread.* = .{
        .entry = entry,
        .context = .{
            .rsp = @intFromPtr(return_address),
            .rbp = 0,
            .rip = @intFromPtr(&threadEntry),
        },
    };

    disablePreemption();
    defer enablePreemption();
    try queue.push(thread);
}

pub fn enablePreemption() void {
    const previous = preemption_count.fetchSub(1, .release);
    std.debug.assert(previous != 0);
}

pub fn disablePreemption() void {
    _ = preemption_count.fetchAdd(1, .acquire);
}
