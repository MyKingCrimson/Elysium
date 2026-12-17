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
    """Blood running from the lower lip, never ruler-straight: each run starts thin, wobbles, swells to a bead;
    one run may stop short and one may split round a skin crease."""
    short = int(rng.integers(0, count)) if count > 1 else -1
    split = int(rng.integers(0, count)) if count > 2 else -1
    for k in range(count):
        t = start + (1 - start) * (0.2 + rng.random() * 0.6)
        x, y, _ = pts[int(t * (len(pts) - 1))]
        lip = 6 * math.sin(math.pi * t) + 2
        ln = length * (0.3 + rng.random() * 0.9) * (0.35 if k == short else 1.0)
        ph, amp, lean = rng.random() * 6, 0.8 + rng.random() * 1.6, (rng.random() - 0.5) * 0.25
        path = [(x + math.sin(i * 0.55 + ph) * amp * (i / 12) + lean * ln * i / 12, y + lip + ln * i / 12) for i in range(13)]
        stroke = np.zeros((N, N), np.float32)
        for i in range(12):
            u = i / 12
            w = width * (0.45 + 0.35 * u + 0.25 * math.sin(u * 7 + ph) ** 2)  # thin at the lip, swelling as it runs
            stroke = np.maximum(stroke, line_mask(path[i:i + 2], w))
        ends = [path[-1]]
        if k == split:
            fork = 7 + int(rng.integers(0, 3))
            side = 1 if rng.random() < 0.5 else -1
            branch = [(path[fork][0] + side * j * 1.3, path[fork][1] + j * 2.6) for j in range(6)]
            for j in range(5):
                stroke = np.maximum(stroke, line_mask(branch[j:j + 2], width * (0.55 - 0.05 * j)))
            ends.append(branch[-1])
        m = stroke
        for ex, ey in ends:
            m = np.maximum(m, ellipse_mask(ex, ey + 1, width * (0.9 + 0.3 * rng.random()), width * 1.15))
        c.paint(blur(m, 0.4), BLOOD, 0.95, height=0.5 * blur(m, 0.8), wet=0.95)
        c.shade(blur(m - shift(m, 0.8, 0), 0.4), (60, 4, 8), 0.5)
        hl = line_mask([(p[0] - width * 0.25, p[1]) for p in path[3:10]], 0.6, 0.3)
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
    """A scrape: an irregular patch of short, broken scuffs all dragged one way; raw in the centre, the edge flaked
    with lifted skin; then scab, then faint pink."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    field = contusion_field(seed + 40, 96, 44, 5)
    patch = np.clip(field * 2.4 - 0.2, 0, 1)
    core = np.clip(field * 2.0 - 0.9, 0, 1)
    scuffs = np.zeros((N, N), np.float32)
    for _ in range(46):
        x0, y0 = (rng.random() - 0.5) * 170, (rng.random() - 0.5) * 70
        ln = 8 + rng.random() * 26
        sl = 0.12 + (rng.random() - 0.5) * 0.12
        seg = [(x0 + ln * j / 3, y0 - sl * ln * j / 3 + (rng.random() - 0.5) * 1.2) for j in range(4)]
        scuffs = np.maximum(scuffs, line_mask(seg, 0.8 + rng.random() * 1.6, 0.3) * (0.4 + rng.random() * 0.6))
    scuffs *= np.clip(patch * 1.6, 0, 1)
    edge = np.clip(patch - np.clip(field * 2.4 - 0.7, 0, 1), 0, 1)
    flakes = edge * np.clip((noise(seed + 8, 3, 2) - 0.55) * 5, 0, 1)
    if stage == 0:
        c.paint(blur(patch, 5), INFLAME, 0.3)
        c.paint(patch * (0.5 + 0.5 * noise(seed + 2, 6, 2)), mix(RAW, _lerp(RAW, BLOOD, 0.5), noise(seed + 3, 10, 2)), 0.5, height=-0.15, wet=0.4)
        c.paint(blur(core, 1.5), mix(_lerp(RAW, BLOOD, 0.4), BLOOD, noise(seed + 4, 8, 2)), 0.8, height=-0.3, wet=0.9)  # raw centre
        c.paint(scuffs, mix(_lerp(RAW, BG, 0.25), BLOOD, noise(seed + 5, 10, 2)), 0.9, height=-0.4, wet=0.7)
        bevel(c, scuffs, 0.7, 0.0, 0.4, sunk=True)
        c.paint(flakes, _lerp(INK_T, RAW, 0.5), 0.55, height=0.5, wet=0.0)  # lifted skin at the edge
        beads = np.clip((noise(seed + 6, 3, 1) - 0.72) * 10, 0, 1) * core
        c.paint(blur(beads, 0.8), BLOOD, 1.0, height=0.5, wet=1.0)
    elif stage == 1:
        c.paint(blur(patch, 4), INFLAME, 0.18)
        scab = np.clip(scuffs * 1.2 + blur(core, 1.5), 0, 1)
        c.paint(scab, mix((112, 46, 34), (70, 24, 20), noise(seed + 6, 4, 2)), 0.9, height=0.4 + 0.2 * noise(seed + 7, 4, 2), wet=0.15)
        bevel(c, scab, 0.7, 0.35, 0.3)
    else:
        c.paint(patch, SCAR_PINK, 0.22)
        c.paint(scuffs, SCAR, 0.35)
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
    variant = (seed - 13) // 7919  # 1 splits round a crease, 2 stops short, 3 runs long with a swelling bulge
    c = Canvas()
    top = -118
    bottom = (8 + rng.random() * 20) if variant == 2 else 70 + rng.random() * 40
    ph = rng.random() * 6
    path = []
    for i in range(49):
        t = i / 48
        # a slow wander across the skin plus a small tremor: no ruler-straight runs
        x = 9 * math.sin(t * 3.1 + ph) * t + 4 * math.sin(t * 8.3 + ph * 2) * t + (rng.random() - 0.5) * 0.8
        path.append((x, top + (bottom - top) * t))
    run = np.zeros((N, N), np.float32)
    for i in range(48):
        t = i / 48
        # thin just under the spill, then swelling and pinching as blood gathers, fattest before the bead
        w = 5 + 9 * t ** 1.3 + 4 * math.sin(t * 11 + ph) ** 2 + (7 * math.exp(-((t - 0.55) / 0.08) ** 2) if variant == 3 else 0)
        run = np.maximum(run, line_mask(path[i:i + 2], w))
    ends = [path[-1]]
    if variant == 1:
        f = 28
        side = 1 if rng.random() < 0.5 else -1
        fx, fy = path[f]
        branch = [(fx + side * (j * 3.2 + j * j * 0.25), fy + j * 7.5) for j in range(9)]
        for j in range(8):
            run = np.maximum(run, line_mask(branch[j:j + 2], 6.5 - 0.3 * j))
        ends.append(branch[-1])
    bead_r = 6.5 if variant == 2 else 9.0
    m = np.maximum(run, ellipse_mask(path[0][0], top + 3, 11, 5))  # where it spills over the lip
    for ex, ey in ends:
        m = np.maximum(m, ellipse_mask(ex, ey + 3, bead_r, bead_r * 1.2))
    m = blur(m, 0.4)
    depth = blur(m, 1.2)
    c.paint(m, mix(BLOOD, CLOT, np.clip(noise(seed + 1, 18, 2) * 0.8, 0, 1)), 0.96, height=0.7 * depth, wet=1.0)
    hl = line_mask([(p[0] - 3.0, p[1]) for p in path[5:40]], 1.6, 0.4)
    c.paint(hl * np.clip((noise(seed + 2, 10, 2) - 0.35) * 3, 0, 1), SHEEN, 0.45)
    return c


# ---------------------------------------------------------------- anatomical set (v4): the wound shows what made it
FAT = _lerp(_hex("#C2A059"), RAW, 0.3)       # subcutaneous fat in a gaping cut: dull yellow, never paper-white
DERMIS = _lerp(RAW, RAW_LIGHT, 0.55)         # the cut edge of the skin itself: pink, only the wet shine is bright
MUSCLE = _lerp(WINE_SOFT, BG, 0.25)          # raw muscle under the fat
BONE = _lerp(INK_T, (226, 216, 196), 0.5)    # bone, never pure white
PLUM = _lerp((92, 52, 92), FOG, 0.3)         # a bruise's deep colour
PLUM_EDGE = _lerp(_lerp(WINE_SOFT, (110, 70, 110), 0.5), FOG, 0.35)
YELLOWED = (150, 140, 70)                    # a bruise on its way out


def layered_gape(c, outline, seed, fibre_turn=0.5, bleed=1.0):
    """Fills a gaping wound in anatomical layers: skin edge, yellow fat, red muscle with fibres, a dark wet depth.
    outline(scale) returns the wound's outline at a share of its full width, so the layers nest."""
    tissue = noise(seed + 50, 8, 3)
    skin = poly_mask(outline(1.0), 0.5)
    fat = poly_mask(outline(0.8), 0.6)
    muscle = poly_mask(outline(0.55), 0.6)
    deep = poly_mask(outline(0.28), 0.8)
    c.paint(poly_mask(outline(1.35), 2.4), (70, 14, 16), 0.45)  # shadow into the skin round the gape
    c.paint(skin, DERMIS, 1.0, height=0.7, wet=0.4)
    lobules = np.clip(0.55 + (noise(seed + 51, 3.5, 2) - 0.5) * 1.6, 0, 1)
    c.paint(fat, mix(FAT, _lerp(FAT, RAW, 0.5), 1 - lobules), 1.0, height=0.45 + 0.2 * lobules, wet=0.6)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / K
    fibres = 0.5 + 0.5 * np.sin((xx * math.cos(fibre_turn) + yy * math.sin(fibre_turn)) * 1.9 + tissue * 4)
    c.paint(muscle, mix(MUSCLE, _lerp(MUSCLE, BG, 0.35), fibres * 0.8), 1.0, height=0.1 + 0.1 * fibres, wet=0.85)
    c.paint(deep, mix(BLOOD, DEEP, np.clip(blur(deep, 1.5) * 1.5, 0, 1)), 1.0, height=-0.9 * blur(deep, 1.2), wet=1.0)
    pool = np.clip(muscle - shift(muscle, 0, -4), 0, 1) * np.clip((noise(seed + 52, 14, 2) - 0.3) * 2.5, 0, 1)
    c.paint(blur(pool, 0.7), BLOOD, 0.85 * bleed, height=0.2, wet=1.0)  # blood pooling in the lower half
    bevel(c, skin, 1.4, 0.18, 0.3)
    pen_edge(c, skin, seed + 53, 1.1, 0.8)
    return skin


