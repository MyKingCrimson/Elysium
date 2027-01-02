"""Makes what seen.py found solid and looks what that does: python3 solid.py scene.pkl seen.json out.json x0 z0 x1 z1 kit.glb ...
Every mesh with at least LEAST square studs walked through gets its drawn triangles as collision; the walk before and after: new hollows, ground that can no longer be reached. out.json: the meshes that may become solid."""
import sys, os, json, pickle, subprocess, collections, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collide, spots, seen
LEAST = 24
def triangles(d, K, i):
    t, size = K[d['name'][int(d['ref'][i])]]; return (t*(d['size'][i]/np.maximum(size, 1e-6))) @ d['R'][i].T + d['P'][i]
def main():
    here = os.path.dirname(os.path.abspath(sys.argv[1])); d = pickle.load(open(sys.argv[1], 'rb')); box = list(map(float, sys.argv[4:8])); K = {}; top = collide.watertops(f'{here}/terr.pkl')
    for f in sys.argv[8:]: K.update(seen.kit(f))
    n = collections.Counter()
    for r in json.load(open(sys.argv[2])):
        if r['kind'] == 'through': n[r['id']] += r['area']
    ids = [i for i, a in n.items() if a >= LEAST]; d['extra'] = {i: triangles(d, K, i) for i in ids}; res = []
    for e in ({}, d['extra']):
        b, o = f'{here}/solid.bin', f'{here}/solid.out'; collide.cut(dict(d, extra=e), b, *box, (0, 1e9, 0), terr=top); print(subprocess.run([f'{here}/walk', b, o], capture_output=True, text=True).stderr.strip().split('\n')[-1]); res.append(spots.load(b, o))
    (x0, z0, nx, nz, a), (_, _, _, _, c) = res; fl = lambda q: ((q['f'] >> 8) & 1) > 0
    sel = ~fl(c) & ((c['f'] & 255) != 4); i, lab, m = spots.groups(c, nx, sel); old = set(zip(*[(a[~fl(a)][k]//4).tolist() for k in 'xz']))
    for g in np.argsort(-np.bincount(lab))[:30]:
        s = c[i[lab == g]]; new = np.mean([(x//4, z//4) not in old for x, z in zip(s['x'].tolist(), s['z'].tolist())])
        if len(s) >= 64 and new > .5: print('NEW hollow', int(len(s)/4), [round(x0+s['x'].mean()*.5), round(float(np.median(s['y']))), round(z0+s['z'].mean()*.5)], 'size', np.ptp(s['x'])*.5, np.ptp(s['z'])*.5, collections.Counter(s['id'].tolist()).most_common(1)[0][0])
    had = a[fl(a)]; now = set(zip((c[fl(c)]['x']//4).tolist(), (c[fl(c)]['z']//4).tolist())); lost = np.array([(x//4, z//4) not in now for x, z in zip(had['x'].tolist(), had['z'].tolist())]); print('ground no longer reached', int(lost.sum()/4), 'square studs')
    if lost.any():
        v, k = np.unique(np.stack([had['x'][lost]//80, had['z'][lost]//80], 1), axis=0, return_counts=True)
        for q in np.argsort(-k)[:15]: print('   lost', int(k[q]/4), 'round', x0+v[q][0]*40+20, z0+v[q][1]*40+20)
    json.dump([dict(id=int(i), name=d['name'][int(d['ref'][i])], at=d['P'][i].round(1).tolist(), area=n[i], triangles=len(d['extra'][i])) for i in ids], open(sys.argv[3], 'w')); print(len(ids), 'meshes', sum(len(t) for t in d['extra'].values()), 'triangles')
main()
