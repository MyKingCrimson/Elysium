"""python3 mkclips.py MODELS   The kobolds' film clips (NAME_<clip>_clip.npz: every joint of every picture) -> KoboldRig, KoboldClips, KoboldText_<Kind> and KoboldReach in roblox/src.
clips_ref.npz in MODELS keeps what the game should show, for check.py."""
import base64, json, pathlib, struct, sys
import numpy as np
from scipy.ndimage import gaussian_filter1d as gf
HERE = pathlib.Path(__file__).resolve().parent; sys.path.insert(0, str(HERE.parent / "drake")); import key
SRC = pathlib.Path(sys.argv[1]); SH, SV = HERE.parents[1] / "src/shared", HERE.parents[1] / "src/server"
SC = 1 / 2.5; C = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0.]])                         # x ahead, y left, z up -> right, up, back
WHO = {"claw": "Claw", "horn": "Horn", "scale": "Scale", "tail": "Tail", "full": "Elder", "young": "Young"}; LOOPS = ("idle", "walk", "run")
STRIKE = dict(claw="ForeR", horn="Head", scale="HandR", tail="HandR", full="HandR", young="Head")   # the bone that carries what strikes
HIT = dict(young=(64, 82)); FREE = dict(claw=204, horn=178, scale=186, tail=168, full=178, young=176)           # pictures: strikes from, to; may begin something else
num = lambda x, d=2: ("%.*f" % (d, x)).rstrip("0").rstrip(".").replace("-0", "0") if abs(x) < .5 * 10 ** -d else ("%.*f" % (d, x)).rstrip("0").rstrip(".")
vec = lambda v: "V(" + ", ".join(num(x, 3) for x in v) + ")"


def local(M, HD, PA):
    """what every joint does against its parent: turns and shifts, Roblox axes and studs"""
    W = M[:, :, :3, :3].astype(float); p = np.einsum("fnij,nj->fni", W, HD) + M[:, :, :3, 3]; r, d = np.empty_like(W), np.empty_like(p)
    for i, a in enumerate(PA):
        if a < 0: r[:, i], d[:, i] = W[:, i], p[:, i] - HD[i]
        else: r[:, i] = np.einsum("fji,fjk->fik", W[:, a], W[:, i]); d[:, i] = np.einsum("fji,fj->fi", W[:, a], p[:, i] - p[:, a]) - (HD[i] - HD[a])
    return np.einsum("ij,fnjk,lk->fnil", C, r, C), d @ C.T * SC


def tol(n):
    """degrees a joint may be off: the more hangs on it, the less"""
    return .25 if n in ("Hips", "Waist", "Chest") else .4 if n[:3] in ("Nec", "Hea", "Thi", "Arm", "Shi", "For") or n in ("T1", "T2") else .8 if n[0] == "T" and n[1:].isdigit() or n[:4] == "Hand" else 1.4


def pack(q, d, NM):
    o = bytearray(struct.pack("<HH", len(q), len(NM))); keys = 0
    for i, n in enumerate(NM):
        a = q[:, i].copy()
        for f in range(1, len(a)): a[f] *= np.sign((a[f] * a[f - 1]).sum() + 1e-12)
        k = key.keep(a, np.radians(tol(n)) / 2, True, 120); e = d[:, i]; kd = []
        if np.abs(e).max() > .02: kd = key.keep(e.copy(), .02, False, 120)
        if np.abs(a - a[0]).max() < .0015: k = k[:1]
        o += struct.pack("<HHH", i, len(k), len(kd))
        for f in k: w, *v = a[f]; o += struct.pack("<Hhhh", int(f) | (0x8000 if w < 0 else 0), *[int(round(z * 32767)) for z in v])
        for f in kd: o += struct.pack("<Hhhh", int(f), *[int(np.clip(round(z * 256), -32768, 32767)) for z in e[f]])
        keys += len(k) + len(kd)
    return base64.b64encode(bytes(o)).decode(), keys


