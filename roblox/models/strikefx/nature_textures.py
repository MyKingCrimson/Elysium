"""Pictures of the heavy nature strike (StrikeNature.lua): a storm of petals over a meadow in flower.
out/heavy: nature_band (upright, tiles, the blade's path on the right: the edge comes apart into petals), nature_stream (upright, tiles: petals in a wind),
nature_petal (4x4: one petal that tumbles), nature_leaf (4x4: the same for a leaf), nature_bloom (4x4: a blossom opens, seen from the front),
nature_daisy, nature_poppy, nature_bell (4x4: a flower grows out of the ground and opens; its foot is the foot of the frame),
nature_lotus (upright, root at the foot: one petal of the great blossom), nature_lotus_torn (the same, coming apart into small petals), nature_meadow (ground: grass and small flowers).
python3 nature_textures.py [band stream petal leaf bloom flowers lotus meadow]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines, disc, around

C = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
LEAF = (C('24553A'), C('57A05C'), C('B4DC8C')); STEM = (C('2F6A40'), C('6DB05E'), C('C0E29A'))
BLUSH = (C('C4477A'), C('F28FB0'), C('FFDDE8')); CREAM = (C('D9A46A'), C('FBE6BE'), C('FFFDF2')); CORAL = (C('B8443E'), C('F2836B'), C('FFD6BE')); SKY = (C('5560B4'), C('99A6EC'), C('E6E9FF')); LILAC = (C('8A50A8'), C('CB9BE4'), C('F8E8FF'))
KINDS = (BLUSH, BLUSH, BLUSH, BLUSH, CREAM, CREAM, CORAL, LILAC, SKY); HEART = (C('B86A1C'), C('F2B63C'), C('FFF0A0'))


def tri(k, cs):
    return np.stack([np.interp(k, (0, 0.5, 1), [c[i] for c in cs]) for i in range(3)], -1)


class Sheet:
    """A picture that wraps along its height; things are laid over each other in their own colours."""
    def __init__(self, h, w, wrap=True): self.h, self.w, self.wrap = h, w, wrap; self.rgb = np.zeros((h, w, 3)); self.a = np.zeros((h, w))

    def lay(self, y0, x0, r, paint):
        ys, xs = np.arange(int(y0 - r), int(y0 + r) + 1), np.arange(max(0, int(x0 - r)), min(self.w, int(x0 + r) + 1))
        if not self.wrap: ys = ys[(ys >= 0) & (ys < self.h)]
        if len(ys) == 0 or len(xs) == 0: return
        Y, X = np.meshgrid(ys, xs, indexing='ij'); rgb, a = paint(Y - y0, X - x0); I = np.ix_(ys % self.h, xs)
        a = np.clip(a, 0, 1); old = self.a[I]; new = a + old * (1 - a)
        self.rgb[I] = (rgb * a[..., None] + self.rgb[I] * (old * (1 - a))[..., None]) / np.maximum(new, 1e-4)[..., None]; self.a[I] = new

    def leaf(self, y0, x0, ang, L, W, cs, curl=0.0, serr=0.05, vein=True):
        dy, dx = np.sin(ang), np.cos(ang)
        def paint(Y, X):
            t = (X * dx + Y * dy) / L; s = (-X * dy + Y * dx) / W; s = s - curl * t * t
            half = np.clip(t, 0, 1) ** 0.62 * np.clip(1 - t, 0, 1) ** 0.85 * 1.62
            saw = serr * (((t * 9) % 1)); e = (half * (1 - saw) - np.abs(s)) * W
            k = 0.45 + 0.30 * np.sign(s) * -1 * smooth(0, 0.10, np.abs(s)) + 0.10 * np.cos((t * 7 - np.abs(s) * 2.2) * 6.28) * (np.abs(s) > 0.05) + 0.18 * smooth(0.12, 0, np.abs(s) / np.maximum(half, 0.05) - 0.75)
            if vein: k = np.where(np.abs(s) * W < 1.6 * (1.2 - t), 0.95, k)
            return tri(np.clip(k, 0, 1), cs) * (0.62 + 0.38 * smooth(0, 4, e))[..., None], smooth(-0.5, 1.2, e) * (t > 0) * (t < 1)
        self.lay(y0, x0, L * 1.15, paint)

    def petal(self, y0, x0, ang, L, W, cs, curl=0.0, notch=0.12, flat=1.0, root=None, shade=1.0):
        """A soft petal, its root at y0 x0: round, a small notch at its end, dark at the root, light at the lip."""
        dy, dx = np.sin(ang), np.cos(ang)
        def paint(Y, X):
            t = (X * dx + Y * dy) / L; s = (-X * dy + Y * dx) / W; s = s - curl * t * t
            end = 1 - notch * np.exp(-(s / 0.22) ** 2) + 0.02 * np.cos(s * 9)
            half = np.clip(t, 0, 1) ** 0.75 * np.sqrt(np.clip(end - t, 0, 1) / 0.42).clip(0, 1) * 1.12
            e = np.minimum((half - np.abs(s)) * W, (end - t) * L)
            veins = 0.05 * np.cos(np.arctan2(s, t + 0.12) * 26) * smooth(0.15, 0.5, t)
            k = 0.12 + 0.75 * smooth(0.0, 0.75, t) + veins + 0.16 * smooth(0.5, 0.05, e / W) * t - 0.10 * np.sign(s) * smooth(0, 0.2, np.abs(s))
            rgb = tri(np.clip(k, 0, 1), cs) * shade
            if root is not None: rgb = rgb * (1 - smooth(0.3, 0.05, t))[..., None] + root * smooth(0.3, 0.05, t)[..., None]
            return rgb * (0.80 + 0.20 * smooth(0, max(1.5, 0.08 * W), e))[..., None], smooth(-0.5, 1.2, e) * (t > 0)
        self.lay(y0, x0, L * 1.2 + W * 0.4, paint)

    def heart(self, y0, x0, r, cs=HEART, flat=1.0):
        def paint(Y, X):
            d = np.hypot(X, Y / flat) / r; seeds = 0.5 + 0.5 * np.cos(X * 9 / r) * np.cos(Y * 9 / r / flat)
            return tri(np.clip(0.75 - 0.5 * d * d + 0.25 * seeds - 0.15 * (Y / r), 0, 1), cs), smooth(1.05, 0.9, d)
        self.lay(y0, x0, r * 1.2, paint)

    def blossom(self, y0, x0, r, cs, n=5, turn=0.0, op=1.0, flat=1.0, wide=0.52, notch=0.14):
        """A flower from the front. flat < 1 = seen from the side a little."""
        for ring, z in ((0, 1.0), (1, 0.62)):
            for k in sorted(range(n), key=lambda k: np.sin((k + ring * 0.5) / n * 2 * np.pi + turn)):
                a = (k + ring * 0.5) / n * 2 * np.pi + turn; v = np.array([np.sin(a) * flat, np.cos(a)]); L = r * z * np.hypot(*v) * op
                self.petal(y0, x0, np.arctan2(v[0], v[1]), max(L, 2), r * z * wide * (0.6 + 0.4 * flat) * op, cs, 0, notch, shade=0.9 + 0.1 * ring)
        self.heart(y0, x0, r * 0.2 * op, flat=0.5 + 0.5 * flat)

    def curve(self, pts, w0, w1, cs):
        n = len(pts)
        for i, (yy, xx) in enumerate(pts):
            w = w0 + (w1 - w0) * i / max(n - 1, 1)
            self.lay(yy, xx, w + 2, lambda Y, X, w=w: (tri(np.clip(0.55 - 0.45 * X / w, 0, 1), cs), smooth(w, w - 1.2, np.hypot(X, Y))))

    def done(self, name): save(name, self.rgb, self.a)


def leaf():
    c = 128; big = np.zeros((512, 512, 4))
    for i in range(16):
        sh = Sheet(c, c, False); t = i / 16 * 2 * np.pi; W = 30 * abs(np.cos(t)) + 4; ang = 0.5 + 0.6 * np.sin(t); L = 92
        cs = LEAF if np.cos(t) > 0 else tuple(x * 0.8 + 0.12 for x in LEAF)
        sh.leaf(64 - L / 2 * np.sin(ang), 64 - L / 2 * np.cos(ang), ang, L, W, cs, 0.25 * np.sin(t), 0.08)
        j, q = divmod(i, 4); big[j * c:(j + 1) * c, q * c:(q + 1) * c] = np.dstack([sh.rgb, sh.a])
    save('nature_leaf.png', big[..., :3], big[..., 3])


def frames(name, draw, c=256, spin=False):
    # a flower grows and opens within a third of its life, stands, then closes and goes back into the ground
    big = np.zeros((4 * c, 4 * c, 4))
    for i in range(16):
        sh = Sheet(c, c, False); draw(sh, i, i / 15 if spin else float(np.interp(i, (0, 6, 12, 13, 14, 15), (0.04, 1, 1, 0.75, 0.42, 0.12)))); edge = smooth(0, 5, np.minimum(np.arange(c), np.arange(c)[::-1])); a = sh.a * edge[None] * np.where(np.arange(c) < c / 2, edge, 1)[:, None]
        j, q = divmod(i, 4); big[j * c:(j + 1) * c, q * c:(q + 1) * c] = np.dstack([sh.rgb, a])
    save(name, big[..., :3], big[..., 3])


def scatter(sh, r, count, where, size, flower=0.12, leaf=0.1, lean=np.pi / 2, stray=0.9):
    """Petals carried by a wind that runs down the picture; small ones behind."""
    zs = np.sort(r.uniform(0, 1, count))
    for i, z in enumerate(zs):
        yy = (i * 0.61803 % 1) * sh.h; xx = where(r); s = size[0] + (size[1] - size[0]) * z ** 1.6; ang = lean + r.uniform(-stray, stray); cs = KINDS[r.integers(len(KINDS))]; q = r.random()
        if q < flower * z: sh.blossom(yy, xx, s * 0.8, cs, 5, r.uniform(0, 6), 1.0, r.uniform(0.55, 1))
        elif q < flower * z + leaf: sh.leaf(yy, xx, ang, s * 1.3, s * 0.3, LEAF, r.uniform(-0.5, 0.5), 0.05)
        else: sh.petal(yy, xx, ang, s, s * r.uniform(0.16, 0.46), cs, r.uniform(-0.5, 0.5), 0.12, shade=0.82 + 0.18 * z)


def band():
    r = np.random.default_rng(8); sh = Sheet(1024, 256); y, x = np.mgrid[0:1024, 0:256].astype(float); q = 1 - x / 256
    S = lines(1024, 256, 81, 110, 5, True); sh.rgb[:] = tri(np.clip(0.75 + 0.2 * S, 0, 1), BLUSH); sh.a[:] = 0.42 * smooth(0.2, 1.6, S + 0.5 - 2.2 * q) * smooth(0.62, 0.05, q)
    scatter(sh, r, 170, lambda r: 256 - 22 - 190 * r.beta(0.9, 2.1), (16, 62), 0.16, 0.10, np.pi / 2 + 0.35, 0.6)
    lip = np.exp(-((q - 0.035) / 0.018) ** 2); sh.rgb = sh.rgb * (1 - lip[..., None]) + C('FFF8F4') * lip[..., None]; sh.a = np.maximum(sh.a, 0.95 * lip) * smooth(0, 0.01, q) * smooth(1, 0.94, q)
    sh.done('nature_band.png')


def stream():
    r = np.random.default_rng(12); sh = Sheet(1024, 256); y, x = np.mgrid[0:1024, 0:256].astype(float); q = np.abs(x - 128) / 128
    S = lines(1024, 256, 91, 130, 4, True); sh.rgb[:] = tri(np.clip(0.8 + 0.2 * S, 0, 1), BLUSH); sh.a[:] = 0.30 * smooth(0.4, 1.7, S + 0.3 - 1.2 * q) * smooth(1, 0.5, q)
    scatter(sh, r, 190, lambda r: np.clip(128 + 44 * r.normal(), 24, 232), (14, 56), 0.14, 0.10)
    sh.a *= smooth(1, 0.93, q); sh.done('nature_stream.png')


def petal():
    def draw(sh, i, _):
        t = i / 16 * 2 * np.pi; W = 40 * abs(np.cos(t)) + 7; L = 98 * (0.82 + 0.18 * np.cos(2 * t)); ang = 0.9 + 0.5 * np.sin(t); cs = (C('E3A9B8'), C('F8DCE2'), C('FFFFFF')) if np.cos(t) > 0 else (C('CF93A6'), C('EBC3CE'), C('FBEFF1'))
        sh.petal(64 - L / 2 * np.sin(ang), 64 - L / 2 * np.cos(ang), ang, L, W, cs, 0.45 * np.sin(t), 0.12)
    frames('nature_petal.png', draw, 128, True)


def bloom():
    def draw(sh, i, t):
        op = smooth(0.0, 0.6, t); over = 1 + 0.10 * np.sin(np.clip((t - 0.45) / 0.55, 0, 1) * np.pi)
        for k in range(3): sh.leaf(128, 128, k * 2.1 + 0.5, 112 * op + 2, 26 * op + 1, LEAF, 0.2, 0.05)
        sh.blossom(128, 128, 104 * (0.18 + 0.82 * op) * over, (C('D98AA4'), C('F7C9D6'), C('FFFFFF')), 5, -np.pi / 2 + 0.5 * (1 - op), 1.0, 1.0, 0.55, 0.16)
        if op > 0.6:
            for k in range(9):
                a = k / 9 * 6.283 + 0.3; sh.heart(128 + 36 * op * np.sin(a), 128 + 36 * op * np.cos(a), 4.5)
    frames('nature_bloom.png', draw)


def grow(sh, t, top, sway, leaves, w=5):
    """A stem out of the foot of the frame, with its leaves. Returns where it ends."""
    up = 1 + 1.7 * (min(t / 0.55, 1) - 1) ** 3 + 0.7 * (min(t / 0.55, 1) - 1) ** 2; high = (256 - top) * up; pts = [(256 - high * u, 128 + sway * np.sin(u * 2.6) * u) for u in np.linspace(0, 1, 60)]
    for u, sd, L in leaves:
        g = smooth(u * 0.5, u * 0.5 + 0.3, t); at = pts[int(u * 59)]
        if g > 0.05: sh.leaf(at[0], at[1], -np.pi / 2 + sd * (0.75 + 0.35 * g), L * g, L * 0.22 * g, LEAF, 0.35 * sd, 0.03)
    sh.curve(pts, w, w * 0.7, STEM); return pts[-1]


def flowers():
    def daisy(sh, i, t):
        y, x = grow(sh, t, 78, 12, ((0.12, 1, 92), (0.2, -1, 84), (0.5, 1, 48))); op = smooth(0.35, 0.85, t)
        sh.blossom(y, x, 24 + 44 * op, (C('DDC7B4'), C('FBF4EA'), C('FFFFFF')), 11, 0.2, 0.35 + 0.65 * op, 0.55 + 0.3 * op, 0.27, 0.05)
        sh.heart(y, x, 17 * op + 5, HEART, 0.8)
    def poppy(sh, i, t):
        y, x = grow(sh, t, 92, -16, ((0.1, -1, 100), (0.16, 1, 88), (0.42, -1, 56))); op = smooth(0.3, 0.8, t); cs = (C('D06B8E'), C('F9B4C4'), C('FFF0EE'))
        for a, z in ((-0.9, 0.86), (0.9, 0.86), (-0.42, 1), (0.42, 1), (0.0, 0.92)):
            sh.petal(y + 12, x, -np.pi / 2 + a * (0.25 + 1.15 * op), 74 * z * (0.55 + 0.45 * op), 40 * (0.5 + 0.5 * op), cs, 0, 0.10, shade=0.86 + 0.14 * z)
        for k in range(5): sh.heart(y - 16 * op - 4 * (k % 2), x + (k - 2) * 7 * op, 4.6 * op + 1)
        for a, z in ((-1.0, 0.7), (1.0, 0.7), (0.05, 0.62)): sh.petal(y + 14, x, -np.pi / 2 + a * (0.3 + 1.1 * op), 66 * z * (0.6 + 0.4 * op), 38 * (0.5 + 0.5 * op), cs, 0, 0.08)
    def bell(sh, i, t):
        y, x = grow(sh, t, 44, 34, ((0.08, 1, 118), (0.12, -1, 104), (0.2, 1, 70))); up = 256 - y
        for k in range(6):
            u = 0.42 + 0.115 * k; g = smooth(0.25 + 0.07 * k, 0.55 + 0.07 * k, t); sd = 1 if k % 2 else -1; z = 1.05 - 0.09 * k
            if g < 0.05: continue
            yy = 256 - up * u; xx = 128 + 34 * np.sin(u * 2.6) * u * min(1, up / 212); hx, hy = xx + sd * 26 * g * z, yy + 2; sh.curve([(yy + (hy - yy) * v - 8 * np.sin(v * 3.1), xx + (hx - xx) * v) for v in np.linspace(0, 1, 14)], 2.6, 2.2, STEM)
            for a in (-0.55, 0.55, 0): sh.petal(hy - 2, hx, np.pi / 2 + a * (0.4 + 0.6 * g), 46 * g * z, 17 * g * z + 1, SKY if k % 3 else LILAC, 0, -0.10)
    for n, d in (('daisy', daisy), ('poppy', poppy), ('bell', bell)): frames(f'nature_{n}.png', d)


def lotus():
    h, w = 1024, 512; y, x = np.mgrid[0:h, 0:w].astype(float); t = 1 - y / (h - 1); s = (x - w / 2) / (w / 2)
    prof = np.interp(t, (0, .06, .25, .5, .68, .82, .92, .985, 1), (.10, .17, .50, .80, .90, .80, .56, .17, 0)); prof = nd.gaussian_filter1d(prof, 26, axis=0) * (1 + 0.012 * np.sin(t * 38 + 2 * np.sign(s))); e = (prof - np.abs(s)) * w / 2
    fan = np.arctan2(s * 0.9, t + 0.10); vein = 0.5 + 0.5 * np.cos(fan * 40 + 0.5 * noise((h, w), 90, 5)); fine = lines(h, w, 33, 160, 3, True)
    k = 0.10 + 0.62 * smooth(0.0, 0.8, t) + 0.10 * vein * smooth(0.1, 0.4, t) + 0.02 * fine + 0.30 * smooth(26, 2, e) * smooth(0.1, 0.5, t) - 0.16 * np.exp(-(s / 0.035) ** 2) * smooth(1, 0.5, t) - 0.07 * np.sign(s)
    rgb = tri(np.clip(k, 0, 1), (C('D25C8C'), C('F7A9C2'), C('FFF6F4'))); g = smooth(0.24, 0.02, t); rgb = rgb * (1 - g[..., None]) + C('F6D98A') * g[..., None]; a = smooth(-0.6, 1.4, e)
    save('nature_lotus.png', rgb, a)
    # it comes apart: the lip first, into small petals of its own colour
    r = np.random.default_rng(21); keep = noise((h, w), 34, 9) + 0.5 * noise((h, w), 12, 10); left = smooth(0.05, 0.12, keep - 2.6 * (t - 0.42) - 0.25 * np.abs(s) / np.maximum(prof, .1)); sh = Sheet(h, w, False); sh.rgb = rgb.copy(); sh.a = a * left
    for i in range(150):
        tt = r.uniform(0.2, 0.96); half = np.interp(tt, (0, .25, .5, .68, .82, 1), (.1, .5, .8, .9, .8, .1)); xx = w / 2 + r.uniform(-1.08, 1.08) * half * w / 2 * 0.95; z = r.uniform(26, 62)
        sh.petal((1 - tt) * h, np.clip(xx, 60, w - 60), r.uniform(0, 6.28), z, z * r.uniform(0.2, 0.48), BLUSH if r.random() < 0.75 else CREAM, r.uniform(-.4, .4))
    sh.done('nature_lotus_torn.png')


def meadow():
    n = 1024; r = np.random.default_rng(14); sh = Sheet(n, n, False)
    spots = []
    for i in range(430):
        d = 0.05 + 0.90 * np.sqrt((i + 0.5) / 430); a = i * 2.39996 + r.uniform(-.3, .3); d *= r.uniform(0.92, 1.03); 
        if r.random() < smooth(0.6, 1.0, d) * 0.7: continue
        spots.append((512 + 500 * d * np.sin(a), 512 + 500 * d * np.cos(a), a, d))
    for yy, xx, a, d in spots:
        for k in range(5):
            b = r.uniform(0, 6.283); L = r.uniform(22, 50) * (1.1 - 0.4 * d); sh.leaf(yy, xx, b, L, L * 0.16, LEAF, r.uniform(-.6, .6), 0, False)
    for yy, xx, a, d in spots:
        if r.random() < 0.52:
            cs = ((C('DDC7B4'), C('FBF4EA'), C('FFFFFF')), BLUSH, SKY, LILAC, CREAM)[r.integers(5)]; sh.blossom(yy, xx, r.uniform(11, 27) * (1.1 - 0.35 * d), cs, r.integers(5, 8), r.uniform(0, 6), wide=0.45)
    _y, _x = np.mgrid[0:n, 0:n]; sh.a *= smooth(1.0, 0.96, np.hypot(_y - 512, _x - 512) / 512); sh.done('nature_meadow.png')


if __name__ == '__main__':
    for w in sys.argv[1:] or ['band', 'stream', 'petal', 'leaf', 'bloom', 'flowers', 'lotus', 'meadow']:
        globals()[w]()
