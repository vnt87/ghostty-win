# Windows Configuration Guide

This guide covers Windows-specific configuration options for Ghostty.

## Configuration File Location

Ghostty stores its configuration in the following locations on Windows:

- **User Configuration**: `%APPDATA%\ghostty\config`
- **System Configuration**: `%PROGRAMDATA%\ghostty\config` (admin-only)
- **Portable Mode**: `.\config` (relative to ghostty.exe)

The configuration file is named `config` (no extension) and uses a simple key-value format.

## Windows-Specific Configuration Options

### Shell Configuration

#### Default Shell
```ini
# Set the default shell (auto-detected if not specified)
shell = powershell        # Use PowerShell 7.x
# shell = powershell5     # Use Windows PowerShell 5.1
# shell = cmd             # Use Command Prompt
# shell = wsl             # Use default WSL distribution
# shell = wsl:Ubuntu      # Use specific WSL distribution
```

#### Custom Shell Command
```ini
# Use a custom shell command
shell-integration = true
shell-integration-features = cursor,sudo,title

# Custom PowerShell with specific profile
command = ["pwsh.exe", "-NoLogo", "-ExecutionPolicy", "Bypass"]

# Custom Command Prompt
# command = ["cmd.exe", "/k", "doskey /macrofile=macros.txt"]

# Custom WSL command
# command = ["wsl.exe", "-d", "Ubuntu-20.04", "--cd", "~"]
```

#### Working Directory
```ini
# Set initial working directory
working-directory = %USERPROFILE%
# working-directory = C:\Projects
# working-directory = %USERPROFILE%\Documents
```

### Font Configuration

#### Font Family
```ini
# Primary font (Windows will search installed fonts)
font-family = "Cascadia Code"
# font-family = "Consolas"
# font-family = "JetBrains Mono"
# font-family = "Fira Code"

# Font size
font-size = 12

# Font variations
font-style = normal        # normal, italic
font-weight = normal       # normal, bold, or numeric (100-900)
```

#### Font Fallback
```ini
# Additional fonts for character fallback
font-family-bold = "Cascadia Code Bold"
font-family-italic = "Cascadia Code Italic"
font-family-bold-italic = "Cascadia Code Bold Italic"

# System font fallback (for emoji and symbols)
font-codepoint-map = U+1F600-1F64F="Segoe UI Emoji"
font-codepoint-map = U+2190-21FF="Segoe UI Symbol"
```

### Window and Appearance

#### Window Settings
```ini
# Window size and position
window-width = 120         # columns
window-height = 30         # rows
window-position-x = center # or pixel value
window-position-y = center # or pixel value

# Window decorations
window-decoration = true   # Show title bar and borders
window-title-font-family = "Segoe UI"

# Always on top
window-step-resize = true
window-new-tab-position = end
```

#### Transparency and Effects
```ini
# Background opacity (Windows 10/11)
background-opacity = 0.95

# Blur effects (Windows 10 1903+ / Windows 11)
background-blur-radius = 20

# Acrylic effect (Windows 10 1803+)
# Note: May impact performance
macos-titlebar-style = transparent  # Also affects Windows styling
```

#### Theme and Colors
```ini
# Color scheme
theme = "dark"             # dark, light, or custom theme name

# Follow Windows system theme
theme = "auto"             # Automatically switch with Windows theme

# Windows accent color integration
# Ghostty will automatically detect Windows accent color
cursor-color = accent      # Use Windows accent color for cursor

# Custom colors (override theme)
background = #1e1e1e
foreground = #d4d4d4
cursor-color = #ffffff
selection-background = #264f78
selection-foreground = #ffffff
```

### Input and Keyboard

#### Keyboard Shortcuts
```ini
# Windows-specific key bindings
keybind = ctrl+shift+c=copy_to_clipboard
keybind = ctrl+shift+v=paste_from_clipboard
keybind = alt+enter=toggle_fullscreen
keybind = ctrl+shift+n=new_window
keybind = ctrl+shift+t=new_tab

# Windows key combinations (use super modifier)
keybind = super+d=minimize_window
keybind = super+up=maximize_window
```

#### Mouse Configuration
```ini
# Mouse behavior
mouse-hide-while-typing = true
mouse-shift-capture = true

# Click behavior
click-repeat-interval = 500
mouse-scroll-multiplier = 3

# Selection behavior
selection-foreground = #ffffff
copy-on-select = false     # Don't auto-copy selection (Windows convention)
```

### Performance Settings

#### Rendering Options
```ini
# DirectX renderer settings
renderer = dx11            # Use Direct3D 11 (default on Windows)

# Performance tuning
fps-cap = 60              # Limit frame rate
vsync = true              # Enable vertical sync

# Memory management
atlas-size = 2048         # Glyph atlas texture size (pixels)
atlas-padding = 1         # Padding between glyphs
```

