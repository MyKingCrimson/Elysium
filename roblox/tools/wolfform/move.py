"""The wolf form's skeleton: forward and backward joints, and the poses that test it. Every bone rests unrotated, so one set of angles fits him and her.
Angles: degrees about x (ahead), y (left), z (up), in the parent's axes. + about y tips forward / bends down, for L and R alike; .m() mirrors."""
import json, numpy as np, math
D_ = '/tmp/wolf/rig/'; V = lambda *a: np.array(a, float); unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
def rot(ax, d):
    a = math.radians(d); x, y, z = unit(np.array(ax, float)); c, s = math.cos(a), math.sin(a); K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]]); return np.eye(3) + s * K + (1 - c) * K @ K
def eul(r): return rot((0, 0, 1), r[2]) @ rot((0, 1, 0), r[1]) @ rot((1, 0, 0), r[0])
def between(a, b):
    a, b = unit(a), unit(b); c = np.cross(a, b); s = np.linalg.norm(c); return np.eye(3) if s < 1e-8 else rot(c, math.degrees(math.atan2(s, a @ b)))
class Rig:
    def __init__(s, name):
        s.name = name; s.B = json.load(open(D_ + name + '_bones.json')); s.n = len(s.B); s.I = {b['n']: i for i, b in enumerate(s.B)}; s.par = [s.I[b['p']] if b['p'] else -1 for b in s.B]; s.h = np.array([b['h'] for b in s.B]); s.t = np.array([b['t'] for b in s.B])
        q = lambda n: s.h[s.I[n]]; s.leg = {k: (np.linalg.norm(q('Shin' + k) - q('Thigh' + k)), np.linalg.norm(q('Foot' + k) - q('Shin' + k))) for k in 'LR'}; s.arm = {k: (np.linalg.norm(q('Fore' + k) - q('Arm' + k)), np.linalg.norm(q('Hand' + k) - q('Fore' + k))) for k in 'LR'}
    def fk(s, L, off=(0, 0, 0), base=np.eye(3)):
        """L {bone: 3x3 in the parent's axes} -> world rotations and joint places"""
        R = np.zeros((s.n, 3, 3)); p = np.zeros((s.n, 3))
        for i, b in enumerate(s.B):
            l = L.get(b['n'], np.eye(3)); j = s.par[i]
            if j < 0: R[i] = base @ l; p[i] = base @ s.h[i] + off
            else: R[i] = R[j] @ l; p[i] = p[j] + R[j] @ (s.h[i] - s.h[j])
        return R, p
    def mats(s, R, p): M = np.tile(np.eye(4), (s.n, 1, 1)); M[:, :3, :3] = R; M[:, :3, 3] = p - np.einsum('nij,nj->ni', R, s.h); return M
    def two(s, L, off, a, b, c, target, pole):
        """bend a and b so that joint c lands on target; pole: where the middle joint points"""
        R, p = s.fk(L, off); ia, ib, ic = s.I[a], s.I[b], s.I[c]; l1 = np.linalg.norm(s.h[ib] - s.h[ia]); l2 = np.linalg.norm(s.h[ic] - s.h[ib]); d = np.array(target, float) - p[ia]; r = np.linalg.norm(d); q0, q1 = .90 * (l1 + l2), .09 * (l1 + l2); r = q0 + q1 * (1 - math.exp(-(r - q0) / q1)) if a[0] == 'A' and r > q0 else r; r = np.clip(r, abs(l1 - l2) * 1.02 + .05, (l1 + l2) * .995); d = unit(d)
        x = (l1 * l1 - l2 * l2 + r * r) / (2 * r); hgt = math.sqrt(max(l1 * l1 - x * x, 0)); pl = np.array(pole, float); pl = unit(pl - d * (pl @ d)); mid = p[ia] + d * x + pl * hgt; end = p[ia] + d * r
        def aim(u0, k0, u1, k1):                                          # the bone keeps its bending plane: no twist sneaks in
            f = lambda u, k: (lambda u, k: np.stack([u, k, np.cross(u, k)], 1))(unit(u), unit(k - unit(u) * (k @ unit(u)))); return f(u1, k1) @ f(u0, k0).T
        nr = np.cross(s.h[ib] - s.h[ia], s.h[ic] - s.h[ib]); nr = unit(nr); nw = unit(np.cross(mid - p[ia], end - mid)); Ra = aim(s.h[ib] - s.h[ia], nr, mid - p[ia], nw); Rb = aim(s.h[ic] - s.h[ib], nr, end - mid, nw); j = s.par[ia]; L[a] = R[j].T @ Ra; L[b] = Ra.T @ Rb; return Rb, end
