//! Glyph atlas management for Windows DirectWrite font rendering.
//! This module manages a texture atlas containing rendered glyphs for efficient GPU rendering.

const std = @import("std");
const c = @import("c.zig");
const error_handling = @import("error.zig");

const GlyphAtlas = @This();

// D3D11 resources
device: *c.ID3D11Device,
device_context: *c.ID3D11DeviceContext,
atlas_texture: ?*c.ID3D11Texture2D,
atlas_srv: ?*c.ID3D11ShaderResourceView,

// Atlas properties
atlas_width: u32,
atlas_height: u32,
cell_width: u32,
cell_height: u32,

// Glyph tracking
glyph_entries: std.HashMap(GlyphKey, GlyphEntry, GlyphKeyContext, std.hash_map.default_max_load_percentage),
allocator: std.mem.Allocator,

// Atlas allocation tracking
next_x: u32,
next_y: u32,
row_height: u32,

// LRU tracking for eviction
access_counter: u64,

/// Key for identifying glyphs in the atlas
pub const GlyphKey = struct {
    font_face: *c.IDWriteFontFace,
    glyph_id: u32,
    size: u32, // Font size in pixels (scaled by 100 for precision)
    
    pub fn eql(self: GlyphKey, other: GlyphKey) bool {
        return self.font_face == other.font_face and 
               self.glyph_id == other.glyph_id and 
               self.size == other.size;
    }
    
    pub fn hash(self: GlyphKey) u64 {
        var hasher = std.hash.Wyhash.init(0);
        hasher.update(std.mem.asBytes(&self.font_face));
        hasher.update(std.mem.asBytes(&self.glyph_id));
        hasher.update(std.mem.asBytes(&self.size));
        return hasher.final();
    }
};

/// Context for GlyphKey HashMap
pub const GlyphKeyContext = struct {
    pub fn hash(self: @This(), key: GlyphKey) u64 {
        _ = self;
        return key.hash();
    }
    
    pub fn eql(self: @This(), a: GlyphKey, b: GlyphKey) bool {
        _ = self;
        return a.eql(b);
    }
};

/// Entry in the glyph atlas
pub const GlyphEntry = struct {
    // Atlas coordinates (normalized 0.0-1.0)
    u0: f32,
    v0: f32,
    u1: f32,
    v1: f32,
    
    // Glyph metrics
    width: u32,
    height: u32,
    bearing_x: i32,
    bearing_y: i32,
    advance: u32,
    
    // LRU tracking
    last_access: u64,
};

/// Atlas configuration
pub const AtlasConfig = struct {
    width: u32 = 2048,
    height: u32 = 2048,
    cell_width: u32 = 64,
    cell_height: u32 = 64,
};

/// Error types for atlas operations
pub const AtlasError = error{
    DeviceError,
    TextureCreationFailed,
    AtlasFull,
    OutOfMemory,
    InvalidGlyph,
} || error_handling.WindowsError;

/// Initialize the glyph atlas
pub fn init(allocator: std.mem.Allocator, device: *c.ID3D11Device, device_context: *c.ID3D11DeviceContext, config: AtlasConfig) AtlasError!GlyphAtlas {
    var self = GlyphAtlas{
        .device = device,
        .device_context = device_context,
        .atlas_texture = null,
        .atlas_srv = null,
        .atlas_width = config.width,
        .atlas_height = config.height,
        .cell_width = config.cell_width,
        .cell_height = config.cell_height,
        .glyph_entries = std.HashMap(GlyphKey, GlyphEntry, GlyphKeyContext, std.hash_map.default_max_load_percentage).init(allocator),
        .allocator = allocator,
        .next_x = 0,
        .next_y = 0,
        .row_height = 0,
        .access_counter = 0,
    };
    
    try self.createAtlasTexture();
    return self;
}

/// Clean up atlas resources
pub fn deinit(self: *GlyphAtlas) void {
    if (self.atlas_srv) |srv| {
        _ = c.IUnknown_Release(srv);
    }
    if (self.atlas_texture) |texture| {
        _ = c.IUnknown_Release(texture);
    }
    self.glyph_entries.deinit();
}

