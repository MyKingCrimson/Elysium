"""Pictures of the heavy death strike (StrikeDeath.lua): the essence of death. Black, with an edge like black light; nothing of a body, nothing red.
out/heavy: death_band (upright, tiles, the blade's path on the right: a cut out of the world), death_bound (upright: a ruled line that loses its order towards the foot),
death_rot (upright, tiles: how it breaks up whatever it lies on), death_shred (4x4: a piece that comes away and is less and less), death_flash (one light, from the front).
python3 death_textures.py [band bound rot shred flash]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines

C = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
VOID, DEEP, EDGE, LIGHT = C('050309'), C('1B1040'), C('5A3BFF'), C('D9D0FF')


def black(d, rim=5.0, inner=0.55):
    """d = pixels inside the shape. Black, and a thin edge of black light."""
    e = np.exp(-(np.maximum(d, 0) / rim) ** 1.4); hot = np.exp(-(np.maximum(d, 0) / (rim * 0.35)) ** 2) * inner
    rgb = VOID + (DEEP - VOID) * np.clip(e * 1.6, 0, 1)[..., None]; rgb = rgb + (EDGE - rgb) * e[..., None]
    return rgb + (LIGHT - rgb) * hot[..., None]


def cells(h, w, n, seed, stretch=1.0, wrap=True):
    """Angular pieces. Returns the distance to the nearest edge between two of them and a number for each."""
    r = np.random.default_rng(seed); p = r.uniform(0, 1, (n, 2)) * (h, w); q = np.concatenate([p + (k * h, 0) for k in ((-1, 0, 1) if wrap else (0,))]); ids = np.tile(r.uniform(0, 1, n), 3 if wrap else 1)
    y, x = np.mgrid[0:h, 0:w].astype(float); a, b = np.full((h, w), 1e9), np.full((h, w), 1e9); who = np.zeros((h, w)); pa = np.zeros((h, w, 2)); pb = np.zeros((h, w, 2))
    for (yy, xx), i in zip(q, ids):
        d = ((y - yy) / stretch) ** 2 + (x - xx) ** 2; first = d < a; second = ~first & (d < b)
        b = np.where(first, a, np.where(second, d, b)); pb = np.where(first[..., None], pa, np.where(second[..., None], (yy / stretch, xx), pb)); a = np.where(first, d, a); pa = np.where(first[..., None], (yy / stretch, xx), pa); who = np.where(first, i, who)
    return (b - a) / (2 * np.maximum(np.hypot(*np.moveaxis(pb - pa, -1, 0)), 1)), who


def depth(a):
    """How many pixels inside a shape; the picture goes on above and below."""
    h = a.shape[0]; return nd.distance_transform_edt(np.concatenate([a, a, a]))[h:2 * h]


def band():
    h, w = 1024, 256; q = 1 - np.mgrid[0:h, 0:w][1] / w; _, who = cells(h, w, 150, 4, 2.6)
    _, small = cells(h, w, 420, 5, 2.2); a = (q + 0.62 * (who - 0.5) + 0.22 * (small - 0.5) < 0.52) & (q > 0.02) & (q < 0.96)
    d = depth(a); save('death_band.png', black(d, 5), smooth(0, 1.6, d) * 0.98)


def bound():
    """A bound of the oldest law: ruled dead straight at the top, out of order from the middle on, nothing at the foot. 29 studs by 3 (StrikeComboData.deathHeavy.Bound)."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); L, W = 29.0, 3.0; Y = y / h * L; X = (x + 0.5) / w * W - W / 2; r = np.random.default_rng(17); best = np.full((h, w), -9.0)
    def bar(cx, cy, lx, ly, a): # studs; how far inside
        n = np.abs(Y - cy) < ly + 1
        u = (X[n] - cx) * np.cos(a) + (Y[n] - cy) * np.sin(a); v = -(X[n] - cx) * np.sin(a) + (Y[n] - cy) * np.cos(a); best[n] = np.maximum(best[n], np.minimum(lx - np.abs(u), ly - np.abs(v)))
    step = 0.5; k = int(L / step)
    for q, thick, many in ((0, 0.075, 5), (-0.27, 0.022, 2), (0.31, 0.022, 2)): # one line and two hairs ruled beside it
        bar(q, 0, thick, 11.2 if q == 0 else 9.6 + 3 * q, 0)
        for i in range(int((22 if q == 0 else 19) * 0.5), k):
            cy = i * step; t = np.clip((cy / L - 0.36) / 0.6, 0, 1); go = t ** 1.35
            for _ in range(many):
                if r.uniform() < 0.25 + 0.75 * t: continue
                m = r.uniform(0.4, 1); bar(q + r.normal(0, 0.46) * go, cy + r.uniform(-0.5, 0.5) * step, (thick + 0.03) * (1 + 1.6 * go * r.uniform()) * (1 - 0.4 * t), step * 0.62 * m * (1 - 0.4 * t), r.normal(0, 0.95) * go)
    best[(X < -W / 2 + 0.05) | (X > W / 2 - 0.05)] = -9; best[-6:] = -9
    save('death_bound.png', black(best * 85, 3.4, 0.9), smooth(-0.012, 0.012, best))


