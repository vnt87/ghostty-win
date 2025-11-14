# Design Document: Windows Support

## Overview

This document outlines the technical design for adding native Windows support to Ghostty. The design follows Ghostty's existing multi-platform architecture pattern, where a shared Zig core (libghostty) is wrapped by platform-specific application runtimes. For Windows, we will create a new `win32` runtime that implements the application runtime interface using native Windows APIs.

The Windows implementation will leverage:
- **Win32 API** for windowing and message handling
- **ConPTY** (Console Pseudo-terminal) for process management
- **Direct3D 11** for GPU-accelerated rendering
- **DirectWrite** for font rendering and text shaping
- **Windows Threading APIs** for efficient concurrency

This design ensures feature parity with existing platforms while respecting Windows conventions and user expectations.

## Architecture

### High-Level Component Structure

```
┌─────────────────────────────────────────────────────────┐
│                    Ghostty Core (Zig)                   │
│              (libghostty / libghostty-vt)               │
└─────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────┐
│              Application Runtime Interface              │
│                  (src/apprt/runtime.zig)                │
└─────────────────────────────────────────────────────────┘
                            │
        ┌───────────────────┼───────────────────┐
        ▼                   ▼                   ▼
   ┌─────────┐        ┌─────────┐        ┌─────────┐
   │   GTK   │        │  macOS  │        │  Win32  │
   │ Runtime │        │ Runtime │        │ Runtime │
   └─────────┘        └─────────┘        └─────────┘
```

### Windows Runtime Architecture

```
┌──────────────────────────────────────────────────────────┐
│                    Windows Runtime                       │
│                  (src/apprt/win32/)                      │
├──────────────────────────────────────────────────────────┤
│                                                          │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐        │
│  │    App     │  │  Surface   │  │   Input    │        │
│  │  (Window   │  │ (Rendering │  │ (Keyboard/ │        │
│  │   Mgmt)    │  │  Context)  │  │   Mouse)   │        │
│  └────────────┘  └────────────┘  └────────────┘        │
│                                                          │
│  ┌────────────┐  ┌────────────┐  ┌────────────┐        │
│  │    PTY     │  │    Font    │  │   Config   │        │
│  │  (ConPTY)  │  │(DirectWrite│  │  (Windows  │        │
│  │            │  │   Backend) │  │   Paths)   │        │
│  └────────────┘  └────────────┘  └────────────┘        │
│                                                          │
│  ┌────────────────────────────────────────────┐         │
│  │         Renderer (Direct3D 11)             │         │
│  │  - Text rendering via DirectWrite          │         │
│  │  - GPU-accelerated glyph atlas             │         │
│  │  - Shader-based effects                    │         │
│  └────────────────────────────────────────────┘         │
└──────────────────────────────────────────────────────────┘
```

## Components and Interfaces

### 1. Runtime Detection and Build Configuration

**File:** `src/apprt/runtime.zig`

**Changes Required:**
- Add `win32` variant to the `Runtime` enum
- Update `default()` function to return `.win32` for Windows targets
- Ensure Windows-specific dependencies are conditionally compiled

**Implementation Details:**
```zig
pub const Runtime = enum {
    none,
    gtk,
    win32,  // New variant

    pub fn default(target: std.Target) Runtime {
        return switch (target.os.tag) {
            .linux, .freebsd => .gtk,
            .windows => .win32,  // New case
            else => .none,
        };
    }
};
```

### 2. Windows Application (App.zig)

**File:** `src/apprt/win32/App.zig`

**Responsibilities:**
- Initialize Windows application instance (HINSTANCE)
- Register window classes
- Manage application-level state and configuration
- Handle application lifecycle events
- Coordinate multiple windows/surfaces
- Process Windows message loop

