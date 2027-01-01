"""Second cuts of stiff skirts and aprons: the same mesh laid over legs that sit or work.

Purpose: worn cloth is one stiff mesh in the game, so a bent knee would come through it. For every pose in CUTS this lays the
finished mesh over the legs of the game's own R15 body and saves it as a piece of its own. The faces and the UV map stay the
same, so a cut needs no pictures: the installer gives it those of the piece it came from.
Dependencies: bpy, numpy; a folder with the built <Piece>.fbx files (build.py). NpcOutfits.lua names the cuts, LifeShow.lua shows them.
Usage: python drape_cuts.py <built-dir> <out-dir> [Piece ...]     writes <Piece>_<Cut>.fbx, cuts.json (triangles) and,
when every piece is made, pack_town_cuts.fbx for Studio
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import bpy
import bmesh  # only there once bpy is
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from pack import STUDIO_SCALE  # noqa: E402

# the game's R15 body at height 1, in studs from the middle of the lower torso (x left, y back, z up)
TORSO = np.array([2.06, 1.06, 0.46])  # with ItemModels' clearance: what a unit mesh is stretched to
HIP, KNEE, ANKLE = (0.5, -0.2), -1.022, -1.95  # x and z of the hip, z of the knee and the ankle, legs straight
GROUND = -2.2
HALF = 0.5  # half a leg's width
KIT = 0.77  # the leg of the game's body against the drawing kit's: NpcService shortens long cloth by it (NpcService.LEG_SHARE)
WRAPS = {"NpcAxSkirt", "NpcAxSkirtTwo", "NpcAxKnitSkirt", "NpcAxGardenSkirt", "NpcFoBindSkirt", "NpcFoWatchSkirt", "NpcFoFlowerSkirt", "NpcBaySkirt", "NpcAsWeighSkirt", "NpcAsClothBelt", "NpcTiForeBelt",
         "NpcDairySkirt", "NpcMarketSkirt", "NpcBuyerSkirt", "NpcNeighbourSkirt", "NpcPriestRobe", "NpcPilgrimSkirt",
         "NpcCoNoonSkirt", "NpcCoFlameSkirt", "NpcCoWayBelt", "NpcCoRootSkirt", "NpcCoDoorSkirt", "NpcCoTideSkirt", "NpcCoGreySkirt", "NpcLuNetSkirt", "NpcLuBellSkirt"}
SEAT_DROP = 0.1  # how far the hips come down onto a seat of LoreUiConfig.Life.SeatHeight
FORE = 1.5  # how far the raised knee of somebody on one knee comes forward, from the middle of the hips
AIR = 0.05  # studs between leg and cloth
PIECE = 0.45  # no edge of cloth that goes round the body is longer, in studs: a long one would cut across a knee; 0.6 of that on an apron

# legs as in LifeActs / LifeCraft: hip and knee pitch in degrees (forward and bent back), spread of the left and right leg
SIT = {"L": (86, -80, 6), "R": (88, -86, 5), "seat": True}
# on both knees, sitting back on the heels: the hips come down by `down` (LifeShow: half of HipHeight)
KNEEL = {"L": (46, -136, 2), "R": (46, -136, 2), "down": 1.0}
# on the right knee, the left foot in front (LifeCraft press and lay)
ONE_KNEE = {"L": (90, -90, 8), "R": (2, -88, 6), "down": 1.0}
KNOCK = {"L": (15, -23, 5), "R": (8, -23, 6)}
SWEEP = {"L": (17, -23, 6), "R": (8, -23, 7)}
RAKE = {"L": (19, -25, 5), "R": (7, -25, 7)}
CUTS = {
    # Lumengard: the council on its seats; legs from lu_game.json (block, mix, ash, bellrope), the cook's from tim_game.json, the salter's from LifeActs (pick_low)
    **{f"NpcCo{seat}": {"Sit": SIT} for seat in ("NoonSkirt", "FlameSkirt", "WayBelt", "RootSkirt", "DoorSkirt", "TideSkirt", "GreySkirt")},
    "NpcLuNetSkirt": {"Sit": SIT},
    "NpcLuKitchenApron": {"Work": {"L": (21, -26, 3), "R": (8, -27, 3)}},
    "NpcLuSaltApron": {"Work": {"L": (30, -34, 5), "R": (16, -34, 5)}},
    "NpcLuBellSkirt": {"Work": {"L": (24, -33, 5), "R": (12, -33, 7)}},
    "NpcMaLimeApron": {"Work": {"L": (20, -24, 5), "R": (7, -25, 7)}},
    "NpcMaMasterApron": {"Work": {"L": (22, -30, 5), "R": (9, -30, 7)}},
    "NpcInBurnApron": {"Work": {"L": (19, -23, 5), "R": (7, -24, 7)}},
    # Axholm: legs from ax_game.json (tar) and LifeActs (pick_low), the cook's from tim_game.json
    "NpcAxTarApron": {"Work": {"L": (24, -27, 7), "R": (6, -28, 8)}},
    "NpcAxSkirtTwo": {"Work": {"L": (21, -26, 3), "R": (8, -27, 3)}},
    "NpcAxGardenSkirt": {"Work": {"L": (30, -34, 5), "R": (16, -34, 5)}},
    "NpcAxHemTwo": {"Work": {"L": (22, -27, 5), "R": (7, -27, 7)}},
    "NpcAxHem": {"Sit": SIT},
    "NpcAxSkirt": {"Sit": SIT},
    "NpcAxKnitSkirt": {"Sit": SIT},
    "NpcFoFlowerSkirt": {"Kneel": KNEEL},
    "NpcFoBindSkirt": {"Work": {"L": (28, -34, 6), "R": (10, -35, 7)}},
    "NpcFoWatchSkirt": {"Work": {"L": (40, -48, 6), "R": (16, -48, 7)}},
    "NpcBaySkirt": {"Sit": SIT},
    "NpcAsWeighSkirt": {"Sit": SIT, "Work": {"L": (16, -24, 4), "R": (9, -24, 4)}},
    "NpcAsFitApron": {"Sit": SIT, "Work": {"L": (21, -28, 5), "R": (9, -28, 5)}},
    "NpcAsWashApron": {"Sit": SIT, "Work": {"L": (36, -37, 5), "R": (4, -37, 6)}},
    "NpcTiPeelApron": {"Sit": SIT, "Work": {"L": (40, -49, 8), "R": (9, -46, 8)}},
    "NpcTiCookApron": {"Sit": SIT, "Work": {"L": (21, -26, 3), "R": (8, -27, 3)}},
    "NpcAsBellBelt": {"Work": {"L": (14, -20, 4), "R": (7, -20, 4)}},
    "NpcAsClothBelt": {"Sit": SIT, "Work": {"L": (13, -20, 4), "R": (7, -20, 4)}},
    "NpcAsWardBelt": {"Work": {"L": (19, -26, 5), "R": (9, -26, 5)}},
    "NpcAuShopBelt": {"Work": {"L": (40, -53, 3), "R": (22, -53, 3)}},
    "NpcAuSweepBelt": {"Sit": SIT, "Work": {"L": (28, -32, 5), "R": (8, -32, 5)}},
    "NpcTiForeBelt": {"Sit": SIT, "Work": {"L": (19, -4, 4), "R": (-4, -15, 4)}},
    "NpcDairySkirt": {"Sit": SIT},
    "NpcBuyerSkirt": {"Sit": SIT, "Work": {"L": (12, -16, 4), "R": (5, -16, 4)}},
    "NpcMarketSkirt": {"Sit": SIT},
    "NpcNeighbourSkirt": {"Sit": SIT, "Work": SWEEP},
    "NpcFisherBelt": {"Sit": SIT},
    "NpcCooperApron": {"Sit": SIT, "Work": KNOCK},
    "NpcMaltApron": {"Sit": SIT, "Work": RAKE},
    "NpcPerrinApron": {"Work": SWEEP},
    "NpcPriestRobe": {"Kneel": ONE_KNEE, "Sit": SIT},
    "NpcPilgrimSkirt": {"Kneel": ONE_KNEE},
    "NpcHagglerKilt": {"Sit": SIT, "Work": {"L": (14, -20, 4), "R": (7, -20, 4)}},
}


def about(at, m: np.ndarray) -> np.ndarray:
    out = np.eye(4)
    out[:3, :3] = m
    out[:3, 3] = np.array(at) - m @ np.array(at)
    return out


def pitch(degrees: float) -> np.ndarray:  # positive = the leg swings forward
    a = np.radians(-degrees)
    return np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])


def spread(degrees: float) -> np.ndarray:
    a = np.radians(degrees)
    return np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])


def legs(pose: dict) -> dict[str, tuple[np.ndarray, np.ndarray]]:
    """{side: (thigh, shin)} as 4 x 4 matrices that move points of the straight body."""
    out = {}
    for side, sign in (("L", 1), ("R", -1)):
        hip, knee, wide = pose[side]
        x = sign * HIP[0]
        thigh = about((x, 0, HIP[1]), spread(-sign * wide) @ pitch(hip))
        out[side] = (thigh, thigh @ about((x, 0, KNEE), pitch(knee)))
    return out


def smooth(t: np.ndarray) -> np.ndarray:
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def move(points: np.ndarray, m: np.ndarray) -> np.ndarray:
    return points @ m[:3, :3].T + m[:3, 3]


def push(points: np.ndarray, m: np.ndarray, x: float, top: float, low: float, loose: np.ndarray) -> np.ndarray:
    """Takes every point that lies in a leg out of it, the shortest way that is not into the other leg."""
    inv = np.linalg.inv(m)
    local = move(points, inv)
    room = HALF + AIR
    dx, dy = local[:, 0] - x, local[:, 1]
    within = (np.abs(dx) < room) & (np.abs(dy) < room) & (local[:, 2] < top) & (local[:, 2] > low) & loose
    front, back = dy + room, room - dy  # the way out at the front (y down) and at the back
    side = room - np.sign(x) * dx  # only outwards
    ways = np.stack([front, back, side], 1)
    way = ways.argmin(1)
    out = local.copy()
    out[within & (way == 0), 1] = -room
    out[within & (way == 1), 1] = room
    hit = within & (way == 2)
    out[hit, 0] = x + np.sign(x) * room
    return move(out, m)


def on_lap(p: np.ndarray) -> np.ndarray:
    """An apron or kilt over a seated lap: as far along the thighs as it hung below the belt, then down over the knees."""
    room = HALF + AIR
    along = np.maximum(-0.05 - p[:, 2], 0)
    proud = np.clip(-p[:, 1] - room, 0, 0.8) * 0.35
    edge = HIP[1] - KNEE + room  # from the hips to the front of the knees
    out = p.copy()
    out[:, 1] = -np.minimum(HALF + along, edge + proud)
    out[:, 2] = HIP[1] + room + proud - np.maximum(HALF + along - edge, 0)
    return out


def kneeling(unit: np.ndarray, down: float, inner: np.ndarray | None = None) -> np.ndarray:
    """A long skirt round somebody on their knees: over the thighs to the ground, and what is left of its length lies there in folds.
    inner: given when the left foot stands in front, true for the points of the lining. On that side the cloth goes out over the raised knee first and falls from there."""
    fore = inner is not None
    top = unit[:, 2].max()
    along = (top - unit[:, 2]) / (top - unit[:, 2].min())  # 0 at the waist, 1 at the hem
    p = unit * TORSO
    floor = GROUND + down + 0.05
    fall = 0.62  # this share of its length reaches the ground
    out = p.copy()
    lie = np.clip((along - fall) / (1 - fall), 0, 1)
    out[:, 2] = np.where(along < fall, top * TORSO[2] + (floor - top * TORSO[2]) * (along / fall) ** 1.15, floor + 0.05 * (1 - lie))
    for axis, sign, reach in ((0, 1, 1.24), (0, -1, 1.24), (1, -1, 1.3), (1, 1, 1.3)):  # both sides, front, back: how far knees and feet come out
        side = p[:, axis] * sign > 0
        half = np.interp(along, (0, 1), (np.abs(p[along < 0.15, axis]).max(), np.abs(p[along > 0.9, axis]).max()))
        lap = (0.46, 1.4, 1.46) if (axis, sign) == (1, -1) else (0.04, reach - 0.08, reach)  # in front it lies over the thighs
        if fore:  # one thigh is upright: little in front, and the foot far behind
            lap = (0.1, 0.62, 0.8) if (axis, sign) == (1, -1) else (0.12, 1.62, 1.66) if axis == 1 else lap
        want = np.interp(along, (0, 0.12, 0.3, fall, 1), (half.min(), half.min() + lap[0], lap[1], lap[2], lap[2] + 0.42))
        k = np.maximum(want / half, 1)
        out[side, axis] = (p[:, axis] * k)[side]
    if fore:
        knee = HIP[1] + HALF + AIR  # the upper side of the raised thigh; the cloth goes up onto it, forward to the knee and down to the ground
        start = np.abs(p[along < 0.15, 1]).max()
        y = np.interp(along, (0, 0.04, 0.1, 0.44, 0.5, 0.88, 1), (start, start, 0.62, FORE, FORE + 0.06, FORE + 0.14, FORE + 0.4))
        z = np.interp(along, (0, 0.04, 0.1, 0.44, 0.5, 0.88, 1), (top * TORSO[2], knee - 0.12, knee, knee, knee - 0.14, floor + 0.05, floor))
        y, z = y - 0.05 * inner, z - 0.05 * inner  # the lining stays under the cloth
        on = smooth(p[:, 0] / 0.5 + 0.62) * smooth((-p[:, 1] - 0.12) / 0.3)
        out[:, 1] += (-y - out[:, 1]) * on
        out[:, 2] += (z - out[:, 2]) * on
        turned = legs(ONE_KNEE)
        loose = along > 0.08
        for side, x in (("L", HIP[0]), ("R", -HIP[0])):
            out = push(out, turned[side][0], x, HIP[1] + 0.02, KNEE - 0.45, loose)
            out = push(out, turned[side][1], x, KNEE + 0.45, GROUND, loose)
        out[:, 2] = np.maximum(out[:, 2], floor)
    a = np.arctan2(out[:, 1], out[:, 0])
    ripple = 1 + 0.035 * np.sin(9 * a + 0.8) * lie  # the folds on the ground
    out[:, :2] *= ripple[:, None]
    out[:, 2] += 0.06 * np.clip(np.sin(9 * a), 0, 1) * np.sin(np.pi * lie)
    return out / TORSO


def drape(unit: np.ndarray, pose: dict, skirt: bool) -> np.ndarray:
    """unit: the mesh's points in the space of a 1 x 1 x 1 lower torso. Returns them there again, laid over the legs."""
    top = unit[:, 2].max()
    p = unit.copy()
    p[:, 2] = top + (p[:, 2] - top) * KIT
    p *= TORSO
    turned = legs(pose)
    seat = bool(pose.get("seat"))
    hang = smooth((HIP[1] + 0.12 - p[:, 2]) / 0.42)  # 0 on the hips, 1 on the leg
    below = smooth((KNEE + 0.2 - p[:, 2]) / 0.4)
    left = smooth(p[:, 0] / 0.8 + 0.5)
    back = smooth((p[:, 1] + 0.1) / 0.45)  # what hangs behind stays there: it falls over the seat or trails
    laid = np.zeros_like(p)
    for side, share in (("L", left), ("R", 1 - left)):
        thigh, shin = turned[side]
        a, b = move(p, thigh), move(p, shin)
        bend = float(smooth(np.array(pose[side][0] / 70)))
        over = a * (1 - below * bend)[:, None] + b * (below * bend)[:, None]
        if seat:
            fall = p.copy()
            fall[:, 1] += 0.12 * hang
            if not skirt:
                over = on_lap(p)
            over = over * (1 - back)[:, None] + fall * back[:, None]
        laid += share[:, None] * (p * (1 - hang)[:, None] + over * hang[:, None])
    loose = hang > 0.15
    for _ in range(3):
        for side, x in (("L", HIP[0]), ("R", -HIP[0])):
            thigh, shin = turned[side]
            laid = push(laid, thigh, x, HIP[1] + 0.02, KNEE - 0.45, loose)
            laid = push(laid, shin, x, KNEE + 0.45, GROUND, loose)
    feet = np.array([(sx + dx, dy, GROUND) for sx in (HIP[0],) for dx in (-HALF, HALF) for dy in (-HALF, HALF)])
    floor = GROUND + SEAT_DROP if seat else min(
        move(feet * (1 if s == "L" else -1, 1, 1), about((0.0, 0.0, 0.0), np.eye(3)) @ turned[s][1])[:, 2].mean() for s in "LR")
    low = laid[:, 2] < floor + 0.05
    laid[low, 1] += (floor + 0.05 - laid[low, 2]) * 0.4 * np.sign(laid[low, 1])
    laid[low, 2] = floor + 0.05
    return laid / TORSO


