"""python3 mkclips.py   The movements of motion.py, motion2.py and motion3.py -> AmariaRig, AmariaClips, AmariaText<Kind><Stage> (roblox/src/shared) and AmariaReach (src/server). /tmp/amaria_ref.npz keeps what the game should show, for check.py.
Blender's axes (forward -y, z up) become Roblox's: (x, y, z) -> (-x, z, y)."""
import base64, pathlib, struct, sys
import numpy as np
HERE = pathlib.Path(__file__).resolve().parent; sys.path[:0] = [str(HERE), str(HERE.parent / "drake")]; import key, motion3 as M
SH, SV = HERE.parents[1] / "src/shared", HERE.parents[1] / "src/server"; C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.]]); FPS = 60
LOOPS = ("Idle", "Walk", "Rest")
num = lambda x, d=2: ("%.*f" % (d, x)).rstrip("0").rstrip(".").replace("-0", "0") if abs(x) < .5 * 10 ** -d else ("%.*f" % (d, x)).rstrip("0").rstrip(".")
vec = lambda v: "V(" + ", ".join(num(x, 3) for x in v) + ")"


def tol(n, s):
    """degrees a joint may be off: the more hangs on it and the larger it is, the less"""
    return (.25 if n in ("Hips", "Chest") or n.startswith("Her") and "Hand" not in n and "Head" not in n else .8 if n[:4] in ("Hand", "Foot") or "Skirt" in n or "Hem" in n or "Tail" in n else .4) * (1 if s > 2 else 1.5)


def pack(q, d, NM, s):
    o = bytearray(struct.pack("<HH", len(q), len(NM))); keys = 0
    for i, n in enumerate(NM):
        a = q[:, i].copy()
        for f in range(1, len(a)): a[f] *= np.sign((a[f] * a[f - 1]).sum() + 1e-12)
        k = key.keep(a, np.radians(tol(n, s)) / 2, True, 120); e = d[:, i]; kd = []
        if np.abs(e).max() > .02: kd = key.keep(e.copy(), .02 if s < 3 else .03, False, 120)
        if np.abs(a - a[0]).max() < .0015: k = k[:1]
        o += struct.pack("<HHH", i, len(k), len(kd))
        for f in k: w, *v = a[f]; o += struct.pack("<Hhhh", int(f) | (0x8000 if w < 0 else 0), *[int(round(z * 32767)) for z in v])
        for f in kd: o += struct.pack("<Hhhh", int(f), *[int(np.clip(round(z * 256), -32768, 32767)) for z in e[f]])
        keys += len(k) + len(kd)
    return base64.b64encode(bytes(o)).decode(), keys


ref, rigs, info, reach, total = {}, "", "", "", 0
for (K, s), clips in M.CLIPS.items():
    who = f"{K}{s}"; B = [(n, p if p != "Root" else None, C @ h) for n, p, h, _ in M.RIG[f"{K}_{s}"] if n != "Root"]; NM = [b[0] for b in B]; ix = {n: i for i, n in enumerate(NM)}; texts, row, frames = {}, {}, {}
    for c, T in clips.items():
        n = round(T * FPS); frames[c] = n; P = np.zeros((n + 1, len(B), 3)); R = np.zeros((n + 1, len(B), 3, 3))
        for f in range(n + 1):
            F = M.frames(K, s, c, T * f / n)
            for i, b in enumerate(B): P[f, i], R[f, i] = C @ F[b[0]][0], C @ F[b[0]][1] @ C.T
        if c in LOOPS: P[-1], R[-1] = P[0], R[0]
        L, d = R.copy(), np.zeros_like(P)
        for i, (name, p, h) in enumerate(B):
            if p is None: d[:, i] = P[:, i] - h; continue
            j = ix[p]; L[:, i] = np.einsum("fji,fjk->fik", R[:, j], R[:, i]); d[:, i] = np.einsum("fji,fj->fi", R[:, j], P[:, i] - P[:, j]) - (h - B[j][2])
        q = key.quats(L); text, keys = pack(q, d, NM, s); texts[c] = text; total += len(text); ref[f"{who}_{c}_P"], ref[f"{who}_{c}_R"] = P, R
    lo, hi = [round(x * FPS) for x in M.HITS[K, s]]; n = frames["Strike"]; lines = []; thick = None
    for f in range(lo, hi + 1):
        S = M.strikes(K, s, min(max(clips["Strike"] * f / n, M.HITS[K, s][0]), M.HITS[K, s][1])); out = []; thick = min([r for *_, r in S] or [thick])
        for a, b, r in S: # one thicker than the rest is two lines beside each other
            for o in ((0,) if r < thick + .25 else (-(r - thick), r - thick)): out.append([C @ (p + np.array((o, 0, 0))) for p in (a, b)])
        lines.append(out)
    free = n - 12; reach += f"\t{who} = {{ thick = {num(thick)}, Strike = {{ hit = {{ {lo}, {hi} }}, free = {free}, frames = {n}, near = {{ [0] = {{\n" + "".join("\t\t{ " + ", ".join("{ " + ", ".join(num(x, 1) for p in l for x in p) + " }" for l in o) + (" " if o else "") + "},\n" for o in lines) + "\t} } } },\n"
    (SH / f"AmariaText{who}.lua").write_text(f"-- The movements of {who}, packed for CreatureClips. Made by tools/amaria/mkclips.py; do not edit. AmariaClips opens it.\nreturn {{\n" + "".join("\t%s = { %s },\n" % (i, ", ".join(f'"{t[k:k + 60000]}"' for k in range(0, len(t), 60000))) for i, t in texts.items()) + "}\n")
    print(f"{who:8}{sum(map(len, texts.values())) // 1024:4} KB of text, strikes {lo} to {hi} of {n}, {num(thick)} thick")
    rigs += f"\t{who} = {{\n" + "".join(f"\t\t{n} = {{ " + (f'parent = "{p}", ' if p else "") + f"pivot = {vec(h)}" + (f", tip = {vec(C @ M.TAIL[f'{K}_{s}'][n])}" if n.startswith("Pull") and n.endswith("_3") else "") + " },\n" for n, p, h in B) + "\t},\n"
    fd = M.fades(K, s); info += f"\t{who} = {{\n\t\tnames = {{ " + ", ".join(f'"{n}"' for n in NM) + " },\n\t\tframes = { " + ", ".join(f"{k} = {v}" for k, v in frames.items()) + f" }}, walk = {num(M.SPEED[K, s])},\n\t\tfades = {{ " + ", ".join(f'{k or "Body"} = {{ {num(v[0])}, {num(v[1])} }}' for k, v in fd.items()) + " },\n\t},\n"
