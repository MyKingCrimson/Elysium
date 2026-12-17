#!/usr/bin/env python3
"""Paints the injury drawings in a layered, painted style (v2): swollen lips, deep wet cores, light from the
top left, soft inflamed skin round each wound, mottled bruises that change colour as they heal, gouged and
dented metal. Same names, stages and 256 px cells as v1 (roblox/tools/injuries/draw.js), so SpellFX and the
Images table need no change: run this, then roblox/tools/injuries/atlas.py, then upload the three sheets.

    python3 roblox/tools/injuries_v2/paint.py [outdir]   (default roblox/assets/injuries)

Each drawing runs left to right, centred, on a transparent ground. Tear, Rent and Dent are painted light so
the game can tint them with the garment's or the plate's colour (SpellFX tint = "cloth" / "piece").
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CELL = 256
K = 4  # painted at 4x, then reduced: soft, clean edges
N = CELL * K
MARGIN = 6  # px of clear ground kept round every cell so atlas neighbours never bleed in

# colours (r, g, b) 0..255, all from ElysiumTheme (Sunless) per the VFX master prompt: blood is WineSoft darkened
# toward Bg, never bright red; Mend's thread is Verdigris (Life family); the lightest anything gets is Ink.
def _hex(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def _lerp(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


BG, INK_T, WINE, WINE_SOFT = _hex("#14110F"), _hex("#E9E3D9"), _hex("#C4605A"), _hex("#A8514C")
VERDIGRIS, FOG = _hex("#7FB09A"), _hex("#4D463F")
RAW = WINE_SOFT                      # raw flesh of the lips
RAW_LIGHT = _lerp(WINE, INK_T, 0.28)  # swollen lip edge in the light
DEEP = _lerp(WINE_SOFT, BG, 0.8)      # the depth of a cut
BLOOD = _lerp(WINE_SOFT, BG, 0.42)    # blood: wine-soft darkened toward bg
CLOT = _lerp(WINE_SOFT, BG, 0.62)     # darkened, clotting blood
INFLAME = WINE                        # reddened skin round a wound
SCAR = INK_T                          # a pale healed line
SCAR_PINK = _lerp(WINE, INK_T, 0.55)  # a young scar
GOLD = VERDIGRIS                      # Mend's wedge stitches (kept name: the stitch colour)
GOLD_GLOW = _lerp(VERDIGRIS, INK_T, 0.4)
SHEEN = INK_T
PEN = _lerp(WINE_SOFT, BG, 0.88)      # the house-ink pen line round a mark
LIVING_BLOOD = True  # runs of blood are separate Drip cards that grow and dry in the game, not painted in


# ---------------------------------------------------------------- canvas and helpers
class Canvas:
    """Straight-alpha RGBA layers composited over one another (premultiplied inside)."""

    def __init__(self):
        self.rgb = np.zeros((N, N, 3), np.float32)
        self.a = np.zeros((N, N), np.float32)
        self.h = np.zeros((N, N), np.float32)  # height: + swollen or raised, - sunk (for the normal map)
        self.w = np.zeros((N, N), np.float32)  # wetness 0..1 (for the roughness map)

    def paint(self, mask, colour, alpha=1.0, height=None, wet=None):
        """Lays colour over the canvas where mask (0..1) says, at the given opacity (scalar or array).
        height / wet (scalar or array), when given, are laid the same way into the depth and wetness layers."""
        m = np.clip(mask * alpha, 0, 1)
        if height is not None:
            hm = np.clip(mask, 0, 1)
            self.h = self.h * (1 - hm) + np.asarray(height, np.float32) * hm
        if wet is not None:
            wm = np.clip(mask, 0, 1)
            self.w = self.w * (1 - wm) + np.asarray(wet, np.float32) * wm
        col = np.asarray(colour, np.float32) / 255.0
        if col.ndim == 1:
            col = col[None, None, :]
        self.rgb = self.rgb * (1 - m[..., None]) + col * m[..., None]
        self.a = self.a + m * (1 - self.a)

    def shade(self, mask, colour, amount):
        """Tints what is already painted (keeps its alpha): for light and shadow on a wound."""
        m = np.clip(mask * amount, 0, 1)[..., None]
        col = np.asarray(colour, np.float32) / 255.0
        self.rgb = self.rgb * (1 - m) + col * m * self.a[..., None] + self.rgb * 0  # premultiplied

    def maps(self, strength=14.0, dry=0.72, glossy=0.12):
        """Normal map (OpenGL, +Y up, as Roblox SurfaceAppearance reads it) and roughness map, both CELL px."""
        h = np.asarray(Image.fromarray(np.clip((self.h + 1) * 127.5, 0, 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(0.8 * K)), np.float32) / 127.5 - 1
        dx = np.zeros_like(h)
        dy = np.zeros_like(h)
        dx[:, 1:-1] = (h[:, 2:] - h[:, :-2]) / 2
        dy[1:-1, :] = (h[2:, :] - h[:-2, :]) / 2
        nx, ny, nz = -dx * strength, dy * strength, np.ones_like(h)
        length = np.sqrt(nx * nx + ny * ny + nz * nz)
        normal = np.dstack([nx / length, ny / length, nz / length]) * 0.5 + 0.5
        n_img = Image.fromarray((normal * 255 + 0.5).astype(np.uint8), "RGB").resize((CELL, CELL), Image.LANCZOS)
        rough = dry + (glossy - dry) * np.clip(self.w, 0, 1)
        r_img = Image.fromarray((rough * 255 + 0.5).astype(np.uint8), "L").resize((CELL, CELL), Image.LANCZOS)
        return n_img, r_img

    def image(self):
        a = np.clip(self.a, 0, 1)
        rgb = np.where(a[..., None] > 1e-4, self.rgb / np.maximum(a[..., None], 1e-4), 0)
        out = np.dstack([np.clip(rgb, 0, 1), a])
        img = Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")
        img = img.resize((CELL, CELL), Image.LANCZOS)
        # keep the cell border clear
        arr = np.array(img)
        arr[:MARGIN, :, 3] = 0
        arr[-MARGIN:, :, 3] = 0
        arr[:, :MARGIN, 3] = 0
        arr[:, -MARGIN:, 3] = 0
        return Image.fromarray(arr, "RGBA")


def to_px(x, y):
    """Cell units (256 px, origin at the centre, y down) to working pixels."""
    return ((x + CELL / 2) * K, (y + CELL / 2) * K)


def poly_mask(points, blur=0.0):
    img = Image.new("L", (N, N), 0)
    ImageDraw.Draw(img).polygon([to_px(x, y) for x, y in points], fill=255)
    if blur > 0:
        img = img.filter(ImageFilter.GaussianBlur(blur * K))
    return np.asarray(img, np.float32) / 255.0


def line_mask(points, width, blur=0.0):
    img = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(img)
    pts = [to_px(x, y) for x, y in points]
    d.line(pts, fill=255, width=max(1, int(width * K)), joint="curve")
    r = width * K / 2
    for p in (pts[0], pts[-1]):
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=255)
    if blur > 0:
        img = img.filter(ImageFilter.GaussianBlur(blur * K))
    return np.asarray(img, np.float32) / 255.0


def ellipse_mask(cx, cy, rx, ry, blur=0.0):
    img = Image.new("L", (N, N), 0)
    x0, y0 = to_px(cx - rx, cy - ry)
    x1, y1 = to_px(cx + rx, cy + ry)
    ImageDraw.Draw(img).ellipse([x0, y0, x1, y1], fill=255)
    if blur > 0:
        img = img.filter(ImageFilter.GaussianBlur(blur * K))
    return np.asarray(img, np.float32) / 255.0


def blur(mask, sigma):
    img = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8), "L")
    return np.asarray(img.filter(ImageFilter.GaussianBlur(sigma * K)), np.float32) / 255.0


def shift(mask, dx, dy):
    """Moves a mask by dx, dy cell pixels (for bevel light and shadow)."""
    out = np.zeros_like(mask)
    sx, sy = int(round(dx * K)), int(round(dy * K))
    h, w = mask.shape
    ys = slice(max(sy, 0), h + min(sy, 0))
    yd = slice(max(-sy, 0), h + min(-sy, 0))
    xs = slice(max(sx, 0), w + min(sx, 0))
    xd = slice(max(-sx, 0), w + min(-sx, 0))
    out[ys, xs] = mask[yd, xd]
    return out


def noise(seed, scale, octaves=4):
    """Smooth fractal noise 0..1 over the canvas; scale = size of the largest blobs in cell px."""
    rng = np.random.default_rng(seed)
    total = np.zeros((N, N), np.float32)
    amp, norm = 1.0, 0.0
    size = scale
    for _ in range(octaves):
        cells = max(2, int(CELL / size) + 2)
        grid = rng.random((cells, cells)).astype(np.float32)
        img = Image.fromarray((grid * 255).astype(np.uint8), "L").resize((N, N), Image.BICUBIC)
        total += np.asarray(img, np.float32) / 255.0 * amp
        norm += amp
        amp *= 0.5
        size /= 2.0
    return total / norm


def mix(c1, c2, t):
    """Per-pixel colour between c1 and c2 by t (array 0..1)."""
    a = np.asarray(c1, np.float32)
    b = np.asarray(c2, np.float32)
    return a[None, None, :] + (b - a)[None, None, :] * t[..., None]


# ---------------------------------------------------------------- shapes
def spine(rng, length, bow, steps=96):
    """Centre line of a cut: a shallow arc with a slight wander."""
    phase = rng.random() * 6
    pts = []
    for i in range(steps + 1):
        t = i / steps
        x = (t - 0.5) * length
        y = -bow * length * (1 - (2 * t - 1) ** 2) + math.sin(t * 7 + phase) * 1.4
        pts.append((x, y, t))
    return pts


def lens(pts, width, power, seed, rough=0.22, start=0.0, end=1.0, skew=0.0):
    """Outline of a cut lens round the spine: half width = width * sin(pi u)^power, edges torn by noise."""
    rng = np.random.default_rng(seed)
    phases = rng.random(4) * 6.28
    top, bot = [], []
    for x, y, t in pts:
        if t < start or t > end:
            continue
        u = (t - start) / max(end - start, 1e-3)
        base = width * math.sin(math.pi * u) ** power * (0.6 + 0.4 * math.sin(math.pi * t))
        jag_t = 1 + rough * (math.sin(t * 37 + phases[0]) * 0.6 + math.sin(t * 91 + phases[1]) * 0.4)
        jag_b = 1 + rough * (math.sin(t * 41 + phases[2]) * 0.6 + math.sin(t * 83 + phases[3]) * 0.4)
        top.append((x, y - base * jag_t * (1 + skew)))
        bot.append((x, y + base * jag_b * (1 - skew)))
    return top + bot[::-1]


def bevel(c, mask, depth=1.4, light=0.35, dark=0.45, sunk=False):
    """Light from the top left. A raised shape is lit on its upper rim and shaded below; a sunk one the other way."""
    upper = np.clip(mask - shift(mask, depth * 0.5, depth), 0, 1)
    lower = np.clip(mask - shift(mask, -depth * 0.5, -depth), 0, 1)
    lit, shadow = (lower, upper) if sunk else (upper, lower)
    c.shade(blur(lit, 0.6), INK_T, light)
    c.shade(blur(shadow, 0.6), (40, 8, 10), dark)


def pen_edge(c, mask, seed, width=1.0, alpha=0.85):
    """The drawn edge: a thin, slightly broken ink line round a shape (house-ink style, not a clean gradient)."""
    inner = np.clip((blur(mask, width) - 0.5) * 6, 0, 1)
    edge = np.clip(mask - inner, 0, 1)
    broken = np.clip((noise(seed, 9, 2) - 0.32) * 4, 0, 1)
    c.paint(edge * broken, PEN, alpha)


def drips(c, rng, pts, count, length, start=0.0, width=2.6):
    """Blood running from the lower lip: tapered, with a bead at the end and a thin highlight."""
    for _ in range(count):
        t = start + (1 - start) * (0.2 + rng.random() * 0.6)
        x, y, _ = pts[int(t * (len(pts) - 1))]
        lip = 6 * math.sin(math.pi * t) + 2
        ln = length * (0.3 + rng.random() * 0.9)
        path = [(x + math.sin(i * 0.7) * 0.8, y + lip + ln * i / 10) for i in range(11)]
        stroke = np.zeros((N, N), np.float32)
        for i in range(10):
            w = width * (1 - 0.45 * i / 10)
            stroke = np.maximum(stroke, line_mask(path[i:i + 2], w))
        bead = ellipse_mask(path[-1][0], path[-1][1] + 1, width * 0.85, width)
        m = np.maximum(stroke, bead)
        c.paint(blur(m, 0.4), BLOOD, 0.95, height=0.5 * blur(m, 0.8), wet=0.95)
        c.shade(blur(m - shift(m, 0.8, 0), 0.4), (60, 4, 8), 0.5)
        hl = line_mask([(p[0] - width * 0.25, p[1]) for p in path[2:9]], 0.6, 0.3)
        c.paint(hl, SHEEN, 0.35)


def spatter(c, rng, count, cx, cy, spread, size, colour=BLOOD, alpha=0.85):
    m = np.zeros((N, N), np.float32)
    for _ in range(count):
        a = rng.random() * math.tau
        d = spread * math.sqrt(rng.random())
        r = size * (0.35 + rng.random())
        m = np.maximum(m, ellipse_mask(cx + math.cos(a) * d * 1.3, cy + math.sin(a) * d * 0.8, r, r * (0.7 + rng.random() * 0.5)))
    c.paint(blur(m, 0.3), colour, alpha)


# ---------------------------------------------------------------- wounds on skin
def slash(seed, stage):
    """0 fresh, 1 closing (sealed from the left with gold thread), 2 healed scar."""
    rng = np.random.default_rng(seed)
    length, bow = 186, 0.05 + rng.random() * 0.05
    pts = spine(rng, length, bow)
    c = Canvas()
    open_from = (0.0, 0.52, 1.01)[stage]
    swell = noise(seed + 1, 40)
    if stage < 2:
        # inflamed skin round the cut
        halo = poly_mask(lens(pts, 26, 0.5, seed + 2, 0.3), 9)
        c.paint(halo, INFLAME, 0.42 * (0.55 + 0.6 * swell) * (1.0 if stage == 0 else 0.6), height=0.22 * halo * (0.6 + 0.6 * swell))
        # shadow cast into the skin just round the lips
        c.paint(poly_mask(lens(pts, 16, 0.7, seed + 3, 0.25, open_from), 2.2), (70, 14, 16), 0.45)
        # swollen lips: raw flesh, lighter at the rim
        lips = poly_mask(lens(pts, 13.5, 0.72, seed + 3, 0.25, open_from), 0.5)
        inner = blur(poly_mask(lens(pts, 6.5, 0.9, seed + 4, 0.2, open_from)), 3.5)
        tissue = noise(seed + 5, 10, 3)
        c.paint(lips, mix(RAW_LIGHT, RAW, np.clip(inner * 1.6 + tissue * 0.3 - 0.1, 0, 1)), 1.0, height=0.75 - inner * 0.5 + tissue * 0.15, wet=0.55)
        bevel(c, lips, 1.6, 0.4, 0.35)
        pen_edge(c, lips, seed + 12, 1.2)
        # the depth: dark, wet, mottled with clotting blood
        core = poly_mask(lens(pts, 6.8, 0.95, seed + 6, 0.3, open_from + 0.02, 0.98), 0.4)
        c.paint(core, mix(BLOOD, DEEP, np.clip(blur(core, 1.5) * 1.4 + tissue * 0.4 - 0.3, 0, 1)), 1.0, height=-0.9 * blur(core, 1.5) + tissue * 0.1, wet=1.0)
        bevel(c, core, 1.2, 0.0, 0.5, sunk=True)
        clot = np.clip((noise(seed + 7, 6, 3) - 0.55) * 4, 0, 1) * blur(lips, 1) * (1 - core)
        c.paint(clot, CLOT, 0.7, height=0.45, wet=0.35)
        # a wet sheen along the upper inside edge, broken up
        sheen_pts = [(x, y - 4.2 * math.sin(math.pi * t) - 0.6) for x, y, t in pts if max(open_from + 0.1, 0.18) < t < 0.8]
        if len(sheen_pts) > 2:
            broken = np.clip((noise(seed + 8, 14, 2) - 0.42) * 5, 0, 1)
            c.paint(line_mask(sheen_pts, 1.1, 0.35) * broken, SHEEN, 0.75)
        # blood welling over the lower lip
        lower_lip = np.clip(lips - shift(lips, 0, -5), 0, 1) * np.clip((noise(seed + 11, 16, 2) - 0.3) * 2.5, 0, 1)
        c.paint(blur(lower_lip, 0.8), BLOOD, 0.75, height=0.6, wet=0.95)
        if LIVING_BLOOD:
            drips(c, rng, pts, 1, 7, open_from)  # only a bead at the lip: the runs are their own growing cards (Drip cells)
        else:
            drips(c, rng, pts, 2 if stage == 0 else 1, 26 if stage == 0 else 12, open_from)
        if stage == 0:
            spatter(c, rng, 9, 6, 14, 40, 1.4)
    if stage > 0:
        upto = open_from if stage == 1 else 1.0
        seam_pts = [(x, y) for x, y, t in pts if 0.03 < t < upto]
        if len(seam_pts) > 2:
            if stage == 2:
                c.paint(poly_mask(lens(pts, 8, 0.6, seed + 9, 0.2), 4), SCAR_PINK, 0.28)
            seam = line_mask(seam_pts, 3.2 if stage == 1 else 1.8, 0.5)
            c.paint(seam, mix(SCAR_PINK, SCAR, np.clip(noise(seed + 10, 20, 2) * 1.4 - 0.2, 0, 1)), 0.95 if stage == 1 else 0.55, height=0.5 if stage == 1 else 0.35, wet=0.1)
            bevel(c, seam, 1.0, 0.45, 0.3)
            if stage == 2:
                # cross-hatch where the skin knitted, very faint
                for i in range(5, len(seam_pts) - 5, 9):
                    x, y = seam_pts[i]
                    c.paint(line_mask([(x - 1, y - 4), (x + 1, y + 4)], 1.1, 0.4), SCAR, 0.35)
        if stage == 1:
            # gold thread: diagonal stitches with a warm glow, the spark at the seal's leading end
            stitch = np.zeros((N, N), np.float32)
            for i in range(4, int(96 * upto) - 2, 8):
                x, y, _ = pts[i]
                stitch = np.maximum(stitch, line_mask([(x - 3.4, y - 9.5), (x + 3.4, y + 9.5)], 3.3, 0.3))
            c.paint(blur(stitch, 1.5), GOLD_GLOW, 0.25)
            c.paint(stitch, GOLD, 1.0, height=0.8, wet=0.2)
            bevel(c, stitch, 0.8, 0.4, 0.3)
            sx, sy, _ = pts[int(96 * upto)]
            c.paint(ellipse_mask(sx, sy, 7, 7, 3), GOLD_GLOW, 0.5)
    return c


def stab(seed, stage):
    rng = np.random.default_rng(seed)
    c = Canvas()
    k = (1.0, 0.55, 0.0)[stage]
    angle = rng.random() * 0.6 - 0.3

    def blob(r, wob, s):
        rs = np.random.default_rng(s)
        ph = rs.random(3) * 6.28
        pts = []
        for i in range(64):
            a = i / 64 * math.tau
            rr = r * (1 + wob * math.sin(a * 3 + ph[0]) + wob * 0.6 * math.sin(a * 5 + ph[1]) + wob * 0.3 * math.sin(a * 9 + ph[2]))
            x, y = math.cos(a) * rr * 1.35, math.sin(a) * rr * 0.72
            pts.append((x * math.cos(angle) - y * math.sin(angle), x * math.sin(angle) + y * math.cos(angle)))
        return pts

    if k > 0:
        swell = noise(seed + 1, 30)
        swollen = ellipse_mask(0, 2, 46 * k + 8, 38 * k + 8, 12)
        c.paint(swollen, INFLAME, 0.45 * (0.5 + 0.6 * swell) * (1 if stage == 0 else 0.6), height=0.35 * swollen)
        c.paint(ellipse_mask(0, 3, 38 * k + 4, 30 * k + 4, 8), (92, 40, 70), 0.22)  # bruising from the blow
        c.paint(poly_mask(blob(22 * k, 0.1, seed + 2), 2.4), (70, 14, 16), 0.5)
        lips = poly_mask(blob(18 * k, 0.12, seed + 2), 0.4)
        tissue = noise(seed + 3, 8, 3)
        inner = blur(poly_mask(blob(9 * k, 0.1, seed + 4)), 3)
        c.paint(lips, mix(RAW_LIGHT, RAW, np.clip(inner * 1.7 + tissue * 0.3 - 0.1, 0, 1)), 1.0, height=0.8 - inner * 0.5, wet=0.55)
        bevel(c, lips, 1.5, 0.45, 0.35)
        pen_edge(c, lips, seed + 12, 1.1)
        core = poly_mask(blob(9.5 * k, 0.14, seed + 4), 0.4)
        c.paint(core, mix(BLOOD, DEEP, np.clip(blur(core, 2) * 1.6 - 0.2, 0, 1)), 1.0, height=-1.0 * blur(core, 2), wet=1.0)
        bevel(c, core, 1.0, 0.0, 0.55, sunk=True)
        c.paint(ellipse_mask(-4 * k, -4 * k, 3.2 * k, 1.4 * k, 0.6), SHEEN, 0.7)
        pts = [(0, 0, 0.5)] * 3
        if not LIVING_BLOOD:
            drips(c, rng, [(0, 4 * k, t / 10) for t in range(11)], 1 if stage else 2, 34 * k, 0.0, 3.0)
        del pts
        if stage == 0:
            spatter(c, rng, 7, 4, 8, 34, 1.3)
    if stage > 0:
        col = GOLD if stage == 1 else SCAR
        star = np.zeros((N, N), np.float32)
        for a in (0.5, 2.1, 3.7):
            star = np.maximum(star, line_mask([(math.cos(a) * 3, math.sin(a) * 3), (math.cos(a) * 15, math.sin(a) * 11)], 2.6 if stage == 1 else 2.2, 0.4))
        if stage == 2:
            c.paint(ellipse_mask(0, 0, 14, 10, 4), SCAR_PINK, 0.3)
        else:
            c.paint(blur(star, 1.5), GOLD_GLOW, 0.25)
        c.paint(star, col, 1.0 if stage == 1 else 0.5)
        bevel(c, star, 0.9, 0.45, 0.25)
    return c


def bruise(seed, stage):
    """Deep purple-blue in the middle, red-violet round it; heals through green to a yellow ghost."""
    c = Canvas()
    n1, n2, n3 = noise(seed, 80, 3), noise(seed + 1, 34, 2), noise(seed + 2, 20, 2)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    x = (xx / K - CELL / 2) / 92
    y = (yy / K - CELL / 2) / 70
    rng = np.random.default_rng(seed)
    # one patch of 3-4 lobes of different sizes, its outline broken by noise (never a disc)
    lobes = 3 + int(rng.random() * 2)
    field = np.zeros((N, N), np.float32)
    for i in range(lobes):
        a = i / lobes * math.tau + rng.random() * 1.2
        d = 0.18 + rng.random() * 0.3 if i else 0.0
        rad = (0.62 if i == 0 else 0.3 + rng.random() * 0.25)
        lx, ly = math.cos(a) * d, math.sin(a) * d
        field = np.maximum(field, 1 - np.sqrt((x - lx) ** 2 + (y - ly) ** 2) / rad)
    field = np.clip(field * 1.1 + (n1 - 0.5) * 0.5 + (n2 - 0.5) * 0.3, 0, 1)
    r = np.sqrt(x ** 2 + y ** 2)
    shape = np.clip(field * 2.2, 0, 1) ** 1.2
    shape *= np.clip((1.05 - r) * 4, 0, 1)
    if stage == 0:
        outer, mid, core = _lerp(_lerp(WINE_SOFT, (110, 70, 110), 0.5), FOG, 0.35), _lerp((92, 52, 92), FOG, 0.35), _lerp((46, 32, 66), FOG, 0.2)
        strength = 0.72
    elif stage == 1:
        outer, mid, core = (150, 140, 70), (110, 92, 86), (86, 62, 92)
        strength = 0.52
    else:
        outer, mid, core = (176, 160, 92), (164, 150, 90), (150, 132, 96)
        strength = 0.3
    depth = np.clip(field * 1.6 - 0.45 + (n3 - 0.5) * 0.25, 0, 1)
    colour = np.where(depth[..., None] < 0.5, mix(outer, mid, depth * 2), mix(mid, core, depth * 2 - 1))
    c.paint(blur(shape, 2), colour, strength * (0.85 + 0.2 * n3), height=0.3 * blur(shape, 6) * (1.0 if stage == 0 else 0.4))
    if stage == 0:
        # broken vessels: tiny dark red points where the blow landed
        pet = np.clip((noise(seed + 3, 3, 1) - 0.86) * 10, 0, 1) * np.clip(field * 3 - 2.0, 0, 1)
        c.paint(pet, (104, 18, 36), 0.6)
        # slight swelling catches the light
        c.shade(blur(np.clip(shape - shift(shape, 6, 6), 0, 1), 4), INK_T, 0.12)
    return c


def crack(seed, stage):
    """A skull blow: the skin split along fracture lines over a dark swelling; sealed with gold, then pale lines."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    paths = []

    def walk(x, y, a, n, w):
        pts = [(x, y)]
        for i in range(n):
            a += (rng.random() - 0.5) * 1.0
            x += math.cos(a) * 13
            y += math.sin(a) * 13
            pts.append((x, y))
            if i == 2 and w > 2:
                walk(x, y, a + (0.9 if rng.random() > 0.5 else -0.9), 3, w * 0.6)
        paths.append((pts, w))

    for a in (0.3, 2.3, 4.2):
        walk(0, 0, a + rng.random() * 0.5, 5, 3.6)
    lines = np.zeros((N, N), np.float32)
    for pts, w in paths:
        lines = np.maximum(lines, line_mask(pts, w * (1.0 if stage == 0 else 0.75), 0.3))
    if stage == 0:
        c.paint(ellipse_mask(0, 0, 70, 58, 16), (80, 36, 84), 0.4 * (0.6 + 0.5 * noise(seed + 1, 30)))
        c.paint(blur(lines, 5), INFLAME, 0.5)
        lips = blur(lines, 1.2)
        c.paint(np.clip(lips * 1.8, 0, 1), RAW, 0.9, height=0.45, wet=0.5)
        c.paint(lines, mix(BLOOD, DEEP, np.clip(noise(seed + 2, 8, 2) * 1.3 - 0.1, 0, 1)), 1.0, height=-0.7, wet=1.0)
        bevel(c, np.clip(lips * 1.8, 0, 1), 1.0, 0.3, 0.3)
        spatter(c, rng, 5, 0, 4, 30, 1.2)
    elif stage == 1:
        c.paint(ellipse_mask(0, 0, 60, 50, 16), (120, 100, 90), 0.25)
        c.paint(blur(lines, 2), GOLD_GLOW, 0.3)
        c.paint(lines, GOLD, 1.0, height=0.5, wet=0.2)
        bevel(c, lines, 0.8, 0.5, 0.25)
    else:
        c.paint(blur(lines, 2), SCAR_PINK, 0.25)
        c.paint(lines, SCAR, 0.45, height=0.25)
        bevel(c, lines, 0.7, 0.35, 0.2)
    return c


