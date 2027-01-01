"""What each mine needs on its way into the game. Colours are 0 to 255, places in the mine's own studs."""
import numpy as np
WORK = '/tmp'                                   # the working folders with out/ and web/m/ (made by <mine>.py build and bake)
OUT = '/mnt/project-files/mines/game'
ALL = lambda mat, ratio=1., tint=None: [(mat, None, ratio, tint)]
FLAT = lambda mat, tint=None: [(mat, None, 'flat', tint)]     # hewn or built: flat faces, their own picture
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
lum = lambda e: np.clip(e, 0, 1)


def grey(k):                                    # one quiet colour with a little life in it
    k = np.array(k) / 255.
    return lambda a, b, d, e, noise: k * (.82 + .36 * noise(a, 1.3))[:, None]


def lumps(k):                                   # grown ore: dents dark, edges bright
    k = np.array(k) / 255.
    return lambda a, b, d, e, noise: k * (.55 + .30 * noise(a, .9) + .35 * np.clip(b[:, 2], 0, 1))[:, None]


def leafs(share):                               # foliage: a part of the leaves (two triangles each), the game's grass does the rest
    return lambda c, t, u: np.modf(np.abs(t.sum(1)) * 997.3)[0] < share


def glass(foot, tip):                           # crystals: t[0] runs from the foot (0) to the point (1)
    a, b = np.array(foot) / 255., np.array(tip) / 255.
    return lambda p, n, d, e, noise: (a + (b - a) * np.clip(e[:, :1], 0, 1)) * (.72 + .5 * noise(p, 1.1))[:, None]


def bark(k, moss):                              # roots: moss lies on top
    k, m = np.array(k) / 255., np.array(moss) / 255.
    return lambda a, b, d, e, noise: k * (.55 + .8 * noise(a * [1, 1, .4], 1.6))[:, None] * (1 - (q := (ss(.45, .85, b[:, 2]) * ss(.35, .6, noise(a, 5., 3)))[:, None])) + m * q


TIMBER = dict(wood=FLAT('Timber'), old=FLAT('OldStone'), iron=FLAT('Iron'), rope=ALL('Rope'))
def rim(a, b, d, e, noise):                      # the glow of a cap: strongest at its rim, dark at the stem
    from scipy.spatial import cKDTree; import json
    m = json.load(open('out/scene.json'))['mush']; p = np.array([q['p'] for q in m], float); r = np.array([q['r'] for q in m], float); k = np.argmin(np.linalg.norm(a[:, None] - p[None], axis=2) / r, axis=1); t = np.clip(np.linalg.norm((a - p[k])[:, :2], axis=1) / r[k], 0, 1)
    return np.repeat((.07 + .93 * t ** 2.6)[:, None], 3, 1)


GILL = lambda c, t, u: np.abs(t[:, 0] - 1) < .3
notes = lambda lo, hi: (lambda c, t, u: (np.round(t[:, 2] * 32) >= lo) & (np.round(t[:, 2] * 32) <= hi))
AME = glass((38, 24, 58), (150, 96, 214)); AMG = glass((58, 36, 92), (196, 150, 246))


def coalpaint(M, v, n, c, noise):               # the black steps, and dust that people carried about
    s = M.terr(v[:, 0], v[:, 1])[1]; hall = (v[:, 2] > -193) & (v[:, 2] < -92) & (v[:, 0] > 46)
    k = np.where(hall, ss(-3., -.5, s + 2 * noise(v, 2.5) - 1), 0.) * (1 - .45 * ss(.75, .93, n[:, 2])); dust = .35 * ss(-196, -188, v[:, 2]) * ss(-92, -120, v[:, 2]) * ss(.4, .7, noise(v, 14., 5))
    return c * (1 - .80 * k[:, None]) * (1 - dust)[:, None]



def coalface(M, c, n):                          # the black steps are coal, not painted rock
    return (M.terr(c[:, 0], c[:, 1])[1] > -1.) & (c[:, 2] > -191) & (c[:, 2] < -112) & (c[:, 0] > 46) & (n[:, 2] < .93)

# ---- places and turnings of what moves: [(second, place, turning), ...], the first is how it stands before anybody touches it
_r = lambda i, a: np.array([[[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]], [[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]], [[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]]][i], float)
XYZ = lambda a, b, c: _r(0, a) @ _r(1, b) @ _r(2, c)
I3 = np.eye(3)
still = lambda p, R=I3: [(0, p, R)]


