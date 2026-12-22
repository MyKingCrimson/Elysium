"""The tailor's kit: fabrics, patterns, pieces and emblems that a drawn outfit is put together from.
Dependencies: underarmour_kit (relief and light), paint_underarmour (Design, the parts every sheet shares), numpy.
Public API: Outfit(spec) -> a Design; spec keys are listed at Outfit. Pieces are written as "name:arg:arg" (see TORSO, SLEEVE, LEG)."""
import numpy as np

from paint_underarmour import ARM_B, ARM_F, ARM_IN, ARM_OUT, ANKLE, BACK, CUFF, FRONT, KNEE, LEFT, Design, rings, tubes
from underarmour_kit import rgb, smooth

TAU = 2 * np.pi


def tone(colour, k):
    """The same dye, lighter (k > 1) or darker."""
    c = np.clip(rgb(colour) * k, 0, 1)
    return "#%02x%02x%02x" % tuple(int(v * 255) for v in c)


def solid(sd):
    return smooth(0.35, -0.35, sd)


# ================================================================ fabrics: relief all over a piece
def quilt(c, pitch=15, deep=1.9, tall=1.25):
    a, b = (c.X + c.Y / tall) / pitch, (c.X - c.Y / tall) / pitch
    da, db = (np.abs((k + 0.5) % 1 - 0.5) * pitch * 0.7 for k in (a, b))
    d = np.minimum(da, db)
    c.H += deep * np.sqrt(np.clip(d / (pitch * 0.35), 0, 1))
    c.C *= (1 - 0.30 * np.exp(-(d / 0.7) ** 2))[..., None]
    c.H += 0.18 * np.sin((c.X + c.Y) * TAU / 4.2) * np.exp(-(d / 1.8) ** 2)


def knit(c, w=4.0, h=3.4):
    x, y = c.X / w, c.Y / h
    s = np.abs(x % 1 - 0.5) * 2
    v = (y + s * 0.9) % 1
    c.H += 0.85 * np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1)) * (1 - 0.7 * smooth(0.75, 1.0, s)) - 0.4 * smooth(0.12, 0.0, s)
    c.C *= (1 - 0.16 * smooth(0.25, 0.0, v) - 0.10 * smooth(0.12, 0.0, s))[..., None]


def ribbed(c, pitch=5.4, deep=0.9):
    c.H += deep * np.abs(np.sin(c.X * np.pi / pitch)) ** 0.8


def twill(c, pitch=2.6):
    c.H += 0.22 * np.sin((c.X + c.Y) * TAU / pitch)


def scales(c, where=1.0, w=11.0, h=8.0, deep=1.5, gloss=0.25):
    row = np.floor(c.Y / h)
    x = (c.X / w + 0.5 * (row % 2)) % 1 - 0.5
    y = (c.Y / h) % 1
    foot = 1 - 0.75 * np.sqrt(np.clip(1 - (2 * x) ** 2, 0, 1))
    top = np.where(y > foot * 0.95, y - foot * 0.95, y + 1 - foot * 0.95)
    c.H += where * deep * np.clip(1.15 - top, 0, 1) ** 0.5 * 0.9
    c.C *= (1 - where * (0.34 * np.exp(-(top / 0.10) ** 2)) + where * 0.10 * (top < 0.4))[..., None]
    c.G = c.G * (1 - where) + where * gloss


def fluff(c, amount=0.9):
    c.H += amount * 0.55 * c.noise(4.5, 6) + amount * 0.45 * c.noise(2.0, 4.5)
    c.C *= (1 + 0.10 * c.noise(5, 7))[..., None]


FABRICS = {
    "linen": lambda c: c.grain(1.0, 0.07, 0.045), "wool": lambda c: c.grain(1.5, 0.15, 0.07), "canvas": lambda c: (c.grain(1.2, 0.13, 0.06), twill(c, 3.2)),
    "leather": lambda c: c.grain(0.9, 0.12, 0.08), "hide": lambda c: c.grain(2.3, 0.30, 0.10), "silk": lambda c: (c.grain(0.8, 0.03, 0.02), c.G.__iadd__(0.30)),
    "velvet": lambda c: (c.grain(0.8, 0.05, 0.08), c.G.__iadd__(0.12)), "rolls": lambda c: (c.grain(), tubes(c, 0, c.w, 10.67, 2.2)), "fine rolls": lambda c: (c.grain(0.9, 0.06), tubes(c, 0, c.w, 6.4, 1.5)),
    "quilt": lambda c: (c.grain(), quilt(c)), "small quilt": lambda c: (c.grain(), quilt(c, 10.67, 1.4)), "knit": lambda c: (c.grain(0.8, 0.05), knit(c)), "cable": lambda c: (c.grain(0.8, 0.05), knit(c, 3.6, 3.0), cables(c)),
    "patched": lambda c: (c.grain(1.3, 0.13, 0.06), c.C.__imul__((1 + 0.10 * c.noise(40, 30))[..., None])),
    "ribbed": lambda c: (c.grain(), ribbed(c)), "twill": lambda c: (c.grain(0.9, 0.05), twill(c)), "scale": lambda c: (c.grain(0.8, 0.04), scales(c)), "fleece": fluff, "mail": lambda c: rings(c, np.ones(c.H.shape)),
}


def cables(c, pitch=32):
    x = (c.X + pitch / 2) % pitch - pitch / 2
    for sign in (-1, 1):
        d = x - sign * 3.0 * np.sin(c.Y * TAU / 15)
        c.H += 1.5 * np.exp(-(d / 2.4) ** 2) * (1 + 0.5 * sign * np.cos(c.Y * TAU / 15))
    c.C *= (1 - 0.22 * np.exp(-((np.abs(x) - 7.5) / 1.1) ** 2))[..., None]


# ================================================================ patterns: dye all over a piece
def woven(c, mask, colour, amount=0.85):
    """Dye that lies in the weave: a little uneven, never flat print."""
    c.dye(np.clip(mask, 0, 1) * amount * np.clip(0.92 + 0.10 * c.noise(3), 0, 1), colour)


def _line(t, half, soft=0.35):
    return smooth(half + soft, half - soft, np.abs(t))


def stripes(c, colour, pitch=10, width=4, way="v"):
    k = {"v": c.X, "h": c.Y, "d": c.X * 0.7 + c.Y * 0.7}[way]
    n = c.w / max(1, round(c.w / float(pitch))) if way == "v" else float(pitch)
    woven(c, _line((k + n / 2) % n - n / 2, float(width) / 2), colour)


def check(c, colour, pitch=14, amount=0.45):
    n = c.w / max(2, 2 * round(c.w / float(pitch) / 2))
    a, b = (_line((k % (n * 1)) - n / 2, n / 4) for k in (c.X, c.Y))
    woven(c, (a + b) / 2, colour, float(amount) * 2)


def plaid(c, one, two, pitch=32):
    n = c.w / max(1, round(c.w / float(pitch)))
    for k in (c.X, c.Y):
        t = k % n - n / 2
        woven(c, _line(t, n * 0.16), one, 0.50)
        woven(c, _line(np.abs(t) - n * 0.24, 0.7), two, 0.65)


def diamonds(c, colour, pitch=21.33, size=0.30):
    n = c.w / max(1, round(c.w / float(pitch)))
    row = np.floor(c.Y / n * 1.0)
    d = np.abs((c.X / n + 0.5 * (row % 2)) % 1 - 0.5) + np.abs((c.Y / n) % 1 - 0.5)
    woven(c, _line((d - float(size)) * n, 0.9) + smooth(0.10, 0.05, d), colour)


def dots(c, colour, pitch=12.8, size=1.7):
    n = c.w / max(1, round(c.w / float(pitch)))
    row = np.floor(c.Y / n)
    r = np.hypot((c.X / n + 0.5 * (row % 2)) % 1 - 0.5, (c.Y / n) % 1 - 0.5) * n
    woven(c, smooth(float(size) + 0.4, float(size) - 0.4, r), colour)


def sprigs(c, leaf, bloom, pitch=25.6):
    n = c.w / max(1, round(c.w / float(pitch)))
    row = np.floor(c.Y / n)
    x, y = ((c.X / n + 0.5 * (row % 2)) % 1 - 0.5) * n, ((c.Y / n) % 1 - 0.5) * n
    x = np.where(row % 3 == 1, -x, x)
    for s in (-1, 1):
        k, q = x * 0.8 + s * y * 0.6, -s * x * 0.6 + y * 0.8
        woven(c, smooth(0.35, -0.35, np.hypot((k - 0.5) / 0.55, q - s * 2.6) * 0.8 - 1.9), leaf)
    woven(c, _line(x + 0.15 * y, 0.45) * (np.abs(y - 1.5) < 4.5), leaf)
    woven(c, smooth(2.5, 1.9, np.hypot(x, y + 4.2)), bloom)


def stars(c, colour, count=26):
    for _ in range(int(count)):
        x, y, r = c.rng.uniform(0, c.w), c.rng.uniform(4, c.h - 4), c.rng.uniform(1.0, 2.8)
        d = np.abs(c.dx(x)) ** 0.6 + np.abs(c.Y - y) ** 0.6 - r ** 0.6 * 1.15
        woven(c, smooth(0.25, -0.2, d), colour, 0.95)


def waves(c, colour, pitch=11):
    n = float(pitch)
    m = c.w / round(c.w / 21.33)
    woven(c, _line((c.Y + 2.6 * np.sin(c.X * TAU / m)) % n - n / 2, 0.9), colour)


def herring(c, colour, pitch=10.67):
    n = float(pitch)
    s = np.where(np.floor(c.X / n) % 2 == 0, 1, -1)
    woven(c, _line((c.Y + s * (c.X % n)) % 4.4 - 2.2, 0.8), colour, 0.55)


def ombre(c, colour, y0=50, y1=125):
    c.dye(smooth(float(y0), float(y1), c.Y + 4 * c.noise(18)) * 0.9, colour)


def flames(c, colour, second, y=128):
    t = c.X / 21.33
    for k, (col, high) in enumerate(((colour, 40), (second, 24))):
        edge = float(y) - high * (0.45 + 0.55 * np.abs(np.sin((t + 0.23 * k) * np.pi)) ** 0.7 * (0.72 + 0.28 * np.sin(t * 2.3 + k)))
        c.dye(smooth(1.2, -1.2, edge - c.Y) * 0.9, col)


def sewn_flames(c, one, two, y=128, high=30):
    """A row of flames worked in thread: a couched outline, a smaller flame inside, and a running line under them."""
    y, high = float(y), float(high)
    n = max(2, round(c.w / 25.6))
    shape = ((-0.10, 0.0), (-0.46, 0.12), (-0.60, 0.32), (-0.56, 0.58), (-0.36, 0.40), (-0.22, 0.62), (-0.18, 0.80), (0.04, 1.0), (0.02, 0.78), (0.18, 0.56), (0.30, 0.38), (0.44, 0.50), (0.50, 0.70), (0.60, 0.40), (0.46, 0.14), (0.10, 0.0))
    heart = ((0, 0.0), (-0.34, 0.2), (-0.30, 0.5), (-0.06, 0.66), (0.04, 1.0), (0.16, 0.62), (0.34, 0.36), (0.22, 0.08), (0, 0.0))
    for k in range(n):
        x, h = c.w * (k + 0.5) / n, high * (1.0 if k % 2 else 0.76)
        c.cord([(x + 19 * a, y - 3 - h * b) for a, b in shape], 0.95, one, 1.9)
        c.cord([(x + 11 * a, y - 5 - h * 0.46 * b) for a, b in heart], 0.75, two, 1.9)
    c.cord([(0, y - 1), (c.w - 0.1, y - 1)], 0.8, one, 1.9)


def tide(c, colour, y=40, rows=3):
    """Long waves sewn round the cloth, each line thinner than the one below it, with a curl on every crest."""
    y, rows = float(y), int(rows)
    n = round(c.w / 42.67)
    m = c.w / n
    for r in range(rows):
        base, thick = y - 8.5 * r, 1.25 - 0.28 * r
        pts = [(x, base - 4.2 * np.cos((x / m - 0.06 * r) * TAU)) for x in np.arange(0, c.w + 1, 3.0)]
        c.cord(pts, thick, colour, 2.4)
        if r == 0:
            for k in range(n):
                x = (k + 0.5) * m
                c.cord([(x + 6 * np.sin(q) * (1 - q / 9), base + 8 - 3.6 * (1 - np.cos(q) * (1 - q / 9))) for q in np.arange(0, 5.6, 0.5)], 0.8, colour, 2.4)


def dust(c, colour, amount=0.5, y0=20, y1=110):
    """Flour, stone or coal rubbed into the cloth: broad soft patches, thickest in the middle."""
    y0, y1 = float(y0), float(y1)
    k = np.exp(-((c.Y - (y0 + y1) / 2) / (0.55 * (y1 - y0))) ** 4)
    c.dye(smooth(-0.3, 1.5, c.noise(16) + 0.45 * c.noise(4)) * k * float(amount), colour)


def curls(c, colour, spots):
    """Single curls of smoke: a soft line that rises, bends and rolls in on itself, fading at its foot."""
    for x, y, r, s in spots:
        pts = [(x - s * 0.9 * r + s * 5 * np.sin(k * 0.8), y + r * 3.4 - k * r * 0.42) for k in range(9)]
        pts += [(x - s * r * (1 - q / 8.5) * np.cos(q), y - r * (1 - q / 8.5) * np.sin(q)) for q in np.arange(0, 6.2, 0.45)]
        d = c.path(pts)[0]
        fade = smooth(y + r * 3.4, y + r, c.Y)
        c.dye(np.exp(-(d / 3.6) ** 2) * 0.42 * fade, colour)
        c.dye(np.exp(-(d / 1.3) ** 2) * 0.55 * fade, colour)


def mend(c, lines, colour):
    """Old tears drawn shut: a thin seam with small slanted stitches over it."""
    for pts in lines:
        c.groove(c.path(pts)[0], 0.8, 0.8)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(1, int(np.hypot(x1 - x0, y1 - y0) / 4.6))
            a = np.arctan2(y1 - y0, x1 - x0) + np.pi / 2 + 0.35
            for k in range(n):
                x, y = x0 + (x1 - x0) * (k + 0.5) / n, y0 + (y1 - y0) * (k + 0.5) / n
                c.cord([(x - 2.4 * np.cos(a), y - 2.4 * np.sin(a)), (x + 2.4 * np.cos(a), y + 2.4 * np.sin(a))], 0.6, colour, 0)


def bark(c, colour):
    t = c.X + 5 * c.noise(7, 34)
    line = np.abs((t % 7.1) - 3.5)
    woven(c, smooth(1.1, 0.2, line) * smooth(-0.6, 0.5, c.noise(5, 22)), colour, 0.8)
    c.H -= 0.6 * smooth(1.2, 0.2, line)


