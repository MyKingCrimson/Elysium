"""Cuts one region out of the saved place as a collision world for walk.cpp.
  python3 collide.py <scene.pkl> <out.bin> x0 z0 x1 z1 startx starty startz"""
import sys, pickle, struct, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shapes
from scipy.spatial import ConvexHull
CEL = 0.5
BOX = np.array([[1,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1],[0,0,-1]], float)
cache = {}
def planes_of(v):
    """unit planes of a hull given by its corners; None if it is flat"""
    try: h = ConvexHull(v)
    except Exception: return None
    e = np.round(h.equations, 5); e = np.unique(e, axis=0)
    return e[:, :3], -e[:, 3]
def pieces(d, i):
    """[(normals, offsets, corners)] in the part's own space, and triangles"""
    s = d['size'][i]; c = d['cls'][i]; h = s / 2
    if c == 'WedgePart':
        v = np.array([[x, y, z] for x in (-h[0], h[0]) for y, z in ((-h[1], -h[2]), (-h[1], h[2]), (h[1], h[2]))])
        n = np.array([0, s[2], -s[1]]) / np.hypot(s[1], s[2])
        return [(np.array([[1,0,0],[-1,0,0],[0,-1,0],[0,0,1],n], float), np.array([h[0], h[0], h[1], h[2], 0.0]), v)], None
    if c == 'MeshPart' and len(d['plist'][d['pcd'][i]]) > 20:
        k = d['pcd'][i]
        if k not in cache: cache[k] = shapes.read(d['plist'][k])
        hs, tr = cache[k]; f = s / np.maximum(d['isz'][i], 1e-6); out = []
        for v in hs:
            w = v * f; p = planes_of(w)
            if p is None: # flat: a thin box round it
                lo, hi = w.min(0) - .02, w.max(0) + .02; p = (BOX, np.array([hi[0], -lo[0], hi[1], -lo[1], hi[2], -lo[2]]))
            out.append((p[0], p[1], w))
        return out, (tr * f if tr is not None and len(tr) else None)
    if c == 'Part' and d['shape'][i] == 2: # cylinder, axis x
        a = np.linspace(0, 2*np.pi, 16, endpoint=False); r = min(h[1], h[2])
        n = np.vstack([[[1,0,0],[-1,0,0]], np.stack([0*a, np.cos(a), np.sin(a)], 1)])
        v = np.array([[x, r*np.cos(t), r*np.sin(t)] for x in (-h[0], h[0]) for t in a])
        return [(n, np.r_[h[0], h[0], np.full(16, r)], v)], None
    if c == 'Part' and d['shape'][i] == 0:
        r = h.min(); g = np.array([[x,y,z] for x in (-1,0,1) for y in (-1,0,1) for z in (-1,0,1) if x or y or z], float); g /= np.linalg.norm(g, axis=1)[:, None]
        return [(g, np.full(len(g), r), g*r)], None
    v = np.array([[x, y, z] for x in (-h[0], h[0]) for y in (-h[1], h[1]) for z in (-h[2], h[2])])
    return [(BOX, np.array([h[0], h[0], h[1], h[1], h[2], h[2]]), v)], None
def cut(d, out, x0, z0, x1, z1, start, skip=None, terr=None):
    nx, nz = int((x1-x0)/CEL), int((z1-z0)/CEL)
    P, s = d['P'], d['size']; r = np.linalg.norm(s, axis=1) / 2
    m = d['col'] & (P[:,0]+r > x0) & (P[:,0]-r < x1) & (P[:,2]+r > z0) & (P[:,2]-r < z1)
    if skip is not None: m &= ~skip
    water = np.full((nz, nx), -1e6, np.float32)
    if terr:
        for (a, b, c), top in terr.items():
            X, Z = a*128, c*128
            if X+128 <= x0 or X >= x1 or Z+128 <= z0 or Z >= z1: continue
            for iz in range(32):
                for ix in range(32):
                    t = top[iz, ix]
                    if t < -1e5: continue
                    a0, b0 = int((X+ix*4-x0)/CEL), int((Z+iz*4-z0)/CEL); k = int(4/CEL)
                    water[max(0,b0):max(0,b0+k), max(0,a0):max(0,a0+k)] = np.maximum(water[max(0,b0):max(0,b0+k), max(0,a0):max(0,a0+k)], t)
    hull = bytearray(); nh = 0; tri = bytearray(); nt = 0
    for i in np.nonzero(m)[0]:
        R, p = d['R'][i], P[i]; ps, tr = pieces(d, i)
        for n, o, v in ps:
            w = v @ R.T + p; lo, hi = w.min(0), w.max(0)
            if hi[0] < x0-2 or lo[0] > x1+2 or hi[2] < z0-2 or lo[2] > z1+2: continue
            N = n @ R.T; D = o + N @ p
            hull += struct.pack('<ii6f', int(i), len(N), *lo, *hi) + np.c_[N, D].astype('<f4').tobytes(); nh += 1
        if tr is not None:
            w = tr.reshape(-1, 3) @ R.T + p; w = w.reshape(-1, 9)
            k = (w[:, 0::3].max(1) > x0-2) & (w[:, 0::3].min(1) < x1+2) & (w[:, 2::3].max(1) > z0-2) & (w[:, 2::3].min(1) < z1+2)
            for t in w[k].astype('<f4'): tri += struct.pack('<i', int(i)) + t.tobytes(); nt += 1
    for i, w in d.get('extra', {}).items(): # drawn triangles that are to become solid
        w = w.reshape(-1, 9); k = (w[:, 0::3].max(1) > x0-2) & (w[:, 0::3].min(1) < x1+2) & (w[:, 2::3].max(1) > z0-2) & (w[:, 2::3].min(1) < z1+2)
        for t in w[k].astype('<f4'): tri += struct.pack('<i', int(i)) + t.tobytes(); nt += 1
    with open(out, 'wb') as f:
        f.write(struct.pack('<ffii', x0, z0, nx, nz)); f.write(water.tobytes()); f.write(struct.pack('<i', nh)); f.write(hull); f.write(struct.pack('<i', nt)); f.write(tri); f.write(struct.pack('<3f', *start))
    print(m.sum(), 'things', nh, 'hulls', nt, 'triangles', nx, 'x', nz)
def watertops(path):
    """highest water of each terrain column chunk -> {(cx, cy, cz): 32x32 top heights (z, x)}"""
    out = {}
    for (a, b, c), (M, O) in pickle.load(open(path, 'rb')).items():
        w = M.reshape(32, 32, 32) > 0  # y, z, x
        y = np.where(w.any(0), 31 - np.argmax(w[::-1], 0), -1)
        o = O.reshape(32, 32, 32); frac = np.take_along_axis(o, np.maximum(y, 0)[None], 0)[0] / 255
        t = np.where(y >= 0, b*128 + y*4 + 4*frac, -1e6); k = (a, 0, c)
        out[k] = np.maximum(out[k], t) if k in out else t
    return out
if __name__ == '__main__':
    d = pickle.load(open(sys.argv[1], 'rb')); a = list(map(float, sys.argv[3:10]))
    t = os.path.join(os.path.dirname(sys.argv[1]), 'terr.pkl')
    cut(d, sys.argv[2], a[0], a[1], a[2], a[3], a[4:7], terr=watertops(t) if os.path.exists(t) else None)
