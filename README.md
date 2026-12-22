<div align="center">

<img src="site/public/icon-512.png" width="128" height="128" alt="KludgeSmith icon: a glowing anvil on a keycap">

# KludgeSmith

**Your Royal Kludge keyboard, finally at home on the Mac.**

Lighting, per-key RGB, key mapping, the S98's screen and Music Sync, in a native macOS app.
No driver, no admin rights, no Wine or CrossOver.

[![CI](https://github.com/Thre4dripper/KludgeSmith-MacApp/actions/workflows/ci.yml/badge.svg)](https://github.com/Thre4dripper/KludgeSmith-MacApp/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/Thre4dripper/KludgeSmith-MacApp?color=8c6bff&label=release)](https://github.com/Thre4dripper/KludgeSmith-MacApp/releases/latest)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111?logo=apple)](#-install)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-33d9ff)](LICENSE)
[![PRs welcome](https://img.shields.io/badge/PRs-welcome-ff5abf)](CONTRIBUTING.md)

[**Website**](https://kludgesmith.ijlalahmad.dev) · [**Docs**](https://kludgesmith.ijlalahmad.dev/docs/) · [**Download**](https://github.com/Thre4dripper/KludgeSmith-MacApp/releases/latest) · [**Contribute**](CONTRIBUTING.md) · [**Changelog**](CHANGELOG.md)

<img src="site/src/assets/banner.jpg" alt="KludgeSmith controlling an RK S98: live keyboard drawing with rainbow lighting">

</div>

> [!NOTE]
> KludgeSmith is an independent community project. It is not affiliated with or endorsed by Royal Kludge.

## ✨ Why

Royal Kludge's configuration software only runs on Windows, and running it in CrossOver doesn't work. KludgeSmith
talks to the keyboard itself, over the same USB channel RK's software uses, and wraps it in a proper Mac app.
It's built and tested on the **RK S98**, and grows from there.

## 🎛️ Features

| | |
|---|---|
| 💡 **Lighting** | All 17 built-in effects with brightness, speed and colour slots, previewed live on a drawing of the board |
| 🎨 **Per-key RGB** | Paint keys, drag to select, ⌘/⇧/⌥-click, named key groups, stacked layers (solid, gradient, rainbow, glow, confetti), undo and redo |
| ⌨️ **Key mapping** | Base and Fn layers: letters, modifiers, media keys, mouse buttons |
| 🖼️ **Screen studio** | 172 original animations in 13 sections (yes, including **Roast**), your own pictures and GIFs, a daily card, or a shuffling **rotation** |
| 📅 **Daily card** | The date in any order, weather, sunrise and sunset, moon phase, countdowns; 6 layouts × 12 themes |
| 🕐 **Clock** | Keeps the screen clock synced, with an optional **12-hour** display; sends volume, CPU and memory |
| 🎵 **Music Sync** | Keys light up to whatever your Mac plays: beat, tempo and drop detection, stereo, mics placed on keys, 21 modes and an automatic light show |
| 🧭 **Menu bar** | Effect, brightness, Music Sync, clock and screen controls without opening the window |
| 🔄 **Updates** | New versions install with one click, verified with an EdDSA signature |

## 📸 Screenshots

<table>
  <tr>
    <td width="50%"><img src="site/src/assets/screens/per-key.jpg" alt="Per-key RGB editor with layers"><br><sub><b>Per-key RGB</b>: layers, groups and a brush</sub></td>
    <td width="50%"><img src="site/src/assets/screens/lighting.jpg" alt="Lighting page with effects"><br><sub><b>Lighting</b>: every effect, previewed live</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="site/src/assets/screens/screen.jpg" alt="Screen animation library"><br><sub><b>Screen</b>: 172 animations, your GIFs, rotation</sub></td>
    <td width="50%"><img src="site/src/assets/screens/music-sync.jpg" alt="Music Sync page"><br><sub><b>Music Sync</b>: stereo speakers on the keyboard</sub></td>
  </tr>
</table>

<p align="center">
  <img src="site/src/assets/gifs/synthwave-sunset.gif" width="200" alt="Synthwave Sunset">
  <img src="site/src/assets/gifs/aurora-borealis.gif" width="200" alt="Aurora Borealis">
  <img src="site/src/assets/gifs/digital-rain.gif" width="200" alt="Digital Rain">
  <img src="site/src/assets/gifs/rejected.gif" width="200" alt="Rejected, from the Roast section">
  <br><sub>A few of the screen animations, at the S98's 320 × 172 resolution.</sub>
</p>

### 🎵 Music Sync

<p align="center">
  <img src="site/src/assets/music/music-sync.gif" width="704" alt="Music Sync lighting the RK S98's keys in time with a song: Auto Show, Rain, Energy and Ripple">
  <br><sub>Auto Show, Rain, Energy and Ripple at a song's drop: Music Sync's own engine on a test track, drawn by the app.</sub>
</p>

## ⌨️ Supported keyboards

| Keyboard | Status |
|---|---|
| **RK S98** (US, USB `258a:01af`, firmware 2117) | ✅ Tested: every feature |
| **RK S98** first edition (`0174`), ISO (`01BF`) and regional versions | 🟡 Recognised: lighting, screen and clock. Per-key RGB, key mapping and Music Sync unlock once the layout is verified |
| **RK S85, N80, M87, N99** and other boards of the same family | 🛠️ Planned: [help us test](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=keyboard_support.yml) |

Settings need the **USB cable**: over Bluetooth or the 2.4 GHz dongle the keyboard only sends keystrokes. Lighting, the key map and the
screen image you set over USB stay on the keyboard when you go wireless.

## 📦 Install

1. Download `KludgeSmith.dmg` from [Releases](https://github.com/Thre4dripper/KludgeSmith-MacApp/releases/latest) and drag
   the app to Applications (or `~/Applications` if you're not an administrator).
2. Plug the keyboard in with a USB **data** cable and allow **Input Monitoring** when macOS asks. The settings
   channel shares a USB interface with the keys, and macOS protects the whole interface. KludgeSmith never reads
   what you type.
3. Music Sync asks for **System Audio Recording** (or the microphone) the first time you start it. Audio is analysed
   on your Mac and never stored or sent anywhere.

Updates arrive inside the app: **KludgeSmith → Check for Updates…**, or let it check once a day.

## 🛡️ Safe by design

Talking to hardware deserves care, so these rules live in the code, not in good intentions:

- 🔍 **Identity check first.** Before anything is written, the keyboard must answer with the 6-byte ID RK lists for
  its model. Other brands that reuse RK's USB IDs are left alone.
- 🔒 **Firmware stays untouched.** No firmware updates, and never the legacy Sinowealth commands reported to brick
  boards.
- 🧠 **Gentle on memory.** Settings are read, edited and written back in one validated step. Animations and Music
  Sync use a live channel the keyboard never stores.
- ⏳ **Polite uploads.** Screen uploads are user-initiated or scheduled and wait while the keyboard is unplugged. An
  upload cut short by unplugging finishes when you reconnect, and a daily card is redrawn for that day.

<details>
<summary><b>🔧 How it works</b> (the protocol)</summary>

All settings travel in HID **feature report 9** (520 bytes) on the keyboard's vendor interface:

```
[0x09, cmd, arg1, arg2, count, index, lenLo, lenHi, payload…]
```

| cmd | | payload |
|---|---|---|
| `0x82` | read device info: 6-byte ID + firmware | 10 bytes |
| `0x84` / `0x04` | read / write profile (effect, brightness, speed, toggles) | 128 bytes, ends `5a a5` |
| `0x0a` | write effect colour table (20 effects × 7 RGB) | 420 bytes |
| `0x06` | write per-key colours (planar R, G, B × 126) | 378 bytes |
| `0x03` | write key matrix (`arg1 = table << 2 \| layer`, 126 × u32 BE) | 504 bytes |
| `0x0b` | clock + status: `volume, cpu, mem, yearLE, month, day, hour, min, sec, weekday` | 14 bytes |
| `0x0d` / `0x0c` | screen upload start/finish and 512-byte RGB565 chunks (320 × 172) | |
| `0x08` | live music frame (126 keys × G, R, B), not stored, no acknowledgement | 378 bytes |
| `0x11` | factory reset | 1 byte |

Writes are acknowledged by input report 9 (`09 0a 06 <status>`). On firmware 2117 only `0x82` and `0x84` can be
read back, so the app keeps colours and key maps locally in
`~/Library/Application Support/KludgeSmith/config.json`, like the vendor app.

`tools/gen_layout.py` regenerates `Sources/S98Kit/Resources/s98_layout.json` (key geometry and factory key maps)
from the vendor's own files on your machine; those files are never committed.

</details>

## 🧑‍💻 Build from source

Requires macOS 14 or later and Xcode 16 or newer (CI uses Xcode 27).

```sh
swift test                               # protocol unit tests
swift run KludgeSmith                    # run without packaging
swift run KludgeSmith --no-keyboard      # UI only, never touches a keyboard
scripts/build-app.sh                     # → dist/KludgeSmith.app, .zip and .dmg (universal)
INSTALL=1 scripts/build-app.sh           # …and copy it to ~/Applications
scripts/make-assets.sh                   # regenerate screenshots and images for the README and website
```

Local builds are signed with the first *Apple Development* identity in your keychain, if there is one. macOS ties
the Input Monitoring permission to the signature, so a stable identity keeps it across rebuilds.

<details>
<summary><b>🚀 Releases and signing</b> (for maintainers)</summary>

Every push and pull request is built and tested. Pushing a tag builds a release:

```sh
git tag v0.2.0 && git push origin v0.2.0        # v0.2.0-rc.1 becomes a pre-release
```

The workflow runs the tests, builds the universal app and creates a **draft** GitHub Release with the `.dmg`,
`.zip` and the signed update feed (`appcast.xml`). Check it, then press **Publish**.

Signing needs the repository secrets below. `scripts/setup-signing.sh` walks you through creating the Developer ID
certificate, the notarization key and the update-signing key, and sets the secrets for you.

| Secret | Value |
|---|---|
| `MACOS_CERT_P12` | base64 of your *Developer ID Application* certificate, exported as .p12 |
| `MACOS_CERT_PASSWORD` | the .p12 export password |
| `SIGN_IDENTITY` | e.g. `Developer ID Application: Jane Doe (ABCDE12345)` |
| `NOTARY_KEY_P8`, `NOTARY_KEY_ID`, `NOTARY_ISSUER` | an App Store Connect API key (base64 of the .p8, its key ID, the issuer ID) |
| or `APPLE_ID`, `TEAM_ID`, `APP_PASSWORD` | your Apple ID, team ID and an app-specific password |
| `SPARKLE_PRIVATE_KEY` | the update-signing key from `swift scripts/sparkle.swift keygen <file>`; its public half is committed in `scripts/sparkle-public-key.txt` |

Without the certificate secrets the app is ad-hoc signed and users approve it once in **System Settings → Privacy
& Security**.

</details>

## 🔐 Privacy

No accounts, analytics or telemetry. KludgeSmith only goes online for two optional things: the daily card's
weather from [Open-Meteo](https://open-meteo.com) (it receives the coordinates of the city you pick) and update
checks against this repository's GitHub Releases.

## 🤝 Contributing

Contributions are very welcome, whether it's a bug report, a new screen animation, docs, or testing on a Royal
Kludge keyboard we don't have yet. Start with [CONTRIBUTING.md](CONTRIBUTING.md), and please follow the
[Code of Conduct](CODE_OF_CONDUCT.md). Found a security problem? See [SECURITY.md](SECURITY.md).

## 🙏 Credits

Protocol cross-checked against the community S98 write-ups in
[SpareKey](https://github.com/nateindahood/SpareKey), [RkS98-Studio](https://github.com/Leon2209/RkS98-Studio),
[rk-studio](https://github.com/El-Hondo/rk-studio) and [rk-s98-screen](https://github.com/dowrow/rk-s98-screen).
Music Sync follows the published methods of [LedFx](https://github.com/LedFx/LedFx),
[WLED Sound Reactive](https://github.com/MoonModules/WLED) and
[audio-reactive-led-strip](https://github.com/scottlawsonbc/audio-reactive-led-strip); no code was copied from them.
Updates by [Sparkle](https://sparkle-project.org).

## 📄 Licence

[MIT](LICENSE) © KludgeSmith contributors. Royal Kludge and RK are trademarks of their owner, used here only to
describe compatibility.
