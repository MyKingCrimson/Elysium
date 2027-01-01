"""Step 1 of the armour surfaces: reads the armour packs (.fbx) into geo<k>.pkl. Needs bpy and numpy.
python3 read_packs.py OUTDIR LIST.txt K OF    LIST.txt = one .fbx per line; run OF copies side by side with K = 0 .. OF-1."""
import bpy, os, pickle, sys, numpy as np
out_dir, listing, k, of = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
out = {}
for f in open(listing).read().split('\n')[k::of]:
    if not f: continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    try: bpy.ops.import_scene.fbx(filepath=f)
    except Exception as e: print('CANNOT READ', f, str(e)[:80]); continue
    for o in bpy.data.objects:
        if o.type != 'MESH': continue
        me = o.data; me.calc_loop_triangles()
        out.setdefault(o.name.split('.')[0], []).append((f, np.array([o.matrix_world @ x.co for x in me.vertices], np.float32), np.array([t.vertices[:] for t in me.loop_triangles], np.int32)))
pickle.dump(out, open(os.path.join(out_dir, 'geo%d.pkl' % k), 'wb'))