def rotvec(a):
    from scipy.spatial.transform import Rotation
    return Rotation.from_rotvec(a).as_matrix()


def boulders(places, seed=4):                   # a heap that closes a way: [(place, radius)]
    from scipy.spatial import ConvexHull
    g = np.random.default_rng(seed); P = []; N = []; C = []
    for p, r in places:
        q = g.normal(size=(26, 3)); q /= np.linalg.norm(q, axis=1)[:, None]; q *= r * g.uniform(.82, 1.08, (26, 1)) * [1, 1, .85]; h = ConvexHull(q); k = g.uniform(.62, .9)
        for t, e in zip(h.simplices, h.equations):
            a = q[t]; a = a if np.cross(a[1] - a[0], a[2] - a[0]) @ e[:3] > 0 else a[::-1]; P += list(a + p); N += [e[:3]] * 3; C += [[k * (.75 + .25 * e[2])] * 3] * 3
    return np.array(P), np.array(N), np.zeros((len(P), 2)), np.array(C)


def wall(at, face, w, h, seed):                 # boulders over a hole w wide and h high; face = the way through, as an angle
    g = np.random.default_rng(seed); s = np.array([-np.sin(face), np.cos(face), 0]); f = np.array([np.cos(face), np.sin(face), 0]); at = np.array(at, float); L = []
    for z in np.arange(1.2, h, 2.5):
        for u in np.arange(-w + 1.2, w, 2.7): L.append((at + s * (u + g.uniform(-.4, .4)) + f * g.uniform(-.7, .7) + [0, 0, z + g.uniform(-.3, .3)], g.uniform(1.75, 2.3)))
    return dict(rock=boulders(L, seed))


def skip(M):                                    # the ore skip under the crane: floor at 0, hangs 9 under its hook
    B, I = M.Bag(), M.Bag(); V = M.V
    for k in range(5): M.beam(B, V(-2.4 + k * 1.2, -2.9, -.2), V(-2.4 + k * 1.2, 2.9, -.2), 1.12, .34, t=np.array([.9, .84, .76]), seg=1)
    for a in (-1, 1):
        for z in (.5, 1.5): M.beam(B, V(-2.9, a * 2.8, z), V(2.9, a * 2.8, z), .22, .7, t=np.array([.85, .78, .7]), seg=1); M.beam(B, V(a * 2.8, -2.9, z), V(a * 2.8, -1.4, z), .22, .7, t=np.array([.85, .78, .7]), seg=1); M.beam(B, V(a * 2.8, 1.4, z), V(a * 2.8, 2.9, z), .22, .7, t=np.array([.85, .78, .7]), seg=1)
        for b in (-1, 1): M.beam(I, V(a * 2.7, b * 2.7, -.2), V(a * 2.7, b * 2.7, 2.2), .2, .2, t=np.ones(3), seg=1); M.beam(I, V(a * 2.7, b * 2.7, 2.2), V(0, 0, 8.7), .13, .13, t=np.ones(3), seg=1)
    return dict(wood=B.arr(), iron=I.arr())


def lead_poses(M, J):
    L = np.array(J['last']); P = dict(prop=[(0, [101.6, 3.4, J['pz'] + .5], _r(2, .35) @ _r(0, -1.36)), (1.45, [101.6, 3.4, J['pz']], _r(2, .35))])
    P['lastA'] = [(0, L, I3)] + [(1.2 + 1.6 * u, [L[0] - 3.2 * u * u, L[1] + 1.6 * u, L[2] - 5.4 * u * u], XYZ(-.5 * u * u, -1.25 * u * u, 0)) for u in (.25, .5, .75, 1.)] + [(3.6, L + [-3.2, 1.6, -11.4], XYZ(-.5, -1.25, 0))]
    P['lastB'] = [(0, L, I3), (2.5, L, I3), (3.2, L - [0, 0, 5.5], I3)]
    for i, c in enumerate(J['chunks']):
        T = max(.35, (2 * max(c['c'][2] - c['e'][2], .5) / 46) ** .5) if c['k'] == 'roof' else .9
        P[f'c{i}'] = [(0, c['c'], I3), (c['t'], c['c'], I3), (c['t'] + T * .5, np.array(c['c']) * .75 + np.array(c['e']) * .25, rotvec(np.array(c['a']) * .5)), (c['t'] + T, c['e'], rotvec(c['a']))]
    return P


