"""Changes the Stooper's arms step by step and proves that they are hidden at rest and closed on the way.

Purpose: the check behind stooper_arms.py. Dependencies: bpy (for mathutils), numpy, stooper.py.
Usage: python test_fighting_arms.py   exits 1 if anything shows outside the gripping arm, also in a bent one, or if a point hangs on more than four bones.
Public API: posed(parts, change, turns) -> {part: points}, for whoever wants to look at it.
"""
from __future__ import annotations

import math
import sys

import bpy  # noqa: F401  mathutils comes with it
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import stooper
import stooper_arms as fight

HIDDEN_PARTS = ("Blade", "Spine", "Sheath", "Thorn", "Tip", "Barb")


def _at(steps, k):
    return np.array([np.interp(k, fight.KEYS, q) for q in np.array(steps, float).T]) if np.ndim(steps[0]) else float(np.interp(k, fight.KEYS, steps))


def posed(pieces, change, turns=None, only=None) -> dict:
    """change = {side: 0..1}, turns = {bone: (axis, degrees)} in building axes, on top of the change."""
    bones, tuck, where = stooper.skeleton(), {}, {}
    moves = {}
    for side in stooper.ARMS:
        arm = stooper.weapon_arm(side)
        tuck |= fight.tuck(arm)
        moves |= {b: (w, change.get(side, 0)) for b, w in fight.moves(arm).items()}

    def world(name):
        if name not in where:
            spot, parent = bones[name]
            here = Matrix.Translation(Vector(spot))
            way, k = moves.get(name, ({}, 0))
            m = Matrix.Translation(Vector(_at(way["slide"], k))) if "slide" in way else Matrix()
            m = m @ here
            if "turn" in way:
                m = m @ Matrix.Rotation(math.radians(_at(way["turn"]["degrees"], k)), 4, Vector(way["turn"]["axis"]))
            for axis, deg in [turns[name]] if turns and name in turns else []:
                m = m @ Matrix.Rotation(math.radians(deg), 4, Vector(axis))
            m = m @ here.inverted()
            where[name] = (world(parent) @ m) if parent else m
        return where[name]
    out = {}
    for p in pieces:
        if only and not p["name"].startswith(only):
            continue
        v = np.array(p["low"].v)
        v = v - sum(np.outer(w, tuck[b]) for b, w in p["weights"].items() if b in tuck) if any(b in tuck for b in p["weights"]) else v
        now = np.zeros_like(v)
        for b, w in p["weights"].items():
            m = np.array(world(b))
            now += (v @ m[:3, :3].T + m[:3, 3]) * w[:, None]
        out[p["name"]] = now
    return out


def shows(pieces, turns=None) -> dict:
    """{part: how far its worst point lies outside the skin of the gripping arm, in studs; below 0 it is hidden}"""
    now = posed(pieces, {}, turns)
    faces = {p["name"]: p["low"].f for p in pieces}
    out = {}
    for side in stooper.ARMS:
        skin = BVHTree.FromPolygons(now[f"Arm{side}"].tolist(), faces[f"Arm{side}"])
        rings = now[f"Arm{side}"][:44 * 9].reshape(44, 9, 3)
        line = np.array([np.array([np.interp(q, np.arange(44), rings.mean(1)[:, k]) for k in range(3)]) for q in np.linspace(0, 43, 600)])
        kinds = ("Blade", "Spine") if side == fight.SICKLE else ("Sheath", "Thorn", "Tip", "Barb")
        for name in now:
            if name.startswith(kinds):
                worst = -9
                for v in now[name]:
                    m = line[np.argmin(((line - v) ** 2).sum(1))]
                    far = np.linalg.norm(v - m)
                    if far > 1e-4:
                        hit = skin.ray_cast(Vector(m), Vector((v - m) / far))
                        worst = max(worst, far - (hit[3] if hit[0] else 0))
                out[name] = round(float(worst), 3)
    return out


if __name__ == "__main__":
    pieces = [p for p in stooper.parts() if p["name"].startswith((*HIDDEN_PARTS, "Arm", "Pad", "Lining"))]
    most = max(int((np.array(list(p["weights"].values())) > .004).sum(0).max()) for p in pieces)
    bent = {f"Arm{side}{k}": ((0, 1, 0), (8 if k % 2 else -6) if side == "Left" else -(8 if k % 2 else -6)) for side in stooper.ARMS for k in range(2, 8)}
    curled = {f"Arm{side}{k}": ((1, 0, 0), 9) for side in stooper.ARMS for k in range(2, 8)}
    bad = {}
    for label, turns in (("at rest", None), ("swaying", bent), ("curled", curled)):
        out = shows(pieces, turns)
        seen = {k: v for k, v in out.items() if v > 0}
        print(f"{label}: outside the skin: {seen or 'nothing'} | closest: {max(out.values())}")
        bad |= seen
    print("bones for one point, at most:", most)
    sys.exit(bool(bad) or most > 4)
