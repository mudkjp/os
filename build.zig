const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.resolveTargetQuery(.{
        .cpu_arch = .x86_64,
        .os_tag = .freestanding,
        .abi = .none,
        .cpu_features_sub = std.Target.x86.featureSet(&.{ .mmx, .sse, .sse2, .avx, .avx2 }),
        .cpu_features_add = std.Target.x86.featureSet(&.{.soft_float}),
    });

    const kernel = b.addExecutable(.{
        .name = "kernel",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = b.standardOptimizeOption(.{}),
            .code_model = .kernel,
            .red_zone = false,
        }),
        .use_llvm = true,
        .use_lld = true,
    });

    kernel.setLinkerScript(b.path("linker.ld"));
    b.installArtifact(kernel);

    const limine = b.dependency("limine", .{});

    const copy = b.addUpdateSourceFiles();
    copy.addCopyFileToSource(kernel.getEmittedBin(), "disk/boot/kernel");
    copy.addCopyFileToSource(limine.path("BOOTX64.EFI"), "disk/EFI/BOOT/BOOTX64.EFI");
    copy.addCopyFileToSource(b.path("limine.conf"), "disk/boot/limine/limine.conf");

    const qemu = b.addSystemCommand(&.{
        "qemu-system-x86_64",
        "-bios",
        "/usr/share/OVMF/OVMF_CODE.fd",
        "-drive",
        "format=raw,file=fat:rw:disk",
        "-m",
        "256M",
        "-rtc",
        "base=localtime",
        "-debugcon",
        "stdio",
    });

    qemu.step.dependOn(&copy.step);

    const run_step = b.step("run", "Build and run in QEMU");
    run_step.dependOn(&qemu.step);
}
