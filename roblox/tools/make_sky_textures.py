"""Paints the skybox faces for Theme.Sky.Skyboxes (Vellum, Slate, Smoke).

Run from the repo root:  python3 roblox/tools/make_sky_textures.py [--preview out.jpg]
Writes roblox/assets/sky/<set>-<face>.png for the faces lf, bk, rt, ft, up, dn
(1024 px, the design system's largest map). Upload them in Studio (Home >
Import) and put the ids in Theme.Sky.Skyboxes.

The sky follows the design system's texture rules (2-textures.md):
  * value first: the picture reads in greyscale, most of it in a narrow band;
  * greyed colour: neutral ramp tinted a little, nothing saturated;
  * three scales of detail and no more: cloud banks, brush dabs, bristle grain;
  * no baked light: clouds have no lit side, because the two suns move; their
    form is value only, light top planes and grey undersides;
  * laid in oil: crossing layers of dabs, each one flat mix, over a soft
    under-painting; banks glow into the air and thin veils run above them;
  * no pure white: nothing is lighter than Vellum `surface`.
Clouds are painted on the sphere of directions, so the six faces meet without
a seam. Face layout (seen from inside): turning right goes lf, bk, rt, ft; the
bottom edge of `up` and the top edge of `dn` meet `lf`.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets" / "sky"
N = 1024
LIGHTEST = np.array((248, 246, 242), float)  # Vellum `surface`

# set name: zenith and horizon of the clear sky, the colour of a cloud bank,
# the colour of the thin smoke under and between the banks, how much of the
# sky the banks cover (0..1), and a seed.
SETS = {
    # look A: smoke and vellum (spring, autumn)
    "vellum": dict(zenith=(138, 134, 128), horizon=(214, 208, 197), bank=(232, 227, 217), smoke=(118, 113, 108), cover=0.50, seed=3),
    # look B: the old blue put through world tone A (summer)
    "slate": dict(zenith=(86, 104, 136), horizon=(168, 178, 190), bank=(226, 224, 218), smoke=(104, 112, 126), cover=0.38, seed=7),
    # look C: heavy smoke (winter)
    "smoke": dict(zenith=(92, 88, 83), horizon=(184, 176, 164), bank=(204, 197, 186), smoke=(74, 70, 67), cover=0.64, seed=11),
}

# The three scales of detail (cycles around the sphere) and what each adds.
BROAD, MEDIUM, GRAIN = 3.4, 11.0, 30.0
FLATTEN = 2.0  # how far the cloud ceiling is stretched overall
STREAK = 2.2  # banks are this much longer along the wind than across it
RELIEF = 0.05  # how far up (radians) a cloud is compared with itself to find tops and bases
DAB_SCALE = np.array((14.0, 44.0, 14.0))  # brush dabs per radian: wide and low
DAB_SWAY = 0.05  # how much the dabs bend
DAB_TONE = 0.06  # how much one dab's mix differs from the next
DAB_LAYERS = (1.0, 1.7, 2.6)  # dab layers laid over each other, by fineness
UNDER = 0.25  # share of the smooth under-painting left showing
HALO, VEIL = 0.30, 0.42  # strength of the glow round a bank and of the high veils

F0, R0, UP = np.array((0.0, 0.0, -1.0)), np.array((1.0, 0.0, 0.0)), np.array((0.0, 1.0, 0.0))
# face: (forward, right, up) of the image, seen from inside the cube
FACES = {
    "lf": (F0, R0, UP),
    "bk": (R0, -F0, UP),
    "rt": (-F0, -R0, UP),
    "ft": (-R0, F0, UP),
    "up": (UP, R0, -F0),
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


def cloud_field(dirs, look, grids):
    """Cloud thickness 0..1 in directions dirs: heaped banks on a flat ceiling."""
    g1, g2, g3 = grids
    y = dirs[..., 1]
    # a flat ceiling above the viewer, so banks bunch and thin towards the horizon
    h = np.maximum(y, 0.0) + 0.16
    px, pz = dirs[..., 0] / h, dirs[..., 2] / h
    plane = np.stack(((px * 0.8 + pz * 0.6) / STREAK, np.zeros_like(y), pz * 0.8 - px * 0.6), -1) / FLATTEN
    bend = noise(plane + 31.0, MEDIUM * 0.5, g3) - 0.5
    plane = plane + np.stack((bend, np.zeros_like(y), -bend), -1) * 0.10
    broad = noise(plane, BROAD, g1)
    # billows: the medium scale folded, so the banks' edges heap up in lobes
    billow = 1 - np.abs(noise(plane, MEDIUM, g2) * 2 - 1)
    field = broad * 0.70 + billow * 0.30
    cover = look["cover"]
    lift = smooth(0.0, 0.10, y)
    banks = smooth(1 - cover - 0.04, 1 - cover + 0.20, field) * lift
    # the glow a bank throws into the air around it
    halo = smooth(1 - cover - 0.30, 1 - cover + 0.10, field) * lift
    # high veils: long thin strokes far above the banks
    veil_plane = np.stack((plane[..., 0] * 0.35, plane[..., 1], plane[..., 2] * 2.4), -1) + bend[..., None] * 0.5
    veil = smooth(0.62, 0.95, 1 - np.abs(noise(veil_plane + 57.0, MEDIUM * 0.7, g1) * 2 - 1)) * smooth(0.05, 0.35, y)
    return banks, halo, veil


def under_paint(dirs, look, grids):
    """The picture before the brush: sky, and clouds with light tops and grey bases."""
    col = {k: np.array(look[k], float) for k in ("zenith", "horizon", "bank", "smoke")}
    y = dirs[..., 1]
    t = np.clip(np.arcsin(np.clip(y, -1, 1)) / (np.pi / 2), 0, 1) ** 0.6
    img = col["horizon"] * (1 - t[..., None]) + col["zenith"] * t[..., None]
    cloud, halo, veil = cloud_field(dirs, look, grids)
    img = img + (col["bank"] - img) * (np.maximum(halo * HALO, veil * VEIL) * (1 - cloud))[..., None]
    # form without a sun: compare with the cloud a little higher up. Where it
    # thins upwards this is a top plane (lightest); where it thickens, an
    # underside (darkest). Rule 1 of the texture standard, and no light direction.
    tangent = UP[None, None, :] - y[..., None] * dirs
    higher = dirs + tangent * RELIEF
    higher /= np.linalg.norm(higher, axis=-1, keepdims=True)
    slope = cloud - cloud_field(higher, look, grids)[0]  # > 0 on tops, < 0 on bases
    light = np.clip(0.62 + slope * 1.3 + (cloud - 0.5) * 0.25, 0.12, 1)
    body = col["smoke"][None, None, :] * (1 - light[..., None]) + col["bank"][None, None, :] * light[..., None]
    img = img + (body - img) * smooth(0.02, 0.45, cloud)[..., None]
    return np.where((y < 0)[..., None], col["horizon"], img)


def dabs(dirs, look, layer):
    """For every direction, the centre of the brush dab that covers it, the
    dab's own random number and how near the dab's edge it is (0 at the rim)."""
    rng = np.random.default_rng(look["seed"] + 50 + layer)
    scale = DAB_SCALE * DAB_LAYERS[layer]
    jitter = rng.random((32, 32, 32, 3))
    tone = rng.random((32, 32, 32))
    # dabs bend with the hand: shift the lookup by a slow noise
    g = lattice(look["seed"] + 51)
    sway = np.stack((noise(dirs, 5.0, g), noise(dirs + 7.0, 5.0, g), noise(dirs + 13.0, 5.0, g)), -1) - 0.5
    q = (dirs + sway * DAB_SWAY) * scale + 64.0 + 7.3 * layer
    base = np.floor(q).astype(int)
    best = np.full(dirs.shape[:-1], 1e9)
    second = np.full(dirs.shape[:-1], 1e9)
    centre = np.zeros_like(dirs)
    rnd = np.zeros(dirs.shape[:-1])
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                cell = base + np.array((dx, dy, dz))
                ix, iy, iz = cell[..., 0] % 32, cell[..., 1] % 32, cell[..., 2] % 32
                pt = cell + jitter[ix, iy, iz]
                d = ((pt - q) ** 2).sum(-1)
                closer = d < best
                second = np.where(closer, best, np.minimum(second, d))
                best = np.where(closer, d, best)
                centre = np.where(closer[..., None], pt, centre)
                rnd = np.where(closer, tone[ix, iy, iz], rnd)
    c = (centre - 64.0 - 7.3 * layer) / scale
    c /= np.linalg.norm(c, axis=-1, keepdims=True)
    return c, rnd, np.sqrt(second) - np.sqrt(best)


def paint(dirs, look):
    """Colour (..., 3) of the sky in unit directions dirs, laid in oil dabs."""
    grids = tuple(lattice(look["seed"] + k) for k in range(3))
    # the under-painting stays visible through the brushwork; over it go
    # layers of dabs that cross each other, each dab one loaded brush: the
    # under-painting's colour at its centre, mixed a little differently every time
    img = under_paint(dirs, look, grids) * UNDER
    for layer in range(len(DAB_LAYERS)):
        centre, rnd, _ = dabs(dirs, look, layer)
        img = img + under_paint(centre, look, grids) * (1 + (rnd - 0.5)[..., None] * DAB_TONE) * (1 - UNDER) / len(DAB_LAYERS)
    # one fine grain: bristle lines along the stroke
    bristle = noise(dirs * np.array((1.0, 9.0, 1.0)), GRAIN, lattice(look["seed"] + 60)) - 0.5
    img = img * (1 + bristle[..., None] * 0.05)
    img = np.where((dirs[..., 1] < 0)[..., None], np.array(look["horizon"], float), img)
    return np.minimum(img, LIGHTEST)


def face_dirs(face, n=N):
    f, r, u = FACES[face]
    c = (np.arange(n) + 0.5) / n * 2 - 1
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
