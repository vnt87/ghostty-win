//! Windows API bindings for Ghostty Win32 runtime.
//! This module provides C bindings for Windows APIs used by the terminal emulator.

const std = @import("std");

// Re-export standard Windows types from Zig's std library
pub const windows = std.os.windows;
pub const BOOL = windows.BOOL;
pub const DWORD = windows.DWORD;
pub const HANDLE = windows.HANDLE;
pub const HINSTANCE = windows.HINSTANCE;
pub const HWND = windows.HWND;
pub const HRESULT = windows.HRESULT;
pub const UINT = windows.UINT;
pub const WPARAM = windows.WPARAM;
pub const LPARAM = windows.LPARAM;
pub const LRESULT = windows.LRESULT;
pub const LONG_PTR = windows.LONG_PTR;
pub const STARTUPINFOW = windows.STARTUPINFOW;
pub const WINAPI = windows.WINAPI;

// Additional Windows types not in std
pub const COORD = extern struct {
    X: i16,
    Y: i16,
};

pub const SMALL_RECT = extern struct {
    Left: i16,
    Top: i16,
    Right: i16,
    Bottom: i16,
};

// ConPTY types
pub const HPCON = *opaque {};

// Process creation types
pub const STARTUPINFOEXW = extern struct {
    StartupInfo: STARTUPINFOW,
    lpAttributeList: ?*anyopaque,
};

pub const PROC_THREAD_ATTRIBUTE_PSEUDOCONSOLE: usize = 0x00020016;

// Window message constants
pub const WM_CREATE = 0x0001;
pub const WM_DESTROY = 0x0002;
pub const WM_SIZE = 0x0005;
pub const WM_PAINT = 0x000F;
pub const WM_CLOSE = 0x0010;
pub const WM_QUIT = 0x0012;
pub const WM_KEYDOWN = 0x0100;
pub const WM_KEYUP = 0x0101;
pub const WM_CHAR = 0x0102;
pub const WM_MOUSEMOVE = 0x0200;
pub const WM_LBUTTONDOWN = 0x0201;
pub const WM_LBUTTONUP = 0x0202;
pub const WM_RBUTTONDOWN = 0x0204;
pub const WM_RBUTTONUP = 0x0205;
pub const WM_MOUSEWHEEL = 0x020A;
pub const WM_DPICHANGED = 0x02E0;

// Window class styles
pub const CS_HREDRAW = 0x0002;
pub const CS_VREDRAW = 0x0001;
pub const CS_OWNDC = 0x0020;

// Window styles
pub const WS_OVERLAPPEDWINDOW = WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX;
pub const WS_OVERLAPPED = 0x00000000;
pub const WS_CAPTION = 0x00C00000;
pub const WS_SYSMENU = 0x00080000;
pub const WS_THICKFRAME = 0x00040000;
pub const WS_MINIMIZEBOX = 0x00020000;
pub const WS_MAXIMIZEBOX = 0x00010000;

// Show window constants
pub const SW_SHOW = 5;
pub const SW_HIDE = 0;

// Virtual key codes
pub const VK_BACK = 0x08;
pub const VK_TAB = 0x09;
pub const VK_RETURN = 0x0D;
pub const VK_SHIFT = 0x10;
pub const VK_CONTROL = 0x11;
pub const VK_MENU = 0x12; // Alt key
pub const VK_ESCAPE = 0x1B;
pub const VK_SPACE = 0x20;
pub const VK_PRIOR = 0x21; // Page Up
pub const VK_NEXT = 0x22; // Page Down
pub const VK_END = 0x23;
pub const VK_HOME = 0x24;
pub const VK_LEFT = 0x25;
pub const VK_UP = 0x26;
pub const VK_RIGHT = 0x27;
pub const VK_DOWN = 0x28;
pub const VK_DELETE = 0x2E;
pub const VK_F1 = 0x70;
pub const VK_F2 = 0x71;
pub const VK_F3 = 0x72;
pub const VK_F4 = 0x73;
pub const VK_F5 = 0x74;
pub const VK_F6 = 0x75;
pub const VK_F7 = 0x76;
pub const VK_F8 = 0x77;
pub const VK_F9 = 0x78;
pub const VK_F10 = 0x79;
pub const VK_F11 = 0x7A;
pub const VK_F12 = 0x7B;
pub const VK_LWIN = 0x5B;
pub const VK_RWIN = 0x5C;

// Error codes
pub const E_OUTOFMEMORY: HRESULT = @bitCast(@as(u32, 0x8007000E));
pub const E_INVALIDARG: HRESULT = @bitCast(@as(u32, 0x80070057));
pub const E_ACCESSDENIED: HRESULT = @bitCast(@as(u32, 0x80070005));

// GetLastError codes
pub const ERROR_OUTOFMEMORY = 14;
pub const ERROR_INVALID_PARAMETER = 87;
pub const ERROR_ACCESS_DENIED = 5;

// ConPTY function declarations
pub extern "kernel32" fn CreatePseudoConsole(
    size: COORD,
    hInput: HANDLE,
    hOutput: HANDLE,
    dwFlags: DWORD,
    phPC: *HPCON,
) callconv(WINAPI) HRESULT;

pub extern "kernel32" fn ResizePseudoConsole(
    hPC: HPCON,
    size: COORD,
) callconv(WINAPI) HRESULT;

pub extern "kernel32" fn ClosePseudoConsole(
    hPC: HPCON,
) callconv(WINAPI) void;