def diamonds_full(c, one, two, pitch=32):
    """Harlequin lozenges in three dyes."""
    n = c.w / max(2, 2 * round(c.w / float(pitch) / 2))
    a, b = np.floor(c.X / n + c.Y / (n * 1.6)), np.floor(c.X / n - c.Y / (n * 1.6))
    woven(c, (a + b) % 2 == 0, one, 0.95)
    woven(c, ((a + b) % 2 == 1) & (a % 2 == 0), two, 0.95)
    da, db = (np.abs((k + 0.5) % 1 - 0.5) * n * 0.8 for k in (c.X / n + c.Y / (n * 1.6), c.X / n - c.Y / (n * 1.6)))
    c.H -= 0.6 * np.exp(-(np.minimum(da, db) / 0.7) ** 2)


PATTERNS = dict(bark=bark, diamonds_full=diamonds_full, stripes=stripes, check=check, plaid=plaid, diamonds=diamonds, dots=dots, sprigs=sprigs, stars=stars, waves=waves, herring=herring, ombre=ombre, flames=flames)


# ================================================================ emblems: signed distance of a small mark, r = half its height
def _arc(r, a0, a1, n=14, cx=0.0, cy=0.0):
    return [(cx + r * np.sin(np.radians(a)), cy - r * np.cos(np.radians(a))) for a in np.linspace(a0, a1, n)]


def strokes(*lines):
    return lambda c, x, y, r: np.min([c.path([(x + a * r, y + b * r) for a, b in pts])[0] - w * r for w, pts in lines], axis=0)


def _sun(c, x, y, r):
    a, d = np.arctan2(c.dx(x), c.Y - y), np.hypot(c.dx(x), c.Y - y)
    ray = np.abs((a / TAU * 12 + 0.5) % 1 - 0.5) * 2
    return np.minimum(d - 0.42 * r, np.maximum(ray * d * 0.26 - (r - d) * 0.24, 0.55 * r - d))


def _moon(c, x, y, r):
    return np.maximum(c.disc(x, y, r), -c.disc(x + 0.42 * r, y - 0.16 * r, 0.80 * r))


def _drop(c, x, y, r):
    return np.minimum(c.disc(x, y + 0.35 * r, 0.55 * r), c.poly([(x - 0.46 * r, y + 0.12 * r), (x, y - r), (x + 0.46 * r, y + 0.12 * r)]))


def _gear(c, x, y, r):
    a, d = np.arctan2(c.dx(x), c.Y - y), np.hypot(c.dx(x), c.Y - y)
    rim = 0.76 * r + 0.20 * r * smooth(-0.25, 0.25, np.sin(a * 8))
    return np.maximum(d - rim, 0.34 * r - d)


def _fish(c, x, y, r):
    return np.minimum(c.disc(x - 0.2 * r, y, 0.75 * r, 0.42 * r), c.poly([(x + 0.35 * r, y), (x + r, y - 0.45 * r), (x + r, y + 0.45 * r)]))


def _leaf(c, x, y, r):
    k, q = c.dx(x) / 0.55, c.Y - y
    return np.maximum((np.hypot(np.abs(k) + 0.62 * r, q) - 1.18 * r) * 0.6, 0.05 * r - np.abs(c.dx(x)))


def _anvil(c, x, y, r):
    return np.minimum(c.poly([(x - r, y - 0.55 * r), (x + 0.8 * r, y - 0.55 * r), (x + 0.75 * r, y - 0.1 * r), (x + 0.2 * r, y), (x + 0.2 * r, y + 0.3 * r), (x + 0.6 * r, y + 0.65 * r), (x - 0.6 * r, y + 0.65 * r), (x - 0.2 * r, y + 0.3 * r), (x - 0.2 * r, y), (x - 0.5 * r, y - 0.1 * r)]), 99)


def _hammer(c, x, y, r):
    return np.minimum(c.box(x - 0.62 * r, y - r, x + 0.62 * r, y - 0.38 * r, 0.1 * r), c.box(x - 0.13 * r, y - 0.5 * r, x + 0.13 * r, y + r, 0.05 * r))


def _wheat(c, x, y, r):
    d = c.path([(x, y + r), (x, y - 0.8 * r)])[0] - 0.06 * r
    for k in range(4):
        for s in (-1, 1):
            cx, cy = x + s * 0.24 * r, y - 0.7 * r + 0.36 * r * k
            u, v = c.dx(cx) * 0.75 + s * (c.Y - cy) * 0.66, -s * c.dx(cx) * 0.66 + (c.Y - cy) * 0.75
            d = np.minimum(d, (np.hypot(u / 0.11, v / 0.24) / r - 1) * 0.11 * r)
    return d


def _tree(c, x, y, r):
    d = np.minimum(c.disc(x, y - 0.35 * r, 0.62 * r, 0.55 * r), c.disc(x, y - 0.55 * r, 0.42 * r))
    return np.minimum(d, c.poly([(x - 0.12 * r, y), (x + 0.12 * r, y), (x + 0.2 * r, y + r), (x - 0.2 * r, y + r)]))


def _eye(c, x, y, r):
    lid = (np.hypot(c.dx(x), np.abs(c.Y - y) + 0.75 * r) - 1.25 * r)
    return np.minimum(np.abs(lid) - 0.08 * r, c.disc(x, y, 0.30 * r))


def _flame(c, x, y, r):
    outer = c.poly([(x - 0.55 * r, y + 0.35 * r), (x - 0.42 * r, y - 0.25 * r), (x - 0.18 * r, y + 0.0 * r), (x + 0.05 * r, y - r), (x + 0.35 * r, y - 0.2 * r), (x + 0.55 * r, y + 0.3 * r), (x + 0.3 * r, y + 0.85 * r), (x - 0.3 * r, y + 0.85 * r)])
    return np.maximum(outer, -(c.disc(x + 0.02 * r, y + 0.48 * r, 0.20 * r, 0.32 * r)))


def _star(points):
    def draw(c, x, y, r):
        ring = [(x + (r if k % 2 == 0 else 0.40 * r) * np.sin(np.pi * k / points), y - (r if k % 2 == 0 else 0.40 * r) * np.cos(np.pi * k / points)) for k in range(points * 2)]
        return c.poly(ring)
    return draw


def _spider(c, x, y, r):
    d = np.minimum(c.disc(x, y + 0.2 * r, 0.30 * r, 0.42 * r), c.disc(x, y - 0.35 * r, 0.2 * r))
    for s in (-1, 1):
        for k, (h, f) in enumerate(((-0.7, -1.0), (-0.25, -0.35), (0.25, 0.45), (0.6, 1.0))):
            d = np.minimum(d, c.path([(x, y - 0.1 * r), (x + s * 0.55 * r, y + h * r), (x + s * 0.95 * r, y + f * r)])[0] - 0.055 * r)
    return d


EMBLEMS = {
    "sun": _sun, "moon": _moon, "drop": _drop, "gear": _gear, "fish": _fish, "leaf": _leaf, "anvil": _anvil, "hammer": _hammer, "wheat": _wheat, "tree": _tree, "eye": _eye, "flame": _flame, "star": _star(8), "star4": _star(4), "star5": _star(5), "spider": _spider,
    "ring": lambda c, x, y, r: np.abs(c.disc(x, y, 0.85 * r)) - 0.10 * r,
    "road": lambda c, x, y, r: np.minimum(np.abs(c.disc(x, y, 0.62 * r)) - 0.09 * r, c.path([(x, y - r), (x, y + r)])[0] - 0.08 * r),
    "diamond": lambda c, x, y, r: np.minimum(np.abs(c.poly([(x, y - r), (x + 0.8 * r, y), (x, y + r), (x - 0.8 * r, y)])) - 0.08 * r, c.poly([(x, y - 0.4 * r), (x + 0.32 * r, y), (x, y + 0.4 * r), (x - 0.32 * r, y)])),
    "anchor": strokes((0.10, [(0, -0.6), (0, 0.9)]), (0.09, [(-0.45, -0.3), (0.45, -0.3)]), (0.10, [(-0.75, 0.3), (-0.5, 0.75), (0, 0.92), (0.5, 0.75), (0.75, 0.3)]), (0.08, _arc(0.2, 0, 360, 12, 0, -0.8))),
    "wave": strokes((0.10, [(-1, 0.3), (-0.6, -0.25), (-0.15, -0.35), (0.1, 0.0), (-0.1, 0.15)]), (0.10, [(-0.2, 0.45), (0.3, 0.3), (0.55, -0.25), (0.95, -0.3), (1.05, 0.0)])),
    "bolt": lambda c, x, y, r: c.poly([(x + 0.2 * r, y - r), (x - 0.5 * r, y + 0.15 * r), (x - 0.05 * r, y + 0.1 * r), (x - 0.25 * r, y + r), (x + 0.5 * r, y - 0.2 * r), (x + 0.05 * r, y - 0.12 * r)]),
    "cup": lambda c, x, y, r: np.minimum(np.minimum(np.maximum(c.disc(x, y - 0.75 * r, 0.7 * r, 0.95 * r), y - 0.75 * r - c.Y), c.box(x - 0.09 * r, y, x + 0.09 * r, y + 0.8 * r, 0.02)), c.box(x - 0.45 * r, y + 0.75 * r, x + 0.45 * r, y + 0.95 * r, 0.05)),
    "book": lambda c, x, y, r: np.maximum(np.minimum(c.poly([(x, y - 0.4 * r), (x - r, y - 0.65 * r), (x - r, y + 0.45 * r), (x, y + 0.7 * r)]), c.poly([(x, y - 0.4 * r), (x + r, y - 0.65 * r), (x + r, y + 0.45 * r), (x, y + 0.7 * r)])), 0.06 * r - np.abs(c.dx(x))),
    "scales": strokes((0.07, [(0, -0.9), (0, 0.9)]), (0.07, [(-0.85, -0.6), (0.85, -0.6)]), (0.06, [(-0.85, -0.6), (-1.1, 0.1), (-0.6, 0.1), (-0.85, -0.6)]), (0.06, [(0.85, -0.6), (1.1, 0.1), (0.6, 0.1), (0.85, -0.6)]), (0.09, [(-0.4, 0.9), (0.4, 0.9)])),
    "key": strokes((0.10, _arc(0.32, 0, 360, 14, 0, -0.62)), (0.09, [(0, -0.3), (0, 0.95)]), (0.09, [(0, 0.9), (0.38, 0.9)]), (0.09, [(0, 0.55), (0.3, 0.55)])),
    "crown": lambda c, x, y, r: c.poly([(x - 0.85 * r, y + 0.55 * r), (x - r, y - 0.5 * r), (x - 0.45 * r, y + 0.0 * r), (x, y - 0.8 * r), (x + 0.45 * r, y + 0.0 * r), (x + r, y - 0.5 * r), (x + 0.85 * r, y + 0.55 * r)]),
    "coin": lambda c, x, y, r: np.minimum(np.abs(c.disc(x, y, 0.9 * r)) - 0.10 * r, _star(4)(c, x, y, 0.55 * r)),
    "horseshoe": strokes((0.17, _arc(0.72, -150, 150, 18))),
    "spiral": strokes((0.09, [(0.1 * k / 3 * np.sin(k * 0.55), -0.1 * k / 3 * np.cos(k * 0.55)) for k in range(0, 31)])),
    "mountain": lambda c, x, y, r: np.minimum(c.poly([(x - r, y + 0.6 * r), (x - 0.3 * r, y - 0.6 * r), (x + 0.3 * r, y + 0.6 * r)]), c.poly([(x - 0.1 * r, y + 0.6 * r), (x + 0.42 * r, y - 0.2 * r), (x + r, y + 0.6 * r)])),
    "feather": strokes((0.05, [(-0.5, 0.95), (0.45, -0.9)]), (0.20, [(-0.12, 0.2), (0.33, -0.65)]), (0.12, [(-0.32, 0.55), (0.0, 0.0)])),
    "antlers": strokes((0.09, [(0, 0.8), (-0.25, 0.3), (-0.7, -0.1), (-0.75, -0.85)]), (0.09, [(0, 0.8), (0.25, 0.3), (0.7, -0.1), (0.75, -0.85)]), (0.07, [(-0.42, 0.12), (-0.3, -0.5)]), (0.07, [(0.42, 0.12), (0.3, -0.5)]), (0.07, [(-0.7, -0.1), (-1.05, -0.4)]), (0.07, [(0.7, -0.1), (1.05, -0.4)])),
    "paw": lambda c, x, y, r: np.min([c.disc(x, y + 0.35 * r, 0.48 * r, 0.40 * r)] + [c.disc(x + a * r, y + b * r, 0.19 * r, 0.25 * r) for a, b in ((-0.62, -0.1), (-0.24, -0.5), (0.24, -0.5), (0.62, -0.1))], axis=0),
    "claws": strokes(*[(0.09, [(k - 0.12, -0.9), (k + 0.1, 0.0), (k - 0.15, 0.9)]) for k in (-0.5, 0.0, 0.5)]),
    "cross": strokes((0.10, [(-0.8, -0.8), (0.8, 0.8)]), (0.10, [(0.8, -0.8), (-0.8, 0.8)])),
    "knot": strokes((0.10, _arc(0.5, 0, 360, 16, -0.36, 0)), (0.10, _arc(0.5, 0, 360, 16, 0.36, 0))),
    "comb": lambda c, x, y, r: np.min([np.abs(c.poly([(x + a * r + 0.42 * r * np.sin(np.radians(60 * k)), y + b * r - 0.42 * r * np.cos(np.radians(60 * k))) for k in range(6)])) - 0.07 * r for a, b in ((-0.4, -0.35), (0.4, -0.35), (0, 0.38))], axis=0),
    "note": lambda c, x, y, r: np.minimum(np.minimum(c.disc(x - 0.4 * r, y + 0.65 * r, 0.32 * r, 0.24 * r), c.disc(x + 0.55 * r, y + 0.45 * r, 0.32 * r, 0.24 * r)), strokes((0.08, [(-0.12, 0.65), (-0.12, -0.7), (0.83, -0.9), (0.83, 0.45)]), (0.14, [(-0.12, -0.65), (0.83, -0.85)]))(c, x, y, r)),
    "shears": strokes((0.09, [(-0.45, -0.95), (0.25, 0.45)]), (0.09, [(0.45, -0.95), (-0.25, 0.45)]), (0.08, _arc(0.24, 0, 360, 12, 0.36, 0.68)), (0.08, _arc(0.24, 0, 360, 12, -0.36, 0.68))),
    "loaf": lambda c, x, y, r: np.maximum(c.disc(x, y, 0.95 * r, 0.55 * r), -np.min([c.path([(x + (k - 0.15) * r, y - 0.28 * r), (x + (k + 0.15) * r, y + 0.1 * r)])[0] - 0.06 * r for k in (-0.45, 0, 0.45)], axis=0)),
    "quill": strokes((0.05, [(-0.6, 0.95), (0.55, -0.85)]), (0.17, [(0.0, 0.0), (0.45, -0.7)])),
    "bell": lambda c, x, y, r: np.minimum(c.poly([(x - 0.22 * r, y - 0.75 * r), (x + 0.22 * r, y - 0.75 * r), (x + 0.42 * r, y + 0.2 * r), (x + 0.75 * r, y + 0.55 * r), (x - 0.75 * r, y + 0.55 * r), (x - 0.42 * r, y + 0.2 * r)]), c.disc(x, y + 0.75 * r, 0.18 * r)),
    "grapes": lambda c, x, y, r: np.min([c.disc(x + a * r, y + b * r, 0.21 * r) for a, b in ((-0.45, -0.25), (0, -0.25), (0.45, -0.25), (-0.22, 0.13), (0.22, 0.13), (0, 0.5))] + [_leaf(c, x + 0.15 * r, y - 0.72 * r, 0.32 * r)], axis=0),
    "reader": lambda c, x, y, r: np.min([strokes((0.022, [(-0.95, -0.35), (-0.45, -0.6), (-0.05, -0.2), (0.35, 0.0), (0.45, 0.6), (0.95, 0.5), (0.85, -0.1), (0.35, 0.0)]))(c, x, y, r)] + [_star(4)(c, x + a * r, y + b * r, q * r) for a, b, q in
                                         ((-0.95, -0.35, 0.20), (-0.45, -0.6, 0.15), (-0.05, -0.2, 0.17), (0.35, 0.0, 0.26), (0.45, 0.6, 0.15), (0.95, 0.5, 0.20), (0.85, -0.1, 0.15))], axis=0),
    "hare": lambda c, x, y, r: np.min([c.disc(x + 0.1 * r, y + 0.35 * r, 0.62 * r, 0.42 * r), c.disc(x - 0.55 * r, y - 0.02 * r, 0.27 * r), c.disc(x + 0.72 * r, y + 0.25 * r, 0.15 * r), strokes((0.10, [(-0.5, -0.15), (-0.2, -0.9)]), (0.09, [(-0.6, -0.2), (-0.55, -0.95)]), (0.10, [(-0.4, 0.6), (-0.8, 0.85)]), (0.12, [(0.45, 0.6), (0.05, 0.88)]))(c, x, y, r)], axis=0),
    "wolf": lambda c, x, y, r: np.maximum(c.poly([(x + a * r, y + b * r) for a, b in ((0, 0.95), (-0.24, 0.55), (-0.5, 0.35), (-0.72, 0.42), (-0.80, 0.20), (-1.0, 0.16), (-0.78, -0.22), (-0.66, -0.92), (-0.34, -0.55), (0.34, -0.55), (0.66, -0.92), (0.78, -0.22), (1.0, 0.16), (0.80, 0.20), (0.72, 0.42), (0.5, 0.35), (0.24, 0.55))]),
                                          -np.minimum(c.poly([(x - 0.42 * r, y - 0.12 * r), (x - 0.12 * r, y + 0.10 * r), (x - 0.36 * r, y + 0.08 * r)]), c.poly([(x + 0.42 * r, y - 0.12 * r), (x + 0.12 * r, y + 0.10 * r), (x + 0.36 * r, y + 0.08 * r)]))),
    "hourglass": lambda c, x, y, r: np.min([np.maximum(np.abs(c.dx(x)) - 0.06 * r - 0.62 * np.abs(c.Y - y), np.abs(c.Y - y) - 0.8 * r), c.box(x - 0.68 * r, y - 0.98 * r, x + 0.68 * r, y - 0.78 * r, 0.05 * r), c.box(x - 0.68 * r, y + 0.78 * r, x + 0.68 * r, y + 0.98 * r, 0.05 * r)], axis=0),
    "shell": lambda c, x, y, r: np.maximum(np.maximum(c.disc(x, y + 0.25 * r, 1.0 * r, 1.1 * r), c.Y - y - 0.75 * r), -np.min([c.path([(x, y + 0.75 * r), (x + 1.1 * r * np.sin(q), y + 0.75 * r - 1.5 * r * np.cos(q))])[0] - 0.05 * r for q in (-0.75, -0.38, 0, 0.38, 0.75)], axis=0)),
    "wheel": strokes((0.10, _arc(0.88, 0, 360, 30)), (0.14, _arc(0.1, 0, 360, 8)), *[(0.055, [(0, 0), (0.85 * np.sin(q), 0.85 * np.cos(q))]) for q in np.arange(8) * np.pi / 4]),
    "wing": strokes(*[(0.09, [(-0.9 + 0.12 * k, -0.5 + 0.2 * k), (0.1, -0.45 + 0.25 * k), (0.95 - 0.28 * k, -0.7 + 0.42 * k)]) for k in range(4)]),
}


