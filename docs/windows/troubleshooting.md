# Windows Troubleshooting Guide

This guide helps resolve common issues when using Ghostty on Windows.

## Installation Issues

### Installer Won't Run

**Problem**: The MSI installer fails to start or shows errors.

**Solutions**:
1. **Run as Administrator**
   ```powershell
   # Right-click installer and select "Run as administrator"
   ```

2. **Check Windows Version**
   ```powershell
   # Verify Windows version
   winver
   # Requires Windows 10 1809+ or Windows 11
   ```

3. **Disable Antivirus Temporarily**
   - Some antivirus software blocks unsigned installers
   - Add Ghostty to antivirus exceptions

4. **Clear Windows Installer Cache**
   ```powershell
   # Run as Administrator
   msiexec /unregister
   msiexec /regserver
   ```

### Missing Dependencies

**Problem**: Ghostty fails to start due to missing system libraries.

**Solutions**:
1. **Install Visual C++ Redistributable**
   - Download from [Microsoft](https://docs.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist)
   - Install both x64 and x86 versions

2. **Update DirectX**
   ```powershell
   # Download DirectX End-User Runtime
   # From Microsoft Download Center
   ```

3. **Windows Updates**
   ```powershell
   # Check for Windows updates
   Get-WindowsUpdate
   Install-WindowsUpdate -AcceptAll
   ```

### Permission Errors

**Problem**: Access denied errors during installation.

**Solutions**:
1. **Check User Account Control (UAC)**
   - Ensure UAC is enabled
   - Run installer as Administrator

2. **Verify Installation Directory Permissions**
   ```powershell
   # Check permissions on Program Files
   icacls "C:\Program Files"
   ```

3. **Use Alternative Installation Directory**
   - Install to user directory instead of Program Files
   - Use portable version if needed

## Startup and Runtime Issues

### Ghostty Won't Start

**Problem**: Ghostty executable fails to launch.

**Diagnostic Steps**:
```powershell
# Check if process starts
Get-Process ghostty -ErrorAction SilentlyContinue

# Run from command line to see errors
& "C:\Program Files\Ghostty\ghostty.exe" --debug

# Check Windows Event Viewer
Get-WinEvent -LogName Application | Where-Object {$_.ProviderName -eq "Ghostty"}
```

**Solutions**:
1. **Graphics Driver Issues**
   - Update graphics drivers to latest version
   - Try software rendering mode:
   ```powershell
   ghostty --renderer=software
   ```

2. **DirectX Issues**
   - Run DirectX Diagnostic Tool: `dxdiag`
   - Ensure DirectX 11 is supported
   - Update graphics drivers

3. **Configuration Issues**
   ```powershell
   # Reset configuration
   Remove-Item "$env:APPDATA\ghostty\config" -Force
   
   # Validate configuration
   ghostty --validate-config
   ```

### Slow Performance

**Problem**: Ghostty feels sluggish or has poor frame rates.

**Diagnostic**:
```powershell
# Check performance metrics
ghostty --debug-renderer

# Monitor resource usage
Get-Counter "\Process(ghostty)\% Processor Time"
Get-Counter "\Process(ghostty)\Working Set"
```

**Solutions**:
1. **Graphics Settings**
   ```ini
   # In config file
   renderer = dx11
   fps-cap = 60
   vsync = true
   
   # Reduce visual effects
   background-opacity = 1.0
   background-blur-radius = 0
   ```

2. **Font Optimization**
   ```ini
   # Use system fonts for better performance
   font-family = "Consolas"
   font-size = 12
   
   # Disable font features if not needed
   font-features = -liga,-calt
   ```

3. **Memory Management**
   ```ini
   # Reduce atlas size if memory constrained
   atlas-size = 1024
   atlas-padding = 1
   ```

### High CPU Usage

**Problem**: Ghostty consumes excessive CPU resources.

**Solutions**:
1. **Limit Frame Rate**
   ```ini
   fps-cap = 30
   vsync = true
   ```

2. **Optimize I/O Thread**
   ```ini
   io-thread-priority = normal
   pty-buffer-size = 32768
   ```

3. **Check Background Processes**
   ```powershell
   # Identify CPU-intensive processes
   Get-Process | Sort-Object CPU -Descending | Select-Object -First 10
   ```

## Shell and PTY Issues

### Shell Won't Start

**Problem**: Terminal opens but shell doesn't start or shows errors.

**Diagnostic**:
```powershell
# Test shell manually
pwsh -NoProfile -NoLogo
cmd /k echo "Test"
wsl --exec bash -c "echo Test"
```

**Solutions**:
1. **PowerShell Issues**
   ```ini
   # Try different PowerShell versions
   shell = powershell     # PowerShell 7+
   shell = powershell5    # Windows PowerShell 5.1
   
   # Or specify full path
   command = ["C:\\Program Files\\PowerShell\\7\\pwsh.exe", "-NoLogo"]
   ```

2. **Command Prompt Issues**
   ```ini
   # Use full path if needed
   command = ["C:\\Windows\\System32\\cmd.exe"]
   ```

3. **WSL Issues**
   ```powershell
   # Check WSL status
   wsl --status
   wsl --list --verbose
   
   # Restart WSL if needed
   wsl --shutdown
   wsl
   ```

### ConPTY Errors

**Problem**: PTY creation fails or shows ConPTY-related errors.

**Solutions**:
1. **Check Windows Version**
   ```powershell
   # ConPTY requires Windows 10 1809+
   [System.Environment]::OSVersion.Version
   ```

2. **Enable Windows Features**
   ```powershell
   # Enable Windows Subsystem for Linux (if using WSL)
   Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Windows-Subsystem-Linux
   ```

3. **Registry Check**
   ```powershell
   # Verify ConPTY is available
   Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -Name CurrentBuild
   ```

### Process Termination Issues

**Problem**: Child processes don't terminate properly or become zombies.

**Solutions**:
1. **Force Process Cleanup**
   ```powershell
   # Kill orphaned processes
   Get-Process | Where-Object {$_.ProcessName -like "*ghostty*"} | Stop-Process -Force
   ```

2. **Configuration Adjustment**
   ```ini
   # Adjust process handling
   pty-cleanup-timeout = 5000
   process-termination-timeout = 3000
   ```

## Font and Rendering Issues

### Font Not Found

**Problem**: Specified font family is not available or not loading.

**Diagnostic**:
```powershell
# List installed fonts
Get-ChildItem "C:\Windows\Fonts" | Where-Object {$_.Name -like "*.ttf" -or $_.Name -like "*.otf"}

# Check font registration
Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts"
```

**Solutions**:
1. **Install Missing Fonts**
   - Download Cascadia Code from [GitHub](https://github.com/microsoft/cascadia-code/releases)
   - Install JetBrains Mono from [JetBrains](https://www.jetbrains.com/lp/mono/)

2. **Use System Fonts**
   ```ini
   # Fallback to system fonts
   font-family = "Consolas"
   font-family = "Courier New"
   ```

3. **Font Path Issues**
   ```ini
   # Use exact font name as shown in Windows Font Settings
   font-family = "Cascadia Code"  # Not "CascadiaCode"
   ```

### Rendering Artifacts

**Problem**: Text appears corrupted, blurry, or with visual artifacts.

**Solutions**:
1. **DPI Scaling Issues**
   ```ini
   # Adjust for high-DPI displays
   dpi-scale = auto
   font-size = 12
   
   # Or disable DPI scaling
   dpi-scale = 1.0
   ```

2. **ClearType Settings**
   ```powershell
   # Run ClearType tuner
   cttune
   ```

3. **Graphics Driver Update**
   - Update to latest graphics drivers
   - Try different rendering modes:
   ```ini
   renderer = dx11
   # renderer = software  # Fallback option
   ```

### Ligature Issues

**Problem**: Font ligatures not working or displaying incorrectly.

**Solutions**:
1. **Font Support Check**
   ```ini
   # Ensure font supports ligatures
   font-family = "Cascadia Code"
   font-features = +liga,+calt
   ```

2. **DirectWrite Issues**
   ```ini
   # Disable ligatures if problematic
   font-features = -liga,-calt
   ```

## Input and Keyboard Issues

### Keyboard Input Not Working

**Problem**: Key presses not registering or producing wrong characters.

**Diagnostic**:
```powershell
# Test keyboard in other applications
# Check Windows keyboard settings
Get-WinUserLanguageList
```

**Solutions**:
1. **Input Method Issues**
   - Switch to English (US) keyboard layout
   - Disable third-party input methods temporarily

2. **Key Mapping Problems**
   ```ini
   # Reset key bindings
   # Remove custom keybind entries and restart
   ```

3. **IME Conflicts**
   ```ini
   # Disable IME if not needed
   ime-support = false
   ```

### Special Keys Not Working

**Problem**: Function keys, arrow keys, or modifier combinations not working.

**Solutions**:
1. **Terminal Compatibility**
   ```ini
   # Ensure proper terminal type
   term = xterm-256color
   
   # Enable extended key sequences
   extended-keys = true
   ```

2. **Key Binding Conflicts**
   ```ini
   # Check for conflicting key bindings
   keybind = f1=show_help
   keybind = f11=toggle_fullscreen
   ```

### Mouse Issues

**Problem**: Mouse clicks, scrolling, or selection not working properly.

**Solutions**:
1. **Mouse Mode Configuration**
   ```ini
   # Adjust mouse settings
   mouse-hide-while-typing = true
   mouse-shift-capture = true
   click-repeat-interval = 500
   ```

2. **Selection Problems**
   ```ini
   # Fix selection behavior
   copy-on-select = false
   selection-foreground = #ffffff
   selection-background = #264f78
   ```

## Network and WSL Issues

### WSL Connection Problems

**Problem**: Cannot connect to or start WSL distributions.

**Diagnostic**:
```powershell
# Check WSL installation
wsl --status
wsl --list --verbose

# Test WSL manually
wsl --exec echo "Test"
```

**Solutions**:
1. **WSL Service Issues**
   ```powershell
   # Restart WSL
   wsl --shutdown
   Start-Sleep 5
   wsl
   ```

2. **Network Configuration**
   ```powershell
   # Reset WSL network
   wsl --shutdown
   netsh winsock reset
   netsh int ip reset
   ```

3. **Distribution Problems**
   ```powershell
   # Repair distribution
   wsl --unregister Ubuntu
   wsl --install -d Ubuntu
   ```

### File System Access Issues

**Problem**: Cannot access Windows files from WSL or vice versa.

**Solutions**:
1. **Mount Issues**
   ```bash
   # In WSL - remount Windows drives
   sudo umount /mnt/c
   sudo mount -t drvfs C: /mnt/c -o metadata
   ```

2. **Permission Problems**
   ```bash
   # Fix file permissions
   sudo chmod 755 /mnt/c/path/to/file
   ```

3. **Path Conversion**
   ```ini
   # Enable automatic path conversion
   wsl-path-conversion = true
   ```

## Configuration Issues

### Config File Not Loading

**Problem**: Configuration changes not taking effect.

**Diagnostic**:
```powershell
# Check config file location
echo $env:APPDATA\ghostty\config

# Validate configuration
ghostty --validate-config

# Show current configuration
ghostty --show-config
```

**Solutions**:
1. **File Location Issues**
   ```powershell
   # Ensure config is in correct location
   New-Item -Path "$env:APPDATA\ghostty" -ItemType Directory -Force
   ```

2. **Syntax Errors**
   ```ini
   # Check for common syntax issues
   # - No quotes around simple values
   # - Proper key=value format
   # - No trailing spaces
   ```

3. **Encoding Issues**
   ```powershell
   # Save config file as UTF-8 without BOM
   # Use notepad++ or VS Code to check encoding
   ```

### Environment Variables Not Working

**Problem**: Environment variables not expanding or not available in shell.

**Solutions**:
1. **Variable Expansion**
   ```ini
   # Use Windows environment variable syntax
   working-directory = %USERPROFILE%\Projects
   
   # Not Unix syntax
   # working-directory = $HOME/Projects  # Wrong on Windows
   ```

2. **Custom Environment Variables**
   ```ini
   # Set custom variables for shell
   env = EDITOR=code
   env = GHOSTTY_TERM=true
   ```

## Crash Reporting

### Automatic Crash Dumps

Ghostty automatically generates crash dumps when it encounters an unhandled exception.

**Crash Dump Location**:
```powershell
# Crash dumps are stored in:
$env:LOCALAPPDATA\ghostty\crashes\

# List recent crash dumps
Get-ChildItem "$env:LOCALAPPDATA\ghostty\crashes" | Sort-Object LastWriteTime -Descending
```

**Crash Dump Contents**:
- `.dmp` file: Minidump for debugging
- `.txt` file: System information and exception details

**Analyzing Crash Dumps**:
```powershell
# View crash information
Get-Content "$env:LOCALAPPDATA\ghostty\crashes\ghostty_crash_*.txt"

# Crash dumps can be analyzed with:
# - Visual Studio Debugger
# - WinDbg (Windows Debugger)
# - Include in bug reports for developer analysis
```

### Error Dialogs

When Ghostty encounters a critical error, it displays a native Windows dialog with:
- Error description
- Log file location
- Crash dump location
- Option to open the log directory

## Logging and Debugging

### Enable Debug Logging

```ini
# Add to config file
log-level = debug
log-file = %APPDATA%\ghostty\debug.log

# Enable specific debug categories
debug-renderer = true
debug-font-backend = true
debug-input = true
debug-pty = true
```

### Log File Locations

```powershell
# Application logs
$env:LOCALAPPDATA\ghostty\logs\

# View recent logs
Get-Content "$env:LOCALAPPDATA\ghostty\logs\ghostty.log" -Tail 50

# Search logs for errors
Select-String -Path "$env:LOCALAPPDATA\ghostty\logs\*.log" -Pattern "ERROR|FATAL"
```

### Collect System Information

```powershell
# System information script
$info = @{
    "Windows Version" = (Get-WmiObject Win32_OperatingSystem).Caption
    "Build Number" = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion").CurrentBuild
    "DirectX Version" = (Get-WmiObject Win32_VideoController).DriverVersion
    "Ghostty Version" = & ghostty --version
    "PowerShell Version" = $PSVersionTable.PSVersion
    "WSL Status" = wsl --status 2>$null
}

$info | ConvertTo-Json | Out-File "$env:TEMP\ghostty-sysinfo.json"
Write-Host "System info saved to: $env:TEMP\ghostty-sysinfo.json"
```

### Performance Profiling

```powershell
# Monitor Ghostty performance
$process = Get-Process ghostty -ErrorAction SilentlyContinue
if ($process) {
    while ($true) {
        $cpu = $process.CPU
        $memory = [math]::Round($process.WorkingSet64 / 1MB, 2)
        Write-Host "CPU: $cpu, Memory: ${memory}MB"
        Start-Sleep 1
    }
}
```

## Getting Help

### Before Reporting Issues

1. **Check Existing Issues**
   - Search [GitHub Issues](https://github.com/ghostty-org/ghostty/issues)
   - Check [Discussions](https://github.com/ghostty-org/ghostty/discussions)

2. **Gather Information**
   - Ghostty version: `ghostty --version`
   - Windows version: `winver`
   - Configuration file contents
   - Error messages and logs
   - Steps to reproduce

3. **Try Minimal Configuration**
   ```ini
   # Test with minimal config
   font-family = "Consolas"
   font-size = 12
   shell = cmd
   ```

### Reporting Bugs

Include the following information:

1. **System Information**
   - Windows version and build number
   - Hardware specifications (CPU, GPU, RAM)
   - Ghostty version

2. **Configuration**
   - Full configuration file contents
   - Any custom themes or modifications

3. **Error Details**
   - Exact error messages
   - Debug logs (if available)
   - Screenshots or videos of the issue

4. **Reproduction Steps**
   - Minimal steps to reproduce the issue
   - Expected vs. actual behavior

### Community Support

- **Discord**: Join the [Ghostty Discord](https://discord.gg/ghostty)
- **GitHub Discussions**: [Ask questions](https://github.com/ghostty-org/ghostty/discussions)
- **Reddit**: r/ghostty community

## Quick Fixes Checklist

When Ghostty isn't working properly, try these quick fixes:

- [ ] Restart Ghostty
- [ ] Update graphics drivers
- [ ] Check Windows updates
- [ ] Validate configuration: `ghostty --validate-config`
- [ ] Try minimal configuration
- [ ] Run as Administrator
- [ ] Disable antivirus temporarily
- [ ] Check available disk space
- [ ] Restart Windows
- [ ] Reinstall Ghostty

If none of these resolve the issue, proceed with the detailed troubleshooting steps above.