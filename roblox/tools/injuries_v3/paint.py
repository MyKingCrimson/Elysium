"""Bruises, swellings, grazes and dents, third version: soft washes of ink with fine stipple, no red, no open skin.
python3 paint.py OUTDIR      writes one 256 px drawing per name, InjurySheet9.png and 10, and cells.lua (the lines for SpellData.Fx.Mend.Better)
Each drawing fills its cell; `zoom` in cells.lua says how large that cell is beside the 256 px the injuries_v2 drawings were laid out in, so sizes stay."""
import math, os, sys
import numpy as np
from PIL import Image

S, N = 4, 1024                     # painted at 4 px per old pixel, centre in the middle
OUT, MARGIN = 256, 7
CORE, PLUM, HAZE = (45, 35, 62), (92, 63, 104), (112, 90, 112)    # a fresh bruise from its heart outwards
OLIVE, OLIVE_DEEP = (112, 106, 70), (92, 80, 78)                 # one on its way out
INK, PALE = (24, 20, 26), (226, 218, 222)
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
X, Y = (xx - N / 2) / S, (yy - N / 2) / S
clip = lambda a: np.clip(a, 0, 1)
def step(a, lo, hi): t = clip((a - lo) / (hi - lo)); return t * t * (3 - 2 * t)

def noise(seed, scale, octaves=4):
    """Smooth value noise 0..1, features about `scale` old pixels wide."""
    rng = np.random.default_rng(seed); out, weight, total = np.zeros((N, N), np.float32), 1.0, 0.0
    for _ in range(octaves):
        cells = max(2, int(256 / scale) + 2); g = Image.fromarray(rng.random((cells + 3, cells + 3)).astype(np.float32))
        big = g.resize((int((cells + 3) * scale * S) + 1,) * 2, Image.BICUBIC); a = np.asarray(big)
        out += weight * a[scale_off(scale):scale_off(scale) + N, scale_off(scale):scale_off(scale) + N]; total += weight; weight *= .5; scale /= 2
        if scale < 1.5: break
    return clip((out / total - .5) * 1.7 + .5)
def scale_off(scale): return int(scale * S * .5)
def blur(a, sigma):
    r = max(1, int(sigma * S)); k = np.exp(-.5 * (np.arange(-3 * r, 3 * r + 1) / r) ** 2); k /= k.sum(); f = np.fft
    n = N + len(k); K = f.rfft(k, n)
    for ax in (0, 1): a = np.take(f.irfft(f.rfft(a, n, axis=ax) * (K[:, None] if ax == 0 else K[None]), n, axis=ax), range(3 * r, 3 * r + N), axis=ax)
    return a.astype(np.float32)

