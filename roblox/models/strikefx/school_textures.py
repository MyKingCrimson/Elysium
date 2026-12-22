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

# one strand of liquid: width varies about 1:3 along it, holes where it thins, side threads that leave and rejoin
u, v = grid(256, 1024)
TAU = 2 * np.pi
mid = .5 + .07 * np.sin(TAU * v + .6) + .04 * np.sin(TAU * 3 * v + 2)
half = .19 + .085 * np.sin(TAU * 2 * v + 1.1) + .035 * np.sin(TAU * 5 * v) + .035 * (fbm(u * 0 + 1.5, v * 12, 31, py=12) - .5)
body = 1 - sm(half - .014, half + .008, np.abs(u - mid + .025 * (fbm(u * 3, v * 9, 33, py=9) - .5)))
for hv, hu, ru, rv in ((.12, -.03, .06, .05), (.38, .04, .045, .035), (.63, -.02, .065, .055), (.86, .03, .04, .03)):
    dv = np.abs(v - hv); dv = np.minimum(dv, 1 - dv)
    r = np.hypot((u - mid - hu) / ru, dv / rv) + (fbm(u * 6, v * 24, 35, py=24) - .5) * .7
    body *= sm(.75, 1, r)
for tv, side, reach, length in ((.05, 1, .17, .11), (.3, -1, .18, .13), (.52, 1, .2, .12), (.74, -1, .16, .1), (.93, 1, .13, .08)):
    dv = (v - tv + .5) % 1 - .5; k = np.clip(np.abs(dv) / length, 0, 1)
    path = mid + side * (half * .8 + reach * (1 - k * k) * .75)
    w = .012 + .012 * (1 - k)
    body = np.maximum(body, (1 - sm(w - .006, w + .006, np.abs(u - path))) * (1 - sm(.9, 1, k)))
add('blood_strike_splash', body, .8 + .2 * np.exp(-((u - mid + half * .4) / .03) ** 2), beam=True)

# foam card, twice as long as wide: a torn rim at the front only, a few threads behind it, the rest empty (the dark film shows there)
u, v = grid(256, 512); qx, qy = u * 2 - 1, 1 - v * 2 # qy = 1 at the front
r = np.hypot(qx, qy) + (fbm(u * 4, v * 8, 51) - .5) * .55
rim = sm(.66, .78, r) * (1 - sm(.8, .9, r)) * sm(.1, .65, qy) * sm(.4, .54, fbm(u * 11, v * 22, 67))
f = fbm(u * 3, v * 11, 88, octaves=3)
thread = sm(.03, .008, np.abs(f - .5)) * (1 - sm(.6, .8, r)) * sm(-.8, 0, qy) * sm(.4, .52, fbm(u * 5 + 5, v * 9, 91))
add('sea_strike_foam', np.maximum(rim, thread * .8), beam=True)

# Particles
x, y = grid(64, 64); r = np.hypot(x * 2 - 1, y * 2 - 1)
add('strike_glow', np.exp(-r * r * 4.5) * (1 - sm(.7, 1, r)))

x, y = grid(128, 256); up = 1 - y
lean = x * 2 - 1 - .12 * np.sin(up * 4)
t = np.clip((up - .03) / .94, 0, 1)
wd = 1.5 * np.sqrt(t) * (1 - t) ** 1.35 * .78 # round foot, thin tip, one smooth outline
add('sea_strike_drop', (1 - sm(wd - .09, wd + .001, np.abs(lean))) * (wd > .002), .8 + .2 * sm(.4, .8, up))

# 4x4 flipbook of one flame: it leans, splits in two or three tips and tears off from below. The lower 40% fades to nothing, so
# neighbours along the cut melt together and none stands on a foot.
S, sheet, val = 256, np.zeros((1024, 1024)), np.ones((1024, 1024))
x0, y0 = grid(S, S)
area = []
for f in range(16):
    # the last frames are frame 12 shrinking and thinning: a flame must not flare up again as it dies
    L, small = min(f, 11) / 15, 1 - .17 * max(0, f - 11)
    x, q = .5 + (x0 - .5) / small, .36 + (1 - y0 - .36) / small
    split = sm(.15, .5, L) # one tongue becomes two that lean apart
    wob = (fbm(x * 2.5 + 9, q * 3 - L * 4 + 8, 71) - .5) * (.1 + .5 * q)
    n = fbm(x * 5 + 3, q * 4 - L * 5 + 12, 73); n2 = fbm(x * 11, q * 8 - L * 8 + 20, 79)
    I = np.zeros_like(x) - 1
    #        lean at the tip             height                       half width at the foot
    for way, lean, tall, wide in ((-1, .2 * np.sin(L * 4 + 2.4), .96 - .22 * L ** 2, .27 - .1 * L),
                                  (1, .05 + .2 * split, .55 + .3 * np.sin(np.pi * min(1, L * 1.25)) - .25 * L, .2 - .07 * L),
                                  (-1, -.24 * split, .42 + .22 * np.sin(np.pi * L), .17 - .06 * L)):
        t = np.clip(q / tall, 0, 1)
        reach = wide * (1 - t ** 1.25) * (1 + .35 * np.sin(np.pi * t)) # belly low, long thin tip
        centre = .5 + lean * t ** 1.7 + way * .05 * split + wob
        I = np.maximum(I, (reach - np.abs(x - centre)) / .13)
    I = I - np.maximum(0, n - .42) * (.6 + 2.6 * L) * (.5 + q) - np.maximum(0, n2 - .5) * (.5 + 1.2 * L)
    foot = sm(.04 + .22 * L, .42 + .18 * L, q + .16 * (n - .5))
    a = sm(0, .55, I - .9 * (1 - small)) * foot * (1 - sm(.44, .5, np.abs(x - .5))) * (1 - sm(.92, 1, q)) * (q > 0)
    area.append(float(a.sum()))
    j, i = divmod(f, 4)
    sheet[j * S:(j + 1) * S, i * S:(i + 1) * S] = a
    val[j * S:(j + 1) * S, i * S:(i + 1) * S] = .7 + .3 * sm(.1, .7, I)
assert all(b < a for a, b in zip(area[11:], area[12:])), 'the flame grows again at its end: %s' % area[11:]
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

# seam check: three copies of each tiling strip in a row, along their length
H = 1536; strips = []
for name, im in images:
    if name in ('sea_strike_water', 'blood_strike_splash'):
        if LENGTH_AXIS == 'x': im = im.transpose(Image.ROTATE_90)
        im = im.resize((im.width * H // 3 // im.height, H // 3)); bg = Image.new('RGB', (im.width, H), (58, 56, 54))
        for k in range(3): bg.paste(im, (0, k * H // 3), im)
        strips.append(bg.transpose(Image.ROTATE_90))
out = Image.new('RGB', (H, sum(t.height + 8 for t in strips)), (20, 18, 16)); at = 0
for t in strips: out.paste(t, (0, at)); at += t.height + 8
out.save(os.path.join(OUT, 'seams.jpg'), quality=92)
print(', '.join(n for n, _ in images))
