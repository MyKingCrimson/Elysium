"""Pictures of the fire strike (StrikeFire.lua). All the fire is held in one burnt blade; what it touches turns to ash. In their own
colours, because a particle has one tint. Never dark red (owner: no blood), no round feet, no pair of legs.
out/heavy: fire_blade + fire_edge (laid over the blade: coal, and the signs that glow out of it), fire_wake (the air it cut), fire_eaten (what it
touched burns away like paper), fire_dry (ground the heat killed), fire_seal (its sign, burnt in), fire_slash + fire_script (the last cut, and the signs it is made of),
fire_pillar (4x4, the fire gets out), fire_tongue (8x8, a lick that escapes).
python3 fire_textures.py [names]"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

OUT = 'out/heavy/'
CELL = 128
CORE, HOT, FIRE, DEEP = (np.array(c, float) / 255 for c in ((255, 246, 214), (255, 190, 72), (246, 104, 18), (176, 52, 10)))


def save(name, rgb, a):
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
    Image.fromarray((im * 255 + 0.5).astype('uint8'), 'RGBA').save(OUT + name)
    print(name, im.shape, flush=True)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def paint(t, lo=0.16):
    """Heat to colour in soft steps, so that it reads as painted: a thin deep edge, orange, gold, a pale heart."""
    e, f, h, c = smooth(lo, lo + 0.06, t), smooth(lo + 0.05, lo + 0.27, t), smooth(0.55, 0.74, t), smooth(0.86, 1.04, t)
    rgb = DEEP + (FIRE - DEEP) * f[..., None]
    rgb = rgb + (HOT - rgb) * h[..., None]
    rgb = rgb + (CORE - rgb) * c[..., None]
    return rgb, e


def noise(shape, scale, seed, wrap=False):
    r = np.random.default_rng(seed)
    m = nd.gaussian_filter(r.standard_normal(shape), scale, mode='wrap' if wrap else 'reflect')
    return m / m.std()


class Gas:
    """Stable fluid on a square; heat lifts it, curls are kept alive, pressure through the Fourier transform."""

    def __init__(self, n, seed, lift, curl, cool):
        self.n, self.lift, self.curl, self.cool = n, lift, curl, cool
        self.u = np.zeros((n, n)); self.v = np.zeros((n, n)); self.t = np.zeros((n, n))  # v points up = smaller row
        self.y, self.x = np.mgrid[0:n, 0:n].astype(float)
        k = np.fft.fftfreq(n) * 2 * np.pi
        self.kx, self.ky = k[None, :], k[:, None]
        self.k2 = self.kx ** 2 + self.ky ** 2; self.k2[0, 0] = 1
        self.r = np.random.default_rng(seed)

    def go(self, q, dt, order=1):
        return nd.map_coordinates(q, [self.y - self.v * dt, self.x - self.u * dt], order=order, mode='constant')

    def step(self, dt=1.0):
        w = np.gradient(self.v, axis=1) - np.gradient(self.u, axis=0)
        gy, gx = np.gradient(np.abs(nd.gaussian_filter(w, 1)))
        m = np.hypot(gx, gy) + 1e-6
        self.u += dt * self.curl * gy / m * w
        self.v += dt * (-self.curl * gx / m * w - self.lift * self.t)
        self.u += dt * 0.06 * noise((self.n, self.n), 9, self.r.integers(1 << 30)) * (self.t > 0.05)
        U, V = np.fft.fft2(self.u), np.fft.fft2(self.v)
        d = (self.kx * U + self.ky * V) / self.k2
        self.u, self.v = np.fft.ifft2(U - self.kx * d).real, np.fft.ifft2(V - self.ky * d).real
        self.u, self.v, self.t = self.go(self.u, dt) * 0.995, self.go(self.v, dt) * 0.995, np.clip(self.go(self.t, dt, 3), 0, 1.2)
        self.t = np.maximum(0, self.t - dt * self.cool * (0.35 + self.t ** 2))


def sheet(frames, name, lo=0.16):
    big = np.zeros((CELL * 8, CELL * 8, 4))
    edge = np.minimum(np.arange(CELL), np.arange(CELL)[::-1]) / 6.0
    mask = np.clip(np.minimum.outer(edge, edge), 0, 1)
    for i, t in enumerate(frames):
        n = t.shape[0]
        rgb, a = paint(t, lo)
        f = n // CELL
        pre = (rgb * a[..., None]).reshape(CELL, f, CELL, f, 3).mean((1, 3))
        al = a.reshape(CELL, f, CELL, f).mean((1, 3))
        rgb = np.where(al[..., None] > 1e-3, pre / np.maximum(al[..., None], 1e-3), FIRE)
        r, c = divmod(i, 8)
        big[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = np.dstack([rgb, al * mask])
    save(name, big[..., :3], big[..., 3])


def tongue():
    n = 256
    g = Gas(n, 5, 0.06, 0.24, 0.0075)
    frames = []
    for i in range(-40, 64):
        for s in range(3):
            k = i * 3 + s
            on = smooth(56, 30, i)
            # hot places that wander over a low bed: the licks stand apart above, never on two legs below
            bed = sum(np.exp(-((g.x - n * (0.5 + o + 0.04 * np.sin(k * f + p))) / (n * w)) ** 2) * (0.6 + 0.4 * np.sin(k * f * 1.7 + p * 3))
                      for o, w, f, p in ((-0.17, 0.045, 0.09, 0), (-0.05, 0.075, 0.06, 2), (0.07, 0.065, 0.075, 5), (0.17, 0.04, 0.11, 4)))
            bed = np.maximum(bed, 0.55 * np.exp(-((g.x / n - 0.5) / 0.17) ** 4))
            src = bed * np.exp(-((g.y - n * 0.93) / (n * 0.045)) ** 2) * on
            g.t = np.maximum(g.t, np.clip(src * 1.2, 0, 1.05))
            g.step()
            # the air goes up with it and closes in over it: that is what draws a flame to a point
            up = 1 - g.y / n
            g.t = nd.map_coordinates(g.t, [g.y + 0.8 + 0.9 * up, n / 2 + (g.x - n / 2) * (1 + 0.003 + 0.011 * up)], order=3, mode='constant')
            # the pointed part of its life: from 24 on, two pictures for every three small steps
            if (i - 24) * 3 + s < 0 or len(frames) >= 64 or ((i - 24) * 3 + s) % 3 == 2: continue
            v, now = g.y / n, i + s / 3
            low = 0.3 * noise((n, n), 7, 3)
            top = 0.8 * smooth(0.42, 0.02, v) ** 1.4 # it is burnt out before the edge of its picture
            eaten = 0.75 * smooth(40, 58, now)
            left = 0.75 * smooth(42, 56, now) + 0.5 * smooth(0.93 - eaten, 1.05 - eaten, v + 0.12 * low)
            # its foot is no straight edge: round, and eaten into by small bites that wander
            foot = v + 0.9 * (g.x / n - 0.5) ** 2 / 0.16 * 0.32 + 0.045 * np.roll(noise((n, n), 9, 50, True), -2 * len(frames), 0) * smooth(0.6, 0.85, v)
            frames.append(np.clip(g.t - top - left - 0.9 * smooth(0.8, 0.97, foot), 0, 1.2) * smooth(1, 0.94, v))
    sheet(frames, 'fire_tongue.png')


def warp(shape, seed, scale, amount):
    y, x = np.mgrid[0:shape[0], 0:shape[1]].astype(float)
    return y + noise(shape, scale, seed, True) * amount, x + noise(shape, scale, seed + 1, True) * amount


def cells(n, count, seed):
    """Distance to the nearest border between random cells: cracks. Tiles."""
    r = np.random.default_rng(seed); p = r.uniform(0, n, (count, 2))
    y, x = np.mgrid[0:n, 0:n].astype(float)
    y, x = y + 5 * noise((n, n), 9, seed + 1, True), x + 5 * noise((n, n), 9, seed + 2, True)
    d = np.stack([np.hypot((y - q[0] + n / 2) % n - n / 2, (x - q[1] + n / 2) % n - n / 2) for q in p])
    d.partition(1, axis=0)
    return d[1] - d[0]


WHITE = np.array((255, 252, 246)) / 255
COAL, SOOT, ASH = (np.array(c, float) / 255 for c in ((30, 25, 23), (52, 45, 42), (150, 142, 134)))


def mix(a, b, k):
    return a + (b - a) * k[..., None]


# ---- The script. The four signs of fire's approved seal (NE = fire, KI = earth, UD = sun, GISH = wood) and its middle: rising wedges with
# embers (project files vfx-sigils/domain-symbols-approved.jpg). Signs from Noto Sans Cuneiform (SIL Open Font License), 1.4 MB, not in the repo:
# https://raw.githubusercontent.com/google/fonts/main/ofl/notosanscuneiform/NotoSansCuneiform-Regular.ttf
FONT = os.environ.get('CUNEIFORM', '/tmp/font/c.ttf')
SIGNS = {'NE': chr(0x12248), 'KI': chr(0x121A0), 'UD': chr(0x12313), 'GISH': chr(0x12111)}


def glyph(name, w, h, bold=0):
    """One sign as a mask, stretched into w x h."""
    f = ImageFont.truetype(FONT, 400); x0, y0, x1, y1 = f.getbbox(SIGNS[name])
    im = Image.new('L', (x1 - x0 + 40, y1 - y0 + 40), 0); ImageDraw.Draw(im).text((20 - x0, 20 - y0), SIGNS[name], font=f, fill=255, stroke_width=bold)
    return np.asarray(im.crop(im.getbbox()).resize((int(w), int(h)), Image.LANCZOS), float) / 255


def flames(w, h, bold=1.0):
    """The middle of fire's seal: five wedges that rise, four embers."""
    k = 6; im = Image.new('L', (190 * k, 190 * k), 0); d = ImageDraw.Draw(im); at = lambda x, y: ((95 + x) * k, (95 + y) * k)

    def wedge(x1, y1, x2, y2, hh, t):
        hh, t = hh * bold, t * bold; L = np.hypot(x2 - x1, y2 - y1); c, s = (x2 - x1) / L, (y2 - y1) / L; n = min(24, L * .5); u = np.linspace(0, 1, 12)[:, None]
        q = lambda a, b, e: (1 - u) ** 2 * np.array(a) + 2 * u * (1 - u) * np.array(b) + u ** 2 * np.array(e)
        pts = np.concatenate([q((-3, -hh), (3, 0), (-3, hh)), q((-3, hh), (n * .45, t + 1.5), (n + 6, t)), [[L, t * .5], [L, -t * .5]], q((n + 6, -t), (n * .45, -t - 1.5), (-3, -hh))])
        d.polygon([at(x1 + a * c - b * s, y1 + a * s + b * c) for a, b in pts], fill=255)
    wedge(0, 72, 0, -80, 18, 6)
    for m in (1, -1):
        wedge(31 * m, 62, 17 * m, -50, 15, 5); wedge(58 * m, 46, 38 * m, -22, 13, 4.4)
        for x, y, r in ((30, -64, 7), (56, -36, 6)): d.polygon([at(m * x, y - r), at(m * x + r * .72, y), at(m * x, y + r), at(m * x - r * .72, y)], fill=255)
    return np.asarray(im.crop(im.getbbox()).resize((int(w), int(h)), Image.LANCZOS), float) / 255


