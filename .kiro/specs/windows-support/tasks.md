# Implementation Plan: Windows Support

- [x] 1. Set up Windows build infrastructure
  - Add Windows target detection to build.zig
  - Configure Windows SDK dependencies and linking
  - Add win32 runtime variant to Runtime enum in src/apprt/runtime.zig
  - Create src/apprt/win32/ directory structure
  - Set up Windows-specific compiler flags and resource compilation
  - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5_

- [x] 2. Implement Windows bindings and utilities
  - [x] 2.1 Create Windows API bindings module
    - Create src/apprt/win32/c.zig with Windows API declarations
    - Add bindings for kernel32, user32, gdi32, dwmapi functions
    - Define Windows types (HWND, HINSTANCE, WPARAM, LPARAM, etc.)
    - Add error handling utilities for HRESULT and GetLastError
    - _Requirements: 2.1, 12.1, 12.2_

  - [x] 2.2 Implement error translation utilities
    - Create hresultToError function for HRESULT translation
    - Create getLastErrorMessage function using FormatMessageW
    - Add Windows error logging infrastructure
    - _Requirements: 12.1, 12.2, 12.3_

- [x] 3. Implement basic Windows application runtime
  - [x] 3.1 Create App.zig skeleton
    - Implement App struct with HINSTANCE and basic state
    - Implement init() to initialize Windows application instance
    - Implement deinit() for cleanup
    - Register window class with RegisterClassExW
    - _Requirements: 2.1, 2.2, 2.3_

  - [x] 3.2 Implement message loop
    - Implement run() with GetMessage/DispatchMessage loop
    - Implement processMessages() for non-blocking message processing
    - Add message routing to appropriate surfaces
    - Handle WM_QUIT for application termination
    - _Requirements: 2.3, 2.6_

  - [x] 3.3 Implement surface management
    - Implement createSurface() to create new terminal windows
    - Add surface tracking in ArrayList
    - Implement surface cleanup on window close
    - _Requirements: 2.4, 2.5, 2.6_

- [x] 4. Implement Windows Surface (window management)
  - [x] 4.1 Create Surface.zig skeleton
    - Implement Surface struct with HWND and state
    - Implement init() to create window with CreateWindowExW
    - Implement deinit() for window cleanup
    - Store Surface pointer in window user data (SetWindowLongPtrW)
    - _Requirements: 2.2, 2.4_

  - [x] 4.2 Implement window procedure
    - Create window procedure function (WindowProc)
    - Route messages to Surface.handleMessage()
    - Handle WM_CREATE, WM_DESTROY, WM_CLOSE
    - Handle WM_SIZE for window resizing
    - Handle WM_PAINT for rendering trigger
    - _Requirements: 2.3, 2.4, 2.5_

  - [x] 4.3 Implement DPI awareness
    - Enable per-monitor DPI awareness with SetProcessDpiAwarenessContext
    - Handle WM_DPICHANGED messages
    - Implement DPI scaling calculations
    - Update rendering on DPI changes
    - _Requirements: 2.5_

  - [x] 4.4 Implement resize handling
    - Implement resize() method
    - Calculate terminal grid size from window dimensions
    - Notify renderer of size changes
    - Notify PTY of size changes
    - _Requirements: 2.4, 4.4_

- [x] 5. Implement ConPTY integration
  - [x] 5.1 Create PTY.zig skeleton
    - Implement PTY struct with HPCON and pipe handles
    - Implement init() to create pipes with CreatePipe
    - Implement deinit() for cleanup
    - _Requirements: 4.1_

  - [x] 5.2 Implement ConPTY creation
    - Call CreatePseudoConsole with pipes and initial size
    - Handle ConPTY creation errors
    - Store pseudo-console handle
    - _Requirements: 4.1_

  - [x] 5.3 Implement process spawning
    - Implement spawn() method for launching processes
    - Set up STARTUPINFOEX with PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE
    - Call CreateProcessW to launch shell (PowerShell, cmd.exe)
    - Handle process creation errors
    - _Requirements: 4.2, 4.3, 4.6_

  - [x] 5.4 Implement PTY I/O
    - Create dedicated read thread for output pipe
    - Implement read() to read from output pipe
    - Implement write() to write to input pipe
    - Forward PTY output to libghostty-vt parser
    - _Requirements: 4.5, 4.6_

  - [x] 5.5 Implement PTY resize
    - Implement resize() method
    - Call ResizePseudoConsole with new dimensions
    - Handle resize errors
    - _Requirements: 4.4_

  - [x] 5.6 Implement process termination detection
    - Monitor process handle with WaitForSingleObject
    - Detect when child process exits
    - Notify application of process termination
    - Clean up process and PTY resources
    - _Requirements: 4.7_

