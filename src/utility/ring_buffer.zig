const std = @import("std");

pub fn RingBuffer(comptime T: type, comptime capacity: usize) type {
    comptime std.debug.assert(capacity > 0);

    return struct {
        const Self = @This();

        items: [capacity]T = undefined,
        read_index: usize = 0,
        write_index: usize = 0,
        length: usize = 0,

        pub fn push(self: *Self, item: T) !void {
            if (self.length == capacity) {
                return error.Full;
            }

            self.items[self.write_index] = item;
            self.write_index = (self.write_index + 1) % capacity;
            self.length += 1;
        }

        pub fn pop(self: *Self) ?T {
            if (self.length == 0) {
                return null;
            }

            const item = self.items[self.read_index];
            self.read_index = (self.read_index + 1) % capacity;
            self.length -= 1;
            return item;
        }
    };
}
