//! Windows Surface implementation for Ghostty.
//! This manages individual terminal windows using Win32 APIs.

const Surface = @This();

const std = @import("std");
const apprt = @import("../../apprt.zig");
const CoreSurface = @import("../../Surface.zig");
const c = @import("c.zig");
const error_utils = @import("error.zig");

const App = @import("App.zig");
const InputHandler = @import("InputHandler.zig");

const log = std.log.scoped(.win32_surface);

/// Windows window handle
hwnd: c.HWND,

/// Parent application
app: *App,

/// Core surface instance
core_surface: ?*CoreSurface,

/// Window size in pixels
size: apprt.SurfaceSize,

/// DPI scale factor
dpi_scale: f32,

/// Whether the window is focused
focused: bool,

/// Input handler for this surface
input_handler: InputHandler,

pub fn init(self: *Surface, app: *App) !void {
    // Create the window
    const hwnd = c.CreateWindowExW(
        0, // Extended window style
        @import("App.zig").WINDOW_CLASS_NAME,
        std.unicode.utf8ToUtf16LeStringLiteral("Ghostty"), // Window title
        c.WS_OVERLAPPEDWINDOW,
        c.CW_USEDEFAULT, // x
        c.CW_USEDEFAULT, // y
        800, // width
        600, // height
        null, // parent window
        null, // menu
        app.hinstance,
        null, // creation parameters
    ) orelse {
        error_utils.logLastError("Failed to create window");
        return error.WindowCreationFailed;
    };
    
    self.* = .{
        .hwnd = hwnd,
        .app = app,
        .core_surface = null,
        .size = .{ .width = 800, .height = 600 },
        .dpi_scale = 1.0,
        .focused = false,
        .input_handler = undefined,
    };
    
    // Initialize input handler
    self.input_handler = InputHandler.init(self);
    
    // Store the surface pointer in the window's user data
    _ = c.SetWindowLongPtrW(hwnd, c.GWLP_USERDATA, @intCast(@intFromPtr(self)));
    
    // Show the window
    _ = c.ShowWindow(hwnd, c.SW_SHOW);
    _ = c.UpdateWindow(hwnd);
    
    log.info("Created Windows surface with HWND: {*}", .{hwnd});
}

pub fn deinit(self: *Surface) void {
    // Clean up input handler
    self.input_handler.deinit();
    
    if (self.hwnd != null) {
        _ = c.DestroyWindow(self.hwnd);
        log.info("Destroyed Windows surface", .{});
    }
    
    // Remove from app's surface list
    self.app.removeSurface(self);
    
    // Free the surface memory
    self.app.allocator.destroy(self);
}

/// Get the core surface instance
pub fn core(self: *Surface) *CoreSurface {
    return self.core_surface.?;
}

/// Get the runtime app
pub fn rtApp(self: *Surface) *App {
    return self.app;
}

/// Close the surface
pub fn close(self: *Surface, process_active: bool) void {
    _ = process_active;
    
    log.info("Closing Windows surface", .{});
    
    // Post a close message to the window
    _ = c.PostMessageW(self.hwnd, c.WM_CLOSE, 0, 0);
}

/// Get the window title
pub fn getTitle(self: *Surface) ?[:0]const u8 {
    _ = self;
    // TODO: Implement getting window title
    return null;
}

/// Get content scale (DPI scaling)
pub fn getContentScale(self: *const Surface) !apprt.ContentScale {
    return .{ .x = self.dpi_scale, .y = self.dpi_scale };
}

/// Get surface size
pub fn getSize(self: *const Surface) !apprt.SurfaceSize {
    return self.size;
}

/// Get cursor position
pub fn getCursorPos(self: *const Surface) !apprt.CursorPos {
    _ = self;
    // TODO: Implement cursor position tracking
    return .{ .x = 0, .y = 0 };
}

/// Check if clipboard type is supported
pub fn supportsClipboard(
    self: *const Surface,
    clipboard_type: apprt.Clipboard,
) bool {
    _ = self;
    return switch (clipboard_type) {
        .standard => true,
        .selection, .primary => false, // Windows doesn't have selection clipboard
    };
}

/// Request clipboard content
pub fn clipboardRequest(
    self: *Surface,
    clipboard_type: apprt.Clipboard,
    state: apprt.ClipboardRequest,
) !void {
    _ = self;
    _ = clipboard_type;
    _ = state;
    // TODO: Implement clipboard request
}

