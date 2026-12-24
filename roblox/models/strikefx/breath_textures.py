"""Picture of a creature's cold breath: a bank of fog that rolls open and tears, as an 8x8 flipbook (out/combo/breath_frost_cloud.png).
A small 2D smoke simulation, so its curls move like the simulated flames of the strikes. White and pale blue only; the game tints it.
Usage: python3 breath_textures.py"""
import os
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out', 'combo')
N, G, R = 128, 8, 256 # pixels a frame, frames a side, cells of the simulation a side
rng = np.random.default_rng(7)
y, x = np.mgrid[0:R, 0:R].astype(float); X, Y = x / R * 2 - 1, y / R * 2 - 1; far = np.hypot(X, Y)
smooth = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
def noise(cells):
    n = gaussian_filter(rng.standard_normal((R, R)), cells, mode='wrap'); return n / n.std()
def curl(cells, speed): # a flow without sources: eddies of one size
    gy, gx = np.gradient(noise(cells)); s = speed / np.hypot(gx, gy).std(); return gy * s, -gx * s
fx, fy = np.meshgrid(np.fft.fftfreq(R), np.fft.fftfreq(R)); k2 = fx ** 2 + fy ** 2; k2[0, 0] = 1
def contained(u, v): # takes out whatever would squeeze the fog together
    a, b = np.fft.fft2(u), np.fft.fft2(v); d = (fx * a + fy * b) / k2; return np.fft.ifft2(a - fx * d).real, np.fft.ifft2(b - fy * d).real
carry = lambda f, u, v: map_coordinates(f, [y - v, x - u], order=1, mode='nearest')
u, v = (sum(p) for p in zip(curl(10, .10), curl(5, .12)))
# The outline is never left to the simulation: that grew hooked arms (critic, Dec 24). It is a pile of soft round puffs,
# wider than tall, on a flat ellipse; the simulation only curls the shade and the thin places inside it.
puffs = [(np.cos(a) * r * .62, np.sin(a) * r * .36, s) for a, r, s in zip(np.arange(26) * 2.4, np.sqrt(np.linspace(.02, 1, 26)), rng.uniform(.19, .3, 26))]
def pile(t):
    grow = .5 + .5 * (1 - (1 - t) ** 2.2); a = np.zeros((R, R))
    for n, (px, py, s) in enumerate(puffs):
        s = s * grow * (1 + .12 * np.sin(5 * t + n)); a = 1 - (1 - a) * (1 - smooth(1, .25, np.hypot(X - px * grow, Y - py * grow) / s))
    return a
d = 1 + .32 * noise(9) + .2 * noise(4)
sheet = np.zeros((G * N, G * N, 4), np.uint8)
for f in range(G * G):
    t = f / (G * G - 1)
    for _ in range(3):
        u, v = contained(carry(u, u, v), carry(v, u, v)); d = carry(d, u, v)
    body = pile(t); inner = gaussian_filter(d, 1.2)
    # it thins from the middle of the hollows until only soft rags are left
    a = body * smooth(-1.3 + 2.6 * t ** 1.5, .1 + 2.6 * t ** 1.5, inner + .5 * body) * smooth(1, .72, t) * .95
    shade = gaussian_filter(np.roll(body, (16, 9), (0, 1)), 6) # what lies between a spot and the light, up and to the left
    tone = np.clip(1.12 - .62 * shade - .25 * Y + .6 * (inner - 1), 0, 1)
    rgb = np.array([.40, .60, .78]) + (1 - np.array([.40, .60, .78])) * tone[..., None]
    cell = np.dstack([rgb * a[..., None], a]).reshape(N, 2, N, 2, 4).mean((1, 3))
    cell[..., :3] = np.where(cell[..., 3:] > .004, cell[..., :3] / np.maximum(cell[..., 3:], 1e-4), .85)
    r, c = divmod(f, G); sheet[r * N:(r + 1) * N, c * N:(c + 1) * N] = np.round(np.clip(cell, 0, 1) * 255)
Image.fromarray(sheet).save(os.path.join(OUT, 'breath_frost_cloud.png'))
