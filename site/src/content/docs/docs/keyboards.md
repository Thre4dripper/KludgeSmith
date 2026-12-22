---
title: Supported keyboards
description: Which Royal Kludge keyboards work with KludgeSmith on macOS, what each supports, and how to help add yours.
---

KludgeSmith is developed and tested on the **RK S98**. It recognises the other S98 editions, and more Royal Kludge
boards that use the same command family are planned.

| Keyboard | USB ID | Status | What works |
|---|---|---|---|
| RK S98 (US) | `258a:01af` | Tested | Everything |
| RK S98 first edition | `258a:0174` | Recognised | Lighting, screen and clock |
| RK S98 ISO | `258a:01bf` | Recognised | Lighting, screen and clock |
| RK S98 regional versions (TH, RU, JP, ES, FR, KR, TC, DE, POR) | various | Recognised | Lighting, screen and clock |
| RK S85, N80, M87, N99 and other screen models | various | Planned | Not yet |

**Recognised** keyboards speak the same protocol, but their key layout hasn't been checked on a real board yet.
Until it has, the pages that depend on the layout (per-key RGB, key mapping and Music Sync) stay locked, so nothing
lands on the wrong key.

## How a keyboard is checked

USB IDs alone don't prove what a keyboard is: other brands reuse RK's vendor and product IDs. Before writing
anything, KludgeSmith asks the keyboard to identify itself and compares the answer with the ID Royal Kludge lists
for that model. If it doesn't match, the app changes nothing. See [Safety](/docs/safety/).

## Help bring your keyboard to the Mac

Have a recognised or planned keyboard? [Open a keyboard support request](https://github.com/Thre4dripper/KludgeSmith-MacApp/issues/new?template=keyboard_support.yml).
The form asks for the model, USB ID and firmware, which you can find in **System Information → USB** or on
KludgeSmith's **Keyboard** page. Testing on a real board is what moves a keyboard from planned to supported.
