//! Windows application runtime implementation for Ghostty.
//! This manages the Windows application instance, message loop, and surface coordination.

const App = @This();

const std = @import("std");
const builtin = @import("builtin");
const Allocator = std.mem.Allocator;
const apprt = @import("../../apprt.zig");
const configpkg = @import("../../config.zig");
const Config = configpkg.Config;
const CoreApp = @import("../../App.zig");
const c = @import("c.zig");
const error_utils = @import("error.zig");

const Surface = @import("Surface.zig");

const log = std.log.scoped(.win32_app);

/// Windows application instance handle
hinstance: c.HINSTANCE,

/// List of active surfaces (terminal windows)
surfaces: std.ArrayList(*Surface),

/// Core Ghostty application
core_app: *CoreApp,

/// Allocator for this app
allocator: Allocator,

/// Whether the application is running
running: std.atomic.Atomic(bool),

/// Window class name for Ghostty windows
const WINDOW_CLASS_NAME = std.unicode.utf8ToUtf16LeStringLiteral("GhosttyWindow");

pub fn init(
    self: *App,
    core_app: *CoreApp,
    opts: struct {},
) !void {
    _ = opts;
    
    // Get the application instance handle
    const hinstance = c.GetModuleHandleW(null) orelse {
        error_utils.logLastError("Failed to get module handle");
        return error.InitializationFailed;
    };
    
    // Enable per-monitor DPI awareness
    if (c.SetProcessDpiAwarenessContext(c.DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2) == 0) {
        error_utils.logLastError("Failed to set DPI awareness");
        // Continue anyway, this is not fatal
    }
    
    // Register the window class
    try registerWindowClass(hinstance);
    
    self.* = .{
        .hinstance = hinstance,
        .surfaces = std.ArrayList(*Surface).init(core_app.alloc),
        .core_app = core_app,
        .allocator = core_app.alloc,
        .running = std.atomic.Atomic(bool).init(false),
    };
    
    log.info("Windows application initialized", .{});
}

pub fn run(self: *App) !void {
    self.running.store(true, .SeqCst);
    
    log.info("Starting Windows message loop", .{});
    
    var msg: c.MSG = undefined;
    
    while (self.running.load(.SeqCst)) {
        // Get message from the queue
        const result = c.GetMessageW(&msg, null, 0, 0);
        
        if (result == 0) {
            // WM_QUIT received
            log.info("WM_QUIT received, exiting message loop", .{});
            break;
        } else if (result == -1) {
            // Error occurred
            error_utils.logLastError("GetMessageW failed");
            return error.Unknown;
        }
        
        // Translate and dispatch the message
        _ = c.TranslateMessage(&msg);
        _ = c.DispatchMessageW(&msg);
        
        // Tick the core app to process any pending events
        try self.core_app.tick(self);
    }
    
    log.info("Windows message loop ended", .{});
}

pub fn terminate(self: *App) void {
    log.info("Terminating Windows application", .{});
    
    // Stop the message loop
    self.running.store(false, .SeqCst);
    
    // Post quit message to ensure message loop exits
    c.PostQuitMessage(0);
    
    // Clean up surfaces
    for (self.surfaces.items) |surface| {
        surface.deinit();
    }
    self.surfaces.deinit();
}

/// Called by CoreApp to wake up the event loop
pub fn wakeup(self: *App) void {
    // Post a custom message to wake up the message loop
    // We can use WM_NULL which is safe and does nothing
    _ = c.PostThreadMessageW(c.GetCurrentThreadId(), c.WM_NULL, 0, 0);
}

pub fn performAction(
    self: *App,
    target: apprt.Target,
    comptime action: apprt.Action.Key,
    value: apprt.Action.Value(action),
) !bool {
    _ = self;
    _ = target;
    _ = action;
    _ = value;
    
    // TODO: Implement Windows-specific actions
    return false;
}

