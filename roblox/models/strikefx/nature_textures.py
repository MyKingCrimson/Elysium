"""Pictures of the heavy nature strike (StrikeNature.lua): a thorn briar. Woody stems, glossy leaves, cream flowers with an ochre heart.
out/heavy: nature_vine (upright, tiles, root at the top: stem, thorns, leaves), nature_dry (the same stem when it has withered),
nature_bloom (4x4: bud, flower, withered flower), nature_leaf (4x4: one leaf that turns as it falls), nature_earth (ground a root broke open),
nature_band (tiles, leaves and thorns the blade drags, its path on the right).
python3 nature_textures.py [vine bloom leaf earth band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines, disc, around

C = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
BARK = (C('2A1D13'), C('6B5236'), C('A88C62')); LEAF = (C('16382A'), C('3C7A4E'), C('8FC07A')); DRY = (C('2E2115'), C('6E5230'), C('A3834E'))
PETAL = (C('B59B66'), C('F0E3C0'), C('FFFAEA')); HEART = C('D08A2E')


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

    def thorn(self, y0, x0, ang, L, W, cs):
        dy, dx = np.sin(ang), np.cos(ang)
        def paint(Y, X):
            t = (X * dx + Y * dy) / L; s = (-X * dy + Y * dx) + 0.25 * L * t * t; half = W * np.clip(1 - t, 0, 1) ** 0.8
            return tri(np.clip(0.35 + 0.6 * t - 0.25 * s / W, 0, 1), cs), smooth(-0.5, 1.0, half - np.abs(s)) * (t > -0.1) * (t < 1)
        self.lay(y0, x0, L * 1.3, paint)

    def done(self, name): save(name, self.rgb, self.a)


def stem(sh, seed, cs, thick):
    h, w = sh.h, sh.w; y, x = np.mgrid[0:h, 0:w].astype(float); t = y / h * 2 * np.pi
    mid = w / 2 + 20 * np.sin(t) + 10 * np.sin(2 * t + 1.3); T = thick * (1 + 0.10 * np.sin(3 * t) + 0.05 * noise((h, 1), (20, 0), seed, True))
    s = (x - mid) / T; twist = lines(h, w, seed + 1, 60, 5, True); knot = noise((h, w), (12, 9), seed + 3, True)
    k = 0.52 - 0.42 * s + 0.14 * twist + 0.10 * knot; e = (1 - np.abs(s)) * T
    a = smooth(-0.5, 1.2, e); rgb = tri(np.clip(k, 0, 1), cs) * (0.55 + 0.45 * smooth(0, 6, e))[..., None]
    old = sh.a.copy(); sh.rgb = rgb * a[..., None] + sh.rgb * (1 - a)[..., None]; sh.a = a + old * (1 - a)
    return lambda yy: w / 2 + 20 * np.sin(yy / h * 2 * np.pi) + 10 * np.sin(2 * yy / h * 2 * np.pi + 1.3)


def vine():
    for dry in (0, 1):
        r = np.random.default_rng(3); sh = Sheet(1024, 512); mid = lambda yy: 256 + 20 * np.sin(yy / 1024 * 2 * np.pi) + 10 * np.sin(2 * yy / 1024 * 2 * np.pi + 1.3)
        spots = [(i * 1024 / 11 + r.uniform(-18, 18), 1 if i % 2 else -1, r.uniform(0.8, 1.15), r.uniform(-0.2, 0.2), r.uniform(-0.3, 0.3)) for i in range(11)]
        def leaves(which):
            for i, (yy, sd, z, da, cu) in enumerate(spots):
                if (i % 3 == 2) != which: continue
                if dry and i % 3 == 0: continue
                ang = np.pi / 2 - sd * (1.02 + da); L = 185 * z * (0.62 if dry else 1); W = 47 * z * (0.42 if dry else 1)
                sh.leaf(yy, mid(yy) + sd * 14, ang, L, W, DRY if dry else LEAF, cu + (0.6 * sd if dry else 0), 0.10)
        leaves(False)
        for i in range(15):
            yy = i * 1024 / 15 + r.uniform(-14, 14); sd = 1 if r.random() < 0.5 else -1
            sh.thorn(yy, mid(yy) + sd * 22, np.pi / 2 - sd * r.uniform(1.0, 1.5), r.uniform(38, 60), 9, BARK)
        stem(sh, 30, DRY if dry else BARK, 27); leaves(True)
        edge = smooth(0, 6, np.minimum(np.arange(512), np.arange(512)[::-1])); sh.a *= edge
        sh.done('nature_dry.png' if dry else 'nature_vine.png')


def bloom():
    c = 256; big = np.zeros((1024, 1024, 4))
    for i in range(16):
        r = np.random.default_rng(6); sh = Sheet(c, c, False); t = i / 15; op = smooth(0.08, 0.42, t); wilt = smooth(0.68, 1.0, t)
        cs = tuple(p * (1 - wilt) + d * wilt for p, d in zip(PETAL, (C('4A3620'), C('8A6A3C'), C('B99A60'))))
        for ring, (n, z, off) in enumerate(((6, 1.0, 0.0), (5, 0.72, 0.5), (4, 0.42, 0.2))):
            for k in range(n):
                a0 = (k + off) / n * 2 * np.pi + r.uniform(-0.12, 0.12); up = -np.pi / 2; d = (a0 - up + np.pi) % (2 * np.pi) - np.pi
                a_ = up + d * (0.16 + 0.84 * op) + 0.5 * wilt * np.sign(np.cos(a0)); L = 104 * z * (0.42 + 0.58 * op) * (1 - 0.35 * wilt) * r.uniform(0.92, 1.06)
                sh.leaf(c / 2 + 34 * (1 - op), c / 2, a_, L, 37 * z ** 0.5 * (0.45 + 0.55 * op) * (1 - 0.45 * wilt), cs, 0.10 + 0.5 * wilt, 0.02, False)
        heart = 13 * op
        if heart > 1:
            sh.lay(c / 2 + 34 * (1 - op), c / 2, heart + 3, lambda Y, X: (HEART[None, None] * (1 - 0.5 * wilt) * (0.75 + 0.35 * np.cos(X * 1.3) * np.cos(Y * 1.3))[..., None], smooth(0, 2, heart - np.hypot(X, Y))))
        j, q = divmod(i, 4); big[j * c:(j + 1) * c, q * c:(q + 1) * c] = np.dstack([sh.rgb, sh.a])
    save('nature_bloom.png', big[..., :3], big[..., 3])


def leaf():
    c = 128; big = np.zeros((512, 512, 4))
    for i in range(16):
        sh = Sheet(c, c, False); t = i / 16 * 2 * np.pi; W = 30 * abs(np.cos(t)) + 4; ang = 0.5 + 0.6 * np.sin(t); L = 92
        cs = LEAF if np.cos(t) > 0 else tuple(x * 0.8 + 0.12 for x in LEAF)
        sh.leaf(64 - L / 2 * np.sin(ang), 64 - L / 2 * np.cos(ang), ang, L, W, cs, 0.25 * np.sin(t), 0.08)
        j, q = divmod(i, 4); big[j * c:(j + 1) * c, q * c:(q + 1) * c] = np.dstack([sh.rgb, sh.a])
    save('nature_leaf.png', big[..., :3], big[..., 3])


def earth():
    n = 1024; r, a, e, dx, dy = disc(n, 71); g = np.random.default_rng(4); clod = noise((n, n), 26, 73) + 0.6 * noise((n, n), 9, 74); fine = noise((n, n), 3, 75)
    gy, gx = np.gradient(nd.gaussian_filter(clod, 3)); light = np.clip(0.42 - 7 * (gx + gy) + 0.10 * fine, 0, 1)
    crack = np.zeros((n, n)); wob = 0.22 * noise((n, n), 60, 76)
    for k in range(9):
        a0 = k / 9 * 2 * np.pi + g.uniform(-0.25, 0.25); d = np.abs((a + wob - a0 + np.pi) % (2 * np.pi) - np.pi) * r; reach = g.uniform(0.7, 0.97)
        crack = np.maximum(crack, smooth(0.030 * (1 - r / reach) + 0.004, 0.0, d - 0.010 * (1 - r / reach)) * (r < reach))
    body = smooth(0.62, 0.40, r + 0.13 * clod); crumbs = smooth(1.5, 1.9, clod + 0.5 * fine) * smooth(0.95, 0.55, r)
    rgb = tri(np.clip(light, 0, 1), (C('1C130C'), C('4A3623'), C('7E6343'))); moss = smooth(0.5, 1.2, noise((n, n), 40, 77)) * smooth(0.2, 0.45, r) * body
    rgb = rgb * (1 - 0.7 * moss[..., None]) + tri(np.clip(light + 0.1, 0, 1), LEAF) * 0.7 * moss[..., None]; rgb = rgb * (1 - 0.85 * crack)[..., None] * (1 - 0.6 * smooth(0.16, 0.0, r))[..., None]
    save('nature_earth.png', rgb, np.clip(np.maximum.reduce([body, crumbs, crack * 0.95]), 0, 1) * smooth(1, 0.96, r))


def band():
    r = np.random.default_rng(8); sh = Sheet(1024, 256)
    y, x = np.mgrid[0:1024, 0:256].astype(float); q = 1 - x / 256; S = lines(1024, 256, 81, 70, 4, True); streak = smooth(0.9, 1.9, S - 1.6 * q + 0.6) * smooth(1, 0.8, q)
    sh.rgb[:] = tri(np.clip(0.55 + 0.2 * S, 0, 1), LEAF); sh.a[:] = 0.75 * streak
    for i in range(24):
        z = r.uniform(0.55, 1.15); yy = i * 1024 / 24 + r.uniform(-20, 20); xx = 256 - r.uniform(16, 130)
        sh.leaf(yy, xx, np.pi / 2 + r.uniform(0.15, 0.95), 92 * z, 21 * z, LEAF, r.uniform(-0.5, 0.5), 0.08)
    lip = np.exp(-((q - 0.05) / 0.03) ** 2); sh.rgb = sh.rgb * (1 - lip[..., None]) + C('D8F0DC') * lip[..., None]; sh.a = np.maximum(sh.a, 0.9 * lip) * smooth(0, 0.015, q)
    sh.done('nature_band.png')


if __name__ == '__main__':
    for w in sys.argv[1:] or ['vine', 'bloom', 'leaf', 'earth', 'band']:
        globals()[w]()
