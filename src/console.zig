const getFramebuffer = @import("limine.zig").getFramebuffer;
const Framebuffer = @import("limine.zig").Framebuffer;

// IBM VGA 8x16 font
const font = @embedFile("font.bin");
const glyph_width = 8;
const glyph_height = 16;
const glyph_scale = 2;

const Color = u24;

pub fn isPrintable(character: u8) bool {
    return !(character < 32 or character > 127);
}

pub const Colors = struct {
    pub const black: Color = 0x000000;
    pub const blue: Color = 0x0000FF;
    pub const green: Color = 0x00FF00;
    pub const cyan: Color = 0x00FFFF;
    pub const red: Color = 0xFF0000;
    pub const magenta: Color = 0xFF00FF;
    pub const yellow: Color = 0xFFFF00;
    pub const white: Color = 0xFFFFFF;
};

pub const Console = struct {
    framebuffer: *Framebuffer = undefined,
    color: Color = Colors.white,
    column: usize = 0,
    row: usize = 0,

    pub fn init() !Console {
        const framebuffer = getFramebuffer() orelse return error.Error;
        return Console{ .framebuffer = framebuffer };
    }

    fn drawCharacter(self: *Console, character: u8) void {
        if (!isPrintable(character)) {
            return;
        }

        for (0..glyph_height) |y| {
            const bits = font[@as(usize, character) * glyph_height + y];

            for (0..glyph_width) |x| {
                const on = ((bits >> @intCast(7 - x)) & 1) != 0;
                const starting_x = self.column * (glyph_width + 1) * glyph_scale;
                const starting_y = self.row * glyph_height * glyph_scale;

                for (0..glyph_scale) |dy| for (0..glyph_scale) |dx| self.framebuffer.setPixel(
                    starting_x + x * glyph_scale + dx,
                    starting_y + y * glyph_scale + dy,
                    if (on) self.color else Colors.black,
                );
            }
        }
    }

    pub fn writeCharacter(self: *Console, character: u8) void {
        if (character == '\n') {
            self.column = 0;
            self.row += 1;
        } else if (character == 0x08) {
            if (self.column > 0) {
                self.column -= 1;
                self.drawCharacter(' ');
            }
        } else if (isPrintable(character)) {
            self.drawCharacter(character);
            self.column += 1;
        }
    }

    pub fn write(self: *Console, string: []const u8) void {
        for (string) |character| {
            self.writeCharacter(character);
        }
    }

    pub fn writeLine(self: *Console, string: []const u8) void {
        self.write(string);
        self.writeCharacter('\n');
    }
};
