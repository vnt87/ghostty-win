# Migrating from ConEmu

This guide helps you migrate from ConEmu to Ghostty while preserving your settings, themes, and workflow.

## Overview

ConEmu is a popular Windows terminal emulator known for its extensive customization options, tabbed interface, and "Quake-style" dropdown mode. While Ghostty doesn't replicate every ConEmu feature, it provides modern alternatives with better performance.

**Migration Complexity**: Medium to High
**Estimated Time**: 45-90 minutes
**Automation Available**: Partial (PowerShell scripts provided)

## Configuration Location

ConEmu stores its configuration in:
- **Registry**: `HKEY_CURRENT_USER\Software\ConEmu\.Vanilla`
- **XML File**: `%APPDATA%\ConEmu.xml` (if using portable mode)
- **Settings File**: Custom location if specified in ConEmu settings

## Feature Mapping

| ConEmu Feature | Ghostty Equivalent | Notes |
|----------------|-------------------|-------|
| Tasks (Shells) | Shell configurations | Different syntax, similar concept |
| Color Schemes | Themes/Palettes | Direct color mapping possible |
| Key Bindings | Key bindings | Most shortcuts can be mapped |
| Quake Mode | Not supported | Use Windows PowerToys or similar |
| Background Images | Not supported | Use solid colors or transparency |
| Transparency | Background opacity | Similar functionality |
| Tabs | Tabs | Full support |
| Splits | Splits | Full support |
| Status Bar | Not supported | Information available via shell integration |
| Plugins | Not supported | Use shell-based alternatives |
| Macros | Not supported | Use shell scripts or aliases |
| Text Selection | Selection | Enhanced selection in Ghostty |

## Pre-Migration Checklist

1. **Backup ConEmu Settings**
   ```powershell
   # Export ConEmu settings
   reg export "HKEY_CURRENT_USER\Software\ConEmu\.Vanilla" "conemu-backup.reg"
   
   # Or copy XML file if using portable mode
   Copy-Item "$env:APPDATA\ConEmu.xml" "conemu-backup.xml"
   ```

2. **Document Current Setup**
   - List frequently used tasks (shell configurations)
   - Note custom key bindings
   - Identify favorite color schemes
   - Document any custom macros or plugins

3. **Install Ghostty**
   Follow the [Installation Guide](../installation.md)

## Manual Migration Process

### Step 1: Export ConEmu Configuration

#### From Registry
```powershell
# Export ConEmu configuration from registry
$conEmuKey = "HKCU:\Software\ConEmu\.Vanilla"
$settings = @{}

# Get all ConEmu settings
Get-ChildItem $conEmuKey -Recurse | ForEach-Object {
    $_.GetValueNames() | ForEach-Object {
        $value = $_.GetValue($_)
        $settings[$_] = $value
    }
}
```

#### From XML File
```powershell
# Read ConEmu XML configuration
if (Test-Path "$env:APPDATA\ConEmu.xml") {
    [xml]$conEmuXml = Get-Content "$env:APPDATA\ConEmu.xml"
    # Process XML structure...
}
```

### Step 2: Convert Basic Settings

**ConEmu Settings:**
- Font: Consolas, size 14
- Color scheme: <Solarized>
- Transparency: 85%
- Cursor style: Block

**Ghostty Equivalent:**
```ini
# Font configuration
font-family = "Consolas"
font-size = 14

# Theme (Solarized Dark)
theme = "solarized-dark"

# Transparency
background-opacity = 0.85

# Cursor
cursor-style = block
cursor-color = #93a1a1
```

### Step 3: Convert Tasks (Shell Configurations)

**ConEmu Task Example:**
```
Name: {PowerShell}
Commands: PowerShell.exe -NoLogo
Directory: %USERPROFILE%
Icon: powershell.exe
```

**Ghostty Configuration:**
```ini
# PowerShell configuration
shell = powershell
command = ["PowerShell.exe", "-NoLogo"]
working-directory = %USERPROFILE%

# Key binding to open PowerShell in new tab
keybind = ctrl+shift+p=new_tab:powershell
```

