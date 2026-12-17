"""Blender (Cycles) preview renders of the strike VFX assets for the user's approval.
Usage: python3 roblox/models/strikefx/preview_render.py [out_dir]  (run strike_assets.py first; reads its out/ folder)"""
import math, os, sys, importlib.util
import bpy
HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, 'out')
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'preview')
os.makedirs(OUT, exist_ok=True)
spec = importlib.util.spec_from_file_location('sa', os.path.join(HERE, 'strike_assets.py'))
sa = importlib.util.module_from_spec(spec); sys.argv = sys.argv[:1] + [ASSETS]; spec.loader.exec_module(sa)

def srgb(c): return tuple(((x / 255 + 0.055) / 1.055) ** 2.4 if x / 255 > 0.04045 else x / 255 / 12.92 for x in c) + (1,)

def scene_base(sky_top=(150, 170, 182), sky_bot=(214, 206, 186)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True
    sc.cycles.device = 'CPU'; sc.render.resolution_x, sc.render.resolution_y = 960, 540
    sc.view_settings.view_transform = 'Standard'
    sc.cycles.transparent_max_bounces = 32
    w = bpy.data.worlds.new('W'); sc.world = w; w.use_nodes = True
    nt = w.node_tree; bg = nt.nodes['Background']
    grad = nt.nodes.new('ShaderNodeTexGradient'); coord = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping')
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color = srgb(sky_bot); ramp.color_ramp.elements[1].color = srgb(sky_top)
    mp.inputs['Rotation'].default_value = (0, -math.pi / 2, 0)
    nt.links.new(coord.outputs['Generated'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], grad.inputs['Vector'])
    nt.links.new(grad.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], bg.inputs['Color'])
    bg.inputs['Strength'].default_value = 1.0
    night = os.environ.get('NIGHT') == '1'
    if night: bg.inputs['Strength'].default_value = 0.12
    sun = bpy.data.lights.new('Sun', 'SUN'); sun.energy = 0.35 if night else 3.2; sun.angle = math.radians(8)
    so = bpy.data.objects.new('Sun', sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(50), 0, math.radians(35))
    return sc

