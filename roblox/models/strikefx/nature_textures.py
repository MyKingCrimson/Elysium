"""Pictures of the heavy nature strike (StrikeNature.lua): a storm of what grows where they fight. Painted without colour (pale, light and shade only):
the game tints them for the place and the season (StrikeComboData.natureHeavy.Kinds).
out/heavy, for each of five shapes (petal, leaf, needle, seed, bloom): nature_<shape>.png (4x4: one of them as it tumbles) and nature_<shape>_stream.png
(upright, tiles: hundreds of them in a wind that runs down the picture).
python3 nature_textures.py [petal leaf needle seed bloom]"""
import sys
import numpy as np
from fire_textures import save, smooth, noise
from sea_textures import lines

C = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
HEART = (C('6E6A66'), C('B8B2A8'), C('F4EFE4'))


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

    def heart(self, y0, x0, r, cs=None, flat=1.0):
        def paint(Y, X):
            d = np.hypot(X, Y / flat) / r; seeds = 0.5 + 0.5 * np.cos(X * 9 / r) * np.cos(Y * 9 / r / flat)
            return tri(np.clip(0.75 - 0.5 * d * d + 0.25 * seeds - 0.15 * (Y / r), 0, 1), cs or HEART), smooth(1.05, 0.9, d)
        self.lay(y0, x0, r * 1.2, paint)

    def blossom(self, y0, x0, r, cs, n=5, turn=0.0, op=1.0, flat=1.0, wide=0.52, notch=0.14):
        """A flower from the front. flat < 1 = seen from the side a little."""
        for ring, z in ((0, 1.0), (1, 0.62)):
            for k in sorted(range(n), key=lambda k: np.sin((k + ring * 0.5) / n * 2 * np.pi + turn)):
                a = (k + ring * 0.5) / n * 2 * np.pi + turn; v = np.array([np.sin(a) * flat, np.cos(a)]); L = r * z * np.hypot(*v) * op
                self.petal(y0, x0, np.arctan2(v[0], v[1]), max(L, 2), r * z * wide * (0.6 + 0.4 * flat) * op, cs, 0, notch, shade=0.9 + 0.1 * ring)
        self.heart(y0, x0, r * 0.2 * op, flat=0.5 + 0.5 * flat)


def frames(name, draw, c=256, spin=False):
    # a flower grows and opens within a third of its life, stands, then closes and goes back into the ground
    big = np.zeros((4 * c, 4 * c, 4))
    for i in range(16):
        sh = Sheet(c, c, False); draw(sh, i, i / 15 if spin else float(np.interp(i, (0, 6, 12, 13, 14, 15), (0.04, 1, 1, 0.75, 0.42, 0.12)))); edge = smooth(0, 5, np.minimum(np.arange(c), np.arange(c)[::-1])); a = sh.a * edge[None] * np.where(np.arange(c) < c / 2, edge, 1)[:, None]
        j, q = divmod(i, 4); big[j * c:(j + 1) * c, q * c:(q + 1) * c] = np.dstack([sh.rgb, a])
    save(name, big[..., :3], big[..., 3])


PALE = (C('8E8A8C'), C('D2CECF'), C('FFFFFF')); DIM = tuple(c * 0.80 for c in PALE)