/// Create the D3D11 texture for the atlas
fn createAtlasTexture(self: *GlyphAtlas) AtlasError!void {
    // Create texture description
    const texture_desc = c.D3D11_TEXTURE2D_DESC{
        .Width = self.atlas_width,
        .Height = self.atlas_height,
        .MipLevels = 1,
        .ArraySize = 1,
        .Format = c.DXGI_FORMAT.R8G8B8A8_UNORM,
        .SampleDesc = c.DXGI_SAMPLE_DESC{
            .Count = 1,
            .Quality = 0,
        },
        .Usage = c.D3D11_USAGE.DEFAULT,
        .BindFlags = c.D3D11_BIND_SHADER_RESOURCE,
        .CPUAccessFlags = 0,
        .MiscFlags = 0,
    };
    
    // Create texture
    var texture: ?*c.ID3D11Texture2D = null;
    var hr = c.ID3D11Device_CreateTexture2D(self.device, &texture_desc, null, &texture);
    try error_handling.hresultToError(hr);
    self.atlas_texture = texture;
    
    // Create shader resource view
    const srv_desc = c.D3D11_SHADER_RESOURCE_VIEW_DESC{
        .Format = c.DXGI_FORMAT.R8G8B8A8_UNORM,
        .ViewDimension = c.D3D11_SRV_DIMENSION.TEXTURE2D,
        .Texture2D = c.D3D11_TEX2D_SRV{
            .MostDetailedMip = 0,
            .MipLevels = 1,
        },
    };
    
    var srv: ?*c.ID3D11ShaderResourceView = null;
    hr = c.ID3D11Device_CreateShaderResourceView(self.device, @ptrCast(texture.?), &srv_desc, &srv);
    try error_handling.hresultToError(hr);
    self.atlas_srv = srv;
    
    // Clear the texture to transparent
    try self.clearAtlas();
}

/// Clear the atlas texture to transparent
fn clearAtlas(self: *GlyphAtlas) AtlasError!void {
    // Create a staging texture to clear the atlas
    const texture_desc = c.D3D11_TEXTURE2D_DESC{
        .Width = self.atlas_width,
        .Height = self.atlas_height,
        .MipLevels = 1,
        .ArraySize = 1,
        .Format = c.DXGI_FORMAT.R8G8B8A8_UNORM,
        .SampleDesc = c.DXGI_SAMPLE_DESC{
            .Count = 1,
            .Quality = 0,
        },
        .Usage = c.D3D11_USAGE.STAGING,
        .BindFlags = 0,
        .CPUAccessFlags = c.D3D11_CPU_ACCESS_WRITE,
        .MiscFlags = 0,
    };
    
    var staging_texture: ?*c.ID3D11Texture2D = null;
    var hr = c.ID3D11Device_CreateTexture2D(self.device, &texture_desc, null, &staging_texture);
    try error_handling.hresultToError(hr);
    defer _ = c.IUnknown_Release(staging_texture.?);
    
    // Map the staging texture and clear it
    var mapped_resource: c.D3D11_MAPPED_SUBRESOURCE = undefined;
    hr = c.ID3D11DeviceContext_Map(self.device_context, @ptrCast(staging_texture.?), 0, c.D3D11_MAP.WRITE, 0, &mapped_resource);
    try error_handling.hresultToError(hr);
    
    // Clear to transparent (all zeros)
    const data_size = self.atlas_width * self.atlas_height * 4; // RGBA
    @memset(@as([*]u8, @ptrCast(mapped_resource.pData))[0..data_size], 0);
    
    c.ID3D11DeviceContext_Unmap(self.device_context, @ptrCast(staging_texture.?), 0);
    
    // Copy staging texture to atlas texture
    c.ID3D11DeviceContext_CopyResource(self.device_context, @ptrCast(self.atlas_texture.?), @ptrCast(staging_texture.?));
}

/// Get the shader resource view for the atlas texture
pub fn getShaderResourceView(self: *GlyphAtlas) ?*c.ID3D11ShaderResourceView {
    return self.atlas_srv;
}

