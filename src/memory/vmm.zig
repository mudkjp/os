const pmm = @import("pmm.zig");
const limine = @import("../limine.zig");
const scheduler = @import("../multitasking/scheduler.zig");

var hhdm_offset: usize = undefined;
var root_table: *PageTable = undefined;

const VirtualAddress = packed struct(u64) {
    offset: u12,
    pt: u9,
    pd: u9,
    pdpt: u9,
    pml4: u9,
    upper: u16,
};

// https://wiki.osdev.org/User:Foliagecanine/Paging_in_Long_Mode#Page_Tables_and_Entries
const PageTableEntry = packed struct(u64) {
    present: bool = false,
    writable: bool = false,
    user_accessible: bool = false,
    write_through: bool = false,
    cache_disable: bool = false,
    accessed: bool = false,
    dirty: bool = false,
    huge_or_pat: bool = false,
    global: bool = false,
    available_1: u3 = 0,
    frame: u40 = 0,
    available_2: u11 = 0,
    no_execute: bool = false,

    fn getAddress(self: *const PageTableEntry) usize {
        return @as(usize, self.frame) << 12;
    }

    fn createTable(self: *PageTableEntry) !*PageTable {
        const physical_address = try pmm.allocatePage();
        const table: *PageTable = @ptrFromInt(hhdm_offset + physical_address);

        // initialize page table entries
        // in our struct all values default to zero so this works
        table.* = @splat(.{});

        // link the new table to this entry
        self.* = .{
            .present = true,
            .writable = true,
            .user_accessible = true,
            .frame = @intCast(physical_address >> 12),
        };

        return table;
    }

    fn getTable(self: *const PageTableEntry) *PageTable {
        return @ptrFromInt(hhdm_offset + self.getAddress());
    }

    fn getOrCreateTable(self: *PageTableEntry, flags: PageFlags) !*PageTable {
        if (!self.present) {
            return self.createTable();
        }

        // each entry can map a bunch of small pages, or one big page directly:
        // * PDPT entry: 1 GiB page or pointer to 512 PD entries
        // * PD entry: 2 MiB page or pointer to 512 PT entries
        // * PT entry: 4 KiB page
        // since they are mutually exclusive, we must throw if someone tries to create a child of a huge page
        if (self.huge_or_pat) {
            return error.HugePageConflict;
        }

        // children tables will respect the permissions of their parents
        // if someone wants to create a child table with conflicting permissions, we should throw
        if (flags.writable and !self.writable) return error.PermissionConflict;
        if (flags.user_accessible and !self.user_accessible) return error.PermissionConflict;
        if (flags.executable and self.no_execute) return error.PermissionConflict;

        return self.getTable();
    }
};

// 512 * u64 = 4096 bytes
const PageTable = [512]PageTableEntry;

pub const PageFlags = struct {
    writable: bool,
    user_accessible: bool,
    executable: bool,
};

// CR3 register contains the address of our root page table (set up by limine) as well as some other stuff
fn readCr3() usize {
    return asm volatile ("mov %%cr3, %[result]"
        : [result] "=r" (-> usize),
    );
}

// the CPU has a cache for translating virtual addresses, but we might have unmapped the page by the time the cpu accesses it!
// https://en.wikipedia.org/wiki/Translation_lookaside_buffer
// we can use x86_64 "invalidate page" instruction to fix this
fn invalidatePage(virtual_address: usize) void {
    asm volatile ("invlpg (%[address])"
        :
        : [address] "r" (virtual_address),
        : .{ .memory = true });
}

pub fn initialize() void {
    hhdm_offset = limine.getHhdmOffset() orelse @panic("Failed to get HHDM offset");
    const address = readCr3() & 0x000F_FFFF_FFFF_F000;
    root_table = @ptrFromInt(hhdm_offset + address);
}