**Key Data Structures:**
```zig
const App = @This();

allocator: std.mem.Allocator,
hinstance: windows.HINSTANCE,
surfaces: std.ArrayList(*Surface),
config: *config.Config,
message_thread: std.Thread,
running: std.atomic.Atomic(bool),

pub fn init(allocator: std.mem.Allocator, cfg: *config.Config) !App;
pub fn deinit(self: *App) void;
pub fn run(self: *App) !void;
pub fn createSurface(self: *App) !*Surface;
pub fn processMessages(self: *App) !bool;
```

**Windows Message Loop:**
The message loop will run on the main thread and dispatch events to appropriate surfaces. We'll use `GetMessage`/`DispatchMessage` for the primary loop with `PeekMessage` for non-blocking checks.

### 3. Windows Surface (Surface.zig)

**File:** `src/apprt/win32/Surface.zig`

**Responsibilities:**
- Create and manage individual terminal windows (HWND)
- Handle window-specific messages (WM_SIZE, WM_PAINT, WM_CLOSE, etc.)
- Coordinate rendering pipeline
- Manage input focus and IME
- Interface with PTY for process I/O

**Key Data Structures:**
```zig
const Surface = @This();

app: *App,
hwnd: windows.HWND,
renderer: *Renderer,
pty: *PTY,
input_handler: InputHandler,
size: apprt.SurfaceSize,
dpi_scale: f32,
ime_context: ?windows.HIMC,

pub fn init(app: *App, config: *config.Config) !*Surface;
pub fn deinit(self: *Surface) void;
pub fn resize(self: *Surface, width: u32, height: u32) !void;
pub fn render(self: *Surface) !void;
pub fn handleMessage(self: *Surface, msg: u32, wparam: windows.WPARAM, lparam: windows.LPARAM) windows.LRESULT;
```

**Window Procedure:**
Each surface will have a window procedure that handles Windows messages. We'll store the Surface pointer in the window's user data (GWLP_USERDATA) for message routing.

### 4. ConPTY Integration (PTY.zig)

**File:** `src/apprt/win32/PTY.zig`

**Responsibilities:**
- Create and manage ConPTY instances
- Launch Windows processes (PowerShell, cmd.exe, WSL)
- Handle process I/O through pipes
- Manage process lifecycle and termination
- Support PTY resizing

**Key Data Structures:**
```zig
const PTY = @This();

hpc: windows.HPCON,  // Pseudo-console handle
process: windows.HANDLE,
input_pipe: windows.HANDLE,
output_pipe: windows.HANDLE,
read_thread: std.Thread,
size: struct { cols: u16, rows: u16 },

pub fn init(allocator: std.mem.Allocator, size: struct { cols: u16, rows: u16 }) !PTY;
pub fn deinit(self: *PTY) void;
pub fn spawn(self: *PTY, command: []const u8, args: []const []const u8) !void;
pub fn resize(self: *PTY, cols: u16, rows: u16) !void;
pub fn write(self: *PTY, data: []const u8) !usize;
pub fn read(self: *PTY, buffer: []u8) !usize;
```

**ConPTY Workflow:**
1. Create input/output pipe pairs using `CreatePipe`
2. Call `CreatePseudoConsole` with pipe handles and initial size
3. Set up `STARTUPINFOEX` with `PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE`
4. Launch process with `CreateProcessW`
5. Read from output pipe on dedicated thread
6. Write user input to input pipe
7. Call `ResizePseudoConsole` when terminal size changes

### 5. Input Handling (InputHandler.zig)

**File:** `src/apprt/win32/InputHandler.zig`

**Responsibilities:**
- Process WM_KEYDOWN, WM_KEYUP, WM_CHAR messages
- Handle WM_MOUSEMOVE, WM_LBUTTONDOWN, WM_MOUSEWHEEL, etc.
- Translate Windows virtual key codes to terminal sequences
- Manage IME composition for international input
- Handle clipboard operations

