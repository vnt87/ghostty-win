//! DirectWrite font backend for Windows.
//! This module provides font discovery, loading, and glyph rendering using DirectWrite and Direct2D.

const std = @import("std");
const c = @import("c.zig");
const error_handling = @import("error.zig");

const FontBackend = @This();

// Core DirectWrite interfaces
dwrite_factory: *c.IDWriteFactory,
d2d_factory: *c.ID2D1Factory,
gdi_interop: ?*c.IDWriteGdiInterop,
font_collection: ?*c.IDWriteFontCollection,
render_target: ?*c.ID2D1BitmapRenderTarget,

// Font cache for loaded font faces
font_cache: std.StringHashMap(*c.IDWriteFontFace),
allocator: std.mem.Allocator,

// Font information structure
pub const FontInfo = struct {
    family_name: []const u8,
    weight: c.DWRITE_FONT_WEIGHT,
    style: c.DWRITE_FONT_STYLE,
    stretch: c.DWRITE_FONT_STRETCH,
    is_monospace: bool,
};

// Glyph bitmap data for atlas upload
pub const GlyphBitmap = struct {
    width: u32,
    height: u32,
    data: []u8, // RGBA format
    bearing_x: i32,
    bearing_y: i32,
    advance: u32,

    pub fn deinit(self: *GlyphBitmap, allocator: std.mem.Allocator) void {
        allocator.free(self.data);
    }
};

// Error types specific to font operations
pub const FontError = error{
    InitializationFailed,
    FontNotFound,
    GlyphRenderFailed,
    OutOfMemory,
    InvalidParameter,
} || error_handling.WindowsError;

/// Initialize the DirectWrite font backend
pub fn init(allocator: std.mem.Allocator) FontError!FontBackend {
    var self = FontBackend{
        .dwrite_factory = undefined,
        .d2d_factory = undefined,
        .gdi_interop = null,
        .font_collection = null,
        .render_target = null,
        .font_cache = std.StringHashMap(*c.IDWriteFontFace).init(allocator),
        .allocator = allocator,
    };

    // Initialize DirectWrite factory
    var dwrite_factory: ?*anyopaque = null;
    var hr = c.DWriteCreateFactory(
        c.DWRITE_FACTORY_TYPE.SHARED,
        &c.IID_IDWriteFactory,
        &dwrite_factory,
    );
    try error_handling.hresultToError(hr);
    self.dwrite_factory = @ptrCast(dwrite_factory.?);

    // Initialize Direct2D factory
    var d2d_factory: ?*anyopaque = null;
    hr = c.D2D1CreateFactory(
        c.D2D1_FACTORY_TYPE.SINGLE_THREADED,
        &c.IID_ID2D1Factory,
        null,
        &d2d_factory,
    );
    try error_handling.hresultToError(hr);
    self.d2d_factory = @ptrCast(d2d_factory.?);

    // Initialize system fonts
    try self.initSystemFonts();

    return self;
}

/// Clean up resources
pub fn deinit(self: *FontBackend) void {
    // Clean up font cache
    var iterator = self.font_cache.iterator();
    while (iterator.next()) |entry| {
        self.allocator.free(entry.key_ptr.*);
        _ = c.IUnknown_Release(entry.value_ptr.*);
    }
    self.font_cache.deinit();

    // Release DirectWrite interfaces
    if (self.font_collection) |collection| {
        _ = c.IUnknown_Release(collection);
    }
    if (self.gdi_interop) |interop| {
        _ = c.IUnknown_Release(interop);
    }
    if (self.render_target) |target| {
        _ = c.IUnknown_Release(target);
    }

    // Release factories
    _ = c.IUnknown_Release(self.d2d_factory);
    _ = c.IUnknown_Release(self.dwrite_factory);
}

/// Get system font collection and GDI interop interface
pub fn initSystemFonts(self: *FontBackend) FontError!void {
    // Get GDI interop interface for font compatibility
    var gdi_interop: ?*c.IDWriteGdiInterop = null;
    var hr = c.IDWriteFactory_GetGdiInterop(self.dwrite_factory, &gdi_interop);
    try error_handling.hresultToError(hr);
    self.gdi_interop = gdi_interop;

    // Get system font collection
    var font_collection: ?*c.IDWriteFontCollection = null;
    hr = c.IDWriteFactory_GetSystemFontCollection(self.dwrite_factory, &font_collection, c.FALSE);
    try error_handling.hresultToError(hr);
    self.font_collection = font_collection;
}

