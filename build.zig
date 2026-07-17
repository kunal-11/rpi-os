const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.resolveTargetQuery(.{
        .cpu_arch = .aarch64,
        .os_tag = .freestanding,
        .abi = .none,
        .cpu_model = .{ .explicit = &std.Target.aarch64.cpu.cortex_a72 },
    });

    const optmize = b.standardOptimizeOption(.{});

    const exe = b.addExecutable(.{
        .name = "kernel",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optmize,
        }),
        .use_llvm = true,
    });

    exe.setLinkerScript(b.path("linker.ld"));
    exe.entry = .{ .symbol_name = "_start" };

    b.installArtifact(exe);

    const qemu = b.addSystemCommand(&.{
        "qemu-system-aarch64",
        "-M",
        "raspi4b",
        "-cpu",
        "cortex-a72",
        "-kernel",
    });
    qemu.addArtifactArg(exe);
    qemu.addArgs(&.{ "-display", "none", "-s", "-S" });

    const run_step = b.step("run", "run under qemu");
    run_step.dependOn(&qemu.step);
}