**Key Data Structures:**
```zig
const InputHandler = @This();

surface: *Surface,
key_state: [256]bool,  // Track key states
ime_composition: ?[]const u8,
modifiers: struct {
    ctrl: bool,
    alt: bool,
    shift: bool,
    win: bool,
},

pub fn init(surface: *Surface) InputHandler;
pub fn handleKeyDown(self: *InputHandler, vkey: u32, scancode: u32, flags: u32) !void;
pub fn handleChar(self: *InputHandler, char: u32) !void;
pub fn handleMouse(self: *InputHandler, msg: u32, x: i32, y: i32) !void;
pub fn handleIME(self: *InputHandler, msg: u32, wparam: windows.WPARAM, lparam: windows.LPARAM) !void;
```

**Key Translation:**
Windows virtual key codes (VK_*) will be mapped to terminal key sequences. Special handling for:
- Function keys (F1-F24)
- Navigation keys (Home, End, PgUp, PgDn, arrows)
- Modifier combinations (Ctrl+C, Alt+Enter, etc.)
- Windows-specific keys (Win key combinations)

### 6. Direct3D 11 Renderer (Renderer.zig)

**File:** `src/apprt/win32/Renderer.zig`

**Responsibilities:**
- Initialize Direct3D 11 device and swap chain
- Manage glyph atlas texture
- Render terminal cells using instanced drawing
- Handle window resizing and DPI changes
- Implement transparency and blur effects

**Key Data Structures:**
```zig
const Renderer = @This();

device: *d3d11.ID3D11Device,
context: *d3d11.ID3D11DeviceContext,
swap_chain: *dxgi.IDXGISwapChain1,
render_target: *d3d11.ID3D11RenderTargetView,
vertex_shader: *d3d11.ID3D11VertexShader,
pixel_shader: *d3d11.ID3D11PixelShader,
glyph_atlas: *GlyphAtlas,
font_backend: *FontBackend,

pub fn init(hwnd: windows.HWND, width: u32, height: u32) !Renderer;
pub fn deinit(self: *Renderer) void;
pub fn resize(self: *Renderer, width: u32, height: u32) !void;
pub fn beginFrame(self: *Renderer) !void;
pub fn endFrame(self: *Renderer) !void;
pub fn renderCells(self: *Renderer, cells: []const terminal.Cell, grid_size: struct { cols: u32, rows: u32 }) !void;
```

**Rendering Pipeline:**
1. **Initialization:**
   - Create D3D11 device with appropriate feature level
   - Create swap chain with DXGI_FORMAT_B8G8R8A8_UNORM
   - Compile and load vertex/pixel shaders
   - Create constant buffers for projection matrix and cell data

2. **Glyph Atlas Management:**
   - Maintain texture atlas of rendered glyphs
   - Use DirectWrite to rasterize glyphs to bitmap
   - Upload glyph bitmaps to GPU texture
   - Track glyph positions in atlas for UV mapping

3. **Cell Rendering:**
   - Use instanced drawing to render all cells in one draw call
   - Pass cell data (character, colors, attributes) via structured buffer
   - Vertex shader positions cell quads on screen
   - Pixel shader samples glyph atlas and applies colors

4. **Performance Optimizations:**
   - Batch cell updates to minimize GPU uploads
   - Use dynamic vertex buffers for frequently changing data
   - Implement dirty region tracking to avoid full redraws

### 7. DirectWrite Font Backend (FontBackend.zig)

**File:** `src/apprt/win32/FontBackend.zig`

**Responsibilities:**
- Enumerate system fonts using DirectWrite
- Load and cache font faces
- Render glyphs to bitmaps
- Handle font fallback for missing glyphs
- Support ligatures and complex text shaping