- [x] 6. Implement WSL integration
  - [x] 6.1 Implement WSL detection
    - Query registry for installed WSL distributions
    - Enumerate available WSL distributions
    - Detect default WSL distribution
    - _Requirements: 5.1_

  - [x] 6.2 Implement WSL process spawning
    - Implement WSL-specific spawn logic using wsl.exe
    - Pass distribution name and command to wsl.exe
    - Handle WSL process I/O through ConPTY
    - _Requirements: 5.2, 5.3_

  - [x] 6.3 Add WSL configuration support
    - Add WSL shell option to PTYConfig
    - Support WSL as default shell configuration
    - Implement shell switching between Windows and WSL
    - _Requirements: 5.4, 5.5_

- [x] 7. Implement input handling
  - [x] 7.1 Create InputHandler.zig skeleton
    - Implement InputHandler struct with state tracking
    - Implement init() method
    - Add modifier key state tracking
    - _Requirements: 3.1_

  - [x] 7.2 Implement keyboard input
    - Implement handleKeyDown() for WM_KEYDOWN messages
    - Implement handleChar() for WM_CHAR messages
    - Translate virtual key codes to terminal sequences
    - Handle modifier key combinations (Ctrl, Alt, Shift)
    - Handle function keys (F1-F24)
    - Handle navigation keys (arrows, Home, End, PgUp, PgDn)
    - _Requirements: 3.1, 3.2_

  - [x] 7.3 Implement mouse input
    - Implement handleMouse() for mouse messages
    - Handle WM_MOUSEMOVE for mouse tracking
    - Handle WM_LBUTTONDOWN, WM_RBUTTONDOWN for clicks
    - Handle WM_MOUSEWHEEL for scrolling
    - Translate mouse coordinates to terminal grid positions
    - _Requirements: 3.3_

  - [x] 7.4 Implement IME support
    - Implement handleIME() for IME messages
    - Handle WM_IME_STARTCOMPOSITION, WM_IME_COMPOSITION, WM_IME_ENDCOMPOSITION
    - Track IME composition state
    - Forward composed text to PTY
    - _Requirements: 3.4_

  - [x] 7.5 Implement clipboard operations
    - Implement clipboard copy using OpenClipboard/SetClipboardData
    - Implement clipboard paste using GetClipboardData
    - Handle CF_UNICODETEXT format
    - Convert line endings (CRLF handling)
    - _Requirements: 3.5, 3.6_