### Step 4: Convert Color Schemes

**ConEmu Color Scheme (Registry format):**
```
ColorTable00=0x00362b00
ColorTable01=0x00423607
ColorTable02=0x00756e58
ColorTable03=0x00837b65
ColorTable04=0x00969483
ColorTable05=0x00a1a193
ColorTable06=0x00d5e8ee
ColorTable07=0x00e3f6fd
```

**Ghostty Theme:**
```ini
# Solarized Dark theme
background = #002b36
foreground = #839496
cursor-color = #93a1a1

# Color palette
palette = 0=#073642    # base02
palette = 1=#dc322f    # red
palette = 2=#859900    # green
palette = 3=#b58900    # yellow
palette = 4=#268bd2    # blue
palette = 5=#d33682    # magenta
palette = 6=#2aa198    # cyan
palette = 7=#eee8d5    # base2
palette = 8=#002b36    # base03
palette = 9=#cb4b16    # orange
palette = 10=#586e75   # base01
palette = 11=#657b83   # base00
palette = 12=#839496   # base0
palette = 13=#6c71c4   # violet
palette = 14=#93a1a1   # base1
palette = 15=#fdf6e3   # base3
```

### Step 5: Convert Key Bindings

**ConEmu Key Bindings:**
- Ctrl+T: New tab
- Ctrl+W: Close tab
- Ctrl+Shift+C: Copy
- Win+`: Quake mode toggle

**Ghostty Key Bindings:**
```ini
keybind = ctrl+t=new_tab
keybind = ctrl+w=close_tab
keybind = ctrl+shift+c=copy_to_clipboard
keybind = ctrl+shift+v=paste_from_clipboard
# Note: Quake mode not supported in Ghostty
```

## Automated Migration Script

Save this PowerShell script as `Convert-ConEmu.ps1`:

```powershell
param(
    [Parameter(Mandatory=$false)]
    [string]$ConfigSource = "registry",  # "registry" or "xml"
    
    [Parameter(Mandatory=$false)]
    [string]$XmlFile = "$env:APPDATA\ConEmu.xml",
    
    [Parameter(Mandatory=$false)]
    [string]$OutputFile = "$env:APPDATA\ghostty\config"
)

function Convert-ConEmuColor {
    param([string]$colorValue)
    
    # ConEmu stores colors as BGR hex values
    if ($colorValue -match "0x([0-9a-fA-F]{8})") {
        $bgr = $matches[1]
        $b = $bgr.Substring(0, 2)
        $g = $bgr.Substring(2, 2)
        $r = $bgr.Substring(4, 2)
        return "#$r$g$b"
    }
    return "#000000"
}

function Get-ConEmuFromRegistry {
    $conEmuKey = "HKCU:\Software\ConEmu\.Vanilla"
    
    if (-not (Test-Path $conEmuKey)) {
        throw "ConEmu registry key not found. Is ConEmu installed?"
    }
    
    $settings = @{}
    
    # Get font settings
    $fontKey = "$conEmuKey\Console"
    if (Test-Path $fontKey) {
        $fontName = (Get-ItemProperty $fontKey -Name "FontName" -ErrorAction SilentlyContinue).FontName
        $fontSize = (Get-ItemProperty $fontKey -Name "FontSize" -ErrorAction SilentlyContinue).FontSize
        
        if ($fontName) { $settings["FontName"] = $fontName }
        if ($fontSize) { $settings["FontSize"] = $fontSize }
    }
    
    # Get color scheme
    $colorKey = "$conEmuKey\Colors"
    if (Test-Path $colorKey) {
        for ($i = 0; $i -lt 16; $i++) {
            $colorName = "ColorTable{0:D2}" -f $i
            $colorValue = (Get-ItemProperty $colorKey -Name $colorName -ErrorAction SilentlyContinue).$colorName
            if ($colorValue) {
                $settings["ColorTable$i"] = $colorValue
            }
        }
    }
    
    # Get transparency
    $alphaValue = (Get-ItemProperty "$conEmuKey\Main" -Name "AlphaValue" -ErrorAction SilentlyContinue).AlphaValue
    if ($alphaValue) {
        $settings["AlphaValue"] = $alphaValue
    }
    
    return $settings
}

