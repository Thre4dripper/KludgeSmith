---
title: Bluetooth and wireless
description: What works when your Royal Kludge keyboard is on Bluetooth or the 2.4 GHz dongle, and why KludgeSmith needs the USB cable to change settings.
---

Changing settings needs the **USB cable**. Over Bluetooth or the 2.4 GHz dongle, the keyboard only sends
keystrokes, media keys and a battery status. Neither link has a channel for receiving settings, and Royal Kludge's
own Windows software is USB-only for the S98 too.

| On Bluetooth or the dongle | |
|---|---|
| Typing, media keys, volume knob | ✅ Works |
| Lighting, per-key colours, key map and screen image set over USB | ✅ Stored on the keyboard, keep working |
| Light sleep (lights off when idle) | ✅ Only wireless: on the cable the lights stay on |
| The screen clock | ✅ Keeps running; resyncs when back on USB |
| Changing lighting, the screen, the clock or the key map | ❌ Needs USB |
| Music Sync | ❌ Needs USB: about 30 updates a second |

KludgeSmith tells you when your keyboard is connected over Bluetooth or the dongle, instead of reporting it as
missing.

## The 2.4 GHz dongle

The dongle (USB ID `258a:0150`) passes keystrokes on to your Mac, but it doesn't carry the S98's settings channel.
Its only control messages are the dongle's own, including old commands that have been reported to brick keyboards
with these USB IDs, so KludgeSmith never sends anything to it. Use the cable for settings, then switch back to the
dongle: everything you set stays on the keyboard.
