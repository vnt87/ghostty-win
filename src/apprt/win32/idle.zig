//! Idle state detection and optimization for Windows
//! Reduces CPU and GPU usage when the terminal is idle

const std = @import("std");
const c = @import("c.zig");

const log = std.log.scoped(.win32_idle);

/// Idle state tracker
pub const IdleTracker = struct {
    /// Last time any activity was detected
    last_activity_time: i64,

    /// Last time output was received from PTY
    last_output_time: i64,

    /// Last time user input was received
    last_input_time: i64,

    /// Idle threshold in milliseconds
    idle_threshold_ms: i64 = 1000, // 1 second

    /// Deep idle threshold in milliseconds (for more aggressive optimizations)
    deep_idle_threshold_ms: i64 = 5000, // 5 seconds

    /// Whether the window is currently minimized
    is_minimized: bool = false,

    /// Whether the window is currently visible
    is_visible: bool = true,

    /// Whether the window has focus
    has_focus: bool = true,

    pub fn init() IdleTracker {
        const now = std.time.milliTimestamp();
        return IdleTracker{
            .last_activity_time = now,
            .last_output_time = now,
            .last_input_time = now,
        };
    }

    /// Mark that PTY output was received
    pub fn markOutput(self: *IdleTracker) void {
        const now = std.time.milliTimestamp();
        self.last_output_time = now;
        self.last_activity_time = now;
    }

    /// Mark that user input was received
    pub fn markInput(self: *IdleTracker) void {
        const now = std.time.milliTimestamp();
        self.last_input_time = now;
        self.last_activity_time = now;
    }

    /// Mark that the window was minimized
    pub fn setMinimized(self: *IdleTracker, minimized: bool) void {
        self.is_minimized = minimized;
        if (!minimized) {
            // Window restored, mark as activity
            self.last_activity_time = std.time.milliTimestamp();
        }
    }

    /// Mark that the window visibility changed
    pub fn setVisible(self: *IdleTracker, visible: bool) void {
        self.is_visible = visible;
        if (visible) {
            self.last_activity_time = std.time.milliTimestamp();
        }
    }

    /// Mark that the window focus changed
    pub fn setFocus(self: *IdleTracker, has_focus: bool) void {
        self.has_focus = has_focus;
        if (has_focus) {
            self.last_activity_time = std.time.milliTimestamp();
        }
    }

    /// Check if the terminal is currently idle
    pub fn isIdle(self: *const IdleTracker) bool {
        const now = std.time.milliTimestamp();
        const idle_time = now - self.last_activity_time;
        return idle_time >= self.idle_threshold_ms;
    }

    /// Check if the terminal is in deep idle state
    pub fn isDeepIdle(self: *const IdleTracker) bool {
        const now = std.time.milliTimestamp();
        const idle_time = now - self.last_activity_time;
        return idle_time >= self.deep_idle_threshold_ms;
    }

    /// Get the current idle time in milliseconds
    pub fn getIdleTime(self: *const IdleTracker) i64 {
        const now = std.time.milliTimestamp();
        return now - self.last_activity_time;
    }

    /// Check if rendering should be skipped
    pub fn shouldSkipRendering(self: *const IdleTracker) bool {
        // Skip rendering if minimized or not visible
        if (self.is_minimized or !self.is_visible) {
            return true;
        }

        // Don't skip if there's recent activity
        return false;
    }

    /// Get recommended frame rate based on idle state
    pub fn getTargetFrameRate(self: *const IdleTracker) u32 {
        if (self.is_minimized or !self.is_visible) {
            return 0; // No rendering
        }

        if (self.isDeepIdle()) {
            return 10; // 10 FPS when deeply idle
        }

        if (self.isIdle()) {
            return 30; // 30 FPS when idle
        }

        return 60; // 60 FPS when active
    }
};

