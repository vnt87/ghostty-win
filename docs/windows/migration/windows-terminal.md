# Migrating from Windows Terminal

This guide helps you migrate from Microsoft's Windows Terminal to Ghostty while preserving your settings, themes, and workflow.

## Overview

Windows Terminal is Microsoft's modern terminal emulator with excellent features like GPU acceleration, tabs, and extensive customization. Ghostty provides similar capabilities with enhanced performance and cross-platform consistency.

**Migration Complexity**: Medium
**Estimated Time**: 30-60 minutes
**Automation Available**: Yes (PowerShell scripts provided)

## Configuration Location

Windows Terminal stores its configuration in:
- **Settings File**: `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`
- **Fragments**: `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\fragments\`

## Feature Mapping

| Windows Terminal Feature | Ghostty Equivalent | Notes |
|-------------------------|-------------------|-------|
| Profiles | Shell configurations | Similar concept, different syntax |
| Color Schemes | Themes/Palettes | Direct color mapping possible |
| Key Bindings | Key bindings | Most shortcuts can be mapped |
| Background Images | Not supported | Use solid colors or transparency |
| Acrylic/Transparency | Background opacity | Similar visual effect |
| Tabs | Tabs | Full support |
| Panes/Splits | Splits | Full support |
| Shell Integration | Shell integration | Enhanced in Ghostty |
| Font Settings | Font configuration | More granular control |
| Startup Actions | Configuration | Different approach |

## Pre-Migration Checklist

1. **Backup Windows Terminal Settings**
   ```powershell
   $wtSettings = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
   Copy-Item $wtSettings "wt-settings-backup.json"
   ```

2. **Document Current Workflow**
   - Note frequently used profiles
   - List custom key bindings
   - Identify favorite color schemes
   - Document any custom startup actions

3. **Install Ghostty**
   Follow the [Installation Guide](../installation.md)

## Manual Migration Process

### Step 1: Export Windows Terminal Settings

```powershell
# Read Windows Terminal settings
$wtSettings = Get-Content "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" | ConvertFrom-Json

# Display current profiles
$wtSettings.profiles.list | Select-Object name, commandline, startingDirectory
```

### Step 2: Convert Basic Settings

**Windows Terminal:**
```json
{
    "defaultProfile": "{574e775e-4f2a-5b96-ac1e-a2962a402336}",
    "copyOnSelect": false,
    "copyFormatting": "none",
    "wordDelimiters": " ./\\()\"'-:,.;<>~!@#$%^&*|+=[]{}~?\u2502"
}
```

**Ghostty Equivalent:**
```ini
# Default shell (map from defaultProfile GUID)
shell = powershell

# Copy behavior
copy-on-select = false
copy-formatting = none

# Word delimiters
word-delimiters = " ./\\()\"'-:,.;<>~!@#$%^&*|+=[]{}~?\u2502"
```

### Step 3: Convert Profiles

**Windows Terminal Profile:**
```json
{
    "name": "PowerShell",
    "commandline": "pwsh.exe",
    "startingDirectory": "%USERPROFILE%",
    "fontFace": "Cascadia Code",
    "fontSize": 12,
    "colorScheme": "Campbell"
}
```

**Ghostty Configuration:**
```ini
# PowerShell profile equivalent
shell = powershell
command = ["pwsh.exe"]
working-directory = %USERPROFILE%
font-family = "Cascadia Code"
font-size = 12
theme = "campbell"
```

### Step 4: Convert Color Schemes

**Windows Terminal Color Scheme:**
```json
{
    "name": "Campbell",
    "foreground": "#CCCCCC",
    "background": "#0C0C0C",
    "cursorColor": "#FFFFFF",
    "black": "#0C0C0C",
    "red": "#C50F1F",
    "green": "#13A10E",
    "yellow": "#C19C00",
    "blue": "#0037DA",
    "purple": "#881798",
    "cyan": "#3A96DD",
    "white": "#CCCCCC",
    "brightBlack": "#767676",
    "brightRed": "#E74856",
    "brightGreen": "#16C60C",
    "brightYellow": "#F9F1A5",
    "brightBlue": "#3B78FF",
    "brightPurple": "#B4009E",
    "brightCyan": "#61D6D6",
    "brightWhite": "#F2F2F2"
}
```

**Ghostty Theme:**
```ini
# Campbell theme
background = #0c0c0c
foreground = #cccccc
cursor-color = #ffffff