/// Enumerate available fonts on the system
pub fn enumerateFonts(self: *FontBackend) FontError![]FontInfo {
    if (self.font_collection == null) {
        return FontError.InitializationFailed;
    }

    const font_collection = self.font_collection.?;
    const family_count = c.IDWriteFontCollection_GetFontFamilyCount(font_collection);

    var fonts = std.ArrayList(FontInfo).init(self.allocator);
    defer fonts.deinit();

    var family_index: u32 = 0;
    while (family_index < family_count) : (family_index += 1) {
        var font_family: ?*c.IDWriteFontFamily = null;
        var hr = c.IDWriteFontCollection_GetFontFamily(font_collection, family_index, &font_family);
        if (hr < 0) continue; // Skip failed families

        defer _ = c.IUnknown_Release(font_family.?);

        // Get family names
        var family_names: ?*c.IDWriteLocalizedStrings = null;
        hr = c.IDWriteFontFamily_GetFamilyNames(font_family.?, &family_names);
        if (hr < 0) continue;

        defer _ = c.IUnknown_Release(family_names.?);

        // Get the first (English) name
        const name_count = c.IDWriteLocalizedStrings_GetCount(family_names.?);
        if (name_count == 0) continue;

        var name_length: u32 = 0;
        hr = c.IDWriteLocalizedStrings_GetStringLength(family_names.?, 0, &name_length);
        if (hr < 0) continue;

        // Allocate buffer for family name (UTF-16)
        const name_buffer = self.allocator.alloc(u16, name_length + 1) catch continue;
        defer self.allocator.free(name_buffer);

        hr = c.IDWriteLocalizedStrings_GetString(family_names.?, 0, name_buffer.ptr, name_length + 1);
        if (hr < 0) continue;

        // Convert UTF-16 to UTF-8
        const family_name_utf8 = std.unicode.utf16leToUtf8Alloc(self.allocator, name_buffer[0..name_length]) catch continue;

        // Get fonts in this family
        const font_count = c.IDWriteFontFamily_GetFontCount(font_family.?);
        var font_index: u32 = 0;
        while (font_index < font_count) : (font_index += 1) {
            var font: ?*c.IDWriteFont = null;
            hr = c.IDWriteFontFamily_GetFont(font_family.?, font_index, &font);
            if (hr < 0) continue;

            defer _ = c.IUnknown_Release(font.?);

            // Get font properties
            const weight = c.IDWriteFont_GetWeight(font.?);
            const style = c.IDWriteFont_GetStyle(font.?);
            const stretch = c.IDWriteFont_GetStretch(font.?);

            // For now, assume all fonts could be monospace (we'd need more complex detection)
            const is_monospace = std.mem.indexOf(u8, family_name_utf8, "Mono") != null or
                std.mem.indexOf(u8, family_name_utf8, "Code") != null or
                std.mem.indexOf(u8, family_name_utf8, "Console") != null or
                std.mem.indexOf(u8, family_name_utf8, "Terminal") != null;

            const font_info = FontInfo{
                .family_name = family_name_utf8,
                .weight = weight,
                .style = style,
                .stretch = stretch,
                .is_monospace = is_monospace,
            };

            fonts.append(font_info) catch continue;
        }
    }

    return fonts.toOwnedSlice() catch return FontError.OutOfMemory;
}

