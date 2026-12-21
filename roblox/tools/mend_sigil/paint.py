#!/usr/bin/env python3
"""Paints Mend's wedge-script sheet: white on transparent, dry-brush edges, one stroke per 256 px cell in a 4 x 4
sheet (1024 px), tinted in Roblox from the Theme (Verdigris while it lives, clay toward Fog as it dies).
Cells (left to right, top to bottom): Wedge1-6, Hook1-2, Ring1, Crack1, Burst1, Flake1-4, Flash1.
v2 (critic): bolder strokes, a release starburst (Burst1, in Crack2's old cell; Crack1 is laid once).
Strokes of the script carry a baked dark under-stroke (UNDER): the tint multiplies it, so one card shows two values
on a light sky and no second card is drawn.
Every stroke points right (+x) from the cell centre so code can turn it; layouts live in SpellData.Fx.Sigil.

    python3 roblox/tools/mend_sigil/paint.py [outdir]   (default roblox/assets/vfx)
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CELL, GRID, K = 256, 4, 4
N = CELL * K
UNDER = 0.3  # value of the under-stroke; Verdigris times this sits beside Fog
UNDER_WIDTH = 4.5  # px of dark that shows round a stroke
NAMES = ["Wedge1", "Wedge2", "Wedge3", "Wedge4", "Wedge5", "Wedge6", "Hook1", "Hook2",
         "Ring1", "Crack1", "Burst1", "Flake1", "Flake2", "Flake3", "Flake4", "Flash1"]


def px(x, y):
    return ((x + CELL / 2) * K, (y + CELL / 2) * K)


def noise(seed, scale, octaves=3):
    rng = np.random.default_rng(seed)
    total, amp, norm, size = np.zeros((N, N), np.float32), 1.0, 0.0, scale
    for _ in range(octaves):
        cells = max(2, int(CELL / size) + 2)
        grid = (rng.random((cells, cells)) * 255).astype(np.uint8)
        total += np.asarray(Image.fromarray(grid, "L").resize((N, N), Image.BICUBIC), np.float32) / 255 * amp
        norm += amp
        amp *= 0.5
        size /= 2
    return total / norm


def poly(points, blur=0.0):
    img = Image.new("L", (N, N), 0)
    ImageDraw.Draw(img).polygon([px(x, y) for x, y in points], fill=255)
    if blur:
        img = img.filter(ImageFilter.GaussianBlur(blur * K))
    return np.asarray(img, np.float32) / 255


def line(points, width, blur=0.0):
    img = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(img)
    pts = [px(x, y) for x, y in points]
    d.line(pts, fill=255, width=max(1, int(width * K)), joint="curve")
    if blur:
        img = img.filter(ImageFilter.GaussianBlur(blur * K))
    return np.asarray(img, np.float32) / 255


def dry_brush(mask, seed, grain=0.35, streak_dir=0.0):
    """Breaks a filled shape like a loaded brush dragged over clay: streaks along the stroke, a ragged edge."""
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / K
    c, s = math.cos(streak_dir), math.sin(streak_dir)
    across = -xx * s + yy * c
    rng = np.random.default_rng(seed)
    streaks = 0.5 + 0.5 * np.sin(across * (0.45 + rng.random() * 0.2) + noise(seed, 30, 2) * 6)
    edge = np.clip((mask - 0.5) * 2, 0, 1)
    ragged = np.clip(mask + (noise(seed + 1, 6, 2) - 0.5) * 0.9, 0, 1) > 0.55
    body = np.where(ragged, 1.0, 0.0) * (1 - grain * (1 - streaks) * (1 - edge * 0.6))
    return np.clip(body, 0, 1).astype(np.float32)


def save(mask, under=None):
    """One cell. With under (the clean shape), a dark rim is laid beneath the stroke and shows
    through its notch and dry streaks."""
    a = np.clip(mask, 0, 1)
    value = np.ones_like(a)
    if under is not None:
        solid = Image.fromarray(((under > 0.2) * 255).astype(np.uint8)).resize((CELL * 2, CELL * 2), Image.BOX)
        grown = solid.filter(ImageFilter.MaxFilter(int(UNDER_WIDTH * 2) * 2 + 1)).filter(ImageFilter.GaussianBlur(1.2))
        rim = np.asarray(grown.resize((N, N), Image.BICUBIC), np.float32) / 255
        value = UNDER + (1 - UNDER) * a
        a = np.maximum(a, rim)
    # averaged with the alpha counted in, so a clear pixel never bleeds its value into an edge
    a2 = a.reshape(CELL, K, CELL, K).mean((1, 3))
    v2 = (a * value).reshape(CELL, K, CELL, K).mean((1, 3)) / np.maximum(a2, 1e-4)
    v2 = np.where(a2 > 0.004, v2, 1.0 if under is None else UNDER)
    out = np.dstack([v2, v2, v2, a2])
    out = (np.clip(out, 0, 1) * 255).round().astype(np.uint8)
    out[:6, :, 3] = out[-6:, :, 3] = 0
    out[:, :6, 3] = out[:, -6:, 3] = 0
    return Image.fromarray(out, "RGBA")


def wedge(seed, length, head, tail):
    """A stylus wedge: a triangular head pressed into the clay at the left, its tail drawn out to the right."""
    rng = np.random.default_rng(seed)
    x0 = -length / 2
    neck = head * 0.5
    pts = [(x0, -head), (x0 + head * 1.1, -neck), (x0 + length * 0.6, -tail * 0.7 + rng.random() * 1.5), (x0 + length, -1),
           (x0 + length + 2, 0), (x0 + length, 1), (x0 + length * 0.6, tail * 0.7), (x0 + head * 1.1, neck), (x0, head)]
    m = poly(pts, 0.8)
    m = dry_brush(m, seed, 0.4, 0.0)
    # the deep notch where the stylus corner bit in
    notch = poly([(x0 + 2, -head * 0.55), (x0 + head * 1.05, 0), (x0 + 2, head * 0.55)], 0.6)
    return np.clip(m - notch * 0.55, 0, 1)


def hook(seed, size):
    """The corner wedge: a chevron opening to the right."""
    a = wedge(seed, size, size * 0.36, size * 0.14)
    b = wedge(seed + 1, size, size * 0.36, size * 0.14)
    img_a = Image.fromarray((a * 255).astype(np.uint8)).rotate(-28, resample=Image.BICUBIC, center=px(-size / 2, 0))
    img_b = Image.fromarray((b * 255).astype(np.uint8)).rotate(28, resample=Image.BICUBIC, center=px(-size / 2, 0))
    return np.maximum(np.asarray(img_a, np.float32), np.asarray(img_b, np.float32)) / 255


def circle():
    pts = [(math.cos(t / 180 * math.pi) * 104, math.sin(t / 180 * math.pi) * 104) for t in range(0, 362, 2)]
    return line(pts, 8.5, 0.4)


def ring(seed):
    m = circle()
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    ang = np.arctan2(yy - N / 2, xx - N / 2)
    m *= 0.55 + 0.45 * np.clip(np.sin(ang * 3 + 1) * 1.4, 0, 1)  # pressure varies round the circle
    return dry_brush(m, seed, 0.45, 0.0) * m


def crack(seed):
    """Dry clay splitting: four straight wedge spokes from the centre, wide there and sharp at the end. No bends
    and no branches, or it reads as roots."""
    rng = np.random.default_rng(seed)
    m = np.zeros((N, N), np.float32)
    # uneven angles and lengths on purpose: evenly spaced spokes read as a star or a compass
    for degrees, length in ((20, 112), (141, 82), (247, 102), (292, 50)):
        a = math.radians(degrees + (rng.random() - 0.5) * 8)
        c, s = math.cos(a), math.sin(a)
        half = 7.5 if length > 60 else 5
        spoke = [(-4, -half * 0.6), (10, -half), (length * 0.55, -half * 0.38), (length, 0),
                 (length * 0.5, half * 0.3), (12, half * 0.8), (-4, half * 0.6)]
        m = np.maximum(m, poly([(x * c - y * s, x * s + y * c) for x, y in spoke], 0.3))
    return m


def burst():
    """The release: an 8-spike ink starburst, long and short spikes alternating, one hard core (no glow)."""
    pts = []
    for i in range(16):
        a = i / 16 * math.tau
        r = (112 if i % 4 == 0 else 82) if i % 2 == 0 else 22
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return dry_brush(poly(pts, 0.5), 31, 0.25, 0.0)


def flake(seed):
    """A chip of dried clay: an irregular plate with a lighter rim where it broke."""
    rng = np.random.default_rng(seed)
    n = 6 + int(rng.random() * 3)
    pts = []
    for i in range(n):
        a = i / n * math.tau + rng.random() * 0.4
        r = 38 + rng.random() * 30
        pts.append((math.cos(a) * r * 1.2, math.sin(a) * r * 0.8))
    m = poly(pts, 0.6)
    body = dry_brush(m, seed, 0.3, rng.random() * 3) * (0.7 + 0.3 * noise(seed + 2, 20, 2))
    rim = np.clip(m - np.clip((np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3 * K)), np.float32) / 255 - 0.5) * 6, 0, 1), 0, 1)
    return np.clip(body * 0.8 + rim * 0.5, 0, 1)


def flash():
    """The final flash at level 0 and up: one thin broken ink ring, no glow."""
    pts = [(math.cos(t / 180 * math.pi) * 96, math.sin(t / 180 * math.pi) * 96) for t in range(0, 362, 2)]
    m = line(pts, 3.5, 0.5)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    gaps = np.sin(np.arctan2(yy - N / 2, xx - N / 2) * 7) > -0.7
    return m * gaps


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "vfx")
    os.makedirs(out, exist_ok=True)
    cells = [
        wedge(11, 140, 42, 17), wedge(12, 100, 39, 15), wedge(13, 180, 36, 14), wedge(14, 70, 42, 17),
        wedge(15, 130, 50, 20), wedge(16, 56, 31, 12), hook(17, 110), hook(18, 76),
        ring(19), crack(20), burst(), flake(22), flake(23), flake(24), flake(25), flash(),
    ]
    sheet = Image.new("RGBA", (CELL * GRID, CELL * GRID), (0, 0, 0, 0))
    for i, (name, mask) in enumerate(zip(NAMES, cells)):
        under = circle() if name == "Ring1" else mask if name.startswith(("Wedge", "Hook")) else None
        img = save(mask, under)
        img.save(os.path.join(out, "Sigil_" + name + ".png"))
        sheet.paste(img, ((i % GRID) * CELL, (i // GRID) * CELL))
    sheet.save(os.path.join(out, "MendSigilSheet.png"))
    print("cells:", ", ".join("%s=(%d,%d)" % (n, i % GRID, i // GRID) for i, n in enumerate(NAMES)))


if __name__ == "__main__":
    main()
