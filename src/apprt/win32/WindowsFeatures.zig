//! Windows-specific features for Ghostty.
//! This module implements Windows Terminal color schemes, accent colors, theme detection, and Windows 11 styling.

const std = @import("std");
const c = @import("c.zig");
const config = @import("config.zig");
const error_handling = @import("error.zig");

/// Error types for Windows-specific features
pub const WindowsFeatureError = error{
    ColorSchemeParseError,
    RegistryAccessError,
    ThemeDetectionFailed,
    StylingNotSupported,
    OutOfMemory,
    FileNotFound,
} || error_handling.WindowsError;

/// Windows Terminal color scheme structure
pub const WindowsTerminalColorScheme = struct {
    name: []const u8,
    background: u32, // RGB color
    foreground: u32,
    cursor_color: u32,
    selection_background: u32,

    // Standard 16 colors
    black: u32,
    red: u32,
    green: u32,
    yellow: u32,
    blue: u32,
    purple: u32,
    cyan: u32,
    white: u32,
    bright_black: u32,
    bright_red: u32,
    bright_green: u32,
    bright_yellow: u32,
    bright_blue: u32,
    bright_purple: u32,
    bright_cyan: u32,
    bright_white: u32,

    pub fn deinit(self: *WindowsTerminalColorScheme, allocator: std.mem.Allocator) void {
        allocator.free(self.name);
    }
};