def put(m, g, cy, cx):
    y, x = int(cy - g.shape[0] / 2), int(cx - g.shape[1] / 2); m[y:y + g.shape[0], x:x + g.shape[1]] = np.maximum(m[y:y + g.shape[0], x:x + g.shape[1]], g)


def lit(m, reach=9, halo=0.5, white=1.0):
    """A sign that glows from within: a pale heart, orange at its rim, and a narrow light round it."""
    core = np.clip((nd.gaussian_filter(m, 2.2) - 0.45) * 2.2, 0, 1)
    rgb = mix(np.broadcast_to(FIRE, m.shape + (3,)), np.array((255, 150, 52)) / 255, smooth(0.0, 0.45, core)); rgb = mix(rgb, WHITE, white * smooth(0.35, 0.95, core))
    glow = np.clip(nd.gaussian_filter(m, reach) * 1.3, 0, 1)
    return rgb, np.maximum(m, halo * glow)


def blade():
    """The blade that holds all the fire: burnt to coal, flaked and bitten at its sides (fire_blade), and the signs that burn through it from
    within (fire_edge): each breaks the coal round it, no two alike in size or place. Upright, hilt at the top, point at the foot."""
    h, w = 1024, 256
    y, x = np.mgrid[0:h, 0:w].astype(float)
    v = y / h
    side = np.where(x < w / 2, 0, 1); rough = np.stack([noise((h, 1), (9, 0), 3 + k)[:, 0] + 0.6 * noise((h, 1), (3.5, 0), 13 + k)[:, 0] for k in (0, 1)], 1)[y.astype(int), side]
    half = 58 * np.minimum(1, ((1 - v) / 0.07 + 0.12) ** 0.8) - 2.5 - 2.6 * rough - 7 * np.maximum(0, rough - 1.1)
    e = half - np.abs(x - w / 2)
    chips = cells(1024, 330, 4)[:, :w] # plates of burnt steel
    grain, small = noise((h, w), (40, 9), 5), noise((h, w), 2.0, 6)
    plate = noise((h, w), (17, 11), 9)
    rgb = mix(np.broadcast_to(COAL * 0.7, (h, w, 3)), ASH * 0.62, np.clip(0.24 + 0.16 * grain + 0.14 * plate + 0.05 * small + 0.18 * smooth(9, 2, e), 0, 1))
    rgb = rgb * (1 - 0.6 * smooth(4, 0.5, chips))[..., None]
    save('fire_blade.png', rgb, smooth(-1.5, 1.0, e) * 0.97 * smooth(0, 0.06, v))
    m = np.zeros((h, w)); near = np.zeros((h, w))
    r = np.random.default_rng(3)
    for i, (name, long, wide, dx, dy, turn) in enumerate((('GISH', 128, 76, -5, 8, 3), ('UD', 150, 84, 6, -10, -5), ('KI', 132, 82, -4, 6, 4), ('NE', 160, 72, 2, -14, -2))): # a quarter each: those near the point come first
        g = np.zeros((200, 120)); put(g, np.rot90(glyph(name, long, wide, 5), -1), 100, 60); g = np.clip(nd.rotate(g, turn, reshape=False, order=1), 0, 1)
        cy = h * (0.045 + 0.2275 * (i + 0.5)) + dy; put(m, g, cy, w / 2 + dx)
        near = np.maximum(near, np.exp(-((y - cy) / 78) ** 4))
    # the coal splits round them: hair-thin, brighter the nearer
    split = smooth(3.2, 0.6, chips) * near * smooth(0.0, 1.0, noise((h, w), (22, 16), 31) + 0.55) * (e > 3)
    # eaten at their edges, so that they sit in the coal and not on it
    m = np.clip((nd.gaussian_filter(m, 1.6) - 0.5 - 0.06 * noise((h, w), 3, 41)) * 5 + 0.5, 0, 1) * smooth(0, 3, e)
    heart = np.clip((nd.gaussian_filter(m, 3.4) - 0.5) * 2.2, 0, 1)
    rgb = mix(np.broadcast_to(FIRE * 0.92, (h, w, 3)), np.array((255, 160, 64)) / 255, smooth(0, 0.5, heart)); rgb = mix(rgb, WHITE, 0.8 * smooth(0.45, 1, heart))
    glow = 0.34 * np.clip(nd.gaussian_filter(m, 9) * 1.5, 0, 1) * smooth(-2, 4, e)
    save('fire_edge.png', rgb, np.clip(np.maximum(np.maximum(m, 0.85 * split), glow), 0, 1) * smooth(0.02, 0.1, v))


