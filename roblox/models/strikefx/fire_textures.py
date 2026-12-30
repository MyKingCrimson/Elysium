"""Pictures of the fire strike (StrikeFire.lua). All the fire is held in one burnt blade; what it touches turns to ash. In their own
colours, because a particle has one tint. Never dark red (owner: no blood), no round feet, no pair of legs.
out/heavy: fire_blade + fire_edge (laid over the blade: coal, and what glows out of it), fire_wake (the air it cut), fire_eaten (what it
touched burns away like paper), fire_ash (8x8 flakes), fire_dry (ground the heat killed), fire_scar (the line in the ground),
fire_pillar (4x4, the fire gets out), fire_tongue (8x8, a lick that escapes).
python3 fire_textures.py [names]"""
import sys
import numpy as np
from PIL import Image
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


COAL, SOOT, ASH = (np.array(c, float) / 255 for c in ((30, 25, 23), (52, 45, 42), (150, 142, 134)))


def mix(a, b, k):
    return a + (b - a) * k[..., None]


def blade():
    """The blade that holds all the fire: burnt black, flaking (fire_blade), and what glows out of it: a hair-thin edge on both sides
    and a few cracks (fire_edge). Upright, hilt at the top, point at the foot; not tiled."""
    h, w = 1024, 256
    y, x = np.mgrid[0:h, 0:w].astype(float)
    v = y / h
    half = 58 * np.minimum(1, ((1 - v) / 0.09 + 0.02) ** 0.75) + 2.2 * noise((h, w), (9, 2), 3) * smooth(1, 0.95, v)
    # bitten out here and there
    half = half - 13 * np.maximum(0, noise((h, 1), (13, 0), 8) - 1.1)
    e = half - np.abs(x - w / 2)
    n1, n2 = noise((h, w), (26, 7), 5), noise((h, w), (3, 2), 6)
    rgb = mix(np.broadcast_to(COAL, (h, w, 3)), SOOT, np.clip(0.4 + 0.35 * n1 + 0.2 * n2, 0, 1))
    rgb = mix(rgb, ASH, 0.55 * smooth(1.5, 2.3, n2 + 0.6 * n1))
    save('fire_blade.png', rgb, smooth(-1.5, 1.5, e) * np.clip(0.8 + 0.3 * n1 + 0.12 * n2, 0.35, 0.97) * smooth(0, 0.06, v))
    live = np.clip(0.75 + 0.4 * noise((h, w), (30, 60), 11), 0.12, 1.2)
    line = np.exp(-((e - 1) / 2.6) ** 2)
    halo = np.exp(-(np.abs(e) / 17) ** 1.2) * 0.16
    c = np.abs(noise((h, w), (17, 6), 21) + 0.35 * noise((h, w), (4, 3), 22))
    crack = smooth(0.13, 0.0, c) * smooth(-0.1, 0.7, noise((h, w), (40, 18), 23)) * (e > 0)
    t = np.clip(line * np.clip(live - 0.25, 0.05, 1.2) + 1.05 * crack, 0, 1.2)
    rgb = mix(np.broadcast_to(FIRE, (h, w, 3)), HOT, smooth(0.35, 0.7, t)); rgb = mix(rgb, CORE, smooth(0.7, 1.0, t))
    save('fire_edge.png', rgb, np.clip(np.maximum(t, halo * live), 0, 1) * smooth(0.02, 0.14, v))


