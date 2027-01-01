"""The deer as one skin over 27 bones. python3 deer.py OUT   writes deer.npz (near and far: points, triangles, colours, clear share, weights) and DeerRig.lua.
Drawn in units of .737 stud, x ahead, y left, z up, from the spot on the ground under it; written in studs in the game's axes (ahead = -Z). Needs numpy, scipy, scikit-image, bpy."""
import sys, numpy as np
from pathlib import Path
from skimage.measure import marching_cubes
from scipy.spatial import cKDTree
SC = .737
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def cone(P, a, b, ra, rb, flat=(1, 1, 1)):
    a = np.array(a, float); b = np.array(b, float); d = b - a; t = np.clip(((P - a) @ d) / (d @ d), 0, 1); return np.linalg.norm((P - a - t[..., None] * d) / np.array(flat), axis=-1) - (ra + (rb - ra) * t)
def ell(P, c, r, pitch=0):
    q = P - np.array(c, float); co, s = np.cos(pitch), np.sin(pitch); q = np.stack([q[..., 0] * co + q[..., 2] * s, q[..., 1], -q[..., 0] * s + q[..., 2] * co], -1) / np.array(r, float); return (np.linalg.norm(q, axis=-1) - 1) * min(r)

# bone -> (its parent, where it turns)
B = {"Hips": (None, (-1.75, 0, 5.3)), "Spine": ("Hips", (-.5, 0, 5.45)), "Chest": ("Spine", (.75, 0, 5.3)), "Neck": ("Chest", (1.95, 0, 5.6)), "Neck2": ("Neck", (2.6, 0, 6.65)), "Head": ("Neck2", (3.1, 0, 7.65)),
     "Jaw": ("Head", (3.3, 0, 7.5)), "Tail": ("Hips", (-3.0, 0, 5.75))}
for n, s in (("L", 1), ("R", -1)):
    B |= {"Ear" + n: ("Head", (2.98, .36 * s, 8.02)), "Arm" + n: ("Chest", (1.25, .5 * s, 5.0)), "Fore" + n: ("Arm" + n, (1.05, .58 * s, 3.95)), "Cannon" + n: ("Fore" + n, (1.3, .58 * s, 2.15)), "Hoof" + n: ("Cannon" + n, (1.3, .58 * s, .6)),
          "Thigh" + n: ("Hips", (-1.95, .5 * s, 5.0)), "Shin" + n: ("Thigh" + n, (-1.5, .62 * s, 3.55)), "Hock" + n: ("Shin" + n, (-2.55, .6 * s, 2.3)), "Foot" + n: ("Hock" + n, (-2.35, .6 * s, .6))}
