"""The Coal Cave's lift stop "the Old Workings": the boards become a door of two leaves with a bar, and the cage has a way out on that side.
    python3 liftstop.py build            -> <OUT>/LiftStop.glb + LiftStop.json
    python3 liftstop.py still out.jpg open|shut cx,cy,cz lx,ly,lz [exposure]
Needs the walk's sources (/tmp/coal: coal.py, delve.py) and the imported files CoalCave.glb and MineOpenings.glb."""
import bpy, json, math, os, sys, numpy as np
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import game
from game import Out, up, cf
from mathutils import Vector as Q, Matrix as Mx
MO = '/mnt/project-files/mines/studio-turn-joins/MineOpenings.glb'; CO = '/mnt/project-files/mines/studio-turn-31dec/CoalCave.glb'; OUT = os.environ.get('LIFT', '/tmp/lift'); os.makedirs(OUT, exist_ok=True)
Z3 = -250.; DK = (.42, .41, .43); HX, HY = 3.85, 7.15                       # hinges: so far from the middle, so far from the shaft's axis
TIMES = np.linspace(0, 1, 7)
ease = lambda t: t * t * (3 - 2 * t)
def corners(o):
    me = o.data; M = o.matrix_world; l = np.empty(len(me.loops), 'i4'); me.loops.foreach_get('vertex_index', l); v = np.array([M @ p.co for p in me.vertices])[l]; n = np.array([M.to_3x3() @ q.vector for q in me.corner_normals])
    c = np.empty(len(l) * 4, 'f4'); me.color_attributes[0].data.foreach_get('color_srgb', c); return v, n, c.reshape(-1, 4)[:, :3]
def rot(a): return np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
def build():
    sys.path[:0] = ['/tmp/coal']; import coal; from coal import Bag, beam, tint, V, WD, IR, lathe, tubep
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=MO); old = corners(next(o for o in bpy.data.objects if o.name == 'CoalCave__Timber_wood_01')); O = Out()
    # the old boards go: every beam is its own loose piece, and only the six lie in this box
    p, n, c = old; t = p.reshape(-1, 3, 3); m = ((np.abs(t[..., 0]) < 4.3) & (t[..., 1] > 6.0) & (t[..., 1] < 7.4) & (t[..., 2] > Z3 - .2) & (t[..., 2] < Z3 + 8.3)).all(1); print('triangles taken out', m.sum(), 'of', len(m)); k = np.repeat(~m, 3)
    w = Bag(); rb = np.random.default_rng(5)
    for s in (-1, 1): beam(w, (s * 4.25, HY, Z3 - .6), (s * 4.25, HY, Z3 + 8.2), .75, .75, t=tint(.7, .1, WD))      # posts and lintel of the door
    for j in range(5): beam(w, (-3.3 + j * 1.65, 8.5, Z3 - .14), (-3.3 + j * 1.65, 5.65, Z3 + .62), 1.55, .24, t=tint(.7, .2, WD), seg=1)      # a threshold over the gap to the shaft
    beam(w, (-5.1, HY, Z3 + 8.45), (5.1, HY, Z3 + 8.45), .8, .8, t=tint(.72, .1, WD)); q = w.arr()
    O.add('CoalCave__Timber_wood_01', np.r_[p[k], q[0]], np.r_[n[k], q[1]], np.r_[c[k], np.clip(q[3], 0, 1)], np.zeros((k.sum() + len(q[0]), 2)), mat='Timber')
    parts, poses = [], {}
    def add(name, bag, mat, move): a = bag.arr(); O.add(f'CoalCave__Move_{move}_{name}', a[0], a[1], np.clip(a[3], 0, 1), a[2], mat=mat, move=move)
    for s, name in ((-1, 'leafleft'), (1, 'leafright')):       # a leaf about its own hinge: crooked old boards, two battens, two straps
        w, i = Bag(), Bag(); d = -s
        for j in range(6): z = 1.0 + j * 1.15; a, b = rb.uniform(-.1, .1, 2); beam(w, (d * (.05 if j % 2 else -.02), 0, z + a), (d * (HX - rb.uniform(.1, .32)), 0, z + b), .24, .93, t=tint(.4, .18, WD), seg=1)
        for x in (.75, 3.0): beam(w, (d * x, .26, .5), (d * x, .26, 7.3), .62, .28, t=tint(.4, .08, WD), seg=1)
        for z in (1.9, 6.0): beam(i, (d * -.1, .18, z), (d * 2.3, .18, z), .08, .34, t=DK, seg=1, c=.02); beam(i, (0, .1, z - .35), (0, .1, z + .35), .3, .3, t=DK, seg=1, c=.06)
        beam(i, (d * 2.3, .4, 3.48), (d * 2.3, 1.32, 3.48), .5, .16, t=DK, seg=1, c=.02); beam(i, (d * 2.3, 1.32, 3.4), (d * 2.3, 1.32, 4.3), .5, .16, t=DK, seg=1, c=.02)
        add('wood', w, 'Timber', name); add('iron', i, 'Iron', name); poses[name] = [[round(.9 + 1.5 * t, 2)] + cf((s * HX, HY, Z3), rot(d * ease(t) * math.radians(98))) for t in TIMES]; poses[name] = [[0] + poses[name][0][1:]] + poses[name]
    w, i = Bag(), Bag(); beam(w, (-3.2, 0, 0), (3.2, 0, 0), .6, .66, t=(1.6, 1.6, 1.55), seg=6); [beam(i, (x - .16, 0, 0), (x + .16, 0, 0), .68, .74, t=DK, seg=1, c=.06) for x in (-2.95, 2.95)]; add('wood', w, 'Timber', 'doorbar'); add('iron', i, 'Iron', 'doorbar')      # pale where hands have worn it, shod with iron
    def lift(t):      # out of its hooks and back, then on end against the rock beside the door
        a = ease(max(0, t * 1.25 - .25)); b = ease(min(1, t * 1.6)); A = math.radians(98.5) * a
        return cf((-3.66 * a, HY + .9 + (12.3 - HY - .9) * b, Z3 + 3.87 + .7 * math.sin(math.pi * min(1, t * 2)) * (1 - a) - .6 * a), np.array([[math.cos(A), 0, -math.sin(A)], [0, 1, 0], [math.sin(A), 0, math.cos(A)]]))
    poses['doorbar'] = [[round(1.5 * t, 2)] + lift(t) for t in np.linspace(0, 1, 11)]
    # the cage: one railed side (south), the others stay open for the stops, a rope hangs coiled at the posts
    w, i = Bag(), Bag();
    for j in range(9): beam(w, (-4.6 + j * 1.15, -4.6, -.2), (-4.6 + j * 1.15, 4.6, -.2), 1.08, .34, t=tint(.95, .2, WD), seg=1)
    for a in (-1, 1):
        for b in (-1, 1): beam(w, (a * 4.4, b * 4.4, -.4), (a * 4.4, b * 4.4, 9.3), .6, .6, t=tint(.9, .1, WD))
        beam(w, (-4.7, a * 4.4, 9.3), (4.7, a * 4.4, 9.3), .7, .7); beam(w, (a * 4.4, -4.7, 9.3), (a * 4.4, 4.7, 9.3), .7, .7)
        for b in (-1, 1): beam(i, (a * 4.4, b * 4.4, 9.6), (0, 0, 14), .18, .18, t=IR)
        beam(w, (a * 4.4, 4.4, 7.6), (a * 2.9, 4.4, 9.1), .3, .3, t=tint(.9, .1, WD), seg=1)
    beam(w, (-4.4, -4.4, 3.4), (4.4, -4.4, 3.4), .3, .5); beam(w, (-4.4, -4.4, .2), (4.4, -4.4, 3.4), .25, .25); beam(w, (0, -4.6, 9.4), (0, 4.6, 9.4), .6, .6); beam(i, (0, 0, 9.2), (0, 0, 7.7), .1, .1, t=IR)
    lathe(i, (0, 0, 7.), [(.5, 0), (.42, .12), (.08, .45), (.05, .7)], 8, IR); lathe(i, (0, 0, 5.65), [(.0, 0), (.5, .0), (.5, .14), (.4, .16)], 8, IR); beam(i, (3.9, -3.2, 0), (3.9, -3.2, 3.), .2, .2, t=IR)
    add('wood', w, 'Timber', 'cage'); add('iron', i, 'Iron', 'cage')
    O.write(f'{OUT}/LiftStop.glb'); json.dump(dict(parts=O.parts, poses=poses), open(f'{OUT}/LiftStop.json', 'w')); print([(q['name'], q['tris'], q['at'], q['size']) for q in O.parts])
