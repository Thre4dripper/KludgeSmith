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

## How it works

All settings travel in HID **feature report 9** (519 bytes) on the keyboard's vendor interface:

```
[0x09, cmd, arg1, arg2, count, index, lenLo, lenHi, payload…]
```

| cmd | | payload |
|---|---|---|
| `0x82` | read device info / firmware | 10 bytes |
| `0x84` / `0x04` | read / write profile (effect, brightness, speed, toggles) | 128 bytes, ends `5a a5` |
| `0x0a` | write effect colour table (20 effects × 7 RGB) | 420 bytes |
| `0x06` | write per-key colours (planar R, G, B × 126) | 378 bytes |
| `0x03` | write key matrix (`arg1 = table << 2 \| layer`, 126 × u32 BE) | 504 bytes |
| `0x0b` | clock + status: `volume, cpu, mem, yearLE, month, day, hour, min, sec, weekday` | 14 bytes |
| `0x0d` / `0x0c` | screen upload start/finish and 512-byte RGB565 chunks | |
| `0x11` | factory reset | 1 byte |

Writes are acknowledged by input report 9 (`09 0a 06 <status>`). On firmware 2117 only `0x82` and `0x84`
can be read back, so the app keeps colours and key maps locally (in
`~/Library/Application Support/NinetyEight/config.json`), just like the vendor app.

### Safety rules built into the app

- Never touches the firmware updater or the legacy Sinowealth reports 5/6.
- Profile changes are read-modify-write against a fresh, validated read (header echo + `5a a5` marker);
  status packets and short reads are never treated as data.
- Key maps start from the factory defaults; the Fn key can't be remapped, and a near-empty base layer is refused.
- Slider changes are coalesced before writing; screen uploads are user-initiated or at most daily.

`tools/gen_layout.py` regenerates `Sources/S98Kit/Resources/s98_layout.json` (key geometry and factory key maps)
from the vendor's `KB.ini` and web-driver defaults on your own machine.

## Credits

Protocol cross-checked against the community S98 write-ups in
[SpareKey](https://github.com/nateindahood/SpareKey), [RkS98-Studio](https://github.com/Leon2209/RkS98-Studio),
[rk-studio](https://github.com/El-Hondo/rk-studio) and [rk-s98-screen](https://github.com/dowrow/rk-s98-screen).

## License

MIT
