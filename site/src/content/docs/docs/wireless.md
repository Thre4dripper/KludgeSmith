---
title: Bluetooth and wireless
description: What works when your Royal Kludge keyboard is on Bluetooth or the 2.4 GHz dongle, and why KludgeSmith needs the USB cable to change settings.
---

Changing settings needs the **USB cable**. Over Bluetooth, the keyboard only sends keystrokes, media keys and a
battery status. It has no channel for receiving settings, and Royal Kludge's own Windows software is USB-only for
the S98 too.

| On Bluetooth | |
|---|---|
| Typing, media keys, volume knob | ✅ Works |
| Lighting, per-key colours, key map and screen image set over USB | ✅ Stored on the keyboard, keep working |
| Light sleep (lights off when idle) | ✅ Only wireless: on the cable the lights stay on |
| The screen clock | ✅ Keeps running; resyncs when back on USB |
| Changing lighting, the screen, the clock or the key map | ❌ Needs USB |
| Music Sync | ❌ Needs USB: about 30 updates a second |

KludgeSmith tells you when your keyboard is connected over Bluetooth, instead of reporting it as missing.

The **2.4 GHz dongle** hasn't been tested yet. If you have one, a report in a
[keyboard support request](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=keyboard_support.yml)
would help.