/// Windows Terminal color scheme manager
pub const ColorSchemeManager = struct {
    allocator: std.mem.Allocator,
    schemes: std.ArrayList(WindowsTerminalColorScheme),

    pub fn init(allocator: std.mem.Allocator) ColorSchemeManager {
        return ColorSchemeManager{
            .allocator = allocator,
            .schemes = std.ArrayList(WindowsTerminalColorScheme).init(allocator),
        };
    }

    pub fn deinit(self: *ColorSchemeManager) void {
        for (self.schemes.items) |*scheme| {
            scheme.deinit(self.allocator);
        }
        self.schemes.deinit();
    }

    /// Load Windows Terminal color schemes from settings.json
    pub fn loadWindowsTerminalSchemes(self: *ColorSchemeManager) WindowsFeatureError!void {
        // Get Windows Terminal settings path
        const settings_path = try self.getWindowsTerminalSettingsPath();
        defer self.allocator.free(settings_path);

        // Read settings file
        const settings_content = std.fs.cwd().readFileAlloc(self.allocator, settings_path, 1024 * 1024) catch |err| switch (err) {
            error.FileNotFound => return WindowsFeatureError.FileNotFound,
            error.OutOfMemory => return WindowsFeatureError.OutOfMemory,
            else => return WindowsFeatureError.ColorSchemeParseError,
        };
        defer self.allocator.free(settings_content);

        // Parse JSON and extract color schemes
        try self.parseColorSchemesFromJson(settings_content);
    }

    /// Get Windows Terminal settings.json path
    fn getWindowsTerminalSettingsPath(self: *ColorSchemeManager) WindowsFeatureError![]u8 {
        const appdata_path = config.getAppDataPath(self.allocator) catch {
            return WindowsFeatureError.OutOfMemory;
        };
        defer self.allocator.free(appdata_path);

        const settings_path = config.joinPaths(self.allocator, &[_][]const u8{
            appdata_path,
            "Microsoft",
            "Windows Terminal",
            "settings.json",
        }) catch {
            return WindowsFeatureError.OutOfMemory;
        };

        return settings_path;
    }

    /// Parse color schemes from Windows Terminal JSON
    fn parseColorSchemesFromJson(self: *ColorSchemeManager, json_content: []const u8) WindowsFeatureError!void {
        // This is a simplified JSON parser for color schemes
        // In a real implementation, we'd use a proper JSON parser

        var line_iterator = std.mem.split(u8, json_content, "\n");
        var in_schemes_section = false;
        var current_scheme: ?WindowsTerminalColorScheme = null;
        var scheme_name: ?[]u8 = null;

        while (line_iterator.next()) |line| {
            const trimmed = std.mem.trim(u8, line, " \t\r\n");

            // Look for schemes section
            if (std.mem.indexOf(u8, trimmed, "\"schemes\":") != null) {
                in_schemes_section = true;
                continue;
            }

            if (!in_schemes_section) continue;

            // End of schemes section
            if (std.mem.startsWith(u8, trimmed, "}") and current_scheme == null) {
                in_schemes_section = false;
                continue;
            }

            // Start of new scheme
            if (std.mem.startsWith(u8, trimmed, "{")) {
                current_scheme = WindowsTerminalColorScheme{
                    .name = "",
                    .background = 0x000000,
                    .foreground = 0xFFFFFF,
                    .cursor_color = 0xFFFFFF,
                    .selection_background = 0x404040,
                    .black = 0x000000,
                    .red = 0xFF0000,
                    .green = 0x00FF00,
                    .yellow = 0xFFFF00,
                    .blue = 0x0000FF,
                    .purple = 0xFF00FF,
                    .cyan = 0x00FFFF,
                    .white = 0xFFFFFF,
                    .bright_black = 0x808080,
                    .bright_red = 0xFF8080,
                    .bright_green = 0x80FF80,
                    .bright_yellow = 0xFFFF80,
                    .bright_blue = 0x8080FF,
                    .bright_purple = 0xFF80FF,
                    .bright_cyan = 0x80FFFF,
                    .bright_white = 0xFFFFFF,
                };
                continue;
            }

            // End of current scheme
            if (std.mem.startsWith(u8, trimmed, "}") and current_scheme != null) {
                if (scheme_name) |name| {
                    current_scheme.?.name = name;
                    self.schemes.append(current_scheme.?) catch {
                        self.allocator.free(name);
                        return WindowsFeatureError.OutOfMemory;
                    };
                    scheme_name = null;
                }
                current_scheme = null;
                continue;
            }

            // Parse scheme properties
            if (current_scheme != null) {
                if (self.parseColorProperty(trimmed, "name")) |name| {
                    scheme_name = self.allocator.dupe(u8, name) catch return WindowsFeatureError.OutOfMemory;
                } else if (self.parseColorProperty(trimmed, "background")) |color| {
                    current_scheme.?.background = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "foreground")) |color| {
                    current_scheme.?.foreground = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "cursorColor")) |color| {
                    current_scheme.?.cursor_color = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "selectionBackground")) |color| {
                    current_scheme.?.selection_background = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "black")) |color| {
                    current_scheme.?.black = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "red")) |color| {
                    current_scheme.?.red = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "green")) |color| {
                    current_scheme.?.green = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "yellow")) |color| {
                    current_scheme.?.yellow = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "blue")) |color| {
                    current_scheme.?.blue = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "purple")) |color| {
                    current_scheme.?.purple = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "cyan")) |color| {
                    current_scheme.?.cyan = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "white")) |color| {
                    current_scheme.?.white = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "brightBlack")) |color| {
                    current_scheme.?.bright_black = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "brightRed")) |color| {
                    current_scheme.?.bright_red = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "brightGreen")) |color| {
                    current_scheme.?.bright_green = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "brightYellow")) |color| {
                    current_scheme.?.bright_yellow = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "brightBlue")) |color| {
                    current_scheme.?.bright_blue = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "brightPurple")) |color| {
                    current_scheme.?.bright_purple = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "brightCyan")) |color| {
                    current_scheme.?.bright_cyan = self.parseHexColor(color);
                } else if (self.parseColorProperty(trimmed, "brightWhite")) |color| {
                    current_scheme.?.bright_white = self.parseHexColor(color);
                }
            }
        }
    }

    /// Parse a color property from JSON line
    fn parseColorProperty(self: *ColorSchemeManager, line: []const u8, property: []const u8) ?[]const u8 {
        _ = self;

        // Look for "property": "value" pattern
        const property_pattern = std.fmt.allocPrint(self.allocator, "\"{s}\":", .{property}) catch return null;
        defer self.allocator.free(property_pattern);

        if (std.mem.indexOf(u8, line, property_pattern)) |start| {
            const value_start = start + property_pattern.len;

            // Find the opening quote
            if (std.mem.indexOf(u8, line[value_start..], "\"")) |quote_start| {
                const quote_pos = value_start + quote_start + 1;

                // Find the closing quote
                if (std.mem.indexOf(u8, line[quote_pos..], "\"")) |quote_end| {
                    return line[quote_pos .. quote_pos + quote_end];
                }
            }
        }

        return null;
    }

    /// Parse hex color string to RGB value
    fn parseHexColor(self: *ColorSchemeManager, hex_str: []const u8) u32 {
        _ = self;

        // Remove # if present
        const clean_hex = if (std.mem.startsWith(u8, hex_str, "#")) hex_str[1..] else hex_str;

        return std.fmt.parseInt(u32, clean_hex, 16) catch 0x000000;
    }

    /// Get color scheme by name
    pub fn getScheme(self: *ColorSchemeManager, name: []const u8) ?*const WindowsTerminalColorScheme {
        for (self.schemes.items) |*scheme| {
            if (std.mem.eql(u8, scheme.name, name)) {
                return scheme;
            }
        }
        return null;
    }

    /// List all available color schemes
    pub fn listSchemes(self: *ColorSchemeManager) []const WindowsTerminalColorScheme {
        return self.schemes.items;
    }

    /// Export color scheme to Ghostty format
    pub fn exportToGhosttyFormat(self: *ColorSchemeManager, scheme: *const WindowsTerminalColorScheme) WindowsFeatureError![]u8 {
        var config_content = std.ArrayList(u8).init(self.allocator);
        defer config_content.deinit();

        const writer = config_content.writer();

        // Write Ghostty color configuration
        writer.print("# Ghostty color scheme: {s}\n", .{scheme.name}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("# Imported from Windows Terminal\n\n") catch return WindowsFeatureError.OutOfMemory;

        writer.print("background = #{:06x}\n", .{scheme.background}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("foreground = #{:06x}\n", .{scheme.foreground}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("cursor-color = #{:06x}\n", .{scheme.cursor_color}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("selection-background = #{:06x}\n\n", .{scheme.selection_background}) catch return WindowsFeatureError.OutOfMemory;

        // Standard colors
        writer.print("palette = 0=#{:06x}\n", .{scheme.black}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 1=#{:06x}\n", .{scheme.red}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 2=#{:06x}\n", .{scheme.green}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 3=#{:06x}\n", .{scheme.yellow}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 4=#{:06x}\n", .{scheme.blue}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 5=#{:06x}\n", .{scheme.purple}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 6=#{:06x}\n", .{scheme.cyan}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 7=#{:06x}\n", .{scheme.white}) catch return WindowsFeatureError.OutOfMemory;

        // Bright colors
        writer.print("palette = 8=#{:06x}\n", .{scheme.bright_black}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 9=#{:06x}\n", .{scheme.bright_red}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 10=#{:06x}\n", .{scheme.bright_green}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 11=#{:06x}\n", .{scheme.bright_yellow}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 12=#{:06x}\n", .{scheme.bright_blue}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 13=#{:06x}\n", .{scheme.bright_purple}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 14=#{:06x}\n", .{scheme.bright_cyan}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("palette = 15=#{:06x}\n", .{scheme.bright_white}) catch return WindowsFeatureError.OutOfMemory;

        return config_content.toOwnedSlice() catch WindowsFeatureError.OutOfMemory;
    }
};

/// Windows accent color manager
pub const AccentColorManager = struct {
    allocator: std.mem.Allocator,
    current_accent_color: ?u32,

    pub fn init(allocator: std.mem.Allocator) AccentColorManager {
        return AccentColorManager{
            .allocator = allocator,
            .current_accent_color = null,
        };
    }

    pub fn deinit(self: *AccentColorManager) void {
        _ = self;
    }

    /// Get Windows accent color from registry
    pub fn getAccentColor(self: *AccentColorManager) WindowsFeatureError!?u32 {
        var key: c.HKEY = undefined;
        const subkey = "SOFTWARE\\Microsoft\\Windows\\DWM";

        // Convert to UTF-16
        var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
        defer arena.deinit();
        const allocator = arena.allocator();

        const subkey_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, subkey) catch {
            return WindowsFeatureError.OutOfMemory;
        };

        const result = c.RegOpenKeyExW(
            c.HKEY_CURRENT_USER,
            subkey_utf16.ptr,
            0,
            c.KEY_READ,
            &key,
        );

        if (result != c.ERROR_SUCCESS) {
            return WindowsFeatureError.RegistryAccessError;
        }
        defer _ = c.RegCloseKey(key);

        // Read AccentColor value
        const value_name = "AccentColor";
        const value_name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, value_name) catch {
            return WindowsFeatureError.OutOfMemory;
        };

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
            self.current_accent_color = value_data;
            return value_data;
        }

        return null;
    }

    /// Get accent color with automatic fallback
    pub fn getAccentColorWithFallback(self: *AccentColorManager) u32 {
        if (self.getAccentColor()) |color| {
            if (color) |c| {
                return c;
            }
        } else |_| {}

        // Fallback to Windows 10 default blue
        return 0x0078D4;
    }

    /// Convert Windows accent color (ABGR) to RGB
    pub fn accentColorToRGB(accent_color: u32) struct { r: u8, g: u8, b: u8 } {
        return .{
            .r = @intCast((accent_color >> 0) & 0xFF),
            .g = @intCast((accent_color >> 8) & 0xFF),
            .b = @intCast((accent_color >> 16) & 0xFF),
        };
    }

    /// Convert RGB to hex string
    pub fn rgbToHex(self: *AccentColorManager, r: u8, g: u8, b: u8) WindowsFeatureError![]u8 {
        return std.fmt.allocPrint(self.allocator, "{:02x}{:02x}{:02x}", .{ r, g, b }) catch {
            return WindowsFeatureError.OutOfMemory;
        };
    }

    /// Get accent color as hex string
    pub fn getAccentColorHex(self: *AccentColorManager) WindowsFeatureError![]u8 {
        const accent_color = self.getAccentColorWithFallback();
        const rgb = accentColorToRGB(accent_color);
        return self.rgbToHex(rgb.r, rgb.g, rgb.b);
    }

    /// Generate accent color variations for UI
    pub fn generateAccentVariations(self: *AccentColorManager) WindowsFeatureError!AccentColorVariations {
        const base_color = self.getAccentColorWithFallback();
        const rgb = accentColorToRGB(base_color);

        // Generate lighter and darker variations
        const light_r = @min(255, @as(u16, rgb.r) + 40);
        const light_g = @min(255, @as(u16, rgb.g) + 40);
        const light_b = @min(255, @as(u16, rgb.b) + 40);

        const dark_r = @max(0, @as(i16, rgb.r) - 40);
        const dark_g = @max(0, @as(i16, rgb.g) - 40);
        const dark_b = @max(0, @as(i16, rgb.b) - 40);

        return AccentColorVariations{
            .base = base_color,
            .light = (@as(u32, @intCast(light_r)) << 0) | (@as(u32, @intCast(light_g)) << 8) | (@as(u32, @intCast(light_b)) << 16),
            .dark = (@as(u32, @intCast(dark_r)) << 0) | (@as(u32, @intCast(dark_g)) << 8) | (@as(u32, @intCast(dark_b)) << 16),
            .base_hex = try self.rgbToHex(rgb.r, rgb.g, rgb.b),
            .light_hex = try self.rgbToHex(@intCast(light_r), @intCast(light_g), @intCast(light_b)),
            .dark_hex = try self.rgbToHex(@intCast(dark_r), @intCast(dark_g), @intCast(dark_b)),
        };
    }

    /// Apply accent color to UI elements
    pub fn applyAccentColorToConfig(self: *AccentColorManager, config_content: []const u8) WindowsFeatureError![]u8 {
        const variations = try self.generateAccentVariations();
        defer variations.deinit(self.allocator);

        var modified_config = std.ArrayList(u8).init(self.allocator);
        defer modified_config.deinit();

        const writer = modified_config.writer();

        // Add accent color configuration
        writer.print("# Windows accent color integration\n") catch return WindowsFeatureError.OutOfMemory;
        writer.print("# Base accent color: #{s}\n", .{variations.base_hex}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("accent-color = #{s}\n", .{variations.base_hex}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("accent-color-light = #{s}\n", .{variations.light_hex}) catch return WindowsFeatureError.OutOfMemory;
        writer.print("accent-color-dark = #{s}\n\n", .{variations.dark_hex}) catch return WindowsFeatureError.OutOfMemory;

        // Append original config
        writer.writeAll(config_content) catch return WindowsFeatureError.OutOfMemory;

        return modified_config.toOwnedSlice() catch WindowsFeatureError.OutOfMemory;
    }

    /// Check if accent color has changed
    pub fn hasAccentColorChanged(self: *AccentColorManager) bool {
        const current_color = self.getAccentColorWithFallback();

        if (self.current_accent_color) |stored_color| {
            return current_color != stored_color;
        }

        return true; // No stored color, consider it changed
    }

    /// Update stored accent color
    pub fn updateAccentColor(self: *AccentColorManager) WindowsFeatureError!void {
        self.current_accent_color = self.getAccentColorWithFallback();
    }
};

/// Accent color variations for UI theming
pub const AccentColorVariations = struct {
    base: u32,
    light: u32,
    dark: u32,
    base_hex: []u8,
    light_hex: []u8,
    dark_hex: []u8,

    pub fn deinit(self: *const AccentColorVariations, allocator: std.mem.Allocator) void {
        allocator.free(self.base_hex);
        allocator.free(self.light_hex);
        allocator.free(self.dark_hex);
    }
};

/// Windows theme detection and management
pub const ThemeDetector = struct {
    allocator: std.mem.Allocator,
    current_theme: ?WindowsTheme,

    pub fn init(allocator: std.mem.Allocator) ThemeDetector {
        return ThemeDetector{
            .allocator = allocator,
            .current_theme = null,
        };
    }

    pub fn deinit(self: *ThemeDetector) void {
        _ = self;
    }

    /// Detect current Windows theme (dark/light mode)
    pub fn detectTheme(self: *ThemeDetector) WindowsFeatureError!WindowsTheme {
        // Check Apps theme preference
        const apps_theme = self.getAppsTheme() catch WindowsTheme.Light;

        // Check System theme preference
        const system_theme = self.getSystemTheme() catch WindowsTheme.Light;

        // Apps theme takes precedence for terminal applications
        const detected_theme = apps_theme;
        self.current_theme = detected_theme;

        return detected_theme;
    }

    /// Get Apps theme preference from registry
    fn getAppsTheme(self: *ThemeDetector) WindowsFeatureError!WindowsTheme {
        _ = self;

        var key: c.HKEY = undefined;
        const subkey = "SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";

        var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
        defer arena.deinit();
        const allocator = arena.allocator();

        const subkey_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, subkey) catch {
            return WindowsFeatureError.OutOfMemory;
        };

        const result = c.RegOpenKeyExW(
            c.HKEY_CURRENT_USER,
            subkey_utf16.ptr,
            0,
            c.KEY_READ,
            &key,
        );

        if (result != c.ERROR_SUCCESS) {
            return WindowsFeatureError.RegistryAccessError;
        }
        defer _ = c.RegCloseKey(key);

        // Read AppsUseLightTheme value
        const value_name = "AppsUseLightTheme";
        const value_name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, value_name) catch {
            return WindowsFeatureError.OutOfMemory;
        };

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
            return if (value_data == 0) WindowsTheme.Dark else WindowsTheme.Light;
        }

        return WindowsFeatureError.RegistryAccessError;
    }

    /// Get System theme preference from registry
    fn getSystemTheme(self: *ThemeDetector) WindowsFeatureError!WindowsTheme {
        _ = self;

        var key: c.HKEY = undefined;
        const subkey = "SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";

        var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
        defer arena.deinit();
        const allocator = arena.allocator();

        const subkey_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, subkey) catch {
            return WindowsFeatureError.OutOfMemory;
        };

        const result = c.RegOpenKeyExW(
            c.HKEY_CURRENT_USER,
            subkey_utf16.ptr,
            0,
            c.KEY_READ,
            &key,
        );

        if (result != c.ERROR_SUCCESS) {
            return WindowsFeatureError.RegistryAccessError;
        }
        defer _ = c.RegCloseKey(key);

        // Read SystemUsesLightTheme value
        const value_name = "SystemUsesLightTheme";
        const value_name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(allocator, value_name) catch {
            return WindowsFeatureError.OutOfMemory;
        };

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
            return if (value_data == 0) WindowsTheme.Dark else WindowsTheme.Light;
        }

        return WindowsFeatureError.RegistryAccessError;
    }

    /// Check if theme has changed since last detection
    pub fn hasThemeChanged(self: *ThemeDetector) bool {
        const current_theme = self.detectTheme() catch return false;

        if (self.current_theme) |stored_theme| {
            return current_theme != stored_theme;
        }

        return true; // No stored theme, consider it changed
    }

    /// Get current theme
    pub fn getCurrentTheme(self: *ThemeDetector) WindowsTheme {
        return self.current_theme orelse WindowsTheme.Light;
    }

    /// Apply theme to configuration
    pub fn applyThemeToConfig(self: *ThemeDetector, base_config: []const u8) WindowsFeatureError![]u8 {
        const theme = try self.detectTheme();

        var config = std.ArrayList(u8).init(self.allocator);
        defer config.deinit();

        const writer = config.writer();

        // Add theme configuration
        writer.print("# Windows theme integration\n") catch return WindowsFeatureError.OutOfMemory;
        writer.print("# Detected theme: {s}\n", .{@tagName(theme)}) catch return WindowsFeatureError.OutOfMemory;

        switch (theme) {
            .Dark => {
                writer.print("theme = \"dark\"\n") catch return WindowsFeatureError.OutOfMemory;
                writer.print("background = #1e1e1e\n") catch return WindowsFeatureError.OutOfMemory;
                writer.print("foreground = #ffffff\n") catch return WindowsFeatureError.OutOfMemory;
            },
            .Light => {
                writer.print("theme = \"light\"\n") catch return WindowsFeatureError.OutOfMemory;
                writer.print("background = #ffffff\n") catch return WindowsFeatureError.OutOfMemory;
                writer.print("foreground = #000000\n") catch return WindowsFeatureError.OutOfMemory;
            },
        }

        writer.print("\n") catch return WindowsFeatureError.OutOfMemory;

        // Append original config
        writer.writeAll(base_config) catch return WindowsFeatureError.OutOfMemory;

        return config.toOwnedSlice() catch WindowsFeatureError.OutOfMemory;
    }

    /// Get theme-appropriate colors
    pub fn getThemeColors(self: *ThemeDetector) WindowsFeatureError!ThemeColors {
        const theme = try self.detectTheme();

        return switch (theme) {
            .Dark => ThemeColors{
                .background = 0x1e1e1e,
                .foreground = 0xffffff,
                .accent = 0x0078d4,
                .border = 0x404040,
                .selection = 0x264f78,
            },
            .Light => ThemeColors{
                .background = 0xffffff,
                .foreground = 0x000000,
                .accent = 0x0078d4,
                .border = 0xcccccc,
                .selection = 0xadd6ff,
            },
        };
    }
};

