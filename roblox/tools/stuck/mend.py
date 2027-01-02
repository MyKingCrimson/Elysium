"""Closes the holes walk.cpp finds and proves it: python3 mend.py scene.pkl out.json x0 z0 x1 z1 sx sy sz
Lays flat solid pieces, level with the ground beside the hole, over every opening through which a body drops into a place without a way out;
runs the walk again with them in, and adds more until nothing new closes (3 rounds). out.json: [[x, top, z, wide, long, seen]] (seen: nothing visible lies there, the piece must be drawn).
With "slots" as last word: narrow gaps between houses get ONE turned piece each, just under the lowest eave beside it, so one lands on it and climbs out; rows then end in a turn (degrees).
"extra" in scene.pkl (solid.py) counts as solid too."""
import sys, os, json, pickle, subprocess, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collide, spots
from scipy.spatial import cKDTree
CELL, THICK, LEAST = 4, 3.0, 24 # half studs; studs; cells of a pocket worth closing
def add(d, rows):
    n = len(rows); turn = np.radians([r[6] if len(r) > 6 else 0 for r in rows]); rows = np.array([r[:5] for r in rows], float); R = np.zeros((n, 3, 3)); R[:, 1, 1] = 1; R[:, 0, 0] = R[:, 2, 2] = np.cos(turn); R[:, 0, 2] = np.sin(turn); R[:, 2, 0] = -np.sin(turn); e = dict(ref=np.full(n, -1), cls=np.array(['Part']*n), col=np.ones(n, bool), anch=np.ones(n, bool), tr=np.ones(n), size=np.stack([rows[:, 3], np.full(n, THICK), rows[:, 4]], 1),
        R=R, P=np.stack([rows[:, 0], rows[:, 1]-THICK/2, rows[:, 2]], 1), shape=np.ones(n, int), mat=np.zeros(n, int), grp=np.array(['Default']*n), pcd=np.zeros(n, int), isz=np.ones((n, 3)))
    o = dict(d)
    for k, v in e.items(): o[k] = np.concatenate([d[k], v.astype(d[k].dtype)])
    return o
def walk(d, box, start, here, top):
    b, o = f'{here}/mend.bin', f'{here}/mend.out'; collide.cut(d, b, *box, start, terr=top)
    print(subprocess.run([f'{here}/walk', b, o], capture_output=True, text=True).stderr.strip().split('\n')[-1]); return spots.load(b, o)
