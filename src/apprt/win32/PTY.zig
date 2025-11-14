//! Windows ConPTY (Console Pseudo-terminal) implementation for Ghostty.
//! This manages pseudo-terminal sessions using the Windows ConPTY API.

const PTY = @This();

const std = @import("std");
const c = @import("c.zig");
const error_utils = @import("error.zig");

const log = std.log.scoped(.win32_pty);

/// ConPTY handle
hpc: c.HPCON,

/// Process handle for the spawned shell
process: c.HANDLE,

/// Process information
process_info: c.PROCESS_INFORMATION,

/// Input pipe handle (we write to this)
input_pipe: c.HANDLE,

/// Output pipe handle (we read from this)
output_pipe: c.HANDLE,

/// Thread for reading PTY output
read_thread: ?std.Thread,

/// Allocator for this PTY
allocator: std.mem.Allocator,

/// Whether the PTY is running
running: std.atomic.Atomic(bool),

/// Current PTY size
size: struct {
    cols: u16,
    rows: u16,
},

/// Buffer for reading output
read_buffer: [4096]u8,

pub fn init(allocator: std.mem.Allocator, size: struct { cols: u16, rows: u16 }) !PTY {
    var self = PTY{
        .hpc = undefined,
        .process = undefined,
        .process_info = undefined,
        .input_pipe = undefined,
        .output_pipe = undefined,
        .read_thread = null,
        .allocator = allocator,
        .running = std.atomic.Atomic(bool).init(false),
        .size = size,
        .read_buffer = undefined,
    };
    
    // Create pipes for ConPTY communication
    try self.createPipes();
    
    // Create the ConPTY instance
    try self.createConPTY();
    
    log.info("ConPTY initialized with size {}x{}", .{ size.cols, size.rows });
    
    return self;
}

pub fn deinit(self: *PTY) void {
    log.info("Deinitializing ConPTY", .{});
    
    // Stop the read thread
    self.running.store(false, .SeqCst);
    if (self.read_thread) |thread| {
        thread.join();
    }
    
    // Terminate the process if it's still running
    if (self.process != c.INVALID_HANDLE_VALUE) {
        _ = c.TerminateProcess(self.process, 0);
        _ = c.CloseHandle(self.process);
    }
    
    if (self.process_info.hThread != c.INVALID_HANDLE_VALUE) {
        _ = c.CloseHandle(self.process_info.hThread);
    }
    
    // Close ConPTY
    if (self.hpc != null) {
        c.ClosePseudoConsole(self.hpc);
    }
    
    // Close pipes
    if (self.input_pipe != c.INVALID_HANDLE_VALUE) {
        _ = c.CloseHandle(self.input_pipe);
    }
    if (self.output_pipe != c.INVALID_HANDLE_VALUE) {
        _ = c.CloseHandle(self.output_pipe);
    }
}

/// Create input and output pipes for ConPTY
fn createPipes(self: *PTY) !void {
    var input_read: c.HANDLE = undefined;
    var output_write: c.HANDLE = undefined;
    
    // Create input pipe (ConPTY reads from input_read, we write to input_pipe)
    if (c.CreatePipe(&input_read, &self.input_pipe, null, 0) == 0) {
        error_utils.logLastError("Failed to create input pipe");
        return error.PTYCreationFailed;
    }
    
    // Create output pipe (ConPTY writes to output_write, we read from output_pipe)
    if (c.CreatePipe(&self.output_pipe, &output_write, null, 0) == 0) {
        error_utils.logLastError("Failed to create output pipe");
        _ = c.CloseHandle(input_read);
        _ = c.CloseHandle(self.input_pipe);
        return error.PTYCreationFailed;
    }
    
    // Store the handles that ConPTY will use
    self.pty_input = input_read;
    self.pty_output = output_write;
    
    log.debug("Created ConPTY pipes", .{});
}

/// Create the ConPTY instance
fn createConPTY(self: *PTY) !void {
    const coord = c.COORD{
        .X = @intCast(self.size.cols),
        .Y = @intCast(self.size.rows),
    };
    
    const hr = c.CreatePseudoConsole(
        coord,
        self.pty_input,
        self.pty_output,
        0, // flags
        &self.hpc,
    );
    
    if (hr < 0) {
        error_utils.logWindowsError("Failed to create ConPTY", @bitCast(hr));
        return error.PTYCreationFailed;
    }
    
    log.debug("Created ConPTY instance", .{});
}

