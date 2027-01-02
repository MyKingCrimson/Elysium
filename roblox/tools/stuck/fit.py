"""Seen surface against solid surface, per place: python3 fit.py scene.pkl out.json kit.glb ...
Per mesh that is drawn but does not collide: share of its surface above ground with nothing solid within NEAR studs (one walks into it);
per unseen solid piece: share of its surface with nothing drawn within AIR studs (one bumps into air). out.json: per place numbers and the worst pieces."""
import sys, os, json, pickle, collections, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collide, seen
from scipy.spatial import cKDTree, ConvexHull
NEAR, AIR, STEP, TILE = 2.0, 3.0, 1.5, 300
def hullpts(d, i):
    ps, tr = collide.pieces(d, i); out = []
    for n, o, v in ps:
        try: f = v[ConvexHull(v).simplices]
        except Exception: continue
        out.append(f)
    if tr is not None: out.append(tr.reshape(-1, 3, 3))
    return seen.points(np.concatenate(out), STEP)[0] @ d['R'][i].T + d['P'][i] if out else np.zeros((0, 3))
ONLY = os.environ.get('PLACES', '').split(',') if os.environ.get('PLACES') else []
def main():
    d = pickle.load(open(sys.argv[1], 'rb')); K = {}
    for f in sys.argv[3:]: K.update(seen.kit(f))
    nm, pa = d['name'], d['parent']; paths = {}
    def path(r):
        q = []
        while r in nm and len(q) < 12: q.append(nm[r]); r = pa.get(r)
        return q[::-1]
    big = (d['size'].max(1) > 4); mesh = d['cls'] == 'MeshPart'; group = {}; other = collections.Counter()
    for i in np.nonzero(mesh & ~d['col'] & (d['tr'] < .5) & big)[0]:
        n = nm[int(d['ref'][i])]
        if any(s in n.lower() for s in seen.SKIP): continue
        p = path(int(d['ref'][i])); k = '.'.join(p[1:3] if p and p[0] in ('Workspace', 'workspace') else p[:2]); paths[i] = p
        if n in K: group.setdefault(k, []).append(i)
        else: other[k] += 1
    res = {}
    for g, ids in sorted(group.items(), key=lambda x: -len(x[1])):
        if len(ids) < 4 or ONLY and not any(o in g for o in ONLY): continue
        ids = np.array(ids); n, m, total, bad = (collections.Counter() for _ in range(4)); rad = np.linalg.norm(d['size'], axis=1)/2; lo = (d['P'][ids]-rad[ids, None]).min(0); hi = (d['P'][ids]+rad[ids, None]).max(0)
        solid = np.nonzero(d['col'] & (d['P']+rad[:, None] > lo).all(1) & (d['P']-rad[:, None] < hi).all(1) & (d['size'].max(1) < 3000))[0]
        for x in np.arange(lo[0], hi[0], TILE):
            for z in np.arange(lo[2], hi[2], TILE): # one square at a time: the points of a whole town do not fit in memory
                def here(i, e): return (d['P'][i, 0]+rad[i] > x-e) & (d['P'][i, 0]-rad[i] < x+TILE+e) & (d['P'][i, 2]+rad[i] > z-e) & (d['P'][i, 2]-rad[i] < z+TILE+e)
                def clip(p, e): return p[(p[:, 0] > x-e) & (p[:, 0] < x+TILE+e) & (p[:, 2] > z-e) & (p[:, 2] < z+TILE+e)].astype(np.float32)
                D, who, G, S, air, vis = [], [], [], [], [], []
                for i in ids[here(ids, AIR)]:
                    t, size = K[nm[int(d['ref'][i])]]; w = (t*(d['size'][i]/np.maximum(size, 1e-6))) @ d['R'][i].T+d['P'][i]; w = w[(w[:, :, 0].max(1) > x-AIR) & (w[:, :, 0].min(1) < x+TILE+AIR) & (w[:, :, 2].max(1) > z-AIR) & (w[:, :, 2].min(1) < z+TILE+AIR)]
                    if not len(w): continue
                    p = clip(seen.points(w, STEP)[0], AIR); vis.append(p)
                    if 'gnd' in nm[int(d['ref'][i])]: G.append(p)
                    else: D.append(p); who.append(np.full(len(p), i))
                for i in solid[here(solid, AIR)]:
                    p = clip(hullpts(d, i), AIR); S.append(p)
                    if d['tr'][i] > .9: air.append((i, p))
                    else: vis.append(p)
                if D:
                    D, who = np.concatenate(D), np.concatenate(who); k = (D[:, 0] > x) & (D[:, 0] < x+TILE) & (D[:, 2] > z) & (D[:, 2] < z+TILE)
                    if G and sum(map(len, G)):
                        g2 = np.concatenate(G); q, j = cKDTree(g2[:, [0, 2]]).query(D[:, [0, 2]], distance_upper_bound=4); j = np.minimum(j, len(g2)-1); k &= ~(np.isfinite(q) & (D[:, 1] < g2[j, 1]-1))
                    D, who = D[k], who[k]; n.update(who.tolist()); S = np.concatenate(S) if S else np.zeros((0, 3)); m.update(who[~np.isfinite(cKDTree(S).query(D, distance_upper_bound=NEAR)[0])].tolist() if len(S) else who.tolist())
                if air and vis:
                    V = cKDTree(np.concatenate(vis))
                    for i, p in air:
                        if len(p): total[i] += len(p); bad[i] += int((~np.isfinite(V.query(p, distance_upper_bound=AIR)[0])).sum())
        if not n: continue
        worst = sorted(((m[i]/n[i], n[i], i) for i in n if n[i] > 60), key=lambda x: -x[0]*x[1]); A = [(bad[i]/total[i], total[i], i) for i in total]; into = sum(m.values())/sum(n.values())
        fit = np.mean([m[i]/n[i] < .2 for i in n]); row = lambda q: [[round(f*100), nm[int(d['ref'][i])], d['P'][i].round().tolist(), d['size'][i].round().tolist(), int(i)] for f, c, i in q]
        res[g] = dict(pieces=len(ids), fit=round(100*fit), into=round(100*into), unseen=len(A), air=round(100*sum(f*c for f, c, i in A)/max(1, sum(c for f, c, i in A))), worst=row(worst[:40]), worst_air=row(sorted(A, key=lambda x: -x[0]*x[1])[:40])); print(g, {k: v for k, v in res[g].items() if 'worst' not in k}, flush=True)
    res['no source model here'] = other.most_common(60); json.dump(res, open(sys.argv[2], 'w')); print(other.most_common(40))
main()
