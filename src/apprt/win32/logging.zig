//! Windows-specific logging utilities
//! Handles log file paths, Windows Event Log integration, and system information logging

const std = @import("std");
const builtin = @import("builtin");
const c = @import("c.zig");
const Allocator = std.mem.Allocator;

const log = std.log.scoped(.win32_logging);

/// Windows log file configuration
pub const LogConfig = struct {
    /// Base directory for log files (%LOCALAPPDATA%\ghostty\logs)
    log_dir: []const u8,
    /// Maximum log file size before rotation (default: 10MB)
    max_file_size: usize = 10 * 1024 * 1024,
    /// Number of rotated log files to keep
    max_rotations: u32 = 5,
};

/// Get the default log directory path for Windows
/// Returns %LOCALAPPDATA%\ghostty\logs
pub fn getDefaultLogDir(allocator: Allocator) ![]u8 {
    // Get LOCALAPPDATA environment variable
    const local_appdata = std.process.getEnvVarOwned(allocator, "LOCALAPPDATA") catch |err| {
        log.warn("Failed to get LOCALAPPDATA: {}", .{err});
        // Fallback to %USERPROFILE%\AppData\Local
        const user_profile = try std.process.getEnvVarOwned(allocator, "USERPROFILE");
        defer allocator.free(user_profile);
        return std.fs.path.join(allocator, &.{ user_profile, "AppData", "Local", "ghostty", "logs" });
    };
    defer allocator.free(local_appdata);

    return std.fs.path.join(allocator, &.{ local_appdata, "ghostty", "logs" });
}

/// Ensure log directory exists
pub fn ensureLogDir(log_dir: []const u8) !void {
    std.fs.cwd().makePath(log_dir) catch |err| switch (err) {
        error.PathAlreadyExists => {}, // Directory already exists, that's fine
        else => return err,
    };
}

/// Windows version information
pub const WindowsVersion = struct {
    major: u32,
    minor: u32,
    build: u32,
    product_name: []const u8,

    pub fn format(
        self: WindowsVersion,
        comptime fmt: []const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;
        try writer.print("{s} {d}.{d}.{d}", .{ self.product_name, self.major, self.minor, self.build });
    }
};

/// Get Windows version information
pub fn getWindowsVersion(allocator: Allocator) !WindowsVersion {
    var version_info: c.OSVERSIONINFOEXW = undefined;
    version_info.dwOSVersionInfoSize = @sizeOf(c.OSVERSIONINFOEXW);

    // RtlGetVersion is the recommended way to get version info
    const ntdll = c.GetModuleHandleW(std.unicode.utf8ToUtf16LeStringLiteral("ntdll.dll"));
    if (ntdll) |dll| {
        const RtlGetVersion = @as(?*const fn (*c.OSVERSIONINFOEXW) callconv(.C) c.NTSTATUS, @ptrCast(c.GetProcAddress(dll, "RtlGetVersion")));
        if (RtlGetVersion) |func| {
            const status = func(&version_info);
            if (status == 0) { // STATUS_SUCCESS
                const product_name = try getProductName(allocator, version_info.dwMajorVersion, version_info.dwMinorVersion, version_info.dwBuildNumber);
                return WindowsVersion{
                    .major = version_info.dwMajorVersion,
                    .minor = version_info.dwMinorVersion,
                    .build = version_info.dwBuildNumber,
                    .product_name = product_name,
                };
            }
        }
    }

    // Fallback: use GetVersionEx (deprecated but works)
    if (c.GetVersionExW(@ptrCast(&version_info)) != 0) {
        const product_name = try getProductName(allocator, version_info.dwMajorVersion, version_info.dwMinorVersion, version_info.dwBuildNumber);
        return WindowsVersion{
            .major = version_info.dwMajorVersion,
            .minor = version_info.dwMinorVersion,
            .build = version_info.dwBuildNumber,
            .product_name = product_name,
        };
    }

    return error.FailedToGetVersion;
}

fn getProductName(allocator: Allocator, major: u32, minor: u32, build: u32) ![]const u8 {
    _ = build;
    
    // Determine Windows version name
    if (major == 10 and minor == 0) {
        // Windows 10 or 11 (distinguished by build number)
        // Build 22000+ is Windows 11
        return allocator.dupe(u8, "Windows 10/11");
    } else if (major == 6 and minor == 3) {
        return allocator.dupe(u8, "Windows 8.1");
    } else if (major == 6 and minor == 2) {
        return allocator.dupe(u8, "Windows 8");
    } else if (major == 6 and minor == 1) {
        return allocator.dupe(u8, "Windows 7");
    } else {
        return std.fmt.allocPrint(allocator, "Windows {d}.{d}", .{ major, minor });
    }
}

/// System information for logging
pub const SystemInfo = struct {
    windows_version: WindowsVersion,
    processor_architecture: []const u8,
    processor_count: u32,
    page_size: usize,
    total_memory_mb: u64,

    pub fn deinit(self: *SystemInfo, allocator: Allocator) void {
        allocator.free(self.windows_version.product_name);
        allocator.free(self.processor_architecture);
    }

    pub fn format(
        self: SystemInfo,
        comptime fmt: []const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;
        try writer.print(
            \\OS: {}
            \\Architecture: {s}
            \\Processors: {d}
            \\Page Size: {d} bytes
            \\Total Memory: {d} MB
        , .{
            self.windows_version,
            self.processor_architecture,
            self.processor_count,
            self.page_size,
            self.total_memory_mb,
        });
    }
};

/// Get system information for logging
pub fn getSystemInfo(allocator: Allocator) !SystemInfo {
    const windows_version = try getWindowsVersion(allocator);

    var sys_info: c.SYSTEM_INFO = undefined;
    c.GetSystemInfo(&sys_info);

    const arch = switch (sys_info.wProcessorArchitecture) {
        c.PROCESSOR_ARCHITECTURE_AMD64 => "x64",
        c.PROCESSOR_ARCHITECTURE_ARM64 => "ARM64",
        c.PROCESSOR_ARCHITECTURE_INTEL => "x86",
        c.PROCESSOR_ARCHITECTURE_ARM => "ARM",
        else => "Unknown",
    };

    var mem_status: c.MEMORYSTATUSEX = undefined;
    mem_status.dwLength = @sizeOf(c.MEMORYSTATUSEX);
    _ = c.GlobalMemoryStatusEx(&mem_status);

    return SystemInfo{
        .windows_version = windows_version,
        .processor_architecture = try allocator.dupe(u8, arch),
        .processor_count = sys_info.dwNumberOfProcessors,
        .page_size = sys_info.dwPageSize,
        .total_memory_mb = mem_status.ullTotalPhys / (1024 * 1024),
    };
}

/// Log system information to the standard log
pub fn logSystemInfo(allocator: Allocator) !void {
    var sys_info = try getSystemInfo(allocator);
    defer sys_info.deinit(allocator);

    log.info("System Information:\n{}", .{sys_info});
}

/// Write system information to a file
pub fn writeSystemInfoToFile(allocator: Allocator, file: std.fs.File) !void {
    var sys_info = try getSystemInfo(allocator);
    defer sys_info.deinit(allocator);

    try file.writer().print("=== System Information ===\n{}\n\n", .{sys_info});
}

test "getDefaultLogDir" {
    const allocator = std.testing.allocator;
    const log_dir = try getDefaultLogDir(allocator);
    defer allocator.free(log_dir);

    // Should contain "ghostty" and "logs"
    try std.testing.expect(std.mem.indexOf(u8, log_dir, "ghostty") != null);
    try std.testing.expect(std.mem.indexOf(u8, log_dir, "logs") != null);
}
