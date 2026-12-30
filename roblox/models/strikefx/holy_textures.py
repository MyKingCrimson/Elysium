"""Pictures of the heavy holy strike (StrikeHoly.lua): light as a thing with an edge. Gold where it is thin, warm white only in the hottest core.
out/heavy: holy_chain (links, tiles), holy_cuff (the shackle at its end), holy_shaft (the column, sky at the top, its foot
at the foot), holy_fall (glints that run down it, tiles), holy_pool (light on the ground), holy_band (tiles, what the blade leaves, its path on the right).
python3 holy_textures.py [chain cuff shaft fall pool band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines, disc, around

DARK, GOLD, LIGHT, CORE = (np.array(c, float) / 255 for c in ((140, 70, 14), (224, 140, 36), (250, 196, 104), (255, 242, 214)))


def ramp(k):
    xs = (0, 0.4, 0.72, 1); cs = np.array((DARK, GOLD, LIGHT, CORE))
    return np.stack([np.interp(k, xs, cs[:, c]) for c in range(3)], -1)


IRON = np.array(((78, 44, 16), (190, 124, 38), (246, 198, 104), (255, 246, 222)), float) / 255 # the chains: heavier than light, still gold


def forged(k):
    return np.stack([np.interp(k, (0, 0.38, 0.72, 1), IRON[:, c]) for c in range(3)], -1)


def tube(X, Y, half, rx, r):
    """A link seen from the front: a wire of radius r along a stadium. Returns how far inside the wire (1 its middle) and its slope to the light."""
    dy = np.maximum(np.abs(Y) - half, 0) * np.sign(Y); d = np.hypot(X, dy); off = d - rx
    n = np.maximum(d, 1e-6); return 1 - np.abs(off) / r, off / r * X / n, off / r * dy / n


def metal(t, nx, ny, seed):
    """Forged gold: dark in its hollows, one hard glint towards the light, a warm edge."""
    h, w = t.shape; nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0, 1)); l = -0.55 * nx - 0.45 * ny + 0.70 * nz
    ham = 0.05 * noise((h, w), (14, 12), seed, True); g = smooth(0.90, 0.985, l + 0.6 * ham)
    k = 0.02 + 0.62 * np.clip(l, 0, 1) ** 1.6 + ham + 0.55 * g + 0.30 * smooth(0.30, 0.02, t) * (nx > 0)
    return np.clip(k, 0, 1), smooth(0.0, 0.10, t)


def chain():
    """Four links down the picture, each turned a quarter against the next; tiles."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); X = x - w / 2 + 0.5; r = 25.0; k = np.zeros((h, w)); a = np.zeros((h, w))
    def near(c): return (y - c + h / 2) % h - h / 2
    for c in (128, 640):
        t, nx, ny = tube(X, near(c), 88, 58, r); m, al = metal(t, nx, ny, 3 + c); k = np.where(al > 0, k * (1 - al) + m * al, k); a = np.maximum(a, al)
    for c in (384, 896): # on its edge: a bar that goes through the two others, its shade on them
        Y = near(c); dy = np.maximum(np.abs(Y) - 118, 0) * np.sign(Y); d = np.hypot(X, dy); t = 1 - d / (r * 1.12)
        k *= 1 - 0.6 * smooth(-0.55, 0, t) * smooth(60, 118, np.abs(Y)); m, al = metal(t, X / (r * 1.12), dy / (r * 1.12), 5 + c)
        k = k * (1 - al) + m * al; a = np.maximum(a, al)
    glow = np.maximum(nd.gaussian_filter(a, 15, mode=('wrap', 'constant')), 0) * 0.5 * smooth(0, 0.12, x / w) * smooth(1, 0.88, x / w)
    rgb = forged(k) * a[..., None] + ramp(np.full_like(k, 0.62)) * (1 - a[..., None])
    save('holy_chain.png', rgb, np.maximum(a, glow))


