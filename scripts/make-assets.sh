#!/usr/bin/env bash
# Regenerates the website and README images from the app itself:
# screenshots (snapshot --demo, read-only, no personal settings), screen-animation GIFs, the Music Sync
# animation (--music-gif, a test track through the real engine), icons,
# the README banner and the social-preview image. Images the site optimises go to site/src/assets/, files that
# need fixed URLs (icons, social preview) to site/public/.
#
#   scripts/make-assets.sh            # needs a keyboard plugged in for "connected" screenshots
#   OFFLINE=1 scripts/make-assets.sh  # without a keyboard
set -euo pipefail
cd "$(dirname "$0")/.."
ASSETS="site/src/assets"
PUBLIC="site/public"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "▸ Building"
swift build -q
echo "▸ Rendering screenshots (read-only, demo settings)"
.build/debug/KludgeSmith --snapshot "$TMP/shots" --demo ${OFFLINE:+--offline} >/dev/null 2>&1

mkdir -p "$ASSETS/screens" "$ASSETS/gifs" "$PUBLIC"
for pair in Overview:overview Lighting:lighting Per-Key_RGB:per-key Screen:screen DailyCard:daily-card \
            Music_Sync:music-sync Key_Mapping:key-mapping Rotation:rotation Clock_and_Status:clock MenuBar:menu-bar; do
  src="$TMP/shots/${pair%%:*}.png"; dst="$ASSETS/screens/${pair##*:}"
  [[ -f "$src" ]] || continue
  if [[ "${pair##*:}" == "menu-bar" ]]; then   # the panel sits in a larger window: cut the margins
    swift scripts/trim-image.swift "$src" "$TMP/menu-trimmed.png" >/dev/null && src="$TMP/menu-trimmed.png"
  fi
  width=1800; [[ "${pair##*:}" == "menu-bar" ]] && width=660
  sips -Z "$width" -s format jpeg -s formatOptions 80 "$src" --out "$dst.jpg" >/dev/null
done
cp "$TMP/shots/gifs/"*.gif "$ASSETS/gifs/"

echo "▸ Music Sync animation"
mkdir -p "$ASSETS/music"
.build/debug/KludgeSmith --music-gif "$ASSETS/music/music-sync.gif" >/dev/null 2>&1

echo "▸ Icons"
swift scripts/make-icon.swift "$TMP/AppIcon.iconset" "$TMP/icon-1024.png" >/dev/null
sips -Z 512 "$TMP/icon-1024.png" --out "$PUBLIC/icon-512.png" >/dev/null
sips -Z 180 "$TMP/icon-1024.png" --out "$PUBLIC/apple-touch-icon.png" >/dev/null
sips -Z 64 "$TMP/icon-1024.png" --out "$PUBLIC/favicon-64.png" >/dev/null
sips -Z 32 "$TMP/icon-1024.png" --out "$PUBLIC/favicon-32.png" >/dev/null
sips -Z 128 "$TMP/icon-1024.png" --out "$ASSETS/logo.png" >/dev/null   # docs header logo

echo "▸ Banner and social preview"
swift scripts/marketing.swift "$TMP/icon-1024.png" "$TMP/shots/Overview.png" "$TMP/marketing"
cp "$TMP/marketing/og-image.jpg" "$PUBLIC/og-image.jpg"
cp "$TMP/marketing/banner.jpg" "$ASSETS/banner.jpg"
du -sh "$ASSETS" "$PUBLIC"
