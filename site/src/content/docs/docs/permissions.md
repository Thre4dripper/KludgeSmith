---
title: Permissions
description: Why KludgeSmith asks for Input Monitoring, and the audio permissions Music Sync uses, on macOS.
---

## Input Monitoring

**Needed for:** talking to the keyboard at all.

The RK S98's settings channel sits on the same USB interface as its keys. macOS protects that whole interface
with the Input Monitoring permission, so KludgeSmith needs it even though it only uses the settings channel.
**It never reads what you type.**

To check it: **System Settings → Privacy & Security → Input Monitoring**, and make sure **KludgeSmith** is
switched on. App Settings in KludgeSmith shows the current state too.

:::caution[Switched on, but the keyboard still isn't found?]
macOS ties the permission to the app's signature. After installing a build signed differently, the old switch
no longer applies even though it looks on. Select **KludgeSmith** in the list, remove it with **−**, then reopen
KludgeSmith and allow it again.
:::

## Audio for Music Sync

Music Sync asks for audio access the first time you start it:

- **System audio** (what your Mac is playing) uses macOS's system audio recording permission.
- **Microphone** and **Mics on keyboard** use the microphone permission.

Audio is analysed on your Mac to find beats and frequencies. It's never recorded, stored or sent anywhere.

## Open at login

Optional. Turn on **Open at login** in App Settings to keep the clock synced and the menu-bar controls ready from
the moment you log in.
