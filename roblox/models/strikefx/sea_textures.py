"""Pictures of the heavy sea strike (StrikeSea.lua): one body of water with weight, painted in long lines that run the way it flows.
In their own colours: deep, sea, pale, foam. Foam never has round holes or equal ovals (owner's critic).
out/heavy: sea_whip (water under pressure, tiles), sea_lance (what it drives through them, from a needle at the top to a cone at the foot), sea_jet (a rope of thrown water, its head at the foot),
sea_pool (water lying on the ground), sea_front (its foam edge), sea_band (tiles, the water a blade drags).
python3 sea_textures.py [whip lance jet pool front band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise

DEEP, SEA, PALE, FOAM = (np.array(c, float) / 255 for c in ((26, 71, 107), (61, 138, 173), (158, 214, 230), (240, 247, 245)))


def ramp(k):
    """0 deepest, 0.35 deep, 0.6 sea, 0.85 pale, 1 foam."""
    xs = (0, 0.32, 0.58, 0.82, 1); cs = np.array((DEEP * 0.62, DEEP, SEA, PALE, FOAM))
    return np.stack([np.interp(k, xs, cs[:, c]) for c in range(3)], -1)


def over(rgb, a, c, k):
    k = np.clip(k, 0, 1)[..., None]
    return rgb * (1 - k) + c * k, a


def lines(h, w, seed, along, across, wrap=False):
    """Streaks along the height: each `along` long and `across` wide, in two sizes."""
    a = noise((h, w), (along, across), seed, wrap); b = noise((h, w), (along * 0.6, across * 0.36), seed + 1, wrap)
    m = 0.62 * a + 0.38 * b
    return m / m.std()


def whip():
    """Water under the pressure of the deep: a jet wrung like a rope, strands of clear and white water wound round each other, needles of spray torn off its skin. Tiles."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); X = (x / (w - 1) - 0.5) * 2; Y = y / h
    e1, e2 = (0.50 + 0.035 * noise((h, 1), (46, 0), s_, True) + 0.030 * noise((h, 1), (8, 0), s_ + 1, True) for s_ in (11, 13))
    edge = np.where(X < 0, e1, e2); q = np.abs(X) / edge; round_ = np.arcsin(np.clip(X / edge, -1, 1))
    turn = 2 * np.pi * Y + 0.55 * noise((h, 1), (150, 0), 14, True)
    S = lines(h, w, 15, 120, 3.0, True); fine = noise((h, w), (18, 6), 19, True); slow = noise((h, w), (110, 22), 25, True)
    strands = 0.5 + 0.5 * np.sin(turn + 1.5 * round_ + 0.9 * slow); thin = 0.5 + 0.5 * np.sin(3 * (turn + 1.5 * round_) + 1 + 1.3 * slow + 0.5 * S)
    body = smooth(1.0, 0.9, q)
    k = 0.34 + 0.34 * smooth(0.45, 1.05, strands + 0.14 * S) + 0.30 * smooth(0.72, 1.02, thin + 0.08 * S) + 0.11 * S + 0.16 * (1 - q) + 0.22 * smooth(0.86, 0.97, q) * (fine > -0.3)
    f = smooth(1.2, 1.7, lines(h, w, 21, 40, 2.6, True)) * smooth(1.95, 1.0, q) * (q > 0.95) # needles that leave it
    a = np.clip(np.maximum(body * (0.80 + 0.20 * smooth(0.5, 0.8, k)), 0.85 * f), 0, 1) * smooth(1, 0.94, np.abs(X))
    save('sea_whip.png', ramp(np.clip(np.where(body > 0.5, k, 0.92), 0, 1)), a)


