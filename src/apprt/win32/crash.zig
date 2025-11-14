//! Windows crash reporting and minidump generation
//! Uses Windows debugging APIs to generate crash dumps on unhandled exceptions

const std = @import("std");
const c = @import("c.zig");
const logging = @import("logging.zig");
const Allocator = std.mem.Allocator;

const log = std.log.scoped(.win32_crash);

/// Crash dump configuration
pub const CrashConfig = struct {
    /// Directory to store crash dumps
    dump_dir: []const u8,
    /// Type of minidump to generate
    dump_type: MiniDumpType = .normal,
    /// Whether to include full memory in dumps
    include_full_memory: bool = false,
};

/// Minidump types
pub const MiniDumpType = enum {
    /// Normal dump with essential information
    normal,
    /// Dump with data segments
    with_data_segs,
    /// Full memory dump
    full_memory,
    /// Dump with handle information
    with_handles,

    fn toWindowsType(self: MiniDumpType) c.MINIDUMP_TYPE {
        return switch (self) {
            .normal => c.MiniDumpNormal,
            .with_data_segs => c.MiniDumpWithDataSegs,
            .full_memory => c.MiniDumpWithFullMemory,
            .with_handles => c.MiniDumpWithHandleData,
        };
    }
};

/// Get the default crash dump directory
/// Returns %LOCALAPPDATA%\ghostty\crashes
pub fn getDefaultCrashDir(allocator: Allocator) ![]u8 {
    const local_appdata = std.process.getEnvVarOwned(allocator, "LOCALAPPDATA") catch |err| {
        log.warn("Failed to get LOCALAPPDATA: {}", .{err});
        const user_profile = try std.process.getEnvVarOwned(allocator, "USERPROFILE");
        defer allocator.free(user_profile);
        return std.fs.path.join(allocator, &.{ user_profile, "AppData", "Local", "ghostty", "crashes" });
    };
    defer allocator.free(local_appdata);

    return std.fs.path.join(allocator, &.{ local_appdata, "ghostty", "crashes" });
}

/// Ensure crash dump directory exists
pub fn ensureCrashDir(crash_dir: []const u8) !void {
    std.fs.cwd().makePath(crash_dir) catch |err| switch (err) {
        error.PathAlreadyExists => {},
        else => return err,
    };
}

/// Generate a crash dump file name with timestamp
fn generateDumpFileName(allocator: Allocator) ![]u8 {
    const timestamp = std.time.timestamp();
    return std.fmt.allocPrint(allocator, "ghostty_crash_{d}.dmp", .{timestamp});
}

/// Exception information for crash reports
pub const ExceptionInfo = struct {
    exception_code: u32,
    exception_address: usize,
    thread_id: u32,
    process_id: u32,

    pub fn format(
        self: ExceptionInfo,
        comptime fmt: []const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;
        try writer.print(
            \\Exception Code: 0x{X:0>8}
            \\Exception Address: 0x{X:0>16}
            \\Thread ID: {d}
            \\Process ID: {d}
        , .{
            self.exception_code,
            self.exception_address,
            self.thread_id,
            self.process_id,
        });
    }
};

/// Extract exception information from EXCEPTION_POINTERS
fn extractExceptionInfo(exception_ptrs: *c.EXCEPTION_POINTERS) ExceptionInfo {
    return ExceptionInfo{
        .exception_code = exception_ptrs.ExceptionRecord.*.ExceptionCode,
        .exception_address = @intFromPtr(exception_ptrs.ExceptionRecord.*.ExceptionAddress),
        .thread_id = c.GetCurrentThreadId(),
        .process_id = c.GetCurrentProcessId(),
    };
}

