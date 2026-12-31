const gdt = @import("gdt.zig");
const pic = @import("pic.zig");
const panic = @import("../panic.zig").panic;
const pit = @import("../drivers/pit.zig");
const keyboard = &@import("../drivers/keyboard.zig").keyboard;
const scheduler = @import("../multitasking/scheduler.zig");

// https://wiki.osdev.org/Interrupt_Descriptor_Table#Gate_Descriptor_2
const IdtEntry = packed struct(u128) {
    isr_offset_1: u16 = 0,
    kernel_cs: u16 = 0,
    ist: u3 = 0,
    reserved_1: u5 = 0,
    attributes: u8 = 0,
    isr_offset_2: u16 = 0,
    isr_offset_3: u32 = 0,
    reserved_2: u32 = 0,

    fn getOffset(self: *IdtEntry) u64 {
        return @as(u64, self.isr_offset_1) | ((@as(u64, self.isr_offset_2)) << 16) | (@as(u64, self.isr_offset_3) << 32);
    }

    fn setOffset(self: *IdtEntry, handler: *const anyopaque) void {
        const pointer = @intFromPtr(handler);
        self.isr_offset_1 = @truncate(pointer);
        self.isr_offset_2 = @truncate(pointer >> 16);
        self.isr_offset_3 = @truncate(pointer >> 32);
    }
};

// https://wiki.osdev.org/Interrupts_Tutorial#Table
// mark all structs as extern so compiler can't change the layout!!!
const Idtr = extern struct {
    limit: u16,
    base: u64 align(1),
};

// https://wiki.osdev.org/Interrupt_Service_Routines#Clang
pub const InterruptStackFrame = extern struct {
    rip: u64,
    cs: u64,
    rflags: u64,
    rsp: u64,
    ss: u64,
};

var idt: [256]IdtEntry align(16) = @splat(.{});

fn setGate(index: u8, handler: *const anyopaque) void {
    idt[index].kernel_cs = gdt.kernel_code_selector;
    idt[index].attributes = 0b10001110;
    idt[index].setOffset(handler);
}

// cpu exceptions

fn Exception(comptime name: []const u8) type {
    return struct {
        fn handler(stack_frame: *const InterruptStackFrame) callconv(.{ .x86_64_interrupt = .{} }) void {
            panic(name, .{ .stack_frame = stack_frame });
        }
    };
}

fn ExceptionWithError(comptime name: []const u8) type {
    return struct {
        fn handler(stack_frame: *const InterruptStackFrame, error_code: u64) callconv(.{ .x86_64_interrupt = .{} }) void {
            panic(name, .{
                .stack_frame = stack_frame,
                .error_code = error_code,
            });
        }
    };
}

// hardware interrupts

fn pitHandler(_: *const InterruptStackFrame) callconv(.{ .x86_64_interrupt = .{} }) void {
    pit.handleInterrupt();
    pic.endInterrupt(0);
    scheduler.tick();
}

fn keyboardHandler(_: *const InterruptStackFrame) callconv(.{ .x86_64_interrupt = .{} }) void {
    keyboard.handleInterrupt();
    pic.endInterrupt(1);
}

pub fn initialize() void {
    // https://wiki.osdev.org/Exceptions
    setGate(0, &Exception("Divide Error").handler);
    setGate(1, &Exception("Debug").handler);
    setGate(2, &Exception("Non-Maskable Interrupt").handler);
    setGate(3, &Exception("Breakpoint").handler);
    setGate(4, &Exception("Overflow").handler);
    setGate(5, &Exception("Bound Range Exceeded").handler);
    setGate(6, &Exception("Invalid Opcode").handler);
    setGate(7, &Exception("Device Not Available").handler);
    setGate(8, &ExceptionWithError("Double Fault").handler);
    idt[8].ist = 1;
    setGate(9, &Exception("Coprocessor Segment Overrun").handler);
    setGate(10, &ExceptionWithError("Invalid TSS").handler);
    setGate(11, &ExceptionWithError("Segment Not Present").handler);
    setGate(12, &ExceptionWithError("Stack-Segment Fault").handler);
    setGate(13, &ExceptionWithError("General Protection Fault").handler);
    setGate(14, &ExceptionWithError("Page Fault").handler);
    // 15: Reserved
    setGate(16, &Exception("x87 Floating-Point Exception").handler);
    setGate(17, &ExceptionWithError("Alignment Check").handler);
    setGate(18, &Exception("Machine Check").handler);
    setGate(19, &Exception("SIMD Floating-Point Exception").handler);
    setGate(20, &Exception("Virtualization Exception").handler);
    setGate(21, &ExceptionWithError("Control Protection Exception").handler);
    // 22-27: Reserved
    setGate(28, &Exception("Hypervisor Injection Exception").handler);
    setGate(29, &ExceptionWithError("VMM Communication Exception").handler);
    setGate(30, &ExceptionWithError("Security Exception").handler);
    // 31: Reserved

    // https://wiki.osdev.org/Interrupt_Vector_Table#Default_Hardware_Interrupt_Layout

    // IRQ 0: Programmable Interval Timer
    setGate(32, &pitHandler);

    // IRQ 1: PS/2 Keyboard
    setGate(33, &keyboardHandler);

    // IRQ 2: secondary PIC (see pic.zig)

    const idtr = Idtr{
        .limit = @sizeOf(@TypeOf(idt)) - 1,
        .base = @intFromPtr(&idt),
    };

    // load idt
    asm volatile ("lidt (%[idtr])"
        :
        : [idtr] "r" (&idtr),
        : .{ .memory = true });
}