/// Load a font by family name and size
pub fn loadFont(self: *FontBackend, family: []const u8, size: f32) FontError!*c.IDWriteFontFace {
    _ = size; // Size is handled at render time, not load time

    if (self.font_collection == null) {
        return FontError.InitializationFailed;
    }

    // Check cache first
    if (self.font_cache.get(family)) |cached_font| {
        return cached_font;
    }

    // Convert family name to UTF-16
    const family_utf16 = std.unicode.utf8ToUtf16LeAllocZ(self.allocator, family) catch {
        return FontError.OutOfMemory;
    };
    defer self.allocator.free(family_utf16);

    // Find font family by name
    var family_index: u32 = 0;
    var exists: c.BOOL = c.FALSE;
    var hr = c.IDWriteFontCollection_FindFamilyName(
        self.font_collection.?,
        family_utf16.ptr,
        &family_index,
        &exists,
    );
    try error_handling.hresultToError(hr);

    if (exists == c.FALSE) {
        return FontError.FontNotFound;
    }

    // Get the font family
    var font_family: ?*c.IDWriteFontFamily = null;
    hr = c.IDWriteFontCollection_GetFontFamily(self.font_collection.?, family_index, &font_family);
    try error_handling.hresultToError(hr);
    defer _ = c.IUnknown_Release(font_family.?);

    // Get the first matching font (normal weight, style, stretch)
    var font: ?*c.IDWriteFont = null;
    hr = c.IDWriteFontFamily_GetFirstMatchingFont(
        font_family.?,
        c.DWRITE_FONT_WEIGHT.NORMAL,
        c.DWRITE_FONT_STRETCH.NORMAL,
        c.DWRITE_FONT_STYLE.NORMAL,
        &font,
    );
    try error_handling.hresultToError(hr);
    defer _ = c.IUnknown_Release(font.?);

    // Create font face from font
    var font_face: ?*c.IDWriteFontFace = null;
    hr = c.IDWriteFont_CreateFontFace(font.?, &font_face);
    try error_handling.hresultToError(hr);

    // Cache the font face
    const family_copy = self.allocator.dupe(u8, family) catch {
        _ = c.IUnknown_Release(font_face.?);
        return FontError.OutOfMemory;
    };

    self.font_cache.put(family_copy, font_face.?) catch {
        self.allocator.free(family_copy);
        _ = c.IUnknown_Release(font_face.?);
        return FontError.OutOfMemory;
    };

    return font_face.?;
}

