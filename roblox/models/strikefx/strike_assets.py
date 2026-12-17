"""Strike VFX assets (sword wind, wall cracks, chips, dust), built in Blender (bpy 5.x, background).
Usage: python3 roblox/models/strikefx/strike_assets.py [out_dir]   (default roblox/models/strikefx/out)
Writes:
  SlashLight.fbx, SlashHeavy.fbx, SlashThrust.fbx, RockChips.fbx  (meshes; Studio reads one FBX unit as 100 studs)
  slash_wind.png (1024x256), thrust_wind.png (512x256): RGBA, near white (tinted in Studio by SurfaceAppearance.Color)
  crack_1..3.png (512x512): RGBA grey; Decal.Color3 tints it to the wall's colour
  dust_puff.png (128x128): RGBA soft puff for a ParticleEmitter
Mesh axes (Blender -> Roblox through the FBX defaults): Blender +Y = Roblox forward (-Z, LookVector), Blender +Z = Roblox +Y.
The crescents lie flat in that plane (normal = up), unit outer radius, their middle pointing forward; StrikeFX turns
them into the plane of the real swing."""
import math, os, sys
import numpy as np
import bpy, bmesh

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'out')
os.makedirs(OUT, exist_ok=True)
STUDIO_SCALE = 0.01
rng = np.random.default_rng(17)

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def export(name, objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, name + '.fbx'), use_selection=True, add_leaf_bones=False,
                             bake_anim=False, global_scale=STUDIO_SCALE, mesh_smooth_type='FACE')

def mesh_obj(name, verts, faces, uvs):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    layer = me.uv_layers.new(name='UVMap')
    for poly in me.polygons:
        for li, vi in zip(poly.loop_indices, poly.vertices):
            layer.data[li].uv = uvs[vi]
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob

# ---------------------------------------------------------------- crescents
def crescent(name, arc_deg, width, rows, cup, head=0.82, tail_thin=0.25, segs=56):
    """A ribbon round an arc: U runs tail (0) -> head (1) along the swing, V inner (0) -> outer (1).
    width = widest part (share of the radius); it peaks near `head` and thins to points at both ends.
    cup lifts the outer edge out of the plane so it reads as a blade of air, not a flat sticker."""
    verts, uvs, faces = [], [], []
    a0, a1 = math.radians(-arc_deg / 2), math.radians(arc_deg / 2)
    for i in range(segs + 1):
        u = i / segs
        a = a0 + (a1 - a0) * u
        # thickness along the arc: grows slowly from a thin tail, peaks at the head, closes fast
        if u <= head:
            w = tail_thin + (1 - tail_thin) * math.sin(0.5 * math.pi * u / head) ** 1.4
        else:
            w = math.cos(0.5 * math.pi * (u - head) / (1 - head)) ** 0.8
        w *= width
        if i in (0, segs): w = 0.002
        for j in range(rows + 1):
            v = j / rows
            r = 1 - w * (1 - v)
            # the swing runs from the right (tail) to the left (head), middle forward (+Y)
            x, y = -math.sin(a) * r, math.cos(a) * r
            z = cup * w * (v * v)
            verts.append((x, y, z))
            uvs.append((u, v))
    n = rows + 1
    for i in range(segs):
        for j in range(rows):
            p = i * n + j
            faces.append((p, p + n, p + n + 1, p + 1))
    return mesh_obj(name, verts, faces, uvs)

def thrust(name, length=1.0, radius=0.11, segs=32, around=12):
    """A gust along a stab: a long open cone shell, wide at the blade end (V=0 at the back), closing to a point ahead."""
    verts, uvs, faces = [], [], []
    for i in range(segs + 1):
        u = i / segs
        r = radius * (math.sin(math.pi * min(1, u * 1.25)) ** 0.6 if u < 0.8 else (1 - (u - 0.8) / 0.2) ** 0.7 * math.sin(math.pi * 0.999) ** 0.6 + radius * 0)
        r = radius * (math.sin(0.5 * math.pi * min(1, u / 0.25)) if u < 0.25 else (1 - (u - 0.25) / 0.75) ** 0.85)
        r = max(r, 0.003)
        for k in range(around + 1):
            t = 2 * math.pi * k / around
            verts.append((math.cos(t) * r, u * length, math.sin(t) * r))
            uvs.append((u, k / around))
    n = around + 1
    for i in range(segs):
        for k in range(around):
            p = i * n + k
            faces.append((p, p + 1, p + n + 1, p + n))
    return mesh_obj(name, verts, faces, uvs)

def chips(name, count=3):
    objs = []
    for c in range(count):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
        for vtx in bm.verts:
            k = 1 + rng.uniform(-0.28, 0.22)
            vtx.co.x *= k * rng.uniform(0.8, 1.2); vtx.co.y *= k; vtx.co.z *= k * 0.55
        # one flat broken face: the side it was torn from
        for vtx in bm.verts:
            if vtx.co.z < -0.12: vtx.co.z = -0.12 + (vtx.co.z + 0.12) * 0.15
        me = bpy.data.meshes.new(f'{name}{c + 1}')
        bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(f'{name}{c + 1}', me)
        bpy.context.scene.collection.objects.link(ob)
        ob.location.x = c * 1.5
        objs.append(ob)
    return objs

