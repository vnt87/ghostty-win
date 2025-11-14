//! Memory optimization utilities for Windows
//! Provides object pooling, memory pressure monitoring, and allocation optimization

const std = @import("std");
const c = @import("c.zig");
const Allocator = std.mem.Allocator;

const log = std.log.scoped(.win32_memory);

/// Generic object pool for reusing allocations
pub fn ObjectPool(comptime T: type) type {
    return struct {
        const Self = @This();

        /// Pool of available objects
        available: std.ArrayList(*T),

        /// All allocated objects (for cleanup)
        all_objects: std.ArrayList(*T),

        /// Allocator
        allocator: Allocator,

        /// Maximum pool size (0 = unlimited)
        max_size: usize,

        pub fn init(allocator: Allocator, max_size: usize) Self {
            return Self{
                .available = std.ArrayList(*T).init(allocator),
                .all_objects = std.ArrayList(*T).init(allocator),
                .allocator = allocator,
                .max_size = max_size,
            };
        }

        pub fn deinit(self: *Self) void {
            // Free all allocated objects
            for (self.all_objects.items) |obj| {
                self.allocator.destroy(obj);
            }
            self.available.deinit();
            self.all_objects.deinit();
        }

        /// Acquire an object from the pool or allocate a new one
        pub fn acquire(self: *Self) !*T {
            if (self.available.popOrNull()) |obj| {
                return obj;
            }

            // No available objects, allocate a new one
            const obj = try self.allocator.create(T);
            try self.all_objects.append(obj);
            return obj;
        }

        /// Return an object to the pool
        pub fn release(self: *Self, obj: *T) !void {
            // Check if we're at max capacity
            if (self.max_size > 0 and self.available.items.len >= self.max_size) {
                // Pool is full, just destroy the object
                // Remove from all_objects list
                for (self.all_objects.items, 0..) |item, i| {
                    if (item == obj) {
                        _ = self.all_objects.swapRemove(i);
                        break;
                    }
                }
                self.allocator.destroy(obj);
                return;
            }

            try self.available.append(obj);
        }

        /// Get pool statistics
        pub fn getStats(self: *const Self) PoolStats {
            return PoolStats{
                .total_objects = self.all_objects.items.len,
                .available_objects = self.available.items.len,
                .in_use_objects = self.all_objects.items.len - self.available.items.len,
            };
        }
    };
}

pub const PoolStats = struct {
    total_objects: usize,
    available_objects: usize,
    in_use_objects: usize,
};

/// Memory pressure level
pub const MemoryPressure = enum {
    low,
    medium,
    high,
    critical,
};

/// Memory pressure monitor for Windows
pub const MemoryPressureMonitor = struct {
    /// Last known memory status
    last_status: c.MEMORYSTATUSEX,

    /// Threshold percentages for pressure levels
    medium_threshold: u32 = 70, // 70% memory used
    high_threshold: u32 = 85, // 85% memory used
    critical_threshold: u32 = 95, // 95% memory used

    pub fn init() MemoryPressureMonitor {
        var status: c.MEMORYSTATUSEX = undefined;
        status.dwLength = @sizeOf(c.MEMORYSTATUSEX);
        _ = c.GlobalMemoryStatusEx(&status);

        return MemoryPressureMonitor{
            .last_status = status,
        };
    }

    /// Update memory status and return current pressure level
    pub fn checkPressure(self: *MemoryPressureMonitor) MemoryPressure {
        self.last_status.dwLength = @sizeOf(c.MEMORYSTATUSEX);
        _ = c.GlobalMemoryStatusEx(&self.last_status);

        const memory_load = self.last_status.dwMemoryLoad;

        if (memory_load >= self.critical_threshold) {
            return .critical;
        } else if (memory_load >= self.high_threshold) {
            return .high;
        } else if (memory_load >= self.medium_threshold) {
            return .medium;
        } else {
            return .low;
        }
    }

    /// Get current memory usage statistics
    pub fn getStats(self: *const MemoryPressureMonitor) MemoryStats {
        return MemoryStats{
            .total_physical_mb = self.last_status.ullTotalPhys / (1024 * 1024),
            .available_physical_mb = self.last_status.ullAvailPhys / (1024 * 1024),
            .memory_load_percent = self.last_status.dwMemoryLoad,
            .total_virtual_mb = self.last_status.ullTotalVirtual / (1024 * 1024),
            .available_virtual_mb = self.last_status.ullAvailVirtual / (1024 * 1024),
        };
    }

    /// Check if we should trigger aggressive cleanup
    pub fn shouldCleanup(self: *MemoryPressureMonitor) bool {
        const pressure = self.checkPressure();
        return pressure == .high or pressure == .critical;
    }
};

