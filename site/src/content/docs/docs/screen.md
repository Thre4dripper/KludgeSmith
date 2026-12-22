---
title: Screen
description: Put animations, your own GIFs, a daily card with weather, or a rotation of favourites on the RK S98's 320 × 172 screen from a Mac.
---

![Screen page with the animation library and section filters](../../../assets/screens/screen.jpg)

The S98 has a small **320 × 172** colour screen. The **Screen** page decides what it shows, from four sources:

| Source | What goes on the screen |
|---|---|
| **Library** | One of 172 original animations |
| **Your Image** | Your own picture or GIF |
| **Daily Card** | Today's date your way, with weather and more |
| **Rotation** | Your favourite animations, changing on a schedule |

Only one source is active at a time, and only that source updates the screen. Uploading from a tab makes it the
active source once the upload finishes. The strip at the top of the page always shows what's on the keyboard.

## Library

172 animations in 13 sections: Gaming, Retro, Cinema, Space, Nature, Seasonal, Abstract, Cyber, Cute, Typography,
Minimal, Stoic and Roast. Hover a card to see it move, open it for a large preview, then choose how smooth it
should be:

| Frames | Upload time |
|---|---|
| 4 | about 50 seconds |
| 8 | about 1 min 45 s |
| 12 | about 2 min 35 s |
| 20 | about 4 min 15 s |

Each frame takes about 13 seconds to send. You can also **export** any animation as a `.gif`.

## Your Image

Upload a picture or an animated GIF. KludgeSmith crops it to fit the 320 × 172 screen and converts it to the
format the keyboard uses.

## Daily Card

The S98's own clock screen always shows the date as YYYY-MM-DD. The daily card draws the date the way you want,
as an image on the screen:

- **6 layouts:** Hero, Dashboard, Weather, Split, Minimal and Terminal.
- **12 themes**, or your own accent colour, and **4 fonts:** Rounded, Classic, Serif and Mono.
- **5 date formats:** DD-MM-YYYY, DD.MM.YYYY, DD/MM/YYYY, 21 Dec 2026 or 21 December 2026.
- **Widgets:** weather for a city you choose, sunrise and sunset, moon phase, week and day number, year
  progress, a countdown to a date, and a line of the day.
- **Refresh:** once a day, every 6 hours or every 3 hours, with an optional animated background.

![Daily card editor with a split layout](../../../assets/screens/daily-card.jpg)

Weather comes from [Open-Meteo](https://open-meteo.com), which receives only the coordinates of the city you pick.

## Rotation

Like a wallpaper slideshow for the keyboard. Add animations from the library (or with **Add to rotation** in an
animation's preview), then choose:

- **Shuffle**, where every animation gets a turn before any repeats, or **In order**.
- How often: every hour, every 3 hours, every 6 hours or once a day.
- Smoothness: 4, 8 or 12 frames per animation.

**Next now** skips ahead; **Stop** keeps the current animation on the screen.

![Rotation tab with a list of animations and the schedule](../../../assets/screens/rotation.jpg)

## When uploads happen

- A due update **waits** while the keyboard is unplugged or on Bluetooth, and goes out as soon as it's back on USB.
  Away for days? The daily card is redrawn with that day's date and weather, once.
- While the keyboard is on Bluetooth, its screen keeps the last card it got, so it can show an old date. Its own
  clock page stays right.
- If you unplug the keyboard during an upload, the screen may look half-drawn. The upload finishes by itself when
  you plug back in (a daily card is redrawn for that day), or use **Re-send** on the Overview page or in the menu
  bar.
- Uploads are written to the keyboard's memory, so the schedules are deliberately gentle. Once a day is no concern
  at all.