// Process creation functions
pub extern "kernel32" fn InitializeProcThreadAttributeList(
    lpAttributeList: ?*anyopaque,
    dwAttributeCount: DWORD,
    dwFlags: DWORD,
    lpSize: *usize,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn UpdateProcThreadAttribute(
    lpAttributeList: *anyopaque,
    dwFlags: DWORD,
    Attribute: usize,
    lpValue: *const anyopaque,
    cbSize: usize,
    lpPreviousValue: ?*anyopaque,
    lpReturnSize: ?*usize,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn DeleteProcThreadAttributeList(
    lpAttributeList: *anyopaque,
) callconv(WINAPI) void;

// Window management functions
pub extern "user32" fn RegisterClassExW(
    lpWndClass: *const WNDCLASSEXW,
) callconv(WINAPI) ATOM;

pub extern "user32" fn CreateWindowExW(
    dwExStyle: DWORD,
    lpClassName: [*:0]const u16,
    lpWindowName: [*:0]const u16,
    dwStyle: DWORD,
    X: i32,
    Y: i32,
    nWidth: i32,
    nHeight: i32,
    hWndParent: ?HWND,
    hMenu: ?HMENU,
    hInstance: HINSTANCE,
    lpParam: ?*anyopaque,
) callconv(WINAPI) ?HWND;

pub extern "user32" fn ShowWindow(
    hWnd: HWND,
    nCmdShow: i32,
) callconv(WINAPI) BOOL;

pub extern "user32" fn UpdateWindow(
    hWnd: HWND,
) callconv(WINAPI) BOOL;

pub extern "user32" fn DestroyWindow(
    hWnd: HWND,
) callconv(WINAPI) BOOL;

pub extern "user32" fn DefWindowProcW(
    hWnd: HWND,
    Msg: UINT,
    wParam: WPARAM,
    lParam: LPARAM,
) callconv(WINAPI) LRESULT;

pub extern "user32" fn GetMessageW(
    lpMsg: *MSG,
    hWnd: ?HWND,
    wMsgFilterMin: UINT,
    wMsgFilterMax: UINT,
) callconv(WINAPI) BOOL;

pub extern "user32" fn PeekMessageW(
    lpMsg: *MSG,
    hWnd: ?HWND,
    wMsgFilterMin: UINT,
    wMsgFilterMax: UINT,
    wRemoveMsg: UINT,
) callconv(WINAPI) BOOL;

pub extern "user32" fn TranslateMessage(
    lpMsg: *const MSG,
) callconv(WINAPI) BOOL;

pub extern "user32" fn DispatchMessageW(
    lpMsg: *const MSG,
) callconv(WINAPI) LRESULT;

pub extern "user32" fn PostQuitMessage(
    nExitCode: i32,
) callconv(WINAPI) void;

pub extern "user32" fn SetWindowLongPtrW(
    hWnd: HWND,
    nIndex: i32,
    dwNewLong: LONG_PTR,
) callconv(WINAPI) LONG_PTR;

pub extern "user32" fn GetWindowLongPtrW(
    hWnd: HWND,
    nIndex: i32,
) callconv(WINAPI) LONG_PTR;

// Constants for SetWindowLongPtrW/GetWindowLongPtrW
pub const GWLP_USERDATA = -21;

// Message structure
pub const MSG = extern struct {
    hwnd: ?HWND,
    message: UINT,
    wParam: WPARAM,
    lParam: LPARAM,
    time: DWORD,
    pt: POINT,
    lPrivate: DWORD,
};

pub const POINT = extern struct {
    x: LONG,
    y: LONG,
};

// Window class structure
pub const WNDCLASSEXW = extern struct {
    cbSize: UINT,
    style: UINT,
    lpfnWndProc: WNDPROC,
    cbClsExtra: i32,
    cbWndExtra: i32,
    hInstance: HINSTANCE,
    hIcon: ?HICON,
    hCursor: ?HCURSOR,
    hbrBackground: ?HBRUSH,
    lpszMenuName: ?[*:0]const u16,
    lpszClassName: [*:0]const u16,
    hIconSm: ?HICON,
};

pub const WNDPROC = *const fn (
    hwnd: HWND,
    uMsg: UINT,
    wParam: WPARAM,
    lParam: LPARAM,
) callconv(WINAPI) LRESULT;

// Additional Windows types
pub const ATOM = u16;
pub const HMENU = *opaque {};
pub const HICON = *opaque {};
pub const HCURSOR = *opaque {};
pub const HBRUSH = *opaque {};

// Pipe constants
pub const PIPE_ACCESS_INBOUND = 0x00000001;
pub const PIPE_ACCESS_OUTBOUND = 0x00000002;
pub const PIPE_ACCESS_DUPLEX = 0x00000003;

// Generic constants
pub const GENERIC_READ = 0x80000000;
pub const GENERIC_WRITE = 0x40000000;

// File creation constants
pub const CREATE_ALWAYS = 2;
pub const OPEN_EXISTING = 3;

// File attributes
pub const FILE_ATTRIBUTE_NORMAL = 0x00000080;

// Process creation flags
pub const EXTENDED_STARTUPINFO_PRESENT = 0x00080000;

// Wait constants
pub const INFINITE = 0xFFFFFFFF;
pub const WAIT_OBJECT_0 = 0x00000000;
pub const WAIT_TIMEOUT = 0x00000102;
pub const WAIT_FAILED = 0xFFFFFFFF;

// DPI awareness
pub extern "user32" fn SetProcessDpiAwarenessContext(
    value: DPI_AWARENESS_CONTEXT,
) callconv(WINAPI) BOOL;

pub const DPI_AWARENESS_CONTEXT = *opaque {};
pub const DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2: DPI_AWARENESS_CONTEXT = @ptrFromInt(@as(usize, @bitCast(@as(isize, -4))));

// Error handling
pub extern "kernel32" fn FormatMessageW(
    dwFlags: DWORD,
    lpSource: ?*const anyopaque,
    dwMessageId: DWORD,
    dwLanguageId: DWORD,
    lpBuffer: [*]u16,
    nSize: DWORD,
    Arguments: ?*anyopaque,
) callconv(WINAPI) DWORD;

pub const FORMAT_MESSAGE_FROM_SYSTEM = 0x00001000;
pub const FORMAT_MESSAGE_IGNORE_INSERTS = 0x00000200;

// Additional message constants
pub const WM_NULL = 0x0000;
pub const PM_REMOVE = 0x0001;

// Thread functions
pub extern "kernel32" fn GetCurrentThreadId() callconv(WINAPI) DWORD;

pub extern "user32" fn PostThreadMessageW(
    idThread: DWORD,
    Msg: UINT,
    wParam: WPARAM,
    lParam: LPARAM,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn GetModuleHandleW(
    lpModuleName: ?[*:0]const u16,
) callconv(WINAPI) ?HINSTANCE;

// Window creation constants
pub const CW_USEDEFAULT: i32 = @bitCast(@as(u32, 0x80000000));

// Paint structure and functions
pub const PAINTSTRUCT = extern struct {
    hdc: HDC,
    fErase: BOOL,
    rcPaint: RECT,
    fRestore: BOOL,
    fIncUpdate: BOOL,
    rgbReserved: [32]u8,
};

pub const RECT = extern struct {
    left: LONG,
    top: LONG,
    right: LONG,
    bottom: LONG,
};

pub const HDC = *opaque {};

pub extern "user32" fn BeginPaint(
    hWnd: HWND,
    lpPaint: *PAINTSTRUCT,
) callconv(WINAPI) ?HDC;

pub extern "user32" fn EndPaint(
    hWnd: HWND,
    lpPaint: *const PAINTSTRUCT,
) callconv(WINAPI) BOOL;

pub extern "user32" fn FillRect(
    hDC: ?HDC,
    lprc: *const RECT,
    hbr: ?HBRUSH,
) callconv(WINAPI) i32;

pub extern "user32" fn PostMessageW(
    hWnd: ?HWND,
    Msg: UINT,
    wParam: WPARAM,
    lParam: LPARAM,
) callconv(WINAPI) BOOL;

// Pipe functions
pub extern "kernel32" fn CreatePipe(
    hReadPipe: *HANDLE,
    hWritePipe: *HANDLE,
    lpPipeAttributes: ?*SECURITY_ATTRIBUTES,
    nSize: DWORD,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn ReadFile(
    hFile: HANDLE,
    lpBuffer: *anyopaque,
    nNumberOfBytesToRead: DWORD,
    lpNumberOfBytesRead: ?*DWORD,
    lpOverlapped: ?*OVERLAPPED,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn WriteFile(
    hFile: HANDLE,
    lpBuffer: *const anyopaque,
    nNumberOfBytesToWrite: DWORD,
    lpNumberOfBytesWritten: ?*DWORD,
    lpOverlapped: ?*OVERLAPPED,
) callconv(WINAPI) BOOL;

// Process functions
pub extern "kernel32" fn TerminateProcess(
    hProcess: HANDLE,
    uExitCode: UINT,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn GetExitCodeProcess(
    hProcess: HANDLE,
    lpExitCode: *DWORD,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn WaitForSingleObject(
    hHandle: HANDLE,
    dwMilliseconds: DWORD,
) callconv(WINAPI) DWORD;

// Additional structures
pub const SECURITY_ATTRIBUTES = extern struct {
    nLength: DWORD,
    lpSecurityDescriptor: ?*anyopaque,
    bInheritHandle: BOOL,
};

pub const OVERLAPPED = extern struct {
    Internal: ULONG_PTR,
    InternalHigh: ULONG_PTR,
    Pointer: *anyopaque,
    hEvent: ?HANDLE,
};

pub const ULONG_PTR = usize;

// Additional error codes
pub const ERROR_BROKEN_PIPE = 109;
pub const ERROR_SUCCESS = 0;
pub const ERROR_ENVVAR_NOT_FOUND = 203;

// Registry functions and constants
pub const HKEY = *opaque {};
pub const HKEY_CURRENT_USER: HKEY = @ptrFromInt(@as(usize, @bitCast(@as(isize, -2147483647))));

pub const KEY_READ = 0x20019;
pub const REG_DWORD = 4;

pub extern "advapi32" fn RegOpenKeyExW(
    hKey: HKEY,
    lpSubKey: [*:0]const u16,
    ulOptions: DWORD,
    samDesired: DWORD,
    phkResult: *HKEY,
) callconv(WINAPI) LONG;

pub extern "advapi32" fn RegCloseKey(
    hKey: HKEY,
) callconv(WINAPI) LONG;

pub extern "advapi32" fn RegQueryValueExW(
    hKey: HKEY,
    lpValueName: ?[*:0]const u16,
    lpReserved: ?*DWORD,
    lpType: ?*DWORD,
    lpData: ?*u8,
    lpcbData: ?*DWORD,
) callconv(WINAPI) LONG;

// Shell functions
pub extern "shell32" fn SHGetKnownFolderPath(
    rfid: *const GUID,
    dwFlags: DWORD,
    hToken: ?HANDLE,
    ppszPath: *[*:0]u16,
) callconv(WINAPI) HRESULT;

pub extern "ole32" fn CoTaskMemFree(
    pv: ?*anyopaque,
) callconv(WINAPI) void;

// Environment functions
pub extern "kernel32" fn ExpandEnvironmentStringsW(
    lpSrc: [*:0]const u16,
    lpDst: ?[*]u16,
    nSize: DWORD,
) callconv(WINAPI) DWORD;

pub extern "kernel32" fn GetEnvironmentVariableW(
    lpName: [*:0]const u16,
    lpBuffer: ?[*]u16,
    nSize: DWORD,
) callconv(WINAPI) DWORD;

pub extern "kernel32" fn SetEnvironmentVariableW(
    lpName: [*:0]const u16,
    lpValue: ?[*:0]const u16,
) callconv(WINAPI) BOOL;

// GUID structure
pub const GUID = extern struct {
    Data1: DWORD,
    Data2: WORD,
    Data3: WORD,
    Data4: [8]u8,
};

// Known folder IDs (simplified)
pub const FOLDERID_RoamingAppData = GUID{
    .Data1 = 0x3EB685DB,
    .Data2 = 0x65F9,
    .Data3 = 0x4CF6,
    .Data4 = .{ 0xA0, 0x3A, 0xE3, 0xEF, 0x65, 0x72, 0x9F, 0x3D },
};

pub const FOLDERID_ProgramData = GUID{
    .Data1 = 0x62AB5D82,
    .Data2 = 0xFDC1,
    .Data3 = 0x4DC3,
    .Data4 = .{ 0xA9, 0xDD, 0x07, 0x0D, 0x1D, 0x49, 0x5D, 0x97 },
};

pub const FOLDERID_ProgramFiles = GUID{
    .Data1 = 0x905e63b6,
    .Data2 = 0xc1bf,
    .Data3 = 0x494e,
    .Data4 = .{ 0xb2, 0x9c, 0x65, 0xb7, 0x32, 0xd3, 0xd2, 0x1a },
};

pub const WORD = u16;
pub const LONG = i32;

// IME message constants
pub const WM_IME_STARTCOMPOSITION = 0x010D;
pub const WM_IME_COMPOSITION = 0x010F;
pub const WM_IME_ENDCOMPOSITION = 0x010E;

// Clipboard functions and constants
pub const CF_UNICODETEXT = 13;

pub extern "user32" fn OpenClipboard(
    hWndNewOwner: ?HWND,
) callconv(WINAPI) BOOL;

pub extern "user32" fn CloseClipboard() callconv(WINAPI) BOOL;

pub extern "user32" fn GetClipboardData(
    uFormat: UINT,
) callconv(WINAPI) ?HANDLE;

pub extern "user32" fn SetClipboardData(
    uFormat: UINT,
    hMem: ?HANDLE,
) callconv(WINAPI) ?HANDLE;

pub extern "user32" fn EmptyClipboard() callconv(WINAPI) BOOL;

pub extern "kernel32" fn GlobalLock(
    hMem: ?HANDLE,
) callconv(WINAPI) ?*anyopaque;

pub extern "kernel32" fn GlobalUnlock(
    hMem: ?HANDLE,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn GlobalAlloc(
    uFlags: UINT,
    dwBytes: usize,
) callconv(WINAPI) ?HANDLE;

pub extern "kernel32" fn GlobalFree(
    hMem: ?HANDLE,
) callconv(WINAPI) ?HANDLE;

// Global memory flags
pub const GMEM_MOVEABLE = 0x0002;

// Process access rights
pub const PROCESS_QUERY_INFORMATION = 0x0400;
pub const PROCESS_VM_READ = 0x0010;

// MessageBox constants
pub const MB_OK = 0x00000000;
pub const MB_ICONINFORMATION = 0x00000040;
pub const MB_ICONWARNING = 0x00000030;
pub const MB_ICONERROR = 0x00000010;
pub const MB_ICONQUESTION = 0x00000020;

// Process functions
pub extern "kernel32" fn OpenProcess(
    dwDesiredAccess: DWORD,
    bInheritHandle: BOOL,
    dwProcessId: DWORD,
) callconv(WINAPI) ?HANDLE;

// MessageBox function
pub extern "user32" fn MessageBoxW(
    hWnd: ?HWND,
    lpText: [*:0]const u16,
    lpCaption: [*:0]const u16,
    uType: UINT,
) callconv(WINAPI) i32;

// Directory and process functions
pub extern "kernel32" fn GetCurrentDirectoryW(
    nBufferLength: DWORD,
    lpBuffer: [*]u16,
) callconv(WINAPI) DWORD;

pub extern "kernel32" fn QueryFullProcessImageNameW(
    hProcess: HANDLE,
    dwFlags: DWORD,
    lpExeName: [*]u16,
    lpdwSize: *DWORD,
) callconv(WINAPI) BOOL;

// Path constants
pub const MAX_PATH = 260;

// Power management constants
pub const PBT_APMSUSPEND = 0x0004;
pub const PBT_APMRESUMEAUTOMATIC = 0x0012;
pub const PBT_APMRESUMESUSPEND = 0x0007;
pub const PBT_POWERSETTINGCHANGE = 0x8013;

pub const DEVICE_NOTIFY_WINDOW_HANDLE = 0x00000000;

// Power status structure
pub const SYSTEM_POWER_STATUS = extern struct {
    ACLineStatus: u8,
    BatteryFlag: u8,
    BatteryLifePercent: u8,
    SystemStatusFlag: u8,
    BatteryLifeTime: DWORD,
    BatteryFullLifeTime: DWORD,
};

// Power management functions
pub extern "kernel32" fn GetSystemPowerStatus(
    lpSystemPowerStatus: *SYSTEM_POWER_STATUS,
) callconv(WINAPI) BOOL;

pub extern "user32" fn RegisterPowerSettingNotification(
    hRecipient: HANDLE,
    PowerSettingGuid: *const GUID,
    Flags: DWORD,
) callconv(WINAPI) ?HANDLE;

// Windows version info
pub const OSVERSIONINFOW = extern struct {
    dwOSVersionInfoSize: DWORD,
    dwMajorVersion: DWORD,
    dwMinorVersion: DWORD,
    dwBuildNumber: DWORD,
    dwPlatformId: DWORD,
    szCSDVersion: [128]u16,
};

pub extern "kernel32" fn GetVersionExW(
    lpVersionInformation: *OSVERSIONINFOW,
) callconv(WINAPI) BOOL;

// DWM window attributes
pub const DWMWA_WINDOW_CORNER_PREFERENCE = 33;
pub const DWMWA_SYSTEMBACKDROP_TYPE = 38;
pub const DWMWA_CAPTION_COLOR = 35;
pub const DWMWA_BORDER_COLOR = 34;
pub const DWMWA_USE_IMMERSIVE_DARK_MODE = 20;

// DWM corner preferences
pub const DWM_WINDOW_CORNER_PREFERENCE = enum(u32) {
    DWMWCP_DEFAULT = 0,
    DWMWCP_DONOTROUND = 1,
    DWMWCP_ROUND = 2,
    DWMWCP_ROUNDSMALL = 3,
};

// DWM backdrop types
pub const DWM_SYSTEMBACKDROP_TYPE = enum(u32) {
    DWMSBT_AUTO = 0,
    DWMSBT_NONE = 1,
    DWMSBT_MAINWINDOW = 2,
    DWMSBT_TRANSIENTWINDOW = 3,
    DWMSBT_TABBEDWINDOW = 4,
};

// DWM functions
pub extern "dwmapi" fn DwmSetWindowAttribute(
    hwnd: HWND,
    dwAttribute: DWORD,
    pvAttribute: *const anyopaque,
    cbAttribute: DWORD,
) callconv(WINAPI) HRESULT;

// ============================================================================
// Direct3D 11 and DXGI Bindings
// ============================================================================

// DXGI Types and Constants
pub const DXGI_FORMAT = enum(u32) {
    UNKNOWN = 0,
    R32G32B32A32_TYPELESS = 1,
    R32G32B32A32_FLOAT = 2,
    R32G32B32A32_UINT = 3,
    R32G32B32A32_SINT = 4,
    R8G8B8A8_UNORM = 28,
    B8G8R8A8_UNORM = 87,
    _,
};

pub const DXGI_USAGE = u32;
pub const DXGI_USAGE_RENDER_TARGET_OUTPUT = 0x20;

pub const DXGI_SWAP_EFFECT = enum(u32) {
    DISCARD = 0,
    SEQUENTIAL = 1,
    FLIP_SEQUENTIAL = 3,
    FLIP_DISCARD = 4,
};

pub const DXGI_SWAP_CHAIN_DESC1 = extern struct {
    Width: u32,
    Height: u32,
    Format: DXGI_FORMAT,
    Stereo: BOOL,
    SampleDesc: DXGI_SAMPLE_DESC,
    BufferUsage: DXGI_USAGE,
    BufferCount: u32,
    Scaling: u32, // DXGI_SCALING
    SwapEffect: DXGI_SWAP_EFFECT,
    AlphaMode: u32, // DXGI_ALPHA_MODE
    Flags: u32,
};

pub const DXGI_SAMPLE_DESC = extern struct {
    Count: u32,
    Quality: u32,
};

// D3D11 Types and Constants
pub const D3D11_CREATE_DEVICE_FLAG = u32;
pub const D3D11_CREATE_DEVICE_DEBUG = 0x2;

pub const D3D_FEATURE_LEVEL = enum(u32) {
    _9_1 = 0x9100,
    _9_2 = 0x9200,
    _9_3 = 0x9300,
    _10_0 = 0xa000,
    _10_1 = 0xa100,
    _11_0 = 0xb000,
    _11_1 = 0xb100,
    _12_0 = 0xc000,
    _12_1 = 0xc100,
};

pub const D3D_DRIVER_TYPE = enum(u32) {
    UNKNOWN = 0,
    HARDWARE = 1,
    REFERENCE = 2,
    NULL = 3,
    SOFTWARE = 4,
    WARP = 5,
};

pub const D3D11_VIEWPORT = extern struct {
    TopLeftX: f32,
    TopLeftY: f32,
    Width: f32,
    Height: f32,
    MinDepth: f32,
    MaxDepth: f32,
};

// Interface declarations (opaque pointers)
pub const ID3D11Device = opaque {};
pub const ID3D11DeviceContext = opaque {};
pub const ID3D11RenderTargetView = opaque {};
pub const ID3D11VertexShader = opaque {};
pub const ID3D11PixelShader = opaque {};
pub const ID3D11InputLayout = opaque {};
pub const ID3D11Buffer = opaque {};
pub const ID3D11Texture2D = opaque {};
pub const ID3D11ShaderResourceView = opaque {};
pub const IDXGISwapChain1 = opaque {};
pub const IDXGIDevice = opaque {};
pub const IDXGIAdapter = opaque {};
pub const IDXGIFactory2 = opaque {};

// D3D11 Function declarations
pub extern "d3d11" fn D3D11CreateDevice(
    pAdapter: ?*IDXGIAdapter,
    DriverType: D3D_DRIVER_TYPE,
    Software: ?HMODULE,
    Flags: D3D11_CREATE_DEVICE_FLAG,
    pFeatureLevels: ?[*]const D3D_FEATURE_LEVEL,
    FeatureLevels: u32,
    SDKVersion: u32,
    ppDevice: ?*?*ID3D11Device,
    pFeatureLevel: ?*D3D_FEATURE_LEVEL,
    ppImmediateContext: ?*?*ID3D11DeviceContext,
) callconv(WINAPI) HRESULT;

// DXGI Function declarations
pub extern "dxgi" fn CreateDXGIFactory2(
    Flags: u32,
    riid: *const GUID,
    ppFactory: *?*anyopaque,
) callconv(WINAPI) HRESULT;

// D3D11 SDK Version
pub const D3D11_SDK_VERSION = 7;

// Additional types
pub const HMODULE = *opaque {};

// D3D Compiler types and functions
pub const ID3DBlob = opaque {};

pub extern "d3dcompiler_47" fn D3DCompile(
    pSrcData: *const anyopaque,
    SrcDataSize: usize,
    pSourceName: ?[*:0]const u8,
    pDefines: ?*anyopaque,
    pInclude: ?*anyopaque,
    pEntrypoint: [*:0]const u8,
    pTarget: [*:0]const u8,
    Flags1: u32,
    Flags2: u32,
    ppCode: *?*ID3DBlob,
    ppErrorMsgs: *?*ID3DBlob,
) callconv(WINAPI) HRESULT;

// D3D11 Input Layout types
pub const D3D11_INPUT_ELEMENT_DESC = extern struct {
    SemanticName: [*:0]const u8,
    SemanticIndex: u32,
    Format: DXGI_FORMAT,
    InputSlot: u32,
    AlignedByteOffset: u32,
    InputSlotClass: D3D11_INPUT_CLASSIFICATION,
    InstanceDataStepRate: u32,
};

pub const D3D11_INPUT_CLASSIFICATION = enum(u32) {
    PER_VERTEX_DATA = 0,
    PER_INSTANCE_DATA = 1,
};

// Additional DXGI formats
pub const DXGI_FORMAT_R32G32_FLOAT = @as(DXGI_FORMAT, @enumFromInt(16));

// D3D11 Buffer types
pub const D3D11_BUFFER_DESC = extern struct {
    ByteWidth: u32,
    Usage: D3D11_USAGE,
    BindFlags: u32,
    CPUAccessFlags: u32,
    MiscFlags: u32,
    StructureByteStride: u32,
};

pub const D3D11_USAGE = enum(u32) {
    DEFAULT = 0,
    IMMUTABLE = 1,
    DYNAMIC = 2,
    STAGING = 3,
};

pub const D3D11_BIND_CONSTANT_BUFFER = 0x4;
pub const D3D11_CPU_ACCESS_WRITE = 0x10000;

pub const D3D11_MAPPED_SUBRESOURCE = extern struct {
    pData: *anyopaque,
    RowPitch: u32,
    DepthPitch: u32,
};

pub const D3D11_MAP = enum(u32) {
    READ = 1,
    WRITE = 2,
    READ_WRITE = 3,
    WRITE_DISCARD = 4,
    WRITE_NO_OVERWRITE = 5,
};

pub const D3D11_PRIMITIVE_TOPOLOGY = enum(u32) {
    UNDEFINED = 0,
    POINTLIST = 1,
    LINELIST = 2,
    LINESTRIP = 3,
    TRIANGLELIST = 4,
    TRIANGLESTRIP = 5,
};

// Blend state types
pub const D3D11_BLEND_DESC = extern struct {
    AlphaToCoverageEnable: BOOL,
    IndependentBlendEnable: BOOL,
    RenderTarget: [8]D3D11_RENDER_TARGET_BLEND_DESC,
};

pub const D3D11_RENDER_TARGET_BLEND_DESC = extern struct {
    BlendEnable: BOOL,
    SrcBlend: D3D11_BLEND,
    DestBlend: D3D11_BLEND,
    BlendOp: D3D11_BLEND_OP,
    SrcBlendAlpha: D3D11_BLEND,
    DestBlendAlpha: D3D11_BLEND,
    BlendOpAlpha: D3D11_BLEND_OP,
    RenderTargetWriteMask: u8,
};

pub const D3D11_BLEND = enum(u32) {
    ZERO = 1,
    ONE = 2,
    SRC_COLOR = 3,
    INV_SRC_COLOR = 4,
    SRC_ALPHA = 5,
    INV_SRC_ALPHA = 6,
    DEST_ALPHA = 7,
    INV_DEST_ALPHA = 8,
    DEST_COLOR = 9,
    INV_DEST_COLOR = 10,
    SRC_ALPHA_SAT = 11,
    BLEND_FACTOR = 14,
    INV_BLEND_FACTOR = 15,
    SRC1_COLOR = 16,
    INV_SRC1_COLOR = 17,
    SRC1_ALPHA = 18,
    INV_SRC1_ALPHA = 19,
};

pub const D3D11_BLEND_OP = enum(u32) {
    ADD = 1,
    SUBTRACT = 2,
    REV_SUBTRACT = 3,
    MIN = 4,
    MAX = 5,
};

pub const ID3D11BlendState = opaque {};

// DWM (Desktop Window Manager) types for blur effects
pub const DWM_BLURBEHIND = extern struct {
    dwFlags: DWORD,
    fEnable: BOOL,
    hRgnBlur: ?HRGN,
    fTransitionOnMaximized: BOOL,
};

pub const HRGN = *opaque {};
pub const DWM_BB_ENABLE = 0x00000001;

pub extern "dwmapi" fn DwmEnableBlurBehindWindow(
    hWnd: HWND,
    pBlurBehind: *const DWM_BLURBEHIND,
) callconv(WINAPI) HRESULT;

// ============================================================================
// DirectWrite and Direct2D Bindings
// ============================================================================

// DirectWrite types and constants
pub const DWRITE_FACTORY_TYPE = enum(u32) {
    SHARED = 0,
    ISOLATED = 1,
};

pub const DWRITE_FONT_WEIGHT = enum(u32) {
    THIN = 100,
    EXTRA_LIGHT = 200,
    LIGHT = 300,
    SEMI_LIGHT = 350,
    NORMAL = 400,
    MEDIUM = 500,
    SEMI_BOLD = 600,
    BOLD = 700,
    EXTRA_BOLD = 800,
    BLACK = 900,
    EXTRA_BLACK = 950,
};

pub const DWRITE_FONT_STYLE = enum(u32) {
    NORMAL = 0,
    OBLIQUE = 1,
    ITALIC = 2,
};

pub const DWRITE_FONT_STRETCH = enum(u32) {
    UNDEFINED = 0,
    ULTRA_CONDENSED = 1,
    EXTRA_CONDENSED = 2,
    CONDENSED = 3,
    SEMI_CONDENSED = 4,
    NORMAL = 5,
    SEMI_EXPANDED = 6,
    EXPANDED = 7,
    EXTRA_EXPANDED = 8,
    ULTRA_EXPANDED = 9,
};

pub const DWRITE_MEASURING_MODE = enum(u32) {
    NATURAL = 0,
    GDI_CLASSIC = 1,
    GDI_NATURAL = 2,
};

pub const DWRITE_RENDERING_MODE = enum(u32) {
    DEFAULT = 0,
    ALIASED = 1,
    GDI_CLASSIC = 2,
    GDI_NATURAL = 3,
    NATURAL = 4,
    NATURAL_SYMMETRIC = 5,
    OUTLINE = 6,
    CLEARTYPE_GDI_CLASSIC = 7,
    CLEARTYPE_GDI_NATURAL = 8,
    CLEARTYPE_NATURAL = 9,
    CLEARTYPE_NATURAL_SYMMETRIC = 10,
};

pub const DWRITE_TEXTURE_TYPE = enum(u32) {
    ALIASED_1x1 = 0,
    CLEARTYPE_3x1 = 1,
};

pub const DWRITE_GLYPH_RUN = extern struct {
    fontFace: *IDWriteFontFace,
    fontEmSize: f32,
    glyphCount: u32,
    glyphIndices: [*]const u16,
    glyphAdvances: ?[*]const f32,
    glyphOffsets: ?[*]const DWRITE_GLYPH_OFFSET,
    isSideways: BOOL,
    bidiLevel: u32,
};

pub const DWRITE_GLYPH_OFFSET = extern struct {
    advanceOffset: f32,
    ascenderOffset: f32,
};

pub const DWRITE_GLYPH_METRICS = extern struct {
    leftSideBearing: i32,
    advanceWidth: u32,
    rightSideBearing: i32,
    topSideBearing: i32,
    advanceHeight: u32,
    bottomSideBearing: i32,
    verticalOriginY: i32,
};

pub const DWRITE_FONT_METRICS = extern struct {
    designUnitsPerEm: u16,
    ascent: u16,
    descent: u16,
    lineGap: i16,
    capHeight: u16,
    xHeight: u16,
    underlinePosition: i16,
    underlineThickness: u16,
    strikethroughPosition: i16,
    strikethroughThickness: u16,
};

// DirectWrite interface declarations (opaque pointers)
pub const IDWriteFactory = opaque {};
pub const IDWriteFontCollection = opaque {};
pub const IDWriteFontFamily = opaque {};
pub const IDWriteFont = opaque {};
pub const IDWriteFontFace = opaque {};
pub const IDWriteTextFormat = opaque {};
pub const IDWriteTextLayout = opaque {};
pub const IDWriteGdiInterop = opaque {};
pub const IDWriteRenderingParams = opaque {};
pub const IDWriteBitmapRenderTarget = opaque {};
pub const IDWriteFontFallback = opaque {};

// Direct2D types and constants
pub const D2D1_FACTORY_TYPE = enum(u32) {
    SINGLE_THREADED = 0,
    MULTI_THREADED = 1,
};

pub const D2D1_RENDER_TARGET_TYPE = enum(u32) {
    DEFAULT = 0,
    SOFTWARE = 1,
    HARDWARE = 2,
};

pub const D2D1_RENDER_TARGET_USAGE = u32;
pub const D2D1_RENDER_TARGET_USAGE_NONE = 0x00000000;
pub const D2D1_RENDER_TARGET_USAGE_FORCE_BITMAP_REMOTING = 0x00000001;
pub const D2D1_RENDER_TARGET_USAGE_GDI_COMPATIBLE = 0x00000002;

pub const D2D1_FEATURE_LEVEL = enum(u32) {
    DEFAULT = 0,
    _9 = 0x9100,
    _10 = 0xa000,
};

pub const D2D1_ALPHA_MODE = enum(u32) {
    UNKNOWN = 0,
    PREMULTIPLIED = 1,
    STRAIGHT = 2,
    IGNORE = 3,
};

pub const D2D1_PIXEL_FORMAT = extern struct {
    format: DXGI_FORMAT,
    alphaMode: D2D1_ALPHA_MODE,
};

pub const D2D1_RENDER_TARGET_PROPERTIES = extern struct {
    type: D2D1_RENDER_TARGET_TYPE,
    pixelFormat: D2D1_PIXEL_FORMAT,
    dpiX: f32,
    dpiY: f32,
    usage: D2D1_RENDER_TARGET_USAGE,
    minLevel: D2D1_FEATURE_LEVEL,
};

pub const D2D1_SIZE_U = extern struct {
    width: u32,
    height: u32,
};

pub const D2D1_SIZE_F = extern struct {
    width: f32,
    height: f32,
};

pub const D2D1_POINT_2F = extern struct {
    x: f32,
    y: f32,
};

pub const D2D1_RECT_F = extern struct {
    left: f32,
    top: f32,
    right: f32,
    bottom: f32,
};

pub const D2D1_COLOR_F = extern struct {
    r: f32,
    g: f32,
    b: f32,
    a: f32,
};

pub const D2D1_BITMAP_PROPERTIES = extern struct {
    pixelFormat: D2D1_PIXEL_FORMAT,
    dpiX: f32,
    dpiY: f32,
};

// Direct2D interface declarations (opaque pointers)
pub const ID2D1Factory = opaque {};
pub const ID2D1RenderTarget = opaque {};
pub const ID2D1BitmapRenderTarget = opaque {};
pub const ID2D1Bitmap = opaque {};
pub const ID2D1SolidColorBrush = opaque {};
pub const ID2D1Brush = opaque {};

// DirectWrite function declarations
pub extern "dwrite" fn DWriteCreateFactory(
    factoryType: DWRITE_FACTORY_TYPE,
    iid: *const GUID,
    factory: *?*anyopaque,
) callconv(WINAPI) HRESULT;

// Direct2D function declarations
pub extern "d2d1" fn D2D1CreateFactory(
    factoryType: D2D1_FACTORY_TYPE,
    riid: *const GUID,
    pFactoryOptions: ?*const anyopaque,
    ppIFactory: *?*anyopaque,
) callconv(WINAPI) HRESULT;

// DirectWrite and Direct2D GUIDs
pub const IID_IDWriteFactory = GUID{
    .Data1 = 0xb859ee5a,
    .Data2 = 0xd838,
    .Data3 = 0x4b5b,
    .Data4 = .{ 0xa2, 0xe8, 0x1a, 0xdc, 0x7d, 0x93, 0xdb, 0x48 },
};

pub const IID_ID2D1Factory = GUID{
    .Data1 = 0x06152247,
    .Data2 = 0x6f50,
    .Data3 = 0x465a,
    .Data4 = .{ 0x92, 0x45, 0x11, 0x8b, 0xfd, 0x3b, 0x60, 0x07 },
};

// Additional DirectWrite constants
pub const DWRITE_E_FILEFORMAT = @as(HRESULT, @bitCast(@as(u32, 0x88985000)));
pub const DWRITE_E_UNEXPECTED = @as(HRESULT, @bitCast(@as(u32, 0x88985001)));
pub const DWRITE_E_NOFONT = @as(HRESULT, @bitCast(@as(u32, 0x88985002)));
pub const DWRITE_E_FILENOTFOUND = @as(HRESULT, @bitCast(@as(u32, 0x88985003)));
pub const DWRITE_E_FILEACCESS = @as(HRESULT, @bitCast(@as(u32, 0x88985004)));
pub const DWRITE_E_FONTCOLLECTIONOBSOLETE = @as(HRESULT, @bitCast(@as(u32, 0x88985005)));
pub const DWRITE_E_ALREADYREGISTERED = @as(HRESULT, @bitCast(@as(u32, 0x88985006)));
pub const DWRITE_E_CACHEFORMAT = @as(HRESULT, @bitCast(@as(u32, 0x88985007)));
pub const DWRITE_E_CACHEVERSION = @as(HRESULT, @bitCast(@as(u32, 0x88985008)));
pub const DWRITE_E_UNSUPPORTEDOPERATION = @as(HRESULT, @bitCast(@as(u32, 0x88985009)));
pub const DWRITE_E_TEXTRENDERERINCOMPATIBLE = @as(HRESULT, @bitCast(@as(u32, 0x8898500A)));
pub const DWRITE_E_FLOWDIRECTIONCONFLICTS = @as(HRESULT, @bitCast(@as(u32, 0x8898500B)));
pub const DWRITE_E_NOCOLOR = @as(HRESULT, @bitCast(@as(u32, 0x8898500C)));

// Text alignment constants
pub const DWRITE_TEXT_ALIGNMENT = enum(u32) {
    LEADING = 0,
    TRAILING = 1,
    CENTER = 2,
    JUSTIFIED = 3,
};

pub const DWRITE_PARAGRAPH_ALIGNMENT = enum(u32) {
    NEAR = 0,
    FAR = 1,
    CENTER = 2,
};

// Font file types
pub const DWRITE_FONT_FILE_TYPE = enum(u32) {
    UNKNOWN = 0,
    CFF = 1,
    TRUETYPE = 2,
    OPENTYPE_COLLECTION = 3,
    TYPE1_PFM = 4,
    TYPE1_PFB = 5,
    VECTOR = 6,
    BITMAP = 7,
    TRUETYPE_COLLECTION = 8,
};

// Font face types
pub const DWRITE_FONT_FACE_TYPE = enum(u32) {
    CFF = 0,
    TRUETYPE = 1,
    OPENTYPE_COLLECTION = 2,
    TYPE1 = 3,
    VECTOR = 4,
    BITMAP = 5,
    UNKNOWN = 6,
    RAW_CFF = 7,
    TRUETYPE_COLLECTION = 8,
};

// Font simulation flags
pub const DWRITE_FONT_SIMULATIONS = u32;
pub const DWRITE_FONT_SIMULATIONS_NONE = 0x0000;
pub const DWRITE_FONT_SIMULATIONS_BOLD = 0x0001;
pub const DWRITE_FONT_SIMULATIONS_OBLIQUE = 0x0002;

// DirectWrite interface method tables (simplified COM vtables)
// Note: In a full implementation, these would be complete vtables with all methods
// For now, we define the essential methods needed for font operations

// IDWriteFactory methods
pub const IDWriteFactory_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*IDWriteFactory, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*IDWriteFactory) callconv(WINAPI) u32,
    Release: *const fn (*IDWriteFactory) callconv(WINAPI) u32,

    // IDWriteFactory methods (simplified - only essential ones)
    GetSystemFontCollection: *const fn (*IDWriteFactory, *?*IDWriteFontCollection, BOOL) callconv(WINAPI) HRESULT,
    CreateCustomFontCollection: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    RegisterFontCollectionLoader: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    UnregisterFontCollectionLoader: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateFontFileReference: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateCustomFontFileReference: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateFontFace: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateRenderingParams: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateMonitorRenderingParams: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateCustomRenderingParams: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    RegisterFontFileLoader: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    UnregisterFontFileLoader: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateTextFormat: *const fn (*IDWriteFactory, [*:0]const u16, ?*IDWriteFontCollection, DWRITE_FONT_WEIGHT, DWRITE_FONT_STYLE, DWRITE_FONT_STRETCH, f32, [*:0]const u16, *?*IDWriteTextFormat) callconv(WINAPI) HRESULT,
    CreateTypography: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetGdiInterop: *const fn (*IDWriteFactory, *?*IDWriteGdiInterop) callconv(WINAPI) HRESULT,
};

// IDWriteFontCollection methods
pub const IDWriteFontCollection_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*IDWriteFontCollection, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*IDWriteFontCollection) callconv(WINAPI) u32,
    Release: *const fn (*IDWriteFontCollection) callconv(WINAPI) u32,

    // IDWriteFontCollection methods
    GetFontFamilyCount: *const fn (*IDWriteFontCollection) callconv(WINAPI) u32,
    GetFontFamily: *const fn (*IDWriteFontCollection, u32, *?*IDWriteFontFamily) callconv(WINAPI) HRESULT,
    FindFamilyName: *const fn (*IDWriteFontCollection, [*:0]const u16, *u32, *BOOL) callconv(WINAPI) HRESULT,
    GetFontFromFontFace: *const fn (*IDWriteFontCollection, *IDWriteFontFace, *?*IDWriteFont) callconv(WINAPI) HRESULT,
};

// IDWriteFontFamily methods
pub const IDWriteFontFamily_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*IDWriteFontFamily, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*IDWriteFontFamily) callconv(WINAPI) u32,
    Release: *const fn (*IDWriteFontFamily) callconv(WINAPI) u32,

    // IDWriteFontList methods (IDWriteFontFamily inherits from IDWriteFontList)
    GetFontCollection: *const fn (*IDWriteFontFamily, *?*IDWriteFontCollection) callconv(WINAPI) HRESULT,
    GetFontCount: *const fn (*IDWriteFontFamily) callconv(WINAPI) u32,
    GetFont: *const fn (*IDWriteFontFamily, u32, *?*IDWriteFont) callconv(WINAPI) HRESULT,

    // IDWriteFontFamily methods
    GetFamilyNames: *const fn (*IDWriteFontFamily, *?*IDWriteLocalizedStrings) callconv(WINAPI) HRESULT,
    GetFirstMatchingFont: *const fn (*IDWriteFontFamily, DWRITE_FONT_WEIGHT, DWRITE_FONT_STRETCH, DWRITE_FONT_STYLE, *?*IDWriteFont) callconv(WINAPI) HRESULT,
    GetMatchingFonts: *const fn () callconv(WINAPI) HRESULT, // Placeholder
};

// IDWriteFont methods
pub const IDWriteFont_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*IDWriteFont, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*IDWriteFont) callconv(WINAPI) u32,
    Release: *const fn (*IDWriteFont) callconv(WINAPI) u32,

    // IDWriteFont methods
    GetFontFamily: *const fn (*IDWriteFont, *?*IDWriteFontFamily) callconv(WINAPI) HRESULT,
    GetWeight: *const fn (*IDWriteFont) callconv(WINAPI) DWRITE_FONT_WEIGHT,
    GetStretch: *const fn (*IDWriteFont) callconv(WINAPI) DWRITE_FONT_STRETCH,
    GetStyle: *const fn (*IDWriteFont) callconv(WINAPI) DWRITE_FONT_STYLE,
    IsSymbolFont: *const fn (*IDWriteFont) callconv(WINAPI) BOOL,
    GetFaceNames: *const fn (*IDWriteFont, *?*IDWriteLocalizedStrings) callconv(WINAPI) HRESULT,
    GetInformationalStrings: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetSimulations: *const fn (*IDWriteFont) callconv(WINAPI) DWRITE_FONT_SIMULATIONS,
    GetMetrics: *const fn (*IDWriteFont, *DWRITE_FONT_METRICS) callconv(WINAPI) void,
    HasCharacter: *const fn (*IDWriteFont, u32, *BOOL) callconv(WINAPI) HRESULT,
    CreateFontFace: *const fn (*IDWriteFont, *?*IDWriteFontFace) callconv(WINAPI) HRESULT,
};

