"""Paints the pictures of the heavy storm strike: python3 storm_textures.py (writes out/heavy/*.png). Own work, all made of numbers.
White masks on nothing, tinted in the game (StrikeComboData.stormHeavy). Bolts and arcs run top to bottom, as a Beam lays them."""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as blur, map_coordinates, zoom
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out', 'heavy')
os.makedirs(OUT, exist_ok=True)
S = 2 # painted this much larger


def save(name, alpha, shade=None):
    alpha = np.clip(alpha, 0, 1)
    grey = np.ones_like(alpha) if shade is None else np.clip(shade, 0, 1)
    Image.fromarray((np.dstack([grey] * 3 + [alpha]) * 255 + .5).astype('u1'), 'RGBA').save(os.path.join(OUT, name), optimize=True)
    print(name, alpha.shape[::-1], 'covered %.0f%%' % (100 * (alpha > .04).mean()))


def jag(rng, a, b, rough, splits):
    """A broken line from a to b: every piece is bent in the middle, by less each time."""
    p = [np.array(a, float), np.array(b, float)]
    for i in range(splits):
        q = [p[0]]
        for u, v in zip(p, p[1:]):
            d = v - u
            m = u + d * rng.uniform(.35, .65) + np.array([-d[1], d[0]]) * rng.uniform(-1, 1) * rough * (.8 ** i)
            q += [m, v]
        p = q
    return np.array(p)


class Sheet:
    """Lines whose width runs out to a point, drawn hard; light() gives them their glow."""
    def __init__(self, w, h):
        self.im = Image.new('L', (w * S, h * S), 0); self.d = ImageDraw.Draw(self.im); self.w, self.h = w, h
    def line(self, p, w0, w1, value=255):
        n = len(p) - 1
        for i in range(n):
            a, b = p[i] * S, p[i + 1] * S; wa, wb = [S * (w0 + (w1 - w0) * (i + k) / n) / 2 for k in (0, 1)]
            d = b - a; l = np.hypot(*d)
            if l < 1e-6: continue
            m = np.array([-d[1], d[0]]) / l
            self.d.polygon([tuple(a + m * wa), tuple(b + m * wb), tuple(b - m * wb), tuple(a - m * wa)], fill=value)
            if wb > .7: self.d.ellipse([*(b - wb), *(b + wb)], fill=value)
    def tree(self, rng, p, width, depth, spread, share=.45, rate=.5, value=255, end=.25):
        """The line p with branches that leave it forward, each with its own."""
        self.line(p, width, width * end, value)
        if depth == 0: return
        total = np.linalg.norm(p[-1] - p[0]); n = len(p) - 1
        for i in range(1, n):
            if rng.random() > rate: continue
            d = p[min(i + 1, n)] - p[i - 1]; d /= max(np.hypot(*d), 1e-6)
            a = rng.choice([-1, 1]) * rng.uniform(*spread); c, s = np.cos(a), np.sin(a)
            way = np.array([d[0] * c - d[1] * s, d[0] * s + d[1] * c])
            q = jag(rng, p[i], p[i] + way * total * share * rng.uniform(.35, 1) * (1 - .55 * i / n), .28, 4)
            self.tree(rng, q, width * (1 - (1 - end) * i / n) * .55, depth - 1, spread, share, rate * .6, value, .1)
    def mask(self): return np.asarray(self.im.resize((self.w, self.h), Image.LANCZOS), float) / 255


def light(m, near=2.2, far=10, g1=.75, g2=.6): return 1 - (1 - m) * (1 - np.clip(blur(m, near) * g1, 0, 1)) * (1 - np.clip(blur(m, far) * g2 * 2, 0, 1))


def edges(a, x=.1, y=0.):
    h, w = a.shape; u, v = np.linspace(0, 1, w), np.linspace(0, 1, h)
    if x: a = a * np.clip(np.minimum(u, 1 - u) / x, 0, 1)[None] ** .7
    if y: a = a * np.clip(np.minimum(v, 1 - v) / y, 0, 1)[:, None] ** .7
    return a


def noise(rng, size, cells, octaves=5, wrap=(True, True)):
    out, amp = np.zeros(size), 1.; total = 0
    for o in range(octaves):
        n = [max(1, int(round(c * 2 ** o))) for c in cells]; g = rng.random(n)
        yy = np.arange(size[0]) / size[0] * n[0]; xx = np.arange(size[1]) / size[1] * n[1]
        out += amp * map_coordinates(g, np.meshgrid(yy, xx, indexing='ij'), order=3, mode='grid-wrap'); total += amp; amp *= .5
    return out / total


