//! Windows-specific configuration path resolution and management.
//! This module handles Windows-specific paths, environment variables, and configuration defaults.

const std = @import("std");
const c = @import("c.zig");
const error_handling = @import("error.zig");

/// Windows configuration paths and utilities
pub const Config = struct {
    allocator: std.mem.Allocator,
    
    pub fn init(allocator: std.mem.Allocator) Config {
        return Config{
            .allocator = allocator,
        };
    }
    
    pub fn deinit(self: *Config) void {
        _ = self;
    }
};

/// Error types for configuration operations
pub const ConfigError = error{
    PathResolutionFailed,
    EnvironmentVariableNotFound,
    InvalidPath,
    OutOfMemory,
    AccessDenied,
} || error_handling.WindowsError;

/// Get the user's application data directory (%APPDATA%)
pub fn getAppDataPath(allocator: std.mem.Allocator) ConfigError![]u8 {
    var path_ptr: [*:0]u16 = undefined;
    const hr = c.SHGetKnownFolderPath(
        &c.FOLDERID_RoamingAppData,
        0, // No flags
        null, // Current user
        &path_ptr,
    );
    try error_handling.hresultToError(hr);
    defer c.CoTaskMemFree(path_ptr);
    
    // Convert UTF-16 to UTF-8
    const path_len = std.mem.len(path_ptr);
    const path_utf8 = std.unicode.utf16leToUtf8Alloc(allocator, path_ptr[0..path_len]) catch {
        return ConfigError.OutOfMemory;
    };
    
    return path_utf8;
}

/// Get the system program data directory (%PROGRAMDATA%)
pub fn getProgramDataPath(allocator: std.mem.Allocator) ConfigError![]u8 {
    var path_ptr: [*:0]u16 = undefined;
    const hr = c.SHGetKnownFolderPath(
        &c.FOLDERID_ProgramData,
        0, // No flags
        null, // Current user
        &path_ptr,
    );
    try error_handling.hresultToError(hr);
    defer c.CoTaskMemFree(path_ptr);
    
    // Convert UTF-16 to UTF-8
    const path_len = std.mem.len(path_ptr);
    const path_utf8 = std.unicode.utf16leToUtf8Alloc(allocator, path_ptr[0..path_len]) catch {
        return ConfigError.OutOfMemory;
    };
    
    return path_utf8;
}

/// Get the Program Files directory
pub fn getProgramFilesPath(allocator: std.mem.Allocator) ConfigError![]u8 {
    var path_ptr: [*:0]u16 = undefined;
    const hr = c.SHGetKnownFolderPath(
        &c.FOLDERID_ProgramFiles,
        0, // No flags
        null, // Current user
        &path_ptr,
    );
    try error_handling.hresultToError(hr);
    defer c.CoTaskMemFree(path_ptr);
    
    // Convert UTF-16 to UTF-8
    const path_len = std.mem.len(path_ptr);
    const path_utf8 = std.unicode.utf16leToUtf8Alloc(allocator, path_ptr[0..path_len]) catch {
        return ConfigError.OutOfMemory;
    };
    
    return path_utf8;
}

/// Get Ghostty's configuration directory
pub fn getConfigDir(allocator: std.mem.Allocator) ConfigError![]u8 {
    const appdata_path = try getAppDataPath(allocator);
    defer allocator.free(appdata_path);
    
    // Join with "ghostty" subdirectory
    const config_path = std.fs.path.join(allocator, &[_][]const u8{ appdata_path, "ghostty" }) catch {
        return ConfigError.OutOfMemory;
    };
    
    return config_path;
}

/// Get Ghostty's data directory (for themes, etc.)
pub fn getDataDir(allocator: std.mem.Allocator) ConfigError![]u8 {
    // On Windows, data and config are in the same directory
    return getConfigDir(allocator);
}

/// Get Ghostty's cache directory
pub fn getCacheDir(allocator: std.mem.Allocator) ConfigError![]u8 {
    const appdata_path = try getAppDataPath(allocator);
    defer allocator.free(appdata_path);
    
    // Join with "ghostty\cache" subdirectory
    const cache_path = std.fs.path.join(allocator, &[_][]const u8{ appdata_path, "ghostty", "cache" }) catch {
        return ConfigError.OutOfMemory;
    };
    
    return cache_path;
}