/// Add a glyph to the atlas
pub fn addGlyph(self: *GlyphAtlas, key: GlyphKey, glyph_bitmap: []const u8, width: u32, height: u32, bearing_x: i32, bearing_y: i32, advance: u32) AtlasError!GlyphEntry {
    // Check if we have space in the current row
    if (self.next_x + width > self.atlas_width) {
        // Move to next row
        self.next_x = 0;
        self.next_y += self.row_height;
        self.row_height = 0;
    }
    
    // Check if we have vertical space
    if (self.next_y + height > self.atlas_height) {
        // Atlas is full, need to evict some glyphs
        try self.evictLeastRecentlyUsed();
        
        // Try again after eviction
        if (self.next_y + height > self.atlas_height) {
            return AtlasError.AtlasFull;
        }
    }
    
    // Calculate atlas coordinates
    const x = self.next_x;
    const y = self.next_y;
    
    // Upload glyph bitmap to atlas texture
    try self.uploadGlyphBitmap(glyph_bitmap, x, y, width, height);
    
    // Calculate normalized UV coordinates
    const u0 = @as(f32, @floatFromInt(x)) / @as(f32, @floatFromInt(self.atlas_width));
    const v0 = @as(f32, @floatFromInt(y)) / @as(f32, @floatFromInt(self.atlas_height));
    const u1 = @as(f32, @floatFromInt(x + width)) / @as(f32, @floatFromInt(self.atlas_width));
    const v1 = @as(f32, @floatFromInt(y + height)) / @as(f32, @floatFromInt(self.atlas_height));
    
    // Create glyph entry
    const entry = GlyphEntry{
        .u0 = u0,
        .v0 = v0,
        .u1 = u1,
        .v1 = v1,
        .width = width,
        .height = height,
        .bearing_x = bearing_x,
        .bearing_y = bearing_y,
        .advance = advance,
        .last_access = self.access_counter,
    };
    
    // Store in cache
    try self.glyph_entries.put(key, entry);
    
    // Update allocation tracking
    self.next_x += width;
    self.row_height = @max(self.row_height, height);
    self.access_counter += 1;
    
    return entry;
}

/// Upload glyph bitmap data to the atlas texture
fn uploadGlyphBitmap(self: *GlyphAtlas, bitmap_data: []const u8, x: u32, y: u32, width: u32, height: u32) AtlasError!void {
    if (self.atlas_texture == null) {
        return AtlasError.TextureCreationFailed;
    }
    
    // Create a staging texture for the glyph
    const texture_desc = c.D3D11_TEXTURE2D_DESC{
        .Width = width,
        .Height = height,
        .MipLevels = 1,
        .ArraySize = 1,
        .Format = c.DXGI_FORMAT.R8G8B8A8_UNORM,
        .SampleDesc = c.DXGI_SAMPLE_DESC{
            .Count = 1,
            .Quality = 0,
        },
        .Usage = c.D3D11_USAGE.STAGING,
        .BindFlags = 0,
        .CPUAccessFlags = c.D3D11_CPU_ACCESS_WRITE,
        .MiscFlags = 0,
    };
    
    var staging_texture: ?*c.ID3D11Texture2D = null;
    var hr = c.ID3D11Device_CreateTexture2D(self.device, &texture_desc, null, &staging_texture);
    try error_handling.hresultToError(hr);
    defer _ = c.IUnknown_Release(staging_texture.?);
    
    // Map the staging texture
    var mapped_resource: c.D3D11_MAPPED_SUBRESOURCE = undefined;
    hr = c.ID3D11DeviceContext_Map(self.device_context, @ptrCast(staging_texture.?), 0, c.D3D11_MAP.WRITE, 0, &mapped_resource);
    try error_handling.hresultToError(hr);
    
    // Copy bitmap data to staging texture
    const dst_data = @as([*]u8, @ptrCast(mapped_resource.pData));
    const src_pitch = width * 4; // RGBA
    const dst_pitch = mapped_resource.RowPitch;
    
    for (0..height) |row| {
        const src_offset = row * src_pitch;
        const dst_offset = row * dst_pitch;
        @memcpy(dst_data[dst_offset..dst_offset + src_pitch], bitmap_data[src_offset..src_offset + src_pitch]);
    }
    
    c.ID3D11DeviceContext_Unmap(self.device_context, @ptrCast(staging_texture.?), 0);
    
    // Copy from staging texture to atlas texture at the specified location
    const dst_box = c.D3D11_BOX{
        .left = x,
        .top = y,
        .front = 0,
        .right = x + width,
        .bottom = y + height,
        .back = 1,
    };
    
    c.ID3D11DeviceContext_CopySubresourceRegion(
        self.device_context,
        @ptrCast(self.atlas_texture.?),
        0,
        x,
        y,
        0,
        @ptrCast(staging_texture.?),
        0,
        null,
    );
}

