"""Pictures of the heavy blood strike (StrikeBlood.lua): a wet, near-black liquid with a violet edge (owner's pick, Dec 22). Never red.
out/heavy: blood_band (tiles, the sheet the blade drags, its path on the right), blood_thread (upright, tiles, one thread of the leash),
blood_coat (upright, hilt at the top: what lies over the blade that has drunk).
python3 blood_textures.py [band thread coat]"""
import sys
import numpy as np
from scipy import ndimage as nd
from fire_textures import save, smooth, noise
from sea_textures import lines

BODY, WINE, EDGE, WET = (np.array(c, float) / 255 for c in ((44, 15, 44), (84, 28, 84), (136, 56, 146), (206, 176, 222)))


def liquid(d, shine):
    """d = how deep inside the liquid (0 at its edge, 1 and more within)."""
    xs = (0, 0.35, 1.2); cs = np.array((EDGE, WINE, BODY))
    rgb = np.stack([np.interp(d, xs, cs[:, c]) for c in range(3)], -1); k = np.clip(shine, 0, 1)[..., None]
    return rgb * (1 - k) + WET * k


def band():
    h, w = 1024, 256; x = np.mgrid[0:h, 0:w][1] / w; q = 1 - x
    hang = 0.46 + 0.17 * noise((h, 1), (62, 0), 51, True) + 0.07 * noise((h, 1), (24, 0), 52, True)
    L = lines(h, w, 53, 80, 9, True); S = lines(h, w, 55, 60, 3, True); hole = noise((h, w), (90, 12), 57, True)
    d = (np.clip(hang, 0.12, 0.92) - q) / 0.10; d = np.minimum(d, 4.4 - 2.0 * hole - 2.4 * q)
    d = np.minimum(d, (q - 0.015) / 0.02); a = smooth(0, 0.35, d)
    save('blood_band.png', liquid(np.clip(d, 0, 3) * 0.8 + 0.12 * L, 0.8 * smooth(1.1, 2.0, S + 0.3 * L) * smooth(0.5, 1.2, d)), a * 0.97)


def thread():
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); X = (x / (w - 1) - 0.5) * 2; t = y / h * 2 * np.pi
    d = np.full((h, w), -9.0)
    for k, (amp, thick, turns, ph) in enumerate(((0.10, 0.20, 1, 0), (0.30, 0.09, 2, 2.1), (0.34, 0.06, 3, 4.4))): # one strong thread, two thin ones wound round it
        c = amp * np.sin(turns * t + ph); bead = thick * (1 + 0.55 * np.maximum(0, np.sin(4 * t + 2 * k + np.sin(3 * t))) ** 3)
        d = np.maximum(d, (bead - np.abs(X - c)) / 0.09)
    main = 0.10 * np.sin(t); shine = np.exp(-((X - main + 0.07) / 0.022) ** 2) * smooth(-0.1, 0.8, noise((h, 1), (40, 0), 61, True))
    save('blood_thread.png', liquid(np.clip(d, 0, 3), 0.85 * shine * (d > 0.5)), smooth(0, 0.3, d))


def coat():
    h, w = 1024, 256; y, x = np.mgrid[0:h, 0:w].astype(float); v = y / h; X = np.abs(x - w / 2)
    half = 52 * np.minimum(1, ((1 - v) / 0.08 + 0.08) ** 0.7) + 4 * noise((h, 1), (60, 0), 71) + 1.5 * noise((h, 1), (18, 0), 72)
    end = 0.10 + 0.07 * noise((1, w), (0, 13), 73) + 0.03 * noise((1, w), (0, 5), 74) # it stops in runs before the hilt
    d = np.minimum((half - X) / 14, (v - end) / 0.03); S = lines(h, w, 75, 120, 4)
    save('blood_coat.png', liquid(np.clip(d, 0, 3) * 0.8, 0.75 * smooth(0.9, 1.8, S) * smooth(0.8, 1.6, d)), smooth(0, 0.35, d) * 0.96)


if __name__ == '__main__':
    for w in sys.argv[1:] or ['band', 'thread', 'coat']:
        globals()[w]()
