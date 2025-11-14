// Minimal Windows Build Script for Ghostty
// This bypasses problematic dependencies to get a working Windows build
// while we wait for dependencies to update for Zig 0.16.0+

const std = @import("std");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Ensure we're building for Windows
    if (target.result.os.tag != .windows) {
        std.log.err("This build script is for Windows only. Use regular build.zig for other platforms.", .{});
        return error.UnsupportedPlatform;
    }

    const exe = b.addExecutable(.{
        .name = "ghostty",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });

    // Windows system libraries
    exe.linkSystemLibrary("kernel32");
    exe.linkSystemLibrary("user32");
    exe.linkSystemLibrary("gdi32");
    exe.linkSystemLibrary("dwmapi");
    exe.linkSystemLibrary("d3d11");
    exe.linkSystemLibrary("dxgi");
    exe.linkSystemLibrary("dwrite");
    exe.linkSystemLibrary("d2d1");
    exe.linkSystemLibrary("ole32");
    exe.linkSystemLibrary("shell32");
    exe.linkSystemLibrary("advapi32");
    exe.linkLibC();

    // Build options
    const options = b.addOptions();
    options.addOption([]const u8, "version", "1.3.0-dev-minimal");
    options.addOption(bool, "minimal_build", true);
    exe.root_module.addOptions("build_options", options);

    // Install the executable
    b.installArtifact(exe);

    // Run step
    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_step = b.step("run", "Run Ghostty (minimal Windows build)");
    run_step.dependOn(&run_cmd.step);

    // Test step (basic compilation test)
    const test_step = b.step("test", "Run basic compilation tests");
    test_step.dependOn(b.getInstallStep());
}