// Additional DirectWrite interfaces
pub const IDWriteLocalizedStrings = opaque {};

// IDWriteLocalizedStrings methods
pub const IDWriteLocalizedStrings_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*IDWriteLocalizedStrings, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*IDWriteLocalizedStrings) callconv(WINAPI) u32,
    Release: *const fn (*IDWriteLocalizedStrings) callconv(WINAPI) u32,

    // IDWriteLocalizedStrings methods
    GetCount: *const fn (*IDWriteLocalizedStrings) callconv(WINAPI) u32,
    FindLocaleName: *const fn (*IDWriteLocalizedStrings, [*:0]const u16, *u32, *BOOL) callconv(WINAPI) HRESULT,
    GetLocaleNameLength: *const fn (*IDWriteLocalizedStrings, u32, *u32) callconv(WINAPI) HRESULT,
    GetLocaleName: *const fn (*IDWriteLocalizedStrings, u32, [*]u16, u32) callconv(WINAPI) HRESULT,
    GetStringLength: *const fn (*IDWriteLocalizedStrings, u32, *u32) callconv(WINAPI) HRESULT,
    GetString: *const fn (*IDWriteLocalizedStrings, u32, [*]u16, u32) callconv(WINAPI) HRESULT,
};

// Helper macros for COM interface calls (simplified)
// In a real implementation, these would be more sophisticated
pub inline fn IDWriteFactory_GetSystemFontCollection(self: *IDWriteFactory, collection: *?*IDWriteFontCollection, check_for_updates: BOOL) HRESULT {
    const vtable: *const IDWriteFactory_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetSystemFontCollection(self, collection, check_for_updates);
}