palette = 0=#0c0c0c    # black
palette = 1=#c50f1f    # red
palette = 2=#13a10e    # green
palette = 3=#c19c00    # yellow
palette = 4=#0037da    # blue
palette = 5=#881798    # purple
palette = 6=#3a96dd    # cyan
palette = 7=#cccccc    # white
palette = 8=#767676    # bright black
palette = 9=#e74856    # bright red
palette = 10=#16c60c   # bright green
palette = 11=#f9f1a5   # bright yellow
palette = 12=#3b78ff   # bright blue
palette = 13=#b4009e   # bright purple
palette = 14=#61d6d6   # bright cyan
palette = 15=#f2f2f2   # bright white
```

### Step 5: Convert Key Bindings

**Windows Terminal:**
```json
{
    "command": "copy",
    "keys": "ctrl+c"
},
{
    "command": "paste",
    "keys": "ctrl+v"
},
{
    "command": "newTab",
    "keys": "ctrl+shift+t"
}
```

**Ghostty:**
```ini
keybind = ctrl+c=copy_to_clipboard
keybind = ctrl+v=paste_from_clipboard
keybind = ctrl+shift+t=new_tab
```

## Automated Migration Script

Save this PowerShell script as `Convert-WindowsTerminal.ps1`:

```powershell
param(
    [Parameter(Mandatory=$false)]
    [string]$SettingsFile = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
    
    [Parameter(Mandatory=$false)]
    [string]$OutputFile = "$env:APPDATA\ghostty\config",
    
    [Parameter(Mandatory=$false)]
    [string]$ProfileName = $null
)

function Convert-WTColorScheme {
    param($scheme)
    
    $config = @"
# Theme: $($scheme.name)
background = $($scheme.background.ToLower())
foreground = $($scheme.foreground.ToLower())
cursor-color = $($scheme.cursorColor.ToLower())

"@

    if ($scheme.selectionBackground) {
        $config += "selection-background = $($scheme.selectionBackground.ToLower())`n"
    }

    $config += @"
# Color palette
palette = 0=$($scheme.black.ToLower())      # black
palette = 1=$($scheme.red.ToLower())        # red
palette = 2=$($scheme.green.ToLower())      # green
palette = 3=$($scheme.yellow.ToLower())     # yellow
palette = 4=$($scheme.blue.ToLower())       # blue
palette = 5=$($scheme.purple.ToLower())     # purple
palette = 6=$($scheme.cyan.ToLower())       # cyan
palette = 7=$($scheme.white.ToLower())      # white
palette = 8=$($scheme.brightBlack.ToLower()) # bright black
palette = 9=$($scheme.brightRed.ToLower())   # bright red
palette = 10=$($scheme.brightGreen.ToLower()) # bright green
palette = 11=$($scheme.brightYellow.ToLower()) # bright yellow
palette = 12=$($scheme.brightBlue.ToLower())  # bright blue
palette = 13=$($scheme.brightPurple.ToLower()) # bright purple
palette = 14=$($scheme.brightCyan.ToLower())   # bright cyan
palette = 15=$($scheme.brightWhite.ToLower())  # bright white

"@
    return $config
}

function Convert-WTProfile {
    param($profile, $defaultScheme)
    
    $config = @"
# Profile: $($profile.name)
"@

    # Shell command
    if ($profile.commandline) {
        if ($profile.commandline -match "pwsh") {
            $config += "shell = powershell`n"
        } elseif ($profile.commandline -match "powershell") {
            $config += "shell = powershell5`n"
        } elseif ($profile.commandline -match "cmd") {
            $config += "shell = cmd`n"
        } elseif ($profile.commandline -match "wsl") {
            $config += "shell = wsl`n"
        } else {
            $config += "command = [`"$($profile.commandline)`"]`n"
        }
    }

    # Working directory
    if ($profile.startingDirectory) {
        $config += "working-directory = $($profile.startingDirectory)`n"
    }

    # Font settings
    if ($profile.fontFace) {
        $config += "font-family = `"$($profile.fontFace)`"`n"
    }
    if ($profile.fontSize) {
        $config += "font-size = $($profile.fontSize)`n"
    }
    if ($profile.fontWeight) {
        $config += "font-weight = $($profile.fontWeight)`n"
    }

    # Color scheme
    $schemeName = $profile.colorScheme ?? $defaultScheme
    if ($schemeName) {
        $config += "# Color scheme: $schemeName`n"
    }

    # Background settings
    if ($profile.opacity) {
        $opacity = $profile.opacity / 100.0
        $config += "background-opacity = $opacity`n"
    }

    if ($profile.useAcrylic) {
        $config += "background-blur-radius = 20`n"
    }

    return $config
}

