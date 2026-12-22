---
title: Troubleshooting
description: Fix common KludgeSmith problems on macOS. Keyboard not detected, Input Monitoring, key remaps not applying, screen glitches and more.
---

## The keyboard isn't detected

- Connect it with a USB cable that carries data. Charge-only cables don't work.
- If KludgeSmith says the keyboard is on **Bluetooth** or the **2.4 GHz dongle**, plug in the cable: settings need USB. See
  [Bluetooth and wireless](/docs/wireless/).
- Check **Input Monitoring** below.

## Input Monitoring is on, but nothing connects

macOS ties the permission to the app's signature, and a build signed differently (a new install, or your own
build) needs it again, even though the old switch still looks on.

1. Open **System Settings → Privacy & Security → Input Monitoring**.
2. Select **KludgeSmith** and remove it with **−**.
3. Reopen KludgeSmith and allow it again. Click **Relaunch** if the app asks.

## My key remaps don't apply

The keyboard is probably in **Mac mode**, which uses a built-in layout that can't be changed. Switch to Windows mode
with <kbd>Fn</kbd> + <kbd>A</kbd>. See [Key mapping](/docs/key-mapping/).

## The screen looks glitched or half-drawn

An upload was probably cut short, for example by unplugging the keyboard. It finishes by itself when you reconnect,
or press **Re-send** on the Overview page or in the menu bar. Only the picture memory is affected.

## The screen still shows an old image

The screen only updates from the **active source** on the Screen page. Check which one is active in the strip at
the top. Updates also wait while the keyboard is unplugged or wireless: they go out when it's back on USB.

## The 12-hour clock shows 13:00, or the date changed at noon

The keyboard was away from USB, so it kept counting the time by itself. Plug it in and the clock resyncs within a
minute.

## The lights turn off

That's **Light sleep**, set on the **Keyboard** page. Choose a longer time or **Never**. It only applies while the
keyboard is wireless: on the USB cable the lights stay on, whatever the setting.

## Something looks wrong with the keyboard

Use **Factory reset** on the **Keyboard** page to restore its defaults. Your settings in the app are kept.

## The app stopped responding

If KludgeSmith ever freezes, it saves a report to `~/Library/Logs/KludgeSmith/`. Please attach it to a
[bug report](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=bug_report.yml).