def still():
    # the whole mine as Studio has it, with the new pieces in the place of the old ones, drawn by check.py
    out, state, cam, look = sys.argv[2:6]; D = json.load(open(f'{OUT}/LiftStop.json')); base = json.load(open(os.environ['COALJSON']))
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=CO); gone = {'Timber_wood_01', 'Move_cage_wood', 'Move_cage_iron'}
    far = [o for o in bpy.data.objects if o.name in gone or o.type == 'MESH' and (o.matrix_world.translation - Q((10, 30, Z3))).length > 130]; [bpy.data.objects.remove(o) for o in far]; bpy.ops.import_scene.gltf(filepath=f'{OUT}/LiftStop.glb')
    for o in bpy.data.objects:
        o.name = o.name.replace('CoalCave__', '')
        for s_ in o.material_slots: n = s_.material.name.split('.')[0]; s_.material = bpy.data.materials.get(n) or s_.material
    here = f'{OUT}/now'; os.makedirs(here + '/coal', exist_ok=True); base['poses'].update(D['poses']); base['poses']['cage'] = [[0] + cf((0, 0, Z3), np.eye(3))]
    if state != 'open': base['poses'] = {k: v[:1] for k, v in base['poses'].items()}
    [base['marks'].pop(k, None) for k in D['poses'].keys() | {'cage'}]; base['lamps'] = [q for q in base['lamps'] if abs(q['at'][1] + 250) < 40]
    bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=f'{here}/coal/CoalCave.glb', export_yup=True, export_image_format='NONE', export_vertex_color='ACTIVE', export_all_vertex_colors=False); json.dump(base, open(f'{here}/coal/CoalCave.json', 'w'))
{'build': build, 'still': still}[sys.argv[1]]()
