"""python3 mkclips.py MODELS BASE   The wolf form's film clips (his_<clip>_clip.npz, anim.py) -> WolfClips, WolfTextHis, WolfTextHers and WolfReach in roblox/src.
BASE: a checkout of the creature base (PR 73), for its tools/drake/key.py. wolf_ref.npz in MODELS keeps what the game should show, for run.py look."""
import base64, json, pathlib, struct, sys
import numpy as np
SRC, BASE = map(pathlib.Path, sys.argv[1:3]); sys.path.insert(0, str(BASE / "roblox/tools/drake")); import key
ROOT = pathlib.Path(__file__).resolve().parents[2]; SH, SV = ROOT / "src/shared", ROOT / "src/server"
SC = 1 / 2.5; C = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0.]])                         # x ahead, y left, z up -> right, up, back
WHO = {"his": "His", "hers": "Hers"}; LOOPS = ("idle", "walk", "run"); CLIPS = ("idle", "walk", "run", "howl", "rake", "bite", "hit", "die")
# what strikes: bones whose skin it is, pictures from..to (claws on their way down and across; jaws as they shut), when it may begin something else: he stands long after a blow, she is soon away
STRIKES = dict(rake=(("HandR", "Index2R", "Middle2R", "Ring2R", "Little2R"), 70, 82), bite=(("Head", "Jaw"), 69, 74)); FREE = dict(his=166, hers=124)
num = lambda x, d=2: (lambda s: "0" if s in ("-0", "") else s)(("%.*f" % (d, x)).rstrip("0").rstrip("."))


def local(M, HD, PA):
    """what every joint does against its parent: turns and shifts, Roblox axes and studs"""
    W = M[:, :, :3, :3].astype(float); p = np.einsum("fnij,nj->fni", W, HD) + M[:, :, :3, 3]; r, d = np.empty_like(W), np.empty_like(p)
    for i, a in enumerate(PA):
        if a < 0: r[:, i], d[:, i] = W[:, i], p[:, i] - HD[i]
        else: r[:, i] = np.einsum("fji,fjk->fik", W[:, a], W[:, i]); d[:, i] = np.einsum("fji,fj->fi", W[:, a], p[:, i] - p[:, a]) - (HD[i] - HD[a])
    return np.einsum("ij,fnjk,lk->fnil", C, r, C), d @ C.T * SC


def tol(n):
    """degrees a joint may be off: the more hangs on it, the less"""
    return .25 if n in ("Hips", "Waist", "Chest") else .35 if n[:5] in ("Thigh", "Shin" + n[-1:]) or n[:3] in ("Nec", "Hea", "Cla") else .5 if n[:3] in ("Arm", "For", "Foo") else .9 if n[0] == "T" and n[1:].isdigit() or n[:4] == "Hand" else 1.6


def pack(q, d, NM):
    o = bytearray(struct.pack("<HH", len(q), len(NM))); keys = 0
    for i, n in enumerate(NM):
        a = q[:, i].copy()
        for f in range(1, len(a)): a[f] *= np.sign((a[f] * a[f - 1]).sum() + 1e-12)
        k = key.keep(a, np.radians(tol(n)) / 2, True, 120); e = d[:, i]; kd = key.keep(e.copy(), .02, False, 120) if np.abs(e).max() > .02 else []
        if np.abs(a - a[0]).max() < .0015: k = k[:1]
        o += struct.pack("<HHH", i, len(k), len(kd))
        for f in k: w, *v = a[f]; o += struct.pack("<Hhhh", int(f) | (0x8000 if w < 0 else 0), *[int(round(z * 32767)) for z in v])
        for f in kd: o += struct.pack("<Hhhh", int(f), *[int(np.clip(round(z * 256), -32768, 32767)) for z in e[f]])
        keys += len(k) + len(kd)
    return base64.b64encode(bytes(o)).decode(), keys