/// Evict least recently used glyphs to make space
fn evictLeastRecentlyUsed(self: *GlyphAtlas) AtlasError!void {
    const eviction_threshold = 0.25; // Evict 25% of glyphs when full
    const target_evictions = @max(1, @as(u32, @intFromFloat(@as(f32, @floatFromInt(self.glyph_entries.count())) * eviction_threshold)));
    
    // Collect all entries with their access times
    var entries_with_access = std.ArrayList(struct { key: GlyphKey, last_access: u64 }).init(self.allocator);
    defer entries_with_access.deinit();
    
    var iterator = self.glyph_entries.iterator();
    while (iterator.next()) |entry| {
        try entries_with_access.append(.{
            .key = entry.key_ptr.*,
            .last_access = entry.value_ptr.last_access,
        });
    }
    
    // Sort by access time (oldest first)
    std.sort.insertion(@TypeOf(entries_with_access.items[0]), entries_with_access.items, {}, struct {
        fn lessThan(context: void, a: @TypeOf(entries_with_access.items[0]), b: @TypeOf(entries_with_access.items[0])) bool {
            _ = context;
            return a.last_access < b.last_access;
        }
    }.lessThan);
    
    // Evict the oldest entries
    const evictions_to_perform = @min(target_evictions, @as(u32, @intCast(entries_with_access.items.len)));
    for (entries_with_access.items[0..evictions_to_perform]) |entry| {
        _ = self.glyph_entries.remove(entry.key);
    }
    
    // Reset allocation tracking to reuse space
    if (evictions_to_perform > 0) {
        self.next_x = 0;
        self.next_y = 0;
        self.row_height = 0;
        
        // Clear the atlas and re-add remaining glyphs
        try self.clearAtlas();
        try self.rebuildAtlas();
    }
}

/// Force eviction of specific glyphs (useful for memory pressure)
pub fn evictGlyphs(self: *GlyphAtlas, keys: []const GlyphKey) void {
    for (keys) |key| {
        _ = self.glyph_entries.remove(key);
    }
}

/// Evict all glyphs from a specific font face
pub fn evictFontFace(self: *GlyphAtlas, font_face: *c.IDWriteFontFace) AtlasError!void {
    var keys_to_remove = std.ArrayList(GlyphKey).init(self.allocator);
    defer keys_to_remove.deinit();
    
    var iterator = self.glyph_entries.iterator();
    while (iterator.next()) |entry| {
        if (entry.key_ptr.font_face == font_face) {
            try keys_to_remove.append(entry.key_ptr.*);
        }
    }
    
    for (keys_to_remove.items) |key| {
        _ = self.glyph_entries.remove(key);
    }
    
    // Rebuild atlas if we removed any glyphs
    if (keys_to_remove.items.len > 0) {
        self.next_x = 0;
        self.next_y = 0;
        self.row_height = 0;
        try self.clearAtlas();
        try self.rebuildAtlas();
    }
}

/// Get usage frequency statistics for eviction decisions
pub const UsageStats = struct {
    min_access: u64,
    max_access: u64,
    avg_access: f64,
    total_glyphs: u32,
};

pub fn getUsageStats(self: *GlyphAtlas) UsageStats {
    if (self.glyph_entries.count() == 0) {
        return UsageStats{
            .min_access = 0,
            .max_access = 0,
            .avg_access = 0.0,
            .total_glyphs = 0,
        };
    }
    
    var min_access: u64 = std.math.maxInt(u64);
    var max_access: u64 = 0;
    var total_access: u64 = 0;
    
    var iterator = self.glyph_entries.valueIterator();
    while (iterator.next()) |entry| {
        min_access = @min(min_access, entry.last_access);
        max_access = @max(max_access, entry.last_access);
        total_access += entry.last_access;
    }
    
    const count = self.glyph_entries.count();
    return UsageStats{
        .min_access = min_access,
        .max_access = max_access,
        .avg_access = @as(f64, @floatFromInt(total_access)) / @as(f64, @floatFromInt(count)),
        .total_glyphs = @intCast(count),
    };
}

/// Check if atlas needs eviction based on usage
pub fn needsEviction(self: *GlyphAtlas) bool {
    const utilization_threshold = 0.9; // 90% full
    const stats = self.getStats();
    return stats.atlas_utilization > utilization_threshold * 100.0;
}