def ame_poses(M, J):
    b = J['bridge']; up_, dn = np.array(b['up'], float), np.array([np.cos(b['t']), 0, np.sin(b['t'])])
    def base(e):
        X = up_ * (1 - e) + dn * e; X /= np.linalg.norm(X); Y = np.array([0, 1, 0]) - X * X[1]; Y /= np.linalg.norm(Y); return np.stack([X, Y, np.cross(X, Y)], 1)
    P = dict(bridge=[(0, b['a'], base(0))] + [(5. * u, b['a'], base(u ** 2.6)) for u in (.3, .5, .65, .8, .9, 1.)] + [(5.2, b['a'], base(.985)), (5.4, b['a'], base(1.))], core=still(J['heart']))
    for i, p in enumerate(J['petals']):
        e = [.50, .88, 1.22][p[4]]; t = .2 + .55 * (2 - p[4]); P[f'p{i}'] = [(0, p[:3], _r(2, p[3])), (t, p[:3], _r(2, p[3]))] + [(t + 2.6 * u, p[:3], _r(2, p[3]) @ _r(1, e * u * u * (3 - 2 * u))) for u in (.33, .66, 1.)]
    for i, c in enumerate(J['chunks']): P[f'c{i}'] = [(0, c['c'], I3), (c['t'], c['c'], I3), (c['t'] + .35, np.array(c['c']) * .6 + np.array(c['e']) * .4 + [0, 0, .8], rotvec(np.array(c['a']) * .5)), (c['t'] + .8, c['e'], rotvec(c['a']))]
    return P


def ruby_ride(M, J):                            # the skip's way: over the gap, up to the crown, round the cave and straight down beside the tower
    pol = lambda r, a, z: [r * np.cos(a), r * np.sin(a), z]
    edge = lambda f: float(M.rt(M.zf(f))) + 4.3
    a0, a1, top = float(M.an(M.G0)), float(M.an(M.G1)), float(M.an(M.F1))
    W = [pol(edge(M.G0) + 3.2, a0, 58.1), pol(edge(M.G0) + 6, a0 + .5 * (a1 - a0), 62.6), pol(edge(M.G1) + 3.2, a1, 66.1)]
    up_ = [pol(24, a1 - .15, 72), pol(28, a1 - .3, 90), pol(24, 4.712, 106), pol(10.4, 4.712, 104.1)]
    round_ = [pol(20, 4.712, 105)] + [pol(28, 4.712 + u * 7.854, 102 - 44 * u) for u in np.linspace(.04, .6, 16)] + [pol(28, np.pi, .7)]
    return dict(crane=dict(piece='skip', stops=dict(gap=0, far=2, crown=6, foot=len(W + up_ + round_) - 1), path=[[round(float(q[0]), 2), round(float(q[2]), 2), round(float(-q[1]), 2)] for q in W + up_ + round_]))


def coal_climb(M, ray):                         # foot of each piece of ladder and its height: the rope, then the rungs up the pillar and the chimney
    out = [([M.HOLE[0], M.HOLE[1], M.Z4 + 1.], -262 - M.Z4)]; z = M.Z4 + .5
    while z < M.Z2 - 1:
        n = 12. if z > -316 else 8.; x = [h.x for q in np.arange(z + .5, z + n, 1.5) if (h := ray((M.GR[0] + (1.2 if q > -316 else 9.), M.GR[1], q), (-1, 0, 0))) is not None]
        if x: out.append(([max(x) + .75, M.GR[1], z], min(n, M.Z2 - .5 - z)))
        z += n
    return out


