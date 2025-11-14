//! Windows shell integration for Ghostty.
//! This module handles OSC sequences, working directory detection, and shell integration scripts.

const std = @import("std");
const c = @import("c.zig");
const config = @import("config.zig");
const error_handling = @import("error.zig");

const ShellIntegration = @This();

allocator: std.mem.Allocator,
current_directory: ?[]u8,
process_handle: ?c.HANDLE,

/// Error types for shell integration operations
pub const ShellError = error{
    ProcessNotFound,
    DirectoryDetectionFailed,
    NotificationFailed,
    ScriptInstallationFailed,
    OutOfMemory,
    InvalidSequence,
} || error_handling.WindowsError;

/// OSC sequence types supported by Windows Terminal
pub const OSCSequence = enum {
    SetWindowTitle, // OSC 0 or OSC 2
    SetCurrentDirectory, // OSC 9;9
    ShowNotification, // OSC 9
    SetProgress, // OSC 9;4
    Unknown,
    
    pub fn fromString(sequence: []const u8) OSCSequence {
        if (std.mem.startsWith(u8, sequence, "0;") or std.mem.startsWith(u8, sequence, "2;")) {
            return .SetWindowTitle;
        } else if (std.mem.startsWith(u8, sequence, "9;9;")) {
            return .SetCurrentDirectory;
        } else if (std.mem.startsWith(u8, sequence, "9;")) {
            return .ShowNotification;
        } else if (std.mem.startsWith(u8, sequence, "9;4;")) {
            return .SetProgress;
        }
        return .Unknown;
    }
};

/// Initialize shell integration
pub fn init(allocator: std.mem.Allocator) ShellIntegration {
    return ShellIntegration{
        .allocator = allocator,
        .current_directory = null,
        .process_handle = null,
    };
}

/// Clean up shell integration resources
pub fn deinit(self: *ShellIntegration) void {
    if (self.current_directory) |dir| {
        self.allocator.free(dir);
    }
    
    if (self.process_handle) |handle| {
        _ = c.CloseHandle(handle);
    }
}

/// Handle OSC sequence from terminal output
pub fn handleOSCSequence(self: *ShellIntegration, sequence: []const u8) ShellError!void {
    const osc_type = OSCSequence.fromString(sequence);
    
    switch (osc_type) {
        .SetCurrentDirectory => try self.handleSetCurrentDirectory(sequence),
        .ShowNotification => try self.handleShowNotification(sequence),
        .SetProgress => try self.handleSetProgress(sequence),
        .SetWindowTitle => try self.handleSetWindowTitle(sequence),
        .Unknown => {
            // Log unknown sequence for debugging
            std.log.debug("Unknown OSC sequence: {s}", .{sequence});
        },
    }
}

/// Handle OSC 9;9 - Set current working directory
fn handleSetCurrentDirectory(self: *ShellIntegration, sequence: []const u8) ShellError!void {
    // OSC 9;9;path format
    const prefix = "9;9;";
    if (!std.mem.startsWith(u8, sequence, prefix)) {
        return ShellError.InvalidSequence;
    }
    
    const path = sequence[prefix.len..];
    if (path.len == 0) {
        return ShellError.InvalidSequence;
    }
    
    // Update current directory
    if (self.current_directory) |old_dir| {
        self.allocator.free(old_dir);
    }
    
    // Handle Windows-style paths
    const normalized_path = config.normalizePath(self.allocator, path) catch {
        return ShellError.OutOfMemory;
    };
    
    self.current_directory = normalized_path;
    
    std.log.debug("Current directory updated to: {s}", .{self.current_directory.?});
}

/// Handle OSC 9 - Show notification
fn handleShowNotification(self: *ShellIntegration, sequence: []const u8) ShellError!void {
    _ = self;
    
    // OSC 9;message format
    const prefix = "9;";
    if (!std.mem.startsWith(u8, sequence, prefix)) {
        return ShellError.InvalidSequence;
    }
    
    const message = sequence[prefix.len..];
    if (message.len == 0) {
        return;
    }
    
    // Show Windows notification
    try showWindowsNotification("Ghostty", message);
}

