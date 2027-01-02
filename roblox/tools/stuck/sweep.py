"""The whole land, tile by tile.  python3 sweep.py scene.pkl outdir [only x0 z0 x1 z1]  -> outdir/<x>_<z>.json (groups), index.txt
Needs walk (built from walk.cpp) beside scene.pkl. A tile that is there already is skipped, so it can go on after a stop."""
import sys, os, json, pickle, subprocess, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collide, spots, collections
STEP, EDGE = 1000, 50
CELL = 8 # columns: 4 studs
def boxes(a, mine, x0, z0):
    """the pocket as few boxes [x0, low, z0, x1, high, z1] of feet heights, without any cell a free body also uses at that height"""
    s = a[mine]; cell = lambda r: (r['x']//CELL).astype(np.int64) + (r['z']//CELL).astype(np.int64)*100000
    k = cell(s); u, inv = np.unique(k, return_inverse=True); lo = np.full(len(u), 1e9); hi = np.full(len(u), -1e9)
    np.minimum.at(lo, inv, s['y']); np.maximum.at(hi, inv, s['y'])
    free = a[((a['f'] >> 8) & 1) > 0]; fk = cell(free); w = np.searchsorted(u, fk); w[w == len(u)] = 0; m = u[w] == fk
    w, fy = w[m], free['y'][m]; bad = np.zeros(len(u), bool); bad[w[(fy > lo[w]-3) & (fy < hi[w]+4)]] = True
    out = []
    for c, l, h in zip(u[~bad], lo[~bad], hi[~bad]):
        cx, cz = int(c % 100000), int(c // 100000)
        if out and out[-1][2] == cz and out[-1][1] == cx and abs(out[-1][3]-l) < 3 and abs(out[-1][4]-h) < 3: o = out[-1]; o[1] += 1; o[3] = min(o[3], l); o[4] = max(o[4], h)
        else: out.append([cx, cx+1, cz, l, h])
    big = [] # the same run in the next row joins it
    for o in sorted(out, key=lambda o: (o[0], o[1], o[2])):
        if big and big[-1][:2] == o[:2] and big[-1][5] == o[2] and abs(big[-1][3]-o[3]) < 3 and abs(big[-1][4]-o[4]) < 3: q = big[-1]; q[5] += 1; q[3] = min(q[3], o[3]); q[4] = max(q[4], o[4])
        else: big.append(o+[o[2]+1])
    st = CELL*.5
    return [[round(x0+o[0]*st), round(float(o[3])-1, 1), round(z0+o[2]*st), round(x0+o[1]*st), round(float(o[4])+1.5, 1), round(z0+o[5]*st)] for o in big]
import re
SOFT = re.compile('leaf|leav|tree|pine|fir|oak|birch|grass|turf|water|foam|mist|fog|cloud|cloth|banner|flag|flower|fern|bush|ivy|vine|reed|moss|smoke|light|glow|flame|fire|ray|beam_|decal|straw|hay|shadow|sky|halo|net|rope|canopy|crown|foliage|hedge|wheat|lavender|petal|blossom|needle|shrub|weed|lily|kelp|coral', re.I)
def ghosts(d, a, x0, z0, x, z):
    """things one sees but walks through: free bodies whose chest is well inside a visible shape that doesn't collide"""
    if 'ghost' not in d:
        m = ~d['col'] & (d['tr'] < .5) & (np.sort(d['size'], 1)[:, 0] > 3) & (d['cls'] != 'Terrain'); k = np.nonzero(m)[0]
        d['ghost'] = np.array([i for i in k if not SOFT.search(spots.label(d, i))], int)
    g = d['ghost']; P = d['P'][g]; g = g[(P[:, 0] >= x) & (P[:, 0] < x+STEP) & (P[:, 2] >= z) & (P[:, 2] < z+STEP)]
    b = a[((a['f'] >> 8) & 2) > 0]; bx, bz = x0+b['x']*.5+.25, z0+b['z']*.5+.25; o = np.argsort(bz, kind='stable'); b, bx, bz = b[o], bx[o], bz[o]; rows = []
    for i in g:
        p, R, h = d['P'][i], d['R'][i], d['size'][i]*.5; r = np.abs(R) @ h
        l, u = np.searchsorted(bz, [p[2]-r[2], p[2]+r[2]]); s = slice(l, u); m = np.abs(bx[s]-p[0]) < r[0]
        if not m.any(): continue
        q = np.stack([bx[s][m], b['y'][s][m]+2.5, bz[s][m]], 1)-p; L = np.abs(q @ R); k = int((L < h*.6).all(1).sum())
        if k > 12: rows.append([spots.label(d, i), [round(float(v), 1) for v in p], [round(float(v), 1) for v in h*2], k*.25])
    return rows
def tile(d, top, x, z, out, here, EDGE=EDGE):
    b, o = f'{out}/t.bin', f'{out}/t.out'; 
    if os.path.exists(o): os.remove(o)
    collide.cut(d, b, x-EDGE, z-EDGE, x+STEP+EDGE, z+STEP+EDGE, (0, 1e9, 0), terr=top)
    r = subprocess.run([f'{here}/walk', b, o]+os.environ.get('PULL', '').split(), capture_output=True, text=True); rows = []
    if not os.path.exists(o) or not os.path.getsize(o): return rows, r.stderr
    x0, z0, nx, nz, a = spots.load(b, o); fl = a['f'] >> 8; kind = a['f'] & 255; stuck = (fl & 1) == 0
    from scipy.spatial import cKDTree
    di = (fl & 8 > 0) & ~stuck; e = np.stack([a['x'][di], a['z'][di], a['y'][di]], 1); tree = cKDTree(e[:, :2]) if len(e) else None
    for name, sel in (('void', stuck & (kind == 4)), ('stuck', stuck & (kind != 4))):
        if not sel.any(): continue
        i, lab, n = spots.groups(a, nx, sel); order = np.argsort(lab, kind='stable'); cnt = np.bincount(lab); ends = np.cumsum(cnt)
        for g in np.nonzero(cnt >= 6)[0]:
            s = a[i[order[ends[g]-cnt[g]:ends[g]]]]; cx, cz = x0+s['x'].mean()*.5, z0+s['z'].mean()*.5
            if not (x <= cx < x+STEP and z <= cz < z+STEP): continue
            f = s['f'] >> 8; w = s[(f & 8) > 0]; ins = []
            if tree is not None and len(w):
                k = np.unique(tree.query(np.stack([w['x'], w['z']], 1), distance_upper_bound=2)[1]); k = k[k < len(e)]
                if len(k): q = e[k]; ins = [len(k), round(x0+np.median(q[:, 0])*.5, 1), round(float(np.median(q[:, 2])), 1), round(z0+np.median(q[:, 1])*.5, 1), round(x0+q[:, 0].min()*.5), round(z0+q[:, 1].min()*.5), round(x0+q[:, 0].max()*.5), round(z0+q[:, 1].max()*.5)]
            ids = collections.Counter(s['id'].tolist()).most_common(3)
            box = boxes(a, i[order[ends[g]-cnt[g]:ends[g]]], x0, z0) if name == 'stuck' and cnt[g] >= 64 and ((f & 2) > 0).mean() > .5 else []
            cut = bool(s['x'].min() < 3 or s['z'].min() < 3 or s['x'].max() >= nx-3 or s['z'].max() >= nz-3)
            rows.append(dict(cut=cut, box=box, kind=name, area=float(cnt[g]*.25), at=[round(float(cx), 1), round(float(np.median(s['y'])), 1), round(float(cz), 1)], size=[float(np.ptp(s['x'])*.5), round(float(np.ptp(s['y'])), 1), float(np.ptp(s['z'])*.5)], hang=round(float(((f & 2) == 0).mean()), 2), wet=round(float(((f & 4) > 0).mean()), 2), door=ins, on=[[int(k), spots.label(d, k)] for k, v in ids]))
    if EDGE == 50: json.dump(ghosts(d, a, x0, z0, x, z), open(f'{out}/{x//STEP}_{z//STEP}.ghost', 'w'))
    if EDGE < 200 and any(r['cut'] and r['area'] > 150 and r['hang'] < .8 for r in rows): return tile(d, top, x, z, out, here, 250) # a hollow runs on over the border: look wider
    return rows, r.stderr
if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(sys.argv[1])); out = sys.argv[2]; os.makedirs(out, exist_ok=True)
    d = pickle.load(open(sys.argv[1], 'rb')); top = collide.watertops(f'{here}/terr.pkl'); m = d['col']
    G = collections.Counter(zip((d['P'][m, 0]//STEP).astype(int).tolist(), (d['P'][m, 2]//STEP).astype(int).tolist()))
    loc = np.array([d['P'][k] for k, r in enumerate(d['ref']) if d['name'].get(d['parent'].get(int(r))) == 'Locations'])
    key = lambda t: min(np.hypot(loc[:, 0]-(t[0]+.5)*STEP, loc[:, 2]-(t[1]+.5)*STEP))
    T = sorted(G, key=key)
    if len(sys.argv) > 3: a = list(map(float, sys.argv[3:7])); T = [t for t in T if a[0] <= t[0]*STEP <= a[2] and a[1] <= t[1]*STEP <= a[3]]
    if os.environ.get('ONLY'): T = [t for t in T if f'{t[0]}_{t[1]}' in os.environ['ONLY'].split(',')]
    print(len(T), 'tiles', flush=True)
    for x, z in T:
        f = f'{out}/{x}_{z}.json'
        if os.path.exists(f): continue
        try: rows, err = tile(d, top, x*STEP, z*STEP, out, here)
        except Exception as ex: rows, err = [], repr(ex)
        json.dump(rows, open(f, 'w')); print(x, z, len(rows), 'groups', round(sum(r['area'] for r in rows)), err.replace('\n', '; ')[-150:], flush=True)
