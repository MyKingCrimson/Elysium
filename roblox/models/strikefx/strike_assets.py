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

def roblox_bounds(ob):
    """The mesh's box in Roblox axes at unit scale (Blender x, z, -y): Studio sizes a MeshPart by this box and
    puts its pivot at the box centre, so StrikeFX needs both to place the arc centre where the swing was."""
    xs = [v.co.x for v in ob.data.vertices]; ys = [v.co.z for v in ob.data.vertices]; zs = [-v.co.y for v in ob.data.vertices]
    lo = (min(xs), min(ys), min(zs)); hi = (max(xs), max(ys), max(zs))
    return {'size': [round(h - l, 4) for l, h in zip(lo, hi)], 'centre': [round((h + l) / 2, 4) for l, h in zip(lo, hi)]}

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

def thrust_strands(name, length=1.0, width=0.4, strands=5, segs=12):
    """A stab's gust: a narrow cone (length 2.5x its width) of straight flat streaks that meet at the tip.
    U runs back (0) -> tip (1); V across each streak."""
    verts, uvs, faces = [], [], []
    r = rng
    for k in range(strands):
        t = 2 * math.pi * k / strands + r.uniform(-0.2, 0.2)
        bx, bz = math.cos(t) * width / 2 * r.uniform(0.7, 1.0), math.sin(t) * width / 2 * r.uniform(0.7, 1.0)
        w0 = width * r.uniform(0.07, 0.11)
        start = len(verts)
        for i in range(segs + 1):
            u = i / segs
            cx, cz = bx * (1 - u), bz * (1 - u)
            ww = w0 * (1 - u) + 0.002
            # flat streak facing out of the cone
            px, pz = -math.sin(t) * ww, math.cos(t) * ww
            y = r.uniform(0, 0.15) * length * 0 + u * length
            verts += [(cx - px, y, cz - pz), (cx + px, y, cz + pz)]
            uvs += [(u, 0), (u, 1)]
        for i in range(segs):
            p = start + i * 2
            faces.append((p, p + 2, p + 3, p + 1))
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

def split_ink(rgba):
    """Two white masks from the two-value ink stroke: the dark body and the light rim, each keeping its alpha."""
    lum = rgba[..., :3].mean(-1)
    rim_share = np.clip((lum - 0.25) / 0.5, 0, 1)
    out = []
    for share in (1 - rim_share, rim_share):
        m = np.ones_like(rgba)
        m[..., 3] = rgba[..., 3] * share
        out.append(m)
    return out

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

def light_texture(w=1024, h=256):
    """A light swing: just two thin strands with a bright outer one, no body of air: plainly lesser than a heavy."""
    u = np.linspace(0, 1, w)[None, :]; v = np.linspace(0, 1, h)[:, None]
    along = np.clip(u / 0.8, 0, 1) ** 1.4 * np.clip((1 - u) / 0.06, 0, 1)
    a = np.zeros((h, w))
    for y0, th, k in ((0.9, 0.05, 1.0), (0.62, 0.035, 0.6)):
        wob = (smooth_noise((1, w), 90, int(y0 * 100))[0] - 0.5) * 0.04
        a = np.maximum(a, np.exp(-((v - y0 - wob[None, :]) / th) ** 2) * k)
    a *= along * (0.8 + 0.2 * smooth_noise((h, w), 40, 9))
    return np.dstack([np.ones((h, w, 3)), np.clip(a, 0, 1)])

def rim_texture(w=1024, h=128):
    """The fog strand on the crescent's trailing edge: it disappears on dark ground and gives the shape on snow, sand and gold."""
    u = np.linspace(0, 1, w)[None, :]; v = np.linspace(0, 1, h)[:, None]
    along = np.clip(u / 0.7, 0, 1) ** 1.2 * np.clip((1 - u) / 0.08, 0, 1)
    a = np.exp(-((v - 0.5) / 0.18) ** 2) * along
    return np.dstack([np.ones((h, w, 3)), np.clip(a, 0, 1)])

