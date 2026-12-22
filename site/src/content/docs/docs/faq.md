---
title: Frequently asked questions
description: Answers about KludgeSmith, the Mac app for Royal Kludge keyboards. Drivers, Bluetooth, permissions, safety and more.
sidebar:
  label: FAQ
---

## Is there Royal Kludge software for Mac?

RK's own configuration software is Windows-only. KludgeSmith is a free, open-source, unofficial macOS app that controls Royal Kludge keyboards such as the RK S98 directly over USB.

## Do I need to install a driver?

No. KludgeSmith uses macOS's built-in USB HID support. No driver, no admin rights, no Wine or CrossOver.

## Does it work over Bluetooth or the 2.4 GHz dongle?

Settings need the USB cable: over Bluetooth or the 2.4 GHz dongle the keyboard only sends keystrokes. Everything you set over USB, including lighting, the key map and the screen image, stays on the keyboard when you go wireless. The app tells you when your keyboard is connected wirelessly.

## Why does it ask for Input Monitoring?

The keyboard's settings channel sits on the same USB interface as its keys, and macOS protects that whole interface. KludgeSmith only uses the settings channel and never reads what you type.

## Can it damage my keyboard?

KludgeSmith never touches firmware and never uses the legacy commands known to brick some boards. It checks the keyboard's identity before every write and avoids anything that would wear out its memory. If something looks off, a factory reset brings the defaults back.

## Is KludgeSmith made by Royal Kludge?

No. It's an independent community project and isn't affiliated with or endorsed by Royal Kludge. Product names are used only to describe compatibility.

## Does it cost anything?

No. KludgeSmith is free and open source under the MIT licence, with no accounts, ads or tracking.

## Which macOS versions does it support?

macOS 14 Sonoma or later, on Apple silicon and Intel Macs.

## Something isn't working

See [Troubleshooting](/docs/troubleshooting/), or [open an issue](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues) on GitHub.
