"""What stands over and under a point, solid or not.  python3 at.py scene.pkl x z [x z ...]"""
import sys, os, pickle, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from spots import label
d = pickle.load(open(sys.argv[1], 'rb')); v = list(map(float, sys.argv[2:]))
for x, z in zip(v[::2], v[1::2]):
    print('--', x, z); P, s, R = d['P'], d['size'], d['R']; ext = np.einsum('nij,nj->ni', abs(R), s/2)
    m = (abs(P[:,0]-x) <= ext[:,0]) & (abs(P[:,2]-z) <= ext[:,2]); L = []
    for i in np.nonzero(m)[0]:
        # vertical line against the part's own box
        o = R[i].T @ (np.array([x, 0, z]) - P[i]); e = R[i].T @ np.array([0, 1.0, 0]); h = s[i]/2; lo, hi = -1e9, 1e9
        for k in range(3):
            if abs(e[k]) < 1e-7:
                if abs(o[k]) > h[k]: lo = 1e9
            else: a, b = sorted(((-h[k]-o[k])/e[k], (h[k]-o[k])/e[k])); lo, hi = max(lo, a), min(hi, b)
        if lo <= hi: L.append((hi, lo, i))
    for hi, lo, i in sorted(L, reverse=True)[:14]: print('  %8.1f to %8.1f  %s %s tr %.2f  %s %s' % (lo, hi, 'solid' if d['col'][i] else 'AIR  ', d['cls'][i], d['tr'][i], label(d, i), s[i].round(1)))
