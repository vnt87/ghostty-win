//! Dirty region tracking for optimized rendering
//! Tracks which terminal cells have changed to minimize GPU uploads and draw calls

const std = @import("std");
const Allocator = std.mem.Allocator;

/// Represents a rectangular region of dirty cells
pub const DirtyRect = struct {
    x: u32,
    y: u32,
    width: u32,
    height: u32,

    /// Check if this rect intersects with another
    pub fn intersects(self: DirtyRect, other: DirtyRect) bool {
        return !(self.x + self.width <= other.x or
            other.x + other.width <= self.x or
            self.y + self.height <= other.y or
            other.y + other.height <= self.y);
    }

    /// Merge this rect with another, returning the bounding box
    pub fn merge(self: DirtyRect, other: DirtyRect) DirtyRect {
        const min_x = @min(self.x, other.x);
        const min_y = @min(self.y, other.y);
        const max_x = @max(self.x + self.width, other.x + other.width);
        const max_y = @max(self.y + self.height, other.y + other.height);

        return DirtyRect{
            .x = min_x,
            .y = min_y,
            .width = max_x - min_x,
            .height = max_y - min_y,
        };
    }

    /// Calculate the area of this rect
    pub fn area(self: DirtyRect) u32 {
        return self.width * self.height;
    }
};

