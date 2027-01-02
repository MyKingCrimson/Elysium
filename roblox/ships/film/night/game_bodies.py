"""The hired hands for the pictures, in the game's own proportions: python3 game_bodies.py <folder of the town figures' rest poses (road_people.py Who rig)> <out folder>
Who is who: ShipSailors.lua; what they wear there is what cast.py dresses them in for the picture. The town's figures are drawn taller than a body in the game stands: every limb is put where the game has it."""
import json, sys
import numpy as np
src, out = sys.argv[1:3]
WHO = dict(SeWright='ShWright', SeCaller='ShCaller', SeMender='ShMender', BoatAesir='ShAesir', BoatWoman='ShWoman', BoatCaptain='ShMate', BayMender='ShScarf', Fisher='ShFisher', DeckOrc='ShOrc', DeckTiefling='ShTief')
J = ['LowerTorso', 'UpperTorso', 'Head', 'UpperArmL', 'LowerArmL', 'HandL', 'UpperArmR', 'LowerArmR', 'HandR', 'UpperLegL', 'LowerLegL', 'FootL', 'UpperLegR', 'LowerLegR', 'FootR']
# limb: middle and height in the drawing, middle and height in the game
BOX = dict(UpperTorso=(3.9, 1.6, 3.2, 1.6), LowerTorso=(2.9, .4, 2.2, .4), UpperArm=(4.1, 1.2, 3.37, 1.24), LowerArm=(2.97, 1.05, 2.776, 1.12), Hand=(2.3, .3, 2.125, .3), UpperLeg=(2.1, 1.2, 1.58, 1.36), LowerLeg=(.9, 1.2, .8, 1.3), Foot=(.15, .3, .15, .3))
MID = dict(LowerTorso=(0, 2.2), UpperTorso=(0, 3.2), Head=(0, 4.6), UpperArm=(1.5, 3.37), LowerArm=(1.5, 2.64), UpperLeg=(.5, 1.58), LowerLeg=(.5, .86), Foot=(.5, .15))  # SailorData.lua
for who, name in WHO.items():
    j = json.load(open(f'{src}/{name}.json')); a = np.fromfile(f'{src}/{name}.bin', np.float32); n, h = j['n'], j['h']
    P, N, U = a[:n * 3].reshape(-1, 3).copy(), a[n * 3:n * 6].reshape(-1, 3), a[n * 6:n * 8].reshape(-1, 2); part = a[n * 8:n * 12].reshape(-1, 4)[:, 0].astype(int)
    for i, q in enumerate(J):
        m = part == i
        if q == 'Head': P[m, 1] += (4.0 - 4.7) * h; continue
        y0, s0, y1, s1 = BOX[q.rstrip('LR') if q[-1] in 'LR' else q]; P[m, 1] = y1 * h + (P[m, 1] - y0 * h) * (s1 / s0)
    order = []; parts = []; at = 0
    for i, q in enumerate(J):
        tri = np.where(part[::3] == i)[0]; idx = (tri[:, None] * 3 + np.arange(3)).ravel(); order.append(idx); parts.append([q, at, len(idx)]); at += len(idx)
    o = np.concatenate(order); np.concatenate([P[o].ravel(), N[o].ravel(), U[o].ravel()]).astype(np.float32).tofile(f'{out}/{who}.bin')
    mid = {q + s: [x * j['w'] * (-1 if s == 'L' else 1), y * h, 0] for q, (x, y) in MID.items() for s in (('L', 'R') if x else ('',))}
    json.dump(dict(n=len(o), h=.82 * h, w=j['w'], mid=mid, parts=parts), open(f'{out}/{who}.json', 'w')); open(f'{out}/{who}.jpg', 'wb').write(open(f'{src}/{name}.jpg', 'rb').read()); print(who, len(o) // 3)
