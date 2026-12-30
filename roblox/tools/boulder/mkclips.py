"""python3 mkclips.py MODELS   The boulder crabs' movements (MODELS/game/NAME_{Asleep,Wake,Idle,Walk}.npz and NAME.json, made by gclips.py) -> BoulderRig, BoulderClips and BoulderText<Name> in roblox/src/shared.
MODELS/game/clips_ref.npz keeps what the game should show, for run.py LUAU look."""
import base64, json, pathlib, struct, sys
import numpy as np
HERE = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(HERE.parent / "drake")); import key
SRC = pathlib.Path(sys.argv[1]); SH = HERE.parents[1] / "src/shared"; SC = 2.0
C = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0.]])                                      # x ahead, y left, z up -> right, up, back
WHO = ["meadow", "shore", "moor", "forest", "basalt", "young"]
def num(x, d=2): t = ("%.*f" % (d, x)); t = t.rstrip("0").rstrip(".") if "." in t else t; return "0" if t in ("-0", "") else t
vec = lambda v: "V(" + ", ".join(num(x, 3) for x in v) + ")"


def local(M, HD, PA):
    """what every joint does against its parent: turns and shifts, Roblox axes and studs"""
    W = M[:, :, :3, :3].astype(float); p = np.einsum("fnij,nj->fni", W, HD) + M[:, :, :3, 3]; r, d = np.empty_like(W), np.empty_like(p)
    for i, a in enumerate(PA):
        if a < 0: r[:, i], d[:, i] = W[:, i], p[:, i] - HD[i]
        else: r[:, i] = np.einsum("fji,fjk->fik", W[:, a], W[:, i]); d[:, i] = np.einsum("fji,fj->fi", W[:, a], p[:, i] - p[:, a]) - (HD[i] - HD[a])
    return np.einsum("ij,fnjk,lk->fnil", C, r, C), d @ C.T * SC


def tol(n): return .06 if n == "Body" else .12 if n[:3] == "Leg" else .25 if n[:3] in ("Arm", "For", "Cla", "Cor") else 5 if n[:3] == "Cru" else .5   # degrees: these limbs are eighty studs long


def pack(q, d, NM):
    o = bytearray(struct.pack("<HH", len(q), len(NM))); keys = 0
    for i, n in enumerate(NM):
        a = q[:, i].copy()
        for f in range(1, len(a)): a[f] *= np.sign((a[f] * a[f - 1]).sum() + 1e-12)
        k = key.keep(a, np.radians(tol(n)) / 2, True, 900 if n[:3] == "Cru" else 120) if len(a) > 1 else np.array([0]); e = d[:, i]; kd = []; assert np.abs(e).max() < 127, (n, np.abs(e).max())
        near = .14 if n[:3] == "Cru" else .03                                                # rubble in the air: nobody sees a quarter of a stud
        if np.abs(e).max() > .03: kd = key.keep(e.copy(), near, False, 900 if n[:3] == "Cru" else 120) if len(a) > 1 else np.array([0])
        if np.abs(a - a[0]).max() < .0004: k = k[:1]
        o += struct.pack("<HHH", i, len(k), len(kd))
        for f in k: w, *v = a[f]; o += struct.pack("<Hhhh", int(f) | (0x8000 if w < 0 else 0), *[int(round(z * 32767)) for z in v])
        for f in kd: o += struct.pack("<Hhhh", int(f), *[int(round(z * 256)) for z in e[f]])
        keys += len(k) + len(kd)
    return base64.b64encode(bytes(o)).decode(), keys


