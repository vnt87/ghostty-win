//! Windows input handling for Ghostty.
//! This module handles keyboard, mouse, and IME input from Windows messages.

const InputHandler = @This();

const std = @import("std");
const c = @import("c.zig");
const Surface = @import("Surface.zig");

const log = std.log.scoped(.win32_input);

/// Surface this input handler belongs to
surface: *Surface,

/// Current key state (for tracking pressed keys)
key_state: [256]bool,

/// Current modifier state
modifiers: Modifiers,

/// IME composition state
ime_composition: ?[]const u8,

/// Modifier key state
const Modifiers = struct {
    ctrl: bool = false,
    alt: bool = false,
    shift: bool = false,
    win: bool = false,
};

pub fn init(surface: *Surface) InputHandler {
    return .{
        .surface = surface,
        .key_state = [_]bool{false} ** 256,
        .modifiers = .{},
        .ime_composition = null,
    };
}

pub fn deinit(self: *InputHandler) void {
    if (self.ime_composition) |comp| {
        self.surface.app.allocator.free(comp);
    }
}

/// Handle WM_KEYDOWN message
pub fn handleKeyDown(
    self: *InputHandler,
    vkey: u32,
    scancode: u32,
    flags: u32,
) !void {
    _ = scancode;
    _ = flags;
    
    // Update key state
    if (vkey < self.key_state.len) {
        self.key_state[vkey] = true;
    }
    
    // Update modifier state
    self.updateModifiers();
    
    log.debug("Key down: vkey={}, modifiers=ctrl:{} alt:{} shift:{} win:{}", .{
        vkey, self.modifiers.ctrl, self.modifiers.alt, self.modifiers.shift, self.modifiers.win
    });
    
    // Translate virtual key to terminal sequence
    if (try self.translateKey(vkey, true)) |sequence| {
        // TODO: Send sequence to PTY
        log.debug("Key sequence: {s}", .{sequence});
    }
}

/// Handle WM_KEYUP message
pub fn handleKeyUp(
    self: *InputHandler,
    vkey: u32,
    scancode: u32,
    flags: u32,
) !void {
    _ = scancode;
    _ = flags;
    
    // Update key state
    if (vkey < self.key_state.len) {
        self.key_state[vkey] = false;
    }
    
    // Update modifier state
    self.updateModifiers();
    
    log.debug("Key up: vkey={}", .{vkey});
}

/// Handle WM_CHAR message
pub fn handleChar(_: *InputHandler, char: u32) !void {
    // Convert character to UTF-8
    var utf8_buf: [4]u8 = undefined;
    const utf8_len = std.unicode.utf8Encode(@intCast(char), &utf8_buf) catch {
        log.warn("Invalid Unicode character: {}", .{char});
        return;
    };
    
    const utf8_char = utf8_buf[0..utf8_len];
    
    log.debug("Character input: '{}' (U+{X:0>4})", .{ utf8_char, char });
    
    // TODO: Send character to PTY
}

/// Handle mouse messages
pub fn handleMouse(
    _: *InputHandler,
    msg: u32,
    x: i32,
    y: i32,
) !void {
    switch (msg) {
        c.WM_MOUSEMOVE => {
            log.debug("Mouse move: ({}, {})", .{ x, y });
            // TODO: Handle mouse tracking if enabled
        },
        
        c.WM_LBUTTONDOWN => {
            log.debug("Left button down: ({}, {})", .{ x, y });
            // TODO: Handle mouse selection start
        },
        
        c.WM_LBUTTONUP => {
            log.debug("Left button up: ({}, {})", .{ x, y });
            // TODO: Handle mouse selection end
        },
        
        c.WM_RBUTTONDOWN => {
            log.debug("Right button down: ({}, {})", .{ x, y });
            // TODO: Handle context menu or paste
        },
        
        c.WM_RBUTTONUP => {
            log.debug("Right button up: ({}, {})", .{ x, y });
        },
        
        c.WM_MOUSEWHEEL => {
            const delta = @as(i16, @truncate(@as(u32, @bitCast(x)) >> 16));
            log.debug("Mouse wheel: delta={}", .{delta});
            // TODO: Handle scrolling
        },
        
        else => {},
    }
}

/// Handle IME messages
pub fn handleIME(
    _: *InputHandler,
    msg: u32,
    wparam: c.WPARAM,
    lparam: c.LPARAM,
) !void {
    _ = wparam;
    _ = lparam;
    
    switch (msg) {
        c.WM_IME_STARTCOMPOSITION => {
            log.debug("IME composition started", .{});
            // TODO: Start IME composition
        },
        
        c.WM_IME_COMPOSITION => {
            log.debug("IME composition update", .{});
            // TODO: Update IME composition
        },
        
        c.WM_IME_ENDCOMPOSITION => {
            log.debug("IME composition ended", .{});
            // TODO: End IME composition
        },
        
        else => {},
    }
}

