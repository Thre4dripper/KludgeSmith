---
title: Safety
description: "How KludgeSmith protects your Royal Kludge keyboard: identity checks, no firmware changes, and care for its memory."
---

Talking to hardware deserves caution. These rules live in KludgeSmith's code, not in good intentions.

## Identity check first

Before anything is written, the keyboard must answer with the 6-byte ID Royal Kludge lists for its model. USB
vendor and product IDs aren't enough on their own, because other brands reuse RK's. A keyboard that doesn't
identify correctly is left alone.

## Firmware stays untouched

KludgeSmith never updates or changes firmware, and never sends the older Sinowealth commands that have been
reported to brick keyboards with the same USB IDs. Firmware updates are the one thing that can genuinely damage a
keyboard, so they're out of scope.

## Gentle on memory

- Settings are read, edited and written back in one validated step. If a read fails, nothing is written back.
- Music Sync uses a live channel the keyboard never stores, so it can stream all day without wear.
- Screen images are stored in the keyboard's memory, so uploads happen only when you ask or on a gentle schedule.

## Polite uploads

Screen uploads wait while the keyboard is unplugged. If one is cut short by unplugging, it finishes when you
reconnect; a daily card is redrawn for that day rather than finished with an old date. An interrupted upload can leave the screen looking half-drawn, but only the picture memory is
affected, and the next complete upload fixes it.

## If something looks wrong

The **Keyboard** page has a **Factory reset** that restores the keyboard's own defaults for lighting, key maps and
settings. Your settings in the app are kept.

Found something that could put a keyboard at risk? Please report it privately, as described in the
[security policy](https://github.com/Thre4dripper/KludgeSmith-MacApp/blob/main/SECURITY.md).
