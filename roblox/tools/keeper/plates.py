#!/usr/bin/env python3
"""python3 plates.py CREATURES_DIR SCENE.json [STEP] : does any plate show through another in the frames of a scene?
CREATURE=stooper (or stooper.BROW_PLATES: its head): another creature than the FieldKeeper. GROUP=1: the second model of the scene.

Poses the model's own skin (CREATURES_DIR = roblox/models/creatures of the models branch) as run.py wrote it and looks at it from all sides, as
test_plates.py does for random poses. Prints the worst frames; fails above LIMIT. Also prints how far neighbouring rows of plates open apart."""
import json, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
folder, *args = sys.argv[1:]
sys.path.insert(0, folder)
sys.argv = [sys.argv[0], os.environ.get("CREATURE", "field_keeper")]  # test_plates.py takes the creature from here
from test_plates import LIMIT, Body, creature

D = json.load(open(args[0]))
_group = int(os.environ.get("GROUP", 0))  # several models in one scene: which of them is the creature
if D.get("groups"): D.update({k: D["groups"][_group][k] for k in ("names", "pivots")})
_first = 15 * 7 * D.get("men", 1) + 7 * sum(len(g["names"]) * g["copies"] for g in D.get("groups", [])[:_group])
F = np.array([f[_first:_first + 7 * len(D["names"])] for f in D["frames"]], dtype=np.float32).reshape(len(D["frames"]), -1, 7)
PLATES = [creature.plate_name(*p) for p in creature.SKIN.plates]


def matrices(q):
    w, x, y, z = q.T
    return np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y), 2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x),
                     2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)], 1).reshape(-1, 3, 3)


def pose(body, f):
    v = body.skin.points.reshape(-1, 3)
    v = (v - getattr(creature, "ROOT", (0, 0, 3)))[:, (0, 2, 1)] * (-1, 1, 1)  # building axes -> the root's
    turns, out = matrices(F[f, :, 3:]), np.zeros_like(v)
    for name, w in body.weights.items():
        k = D["names"].index(name)
        out += w[:, None] * ((v - D["pivots"][name]) @ turns[k].T + F[f, k, :3])
    return out.reshape(body.skin.points.shape)


def check(frames):
    body, out = Body(), []
    for f in frames:
        found = body.looker.look(pose(body, f))
        out.append((sum(x[0] for x in found), f, found[:3]))
    return out


if __name__ == "__main__":
    step = int(args[1]) if len(args) > 1 else 1
    todo = list(range(0, len(F), step))
    with ProcessPoolExecutor(4) as pool:
        got = sorted((r for part in pool.map(check, [todo[k::4] for k in range(4)]) for r in part), key=lambda r: -r[0])
    for share, f, found in got[:6]:
        print(f"{share:.4%} frame {f}:", "; ".join(f"{PLATES[a]}{'' if b is None else ' in ' + PLATES[b]} {c:.4%}" for c, a, b, _ in found))
    print(len(got), "frames, over the limit:", sum(r[0] > LIMIT for r in got))
    sys.exit(got[0][0] > LIMIT)
