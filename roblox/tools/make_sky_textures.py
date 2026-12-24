"""Paints the skybox faces for Theme.Sky.Skyboxes (Vellum, Slate, Smoke).

Run from the repo root:  python3 roblox/tools/make_sky_textures.py [--preview out.jpg]
Writes roblox/assets/sky/<set>-<face>.png for the faces lf, bk, rt, ft, up, dn
(1024 px, the design system's largest map). Upload them in Studio (Home >
Import) and put the ids in Theme.Sky.Skyboxes.

The sky is ethereal rather than weather: soft banks that melt into the air,
a glow round them and fine veils above. It keeps the design system's colour
rules (2-textures.md): value first, greyed colour, no pure white (nothing
lighter than Vellum `surface`) and no baked light: clouds have no lit side,
because the two suns move; their form is light top planes and grey undersides.
Clouds are painted on the sphere of directions, so the six faces meet without
a seam. Face layout (seen from inside): turning right goes lf, bk, rt, ft; the
top edge of `up` meets the top edge of `lf`.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets" / "sky"
N = 1024
LIGHTEST = np.array((248, 246, 242), float)  # Vellum `surface`

# set name: zenith and horizon of the clear sky, the colour of a cloud bank's
# top planes and of its undersides, the glow in the air round it, how much of
# the sky the banks cover (0..1), and a seed.
SETS = {
    # look A: smoke and vellum (spring, autumn)
    "vellum": dict(zenith=(132, 130, 128), horizon=(216, 210, 199), bank=(238, 234, 226), smoke=(128, 124, 122), glow=(226, 221, 211), cover=0.50, seed=3),
    # look B: the old blue put through world tone A (summer)
    "slate": dict(zenith=(82, 100, 134), horizon=(170, 180, 192), bank=(236, 235, 232), smoke=(116, 126, 146), glow=(196, 206, 220), cover=0.42, seed=7),
    # look C: heavy smoke (winter)
    "smoke": dict(zenith=(90, 87, 84), horizon=(186, 179, 168), bank=(212, 206, 197), smoke=(86, 82, 80), glow=(176, 170, 162), cover=0.60, seed=11),
}

BROAD = 2.6  # size of the banks (cycles across the ceiling)
FLATTEN = 2.0  # how far the cloud ceiling is stretched overall
STREAK = 2.2  # banks are this much longer along the wind than across it
RELIEF = 0.04  # how far up (radians) a cloud is compared with itself to find tops and bases
OCTAVES = 6  # layers of detail in a bank, down to wisps a few pixels wide
WARP = 0.55  # how far the air drags the banks out of shape
HALO, VEIL = 0.45, 0.55  # strength of the glow round a bank and of the high veils

F0, R0, UP = np.array((0.0, 0.0, -1.0)), np.array((1.0, 0.0, 0.0)), np.array((0.0, 1.0, 0.0))
# face: (forward, right, up) of the image, seen from inside the cube
FACES = {
    "lf": (F0, R0, UP),
    "bk": (R0, -F0, UP),
    "rt": (-F0, -R0, UP),
    "ft": (-R0, F0, UP),
    "up": (UP, -R0, F0),  # Roblox shows the top face turned half round (checked in Studio)
    "dn": (-UP, R0, F0),
}


def lattice(seed):
    return np.random.default_rng(seed).random((64, 64, 64))


def noise(p, freq, grid):
    """Smooth value noise, 0..1, at points p (..., 3) scaled by freq."""
    q = p * freq + 100.0
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * grid[(i[..., 0] + dx) % 64, (i[..., 1] + dy) % 64, (i[..., 2] + dz) % 64]
    return out


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def fbm(p, freq, grid, octaves):
    """Layered noise 0..1: each octave twice as fine and half as strong."""
    total, amp, norm = 0, 1.0, 0.0
    for k in range(octaves):
        total = total + noise(p + 17.0 * k, freq * 2 ** k, grid) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def cloud_field(dirs, look, grids):
    """Banks, their glow and the high veils (each 0..1) in directions dirs."""
    g1, g2, g3 = grids
    y = dirs[..., 1]
    # a flat ceiling above the viewer, so banks bunch and thin towards the horizon
    h = np.maximum(y, 0.0) + 0.16
    px, pz = dirs[..., 0] / h, dirs[..., 2] / h
    plane = np.stack(((px * 0.8 + pz * 0.6) / STREAK, np.zeros_like(y), pz * 0.8 - px * 0.6), -1) / FLATTEN
    # the air drags the banks out: bend the ceiling by a slow noise, twice
    bend = np.stack((fbm(plane + 31.0, BROAD * 0.7, g3, 3), np.zeros_like(y), fbm(plane + 47.0, BROAD * 0.7, g3, 3)), -1) - 0.5
    plane = plane + bend * WARP
    field = fbm(plane, BROAD, g1, OCTAVES)
    cover = look["cover"]
    lift = smooth(0.0, 0.12, y)
    mid = 0.5 + (0.5 - cover) * 0.45  # fbm gathers round 0.5
    banks = smooth(mid - 0.02, mid + 0.20, field) * lift
    halo = smooth(mid - 0.16, mid + 0.10, field) * lift
    # high veils: long fine threads far above the banks
    veil_plane = np.stack((plane[..., 0] * 0.3, plane[..., 1], plane[..., 2] * 2.2), -1) + bend * 0.6
    threads = 1 - np.abs(fbm(veil_plane + 57.0, BROAD * 1.6, g2, OCTAVES) * 2 - 1)
    veil = smooth(0.80, 0.99, threads) * smooth(0.04, 0.40, y)
    return banks, halo, veil


def paint(dirs, look):
    """Colour (..., 3) of the sky in unit directions dirs."""
    grids = tuple(lattice(look["seed"] + k) for k in range(3))
    col = {k: np.array(look[k], float) for k in ("zenith", "horizon", "bank", "smoke", "glow")}
    y = dirs[..., 1]
    t = np.clip(np.arcsin(np.clip(y, -1, 1)) / (np.pi / 2), 0, 1) ** 0.6
    img = col["horizon"] * (1 - t[..., None]) + col["zenith"] * t[..., None]
    cloud, halo, veil = cloud_field(dirs, look, grids)
    # the air shines round the banks and along the veils
    img = img + (col["glow"] - img) * (np.maximum(halo * HALO, veil * VEIL) * (1 - cloud))[..., None]
    # form without a sun: compare with the cloud a little higher up. Where it
    # thins upwards this is a top plane (lightest); where it thickens, an
    # underside (darkest). Rule 1 of the texture standard, and no light direction.
    tangent = UP[None, None, :] - y[..., None] * dirs
    higher = dirs + tangent * RELIEF
    higher /= np.linalg.norm(higher, axis=-1, keepdims=True)
    slope = cloud - cloud_field(higher, look, grids)[0]  # > 0 on tops, < 0 on bases
    light = np.clip(0.66 + slope * 1.1 + (cloud - 0.5) * 0.2, 0.2, 1)
    body = col["smoke"][None, None, :] * (1 - light[..., None]) + col["bank"][None, None, :] * light[..., None]
    # thin edges let the sky through, so a bank melts into the air
    img = img + (body - img) * (smooth(0.0, 0.7, cloud) * 0.92)[..., None]
    img = np.where((y < 0)[..., None], col["horizon"], img)
    img += np.random.default_rng(1).uniform(-0.5, 0.5, img.shape)  # dither against banding
    return np.minimum(img, LIGHTEST)


def face_dirs(face, n=N, pad=0):
    """Directions of a cube face's pixels; `pad` = pixels past its edges, all round."""
    f, r, u = FACES[face]
    c = (np.arange(-pad, n + pad) + 0.5) / n * 2 - 1
    x, yy = np.meshgrid(c, -c)
    d = f[None, None, :] + x[..., None] * r[None, None, :] + yy[..., None] * u[None, None, :]
    return d / np.linalg.norm(d, axis=-1, keepdims=True)


