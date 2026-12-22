---
title: Clock and menu bar
description: Keep the RK S98's screen clock in sync from your Mac, use a 12-hour clock, show volume, CPU and memory, and control the keyboard from the menu bar.
---

## Clock

![Clock and status page](../../../assets/screens/clock.jpg)

The keyboard has its own clock on its screen. KludgeSmith keeps it right:

- **Keep the clock in sync:** once a minute, on the minute, and right after you plug in the keyboard or wake the Mac.
- **12-hour or 24-hour.** The keyboard has no 12-hour setting of its own, so KludgeSmith sends it the time already
  converted. The screen shows no AM or PM.
- **Mac volume:** sent when it changes. Some firmware shows only the volume knob's own level.
- **CPU and memory:** updated with each minute's sync.

:::note[12-hour clock away from USB]
The keyboard keeps counting the time by itself. In 12-hour mode it can show 13:00 after 12:59, and change the date
at noon, until it's back on USB and resynced.
:::

## Menu bar

![KludgeSmith's menu-bar panel](../../../assets/screens/menu-bar.jpg)

The menu-bar icon (a small S98) has quick controls without opening the window: the lighting effect and brightness,
Music Sync on and off, clock sync, 12- or 24-hour, **Re-send** for the screen image, and which keyboard you're
controlling. The icon's screen is filled when a keyboard is connected and hollow when not.

## Keyboard settings

The **Keyboard** page holds settings stored on the keyboard itself: **Lock the Windows key**, **Swap WASD and
arrows**, and **Light sleep**, which turns the lighting off after the keyboard has been idle for 1, 3, 5, 10, 15 or
30 minutes, or never. Light sleep only applies while the keyboard runs wireless: on the USB cable the lights stay
on. It also shows the model, firmware and ID, and has a **Factory reset** that restores the
keyboard's own defaults while keeping your settings in the app.