def hang_along(mesh, flat: np.ndarray, laid: np.ndarray) -> np.ndarray:
    """Purses, beads and scrolls on a belt keep their shape: every small loose part moves as one with the cloth it hung on."""
    parent = list(range(len(flat)))

    def root(i: int) -> int:
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for e in mesh.edges:
        parent[root(e.vertices[0])] = root(e.vertices[1])
    island = np.array([root(i) for i in range(len(flat))])
    size = {k: np.ptp(flat[island == k] * TORSO, axis=0).max() for k in set(island)}
    cloth = np.isin(island, [k for k, v in size.items() if v > 1.2])
    out = laid.copy()
    for k, v in size.items():
        if v <= 1.2:
            mine = island == k
            top = flat[mine][flat[mine][:, 2].argmax()]
            near = ((flat[cloth] - top) ** 2 * TORSO ** 2).sum(1).argmin()
            out[mine] = flat[mine] + laid[cloth][near] - flat[cloth][near]
    return out


def refine(mesh, world: np.ndarray, piece: float) -> None:
    """Cuts the long edges of what hangs over the legs; the UV map is cut with them."""
    size = world[:3, :3] * TORSO[:, None]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    for _ in range(4):
        long = []
        for e in bm.edges:
            a, b = (np.array(v.co) @ size.T for v in e.verts)
            low = min((world[:3, :3] @ np.array(v.co) + world[:3, 3])[2] for v in e.verts) * TORSO[2]
            if np.linalg.norm(a - b) > piece and low < HIP[1] - 0.1:
                long.append(e)
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(mesh)
    bm.free()


