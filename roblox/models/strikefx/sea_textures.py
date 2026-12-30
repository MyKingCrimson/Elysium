"""Pictures of the heavy sea strike (StrikeSea.lua): water with weight, thrown as thousands of drops that hang together, fall and tear.
In their own colours: deep, sea, pale, foam. Foam never has round holes or equal ovals (owner's critic).
out/heavy: sea_splash (8x8, thrown up along the picture's height, falls back), sea_burst (8x8, a sheet that is smashed open),
sea_band (tiles along the cut), sea_foam (what runs out over the ground), sea_wet (the wet ground under it).
python3 sea_textures.py [splash burst band foam wet]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise, warp, CELL

DEEP, SEA, PALE, FOAM = (np.array(c, float) / 255 for c in ((22, 58, 84), (44, 112, 138), (138, 196, 204), (238, 248, 246)))


def ramp(k):
    """0 deep, 0.4 sea, 0.7 pale, 1 foam; in soft steps so that it reads as painted."""
    a, b, c = smooth(0.12, 0.34, k), smooth(0.46, 0.62, k), smooth(0.74, 0.86, k)
    rgb = DEEP + (SEA - DEEP) * a[..., None]
    rgb = rgb + (PALE - rgb) * b[..., None]
    return rgb + (FOAM - rgb) * c[..., None]


def splat(n, x, y, r, w):
    """Drops of a few sizes onto the grid, each as wide as it is and w thick."""
    out = np.zeros((n, n))
    for lo, hi, s in ((0, 1.1, 0.8), (1.1, 1.7, 1.4), (1.7, 2.6, 2.1), (2.6, 9, 3.2)):
        m = (r >= lo) & (r < hi) & (x > 1) & (x < n - 2) & (y > 1) & (y < n - 2)
        if not m.any(): continue
        h = np.zeros((n, n)); np.add.at(h, (y[m].astype(int), x[m].astype(int)), w[m])
        out += nd.gaussian_filter(h, s) * s * s * 6.28
    return out


def book(name, step):
    """step(i, n) -> x, y, radius, thickness, tone of every drop; the tone runs with the water, so its streaks are drawn along the throw."""
    big = np.zeros((CELL * 8, CELL * 8, 4)); n = CELL * 2
    edge = np.minimum(np.arange(CELL), np.arange(CELL)[::-1]) / 5.0
    mask = np.clip(np.minimum.outer(edge, edge), 0, 1)
    for i in range(64):
        x, y, r, w, tone = step(i, n)
        d = splat(n, x, y, r, w); k = splat(n, x, y, r, w * tone) / np.maximum(d, 1e-4)
        s = nd.gaussian_filter(d, 0.7)
        a = smooth(0.3, 0.5, s)
        rim = 1 - smooth(0.45, 0.8, s)
        rgb = ramp(np.clip(k + 0.45 * rim, 0, 1))
        pre = (rgb * a[..., None]).reshape(CELL, 2, CELL, 2, 3).mean((1, 3)); al = a.reshape(CELL, 2, CELL, 2).mean((1, 3))
        rgb = np.where(al[..., None] > 1e-3, pre / np.maximum(al[..., None], 1e-3), PALE)
        r_, c = divmod(i, 8)
        big[r_ * CELL:(r_ + 1) * CELL, c * CELL:(c + 1) * CELL] = np.dstack([rgb, al * mask])
    save(name, big[..., :3], big[..., 3])


def curve(r, n, waves):
    """A ragged line over 0..1 with high thin peaks: how far each part of the water is thrown."""
    x = np.linspace(0, 1, n); y = np.zeros(n)
    for _ in range(waves):
        at, w, h = r.uniform(0, 1), r.uniform(0.008, 0.05), r.uniform(0.15, 1) ** 1.8
        y = np.maximum(y, h * np.exp(-np.abs((x - at) / w) ** 1.5))
    return y


def splash():
    r = np.random.default_rng(8); m = 42000
    u = r.uniform(0, 1, m); a = (u - 0.5) * 2
    reach = np.interp(u, np.linspace(0, 1, 800), 0.34 + 0.66 * curve(r, 800, 30)) * (1 - 0.35 * np.abs(a) ** 2.5)
    line = np.interp(u, np.linspace(0, 1, 260), noise((1, 260), (0, 2), 5)[0])
    f = r.uniform(0, 1, m) # place along its own jet: 1 = the tip
    born = (1 - f) * 15
    v = reach * (0.42 + 0.58 * f)
    size = r.choice([0.8, 1.3, 2, 3], m, p=[0.5, 0.27, 0.17, 0.06]); wob = r.normal(0, 1, (2, m))
    tone = 0.36 + 0.2 * line + 0.5 * smooth(0.62, 1, f + 0.12 * wob[0]) + 0.05 * wob[1]
    def step(i, n):
        t = (i + 2 - born) / 60; on = t > 0
        up = (3.1 * v * t - 2.75 * t * t) * np.cos(a * 0.55)
        spread = 0.016 + 0.045 * t
        x = n * (0.5 + a * (0.15 + 0.62 * v * t) + spread * wob[0] * 0.55)
        y = n * (0.96 - up + spread * wob[1] * 0.8)
        on &= (y < n * 0.965)
        old = smooth(0.5, 1.0, t)
        w = 0.052 * (1 - 0.75 * old) * (1 - smooth(50, 63, i))
        return x[on], y[on], size[on], w[on], (tone + 0.35 * old)[on]
    book('sea_splash.png', step)


def burst():
    r = np.random.default_rng(23); m = 46000
    u = r.uniform(0, 1, m); a = u * 2 * np.pi
    c = curve(r, 1400, 60); c = np.maximum(c, np.roll(c, 700) * 0.4)
    reach = np.interp(u, np.linspace(0, 1, 1400), 0.36 + 0.64 * c)
    line = np.interp(u, np.linspace(0, 1, 700), noise((1, 700), (0, 2.2), 6)[0])
    f = r.uniform(0, 1, m) ** 0.75
    size = r.choice([0.8, 1.3, 2, 3], m, p=[0.5, 0.27, 0.17, 0.06]); wob = r.normal(0, 1, (2, m))
    tone = 0.36 + 0.2 * line + 0.5 * smooth(0.66, 1, f + 0.12 * wob[0]) + 0.05 * wob[1]
    def step(i, n):
        t = (i + 2.5) / 64
        go = 0.49 * reach * (1 - np.exp(-5.5 * t)) * np.clip(f - 0.0 + 0.9 * smooth(0.12, 1, t) * (1 - f), 0, 1) / (1 - np.exp(-5.5))
        spread = 0.008 + 0.02 * t
        x = n * (0.5 + go * np.cos(a) + spread * wob[0]); y = n * (0.5 + go * np.sin(a) * 0.95 + spread * wob[1] + 0.13 * t * t)
        w = 0.05 * (0.35 + 1.5 * smooth(0, 0.3, t)) * (1 - 0.8 * smooth(0.35, 0.95, t)) * np.ones(m)
        return x, y, size, w, tone + 0.4 * smooth(0.4, 1, t)
    book('sea_burst.png', step)


def band():
    """The sheet of water behind the blade: a heavy lip on top, long streaks, a torn hanging edge. Tiles along x."""
    h, w = 256, 1024
    v = np.mgrid[0:h, 0:w][0] / h
    y, x = warp((h, w), 5, 22, 9)
    def nz(sy, sx, seed):
        m = noise((h, w), (sy, sx), seed, True)
        return nd.map_coordinates(m, [np.clip(y, 0, h - 1), x], order=1, mode='grid-wrap')
    long, fine, tear = nz(7, 60, 1), nz(2.6, 34, 2), noise((h, w), (30, 9), 3, True)
    hang = 0.62 + 0.15 * noise((1, w), (0, 26), 4, True) + 0.07 * noise((1, w), (0, 8), 6, True) # how far down it hangs here
    body = smooth(0.03, -0.03, v - hang - 0.03 * tear)
    drops = smooth(1.5, 1.75, noise((h, w), (7, 5), 9, True)) * smooth(0.3, 0.0, v - hang) * (v > hang)
    lip = np.exp(-(v / 0.09) ** 2)
    k = 0.3 + 0.17 * long + 0.1 * fine + 0.75 * lip + 0.42 * smooth(0.13, 0.0, hang - v)
    k = k + 0.3 * smooth(0.9, 1.6, fine + 0.6 * long)
    a = np.maximum(body * (0.9 - 0.12 * smooth(-0.3, 1, long)), drops) * smooth(0, 0.02, v)
    save('sea_band.png', np.rot90(ramp(np.clip(np.where(v > hang, 0.8, k), 0, 1)), -1), np.rot90(a, -1)) # upright, as every beam's picture


def polar(n, seed):
    y, x = np.mgrid[0:n, 0:n].astype(float)
    dx, dy = x - n / 2 + noise((n, n), 26, seed) * 8, y - n / 2 + noise((n, n), 26, seed + 1) * 8
    r = np.hypot(dx, dy) / (n / 2); a = np.arctan2(dy, dx)
    return r, a


def ragged(a, seed, amount):
    g = np.random.default_rng(seed); out = np.zeros_like(a)
    for k in (2, 3, 5, 8, 13, 21): out += np.sin(a * k + g.uniform(0, 6.28)) * g.uniform(0.5, 1) / k ** 0.55
    return out * amount


def foam():
    """Foam that ran out from the middle: a thick torn front, behind it streaks drawn outward that are breaking up."""
    n = 1024
    r, a = polar(n, 81)
    front = 0.83 + ragged(a, 5, 0.045)
    q = r - front
    # noise that is long in the way the water ran
    ang = (a + np.pi) / (2 * np.pi) * 1024
    m = noise((512, 1024), (22, 5), 82, True) * 0.7 + noise((512, 1024), (7, 2.6), 83, True) * 0.5
    s = nd.map_coordinates(m, [np.clip(r * 300, 0, 511), ang], order=1, mode='grid-wrap')
    lace = noise((n, n), 5, 84) * 0.5 + noise((n, n), 12, 85) * 0.5
    lip = np.exp(-(np.minimum(q, 0) / 0.055) ** 2) * (q < 0.012)
    f = 1.5 * lip + 0.62 * s + 0.4 * lace - 0.32 - 0.95 * smooth(0.0, -0.75, q)
    al = smooth(0.12, 0.42, f) * smooth(0.014, 0.0, q + 0.01 * lace)
    k = 0.72 + 0.3 * smooth(0.2, 0.9, f)
    im, al = ramp(k).reshape(512, 2, 512, 2, 3).mean((1, 3)), al.reshape(512, 2, 512, 2).mean((1, 3))
    save('sea_foam.png', im, al)


def wet():
    """Water lying on the ground: dark, see-through, with streaks of sky in it."""
    n = 512
    r, a = polar(n, 81)
    q = r - (0.83 + ragged(a, 5, 0.045))
    m = noise((512, 1024), (26, 9), 91, True)
    s = nd.map_coordinates(m, [np.clip(r * 300, 0, 511), (a + np.pi) / (2 * np.pi) * 1024], order=1, mode='grid-wrap')
    k = 0.2 + 0.09 * s + 0.45 * smooth(1.1, 1.9, s)
    save('sea_wet.png', ramp(np.clip(k, 0, 1)), smooth(0.01, -0.12, q) * (0.62 + 0.25 * smooth(1.1, 1.9, s)))


if __name__ == '__main__':
    for w in sys.argv[1:] or ['splash', 'burst', 'band', 'foam', 'wet']:
        globals()[w]()
