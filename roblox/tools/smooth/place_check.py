"""Finds flicker and stutter causes in a saved place file, outside Studio.
Needs: python3 with numpy, lz4, zstandard, and rbx.py beside it.
Usage: python3 place_check.py game.rbxl [--under Workspace.ElysiumMap] [--pairs out.csv] [--all-colours]"""
import argparse, collections, csv, multiprocessing, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rbx import Place

CFG = dict(
    same=0.006,      # studs between two faces: they flicker from every distance
    near=0.045,      # studs: they flicker once the camera is far away
    angle=0.99995,   # how parallel two faces must be
    area=0.25,       # square studs of overlap worth reporting
    width=0.12,      # studs: thinner overlaps are seams between neighbours
    colour=0.04,     # summed colour difference that can be seen
    cell=24.0,       # studs, search grid
)
PARTTYPE_BLOCK = 1
BOX = np.array([[-1,-1,-1],[1,-1,-1],[1,1,-1],[-1,1,-1],[-1,-1,1],[1,-1,1],[1,1,1],[-1,1,1]]) / 2
BOX_FACES = [(1,2,6,5),(0,4,7,3),(3,7,6,2),(0,1,5,4),(4,5,6,7),(0,3,2,1)]
WEDGE = np.array([[-1,-1,-1],[1,-1,-1],[1,-1,1],[-1,-1,1],[-1,1,1],[1,1,1]]) / 2   # high edge at +Z (back)
WEDGE_FACES = [(0,1,2,3),(3,2,5,4),(0,4,5,1),(1,5,2,2),(0,3,4,4)]

def under(p, root):
    names = root.split('.')
    at = [r for r in p.kids.get(-1, []) if p.name.get(r) == names[0]]
    for seg in names[1:]: at = [c for a in at for c in p.kids.get(a, []) if p.name.get(c) == seg]
    sub, todo = set(), list(at)
    while todo:
        r = todo.pop(); sub.add(r); todo += p.kids.get(r, [])
    return sub

class Shapes:
    """Every visible block and wedge under one folder. size and pos may be changed and scanned again."""
    def __init__(self, p, sub):
        got = []
        for cn, kind in (('Part', 0), ('SpawnLocation', 0), ('WedgePart', 1)):
            if cn not in p.refs: continue
            refs = p.refs[cn]
            keep = np.fromiter((r in sub for r in refs.tolist()), bool, len(refs)) & (p.arr(cn, 'Transparency') < 0.98)
            if cn == 'Part':
                keep &= p.arr(cn, 'shape') == PARTTYPE_BLOCK
                meshed = {p.parent[r] for r in p.refs.get('SpecialMesh', np.array([], int)).tolist()}
                if meshed: keep &= ~np.isin(refs, list(meshed))
            R, P = p.arr(cn, 'CFrame')
            got.append((refs[keep], np.full(keep.sum(), kind), p.arr(cn, 'size')[keep], R[keep], P[keep], p.arr(cn, 'Color3uint8')[keep],
                        p.arr(cn, 'Material')[keep], p.arr(cn, 'Transparency')[keep], p.arr(cn, 'Anchored')[keep]))
        self.ref, self.kind, self.size, self.rot, self.pos, self.col, self.mat, self.tr, self.anchored = [np.concatenate(x) for x in zip(*got)]

def faces(sh, undersides=False):
    """Corners (n,4,3), outward normals, owner index, and which local axis and side the face is on."""
    out = []
    for kind, verts, fs in ((0, BOX, BOX_FACES), (1, WEDGE, WEDGE_FACES)):
        own = np.flatnonzero(sh.kind == kind)
        if not len(own): continue
        world = np.einsum('nij,nvj->nvi', sh.rot[own], verts[None] * sh.size[own][:, None]) + sh.pos[own][:, None]
        mid = world.mean(1)
        for f in fs:
            c = world[:, list(f)]
            n = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0]); l = np.linalg.norm(n, axis=1)
            ok = l > 1e-6; n[ok] /= l[ok, None]
            flip = np.einsum('ni,ni->n', n, c[:, 0] - mid) < 0; n[flip] *= -1
            if not undersides: ok &= n[:, 1] > -0.7    # nobody sees the underside of a floor
            out.append((c[ok], n[ok], own[ok]))
    return [np.concatenate(x) for x in zip(*out)]

