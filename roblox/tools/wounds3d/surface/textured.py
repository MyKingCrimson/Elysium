"""For the pictures: the armour of some sets with its own textures, as the game wears it. Needs bpy.
python3 textured.py OUTDIR GEODIR SET ...      OUTDIR holds dressed.pkl (dress.py); writes armour.js and <texture>.png there"""
import bpy, glob, json, os, pickle, sys
import numpy as np
out, geo_dir, names = sys.argv[1], sys.argv[2], sys.argv[3:]; dressed = pickle.load(open(os.path.join(out, 'dressed.pkl'), 'rb'))
need, home = {m[0]: m for s in names for ms in dressed[s]['models'].values() for m in ms}, {}
for g in glob.glob(os.path.join(geo_dir, 'geo*.pkl')):
    for n, versions in pickle.load(open(g, 'rb')).items():
        for f, v, t in versions if n in need else []:
            w = need[n][1]
            if v.shape == w.shape and np.abs(v - w).max() < 1e-5: home.setdefault(n, f)
print(len(need), 'meshes,', len(home), 'found'); meshes = {}
for f in sorted(set(home.values())):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=f)
    for o in list(bpy.data.objects):
        n = o.name.split('.')[0]
        if o.type != 'MESH' or home.get(n) != f or n in meshes: continue
        me = o.data; me.calc_loop_triangles(); v = np.array([o.matrix_world @ x.co for x in me.vertices]); w = np.stack([-v[:, 0], v[:, 2], v[:, 1]], 1) * 100; w = w - (w.max(0) + w.min(0)) / 2 + need[n][3]
        N = np.array(o.matrix_world.to_3x3().inverted_safe().transposed()); nr = np.array([c.vector for c in me.corner_normals]) @ N.T; nr = np.stack([-nr[:, 0], nr[:, 2], nr[:, 1]], 1); nr /= np.linalg.norm(nr, axis=1)[:, None]
        L = np.array([t.loops[:] for t in me.loop_triangles]).ravel(); at = np.array([l.vertex_index for l in me.loops]); uv = np.array([d.uv[:] for d in me.uv_layers[0].data]); maps = {}
        for slot in o.material_slots:
            for node in slot.material.node_tree.nodes if slot.material and slot.material.use_nodes else []:
                for kind in ('Color', 'Normal', 'Roughness', 'Metalness'):
                    if node.type == 'TEX_IMAGE' and node.image and kind in node.image.name and node.image.has_data | bool(node.image.packed_file):
                        file = node.image.name.split('.')[0] + '.png'; maps[kind] = file
                        if not os.path.exists(os.path.join(out, file)):
                            open(os.path.join(out, file), 'wb').write(node.image.packed_file.data) if node.image.packed_file else node.image.save(filepath=os.path.join(out, file))
        meshes[n] = {'v': w[at[L]].round(4).ravel().tolist(), 'n': nr[L].round(3).ravel().tolist(), 'uv': uv[L].round(4).ravel().tolist(), 'maps': maps}
data = {s: {part: [m[0] for m in ms] for part, ms in dressed[s]['models'].items()} for s in names}
open(os.path.join(out, 'armour.js'), 'w').write('window.ARMOUR=%s;window.ARMOUR_MESHES=%s' % (json.dumps(data), json.dumps(meshes)))
print({k: sum(k in m['maps'] for m in meshes.values()) for k in ('Color', 'Normal', 'Roughness', 'Metalness')}, len(meshes))