/// Windows theme types
pub const WindowsTheme = enum {
    Light,
    Dark,
};

/// Theme-appropriate color palette
pub const ThemeColors = struct {
    background: u32,
    foreground: u32,
    accent: u32,
    border: u32,
    selection: u32,
};

/// Theme change monitor
pub const ThemeMonitor = struct {
    allocator: std.mem.Allocator,
    detector: ThemeDetector,
    callback: ?ThemeChangeCallback,
    user_data: ?*anyopaque,
    monitoring: bool,

    pub fn init(allocator: std.mem.Allocator) ThemeMonitor {
        return ThemeMonitor{
            .allocator = allocator,
            .detector = ThemeDetector.init(allocator),
            .callback = null,
            .user_data = null,
            .monitoring = false,
        };
    }

    pub fn deinit(self: *ThemeMonitor) void {
        self.detector.deinit();
    }

    /// Set callback for theme changes
    pub fn setCallback(self: *ThemeMonitor, callback: ThemeChangeCallback, user_data: ?*anyopaque) void {
        self.callback = callback;
        self.user_data = user_data;
    }

    /// Start monitoring for theme changes
    pub fn startMonitoring(self: *ThemeMonitor) WindowsFeatureError!void {
        if (self.monitoring) return;

        // Initialize current theme
        _ = try self.detector.detectTheme();
        self.monitoring = true;

        // In a real implementation, we'd register for registry change notifications
        // or WM_SETTINGCHANGE messages to detect theme changes
    }

    /// Stop monitoring
    pub fn stopMonitoring(self: *ThemeMonitor) void {
        self.monitoring = false;
    }

    /// Check for theme changes (call periodically)
    pub fn checkForChanges(self: *ThemeMonitor) WindowsFeatureError!void {
        if (!self.monitoring) return;

        if (self.detector.hasThemeChanged()) {
            const new_theme = try self.detector.detectTheme();

            if (self.callback) |callback| {
                callback(new_theme, self.user_data);
            }
        }
    }

    /// Get current theme
    pub fn getCurrentTheme(self: *ThemeMonitor) WindowsTheme {
        return self.detector.getCurrentTheme();
    }
};

