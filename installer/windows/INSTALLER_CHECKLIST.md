# Ghostty Windows Installer - Implementation Checklist

This document tracks the implementation status of installer features for task 18.2.

## ✅ Completed Features

### Start Menu Shortcuts
- [x] Main application shortcut (Ghostty)
- [x] Uninstall shortcut
- [x] Documentation shortcut (links to ghostty.org/docs)
- [x] Proper cleanup on uninstall

### PATH Registration
- [x] Optional feature to add Ghostty to system PATH
- [x] Registry tracking of PATH registration
- [x] Automatic removal on uninstall
- [x] System-wide PATH modification

### File Associations
- [x] `.ghostty` file extension registration
- [x] ProgId definition (Ghostty.ConfigFile)
- [x] Multiple verbs (Open, Edit)
- [x] Application capabilities for Windows 10+
- [x] Registered application entry
- [x] Integration with "Open With" menu
- [x] Cleanup on uninstall

### Uninstaller
- [x] Complete file removal
- [x] Registry cleanup (HKLM and HKCU)
- [x] Shortcut removal (Start Menu and Desktop)
- [x] Empty directory removal
- [x] PATH entry removal
- [x] File association cleanup
- [x] Multiple uninstall methods (Settings, Start Menu, Command Line)

### Add/Remove Programs Integration
- [x] Display name and version
- [x] Publisher information
- [x] Installation location
- [x] Display icon
- [x] Uninstall strings (standard and quiet)
- [x] Help links (GitHub, website, updates)
- [x] Comments and contact information
- [x] Estimated size
- [x] NoModify and NoRepair flags

### Additional Features
- [x] Desktop shortcut (optional sub-feature)
- [x] Launch application after install (optional checkbox)
- [x] Feature tree UI for custom installation
- [x] Upgrade support with version checking
- [x] Silent installation support
- [x] Installation logging support

## 📋 Implementation Details

### Registry Keys Created

**Application Info (HKLM\Software\Ghostty):**
- InstallPath
- Version
- InstallDate
- BinPath

**Environment (HKLM\Software\Ghostty\Environment):**
- path_registered
- path_value

**File Associations (HKLM\Software\Ghostty\FileAssociations):**
- registered

**Capabilities (HKLM\Software\Ghostty\Capabilities):**
- ApplicationDescription
- ApplicationName
- FileAssociations\.ghostty

**Uninstall Info (HKLM\Software\Microsoft\Windows\CurrentVersion\Uninstall\Ghostty):**
- DisplayName
- DisplayVersion
- Publisher
- InstallLocation
- DisplayIcon
- UninstallString
- QuietUninstallString
- NoModify
- NoRepair
- EstimatedSize
- HelpLink
- URLInfoAbout
- URLUpdateInfo
- Comments
- Contact
- InstallSource

**Registered Applications:**
- HKLM\Software\RegisteredApplications\Ghostty

### Components

1. **GhosttyExecutable** - Main executable with Start Menu shortcut
2. **ApplicationShortcut** - Additional Start Menu shortcuts (Uninstall, Docs)
3. **DesktopShortcut** - Optional desktop shortcut
4. **RegistryEntries** - Application and uninstall registry entries
5. **PathEnvironment** - System PATH modification
6. **FileAssociationComponent** - File extension registration
7. **UninstallCleanup** - Cleanup markers and folder removal
8. **ThemeComponents** - Theme files
9. **ShellIntegrationComponents** - Shell integration scripts

### Features

1. **MainApplication** (Level 1, Required)
   - All core components
   - Sub-feature: DesktopShortcutFeature (Level 1, Optional)

2. **PathRegistration** (Level 1, Optional)
   - System PATH modification

3. **FileAssociations** (Level 2, Optional)
   - File extension registration

## 🧪 Testing Checklist

### Installation Testing
- [ ] Install with all features
- [ ] Install without PATH registration
- [ ] Install without file associations
- [ ] Install without desktop shortcut
- [ ] Custom installation directory
- [ ] Silent installation
- [ ] Installation with logging

### Feature Verification
- [ ] Start Menu shortcuts created
- [ ] Desktop shortcut created (if selected)
- [ ] PATH contains Ghostty bin directory (if selected)
- [ ] `.ghostty` files open with Ghostty (if selected)
- [ ] Registry entries created correctly
- [ ] Application appears in Add/Remove Programs

### Uninstallation Testing
- [ ] Uninstall via Settings
- [ ] Uninstall via Start Menu shortcut
- [ ] Uninstall via command line
- [ ] Silent uninstall
- [ ] All files removed
- [ ] All registry entries removed
- [ ] All shortcuts removed
- [ ] PATH entry removed (if was added)
- [ ] File associations removed (if were registered)
- [ ] User config preserved in %APPDATA%

### Upgrade Testing
- [ ] Upgrade from previous version
- [ ] Features preserved during upgrade
- [ ] Settings preserved during upgrade
- [ ] Downgrade blocked with error

### Edge Cases
- [ ] Install without admin privileges (should fail gracefully)
- [ ] Install with insufficient disk space
- [ ] Install over existing installation
- [ ] Uninstall with Ghostty running
- [ ] Multiple installations (different versions)

## 📝 Usage Examples

### Standard Installation
```powershell
msiexec /i ghostty-1.3.0-x64.msi
```

### Silent Installation (All Features)
```powershell
msiexec /i ghostty-1.3.0-x64.msi /quiet /qn
```

### Silent Installation (Minimal)
```powershell
msiexec /i ghostty-1.3.0-x64.msi /quiet ADDLOCAL=MainApplication
```

### Silent Installation (With PATH)
```powershell
msiexec /i ghostty-1.3.0-x64.msi /quiet ADDLOCAL=MainApplication,PathRegistration
```

### Installation with Logging
```powershell
msiexec /i ghostty-1.3.0-x64.msi /l*v install.log
```

### Silent Uninstallation
```powershell
msiexec /x ghostty-1.3.0-x64.msi /quiet
```

## 🔧 Build Commands

### Standard Build
```powershell
.\build.ps1
```

### Clean Build
```powershell
.\build.ps1 -Clean
```

### Custom Version
```powershell
.\build.ps1 -Version "1.4.0"
```

### Custom Source Directory
```powershell
.\build.ps1 -SourceDir "C:\path\to\zig-out"
```

## 📚 Documentation

- [README.md](README.md) - Main installer documentation
- [FEATURES.md](FEATURES.md) - Detailed feature descriptions
- [ghostty.wxs](ghostty.wxs) - WiX source file
- [build.ps1](build.ps1) - Build script

## 🎯 Requirements Satisfied

This implementation satisfies the following requirements from the Windows Support spec:

- **Requirement 10.1**: Produce Windows installer package (MSI)
- **Requirement 10.2**: Register in Windows Programs and Features
- **Requirement 10.3**: Create Start Menu shortcuts
- **Requirement 10.4**: Optional PATH registration
- **Requirement 10.6**: Create uninstaller with proper cleanup

Additional features implemented:
- File associations for `.ghostty` files
- Desktop shortcut option
- Launch after install option
- Complete registry cleanup
- Silent installation support
- Upgrade support

## ✨ Next Steps (Task 18.3 & 18.4)

The following features are planned for future tasks:

### Task 18.3 - Windows Terminal Integration
- [ ] Register Ghostty in Windows Terminal profiles
- [ ] Add Ghostty as terminal provider option
- [ ] Provide default profile configuration

### Task 18.4 - Installer Build Pipeline
- [ ] Add installer build step to CI
- [ ] Generate signed installer packages
- [ ] Upload installer artifacts for releases
