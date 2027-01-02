"""Sculpts an animal to hunt as one skin over its bones. python3 sculpt.py NAME OUT   (NAME: deer, boar, wolf: the module of that name, whose BEAST says what it is made of)
Writes NAME.npz (near and far: points, triangles, colours, clear share, weights, which triangles are skin, given normals) and <Name>Rig.lua.
Drawn x ahead, y left, z up, from the spot on the ground under it, in units of `unit` studs; written in studs in the game's axes (ahead = -Z). Needs numpy, scipy, scikit-image, bpy."""
import importlib, sys, numpy as np
from pathlib import Path
from skimage.measure import marching_cubes
from scipy.spatial import cKDTree
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def cone(P, a, b, ra, rb, flat=(1, 1, 1)):
    a = np.array(a, float); b = np.array(b, float); d = b - a; t = np.clip(((P - a) @ d) / (d @ d), 0, 1); return np.linalg.norm((P - a - t[..., None] * d) / np.array(flat), axis=-1) - (ra + (rb - ra) * t)
def ell(P, c, r, pitch=0):
    q = P - np.array(c, float); co, s = np.cos(pitch), np.sin(pitch); q = np.stack([q[..., 0] * co + q[..., 2] * s, q[..., 1], -q[..., 0] * s + q[..., 2] * co], -1) / np.array(r, float); return (np.linalg.norm(q, axis=-1) - 1) * min(r)
e = lambda c, r, p=0: (lambda P: ell(P, c, r, p)); c = lambda a, b, ra, rb, fl=(1, 1, 1): (lambda P: cone(P, a, b, ra, rb, fl))
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
def soft(W, F, times):
    for _ in range(times):
        S = W.copy(); n = np.ones(len(W))
        for a, b in ((0, 1), (1, 2), (2, 0)):
            for x, y in ((a, b), (b, a)): np.add.at(S, F[:, x], W[F[:, y]]); np.add.at(n, F[:, x], 1)
        W = S / n[:, None]
    return W
def tube(pts, rad, n):
    V = []; F = []
    for i, (p, r) in enumerate(zip(pts, rad)):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; d = d / np.linalg.norm(d); u = np.cross(d, (.3, .2, .9)); u /= np.linalg.norm(u); w = np.cross(d, u); V += [p + r * (np.cos(a) * u + np.sin(a) * w) for a in np.linspace(0, 2 * np.pi, n, False)]
    for i in range(len(pts) - 1):
        for j in range(n): a, b, c_, d_ = i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j; F += [(a, c_, b), (a, d_, c_)]
    return np.array(V), np.array(F)[:, ::-1]
def ball(o, r, s):                                                                # an eye: r = along x, y, z; s = its side
    g = np.linspace(0, np.pi, 5); k = np.linspace(0, 2 * np.pi, 8, False); p = np.array([(r[0] * np.sin(a) * np.cos(b), r[1] * np.cos(a) * s, r[2] * np.sin(a) * np.sin(b)) for a in g for b in k]) + np.array(o, float)
    q = [(i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) * 8 + (j + 1) % 8, (i + 1) * 8 + j) for i in range(4) for j in range(8)]; T = np.array([t for a, b, c1, d in q for t in ((a, b, c1), (a, c1, d))]); return p, (T if s > 0 else T[:, ::-1])
def blob(m, at, r, edge=.35):                                                      # 1 inside a soft egg on both sides of the body, 0 outside
    return np.clip((1 + edge / 2 - np.linalg.norm((np.c_[m[:, 0], abs(m[:, 1]), m[:, 2]] - at) / r, axis=1)) / edge, 0, 1)
class Paint:
    """colour over colour, and how much of it covers the coat's own colour (0 = all coat): so any rare coat is one Color"""
    def __init__(self, n, under): self.C = np.tile(rgb(under), (n, 1)); self.A = np.zeros(n)
    def over(self, w, col, a): w = np.clip(w, 0, 1) * a; k = w / np.maximum(w + self.A * (1 - w), 1e-9); self.C[:] = self.C * (1 - k[:, None]) + rgb(col) * k[:, None]; self.A[:] = self.A + w - self.A * w
