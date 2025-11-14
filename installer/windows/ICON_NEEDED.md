# Icon File Needed

The installer requires a `ghostty.ico` file in this directory.

## Requirements

- Format: ICO (Windows Icon)
- Recommended sizes: 16x16, 32x32, 48x48, 256x256
- Color depth: 32-bit with alpha channel

## Creating the Icon

### From PNG

If you have a PNG logo, you can convert it to ICO:

**Using ImageMagick:**
```powershell
magick convert ghostty.png -define icon:auto-resize=256,128,96,64,48,32,16 ghostty.ico
```

**Using Online Tools:**
- https://convertio.co/png-ico/
- https://www.icoconverter.com/

**Using GIMP:**
1. Open the PNG in GIMP
2. File → Export As
3. Choose .ico format
4. Select multiple sizes

### From SVG

If you have an SVG logo:

```powershell
# Using Inkscape
inkscape ghostty.svg --export-filename=ghostty-256.png --export-width=256 --export-height=256
magick convert ghostty-256.png -define icon:auto-resize=256,128,96,64,48,32,16 ghostty.ico
```

## Temporary Workaround

Until a proper icon is created, the installer will build without an icon. The executable will use the default Windows application icon.

To build without an icon, comment out the icon references in `ghostty.wxs`:

```xml
<!-- <Icon Id="GhosttyIcon" SourceFile="ghostty.ico" /> -->
<!-- <Property Id="ARPPRODUCTICON" Value="GhosttyIcon" /> -->
```

And remove `Icon="GhosttyIcon"` attributes from shortcuts.
