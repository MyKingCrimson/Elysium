"""Packs the face pictures into one file per upload batch, for upload_faces.lua in Studio.

Usage: python pack_faces.py <folder with batch-1..n> <out folder>   (needs numpy, scipy, pillow)
Writes faces-<n>.bin: "ELYFACE1", u32 count, then per picture: u8 name length, name, u16 width, u16 height, u32 runs,
runs of (u16 count, RGBA). Transparent pixels take the colour of the nearest drawn pixel: without that the lines
get dark edges in Roblox once a picture is drawn smaller.
"""
import pathlib
import struct
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

BLEED = 24  # pixels around a line that take its own colour; further out one average colour


def bleed(rgba: np.ndarray) -> np.ndarray:
    drawn = rgba[..., 3] > 0
    if not drawn.any() or drawn.all():
        return rgba
    far, (y, x) = ndimage.distance_transform_edt(~drawn, return_indices=True)
    solid = rgba[..., 3] > 127
    average = rgba[solid if solid.any() else drawn][:, :3].mean(0).round().astype(np.uint8)
    out = rgba.copy()
    near = ~drawn & (far <= BLEED)
    out[near, :3] = rgba[y[near], x[near], :3]
    out[~drawn & ~near, :3] = average
    return out


def runs_of(rgba: np.ndarray) -> bytes:
    flat = np.ascontiguousarray(rgba).view("<u4").ravel()
    starts = np.concatenate([[0], np.flatnonzero(flat[1:] != flat[:-1]) + 1])
    counts = np.diff(np.append(starts, flat.size))
    rows = []
    for at, n in zip(starts, counts):
        while n > 0:
            rows.append((min(n, 65535), flat[at]))
            n -= 65535
    table = np.array(rows, dtype=np.uint32)
    packed = np.empty(len(rows), dtype=[("n", "<u2"), ("c", "<u4")])
    packed["n"], packed["c"] = table[:, 0], table[:, 1]
    return struct.pack("<I", len(rows)) + packed.tobytes()


def main():
    source, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    for folder in sorted(source.glob("batch-*")):
        files = sorted(folder.glob("*.png"))
        body = b"ELYFACE1" + struct.pack("<I", len(files))
        for f in files:
            picture = Image.open(f).convert("RGBA")
            name = f.stem.encode()
            body += struct.pack("<B", len(name)) + name + struct.pack("<HH", *picture.size) + runs_of(bleed(np.asarray(picture)))
        target = out / f"faces-{folder.name.split('-')[1]}.bin"
        target.write_bytes(body)
        print(f"{target.name}: {len(files)} pictures, {len(body) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