NM = list(B); HEAD = np.array([B[n][1] for n in NM], float)
PARTS = []                                                                        # bone, shape, how softly it joins
def add(bone, f, k=.3): PARTS.append((bone, f, k))
e = lambda c, r, p=0: (lambda P: ell(P, c, r, p)); c = lambda a, b, ra, rb, fl=(1, 1, 1): (lambda P: cone(P, a, b, ra, rb, fl))
add("Chest", e((1.15, 0, 4.95), (1.3, .84, 1.28), -.12)); add("Chest", e((.95, 0, 5.75), (.95, .42, .5), -.1), .4); add("Spine", e((-.35, 0, 5.05), (1.6, .8, .98), .03), .6)
add("Hips", e((-1.95, 0, 5.2), (1.2, .82, 1.02), .12), .6); add("Chest", e((1.95, 0, 4.75), (.5, .5, .75), .3), .4)
add("Neck", c((1.75, 0, 5.35), (2.55, 0, 6.6), .84, .58, (1, .72, 1)), .5); add("Neck2", c((2.5, 0, 6.5), (3.05, 0, 7.6), .56, .42, (1, .78, 1)), .3); add("Neck", c((2.3, 0, 5.3), (2.85, 0, 6.35), .42, .36, (1, .7, 1)), .35)
add("Head", e((3.2, 0, 7.87), (.5, .38, .42), -.25), .25); add("Head", c((3.4, 0, 7.8), (4.3, 0, 7.36), .31, .19, (1, .82, 1)), .22); add("Head", e((4.38, 0, 7.33), (.19, .19, .17)), .1); add("Jaw", c((3.35, 0, 7.52), (4.2, 0, 7.2), .17, .11, (1, .9, 1)), .1)
add("Tail", c((-2.95, 0, 5.75), (-3.4, 0, 5.15), .24, .13, (1, .8, 1)), .15)
for n, s in (("L", 1), ("R", -1)):
    add("Arm" + n, c((1.2, .42 * s, 5.1), (1.05, .58 * s, 4.0), .6, .36, (1, .62, 1)), .3); add("Fore" + n, c((1.05, .58 * s, 4.05), (1.28, .58 * s, 2.3), .33, .175), .14); add("Fore" + n, e((1.3, .58 * s, 2.18), (.2, .19, .26)), .08)
    add("Cannon" + n, c((1.3, .58 * s, 2.1), (1.3, .58 * s, .72), .145, .125), .06); add("Cannon" + n, e((1.27, .58 * s, .66), (.18, .17, .18)), .06)
    add("Hoof" + n, c((1.32, .58 * s, .6), (1.46, .58 * s, .3), .14, .16), .05)
    add("Thigh" + n, c((-1.95, .42 * s, 5.0), (-1.6, .6 * s, 3.75), .88, .46, (1, .62, 1)), .35); add("Shin" + n, c((-1.55, .62 * s, 3.65), (-2.48, .6 * s, 2.42), .42, .19, (1, .8, 1)), .16); add("Shin" + n, e((-2.62, .6 * s, 2.42), (.18, .15, .26), .3), .1)
    add("Hock" + n, c((-2.52, .6 * s, 2.35), (-2.36, .6 * s, .72), .165, .125), .07); add("Hock" + n, e((-2.38, .6 * s, .66), (.18, .17, .18)), .06); add("Foot" + n, c((-2.34, .6 * s, .6), (-2.2, .6 * s, .3), .14, .16), .05)
    for t in (1, -1):                                                             # two toes
        add("Hoof" + n, c((1.48, (.58 + .09 * t) * s, .3), (1.66, (.58 + .07 * t) * s, .1), .12, .1, (1, .8, 1)), .03); add("Foot" + n, c((-2.18, (.6 + .09 * t) * s, .3), (-2.0, (.6 + .07 * t) * s, .1), .12, .1, (1, .8, 1)), .03)
    add("Ear" + n, e((2.84, .62 * s, 8.26), (.11, .2, .22), 0), .06); add("Ear" + n, c((2.96, .33 * s, 8.02), (2.7, .98 * s, 8.5), .17, .07, (.6, 1, 1)), .06)
def skin(h):
    lo, hi = np.array((-3.8, -1.35, -.05)), np.array((4.8, 1.35, 8.75)); ax = [np.arange(lo[i], hi[i], h) for i in range(3)]; P = np.stack(np.meshgrid(*ax, indexing="ij"), -1).astype("f4"); D = None
    for _, f, k in PARTS: d = f(P); D = d if D is None else smin(D, d, k)
    V, F, _, _ = marching_cubes(D, 0, spacing=(h,) * 3); return V + lo, F[:, ::-1]
def weights(V):
    D = np.full((len(V), len(NM)), 9.)
    for b, f, _ in PARTS: i = NM.index(b); D[:, i] = np.minimum(D[:, i], f(V))
    W = np.exp(-np.clip(D, -.35, 9) * 9); side = np.sign(V[:, 1])
    for i, n in enumerate(NM):                                                    # no limb pulls at the other side
        if n[-1] in "LR" and n != "Jaw": W[:, i] *= np.clip(.5 + V[:, 1] * (1 if n[-1] == "L" else -1) / .3, 0, 1)
    return W / W.sum(1, keepdims=True)
def soft(W, F, times):
    for _ in range(times):
        S = W.copy(); n = np.ones(len(W))
        for a, b in ((0, 1), (1, 2), (2, 0)):
            for x, y in ((a, b), (b, a)): np.add.at(S, F[:, x], W[F[:, y]]); np.add.at(n, F[:, x], 1)
        W = S / n[:, None]
    return W
