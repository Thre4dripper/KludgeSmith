# NinetyEight

A native macOS companion app for the **RK Royal Kludge S98** keyboard (USB `258a:01af`).
The vendor's configuration software is Windows-only, and its web driver lacks the screen clock.
NinetyEight talks to the keyboard directly over USB HID: no driver, no admin rights, no Wine/CrossOver.

> Unofficial and not affiliated with RK Royal Kludge. Use at your own risk.

## Features

| | |
|---|---|
| **Lighting** | 18 built-in effects + per-key custom; brightness, speed, 7 editable colour slots, multicolour |
| **Per-key RGB** | Paint keys on an accurate S98 drawing; presets (rainbow, sunset, ocean, WASD) |
| **Key mapping** | Base and Fn layers, separately for the keyboard's Windows and Mac modes; letters, modifiers, media, mouse buttons |
| **Screen** | Upload pictures and GIFs (crop and zoom, timing-correct frame thinning) |
| **Daily date card** | DD-MM-YYYY (and other formats) on the picture page, refreshed once a day |
| **Clock** | Keeps the screen clock synced; optional **12-hour** display; sends Mac volume / CPU / RAM |
| **Device** | Windows-key lock, WASD/arrow swap, light-sleep timeout, factory reset |
| **Menu bar** | Effect, brightness, 12-hour toggle and clock sync without opening the window |

## Install

1. Download `NinetyEight-<version>.dmg` from [Releases](../../releases) and drag the app to Applications
   (or `~/Applications` if you are not an administrator).
2. If the release is not notarized, macOS blocks the first launch: open **System Settings → Privacy & Security**
   and click **Open Anyway**. Or run `xattr -dr com.apple.quarantine /Applications/NinetyEight.app`.
3. Plug the S98 in **by USB cable** (the settings channel isn't available over Bluetooth or 2.4 GHz).
4. If macOS asks for **Input Monitoring**, allow it. It's only needed on some setups.

## Build from source

Requires Xcode 16 or newer (macOS 14+).

```sh
swift test                         # protocol unit tests
swift run NinetyEight              # run without packaging
scripts/build-app.sh               # → dist/NinetyEight.app, .zip, .dmg (universal, ad-hoc signed)
INSTALL=1 scripts/build-app.sh     # …and copy it to ~/Applications
```

## Releases

Pushing a tag builds and publishes a release with GitHub Actions (`.github/workflows/release.yml`):

```sh
git tag v0.1.0 && git push origin v0.1.0
```

The workflow runs the tests, builds the universal app, and attaches the `.dmg` and `.zip` to a GitHub Release.

**Signing (optional).** Without secrets the app is ad-hoc signed, and users approve it once (see Install).
With an Apple Developer account ($99/year), add these repository secrets and releases are signed with
Developer ID and notarized, so they open without any warning:

| Secret | Value |
|---|---|
| `MACOS_CERT_P12` | base64 of your *Developer ID Application* certificate exported as .p12 |
| `MACOS_CERT_PASSWORD` | the .p12 password |
| `SIGN_IDENTITY` | e.g. `Developer ID Application: Jane Doe (ABCDE12345)` |
| `APPLE_ID` / `TEAM_ID` | your Apple ID e-mail and team ID |
| `APP_PASSWORD` | an app-specific password from appleid.apple.com |

