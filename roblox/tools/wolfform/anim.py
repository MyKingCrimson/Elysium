"""python3 anim.py  -> NAME_<clip>_clip.npz (m: every joint of every picture, 60 a second; v: units a second for walk and run)
How the wolf form lives. Nothing turns about one joint alone: the hips begin, the rest follows late and runs past; the head keeps its eyes where it looks;
tail, ears, braids and the fur of the back are carried by springs and never told where to be."""
import sys; from move import *; from poses import both; from scipy.interpolate import PchipInterpolator as PC; from scipy.spatial.transform import Rotation as ScR
F = 60; S, Co, pi = np.sin, np.cos, math.pi; ss = lambda a, b, x: (lambda u: u * u * (3 - 2 * u))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)); pulse = lambda t, a, b, r: ss(a - r, a, t) * ss(b + r, b, t)
CALM = both(dict(hips=(-.3, 0, -.55), Hips=(0, 5, 0), Waist=(0, 4, 0), Chest=(0, 6, 0), Neck1=(0, 4, 0), gaze=(0, 2, 0), Jaw=(0, -14, 0), hand_=((.16, .36, -.84), (-1, .55, 0), (0, -6, 0)), curl_=12, foot_=((-.4, 2.3, 0), 0, 10), Clav_=(-3, 0, 0), T1=(0, 8, 0), T2=(0, 4, 0), knee_=(1, .25, .1), hang=(.8,)))
DELAY = dict(hips=0, Hips=0, Waist=.035, Chest=.07, Ribs=.07, Neck1=.09, gaze=.05, Clav=.09, hand=.10, curl=.16, Jaw=.06, foot=0, Lip=.05, Brow=.04)
LATE = lambda c: DELAY.get(c, DELAY.get(c[:-1], 0))
def flat(v): return [x for q in v for x in flat(q)] if isinstance(v, (tuple, list)) else [float(v)]
def back(v, like): 
    it = iter(v); f = lambda l: tuple(f(q) for q in l) if isinstance(l, (tuple, list)) else float(next(it)); return f(like)
class Track:
    """channels over time: {name: (n, k)}"""
    def __init__(s, n, base=CALM): s.n, s.t, s.like = n, np.arange(n) / F, dict(base); s.c = {k: np.tile(flat(v), (n, 1)) for k, v in base.items()}
    def get(s, k, like=(0, 0, 0)):
        if k not in s.c: s.like[k] = like; s.c[k] = np.zeros((s.n, len(flat(like))))
        return s.c[k]
    def add(s, k, i, v): s.get(k)[:, i] += v
    def pose(s, i): return {k: back(v[i], s.like[k]) for k, v in s.c.items()}
def keyed(n, keys):
    """keys [(picture, {channel: value})]: what a key does not name keeps its way between its neighbours; one smooth curve through all, each channel late in its own measure"""
    T = Track(n); names = {k for _, p in keys for k in p}
    for k in names:
        rows = [(f, p[k]) for f, p in keys if k in p]; like = rows[0][1]; z = np.zeros(len(flat(like))) if k not in CALM else np.array(flat(CALM[k])); rows = [(f, flat(v)) for f, v in rows]
        if rows[0][0] > 0: rows.insert(0, (0, z))
        if rows[-1][0] < n - 1: rows.append((n - 1, z))
        x = np.array([r[0] for r in rows], float); T.like[k] = like; T.c[k] = PC(x, np.array([r[1] for r in rows]), axis=0)(np.clip(np.arange(n) - LATE(k) * F * ss(0, 20, np.arange(n)) * ss(n - 1, n - 25, np.arange(n)), 0, n - 1))
    return T
def spring(x, hz, z, loop, dt=1 / F):
    """follows x like a weight on a muscle"""
    x = np.asarray(x, float); X = np.concatenate([x] * 3) if loop else x; w = 2 * pi * hz; p, v = X[0].copy(), np.zeros_like(X[0]); o = np.empty_like(X)
    for i, g in enumerate(X):
        for _ in range(4): v = v + (w * w * (g - p) - 2 * z * w * v) * dt / 4; p = p + v * dt / 4
        o[i] = p
    return o[-len(x):]
def soft(T, loop, **hz):
    for k, (h, z) in hz.items():
        for c in [c for c in T.c if c == k or c[:-1] == k and c[-1] in 'LR']: T.c[c] = spring(T.c[c], h, z, loop)