def wake():
    """Where it cut the air: one straight hair of white heat on the right, and behind it the air it dried out, in long clean strokes.
    Drawn along x, saved upright, tiles."""
    h, w = 256, 1024
    y, x = np.mgrid[0:h, 0:w].astype(float)
    v = y / h
    streak = noise((h, w), (3.5, 170), 4, True); wide = noise((h, w), (12, 240), 14, True)
    q = np.clip((v - 0.05) / 0.95, 0, 1)
    soot = np.clip((1 - q) ** 1.5 * (0.62 + 0.3 * wide) - 0.22 * np.maximum(0, streak) * smooth(0, 0.3, q), 0, 1) * (v > 0.05)
    line = np.exp(-((v - 0.05) / 0.012) ** 2)
    warm = np.exp(-np.clip(v - 0.05, 0, 1) / 0.045) * (v > 0.05)
    rgb = mix(np.broadcast_to(SOOT, (h, w, 3)), FIRE, np.clip(1.1 * warm, 0, 1))
    rgb = mix(rgb, HOT, smooth(0.2, 0.6, line)); rgb = mix(rgb, WHITE, smooth(0.6, 0.95, line))
    save('fire_wake.png', np.rot90(rgb, -1), np.rot90(np.maximum(np.maximum(0.5 * soot, 0.75 * warm), smooth(0.12, 0.5, line)), -1))