pub inline fn IDWriteFactory_GetGdiInterop(self: *IDWriteFactory, gdi_interop: *?*IDWriteGdiInterop) HRESULT {
    const vtable: *const IDWriteFactory_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetGdiInterop(self, gdi_interop);
}

pub inline fn IDWriteFactory_CreateTextFormat(self: *IDWriteFactory, font_family_name: [*:0]const u16, font_collection: ?*IDWriteFontCollection, font_weight: DWRITE_FONT_WEIGHT, font_style: DWRITE_FONT_STYLE, font_stretch: DWRITE_FONT_STRETCH, font_size: f32, locale_name: [*:0]const u16, text_format: *?*IDWriteTextFormat) HRESULT {
    const vtable: *const IDWriteFactory_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.CreateTextFormat(self, font_family_name, font_collection, font_weight, font_style, font_stretch, font_size, locale_name, text_format);
}

pub inline fn IDWriteFontCollection_GetFontFamilyCount(self: *IDWriteFontCollection) u32 {
    const vtable: *const IDWriteFontCollection_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetFontFamilyCount(self);
}

pub inline fn IDWriteFontCollection_GetFontFamily(self: *IDWriteFontCollection, index: u32, font_family: *?*IDWriteFontFamily) HRESULT {
    const vtable: *const IDWriteFontCollection_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetFontFamily(self, index, font_family);
}

