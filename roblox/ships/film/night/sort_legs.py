"""Puts every triangle of the legs on its own side (shoes once hung on the other leg) and paints bare inner sides of shoes as shoe. python3 sort_legs.py <folder with who.json, who.bin>"""
import glob, json, sys
import numpy as np
from PIL import Image
for f in sorted(glob.glob(sys.argv[1] + '/*.json')):
    j = json.load(open(f)); b = f[:-4] + 'bin'; a = np.fromfile(b, np.float32); n = j['n']; P, N, U = a[:n * 3].reshape(-1, 3), a[n * 3:n * 6].reshape(-1, 3), a[n * 6:].reshape(-1, 2)
    idx = {p: np.arange(s, s + c) for p, s, c in j['parts']}; moved = 0
    for limb in ('UpperLeg', 'LowerLeg', 'Foot'):
        L, R = limb + 'L', limb + 'R'
        if L not in idx or R not in idx: continue
        t = np.concatenate([idx[L], idx[R]]).reshape(-1, 3).astype(int); x = P[t, 0].mean(1); was = np.arange(len(t)) < len(idx[L]) // 3
        moved += int((was != (x < 0)).sum()); idx[L], idx[R] = t[x < 0].ravel(), t[x >= 0].ravel()
    if f.split('/')[-1][:-5] in ('SeWright', 'SeMender', 'BoatAesir'):
        im = np.asarray(Image.open(f[:-4] + 'jpg').convert('RGB')).astype(int); h, w = im.shape[:2]
        for p in ('FootL', 'FootR'):
            t = idx[p].reshape(-1, 3); m = U[t].mean(1); c = im[np.clip((m[:, 1] * h).astype(int), 0, h - 1), np.clip((m[:, 0] * w).astype(int), 0, w - 1)]; bare = (c[:, 0] > 135) & (c[:, 0] > c[:, 2] + 22)
            dark = np.abs(c - np.median(c[c.sum(1) < 210], 0)).sum(1).argmin(); U[t[bare]] = m[dark]; print(f, p, 'shoe leather', int(bare.sum()))
    if f.endswith('SeWright.json'):  # his mallet belonged to the head: into the right fist, handle square to the forearm
        hd = idx['Head'].reshape(-1, 3).astype(int); m = (P[hd, 0].min(1) > 1.2); g = hd[m].ravel()
        if m.any():
            lo, hi = np.array([1.475, 3.66, -1.54]), np.array([1.475, 5.55, -.46]); d = (hi - lo) / np.linalg.norm(hi - lo); ang = np.arctan2(0, -1) - np.arctan2(d[1], d[2]); c, s = np.cos(ang), np.sin(ang)
            turn = lambda q: np.stack([q[:, 0], q[:, 1] * c + q[:, 2] * s, -q[:, 1] * s + q[:, 2] * c], 1)
            P[g] = turn(P[g] - (lo + d * .45)) + np.array([1.5 * j['w'], 2.35 * j['h'], 0]); N[g] = turn(N[g]); idx['Head'] = hd[~m].ravel(); idx['HandR'] = np.concatenate([idx['HandR'], g]); print(f, 'mallet in the fist', int(m.sum()))
    order = np.concatenate([idx[p] for p, _, _ in j['parts']]).astype(int); at = 0
    for q in j['parts']: q[1], q[2] = at, len(idx[q[0]]); at += q[2]
    assert at == n; np.concatenate([P[order].ravel(), N[order].ravel(), U[order].ravel()]).astype(np.float32).tofile(b); json.dump(j, open(f, 'w')); print(f, 'moved', moved)
