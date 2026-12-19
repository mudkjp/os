pub fn disableInterrupts() void {
    asm volatile ("cli" ::: .{ .memory = true });
}

pub fn enableInterrupts() void {
    asm volatile ("sti" ::: .{ .memory = true });
}

pub fn waitForInterrupt() void {
    asm volatile ("hlt" ::: .{ .memory = true });
}

pub fn halt() noreturn {
    disableInterrupts();
    while (true) waitForInterrupt();
}
