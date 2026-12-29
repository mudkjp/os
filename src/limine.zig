export var start_marker: [4]u64 align(8) linksection(".limine_requests_start") = .{
    0xf6b8f4b39de7d1ae, 0xfab91a6940fcb9cf, 0x785c6ed015d3e316, 0x181e920a7852b9d9,
};

export var base_revision: [3]u64 align(8) linksection(".limine_requests") = .{
    0xf9562b2d5c95a6c8, 0x6a7b384944536bdc, 4,
};

export var end_marker: [2]u64 align(8) linksection(".limine_requests_end") = .{
    0xadc0e0531bb10d03, 0x9572709f31764c62,
};

fn LimineRequest(comptime LimineResponse: type, comptime magic_number: [2]u64) type {
    return extern struct {
        id: [4]u64 = .{
            0xc7b1dd30df4c8b88, 0x0a82e883a194f07b,
            magic_number[0],    magic_number[1],
        },

        revision: u64 = 0,
        response: ?*LimineResponse = null,

        fn getResponse(self: *const volatile @This()) ?*LimineResponse {
            _ = .{ &start_marker, &end_marker };
            const revision: *const volatile u64 = &base_revision[2];
            if (revision.* != 0) return null;
            return self.response;
        }
    };
}

// Framebuffer

pub const Framebuffer = extern struct {
    address: [*]volatile u32,
    width: u64,
    height: u64,
    pitch: u64,

    pub fn setPixel(self: *const Framebuffer, x: usize, y: usize, color: u32) void {
        if (x >= self.width or y >= self.height) {
            return;
        }

        const stride: usize = self.pitch / 4;
        self.address[y * stride + x] = color;
    }
};

const FramebufferResponse = extern struct {
    revision: u64,
    count: u64,
    framebuffers: [*]*Framebuffer,
};

const FramebufferRequest = LimineRequest(FramebufferResponse, .{
    0x9d5827dcd881dd75, 0xa3148604f6fab11b,
});

export var framebuffer_request: FramebufferRequest align(8) linksection(".limine_requests") = .{};

pub fn getFramebuffer() ?*Framebuffer {
    const response = framebuffer_request.getResponse() orelse return null;
    if (response.count == 0) return null;
    return response.framebuffers[0];
}

// Memory stuff

pub const MemoryMapEntryType = enum(u64) {
    usable = 0,
    reserved = 1,
    acpi_reclaimable = 2,
    acpi_nvs = 3,
    bad_memory = 4,
    bootloader_reclaimable = 5,
    executable_and_modules = 6,
    framebuffer = 7,
    reserved_mapped = 8,
    _,
};

pub const MemoryMapEntry = extern struct {
    base: u64,
    length: u64,
    type: MemoryMapEntryType,
};

const MemoryMapResponse = extern struct {
    revision: u64,
    entry_count: u64,
    entries: [*]*MemoryMapEntry,
};

const MemoryMapRequest = LimineRequest(MemoryMapResponse, .{
    0x67cf3d9d378a806f, 0xe304acdfc50c3c62,
});

export var memory_map_request: MemoryMapRequest align(8) linksection(".limine_requests") = .{};

pub fn getMemoryMap() ?[]*MemoryMapEntry {
    const response = memory_map_request.getResponse() orelse return null;
    return response.entries[0..response.entry_count];
}

const HhdmResponse = extern struct {
    revision: u64,
    offset: u64,
};

const HhdmRequest = LimineRequest(HhdmResponse, .{
    0x48dcf1cb8ad2b852, 0x63984e959a98244b,
});

export var hhdm_request: HhdmRequest align(8) linksection(".limine_requests") = .{};

pub fn getHhdmOffset() ?usize {
    const response = hhdm_request.getResponse() orelse return null;
    return response.offset;
}
