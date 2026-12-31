// first-fit free list allocator
const std = @import("std");
const pmm = @import("pmm.zig");
const vmm = @import("vmm.zig");
const scheduler = @import("../multitasking/scheduler.zig");

const Node = struct {
    // size of the free block, including metadata
    size: usize,
    // pointer to the next free block
    next_node: ?*Node,

    fn mergeWithNext(self: *Node) void {
        const next_node = self.next_node orelse return;

        // if the next node begins exactly where this node ends, we can merge
        if (@intFromPtr(self) + self.size == @intFromPtr(next_node)) {
            self.size += next_node.size;
            self.next_node = next_node.next_node;
            // there's no need to destroy the old node, it will become part of the free memory
        }
    }
};

// 2 GiB of kernel heap
const heap_start: usize = 0xFFFF_FFFF_0000_0000;
const heap_end: usize = 0xFFFF_FFFF_8000_0000;

// we are using free blocks to store metadata, so we should restrict allocations to be at least 16 bytes
const minimum_allocation_size: usize = @sizeOf(Node);

var head: ?*Node = null;
var heap_top: usize = heap_start;

fn insertFreeBlock(address: usize, size: usize) void {
    var previous_node: ?*Node = null;
    var current_node = head;

    while (current_node) |node| {
        if (@intFromPtr(node) > address) {
            break;
        }

        previous_node = node;
        current_node = node.next_node;
    }

    // create the new node inside the free memory
    const new_node: *Node = @ptrFromInt(address);

    new_node.* = .{
        .size = size,
        .next_node = current_node,
    };

    // link the previous node
    if (previous_node) |previous| {
        previous.next_node = new_node;
    } else {
        // there wasn't a previous node, just set this as the head
        head = new_node;
    }

    // merge adjacent free blocks
    // memory layout: [256] -> [256] -> [256]
    new_node.mergeWithNext();
    // memory layout: [256] -> [512]

    if (previous_node) |previous| {
        previous.mergeWithNext();
        // memory layout: [768]
    }
}

fn grow() !void {
    if (heap_top >= heap_end) {
        return error.OutOfMemory;
    }

    // allocate a page
    const physical_address = try pmm.allocatePage();
    errdefer pmm.freePage(physical_address);

    try vmm.mapPage(heap_top, physical_address, .{
        .writable = true,
        // this is the kernel heap!
        .user_accessible = false,
        // don't execute untrusted code from it
        .executable = false,
    });

    // make new memory available for allocations
    insertFreeBlock(heap_top, pmm.page_size);
    heap_top += pmm.page_size;
}

fn getAllocationSize(requested_size: usize) usize {
    return std.mem.alignForward(usize, @max(requested_size, minimum_allocation_size), minimum_allocation_size);
}

// allocate and free function signatures must match std.mem.Allocator vtable
fn allocate(_: *anyopaque, length: usize, alignment: std.mem.Alignment, _: usize) ?[*]u8 {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();

    const capacity = heap_end - heap_start;

    if (length > capacity or alignment.toByteUnits() > capacity) {
        return null;
    }

    const size = getAllocationSize(length);
    const required_alignment = @max(alignment.toByteUnits(), minimum_allocation_size);

    while (true) {
        var previous_node: ?*Node = null;
        var current_node = head;

        // walk the list and take the first block that is big enough
        while (current_node) |node| {
            const address = @intFromPtr(node);
            const aligned_address = std.mem.alignForward(usize, address, required_alignment);
            const padding = aligned_address - address;

            if (node.size >= padding + size) {
                // this block is suitable
                const remaining = node.size - padding - size;

                if (previous_node) |previous| {
                    previous.next_node = node.next_node;
                } else {
                    head = node.next_node;
                }

                // reclaim unused memory
                if (padding > 0) insertFreeBlock(address, padding);
                if (remaining > 0) insertFreeBlock(aligned_address + size, remaining);

                // return allocation
                return @ptrFromInt(aligned_address);
            }

            previous_node = node;
            current_node = node.next_node;
        }

        // there's no suitable block, so just grow the heap
        grow() catch return null;
    }
}

fn free(_: *anyopaque, memory: []u8, _: std.mem.Alignment, _: usize) void {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();
    insertFreeBlock(@intFromPtr(memory.ptr), getAllocationSize(memory.len));
}

pub fn initialize() void {
    // start with just one 4 KiB page
    grow() catch @panic("Failed to initialize kernel heap");
}

pub fn allocator() std.mem.Allocator {
    return .{
        // this would be a pointer to allocator struct but we don't have one
        .ptr = undefined,
        .vtable = &.{
            .alloc = allocate,
            .resize = std.mem.Allocator.noResize,
            .remap = std.mem.Allocator.noRemap,
            .free = free,
        },
    };
}
