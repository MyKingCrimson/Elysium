"""The liquid of a blood strike: two skinned splash meshes and, for each, a thin shell that glows round its outline.
Usage: python3 roblox/models/strikefx/blood_splash.py   -> out/blood/BloodStrikeSplash<A|B>[Glow].fbx, splashes.json (for the viewer)
Dark liquid only: a sheet that opens into fingers with round heads and loose drops. No body, no wound, no red.
Space (Studio's): +X away from the one who was hit, +Z along the cut, +Y across both; 1 unit = 1 stud; the origin is where
it leaves the cut. Bones: "Root" and "F<finger>_<1..3>" along each finger, none with a parent: StrikeSchools places each one."""
import json, os, sys
import bpy, bmesh
import numpy as np
from mathutils.bvhtree import BVHTree
from skimage.measure import marching_cubes

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out', 'blood'); os.makedirs(OUT, exist_ok=True)
STUDIO_SCALE = 0.01
TRIS = 600          # the liquid of each mesh; with its drops, body and shell together stay near 1,500
STEP = 0.075        # studs per cell of the field the shape is cut from
SHELL = 0.06        # studs the glowing shell stands off the liquid where it is thin; it sinks into the thick parts, so the rim comes and goes
# each finger: side at the root, side at the tip, reach, how far it lifts (Y), radius of its neck and of its head
KINDS = {
    'A': [(-.55, -2.5, 3.0, .9, .10, .22), (-.28, -1.15, 4.7, -.4, .13, .20), (.02, .25, 3.7, 1.3, .11, .28), (.3, 1.3, 5.2, .3, .12, .19), (.55, 2.7, 3.3, -.6, .09, .24)],
    'B': [(-.5, -2.0, 4.4, .2, .12, .21), (-.25, -.9, 3.0, 1.2, .10, .26), (.05, .1, 5.0, -.5, .14, .20), (.28, 1.7, 3.8, 1.0, .11, .23), (.52, 2.3, 2.6, -.9, .09, .25)],
}

def finger(f, s):
    """Point of finger f at s (0 root, 1 head): all leave from one point, then each bends off to its side."""
    z0, z1, reach, lift, _, _ = f
    s = np.asarray(s, float)
    return np.stack([reach * s, lift * s ** 1.6 + .18 * np.sin(s * 5 + z1 * 3), z0 * (1 - np.exp(-s * 9)) + (z1 - z0) * s ** 1.25 + .16 * np.sin(s * 6 + reach * 2)], -1)

def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)

def capsule(P, a, b, ra, rb):
    ab = b - a; t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(P - (a + t[..., None] * ab), axis=-1) - (ra + (rb - ra) * t)

def build(kind):
    F = KINDS[kind]
    lo, hi = np.array([-.6, -1.9, -3.4]), np.array([6.3, 2.4, 3.5])
    ax = [np.arange(l, h, STEP) for l, h in zip(lo, hi)]
    P = np.stack(np.meshgrid(*ax, indexing='ij'), -1).astype(np.float32); d = np.full(P.shape[:3], 9., np.float32)
    for i, f in enumerate(F):
        neck, head = f[4], f[5]; n = 18; S = np.linspace(0, 1, n + 1); Q = finger(f, S)
        # pointed where it left the cut, full in the sheet, then thin with a bead or two; heads differ: some heavy, some run out to a point
        heavy = i % 2 == (kind == 'A')
        R = neck * (.45 + 1.0 * np.exp(-((S - .3) / .16) ** 2) + .55 * np.exp(-((S - .62 - .06 * i % .2) / .05) ** 2)) * np.clip(.2 + S * 5, 0, 1)
        R *= np.where(S > .8, 1 - (S - .8) * (1 if heavy else 3.2), 1)
        if heavy: R = np.maximum(R, head * np.exp(-((S - .97) / .055) ** 2))
        for k in range(n): d = smin(d, capsule(P, Q[k], Q[k + 1], R[k], R[k + 1]), .11)
        # a short tongue off its side, thrown up from the rim of the sheet
        a = finger(f, .42); b = a + np.array([.75, .55 * (-1) ** i, .35 * np.sign(f[1])]) * (.8 + .3 * (i % 3)); m = (a + b) / 2 + np.array([.12, .02, 0])
        d = smin(d, capsule(P, a, m, neck * .8, neck * .45), .13); d = smin(d, capsule(P, m, b, neck * .45, neck * .75), .07)
    # the sheet between neighbours: stretched thin, its far rim scalloped, holes torn in it where it opens
    for i in range(len(F) - 1):
        reach = (.6, .44, .52, .4)[i % 4]
        for s in np.arange(.05, reach, .03):
            if (.24 < s < .36 and i in (0, 2)) or (.3 < s < .4 and i == 3): continue
            a, b = finger(F[i], s), finger(F[i + 1], s); sag = (a + b) / 2 + np.array([-.35 * s, .22 * (-1) ** i * s, 0])
            rr = .07 if s < reach - .04 else .1
            d = smin(d, capsule(P, a, sag, rr, rr * .8), .07); d = smin(d, capsule(P, sag, b, rr * .8, rr), .07)
    v, f, _, _ = marching_cubes(d, 0, spacing=(STEP,) * 3); v += lo
    return v, f[:, ::-1]