// four-level paging uses only 48 bits of the address
// therefore unused bits 48-63 must be copies of bit 47
// reject any address that doesn't follow this rule
// https://wiki.osdev.org/Memory_Architecture#Canonical_addresses_on_x86-64
fn isCanonicalAddress(virtual_address: usize) bool {
    const upper_bits = virtual_address >> 47;
    return upper_bits == 0 or upper_bits == 0x1FFFF;
}

// convert virtual address to physical
pub fn translatePage(virtual_address: usize) ?usize {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();

    const address: VirtualAddress = @bitCast(virtual_address);

    if (!isCanonicalAddress(virtual_address)) {
        return null;
    }

    // walk the page tables
    const pml4_entry = root_table[address.pml4];
    if (!pml4_entry.present) return null;

    const pdpt = pml4_entry.getTable();
    const pdpt_entry = pdpt[address.pdpt];
    if (!pdpt_entry.present) return null;

    // handle 1 GiB pages
    if (pdpt_entry.huge_or_pat) {
        const mask: usize = (1 << 30) - 1;
        return (pdpt_entry.getAddress() & ~mask) + (virtual_address & mask);
    }

    const pd = pdpt_entry.getTable();
    const pd_entry = pd[address.pd];
    if (!pd_entry.present) return null;

    // handle 2 MiB pages
    if (pd_entry.huge_or_pat) {
        const mask: usize = (1 << 21) - 1;
        return (pd_entry.getAddress() & ~mask) + (virtual_address & mask);
    }

    const pt = pd_entry.getTable();
    const pt_entry = pt[address.pt];
    if (!pt_entry.present) return null;

    return pt_entry.getAddress() + address.offset;
}

// make a virtual address point to physical
pub fn mapPage(virtual_address: usize, physical_address: usize, flags: PageFlags) !void {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();

    if (!isCanonicalAddress(virtual_address)) {
        return error.NotCanonical;
    }

    if (physical_address >> 52 != 0) {
        return error.InvalidPhysicalAddress;
    }

    // both addresses must be aligned with page boundaries
    if (virtual_address % pmm.page_size != 0 or physical_address % pmm.page_size != 0) {
        return error.UnalignedAddress;
    }

    // walk the page tables creating them along the way
    const address: VirtualAddress = @bitCast(virtual_address);
    const pdpt = try root_table[address.pml4].getOrCreateTable(flags);
    const pd = try pdpt[address.pdpt].getOrCreateTable(flags);
    const pt = try pd[address.pd].getOrCreateTable(flags);
    const entry = &pt[address.pt];

    // create the mapping, throw if it already exists
    if (entry.present) {
        return error.AlreadyMapped;
    }

    entry.* = .{
        .present = true,
        .writable = flags.writable,
        .user_accessible = flags.user_accessible,
        .no_execute = !flags.executable,
        .frame = @intCast(physical_address >> 12),
    };
}

// returns the physical address it was pointed to
pub fn unmapPage(virtual_address: usize) !?usize {
    scheduler.disablePreemption();
    defer scheduler.enablePreemption();

    if (!isCanonicalAddress(virtual_address)) {
        return error.NotCanonical;
    }

    // address must be aligned with page boundaries
    if (virtual_address % pmm.page_size != 0) {
        return error.UnalignedAddress;
    }

    const address: VirtualAddress = @bitCast(virtual_address);

    // walk the page tables
    const pml4_entry = root_table[address.pml4];
    if (!pml4_entry.present) return null;

    const pdpt = pml4_entry.getTable();
    const pdpt_entry = pdpt[address.pdpt];
    if (!pdpt_entry.present) return null;
    if (pdpt_entry.huge_or_pat) return error.HugePageConflict;

    const pd = pdpt_entry.getTable();
    const pd_entry = pd[address.pd];
    if (!pd_entry.present) return null;
    if (pd_entry.huge_or_pat) return error.HugePageConflict;

    const pt = pd_entry.getTable();
    const entry = &pt[address.pt];
    if (!entry.present) return null;

    // unmap the page, invalidate its cache entry, and return its physical address
    const physical_address = entry.getAddress();
    entry.* = .{};
    invalidatePage(virtual_address);
    return physical_address;
}