function Get-ConEmuFromXml {
    param([string]$xmlPath)
    
    if (-not (Test-Path $xmlPath)) {
        throw "ConEmu XML file not found: $xmlPath"
    }
    
    [xml]$xml = Get-Content $xmlPath
    $settings = @{}
    
    # Extract font settings
    $fontNode = $xml.SelectSingleNode("//value[@name='FontName']")
    if ($fontNode) {
        $settings["FontName"] = $fontNode.data
    }
    
    $sizeNode = $xml.SelectSingleNode("//value[@name='FontSize']")
    if ($sizeNode) {
        $settings["FontSize"] = [int]$sizeNode.data
    }
    
    # Extract colors
    for ($i = 0; $i -lt 16; $i++) {
        $colorNode = $xml.SelectSingleNode("//value[@name='ColorTable{0:D2}']" -f $i)
        if ($colorNode) {
            $settings["ColorTable$i"] = [int]$colorNode.data
        }
    }
    
    # Extract transparency
    $alphaNode = $xml.SelectSingleNode("//value[@name='AlphaValue']")
    if ($alphaNode) {
        $settings["AlphaValue"] = [int]$alphaNode.data
    }
    
    return $settings
}

function Convert-ConEmuToGhostty {
    param($conEmuSettings)
    
    $config = @"
# Ghostty Configuration
# Converted from ConEmu settings
# Generated on $(Get-Date)

"@

    # Font configuration
    if ($conEmuSettings["FontName"]) {
        $config += "font-family = `"$($conEmuSettings["FontName"])`"`n"
    }
    
    if ($conEmuSettings["FontSize"]) {
        # ConEmu font size is in different units, convert appropriately
        $ghosttySize = [math]::Round($conEmuSettings["FontSize"] / 65536)
        $config += "font-size = $ghosttySize`n"
    }
    
    # Transparency
    if ($conEmuSettings["AlphaValue"]) {
        $opacity = $conEmuSettings["AlphaValue"] / 255.0
        $config += "background-opacity = $([math]::Round($opacity, 2))`n"
    }
    
    # Color palette
    $config += "`n# Color palette`n"
    
    # Background and foreground (use palette colors)
    if ($conEmuSettings["ColorTable0"]) {
        $bg = Convert-ConEmuColor $conEmuSettings["ColorTable0"]
        $config += "background = $bg`n"
    }
    
    if ($conEmuSettings["ColorTable7"]) {
        $fg = Convert-ConEmuColor $conEmuSettings["ColorTable7"]
        $config += "foreground = $fg`n"
    }
    
    if ($conEmuSettings["ColorTable15"]) {
        $cursor = Convert-ConEmuColor $conEmuSettings["ColorTable15"]
        $config += "cursor-color = $cursor`n"
    }
    
    # Full color palette
    for ($i = 0; $i -lt 16; $i++) {
        if ($conEmuSettings["ColorTable$i"]) {
            $color = Convert-ConEmuColor $conEmuSettings["ColorTable$i"]
            $config += "palette = $i=$color`n"
        }
    }
    
    # Default key bindings (ConEmu style)
    $config += @"

# Key bindings (ConEmu-inspired)
keybind = ctrl+t=new_tab
keybind = ctrl+w=close_tab
keybind = ctrl+shift+c=copy_to_clipboard
keybind = ctrl+shift+v=paste_from_clipboard
keybind = ctrl+shift+n=new_window
keybind = f11=toggle_fullscreen

# Shell configuration
shell = powershell
shell-integration = true
shell-integration-features = cursor,sudo,title,cwd

# Performance settings
renderer = dx11
fps-cap = 60
vsync = true

# Additional settings
desktop-notifications = true
audible-bell = false
visual-bell = true
scrollback-limit = 10000

"@

    return $config
}