def build(r, T, loop, tail=(0, 0), wag=1., hackle=0., seed=0):
    """the whole body at every picture; twice: first where hips and head go, then what hangs from them"""
    n = T.n; t = T.t; per = n / F
    def run(T):
        Rs, ps = np.empty((n, r.n, 3, 3)), np.empty((n, r.n, 3))
        for i in range(n): Rs[i], ps[i] = pose(r, gazed(r, T.pose(i)))
        return Rs, ps
    Rs, ps = run(T); D = (lambda x: (np.roll(x, -1, 0) - np.roll(x, 1, 0)) * F / 2) if loop else (lambda x: np.gradient(x, 1 / F, axis=0))
    I = r.I; hip, hd = ps[:, I['Hips']], ps[:, I['Head']]; yaw = lambda R: np.degrees(np.unwrap(np.arctan2(R[:, 1, 0], R[:, 0, 0]))); pit = lambda R: np.degrees(np.arcsin(np.clip(-R[:, 2, 0], -1, 1)))
    hy, hp = yaw(Rs[:, I['Hips']]), pit(Rs[:, I['Hips']]); ah = spring(D(D(hip)), 5, 1, loop); aH = spring(D(D(hd)), 6, 1, loop); dH = np.stack([D(pit(Rs[:, I['Head']])), D(yaw(Rs[:, I['Head']]))], 1)
    lift, side = tail; slow = lambda k, ph: .6 * S(2 * pi * k * t / per + ph) + .4 * S(2 * pi * (k + (3 if loop else 1.7)) * t / per + 2.3 * ph + 1)
    for j in range(1, 7):                                                   # the tail: pulled along by the hips, with a will of its own that runs from root to tip
        u = (j - 1) / 5; w = (1.5 - .7 * u); d = .16 * (j - 1); tt = t - d; own = wag * (3 + 10 * u) * (.5 + .5 * (.5 + .5 * S(2 * pi * max(1, round(per / 5)) * t / per + seed))) * S(2 * pi * max(1, round(per / 1.7)) / per * tt + seed)
        y = -.9 * (hy - spring(hy, .9, .8, loop)) * (1 + u) / 2 - .16 * ah[:, 1] * (.4 + u) + own + side / 6; p = (lift if j == 1 else lift * .14) - .5 * (hp - spring(hp, .9, .8, loop)) - .11 * ah[:, 2] * (.4 + u) + .6 * own * np.roll(S(2 * pi * max(1, round(per / 2.9)) / per * tt + 1), 0) 
        q = spring(np.stack([0 * y, np.clip(p, -30, 50), np.clip(y, -34, 34)], 1), w * 1.5, .45 + .1 * u, loop); T.get(f'T{j}'); T.c[f'T{j}'] = T.c[f'T{j}'] * (0 if j < 3 else 1) + q
    for q, y in (('L', 1), ('R', -1)):                                      # ears and lids
        fl = sum(pulse(t, a * per, a * per + .05, .07) for a in ((.13, .62) if q == 'L' else (.37, .66))) if loop else 0 * t
        e = np.stack([0 * t, -.05 * dH[:, 0] + 6 * slow(2, seed + y) + 16 * fl, y * (-.04 * dH[:, 1] + 9 * slow(3, 2 * seed + y)) - y * 14 * fl], 1); T.get('Ear' + q); T.c['Ear' + q] = spring(T.c['Ear' + q] + e, 4.5, .4, loop)
        bl = sum(pulse(t, a * per, a * per + .04, .07) for a in (.21, .55, .59, .88)) if loop else pulse(t, per * .9, per * .9 + .04, .07); T.get('Lid' + q); T.c['Lid' + q][:, 1] = np.maximum(T.c['Lid' + q][:, 1], 112 * np.clip(bl, 0, 1))
    T.get('Hackles'); T.c['Hackles'] = spring(T.c['Hackles'] + np.stack([0 * t, hackle - .25 * (pit(Rs[:, I['Chest']]) - 15) - .10 * ah[:, 2], .06 * ah[:, 1]], 1), 2.2, .35, loop)
    for b in [b for b in I if b[:5] in ('Braid', 'Beard')]:                 # braids swing against the head
        k = int(b[-1]); m = 1 if k == 1 else .45 * k; q = np.stack([24 * np.tanh(.018 * aH[:, 1] * m), 20 * np.tanh(.018 * aH[:, 0] * m), 0 * t], 1); T.get(b); T.c[b] = spring(q, 1.6 - .2 * k, .4, loop)
    Rs, ps = run(T)
    for q in 'LR':                                                          # the skin between two joints carries half the twist: the forearm half the roll of the hand, the upper arm half its own back
        for b, src, end, back in (('ForeTw', 'Hand', 'Hand', 1), ('ArmTw', 'Arm', 'Fore', -1)):
            i, j = I[b + q], I[src + q]; p = r.par[i]; ax = unit(r.h[I[end + q]] - r.h[p]); L = np.einsum('fji,fjk->fik', Rs[:, r.par[j]], Rs[:, j]); k = np.stack([L[:, 2, 1] - L[:, 1, 2], L[:, 0, 2] - L[:, 2, 0], L[:, 1, 0] - L[:, 0, 1]], 1); tr = np.trace(L, axis1=1, axis2=2)
            g = ScR.from_matrix(L).as_quat(); tw = 2 * np.arctan2(g[:, :3] @ ax, g[:, 3]); tw = (tw + pi) % (2 * pi) - pi; tw = np.clip(tw, -2.2, 2.2) * ss(pi, 2.2, np.abs(tw)); Rs[:, i] = Rs[:, p] @ ScR.from_rotvec(ax * (back * .5 * tw)[:, None]).as_matrix()
    M = np.tile(np.eye(4), (n, r.n, 1, 1)); M[:, :, :3, :3] = Rs; M[:, :, :3, 3] = ps - np.einsum('fnij,nj->fni', Rs, r.h); return M
def gazed(r, P):
    """gaze (roll, down, left) in the world: neck and head do what is needed for it, and take a share of the body's sway"""
    if P.get('spin'): P = {**P, 'Hips': Turn(eul(P['Hips']) @ rot((0, 0, 1), P['spin']))}
    if 'gaze' not in P: return P
    Q = dict(P); E = lambda a: a.R if isinstance(a, Turn) else eul(a); g = Q.pop('gaze'); B = np.eye(3)
    for b in ('Hips', 'Waist', 'Chest', 'Neck1'): B = B @ E(Q.get(b, (0, 0, 0)))
    D = B.T @ eul(g); an = math.degrees(math.acos(np.clip((np.trace(D) - 1) / 2, -1, 1)))
    if an > .01: h = rot(V(D[2, 1] - D[1, 2], D[0, 2] - D[2, 0], D[1, 0] - D[0, 1]), an / 2); Q['N2'] = h
    return Q
# the neck's halves come as turns, not as angles
_eul = eul
def pose(s, P):
    h = P.pop('N2', None) if 'N2' in P else None
    if h is None: return globals()['_pose'](s, P)
    L0 = globals()['_pose']; P = dict(P); P['Neck2'] = Turn(h); P['Head'] = Turn(h); return L0(s, P)
class Turn(tuple):
    def __new__(c, R): o = super().__new__(c, (0, 0, 0)); o.R = R; return o
