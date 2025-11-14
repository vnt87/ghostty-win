//! Windows threading optimizations
//! Provides thread pool management, work queue optimization, and synchronization utilities

const std = @import("std");
const c = @import("c.zig");
const Allocator = std.mem.Allocator;

const log = std.log.scoped(.win32_threading);

/// Windows thread pool wrapper
pub const ThreadPool = struct {
    /// Windows thread pool handle
    pool: c.PTP_POOL,

    /// Thread pool environment
    callback_environ: c.TP_CALLBACK_ENVIRON,

    /// Cleanup group for managing work items
    cleanup_group: c.PTP_CLEANUP_GROUP,

    /// Number of threads in the pool
    thread_count: u32,

    /// Allocator
    allocator: Allocator,

    pub fn init(allocator: Allocator, thread_count: ?u32) !ThreadPool {
        // Create thread pool
        const pool = c.CreateThreadpool(null) orelse return error.FailedToCreateThreadPool;
        errdefer c.CloseThreadpool(pool);

        // Set thread count (0 = use system default)
        const count = thread_count orelse 0;
        if (count > 0) {
            c.SetThreadpoolThreadMinimum(pool, count);
            c.SetThreadpoolThreadMaximum(pool, count);
        }

        // Initialize callback environment
        var callback_environ: c.TP_CALLBACK_ENVIRON = undefined;
        c.InitializeThreadpoolEnvironment(&callback_environ);
        c.SetThreadpoolCallbackPool(&callback_environ, pool);

        // Create cleanup group
        const cleanup_group = c.CreateThreadpoolCleanupGroup() orelse {
            c.DestroyThreadpoolEnvironment(&callback_environ);
            c.CloseThreadpool(pool);
            return error.FailedToCreateCleanupGroup;
        };

        c.SetThreadpoolCallbackCleanupGroup(&callback_environ, cleanup_group, null);

        log.info("Thread pool created with {} threads", .{count});

        return ThreadPool{
            .pool = pool,
            .callback_environ = callback_environ,
            .cleanup_group = cleanup_group,
            .thread_count = count,
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *ThreadPool) void {
        // Wait for all work items to complete
        c.CloseThreadpoolCleanupGroupMembers(self.cleanup_group, c.FALSE, null);
        c.CloseThreadpoolCleanupGroup(self.cleanup_group);
        c.DestroyThreadpoolEnvironment(&self.callback_environ);
        c.CloseThreadpool(self.pool);

        log.info("Thread pool destroyed", .{});
    }

    /// Submit work to the thread pool
    pub fn submitWork(self: *ThreadPool, comptime Context: type, context: *Context, comptime callback: fn (*Context) void) !void {
        const WorkContext = struct {
            user_context: *Context,
            user_callback: *const fn (*Context) void,

            fn workCallback(instance: c.PTP_CALLBACK_INSTANCE, context_ptr: ?*anyopaque, work: c.PTP_WORK) callconv(.C) void {
                _ = instance;
                _ = work;

                const ctx = @as(*@This(), @ptrCast(@alignCast(context_ptr)));
                ctx.user_callback(ctx.user_context);
            }
        };

        const work_context = try self.allocator.create(WorkContext);
        work_context.* = .{
            .user_context = context,
            .user_callback = callback,
        };

        const work = c.CreateThreadpoolWork(
            WorkContext.workCallback,
            work_context,
            &self.callback_environ,
        ) orelse return error.FailedToCreateWork;

        c.SubmitThreadpoolWork(work);
    }
};

/// Lock-free ring buffer for PTY I/O
pub fn RingBuffer(comptime T: type, comptime size: usize) type {
    return struct {
        const Self = @This();

        buffer: [size]T,
        read_pos: std.atomic.Value(usize),
        write_pos: std.atomic.Value(usize),

        pub fn init() Self {
            return Self{
                .buffer = undefined,
                .read_pos = std.atomic.Value(usize).init(0),
                .write_pos = std.atomic.Value(usize).init(0),
            };
        }

        /// Try to push an item into the buffer
        pub fn push(self: *Self, item: T) bool {
            const write = self.write_pos.load(.acquire);
            const next_write = (write + 1) % size;
            const read = self.read_pos.load(.acquire);

            // Check if buffer is full
            if (next_write == read) {
                return false;
            }

            self.buffer[write] = item;
            self.write_pos.store(next_write, .release);
            return true;
        }

        /// Try to pop an item from the buffer
        pub fn pop(self: *Self) ?T {
            const read = self.read_pos.load(.acquire);
            const write = self.write_pos.load(.acquire);

            // Check if buffer is empty
            if (read == write) {
                return null;
            }

            const item = self.buffer[read];
            const next_read = (read + 1) % size;
            self.read_pos.store(next_read, .release);
            return item;
        }

        /// Check if buffer is empty
        pub fn isEmpty(self: *const Self) bool {
            return self.read_pos.load(.acquire) == self.write_pos.load(.acquire);
        }

        /// Check if buffer is full
        pub fn isFull(self: *const Self) bool {
            const write = self.write_pos.load(.acquire);
            const next_write = (write + 1) % size;
            const read = self.read_pos.load(.acquire);
            return next_write == read;
        }

        /// Get approximate number of items in buffer
        pub fn count(self: *const Self) usize {
            const write = self.write_pos.load(.acquire);
            const read = self.read_pos.load(.acquire);

            if (write >= read) {
                return write - read;
            } else {
                return size - read + write;
            }
        }
    };
}

/// Optimized PTY I/O buffer
pub const PTYBuffer = struct {
    /// Ring buffer for output data
    output_buffer: RingBuffer(u8, 64 * 1024), // 64KB

    /// Ring buffer for input data
    input_buffer: RingBuffer(u8, 4 * 1024), // 4KB

    /// Event for signaling data availability
    data_available_event: c.HANDLE,

    pub fn init() !PTYBuffer {
        const event = c.CreateEventW(null, c.FALSE, c.FALSE, null);
        if (event == null) {
            return error.FailedToCreateEvent;
        }

        return PTYBuffer{
            .output_buffer = RingBuffer(u8, 64 * 1024).init(),
            .input_buffer = RingBuffer(u8, 4 * 1024).init(),
            .data_available_event = event.?,
        };
    }

    pub fn deinit(self: *PTYBuffer) void {
        _ = c.CloseHandle(self.data_available_event);
    }

    /// Write data to output buffer (from PTY)
    pub fn writeOutput(self: *PTYBuffer, data: []const u8) usize {
        var written: usize = 0;
        for (data) |byte| {
            if (!self.output_buffer.push(byte)) {
                break;
            }
            written += 1;
        }

        if (written > 0) {
            _ = c.SetEvent(self.data_available_event);
        }

        return written;
    }

    /// Read data from output buffer (to terminal)
    pub fn readOutput(self: *PTYBuffer, buffer: []u8) usize {
        var read: usize = 0;
        while (read < buffer.len) {
            if (self.output_buffer.pop()) |byte| {
                buffer[read] = byte;
                read += 1;
            } else {
                break;
            }
        }
        return read;
    }

    /// Write data to input buffer (from terminal)
    pub fn writeInput(self: *PTYBuffer, data: []const u8) usize {
        var written: usize = 0;
        for (data) |byte| {
            if (!self.input_buffer.push(byte)) {
                break;
            }
            written += 1;
        }
        return written;
    }

    /// Read data from input buffer (to PTY)
    pub fn readInput(self: *PTYBuffer, buffer: []u8) usize {
        var read: usize = 0;
        while (read < buffer.len) {
            if (self.input_buffer.pop()) |byte| {
                buffer[read] = byte;
                read += 1;
            } else {
                break;
            }
        }
        return read;
    }

    /// Wait for data to be available
    pub fn waitForData(self: *PTYBuffer, timeout_ms: u32) bool {
        const result = c.WaitForSingleObject(self.data_available_event, timeout_ms);
        return result == c.WAIT_OBJECT_0;
    }
};

/// Lightweight spinlock for short critical sections
pub const SpinLock = struct {
    locked: std.atomic.Value(bool),

    pub fn init() SpinLock {
        return SpinLock{
            .locked = std.atomic.Value(bool).init(false),
        };
    }

    pub fn lock(self: *SpinLock) void {
        while (self.locked.swap(true, .acquire)) {
            // Spin with pause instruction to reduce contention
            std.atomic.spinLoopHint();
        }
    }

    pub fn unlock(self: *SpinLock) void {
        self.locked.store(false, .release);
    }

    pub fn tryLock(self: *SpinLock) bool {
        return !self.locked.swap(true, .acquire);
    }
};

/// Thread-safe work queue
pub fn WorkQueue(comptime T: type) type {
    return struct {
        const Self = @This();

        items: std.ArrayList(T),
        mutex: std.Thread.Mutex,
        condition: std.Thread.Condition,
        allocator: Allocator,

        pub fn init(allocator: Allocator) Self {
            return Self{
                .items = std.ArrayList(T).init(allocator),
                .mutex = std.Thread.Mutex{},
                .condition = std.Thread.Condition{},
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *Self) void {
            self.items.deinit();
        }

        /// Push an item to the queue
        pub fn push(self: *Self, item: T) !void {
            self.mutex.lock();
            defer self.mutex.unlock();

            try self.items.append(item);
            self.condition.signal();
        }

        /// Pop an item from the queue (blocking)
        pub fn pop(self: *Self) ?T {
            self.mutex.lock();
            defer self.mutex.unlock();

            while (self.items.items.len == 0) {
                self.condition.wait(&self.mutex);
            }

            return self.items.orderedRemove(0);
        }

        /// Try to pop an item without blocking
        pub fn tryPop(self: *Self) ?T {
            self.mutex.lock();
            defer self.mutex.unlock();

            if (self.items.items.len == 0) {
                return null;
            }

            return self.items.orderedRemove(0);
        }

        /// Get queue size
        pub fn size(self: *Self) usize {
            self.mutex.lock();
            defer self.mutex.unlock();
            return self.items.items.len;
        }
    };
}

/// Thread priority helper
pub const ThreadPriority = enum {
    idle,
    lowest,
    below_normal,
    normal,
    above_normal,
    highest,
    time_critical,

    fn toWindowsPriority(self: ThreadPriority) c_int {
        return switch (self) {
            .idle => c.THREAD_PRIORITY_IDLE,
            .lowest => c.THREAD_PRIORITY_LOWEST,
            .below_normal => c.THREAD_PRIORITY_BELOW_NORMAL,
            .normal => c.THREAD_PRIORITY_NORMAL,
            .above_normal => c.THREAD_PRIORITY_ABOVE_NORMAL,
            .highest => c.THREAD_PRIORITY_HIGHEST,
            .time_critical => c.THREAD_PRIORITY_TIME_CRITICAL,
        };
    }
};

/// Set the priority of the current thread
pub fn setCurrentThreadPriority(priority: ThreadPriority) !void {
    const handle = c.GetCurrentThread();
    const result = c.SetThreadPriority(handle, priority.toWindowsPriority());
    if (result == 0) {
        return error.FailedToSetPriority;
    }
}

/// Set thread affinity to specific CPU cores
pub fn setThreadAffinity(thread: c.HANDLE, core_mask: usize) !void {
    const result = c.SetThreadAffinityMask(thread, core_mask);
    if (result == 0) {
        return error.FailedToSetAffinity;
    }
}

test "RingBuffer operations" {
    var buffer = RingBuffer(u32, 4).init();

    // Push items
    try std.testing.expect(buffer.push(1));
    try std.testing.expect(buffer.push(2));
    try std.testing.expect(buffer.push(3));

    // Pop items
    try std.testing.expectEqual(@as(?u32, 1), buffer.pop());
    try std.testing.expectEqual(@as(?u32, 2), buffer.pop());
    try std.testing.expectEqual(@as(?u32, 3), buffer.pop());
    try std.testing.expectEqual(@as(?u32, null), buffer.pop());
}

test "SpinLock basic operations" {
    var lock = SpinLock.init();

    lock.lock();
    try std.testing.expect(!lock.tryLock());
    lock.unlock();
    try std.testing.expect(lock.tryLock());
    lock.unlock();
}
