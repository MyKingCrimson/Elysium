"""Checks that no leg comes through a long skirt at any pose Locomotion.skirt allows.

Purpose: the skirts of models/items/npc_gear.py are stiff, so the game limits the hips instead (Locomotion.Skirt).
Usage: python roblox/tools/check_skirts.py   (needs bpy, as every model tool). Exit code 1 when a leg shows.
Dependencies: npc_gear.py for the real skirts, Locomotion.lua for the real limits.
"""
from __future__ import annotations

import itertools
import re
import sys
from pathlib import Path

import numpy as np
from scipy.interpolate import LinearNDInterpolator

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "models" / "items"))
import npc_gear  # noqa: E402
import npc_road  # noqa: E402
import npc_brewham  # noqa: E402
import npc_auramvale  # noqa: E402
import npc_market  # noqa: E402
import npc_sedgecombe  # noqa: E402
import npc_vessina  # noqa: E402
import npc_lumengard  # noqa: E402
import npc_astorre  # noqa: E402
import npc_kairos  # noqa: E402

HIP_Z, HIP_X, WAIST_Z = 2.7, 0.5, 2.9  # studs above the ground, from mannequin.BODY
THIGH, SHIN = 1.2, 1.5  # the shin with its foot
SKIRTS = {"NpcWennaSkirt": npc_gear.wenna_skirt, "NpcIsoldeGown": npc_gear.isolde_gown, "NpcAldithSkirt": npc_road.aldith_skirt,
          "NpcRosamundSkirt": npc_brewham.rosamund_skirt,
          "NpcMarisolGown": npc_auramvale.marisol_gown, "NpcBettineSkirt": npc_auramvale.bettine_skirt, "NpcOttilieSkirt": npc_auramvale.ottilie_skirt,
          "NpcStallkeeperSkirt": npc_market.stallkeeper_skirt, "NpcNellSkirt": npc_sedgecombe.nell_skirt,
          "NpcIlariaSkirt": npc_vessina.ilaria_skirt, "NpcLiviaGown": npc_vessina.livia_gown, "NpcSanguiniusRobe": npc_vessina.sanguinius_robe,
          "NpcHoltSkirt": npc_lumengard.holt_skirt, "NpcPellSkirt": npc_lumengard.pell_skirt, "NpcAnselmRobe": npc_lumengard.anselm_robe,
          "NpcOrrinSkirt": npc_astorre.orrin_skirt, "NpcHesperSkirt": npc_kairos.hesper_skirt, "NpcSorterSkirt": npc_kairos.sorter_skirt,
          "NpcLuprecalRobe": npc_kairos.luprecal_robe}


def turn(axis: int, degrees: float) -> np.ndarray:
    c, s = np.cos(np.radians(degrees)), np.sin(np.radians(degrees))
    a, b = [k for k in range(3) if k != axis]
    m = np.eye(3)
    m[a, a], m[a, b], m[b, a], m[b, b] = c, -s, s, c
    return m


def limits() -> dict[str, list[float]]:
    lua = (ROOT / "src/shared/Locomotion.lua").read_text()
    row = re.search(r"L\.Skirt = \{ Hip = \{ ([^}]*) \}, Knee = ([\d.]+), Ankle = [\d.]+, Twist = ([\d.]+)", lua)
    return {"hip": [float(v) for v in row[1].split(",")], "knee": float(row[2]), "twist": float(row[3])}


def leg_points(pitch: float, yaw: float, roll: float, knee: float) -> np.ndarray:
    """Points on the outside of one leg in studs, x sideways, y depth, z up, from the hip joint."""
    side = np.array([(x, y) for x in np.linspace(-0.5, 0.5, 5) for y in np.linspace(-0.5, 0.5, 5) if max(abs(x), abs(y)) == 0.5])
    box = lambda long: np.array([(x, y, -d) for d in np.linspace(0, long, 9) for x, y in side])
    hip = turn(0, pitch) @ turn(2, yaw) @ turn(1, roll)
    shin = (turn(0, knee) @ box(SHIN).T).T + (0, 0, -THIGH)
    return np.concatenate([box(THIGH), shin]) @ hip.T


def outline(build) -> np.ndarray:
    """The skirt's own light mesh in studs: (rings, round, 3), from the hips down."""
    parts = build()
    skirt = next(o for o in parts if o.name.split(".")[0] in ("Skirt", "Gown"))
    co = np.empty(len(skirt.data.vertices) * 3, np.float32)
    skirt.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3) * npc_gear.PART["LowerTorso"] + (0, 0, WAIST_Z)


def inside(points: np.ndarray, cloth: np.ndarray) -> np.ndarray:
    """How far each point stays inside the cloth, in studs, against the skirt's radius in its own direction and height."""
    angle = np.arctan2(cloth[:, 0], cloth[:, 1])
    radius = np.hypot(cloth[:, 0], cloth[:, 1])
    a = np.concatenate([angle - 2 * np.pi, angle, angle + 2 * np.pi])
    grid = LinearNDInterpolator(np.stack([a, np.tile(cloth[:, 2], 3)], 1), np.tile(radius, 3), rescale=True)
    low = grid(np.arctan2(points[:, 0], points[:, 1]), np.clip(points[:, 2], cloth[:, 2].min() + 0.02, 2.75))
    return low - np.hypot(points[:, 0], points[:, 1])


def main() -> int:
    lim, bad = limits(), 0
    hp, hy, hr = lim["hip"]
    for name, build in SKIRTS.items():
        cloth, worst = outline(build), (9.0, None)
        for pitch, yaw, roll, knee, sway in itertools.product((-hp, 0, hp), (-hy, 0, hy), (-hr, 0, hr), (-lim["knee"], 0, lim["knee"]), (-lim["twist"], lim["twist"])):
            pts = leg_points(pitch, yaw, roll, knee) + (HIP_X, 0, HIP_Z)
            pts = pts[pts[:, 2] < 2.55]
            gap = np.nanmin(inside(pts @ turn(2, sway).T, cloth))
            if gap < worst[0]:
                worst = (float(gap), (pitch, yaw, roll, knee, sway))
        bad += worst[0] < 0
        print(f"{name}: tightest gap {worst[0]:.3f} studs at pitch, yaw, roll, knee, twist = {worst[1]}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