def eaten():
    """What the edge has touched burns away as paper does: ash in the middle, coal round it, and a thin live rim that eats on."""
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(float)
    dx, dy = (x - n / 2) / 0.46, (y - n / 2) / 1.0 # long, as the cut that made it
    d = np.hypot(dx, dy) - n * 0.36 - 17 * noise((n, n), 26, 3) - 7 * noise((n, n), 7, 4) - 2.5 * noise((n, n), 2.5, 5)
    fine = noise((n, n), 3, 6); big = noise((n, n), 16, 7)
    rgb = mix(np.broadcast_to(COAL, (n, n, 3)), ASH, 0.4 * smooth(0.6, 1.8, big + 0.5 * fine) * smooth(-30, -70, d))
    crack = smooth(4, 0.5, cells(n, 70, 9)) * smooth(-10, -40, d)
    rgb = mix(rgb, COAL * 0.5, 0.8 * crack)
    live = np.clip(0.8 + 0.4 * noise((n, n), 22, 12), 0.15, 1.2)
    rim = np.exp(-((d + 7) / 7) ** 2) * live
    glow = np.exp(-(np.abs(d + 9) / 24) ** 1.3) * live
    rgb = mix(rgb, FIRE, np.clip(glow, 0, 1)); rgb = mix(rgb, HOT, smooth(0.35, 0.65, rim)); rgb = mix(rgb, CORE, smooth(0.75, 1.0, rim))
    a = np.maximum(smooth(1.5, -1.5, d), 0.6 * np.clip(glow, 0, 1) * smooth(16, 2, d))
    save('fire_eaten.png', rgb, a * smooth(0, 10, np.minimum(np.minimum(x, n - x), np.minimum(y, n - y))))