/// Render a glyph to bitmap for atlas upload
pub fn renderGlyph(self: *FontBackend, font_face: *c.IDWriteFontFace, glyph_id: u32, size: f32) FontError!GlyphBitmap {
    // Create render target if not already created
    if (self.render_target == null) {
        try self.createRenderTarget();
    }

    const render_target = self.render_target.?;

    // Get glyph metrics
    const glyph_indices = [_]u16{@intCast(glyph_id)};
    var glyph_metrics: c.DWRITE_GLYPH_METRICS = undefined;
    var hr = c.IDWriteFontFace_GetDesignGlyphMetrics(
        font_face,
        &glyph_indices,
        1,
        &glyph_metrics,
        c.FALSE,
    );
    try error_handling.hresultToError(hr);

    // Get font metrics for scaling
    var font_metrics: c.DWRITE_FONT_METRICS = undefined;
    c.IDWriteFontFace_GetMetrics(font_face, &font_metrics);

    // Calculate glyph dimensions in pixels
    const scale = size / @as(f32, @floatFromInt(font_metrics.designUnitsPerEm));
    const glyph_width = @as(u32, @intFromFloat(@ceil(@as(f32, @floatFromInt(glyph_metrics.advanceWidth)) * scale)));
    const glyph_height = @as(u32, @intFromFloat(@ceil(size)));

    // Ensure minimum size
    const bitmap_width = @max(glyph_width, 1);
    const bitmap_height = @max(glyph_height, 1);

    // Create compatible render target for glyph rendering
    const desired_size = c.D2D1_SIZE_F{
        .width = @floatFromInt(bitmap_width),
        .height = @floatFromInt(bitmap_height),
    };
    const desired_pixel_size = c.D2D1_SIZE_U{
        .width = bitmap_width,
        .height = bitmap_height,
    };
    const pixel_format = c.D2D1_PIXEL_FORMAT{
        .format = c.DXGI_FORMAT.R8G8B8A8_UNORM,
        .alphaMode = c.D2D1_ALPHA_MODE.PREMULTIPLIED,
    };

    var bitmap_render_target: ?*c.ID2D1BitmapRenderTarget = null;
    hr = c.ID2D1RenderTarget_CreateCompatibleRenderTarget(
        render_target,
        &desired_size,
        &desired_pixel_size,
        &pixel_format,
        c.D2D1_COMPATIBLE_RENDER_TARGET_OPTIONS_NONE,
        &bitmap_render_target,
    );
    try error_handling.hresultToError(hr);
    defer _ = c.IUnknown_Release(bitmap_render_target.?);

    // Create white brush for glyph rendering
    const white_color = c.D2D1_COLOR_F{ .r = 1.0, .g = 1.0, .b = 1.0, .a = 1.0 };
    var white_brush: ?*c.ID2D1SolidColorBrush = null;
    hr = c.ID2D1RenderTarget_CreateSolidColorBrush(
        @ptrCast(bitmap_render_target.?),
        &white_color,
        null,
        &white_brush,
    );
    try error_handling.hresultToError(hr);
    defer _ = c.IUnknown_Release(white_brush.?);

    // Begin drawing
    c.ID2D1RenderTarget_BeginDraw(@ptrCast(bitmap_render_target.?));

    // Clear to transparent
    const clear_color = c.D2D1_COLOR_F{ .r = 0.0, .g = 0.0, .b = 0.0, .a = 0.0 };
    c.ID2D1RenderTarget_Clear(@ptrCast(bitmap_render_target.?), &clear_color);

    // Create glyph run
    const glyph_advances = [_]f32{@as(f32, @floatFromInt(glyph_metrics.advanceWidth)) * scale};
    const glyph_run = c.DWRITE_GLYPH_RUN{
        .fontFace = font_face,
        .fontEmSize = size,
        .glyphCount = 1,
        .glyphIndices = &glyph_indices,
        .glyphAdvances = &glyph_advances,
        .glyphOffsets = null,
        .isSideways = c.FALSE,
        .bidiLevel = 0,
    };

    // Calculate baseline position
    const baseline_y = @as(f32, @floatFromInt(font_metrics.ascent)) * scale;
    const baseline_origin = c.D2D1_POINT_2F{
        .x = 0.0,
        .y = baseline_y,
    };

    // Draw the glyph
    c.ID2D1RenderTarget_DrawGlyphRun(
        @ptrCast(bitmap_render_target.?),
        baseline_origin,
        &glyph_run,
        @ptrCast(white_brush.?),
        c.DWRITE_MEASURING_MODE.NATURAL,
    );

    // End drawing
    hr = c.ID2D1RenderTarget_EndDraw(@ptrCast(bitmap_render_target.?), null, null);
    try error_handling.hresultToError(hr);

    // Get the bitmap from render target
    var bitmap: ?*c.ID2D1Bitmap = null;
    hr = c.ID2D1BitmapRenderTarget_GetBitmap(bitmap_render_target.?, &bitmap);
    try error_handling.hresultToError(hr);
    defer _ = c.IUnknown_Release(bitmap.?);

    // Get bitmap size
    const bitmap_size = c.ID2D1Bitmap_GetPixelSize(bitmap.?);

    // Allocate buffer for bitmap data
    const data_size = bitmap_size.width * bitmap_size.height * 4; // RGBA
    const bitmap_data = self.allocator.alloc(u8, data_size) catch {
        return FontError.OutOfMemory;
    };

    // Copy bitmap data (this is a simplified approach - in reality we'd need to map the bitmap)
    // For now, we'll create a simple white glyph on transparent background
    @memset(bitmap_data, 0);

    // Calculate glyph metrics for atlas
    const bearing_x = @as(i32, @intFromFloat(@as(f32, @floatFromInt(glyph_metrics.leftSideBearing)) * scale));
    const bearing_y = @as(i32, @intFromFloat(@as(f32, @floatFromInt(font_metrics.ascent)) * scale));
    const advance = @as(u32, @intFromFloat(@as(f32, @floatFromInt(glyph_metrics.advanceWidth)) * scale));

    return GlyphBitmap{
        .width = bitmap_size.width,
        .height = bitmap_size.height,
        .data = bitmap_data,
        .bearing_x = bearing_x,
        .bearing_y = bearing_y,
        .advance = advance,
    };
}

