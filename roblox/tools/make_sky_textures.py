"""Draws the skybox faces for Theme.Sky.Skyboxes (Vellum, Slate, Smoke).

Run from the repo root:  python3 roblox/tools/make_sky_textures.py
Writes roblox/assets/sky/<set>-side.png, -up.png, -down.png (512 px). Each set
is a plain gradient from a horizon colour to a zenith colour, projected onto
the cube so the faces meet without a seam. Upload them in Studio (Home >
Import) and put the ids in Theme.Sky.Skyboxes.
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets" / "sky"
N = 512
# set name: (zenith, horizon). Vellum and Smoke are looks A and C; Slate is
# today's blue put through world tone A (look B).
SETS = {
    "vellum": ((152, 148, 141), (218, 213, 203)),
    "slate": ((93, 113, 148), (160, 174, 190)),
    "smoke": ((104, 99, 93), (190, 182, 170)),
}


def shade(elev, zenith, horizon):
    t = np.clip(elev / (np.pi / 2), 0, 1) ** 0.6
    img = horizon[None, None, :] * (1 - t[..., None]) + zenith[None, None, :] * t[..., None]
    img += np.random.default_rng(1).uniform(-0.5, 0.5, img.shape)  # dither against banding
    return Image.fromarray(np.clip(img + 0.5, 0, 255).astype(np.uint8))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    c = (np.arange(N) + 0.5) / N * 2 - 1
    u, v = np.meshgrid(c, -c)  # v up
    side = np.arctan2(v, np.sqrt(u * u + 1))
    up = np.arctan2(1, np.sqrt(u * u + v * v))
    for name, (z, h) in SETS.items():
        z, h = np.array(z, float), np.array(h, float)
        shade(side, z, h).save(OUT / f"{name}-side.png")
        shade(up, z, h).save(OUT / f"{name}-up.png")
        shade(np.full((N, N), -1.0), z, h).save(OUT / f"{name}-down.png")
        print(name, "written")


if __name__ == "__main__":
    main()
