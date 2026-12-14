#!/usr/bin/env python3
"""Paints the grass tuft cards used by GrassSystem (CFG.Cards.Textures).

    python3 roblox/tools/paint_grass_tufts.py

Writes roblox/assets/grass/tuft1..4.png: 256x128, about fourteen short blades
each, near-white on transparent so the game can tint them to the ground colour.
Roots are darker than tips, which reads as depth once tinted. Transparent
pixels keep the blade colour, so edges do not pick up a dark fringe.
"""
import os
import random

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "grass")
W, H, SS = 256, 128, 4  # final size and supersampling


def blade(draw, shade, x, height, width, lean, curve, tone):
    """One tapered, curved blade as a polygon from the root at the bottom edge to a point."""
    steps = 10
    left, right = [], []
    for i in range(steps + 1):
        t = i / steps
        y = H * SS - t * height
        cx = x + lean * t + curve * t * t
        half = width * (1 - t) ** 0.8 / 2
        left.append((cx - half, y))
        right.append((cx + half, y))
    poly = left + right[::-1]
    draw.polygon(poly, fill=255)
    # tone per blade and a root-to-tip gradient: drawn as bands of the same polygon
    for i in range(steps):
        t0 = i / steps
        band = [left[i], left[i + 1], right[i + 1], right[i]]
        value = int(255 * tone * (0.58 + 0.42 * (t0 + 0.5 / steps)))
        shade.polygon(band, fill=value)


def tuft(seed, count):
    rng = random.Random(seed)
    alpha = Image.new("L", (W * SS, H * SS), 0)
    tone = Image.new("L", (W * SS, H * SS), 255)
    da, dt = ImageDraw.Draw(alpha), ImageDraw.Draw(tone)
    order = []
    for i in range(count):
        x = (0.06 + 0.88 * (i + rng.random() * 0.8) / count) * W * SS
        height = (0.45 + 0.52 * rng.random() ** 0.8) * H * SS
        order.append((height, x))
    order.sort(reverse=True)  # tall blades first, short ones in front
    for height, x in order:
        width = (0.035 + 0.03 * rng.random()) * W * SS
        lean = (rng.random() - 0.5) * 0.16 * W * SS
        curve = (rng.random() - 0.5) * 0.14 * W * SS
        blade(da, dt, x, height, width, lean, curve, 0.8 + 0.2 * rng.random())
    alpha = alpha.resize((W, H), Image.LANCZOS)
    tone = tone.resize((W, H), Image.LANCZOS)
    image = Image.merge("RGBA", (tone, tone, tone, alpha))
    return image


def main():
    os.makedirs(OUT, exist_ok=True)
    for index, (seed, count) in enumerate([(11, 14), (23, 15), (37, 13), (53, 16)], start=1):
        path = os.path.join(OUT, "tuft%d.png" % index)
        tuft(seed, count).save(path)
        print("wrote", path)


if __name__ == "__main__":
    main()