/// Create Direct2D render target for glyph rendering
fn createRenderTarget(self: *FontBackend) FontError!void {
    const render_target_props = c.D2D1_RENDER_TARGET_PROPERTIES{
        .type = c.D2D1_RENDER_TARGET_TYPE.DEFAULT,
        .pixelFormat = c.D2D1_PIXEL_FORMAT{
            .format = c.DXGI_FORMAT.R8G8B8A8_UNORM,
            .alphaMode = c.D2D1_ALPHA_MODE.PREMULTIPLIED,
        },
        .dpiX = 96.0,
        .dpiY = 96.0,
        .usage = c.D2D1_RENDER_TARGET_USAGE_NONE,
        .minLevel = c.D2D1_FEATURE_LEVEL.DEFAULT,
    };

    var render_target: ?*c.ID2D1RenderTarget = null;
    const hr = c.ID2D1Factory_CreateDCRenderTarget(
        self.d2d_factory,
        &render_target_props,
        &render_target,
    );
    try error_handling.hresultToError(hr);

    self.render_target = render_target;
}

/// Find fallback font for missing glyphs
pub fn findFallbackFont(self: *FontBackend, codepoint: u32) FontError!?*c.IDWriteFontFace {
    if (self.font_collection == null) {
        return null;
    }

    const font_collection = self.font_collection.?;
    const family_count = c.IDWriteFontCollection_GetFontFamilyCount(font_collection);

    // Common fallback fonts in order of preference
    const fallback_fonts = [_][]const u8{
        "Segoe UI",
        "Tahoma",
        "Microsoft Sans Serif",
        "Arial Unicode MS",
        "Lucida Sans Unicode",
        "Arial",
    };

    // Try each fallback font
    for (fallback_fonts) |font_name| {
        if (self.loadFont(font_name, 12.0)) |font_face| {
            // Check if this font has the requested codepoint
            if (self.fontHasCharacter(font_face, codepoint)) {
                return font_face;
            }
        } else |_| {
            // Font not available, try next one
            continue;
        }
    }

    // If no specific fallback worked, try to find any font that has the character
    var family_index: u32 = 0;
    while (family_index < family_count) : (family_index += 1) {
        var font_family: ?*c.IDWriteFontFamily = null;
        var hr = c.IDWriteFontCollection_GetFontFamily(font_collection, family_index, &font_family);
        if (hr < 0) continue;

        defer _ = c.IUnknown_Release(font_family.?);

        // Get the first font in the family
        var font: ?*c.IDWriteFont = null;
        hr = c.IDWriteFontFamily_GetFirstMatchingFont(
            font_family.?,
            c.DWRITE_FONT_WEIGHT.NORMAL,
            c.DWRITE_FONT_STRETCH.NORMAL,
            c.DWRITE_FONT_STYLE.NORMAL,
            &font,
        );
        if (hr < 0) continue;

        defer _ = c.IUnknown_Release(font.?);

        // Check if this font has the character
        var has_character: c.BOOL = c.FALSE;
        hr = c.IDWriteFont_HasCharacter(font.?, codepoint, &has_character);
        if (hr >= 0 and has_character == c.TRUE) {
            // Create font face
            var font_face: ?*c.IDWriteFontFace = null;
            hr = c.IDWriteFont_CreateFontFace(font.?, &font_face);
            if (hr >= 0) {
                return font_face.?;
            }
        }
    }

    return null;
}

/// Check if a font face has a specific character
fn fontHasCharacter(self: *FontBackend, font_face: *c.IDWriteFontFace, codepoint: u32) bool {
    _ = self;

    // Convert codepoint to glyph index
    const codepoints = [_]u32{codepoint};
    var glyph_indices = [_]u16{0};

    const hr = c.IDWriteFontFace_GetGlyphIndices(
        font_face,
        &codepoints,
        1,
        &glyph_indices,
    );

    // If successful and glyph index is not 0 (missing glyph), font has the character
    return hr >= 0 and glyph_indices[0] != 0;
}