def cuff():
    """The shackle round a limb, the limb runs down the picture."""
    n = 256; y, x = np.mgrid[0:n, 0:n].astype(float); X = (x + 0.5) / n * 2 - 1; Y = (y + 0.5) / n * 2 - 1; nx = X / 0.84
    bend = 0.10 * np.sqrt(np.clip(1 - nx ** 2, 0, 1)); q = (Y - bend) / 0.50; al = smooth(1, 0.94, np.abs(nx)) * smooth(1, 0.94, np.abs(q))
    rim = np.exp(-((np.abs(q) - 0.82) / 0.12) ** 2); l = np.clip(-0.55 * nx + 0.75 * np.sqrt(np.clip(1 - nx ** 2, 0, 1)), 0, 1)
    k = 0.03 + 0.55 * l ** 1.8 * (0.75 + 0.5 * rim) + 0.35 * smooth(0.90, 0.99, l) + 0.03 * noise((n, n), 7, 4) - 0.22 * np.exp(-((np.abs(q) - 0.62) / 0.05) ** 2)
    t, a_, b_ = tube(X * 128, (Y - 0.08) * 128, 1, 27, 11); m, ra = metal(t, a_, b_, 9); k = np.where(ra > 0, k * (1 - ra) + m * ra, k * (1 - 0.4 * smooth(-0.6, 0, t)))
    glow = nd.gaussian_filter(al, 14) * 0.5 * smooth(1, 0.85, np.abs(X)) * smooth(1, 0.85, np.abs(Y))
    save('holy_cuff.png', forged(np.clip(k, 0, 1)) * al[..., None] + ramp(np.full((n, n), 0.62)) * (1 - al[..., None]), np.maximum(al, glow))


def shaft():
    h, w = 1024, 512; y, x = np.mgrid[0:h, 0:w].astype(float); Y = y / (h - 1); X = (x / (w - 1) - 0.5) * 2
    r = np.random.default_rng(5); a = np.zeros((h, w)); hot = np.zeros((h, w))
    for i in range(15): # single rays, each with its own width and length, none of them exactly alike
        c = r.normal(0, 0.36); c = np.clip(c, -0.78, 0.78); b = r.uniform(0.02, 0.13) * (1 - 0.5 * abs(c)); s = r.uniform(0.25, 0.6) * (1 - 0.5 * abs(c)); top = r.uniform(0.0, 0.35)
        ray = np.exp(-np.abs((X - c * (0.86 + 0.14 * Y)) / b) ** 1.7) * smooth(top, top + 0.3, Y) * s; a = 1 - (1 - a) * (1 - ray)
    core = np.exp(-(X / 0.11) ** 2) + 0.45 * np.exp(-((X - 0.06) / 0.30) ** 2); core = np.clip(core, 0, 1); a = 1 - (1 - a) * (1 - 0.92 * core); hot = core
    a *= smooth(0, 0.25, Y) * smooth(1, 0.97, Y) * smooth(1, 0.9, np.abs(X)); a = np.clip(a + 0.09 * noise((h, w), (170, 3), 7) * a, 0, 1)
    save('holy_shaft.png', ramp(np.clip(0.30 + 0.72 * hot + 0.25 * a, 0, 1)), a)


def fall():
    h, w = 512, 256; x = np.mgrid[0:h, 0:w][1] / (w - 1) * 2 - 1
    S = lines(h, w, 21, 44, 2.4, True); f = smooth(1.5, 2.4, S) * smooth(1, 0.55, np.abs(x))
    save('holy_fall.png', ramp(np.clip(0.75 + 0.3 * f, 0, 1)), f)


def pool():
    n = 1024; r, a, e, dx, dy = disc(n, 31); g = np.random.default_rng(9)
    ray = around(noise((512, 1600), (130, 3), 33, True), r, a); ray2 = around(noise((512, 1600), (180, 40), 34, True), r, a)
    reach = np.clip(0.72 + 0.05 * ray + 0.10 * ray2, 0.3, 0.98)
    body = smooth(1, 0.15, r / reach) ** 1.25; hot = np.exp(-(r / 0.16) ** 2)
    al = np.clip(0.80 * body * (0.85 + 0.09 * ray + 0.08 * ray2) + 0.6 * hot, 0, 1) * smooth(1, 0.94, r)
    save('holy_pool.png', ramp(np.clip(0.26 + 0.42 * body + 0.6 * hot + 0.07 * ray * body, 0, 1)), al)


def band():
    h, w = 1024, 256; x = np.mgrid[0:h, 0:w][1] / w; q = 1 - x
    S = lines(h, w, 41, 90, 3, True); L = lines(h, w, 43, 120, 9, True)
    lip = np.exp(-((q - 0.05) / 0.028) ** 2); veil = smooth(1.0, 0.0, q) ** 1.6
    a = np.clip(lip + veil * (0.30 + 0.45 * smooth(0.3, 1.7, S + 0.4 * L)), 0, 1) * smooth(0, 0.02, q) * smooth(1, 0.95, q)
    save('holy_band.png', ramp(np.clip(0.30 + 0.75 * lip + 0.2 * smooth(0.8, 2, S), 0, 1)), a)


if __name__ == '__main__':
    for w in sys.argv[1:] or ['chain', 'cuff', 'shaft', 'fall', 'pool', 'band']:
        globals()[w]()
