# Contributing to KludgeSmith

Thanks for wanting to help! KludgeSmith is a volunteer project, and every bug report, test on a real
keyboard, animation and typo fix makes it better.

Please read the [Code of Conduct](CODE_OF_CONDUCT.md) first. In short: be kind.

## 💡 Ways to help

You don't need to write Swift to make a difference.

- **Report bugs.** Use the
  [bug report form](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=bug_report.yml).
  Your app version, macOS version, keyboard model and firmware (on the app's **Keyboard** page) help a lot.
- **Test on your keyboard.** Got an S98 that isn't the US version, or another RK board? Open a
  [keyboard support issue](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=keyboard_support.yml).
  Hardware testers are how new models become supported.
- **Draw animations for the screen library.** The library is drawn in code, so new pieces are welcome as
  pull requests (see [Screen animations](#screen-animations) below).
- **Improve the docs.** The README, this guide and the website copy can always be clearer.
- **Suggest features.** Use the
  [feature request form](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=feature_request.yml).
- **Translations** aren't set up yet. If you'd like to help when they are, say so in an issue.

For anything bigger than a small fix, please open an issue first so we can agree on the approach before you
spend time on it.

## ⚠️ Hardware safety rules (read this first)

KludgeSmith writes to real keyboards that people paid for. A bad write can leave a board in a strange state,
and some vendor commands can brick it. These rules aren't up for debate, and pull requests that break them
won't be merged.

1. **Never send the legacy Sinowealth reports 5 or 6.** OpenRGB has reported that they brick boards sharing
   RK's USB vendor ID `0x258A`. Everything goes through feature report 9.
2. **Never touch firmware updates.** Don't add, call or ship anything that talks to the keyboard's firmware
   updater, and don't ship firmware files.
3. **Every write must pass the identity check.** The 6-byte ID the keyboard returns to command `0x82` must
   match the model's `identity` (see `S98Model` in
   [`Sources/S98Kit/HIDTransport.swift`](Sources/S98Kit/HIDTransport.swift)). USB IDs alone aren't proof:
   other brands reuse RK's vendor and product IDs. `S98Connection.write` already refuses to write before
   `identify()` has succeeded; don't add a path around it.
4. **Profile writes are read-modify-write.** Read the profile (`0x84`), validate it (header echo and the
   `5a a5` marker), change only what you mean to change, and write it back (`0x04`). Never write a profile
   built from scratch, from a status packet or from a short read.
5. **Never animate with `0x06`.** Per-key colours written with `0x06` are saved to flash, so writing them in a
   loop wears the flash out. For anything that moves, use the live `0x08` frame, which isn't stored.
6. **Screen uploads write flash too.** Keep them user-initiated or scheduled (the rotation runs at most
   hourly). No uploads on a timer that fires every few seconds, and no uploads in a loop.
7. **New keyboard models start as unverified.** They're marked `verified: true` only after someone has tested
   them on real hardware.
8. **Keep it clean-room.** Don't copy GPL code: KludgeKnight, Rangoli and OpenRGB are GPL, and KludgeSmith is
   MIT. Don't commit RK's own files, images or firmware. Work facts out yourself (command bytes, IDs,
   behaviour) and say in the pull request how you found them.

If you aren't sure whether a change is safe, ask in the issue before you run it on your own keyboard.

## 🛠️ Development setup

You need **macOS 14 or later** and **Xcode 16 or newer** (CI uses Xcode 27). There are no other dependencies
to install: Swift Package Manager fetches [Sparkle](https://sparkle-project.org) on the first build.

```sh
git clone https://github.com/Thre4dripper/KludgeSmith-MacApp.git
cd KludgeSmith-MacApp

swift build                               # build everything
swift test                                # protocol unit tests (no keyboard needed)
swift run KludgeSmith                     # run the app; it finds any connected keyboard
swift run KludgeSmith --no-keyboard       # run the UI without looking for, or touching, any keyboard
```

Screenshots of every page, rendered read-only with neutral demo settings (handy for pull requests):

```sh
swift build
.build/debug/KludgeSmith --snapshot /tmp/ks-shots --demo             # add --offline to skip keyboards entirely
```

Packaging a real app:

```sh
scripts/build-app.sh                      # → dist/KludgeSmith.app, .zip and .dmg (universal)
INSTALL=1 scripts/build-app.sh            # …and copy it to ~/Applications
```

Talking to a keyboard needs **Input Monitoring** permission. macOS ties that permission to the app's code
signature, so `scripts/build-app.sh` signs local builds with the first *Apple Development* identity in your
keychain if you have one. With a stable identity you only grant the permission once; with ad-hoc signing you
may have to grant it again after each rebuild.

## 🗺️ Project layout

| Path | What's there |
|---|---|
| `Sources/S98Kit/` | Protocol, HID transport, models and screen-image encoding. No UI, and the only part that talks to hardware. |
| `Sources/S98Kit/Resources/s98_layout.json` | Key geometry and factory key maps, generated by `tools/gen_layout.py`. |
| `Sources/KludgeSmith/` | The SwiftUI app: window, menu-bar panel, settings, updates. |
| `Sources/KludgeSmith/Art/` | The screen animation library and its rotation. |
| `Sources/KludgeSmith/DailyCard/` | The daily card and weather. |
| `Sources/KludgeSmith/Lighting/` | Per-key RGB layers. |
| `Sources/KludgeSmith/Music/` | Music Sync: audio capture, analysis and effects. |
| `Sources/KludgeSmith/Views/` | Pages and shared UI pieces. |
| `Tests/S98KitTests/` | XCTest unit tests for the protocol and models. |
| `scripts/build-app.sh` | Builds the universal `.app`, signs, notarizes and packages the `.dmg` and `.zip`. |
| `scripts/make-icon.swift` | Draws the app icon. |
| `scripts/sparkle.swift` | Creates the update signing key and writes the signed appcast. |
| `scripts/make-assets.sh` | Regenerates the screenshots, GIFs, icons and social images used by the README and website. |
| `site/` | The website and docs ([Astro](https://astro.build) + [Starlight](https://starlight.astro.build)), deployed to Cloudflare Workers. |
| `tools/gen_layout.py` | Regenerates the layout JSON from the vendor's files on your own machine. |
| `.github/workflows/` | `ci.yml` (build and test every push and PR), `site.yml` (check and build the website) and `release.yml` (tags → draft releases). |

## 🌐 Website and docs

The website at [kludgesmith.ijlalahmad.dev](https://kludgesmith.ijlalahmad.dev) lives in `site/`. The home page is
built from Astro components, and the docs under `/docs/` are Markdown files in `site/src/content/docs/docs/`,
rendered by Starlight. To fix or add a docs page, edit or add a Markdown file there and list it in the sidebar in
`site/astro.config.mjs`.

```sh
cd site
pnpm install
pnpm dev        # http://localhost:4321, reloads as you edit
pnpm check      # type-check
pnpm build      # → site/dist
```

Cloudflare builds and deploys the site from `main`; pull requests are checked by `site.yml`. Screenshots come from
`scripts/make-assets.sh`, so please don't edit images in `site/src/assets/` by hand.

## ⌨️ Adding another RK keyboard

Many RK boards (S85, N80, M87, N99, M75, R75, R98 Pro and others) appear to use the same report-9 protocol
family. Supporting one is careful data entry, sometimes a few protocol differences (no screen, other
effects), and above all testing on the real thing.

1. **Start with an issue.** File a
   [keyboard support issue](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=keyboard_support.yml)
   with the model, USB product ID, firmware and, ideally, the app's info read. Someone with the keyboard has
   to be willing to test, because nobody can verify a model they don't own.
2. **Find the identity bytes.** These are the 6 bytes the board answers to the info command `0x82`.
   The app only opens keyboards whose product ID is listed in `S98Model.all`, so add an entry with the
   product ID, a name and `verified: false`. Until its `identity` is filled in, only run the app in
   snapshot mode (`--snapshot <dir>`), which never writes: the bytes appear as *ID bytes* on the Keyboard
   page. Then set `identity` to exactly those bytes. Reading `0x82` is harmless; writing to a board you
   haven't identified isn't. If you're unsure, ask in the issue first.
3. **Generate the layout.** Run `tools/gen_layout.py` against the vendor's files on your own machine to
   produce the key geometry and factory key maps. Keep the vendor files in `tools/input/` (it's ignored by
   git) and never commit them.
4. **Keep it locked down.** While a model is unverified, the app only offers lighting, the screen and the
   clock. Key mapping and per-key RGB stay off, because a wrong layout means wrong keys.
5. **Add tests.** At least: the new model accepts only its own ID, and every listed model has a distinct
   ID (see the existing tests in `ProtocolTests.swift`).
6. **Test on hardware, then verify.** Once a tester has confirmed each feature on a real board, flip it to
   `verified: true` in a separate pull request that says who tested it, on which firmware, and how.

## 🎨 Coding style

- **Match what's around you.** Follow the SwiftUI patterns and naming already in the file you're editing.
- **Small, focused types and functions.** If a view grows large, split it into pieces.
- **Keep hardware out of the UI.** Anything that builds packets or talks to a device belongs in `S98Kit`.
- **No new dependencies without discussion.** Open an issue first. The app has exactly one (Sparkle), and
  we'd like to keep it that way.
- **Comments explain why**, especially for protocol quirks and safety checks. Note how you learned a fact
  (measured on firmware 2117, seen in the vendor's config, and so on).
- **User-facing text** is plain, friendly and in British English (colour, behaviour, recognised).

### Screen animations

Library animations are drawn in code (Core Graphics), not stored as image files. Each one is an `ArtPreset`
added in `Sources/KludgeSmith/Art/ArtLibrary.swift`, usually built from a generator in `Generators.swift`.
Keep them original (no logos, game characters or other people's artwork), loop them seamlessly, and remember
the keyboard needs about 180 ms per frame, so short loops with few frames work best.

## 🧪 Testing

- **Run `swift test` before every pull request.** CI runs it too.
- **Protocol changes need unit tests.** Packet layout, parsing, validation, identity checks: if it's in
  `S98Kit`, it should be covered in `Tests/S98KitTests`.
- **UI changes need a screenshot.** Attach the relevant PNG from `--snapshot <dir> --demo` (or a screen
  capture) to your pull request.
- **Tell us what hardware you tried.** If you tested on a keyboard, give the model, USB product ID and
  firmware. If you didn't, say so; that's fine, and we'll find a tester.

## 📝 Commits and pull requests

We use [Conventional Commits](https://www.conventionalcommits.org/), in the imperative mood:

```
feat(screen): add a rotation interval of 30 minutes
fix(app): keep the menu-bar panel open while dragging a slider
test: cover the ISO model's identity bytes
docs: explain how to find a keyboard's USB product ID
ci: cache the Swift build directory
```

Common types: `feat`, `fix`, `refactor`, `perf`, `test`, `docs`, `build`, `ci`, `chore`. Scopes are optional
(`app`, `screen`, `music`, `lighting`, `keymap`, `kit` …).

- **Keep commits small and atomic.** One logical change per commit, each one building and passing tests.
- **Keep pull requests focused.** Unrelated fixes go in their own pull request.
- **Fill in the pull request template**, including the safety checklist.
- **Update the docs** (README, `CHANGELOG.md` under *Unreleased*) when behaviour changes.
- Contributions are released under the project's [MIT licence](LICENSE).

## 🚀 Releases

Releases are made by the maintainer. Signing is set up once with `scripts/setup-signing.sh`, which walks through
the Developer ID certificate, the notarization key and the update-signing key and stores them as repository
secrets.

1. Update `CHANGELOG.md`: move *Unreleased* into a new version section.
2. Tag and push: `git tag vX.Y.Z && git push origin vX.Y.Z`. A suffix such as `v0.2.0-rc.1` makes a
   pre-release.
3. The [release workflow](.github/workflows/release.yml) runs the tests, builds the universal app (signed
   with Developer ID and notarized when the signing secrets are set) and creates a **draft** GitHub Release
   with the `.dmg` and `.zip`.
4. The update zip is signed with the Sparkle EdDSA key and an `appcast.xml` is attached to the release
   (`scripts/sparkle.swift appcast …`).
5. Check the draft, then press **Publish**. Installed copies read the appcast from the latest release, so
   they're offered the update from then on.

Thanks again for helping! 🎉
