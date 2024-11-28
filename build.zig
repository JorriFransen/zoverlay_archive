const std = @import("std");
const InstallDir = std.Build.InstallDir;

// Although this function looks imperative, note that its job is to
// declaratively construct a build graph that will be executed by an external
// runner.
pub fn build(b: *std.Build) void {
    // Standard target options allows the person running `zig build` to choose
    // what target to build for. Here we do not override the defaults, which
    // means any target is allowed, and the default is native. Other options
    // for restricting supported target set are available.
    // const target = b.standardTargetOptions(.{});
    const target = b.resolveTargetQuery(.{ .os_tag = .windows, .cpu_arch = .x86_64 });

    // Standard optimization options allow the person running `zig build` to select
    // between Debug, ReleaseSafe, ReleaseFast, and ReleaseSmall. Here we do not
    // set a preferred release mode, allowing the user to decide how to optimize.
    const optimize = b.standardOptimizeOption(.{});

    const exe = b.addExecutable(.{
        .name = "zoverlay",
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .win32_manifest = b.path("src/windows/zoverlay.manifest"),
    });

    exe.subsystem = .Windows;

    exe.mingw_unicode_entry_point = true;

    exe.linkSystemLibrary("gdi32");
    // exe.linkSystemLibrary("uuid");
    // exe.linkSystemLibrary("winspool");
    // exe.linkSystemLibrary("comdlg32");
    // exe.linkSystemLibrary("advapi32");
    exe.linkSystemLibrary("user32");
    // exe.linkSystemLibrary("ole32");
    exe.linkSystemLibrary("shell32");
    exe.linkSystemLibrary("comctl32");
    exe.linkSystemLibrary("opengl32");
    exe.linkSystemLibrary("kernel32");

    const windows_include_path = b.path("src/windows/");
    exe.addIncludePath(windows_include_path);

    add_stb(b, exe);

    exe.addWin32ResourceFile(.{
        .file = b.path("src/windows/zoverlay.rc"),
        .include_paths = &.{windows_include_path},
    });

    // This *creates* a Run step in the build graph, to be executed when another
    // step is evaluated that depends on it. The next line below will establish
    // such a dependency.
    const run_cmd = b.addRunArtifact(exe);

    // By making the run step depend on the install step, it will be run from the
    // installation directory rather than directly from within the cache directory.
    // This is not necessary, however, if the application depends on other installed
    // files, this ensures they will be present and in the expected location.
    run_cmd.step.dependOn(b.getInstallStep());

    // This allows the user to pass arguments to the application in the build
    // command itself, like this: `zig build run -- arg1 arg2 etc`
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    // This creates a build step. It will be visible in the `zig build --help` menu,
    // and can be selected like this: `zig build run`
    // This will evaluate the `run` step rather than the default, which is "install".
    const run_step = b.step("run", "Run the app");
    run_step.dependOn(&run_cmd.step);

    const exe_unit_tests = b.addTest(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });

    exe_unit_tests.addIncludePath(windows_include_path);
    add_stb(b, exe_unit_tests);

    const run_exe_unit_tests = b.addRunArtifact(exe_unit_tests);

    // Similar to creating the run step earlier, this exposes a `test` step to
    // the `zig build --help` menu, providing a way for the user to request
    // running the unit tests.
    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_exe_unit_tests.step);

    const install_dir = InstallDir{ .custom = switch (optimize) {
        .Debug => "debug",
        else => "release",
    } };
    const exe_install_artifact = b.addInstallArtifact(exe, .{ .dest_dir = .{ .override = install_dir } });

    if (optimize != .Debug) {
        const inno_setup_run_cmd = b.addSystemCommand(&.{"iscc"});
        inno_setup_run_cmd.addArg("/Q");
        inno_setup_run_cmd.addFileArg(b.path("installer.iss"));

        inno_setup_run_cmd.step.dependOn(&exe_install_artifact.step);

        var installer_step = b.step("installer", "Build installer");
        installer_step.dependOn(&inno_setup_run_cmd.step);
    }

    b.getInstallStep().dependOn(&exe_install_artifact.step);
}

fn add_stb(b: *std.Build, step: *std.Build.Step.Compile) void {
    step.addIncludePath(b.path("src/stb"));
    step.addCSourceFile(.{ .file = b.path("src/stb/stb.c") });
}
