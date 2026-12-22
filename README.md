# KludgeSmith

A native macOS app for **Royal Kludge** keyboards, built around the **RK S98** and its screen.
RK's configuration software is Windows-only. KludgeSmith talks to the keyboard directly over USB HID:
no driver, no admin rights, no Wine or CrossOver.

> Unofficial and not affiliated with RK Royal Kludge. Use at your own risk.

## Features

| | |
|---|---|
| **Lighting** | The keyboard's built-in effects with brightness, speed and editable colour slots, previewed live on a drawing of the board |
| **Per-key RGB** | Paint keys, select with a marquee or ⌘/⇧/⌥-click, named key groups, stacked layers (solid, gradient, rainbow, glow, confetti), undo and redo |
| **Key mapping** | Base and Fn layers for the keyboard's Windows mode: letters, modifiers, media keys, mouse buttons |
| **Screen** | 172 original animations in 13 sections, your own pictures and GIFs (crop, zoom, frame thinning), a daily card, or a rotation that shuffles your favourites on a schedule |
| **Daily card** | Date in any order (e.g. DD-MM-YYYY), weather, sunrise and sunset, moon phase, countdowns; 6 layouts and 12 themes |
| **Clock** | Keeps the screen clock synced, with an optional **12-hour** display; shows your Mac's volume, CPU and memory |
| **Music Sync** | Lights the keys to whatever your Mac is playing, or to microphones placed on keys: beat, tempo and drop detection, stereo, 21 modes including an automatic light show, and a Reduce flashing setting |
| **Menu bar** | Effect, brightness, Music Sync, clock and screen controls without opening the window |
| **Several keyboards** | Every connected keyboard is listed and can be switched between |

## Supported keyboards

| Keyboard | Status |
|---|---|
| RK S98 (US, USB `258a:01af`, firmware 2117) | Tested: every feature |
| RK S98 regional versions | Recognised. Lighting, screen and clock work; key mapping and per-key RGB stay locked until their layouts are verified |

Settings need the **USB cable**. Over Bluetooth the S98 only sends keystrokes; it has no settings channel there.
Lighting, the key map and the screen image you set over USB stay on the keyboard when you go wireless.

## Install

1. Download `KludgeSmith-<version>.dmg` from [Releases](../../releases) and drag the app to Applications
   (or `~/Applications` if you are not an administrator).
2. If a release is not notarized, macOS blocks the first launch: open **System Settings → Privacy & Security**
   and click **Open Anyway**.
3. Plug the keyboard in by USB cable and allow **Input Monitoring** when asked. The keyboard's settings channel
   shares a USB interface with its keys, and macOS protects that whole interface. The app never reads keystrokes.
4. Music Sync asks for **System Audio Recording** (or the microphone) the first time you start it.
   Audio is analysed on your Mac and never stored or sent anywhere.

## Build from source

Requires macOS 14 or later and Xcode 16 or newer (CI uses Xcode 27).

```sh
swift test                         # protocol unit tests
swift run KludgeSmith              # run without packaging
scripts/build-app.sh               # → dist/KludgeSmith.app, .zip and .dmg (universal)
INSTALL=1 scripts/build-app.sh     # …and copy it to ~/Applications
```

Local builds are signed with the first *Apple Development* identity in your keychain, if there is one.
macOS ties the Input Monitoring permission to the signature, so a stable identity keeps it across rebuilds.

## Releases

Every push and pull request is built and tested (`.github/workflows/ci.yml`). Pushing a tag builds a release
(`.github/workflows/release.yml`):

```sh
git tag v0.2.0 && git push origin v0.2.0        # v0.2.0-rc.1 becomes a pre-release
```

The workflow runs the tests, builds the universal app and creates a **draft** GitHub Release with the `.dmg` and
`.zip` attached. Check it, then press **Publish**.

**Signing (optional).** Without secrets the app is ad-hoc signed, and users approve it once (see Install).
With an Apple Developer account, add these repository secrets and releases are signed with Developer ID and
notarized, so they open without a warning:

| Secret | Value |
|---|---|
| `MACOS_CERT_P12` | base64 of your *Developer ID Application* certificate, exported as .p12 |
| `MACOS_CERT_PASSWORD` | the .p12 export password |
| `SIGN_IDENTITY` | e.g. `Developer ID Application: Jane Doe (ABCDE12345)` |
| `NOTARY_KEY_P8`, `NOTARY_KEY_ID`, `NOTARY_ISSUER` | an App Store Connect API key (base64 of the .p8, its key ID, the issuer ID) |
| or `APPLE_ID`, `TEAM_ID`, `APP_PASSWORD` | your Apple ID, team ID and an app-specific password from appleid.apple.com |

## How it works

All settings travel in HID **feature report 9** (520 bytes) on the keyboard's vendor interface:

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
| `0x0d` / `0x0c` | screen upload start/finish and 512-byte RGB565 chunks (320 × 172) | |
| `0x08` | live music frame (126 keys × G, R, B), not stored, no acknowledgement | 378 bytes |
| `0x11` | factory reset | 1 byte |

Writes are acknowledged by input report 9 (`09 0a 06 <status>`). On firmware 2117 only `0x82` and `0x84`
can be read back, so the app keeps colours and key maps locally
(`~/Library/Application Support/KludgeSmith/config.json`), like the vendor app.

### Safety rules built into the app

- Never touches the firmware updater or the legacy Sinowealth reports 5/6.
- Profile changes are read-modify-write against a fresh, validated read (header echo + `5a a5` marker);
  status packets and short reads are never treated as data.
- Key maps start from the factory defaults; the Fn key can't be remapped, and a near-empty base layer is refused.
- Slider changes are coalesced before writing. Screen uploads are user-initiated or scheduled (at most hourly),
  wait while the keyboard is unplugged or asleep, and an upload cut short by unplugging is finished on reconnect.
- Music Sync uses the live frame command, which the keyboard does not store, so it causes no flash wear.

`tools/gen_layout.py` regenerates `Sources/S98Kit/Resources/s98_layout.json` (key geometry and factory key maps)
from the vendor's `KB.ini` and web-driver defaults on your own machine.

## Privacy

No accounts, analytics or telemetry. The only network request is the optional daily-card weather from
[Open-Meteo](https://open-meteo.com), which receives the coordinates of the city you choose.

## Credits

Protocol cross-checked against the community S98 write-ups in
[SpareKey](https://github.com/nateindahood/SpareKey), [RkS98-Studio](https://github.com/Leon2209/RkS98-Studio),
[rk-studio](https://github.com/El-Hondo/rk-studio) and [rk-s98-screen](https://github.com/dowrow/rk-s98-screen).
Music Sync follows the published methods of [LedFx](https://github.com/LedFx/LedFx),
[WLED Sound Reactive](https://github.com/MoonModules/WLED) and
[audio-reactive-led-strip](https://github.com/scottlawsonbc/audio-reactive-led-strip); no code was copied from them.

## License

MIT
