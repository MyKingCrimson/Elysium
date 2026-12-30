"""Pictures of the heavy sea strike (StrikeSea.lua): one body of water with weight, painted in long lines that run the way it flows.
In their own colours: deep, sea, pale, foam. Foam never has round holes or equal ovals (owner's critic).
out/heavy: sea_whip (water held tight, tiles), sea_deep and sea_skin (the ball of deep water that closes on them, behind and in front of them), sea_band (tiles, the water that goes with the blade).
python3 sea_textures.py [whip deep skin band]"""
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


def disc(n, seed):
    y, x = np.mgrid[0:n, 0:n].astype(float); dx, dy = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    r = np.hypot(dx, dy); a = np.arctan2(dy, dx); g = np.random.default_rng(seed); e = np.zeros_like(a)
    for k in (2, 3, 5, 8, 13, 21, 34): e += np.sin(a * k + g.uniform(0, 6.28)) * g.uniform(0.5, 1) / k ** 0.62
    return r, a, 0.86 + 0.05 * e, dx, dy


def around(m, r, a, turns=0.0):
    h, w = m.shape
    return nd.map_coordinates(m, [np.clip(r * (h - 1), 0, h - 1), ((a + turns * r) / (2 * np.pi) + 0.5) * w], order=1, mode='grid-wrap')


def ball(n, seed):
    """A ball of water seen from the front: lines that run round it, wound inwards. Returns r (1 at its skin), depth of the ball, streaks broad and fine, height."""
    y, x = np.mgrid[0:n, 0:n].astype(float); X, Y = ((x + 0.5) / n * 2 - 1) / 0.94, ((y + 0.5) / n * 2 - 1) / 0.94; g = np.random.default_rng(seed)
    t = np.arctan2(Y, X); e = sum(np.sin(t * k + g.uniform(0, 6.28)) * g.uniform(0.5, 1) / k for k in (3, 5, 8, 13)); r = np.hypot(X, Y) / (1 + 0.012 * e); z = np.sqrt(np.clip(1 - r ** 2, 0, 1))
    tilt = 0.42; c, s_ = np.cos(tilt), np.sin(tilt); u, v = X * c + Y * s_, -X * s_ + Y * c; lat = np.arcsin(np.clip(v, -1, 1)); lon = np.arctan2(u, z + 1e-3) + 0.55 * lat ** 2
    def run(along, across, sd):
        m = noise((900, 1400), (across, along), sd); m = m / m.std(); return nd.map_coordinates(m, [np.clip((lat / np.pi + 0.5) * 899 + 14 * np.sin(lon * 2.3), 0, 899), np.clip((lon / np.pi + 0.5) * 1399, 0, 1399)], order=1)
    return r, z, run(240, 13, seed + 1), run(150, 3.6, seed + 2), Y


def deep():
    """The deep itself, behind whoever it closes on: nearly black below, a little drowned light from above."""
    n = 1024; r, z, L, S, Y = ball(n, 61); lit = smooth(0.5, -1.0, Y)
    k = 0.02 + 0.30 * lit ** 1.4 + 0.10 * L * (0.5 + lit) + 0.045 * S + 0.16 * smooth(0.86, 1.0, r) * (0.4 + lit)
    save('sea_deep.png', ramp(np.clip(k, 0, 1)), 0.96 * smooth(1.0, 0.985, r))


def skin():
    """What presses, in front of them: lines of force round the ball, close together at its edge, a hard rim; its middle is clear."""
    n = 1024; r, z, L, S, Y = ball(n, 71); lit = smooth(0.9, -0.9, Y)
    rim = np.exp(-((1 - r) / 0.018) ** 2) * (0.55 + 0.45 * smooth(-0.6, 0.6, L)); line = smooth(1.45, 2.3, S + 0.3 * L) * smooth(0.45, 0.95, r); swell = smooth(0.1, 1.4, L) * smooth(0.35, 1.0, r)
    k = np.clip(0.08 + 0.26 * lit + 0.11 * L + 0.05 * S + 0.55 * line * (0.45 + 0.55 * lit) + 0.75 * rim * lit, 0, 1)
    a = np.clip(0.22 + 0.66 * smooth(0.35, 0.97, r) + 0.22 * swell + 0.6 * line + rim, 0, 0.98) * smooth(1.0, 0.985, r)
    save('sea_skin.png', ramp(k), a)


def band():
    """Deep water that goes with the blade as one heavy body: a hard white lip in front, dark and close behind it, hardly a drop leaves it. Tiles."""
    h, w = 1024, 256; q = 1 - np.mgrid[0:h, 0:w][1] / w # 0 at the blade's path
    hang = 0.86 + 0.05 * noise((h, 1), (90, 0), 91, True); L = lines(h, w, 93, 190, 9, True); S = lines(h, w, 95, 130, 2.8, True); p = q / hang
    lip = np.exp(-(q / 0.045) ** 2); crest = smooth(0.30, 0.03, q)
    k = 0.10 + 0.40 * crest + 0.09 * L + 0.06 * S + 0.7 * lip + 0.42 * smooth(1.5, 2.0, S + 0.3 * L) * smooth(0.9, 0.2, p)
    a = smooth(1.0, 0.55, p + 0.10 * L * p) ** 0.8 * smooth(0, 0.012, q)
    save('sea_band.png', ramp(np.clip(k, 0, 1)), a * 0.97)


if __name__ == '__main__':
    for w in sys.argv[1:] or ['whip', 'deep', 'skin', 'band']:
        globals()[w]()