def cover(x0, z0, nx, nz, a):
    f = a['f'] >> 8; kind = a['f'] & 255; free = (f & 1) > 0; stuck = ~free & ((f & 4) == 0); todo = []
    e = a[free & ((f & 2) > 0)]; tree = cKDTree(np.stack([e['x'], e['z']], 1).astype(float))
    for sel in (stuck & (kind == 4), stuck & (kind != 4)):
        if not sel.any(): continue
        i, lab, n = spots.groups(a, nx, sel); big = np.bincount(lab)[lab] >= LEAST; s = a[i[big]]
        q, k = tree.query(np.stack([s['x'], s['z']], 1).astype(float), k=12, distance_upper_bound=60); ok = np.isfinite(q)
        y = np.where(ok, e['y'][np.minimum(k, len(e)-1)], np.nan)
        # a free place beside it that is higher than this floor by more than a pull-up and lower than what hangs over it: here one drops in
        good = ok & (y > s['y'][:, None]+1.3) & (y < s['c'][:, None]+1) & ((kind[i[big]] == 4)[:, None] | (y < s['y'][:, None]+60)); w = good/np.maximum(q, 1)**2; h = np.where(good.any(1), np.nansum(np.where(good, y, 0)*w, 1)/np.maximum(w.sum(1), 1e-9), np.nan)
        m = np.isfinite(h); todo.append(np.stack([s['x'][m]//CELL, s['z'][m]//CELL, h[m]], 1))
    if not todo: return []
    t = np.concatenate(todo); cells = {}
    for x, z, h in t: cells.setdefault((int(x), int(z)), []).append(h)
    cells = {k: float(np.median(v)) for k, v in cells.items()}; rows = []; st = CELL*.5
    while cells: # greedy rectangles of nearly one height
        (x, z), h = min(cells.items()); x1 = x; z1 = z
        while (x1+1, z) in cells and abs(cells[(x1+1, z)]-h) < .5: x1 += 1
        while all((c, z1+1) in cells and abs(cells[(c, z1+1)]-h) < .5 for c in range(x, x1+1)): z1 += 1
        v = [cells.pop((c, r)) for c in range(x, x1+1) for r in range(z, z1+1)]
        rows.append([x0+(x+x1+1)*st/2, round(float(np.mean(v)), 2), z0+(z+z1+1)*st/2, (x1-x+1)*st+.5, (z1-z+1)*st+.5])
    return rows
def slots(x0, z0, nx, nz, a):
    f = a['f'] >> 8; free = (f & 1) > 0; stuck = ~free & ((f & 4) == 0); e = a[free & ((f & 2) > 0)]; tree = cKDTree(np.stack([e['x'], e['z']], 1).astype(float)); i, lab, n = spots.groups(a, nx, stuck); rows = []
    order = np.argsort(lab); cut = np.searchsorted(lab[order], np.arange(n+1))
    todo = [a[i[order[cut[g]:cut[g+1]]]] for g in range(n) if cut[g+1]-cut[g] >= LEAST]
    while todo:
        s = todo.pop(); p = np.stack([s['x'], s['z']], 1)*.5+.25
        if len(s) < 8: continue
        c = p.mean(0); w, v = np.linalg.eigh(np.cov((p-c).T)+np.eye(2)*1e-6); u = v[:, 1]; q = np.stack([(p-c) @ u, (p-c) @ np.array([-u[1], u[0]])], 1); lo, hi = q.min(0)-.25, q.max(0)+.25; size = hi-lo
        if len(np.unique(p, axis=0))*.25 < .45*size[0]*size[1] and size[0] > 6 or size[0] > 60: # bent or branching: in two
            m = q[:, 0] > np.median(q[:, 0]); todo += [s[m], s[~m]]; continue
        if size[1] > 14: continue # a court, no slot
        d, k = tree.query(p*2-.5, k=24, distance_upper_bound=14); ok = np.isfinite(d); y = np.where(ok, e['y'][np.minimum(k, len(e)-1)], np.nan); y = y[ok & (y > s['y'][:, None]+1.3) & (y < s['c'][:, None]+1)]
        if not len(y): continue
        m = c+u*(lo+hi)[0]/2+np.array([-u[1], u[0]])*(lo+hi)[1]/2
        rows.append([round(x0+float(m[0]), 1), round(float(np.percentile(y, 3)), 2), round(z0+float(m[1]), 1), round(float(size[0])+2, 1), round(float(size[1])+1.6, 1), False, round(float(-np.degrees(np.arctan2(u[1], u[0]))), 1)])
    return rows
if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(sys.argv[1])); d = pickle.load(open(sys.argv[1], 'rb')); v = list(map(float, sys.argv[3:10])); top = collide.watertops(f'{here}/terr.pkl'); rows = []
    for turn in range(4):
        r = walk(add(d, rows) if rows else d, v[:4], v[4:7], here, top)
        if turn == 3: break
        new = (slots if sys.argv[-1] == 'slots' else cover)(*r); print(len(new), 'pieces')
        if not new: break
        rows += new
    vis = np.nonzero(~d['col'] & (d['tr'] < .9) | d['col'] & (d['tr'] < .9))[0]; P, ext = d['P'][vis], np.einsum('nij,nj->ni', abs(d['R'][vis]), d['size'][vis]/2)
    for q in rows: # is something drawn at this height?
        q[5:6] = [bool(not ((abs(P[:, 0]-q[0]) < ext[:, 0]) & (abs(P[:, 2]-q[2]) < ext[:, 2]) & (P[:, 1]+ext[:, 1] > q[1]-1.5) & (P[:, 1]-ext[:, 1] < q[1]+1)).any())]
    json.dump(rows, open(sys.argv[2], 'w')); print(len(rows), 'pieces;', sum(q[5] for q in rows), 'where nothing is drawn')
