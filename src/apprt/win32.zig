const internal_os = @import("../os/main.zig");

// The required comptime API for any apprt.
pub const App = @import("win32/App.zig");
pub const Surface = @import("win32/Surface.zig");

// The exported API, custom for the apprt.
pub const c = @import("win32/c.zig");

test {
    @import("std").testing.refAllDecls(@This());
}