MINES = {
    'delve': dict(dir='d', module='delve', site='HearthholmDelve', day=[([15, 1, 60], [0, 0, -58], 46, 1.), ([15, 1, 60], [-22, 4, 0], 30, .7)], rock=.28, look=dict(stone='MineRockWarm', tint=[240, 236, 232], rock=[128, 118, 108], floor=[118, 106, 94], mist=[34, 32, 30], timber=[148, 116, 86], old=[96, 82, 68]),
        paint=lambda M, v, n, c, noise: c * (1 - .35 * ss(-52, -59, v[:, 2]))[:, None],
        things={**TIMBER, 'nwood': FLAT('Timber'), 'niron': FLAT('Iron'), 'nold': FLAT('OldStone'), 'coal': ALL('CoalLump'), 'vein*': ALL('CopperOre', .2, lumps((214, 132, 88))), 'leaf': [('Foliage', leafs(.22), 1., None)]},
        moving=dict(wheel={}, bucketF=dict(ore='CopperOre'), bucketE={}, pump={}),
        rockfile='out/rock_slope.npz', more='out/static_neck.npz', more_ways=lambda: dict(approach=__import__('bends').fine(__import__('bends').SLOPE, 2.)[0], neck=__import__('bends').NECK), trim=dict(tunnel=lambda p: p[:, 0] > -112), lamps=[(p, .7) for p in __import__('json').load(open('/tmp/d/out/neck.json'))],
        water=[dict(level=-58., dry=-81.3)], poses=lambda M, J: dict(wheel=still([4, 0, M.WZ]), pump=still([14, 30, -46.6]), bucketE=still([4, M.WR + .15, 0]), bucketF=still([4, -M.WR - .15, -56])),
        rides=lambda M, J: dict(bucket=dict(piece='bucketE', counter='bucketF', stops=dict(ledge=0, wharf=1), path=[[4, 0, -M.WR - .15], [4, -56, -M.WR - .15]])),
        marks=lambda M, J: dict(wheel=[4, 0, M.WZ], pump=[14, 30, -46.6], bucketE=[4, M.WR + .15, 0], bucketF=[4, -M.WR - .15, -56], water=[0, 0, -58]),
        veins=[dict(ore='Coal', way='pathA', n=3, zone=1), dict(ore='Copper', way='gallery', n=5, zone=1, reach=30), dict(ore='Copper', way='pathB', n=3, back=1, zone=2), dict(ore='Iron', way='gallery', n=3, zone=2, reach=40), dict(ore='Lead', way='stair', n=2, zone=2, reach=30, step=6)]),
    'lead': dict(dir='lead', module='lead', site='LeadCave', day=[([147, 2, 60], [143, 4, -8], 50, 1.2)], rock=.24, look=dict(stone='MineRockWarm', tint=[226, 226, 230], rock=[128, 118, 108], floor=[112, 104, 96], mist=[34, 33, 32], timber=[148, 116, 86], old=[96, 82, 68]),
        things={**TIMBER, 'lead': FLAT('LeadBar'), 'stone': FLAT('Rock'), 'vein15': ALL('SilverOre', .25, lumps((176, 186, 200))), 'vein*': ALL('LeadOre', .30, lumps((112, 120, 134))), 'leaf': [('Foliage', lambda c, t, u: leafs(.12)(c, t, u) & (np.hypot(c[:, 0] - 147, c[:, 1] - 2) < 34), 1., None)]},
        moving=dict(prop={}, lastA=dict(rock='Rock', rockd='Rock', lead='LeadOre'), lastB=dict(rock='Rock', rockd='Rock', lead='LeadOre'), **{f'c{i}': dict(rockd='Rock', lead='LeadOre') for i in range(37)}), poses=lead_poses,
        extra=lambda J: dict(roof=[f'c{i}' for i, c in enumerate(J['chunks']) if c['k'] == 'roof'], old=[f'c{i}' for i, c in enumerate(J['chunks']) if c['k'] == 'old']),
        marks=lambda M, J: dict(prop=[101.6, 3.4, J['pz']], last=J['last'], bay=J['bay'], hole=J['hole'], oldfall=J['old'], pillars=[[a[0], a[1], a[2]] for a in J['pill']]),
        veins=[dict(ore='Lead', way='road', n=8, zone=1, reach=30, part=(.25, .95)), dict(ore='Lead', way='crawl', n=5, clear=3.9, zone=2, reach=30, step=4), dict(ore='Silver', way='run', n=2, zone=3, reach=40, step=6)]),
    'amethyst': dict(glow=lambda M: [(p, .5, [190, 122, 240], None) for p in M['lights'][:11]] + [(p, 1.3, [255, 176, 140], 'heart') for p in M['lights'][11:]] + [([130, 26, 0], .35, [255, 150, 120], None)] + [((q[0], q[2], -q[1]), .3 + .05 * i, [190, 122, 240], None) for i, q in enumerate(__import__('json').load(open('out/neck.json')))],  # the crystals are the light
        turf=([-25, 0, 0], 20, lambda c: (c[:, 0] < -8) & (c[:, 2] > -14)), dir='am', module='am', site='AmethystCave', rockfile='out/rock_joined.npz', more_ways=lambda: dict(approach=__import__('bends').fine(__import__('bends').AME, 2.)[0]), more='out/static_neck.npz', rock=.20, look=dict(rock=[104, 98, 116], floor=[96, 90, 106], mist=[30, 24, 42], timber=[148, 116, 86], old=[96, 82, 68]),
        things={'neck': FLAT('Crystal', AMG), 'crys': [('Crystal', notes(0, 0), 'flat', AME)] + [('CrystalGlow', notes(k, k), 'flat', AMG, f'Note{k:02d}') for k in range(1, 33)], 'steps': [('Crystal', notes(0, 0), 'flat', AMG)] + [('CrystalGlow', notes(k, k), 'flat', AMG, f'Step{k:02d}') for k in range(1, 33)],
                'stone': FLAT('Rock')},
        moving=dict(bridge={'crys': 'CrystalGlow', 'steps': 'CrystalGlow', 'crysd': 'CrystalGlow'}, core={'crys': 'Heart', 'steps': 'Heart', 'crysd': 'Heart'}, **{f'p{i}': {'crys': 'CrystalGlow', 'steps': 'CrystalGlow', 'crysd': 'CrystalGlow'} for i in range(18)}, **{f'c{i}': dict(plug='Rock') for i in range(10)}), poses=ame_poses,
        marks=lambda M, J: dict(notes=J['notes'], heart=J['heart'], petals=[p[:3] for p in J['petals']], bridge=J['bridge']['a'], plug=J['plug'], sit=[p[:3] for p in J['sit']], lights=[p[:3] for p in J['lights']]),
        extra=lambda J: dict(petalTurn=[[round(p[3], 4), p[4]] for p in J['petals']], bridgeLean=J['bridge']['t']),
        veins=[dict(ore='Amethyst', way='crack', n=2, zone=1, reach=40, step=8), dict(ore='Amethyst', way='round_heart', n=4, clear=3., zone=2, reach=60, hang=1), dict(ore='Amethyst', way='exit', n=3, clear=2.4, zone=2, reach=12, hang=1)]),
    'sapphire': dict(turf=([-4, 0, 0], 17, lambda c: c[:, 2] > 1.5), dir='sap', module='sap', site='SapphireCave', day=[([0, 0, 14], [6, 0, -20], 60, .8), ([95, 0, -17], [100, 4, -50], 80, .5)], rock=.36, look=dict(rock=[92, 104, 118], floor=[100, 106, 108], mist=[14, 32, 44], timber=[148, 116, 86], old=[96, 82, 68]),
        things={**TIMBER, 'cut': FLAT('OldStone'), 'stone': FLAT('Stone'), 'bronze': FLAT('Bronze'), 'birch': ALL('Bark', .5), 'gem': [('Crystal', None, 'flat', glass((26, 38, 70), (64, 128, 236)))], 'leaf': [('Foliage', leafs(.25), 1., None)]},
        moving=dict(wheel=dict(bronze='Bronze')), poses=lambda M, J: dict(wheel=still(J['wheel'])),
        water=[dict(level=-.5, x=[-99, 47], dry=-50.), dict(level=-17., x=[47, 146.5], dry=-50.), dict(level=-21., x=[146.5, 999], dry=-50.)],
        marks=lambda M, J: dict(wheel=J['wheel'], bells=[b[:3] for b in J['bells']], pool=[0, 0, 0]), extra=lambda J: dict(levels=J['lv'], bellRadius=[b[2] for b in J['bells']]),
        veins=[dict(ore='Sapphire', way='street', n=4, zone=2, reach=40), dict(ore='Sapphire', way='west_stair', n=2, zone=2, reach=40, step=20), dict(ore='Sapphire', way='north_stair', n=3, zone=3, reach=60, step=30, back=1, gap=8)]),
    'emerald': dict(glow=lambda M: [(p, .5, [120, 190, 120], None) for p in ([5, -8, 2], [14, -22, 0], [36, -25, 6], [54, -28, 13], [74, -30, 11], [70, -27, -17], [40, -23, -10])] + [([99, -36, -2], .7, [255, 176, 96], None)] + [(p, 1.5, [150, 214, 120], 'bowl') for p in ([46, -20, 22], [46, -18, -22], [80, -18, 24], [82, -18, -22], [98, -24, 4])],
        turf=([-10, 0, 0], 20, lambda c: c[:, 2] > -5), dir='em', module='em', site='EmeraldCave', day=[([54.5, -16.6, 3], [67.5, -6.9, -31.6], 24, 1.2)], rock=.36, look=dict(rock=[96, 100, 86], floor=[84, 78, 62], mist=[16, 30, 22], timber=[148, 116, 86], old=[96, 82, 68]),
        things={**TIMBER, 'root': ALL('Root', .34, bark((236, 214, 200), (150, 186, 104))), 'tree': ALL('Root', .5, bark((244, 228, 214), (164, 194, 116))), 'gem': [('Crystal', None, 'flat', glass((30, 40, 30), (52, 186, 96)))], 'leaf': [('Foliage', leafs(.25), 1., None)], 'wake': ALL('FoliageGlow')},
        moving=dict(arm=dict(root='Root')), links=dict(arm=('arm', 16)), poses=lambda M, J: {f'arm{i+1:02d}': still([0, 0, 0]) for i in range(16)}, marks=lambda M, J: dict(hole=J['hole'][:3], bowl=J['bowl'], ripe=J['ripe'], arm=J['arm']),
        veins=[dict(ore='Emerald', way='root_stair', n=3, clear=2.6, zone=1, reach=12, hang=1), dict(ore='Emerald', way='mouth', n=2, zone=2, reach=50, step=30), dict(ore='Emerald', way='bridge', n=3, zone=2, reach=50, step=40)]),
    'ruby': dict(rockfile='out/rock_joined.npz', more_ways=lambda: dict(approach=__import__('bends').fine(__import__('bends').RUBY, 2.)[0]), more='out/static_neck.npz', trim=dict(crack=lambda p: p[:, 0] > -100), lamps=[(p, .25) for p in __import__('json').load(open('/tmp/ru/out/neck.json'))],
        dir='ru', module='ru', site='RubyCave', shelf=150., floor=26, day=[([10, 8, 128], [0, 0, 60], 70, 1.2), ([-30, 30, 125], [20, -10, 20], 60, .8)], also=['out/tower.npz'], rock=.20, look=dict(stone='MineRockRed', tint=[240, 236, 230], rock=[122, 72, 50], ground='Sand', floor=[178, 142, 104], mist=[40, 22, 20], timber=[148, 116, 86], old=[96, 82, 68]),
        things={**TIMBER, 'nwood': FLAT('Timber'), 'niron': FLAT('Iron'), 'gem': [('Crystal', None, 'flat', glass((60, 16, 20), (206, 28, 48)))]},
        moving=dict(crane={}, hook={}, great=dict(gem='CrystalGlow'), vein=dict(gem='Crystal')), make=lambda M: dict(skip=skip(M)), rides=ruby_ride, climb=lambda M, ray: [([8.1 * np.cos(M.LA), 8.1 * np.sin(M.LA), 88.2], 17.5)],
        poses=lambda M, J: dict(crane=still([0, 0, 0], _r(2, float(M.an(M.G0)))), hook=still([float(M.rt(58.)) + 7.5, 0, 0]), great=still([0, 0, 0]), vein=still([0, 0, 0]), skip=still([0, 0, 0])),
        marks=lambda M, J: dict(great=J['gb'], vein=J['vein'], hand=J['hand'][:3]),
        veins=[dict(ore='Ruby', way='foot', n=3, zone=1, reach=60, step=4), dict(ore='Ruby', way='ledge', n=5, clear=2.4, zone=2, reach=9, hang=1, gap=8), dict(ore='Ruby', way='ledge2', n=3, clear=2.4, zone=3, reach=9, hang=1)]),
    'coal': dict(turf=([0, 0, 0], 20, lambda c: c[:, 2] > -8), dir='coal', module='coal', site='CoalCave', rock=.30, paint=coalpaint, look=dict(stone='MineRockWarm', tint=[186, 184, 190], rock=[104, 98, 96], floor=[104, 92, 80], mist=[24, 22, 26], timber=[148, 116, 86], old=[96, 82, 68]),
        things={**TIMBER, 'stone': FLAT('Brick'), 'coal': ALL('CoalLump', .6), 'ore': ALL('GreatSeam', .7, lumps((150, 172, 178))),
                'mush': [('MushStem', lambda c, t, u: t[:, 0] < .3, .5, lambda a, b, d, e, noise: np.array([.40, .50, .43]) * (.6 + .5 * noise(a * [1, 1, .3], 2.))[:, None]), ('MushGill', GILL, 1., rim),
                         ('MushCap', lambda c, t, u: t[:, 0] > 1.5, 1., lambda a, b, d, e, noise: np.array([.10, .17, .15]) + np.array([.18, .28, .22]) * ss(.62, .72, noise(a, 1.9, 4))[:, None])]},
        rockfile='out/rock_joined.npz', more_ways=lambda: dict(gallery_mouth=__import__('bends').MOUTH), moving=dict(cage={}, wheel={}, grate={}), make=lambda M: dict(wall=wall([79.6, 27.4, M.Z2 - .4], .85, 4.4, 8.6, 6), wall2=wall([31.6, 47.6, M.Z3 - .8], -1.33, 3.6, 7.4, 9)), own=('CoalFace', coalface), climb=coal_climb, water=[],
        poses=lambda M, J: dict(cage=still([0, 0, 0]), wheel=still([0, 0, 32.2]), wall=still([0, 0, 0]), wall2=still([0, 0, 0]), grate=[(0, J['grate'], I3)] + [(1.4 * u, np.array(J['grate']) + [-3 * (1 - np.cos(1.75 * u)), 0, 3 * np.sin(1.75 * u)], _r(1, -1.75 * u)) for u in (.25, .5, .75, 1.)]),
        rides=lambda M, J: dict(cage=dict(piece='cage', stops=dict(head=0, day=1, steps=2, workings=3), path=[[0, 0, 0], [0, M.Z1, 0], [0, M.Z2, 0], [0, M.Z3, 0]])),
        marks=lambda M, J: dict(cage=[0, 0, 0], wheel=[0, 0, 32.2], grate=J['grate'], furnace=J['fu'], anvil=J['anvil'], wall=J['plug'], pool=J['pool'], seam=J['seam'], hole=J['hole'], caps=[m['p'] for m in J['mush'] if not m['s']], floors=[[0, 0, M.Z1], [0, 0, M.Z2], [0, 0, M.Z3]]), extra=lambda J: dict(capRadius=[m['r'] for m in J['mush'] if not m['s']]),
        veins=[dict(ore='Coal', way='hall', n=8, zone=1, reach=46, step=4, part=(.3, 1)), dict(ore='Coal', way='down', n=3, clear=2.6, zone=2, reach=30, hang=1), dict(ore='Coal', way='work', n=5, clear=3.9, back=1.4, zone=2, reach=30, gap=8), dict(ore='Iron', way='work', n=2, clear=2.6, zone=2, reach=30, gap=7, hang=1), dict(ore='ColdIron', way='quiet', n=5, zone=3, reach=70, step=7, gap=8, back=1), dict(ore='Coal', way='down', n=3, clear=2.6, zone=3, reach=9, part=(.5, 1), hang=1)]),
}