def blackeye(seed, stage):
    """A swollen ring round the socket, heaviest below; the eye itself stays the face's own drawing."""
    c = Canvas()
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    x = (xx / K - CELL / 2)
    y = (yy / K - CELL / 2)
    yl = np.where(y > 0, y / 1.35, y)  # reaches further below the eye
    r = np.sqrt((x / 52) ** 2 + (yl / 32) ** 2)
    n1, n2 = noise(seed, 44, 3), noise(seed + 1, 22, 2)
    ring = np.clip(1.1 - np.maximum(r - 0.75, 0) * 2.2 + (n1 - 0.5) * 0.5, 0, 1) * np.clip((1.45 - r) * 3, 0, 1)
    ring *= 0.25 + 0.75 * np.clip((r - 0.3) * 2.2, 0, 1) ** 1.5  # the eye itself shows through
    ring *= 1 - 0.45 * np.clip((-y - 10) / 16, 0, 1)  # lighter towards the brow
    if stage == 0:
        outer, core, strength = _lerp(WINE_SOFT, (110, 70, 110), 0.5), (44, 28, 62), 0.76
    elif stage == 1:
        outer, core, strength = (150, 136, 74), (92, 66, 96), 0.55
    else:
        outer, core, strength = (176, 160, 92), (150, 134, 96), 0.3
    depth = np.clip(ring * 1.4 - 0.2 + (n2 - 0.5) * 0.3, 0, 1)
    c.paint(blur(ring, 2.5), mix(outer, core, depth), strength * (0.8 + 0.3 * n2), height=0.35 * blur(ring, 5) * (1.0 if stage == 0 else 0.4))
    if stage == 0:
        # a faint crease under the swollen lower lid
        crease = np.clip(1 - np.abs(np.sqrt((x / 46) ** 2 + ((y - 20) / 18) ** 2) - 1) * 10, 0, 1) * (y > 24)
        c.paint(blur(crease, 1.5), (40, 14, 30), 0.2)
    return c