import move as _m; _m.eul = lambda a: a.R if isinstance(a, Turn) else _eul(a); _pose = _m.pose
def breath(T, per, deep=1., n=None):
    """chest, belly, shoulders, nostrils: in quicker than out"""
    k = max(1, round(T.n / F / per)) if n is None else n; ph = (T.t / (T.n / F) * k) % 1; b = np.where(ph < .42, ss(0, .42, ph), ss(1, .42, ph)) * 2 - 1
    T.add('Ribs', 1, -4.5 * deep * b); T.add('Chest', 1, -1.5 * deep * b); T.add('hips', 2, .05 * deep * b); [T.add(c, 0, s * 2.2 * deep * np.roll(b, 4)) for c, s in (('ClavL', 1), ('ClavR', -1))]; T.add('Jaw', 1, 1.2 * deep * np.roll(-b, 6)); T.add('Lip' + 'L', 1, -1.5 * deep * b); T.add('LipR', 1, -1.5 * deep * b); return b
SK = {}
def skin(r):
    if r.name not in SK:
        z = np.load(r.name + '.npz'); X, k, W = z['P'].astype(float), z['k'].astype(int), z['w'].astype(float); i = np.unique(X.round(3), axis=0, return_index=True)[1]; X, k, W = X[i], k[i], W[i]; n = np.array([b['n'] for b in r.B])[k[np.arange(len(k)), W.argmax(1)]]
        SK[r.name] = X, k, W, {q: np.array([m[-1] == q and m[:-1] in ('Hand', 'Index1', 'Index2', 'Middle1', 'Middle2', 'Ring1', 'Ring2', 'Little1', 'Little2', 'Thumb1', 'Thumb2', 'Thumb') for m in n]) for q in 'LR'}, np.array([m[:5] not in ('Braid', 'Beard') and m[:4] not in ('Shin', 'Foot') and m[:3] not in ('Toe', 'Arm', 'For', 'Ear') and not (m[0] == 'T' and m[1:].isdigit()) for m in n])
    return SK[r.name]
def lowest(r, M, m): X, k, W = [a[m] for a in skin(r)[:3]]; return np.einsum('vk,vkj,vj->v', W, M[k][:, :, 2, :3], X) + np.einsum('vk,vk->v', W, M[k][:, :, 2, 3])
def grounded(r, T, down, gap=.06):
    """the hands lie on the ground while they carry (down 0..1) and never under it: measured on the skin, not on the joint"""
    for _ in range(3):
        for q in 'LR':
            e = np.array([lowest(r, r.mats(*pose(r, gazed(r, T.pose(i)))), skin(r)[3][q]).min() for i in range(T.n)]) - gap; d = down[q]; T.c['plant' + q][:, 2] -= np.where(e < 0, e, e * d)
def act(T):
    """a foot that goes somewhere is lifted for it"""
    for q in 'LR': f = T.c['foot' + q]; sp = np.linalg.norm(np.gradient(f[:, :2], 1 / F, axis=0), axis=1); f[:, 2] += .9 * np.tanh(spring(sp, 9, 1, False) / 9)
# ---------------------------------------------------------------- the movements
def idle(r):
    T = Track(720); t = T.t; w = lambda k, p=0: S(2 * pi * k * t / 12 + p); breath(T, 3.0)
    sh = pulse(t, 1.4, 6.0, 1.0) * 2 - 1                                   # the weight goes over onto one leg, then the other
    T.add('hips', 1, .55 * sh + .08 * w(3)); T.add('hips', 2, -.12 * np.abs(sh) + .05 * w(2, 1)); T.add('Hips', 0, -3.5 * sh); T.add('Hips', 2, 4 * sh); T.add('Waist', 0, 3 * np.roll(sh, 5)); T.add('Chest', 0, 2.5 * np.roll(sh, 9) + .8 * w(3, 2)); T.add('Chest', 2, -3 * np.roll(sh, 9) + 1.6 * w(2)); T.add('Chest', 1, 1.5 * w(1, 2))
    a = pulse(t, 5.35, 5.5, .28); T.add('footR', 2, .9 * a); T.add('footR', 3, 26 * a); T.add('footR', 0, -.5 * pulse(t, 0.9, 5.4, .3)); T.add('footR', 4, -6 * pulse(t, .9, 5.4, .3)); a2 = pulse(t, .75, .9, .28); T.add('footR', 2, .8 * a2); T.add('footR', 3, 24 * a2)
    look = 30 * pulse(t, 1.7, 3.0, .28) - 38 * pulse(t, 6.9, 8.6, .30) - 14 * pulse(t, 8.95, 9.9, .22); T.add('gaze', 2, look + 2.5 * w(4, .7)); T.add('gaze', 1, 5 * pulse(t, 1.7, 3., .4) - 9 * pulse(t, 3.7, 5.0, .4) + 1.5 * w(3, 1)); T.add('gaze', 0, 7 * pulse(t, 7.5, 8.5, .22) + 1.5 * w(3))
    sn = pulse(t, 3.75, 4.9, .2); T.add('gaze', 1, -2.4 * sn * S(2 * pi * 3.1 * t)); T.add('LipL', 1, -7 * sn * (S(2 * pi * 3.1 * t) > 0)); T.add('LipR', 1, -7 * sn * (S(2 * pi * 3.1 * t) > 0)); T.add('Neck1', 1, 5 * sn - 4 * pulse(t, 6.9, 8.6, .4))
    roll = pulse(t, 10.1, 10.5, .35); T.add('ClavL', 0, 9 * roll); T.add('ClavR', 0, -9 * np.roll(roll, 14)); T.add('Chest', 1, -4 * roll); T.add('Jaw', 1, 8 * pulse(t, 10.2, 10.7, .3))
    for q, y, p in (('L', 1, 0), ('R', -1, 2.)): T.add('hand' + q, 0, .03 * w(2, p) - .02 * y * sh); T.add('hand' + q, 1, .02 * w(3, p)); T.add('hand' + q, 2, -.012 * y * sh + .02 * np.roll(roll, 8)); T.get('curl' + q, 0.)[:, 0] += 8 * w(3, p) + 34 * pulse(t, 8.8 if q == 'L' else 3.2, 9.5 if q == 'L' else 3.8, .4)
    soft(T, True, hips=(2.2, .9), gaze=(3.2, .75), Chest=(2, .8), hand=(1.8, .55), curl=(3, .7)); return build(r, T, True, tail=(12, 0)), 0