def emblem(c, name, x, y, r, colour, stitched=True):
    """A mark sewn on in raised thread."""
    sd = EMBLEMS[name](c, float(x), float(y), float(r))
    c.C *= (1 - 0.35 * np.exp(-(np.maximum(sd, 0) / 1.2) ** 2) * (sd > 0))[..., None]
    m = solid(sd)
    c.H += 1.0 * smooth(0.6, -0.9, sd)
    if stitched:
        c.H += 0.22 * m * np.sin((c.X + c.Y * 1.4) * TAU / 1.9)
    c.dye(m, colour, 0.15)


# ================================================================ torso pieces. o = the outfit; front, back = 64, 256
def around(c, y, dip=0.0):
    """Height of a line round the body that dips in the middle of front and back."""
    u = ((c.X - 64) / 128 + 0.5) % 1 - 0.5
    return y + dip * (1 - np.abs(2 * u) ** 1.6)


def trace(y, dip=0.0, w=384, step=6.0):
    return [(x, y + dip * (1 - abs(2 * (((x - 64) / 128 + 0.5) % 1 - 0.5)) ** 1.6)) for x in np.arange(0, w + 0.1, step)]


def t_yoke(c, o, colour=None, y=22, dip=7):
    y, dip = float(y), float(dip)
    c.patch(np.maximum(c.Y - around(c, y, dip), -9 - c.Y), colour or o.leather, 1.7, 2)
    c.stitch(trace(y - 2.6, dip), o.thread)


def t_buttons(c, o, n=5, colour=None, x=0, y0=22, y1=92):
    c.seam([(FRONT + float(x) + 6, 8), (FRONT + float(x) + 6, 128)], o.thread)
    for y in np.linspace(float(y0), float(y1), int(n)):
        c.button(FRONT + float(x), y, 2.3, colour or o.metal)


def t_double(c, o, n=4, colour=None, gap=13):
    c.groove(np.where(c.Y > 8, np.abs(c.dx(FRONT + float(gap) + 8)), 9), 0.9, 1.4)
    for s in (-1, 1):
        for y in np.linspace(26, 86, int(n)):
            c.button(FRONT + s * float(gap), y, 2.6, colour or o.metal)


def t_toggles(c, o, n=4, colour=None):
    c.groove(np.where(c.Y > 6, np.abs(c.dx(FRONT)), 9), 0.9, 1.6)
    for y in np.linspace(24, 86, int(n)):
        for s in (-1, 1):
            c.cord([(FRONT + s * 11, y - 1.5), (FRONT, y), (FRONT + s * 11, y + 1.5)], 0.7, o.thread, 0)
        c.patch(c.box(FRONT - 5, y - 1.8, FRONT + 5, y + 1.8, 1.7), colour or "#CBB68C", 1.8, 1.8, 0.2)


def t_laces(c, o, y0=10, y1=70, colour=None, gap=5, where=FRONT):
    y0, y1, gap, x = float(y0), float(y1), float(gap), float(where)
    c.patch(c.box(x - gap, y0 - 8, x + gap, y1, 1), tone(o.cloth, 0.55), 0.0, 1, print_=0.2)
    for s in (-1, 1):
        c.patch(c.box(x + s * (gap + 2.5) - 2.6, y0 - 8, x + s * (gap + 2.5) + 2.6, y1 + 2, 1), o.trim, 1.2, 1.6)
    ys = np.arange(y0, y1 - 5, 9.0)
    for y in ys:
        c.cord([(x - gap - 2.5, y), (x + gap + 2.5, y + 8)], 0.85, colour or o.thread, 0)
        c.cord([(x + gap + 2.5, y), (x - gap - 2.5, y + 8)], 0.85, colour or o.thread, 0)


def t_wrap(c, o, colour=None, foot=100):
    """One side laid over the other, a banded edge running from the shoulder to the hip."""
    foot = float(foot)
    x = lambda y, k=0: FRONT + 34 - 66 * np.clip(y / foot, 0, 1) + k
    over = np.maximum(np.maximum((c.dx(FRONT) + FRONT - x(c.Y)) * 0.83, -(c.dx(FRONT) + 64)), c.Y - 140)
    end = foot
    if o.hanging() is not None and o.waistline():                                  # over a skirt the lap ends under the belt
        over = np.maximum(over, c.Y - o.waistline())
        end = min(foot, o.waistline() - 2)
    own, inside = c.C.copy(), smooth(-0.6, -3.0, over)[..., None]
    c.patch(over, o.cloth, 1.2, 2.0, print_=1.0)
    c.C = c.C * (1 - inside) + own * inside                                        # the lap keeps the shirt's pattern and shading
    line = [(x(y), y) for y in np.linspace(-6, end, 12)]
    c.patch(c.path(line)[0] - 4.2, colour or o.trim, 1.5, 1.8)
    c.stitch([(a - 2.4, b) for a, b in line], o.thread)
    under = [(FRONT - 34, -6), (FRONT - 12, 22), (FRONT + 1, 33)]
    c.patch(np.maximum(c.path(under)[0] - 4.2, (c.dx(FRONT) + FRONT - x(c.Y)) * 0.83 + 4.5), colour or o.trim, 1.1, 1.8)


def panel(c, o, x, half, y0, y1, colour, border=None, thick=1.7):
    sd = c.box(x - half, y0, x + half, y1, 2)
    c.patch(sd, colour, thick, 2.2)
    if border:
        c.patch(np.abs(sd + 3.4) - 1.7, border, 1.0, 1.2)
    else:
        c.stitch([(x - half + 2.6, max(y0, -5) + 2.6), (x - half + 2.6, min(y1, 133) - 2.6), (x + half - 2.6, min(y1, 133) - 2.6), (x + half - 2.6, max(y0, -5) + 2.6)], o.thread)


def t_tabard(c, o, colour=None, half=30, border=None):
    for x in (FRONT, BACK):
        panel(c, o, x, float(half), -9, 140, colour or o.trim, border)


def t_apron(c, o, colour=None, half=33, y=24):
    """A bib apron: straps over the shoulders, tied behind."""
    colour, half, y = colour or o.leather, float(half), float(y)
    for s in (-1, 1):
        c.patch(c.path([(FRONT + s * (half - 5), y + 4), (FRONT + s * (half - 1), -9)])[0] - 3.4, colour, 1.5, 1.6)
        c.patch(np.maximum(c.path([(BACK + s * 34, -9), (BACK - s * 30, 96)])[0] - 3.4, -99), colour, 1.5, 1.6)
    sd = c.poly([(FRONT - half + 5, y), (FRONT + half - 5, y), (FRONT + half, 62), (FRONT + half + 14, 92), (FRONT + half + 14, 140), (FRONT - half - 14, 140), (FRONT - half - 14, 92), (FRONT - half, 62)])
    c.patch(sd, colour, 1.8, 2.4)
    c.stitch([(FRONT - half + 7.5, y + 2.6), (FRONT + half - 7.5, y + 2.6)], o.thread)
    c.patch(np.maximum(c.band(92, 98), 40 - np.abs(c.dx(FRONT))), colour, 1.4, 1.6)
    for s in (-1, 1):
        c.cord([(BACK, 95), (BACK + s * 9, 90), (BACK + s * 10, 98), (BACK, 95)], 1.4, colour, 0)


def t_bib(c, o, colour=None, y=34):
    """The top half of dungarees: bib, buttoned braces, crossed behind."""
    colour, y = colour or o.second, float(y)
    for s in (-1, 1):
        c.patch(c.path([(FRONT + s * 24, y + 6), (FRONT + s * 27, -9)])[0] - 4.2, colour, 1.6, 1.8)
        c.patch(np.maximum(c.path([(BACK + s * 27, -9), (BACK - s * 20, 88)])[0] - 4.2, c.Y - 92), colour, 1.6, 1.8)
    c.patch(np.minimum(c.box(FRONT - 32, y, FRONT + 32, 150, 3), np.maximum(around(c, 86, -8) - c.Y, -40)), colour, 1.9, 2.4)
    c.stitch([(FRONT - 29, y + 3), (FRONT + 29, y + 3)], o.thread)
    c.stitch(trace(89, -8), o.thread)
    c.patch(c.box(FRONT - 15, y + 13, FRONT + 15, y + 34, 3), colour, 1.3, 1.8)
    c.stitch([(FRONT - 12.5, y + 13), (FRONT - 12.5, y + 31.5), (FRONT + 12.5, y + 31.5), (FRONT + 12.5, y + 13)], o.thread)
    for s in (-1, 1):
        c.button(FRONT + s * 24, y + 5.5, 2.8, o.metal)


def t_braces(c, o, colour=None):
    for s in (-1, 1):
        c.patch(c.path([(FRONT + s * 25, 100), (FRONT + s * 27, -9)])[0] - 3.0, colour or o.leather, 1.4, 1.4)
        c.patch(c.path([(BACK + s * 27, -9), (BACK, 58), (BACK, 70)])[0] - 3.0, colour or o.leather, 1.4, 1.4)
        c.patch(c.path([(BACK, 62), (BACK + s * 18, 100)])[0] - 3.0, colour or o.leather, 1.4, 1.4)
        c.button(FRONT + s * 25, 92, 2.0, o.metal)


def t_vest(c, o, colour=None, gap=16, foot=108, edge=None, points=0):
    """An open sleeveless vest over the shirt."""
    colour, gap, foot = colour or o.leather, float(gap), float(foot)
    front = np.abs(c.dx(FRONT))
    sd = np.maximum(gap + 0.10 * (c.Y - 60) * (c.Y < 60) - front, c.Y - foot + float(points) * (1 - np.clip(np.abs(front - gap - 14) / 14, 0, 1)) * -1)
    c.patch(sd, colour, 1.9, 2.4)
    if edge:
        c.patch(np.abs(sd + 2.8) - 1.8, edge, 1.0, 1.2)
    else:
        for s in (-1, 1):
            c.stitch([(FRONT + s * (gap + 3), 60), (FRONT + s * (gap + 3), foot - 3)], o.thread)
    for s in (-1, 1):
        c.groove(np.where(c.Y < foot - 2, np.abs(c.dx(FRONT + s * 64)), 9), 0.8, 1.0)


def t_waistcoat(c, o, colour=None, n=4, vee=44, foot=112):
    """A buttoned waistcoat, cut in a V, two points at its foot."""
    colour, vee, foot = colour or o.leather, float(vee), float(foot)
    f = np.abs(c.dx(FRONT))
    sd = np.maximum((24 * np.clip(1 - c.Y / vee, 0, 1) - f) * (c.Y < vee) - 40 * (c.Y >= vee), c.Y - foot - 8 * np.clip(1 - np.abs(f - 13) / 13, 0, 1) * (f < 26))
    c.patch(sd, colour, 1.8, 2.2)
    c.groove(np.where((c.Y > vee) & (c.Y < foot), np.abs(c.dx(FRONT + 5)), 9), 0.8, 1.2)
    for y in np.linspace(vee + 6, foot - 8, int(n)):
        c.button(FRONT, y, 2.2, o.metal)
    for s in (-1, 1):
        c.patch(c.box(FRONT + s * 34 - 9, 84, FRONT + s * 34 + 9, 88, 1), tone(colour, 0.8), 1.0, 1.2)