/// Spawn a process in the ConPTY
pub fn spawn(self: *PTY, command: []const u8, args: []const []const u8) !void {
    // Build command line
    var command_line = std.ArrayList(u8).init(self.allocator);
    defer command_line.deinit();
    
    try command_line.appendSlice(command);
    for (args) |arg| {
        try command_line.append(' ');
        try command_line.appendSlice(arg);
    }
    
    // Convert to UTF-16
    const command_line_w = try std.unicode.utf8ToUtf16LeWithNull(self.allocator, command_line.items);
    defer self.allocator.free(command_line_w);
    
    // Set up process creation attributes
    var attr_list_size: usize = 0;
    _ = c.InitializeProcThreadAttributeList(null, 1, 0, &attr_list_size);
    
    const attr_list = try self.allocator.alloc(u8, attr_list_size);
    defer self.allocator.free(attr_list);
    
    if (c.InitializeProcThreadAttributeList(attr_list.ptr, 1, 0, &attr_list_size) == 0) {
        error_utils.logLastError("Failed to initialize proc thread attribute list");
        return error.ProcessSpawnFailed;
    }
    defer c.DeleteProcThreadAttributeList(attr_list.ptr);
    
    // Add ConPTY attribute
    if (c.UpdateProcThreadAttribute(
        attr_list.ptr,
        0,
        c.PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE,
        &self.hpc,
        @sizeOf(c.HPCON),
        null,
        null,
    ) == 0) {
        error_utils.logLastError("Failed to update proc thread attribute");
        return error.ProcessSpawnFailed;
    }
    
    // Set up startup info
    var startup_info = c.STARTUPINFOEXW{
        .StartupInfo = .{
            .cb = @sizeOf(c.STARTUPINFOEXW),
            .lpReserved = null,
            .lpDesktop = null,
            .lpTitle = null,
            .dwX = 0,
            .dwY = 0,
            .dwXSize = 0,
            .dwYSize = 0,
            .dwXCountChars = 0,
            .dwYCountChars = 0,
            .dwFillAttribute = 0,
            .dwFlags = 0,
            .wShowWindow = 0,
            .cbReserved2 = 0,
            .lpReserved2 = null,
            .hStdInput = c.INVALID_HANDLE_VALUE,
            .hStdOutput = c.INVALID_HANDLE_VALUE,
            .hStdError = c.INVALID_HANDLE_VALUE,
        },
        .lpAttributeList = attr_list.ptr,
    };
    
    // Create the process
    if (c.CreateProcessW(
        null, // application name
        @ptrCast(command_line_w.ptr), // command line
        null, // process security attributes
        null, // thread security attributes
        c.FALSE, // inherit handles
        c.EXTENDED_STARTUPINFO_PRESENT, // creation flags
        null, // environment
        null, // current directory
        @ptrCast(&startup_info.StartupInfo), // startup info
        &self.process_info, // process information
    ) == 0) {
        error_utils.logLastError("Failed to create process");
        return error.ProcessSpawnFailed;
    }
    
    self.process = self.process_info.hProcess;
    
    // Start the read thread
    self.running.store(true, .SeqCst);
    self.read_thread = try std.Thread.spawn(.{}, readThreadMain, .{self});
    
    log.info("Spawned process: {s}", .{command_line.items});
}

/// Spawn a WSL process in the ConPTY
pub fn spawnWSL(
    self: *PTY,
    distribution: ?[]const u8,
    command: ?[]const u8,
) !void {
    const wsl = @import("wsl.zig");
    
    // Build WSL command
    const wsl_args = try wsl.WSL.buildWslCommand(
        self.allocator,
        self.allocator,
        distribution,
        command,
    );
    defer self.allocator.free(wsl_args);
    
    // Use the first argument as command and rest as args
    if (wsl_args.len == 0) return error.InvalidParameter;
    
    const cmd = wsl_args[0];
    const args = if (wsl_args.len > 1) wsl_args[1..] else &[_][]const u8{};
    
    try self.spawn(cmd, args);
}

