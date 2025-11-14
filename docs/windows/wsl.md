# WSL Integration Guide

This guide covers using Ghostty with Windows Subsystem for Linux (WSL).

## Prerequisites

### WSL Installation
Ensure WSL is installed and configured:

```powershell
# Install WSL (Windows 10 2004+ or Windows 11)
wsl --install

# Or install specific distribution
wsl --install -d Ubuntu

# List available distributions
wsl --list --online

# Check installed distributions
wsl --list --verbose
```

### Supported WSL Versions
- **WSL 2** (Recommended) - Full Linux kernel, better performance
- **WSL 1** - Compatible but with limitations

## Basic WSL Configuration

### Set WSL as Default Shell

```ini
# In %APPDATA%\ghostty\config
shell = wsl

# Or specify a specific distribution
shell = wsl:Ubuntu
shell = wsl:Ubuntu-20.04
shell = wsl:Debian
```

### WSL-Specific Settings

```ini
# WSL configuration section
[wsl]
# Default distribution (if multiple installed)
default-distribution = Ubuntu

# Starting directory in WSL
working-directory = /home/username

# Environment variables for WSL
env = DISPLAY=:0
env = PULSE_RUNTIME_PATH=/mnt/wslg/runtime

# WSL-specific shell integration
shell-integration = true
shell-integration-features = cursor,sudo,title,cwd
```

## Advanced WSL Configuration

### Multiple WSL Distributions

Configure different profiles for different distributions:

```ini
# Default WSL settings
shell = wsl:Ubuntu
working-directory = /home/username

# Create keybindings for different distributions
keybind = ctrl+shift+u=new_tab:wsl:Ubuntu
keybind = ctrl+shift+d=new_tab:wsl:Debian
keybind = ctrl+shift+a=new_tab:wsl:Alpine

# Distribution-specific configurations
[wsl:Ubuntu]
working-directory = /home/username/projects
env = EDITOR=code

[wsl:Debian]
working-directory = /home/debian-user
env = EDITOR=vim

[wsl:Alpine]
working-directory = /root
font-size = 10
```

### Custom WSL Commands

```ini
# Custom WSL startup command
command = ["wsl.exe", "-d", "Ubuntu", "--cd", "/home/username", "--", "zsh"]

# Start with specific shell
command = ["wsl.exe", "-d", "Ubuntu", "--", "fish"]

# Run specific command on startup
command = ["wsl.exe", "-d", "Ubuntu", "--", "tmux", "new-session"]
```

## File System Integration

### Path Handling

Ghostty automatically handles Windows/Linux path conversion:

```bash
# Windows paths are accessible in WSL
cd /mnt/c/Users/username/Documents

# WSL paths can be accessed from Windows
# \\wsl$\Ubuntu\home\username
```

### Configuration for Path Integration

```ini
# Enable automatic path conversion
wsl-path-conversion = true

# Handle Windows paths in WSL
path-conversion-mode = auto  # auto, windows, linux, none

# Working directory conversion
working-directory = %USERPROFILE%\Projects  # Converts to /mnt/c/Users/username/Projects
```

## GUI Applications in WSL

### WSLg Support (Windows 11 / Windows 10 with updates)

```ini
# Enable GUI application support
wsl-gui-support = true

# X11 forwarding settings
env = DISPLAY=:0
env = WAYLAND_DISPLAY=wayland-0

# Audio support
env = PULSE_RUNTIME_PATH=/mnt/wslg/runtime
```

### Running GUI Applications

```bash
# In WSL terminal
# GUI applications work automatically with WSLg
code .              # Visual Studio Code
firefox            # Firefox browser
gedit              # Text editor
```

### X11 Forwarding (Alternative)

For older Windows versions without WSLg:

```ini
# Install X11 server on Windows (VcXsrv, Xming, etc.)
env = DISPLAY=host.docker.internal:0
env = LIBGL_ALWAYS_INDIRECT=1
```

## Development Environment Setup

### Common Development Tools

```bash
# In WSL terminal - install development tools
sudo apt update
sudo apt install -y git curl wget build-essential

# Install Node.js via nvm
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.0/install.sh | bash
nvm install --lts

# Install Python development tools
sudo apt install -y python3 python3-pip python3-venv

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
```

### Shell Configuration

#### Zsh with Oh My Zsh
```bash
# Install Zsh
sudo apt install zsh

# Install Oh My Zsh
sh -c "$(curl -fsSL https://raw.github.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

# Set as default shell
chsh -s $(which zsh)
```

#### Fish Shell
```bash
# Install Fish
sudo apt-add-repository ppa:fish-shell/release-3
sudo apt update
sudo apt install fish

# Configure in Ghostty
# command = ["wsl.exe", "--", "fish"]
```

### Git Configuration

```bash
# Configure Git for cross-platform development
git config --global core.autocrlf input
git config --global core.filemode false

# Use Windows credential manager
git config --global credential.helper "/mnt/c/Program\ Files/Git/mingw64/libexec/git-core/git-credential-manager-core.exe"
```

## Performance Optimization

### WSL 2 Configuration