pub const MemoryStats = struct {
    total_physical_mb: u64,
    available_physical_mb: u64,
    memory_load_percent: u32,
    total_virtual_mb: u64,
    available_virtual_mb: u64,
};

/// Arena allocator with automatic cleanup on memory pressure
pub const PressureAwareArena = struct {
    arena: std.heap.ArenaAllocator,
    monitor: *MemoryPressureMonitor,
    cleanup_threshold: MemoryPressure,

    pub fn init(child_allocator: Allocator, monitor: *MemoryPressureMonitor) PressureAwareArena {
        return PressureAwareArena{
            .arena = std.heap.ArenaAllocator.init(child_allocator),
            .monitor = monitor,
            .cleanup_threshold = .high,
        };
    }

    pub fn deinit(self: *PressureAwareArena) void {
        self.arena.deinit();
    }

    pub fn allocator(self: *PressureAwareArena) Allocator {
        return self.arena.allocator();
    }

    /// Check memory pressure and reset arena if needed
    pub fn checkAndCleanup(self: *PressureAwareArena) void {
        const pressure = self.monitor.checkPressure();
        if (@intFromEnum(pressure) >= @intFromEnum(self.cleanup_threshold)) {
            log.info("Memory pressure detected ({}), resetting arena", .{pressure});
            _ = self.arena.reset(.retain_capacity);
        }
    }

    /// Force reset the arena
    pub fn reset(self: *PressureAwareArena) void {
        _ = self.arena.reset(.retain_capacity);
    }
};

/// Glyph cache entry for LRU eviction
pub const GlyphCacheEntry = struct {
    /// Glyph identifier (codepoint + font)
    glyph_id: u64,

    /// Last access timestamp
    last_access: i64,

    /// Size in bytes
    size_bytes: usize,

    /// Atlas coordinates (if applicable)
    atlas_x: u32,
    atlas_y: u32,
    atlas_width: u32,
    atlas_height: u32,
};

