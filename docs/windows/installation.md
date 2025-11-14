# Windows Installation Guide

This guide covers installing Ghostty on Windows systems.

## System Requirements

### Minimum Requirements
- Windows 10 version 1809 (October 2018 Update) or later
- 64-bit processor (x64 or ARM64)
- 2 GB RAM
- DirectX 11 compatible graphics card
- 50 MB available disk space

### Recommended Requirements
- Windows 11 (latest version)
- 8 GB RAM or more
- Dedicated graphics card with DirectX 11 support
- 100 MB available disk space
- PowerShell 7.x installed

## Installation Methods

### Method 1: Windows Installer (Recommended)

1. **Download the Installer**
   - Visit the [Ghostty releases page](https://github.com/ghostty-org/ghostty/releases)
   - Download the latest `ghostty-windows-x64.msi` file
   - For ARM64 systems, download `ghostty-windows-arm64.msi`

2. **Run the Installer**
   - Double-click the downloaded `.msi` file
   - If Windows SmartScreen appears, click "More info" then "Run anyway"
   - Follow the installation wizard:
     - Accept the license agreement
     - Choose installation directory (default: `C:\Program Files\Ghostty`)
     - Select optional components:
       - ☑️ Create desktop shortcut
       - ☑️ Add to Start Menu
       - ☐ Add to PATH (optional, for command-line access)
       - ☐ Register file associations (optional)
   - Click "Install" and wait for completion

3. **Launch Ghostty**
   - Use the desktop shortcut, or
   - Search for "Ghostty" in the Start Menu, or
   - Run `ghostty` from Command Prompt/PowerShell (if added to PATH)

### Method 2: Portable Installation

1. **Download the Portable Archive**
   - Download `ghostty-windows-x64-portable.zip` from the releases page
   - For ARM64 systems, download `ghostty-windows-arm64-portable.zip`

2. **Extract and Run**
   - Extract the archive to your preferred location (e.g., `C:\Tools\Ghostty`)
   - Run `ghostty.exe` from the extracted folder
   - Optionally, create shortcuts or add the folder to your PATH

### Method 3: Package Managers

#### Chocolatey
```powershell
# Install Chocolatey if not already installed
# See https://chocolatey.org/install

# Install Ghostty
choco install ghostty
```

#### Scoop
```powershell
# Install Scoop if not already installed
# See https://scoop.sh/

# Add the extras bucket
scoop bucket add extras

# Install Ghostty
scoop install ghostty
```

#### winget (Windows Package Manager)
```powershell
# Install using winget (Windows 10 1709+ or Windows 11)
winget install ghostty
```

## Post-Installation Setup

### 1. Initial Configuration

On first launch, Ghostty will:
- Create a configuration directory at `%APPDATA%\ghostty`
- Generate a default configuration file
- Detect available shells and fonts

### 2. Shell Configuration

Ghostty will automatically detect and configure available shells:

**PowerShell 7.x** (Recommended)
- If installed, Ghostty will use PowerShell 7 as the default shell
- Download from [GitHub](https://github.com/PowerShell/PowerShell/releases) if not installed

**Windows PowerShell 5.1**
- Built into Windows, used as fallback if PowerShell 7 is not available

**Command Prompt (cmd.exe)**
- Available as an alternative shell option

**WSL (Windows Subsystem for Linux)**
- Automatically detected if WSL is installed
- See [WSL Integration Guide](wsl.md) for detailed setup

### 3. Font Configuration

Ghostty will automatically detect and use the best available monospace font:

1. **Cascadia Code** (Recommended) - Download from [GitHub](https://github.com/microsoft/cascadia-code/releases)
2. **Consolas** - Built into Windows
3. **Courier New** - Fallback option

### 4. Windows Terminal Integration (Optional)

To add Ghostty as a profile in Windows Terminal:

1. Open Windows Terminal
2. Go to Settings (Ctrl+,)
3. Click "Add a new profile" → "New empty profile"
4. Configure the profile:
   - **Name**: Ghostty
   - **Command line**: `C:\Program Files\Ghostty\ghostty.exe`
   - **Starting directory**: `%USERPROFILE%`
   - **Icon**: `C:\Program Files\Ghostty\ghostty.ico`

## Verification

To verify your installation:

1. **Check Version**
   ```powershell
   ghostty --version
   ```

2. **Test Basic Functionality**
   - Launch Ghostty
   - Type some text and verify it displays correctly
   - Try resizing the window
   - Test copy/paste (Ctrl+C, Ctrl+V)

3. **Test Shell Integration**
   ```powershell
   # In Ghostty terminal
   echo $env:TERM
   # Should output: xterm-256color or similar
   ```

## Updating Ghostty

### Automatic Updates
- Ghostty will check for updates on startup (if enabled in settings)
- You'll be notified when updates are available

### Manual Updates
1. Download the latest installer from the releases page
2. Run the new installer (it will upgrade the existing installation)
3. Restart Ghostty to use the new version

### Package Manager Updates
```powershell
# Chocolatey
choco upgrade ghostty

# Scoop
scoop update ghostty

# winget
winget upgrade ghostty
```

## Uninstallation

### Windows Installer
1. Go to Settings → Apps → Apps & features
2. Search for "Ghostty"
3. Click "Uninstall" and follow the prompts

### Portable Installation
1. Delete the Ghostty folder
2. Remove any shortcuts you created
3. Optionally delete the configuration folder at `%APPDATA%\ghostty`

### Package Managers
```powershell
# Chocolatey
choco uninstall ghostty

# Scoop
scoop uninstall ghostty

# winget
winget uninstall ghostty
```

## Troubleshooting

If you encounter issues during installation:

1. **Installer Won't Run**
   - Ensure you're running as Administrator
   - Temporarily disable antivirus software
   - Check Windows Event Viewer for error details

2. **Missing Dependencies**
   - Install Visual C++ Redistributable 2019 or later
   - Update Windows to the latest version
   - Install DirectX 11 runtime

3. **Permission Errors**
   - Run installer as Administrator
   - Check that the installation directory is writable

For more troubleshooting help, see the [Troubleshooting Guide](troubleshooting.md).

## Next Steps

- [Configure Ghostty](configuration.md) for your preferences
- [Set up WSL integration](wsl.md) if you use Linux tools
- [Migrate from another terminal](migration/) if switching from Windows Terminal or ConEmu