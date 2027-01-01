"""Drawn but not solid: where a body walks THROUGH what it sees, or wades in ground that is drawn higher than it is solid.
  python3 seen.py scene.pkl out.json x0 z0 x1 z1 kit.glb [kit.glb ...]     (kits = the files the map's pieces were uploaded from; same names as in the place)
out.json: [{kind: through|wade, name, at, size, area}]; through = drawn stone or wood crosses the chest, wade = drawn ground over the feet by more than 1."""
import sys, os, json, struct, pickle, subprocess, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collide, spots
from scipy.spatial import cKDTree
SKIP = ('glow', 'wine', 'canvas', 'leaf', 'vine', 'grass', 'cloth', 'water', 'flag', 'rope', 'net', 'straw', 'coin', 'gold')
def kit(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20+n]); raw = b[28+n:]; out = {}
    def get(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]; w = {'VEC3': 3, 'SCALAR': 1}[a['type']]
        return np.frombuffer(raw, t, a['count']*w, v.get('byteOffset', 0)+a.get('byteOffset', 0)).reshape(-1, w)
    for m in j['meshes']:
        T = []
        for p in m['primitives']:
            v = get(p['attributes']['POSITION']).astype(float); i = get(p['indices'])[:, 0] if 'indices' in p else np.arange(len(v)); T.append(v[i.astype(int)].reshape(-1, 3, 3))
        t = np.concatenate(T); lo, hi = t.reshape(-1, 3).min(0), t.reshape(-1, 3).max(0); out[m['name']] = ((t-(lo+hi)/2)*[-1, 1, -1], hi-lo)
    return out
def points(t, step=.5):
    """points spread over triangles, and their normals' height"""
    a, b, c = t[:, 0], t[:, 1], t[:, 2]; n = np.cross(b-a, c-a); L = np.linalg.norm(n, axis=1); ok = L > 1e-9; a, b, c, n, L = a[ok], b[ok], c[ok], n[ok], L[ok]
    k = np.maximum(1, (L/2/step**2*1.5).astype(int)); k = np.minimum(k, 40000); i = np.repeat(np.arange(len(a)), k); r = np.random.default_rng(1).random((len(i), 2)); m = r.sum(1) > 1; r[m] = 1-r[m]
    return a[i]+(b-a)[i]*r[:, :1]+(c-a)[i]*r[:, 1:], n[i, 1]/L[i]
def main():
    here = os.path.dirname(os.path.abspath(sys.argv[1])); d = pickle.load(open(sys.argv[1], 'rb')); box = list(map(float, sys.argv[3:7])); K = {}
    for f in sys.argv[7:]: K.update(kit(f))
    b, o = f'{here}/seen.bin', f'{here}/seen.out'; collide.cut(d, b, *box, (0, 1e9, 0), terr=collide.watertops(f'{here}/terr.pkl'))
    print(subprocess.run([f'{here}/walk', b, o], capture_output=True, text=True).stderr.strip().split('\n')[-1]); x0, z0, nx, nz, a = spots.load(b, o)
    a = a[((a['f'] >> 8) & 2) > 0]; key = a['z'].astype(np.int64)*nx+a['x']; q = np.argsort(key, kind='stable'); a, key = a[q], key[q]; near = {}; miss = set(); rows = []
    P, r = d['P'], np.linalg.norm(d['size'], axis=1)/2
    for i in np.nonzero((d['cls'] == 'MeshPart') & ~d['col'] & (d['tr'] < .5) & (P[:, 0]+r > box[0]) & (P[:, 0]-r < box[2]) & (P[:, 2]+r > box[1]) & (P[:, 2]-r < box[3]))[0]:
        name = d['name'][int(d['ref'][i])]
        if any(s in name.lower() for s in SKIP): continue
        if name not in K:
            if d['size'][i].min() > 3: miss.add(name)
            continue
        t, size = K[name]; t = (t*(d['size'][i]/np.maximum(size, 1e-6))) @ d['R'][i].T + P[i]; lo, hi = t.min(1), t.max(1)
        t = t[(hi[:, 0] > box[0]) & (lo[:, 0] < box[2]) & (hi[:, 2] > box[1]) & (lo[:, 2] < box[3])]
        if not len(t): continue
        p, up = points(t); gnd = name.split('__')[-1].startswith('gnd'); X, Z = ((p[:, 0]-x0)*2).astype(int), ((p[:, 2]-z0)*2).astype(int); ok = (X >= 0) & (Z >= 0) & (X < nx) & (Z < nz); p, up, X, Z = p[ok], up[ok], X[ok], Z[ok]
        k0 = Z.astype(np.int64)*nx+X; j = np.searchsorted(key, k0); hit = np.zeros(len(p), bool); deep = np.zeros(len(p), bool)
        for s in range(6):
            u = np.minimum(j+s, len(key)-1); same = key[u] == k0; h = p[:, 1]-a['y'][u]
            hit |= same & (h > 1.7) & (h < 4.6); deep |= same & (h > 1) & (h < 6)
        for kind, m in (('wade', deep & (up > .5)),) if gnd else (('through', hit),):
            if m.sum() < 12: continue
            c = np.unique((p[m]//[2, 1e9, 2]).astype(int), axis=0); w = p[m]
            tree = cKDTree(c[:, [0, 2]]); import scipy.sparse.csgraph as G; import scipy.sparse as S; e = tree.query_pairs(1.5, output_type='ndarray'); n, lab = G.connected_components(S.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(c), len(c))), directed=False)
            _, g = tree.query(w[:, [0, 2]]//2)
            for L in np.nonzero(np.bincount(lab) >= 3)[0]:
                v = w[lab[g] == L]; rows.append(dict(kind=kind, name=name, at=[round(float(x), 1) for x in v.mean(0)], size=[round(float(x), 1) for x in np.ptp(v, 0)], area=int((lab == L).sum()*4), id=int(i)))
    rows.sort(key=lambda r: -r['area']); json.dump(rows, open(sys.argv[2], 'w')); print(len(rows), 'spots;', len(miss), 'names without a kit', sorted(miss)[:12])
    for r in rows[:40]: print(r['kind'], r['area'], r['name'], r['at'], r['size'])
if __name__ == '__main__': main()