**Key Data Structures:**
```zig
const FontBackend = @This();

dwrite_factory: *dwrite.IDWriteFactory,
gdi_interop: *dwrite.IDWriteGdiInterop,
font_collection: *dwrite.IDWriteFontCollection,
text_format: *dwrite.IDWriteTextFormat,
render_target: *d2d1.ID2D1RenderTarget,  // For glyph rasterization
font_cache: std.StringHashMap(*dwrite.IDWriteFontFace),

pub fn init(allocator: std.mem.Allocator) !FontBackend;
pub fn deinit(self: *FontBackend) void;
pub fn loadFont(self: *FontBackend, family: []const u8, size: f32) !*dwrite.IDWriteFontFace;
pub fn renderGlyph(self: *FontBackend, font_face: *dwrite.IDWriteFontFace, glyph_id: u32) !GlyphBitmap;
pub fn enumerateFonts(self: *FontBackend) ![]FontInfo;
```

**Font Discovery:**
DirectWrite provides comprehensive font enumeration. We'll query the system font collection and build a list of available fonts with their properties (family, weight, style, stretch).

**Glyph Rendering:**
Use Direct2D render target with DirectWrite to render glyphs to bitmaps:
1. Create in-memory render target
2. Use `IDWriteFontFace::GetGlyphRunOutline` to get glyph path
3. Render path to bitmap using Direct2D
4. Extract bitmap data for upload to glyph atlas

### 8. Windows Configuration (config.zig extensions)

**File:** `src/apprt/win32/config.zig`

**Responsibilities:**
- Locate configuration files in Windows-appropriate directories
- Handle Windows path conventions (backslashes, drive letters)
- Expand Windows environment variables
- Provide Windows-specific default values

**Configuration Paths:**
- User config: `%APPDATA%\ghostty\config`
- System config: `%PROGRAMDATA%\ghostty\config`
- Resources: `%PROGRAMFILES%\Ghostty\share\ghostty`

**Windows-Specific Defaults:**
- Default shell: PowerShell 7 if available, otherwise PowerShell 5.1, fallback to cmd.exe
- Default font: Cascadia Code, Consolas, or Courier New
- Default theme: Follow Windows system theme (dark/light mode)

## Data Models

### Window State
```zig
pub const WindowState = struct {
    hwnd: windows.HWND,
    position: struct { x: i32, y: i32 },
    size: struct { width: u32, height: u32 },
    dpi: u32,
    maximized: bool,
    minimized: bool,
    focused: bool,
};
```

### PTY Configuration
```zig
pub const PTYConfig = struct {
    shell: enum { powershell, cmd, wsl, custom },
    custom_command: ?[]const u8,
    wsl_distribution: ?[]const u8,
    environment: std.StringHashMap([]const u8),
    working_directory: ?[]const u8,
};
```

### Glyph Atlas Entry
```zig
pub const GlyphEntry = struct {
    glyph_id: u32,
    font_face: *dwrite.IDWriteFontFace,
    atlas_x: u16,
    atlas_y: u16,
    width: u16,
    height: u16,
    bearing_x: i16,
    bearing_y: i16,
    advance: u16,
};
```

### Cell Rendering Data
```zig
pub const CellData = struct {
    position: struct { col: u16, row: u16 },
    glyph_index: u32,  // Index into glyph atlas
    fg_color: [4]f32,
    bg_color: [4]f32,
    attributes: packed struct {
        bold: bool,
        italic: bool,
        underline: bool,
        strikethrough: bool,
        inverse: bool,
        _padding: u3,
    },
};
```

## Error Handling

### Windows Error Translation
All Windows API calls will be wrapped with error handling that translates HRESULT and GetLastError() codes to Zig errors:

```zig
pub const WindowsError = error{
    InitializationFailed,
    WindowCreationFailed,
    DeviceCreationFailed,
    SwapChainCreationFailed,
    PTYCreationFailed,
    ProcessSpawnFailed,
    FontLoadFailed,
    OutOfMemory,
    InvalidParameter,
    AccessDenied,
};

pub fn hresultToError(hr: windows.HRESULT) WindowsError!void {
    if (hr >= 0) return;
    return switch (@as(u32, @bitCast(hr))) {
        windows.E_OUTOFMEMORY => error.OutOfMemory,
        windows.E_INVALIDARG => error.InvalidParameter,
        windows.E_ACCESSDENIED => error.AccessDenied,
        else => error.InitializationFailed,
    };
}
```