/// LRU cache for glyph atlas management
pub const GlyphLRUCache = struct {
    /// Map of glyph ID to cache entry
    entries: std.AutoHashMap(u64, GlyphCacheEntry),

    /// Sorted list of entries by access time (for eviction)
    access_list: std.ArrayList(u64),

    /// Maximum cache size in bytes
    max_size_bytes: usize,

    /// Current cache size in bytes
    current_size_bytes: usize,

    /// Allocator
    allocator: Allocator,

    pub fn init(allocator: Allocator, max_size_bytes: usize) GlyphLRUCache {
        return GlyphLRUCache{
            .entries = std.AutoHashMap(u64, GlyphCacheEntry).init(allocator),
            .access_list = std.ArrayList(u64).init(allocator),
            .max_size_bytes = max_size_bytes,
            .current_size_bytes = 0,
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *GlyphLRUCache) void {
        self.entries.deinit();
        self.access_list.deinit();
    }

    /// Add or update a glyph in the cache
    pub fn put(self: *GlyphLRUCache, entry: GlyphCacheEntry) !void {
        const now = std.time.timestamp();

        // Check if glyph already exists
        if (self.entries.get(entry.glyph_id)) |existing| {
            // Update existing entry
            self.current_size_bytes -= existing.size_bytes;
            self.current_size_bytes += entry.size_bytes;

            var updated = entry;
            updated.last_access = now;
            try self.entries.put(entry.glyph_id, updated);

            // Update access list
            self.updateAccessList(entry.glyph_id);
        } else {
            // New entry - check if we need to evict
            while (self.current_size_bytes + entry.size_bytes > self.max_size_bytes) {
                try self.evictLRU();
            }

            var new_entry = entry;
            new_entry.last_access = now;
            try self.entries.put(entry.glyph_id, new_entry);
            try self.access_list.append(entry.glyph_id);
            self.current_size_bytes += entry.size_bytes;
        }
    }

    /// Get a glyph from the cache
    pub fn get(self: *GlyphLRUCache, glyph_id: u64) ?GlyphCacheEntry {
        if (self.entries.getPtr(glyph_id)) |entry| {
            entry.last_access = std.time.timestamp();
            self.updateAccessList(glyph_id);
            return entry.*;
        }
        return null;
    }

    /// Evict the least recently used glyph
    fn evictLRU(self: *GlyphLRUCache) !void {
        if (self.access_list.items.len == 0) return;

        // Find the oldest entry
        var oldest_idx: usize = 0;
        var oldest_time: i64 = std.math.maxInt(i64);

        for (self.access_list.items, 0..) |glyph_id, i| {
            if (self.entries.get(glyph_id)) |entry| {
                if (entry.last_access < oldest_time) {
                    oldest_time = entry.last_access;
                    oldest_idx = i;
                }
            }
        }

        // Remove the oldest entry
        const glyph_id = self.access_list.items[oldest_idx];
        if (self.entries.get(glyph_id)) |entry| {
            self.current_size_bytes -= entry.size_bytes;
            _ = self.entries.remove(glyph_id);
            _ = self.access_list.swapRemove(oldest_idx);

            log.debug("Evicted glyph {} (age: {}s)", .{ glyph_id, std.time.timestamp() - oldest_time });
        }
    }

    /// Update the access list for a glyph
    fn updateAccessList(self: *GlyphLRUCache, glyph_id: u64) void {
        // Move to end of list (most recently used)
        for (self.access_list.items, 0..) |id, i| {
            if (id == glyph_id) {
                _ = self.access_list.swapRemove(i);
                self.access_list.append(glyph_id) catch return;
                break;
            }
        }
    }

    /// Get cache statistics
    pub fn getStats(self: *const GlyphLRUCache) CacheStats {
        return CacheStats{
            .num_entries = self.entries.count(),
            .size_bytes = self.current_size_bytes,
            .max_size_bytes = self.max_size_bytes,
            .utilization_percent = if (self.max_size_bytes > 0)
                (@as(f32, @floatFromInt(self.current_size_bytes)) / @as(f32, @floatFromInt(self.max_size_bytes))) * 100.0
            else
                0.0,
        };
    }
};

pub const CacheStats = struct {
    num_entries: usize,
    size_bytes: usize,
    max_size_bytes: usize,
    utilization_percent: f32,
};

test "ObjectPool basic operations" {
    const allocator = std.testing.allocator;

    const TestStruct = struct {
        value: i32,
    };

    var pool = ObjectPool(TestStruct).init(allocator, 10);
    defer pool.deinit();

    // Acquire an object
    const obj1 = try pool.acquire();
    obj1.value = 42;

    const stats1 = pool.getStats();
    try std.testing.expectEqual(@as(usize, 1), stats1.total_objects);
    try std.testing.expectEqual(@as(usize, 1), stats1.in_use_objects);

    // Release it back
    try pool.release(obj1);

    const stats2 = pool.getStats();
    try std.testing.expectEqual(@as(usize, 1), stats2.total_objects);
    try std.testing.expectEqual(@as(usize, 0), stats2.in_use_objects);

    // Acquire again - should reuse
    const obj2 = try pool.acquire();
    try std.testing.expectEqual(@as(i32, 42), obj2.value);
}

test "GlyphLRUCache eviction" {
    const allocator = std.testing.allocator;

    var cache = GlyphLRUCache.init(allocator, 1000); // 1KB max
    defer cache.deinit();

    // Add entries until we exceed capacity
    var i: u64 = 0;
    while (i < 20) : (i += 1) {
        try cache.put(GlyphCacheEntry{
            .glyph_id = i,
            .last_access = 0,
            .size_bytes = 100,
            .atlas_x = 0,
            .atlas_y = 0,
            .atlas_width = 16,
            .atlas_height = 16,
        });
    }

    const stats = cache.getStats();
    try std.testing.expect(stats.num_entries <= 10); // Should have evicted some
    try std.testing.expect(stats.size_bytes <= 1000);
}