def one(sh, kind, y, x, ang, L, r, cs=PALE, flat=None):
    """One of them, its root at y x. flat = how much of its face is seen (1 = all of it)."""
    f = r.uniform(0.35, 1) if flat is None else flat; bend = r.uniform(-0.5, 0.5)
    if kind == 'petal': sh.petal(y, x, ang, L, L * 0.44 * f + 1, cs, bend, 0.12)
    elif kind == 'leaf': sh.leaf(y, x, ang, L * 1.15, L * 0.46 * f + 1, cs, bend, 0.10, L > 26)
    elif kind == 'needle':
        for k in (-1, 1): sh.leaf(y, x, ang + 0.07 * k * f, L * 1.45, max(2.0, L * 0.085), cs, 0.5 * bend + 0.6 * k * f, 0, False)
    elif kind == 'seed':
        # a stalk, and a parasol of fine hairs at its end
        dy, dx = np.sin(ang), np.cos(ang); ey, ex = y + dy * L * 0.6, x + dx * L * 0.6
        def paint(Y, X):
            t = (X * dx + Y * dy) / L; v = (-X * dy + Y * dx); stalk = smooth(1.5, 0.4, np.abs(v)) * (t > 0) * (t < 0.6); grain = smooth(1.2, 0.8, np.hypot((t - 0.02) / 0.10, v / max(1.6, 0.035 * L)))
            return tri(np.clip(0.75 - 0.6 * grain, 0, 1), cs), np.maximum(stalk * 0.9, grain)
        sh.lay(y, x, L * 0.75, paint); R = L * 0.42; m = max(9, int(R * 0.7))
        def hair(Y, X):
            a = np.arctan2(Y, X) - ang; d = np.hypot(X, Y) / R; open_ = 1.5; k = np.clip(np.round((a + open_) / (2 * open_) * m), 0, m) / m * 2 * open_ - open_
            a = (a + np.pi) % (2 * np.pi) - np.pi; off = np.abs(a - k) * d * R; al = smooth(1.3, 0.3, off) * smooth(1.0, 0.8, d) * (d > 0.05) * 0.9 + 0.22 * smooth(1, 0.7, d) * (np.abs(a) < open_ + 0.1)
            return tri(np.clip(0.55 + 0.5 * d, 0, 1), cs), al
        sh.lay(ey, ex, R * 1.1, hair)
    else:
        if r.random() < 0.72: sh.blossom(y, x, L * 0.62, cs, 5, r.uniform(0, 6), 1.0, 0.5 + 0.5 * f, 0.55, 0.16)
        else: crystal(sh, y, x, L * 0.5, r.uniform(0, 6))


def crystal(sh, y0, x0, R, turn):
    def paint(Y, X):
        d = np.hypot(X, Y) / R; a = (np.arctan2(Y, X) + turn) % (np.pi / 3); a = np.minimum(a, np.pi / 3 - a); u, v = d * np.cos(a), d * np.sin(a)
        arm = smooth(0.09, 0.03, v) * (u < 1); tw = 0
        for q in (0.42, 0.68): tw = np.maximum(tw, smooth(0.07, 0.02, np.abs(v - (u - q) * 1.5)) * (u > q) * (v < 0.26))
        return np.ones(X.shape + (3,)) * 0.98, np.maximum(arm, tw) * smooth(1.05, 0.95, d)
    sh.lay(y0, x0, R * 1.05, paint)


COUNT = dict(petal=720, leaf=560, needle=950, seed=340, bloom=360); SIZE = dict(petal=(9, 36), leaf=(11, 42), needle=(12, 38), seed=(20, 52), bloom=(12, 40))


def stream(kind):
    """Dense in the middle, single ones outside, small and dim ones behind."""
    r = np.random.default_rng(12); sh = Sheet(1024, 256); q = np.abs(np.arange(256) - 127.5) / 128
    S = lines(1024, 256, 91, 130, 4, True); sh.rgb[:] = 0.92; sh.a[:] = 0.26 * smooth(0.3, 1.7, S + 0.3 - 1.2 * q) * smooth(0.8, 0.3, q) # the air between them
    s0, s1 = SIZE[kind]; zs = np.sort(r.uniform(0, 1, COUNT[kind]))
    for i, z in enumerate(zs):
        L = s0 + (s1 - s0) * z ** 2.2; x = np.clip(128 + 46 * r.normal(), 4 + L, 252 - L)
        one(sh, kind, (i * 0.61803 % 1) * 1024, x, np.pi / 2 + r.uniform(-0.8, 0.8) * (0.5 if kind == 'needle' else 1), L, r, tuple(c * (0.66 + 0.34 * z) for c in PALE))
    sh.a *= smooth(1, 0.94, q); save(f'nature_{kind}_stream.png', sh.rgb, sh.a)


def tumble(kind):
    def draw(sh, i, _):
        t = i / 16 * 2 * np.pi; r = np.random.default_rng(3); face = abs(np.cos(t)); cs = PALE if np.cos(t) > 0 else DIM; ang = 0.9 + 0.5 * np.sin(t)
        if kind == 'bloom': sh.blossom(64, 64, 54, cs, 5, t / 5, 1.0, 0.35 + 0.65 * face, 0.55, 0.16)
        else: L = 92 if kind != 'needle' else 74; one(sh, kind, 64 - L / 2 * np.sin(ang), 64 - L / 2 * np.cos(ang), ang, L, r, cs, 0.15 + 0.85 * face)
    frames(f'nature_{kind}.png', draw, 128, True)


if __name__ == '__main__':
    for w in sys.argv[1:] or ['petal', 'leaf', 'needle', 'seed', 'bloom']:
        tumble(w); stream(w)