function Convert-WTKeybindings {
    param($actions)
    
    $config = "# Key bindings`n"
    
    foreach ($action in $actions) {
        if (-not $action.keys) { continue }
        
        $keys = $action.keys -replace "ctrl\+", "ctrl+" -replace "shift\+", "shift+" -replace "alt\+", "alt+"
        
        switch ($action.command) {
            "copy" { $config += "keybind = $keys=copy_to_clipboard`n" }
            "paste" { $config += "keybind = $keys=paste_from_clipboard`n" }
            "newTab" { $config += "keybind = $keys=new_tab`n" }
            "closeTab" { $config += "keybind = $keys=close_tab`n" }
            "newWindow" { $config += "keybind = $keys=new_window`n" }
            "toggleFullscreen" { $config += "keybind = $keys=toggle_fullscreen`n" }
            "find" { $config += "keybind = $keys=search`n" }
            default { 
                if ($action.command.action) {
                    $config += "# Unsupported: $keys -> $($action.command.action)`n"
                }
            }
        }
    }
    
    return $config
}

# Main conversion logic
try {
    Write-Host "Reading Windows Terminal settings from: $SettingsFile"
    
    if (-not (Test-Path $SettingsFile)) {
        throw "Windows Terminal settings file not found: $SettingsFile"
    }
    
    $wtSettings = Get-Content $SettingsFile | ConvertFrom-Json
    
    # Start building Ghostty configuration
    $ghosttyConfig = @"
# Ghostty Configuration
# Converted from Windows Terminal settings
# Generated on $(Get-Date)

"@

    # Global settings
    if ($wtSettings.copyOnSelect) {
        $ghosttyConfig += "copy-on-select = $($wtSettings.copyOnSelect.ToString().ToLower())`n"
    }
    
    if ($wtSettings.wordDelimiters) {
        $ghosttyConfig += "word-delimiters = `"$($wtSettings.wordDelimiters)`"`n"
    }

    # Find default profile
    $defaultProfile = $null
    if ($ProfileName) {
        $defaultProfile = $wtSettings.profiles.list | Where-Object { $_.name -eq $ProfileName }
    } else {
        $defaultProfile = $wtSettings.profiles.list | Where-Object { $_.guid -eq $wtSettings.defaultProfile }
    }
    
    if (-not $defaultProfile) {
        $defaultProfile = $wtSettings.profiles.list[0]
    }
    
    Write-Host "Converting profile: $($defaultProfile.name)"
    
    # Convert default profile
    $ghosttyConfig += Convert-WTProfile $defaultProfile $wtSettings.profiles.defaults.colorScheme
    
    # Convert color scheme
    $schemeName = $defaultProfile.colorScheme ?? $wtSettings.profiles.defaults.colorScheme ?? "Campbell"
    $scheme = $wtSettings.schemes | Where-Object { $_.name -eq $schemeName }
    
    if ($scheme) {
        Write-Host "Converting color scheme: $($scheme.name)"
        $ghosttyConfig += Convert-WTColorScheme $scheme
    }
    
    # Convert key bindings
    if ($wtSettings.actions) {
        Write-Host "Converting key bindings..."
        $ghosttyConfig += Convert-WTKeybindings $wtSettings.actions
    }
    
    # Additional recommended settings
    $ghosttyConfig += @"

# Additional recommended settings
shell-integration = true
shell-integration-features = cursor,sudo,title,cwd
renderer = dx11
fps-cap = 60
vsync = true
desktop-notifications = true
audible-bell = false
visual-bell = true
scrollback-limit = 10000

"@

    # Ensure output directory exists
    $outputDir = Split-Path $OutputFile -Parent
    if (-not (Test-Path $outputDir)) {
        New-Item -Path $outputDir -ItemType Directory -Force | Out-Null
    }
    
    # Write configuration
    $ghosttyConfig | Out-File -FilePath $OutputFile -Encoding UTF8
    
    Write-Host "Conversion completed successfully!"
    Write-Host "Ghostty configuration saved to: $OutputFile"
    Write-Host ""
    Write-Host "Next steps:"
    Write-Host "1. Review the generated configuration"
    Write-Host "2. Test with: ghostty --validate-config"
    Write-Host "3. Launch Ghostty to verify settings"
    Write-Host "4. Adjust any settings as needed"
    
} catch {
    Write-Error "Conversion failed: $($_.Exception.Message)"
    exit 1
}
```

**Usage:**
```powershell
# Convert default profile
.\Convert-WindowsTerminal.ps1

# Convert specific profile
.\Convert-WindowsTerminal.ps1 -ProfileName "PowerShell"