# Main conversion logic
try {
    Write-Host "Converting ConEmu configuration to Ghostty..."
    
    $conEmuSettings = @{}
    
    if ($ConfigSource -eq "registry") {
        Write-Host "Reading ConEmu settings from registry..."
        $conEmuSettings = Get-ConEmuFromRegistry
    } elseif ($ConfigSource -eq "xml") {
        Write-Host "Reading ConEmu settings from XML file: $XmlFile"
        $conEmuSettings = Get-ConEmuFromXml $XmlFile
    } else {
        throw "Invalid config source. Use 'registry' or 'xml'"
    }
    
    if ($conEmuSettings.Count -eq 0) {
        Write-Warning "No ConEmu settings found. Creating basic configuration."
    }
    
    # Convert to Ghostty format
    $ghosttyConfig = Convert-ConEmuToGhostty $conEmuSettings
    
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
    Write-Host "Settings converted:"
    Write-Host "- Font: $($conEmuSettings["FontName"]) (size: $($conEmuSettings["FontSize"]))"
    Write-Host "- Colors: $($conEmuSettings.Keys | Where-Object { $_ -like "ColorTable*" } | Measure-Object | Select-Object -ExpandProperty Count) palette entries"
    Write-Host "- Transparency: $(if ($conEmuSettings["AlphaValue"]) { "Yes" } else { "No" })"
    Write-Host ""
    Write-Host "Next steps:"
    Write-Host "1. Review the generated configuration"
    Write-Host "2. Test with: ghostty --validate-config"
    Write-Host "3. Launch Ghostty to verify settings"
    Write-Host "4. Manually configure any missing features"
    
} catch {
    Write-Error "Conversion failed: $($_.Exception.Message)"
    exit 1
}
```

**Usage:**
```powershell
# Convert from registry (default)
.\Convert-ConEmu.ps1

# Convert from XML file
.\Convert-ConEmu.ps1 -ConfigSource xml -XmlFile "C:\path\to\ConEmu.xml"

# Specify custom output location
.\Convert-ConEmu.ps1 -OutputFile "C:\temp\ghostty-config"
```

## Manual Configuration for ConEmu Features

### Multiple Shell Tasks
ConEmu's "Tasks" feature can be replicated with shell configurations:

```ini
# Default shell
shell = powershell

# Key bindings for different shells (like ConEmu tasks)
keybind = ctrl+shift+1=new_tab:powershell
keybind = ctrl+shift+2=new_tab:cmd
keybind = ctrl+shift+3=new_tab:wsl
keybind = ctrl+shift+4=new_tab:git-bash

# Shell-specific configurations
[shell:powershell]
command = ["pwsh.exe", "-NoLogo"]
working-directory = %USERPROFILE%

[shell:cmd]
command = ["cmd.exe"]
working-directory = %USERPROFILE%

[shell:wsl]
command = ["wsl.exe"]
working-directory = /home/username
```

### Status Bar Information
ConEmu's status bar can be partially replaced with shell integration:

```ini
# Enable shell integration for status information
shell-integration = true
shell-integration-features = cursor,sudo,title,cwd

# Window title will show current directory and command
window-title-format = "Ghostty - {cwd}"
```

### Text Selection Modes
Configure selection behavior similar to ConEmu:

```ini
# Selection configuration
copy-on-select = false
selection-foreground = #ffffff
selection-background = #264f78

# Mouse behavior
click-repeat-interval = 500
mouse-hide-while-typing = true
```

## Features Not Available in Ghostty

### Quake Mode
ConEmu's dropdown "Quake mode" is not available in Ghostty. Alternatives:

1. **Windows PowerToys**: Use PowerToys' "Quick Accent" or similar tools
2. **AutoHotkey**: Create a script to show/hide Ghostty
3. **Windows Terminal Quake Mode**: Use Windows Terminal for this specific feature

### Background Images
ConEmu supports background images, but Ghostty does not. Use:
- Solid background colors
- Transparency effects
- Desktop wallpaper for visual appeal

### Plugins and Macros
ConEmu's plugin system and macros aren't available. Use:
- Shell scripts and aliases
- PowerShell functions
- External automation tools

## Testing and Validation

### 1. Validate Configuration
```powershell
# Check configuration syntax
ghostty --validate-config

