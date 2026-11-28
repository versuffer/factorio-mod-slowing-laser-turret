#!/usr/bin/env python3
"""Cut the mod's square thumbnails out of the full-size screenshot.

The turret is found by pixel rule instead of hard-coded coordinates, so the
thumbnails can be regenerated from a new screenshot: a pixel belongs to the
turret when it is dark (max(r, g, b) <= 0.22*255) or warm (r > b + 12), a
column/row counts when it holds at least 3 such pixels, and the box is their
min/max. Both squares are centred on the box centre and cropped without
resampling (the game shows thumbnail.png in the mod list, and the turret must
sit strictly in its centre). Needs Pillow (`PIL`).

Usage:
  python3 thumbnail.py [--source PATH]

  --source  the screenshot to crop (default: ../images/thumbnail.png)

Writes two RGBA squares, relative to this script's folder:
  ../thumbnail.png              639x639, the mod-list thumbnail
  ../images/thumbnail-wide.png  widest centred square that fits the image
                                (largest odd side <= 2*min(cx, W-cx, cy, H-cy);
                                991 for the current screenshot)

The source image is only read; nothing else is modified. If the detected
centre strays more than a pixel from the measured (573.5, 495.5), a warning
with the detected box is printed.

Threshold note: rows 265..267 of the source hold exactly 3 dark pixels (the
head's tip, x 535..537), and the measured box x 409..738, y 265..726 only
reproduces when a row counts from 3 pixels up (a minimum of 4 would give
y 268..726 and throw the centre off by 1.5 pixels).
"""

import argparse
import os

from PIL import Image

DARK_MAX = 0.22 * 255  # max(r, g, b) at or below this counts as dark
WARM_MIN = 12          # r exceeding b by more than this counts as warm
MIN_HITS = 3           # a column/row needs at least this many turret pixels
EXPECTED_CENTRE = (573.5, 495.5)
SMALL_SIDE = 639


def turret_box(image):
    """Return the turret's bounding box (xmin, xmax, ymin, ymax) in `image`."""
    px = image.load()
    width, height = image.size
    cols = [0] * width
    rows = [0] * height
    for y in range(height):
        for x in range(width):
            r, g, b, a = px[x, y]
            if max(r, g, b) <= DARK_MAX or r > b + WARM_MIN:
                cols[x] += 1
                rows[y] += 1
    xs = [x for x, n in enumerate(cols) if n >= MIN_HITS]
    ys = [y for y, n in enumerate(rows) if n >= MIN_HITS]
    return min(xs), max(xs), min(ys), max(ys)


def crop_box(cx, cy, side):
    """Square crop box of `side` pixels centred on (cx, cy)."""
    left = round(cx - side / 2)
    top = round(cy - side / 2)
    return left, top, left + side, top + side


def widest_side(cx, cy, width, height):
    """Largest odd side whose centred square stays inside the image."""
    limit = 2 * min(cx, width - cx, cy, height - cy)
    side = int(limit)
    if side % 2 == 0:
        side -= 1  # keep it odd; floor() would drop a half-pixel centre's fit
    return side


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.dirname(here)
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source", default=os.path.join(root, "images", "thumbnail.png"))
    args = parser.parse_args()

    image = Image.open(args.source)
    width, height = image.size
    xmin, xmax, ymin, ymax = turret_box(image)
    cx = (xmin + xmax) / 2
    cy = (ymin + ymax) / 2
    print("turret box x %d..%d, y %d..%d, centre (%s, %s) in %s" % (xmin, xmax, ymin, ymax, cx, cy, args.source))
    if abs(cx - EXPECTED_CENTRE[0]) > 1 or abs(cy - EXPECTED_CENTRE[1]) > 1:
        print("WARNING: detected centre (%s, %s) is more than a pixel off the measured %s"
              % (cx, cy, EXPECTED_CENTRE))

    wide_side = widest_side(cx, cy, width, height)
    small = crop_box(cx, cy, SMALL_SIDE)
    wide = crop_box(cx, cy, wide_side)
    image.crop(small).save(os.path.join(root, "thumbnail.png"), optimize=True)
    image.crop(wide).save(os.path.join(root, "images", "thumbnail-wide.png"), optimize=True)
    print("wrote ../thumbnail.png", small, image.crop(small).size)
    print("wrote ../images/thumbnail-wide.png", wide, (wide_side, wide_side))


if __name__ == "__main__":
    main()