class Beast:
    half = .9                                                                      # no skin lies further out than this (side)
    """bones: name -> (parent, place); parts: (bone, shape, softness); box: where to look for the skin; fine(V): 0..1, what keeps more triangles; coat(places, normals) -> colour, cover;
    extras(beast, near, V, F, W) -> dicts V, F, C, A and bone or W, N (normals, if given); near/far = (grid, triangles); loose: parts cut apart from the skin (a jaw that opens), hair: export.py"""
    def __init__(s, name, unit, bones, parts, box, fine, coat, extras, near, far, loose=(), hair=None, more=None):
        s.name, s.unit, s.bones, s.parts, s.box, s.fine, s.coat, s.extras, s.sizes, s.loose, s.hair, s.more = name, unit, bones, parts, box, fine, coat, extras, {"Near": near, "Far": far}, set(loose), hair or {}, more or {}
        if "Spine" in bones:                                                      # four legs: what makes it live, beside what its module names
            at = lambda n: np.array(bones[n][1], float); mid = lambda a, b, u=.5: tuple(at(a) + (at(b) - at(a)) * u); order = {}
            extra = {"Loin": ("Hips", mid("Hips", "Spine")), "Nape": ("Neck", mid("Neck", "Neck2")), "FlankL": ("Spine", tuple(at("Spine") + (0, .4, -.4))), "FlankR": ("Spine", tuple(at("Spine") + (0, -.4, -.4))), "LidL": ("Head", tuple(at("Head") + (.3, .2, .2))), "LidR": ("Head", tuple(at("Head") + (.3, -.2, .2)))}
            for n, (p_, place) in bones.items():
                if n == "Spine": order["Loin"] = extra["Loin"]; p_ = "Loin"
                if n == "Neck2": order["Nape"] = extra["Nape"]; p_ = "Nape"
                order[n] = (p_, place)
            s.bones = bones = order | {k: v for k, v in extra.items() if k not in order}
        s.NM = list(bones); s.heads = np.array([bones[n][1] for n in s.NM], float)
    def skin(s, h, parts):
        lo, hi = (np.array(b, float) for b in s.box); ax = [np.arange(lo[i], hi[i], h) for i in range(3)]; P = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype("f4"); D = None
        for _, f, k in parts: d = f(P); D = d if D is None else smin(D, d, k)
        V, F, _, _ = marching_cubes(D, 0, spacing=(h,) * 3); return V + lo, F[:, ::-1]                                             # inside out until thinned() turns it
    def weights(s, V, parts):
        D = np.full((len(V), len(s.NM)), 9.)
        for b, f, _ in parts: i = s.NM.index(b); D[:, i] = np.minimum(D[:, i], f(V))
        W = np.exp(-np.clip(D, -.35, 9) * 9 * (s.unit / .737))
        for i, n in enumerate(s.NM):                                              # no limb pulls at the other side
            if n[-1] in "LR" and n != "Jaw": W[:, i] *= np.clip(.5 + V[:, 1] * (1 if n[-1] == "L" else -1) / .3, 0, 1)
        return W / W.sum(1, keepdims=True)
    def thinned(s, V, F, W, n):
        import bpy
        me = bpy.data.meshes.new("d"); me.from_pydata(V.tolist(), [], F.tolist()); o = bpy.data.objects.new("d", me); bpy.context.scene.collection.objects.link(o)
        g = o.vertex_groups.new(name="k")
        for i, a in enumerate(s.fine(V)): g.add([i], float(1 - .75 * min(a, 1)), "REPLACE")
        m = o.modifiers.new("d", "DECIMATE"); m.ratio = n / len(F); m.vertex_group = "k"; m.vertex_group_factor = 1; m.use_collapse_triangulate = True; x = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); x.calc_loop_triangles()
        v = np.array([a.co[:] for a in x.vertices]); t = np.array([a.vertices[:] for a in x.loop_triangles])[:, ::-1]; bpy.data.objects.remove(o); d, k = cKDTree(V).query(v, k=4); w = 1 / (d + 1e-4); return v, t, (W[k] * (w / w.sum(1, keepdims=True))[..., None]).sum(1)
    def side(s, x, z):                                                            # how far out the skin lies there
        P = np.stack([np.full(400, x), np.linspace(s.half, 0, 400), np.full(400, z)], -1); D = None
        for b, f, k in s.parts:
            if b not in s.loose: d = f(P); D = d if D is None else smin(D, d, k)
        return float(P[np.argmax(D < 0), 1])
    def on(s, bone, n): W = np.zeros((n, len(s.NM))); W[:, s.NM.index(bone)] = 1; return W
    def locks(s, V, F, W, where, n, long, wide, flow, lift, seed, tint=.22, tips=None):
        """locks of hair that lie along the skin: where(p, normal) = how likely, flow(p) = which way they run, lift = how far the tips stand off"""
        r = np.random.default_rng(seed); f = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); area = np.linalg.norm(f, axis=1); m = V[F].mean(1); vn = np.zeros_like(V); [np.add.at(vn, F[:, i], f) for i in range(3)]; vn = unit(vn)
        p = area * np.clip(where(m, unit(f)), 0, 1); k = r.choice(len(F), n * 6, p=p / p.sum()); b = r.dirichlet((1, 1, 1), n * 6); q = (V[F[k]] * b[..., None]).sum(1); keep = [0]; d = np.linalg.norm(q - q[0], axis=1)
        for _ in range(n - 1): i = int(d.argmax()); keep.append(i); d = np.minimum(d, np.linalg.norm(q - q[i], axis=1))                                  # spread evenly
        q, k, b = q[keep], k[keep], b[keep]; N = unit((vn[F[k]] * b[..., None]).sum(1)); w = (W[F[k]] * b[..., None]).sum(1); L = np.array(long(q) if callable(long) else np.full(n, long)) * r.uniform(.75, 1.25, n); B = L * wide
        a = flow(q) + r.normal(0, .12, (n, 3)); a = unit(unit(a - (a * N).sum(1, keepdims=True) * N) + N * lift); side = unit(np.cross(N, a)); q = q - N * .035 / s.unit * .74
        P = np.stack([q - side * B[:, None] / 2, q + side * B[:, None] / 2, q + N * B[:, None] * .5 + a * B[:, None] * .2, q + a * L[:, None]], 1); T = np.array([(2, 0, 3), (1, 2, 3), (0, 1, 3)])[None] + np.arange(n)[:, None, None] * 4
        C, A = s.coat(q, N); t = r.uniform(-tint * .6, tint, n); w2 = abs(t); col = np.where((t > 0)[:, None], rgb("#17100b"), rgb("#f4e6cc")); cov = w2 + A * (1 - w2); C = (col * w2[:, None] + C * (A * (1 - w2))[:, None]) / np.maximum(cov, 1e-9)[:, None]
        w = np.repeat(w, 4, 0)
        if tips:                                                                  # the tips hang on bones of their own (bone -> that of the bristles), so they can be raised
            for a_, b_ in tips.items(): i, j = s.NM.index(a_), s.NM.index(b_); w[3::4, j] += w[3::4, i]; w[3::4, i] = 0
        NN = unit(np.stack([N - side * .35, N + side * .35, N, N + a * .2], 1))
        return dict(V=P.reshape(-1, 3), F=T.reshape(-1, 3), C=np.repeat(C, 3, 0), A=np.repeat(cov, 3), W=w, N=NN.reshape(-1, 3))
    def lidded(s, extras, near):                                                  # over each eye (a ball of 64 on the head) a lid, drawn back into the skull until it blinks
        for x in extras:
            yield x
            if near and "LidL" in s.bones and x.get("bone") == "Head" and len(x["F"]) == 64:
                o = x["V"].mean(0); k = 1 if o[1] > 0 else -1; yield dict(V=o + (x["V"] - o) * 1.14 - (0, k * .12 / s.unit, 0), F=x["F"], C=np.tile(rgb("#3a2b1f"), (64, 1)), A=np.full(64, .6), bone="LidL" if k > 0 else "LidR")
    def living(s, V, W):
        """the joints that only make a bend rounder (Loin, Nape) and the flanks that breathe: they take their share of the skin from their neighbours"""
        if "Loin" not in s.bones: return W
        W = W.copy(); at = lambda n: np.array(s.bones[n][1], float); ix = s.NM.index; x = V[:, 0]
        def chain(names, t, edge):                                                # t: how far along; each joint has the skin from its own turn to the next one's
            sum_ = W[:, [ix(n) for n in names]].sum(1); place = t[1]; on = np.ones(len(V))
            for i in range(len(names) - 1, 0, -1): u = np.clip((t[0] - place[i]) / edge + .5, 0, 1); u = u * u * (3 - 2 * u); W[:, ix(names[i])] = sum_ * on * u; on = on * (1 - u)
            W[:, ix(names[0])] = sum_ * on
        names = ["Hips", "Loin", "Spine", "Chest"]; chain(names, (x, [at(n)[0] for n in names]), .9 * (at("Chest") - at("Hips"))[0] / 3)
        d = at("Head") - at("Neck"); L = np.linalg.norm(d); d /= L; names = ["Neck", "Nape", "Neck2"]; chain(names, ((V - at("Neck")) @ d, [float((at(n) - at("Neck")) @ d) for n in names]), L * .3)
        m = (at("Loin") + at("Chest")) / 2; r = (at("Chest") - at("Hips"))[0]; half = s.side(m[0], m[2] - .1 * r); q = np.stack([(x - m[0]) / (.62 * r), (abs(V[:, 1]) - half) / (half * .75), (V[:, 2] - m[2] + .16 * r) / (.36 * r)], 1); k = np.clip(1.15 - np.linalg.norm(q, axis=1), 0, .8); k = k * k * (3 - 2 * k)
        trunk = [ix(n) for n in ("Hips", "Loin", "Spine", "Chest")]
        for n, sign in (("FlankL", 1), ("FlankR", -1)): h = k * (V[:, 1] * sign > 0); take = W[:, trunk] * h[:, None]; W[:, trunk] -= take; W[:, ix(n)] += take.sum(1)
        return W
    def made(s, d):
        h, tris = s.sizes[d]; out = []; loose = [p for p in s.parts if p[0] in s.loose]; main = [p for p in s.parts if p[0] not in s.loose]
        for parts, share in ((main, 1), (loose, None)):
            if not parts: continue
            V, F = s.skin(h * (1 if share else .6), parts); W = soft(s.weights(V, main if share else parts), F, 3); V, F, W = s.thinned(V, F, W, tris if share else max(90 if d == "Far" else 320, 1)); W = s.living(V, W) if share else W; n = unit(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])); C, A = s.coat(V[F].mean(1), n, *(() if share else ("jaw",)))
            out.append(dict(V=V, F=F, W=W, C=C, A=A, S=np.ones(len(F), int) if share else np.full(len(F), 2)))
        for x in s.lidded(s.extras(s, d == "Near", out[0]["V"], out[0]["F"], out[0]["W"]), d == "Near"): out.append(dict(x, W=x["W"] if "W" in x else s.on(x["bone"], len(x["V"])), A=x.get("A", np.ones(len(x["F"]))), S=np.zeros(len(x["F"]), int)))
        if d == "Near": s.own = {k: f(s, out[0]["V"], out[0]["F"], out[0]["W"]) for k, f in s.more.items()}         # pieces only some wear: no picture, one colour
        b = 0
        for x in out: x["F"] = x["F"] + b; b += len(x["V"]); x["N"] = x["N"] if "N" in x else np.zeros_like(x["V"])
        return {k: np.concatenate([x[k] for x in out]) for k in "VFWCASN"}
    def write(s, out):
        import bpy; bpy.ops.wm.read_factory_settings(use_empty=True); out = Path(out); out.mkdir(parents=True, exist_ok=True); z = {}; SC = s.unit
        for d in ("Near", "Far"): m = s.made(d); m["V"] = m["V"] * SC; z |= {d + k: a for k, a in m.items()}; [z.update({n + k: a * SC if k == "V" else a for k, a in x.items()}) for n, x in (s.own.items() if d == "Near" else ())]; print(s.name, d, len(m["F"]), "triangles", len(m["V"]), "points")
        np.savez_compressed(out / f"{s.name.lower()}.npz", bones=s.NM, heads=s.heads * SC, parents=[s.bones[n][0] or "" for n in s.NM], **z)
        t = lambda p: "Vector3.new(%.4g, %.4g, %.4g)" % tuple(SC * v for v in (-p[1], p[2], -p[0])); here = s.name.lower()
        (out / f"{s.name}Rig.lua").write_text(f"--!strict\n-- Purpose: the {here}'s bones, in studs from the spot on the ground under it. Generated by roblox/hunting/animals/sculpt.py from {here}.py; do not edit.\n-- Dependencies: none.\n-- Public: Parts (as BoneRig reads them).\nreturn {{\n\tParts = {{\n"
            + "".join('\t\t%s = { %spivot = %s, centre = %s },\n' % (n, 'parent = "%s", ' % s.bones[n][0] if s.bones[n][0] else "", t(s.bones[n][1]), t(s.bones[n][1])) for n in s.NM) + "\t},\n}\n")
def beast(name): sys.path.insert(0, str(Path(__file__).resolve().parent)); return importlib.import_module(name.lower()).BEAST
if __name__ == "__main__": sys.modules["sculpt"] = sys.modules["__main__"]; beast(sys.argv[1]).write(sys.argv[2])