# Show current configuration
ghostty --show-config
```

### 2. Test Converted Features
- **Font rendering**: Verify font and size are correct
- **Colors**: Check theme colors match ConEmu
- **Transparency**: Test background opacity
- **Key bindings**: Verify shortcuts work as expected
- **Shell integration**: Test with different shells

### 3. Performance Comparison
```powershell
# Test output performance
Measure-Command {
    1..1000 | ForEach-Object { Write-Host "Performance test line $_" }
}
```

## Common Migration Issues

### Issue 1: Colors Look Different
**Problem**: ConEmu uses BGR color format, Ghostty uses RGB.

**Solution**: Use the conversion script or manually convert colors:
```powershell
# Convert BGR to RGB
$bgrColor = 0x00362b00  # ConEmu format
$r = ($bgrColor -band 0xFF0000) -shr 16
$g = ($bgrColor -band 0x00FF00) -shr 8
$b = ($bgrColor -band 0x0000FF)
$rgbColor = "#{0:X2}{1:X2}{2:X2}" -f $r, $g, $b
```

### Issue 2: Font Size Differences
**Problem**: ConEmu and Ghostty use different font size units.

**Solution**: Adjust font size manually:
```ini
# If ConEmu font looks too small/large, adjust:
font-size = 12  # Try different values: 10, 11, 12, 14
```

### Issue 3: Missing Quake Mode
**Problem**: No dropdown terminal functionality.

**Solution**: Use external tools or Windows Terminal for this feature.

### Issue 4: Task Shortcuts Not Working
**Problem**: ConEmu task shortcuts don't translate directly.

**Solution**: Create custom key bindings:
```ini
# Map ConEmu tasks to Ghostty shell configurations
keybind = ctrl+1=new_tab:powershell
keybind = ctrl+2=new_tab:cmd
keybind = ctrl+3=new_tab:wsl
```

## Advanced Configuration

### Multiple Color Schemes
ConEmu supports multiple color schemes. In Ghostty, create theme files:

```ini
# Main config - reference theme
theme = "solarized-dark"

# Create %APPDATA%\ghostty\themes\solarized-dark.conf with colors
# Create %APPDATA%\ghostty\themes\monokai.conf with different colors
```

### Custom Key Bindings
Replicate ConEmu's extensive key binding system:

```ini
# Navigation
keybind = ctrl+tab=next_tab
keybind = ctrl+shift+tab=previous_tab
keybind = alt+left=previous_tab
keybind = alt+right=next_tab

# Window management
keybind = ctrl+shift+n=new_window
keybind = alt+f4=close_window
keybind = f11=toggle_fullscreen

# Text operations
keybind = ctrl+a=select_all
keybind = ctrl+f=search
keybind = ctrl+shift+f=search_backward
```

## Post-Migration Optimization

### Performance Tuning
```ini
# Optimize for your system
renderer = dx11
fps-cap = 60
vsync = true

# Memory management
atlas-size = 2048
scrollback-limit = 10000
```

### Workflow Integration
```ini
# Development environment
env = EDITOR=code
env = BROWSER=msedge

# Shell integration
shell-integration = true
shell-integration-features = cursor,sudo,title,cwd
```

## Getting Help

If you encounter issues during migration:

1. **Check Configuration**: Use `ghostty --validate-config`
2. **Review Examples**: Compare with [example configurations](../examples/)
3. **ConEmu Documentation**: Reference ConEmu docs for original settings
4. **Community Support**: Ask in [GitHub Discussions](https://github.com/ghostty-org/ghostty/discussions) or [Discord](https://discord.gg/ghostty)

Include in your help request:
- ConEmu configuration (registry export or XML file)
- Generated Ghostty configuration
- Specific features that aren't working
- System information and ConEmu version