/// Create a new surface (terminal window)
pub fn createSurface(self: *App) !*Surface {
    const surface = try self.allocator.create(Surface);
    errdefer self.allocator.destroy(surface);
    
    try surface.init(self);
    try self.surfaces.append(surface);
    
    log.info("Created new surface, total surfaces: {d}", .{self.surfaces.items.len});
    
    return surface;
}

/// Remove a surface from the app
pub fn removeSurface(self: *App, surface: *Surface) void {
    // Find and remove the surface from our list
    for (self.surfaces.items, 0..) |s, i| {
        if (s == surface) {
            _ = self.surfaces.swapRemove(i);
            break;
        }
    }
    
    log.info("Removed surface, remaining surfaces: {d}", .{self.surfaces.items.len});
    
    // If no surfaces remain, quit the application
    if (self.surfaces.items.len == 0) {
        log.info("No surfaces remaining, terminating application", .{});
        self.terminate();
    }
}

/// Process Windows messages in a non-blocking way
pub fn processMessages(self: *App) !bool {
    var msg: c.MSG = undefined;
    
    // Process all available messages without blocking
    while (c.PeekMessageW(&msg, null, 0, 0, c.PM_REMOVE) != 0) {
        if (msg.message == c.WM_QUIT) {
            log.info("WM_QUIT received in processMessages", .{});
            self.running.store(false, .SeqCst);
            return false;
        }
        
        _ = c.TranslateMessage(&msg);
        _ = c.DispatchMessageW(&msg);
    }
    
    return self.running.load(.SeqCst);
}

/// Register the window class for Ghostty windows
fn registerWindowClass(hinstance: c.HINSTANCE) !void {
    const wc = c.WNDCLASSEXW{
        .cbSize = @sizeOf(c.WNDCLASSEXW),
        .style = c.CS_HREDRAW | c.CS_VREDRAW | c.CS_OWNDC,
        .lpfnWndProc = windowProc,
        .cbClsExtra = 0,
        .cbWndExtra = 0,
        .hInstance = hinstance,
        .hIcon = null, // TODO: Load application icon
        .hCursor = null, // TODO: Load default cursor
        .hbrBackground = null, // We'll handle our own background
        .lpszMenuName = null,
        .lpszClassName = WINDOW_CLASS_NAME,
        .hIconSm = null,
    };
    
    const atom = c.RegisterClassExW(&wc);
    if (atom == 0) {
        error_utils.logLastError("Failed to register window class");
        return error.InitializationFailed;
    }
    
    log.info("Registered window class: {s}", .{WINDOW_CLASS_NAME});
}

/// Windows window procedure - routes messages to the appropriate surface
fn windowProc(
    hwnd: c.HWND,
    msg: c.UINT,
    wparam: c.WPARAM,
    lparam: c.LPARAM,
) callconv(c.WINAPI) c.LRESULT {
    // Get the surface pointer from the window's user data
    const surface_ptr = c.GetWindowLongPtrW(hwnd, c.GWLP_USERDATA);
    
    if (surface_ptr != 0) {
        const surface: *Surface = @ptrFromInt(@as(usize, @intCast(surface_ptr)));
        return surface.handleMessage(msg, wparam, lparam);
    }
    
    // For messages before WM_CREATE or after surface is destroyed
    return c.DefWindowProcW(hwnd, msg, wparam, lparam);
}

/// Send IPC to a running Ghostty instance
pub fn performIpc(
    alloc: Allocator,
    target: apprt.ipc.Target,
    comptime action: apprt.ipc.Action.Key,
    value: apprt.ipc.Action.Value(action),
) !bool {
    _ = alloc;
    _ = target;
    _ = action;
    _ = value;
    
    // TODO: Implement Windows IPC (named pipes, etc.)
    return false;
}

/// Redraw inspector for the given surface
pub fn redrawInspector(_: *App, surface: *Surface) void {
    _ = surface;
    // TODO: Implement inspector redraw if needed
}