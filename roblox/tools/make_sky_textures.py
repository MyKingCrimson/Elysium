"""Paints the skybox faces for Theme.Sky.Skyboxes (Vellum, Slate, Smoke).

Run from the repo root:  python3 roblox/tools/make_sky_textures.py [--preview out.jpg]
Writes roblox/assets/sky/<set>-<face>.png for the faces lf, bk, rt, ft, up, dn
(1024 px, the design system's largest map). Upload them in Studio (Home >
Import) and put the ids in Theme.Sky.Skyboxes.

The sky follows the design system's texture rules (2-textures.md):
  * value first: the picture reads in greyscale, most of it in a narrow band;
  * greyed colour: neutral ramp tinted a little, nothing saturated;
  * three scales of detail and no more: cloud banks, their break-up, one grain;
  * no baked light: clouds have no lit side, because the two suns move;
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
BROAD, MEDIUM, GRAIN = 3.4, 11.0, 46.0
FLATTEN = 2.0  # how far the cloud ceiling is stretched overall
STREAK = 2.2  # banks are this much longer along the wind than across it
STEPS = 3  # brush steps a bank's value is laid in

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


def paint(dirs, look):
    """Colour (..., 3) of the sky in unit directions dirs."""
    col = {k: np.array(look[k], float) for k in ("zenith", "horizon", "bank", "smoke")}
    g1, g2, g3, g4 = (lattice(look["seed"] + k) for k in range(4))
    y = dirs[..., 1]
    elev = np.arcsin(np.clip(y, -1, 1))
    # clear sky: horizon to zenith
    t = np.clip(elev / (np.pi / 2), 0, 1) ** 0.6
    img = col["horizon"] * (1 - t[..., None]) + col["zenith"] * t[..., None]

    # clouds live on a flat ceiling above the viewer, so they bunch and thin
    # towards the horizon as real banks do
    h = np.maximum(y, 0.0) + 0.16
    px, pz = dirs[..., 0] / h, dirs[..., 2] / h
    plane = np.stack(((px * 0.8 + pz * 0.6) / STREAK, np.zeros_like(y), pz * 0.8 - px * 0.6), -1) / FLATTEN
    # the medium scale also bends the banks' outlines, as a loaded brush does
    bend = noise(plane + 31.0, MEDIUM * 0.5, g3) - 0.5
    plane = plane + np.stack((bend, np.zeros_like(y), -bend), -1) * 0.10
    broad = noise(plane, BROAD, g1)
    medium = noise(plane, MEDIUM, g2)
    field = broad * 0.72 + medium * 0.28
    cover = look["cover"]
    banks = smooth(1 - cover - 0.06, 1 - cover + 0.22, field)
    # laid in a few brush steps with soft joins, not a photographic ramp
    stepped = np.floor(banks * STEPS) / STEPS
    banks = stepped + smooth(0.2, 0.8, banks * STEPS - np.floor(banks * STEPS)) / STEPS
    # thin smoke: a second, wider layer, darker than the sky, between the banks
    smoke = smooth(0.50, 0.85, noise(plane * 0.6 + 9.0, BROAD, g3) * 0.75 + medium * 0.25) * 0.55
    # everything sinks into the horizon haze, and nothing is painted below it
    lift = smooth(0.0, 0.10, y)
    banks, smoke = banks * lift, smoke * lift * (1 - banks)

    img = img + (col["smoke"] - img) * smoke[..., None]
    # a bank is lightest at its top planes (thick middle) and greyer in its creases (thin rim)
    body = col["bank"] * (0.86 + 0.14 * smooth(0.3, 1.0, banks))[..., None]
    img = img + (body - img) * (banks * 0.9)[..., None]
    # one fine grain: the tooth of the page
    img = img * (1 + (noise(dirs, GRAIN, g4) - 0.5)[..., None] * 0.035)
    img = np.where((y < 0)[..., None], col["horizon"], img)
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
