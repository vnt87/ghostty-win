# Migration Guides

This directory contains guides for migrating to Ghostty from other popular Windows terminal emulators.

## Available Migration Guides

- [Windows Terminal](windows-terminal.md) - Migrate from Microsoft's Windows Terminal
- [ConEmu](conemu.md) - Migrate from ConEmu terminal emulator
- [Hyper](hyper.md) - Migrate from Hyper terminal
- [Cmder](cmder.md) - Migrate from Cmder console emulator
- [PuTTY](putty.md) - Migrate from PuTTY SSH client

## Migration Overview

Each migration guide covers:

1. **Configuration Conversion** - How to translate settings from the source terminal
2. **Theme Migration** - Converting color schemes and themes
3. **Key Binding Translation** - Mapping keyboard shortcuts
4. **Feature Comparison** - Understanding differences and alternatives
5. **Automation Tools** - Scripts to help with the migration process

## General Migration Process

### 1. Backup Current Configuration
Before migrating, backup your current terminal configuration:

```powershell
# Windows Terminal
Copy-Item "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" "wt-backup.json"

# ConEmu
Copy-Item "$env:APPDATA\ConEmu.xml" "conemu-backup.xml"

# Hyper
Copy-Item "$env:USERPROFILE\.hyper.js" "hyper-backup.js"
```

### 2. Install Ghostty
Follow the [Installation Guide](../installation.md) to install Ghostty on your system.

### 3. Convert Configuration
Use the appropriate migration guide to convert your settings:
- Export/identify current settings
- Map to equivalent Ghostty configuration options
- Test and refine the configuration

### 4. Verify Functionality
Test all important features:
- Shell integration and commands
- Key bindings and shortcuts
- Theme and appearance
- Font rendering
- Performance

### 5. Gradual Transition
Consider a gradual transition:
- Keep both terminals installed initially
- Use Ghostty for new projects/workflows
- Migrate existing workflows one at a time
- Remove old terminal once fully migrated

## Common Migration Challenges

### Configuration Format Differences
Most terminals use JSON, YAML, or GUI settings, while Ghostty uses a simple key-value format:

**Other terminals (JSON example):**
```json
{
  "fontSize": 12,
  "fontFamily": "Cascadia Code",
  "theme": "dark"
}
```

**Ghostty:**
```ini
font-size = 12
font-family = "Cascadia Code"
theme = "dark"
```

### Feature Availability
Some features may not have direct equivalents:
- **Missing features**: Document alternatives or workarounds
- **Enhanced features**: Highlight Ghostty's improvements
- **Different approaches**: Explain Ghostty's methodology

### Key Binding Differences
Terminal emulators use different key binding formats:
- Map common shortcuts (Ctrl+C, Ctrl+V, etc.)
- Identify terminal-specific shortcuts
- Provide Ghostty equivalents or alternatives

## Migration Tools

### Configuration Converters
Each migration guide includes PowerShell scripts to help automate configuration conversion:

```powershell
# Example converter usage
.\Convert-WindowsTerminal.ps1 -InputFile "settings.json" -OutputFile "ghostty-config"
```

### Theme Converters
Scripts to convert color schemes:

```powershell
# Convert Windows Terminal theme
.\Convert-WTTheme.ps1 -ThemeName "Campbell" -OutputFile "campbell.conf"
```

### Validation Tools
Scripts to validate converted configurations:

```powershell
# Validate Ghostty configuration
ghostty --validate-config
ghostty --show-config
```

## Feature Comparison Matrix

| Feature | Windows Terminal | ConEmu | Hyper | Cmder | Ghostty |
|---------|------------------|--------|-------|-------|---------|
| GPU Acceleration | ✅ | ❌ | ❌ | ❌ | ✅ |
| Ligature Support | ✅ | ❌ | ✅ | ❌ | ✅ |
| Tabs | ✅ | ✅ | ✅ | ✅ | ✅ |
| Splits/Panes | ✅ | ✅ | ✅ | ✅ | ✅ |
| Themes | ✅ | ✅ | ✅ | ✅ | ✅ |
| Shell Integration | ✅ | ✅ | ❌ | ✅ | ✅ |
| WSL Support | ✅ | ✅ | ✅ | ✅ | ✅ |
| Background Images | ✅ | ✅ | ✅ | ✅ | ❌ |
| Transparency | ✅ | ✅ | ✅ | ✅ | ✅ |
| Quake Mode | ❌ | ✅ | ❌ | ✅ | ❌ |

## Post-Migration Tips

### Performance Optimization
After migration, optimize Ghostty for your workflow:

```ini
# Performance settings
renderer = dx11
fps-cap = 60
vsync = true

# Memory optimization
atlas-size = 2048
scrollback-limit = 10000
```

### Workflow Integration
Integrate Ghostty into your development workflow:

1. **IDE Integration**: Configure your IDE to use Ghostty as the terminal
2. **Shell Customization**: Set up shell profiles and aliases
3. **Automation**: Create scripts for common tasks
4. **Backup**: Regularly backup your Ghostty configuration

### Troubleshooting
If you encounter issues after migration:

1. Check the [Troubleshooting Guide](../troubleshooting.md)
2. Compare with working examples in the [Examples](../examples/) directory
3. Validate configuration: `ghostty --validate-config`
4. Test with minimal configuration to isolate issues

## Contributing Migration Guides

To contribute a new migration guide:

1. **Research the source terminal** - Understand its configuration format and features
2. **Create conversion mappings** - Map features to Ghostty equivalents
3. **Write automation scripts** - Create tools to help with conversion
4. **Test thoroughly** - Verify the migration process works correctly
5. **Document edge cases** - Note any limitations or special considerations

### Migration Guide Template

Each guide should include:

```markdown
# Migrating from [Terminal Name]

## Overview
Brief description of the source terminal and migration complexity.

## Configuration Location
Where the source terminal stores its configuration.

## Feature Mapping
Table mapping source features to Ghostty equivalents.

## Conversion Process
Step-by-step instructions for manual conversion.

## Automation Scripts
PowerShell scripts to automate the conversion.

## Testing and Validation
How to verify the migration was successful.

## Known Issues
Any limitations or problems with the migration.

## Examples
Before/after configuration examples.
```

## Support

For migration help:
- Check the specific migration guide for your terminal
- Search [GitHub Issues](https://github.com/ghostty-org/ghostty/issues) for migration-related problems
- Ask in [GitHub Discussions](https://github.com/ghostty-org/ghostty/discussions)
- Join the [Discord community](https://discord.gg/ghostty) for real-time help