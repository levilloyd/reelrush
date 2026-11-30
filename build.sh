#!/bin/bash
# Builds ReelRush.app into ./build using the Swift compiler (no Xcode needed).
set -euo pipefail
cd "$(dirname "$0")"

VERSION=1.1
BUILD_NUMBER=2
APP=build/ReelRush.app
BIN=build/ReelRush
mkdir -p build

echo "▸ Compiling…"
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos13.0" \
    -framework AppKit -framework SpriteKit -framework AVFoundation \
    Sources/ReelRush/*.swift -o "$BIN"

echo "▸ Bundling app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ReelRush"

# App icon (rendered by the game itself)
ICONSET=build/AppIcon.iconset
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
"$BIN" --export-icon build/icon_1024.png
sips -z 1024 1024 build/icon_1024.png --out build/icon_1024.png >/dev/null
for s in 16 32 128 256 512; do
    sips -z $s $s build/icon_1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) build/icon_1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Reel Rush</string>
    <key>CFBundleDisplayName</key><string>Reel Rush</string>
    <key>CFBundleExecutable</key><string>ReelRush</string>
    <key>CFBundleIdentifier</key><string>com.reelrush.game</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.arcade-games</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign --force --deep -s - "$APP" >/dev/null 2>&1 || true

# A zip that's ready to send to friends (see "Sharing" in the README)
ZIP=build/ReelRush-v$VERSION.zip
rm -f build/ReelRush-v*.zip
ditto -c -k --keepParent "$APP" "$ZIP"

# A disk image for GitHub releases: drag the app onto the Applications shortcut.
DMG=build/ReelRush-v$VERSION.dmg
STAGE=build/dmg
rm -rf "$STAGE" build/ReelRush-v*.dmg
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Reel Rush $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

echo "✓ Built $APP  —  run with: open $APP"
echo "✓ Shareable copy: $ZIP"
echo "✓ Disk image: $DMG"
