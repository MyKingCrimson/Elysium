"""Pictures of the heavy fire strike (StrikeFire.lua), simulated: a gas that burns, rises and tears. In their own colours, because a
particle has one tint and a flame has four tones. Never dark red (owner: no blood), no round feet, no pair of legs.
out/heavy: fire_tongue (8x8, a lick torn off upward), fire_burst (8x8, a blaze that opens and is eaten from inside), fire_band (tiles
along the cut), fire_rim (the burning edge on the ground), fire_char (what it leaves), fire_veins (embers in the ash), fire_rope (a flame that leaps, tiles).
python3 fire_textures.py [tongue burst band rim char veins rope]"""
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


def burst(seed=4, name='fire_burst.png'):
    n = 256
    g = Gas(n, 11, 0.012, 0.1, 0.0035)
    cy, cx = n * 0.54, n * 0.5
    dx, dy = g.x - cx, g.y - cy
    d, a = np.hypot(dx, dy) + 1e-6, np.arctan2(dy, dx)
    r = np.random.default_rng(seed)
    arms = np.zeros_like(a)
    for k in range(21): # few, wide, of very different length; the longest go up
        at, w = 2 * np.pi * (k + r.uniform(-0.6, 0.6)) / 21, r.uniform(0.06, 0.2)
        s = r.uniform(0.15, 1) ** 1.6 * (0.8 - 0.35 * np.sin(at))
        arms = np.maximum(arms, s * np.exp(-(np.angle(np.exp(1j * (a - at))) / w) ** 2))
    grain = noise((n, n), 3, 9)
    g.t = smooth(n * 0.16, n * 0.09, d - n * 0.13 * arms + 3 * grain) * (0.95 + 0.12 * grain)
    push = np.clip(d / (n * 0.1), 0, 1.4) * (0.1 + 0.8 * arms) * smooth(n * 0.4, n * 0.1, d)
    g.u, g.v = dx / d * push + noise((n, n), 10, seed + 50) * 1.1, dy / d * push + noise((n, n), 10, seed + 90) * 1.1
    eat = noise((n, n), 11, 8) * 0.55 + noise((n, n), 4, 7) * 0.3
    frames, size = [], 1.0
    for i in range(64):
        for s in range(2):
            g.curl = 0.3
            g.step()
            z = 1 + 0.055 * np.exp(-(i + s / 2) / 6) # burning gas takes more room: fast at first
            c = [(g.y - cy) / z + cy, (g.x - cx) / z + cx]
            g.t, g.u, g.v = (nd.map_coordinates(q, c, order=o, mode='constant') for q, o in ((g.t, 3), (g.u, 1), (g.v, 1)))
        # it eats itself from the inside: holes open near its heart and run outward
        gone = smooth(2, 56, i) * 3.3 - 1.75 - (d / (n * 0.5)) * 0.55
        frames.append(np.clip(g.t, 0, 1.1) - 1.1 * smooth(-0.25, 0.3, gone + eat * 0.8) - smooth(4, 26, i) * 0.34 * smooth(0.05, 0.5, d / n + 0.05 * eat))
    sheet([np.clip(f, 0, 1.2) for f in frames], name)


def warp(shape, seed, scale, amount):
    y, x = np.mgrid[0:shape[0], 0:shape[1]].astype(float)
    return y + noise(shape, scale, seed, True) * amount, x + noise(shape, scale, seed + 1, True) * amount


def band():
    """The flames a cut drags behind it: the top edge is the blade's way, licks hang back from it. Drawn along x, saved upright, tiles."""
    h, w = 256, 1024
    y, x = np.mgrid[0:h, 0:w].astype(float)
    v = y / h
    r = np.random.default_rng(21)
    t = np.zeros((h, w))
    for k in range(64):
        at, long, wide = r.uniform(0, w), r.uniform(0.22, 0.95) ** 1.3, r.uniform(12, 34)
        # each lick leans back along the cut and is drawn to a point
        lean = 130 * v ** 1.4 + 14 * np.sin(v * 9 + k)
        off = (x - at + lean + w / 2) % w - w / 2
        u = np.clip(v / long, 0, 1.3)
        t = np.maximum(t, (1.12 - 0.55 * u) * (1 - (off / (wide * np.clip(1 - u, 0.001, 1) ** 0.8 + 1)) ** 2) * (u < 1))
    t = np.maximum(t, 1.15 * (1 - (v / 0.13) ** 2))
    wy, wx = warp((h, w), 5, 16, 7)
    wy2, wx2 = warp((h, w), 9, 5, 2.2)
    t = nd.map_coordinates(np.clip(t, 0, 1.2), [np.clip(wy + wy2 - y, 0, h - 1), wx + wx2 - x], order=1, mode='grid-wrap')
    t += 0.13 * noise((h, w), (5, 14), 12, True) * smooth(0.02, 0.2, v) * smooth(0.1, 0.4, t)
    t *= smooth(0, 0.03, v)
    rgb, a = paint(t, 0.2)
    a = a * smooth(1, 0.94, v)
    save('fire_band.png', np.rot90(rgb, -1), np.rot90(a, -1)) # upright: the blade's way on the right, the newest end at the foot