def seam(k0, k1):                               # a join: the mine's own rock at its start turns into the dark wet rock of the sea below
    a, b = np.array(k0, float), np.array(k1, float); top = np.maximum(a, b)
    def paint(M, v, n, c, noise):
        from scipy.spatial import cKDTree
        P, u = M.fine(M.PATHS[M.NOW]); s = u[cKDTree(P).query(v)[1]] / u[-1]; t = ss(.05, .72, s + .10 * (noise(v, 9.) - .5))[:, None]; wet = ss(.52, .30, n[:, 2]) * ss(.35, .9, s) * .18
        return c * ((a * (1 - t) + b * t) / top) * (1 - wet)[:, None]
    return paint, [int(q) for q in top]


SEA = [80, 84, 82]                              # with the sea's own rock picture on it this comes to about 62, 70, 74
for _n, _k, _site, _rock in (('bend_stair', 'stair', 'DrownedStair', [128, 118, 108]), ('bend_gallery', 'gallery', 'AxholmGallery', [104, 98, 96]), ('bend_run', 'run', 'GalleryRun', None)):
    _p, _top = seam(_rock or [104, 98, 96], SEA if _rock else [104, 98, 96])
    MINES[_n] = dict(dir=_n, module='bends', now=_k, site=_site, rock=.16, far=1e9, look=dict(stone='MineRockSea' if _rock else 'MineRockWarm', tint=[226, 226, 226], rock=_top, floor=[int(q * .92) for q in _top], mist=dict(stair=[34, 32, 30]).get(_k, [24, 22, 26]), sea=[20, 34, 42], timber=[118, 98, 80], old=[84, 80, 76]), paint=_p, things={**TIMBER, 'cut': FLAT('OldStone'), 'collar': FLAT('Rock')}, size=46., extra=lambda J: dict(path=[[q[0], q[2], -q[1]] for q in J['path']]))


