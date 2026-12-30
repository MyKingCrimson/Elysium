"""Step 4: how far every mark in frames.js stands off (+) or lies in (-) the real armour or body under it, in studs. python3 gaps.py frames.js dressed.pkl"""
import json, pickle, sys, os, re
import numpy as np
import bake
N = 96
PAD = {'Head': .025, 'UpperTorso': .04, 'UpperArm': .075, 'LowerArm': .035, 'UpperLeg': .02, 'LowerLeg': .035}
PIECES = json.load(open(os.path.join(bake.HERE, '..', '..', '..', 'models', 'wounds', 'out', 'pieces.json')))
scenes = json.loads(open(sys.argv[1]).read()[len('window.SCENES='):-1]); sets = pickle.load(open(sys.argv[2], 'rb'))
def surface(name, part, size):
    short = part.replace('Left', '').replace('Right', ''); s = np.array(size)
    if name in sets and part in sets[name]['models']:
        T = np.concatenate([(lambda w: (w - (w.max(0) + w.min(0)) / 2 + seat)[t])(np.stack([-v[:, 0], v[:, 2], v[:, 1]], 1) * 100.) for m, v, t, seat in sets[name]['models'][part]]).astype(np.float32)
        s = s + 2 * PAD[short]; H = bake.front(T, N, N) * s[2]
    elif short == 'Head': g = (np.arange(N) + .5) / N - .5; H = np.tile(np.sqrt(np.maximum(0, .36 - (g * 1.2) ** 2)), (N, 1))
    else: H = np.full((N, N), s[2] / 2)
    def at(x, y):
        i, j = ((y / s[1] + .5) * N).astype(int), ((x / s[0] + .5) * N).astype(int); ok = (i >= 0) & (i < N) & (j >= 0) & (j < N)
        return np.where(ok, H[np.clip(i, 0, N - 1), np.clip(j, 0, N - 1)], np.nan)
    return at
def posed(p):
    if p.get('img'):
        w, h, t = p['s']; g = np.linspace(-.35 if p.get('n1', 1) == 1 else -.5, .35 if p.get('n1', 1) == 1 else .5, 9)
        q = np.array([[a * w, b * h, -t / 2] for a in g for b in np.linspace(-.3, .3, 9)])
    else:
        d = PIECES[p['n']]; v = np.array(d['v'], float); k = np.array(p['s']) / np.maximum(v.max(0) - v.min(0), 1e-4); mid = (v.max(0) + v.min(0)) / 2; o = v.copy()
        for i, w in enumerate(d.get('w') or []):
            for bone, share in w:
                t = p['b'].get(bone)
                if t: o[i, 1] += t[0] * share / k[1]; o[i, 2] += t[1] * share / k[2]
        q = ((o - mid) * k)[v[:, 2] < v[:, 2].min() + .003]  # its underside is what lies on the surface
    M = np.array(p['m']).reshape(4, 4); return q @ M[:3, :3] + M[3, :3]
rows, cache = {}, {}
for s in scenes:
    h = s['head']
    for p in s['frames'][0]['p']:
        if p.get('part') is None: continue
        q = posed(p); L = np.array(p['host']).reshape(4, 4); local = (q - L[3, :3]) @ L[:3, :3].T
        key = (h['cover'], p['part'])
        if key not in cache: cache[key] = surface(h['cover'], p['part'], p['size'])
        gap = -local[:, 2] - cache[key](local[:, 0], local[:, 1]); off = np.mean(~np.isfinite(gap)); far = np.mean(gap > .09); gap = gap[np.isfinite(gap)]
        kind = 'drawing' if p.get('img') else 'ink' if 'Ink' in p['n'] or 'Hairline' in p['n'] else 'edge' if 'Edge' in p['n'] or p['n'] == 'StabbedPlate' else 'hole' if 'Hole' in p['n'] else None
        if kind and len(gap): rows.setdefault((re.sub('Left|Right', '', p['part']) if h['cover'] in sets else h['cover'] + ' ' + re.sub('Left|Right', '', p['part']), kind), []).append((np.median(gap), np.percentile(gap, 95), np.mean(gap < -.004), off, far, h['cover'], h['cause']))
print('%-24s %-8s %5s  %-22s %-26s %s' % ('where', 'what', 'n', 'middle (worst tenth)', '95% of it within (w. tenth)', 'share sunk in'))
for k in sorted(rows):
    a = np.array([r[:5] for r in rows[k]]); print('%-24s %-8s %5d  %.3f (%.3f)          %.3f (%.3f)              %2.0f%%   over nothing %2.0f%%, stands off %2.0f%%' % (*k, len(a), np.median(a[:, 0]), np.percentile(a[:, 0], 90), np.median(a[:, 1]), np.percentile(a[:, 1], 90), *(100 * a[:, 2:5].mean(0))))