pub inline fn IDWriteFontCollection_FindFamilyName(self: *IDWriteFontCollection, family_name: [*:0]const u16, index: *u32, exists: *BOOL) HRESULT {
    const vtable: *const IDWriteFontCollection_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.FindFamilyName(self, family_name, index, exists);
}

pub inline fn IDWriteFontFamily_GetFamilyNames(self: *IDWriteFontFamily, names: *?*IDWriteLocalizedStrings) HRESULT {
    const vtable: *const IDWriteFontFamily_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetFamilyNames(self, names);
}

pub inline fn IDWriteFontFamily_GetFontCount(self: *IDWriteFontFamily) u32 {
    const vtable: *const IDWriteFontFamily_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetFontCount(self);
}

pub inline fn IDWriteFontFamily_GetFont(self: *IDWriteFontFamily, index: u32, font: *?*IDWriteFont) HRESULT {
    const vtable: *const IDWriteFontFamily_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetFont(self, index, font);
}

pub inline fn IDWriteFontFamily_GetFirstMatchingFont(self: *IDWriteFontFamily, weight: DWRITE_FONT_WEIGHT, stretch: DWRITE_FONT_STRETCH, style: DWRITE_FONT_STYLE, font: *?*IDWriteFont) HRESULT {
    const vtable: *const IDWriteFontFamily_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetFirstMatchingFont(self, weight, stretch, style, font);
}

pub inline fn IDWriteFont_CreateFontFace(self: *IDWriteFont, font_face: *?*IDWriteFontFace) HRESULT {
    const vtable: *const IDWriteFont_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.CreateFontFace(self, font_face);
}

pub inline fn IDWriteFont_GetWeight(self: *IDWriteFont) DWRITE_FONT_WEIGHT {
    const vtable: *const IDWriteFont_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetWeight(self);
}

pub inline fn IDWriteFont_GetStyle(self: *IDWriteFont) DWRITE_FONT_STYLE {
    const vtable: *const IDWriteFont_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetStyle(self);
}

pub inline fn IDWriteFont_GetStretch(self: *IDWriteFont) DWRITE_FONT_STRETCH {
    const vtable: *const IDWriteFont_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetStretch(self);
}

pub inline fn IDWriteFont_HasCharacter(self: *IDWriteFont, unicode_value: u32, exists: *BOOL) HRESULT {
    const vtable: *const IDWriteFont_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.HasCharacter(self, unicode_value, exists);
}

pub inline fn IDWriteLocalizedStrings_GetCount(self: *IDWriteLocalizedStrings) u32 {
    const vtable: *const IDWriteLocalizedStrings_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetCount(self);
}

pub inline fn IDWriteLocalizedStrings_GetStringLength(self: *IDWriteLocalizedStrings, index: u32, length: *u32) HRESULT {
    const vtable: *const IDWriteLocalizedStrings_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetStringLength(self, index, length);
}

pub inline fn IDWriteLocalizedStrings_GetString(self: *IDWriteLocalizedStrings, index: u32, string_buffer: [*]u16, size: u32) HRESULT {
    const vtable: *const IDWriteLocalizedStrings_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetString(self, index, string_buffer, size);
}

// COM interface release helpers
pub inline fn IUnknown_Release(self: *anyopaque) u32 {
    const vtable: *const extern struct {
        QueryInterface: *const fn (*anyopaque, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
        AddRef: *const fn (*anyopaque) callconv(WINAPI) u32,
        Release: *const fn (*anyopaque) callconv(WINAPI) u32,
    } = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.Release(self);
}

// IDWriteFontFace methods
pub const IDWriteFontFace_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*IDWriteFontFace, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*IDWriteFontFace) callconv(WINAPI) u32,
    Release: *const fn (*IDWriteFontFace) callconv(WINAPI) u32,

    // IDWriteFontFace methods
    GetType: *const fn (*IDWriteFontFace) callconv(WINAPI) DWRITE_FONT_FACE_TYPE,
    GetFiles: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetIndex: *const fn (*IDWriteFontFace) callconv(WINAPI) u32,
    GetSimulations: *const fn (*IDWriteFontFace) callconv(WINAPI) DWRITE_FONT_SIMULATIONS,
    IsSymbolFont: *const fn (*IDWriteFontFace) callconv(WINAPI) BOOL,
    GetMetrics: *const fn (*IDWriteFontFace, *DWRITE_FONT_METRICS) callconv(WINAPI) void,
    GetGlyphCount: *const fn (*IDWriteFontFace) callconv(WINAPI) u16,
    GetDesignGlyphMetrics: *const fn (*IDWriteFontFace, [*]const u16, u32, *DWRITE_GLYPH_METRICS, BOOL) callconv(WINAPI) HRESULT,
    GetGlyphIndices: *const fn (*IDWriteFontFace, [*]const u32, u32, [*]u16) callconv(WINAPI) HRESULT,
    TryGetFontTable: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    ReleaseFontTable: *const fn () callconv(WINAPI) void, // Placeholder
    GetGlyphRunOutline: *const fn (*IDWriteFontFace, f32, [*]const u16, ?[*]const f32, ?[*]const DWRITE_GLYPH_OFFSET, u32, BOOL, BOOL, *ID2D1SimplifiedGeometrySink) callconv(WINAPI) HRESULT,
    GetRecommendedRenderingMode: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetGdiCompatibleMetrics: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetGdiCompatibleGlyphMetrics: *const fn () callconv(WINAPI) HRESULT, // Placeholder
};

// ID2D1Factory methods
pub const ID2D1Factory_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*ID2D1Factory, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*ID2D1Factory) callconv(WINAPI) u32,
    Release: *const fn (*ID2D1Factory) callconv(WINAPI) u32,

    // ID2D1Factory methods (simplified)
    ReloadSystemMetrics: *const fn (*ID2D1Factory) callconv(WINAPI) HRESULT,
    GetDesktopDpi: *const fn (*ID2D1Factory, *f32, *f32) callconv(WINAPI) void,
    CreateRectangleGeometry: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateRoundedRectangleGeometry: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateEllipseGeometry: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateGeometryGroup: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateTransformedGeometry: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreatePathGeometry: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateStrokeStyle: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateDrawingStateBlock: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateWicBitmapRenderTarget: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateHwndRenderTarget: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateDxgiSurfaceRenderTarget: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateDCRenderTarget: *const fn (*ID2D1Factory, *const D2D1_RENDER_TARGET_PROPERTIES, *?*ID2D1RenderTarget) callconv(WINAPI) HRESULT,
};

