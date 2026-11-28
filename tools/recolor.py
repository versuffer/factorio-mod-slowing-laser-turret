#!/usr/bin/env python3
"""Recolour the vanilla laser turret and beam sprites for the Slowing Laser Turret mod.

Carried over from prototypes/look/tools/recolor.py (2026-11-28), which the user approved in
game: run as is, it reproduces the approved PNGs pixel for pixel, and it also produces the
technology icon with the item icon's rule (spec 11.3). Needs Pillow (`PIL`).

Usage:
  python3 recolor.py [--game-data PATH] [--out DIR]

  --game-data  the game's `data/` folder (default: the local Steam install)
  --out        output folder; writes beam/, turret/, icons/ and technology/ under it
               (default: ../graphics, the mod's graphics folder)

The game's own files are only read; nothing under the game folder is modified.

Rules (spec.md, section 7):
  beam body and end  every pixel with saturation >= 0.15 takes hue 205 deg; saturation and value
                     are kept, so the near-white core stays white and the beam keeps its volume
  muzzle glow        every pixel takes hue 205 deg, value x 1.3
  head, "winter"     warm pixels (hue <= 65 deg, saturation >= 0.28, value >= 0.15) -> hue 210 deg,
                     saturation at least 0.42 (x 0.9), value x 1.05
                     pale pixels (value >= 0.55, saturation < 0.22) -> x (0.80, 0.91, 1.00)
                     everything else -> x (0.90, 0.98, 1.10)
  item and technology icon
                     warm pixels (hue 5..60 deg, saturation >= 0.28, value >= 0.2) -> hue 215 deg,
                     saturation x 0.55, value x 1.08; everything else -> x (0.93, 0.99, 1.07)
"""

import argparse
import colorsys
import os

from PIL import Image

DEFAULT_DATA = "/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data"
TURRET_DIR = "base/graphics/entity/laser-turret"
ICON_DIR = "base/graphics/icons"
TECH_DIR = "base/graphics/technology"


def hsv(r, g, b):
    return colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)


def rgb(h, s, v):
    r, g, b = colorsys.hsv_to_rgb(h, s, v)
    return int(r * 255 + 0.5), int(g * 255 + 0.5), int(b * 255 + 0.5)


def clamp(value):
    return min(255, int(value))


def recolour(path, out_path, rule):
    image = Image.open(path).convert("RGBA")
    px = image.load()
    width, height = image.size
    for y in range(height):
        for x in range(width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            px[x, y] = rule(r, g, b, a)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    image.save(out_path)
    print("wrote", out_path, image.size)


def beam_rule(r, g, b, a):
    h, s, v = hsv(r, g, b)
    if s < 0.15:
        return (r, g, b, a)
    return rgb(205 / 360, s, v) + (a,)


def glow_rule(r, g, b, a):
    h, s, v = hsv(r, g, b)
    return rgb(205 / 360, s, min(1.0, v * 1.3)) + (a,)


def head_rule(r, g, b, a):
    h, s, v = hsv(r, g, b)
    if h <= 65 / 360 and s >= 0.28 and v >= 0.15:
        return rgb(210 / 360, min(1.0, max(0.42, s * 0.9)), min(1.0, v * 1.05)) + (a,)
    if v >= 0.55 and s < 0.22:
        return (int(r * 0.80), int(g * 0.91), clamp(b * 1.0), a)
    return (clamp(r * 0.90), clamp(g * 0.98), clamp(b * 1.10), a)


def icon_rule(r, g, b, a):
    h, s, v = hsv(r, g, b)
    if 5 / 360 <= h <= 60 / 360 and s >= 0.28 and v >= 0.2:
        return rgb(215 / 360, min(1.0, s * 0.55), min(1.0, v * 1.08)) + (a,)
    return (clamp(r * 0.93), clamp(g * 0.99), clamp(b * 1.07), a)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--game-data", default=DEFAULT_DATA)
    parser.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "graphics"))
    args = parser.parse_args()
    turret = os.path.join(args.game_data, TURRET_DIR)
    icons = os.path.join(args.game_data, ICON_DIR)
    technology = os.path.join(args.game_data, TECH_DIR)

    recolour(os.path.join(turret, "laser-body.png"), os.path.join(args.out, "beam", "beam-body.png"), beam_rule)
    recolour(os.path.join(turret, "laser-end.png"), os.path.join(args.out, "beam", "beam-end.png"), beam_rule)
    recolour(os.path.join(turret, "laser-turret-shooting-light.png"),
             os.path.join(args.out, "turret", "head-shooting-light.png"), glow_rule)
    recolour(os.path.join(turret, "laser-turret-shooting.png"),
             os.path.join(args.out, "turret", "head-shooting.png"), head_rule)
    recolour(os.path.join(turret, "laser-turret-raising.png"),
             os.path.join(args.out, "turret", "head-raising.png"), head_rule)
    recolour(os.path.join(icons, "laser-turret.png"), os.path.join(args.out, "icons", "icon.png"), icon_rule)
    recolour(os.path.join(technology, "laser-turret.png"),
             os.path.join(args.out, "technology", "technology.png"), icon_rule)


if __name__ == "__main__":
    main()