def view_dirs(w, h, yaw, pitch, fov=70):
    """Directions of a camera picture, for the preview."""
    t = np.tan(np.radians(fov) / 2)
    x, yy = np.meshgrid(np.linspace(-1, 1, w) * t * w / h, np.linspace(1, -1, h) * t)
    cy, sy, cp, sp = np.cos(np.radians(yaw)), np.sin(np.radians(yaw)), np.cos(np.radians(pitch)), np.sin(np.radians(pitch))
    fwd = np.array((sy * cp, sp, -cy * cp))
    right = np.array((cy, 0.0, sy))
    up = np.cross(right, fwd)
    d = fwd[None, None, :] + x[..., None] * right[None, None, :] + yy[..., None] * up[None, None, :]
    return d / np.linalg.norm(d, axis=-1, keepdims=True)


def to_image(a):
    return Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        w, h = 960, 540
        sheet = Image.new("RGB", (w * 2, h * len(SETS)))
        for row, look in enumerate(SETS.values()):
            for colm, (yaw, pitch) in enumerate(((20, 14), (200, 40))):
                sheet.paste(to_image(paint(view_dirs(w, h, yaw, pitch), look)), (colm * w, row * h))
        sheet.save(out, quality=92)
        print("preview", out)
        return
    for old in OUT.glob("*.png"):
        old.unlink()
    for name, look in SETS.items():
        for face in FACES:
            to_image(paint(face_dirs(face), look)).save(OUT / f"{name}-{face}.png")
        print(name, "written")


if __name__ == "__main__":
    main()
