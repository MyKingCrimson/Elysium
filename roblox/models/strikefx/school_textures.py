"""Textures of the school strikes (StrikeData.Assets, the entries from StrikeCut on): white masks on transparency, tinted in
the game by Theme.Strike. No blood colour, no wound, no body anywhere: blood_strike_splash is a white strand mask.
Usage: python3 roblox/models/strikefx/school_textures.py      -> out/schools/*.png and out/schools/sheet.jpg (for review)
Beam images: Roblox's documentation does not say which image axis runs along a beam, so LENGTH_AXIS picks it. Check once in
Studio with strike_cut.png (the bright side must lie on the blade's edge); if it is turned, change it and run again."""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out', 'schools')
os.makedirs(OUT, exist_ok=True)
LENGTH_AXIS = 'y'
rng = np.random.default_rng(22)

def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def noise(x, y, seed, px=0, py=0):
    """Smooth value noise at (x, y); px/py = period in cells (0 = none), so a strip can repeat along its length."""
    g = np.random.default_rng(seed).random((64, 64))
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    def at(i, j):
        return g[(j % py if py else j) % 64, (i % px if px else i) % 64]
    return (at(xi, yi) * (1 - fx) + at(xi + 1, yi) * fx) * (1 - fy) + (at(xi, yi + 1) * (1 - fx) + at(xi + 1, yi + 1) * fx) * fy

def fbm(x, y, seed, px=0, py=0, octaves=4):
    total, amp, k = 0, .5, 1
    for o in range(octaves):
        total = total + amp * noise(x * k, y * k, seed + o, px * k, py * k)
        amp *= .5; k *= 2
    return total / (1 - .5 ** octaves)

def grid(w, h):
    x, y = np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h)
    return x, y

def save(name, alpha, value=None, beam=False):
    a = np.clip(alpha, 0, 1)
    v = np.ones_like(a) if value is None else np.clip(value, 0, 1)
    if beam and LENGTH_AXIS == 'x':
        a, v = a.T, v.T
    g = (v * 255).astype(np.uint8)
    im = Image.fromarray(np.dstack([g, g, g, (a * 255).astype(np.uint8)]), 'RGBA')
    im.save(os.path.join(OUT, name + '.png'))
    return im

images = []
def add(name, *args, **kw): images.append((name, save(name, *args, **kw)))

# Beams: u runs across the band (1 = the blade's edge), v along it, repeating where one image follows another.
u, v = grid(256, 256)
streak = .72 + .28 * fbm(u * 9, v * 0 + 3.5, 1)
add('strike_cut', (u ** 1.7) * streak * (1 - sm(.97, 1, u)), beam=True)

x = np.abs(grid(64, 64)[0] * 2 - 1)
add('storm_strike_bolt', np.clip((1 - sm(.06, .2, x)) + .5 * np.exp(-x * x * 3.5) * (1 - sm(.6, 1, x)), 0, 1), beam=True)
x = np.abs(grid(128, 64)[0] * 2 - 1)
add('holy_strike_shaft', np.exp(-x * x * 3) * (1 - sm(.5, 1, x)), beam=True)

u, v = grid(256, 512)
rag = fbm(u * 0 + 1.5, v * 8, 5, py=8)
rag2 = fbm(u * 0 + 2.5, v * 8, 9, py=8)
edge = sm(.02 + .16 * rag, .1 + .2 * rag, u) * (1 - sm(.88 - .2 * rag2, .97 - .14 * rag2, u))
lines = sm(.5, .72, fbm(u * 7, v * 4, 14, py=4))
hole = sm(.68, .78, fbm(u * 5 + 3, v * 4, 23, py=4))
add('sea_strike_water', edge * (.86 - .55 * hole), .72 + .28 * np.maximum(lines, sm(.6, .95, np.abs(u * 2 - 1))), beam=True)

