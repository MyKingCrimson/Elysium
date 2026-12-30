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


def angular(rng, a, b, n, rough):
    """The storm's own hand: a few long straight pieces with hard corners, no two alike."""
    a, b = np.array(a, float), np.array(b, float); d = b - a; side = np.array([-d[1], d[0]]); turn = rng.choice([-1, 1])
    at = np.cumsum(rng.uniform(.45, 1.55, n)); at = at / at[-1]; p = [a]
    for i in range(n - 1):
        p.append(a + d * at[i] + side * turn * rough * rng.uniform(.25, 1.5)); turn = -turn if rng.random() < .8 else turn
    return np.array(p + [b])


def twigs(s, rng, p, width, long, rate, lean):
    """Short straight branches off the corners of a line, each with one kink, always onward."""
    for i in range(1, len(p) - 1):
        if rng.random() > rate: continue
        d = p[i] - p[i - 1]; d /= np.hypot(*d); e = p[i + 1] - p[i]; out = np.sign(d[0] * e[1] - d[1] * e[0]) * -1 # out of the corner, where the line would have gone on
        a = out * rng.uniform(.5, 1) * lean; way = np.array([d[0] * np.cos(a) - d[1] * np.sin(a), d[0] * np.sin(a) + d[1] * np.cos(a)]); l = long * rng.uniform(.5, 1)
        s.line(np.array([p[i], p[i] + way * l * .55, p[i] + way * l * .55 + d * l * .45]), width, .6)


def bolts():
    """One leg of the bolt, from bend to bend. a: the whole of it with its branches; b: the hard core alone, on the same road."""
    for name in 'ab':
        rng = np.random.default_rng(77); s = Sheet(256, 1024); p = angular(rng, (128, 0), (128, 1023), 4, .075); s.line(p, 40 if name == 'a' else 19, 40 if name == 'a' else 19)
        if name == 'a':
            twigs(s, rng, p, 12, 230, .55, .6)
        save('storm_bolt_%s.png' % name, edges(light(s.mask(), 1.6, 6, .7, .3) if name == 'a' else light(s.mask(), 1.2, 2, .4, 0), .05))


def arcs():
    rng = np.random.default_rng(6); s = Sheet(256, 1024)
    p = angular(rng, (128, 6), (128, 1017), 6, .055); s.line(p, 20, 4); twigs(s, rng, p, 7, 170, .7, .8)
    save('storm_arc_a.png', edges(light(s.mask(), 2, 6, .7, .35), .06, .01))


def wedge(s, p, q, h, t):
    """A stylus wedge as in the approved signs: head at p, tail ends at q; h half its head, t half its tail."""
    p, q = np.array(p, float), np.array(q, float); l = np.hypot(*(q - p)); x = (q - p) / l; y = np.array([-x[1], x[0]]); n = min(h * 2, l * .5)
    u = np.linspace(0, 1, 9)[:, None]; top = (1 - u) ** 2 * [0, h] + 2 * u * (1 - u) * [n * .45, t * 1.3] + u ** 2 * [n * 1.25, t]; back = (1 - u) ** 2 * [0, -h] + 2 * u * (1 - u) * [h * .22, 0] + u ** 2 * [0, h]
    pts = np.concatenate([back, top, [[l, t * .45], [l, -t * .45]], top[::-1] * [1, -1]])
    s.d.polygon([tuple((p + x * a + y * b) * S) for a, b in pts], fill=255)


def mark():
    """What a light hit leaves hanging: one wedge of the storm's sign, splintered at its tail."""
    rng = np.random.default_rng(2); s = Sheet(256, 512); wedge(s, (128, 24), (128, 280), 44, 13)
    s.line(np.array([[128, 250], [104, 322], [150, 372], [120, 506]], float), 22, 2)
    for x, y, a in ((108, 322, -1), (148, 372, 1)): s.line(np.array([[x, y], [x + a * 44, y + 40], [x + a * 50, y + 92]], float), 9, .6)
    save('storm_mark.png', edges(light(s.mask(), 2, 7, .6, .35), .05, .02))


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
        p = angular(rng, (208, 0), (208, h), 12, .022); p = p + [0, (k - 1) * h]; s.line(p, 11, 11) # one line, and from it a few that reach into the cloud
        for i in range(1, 12, 2):
            q = angular(rng, p[i], p[i] + [-rng.uniform(90, 165), -rng.uniform(60, 150)], 4, .12); s.line(q, 7, .8)
    save('storm_cut_veins.png', edges(light(s.mask(), 2, 7), .06))


