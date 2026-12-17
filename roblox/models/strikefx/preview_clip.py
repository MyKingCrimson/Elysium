"""Game-speed clip of the strike recipe (VFX master prompt, Archived bar), rendered frame by frame in Cycles.
Segments: light, heavy, 3-hit combo, thrust, finisher. Writes PNG frames; encode with ffmpeg.
Usage: python3 roblox/models/strikefx/preview_clip.py OUT_DIR [first_frame last_frame]"""
import math, os, sys, random, importlib.util
import bpy, mathutils
HERE = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:]; sys.argv = sys.argv[:1]
spec = importlib.util.spec_from_file_location('pr', os.path.join(HERE, 'preview_render.py'))
pr = importlib.util.module_from_spec(spec); spec.loader.exec_module(pr)
sa = pr.sa
OUT = args[0]; os.makedirs(OUT, exist_ok=True); pr.OUT = OUT
FPS = 30
INK, BG, ALARM, WINE_SOFT = (233, 227, 217), (20, 17, 15), (217, 147, 74), (168, 81, 76)
BLOOD = tuple(int(a + (b - a) * 0.45) for a, b in zip(WINE_SOFT, BG))
CAM, LOOK = (-10.5, -3.5, 6.0), (0.4, 2.6, 3.0)
HIT = (0.4, 3.1, 3.4)  # where blows land on the target's chest

def front(p, k=1.0):
    d = mathutils.Vector(CAM) - mathutils.Vector(p); d.normalize(); return tuple(mathutils.Vector(p) + d * k)

def cam_facing(loc):
    return (mathutils.Vector(CAM) - mathutils.Vector(loc)).to_track_quat('Z', 'Y').to_euler()

def card(png, loc, size, tint, opacity=1.0, emit=0.0, rot=None, stretch=(1, 1)):
    if opacity <= 0.01: return
    bpy.ops.mesh.primitive_plane_add(size=1, location=loc); o = bpy.context.object
    o.scale = (size * stretch[0], size * stretch[1], 1); o.rotation_euler = rot if rot is not None else cam_facing(loc)
    o.data.materials.append(pr.alpha_mat('c', png, tint, emit=emit, opacity=opacity))

def ease_out(u): return 1 - (1 - u) ** 3

# ------------------------------------------------------------- layers (each: start time, then a function of age)
def crescent(age, life, light, tilt, travel, radius):
    if age < 0 or age > life: return
    u = age / life
    o = sa.crescent('S', 120 if light else 165, 0.13 if light else 0.26, 4, 0.08, head=0.8, tail_thin=0.2)
    o.data.materials.append(pr.alpha_mat('ink', 'ink_stroke.png', (255, 255, 255), emit=1.0, opacity=1 - ease_out(u) ** 1.5))
    g = 1 + (0.15 if light else 0.4) * ease_out(u)
    o.scale = (radius * g,) * 3
    o.location = front((0.4, 0.8 + travel * ease_out(u), 3.4), 1.4); o.rotation_euler = (0, math.radians(tilt), 0)

def glint(age):
    if 0 <= age < 0.1: card('starburst_1.png', front((1.6, 2.9, 4.2), 0.4), 1.3, INK, 1.0, emit=3.0)

def starburst(age, size):
    if age < 0 or age >= 0.08: return
    if age < 1 / FPS:  # one hard frame at 1.6x: the core flash
        card('starburst_0.png', front(HIT, 0.9), size * 1.6, INK, 1.0, emit=3.0); return
    k = min(3, 1 + int((age - 1 / FPS) / 0.02))
    card(f'starburst_{k}.png', front(HIT, 0.9), size, INK, 1.0, emit=3.0)

def sparks(age, n, seed, reach=1.0):
    if age < 0 or age > 0.35: return
    r = random.Random(seed)
    for i in range(n):
        a = math.radians(r.uniform(40, 140)); el = r.uniform(-0.2, 0.7); sp = r.uniform(9, 18) * reach
        v = mathutils.Vector((math.cos(a) * 0.4 - 0.6, math.sin(a), el)) * sp
        p = mathutils.Vector(front(HIT, 1.0)) + v * age + mathutils.Vector((0, 0, -0.5 * 40 * age * age))
        tint = INK if i % 3 else tuple(int(x * 0.7 + y * 0.3) for x, y in zip(INK, ALARM))
        card('spark_leaf.png', tuple(p), 0.7, tint, 1 - age / 0.35, emit=2.0, rot=v.to_track_quat('Y', 'Z').to_euler(), stretch=(0.22, 1))

def blood(age, size, seed):
    if age < 0 or age > 0.9: return
    at = front((0.0, 3.9, 3.5), 1.6)
    if age < 0.3:
        card(f'blood_{min(3, int(age / 0.075))}.png', at, size, BLOOD, 1.0, emit=0.9)
    r = random.Random(seed)
    for i in range(5):  # drops arc out and fall
        v = mathutils.Vector((r.uniform(-4, -1), r.uniform(4, 9), r.uniform(3, 7)))
        p = mathutils.Vector(at) + v * age + mathutils.Vector((0, 0, -0.5 * 60 * age * age))
        if p.z < 0.05: continue
        bpy.ops.mesh.primitive_uv_sphere_add(radius=r.uniform(0.09, 0.16), location=tuple(p), segments=10, ring_count=6)
        bpy.context.object.data.materials.append(pr.mat('drop', BLOOD, 0.3))

def tint_strength(age):
    if age < 0: return 0
    if age < 0.08: return 0.4
    if age < 0.2: return 0.4 * (1 - (age - 0.08) / 0.12)
    return 0