### Error Logging
Windows-specific errors will be logged with:
- Windows error code (HRESULT or GetLastError value)
- Human-readable error message via FormatMessageW
- Stack trace when available
- Context about the operation that failed

### Graceful Degradation
- If DirectWrite fails, fall back to GDI font rendering
- If Direct3D 11 fails, attempt Direct3D 10 or software rendering
- If ConPTY is unavailable (pre-Windows 10 1809), show error message

## Testing Strategy

### Unit Tests

**PTY Tests:**
- Test ConPTY creation and destruction
- Test process spawning with various shells
- Test PTY resize operations
- Test I/O through pipes
- Test process termination detection

**Input Tests:**
- Test virtual key code translation
- Test modifier key combinations
- Test IME composition handling
- Test clipboard operations
- Test mouse event translation

**Font Tests:**
- Test font enumeration
- Test font loading and caching
- Test glyph rendering
- Test font fallback
- Test ligature support

**Renderer Tests:**
- Test device creation and initialization
- Test swap chain creation and resizing
- Test glyph atlas management
- Test cell rendering pipeline
- Test DPI scaling

### Integration Tests

**End-to-End Shell Tests:**
- Launch PowerShell and verify prompt appears
- Send commands and verify output
- Test Ctrl+C interrupt handling
- Test window resizing with active shell
- Test WSL integration

**Rendering Tests:**
- Render test patterns and verify output
- Test color rendering accuracy
- Test text rendering with various fonts
- Test transparency and blur effects
- Test performance under heavy output load

**Configuration Tests:**
- Test config file loading from Windows paths
- Test environment variable expansion
- Test Windows-specific config options
- Test config hot-reloading

### Manual Testing Checklist

- [ ] Install and launch on Windows 10 (various builds)
- [ ] Install and launch on Windows 11
- [ ] Test with PowerShell 5.1, 7.x, cmd.exe, WSL
- [ ] Test with various fonts (Cascadia Code, Consolas, custom fonts)
- [ ] Test window operations (resize, minimize, maximize, close)
- [ ] Test multi-window scenarios
- [ ] Test high-DPI displays (100%, 125%, 150%, 200% scaling)
- [ ] Test keyboard input (all keys, modifiers, IME)
- [ ] Test mouse operations (selection, scrolling, clicks)
- [ ] Test clipboard operations (copy, paste, various formats)
- [ ] Test with long-running processes (vim, htop, etc.)
- [ ] Test performance with heavy output (cat large file)
- [ ] Test with various terminal applications (git, npm, cargo, etc.)

## Performance Considerations

### Rendering Performance
- **Target:** Maintain 60fps during normal terminal usage
- **Optimization:** Use instanced rendering to draw all cells in single draw call
- **Optimization:** Implement dirty region tracking to minimize redraws
- **Optimization:** Use dynamic buffers for frequently updated data
- **Measurement:** Profile with PIX or RenderDoc

### Memory Usage
- **Target:** < 100MB baseline memory usage
- **Optimization:** Implement glyph atlas eviction for unused glyphs
- **Optimization:** Pool and reuse allocations for cell data
- **Optimization:** Use memory-mapped files for large resources
- **Measurement:** Track allocations with Windows Performance Analyzer

### Startup Time
- **Target:** < 500ms from launch to first frame
- **Optimization:** Lazy-load fonts and resources
- **Optimization:** Cache compiled shaders
- **Optimization:** Defer non-critical initialization
- **Measurement:** Use Windows Performance Recorder

### I/O Performance
- **Target:** Handle 10MB/s of terminal output without dropping frames
- **Optimization:** Use dedicated I/O thread for PTY reading
- **Optimization:** Batch terminal updates before rendering
- **Optimization:** Use overlapped I/O for pipe operations
- **Measurement:** Benchmark with `cat` of large files