/// Frame pacing controller to avoid unnecessary rendering
pub const FramePacer = struct {
    /// Target frame time in microseconds
    target_frame_time_us: i64,

    /// Last frame timestamp
    last_frame_time: i64,

    /// Frame counter
    frame_count: u64 = 0,

    /// FPS measurement window
    fps_window_start: i64,
    fps_frame_count: u64 = 0,
    current_fps: f32 = 0.0,

    pub fn init(target_fps: u32) FramePacer {
        const now = std.time.microTimestamp();
        return FramePacer{
            .target_frame_time_us = @divTrunc(1_000_000, @as(i64, target_fps)),
            .last_frame_time = now,
            .fps_window_start = now,
        };
    }

    /// Update target FPS
    pub fn setTargetFPS(self: *FramePacer, target_fps: u32) void {
        if (target_fps == 0) {
            self.target_frame_time_us = std.math.maxInt(i64);
        } else {
            self.target_frame_time_us = @divTrunc(1_000_000, @as(i64, target_fps));
        }
    }

    /// Check if enough time has passed to render a new frame
    pub fn shouldRenderFrame(self: *FramePacer) bool {
        const now = std.time.microTimestamp();
        const elapsed = now - self.last_frame_time;
        return elapsed >= self.target_frame_time_us;
    }

    /// Mark that a frame was rendered
    pub fn markFrameRendered(self: *FramePacer) void {
        const now = std.time.microTimestamp();
        self.last_frame_time = now;
        self.frame_count += 1;
        self.fps_frame_count += 1;

        // Update FPS measurement every second
        const window_elapsed = now - self.fps_window_start;
        if (window_elapsed >= 1_000_000) { // 1 second
            self.current_fps = @as(f32, @floatFromInt(self.fps_frame_count)) /
                (@as(f32, @floatFromInt(window_elapsed)) / 1_000_000.0);
            self.fps_window_start = now;
            self.fps_frame_count = 0;
        }
    }

    /// Sleep until the next frame should be rendered
    pub fn waitForNextFrame(self: *FramePacer) void {
        const now = std.time.microTimestamp();
        const elapsed = now - self.last_frame_time;

        if (elapsed < self.target_frame_time_us) {
            const sleep_time_us = self.target_frame_time_us - elapsed;
            const sleep_time_ns = @as(u64, @intCast(sleep_time_us * 1000));
            std.time.sleep(sleep_time_ns);
        }
    }

    /// Get current FPS
    pub fn getCurrentFPS(self: *const FramePacer) f32 {
        return self.current_fps;
    }

    /// Get frame statistics
    pub fn getStats(self: *const FramePacer) FrameStats {
        const now = std.time.microTimestamp();
        const elapsed = now - self.last_frame_time;

        return FrameStats{
            .total_frames = self.frame_count,
            .current_fps = self.current_fps,
            .target_fps = if (self.target_frame_time_us == std.math.maxInt(i64))
                0
            else
                @as(f32, 1_000_000.0) / @as(f32, @floatFromInt(self.target_frame_time_us)),
            .time_since_last_frame_ms = @divTrunc(elapsed, 1000),
        };
    }
};

pub const FrameStats = struct {
    total_frames: u64,
    current_fps: f32,
    target_fps: f32,
    time_since_last_frame_ms: i64,
};

/// GPU resource manager for idle state
pub const GPUResourceManager = struct {
    /// Whether GPU resources are currently released
    resources_released: bool = false,

    /// Idle tracker reference
    idle_tracker: *IdleTracker,

    pub fn init(idle_tracker: *IdleTracker) GPUResourceManager {
        return GPUResourceManager{
            .idle_tracker = idle_tracker,
        };
    }

    /// Check if GPU resources should be released
    pub fn shouldReleaseResources(self: *const GPUResourceManager) bool {
        // Release resources when minimized or deeply idle
        return self.idle_tracker.is_minimized or self.idle_tracker.isDeepIdle();
    }

    /// Mark that resources were released
    pub fn markResourcesReleased(self: *GPUResourceManager) void {
        if (!self.resources_released) {
            log.info("Releasing GPU resources due to idle state", .{});
            self.resources_released = true;
        }
    }

    /// Mark that resources were restored
    pub fn markResourcesRestored(self: *GPUResourceManager) void {
        if (self.resources_released) {
            log.info("Restoring GPU resources", .{});
            self.resources_released = false;
        }
    }

    /// Check if resources need to be restored
    pub fn shouldRestoreResources(self: *const GPUResourceManager) bool {
        return self.resources_released and
            !self.idle_tracker.is_minimized and
            !self.idle_tracker.isDeepIdle();
    }
};

