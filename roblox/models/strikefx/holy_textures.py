"""Pictures of the heavy holy strike (StrikeHoly.lua): light as a thing with an edge. Gold where it is thin, warm white only in the hottest core.
out/heavy: holy_chain (a twisted cord with bands, tiles), holy_cuff (the bands round a limb), holy_shaft (the column, sky at the top, its foot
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


CORD = np.array(((74, 40, 8), (196, 124, 30), (252, 204, 104), (255, 246, 214)), float) / 255 # the Mend's twisted cords: gold on dark gold


def spun(k):
    return np.stack([np.interp(k, (0, 0.38, 0.72, 1), CORD[:, c]) for c in range(3)], -1)


def chain():
    """A cord of light: two strands twisted round each other, every so often a few tight bands, as the Mend binds a limb. Tiles."""
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); X = x - w / 2 + 0.5
    turn = 2 * np.pi * y / (h / 5); R, r = 21.0, 21.0; k = np.zeros((h, w)); a = np.zeros((h, w)); z0 = np.full((h, w), -1e3)
    for ph in (0, np.pi):
        c = R * np.sin(turn + ph); z = R * np.cos(turn + ph); slope = 1 + (R * 2 * np.pi * 5 / h * np.cos(turn + ph)) ** 2
        u = (X - c) / (r * np.sqrt(slope)); nz = np.sqrt(np.clip(1 - u ** 2, 0, 1)); al = smooth(1.0, 0.9, np.abs(u)); top = z + r * nz
        l = np.clip(-0.5 * u + 0.8 * nz, 0, 1); kk = 0.05 + 0.60 * l ** 2 + 0.38 * smooth(0.88, 0.97, l) + 0.05 * np.sin(u * 22) * nz # fine threads in it
        kk *= 0.45 + 0.55 * smooth(-R, R * 0.5, z); on = (al > 0) & (top > z0)
        k = np.where(on, k * (1 - al) + kk * al, k); z0 = np.where(on, top, z0); a = np.maximum(a, al)
    hot = np.zeros((h, w))
    for c in (256, 768): # the bands, drawn tight: the cord is pinched under them
        for o, lean in ((-20, 0.10), (0, -0.05), (20, 0.06)):
            Y = (y - c - o - lean * X + 0.0035 * X ** 2 + h / 2) % h - h / 2; line = np.exp(-(Y / 5.0) ** 4) * smooth(50, 45, np.abs(X)); hot = np.maximum(hot, line)
            k *= 1 - 0.55 * np.exp(-((Y - 8) / 5) ** 2) * (np.abs(X) < 46)
    k = k * (1 - hot) + hot; a = np.maximum(a, hot)
    glow = nd.gaussian_filter(a, 13, mode=('wrap', 'constant')) * 0.42 + nd.gaussian_filter(hot, 17, mode=('wrap', 'constant')) * 1.1
    glow *= smooth(0, 0.12, x / w) * smooth(1, 0.88, x / w); glow = np.clip(glow, 0, 0.8)
    save('holy_chain.png', spun(np.clip(k, 0, 1)) * a[..., None] + ramp(np.full_like(k, 0.62)) * (1 - a[..., None]), np.maximum(a, glow))


def cuff():
    """What holds a limb: three bands of light wound round it, the limb runs down the picture."""
    n = 512; y, x = np.mgrid[0:n, 0:n].astype(float); X = (x + 0.5) / n * 2 - 1; Y = (y + 0.5) / n * 2 - 1; hot = np.zeros((n, n)); a = np.zeros((n, n))
    for o, lean, wide in ((-0.44, 0.10, 0.055), (0.0, -0.13, 0.065), (0.42, 0.07, 0.055)):
        nx = X / 0.86; bend = 0.10 * np.sqrt(np.clip(1 - nx ** 2, 0, 1)); q = (Y - o - lean * X - bend) / wide
        al = smooth(1, 0.8, np.abs(q)) * smooth(1, 0.97, np.abs(nx)); a = np.maximum(a, al)
        hot = np.maximum(hot, al * (0.52 + 0.48 * np.exp(-(q / 0.55) ** 2)) * (0.72 + 0.28 * np.sqrt(np.clip(1 - nx ** 2, 0, 1))))
    glow = (nd.gaussian_filter(a, 9) * 0.55 + nd.gaussian_filter(a, 26) * 0.7) * smooth(1, 0.8, np.abs(X)) * smooth(1, 0.8, np.abs(Y))
    save('holy_cuff.png', spun(np.clip(hot, 0, 1)) * a[..., None] + ramp(np.full((n, n), 0.62)) * (1 - a[..., None]), np.maximum(a, np.clip(glow, 0, 0.75)))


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