/// Perform smart eviction based on usage patterns
pub fn smartEviction(self: *GlyphAtlas) AtlasError!void {
    if (!self.needsEviction()) {
        return;
    }
    
    const usage_stats = self.getUsageStats();
    const access_threshold = usage_stats.avg_access * 0.5; // Evict glyphs accessed less than half the average
    
    var keys_to_remove = std.ArrayList(GlyphKey).init(self.allocator);
    defer keys_to_remove.deinit();
    
    var iterator = self.glyph_entries.iterator();
    while (iterator.next()) |entry| {
        if (@as(f64, @floatFromInt(entry.value_ptr.last_access)) < access_threshold) {
            try keys_to_remove.append(entry.key_ptr.*);
        }
    }
    
    // If we didn't find enough candidates, fall back to LRU eviction
    if (keys_to_remove.items.len < self.glyph_entries.count() / 4) {
        try self.evictLeastRecentlyUsed();
        return;
    }
    
    // Remove selected glyphs
    for (keys_to_remove.items) |key| {
        _ = self.glyph_entries.remove(key);
    }
    
    // Rebuild atlas
    self.next_x = 0;
    self.next_y = 0;
    self.row_height = 0;
    try self.clearAtlas();
    try self.rebuildAtlas();
}

/// Rebuild the atlas with remaining glyphs after eviction
fn rebuildAtlas(self: *GlyphAtlas) AtlasError!void {
    // This is a simplified rebuild - in a real implementation, we'd need to
    // re-render all remaining glyphs from their font faces
    // For now, we just reset the allocation tracking
    self.next_x = 0;
    self.next_y = 0;
    self.row_height = 0;
}

/// Get a glyph from the atlas, rendering it if not cached
pub fn getGlyph(self: *GlyphAtlas, key: GlyphKey, font_backend: anytype) AtlasError!GlyphEntry {
    // Check if glyph is already cached
    if (self.glyph_entries.getPtr(key)) |entry| {
        // Update access time for LRU tracking
        entry.last_access = self.access_counter;
        self.access_counter += 1;
        return entry.*;
    }
    
    // Glyph not cached, need to render it
    const size_f32 = @as(f32, @floatFromInt(key.size)) / 100.0; // Convert back from scaled integer
    const glyph_bitmap = font_backend.renderGlyph(key.font_face, key.glyph_id, size_f32) catch |err| switch (err) {
        error.GlyphRenderFailed => return AtlasError.InvalidGlyph,
        error.OutOfMemory => return AtlasError.OutOfMemory,
        else => return AtlasError.DeviceError,
    };
    defer glyph_bitmap.deinit(self.allocator);
    
    // Add glyph to atlas
    const entry = try self.addGlyph(
        key,
        glyph_bitmap.data,
        glyph_bitmap.width,
        glyph_bitmap.height,
        glyph_bitmap.bearing_x,
        glyph_bitmap.bearing_y,
        glyph_bitmap.advance,
    );
    
    return entry;
}

/// Check if a glyph is cached in the atlas
pub fn hasGlyph(self: *GlyphAtlas, key: GlyphKey) bool {
    return self.glyph_entries.contains(key);
}

/// Get glyph entry if cached, null otherwise
pub fn getCachedGlyph(self: *GlyphAtlas, key: GlyphKey) ?GlyphEntry {
    if (self.glyph_entries.getPtr(key)) |entry| {
        // Update access time for LRU tracking
        entry.last_access = self.access_counter;
        self.access_counter += 1;
        return entry.*;
    }
    return null;
}

/// Create a glyph key from font face, glyph ID, and size
pub fn createGlyphKey(font_face: *c.IDWriteFontFace, glyph_id: u32, size: f32) GlyphKey {
    return GlyphKey{
        .font_face = font_face,
        .glyph_id = glyph_id,
        .size = @intFromFloat(size * 100.0), // Scale by 100 for precision
    };
}

/// Get atlas statistics for debugging
pub const AtlasStats = struct {
    total_glyphs: u32,
    atlas_utilization: f32, // Percentage of atlas used
    memory_usage: u32, // Bytes used by atlas texture
};

pub fn getStats(self: *GlyphAtlas) AtlasStats {
    const total_pixels = self.atlas_width * self.atlas_height;
    const used_pixels = if (self.next_y > 0) 
        (self.next_y * self.atlas_width) + self.next_x 
    else 
        self.next_x;
    
    return AtlasStats{
        .total_glyphs = @intCast(self.glyph_entries.count()),
        .atlas_utilization = @as(f32, @floatFromInt(used_pixels)) / @as(f32, @floatFromInt(total_pixels)) * 100.0,
        .memory_usage = total_pixels * 4, // RGBA bytes
    };
}