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


def fractal(rng, p, rough=.13, splits=4):
    """A few hard corners, and between them the fine broken line real lightning has."""
    out = [p[:1]]
    for a, b in zip(p, p[1:]): out.append(jag(rng, a, b, rough, splits)[1:])
    return np.concatenate(out)


class Spark(Sheet):
    """Lightning drawn by hand of nature: width and heat change all along it, and its branches grow finer and finer."""
    def road(self, rng, p, w0, w1, uneven=.45, value=255):
        n = len(p); k = max(4, n // 7); wob = np.interp(np.linspace(0, k - 1, n), np.arange(k), rng.uniform(1 - uneven, 1 + uneven, k)); w = np.linspace(w0, w1, n) * wob
        for i in range(n - 1): self.line(p[i:i + 2], w[i], w[i + 1], value)
    def grow(self, rng, p, w, long, depth, rate, lean=(.35, .95)):
        """Branches off the line p: they leave it onward, each a line of its own."""
        n = len(p)
        for i in range(2, n - 2):
            if rng.random() > rate: continue
            d = p[min(i + 3, n - 1)] - p[max(i - 3, 0)]; d /= max(np.hypot(*d), 1e-6); a = rng.choice([-1, 1]) * rng.uniform(*lean); c, z = np.cos(a), np.sin(a)
            l = long * rng.uniform(.3, 1) ** 1.3; way = np.array([d[0] * c - d[1] * z, d[0] * z + d[1] * c]); q = fractal(rng, np.array([p[i], p[i] + way * l * .5, p[i] + (way * .7 + d * .3) * l]), .16, 4)
            self.road(rng, q, w, .3, .3, int(105 + 60 * depth)) # the finer, the fainter
            if depth: self.grow(rng, q, w * .5, long * .42, depth - 1, rate * 1.05, lean)


def hot(m, near=.55, mid=.42, far=.34, sizes=(1.6, 5, 15)):
    """The light round a line falls off fast and then slowly, as real glare does."""
    g = 1 - m
    for size, share in zip(sizes, (near, mid, far)): g = g * (1 - np.clip(blur(m, size) * share * (size ** .55), 0, .92))
    return 1 - g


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
    """One leg of the bolt, from bend to bend, in its three ages. a: it strikes, with all its branches and roads beside it; b: only the white heat of the main road;
    c: it dies, the road breaks up into beads. All on the same road."""
    road = fractal(np.random.default_rng(5), angular(np.random.default_rng(77), (128, 0), (128, 1023), 4, .07), .11, 5); road[[0, -1], 0] = 128
    rng = np.random.default_rng(3); s = Spark(256, 1024); s.road(rng, road, 12, 12)
    for k in range(2): # thinner roads that leave it and find it again
        i0, i1 = sorted(rng.choice(len(road) // 8, 2, replace=False) * 8); i1 = max(i1, i0 + 24) if i0 + 24 < len(road) else len(road) - 1
        side = (-1) ** k * rng.uniform(26, 44); mid = (road[i0] + road[i1]) / 2 + [side, 0]; s.road(rng, fractal(rng, np.array([road[i0], mid, road[i1]]), .12, 5), 4.5, 3)
    s.grow(rng, road, 4.5, 230, 2, .06); save('storm_bolt_a.png', edges(hot(s.mask(), .4, .2, .12), .1))
    s = Spark(256, 1024); s.road(np.random.default_rng(4), road, 8, 8, .6); save('storm_bolt_b.png', edges(hot(s.mask(), .5, .2, 0), .06))
    s = Spark(256, 1024); rng = np.random.default_rng(9); i = 0
    while i < len(road) - 3:
        n = int(rng.integers(3, 9)); q = road[i:i + n]
        if rng.random() < .9: k = len(q) // 2; s.line(q[:k + 1], .5, 7 * rng.uniform(.5, 1.3)); s.line(q[k:], 7 * rng.uniform(.4, 1), .5)
        i += n + int(rng.integers(0, 3))
    save('storm_bolt_c.png', edges(hot(s.mask(), .6, .45, .25), .06))


def arcs():
    rng = np.random.default_rng(21); s = Spark(256, 1024); p = fractal(rng, angular(rng, (128, 8), (128, 1015), 5, .05), .12, 5)
    s.road(rng, p, 11, 2.5); s.grow(rng, p, 4, 190, 2, .055); save('storm_arc_a.png', edges(hot(s.mask(), .4, .18, .08), .08, .01))


def wedge(s, p, q, h, t):
    """A stylus wedge as in the approved signs: head at p, tail ends at q; h half its head, t half its tail."""
    p, q = np.array(p, float), np.array(q, float); l = np.hypot(*(q - p)); x = (q - p) / l; y = np.array([-x[1], x[0]]); n = min(h * 2, l * .5)
    u = np.linspace(0, 1, 9)[:, None]; top = (1 - u) ** 2 * [0, h] + 2 * u * (1 - u) * [n * .45, t * 1.3] + u ** 2 * [n * 1.25, t]; back = (1 - u) ** 2 * [0, -h] + 2 * u * (1 - u) * [h * .22, 0] + u ** 2 * [0, h]
    pts = np.concatenate([back, top, [[l, t * .45], [l, -t * .45]], top[::-1] * [1, -1]])
    s.d.polygon([tuple((p + x * a + y * b) * S) for a, b in pts], fill=255)


def mark():
    """What a light hit leaves hanging: a wedge of the storm's sign, like a splinter of glass with lightning caught in it, and one sharp point."""
    s = Sheet(256, 768); wedge(s, (128, 30), (128, 470), 50, 13); s.line(np.array([[128, 440], [111, 540], [140, 600], [124, 762]], float), 21, .4); m = s.mask()
    rng = np.random.default_rng(6); v = Spark(256, 768); q = fractal(rng, np.array([[128, 34], [118, 160], [136, 260], [126, 380], [128, 460]], float), .12, 4); v.road(rng, q, 9, 5); v.grow(rng, q, 3.5, 70, 1, .14, (.4, 1.2)); w = v.mask() * (blur(m, 2) > .5)
    rim = np.clip(m - np.clip((blur(m, 5) - .62) * 3.2, 0, 1), 0, 1); y = np.linspace(0, 1, 768)[:, None]
    body = m * (.2 + .25 * np.clip((y - .3) / .4, 0, 1)); save('storm_mark.png', edges(hot(np.clip(np.maximum(np.maximum(body, rim * .95), w), 0, 1), .35, .25, .22), .05, .01))


def cut():
    """The body of the cut, along v: a torn storm cloud (dark in the game) and, in the second picture, the lightning inside it. u = 1 is the blade's edge."""
    rng = np.random.default_rng(8); h, w = 1024, 256
    n = noise(rng, (h, w), (6, 2), 6); f = noise(rng, (h, w), (14, 3), 5); u = np.linspace(0, 1, w)[None]
    n = (n - n.mean()) / n.std(); f = (f - f.mean()) / f.std()
    body = np.clip((u * 1.55 - .42 + .2 * n + .1 * f) * 2.2, 0, 1) * np.clip((1 - u) / .03, 0, 1)
    shade = np.clip(.62 + .2 * f + .18 * n, .25, 1)
    save('storm_cut_cloud.png', body, shade)
    s = Spark(w, h)
    for k in range(3): # three copies: the ends meet
        rng = np.random.default_rng(31)
        p = angular(rng, (208, 0), (208, h), 11, .02); p = fractal(rng, p, .12, 4) + [0, (k - 1) * h]; s.road(rng, p, 8, 8, .5) # one road, and from it a few that reach back into the cloud
        for i in range(6, len(p) - 8, 15):
            q = fractal(rng, np.array([p[i], p[i] + [-rng.uniform(40, 80), -rng.uniform(20, 70)], p[i] + [-rng.uniform(100, 170), -rng.uniform(70, 150)]]), .15, 4); s.road(rng, q, 5, .4); s.grow(rng, q, 2.4, 60, 1, .12)
    save('storm_cut_veins.png', edges(hot(s.mask(), .5, .35, .2), .06))


def scorch():
    """The sign the storm leaves in the ground: the bolt with its sparks, as approved for the storm's seal; and the burnt earth round it."""
    s = Sheet(1024, 1024); k = 5.4
    at = lambda x, y: (512 + x * k, 512 + y * k)
    for m in (1, -1):
        wedge(s, at(20 * m, -80 * m), at(-24 * m, 6 * m), 14 * k, 4.6 * k); wedge(s, at(60 * m, -52 * m), at(44 * m, -22 * m), 8 * k, 3 * k); wedge(s, at(74 * m, -14 * m), at(50 * m, -2 * m), 7.5 * k, 2.8 * k)
    s.line(np.array([at(-26, 7), at(26, -7)]), 8.4 * k * .8, 8.4 * k * .8)
    m = s.mask(); rng = np.random.default_rng(12)
    inner = np.clip((blur(m, 9) - .72) * 9, 0, 1); crack = noise(rng, (1024, 1024), (16, 16), 4); crack = np.clip(1 - np.abs(crack - crack.mean()) / crack.std() * 5.5, 0, 1)
    bite = noise(rng, (1024, 1024), (30, 30), 5); bite = (bite - bite.mean()) / bite.std(); m = np.clip((blur(m, 5) - .5 - .13 * bite) * 9 + .5, 0, 1); inner = np.clip((blur(m, 7) - .8) * 9, 0, 1) # eaten at its edges
    save('storm_scorch.png', hot(np.clip(m * (1 - inner) + inner * m * crack, 0, 1), .5, .35, .2)) # light runs along the edges and in cracks: the middle is carved, not painted
    y, x = np.mgrid[:1024, :1024]; d = np.hypot(x - 512, y - 512)[::2, ::2] / 512
    n = noise(rng, (512, 512), (5, 5), 6); n = (n - n.mean()) / n.std(); f = noise(rng, (512, 512), (22, 22), 4); f = (f - f.mean()) / f.std()
    a = np.clip((.66 - d + .12 * n + .06 * f) * 2.6, 0, 1) * np.clip((1 - d) / .1, 0, 1) * np.clip(.42 + .12 * f, 0, 1)
    save('storm_char.png', np.clip(np.maximum(a, blur(m, 3)[::2, ::2]), 0, .95))


def ring():
    """The shock: a thin hard front, torn and of uneven strength, with fine lightning trailing in behind it."""
    rng = np.random.default_rng(4); N = 1024; s = Spark(N, N); c = np.array([N / 2, N / 2])
    for r0, wide, rough in ((462, 5, 7), (448, 2.2, 13), (471, 1.8, 8)):
        n = 260; t = np.linspace(0, 2 * np.pi, n + 1); k = rng.uniform(-1, 1, 26); r = r0 + rng.uniform(-1, 1, n + 1) * rough * .45 + np.interp(t / (2 * np.pi) * 26, np.arange(27), np.append(k, k[0])) * rough; r[-1] = r[0]
        p = c + np.stack([np.cos(t), np.sin(t)], 1) * r[:, None]; s.road(rng, p, wide, wide, .75)
        for i in rng.choice(n, 26, replace=False):
            d = (p[i] - c) / r[i]; a = rng.uniform(-.7, .7); way = -np.array([d[0] * np.cos(a) - d[1] * np.sin(a), d[0] * np.sin(a) + d[1] * np.cos(a)]); l = rng.uniform(40, 190)
            q = fractal(rng, np.array([p[i], p[i] + way * l * .5, p[i] - d * l]), .17, 4); s.road(rng, q, wide * .8, .3); s.grow(rng, q, wide * .35, l * .4, 1, .12)
    y, x = np.mgrid[:N, :N] - N / 2; d = np.hypot(x, y) / (N / 2); a = np.arctan2(y, x); weak = .72 + .28 * np.sin(a * 3 + 1) * np.sin(a * 5 + 2.2)
    fill = np.clip((d - .55) / .36, 0, 1) ** 3 * (d < .915) * .13
    save('storm_ring.png', np.clip((hot(s.mask(), .5, .35, .2) + blur(fill, 4)) * weak, 0, 1) * np.clip((1 - d) / .03, 0, 1))


def burst():
    """4x4 frames: a star of lightning, there at once, white hot; it lets go of its middle, splits into finer and finer threads and is gone."""
    big = np.zeros((1024, 1024)); C, K = 256, 2; rng0 = np.random.default_rng(9); n = 13; ways = [(i + rng0.uniform(-.38, .38)) / n * 2 * np.pi for i in range(n)]; long = [rng0.uniform(.35, 1) for _ in ways]
    y, x = np.mgrid[:C * K, :C * K]; d = np.hypot(x - C, y - C) / C; c = np.array([C, C], float)
    for f in range(16):
        u = f / 15; s = Spark(C * K, C * K); rng = np.random.default_rng(100 + f // 3); out = 1 - (1 - min(1, .74 + u * 1.2)) ** 2
        for a, l in zip(ways, long):
            w = np.array([np.cos(a), np.sin(a)]); r1 = 238 * l * out; r0 = r1 * np.clip(u * 1.2 - .05, 0, .9); q = fractal(rng, np.array([c + w * r0, c + w * (r0 + r1) / 2 + rng.uniform(-9, 9, 2), c + w * r1]), .1, 4)
            wide = (30 * (1 - u * 5) + 9 if f < 3 else 11 * (1 - u) ** 1.1) * (.4 + .6 * l); s.road(rng, q, wide, .4, .3); s.grow(rng, q, wide * .32, 80 * l, 1, .1 if f < 3 else .16)
        m = hot(s.mask(), .5, .35, .22); core = np.exp(-(d / (.26 * (1 - u) ** 2 + .02)) ** 2) * (1 - u) ** 1.2
        g = np.clip(m * (1 - u ** 3) + core * 1.2, 0, 1) * np.clip((1 - d) / .06, 0, 1); big[f // 4 * C:f // 4 * C + C, f % 4 * C:f % 4 * C + C] = zoom(blur(g, .6), .5, order=1)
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
