"""Bends a creature as far as its movements may go and proves that no plate shows through another.

Purpose: the check behind "plates never clip". Dependencies: bpy, numpy, the creature's builder, seen_through.py.
Usage: python test_plates.py [field_keeper | stooper | stooper.BROW_PLATES | cradle | cradle.CURL_PLATES ...]   200 random poses inside the limits in its BENDS (about BEND_AXIS)
Prints the share of what a viewer sees that lies the wrong way round; more than LIMIT fails.
"""
from __future__ import annotations

import importlib
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

from seen_through import Looker

LIMIT = .002  # below this only the odd ray that grazes an edge is left
PLATE_OPEN, MIDDLE_OPEN, SHIFT = 14, 3, .3  # degrees a plate opens; studs a swelling comes out

module, _, part = (sys.argv[1] if len(sys.argv) > 1 else "field_keeper").partition(".")
creature = importlib.import_module(module)
if part:  # another set of plates of the same creature
    creature = getattr(creature, part)


def turn(axis, degrees) -> np.ndarray:
    a, (x, y, z) = np.radians(degrees), axis
    k = np.array(((0, -z, y), (z, 0, -x), (-y, x, 0)))
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


class Body:
    def __init__(self):
        self.skin = creature.SKIN.grid(False)
        flat = lambda q: q.reshape(-1, *q.shape[2:])  # noqa: E731
        self.weights = creature.skin_weights(flat(self.skin.share), flat(self.skin.lift), flat(self.skin.plate), flat(self.skin.base))
        self.bones = creature.skeleton()
        self.looker = Looker(self.skin.plate)

    def pose(self, local: dict) -> np.ndarray:
        """local = {bone: (turn, shift)} in building axes, both relative to the resting bone."""
        world = {}

        def place(name):
            if name not in world:
                pivot, parent = self.bones[name]
                r, t = local.get(name, (np.eye(3), np.zeros(3)))
                if parent:
                    pr, pt = place(parent)
                    world[name] = pr @ r, pr @ (np.asarray(pivot) + t) + pt - pr @ r @ np.asarray(pivot)
                else:
                    world[name] = r, pivot + t - r @ np.asarray(pivot)
            return world[name]

        v = self.skin.points.reshape(-1, 3)
        out = np.zeros_like(v)
        for name, w in self.weights.items():
            r, t = place(name)
            out += w[:, None] * (v @ r.T + t)
        return out.reshape(self.skin.points.shape)


def random_pose(body: Body, seed: int) -> dict:
    """Any mix of what the movements may do at once; neighbouring plates open alike."""
    rs = np.random.RandomState(seed)
    local = {name: (turn(getattr(creature, "BEND_AXIS", (-1, 0, 0)), rs.uniform(*limit)), np.zeros(3)) for name, limit in creature.BENDS.items()}
    phase, amount = rs.rand() * 6.28, rs.rand()
    for i, a, b in creature.SKIN.plates:
        if i < creature.STIFF_ROWS:
            continue
        outer = min(abs(a), abs(b)) < 1 and b - a < 1.9 and i % 2 == 0
        opened = (MIDDLE_OPEN if outer else PLATE_OPEN) * amount * (.5 + .5 * np.sin(i * .28 + phase))
        x = (a + b) / 2
        _, n, d, si = creature.SKIN.frame(np.array(creature.SKIN.edges[i + 1]))
        axis = creature.SKIN.root(i, min(x + .1, 1)) - creature.SKIN.root(i, max(x - .1, -1))
        axis = axis / np.linalg.norm(axis)
        away = turn(axis, 1) @ -d
        local[creature.plate_name(i, a, b)] = turn(axis, opened * (1 if away @ -n > 0 else -1)), np.zeros(3)
    numbers = [int(name[5]) for name in creature.swell_spots()] or [0]
    wave = rs.uniform(min(numbers) - 1, max(numbers) + 1)
    for name, (_, way, _, _) in creature.swell_spots().items():
        local[name] = np.eye(3), way * SHIFT * creature.SKIN.bulk * np.exp(-(int(name[5]) - wave) ** 2)
    return local


def check(seeds) -> list:
    body = Body()
    out = []
    for seed in seeds:
        found = body.looker.look(body.pose(random_pose(body, seed) if seed else {}))
        out.append((sum(f[0] for f in found), seed, found[:4]))
    return out


if __name__ == "__main__":
    names = [creature.plate_name(*p) for p in creature.SKIN.plates]
    with ProcessPoolExecutor(4) as pool:
        results = sorted((r for part in pool.map(check, [range(k, 200, 4) for k in range(4)]) for r in part), key=lambda r: -r[0])
    for share, seed, found in results[:6]:
        print(f"{share:.4%} pose {seed}:", "; ".join(f"{names[a]}{'' if b is None else ' in ' + names[b]} {c:.4%} at {p}" for c, a, b, p in found))
    print("resting", next(f"{r[0]:.4%}" for r in results if r[1] == 0), "| over the limit:", sum(r[0] > LIMIT for r in results), "of", len(results))
    sys.exit(results[0][0] > LIMIT)