/// Update modifier key state
fn updateModifiers(self: *InputHandler) void {
    self.modifiers.ctrl = self.key_state[c.VK_CONTROL];
    self.modifiers.alt = self.key_state[c.VK_MENU];
    self.modifiers.shift = self.key_state[c.VK_SHIFT];
    self.modifiers.win = self.key_state[c.VK_LWIN] or self.key_state[c.VK_RWIN];
}

/// Translate virtual key code to terminal sequence
fn translateKey(self: *InputHandler, vkey: u32, pressed: bool) !?[]const u8 {
    if (!pressed) return null;
    
    // Handle special keys
    return switch (vkey) {
        c.VK_RETURN => if (self.modifiers.ctrl) "\r" else "\r\n",
        c.VK_BACK => "\x08",
        c.VK_TAB => if (self.modifiers.shift) "\x1b[Z" else "\t",
        c.VK_ESCAPE => "\x1b",
        
        // Arrow keys
        c.VK_UP => if (self.modifiers.ctrl) "\x1b[1;5A" else "\x1b[A",
        c.VK_DOWN => if (self.modifiers.ctrl) "\x1b[1;5B" else "\x1b[B",
        c.VK_RIGHT => if (self.modifiers.ctrl) "\x1b[1;5C" else "\x1b[C",
        c.VK_LEFT => if (self.modifiers.ctrl) "\x1b[1;5D" else "\x1b[D",
        
        // Navigation keys
        c.VK_HOME => if (self.modifiers.ctrl) "\x1b[1;5H" else "\x1b[H",
        c.VK_END => if (self.modifiers.ctrl) "\x1b[1;5F" else "\x1b[F",
        c.VK_PRIOR => if (self.modifiers.ctrl) "\x1b[1;5~" else "\x1b[5~", // Page Up
        c.VK_NEXT => if (self.modifiers.ctrl) "\x1b[1;6~" else "\x1b[6~",  // Page Down
        c.VK_DELETE => if (self.modifiers.ctrl) "\x1b[1;5P" else "\x1b[P",
        
        // Function keys
        c.VK_F1 => "\x1b[11~",
        c.VK_F2 => "\x1b[12~",
        c.VK_F3 => "\x1b[13~",
        c.VK_F4 => "\x1b[14~",
        c.VK_F5 => "\x1b[15~",
        c.VK_F6 => "\x1b[17~",
        c.VK_F7 => "\x1b[18~",
        c.VK_F8 => "\x1b[19~",
        c.VK_F9 => "\x1b[20~",
        c.VK_F10 => "\x1b[21~",
        c.VK_F11 => "\x1b[23~",
        c.VK_F12 => "\x1b[24~",
        
        // Control key combinations
        'A'...'Z' => |key| blk: {
            if (self.modifiers.ctrl) {
                _ = key; // TODO: Convert to ctrl character (key - 'A' + 1) and return sequence
                // TODO: Return single character sequence
                break :blk null;
            }
            break :blk null;
        },
        
        // Let other keys be handled by WM_CHAR
        else => null,
    };
}

/// Handle clipboard operations
pub fn handleClipboard(self: *InputHandler, operation: enum { copy, paste }) !void {
    switch (operation) {
        .copy => {
            log.debug("Copy to clipboard requested", .{});
            // TODO: Copy selected text to clipboard
        },
        
        .paste => {
            log.debug("Paste from clipboard requested", .{});
            // TODO: Get text from clipboard and send to PTY
            try self.pasteFromClipboard();
        },
    }
}

/// Paste text from Windows clipboard
fn pasteFromClipboard(self: *InputHandler) !void {
    // Open clipboard
    if (c.OpenClipboard(self.surface.hwnd) == 0) {
        log.warn("Failed to open clipboard", .{});
        return;
    }
    defer _ = c.CloseClipboard();
    
    // Get clipboard data
    const handle = c.GetClipboardData(c.CF_UNICODETEXT);
    if (handle == null) {
        log.debug("No Unicode text in clipboard", .{});
        return;
    }
    
    // Lock the clipboard data
    const data_ptr = c.GlobalLock(handle);
    if (data_ptr == null) {
        log.warn("Failed to lock clipboard data", .{});
        return;
    }
    defer _ = c.GlobalUnlock(handle);
    
    // Convert UTF-16 to UTF-8
    const utf16_ptr: [*:0]const u16 = @ptrCast(@alignCast(data_ptr));
    const utf16_len = std.mem.len(utf16_ptr);
    const utf16_slice = utf16_ptr[0..utf16_len];
    
    const utf8_text = std.unicode.utf16leToUtf8Alloc(
        self.surface.app.allocator,
        utf16_slice,
    ) catch |err| {
        log.warn("Failed to convert clipboard text to UTF-8: {}", .{err});
        return;
    };
    defer self.surface.app.allocator.free(utf8_text);
    
    log.debug("Pasting {} bytes from clipboard", .{utf8_text.len});
    
    // TODO: Send text to PTY
}