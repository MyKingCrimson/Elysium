"""Cycles frame sheet of the Archived-bar strike recipe (VFX master prompt): ink-stroke crescents, contact starburst,
core flash, steel sparks, blood, hit tint, ground speed lines, combo, finisher dust column, thrust, glint tell.
Usage: python3 roblox/models/strikefx/preview_v4.py [out_dir]   (after strike_assets.py)"""
import math, os, sys, random, importlib.util
import bpy, mathutils
HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('pr', os.path.join(HERE, 'preview_render.py'))
pr = importlib.util.module_from_spec(spec); OUTARG = sys.argv[1:] ; sys.argv = sys.argv[:1]; spec.loader.exec_module(pr)
sa = pr.sa
OUT = OUTARG[0] if OUTARG else os.path.join(HERE, 'preview_v4'); os.makedirs(OUT, exist_ok=True)
INK, BG, ALARM, WINE_SOFT, FOG = (233, 227, 217), (20, 17, 15), (217, 147, 74), (168, 81, 76), (77, 70, 63)
BLOOD = tuple(int(a + (b - a) * 0.45) for a, b in zip(WINE_SOFT, BG))
R = random.Random(4)
CAM, LOOK = (-11, -2.5, 5.8), (0.6, 2.4, 3.0)

def front(p, k=1.0):
    """Move a contact point toward the camera so it sits in front of the body."""
    d = mathutils.Vector(CAM) - mathutils.Vector(p); d.normalize()
    return tuple(mathutils.Vector(p) + d * k)

def cam_facing(obj_loc):
    cam = bpy.context.scene.camera
    d = mathutils.Vector(cam.location) - mathutils.Vector(obj_loc)
    return d.to_track_quat('Z', 'Y').to_euler()

def card(png, loc, size, tint, opacity=1.0, emit=0.0, rot=None, stretch=(1, 1)):
    bpy.ops.mesh.primitive_plane_add(size=1, location=loc); o = bpy.context.object
    o.scale = (size * stretch[0], size * stretch[1], 1)
    o.rotation_euler = rot if rot is not None else cam_facing(loc)
    o.data.materials.append(pr.alpha_mat('c', png, tint, emit=emit, opacity=opacity)); return o

def stroke(radius, at, tilt, yaw, opacity=1.0, light=False, arc=None, width=None):
    o = sa.crescent('S', arc or (120 if light else 165), width or (0.13 if light else 0.26), 4, 0.08, head=0.8, tail_thin=0.2)
    o.data.materials.append(pr.alpha_mat('ink', 'ink_stroke.png', (255, 255, 255), emit=1.0, opacity=opacity))
    o.scale = (radius,) * 3; o.location = front(at, 1.6); o.rotation_euler = (0, tilt, yaw); return o

def hit_tint(fig):
    for ch in fig.children:
        m = ch.data.materials[0]; b = m.node_tree.nodes.get('Principled BSDF')
        if b:
            b.inputs['Emission Color'].default_value = pr.srgb(WINE_SOFT); b.inputs['Emission Strength'].default_value = 0.6

def sparks(at, direction, n=9, spread=0.7, reach=(0.8, 2.2)):
    base = math.atan2(direction[1], direction[0])
    for i in range(n):
        a = base + R.uniform(-spread, spread); el = R.uniform(-0.3, 0.6); L = R.uniform(*reach)
        p = (at[0] + math.cos(a) * L, at[1] + math.sin(a) * L, at[2] + el * L * 0.6)
        tint = INK if i % 3 else tuple(int(x * 0.7 + y * 0.3) for x, y in zip(INK, ALARM))
        # the spark lies along its flight
        rot = mathutils.Vector((math.cos(a), math.sin(a), el)).to_track_quat('Y', 'Z').to_euler()
        card('spark_leaf.png', p, 0.95, tint, 1.0, emit=2.0, rot=rot, stretch=(0.25, 1))

def speed_lines(at, direction, n=7, length=7):
    base = math.atan2(direction[1], direction[0])
    for i in range(n):
        off = R.uniform(-1.2, 1.2); L = length * R.uniform(0.5, 1)
        cx = at[0] + math.cos(base) * L / 2 - math.sin(base) * off; cy = at[1] + math.sin(base) * L / 2 + math.cos(base) * off
        card('fx_line.png', (cx, cy, 0.03), 1, INK, 0.8, emit=1.0, rot=(0, 0, base), stretch=(L, 0.12))

def blood(at, direction, frame, size=2.2):
    yaw = math.atan2(direction[1], direction[0])
    at = (at[0] - 0.8, at[1] + 0.6, at[2] + 0.2)
    card(f'blood_{frame}.png', at, size, BLOOD, 1.0, emit=0.9, rot=cam_facing(at))

def starburst(at, frame, size=2.4):
    card(f'starburst_{frame}.png', at, size, INK, 1.0, emit=2.5)
    if frame == 0:
        card('dust_puff.png', at, size * 0.45, INK, 1.0, emit=4.0)  # one-frame core flash

def scene(ground=(96, 112, 58)):
    pr.scene_base(); pr.ground(ground)

def finish(name, cam=((-9, -10, 6.5), (1, 4, 2.6)), lens=30):
    pr.camera(cam[0], cam[1], lens); pr.render(name)

def attacker_target(tint=False):
    a = pr.figure(0, 0, 0); pr.sword(); t = pr.figure(0.4, 3.6, math.pi, col=(110, 80, 60))
    if tint: hit_tint(t)
    return a, t