/// Get Ghostty's log directory
pub fn getLogDir(allocator: std.mem.Allocator) ConfigError![]u8 {
    const appdata_path = try getAppDataPath(allocator);
    defer allocator.free(appdata_path);
    
    // Join with "ghostty\logs" subdirectory
    const log_path = std.fs.path.join(allocator, &[_][]const u8{ appdata_path, "ghostty", "logs" }) catch {
        return ConfigError.OutOfMemory;
    };
    
    return log_path;
}

/// Normalize Windows path separators (convert forward slashes to backslashes)
pub fn normalizePath(allocator: std.mem.Allocator, path: []const u8) ConfigError![]u8 {
    const normalized = allocator.dupe(u8, path) catch {
        return ConfigError.OutOfMemory;
    };
    
    // Replace forward slashes with backslashes
    for (normalized) |*char| {
        if (char.* == '/') {
            char.* = '\\';
        }
    }
    
    return normalized;
}

/// Convert Windows path to use forward slashes (for cross-platform compatibility)
pub fn unixifyPath(allocator: std.mem.Allocator, path: []const u8) ConfigError![]u8 {
    const unixified = allocator.dupe(u8, path) catch {
        return ConfigError.OutOfMemory;
    };
    
    // Replace backslashes with forward slashes
    for (unixified) |*char| {
        if (char.* == '\\') {
            char.* = '/';
        }
    }
    
    return unixified;
}

/// Check if a path is absolute on Windows
pub fn isAbsolutePath(path: []const u8) bool {
    if (path.len < 2) return false;
    
    // Check for drive letter (C:\) or UNC path (\\server\)
    if (path.len >= 3 and path[1] == ':' and (path[2] == '\\' or path[2] == '/')) {
        return true;
    }
    
    // Check for UNC path
    if (path.len >= 2 and path[0] == '\\' and path[1] == '\\') {
        return true;
    }
    
    return false;
}

/// Join paths using Windows path separators
pub fn joinPaths(allocator: std.mem.Allocator, paths: []const []const u8) ConfigError![]u8 {
    const joined = std.fs.path.join(allocator, paths) catch {
        return ConfigError.OutOfMemory;
    };
    
    // Normalize to Windows separators
    const normalized = try normalizePath(allocator, joined);
    allocator.free(joined);
    
    return normalized;
}

/// Ensure a directory exists, creating it if necessary
pub fn ensureDir(path: []const u8) ConfigError!void {
    std.fs.cwd().makePath(path) catch |err| switch (err) {
        error.PathAlreadyExists => {}, // Directory already exists, that's fine
        error.AccessDenied => return ConfigError.AccessDenied,
        error.OutOfMemory => return ConfigError.OutOfMemory,
        else => return ConfigError.PathResolutionFailed,
    };
}

/// Get the default configuration file path
pub fn getDefaultConfigPath(allocator: std.mem.Allocator) ConfigError![]u8 {
    const config_dir = try getConfigDir(allocator);
    defer allocator.free(config_dir);
    
    const config_path = try joinPaths(allocator, &[_][]const u8{ config_dir, "config" });
    return config_path;
}

/// Get the path for a specific configuration file
pub fn getConfigPath(allocator: std.mem.Allocator, filename: []const u8) ConfigError![]u8 {
    const config_dir = try getConfigDir(allocator);
    defer allocator.free(config_dir);
    
    const config_path = try joinPaths(allocator, &[_][]const u8{ config_dir, filename });
    return config_path;
}

/// Get the path for themes directory
pub fn getThemesDir(allocator: std.mem.Allocator) ConfigError![]u8 {
    const data_dir = try getDataDir(allocator);
    defer allocator.free(data_dir);
    
    const themes_path = try joinPaths(allocator, &[_][]const u8{ data_dir, "themes" });
    return themes_path;
}

/// Initialize configuration directories
pub fn initConfigDirs(allocator: std.mem.Allocator) ConfigError!void {
    // Create main config directory
    const config_dir = try getConfigDir(allocator);
    defer allocator.free(config_dir);
    try ensureDir(config_dir);
    
    // Create cache directory
    const cache_dir = try getCacheDir(allocator);
    defer allocator.free(cache_dir);
    try ensureDir(cache_dir);
    
    // Create log directory
    const log_dir = try getLogDir(allocator);
    defer allocator.free(log_dir);
    try ensureDir(log_dir);
    
    // Create themes directory
    const themes_dir = try getThemesDir(allocator);
    defer allocator.free(themes_dir);
    try ensureDir(themes_dir);
}