def bolts():
    for name, seed in (('a', 5), ('b', 23)):
        rng = np.random.default_rng(seed); s = Sheet(512, 1024)
        p = jag(rng, (256 + rng.uniform(-60, 60), 0), (256, 1023), .13, 6); p[:, 0] = np.clip(p[:, 0], 120, 392)
        s.tree(rng, p, 17, 3, (.35, .95), .5, .17, end=.8)
        q = jag(rng, p[14] , (256, 1023), .16, 5); s.tree(rng, q, 6, 1, (.3, .9), .3, .2) # a second channel beside the first
        save('storm_bolt_%s.png' % name, edges(light(s.mask(), 2.4, 13), .09))


def arcs():
    for name, seed in (('a', 3), ('b', 14)):
        rng = np.random.default_rng(seed); s = Sheet(256, 1024)
        p = jag(rng, (128, 6), (128, 1017), .13, 6); p[:, 0] = np.clip(p[:, 0], 40, 216)
        s.tree(rng, p, 15, 2, (.4, 1.1), .28, .22, end=.35)
        save('storm_arc_%s.png' % name, edges(light(s.mask(), 2.5, 9), .1, .015))


def cut():
    """The body of the cut, along v: a torn storm cloud (dark in the game) and, in the second picture, the lightning inside it. u = 1 is the blade's edge."""
    rng = np.random.default_rng(8); h, w = 1024, 256
    n = noise(rng, (h, w), (6, 2), 6); f = noise(rng, (h, w), (14, 3), 5); u = np.linspace(0, 1, w)[None]
    n = (n - n.mean()) / n.std(); f = (f - f.mean()) / f.std()
    body = np.clip((u * 1.55 - .42 + .2 * n + .1 * f) * 2.2, 0, 1) * np.clip((1 - u) / .03, 0, 1)
    shade = np.clip(.62 + .2 * f + .18 * n, .25, 1)
    save('storm_cut_cloud.png', body, shade)
    s = Sheet(w, h)
    for k in range(3): # three copies: the ends meet
        rng = np.random.default_rng(31)
        for x, wide in ((205, 6), (150, 3.6), (100, 2.4)):
            p = jag(rng, (x, 0), (x, h), .05, 6); p[-1, 0] = p[0, 0]; p = p + [0, (k - 1) * h]
            s.tree(rng, p, wide, 2, (.35, 1.2), .13, .3, end=1)
    save('storm_cut_veins.png', edges(light(s.mask(), 2, 7), .06))


def scorch():
    rng = np.random.default_rng(12); s = Sheet(1024, 1024); c = np.array([512., 512.])
    for i in range(11):
        a = (i + rng.uniform(-.3, .3)) / 11 * 2 * np.pi; r = rng.uniform(330, 492)
        p = jag(rng, c, c + r * np.array([np.cos(a), np.sin(a)]), .13, 5)
        s.tree(rng, p, rng.uniform(11, 17), 4, (.35, .9), .5, .3, end=.12)
    m = s.mask(); y, x = np.mgrid[:1024, :1024]; d = np.hypot(x - 512, y - 512) / 512
    save('storm_scorch.png', light(m, 2.2, 9) * np.clip((1 - d) / .06, 0, 1))
    n = noise(rng, (512, 512), (5, 5), 6); n = (n - n.mean()) / n.std(); f = noise(rng, (512, 512), (22, 22), 4); f = (f - f.mean()) / f.std()
    d = d[::2, ::2]; roots = blur(m, 5)[::2, ::2]
    a = np.clip((.72 - d + .1 * n + .05 * f) * 3, 0, 1) * np.clip((1 - d) / .1, 0, 1) * np.clip(.62 + .14 * f, 0, 1)
    save('storm_char.png', np.clip(a + roots * 1.1 * np.clip((1 - d) / .1, 0, 1), 0, .95))


def ring():
    rng = np.random.default_rng(4); s = Sheet(512, 512); c = np.array([256., 256.])
    for r0, wide in ((222, 7), (214, 3.5), (228, 3)):
        t = np.linspace(0, 2 * np.pi, 97); r = r0 + rng.uniform(-9, 9, 97); r[-1] = r[0]
        p = c + np.stack([np.cos(t), np.sin(t)], 1) * r[:, None]; s.line(p, wide, wide)
        for i in rng.choice(96, 16, replace=False):
            d = (p[i] - c) / r[i]; q = jag(rng, p[i], p[i] - d * rng.uniform(25, 85) + np.array([-d[1], d[0]]) * rng.uniform(-40, 40), .25, 4); s.tree(rng, q, wide * .7, 1, (.3, 1), .4, .3, end=.1)
    y, x = np.mgrid[:512, :512]; d = np.hypot(x - 256, y - 256) / 256
    fill = np.clip((d - .45) / .42, 0, 1) ** 2.4 * (d < .9) * .16
    save('storm_ring.png', np.clip(light(s.mask(), 2.2, 9) + blur(fill, 5), 0, 1) * np.clip((1 - d) / .04, 0, 1))