def dry():
    """Ground the heat alone has killed: ash where it was hottest, straw round it. One quiet patch, no glow in it."""
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(float)
    d = np.hypot(x - n / 2, y - n / 2) / (n / 2)
    big, fine = noise((n, n), 26, 2), noise((n, n), 2.2, 3)
    straw, dust, grey = np.array((160, 132, 82)) / 255, np.array((112, 92, 70)) / 255, np.array((104, 97, 90)) / 255
    rgb = mix(np.broadcast_to(straw, (n, n, 3)), dust, np.clip(0.4 + 0.3 * big + 0.1 * fine + smooth(0.7, 0.35, d), 0, 1))
    rgb = mix(rgb, grey, np.clip(0.95 * smooth(0.66, 0.3, d + 0.05 * big) + 0.05 * fine, 0, 1)) * (1 + 0.035 * fine)[..., None]
    edge = 0.74 + 0.05 * noise((n, n), 30, 5) + 0.03 * noise((n, n), 9, 6) + 0.035 * noise((n, n), (7, 1.6), 7)
    save('fire_dry.png', rgb, 0.9 * smooth(edge, edge - 0.3, d) * smooth(0.97, 0.9, d))


def seal():
    """Fire's seal as approved (Dec 21): two rings, eight signs, the rising wedges in the middle. White, tinted in the game: burnt in, or glowing."""
    n, k = 1024, 2; c = n * k / 2; f = n * k / 370; im = Image.new('L', (n * k, n * k), 0); d = ImageDraw.Draw(im)
    for r, w in ((166, 4.6), (152, 2.6), (103, 4.6), (96, 1.8)): d.ellipse([c - (r + w / 2) * f, c - (r + w / 2) * f, c + (r + w / 2) * f, c + (r + w / 2) * f], fill=255); d.ellipse([c - (r - w / 2) * f, c - (r - w / 2) * f, c + (r - w / 2) * f, c + (r - w / 2) * f], fill=0)
    m = np.asarray(im, float) / 255
    y, x = np.mgrid[0:n * k, 0:n * k]; rr = np.hypot(x - c, y - c) / f
    ring = np.zeros_like(m)
    for a, b in ((166, 4.6), (152, 2.6), (103, 4.6), (96, 1.8)): ring = np.maximum(ring, np.clip((b / 2 - np.abs(rr - a)) * f + 0.5, 0, 1))
    m = ring
    for i in range(8):
        g = glyph(('NE', 'KI', 'UD', 'GISH')[i % 4], (46, 32, 30, 25)[i % 4] * f, 33 * f, 5); tile = np.zeros((int(70 * f), int(70 * f))); put(tile, g, 35 * f, 35 * f)
        put(m, nd.rotate(tile, -45 * i, reshape=False, order=1), c - 127.5 * f * np.cos(np.pi / 4 * i), c + 127.5 * f * np.sin(np.pi / 4 * i))
    put(m, flames(122 * f, 160 * f, 1.1), c, c)
    m = np.clip(m, 0, 1).reshape(n, k, n, k).mean((1, 3))
    save('fire_seal.png', np.ones((n, n, 3)), np.maximum(m, 0.32 * np.clip(nd.gaussian_filter(m, 7) * 1.3, 0, 1)))