/// Expand Windows environment variables in a string
/// Supports %VAR% syntax and returns expanded string
pub fn expandEnvironmentVariables(allocator: std.mem.Allocator, input: []const u8) ConfigError![]u8 {
    // Convert input to UTF-16 for Windows API
    const input_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, input) catch {
        return ConfigError.OutOfMemory;
    };
    defer allocator.free(input_utf16);
    
    // First call to get required buffer size
    const required_size = c.ExpandEnvironmentStringsW(input_utf16.ptr, null, 0);
    if (required_size == 0) {
        return ConfigError.EnvironmentVariableNotFound;
    }
    
    // Allocate buffer for expanded string
    const expanded_utf16 = allocator.alloc(u16, required_size) catch {
        return ConfigError.OutOfMemory;
    };
    defer allocator.free(expanded_utf16);
    
    // Expand environment variables
    const actual_size = c.ExpandEnvironmentStringsW(input_utf16.ptr, expanded_utf16.ptr, required_size);
    if (actual_size == 0 or actual_size > required_size) {
        return ConfigError.EnvironmentVariableNotFound;
    }
    
    // Convert back to UTF-8 (exclude null terminator)
    const expanded_utf8 = std.unicode.utf16leToUtf8Alloc(allocator, expanded_utf16[0..actual_size - 1]) catch {
        return ConfigError.OutOfMemory;
    };
    
    return expanded_utf8;
}

/// Get an environment variable value
pub fn getEnvironmentVariable(allocator: std.mem.Allocator, name: []const u8) ConfigError!?[]u8 {
    // Convert name to UTF-16
    const name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, name) catch {
        return ConfigError.OutOfMemory;
    };
    defer allocator.free(name_utf16);
    
    // First call to get required buffer size
    const required_size = c.GetEnvironmentVariableW(name_utf16.ptr, null, 0);
    if (required_size == 0) {
        const last_error = c.GetLastError();
        if (last_error == c.ERROR_ENVVAR_NOT_FOUND) {
            return null; // Environment variable doesn't exist
        }
        return ConfigError.EnvironmentVariableNotFound;
    }
    
    // Allocate buffer for value
    const value_utf16 = allocator.alloc(u16, required_size) catch {
        return ConfigError.OutOfMemory;
    };
    defer allocator.free(value_utf16);
    
    // Get environment variable value
    const actual_size = c.GetEnvironmentVariableW(name_utf16.ptr, value_utf16.ptr, required_size);
    if (actual_size == 0 or actual_size >= required_size) {
        return ConfigError.EnvironmentVariableNotFound;
    }
    
    // Convert to UTF-8
    const value_utf8 = std.unicode.utf16leToUtf8Alloc(allocator, value_utf16[0..actual_size]) catch {
        return ConfigError.OutOfMemory;
    };
    
    return value_utf8;
}

/// Set an environment variable
pub fn setEnvironmentVariable(allocator: std.mem.Allocator, name: []const u8, value: ?[]const u8) ConfigError!void {
    // Convert name to UTF-16
    const name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, name) catch {
        return ConfigError.OutOfMemory;
    };
    defer allocator.free(name_utf16);
    
    var value_utf16: ?[]u16 = null;
    defer if (value_utf16) |v| allocator.free(v);
    
    var value_ptr: ?[*:0]const u16 = null;
    if (value) |v| {
        value_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, v) catch {
            return ConfigError.OutOfMemory;
        };
        value_ptr = value_utf16.?.ptr;
    }
    
    const result = c.SetEnvironmentVariableW(name_utf16.ptr, value_ptr);
    if (result == 0) {
        return ConfigError.EnvironmentVariableNotFound;
    }
}

/// Expand a path that may contain environment variables
pub fn expandPath(allocator: std.mem.Allocator, path: []const u8) ConfigError![]u8 {
    // Check if path contains environment variables (% characters)
    if (std.mem.indexOf(u8, path, "%") == null) {
        // No environment variables, just return a copy
        return allocator.dupe(u8, path) catch ConfigError.OutOfMemory;
    }
    
    // Expand environment variables
    const expanded = try expandEnvironmentVariables(allocator, path);
    
    // Normalize path separators
    const normalized = try normalizePath(allocator, expanded);
    allocator.free(expanded);
    
    return normalized;
}