def rope():
    """A flame that leaps: a hot core with licks torn back on both sides. Drawn along x, saved upright, tiles."""
    h, w = 256, 1024
    y, x = np.mgrid[0:h, 0:w].astype(float)
    c = h / 2 + 16 * np.sin(x / w * 4 * np.pi) + 9 * np.sin(x / w * 10 * np.pi + 1)
    v = np.abs(y - c) / (h / 2)
    r = np.random.default_rng(33)
    t = 1.1 * (1 - (v / 0.3) ** 2)
    for k in range(74):
        at, long, wide, side = r.uniform(0, w), 0.2 + 0.72 * r.uniform(0, 1) ** 1.6, r.uniform(16, 44), r.choice([-1, 1])
        lean = 230 * v ** 1.3 + 12 * np.sin(v * 9 + k)
        off = (x - at + lean + w / 2) % w - w / 2
        u = np.clip(v / long, 0, 1.3)
        t = np.maximum(t, (1.05 - 0.62 * u) * (1 - (off / (wide * np.clip(1 - u, 0.001, 1) ** 0.8 + 1)) ** 2) * (u < 1) * ((y - c) * side > -4))
    wy, wx = warp((h, w), 5, 16, 8)
    wy2, wx2 = warp((h, w), 9, 5, 2.5)
    t = nd.map_coordinates(np.clip(t, 0, 1.2), [np.clip(wy + wy2 - y, 0, h - 1), wx + wx2 - x], order=1, mode='grid-wrap')
    t += 0.13 * noise((h, w), (5, 14), 12, True) * smooth(0.1, 0.4, t)
    rgb, a = paint(t, 0.2)
    a = a * smooth(1, 0.93, np.abs(y - h / 2) / (h / 2))
    save('fire_rope.png', np.rot90(rgb, -1), np.rot90(a, -1)) # a beam runs down its picture: the head is at the foot


def ring_heat(n, seed, r0, rough):
    """A closed ragged line round the middle: distance to it, positive outside."""
    y, x = np.mgrid[0:n, 0:n].astype(float)
    dx, dy = x - n / 2, y - n / 2
    return np.hypot(dx, dy) - n * r0 - noise((n, n), n * 0.045, seed) * n * rough - noise((n, n), n * 0.014, seed + 1) * n * rough * 0.45