/// Handle OSC 9;4 - Set progress
fn handleSetProgress(self: *ShellIntegration, sequence: []const u8) ShellError!void {
    _ = self;
    
    // OSC 9;4;progress;state format
    const prefix = "9;4;";
    if (!std.mem.startsWith(u8, sequence, prefix)) {
        return ShellError.InvalidSequence;
    }
    
    const params = sequence[prefix.len..];
    var iterator = std.mem.split(u8, params, ";");
    
    const progress_str = iterator.next() orelse return ShellError.InvalidSequence;
    const state_str = iterator.next() orelse "normal";
    
    const progress = std.fmt.parseInt(u32, progress_str, 10) catch return ShellError.InvalidSequence;
    
    std.log.debug("Progress update: {}% ({})", .{ progress, state_str });
    
    // In a real implementation, we'd update the taskbar progress indicator
}

/// Handle OSC 0/2 - Set window title
fn handleSetWindowTitle(self: *ShellIntegration, sequence: []const u8) ShellError!void {
    _ = self;
    
    var title: []const u8 = "";
    
    if (std.mem.startsWith(u8, sequence, "0;")) {
        title = sequence[2..];
    } else if (std.mem.startsWith(u8, sequence, "2;")) {
        title = sequence[2..];
    } else {
        return ShellError.InvalidSequence;
    }
    
    if (title.len == 0) {
        return;
    }
    
    std.log.debug("Window title update: {s}", .{title});
    
    // In a real implementation, we'd update the window title
}

/// Show Windows notification
fn showWindowsNotification(title: []const u8, message: []const u8) ShellError!void {
    // This is a simplified notification implementation
    // In a real implementation, we'd use Windows Toast notifications or MessageBox
    
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    
    // Convert strings to UTF-16
    const title_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, title) catch {
        return ShellError.OutOfMemory;
    };
    
    const message_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, message) catch {
        return ShellError.OutOfMemory;
    };
    
    // Show message box as notification (simplified)
    const result = c.MessageBoxW(
        null, // No parent window
        message_utf16.ptr,
        title_utf16.ptr,
        c.MB_ICONINFORMATION | c.MB_OK,
    );
    
    if (result == 0) {
        return ShellError.NotificationFailed;
    }
}

/// Detect current working directory of a process
pub fn detectWorkingDirectory(self: *ShellIntegration, process_id: c.DWORD) ShellError!?[]u8 {
    // Open process handle
    const process_handle = c.OpenProcess(
        c.PROCESS_QUERY_INFORMATION | c.PROCESS_VM_READ,
        c.FALSE,
        process_id,
    );
    
    if (process_handle == null) {
        return ShellError.ProcessNotFound;
    }
    defer _ = c.CloseHandle(process_handle.?);
    
    // Try to get working directory using QueryFullProcessImageNameW
    var buffer: [c.MAX_PATH]u16 = undefined;
    var buffer_size: c.DWORD = c.MAX_PATH;
    
    const result = c.QueryFullProcessImageNameW(
        process_handle.?,
        0, // Get full path
        &buffer,
        &buffer_size,
    );
    
    if (result == 0) {
        return ShellError.DirectoryDetectionFailed;
    }
    
    // Extract directory from full path
    const full_path_utf8 = std.unicode.utf16leToUtf8Alloc(self.allocator, buffer[0..buffer_size]) catch {
        return ShellError.OutOfMemory;
    };
    defer self.allocator.free(full_path_utf8);
    
    // Get directory part of the path
    const dir_path = std.fs.path.dirname(full_path_utf8) orelse return null;
    
    return self.allocator.dupe(u8, dir_path) catch ShellError.OutOfMemory;
}

/// Get working directory from current process
pub fn getCurrentProcessWorkingDirectory(self: *ShellIntegration) ShellError![]u8 {
    var buffer: [c.MAX_PATH]u16 = undefined;
    const result = c.GetCurrentDirectoryW(c.MAX_PATH, &buffer);
    
    if (result == 0 or result > c.MAX_PATH) {
        return ShellError.DirectoryDetectionFailed;
    }
    
    // Convert to UTF-8
    const dir_utf8 = std.unicode.utf16leToUtf8Alloc(self.allocator, buffer[0..result]) catch {
        return ShellError.OutOfMemory;
    };
    
    return dir_utf8;
}