/// Theme change callback type
pub const ThemeChangeCallback = *const fn (new_theme: WindowsTheme, user_data: ?*anyopaque) void;

/// Windows power management
pub const PowerManager = struct {
    allocator: std.mem.Allocator,
    power_state: PowerState,
    callback: ?PowerStateCallback,
    user_data: ?*anyopaque,

    pub fn init(allocator: std.mem.Allocator) PowerManager {
        return PowerManager{
            .allocator = allocator,
            .power_state = PowerState.Active,
            .callback = null,
            .user_data = null,
        };
    }

    pub fn deinit(self: *PowerManager) void {
        _ = self;
    }

    /// Set callback for power state changes
    pub fn setCallback(self: *PowerManager, callback: PowerStateCallback, user_data: ?*anyopaque) void {
        self.callback = callback;
        self.user_data = user_data;
    }

    /// Handle WM_POWERBROADCAST message
    pub fn handlePowerBroadcast(self: *PowerManager, wparam: c.WPARAM, lparam: c.LPARAM) WindowsFeatureError!void {
        _ = lparam;

        const power_event = @as(u32, @intCast(wparam));

        switch (power_event) {
            c.PBT_APMSUSPEND => {
                // System is suspending
                self.power_state = PowerState.Suspended;
                if (self.callback) |callback| {
                    callback(PowerState.Suspended, self.user_data);
                }
            },
            c.PBT_APMRESUMEAUTOMATIC => {
                // System is resuming from suspend
                self.power_state = PowerState.Active;
                if (self.callback) |callback| {
                    callback(PowerState.Active, self.user_data);
                }
            },
            c.PBT_APMRESUMESUSPEND => {
                // System is resuming from suspend (user-initiated)
                self.power_state = PowerState.Active;
                if (self.callback) |callback| {
                    callback(PowerState.Active, self.user_data);
                }
            },
            c.PBT_POWERSETTINGCHANGE => {
                // Power setting changed
                if (self.callback) |callback| {
                    callback(PowerState.SettingChanged, self.user_data);
                }
            },
            else => {
                // Other power events
            },
        }
    }

    /// Get current power state
    pub fn getPowerState(self: *PowerManager) PowerState {
        return self.power_state;
    }

    /// Check if system is on battery power
    pub fn isOnBattery(self: *PowerManager) WindowsFeatureError!bool {
        _ = self;

        var system_power_status: c.SYSTEM_POWER_STATUS = undefined;
        const result = c.GetSystemPowerStatus(&system_power_status);

        if (result == 0) {
            return WindowsFeatureError.RegistryAccessError;
        }

        return system_power_status.ACLineStatus == 0; // 0 = offline (on battery)
    }

    /// Get battery percentage
    pub fn getBatteryPercentage(self: *PowerManager) WindowsFeatureError!?u8 {
        _ = self;

        var system_power_status: c.SYSTEM_POWER_STATUS = undefined;
        const result = c.GetSystemPowerStatus(&system_power_status);

        if (result == 0) {
            return WindowsFeatureError.RegistryAccessError;
        }

        if (system_power_status.BatteryLifePercent == 255) {
            return null; // Unknown battery status
        }

        return system_power_status.BatteryLifePercent;
    }

    /// Optimize performance based on power state
    pub fn optimizeForPowerState(self: *PowerManager) PowerOptimizations {
        return switch (self.power_state) {
            .Active => PowerOptimizations{
                .reduce_rendering = false,
                .lower_refresh_rate = false,
                .disable_animations = false,
                .reduce_background_activity = false,
            },
            .Suspended => PowerOptimizations{
                .reduce_rendering = true,
                .lower_refresh_rate = true,
                .disable_animations = true,
                .reduce_background_activity = true,
            },
            .SettingChanged => blk: {
                // Check if on battery and optimize accordingly
                const on_battery = self.isOnBattery() catch false;
                break :blk PowerOptimizations{
                    .reduce_rendering = on_battery,
                    .lower_refresh_rate = on_battery,
                    .disable_animations = on_battery,
                    .reduce_background_activity = on_battery,
                };
            },
        };
    }

    /// Register for power notifications
    pub fn registerForPowerNotifications(self: *PowerManager, hwnd: c.HWND) WindowsFeatureError!void {
        _ = self;

        // Register for power setting notifications
        const power_setting_guid = c.GUID{
            .Data1 = 0x245d8541,
            .Data2 = 0x3943,
            .Data3 = 0x4422,
            .Data4 = .{ 0xb0, 0x25, 0x13, 0xa7, 0x84, 0xf6, 0x79, 0xb7 },
        };

        const notification_handle = c.RegisterPowerSettingNotification(
            hwnd,
            &power_setting_guid,
            c.DEVICE_NOTIFY_WINDOW_HANDLE,
        );

        if (notification_handle == null) {
            return WindowsFeatureError.RegistryAccessError;
        }

        // Store handle for cleanup (in a real implementation)
        _ = notification_handle;
    }
};