## Security Considerations

### Process Isolation
- Run child processes with appropriate security tokens
- Respect Windows UAC and privilege levels
- Don't elevate privileges unnecessarily

### Input Validation
- Validate all user input before passing to PTY
- Sanitize file paths to prevent directory traversal
- Validate configuration values to prevent injection

### Resource Limits
- Limit glyph atlas size to prevent memory exhaustion
- Limit number of concurrent windows
- Implement timeouts for PTY operations

## Deployment and Distribution

### Build Artifacts
- `ghostty.exe` - Main executable
- `ghostty.dll` - Optional shared library (if building libghostty)
- Resource files (icons, themes, shell integration scripts)
- Documentation (man pages, README)

### Installer
Use WiX Toolset or MSIX packaging to create installer:
- Install to `%PROGRAMFILES%\Ghostty`
- Create Start Menu shortcuts
- Register file associations (optional)
- Add to Windows Terminal profiles (optional)
- Create uninstaller

### Distribution Channels
- GitHub Releases (primary)
- Microsoft Store (future consideration)
- Chocolatey package (community-maintained)
- Scoop package (community-maintained)
- winget package (future consideration)

## Future Enhancements

### Phase 2 Features (Post-MVP)
- Windows Terminal integration (as a terminal provider)
- Acrylic blur effects (Windows 10+)
- Mica material support (Windows 11+)
- Jump list integration
- Notification center integration
- Windows Hello integration for secure shell sessions

### Performance Improvements
- Investigate Direct3D 12 for better performance
- Implement multi-threaded rendering
- Use DirectStorage for faster resource loading (Windows 11+)

### Accessibility
- Implement UI Automation provider
- Support Windows Narrator
- High contrast theme support
- Keyboard navigation improvements

## Open Questions and Decisions

### Q1: Should we support Windows 7/8?
**Decision:** No. Require Windows 10 version 1809 or later for ConPTY support. This simplifies implementation and aligns with Microsoft's support lifecycle.

### Q2: Direct3D 11 vs Direct3D 12?
**Decision:** Start with Direct3D 11 for broader compatibility and simpler implementation. D3D12 can be added later as an optional high-performance backend.

### Q3: Should we use Windows Terminal's rendering engine?
**Decision:** No. Maintain our own renderer for consistency across platforms and to avoid external dependencies.

### Q4: How to handle Windows-specific terminal sequences?
**Decision:** Support Windows Terminal sequences where they don't conflict with xterm. Document Windows-specific behavior clearly.

### Q5: Should we bundle a specific shell?
**Decision:** No. Detect and use installed shells (PowerShell, cmd.exe, WSL). Allow users to configure their preferred shell.

## Dependencies

### Windows SDK
- Minimum version: Windows 10 SDK (10.0.17763.0) for ConPTY
- Required components: D3D11, DXGI, DirectWrite, Direct2D

### Zig Standard Library
- Windows bindings (std.os.windows)
- Threading primitives (std.Thread)
- Synchronization (std.atomic, std.Mutex)

### External Libraries
- None required (all functionality via Windows SDK)

## Migration Path

For users migrating from other terminals:
1. Provide config migration tool for common terminals (Windows Terminal, ConEmu, etc.)
2. Document Windows-specific configuration options
3. Provide sensible defaults that work out-of-the-box
4. Include example configurations for common use cases

## References

- [Windows Console and Terminal Ecosystem Roadmap](https://github.com/microsoft/terminal)
- [ConPTY Documentation](https://docs.microsoft.com/en-us/windows/console/creating-a-pseudoconsole-session)
- [Direct3D 11 Programming Guide](https://docs.microsoft.com/en-us/windows/win32/direct3d11/dx-graphics-overviews)
- [DirectWrite Documentation](https://docs.microsoft.com/en-us/windows/win32/directwrite/direct-write-portal)
- [Windows Terminal Source Code](https://github.com/microsoft/terminal) - Reference implementation