def t_harness(c, o, colour=None):
    for x, y in ((FRONT, 52), (BACK, 48)):
        for s in (-1, 1):
            c.patch(c.path([(x + s * 40, -9), (x, y), (x - s * 46, 100)])[0] - 3.6, colour or o.leather, 1.7, 1.6)
        c.patch(np.abs(c.disc(x, y, 6.5)) - 1.8, o.metal, 1.8, 1.5, 0.6)


def t_strap(c, o, colour=None):
    c.patch(c.path([(FRONT + 40, -9), (FRONT - 44, 100)])[0] - 4.4, colour or o.leather, 1.8, 1.8)
    c.patch(c.path([(BACK - 40, -9), (BACK + 44, 100)])[0] - 4.4, colour or o.leather, 1.8, 1.8)
    c.patch(np.abs(c.box(FRONT - 7, 38, FRONT + 5, 51, 2)) - 1.4, o.metal, 1.6, 1.2, 0.6)


def t_sash(c, o, colour=None, y=94, wide=14, knot=1):
    y, wide = float(y), float(wide)
    c.patch(np.abs(c.Y - around(c, y, 2)) - wide / 2, colour or o.trim, 2.0, 3)
    for k in (-0.22, 0.2):
        c.groove(np.abs(c.Y - around(c, y + k * wide, 2) - 0.6 * c.noise(22)), 0.8, 0.9)
    if float(knot):
        x = FRONT + 22 * float(knot)
        c.patch(c.poly([(x - 4, y), (x + 6, y), (x + 9, y + 32), (x - 1, y + 34)]), colour or o.trim, 1.5, 2)
        c.patch(c.disc(x, y, 6, 7), colour or o.trim, 2.4, 4)


def t_belt(c, o, colour=None, y=98, wide=8, metal=None):
    y, wide = float(y), float(wide)
    c.patch(c.band(y - wide / 2, y + wide / 2), colour or o.leather, 1.9, 1.8)
    c.patch(np.abs(c.box(FRONT - 7, y - wide / 2 - 2, FRONT + 7, y + wide / 2 + 2, 2)) - 1.5, metal or o.metal, 1.6, 1.3, 0.65)
    c.patch(c.path([(FRONT - 7, y), (FRONT + 8, y)])[0] - 0.9, metal or o.metal, 1.0, 0.8, 0.6)


def t_rope(c, o, colour="#B79A66", y=98):
    y = float(y)
    c.cord(trace(y, 2.5), 2.3, colour, 5)
    for s in (0, 7):
        c.cord([(FRONT - 14 - s, y + 3), (FRONT - 16 - s * 1.4, y + 26 + s)], 1.9, colour, 4.5)


def t_corset(c, o, colour=None, y0=54, y1=106):
    """A stiff laced bodice round the waist."""
    colour, y0, y1 = colour or o.leather, float(y0), float(y1)
    u = np.abs(((c.X - 64) / 128 + 0.5) % 1 - 0.5) * 2
    sd = np.maximum(around(c, y0 + 9, -9) - c.Y, c.Y - around(c, y1 - 6, 8))
    c.patch(sd, colour, 2.0, 2.4)
    for k in (0.22, 0.45, 0.70):
        c.groove(np.where(sd < -2, np.abs(u - k) * 64, 9), 0.8, 1.1)
    t_laces(c, o, y0 + 10, y1 - 2, None, 3)


def t_shawl(c, o, colour=None, y=46, fringe=1):
    colour, y = colour or o.trim, float(y)
    edge = around(c, y * 0.62, y * 0.38)
    c.patch(c.Y - edge, colour, 2.1, 3)
    for k in (0.42, 0.72):
        c.groove(np.where(c.Y < edge - 2, np.abs(c.Y - edge * k - 1.2 * c.noise(24)), 9), 1.1, 1.0)
    if float(fringe):
        tip = c.Y - edge
        c.patch(np.maximum(np.abs(((c.X / 3.2) % 1) - 0.5) * 3.2 - 0.85, np.abs(tip - 4) - 4.5), tone(colour, 1.18), 1.0, 0.9)


def t_capelet(c, o, colour=None, y=34, style="scallop", edge=None):
    colour, y = colour or o.trim, float(y)
    t = (c.X / 25.6) % 1
    foot = y + {"scallop": 7 * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1)), "points": 11 * (1 - np.abs(2 * t - 1)), "plain": 0 * t, "torn": 6 * c.noise(7, 30)}[style]
    c.patch(c.Y - foot, colour, 2.0, 2.6)
    if edge:
        c.patch(np.abs(c.Y - foot + 3.2) - 1.5, edge, 0.9, 1.1)


def t_stole(c, o, colour=None, border=None, foot=118):
    for x in (FRONT, BACK):
        for s in (-1, 1):
            if x == FRONT:
                panel(c, o, x + s * 22, 8.5, -9, float(foot), colour or o.trim, border)
    c.patch(c.disc(BACK, 0, 32, 13), colour or o.trim, 1.6, 2)


def t_emblem(c, o, name, colour=None, where="f", y=50, r=17, x=0):
    if "f" in where:
        emblem(c, name, FRONT + float(x), y, r, colour or o.metal)
    if "b" in where:
        emblem(c, name, BACK + float(x), y, r, colour or o.metal)


def t_border(c, o, colour=None, y=112, wide=7, mark="zig", second=None):
    y, wide = float(y), float(wide)
    c.patch(c.band(y - wide / 2, y + wide / 2), colour or o.trim, 1.0, 1.5)
    trim_marks(c, y, wide, mark, second or o.thread)


def wedges(c, y, wide):
    """Rows of pressed wedges, like writing in clay: no real signs."""
    sd, r = 9.0 * np.ones(c.H.shape), wide * 0.30
    n = round(c.w / (wide * 0.62))
    for k in range(n):
        x, kind = c.w * (k + 0.5) / n, (k * 7 + k // 3) % 4
        if kind < 2:
            q = y + (-0.35 * r if kind else 0.1 * r)
            sd = np.minimum(sd, c.poly([(x - 0.55 * r, q - r), (x + 0.55 * r, q - r), (x, q + r)]))
        elif kind == 2:
            for q in (y - 0.6 * r, y + 0.6 * r):
                sd = np.minimum(sd, c.poly([(x - 0.8 * r, q - 0.45 * r), (x + 0.9 * r, q), (x - 0.8 * r, q + 0.45 * r)]))
        else:
            sd = np.minimum(sd, c.poly([(x + 0.5 * r, y - 0.7 * r), (x - 0.6 * r, y), (x + 0.5 * r, y + 0.7 * r)]))
    return sd


def runes(c, y, wide):
    """Cut marks standing side by side: made-up runes, no words."""
    signs = (((0, -1), (0, 1), (0.55, 0.35)), ((-0.45, 1), (0, -1), (0.45, 1)), ((-0.4, -1), (-0.4, 1), (0.45, -0.3), (-0.4, -0.3)), ((0, 1), (0, -1), (0.5, -0.4), (0, 0.1)), ((-0.45, -1), (0.45, 0.1), (-0.45, 1)), ((-0.4, 1), (-0.4, -1), (0.4, 1), (0.4, -1)))
    n = max(4, round(c.w / (wide * 1.05)))
    r, sd = wide * 0.32, 9.0 * np.ones(c.H.shape)
    for k in range(n):
        x = c.w * (k + 0.5) / n
        sd = np.minimum(sd, c.path([(x + a * r, y + b * r) for a, b in signs[(k * 5 + 2) % 6]])[0] - 0.06 * wide - 0.15)
    return sd


def trim_marks(c, y, wide, mark, colour):
    n = c.w / round(c.w / 10.67)
    t = (c.X % n) - n / 2
    q = c.Y - y
    k = {"zig": np.abs(q - (np.abs(t) - n / 4) * wide / n * 1.4) - 0.7, "dot": np.hypot(t, q) - 1.5, "dash": np.maximum(np.abs(t) - 3.0, np.abs(q) - 0.8), "wave": np.abs(q - wide * 0.22 * np.sin(c.X * TAU / n)) - 0.7,
         "tri": np.maximum(np.abs(t) * 1.2 + q - wide * 0.3, -q - wide * 0.35), "key": np.minimum(np.maximum(np.abs(np.abs(t) - n * 0.28) - 0.7, np.abs(q) - wide * 0.26), np.maximum(np.abs(q + np.sign(t) * wide * 0.26) - 0.6, np.abs(t) - n * 0.32)), "rune": runes(c, y, wide), "wedge": wedges(c, y, wide), "none": 0 * t + 9}[mark]
    c.dye(solid(k) * 0.95, colour)
    c.H += 0.5 * solid(k)


def t_pocket(c, o, x=-32, y=70, colour=None):
    x, y, colour = FRONT + float(x), float(y), colour or o.cloth
    c.patch(c.box(x - 11, y, x + 11, y + 20, 3), colour, 1.3, 1.8)
    c.stitch([(x - 8.6, y), (x - 8.6, y + 17.5), (x + 8.6, y + 17.5), (x + 8.6, y)], o.thread)


def t_patches(c, o, one=None, two=None):
    for x, y, a, b, col, lean in ((36, 74, 10, 9, one, 0.15), (278, 36, 11, 12, two, -0.1), (150, 88, 9, 10, one, 0.1), (238, 92, 9, 8, one, 0.2)):
        pts = [(x - a, y - b + lean * 9), (x + a, y - b), (x + a - lean * 9, y + b), (x - a, y + b)]
        c.patch(c.poly(pts), col or o.trim, 1.2, 1.4)
        c.stitch([(x + (p - x) * 0.80, y + (q - y) * 0.80) for p, q in pts + pts[:1]], o.thread, 3.6, 2.2)


def t_furcollar(c, o, colour="#CFC6B2", y=15):
    foot = around(c, float(y), 5) + 2.6 * c.noise(5, 20)
    c.patch(c.Y - foot, colour, 2.4, 4)
    m = solid(c.Y - foot)
    c.H += m * (1.0 * c.noise(2.0, 7))
    c.C *= (1 + 0.16 * m * c.noise(2.0, 8))[..., None]


def t_ruffle(c, o, colour="#E4DCC8", foot=60):
    foot = float(foot)
    for k, y in enumerate(np.arange(foot, 8, -11.0)):
        half = 9 + 0.10 * (foot - y) * -1 + 6
        edge = y + 1.8 * np.sin(c.X * TAU / 6.5 + k)
        c.patch(np.maximum(np.abs(c.dx(FRONT)) - half, np.maximum(c.Y - edge, 4 - c.Y)), colour, 1.4, 2)
        c.H += solid(np.maximum(np.abs(c.dx(FRONT)) - half, c.Y - edge)) * 0.4 * np.sin(c.X * TAU / 6.5 + k)


def t_seams(c, o, colour=None):
    for x in (FRONT - 36, FRONT + 36, BACK - 36, BACK + 36):
        c.seam([(x, 6), (x + (4 if x in (FRONT - 36, BACK - 36) else -4), 70), (x, 126)], colour or o.thread)


def t_backlace(c, o, y0=14, y1=80, colour=None):
    t_laces(c, o, y0, y1, colour, 4, BACK)


def t_hood(c, o, colour=None):
    """A hood lying down the back."""
    colour = colour or o.cloth
    c.patch(np.minimum(c.poly([(BACK - 40, -9), (BACK + 40, -9), (BACK + 26, 30), (BACK, 50), (BACK - 26, 30)]), c.Y - 9), colour, 2.6, 5)
    for k in (0.35, 0.7):
        line = [(BACK - 34 * (1 - k * 0.4), 0), (BACK - 18, 22 + 14 * k), (BACK, 26 + 20 * k), (BACK + 18, 22 + 14 * k), (BACK + 34 * (1 - k * 0.4), 0)]
        c.groove(c.path(line)[0], 1.0, 1.1)


def t_halfbelt(c, o, colour=None, y=70):
    panel(c, o, BACK, 26, float(y) - 5, float(y) + 5, colour or o.leather)
    for s in (-1, 1):
        c.button(BACK + s * 19, float(y), 2.6, o.metal)


def t_plates(c, o, colour=None, y0=40, y1=88, n=3):
    """Broad boiled strips sewn on over the ribs."""
    for y in np.linspace(float(y0), float(y1), int(n)):
        c.patch(np.maximum(c.band(y - 6.5, y + 6.5), 9 - np.abs(c.dx(FRONT))), colour or o.leather, 2.0, 2.4)
        for x in np.arange(12.8, 384, 25.6):
            if abs((x - FRONT + 192) % 384 - 192) > 14:
                c.button(x, y, 1.5, o.metal)


def t_mailneck(c, o, y=26, colour="#8E949C"):
    where = solid(c.Y - around(c, float(y), 9))
    rings(c, where, colour)
    c.C *= (1 - 0.4 * np.exp(-((c.Y - around(c, float(y), 9) - 1) / 1.6) ** 2) * (1 - where))[..., None]


def t_half(c, o, colour):
    """Left half in another dye, as heralds and storms wear it."""
    waist = o.waistline() if o.hanging() else None                                 # below the belt the skirt's own dye goes on
    above = 1.0 if waist is None else smooth(waist + 1, waist - 1, c.Y)
    c.dye((solid(-c.dx(FRONT)) * (np.abs(c.dx(FRONT)) < 96) + solid(c.dx(BACK)) * (np.abs(c.dx(BACK)) < 96)) * above, colour)


def t_gold(c, o, colour="#E0B24C", seed=3):
    """Cracks mended with bright metal."""
    rng = np.random.default_rng(int(seed))
    for x0, y0 in ((40, 4), (92, 60), (250, 10), (282, 70), (160, 30)):
        pts, a = [(x0, y0)], rng.uniform(0.6, 1.4)
        for _ in range(6):
            a += rng.uniform(-0.8, 0.8)
            pts.append((pts[-1][0] + 9 * np.cos(a), pts[-1][1] + 9 * abs(np.sin(a)) + 2))
        c.patch(c.path(pts)[0] - 1.7, colour, 1.3, 1.2, 0.7)
        c.patch(c.path([pts[2], (pts[2][0] + 13, pts[2][1] + 3), (pts[2][0] + 20, pts[2][1] - 7)])[0] - 1.2, colour, 1.1, 1.0, 0.7)


def t_coins(c, o, colour="#C89A48", y=112, n=24):
    for k in range(int(n)):
        x = 384 / int(n) * (k + 0.5)
        c.button(x, float(y) + 1.5 * (k % 2), 4.2, colour, 0.55)
        c.groove(np.abs(c.disc(x, float(y) + 1.5 * (k % 2), 2.3)), 0.5, 0.5)


def t_beads(c, o, colour="#B05A34", y=30, dip=22, second=None):
    pts = [p for p in trace(float(y) - float(dip), float(dip), 128, 4.0)]
    for k, (x, yy) in enumerate(pts):
        if abs(x - FRONT) < 34:
            c.button(x, yy + 14 * (1 - (abs(x - FRONT) / 34) ** 2) * 0.4, 2.1, (second or colour) if k % 3 == 0 else colour, 0.4)


def t_ribbed_yoke(c, o, y=36):
    """Smocking: the cloth gathered in small pleats over chest and back."""
    m = solid(c.Y - around(c, float(y), 0))
    c.H += m * 1.5 * np.abs(np.sin(c.X * np.pi / 4.27)) ** 0.8
    c.C *= (1 - 0.16 * m * (np.abs(np.sin(c.X * np.pi / 4.27)) < 0.3))[..., None]


def t_fringe_tier(c, o, colour=None, y=84, long=30):
    fringe(c, colour or o.trim, float(y), float(long))


def t_leaves(c, o, one="#6E7E44", two="#A8A25A", n=34):
    leaves(c, one, two, int(n), 6, 104)


def t_quilted_chest(c, o, colour=None, foot=62):
    """A padded half jack over chest and shoulders."""
    foot = float(foot)
    sd = c.Y - around(c, foot, 10)
    c.patch(sd, colour or o.trim, 1.8, 2.2)
    quilted(c, solid(sd + 2.4))
    c.patch(np.abs(sd + 1.4) - 1.6, tone(colour or o.trim, 0.75), 1.0, 1.2)


def quilted(c, m, pitch=12.8, tall=1.25):
    a, b = (c.X + c.Y / tall) / pitch, (c.X - c.Y / tall) / pitch
    d = np.minimum(*(np.abs((k + 0.5) % 1 - 0.5) * pitch * 0.7 for k in (a, b)))
    c.H += m * 1.7 * np.sqrt(np.clip(d / (pitch * 0.35), 0, 1))
    c.C *= (1 - 0.32 * m * np.exp(-(d / 0.7) ** 2))[..., None]


def fringe(c, colour, y, long):
    """A row of combed wool locks hanging from y."""
    pitch = 6.4
    n = np.floor(c.X / pitch)
    t = (c.X / pitch) % 1
    tip = y + long - 5 * np.abs(2 * t - 1) ** 1.5 + 1.8 * np.sin(n * 5.1)
    sd = np.maximum(c.Y - tip, y - c.Y)
    c.C *= (1 - 0.40 * smooth(6, 0, c.Y - tip) * (c.Y > tip))[..., None]
    c.patch(sd, colour, 1.6, 2.0)
    m = solid(sd)
    c.H += m * (1.8 * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1)) + 0.4 * np.sin((c.Y + 3 * np.sin(n * 2.7)) * TAU / 7))
    c.C *= (1 - 0.35 * m * np.exp(-(np.minimum(t, 1 - t) * pitch / 0.8) ** 2) - 0.25 * m * smooth(y + 7, y, c.Y))[..., None]