// ID2D1RenderTarget methods
pub const ID2D1RenderTarget_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*ID2D1RenderTarget, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*ID2D1RenderTarget) callconv(WINAPI) u32,
    Release: *const fn (*ID2D1RenderTarget) callconv(WINAPI) u32,

    // ID2D1Resource methods
    GetFactory: *const fn (*ID2D1RenderTarget, *?*ID2D1Factory) callconv(WINAPI) void,

    // ID2D1RenderTarget methods (simplified)
    CreateBitmap: *const fn (*ID2D1RenderTarget, D2D1_SIZE_U, ?*const anyopaque, u32, *const D2D1_BITMAP_PROPERTIES, *?*ID2D1Bitmap) callconv(WINAPI) HRESULT,
    CreateBitmapFromWicBitmap: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateSharedBitmap: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateBitmapBrush: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateSolidColorBrush: *const fn (*ID2D1RenderTarget, *const D2D1_COLOR_F, ?*const anyopaque, *?*ID2D1SolidColorBrush) callconv(WINAPI) HRESULT,
    CreateGradientStopCollection: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateLinearGradientBrush: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateRadialGradientBrush: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateCompatibleRenderTarget: *const fn (*ID2D1RenderTarget, ?*const D2D1_SIZE_F, ?*const D2D1_SIZE_U, ?*const D2D1_PIXEL_FORMAT, D2D1_COMPATIBLE_RENDER_TARGET_OPTIONS, *?*ID2D1BitmapRenderTarget) callconv(WINAPI) HRESULT,
    CreateLayer: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CreateMesh: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    DrawLine: *const fn () callconv(WINAPI) void, // Placeholder
    DrawRectangle: *const fn () callconv(WINAPI) void, // Placeholder
    FillRectangle: *const fn (*ID2D1RenderTarget, *const D2D1_RECT_F, *ID2D1Brush) callconv(WINAPI) void,
    DrawRoundedRectangle: *const fn () callconv(WINAPI) void, // Placeholder
    FillRoundedRectangle: *const fn () callconv(WINAPI) void, // Placeholder
    DrawEllipse: *const fn () callconv(WINAPI) void, // Placeholder
    FillEllipse: *const fn () callconv(WINAPI) void, // Placeholder
    DrawGeometry: *const fn () callconv(WINAPI) void, // Placeholder
    FillGeometry: *const fn () callconv(WINAPI) void, // Placeholder
    FillMesh: *const fn () callconv(WINAPI) void, // Placeholder
    FillOpacityMask: *const fn () callconv(WINAPI) void, // Placeholder
    DrawBitmap: *const fn () callconv(WINAPI) void, // Placeholder
    DrawText: *const fn () callconv(WINAPI) void, // Placeholder
    DrawTextLayout: *const fn () callconv(WINAPI) void, // Placeholder
    DrawGlyphRun: *const fn (*ID2D1RenderTarget, D2D1_POINT_2F, *const DWRITE_GLYPH_RUN, *ID2D1Brush, DWRITE_MEASURING_MODE) callconv(WINAPI) void,
    SetTransform: *const fn () callconv(WINAPI) void, // Placeholder
    GetTransform: *const fn () callconv(WINAPI) void, // Placeholder
    SetAntialiasMode: *const fn () callconv(WINAPI) void, // Placeholder
    GetAntialiasMode: *const fn () callconv(WINAPI) u32, // Placeholder
    SetTextAntialiasMode: *const fn () callconv(WINAPI) void, // Placeholder
    GetTextAntialiasMode: *const fn () callconv(WINAPI) u32, // Placeholder
    SetTextRenderingParams: *const fn () callconv(WINAPI) void, // Placeholder
    GetTextRenderingParams: *const fn () callconv(WINAPI) void, // Placeholder
    SetTags: *const fn () callconv(WINAPI) void, // Placeholder
    GetTags: *const fn () callconv(WINAPI) void, // Placeholder
    PushLayer: *const fn () callconv(WINAPI) void, // Placeholder
    PopLayer: *const fn () callconv(WINAPI) void, // Placeholder
    Flush: *const fn (*ID2D1RenderTarget, ?*u64, ?*u64) callconv(WINAPI) HRESULT,
    SaveDrawingState: *const fn () callconv(WINAPI) void, // Placeholder
    RestoreDrawingState: *const fn () callconv(WINAPI) void, // Placeholder
    PushAxisAlignedClip: *const fn () callconv(WINAPI) void, // Placeholder
    PopAxisAlignedClip: *const fn () callconv(WINAPI) void, // Placeholder
    Clear: *const fn (*ID2D1RenderTarget, ?*const D2D1_COLOR_F) callconv(WINAPI) void,
    BeginDraw: *const fn (*ID2D1RenderTarget) callconv(WINAPI) void,
    EndDraw: *const fn (*ID2D1RenderTarget, ?*u64, ?*u64) callconv(WINAPI) HRESULT,
    GetPixelFormat: *const fn (*ID2D1RenderTarget) callconv(WINAPI) D2D1_PIXEL_FORMAT,
    SetDpi: *const fn (*ID2D1RenderTarget, f32, f32) callconv(WINAPI) void,
    GetDpi: *const fn (*ID2D1RenderTarget, *f32, *f32) callconv(WINAPI) void,
    GetSize: *const fn (*ID2D1RenderTarget) callconv(WINAPI) D2D1_SIZE_F,
    GetPixelSize: *const fn (*ID2D1RenderTarget) callconv(WINAPI) D2D1_SIZE_U,
    GetMaximumBitmapSize: *const fn (*ID2D1RenderTarget) callconv(WINAPI) u32,
    IsSupported: *const fn (*ID2D1RenderTarget, *const D2D1_RENDER_TARGET_PROPERTIES) callconv(WINAPI) BOOL,
};

// ID2D1BitmapRenderTarget methods (inherits from ID2D1RenderTarget)
pub const ID2D1BitmapRenderTarget_VTable = extern struct {
    // All ID2D1RenderTarget methods first
    render_target: ID2D1RenderTarget_VTable,

    // ID2D1BitmapRenderTarget specific methods
    GetBitmap: *const fn (*ID2D1BitmapRenderTarget, *?*ID2D1Bitmap) callconv(WINAPI) HRESULT,
};

// ID2D1Bitmap methods
pub const ID2D1Bitmap_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*ID2D1Bitmap, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*ID2D1Bitmap) callconv(WINAPI) u32,
    Release: *const fn (*ID2D1Bitmap) callconv(WINAPI) u32,

    // ID2D1Resource methods
    GetFactory: *const fn (*ID2D1Bitmap, *?*ID2D1Factory) callconv(WINAPI) void,

    // ID2D1Bitmap methods
    GetSize: *const fn (*ID2D1Bitmap) callconv(WINAPI) D2D1_SIZE_F,
    GetPixelSize: *const fn (*ID2D1Bitmap) callconv(WINAPI) D2D1_SIZE_U,
    GetPixelFormat: *const fn (*ID2D1Bitmap) callconv(WINAPI) D2D1_PIXEL_FORMAT,
    GetDpi: *const fn (*ID2D1Bitmap, *f32, *f32) callconv(WINAPI) void,
    CopyFromBitmap: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    CopyFromRenderTarget: *const fn (*ID2D1Bitmap, ?*const D2D1_POINT_2U, *ID2D1RenderTarget, ?*const D2D1_RECT_U) callconv(WINAPI) HRESULT,
    CopyFromMemory: *const fn (*ID2D1Bitmap, ?*const D2D1_RECT_U, *const anyopaque, u32) callconv(WINAPI) HRESULT,
};

// Additional Direct2D types
pub const D2D1_COMPATIBLE_RENDER_TARGET_OPTIONS = u32;
pub const D2D1_COMPATIBLE_RENDER_TARGET_OPTIONS_NONE = 0x00000000;
pub const D2D1_COMPATIBLE_RENDER_TARGET_OPTIONS_GDI_COMPATIBLE = 0x00000001;

pub const D2D1_POINT_2U = extern struct {
    x: u32,
    y: u32,
};

pub const D2D1_RECT_U = extern struct {
    left: u32,
    top: u32,
    right: u32,
    bottom: u32,
};

// Additional DirectWrite interfaces
pub const ID2D1SimplifiedGeometrySink = opaque {};

// Helper functions for COM interface calls
pub inline fn IDWriteFontFace_GetGlyphIndices(self: *IDWriteFontFace, codepoints: [*]const u32, codepoint_count: u32, glyph_indices: [*]u16) HRESULT {
    const vtable: *const IDWriteFontFace_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetGlyphIndices(self, codepoints, codepoint_count, glyph_indices);
}

pub inline fn IDWriteFontFace_GetDesignGlyphMetrics(self: *IDWriteFontFace, glyph_indices: [*]const u16, glyph_count: u32, glyph_metrics: *c.DWRITE_GLYPH_METRICS, is_sideways: BOOL) HRESULT {
    const vtable: *const IDWriteFontFace_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetDesignGlyphMetrics(self, glyph_indices, glyph_count, glyph_metrics, is_sideways);
}

pub inline fn IDWriteFontFace_GetMetrics(self: *IDWriteFontFace, font_metrics: *c.DWRITE_FONT_METRICS) void {
    const vtable: *const IDWriteFontFace_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    vtable.GetMetrics(self, font_metrics);
}

pub inline fn ID2D1Factory_CreateDCRenderTarget(self: *ID2D1Factory, render_target_properties: *const D2D1_RENDER_TARGET_PROPERTIES, dc_render_target: *?*ID2D1RenderTarget) HRESULT {
    const vtable: *const ID2D1Factory_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.CreateDCRenderTarget(self, render_target_properties, dc_render_target);
}

pub inline fn ID2D1RenderTarget_CreateCompatibleRenderTarget(self: *ID2D1RenderTarget, desired_size: ?*const D2D1_SIZE_F, desired_pixel_size: ?*const D2D1_SIZE_U, desired_format: ?*const D2D1_PIXEL_FORMAT, options: D2D1_COMPATIBLE_RENDER_TARGET_OPTIONS, bitmap_render_target: *?*ID2D1BitmapRenderTarget) HRESULT {
    const vtable: *const ID2D1RenderTarget_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.CreateCompatibleRenderTarget(self, desired_size, desired_pixel_size, desired_format, options, bitmap_render_target);
}

pub inline fn ID2D1RenderTarget_CreateSolidColorBrush(self: *ID2D1RenderTarget, color: *const D2D1_COLOR_F, brush_properties: ?*const anyopaque, solid_color_brush: *?*ID2D1SolidColorBrush) HRESULT {
    const vtable: *const ID2D1RenderTarget_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.CreateSolidColorBrush(self, color, brush_properties, solid_color_brush);
}

pub inline fn ID2D1RenderTarget_BeginDraw(self: *ID2D1RenderTarget) void {
    const vtable: *const ID2D1RenderTarget_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    vtable.BeginDraw(self);
}

pub inline fn ID2D1RenderTarget_EndDraw(self: *ID2D1RenderTarget, tag1: ?*u64, tag2: ?*u64) HRESULT {
    const vtable: *const ID2D1RenderTarget_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.EndDraw(self, tag1, tag2);
}

pub inline fn ID2D1RenderTarget_Clear(self: *ID2D1RenderTarget, clear_color: ?*const D2D1_COLOR_F) void {
    const vtable: *const ID2D1RenderTarget_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    vtable.Clear(self, clear_color);
}

pub inline fn ID2D1RenderTarget_DrawGlyphRun(self: *ID2D1RenderTarget, baseline_origin: D2D1_POINT_2F, glyph_run: *const DWRITE_GLYPH_RUN, foreground_brush: *ID2D1Brush, measuring_mode: DWRITE_MEASURING_MODE) void {
    const vtable: *const ID2D1RenderTarget_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    vtable.DrawGlyphRun(self, baseline_origin, glyph_run, foreground_brush, measuring_mode);
}

