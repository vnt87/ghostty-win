//! WSL (Windows Subsystem for Linux) integration for Ghostty.
//! This module provides functionality to detect and interact with WSL distributions.

const std = @import("std");
const c = @import("c.zig");
const error_utils = @import("error.zig");

const log = std.log.scoped(.win32_wsl);

/// Information about a WSL distribution
pub const Distribution = struct {
    name: []const u8,
    version: u32,
    default: bool,
    running: bool,
};

/// WSL detection and management
pub const WSL = struct {
    allocator: std.mem.Allocator,
    distributions: std.ArrayList(Distribution),
    
    const Self = @This();
    
    pub fn init(allocator: std.mem.Allocator) Self {
        return .{
            .allocator = allocator,
            .distributions = std.ArrayList(Distribution).init(allocator),
        };
    }
    
    pub fn deinit(self: *Self) void {
        for (self.distributions.items) |dist| {
            self.allocator.free(dist.name);
        }
        self.distributions.deinit();
    }
    
    /// Detect installed WSL distributions
    pub fn detectDistributions(self: *Self) !void {
        // Clear existing distributions
        for (self.distributions.items) |dist| {
            self.allocator.free(dist.name);
        }
        self.distributions.clearRetainingCapacity();
        
        // Try to run 'wsl --list --verbose' to get distribution info
        const result = std.ChildProcess.exec(.{
            .allocator = self.allocator,
            .argv = &[_][]const u8{ "wsl", "--list", "--verbose" },
        }) catch |err| {
            log.warn("Failed to execute 'wsl --list --verbose': {}", .{err});
            return;
        };
        defer self.allocator.free(result.stdout);
        defer self.allocator.free(result.stderr);
        
        if (result.term.Exited != 0) {
            log.warn("WSL command failed with exit code: {}", .{result.term.Exited});
            return;
        }
        
        // Parse the output
        try self.parseWslListOutput(result.stdout);
        
        log.info("Detected {} WSL distributions", .{self.distributions.items.len});
    }
    
    /// Parse the output of 'wsl --list --verbose'
    fn parseWslListOutput(self: *Self, output: []const u8) !void {
        var lines = std.mem.split(u8, output, "\n");
        
        // Skip the header line
        _ = lines.next();
        
        while (lines.next()) |line| {
            const trimmed = std.mem.trim(u8, line, " \t\r\n");
            if (trimmed.len == 0) continue;
            
            // Parse line format: "  NAME                   STATE           VERSION"
            // or "* NAME                   STATE           VERSION" for default
            
            var is_default = false;
            var start_idx: usize = 0;
            
            if (std.mem.startsWith(u8, trimmed, "*")) {
                is_default = true;
                start_idx = 1;
            }
            
            // Skip whitespace after asterisk
            while (start_idx < trimmed.len and std.ascii.isWhitespace(trimmed[start_idx])) {
                start_idx += 1;
            }
            
            if (start_idx >= trimmed.len) continue;
            
            // Find the name (first word)
            var name_end = start_idx;
            while (name_end < trimmed.len and !std.ascii.isWhitespace(trimmed[name_end])) {
                name_end += 1;
            }
            
            if (name_end == start_idx) continue;
            
            const name = try self.allocator.dupe(u8, trimmed[start_idx..name_end]);
            
            // Find state and version (simplified parsing)
            var running = false;
            var version: u32 = 2; // Default to WSL 2
            
            // Look for "Running" in the line
            if (std.mem.indexOf(u8, trimmed, "Running") != null) {
                running = true;
            }
            
            // Look for version number
            if (std.mem.indexOf(u8, trimmed, "1") != null) {
                version = 1;
            }
            
            try self.distributions.append(.{
                .name = name,
                .version = version,
                .default = is_default,
                .running = running,
            });
            
            log.debug("Found WSL distribution: {} (v{}, default: {}, running: {})", .{
                name, version, is_default, running
            });
        }
    }
    
    /// Get the default WSL distribution
    pub fn getDefaultDistribution(self: *const Self) ?*const Distribution {
        for (self.distributions.items) |*dist| {
            if (dist.default) return dist;
        }
        return null;
    }
    
    /// Get a distribution by name
    pub fn getDistribution(self: *const Self, name: []const u8) ?*const Distribution {
        for (self.distributions.items) |*dist| {
            if (std.mem.eql(u8, dist.name, name)) return dist;
        }
        return null;
    }
    
    /// Check if WSL is available on the system
    pub fn isAvailable() bool {
        // Try to run 'wsl --help' to check if WSL is available
        var gpa = std.heap.GeneralPurposeAllocator(.{}){};
        defer _ = gpa.deinit();
        
        const result = std.ChildProcess.exec(.{
            .allocator = gpa.allocator(),
            .argv = &[_][]const u8{ "wsl", "--help" },
        }) catch {
            return false;
        };
        defer gpa.allocator().free(result.stdout);
        defer gpa.allocator().free(result.stderr);
        
        return result.term.Exited == 0;
    }
    
    /// Build command line for launching WSL
    pub fn buildWslCommand(
        self: *const Self,
        allocator: std.mem.Allocator,
        distribution: ?[]const u8,
        command: ?[]const u8,
    ) ![][]const u8 {
        var cmd = std.ArrayList([]const u8).init(allocator);
        errdefer cmd.deinit();
        
        try cmd.append("wsl");
        
        // Add distribution if specified
        if (distribution) |dist| {
            try cmd.append("--distribution");
            try cmd.append(dist);
        }
        
        // Add command if specified
        if (command) |cmd_str| {
            try cmd.append("--exec");
            try cmd.append(cmd_str);
        }
        
        return cmd.toOwnedSlice();
    }
};

/// Global WSL instance
var global_wsl: ?WSL = null;

/// Initialize global WSL detection
pub fn initGlobal(allocator: std.mem.Allocator) !void {
    if (global_wsl != null) return;
    
    global_wsl = WSL.init(allocator);
    try global_wsl.?.detectDistributions();
}

/// Deinitialize global WSL
pub fn deinitGlobal() void {
    if (global_wsl) |*wsl| {
        wsl.deinit();
        global_wsl = null;
    }
}

/// Get the global WSL instance
pub fn getGlobal() ?*WSL {
    return if (global_wsl) |*wsl| wsl else null;
}

/// Check if WSL is available and has distributions
pub fn hasDistributions() bool {
    if (getGlobal()) |wsl| {
        return wsl.distributions.items.len > 0;
    }
    return false;
}

/// Get the default distribution name
pub fn getDefaultDistributionName() ?[]const u8 {
    if (getGlobal()) |wsl| {
        if (wsl.getDefaultDistribution()) |dist| {
            return dist.name;
        }
    }
    return null;
}