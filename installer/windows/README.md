# Ghostty Windows Installer

This directory contains the WiX Toolset project for building the Ghostty Windows installer (MSI).

## Prerequisites

### WiX Toolset

Install WiX Toolset v4 or later:

```powershell
# Using .NET tool (recommended)
dotnet tool install --global wix

# Or download from https://wixtoolset.org/
```

### Build Ghostty

Before building the installer, you must build Ghostty:

```powershell
# From the repository root
zig build
```

This will create the necessary files in `zig-out/`.

## Building the Installer

### Quick Build

```powershell
# From the installer/windows directory
.\build.ps1
```

### Custom Build

```powershell
# Specify custom source directory
.\build.ps1 -SourceDir "C:\path\to\ghostty\zig-out"

# Specify custom version
.\build.ps1 -Version "1.3.0"

# Clean build
.\build.ps1 -Clean

# All options
.\build.ps1 -SourceDir "..\..\zig-out" -Version "1.3.0" -OutputDir ".\output" -Clean
```

### Manual Build

```powershell
# Compile and link in one step
wix build -arch x64 -d SourceDir=..\..\zig-out -d ProductVersion=1.3.0 -out output\ghostty-1.3.0-x64.msi ghostty.wxs
```

## Installer Features

The installer includes the following features:

### Main Application (Required)
- Ghostty executable
- Themes and color schemes
- Shell integration scripts (Bash, Fish, Zsh, PowerShell)
- Start Menu shortcuts (Launch, Uninstall, Documentation)
- Desktop shortcut (optional sub-feature)
- Complete uninstaller with registry cleanup

### PATH Registration (Optional)
- Adds Ghostty to the system PATH
- Allows running `ghostty` from any command prompt
- Automatically removed on uninstall

### File Associations (Optional)
- Associates `.ghostty` files with Ghostty
- Allows double-clicking config files to open in Ghostty
- Registers with Windows "Open With" menu
- Integrates with Windows 10+ application capabilities

For detailed information about installer features, see [FEATURES.md](FEATURES.md).

## Installer Structure

```
installer/windows/
├── ghostty.wxs          # Main WiX source file
├── build.ps1            # Build script
├── README.md            # This file
├── ghostty.ico          # Application icon (to be added)
└── output/              # Build output directory
    └── ghostty-*.msi    # Generated installer
```

## Installation

### End Users

Double-click the MSI file or run:

```powershell
msiexec /i ghostty-1.3.0-x64.msi
```

### Silent Installation

```powershell
# Install silently with all features
msiexec /i ghostty-1.3.0-x64.msi /quiet /qn

# Install without PATH registration
msiexec /i ghostty-1.3.0-x64.msi /quiet ADDLOCAL=MainApplication

# Install with PATH but without file associations
msiexec /i ghostty-1.3.0-x64.msi /quiet ADDLOCAL=MainApplication,PathRegistration
```

### Installation Logs

```powershell
# Install with detailed logging
msiexec /i ghostty-1.3.0-x64.msi /l*v install.log
```

## Uninstallation

The installer provides a complete uninstaller that removes all installed files, registry entries, and shortcuts.

### Via Settings
1. Open Settings → Apps → Apps & features
2. Search for "Ghostty"
3. Click Uninstall

### Via Start Menu
1. Open Start Menu
2. Navigate to Ghostty folder
3. Click "Uninstall Ghostty"

### Via Command Line

```powershell
# Using MSI file
msiexec /x ghostty-1.3.0-x64.msi

# Using product code (from registry)
msiexec /x {ProductCode}

# Silent uninstall
msiexec /x ghostty-1.3.0-x64.msi /quiet
```

### What Gets Removed

- All installed files and directories
- Start Menu and desktop shortcuts
- Registry entries (application info, file associations, PATH)
- Empty installation directories

### What Gets Preserved

- User configuration in `%APPDATA%\ghostty`
- User data and custom settings

This allows reinstallation without losing your configuration.

## Customization

### Changing the Icon

Replace `ghostty.ico` with your custom icon file (must be in ICO format).

### Modifying Installation Directory

Edit `ghostty.wxs` and change the `INSTALLFOLDER` directory name:

```xml
<Directory Id="INSTALLFOLDER" Name="Ghostty">
```

### Adding Additional Files

Add new `<File>` elements to the appropriate `<Component>`:

```xml
<Component Id="MyComponent" Guid="NEW-GUID-HERE">
  <File Source="$(var.SourceDir)\myfile.dll" />
</Component>
```

### Changing Upgrade Code

⚠️ **Warning**: Only change the `UpgradeCode` if you want to prevent automatic upgrades from previous versions.

```xml
<?define UpgradeCode="YOUR-NEW-GUID-HERE" ?>
```

## Troubleshooting

### WiX Not Found

```powershell
# Verify WiX installation
wix --version

# Reinstall if needed
dotnet tool uninstall --global wix
dotnet tool install --global wix

# Restart PowerShell to refresh PATH
```

### Source Files Not Found

Ensure Ghostty is built before running the installer build:

```powershell
# From repository root
zig build

# Verify output
ls zig-out\bin\ghostty.exe
```

### ICE Validation Errors

WiX runs Internal Consistency Evaluators (ICE) to validate the installer. Common issues:

- **ICE03**: Invalid string substitution
- **ICE38**: Component has no files
- **ICE61**: Upgrade code conflicts

To suppress specific ICE errors:

```powershell
wix build -sice:ICE61 ghostty.wxs
```

### Permission Errors

The installer requires administrator privileges to:
- Install to Program Files
- Modify system PATH
- Register file associations

Run the installer as Administrator or use per-user installation.

## CI/CD Integration

### GitHub Actions

```yaml
- name: Install WiX
  run: dotnet tool install --global wix

- name: Build Ghostty
  run: zig build

- name: Build Installer
  run: |
    cd installer/windows
    .\build.ps1 -Version ${{ github.ref_name }}

- name: Upload Installer
  uses: actions/upload-artifact@v3
  with:
    name: ghostty-installer
    path: installer/windows/output/*.msi
```

### Signing the Installer

For production releases, sign the MSI with a code signing certificate:

```powershell
# Sign with certificate
signtool sign /f certificate.pfx /p password /t http://timestamp.digicert.com ghostty-1.3.0-x64.msi

# Verify signature
signtool verify /pa ghostty-1.3.0-x64.msi
```

## Testing

### Test Installation

```powershell
# Install to test
msiexec /i output\ghostty-1.3.0-x64.msi /l*v install-test.log

# Verify installation
Test-Path "C:\Program Files\Ghostty\bin\ghostty.exe"

# Test running
& "C:\Program Files\Ghostty\bin\ghostty.exe" --version

# Uninstall
msiexec /x output\ghostty-1.3.0-x64.msi /quiet
```

### Validate MSI

```powershell
# Use Windows SDK tools
msiinfo.exe output\ghostty-1.3.0-x64.msi

# Or use WiX tools
wix msi validate output\ghostty-1.3.0-x64.msi
```

## Resources

- [WiX Toolset Documentation](https://wixtoolset.org/docs/)
- [WiX Tutorial](https://www.firegiant.com/wix/tutorial/)
- [MSI Reference](https://docs.microsoft.com/en-us/windows/win32/msi/windows-installer-portal)
- [Windows Installer Best Practices](https://docs.microsoft.com/en-us/windows/win32/msi/windows-installer-best-practices)

## License

This installer configuration is part of the Ghostty project and follows the same license.
