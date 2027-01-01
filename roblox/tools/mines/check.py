"""One picture of a mine, drawn from its game pieces only (the glb and the json, as Studio gets them).
    python3 check.py <mine> <out.jpg> cx,cy,cz lx,ly,lz [fov] [exposure] [extra lights x,y,z,r,g,b,watt ...]   places in the mine's own studs"""
import bpy, json, os, sys, math, numpy as np
from mathutils import Vector as Q
from mines import MINES, OUT
n, out, c, l = sys.argv[1:5]; fov = float(sys.argv[5]) if len(sys.argv) > 5 else 70; ex = float(sys.argv[6]) if len(sys.argv) > 6 else 0
K = MINES[n]; D = json.load(open(f'{OUT}/{n}/{K["site"]}.json')); L = D['look']; TX = '/mnt/project-files/mines/delve/src/tex/'
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{OUT}/{n}/{K["site"]}.glb')
col = lambda k: [((q / 255 + .055) / 1.055) ** 2.4 for q in k] + [1]
LOOK = dict(Rock=('rock', L['rock'], .9), Floor=('floor_soft', L['floor'], .85), Land=('rock', L['rock'], 1), Turf=('turf', [84, 92, 56], 1), Timber=('wood*', L['timber'], .8), OldStone=('old*', [150, 150, 146], .85), Stone=('old*', [150, 146, 140], .9), Brick=('old*', [150, 96, 72], .9),
    Iron=(0, [92, 92, 96], .45, 1), Rope=(0, [255, 255, 255], 1), CoalLump=(0, [34, 34, 38], .35), LeadBar=(0, [110, 116, 128], .5, 1), CopperOre=(0, [255] * 3, .38, 1), LeadOre=(0, [255] * 3, .5, 1), SilverOre=(0, [255] * 3, .3, 1), silver=(0, [190, 200, 212], .3, 1), GreatSeam=(0, [255] * 3, .25, 1),
    Crystal=(0, [255] * 3, .15), CrystalGlow=(0, [255] * 3, .15, 0, .25), Heart=(0, [255, 190, 120], .2, 0, 6), Bronze=(0, [128, 96, 52], .4, 1), Root=(0, [255] * 3, .8), Bark=(0, [200, 196, 188], .8), Foliage=(0, [120, 150, 90], .8), FoliageGlow=(0, [255] * 3, .8, 0, .5), MushStem=(0, [255] * 3, .7), MushCap=(0, [255] * 3, .5), MushGill=(0, [62, 128, 104], .7, 0, .7))