/// Get common Windows environment variables
pub const WindowsEnvVars = struct {
    pub fn getUsername(allocator: std.mem.Allocator) ConfigError!?[]u8 {
        return getEnvironmentVariable(allocator, "USERNAME");
    }
    
    pub fn getUserProfile(allocator: std.mem.Allocator) ConfigError!?[]u8 {
        return getEnvironmentVariable(allocator, "USERPROFILE");
    }
    
    pub fn getComputerName(allocator: std.mem.Allocator) ConfigError!?[]u8 {
        return getEnvironmentVariable(allocator, "COMPUTERNAME");
    }
    
    pub fn getTempDir(allocator: std.mem.Allocator) ConfigError!?[]u8 {
        return getEnvironmentVariable(allocator, "TEMP");
    }
    
    pub fn getSystemRoot(allocator: std.mem.Allocator) ConfigError!?[]u8 {
        return getEnvironmentVariable(allocator, "SYSTEMROOT");
    }
    
    pub fn getProgramFiles(allocator: std.mem.Allocator) ConfigError!?[]u8 {
        return getEnvironmentVariable(allocator, "PROGRAMFILES");
    }
    
    pub fn getProgramFilesX86(allocator: std.mem.Allocator) ConfigError!?[]u8 {
        return getEnvironmentVariable(allocator, "PROGRAMFILES(X86)");
    }
    
    pub fn getPath(allocator: std.mem.Allocator) ConfigError!?[]u8 {
        return getEnvironmentVariable(allocator, "PATH");
    }
};

/// Parse PATH environment variable into individual directories
pub fn parsePathVariable(allocator: std.mem.Allocator, path_var: []const u8) ConfigError![][]u8 {
    var paths = std.ArrayList([]u8).init(allocator);
    defer paths.deinit();
    
    var iterator = std.mem.split(u8, path_var, ";");
    while (iterator.next()) |path| {
        if (path.len > 0) {
            const trimmed = std.mem.trim(u8, path, " \t");
            if (trimmed.len > 0) {
                const path_copy = allocator.dupe(u8, trimmed) catch {
                    // Clean up already allocated paths
                    for (paths.items) |p| {
                        allocator.free(p);
                    }
                    return ConfigError.OutOfMemory;
                };
                paths.append(path_copy) catch {
                    allocator.free(path_copy);
                    // Clean up already allocated paths
                    for (paths.items) |p| {
                        allocator.free(p);
                    }
                    return ConfigError.OutOfMemory;
                };
            }
        }
    }
    
    return paths.toOwnedSlice() catch ConfigError.OutOfMemory;
}

/// Free paths array returned by parsePathVariable
pub fn freePathArray(allocator: std.mem.Allocator, paths: [][]u8) void {
    for (paths) |path| {
        allocator.free(path);
    }
    allocator.free(paths);
}

/// Windows-specific default configuration values
pub const WindowsDefaults = struct {
    /// Get default shell for Windows
    pub fn getDefaultShell(allocator: std.mem.Allocator) ConfigError![]u8 {
        // Try PowerShell first (preferred)
        const powershell_paths = [_][]const u8{
            "C:\\Program Files\\PowerShell\\7\\pwsh.exe", // PowerShell 7
            "C:\\Windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe", // Windows PowerShell
        };
        
        for (powershell_paths) |path| {
            if (std.fs.cwd().access(path, .{})) {
                return allocator.dupe(u8, path) catch ConfigError.OutOfMemory;
            } else |_| {
                // Path doesn't exist, try next
                continue;
            }
        }
        
        // Fall back to cmd.exe
        const cmd_path = "C:\\Windows\\System32\\cmd.exe";
        if (std.fs.cwd().access(cmd_path, .{})) {
            return allocator.dupe(u8, cmd_path) catch ConfigError.OutOfMemory;
        } else |_| {
            // If even cmd.exe doesn't exist, something is very wrong
            return ConfigError.PathResolutionFailed;
        }
    }
    
    /// Get default font for Windows
    pub fn getDefaultFont() []const u8 {
        // Preferred fonts in order
        const preferred_fonts = [_][]const u8{
            "Cascadia Code",
            "Cascadia Mono",
            "Consolas",
            "Courier New",
        };
        
        // For now, just return the first preference
        // In a real implementation, we'd check font availability
        return preferred_fonts[0];
    }
    
    /// Get default font size
    pub fn getDefaultFontSize() f32 {
        return 12.0;
    }
    
    /// Get default window size
    pub fn getDefaultWindowSize() struct { width: u32, height: u32 } {
        return .{ .width = 1024, .height = 768 };
    }
    
    /// Get default theme based on Windows system theme
    pub fn getDefaultTheme(allocator: std.mem.Allocator) ConfigError![]u8 {
        // Try to detect Windows theme preference
        if (isWindowsDarkMode()) {
            return allocator.dupe(u8, "dark") catch ConfigError.OutOfMemory;
        } else {
            return allocator.dupe(u8, "light") catch ConfigError.OutOfMemory;
        }
    }
    
    /// Get default cursor style
    pub fn getDefaultCursorStyle() []const u8 {
        return "block";
    }
    
    /// Get default scrollback lines
    pub fn getDefaultScrollbackLines() u32 {
        return 10000;
    }
    
    /// Get default working directory
    pub fn getDefaultWorkingDirectory(allocator: std.mem.Allocator) ConfigError![]u8 {
        if (WindowsEnvVars.getUserProfile(allocator)) |profile| {
            return profile;
        } else |_| {
            // Fall back to C:\
            return allocator.dupe(u8, "C:\\") catch ConfigError.OutOfMemory;
        }
    }
};