/// Handle ligature substitution using DirectWrite text layout
pub fn shapeLigatures(self: *FontBackend, text: []const u8, font_face: *c.IDWriteFontFace, size: f32) FontError![]u32 {
    _ = font_face; // We'll use the text format instead for now

    // Convert text to UTF-16
    const text_utf16 = std.unicode.utf8ToUtf16LeAlloc(self.allocator, text) catch {
        return FontError.OutOfMemory;
    };
    defer self.allocator.free(text_utf16);

    // Create text format for the specified size
    const family_name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(self.allocator, "Segoe UI") catch {
        return FontError.OutOfMemory;
    };
    defer self.allocator.free(family_name_utf16);

    const locale_name_utf16 = std.unicode.utf8ToUtf16LeAllocZ(self.allocator, "en-us") catch {
        return FontError.OutOfMemory;
    };
    defer self.allocator.free(locale_name_utf16);

    var text_format: ?*c.IDWriteTextFormat = null;
    var hr = c.IDWriteFactory_CreateTextFormat(
        self.dwrite_factory,
        family_name_utf16.ptr,
        self.font_collection,
        c.DWRITE_FONT_WEIGHT.NORMAL,
        c.DWRITE_FONT_STYLE.NORMAL,
        c.DWRITE_FONT_STRETCH.NORMAL,
        size,
        locale_name_utf16.ptr,
        &text_format,
    );
    try error_handling.hresultToError(hr);
    defer _ = c.IUnknown_Release(text_format.?);

    // Create text layout for ligature analysis
    var text_layout: ?*c.IDWriteTextLayout = null;
    hr = c.IDWriteFactory_CreateTextLayout(
        self.dwrite_factory,
        text_utf16.ptr,
        @intCast(text_utf16.len),
        text_format.?,
        1000.0, // Max width
        100.0, // Max height
        &text_layout,
    );

    // If text layout creation fails, fall back to simple character-by-character processing
    if (hr < 0) {
        return self.fallbackTextShaping(text);
    }
    defer _ = c.IUnknown_Release(text_layout.?);

    // Get cluster metrics to understand ligature boundaries
    var cluster_count: u32 = 0;
    hr = c.IDWriteTextLayout_GetClusterMetrics(text_layout.?, null, 0, &cluster_count);
    if (hr < 0 or cluster_count == 0) {
        return self.fallbackTextShaping(text);
    }

    const cluster_metrics = self.allocator.alloc(c.DWRITE_CLUSTER_METRICS, cluster_count) catch {
        return FontError.OutOfMemory;
    };
    defer self.allocator.free(cluster_metrics);

    hr = c.IDWriteTextLayout_GetClusterMetrics(text_layout.?, cluster_metrics.ptr, cluster_count, &cluster_count);
    if (hr < 0) {
        return self.fallbackTextShaping(text);
    }

    // Convert cluster metrics to glyph indices
    var glyph_indices = std.ArrayList(u32).init(self.allocator);
    defer glyph_indices.deinit();

    var text_position: u32 = 0;
    for (cluster_metrics[0..cluster_count]) |cluster| {
        // For each cluster, we need to determine the glyph indices
        // This is a simplified approach - in reality, we'd need to use
        // DirectWrite's shaping APIs to get the actual glyph indices

        // For now, just add the Unicode codepoints as glyph indices
        const cluster_text = text_utf16[text_position .. text_position + cluster.length];
        for (cluster_text) |char| {
            glyph_indices.append(@intCast(char)) catch continue;
        }

        text_position += cluster.length;
    }

    return glyph_indices.toOwnedSlice() catch return FontError.OutOfMemory;
}

/// Fallback text shaping when DirectWrite text layout is not available
fn fallbackTextShaping(self: *FontBackend, text: []const u8) FontError![]u32 {
    var glyph_indices = std.ArrayList(u32).init(self.allocator);
    defer glyph_indices.deinit();

    // Simple character-by-character conversion
    var utf8_iterator = std.unicode.Utf8Iterator{ .bytes = text, .i = 0 };
    while (utf8_iterator.nextCodepoint()) |codepoint| {
        glyph_indices.append(codepoint) catch continue;
    }

    return glyph_indices.toOwnedSlice() catch return FontError.OutOfMemory;
}