def mat(name, color, rough=0.85, noise=0.0, scale=3.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree
    b = nt.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = srgb(color); b.inputs['Roughness'].default_value = rough
    if noise:
        n = nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = 6
        mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'
        mix.inputs[6].default_value = srgb(tuple(c * (1 - noise) for c in color)); mix.inputs[7].default_value = srgb(tuple(min(255, c * (1 + noise)) for c in color))
        nt.links.new(n.outputs['Fac'], mix.inputs[0]); nt.links.new(mix.outputs[2], b.inputs['Base Color'])
    return m

def alpha_mat(name, png, tint=(255, 255, 255), emit=0.0, opacity=1.0, rgb_mul=1.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    out = nt.nodes.new('ShaderNodeOutputMaterial'); tex = nt.nodes.new('ShaderNodeTexImage')
    tex.image = bpy.data.images.load(os.path.join(ASSETS, png)); tex.interpolation = 'Linear'
    mul = nt.nodes.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs[0].default_value = 1
    nt.links.new(tex.outputs['Color'], mul.inputs[6]); mul.inputs[7].default_value = srgb(tuple(min(255, c * rgb_mul) for c in tint))
    if emit > 0:
        sh = nt.nodes.new('ShaderNodeEmission'); sh.inputs['Strength'].default_value = emit
    else:
        sh = nt.nodes.new('ShaderNodeBsdfPrincipled'); sh.inputs['Roughness'].default_value = 0.95
    nt.links.new(mul.outputs[2], sh.inputs[0])
    tr = nt.nodes.new('ShaderNodeBsdfTransparent'); mix = nt.nodes.new('ShaderNodeMixShader')
    op = nt.nodes.new('ShaderNodeMath'); op.operation = 'MULTIPLY'; op.inputs[1].default_value = opacity
    nt.links.new(tex.outputs['Alpha'], op.inputs[0]); nt.links.new(op.outputs[0], mix.inputs[0])
    nt.links.new(tr.outputs[0], mix.inputs[1]); nt.links.new(sh.outputs[0], mix.inputs[2]); nt.links.new(mix.outputs[0], out.inputs['Surface'])
    return m

def cube(name, loc, size, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot); o = bpy.context.object
    o.name = name; o.scale = size; o.data.materials.append(m); return o

def figure(x, y, yaw=0.0, col=(92, 74, 62), skin=(196, 160, 128), lying=False):
    body = mat('body', col, 0.9); head = mat('skin', skin, 0.8)
    parts = [((-0.5, 0, 1), (0.9, 0.9, 2), body), ((0.5, 0, 1), (0.9, 0.9, 2), body), ((0, 0, 3), (2, 1, 2), body),
             ((-1.5, 0, 3), (0.9, 0.9, 2), body), ((1.5, 0, 3), (0.9, 0.9, 2), body), ((0, 0, 4.6), (1.1, 1.1, 1.2), head)]
    emp = bpy.data.objects.new('fig', None); bpy.context.scene.collection.objects.link(emp)
    for loc, size, m in parts:
        o = cube('p', loc, size, m); o.parent = emp
    emp.location = (x, y, 0); emp.rotation_euler = (math.radians(-85) if lying else 0, 0, yaw)
    if lying: emp.location = (x, y, 0.5)
    return emp

def camera(loc, look, lens=32):
    cd = bpy.data.cameras.new('C'); cd.lens = lens; co = bpy.data.objects.new('C', cd); bpy.context.scene.collection.objects.link(co)
    co.location = loc
    d = [look[i] - loc[i] for i in range(3)]
    import mathutils
    co.rotation_euler = mathutils.Vector(d).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.scene.camera = co

def ground(col=(96, 112, 58)):
    if os.environ.get('GROUND'): col = tuple(int(x) for x in os.environ['GROUND'].split('/'))
    bpy.ops.mesh.primitive_plane_add(size=200); g = bpy.context.object; g.data.materials.append(mat('ground', col, 0.95, 0.25, 0.6))

def render(name):
    name += os.environ.get('SUFFIX', '')
    bpy.context.scene.render.filepath = os.path.join(OUT, name + '.png'); bpy.ops.render.render(write_still=True)

def slash_obj(kind, radius, at, tilt, yaw, opacity, grow=1.0):
    if kind == 'light': o = sa.crescent('SlashLight', 130, 0.16, 4, 0.10)
    elif kind == 'heavy': o = sa.crescent('SlashHeavy', 170, 0.30, 6, 0.16, head=0.78, tail_thin=0.18)
    else: o = sa.thrust_strands('SlashThrust')
    png = {'thrust': 'thrust_wind.png', 'light': 'slash_light.png'}.get(kind, 'slash_wind.png')
    o.data.materials.append(alpha_mat('wind', png, (233, 227, 217), emit=1.6, opacity=opacity))
    o.scale = (radius * grow,) * 3; o.location = at; o.rotation_euler = (0, tilt, yaw)
    if kind != 'thrust':
        # fog strand on the trailing (inner) edge, 0.06 studs behind the ink core: the shape on snow, sand, gold
        rim = sa.crescent('Rim', 130 if kind == 'light' else 170, 0.05, 1, 0.0)
        rim.data.materials.append(alpha_mat('rim', 'slash_rim.png', (77, 70, 63), opacity=opacity * 0.45))
        k = radius * grow * (1 - (0.16 if kind == 'light' else 0.30) * 0.75)
        rim.scale = (k,) * 3; rim.location = (at[0], at[1] - 0.06, at[2]); rim.rotation_euler = (0, tilt, yaw)
    return o

def sword():
    m = mat('steel', (200, 200, 205), 0.3); h = mat('grip', (70, 50, 40), 0.8)
    cube('blade', (2.0, 3.2, 3.5), (0.12, 3.6, 0.04), m, (0, 0, math.radians(-30)))
    cube('grip', (1.25, 1.6, 3.5), (0.16, 0.8, 0.16), h, (0, 0, math.radians(-30)))

def wind_shot(kind, name):
    scene_base(); ground(); figure(0, 0); sword()
    if kind == 'thrust':
        for k, (u, op) in enumerate([(0.0, 0.65), (0.5, 0.3), (1.0, 0.08)]):
            slash_obj('thrust', 2.6 + 0.4 * u, (1.0, 3.0 + 4 * u, 3.4), 0, 0, op)
    else:
        rad = 4.2 if kind == 'light' else 5.0
        steps = [(0.0, 0.9), (0.45, 0.55), (0.85, 0.22)]
        travel, grow = (3, 1.15) if kind == 'light' else (9, 1.6)
        for u, op in steps:
            g = 1 + (grow - 1) * u; t = travel * (1 - (1 - u) ** 2)
            slash_obj(kind, rad, (0.4, 0.8 + t, 3.4), math.radians(-18), 0, op, g)
    camera((-11, -9, 7.5), (0.5, 6, 3), 30)
    render(name)

def crack_decal(at, rot, size, tint, png='crack_1.png'):
    bpy.ops.mesh.primitive_plane_add(size=size, location=at, rotation=rot); d = bpy.context.object
    d.data.materials.append(alpha_mat('crack', png, tint, rgb_mul=1.25))
    return d

def dust(at, size, cam_dir_rot, opacity=0.45, surface=(150, 138, 120)):
    # dust = the surface colour lightened toward fog (Lerp 0.3), never darker than the wall
    tint = tuple(max(c, c + (f - c) * 0.3) for c, f in zip(surface, (77, 70, 63)))
    bpy.ops.mesh.primitive_plane_add(size=size, location=at, rotation=cam_dir_rot); d = bpy.context.object
    d.data.materials.append(alpha_mat('dust', 'dust_puff.png', tint, opacity=opacity))

def chip_objs(stone, center, normal_y, n=8, seed=3):
    import random; r = random.Random(seed)
    objs = sa.chips('Chip', 3)
    for o in objs: o.data.materials.append(mat('chip', stone, 0.9))
    out = list(objs)
    for i in range(n - 3):
        c = objs[i % 3].copy(); bpy.context.scene.collection.objects.link(c); out.append(c)
    for o in out:
        s = r.uniform(0.18, 0.42); o.scale = (s, s, s)
        o.location = (center[0] + r.uniform(-1.6, 1.6), center[1] + normal_y * r.uniform(0.4, 2.6), center[2] + r.uniform(-1.4, 1.2))
        o.rotation_euler = (r.uniform(0, 6.3), r.uniform(0, 6.3), r.uniform(0, 6.3))

def wall_shot():
    scene_base(); ground((110, 104, 88))
    stone = (150, 138, 120)
    wall = cube('wall', (0, 6.5, 5), (22, 1.4, 10), mat('wall', stone, 0.9, 0.18, 1.5))
    crack_decal((0.3, 5.78, 4.0), (math.radians(90), 0, 0), 5.5, stone, 'crack_1.png')
    chip_objs(stone, (0.3, 5.6, 4.0), -1)
    for i, (dx, dz, s) in enumerate([(-0.8, 0.2, 2.6), (0.9, -0.4, 2.2), (0.2, 0.8, 1.8)]):
        dust((0.3 + dx, 4.8 - i * 0.3, 4.0 + dz), s, (math.radians(90), 0, math.radians(-30)), 0.45)
    figure(-3.4, 4.6, math.radians(160))
    camera((7, -8, 5.5), (0, 5, 3.6), 30)
    render('wall-crack')

def floor_shot():
    scene_base(); ground((112, 106, 92))
    crack_decal((0, 0, 0.02), (0, 0, 0.4), 6, (118, 112, 98), 'crack_2.png')
    chip_objs((118, 112, 98), (0, -0.5, 0.8), 1, 6, 9)
    figure(0.4, 0.3, 0.3, lying=True, col=(110, 80, 60))
    figure(-4.5, 2.5, math.radians(-120), col=(70, 72, 90))
    camera((6, -9, 6.5), (0, 0, 0.6), 30)
    render('floor-crack')

if __name__ == '__main__':
    only = os.environ.get('ONLY', 'wind-light,wind-heavy,wind-thrust,wall-crack,floor-crack').split(',')
    for k in ('light', 'heavy', 'thrust'):
        if 'wind-' + k in only: wind_shot(k, 'wind-' + k)
    if 'wall-crack' in only: wall_shot()
    if 'floor-crack' in only: floor_shot()
    print('rendered to', OUT)