/// Power states
pub const PowerState = enum {
    Active,
    Suspended,
    SettingChanged,
};

/// Power optimization settings
pub const PowerOptimizations = struct {
    reduce_rendering: bool,
    lower_refresh_rate: bool,
    disable_animations: bool,
    reduce_background_activity: bool,
};

/// Power state change callback
pub const PowerStateCallback = *const fn (new_state: PowerState, user_data: ?*anyopaque) void;

/// Windows 11 styling and modern window effects
pub const Windows11Styling = struct {
    allocator: std.mem.Allocator,
    is_windows11: bool,

    pub fn init(allocator: std.mem.Allocator) Windows11Styling {
        return Windows11Styling{
            .allocator = allocator,
            .is_windows11 = detectWindows11(),
        };
    }

    pub fn deinit(self: *Windows11Styling) void {
        _ = self;
    }

    /// Detect if running on Windows 11
    fn detectWindows11() bool {
        // Get Windows version
        var version_info: c.OSVERSIONINFOW = undefined;
        version_info.dwOSVersionInfoSize = @sizeOf(c.OSVERSIONINFOW);

        // Note: GetVersionExW is deprecated, but we'll use it for simplicity
        // In a real implementation, we'd use RtlGetVersion
        const result = c.GetVersionExW(&version_info);
        if (result == 0) {
            return false; // Assume not Windows 11 if we can't detect
        }

        // Windows 11 is version 10.0 with build number >= 22000
        return version_info.dwMajorVersion >= 10 and
            version_info.dwBuildNumber >= 22000;
    }

    /// Apply Windows 11 rounded corners to window
    pub fn applyRoundedCorners(self: *Windows11Styling, hwnd: c.HWND) WindowsFeatureError!void {
        if (!self.is_windows11) {
            return; // Not supported on older Windows versions
        }

        // Set window corner preference to rounded
        const corner_preference = c.DWM_WINDOW_CORNER_PREFERENCE.DWMWCP_ROUND;
        const hr = c.DwmSetWindowAttribute(
            hwnd,
            c.DWMWA_WINDOW_CORNER_PREFERENCE,
            &corner_preference,
            @sizeOf(c.DWM_WINDOW_CORNER_PREFERENCE),
        );

        try error_handling.hresultToError(hr);
    }

    /// Apply mica effect to window background
    pub fn applyMicaEffect(self: *Windows11Styling, hwnd: c.HWND) WindowsFeatureError!void {
        if (!self.is_windows11) {
            return WindowsFeatureError.StylingNotSupported;
        }

        // Enable mica backdrop
        const mica_type = c.DWM_SYSTEMBACKDROP_TYPE.DWMSBT_MAINWINDOW;
        const hr = c.DwmSetWindowAttribute(
            hwnd,
            c.DWMWA_SYSTEMBACKDROP_TYPE,
            &mica_type,
            @sizeOf(c.DWM_SYSTEMBACKDROP_TYPE),
        );

        try error_handling.hresultToError(hr);
    }

    /// Apply acrylic effect to window background
    pub fn applyAcrylicEffect(self: *Windows11Styling, hwnd: c.HWND) WindowsFeatureError!void {
        _ = self;

        // Enable acrylic backdrop
        const acrylic_type = c.DWM_SYSTEMBACKDROP_TYPE.DWMSBT_TRANSIENTWINDOW;
        const hr = c.DwmSetWindowAttribute(
            hwnd,
            c.DWMWA_SYSTEMBACKDROP_TYPE,
            &acrylic_type,
            @sizeOf(c.DWM_SYSTEMBACKDROP_TYPE),
        );

        try error_handling.hresultToError(hr);
    }

    /// Set window title bar color
    pub fn setTitleBarColor(self: *Windows11Styling, hwnd: c.HWND, color: u32) WindowsFeatureError!void {
        _ = self;

        // Set caption color
        const hr = c.DwmSetWindowAttribute(
            hwnd,
            c.DWMWA_CAPTION_COLOR,
            &color,
            @sizeOf(u32),
        );

        try error_handling.hresultToError(hr);
    }

    /// Set window border color
    pub fn setBorderColor(self: *Windows11Styling, hwnd: c.HWND, color: u32) WindowsFeatureError!void {
        _ = self;

        // Set border color
        const hr = c.DwmSetWindowAttribute(
            hwnd,
            c.DWMWA_BORDER_COLOR,
            &color,
            @sizeOf(u32),
        );

        try error_handling.hresultToError(hr);
    }

    /// Enable immersive dark mode for window
    pub fn enableDarkMode(self: *Windows11Styling, hwnd: c.HWND, enable: bool) WindowsFeatureError!void {
        _ = self;

        const dark_mode_enabled: c.BOOL = if (enable) c.TRUE else c.FALSE;
        const hr = c.DwmSetWindowAttribute(
            hwnd,
            c.DWMWA_USE_IMMERSIVE_DARK_MODE,
            &dark_mode_enabled,
            @sizeOf(c.BOOL),
        );

        try error_handling.hresultToError(hr);
    }

    /// Apply complete Windows 11 styling
    pub fn applyWindows11Styling(self: *Windows11Styling, hwnd: c.HWND, theme: WindowsTheme, accent_color: u32) WindowsFeatureError!void {
        if (!self.is_windows11) {
            return; // Gracefully handle older Windows versions
        }

        // Apply rounded corners
        self.applyRoundedCorners(hwnd) catch |err| {
            std.log.warn("Failed to apply rounded corners: {}", .{err});
        };

        // Apply backdrop effect (prefer mica on Windows 11)
        self.applyMicaEffect(hwnd) catch |err| {
            std.log.warn("Failed to apply mica effect, trying acrylic: {}", .{err});
            self.applyAcrylicEffect(hwnd) catch |acrylic_err| {
                std.log.warn("Failed to apply acrylic effect: {}", .{acrylic_err});
            };
        };

        // Enable dark mode if appropriate
        const enable_dark = theme == WindowsTheme.Dark;
        self.enableDarkMode(hwnd, enable_dark) catch |err| {
            std.log.warn("Failed to set dark mode: {}", .{err});
        };

        // Set title bar color based on theme
        const title_bar_color = switch (theme) {
            .Dark => 0x202020, // Dark gray
            .Light => 0xF0F0F0, // Light gray
        };

        self.setTitleBarColor(hwnd, title_bar_color) catch |err| {
            std.log.warn("Failed to set title bar color: {}", .{err});
        };

        // Set border color to accent color
        self.setBorderColor(hwnd, accent_color) catch |err| {
            std.log.warn("Failed to set border color: {}", .{err});
        };
    }

    /// Check if Windows 11 features are supported
    pub fn isWindows11(self: *Windows11Styling) bool {
        return self.is_windows11;
    }

    /// Check if mica effect is supported
    pub fn supportsMica(self: *Windows11Styling) bool {
        return self.is_windows11;
    }

    /// Check if acrylic effect is supported
    pub fn supportsAcrylic(self: *Windows11Styling) bool {
        // Acrylic is supported on Windows 10 Fall Creators Update and later
        return true; // Simplified - assume support
    }

    /// Get recommended backdrop type for current Windows version
    pub fn getRecommendedBackdrop(self: *Windows11Styling) BackdropType {
        if (self.is_windows11) {
            return BackdropType.Mica;
        } else {
            return BackdropType.Acrylic;
        }
    }
};