def shots(only):
    S = lambda n: n in only
    if S('light-contact'):
        scene(); pr.camera(CAM, LOOK, 30); attacker_target(True)
        stroke(3.6, (0.4, 1.0, 3.4), math.radians(-62), 0, 1.0, light=True)
        starburst(front((0.4, 3.1, 3.3)), 0, 1.3); sparks(front((0.4, 3.1, 3.3)), (0.3, 1), 4, reach=(0.4, 1.2)); blood(front((0.6, 3.8, 3.4), 1.3), (1, 0), 0, 1.8)
        pr.render('1-light-contact')
    if S('heavy-contact'):
        scene(); pr.camera(CAM, LOOK, 30); attacker_target(True)
        stroke(4.6, (0.4, 0.9, 3.4), math.radians(-62), 0, 1.0)
        starburst(front((0.4, 3.1, 3.3)), 0, 3.6); sparks(front((0.4, 3.1, 3.3)), (0.3, 1), 14, reach=(0.8, 2.8)); blood(front((0.7, 4.0, 3.4), 1.3), (1, 0), 0, 3.4)
        pr.render('2-heavy-contact')
    if S('heavy-burst'):
        scene(); pr.camera(CAM, LOOK, 30); attacker_target(False)
        stroke(5.2, (0.4, 3.4, 3.4), math.radians(-62), 0, 0.75); stroke(4.8, (0.4, 1.8, 3.4), math.radians(-62), 0, 0.35)
        starburst(front((0.4, 3.1, 3.3)), 2, 3.0); sparks(front((0.4, 3.1, 3.3)), (0.3, 1), 10, reach=(1.8, 3.8)); blood(front((1.2, 4.4, 3.0), 1.3), (1, 0), 2, 3.8)
        speed_lines((0.4, 1.2, 0), (0.05, 1), 8, 9)
        pr.render('3-heavy-burst')
    if S('combo'):
        scene(); pr.camera(CAM, LOOK, 30); attacker_target(True)
        stroke(4.0, (0.4, 1.8, 3.6), math.radians(-50), 0, 0.3, light=True)
        stroke(4.0, (0.4, 1.4, 3.2), math.radians(118), 0, 0.6, light=True)
        stroke(4.6, (0.4, 1.0, 3.6), math.radians(-85), 0, 1.0)
        starburst(front((0.4, 3.1, 3.8)), 1, 2.0); sparks(front((0.4, 3.1, 3.8)), (0.2, 1), 7); blood(front((0.7, 4.0, 3.6), 1.3), (1, 0), 1, 2.8)
        pr.render('4-combo-three-hits')
    if S('finisher'):
        scene((112, 106, 92)); pr.camera(CAM, LOOK, 30); pr.figure(0, 0, 0); pr.sword()
        pr.figure(0.4, 4.2, 0.3, lying=True, col=(110, 80, 60))
        pr.crack_decal((0.4, 4.0, 0.02), (0, 0, 0.3), 6, (118, 112, 98), 'crack_2.png')
        for i in range(7):
            z = 0.8 + i * 0.9; card('dust_puff.png', (0.4 + R.uniform(-0.5, 0.5), 4.0 + R.uniform(-0.3, 0.3), z), 3.4 - i * 0.25, (150, 142, 126), 0.55 - i * 0.05)
        pr.chip_objs((118, 112, 98), (0.4, 4.0, 2.5), 0.2, 10, 5)
        stroke(5.0, (0.4, 1.8, 3.4), math.radians(-80), 0, 0.5)
        speed_lines((0.4, 1.2, 0), (0.05, 1), 8, 9)
        pr.render('5-finisher')
    if S('thrust'):
        scene(); pr.camera(CAM, LOOK, 30); attacker_target(True)
        o = sa.thrust_strands('T'); o.data.materials.append(pr.alpha_mat('t', 'thrust_wind.png', INK, emit=1.6, opacity=0.8))
        o.scale = (2.6,) * 3; o.location = (1.0, 1.0, 3.4)
        starburst(front((0.6, 3.1, 3.4)), 0, 1.8); sparks(front((0.6, 3.1, 3.4)), (0.1, 1), 6); blood(front((0.8, 4.0, 3.4), 1.3), (1, 0), 0, 2.6)
        pr.render('6-thrust')
    if S('snow'):
        scene((226, 228, 230)); pr.camera(CAM, LOOK, 30); attacker_target(True)
        stroke(4.6, (0.4, 0.9, 3.4), math.radians(-62), 0, 1.0); starburst(front((0.4, 3.1, 3.3)), 0, 3.6); sparks(front((0.4, 3.1, 3.3)), (0.3, 1), 14, reach=(0.8, 2.8)); blood(front((0.7, 4.0, 3.4), 1.3), (1, 0), 0, 3.4)
        pr.render('7-heavy-on-snow')
    if S('glint'):
        scene(); pr.camera(CAM, LOOK, 30); attacker_target(False)
        card('starburst_1.png', front((2.0, 3.3, 3.5), 0.5), 1.4, INK, 1.0, emit=3.0)
        pr.render('8-heavy-glint-tell')

if __name__ == '__main__':
    only = os.environ.get('ONLY', 'light-contact,heavy-contact,heavy-burst,combo,finisher,thrust,snow,glint').split(',')
    pr.OUT = OUT
    shots(only)
