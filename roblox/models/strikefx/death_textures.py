"""Pictures of the heavy death strike (StrikeDeath.lua): a door that takes their shade. Cold slate and iron, light only on the edges.
out/heavy: death_door (upright: the arch and the dark in it), death_leaf (upright: one leaf of the door, hinge on the left), death_mist (tiles, what
drifts in the dark), death_shade (upright: the shade knocked out of a body), death_wisp (upright, tiles: the threads it leaves), death_band (tiles, the cut).
python3 death_textures.py [door leaf mist shade wisp band]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines

C = lambda h: np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255
NIGHT, SLATE, MIST, PALE, LIGHT = C('07090F'), C('1E2839'), C('4C6186'), C('8FA6C9'), C('E6EEFA')


def ramp(k):
    xs = (0, 0.3, 0.55, 0.8, 1); cs = np.array((NIGHT, SLATE, MIST, PALE, LIGHT))
    return np.stack([np.interp(k, xs, cs[:, c]) for c in range(3)], -1)


H, W, S = 1024, 512, 1024 / 8.6 # the door is 8.6 studs high and 4.3 wide


def arch(half, spring, top=0.0):
    """Distance in studs inside an arch of that half width, its round part starting `spring` studs above the ground."""
    y, x = np.mgrid[0:H, 0:W].astype(float); X = (x - W / 2 + 0.5) / S; Y = (H - y) / S
    return np.where(Y < spring, half - np.abs(X), half - np.hypot(X, (Y - spring) * (1 - top))), X, Y


def door():
    d, X, Y = arch(2.02, 6.15, 0.10); hole = 1.36; inner = d - (2.02 - hole)
    ang = np.arctan2(Y - 6.15, X); run = np.where(Y < 6.15, Y / 0.92, 6.15 / 0.92 + np.where(X > 0, ang, np.pi - ang) * 1.7 / 0.80)
    f = run % 1; joint = np.minimum(f, 1 - f) * 0.9; rough = noise((H, W), 26, 5); fine = noise((H, W), 4, 6)
    block = np.sin(np.floor(run) * 12.9 + np.sign(X) * 4) * 0.5
    bevel = np.minimum.reduce([d, -inner, joint]); lit = smooth(0.0, 0.09, bevel)
    stone = 0.27 + 0.045 * rough + 0.03 * fine + 0.05 * block + 0.10 * smooth(0.10, 0.03, bevel) * lit * (X * 0.3 + 0.8) - 0.20 * (1 - lit)
    rim = np.exp(-((inner + 0.03) / 0.035) ** 2); outer = np.exp(-((d - 0.03) / 0.03) ** 2) * 0.5
    k = np.where(inner > 0, 0.02 + 0.10 * smooth(2.5, 0, Y) + 0.03 * rough, stone)
    glow = 0.40 * smooth(0.42, 0.0, np.abs(inner)) # the light that leaks round the opening
    k = np.clip(k + glow * (inner <= 0) * 0.7 + 0.72 * rim + 0.35 * outer, 0, 1)
    step = (Y < 0.34) & (np.abs(X) < 2.12)
    a = np.maximum(smooth(0, 0.02, d), step); k = np.where(step & (inner <= 0), 0.30 + 0.05 * rough, k)
    a[-5:] = 0; a[:3] = 0 # nothing at the ends, or it shows through at the other one
    save('death_door.png', ramp(k), a)


def leaf():
    # the left leaf of the arch, 1.36 studs wide: hinge on the left, x = 0 .. 1.36
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); X = x / w * 1.36; Y = (h - y) / S; hole = 1.36
    d = np.where(Y < 6.15, 9.0, hole - np.hypot(hole - X, (Y - 6.15) * 0.90)); d = np.minimum(d, np.minimum(X + 0.02, 1.36 - X)); d = np.minimum(d, Y - 0.30)
    plank = X / 0.34; f = plank % 1; seam = np.minimum(f, 1 - f) * 0.34
    grain = lines(h, w, 31, 90, 3); g2 = noise((h, w), (40, 5), 33)
    k = 0.20 + 0.025 * grain + 0.02 * g2 + 0.03 * np.sin(np.floor(plank) * 5.1) - 0.13 * smooth(0.025, 0.0, seam)
    for y0 in (1.15, 3.5, 5.75): # iron bands with nails
        b = 0.15 - np.abs(Y - y0); k = np.where(b > 0, 0.33 + 0.10 * smooth(0.05, 0.0, b) * (Y > y0) - 0.10 * smooth(0.03, 0, b) * (Y < y0) + 0.02 * g2, k)
        for x0 in (0.17, 0.51, 0.85, 1.19): r = np.hypot(X - x0, Y - y0); k = np.where(r < 0.055, 0.55 + 0.25 * ((Y - y0) - (X - x0)) / 0.055, k)
    ring = np.abs(np.hypot(X - 1.02, Y - 2.9) - 0.17); k = np.where(ring < 0.035, 0.62, k)
    edge = np.exp(-((1.36 - X - 0.02) / 0.03) ** 2) # light falls on the edge that opens
    k = np.clip(k + 0.6 * edge - 0.12 * smooth(0.04, 0, d), 0, 1)
    a = smooth(0, 0.02, d); a[-5:] = 0; a[:3] = 0
    save('death_leaf.png', ramp(k), a)


def mist():
    h, w = 512, 256; x = np.mgrid[0:h, 0:w][1] / (w - 1) * 2 - 1
    m = noise((h, w), (60, 34), 41, True) + 0.5 * noise((h, w), (24, 14), 43, True); m = m / m.std(); a = smooth(-0.6, 1.6, m) * smooth(1, 0.55, np.abs(x)) * 0.85
    save('death_mist.png', ramp(np.clip(0.40 + 0.13 * m, 0.2, 0.85)), a)


def shade():
    h, w = 1024, 512; y, x = np.mgrid[0:h, 0:w].astype(float); r = np.random.default_rng(3)
    wx = 10 * noise((h, w), (70, 60), 51) * smooth(250, 900, y); X = x - w / 2 + wx
    def cap(p, q, a, b):
        p, q = np.array(p, float), np.array(q, float); v = q - p; t = np.clip(((X - p[0]) * v[0] + (y - p[1]) * v[1]) / (v @ v), 0, 1)
        return a + (b - a) * t - np.hypot(X - p[0] - v[0] * t, y - p[1] - v[1] * t)
    # a body thrown back: head sunk, arms trailing upward in front of it towards where it came from (left)
    parts = [cap((18, 150), (24, 190), 52, 46), cap((30, 250), (34, 300), 78, 84), cap((34, 300), (30, 540), 84, 58),
             cap((-20, 265), (-120, 330), 34, 27), cap((-120, 330), (-215, 285), 27, 13), cap((80, 275), (30, 400), 34, 28), cap((30, 400), (-110, 430), 26, 12),
             cap((8, 540), (-30, 760), 44, 30), cap((52, 540), (60, 780), 44, 28), cap((-30, 760), (-80, 960), 28, 4), cap((60, 780), (36, 990), 26, 4)]
    d = np.full((h, w), -99.0)
    for p in parts: d = np.log(np.exp(np.clip(d / 9, -60, 60)) + np.exp(np.clip(p / 9, -60, 60))) * 9 # flows together
    tear = lines(h, w, 53, 90, 7); d2 = d - 26 * smooth(480, 980, y) * np.maximum(0, tear + 0.2)
    body = smooth(-3, 9, d2); rim = np.exp(-((d2 - 7) / 8) ** 2)
    gx = np.gradient(nd.gaussian_filter(d2, 4), axis=1); lead = smooth(0.35, -0.75, gx) # lit on the side it is dragged to
    row = noise((h, w), (5, 90), 55); smear = np.zeros((h, w)); src = body * smooth(0.0, 0.9, row + 0.5)
    for t in range(1, 30): # it is torn out of them: its near side is drawn out into threads
        smear = np.maximum(smear, np.roll(src, -t * 7, axis=1) * (1 - t / 30) ** 1.5 * (np.arange(w) < w - t * 7))
    smear = nd.gaussian_filter(smear, (14, 2)) # soft, not lines like a screen's
    a = np.clip(body * (0.36 + 0.15 * tear + 0.75 * rim * (0.25 + 0.75 * lead)) + 0.20 * smear * (1 - body), 0, 1)
    al = np.clip(a + 0.16 * nd.gaussian_filter(body, 16) * (1 - body), 0, 1) * smooth(1, 0.9, np.abs(x / w * 2 - 1)) * smooth(1000, 860, y)
    hollow = np.exp(-(((X - 22) / 26) ** 2 + ((y - 165) / 20) ** 2)); al = al * (1 - 0.35 * hollow)
    save('death_shade.png', ramp(np.clip(0.62 + 0.36 * rim * lead + 0.06 * tear + 0.05 * (1 - body), 0, 1)), al)


def wisp():
    h, w = 1024, 256; x = np.mgrid[0:h, 0:w][1] / (w - 1) * 2 - 1
    L = lines(h, w, 61, 130, 6, True); a = smooth(0.4, 1.9, L) * smooth(1, 0.3, np.abs(x)) ** 1.3
    save('death_wisp.png', ramp(np.clip(0.72 + 0.12 * L, 0, 1)), 0.9 * a)


def band():
    h, w = 1024, 256; q = 1 - np.mgrid[0:h, 0:w][1] / w; L = lines(h, w, 71, 80, 8, True); T = lines(h, w, 73, 60, 3.4, True)
    lip = np.exp(-((q - 0.05) / 0.026) ** 2); smoke = smooth(0.95, 0.0, q + 0.10 * L) * (0.62 + 0.2 * L)
    k = 0.16 + 0.10 * L + 0.55 * smooth(1.2, 2.1, T) * (1 - q) + 0.8 * lip
    save('death_band.png', ramp(np.clip(k, 0, 1)), np.clip(np.maximum(smoke, lip), 0, 1) * smooth(0, 0.015, q) * smooth(1, 0.93, q))


if __name__ == '__main__':
    for w in sys.argv[1:] or ['door', 'leaf', 'mist', 'shade', 'wisp', 'band']:
        globals()[w]()
