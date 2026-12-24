#!/usr/bin/env python3
"""python3 gaps.py CREATURES_DIR SCENE.json [STEP] [FROM TO] : how much of the inside of the shell shows between open plates?

plates.py proves that no plate cuts another; this one counts the other fault: a plate that stands so far open that you see its underside or
its cut edge from below. Looks at the model's skin from behind, from both sides behind and from above, as players do in a fight, and
prints which plates open widest. The share is of the shell in view; fails above LIMIT."""
import collections, json, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from plates import Body, PLATES, F, args, creature, pose
from mathutils import Vector
from mathutils.bvhtree import BVHTree

LIMIT = .016  # the resting body shows about .011: its own grooves
VIEWS = [(az, el) for az in (180, 140, 220, 100, 260) for el in (8, 35)]  # degrees; 180 = from behind
ACROSS = 130


def inside(body):
    """For each face the plate whose fold it lies in, or -1 where it is meant to be seen."""
    patch, plate = body.skin.patch, body.skin.plate
    rows, cols = plate.shape
    p = np.broadcast_to(patch, plate.shape)[:rows - 1]
    row = np.arange(rows - 1)[:, None] % ((rows - 1) // creature.SKIN.rows)  # 0 to 5 top, 6 to 8 rim, 9 and 10 the floor of the fold: sound shell
    hidden = np.where((row >= 7) & (row <= 9) & (p % 3 == 0), plate[:rows - 1], -1).ravel()
    return np.concatenate([hidden, hidden, np.full(len(body.looker.faces) - 2 * len(hidden), -1)])


def shown(body, fold, points):
    flat = np.concatenate([points.reshape(-1, 3), points[0].mean(0)[None], points[-1].mean(0)[None]])  # with the middles of both ends, as Looker does
    tree = BVHTree.FromPolygons(flat.tolist(), body.looker.faces.tolist())
    middle, far = (flat.max(0) + flat.min(0)) / 2, np.linalg.norm(flat.max(0) - flat.min(0)) / 2
    grid, worst = np.linspace(-far, far, ACROSS), (0, None, [])
    for az, el in VIEWS:
        a, e = np.radians((az, el))
        eye = np.array((np.sin(a) * np.cos(e), np.sin(e), -np.cos(a) * np.cos(e)))  # -Z is the front
        side = np.cross((0, 1.0, 0), eye); side /= np.linalg.norm(side)
        up = np.cross(eye, side)
        ray, seen, found = Vector(-eye), 0, collections.Counter()
        for s in grid:
            for t in grid:
                p, n, i, _ = tree.ray_cast(Vector(middle + eye * far * 2 + side * s + up * t), ray)
                if i is None: continue
                seen += 1
                if fold[i] >= 0: found[int(fold[i])] += 1
        share = sum(found.values()) / max(seen, 1)
        if share > worst[0]: worst = share, (az, el), [(PLATES[k], c / seen) for k, c in found.most_common(4)]
    return worst


def check(frames):
    body = Body()
    fold = inside(body)
    return [(*shown(body, fold, pose(body, f)), f) for f in frames]


if __name__ == "__main__":
    step = int(args[1]) if len(args) > 1 else 10
    first, last = (int(args[2]), int(args[3])) if len(args) > 3 else (0, len(F))
    todo = list(range(first, last, step))
    with ProcessPoolExecutor(4) as pool:
        got = sorted((r for part in pool.map(check, [todo[k::4] for k in range(4)]) for r in part), key=lambda r: -r[0])
    for share, view, found, f in got[:6]:
        print(f"{share:.2%} frame {f} from {view}:", "; ".join(f"{n} {c:.2%}" for n, c in found))
    print(len(got), f"frames, middle {got[len(got) // 2][0]:.2%}, least {got[-1][0]:.2%}, over the limit:", sum(r[0] > LIMIT for r in got))
    sys.exit(got[0][0] > LIMIT)
