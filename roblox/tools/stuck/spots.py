"""Groups what walk.cpp found into places a body can't leave.  python3 spots.py scene.pkl in.bin out.bin [picture.png] [least square studs]"""
import sys, pickle, struct, numpy as np, collections
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
def load(inb, outb):
    f = open(inb, 'rb'); x0, z0, nx, nz = struct.unpack('<ffii', f.read(16))
    a = np.fromfile(outb, dtype=[('x','<i4'),('z','<i4'),('y','<f4'),('c','<f4'),('id','<i4'),('f','<i4')])
    return x0, z0, nx, nz, a
def groups(a, nx, sel):
    """joins places next to each other whose height differs by less than 3"""
    i = np.nonzero(sel)[0]; s = a[i]; key = s['z'].astype(np.int64)*nx + s['x']; o = np.argsort(key, kind='stable'); i, s, key = i[o], s[o], key[o]
    E = []
    for d in (0, 1, nx, nx+1, nx-1):
        for k in range(6):
            j = np.searchsorted(key, key+d) + k; ok = j < len(key); ok[ok] = key[j[ok]] == key[np.nonzero(ok)[0]]+d
            p = np.nonzero(ok)[0]; q = j[p]; m = (abs(s['y'][p]-s['y'][q]) < 3) & (p != q); E.append(np.stack([p[m], q[m]]))
    E = np.concatenate(E, 1); n, lab = connected_components(coo_matrix((np.ones(E.shape[1]), E), shape=(len(s), len(s))), directed=False)
    return i, lab, n
def label(d, i):
    if i < 0: return '-'
    n, pa = d['name'], d['parent']; r = int(d['ref'][i]); out = []
    while r in n and r != d['ws']: out.append(n[r]); r = pa.get(r, -1)
    out.reverse(); return '.'.join(out if len(out) < 6 else out[:4] + out[-2:])
if __name__ == '__main__':
    d = pickle.load(open(sys.argv[1], 'rb')); x0, z0, nx, nz, a = load(sys.argv[2], sys.argv[3]); least = float(sys.argv[5]) if len(sys.argv) > 5 else 2
    fl = a['f'] >> 8; kind = a['f'] & 255; stuck = (fl & 1) == 0
    di = np.nonzero(((fl & 8) > 0) & ~stuck)[0]; from_ = np.stack([a['x'][di], a['z'][di], a['y'][di]], 1)
    from scipy.spatial import cKDTree
    tree = cKDTree(from_[:, :2]) if len(from_) else None
    for name, sel in (('VOID', stuck & (kind == 4)), ('STUCK', stuck & (kind != 4))):
        if not sel.any(): continue
        i, lab, n = groups(a, nx, sel); cnt = np.bincount(lab); rows = []
        for g in np.argsort(-cnt)[:400]:
            if cnt[g]*.25 < least: break
            s = a[i[lab == g]]; f = s['f'] >> 8; ids = collections.Counter(s['id'].tolist()).most_common(3)
            w = s[(f & 8) > 0]; ins = []
            if tree is not None and len(w):
                k = np.unique(tree.query(np.stack([w['x'], w['z']], 1), distance_upper_bound=2)[1]); k = k[k < len(from_)]; e = from_[k]; done = np.zeros(len(e), bool)
                for t in range(len(e)): # doors 6 studs apart count as one
                    if done[t]: continue
                    m = np.hypot(e[:, 0]-e[t, 0], e[:, 1]-e[t, 1]) < 12; done |= m; ins.append((int(m.sum()), x0+e[m, 0].mean()*.5, e[m, 2].mean(), z0+e[m, 1].mean()*.5))
            ins.sort(reverse=True)
            rows.append((cnt[g]*.25, (x0+s['x'].mean()*.5, np.median(s['y']), z0+s['z'].mean()*.5), (np.ptp(s['x'])*.5, np.ptp(s['y']), np.ptp(s['z'])*.5), ((f & 2) == 0).mean(), ((f & 4) > 0).mean(), [label(d, k) + ' x%d' % v for k, v in ids], ins))
        print(name, n, 'groups;', len(rows), 'shown')
        for r in rows[:int(sys.argv[6]) if len(sys.argv) > 6 else 60]: print('%7.0f  at %.0f %.0f %.0f  size %.0fx%.0fx%.0f  hanging %.0f%% wet %.0f%%  %s' % (r[0], *r[1], *r[2], r[3]*100, r[4]*100, ' | '.join(r[5])) + '\n         in at ' + '; '.join('%.0f %.0f %.0f (%d)' % (e[1], e[2], e[3], e[0]) for e in r[6][:8]) + (' and %d more' % (len(r[6])-8) if len(r[6]) > 8 else ''))
    if len(sys.argv) > 4 and sys.argv[4] != '-':
        from PIL import Image
        im = np.zeros((nz, nx, 3), np.uint8); H = np.full((nz, nx), -1e6, np.float32); o = np.argsort(a['y']); s = a[o]; v = np.clip((s['y']-np.percentile(s['y'], 2))/max(1, np.ptp(np.percentile(s['y'], [2, 98])))*170+40, 30, 230)
        im[s['z'], s['x']] = v[:, None]; b = s[((s['f'] >> 8) & 1) == 0]; im[b['z'], b['x']] = (255, 40, 40); w = s[((s['f'] >> 8) & 4) > 0]; im[w['z'], w['x'], 2] = 220
        Image.fromarray(im).save(sys.argv[4])