def graze(seed, stage):
    """A scrape: raw patch dragged one way, fine scratches, beads of blood; then scab, then faint pink."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    patch = poly_mask([(-80 + rng.random() * 8, -10), (-40, -34), (30, -38), (84, -22), (90, 0), (60, 22), (-20, 30), (-74, 18)], 10)
    patch *= 0.6 + 0.6 * noise(seed + 1, 24, 3)
    scratches = np.zeros((N, N), np.float32)
    for i in range(14):
        yv = -32 + i * 4.8 + (rng.random() - 0.5) * 3
        x0 = -78 + rng.random() * 36
        ln = 50 + rng.random() * 90
        pts = [(x0 + ln * j / 8, yv - 6 * (j / 8) ** 1.5 + math.sin(j + i) * 0.6) for j in range(9)]
        scratches = np.maximum(scratches, line_mask(pts, 0.9 + rng.random() * 1.3, 0.3) * (0.5 + rng.random() * 0.5))
    if stage == 0:
        c.paint(blur(patch, 4), INFLAME, 0.45)
        c.paint(np.clip(patch * 1.3, 0, 1), mix(RAW_LIGHT, RAW, noise(seed + 2, 14, 2)), 0.6)
        c.paint(scratches, mix(RAW, BLOOD, noise(seed + 3, 10, 2)), 0.95, height=-0.4, wet=0.8)
        bevel(c, scratches, 0.7, 0.0, 0.4, sunk=True)
        beads = np.clip((noise(seed + 4, 3, 1) - 0.7) * 10, 0, 1) * scratches
        c.paint(blur(beads, 0.8), BLOOD, 1.0, height=0.5, wet=1.0)
        c.paint(shift(blur(beads, 0.4), -0.6, -0.6) * 0.6, SHEEN, 0.4)
    elif stage == 1:
        c.paint(blur(patch, 4), INFLAME, 0.22)
        scab = np.clip(scratches * 1.4 + blur(np.clip((noise(seed + 5, 10, 2) - 0.6) * 3, 0, 1) * patch, 1), 0, 1)
        c.paint(scab, mix((112, 46, 34), (70, 24, 20), noise(seed + 6, 4, 2)), 0.9, height=0.4 + 0.2 * noise(seed + 7, 4, 2), wet=0.15)
        bevel(c, scab, 0.7, 0.35, 0.3)
    else:
        c.paint(patch, SCAR_PINK, 0.25)
        c.paint(scratches, SCAR, 0.45)
    return c


# ---------------------------------------------------------------- what the wound does to what is worn
def tear(seed):
    """Torn weave: a ragged gap with frayed threads; light so the game tints it with the garment colour."""
    rng = np.random.default_rng(seed)
    pts = spine(rng, 200, 0.07)
    c = Canvas()
    gap_outline = lens(pts, 17, 0.6, seed + 1, 0.4)
    c.paint(poly_mask(lens(pts, 25, 0.6, seed + 1, 0.3), 5), (60, 50, 46), 0.35)  # the cloth puckers round it
    # frayed threads: light strands hanging across the edges
    threads = np.zeros((N, N), np.float32)
    for i in range(4, 93, 3):
        x, y, t = pts[i]
        w = 17 * math.sin(math.pi * t) ** 0.6
        for sgn in (-1, 1):
            ln = w * (0.15 + rng.random() * 0.35) + 2
            threads = np.maximum(threads, line_mask([(x, y + sgn * (w + 2)), (x + (rng.random() - 0.5) * 6, y + sgn * (w - ln))], 0.9 + rng.random() * 0.7, 0.2))
    gap = poly_mask(gap_outline, 0.6)
    c.paint(gap, mix((40, 24, 22), (16, 10, 10), blur(gap, 3)), 0.96, height=-0.8 * blur(gap, 2))
    soak = gap * np.clip((noise(seed + 2, 12, 2) - 0.45) * 3, 0, 1)
    c.paint(soak, (96, 16, 20), 0.55, wet=0.9 * soak)  # blood in the gap
    # a lighter torn edge, then 5 longer frayed strands hanging off the lips
    rim = np.clip(poly_mask(lens(pts, 19.5, 0.6, seed + 1, 0.4), 0.5) - gap, 0, 1)
    c.paint(rim, (255, 255, 255), 0.6)
    for i in range(5):
        x, y, t = pts[12 + i * 17]
        w = 17 * math.sin(math.pi * t) ** 0.6
        sgn = -1 if i % 2 else 1
        ln = w * (0.55 + rng.random() * 0.3)
        bend = (rng.random() - 0.5) * 8
        threads = np.maximum(threads, line_mask([(x, y + sgn * (w + 1)), (x + bend * 0.5, y + sgn * (w - ln * 0.5)), (x + bend, y + sgn * (w - ln))], 1.8, 0.25))
    c.paint(threads, (255, 255, 255), 0.95, height=0.4)
    bevel(c, threads, 0.6, 0.0, 0.4)
    return c


def rent(seed):
    """A cut through plate: a dark gouge, its lower lip catching light as bright torn metal, scratches running off."""
    rng = np.random.default_rng(seed)
    pts = spine(rng, 196, 0.05)
    c = Canvas()
    for i in range(6):  # glancing scratches either end
        x0 = (-1 if i % 2 else 1) * (70 + rng.random() * 26)
        y0 = (rng.random() - 0.5) * 10
        c.paint(line_mask([(x0, y0), (x0 + (-1 if i % 2 else 1) * (12 + rng.random() * 18), y0 + (rng.random() - 0.5) * 4)], 0.8, 0.2), (255, 255, 255), 0.7)
    groove = poly_mask(lens(pts, 9, 0.7, seed + 1, 0.18, skew=0.15), 0.4)
    c.paint(blur(groove, 2.5), (20, 16, 16), 0.5)  # soot and shadow round the cut
    burr = np.clip(poly_mask(lens(pts, 10.5, 0.7, seed + 2, 0.15, skew=-0.25), 0.5) - groove, 0, 1)
    lower_half = np.clip(burr - shift(burr, 0, 2.5), 0, 1)
    c.paint(burr, (150, 150, 150), 0.8, height=0.5)
    c.paint(lower_half, (255, 255, 255), 0.7)  # thin bright torn edge (the ink burr once tinted)
    c.paint(groove, mix(_lerp(BG, FOG, 0.4), BG, blur(groove, 2)), 1.0, height=-1.0 * blur(groove, 1.5))
    bevel(c, groove, 1.2, 0.0, 0.6, sunk=True)
    return c


def dent(seed):
    """A blunt blow on plate: a bowl with its upper side in shadow and its lower lip lit, a few creases where it struck."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    bowl = ellipse_mask(0, 0, 54, 42, 6)
    c.paint(bowl, (120, 120, 120), 0.35, height=-0.9 * bowl)
    upper = np.clip(bowl - shift(ellipse_mask(0, 0, 54, 42, 6), 7, 9), 0, 1)
    lower = np.clip(bowl - shift(ellipse_mask(0, 0, 54, 42, 6), -7, -9), 0, 1)
    c.paint(blur(upper, 4), (22, 20, 20), 0.75)
    c.paint(blur(lower, 3), (255, 255, 255), 0.85)
    rim = np.clip(ellipse_mask(0, 0, 58, 46, 1.5) - ellipse_mask(0, 0, 53, 41, 1.5), 0, 1)
    c.paint(rim * np.clip(np.linspace(-1, 1, N)[None, :] * 0 + 1, 0, 1), (255, 255, 255), 0.35)
    for i in range(3):
        a = math.radians(200 + i * 28 + rng.random() * 10)  # the upper-left side the blow came from
        r0 = 48 + rng.random() * 4
        arc = [(math.cos(a + k * 0.06) * (r0 + k * 3.2) * 1.15, math.sin(a + k * 0.06) * (r0 + k * 3.2) * 0.9) for k in range(6)]
        crease = line_mask(arc, 1.4, 0.3)
        c.paint(crease, (30, 26, 26), 0.6, height=-0.3)
        c.paint(shift(crease, 0.8, 0.8), (255, 255, 255), 0.4)
    return c