def lance():
    """What comes out of the other side of them: from a needle (top) it bursts into a cone of threads (foot)."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); Y = y / (h - 1); X = (x / (w - 1) - 0.5) * 2; r = np.random.default_rng(3)
    al = np.zeros((h, w)); k = np.full((h, w), 0.8); open_ = 0.035 + 0.80 * smooth(0.10, 1.0, Y) ** 1.35
    for i in range(46):
        c = np.clip(r.normal(0, 0.42), -0.97, 0.97); b = r.uniform(0.5, 1.0) * (1 - 0.30 * abs(c)); wide = r.uniform(0.010, 0.030) * (0.7 + 0.9 * Y) * np.clip((b - Y) / 0.12, 0, 1) ** 0.6 + 1e-4
        t = smooth(1.0, 0.55, np.abs(X - c * open_ - 0.02 * np.sin(Y * 9 + i)) / wide) * (Y < b); al = np.maximum(al, t); k = np.where(t > 0.3, 0.62 + 0.38 * r.uniform(), k)
        for j in range(5):
            yy = b + r.uniform(-0.02, 0.10); xx = c * np.interp(yy, Y[:, 0], open_[:, 0]) + r.normal(0, 0.03); s_ = r.uniform(0.008, 0.022)
            if yy < 0.97: al = np.maximum(al, smooth(1.0, 0.6, np.hypot((X - xx) / s_, (Y - yy) / (s_ * 0.5))))
    core = np.exp(-(X / (0.05 + 0.10 * Y)) ** 2) * smooth(0.62, 0.30, Y); al = np.maximum(al, core); k = np.maximum(k, 0.75 + 0.3 * core)
    veil = 0.30 * smooth(1.0, 0.2, np.abs(X) / (open_ * 1.02)) * smooth(1.0, 0.55, Y); al = np.maximum(al, veil)
    save('sea_lance.png', ramp(np.clip(k + 0.06 * lines(h, w, 27, 90, 3), 0, 1)), np.clip(al, 0, 1) * smooth(1, 0.95, np.abs(X)) * smooth(1, 0.98, Y))


def jet():
    """A rope of thrown water along its flight, from its ragged end (top) to its head (foot): it pulls apart into strands, the strands into drops."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); Y = y / h; r = np.random.default_rng(41)
    X = (x / w - 0.5) * 2 + 0.10 * np.sin(Y * 7 + 1) * smooth(0, 0.3, Y) + 0.05 * noise((h, 1), (30, 0), 42)
    d = np.full((h, w), -9.0)
    for k in range(9):
        c = r.uniform(-0.5, 0.5); out = c * (0.55 + 0.75 * smooth(0.2, 1.0, Y)) + 0.05 * np.sin(Y * r.uniform(5, 11) + r.uniform(0, 6))
        a, b = r.uniform(0.0, 0.16), r.uniform(0.72, 0.985); u = (Y - a) / (b - a)
        body = r.uniform(0.15, 0.24) * np.clip(u, 0, 1) ** 0.5 * np.clip(1 - u, 0, 1) ** 0.62 * (1.5 - 0.6 * Y)
        d = np.maximum(d, (body - np.abs(X - out)) / 0.05)
        for m in range(4): # what has left it already
            yy, xx, s_ = b + r.uniform(-0.03, 0.10), c * 1.3 + r.normal(0, 0.10), r.uniform(0.012, 0.035)
            if yy < 0.98: d = np.maximum(d, (1 - np.hypot((X - xx) / s_, (Y - yy) / (s_ * 0.55))) * 0.8)
    d = d + 0.35 * lines(h, w, 44, 60, 5)
    d = nd.gaussian_filter(np.clip(d, -3, 3), 1.3)
    L = lines(h, w, 45, 110, 9); S = lines(h, w, 46, 80, 3.6)
    k = 0.44 + 0.12 * L + 0.09 * S - 0.12 * smooth(0.5, 2.5, d) + 0.40 * smooth(0.55, 1.0, Y + 0.10 * S) + 0.45 * smooth(1.0, 1.7, S + 0.4 * L)
    al = smooth(-0.1, 0.35, d) * smooth(0, 0.02, Y) * smooth(1, 0.985, Y) * smooth(0, 0.04, x / w) * smooth(1, 0.96, x / w)
    save('sea_jet.png', ramp(np.clip(k, 0, 1)), al * 0.97)


