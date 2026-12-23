"""Paints the flat cloud cards CloudCards.lua shows around the camera.
A card is one real 3D cumulus (skylab/clouds.c, the same field, light and three tones as
the clouds in the painted skies), seen from a little below, so a drifting card and the
painted horizon read as one sky. The game tints a card with its sky's cloud colour, so
the card itself is painted in the pale colours of a clear day.
Usage: python roblox/tools/paint_cloud_cards.py <out dir> [--sheet file.jpg]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

sys.path[:0] = [str(Path(__file__).resolve().parent), str(Path(__file__).resolve().parent / "skylab")]
from clouds import layer, march  # noqa: E402
from paint_skies import cloud_colour, rgb  # noqa: E402

W, H = 1024, 512
SPAN = 7.6  # km across a card
FLOOR = 0.1  # km: height of the card's lower edge
LOOK = np.array((0.0, 0.10, 1.0), np.float32)  # seen from a little below
SAMPLES = 2
SHADOW, BODY, LIT = rgb("8A7FC0"), rgb("E8DCF2"), rgb("FFF6EA")  # the clear-day cloud colours of paint_skies
# name: seed, height of the tallest heap (km), then the heaps: x, z, radius (km), height share
CARDS = {
    "heap": (1.13, 1.9, [(0.0, 0, 2.0, 0.9), (-1.7, 0.3, 1.5, 0.6), (1.8, -0.2, 1.5, 0.55), (0.7, -0.7, 1.2, 0.6)]),
    "long": (2.37, 1.35, [(-2.1, 0, 1.5, 0.7), (-0.4, 0.2, 1.8, 0.95), (1.4, 0, 1.6, 0.75), (2.6, 0.1, 1.0, 0.5)]),
    "tower": (3.71, 2.1, [(0.3, 0, 1.8, 0.95), (-1.4, 0.2, 1.5, 0.55), (1.8, 0.1, 1.3, 0.5), (-0.4, -0.7, 1.3, 0.6)]),
    "twin": (4.19, 1.8, [(-1.5, 0, 1.7, 0.95), (1.6, 0.2, 1.6, 0.75), (0.1, 0.3, 1.4, 0.55)]),
    "small": (5.53, 1.4, [(0.3, 0, 1.6, 0.95), (-1.1, 0.2, 1.2, 0.65)]),
    "shelf": (6.07, 1.2, [(-2.2, 0, 1.4, 0.7), (-0.5, 0.2, 1.7, 0.95), (1.3, 0, 1.6, 0.85), (2.5, -0.2, 1.1, 0.55)]),
}


def paint(spec):
    seed, height, heaps = spec
    cloud = layer(0.75, 0.75 + height, 1, 1, 0.95, detail=0.4, density=9, reach=9, seed=seed, heaps=heaps)
    total = np.zeros((H, W, 4), np.float32)
    ray = LOOK / np.linalg.norm(LOOK)
    for i in range(SAMPLES):
        for j in range(SAMPLES):
            x = ((np.arange(W) + (i + 0.5) / SAMPLES) / W - 0.5) * SPAN
            y = FLOOR + (1 - (np.arange(H) + (j + 0.5) / SAMPLES) / H) * SPAN * H / W
            x, y = np.meshgrid(x, y)
            origin = np.stack((x, y - 4.5 * ray[1] / ray[2], np.full_like(x, -4.5)), -1)
            m = march(ray, cloud, origin=origin, quality=2.5)
            total[..., 0] += m[..., 0]
            total[..., 1:] += m[..., 1:] * m[..., :1]
    a = total[..., :1]
    m = np.concatenate((a / SAMPLES ** 2, total[..., 1:] / np.maximum(a, 1e-4)), -1)
    col = cloud_colour(m, SHADOW, BODY, LIT, LIT, 1e6)
    # carry the colour out past the edge, or the clear pixels' dark shade shows as a rim when the card is scaled
    alpha = np.clip(m[..., 0], 0, 1)
    known = Image.fromarray((alpha * 255).astype(np.uint8))
    pre = Image.fromarray((col * alpha[..., None]).astype(np.uint8))
    wide = np.asarray(known.filter(ImageFilter.GaussianBlur(10)), np.float32)[..., None] / 255
    spread = np.asarray(pre.filter(ImageFilter.GaussianBlur(10)), np.float32) / np.maximum(wide, 0.02)
    out = np.where(wide > 0.02, spread, BODY)
    col = out + (col - out) * np.clip(alpha * 3, 0, 1)[..., None]
    # nothing may touch the card's border
    u, v = np.meshgrid(np.arange(W) / (W - 1), np.arange(H) / (H - 1))
    rim = np.clip(np.minimum(np.minimum(u, 1 - u) * W, np.minimum(v, 1 - v) * H) / 24, 0, 1)
    return Image.fromarray((np.clip(np.dstack((col, alpha * rim * 255)), 0, 255) + 0.5).astype(np.uint8), "RGBA")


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