def leaves(c, one, two, n, y0, y1):
    for k in range(n):
        x, y, a, r = c.rng.uniform(0, c.w), y0 + (y1 - y0) * (k + 0.5) / n, c.rng.uniform(-0.7, 0.7), c.rng.uniform(6.5, 9.5)
        u, v = c.dx(x) * np.cos(a) + (c.Y - y) * np.sin(a), -c.dx(x) * np.sin(a) + (c.Y - y) * np.cos(a)
        sd = (np.hypot(np.abs(u) + 0.62 * r * 0.62, v * 0.62) - 1.18 * r * 0.62)
        c.patch(sd, (one, two, tone(one, 0.75))[k % 3], 1.3, 2.0)
        c.groove(np.where(sd < -0.6, np.abs(u), 9), 0.6, 0.8)


def t_ferns(c, o, colour="#F0F4F4"):
    """Frost ferns or vines growing up from the waist, front and back."""
    for x0, lean, high in ((FRONT - 34, 0.10, 84), (FRONT + 36, -0.14, 70), (BACK - 26, 0.16, 92), (BACK + 34, -0.10, 74), (160, 0.05, 66), (352, -0.05, 72)):
        stem = [(x0 + lean * k * high / 9 + 5 * np.sin(k * 0.7 + x0), 92 - k * high / 9) for k in range(10)]
        c.cord(stem, 0.75, colour, 0)
        for k in range(1, 9):
            x, y = stem[k]
            for s in (-1, 1):
                r = 13 * (1 - k / 10)
                c.cord([(x, y), (x + s * r * 0.6, y - r * 0.35), (x + s * r, y - r * 0.9)], 0.6, colour, 0)


def t_phases(c, o, colour="#F0F4F8", y=30):
    """The moon from new to full and back, once round the body."""
    y, colour2 = float(y), tone(o.cloth, 0.75)
    for k in range(12):
        x, r = 32 * k, 9.5
        full = c.disc(x, y, r)
        c.patch(full, colour2, 0.8, 1.2)
        p = np.cos(np.pi * ((k - 2) % 12) / 6)                                     # 1 = full, -1 = new; k = 2 is the middle of the front
        lit = np.maximum(full, -(c.dx(x) + p * np.sqrt(np.clip(r * r - (c.Y - y) ** 2, 0, None))))
        c.dye(solid(lit + 0.6), colour, 0.2)


def t_corset_seams(c, o, colour=None):
    """Shaped seams that draw in at the waist."""
    for x in (FRONT, BACK):
        for s in (-1, 1):
            for k in (0.45, 0.85):
                c.seam([(x + s * 44 * k, 6), (x + s * 27 * k, 72), (x + s * 40 * k, 126)], colour or o.thread)


def t_apron_back(c, o, colour=None):
    for s in (-1, 1):
        c.patch(c.path([(BACK + s * 40, -9), (BACK - s * 34, 98)])[0] - 3.4, colour or o.trim, 1.6, 1.6)


def t_bands(c, o, colour=None):
    """Strips wound round the chest, each lapping the last."""
    o.wraps(c, 30, 124, colour or tone(o.cloth, 0.8), 11.0, 5.0, 1.4)


def t_curls(c, o, colour="#A89C98"):
    curls(c, colour, ((FRONT + 24, 42, 11, 1), (FRONT - 30, 62, 7, -1), (BACK - 10, 40, 14, 1), (BACK + 34, 66, 7, -1)))


def t_mends(c, o, colour=None):
    mend(c, [[(FRONT - 34, 26), (FRONT - 20, 44), (FRONT - 26, 66)], [(FRONT + 26, 58), (FRONT + 40, 78)], [(BACK + 30, 18), (BACK + 6, 36), (BACK - 4, 62)], [(BACK - 36, 58), (BACK - 26, 84)]], colour or o.thread)


def t_dust(c, o, colour, amount=0.5):
    dust(c, colour, amount)


def t_tide(c, o, colour=None, y=40, rows=3):
    tide(c, colour or o.trim, y, rows)


def t_smoke(c, o, colour="#A89C98"):
    smoke(c, colour)


def smoke(c, colour, y0=128.0):
    """Smoke climbing from the hem: thin wavering ribbons that thicken, part and fade as they rise."""
    rise = np.clip((y0 - c.Y) / 118, 0, 1)
    n = max(2, round(c.w / 42.67))
    for k, (wide, amount, drift) in enumerate(((0.30, 0.70, 0.0), (0.14, 0.85, 2.1))):
        x = c.X + (4 + 15 * rise) * np.sin(c.Y / 15 + drift + 1.3 * np.sin(c.X * TAU / c.w * 2 + drift)) + 5 * c.noise(24, 30) * rise
        t = np.abs((x * n / c.w + 0.37 * k) % 1 - 0.5) * 2
        c.dye(smooth(wide + 0.45 * rise, 0.0, t) * amount * (1 - rise) ** 0.8, colour)


def t_bristle(c, o, colour="#3A2622"):
    """A ridge of bristles down the spine."""
    n = np.floor(c.Y / 4.0)
    half = 7 + 3.5 * np.sin(n * 2.7) - 5 * ((c.Y / 4.0) % 1)
    c.patch(np.maximum(np.abs(c.dx(BACK)) - half, c.Y - 88), colour, 1.7, 1.4)


def t_bibfur(c, o, colour="#C8CCC8"):
    """Pale wool let into the chest, its foot torn like fur."""
    sd = np.maximum(np.abs(c.dx(FRONT)) - 30 + 0.22 * c.Y + 2.5 * c.noise(5, 9), c.Y - 74 + 4 * np.abs(((c.X / 9) % 1) - 0.5) * 2)
    c.patch(sd, colour, 1.5, 2.4)
    c.H += solid(sd) * 0.7 * c.noise(2.2, 9)


def t_bookpocket(c, o, colour=None):
    colour = colour or o.trim
    c.patch(c.box(FRONT + 6, 40, FRONT + 42, 84, 3), colour, 1.7, 2)
    c.stitch([(FRONT + 9, 43), (FRONT + 9, 81), (FRONT + 39, 81), (FRONT + 39, 43)], o.thread)
    c.patch(c.box(FRONT + 11, 28, FRONT + 37, 41, 1), "#5A6A5A", 1.4, 1.4)
    c.patch(c.box(FRONT + 13, 29.5, FRONT + 35, 41, 0.6), "#E8DEC4", 0.5, 0.8)


def t_vault(c, o, colour=None):
    """Pointed arches rising from the waist: ribs of a stone roof."""
    colour = colour or tone(o.cloth, 1.7)
    for x in np.arange(0, 384, 42.67):
        for s in (-1, 1):
            c.cord([(x + s * 21.3, 122), (x + s * 21.3, 66), (x + s * 15, 38), (x, 18)], 1.5, colour, 0)
            c.cord([(x + s * 11, 122), (x + s * 11, 74), (x + s * 7, 56), (x, 42)], 0.9, colour, 0)


def t_ghost(c, o, name="crown"):
    """Where a crest was: cleaner cloth and empty needle holes."""
    for x in (FRONT, BACK):
        sd = EMBLEMS[name](c, float(x), 54.0, 25.0)
        c.C *= (1 + 0.20 * solid(sd))[..., None]
        c.C *= (1 - 0.30 * np.exp(-(sd / 0.9) ** 2) * (np.sin((c.X + c.Y) * TAU / 3.6) > -0.2))[..., None]
        c.H -= 0.5 * np.exp(-(sd / 1.0) ** 2)


def scaled(c, m, colour):
    """Large scales laid over one part of a piece."""
    keep_h, keep_c = c.H.copy(), c.C.copy()
    c.dye(np.ones(c.H.shape), colour, 0.2)
    scales(c, 1.0, 12.8, 9.5, 1.9)
    c.H = keep_h * (1 - m) + c.H * m
    c.C = keep_c * (1 - m)[..., None] + c.C * m[..., None]


def t_scaleyoke(c, o, colour=None, y=58):
    foot = float(y) + 5 * np.abs(np.sin(c.X * np.pi / 12.8))
    c.C *= (1 - 0.4 * smooth(6, 0, c.Y - foot) * (c.Y > foot))[..., None]
    scaled(c, solid(c.Y - foot), colour or o.trim)


def t_braids(c, o, colour=None):
    for x in (FRONT - 34, FRONT + 34, BACK - 34, BACK + 34):
        c.cord([(x, 0), (x, 122)], 2.4, colour or o.trim, 6.0)


def veins(c, colour, n, y1):
    """Bright seams that wander and fork like cracks in ice."""
    for k in range(n):
        x, y, pts = c.w * (k + 0.5) / n, 4.0, []
        while y < y1:
            pts.append((x, y))
            x, y = x + c.rng.uniform(-9, 9), y + c.rng.uniform(8, 14)
        if len(pts) > 3:
            d = np.minimum(c.path(pts)[0], c.path([pts[2], (pts[2][0] + 11, pts[2][1] + 13)])[0])
            c.dye(smooth(4.5, 0, d) * 0.30, colour)
            c.patch(d - 0.7, colour, 0.8, 0.7, 0.2)


def t_veins(c, o, colour="#7EC48A"):
    veins(c, colour, 7, 96)


def t_vines(c, o, colour="#6E8A48"):
    for x0 in (FRONT - 44, BACK - 30, BACK + 24, 352):
        pts = [(x0 + 7 * np.sin(k * 0.9 + x0), 124 - 12 * k) for k in range(10)]
        c.cord(pts, 1.1, colour, 3.5)
        for k in range(1, 9):
            x, y = pts[k]
            s = 1 if k % 2 else -1
            c.patch(c.poly([(x, y), (x + s * 5, y - 5), (x + s * 11, y - 4), (x + s * 6, y + 2)]), tone(colour, 1.25), 1.0, 1.4)


def bigstitch(c, lines, colour):
    """Darns in thread as thick as rope: a seam crossed by heavy stitches."""
    for pts in lines:
        c.groove(c.path(pts)[0], 1.3, 1.2)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(1, int(np.hypot(x1 - x0, y1 - y0) / 11))
            for k in range(n):
                t = (k + 0.5) / n
                x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
                a = np.arctan2(y1 - y0, x1 - x0) + np.pi / 2 + 0.25
                c.cord([(x - 6 * np.cos(a), y - 6 * np.sin(a)), (x + 6 * np.cos(a), y + 6 * np.sin(a))], 1.7, colour, 3.2)


def t_bigstitch(c, o, colour=None):
    bigstitch(c, [[(FRONT - 30, 6), (FRONT - 6, 50), (FRONT + 22, 92)], [(BACK + 40, 20), (BACK + 4, 40), (BACK - 44, 48)], [(BACK - 20, 66), (BACK + 34, 90)], [(352, 8), (346, 92)]], colour or o.thread)


def t_lozenge(c, o, colour, edge):
    """Panes of coloured glass sewn in down the front, and one large one behind."""
    for x, y, r in ((FRONT, 30, 11), (FRONT, 54, 13), (FRONT, 79, 11), (BACK, 48, 25)):
        sd = c.poly([(x, y - r), (x + 0.72 * r, y), (x, y + r), (x - 0.72 * r, y)])
        c.patch(sd, colour, 1.2, 1.6, 0.55)
        c.dye(solid(sd + 0.34 * r) * (c.Y < y) * 0.35, "#FFFFFF")
        c.patch(np.abs(sd) - 1.3, edge, 1.4, 1.2, 0.5)
        c.cord([(x - 0.72 * r, y), (x + 0.72 * r, y)], 0.7, edge, 0)


def t_roofs(c, o, colour=None, y=30):
    """Slates over the shoulders, square ends lapping."""
    foot = float(y) + 1.5 * (np.floor(c.X / 12.8) % 2)
    m = solid(c.Y - foot)
    c.patch(c.Y - foot, colour or o.trim, 1.6, 1.6)
    row = np.floor(c.Y / 10)
    x = np.abs((c.X / 12.8 + 0.5 * (row % 2)) % 1 - 0.5) * 12.8
    c.H += m * 1.2 * (c.Y / 10 % 1)
    c.C *= (1 - 0.40 * m * np.maximum(np.exp(-((6.4 - x) / 0.6) ** 2), smooth(0.10, 0.0, c.Y / 10 % 1)))[..., None]