def scorch():
    """The sign the storm leaves in the ground: the bolt with its sparks, as approved for the storm's seal; and the burnt earth round it."""
    s = Sheet(1024, 1024); k = 5.4
    at = lambda x, y: (512 + x * k, 512 + y * k)
    for m in (1, -1):
        wedge(s, at(20 * m, -80 * m), at(-24 * m, 6 * m), 17 * k, 5.5 * k); wedge(s, at(60 * m, -52 * m), at(44 * m, -22 * m), 12 * k, 4 * k); wedge(s, at(74 * m, -14 * m), at(50 * m, -2 * m), 11 * k, 3.6 * k)
    s.line(np.array([at(-26, 7), at(26, -7)]), 11 * k * .75, 11 * k * .75)
    m = s.mask(); rng = np.random.default_rng(12)
    inner = np.clip((blur(m, 9) - .72) * 9, 0, 1); crack = noise(rng, (1024, 1024), (16, 16), 4); crack = np.clip(1 - np.abs(crack - crack.mean()) / crack.std() * 5.5, 0, 1)
    save('storm_scorch.png', light(np.clip(m * (1 - inner) + inner * m * crack, 0, 1), 1.8, 8, .6, .3)) # light runs along the edges and in cracks: the middle is carved, not painted
    y, x = np.mgrid[:1024, :1024]; d = np.hypot(x - 512, y - 512)[::2, ::2] / 512
    n = noise(rng, (512, 512), (5, 5), 6); n = (n - n.mean()) / n.std(); f = noise(rng, (512, 512), (22, 22), 4); f = (f - f.mean()) / f.std()
    a = np.clip((.66 - d + .12 * n + .06 * f) * 2.6, 0, 1) * np.clip((1 - d) / .1, 0, 1) * np.clip(.42 + .12 * f, 0, 1)
    save('storm_char.png', np.clip(np.maximum(a, blur(m, 3)[::2, ::2]), 0, .95))


def ring():
    rng = np.random.default_rng(4); s = Sheet(512, 512); c = np.array([256., 256.])
    for r0, wide in ((222, 7), (214, 3.5), (228, 3)):
        t = np.linspace(0, 2 * np.pi, 97); r = r0 + rng.uniform(-9, 9, 97); r[-1] = r[0]
        p = c + np.stack([np.cos(t), np.sin(t)], 1) * r[:, None]; s.line(p, wide, wide)
        for i in rng.choice(96, 16, replace=False):
            d = (p[i] - c) / r[i]; q = jag(rng, p[i], p[i] - d * rng.uniform(25, 85) + np.array([-d[1], d[0]]) * rng.uniform(-40, 40), .25, 4); s.tree(rng, q, wide * .7, 1, (.3, 1), .4, .3, end=.1)
    y, x = np.mgrid[:512, :512]; d = np.hypot(x - 256, y - 256) / 256
    fill = np.clip((d - .6) / .3, 0, 1) ** 3 * (d < .9) * .08
    save('storm_ring.png', np.clip(light(s.mask(), 2.2, 9) + blur(fill, 5), 0, 1) * np.clip((1 - d) / .04, 0, 1))


def burst():
    """4x4 frames: a star of lightning that is there at once, lets go of its middle and thins out."""
    big = np.zeros((1024, 1024)); C = 256; rng0 = np.random.default_rng(9); ways = [(i + rng0.uniform(-.3, .3)) / 8 * 2 * np.pi for i in range(8)]; long = [rng0.uniform(.55, 1) for _ in ways]
    y, x = np.mgrid[:C, :C]; d = np.hypot(x - 128, y - 128) / 128
    for f in range(16):
        u = f / 15; s = Sheet(C, C); c = np.array([128., 128.]); rng = np.random.default_rng(100 + f // 2); out = 1 - (1 - min(1, .8 + u * 1.3)) ** 2
        for a, l in zip(ways, long):
            w = np.array([np.cos(a), np.sin(a)]); r1 = 118 * l * out; r0 = r1 * np.clip(u * 1.15 - .04, 0, .93)
            p = angular(rng, c + w * r0, c + w * r1, 4, .07); wide = (22 if f < 2 else 13) * (1 - u) ** 1.1 * l + 1.
            s.line(p, wide, .4)
        m = light(s.mask(), 1.2, 4, .6, .3); core = np.exp(-(d / (.2 * (1 - u) ** 1.5 + .02)) ** 2) * (1 - u) ** .7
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
    for f in (bolts, arcs, mark, cut, scorch, ring, burst, smoke):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]: f()