def main() -> None:
    built, target, names = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:] or list(CUTS)
    target.mkdir(parents=True, exist_ok=True)
    notes = {}
    for name in names:
        for cut, pose in CUTS[name].items():
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.fbx(filepath=str(built / f"{name}.fbx"))
            triangles = 0
            for obj in [o for o in bpy.data.objects if o.type == "MESH"]:
                world = np.array(obj.matrix_world)
                if obj.data.has_custom_normals:
                    bpy.context.view_layer.objects.active = obj
                    bpy.ops.mesh.customdata_custom_splitnormals_clear()
                refine(obj.data, world, PIECE * (1 if name in WRAPS else 0.6))
                co = np.empty(len(obj.data.vertices) * 3, np.float32)
                obj.data.vertices.foreach_get("co", co)
                flat = move(co.reshape(-1, 3), world)
                fore = pose["L"][0] > 80 and "down" in pose
                normals = np.array([v.normal for v in obj.data.vertices]) @ np.linalg.inv(world[:3, :3])
                inner = (normals[:, :2] * flat[:, :2]).sum(1) < 0
                laid = kneeling(flat, pose["down"], inner if fore else None) if "down" in pose else drape(flat, pose, "Skirt" in name)
                laid = move(hang_along(obj.data, flat, laid) if fore else laid, np.linalg.inv(world))
                obj.data.vertices.foreach_set("co", laid.astype(np.float32).ravel())
                obj.data.update()
                obj.data.shade_smooth()
                obj.data.set_sharp_from_angle(angle=np.radians(50))
                obj.data.materials.clear()
                obj.name = obj.data.name = obj.name.replace(name, f"{name}_{cut}")
                obj.data.calc_loop_triangles()
                triangles += len(obj.data.loop_triangles)
            bpy.ops.object.select_all(action="SELECT")
            bpy.ops.export_scene.fbx(filepath=str(target / f"{name}_{cut}.fbx"), use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE", add_leaf_bones=False)
            notes[f"{name}_{cut}"] = {"from": name, "triangles": triangles}
    if not sys.argv[3:]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for name in notes:
            bpy.ops.import_scene.fbx(filepath=str(target / f"{name}.fbx"))
        bpy.ops.object.select_all(action="SELECT")
        bpy.ops.export_scene.fbx(filepath=str(target / "pack_town_cuts.fbx"), use_selection=True, object_types={"MESH"}, mesh_smooth_type="FACE",
                                 bake_space_transform=True, add_leaf_bones=False, global_scale=STUDIO_SCALE)
    (target / "cuts.json").write_text(json.dumps(notes, indent=1))
    print(len(notes), "cuts,", sum(n["triangles"] for n in notes.values()), "triangles")


if __name__ == "__main__":
    main()
