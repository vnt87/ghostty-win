# Ghostty Windows Installer Features

This document describes the features available in the Ghostty Windows installer.

## Installation Features

The installer provides several optional features that can be selected during installation:

### Main Application (Required)

The core Ghostty terminal application, including:

- **Ghostty executable** - The main terminal application
- **Themes and color schemes** - Pre-configured color themes
- **Shell integration scripts** - Integration for Bash, Fish, Zsh, and PowerShell
- **Start Menu shortcuts** - Shortcuts to launch Ghostty and access documentation
- **Desktop shortcut** (optional sub-feature) - Quick access from desktop

### Add to PATH (Optional)

Adds the Ghostty installation directory to the system PATH environment variable, allowing you to run `ghostty` from any command prompt or PowerShell window.

**Benefits:**
- Launch Ghostty from any terminal with `ghostty` command
- Integrate with other tools and scripts
- Access Ghostty CLI features from anywhere

**Note:** Requires administrator privileges and applies system-wide.

### File Associations (Optional)

Registers `.ghostty` file extension with Ghostty, allowing you to:

- Double-click `.ghostty` configuration files to open them in Ghostty
- Right-click `.ghostty` files for "Open with Ghostty" option
- Set Ghostty as the default application for configuration files

**Benefits:**
- Quick access to configuration files
- Seamless integration with Windows Explorer
- Registered in Windows "Open With" menu

## Start Menu Shortcuts

The installer creates the following shortcuts in the Start Menu under "Ghostty":

1. **Ghostty** - Launch the terminal application
2. **Uninstall Ghostty** - Remove Ghostty from your system
3. **Ghostty Documentation** - Open online documentation

## Desktop Shortcut

An optional desktop shortcut can be installed for quick access to Ghostty. This is a sub-feature of the Main Application and can be deselected during installation.

## Registry Entries

The installer creates registry entries for:

### Application Information
- Installation path and version
- Binary location
- Installation date

### Add/Remove Programs
- Display name, version, and publisher
- Uninstall strings (standard and quiet)
- Help links and update information
- Estimated size and installation source

### File Associations (if enabled)
- `.ghostty` file extension registration
- Application capabilities for Windows 10+
- Registered application entry

## Uninstallation

The installer provides a complete uninstaller that:

1. **Removes all installed files** - Executable, themes, scripts, documentation
2. **Cleans up registry entries** - Application info, file associations, PATH entries
3. **Removes shortcuts** - Start Menu and desktop shortcuts
4. **Removes empty directories** - Installation folder (if empty)

### Uninstall Methods

**Via Settings:**
1. Open Settings → Apps → Apps & features
2. Search for "Ghostty"
3. Click Uninstall

**Via Start Menu:**
1. Open Start Menu
2. Navigate to Ghostty folder
3. Click "Uninstall Ghostty"

**Via Command Line:**
```powershell
# Standard uninstall
msiexec /x ghostty-1.3.0-x64.msi

# Silent uninstall
msiexec /x ghostty-1.3.0-x64.msi /quiet
```

### What Gets Removed

- All files in the installation directory
- Start Menu shortcuts
- Desktop shortcut (if installed)
- Registry entries for application info
- PATH environment variable entry (if added)
- File associations (if registered)

### What Gets Preserved

The uninstaller does NOT remove:
- User configuration files in `%APPDATA%\ghostty`
- User data and settings
- Custom themes or scripts added by the user

This allows you to reinstall Ghostty without losing your configuration.

## Silent Installation

The installer supports silent installation for automated deployments:

### Install All Features
```powershell
msiexec /i ghostty-1.3.0-x64.msi /quiet /qn
```

### Install Without Optional Features
```powershell
# Main application only
msiexec /i ghostty-1.3.0-x64.msi /quiet ADDLOCAL=MainApplication

# With PATH, without file associations
msiexec /i ghostty-1.3.0-x64.msi /quiet ADDLOCAL=MainApplication,PathRegistration
```

### Install with Logging
```powershell
msiexec /i ghostty-1.3.0-x64.msi /l*v install.log
```

## Launch After Install

The installer includes an optional checkbox on the final screen to launch Ghostty immediately after installation completes.

## Upgrade Behavior

When installing a newer version of Ghostty:

1. **Automatic upgrade** - The installer detects existing installations
2. **Preserves settings** - User configuration and data are maintained
3. **Updates files** - Only application files are replaced
4. **Keeps features** - Previously selected features remain selected

**Note:** Downgrading to an older version is blocked with an error message.

## System Requirements

- **Operating System:** Windows 10 version 1809 or later, Windows 11
- **Architecture:** x64 (64-bit)
- **Privileges:** Administrator rights required for:
  - Installing to Program Files
  - Adding to system PATH
  - Registering file associations
  - Creating system-wide registry entries

## Troubleshooting

### Installation Fails

**Check prerequisites:**
- Ensure you have administrator privileges
- Verify Windows version (10 1809+ or 11)
- Check available disk space (at least 200 MB)

**View installation log:**
```powershell
msiexec /i ghostty-1.3.0-x64.msi /l*v install.log
```

### PATH Not Working

After installation with PATH registration:
1. Close and reopen any command prompts or PowerShell windows
2. Verify PATH entry: `echo $env:PATH` (PowerShell) or `echo %PATH%` (CMD)
3. Try running: `ghostty --version`

### File Associations Not Working

1. Right-click a `.ghostty` file
2. Select "Open with" → "Choose another app"
3. Select Ghostty from the list
4. Check "Always use this app"

### Uninstall Leaves Files

The uninstaller only removes files it installed. If you added custom files to the installation directory, remove them manually:

```powershell
Remove-Item -Recurse "C:\Program Files\Ghostty"
```

## Advanced Configuration

### Custom Installation Directory

During installation, you can change the installation directory from the default `C:\Program Files\Ghostty` to any location.

**Note:** Installing outside Program Files may not require administrator privileges but could affect some features.

### Feature Selection

Use the "Custom" installation type to select which features to install:

1. Run the installer
2. Select "Custom" installation type
3. Click on feature names to toggle installation
4. Features with a red X will not be installed
5. Features with a hard drive icon will be installed

### Command-Line Feature Selection

```powershell
# Install specific features
msiexec /i ghostty-1.3.0-x64.msi ADDLOCAL=MainApplication,PathRegistration

# Install all except file associations
msiexec /i ghostty-1.3.0-x64.msi REMOVE=FileAssociations
```

## Security

The installer:
- Does not require internet connectivity
- Does not collect or transmit user data
- Does not modify system files outside the installation directory
- Does not install background services or startup items
- Can be verified with digital signature (when signed)

## Support

For issues with the installer:
- Report bugs: https://github.com/ghostty-org/ghostty/issues
- Documentation: https://ghostty.org/docs
- Community: https://github.com/ghostty-org/ghostty/discussions
