"""The jointed people (unpose.py's files) as game meshes: python3 export_sailors.py <folder with .bin/.json/.jpg> <out folder>  ->  sailors.glb and ../../SailorData.lua (where each piece sits)."""
import bpy, json, os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
src, out = sys.argv[1:3]
WHO = ['SeWright', 'SeCaller', 'SeMender', 'BoatAesir', 'BoatWoman', 'BoatCaptain', 'BayMender', 'Fisher']
JOIN = {'LowerTorso': ['LowerTorso'], 'UpperTorso': ['UpperTorso'], 'Head': ['Head']}
for s in 'LR': JOIN |= {'UpperArm' + s: ['UpperArm' + s], 'LowerArm' + s: ['LowerArm' + s, 'Hand' + s], 'UpperLeg' + s: ['UpperLeg' + s], 'LowerLeg' + s: ['LowerLeg' + s, 'Foot' + s]}
bpy.ops.wm.read_factory_settings(use_empty=True)
lua = ['--!strict', '-- Purpose: where the pieces of the hired hands\' models sit, measured by film/night/export_sailors.py. Do not edit by hand.',
       '-- Dependencies: none.', '-- Public: SailorData[who] = { h, w, parts = { [piece] = { x, y, z } } }: height and width of the body, middle of each mesh with the feet at 0, front -Z.', '', 'return {']
def calm(who):
    """The upload rule: hardly any red in a picture. Caps and sashes turn brown; nothing dark red beside bone or skin."""
    im = Image.open(f'{src}/{who}.jpg').convert('RGB'); hsv = lambda q: np.asarray(q.convert('HSV')).astype(int).copy(); a = hsv(im); h, s, v = (a[..., i].copy() for i in range(3))
    red = ((h < 11) | (h > 236)) & (s > 112); a[..., 0] = np.where(red, 18, h); a[..., 1] = np.where(red, np.minimum(s * .85, 165), s); a[..., 2] = np.where(red, np.minimum(v * .72, 135), v)
    if who == 'BoatCaptain':  # lining and collar in dark leather brown, also where they touch the bone
        red = ((h < 15) | (h > 200)) & (s > 45); a[..., 0] = np.where(red, 21, h); a[..., 1] = np.where(red, np.minimum(s, 95), s); a[..., 2] = np.where(red, np.minimum(v, 62), v)
        pale = hsv(im.filter(ImageFilter.MedianFilter(21))); edge = red & (pale[..., 1] < 90) & (pale[..., 2] > 135) & ((v > 100) | (s > 150) & (v > 45)); a[edge] = pale[edge]  # thin lines on bone: bone
    if who == 'BayMender':  # matt ash brown hair, clean cloth, ochre stripes
        red = (h < 21) & (s > 92) & (v < 185); near = hsv(im.filter(ImageFilter.MedianFilter(31))); cloth = red & (near[..., 1] < 92) & (near[..., 2] > 80) & (near[..., 2] < 215) & (near[..., 0] > 20)
        a[..., 0] = np.where(red, 24, h); a[..., 1] = np.where(red, np.minimum(s * .4, 78), s); a[..., 2] = np.where(red, 52 + (v - 52) * .45, v)
        lab, n = ndimage.label(cloth); size = ndimage.sum(cloth, lab, np.arange(n + 1)); small = cloth & (size[lab] < 140); a[small] = near[small]; band = cloth & ~small; a[band] = np.stack([np.full(band.sum(), 28), np.full(band.sum(), 118), np.clip(v[band] + 20, 90, 150)], 1)
    if who in ('BoatCaptain', 'BayMender'):  # what is still reddish and lies on something that is not: the ground's own colour
        near = hsv(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'HSV').convert('RGB').filter(ImageFilter.MedianFilter(25))); base = (near[..., 0] > 19) & (near[..., 0] < 200)
        left = ((a[..., 0] < 20) | (a[..., 0] > 222)) & (a[..., 1] > 28) & base; left = ndimage.binary_dilation(left, iterations=1) & base & (v > 100);  # never the dark of eye sockets, never the empty ground
        a[left] = near[left]
    os.makedirs(out + '/clothes', exist_ok=True); p = os.path.abspath(out + '/clothes/' + ('skeleton captain bones and coat' if who == 'BoatCaptain' else 'sailor skin hair and clothes ' + who) + '.jpg')
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'HSV').convert('RGB').save(p, quality=92); return p
for who in WHO:
    j = json.load(open(f'{src}/{who}.json')); a = np.fromfile(f'{src}/{who}.bin', np.float32); n = j['n']
    P, N, U = a[:n * 3].reshape(-1, 3), a[n * 3:n * 6].reshape(-1, 3), a[n * 6:].reshape(-1, 2); at = {p: (s, c) for p, s, c in j['parts']}
    m = bpy.data.materials.new(who); m.use_nodes = True; nt = m.node_tree; t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(calm(who)); nt.links.new(t.outputs[0], nt.nodes['Principled BSDF'].inputs['Base Color'])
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