def hard_slash_texture(w=1024, h=256):
    """Graphic, posterised heavy slash (the Archived-style bar): a razor bright edge, a hard mid band, a pale
    tail band, with sharp steps between them instead of soft gradients, and dry-brush gaps cut through the tail."""
    u = np.linspace(0, 1, w)[None, :]; v = np.linspace(0, 1, h)[:, None]
    head = np.clip((1 - u) / 0.04, 0, 1)
    edge_w = 0.10 + 0.08 * u          # the bright edge widens towards the head
    band = np.where(v > 1 - edge_w, 1.0, np.where(v > 0.55 - 0.25 * (1 - u), 0.55, np.where(v > 0.25, 0.22, 0.0)))
    # the body only exists where the stroke has 'ink': taper from tail to head
    body = (v > (1 - u) * 0.85)
    gaps = np.ones((h, w))
    for y0, th in ((0.35, 0.03), (0.6, 0.02), (0.8, 0.015)):
        cut = np.abs(v - y0 - (smooth_noise((1, w), 70, int(y0 * 99))[0][None, :] - 0.5) * 0.05) < th
        gaps = np.where(cut & (u < 0.55), 0.0, gaps)
    a = band * body * gaps * head * np.clip(u / 0.08, 0, 1)
    return np.dstack([np.ones((h, w, 3)), np.clip(a, 0, 1)])

def line_texture(w=1024, h=32):
    """A razor line with tapered ends (cut lines, echoes, spark streaks)."""
    u = np.linspace(0, 1, w)[None, :]; v = np.linspace(-1, 1, h)[:, None]
    a = (np.abs(v) < 0.35) * np.sin(np.pi * u) ** 0.5 + (np.abs(v) < 0.9) * 0.25 * np.sin(np.pi * u)
    return np.dstack([np.ones((h, w, 3)), np.clip(a, 0, 1)])

def ring_texture(size=512):
    """A broken shock ring: a hard thin circle with gaps, for heavy contact."""
    yy, xx = np.mgrid[0:size, 0:size] / size - 0.5
    rad = np.hypot(xx, yy) * 2; ang = np.arctan2(yy, xx)
    ring = (np.abs(rad - 0.85) < 0.04).astype(float) + 0.35 * (np.abs(rad - 0.85) < 0.09)
    gaps = (np.sin(ang * 5 + 0.7) > -0.55) * (np.sin(ang * 11) > -0.8)
    return np.dstack([np.ones((size, size, 3)), np.clip(ring * gaps, 0, 1)])

def ink_stroke_texture(w=1024, h=256, seed=31):
    """The Elysium crescent (VFX master prompt, quality bar Archived): a bold two-value pen stroke on old paper:
    a Bg-dark body with a thin bright Ink rim on the cutting edge, widest at the leading edge (head, U=1), its
    inner boundary torn like a brush, breaking into dry-brush strands only at the tail. Colours are baked
    (Bg #14110F body, Ink #E9E3D9 rim): this is the one texture that keeps its own values."""
    u = np.linspace(0, 1, w)[None, :] * np.ones((h, 1)); v = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
    ragged = (fbm((h, w), 40, seed) - 0.5) * 0.18
    inner = 0.95 - 0.7 * np.clip(u / 0.9, 0, 1) ** 1.3 + ragged * (1 - 0.5 * u)   # body fills more of the width toward the head
    body = v > inner
    rim_w = 0.05 + 0.05 * u
    rim = v > 1 - rim_w
    # dry-brush: in the tail third, the body is only strands
    strands = np.zeros((h, w), bool)
    for y0, th in ((0.9, 0.035), (0.78, 0.03), (0.66, 0.025), (0.55, 0.02)):
        wob = (fbm((1, w), 90, int(y0 * 77))[0] - 0.5) * 0.04
        strands |= np.abs(v - y0 - wob[None, :]) < th
    tail = u < 0.3 + ragged * 0.8
    body = np.where(tail, body & (strands | rim), body)
    close = np.clip((1 - u) / 0.035, 0, 1); start = np.clip(u / 0.05, 0, 1)
    a = body.astype(float) * close * start
    ink = np.array([233, 227, 217]) / 255; bg = np.array([20, 17, 15]) / 255
    rgb = np.where(rim[..., None], ink, bg) * np.ones((h, w, 3))
    return np.dstack([rgb, a])

def fbm(shape, scale, seed, octaves=4):
    out = np.zeros(shape); amp = 1.0; tot = 0
    for o in range(octaves):
        out += smooth_noise(shape, max(2, scale / 2 ** o), seed + o * 13) * amp; tot += amp; amp *= 0.5
    return out / tot

