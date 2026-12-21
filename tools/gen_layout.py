#!/usr/bin/env python3
"""Generate Sources/S98Kit/Resources/s98_layout.json.

Inputs (not committed, they come from the vendor software on your own machine):
  --kbini     Dev/01AF/KB.ini from the Windows "RK Keyboard Software" install
  --keymaps   default key matrices extracted from the vendor web driver (s98_keymaps.json:
              {"win_base": [[name, value], ...], "win_fn1": ..., "mac_base": ..., ...})

Output: key geometry (on-screen rectangles + matrix index) and the factory key matrices
for both tables (Windows, Mac) and all four layers (base, Fn1, Fn2, tap).
"""
import argparse
import json
import re

LABELS = {
    "ESC": "Esc", "TILDE": "`", "TAB": "Tab", "CAPSLOCK": "Caps", "L_SHIFT": "Shift", "L_CTRL": "Ctrl",
    "L_WIN": "Win", "L_ALT": "Alt", "SPACEBAR": "Space", "R_ALT": "Alt", "R_WIN": "Win", "R_CTRL": "Ctrl",
    "R_SHIFT": "Shift", "Fn1": "Fn", "ENTER": "Enter", "BACKSPACE": "Backspace", "MINUS": "-",
    "EQUAL": "=", "L_BRACKET": "[", "R_BRACKET": "]", "BACKSLASH": "\\", "SEMICOLON": ";",
    "QUOTATION": "'", "COMMA": ",", "PERIOD": ".", "SLASH": "/", "UP": "↑", "DOWN": "↓",
    "LEFT": "←", "RIGHT": "→", "DEL": "Del", "HOME": "Home", "PAGEUP": "PgUp", "PAGEDOWN": "PgDn",
    "END": "End", "INS": "Ins", "Underscore": "-", "EqualSign": "=", "NUM_DIV": "/", "NUM_MUL": "*",
    "L_Brackets": "[", "R_Brackets": "]", "Slash": "\\", "Semicolon": ";", "Quotation": "'",
    "Interrogation": "/", "UpArrow": "↑", "DownArrow": "↓", "LeftArrow": "←", "RightArrow": "→",
    "NUM_DOT": ".", "PGUP": "PgUp", "PGDN": "PgDn", "NUMLOCK": "Num", "NUM_SLASH": "/", "NUM_ASTERISK": "*",
    "NUM_MINUS": "-", "NUM_PLUS": "+", "NUM_ENTER": "Enter", "NUM_PERIOD": ".",
}


def label_for(name):
    n = name[4:] if name.startswith("KEY_") else name
    if n in LABELS:
        return LABELS[n]
    m = re.fullmatch(r"NUM_(\d)", n)
    if m:
        return m.group(1)
    return n


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--kbini", required=True)
    ap.add_argument("--keymaps", required=True)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()

    maps = json.load(open(a.keymaps))
    win_base = maps["win_base"]

    keys = []
    section = None
    for raw in open(a.kbini, encoding="utf-8", errors="replace"):
        line = raw.strip()
        if line.startswith("["):
            section = line
            continue
        if section != "[KEY]" or not re.match(r"K\d+=", line):
            continue
        parts = [p.strip() for p in line.split("=", 1)[1].split(",")]
        x1, y1, x2, y2 = (int(v) for v in parts[:4])
        index = int(parts[-1])
        if x2 - x1 <= 0:  # virtual keys (no cap on the board)
            continue
        name = win_base[index][0]
        keys.append({"index": index, "name": name, "label": label_for(name),
                     "x": x1, "y": y1, "w": x2 - x1, "h": y2 - y1})

    def table(prefix):
        return [[int(v or 0) for _, v in maps[f"{prefix}_{layer}"][:126]]
                for layer in ("base", "fn1", "fn2", "tap")]

    names = {}
    for k in maps:
        for name, v in maps[k][:126]:
            if v:
                names[str(v)] = name

    out = {"device": "RK S98 (258a:01af)", "matrixSize": 126, "keys": keys,
           "defaults": {"win": table("win"), "mac": table("mac")}, "names": names}
    json.dump(out, open(a.out, "w"), indent=1)
    print(f"{len(keys)} keys -> {a.out}")


if __name__ == "__main__":
    main()
