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
u, v = (sum(p) for p in zip(curl(20, .12), curl(11, .34), curl(6, .26)))
d = smooth(.46, .2, far + noise(9) * .05) * 1.7
sheet = np.zeros((G * N, G * N, 4), np.uint8)
for f in range(G * G):
    t = f / (G * G - 1)
    for _ in range(3):
        u, v = contained(carry(u, u, v), carry(v, u, v)); w = np.gradient(v, axis=1) - np.gradient(u, axis=0)
        gy, gx = np.gradient(gaussian_filter(np.abs(w), 1)); l = np.hypot(gx, gy) + 1e-5; u = u * .99 + .03 * gy / l * w; v = v * .99 - .03 * gx / l * w # keeps the eddies alive
        push = .6 * (1 - t) ** 2 * smooth(0, .3, far) * smooth(1, .6, far) # the bank swells
        d = np.maximum(0, carry(d, u + X / (far + .05) * push, v + Y / (far + .05) * push) * (1 - .001 - .012 * t) - .0045 * t)
    a = np.maximum(1 - np.exp(-2.6 * d), .5 * (1 - np.exp(-1.5 * gaussian_filter(d, 9)))) * smooth(1, .72, far) * smooth(1, .8, t)
    shade = gaussian_filter(np.roll(d, (5, 3), (0, 1)), 3) # what lies between a spot and the light, up and to the left
    tone = np.clip(1.1 - .4 * shade + .5 * (d - gaussian_filter(d, 5)), 0, 1)
    rgb = np.array([.47, .66, .82]) + (1 - np.array([.47, .66, .82])) * tone[..., None]
    cell = np.dstack([rgb * a[..., None], a]).reshape(N, 2, N, 2, 4).mean((1, 3))
    cell[..., :3] = np.where(cell[..., 3:] > .004, cell[..., :3] / np.maximum(cell[..., 3:], 1e-4), .85)
    r, c = divmod(f, G); sheet[r * N:(r + 1) * N, c * N:(c + 1) * N] = np.round(np.clip(cell, 0, 1) * 255)
Image.fromarray(sheet).save(os.path.join(OUT, 'breath_frost_cloud.png'))