pub inline fn ID2D1BitmapRenderTarget_GetBitmap(self: *ID2D1BitmapRenderTarget, bitmap: *?*ID2D1Bitmap) HRESULT {
    const vtable: *const ID2D1BitmapRenderTarget_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetBitmap(self, bitmap);
}

pub inline fn ID2D1Bitmap_CopyFromRenderTarget(self: *ID2D1Bitmap, dest_point: ?*const D2D1_POINT_2U, render_target: *ID2D1RenderTarget, src_rect: ?*const D2D1_RECT_U) HRESULT {
    const vtable: *const ID2D1Bitmap_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.CopyFromRenderTarget(self, dest_point, render_target, src_rect);
}

pub inline fn ID2D1Bitmap_GetPixelSize(self: *ID2D1Bitmap) D2D1_SIZE_U {
    const vtable: *const ID2D1Bitmap_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetPixelSize(self);
}

pub inline fn ID2D1Bitmap_CopyFromMemory(self: *ID2D1Bitmap, dest_rect: ?*const D2D1_RECT_U, src_data: *const anyopaque, pitch: u32) HRESULT {
    const vtable: *const ID2D1Bitmap_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.CopyFromMemory(self, dest_rect, src_data, pitch);
}

// IDWriteTextLayout methods
pub const IDWriteTextLayout_VTable = extern struct {
    // IUnknown methods
    QueryInterface: *const fn (*IDWriteTextLayout, *const GUID, *?*anyopaque) callconv(WINAPI) HRESULT,
    AddRef: *const fn (*IDWriteTextLayout) callconv(WINAPI) u32,
    Release: *const fn (*IDWriteTextLayout) callconv(WINAPI) u32,

    // IDWriteTextFormat methods (IDWriteTextLayout inherits from IDWriteTextFormat)
    SetTextAlignment: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetParagraphAlignment: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetWordWrapping: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetReadingDirection: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetFlowDirection: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetIncrementalTabStop: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetTrimming: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetLineSpacing: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetTextAlignment: *const fn () callconv(WINAPI) DWRITE_TEXT_ALIGNMENT, // Placeholder
    GetParagraphAlignment: *const fn () callconv(WINAPI) DWRITE_PARAGRAPH_ALIGNMENT, // Placeholder
    GetWordWrapping: *const fn () callconv(WINAPI) u32, // Placeholder
    GetReadingDirection: *const fn () callconv(WINAPI) u32, // Placeholder
    GetFlowDirection: *const fn () callconv(WINAPI) u32, // Placeholder
    GetIncrementalTabStop: *const fn () callconv(WINAPI) f32, // Placeholder
    GetTrimming: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetLineSpacing: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontCollection: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontFamilyNameLength: *const fn () callconv(WINAPI) u32, // Placeholder
    GetFontFamilyName: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontWeight: *const fn () callconv(WINAPI) DWRITE_FONT_WEIGHT, // Placeholder
    GetFontStyle: *const fn () callconv(WINAPI) DWRITE_FONT_STYLE, // Placeholder
    GetFontStretch: *const fn () callconv(WINAPI) DWRITE_FONT_STRETCH, // Placeholder
    GetFontSize: *const fn () callconv(WINAPI) f32, // Placeholder
    GetLocaleNameLength: *const fn () callconv(WINAPI) u32, // Placeholder
    GetLocaleName: *const fn () callconv(WINAPI) HRESULT, // Placeholder

    // IDWriteTextLayout methods
    SetMaxWidth: *const fn (*IDWriteTextLayout, f32) callconv(WINAPI) HRESULT,
    SetMaxHeight: *const fn (*IDWriteTextLayout, f32) callconv(WINAPI) HRESULT,
    SetFontCollection: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetFontFamilyName: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetFontWeight: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetFontStyle: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetFontStretch: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetFontSize: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetUnderline: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetStrikethrough: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetDrawingEffect: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetInlineObject: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetTypography: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    SetLocaleName: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetMaxWidth: *const fn (*IDWriteTextLayout) callconv(WINAPI) f32,
    GetMaxHeight: *const fn (*IDWriteTextLayout) callconv(WINAPI) f32,
    GetFontCollectionAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontFamilyNameLengthAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontFamilyNameAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontWeightAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontStyleAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontStretchAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetFontSizeAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetUnderlineAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetStrikethroughAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetDrawingEffectAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetInlineObjectAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetTypographyAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetLocaleNameLengthAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetLocaleNameAt: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    Draw: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetLineMetrics: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetMetrics: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetOverhangMetrics: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    GetClusterMetrics: *const fn (*IDWriteTextLayout, ?[*]DWRITE_CLUSTER_METRICS, u32, *u32) callconv(WINAPI) HRESULT,
    DetermineMinWidth: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    HitTestPoint: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    HitTestTextPosition: *const fn () callconv(WINAPI) HRESULT, // Placeholder
    HitTestTextRange: *const fn () callconv(WINAPI) HRESULT, // Placeholder
};

// Additional DirectWrite types for text layout
pub const DWRITE_CLUSTER_METRICS = extern struct {
    width: f32,
    length: u16,
    canWrapLineAfter: u16, // Bitfield
    isWhitespace: u16, // Bitfield
    isNewline: u16, // Bitfield
    isSoftHyphen: u16, // Bitfield
    isRightToLeft: u16, // Bitfield
    padding: u16,
};

// Helper functions for IDWriteTextLayout
pub inline fn IDWriteFactory_CreateTextLayout(self: *IDWriteFactory, string: [*]const u16, string_length: u32, text_format: *IDWriteTextFormat, max_width: f32, max_height: f32, text_layout: *?*IDWriteTextLayout) HRESULT {
    const vtable: *const IDWriteFactory_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    // Note: This is a simplified call - the actual CreateTextLayout method would be at a different position
    // For now, we'll return an error to indicate this needs proper implementation
    _ = self;
    _ = string;
    _ = string_length;
    _ = text_format;
    _ = max_width;
    _ = max_height;
    _ = text_layout;
    return E_NOTIMPL;
}

pub inline fn IDWriteTextLayout_GetClusterMetrics(self: *IDWriteTextLayout, cluster_metrics: ?[*]DWRITE_CLUSTER_METRICS, max_cluster_count: u32, actual_cluster_count: *u32) HRESULT {
    const vtable: *const IDWriteTextLayout_VTable = @ptrCast(@as(*const *const anyopaque, @ptrCast(self)).*);
    return vtable.GetClusterMetrics(self, cluster_metrics, max_cluster_count, actual_cluster_count);
}

// Additional error codes
pub const E_NOTIMPL: HRESULT = @bitCast(@as(u32, 0x80004001));

// Additional D3D11 types and constants
pub const D3D11_TEXTURE2D_DESC = extern struct {
    Width: u32,
    Height: u32,
    MipLevels: u32,
    ArraySize: u32,
    Format: DXGI_FORMAT,
    SampleDesc: DXGI_SAMPLE_DESC,
    Usage: D3D11_USAGE,
    BindFlags: u32,
    CPUAccessFlags: u32,
    MiscFlags: u32,
};

pub const D3D11_BIND_SHADER_RESOURCE = 0x8;

pub const D3D11_SHADER_RESOURCE_VIEW_DESC = extern struct {
    Format: DXGI_FORMAT,
    ViewDimension: D3D11_SRV_DIMENSION,
    Texture2D: D3D11_TEX2D_SRV,
};

pub const D3D11_SRV_DIMENSION = enum(u32) {
    UNKNOWN = 0,
    BUFFER = 1,
    TEXTURE1D = 2,
    TEXTURE1DARRAY = 3,
    TEXTURE2D = 4,
    TEXTURE2DARRAY = 5,
    TEXTURE2DMS = 6,
    TEXTURE2DMSARRAY = 7,
    TEXTURE3D = 8,
    TEXTURECUBE = 9,
    TEXTURECUBEARRAY = 10,
    BUFFEREX = 11,
};

pub const D3D11_TEX2D_SRV = extern struct {
    MostDetailedMip: u32,
    MipLevels: u32,
};

// Additional D3D11 interface method helpers
pub inline fn ID3D11Device_CreateTexture2D(self: *ID3D11Device, desc: *const D3D11_TEXTURE2D_DESC, initial_data: ?*const anyopaque, texture: *?*ID3D11Texture2D) HRESULT {
    // This is a simplified implementation - in reality we'd need the full vtable
    _ = self;
    _ = desc;
    _ = initial_data;
    _ = texture;
    return E_NOTIMPL;
}

pub inline fn ID3D11Device_CreateShaderResourceView(self: *ID3D11Device, resource: *anyopaque, desc: ?*const D3D11_SHADER_RESOURCE_VIEW_DESC, srv: *?*ID3D11ShaderResourceView) HRESULT {
    // This is a simplified implementation - in reality we'd need the full vtable
    _ = self;
    _ = resource;
    _ = desc;
    _ = srv;
    return E_NOTIMPL;
}

pub inline fn ID3D11DeviceContext_Map(self: *ID3D11DeviceContext, resource: *anyopaque, subresource: u32, map_type: D3D11_MAP, map_flags: u32, mapped_resource: *D3D11_MAPPED_SUBRESOURCE) HRESULT {
    // This is a simplified implementation - in reality we'd need the full vtable
    _ = self;
    _ = resource;
    _ = subresource;
    _ = map_type;
    _ = map_flags;
    _ = mapped_resource;
    return E_NOTIMPL;
}

pub inline fn ID3D11DeviceContext_Unmap(self: *ID3D11DeviceContext, resource: *anyopaque, subresource: u32) void {
    // This is a simplified implementation - in reality we'd need the full vtable
    _ = self;
    _ = resource;
    _ = subresource;
}

pub inline fn ID3D11DeviceContext_CopyResource(self: *ID3D11DeviceContext, dst_resource: *anyopaque, src_resource: *anyopaque) void {
    // This is a simplified implementation - in reality we'd need the full vtable
    _ = self;
    _ = dst_resource;
    _ = src_resource;
}

pub inline fn ID3D11DeviceContext_UpdateSubresource(self: *ID3D11DeviceContext, dst_resource: *anyopaque, dst_subresource: u32, dst_box: ?*const anyopaque, src_data: *const anyopaque, src_row_pitch: u32, src_depth_pitch: u32) void {
    // This is a simplified implementation - in reality we'd need the full vtable
    _ = self;
    _ = dst_resource;
    _ = dst_subresource;
    _ = dst_box;
    _ = src_data;
    _ = src_row_pitch;
    _ = src_depth_pitch;
}

pub inline fn ID3D11DeviceContext_CopySubresourceRegion(self: *ID3D11DeviceContext, dst_resource: *anyopaque, dst_subresource: u32, dst_x: u32, dst_y: u32, dst_z: u32, src_resource: *anyopaque, src_subresource: u32, src_box: ?*const anyopaque) void {
    // This is a simplified implementation - in reality we'd need the full vtable
    _ = self;
    _ = dst_resource;
    _ = dst_subresource;
    _ = dst_x;
    _ = dst_y;
    _ = dst_z;
    _ = src_resource;
    _ = src_subresource;
    _ = src_box;
}

// D3D11 box structure for texture regions
pub const D3D11_BOX = extern struct {
    left: u32,
    top: u32,
    front: u32,
    right: u32,
    bottom: u32,
    back: u32,
};


// System Information APIs
pub const OSVERSIONINFOEXW = extern struct {
    dwOSVersionInfoSize: DWORD,
    dwMajorVersion: DWORD,
    dwMinorVersion: DWORD,
    dwBuildNumber: DWORD,
    dwPlatformId: DWORD,
    szCSDVersion: [128]u16,
    wServicePackMajor: u16,
    wServicePackMinor: u16,
    wSuiteMask: u16,
    wProductType: u8,
    wReserved: u8,
};