- [x] 8. Implement Direct3D 11 renderer
  - [x] 8.1 Create Renderer.zig skeleton
    - Implement Renderer struct with D3D11 device and context
    - Add D3D11 and DXGI bindings to c.zig
    - _Requirements: 6.1_

  - [x] 8.2 Implement D3D11 device initialization
    - Implement init() to create D3D11 device with D3D11CreateDevice
    - Create device context
    - Query DXGI device and adapter
    - Handle device creation errors
    - _Requirements: 6.1_

  - [x] 8.3 Implement swap chain creation
    - Create DXGI swap chain with CreateSwapChainForHwnd
    - Configure swap chain with DXGI_FORMAT_B8G8R8A8_UNORM
    - Create render target view from back buffer
    - Handle swap chain creation errors
    - _Requirements: 6.1, 6.5_

  - [x] 8.4 Implement shader compilation and loading
    - Write HLSL vertex shader for cell positioning
    - Write HLSL pixel shader for glyph sampling and coloring
    - Compile shaders with D3DCompile
    - Create vertex shader and pixel shader objects
    - Create input layout for vertex data
    - _Requirements: 6.1_

  - [x] 8.5 Implement constant buffers
    - Create constant buffer for projection matrix
    - Create structured buffer for cell data
    - Implement buffer update methods
    - _Requirements: 6.1_

  - [x] 8.6 Implement frame rendering
    - Implement beginFrame() to clear render target
    - Implement endFrame() to present swap chain
    - Set up render pipeline state (shaders, buffers, etc.)
    - _Requirements: 6.2_

  - [x] 8.7 Implement resize handling
    - Implement resize() method
    - Release render target view
    - Resize swap chain buffers with ResizeBuffers
    - Recreate render target view
    - Update viewport
    - _Requirements: 6.5_

  - [x] 8.8 Implement cell rendering
    - Implement renderCells() method
    - Upload cell data to structured buffer
    - Use instanced drawing to render all cells
    - Sample glyph atlas texture in pixel shader
    - Apply foreground and background colors
    - _Requirements: 6.1, 6.3_

  - [x] 8.9 Implement transparency and blur effects
    - Enable alpha blending in D3D11
    - Implement background blur using DWM APIs
    - Support acrylic effects on Windows 10+
    - _Requirements: 6.4_

- [x] 9. Implement DirectWrite font backend
  - [x] 9.1 Create FontBackend.zig skeleton
    - Implement FontBackend struct with DirectWrite factory
    - Add DirectWrite and Direct2D bindings to c.zig
    - _Requirements: 7.1_

  - [x] 9.2 Implement DirectWrite initialization
    - Implement init() to create DirectWrite factory
    - Create GDI interop interface
    - Get system font collection
    - _Requirements: 7.1_

  - [x] 9.3 Implement font enumeration
    - Implement enumerateFonts() method
    - Query font collection for font families
    - Extract font properties (family, weight, style, stretch)
    - Return list of available fonts
    - _Requirements: 7.1_

  - [x] 9.4 Implement font loading
    - Implement loadFont() method
    - Find font family in collection
    - Create font face from font family
    - Cache loaded font faces
    - _Requirements: 7.2, 7.5_

  - [x] 9.5 Implement glyph rendering
    - Create Direct2D render target for glyph rasterization
    - Implement renderGlyph() method
    - Use IDWriteFontFace to get glyph outline
    - Render glyph to bitmap using Direct2D
    - Extract bitmap data for atlas upload
    - _Requirements: 7.2, 6.2_

  - [x] 9.6 Implement font fallback
    - Implement fallback font selection for missing glyphs
    - Use DirectWrite font fallback APIs
    - Cache fallback font faces
    - _Requirements: 7.4_

  - [x] 9.7 Implement ligature support
    - Use DirectWrite text layout for complex shaping
    - Handle ligature substitution
    - Update glyph atlas with ligature glyphs
    - _Requirements: 7.3, 6.6_

- [x] 10. Implement glyph atlas management
  - [x] 10.1 Create GlyphAtlas.zig
    - Implement GlyphAtlas struct with texture and entry map
    - Implement init() to create D3D11 texture
    - Implement deinit() for cleanup
    - _Requirements: 6.2_

  - [x] 10.2 Implement glyph caching
    - Implement addGlyph() to add glyph to atlas
    - Allocate space in atlas texture
    - Upload glyph bitmap to texture
    - Store glyph entry with UV coordinates
    - _Requirements: 6.2_

  - [x] 10.3 Implement atlas lookup
    - Implement getGlyph() to retrieve cached glyph
    - Return glyph entry with atlas coordinates
    - Handle cache misses by rendering new glyphs
    - _Requirements: 6.2_

  - [x] 10.4 Implement atlas eviction
    - Track glyph usage frequency
    - Implement LRU eviction for unused glyphs
    - Reclaim atlas space when full
    - _Requirements: 6.2_