def wisp_texture(w=1024, h=256):
    """Smoky wind for heavies and crits: several curling strands with turbulent, torn edges (domain-warped noise),
    bright and tight at the head, frayed into smoke towards the tail."""
    u = np.linspace(0, 1, w)[None, :] * np.ones((h, 1)); v = np.linspace(0, 1, h)[:, None] * np.ones((1, w))
    warp = (fbm((h, w), 60, 21) - 0.5) * (0.06 + 0.22 * (1 - u))
    vv = v + warp
    a = np.zeros((h, w))
    for k, (y0, th, amp) in enumerate(((0.9, 0.05, 1.0), (0.74, 0.04, 0.8), (0.56, 0.05, 0.6), (0.38, 0.06, 0.45), (0.2, 0.07, 0.3))):
        wob = (fbm((1, w), 120, 40 + k)[0] - 0.5) * 0.06
        a = np.maximum(a, np.exp(-((vv - y0 - wob[None, :]) / (th * (1 + 1.5 * (1 - u)))) ** 2) * amp)
    smoke = fbm((h, w), 24, 77)
    tear = np.clip((smoke - 0.35 * (1 - u) - 0.15) * 3, 0, 1)
    along = np.clip(u / 0.9, 0, 1) ** 1.1 * np.clip((1 - u) / 0.05, 0, 1)
    a = np.clip(a * (0.35 + 0.65 * tear) * along * 1.25, 0, 1)
    return np.dstack([np.ones((h, w, 3)), a])

def starburst_frame(t, size=512, seed=5):
    """A comic impact star for 2-3 frames at contact: long uneven spikes round a hot core, hatched rays inside.
    t = 0..1 through its short life: spikes shoot out, then the core empties and it breaks up."""
    r = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:size, 0:size] / size - 0.5
    rad = np.hypot(xx, yy) * 2; ang = np.arctan2(yy, xx)
    n = 8
    lens = r.uniform(0.55, 1.0, n); offs = r.uniform(0, 2 * np.pi)
    a_k = (ang - offs) / (2 * np.pi) * n
    k = np.floor(a_k).astype(int) % n; f = a_k - np.floor(a_k)
    spike = 1 - np.abs(f - 0.5) * 2           # 1 at a spike's middle
    reach = (0.35 + 0.65 * t ** 0.5) * lens[k]
    star = rad < (0.12 + (reach - 0.12) * spike ** 6)
    hole = rad < 0.5 * max(0, t - 0.45) / 0.55  # the centre empties as it ends
    hatch = (np.sin(ang * 46) > 0.55) & (rad > 0.3) & (rad < 0.8 * reach.max())
    a = star.astype(float) * (1 - hole) * (1 - 0.35 * hatch) * (1 - max(0, t - 0.7) / 0.3)
    core = np.clip(1 - rad / 0.3, 0, 1)        # brighter middle: tinted alarm at the rim, ink in the core
    rgb = np.dstack([0.75 + 0.25 * core] * 3)
    return np.dstack([rgb, np.clip(a, 0, 1)])

def spark_leaf(w=96, h=384):
    """A flame-shaped spark: a long leaf, sharp tip forward, bright spine."""
    v = np.linspace(0, 1, h)[:, None]; u = np.linspace(-1, 1, w)[None, :]
    width = np.sin(np.pi * v ** 0.65) * (1 - v) ** 0.3
    a = np.clip(1 - np.abs(u) / np.maximum(width, 1e-3), 0, 1) ** 0.6
    spine = np.exp(-(u / 0.15) ** 2) * 0.3
    return np.dstack([np.ones((h, w, 3)) * 0.85 + spine[..., None] * 0.5, np.clip(a, 0, 1)])