/// Dirty region tracker for terminal cells
pub const DirtyTracker = struct {
    /// Grid dimensions
    cols: u32,
    rows: u32,

    /// Bitmap tracking dirty cells (one bit per cell)
    dirty_bits: []u8,

    /// List of dirty rectangles (coalesced regions)
    dirty_rects: std.ArrayList(DirtyRect),

    /// Whether the entire screen is dirty
    full_redraw: bool,

    /// Allocator
    allocator: Allocator,

    /// Threshold for merging nearby rects (in cells)
    merge_threshold: u32 = 4,

    pub fn init(allocator: Allocator, cols: u32, rows: u32) !DirtyTracker {
        const total_cells = cols * rows;
        const bitmap_size = (total_cells + 7) / 8; // Round up to nearest byte

        const dirty_bits = try allocator.alloc(u8, bitmap_size);
        @memset(dirty_bits, 0);

        return DirtyTracker{
            .cols = cols,
            .rows = rows,
            .dirty_bits = dirty_bits,
            .dirty_rects = std.ArrayList(DirtyRect).init(allocator),
            .full_redraw = true, // Start with full redraw
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *DirtyTracker) void {
        self.allocator.free(self.dirty_bits);
        self.dirty_rects.deinit();
    }

    /// Resize the tracker for new grid dimensions
    pub fn resize(self: *DirtyTracker, cols: u32, rows: u32) !void {
        if (cols == self.cols and rows == self.rows) return;

        const total_cells = cols * rows;
        const bitmap_size = (total_cells + 7) / 8;

        // Reallocate bitmap
        self.allocator.free(self.dirty_bits);
        self.dirty_bits = try self.allocator.alloc(u8, bitmap_size);
        @memset(self.dirty_bits, 0);

        self.cols = cols;
        self.rows = rows;
        self.full_redraw = true;
    }

    /// Mark a single cell as dirty
    pub fn markCellDirty(self: *DirtyTracker, x: u32, y: u32) void {
        if (x >= self.cols or y >= self.rows) return;

        const cell_index = y * self.cols + x;
        const byte_index = cell_index / 8;
        const bit_index = @as(u3, @intCast(cell_index % 8));

        self.dirty_bits[byte_index] |= @as(u8, 1) << bit_index;
    }

    /// Mark a rectangular region as dirty
    pub fn markRectDirty(self: *DirtyTracker, x: u32, y: u32, width: u32, height: u32) void {
        const end_x = @min(x + width, self.cols);
        const end_y = @min(y + height, self.rows);

        var row = y;
        while (row < end_y) : (row += 1) {
            var col = x;
            while (col < end_x) : (col += 1) {
                self.markCellDirty(col, row);
            }
        }
    }

    /// Mark the entire screen as dirty
    pub fn markAllDirty(self: *DirtyTracker) void {
        @memset(self.dirty_bits, 0xFF);
        self.full_redraw = true;
    }

    /// Check if a cell is dirty
    pub fn isCellDirty(self: *const DirtyTracker, x: u32, y: u32) bool {
        if (x >= self.cols or y >= self.rows) return false;

        const cell_index = y * self.cols + x;
        const byte_index = cell_index / 8;
        const bit_index = @as(u3, @intCast(cell_index % 8));

        return (self.dirty_bits[byte_index] & (@as(u8, 1) << bit_index)) != 0;
    }

    /// Build a list of dirty rectangles by coalescing adjacent dirty cells
    pub fn buildDirtyRects(self: *DirtyTracker) ![]const DirtyRect {
        self.dirty_rects.clearRetainingCapacity();

        // If full redraw, return single rect covering entire screen
        if (self.full_redraw) {
            try self.dirty_rects.append(DirtyRect{
                .x = 0,
                .y = 0,
                .width = self.cols,
                .height = self.rows,
            });
            return self.dirty_rects.items;
        }

        // Scan for dirty regions row by row
        var y: u32 = 0;
        while (y < self.rows) : (y += 1) {
            var x: u32 = 0;
            while (x < self.cols) {
                if (!self.isCellDirty(x, y)) {
                    x += 1;
                    continue;
                }

                // Found a dirty cell, expand to find the rect
                const start_x = x;
                var width: u32 = 0;

                // Expand horizontally
                while (x < self.cols and self.isCellDirty(x, y)) {
                    width += 1;
                    x += 1;
                }

                // Try to expand vertically
                var height: u32 = 1;
                var next_y = y + 1;
                while (next_y < self.rows) : (next_y += 1) {
                    // Check if the entire row segment is dirty
                    var all_dirty = true;
                    var check_x = start_x;
                    while (check_x < start_x + width) : (check_x += 1) {
                        if (!self.isCellDirty(check_x, next_y)) {
                            all_dirty = false;
                            break;
                        }
                    }

                    if (!all_dirty) break;
                    height += 1;
                }

                // Add the rect
                try self.dirty_rects.append(DirtyRect{
                    .x = start_x,
                    .y = y,
                    .width = width,
                    .height = height,
                });
            }
        }

        // Coalesce nearby rects to reduce draw calls
        try self.coalesceRects();

        return self.dirty_rects.items;
    }

    /// Coalesce nearby rectangles to reduce the number of draw calls
    fn coalesceRects(self: *DirtyTracker) !void {
        if (self.dirty_rects.items.len <= 1) return;

        var i: usize = 0;
        while (i < self.dirty_rects.items.len) {
            var j: usize = i + 1;
            while (j < self.dirty_rects.items.len) {
                const rect_i = self.dirty_rects.items[i];
                const rect_j = self.dirty_rects.items[j];

                // Check if rects are close enough to merge
                const should_merge = blk: {
                    // Check horizontal proximity
                    if (rect_i.y == rect_j.y and rect_i.height == rect_j.height) {
                        const gap = if (rect_i.x < rect_j.x)
                            rect_j.x - (rect_i.x + rect_i.width)
                        else
                            rect_i.x - (rect_j.x + rect_j.width);

                        if (gap <= self.merge_threshold) break :blk true;
                    }

                    // Check vertical proximity
                    if (rect_i.x == rect_j.x and rect_i.width == rect_j.width) {
                        const gap = if (rect_i.y < rect_j.y)
                            rect_j.y - (rect_i.y + rect_i.height)
                        else
                            rect_i.y - (rect_j.y + rect_j.height);

                        if (gap <= self.merge_threshold) break :blk true;
                    }

                    break :blk false;
                };

                if (should_merge) {
                    // Merge rect_j into rect_i
                    self.dirty_rects.items[i] = rect_i.merge(rect_j);
                    // Remove rect_j
                    _ = self.dirty_rects.orderedRemove(j);
                    // Don't increment j, check the same position again
                } else {
                    j += 1;
                }
            }
            i += 1;
        }
    }

    /// Clear all dirty flags after rendering
    pub fn clear(self: *DirtyTracker) void {
        @memset(self.dirty_bits, 0);
        self.dirty_rects.clearRetainingCapacity();
        self.full_redraw = false;
    }

    /// Get statistics about dirty regions
    pub fn getStats(self: *const DirtyTracker) DirtyStats {
        var dirty_count: u32 = 0;
        for (self.dirty_bits) |byte| {
            dirty_count += @popCount(byte);
        }

        const total_cells = self.cols * self.rows;
        const dirty_percentage = if (total_cells > 0)
            (@as(f32, @floatFromInt(dirty_count)) / @as(f32, @floatFromInt(total_cells))) * 100.0
        else
            0.0;

        return DirtyStats{
            .dirty_cells = dirty_count,
            .total_cells = total_cells,
            .dirty_percentage = dirty_percentage,
            .num_rects = @intCast(self.dirty_rects.items.len),
        };
    }
};

/// Statistics about dirty regions
pub const DirtyStats = struct {
    dirty_cells: u32,
    total_cells: u32,
    dirty_percentage: f32,
    num_rects: u32,
};

test "DirtyTracker basic operations" {
    const allocator = std.testing.allocator;

    var tracker = try DirtyTracker.init(allocator, 80, 24);
    defer tracker.deinit();

    // Initially should be full redraw
    try std.testing.expect(tracker.full_redraw);

    // Mark some cells dirty
    tracker.markCellDirty(0, 0);
    tracker.markCellDirty(1, 0);
    tracker.markCellDirty(2, 0);

    try std.testing.expect(tracker.isCellDirty(0, 0));
    try std.testing.expect(tracker.isCellDirty(1, 0));
    try std.testing.expect(tracker.isCellDirty(2, 0));
    try std.testing.expect(!tracker.isCellDirty(3, 0));

    // Clear
    tracker.clear();
    try std.testing.expect(!tracker.isCellDirty(0, 0));
    try std.testing.expect(!tracker.full_redraw);
}

test "DirtyRect operations" {
    const rect1 = DirtyRect{ .x = 0, .y = 0, .width = 10, .height = 10 };
    const rect2 = DirtyRect{ .x = 5, .y = 5, .width = 10, .height = 10 };
    const rect3 = DirtyRect{ .x = 20, .y = 20, .width = 10, .height = 10 };

    // Test intersection
    try std.testing.expect(rect1.intersects(rect2));
    try std.testing.expect(!rect1.intersects(rect3));

    // Test merge
    const merged = rect1.merge(rect2);
    try std.testing.expectEqual(@as(u32, 0), merged.x);
    try std.testing.expectEqual(@as(u32, 0), merged.y);
    try std.testing.expectEqual(@as(u32, 15), merged.width);
    try std.testing.expectEqual(@as(u32, 15), merged.height);
}
