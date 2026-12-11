#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/Exotic.app"
ICONSET_DIR="$DIST_DIR/Exotic.iconset"
DMG_STAGING="$DIST_DIR/dmg-staging"
DMG_OUT="$DIST_DIR/Exotic.dmg"

SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
if [ -d "$SDK_PATH" ] && [ ! -d "/Applications/Xcode.app" ]; then
  export SDKROOT="$SDK_PATH"
fi

echo "==> Building Exotic (release arm64)..."
swift build -c release --product ExoticApp --package-path "$ROOT_DIR"

BIN_PATH="$ROOT_DIR/.build/release/ExoticApp"
if [ ! -f "$BIN_PATH" ]; then
  echo "Error: release binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "==> Generating Exotic.icns (3 horizontal purple lines on black)..."
rm -rf "$DIST_DIR"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" <<'SWIFT'
import AppKit
import Foundation

let outDir = CommandLine.arguments[1]
let entries: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in entries {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: px, height: px)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let s = CGFloat(px)
    let inset = s * 0.08
    let bgRect = NSRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = bgRect.width * 0.225

    NSColor.black.setFill()
    NSBezierPath(roundedRect: bgRect, xRadius: corner, yRadius: corner).fill()

    // Subtle hairline border
    NSColor(white: 1.0, alpha: 0.14).setStroke()
    let border = NSBezierPath(roundedRect: bgRect.insetBy(dx: max(0.5, s * 0.004), dy: max(0.5, s * 0.004)), xRadius: corner, yRadius: corner)
    border.lineWidth = max(0.75, s * 0.008)
    border.stroke()

    // Three horizontal purple lines (#7C3AED)
    NSColor(red: 0.486, green: 0.227, blue: 0.929, alpha: 1.0).setFill()
    let barWidth = bgRect.width * 0.56
    let barHeight = max(1.5, bgRect.height * 0.11)
    let barX = bgRect.minX + (bgRect.width - barWidth) / 2
    let barRadius = barHeight / 2
    let yFractions: [CGFloat] = [0.28, 0.50, 0.72]

    for frac in yFractions {
        let cy = bgRect.minY + bgRect.height * frac
        let barRect = NSRect(x: barX, y: cy - barHeight / 2, width: barWidth, height: barHeight)
        NSBezierPath(roundedRect: barRect, xRadius: barRadius, yRadius: barRadius).fill()
    }

    NSGraphicsContext.restoreGraphicsState()

    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent(filename))
}
SWIFT

iconutil -c icns "$ICONSET_DIR" -o "$DIST_DIR/Exotic.icns"
rm -rf "$ICONSET_DIR"

echo "==> Assembling Exotic.app bundle..."
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/Exotic"
cp "$DIST_DIR/Exotic.icns" "$APP_BUNDLE/Contents/Resources/Exotic.icns"

cat > "$APP_BUNDLE/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Exotic</string>
    <key>CFBundleExecutable</key>
    <string>Exotic</string>
    <key>CFBundleIconFile</key>
    <string>Exotic</string>
    <key>CFBundleIdentifier</key>
    <string>com.exotic.macos</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Exotic</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.9.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.games</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Packaging Exotic.dmg..."
mkdir -p "$DMG_STAGING"
cp -R "$APP_BUNDLE" "$DMG_STAGING/Exotic.app"
ln -s /Applications "$DMG_STAGING/Applications"

hdiutil create \
  -volname "Exotic" \
  -srcfolder "$DMG_STAGING" \
  -ov \
  -format UDZO \
  "$DMG_OUT"

rm -rf "$DMG_STAGING"
echo "==> Done: $DMG_OUT"
ls -lh "$DMG_OUT"
