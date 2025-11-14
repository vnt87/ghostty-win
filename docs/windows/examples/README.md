# Ghostty Windows Configuration Examples

This directory contains example configurations for common Windows use cases.

## Available Examples

### Shell Configurations
- [PowerShell Developer](powershell-developer.conf) - Optimized for PowerShell development
- [WSL Development](wsl-development.conf) - Linux development environment using WSL
- [Multi-Shell Setup](multi-shell.conf) - Configuration supporting multiple shells

### Theme Examples
- [Windows Terminal Themes](windows-terminal-themes/) - Import Windows Terminal color schemes
- [Dark Mode](dark-mode.conf) - Dark theme with Windows integration
- [Light Mode](light-mode.conf) - Light theme following Windows conventions
- [High Contrast](high-contrast.conf) - Accessibility-focused high contrast theme

### Use Case Examples
- [Presentation Mode](presentation.conf) - Large fonts and high contrast for presentations
- [Gaming Setup](gaming.conf) - Optimized for gaming and streaming
- [Remote Development](remote-dev.conf) - SSH and remote development workflow

## How to Use Examples

1. **Copy Configuration**
   ```powershell
   # Copy example to your config directory
   Copy-Item "example.conf" "$env:APPDATA\ghostty\config"
   ```

2. **Merge with Existing Config**
   ```powershell
   # Append example settings to existing config
   Get-Content "example.conf" | Add-Content "$env:APPDATA\ghostty\config"
   ```

3. **Use as Base**
   - Start with an example configuration
   - Modify settings to match your preferences
   - Add your own customizations

## Configuration Tips

- Test configurations with `ghostty --validate-config`
- Use `ghostty --show-config` to see current settings
- Backup your working configuration before making changes
- Restart Ghostty after configuration changes

## Contributing Examples

Have a useful configuration? Consider contributing it:

1. Create a new `.conf` file with descriptive name
2. Add comments explaining the purpose and key settings
3. Include any prerequisites or setup instructions
4. Submit a pull request with your example

## Support

For help with configurations:
- Check the [Configuration Guide](../configuration.md)
- Ask in [GitHub Discussions](https://github.com/ghostty-org/ghostty/discussions)
- Join the [Discord community](https://discord.gg/ghostty)