def burst():
    """4x4 frames: a star of lightning that is there at once, lets go of its middle and thins out."""
    big = np.zeros((1024, 1024)); C = 256; rng0 = np.random.default_rng(9); ways = [(i + rng0.uniform(-.3, .3)) / 11 * 2 * np.pi for i in range(11)]; long = [rng0.uniform(.55, 1) for _ in ways]
    y, x = np.mgrid[:C, :C]; d = np.hypot(x - 128, y - 128) / 128
    for f in range(16):
        u = f / 15; s = Sheet(C, C); c = np.array([128., 128.]); rng = np.random.default_rng(100 + f // 2); out = 1 - (1 - min(1, .8 + u * 1.3)) ** 2
        for a, l in zip(ways, long):
            w = np.array([np.cos(a), np.sin(a)]); r1 = 118 * l * out; r0 = r1 * np.clip(u * 1.15 - .04, 0, .93)
            p = jag(rng, c + w * r0, c + w * r1, .12, 4); wide = (24 if f < 2 else 13) * (1 - u) ** 1.1 * l + 1.
            s.line(p, wide, .4) if f < 2 else s.tree(rng, p, wide, 1, (.4, 1), .4, .25, end=.1)
        m = light(s.mask(), 1.4, 5); core = np.exp(-(d / (.4 * (1 - u) ** 1.5 + .02)) ** 2) * (1 - u) ** .7
        big[f // 4 * C:f // 4 * C + C, f % 4 * C:f % 4 * C + C] = np.clip(m * (1 - u ** 3) + core * 1.3, 0, 1) * np.clip((1 - d) / .06, 0, 1)
    save('storm_burst.png', big)


def smoke():
    """4x4 frames of one billow: a real little cloud in three dimensions, lit from above, that swells, rolls and is eaten away."""
    N, C = 144, 256; rng = np.random.default_rng(21); A, B = np.zeros((1024, 1024)), np.zeros((1024, 1024))
    ax = (np.arange(N) + .5) / N * 2 - 1; y, x, z = np.meshgrid(ax, ax, ax[::2], indexing='ij')
    grids = [rng.random((12, 12, 12)) for _ in range(5)]
    def field(X, Y, Z, k0, puffy):
        out, amp, total = 0, 1., 0.
        for o, g in enumerate(grids):
            k = k0 * 2 ** o; v = map_coordinates(g, [Y * k + 5, X * k + 5, Z * k + 5], order=1, mode='grid-wrap'); out = out + amp * (1 - np.abs(2 * v - 1) if puffy else v); total += amp; amp *= .52
        return out / total
    warp = [field(x, y, z, 1.3, False) - .5, field(z, x, y, 1.3, False) - .5]
    for f in range(16):
        u = f / 15; grow = .66 + .3 * (1 - (1 - u) ** 2); cs, sn = np.cos(u * .5), np.sin(u * .5)
        X, Y, Z = (x + .5 * warp[0]) / grow, (y + .5 * warp[1]) / grow, z / grow; X, Y = X * cs - Y * sn, X * sn + Y * cs
        n = field(X, Y + .1 * u, Z, 1.9, True); r = np.sqrt(X * X + Y * Y + Z * Z)
        rho = np.clip((1.02 - r - 1.5 * (1 - n) + .42 - 1.05 * u ** 1.7) * 7, 0, 1) * np.clip((1 - np.maximum(np.abs(x), np.abs(y))) / .1, 0, 1)
        rho = rho * (22 * (1 - .55 * u)); dz = 2 / (N // 2); dy = 2 / N
        above = np.exp(-np.cumsum(rho, 0) * dy * .55); side = np.exp(-np.cumsum(rho, 1) * dy * .8); light_ = .2 + .62 * above + .18 * side
        through = np.exp(-np.cumsum(rho, 2) * dz); before = np.concatenate([np.ones_like(through[..., :1]), through[..., :-1]], 2); w = before - through
        a = w.sum(2); c = (w * light_).sum(2) / np.maximum(a, 1e-4); a, c = zoom(a, C / N, order=1), zoom(blur(c, .5), C / N, order=1)
        sl = np.s_[f // 4 * C:f // 4 * C + C, f % 4 * C:f % 4 * C + C]; A[sl] = a * .97; B[sl] = np.clip((c - .18) * 1.1 + .16, .2, 1)
    save('storm_smoke.png', A, B)


if __name__ == '__main__':
    import sys
    for f in (bolts, arcs, cut, scorch, ring, burst, smoke):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]: f()