ref, info, reach, total = {}, "", "", 0
for name, who in WHO.items():
    B = json.load(open(SRC / f"{name}_bones.json")); NM = [b["n"] for b in B]; ix = {n: i for i, n in enumerate(NM)}; PA = [ix[b["p"]] if b["p"] else -1 for b in B]; HD = np.array([b["h"] for b in B]); texts, row, rows = {}, {}, ""
    z = np.load(SRC / f"{name}.npz"); P, main = z["P"].astype(float), z["k"][np.arange(len(z["k"])), z["w"].argmax(1)]
    for c in CLIPS:
        n = np.load(SRC / f"{name}_{c}_clip.npz"); M = n["m"]; id_ = c.title()
        if c in LOOPS: M = np.concatenate([M, M[:1]])                                     # the loop closes
        R, d = local(M, HD, PA); q = key.quats(R); texts[id_], keys = pack(q, d, NM); row[id_] = len(M) - 1; total += len(texts[id_]); ref[f"{who}_{id_}_q"], ref[f"{who}_{id_}_d"] = q, d
        if c in LOOPS[1:]: row[id_ + "Speed"] = float(n["v"]) * SC
        print(f"{who:5}{id_:6} {len(M):4} pictures {keys:5} keys {len(texts[id_]) // 1024:4} KB of text")
        if c in STRIKES:                                                                  # where what strikes is, read off the finished movement: from the joint to the tip of every claw, or along both jaws
            (bones, lo, hi), free = STRIKES[c], FREE[name]; tips = []
            for b in bones[1:] if c == "rake" else bones:
                mine = P[main == ix[b]]; far = mine[np.argsort(-(np.linalg.norm(mine - HD[ix[b]], axis=1) if c == "rake" else mine[:, 0]))[:12]].mean(0); tips.append((ix[b], far))
            lines = []
            for f in range(lo, hi + 1):
                at = lambda b, p: (M[f, b, :3, :3].astype(float) @ p + M[f, b, :3, 3]) @ C.T * SC
                lines.append([(at(ix["HandR"], HD[ix["HandR"]]), at(b, t)) for b, t in (tips[0], tips[2], tips[3])] if c == "rake" else [(at(b, HD[b] if b == ix["Jaw"] else HD[b] + [1, 0, 0]), at(b, t)) for b, t in tips])
            a = np.array(lines); print("   reaches ahead %.1f studs, from %.1f to %.1f across, height %.1f to %.1f" % (-a[..., 2].min(), a[:, :, 1, 0].max(), a[:, :, 1, 0].min(), a[:, :, 1, 1].max(), a[:, :, 1, 1].min()))
            rows += f"\t\t{id_} = {{ hit = {{ {lo}, {hi} }}, free = {free}, frames = {len(M) - 1}, near = {{ [0] = {{\n" + "".join("\t\t\t{ " + ", ".join("{ " + ", ".join(num(x, 1) for p in l for x in p) + " }" for l in ls) + " },\n" for ls in lines) + "\t\t} } },\n"
    reach += f"\t{who} = {{\n{rows}\t}},\n"
    body = f"-- The movements of the wolf form ({name}), packed for CreatureClips. Made by tools/wolfform/mkclips.py; do not edit. WolfClips opens it.\nreturn {{\n" + "".join("\t%s = { %s },\n" % (i, ", ".join(f'"{t[k:k + 60000]}"' for k in range(0, len(t), 60000))) for i, t in texts.items()) + "}\n"
    assert len(body) < 199000, "a script holds 200,000 characters: %d" % len(body)
    (SH / f"WolfText{who}.lua").write_text(body)
    info += f"\t{who} = {{ names = {{ " + ", ".join(f'"{n}"' for n in NM) + " }, frames = { " + ", ".join(f"{k} = {v}" for k, v in row.items() if "Speed" not in k) + f' }}, walk = {num(row["WalkSpeed"])}, run = {num(row["RunSpeed"])} }},\n'
(SH / "WolfClips.lua").write_text(f"""--!strict
-- Purpose: the movements of the wolf form, his and hers. The text of one is only read once the first of its kind is seen.
-- Dependencies: CreatureClips, WolfTextHis, WolfTextHers. Made by tools/wolfform/mkclips.py; do not edit.
-- Public: of("His" | "Hers") -> {{ book, frames[clip], walk, run }}: walk and run are the studs a second at which those clips were made. 60 pictures a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

local INFO: {{ [string]: {{ names: {{ string }}, frames: {{ [string]: number }}, walk: number, run: number }} }} = {{
{info}}}

local WolfClips = {{}}
local open: {{ [string]: any }} = {{}}

function WolfClips.of(who: string): any
	local found = open[who]
	if not found then
		local info = INFO[who]
		found = {{ book = CLIPS.open(info.names, require(ReplicatedStorage:WaitForChild("WolfText" .. who)) :: any), frames = info.frames, walk = info.walk, run = info.run }}
		open[who] = found
	end
	return found
end

return WolfClips
""")
(SV / "WolfReach.lua").write_text("""--!strict
-- Purpose: where the claws and the jaws of the wolf form are, picture by picture, while they strike; as CreatureReach has it for the others.
-- Dependencies: none. Made by tools/wolfform/mkclips.py from the clips; do not edit.
-- Public: WolfReach["His" | "Hers"].Rake, .Bite = { hit = { from, to }, free, frames, near = { [0] = { [picture - hit[1] + 1] = lines } } }; a line is a row of x, y, z: studs from the spot on the ground under it, forward -Z.
local WolfReach: { [string]: { [string]: { hit: { number }, free: number, frames: number, near: { [number]: { { { number } } } } } } } = {
""" + reach + "}\n\nreturn WolfReach\n")
np.savez(SRC / "wolf_ref.npz", **ref); print("all", total // 1024, "KB of text")