def wake():
    """Where it cut the air: a hair of white heat on the right, and the air behind it burnt to soot. Drawn along x, saved upright, tiles."""
    h, w = 256, 1024
    y, x = np.mgrid[0:h, 0:w].astype(float)
    wy, wx = warp((h, w), 7, 24, 7)
    v = (y + 0.5 * (wy - y)) / h
    edge = 0.055 + 0.006 * noise((1, w), (0, 30), 3, True)
    streak = nd.map_coordinates(noise((h, w), (5, 60), 4, True), [np.clip(wy, 0, h - 1), wx], order=1, mode='grid-wrap')
    fine = nd.map_coordinates(noise((h, w), (2, 22), 14, True), [np.clip(wy, 0, h - 1), wx], order=1, mode='grid-wrap')
    soot = smooth(0.15, 1.0, 1.15 - 1.5 * (v - edge) + 0.42 * streak + 0.2 * fine) * (v > edge) * smooth(1, 0.6, v)
    line = np.exp(-((v - edge) / 0.011) ** 2)
    warm = np.exp(-np.clip(v - edge, 0, 1) / 0.05) * (v > edge) * np.clip(0.8 + 0.5 * fine, 0, 1)
    r = np.random.default_rng(5); spark = np.zeros((h, w))
    for _ in range(90):
        cy, cx, s = 20 + 200 * r.uniform() ** 1.7, r.uniform(0, w), r.uniform(1.0, 2.6)
        dx = (x - cx + w / 2) % w - w / 2
        spark = np.maximum(spark, np.exp(-((y - cy) / s) ** 2 - (dx / (s * r.uniform(1, 5))) ** 2) * r.uniform(0.6, 1))
    rgb = mix(np.broadcast_to(COAL, (h, w, 3)), SOOT, np.clip(0.4 + 0.4 * fine, 0, 1))
    rgb = mix(rgb, FIRE, np.clip(1.1 * warm, 0, 1)); hot = np.maximum(line, spark)
    rgb = mix(rgb, HOT, smooth(0.2, 0.6, hot)); rgb = mix(rgb, CORE, smooth(0.6, 0.95, line))
    a = np.maximum(np.maximum(0.72 * soot, 0.8 * warm), smooth(0.15, 0.55, hot))
    save('fire_wake.png', np.rot90(rgb, -1), np.rot90(a, -1))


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


def ash():
    """8x8: a handful of flakes that were something a moment ago; their live edges die, they tumble and crumble."""
    n, up = CELL, 3
    m = n * up
    r = np.random.default_rng(4)
    flakes = [dict(p=r.normal(0, 0.1, 2), v=r.normal(0, 0.24, 2), s=0.014 * r.uniform(1, 4.6) ** 1.0 * m, a=r.uniform(0, 6.28), w=r.uniform(-3, 3), f=r.uniform(3, 9), h=r.uniform(0, 6.28), k=r.uniform(0.45, 0.95), sh=[(o, r.uniform(0, 6.28), r.uniform(0.1, 0.34) / o ** 0.55) for o in (1, 2, 3, 5, 8)]) for _ in range(24)]
    y, x = np.mgrid[0:m, 0:m].astype(float)
    grain = noise((m, m), 2.5, 3)
    big = np.zeros((CELL * 8, CELL * 8, 4))
    for i in range(64):
        u = i / 63; rgb = np.zeros((m, m, 3)); al = np.zeros((m, m))
        for f in flakes:
            cx, cy = m / 2 + m * (f['p'][0] + f['v'][0] * (1 - (1 - u) ** 2)), m / 2 + m * (f['p'][1] + f['v'][1] * (1 - (1 - u) ** 2) + 0.05 * u * u)
            t = f['a'] + f['w'] * u; c, s = np.cos(t), np.sin(t)
            X, Y = (x - cx) * c + (y - cy) * s, -(x - cx) * s + (y - cy) * c
            thin = 0.16 + 0.84 * abs(np.sin(f['h'] + f['f'] * u))
            Y = Y / thin
            a = np.arctan2(Y, X); size = f['s'] * (1 - 0.9 * smooth(f['k'] - 0.3, f['k'] + 0.05, u))
            e = size * (1 + sum(q * np.sin(o * a + z) for o, z, q in f['sh'])) - np.hypot(X, Y) + 1.2 * grain
            heat = 1 - smooth(0, (0.75 if f['k'] > 0.87 else 0.3) * f['k'], u) # most are cold at once, a few stay alive
            body = mix(np.broadcast_to(COAL, (m, m, 3)), ASH, np.clip(0.18 + 0.55 * u + 0.12 * grain, 0, 1))
            rim = np.exp(-(e / (1.5 + 2.2 * heat)) ** 2) * heat * smooth(-0.35, 0.8, np.cos(a - f['h'] - 2 * u)) # it eats in from one side, never an outline
            body = mix(body, FIRE, np.clip(1.3 * rim, 0, 1)); body = mix(body, HOT, smooth(0.45, 0.9, rim))
            q = smooth(-0.8, 0.8, e)
            rgb = mix(rgb, body, q); al = np.maximum(al, q)
        pre = (rgb * al[..., None]).reshape(n, up, n, up, 3).mean((1, 3)); q = al.reshape(n, up, n, up).mean((1, 3))
        j, k = divmod(i, 8)
        big[j * n:(j + 1) * n, k * n:(k + 1) * n] = np.dstack([np.where(q[..., None] > 1e-3, pre / np.maximum(q[..., None], 1e-3), SOOT), q])
    e = np.minimum(np.arange(n), np.arange(n)[::-1]) / 4.0; e = np.tile(np.clip(np.minimum.outer(e, e), 0, 1), (8, 8))
    save('fire_ash.png', big[..., :3], big[..., 3] * e)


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
    alpha = 0.88 * smooth(lobe, lobe - 0.34, d) * smooth(0.84, 0.66, d)
    for _ in range(520):
        q, at, long, wide = r.uniform(0, np.pi), r.normal(0, 0.27, 2), r.uniform(8, 24), r.uniform(0.8, 1.5)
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