def walk(r):
    """a prowl: long low steps, the shoulders roll, the head floats"""
    C, N = 66, 5; T = Track(C * N); t = T.t; v = 9.6; T_ = C / F; st = .62; lp = lambda k, p=0: S(2 * pi * k * t / (N * T_) + p); am = 1 + .07 * lp(1) + .05 * lp(2, 1)
    for q, y, o in (('L', 1, 0.), ('R', -1, .5)):
        u = (t / T_ + o) % 1; x0 = v * T_ * st / 2; sw = np.clip((u - st) / (1 - st), 0, 1); down = u < st; x = np.where(down, x0 - v * T_ * u, -x0 + 2 * x0 * (sw - S(2 * pi * sw) / (2 * pi) * .62)); f = T.c['foot' + q]
        # leaves with the speed of the ground, comes down with it: no scuff
        h = lambda s: -v * T_ * (1 - st) * s; 
        x = np.where(down, x, (2 * sw ** 3 - 3 * sw ** 2 + 1) * -x0 + (sw ** 3 - 2 * sw ** 2 + sw) * (-v * T_ * (1 - st)) + (-2 * sw ** 3 + 3 * sw ** 2) * x0 + (sw ** 3 - sw ** 2) * (-v * T_ * (1 - st)))
        f[:, 0] = x - .5; f[:, 1] = y * (1.25 + .35 * S(pi * sw)); f[:, 2] = 1.75 * np.clip(S(pi * sw ** .85), 0, 1) ** 1.3; f[:, 3] = np.where(down, 34 * ss(.55, 1, u / st) ** 1.3 - 6 * ss(.14, 0, u / st), 34 * ss(.45, 0, sw) + 40 * S(pi * np.clip(sw * 1.5, 0, 1)) * (1 - sw) - 6 * ss(.7, 1, sw)); f[:, 4] = y * 6
        a = 2 * pi * (t / T_ + o) ; hnd = T.c['hand' + q]; sg = -Co(a - .75); hnd[:, 0] = .16 + .24 * sg * am; hnd[:, 1] = y * (.34 - .05 * sg); hnd[:, 2] = -.80 + .07 * np.maximum(sg, 0); T.get('curl' + q, 0.)[:, 0] = 20 - 12 * S(a - 1.6); T.add('Clav' + q, 2, y * -9 * sg * 0 + 10 * y * Co(a - .55) * -1); T.add('Clav' + q, 0, y * 4 * S(a)); hnd[:, 7] = -10 - 14 * S(a - 1.9)
    a = 2 * pi * t / T_; T.c['hips'][:, 0] = -.2 + .18 * S(2 * a + .4); T.c['hips'][:, 1] = .48 * S(a - .05) * am; T.c['hips'][:, 2] = -1.15 - .24 * Co(2 * a - .45) * am
    T.add('Hips', 1, 9 + 1.6 * S(2 * a)); T.add('Hips', 2, -9 * Co(a) * am); T.add('Hips', 0, -4.5 * S(a - .5)); T.add('Waist', 1, 7); T.add('Waist', 2, 7 * Co(a - .35)); T.add('Waist', 0, 3.5 * S(a - .8)); T.add('Chest', 1, 7 + 1.8 * S(2 * a - .7)); T.add('Chest', 2, 12 * Co(a - .6) * am); T.add('Chest', 0, 3.5 * S(a - 1.1)); T.add('Neck1', 1, 8)
    T.add('gaze', 1, 2 + 1.6 * S(2 * a - 1.2) + 3 * lp(1, 2)); T.add('gaze', 2, 2.5 * Co(a - .9) + 20 * pulse(t, 1.5, 2.4, .3) - 9 * pulse(t, 4.0, 4.6, .3)); T.add('gaze', 0, 2 * S(a - 1.)); T.add('Jaw', 1, 5 + 2.5 * S(2 * a)); breath(T, 1.83, .6)
    return build(r, T, True, tail=(22, 0), hackle=-4, seed=1), v