/// Adaptive rendering controller
pub const AdaptiveRenderer = struct {
    idle_tracker: IdleTracker,
    frame_pacer: FramePacer,
    gpu_manager: GPUResourceManager,

    /// Whether adaptive rendering is enabled
    enabled: bool = true,

    pub fn init() AdaptiveRenderer {
        var idle_tracker = IdleTracker.init();
        return AdaptiveRenderer{
            .idle_tracker = idle_tracker,
            .frame_pacer = FramePacer.init(60),
            .gpu_manager = GPUResourceManager.init(&idle_tracker),
        };
    }

    /// Update the adaptive renderer state
    pub fn update(self: *AdaptiveRenderer) void {
        if (!self.enabled) return;

        // Update frame pacer based on idle state
        const target_fps = self.idle_tracker.getTargetFrameRate();
        self.frame_pacer.setTargetFPS(target_fps);

        // Manage GPU resources
        if (self.gpu_manager.shouldReleaseResources()) {
            self.gpu_manager.markResourcesReleased();
        } else if (self.gpu_manager.shouldRestoreResources()) {
            self.gpu_manager.markResourcesRestored();
        }
    }

    /// Check if a frame should be rendered
    pub fn shouldRender(self: *AdaptiveRenderer) bool {
        if (!self.enabled) return true;

        if (self.idle_tracker.shouldSkipRendering()) {
            return false;
        }

        return self.frame_pacer.shouldRenderFrame();
    }

    /// Mark that a frame was rendered
    pub fn markFrameRendered(self: *AdaptiveRenderer) void {
        self.frame_pacer.markFrameRendered();
    }

    /// Get rendering statistics
    pub fn getStats(self: *const AdaptiveRenderer) RenderStats {
        return RenderStats{
            .idle_time_ms = self.idle_tracker.getIdleTime(),
            .is_idle = self.idle_tracker.isIdle(),
            .is_deep_idle = self.idle_tracker.isDeepIdle(),
            .is_minimized = self.idle_tracker.is_minimized,
            .target_fps = self.idle_tracker.getTargetFrameRate(),
            .current_fps = self.frame_pacer.getCurrentFPS(),
            .resources_released = self.gpu_manager.resources_released,
        };
    }
};

pub const RenderStats = struct {
    idle_time_ms: i64,
    is_idle: bool,
    is_deep_idle: bool,
    is_minimized: bool,
    target_fps: u32,
    current_fps: f32,
    resources_released: bool,
};

test "IdleTracker basic operations" {
    var tracker = IdleTracker.init();

    // Initially not idle
    try std.testing.expect(!tracker.isIdle());

    // Simulate idle time
    tracker.last_activity_time = std.time.milliTimestamp() - 2000; // 2 seconds ago
    try std.testing.expect(tracker.isIdle());
    try std.testing.expect(!tracker.isDeepIdle());

    // Mark activity
    tracker.markInput();
    try std.testing.expect(!tracker.isIdle());
}

test "FramePacer timing" {
    var pacer = FramePacer.init(60); // 60 FPS

    // Should be ready to render initially
    try std.testing.expect(pacer.shouldRenderFrame());

    // Mark frame rendered
    pacer.markFrameRendered();

    // Immediately after, should not be ready
    try std.testing.expect(!pacer.shouldRenderFrame());
}