def rot():
    h, w = 1024, 256; x = np.abs(np.mgrid[0:h, 0:w][1] / (w - 1) * 2 - 1); edge, who = cells(h, w, 120, 12, 1.5); e2, w2 = cells(h, w, 460, 13, 1.3)
    grow = noise((h, w), (70, 40), 15, True); grow = grow / grow.std(); a = (who + 0.16 * grow > 0.40 + 0.5 * x ** 3) | (edge < 3.4 * (1 - x)) | ((w2 > 0.86) & (x < 0.85)); a &= x < 0.97
    d = depth(a); save('death_rot.png', black(d, 4.5, 0.6), smooth(0, 1.6, d) * 0.97)


def shred():
    c = 128; big = np.zeros((4 * c, 4 * c, 4)); y, x = np.mgrid[0:c, 0:c] - c / 2 + 0.5; r = np.random.default_rng(5); cuts = [(r.uniform(0, 6.28), r.uniform(14, 34)) for _ in range(6)]; holes = [(r.uniform(-30, 30), r.uniform(-30, 30), r.uniform(0, 6.28)) for _ in range(12)]
    for i in range(16):
        t = i / 15; turn = 0.5 * t; flat = 0.55 + 0.45 * np.cos(i / 16 * 6.283); X = (x * np.cos(turn) + y * np.sin(turn)) / flat; Y = -x * np.sin(turn) + y * np.cos(turn); d = np.full((c, c), 99.0)
        for a, k in cuts: d = np.minimum(d, k * 1.35 * (1 - 0.35 * t) - (X * np.cos(a) + Y * np.sin(a)))
        for hx, hy, a in holes[:int(t * 12)]: d = np.minimum(d, np.maximum(np.abs((X - hx) * np.cos(a) + (Y - hy) * np.sin(a)) - 7 * t, np.abs(-(X - hx) * np.sin(a) + (Y - hy) * np.cos(a)) - 26 * t))
        d = nd.distance_transform_edt((d > 0) & (np.abs(x) < 61) & (np.abs(y) < 61)); j, q = divmod(i, 4); big[j * c:(j + 1) * c, q * c:(q + 1) * c] = np.dstack([black(d, 4.5, 0.6), smooth(0, 1.6, d)])
    save('death_shred.png', big[..., :3], big[..., 3])


def flash():
    n = 512; y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1; r = np.hypot(x, y); t = np.arctan2(y, x); q = np.random.default_rng(2); ray = np.zeros((n, n))
    for i in range(16):
        a = q.uniform(-np.pi, np.pi); L = q.uniform(0.35, 1.0); d = np.abs((t - a + np.pi) % (2 * np.pi) - np.pi) * r; ray = np.maximum(ray, smooth(0.018 * (1 - r / L), 0, d) * (r < L) * np.clip(1 - r / L, 0, 1) ** 0.5)
    for a, L in ((0.10, 1.0), (0.10 + np.pi, 0.95), (np.pi / 2 + 0.05, 0.7), (-np.pi / 2 + 0.05, 0.8)):
        d = np.abs((t - a + np.pi) % (2 * np.pi) - np.pi) * r; ray = np.maximum(ray, smooth(0.05 * (1 - r / L), 0, d) * (r < L))
    core = np.exp(-(r / 0.17) ** 2); halo = 0.5 * np.exp(-(r / 0.32) ** 1.6) * smooth(0.95, 0.4, r); a = np.clip(core * 1.5 + halo + ray, 0, 1) * smooth(1, 0.85, r); k = np.clip(core * 1.6 + 0.75 * ray, 0, 1)
    save('death_flash.png', EDGE + (np.ones(3) - EDGE) * k[..., None], a)


if __name__ == '__main__':
    for w in sys.argv[1:] or ['band', 'bound', 'rot', 'shred', 'flash']:
        globals()[w]()
