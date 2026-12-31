const std = @import("std");
const io = @import("../cpu/io.zig");
const scheduler = @import("../multitasking/scheduler.zig");

const month_names = [_][]const u8{
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December",
};

pub const Time = struct {
    year: u16,
    month: u8,
    day: u8,
    hour: u8,
    minute: u8,
    second: u8,

    pub fn formatDate(self: Time, buffer: []u8) !void {
        _ = try std.fmt.bufPrint(
            buffer,
            "{s} {d}, {d}",
            .{ month_names[self.month - 1], self.day, self.year },
        );
    }

    pub fn formatTime(self: Time, buffer: []u8) !void {
        _ = try std.fmt.bufPrint(
            buffer,
            "{d}:{d:0>2}:{d:0>2} {s}",
            .{
                if (self.hour % 12 == 0) 12 else self.hour % 12,
                self.minute,
                self.second,
                if (self.hour >= 12) "PM" else "AM",
            },
        );
    }
};

fn readRtcRegister(register: u8) u8 {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();
    io.writeByte(0x70, register);
    return io.readByte(0x71);
}

fn readRtcField(register: u8) u8 {
    // idk what this is
    const bcd = (readRtcRegister(0x0B) & 0x04) == 0;
    var value = readRtcRegister(register);

    if (bcd) {
        value = (value & 0x0F) + ((value >> 4) * 10);
    }

    return value;
}

pub fn getTime() Time {
    while ((readRtcRegister(0x0A) & 0x80) != 0) {}

    return Time{
        .year = 2000 + @as(u16, readRtcField(0x09)),
        .month = readRtcField(0x08),
        .day = readRtcField(0x07),
        .hour = readRtcField(0x04),
        .minute = readRtcField(0x02),
        .second = readRtcField(0x00),
    };
}
