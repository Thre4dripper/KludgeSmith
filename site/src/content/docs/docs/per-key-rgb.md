---
title: Per-key RGB
description: "Design per-key RGB lighting for the RK S98 on a Mac: select keys, stack layers of colours, gradients and rainbows, with undo."
---

![Per-key RGB editor with layers and a selected WASD cluster](../../../assets/screens/per-key.jpg)

Per-key RGB lets you set the colour of every key. Your design is saved to the keyboard as the **Per-Key Custom**
effect.

## Selecting keys

- **Click** a key to select it, or **drag** a box over several keys.
- <kbd>⌘</kbd>-click or <kbd>⇧</kbd>-click adds or removes a single key.
- <kbd>⌘</kbd>-drag or <kbd>⇧</kbd>-drag adds to the selection, <kbd>⌥</kbd>-drag removes from it.
- **All**, **None** and **Invert** buttons, and a **Groups** menu: Letters, Numbers, F-row, Modifiers, Arrows,
  WASD, Numpad and Editing keys.

## Layers

Make a layer from the selected keys and choose how it's filled:

| Fill | What it does |
|---|---|
| Solid | One colour |
| Gradient | Two colours blended across the layer, at an angle you choose |
| Rainbow | The colour wheel across the layer, at an angle you choose |
| Glow | One colour in the middle of the layer, blending to a second at its edges |
| Confetti | Scattered colours, different on each key |
| Painted | Colours you set key by key; unpainted keys use the layer's colour |

Layers stack: **the top layer wins** where layers overlap, so a glowing WASD layer sits on top of a rainbow base.
Show, hide, rename and reorder layers, and set a **base colour** for keys that are in no layer.

Undo and redo with <kbd>⌘</kbd><kbd>Z</kbd> and <kbd>⇧</kbd><kbd>⌘</kbd><kbd>Z</kbd>.

:::note
Per-key RGB is available on keyboards whose layout KludgeSmith has verified. See
[Supported keyboards](/docs/keyboards/).
:::