def tidy(name, v, f, count, out):
    me = bpy.data.meshes.new(name); me.from_pydata([(-x, z, y) for x, y, z in v], [], f.tolist()); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    m = ob.modifiers.new('s', 'SMOOTH'); m.factor = .5; m.iterations = 2; bpy.ops.object.modifier_apply(modifier='s')
    m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = count / len(me.polygons); m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
    if out:   # the shell: a little larger and turned inside out, so only its far side shows, as a rim round the liquid
        bm = bmesh.new(); bm.from_mesh(me); bm.normal_update()
        tree = BVHTree.FromBMesh(bm); push = []
        for x in bm.verts:
            hit = tree.ray_cast(x.co - x.normal * .004, -x.normal)[3]; thick = hit if hit else .1
            wave = .5 + .5 * np.sin(x.co.x * 2.3 + x.co.y * 3.1 + x.co.z * 2.7)
            push.append(np.clip((.5 - thick) / .35, 0, 1) * (.25 + .75 * wave) * 1.35 - .35)
        for x, k in zip(bm.verts, push): x.co += x.normal * out * k
        bmesh.ops.reverse_faces(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.update(); return ob

def drops(ob, kind, out):
    """Loose drops off the fingers' ends, long in the direction they fly: three round balls (their rim shell coarser)."""
    rng = np.random.default_rng(3 if kind == 'A' else 8); bm = bmesh.new(); bm.from_mesh(ob.data)
    for i, f in list(enumerate(KINDS[kind]))[::2]:
        run = finger(f, 1.) - finger(f, .9); run /= np.linalg.norm(run)
        c = finger(f, 1.) + run * (.38 + .12 * i % .3) + rng.normal(0, .1, 3); r = f[5] * (.55 + .2 * (i % 2))
        made = bmesh.ops.create_icosphere(bm, subdivisions=1 if out else 2, radius=1)['verts']
        for x in made:
            p = np.array([-x.co.x, x.co.z, x.co.y]); along = p @ run
            q = c + (p + run * along * .7) * r + (p * out if out else 0); x.co = (-q[0], q[2], q[1])
        if out: bmesh.ops.reverse_faces(bm, faces=list({g for x in made for g in x.link_faces}))
    bm.normal_update(); bm.to_mesh(ob.data); bm.free()
    for p in ob.data.polygons: p.use_smooth = True
    ob.data.update()

def studio(ob): return np.array([(-c.co.x, c.co.z, c.co.y) for c in ob.data.vertices])

def weights(V, F):
    """Each vertex follows the two nearest joints along its finger, shared with the neighbour finger near the sheet."""
    names = ['Root'] + ['F%d_%d' % (i + 1, k) for i in range(len(F)) for k in (1, 2, 3)]
    S = np.linspace(0, 1.3, 53); lines = [finger(f, S) for f in F]; W = np.zeros((len(V), len(names)))
    D = np.stack([np.linalg.norm(V[:, None] - L[None], axis=-1) for L in lines], 1)   # vertex, finger, sample
    near, where = D.min(-1), S[D.argmin(-1)]
    share = np.exp(-(near - near.min(1, keepdims=True)) / (.12 + .25 * (1 - np.clip(where.min(1, keepdims=True) * 2, 0, 1))))
    keep = np.argsort(-share, 1)[:, :2]
    for n in range(len(V)):
        for i in keep[n]:
            s = min(where[n, i], 1.) * 3; k = min(int(s), 2); t = s - k
            a = 0 if k == 0 else 1 + i * 3 + k - 1; b = 1 + i * 3 + k
            W[n, a] += share[n, i] * (1 - t); W[n, b] += share[n, i] * t
    W[W < .03] = 0; return names, W / W.sum(1, keepdims=True)

def rig(ob, names, W, joints):
    data = bpy.data.armatures.new(ob.name + 'Rig'); arm = bpy.data.objects.new(ob.name + 'Rig', data); bpy.context.scene.collection.objects.link(arm)
    bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = arm; arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
    for n, (x, y, z) in zip(names, joints):
        b = data.edit_bones.new(n); b.head = (-x, z, y); b.tail = (-x, z, y + .15)
    bpy.ops.object.mode_set(mode='OBJECT')
    for k, n in enumerate(names):
        g = ob.vertex_groups.new(name=n)
        for i in np.nonzero(W[:, k])[0]: g.add([int(i)], float(W[i, k]), 'REPLACE')
    ob.parent = arm; ob.modifiers.new('Rig', 'ARMATURE').object = arm; return arm

data = {}
for kind, F in KINDS.items():
    v, f = build(kind)
    joints = [np.zeros(3)] + [finger(x, s) for x in F for s in (1 / 3, 2 / 3, 1.)]
    for shell in (0, SHELL):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        name = 'BloodStrikeSplash' + kind + ('Glow' if shell else '')
        ob = tidy(name, v, f, TRIS, shell); drops(ob, kind, shell); V = studio(ob); names, W = weights(V, F); arm = rig(ob, names, W, joints)
        assert (W > 0).sum(1).max() <= 4
        me = ob.data; N = np.array([(-n.vector.x, n.vector.z, n.vector.y) for n in me.vertex_normals])
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); arm.select_set(True)
        bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, name + '.fbx'), use_selection=True, add_leaf_bones=False, bake_anim=False, global_scale=STUDIO_SCALE, mesh_smooth_type='FACE')
        order = np.argsort(-W, 1)[:, :4]
        data[name] = {'v': V.round(4).tolist(), 'n': N.round(3).tolist(), 'f': [list(p.vertices) for p in me.polygons], 'j': order.tolist(), 'w': np.take_along_axis(W, order, 1).round(4).tolist(),
                      'bones': names, 'rest': np.round(joints, 4).tolist()}
        print(name, len(me.polygons), 'triangles', V.min(0).round(2), V.max(0).round(2))
json.dump(data, open(os.path.join(OUT, 'splashes.json'), 'w'))
