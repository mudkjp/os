fn readByte(port: u16) u8 {
    return asm volatile ("inb %[port], %[ret]"
        : [ret] "={al}" (-> u8),
        : [port] "{dx}" (port),
    );
}

fn convertScancodeToCharacter(scancode: u8, shift: bool) ?u8 {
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

pub const Keyboard = struct {
    left_shift: bool = false,
    right_shift: bool = false,
    caps_lock: bool = false,

    pub fn poll(self: *Keyboard) ?u8 {
        const status = readByte(0x64);

        // nothing happening
        if ((status & 0x01) == 0) {
            asm volatile ("pause");
            return null;
        }

        const scancode = readByte(0x60);

        // mouse event
        if ((status & 0x20) != 0) {
            return null;
        }

        switch (scancode) {
            0x2A => {
                self.left_shift = true;
                return null;
            },

            0xAA => {
                self.left_shift = false;
                return null;
            },

            0x36 => {
                self.right_shift = true;
                return null;
            },

            0xB6 => {
                self.right_shift = false;
                return null;
            },

            0x3A => {
                self.caps_lock = !self.caps_lock;
                return null;
            },

            else => {},
        }

        const shift = (self.left_shift or self.right_shift) != self.caps_lock;
        return convertScancodeToCharacter(scancode, shift);
    }
};
