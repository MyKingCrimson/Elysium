"""python3 husk.py MODELS OUT TURF.json   How a boulder crab's crust breaks and what is torn out of the ground: MODELS (the film's own) -> OUT, the same models with a new crust, for mkclips.py and body.py.

Asleep nothing changes: every piece is cut out of the film's slabs. Then two or three of them topple whole, sunk into the earth, on the side it leaves by; the others burst into rubble, some of which rolls into the hole.
A ring of wet earth with torn turf and hanging roots comes up round the hole (asleep it lies under the ground). TURF.json: colour of the grass there. Film units (2 studs), x ahead, y left, z up."""
import json, pathlib, shutil, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy.spatial.transform import Rotation as Ro, Slerp
from shapely.geometry import LineString
from shapely.ops import polygonize, unary_union
import shapely
SRC, OUT = map(pathlib.Path, sys.argv[1:3]); TURF = json.load(open(sys.argv[3]))
HOLES = dict(meadow=(-7.2, 5.4, 39.6, 10.4), shore=(1.1, .8, 39.4, 10.4), moor=(-2.7, -.2, 24.3, 10.4), forest=(-7.7, -.5, 40.9, 10.4), basalt=(0, 0, 33, 10.4), young=(-2.3, 1.5, 10.2, 4.4))     # studs, as dig.py
EARTH = dict(meadow=(84, 63, 43), shore=(112, 84, 58), moor=(62, 51, 40), forest=(64, 49, 34), basalt=(50, 44, 39), young=(90, 70, 47)); STRIP = 208


def split(tri, uv, nor, p, n, rnd, cap, bump):
    """a soup of triangles cut by a plane; both halves closed by a broken face"""
    sides = ([], []); segs = []; d = (tri - p) @ n
    for t in range(len(tri)):
        for s, sg in enumerate((1, -1)):
            pts = []
            for i in range(3):
                j = (i + 1) % 3; a, b = d[t, i] * sg, d[t, j] * sg
                if a >= 0: pts.append((tri[t, i], uv[t, i]))
                if (a >= 0) != (b >= 0): w = a / (a - b); pts.append((tri[t, i] * (1 - w) + tri[t, j] * w, uv[t, i] * (1 - w) + uv[t, j] * w))
            for k in range(1, len(pts) - 1): sides[s].append((np.array([pts[0][0], pts[k][0], pts[k + 1][0]]), np.array([pts[0][1], pts[k][1], pts[k + 1][1]]), nor[t]))
        if (d[t] >= 0).any() and (d[t] < 0).any():
            x = [tri[t, i] + (tri[t, (i + 1) % 3] - tri[t, i]) * d[t, i] / (d[t, i] - d[t, (i + 1) % 3]) for i in range(3) if (d[t, i] >= 0) != (d[t, (i + 1) % 3] >= 0)]
            if len(x) == 2: segs.append(x)
    if min(map(len, sides)) < 4 or len(segs) < 3: return None
    e1 = np.cross(n, [0, 0, 1.] if abs(n[2]) < .9 else [1., 0, 0]); e1 /= np.linalg.norm(e1); e2 = np.cross(n, e1); f2 = lambda q: (round(float((q - p) @ e1), 3), round(float((q - p) @ e2), 3))
    lines = [LineString([f2(a), f2(b)]) for a, b in segs if f2(a) != f2(b)]; polys = [z for z in (g.simplify(.06) for g in polygonize(unary_union(lines))) if z.area > .02]
    if not polys: return None
    for g in polys:
        c = np.array(g.representative_point().coords[0]); inner = p + c[0] * e1 + c[1] * e2 + n * rnd.uniform(-1, 1) * bump * np.sqrt(g.area); ring = np.array(g.exterior.coords)[:-1]
        fan = g.convex_hull.area < g.area * 1.12
        tris = [(ring[i], ring[(i + 1) % len(ring)], None) for i in range(len(ring))] if fan else [np.array(t.exterior.coords)[:3] for t in shapely.constrained_delaunay_triangles(g).geoms]
        for t in tris:
            q = np.array([inner if v is None else p + v[0] * e1 + v[1] * e2 for v in t]); m = np.cross(q[1] - q[0], q[2] - q[0]); l = np.linalg.norm(m)
            if l < 1e-6: continue
            m /= l; u = cap(q, e1, e2)
            for s, want in ((0, -n), (1, n)): sides[s].append((q, u, m) if m @ want > 0 else (q[[0, 2, 1]], u[[0, 2, 1]], -m))
    return [tuple(np.array(z) for z in zip(*s)) for s in sides]