def speed_lines(age, seed):
    if age < 0 or age > 0.3: return
    r = random.Random(seed)
    for i in range(8):
        off = r.uniform(-1.2, 1.2); L = 9 * r.uniform(0.5, 1) * (0.6 + 0.4 * ease_out(age / 0.3))
        card('fx_line.png', (0.4 + off, 1.2 + L / 2, 0.03), 1, INK, 0.8 * (1 - age / 0.3), emit=1.0, rot=(0, 0, math.pi / 2), stretch=(L, 0.12))

def ring(age, at, size):
    if 0 <= age < 0.12:
        card('fx_ring.png', at, size * (0.6 + 0.6 * age / 0.12), INK, 1 - age / 0.12, emit=2.0, rot=(math.pi / 2, 0, 0))

def column(age, seed):
    if age < 0 or age > 1.4: return
    r = random.Random(seed)
    h = 6 * ease_out(min(1, age / 0.5)) - max(0, age - 0.6) * 2.5
    fade = 1 - max(0, age - 0.7) / 0.7
    n = 9
    for i in range(n):
        z = 0.4 + h * i / n
        card('dust_puff.png', (0.4 + r.uniform(-0.4, 0.4), 4.2, z), (2.4 - 0.9 * i / n) * (1 + 0.3 * age), (150, 142, 126), (0.95 - 0.6 * i / n) * fade)
    for i in range(10):
        v = mathutils.Vector((r.uniform(-2, 2), r.uniform(-2, 2), r.uniform(10, 18)))
        p = mathutils.Vector((0.4, 4.2, 0.4)) + v * age + mathutils.Vector((0, 0, -0.5 * 40 * age * age))
        if p.z < 0.1: continue
        bpy.ops.mesh.primitive_ico_sphere_add(radius=r.uniform(0.12, 0.25), location=tuple(p), subdivisions=1)
        bpy.context.object.data.materials.append(pr.mat('chip', (118, 112, 98), 0.9))

# ------------------------------------------------------------- the script
SEGMENTS = [  # (name, seconds, hits: (time, kind, tilt))
    ('light', 0.8, [(0.2, 'light', -55)]),
    ('heavy', 1.2, [(0.35, 'heavy', -60)]),
    ('combo', 1.4, [(0.2, 'light', -50), (0.45, 'light', 128), (0.75, 'heavy', -86)]),
    ('thrust', 0.9, [(0.25, 'thrust', 0)]),
    ('finisher', 1.8, [(0.35, 'finisher', -80)]),
]
HITSTOP = {'light': 1, 'heavy': 2, 'thrust': 1, 'finisher': 4}

def timeline():
    """Frames as (segment, time); hit-stop repeats the contact frame."""
    out = []
    for name, secs, hits in SEGMENTS:
        t = 0.0
        while t < secs:
            out.append((name, t, hits))
            for h in hits:
                if abs(t - h[0]) < 0.5 / FPS:
                    out += [(name, t, hits)] * HITSTOP[h[1]]
            t += 1 / FPS
    return out

def frame(name, t, hits, path):
    pr.scene_base(); pr.ground((112, 106, 92) if name == 'finisher' else (96, 112, 58))
    sc = bpy.context.scene; sc.cycles.samples = 10; sc.render.resolution_x, sc.render.resolution_y = 640, 360
    pr.camera(CAM, LOOK, 30)
    pr.figure(0, 0, 0); pr.sword()
    lying = name == 'finisher' and t > hits[0][0] + 0.15
    tgt = pr.figure(0.4, 4.2 if lying else 3.6, math.pi if not lying else 0.3, col=(110, 80, 60), lying=lying)
    tint = 0
    for i, (t0, kind, tilt) in enumerate(hits):
        age = t - t0
        heavy = kind in ('heavy', 'finisher')
        tint = max(tint, tint_strength(age))
        if heavy: glint(age + 0.1)
        if kind == 'thrust':
            if -0.05 <= age < 0.3:
                o = sa.thrust_strands('T'); o.data.materials.append(pr.alpha_mat('t', 'thrust_wind.png', INK, emit=1.6, opacity=max(0, 0.65 - age / 0.22 * 0.65)))
                o.scale = (2.6,) * 3; o.location = front((1.0, 1.0 + 3 * ease_out(max(0, age) / 0.3), 3.4), 1.0)
            ring(age, front(HIT, 0.6), 1.6)
        else:
            crescent(age + 0.05, 0.35 if kind == 'light' else 0.5, kind == 'light', tilt, 3 if kind == 'light' else 8, 3.6 if kind == 'light' else 4.8)
        starburst(age, 1.4 if kind == 'light' else 2.6)
        sparks(age, 4 if kind == 'light' else 12, i * 7 + 1, 0.6 if kind == 'light' else 1.0)
        blood(age, 2.6 if kind == 'light' else 5.0, i * 5 + 2)
        if heavy: speed_lines(age, i)
        if kind == 'finisher':
            column(age - 0.12, 3)
            if age > 0.12: pr.crack_decal((0.4, 4.0, 0.02), (0, 0, 0.3), 6, (118, 112, 98), 'crack_2.png')
    if tint > 0:  # WineSoft Highlight fill, as a flash
        for ch in tgt.children:
            b = ch.data.materials[0].node_tree.nodes.get('Principled BSDF')
            b.inputs['Emission Color'].default_value = pr.srgb(WINE_SOFT); b.inputs['Emission Strength'].default_value = tint * 0.6
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)

if __name__ == '__main__':
    frames = timeline()
    a, b = (int(args[1]), int(args[2])) if len(args) > 2 else (0, len(frames) - 1)
    print('frames', len(frames))
    for k in range(a, min(b, len(frames) - 1) + 1):
        p = os.path.join(OUT, f'f{k:04d}.png')
        if os.path.exists(p): continue
        frame(*frames[k], p)
