// https://wiki.osdev.org/Task_State_Segment#Long_Mode
const Tss = extern struct {
    reserved_1: u32 = 0,
    rsp: [3]u64 align(4) = @splat(0),
    reserved_2: u64 align(4) = 0,
    ist: [7]u64 align(4) = @splat(0),
    reserved_3: u64 align(4) = 0,
    reserved_4: u16 = 0,
    io_map_base: u16 = @sizeOf(Tss),
};

// https://wiki.osdev.org/Global_Descriptor_Table#Long_Mode_System_Segment_Descriptor
pub const TssDescriptor = packed struct(u128) {
    limit_1: u16 = @sizeOf(Tss) - 1,
    base_1: u24 = 0,
    // https://wiki.osdev.org/Global_Descriptor_Table#System_Segment_Descriptor
    // 0x89: present, ring 0, system descriptor, 64-bit TSS (available)
    access: u8 = 0x89,
    limit_2: u4 = 0,
    flags: u4 = 0,
    base_2: u40 = 0,
    reserved: u32 = 0,

    fn getLimit(self: *const TssDescriptor) u20 {
        return @as(u20, self.limit_1) | (@as(u20, self.limit_2) << 16);
    }

    fn setLimit(self: *TssDescriptor, value: u20) void {
        self.limit_1 = @truncate(value);
        self.limit_2 = @truncate(value >> 16);
    }

    fn getBase(self: *const TssDescriptor) u64 {
        return @as(u64, self.base_1) | (@as(u64, self.base_2) << 24);
    }

    fn setBase(self: *TssDescriptor, value: u64) void {
        self.base_1 = @truncate(value);
        self.base_2 = @truncate(value >> 24);
    }
};

var tss: Tss align(16) = .{};
var double_fault_stack: [16 * 1024]u8 align(16) = undefined;

pub fn initialize() TssDescriptor {
    tss.ist[0] = @intFromPtr(&double_fault_stack) + double_fault_stack.len;
    var descriptor = TssDescriptor{};
    descriptor.setBase(@intFromPtr(&tss));
    return descriptor;
}
