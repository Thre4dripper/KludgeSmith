---
title: Install KludgeSmith
description: Download KludgeSmith for macOS, open it for the first time, connect your Royal Kludge keyboard and keep the app up to date.
sidebar:
  label: Install
---

KludgeSmith runs on **macOS 14 Sonoma or later**, on Apple silicon and Intel Macs.

## Download

1. Download `KludgeSmith.dmg` from the [latest release on GitHub](https://github.com/Thre4dripper/KludgeSmith-MacApp/releases/latest).
2. Open the disk image and drag **KludgeSmith** to **Applications**. If you're not an administrator on your Mac,
   drag it to the **Applications** folder inside your home folder (`~/Applications`) instead. The app needs no
   admin rights.
3. Open KludgeSmith.

:::note[If macOS says it can't check the app]
If macOS blocks the first launch, open **System Settings → Privacy & Security**, scroll to the message about
KludgeSmith and click **Open Anyway**. You only need to do this once.
:::

## Connect your keyboard

Plug the keyboard into your Mac with a USB cable that carries data. Some cables only charge, and the keyboard
won't appear with those.

The first time, macOS asks to allow **Input Monitoring**. Allow it: the keyboard's settings channel shares a USB
interface with its keys, and macOS protects that whole interface. KludgeSmith never reads what you type. See
[Permissions](/docs/permissions/) for details.

Once connected, the Overview page shows a live drawing of your keyboard, its firmware and the current lighting.

## Updates

KludgeSmith updates itself. Choose **KludgeSmith → Check for Updates…**, or turn on **Check automatically** in
**App Settings** to check once a day. A new version downloads, has its signature checked, installs and relaunches
with one click.

## Uninstall

Quit KludgeSmith and move it to the Bin. Its settings live in `~/Library/Application Support/KludgeSmith/`; delete
that folder too to remove everything. Anything you saved to the keyboard (lighting, key map, screen image) stays
on the keyboard.
