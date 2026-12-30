#!/usr/bin/env python3
"""Extract a stable, readable accent from a single local wallpaper.

Runs only on an explicit wallpaper change (never a frame loop). Videos are
sampled from one bounded FFmpeg still frame; no looping player is started.
"""
from __future__ import annotations

import colorsys
import sys
from pathlib import Path

from thumbnails.thumbgen import wallpaper_still


def read_wallpaper(path: Path):
    """Return a tiny RGB image from the same frame the picker displays."""
    from PIL import Image

    with Image.open(wallpaper_still(path)) as original:
        original.thumbnail((96, 96))
        return original.convert("RGB")


def main() -> int:
    dual = len(sys.argv) == 3 and sys.argv[1] == "--dual"
    if len(sys.argv) != (3 if dual else 2):
        return 2
    path = Path(sys.argv[2] if dual else sys.argv[1])
    if not path.is_file():
        return 2
    try:
        from PIL import Image
        image = read_wallpaper(path)
        if image is None:
            return 2
        counts = image.quantize(colors=20, method=Image.Quantize.MEDIANCUT)
        palette = counts.getpalette()
        swatches = counts.getcolors(maxcolors=96 * 96) or []
    except (ImportError, OSError, RuntimeError, ValueError):
        return 2

    candidates = []
    for amount, index in swatches:
        rgb = palette[index * 3:index * 3 + 3]
        if len(rgb) != 3:
            continue
        normalized = tuple(channel / 255.0 for channel in rgb)
        hue, saturation, value = colorsys.rgb_to_hsv(*normalized)
        # Include neutral and very bright colors: gray/snow wallpapers must
        # not inherit a blue fallback or a tiny saturated decoration.
        # Area leads: a tiny bright detail must not recolor a whole desktop.
        score = amount * (0.80 + 0.20 * saturation)
        candidates.append((score, hue, saturation, value, tuple(rgb)))

    candidates.sort(key=lambda entry: entry[0], reverse=True)

    def readable(entry):
        if entry is None:
            return (128, 128, 128)
        _, hue, saturation, value, _ = entry
        saturation = min(0.70, saturation)
        value = min(0.85, max(0.48, value))
        return tuple(round(channel * 255)
                     for channel in colorsys.hsv_to_rgb(hue, saturation, value))

    first = candidates[0] if candidates else None
    second = None
    if first is not None:
        # Pick a real second visible color, rather than manufacturing an
        # unrelated complement. A second burgundy/gold region is valid even
        # if it covers less area than the main wallpaper tone.
        scored = []
        for entry in candidates[1:]:
            hue_distance = min(abs(entry[1] - first[1]), 1 - abs(entry[1] - first[1]))
            color_distance = sum((entry[4][i] - first[4][i]) ** 2
                                 for i in range(3)) ** 0.5
            if hue_distance < 0.075 and color_distance < 66:
                continue
            diversity = 0.65 + min(0.9, 3.0 * hue_distance + color_distance / 330)
            scored.append((entry[0] * diversity, entry))
        if scored:
            second = max(scored, key=lambda entry: entry[0])[1]
        elif len(candidates) > 1:
            second = candidates[1]

    first_rgb = readable(first)
    second_rgb = readable(second or first)

    def hex_color(rgb):
        return "#{0:02x}{1:02x}{2:02x}".format(*rgb)

    # Backward compatible: callers not requesting --dual receive exactly the
    # original one-color output. Both colors are from the same bounded read.
    print(hex_color(first_rgb) +
          (" " + hex_color(second_rgb) if dual else ""), flush=True)
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