/// Set clipboard content
pub fn setClipboard(
    self: *Surface,
    clipboard_type: apprt.Clipboard,
    contents: []const apprt.ClipboardContent,
    confirm: bool,
) !void {
    _ = self;
    _ = clipboard_type;
    _ = contents;
    _ = confirm;
    // TODO: Implement clipboard setting
}

/// Get default termio environment
pub fn defaultTermioEnv(self: *Surface) !std.process.EnvMap {
    _ = self;
    // TODO: Implement Windows-specific environment setup
    return std.process.getEnvMap(self.app.allocator);
}

/// Get cgroup path (not applicable on Windows)
pub fn cgroup(self: *Surface) ?[]const u8 {
    _ = self;
    return null;
}

/// Redraw inspector
pub fn redrawInspector(self: *Surface) void {
    _ = self;
    // TODO: Implement inspector redraw if needed
}

/// Handle Windows messages for this surface
pub fn handleMessage(
    self: *Surface,
    msg: c.UINT,
    wparam: c.WPARAM,
    lparam: c.LPARAM,
) c.LRESULT {
    switch (msg) {
        c.WM_CREATE => {
            log.info("WM_CREATE received for surface", .{});
            return 0;
        },
        
        c.WM_DESTROY => {
            log.info("WM_DESTROY received for surface", .{});
            // Remove the surface pointer from window data
            _ = c.SetWindowLongPtrW(self.hwnd, c.GWLP_USERDATA, 0);
            return 0;
        },
        
        c.WM_CLOSE => {
            log.info("WM_CLOSE received for surface", .{});
            self.deinit();
            return 0;
        },
        
        c.WM_SIZE => {
            const width = @as(u32, @intCast(lparam & 0xFFFF));
            const height = @as(u32, @intCast((lparam >> 16) & 0xFFFF));
            
            log.info("WM_SIZE: {}x{}", .{ width, height });
            
            self.size.width = width;
            self.size.height = height;
            
            // TODO: Notify renderer and PTY of size change
            return 0;
        },
        
        c.WM_PAINT => {
            // TODO: Implement painting/rendering
            var ps: c.PAINTSTRUCT = undefined;
            const hdc = c.BeginPaint(self.hwnd, &ps);
            defer _ = c.EndPaint(self.hwnd, &ps);
            
            // For now, just fill with black
            _ = c.FillRect(hdc, &ps.rcPaint, @ptrFromInt(6)); // BLACK_BRUSH
            
            return 0;
        },
        
        c.WM_KEYDOWN => {
            const vkey = @as(u32, @intCast(wparam));
            const scancode = @as(u32, @intCast((lparam >> 16) & 0xFF));
            const flags = @as(u32, @intCast(lparam));
            
            self.input_handler.handleKeyDown(vkey, scancode, flags) catch |err| {
                log.warn("Error handling key down: {}", .{err});
            };
            return 0;
        },
        
        c.WM_KEYUP => {
            const vkey = @as(u32, @intCast(wparam));
            const scancode = @as(u32, @intCast((lparam >> 16) & 0xFF));
            const flags = @as(u32, @intCast(lparam));
            
            self.input_handler.handleKeyUp(vkey, scancode, flags) catch |err| {
                log.warn("Error handling key up: {}", .{err});
            };
            return 0;
        },
        
        c.WM_CHAR => {
            const char = @as(u32, @intCast(wparam));
            
            self.input_handler.handleChar(char) catch |err| {
                log.warn("Error handling character: {}", .{err});
            };
            return 0;
        },
        
        c.WM_MOUSEMOVE,
        c.WM_LBUTTONDOWN,
        c.WM_LBUTTONUP,
        c.WM_RBUTTONDOWN,
        c.WM_RBUTTONUP,
        c.WM_MOUSEWHEEL => {
            const x = @as(i32, @intCast(lparam & 0xFFFF));
            const y = @as(i32, @intCast((lparam >> 16) & 0xFFFF));
            
            self.input_handler.handleMouse(msg, x, y) catch |err| {
                log.warn("Error handling mouse input: {}", .{err});
            };
            return 0;
        },
        
        c.WM_DPICHANGED => {
            const new_dpi = @as(u32, @intCast(wparam & 0xFFFF));
            self.dpi_scale = @as(f32, @floatFromInt(new_dpi)) / 96.0;
            
            log.info("WM_DPICHANGED: new DPI={}, scale={d:.2}", .{ new_dpi, self.dpi_scale });
            
            // TODO: Update rendering for new DPI
            return 0;
        },
        
        else => {
            // Let Windows handle other messages
            return c.DefWindowProcW(self.hwnd, msg, wparam, lparam);
        },
    }
}