/// Window backdrop types
pub const BackdropType = enum {
    None,
    Acrylic,
    Mica,
};

/// Complete Windows styling manager
pub const WindowsStylingManager = struct {
    allocator: std.mem.Allocator,
    windows11_styling: Windows11Styling,
    theme_detector: ThemeDetector,
    accent_manager: AccentColorManager,

    pub fn init(allocator: std.mem.Allocator) WindowsStylingManager {
        return WindowsStylingManager{
            .allocator = allocator,
            .windows11_styling = Windows11Styling.init(allocator),
            .theme_detector = ThemeDetector.init(allocator),
            .accent_manager = AccentColorManager.init(allocator),
        };
    }

    pub fn deinit(self: *WindowsStylingManager) void {
        self.windows11_styling.deinit();
        self.theme_detector.deinit();
        self.accent_manager.deinit();
    }

    /// Apply complete Windows styling to a window
    pub fn applyCompleteWindowStyling(self: *WindowsStylingManager, hwnd: c.HWND) WindowsFeatureError!void {
        // Detect current theme
        const theme = try self.theme_detector.detectTheme();

        // Get accent color
        const accent_color = self.accent_manager.getAccentColorWithFallback();

        // Apply Windows 11 styling if supported
        try self.windows11_styling.applyWindows11Styling(hwnd, theme, accent_color);
    }

    /// Update window styling when theme changes
    pub fn updateWindowStyling(self: *WindowsStylingManager, hwnd: c.HWND) WindowsFeatureError!void {
        try self.applyCompleteWindowStyling(hwnd);
    }

    /// Check if modern styling is supported
    pub fn supportsModernStyling(self: *WindowsStylingManager) bool {
        return self.windows11_styling.isWindows11();
    }
};