ref, rigs, info, total = {}, "", "", 0
for name in WHO:
    who = name.title(); B = json.load(open(SRC / f"{name}.json")); G = json.load(open(SRC / f"game/{name}.json")); legs = {l["n"]: l for l in B["info"]["legs"]}; B = B["bones"]; NM = [b["n"] for b in B]; ix = {n: i for i, n in enumerate(NM)}
    PA = [ix[b["p"]] if b["p"] and b["p"] != "Root" else -1 for b in B]; HD = np.array([b["h"] for b in B]); body = [i for i, n in enumerate(NM) if n != "Root" and not n.startswith("Crust")]; husk = [i for i, n in enumerate(NM) if n.startswith("Crust")]
    texts, frames = {}, {}; W = np.load(SRC / f"game/{name}_Walk.npz")["m"]; mids = {}                                            # where a foot stands halfway through its step, seen from the crab
    for f in G["feet"]:
        k = int(round(((1 + G["sw"]) / 2 - f["off"]) % 1 * len(W) / G["reps"])) % len(W); m = W[k, ix[f["n"] + "_3"]]; mids[f["n"]] = m[:3, :3] @ np.array(legs[f["n"]]["j"][3]) + m[:3, 3]
    for c in ("Asleep", "Wake", "Idle", "Walk"):
        M = np.load(SRC / f"game/{name}_{c}.npz")["m"]; M = np.concatenate([M, M[:1]]) if c in ("Idle", "Walk") else M      # the loop closes
        R, d = local(M, HD, PA); q = key.quats(R)
        for id_, some in ((c, body),) + ((("Break", husk),) if c == "Wake" else ()):
            text, keys = pack(q[:, some], d[:, some], [NM[i] for i in some]); texts[id_] = text; frames[id_] = len(M) - 1; total += len(text); ref[f"{who}_{id_}_q"], ref[f"{who}_{id_}_d"] = q[:, some], d[:, some]; print(f"{who:7}{id_:7}{len(M):5} pictures {keys:6} keys {len(text) // 1024:4} KB of text")
    (SH / f"BoulderText{who}.lua").write_text(f"-- The movements of the boulder crab {who}, packed for CreatureClips. Made by tools/boulder/mkclips.py; do not edit. BoulderClips opens it.\nreturn {{\n" + "".join("\t%s = { %s },\n" % (i, ", ".join(f'"{t[k:k + 60000]}"' for k in range(0, len(t), 60000))) for i, t in texts.items()) + "}\n")
    rb = lambda p: C @ np.asarray(p, float) * SC; bone = lambda i: f'\t\t\t{NM[i]} = {{ ' + (f'parent = "{NM[PA[i]]}", ' if PA[i] >= 0 else "") + f"pivot = {vec(rb(HD[i]))} }},\n"
    rigs += f"\t{who} = {{\n\t\tBody = {{\n" + "".join(map(bone, body)) + "\t\t},\n\t\tHusk = {\n" + "".join(map(bone, husk)) + "\t\t},\n\t\tFeet = { " + ", ".join(f"{n} = {vec(rb(l['j'][3]))}" for n, l in legs.items()) + " },\n\t},\n"
    names = lambda some: "{ " + ", ".join(f'"{NM[i]}"' for i in some) + " }"; way = C @ np.r_[G["way"], 0.]
    ev = [e for e in G["events"] if e[3] in ("thud", "burst")]; ev = "{ " + ", ".join(f"{{ {num(t)}, {vec(rb(p))}, {num(k)} }}" for t, p, k, _ in sorted(ev)) + " }"
    info += f"\t{who} = {{\n\t\tnames = {names(body)},\n\t\thusk = {names(husk)},\n\t\tframes = {{ " + ", ".join(f"{k} = {v}" for k, v in frames.items()) + f' }},\n\t\tspeed = {num(G["v"])}, stride = {num(G["v"] * G["cyc"], 3)}, turns = {G["reps"]}, swing = {num(G["sw"], 3)}, way = {vec(way)},\n\t\tfeet = {{ ' + ", ".join(f'{f["n"]} = {num(f["off"], 4)}' for f in G["feet"]) + f" }},\n\t\tmid = {{ " + ", ".join(f"{n} = {vec(rb(m))}" for n, m in mids.items()) + f" }},\n\t\tcracks = {num(G['crackAt'])}, dust = {ev},\n\t}},\n"
(SH / "BoulderRig.lua").write_text(f"""--!strict
-- Purpose: the skeletons of the six boulder crabs: parent and pivot of every bone, studs from the spot on the ground under them, forward -Z; where their feet touch.
-- Dependencies: none. Made by tools/boulder/mkclips.py from the models; do not edit.
-- Public: BoulderRig[crab] = {{ Body = {{ [bone] = {{ parent, pivot }} }}, Husk = the same for the stone that breaks off, Feet = {{ [leg] = tip }} }}.
local V = Vector3.new
type Bones = {{ [string]: {{ parent: string?, pivot: Vector3 }} }}
local BoulderRig: {{ [string]: {{ Body: Bones, Husk: Bones, Feet: {{ [string]: Vector3 }} }} }} = {{
{rigs}}}

return BoulderRig
""")
(SH / "BoulderClips.lua").write_text(f"""--!strict
-- Purpose: the movements of the six boulder crabs. The text of one crab is only read once it wakes; one that sleeps needs a single picture.
-- Dependencies: CreatureClips, BoulderText<Crab>. Made by tools/boulder/mkclips.py; do not edit. 60 pictures a second.
-- Public: Info[crab] = {{ speed (studs a second), stride (studs in one turn of its legs), turns (of its legs in the clip Walk), swing (share of a turn a foot is in the air), way (where it walks,
--   seen from itself), feet[leg] = how far that leg is in its turn when Walk begins, mid[leg] = where it stands halfway through its step, cracks (second), dust = {{ {{ second, place, strength }} }} }}; of(crab) -> {{ body, husk }}: two books.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local V = Vector3.new

local BoulderClips = {{}}
BoulderClips.Info = {{
{info}}} :: {{ [string]: any }}

local open: {{ [string]: any }} = {{}}

function BoulderClips.of(crab: string): {{ body: any, husk: any }}
	local found = open[crab]
	if not found then
		local info = BoulderClips.Info[crab]
		local text = require(ReplicatedStorage:WaitForChild("BoulderText" .. crab)) :: any
		found = {{ body = CLIPS.open(info.names, text), husk = CLIPS.open(info.husk, text) }}
		open[crab] = found
	end
	return found
end

return BoulderClips
""")
np.savez(SRC / "game/clips_ref.npz", **ref); print("all", total // 1024, "KB of text")
