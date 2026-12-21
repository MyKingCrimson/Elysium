"""Checks painted cube faces: every seam between neighbours, and that nothing is missing.

    python3 roblox/tools/skylab/check_faces.py <folder of <Sky>-<face>.png>
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_sky_textures import face_dirs  # noqa: E402

FACES = ("lf", "bk", "rt", "ft", "up")
LIMIT = 6.0  # mean colour step across a seam, in levels of 255, against the step between two pixels inside a face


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
        worst = 0
        for (fa, ka), (fb, kb), flip in meet:
            step = np.abs(borders(img[fa])[ka] - borders(img[fb])[kb][::flip]).mean()
            worst = max(worst, step)
        bad += worst > LIMIT
        print(f"{name:15s} worst seam {worst:4.1f}{'   BAD' if worst > LIMIT else ''}")
    print(f"{len(names)} skies, {bad} bad")
    sys.exit(bad > 0)


if __name__ == "__main__":
    main()
