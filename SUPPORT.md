# Getting help

KludgeSmith is a volunteer project, looked after in spare time. We'll help where we can, and good details
make that much quicker.

## 1. Check the docs

- The [README](README.md) covers installing, permissions, supported keyboards and how the app works.
- The website, [kludgesmith.ijlalahmad.dev](https://kludgesmith.ijlalahmad.dev), has a FAQ.

Some common answers:

- **The app can't see my keyboard.** Settings need the **USB cable**. Over Bluetooth the keyboard only sends
  keystrokes; it has no settings channel there. The 2.4 GHz dongle hasn't been tested.
- **It asks for Input Monitoring.** That's needed to reach the keyboard's settings channel, which shares a USB
  interface with its keys. The app never reads keystrokes. After moving to a new build or renaming the app,
  macOS may ask again.
- **Key mapping or per-key RGB is locked.** Those pages stay off on keyboards whose layout hasn't been verified
  yet. Lighting, the screen and the clock still work.

## 2. Search existing issues

Someone may have hit the same thing. Search
[open and closed issues](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues?q=is%3Aissue) first, and add a
👍 or your details to a matching one rather than opening a duplicate.

## 3. Open an issue

- Something broken? Open a
  [bug report](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=bug_report.yml).
- Want KludgeSmith to work with another RK keyboard? Open a
  [keyboard support request](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=keyboard_support.yml).
- Have an idea? Open a
  [feature request](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=feature_request.yml).

Security problems, or anything that could damage a keyboard, should be reported privately instead. See
[SECURITY.md](SECURITY.md).

## What to include

Most of this is on the app's **Keyboard** page:

- **macOS version** (Apple menu → About This Mac) and whether your Mac has Apple silicon or Intel.
- **KludgeSmith version** (KludgeSmith → About KludgeSmith).
- **Keyboard model**, for example RK S98 US or RK S98 ISO.
- **USB product ID**, for example `258a:01af`.
- **Firmware** version shown in the app.
- **Connection type**: USB cable, Bluetooth or 2.4 GHz dongle.
- What you did, what you expected, and what happened instead. Screenshots help.
- If the app froze, any report in `~/Library/Logs/KludgeSmith/`.

Thanks for your patience, and for helping make KludgeSmith better.