def candidates(C, N, cfg, focus=None):
    """Index pairs of faces that share a grid cell, a direction and a plane. The world is cut into slabs, one per core."""
    slab = np.floor(C[:, :, 0].min(1) / cfg['cell']).astype(int), np.floor(C[:, :, 0].max(1) / cfg['cell']).astype(int)
    cores = min(4, os.cpu_count() or 1)
    if len(C) < 50000 or cores == 1: return _pairs(C, N, cfg, focus, 0, 1)
    with multiprocessing.get_context('fork').Pool(cores, initializer=_share, initargs=((C, N, cfg, focus, slab),)) as pool:
        return np.unique(np.concatenate(pool.map(_slab, [(k, cores * 4) for k in range(cores * 4)])), axis=0)

def _share(x): global SHARED; SHARED = x

def _slab(job):
    k, of = job; C, N, cfg, focus, (lo, hi) = SHARED
    mine = np.flatnonzero((hi - lo >= of) | ((k - lo) % of <= hi - lo))      # faces that reach a slab of this job
    if focus is not None: focus = focus[mine]
    got = _pairs(C[mine], N[mine], cfg, focus, k, of)
    return np.sort(mine[got], axis=1) if len(got) else got

def _pairs(C, N, cfg, focus, part, of):
    lo, hi = np.floor(C.min(1) / cfg['cell']).astype(int), np.floor(C.max(1) / cfg['cell']).astype(int)
    span = (hi - lo + 1); num = span.prod(1)
    fid = np.repeat(np.arange(len(C)), num)
    k = np.arange(len(fid)) - np.repeat(np.cumsum(num) - num, num)
    s = span[fid]
    cell = lo[fid] + np.stack([k % s[:, 0], (k // s[:, 0]) % s[:, 1], k // (s[:, 0] * s[:, 1])], 1)
    mid = (cell + 0.5) * cfg['cell']
    d = np.einsum('ni,ni->n', N[fid], C[fid, 0] - mid)
    hit = (np.abs(d) < cfg['cell'] * 0.87) & (cell[:, 0] % of == part)      # the plane really crosses this cell
    fid, cell, d = fid[hit], cell[hit], d[hit]
    q = np.round(N[fid] * 12).astype(int)
    key = np.stack([cell[:, 0], cell[:, 1], cell[:, 2], q[:, 0], q[:, 1], q[:, 2]], 1)
    key = (key * np.array([73856093, 19349663, 83492791, 1000003, 39916801, 479001599])).sum(1)
    if focus is not None:                       # only places where something changed since the last scan
        near = np.isin(key, np.unique(key[focus[fid]])); key, fid, d = key[near], fid[near], d[near]
    order = np.lexsort((d, key)); key, fid, d = key[order], fid[order], d[order]
    found = []
    step = 1
    while True:                                 # neighbours in the sorted list, further and further apart
        a, b = slice(None, -step), slice(step, None)
        same = key[a] == key[b]
        close = same & (d[b] - d[a] < cfg['near'] + 0.2)
        if not close.any() or step > 400: break
        i, j = fid[a][close], fid[b][close]
        good = np.einsum('ni,ni->n', N[i], N[j]) > cfg['angle']
        i, j = i[good], j[good]
        gap = np.abs(np.einsum('ni,ni->n', N[i], C[j].mean(1) - C[i].mean(1)))
        # the slope between the two is judged where they overlap, later
        box = (np.minimum(C[i].max(1), C[j].max(1)) - np.maximum(C[i].min(1), C[j].min(1)) > -cfg['near']).all(1)
        ok = box & (gap < cfg['near'] * 3)
        found.append(np.stack([np.minimum(i, j)[ok], np.maximum(i, j)[ok]], 1))
        step += 1
    return np.unique(np.concatenate(found), axis=0) if found else np.zeros((0, 2), int)

def clip(a, b):
    """Overlap of two convex 2D polygons."""
    def area(q): return 0.5 * sum(q[i-1][0]*q[i][1] - q[i][0]*q[i-1][1] for i in range(len(q)))
    if area(b) < 0: b = b[::-1]
    out = list(a)
    for i in range(len(b)):
        (x1, y1), (x2, y2) = b[i-1], b[i]
        if abs(x1-x2) + abs(y1-y2) < 1e-6: continue
        src, out = out, []
        side = [(x2-x1)*(y-y1) - (y2-y1)*(x-x1) for x, y in src]
        for k in range(len(src)):
            s0, s1 = side[k-1], side[k]
            if (s0 >= 0) != (s1 >= 0):
                t = s0 / (s0 - s1); p0, p1 = src[k-1], src[k]
                out.append((p0[0]+(p1[0]-p0[0])*t, p0[1]+(p1[1]-p0[1])*t))
            if s1 >= 0: out.append(src[k])
        if len(out) < 3: return None, 0.0
    return out, abs(area(out))

def flicker(sh, cfg=CFG, all_colours=False, undersides=False, focus=None):
    """Pairs (part a, part b, overlap, gap, middle, normal, how far a lies outside b), a and b as indexes into sh."""
    C, N, own = faces(sh, undersides)
    pairs = candidates(C, N, cfg, None if focus is None else focus[own])
    if not len(pairs): return [], len(C)
    if focus is not None: pairs = pairs[focus[own[pairs]].any(1)]
    a, b = own[pairs[:, 0]], own[pairs[:, 1]]
    seen = (sh.mat[a] != sh.mat[b]) | (np.abs(sh.col[a] - sh.col[b]).sum(1) > cfg['colour']) | (np.abs(sh.tr[a] - sh.tr[b]) > 0.02)
    seen |= sh.tr[a] > 0.02          # two see-through layers in one plane show, whatever their colour
    if all_colours: seen[:] = True
    seen &= a != b
    best = {}
    for a, b in pairs[seen].tolist():
        n = N[a]; u = np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0]); u /= np.linalg.norm(u); v = np.cross(n, u)
        o = C[a, 0]; B = np.stack([u, v], 1)
        poly, ar = clip([tuple(x) for x in ((C[a]-o) @ B)], [tuple(x) for x in ((C[b]-o) @ B)])
        if ar < cfg['area']: continue
        q = np.array(poly); ang = q - q.mean(0)
        _, vec = np.linalg.eigh(ang.T @ ang)
        if np.ptp(ang @ vec, axis=0).min() < cfg['width']: continue
        pts = o + q @ B.T
        off = (pts - C[b, 0]) @ N[b]
        if np.abs(off).min() > cfg['near']: continue
        r = (int(own[a]), int(own[b]), float(ar), float(np.abs(off).min()), pts.mean(0), n, float(off.mean()))
        k = (min(r[:2]), max(r[:2]), tuple(np.round(n, 1)))
        if k not in best or best[k][2] < r[2]: best[k] = r
    return list(best.values()), len(C)

if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('place'); ap.add_argument('--under', default='Workspace')
    ap.add_argument('--pairs'); ap.add_argument('--all-colours', action='store_true')
    ap.add_argument('--undersides', action='store_true'); a = ap.parse_args()
    p = Place(a.place); sub = under(p, a.under)
    sh = Shapes(p, sub); rows, n = flicker(sh, CFG, a.all_colours, a.undersides)
    rows = [(int(sh.ref[r[0]]), int(sh.ref[r[1]]), *r[2:]) for r in rows]
    always = [r for r in rows if r[3] <= CFG['same']]
    print(f'{n} flat faces, {len(rows)} pairs of layers in one plane that can be seen: {len(always)} flicker always, {len(rows)-len(always)} from afar')
    g = collections.Counter(); ga = collections.Counter()
    for r in rows:
        k = ' x '.join(sorted({p.path(r[0], 4), p.path(r[1], 4)})); g[k] += 1; ga[k] += r[2]
    for k, v in g.most_common(45): print(f'{v:6d} {ga[k]:10.0f} sq studs  {k}')
    if a.pairs:
        with open(a.pairs, 'w', newline='') as f:
            w = csv.writer(f); w.writerow(['a', 'b', 'area', 'gap', 'x', 'y', 'z', 'nx', 'ny', 'nz'])
            for r in sorted(rows, key=lambda r: -r[2]):
                w.writerow([p.path(r[0]), p.path(r[1]), round(r[2], 2), round(r[3], 4), *np.round(r[4], 1), *np.round(r[5], 2)])