def blood_burst(t, size=512, seed=9):
    """An ink blood splatter thrown along the blow (+x): a torn blob, streaks and droplets flung outward."""
    from PIL import Image, ImageDraw, ImageFilter
    r = np.random.default_rng(seed); S = size * 2; C = S * 0.35
    img = Image.new('L', (S, S), 0); d = ImageDraw.Draw(img)
    blob = [(C + math.cos(a) * S * 0.09 * r.uniform(0.6, 1.4) * (1 + 0.6 * max(0, math.cos(a))), S / 2 + math.sin(a) * S * 0.09 * r.uniform(0.6, 1.4)) for a in np.linspace(0, 2 * np.pi, 18)[:-1]]
    if t < 0.6: d.polygon(blob, fill=int(255 * (1 - t / 0.6 * 0.6)))
    for i in range(26):
        a = r.normal(0, 0.6); L = S * r.uniform(0.12, 0.6) * (0.4 + 0.6 * t ** 0.5)
        x, y = C + math.cos(a) * L, S / 2 + math.sin(a) * L
        rr = S * r.uniform(0.006, 0.022) * (1 - 0.4 * t)
        tl = rr * r.uniform(3, 7)
        bx, by = x - math.cos(a) * tl, y - math.sin(a) * tl
        nx, ny = -math.sin(a) * rr, math.cos(a) * rr
        d.polygon([(bx, by), (x + nx, y + ny), (x - nx, y - ny)], fill=255)  # a tear: point behind, round ahead
        d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=255)
    img = img.filter(ImageFilter.GaussianBlur(1.2)).point(lambda p: 255 if p > 110 else 0).resize((size, size), Image.LANCZOS)
    a = np.asarray(img, float) / 255
    return np.dstack([np.ones((size, size, 3)), a])

def flipbook(frames):
    """2x2 sheet (Roblox FlipbookLayout Grid2x2), left to right, top to bottom."""
    top = np.concatenate(frames[:2], axis=1); bot = np.concatenate(frames[2:4], axis=1)
    return np.concatenate([top, bot], axis=0)

def thrust_texture(w=512, h=256):
    u = np.linspace(0, 1, w)[None, :]; v = np.linspace(0, 1, h)[:, None]
    a = np.exp(-((v - 0.5) / 0.3) ** 2) * np.clip(u / 0.15, 0, 1) * (1 - u) ** 0.6
    return np.dstack([np.ones((h, w, 3)), np.clip(a, 0, 1)])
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
    """An impact in stone: a soft round dent, tapered wedge cracks running out (root wide, tip 0, at most one branch,
    fading over the last 30%), and a broken ring of plate edges at ~0.4 of the radius. Grey: Decal.Color3 brings the
    wall's colour. No dust halo here: dust is its own particle in the surface's colour."""
    from PIL import Image, ImageDraw, ImageFilter
    r = np.random.default_rng(seed)
    S = size * ss; C = S / 2; R = S * 0.46
    alpha = Image.new('L', (S, S), 0); shade = Image.new('L', (S, S), 40)
    def wedge(x, y, ang, length, w0):
        """A crack as a chain of tapered quads; returns its points."""
        steps = int(r.integers(3, 5)); pts = [(x, y)]
        for k in range(steps):
            ang += r.uniform(-0.3, 0.3)
            x, y = x + math.cos(ang) * length / steps, y + math.sin(ang) * length / steps
            pts.append((x, y))
        n = len(pts) - 1
        for i in range(n):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            wa, wb = w0 * (1 - i / n), w0 * (1 - (i + 1) / n)
            dx, dy = x1 - x0, y1 - y0; L = math.hypot(dx, dy) or 1; nx, ny = -dy / L, dx / L
            quad = [(x0 + nx * wa / 2, y0 + ny * wa / 2), (x1 + nx * wb / 2, y1 + ny * wb / 2),
                    (x1 - nx * wb / 2, y1 - ny * wb / 2), (x0 - nx * wa / 2, y0 - ny * wa / 2)]
            fade = 1 - max(0, (i + 1) / n - 0.7) / 0.3
            seg = Image.new('L', (S, S), 0); ImageDraw.Draw(seg).polygon(quad, fill=int(255 * fade))
            alpha.paste(255, mask=seg) if fade >= 1 else alpha.paste(Image.fromarray(np.maximum(np.asarray(alpha), np.asarray(seg))))
        return pts, ang
    rays = int(r.integers(6, 9))
    for k in range(rays):
        a = (k + r.uniform(-0.3, 0.3)) / rays * 2 * math.pi
        length = R * r.uniform(0.55, 1.0); w0 = S * r.uniform(0.010, 0.014) * 1.6
        pts, end = wedge(C + math.cos(a) * R * 0.12, C + math.sin(a) * R * 0.12, a, length, w0)
        if r.random() < 0.5:
            i = int(r.integers(1, len(pts) - 1)); bx, by = pts[i]
            wedge(bx, by, a + r.choice([-1, 1]) * r.uniform(0.5, 0.9), length * r.uniform(0.25, 0.4), w0 * 0.5)
    # broken ring of plate edges
    for k in range(int(r.integers(2, 4))):
        a0 = r.uniform(0, 2 * math.pi); span = r.uniform(0.4, 0.8)
        pts = [(C + math.cos(t) * R * 0.4 * r.uniform(0.95, 1.05), C + math.sin(t) * R * 0.4 * r.uniform(0.95, 1.05)) for t in np.linspace(a0, a0 + span, 4)]
        ImageDraw.Draw(alpha).line(pts, fill=230, width=int(S * 0.007))
    # soft round dent, darkened 0.55
    yy, xx = np.mgrid[0:S, 0:S]; rad = np.hypot(xx - C, yy - C) / (R * 0.2)
    dent = np.clip(1 - rad, 0, 1) ** 0.8 * 0.55
    crack = np.asarray(alpha, float) / 255
    a = np.maximum(crack, dent)
    g = np.where(crack > dent, 0.16, 0.45 * (1 - dent))
    rgba = np.dstack([g, g, g, a])
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), 'RGBA').resize((size, size), Image.LANCZOS)
    return np.asarray(img, float) / 255

