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
/// Shell i
ntegration script installer
pub const ScriptInstaller = struct {
    allocator: std.mem.Allocator,
    
    pub fn init(allocator: std.mem.Allocator) ScriptInstaller {
        return ScriptInstaller{
            .allocator = allocator,
        };
    }
    
    pub fn deinit(self: *ScriptInstaller) void {
        _ = self;
    }
    
    /// Install PowerShell integration script
    pub fn installPowerShellIntegration(self: *ScriptInstaller) ShellError!void {
        // Get PowerShell profile directory
        const profile_dir = try self.getPowerShellProfileDir();
        defer self.allocator.free(profile_dir);
        
        // Ensure profile directory exists
        config.ensureDir(profile_dir) catch {
            return ShellError.ScriptInstallationFailed;
        };
        
        // Create profile script path
        const profile_path = config.joinPaths(self.allocator, &[_][]const u8{ profile_dir, "Microsoft.PowerShell_profile.ps1" }) catch {
            return ShellError.OutOfMemory;
        };
        defer self.allocator.free(profile_path);
        
        // Generate PowerShell integration script
        const script_content = try self.generatePowerShellScript();
        defer self.allocator.free(script_content);
        
        // Check if integration is already installed
        if (try self.isPowerShellIntegrationInstalled(profile_path)) {
            return; // Already installed
        }
        
        // Append integration script to profile
        try self.appendToFile(profile_path, script_content);
    }
    
    /// Install CMD integration script
    pub fn installCmdIntegration(self: *ScriptInstaller) ShellError!void {
        // Get user profile directory
        const user_profile = config.WindowsEnvVars.getUserProfile(self.allocator) catch {
            return ShellError.ScriptInstallationFailed;
        };
        defer if (user_profile) |profile| self.allocator.free(profile);
        
        if (user_profile == null) {
            return ShellError.ScriptInstallationFailed;
        }
        
        // Create ghostty integration directory
        const integration_dir = config.joinPaths(self.allocator, &[_][]const u8{ user_profile.?, ".ghostty" }) catch {
            return ShellError.OutOfMemory;
        };
        defer self.allocator.free(integration_dir);
        
        config.ensureDir(integration_dir) catch {
            return ShellError.ScriptInstallationFailed;
        };
        
        // Create CMD integration script
        const script_path = config.joinPaths(self.allocator, &[_][]const u8{ integration_dir, "ghostty-integration.cmd" }) catch {
            return ShellError.OutOfMemory;
        };
        defer self.allocator.free(script_path);
        
        const script_content = try self.generateCmdScript();
        defer self.allocator.free(script_content);
        
        // Write CMD integration script
        try self.writeFile(script_path, script_content);
        
        // Add to AUTOEXEC or provide instructions
        try self.installCmdAutoExec(script_path);
    }
    
    /// Generate PowerShell integration script
    fn generatePowerShellScript(self: *ScriptInstaller) ShellError![]u8 {
        _ = self;
        
        var script = std.ArrayList(u8).init(self.allocator);
        defer script.deinit();
        
        const writer = script.writer();
        
        // PowerShell integration script
        writer.print("# Ghostty Terminal Integration\n") catch return ShellError.OutOfMemory;
        writer.print("# This script provides shell integration features for Ghostty\n\n") catch return ShellError.OutOfMemory;
        
        // Function to send OSC sequences
        writer.print("function Send-GhosttyOSC {{\n") catch return ShellError.OutOfMemory;
        writer.print("    param([string]$Sequence)\n") catch return ShellError.OutOfMemory;
        writer.print("    Write-Host \"`e]${{Sequence}}`e\\\" -NoNewline\n") catch return ShellError.OutOfMemory;
        writer.print("}}\n\n") catch return ShellError.OutOfMemory;
        
        // Function to update current directory
        writer.print("function Update-GhosttyDirectory {{\n") catch return ShellError.OutOfMemory;
        writer.print("    $CurrentPath = (Get-Location).Path\n") catch return ShellError.OutOfMemory;
        writer.print("    Send-GhosttyOSC \"9;9;$CurrentPath\"\n") catch return ShellError.OutOfMemory;
        writer.print("}}\n\n") catch return ShellError.OutOfMemory;
        
        // Function to show notifications
        writer.print("function Send-GhosttyNotification {{\n") catch return ShellError.OutOfMemory;
        writer.print("    param([string]$Message)\n") catch return ShellError.OutOfMemory;
        writer.print("    Send-GhosttyOSC \"9;$Message\"\n") catch return ShellError.OutOfMemory;
        writer.print("}}\n\n") catch return ShellError.OutOfMemory;
        
        // Hook into prompt function
        writer.print("# Override prompt to update directory\n") catch return ShellError.OutOfMemory;
        writer.print("$global:OriginalPrompt = $function:prompt\n") catch return ShellError.OutOfMemory;
        writer.print("function prompt {{\n") catch return ShellError.OutOfMemory;
        writer.print("    Update-GhosttyDirectory\n") catch return ShellError.OutOfMemory;
        writer.print("    & $global:OriginalPrompt\n") catch return ShellError.OutOfMemory;
        writer.print("}}\n\n") catch return ShellError.OutOfMemory;
        
        // Aliases for convenience
        writer.print("Set-Alias -Name ghostty-notify -Value Send-GhosttyNotification\n") catch return ShellError.OutOfMemory;
        writer.print("Set-Alias -Name ghostty-cwd -Value Update-GhosttyDirectory\n") catch return ShellError.OutOfMemory;
        
        return script.toOwnedSlice() catch ShellError.OutOfMemory;
    }
    
    /// Generate CMD integration script
    fn generateCmdScript(self: *ScriptInstaller) ShellError![]u8 {
        _ = self;
        
        var script = std.ArrayList(u8).init(self.allocator);
        defer script.deinit();
        
        const writer = script.writer();
        
        // CMD integration script
        writer.print("@echo off\n") catch return ShellError.OutOfMemory;
        writer.print("REM Ghostty Terminal Integration\n") catch return ShellError.OutOfMemory;
        writer.print("REM This script provides shell integration features for Ghostty\n\n") catch return ShellError.OutOfMemory;
        
        // Function to send OSC sequences
        writer.print(":send_osc\n") catch return ShellError.OutOfMemory;
        writer.print("echo ]%1\\\n") catch return ShellError.OutOfMemory;
        writer.print("goto :eof\n\n") catch return ShellError.OutOfMemory;
        
        // Function to update current directory
        writer.print(":update_directory\n") catch return ShellError.OutOfMemory;
        writer.print("call :send_osc \"9;9;%CD%\"\n") catch return ShellError.OutOfMemory;
        writer.print("goto :eof\n\n") catch return ShellError.OutOfMemory;
        
        // Function to show notifications
        writer.print(":show_notification\n") catch return ShellError.OutOfMemory;
        writer.print("call :send_osc \"9;%1\"\n") catch return ShellError.OutOfMemory;
        writer.print("goto :eof\n\n") catch return ShellError.OutOfMemory;
        
        // Auto-update directory on prompt
        writer.print("REM Call update_directory to sync current directory\n") catch return ShellError.OutOfMemory;
        writer.print("call :update_directory\n") catch return ShellError.OutOfMemory;
        
        return script.toOwnedSlice() catch ShellError.OutOfMemory;
    }
    
    /// Get PowerShell profile directory
    fn getPowerShellProfileDir(self: *ScriptInstaller) ShellError![]u8 {
        // Try to get PowerShell profile directory from environment
        if (config.getEnvironmentVariable(self.allocator, "USERPROFILE")) |user_profile| {
            defer self.allocator.free(user_profile);
            
            const profile_dir = config.joinPaths(self.allocator, &[_][]const u8{ 
                user_profile, 
                "Documents", 
                "PowerShell" 
            }) catch {
                return ShellError.OutOfMemory;
            };
            
            return profile_dir;
        } else |_| {
            return ShellError.ScriptInstallationFailed;
        }
    }
    
    /// Check if PowerShell integration is already installed
    fn isPowerShellIntegrationInstalled(self: *ScriptInstaller, profile_path: []const u8) ShellError!bool {
        _ = self;
        
        const file = std.fs.cwd().openFile(profile_path, .{}) catch |err| switch (err) {
            error.FileNotFound => return false,
            else => return ShellError.ScriptInstallationFailed,
        };
        defer file.close();
        
        const content = file.readToEndAlloc(self.allocator, 1024 * 1024) catch {
            return ShellError.ScriptInstallationFailed;
        };
        defer self.allocator.free(content);
        
        // Check if our integration marker is present
        return std.mem.indexOf(u8, content, "# Ghostty Terminal Integration") != null;
    }
    
    /// Append content to a file
    fn appendToFile(self: *ScriptInstaller, file_path: []const u8, content: []const u8) ShellError!void {
        _ = self;
        
        const file = std.fs.cwd().openFile(file_path, .{ .mode = .write_only }) catch |err| switch (err) {
            error.FileNotFound => {
                // Create new file
                const new_file = std.fs.cwd().createFile(file_path, .{}) catch {
                    return ShellError.ScriptInstallationFailed;
                };
                defer new_file.close();
                
                new_file.writeAll(content) catch {
                    return ShellError.ScriptInstallationFailed;
                };
                return;
            },
            else => return ShellError.ScriptInstallationFailed,
        };
        defer file.close();
        
        // Seek to end and append
        file.seekFromEnd(0) catch {
            return ShellError.ScriptInstallationFailed;
        };
        
        file.writeAll("\n\n") catch {
            return ShellError.ScriptInstallationFailed;
        };
        
        file.writeAll(content) catch {
            return ShellError.ScriptInstallationFailed;
        };
    }
    
    /// Write content to a file
    fn writeFile(self: *ScriptInstaller, file_path: []const u8, content: []const u8) ShellError!void {
        _ = self;
        
        const file = std.fs.cwd().createFile(file_path, .{}) catch {
            return ShellError.ScriptInstallationFailed;
        };
        defer file.close();
        
        file.writeAll(content) catch {
            return ShellError.ScriptInstallationFailed;
        };
    }
    
    /// Install CMD auto-execution (simplified)
    fn installCmdAutoExec(self: *ScriptInstaller, script_path: []const u8) ShellError!void {
        _ = self;
        _ = script_path;
        
        // In a real implementation, we'd modify the registry to add the script
        // to CMD's auto-execution. For now, we'll just provide instructions.
        std.log.info("CMD integration script created. To enable, add the following to your CMD startup:", .{});
        std.log.info("call \"{s}\"", .{script_path});
    }
    
    /// Uninstall PowerShell integration
    pub fn uninstallPowerShellIntegration(self: *ScriptInstaller) ShellError!void {
        const profile_dir = try self.getPowerShellProfileDir();
        defer self.allocator.free(profile_dir);
        
        const profile_path = config.joinPaths(self.allocator, &[_][]const u8{ profile_dir, "Microsoft.PowerShell_profile.ps1" }) catch {
            return ShellError.OutOfMemory;
        };
        defer self.allocator.free(profile_path);
        
        // Read current profile
        const file = std.fs.cwd().openFile(profile_path, .{}) catch {
            return; // File doesn't exist, nothing to uninstall
        };
        defer file.close();
        
        const content = file.readToEndAlloc(self.allocator, 1024 * 1024) catch {
            return ShellError.ScriptInstallationFailed;
        };
        defer self.allocator.free(content);
        
        // Remove our integration section
        const marker_start = "# Ghostty Terminal Integration";
        const marker_end = "Set-Alias -Name ghostty-cwd -Value Update-GhosttyDirectory";
        
        if (std.mem.indexOf(u8, content, marker_start)) |start_pos| {
            if (std.mem.indexOf(u8, content[start_pos..], marker_end)) |end_offset| {
                const end_pos = start_pos + end_offset + marker_end.len;
                
                // Create new content without our integration
                var new_content = std.ArrayList(u8).init(self.allocator);
                defer new_content.deinit();
                
                new_content.appendSlice(content[0..start_pos]) catch return ShellError.OutOfMemory;
                new_content.appendSlice(content[end_pos..]) catch return ShellError.OutOfMemory;
                
                // Write back the modified content
                try self.writeFile(profile_path, new_content.items);
            }
        }
    }
    
    /// Check if integration is installed
    pub fn isIntegrationInstalled(self: *ScriptInstaller, shell_type: ShellType) ShellError!bool {
        switch (shell_type) {
            .PowerShell => {
                const profile_dir = try self.getPowerShellProfileDir();
                defer self.allocator.free(profile_dir);
                
                const profile_path = config.joinPaths(self.allocator, &[_][]const u8{ profile_dir, "Microsoft.PowerShell_profile.ps1" }) catch {
                    return ShellError.OutOfMemory;
                };
                defer self.allocator.free(profile_path);
                
                return self.isPowerShellIntegrationInstalled(profile_path);
            },
            .Cmd => {
                // For CMD, check if our script exists
                const user_profile = config.WindowsEnvVars.getUserProfile(self.allocator) catch {
                    return false;
                };
                defer if (user_profile) |profile| self.allocator.free(profile);
                
                if (user_profile == null) return false;
                
                const script_path = config.joinPaths(self.allocator, &[_][]const u8{ 
                    user_profile.?, 
                    ".ghostty", 
                    "ghostty-integration.cmd" 
                }) catch {
                    return false;
                };
                defer self.allocator.free(script_path);
                
                return std.fs.cwd().access(script_path, .{}) != error.FileNotFound;
            },
        }
    }
};

/// Supported shell types for integration
pub const ShellType = enum {
    PowerShell,
    Cmd,
};

/// Install shell integration for all supported shells
pub fn installAllShellIntegrations(allocator: std.mem.Allocator) ShellError!void {
    var installer = ScriptInstaller.init(allocator);
    defer installer.deinit();
    
    // Install PowerShell integration
    installer.installPowerShellIntegration() catch |err| {
        std.log.warn("Failed to install PowerShell integration: {}", .{err});
    };
    
    // Install CMD integration
    installer.installCmdIntegration() catch |err| {
        std.log.warn("Failed to install CMD integration: {}", .{err});
    };
}

/// Uninstall shell integration for all supported shells
pub fn uninstallAllShellIntegrations(allocator: std.mem.Allocator) ShellError!void {
    var installer = ScriptInstaller.init(allocator);
    defer installer.deinit();
    
    // Uninstall PowerShell integration
    installer.uninstallPowerShellIntegration() catch |err| {
        std.log.warn("Failed to uninstall PowerShell integration: {}", .{err});
    };
    
    // For CMD, we'd remove the script file
    // This is left as an exercise for a complete implementation
}