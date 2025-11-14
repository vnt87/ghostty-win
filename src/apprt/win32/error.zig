//! Windows error handling utilities for Ghostty Win32 runtime.

const std = @import("std");
const c = @import("c.zig");

/// Windows-specific errors that can occur in the Win32 runtime
pub const WindowsError = error{
    InitializationFailed,
    WindowCreationFailed,
    DeviceCreationFailed,
    SwapChainCreationFailed,
    PTYCreationFailed,
    ProcessSpawnFailed,
    FontLoadFailed,
    OutOfMemory,
    InvalidParameter,
    AccessDenied,
    Unknown,
};

/// Convert an HRESULT to a Zig error
pub fn hresultToError(hr: c.HRESULT) WindowsError!void {
    if (hr >= 0) return;
    
    return switch (@as(u32, @bitCast(hr))) {
        @as(u32, @bitCast(c.E_OUTOFMEMORY)) => error.OutOfMemory,
        @as(u32, @bitCast(c.E_INVALIDARG)) => error.InvalidParameter,
        @as(u32, @bitCast(c.E_ACCESSDENIED)) => error.AccessDenied,
        else => error.Unknown,
    };
}

/// Convert GetLastError() result to a Zig error
pub fn getLastErrorToError() WindowsError {
    const err = c.GetLastError();
    return switch (err) {
        c.ERROR_OUTOFMEMORY => error.OutOfMemory,
        c.ERROR_INVALID_PARAMETER => error.InvalidParameter,
        c.ERROR_ACCESS_DENIED => error.AccessDenied,
        else => error.Unknown,
    };
}

/// Get a human-readable error message from a Windows error code
pub fn getErrorMessage(allocator: std.mem.Allocator, error_code: c.DWORD) ![]u8 {
    var buffer: [512]u16 = undefined;
    
    const len = c.FormatMessageW(
        c.FORMAT_MESSAGE_FROM_SYSTEM | c.FORMAT_MESSAGE_IGNORE_INSERTS,
        null,
        error_code,
        0, // Default language
        &buffer,
        buffer.len,
        null,
    );
    
    if (len == 0) {
        return try std.fmt.allocPrint(allocator, "Unknown Windows error: {d}", .{error_code});
    }
    
    // Convert UTF-16 to UTF-8
    const utf16_slice = buffer[0..len];
    return try std.unicode.utf16leToUtf8Alloc(allocator, utf16_slice);
}

/// Get the last Windows error message as a UTF-8 string
pub fn getLastErrorMessage(allocator: std.mem.Allocator) ![]u8 {
    const error_code = c.GetLastError();
    return getErrorMessage(allocator, error_code);
}

/// Log a Windows error with context
pub fn logWindowsError(comptime context: []const u8, error_code: c.DWORD) void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    
    const message = getErrorMessage(gpa.allocator(), error_code) catch |err| {
        std.log.err("{s}: Failed to get error message for code {d}: {}", .{ context, error_code, err });
        return;
    };
    defer gpa.allocator().free(message);
    
    std.log.err("{s}: {s} (code: {d})", .{ context, message, error_code });
}

/// Log the last Windows error with context
pub fn logLastError(comptime context: []const u8) void {
    const error_code = c.GetLastError();
    logWindowsError(context, error_code);
}

test "hresultToError" {
    try hresultToError(0); // S_OK should not error
    
    try std.testing.expectError(error.OutOfMemory, hresultToError(c.E_OUTOFMEMORY));
    try std.testing.expectError(error.InvalidParameter, hresultToError(c.E_INVALIDARG));
    try std.testing.expectError(error.AccessDenied, hresultToError(c.E_ACCESSDENIED));
}