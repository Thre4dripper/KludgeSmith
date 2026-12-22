# Changelog

All notable changes to KludgeSmith are recorded here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.2] - 2026-12-23

### Added

- Recognises the 2.4 GHz dongle: instead of "Not connected", the app says the keyboard is on the dongle and that
  settings need the USB cable. The dongle has no settings channel, so nothing is ever sent to it.

### Changed

- The docs cover the 2.4 GHz dongle: what works through it and why settings need the cable.

## [0.1.1] - 2026-12-22

### Fixed

- A due daily card or rotation update goes out as soon as the keyboard is on USB, instead of waiting for a key
  press. After days away, the card is redrawn for that day.
- A daily card cut short by unplugging is redrawn for the day when the keyboard is back, instead of finishing with
  its old date and weather.

### Changed

- The repository is now [Thre4dripper/KludgeSmith-MacApp](https://github.com/Thre4dripper/KludgeSmith-MacApp).
  Old links and the update feed redirect.
- **Light sleep** explains that it only applies when wireless: on the USB cable the lights stay on.
- Release builds may take up to 90 minutes, since Apple's notarization can be slow.

## [0.1.0] - 2026-12-22

The first public version.

### Added

- **Lighting:** the keyboard's built-in effects with brightness, speed and editable colour slots, previewed
  live on a drawing of the board.
- **Per-key RGB:** painting, marquee and modifier-click selection, named key groups, stacked layers (solid,
  gradient, rainbow, glow, confetti), undo and redo.
- **Key mapping:** base and Fn layers for the keyboard's Windows mode.
- **Screen:** a library of 172 original animations in 13 sections, including Stoic and Roast; your own
  pictures and GIFs with crop, zoom and frame thinning; a daily card with weather, sunrise and sunset, moon
  phase and countdowns; and a rotation that shuffles favourites on a schedule.
- The chosen screen mode stays until you change it.
- An upload cut short by unplugging the keyboard is finished on reconnect.
- **Clock:** keeps the screen clock in sync, with an optional 12-hour display, plus volume, CPU and memory.
- **Music Sync:** lights the keys to what your Mac is playing or to microphones placed on keys, with stereo,
  virtual speakers, beat, tempo and drop detection, 21 modes, Auto Show and a Reduce flashing setting.
- **Menu-bar panel** for effects, brightness, Music Sync, clock and screen.
- Several keyboards at once, with switching between them.
- Detects a keyboard connected over Bluetooth and explains that settings need the USB cable.
- In-app updates with [Sparkle](https://sparkle-project.org): the app reads a signed appcast on GitHub
  Releases, and a new version downloads and installs with one click.
- Recognises the RK S98 first edition (`0174`) and the S98 ISO (`01BF`). Lighting, the screen and the clock
  work on them; layout-specific pages stay locked until verified.
- Developer ID signing and notarization support: hardened runtime with the app's entitlements, notarization
  with an App Store Connect API key or an Apple ID, and a signed, notarized DMG.
- CI builds and tests every push and pull request.
- Pushing a `v*` tag builds the universal app and creates a draft GitHub Release with the DMG, the zip, a
  fixed-name `KludgeSmith.dmg` for "latest" download links and the signed update feed.
- Website and docs at [kludgesmith.ijlalahmad.dev](https://kludgesmith.ijlalahmad.dev), built with Astro and
  Starlight from `site/` and deployed to Cloudflare Workers: a home page, 15 docs pages with search, a sitemap and
  the changelog.
- `scripts/make-assets.sh` regenerates the README and website images from the app itself, using `--demo`
  snapshots that show no personal settings.
- `--no-keyboard` runs the app without looking for keyboards (UI work, update testing).
- `scripts/setup-signing.sh` walks the maintainer through the Developer ID certificate, the notarization key and
  the update-signing key, and stores them as GitHub secrets.
- `--music-gif <file>` records a short Music Sync animation from a test track through the real engine, for the
  README and website.
- Community files: code of conduct, contributing guide, security policy, support, issue forms and a PR template.

### Changed

- The app is now called **KludgeSmith** (formerly NinetyEight). Your settings move over automatically, but
  macOS asks for **Input Monitoring** again.
- New anvil app icon.

### Security

- Nothing is written to a keyboard until its identity is confirmed: the 6-byte ID it returns to command
  `0x82` must match its model. USB IDs alone aren't trusted, because other brands reuse RK's.
- Updates are checked against an EdDSA signature before they're installed.

[Unreleased]: https://github.com/Thre4dripper/KludgeSmith-MacApp/compare/v0.1.2...HEAD
[0.1.2]: https://github.com/Thre4dripper/KludgeSmith-MacApp/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/Thre4dripper/KludgeSmith-MacApp/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/Thre4dripper/KludgeSmith-MacApp/releases/tag/v0.1.0