/// Monitor working directory changes
pub const WorkingDirectoryMonitor = struct {
    allocator: std.mem.Allocator,
    shell_integration: *ShellIntegration,
    process_id: c.DWORD,
    last_directory: ?[]u8,
    monitoring: bool,
    
    pub fn init(allocator: std.mem.Allocator, shell_integration: *ShellIntegration, process_id: c.DWORD) WorkingDirectoryMonitor {
        return WorkingDirectoryMonitor{
            .allocator = allocator,
            .shell_integration = shell_integration,
            .process_id = process_id,
            .last_directory = null,
            .monitoring = false,
        };
    }
    
    pub fn deinit(self: *WorkingDirectoryMonitor) void {
        if (self.last_directory) |dir| {
            self.allocator.free(dir);
        }
    }
    
    /// Start monitoring working directory changes
    pub fn startMonitoring(self: *WorkingDirectoryMonitor) ShellError!void {
        if (self.monitoring) return;
        
        // Get initial directory
        if (self.shell_integration.detectWorkingDirectory(self.process_id)) |dir| {
            self.last_directory = dir;
        } else |_| {
            // Fallback to current process directory
            self.last_directory = self.shell_integration.getCurrentProcessWorkingDirectory() catch null;
        }
        
        self.monitoring = true;
    }
    
    /// Stop monitoring
    pub fn stopMonitoring(self: *WorkingDirectoryMonitor) void {
        self.monitoring = false;
    }
    
    /// Check for directory changes
    pub fn checkForChanges(self: *WorkingDirectoryMonitor) ShellError!bool {
        if (!self.monitoring) return false;
        
        const current_dir = self.shell_integration.detectWorkingDirectory(self.process_id) catch |err| switch (err) {
            ShellError.ProcessNotFound, ShellError.DirectoryDetectionFailed => {
                // Process might have exited or we can't detect directory
                return false;
            },
            else => return err,
        };
        
        defer if (current_dir) |dir| self.allocator.free(dir);
        
        // Compare with last known directory
        const has_changed = if (self.last_directory) |last_dir| blk: {
            if (current_dir) |curr_dir| {
                break :blk !std.mem.eql(u8, last_dir, curr_dir);
            } else {
                break :blk true; // Directory became undetectable
            }
        } else blk: {
            break :blk current_dir != null; // We now have a directory
        };
        
        if (has_changed) {
            // Update stored directory
            if (self.last_directory) |old_dir| {
                self.allocator.free(old_dir);
            }
            
            if (current_dir) |dir| {
                self.last_directory = self.allocator.dupe(u8, dir) catch return ShellError.OutOfMemory;
                
                // Update shell integration
                self.shell_integration.updateCurrentDirectory(dir) catch {};
            } else {
                self.last_directory = null;
            }
        }
        
        return has_changed;
    }
    
    /// Get current monitored directory
    pub fn getCurrentDirectory(self: *WorkingDirectoryMonitor) ?[]const u8 {
        return self.last_directory;
    }
};

