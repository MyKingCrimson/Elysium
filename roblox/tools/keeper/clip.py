#!/usr/bin/env python3
"""python3 clip.py SCENE.json GEO.json: how deep pieces of the creature go into its sleeper, worst first (studs, frame)."""
import json, sys
import numpy as np
d, geo = json.load(open(sys.argv[1])), json.load(open(sys.argv[2]))
ORDER = ['R','W','N','RS','RE','RW','LS','LE','LW','RH','RK','RA','LH','LK','LA']
SIZE = {'R':(2,.4,1),'W':(2,1.6,1),'N':(1.2,1.2,1.2),'S':(1,1.17,1),'E':(1,1.05,1),'w':(1,.3,1),'H':(1,1.22,1),'K':(1,1.19,1),'A':(1,.3,1)}
size = lambda k: SIZE[k] if len(k) == 1 else SIZE['w' if k[1] == 'W' else k[1]]
F = np.array(d['frames'])[:, :-3].reshape(len(d['frames']), -1, 7)
def mats(q):
    w, x, y, z = q.T
    return np.stack([1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y),2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x),2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)],1).reshape(-1,3,3)
mesh, part = geo['Body'], {}
sw, si = np.array(mesh['sw']).reshape(-1, 4), np.array(mesh['si']).reshape(-1, 4)
main, points = si[np.arange(len(si)), sw.argmax(1)], np.array(mesh['v']).reshape(-1, 3)
for k, bone in enumerate(mesh['bones']): part[bone] = points[main == k] - d['pivots'][bone]  # the skin that mostly follows this bone
M = [(F[:, i, :3], mats(F[:, i, 3:])) for i in range(F.shape[1])]
out = []
for n, name in enumerate(d['names']):
    if not name.startswith(('Arm', 'Grip', 'Spare', 'Tail', 'Trunk')): continue
    v = part.get(name, np.zeros((0, 3)))
    if not len(v): continue
    v = v[::max(1, len(v)//80)]
    p, r = M[15+n]; w = p[:, None] + np.einsum('fij,vj->fvi', r, v)
    for k, key in enumerate(ORDER):
        q, s = M[k]; l = np.einsum('fji,fvj->fvi', s, w - q[:, None])
        depth = (np.array(size(key))/2 - np.abs(l)).min(2).max(1)
        f = int(depth.argmax())
        if depth[f] > .06: out.append((depth[f], name, key, f, int((depth > .06).sum()), max(0, depth[0])))
for x in sorted(out, reverse=True)[:int(sys.argv[3]) if len(sys.argv) > 3 else 25]: print('%.2f  %-14s in %-2s worst frame %4d, %4d frames; at the start %.2f' % x)
print(len(out), 'pairs deeper than 0.06')