def t_knityoke(c, o, colour=None, y=42):
    """The yoke of a jumper knitted in another wool, its edge stepped stitch by stitch."""
    t = np.abs((c.X / 21.33) % 1 - 0.5) * 2
    woven(c, solid(c.Y - float(y) + 9 * np.round(t * 3) / 3), colour or o.trim, 0.95)


def t_fleecevest(c, o, colour="#E8DEC4", gap=16, foot=104):
    gap, foot = float(gap), float(foot)
    sd = np.maximum(gap - np.abs(c.dx(FRONT)), c.Y - foot) + 1.6 * c.noise(4, 5)
    c.patch(sd, colour, 2.6, 4)
    curl(c, solid(sd))


def curl(c, m):
    """Tight curls of an unshorn fleece."""
    n = 7.1
    row = np.floor(c.Y / (n * 0.85))
    x, y = ((c.X / n + 0.5 * (row % 2)) % 1 - 0.5) * n, ((c.Y / (n * 0.85)) % 1 - 0.5) * n * 0.85
    a, d = np.arctan2(y, x), np.hypot(x, y) + 0.7 * c.noise(4)
    c.H += m * (1.5 * np.sqrt(np.clip(1 - (d / 4.2) ** 2, 0, 1)) + 0.35 * np.sin(d * 2.4 - a))
    c.C *= (1 - 0.22 * m * smooth(3.0, 4.4, d))[..., None]


def t_burns(c, o):
    for x, y, r in ((FRONT - 14, 84, 2.6), (FRONT + 17, 78, 1.9), (FRONT + 8, 98, 2.2), (FRONT - 20, 104, 1.7), (FRONT + 22, 36, 1.8)):
        d = c.disc(x, y, r) + 0.5 * c.noise(2)
        c.dye(smooth(2.6, 0, d) * 0.6, "#2A1A12")
        c.H -= 0.7 * solid(d)


def t_bandolier(c, o, colour=None):
    """A strap of small stoppered bottles from the shoulder to the hip."""
    a, b = (FRONT + 40, -9), (FRONT - 44, 100)
    c.patch(c.path([a, b])[0] - 5.2, colour or o.leather, 1.8, 1.8)
    c.patch(c.path([(BACK - 40, -9), (BACK + 44, 100)])[0] - 5.2, colour or o.leather, 1.8, 1.8)
    for k, dye in enumerate(("#7AB0A0", "#C87A4A", "#D8C060", "#8A6AA0", "#7A9AC0")):
        t = 0.22 + 0.15 * k
        x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        c.patch(c.box(x - 3.2, y - 4, x + 3.2, y + 7, 2.4), dye, 2.0, 2.2, 0.55)
        c.patch(c.box(x - 1.8, y - 7.5, x + 1.8, y - 3.6, 0.8), "#C8A878", 1.4, 1.2)


def t_tape(c, o, colour="#E8D070"):
    """A measuring tape hung round the neck."""
    for s, foot in ((-1, 86), (1, 70)):
        c.patch(c.path([(FRONT + s * 20, -9), (FRONT + s * 25, 20), (FRONT + s * 23, foot)])[0] - 3.0, colour, 1.2, 1.2)
        for y in np.arange(16, foot - 2, 5.0):
            x = np.interp(y, [-9, 20, foot], [FRONT + s * 20, FRONT + s * 25, FRONT + s * 23])
            c.patch(c.box(x - 2.8, y - 0.5, x - 0.2, y + 0.5, 0.2), "#4A3A30", 0.1, 0.4, print_=0)


def t_towel(c, o, colour="#F0EAD8"):
    """A cloth thrown over one shoulder."""
    for x, foot in ((FRONT + 38, 62), (BACK - 38, 50)):
        sd = c.box(x - 13, -20, x + 13, foot, 1.5)
        c.patch(sd, colour, 1.9, 2.4)
        for y in (foot - 7, foot - 11):
            c.dye(solid(np.maximum(np.abs(c.Y - y) - 1.0, sd + 0.6)) * 0.9, "#8A3E34")
        c.H += solid(sd) * 0.7 * np.sin((c.X + 0.08 * c.Y) * TAU / 9)


def t_halfcape(c, o, colour=None, edge=None):
    """A short cape over the left shoulder: half the front, half the back."""
    side = np.where(c.dx(LEFT) > 0, c.dx(LEFT) - (BACK - LEFT) + 4, -c.dx(LEFT) - (LEFT - FRONT) + 8)
    sd = np.maximum(side + 0.10 * c.Y, c.Y - 74)
    c.patch(sd, colour or o.trim, 2.2, 2.6)
    c.H += solid(sd) * 1.0 * np.sin((c.X + 0.12 * c.Y) * TAU / 17)
    if edge:
        c.patch(np.abs(sd + 2.8) - 1.3, edge, 0.9, 1.1)


def t_garland(c, o):
    """Small sewn flowers along the neckline and down the back."""
    spots = [(FRONT + 34 * np.sin(a), 6 + 20 * np.cos(a)) for a in np.linspace(-1.35, 1.35, 9)] + [(BACK + (4 if k % 2 else -4), 14 + 9 * k) for k in range(9)]
    for k, (x, y) in enumerate(spots):
        c.patch(c.disc(x + 3.4, y + 2.2, 2.8, 1.5), "#A8BC8E", 0.9, 1.0)
        c.patch(np.min([c.disc(x + 2.1 * np.sin(a), y + 2.1 * np.cos(a), 1.7) for a in np.arange(5) * TAU / 5], axis=0), ("#F0B8B0", "#FFFFFF", "#F4D8A0")[k % 3], 1.5, 1.4)
        c.button(x, y, 1.0, "#E8C060", 0.2)


def t_bells(c, o, colour=None, y=38):
    for x in np.arange(12.8, 384, 25.6):
        c.button(x, float(y), 3.2, colour or o.metal)
        c.groove(np.maximum(np.abs(c.Y - float(y) - 0.8), np.abs(c.dx(x)) - 2.2), 0.5, 0.8)


TORSO = {k[2:]: v for k, v in list(globals().items()) if k.startswith("t_")}


# ================================================================ sleeve pieces (a right arm; outer side = 224, elbow = 57, hand = 109)
def s_short(c, o, y=48, colour=None):
    o.short(c, float(y), 6.5, colour)


def s_none(c, o, y=9):
    c.patch(np.abs(c.Y - float(y) + 2) - 2.4, o.trim, 1.3, 1.6)
    c.cut(float(y) - c.Y)


def s_rolled(c, o, y=60, colour=None):
    y = float(y)
    c.patch(c.band(y - 12, y) + 0.7 * c.noise(18, 5), colour or tone(o.cloth, 1.12), 2.4, 4)
    c.groove(np.abs(c.Y - y + 6 - 1.0 * c.noise(20)), 0.8, 1.0)
    c.cut(y - 1 - c.Y)


def s_torn(c, o, y=62):
    c.cut(float(y) + 5 * c.noise(5, 40) - c.Y)


def s_cuff(c, o, colour=None, high=11, mark="none", second=None):
    y0 = CUFF - float(high)
    c.patch(c.band(y0, CUFF + 4), colour or o.trim, 1.6, 2)
    trim_marks(c, y0 + float(high) / 2, float(high), mark, second or o.thread)
    if mark == "none":
        c.stitch([(0.1, y0 + 2.6), (255.9, y0 + 2.6)], o.thread)


def s_band(c, o, colour=None, y=22, wide=7, mark="none", second=None):
    c.patch(c.band(float(y) - float(wide) / 2, float(y) + float(wide) / 2), colour or o.trim, 1.3, 1.6)
    trim_marks(c, float(y), float(wide), mark, second or o.thread)


def s_under(c, o, colour, y=58, fabric="linen"):
    """The outer sleeve stops at y; the shirt's sleeve goes on below it."""
    y = float(y)
    low = solid(y - c.Y)
    keep = c.H * (1 - low)
    c.dye(low, colour, 0)
    c.H = keep + low * (0.5 * c.noise(7, 24) + 0.10 * c.noise(1.2))
    c.C *= (1 - 0.45 * np.exp(-np.maximum(c.Y - y, 0) / 3.5) * low)[..., None]
    c.patch(np.abs(c.Y - y + 2.4) - 2.6, o.trim, 1.5, 1.8)


def s_puff(c, o, colour=None, y=40):
    """A full upper sleeve, slashed to show the lining."""
    y = float(y)
    t = (c.X / 21.33) % 1
    m = solid(np.maximum(c.Y - y, -c.Y + 3))
    c.H = c.H * (1 - 0.6 * m) + m * 2.8 * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1)) * np.sin(np.clip(c.Y / y, 0, 1) * np.pi) ** 0.5
    c.dye(solid(np.abs(t - 0.5) * 21.33 - 4.4 * np.sin(np.clip(c.Y / y, 0, 1) * np.pi)) * m, colour or o.trim, 0.15)
    c.patch(c.band(y - 2, y + 4), o.trim, 1.6, 1.8)


def s_wraps(c, o, colour="#BCAE8C", y0=62, y1=108):
    if (c.A[int((float(y0) + 6) * 4)] < 0.5).mean() > 0.5:
        o.forearm(c, float(y0), float(y1), lambda q: o.wraps(q, float(y0) - 8, float(y1) + 8, colour, 7.5, 4.0))
    else:
        o.wraps(c, float(y0), float(y1), colour, 7.5, 4.0)


def s_bracer(c, o, colour=None, y0=74, y1=102):
    y0, y1 = float(y0), float(y1)

    def paint(q):
        q.patch(q.band(y0, y1), colour or o.leather, 1.8, 2.2)
        for y in (y0 + 2.8, y1 - 2.8):
            q.stitch([(0.1, y), (255.9, y)], o.thread)
        for y in np.arange(y0 + 6, y1 - 6, 7.5):
            q.cord([(ARM_IN - 6, y), (ARM_IN + 6, y + 6)], 0.8, o.thread, 0)
            q.cord([(ARM_IN + 6, y), (ARM_IN - 6, y + 6)], 0.8, o.thread, 0)
    if (c.A[int((y0 + 4) * 4)] < 0.5).mean() > 0.5:
        o.forearm(c, y0 - 0.6, y1 + 0.6, paint)
    else:
        paint(c)


def s_bangle(c, o, colour=None, y=96, wide=5):
    y, wide = float(y), float(wide)

    def ring(q):
        q.dye(solid(q.band(y - wide, y + wide)), colour or o.metal, 0.6)
        q.H += 2.0 * np.sqrt(np.clip(1 - ((q.Y - y) / wide) ** 2, 0, 1))
    o.forearm(c, y - wide, y + wide, ring)


def s_elbow(c, o, colour=None):
    c.patch(c.disc(ARM_B, KNEE + 2, 15, 12), colour or o.leather, 1.7, 3)
    c.stitch([(ARM_B + 12 * np.cos(a), KNEE + 2 + 9.4 * np.sin(a)) for a in np.linspace(0, TAU, 25)], o.thread)


def s_lace(c, o, colour=None, y0=8, y1=60, skin=1):
    """The sleeve tied along its outer side, arm or shirt showing between."""
    y0, y1 = float(y0), float(y1)
    for s in (-1, 1):
        c.patch(np.maximum(np.abs(c.dx(ARM_OUT + s * 9)) - 2.4, c.band(y0, y1)), o.trim, 1.3, 1.5)
    if float(skin):
        c.cut(np.maximum(np.abs(c.dx(ARM_OUT)) - 6.8, c.band(y0, y1)))
    else:
        c.dye(solid(np.maximum(np.abs(c.dx(ARM_OUT)) - 6.8, c.band(y0, y1))), "#CFC4A8")
    for y in np.arange(y0 + 3, y1 - 6, 11.0):
        line = c.path([(ARM_OUT - 9, y), (ARM_OUT + 9, y + 7)])[0]
        c.A = np.maximum(c.A, solid(line - 1.1))
        c.patch(line - 1.1, colour or o.thread, 1.2, 1.0)


def s_cap(c, o, colour=None, y=18, style="plain", edge=None):
    """A piece over the shoulder's side: wing, epaulette or the end of a shawl."""
    t = (c.X / 25.6) % 1
    foot = float(y) + {"plain": 0 * t, "scallop": 7 * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1)), "points": 11 * (1 - np.abs(2 * t - 1)), "torn": 6 * c.noise(7, 30)}[style]
    c.patch(c.Y - foot, colour or o.trim, 2.0, 2.6)
    if edge:
        c.patch(np.abs(c.Y - foot + 3.2) - 1.5, edge, 0.9, 1.1)


def s_fringe(c, o, colour=None, y=30, long=14):
    y, long = float(y), float(long)
    side = np.abs(c.dx(ARM_OUT)) - 60
    c.patch(np.maximum(np.maximum(np.abs(((c.X / 4.27) % 1) - 0.5) * 4.27 - 1.25, side), np.abs(c.Y - y - long / 2) - long / 2 - 1.6 * np.sin(np.floor(c.X / 4.27) * 5.1)), colour or o.trim, 1.3, 1.2)
    c.patch(c.band(y - 3, y + 1), colour or o.trim, 1.4, 1.5)


def s_emblem(c, o, name, colour=None, y=28, r=10):
    emblem(c, name, ARM_OUT, y, r, colour or o.metal)


def s_fur(c, o, colour="#CFC6B2", y=104):
    sd = np.abs(c.Y - float(y)) - 7 - 2.2 * c.noise(4, 30)
    o.forearm(c, float(y) - 11, float(y) + 11, lambda q: None) if (c.A[int(float(y) * 4)] < 0.5).mean() > 0.5 else None
    c.patch(sd, colour, 2.4, 4)
    c.H += solid(sd) * c.noise(2.0, 7)


def s_plaidarm(c, o, one, two):
    plaid(c, one, two, 32)


def s_leafy(c, o, one="#6E7E44", two="#A8A25A"):
    leaves(c, one, two, 16, 4, 64)


def s_quilted_top(c, o, colour=None, foot=46):
    sd = c.Y - float(foot)
    c.patch(sd, colour or o.trim, 1.8, 2.2)
    quilted(c, solid(sd + 2.4))
    c.patch(np.abs(sd + 1.4) - 1.6, tone(colour or o.trim, 0.75), 1.0, 1.2)


def s_full(c, o, y0=8, y1=96):
    """A wide sleeve gathered at shoulder and wrist: long soft folds."""
    y0, y1 = float(y0), float(y1)
    k = np.clip((c.Y - y0) / (y1 - y0), 0, 1)
    c.H += 2.6 * np.sin(k * np.pi) ** 0.6 * np.abs(np.sin(c.X * np.pi / 18.29 + 0.5 * np.sin(c.Y / 19))) ** 0.7
    for y in (y0, y1):
        c.C *= (1 - 0.20 * np.exp(-((c.Y - y) / 5) ** 2))[..., None]


def s_stars(c, o, colour="#D8DCE8", n=18):
    stars(c, colour, n)


def s_ombre(c, o, colour):
    ombre(c, colour, 50, 112)


def s_smoky(c, o, colour="#8E8480"):
    smoke(c, colour, 100.0)


def s_l_dye(c, o, colour):
    """The whole sleeve in another dye (the left arm of a halved shirt)."""
    c.dye(np.ones(c.H.shape), colour)