def run(r):
    """on all fours: hind legs throw him, the back bends and opens, the hands catch him one after the other"""
    C, N = 34, 4; T = Track(C * N, {**CALM, 'plantL': ((0, 0, 0), (-1, .5, .3), (1, .1, -.12), (0, 0, -1)), 'plantR': ((0, 0, 0), (-1, -.5, .3), (1, -.1, -.12), (0, 0, -1))}); [T.c.pop(k) for k in ('handL', 'handR')]; t = T.t; v = 46.; T_ = C / F; ph = t / T_; lp = lambda k, p=0: S(2 * pi * k * t / (N * T_) + p); a = 2 * pi * ph
    def leg(o, st, x0, mid, high, late=.5):
        u = (ph + o) % 1; d = u < st; sw = np.clip((u - st) / (1 - st), 0, 1); m = -v * T_ * (1 - st); tr = v * T_ * st
        x = np.where(d, mid + tr / 2 - v * T_ * u, (2 * sw ** 3 - 3 * sw ** 2 + 1) * (mid - tr / 2) + (sw ** 3 - 2 * sw ** 2 + sw) * m * .55 + (-2 * sw ** 3 + 3 * sw ** 2) * (mid + tr / 2) + (sw ** 3 - sw ** 2) * m * .55); return u / st, sw, d, x, high * S(pi * sw) ** 1.15
    for q, y, o in (('L', 1, .0), ('R', -1, .09)):                         # hind feet, nearly together
        u, sw, d, x, z = leg(o, .24, 0, -.4, 3.0); f = T.c['foot' + q]; f[:, 0] = x; f[:, 1] = y * 1.9; f[:, 2] = z; f[:, 3] = np.where(d, 10 + 42 * ss(.35, 1, u), 52 * ss(.5, 0, sw) + 62 * S(pi * np.clip(1.35 * sw, 0, 1)) * (1 - sw) + 10 * ss(.6, 1, sw)); f[:, 4] = y * 5
    DN = {}
    for q, y, o in (('L', 1, .56), ('R', -1, .42)):                        # hands
        u, sw, d, x, z = leg(o, .22, 0, 4.8, 2.7); DN[q] = np.where(d, 1., np.maximum(ss(.12, 0, sw), ss(.88, 1, sw))); f = T.c['plant' + q]; f[:, 0] = x - .9 * S(pi * sw); f[:, 1] = y * (3.1 - .3 * S(pi * sw)); f[:, 2] = 1.25 + z + .5 * np.where(d, ss(.6, 1, u), ss(.25, 0, sw)); dn = np.where(d, 1.0 * ss(.45, 1, u), ss(1, .55, sw)) ; f[:, 6] = 1 - .9 * dn; f[:, 8] = -.12 - 1.1 * dn; f[:, 9] = -1.0 * dn; f[:, 11] = -1 + .75 * dn; LT = np.linalg.norm(r.t[r.I['Middle2' + q]] - r.h[r.I['Hand' + q]]); f[:, 0] += LT * (.98 - f[:, 6] / np.hypot(f[:, 6], f[:, 8])) - .8; T.get('curl' + q, 0.)[:, 0] = -9 + 30 * np.where(d, 0, S(pi * sw)); T.add('Clav' + q, 2, y * (-14 * Co(2 * pi * (ph + o - .08))))
    g = Co(a - 2 * pi * .96)                                               # 1: drawn together over the hind legs, -1: stretched out
    T.c['hips'][:, 0] = -1.7 + .5 * S(a); T.c['hips'][:, 2] = -2.2 + .5 * Co(a - 2 * pi * .42) + .12 * lp(1); T.c['hips'][:, 1] = .14 * S(a + .6)
    T.c['Hips'][:, 1] = 57 + 13 * Co(a - 2 * pi * .60); T.add('Waist', 1, 8 + 11 * g); T.add('Chest', 1, 3 + 9 * np.roll(g, 2)); T.c['Neck1'][:, 1] = -20 - 9 * np.roll(g, 4); T.add('Hips', 2, 3.5 * S(a)); T.add('Chest', 0, 4 * S(a - 1.2)); T.add('Chest', 2, -4 * S(a - .8))
    T.c['gaze'][:, 1] = 8 + 4.5 * S(a - 2 * pi * .5) + 2 * lp(1); T.add('gaze', 2, 2 * lp(1, 1)); T.add('Jaw', 1, 12 + 6 * S(a - 1)); T.add('Tongue', 1, 7 * S(a - 2)); T.add('EarL', 1, -24); T.add('EarR', 1, -24); T.add('Ribs', 1, 4 * S(a - 2.4))
    grounded(r, T, DN)
    for q, y in (('L', 1), ('R', -1)): T.c['plant' + q][:, 3:6] = [-1, .45 * y, .35]
    return build(r, T, True, tail=(6, 0), wag=.4, hackle=-6, seed=2), v
low = lambda **k: {**both({a: b for a, b in k.items() if a.endswith('_')}), **{a: b for a, b in k.items() if not a.endswith('_')}}
def howl(r):
    """he draws breath, the sound climbs out of him from the hips, and he brings the muzzle down on you"""
    n = 186; K = [(0, CALM), (34, low(hips=(-.9, 0, -1.9), Hips=(0, 17, 0), Waist=(0, 13, 0), Chest=(0, 15, 0), Neck1=(0, 12, 0), gaze=(0, 27, 5), Jaw=(0, -15, 0), hand_=((.30, .30, -.72), (-.8, .8, .1), (0, -20, 0)), curl_=46, Clav_=(8, 0, 12))),
      (70, low(hips=(.3, 0, .05), Hips=(0, -7, 0), Waist=(0, -10, 0), Chest=(0, -12, 0), Ribs=(0, -7, 0), Neck1=(0, -18, 0), gaze=(0, -58, -4), Jaw=(0, 2, 0), hand_=((-.16, .58, -.62), (-1, .5, .3), (0, -34, 0)), curl_=-10, Clav_=(-6, 0, -16), Lid_=(0, 40, 0))),
      (126, low(hips=(.45, 0, .1), Hips=(0, -8, 0), Waist=(0, -12, 0), Chest=(0, -14, 0), Ribs=(0, 1, 0), Neck1=(0, -21, 0), gaze=(4, -66, 6), Jaw=(0, 9, 0), hand_=((-.22, .64, -.55), (-1, .5, .3), (0, -40, 0)), curl_=-15, Clav_=(-4, 0, -19), Lid_=(0, 62, 0))),
      (158, low(hips=(.1, 0, -1.5), Hips=(0, 13, 0), Waist=(0, 10, 0), Chest=(0, 12, 0), Neck1=(0, 8, 0), gaze=(0, 14, 0), Jaw=(0, -3, 0), hand_=((.34, .46, -.62), (-.8, .9, .1), (0, -22, 0)), curl_=20, Clav_=(2, 0, 5), Lip_=(0, -12, 0), Brow_=(0, 9, 0), Lid_=(0, 0, 0))), (185, CALM)]
    T = keyed(n, K); t = T.t; h = pulse(t, 1.25, 2.05, .2); T.add('Jaw', 1, h * (1.6 * S(2 * pi * 6.3 * t) + 2.5 * S(2 * pi * 1.4 * t))); T.add('Ribs', 1, h * .9 * S(2 * pi * 7 * t)); T.add('gaze', 1, h * 1.2 * S(2 * pi * 3.3 * t)); T.add('gaze', 2, h * 5 * S(2 * pi * .9 * t)); T.add('hips', 2, h * .05 * S(2 * pi * 5 * t)); T.add('Tongue', 1, -10 * h)
    soft(T, False, gaze=(4, .7), hand=(2.6, .6), curl=(4, .6)); return build(r, T, False, tail=(10, 0), wag=.5, hackle=6), 0