- [x] 11. Implement Windows configuration support
  - [x] 11.1 Create config.zig for Windows paths
    - Implement Windows config path resolution
    - Use SHGetKnownFolderPath for %APPDATA% and %PROGRAMDATA%
    - Handle Windows path separators (backslashes)
    - _Requirements: 8.1, 8.2_

  - [x] 11.2 Implement environment variable expansion
    - Implement Windows environment variable expansion
    - Use ExpandEnvironmentStringsW
    - Support %VAR% syntax
    - _Requirements: 8.3_

  - [x] 11.3 Implement default configuration
    - Create default config directory on first launch
    - Provide Windows-specific default values
    - Set default shell (PowerShell > cmd.exe)
    - Set default font (Cascadia Code > Consolas > Courier New)
    - _Requirements: 8.4, 8.5_

  - [x] 11.4 Implement theme detection
    - Query Windows registry for system theme (dark/light mode)
    - Implement theme change detection
    - Apply appropriate default theme
    - _Requirements: 11.3_

- [x] 12. Implement Windows shell integration
  - [x] 12.1 Implement OSC sequence handling
    - Support Windows Terminal OSC sequences
    - Handle OSC 9;9 for current working directory
    - Handle Windows-style paths in OSC sequences
    - _Requirements: 9.1, 9.3_

  - [x] 12.2 Implement working directory detection
    - Query process working directory via Windows APIs
    - Update terminal state with current directory
    - _Requirements: 9.2_

  - [x] 12.3 Implement notification integration
    - Use Windows notification APIs for background alerts
    - Handle OSC 9 for notifications
    - _Requirements: 9.4_

  - [x] 12.4 Install shell integration scripts
    - Create PowerShell profile integration script
    - Create cmd.exe integration script
    - Install scripts to appropriate Windows locations
    - _Requirements: 9.5_

- [x] 13. Implement Windows-specific features
  - [x] 13.1 Implement Windows Terminal color scheme support
    - Parse Windows Terminal color schemes
    - Support importing WT themes
    - _Requirements: 11.1_

  - [x] 13.2 Implement accent color integration
    - Query Windows accent color from registry
    - Apply accent color to UI elements
    - _Requirements: 11.2_

  - [x] 13.3 Implement dark/light mode detection
    - Query Windows theme preference
    - Handle theme change notifications
    - Update terminal colors on theme change
    - _Requirements: 11.3_

  - [x] 13.4 Implement power management
    - Handle WM_POWERBROADCAST messages
    - Pause rendering on sleep/hibernate
    - Resume rendering on wake
    - _Requirements: 11.4_

  - [x] 13.5 Implement Windows 11 styling
    - Detect Windows 11
    - Use rounded window corners (DwmSetWindowAttribute)
    - Apply modern window styling
    - _Requirements: 11.5_

- [ ] 14. Stabilize and fix Windows CI build
  - [x] 14.1 Fix Windows build errors



    - Review build.log output from CI to identify compilation errors
    - Fix any missing dependencies or linker issues
    - Ensure all Windows-specific code compiles without errors
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5_

  - [x] 14.2 Fix Windows test failures


    - Run `zig build test` on Windows and identify failing tests
    - Fix platform-specific test issues
    - Ensure all core tests pass on Windows
    - _Requirements: 14.1, 14.2, 14.3, 14.4, 14.5_

  - [ ] 14.3 Remove continue-on-error from Windows CI
    - Once builds and tests are stable, remove `continue-on-error: true` flag
    - Make Windows builds a required check
    - _Requirements: 14.5_

- [ ] 15. Testing and validation
  - [ ] 15.1 Create Windows-specific unit tests
    - Write tests for PTY operations (ConPTY creation, process spawning, I/O)
    - Write tests for input handling (keyboard, mouse, IME)
    - Write tests for font loading and enumeration
    - Write tests for renderer initialization
    - _Requirements: 14.1, 14.2, 14.3, 14.4, 14.5_

  - [ ] 15.2 Create integration tests
    - Write end-to-end shell tests (PowerShell, cmd, WSL)
    - Write rendering validation tests
    - Write configuration loading tests
    - Test window lifecycle (create, resize, minimize, close)
    - _Requirements: 14.1, 14.2, 14.3, 14.4, 14.5_

  - [ ] 15.3 Manual testing on Windows 10 and 11
    - Test on Windows 10 (various builds)
    - Test on Windows 11
    - Test with various fonts and DPI settings
    - Test with PowerShell, cmd, and WSL
    - Document any platform-specific issues
    - _Requirements: 14.1, 14.2, 14.3, 14.4, 14.5_