# ---------------------------------------------------------------- textures (numpy, then saved through Blender)
def save_png(name, rgba):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = np.flipud(np.clip(rgba, 0, 1)).astype(np.float32).ravel()
    img.filepath_raw = os.path.join(OUT, name + '.png'); img.file_format = 'PNG'
    img.save()

def smooth_noise(shape, scale, seed):
    r = np.random.default_rng(seed)
    gh, gw = max(2, int(shape[0] / scale) + 2), max(2, int(shape[1] / scale) + 2)
    g = r.random((gh, gw))
    y = np.linspace(0, gh - 1.001, shape[0]); x = np.linspace(0, gw - 1.001, shape[1])
    yi, xi = y.astype(int), x.astype(int); fy, fx = (y - yi)[:, None], (x - xi)[None, :]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a = g[yi][:, xi]; b = g[yi][:, xi + 1]; c = g[yi + 1][:, xi]; d = g[yi + 1][:, xi + 1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def slash_texture(w=1024, h=256):
    u = np.linspace(0, 1, w)[None, :]; v = np.linspace(0, 1, h)[:, None]
    # bright cutting edge on the outside, a soft body of moving air inside it
    edge = np.exp(-((1 - v) / 0.07) ** 2)
    body = np.clip(v, 0, 1) ** 1.6 * 0.55
    across = np.clip(edge + body, 0, 1)
    # along: faint long tail, full at the head, crisp close
    along = np.clip(u / 0.85, 0, 1) ** 1.3 * np.clip((1 - u) / 0.06, 0, 1)
    # streaks: thin lines running with the swing, broken up along it
    streak = np.zeros((h, w))
    for k in range(26):
        y0 = rng.uniform(0.15, 0.98); th = rng.uniform(0.004, 0.014)
        line = np.exp(-((v - y0) / th) ** 2)
        start, stop = rng.uniform(0, 0.6), rng.uniform(0.7, 1.0)
        span = np.clip((u - start) / 0.12, 0, 1) * np.clip((stop - u) / 0.08, 0, 1)
        streak += line * span * rng.uniform(0.25, 0.7)
    breakup = 0.75 + 0.25 * smooth_noise((h, w), 48, 3)
    # dry-brush tail: towards the tail the body splits into three strands with bare gaps between (a brush running dry)
    strands = np.zeros((h, w))
    for y0, th in ((0.93, 0.05), (0.72, 0.045), (0.5, 0.035)):
        wob = (smooth_noise((1, w), 90, int(y0 * 100))[0] - 0.5) * 0.05
        strands = np.maximum(strands, np.exp(-((v - y0 - wob[None, :]) / th) ** 2))
    dry = np.clip((u - 0.12) / 0.38, 0, 1)  # 0 at the tail -> 1 where the stroke is full
    body_a = across * breakup * (dry + (1 - dry) * strands)
    a = np.clip((body_a + streak * (0.4 + 0.6 * v) * (0.3 + 0.7 * dry)) * along, 0, 1)
    rgb = np.ones((h, w, 3)) * (0.92 + 0.08 * edge[..., None])
    return np.dstack([rgb, a])

def thrust_texture(w=512, h=256):
    u = np.linspace(0, 1, w)[None, :]; v = np.linspace(0, 1, h)[:, None]
    lines = np.zeros((h, w))
    for k in range(18):
        y0 = rng.uniform(0, 1); th = rng.uniform(0.01, 0.03)
        d = np.minimum(abs(v - y0), 1 - abs(v - y0))
        s0 = rng.uniform(0, 0.4)
        lines += np.exp(-(d / th) ** 2) * np.clip((u - s0) / 0.2, 0, 1) * rng.uniform(0.3, 0.8)
    along = np.clip(u / 0.3, 0, 1) * np.clip((1 - u) / 0.25, 0, 1)
    a = np.clip((0.18 + lines) * along, 0, 1)
    return np.dstack([np.ones((h, w, 3)), a])

def crack_texture(seed, size=512, ss=4):
    """An impact in stone: a crushed centre broken into plates, straight jagged cracks running out and branching
    (stone breaks in straight runs with sharp turns), each crack drawn as a dark gap with a pale lit lip on one side
    so it reads as depth. Grey: the decal's Color3 brings the wall colour."""
    from PIL import Image, ImageDraw, ImageFilter
    r = np.random.default_rng(seed)
    S = size * ss; C = S / 2
    alpha = Image.new('L', (S, S), 0); shade = Image.new('L', (S, S), 190)
    da, ds = ImageDraw.Draw(alpha), ImageDraw.Draw(shade)
    lines = []  # (points, width)
    def run(x, y, ang, length, width, depth):
        pts = [(x, y)]
        steps = int(r.integers(3, 6))
        for k in range(steps):
            ang += r.uniform(-0.32, 0.32)
            seg = length / steps * r.uniform(0.7, 1.3)
            x, y = x + math.cos(ang) * seg, y + math.sin(ang) * seg
            pts.append((x, y))
            if depth < 1 and r.random() < 0.2:
                run(x, y, ang + r.choice([-1, 1]) * r.uniform(0.5, 1.0), length * r.uniform(0.3, 0.5), width * 0.55, depth + 1)
        lines.append((pts, width))
    crater = S * r.uniform(0.10, 0.13)
    rays = int(r.integers(6, 9))
    for k in range(rays):
        a = (k + r.uniform(-0.3, 0.3)) / rays * 2 * math.pi
        x, y = C + math.cos(a) * crater * 0.8, C + math.sin(a) * crater * 0.8
        run(x, y, a, S * r.uniform(0.18, 0.36), S * r.uniform(0.008, 0.013), 0)
    # rings: the plates round the centre break off between the rays
    for k in range(int(r.integers(4, 7))):
        a0 = r.uniform(0, 2 * math.pi); a1 = a0 + r.uniform(0.6, 1.3); rr = crater * r.uniform(1.6, 2.8)
        pts = [(C + math.cos(t) * rr * r.uniform(0.92, 1.08), C + math.sin(t) * rr * r.uniform(0.92, 1.08)) for t in np.linspace(a0, a1, 5)]
        lines.append((pts, S * 0.005))
    # crushed centre: plates of slightly different shade with dark gaps
    plates = int(r.integers(6, 9))
    for k in range(plates):
        t0, t1 = k / plates * 2 * math.pi, (k + 1) / plates * 2 * math.pi
        mid = r.uniform(0.25, 0.5)
        poly = [(C + math.cos((t0 + t1) / 2) * crater * mid * 0.4, C + math.sin((t0 + t1) / 2) * crater * mid * 0.4)] + [(C + math.cos(t) * crater * r.uniform(0.75, 1.2), C + math.sin(t) * crater * r.uniform(0.75, 1.2)) for t in np.linspace(t0, t1, 3)]
        da.polygon(poly, fill=235)
        ds.polygon(poly, fill=int(r.uniform(60, 150)))
    for k in range(plates):
        t = k / plates * 2 * math.pi
        da.line([(C, C), (C + math.cos(t) * crater * 1.1, C + math.sin(t) * crater * 1.1)], fill=255, width=int(S * 0.006))
        ds.line([(C, C), (C + math.cos(t) * crater * 1.1, C + math.sin(t) * crater * 1.1)], fill=18, width=int(S * 0.006))
    hole = [(C + math.cos(t) * crater * r.uniform(0.25, 0.42), C + math.sin(t) * crater * r.uniform(0.25, 0.42)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]]
    ds.polygon(hole, fill=22)
    # each crack: lit lip (offset towards the top-left light), then the dark gap over it
    for pts, w in lines:
        off = max(2, w * 0.7)
        lip = [(x - off, y - off) for x, y in pts]
        da.line(lip, fill=120, width=int(w * 1.1), joint='curve'); ds.line(lip, fill=225, width=int(w * 1.1), joint='curve')
    for pts, w in lines:
        # thinner towards the end
        for i in range(len(pts) - 1):
            ww = max(2, int(w * (1 - 0.6 * i / max(1, len(pts) - 1))))
            da.line([pts[i], pts[i + 1]], fill=255, width=ww); ds.line([pts[i], pts[i + 1]], fill=14, width=ww)
    # soft dust and scuff round the impact
    dust = Image.new('L', (S, S), 0)
    ImageDraw.Draw(dust).ellipse([C - crater * 3, C - crater * 3, C + crater * 3, C + crater * 3], fill=60)
    dust = dust.filter(ImageFilter.GaussianBlur(S * 0.03))
    a = np.maximum(np.asarray(alpha, float), np.asarray(dust, float)) / 255
    g = np.asarray(shade, float) / 255
    g = np.where(np.asarray(alpha) > 0, g, 0.55)
    rgba = np.dstack([g, g, g, a])
    img = Image.fromarray((rgba * 255).astype(np.uint8), 'RGBA').resize((size, size), Image.LANCZOS)
    return np.asarray(img, float) / 255

def dust_texture(size=128):
    yy, xx = np.mgrid[0:size, 0:size] / size - 0.5
    rad = np.hypot(xx, yy) * 2
    n = smooth_noise((size, size), 10, 5)
    a = np.clip(1 - rad, 0, 1) ** 1.8 * (0.55 + 0.45 * n)
    return np.dstack([np.ones((size, size, 3)), a])

def main():
    clear()
    export('SlashLight', [crescent('SlashLight', 130, 0.16, 4, 0.10)])
    clear()
    export('SlashHeavy', [crescent('SlashHeavy', 170, 0.30, 6, 0.16, head=0.78, tail_thin=0.18)])
    clear()
    export('SlashThrust', [thrust('SlashThrust')])
    clear()
    export('RockChips', chips('RockChip'))
    clear()
    save_png('slash_wind', slash_texture())
    save_png('thrust_wind', thrust_texture())
    for i in range(3):
        save_png(f'crack_{i + 1}', crack_texture(101 + i))
    save_png('dust_puff', dust_texture())
    print('written to', OUT)

if __name__ == '__main__':
    main()
