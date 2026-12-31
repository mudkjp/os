const std = @import("std");
const scheduler = @import("../multitasking/scheduler.zig");
const limine = @import("../limine.zig");

pub const page_size = 4096;

var free_pages: std.DynamicBitSetUnmanaged = .{};
var total_memory: usize = 0;

pub fn initialize() void {
    const memory_map = limine.getMemoryMap() orelse @panic("Failed to get memory map");
    const hhdm_offset = limine.getHhdmOffset() orelse @panic("Failed to get HHDM offset");

    // calculate the number of pages we need to cover all usable memory
    var page_count: usize = 0;
    var largest_region_base: usize = 0;
    var largest_region_length: usize = 0;

    for (memory_map) |entry| {
        // certain memory regions are reserved by limine/ACPI/hardware/etc
        if (entry.type != .usable) {
            continue;
        }

        const end = entry.base + entry.length;
        page_count = @max(page_count, end / page_size);

        if (entry.length > largest_region_length) {
            largest_region_base = entry.base;
            largest_region_length = entry.length;
        }
    }

    if (largest_region_length == 0) {
        @panic("Could not find a memory region for the bitmap");
    }

    // this is the virtual memory address of our bitmap
    const address = hhdm_offset + largest_region_base;
    const pointer: [*]u8 = @ptrFromInt(address);

    var buffer = std.heap.FixedBufferAllocator.init(pointer[0..largest_region_length]);
    const allocator = buffer.allocator();

    // allocate bitmap
    free_pages = std.DynamicBitSetUnmanaged.initEmpty(allocator, page_count) catch @panic("Failed to allocate bitmap");

    // initialize bitmap
    for (memory_map) |entry| {
        if (entry.type != .usable) {
            continue;
        }

        // set all the bits of the memory region pages to free
        free_pages.setRangeValue(.{
            .start = entry.base / page_size,
            .end = (entry.base + entry.length) / page_size,
        }, true);
    }

    // reserve our own bitmap memory so something can't accidentally overwrite it
    const bitmap_size = std.mem.alignForward(usize, buffer.end_index, page_size);

    free_pages.setRangeValue(.{
        .start = largest_region_base / page_size,
        .end = (largest_region_base + bitmap_size) / page_size,
    }, false);

    // set total memory, note this returns set bits not total bits (use .capacity() for that)
    total_memory = free_pages.count() * page_size;
}

pub fn allocatePage() error{OutOfMemory}!usize {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();
    const page = free_pages.toggleFirstSet() orelse return error.OutOfMemory;
    return page * page_size;
}

pub fn freePage(address: usize) void {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();
    free_pages.set(address / page_size);
}

pub fn getTotalMemory() usize {
    return total_memory;
}

pub fn getFreeMemory() usize {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();
    return free_pages.count() * page_size;
}

pub fn getUsedMemory() usize {
    return getTotalMemory() - getFreeMemory();
}