# one strand of liquid: thick, wavering width, clean edge (a flat mask: colour and glow are two beams in the game)
u, v = grid(128, 512)
wide = .62 + .3 * fbm(u * 0 + .5, v * 5, 31, py=5)
d = np.abs(u * 2 - 1 - .18 * (fbm(u * 0 + 1.5, v * 3, 37, py=3) - .5))
add('blood_strike_splash', 1 - sm(wide - .1, wide, d), .8 + .2 * np.exp(-((u - .36) / .07) ** 2), beam=True)

# Particles
x, y = grid(64, 64); r = np.hypot(x * 2 - 1, y * 2 - 1)
add('strike_glow', np.exp(-r * r * 4.5) * (1 - sm(.7, 1, r)))

x, y = grid(128, 256); up = 1 - y
wd = np.sin(np.pi * np.clip(up, 0, 1) ** .55) ** .8 * (.6 + .5 * fbm(x * 0 + .5, y * 6, 41)) + .02 # round foot, thin torn tip
add('sea_strike_drop', (1 - sm(wd - .22, wd, np.abs(x * 2 - 1))) * sm(0, .04, up) * (1 - sm(.93, 1, up)), .8 + .2 * sm(.4, .8, up))

x, y = grid(512, 512); qx, qy = x * 2 - 1, y * 2 - 1
r = np.hypot(qx, qy) + (fbm(x * 5, y * 5, 51) - .5) * .45
web = fbm(x * 9, y * 9, 57, octaves=3)
cells = sm(.035, .0, np.abs(web - .5)) + .8 * sm(.03, 0, np.abs(fbm(x * 15 + 4, y * 15, 61, octaves=3) - .5))
rim = sm(.5, .72, r) * (1 - sm(.8, .92, r))
add('sea_strike_foam', np.clip(np.maximum(rim * sm(.4, .55, fbm(x * 12, y * 12, 67)), cells * (1 - sm(.6, .85, r))), 0, 1))

# 4x4 flipbook: one tongue of flame that climbs, tears and dies from its foot up
S, sheet, val = 256, np.zeros((1024, 1024)), np.ones((1024, 1024))
for f in range(16):
    L = f / 15
    x, y = grid(S, S); q = 1 - y
    x2 = x + (fbm(x * 2 + 9, q * 2 - L * 1.6 + 8, 71) - .5) * .55 * q
    n = fbm(x2 * 4.5 + 3, q * 3.2 - L * 3 + 12, 73); n2 = fbm(x2 * 9, q * 6 - L * 4 + 20, 79)
    shape = np.clip(1 - np.abs(x2 - .5) * 2.3, 0, 1) ** .7 * sm(0, .15, q)
    I = shape * (1.3 - q * .75) * 1.35 - (n * .8 + n2 * .35) * (.25 + q * .95) - L * .45 - (1 - q) * L * .55
    a = sm(0, .28, I) * (1 - sm(.44, .5, np.abs(x - .5))) * (1 - sm(.93, 1, q)) * sm(0, .3 + .2 * L, q + .12 * (np.abs(x - .5) * -2.5 + .6))
    j, i = divmod(f, 4)
    sheet[j * S:(j + 1) * S, i * S:(i + 1) * S] = a
    val[j * S:(j + 1) * S, i * S:(i + 1) * S] = .7 + .3 * sm(.1, .7, I)
add('fire_strike_flame', sheet, val)

# review sheet: every mask over dark grey, at the same height
H, tiles = 256, []
for name, im in images:
    w = max(1, round(im.width * H / im.height))
    bg = Image.new('RGB', (w, H), (58, 56, 54)); im = im.resize((w, H)); bg.paste(im, (0, 0), im); tiles.append(bg)
W = sum(t.width + 8 for t in tiles)
out = Image.new('RGB', (W, H), (20, 18, 16)); at = 0
for t in tiles: out.paste(t, (at, 0)); at += t.width + 8
out.save(os.path.join(OUT, 'sheet.jpg'), quality=92)
print(', '.join(n for n, _ in images))