/// Check if Windows is in dark mode
fn isWindowsDarkMode() bool {
    // Try to read Windows registry for theme preference
    var key: c.HKEY = undefined;
    const subkey = "SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";
    
    // Convert to UTF-16
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    
    const subkey_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, subkey) catch return false;
    
    const result = c.RegOpenKeyExW(
        c.HKEY_CURRENT_USER,
        subkey_utf16.ptr,
        0,
        c.KEY_READ,
        &key,
    );
    
    if (result != c.ERROR_SUCCESS) {
        return false; // Default to light mode if we can't read registry
    }
    defer _ = c.RegCloseKey(key);
    
    // Read AppsUseLightTheme value
    const value_name = "AppsUseLightTheme";
    const value_name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, value_name) catch return false;
    
    var value_type: c.DWORD = 0;
    var value_data: c.DWORD = 0;
    var value_size: c.DWORD = @sizeOf(c.DWORD);
    
    const query_result = c.RegQueryValueExW(
        key,
        value_name_utf16.ptr,
        null,
        &value_type,
        @ptrCast(&value_data),
        &value_size,
    );
    
    if (query_result == c.ERROR_SUCCESS and value_type == c.REG_DWORD) {
        // 0 = dark mode, 1 = light mode
        return value_data == 0;
    }
    
    return false; // Default to light mode
}

/// Create default configuration file
pub fn createDefaultConfig(allocator: std.mem.Allocator) ConfigError![]u8 {
    var config = std.ArrayList(u8).init(allocator);
    defer config.deinit();
    
    const writer = config.writer();
    
    // Write default configuration
    writer.print("# Ghostty Configuration File\n") catch return ConfigError.OutOfMemory;
    writer.print("# Generated for Windows\n\n") catch return ConfigError.OutOfMemory;
    
    // Shell configuration
    const default_shell = try WindowsDefaults.getDefaultShell(allocator);
    defer allocator.free(default_shell);
    writer.print("shell = \"{s}\"\n\n", .{default_shell}) catch return ConfigError.OutOfMemory;
    
    // Font configuration
    writer.print("font-family = \"{s}\"\n", .{WindowsDefaults.getDefaultFont()}) catch return ConfigError.OutOfMemory;
    writer.print("font-size = {d}\n\n", .{WindowsDefaults.getDefaultFontSize()}) catch return ConfigError.OutOfMemory;
    
    // Window configuration
    const window_size = WindowsDefaults.getDefaultWindowSize();
    writer.print("window-width = {d}\n", .{window_size.width}) catch return ConfigError.OutOfMemory;
    writer.print("window-height = {d}\n\n", .{window_size.height}) catch return ConfigError.OutOfMemory;
    
    // Theme configuration
    const default_theme = try WindowsDefaults.getDefaultTheme(allocator);
    defer allocator.free(default_theme);
    writer.print("theme = \"{s}\"\n\n", .{default_theme}) catch return ConfigError.OutOfMemory;
    
    // Cursor configuration
    writer.print("cursor-style = \"{s}\"\n\n", .{WindowsDefaults.getDefaultCursorStyle()}) catch return ConfigError.OutOfMemory;
    
    // Scrollback configuration
    writer.print("scrollback-lines = {d}\n\n", .{WindowsDefaults.getDefaultScrollbackLines()}) catch return ConfigError.OutOfMemory;
    
    // Working directory
    const default_cwd = try WindowsDefaults.getDefaultWorkingDirectory(allocator);
    defer allocator.free(default_cwd);
    writer.print("working-directory = \"{s}\"\n\n", .{default_cwd}) catch return ConfigError.OutOfMemory;
    
    // Windows-specific settings
    writer.print("# Windows-specific settings\n") catch return ConfigError.OutOfMemory;
    writer.print("window-decorations = true\n") catch return ConfigError.OutOfMemory;
    writer.print("window-opacity = 1.0\n") catch return ConfigError.OutOfMemory;
    writer.print("confirm-close-surface = false\n") catch return ConfigError.OutOfMemory;
    
    return config.toOwnedSlice() catch ConfigError.OutOfMemory;
}

