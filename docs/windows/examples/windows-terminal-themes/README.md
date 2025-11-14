# Windows Terminal Theme Import Examples

This directory contains examples of how to import and adapt Windows Terminal color schemes for use with Ghostty.

## Available Themes

- [Campbell](campbell.conf) - Windows Terminal's default Campbell theme
- [One Half Dark](one-half-dark.conf) - Popular dark theme from Windows Terminal
- [Solarized Dark](solarized-dark.conf) - Classic Solarized Dark theme
- [Dracula](dracula.conf) - Popular Dracula theme
- [Monokai](monokai.conf) - Sublime Text's Monokai theme

## Converting Windows Terminal Themes

Windows Terminal stores themes in JSON format, while Ghostty uses a simple key-value configuration format. Here's how to convert:

### 1. Find Windows Terminal Themes

Windows Terminal themes are stored in:
- Built-in themes: Part of Windows Terminal installation
- Custom themes: `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`

### 2. Conversion Process

**Windows Terminal JSON format:**
```json
{
    "name": "Campbell",
    "foreground": "#CCCCCC",
    "background": "#0C0C0C",
    "cursorColor": "#FFFFFF",
    "selectionBackground": "#FFFFFF",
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

**Ghostty configuration format:**
```ini
# Theme name: Campbell
background = #0c0c0c
foreground = #cccccc
cursor-color = #ffffff
selection-background = #ffffff
selection-foreground = #0c0c0c

# Standard 16-color palette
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

### 3. Conversion Script

Here's a PowerShell script to help convert Windows Terminal themes:

```powershell
# Save as Convert-WTTheme.ps1
param(
    [Parameter(Mandatory=$true)]
    [string]$ThemeName,
    
    [Parameter(Mandatory=$true)]
    [string]$JsonFile,
    
    [Parameter(Mandatory=$false)]
    [string]$OutputFile
)

# Read Windows Terminal settings
$settings = Get-Content $JsonFile | ConvertFrom-Json

# Find the specified theme
$theme = $settings.schemes | Where-Object { $_.name -eq $ThemeName }

if (-not $theme) {
    Write-Error "Theme '$ThemeName' not found in $JsonFile"
    exit 1
}

# Generate Ghostty configuration
$config = @"
# Theme: $($theme.name)
# Converted from Windows Terminal theme

background = $($theme.background.ToLower())
foreground = $($theme.foreground.ToLower())
cursor-color = $($theme.cursorColor.ToLower())
selection-background = $($theme.selectionBackground.ToLower())

# Standard 16-color palette
palette = 0=$($theme.black.ToLower())      # black
palette = 1=$($theme.red.ToLower())        # red
palette = 2=$($theme.green.ToLower())      # green
palette = 3=$($theme.yellow.ToLower())     # yellow
palette = 4=$($theme.blue.ToLower())       # blue
palette = 5=$($theme.purple.ToLower())     # purple
palette = 6=$($theme.cyan.ToLower())       # cyan
palette = 7=$($theme.white.ToLower())      # white
palette = 8=$($theme.brightBlack.ToLower()) # bright black
palette = 9=$($theme.brightRed.ToLower())   # bright red
palette = 10=$($theme.brightGreen.ToLower()) # bright green
palette = 11=$($theme.brightYellow.ToLower()) # bright yellow
palette = 12=$($theme.brightBlue.ToLower())  # bright blue
palette = 13=$($theme.brightPurple.ToLower()) # bright purple
palette = 14=$($theme.brightCyan.ToLower())   # bright cyan
palette = 15=$($theme.brightWhite.ToLower())  # bright white
"@

if ($OutputFile) {
    $config | Out-File -FilePath $OutputFile -Encoding UTF8
    Write-Host "Theme converted and saved to: $OutputFile"
} else {
    Write-Output $config
}
```

**Usage:**
```powershell
# Convert Campbell theme
.\Convert-WTTheme.ps1 -ThemeName "Campbell" -JsonFile "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" -OutputFile "campbell.conf"

# Convert One Half Dark theme
.\Convert-WTTheme.ps1 -ThemeName "One Half Dark" -JsonFile "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" -OutputFile "one-half-dark.conf"
```

## Using Converted Themes

### Method 1: Direct Configuration
Copy the theme configuration directly into your main Ghostty config file:

```ini
# Your existing configuration
font-family = "Cascadia Code"
font-size = 12

# Add theme configuration
background = #0c0c0c
foreground = #cccccc
# ... rest of theme colors
```

### Method 2: Theme Files
Create separate theme files and reference them:

1. Create theme file: `%APPDATA%\ghostty\themes\campbell.conf`
2. Reference in main config:
   ```ini
   theme = "campbell"
   ```

### Method 3: Conditional Themes
Use different themes based on conditions:

```ini
# Default theme
theme = "campbell"

# Dark mode override
[windows-dark-mode]
theme = "one-half-dark"

# Light mode override  
[windows-light-mode]
theme = "campbell-light"
```

## Popular Windows Terminal Themes

Here are some popular Windows Terminal themes you might want to convert:

1. **Campbell** - Default Windows Terminal theme
2. **Campbell Powershell** - PowerShell variant of Campbell
3. **Vintage** - Retro green-on-black terminal
4. **One Half Dark/Light** - Atom editor themes
5. **Solarized Dark/Light** - Classic developer themes
6. **Tango Dark/Light** - GNOME terminal themes
7. **Dracula** - Popular dark theme
8. **Monokai** - Sublime Text theme
9. **Nord** - Arctic-inspired theme
10. **Gruvbox** - Retro groove theme

## Custom Theme Resources

- [Windows Terminal Themes](https://windowsterminalthemes.dev/) - Large collection of themes
- [iTerm2 Color Schemes](https://iterm2colorschemes.com/) - Can be adapted for Ghostty
- [Terminal Sexy](https://terminal.sexy/) - Theme generator and collection

## Troubleshooting

### Colors Look Different
- Ensure color values are lowercase in Ghostty config
- Check that all 16 palette colors are defined
- Verify background and foreground contrast

### Theme Not Loading
- Validate configuration: `ghostty --validate-config`
- Check file encoding (should be UTF-8)
- Ensure no syntax errors in color values

### Missing Colors
- Some Windows Terminal themes may not define all colors
- Use fallback values for missing colors
- Test theme with various applications to ensure completeness

## Contributing Themes

To contribute a converted theme:

1. Convert the theme using the process above
2. Test thoroughly with various applications
3. Add appropriate comments and metadata
4. Submit a pull request with the theme file

Include:
- Original theme source and author credit
- Conversion date and method
- Any modifications made during conversion
- Screenshots showing the theme in use