pub const NTSTATUS = i32;

pub extern "kernel32" fn GetVersionExW(lpVersionInformation: *OSVERSIONINFOEXW) callconv(WINAPI) BOOL;
pub extern "kernel32" fn GetModuleHandleW(lpModuleName: ?[*:0]const u16) callconv(WINAPI) ?HINSTANCE;
pub extern "kernel32" fn GetProcAddress(hModule: HINSTANCE, lpProcName: [*:0]const u8) callconv(WINAPI) ?*const anyopaque;

pub const SYSTEM_INFO = extern struct {
    wProcessorArchitecture: u16,
    wReserved: u16,
    dwPageSize: DWORD,
    lpMinimumApplicationAddress: ?*anyopaque,
    lpMaximumApplicationAddress: ?*anyopaque,
    dwActiveProcessorMask: usize,
    dwNumberOfProcessors: DWORD,
    dwProcessorType: DWORD,
    dwAllocationGranularity: DWORD,
    wProcessorLevel: u16,
    wProcessorRevision: u16,
};

pub const PROCESSOR_ARCHITECTURE_AMD64 = 9;
pub const PROCESSOR_ARCHITECTURE_ARM64 = 12;
pub const PROCESSOR_ARCHITECTURE_INTEL = 0;
pub const PROCESSOR_ARCHITECTURE_ARM = 5;

pub extern "kernel32" fn GetSystemInfo(lpSystemInfo: *SYSTEM_INFO) callconv(WINAPI) void;

pub const MEMORYSTATUSEX = extern struct {
    dwLength: DWORD,
    dwMemoryLoad: DWORD,
    ullTotalPhys: u64,
    ullAvailPhys: u64,
    ullTotalPageFile: u64,
    ullAvailPageFile: u64,
    ullTotalVirtual: u64,
    ullAvailVirtual: u64,
    ullAvailExtendedVirtual: u64,
};

pub extern "kernel32" fn GlobalMemoryStatusEx(lpBuffer: *MEMORYSTATUSEX) callconv(WINAPI) BOOL;


// Debugging and Crash Reporting APIs
pub const EXCEPTION_RECORD = extern struct {
    ExceptionCode: DWORD,
    ExceptionFlags: DWORD,
    ExceptionRecord: ?*EXCEPTION_RECORD,
    ExceptionAddress: ?*anyopaque,
    NumberParameters: DWORD,
    ExceptionInformation: [15]usize,
};

pub const CONTEXT = opaque {};

pub const EXCEPTION_POINTERS = extern struct {
    ExceptionRecord: *EXCEPTION_RECORD,
    ContextRecord: *CONTEXT,
};

pub const LONG = i32;
pub const EXCEPTION_CONTINUE_SEARCH = 0;
pub const EXCEPTION_EXECUTE_HANDLER = 1;
pub const EXCEPTION_CONTINUE_EXECUTION = -1;

pub const MINIDUMP_TYPE = u32;
pub const MiniDumpNormal = 0x00000000;
pub const MiniDumpWithDataSegs = 0x00000001;
pub const MiniDumpWithFullMemory = 0x00000002;
pub const MiniDumpWithHandleData = 0x00000004;
pub const MiniDumpFilterMemory = 0x00000008;
pub const MiniDumpScanMemory = 0x00000010;

pub const MINIDUMP_EXCEPTION_INFORMATION = extern struct {
    ThreadId: DWORD,
    ExceptionPointers: *EXCEPTION_POINTERS,
    ClientPointers: BOOL,
};

pub extern "kernel32" fn SetUnhandledExceptionFilter(
    lpTopLevelExceptionFilter: ?*const fn (*EXCEPTION_POINTERS) callconv(.C) LONG,
) callconv(WINAPI) ?*const fn (*EXCEPTION_POINTERS) callconv(.C) LONG;

pub extern "dbghelp" fn MiniDumpWriteDump(
    hProcess: HANDLE,
    ProcessId: DWORD,
    hFile: HANDLE,
    DumpType: MINIDUMP_TYPE,
    ExceptionParam: ?*MINIDUMP_EXCEPTION_INFORMATION,
    UserStreamParam: ?*anyopaque,
    CallbackParam: ?*anyopaque,
) callconv(WINAPI) BOOL;

pub extern "kernel32" fn GetCurrentProcess() callconv(WINAPI) HANDLE;
pub extern "kernel32" fn GetCurrentProcessId() callconv(WINAPI) DWORD;
pub extern "kernel32" fn GetCurrentThreadId() callconv(WINAPI) DWORD;

// File creation constants
pub const GENERIC_WRITE = 0x40000000;
pub const CREATE_ALWAYS = 2;
pub const FILE_ATTRIBUTE_NORMAL = 0x00000080;
pub const INVALID_HANDLE_VALUE = @as(HANDLE, @ptrFromInt(@as(usize, @bitCast(@as(isize, -1)))));

pub extern "kernel32" fn CreateFileW(
    lpFileName: [*:0]const u16,
    dwDesiredAccess: DWORD,
    dwShareMode: DWORD,
    lpSecurityAttributes: ?*anyopaque,
    dwCreationDisposition: DWORD,
    dwFlagsAndAttributes: DWORD,
    hTemplateFile: ?HANDLE,
) callconv(WINAPI) HANDLE;

pub extern "kernel32" fn CloseHandle(hObject: HANDLE) callconv(WINAPI) BOOL;


// Message Box APIs
pub const MB_OK = 0x00000000;
pub const MB_OKCANCEL = 0x00000001;
pub const MB_YESNO = 0x00000004;
pub const MB_YESNOCANCEL = 0x00000003;
pub const MB_RETRYCANCEL = 0x00000005;

pub const MB_ICONERROR = 0x00000010;
pub const MB_ICONWARNING = 0x00000030;
pub const MB_ICONINFORMATION = 0x00000040;
pub const MB_ICONQUESTION = 0x00000020;

pub const IDOK = 1;
pub const IDCANCEL = 2;
pub const IDABORT = 3;
pub const IDRETRY = 4;
pub const IDIGNORE = 5;
pub const IDYES = 6;
pub const IDNO = 7;

pub extern "user32" fn MessageBoxW(
    hWnd: ?HWND,
    lpText: [*:0]const u16,
    lpCaption: [*:0]const u16,
    uType: UINT,
) callconv(WINAPI) c_int;

// Shell APIs
pub const SW_SHOWNORMAL = 1;

pub extern "shell32" fn ShellExecuteW(
    hwnd: ?HWND,
    lpOperation: [*:0]const u16,
    lpFile: [*:0]const u16,
    lpParameters: ?[*:0]const u16,
    lpDirectory: ?[*:0]const u16,
    nShowCmd: c_int,
) callconv(WINAPI) ?*anyopaque;


// Thread Pool APIs
pub const PTP_POOL = *opaque {};
pub const PTP_WORK = *opaque {};
pub const PTP_CALLBACK_INSTANCE = *opaque {};
pub const PTP_CLEANUP_GROUP = *opaque {};

pub const TP_CALLBACK_ENVIRON = extern struct {
    Version: DWORD,
    Pool: ?PTP_POOL,
    CleanupGroup: ?PTP_CLEANUP_GROUP,
    CleanupGroupCancelCallback: ?*const fn () callconv(WINAPI) void,
    RaceDll: ?*anyopaque,
    ActivationContext: ?*anyopaque,
    FinalizationCallback: ?*const fn () callconv(WINAPI) void,
    u: extern union {
        Flags: DWORD,
        s: extern struct {
            LongFunction: DWORD,
            Persistent: DWORD,
            Private: DWORD,
        },
    },
    CallbackPriority: c_int,
    Size: DWORD,
};

pub extern "kernel32" fn CreateThreadpool(reserved: ?*anyopaque) callconv(WINAPI) ?PTP_POOL;
pub extern "kernel32" fn CloseThreadpool(pool: PTP_POOL) callconv(WINAPI) void;
pub extern "kernel32" fn SetThreadpoolThreadMinimum(pool: PTP_POOL, min: DWORD) callconv(WINAPI) BOOL;
pub extern "kernel32" fn SetThreadpoolThreadMaximum(pool: PTP_POOL, max: DWORD) callconv(WINAPI) void;

pub extern "kernel32" fn InitializeThreadpoolEnvironment(pcbe: *TP_CALLBACK_ENVIRON) callconv(WINAPI) void;
pub extern "kernel32" fn DestroyThreadpoolEnvironment(pcbe: *TP_CALLBACK_ENVIRON) callconv(WINAPI) void;
pub extern "kernel32" fn SetThreadpoolCallbackPool(pcbe: *TP_CALLBACK_ENVIRON, pool: PTP_POOL) callconv(WINAPI) void;
pub extern "kernel32" fn SetThreadpoolCallbackCleanupGroup(pcbe: *TP_CALLBACK_ENVIRON, cleanup_group: PTP_CLEANUP_GROUP, cleanup_callback: ?*const fn () callconv(WINAPI) void) callconv(WINAPI) void;

pub extern "kernel32" fn CreateThreadpoolCleanupGroup() callconv(WINAPI) ?PTP_CLEANUP_GROUP;
pub extern "kernel32" fn CloseThreadpoolCleanupGroup(cleanup_group: PTP_CLEANUP_GROUP) callconv(WINAPI) void;
pub extern "kernel32" fn CloseThreadpoolCleanupGroupMembers(cleanup_group: PTP_CLEANUP_GROUP, cancel_pending: BOOL, cleanup_context: ?*anyopaque) callconv(WINAPI) void;

pub extern "kernel32" fn CreateThreadpoolWork(
    callback: *const fn (PTP_CALLBACK_INSTANCE, ?*anyopaque, PTP_WORK) callconv(.C) void,
    context: ?*anyopaque,
    pcbe: *TP_CALLBACK_ENVIRON,
) callconv(WINAPI) ?PTP_WORK;
pub extern "kernel32" fn SubmitThreadpoolWork(work: PTP_WORK) callconv(WINAPI) void;
pub extern "kernel32" fn CloseThreadpoolWork(work: PTP_WORK) callconv(WINAPI) void;

// Thread Priority Constants
pub const THREAD_PRIORITY_IDLE = -15;
pub const THREAD_PRIORITY_LOWEST = -2;
pub const THREAD_PRIORITY_BELOW_NORMAL = -1;
pub const THREAD_PRIORITY_NORMAL = 0;
pub const THREAD_PRIORITY_ABOVE_NORMAL = 1;
pub const THREAD_PRIORITY_HIGHEST = 2;
pub const THREAD_PRIORITY_TIME_CRITICAL = 15;

pub extern "kernel32" fn GetCurrentThread() callconv(WINAPI) HANDLE;
pub extern "kernel32" fn SetThreadPriority(hThread: HANDLE, nPriority: c_int) callconv(WINAPI) BOOL;
pub extern "kernel32" fn SetThreadAffinityMask(hThread: HANDLE, dwThreadAffinityMask: usize) callconv(WINAPI) usize;

// Event APIs
pub extern "kernel32" fn CreateEventW(
    lpEventAttributes: ?*anyopaque,
    bManualReset: BOOL,
    bInitialState: BOOL,
    lpName: ?[*:0]const u16,
) callconv(WINAPI) ?HANDLE;

pub extern "kernel32" fn SetEvent(hEvent: HANDLE) callconv(WINAPI) BOOL;
pub extern "kernel32" fn ResetEvent(hEvent: HANDLE) callconv(WINAPI) BOOL;

pub const WAIT_OBJECT_0 = 0x00000000;
pub const WAIT_TIMEOUT = 0x00000102;
pub const WAIT_FAILED = 0xFFFFFFFF;

pub extern "kernel32" fn WaitForSingleObject(hHandle: HANDLE, dwMilliseconds: DWORD) callconv(WINAPI) DWORD;
