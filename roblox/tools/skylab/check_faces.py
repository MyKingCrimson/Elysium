"""Checks painted cube faces: every seam between neighbours, straight upright cuts inside a face, and that nothing is missing.

    python3 roblox/tools/skylab/check_faces.py <folder of <Sky>-<face>.png>
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sky_textures import face_dirs  # noqa: E402

FACES = ("lf", "bk", "rt", "ft", "up")
LIMIT = 6.0  # mean colour step across a seam, in levels of 255
PATCH, PATCH_LIMIT = 9, 8.0  # the same over any stretch of so many pixels: a cloud cut in two vanishes in the mean

ROWS, ROWS_LIMIT = 60, 32  # an upright cut: so many of 60 rows step hard in the same column (clouds reach 26, a real cut 37 to 39)


def upright_cut(a):
    """The most rows of any ROWS in one column with a step far steeper than the slope beside it."""
    step = np.diff(a.mean(-1), axis=1)
    beside = (np.abs(step[:, :-4]) + np.abs(step[:, 4:])) / 2
    hard = step[:, 2:-2]
    most = 0
    for way in (1, -1):
        run = np.cumsum(np.pad(way * hard - beside * 1.5 > 1.5, ((1, 0), (0, 0))), 0)
        most = max(most, int((run[ROWS:] - run[:-ROWS]).max()))
    return most


def borders(a):
    return {"top": a[0], "bottom": a[-1], "left": a[:, 0], "right": a[:, -1]}


def pairs():
    """Which borders meet: found from the directions, so the face layout is never assumed twice."""
    edge = {(f, k): v for f in FACES for k, v in borders(face_dirs(f)).items()}
    out, keys = [], list(edge)
    for i, a in enumerate(keys):
        for b in keys[i + 1:]:
            for flip in (1, -1):
                if a[0] != b[0] and np.abs(edge[a] - edge[b][::flip]).max() < 0.01:
                    out.append((a, b, flip))
    return out


def main():
    folder = Path(sys.argv[1])
    names = sorted({p.name.split("-")[0] for p in folder.glob("*-lf.png")})
    meet = pairs()
    assert len(meet) == 8, f"expected 8 seams, found {len(meet)}"
    bad = 0
    for name in names:
        img = {f: np.asarray(Image.open(folder / f"{name}-{f}.png").convert("RGB"), np.float32) for f in FACES}
        worst, cut = 0, 0
        for (fa, ka), (fb, kb), flip in meet:
            step = np.abs(borders(img[fa])[ka] - borders(img[fb])[kb][::flip])
            worst = max(worst, step.mean())
            cut = max(cut, max(np.convolve(step[:, c], np.ones(PATCH) / PATCH, "valid").max() for c in range(3)))
        upright = max(upright_cut(img[f]) for f in FACES)
        wrong = worst > LIMIT or cut > PATCH_LIMIT or upright > ROWS_LIMIT
        bad += wrong
        print(f"{name:15s} worst seam {worst:4.1f}, worst stretch {cut:4.1f}, upright cut {upright:2d}{'   BAD' if wrong else ''}")
    print(f"{len(names)} skies, {bad} bad")
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
