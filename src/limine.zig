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

const FramebufferRequest = extern struct {
    id: [4]u64 = .{ 0xc7b1dd30df4c8b88, 0x0a82e883a194f07b, 0x9d5827dcd881dd75, 0xa3148604f6fab11b },
    revision: u64 = 0,
    response: ?*FramebufferResponse = null,
};

export var start_marker: [4]u64 align(8) linksection(".limine_requests_start") = .{
    0xf6b8f4b39de7d1ae, 0xfab91a6940fcb9cf, 0x785c6ed015d3e316, 0x181e920a7852b9d9,
};

export var base_revision: [3]u64 align(8) linksection(".limine_requests") = .{
    0xf9562b2d5c95a6c8, 0x6a7b384944536bdc, 4,
};

export var framebuffer_request: FramebufferRequest align(8) linksection(".limine_requests") = .{};

export var end_marker: [2]u64 align(8) linksection(".limine_requests_end") = .{
    0xadc0e0531bb10d03, 0x9572709f31764c62,
};

pub fn getFramebuffer() ?*Framebuffer {
    _ = .{ &start_marker, &end_marker };

    const revision: *const volatile u64 = &base_revision[2];

    if (revision.* != 0) {
        return null;
    }

    const response_pointer: *const volatile ?*FramebufferResponse = &framebuffer_request.response;
    const response = response_pointer.* orelse return null;

    if (response.count == 0) {
        return null;
    }

    return response.framebuffers[0];
}