def slash():
    """The last cut, left hanging in the air: white hot along the leading side, burning to threads behind it. Upright, not tiled."""
    h, w = 1024, 256
    y, x = np.mgrid[0:h, 0:w].astype(float)
    v = y / h
    belly = np.clip(np.sin(np.pi * v), 0, 1) ** 0.62 # pointed at both ends, fullest in the middle
    edge = 214 - 5 * noise((h, 1), (30, 0), 3) * belly
    back = (edge - x) # how far behind the leading side
    thick = 8 + 118 * belly
    q = back / thick
    n1, n2, n3 = noise((h, w), (30, 5), 4), noise((h, w), (10, 3), 5), noise((h, w), (70, 9), 6)
    heat = smooth(-0.03, 0.03, q) * (1.18 - 1.25 * np.maximum(q, 0) ** 0.8 + 0.2 * n1 * smooth(0.12, 0.6, q) + 0.1 * n2 * smooth(0.1, 0.4, q))
    heat -= 0.55 * smooth(0.25, 0.8, q) * smooth(-0.3, 0.9, n3)
    heat = np.where(q < -0.03, 0, np.clip(heat, 0, 1.2)) * smooth(0, 0.05, belly)
    stops = [(0.0, (120, 34, 10)), (0.2, (214, 74, 12)), (0.42, (250, 122, 30)), (0.66, (255, 178, 92)), (0.86, (255, 240, 224)), (1.0, (255, 253, 250))]
    rgb = np.stack([np.interp(heat, [k[0] for k in stops], [k[1][c] / 255 for k in stops]) for c in range(3)], -1)
    halo = 0.35 * np.exp(-(np.maximum(-q, 0) * thick / 13) ** 1.2) * (q < 0) * belly
    save('fire_slash.png', np.where((q < 0)[..., None], FIRE, rgb), np.clip(np.maximum(smooth(0.06, 0.34, heat), halo), 0, 1))


def flame(t, height, u):
    """Colour by heat and height: white only at the foot, orange, deep orange, and smoke at the tips. No outline."""
    h = np.clip(t, 0, 1.15) * (1.12 - 0.72 * smooth(0.02, 0.62, height)) - 0.22 * smooth(0.45, 0.95, u)
    stops = [(0.0, (58, 36, 30)), (0.14, (128, 44, 14)), (0.3, (214, 78, 12)), (0.52, (250, 118, 22)), (0.76, (255, 166, 62)), (0.97, (255, 236, 214)), (1.12, (255, 251, 244))]
    rgb = np.stack([np.interp(h, [s[0] for s in stops], [s[1][c] / 255 for s in stops]) for c in range(3)], -1)
    thin = 0.1 + 0.14 * smooth(0.25, 0.8, height) # the tips are torn smoke, not cut paper
    return rgb, smooth(0.1, 0.1 + thin, t) * (1 - 0.3 * smooth(0.45, 0.9, height) * smooth(0.7, 0.2, t))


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
        t -= smooth(0.42, 0.95, u) * (0.75 + 0.42 * risen(B, far * 0.9)) * smooth(0, 0.3, t)
        low = 1.05 * smooth(0.5, 1.02, u)
        t -= 1.5 * smooth(low + 0.05, low - 0.09, V + 0.05 * risen(B, far)) * (u > 0.45)
        t -= 0.8 * smooth(0.035, 0.0, V + 0.006 * B[:n]) # ragged foot
        rgb, a = flame(np.clip(t, 0, 1.2), V, u)
        pre = (rgb * a[..., None]).reshape(c, 2, c, 2, 3).mean((1, 3)); q = a.reshape(c, 2, c, 2).mean((1, 3))
        j, k = divmod(i, 4)
        big[j * c:(j + 1) * c, k * c:(k + 1) * c] = np.dstack([np.where(q[..., None] > 1e-3, pre / np.maximum(q[..., None], 1e-3), FIRE), q * e])
    save('fire_pillar.png', big[..., :3], big[..., 3])


if __name__ == '__main__':
    for w in sys.argv[1:] or ['tongue', 'blade', 'wake', 'eaten', 'ash', 'dry', 'slash', 'pillar']:
        globals()[w]()
