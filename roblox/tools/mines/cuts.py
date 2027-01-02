"""Openings in the seven mines for the ways of joins.py: takes the finished game pieces, cuts a doorway out of those it goes through, and
lays a hewn sleeve from the wall to the start of the way. Only the pieces touched are made again (they replace the ones in the game).
    python3 cuts.py      writes OUT/join_cuts/MineOpenings.glb and .json; prints what it did"""
import contextlib, io, json, math, os, sys
import numpy as np, bpy
from mathutils import Vector as Q; from mathutils.bvhtree import BVHTree
from mines import MINES, OUT
from joins import PLANS, at_, fine, line
# way: (mine, the doorway's middle where the way's rock begins, height of its floor, direction out of the mine in quarter turns); z up
DOORS = dict(shield=dict(A=('lead', 144, -44, -16.05, 3), B=('emerald', -12, 0, -28.36, 2)), needle=dict(A=('coal', 48, 64, -249.6, 1), B=('lead', 180, -4, -7.97, 0)), cistern=dict(A=('emerald', 116, 4, -41.49, 0), B=('ruby', -144, 44, 19.05, 1)),
             root=dict(A=('amethyst', 176, 16, 31.79, 1), B=('sapphire', 168, 20, -19.85, 1)), hoist=dict(A=('delve', 60, 20, -21.47, 1), B=('amethyst', -60, -36, 4.96, 2)))
DIR = [(1, 0), (0, 1), (-1, 0), (0, -1)]
SKIN = ('Rock', 'Floor', 'CoalFace', 'Land')


def rim(grow=0., n=30):                         # the outline of a way's end, seen along it: (studs to the left, height)
    out = []
    for a in np.linspace(0, 2 * math.pi, n, endpoint=False):
        d = np.array([math.cos(a), math.sin(a)]); lo, hi = 0., 14.
        for _ in range(30):
            m = (lo + hi) / 2; x, z = d * m + [0, 4.5]; ok = abs(x) < 5.3 - max(0, z - 6.5) * .5 and 0 < z < 10
            lo, hi = (m, hi) if ok else (lo, m)
        out.append(d * (lo + grow) + [0, 4.5])
    return np.array(out)


def pieces(n):
    bpy.ops.wm.read_factory_settings(use_empty=True); site = MINES[n]['site']
    with contextlib.redirect_stdout(io.StringIO()): bpy.ops.import_scene.gltf(filepath=f'{OUT}/{n}/{site}.glb')
    P = {}
    for o in bpy.data.objects:
        if o.type != 'MESH': continue
        me = o.data; me.calc_loop_triangles(); l = np.array([t.loops for t in me.loop_triangles]).ravel(); vi = np.array([t.vertices for t in me.loop_triangles]).ravel(); co = np.array([v.co for v in me.vertices]); W = np.array(o.matrix_world)
        c = np.array([q.color_srgb[:3] for q in me.color_attributes[0].data]) if me.color_attributes else None
        P[o.name] = (co[vi] @ W[:3, :3].T + W[:3, 3], np.array([q.vector for q in me.corner_normals])[l] @ W[:3, :3].T, None if c is None else c[l] if me.color_attributes[0].domain == 'CORNER' else c[vi])
    return P


def cut(tri, planes):                           # tri: (n, 3, k) corners with all they carry; what lies inside all planes goes (planes look outwards)
    keep = []
    for p, e in planes:
        d = tri[:, :, :3] @ p - e; out = d > 0; all_ = out.all(1); none = ~out.any(1); keep.append(tri[all_]); rest = [tri[none]]; mix = np.flatnonzero(~all_ & ~none)
        for i in mix:
            t, h = tri[i], d[i]; A, B = [], []
            for a in range(3):
                b = (a + 1) % 3; (A if h[a] > 0 else B).append(t[a])
                if (h[a] > 0) != (h[b] > 0): m = t[a] + (t[b] - t[a]) * (h[a] / (h[a] - h[b])); A.append(m); B.append(m)
            for S, to in ((A, keep), (B, rest)): [to.append(np.array([[S[0], S[k], S[k + 1]]])) for k in range(1, len(S) - 1)]
        tri = np.concatenate(rest)
        if not len(tri): break
    return np.concatenate([k for k in keep if len(k)] or [tri[:0]]), len(tri)


