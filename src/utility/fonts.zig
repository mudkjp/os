const std = @import("std");

fn getStride(width: usize) usize {
    return (width + 7) / 8;
}

pub const Glyph = struct {
    width: usize,
    height: usize,
    data: []const u8,

    pub fn getPixel(self: Glyph, x: usize, y: usize) bool {
        const byte = self.data[y * getStride(self.width) + x / 8];
        return byte & (@as(u8, 0x80) >> @intCast(x % 8)) != 0;
    }
};

pub const Font = struct {
    width: usize,
    height: usize,
    glyph_size: usize,
    glyph_count: usize,
    glyphs: []const u8,

    pub fn getGlyph(self: Font, index: usize) Glyph {
        const offset = index * self.glyph_size;

        return .{
            .width = self.width,
            .height = self.height,
            .data = self.glyphs[offset..][0..self.glyph_size],
        };
    }
};

pub const ParseError = error{
    InvalidMagicNumber,
    InvalidHeader,
    InvalidDimensions,
    InvalidGlyphSize,
    UnsupportedVersion,
    UnexpectedEndOfFile,
};

const psf1_magic_number = [_]u8{ 0x36, 0x04 };
const psf2_magic_number = [_]u8{ 0x72, 0xB5, 0x4A, 0x86 };

fn parsePsf1(data: []const u8) ParseError!Font {
    if (data.len < 4) {
        return error.UnexpectedEndOfFile;
    }

    const mode = data[2];
    const height: usize = data[3];
    const glyph_count: usize = if (mode & 1 != 0) 512 else 256;

    if (height == 0) {
        return error.InvalidDimensions;
    }

    const size = glyph_count * height;

    if (data.len < 4 + size) {
        return error.UnexpectedEndOfFile;
    }

    return .{
        .width = 8,
        .height = height,
        .glyph_size = height,
        .glyph_count = glyph_count,
        .glyphs = data[4..][0..size],
    };
}

fn parsePsf2(data: []const u8) ParseError!Font {
    if (data.len < 32) {
        return error.UnexpectedEndOfFile;
    }

    const version = std.mem.readInt(u32, data[4..8], .little);
    const header_size: usize = std.mem.readInt(u32, data[8..12], .little);
    const glyph_count: usize = std.mem.readInt(u32, data[16..20], .little);
    const glyph_size: usize = std.mem.readInt(u32, data[20..24], .little);
    const height: usize = std.mem.readInt(u32, data[24..28], .little);
    const width: usize = std.mem.readInt(u32, data[28..32], .little);

    if (version != 0) {
        return error.UnsupportedVersion;
    }

    if (header_size < 32 or header_size > data.len) {
        return error.InvalidHeader;
    }

    if (width == 0 or height == 0 or glyph_count == 0) {
        return error.InvalidDimensions;
    }

    if (glyph_size != getStride(width) * height) {
        return error.InvalidGlyphSize;
    }

    const size = glyph_count * glyph_size;

    if (size > data.len - header_size) {
        return error.UnexpectedEndOfFile;
    }

    return .{
        .width = width,
        .height = height,
        .glyph_size = glyph_size,
        .glyph_count = glyph_count,
        .glyphs = data[header_size..][0..size],
    };
}

pub fn parse(data: []const u8) ParseError!Font {
    if (std.mem.startsWith(u8, data, &psf1_magic_number)) {
        return parsePsf1(data);
    }

    if (std.mem.startsWith(u8, data, &psf2_magic_number)) {
        return parsePsf2(data);
    }

    return error.InvalidMagicNumber;
}