ref, rigs, info, reach, total = {}, "", "", "", 0
for name, who in WHO.items():
    B = json.load(open(SRC / f"{name}_bones.json")); NM = [b["n"] for b in B]; ix = {n: i for i, n in enumerate(NM)}; PA = [ix[b["p"]] if b["p"] else -1 for b in B]; HD = np.array([b["h"] for b in B]); clips = {}; row = {}
    for c in ("idle", "walk", "run", "stab" if name == "tail" else "attack", "hit", "die"):
        z = np.load(SRC / (("" if name == "tail" else name + "_") + c + "_clip.npz")); M = z["m"]; id_ = {"stab": "Strike", "attack": "Strike"}.get(c, c.title())
        if c in LOOPS: M = np.concatenate([M, M[:1]])                                     # the loop closes
        R, d = local(M, HD, PA); q = key.quats(R); text, keys = pack(q, d, NM); clips[id_] = text; row[id_] = len(M) - 1; total += len(text); ref[f"{name}_{id_}_q"], ref[f"{name}_{id_}_d"] = q, d
        if c in LOOPS[1:]: row[id_ + "Speed"] = float(z["v"]) * SC
        print(f"{who:6}{id_:7} {len(M):4} pictures {keys:5} keys {len(text) // 1024:4} KB of text")
        if id_ == "Strike":                                                               # where what strikes is
            z_ = np.load(SRC / f"{name}.npz"); b = ix[STRIKE[name]]; mine = np.unique(np.round(z_["P"][z_["k"][:, 0] == b].astype(float), 3), axis=0); h = HD[b]
            far = mine[np.argsort(-(mine[:, 0] - .4 * abs(mine[:, 2] - h[2]) if name == "young" else np.linalg.norm(mine - h, axis=1) + (10 * (mine[:, 2] > h[2]) if name == "full" else 0)))[:14]].mean(0)
            mid = mine[np.linalg.norm(mine - (h + far) / 2, axis=1).argsort()[:14]].mean(0); lines = []; lo, hi = HIT.get(name, (64, 75))
            for f in range(lo, hi + 1): m = M[f, b].astype(float); lines.append([(m[:3, :3] @ p + m[:3, 3]) @ C.T * SC for p in ((h, mid, far) if name in ("claw", "horn", "full") else (h, far))])
            out = [max(-p[2] for p in l) for l in lines]; print("   strikes as far as", np.round(out, 1), "height of the tip", np.round([l[-1][1] for l in lines], 1))
            reach += f"\t{who} = {{ Strike = {{ hit = {{ {lo}, {hi} }}, free = {FREE[name]}, frames = {len(M) - 1}, near = {{ [0] = {{\n" + "".join("\t\t{ { " + ", ".join(num(x, 1) for p in l for x in p) + " } },\n" for l in lines) + "\t} } } },\n"
    (SH / f"KoboldText{who}.lua").write_text(f"-- The movements of the kobold {who}, packed for CreatureClips. Made by tools/kobolds/mkclips.py; do not edit. KoboldClips opens it.\nreturn {{\n" + "".join("\t%s = { %s },\n" % (i, ", ".join(f'"{t[k:k + 60000]}"' for k in range(0, len(t), 60000))) for i, t in clips.items()) + "}\n")
    rb = lambda p: C @ np.asarray(p) * SC
    rigs += f"\t{who} = {{\n" + "".join(f'\t\t{b["n"]} = {{ ' + (f'parent = "{b["p"]}", ' if b["p"] else "") + f'pivot = {vec(rb(b["h"]))} }},\n' for b in B) + "\t},\n"
    info += f"\t{who} = {{ names = {{ " + ", ".join(f'"{n}"' for n in NM) + " }, frames = { " + ", ".join(f"{k} = {v}" for k, v in row.items() if "Speed" not in k) + f' }}, walk = {num(row["WalkSpeed"])}, run = {num(row["RunSpeed"])} }},\n'
(SH / "KoboldRig.lua").write_text(f"""--!strict
-- Purpose: the skeletons of the six kobolds: parent and pivot of every bone, studs from the spot on the ground under them, forward -Z.
-- Dependencies: none. Made by tools/kobolds/mkclips.py from the models; do not edit.
-- Public: KoboldRig[kobold][bone] = {{ parent, pivot }}.
local V = Vector3.new
local KoboldRig: {{ [string]: {{ [string]: {{ parent: string?, pivot: Vector3 }} }} }} = {{
{rigs}}}

return KoboldRig
""")
(SH / "KoboldClips.lua").write_text(f"""--!strict
-- Purpose: the movements of the six kobolds. The text of one kobold is only read once the first of its kind is seen.
-- Dependencies: CreatureClips, KoboldText<Kobold>. Made by tools/kobolds/mkclips.py; do not edit.
-- Public: of(kobold) -> {{ book, frames[clip], walk, run }}: walk and run are the studs a second at which those clips were made. 60 pictures a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

local INFO: {{ [string]: {{ names: {{ string }}, frames: {{ [string]: number }}, walk: number, run: number }} }} = {{
{info}}}

local KoboldClips = {{}}
local open: {{ [string]: any }} = {{}}

function KoboldClips.of(kobold: string): any
	local found = open[kobold]
	if not found then
		local info = INFO[kobold]
		found = {{ book = CLIPS.open(info.names, require(ReplicatedStorage:WaitForChild("KoboldText" .. kobold)) :: any), frames = info.frames, walk = info.walk, run = info.run }}
		open[kobold] = found
	end
	return found
end

return KoboldClips
""")
(SV / "KoboldReach.lua").write_text("""--!strict
-- Purpose: where what a kobold strikes with is, picture by picture, as CreatureReach has it for the others.
-- Dependencies: none. Made by tools/kobolds/mkclips.py from the clips; do not edit.
-- Public: KoboldReach[kobold].Strike = { hit = { from, to }, free, frames, near = { [0] = { [picture - hit[1] + 1] = lines } } }; a line is a row of x, y, z: studs from the spot on the ground under it, forward -Z.
local KoboldReach: { [string]: { [string]: { hit: { number }, free: number, frames: number, near: { [number]: { { { number } } } } } } } = {
""" + reach + "}\n\nreturn KoboldReach\n")
np.savez(SRC / "clips_ref.npz", **ref); print("all", total // 1024, "KB of text")
