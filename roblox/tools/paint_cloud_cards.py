"""Paints the flat cloud cards CloudCards.lua shows around the camera.
Each card is one stylised cumulus: heaped round puffs on a flat base, lit from
the upper left in three tones, white with a lilac shade, on a clear ground.
The game tints a card with its sky's cloud colour, so the card itself stays
near white.
Usage: python roblox/tools/paint_cloud_cards.py <out dir> [--sheet file.jpg]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

W, H = 1024, 512
LIGHT = np.array([-0.45, -0.72, 0.53], np.float32)
LIT, BODY, SHADE = (np.array(c, np.float32) for c in ((255, 252, 246), (226, 218, 240), (158, 146, 196)))
# name: seed, puffs in the main heap, width of the heap (share of the card),
# height of the tallest puff (share of the card), a second tower or not
CARDS = {
    "heap": (11, 9, 0.62, 0.46, False),
    "long": (23, 13, 0.80, 0.26, False),
    "tower": (37, 8, 0.50, 0.44, True),
    "twin": (41, 11, 0.70, 0.40, True),
    "small": (59, 6, 0.40, 0.30, False),
    "shelf": (67, 15, 0.80, 0.20, False),
}


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def puffs(seed, count, width, height, tower):
    """Circles (x, y, r) in card pixels: a heap, a crown of small puffs, maybe a tower."""
    rng = np.random.default_rng(seed)
    base = H * 0.84
    out = []
    xs = np.linspace(0.5 - width / 2, 0.5 + width / 2, count) + rng.normal(0, 0.012, count)
    for x in xs:
        bell = np.exp(-(((x - 0.5) / (width * 0.42)) ** 2))
        r = H * height * (0.34 + 0.5 * bell) * rng.uniform(0.8, 1.15)
        out.append((x * W, base - r * rng.uniform(0.55, 0.9), r))
    if tower:
        tx = rng.uniform(0.38, 0.62)
        for k in range(4):
            r = H * height * (0.42 - 0.06 * k) * rng.uniform(0.9, 1.1)
            out.append(((tx + rng.normal(0, 0.03)) * W, base - H * height * (0.55 + 0.33 * k), r))
    # the cauliflower edge: small puffs sitting on the big ones
    for x, y, r in list(out):
        for _ in range(5):
            a = rng.uniform(np.pi * 1.05, np.pi * 1.95)
            s = r * rng.uniform(0.28, 0.5)
            out.append((x + np.cos(a) * r * 0.82, y + np.sin(a) * r * 0.82, s))
    return out, base


def paint(spec):
    seed, count, width, height, tower = spec
    circles, base = puffs(seed, count, width, height, tower)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    field = np.zeros((H, W), np.float32)
    lit_sum = np.zeros((H, W), np.float32)
    weight = np.full((H, W), 1e-6, np.float32)
    for x, y, r in circles:
        dx, dy = (xx - x) / r, (yy - y) / r
        f = np.clip(1 - dx * dx - dy * dy, 0, 1)
        lam = dx * LIGHT[0] + dy * LIGHT[1] + np.sqrt(f) * LIGHT[2]
        # each puff lights its own middle; where puffs meet, the light blends
        w = f ** 3
        lit_sum += lam * w
        weight += w
        field = np.maximum(field, f)
    light = lit_sum / weight
    # flat base: the heap is cut a little under its base line and darkens towards it
    cut = smooth(base + H * 0.035, base - H * 0.01, yy)
    alpha = smooth(0.0, 0.14, field) * cut
    depth = smooth(base - H * 0.30, base, yy)
    light = light * 0.5 + 0.5 - depth * 0.42
    col = SHADE + (BODY - SHADE) * smooth(0.30, 0.44, light)[..., None]
    col = col + (LIT - col) * smooth(0.58, 0.70, light)[..., None]
    rgba = np.dstack((col, alpha * 255))
    return Image.fromarray((rgba + 0.5).astype(np.uint8), "RGBA")


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    tiles = []
    for name, spec in CARDS.items():
        img = paint(spec)
        img.save(out / f"cloudcard{name}.png")
        tiles.append(img)
    if "--sheet" in sys.argv:
        sheet = Image.new("RGB", (W // 2 * 3, H // 2 * 2), (74, 120, 168))
        for i, img in enumerate(tiles):
            small = img.resize((W // 2, H // 2), Image.LANCZOS)
            sheet.paste(small, ((i % 3) * W // 2, (i // 3) * H // 2), small)
        sheet.save(sys.argv[sys.argv.index("--sheet") + 1], quality=90)


if __name__ == "__main__":
    main()