(SH / "AmariaRig.lua").write_text(f"""--!strict
-- Purpose: the skeletons of Amaria's corrupted people, by kind and stage: parent and pivot of every bone (tip: where a strand ends), studs from the spot on the ground under them, forward -Z.
-- Dependencies: none. Made by tools/amaria/mkclips.py; do not edit.
-- Public: AmariaRig[kind and stage][bone] = {{ parent, pivot, tip? }}.
local V = Vector3.new
local AmariaRig: {{ [string]: {{ [string]: {{ parent: string?, pivot: Vector3, tip: Vector3? }} }} }} = {{
{rigs}}}

return AmariaRig
""")
(SH / "AmariaClips.lua").write_text(f"""--!strict
-- Purpose: the movements of Amaria's corrupted people. The text of one of them is only read once the first of its kind and stage is seen.
-- Dependencies: CreatureClips, AmariaText<Kind><Stage>. Made by tools/amaria/mkclips.py; do not edit.
-- Public: of(who) -> {{ book, frames[clip], walk, fades }}: walk = studs a second at which the clip Walk was made; fades[part] = seconds into the clip Die from and to which that part goes (Body: what has no name of its own). 60 pictures a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any

type Info = {{ names: {{ string }}, frames: {{ [string]: number }}, walk: number, fades: {{ [string]: {{ number }} }} }}
local INFO: {{ [string]: Info }} = {{
{info}}}

local AmariaClips = {{}}
local open: {{ [string]: any }} = {{}}

function AmariaClips.of(who: string): any
	local found = open[who]
	if not found then
		local info = INFO[who]
		found = {{ book = CLIPS.open(info.names, require(ReplicatedStorage:WaitForChild("AmariaText" .. who)) :: any), frames = info.frames, walk = info.walk, fades = info.fades }}
		open[who] = found
	end
	return found
end

return AmariaClips
""")
(SV / "AmariaReach.lua").write_text("""--!strict
-- Purpose: where what Amaria's corrupted people strike with is, picture by picture, as CreatureReach has it for the others: the same arms, strands and bodies that are seen, and only while they come down.
-- Dependencies: AmariaRestMotion. Made by tools/amaria/mkclips.py from the clips; do not edit.
-- Public: AmariaReach[who] = { thick, Strike = { hit = { from, to }, free, frames, near = { [0] = { [picture - hit[1] + 1] = lines } } } }; a line is a row of x, y, z: studs from the spot on the ground under it, forward -Z; thick: studs round a line.
local AmariaReach: { [string]: any } = {
""" + reach + '}\n\nlocal REST = require(game:GetService("ReplicatedStorage"):WaitForChild("AmariaRestMotion")) :: any -- "to rest" is worked out, not baked\nfor stage in REST.Stages do AmariaReach["Rest" .. stage] = REST.reach(stage) end\n\nreturn AmariaReach\n')
np.savez_compressed("/tmp/amaria_ref.npz", **ref); print("all", total // 1024, "KB of text")