def stitched_seam(c, pts, upto, seed, healed):
    seam_pts = [(x, y) for x, y, t in pts if 0.03 < t < upto]
    if len(seam_pts) < 3:
        return
    if healed:
        c.paint(poly_mask(lens(pts, 9, 0.6, seed + 9, 0.2), 4), SCAR_PINK, 0.22, height=0.15)
    seam = line_mask(seam_pts, 1.8 if healed else 3.2, 0.5)
    c.paint(seam, mix(SCAR_PINK, SCAR, np.clip(noise(seed + 10, 20, 2) * 1.4 - 0.2, 0, 1)), 0.55 if healed else 0.95, height=0.35 if healed else 0.5, wet=0.1)
    bevel(c, seam, 1.0, 0.4, 0.3)
    if not healed:
        stitch = np.zeros((N, N), np.float32)
        for i in range(4, int(96 * upto) - 2, 8):
            x, y, _ = pts[i]
            stitch = np.maximum(stitch, line_mask([(x - 3.4, y - 9.5), (x + 3.4, y + 9.5)], 3.3, 0.3))
        c.paint(blur(stitch, 1.5), GOLD_GLOW, 0.25)
        c.paint(stitch, GOLD, 1.0, height=0.8, wet=0.2)
        bevel(c, stitch, 0.8, 0.4, 0.3)


def laceration(seed, stage, length=180, width=17, bleed=1.0):
    """A cut that gapes: skin edge, fat and muscle show; it bleeds from the lower lip. Closing = stitched from the left."""
    rng = np.random.default_rng(seed)
    pts = spine(rng, length, 0.04 + rng.random() * 0.04)
    c = Canvas()
    open_from = (0.0, 0.5, 1.01)[stage]
    if stage < 2:
        halo = poly_mask(lens(pts, width * 2.2, 0.5, seed + 2, 0.3), 9)
        c.paint(halo, INFLAME, 0.4 * (1.0 if stage == 0 else 0.6), height=0.25 * halo)
        k = 1.0 if stage == 0 else 0.7
        outline = lambda f: lens(pts, width * k * f, 0.72, seed + 3, 0.22, open_from)
        layered_gape(c, outline, seed, 0.4, bleed)
        if stage == 0:
            spatter(c, rng, int(6 * bleed), 4, 16, 36, 1.3)
    if stage > 0:
        stitched_seam(c, pts, open_from if stage == 1 else 1.0, seed, stage == 2)
    return c


