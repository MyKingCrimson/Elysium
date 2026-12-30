"""python3 range.py MODELS   -> roblox/src/shared/WolfRig.lua, after bending every bone of both beasts to its limits and measuring the skin.
MODELS holds NAME_bones.json, NAME_points.json, NAME.npz and move.py, poses.py (project files, races/wolf-form/code/rig)."""
import json, math, pathlib, sys
import numpy as np
SRC = pathlib.Path(sys.argv[1]).resolve(); sys.path.insert(0, str(SRC)); import move; move.D_ = str(SRC) + "/"; from move import *; from poses import P
C = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0.]]); SC = 1 / 2.5
# degrees: forward and down (lowest, highest), to the side, twist
RANGE = {"Hips": ((-30, 80), 60, 30), "Waist": ((-15, 25), 25, 15), "Chest": ((-15, 25), 25, 15), "Ribs": ((-8, 4), 0, 0), "Neck1": ((-30, 25), 25, 15), "Neck2": ((-30, 25), 25, 15), "Head": ((-35, 30), 30, 25), "Jaw": ((-15, 22), 4, 0),
         "Tongue": ((-20, 15), 15, 0), "Lip": ((-18, 6), 0, 0), "Brow": ((-8, 12), 0, 0), "Lid": ((0, 112), 0, 0), "Ear": ((-40, 20), 20, 15), "Hackles": ((-36, 20), 8, 0), "Clav": ((-10, 10), 20, 25), "Arm": ((-90, 60), 60, 90), "Fore": ((-90, 25), 45, 45),
         "ArmTw": ((0, 0), 0, 0), "ForeTw": ((0, 0), 0, 0), "Hand": ((-60, 60), 25, 25), "Index": ((-15, 70), 10, 20), "Middle": ((-15, 70), 10, 20), "Ring": ((-15, 70), 10, 20), "Little": ((-15, 70), 10, 20), "Thumb": ((-15, 50), 20, 20),
         "Thigh": ((-100, 40), 20, 30), "Shin": ((-35, 80), 0, 0), "Foot": ((-70, 50), 15, 15), "Toe": ((-60, 40), 10, 0), "T": ((-25, 45), 30, 10), "Braid": ((-90, 60), 60, 45), "Beard": ((-90, 60), 60, 45)}
def of(n):
    s = n[:-1] if n[-1] in "LR" and n not in ("Ribs",) else n; s = s.rstrip("0123456789"); s = s[:5] if s.startswith(("Braid", "Beard")) else s; return RANGE[n] if n in RANGE else RANGE[s]
def skin(r):
    z = np.load(SRC / f"{r.name}.npz"); X, k, w = z["P"].astype(float), z["k"].astype(int), z["w"].astype(float); assert abs(w.sum(1) - 1).max() < 1e-4 and (w > 0).sum(1).max() <= 4 and k.max() < r.n; big = np.repeat(z["part"] == 0, 3); return X, k, w, big
def bent(r, S, L):
    X, k, w, _ = S; M = r.mats(*r.fk(L)); return np.einsum("vk,vkij,vj->vi", w, M[k][:, :, :3, :3], X) + np.einsum("vk,vki->vi", w, M[k][:, :, :3, 3])
edges = lambda v: np.linalg.norm(v.reshape(-1, 3, 3) - np.roll(v.reshape(-1, 3, 3), 1, 1), axis=2)
rigs = {}; worst = {}
for name in ("his", "hers"):
    r = rigs[name] = Rig(name); S = skin(r); e0 = edges(S[0]); moved = set()
    for b in r.B:
        n = b["n"]; (lo, hi), side, twist = of(n)
        for a in ((0, lo, 0), (0, hi, 0), (0, 0, side), (0, 0, -side), (twist, 0, 0), (-twist, 0, 0)):
            if not any(a): continue
            v = bent(r, S, {n: eul(a)}); assert np.isfinite(v).all(); d = np.linalg.norm(v - S[0], axis=1); e = edges(v); g = float((e - e0).max())
            if d.max() > .02: moved.add(n)
            if g > worst.get(n, (0,))[0]: worst[n] = (g, a, name)
    still = [b["n"] for b in r.B if b["n"] not in moved and not b["n"].startswith(("ArmTw", "ForeTw"))]; assert not still, ("bones that move nothing", name, still)
    print(name, len(r.B), "bones, every one moves skin at its limits")