class Card:
    def __init__(c): c.rgb, c.a = np.zeros((N, N, 3), np.float32), np.zeros((N, N), np.float32)
    def paint(c, colour, alpha):
        alpha = clip(alpha).astype(np.float32); col = np.asarray(colour, np.float32) / 255
        whole = alpha + c.a * (1 - alpha); safe = np.maximum(whole, 1e-5)[..., None]
        c.rgb = (col * alpha[..., None] + c.rgb * (c.a * (1 - alpha))[..., None]) / safe; c.a = whole
    def reach(c): return np.maximum(np.abs(X), np.abs(Y))[c.a > .02].max()
    def save(c, path, half):
        px = int(half * S)
        m = slice(N // 2 - px, N // 2 + px); a = c.a[m, m]; rgb = np.concatenate([c.rgb[m, m] * a[..., None], a[..., None]], -1)
        small = np.stack([np.asarray(Image.fromarray(rgb[..., k]).resize((OUT, OUT), Image.LANCZOS)) for k in range(4)], -1)
        A = clip(small[..., 3:]); A[A < .008] = 0; mean = (c.rgb * c.a[..., None]).sum((0, 1)) / c.a.sum()
        col = np.where(A > .02, small[..., :3] / np.maximum(A, 1e-4), mean)      # clear ground keeps the drawing's colour: no dark fringe
        Image.fromarray((clip(np.concatenate([col, A], -1)) * 255 + .5).astype(np.uint8), 'RGBA').save(path)

def line(pts, width):
    """A pen stroke through pts (x, y, pressure 0..1)."""
    best = np.full((N, N), 9e9, np.float32); w = np.zeros((N, N), np.float32)
    x0, x1 = min(p[0] for p in pts) - 9, max(p[0] for p in pts) + 9; y0, y1 = min(p[1] for p in pts) - 9, max(p[1] for p in pts) + 9
    b = (slice(max(0, int((y0 + 128) * S)), min(N, int((y1 + 128) * S))), slice(max(0, int((x0 + 128) * S)), min(N, int((x1 + 128) * S)))); xs, ys = X[b], Y[b]; bb, ww = best[b], w[b]
    for (ax, ay, ap), (bx, by, bp) in zip(pts, pts[1:]):
        dx, dy = bx - ax, by - ay; t = clip(((xs - ax) * dx + (ys - ay) * dy) / max(dx * dx + dy * dy, 1e-6)); d = np.hypot(xs - ax - t * dx, ys - ay - t * dy); near = d < bb
        bb[near] = d[near]; ww[near] = (ap + (bp - ap) * t)[near]
    out = np.zeros((N, N), np.float32); out[b] = clip((ww * width / 2 - bb) * S * .5 + .5) * (ww > .02); return out
def bow(x0, y0, x1, y1, sag, n=14, wob=0, rng=None):
    pts = []
    for i in range(n + 1):
        t = i / n; nx, ny = -(y1 - y0), x1 - x0; l = math.hypot(nx, ny) or 1; o = sag * 4 * t * (1 - t) + (rng.normal() * wob if rng is not None and 0 < i < n else 0)
        pts.append((x0 + (x1 - x0) * t + nx / l * o, y0 + (y1 - y0) * t + ny / l * o, math.sin(math.pi * min(1, max(0, t * .96 + .02))) ** .6))
    return pts
def stipple(c, seed, density, count, small=.45, large=1.15, colour=CORE, alpha=.5):
    """Fine ink dots, thick where `density` is: broken vessels under the skin."""
    rng = np.random.default_rng(seed); mask = np.zeros((N, N), np.float32); p = np.where(density > .02, density, 0)[::4, ::4].ravel().astype(np.float64); p = p / p.sum(); m = N // 4
    for i in rng.choice(m * m, count, p=p):
        cx, cy, r = (i % m) * 4 + rng.random() * 4, (i // m) * 4 + rng.random() * 4, (small + (large - small) * rng.random() ** 2.5) * S
        x0, x1, y0, y1 = int(cx - r - 2), int(cx + r + 3), int(cy - r - 2), int(cy + r + 3)
        if x0 < 0 or y0 < 0 or x1 >= N or y1 >= N: continue
        d = np.hypot(xx[y0:y1, x0:x1] - cx, (yy[y0:y1, x0:x1] - cy) * (1 + .3 * rng.random())); mask[y0:y1, x0:x1] = np.maximum(mask[y0:y1, x0:x1], clip((r - d) * .5 + .5) * (.45 + .55 * rng.random()))
    c.paint(colour, mask * alpha)

def spread(seed, rx, ry, ragged=.5):
    """How deep the blood lies, 0..1: one irregular pool whose rim is pulled about, never circles stuck together."""
    wx, wy = (noise(seed + 1, 46) - .5) * 58 * ragged, (noise(seed + 2, 46) - .5) * 58 * ragged; fx, fy = (noise(seed + 3, 13) - .5) * 15 * ragged, (noise(seed + 4, 13) - .5) * 15 * ragged
    r = np.hypot((X + wx + fx) / rx, (Y + wy + fy) / ry); return clip(1 - r) * step(np.hypot(X / rx, Y / ry), 1.12, .62)
def wash(c, seed, f, stage, strength=1.0, dots=1100, heart=1.0):
    """Paints a pool: a wide haze, plum over it, blue-black in uneven clouds; later only olive with a brownish heart."""
    big, mid, fine = noise(seed + 5, 34), noise(seed + 6, 15), noise(seed + 7, 5); grain = .9 + .14 * (fine - .5)
    f = blur(f, 1.2); f = np.where(f > .004, f, 0); there = step(f, 0, .1)
    if stage == 0:
        c.paint(HAZE, step(f, .0, .42) * .46 * strength * grain)
        c.paint(PLUM, step(f + (big - .5) * .34 + (mid - .5) * .12, .16, .62) * .6 * strength * grain * there)
        c.paint(CORE, step(f + (big - .5) * .62 + (mid - .5) * .26, .38, .9) * .62 * strength * heart * grain * there)
        stipple(c, seed + 8, step(f, .1, .34) * (1 - .4 * step(f, .4, .8)) * (.04 + mid ** 3), int(dots * .5 * strength), .35, .85, alpha=.3)
    else:
        c.paint(OLIVE, step(f, .0, .36) * .34 * strength * grain)
        c.paint(OLIVE_DEEP, step(f + (big - .5) * .5, .28, .75) * .26 * strength * grain)
        stipple(c, seed + 8, step(f, .1, .4) * (.1 + mid ** 2), int(dots * .4 * strength), colour=OLIVE_DEEP, alpha=.3)
def dome(c, cx, cy, rx, ry, much):
    """Swelling, lit from above: a soft light high on it, a soft shade under it."""
    r = np.hypot((X - cx) / rx, (Y - cy) / ry); c.paint(INK, blur(step(r, 1.12, .82) * step(r, .55, .95) * step((Y - cy) / ry, -.1, .85), 1.6) * .55 * much)
    c.paint(PALE, blur(step(np.hypot((X - cx + rx * .12) / (rx * .5), (Y - cy + ry * .42) / (ry * .26)), 1, 0), 2.4) * .42 * much)

def bruise1(c, s): wash(c, 101, spread(101, 62, 42), s)
def bruise2(c, s): # struck by something round: paler in the middle
    f = spread(212, 58, 54); hole = step(np.hypot((X + 4 + (noise(9, 20) - .5) * 16) / 26, (Y - 2 + (noise(10, 20) - .5) * 16) / 21), 1.1, .1); wash(c, 212, f * (1 - .62 * hole), s)
def bruise3(c, s): wash(c, 330, np.maximum(spread(330, 40, 50), .8 * spread(338, 66, 26)), s)
def flank(c, s): # long, and sunk downwards as blood does
    f = np.maximum(spread(440, 96, 46, .75), .75 * spread(451, 70, 66, .9) * step(Y, -20, 30)); wash(c, 440, f, s, 1, 1900)
def ribs(c, s, broken):
    f = spread(550 + broken, 98, 64, .62); bands = np.zeros((N, N), np.float32); wob = (noise(556, 40) - .5) * 16
    for i in range(-2, 3): bands = np.maximum(bands, np.exp(-((Y - i * 25 - X * X * .0021 + X * .1 + wob) / 8.5) ** 2))
    wash(c, 550 + broken, clip(f * (.42 + 1.05 * bands) + .1 * step(f, 0, .3)), s, 1, 1700, .8 + .3 * broken)
    if broken and s == 0: # the rib has given: a shallow step, lit above, shaded below
        for sgn, col, a in ((-1, PALE, .3), (1, INK, .5)): c.paint(col, blur(line(bow(-26, 6 + sgn * 3, 30, -4 + sgn * 3, 5), 6), 1.8) * a)
def egg(c, s):
    wash(c, 660, spread(660, 54, 46, .32), s, .85, 700, .8)
    if s == 0: # a soft bump: one light side, the other falls into shade, no ring
        r = np.hypot(X / 44, Y / 38); side = (X * .55 + Y) / 34; body = step(r, 1.05, .3)
        c.paint(INK, blur(body * step(side, .05, 1.1), 5) * .5); c.paint(PALE, blur(body * step(-side, .05, .95) * step(r, .95, .4), 4) * .5)
def eye_pool(seed, heavy):
    under = step(Y, -26, 14); r = np.hypot((X + (noise(seed, 30) - .5) * 14) / 50, (Y - 7 + (noise(seed + 1, 30) - .5) * 12) / 38); return clip(1.12 - r) * (.4 + .6 * under + .1 * heavy) * (1 - .93 * step(np.hypot(X / 23, (Y + 3) / 14), 1.25, .8))
def blackeye(c, s, heavy):
    f = eye_pool(770 + heavy * 9, heavy); wash(c, 770 + heavy * 9, clip(f * 1.12), s, 1, 700, 1.05 + .15 * heavy)
    if s == 0:
        c.paint(INK, line(bow(-27, 13, 25, 14, 7), 1.7) * .6); c.paint(INK, line(bow(-20, 22, 17, 23, 5), 1.2) * .34)     # folds under the swollen lid
        c.paint(PALE, blur(line(bow(-17, 18, 13, 19, 5), 3), 1.2) * .24)
def swollen(c, s):
    if s == 0: c.paint(PLUM, blur(step(np.hypot(X / 47, (Y - 2) / 32), 1.05, .7), 2) * .8)      # the lids hide the eye
    wash(c, 880, clip(spread(880, 64, 52, .4) * 1.25), s, 1, 800, 1.1)
    if s == 0:
        dome(c, 0, -13, 36, 17, .8); dome(c, 0, 17, 38, 18, .85); c.paint(INK, line(bow(-33, 0, 32, 2, 6), 3.2) * .9)            # both lids, and the slit between them
        for k in range(5): c.paint(INK, line(bow(-22 + k * 11, 5.5 + 1.2 * math.sin(k), -25 + k * 12, 10.5, .6), 1.1) * .5)
def closed(c, s):
    wash(c, 990, spread(990, 92, 46, .6), 0, 1, 1500)
    dome(c, 2, 0, 54, 27, .75)
    c.paint(INK, blur(line(bow(6, -25, 20, 24, 6), 8), 2.4) * .5); c.paint(PALE, blur(line(bow(-3, -21, 9, 19, 5), 6), 2) * .42)   # the bone end pushing up from below
def graze(c, s, seed):
    rng = np.random.default_rng(seed); wash(c, seed, spread(seed, 60, 26, .5), s, .5 if s == 0 else .6, 300, .3)
    for i in range(34 if s == 0 else 15):
        y = rng.normal() * 9.5; ln = 16 + 46 * rng.random() * (1 - min(abs(y) / 26, .8)); x = rng.normal() * 15 - ln / 2; tilt = rng.normal() * 1.6
        c.paint(INK if s == 0 else OLIVE_DEEP, line(bow(x, y, x + ln, y + tilt, rng.normal() * 1.2, 8, .25, rng), .8 + 1.5 * rng.random() ** 2) * ((.4 + .45 * rng.random()) if s == 0 else .38))
    if s == 0: stipple(c, seed + 5, step(np.hypot(X / 52, Y / 17), 1, .3), 240, .4, 1.2, INK, .6)
def bowl(c, seed, rx, ry, deep):
    """A hollow beaten into a hard surface: a height field with the metal crumpled round it, lit from above. No drawn outline, or it reads as a lens of glass."""
    r = np.hypot(X / rx, Y / ry) * (1 + (noise(seed, 80, 2) - .5) * .3); t = np.arctan2(Y / ry, X / rx)
    folds = np.clip(np.sin(t * 5 + (noise(seed + 2, 60) - .5) * 4), 0, 1) ** 3 * step(r, .45, .85) * step(r, 1.25, .95)     # a few soft creases at the rim
    h = blur(-15 * step(r, 1.15, 0) + .8 * np.exp(-((r - 1.1) / .13) ** 2) + 1.1 * folds, 2)
    gy, gx = np.gradient(h, 1 / S); light = gy * .92 + gx * .3; near = step(r, 1.35, 1.05)     # y runs down: a wall that falls away from the light above is dark
    # steel only bends: its shadow stays grey and wide, the lit wall below and the raised edge above carry the shape. A small black heart reads as soot.
    c.paint((70, 74, 84), blur(step(r, 1.08, .25), 2) * .2 * deep); c.paint((40, 43, 52), step(-light, .03, .9) * near * .74 * deep); c.paint((255, 255, 255), step(light, .06, .6) * near * .85 * deep)
    c.paint((255, 255, 255), blur(np.exp(-((r - 1.12) / .07) ** 2) * step(-Y / ry, .15, .8), .8) * .6 * deep)
    rng = np.random.default_rng(seed + 1)
    for i in range(5):
        x, y = rng.normal() * rx * .28, rng.normal() * ry * .28; c.paint((255, 255, 255) if i % 2 else (30, 28, 34), line(bow(x - 7, y + 2, x + 6 + 6 * rng.random(), y - 2, .6), .9) * .3)
def dent(c, s): bowl(c, 1100, 46, 38, 1)
def dentcrack(c, s):
    bowl(c, 1200, 47, 39, 1); rng = np.random.default_rng(1207)
    main = [(x, y + rng.normal() * 2.4 * (0 < i < 12), .35 + .65 * math.sin(math.pi * i / 12)) for i, (x, y, _) in enumerate(bow(-37, 6, 38, -4, -4, 12))]
    cracks = [(main, 5.2)] + [([(main[k][0] + (e[0]) * t, main[k][1] + e[1] * t + rng.normal() * .8 * (t > 0), 1 - .95 * t) for t in np.linspace(0, 1, 6)], 2.2) for k, e in ((3, (-9, 17)), (6, (7, 21)), (8, (13, -17)))]
    for p, w in cracks: c.paint((255, 255, 255), line([(x, y + 1.5, q) for x, y, q in p], w * 1.05) * .75)
    for p, w in cracks: c.paint((16, 14, 16), line(p, w) * .96)
def scuff(c, s): # the surface rubbed up: short pale fibres one way, a little grime along them
    rng = np.random.default_rng(1301); f = spread(1300, 62, 30, .5); c.paint((40, 36, 38), step(f, 0, .6) * .26)
    for i in range(120):
        y = rng.normal() * 12; x = rng.normal() * 27; ln = 4 + 15 * rng.random(); lit = rng.random() < .62
        c.paint((255, 255, 255) if lit else (40, 36, 38), line(bow(x - ln / 2, y + 1, x + ln / 2, y - 1.5, rng.normal(), 5), .7 + .8 * rng.random()) * (.14 + .3 * rng.random()))
def crush(c, s): # one shallow hollow pressed into something soft, with a few creases drawn towards it
    r = np.hypot(X / 56, Y / 40) * (1 + (noise(1401, 70, 2) - .5) * .4); h = blur(-13 * step(r, 1.05, .05) + 1.2 * np.exp(-((r - 1.02) / .14) ** 2), 1.5); gy, gx = np.gradient(h, 1 / S); light = gy * .9 + gx * .35
    c.paint((40, 36, 38), step(r, 1.05, .1) * .22); c.paint((26, 23, 25), step(-light, .02, .8) * .72); c.paint((255, 255, 255), step(light, .1, .9) * .5)
    for x0, y0, x1, y1, sag, w in ((-50, -6, 14, 2, 5, 3), (-8, 5, 50, -8, 4, 3), (-22, 26, 24, 15, -4, 2.4)):
        p = bow(x0, y0, x1, y1, sag, 18); c.paint((26, 23, 25), blur(line([(x, y - 1.2, q) for x, y, q in p], w * 2.2), 1.6) * .6); c.paint((255, 255, 255), blur(line([(x, y + 2.4, q) for x, y, q in p], w * 1.5), 1.2) * .36)

TWO = [('Bruise1', bruise1), ('Bruise2', bruise2), ('Bruise3', bruise3), ('BlackEye1', lambda c, s: blackeye(c, s, 0)), ('BlackEye2', lambda c, s: blackeye(c, s, 1)), ('Swollen1', swollen), ('Egg1', egg), ('Ribs1', lambda c, s: ribs(c, s, 0)), ('Ribs2', lambda c, s: ribs(c, s, 1)), ('Flank1', flank), ('Graze1', lambda c, s: graze(c, s, 1500)), ('Graze2', lambda c, s: graze(c, s, 1610))]
ONE = [('Closed1', closed), ('Dent1', dent), ('DentCrack1', dentcrack), ('Scuff1', scuff), ('Crush1', crush)]
JOBS = [(n, True) for n, _ in TWO] + [(n, False) for n, _ in ONE]
def work(job):
    job_name, two = job; fn = dict(TWO + ONE)[job_name]; cards = []
    for k in range(2 if two else 1): cards.append(Card()); fn(cards[-1], k)
    half = min(127, max(c.reach() for c in cards) * OUT / (OUT - 2 * MARGIN))
    for c, end in zip(cards, ('_Fresh', '_Closing') if two else ('',)): c.save(os.path.join(sys.argv[1], job_name + end + '.png'), half)
    return half / 128
if __name__ == '__main__':
    from multiprocessing import Pool
    os.makedirs(sys.argv[1], exist_ok=True); sheets, rows = {}, []
    with Pool(4) as pool: zooms = pool.map(work, JOBS, 1)
    done = [(n + e, z) for (n, two), z in zip(JOBS, zooms) for e in (('_Fresh', '_Closing') if two else ('',))]
    for i, (name, zoom) in enumerate(done):
        k, col, row = 9 + i // 16, i % 16 % 4, i % 16 // 4
        sheets.setdefault(k, Image.new('RGBA', (1024, 1024))).paste(Image.open(os.path.join(sys.argv[1], name + '.png')), (col * 256, row * 256)); rows.append('%s = { %d, %d, %d, %.3f },' % (name, k, col, row, zoom))
    for k, im in sheets.items(): im.save(os.path.join(sys.argv[1], 'InjurySheet%d.png' % k))
    open(os.path.join(sys.argv[1], 'cells.lua'), 'w').write('\n'.join('\t\t' + ' '.join(rows[i:i + 4]) for i in range(0, len(rows), 4)) + '\n')
