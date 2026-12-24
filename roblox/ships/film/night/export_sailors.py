"""The jointed people (unpose.py's files) as game meshes: python3 export_sailors.py <folder with .bin/.json/.jpg> <out folder>  ->  sailors.glb and ../../SailorData.lua (where each piece sits)."""
import bpy, json, os, sys
import numpy as np
src, out = sys.argv[1:3]
WHO = ['SeWright', 'SeCaller', 'SeMender', 'BoatAesir', 'BoatWoman', 'BoatCaptain', 'BayMender', 'Fisher']
JOIN = {'LowerTorso': ['LowerTorso'], 'UpperTorso': ['UpperTorso'], 'Head': ['Head']}
for s in 'LR': JOIN |= {'UpperArm' + s: ['UpperArm' + s], 'LowerArm' + s: ['LowerArm' + s, 'Hand' + s], 'UpperLeg' + s: ['UpperLeg' + s], 'LowerLeg' + s: ['LowerLeg' + s, 'Foot' + s]}
bpy.ops.wm.read_factory_settings(use_empty=True)
lua = ['--!strict', '-- Purpose: where the pieces of the hired hands\' models sit, measured by film/night/export_sailors.py. Do not edit by hand.',
       '-- Dependencies: none.', '-- Public: SailorData[who] = { h, w, parts = { [piece] = { x, y, z } } }: height and width of the body, middle of each mesh with the feet at 0, front -Z.', '', 'return {']
for who in WHO:
    j = json.load(open(f'{src}/{who}.json')); a = np.fromfile(f'{src}/{who}.bin', np.float32); n = j['n']
    P, N, U = a[:n * 3].reshape(-1, 3), a[n * 3:n * 6].reshape(-1, 3), a[n * 6:].reshape(-1, 2); at = {p: (s, c) for p, s, c in j['parts']}
    m = bpy.data.materials.new(who); m.use_nodes = True; nt = m.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.abspath(f'{src}/{who}.jpg')); nt.links.new(t.outputs[0], nt.nodes['Principled BSDF'].inputs['Base Color'])
    lua.append(f"\t{who} = {{ h = {j['h']}, w = {j['w']}, parts = {{"); tris = 0
    for piece, names in JOIN.items():
        I = np.concatenate([np.arange(at[q][0], at[q][0] + at[q][1]) for q in names]).astype(int); p = P[I]; mid = (p.max(0) + p.min(0)) / 2
        v, inv = np.unique(np.round(p - mid, 4), axis=0, return_inverse=True); F = inv.reshape(-1, 3); ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])
        me = bpy.data.meshes.new(f'{who}_{piece}'); me.from_pydata(v.tolist(), [], F[ok].tolist()); lay = me.uv_layers.new(name='UVMap'); lay.data.foreach_set('uv', U[I].reshape(-1, 3, 2)[ok].astype(np.float32).ravel())
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.set_sharp_from_angle(angle=.7); me.materials.append(m); me.validate(); me.update()
        o = bpy.data.objects.new(me.name, me); o.location = mid.tolist(); bpy.context.collection.objects.link(o); tris += len(me.polygons)
        lua.append(f'\t\t{piece} = {{ {mid[0]:.3f}, {mid[1]:.3f}, {mid[2]:.3f} }},')
    lua.append('\t} },'); print(who, tris)
lua.append('} :: { [string]: { h: number, w: number, parts: { [string]: { number } } } }'); lua.append('')
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'SailorData.lua'), 'w').write('\n'.join(lua))
bpy.ops.export_scene.gltf(filepath=out + '/sailors.glb', export_format='GLB', export_yup=False, export_image_format='JPEG')