pa, pb = ({b["n"]: b["p"] for b in rigs[w].B} for w in ("his", "hers")); assert all(pa[n] == pb[n] for n in pa if n in pb); print("the same in both, with the same parent:", len(set(pa) & set(pb)), "| only his:", sorted(set(pa) - set(pb)), "| only hers:", sorted(set(pb) - set(pa)))
for n, (g, a, w) in sorted(worst.items(), key=lambda q: -q[1][0])[:12]: print(f"  longest gain of one edge {g * SC:.2f} studs: {n} at {a} ({w})")
num = lambda x, d=3: ("%.*f" % (d, x)).rstrip("0").rstrip(".").replace("-0", "0") if abs(x) < .5 * 10 ** -d else ("%.*f" % (d, x)).rstrip("0").rstrip(".")
vec = lambda v: "V(" + ", ".join(num(x) for x in C @ np.array(v, float) * SC) + ")"
def quat(R):
    R = C @ R @ C.T; w = math.sqrt(max(0, 1 + np.trace(R))) / 2; assert w > .05; return [(R[2, 1] - R[1, 2]) / (4 * w), (R[0, 2] - R[2, 0]) / (4 * w), (R[1, 0] - R[0, 1]) / (4 * w), w]
o = """--!strict
-- Purpose: the skeleton of the werewolves' wolf form, the same bones for him and her: pivots, points to hold things on, how far each joint may bend, a standing pose.
-- Dependencies: none. Made by tools/wolfform/range.py from the models; do not edit.
-- Public: WolfRig.Bones[beast][bone] = { parent, pivot }; Points[beast][point] = { bone, at }; Range[joint] = { pitch, side, twist }; Stand[beast][bone] = turn against the parent.
-- Studs from the spot on the ground under the beast, forward -Z, up Y. Every bone rests unturned; the mouth rests OPEN (Stand closes it).
local V, Q = Vector3.new, CFrame.new
local WolfRig = {}

export type Bone = { parent: string?, pivot: Vector3 }
export type Point = { bone: string, at: Vector3 }
export type Range = { pitch: NumberRange, side: number, twist: number }

WolfRig.Bones = {
"""
for name, who in (("his", "His"), ("hers", "Hers")):
    o += f"\t{who} = {{\n" + "".join(f"\t\t{b['n']} = {{ " + (f"parent = \"{b['p']}\", " if b["p"] else "") + f"pivot = {vec(b['h'])} }},\n" for b in rigs[name].B) + "\t},\n"
o += "} :: { [string]: { [string]: Bone } }\n\nWolfRig.Points = {\n"
for name, who in (("his", "His"), ("hers", "Hers")):
    o += f"\t{who} = {{\n" + "".join(f"\t\t{k} = {{ bone = \"{p['bone']}\", at = {vec(p['at'])} }},\n" for k, p in json.load(open(SRC / f"{name}_points.json")).items()) + "\t},\n"
o += "} :: { [string]: { [string]: Point } }\n\n-- Degrees, tested on both. pitch: positive tips forward and down (a jaw opens, a tail lifts); side: turning left or right; twist: rolling. Joints with L and R share a row.\nWolfRig.Range = {\n"
for k, ((lo, hi), s, t) in RANGE.items():
    if k not in ("ArmTw", "ForeTw"): o += f"\t{k} = {{ pitch = NumberRange.new({lo}, {hi}), side = {s}, twist = {t} }},\n"
o += "} :: { [string]: Range }\n\nWolfRig.Stand = {\n"
for name, who in (("his", "His"), ("hers", "Hers")):
    r = rigs[name]; R, _ = pose(r, P["calm"]); o += f"\t{who} = {{\n"
    for i, b in enumerate(r.B):
        l = R[i] if r.par[i] < 0 else R[r.par[i]].T @ R[i]; q = quat(l)
        if q[3] < .99999: o += f"\t\t{b['n']} = Q(0, 0, 0, {', '.join(num(x, 4) for x in q)}),\n"
    o += "\t},\n"
o += "} :: { [string]: { [string]: CFrame } }\n\nreturn WolfRig\n"
(pathlib.Path(__file__).resolve().parents[2] / "src/shared/WolfRig.lua").write_text(o); print("WolfRig.lua", len(o) // 1024, "KB")