def s_flames(c, o, one, two):
    flames(c, one, two, CUFF)


def s_sewnflames(c, o, one, two):
    sewn_flames(c, one, two, CUFF - 2, 24)


def s_curls(c, o, colour="#A89C98"):
    curls(c, colour, ((ARM_OUT, 42, 9, 1),))


def s_mends(c, o, colour=None):
    mend(c, [[(ARM_OUT - 16, 18), (ARM_OUT + 6, 48)], [(ARM_F + 6, 58), (ARM_F - 6, 80)]], colour or o.thread)


def s_dust(c, o, colour, amount=0.5):
    dust(c, colour, amount, 30, 110)


def s_waves(c, o, colour):
    waves(c, colour)


def s_fins(c, o, colour=None):
    """A ribbed fin lying along the outer side of the limb."""
    colour = colour or o.trim
    half = 13 * np.sqrt(np.clip(1 - ((c.Y - 72) / 36) ** 2, 0, 1)) * (0.80 + 0.20 * np.abs(np.sin(c.Y * np.pi / 9)))
    sd = np.abs(c.dx(ARM_OUT)) - half
    c.patch(sd, colour, 1.4, 1.8)
    c.H += solid(sd) * 0.9 * np.abs(np.sin((c.Y + 0.7 * np.abs(c.dx(ARM_OUT))) * np.pi / 9))


def s_ribs(c, o, colour=None):
    for x in np.arange(0, 256, 32):
        c.cord([(x + 16, 46), (x + 16, 108)], 1.3, colour or tone(o.cloth, 1.7), 0)


def s_scaletop(c, o, colour=None, y=52):
    foot = float(y) + 5 * np.abs(np.sin(c.X * np.pi / 12.8))
    c.C *= (1 - 0.4 * smooth(6, 0, c.Y - foot) * (c.Y > foot))[..., None]
    scaled(c, solid(c.Y - foot), colour or o.trim)


def s_veins(c, o, colour="#7EC48A"):
    veins(c, colour, 5, 90)


def s_bigstitch(c, o, colour=None):
    bigstitch(c, [[(ARM_OUT - 20, 10), (ARM_OUT + 12, 58)], [(ARM_F, 24), (ARM_F + 10, 60)]], colour or o.thread)


def s_bolt(c, o, colour=None):
    """A strip of copper running down the arm like the wire down a wall."""
    pts = [(ARM_OUT - 6, 4), (ARM_OUT + 7, 26), (ARM_OUT - 7, 38), (ARM_OUT + 7, 62), (ARM_OUT - 7, 74), (ARM_OUT + 4, 96)]
    c.patch(c.path(pts)[0] - 2.4, colour or o.metal, 1.6, 1.5, 0.45)


def s_none_cap(c, o, colour="#E8DEC4", y=12):
    sd = c.Y - float(y) + 2.4 * c.noise(4, 9)
    c.patch(sd, colour, 2.6, 4)
    curl(c, solid(sd))


def s_patches_arm(c, o, colour=None):
    for x, y, a, b in ((ARM_OUT, 30, 11, 10), (ARM_B, 56, 12, 9)):
        pts = [(x - a, y - b + 2), (x + a, y - b), (x + a - 2, y + b), (x - a, y + b)]
        c.patch(c.poly(pts), colour or o.trim, 1.2, 1.4)
        c.stitch([(x + (p - x) * 0.8, y + (q - y) * 0.8) for p, q in pts + pts[:1]], o.thread, 3.6, 2.2)


def s_inkcuff(c, o, colour="#2E2A38"):
    """Over-sleeves from the elbow down, gathered at both ends."""
    c.patch(c.band(66, 114), colour, 1.8, 2.2)
    m = solid(c.band(66, 114))
    c.H += m * 0.9 * np.sin(c.X * TAU / 9 + 0.6 * np.sin(c.Y / 9))
    for y in (71, 104):
        c.groove(np.abs(c.Y - y), 1.0, 1.4)


SLEEVE = {k[2:]: v for k, v in list(globals().items()) if k.startswith("s_")}


# ================================================================ leg pieces (a right leg; middle of the body = x 64, knee = 57, foot = 112)
SLIT = 20.0                                                                        # a long robe opens on the front of each leg, a little outward


def l_skirt(c, o, y=40, style="plain", colour=None, edge=None, fabric=None):
    """The foot of the tunic, or a skirt, over the thighs. Past the knee each leg has its own trimmed slit, so the drawing still holds in a run."""
    y = float(y)
    t = (c.X / 25.6) % 1
    foot = y + {"plain": 0 * t, "scallop": 6 * np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1)), "points": 13 * (1 - np.abs(2 * t - 1)), "torn": 6 * c.noise(6, 40), "petals": 12 * np.sqrt(np.clip(1 - np.abs(2 * ((c.X / 51.2) % 1) - 1) ** 1.6, 0, 1)),
                "slant": 16 * np.cos(TAU * (c.X - 40) / 256), "round": 7 * np.cos(TAU * (c.X - 96) / 256)}[style]
    colour = colour or o.cloth
    sd = c.Y - foot
    if y > KNEE + 5:
        slit = ARM_OUT if any(p.split(":")[0] in ("apron", "panel") for p in o.leg_pieces) else SLIT  # an apron keeps the front whole
        sd = np.maximum(sd, (c.Y - 26) * np.where(c.Y > 26, 0.17, 1.0) - np.abs(c.dx(slit)))
    o.tail(c, sd, colour)
    m = solid(sd)
    keep = c.H.copy()
    n = 9 if y < 60 else 7
    for _ in range(n):
        x = c.rng.uniform(0, 256)
        d = c.dx(x) - 0.03 * (c.Y - 20) * c.dx(x + 9) / 9
        c.H += 1.4 * np.exp(-(d / c.rng.uniform(2.0, 3.6)) ** 2) * smooth(4, y, c.Y)
    c.H = keep * (1 - m) + c.H * m
    if edge:
        c.patch(np.abs(sd + 4.6) - 2.0, edge, 0.9, 1.2)


def l_pleats(c, o, y=48, colour=None, pitch=12.8, edge=None):
    y, pitch = float(y), float(pitch)
    t = (c.X / pitch) % 1
    foot = y + 2.2 * np.abs(2 * t - 1)
    o.tail(c, c.Y - foot, colour or o.cloth)
    m = solid(c.Y - foot)
    c.H += m * 2.3 * (1 - t) ** 0.8
    c.C *= (1 - 0.34 * m * np.exp(-((1 - t) * pitch / 1.4) ** 2))[..., None]
    if edge:
        c.patch(np.abs(c.Y - foot + 4.6) - 1.8, edge, 0.7, 1.1, print_=0.9)


def l_tabs(c, o, y=30, colour=None, n=5, edge=None):
    n = int(n)
    for k in range(n):
        x = 256 / n * (k + 0.5)
        sd = c.box(x - 128 / n + 0.6, -9, x + 128 / n - 0.6, float(y), 4)
        o.tail(c, sd, colour or o.cloth)
        if edge:
            c.patch(np.abs(sd + 3.2) - 1.3, edge, 0.8, 1.0)


def l_apron(c, o, colour=None, half=40, y=66):
    """One half of an apron on each leg, each with its own hem and edge: nothing spans the gap."""
    sd = c.box(64 - float(half), -9, 61.5, float(y), 4)
    c.patch(sd, colour or o.leather, 1.9, 2.4)
    c.stitch([(64 - float(half) + 3, 0), (64 - float(half) + 3, float(y) - 3), (58.5, float(y) - 3), (58.5, 0)], o.thread)


def l_panel(c, o, colour=None, half=30, y=80, border=None):
    """The hanging end of a tabard, front and back."""
    y, half = float(y), float(half)
    for a, b in ((64 - half, 61.5), (130.5, 128 + half)):
        sd = c.box(a, -9, b, y, 2)
        o.tail(c, sd, colour or o.trim)
        if border:
            c.patch(np.abs(sd + 3.4) - 1.6, border, 0.9, 1.1)


def l_knees(c, o, colour=None, style="box"):
    sd = np.maximum(c.disc(ARM_F, KNEE + 1, 27, 20), np.abs(c.dx(ARM_F)) - 24) if style == "box" else c.poly([(ARM_F - 18, 42), (ARM_F + 18, 42), (ARM_F + 18, 62), (ARM_F, 76), (ARM_F - 18, 62)])
    c.patch(sd, colour or o.leather, 1.7, 2.6)
    c.patch(np.abs(sd + 3.0) - 0.6, tone(colour or o.leather, 1.5), 0.6, 0.6, print_=0.9)
    c.wear(ARM_F, KNEE + 1, 13, 9, tone(colour or o.leather, 1.5), 0.45)


def l_wraps(c, o, colour="#B0A07C", y0=72, y1=112):
    o.wraps(c, float(y0), float(y1), colour)


def l_cross(c, o, colour=None, y0=66, y1=112, over=None):
    y0, y1 = float(y0), float(y1)
    if over:
        c.dye(solid(c.band(y0, y1)), over, 0)
        c.H += solid(c.band(y0, y1)) * 0.7 * c.noise(9, 5)
    for y in np.arange(y0 - 8, y1 + 1, 15.0):
        for s in (-1, 1):
            z = np.abs(((c.X / 64 * s) % 1) - 0.5) * 2
            line = np.abs(c.Y - y - 15 * z) * 0.9 - 1.7
            c.patch(np.maximum(line, c.band(y0, y1)), colour or o.leather, 1.5, 1.5)
    c.patch(c.band(y0 - 3, y0 + 3), colour or o.leather, 1.6, 1.8)


def l_stockings(c, o, colour="#D8CFB8", y=62, stripe=None, pitch=9):
    low = solid(np.maximum(float(y) - c.Y, c.Y - ANKLE))
    c.dye(low, colour, 0)
    c.H = c.H * (1 - 0.5 * low) + low * 0.35 * np.abs(np.sin(c.X * np.pi / 3.0))
    if stripe:
        c.dye(low * _line((c.Y % float(pitch)) - float(pitch) / 2, float(pitch) / 4), stripe)
    c.patch(c.band(float(y) - 4, float(y) + 1), o.trim, 1.5, 1.7)


def l_boots(c, o, colour=None, y=70, style="plain", fold=None):
    y, colour = float(y), colour or o.leather
    c.patch(y - c.Y, colour, 2.0, 2.4)
    low = solid(y - c.Y)
    c.H += low * (0.5 * c.noise(26, 5) + 0.14 * c.noise(1.4))
    c.groove(np.where(c.Y > 116, np.abs(c.Y - 124.0), 9), 0.8, 1.0)
    if fold:
        c.patch(c.band(y - 3, y + 11), fold, 2.2, 3)
    if style == "laced":
        c.patch(c.box(ARM_F - 8, y + 4, ARM_F + 8, 112, 2), tone(colour, 0.7), 0.6, 1.2)
        for q in np.arange(y + 7, 106, 8.0):
            c.cord([(ARM_F - 8, q), (ARM_F + 8, q + 6)], 0.9, o.thread, 0)
            c.cord([(ARM_F + 8, q), (ARM_F - 8, q + 6)], 0.9, o.thread, 0)
    if style == "buckled":
        for q in np.linspace(y + 14, 106, 3):
            c.patch(c.band(q - 2.8, q + 2.8), tone(colour, 0.72), 1.4, 1.5)
            c.patch(np.abs(c.box(ARM_OUT - 5, q - 4, ARM_OUT + 5, q + 4, 1)) - 1.0, o.metal, 1.2, 1.0, 0.6)
    if style == "buttoned":
        for q in np.arange(y + 8, 110, 9.0):
            c.button(ARM_OUT, q, 1.8, o.metal)


def l_bare(c, o, y0=60, y1=112):
    c.patch(np.abs(c.Y - float(y0) + 2) - 2.4, o.trim, 1.3, 1.6)
    c.cut(c.band(float(y0), float(y1)))


def l_sandals(c, o, colour=None, y=112):
    """Straps up the shin over bare skin."""
    y = float(y)
    c.A = np.where(c.Y > 112, 0.0, c.A)
    keep = np.zeros(c.H.shape)
    for q in np.arange(y - 6, 122, 13.0):
        for s in (-1, 1):
            z = np.abs(((c.X / 128 * s + 0.0) % 1) - 0.5) * 2
            keep = np.maximum(keep, solid(np.abs(c.Y - q - 13 * z) - 1.7) * (c.Y > y - 4))
    keep = np.maximum(keep, solid(121 - c.Y))
    c.A = np.maximum(c.A, keep)
    c.dye(keep, colour or o.leather, 0)
    c.H = c.H * (1 - keep) + 1.2 * keep


def l_clogs(c, o, colour="#B08A58"):
    c.patch(113 - c.Y, colour, 2.6, 4, 0.15)
    c.groove(np.where(c.Y > 114, np.abs(c.Y - 121 - 1.5 * c.noise(30, 9)), 9), 0.7, 0.5, 0.18)


def l_stripe(c, o, colour=None, wide=6):
    c.patch(np.abs(c.dx(ARM_OUT)) - float(wide) / 2, colour or o.trim, 1.0, 1.3)


def l_turnup(c, o, y=100, colour=None):
    y = float(y)
    c.patch(c.band(y - 9, y), colour or tone(o.second, 1.25), 2.0, 3)
    c.cut(c.band(y, 112))


def l_patches(c, o, one=None, two=None):
    for x, y, a, b, col in ((ARM_F + 4, 54, 13, 11, one), (ARM_B - 6, 34, 12, 10, two), (ARM_OUT, 84, 10, 11, one)):
        pts = [(x - a, y - b + 2), (x + a, y - b), (x + a - 2, y + b), (x - a, y + b)]
        c.patch(c.poly(pts), col or o.trim, 1.2, 1.4)
        c.stitch([(x + (p - x) * 0.8, y + (q - y) * 0.8) for p, q in pts + pts[:1]], o.thread, 3.6, 2.2)


def l_half(c, o, colour):
    c.dye(np.ones(c.H.shape), colour)


def l_border(c, o, colour=None, y=100, wide=7, mark="zig", second=None):
    c.patch(c.band(float(y) - float(wide) / 2, float(y) + float(wide) / 2), colour or o.trim, 1.0, 1.5)
    trim_marks(c, float(y), float(wide), mark, second or o.thread)


def l_emblem(c, o, name, colour=None, y=40, r=11, x=ARM_F):
    emblem(c, name, float(x), y, r, colour or o.metal)


def l_fringe(c, o, colour=None, y=30, long=14):
    fringe(c, colour or o.trim, float(y), float(long))


def l_fur(c, o, colour="#CFC6B2", y=72):
    sd = np.abs(c.Y - float(y)) - 7 - 2.2 * c.noise(4, 30)
    c.patch(sd, colour, 2.4, 4)
    c.H += solid(sd) * c.noise(2.0, 7)


def l_stars(c, o, colour="#D8DCE8", n=30):
    stars(c, colour, n)


def l_smoky(c, o, colour="#8E8480"):
    smoke(c, colour)


def l_curls(c, o, colour="#8E8480"):
    curls(c, colour, ((ARM_OUT, 46, 10, 1), (ARM_B + 8, 62, 7, -1)))