def pose(s, P, wrld=True):
    """P: hips (dx, dy, dz), any bone: angles; hand L/R: (place of the wrist from the shoulder, in arm lengths, where the elbow points, angles of the hand); foot L/R: (place of the ball, pitch, yaw)"""
    k = 1.; L = {b: eul(a) for b, a in P.items() if b in s.I}; off = np.array(P.get('hips', (0, 0, 0)), float)
    for y, q in ((1, 'L'), (-1, 'R')):
        f = P.get('foot' + q)
        if f:
            at, pitch, yaw = f; F = rot((0, 0, 1), yaw) @ rot((0, 1, 0), pitch) @ rot((1, 0, 0), P.get('roll' + q, 0.)); hf, ht = s.h[s.I['Foot' + q]], s.h[s.I['Toe' + q]]; toe = np.array(at, float) + V(0, 0, ht[2]); ank = toe + F @ (hf - ht)
            Rb, end = s.two(L, off, 'Thigh' + q, 'Shin' + q, 'Foot' + q, ank, P.get('knee' + q, (1, .25 * y, .1))); L['Foot' + q] = Rb.T @ F; tl = P.get('toe' + q); L['Toe' + q] = rot((0, 1, 0), -pitch if tl is None and pitch > 0 else tl or 0)
        f = P.get('hand' + q)
        if f:
            at, pole, ang = f; _, p = s.fk(L, off); Rb, end = s.two(L, off, 'Arm' + q, 'Fore' + q, 'Hand' + q, p[s.I['Arm' + q]] + np.array(at, float) * sum(s.arm[q]), pole); L['Hand' + q] = eul(ang)
        f = P.get('plant' + q); was = {b + q: L.get(b + q, np.eye(3)) for b in ('Arm', 'Fore', 'Hand')}
        if f:                                                              # hand on the ground or on a wall: wrist in the world, elbow, where the fingers and the palm look
            at, pole, fd, pd = f; Rb, end = s.two(L, off, 'Arm' + q, 'Fore' + q, 'Hand' + q, np.array(at, float), pole); fr = lambda a, b: (lambda a, b: np.stack([a, b, np.cross(a, b)], 1))(unit(np.array(a, float)), unit(np.array(b, float) - unit(np.array(a, float)) * (np.array(b, float) @ unit(np.array(a, float)))))
            L['Hand' + q] = Rb.T @ fr(fd, pd) @ fr(unit(s.h[s.I['Middle1' + q]] - s.h[s.I['Hand' + q]]), s.palm(q)).T; u = P.get('planted' + q, 1.)
            for b in was: L[b] = part(was[b], L[b], u)
        if 'curl' + q in P:
            c = P['curl' + q]
            hd = unit(s.t[s.I['Hand' + q]] - s.h[s.I['Hand' + q]]); ac = np.cross(hd, unit(s.h[s.I['Index1' + q]] - s.h[s.I['Little1' + q]])); ax = unit(s.h[s.I['Index1' + q]] - s.h[s.I['Little1' + q]]); sgn = 1. if np.cross(ax, hd) @ s.palm(q) > 0 else -1.
            for f_ in ('Index', 'Middle', 'Ring', 'Little', 'Thumb'): w = .55 if f_ == 'Thumb' else 1.; L[f_ + '1' + q] = rot(ax, sgn * c * w); L[f_ + '2' + q] = rot(ax, sgn * c * 1.1 * w)
    R, _ = s.fk(L, off); hang = P.get('hang', (.8,))[0]
    for n in [n for n in s.I if n[:5] in ('Braid', 'Beard') and n[-1] == '1']:                                                       # braids hang, however the head tips
        W = R[s.par[s.I[n]]]; yaw = math.degrees(math.atan2(W[1, 0], W[0, 0])); D = rot((0, 0, 1), yaw) @ W.T; an = math.degrees(math.acos(np.clip((np.trace(D) - 1) / 2, -1, 1))); ax = V(D[2, 1] - D[1, 2], D[0, 2] - D[2, 0], D[1, 0] - D[0, 1])
        if an > .5: L[n] = W.T @ rot(ax, an * hang) @ W @ L.get(n, np.eye(3))
    return s.fk(L, off)
def palm(s, q): W, m = s.h[s.I['Hand' + q]], s.h[s.I['Middle2' + q]]; t = s.t[s.I['Middle2' + q]]; f = unit(m - W); d = t - m; return unit(d - f * (d @ f))   # the fingers rest slightly bent: towards the palm
Rig.palm = palm
def part(A, B, u):
    D = B @ A.T; an = math.degrees(math.acos(np.clip((np.trace(D) - 1) / 2, -1, 1))); return B if an < .01 or u >= 1 else rot(V(D[2, 1] - D[1, 2], D[0, 2] - D[2, 0], D[1, 0] - D[0, 1]), an * u) @ A
def mix(A, B, u):
    """between two poses"""
    o = {}
    for q in 'LR':
        if ('plant' + q in A) != ('plant' + q in B): o['planted' + q] = u if 'plant' + q in B else 1 - u
    for k in set(A) | set(B):
        if k[:-1] in ('plant', 'hand') and (k in A) != (k in B): o[k] = A.get(k) or B.get(k); continue
        a, b = A.get(k), B.get(k); a = zero(b) if a is None else a; b = zero(a) if b is None else b; o[k] = lerp(a, b, u)
    return o
def zero(x): return tuple(zero(q) for q in x) if isinstance(x, (tuple, list)) else 0.
def lerp(a, b, u): return tuple(lerp(p, q, u) for p, q in zip(a, b)) if isinstance(a, (tuple, list)) else a + (b - a) * u
