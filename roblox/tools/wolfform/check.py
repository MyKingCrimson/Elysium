"""python3 check.py [clips]: does a foot slide, does anything sink in, does anything jump"""
import sys; from move import *
GROUND = dict(walk='foot', run='both', idle='foot', howl='foot', rake='foot', bite='foot', hit='foot', die='')
for w in ('his', 'hers'):
    r = Rig(w); z = np.load(w + '.npz'); X = z['P'].astype(float); k = z['k'].astype(int); Wt = z['w'].astype(float); sub = np.unique(X.round(3), axis=0, return_index=True)[1]; X, k, Wt = X[sub], k[sub], Wt[sub]
    for c in sys.argv[1:] or GROUND:
        d = np.load(f'{w}_{c}_clip.npz'); M, v = d['m'], float(d['v']); n = len(M); low = []; where = []
        for i in range(0, n, 3): q = np.einsum('vk,vkj,vj->v', Wt, M[i][k][:, :, 2, :3], X) + np.einsum('vk,vk->v', Wt, M[i][k][:, :, 2, 3]); j = q.argmin(); low.append(q[j]); where.append(r.B[k[j, Wt[j].argmax()]]['n'])
        low = np.array(low); J = np.einsum('fbij,bj->fbi', M[:, :, :3, :3], r.h) + M[:, :, :3, 3]; out = []
        for b in ('ToeL', 'ToeR') + (('Middle1L', 'Middle1R') if c == 'run' else ()):
            p = J[:, r.I[b]]; h = p[:, 2] - p[:, 2].min(); dn = (h[1:] < .12) & (h[:-1] < .12); s = np.diff(p, axis=0) * 60 + [v, 0, 0]; sl = np.linalg.norm(s[:, :2], axis=1); out.append(f'{b} down {dn.mean():.0%} slips {np.percentile(sl[dn], 95) if dn.any() else 0:.1f}')
        if c == 'run':
            for q in 'LR': b = r.I['Middle2' + q]; p = np.einsum('fij,j->fi', M[:, b, :3, :3], r.t[b]) + M[:, b, :3, 3]; u = (np.arange(n) / 34 + (.56 if q == 'L' else .42)) % 1; dn = (u[1:] < .2) & (u[:-1] > .02) & (u[:-1] < .2); s = np.diff(p, axis=0) * 60 + [v, 0, 0]; out.append('claw %s slips %.1f mid, lifts %.2f' % (q, np.median(np.abs(s[dn, 0])), np.ptp(p[1:][dn, 2])))
        a = np.abs(np.diff(J, 2, axis=0)).max(2) * 1.; j = np.unravel_index(a.argmax(), a.shape); m = low.argmin(); print(w, c, '| lowest %.2f %s at %d, highest floor %.2f |' % (low[m], where[m], m * 3, low.max()), '; '.join(out), '| jerk %.2f %s at %d' % (a.max(), r.B[j[1]]['n'], j[0]), flush=True)