/// Spawn PowerShell in the ConPTY
pub fn spawnPowerShell(self: *PTY, version: enum { v5, v7, latest }) !void {
    const command = switch (version) {
        .v7 => "pwsh", // PowerShell 7+
        .v5 => "powershell", // Windows PowerShell 5.1
        .latest => blk: {
            // Try PowerShell 7 first, fall back to 5.1
            const result = std.ChildProcess.exec(.{
                .allocator = self.allocator,
                .argv = &[_][]const u8{ "where", "pwsh" },
            }) catch {
                break :blk "powershell";
            };
            defer self.allocator.free(result.stdout);
            defer self.allocator.free(result.stderr);
            
            break :blk if (result.term.Exited == 0) "pwsh" else "powershell";
        },
    };
    
    try self.spawn(command, &[_][]const u8{});
}

/// Spawn Command Prompt in the ConPTY
pub fn spawnCmd(self: *PTY) !void {
    try self.spawn("cmd.exe", &[_][]const u8{});
}

/// Resize the ConPTY
pub fn resize(self: *PTY, cols: u16, rows: u16) !void {
    const coord = c.COORD{
        .X = @intCast(cols),
        .Y = @intCast(rows),
    };
    
    const hr = c.ResizePseudoConsole(self.hpc, coord);
    if (hr < 0) {
        error_utils.logWindowsError("Failed to resize ConPTY", @bitCast(hr));
        return error.Unknown;
    }
    
    self.size.cols = cols;
    self.size.rows = rows;
    
    log.debug("Resized ConPTY to {}x{}", .{ cols, rows });
}

/// Write data to the PTY input
pub fn write(self: *PTY, data: []const u8) !usize {
    var bytes_written: c.DWORD = 0;
    
    if (c.WriteFile(
        self.input_pipe,
        data.ptr,
        @intCast(data.len),
        &bytes_written,
        null,
    ) == 0) {
        error_utils.logLastError("Failed to write to PTY");
        return error.Unknown;
    }
    
    return bytes_written;
}

/// Read data from the PTY output
pub fn read(self: *PTY, buffer: []u8) !usize {
    var bytes_read: c.DWORD = 0;
    
    if (c.ReadFile(
        self.output_pipe,
        buffer.ptr,
        @intCast(buffer.len),
        &bytes_read,
        null,
    ) == 0) {
        const err = c.GetLastError();
        if (err == c.ERROR_BROKEN_PIPE) {
            // Process has terminated
            return 0;
        }
        error_utils.logWindowsError("Failed to read from PTY", err);
        return error.Unknown;
    }
    
    return bytes_read;
}

/// Check if the process is still running
pub fn isProcessRunning(self: *PTY) bool {
    if (self.process == c.INVALID_HANDLE_VALUE) return false;
    
    const result = c.WaitForSingleObject(self.process, 0);
    return result == c.WAIT_TIMEOUT;
}

/// Get the process exit code
pub fn getExitCode(self: *PTY) !u32 {
    var exit_code: c.DWORD = 0;
    
    if (c.GetExitCodeProcess(self.process, &exit_code) == 0) {
        error_utils.logLastError("Failed to get process exit code");
        return error.Unknown;
    }
    
    return exit_code;
}

/// Thread function for reading PTY output
fn readThreadMain(self: *PTY) void {
    log.debug("PTY read thread started", .{});
    
    while (self.running.load(.SeqCst)) {
        const bytes_read = self.read(&self.read_buffer) catch |err| {
            if (err == error.Unknown) {
                // Check if process is still running
                if (!self.isProcessRunning()) {
                    log.info("Process terminated, stopping read thread", .{});
                    break;
                }
            }
            continue;
        };
        
        if (bytes_read == 0) {
            // Process terminated
            log.info("PTY output closed, stopping read thread", .{});
            break;
        }
        
        // TODO: Forward output to terminal parser
        log.debug("Read {} bytes from PTY", .{bytes_read});
    }
    
    log.debug("PTY read thread ended", .{});
}

// Additional fields needed for pipe management
pty_input: c.HANDLE = undefined,
pty_output: c.HANDLE = undefined;