def thinned(V, F, W, n):
    import bpy
    me = bpy.data.meshes.new("d"); me.from_pydata(V.tolist(), [], F.tolist()); o = bpy.data.objects.new("d", me); bpy.context.scene.collection.objects.link(o)
    g = o.vertex_groups.new(name="k"); z = V[:, 2]; fine = np.clip((V[:, 0] - 2.7) * 1.2, 0, 1) + (z < 2.6) * .7                                        # head and legs keep more of theirs
    for i, a in enumerate(fine): g.add([i], float(1 - .75 * min(a, 1)), "REPLACE")
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = n / len(F); m.vertex_group = "k"; m.vertex_group_factor = 1; m.use_collapse_triangulate = True; x = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); x.calc_loop_triangles()
    v = np.array([a.co[:] for a in x.vertices]); t = np.array([a.vertices[:] for a in x.loop_triangles]); bpy.data.objects.remove(o); d, k = cKDTree(V).query(v, k=4); s = 1 / (d + 1e-4); return v, t, (W[k] * (s / s.sum(1, keepdims=True))[..., None]).sum(1)
def tube(pts, rad, n):
    V = []; F = []
    for i, (p, r) in enumerate(zip(pts, rad)):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]; d = d / np.linalg.norm(d); u = np.cross(d, (.3, .2, .9)); u /= np.linalg.norm(u); w = np.cross(d, u); V += [p + r * (np.cos(a) * u + np.sin(a) * w) for a in np.linspace(0, 2 * np.pi, n, False)]
    for i in range(len(pts) - 1):
        for j in range(n): a, b, c_, d_ = i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j; F += [(a, c_, b), (a, d_, c_)]
    return np.array(V), np.array(F)
def antlers(n):
    V, F, o = [], [], 0
    for s in (1, -1):
        p = np.array([(3.02, .17 * s, 8.15), (2.72, .5 * s, 8.75), (2.3, 1.1 * s, 9.45), (2.3, 1.5 * s, 10.25), (2.72, 1.48 * s, 11.0)]); branch = [(p, np.array((.15, .135, .115, .09, .03)))]
        for t, d in ((.45, (1.05, .1, .35)), (1.35, (1.0, .25, .55)), (2.3, (.85, .25, .75)), (3.05, (-.35, .3, .75)), (3.3, (.65, -.3, .6))):
            i = int(t); q = p[i] + (p[i + 1] - p[i]) * (t - i); v = np.array((d[0], d[1] * s, d[2])); branch.append((np.array([q, q + v * .55 - (0, 0, .07), q + v + (0, 0, .12)]), np.array((.095, .07, .02))))
        for a, r in branch: v, f = tube(a, r, n); V.append(v); F.append(f + o); o += len(v)
    return np.concatenate(V), np.concatenate(F)
rgb = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)
def paint(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); return coat(V[F].mean(1), n / (np.linalg.norm(n, axis=1)[:, None] + 1e-9))
def coat(m, n):
    """colour at these places (with the way the skin looks there) and how much of it covers the coat's own colour (0 = all coat): so any rare coat is one Color"""
    x, y, z = m.T; C = np.tile(rgb("#2a1c12"), (len(m), 1)); A = np.zeros(len(m))
    def over(w, col, a): w = np.clip(w, 0, 1) * a; k = w / np.maximum(w + A * (1 - w), 1e-9); C[:] = C * (1 - k[:, None]) + rgb(col) * k[:, None]; A[:] = A + w - A * w
    over((z - 5.5) / .7 * (x < 2), "#24170e", .6); over((z < 7) * (x > 1.5) * (1 - abs(z - 5.7) / 1.5) * (.6 + .6 * (x > 2.1)), "#2b1b10", .6)   # back, mane
    over((z < 3.0) * (3.1 - z) * 1.2, "#2a1c13", .5); belly = np.clip(-n[:, 2] * 1.7 - .1, 0, 1) * (z > 3.3) * (z < 5) * (x < .55) * (x > -2.2) * (abs(y) < .6); over(belly, "#e7d6b6", .72)
    over((x < -2.55) * (z > 4.1) * (abs(y) < .62) * np.clip(-n[:, 0] * 1.8, 0, 1), "#efe3c8", .9); over((x < -2.9) * (z < 5.7) * (z > 5), "#efe3c8", .5)                 # rump
    over((z < .44) * 1., "#191512", 1); over((x > 4.3) * 1., "#1b1614", 1); over((x > 3.95) * (x < 4.33) * .8, "#e7d6b6", .55); over((z < 7.42) * (x > 3.3) * (x < 4.2), "#e7d6b6", .7)
    ear = (abs(y) > .46) * (z > 7.95) * (x < 3.1) * (n[:, 0] > .45); over(ear * 1., "#e2cdaa", .75); over((abs(y) > .2) * (x > 3.18) * (x < 3.7) * (abs(z - 7.95) < .22), "#20140c", .5)
    return C, A