def rake(r):
    """the right hand: drawn back behind the ear, tightening all the while, then torn down across to his left knee"""
    n = 176; K = [(0, CALM), (30, dict(hips=(-1.0, -.5, -1.5), Hips=(0, 9, -20), Waist=(0, 6, -13), Chest=(-4, 6, -18), Neck1=(0, 6, 8), gaze=(-6, 6, 4), Jaw=(0, -6, 0), handR=((-.22, -.52, .34), (-.5, -1, .1), (0, 10, 0)), curlR=-4, handL=((.54, .16, -.34), (-.1, 1, -.5), (0, -6, 0)), curlL=6, ClavR=(-16, 0, -12), footL=((.9, 2.5, 0), 0, 6), footR=((-2.0, -2.5, 0), 6, -26))),
      (55, dict(hips=(-1.5, -.8, -1.95), Hips=(0, 8, -28), Waist=(0, 5, -18), Chest=(-7, 3, -24), Neck1=(0, 8, 12), gaze=(-10, 8, 6), Jaw=(0, 3, 0), handR=((-.40, -.44, .56), (-.5, -1, .4), (0, 24, 0)), curlR=-16, handL=((.66, .06, -.20), (0, 1, -.4), (0, -14, 0)), curlL=-8, ClavR=(-24, 0, -18), footL=((.9, 2.5, 0), 0, 6), footR=((-2.0, -2.5, 0), 14, -26), LipL=(0, -12, 0), LipR=(0, -12, 0))),
      (63, dict(handR=((.40, -.78, .40), (-.4, -1, .5), (0, 16, 0)))), (69, dict(hips=(1.7, .2, -2.3), Hips=(0, 20, 14), Waist=(0, 11, 12), Chest=(3, 12, 16), Neck1=(0, 0, -5), gaze=(5, 12, -2), Jaw=(0, 14, 0), handR=((.88, .02, -.34), (.1, -1, .5), (0, -6, 0)), curlR=8, handL=((.05, .50, -.60), (-.8, .9, .2), (0, -20, 0)), curlL=18, ClavR=(-4, 0, 22), footL=((3.3, 2.5, 0), 0, 4), footR=((-2.0, -2.5, 0), 32, -20))),
      (82, dict(hips=(2.4, .5, -3.0), Hips=(0, 28, 26), Waist=(0, 14, 20), Chest=(6, 17, 26), Neck1=(0, -4, -12), gaze=(8, 16, 0), Jaw=(0, 6, 0), handR=((.50, .42, -.56), (.3, -1, .3), (0, -30, 0)), curlR=34, handL=((-.34, .58, -.38), (-.7, 1, .4), (0, -30, 0)), curlL=26, ClavR=(4, 0, 30), footL=((3.3, 2.5, 0), 0, 4), footR=((-2.0, -2.5, 0), 40, -18))),
      (104, dict(hips=(2.1, .5, -3.2), Hips=(0, 29, 29), Waist=(0, 15, 21), Chest=(6, 18, 27), Neck1=(0, -4, -13), gaze=(4, 10, 6), Jaw=(0, 0, 0), handR=((.40, .42, -.58), (.2, -1, .2), (0, -36, 0)), curlR=40, handL=((-.24, .60, -.48), (-.8, 1, .4), (0, -26, 0)), curlL=14, ClavR=(4, 0, 30), footL=((3.3, 2.5, 0), 0, 4), footR=((-2.0, -2.5, 0), 38, -18))),
      (140, dict(hips=(.6, .2, -1.6), Hips=(0, 13, 8), Waist=(0, 8, 7), Chest=(2, 10, 9), Neck1=(0, 4, -4), gaze=(0, 6, 2), Jaw=(0, -8, 0), handR=((.26, -.30, -.76), (-.8, -.8, .1), (0, -14, 0)), curlR=14, handL=((.20, .46, -.74), (-1, .6, .1), (0, -14, 0)), curlL=12, footL=((1.2, 2.4, .25), 12, 8), footR=((-1.1, -2.4, .0), 6, -14))), (175, CALM)]
    T = keyed(n, K); f = np.arange(n); T.add('footL', 2, 1.3 * np.exp(-((f - 62) / 4.) ** 2) + .8 * np.exp(-((f - 142) / 8.) ** 2)); T.add('footR', 2, .9 * np.exp(-((f - 16) / 6.) ** 2) + .9 * np.exp(-((f - 124) / 8.) ** 2)); T.add('footL', 2, .7 * np.exp(-((f - 12) / 6.) ** 2)); T.add('Ribs', 1, -7 * ss(5, 50, f) * ss(72, 60, f)); act(T); return build(r, T, False, tail=(16, 0), wag=.4, hackle=9), 0