WS = '/mnt/project-files/world-surfaces/'; STONE = dict(MineRockWarm='mine_a', MineRockRed=None, MineRockSea='sea_a')      # '=' the picture brings its own colour: (file, studs a tile is wide, 0 = by its own place on the piece)
if L.get('stone'): LOOK['Rock'] = LOOK['Land'] = (('=', (WS + f'rock-v3/textures/{STONE[L["stone"]]}_Color.png' if STONE[L['stone']] else f'/mnt/project-files/mines/upload/{L["stone"]}_Color.png'), 20), L['tint'], .9)
if L.get('ground'): LOOK['Floor'] = (0, L['floor'], .95)
LOOK['Timber'] = (('=', WS + 'rock-v3/textures/beams_Color.png', 0), [255] * 3, .8); LOOK['Root'] = (('=', WS + 'orchard/color/apple_bark.png', 9), [255] * 3, .9)
FOG = [float(q) for q in os.environ['FOG'].split(',')] if 'FOG' in os.environ else None     # FOG=r,g,b,studs  mist colour and the distance at which two thirds are gone
for m in bpy.data.materials:
    q = LOOK.get(m.name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear(); N = nt.nodes.new; o = N('ShaderNodeOutputMaterial'); b = N('ShaderNodeBsdfPrincipled'); nt.links.new(b.outputs[0], o.inputs[0])
    if q is None: print('no look for', m.name); q = (0, [255, 0, 255], 1)
    b.inputs['Roughness'].default_value = q[2]; b.inputs['Metallic'].default_value = q[3] if len(q) > 3 else 0
    a = N('ShaderNodeVertexColor'); a.layer_name = 'Color'; mx = N('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs[0].default_value = 1; nt.links.new(a.outputs[0], mx.inputs[6]); mx.inputs[7].default_value = col(q[1]); last = mx.outputs[2]
    if q[0] == 'turf': # Roblox' own grass, drawn from noise
        g = N('ShaderNodeNewGeometry'); s1, s2 = N('ShaderNodeTexNoise'), N('ShaderNodeTexNoise'); s1.inputs['Scale'].default_value = 2.6; s1.inputs['Detail'].default_value = 8; s2.inputs['Scale'].default_value = .07; m2 = N('ShaderNodeMix'); m2.data_type = 'RGBA'; m2.blend_type = 'MULTIPLY'; m2.inputs[0].default_value = 1
        [nt.links.new(g.outputs[0], k.inputs[0]) for k in (s1, s2)]; ad = N('ShaderNodeMath'); ad.operation = 'MULTIPLY'; nt.links.new(s1.outputs[0], ad.inputs[0]); nt.links.new(s2.outputs[0], ad.inputs[1]); gn = N('ShaderNodeMath'); gn.operation = 'MULTIPLY'; gn.inputs[1].default_value = 5; nt.links.new(ad.outputs[0], gn.inputs[0])
        nt.links.new(last, m2.inputs[6]); nt.links.new(gn.outputs[0], m2.inputs[7]); last = m2.outputs[2]; bp = N('ShaderNodeBump'); bp.inputs['Strength'].default_value = .8; bp.inputs['Distance'].default_value = .5; nt.links.new(s1.outputs[0], bp.inputs['Height']); nt.links.new(bp.outputs[0], b.inputs['Normal'])
    elif q[0] and q[0][0] == '=':
        t = N('ShaderNodeTexImage'); t.image = bpy.data.images.load(q[0][1], check_existing=True)
        if q[0][2]: t.projection = 'BOX'; t.projection_blend = .3; g = N('ShaderNodeNewGeometry'); s = N('ShaderNodeVectorMath'); s.operation = 'SCALE'; s.inputs[3].default_value = 1 / q[0][2]; nt.links.new(g.outputs[0], s.inputs[0]); nt.links.new(s.outputs[0], t.inputs[0])
        m2 = N('ShaderNodeMix'); m2.data_type = 'RGBA'; m2.blend_type = 'MULTIPLY'; m2.inputs[0].default_value = 1; nt.links.new(last, m2.inputs[6]); nt.links.new(t.outputs[0], m2.inputs[7]); last = m2.outputs[2]
        bw = N('ShaderNodeRGBToBW'); nt.links.new(t.outputs[0], bw.inputs[0]); bp = N('ShaderNodeBump'); bp.inputs['Strength'].default_value = .7; bp.inputs['Distance'].default_value = .35; nt.links.new(bw.outputs[0], bp.inputs['Height']); nt.links.new(bp.outputs[0], b.inputs['Normal'])
    elif q[0]:
        t = N('ShaderNodeTexImage'); t.image = bpy.data.images.load(TX + q[0].strip('*') + '.png', check_existing=True); m2 = N('ShaderNodeMix'); m2.data_type = 'RGBA'; m2.blend_type = 'MULTIPLY'; m2.inputs[0].default_value = 1; nt.links.new(last, m2.inputs[6])
        if q[0][-1] != '*': t.projection = 'BOX'; t.projection_blend = .3; g = N('ShaderNodeNewGeometry'); s = N('ShaderNodeVectorMath'); s.operation = 'SCALE'; s.inputs[3].default_value = 1 / (22 if q[0] == 'rock' else 11); nt.links.new(g.outputs[0], s.inputs[0]); nt.links.new(s.outputs[0], t.inputs[0])
        px = np.array(t.image.pixels[:4 * 40000]).reshape(-1, 4)[:, :3].mean(); gn = N('ShaderNodeVectorMath'); gn.operation = 'SCALE'; gn.inputs[3].default_value = .8 / max(px ** 2.2, .02) if q[0][:4] in ('rock', 'floo') else 1.6
        bw = N('ShaderNodeRGBToBW'); nt.links.new(t.outputs[0], bw.inputs[0]); nt.links.new(bw.outputs[0], gn.inputs[0]); nt.links.new(gn.outputs[0], m2.inputs[7]); last = m2.outputs[2]; bp = N('ShaderNodeBump'); bp.inputs['Strength'].default_value = .5; bp.inputs['Distance'].default_value = .25; nt.links.new(bw.outputs[0], bp.inputs['Height']); nt.links.new(bp.outputs[0], b.inputs['Normal'])
    nt.links.new(last, b.inputs['Base Color'])
    if FOG: # mist by distance, as the game's air does it
        cd = N('ShaderNodeCameraData'); f = N('ShaderNodeMath'); f.operation = 'MULTIPLY'; f.inputs[1].default_value = -1 / FOG[3]; nt.links.new(cd.outputs['View Distance'], f.inputs[0]); e = N('ShaderNodeMath'); e.operation = 'EXPONENT'; nt.links.new(f.outputs[0], e.inputs[0])
        em = N('ShaderNodeEmission'); em.inputs[0].default_value = col(FOG[:3]); em.inputs[1].default_value = float(os.environ.get('GLOW', 1)); ms = N('ShaderNodeMixShader'); nt.links.new(e.outputs[0], ms.inputs[0]); nt.links.new(em.outputs[0], ms.inputs[1]); nt.links.new(b.outputs[0], ms.inputs[2]); nt.links.new(ms.outputs[0], o.inputs[0])
    if len(q) > 4: nt.links.new(last, b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = q[4]
M = D['marks']; z = lambda p: Q((p[0], -p[2], p[1]))
for o in bpy.data.objects:
    o.name.startswith('Move_') and [setattr(o, 'location', o.location + z(M[k])) for k in [o.name.split('_')[1]] if k in M and not isinstance(M[k][0], list)]
for o in bpy.data.objects: # moving pieces stand as their first pose says, or as the last (END=1)
    k = o.name.split('_')[1] if o.name.startswith('Move_') else None
    if k in D['poses'] and k not in M:
        q = D['poses'][k][-1 if os.environ.get('END') else 0]; R_ = np.array(q[4:]).reshape(3, 3); B_ = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float); R_ = B_.T @ R_ @ B_; p_ = np.array(z(q[1:4])) + R_ @ np.array(o.location); o.matrix_world = __import__('mathutils').Matrix.LocRotScale(Q(p_), __import__('mathutils').Matrix(R_.tolist()).to_quaternion(), None)
def light(p, c, w, r=.5): d = bpy.data.lights.new('l', 'POINT'); d.color = c; d.energy = w; d.shadow_soft_size = r; o = bpy.data.objects.new('l', d); o.location = Q(p); bpy.context.collection.objects.link(o)
for q in D['lamps']:
    if q.get('when') in (None, os.environ.get('OPEN')): light(z(q['at']), col(q['colour'])[:3] if 'colour' in q else (1, .50, .19), 9000 * q['e'])
for a in sys.argv[7:]: k = [float(q) for q in a.split(',')]; light(k[:3], k[3:6], k[6], 2.)
for q in D['day']:
    d = bpy.data.lights.new('s', 'SPOT'); d.color = [float(q) for q in os.environ.get('DAY', '.72,.80,1').split(',')]; a, b = z(q['at']), z(q['to']); d.energy = 130 * (b - a).length ** 2 * q['e']; d.spot_size = math.radians(q['angle']); d.spot_blend = .6; d.shadow_soft_size = 3; o = bpy.data.objects.new('s', d); o.location = a; o.rotation_euler = (b - a).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(o)
if 'SUN' in os.environ: # low evening sun: strength, then where it shines to
    k = [float(q) for q in os.environ['SUN'].split(',')]; d = bpy.data.lights.new('sun', 'SUN'); d.energy, d.angle, d.color = k[0], .06, (1., .78, .62); o = bpy.data.objects.new('sun', d); o.rotation_euler = Q(k[1:4]).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(o)
if 'WATER' in os.environ and D['water']: # still water at its level, seen into a little
    b0 = np.array([b for w_ in D['water'] for b in w_['boxes']]); z_ = float(D['water'][0]['level']); bpy.ops.mesh.primitive_plane_add(size=1, location=(b0[:, 0].mean(), -b0[:, 2].mean(), z_)); wp = bpy.context.object; wp.scale = (400, 400, 1); wm = bpy.data.materials.new('water'); wm.use_nodes = True; wb = wm.node_tree.nodes['Principled BSDF']; wb.inputs['Base Color'].default_value = col([float(q) for q in os.environ['WATER'].split(',')]); wb.inputs['Roughness'].default_value = .06; wb.inputs['Alpha'].default_value = .62
    wn = wm.node_tree.nodes.new('ShaderNodeTexNoise'); wn.inputs['Scale'].default_value = .5; wc = wm.node_tree.nodes.new('ShaderNodeTexCoord'); wm.node_tree.links.new(wc.outputs['Object'], wn.inputs[0]); wp.scale = (1, 1, 1); wp.data.transform(__import__('mathutils').Matrix.Scale(400, 4)); bu = wm.node_tree.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value = .12; wm.node_tree.links.new(wn.outputs[0], bu.inputs['Height']); wm.node_tree.links.new(bu.outputs[0], wb.inputs['Normal']); wp.data.materials.append(wm)
w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.42, .40, .62, 1); w.node_tree.nodes['Background'].inputs[1].default_value = float(os.environ.get('SKY', .55))
wt = w.node_tree; W = wt.nodes.new; g = W('ShaderNodeTexCoord'); mp = W('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1., 1., 5); mp.inputs['Rotation'].default_value = (.12, .08, 0); ns = W('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value = 1.4; ns.inputs['Detail'].default_value = 6; rp = W('ShaderNodeValToRGB')
rp.color_ramp.elements[0].position, rp.color_ramp.elements[0].color = .30, (.24, .20, .36, 1); rp.color_ramp.elements[1].position, rp.color_ramp.elements[1].color = .74, (.58, .46, .58, 1)
wt.links.new(g.outputs['Generated'], mp.inputs[0]); wt.links.new(mp.outputs[0], ns.inputs[0]); wt.links.new(ns.outputs[0], rp.inputs[0]); wt.links.new(rp.outputs[0], wt.nodes['Background'].inputs[0])
cam = bpy.data.cameras.new('c'); cam.angle = math.radians(fov) * 1.33; o = bpy.data.objects.new('c', cam); bpy.context.collection.objects.link(o); c, l = [Q([float(q) for q in k.split(',')]) for k in (c, l)]; o.location = c; o.rotation_euler = (l - c).to_track_quat('-Z', 'Y').to_euler(); cam.clip_end = 2000
S = bpy.context.scene; S.camera = o; S.render.engine = 'CYCLES'; S.cycles.samples = int(os.environ.get("SPP", 22)); S.cycles.use_denoising = True; S.cycles.max_bounces = 5; S.render.resolution_x, S.render.resolution_y = [int(q) for q in os.environ.get("RES", "960,540").split(",")]; S.view_settings.view_transform = 'AgX'; S.view_settings.exposure = ex; S.render.image_settings.file_format = 'JPEG'; S.render.filepath = out; bpy.ops.render.render(write_still=True)