def drip(seed):
    """A run of blood for the living-blood cards: starts wide at the top edge of the cell, runs down, ends in a bead.
    The game shows it on a card whose height grows from 0 (the Texture tile stays put, so the run is revealed,
    never stretched) and darkens it as it dries."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    top, bottom = -118, 70 + rng.random() * 40
    path = []
    x = (rng.random() - 0.5) * 6
    for i in range(41):
        t = i / 40
        x += (rng.random() - 0.5) * 2.4 + math.sin(t * 9 + seed) * 0.5
        path.append((x, top + (bottom - top) * t))
    run = np.zeros((N, N), np.float32)
    for i in range(40):
        t = i / 40
        w = 20 * (1 - t) ** 1.4 + 7 + 2 * math.sin(t * 23 + seed)
        run = np.maximum(run, line_mask(path[i:i + 2], w))
    bx, by = path[-1]
    bead = ellipse_mask(bx, by + 3, 8.5, 10.5)
    bead = np.maximum(bead, ellipse_mask(path[0][0], top + 4, 26, 9))  # where it spills over the lip
    m = blur(np.maximum(run, bead), 0.4)
    depth = blur(m, 1.2)
    c.paint(m, mix(BLOOD, CLOT, np.clip(noise(seed + 1, 18, 2) * 0.8, 0, 1)), 0.96, height=0.7 * depth, wet=1.0)
    hl = line_mask([(p[0] - 3.0, p[1]) for p in path[3:36]], 1.6, 0.4)
    c.paint(hl * np.clip((noise(seed + 2, 10, 2) - 0.35) * 3, 0, 1), SHEEN, 0.45)
    return c


KINDS = {
    "Slash": (slash, 3, 3), "Stab": (stab, 2, 3), "Bruise": (bruise, 3, 3), "Crack": (crack, 2, 3),
    "BlackEye": (blackeye, 2, 3), "Graze": (graze, 2, 3), "Tear": (tear, 2, 1), "Rent": (rent, 2, 1), "Dent": (dent, 1, 1),
    "Drip": (drip, 3, 1),
}
METAL = {"Rent", "Dent"}  # worn plate: smoother than skin where it is not cut
STAGES = ("Fresh", "Closing", "Healed")


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "injuries")
    os.makedirs(out, exist_ok=True)
    only = sys.argv[2] if len(sys.argv) > 2 else None
    count = 0
    for kind, (fn, variants, stages) in KINDS.items():
        if only and kind != only:
            continue
        for v in range(1, variants + 1):
            seed = v * 7919 + 13
            for s in range(stages):
                c = fn(seed, s) if stages > 1 else fn(seed)
                name = kind + str(v) + ("_" + STAGES[s] if stages > 1 else "")
                c.image().save(os.path.join(out, name + ".png"))
                normal, rough = c.maps(dry=0.4 if kind in METAL else 0.72)
                normal.save(os.path.join(out, name + "_n.png"))
                rough.save(os.path.join(out, name + "_r.png"))
                count += 1
    print(count, "drawings (colour, normal, roughness) ->", out)


if __name__ == "__main__":
    main()
