//! Windows native dialog boxes
//! Provides error dialogs, message boxes, and user prompts using Windows APIs

const std = @import("std");
const c = @import("c.zig");
const Allocator = std.mem.Allocator;

const log = std.log.scoped(.win32_dialogs);

/// Dialog button types
pub const DialogButtons = enum {
    ok,
    ok_cancel,
    yes_no,
    yes_no_cancel,
    retry_cancel,

    fn toWindowsType(self: DialogButtons) c.UINT {
        return switch (self) {
            .ok => c.MB_OK,
            .ok_cancel => c.MB_OKCANCEL,
            .yes_no => c.MB_YESNO,
            .yes_no_cancel => c.MB_YESNOCANCEL,
            .retry_cancel => c.MB_RETRYCANCEL,
        };
    }
};

/// Dialog icon types
pub const DialogIcon = enum {
    none,
    error_icon,
    warning,
    information,
    question,

    fn toWindowsType(self: DialogIcon) c.UINT {
        return switch (self) {
            .none => 0,
            .error_icon => c.MB_ICONERROR,
            .warning => c.MB_ICONWARNING,
            .information => c.MB_ICONINFORMATION,
            .question => c.MB_ICONQUESTION,
        };
    }
};

/// Dialog result
pub const DialogResult = enum {
    ok,
    cancel,
    yes,
    no,
    retry,
    abort,
    ignore,
    unknown,

    fn fromWindowsResult(result: c_int) DialogResult {
        return switch (result) {
            c.IDOK => .ok,
            c.IDCANCEL => .cancel,
            c.IDYES => .yes,
            c.IDNO => .no,
            c.IDRETRY => .retry,
            c.IDABORT => .abort,
            c.IDIGNORE => .ignore,
            else => .unknown,
        };
    }
};

/// Show a message box dialog
pub fn showMessageBox(
    allocator: Allocator,
    title: []const u8,
    message: []const u8,
    buttons: DialogButtons,
    icon: DialogIcon,
) !DialogResult {
    // Convert strings to UTF-16
    const title_w = try std.unicode.utf8ToUtf16LeWithNull(allocator, title);
    defer allocator.free(title_w);

    const message_w = try std.unicode.utf8ToUtf16LeWithNull(allocator, message);
    defer allocator.free(message_w);

    // Show the message box
    const flags = buttons.toWindowsType() | icon.toWindowsType();
    const result = c.MessageBoxW(null, message_w.ptr, title_w.ptr, flags);

    return DialogResult.fromWindowsResult(result);
}

/// Show an error dialog with details
pub fn showErrorDialog(
    allocator: Allocator,
    title: []const u8,
    error_message: []const u8,
    details: ?[]const u8,
) !DialogResult {
    var message_buf = std.ArrayList(u8).init(allocator);
    defer message_buf.deinit();

    try message_buf.appendSlice(error_message);

    if (details) |d| {
        try message_buf.appendSlice("\n\nDetails:\n");
        try message_buf.appendSlice(d);
    }

    return showMessageBox(
        allocator,
        title,
        message_buf.items,
        .ok,
        .error_icon,
    );
}

/// Show a critical error dialog with options to view logs or report
pub fn showCriticalError(
    allocator: Allocator,
    error_message: []const u8,
    log_path: ?[]const u8,
    crash_dump_path: ?[]const u8,
) !DialogResult {
    var message_buf = std.ArrayList(u8).init(allocator);
    defer message_buf.deinit();

    try message_buf.appendSlice("Ghostty has encountered a critical error and needs to close.\n\n");
    try message_buf.appendSlice(error_message);

    if (log_path) |path| {
        try message_buf.appendSlice("\n\nLog file: ");
        try message_buf.appendSlice(path);
    }

    if (crash_dump_path) |path| {
        try message_buf.appendSlice("\n\nCrash dump: ");
        try message_buf.appendSlice(path);
    }

    try message_buf.appendSlice("\n\nWould you like to open the log directory?");

    const result = try showMessageBox(
        allocator,
        "Ghostty - Critical Error",
        message_buf.items,
        .yes_no,
        .error_icon,
    );

    // If user clicked Yes, open the log directory
    if (result == .yes and log_path != null) {
        try openLogDirectory(allocator, log_path.?);
    }

    return result;
}

/// Open the log directory in Windows Explorer
fn openLogDirectory(allocator: Allocator, log_path: []const u8) !void {
    // Get the directory containing the log file
    const dir_path = std.fs.path.dirname(log_path) orelse return error.InvalidPath;

    // Convert to UTF-16
    const dir_path_w = try std.unicode.utf8ToUtf16LeWithNull(allocator, dir_path);
    defer allocator.free(dir_path_w);

    // Use ShellExecuteW to open Explorer
    const result = c.ShellExecuteW(
        null,
        std.unicode.utf8ToUtf16LeStringLiteral("explore"),
        dir_path_w.ptr,
        null,
        null,
        c.SW_SHOWNORMAL,
    );

    if (@intFromPtr(result) <= 32) {
        log.err("Failed to open log directory", .{});
        return error.FailedToOpenDirectory;
    }
}

/// Show a warning dialog
pub fn showWarning(
    allocator: Allocator,
    title: []const u8,
    message: []const u8,
) !DialogResult {
    return showMessageBox(allocator, title, message, .ok, .warning);
}

/// Show an information dialog
pub fn showInfo(
    allocator: Allocator,
    title: []const u8,
    message: []const u8,
) !DialogResult {
    return showMessageBox(allocator, title, message, .ok, .information);
}

/// Show a confirmation dialog
pub fn showConfirmation(
    allocator: Allocator,
    title: []const u8,
    message: []const u8,
) !DialogResult {
    return showMessageBox(allocator, title, message, .yes_no, .question);
}

/// Format an error for display in a dialog
pub fn formatError(allocator: Allocator, err: anyerror) ![]u8 {
    return std.fmt.allocPrint(allocator, "Error: {s}", .{@errorName(err)});
}

/// Show a dialog for an error with automatic formatting
pub fn showErrorForError(
    allocator: Allocator,
    title: []const u8,
    err: anyerror,
    context: ?[]const u8,
) !DialogResult {
    const error_msg = try formatError(allocator, err);
    defer allocator.free(error_msg);

    return showErrorDialog(allocator, title, error_msg, context);
}

test "formatError" {
    const allocator = std.testing.allocator;
    const formatted = try formatError(allocator, error.OutOfMemory);
    defer allocator.free(formatted);

    try std.testing.expect(std.mem.indexOf(u8, formatted, "OutOfMemory") != null);
}
