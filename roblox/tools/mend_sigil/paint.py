#!/usr/bin/env python3
"""Paints Mend's sigil sheet: white on transparent, one piece per 256 px cell in a 4 x 4 sheet (1024 px), tinted in
Roblox from the Theme (gold while it lives, clay toward Fog as it dies).

v3 (owner, Dec 21: "more mesopotamian inspired with cuneiform included", "ethereal gold hue"): a double ruled ring with
a band of eight cuneiform signs and, in the middle, the mark of the spell's domain (owner, Dec 21): Holy, two raised hands under the god-star. The signs are real ones, chosen for meaning, not
copied from a text: KU3 holy, ZI breath, TI and LA life, SILIM (DI) whole, A and ZU healer, SHU hand.
They are drawn from Noto Sans Cuneiform (OFL 1.1; only the painted picture ships, not the font):
    npm pack @fontsource/noto-sans-cuneiform   ->  package/files/noto-sans-cuneiform-cuneiform-400-normal.woff

Cells: SignKU3 SignZI SignTI SignLA / SignDI SignA SignZU SignSHU / Ring Holy Crack Burst / Flash Halo Pulse Mote.
Solid pieces carry a baked dark under-stroke (UNDER): the tint multiplies it, so one card shows two values on a light sky.

    python3 roblox/tools/mend_sigil/paint.py <cuneiform font> [outdir]   (default roblox/assets/vfx)
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

CELL, GRID, K = 256, 4, 4
N = CELL * K
UNDER = 0.3  # value of the under-stroke: gold times this is a dark bronze near Fog
UNDER_WIDTH = {"Ring": 2.0, "Pulse": 2.0, "Holy": 3.5}  # px of dark that shows round a stroke; signs take 4
UNDER_ALPHA = 0.8  # the light behind shows through a little, so it stays airy
SIGNS = {"SignKU3": 0x121AC, "SignZI": 0x12363, "SignTI": 0x122FE, "SignLA": 0x121B7,
         "SignDI": 0x12072, "SignA": 0x12000, "SignZU": 0x1236A, "SignSHU": 0x122D7}
NAMES = list(SIGNS) + ["Ring", "Holy", "Crack", "Burst", "Flash", "Halo", "Pulse", "Mote"]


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


def save(mask, under=None, width=4.0):
    """One cell. With under (the clean shape), a dark rim is laid beneath the stroke and shows
    through its notch and dry streaks."""
    a = np.clip(mask, 0, 1)
    value = np.ones_like(a)
    if under is not None:
        solid = Image.fromarray(((under > 0.2) * 255).astype(np.uint8)).resize((CELL * 2, CELL * 2), Image.BOX)
        grown = solid.filter(ImageFilter.MaxFilter(int(width * 2) * 2 + 1)).filter(ImageFilter.GaussianBlur(1.2))
        rim = np.asarray(grown.resize((N, N), Image.BICUBIC), np.float32) / 255 * UNDER_ALPHA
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


def circle(radius, width):
    pts = [(math.cos(math.radians(d)) * radius, math.sin(math.radians(d)) * radius) for d in range(0, 362, 2)]
    return line(pts, width, 0.3)


def pressed(mask, seed):
    """Clay takes a stroke unevenly: a slightly worn edge and faint streaks, never enough to blur a sign."""
    worn = np.clip(mask + (noise(seed, 5, 2) - 0.5) * 0.35, 0, 1) > 0.5
    return worn * (0.86 + 0.14 * noise(seed + 1, 18, 2))


def sign(font_path, code, seed):
    """One cuneiform sign, filling its cell."""
    font = ImageFont.truetype(font_path, 200 * K)
    x0, y0, x1, y1 = font.getbbox(chr(code))
    glyph = Image.new("L", (x1 - x0, y1 - y0), 0)
    ImageDraw.Draw(glyph).text((-x0, -y0), chr(code), font=font, fill=255)
    fit = 206 * K / max(glyph.size)
    glyph = glyph.resize((max(1, int(glyph.width * fit)), max(1, int(glyph.height * fit))), Image.LANCZOS)
    # wedges a little fatter than the type, so a sign still reads when it is a third of a stud tall
    cell = Image.new("L", (N, N), 0)
    cell.paste(glyph, ((N - glyph.width) // 2, (N - glyph.height) // 2))
    cell = cell.filter(ImageFilter.MaxFilter(2 * K + 1))
    return pressed(np.asarray(cell, np.float32) / 255, seed)


def ring(seed):
    """A cylinder seal's border bent into a ring: a beaded rim between two rulings, then the band the signs stand in.
    No teeth and no spokes, or it reads as a cog."""
    m = np.maximum.reduce([circle(116, 3.4), circle(101, 2), circle(62, 3)])
    for i in range(44):
        a = i / 44 * math.tau
        x, y = math.cos(a) * 108.5, math.sin(a) * 108.5
        m = np.maximum(m, poly([(x + math.cos(b) * 3.1, y + math.sin(b) * 3.1) for b in np.linspace(0, math.tau, 12)], 0.2))
    return pressed(m, seed)


def star(x, y, reach, waist, count=8):
    """A star of equal points, as the god-star is drawn (never long and short: that is a compass)."""
    pts = []
    for i in range(count * 2):
        a = -math.pi / 2 + i / count * math.pi
        d = reach if i % 2 == 0 else waist
        pts.append((x + math.cos(a) * d, y + math.sin(a) * d))
    return poly(pts, 0.3)


def hand():
    """An open hand held up in prayer, as outlines round its own middle: four fingers, thumb, palm, cuff."""
    def capsule(x0, y0, x1, y1, half):
        a = math.atan2(y1 - y0, x1 - x0)
        end = [(x1 + math.cos(a + b) * half, y1 + math.sin(a + b) * half) for b in np.linspace(-math.pi / 2, math.pi / 2, 9)]
        start = [(x0 + math.cos(a + b) * half, y0 + math.sin(a + b) * half) for b in np.linspace(math.pi / 2, math.pi * 1.5, 9)]
        return end + start

    parts = []
    for x, y, length, lean in ((-13, 0, 29, -8), (-4.4, -3, 35, -2), (4.6, -2, 32, 4), (13.4, 2, 24, 12)):
        a = math.radians(lean)
        parts.append(capsule(x, y + 8, x + math.sin(a) * length, y - math.cos(a) * length, 3.9))
    parts.append(capsule(-10, 24, -28, 3, 4.3))  # the thumb
    parts.append([(-17.2, 2), (17.4, 2), (17, 14), (14.5, 24), (10, 34), (-10, 34), (-15, 25), (-17.5, 13)])
    return parts, [(-12, 38.5), (12, 38.5), (15, 49), (-15, 49)]


def holy(seed):
    """Holy magic's own mark, for the middle of the seal: two raised hands under the god-star (Mesopotamian prayers were
    called hand-lifting). Shape by the VFX critic, project files vfx-sigils/domain-symbols-v1.jpg."""
    scale, lift = 1.38, -2
    m = star(0, -36 * scale + lift, 31 * scale, 10 * scale)
    fingers, cuff = hand()
    turn = math.radians(17)
    c, s = math.cos(turn), math.sin(turn)
    for side in (-1, 1):
        for shape in fingers + [cuff]:
            placed = [(side * (45 + x * c - y * s) * scale, (24 + x * s + y * c) * scale + lift) for x, y in shape]
            m = np.maximum(m, poly(placed, 0.25))
    return pressed(m.astype(np.float32), seed)


def wedge(x, y, degrees, length, head, tail=3.0):
    """One stylus press: a broad head at (x, y), hollowed along its top edge, drawn out to a tail toward `degrees`."""
    a = math.radians(degrees)
    c, s = math.cos(a), math.sin(a)
    half, neck = head / 2, head * 0.95
    edge = [(-4, -half), (head * 0.13, -half * 0.45), (head * 0.17, 0), (head * 0.13, half * 0.45), (-4, half)]
    side = [(neck * 0.35, half * 0.5), (neck, tail), (length, tail * 0.55)]
    pts = edge + side + [(px, -py) for px, py in reversed(side)]
    return poly([(x + u * c - v * s, y + u * s + v * c) for u, v in pts], 0.25)


def over(m, piece, gap=4):
    """Lays a piece on top with a clear cut round it, so crossing wedges stay readable."""
    img = Image.fromarray((piece * 255).astype(np.uint8)).resize((CELL * 2, CELL * 2), Image.BOX)
    cut = np.asarray(img.filter(ImageFilter.MaxFilter(gap * 4 + 1)).resize((N, N), Image.BICUBIC), np.float32) / 255
    return np.maximum(np.minimum(m, 1 - cut), piece)


# Middle marks offered to the owner on Dec 21 after the raised hands were turned down. All are built from wedges or real signs.
def mark_wholeness(font):
    """The diamond of the sign SILIM (whole, well) made even on every side, with the god-star held inside."""
    m = np.zeros((N, N), np.float32)
    corners = [(0, -112), (112, 0), (0, 112), (-112, 0)]
    for i, (x, y) in enumerate(corners):
        to = corners[(i + 1) % 4]
        angle = math.degrees(math.atan2(to[1] - y, to[0] - x))
        c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        m = over(m, wedge(x + c * 12, y + s * 12, angle, 138, 46, 6), 3)
    return pressed(np.maximum(m, star(0, 0, 44, 14)), 61)


def mark_holy_sign(font):
    return sign(font, 0x121AC, 62)


def mark_wedge_star(font):
    m = np.zeros((N, N), np.float32)
    for i in range(8):
        a = math.radians(i * 45 - 90)
        m = np.maximum(m, wedge(math.cos(a) * 106, math.sin(a) * 106, i * 45 + 90, 94, 56 if i % 2 == 0 else 46, 5))
    return pressed(np.maximum(m, circle(7, 14)), 63)


def mark_wedge_sun(font):
    m = np.maximum(circle(42, 8), circle(9, 18))
    for i in range(8):
        a = i * 45 - 90
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        m = np.maximum(m, wedge(c * 58, s * 58, a, 56 if i % 2 == 0 else 42, 42 if i % 2 == 0 else 32, 4))
    return pressed(m, 64)


def mark_life_star(font):
    life = sign(font, 0x122FE, 65)
    img = Image.fromarray((np.clip(life, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(4 * K + 1))
    m = shifted(np.asarray(img, np.float32) / 255, 0, 36, 1.04)
    return np.maximum(m, pressed(star(0, -66, 46, 15), 66))


def mark_wedge_altar(font):
    m = np.zeros((N, N), np.float32)
    for x, top, length, head in ((0, -70, 118, 54), (-46, -30, 78, 44), (46, -30, 78, 44)):
        m = np.maximum(m, wedge(x, top, 90, length, head, 7))
    for y, reach in ((68, 84),):
        m = over(m, np.maximum(wedge(-reach, y, 0, reach, 40, 7), wedge(reach, y, 180, reach, 40, 7)), 2)
    return pressed(np.maximum(m, star(0, -96, 24, 8)), 67)


def shifted(mask, dx, dy, scale):
    img = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8))
    side = int(N * scale)
    out = Image.new("L", (N, N), 0)
    out.paste(img.resize((side, side), Image.LANCZOS), ((N - side) // 2 + int(dx * K), (N - side) // 2 + int(dy * K)))
    return np.asarray(out, np.float32) / 255


MARKS = {"Whole": mark_wholeness, "Pure": mark_holy_sign, "WedgeStar": mark_wedge_star,
         "WedgeSun": mark_wedge_sun, "Life": mark_life_star, "Altar": mark_wedge_altar}


def crack(seed):
    """Dry clay splitting: one straight wedge at each of the four places the rim comes apart (the cell's axes), widest at
    the rim and dying out at the inner ring. The centre never cracks: nothing dark may cross the domain's mark."""
    rng = np.random.default_rng(seed)
    m = np.zeros((N, N), np.float32)
    for i in range(4):
        a = i / 4 * math.tau
        c, s = math.cos(a), math.sin(a)
        bend = (rng.random() - 0.5) * 5
        spoke = [(120, -6), (104, -4 + bend), (86, -3), (66, 0), (86, 2), (104, 3.5 + bend), (120, 5)]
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


def soft(radius, power):
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    d = np.hypot(xx - N / 2, yy - N / 2) / K / radius
    return np.clip(1 - d, 0, 1) ** power


def halo():
    """The airy light round the ring: strongest on the sign band, nothing at the cell's edge."""
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    d = np.hypot(xx - N / 2, yy - N / 2) / K
    return np.exp(-((d - 72) / 24) ** 2) * 0.55 * np.clip((124 - d) / 14, 0, 1) + soft(60, 1.6) * 0.35


def flash():
    """The final flash at level 0 and up: one thin broken ink ring, no glow."""
    pts = [(math.cos(t / 180 * math.pi) * 96, math.sin(t / 180 * math.pi) * 96) for t in range(0, 362, 2)]
    m = line(pts, 3.5, 0.5)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    gaps = np.sin(np.arctan2(yy - N / 2, xx - N / 2) * 7) > -0.7
    return m * gaps


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    font = sys.argv[1]
    here = os.path.dirname(os.path.abspath(__file__))
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(here, "..", "..", "assets", "vfx")
    os.makedirs(out, exist_ok=True)
    cells = [sign(font, code, 40 + i * 3) for i, code in enumerate(SIGNS.values())]
    cells += [ring(19), holy(23), crack(20), burst(), flash(), halo(), pressed(circle(100, 9), 27), soft(120, 2.2)]
    rimmed = tuple(SIGNS) + ("Ring", "Holy", "Pulse")
    sheet = Image.new("RGBA", (CELL * GRID, CELL * GRID), (0, 0, 0, 0))
    for i, (name, mask) in enumerate(zip(NAMES, cells)):
        img = save(mask, mask if name in rimmed else None, UNDER_WIDTH.get(name, 4.0))
        img.save(os.path.join(out, "Sigil_" + name + ".png"))
        sheet.paste(img, ((i % GRID) * CELL, (i // GRID) * CELL))
    sheet.save(os.path.join(out, "MendSigilSheet.png"))
    print("cells:", ", ".join("%s=(%d,%d)" % (n, i % GRID, i // GRID) for i, n in enumerate(NAMES)))


if __name__ == "__main__":
    main()