/// Initialize default configuration on first launch
pub fn initDefaultConfig(allocator: std.mem.Allocator) ConfigError!void {
    // Ensure config directories exist
    try initConfigDirs(allocator);
    
    // Check if config file already exists
    const config_path = try getDefaultConfigPath(allocator);
    defer allocator.free(config_path);
    
    if (std.fs.cwd().access(config_path, .{})) {
        // Config file already exists, don't overwrite
        return;
    } else |_| {
        // Config file doesn't exist, create it
    }
    
    // Create default configuration content
    const config_content = try createDefaultConfig(allocator);
    defer allocator.free(config_content);
    
    // Write config file
    const config_file = std.fs.cwd().createFile(config_path, .{}) catch |err| switch (err) {
        error.AccessDenied => return ConfigError.AccessDenied,
        error.OutOfMemory => return ConfigError.OutOfMemory,
        else => return ConfigError.PathResolutionFailed,
    };
    defer config_file.close();
    
    config_file.writeAll(config_content) catch |err| switch (err) {
        error.AccessDenied => return ConfigError.AccessDenied,
        error.OutOfMemory => return ConfigError.OutOfMemory,
        else => return ConfigError.PathResolutionFailed,
    };
}

/// Windows theme detection and management
pub const ThemeManager = struct {
    allocator: std.mem.Allocator,
    current_theme: ?[]u8,
    
    pub fn init(allocator: std.mem.Allocator) ThemeManager {
        return ThemeManager{
            .allocator = allocator,
            .current_theme = null,
        };
    }
    
    pub fn deinit(self: *ThemeManager) void {
        if (self.current_theme) |theme| {
            self.allocator.free(theme);
        }
    }
    
    /// Detect current Windows system theme
    pub fn detectSystemTheme(self: *ThemeManager) ConfigError![]const u8 {
        if (self.current_theme) |theme| {
            self.allocator.free(theme);
        }
        
        if (isWindowsDarkMode()) {
            self.current_theme = self.allocator.dupe(u8, "dark") catch return ConfigError.OutOfMemory;
        } else {
            self.current_theme = self.allocator.dupe(u8, "light") catch return ConfigError.OutOfMemory;
        }
        
        return self.current_theme.?;
    }
    
    /// Check if system theme has changed
    pub fn hasThemeChanged(self: *ThemeManager) bool {
        const current_is_dark = isWindowsDarkMode();
        
        if (self.current_theme) |theme| {
            const stored_is_dark = std.mem.eql(u8, theme, "dark");
            return current_is_dark != stored_is_dark;
        }
        
        return true; // No stored theme, consider it changed
    }
    
    /// Get Windows accent color
    pub fn getAccentColor(self: *ThemeManager) ConfigError!?u32 {
        _ = self;
        
        var key: c.HKEY = undefined;
        const subkey = "SOFTWARE\\Microsoft\\Windows\\DWM";
        
        // Convert to UTF-16
        var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
        defer arena.deinit();
        const allocator = arena.allocator();
        
        const subkey_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, subkey) catch return ConfigError.OutOfMemory;
        
        const result = c.RegOpenKeyExW(
            c.HKEY_CURRENT_USER,
            subkey_utf16.ptr,
            0,
            c.KEY_READ,
            &key,
        );
        
        if (result != c.ERROR_SUCCESS) {
            return null; // Can't read registry
        }
        defer _ = c.RegCloseKey(key);
        
        // Read AccentColor value
        const value_name = "AccentColor";
        const value_name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, value_name) catch return ConfigError.OutOfMemory;
        
        var value_type: c.DWORD = 0;
        var value_data: c.DWORD = 0;
        var value_size: c.DWORD = @sizeOf(c.DWORD);
        
        const query_result = c.RegQueryValueExW(
            key,
            value_name_utf16.ptr,
            null,
            &value_type,
            @ptrCast(&value_data),
            &value_size,
        );
        
        if (query_result == c.ERROR_SUCCESS and value_type == c.REG_DWORD) {
            return value_data;
        }
        
        return null;
    }
    
    /// Convert Windows accent color to RGB
    pub fn accentColorToRGB(accent_color: u32) struct { r: u8, g: u8, b: u8 } {
        // Windows accent color is in ABGR format
        return .{
            .r = @intCast((accent_color >> 0) & 0xFF),
            .g = @intCast((accent_color >> 8) & 0xFF),
            .b = @intCast((accent_color >> 16) & 0xFF),
        };
    }
    
    /// Get Windows version for theme compatibility
    pub fn getWindowsVersion() struct { major: u32, minor: u32, build: u32 } {
        // This is a simplified version detection
        // In a real implementation, we'd use RtlGetVersion or GetVersionEx
        return .{ .major = 10, .minor = 0, .build = 19041 }; // Default to Windows 10
    }
    
    /// Check if Windows 11 styling is available
    pub fn isWindows11() bool {
        const version = getWindowsVersion();
        return version.major >= 10 and version.build >= 22000;
    }
    
    /// Check if acrylic effects are supported
    pub fn supportsAcrylic() bool {
        const version = getWindowsVersion();
        return version.major >= 10 and version.build >= 16299; // Fall Creators Update
    }
    
    /// Check if mica effects are supported (Windows 11)
    pub fn supportsMica() bool {
        return isWindows11();
    }
};