def disc(n, seed):
    y, x = np.mgrid[0:n, 0:n].astype(float); dx, dy = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    r = np.hypot(dx, dy); a = np.arctan2(dy, dx); g = np.random.default_rng(seed); e = np.zeros_like(a)
    for k in (2, 3, 5, 8, 13, 21, 34): e += np.sin(a * k + g.uniform(0, 6.28)) * g.uniform(0.5, 1) / k ** 0.62
    return r, a, 0.86 + 0.05 * e, dx, dy


def around(m, r, a, turns=0.0):
    h, w = m.shape
    return nd.map_coordinates(m, [np.clip(r * (h - 1), 0, h - 1), ((a + turns * r) / (2 * np.pi) + 0.5) * w], order=1, mode='grid-wrap')


def pool():
    """Water on the ground, seen from above: long lines, patches of foam drift in them."""
    n = 1024; r, a, e, dx, dy = disc(n, 5); q = r / e
    wy, wx = noise((n, n), 90, 87) * 16, noise((n, n), 120, 88) * 30; yy, xx = np.mgrid[0:n, 0:n].astype(float)
    def run(along, across, seed): return nd.map_coordinates(noise((n, n), (across, along), seed), [np.clip(yy + wy, 0, n - 1), np.clip(xx + wx, 0, n - 1)], order=1)
    L, S, P = run(110, 11, 81), run(62, 4.5, 82), run(66, 15, 83)
    k = 0.38 + 0.13 * L + 0.09 * S + 0.14 * smooth(0.55, 1, q)
    rgb = ramp(np.clip(k, 0, 1)); f = smooth(1.2, 1.5, P + 0.35 * S) * smooth(1.0, 0.9, q)
    rgb, _ = over(rgb, None, FOAM, 0.92 * f)
    save('sea_pool.png', rgb, np.maximum(0.86, f) * smooth(1.0, 0.965, q))


def front():
    """The foam edge of water that runs out: thick and torn in front, streaks behind it."""
    n = 1024; r, a, e, dx, dy = disc(n, 5); q = r / e
    s = around(noise((512, 1600), (22, 7), 84, True), r, a, 0.5); fine = around(noise((512, 1600), (6, 4), 85, True), r, a, 0.5); gap = around(noise((512, 1600), (60, 95), 86, True), r, a)
    f = 1.35 * np.exp(-(np.minimum(q - 0.985, 0) / (0.045 + 0.02 * gap)) ** 2) + 0.42 * s + 0.22 * fine - 0.55 - 1.1 * smooth(0.98, 0.62, q) + 0.62 * gap
    al = smooth(0.18, 0.38, f) * smooth(1.004, 0.985, q)
    save('sea_front.png', ramp(np.clip(0.80 + 0.3 * smooth(0.25, 0.6, f), 0, 1)), al)


def band():
    """What a blade drags through the air: a white lip on its path, long lines, a torn edge that hangs behind. Tiles."""
    h, w = 1024, 256
    x = np.mgrid[0:h, 0:w][1] / w; q = 1 - x # 0 at the blade's path
    hang = 0.58 + 0.13 * noise((h, 1), (34, 0), 91, True) + 0.06 * noise((h, 1), (9, 0), 92, True)
    L = lines(h, w, 93, 75, 7, True); S = lines(h, w, 95, 42, 3, True); t = noise((h, w), (16, 8), 97, True)
    p = q / hang + 0.05 * t
    a = smooth(1.0, 0.94, p) * smooth(0.0, 0.02, q)
    lip = np.exp(-(q / 0.07) ** 2); k = 0.62 - 0.34 * p + 0.12 * L + 0.09 * S + 0.6 * lip + 0.34 * smooth(0.86, 1.0, p)
    k = np.maximum(k, smooth(1.4, 1.9, S))
    drops = smooth(1.75, 1.95, noise((h, w), (7, 4), 98, True)) * (p > 1) * smooth(1.5, 1.1, p); k = np.where(p > 1, 0.95, k)
    save('sea_band.png', ramp(np.clip(k, 0, 1)), np.maximum(a * 0.93, drops))


if __name__ == '__main__':
    for w in sys.argv[1:] or ['whip', 'lance', 'jet', 'pool', 'front', 'band']:
        globals()[w]()