def crescent(h, w):
    y, x = np.mgrid[0:h, 0:w].astype(float); v = y / h
    belly = np.clip(np.sin(np.pi * v), 0, 1) ** 0.75 # pointed at both ends, fullest in the middle
    return y, x, v, belly, (232 - x), 6 + 206 * belly # ..., how far behind the leading side, how thick


def slash():
    """The last cut, left hanging in the air: one clean stroke, white hot along the leading side, long sharp tails behind it. Upright, not tiled."""
    h, w = 1024, 256
    y, x, v, belly, back, thick = crescent(h, w)
    q = back / thick
    tails = noise((h, w), (46, 2.6), 4) * 0.6 + noise((h, w), (90, 6), 6) * 0.6 # drawn out along the stroke
    end = 0.74 + 0.2 * tails
    heat = np.where(q < 0, 0, 1.18 - 1.0 * np.maximum(q, 0) ** 0.62) + 0.1 * tails * smooth(0.08, 0.4, q)
    stops = [(0.0, (190, 58, 8)), (0.2, (226, 82, 12)), (0.42, (250, 122, 30)), (0.66, (255, 178, 92)), (0.86, (255, 240, 224)), (1.0, (255, 253, 250))]
    rgb = np.stack([np.interp(heat, [k[0] for k in stops], [k[1][c] / 255 for k in stops]) for c in range(3)], -1)
    a = smooth(end + 0.03, end - 0.16, q) * smooth(-1.5, 1.0, back) * smooth(0, 0.05, belly) * (1 - 0.45 * smooth(0.15, 0.9, q))
    halo = 0.3 * np.exp(-(np.maximum(-back, 0) / 8) ** 1.2) * (back < 0) * belly
    save('fire_slash.png', np.where((back < 0)[..., None], FIRE, rgb), np.clip(np.maximum(a, halo), 0, 1))


def script():
    """What the last cut is made of, seen when its fire has burnt off: its leading side and one line of signs, fire's own in the middle. Same
    outline as fire_slash; every sign has a fifth of the length, so that each can go out by itself. Solid wedges, one bright heart, wide gaps:
    they are read from twenty studs away."""
    h, w = 1024, 256
    y, x, v, belly, back, thick = crescent(h, w)
    m = np.clip(1.5 - np.abs(back - 4) / (0.8 + 3 * belly), 0, 1) * smooth(0, 0.04, belly)
    for i, (name, long, tall) in enumerate((('UD', 112, 128), ('NE', 146, 164), (None, 158, 204), ('GISH', 118, 164), ('UD', 112, 128))):
        g = flames(long, tall, 1.35) if name is None else glyph(name, long, tall, 9)
        put(m, np.rot90(g, 1), h * (i + 0.5) / 5, 232 - 20 - tall / 2)
    heart = np.clip((nd.gaussian_filter(m, 5.5) - 0.5) * 2.3, 0, 1)
    rgb = mix(np.broadcast_to(FIRE, (h, w, 3)), np.array((255, 158, 62)) / 255, smooth(0, 0.4, heart)); rgb = mix(rgb, WHITE, 0.85 * smooth(0.4, 0.95, heart))
    save('fire_script.png', rgb, np.maximum(m, 0.26 * np.clip(nd.gaussian_filter(m, 7) * 1.4, 0, 1)) * smooth(0, 3, np.minimum(x, w - 1 - x)))


def flame(t, height, u):
    """Colour by heat and height: white only at the foot, then orange, deep orange at the points. Clean sides, no smoke in it."""
    h = np.clip(t, 0, 1.15) * (1.02 - 0.6 * smooth(0.0, 0.55, height)) - 0.12 * smooth(0.5, 0.95, u)
    stops = [(0.0, (206, 66, 8)), (0.3, (228, 84, 12)), (0.52, (250, 120, 22)), (0.76, (255, 170, 64)), (0.97, (255, 236, 214)), (1.12, (255, 251, 244))]
    rgb = np.stack([np.interp(h, [s[0] for s in stops], [s[1][c] / 255 for s in stops]) for c in range(3)], -1)
    return rgb, smooth(0.08, 0.24, t)