def nick(seed, stage):
    """A shallow incised cut: a fine straight line that barely parts, beaded with blood."""
    rng = np.random.default_rng(seed)
    pts = spine(rng, 170, 0.02)
    c = Canvas()
    if stage == 0:
        c.paint(poly_mask(lens(pts, 12, 0.5, seed + 1, 0.2), 5), INFLAME, 0.3, height=0.1)
        gap = poly_mask(lens(pts, 3.2, 0.8, seed + 2, 0.15), 0.4)
        c.paint(gap, mix(BLOOD, DEEP, blur(gap, 1)), 1.0, height=-0.6, wet=1.0)
        beads = np.zeros((N, N), np.float32)
        for i in range(3):
            x, y, _ = pts[18 + i * 25]
            beads = np.maximum(beads, ellipse_mask(x + rng.random() * 4, y + 3, 2.2, 2.6))
        x, y, _ = pts[len(pts) // 2 + 6]
        beads = np.maximum(beads, line_mask([(x, y + 2), (x + 0.6, y + 9)], 3.2, 0.3))
        beads = np.maximum(beads, ellipse_mask(x + 0.8, y + 12, 5.0, 6.0))  # the one bead that hangs
        c.paint(blur(beads, 0.4), BLOOD, 1.0, height=0.6, wet=1.0)
        c.paint(ellipse_mask(x - 0.8, y + 10, 1.4, 1.8, 0.5), SHEEN, 0.5)
        pen_edge(c, gap, seed + 3, 0.8, 0.6)
    elif stage == 1:
        c.paint(line_mask([(x, y) for x, y, _ in pts[4:-4]], 2.0, 0.5), (112, 46, 34), 0.85, height=0.3, wet=0.1)  # a thin scab
    else:
        c.paint(line_mask([(x, y) for x, y, _ in pts[4:-4]], 1.2, 0.5), SCAR, 0.4, height=0.15)
    return c


def slit(seed, stage, length=92, width=15, spear=False, c=None, at=(0.0, 0.0)):
    """A blade's stab: an almond slit with one sharp end and one squared end (single edge); a spear leaves a wider
    diamond ringed by a scraped collar. Bruised round the edge; it wells blood."""
    c = c or Canvas()
    ox, oy = at
    k = (1.0, 0.55, 0.0)[stage]

    def outline(f):
        pts = []
        steps = 40
        for i in range(steps + 1):
            t = i / steps
            x = (t - 0.5) * length * (0.8 + 0.2 * f)
            if spear:
                w = width * k * f * (1 - abs(2 * t - 1)) ** 0.9 * 1.3 + 0.1
            else:
                w = width * k * f * (math.sin(math.pi * (0.22 + 0.78 * t)) ** 0.7)  # square-ish at the left (the spine of the blade)
            pts.append((x, -w))
        back = [(x, -y) for x, y in pts[::-1]]
        return [(x + ox, y + oy) for x, y in pts + back]

    if k > 0:
        c.paint(ellipse_mask(ox, oy + 2, length * 0.62, width * 3.2, 10), PLUM_EDGE, 0.35 * k + 0.1, height=0.3)
        c.paint(ellipse_mask(ox, oy + 2, length * 0.55, width * 2.6, 8), INFLAME, 0.3 * k)
        if spear:
            collar = poly_mask(outline(1.6), 1.5)
            c.paint(collar, mix(RAW, _lerp(RAW, BG, 0.3), noise(seed + 4, 4, 2)), 0.6, height=-0.1, wet=0.3)  # the abrasion collar
        layered_gape(c, outline, seed, 1.2, 1.0)
        c.paint(ellipse_mask(ox - length * 0.12, oy - width * 0.35 * k, length * 0.12, 1.3, 0.5), SHEEN, 0.6)
    if stage > 0:
        line = [(x, 0.0) for x in np.linspace(-length * 0.4, length * 0.4, 12)]
        col = GOLD if stage == 1 else SCAR
        c.paint(line_mask(line, 2.6 if stage == 1 else 1.6, 0.4), col, 0.95 if stage == 1 else 0.45, height=0.4)
        if stage == 1:
            for x in np.linspace(-length * 0.3, length * 0.3, 4):
                st = line_mask([(x - 3, -8), (x + 3, 8)], 3.0, 0.3)
                c.paint(st, GOLD, 1.0, height=0.8)
    return c


def split(seed, stage, c=None):
    """A blunt blow splits the skin: a ragged, star-shaped tear with bruised, scraped margins and strands of tissue
    bridging the gap (a blade never leaves those)."""
    rng = np.random.default_rng(seed)
    c = c or Canvas()
    k = (1.0, 0.55, 0.0)[stage]
    arms = []
    for i in range(4):
        a = i / 4 * math.tau + rng.random() * 0.8 + (0.0 if i % 2 == 0 else 0.3)
        ln = (52 if i % 2 == 0 else 26) + rng.random() * 16
        arms.append((a, ln))

    def outline(f):
        pts = []
        for j in range(120):
            th = j / 120 * math.tau
            r = 4 * f
            for a, ln in arms:
                d = abs(math.atan2(math.sin(th - a), math.cos(th - a)))
                r = max(r, ln * k * f * max(0, 1 - d / 0.32) ** 1.4)
            r *= 1 + 0.18 * math.sin(th * 13 + seed)
            pts.append((math.cos(th) * r, math.sin(th) * r * 0.75))
        return pts

    if k > 0:
        c.paint(ellipse_mask(0, 0, 78, 60, 14), PLUM, 0.5 * (0.6 + 0.5 * noise(seed + 1, 30)), height=0.4)
        margin = poly_mask(outline(1.5), 3)
        c.paint(margin, mix(RAW, _lerp(RAW, BG, 0.4), noise(seed + 2, 3, 2)), 0.55, height=0.2, wet=0.3)  # abraded edge
        layered_gape(c, lambda f: outline(f * 0.9), seed, 0.9, 0.9)
        bridges = np.zeros((N, N), np.float32)
        for i in range(5):
            a = rng.random() * math.tau
            x0, y0 = math.cos(a) * 8, math.sin(a) * 6
            bridges = np.maximum(bridges, line_mask([(x0 - math.sin(a) * 7, y0 + math.cos(a) * 6), (x0 + math.sin(a) * 7, y0 - math.cos(a) * 6)], 1.6, 0.3))
        c.paint(bridges, DERMIS, 0.9 * k, height=0.6, wet=0.4)
    if stage == 1:
        c.paint(ellipse_mask(0, 0, 60, 46, 12), YELLOWED, 0.3)
        for a, ln in arms:
            c.paint(line_mask([(0, 0), (math.cos(a) * ln * 0.8, math.sin(a) * ln * 0.6)], 2.6, 0.4), GOLD, 1.0, height=0.6)
    if stage == 2:
        for a, ln in arms:
            c.paint(line_mask([(0, 0), (math.cos(a) * ln * 0.8, math.sin(a) * ln * 0.6)], 1.6, 0.5), SCAR, 0.45, height=0.2)
    return c


def contusion_field(seed, sx, sy, lobes=4):
    """An irregular bruise field 0..1 (never a disc): several lobes of different sizes, broken by noise."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    x = (xx / K - CELL / 2) / sx
    y = (yy / K - CELL / 2) / sy
    field = np.zeros((N, N), np.float32)
    for i in range(lobes):
        a = i / lobes * math.tau + rng.random() * 1.4
        d = 0.0 if i == 0 else 0.2 + rng.random() * 0.35
        rad = 0.6 if i == 0 else 0.25 + rng.random() * 0.3
        field = np.maximum(field, 1 - np.sqrt((x - math.cos(a) * d) ** 2 + (y - math.sin(a) * d) ** 2) / rad)
    field = np.clip(field * 1.1 + (noise(seed + 1, 60, 3) - 0.5) * 0.6 + (noise(seed + 2, 18, 2) - 0.5) * 0.3, 0, 1)
    return field * np.clip((1.05 - np.sqrt(x * x + y * y)) * 4, 0, 1)


def paint_bruise_field(c, field, seed, stage, strength=0.72, swell=0.3):
    if stage == 0:
        outer, mid, core = PLUM_EDGE, PLUM, _lerp((46, 32, 66), FOG, 0.2)
    elif stage == 1:
        outer, mid, core = YELLOWED, (110, 92, 86), (86, 62, 92)
        strength *= 0.72
    else:
        outer, mid, core = (176, 160, 92), (164, 150, 90), (150, 132, 96)
        strength *= 0.42
    depth = np.clip(field * 1.6 - 0.4 + (noise(seed + 3, 16, 2) - 0.5) * 0.3, 0, 1)
    colour = np.where(depth[..., None] < 0.5, mix(outer, mid, depth * 2), mix(mid, core, depth * 2 - 1))
    shape = np.clip(field * 2.2, 0, 1) ** 1.2
    c.paint(blur(shape, 2), colour, strength, height=swell * blur(shape, 6) * (1.0 if stage == 0 else 0.4))


def rib_bruise(seed, stage, heavy=False):
    """Blunt force over the ribs bruises in bands that follow the ribs; broken ribs add a sunken step and swelling."""
    c = Canvas()
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    x = (xx / K - CELL / 2)
    y = (yy / K - CELL / 2)
    bands = np.zeros((N, N), np.float32)
    for i in range(4 if heavy else 3):
        wob = (noise(seed + 10 + i, 50, 2) - 0.5) * 10
        yc = -45 + i * 30 + 0.0016 * x * x + x * 0.12 + wob  # ribs curve down towards the front
        width = (8 + 4 * rng.random()) * (0.6 + 0.8 * noise(seed + 20 + i, 40, 2))
        bands = np.maximum(bands, np.clip(1 - np.abs(y - yc) / width, 0, 1) ** 0.7)
    region = contusion_field(seed, 110, 85, 4)
    bands = blur(bands, 4) * (0.55 + 0.6 * noise(seed + 30, 24, 3))  # blood pools between ribs unevenly
    field = np.clip(bands * region * 1.1 + region * 0.45, 0, 1)
    paint_bruise_field(c, field, seed, stage, 0.8 if heavy else 0.65, 0.25)
    if heavy and stage == 0:
        d = x - 10 - y * 0.25  # across the break: d < 0 the upper rib, d > 0 the part that has sunk
        inside = np.clip(region * 2, 0, 1)
        shadow = np.clip(d / 8, 0, 1) * np.clip(1 - d / 44, 0, 1) ** 1.3 * inside  # shadow under the upper edge, fading out
        lip = np.clip(1 + d / 16, 0, 1) * np.clip(1 - d / 4, 0, 1) * inside  # a soft lit lip on the upper rib
        c.paint(blur(shadow, 6), _lerp(PLUM, BG, 0.35), 0.4, height=-0.9 * blur(np.clip(d / 14, 0, 1) * inside, 6))
        c.paint(blur(lip, 6), _lerp(PLUM_EDGE, INK_T, 0.35), 0.22, height=0.3 * blur(lip, 6))
    return c


def goose_egg(seed, stage):
    """A blow to the head raises a hard dome of swelling with a scraped crown."""
    c = Canvas()
    field = contusion_field(seed, 70, 60, 3)
    paint_bruise_field(c, field, seed, stage, 0.6, 0.0)
    dome = ellipse_mask(0, 0, 52, 44, 14)
    c.paint(dome, _lerp(INFLAME, PLUM, 0.3), 0.22 if stage == 0 else 0.1, height=1.0 * dome * (1.0 if stage == 0 else 0.45 if stage == 1 else 0.1))
    if stage == 0:
        scrape = ellipse_mask(-4, -6, 18, 12, 3) * np.clip((noise(seed + 4, 3, 2) - 0.35) * 3, 0, 1)
        c.paint(scrape, RAW, 0.75, height=0.8, wet=0.6)
    return c


def flank(seed, stage):
    """A deep blow to the side or hip: a wide, long, mottled bruise."""
    c = Canvas()
    paint_bruise_field(c, contusion_field(seed, 118, 70, 5), seed, stage, 0.78, 0.25)
    return c


def skull_dent(c, seed, deep=1.0):
    """The bone gives: a shallow bowl with a dark ring on the far (lower right) side and a lit lip on the near side."""
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    x = (xx / K - CELL / 2)
    y = (yy / K - CELL / 2)
    r = np.sqrt((x / 50) ** 2 + (y / 42) ** 2)
    bowl = np.clip(1 - r, 0, 1) ** 0.8
    rim = np.clip(1 - np.abs(r - 1) / 0.22, 0, 1)
    far = np.clip((x + y) / 60, 0, 1)
    near = np.clip(-(x + y) / 60, 0, 1)
    c.paint(blur(rim, 3), INFLAME, 0.22, height=0.45 * blur(rim, 3) * deep)
    c.paint(blur(bowl * (0.3 + 1.2 * far), 4), _lerp(PLUM, BG, 0.5), 0.6 * deep, height=-1.4 * blur(bowl, 4) * deep)
    c.paint(blur(rim * far, 3), _lerp(PLUM, BG, 0.6), 0.5 * deep)  # the dark ring on the far side
    c.paint(blur(rim * near, 2.5), _lerp(INFLAME, INK_T, 0.5), 0.4 * deep)  # the lit near lip


def depressed(seed, stage, cause="cut"):
    """A broken skull, by what broke it: a blade splits the scalp across the sunken bone; a point leaves its almond
    puncture in a shaded dent; a blunt blow leaves a ragged star split sitting in a visible bowl."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    paint_bruise_field(c, contusion_field(seed, 90, 80, 4), seed, stage, 0.6, 0.0)
    if cause == "pierce":
        if stage == 0:
            skull_dent(c, seed, 0.8)
        return slit(seed, stage, 70, 13, c=c)
    if cause == "blunt":
        if stage == 0:
            skull_dent(c, seed, 1.2)
        return split(seed, stage, c=c)
    if stage == 0:
        ring = ellipse_mask(0, 0, 58, 50, 8) - ellipse_mask(0, 0, 36, 30, 8)
        bowl = ellipse_mask(0, 0, 38, 32, 6)
        c.paint(np.clip(ring, 0, 1), INFLAME, 0.25, height=0.6 * np.clip(ring, 0, 1))
        c.paint(bowl, _lerp(PLUM, BG, 0.35), 0.35, height=-0.9 * bowl)
        pts = spine(rng, 96, 0.08)
        layered_gape(c, lambda f: lens(pts, 9 * f, 0.7, seed + 6, 0.3), seed, 0.2, 1.2)
    else:
        pts = spine(rng, 96, 0.08)
        stitched_seam(c, pts, 1.0, seed, stage == 2)
    return c


def swollen_eye(seed, stage):
    """A broken eye socket: the lids swell shut into a tight, shiny plum cushion, a cut at the brow."""
    c = Canvas()
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    x = (xx / K - CELL / 2)
    y = (yy / K - CELL / 2)
    r = np.sqrt((x / 62) ** 2 + ((y - 6) / 46) ** 2)
    pillow = np.clip((1 - r) * 3, 0, 1) * (0.8 + 0.4 * noise(seed, 30, 2))
    strength = (0.85, 0.55, 0.28)[stage]
    col = (PLUM, (104, 86, 90), (164, 150, 90))[stage]
    c.paint(blur(pillow, 3), mix(_lerp(col, PLUM_EDGE, 0.6), col, np.clip(pillow, 0, 1)), strength, height=(1.0, 0.5, 0.1)[stage] * blur(pillow, 6))
    if stage < 2:
        shut = line_mask([(-30, 8), (-10, 12), (10, 12), (30, 7)], 2.2 if stage == 0 else 1.6, 0.5)
        c.paint(shut, _lerp(BG, PLUM, 0.3), 0.85, height=-0.6)  # the eye pressed shut
        c.shade(blur(np.clip(ellipse_mask(-12, -6, 24, 9, 3), 0, 1), 2), INK_T, 0.18 if stage == 0 else 0.08)  # tight, shiny skin
    if stage == 0:
        pts = spine(np.random.default_rng(seed + 9), 40, 0.05)
        moved = [(px_ + 4, py + -40, t) for px_, py, t in pts]
        layered_gape(c, lambda f: lens(moved, 5 * f, 0.7, seed + 7, 0.25), seed, 0.3, 0.8)
    return c


def closed_fracture(seed, stage=0):
    """A broken limb under the skin, bent: the limb (along x) kinks at the break. An angled ridge, lit on one side and
    creased dark on the other, swelling that bulges well past the outline, pale skin tented at the apex."""
    c = Canvas()
    paint_bruise_field(c, contusion_field(seed, 120, 62, 4), seed, 0, 0.6, 0.0)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    x = (xx / K - CELL / 2)
    y = (yy / K - CELL / 2)
    swelling = np.clip(1 - np.sqrt((x / 104) ** 2 + (y / 52) ** 2), 0, 1) ** 0.7
    d = x - 6 + y * 0.55  # across the kink line, angled to the limb
    bend = np.tanh(d / 14)  # the far part of the limb sits at another angle: one side rises, the other drops
    c.paint(blur(swelling, 6), INFLAME, 0.22, height=2.2 * swelling + 1.2 * bend * swelling)
    inside = np.clip(swelling * 2, 0, 1)
    lit = np.clip(1 + d / 22, 0, 1) * np.clip(1 - d / 3, 0, 1) * inside  # the near slope of the ridge catches light
    crease = np.clip(d / 4, 0, 1) * np.clip(1 - d / 30, 0, 1) * inside   # the far side folds into shadow
    c.paint(blur(crease, 5), _lerp(PLUM, BG, 0.45), 0.55, height=-0.5 * blur(crease, 5))
    c.paint(blur(lit, 5), _lerp(INFLAME, INK_T, 0.55), 0.35, height=0.4 * blur(lit, 5))
    apex = np.clip(1 - np.sqrt(((x - 2) / 16) ** 2 + ((y + 6) / 10) ** 2), 0, 1)
    c.shade(blur(apex, 2), INK_T, 0.38)  # skin stretched pale over the bone end
    c.paint(apex, _lerp(INFLAME, INK_T, 0.3), 0.15, height=0.7 * apex)
    return c


def bone_shard(c, seed, pts_shift=(0.0, 0.0), scale=1.0):
    ox, oy = pts_shift
    shard = poly_mask([(ox + px * scale, oy + py * scale) for px, py in [(-30, -2), (-8, -9), (14, -6), (22, -14), (26, -4), (18, 3), (-6, 6), (-30, 4)]], 0.5)
    c.paint(shard, mix(BONE, _lerp(BONE, FOG, 0.4), noise(seed + 4, 6, 2)), 1.0, height=1.0, wet=0.5)
    c.paint(ellipse_mask(ox - 28 * scale, oy + 1, 4 * scale, 5 * scale, 1), _lerp(BLOOD, BG, 0.3), 0.9, height=0.4, wet=1.0)  # marrow
    c.paint(shard * np.clip((noise(seed + 5, 10, 2) - 0.45) * 3, 0, 1), BLOOD, 0.55, wet=0.9)  # bloodied
    bevel(c, shard, 1.2, 0.3, 0.4)
    pen_edge(c, shard, seed + 6, 0.9, 0.7)


def open_fracture_stab(seed, stage=0):
    """A point drove in and the bone broke: the spear's diamond wound, and beside it the bone end breaking through
    its own small rent."""
    c = Canvas()
    c.paint(blur(contusion_field(seed, 100, 60, 3), 2), PLUM, 0.35)
    slit(seed, 0, 70, 14, spear=True, c=c, at=(-34, 4))
    rng = np.random.default_rng(seed + 1)
    pts = [(x + 38, y * 0.6 - 4, t) for x, y, t in spine(rng, 64, 0.03)]
    c.paint(poly_mask(lens(pts, 20, 0.5, seed + 2, 0.3), 8), INFLAME, 0.4, height=0.3)
    layered_gape(c, lambda f: lens(pts, 10 * f, 0.6, seed + 3, 0.3), seed, 0.2, 1.0)
    bone_shard(c, seed, (40, -4), 0.75)
    return c


def open_fracture(seed, stage=0):
    """A limb broken by a blade or point: the bone end has come through the wound."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    pts = spine(rng, 120, 0.03)
    c.paint(poly_mask(lens(pts, 40, 0.5, seed + 2, 0.3), 10), INFLAME, 0.45, height=0.3)
    c.paint(blur(contusion_field(seed, 100, 55, 3), 2), PLUM, 0.35)
    layered_gape(c, lambda f: lens(pts, 18 * f, 0.6, seed + 3, 0.3), seed, 0.2, 1.4)
    bone_shard(c, seed)
    spatter(c, rng, 9, 6, 18, 44, 1.5)
    return c


ANAT = {
    # name: (function, variants, stages, args per variant)
    "Nick": (nick, 1, 3), "Lac": (laceration, 2, 3), "Slit": (slit, 2, 3), "Split": (split, 1, 3),
    "Ribs": (rib_bruise, 2, 3), "Egg": (goose_egg, 1, 3), "Flank": (flank, 1, 3), "Skull": (depressed, 3, 3),
    "Swollen": (swollen_eye, 1, 3), "Closed": (closed_fracture, 1, 1), "Open": (open_fracture, 2, 1),
}


def anat_canvas(kind, v, seed, stage):
    fn = ANAT[kind][0]
    if kind == "Lac":
        return laceration(seed, stage, 180, 17, 1.0) if v == 1 else laceration(seed, stage, 120, 13, 1.8)  # 2 = scalp: shorter, bleeds hard
    if kind == "Slit":
        return slit(seed, stage) if v == 1 else slit(seed, stage, 104, 17, spear=True)
    if kind == "Ribs":
        return rib_bruise(seed, stage, heavy=(v == 2))
    if kind == "Skull":
        return depressed(seed, stage, ("cut", "pierce", "blunt")[v - 1])  # 1 blade, 2 point, 3 blunt
    if kind == "Open":
        return open_fracture(seed, stage) if v == 1 else open_fracture_stab(seed, stage)  # 1 blade, 2 point
    return fn(seed, stage)



# ---------------------------------------------------------------- armour damage (v5): what the blow did to what was worn
# Light greys, tinted in game with the piece's colour (plate, mail, leather) or the garment's (cloth), exactly as Tear,
# Rent and Dent are. The blood that shows the wearer is hurt is never tinted: it is a separate drawing (Seep, Soak)
# laid on top, so a breach reads as "hurt" on any colour of armour.
DARK_GAP = (18, 14, 13)   # the dark inside a breach (the padding and the wound in shadow)
HI = (255, 255, 255)      # tinted to the piece colour, lightened: bright torn edge
MID = (170, 170, 170)


def scrape(seed, stage=0):
    """A blade glanced off plate: a bundle of bright scratches through the finish, a little burr, no breach."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    m = np.zeros((N, N), np.float32)
    for i in range(9):
        y0 = (rng.random() - 0.5) * 22
        x0 = -90 + rng.random() * 30
        ln = 90 + rng.random() * 80
        pts = [(x0 + ln * j / 6, y0 - 0.16 * ln * j / 6 + (rng.random() - 0.5) * 1.5) for j in range(7)]
        m = np.maximum(m, line_mask(pts, 0.7 + rng.random() * 1.4, 0.3) * (0.5 + 0.5 * rng.random()) * np.clip((noise(seed + i, 10, 2) - 0.25) * 3, 0, 1))
    c.paint(blur(m, 2), (40, 40, 40), 0.25)
    c.paint(m, HI, 0.95, height=-0.3)
    bevel(c, m, 0.8, 0.0, 0.5, sunk=True)
    return c


def metal_petal(c, base, tip_dir, ln, wid, lit_side, flat=False):
    """One tongue of torn metal: a tapered petal from the breach edge, curled so its top edge catches light and its
    underside falls into shadow. tip_dir is a unit (x, y); lit_side = +1 lights the edge on the upper side."""
    bx, by = base
    dx, dy = tip_dir
    px, py = -dy, dx
    k = 0.55 if flat else 1.0
    # a broad tongue with a blunt, torn tip (never a tooth)
    pts = [(bx + px * wid, by + py * wid), (bx + dx * ln * 0.6 + px * wid * 0.85, by + dy * ln * 0.6 + py * wid * 0.85),
           (bx + dx * ln + px * wid * 0.35, by + dy * ln + py * wid * 0.35), (bx + dx * ln * 0.9 - px * wid * 0.2, by + dy * ln * 0.9 - py * wid * 0.2),
           (bx + dx * ln * 0.55 - px * wid * 0.75, by + dy * ln * 0.55 - py * wid * 0.75), (bx - px * wid, by - py * wid)]
    m = poly_mask(pts, 0.5)
    c.paint(m, MID, 0.95, height=0.8 * k)
    top = np.clip(m - shift(m, -px * 2.2 * lit_side, -py * 2.2 * lit_side), 0, 1)
    under = np.clip(m - shift(m, px * 2.6 * lit_side, py * 2.6 * lit_side), 0, 1)
    c.paint(top, HI, 0.95)  # the curled edge catching the light
    c.paint(blur(under, 1.0), (26, 24, 24), 0.75)  # the underside in shadow
    c.paint(blur(shift(m, 2.5, 3.5), 2.5) * (1 - m), (20, 18, 18), 0.45 * k, height=-0.2)  # its shadow on the plate
    return m


def rent_wide(seed, stage=0):
    """Plate cut open: a long dark breach whose edges have torn into curled tongues of metal of uneven size, bent out,
    lit on top and dark beneath; the padding shows dark inside."""
    rng = np.random.default_rng(seed)
    pts = spine(rng, 200, 0.06)
    c = Canvas()
    c.paint(blur(poly_mask(lens(pts, 26, 0.6, seed + 3, 0.15), 4), 3), (30, 26, 26), 0.4)  # soot and shadow round it
    gap = poly_mask(lens(pts, 13, 0.6, seed + 1, 0.12), 0.5)
    c.paint(gap, mix(_lerp(DARK_GAP, FOG, 0.15), DARK_GAP, blur(gap, 3)), 1.0, height=-1.0 * blur(gap, 2))
    for side in (-1, 1):
        t = 0.12 + rng.random() * 0.06
        while t < 0.9:
            x, y, _ = pts[int(t * (len(pts) - 1))]
            half = 13 * math.sin(math.pi * t) ** 0.6 * (0.6 + 0.4 * math.sin(math.pi * t))
            long_ = rng.random() < 0.3
            ln = (14 + rng.random() * 8) if long_ else (5 + rng.random() * 6)
            ang = math.radians(side * 90 + (rng.random() - 0.5) * 50)
            metal_petal(c, (x, y + side * half * 0.85), (math.cos(ang) * 0.25 * -side + math.sin(ang) * 0, side * 1.0), ln, 6 + rng.random() * 5,
                        1 if side < 0 else -1, flat=rng.random() < 0.25)
            t += 0.1 + rng.random() * 0.1
    pen_edge(c, gap, seed + 6, 1.0, 0.6)
    return c


def petals(c, seed, r_hole, n_pet, cx=0.0, cy=0.0):
    """Metal punched inward round a hole: 4-6 petals of different lengths bent into it (one folded flatter than the
    rest), a raised burr ring round the outside."""
    rng = np.random.default_rng(seed)
    ring = np.clip(ellipse_mask(cx, cy, r_hole * 2.2, r_hole * 2.2, 3) - ellipse_mask(cx, cy, r_hole * 1.3, r_hole * 1.3, 3), 0, 1)
    c.paint(blur(ring, 2), MID, 0.45, height=0.5 * ring)
    c.shade(blur(ring * np.clip(1 - shift(ring, 3, 3), 0, 1), 1.5), INK_T, 0.3)
    hole = ellipse_mask(cx, cy, r_hole, r_hole * 0.9, 1.0) * np.clip(0.75 + noise(seed + 7, 4, 2) * 0.5, 0, 1)
    c.paint(np.clip(hole * 1.4, 0, 1), DARK_GAP, 1.0, height=-1.0)
    n = max(4, min(6, n_pet))
    flat_one = int(rng.integers(0, n))
    a0 = rng.random() * math.tau
    for i in range(n):
        a = a0 + i / n * math.tau + (rng.random() - 0.5) * 0.5
        ln = r_hole * (0.5 + rng.random() * 0.8)
        bx, by = cx + math.cos(a) * r_hole * 1.25, cy + math.sin(a) * r_hole * 1.2
        lit = 1 if math.sin(a) < 0 else -1
        metal_petal(c, (bx, by), (-math.cos(a), -math.sin(a)), ln, r_hole * (0.28 + rng.random() * 0.15), lit, flat=(i == flat_one))
    return hole


def pock(seed, stage=0):
    """A point that did not get through plate: a small dimple with a scratch where it skidded."""
    c = Canvas()
    d = ellipse_mask(0, 0, 20, 17, 5)
    c.paint(d, MID, 0.4, height=-0.8 * d)
    c.paint(blur(np.clip(d - shift(d, 3, 3), 0, 1), 1.5), (24, 22, 22), 0.7)
    c.paint(blur(np.clip(d - shift(d, -3, -3), 0, 1), 1.2), HI, 0.8)
    sk = line_mask([(10, -3), (40, -10), (62, -13)], 1.4, 0.4)
    c.paint(sk, HI, 0.85, height=-0.2)
    return c


def punct(seed, stage=0):
    """A point driven through plate: a ragged hole with its metal bent in as petals (v2 a spear: wider, more petals)."""
    big = (seed - 13) // 7919 == 2
    c = Canvas()
    petals(c, seed, 22 if big else 13, 7 if big else 5)
    return c


def dent_crack(seed, stage=0):
    """Plate struck hard enough to split: a deep bowl, the steel cracked across it, the crack gaping dark."""
    rng = np.random.default_rng(seed)
    c = dent(seed)
    bowl = ellipse_mask(0, 0, 54, 42, 6)
    c.paint(bowl, (60, 60, 60), 0.25, height=-0.6 * bowl)
    pts = spine(rng, 120, 0.1)
    gap = poly_mask(lens(pts, 4.5, 0.6, seed + 3, 0.5), 0.4)
    branch = line_mask([(10, 0), (24, 16), (30, 30)], 2.0, 0.3)
    lips = np.clip(poly_mask(lens(pts, 7.5, 0.6, seed + 3, 0.4), 0.5) - gap, 0, 1)
    c.paint(lips, HI, 0.8, height=0.4)
    c.paint(np.maximum(gap, branch), DARK_GAP, 1.0, height=-1.0)
    return c


def ring_field(cx, cy, pitch=14.0):
    """Mail drawn as rings on a staggered grid (only used inside the breach's border, the piece's own mail shows outside)."""
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    x = xx / K - CELL / 2 - cx
    y = yy / K - CELL / 2 - cy
    row = np.floor(y / (pitch * 0.8))
    xs = x + (row % 2) * pitch / 2
    gx = (xs / pitch - np.round(xs / pitch)) * pitch
    gy = (y / (pitch * 0.8) - np.round(y / (pitch * 0.8))) * pitch * 0.8
    r = np.sqrt(gx * gx + (gy * 1.15) ** 2)
    return np.clip(1 - np.abs(r - pitch * 0.36) / 1.8, 0, 1)


def links(seed, stage=0):
    """Mail cut (v1) or burst by a point (v2): rings snapped open round a gap, a few hanging loose, padding dark behind."""
    rng = np.random.default_rng(seed)
    hole_kind = (seed - 13) // 7919 == 2
    c = Canvas()
    if hole_kind:
        gap = ellipse_mask(0, 0, 18, 16, 1.5) * np.clip(0.7 + noise(seed + 1, 6, 2), 0, 1)
        border = np.clip(ellipse_mask(0, 0, 32, 28, 2) - gap, 0, 1)
    else:
        pts = spine(rng, 190, 0.05)
        gap = poly_mask(lens(pts, 13, 0.6, seed + 1, 0.45), 1.0)
        border = np.clip(poly_mask(lens(pts, 26, 0.6, seed + 2, 0.4), 2) - gap, 0, 1)
    rings = ring_field(0, 0)
    broken = rings * border * np.clip((noise(seed + 3, 4, 2) - 0.25) * 3, 0, 1)
    c.paint(gap, DARK_GAP, 1.0, height=-1.0)
    c.paint(broken, mix(MID, HI, noise(seed + 4, 3, 2)), 0.95, height=0.5)
    bevel(c, broken, 0.6, 0.0, 0.4)
    loose = np.zeros((N, N), np.float32)
    for i in range(6):  # snapped rings hanging into the gap
        a = rng.random() * math.tau
        x0, y0 = math.cos(a) * 30 * (0.4 if hole_kind else 1.8), math.sin(a) * 6 * (2 if hole_kind else 1)
        r_ = 5.0
        arc = [(x0 + math.cos(t) * r_, y0 + 6 + math.sin(t) * r_ * 1.2) for t in np.linspace(0.6, 5.6, 9)]
        loose = np.maximum(loose, line_mask(arc, 2.2, 0.2))
    c.paint(loose, HI, 0.9, height=0.6)
    return c


def hide_cut(seed, stage=0):
    """Leather cuts clean: a smooth curved slit gaping slightly, the pale cut edge of the hide a thin line on each lip.
    v2 (wide): the lips curl back and the layers of the hide show (grain face, pale core, dark flesh side)."""
    rng = np.random.default_rng(seed)
    wide = (seed - 13) // 7919 == 2
    pts = spine(rng, 190, 0.07)
    c = Canvas()
    w = 9 if wide else 5
    gap = poly_mask(lens(pts, w, 0.75, seed + 2, 0.02), 0.5)
    edge = np.clip(poly_mask(lens(pts, w + 2.2, 0.75, seed + 2, 0.02), 0.5) - gap, 0, 1)
    c.paint(blur(poly_mask(lens(pts, w + 8, 0.7, seed + 1, 0.02), 3), 3), (40, 36, 34), 0.3)
    if wide:
        curl = np.clip(poly_mask(lens(pts, w + 9, 0.7, seed + 3, 0.04), 0.6) - poly_mask(lens(pts, w + 2.2, 0.75, seed + 2, 0.02), 0.5), 0, 1)
        c.paint(curl, MID, 0.9, height=0.7)  # the lip rolled back: the hide's face
        bevel(c, curl, 1.2, 0.25, 0.5)
        inner = np.clip(poly_mask(lens(pts, w + 4.5, 0.75, seed + 2, 0.02), 0.5) - poly_mask(lens(pts, w + 2.2, 0.75, seed + 2, 0.02), 0.5), 0, 1)
        c.paint(inner, (120, 104, 92), 0.9, height=0.4)  # the dark flesh side
    c.paint(edge, (232, 220, 200), 0.9, height=0.3)  # the pale cut edge
    c.paint(gap, mix(_lerp(DARK_GAP, FOG, 0.2), DARK_GAP, blur(gap, 2)), 1.0, height=-1.0 * blur(gap, 1.5))
    return c


def hide_hole(seed, stage=0):
    """A point through leather: a ragged hole with a pale torn ring, a short split running along the grain, the hide
    pushed in round it."""
    c = Canvas()
    ring = ellipse_mask(0, 0, 40, 34, 8)
    c.paint(ring, (60, 60, 60), 0.3, height=-0.5 * ring)
    split_ = line_mask([(14, -2), (30, -5), (44, -6)], 3.2, 0.5)
    hole = ellipse_mask(0, 0, 18, 15, 1.0) * np.clip(0.7 + noise(seed, 5, 2) * 0.6, 0, 1)
    torn = np.clip(ellipse_mask(0, 0, 24, 21, 1.5) * np.clip(0.6 + noise(seed + 1, 4, 2) * 0.7, 0, 1) - hole, 0, 1)
    c.paint(torn, (232, 220, 200), 0.85, height=0.3)
    c.paint(np.maximum(np.clip(hole * 1.3, 0, 1), split_), DARK_GAP, 1.0, height=-1.0)
    c.paint(np.clip(line_mask([(14, -5), (44, -9)], 1.4, 0.4) - split_, 0, 1), (232, 220, 200), 0.6)
    return c


def scuff(seed, stage=0):
    """A blunt blow on leather or cloth that held: one directional patch, lighter and rougher (the nap raised), short
    strokes along the blow, a soft edge."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    patch = ellipse_mask(0, 0, 62, 26, 14) * np.clip(0.75 + noise(seed + 1, 30, 2) * 0.5, 0, 1)
    strokes = np.zeros((N, N), np.float32)
    for _ in range(36):
        x0, y0 = (rng.random() - 0.5) * 100, (rng.random() - 0.5) * 34
        ln = 6 + rng.random() * 14
        strokes = np.maximum(strokes, line_mask([(x0, y0), (x0 + ln, y0 - ln * 0.18)], 0.9 + rng.random(), 0.4) * (0.4 + 0.6 * rng.random()))
    strokes *= np.clip(patch * 1.5, 0, 1)
    c.paint(blur(patch, 3), (236, 230, 220), 0.3, height=0.15 * blur(patch, 3))
    c.paint(strokes, (240, 236, 228), 0.55, height=0.2)
    return c


def crush(seed, stage=0):
    """A heavy blunt blow on leather: a darker compressed patch with 2-3 crease lines across it, no speckle."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    patch = ellipse_mask(0, 0, 54, 32, 12)
    c.paint(patch, (60, 54, 50), 0.45, height=-0.6 * patch)
    for k in range(2 + int(rng.random() * 2)):
        y0 = -14 + k * 13 + (rng.random() - 0.5) * 4
        pts = [(-40 + 80 * u, y0 + 6 * math.sin(u * 3 + k) - 4 * u) for u in np.linspace(0, 1, 9)]
        cr = line_mask(pts, 1.8, 0.4) * np.clip(patch * 1.6, 0, 1)
        c.paint(cr, (26, 22, 20), 0.7, height=-0.4)
        c.paint(shift(cr, -1.0, -1.2) * (1 - cr), (240, 236, 228), 0.35)
    return c


def tear_hole(seed, stage=0):
    """A point through cloth: a small ragged hole, threads pulled in round it."""
    rng = np.random.default_rng(seed)
    c = Canvas()
    hole = ellipse_mask(0, 0, 9, 11, 1) * np.clip(0.6 + noise(seed, 4, 2), 0, 1)
    th = np.zeros((N, N), np.float32)
    for i in range(10):
        a = i / 10 * math.tau + rng.random() * 0.4
        th = np.maximum(th, line_mask([(math.cos(a) * 16, math.sin(a) * 18), (math.cos(a) * 6, math.sin(a) * 7)], 1.0, 0.2))
    c.paint(ellipse_mask(0, 0, 22, 24, 6), (60, 50, 46), 0.3)
    c.paint(hole, DARK_GAP, 1.0, height=-0.8)
    c.paint(th, HI, 0.9, height=0.3)
    return c


def seep(seed, stage=0):
    """The wearer's blood, never tinted: welling out of a breach and running down the armour. v1 follows a long cut
    (laid over Rent / Links / Hide), v2 wells from a hole (over Punct / Links2 / HideHole / TearHole)."""
    rng = np.random.default_rng(seed)
    hole = (seed - 13) // 7919 == 2
    c = Canvas()
    if hole:
        well = np.clip(ellipse_mask(0, 7, 10, 5, 1.2) - ellipse_mask(0, 3, 9, 5, 1.2), 0, 1)  # wells over the lower lip only
        c.paint(well, mix(CLOT, BLOOD, noise(seed + 4, 5, 2)), 0.95, height=0.4, wet=1.0)
        c.paint(ellipse_mask(-3, 7.5, 3, 1, 0.4), SHEEN, 0.7)
        lip = [(-6 + 12 * t, 8, t) for t in np.linspace(0, 1, 40)]
    else:
        lip = [(x, y + 6, t) for x, y, t in spine(rng, 190, 0.05)]
        # in the dark of the breach only a sliver of wet wine shows, low on the lower lip, with a glint: red never fills it
        sliver = line_mask([(x, y - 2.5) for x, y, t in lip[30:70]], 2.4, 0.6) * np.clip(0.3 + noise(seed + 3, 8, 2), 0, 1)
        c.paint(sliver, mix(CLOT, BLOOD, noise(seed + 4, 5, 2)), 0.9, height=0.2, wet=1.0)
        c.paint(line_mask([(x - 1, y - 3.5) for x, y, t in lip[44:56]], 0.9, 0.3), SHEEN, 0.7)
    drips(c, rng, lip, 2 if hole else 3, 70 if hole else 60, 0.15, 5.2)  # bold enough to read at fighting distance
    return c


def soak(seed, stage=0):
    """Blood soaked into cloth or padding round a wound: an irregular wet stain, darkest at its heart, wicked out
    along the weave (v2 larger)."""
    big = (seed - 13) // 7919 == 2
    c = Canvas()
    f = contusion_field(seed, 100 if big else 64, 84 if big else 54, 5)
    weave = 0.75 + 0.25 * np.clip(noise(seed + 2, 2.5, 1), 0, 1)
    stain = np.clip(f * 2.2 - 0.25, 0, 1) * weave
    c.paint(blur(stain, 1.2), mix(_lerp(BLOOD, (120, 60, 56), 0.3), CLOT, np.clip(f * 1.6 - 0.3, 0, 1)), 0.85, wet=0.6 * stain)
    c.paint(blur(np.clip(stain - shift(stain, 0, 1.5), 0, 1), 0.6), CLOT, 0.35)  # the tide line where it dried at the edge
    return c


ARMOUR = {
    # tinted with the piece / garment colour in game
    "Scrape": (scrape, 1), "RentWide": (rent_wide, 1), "Pock": (pock, 1), "Punct": (punct, 2), "DentCrack": (dent_crack, 1),
    "Links": (links, 2), "Hide": (hide_cut, 2), "HideHole": (hide_hole, 1), "Scuff": (scuff, 1), "Crush": (crush, 1), "TearHole": (tear_hole, 1),
    # never tinted: the blood that shows the wearer is hurt
    "Seep": (seep, 2), "Soak": (soak, 2),
}

KINDS = {
    "Slash": (slash, 3, 3), "Stab": (stab, 2, 3), "Bruise": (bruise, 3, 3), "Crack": (crack, 2, 3),
    "BlackEye": (blackeye, 2, 3), "Graze": (graze, 2, 3), "Tear": (tear, 2, 1), "Rent": (rent, 2, 1), "Dent": (dent, 1, 1),
    "Drip": (drip, 3, 1),
}
METAL = {"Rent", "Dent", "Scrape", "RentWide", "Pock", "Punct", "DentCrack", "Links"}  # worn plate: smoother than skin where it is not cut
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
    for kind, (fn, variants, stages) in ANAT.items():
        if only and kind != only:
            continue
        for v in range(1, variants + 1):
            seed = v * 6007 + 29 + len(kind) * 101
            for s in range(stages):
                c = anat_canvas(kind, v, seed, s)
                name = kind + str(v) + ("_" + STAGES[s] if stages > 1 else "")
                c.image().save(os.path.join(out, name + ".png"))
                normal, rough = c.maps()
                normal.save(os.path.join(out, name + "_n.png"))
                rough.save(os.path.join(out, name + "_r.png"))
                count += 1
    for kind, (fn, variants) in ARMOUR.items():
        if only and kind != only:
            continue
        for v in range(1, variants + 1):
            seed = v * 7919 + 13
            c = fn(seed)
            name = kind + str(v)
            c.image().save(os.path.join(out, name + ".png"))
            normal, rough = c.maps(dry=0.4 if kind in METAL else 0.72, glossy=0.04 if kind == "Seep" else 0.12)  # wet blood glints at night
            normal.save(os.path.join(out, name + "_n.png"))
            rough.save(os.path.join(out, name + "_r.png"))
            count += 1
    print(count, "drawings (colour, normal, roughness) ->", out)


if __name__ == "__main__":
    main()
