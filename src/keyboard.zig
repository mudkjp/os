pub fn readByte(port: u16) u8 {
    return asm volatile ("inb %[port], %[ret]"
        : [ret] "={al}" (-> u8),
        : [port] "{dx}" (port),
    );
}

pub fn convertScancodeToCharacter(scancode: u8, shift: bool) ?u8 {
    return switch (scancode) {
        0x02...0x0D => (if (shift) "!@#$%^&*()_+" else "1234567890-=")[scancode - 0x02],
        0x10...0x1B => (if (shift) "QWERTYUIOP{}" else "qwertyuiop[]")[scancode - 0x10],
        0x1E...0x28 => (if (shift) "ASDFGHJKL:\"" else "asdfghjkl;'")[scancode - 0x1E],
        0x2C...0x35 => (if (shift) "ZXCVBNM<>?" else "zxcvbnm,./")[scancode - 0x2C],
        0x29 => if (shift) '~' else '`',
        0x2B => if (shift) '|' else '\\',
        0x0E => 0x08, // backspace
        0x0F => '\t',
        0x1C => '\n',
        0x39 => ' ',
        else => null,
    };
}