#### Threading
```ini
# I/O thread priority (Windows thread priority)
# normal, above-normal, high, realtime
io-thread-priority = above-normal

# Rendering thread affinity
render-thread-cpu = auto  # Let Windows scheduler decide
```

### Windows Integration

#### Shell Integration
```ini
# Enable shell integration features
shell-integration = true
shell-integration-features = cursor,sudo,title,cwd

# OSC sequence support
osc-color-report-format = 8-bit
osc-url-open-command = start  # Use Windows default handler
```

#### Notifications
```ini
# Windows notification integration
desktop-notifications = true
notification-center-integration = true

# Sound notifications
audible-bell = false
visual-bell = true
```

#### File Associations
```ini
# Handle file:// URLs
url-open-command = start

# Handle specific file types
url-open-command-file = explorer.exe
url-open-command-http = start
url-open-command-https = start
```

## Environment Variables

Ghostty supports Windows environment variable expansion in configuration:

```ini
# Use environment variables
working-directory = %USERPROFILE%\Projects
shell-integration-path = %APPDATA%\ghostty\shell-integration

# Custom environment variables for spawned processes
env = GHOSTTY_TERM=true
env = EDITOR=code
env = PAGER=less
```

## Conditional Configuration

You can create platform-specific configuration sections:

```ini
# Global settings
font-size = 12
theme = dark

# Windows-specific overrides
[windows]
font-family = "Cascadia Code"
shell = powershell
background-blur-radius = 20

# Windows 11 specific settings
[windows11]
window-decoration = false  # Use custom title bar on Windows 11
```

## Configuration Examples

### PowerShell Developer Setup
```ini
# Optimized for PowerShell development
shell = powershell
font-family = "Cascadia Code"
font-size = 11
theme = "dark"

# PowerShell-specific features
shell-integration = true
shell-integration-features = cursor,sudo,title,cwd

# Development-friendly settings
working-directory = %USERPROFILE%\source\repos
window-width = 140
window-height = 40

# Key bindings for development
keybind = ctrl+shift+grave=new_tab
keybind = f11=toggle_fullscreen
```

### WSL Development Environment
```ini
# Optimized for WSL development
shell = wsl:Ubuntu
font-family = "JetBrains Mono"
font-size = 10
theme = "solarized-dark"

# Linux-style behavior in WSL
copy-on-select = true
middle-click-paste = true

# WSL-specific paths
working-directory = /home/username/projects
```

### Presentation Mode
```ini
# Large fonts for presentations/demos
font-family = "Consolas"
font-size = 16
window-width = 100
window-height = 25

# High contrast
theme = "high-contrast"
cursor-color = #ff0000
background = #000000
foreground = #ffffff

# Disable distractions
background-opacity = 1.0
window-decoration = false
```

## Advanced Configuration

### Custom Themes
Create custom theme files in `%APPDATA%\ghostty\themes\`:

```ini
# %APPDATA%\ghostty\themes\my-theme.conf
background = #1a1a1a
foreground = #e0e0e0
cursor-color = #00ff00

# Standard 16 colors
palette = 0=#000000
palette = 1=#cc0000
palette = 2=#4e9a06
# ... continue for all 16 colors

# Extended 256-color palette
palette = 16=#000000
# ... continue for colors 16-255
```

Then reference it in your main config:
```ini
theme = "my-theme"
```

### Registry Integration
Ghostty can read some settings from the Windows Registry:

```ini
# Enable registry integration
windows-registry-integration = true

# Registry paths (read-only)
# HKCU\Software\Ghostty\Settings
# HKLM\Software\Ghostty\Settings
```

### Performance Monitoring
```ini
# Enable performance monitoring
debug-renderer = false
debug-font-backend = false

# Log performance metrics
log-level = info
log-file = %APPDATA%\ghostty\ghostty.log
```

## Troubleshooting Configuration

### Common Issues

1. **Configuration Not Loading**
   - Check file path: `%APPDATA%\ghostty\config`
   - Verify file has no extension
   - Check for syntax errors in configuration

2. **Font Not Found**
   - Use exact font family name as shown in Windows Font Settings
   - Install missing fonts from [Google Fonts](https://fonts.google.com/) or font vendor
   - Check font file permissions

3. **Shell Not Working**
   - Verify shell executable is in PATH
   - Check shell-specific configuration
   - Try absolute path to shell executable

4. **Performance Issues**
   - Reduce `fps-cap` value
   - Disable transparency effects
   - Update graphics drivers

### Validation
Test your configuration with:
```powershell
# Validate configuration syntax
ghostty --validate-config

# Show current configuration
ghostty --show-config

# Test with specific config file
ghostty --config-file "C:\path\to\config"
```

## Next Steps

- [Set up WSL integration](wsl.md) for Linux development
- [Troubleshoot common issues](troubleshooting.md)
- [Migrate from other terminals](migration/) with your existing settings