# the ways between the mines (joins.py): each begins in one mine's rock and ends in the other's
def between(rock_a, rock_b, wet):                # like seam, with the water's dark line in the middle
    a, b = np.array(rock_a, float), np.array(rock_b, float); top = np.maximum(a, b)
    def paint(M, v, n, c, noise):
        from scipy.spatial import cKDTree
        K = M.PLANS[M.NOW]; P, u = M.fine(M.PATHS[M.NOW]); s = u[cKDTree(P).query(v)[1]] / u[-1]; t = ss(.3, .7, s + .12 * (noise(v, 9.) - .5))[:, None]; line = ss(wet + 1.2, wet - .6, v[:, 2] + .8 * noise(v, 5.)) * .34
        return c * 1.06 * ((a * (1 - t) + b * t) / top) * (1 - line)[:, None]
    return paint, [int(q) for q in top]


def _glow():
    import json; return [((p[0], p[2], -p[1]), e, c, None) for p, e, c in json.load(open('out/scene.json'))['glow']]


MUSH = MINES['coal']['things']['mush']
GEMS = dict(shield=((30, 40, 30), (52, 186, 96)), root=((26, 38, 70), (64, 128, 236)), hoist=((38, 24, 58), (150, 96, 214)))
for _n, _site, _a, _b, _wet, _mist, _tint, _stone in (
        ('shield', 'ShieldPool', [128, 118, 108], [112, 116, 98], -5, [22, 32, 26], [224, 228, 220], 'MineRockWarm'), ('cistern', 'RedCistern', [112, 110, 102], [150, 118, 96], -3, [36, 30, 24], [226, 218, 206], 'MineRockWarm'),
        ('root', 'RootWater', [104, 98, 116], [92, 104, 118], -4.5, [20, 30, 44], [214, 220, 232], 'MineRockSea'), ('needle', 'NeedleLake', [104, 98, 96], [122, 116, 108], -4, [18, 30, 30], [216, 222, 220], 'MineRockSea'), ('hoist', 'BucketWell', [128, 118, 108], [104, 98, 116], -30, [32, 27, 42], [222, 216, 226], 'MineRockWarm')):
    _p, _top = between(_a, _b, _wet)
    MINES['way_' + _n] = dict(dir='way_' + _n, module='joins', now=_n, site=_site, rock=.17, far=1e9, size=46., paint=_p, look=dict(stone=_stone, tint=_tint, rock=_top, floor=[int(q * .9) for q in _top], mist=_mist, timber=[126, 102, 80], old=[96, 88, 80]),
        things={**TIMBER, 'cut': FLAT('OldStone'), 'bronze': FLAT('Bronze'), 'statue': FLAT('OldStone'), 'root': ALL('Root', .6, bark((226, 206, 192), (150, 186, 104))), 'mush': MUSH, 'gem': FLAT('Crystal', glass(*GEMS.get(_n, GEMS['hoist']))), 'glow': FLAT('CrystalGlow', AMG)},
        glow=lambda M: _glow(), make=lambda M: M.moves(M.NOW)[0], poses=lambda M, J: M.moves(M.NOW)[1], water=[dict(level=float(_wet), dry={'cistern': -16.}.get(_n))], extra=lambda J: dict(path=[[q[0], q[2], -q[1]] for q in J['path']]),
        climb=(lambda M, ray: [(M.Lay('hoist').at(70.6, M.LADDER, -34.), 34.6)]) if _n == 'hoist' else None)
