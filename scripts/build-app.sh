#!/usr/bin/env bash
# Build NinetyEight.app (universal: Apple silicon + Intel), sign it, and package a .zip and .dmg.
#
#   scripts/build-app.sh                 # ad-hoc signed, for your own Mac
#   VERSION=1.2.0 scripts/build-app.sh   # set the version shown in Finder / About
#
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="NinetyEight"
BUNDLE_ID="${BUNDLE_ID:-com.ninetyeight.app}"
VERSION="${VERSION:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)}"
VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
DIST="dist"
APP="$DIST/$APP_NAME.app"

echo "▸ Building $APP_NAME $VERSION ($BUILD_NUMBER)"
swift build -c release --arch arm64 --arch x86_64
BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"

echo "▸ Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp Sources/S98Kit/Resources/s98_layout.json "$APP/Contents/Resources/"

ICONSET="$DIST/AppIcon.iconset"
rm -rf "$ICONSET"
swift scripts/make-icon.swift "$ICONSET" >/dev/null
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAudioCaptureUsageDescription</key><string>Music Sync listens to what your Mac is playing to light the keyboard in time with it. Audio never leaves your Mac.</string>
  <key>NSMicrophoneUsageDescription</key><string>Music Sync can use the microphone to light the keyboard in time with music around you. Audio never leaves your Mac.</string>
  <key>NSHumanReadableCopyright</key><string>Unofficial companion app. Not affiliated with RK Royal Kludge.</string>
</dict>
</plist>
PLIST


echo "✓ $APP"
