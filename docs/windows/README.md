# Ghostty Windows Documentation

This directory contains Windows-specific documentation for Ghostty.

## Contents

- [Installation Guide](installation.md) - How to install Ghostty on Windows
- [Configuration Guide](configuration.md) - Windows-specific configuration options
- [WSL Integration](wsl.md) - Using Ghostty with Windows Subsystem for Linux
- [Troubleshooting](troubleshooting.md) - Common issues and solutions
- [Migration Guides](migration/) - Migrating from other terminal emulators

## Quick Start

1. Download the latest Ghostty installer from the [releases page](https://github.com/ghostty-org/ghostty/releases)
2. Run the installer and follow the setup wizard
3. Launch Ghostty from the Start Menu or desktop shortcut
4. Configure your preferred shell (PowerShell, Command Prompt, or WSL)

For detailed instructions, see the [Installation Guide](installation.md).

## System Requirements

- Windows 10 version 1809 (October 2018 Update) or later
- Windows 11 (all versions)
- 64-bit processor (x64 or ARM64)
- 4 GB RAM minimum, 8 GB recommended
- DirectX 11 compatible graphics card
- 100 MB available disk space

## Support

If you encounter issues with Ghostty on Windows:

1. Check the [Troubleshooting Guide](troubleshooting.md)
2. Search existing [GitHub Issues](https://github.com/ghostty-org/ghostty/issues)
3. Open a new issue using the Windows bug report template
4. Join the [Discord community](https://discord.gg/ghostty) for help

## Current Status

The Windows implementation of Ghostty is feature-complete and includes:

- ✅ Native Win32 application with Direct3D 11 rendering
- ✅ ConPTY integration for terminal emulation
- ✅ DirectWrite font rendering with ligature support
- ✅ Full keyboard, mouse, and IME input support
- ✅ WSL (Windows Subsystem for Linux) integration
- ✅ Windows Terminal color scheme compatibility
- ✅ Native Windows dialogs and error reporting
- ✅ Crash dump generation for debugging
- ✅ Performance optimizations (dirty region tracking, memory pooling, idle detection)
- ✅ Windows 11 modern styling support

### Known Limitations

- The Windows build currently requires Zig 0.16.0+ due to a path handling issue in Zig 0.15.2
- Some advanced features may differ from the macOS/Linux versions
- Installer package is under development

## Performance Features

Ghostty on Windows includes several performance optimizations:

- **Dirty Region Tracking**: Only updates changed terminal cells to minimize GPU uploads
- **Memory Pooling**: Reuses allocations to reduce memory pressure
- **Adaptive Rendering**: Automatically reduces frame rate when idle
- **GPU Resource Management**: Releases resources when minimized
- **Lock-free I/O Buffers**: Optimized PTY communication

## Contributing

Windows-specific contributions are welcome! See the main [Contributing Guide](../../CONTRIBUTING.md) for general guidelines.

### Building from Source

To build Ghostty on Windows, you'll need:

- Zig 0.16.0 or later
- Visual Studio 2022 with Windows SDK
- Git for version control

```powershell
# Clone the repository
git clone https://github.com/ghostty-org/ghostty
cd ghostty

# Build
zig build

# Run
zig build run
```

For more details, see [HACKING.md](../../HACKING.md).