def made(h, tris, tube_sides):
    V, F = skin(h); W = soft(weights(V), F, 3); V, F, W = thinned(V, F, W, tris); C, A = paint(V, F)
    v, f = antlers(tube_sides); w = np.zeros((len(v), len(NM))); w[:, NM.index("Head")] = 1; t = np.clip((v[f].mean(1)[:, 2] - 8.3) / 2.4, 0, 1)[:, None]; c_ = rgb("#5a4431") * (1 - t) + rgb("#d8c8a4") * t
    ev, ef, ec = [], [], []
    for s in (1, -1):                                                             # eyes: a dark ball with a spark
        o = np.array((3.46, .265 * s, 7.93)); g = np.linspace(0, np.pi, 5); r = np.linspace(0, 2 * np.pi, 8, False); p = np.array([(.13 * np.sin(a) * np.cos(b), .09 * np.cos(a) * s, .12 * np.sin(a) * np.sin(b)) for a in g for b in r]) + o; b0 = sum(map(len, ev))
        q = [(i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) * 8 + (j + 1) % 8, (i + 1) * 8 + j) for i in range(4) for j in range(8)]; T = np.array([t_ for a, b, c1, d in q for t_ in ((a, b, c1), (a, c1, d))]); T = T if s > 0 else T[:, ::-1]
        ev.append(p); ef.append(T + b0); ec.append(np.tile(rgb("#0e0a08"), (len(T), 1)))
    ev, ef, ec = np.concatenate(ev), np.concatenate(ef), np.concatenate(ec); ew = np.zeros((len(ev), len(NM))); ew[:, NM.index("Head")] = 1
    a, b = len(V), len(V) + len(v); return np.r_[V, v, ev], np.r_[F, f + a, ef + b], np.r_[W, w, ew], np.r_[C, c_, ec], np.r_[A, np.ones(len(f) + len(ef))]
if __name__ == "__main__":
    import bpy; bpy.ops.wm.read_factory_settings(use_empty=True); out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True); z = {}
    for d, h, n, s in (("Near", .07, 5200, 6), ("Far", .11, 1100, 3)):
        V, F, W, C, A = made(h, n, s); z |= {d + k: a for k, a in zip("VFWCA", (V * SC, F, W, C, A))}; print(d, len(F), "triangles", len(V), "points")
    np.savez_compressed(out / "deer.npz", bones=NM, heads=HEAD * SC, parents=[B[n][0] or "" for n in NM], **z)
    t = lambda p: "Vector3.new(%.4g, %.4g, %.4g)" % tuple(SC * v for v in (-p[1], p[2], -p[0]))
    (out / "DeerRig.lua").write_text("--!strict\n-- Purpose: the deer's bones, in studs from the spot on the ground under it. Generated by roblox/hunting/animals/deer.py; do not edit.\n-- Dependencies: none.\n-- Public: Parts (as BoneRig reads them).\nreturn {\n\tParts = {\n"
        + "".join('\t\t%s = { %spivot = %s, centre = %s },\n' % (n, 'parent = "%s", ' % B[n][0] if B[n][0] else "", t(B[n][1]), t(B[n][1])) for n in NM) + "\t},\n}\n")