- [ ] 16. Implement diagnostics and crash reporting
  - [x] 16.1 Implement Windows error logging


    - Create Windows-specific log file paths (%LOCALAPPDATA%\ghostty\logs)
    - Use Windows event logging APIs for system-level errors
    - Include Windows version and system information in logs
    - _Requirements: 12.2, 12.5_

  - [x] 16.2 Implement crash report generation


    - Use Windows debugging APIs (MiniDumpWriteDump)
    - Generate crash dumps on unhandled exceptions
    - Include system information in crash reports
    - Store crash dumps in appropriate location
    - _Requirements: 12.3_

  - [x] 16.3 Implement error dialogs



    - Create Windows-native error dialogs using MessageBoxW
    - Display critical errors to user with actionable information
    - Provide options to view logs or report issues
    - _Requirements: 12.4_

- [ ] 17. Performance optimization
  - [x] 17.1 Implement dirty region tracking


    - Track which terminal cells have changed since last frame
    - Only update changed regions in renderer
    - Minimize GPU uploads and draw calls
    - _Requirements: 13.2_

  - [x] 17.2 Implement threading optimizations


    - Use Windows thread pool APIs for background tasks
    - Optimize PTY I/O thread performance
    - Minimize thread synchronization overhead
    - Profile and optimize critical paths
    - _Requirements: 13.1_

  - [x] 17.3 Implement memory optimizations


    - Pool and reuse allocations for frequently allocated objects
    - Implement glyph atlas eviction for unused glyphs
    - Respond to Windows memory pressure notifications
    - Profile memory usage and identify leaks
    - _Requirements: 13.2, 13.4_

  - [x] 17.4 Implement idle optimizations



    - Reduce rendering frequency when terminal is idle
    - Release GPU resources when window is minimized
    - Minimize CPU usage when no output is being generated
    - Implement frame pacing to avoid unnecessary work
    - _Requirements: 13.3, 13.5_

- [ ] 18. Implement Windows installer
  - [x] 18.1 Create WiX installer project




    - Set up WiX Toolset configuration
    - Define installer structure and components
    - Configure installation directory (%PROGRAMFILES%\Ghostty)
    - Include all necessary files (executable, DLLs, resources)
    - _Requirements: 10.1, 10.2_

  - [x] 18.2 Implement installer features





    - Create Start Menu shortcuts
    - Add optional PATH registration
    - Register file associations (optional)
    - Create uninstaller with proper cleanup
    - Add to Windows Programs and Features
    - _Requirements: 10.3, 10.4, 10.6_

  - [ ] 18.3 Implement Windows Terminal integration
    - Register Ghostty in Windows Terminal profiles
    - Add Ghostty as terminal provider option
    - Provide default profile configuration
    - _Requirements: 10.5_

  - [ ] 18.4 Create installer build pipeline
    - Add installer build step to CI
    - Generate signed installer packages
    - Upload installer artifacts for releases
    - _Requirements: 10.1, 10.2_

- [ ] 19. Documentation and polish
  - [x] 19.1 Review and update Windows documentation



    - Review existing documentation in docs/windows/
    - Update installation instructions based on final installer
    - Add troubleshooting section for common issues
    - Document known limitations and workarounds
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

  - [ ] 19.2 Create example configurations
    - Provide PowerShell configuration example
    - Provide WSL configuration example
    - Provide Windows Terminal theme import example
    - Document recommended fonts and settings
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

  - [ ] 19.3 Create migration guide
    - Document migration from Windows Terminal
    - Document migration from ConEmu
    - Provide config conversion tools or scripts
    - Create comparison table of features
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

  - [ ] 19.4 Create Windows release checklist
    - Document pre-release testing requirements
    - Create checklist for Windows-specific validation
    - Document release process for Windows builds
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_
