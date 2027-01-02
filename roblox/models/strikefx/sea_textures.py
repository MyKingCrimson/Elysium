"""Pictures of the heavy sea strike (StrikeSea.lua): water under pressure, white where the air is in it, grey-blue in the thick of it. No round holes, no equal ovals (owner's critic).
out/heavy: sea_torn (thrown water that tears, 4 x 4 flipbook, flies upwards), sea_jet (a dead straight jet, tiles), sea_mist (one soft puff), sea_band (the water a blade drags, tiles).
cd roblox/models/strikefx; python3 sea_textures.py [torn jet mist band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise

def lines(h, w, seed, along, across, wrap=False):
    """Streaks along the height: each `along` long and `across` wide, in two sizes."""
    a = noise((h, w), (along, across), seed, wrap); b = noise((h, w), (along * 0.6, across * 0.36), seed + 1, wrap)
    m = 0.62 * a + 0.38 * b
    return m / m.std()


def disc(n, seed):
    y, x = np.mgrid[0:n, 0:n].astype(float); dx, dy = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    r = np.hypot(dx, dy); a = np.arctan2(dy, dx); g = np.random.default_rng(seed); e = np.zeros_like(a)
    for k in (2, 3, 5, 8, 13, 21, 34): e += np.sin(a * k + g.uniform(0, 6.28)) * g.uniform(0.5, 1) / k ** 0.62
    return r, a, 0.86 + 0.05 * e, dx, dy


def around(m, r, a, turns=0.0):
    h, w = m.shape
    return nd.map_coordinates(m, [np.clip(r * (h - 1), 0, h - 1), ((a + turns * r) / (2 * np.pi) + 0.5) * w], order=1, mode='grid-wrap')


def torn():
    """A mass of water that is thrown and tears: 16 pictures (4 x 4), it flies upwards. One close lump with a ragged head, then ropes, then
    drops that lag behind and die. White where the air is in it, grey-blue in the thick of it."""
    f, o = 256, 2; n = f * o; g = np.random.default_rng(23); m = 5200
    # ropes of uneven length side by side, thick in the middle: its head and its foot are ragged from the start
    R = 26; rope = g.integers(0, R, m); rx = np.clip(g.normal(0, 0.17, R), -0.36, 0.36); top = 0.46 * (1 - (rx / 0.42) ** 2) * g.uniform(0.35, 1.1, R); low = -0.44 * (1 - (rx / 0.42) ** 2) * g.uniform(0.3, 1.1, R)
    x0 = rx[rope] + g.normal(0, 0.030, m); y0 = low[rope] + (top - low)[rope] * g.uniform(0, 1, m) ** 0.85
    clump = np.sin(x0 * 19 + 2 * np.sin(y0 * 9)) * np.sin(y0 * 13 + 1.5 * np.sin(x0 * 11) + 1)
    lag = g.uniform(0, 1, m) ** 1.6; out = g.normal(0, 0.20, m); size = 0.008 + 0.022 * g.uniform(0, 1, m) ** 4; long = g.uniform(1.5, 6, m); shade = g.uniform(-0.13, 0.13, m); die = 0.35 + 0.65 * g.uniform(0, 1, m) ** 0.7; near = g.uniform(0, 1, m)
    sheet = np.zeros((f * 4, f * 4, 4))
    for k in range(16):
        u = 0.20 + 0.80 * (k + 0.5) / 16; C = np.zeros((n, n)); A = np.zeros((n, n)); s = u ** 0.7
        x = x0 * (1 + 0.55 * s) + out * s * (0.9 + 0.5 * lag) + 0.05 * clump * s; y = y0 * (1 + 0.45 * s) + 0.30 * s * (0.45 - lag * 1.7) + 0.16 * clump * s
        w = size * (1 - 0.35 * u) * np.clip((die - u) / 0.18 + 0.2, 0, 1) * (1.5 - 0.7 * s); h = w * (1 + long * (1 - 0.55 * u))
        lit = np.clip(0.56 + 0.16 * near + 0.10 * (y0 / 0.42) * (1 - 0.5 * u) + 0.10 * clump + 0.16 * np.sin(rope * 2.4) + shade + 0.14 * u, 0.03, 1)
        for i in np.argsort(near):
            if w[i] < 0.003: continue
            cx, cy, rx, ry = (x[i] + 1) / 2 * n, (1 - (y[i] + 1) / 2) * n, w[i] * n / 2, h[i] * n / 2
            x1, x2, y1, y2 = int(cx - rx - 2), int(cx + rx + 3), int(cy - ry - 2), int(cy + ry + 3)
            if x1 < 0 or y1 < 0 or x2 > n or y2 > n: continue
            Y, X = np.mgrid[y1:y2, x1:x2] + 0.5; e = np.hypot((X - cx) / rx, (Y - cy) / ry); a_ = np.clip((1 - e) * min(rx, 6) + 0.3, 0, 1) * 0.78
            C[y1:y2, x1:x2] = C[y1:y2, x1:x2] * (1 - a_) + lit[i] * a_; A[y1:y2, x1:x2] = A[y1:y2, x1:x2] * (1 - a_) + a_
        # the thick of it holds together at first: a soft body behind the drops
        Y, X = np.mgrid[0:n, 0:n]; X, Y = (X + 0.5) / n * 2 - 1, 1 - (Y + 0.5) / n * 2; t = np.arctan2(Y, X); edge = 0.34 * (1 + 0.16 * np.sin(5 * t + 1) + 0.11 * np.sin(9 * t + k * 0.35))
        body = smooth(1.05, 0.6, np.hypot(X, (Y - 0.10 * s) / 1.2) / edge / (1 + 0.3 * s)) * max(0, 1 - u / 0.5) ** 1.2 * 0.8; c0 = 0.48 + 0.30 * Y / 0.4
        C, A = C + c0 * body * (1 - A), A + body * (1 - A); c = np.where(A > 1e-3, C / np.maximum(A, 1e-3), 0.8)
        rgb = foam(np.clip(c, 0, 1)); q = np.dstack([rgb * A[..., None], A]).reshape(f, o, f, o, 4).mean((1, 3)); j, i = divmod(k, 4)
        q[..., :3] = np.where(q[..., 3:] > 1e-3, q[..., :3] / np.maximum(q[..., 3:], 1e-3), 0.9); q[:2] = q[-2:] = 0; q[:, :2] = q[:, -2:] = 0; sheet[j * f:(j + 1) * f, i * f:(i + 1) * f] = q
    save('sea_torn.png', sheet[..., :3], sheet[..., 3])


def foam(k):
    """Dark to white of water that is full of air: 0 its shade, 1 its light."""
    at = [0, 0.35, 0.65, 1]; col = np.array([[40, 84, 110], [98, 148, 170], [172, 205, 216], [246, 251, 251]]) / 255
    return np.dstack([np.interp(k, at, col[:, i]) for i in range(3)])


def jet():
    """Water let out under all its weight: dead straight, white in its heart, a fine torn edge. Tiles along it."""
    h, w = 1024, 256; x = np.mgrid[0:h, 0:w][1] / w * 2 - 1; d = np.abs(x)
    L = lines(h, w, 201, 260, 7, True); S = lines(h, w, 203, 170, 2.2, True); F = lines(h, w, 205, 90, 1.5, True)
    edge = 0.52 + 0.10 * noise((h, 1), (26, 0), 207, True) + 0.05 * noise((h, 1), (9, 0), 209, True)
    k = 0.80 + 0.12 * L + 0.17 * S - 0.34 * smooth(0.12, 0.5, d)
    a = smooth(1.10, 0.55, d / edge + 0.16 * S + 0.10 * F); fly = smooth(1.1, 1.5, F + 0.4 * S) * smooth(0.98, 0.45, d) * smooth(0.3, 0.5, d)
    save('sea_jet.png', foam(np.clip(np.where(a > 0.5, k, 0.85), 0, 1)), np.clip(a * 0.97 + fly * 0.85, 0, 1) * smooth(1, 0.94, d))


def mist():
    """What the wind tears off it: soft, thin, uneven."""
    n = 512; y, x = np.mgrid[0:n, 0:n] / n * 2 - 1; r = np.hypot(x, y); q = noise((n, n), (46, 46), 301); q = q / q.std(); p = noise((n, n), (15, 15), 303); p = p / p.std()
    a = smooth(1.0, 0.1, r + 0.16 * q) * (0.62 + 0.22 * q + 0.10 * p)
    save('sea_mist.png', foam(np.clip(0.72 + 0.12 * q - 0.18 * y, 0, 1)), np.clip(a, 0, 0.9) * smooth(1, 0.8, r))


def band():
    """The water a blade drags: a hard white lip, streaks behind it, torn to drops at the back. Tiles."""
    h, w = 1024, 256; q = 1 - np.mgrid[0:h, 0:w][1] / w # 0 at the blade's path
    hang = 0.70 + 0.16 * noise((h, 1), (55, 0), 91, True); L = lines(h, w, 93, 190, 8, True); S = lines(h, w, 95, 120, 2.2, True); p = q / hang
    lip = np.exp(-(q / 0.05) ** 2); k = 0.30 + 0.38 * smooth(0.5, 0.02, q) + 0.17 * L + 0.13 * S + 0.6 * lip + 0.2 * smooth(0.6, 1, p)
    a = smooth(1.05, 0.55, p + 0.16 * S + 0.12 * L); fly = smooth(1.5, 1.8, S + 0.25 * L) * smooth(1, 0.6, q) * 0.9
    save('sea_band.png', foam(np.clip(k, 0, 1)), np.clip(a * 0.95 + fly, 0, 1) * smooth(0, 0.012, q) * smooth(1, 0.93, q))


if __name__ == '__main__':
    for w in sys.argv[1:] or ['torn', 'jet', 'mist', 'band']:
        globals()[w]()