def main():
    from game import Out, up
    by = {}
    for w, ends in DOORS.items():
        for e, q in ends.items(): by.setdefault(q[0], []).append((w, e, *q[1:]))
    done = []; rep = {}
    for n, doors in by.items():
        P = pieces(n); skin = {k: v for k, v in P.items() if k.split('_')[0] in SKIN and not k.startswith('Rock_stone')}; site = MINES[n]['site']; changed = set(); other = {}; g = np.random.default_rng(3)
        for w, e, x, y, z, q in doors:
            d = np.array([*DIR[q], 0.]); s = np.array([-d[1], d[0], 0.]); o = np.array([x, y, z], float); A = np.concatenate([v[0] for v in skin.values()]); t = BVHTree.FromPolygons(A.tolist(), np.arange(len(A)).reshape(-1, 3).tolist()); C = np.concatenate([v[2] for v in skin.values()])
            R = rim(.3); back = []
            for a, h in R:                                                           # how far before the way's start the wall stands at every point of the outline
                r = t.ray_cast(Q(o + s * a + [0, 0, h] + d * .5), Q(-d), 34); r2 = None
                # the first rock met going out of the mine: looked for from the mine's side
                m = o + [0, 0, 4.5] - d * 30; best = None
                for b in np.arange(26, 1, -1.):
                    f = o + s * a + [0, 0, h] - d * b; k = t.ray_cast(Q(f), Q(d), b + 1)
                    if k[0] is not None and k[1].dot(Q(d)) < 0: best = (o + s * a + [0, 0, h] - np.array(k[0])) @ d; break
                back.append(best)
            ok = [b for b in back if b is not None]; mid = float(np.median(ok)); back = np.array([mid if b is None or abs(b - mid) > 6 else b for b in back])
            near = -back.max() - 1.5; planes = [(-d, float(-(o + d * near) @ d)), (d, float((o + d * 1.5) @ d))]
            for i in range(len(R)):
                a, b = R[i], R[(i + 1) % len(R)]; u = b - a; nn = np.array([u[1], -u[0]]); nn /= np.linalg.norm(nn); nn = nn if nn @ (a - [0, 4.5]) > 0 else -nn; v = s * nn[0] + np.array([0, 0, nn[1]]); planes.append((v, float((o + s * a[0] + [0, 0, a[1]]) @ v)))
            gone = 0
            for k, (p, nr, c) in list(skin.items()):
                T = np.c_[p, nr, c].reshape(-1, 3, 9); m = T[:, :, :3]; i = np.ones(len(T), bool)
                for v, h in planes: i &= ~((m @ v - h) > 0).all(1)
                fn = np.cross(m[:, 1] - m[:, 0], m[:, 2] - m[:, 0]); i &= ~((fn[:, 2] > .6 * np.linalg.norm(fn, axis=1)) & (m[:, :, 2].max(1) < z + 1.))      # the ground in front stays
                if not i.any(): continue
                left, lost = cut(T[i], planes)
                if not lost: continue
                T = np.concatenate([T[~i], left]); ar = np.linalg.norm(np.cross(T[:, 1, :3] - T[:, 0, :3], T[:, 2, :3] - T[:, 0, :3]), axis=1); T = T[ar > 2e-3].reshape(-1, 9); skin[k] = (T[:, :3], T[:, 3:6] / (np.linalg.norm(T[:, 3:6], axis=1)[:, None] + 1e-9), T[:, 6:]); changed.add(k); gone += lost
            for k, (p, nr, c) in P.items():                                          # loose things that stand in the doorway go, each as a whole
                if k.split('_')[0] not in ('Crystal', 'Timber', 'CopperOre', 'LeadOre', 'SilverOre', 'OldStone', 'CoalLump') : continue
                p, nr, c = other.get(k, (p, nr, c)); rel = p - o; i = (np.abs(rel @ s) < 4.2) & (rel @ d > -mid - 3.) & (rel @ d < 3) & (rel[:, 2] > -.6) & (rel[:, 2] < 8.5)
                if not i.any(): continue
                from game import weld; from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
                _, f = weld(p, 2e-3); lab = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (f.max() + 1,) * 2))[1][f[:, 0]]; bad = np.unique(lab[i.reshape(-1, 3).any(1)]); stay = ~np.isin(lab, bad)
                print('     out of the way:', k, int((~stay).sum()), 'triangles'); q_ = np.repeat(stay, 3); other[k] = (p[q_], nr[q_], None if c is None else c[q_])
            # the sleeve: from a little before the wall, rough, to just inside the way
            rows = [[o + s * (a * 1.04) + [0, 0, 4.5 + (h - 4.5) * 1.04 if h > .3 else h] + d * (-b - .5) for (a, h), b in zip(R, back)]]
            for f in (.35, .7): rows.append([o + s * a * (1 + g.uniform(-.02, .05)) + [0, 0, h if h < .3 else 4.5 + (h - 4.5) * (1 + g.uniform(-.02, .05))] + d * (-b * (1 - f) + (g.uniform(-.5, .5) if b > 2 else 0)) for (a, h), b in zip(R, back)])
            rows.append([o + s * a + [0, 0, h] + d * .1 for a, h in R]); rows.append([o + s * a + [0, 0, h + (.1 if h < .3 else 0)] + d * .6 for a, h in rim(-.12)]); rows.append([o + s * a + [0, 0, h + (.1 if h < .3 else 0)] + d * 2.6 for a, h in rim(-.16)])
            F = []
            for a, b in zip(rows[:-1], rows[1:]):
                for i in range(len(R)):
                    j = (i + 1) % len(R); F += [[a[i], a[j], b[j]], [a[i], b[j], b[i]]]
            F = np.array(F); c = F.mean(1); nr = np.cross(F[:, 1] - F[:, 0], F[:, 2] - F[:, 0]); ax = o + [0, 0, 4.5] + d * ((c - o) @ d)[:, None]; flip = (nr * (ax - c)).sum(1) < 0; F[flip] = F[flip][:, ::-1]; nr = np.cross(F[:, 1] - F[:, 0], F[:, 2] - F[:, 0]); l = np.linalg.norm(nr, axis=1); F, nr = F[l > 1e-3], (nr / (l[:, None] + 1e-9))[l > 1e-3]
            from scipy.spatial import cKDTree; wall = np.median(C[cKDTree(A).query(o + [0, 0, 5] - d * mid, k=200)[1]], 0); col = np.repeat((wall * (1 - .35 * np.clip(((F.mean(1) - o) @ d + mid) / (mid + 1), 0, 1))[:, None] * g.uniform(.9, 1.08, (len(F), 1))), 3, 0)
            done.append((f'{site}__Rock_way_{w}', F.reshape(-1, 3), np.repeat(nr, 3, 0), col, 'Rock')); rep.setdefault(site, {})[w] = e
            # is the doorway open from the mine into the way?
            A2 = np.concatenate([v[0] for v in skin.values()] + [F.reshape(-1, 3)]); t2 = BVHTree.FromPolygons(A2.tolist(), np.arange(len(A2)).reshape(-1, 3).tolist()); free = [t2.ray_cast(Q(o + s * a + [0, 0, h] - d * (mid + 2.5)), Q(d), mid + 2.9)[0] is None for a in (-4, -2, 0, 2, 4) for h in (1.3, 3, 5.5, 8 - .0) if not (abs(a) == 4 and h > 6)]; fl = [t2.ray_cast(Q(o - d * k + [0, 0, 3]), Q((0, 0, -1)), 9)[3] for k in np.arange(0, mid + 4, .7)]
            leak = 0; where = []                                                      # from in front of the doorway: no ray may meet the back of a face near it, that would be a gap
            for _ in range(3000):
                f = o + [0, 0, g.uniform(2, 7)] + s * g.uniform(-3, 3) - d * (mid * g.uniform(.0, 1.) + g.uniform(0, 3)); r = g.normal(size=3); r /= np.linalg.norm(r); k = t2.ray_cast(Q(f), Q(r), 14)
                if k[0] is not None and k[1].dot(Q(r)) > 0 and (np.array(k[0]) - o) @ d < .55: leak += 1; where.append(((np.array(k[0]) - o) @ s, k[0].z - z, (np.array(k[0]) - o) @ d))
            print(f'{w:8}{e} {site:16} wall {min(back):.1f} to {max(back):.1f} before it; {gone} triangles gone; open {sum(free)}/{len(free)}; floor step at most {max(abs(np.diff([3 if h is None else h for h in fl]))):.2f}; backs seen {leak}/3000 {np.round(np.median(where, 0), 1) if where else ''}')
        if any(len(v[0]) == 0 for v in other.values()): raise SystemExit('a whole piece would go')
        for k, v in other.items(): done.append((f'{site}__{k}', *v, k.split('_')[0]))
        for k in sorted(changed): done.append((f'{site}__{k}', *skin[k], k.split('_')[0]))
    O = Out(); [O.add(k, p, nr, c, mat=m, kind=m) for k, p, nr, c, m in done]; os.makedirs(f'{OUT}/join_cuts', exist_ok=True)
    with contextlib.redirect_stdout(io.StringIO()): O.write(f'{OUT}/join_cuts/MineOpenings.glb')
    json.dump(dict(parts=O.parts), open(f'{OUT}/join_cuts/MineOpenings.json', 'w')); print(len(O.parts), 'pieces', [(p['name'], p['tris']) for p in O.parts])


if __name__ == '__main__': main()
