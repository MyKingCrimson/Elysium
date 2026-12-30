"""Pictures of the fire strike (StrikeFire.lua). All the fire is held in one burnt blade; what it touches turns to ash. In their own
colours, because a particle has one tint. Never dark red (owner: no blood), no round feet, no pair of legs.
out/heavy: fire_blade + fire_edge (laid over the blade: coal, and the signs that glow out of it), fire_wake (the air it cut), fire_eaten (what it
touched burns away like paper), fire_dry (ground the heat killed), fire_scar (the line in the ground),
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
    """Ground the heat alone has killed: grass gone to straw, earth to dust, with fine cracks. No glow in it."""
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(float)
    d = np.hypot(x - n / 2, y - n / 2) / (n / 2)
    a = np.arctan2(y - n / 2, x - n / 2)
    big, fine = noise((n, n), 24, 2), noise((n, n), 2.2, 3)
    straw, dust = np.array((178, 146, 88)) / 255, np.array((132, 104, 74)) / 255
    rgb = mix(np.broadcast_to(straw, (n, n, 3)), dust, np.clip(0.5 + 0.35 * big + 0.12 * fine + 0.5 * smooth(0.55, 0.1, d), 0, 1))
    c = cells(n, 46, 6)
    crack = smooth(3.6, 0.6, c + 1.4 * np.abs(noise((n, n), 5, 9)) - 0.6) * smooth(0.72, 0.35, d + 0.1 * big)
    rgb = mix(rgb, np.array((58, 42, 32)) / 255, 0.85 * crack)
    # ash where it was hottest; the straws lie as they fell, singed, never outward like a sun
    lobe = 0.6 + 0.16 * noise((n, n), 60, 5) + 0.07 * noise((n, n), 18, 6) + 0.05 * noise((n, n), 5, 7)
    rgb = mix(rgb, ASH * 0.8, 0.6 * smooth(0.1, 1.3, big + 0.4 * fine + 0.9 * (0.5 - d)))
    r = np.random.default_rng(8)
    alpha = 0.88 * smooth(lobe, lobe - 0.34, d) * smooth(0.74, 0.5, d)
    for _ in range(300):
        q, at, long, wide = r.uniform(0, np.pi), r.normal(0, 0.17, 2), r.uniform(8, 24), r.uniform(0.8, 1.5)
        cx, cy = n / 2 * (1 + at[0]), n / 2 * (1 + at[1])
        x0, x1, y0, y1 = int(max(0, cx - 28)), int(min(n, cx + 28)), int(max(0, cy - 28)), int(min(n, cy + 28))
        if x1 - x0 < 5 or y1 - y0 < 5: continue
        X, Y = x[y0:y1, x0:x1] - cx, y[y0:y1, x0:x1] - cy
        t, o = X * np.cos(q) + Y * np.sin(q), Y * np.cos(q) - X * np.sin(q)
        k = smooth(wide, wide - 1.1, np.abs(o + 0.012 * t * t)) * smooth(long, long * 0.6, np.abs(t))
        tone = (np.array((60, 46, 36)) + np.array((136, 122, 76)) * r.uniform(0, 1) ** 0.7) / 255
        rgb[y0:y1, x0:x1] = mix(rgb[y0:y1, x0:x1], np.broadcast_to(tone, k.shape + (3,)), k)
        alpha[y0:y1, x0:x1] = np.maximum(alpha[y0:y1, x0:x1], 0.85 * k * smooth(0.95, 0.7, np.hypot(*at) + 0.1))
    save('fire_dry.png', rgb, alpha * smooth(1, 0.9, d))


def white():
    slash(False)


def slash(melt=True):
    """The last cut, left hanging in the air: first one more flame of the fire, then (white) hotter than any flame. Signs in the same places. Upright, not tiled."""
    h, w = 1024, 256
    y, x = np.mgrid[0:h, 0:w].astype(float)
    v = y / h
    belly = np.clip(np.sin(np.pi * v), 0, 1) ** 0.62 # pointed at both ends, fullest in the middle
    edge = 214 - 5 * noise((h, 1), (30, 0), 3) * belly
    back = (edge - x) # how far behind the leading side
    thick = 8 + 118 * belly
    q = back / thick
    n1, n2, n3 = noise((h, w), (30, 5), 4), noise((h, w), (10, 3), 5), noise((h, w), (70, 9), 6)
    if melt: # one more flame of the fire behind it, only hotter: no side is a line, both run out in tongues
        lick = noise((h, w), (26, 7), 14); fine = noise((h, w), (9, 3), 15)
        out = np.maximum(-(back + 24 * belly), 0) / (26 * belly + 4)
        heat = (1.16 - 0.95 * np.maximum((back + 24 * belly) / (thick * 1.1), 0) ** 0.9 + 0.2 * n1 * smooth(0.2, 0.7, q) + 0.08 * n2) * (back > -24 * belly) + (back <= -24 * belly) * (1.1 - out * 1.5)
        heat += (0.26 * lick + 0.12 * fine) * np.clip(np.abs(q - 0.3) * 1.6, 0.1, 1) - 0.4 * smooth(0.45, 1, q) * smooth(-0.3, 0.9, n3)
        heat = np.clip(heat, 0, 1.2) * smooth(0, 0.05, belly)
        stops = [(0.0, (240, 96, 10)), (0.3, (252, 134, 14)), (0.55, (255, 190, 24)), (0.8, (255, 236, 120)), (1.0, (255, 252, 226))]
    else: # hotter than fire: white from side to side, a hair of orange where it ends, only its back frays a little
        heat = smooth(-0.03, 0.03, q) * (1.3 - 1.4 * smooth(0.66, 1.12, q + 0.07 * n1 + 0.05 * n2 + 0.12 * n3 * smooth(0.5, 0.9, q)))
        heat = np.where(q < -0.03, 0, np.clip(heat, 0, 1.2)) * smooth(0, 0.05, belly)
        stops = [(0.0, (196, 52, 6)), (0.3, (244, 96, 14)), (0.5, (255, 168, 84)), (0.66, (255, 246, 238)), (1.0, (255, 255, 255))]
    rgb = np.stack([np.interp(heat, [k[0] for k in stops], [k[1][c] / 255 for k in stops]) for c in range(3)], -1)
    # the script, cut into the white of it: seven signs, fire's own in the middle, read along the stroke
    m = np.zeros((h, w))
    for i, name in enumerate(('UD', 'GISH', 'NE', None, 'KI', 'GISH', 'UD')):
        cy = h * (0.13 + 0.74 * i / 6); b = np.clip(np.sin(np.pi * cy / h), 0, 1) ** 0.62; tall = 82 * b
        g = flames(104, 104, 1.25) if name is None else glyph(name, {'NE': 112, 'KI': 92, 'UD': 80, 'GISH': 78}[name], tall, 8)
        put(m, np.rot90(g, 1), cy, 214 - 13 - g.shape[0] / 2)
    deep = np.clip((nd.gaussian_filter(m, 2.5) - 0.5) * 2.2, 0, 1) # its sides still glow, its ground is ember
    cutin = smooth(0.1, 0.7, m)
    rgb = mix(rgb, mix(np.broadcast_to(np.array((236, 92, 14)) / 255, (h, w, 3)), np.array((132, 36, 8)) / 255, deep), cutin)
    heat = np.maximum(heat, 0.5 * m)
    halo = 0.35 * np.exp(-(np.maximum(-q, 0) * thick / 9) ** 1.2) * smooth(26, 14, -q * thick) * (q < 0) * belly
    if melt: save('fire_slash.png', rgb, np.clip(smooth(0.1, 0.34, heat), 0, 1)); return
    save('fire_white.png', np.where((q < 0)[..., None], FIRE, rgb), np.clip(np.maximum(smooth(0.06, 0.34, heat), halo), 0, 1))


def flame(t, height, u):
    """Colour by heat and height: white only at the foot, then orange, deep orange at the points. Clean sides, no smoke in it."""
    h = np.clip(t, 0, 1.15) * (1.02 - 0.6 * smooth(0.0, 0.55, height)) - 0.12 * smooth(0.5, 0.95, u)
    stops = [(0.0, (206, 66, 8)), (0.3, (228, 84, 12)), (0.52, (250, 120, 22)), (0.76, (255, 170, 64)), (0.97, (255, 236, 214)), (1.12, (255, 251, 244))]
    rgb = np.stack([np.interp(h, [s[0] for s in stops], [s[1][c] / 255 for s in stops]) for c in range(3)], -1)
    return rgb, smooth(0.08, 0.24, t)


def pillar():
    """4x4, large: fire that was held too long gets out of a line in the ground. Up in one breath, no two tongues alike, then cut off below."""
    n, c = 512, 256
    y, x = np.mgrid[0:n, 0:n].astype(float)
    X, V = x / n - 0.5, 1 - y / n # V = height
    r = np.random.default_rng(12)
    tongues = [(o, r.uniform(0.045, 0.085), h, r.uniform(0, 0.16), r.uniform(-0.12, 0.12), r.uniform(0, 6.28)) for o, h in
               ((-0.27, 0.42), (-0.2, 0.68), (-0.12, 0.5), (-0.05, 0.93), (0.03, 0.62), (0.09, 0.8), (0.17, 0.47), (0.24, 0.7), (0.3, 0.36))]
    A, B, C, G = (noise((n * 3, n), q, k, True) for q, k in ((38, 1), (15, 2), (6, 3), (9, 4)))
    def risen(m, far): # the pattern of the air, carried up
        return m[(y + far).astype(int) % (n * 3), x.astype(int)]
    big = np.zeros((1024, 1024, 4)); e = np.minimum(np.arange(c), np.arange(c)[::-1]) / 8.0; e = np.clip(np.minimum.outer(e, e), 0, 1)
    for i in range(16):
        u = i / 18; far = 1150 * u
        wx = X + (0.045 * risen(A, far * 0.8) + 0.02 * risen(B, far) + 0.007 * risen(C, far * 1.15)) * smooth(0.02, 0.5, V)
        wy = V + 0.05 * risen(B, far + 300) * smooth(0.05, 0.4, V)
        t = np.zeros((n, n))
        for o, w, h, late, lean, ph in tongues:
            k = np.clip((u - late * 0.5) / 0.3, 0, 1); k = 1 - (1 - k) ** 2.6
            H = max(h * k * (1 + 0.07 * np.sin(u * 19 + ph)), 0.03)
            q = np.clip((wy - 0.03) / H, 0, 1.4)
            off = wx - o - lean * q ** 1.5 * h - 0.018 * np.sin(q * 6 + ph - u * 15)
            t = np.maximum(t, (1.32 - 0.8 * q) * (1 - (off / (w * (1.25 + 0.25 * k) * np.clip(1 - q, 0.001, 1) ** 0.75)) ** 2) * (q < 1))
        t += 0.17 * risen(G, far) * smooth(0.1, 0.5, t) * smooth(0.02, 0.3, V)
        # it burns itself hollow, and is cut off from below
        t -= smooth(0.44, 0.84, u) * (0.95 + 0.22 * risen(B, far * 0.9)) * smooth(0, 0.3, t)
        low = 1.05 * smooth(0.5, 1.02, u)
        t -= 1.5 * smooth(low + 0.05, low - 0.09, V + 0.05 * risen(B, far)) * (u > 0.45)
        t -= 0.8 * smooth(0.035, 0.0, V + 0.006 * B[:n]) # ragged foot
        rgb, a = flame(np.clip(t, 0, 1.2), V, u)
        pre = (rgb * a[..., None]).reshape(c, 2, c, 2, 3).mean((1, 3)); q = a.reshape(c, 2, c, 2).mean((1, 3))
        j, k = divmod(i, 4)
        big[j * c:(j + 1) * c, k * c:(k + 1) * c] = np.dstack([np.where(q[..., None] > 1e-3, pre / np.maximum(q[..., None], 1e-3), FIRE), q * e])
    save('fire_pillar.png', big[..., :3], big[..., 3])


if __name__ == '__main__':
    for w in sys.argv[1:] or ['tongue', 'blade', 'wake', 'eaten', 'dry', 'slash', 'white', 'pillar']:
        globals()[w]()
