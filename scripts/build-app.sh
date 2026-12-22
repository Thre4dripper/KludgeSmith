#!/usr/bin/env bash
# Build KludgeSmith.app (universal: Apple silicon + Intel), sign it, and package a .zip and .dmg.
#
#   scripts/build-app.sh                 # ad-hoc signed, for your own Mac
#   VERSION=1.2.0 scripts/build-app.sh   # set the version shown in Finder / About
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" scripts/build-app.sh
#   INSTALL=1 scripts/build-app.sh       # also copy the app into ~/Applications
#   NOTARIZE=1 SIGN_IDENTITY=... APPLE_ID=... TEAM_ID=... APP_PASSWORD=... scripts/build-app.sh
#                                        # Developer ID + Apple notarization (no Gatekeeper warning)
#   NOTARIZE=1 SIGN_IDENTITY=... NOTARY_KEY=AuthKey.p8 NOTARY_KEY_ID=... NOTARY_ISSUER=... scripts/build-app.sh
#                                        # same, with an App Store Connect API key instead of an Apple ID
#
# Output: dist/KludgeSmith.app, dist/KludgeSmith-<version>.zip, dist/KludgeSmith-<version>.dmg
set -euo pipefail

cd "$(dirname "$0")/.."
APP_NAME="KludgeSmith"
BUNDLE_ID="${BUNDLE_ID:-dev.ijlalahmad.kludgesmith}"
VERSION="${VERSION:-$(git describe --tags --abbrev=0 2>/dev/null | sed 's/^v//' || true)}"
VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
SHORT_VERSION="${VERSION%%-*}"   # Finder and Sparkle want plain numbers: 0.2.0-rc.1 → 0.2.0
# In-app updates (Sparkle): the feed is appcast.xml on the latest GitHub release. Builds without the
# public key (scripts/sparkle-public-key.txt or SPARKLE_PUBLIC_KEY) simply don't offer updates.
REPO="${GITHUB_REPOSITORY:-Thre4dripper/KludgeSmith-MacApp}"
FEED_URL="${SPARKLE_FEED_URL:-https://github.com/$REPO/releases/latest/download/appcast.xml}"
PUBLIC_KEY="${SPARKLE_PUBLIC_KEY:-$(cat scripts/sparkle-public-key.txt 2>/dev/null || true)}"
DIST="dist"
APP="$DIST/$APP_NAME.app"

echo "▸ Building $APP_NAME $VERSION ($BUILD_NUMBER)"
swift build -c release --arch arm64 --arch x86_64
BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"

echo "▸ Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Frameworks"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
# Sparkle (updates). Its XPC services are only needed by sandboxed apps, so they are left out.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
ditto "$BIN_DIR/Sparkle.framework" "$SPARKLE"
rm -rf "$SPARKLE/Versions/B/XPCServices" "$SPARKLE/XPCServices"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/$APP_NAME"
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
  <key>CFBundleShortVersionString</key><string>$SHORT_VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAudioCaptureUsageDescription</key><string>Music Sync listens to what your Mac is playing to light the keyboard in time with it. Audio never leaves your Mac.</string>
  <key>NSMicrophoneUsageDescription</key><string>Music Sync can use the microphone to light the keyboard in time with music around you. Audio never leaves your Mac.</string>
  <key>NSHumanReadableCopyright</key><string>Unofficial app for Royal Kludge keyboards. Not affiliated with RK.</string>
  <key>SUFeedURL</key><string>$FEED_URL</string>
  <key>SUPublicEDKey</key><string>$PUBLIC_KEY</string>
</dict>
</plist>
PLIST

echo "▸ Signing"
# Sparkle's helpers are signed first, inside out, with the same identity as the app.
sign_sparkle() {   # $1 = identity, then extra codesign flags
  local id="$1"; shift
  codesign --force "$@" --sign "$id" "$SPARKLE/Versions/B/Autoupdate"
  codesign --force "$@" --sign "$id" "$SPARKLE/Versions/B/Updater.app"
  codesign --force "$@" --sign "$id" "$SPARKLE"
}
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  # Developer ID: hardened runtime (required for notarization) with the app's entitlements.
  sign_sparkle "$SIGN_IDENTITY" --options runtime --timestamp
  codesign --force --options runtime --timestamp --entitlements scripts/KludgeSmith.entitlements \
    --sign "$SIGN_IDENTITY" "$APP"
else
  # Local builds: prefer a stable identity from your keychain (e.g. the free "Apple Development"
  # certificate Xcode creates). macOS ties privacy permissions such as Input Monitoring to the
  # signature, so a stable identity keeps them across rebuilds. Falls back to ad-hoc.
  LOCAL_ID=""
  if [[ "${LOCAL_SIGN:-1}" == "1" && -z "${CI:-}" ]]; then
    LOCAL_ID="$(security find-identity -v -p codesigning 2>/dev/null | awk '/Apple Development|Developer ID Application/ {print $2; exit}')"
  fi
  if [[ -n "$LOCAL_ID" ]]; then
    echo "  using local signing identity ${LOCAL_ID:0:8}…"
    sign_sparkle "$LOCAL_ID"
    codesign --force --sign "$LOCAL_ID" "$APP"
  else
    sign_sparkle -
    codesign --force --sign - "$APP"   # ad-hoc: runs on this Mac; others approve it once
  fi
fi
codesign --verify --strict "$APP"

notarize() {   # $1 = file to submit (.zip or .dmg)
  if [[ -n "${NOTARY_KEY:-}" ]]; then
    xcrun notarytool submit "$1" --key "$NOTARY_KEY" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER" --wait
  else
    xcrun notarytool submit "$1" --apple-id "$APPLE_ID" --team-id "$TEAM_ID" --password "$APP_PASSWORD" --wait
  fi
}

if [[ "${NOTARIZE:-0}" == "1" ]]; then
  echo "▸ Notarizing the app (this takes a few minutes)"
  NZIP="$DIST/notarize.zip"
  ditto -c -k --keepParent "$APP" "$NZIP"
  notarize "$NZIP"
  xcrun stapler staple "$APP"
  rm -f "$NZIP"
fi

echo "▸ Packaging"
ZIP="$DIST/$APP_NAME-$VERSION.zip"
DMG="$DIST/$APP_NAME-$VERSION.dmg"
rm -f "$ZIP" "$DMG"
ditto -c -k --keepParent "$APP" "$ZIP"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "$APP_NAME" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
rm -rf "$STAGE"
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  # Sign the disk image too, and notarize it, so the download itself passes Gatekeeper.
  codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG"
  if [[ "${NOTARIZE:-0}" == "1" ]]; then
    echo "▸ Notarizing the disk image"
    notarize "$DMG"
    xcrun stapler staple "$DMG"
  fi
fi

if [[ "${INSTALL:-0}" == "1" ]]; then
  mkdir -p "$HOME/Applications"
  rm -rf "$HOME/Applications/$APP_NAME.app"
  cp -R "$APP" "$HOME/Applications/"
  echo "▸ Installed to ~/Applications/$APP_NAME.app"
fi

echo "✓ $APP"
echo "✓ $ZIP"
echo "✓ $DMG"