def pillar():
    """4x4, large: fire that is driven out of the ground behind them. Few tongues, each with one bold line and a sharp point; up in one breath,
    then it thins out from its sides and is cut off below."""
    n, c = 512, 256
    y, x = np.mgrid[0:n, 0:n].astype(float)
    X, V = x / n - 0.5, 1 - y / n # V = height
    tongues = ((-0.25, 0.05, 0.34, 0.12, -0.16, 1.4), (-0.17, 0.075, 0.6, 0.05, -0.05, 0.4), (-0.04, 0.1, 0.93, 0.0, 0.08, 2.1), (0.05, 0.06, 0.5, 0.1, 0.02, 5.6), (0.13, 0.08, 0.72, 0.04, 0.14, 4.0), (0.25, 0.055, 0.42, 0.13, 0.2, 5.2)) # foot, half its width, height, late, lean, phase
    B, C = noise((n * 3, n), (24, 15), 2, True), noise((n * 3, n), (11, 6), 3, True)
    A, S = noise((n * 3, n), 46, 1, True), noise((n * 3, n), (60, 7), 8, True) # the air; strokes drawn out along the flame
    big = np.zeros((1024, 1024, 4)); e = np.minimum(np.arange(c), np.arange(c)[::-1]) / 8.0; e = np.clip(np.minimum.outer(e, e), 0, 1)
    for i in range(16):
        u = i / 17; far = 900 * u
        air = A[(y + far).astype(int) % (n * 3), x.astype(int)]
        at = lambda m, k=1.0: m[(y + far * k).astype(int) % (n * 3), x.astype(int)]
        wx = X + (0.03 * air + 0.017 * at(B, 1.1) + 0.0055 * at(C, 1.25)) * smooth(0.02, 0.45, V)
        t = np.zeros((n, n))
        for o, w, h, late, lean, ph in tongues:
            k = np.clip((u - late * 0.5) / 0.28, 0, 1); k = 1 - (1 - k) ** 2.6
            H = max(h * k, 0.03); q = np.clip((V - 0.03) / H, 0, 1.4)
            # an S that travels upward: the line of the tongue
            off = wx - o - lean * q ** 1.6 * h - 0.045 * h / 0.7 * np.sin(q * 5.2 + ph - u * 9) * q
            thin = 1 - 0.95 * smooth(0.4, 0.95 + late, u) # it starves from its sides
            one = np.maximum(0, (1.3 - 0.75 * q) * (1 - (off / (w * thin * np.clip(1 - q, 0.001, 1) ** 0.8 * (1 + 0.35 * np.sin(np.pi * np.clip(q * 1.6, 0, 1))))) ** 2) * (q < 1))
            t = np.where((t > 0) & (one > 0), np.log(np.exp(9 * t) + np.exp(9 * one) - 1) / 9, t + one) # they grow out of one body
        t = np.where(t > 0, t - 0.17 * np.maximum(0, S[(y + far).astype(int) % (n * 3), (x + 9 * air).astype(int) % n] + 0.3) * smooth(0.1, 0.5, t), 0) - 0.16 * np.maximum(0, at(B, 0.9)) * smooth(0.2, 0.7, V)
        low = 0.8 * smooth(0.62, 1.05, u)
        t -= 1.5 * smooth(low + 0.03, low - 0.12, V + 0.02 * air) * (u > 0.6)
        t -= 0.8 * smooth(0.035, 0.0, V + 0.006 * A[:n]) # ragged foot
        rgb, a = flame(np.clip(t, 0, 1.2), V, u)
        pre = (rgb * a[..., None]).reshape(c, 2, c, 2, 3).mean((1, 3)); q = a.reshape(c, 2, c, 2).mean((1, 3))
        j, k = divmod(i, 4)
        big[j * c:(j + 1) * c, k * c:(k + 1) * c] = np.dstack([np.where(q[..., None] > 1e-3, pre / np.maximum(q[..., None], 1e-3), FIRE), q * e])
    save('fire_pillar.png', big[..., :3], big[..., 3])


if __name__ == '__main__':
    for w in sys.argv[1:] or ['tongue', 'blade', 'wake', 'eaten', 'dry', 'seal', 'slash', 'script', 'pillar']:
        globals()[w]()