def bite(r):
    """he sinks away from you, opens, and the whole body goes after the jaws; then he tears his head aside"""
    n = 168; fe = dict(footL=((1.4, 2.5, 0), 0, 8), footR=((-1.7, -2.5, 0), 10, -18)); K = [(0, CALM), (28, {**low(hips=(-1.3, 0, -2.3), Hips=(0, 24, -6), Waist=(0, 14, 0), Chest=(0, 12, 4), Neck1=(0, -6, 0), gaze=(6, 10, 0), Jaw=(0, -6, 0), hand_=((.20, .50, -.62), (-.8, 1, .3), (0, -26, 0)), curl_=-4, Clav_=(4, 0, -6), Lip_=(0, -14, 0), Brow_=(0, 11, 0)), **fe}),
      (55, {**low(hips=(-2.3, 0, -3.1), Hips=(0, 31, -9), Waist=(0, 15, -2), Chest=(0, 10, 6), Neck1=(0, -20, 0), gaze=(10, 4, 2), Jaw=(0, 12, 0), hand_=((-.06, .60, -.56), (-.7, 1, .5), (0, -36, 0)), curl_=-14, Clav_=(6, 0, -14), Lip_=(0, -18, 0), Brow_=(0, 12, 0), Ear_=(0, -34, 0)), **fe}),
      (66, {**low(hips=(1.9, 0, -2.5), Hips=(0, 36, 2), Waist=(0, 10, 0), Chest=(0, 6, 0), Neck1=(0, 0, 0), gaze=(-4, 10, 0), Jaw=(0, 20, 0), hand_=((.40, .46, -.40), (-.6, 1, .3), (0, -10, 0)), curl_=-6, Clav_=(0, 0, 10), Lip_=(0, -18, 0), Ear_=(0, -38, 0)), **fe, 'footR': ((-1.7, -2.5, 0), 36, -14)}),
      (72, {**low(hips=(2.9, 0, -2.5), Hips=(0, 38, 4), Waist=(0, 10, 0), Chest=(0, 6, 0), Neck1=(0, 6, 0), gaze=(-8, 13, 0), Jaw=(0, -14, 0), hand_=((.44, .44, -.40), (-.6, 1, .2), (0, -8, 0)), curl_=24, Clav_=(0, 0, 12), Lip_=(0, -12, 0), Ear_=(0, -38, 0)), **fe, 'footR': ((-1.7, -2.5, 0), 44, -14)}),
      (86, {**low(hips=(2.3, .3, -2.9), Hips=(0, 33, 12), Waist=(0, 12, 8), Chest=(6, 9, 10), Neck1=(0, 2, 8), gaze=(20, 20, 40), Jaw=(0, -13, 0), hand_=((.30, .46, -.56), (-.7, 1, .2), (0, -18, 0)), curl_=30, Clav_=(0, 0, 6), Ear_=(0, -24, 0)), **fe, 'footR': ((-1.7, -2.5, 0), 36, -14)}),
      (106, {**low(hips=(1.2, 0, -2.4), Hips=(0, 22, 2), Waist=(0, 11, 2), Chest=(0, 11, 2), Neck1=(0, 4, 0), gaze=(-5, 12, -12), Jaw=(0, 1, 0), hand_=((.24, .42, -.68), (-.8, .9, .2), (0, -18, 0)), curl_=16, Clav_=(0, 0, 2)), **fe}), (136, {**low(hips=(.1, 0, -1.3), Hips=(0, 11, 0), Waist=(0, 7, 0), Chest=(0, 8, 0), Neck1=(0, 4, 0), gaze=(0, 5, 0), Jaw=(0, -9, 0), hand_=((.20, .38, -.79), (-1, .6, .1), (0, -10, 0)), curl_=12), 'footL': ((.5, 2.4, 0), 4, 9), 'footR': ((-1.0, -2.4, 0), 6, -14)}), (167, CALM)]
    T = keyed(n, K); f = np.arange(n); T.add('footL', 2, .9 * np.exp(-((f - 14) / 6.) ** 2) + .7 * np.exp(-((f - 134) / 8.) ** 2)); T.add('footR', 2, .8 * np.exp(-((f - 22) / 6.) ** 2) + .8 * np.exp(-((f - 120) / 8.) ** 2)); act(T); return build(r, T, False, tail=(24, 0), wag=.3, hackle=16), 0
def hit(r):
    n = 100; K = [(0, CALM), (6, {**low(hips=(-1.3, .3, -.9), Hips=(4, -8, 12), Waist=(4, -6, 10), Chest=(7, -5, 15), Neck1=(0, 14, -8), gaze=(16, 10, 34), Jaw=(0, 6, 0), hand_=((.44, .44, -.44), (-.6, 1, 0), (0, 0, 0)), curl_=-16, Lid_=(0, 90, 0), Ear_=(0, -30, 0)), 'footL': CALM['footL'], 'footR': CALM['footR']}),
      (20, {**low(hips=(-2.3, .4, -2.1), Hips=(3, 10, 14), Waist=(3, 9, 9), Chest=(5, 14, 10), Neck1=(0, 10, -4), gaze=(10, 24, 18), Jaw=(0, 2, 0), hand_=((.30, .50, -.60), (-.8, 1, .1), (0, -16, 0)), curl_=10, Lid_=(0, 30, 0), Ear_=(0, -34, 0)), 'footL': ((-.4, 2.3, 0), 4, 10), 'footR': ((-3.0, -2.5, 0), 10, -22)}),
      (50, {**low(hips=(-1.2, 0, -1.9), Hips=(0, 15, 3), Waist=(0, 10, 2), Chest=(0, 12, 0), Neck1=(0, 2, 0), gaze=(-6, 9, -5), Jaw=(0, 3, 0), hand_=((.28, .42, -.68), (-.8, .9, .1), (0, -18, 0)), curl_=22, Lid_=(0, 0, 0), Lip_=(0, -15, 0), Ear_=(0, -28, 0)), 'footL': ((-.4, 2.3, 0), 2, 10), 'footR': ((-2.2, -2.5, 0), 8, -20)}), (99, CALM)]
    T = keyed(n, K); f = np.arange(n); T.add('footR', 2, 1. * np.exp(-((f - 12) / 4.) ** 2) + .8 * np.exp(-((f - 72) / 9.) ** 2)); act(T); return build(r, T, False, tail=(-6, 0), wag=.3, hackle=8), 0