def l_tide(c, o, colour=None, y=84, rows=3):
    tide(c, colour or o.trim, y, rows)


def l_mends(c, o, colour=None):
    mend(c, [[(ARM_F + 10, 14), (ARM_F - 8, 44)], [(ARM_B - 8, 22), (ARM_B + 10, 60)]], colour or o.thread)


def l_dust(c, o, colour, amount=0.5):
    dust(c, colour, amount, 20, 100)


def l_prints(c, o, colour="#F4EAD0"):
    """Small paired footprints up the outer side."""
    for k in range(5):
        x, y = ARM_OUT + (6 if k % 2 else -6), 12 + 12.5 * k
        for a, b, p, q in ((-3.4, -3, 1.6, 3.4), (3.4, -3, 1.6, 3.4), (-1.8, 4, 1.3, 1.8), (1.8, 4, 1.3, 1.8)):
            c.dye(solid(c.disc(x + a, y + b, p, q)) * 0.9, colour)


def l_fins(c, o, colour=None):
    s_fins(c, o, colour)


def l_scaletop(c, o, colour=None, y=44):
    s_scaletop(c, o, colour, y)


def l_veins(c, o, colour="#7EC48A"):
    veins(c, colour, 5, 74)


def l_bigstitch(c, o, colour=None):
    bigstitch(c, [[(ARM_F - 14, 8), (ARM_F + 12, 60)], [(ARM_B + 10, 20), (ARM_B - 12, 66)], [(ARM_OUT, 14), (ARM_OUT + 6, 70)]], colour or o.thread)


def l_flameskirt(c, o, colour, one, two, y=96):
    """A long shift with fire sewn round its hem."""
    l_skirt(c, o, y, "plain", colour)
    sewn_flames(c, one, two, float(y) - 3, 34)


def l_cuffed(c, o, colour=None, y=100):
    c.patch(c.band(float(y) - 4, float(y) + 3), colour or o.trim, 1.6, 1.8)


def l_fringeside(c, o, colour=None):
    """A fringe down the outer seam."""
    t = (c.Y / 5.3) % 1
    long = 15 + 2.5 * np.sin(np.floor(c.Y / 5.3) * 5.1)
    sd = np.maximum(np.maximum(np.abs(t - 0.5) * 5.3 - 1.6, c.dx(ARM_OUT) - 1), -c.dx(ARM_OUT) - long)
    c.patch(np.maximum(sd, c.Y - 80), colour or o.trim, 1.4, 1.2)
    c.seam([(ARM_OUT + 2, 0), (ARM_OUT + 2, 82)], o.thread)


LEG = {k[2:]: v for k, v in list(globals().items()) if k.startswith("l_")}
NO_SHOE = ("boots", "sandals", "clogs")


LAST = ("flameskirt", "skirt", "pleats", "tabs", "apron", "panel", "fringe")                 # what hangs over the legs
OVER = ("stars", "smoky", "curls", "tide", "mends", "dust")                                                          # drawn on whatever is on top


GATHERS = ((9, 2.6, 1.0), (27, 3.4, 1.3), (47, 2.8, 1.1))                          # skirt folds at the waist: distance from the body's middle line, width, height


def run(table, pieces, c, o):
    """Lays the pieces on in the order they are written: "name:arg:arg", an empty arg keeps the default."""
    for piece in pieces:
        name, *args = piece.split(":")
        fn = table[name]
        names = fn.__code__.co_varnames[2:fn.__code__.co_argcount] if table is not PATTERNS else fn.__code__.co_varnames[1:fn.__code__.co_argcount]
        given = {k: v for k, v in zip(names, args) if v != ""}
        fn(c, o, **given) if table is not PATTERNS else fn(c, **given)


class Outfit(Design):
    """One outfit. Keys: colours cloth, second (legs), trim, thread, leather, metal; fabric, fabric2 (legs), pattern, pattern2 (lists);
    neck = "stand" | "round:half:deep" | "vee:half:deep" | "square:half:deep" | "boat:half:deep" | "low:deep" (collar = its edge colour, collar_h = height of a standing one);
    torso, sleeve, left (left sleeve, when it differs), leg = lists of pieces; hem = colour of the shirt's foot or None; folds."""

    def __init__(self, spec, seed=1):
        base = dict(cloth="#8A7A5A", second="#5C5040", trim="#5A4636", thread="#D8C8A0", leather="#5C4030", metal="#C0A060", fabric="linen", fabric2="linen", pattern=(), pattern2=(), neck="round:20:16", collar=None, collar_h=9,
                    torso=(), sleeve=("cuff",), left=None, legs=(), hem="", folds=0.9)
        unknown = set(spec) - set(base) - {"name", "group", "text"}
        assert not unknown, unknown
        for k, v in {**base, **spec}.items():
            setattr(self, "leg_pieces" if k == "legs" else k + "_" if k in ("torso", "sleeve", "collar", "hem", "neck", "left") else k, v)
        self.seed = seed
        kind = self.neck_.split(":")
        self.cut_ = kind[0], *(float(k) for k in kind[1:])
        if self.cut_[0] in ("round", "vee", "square", "boat"):
            self.open = (min(46.0, self.cut_[1] + 10), 26.0)
        elif self.cut_[0] == "low":
            self.open = (90.0, 60.0)

    def stuff(self, c, leg=False):
        FABRICS[self.fabric2 if leg else self.fabric](c)
        run(PATTERNS, self.pattern2 if leg else self.pattern, c, self)
        return c

    def tail(self, c, sd, colour=None, thick=2.0):
        """A skirt piece cut from the shirt's own cloth, pattern and all, casting its shade below."""
        colour = colour or self.cloth
        c.C *= (1 - 0.45 * smooth(9, 0, sd) * (sd > 0))[..., None]
        c.patch(sd, colour, thick, 2.6, print_=0.0)
        cloth = self.new(256, colour=colour, k=6)
        FABRICS[self.fabric](cloth)
        if colour.lower() == self.cloth.lower():
            run(PATTERNS, self.pattern, cloth, self)
        m, inside = smooth(0, -1.5, sd), smooth(-0.6, -3.0, sd)[..., None]
        c.H += m * cloth.H
        c.C = c.C * (1 - inside) + cloth.C * inside
        self.cover = np.maximum(self.cover, inside)
        return c

    def hanging(self):
        """The colour of the skirt that goes on from the shirt below the belt, or None."""
        for p in self.leg_pieces:
            name, *a = p.split(":")
            at = {"skirt": 2, "pleats": 1, "flameskirt": 0}.get(name)
            if at is not None:
                return (a[at] if len(a) > at and a[at] else self.cloth)
        return None

    def waistline(self):
        """Where the belt, sash, rope or corset ends: below it the skirt's cloth begins."""
        for p in self.torso_:
            name, *a = p.lstrip("+").split(":")
            if name in ("belt", "sash", "rope"):
                return float(a[1]) if len(a) > 1 and a[1] else {"belt": 98.0, "sash": 94.0, "rope": 98.0}[name]
            if name == "corset":
                return (float(a[2]) if len(a) > 2 and a[2] else 106.0) - 3
        return None

    def gathers(self, c, xs, keep):
        """The same folds on the shirt's foot and on the skirt's top, so the two sheets read as one cloth at the waist."""
        for x, wide, high in xs:
            d = c.dx(x)
            c.H += high * max(0.5, self.folds) * np.exp(-(d / wide) ** 2) * keep

    def body(self, c):
        self.stuff(c)
        if not self.folds:
            return c
        if self.hanging() is None:
            return c.folds(self.folds)
        flat = c.H.copy()
        c.folds(self.folds)
        c.H = flat + (c.H - flat) * smooth(122, 100, c.Y)                          # loose folds end above the waist; the gathers carry on
        self.gathers(c, [(m + s * u, w, h) for m in (FRONT, BACK) for s in (-1, 1) for u, w, h in GATHERS], smooth(96, 114, c.Y))
        return c

    def torso(self):
        c = self.new(384, k=1)
        self.body(c)
        low, waist = self.hanging(), self.waistline()
        if low is None:
            c.soil(84, 128, 0.22)
        elif low.lower() != self.cloth.lower() and waist:
            c.dye(smooth(waist - 1, waist + 1, c.Y), low, 0)
        if self.hem_ is not None:
            c.patch(c.band(121, 134), self.hem_ or self.trim, 1.3, 2)
        run(TORSO, [p for p in self.torso_ if not p.startswith("+")], c, self)
        self.opening(c)
        run(TORSO, [p[1:] for p in self.torso_ if p.startswith("+")], c, self)  # what lies over the neckline
        return c

    def opening(self, c):
        kind, *k = self.cut_
        edge = self.collar_ or self.trim
        if kind == "stand":
            c.patch(c.band(-4, float(self.collar_h)), edge, 1.7, 2.2)
            c.stitch([(0.1, self.collar_h - 2.2), (383.9, self.collar_h - 2.2)], self.thread)
            return
        if kind == "low":                                                          # bare shoulders: the shirt starts below them
            sd = around(c, k[0], -3) - c.Y
            c.patch(np.abs(sd) - 2.6, edge, 1.4, 1.8)
            c.cut(-sd - 0.4)
            return
        for x, deep in ((FRONT, k[1]), (BACK, 5)):
            half = k[0]
            sd = {"round": lambda: c.disc(x, 0, half, deep), "vee": lambda: c.poly([(x - half, -9), (x + half, -9), (x, deep)]) if x == FRONT else c.disc(x, 0, half, deep),
                  "square": lambda: c.box(x - half, -20, x + half, deep, 2), "boat": lambda: c.disc(x, 0, half, deep)}[kind]()
            near = np.abs(c.dx(x)) < 90
            sd = np.where(near, sd, 9.0)
            c.patch(np.abs(sd - 1.4) - 2.4, edge, 1.3, 1.7)
            c.cut(sd - 0.2)

    def neck(self):
        c = self.stuff(self.new(128, 64, None, 2, False))
        for p in (*self.torso_,):                                                  # what covers the shoulders goes on over their top
            name, *a = p.lstrip("+").split(":")
            if name in ("yoke", "shawl", "capelet", "furcollar", "vest", "waistcoat", "mailneck"):
                over = a[0] if a and a[0].startswith("#") else {"yoke": self.leather, "vest": self.leather, "waistcoat": self.leather, "furcollar": "#CFC6B2", "mailneck": "#6E747C"}.get(name, self.trim)
                keep = c.H * 0.6
                c.dye(np.ones(c.H.shape), over, 0)
                c.H = keep + (1.0 * c.noise(2, 4) if name == "furcollar" else 0)
        for s in (-1, 1):
            c.seam([(64 + s * 44, 32), (64 + s * 64, 32)], self.thread)
        for p in self.torso_:
            name, *a = p.lstrip("+").split(":")
            if name in ("apron", "bib", "braces", "stole"):
                for s in (-1, 1):
                    c.patch(np.abs(c.X - 64 - s * (22 if name == "stole" else 27)) - (8.5 if name == "stole" else 3.8), (a[0] if a and a[0] else {"apron": self.leather, "bib": self.second, "braces": self.leather, "stole": self.trim}[name]), 1.5, 1.7)
        if self.cut_[0] == "low":
            c.A[:] = 0
            return c
        if self.open:
            hole = np.minimum(c.disc(64, 32, *self.open), np.maximum(np.abs(c.X - 64) - self.open[0] * 0.86, 32 - c.Y))
            c.patch(np.abs(hole) - 2.2, self.collar_ or self.trim, 1.3, 1.8)
            return c.cut(hole)
        c.patch(c.disc(64, 32, 45, 36), self.collar_ or self.trim, 1.8, 3)
        c.patch(c.disc(64, 32, 37, 29), self.dark(self.collar_ or self.trim), 0.0, 1, print_=0.1, line=0)
        return c

    def cap(self, pieces=None):
        c = self.stuff(self.new(64, 64, None, 3, False))
        for p in self.sleeve_ if pieces is None else pieces:
            name, *a = p.split(":")
            if name == "cap":
                c.dye(np.ones(c.H.shape), a[0] if a and a[0] else self.trim, 0)
            if name == "none" or self.cut_[0] == "low":
                c.A[:] = 0
        if self.cut_[0] == "low":
            c.A[:] = 0
        c.seam([(32, 0), (32, 64)], self.thread)
        return c

    def sleeve(self, pieces=None):
        c = self.new(256, k=4)
        self.stuff(c).folds(self.folds, 8, 40)
        c.creases(55, 9, 1.1)
        if self.cut_[0] == "low":
            c.patch(np.abs(c.Y - 20) - 2.6, self.collar_ or self.trim, 1.4, 1.8)
            c.cut(c.Y - 18)
        run(SLEEVE, self.sleeve_ if pieces is None else pieces, c, self)
        return c

    def left_sleeve(self):
        return self.sleeve(self.left_)

    def left_cap(self):
        return self.cap(self.left_)

    def leg(self):
        c = self.new(256, colour=self.second, k=5)
        self.stuff(c, True).folds(self.folds, 8, 50)
        c.creases(KNEE, 9, 1.1)
        c.seam([(ARM_OUT, 0), (ARM_OUT, 128)], self.thread)
        c.soil(70, 118, 0.25)
        tails = [p for p in self.leg_pieces if p.split(":")[0] in LAST + (OVER if any(q.startswith("skirt") for q in self.leg_pieces) else ())]
        rest = [p for p in self.leg_pieces if p not in tails]
        if not any(p.split(":")[0] in NO_SHOE for p in rest):
            self.shoe(c)
        run(LEG, rest, c, self)
        self.cover = np.zeros(c.C.shape[:2] + (1,))
        long = max([float((p.split(":") + ["0"])[1] or 40) for p in tails if p.split(":")[0] in ("skirt", "pleats")] + [96.0 for p in tails if p.startswith("flameskirt")] or [0])
        c.part(1.0 if long < 60 else 0.2)                                          # under a long skirt the legs are one shape
        run(LEG, tails, c, self)
        if self.hanging() is not None:
            self.gathers(c, [(x, w, h) for u, w, h in GATHERS for x in (64 - u, 128 + u)], smooth(min(long, 70.0), 14, c.Y))
        if not tails:
            return c
        whole = c.C.copy()
        c.part(0.55 if long < 60 else 0.35)
        c.C = whole * self.cover + c.C * (1 - self.cover)                          # one cloth over both legs: the shadow between them starts below its hem
        u = np.where(c.X < 64, c.X / 32 - 1, np.where((c.X > 128) & (c.X < 192), 5 - c.X / 32, 0))  # and the cloth does not turn away at the middle,
        c.C *= 1 + self.cover * (1.07 / (1.07 - 0.30 * np.clip(u, 0, 1) ** 2.4) - 1)[..., None]     # so undo the limb's rounding there (Cloth.light)
        return c

    def shoe(self, c):
        c.patch(c.band(ANKLE, 140), self.leather, 1.6, 2)
        c.groove(np.abs(c.Y - 124.5), 0.8, 0.9)
        return c.stitch([(0.1, ANKLE + 2.4), (255.9, ANKLE + 2.4)], self.thread)