def dust_texture(size=128):
    yy, xx = np.mgrid[0:size, 0:size] / size - 0.5
    rad = np.hypot(xx, yy) * 2
    n = smooth_noise((size, size), 10, 5)
    a = np.clip(1 - rad, 0, 1) ** 1.8 * (0.55 + 0.45 * n)
    return np.dstack([np.ones((size, size, 3)), a])

def main():
    clear()
    bounds = {}
    o = crescent('SlashLight', 120, 0.13, 4, 0.08, head=0.8, tail_thin=0.2); bounds['SlashLight'] = roblox_bounds(o); export('SlashLight', [o])
    clear()
    o = crescent('SlashHeavy', 165, 0.26, 4, 0.08, head=0.8, tail_thin=0.2); bounds['SlashHeavy'] = roblox_bounds(o); export('SlashHeavy', [o])
    clear()
    o = thrust_strands('SlashThrust'); bounds['SlashThrust'] = roblox_bounds(o); export('SlashThrust', [o])
    import json; json.dump(bounds, open(os.path.join(OUT, 'mesh_bounds.json'), 'w'), indent=1)
    clear()
    export('RockChips', chips('RockChip'))
    clear()
    save_png('slash_wind', slash_texture())
    save_png('thrust_wind', thrust_texture())
    save_png('slash_light', light_texture())
    save_png('slash_rim', rim_texture())
    save_png('slash_hard', hard_slash_texture())
    save_png('fx_line', line_texture())
    save_png('fx_ring', ring_texture())
    save_png('wisp_wind', wisp_texture())
    ink = ink_stroke_texture(); save_png('ink_stroke', ink)
    # the swing trail stretches its texture newest-first: the head goes on the left; _v also swaps base and tip
    save_png('ink_trail', ink[:, ::-1]); save_png('ink_trail_v', ink[::-1, ::-1])
    # colourable split: white masks of the dark body and of the light rim, tinted in game (SurfaceAppearance.Color, Trail.Color)
    body, rim = split_ink(ink); save_png('ink_body', body); save_png('ink_rim', rim)
    for i, t in enumerate((0.1, 0.45, 0.75, 0.95)):
        save_png(f'starburst_{i}', starburst_frame(t)); save_png(f'blood_{i}', blood_burst(t))
    save_png('starburst_sheet', flipbook([starburst_frame(t) for t in (0.1, 0.45, 0.75, 0.95)]))
    save_png('blood_sheet', flipbook([blood_burst(t) for t in (0.1, 0.45, 0.75, 0.95)]))
    save_png('spark_leaf', spark_leaf())
    for i in range(3):
        save_png(f'crack_{i + 1}', crack_texture(101 + i))
    save_png('dust_puff', dust_texture())
    print('written to', OUT)

if __name__ == '__main__':
    main()