# Specify custom output location
.\Convert-WindowsTerminal.ps1 -OutputFile "C:\temp\ghostty-config"
```

## Testing and Validation

### 1. Validate Configuration
```powershell
# Check configuration syntax
ghostty --validate-config

# Show current configuration
ghostty --show-config
```

### 2. Test Core Features
- **Shell launching**: Verify your default shell starts correctly
- **Font rendering**: Check that fonts display properly
- **Colors**: Verify theme colors match expectations
- **Key bindings**: Test important shortcuts
- **Copy/paste**: Ensure clipboard operations work

### 3. Performance Comparison
```powershell
# Test rendering performance
Measure-Command { 
    1..1000 | ForEach-Object { Write-Host "Line $_" }
}
```

## Common Migration Issues

### Issue 1: Profile Not Found
**Problem**: Default profile GUID doesn't match any profile.

**Solution**:
```powershell
# List all profiles with GUIDs
$wtSettings = Get-Content "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" | ConvertFrom-Json
$wtSettings.profiles.list | Select-Object name, guid
```

### Issue 2: Color Scheme Missing
**Problem**: Referenced color scheme doesn't exist.

**Solution**:
```powershell
# List available color schemes
$wtSettings.schemes | Select-Object name
```

### Issue 3: Font Not Available
**Problem**: Specified font family not installed.

**Solution**:
```ini
# Use fallback fonts
font-family = "Cascadia Code"
# font-family = "Consolas"  # Fallback
# font-family = "Courier New"  # System fallback
```

### Issue 4: Key Binding Conflicts
**Problem**: Some Windows Terminal key bindings don't work in Ghostty.

**Solution**:
```ini
# Check for conflicts and adjust
keybind = ctrl+shift+c=copy_to_clipboard  # Instead of ctrl+c
keybind = ctrl+shift+v=paste_from_clipboard  # Instead of ctrl+v
```

## Advanced Migration

### Multiple Profiles
To support multiple Windows Terminal profiles in Ghostty:

```ini
# Default profile
shell = powershell

# Key bindings for different profiles
keybind = ctrl+shift+p=new_tab:powershell
keybind = ctrl+shift+5=new_tab:powershell5
keybind = ctrl+shift+c=new_tab:cmd
keybind = ctrl+shift+w=new_tab:wsl

# Profile-specific configurations
[shell:powershell]
command = ["pwsh.exe", "-NoLogo"]
working-directory = %USERPROFILE%\source\repos

[shell:cmd]
command = ["cmd.exe"]
working-directory = %USERPROFILE%
```

### Custom Themes
Convert all Windows Terminal color schemes:

```powershell
# Convert all themes
$wtSettings = Get-Content "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" | ConvertFrom-Json

foreach ($scheme in $wtSettings.schemes) {
    $themeFile = "$env:APPDATA\ghostty\themes\$($scheme.name.ToLower() -replace ' ', '-').conf"
    # Convert and save each theme...
}
```

### Startup Actions
Windows Terminal startup actions need to be handled differently:

**Windows Terminal:**
```json
{
    "startupActions": "new-tab --profile PowerShell ; split-pane --profile Ubuntu"
}
```

**Ghostty Alternative:**
Use shell scripts or batch files to achieve similar results, or configure multiple tabs manually.

## Post-Migration Optimization

### Performance Tuning
```ini
# Optimize for your hardware
renderer = dx11
fps-cap = 60
vsync = true

# Memory optimization
atlas-size = 2048
scrollback-limit = 10000
```

### Workflow Integration
```ini
# Development workflow
env = EDITOR=code
env = BROWSER=msedge

# Shell integration
shell-integration = true
shell-integration-features = cursor,sudo,title,cwd
```

## Rollback Plan

If you need to return to Windows Terminal:

1. **Keep Windows Terminal Installed**: Don't uninstall during migration
2. **Backup Configurations**: Keep both configurations available
3. **Test Period**: Use Ghostty for a trial period before fully committing
4. **Document Issues**: Note any problems for future reference

## Getting Help

If you encounter issues during migration:

1. **Check Configuration**: Use `ghostty --validate-config`
2. **Review Examples**: Compare with [example configurations](../examples/)
3. **Search Issues**: Look for similar problems in [GitHub Issues](https://github.com/ghostty-org/ghostty/issues)
4. **Ask for Help**: Post in [GitHub Discussions](https://github.com/ghostty-org/ghostty/discussions) or [Discord](https://discord.gg/ghostty)

Include in your help request:
- Original Windows Terminal settings (sanitized)
- Generated Ghostty configuration
- Specific error messages or issues
- System information (Windows version, hardware)