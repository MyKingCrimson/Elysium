"""Pictures of the combo strikes (StrikeData.Assets, the entries from FireStrikeLickA on).
Usage: python3 roblox/models/strikefx/combo_textures.py      -> out/combo/*.png
fire_strike_lick_a/b, fire_strike_ground = 8x8 flipbooks of the gas simulation (tools/strikepreview/scene3d/flamesim.py) with their
colours baked in, because a particle has one tint and a flame has four tones. The others are white, tinted by Theme.Strike.
Beam pictures: the picture's height runs along the beam (see school_textures.py)."""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, grey_closing, map_coordinates
from school_textures import fbm, grid, sm

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'out', 'combo'); os.makedirs(OUT, exist_ok=True)
SHEETS = os.path.join(HERE, '..', '..', 'tools', 'strikepreview', 'scene3d', 'flipbooks')

def save(name, a, rgb=None):
    a = np.clip(a, 0, 1)
    rgb = np.ones(a.shape + (3,)) if rgb is None else np.clip(rgb, 0, 1)
    Image.fromarray((np.dstack([rgb, a]) * 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.png'))

def die(cell, d):
    """A flame that goes out (d 0..1): the same flame, smaller and thinner towards its foot, as hot as it was."""
    small, thin = 1 - .72 * d ** .85, 1 - .80 * d ** .85
    y, x = np.mgrid[0:128, 0:128].astype(float)
    return map_coordinates(cell, [(y - 108) / small + 108, (x - 64) / thin + 64], order=1, mode='constant')

def closed(cell):
    """One soft foot: the gap between two strands is filled near the ground, so that a flame never stands on legs."""
    y, x = np.mgrid[0:128, 0:128]
    whole = gaussian_filter(grey_closing(cell, size=(5, 23)), 1.8)
    low = sm(50, 84, y)
    cell = cell * (1 - low) + np.maximum(cell, whole) * low
    row = cell[84:104].sum(0); mid = (row * np.arange(128)).sum() / max(row.sum(), 1e-6)
    wide = 5 + .55 * np.sqrt((row * (np.arange(128) - mid) ** 2).sum() / max(row.sum(), 1e-6))
    foot = np.exp(-((x - mid) / wide) ** 2 - ((y - 97) / 12.) ** 2) * min(1, cell.max() * 1.1)
    # rounded below, like a flame on a wick, not cut off along a line
    bowl = 107 - 9 * np.minimum(1.6, np.abs(x - mid) / (wide * 1.5)) ** 2
    return np.maximum(cell, foot * .55) * sm(0, 9, bowl - y + 2)

def flame(source, name, dies=True):
    heat = np.asarray(Image.open(os.path.join(SHEETS, source + '.png')).convert('RGB'))[..., 0] / 255.
    cells = [heat[q // 8 * 128:q // 8 * 128 + 128, q % 8 * 128:q % 8 * 128 + 128] for q in range(64)]
    out = np.zeros((1024, 1024)); smoke = np.zeros((1024, 1024)); gone = np.zeros((1024, 1024))
    for q in range(64):
        # its last third is drawn from pictures that still burn well: never a string of dying gas
        d = sm(36, 63, q) if dies else 0.
        cell = closed(cells[q if q <= 30 or not dies else 30 + int((q - 30) * .3)])
        if d: cell = die(cell, d)
        at = np.s_[q // 8 * 128:q // 8 * 128 + 128, q % 8 * 128:q % 8 * 128 + 128]
        if dies: cell = cell * max(1, .85 / max(cell.max(), .3))   # it keeps its heat while it shrinks
        out[at], smoke[at], gone[at] = cell, sm(.45, .9, d), sm(.6, 1, d)
    heat = out
    up = 1 - (np.arange(1024) % 128 + .5) / 128          # height inside each of the 8x8 pictures
    heat = heat * (.66 + .34 * sm(.15, .34, up))[:, None]
    # orange to pale yellow and, at the very end, grey smoke. No dark red anywhere: that reads as blood (owner's rule).
    tones = [np.array(c) / 255. for c in ((212, 84, 18), (238, 106, 20), (252, 140, 34), (255, 206, 112), (150, 144, 138))]
    c = tones[0] + (tones[1] - tones[0]) * sm(.10, .22, heat)[..., None]
    c = c + (tones[2] - c) * sm(.32, .52, heat)[..., None]
    c = c + (tones[3] - c) * sm(.64, .92, heat)[..., None]
    c = c + (tones[4] - c) * smoke[..., None]
    save(name, sm(.07, .17, heat) * (.62 + .34 * sm(.1, .3, heat)) * (1 - .45 * smoke) * (1 - gone), c)

for s, n in (('game_lick_a', 'fire_strike_lick_a'), ('game_lick_b', 'fire_strike_lick_b'), ('loop1', 'fire_strike_ground')): flame(s, n, n != 'fire_strike_ground')

# One wedge of the Wholeness sign: head at the bottom of the picture, tail at the top, a thin glow round a hard shape.
u, v = grid(128, 512); y = 1 - v; x = np.abs(u * 2 - 1)
# a stylus print: a flat-topped triangle that runs out into a long thin point
half = np.where(y < .27, .92 - .76 * np.clip((y - .03) / .24, 0, 1), .16 - .12 * (y - .27) / .73)
half = np.where((y < .03 + .02 * x ** 2) | (y > .985), 0, half)
d = half - x
save('holy_strike_wedge', np.maximum(sm(-.03, .03, d) * (half > 0), .30 * sm(-.30, 0, d) * (half > 0)))

# The star in its middle: eight points, the four upright ones longer.
u, v = grid(256, 256); X, Y = u * 2 - 1, v * 2 - 1; r = np.hypot(X, Y); a = np.arctan2(X, -Y)
def rays(n, turn, reach, inner):
    t = np.abs((a + turn + np.pi / n) % (2 * np.pi / n) - np.pi / n) / (np.pi / n)
    return reach * inner / (inner + (reach - inner) * np.minimum(1, t * 1.0))
edge = np.maximum(rays(4, 0, .92, .16), rays(4, np.pi / 4, .62, .14))
save('holy_strike_star', np.maximum(sm(-.02, .02, edge - r), .35 * sm(-.25, 0, edge - r)))

# Skin of the sheet of water: long streaks along the flow, foam only on the head (right) and the torn edge (bottom).
# The clear parts let the mesh's own colour through.
u, v = grid(1024, 512)
streak = sm(.56, .80, fbm(u * 3.2, v * 26 + 1.5 * np.sin(u * 5), 5)) * (.25 + .75 * fbm(u * 5, v * 7, 9)) * .55
torn = fbm(u * 14, v * 7, 21)
veins = 1 - np.abs(fbm(u * 18, v * 9, 33) * 2 - 1) * 3.2
# the head: thin ragged foam in fingers that run back along the flow, never a round pale cap
finger = fbm(u * 5, v * 17, 41)
runs = 1 - np.abs(fbm(u * 4, v * 26, 33) * 2 - 1) * 2.4 # gaps in it are long streaks: a round one looks like an eye
lip = sm(.80, .96, u + .55 * (finger - .55)) * sm(.05, .6, runs + .9 * sm(.93, 1, u) + .35)
rim = sm(.80, .98, v + .12 * (torn - .5)) * sm(-.05, .45, veins + (runs - veins) * sm(.74, .86, u) + 1.6 * sm(.92, 1, v))
rim2 = sm(.90, 1, 1 - v + .06 * (torn - .5)) * .6
save('sea_strike_skin', np.maximum.reduce([streak, lip * .8, rim * .9, rim2]))