Create or edit `%USERPROFILE%\.wslconfig`:

```ini
[wsl2]
# Limit memory usage
memory=8GB

# Limit CPU usage
processors=4

# Enable nested virtualization
nestedVirtualization=true

# Swap file
swap=2GB
swapfile=C:\\temp\\wsl-swap.vhdx

# Network settings
networkingMode=mirrored
dnsTunneling=true
firewall=true
autoProxy=true
```

### Distribution-Specific Settings

Create `/etc/wsl.conf` in your WSL distribution:

```ini
[boot]
# Enable systemd (WSL 0.67.6+)
systemd=true

[network]
# Generate /etc/resolv.conf
generateResolvConf=true

[interop]
# Enable Windows interop
enabled=true
appendWindowsPath=true

[user]
# Default user
default=username

[automount]
# Auto-mount Windows drives
enabled=true
root=/mnt/
options="metadata,umask=22,fmask=11"
```

### Ghostty Performance Settings for WSL

```ini
# Optimize for WSL usage
[wsl]
# Reduce input latency
input-latency-optimization = true

# Optimize rendering for text-heavy workloads
renderer-optimization = text

# Increase buffer sizes for better throughput
pty-buffer-size = 65536
output-buffer-size = 1048576

# Enable fast scrolling
scroll-multiplier = 3
scroll-acceleration = true
```

## Troubleshooting WSL Issues

### Common Problems

#### 1. WSL Not Starting
```powershell
# Check WSL status
wsl --status

# Restart WSL
wsl --shutdown
wsl

# Update WSL
wsl --update
```

#### 2. Network Issues
```bash
# In WSL - fix DNS resolution
sudo rm /etc/resolv.conf
sudo bash -c 'echo "nameserver 8.8.8.8" > /etc/resolv.conf'

# Or use Windows DNS
sudo bash -c 'echo "nameserver $(cat /proc/sys/net/ipv4/ip_forward)" > /etc/resolv.conf'
```

#### 3. File Permission Issues
```bash
# Fix file permissions for cross-platform development
sudo umount /mnt/c
sudo mount -t drvfs C: /mnt/c -o metadata,uid=1000,gid=1000,umask=022,fmask=133
```

#### 4. Performance Issues
```ini
# In Ghostty config - reduce visual effects for better performance
[wsl]
background-opacity = 1.0
background-blur-radius = 0
fps-cap = 30
vsync = false
```

### Debugging WSL Integration

```ini
# Enable WSL debugging in Ghostty
debug-wsl = true
log-level = debug
log-file = %APPDATA%\ghostty\wsl-debug.log

# Test WSL integration
wsl-test-mode = true
```

### Log Analysis
```powershell
# Check Ghostty logs
Get-Content "$env:APPDATA\ghostty\wsl-debug.log" -Tail 50

# Check WSL logs
wsl --debug-shell
dmesg | tail -20
```

## Integration Examples

### Development Workflow Example

```ini
# Ghostty config for full-stack development
shell = wsl:Ubuntu
working-directory = /home/username/projects

# Development environment
env = NODE_ENV=development
env = EDITOR=code
env = BROWSER=firefox

# Key bindings for development workflow
keybind = ctrl+shift+grave=new_tab:wsl:Ubuntu
keybind = ctrl+shift+c=copy_to_clipboard
keybind = ctrl+shift+v=paste_from_clipboard
keybind = f12=new_tab:cmd  # Quick access to Windows terminal

# Font optimized for coding
font-family = "JetBrains Mono"
font-size = 11
font-features = +liga,+calt  # Enable ligatures

# Theme
theme = "solarized-dark"
```

### Docker Development

```bash
# In WSL - Docker setup
sudo usermod -aG docker $USER

# Docker Compose project
cd /home/username/projects/myapp
docker-compose up -d

# Access from Windows browser
# http://localhost:3000
```

### Cross-Platform File Editing

```bash
# Edit Windows files from WSL
code /mnt/c/Users/username/Documents/project/

# Edit WSL files from Windows
# Use \\wsl$\Ubuntu\home\username\project\ in Windows Explorer
```

## Best Practices

### 1. File Organization
- Keep source code in WSL filesystem for better performance
- Use Windows filesystem for large files and documents
- Use symbolic links to bridge between filesystems when needed

### 2. Tool Selection
- Use Linux tools for development (git, node, python, etc.)
- Use Windows tools for GUI applications and Office documents
- Configure tools to work across both environments

### 3. Environment Consistency
- Use dotfiles to maintain consistent shell configuration
- Set up identical development environments across machines
- Use containers for project-specific dependencies

### 4. Performance
- Store frequently accessed files in WSL filesystem
- Use WSL 2 for better performance
- Limit resource usage in `.wslconfig`

## Next Steps

- [Configure Ghostty](configuration.md) for optimal WSL performance
- [Set up shell integration](configuration.md#shell-integration) for enhanced features
- [Troubleshoot issues](troubleshooting.md) if you encounter problems
- [Migrate from Windows Terminal](migration/windows-terminal.md) while preserving WSL settings