def blob(c, r, rnd, u0):
    """a clod"""
    g = (1 + 5 ** .5) / 2; v = np.array([(a, b * g, 0) for a in (-1, 1) for b in (-1, 1)] + [(0, a, b * g) for a in (-1, 1) for b in (-1, 1)] + [(b * g, 0, a) for a in (-1, 1) for b in (-1, 1)]) / 1.9
    from scipy.spatial import ConvexHull
    v = v * rnd.uniform(.7, 1.25, (12, 1)) * r * rnd.uniform(.75, 1.2, 3); T = []
    for f in ConvexHull(v).simplices:
        q = v[f]; m = np.cross(q[1] - q[0], q[2] - q[0]); q = q if m @ q.mean(0) > 0 else q[[0, 2, 1]]; T.append(q + c)
    return np.array(T), u0


def make(name):
    rnd = np.random.default_rng(sum(map(ord, name))); J = json.load(open(SRC / f"{name}.json")); raw = (SRC / f"{name}.bin").read_bytes(); B = J["bones"]; part = next(q for q in J["parts"] if q["g"] == "crust"); at = lambda k, t, w: np.frombuffer(raw, t, part["n"] * w, part[k]).reshape(-1, w)
    a0, l0, R, dep = np.array(HOLES[name]) / 2; young = name == "young"; k0 = R / 19.8; ways = json.load(open(SRC / f"game/{name}.json"))["way"]; front = np.arctan2(ways[1], ways[0]); mid = np.array([a0, l0])
    # the picture: the film's own above, below it broken stone, wet earth, turf, root
    im = Image.open(SRC / f"{name}_crust.png").convert("RGB"); W = im.width; k = W / 1024; st = int(STRIP * k); new = Image.new("RGB", (W, W)); new.paste(im.resize((W, W - st), Image.LANCZOS), (0, 0)); A = np.array(im).reshape(-1, 3).astype(float); lum = A.mean(1); stone = A[(lum > np.percentile(lum, 20)) & (lum < np.percentile(lum, 65))].mean(0)
    cell = W // 4; noise = lambda s, a: np.array(Image.fromarray(rnd.integers(0, 255, (max(st // s, 2), max(cell // s, 2)), "uint8")).resize((cell, st), Image.BICUBIC), float)[..., None] / 127.5 * a + 1 - a
    e = np.array(EARTH[name], float) * .72; tf = np.array(TURF[name], float); cols = [stone * .82, e, tf * .9, e * .62 + 22]
    for i, c in enumerate(cols): t = c * noise(int(26 * k), .2) * noise(int(7 * k), .13); t = np.round(t / 9) * 9; new.paste(Image.fromarray(np.clip(t, 0, 255).astype("uint8")).filter(ImageFilter.MedianFilter(5)), (i * cell, W - st))
    new.save(OUT / f"{name}_crust.png"); Image.new("L", (64, 64)).save(OUT / f"{name}_crust_glow.png")
    v0 = (W - st) / W; mar = 10 / 1024
    def patch(i, q2, s): z = np.abs(((q2 * s) % 2) - 1); return np.c_[i / 4 + mar + z[:, 0] * (.25 - 2 * mar), v0 + mar + z[:, 1] * (1 - v0 - 2 * mar)]
    def tile(i, q, s=.11):                                                            # one triangle lies whole in the patch
        n = np.cross(q[1] - q[0], q[2] - q[0]); ax = np.argsort(np.abs(n))[:2]; w = (q[:, ax] - q[:, ax].min(0)) * s / k0; w = np.clip(w + rnd.uniform(0, .25, 2), 0, .98); return patch(i, w, 1)
    P, N, UV, b = at("P", "f4", 3).astype(float), at("N", "f4", 3).astype(float), at("UV", "f4", 2).astype(float), at("b", "u2", 1).ravel().astype(int); UV = np.c_[UV[:, 0], UV[:, 1] * v0]
    Wk = np.load(SRC / f"game/{name}_Wake.npz")["m"].astype(float); F = len(Wk); crust = sorted(np.unique(b)); cen = {i: P[b == i].mean(0) for i in crust}; ang = {i: (np.arctan2(cen[i][1] - l0, cen[i][0] - a0) - front + np.pi) % (2 * np.pi) - np.pi for i in crust}
    order = sorted(crust, key=lambda i: abs(ang[i])); near = [i for i in order if .35 < abs(ang[i]) < 1.9]; big = [near[0]]
    for i in near[1:]:
        if len(big) < 3 and all(abs(ang[i] - ang[j]) > .75 for j in big): big.append(i)
    pieces = []                                                                        # triangles, uv, normals, slab, big?
    for i in crust:
        m = b == i; q = P[m].reshape(-1, 3, 3); fn = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9); av = N[m].reshape(-1, 3, 3).mean(1); fn = np.where(((fn * av).sum(1) < 0)[:, None], -fn, fn)
        have = [(q, UV[m].reshape(-1, 3, 2), fn)]; want = 2 if i in big else int(rnd.integers(4, 7)); tries = 0
        while len(have) < want and tries < 40:
            tries += 1; j = int(np.argmax([np.prod(np.ptp(h[0].reshape(-1, 3), 0)) for h in have])); t, u, nn = have[j]; v = t.reshape(-1, 3); lo, hi = v.min(0), v.max(0); long = np.argmax(hi - lo); n = rnd.normal(0, .55, 3); n[long] += 1.1; n /= np.linalg.norm(n)
            f = rnd.uniform(.16, .26) if i in big else rnd.uniform(.3, .7); f = 1 - f if i in big else f; p = v.mean(0); p = p + (lo + (hi - lo) * f - p)[long] * np.eye(3)[long]
            r = split(t, u, nn, p, n, rnd, lambda q, a, c: tile(0, q), .16)
            if r and min(len(s[0]) for s in r) >= 4: have[j:j + 1] = r
        size = [np.prod(np.ptp(h[0].reshape(-1, 3), 0)) for h in have]
        for j, h in enumerate(have): pieces.append((*h, i, i in big and j == int(np.argmax(size))))
    ground = lambda x, y: (lambda u: np.where(u < .97, -dep * (1 - np.clip(u / .97, 0, 1) ** 5), 0))(np.hypot(x - a0, y - l0) / R)
    bones, geo, moves = [], [], []
    crack = json.load(open(SRC / f"game/{name}.json"))["crackAt"] * 60
    for t, u, nn, i, whole in pieces:
        v = t.reshape(-1, 3); c = v.mean(0); M = Wk[:, i].copy(); at0 = M[:, :3, :3] @ c + M[:, :3, 3]; end = M[-1]
        if whole:                                                                      # topples as in the film, and settles deep in the earth
            w = v @ end[:3, :3].T + end[:3, 3]; lo, hi = w[:, 2].min(), w[:, 2].max(); g = float(ground(*w.mean(0)[:2])); down = g - (hi - lo) * rnd.uniform(.34, .44) - lo; far = np.flatnonzero(np.abs(M[:, :3, 3] - M[-1, :3, 3]).max(1) > .02); f1 = far[-1] if len(far) else F // 2; go = np.flatnonzero(np.linalg.norm(at0 - at0[0], axis=1) > 1.2 * k0); f0 = go[0] if len(go) else int(crack)
            z = np.clip((np.arange(F) - f0) / max(min(f1, f0 + 90) - f0, 1), 0, 1); M[:, 2, 3] += down * z * z * (3 - 2 * z)
        else:
            go = np.flatnonzero(np.linalg.norm(at0 - at0[0], axis=1) > .8 * k0); f0 = int(go[0]) if len(go) else int(crack); an = ang[i]; ahead = abs(an) < 1.75; into = rnd.random() < (.12 if ahead else .55)
            th = front + np.sign(an if an else 1) * (np.clip(abs(an) + rnd.normal(-.15, .22), .42, 2.0) if ahead else abs(an) + rnd.normal(0, .2)); r = R * (rnd.uniform(.35, .85) if into else 1.02 + rnd.gamma(1.6, .17) if ahead else rnd.uniform(1.0, 1.22)); xy = mid + r * np.array([np.cos(th), np.sin(th)])
            rot0 = Ro.from_matrix(M[f0, :3, :3]); rot1 = Ro.from_rotvec(rnd.normal(0, 1.1, 3)) * rot0; w = (v - c) @ rot1.as_matrix().T; h = np.ptp(w[:, 2]); z1 = float(ground(*xy)) - h * rnd.uniform(.3, .58) - w[:, 2].min(); p0 = at0[f0]; p1 = np.array([*xy, z1]); T = int(rnd.uniform(38, 62) * (.7 if young else 1)); f = np.arange(F); s = np.clip((f - f0) / T, 0, 1); pos = p0 + (p1 - p0) * s[:, None]; rise = max(1.5, np.linalg.norm(p1 - p0) * .16) * k0 ** .3
            pos[:, 2] = p0[2] + (p1[2] - p0[2]) * s ** 2 + rise * 4 * s * (1 - s); after = np.clip((f - f0 - T) / 9, 0, 1); pos[:, 2] += .35 * k0 * 4 * after * (1 - after); rot = Slerp([0, 1], Ro.concatenate([rot0, rot1]))(s).as_matrix(); L = f >= f0
            M[L, :3, :3] = rot[L]; M[L, :3, 3] = pos[L] - rot[L] @ c
        moves.append(M); bones.append(c); geo.append((t, u, nn))
    # the torn ring, in eight parts; asleep it lies DOWN under the ground
    DOWN = 5 * k0; S = 8; n = 56; off = lambda a: np.abs((a - front + np.pi) % (2 * np.pi) - np.pi); th = np.arange(n + 1) / n * 2 * np.pi; j = lambda s: np.r_[(q := rnd.normal(0, s, n)), q[:1]]; worn = np.clip(1 - off(th) / .75, 0, 1); wave = .03 * np.sin(th * 5 + 1) + .02 * np.sin(th * 11)
    rr = [.80 + j(.02), .925 + j(.018), .985 + j(.015) + wave, 1.09 + j(.03) + wave + .10 * worn, 1.2 + j(.05) + wave * 2 + .22 * worn]; zz = [ground(a0 + R * .80, l0) + .1 + j(.25) * k0, -1.2 * k0 + j(.3) * k0, (1.0 * (1 - .75 * worn) + np.abs(j(.35))) * k0, (.62 * (1 - .5 * worn) + j(.18)) * k0, -.5 * k0 + 0 * th]
    grid = np.array([[(a0 + R * u * np.cos(t), l0 + R * u * np.sin(t), z) for u, z, t in zip(r, h, th)] for r, h in zip(rr, zz)]); part_of = lambda t: int(((t % (2 * np.pi)) / (2 * np.pi)) * S) % S; rim = [[] for _ in range(S)]
    def tri(sec, q, kind, two=False):
        q = np.asarray(q, float); m = np.cross(q[1] - q[0], q[2] - q[0]); l = np.linalg.norm(m)
        if l < 1e-6: return
        m /= l; u = tile(kind, q); rim[sec].append((q, u, m))
        if two: rim[sec].append((q[[0, 2, 1]], u[[0, 2, 1]], -m))
    for i in range(n):
        sec = part_of(th[i] + 1e-6)
        for h in range(4):
            A_, B_, C_, D_ = grid[h, i], grid[h, i + 1], grid[h + 1, i + 1], grid[h + 1, i]; turf = h == 3 and worn[i] < .35 and rnd.random() < .55
            for q in ((A_, C_, B_), (A_, D_, C_)) if (i + h) % 2 else ((A_, D_, B_), (B_, D_, C_)):
                q = np.array(q); m = np.cross(q[1] - q[0], q[2] - q[0]); q = q if m[2] > 0 else q[[0, 2, 1]]; tri(sec, q, 2 if turf else 1)
    for _ in range(26):                                                                # sods folded back over the edge, green above, earth below
        t = rnd.uniform(0, 2 * np.pi)
        if off(t) < .5: continue
        wd = rnd.uniform(.05, .13); u0, u1 = rnd.uniform(.97, 1.03), rnd.uniform(1.1, 1.2); z0, z1 = rnd.uniform(.9, 1.5) * k0, rnd.uniform(.3, .7) * k0; pt = lambda a, u, z: np.array([a0 + R * u * np.cos(a), l0 + R * u * np.sin(a), z]); sec = part_of(t)
        a, c, d_, e_ = pt(t - wd, u1, z1), pt(t + wd, u1 + rnd.uniform(-.04, .04), z1), pt(t + wd * rnd.uniform(.5, 1), u0, z0 + .4 * k0), pt(t - wd * rnd.uniform(.5, 1), u0 + rnd.uniform(-.03, .03), z0 + rnd.uniform(0, .7) * k0); dn = np.array([0, 0, -.55 * k0])
        for q, kind in (((a, c, d_), 2), ((a, d_, e_), 2), ((a + dn, d_ + dn, c + dn), 1), ((a + dn, e_ + dn, d_ + dn), 1), ((e_, d_, d_ + dn), 1), ((e_, d_ + dn, e_ + dn), 1), ((a, e_, e_ + dn), 1), ((a, e_ + dn, a + dn), 1), ((c, d_ + dn, d_), 1), ((c, c + dn, d_ + dn), 1)):
            q = np.array(q); m = np.cross(q[1] - q[0], q[2] - q[0]); mid3 = (a + c + d_ + e_) / 4 + dn / 2; q = q if m @ (q.mean(0) - mid3) > 0 else q[[0, 2, 1]]; tri(sec, q, kind)
    for _ in range(30):                                                                # roots out of the wall
        t = rnd.uniform(0, 2 * np.pi); sec = part_of(t); u = .985; z = rnd.uniform(-.6, .4) * k0; w = rnd.uniform(.16, .34) * k0; L = rnd.uniform(1.6, 4.2) * k0; pts = []; a = t
        for s in np.linspace(0, 1, 5): pts.append(np.array([a0 + R * u * np.cos(a), l0 + R * u * np.sin(a), z])); u -= L * .17 / R * (1.5 - s); z -= L * .26 * (.25 + s); a += rnd.normal(0, .02)
        for s in range(4):
            w0, w1 = w * (1 - s / 4), w * (1 - (s + 1) / 4); ax = pts[s + 1] - pts[s]; e1 = np.cross(ax, [0, 0, 1.]); e1 /= np.linalg.norm(e1); e2 = np.cross(ax, e1); e2 /= np.linalg.norm(e2); o = lambda c, w_, h: c + w_ * (e1 * np.cos(h * 2.094) + e2 * np.sin(h * 2.094))
            for h in range(3):
                for q in ((o(pts[s], w0, h), o(pts[s], w0, h + 1), o(pts[s + 1], w1, h + 1)), (o(pts[s], w0, h), o(pts[s + 1], w1, h + 1), o(pts[s + 1], w1, h))):
                    q = np.array(q); m = np.cross(q[1] - q[0], q[2] - q[0]); q = q if m @ (q.mean(0) - (pts[s] + pts[s + 1]) / 2) > 0 else q[[0, 2, 1]]; tri(sec, q, 3)
    for _ in range(60):                                                                # clods, most where it climbed out
        lead = rnd.random() < .6; t = front + rnd.normal(0, .55) if lead else rnd.uniform(0, 2 * np.pi); u = 1.0 + rnd.gamma(1.5, .16 if lead else .08); s = rnd.uniform(.35, 1.15) * k0; T, _u = blob(np.array([a0 + R * u * np.cos(t), l0 + R * u * np.sin(t), s * .15]), s, rnd, 0)
        for q in T: tri(part_of(t), q, 1 if rnd.random() < .93 else 2)
    for s in range(S):
        T, U, NN = (np.array(z) for z in zip(*rim[s])); T = T - [0, 0, DOWN]; c = T.reshape(-1, 3).mean(0); t0 = crack - 8 + (off((s + .5) / S * 2 * np.pi)) * 7; z = np.clip((np.arange(F) - t0) / 34, 0, 1); M = np.repeat(np.eye(4)[None], F, 0); M[:, 2, 3] = DOWN * (z * z * (3 - 2 * z)); moves.append(M); bones.append(c); geo.append((T, U, NN))
    # written back: the crust's bones anew, at the end
    old = [i for i, q in enumerate(B) if q["n"].startswith("Crust")]; stay = [i for i in range(len(B)) if i not in old]; assert max(stay) < min(old), "crust bones are the last"
    J["bones"] = [B[i] for i in stay] + [dict(n=f"Crust{i + 1}", p="Root", h=[round(float(x), 4) for x in c]) for i, c in enumerate(bones)]
    T = np.concatenate([g[0] for g in geo]); U = np.concatenate([g[1] for g in geo]); NN = np.repeat(np.concatenate([g[2] for g in geo]), 3, 0); bb = np.concatenate([np.full(3 * len(g[0]), len(stay) + i) for i, g in enumerate(geo)]); o = bytearray(raw); o += b"\0" * (-len(o) % 4); part["n"] = 3 * len(T)
    fac = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); flip = (fac * NN[::3]).sum(1) < 0; T[flip] = T[flip][:, [0, 2, 1]]; U[flip] = U[flip][:, [0, 2, 1]]
    for k_, arr in (("P", T.reshape(-1, 3).astype("f4")), ("N", NN.astype("f4")), ("UV", U.reshape(-1, 2).astype("f4")), ("b", bb.astype("u2"))): part[k_] = len(o); o += arr.tobytes(); o += b"\0" * (-len(o) % 4)
    (OUT / f"{name}.bin").write_bytes(o); json.dump(J, open(OUT / f"{name}.json", "w")); shutil.copy(SRC / f"game/{name}.json", OUT / f"game/{name}.json")
    for c in ("Asleep", "Wake", "Idle", "Walk"):
        M = np.load(SRC / f"game/{name}_{c}.npz")["m"][:, stay]; add = np.stack(moves, 1) if c == "Wake" else np.repeat(np.repeat(np.eye(4)[None, None], len(moves), 1), len(M), 0); np.savez(OUT / f"game/{name}_{c}.npz", m=np.concatenate([M, add], 1).astype("f4"))
    for f in SRC.glob(f"{name}_*.png"):
        if "crust" not in f.name: shutil.copy(f, OUT / f.name)
    print(f"{name:7} {len(pieces)} stones ({len(big)} big), {len(T)} triangles, {len(moves)} bones", flush=True)


(OUT / "game").mkdir(parents=True, exist_ok=True)
for q in HOLES: make(q)
