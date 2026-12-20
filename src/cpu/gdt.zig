const tss = @import("tss.zig");

// https://wiki.osdev.org/Global_Descriptor_Table#Segment_Descriptor
const GdtEntry = packed struct(u64) {
    limit_1: u16 = 0xFFFF,
    base_1: u24 = 0,

    // Access Byte
    accessed: bool = true,
    readable_or_writable: bool = true,
    direction_or_conforming: bool = false,
    executable: bool,
    code_or_data: bool = true,
    dpl: u2,
    present: bool = true,

    limit_2: u4 = 0xF,

    // Flags
    available: bool = false,
    long_mode: bool = false,
    default_size: bool = false,
    page_granularity: bool = true,

    base_2: u8 = 0,

    fn getLimit(self: *const GdtEntry) u20 {
        return @as(u20, self.limit_1) | (@as(u20, self.limit_2) << 16);
    }

    fn setLimit(self: *GdtEntry, value: u20) void {
        self.limit_1 = @truncate(value);
        self.limit_2 = @truncate(value >> 16);
    }

    fn getBase(self: *const GdtEntry) u32 {
        return @as(u32, self.base_1) | (@as(u32, self.base_2) << 24);
    }

    fn setBase(self: *GdtEntry, value: u32) void {
        self.base_1 = @truncate(value);
        self.base_2 = @truncate(value >> 24);
    }
};

const Gdt = extern struct {
    null_descriptor: GdtEntry,
    kernel_code: GdtEntry,
    kernel_data: GdtEntry,
    user_data: GdtEntry,
    user_code: GdtEntry,
    tss: tss.TssDescriptor align(8),
};

const Gdtr = extern struct {
    limit: u16,
    base: u64 align(1),
};

var gdt = Gdt{
    .null_descriptor = @bitCast(@as(u64, 0)),
    .kernel_code = .{ .dpl = 0, .executable = true, .long_mode = true },
    .kernel_data = .{ .dpl = 0, .executable = false, .default_size = true },
    .user_data = .{ .dpl = 3, .executable = false, .default_size = true },
    .user_code = .{ .dpl = 3, .executable = true, .long_mode = true },
    .tss = undefined,
};

pub const kernel_code_selector: u16 = @offsetOf(Gdt, "kernel_code");
pub const kernel_data_selector: u16 = @offsetOf(Gdt, "kernel_data");
pub const user_data_selector: u16 = @offsetOf(Gdt, "user_data") | 3;
pub const user_code_selector: u16 = @offsetOf(Gdt, "user_code") | 3;
pub const tss_selector: u16 = @offsetOf(Gdt, "tss");

pub fn initialize() void {
    gdt.tss = tss.initialize();

    const gdtr = Gdtr{
        .limit = @sizeOf(@TypeOf(gdt)) - 1,
        .base = @intFromPtr(&gdt),
    };

    asm volatile (
        \\lgdt (%[gdtr])
        \\pushq %[kernel_code]
        \\leaq 1f(%%rip), %%rax
        \\pushq %%rax
        \\lretq
        \\1:
        \\movw %[kernel_data], %%ax
        \\movw %%ax, %%ds
        \\movw %%ax, %%es
        \\movw %%ax, %%ss
        \\movw %[tss], %%ax
        \\ltr %%ax
        :
        : [gdtr] "r" (&gdtr),
          [kernel_code] "i" (kernel_code_selector),
          [kernel_data] "i" (kernel_data_selector),
          [tss] "i" (tss_selector),
        : .{ .rax = true, .memory = true });
}