def rim():
    """The edge that eats on, from above: a thin line of embers, broken and uneven, with here and there a lick over what is burnt."""
    n = 1024
    q = ring_heat(n, 31, 0.4, 0.028) + 5 * noise((n, n), 5, 41)
    y, x = np.mgrid[0:n, 0:n].astype(float)
    a = np.arctan2(y - n / 2, x - n / 2)
    r = np.random.default_rng(6)
    deep, live = np.zeros_like(q) + 5.0, np.zeros_like(q)
    for k in range(46):
        at, wd, s = r.uniform(-np.pi, np.pi), r.uniform(0.02, 0.07), r.uniform(0.2, 1) ** 2
        near = np.exp(-(np.angle(np.exp(1j * (a - at - (q + 30) * 0.0016))) / wd) ** 2)
        deep, live = np.maximum(deep, 5 + 46 * s * near), np.maximum(live, near * (0.45 + 0.55 * s))
    t = np.where(q > 0, 1 - q / 4.5, 1 + q / deep) * (0.3 + 0.62 * live) + 0.09 * noise((n, n), 4, 40) - 0.06
    t = np.where(live < 0.22 + 0.16 * noise((n, n), 14, 42), 0, t) # out in many places
    im, al = paint(t, 0.2)
    pre = (im * al[..., None]).reshape(n // 2, 2, n // 2, 2, 3).mean((1, 3)); al = al.reshape(n // 2, 2, n // 2, 2).mean((1, 3))
    save('fire_rim.png', np.where(al[..., None] > 1e-3, pre / np.maximum(al[..., None], 1e-3), HOT), al)


def char():
    """Burnt grass: matt, ragged, thin at the edge where single blades caught; charred blades still stand, ash lies in the hollows."""
    from PIL import ImageDraw
    n = 1024
    q = ring_heat(n, 31, 0.4, 0.028)
    soil = noise((n, n), 14, 51) * 0.5 + noise((n, n), 4, 52) * 0.35 + noise((n, n), 1.5, 55) * 0.3
    g = 0.085 + 0.022 * soil
    a = smooth(6, -60, q + 26 * noise((n, n), 7, 53) + 12 * noise((n, n), 3, 56)) * 0.93
    rgb = np.dstack([g * 1.18, g, g * 0.86])
    ash = smooth(1.15, 2.1, noise((n, n), 22, 57) * 0.75 + noise((n, n), 3, 58) * 0.6) * smooth(0, -40, q) * 0.8
    rgb += (np.array([0.42, 0.4, 0.385]) - rgb) * ash[..., None]
    im = Image.fromarray((np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)]) * 255).astype('uint8'), 'RGBA')
    d = ImageDraw.Draw(im); r = np.random.default_rng(59)
    for _ in range(2300): # blades, bent any way, dark ones and a few burnt grey; past the edge too, singed
        t, m = r.uniform(0, 2 * np.pi), np.sqrt(r.uniform(0, 1)) * 0.455 * n
        x, y = n / 2 + np.cos(t) * m, n / 2 + np.sin(t) * m
        if q[int(y), int(x)] > 16 and r.random() < 0.8: continue
        w, l, b = r.uniform(-0.9, 0.9) - np.pi / 2, r.uniform(9, 30), r.uniform(-0.7, 0.7)
        k = r.uniform(0.02, 0.07) if r.random() < 0.8 else r.uniform(0.16, 0.26)
        c = tuple(int(255 * v) for v in (k * 1.2, k, k * 0.85)) + (int(r.uniform(190, 255)),)
        p1 = (x + np.cos(w) * l * 0.55, y + np.sin(w) * l * 0.55); p2 = (p1[0] + np.cos(w + b) * l * 0.5, p1[1] + np.sin(w + b) * l * 0.5)
        nx, ny = -np.sin(w) * 1.9, np.cos(w) * 1.9
        d.polygon([(x - nx, y - ny), (p1[0] - nx * .7, p1[1] - ny * .7), p2, (p1[0] + nx * .7, p1[1] + ny * .7), (x + nx, y + ny)], fill=c)
    o = np.asarray(im.resize((n // 2, n // 2), Image.LANCZOS), float) / 255
    save('fire_char.png', o[..., :3], o[..., 3])


def veins():
    """Embers scattered in the ash: small, uneven, most of them the end of a burnt blade."""
    from PIL import ImageDraw
    n = 1024
    q = ring_heat(n, 31, 0.4, 0.028)
    r = np.random.default_rng(61)
    im = Image.new('L', (n, n)); d = ImageDraw.Draw(im)
    where = noise((n, n), 34, 63) # they lie in nests
    for _ in range(5200):
        x, y = r.uniform(0, n, 2)
        if q[int(y), int(x)] > -14 or where[int(y), int(x)] < r.uniform(0.2, 2.6): continue
        w, l = r.uniform(0, np.pi), r.uniform(2, 9) * r.uniform(0.4, 1.2)
        h = int(255 * r.uniform(0.35, 1) ** 1.3); s = r.uniform(1, 2.6)
        d.line([(x, y), (x + np.cos(w) * l, y + np.sin(w) * l)], fill=h, width=int(s + 0.5))
    m = np.asarray(im, float) / 255
    t = nd.gaussian_filter(m, 0.8) * 1.15; glow = np.clip(nd.gaussian_filter(m, 7) * 2.6, 0, 0.4)
    rgb, a = paint(t, 0.15)
    al = np.maximum(a, glow); rgb = np.where((a > glow)[..., None], rgb, FIRE)
    pre = (rgb * al[..., None]).reshape(n // 2, 2, n // 2, 2, 3).mean((1, 3)); al = al.reshape(n // 2, 2, n // 2, 2).mean((1, 3))
    save('fire_veins.png', np.where(al[..., None] > 1e-3, pre / np.maximum(al[..., None], 1e-3), FIRE), al)


if __name__ == '__main__':
    for w in sys.argv[1:] or ['tongue', 'burst', 'band', 'rim', 'char', 'veins', 'rope']:
        globals()[w]()
