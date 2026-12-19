const io = @import("io.zig");

// https://wiki.osdev.org/8259_PIC#Common_Definitions
const cascade_irq = 2;

// IRQ 0-7
const primary_command = 0x20;
const primary_data = primary_command + 1;
const primary_offset = 32;

// IRQ 8-15
const secondary_command = 0xA0;
const secondary_data = secondary_command + 1;
const secondary_offset = 40;

fn write(port: u16, value: u8) void {
    io.writeByte(port, value);
    // https://wiki.osdev.org/Inline_Assembly/Examples#IO_WAIT
    io.writeByte(0x80, 0);
}

pub fn setMask(irq: u4, masked: bool) void {
    const port: u16 = if (irq < 8) primary_data else secondary_data;
    const bit: u3 = @truncate(irq);
    const mask = @as(u8, 1) << bit;
    const value = io.readByte(port);
    io.writeByte(port, if (masked) value | mask else value & ~mask);
}

// https://wiki.osdev.org/8259_PIC#Initialisation
// ICW: initialization command word
// OCW: operation command word
pub fn initialize() void {
    // ICW1: begin initialization
    write(primary_command, 0x11);
    write(secondary_command, 0x11);

    // ICW2: remap IRQs to start at 32 in the IDT otherwise they conflict with CPU exceptions (0-31)
    write(primary_data, primary_offset);
    write(secondary_data, secondary_offset);

    // ICW3: enable cascading (it's called that because IRQ 2 of the primary PIC points to the secondary PIC)
    write(primary_data, 1 << cascade_irq);
    write(secondary_data, cascade_irq);

    // ICW4: use 8086 mode instead of 8080 mode
    write(primary_data, 0x01);
    write(secondary_data, 0x01);

    // OCW1: mask every interrupt
    io.writeByte(primary_data, 0xFF);
    io.writeByte(secondary_data, 0xFF);
}

// https://wiki.osdev.org/8259_PIC#End_of_Interrupt
pub fn endInterrupt(irq: u4) void {
    if (irq >= 8) {
        io.writeByte(secondary_command, 0x20);
    }

    io.writeByte(primary_command, 0x20);
}