/// Theme change notification callback type
pub const ThemeChangeCallback = *const fn (new_theme: []const u8, user_data: ?*anyopaque) void;

/// Theme change monitor for detecting system theme changes
pub const ThemeMonitor = struct {
    allocator: std.mem.Allocator,
    theme_manager: ThemeManager,
    callback: ?ThemeChangeCallback,
    user_data: ?*anyopaque,
    monitoring: bool,
    
    pub fn init(allocator: std.mem.Allocator) ThemeMonitor {
        return ThemeMonitor{
            .allocator = allocator,
            .theme_manager = ThemeManager.init(allocator),
            .callback = null,
            .user_data = null,
            .monitoring = false,
        };
    }
    
    pub fn deinit(self: *ThemeMonitor) void {
        self.stopMonitoring();
        self.theme_manager.deinit();
    }
    
    /// Set callback for theme changes
    pub fn setCallback(self: *ThemeMonitor, callback: ThemeChangeCallback, user_data: ?*anyopaque) void {
        self.callback = callback;
        self.user_data = user_data;
    }
    
    /// Start monitoring for theme changes
    pub fn startMonitoring(self: *ThemeMonitor) ConfigError!void {
        if (self.monitoring) return;
        
        // Initialize current theme
        _ = try self.theme_manager.detectSystemTheme();
        self.monitoring = true;
        
        // In a real implementation, we'd register for registry change notifications
        // or WM_SETTINGCHANGE messages to detect theme changes
        // For now, this is a placeholder
    }
    
    /// Stop monitoring for theme changes
    pub fn stopMonitoring(self: *ThemeMonitor) void {
        self.monitoring = false;
        // Cleanup monitoring resources
    }
    
    /// Check for theme changes (call periodically)
    pub fn checkForChanges(self: *ThemeMonitor) ConfigError!void {
        if (!self.monitoring) return;
        
        if (self.theme_manager.hasThemeChanged()) {
            const new_theme = try self.theme_manager.detectSystemTheme();
            
            if (self.callback) |callback| {
                callback(new_theme, self.user_data);
            }
        }
    }
    
    /// Get current theme
    pub fn getCurrentTheme(self: *ThemeMonitor) ?[]const u8 {
        return self.theme_manager.current_theme;
    }
};