/// Windows notification system integration
pub const NotificationManager = struct {
    allocator: std.mem.Allocator,
    app_id: []u8,
    
    pub fn init(allocator: std.mem.Allocator, app_id: []const u8) NotificationManager {
        const id_copy = allocator.dupe(u8, app_id) catch "Ghostty";
        return NotificationManager{
            .allocator = allocator,
            .app_id = id_copy,
        };
    }
    
    pub fn deinit(self: *NotificationManager) void {
        self.allocator.free(self.app_id);
    }
    
    /// Show a simple notification
    pub fn showNotification(self: *NotificationManager, title: []const u8, message: []const u8) ShellError!void {
        try showWindowsNotification(title, message);
    }
    
    /// Show notification with icon
    pub fn showNotificationWithIcon(self: *NotificationManager, title: []const u8, message: []const u8, icon_type: NotificationIcon) ShellError!void {
        var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
        defer arena.deinit();
        const allocator = arena.allocator();
        
        // Convert strings to UTF-16
        const title_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, title) catch {
            return ShellError.OutOfMemory;
        };
        
        const message_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, message) catch {
            return ShellError.OutOfMemory;
        };
        
        // Determine icon type
        const icon_flag = switch (icon_type) {
            .Info => c.MB_ICONINFORMATION,
            .Warning => c.MB_ICONWARNING,
            .Error => c.MB_ICONERROR,
            .Question => c.MB_ICONQUESTION,
        };
        
        // Show message box with icon
        const result = c.MessageBoxW(
            null,
            message_utf16.ptr,
            title_utf16.ptr,
            icon_flag | c.MB_OK,
        );
        
        if (result == 0) {
            return ShellError.NotificationFailed;
        }
    }
    
    /// Show background notification (non-blocking)
    pub fn showBackgroundNotification(self: *NotificationManager, title: []const u8, message: []const u8) ShellError!void {
        _ = self;
        
        // In a real implementation, we'd use Windows Toast notifications
        // For now, we'll just log the notification
        std.log.info("Background notification: {s} - {s}", .{ title, message });
    }
    
    /// Show progress notification
    pub fn showProgressNotification(self: *NotificationManager, title: []const u8, progress: u32, max_progress: u32) ShellError!void {
        _ = self;
        
        const percentage = if (max_progress > 0) (progress * 100) / max_progress else 0;
        std.log.info("Progress notification: {s} - {}%", .{ title, percentage });
        
        // In a real implementation, we'd update the taskbar progress indicator
    }
    
    /// Clear all notifications
    pub fn clearNotifications(self: *NotificationManager) void {
        _ = self;
        // In a real implementation, we'd clear any active toast notifications
    }
};

/// Notification icon types
pub const NotificationIcon = enum {
    Info,
    Warning,
    Error,
    Question,
};

/// Enhanced notification with more Windows-specific features
pub const WindowsNotification = struct {
    title: []const u8,
    message: []const u8,
    icon: NotificationIcon,
    duration: u32, // Duration in milliseconds
    actions: []const NotificationAction,
    
    pub const NotificationAction = struct {
        id: []const u8,
        label: []const u8,
    };
    
    /// Show the notification
    pub fn show(self: *const WindowsNotification, allocator: std.mem.Allocator) ShellError!void {
        var manager = NotificationManager.init(allocator, "Ghostty");
        defer manager.deinit();
        
        try manager.showNotificationWithIcon(self.title, self.message, self.icon);
    }
};

/// System tray integration for notifications
pub const SystemTrayNotification = struct {
    allocator: std.mem.Allocator,
    hwnd: ?c.HWND,
    
    pub fn init(allocator: std.mem.Allocator, hwnd: ?c.HWND) SystemTrayNotification {
        return SystemTrayNotification{
            .allocator = allocator,
            .hwnd = hwnd,
        };
    }
    
    pub fn deinit(self: *SystemTrayNotification) void {
        _ = self;
        // Clean up system tray resources
    }
    
    /// Show balloon notification in system tray
    pub fn showBalloonNotification(self: *SystemTrayNotification, title: []const u8, message: []const u8, icon: NotificationIcon) ShellError!void {
        _ = self;
        _ = title;
        _ = message;
        _ = icon;
        
        // In a real implementation, we'd use Shell_NotifyIcon with NIM_MODIFY
        // to show a balloon notification in the system tray
        return ShellError.NotificationFailed; // Not implemented in this simplified version
    }
    
    /// Update system tray icon
    pub fn updateTrayIcon(self: *SystemTrayNotification, icon_path: []const u8) ShellError!void {
        _ = self;
        _ = icon_path;
        
        // In a real implementation, we'd load the icon and update the tray
        return ShellError.NotificationFailed; // Not implemented in this simplified version
    }
};

/// Set process handle for working directory detection
pub fn setProcessHandle(self: *ShellIntegration, handle: c.HANDLE) void {
    if (self.process_handle) |old_handle| {
        _ = c.CloseHandle(old_handle);
    }
    self.process_handle = handle;
}

/// Get current working directory
pub fn getCurrentDirectory(self: *ShellIntegration) ?[]const u8 {
    return self.current_directory;
}

/// Update current directory manually
pub fn updateCurrentDirectory(self: *ShellIntegration, path: []const u8) ShellError!void {
    if (self.current_directory) |old_dir| {
        self.allocator.free(old_dir);
    }
    
    const normalized_path = config.normalizePath(self.allocator, path) catch {
        return ShellError.OutOfMemory;
    };
    
    self.current_directory = normalized_path;
}