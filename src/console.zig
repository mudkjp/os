const std = @import("std");
const io = @import("cpu/io.zig");
const fonts = @import("utility/fonts.zig");
const getFramebuffer = @import("limine.zig").getFramebuffer;
const Framebuffer = @import("limine.zig").Framebuffer;

const font = fonts.parse(@embedFile("assets/font.psf")) catch |@"error"|
    @compileError("Failed to parse font file: " ++ @errorName(@"error"));

const font_scale = 2;

const Color = u24;

pub fn isPrintable(character: u8) bool {
    return !(character < 32 or character > 127);
}

pub const Colors = struct {
    pub const black: Color = 0x000000;
    pub const blue: Color = 0x0000FF;
    pub const green: Color = 0x00FF00;
    pub const cyan: Color = 0x00FFFF;
    pub const red: Color = 0xFF2222;
    pub const magenta: Color = 0xFF00FF;
    pub const yellow: Color = 0xFFFF00;
    pub const white: Color = 0xFFFFFF;
    pub const gray: Color = 0x888888;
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
        if (!isPrintable(character) or character >= font.glyph_count) {
            return;
        }

        const starting_x = self.column * (font.width + 1) * font_scale;
        const starting_y = self.row * font.height * font_scale;
        const glyph = font.getGlyph(character);

        for (0..font.height) |y|
            for (0..font.width) |x|
                for (0..font_scale) |dy|
                    for (0..font_scale) |dx|
                        self.framebuffer.setPixel(
                            starting_x + x * font_scale + dx,
                            starting_y + y * font_scale + dy,
                            if (glyph.getPixel(x, y)) self.color else Colors.black,
                        );
    }

    fn scroll(self: *Console) void {
        const row_height = font.height * font_scale;
        const stride = self.framebuffer.pitch / 4;

        // shift every pixel up
        for (0..self.framebuffer.height - row_height) |y| {
            for (0..self.framebuffer.width) |x| {
                self.framebuffer.address[y * stride + x] = self.framebuffer.address[(y + row_height) * stride + x];
            }
        }

        // add a new row at the bottom
        for (self.framebuffer.height - row_height..self.framebuffer.height) |y| {
            for (0..self.framebuffer.width) |x| {
                self.framebuffer.address[y * stride + x] = Colors.black;
            }
        }
    }

    pub fn writeCharacter(self: *Console, character: u8) void {
        // qemu debug port
        io.writeByte(0xE9, character);

        if (character == '\n') {
            const max_rows = self.framebuffer.height / (font.height * font_scale);

            if (self.row + 1 >= max_rows) {
                self.scroll();
            } else {
                self.row += 1;
            }

            self.column = 0;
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

    pub fn writeFormatted(self: *Console, comptime format: []const u8, arguments: anytype) void {
        var buffer: [512]u8 = undefined;
        const string = std.fmt.bufPrint(&buffer, format, arguments) catch "[ERROR]";
        self.write(string);
    }

    pub fn writeFormattedLine(self: *Console, comptime format: []const u8, arguments: anytype) void {
        self.writeFormatted(format, arguments);
        self.writeCharacter('\n');
    }

    pub fn clear(self: *Console) void {
        const stride = self.framebuffer.pitch / 4;

        for (0..self.framebuffer.height) |y| {
            for (0..self.framebuffer.width) |x| {
                self.framebuffer.address[y * stride + x] = Colors.black;
            }
        }

        self.column = 0;
        self.row = 0;
    }
};