/// Generate a minidump for the current process
pub fn generateMiniDump(
    allocator: Allocator,
    config: CrashConfig,
    exception_ptrs: ?*c.EXCEPTION_POINTERS,
) ![]u8 {
    // Ensure crash directory exists
    try ensureCrashDir(config.dump_dir);

    // Generate dump file name
    const dump_filename = try generateDumpFileName(allocator);
    defer allocator.free(dump_filename);

    const dump_path = try std.fs.path.join(allocator, &.{ config.dump_dir, dump_filename });
    errdefer allocator.free(dump_path);

    // Convert path to UTF-16 for Windows API
    var path_buf: [std.fs.max_path_bytes]u16 = undefined;
    const path_len = try std.unicode.utf8ToUtf16Le(&path_buf, dump_path);
    path_buf[path_len] = 0; // Null terminate

    // Create the dump file
    const file_handle = c.CreateFileW(
        &path_buf,
        c.GENERIC_WRITE,
        0, // No sharing
        null, // Default security
        c.CREATE_ALWAYS,
        c.FILE_ATTRIBUTE_NORMAL,
        null,
    );

    if (file_handle == c.INVALID_HANDLE_VALUE) {
        log.err("Failed to create crash dump file: {s}", .{dump_path});
        return error.FailedToCreateDumpFile;
    }
    defer _ = c.CloseHandle(file_handle);

    // Prepare exception information
    var exception_param: c.MINIDUMP_EXCEPTION_INFORMATION = undefined;
    var exception_param_ptr: ?*c.MINIDUMP_EXCEPTION_INFORMATION = null;

    if (exception_ptrs) |ptrs| {
        exception_param = .{
            .ThreadId = c.GetCurrentThreadId(),
            .ExceptionPointers = ptrs,
            .ClientPointers = c.FALSE,
        };
        exception_param_ptr = &exception_param;
    }

    // Determine dump type
    var dump_type = config.dump_type.toWindowsType();
    if (config.include_full_memory) {
        dump_type |= c.MiniDumpWithFullMemory;
    }

    // Write the minidump
    const result = c.MiniDumpWriteDump(
        c.GetCurrentProcess(),
        c.GetCurrentProcessId(),
        file_handle,
        dump_type,
        exception_param_ptr,
        null, // User stream parameter
        null, // Callback parameter
    );

    if (result == 0) {
        log.err("MiniDumpWriteDump failed", .{});
        return error.FailedToWriteDump;
    }

    log.info("Crash dump written to: {s}", .{dump_path});
    return dump_path;
}

/// Top-level exception filter for unhandled exceptions
fn unhandledExceptionFilter(exception_info: *c.EXCEPTION_POINTERS) callconv(.C) c.LONG {
    const allocator = std.heap.page_allocator;

    // Log exception information
    const exc_info = extractExceptionInfo(exception_info);
    log.err("Unhandled exception:\n{}", .{exc_info});

    // Get crash directory
    const crash_dir = getDefaultCrashDir(allocator) catch {
        log.err("Failed to get crash directory", .{});
        return c.EXCEPTION_CONTINUE_SEARCH;
    };
    defer allocator.free(crash_dir);

    // Generate crash dump
    const config = CrashConfig{
        .dump_dir = crash_dir,
        .dump_type = .with_data_segs,
        .include_full_memory = false,
    };

    const dump_path = generateMiniDump(allocator, config, exception_info) catch |err| {
        log.err("Failed to generate crash dump: {}", .{err});
        return c.EXCEPTION_CONTINUE_SEARCH;
    };
    defer allocator.free(dump_path);

    // Write system information to a text file
    const info_filename = std.fmt.allocPrint(allocator, "{s}.txt", .{dump_path[0 .. dump_path.len - 4]}) catch {
        return c.EXCEPTION_CONTINUE_SEARCH;
    };
    defer allocator.free(info_filename);

    const info_file = std.fs.cwd().createFile(info_filename, .{}) catch {
        return c.EXCEPTION_CONTINUE_SEARCH;
    };
    defer info_file.close();

    // Write exception and system info
    info_file.writer().print("=== Crash Report ===\n\n", .{}) catch {};
    info_file.writer().print("{}\n\n", .{exc_info}) catch {};
    logging.writeSystemInfoToFile(allocator, info_file) catch {};

    log.info("Crash information written to: {s}", .{info_filename});

    // Continue searching for other exception handlers
    return c.EXCEPTION_CONTINUE_SEARCH;
}

/// Install the unhandled exception filter
pub fn installExceptionHandler() !void {
    const previous = c.SetUnhandledExceptionFilter(unhandledExceptionFilter);
    if (previous == null) {
        log.warn("No previous exception filter was installed", .{});
    }
    log.info("Crash handler installed", .{});
}

/// Remove the exception handler
pub fn removeExceptionHandler() void {
    _ = c.SetUnhandledExceptionFilter(null);
    log.info("Crash handler removed", .{});
}

test "getDefaultCrashDir" {
    const allocator = std.testing.allocator;
    const crash_dir = try getDefaultCrashDir(allocator);
    defer allocator.free(crash_dir);

    try std.testing.expect(std.mem.indexOf(u8, crash_dir, "ghostty") != null);
    try std.testing.expect(std.mem.indexOf(u8, crash_dir, "crashes") != null);
}
