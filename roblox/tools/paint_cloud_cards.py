"""Paints the flat cloud cards CloudCards.lua shows around the camera.
A card is one cumulus heap painted the way paint_skies.py paints the clouds of
the background skies (the same cauliflower billows, light from above, violet
bases), so a drifting card and the painted horizon read as one sky. The cloud
stands on a clear ground; the game tints a card with its sky's cloud colour,
so the card itself is painted in the pale colours of a clear day.
Usage: python roblox/tools/paint_cloud_cards.py <out dir> [--sheet file.jpg]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from paint_skies import billows, mix, rgb, smooth  # noqa: E402

W, H = 1024, 512
SPAN = 0.96  # radians of horizon one card covers; its height covers half of that
FLOOR = -0.04  # elevation of the card's lower edge
SHADOW, BODY, LIT = rgb("8A7FC0"), rgb("E8DCF2"), rgb("FFF6EA")  # the clear-day cloud colours of paint_skies
BUMP = 0.3  # how far the billows push the outline in and out
# name: seed, height of the cloud (radians), then the heaps that make its
# outline as (centre, half width, height share), centre and width in shares of the card
CARDS = {
    "heap": (11, 0.30, [(0.44, 0.13, 1.0), (0.58, 0.12, 0.92), (0.30, 0.10, 0.6), (0.72, 0.09, 0.5)]),
    "long": (23, 0.22, [(0.28, 0.12, 0.7), (0.46, 0.12, 1.0), (0.60, 0.11, 0.9), (0.74, 0.10, 0.6)]),
    "tower": (37, 0.33, [(0.52, 0.09, 1.0), (0.60, 0.09, 0.85), (0.38, 0.12, 0.55), (0.72, 0.09, 0.4)]),
    "twin": (41, 0.29, [(0.30, 0.10, 1.0), (0.38, 0.09, 0.9), (0.64, 0.12, 0.78), (0.50, 0.10, 0.45)]),
    "small": (59, 0.20, [(0.47, 0.09, 1.0), (0.56, 0.08, 0.85), (0.37, 0.07, 0.5)]),
    "shelf": (67, 0.19, [(0.24, 0.09, 0.6), (0.40, 0.11, 0.9), (0.58, 0.12, 1.0), (0.74, 0.08, 0.55)]),
}


def grow(mask, inside):
    """One step outwards in the four directions, staying inside."""
    out = mask.copy()
    out[1:] |= mask[:-1]
    out[:-1] |= mask[1:]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out & inside


def main_body(alpha, core):
    """Keeps the cloud that hangs together with its core; stray puffs beside it read as specks."""
    solid = alpha > 0.25
    body = core & solid
    while True:
        bigger = grow(body, solid)
        if bigger.sum() == body.sum():
            break
        body = bigger
    halo = body
    for _ in range(8):  # the soft rim round the body belongs to it
        halo = grow(halo, np.ones_like(halo))
    return alpha * halo


def paint(spec):
    seed, height, heaps = spec
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    az = (xx / W - 0.5) * SPAN + seed  # the seed moves the card to its own stretch of billows
    el = FLOOR + (1 - yy / H) * SPAN * H / W
    u = xx / W
    prof = np.zeros_like(u)
    for centre, width, share in heaps:
        prof = np.maximum(prof, share * np.exp(-(np.abs((u - centre) / width) ** 2.6)))  # round shoulders, no spire
    cells = max(8, round(6.283 / (height * 0.42)))
    b = billows(az, el, cells, seed)
    b_up = billows(az, el + 0.03 * height / 0.3, cells, seed)
    top = height * (0.06 + 0.94 * prof ** 1.25)
    rel = np.clip(el / np.maximum(top, 1e-3), 0, 1.5)
    field = (top - el) / (height * 0.5) + (b - 0.42) * BUMP * 5.0
    alpha = smooth(-0.03, 0.06, field) * smooth(0.03, 0.14, prof + (b - 0.5) * 0.12)
    # the underside: nearly level, a little ragged, never a ruled line
    alpha = alpha * smooth(-0.012, 0.022, el + (b - 0.5) * 0.035)
    emboss = np.clip((b - b_up) * 4.5 + 0.45, 0, 1)  # surfaces that face up catch light
    # lit from above: the height in the cloud counts most, the billows model the surface on top of it
    light = (0.12 + 0.5 * smooth(0.05, 0.85, rel) + 0.42 * emboss) * (0.8 + 0.2 * smooth(0.18, 0.5, b))
    edge = smooth(0.0, 0.35, 1 - np.abs(field - 0.1) * 3) * smooth(0.2, 0.9, rel)
    col = mix(np.broadcast_to(SHADOW, (H, W, 3)), BODY, smooth(0.1, 0.6, light))
    col = mix(col, LIT, smooth(0.55, 1.0, light))
    col = mix(col, LIT, edge * 0.5)
    alpha = main_body(np.clip(alpha, 0, 1), rel < 0.5)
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