def die(r):
    """the strength goes out of the legs first; he catches himself on his hands, the arms give way, and he lies down on his side"""
    n = 200; st = dict(footL=((-.4, 2.3, 0), 0, 10), footR=((-1.2, -2.3, 0), 10, -12)); G = lambda x, y, yl=1: ((x, y, 1.), (-1, .5 * (1 if y > 0 else -1), .3), (1, .1, -.1), (0, 0, -1)); k0 = dict(kneeL=(1, .5, -.6), kneeR=(1, -.5, -.6))
    K = [(0, {**CALM, 'plantL': G(4, 3), 'plantR': G(4, -3.4), 'plantedL': 0., 'plantedR': 0.}), (14, {**low(hips=(-1.0, .2, -.7), Hips=(3, -4, 8), Waist=(2, -5, 6), Chest=(4, -6, 8), Neck1=(0, -4, 0), gaze=(8, -24, 10), Jaw=(0, 6, 0), hand_=((.10, .60, -.55), (-.8, 1, .2), (0, -20, 0)), curl_=-14), **st, 'plantL': G(4, 3), 'plantR': G(4, -3.4), 'plantedL': 0., 'plantedR': 0.}),
      (48, {**low(hips=(-1.3, .2, -5.0), Hips=(2, 24, 4), Waist=(2, 17, 2), Chest=(2, 20, 0), Neck1=(0, 14, 0), gaze=(4, 36, 0), Jaw=(0, 0, 0), curl_=-6, Clav_=(6, 0, 10)), **k0, 'footL': ((-2.6, 2.3, 0), 60, 10), 'footR': ((-3.0, -2.3, 0), 60, -10), 'plantL': G(5.2, 3.2), 'plantR': G(4.6, -3.6), 'plantedL': 1., 'plantedR': 1.}),
      (84, {**low(hips=(-1.5, .1, -5.3), Hips=(-4, 36, -2), Waist=(-4, 16, 0), Chest=(-5, 14, 0), Neck1=(0, 10, 0), gaze=(-8, 46, -4), Jaw=(0, 2, 0), curl_=-4, Clav_=(10, 0, 14)), **k0, 'footL': ((-3.4, 2.3, 0), 64, 10), 'footR': ((-3.8, -2.3, 0), 64, -10), 'plantL': G(5.2, 3.2), 'plantR': G(4.8, -3.6), 'hang': (.35,)})]
    end = {**low(hips=(-1.6, -1.8, -7.0), Hips=(0, 86, 0), Waist=(0, 8, 0), Chest=(0, 10, 0), Neck1=(0, 6, 0), gaze=(84, 5, 52), Jaw=(0, -2, 0), curl_=16, Clav_=(4, 0, 10), Lid_=(0, 108, 0)), 'spin': 84., 'rollL': 62., 'rollR': 80., 'footL': ((-4.2, 3.2, .5), 20, 128), 'footR': ((-7.2, 1.6, .1), 20, 140), 'kneeL': (.5, 1, .1), 'kneeR': (.4, 1, 0),
      'plantL': ((3.4, 5.6, 1.), (-1, .2, .5), (.5, 1, -.1), (0, 0, -1)), 'plantR': ((6.6, 5.2, 1.), (-.6, .8, .1), (.7, .8, -.1), (0, 0, -1)), 'plantedL': 1., 'plantedR': 1., 'hang': (.1,)}
    K[0][1].update(spin=0., rollL=0., rollR=0.); K[-1][1].update(spin=0., rollL=0., rollR=0., plantedL=1., plantedR=1.)
    K += [(124, {**end, 'Hips': (0, 70, 0), 'spin': 56., 'gaze': (50, 22, 30), 'rollL': 36., 'rollR': 54., 'footL': ((-4.0, 2.9, .5), 40, 80), 'footR': ((-5.6, -.2, .1), 40, 74), 'LidL': (0, 40, 0), 'LidR': (0, 40, 0), 'hang': (.1,)}), (148, end), (199, end)]
    T = keyed(n, K); f = np.arange(n); T.add('Ribs', 1, -5 * np.exp(-((f - 158) / 12.) ** 2)); X = skin(r); body = X[4] & ~X[3]['L'] & ~X[3]['R']
    for _ in range(3): e = np.array([lowest(r, r.mats(*pose(r, gazed(r, T.pose(i)))), body).min() for i in range(n)]) - .05; w = ss(95, 135, f); T.c['hips'][:, 2] -= np.where(e < 0, e, e * w)
    print(r.name, 'hips', T.c['hips'][[90, 110, 125, 150, 199], 2].round(1)); T.c['hips'][:, 2] = spring(T.c['hips'][:, 2], 7, 1, False); dn = ss(40, 52, f); grounded(r, T, dict(L=dn, R=dn)); [T.add('T%d' % j, 2, 9 * ss(100, 150, f)) for j in (1, 2, 3)]; return build(r, T, False, tail=(-4 + 44 * pulse(f, 44, 92, 26), 50 * ss(100, 150, f)), wag=.0, hackle=0), 0
CLIPS = dict(idle=idle, walk=walk, run=run, howl=howl, rake=rake, bite=bite, hit=hit, die=die)
if __name__ == '__main__':
    for w in ('his', 'hers'):
        r = Rig(w)
        for c in sys.argv[1:] or CLIPS: M, v = CLIPS[c](r); np.savez(f'{w}_{c}_clip.npz', m=M, v=v); J = np.linalg.norm(np.diff(np.concatenate([M, M[:1]]) if c in ('idle', 'walk', 'run') else M, axis=0), axis=(2, 3)); a = np.abs(np.diff(J, axis=0)).max(0); j = np.argsort(-a)[:3]; print(w, c, len(M), 'sharpest change', [(r.B[x]['n'], round(float(a[x]), 2)) for x in j], flush=True)
