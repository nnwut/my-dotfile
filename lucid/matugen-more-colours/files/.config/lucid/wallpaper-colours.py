#!/usr/bin/env python3
"""wallpaper-colours.py — more source colours from a wallpaper.

matugen extracts at most four source colours from a picture (its
--source-color-index takes 0-3, even though its help says 0-4). the swatches
in Settings -> Colours are not limited to those: this script reads the picture
itself and picks a handful of further, well-separated colours for matugen to
build a palette from (wallpaper-colours.sh runs `matugen color hex` for each).

how: the picture is shrunk to a thumbnail and its pixels are summed per hue
sector (24 sectors, weighted by how vivid each pixel is), so even a small
vivid accent is found, not just the dominant background. the average colour of
each sector with enough pixels is a candidate, plus a few neutral tones from a
quantized pass. candidates too close to matugen's own source colours or to one
another are dropped.

usage: wallpaper-colours.py <image> [exclude-hex...] [--max=N]

prints a compact JSON array of lowercase #rrggbb strings on stdout, most
prominent first. only the picture is read; nothing else is touched.
"""

import colorsys
import json
import math
import sys

from PIL import Image

MAX = 8
# colours closer than this (euclidean distance in rgb, 0-441) count as the same
MIN_DISTANCE = 28
HUES = 24  # 15-degree sectors
MIN_SHARE = 0.0008  # a sector needs 0.08% of the pixels to count
MIN_SAT = 0.18  # a pixel this colourful goes into its hue sector
NEUTRAL_SAT = 0.12  # below this a quantized colour counts as a neutral


def parse_hex(text):
    text = text.strip().lower()
    if len(text) != 7 or not text.startswith("#"):
        return None
    try:
        return tuple(int(text[i:i + 2], 16) for i in (1, 3, 5))
    except ValueError:
        return None


def distance(a, b):
    return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


def pixels(image):
    if hasattr(image, "get_flattened_data"):
        return image.get_flattened_data()
    return list(image.getdata())


def hue_candidates(image):
    """the average colour of each hue sector that has enough vivid pixels."""
    acc = {}
    total = 0
    for r, g, b in pixels(image):
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        total += 1
        if s < MIN_SAT or v < 0.06:
            continue
        weight = (s ** 1.5) * (0.35 + 0.65 * min(v, 0.9))
        sector = int(h * HUES) % HUES
        a = acc.setdefault(sector, [0.0, 0.0, 0.0, 0.0, 0])
        a[0] += weight
        a[1] += r * weight
        a[2] += g * weight
        a[3] += b * weight
        a[4] += 1
    if total == 0:
        return []
    out = []
    for weight, r, g, b, count in acc.values():
        if weight <= 0 or count / total < MIN_SHARE:
            continue
        rgb = (round(r / weight), round(g / weight), round(b / weight))
        _, s, v = colorsys.rgb_to_hsv(*(c / 255 for c in rgb))
        if s < 0.14 or v < 0.07:
            continue
        out.append((weight / total, rgb))
    return out


def neutral_candidates(image):
    """a few greys, so a nearly monochrome picture still has tones to offer."""
    quantized = image.quantize(
        colors=32, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
    )
    palette = quantized.getpalette()
    colours = quantized.getcolors() or []
    total = sum(count for count, _ in colours) or 1
    bins = {}
    for count, index in colours:
        r, g, b = palette[index * 3:index * 3 + 3]
        _, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        if s >= NEUTRAL_SAT or v < 0.08 or v > 0.93:
            continue
        key = min(2, int(v * 3))
        share = count / total
        if key not in bins or share > bins[key][0]:
            bins[key] = (share, (r, g, b))
    return [(share * 0.6, rgb) for share, rgb in bins.values()]


def pick(path, excludes, limit):
    chosen = [c for c in (parse_hex(h) for h in excludes) if c is not None]
    image = Image.open(path).convert("RGB")
    image.thumbnail((160, 160))
    candidates = sorted(hue_candidates(image) + neutral_candidates(image),
                        key=lambda item: -item[0])
    picked = []
    for _, rgb in candidates:
        if any(distance(rgb, c) < MIN_DISTANCE for c in chosen):
            continue
        picked.append(rgb)
        chosen.append(rgb)
        if len(picked) >= limit:
            break
    return ["#%02x%02x%02x" % rgb for rgb in picked]


def main(argv):
    global MAX
    excludes = []
    image = None
    for arg in argv:
        if arg.startswith("--max="):
            try:
                MAX = max(0, min(32, int(arg.split("=", 1)[1])))
            except ValueError:
                pass
        elif image is None:
            image = arg
        else:
            excludes.append(arg)
    if image is None:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    try:
        picked = pick(image, excludes, MAX)
    except OSError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1
    print(json.dumps(picked))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
