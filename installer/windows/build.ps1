# Ghostty Windows Installer Build Script
# Builds the MSI installer using WiX Toolset

param(
    [string]$SourceDir = "..\..\zig-out",
    [string]$OutputDir = ".\output",
    [string]$Version = "1.3.0",
    [switch]$Clean
)

$ErrorActionPreference = "Stop"

Write-Host "=== Ghostty Windows Installer Build ===" -ForegroundColor Cyan
Write-Host ""

# Check if WiX is installed
try {
    $wixVersion = wix --version 2>&1
    Write-Host "✓ WiX Toolset found: $wixVersion" -ForegroundColor Green
} catch {
    Write-Host "✗ WiX Toolset not found!" -ForegroundColor Red
    Write-Host "  Please install WiX from: https://wixtoolset.org/docs/intro/" -ForegroundColor Yellow
    Write-Host "  Or run: dotnet tool install --global wix" -ForegroundColor Yellow
    exit 1
}

# Clean output directory if requested
if ($Clean -and (Test-Path $OutputDir)) {
    Write-Host "Cleaning output directory..." -ForegroundColor Yellow
    Remove-Item -Recurse -Force $OutputDir
}

# Create output directory
if (-not (Test-Path $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir | Out-Null
}

# Verify source directory exists
if (-not (Test-Path $SourceDir)) {
    Write-Host "✗ Source directory not found: $SourceDir" -ForegroundColor Red
    Write-Host "  Please build Ghostty first with: zig build" -ForegroundColor Yellow
    exit 1
}

# Verify ghostty.exe exists
$ghosttyExe = Join-Path $SourceDir "bin\ghostty.exe"
if (-not (Test-Path $ghosttyExe)) {
    Write-Host "✗ ghostty.exe not found at: $ghosttyExe" -ForegroundColor Red
    Write-Host "  Please build Ghostty first with: zig build" -ForegroundColor Yellow
    exit 1
}

Write-Host "✓ Source directory found: $SourceDir" -ForegroundColor Green
Write-Host "✓ Ghostty executable found" -ForegroundColor Green
Write-Host ""

# Check for icon file
$iconFile = "ghostty.ico"
if (-not (Test-Path $iconFile)) {
    Write-Host "⚠ Icon file not found: $iconFile" -ForegroundColor Yellow
    Write-Host "  Creating placeholder icon..." -ForegroundColor Yellow
    # Create a minimal ICO file (you should replace this with actual icon)
    # For now, we'll skip the icon in the build
}

# Build the installer
Write-Host "Building installer..." -ForegroundColor Cyan
Write-Host "  Version: $Version" -ForegroundColor Gray
Write-Host "  Source: $SourceDir" -ForegroundColor Gray
Write-Host "  Output: $OutputDir" -ForegroundColor Gray
Write-Host ""

try {
    # Compile WiX source
    Write-Host "Compiling WiX source..." -ForegroundColor Cyan
    $wixObj = Join-Path $OutputDir "ghostty.wixobj"
    
    $compileArgs = @(
        "build",
        "-arch", "x64",
        "-d", "SourceDir=$SourceDir",
        "-d", "ProductVersion=$Version",
        "-out", (Join-Path $OutputDir "ghostty-$Version-x64.msi"),
        "ghostty.wxs"
    )
    
    Write-Host "Running: wix $($compileArgs -join ' ')" -ForegroundColor Gray
    & wix @compileArgs
    
    if ($LASTEXITCODE -ne 0) {
        throw "WiX build failed with exit code $LASTEXITCODE"
    }
    
    Write-Host ""
    Write-Host "✓ Installer built successfully!" -ForegroundColor Green
    Write-Host ""
    Write-Host "Output: $(Join-Path $OutputDir "ghostty-$Version-x64.msi")" -ForegroundColor Cyan
    
    # Show file size
    $msiFile = Get-Item (Join-Path $OutputDir "ghostty-$Version-x64.msi")
    $sizeMB = [math]::Round($msiFile.Length / 1MB, 2)
    Write-Host "Size: $sizeMB MB" -ForegroundColor Gray
    
} catch {
    Write-Host ""
    Write-Host "✗ Build failed: $_" -ForegroundColor Red
    exit 1
}

Write-Host ""
Write-Host "=== Build Complete ===" -ForegroundColor Green
Write-Host ""
Write-Host "To install, run:" -ForegroundColor Cyan
Write-Host "  msiexec /i $(Join-Path $OutputDir "ghostty-$Version-x64.msi")" -ForegroundColor White
Write-Host ""
Write-Host "Or double-click the MSI file to install." -ForegroundColor Gray
