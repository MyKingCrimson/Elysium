"""Pictures of the combo strikes (StrikeData.Assets, the entries from FireStrikeLickA on).
Usage: python3 roblox/models/strikefx/combo_textures.py      -> out/combo/*.png
fire_strike_lick_a/b, fire_strike_ground = 8x8 flipbooks of the gas simulation (tools/strikepreview/scene3d/flamesim.py) with their
colours baked in, because a particle has one tint and a flame has four tones. The others are white, tinted by Theme.Strike.
Beam pictures: the picture's height runs along the beam (see school_textures.py)."""
import os
import numpy as np
from PIL import Image
from school_textures import fbm, grid, sm

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'out', 'combo'); os.makedirs(OUT, exist_ok=True)
SHEETS = os.path.join(HERE, '..', '..', 'tools', 'strikepreview', 'scene3d', 'flipbooks')

def save(name, a, rgb=None):
    a = np.clip(a, 0, 1)
    rgb = np.ones(a.shape + (3,)) if rgb is None else np.clip(rgb, 0, 1)
    Image.fromarray((np.dstack([rgb, a]) * 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.png'))

def flame(source, name):
    heat = np.asarray(Image.open(os.path.join(SHEETS, source + '.png')).convert('RGB'))[..., 0] / 255.
    up = 1 - (np.arange(1024) % 128 + .5) / 128          # height inside each of the 8x8 pictures
    heat = heat * (.25 + .75 * sm(.13, .42, up))[:, None] * sm(.09, .2, up)[:, None]
    tones = [np.array(c) / 255. for c in ((96, 18, 6), (206, 50, 10), (250, 122, 26), (255, 210, 120))]
    c = tones[0] + (tones[1] - tones[0]) * sm(.12, .24, heat)[..., None]
    c = c + (tones[2] - c) * sm(.30, .46, heat)[..., None]
    c = c + (tones[3] - c) * sm(.62, .86, heat)[..., None]
    save(name, sm(.07, .15, heat) * (.75 + .21 * sm(.1, .3, heat)), c)

for s, n in (('game_lick_a', 'fire_strike_lick_a'), ('game_lick_b', 'fire_strike_lick_b'), ('loop1', 'fire_strike_ground')): flame(s, n)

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
lip = sm(.80, .97, u + .10 * (torn - .5)) * sm(-.1, .5, veins + 2.2 * sm(.88, 1, u))
rim = sm(.80, .98, v + .12 * (torn - .5)) * sm(-.05, .45, veins + 1.6 * sm(.92, 1, v))
rim2 = sm(.90, 1, 1 - v + .06 * (torn - .5)) * .6
save('sea_strike_skin', np.maximum.reduce([streak, lip * .95, rim * .9, rim2]))
