<!--
Thanks for contributing! Please read CONTRIBUTING.md, especially the hardware safety rules.
Keep the pull request focused, and use a Conventional Commit style title, e.g. "feat(screen): add a 30-minute rotation".
-->

## Summary

<!-- What does this change, and why? Link the issue it fixes, e.g. "Fixes #12". -->

## Type of change

- [ ] 🐞 Bug fix
- [ ] ✨ New feature
- [ ] ⌨️ Keyboard support (new model, or verifying an existing one)
- [ ] 🎨 Screen animation(s)
- [ ] ♻️ Refactor (no change in behaviour)
- [ ] 📝 Docs or website
- [ ] 🔧 Build, CI or tooling

## How it was tested

- [ ] `swift test` passes
- [ ] Added or updated unit tests (needed for any change in `Sources/S98Kit`)
- [ ] Tested on a real keyboard: <!-- model, USB product ID, firmware, connection, e.g. "RK S98, 258a:01af, fw 2117, USB" -->
- [ ] Not tested on hardware <!-- that's fine, just say so -->

<!-- For UI changes, add screenshots: `.build/debug/KludgeSmith --snapshot <dir> --demo` renders every page. -->

## Safety checklist

- [ ] Doesn't send the legacy Sinowealth reports 5 or 6, or touch firmware updates
- [ ] Every write goes through the identity check (`0x82` ID must match the model)
- [ ] Profile writes are read-modify-write against a fresh, validated read
- [ ] No loops or timers that write flash (`0x06` per-key colours, screen uploads); animation uses the live `0x08` frame
- [ ] New keyboard models are added as unverified
- [ ] No GPL code (KludgeKnight, Rangoli, OpenRGB …) and no RK files, images or firmware

## Docs

- [ ] Updated the README or other docs if behaviour changed
- [ ] Added an entry under *Unreleased* in `CHANGELOG.md` (if users will notice the change)
