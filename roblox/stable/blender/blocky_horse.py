# Stylized blocky horse for Elysium.
# blender -b --python blocky_horse.py -- <out.png> [quick] [only=Breed] [view=side|three]
import bpy, bmesh, sys, math, random
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["out.png"]
OUT = argv[0]
QUICK = "quick" in argv
ONLY, VIEW = None, "three"
for a in argv:
    if a.startswith("only="): ONLY = a[5:]
    if a.startswith("view="): VIEW = a[5:]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
Y = Vector((0, 1, 0))
TAU_ = math.pi * 2

def hexc(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)

def shade(h, f):
    h = h.lstrip("#")
    return "#%02x%02x%02x" % tuple(min(255, int(int(h[i:i + 2], 16) * f)) for i in (0, 2, 4))

MATS = {}
MATKIND = {}   # material name -> Roblox material hint (Ice, Wood, Leaf, Petal, Glow)
def rgba(h): return (*hexc(h), 1)

def pattern_nodes(nt, b, col, pat, seed):
    """Coat patterns built from object-space coordinates, so they flow across every part of one horse."""
    kind, c2 = pat
    L = nt.links.new
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Location"].default_value = (seed * 3.17, seed * 1.73, seed * 0.91)
    L(tc.outputs["Object"], mp.inputs["Vector"])
    sep = nt.nodes.new("ShaderNodeSeparateXYZ"); L(tc.outputs["Object"], sep.inputs[0])
    def mix(fac, a, bb):
        m = nt.nodes.new("ShaderNodeMix"); m.data_type = "RGBA"
        for inp, v in (("Factor", fac), ("A", a), ("B", bb)):
            if isinstance(v, tuple): m.inputs[inp].default_value = v
            elif isinstance(v, float): m.inputs[inp].default_value = v
            else: L(v, m.inputs[inp])
        return m.outputs["Result"]
    def step(val, lo, hi, a=0.0, bb=1.0):
        r = nt.nodes.new("ShaderNodeMapRange")
        r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = lo, hi
        r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = a, bb
        L(val, r.inputs["Value"])
        return r.outputs["Result"]
    if kind == "pinto":
        # big angular patches: voronoi cells picked at random, blurred edge kept hard
        v = nt.nodes.new("ShaderNodeTexVoronoi"); v.inputs["Scale"].default_value = 2.6
        L(mp.outputs["Vector"], v.inputs["Vector"])
        s = nt.nodes.new("ShaderNodeSeparateColor"); L(v.outputs["Color"], s.inputs[0])
        fac = step(s.outputs["Red"], 0.5, 0.52)
        out = mix(fac, rgba(col), rgba(c2))
    elif kind == "appaloosa":
        v = nt.nodes.new("ShaderNodeTexVoronoi"); v.inputs["Scale"].default_value = 9.0
        L(mp.outputs["Vector"], v.inputs["Vector"])
        spot = step(v.outputs["Distance"], 0.16, 0.19, 1.0, 0.0)
        blanket = step(sep.outputs["X"], 0.05, -0.2)       # white over the rump
        hi = step(sep.outputs["Z"], 1.0, 1.15)             # only above the flank
        mm = nt.nodes.new("ShaderNodeMath"); mm.operation = "MULTIPLY"
        L(blanket, mm.inputs[0]); L(hi, mm.inputs[1])
        inner = mix(spot, rgba(c2), rgba(col))
        out = mix(mm.outputs[0], rgba(col), inner)
    elif kind == "roan":
        n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 45.0
        L(mp.outputs["Vector"], n.inputs["Vector"])
        speck = step(n.outputs["Fac"], 0.35, 0.65, 0.15, 0.55)
        body = step(sep.outputs["Z"], 1.2, 1.45)           # head and legs stay solid
        mm = nt.nodes.new("ShaderNodeMath"); mm.operation = "MULTIPLY"
        L(speck, mm.inputs[0]); L(body, mm.inputs[1])
        out = mix(mm.outputs[0], rgba(col), rgba(c2))
    elif kind == "sooty":
        out = mix(step(sep.outputs["Z"], 1.25, 1.75), rgba(col), rgba(c2))
    else:  # dapple
        v = nt.nodes.new("ShaderNodeTexVoronoi"); v.feature = "DISTANCE_TO_EDGE"
        v.inputs["Scale"].default_value = 8.5
        L(mp.outputs["Vector"], v.inputs["Vector"])
        ring_ = step(v.outputs["Distance"], 0.0, 0.1)
        inner = mix(ring_, rgba(c2), rgba(col))
        out = mix(step(sep.outputs["Z"], 0.85, 1.35), rgba(c2), inner)
    L(out, b.inputs["Base Color"])

def mat(col, rough=0.5, metal=0.0, pattern=None, emit=None, seed=0):
    k = (col, rough, metal, pattern, emit, seed)
    if k in MATS: return MATS[k]
    m = bpy.data.materials.new(str(k))
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*hexc(col), 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if "Specular IOR Level" in b.inputs: b.inputs["Specular IOR Level"].default_value = 0.4
    if emit:
        b.inputs["Emission Color"].default_value = rgba(emit[0])
        b.inputs["Emission Strength"].default_value = emit[1]
    if pattern:
        pattern_nodes(nt, b, col, pattern, seed)
    dapple = None
    if dapple:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        vor = nt.nodes.new("ShaderNodeTexVoronoi")
        vor.feature = "DISTANCE_TO_EDGE"
        vor.inputs["Scale"].default_value = 8.5
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        e = ramp.color_ramp.elements
        e[0].position, e[0].color = 0.0, (*hexc(dapple), 1)
        e[1].position, e[1].color = 0.1, (*hexc(col), 1)
        # fade dapples out toward the legs/belly
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = 0.85, 1.35
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"
        mix.inputs["A"].default_value = (*hexc(dapple), 1)
        nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
        nt.links.new(vor.outputs["Distance"], ramp.inputs["Fac"])
        nt.links.new(tc.outputs["Object"], sep.inputs[0])
        nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
        nt.links.new(mr.outputs["Result"], mix.inputs["Factor"])
        nt.links.new(ramp.outputs["Color"], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], b.inputs["Base Color"])
    MATS[k] = m
    return m

PARTS = []
SEG = None      # rig segment the next parts belong to (None = worked out from the name)
RIG = {}        # segment -> (parent segment, pivot)
ALLHAIR = False # export mode: build every mane and tail style, each as its own segments
def seg(name, parent=None, pivot=None):
    global SEG
    SEG = name
    if name and parent: RIG[name] = (parent, Vector(pivot))
def finish(me, name, material, bevel):
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    if bevel:
        bv = ob.modifiers.new("Bevel", "BEVEL")
        bv.width, bv.segments, bv.limit_method = bevel, 1, "ANGLE"
        bv.angle_limit = math.radians(25)
    ob.data.materials.append(material)
    if SEG: ob["seg"] = SEG
    PARTS.append(ob)
    return ob

def ring(c, t, w, h, tw=1.0, bw=1.0, ch=0.32, side=Y):
    """8-sided chamfered rectangle around point c, perpendicular to tangent t."""
    y = side - t * side.dot(t); y.normalize()
    u = t.cross(y); u.normalize()
    a, b = w / 2, h / 2
    c0 = ch * min(a, b)
    at, ab = a * tw, a * bw
    pts = [(at, b - c0), (at - c0, b), (-at + c0, b), (-at, b - c0),
           (-ab, -b + c0), (-ab + c0, -b), (ab - c0, -b), (ab, -b + c0)]
    return [c + y * p + u * q for p, q in pts]

def loft(secs, material, name="Loft", bevel=0.012, ch=0.32, side=Y):
    """secs: list of (point, w, h[, tw, bw]). Builds a capped faceted tube."""
    P = [Vector(s[0]) for s in secs]
    vs, faces = [], []
    for i, s in enumerate(secs):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        tw = s[3] if len(s) > 3 else 1.0
        bw = s[4] if len(s) > 4 else 1.0
        vs += ring(P[i], t, s[1], s[2], tw, bw, ch, side)
    n = len(secs)
    for i in range(n - 1):
        for j in range(8):
            faces.append((i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) * 8 + (j + 1) % 8, (i + 1) * 8 + j))
    faces.append(tuple(range(7, -1, -1)))
    faces.append(tuple((n - 1) * 8 + j for j in range(8)))
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], faces)
    return finish(me, name, material, bevel)

def slab(a, b, w, d, material, name="Slab", bevel=0.01, side=Y, w2=None, d2=None):
    """Tapered box from a to b; w across `side`, d the other way."""
    return loft([(a, w, d), (b, w2 if w2 is not None else w, d2 if d2 is not None else d)], material, name, bevel, ch=0.15, side=side)

# ---------------------------------------------------------------------------
BREEDS = {
    "Sandrunner": dict(bl=1.0, bd=0.86, bw=0.84, ll=1.04, bb=0.84, nl=1.12, nt=0.84, hs=0.94, arch=0.04, dish=True,
                       coat="#e2ddd4", dapple="#b8b2a7", points="#5f5a55", mane="#f4f1ea", hoof="#4f4a46",
                       face="snip", socks=(), feather=False, tail=(0.32, 1.0), maneStyle="flow", maneLen=0.7),
    "Destrier": dict(bl=1.04, bd=1.04, bw=1.04, ll=1.0, bb=1.06, nl=1.0, nt=1.12, hs=1.0, arch=0.14,
                     coat="#2a2422", points="#1a1615", mane="#151110", hoof="#2b2522",
                     face="star", socks=("BL",), feather=False, tail=(0.05, 1.25), maneStyle="flow", maneLen=1.2, tack=True),
    "Draft": dict(bl=1.1, bd=1.16, bw=1.25, ll=0.94, bb=1.38, nl=0.92, nt=1.28, hs=1.12, arch=0.06, roman=True,
                  coat="#7d4022", points="#7d4022", mane="#ead2a0", hoof="#bfae8e",
                  face="blaze", socks=("FL", "FR", "BL", "BR"), feather=True, tail=(-0.05, 1.1), maneStyle="flow", maneLen=1.0),
    "Steppe": dict(bl=0.9, bd=1.02, bw=1.02, ll=0.84, bb=1.02, nl=0.82, nt=1.08, hs=1.06, arch=0.0,
                   coat="#b39468", points="#2c241d", mane="#2c241d", hoof="#2a2622",
                   face=None, socks=(), feather=False, tail=(0.0, 0.95), maneStyle="roach", maneLen=0.8, dorsal=True),
}

def build(B, origin, yaw):
    global PARTS, HOOVES
    RIG.clear(); seg(None)
    PARTS = []
    HOOVES = []
    bl, bd, bw, ll, bb = B["bl"], B["bd"], B["bw"], B["ll"], B["bb"]
    pat = B.get("pattern") or (("dapple", B["dapple"]) if B.get("dapple") else None)
    seed = B.get("seed", 0)
    coatM = mat(B["coat"], 0.45, pattern=pat, seed=seed)
    # legs carry pinto/appaloosa too when the points match the coat
    ptsM = mat(B["points"], 0.5, pattern=pat if (pat and B["points"] == B["coat"] and pat[0] in ("pinto",)) else None, seed=seed)
    glow = B.get("glow")
    maneM = mat(B["mane"], 0.62, emit=(glow, 0.9) if glow else None)
    hoofM = mat(B["hoof"], 0.3, emit=(glow, 0.8) if glow and B.get("glowHooves") else None)
    whiteM = mat("#f1ece3", 0.5)
    inkM = mat("#120d0b", 0.12)
    V = lambda x, y, z: Vector((x, y, z))
    PRIM = B.get("primordial")
    if PRIM:
        rp = random.Random(41)
        def km(col, rough, kind_, emit=None):
            m_ = mat(col, rough, emit=emit); MATKIND[m_.name] = kind_; return m_
        iceM, iceD = km("#cfeaf5", 0.08, "Ice"), km("#9fd0e6", 0.1, "Ice")
        coreM = km("#8fe4ff", 0.2, "Glow", emit=("#7fdcff", 3.0))
        frostW, barkW = km("#c9c2b2", 0.75, "Wood"), km("#3f2b1d", 0.85, "Wood")
        springM, summerM, autumnM = km("#9bcb5c", 0.7, "Leaf"), km("#4f8a2f", 0.7, "Leaf"), km("#6a4526", 0.8, "Wood")
        grassM, mossM = km("#5fa03a", 0.75, "Leaf"), km("#6f8f3a", 0.8, "Leaf")
        LEAVES = [km(c_, 0.65, "Leaf") for c_ in ("#b5651d", "#d98a2b", "#a83a1e", "#7a4a22", "#c9a227")]
        BLOOMS = [km(c_, 0.5, "Petal") for c_ in ("#d23b2a", "#f2c230", "#4a6fd0", "#e9e4d6", "#e58fb0")]
        BUDS = [km(c_, 0.5, "Petal") for c_ in ("#f3d6e0", "#f6f1d8", "#e9e58f")]

    # real horse proportions: leg (ground to belly) about equal to body depth,
    # body length about equal to height at the withers
    LL = 0.94 * ll                 # ground to belly
    D = 0.82 * bd                  # body depth
    W = 0.6 * bw                   # body width
    H = 0.86 * bl                  # half length
    zc = LL + D / 2

    # torso: (x frac, z offset frac, width frac, height frac, top-width, bottom-width)
    T = [(-1.0, 0.12, 0.42, 0.42, 0.8, 0.8),
         (-0.93, 0.07, 0.82, 0.84, 0.75, 0.85),
         (-0.74, 0.04, 1.0, 1.0, 0.7, 0.85),
         (-0.47, 0.0, 0.93, 0.9, 0.72, 0.85),
         (-0.15, -0.02, 0.98, 0.92, 0.72, 0.9),
         (0.25, 0.0, 1.0, 1.0, 0.68, 0.88),
         (0.58, 0.04, 0.9, 1.0, 0.62, 0.8),
         (0.82, 0.02, 0.7, 0.82, 0.6, 0.85),
         (0.95, -0.03, 0.42, 0.5, 0.7, 0.8)]
    if PRIM:
        # the seasons run from the head back: spring chest, summer barrel, autumn quarters
        for (i0, i1), m_ in (((0, 4), autumnM), ((3, 7), summerM), ((6, 9), springM)):
            loft([(V(x * H, 0, zc + zo * D), wf * W, hf * D, tw, bw_) for x, zo, wf, hf, tw, bw_ in T[i0:i1]], m_, "Torso", bevel=0.02)
    else:
        loft([(V(x * H, 0, zc + zo * D), wf * W, hf * D, tw, bw_) for x, zo, wf, hf, tw, bw_ in T], coatM, "Torso", bevel=0.02)

    # neck: from chest up to the poll, with an arched crest
    nl, nt, arch = B["nl"], B["nt"], B["arch"]
    n0 = V(0.5 * H, 0, zc + 0.02 * D)
    n2 = V(0.6 * H + 0.5 * nl + arch * 0.5, 0, zc + D / 2 + 0.48 * nl)
    n1 = n0.lerp(n2, 0.5) + V(-0.05 - arch * 0.4, 0, 0.05 + arch * 0.5)
    def nk(t):  # quadratic bezier along the neck
        return n0 * (1 - t) ** 2 + n1 * 2 * t * (1 - t) + n2 * t * t
    NS = [(0.0, 0.5, 0.86), (0.25, 0.6, 0.66), (0.5, 0.5, 0.52), (0.75, 0.43, 0.43), (1.0, 0.4, 0.38)]
    if PRIM:
        # a neck stacked from rough blocks of frosted ice round a cold core
        loft([(nk(t), w * W * nt * 0.7, h * D * nt * 0.7, 0.8, 1.0) for t, w, h in NS], coreM, "NeckCore", bevel=0.01)
        for k_ in range(14):
            t_ = rp.uniform(0.05, 0.95); s_ = rp.choice((-1, 1))
            q_ = nk(t_) + Y * s_ * 0.5 * W * nt * (0.5 - 0.1 * t_) * 0.8 + V(rp.uniform(-0.04, 0.04), 0, rp.uniform(-0.08, 0.08))
            dv = V(rp.uniform(-0.3, 0.3), s_, rp.uniform(-0.2, 0.5)).normalized()
            slab(q_ - dv * 0.03, q_ + dv * rp.uniform(0.05, 0.1), rp.uniform(0.07, 0.12), rp.uniform(0.06, 0.1), iceD if k_ % 2 else iceM, "NeckIce", bevel=0.01, w2=0.03, d2=0.03)
        CH = [(-0.04, 0.22), (0.18, 0.42), (0.38, 0.62), (0.58, 0.82), (0.78, 1.02)]
        for k_, (ta, tb) in enumerate(CH):
            wa = (0.5 - 0.1 * ta) * 0.82; ha = (0.78 - 0.4 * ta) * 0.82
            j_ = V(rp.uniform(-0.03, 0.03), rp.uniform(-0.03, 0.03), rp.uniform(-0.02, 0.02))
            slab(nk(max(ta, 0)) + j_, nk(min(tb, 1)) + j_ * 0.5, wa * W * nt * rp.uniform(0.95, 1.12), ha * D * nt * rp.uniform(0.95, 1.1),
                 iceM if k_ % 2 else iceD, "NeckIce", bevel=0.035, w2=(wa - 0.05) * W * nt, d2=(ha - 0.1) * D * nt)
    else:
        loft([(nk(t), w * W * nt, h * D * nt, 0.62, 1.0) for t, w, h in NS], coatM, "Neck", bevel=0.018)

    # head: from the poll, angled forward and down
    hs = B["hs"] * 1.12
    ang = math.radians(52)
    d = V(math.cos(ang), 0, -math.sin(ang))
    u = d.cross(Y).normalized()           # toward the face (front / top)
    HL = 0.62 * hs
    p0 = n2 + V(0.02, 0, 0.02)
    prof = 0.02 if B.get("roman") else (-0.02 if B.get("dish") else 0.0)
    # the skull starts behind the poll, so the ears stand on bone and no gap shows under them
    HS = [(-0.2, 0.17, 0.2, -0.045), (-0.08, 0.225, 0.275, -0.025), (0.0, 0.24, 0.3, -0.02), (0.22, 0.27, 0.38, -0.05), (0.45, 0.22, 0.27, prof), (0.78, 0.19, 0.22, 0.0), (1.0, 0.17, 0.19, -0.01)]
    hp = lambda t, o=0.0: p0 + d * (t * HL) + u * (o * hs)
    headM = iceM if PRIM else coatM
    loft([(hp(t, o), w * hs, h * hs, 0.8, 0.95) for t, w, h, o in HS], headM, "Head", bevel=0.014)
    if PRIM:
        # an ice skull: bare muzzle, a row of teeth, deep sockets lit from inside
        loft([(hp(0.86, -0.005), 0.18 * hs, 0.2 * hs), (hp(1.01, -0.01), 0.15 * hs, 0.16 * hs)], iceD, "Nose", bevel=0.01)
        for s in (-1, 1):
            for k_ in range(5):
                tp_ = hp(0.6 + 0.07 * k_, -0.105) + Y * s * 0.085 * hs
                slab(tp_, tp_ - u * 0.035 * hs, 0.03 * hs, 0.03 * hs, km("#f1f6f8", 0.3, "Ice"), "Tooth", bevel=0.004, side=d, w2=0.02 * hs)
            so = hp(0.24, 0.03) + Y * s * 0.115 * hs
            slab(so - d * 0.06 * hs, so + d * 0.06 * hs, 0.06, 0.12 * hs, coreM, "Socket", bevel=0.01)
    else:
        # darker soft nose
        loft([(hp(0.86, -0.005), 0.192 * hs, 0.215 * hs), (hp(1.015, -0.01), 0.175 * hs, 0.195 * hs)], mat(shade(B["coat"], 0.62), 0.55), "Nose", bevel=0.01)
    for s in (-1, 1):
        # eye + glint
        ep = hp(0.24, 0.035) + Y * s * 0.138 * hs
        slab(ep - d * 0.035 * hs, ep + d * 0.035 * hs, 0.02, 0.07 * hs, inkM, "Eye", bevel=0.006)
        g = ep + Y * s * 0.008 + u * 0.016 * hs - d * 0.01
        slab(g - d * 0.01, g + d * 0.01, 0.012, 0.018, mat("#fbf7ef", 0.2), "Glint", bevel=0)
        # brow ridge over the eye
        bp = hp(0.2, 0.09) + Y * s * 0.12 * hs
        slab(bp - d * 0.06 * hs, bp + d * 0.05 * hs, 0.04, 0.035 * hs, headM, "Brow", bevel=0.008)
        # ears
        eb = p0 + u * 0.085 * hs + Y * s * 0.075 * hs + d * 0.02 * hs   # base sunk into the skull
        et = eb + V(0.02, s * 0.035, 0.2 * hs)
        seg("Ear" + ("L" if s > 0 else "R"), "Neck", eb)
        loft([(eb - V(0, 0, 0.03 * hs), 0.08 * hs, 0.06 * hs), (eb.lerp(et, 0.55), 0.075 * hs, 0.05 * hs), (et, 0.02, 0.015)], headM, "Ear", bevel=0.006, side=V(0, 1, 0))
        seg(None)
        # nostril
        npos = hp(0.97, 0.055) + Y * s * 0.07 * hs
        slab(npos - d * 0.025, npos + d * 0.025, 0.04 * hs, 0.02, inkM, "Nostril", bevel=0.004)
    # mouth line
    mp = hp(0.9, -0.1)
    slab(mp - d * 0.08 * hs, mp + d * 0.02, 0.18 * hs, 0.012, inkM, "Mouth", bevel=0)
    # face marking
    face = B["face"]
    if face:
        ranges = {"star": [(0.1, 0.24, 0.09, 0.09)], "snip": [(0.86, 0.98, 0.05, 0.07)],
                  "stripe": [(0.12, 0.85, 0.045, 0.035)],
                  "starsnip": [(0.1, 0.24, 0.09, 0.09), (0.86, 0.98, 0.05, 0.07)],
                  "blaze": [(0.06, 0.5, 0.08, 0.07), (0.5, 0.99, 0.07, 0.1)],
                  "bald": [(0.04, 0.5, 0.2, 0.17), (0.5, 0.99, 0.17, 0.17)]}[face]
        for t0, t1, w0, w1 in ranges:
            hh0 = next(h for t, w, h, o in HS if t >= t0) if False else None
            def fpt(t):
                # interpolate head half-depth at t
                for i in range(len(HS) - 1):
                    if HS[i][0] <= t <= HS[i + 1][0]:
                        f = (t - HS[i][0]) / (HS[i + 1][0] - HS[i][0])
                        h = HS[i][2] + (HS[i + 1][2] - HS[i][2]) * f
                        o = HS[i][3] + (HS[i + 1][3] - HS[i][3]) * f
                        return hp(t, o) + u * (h * hs / 2 + 0.004)
                return hp(t) + u * 0.1
            slab(fpt(t0), fpt(t1), w0 * hs, 0.012, mat("#f4f6ff", 0.4, emit=(B["markGlow"], 3.0)) if B.get("markGlow") else whiteM, "Marking", bevel=0.004, w2=w1 * hs)

    # mane
    style, ml = B["maneStyle"], B["maneLen"]
    def crest(t):
        c = nk(t)
        tg = (nk(min(t + 0.01, 1)) - nk(max(t - 0.01, 0))).normalized()
        up = tg.cross(Y).normalized()
        w = 0.8 - 0.38 * t
        h = (0.95 - 0.55 * t) * D * nt
        return c + up * (h / 2) * 0.92, tg, up
    N = 8
    RIG["Neck"] = ("Body", nk(0.06))
    for style in (("flow", "roach", "braided", "running", "mohawk", "wild") if ALLHAIR else (style,)):
      rnd = random.Random(7)
      code = {"flow": "MF", "roach": "MR", "braided": "MB", "running": "MN", "mohawk": "MH", "wild": "MW"}[style]
      for i in range(N):
        t = 0.06 + 0.9 * i / (N - 1)
        c, tg, up = crest(t)
        if style != "flow": seg(code, "Neck", nk(0.5))
        if PRIM:
            seg("MP", "Neck", nk(0.5))
            # withers to poll: summer grass and flowers, spring moss and buds, winter frost shards
            for k in range(3):
                cc = c + tg * (k - 1) * 0.04 + Y * rp.uniform(-0.06, 0.06)
                if t < 0.4:
                    h_ = rp.uniform(0.16, 0.3)
                    slab(cc - up * 0.02, cc + up * h_ - tg * 0.06, 0.05, 0.03, grassM, "Grass", bevel=0, side=tg, w2=0.008, d2=0.008)
                    if rp.random() < 0.6:
                        q_ = cc + up * h_ * 0.7
                        slab(q_, q_ + up * 0.04, 0.07, 0.07, rp.choice(BLOOMS), "Bloom", bevel=0.01, side=tg)
                elif t < 0.75:
                    slab(cc - up * 0.03, cc + up * 0.07, 0.12, 0.1, mossM, "Moss", bevel=0.02, side=tg, w2=0.09, d2=0.08)
                    if rp.random() < 0.45:
                        q_ = cc + up * 0.07
                        slab(q_, q_ + up * 0.04, 0.045, 0.045, rp.choice(BUDS), "Bud", bevel=0.008, side=tg)
                else:
                    slab(cc - up * 0.02, cc + up * rp.uniform(0.12, 0.24) - tg * 0.05, 0.06, 0.05, iceM, "Frost", bevel=0, side=tg, w2=0.006, d2=0.006)
            continue
        if style == "running":
            # one braid run down the crest, plaited tight against the neck
            c2 = crest(min(1.0, t + 0.9 / (N - 1)))[0]
            a, b_ = c + up * 0.035 - Y * 0.035, c2 + up * 0.035 - Y * 0.035
            m_ = a.lerp(b_, 0.5) + up * 0.02
            slab(a, m_, 0.12, 0.1, maneM, "Plait", bevel=0.02, side=tg.cross(up), w2=0.1, d2=0.085)
            slab(m_, b_, 0.1, 0.085, maneM, "Plait", bevel=0.02, side=tg.cross(up), w2=0.12, d2=0.1)
        elif style == "wild":
            # short, uneven and swept back
            for k in range(2):
                tt = min(1.0, t + k * 0.06)
                cc, tg2, up2 = crest(tt)
                hgt = 0.13 + 0.14 * rnd.random()
                lean = -tg2 * (0.04 + 0.1 * rnd.random()) + Y * (rnd.random() - 0.5) * 0.1
                slab(cc - up2 * 0.03, cc + up2 * hgt + lean, 0.12, 0.1, maneM, "Mane", bevel=0.008, side=tg2, w2=0.015, d2=0.015)
        elif style == "roach":
            slab(c - up * 0.03, c + up * (0.11 + 0.02 * (i % 2)), 0.11, 0.1, maneM, "Mane", bevel=0.01, side=tg, w2=0.05, d2=0.11)
        elif style == "mohawk":
            hgt = 0.16 + 0.08 * math.sin(t * math.pi)
            slab(c - up * 0.03, c + up * hgt - tg * 0.05, 0.13, 0.08, maneM, "Mane", bevel=0.01, side=tg, w2=0.06, d2=0.05)
        elif style == "braided":
            # button braids: a knot on the crest and a short tucked plait
            k = c + up * 0.03 - Y * 0.05
            slab(k - up * 0.04, k + up * 0.05, 0.1, 0.1, maneM, "Knot", bevel=0.02, side=tg)
            slab(k - Y * 0.02, k - up * 0.14 - Y * 0.07, 0.06, 0.05, maneM, "Plait", bevel=0.01, side=tg, w2=0.04, d2=0.035)
        else:
            L = (0.26 + 0.1 * rnd.random()) * ml * (1.0 - 0.25 * t)
            top = c + up * 0.05
            bot = top - up * L * 0.8 - Y * 0.11 * nt + V(-0.04, 0, 0)
            mid = top.lerp(bot, 0.5) - Y * 0.06
            # each lock is a two-link chain so it can swing
            seg("MF%dA" % i, "Neck", top)
            loft([(top + Y * 0.02 + up * 0.02, 0.18, 0.07), (top.lerp(mid, 0.5) - Y * 0.01, 0.18, 0.07), (mid, 0.17, 0.07)], maneM, "Mane", bevel=0.01, side=tg)
            seg("MF%dB" % i, "MF%dA" % i, mid)
            loft([(mid.lerp(top, 0.12), 0.165, 0.065), (mid.lerp(bot, 0.5), 0.13, 0.055), (bot, 0.05, 0.03)], maneM, "Mane", bevel=0.01, side=tg)
      seg(None)
    # forelock
    fl = p0 + u * 0.14 * hs
    seg("FK", "Neck", fl)
    loft([(fl, 0.1, 0.05), (fl + d * 0.12 * hs + u * 0.03, 0.1, 0.05), (fl + d * 0.22 * hs + u * 0.0, 0.03, 0.02)], maneM, "Forelock", bevel=0.008, side=Y)
    seg(None)

    # tail
    up_, tl = B["tail"]
    r = V(-0.96 * H, 0, zc + 0.36 * D)
    TP = [(r + V(0.06, 0, -0.02), 0.12, 0.12), (r + V(-0.07, 0, 0.02 + up_ * 0.15), 0.15, 0.15),
          (r + V(-0.15 - up_ * 0.1, 0, -0.18 * tl + up_ * 0.15), 0.21, 0.19),
          (r + V(-0.19 - up_ * 0.12, 0, -0.5 * tl + up_ * 0.1), 0.23, 0.2),
          (r + V(-0.17 - up_ * 0.1, 0, -0.82 * tl + up_ * 0.06), 0.17, 0.14),
          (r + V(-0.12 - up_ * 0.08, 0, -0.98 * tl + up_ * 0.04), 0.05, 0.04)]
    # every tail is a chain of links (T?1 is the dock) so it can swing and stream
    for ts in (("full", "knot", "braided") if ALLHAIR else (B.get("tailStyle", "full"),)):
      if PRIM:
        # layered autumn leaves on a bark dock, in three swinging links
        for n_ in range(3):
            a_ = TP[n_ * 2][0]; b_ = TP[min(n_ * 2 + 2, len(TP) - 1)][0]
            seg("TF%d" % (n_ + 1), "Body" if n_ == 0 else "TF%d" % n_, a_)
            slab(a_, b_, 0.07, 0.07, barkW, "TailDock", bevel=0.01, w2=0.05, d2=0.05)
            for k in range(16):
                q_ = a_.lerp(b_, rp.random())
                dv = V(rp.uniform(-0.6, -0.1), rp.uniform(-1, 1), rp.uniform(-1, -0.2)).normalized()
                L_ = rp.uniform(0.12, 0.2)
                slab(q_, q_ + dv * L_, 0.09, 0.012, rp.choice(LEAVES), "Leaf", bevel=0, side=dv.cross(V(0, 0, 1)) if abs(dv.z) < 0.95 else Y, w2=0.02)
        continue
      if ts == "knot":
        # tied up short: dock, a knot, then a short tuft
        a0, a1 = r + V(0.06, 0, -0.02), r + V(-0.12, 0, -0.02 + up_ * 0.1)
        seg("TK1", "Body", a0)
        loft([(a0, 0.12, 0.12), (a1, 0.13, 0.13)], maneM, "Tail", bevel=0.012)
        slab(a1 - V(0.03, 0, 0), a1 + V(-0.11, 0, -0.02), 0.17, 0.17, maneM, "TailKnot", bevel=0.025)
        seg("TK2", "TK1", a1 + V(-0.08, 0, -0.02))
        loft([(a1 + V(-0.08, 0, -0.01), 0.15, 0.15), (a1 + V(-0.2, 0, -0.32), 0.2, 0.17), (a1 + V(-0.17, 0, -0.5), 0.04, 0.04)], maneM, "Tail", bevel=0.014)
      elif ts == "braided":
        pts = [p for p, w, h in TP]
        sz = [0.13, 0.13, 0.12, 0.11, 0.1, 0.09, 0.08, 0.07]
        prev = pts[0]
        k = 0
        for a, c in zip(pts, pts[1:]):
            seg("TB%d" % (min(k // 2, 3) + 1), "Body" if k < 2 else "TB%d" % min(k // 2, 3), prev) if k % 2 == 0 and k < 8 else None
            for f in (0.5, 1.0):
                q = a.lerp(c, f)
                s_ = sz[min(k, len(sz) - 1)]
                slab(prev, q, s_, s_ * 0.9, maneM, "Braid", bevel=0.018, side=Y, w2=s_ * 0.8, d2=s_ * 0.75)
                prev, k = q, k + 1
        tip = pts[-1]
        loft([(tip, 0.08, 0.08), (tip + V(0.02, 0, -0.14), 0.13, 0.12), (tip + V(0.03, 0, -0.24), 0.03, 0.03)], maneM, "TailTuft", bevel=0.01)
      else:
        cuts = ((0, 2), (1, 3), (2, 4), (3, 6))
        for n_, (i0, i1) in enumerate(cuts):
            seg("TF%d" % (n_ + 1), "Body" if n_ == 0 else "TF%d" % n_, TP[0][0] if n_ == 0 else TP[i0][0].lerp(TP[i0 + 1][0], 0.15))
            link = list(TP[i0:i1])
            if n_ > 0: link[0] = (TP[i0][0].lerp(TP[i0 + 1][0], 0.0), TP[i0][1] * 0.96, TP[i0][2] * 0.96)
            if n_ > 0: link = link[0:1] + list(TP[i0 + 1:i1])
            if len(link) < 2: link = list(TP[i0:i0 + 2])
            loft(link, maneM, "Tail", bevel=0.014)
    seg(None)

    # legs
    xF, xH = 0.56 * H, -0.62 * H
    LEGS = (("FL", 1), ("FR", -1), ("BL", 1), ("BR", -1)) + ((("ML", 1), ("MR", -1)) if B.get("legs6") else ())
    for nm, s in LEGS:
        y = s * W * 0.3
        b = bb * 1.12          # sturdier cannons and forearms
        front = nm[0] != "B"
        sock = nm in B["socks"]
        if nm[0] == "M": xF = -0.04 * H     # the middle pair is built like a fore leg
        elif nm[0] == "F": xF = 0.56 * H
        if front:
            upper = [(V(xF, y * 0.6, zc - 0.22), 0.12 * b, 0.2 * b), (V(xF + 0.02, y, LL + 0.03), 0.18 * b, 0.24 * b),
                     (V(xF + 0.02, y, 0.56 * LL), 0.13 * b, 0.15 * b)]
            lower = [(V(xF + 0.02, y, 0.6 * LL), 0.14 * b, 0.155 * b), (V(xF + 0.02, y, 0.47 * LL), 0.145 * b, 0.16 * b),
                     (V(xF + 0.025, y, 0.4 * LL), 0.105 * b, 0.12 * b), (V(xF + 0.03, y, 0.2 * LL), 0.1 * b, 0.11 * b),
                     (V(xF + 0.035, y, 0.13), 0.125 * b, 0.14 * b), (V(xF + 0.06, y, 0.075), 0.11 * b, 0.1 * b)]
            hx = xF + 0.07
        else:
            upper = [(V(xH + 0.05, y * 0.5, zc + 0.05), 0.18 * b, 0.34 * b), (V(xH, y, LL + 0.05), 0.22 * b, 0.36 * b),
                     (V(xH - 0.08, y, 0.68 * LL), 0.16 * b, 0.22 * b), (V(xH - 0.12, y, 0.53 * LL), 0.13 * b, 0.17 * b)]
            lower = [(V(xH - 0.12, y, 0.56 * LL), 0.135 * b, 0.18 * b), (V(xH - 0.11, y, 0.46 * LL), 0.11 * b, 0.14 * b),
                     (V(xH - 0.08, y, 0.38 * LL), 0.1 * b, 0.115 * b), (V(xH - 0.06, y, 0.2 * LL), 0.1 * b, 0.11 * b),
                     (V(xH - 0.055, y, 0.13), 0.125 * b, 0.14 * b), (V(xH - 0.03, y, 0.075), 0.11 * b, 0.1 * b)]
            hx = xH - 0.02
        RIG[nm + "Upper"] = ("Body", upper[0][0] + V(0, 0, -0.04))
        RIG[nm + "Lower"] = (nm + "Upper", upper[-1][0])
        legU, legL = (coatM, ptsM) if not PRIM else ((frostW, frostW) if front else (barkW, barkW))
        loft(upper, legU, nm + "_Upper", bevel=0.012, ch=0.45)
        loft(lower, legL, nm + "_Lower", bevel=0.01, ch=0.4)
        if PRIM:
            # bark ridges up the trunk and roots for a hoof
            for k in range(4):
                a_ = lower[0][0] + V(rp.uniform(-0.05, 0.05), rp.uniform(-0.05, 0.05), -rp.uniform(0, 0.1))
                slab(a_, a_ + V(0, 0, -0.45 * LL), 0.03, 0.03, legL, nm + "_Ridge", bevel=0)
            for k in range(5):
                ang_ = TAU_ * k / 5 + rp.random()
                dv = V(math.cos(ang_), math.sin(ang_), -0.35).normalized()
                a_ = V(hx, y, 0.12)
                slab(a_, a_ + dv * rp.uniform(0.16, 0.26), 0.05, 0.05, legL, nm + "_Root", bevel=0.006, w2=0.015, d2=0.015)
            if front:
                for k in range(3):
                    q_ = upper[1][0] + V(rp.uniform(-0.05, 0.05), s * 0.07, rp.uniform(-0.2, 0.1))
                    slab(q_, q_ + V(0, s * 0.02, 0.1), 0.06, 0.05, iceM, nm + "_Upper", bevel=0, w2=0.01, d2=0.01)
        if sock:
            top = 0.5 * LL if B.get("stockings") else (0.42 * LL if B["feather"] else 0.26 * LL)
            sx = lower[3][0].x
            loft([(V(sx, y, top), 0.112 * b, 0.122 * b), (V(sx + 0.005, y, 0.13), 0.132 * b, 0.148 * b), (V(hx - 0.01, y, 0.075), 0.118 * b, 0.108 * b)],
                 whiteM, nm + "_Sock", bevel=0.008)
        # hoof
        if not PRIM: loft([(V(hx, y, 0.095), 0.13 * b, 0.125 * b), (V(hx + 0.01, y, 0.0), 0.165 * b, 0.19 * b, 1.0, 1.0)], hoofM, nm + "_Hoof", bevel=0.012, ch=0.4)
        HOOVES.append(V(hx, y, 0.0))
        if B.get("coronet"):
            loft([(V(hx - 0.005, y, 0.115), 0.15 * b, 0.15 * b), (V(hx, y, 0.085), 0.15 * b, 0.15 * b)], mat(B["coronet"], 0.25, 0.9), nm + "_Band", bevel=0.006)
        if B.get("barring"):
            for zz in (0.62 * LL, 0.7 * LL):
                bx = upper[-1][0].x if not front else xF + 0.02
                loft([(V(bx, y, zz + 0.02), 0.165 * b, 0.19 * b), (V(bx, y, zz - 0.02), 0.165 * b, 0.19 * b)], ptsM, "Barring", bevel=0.004)
        if B["feather"]:
            fx = lower[4][0].x
            fm = whiteM if sock else maneM
            for k, (dx, dy) in enumerate(((-0.07, 0), (-0.02, 0.06), (-0.02, -0.06))):
                a = V(fx + dx * 0.4, y + dy * 0.6, 0.24)
                slab(a, V(fx + dx, y + dy, 0.03), 0.09 * b, 0.07 * b, fm, "Feather", bevel=0.008, w2=0.13 * b, d2=0.1 * b)

    # harness collar (working draft)
    if B.get("collar"):
        leather, brass = mat("#3b2416", 0.5), mat("#c79a3e", 0.3, 0.85)
        for t, sc in ((0.08, 1.0),):
            c, tg, upv = nk(t), None, None
            tg = (nk(t + 0.02) - nk(t)).normalized()
            w_ = 0.62 * W * nt + 0.12
            h_ = 0.84 * D * nt + 0.1
            loft([(c - tg * 0.07, w_, h_), (c + tg * 0.07, w_ * 0.96, h_ * 0.96)], leather, "Collar", bevel=0.02, ch=0.55)
            for s in (-1, 1):
                k = c + Y * s * (w_ / 2 + 0.01)
                slab(k - tg * 0.0 + V(0, 0, -0.2), k + V(0, 0, 0.24), 0.05, 0.06, brass, "Hame", bevel=0.01, side=V(1, 0, 0))
                slab(k + V(0, 0, 0.24), k + V(-0.02, -s * 0.02, 0.33), 0.04, 0.04, brass, "HameTip", bevel=0.008, side=V(1, 0, 0))
    # ---- Horsemen of Amaria dressings ------------------------------------
    rr2 = random.Random(23)
    def surf(xf, side, zf):
        """A point on the torso's side, xf along the body (-1 rump .. 1 chest), zf -1 belly .. 1 back."""
        z = zc + zf * D * 0.45
        w = W * 0.47 * (1.0 - 0.25 * abs(zf)) * (1.0 - 0.35 * max(0, abs(xf) - 0.6))
        return V(xf * H, side * w, z)
    if B.get("halo"):
        hc, hr, hz, hstr = B["halo"]
        hm = mat(hc, 0.3, 0.6, emit=(hc, hstr))
        cen = p0 + V(-0.05, 0, hz)
        n = 16
        for k in range(n):
            a0, a1 = TAU_ * k / n, TAU_ * (k + 0.8) / n
            q0 = cen + V(math.cos(a0) * hr, math.sin(a0) * hr, 0)
            q1 = cen + V(math.cos(a1) * hr, math.sin(a1) * hr, 0)
            slab(q0, q1, 0.04, 0.05, hm, "Halo", bevel=0.006, side=V(0, 0, 1))
        # four little spokes like a crown of light
        for k in range(4):
            a = TAU_ * k / 4 + 0.4
            q = cen + V(math.cos(a) * hr, math.sin(a) * hr, 0)
            slab(q, q + V(0, 0, 0.12), 0.03, 0.03, hm, "HaloSpoke", bevel=0.004, w2=0.01, d2=0.01)
    if B.get("eyeGlow"):
        eg = mat(B["eyeGlow"], 0.2, emit=(B["eyeGlow"], 4.0))
        for s in (-1, 1):
            ep = hp(0.24, 0.035) + Y * s * 0.142 * hs
            slab(ep - d * 0.03 * hs, ep + d * 0.03 * hs, 0.012, 0.05 * hs, eg, "EyeGlow", bevel=0)
    if B.get("blinkers"):
        bm_ = mat(B["blinkers"], 0.4, 0.5)
        for s in (-1, 1):
            ep = hp(0.24, 0.03) + Y * s * 0.17 * hs
            slab(ep - d * 0.07 * hs, ep + d * 0.07 * hs, 0.02, 0.12 * hs, bm_, "Blinker", bevel=0.006)
            slab(ep + d * 0.07 * hs, hp(0.72, 0.0) + Y * s * 0.11 * hs, 0.012, 0.03, bm_, "BlinkerStrap", bevel=0)
    if B.get("caparison"):
        cl, trim = mat(B["caparison"][0], 0.65), mat(B["caparison"][1], 0.3, 0.8)
        for s in (-1, 1):
            for xf0, xf1 in ((-0.78, -0.3), (-0.3, 0.2), (0.2, 0.62)):
                a, b = surf(xf0, s, 0.95), surf(xf1, s, 0.95)
                yo = V(0, s * 0.03, 0)
                top0, top1 = a + yo, b + yo
                bot0, bot1 = V(a.x, a.y + s * 0.05, LL - 0.12), V(b.x, b.y + s * 0.05, LL - 0.12)
                me = bpy.data.meshes.new("Drape")
                me.from_pydata([top0, top1, bot1, bot0, top0 + V(0, s * 0.03, 0), top1 + V(0, s * 0.03, 0), bot1 + V(0, s * 0.03, 0), bot0 + V(0, s * 0.03, 0)], [],
                               [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])
                finish(me, "Caparison", cl, 0.01)
                slab(bot0 + V(0, s * 0.035, 0.03), bot1 + V(0, s * 0.035, 0.03), 0.07, 0.04, trim, "CapTrim", bevel=0.006, side=V(0, 0, 1))
                # a point at the bottom of each panel
                mid = bot0.lerp(bot1, 0.5) + V(0, s * 0.035, 0)
                slab(mid, mid + V(0, 0, -0.14), 0.12, 0.04, cl, "CapPoint", bevel=0.006, side=V(1, 0, 0), w2=0.01)
        # back cloth across the top
        loft([(surf(-0.8, 0, 1.0) + V(0, 0, 0.02), W * 1.0, 0.04, 1, 1), (surf(0.62, 0, 1.0) + V(0, 0, 0.02), W * 0.95, 0.04, 1, 1)], cl, "CapTop", bevel=0.008)
    if B.get("blossoms"):
        pc, cc, cnt = B["blossoms"]
        pm, cm = mat(pc, 0.5, emit=(pc, 0.4)), mat(cc, 0.4, emit=(cc, 1.5))
        leaf = mat("#4f7a3a", 0.6)
        pts = []
        for k in range(cnt):
            if k % 3 == 0:
                c, tg, upv = crest(rr2.uniform(0.05, 0.95))
                pts.append((c + upv * 0.04 + Y * rr2.uniform(-0.08, 0.08), upv))
            else:
                s = rr2.choice((-1, 1))
                q = surf(rr2.uniform(-0.8, 0.6), s, rr2.uniform(0.1, 1.0))
                pts.append((q + Y * s * 0.01, V(0, s, 0.4).normalized()))
        for q, nrm in pts:
            sz = rr2.uniform(0.05, 0.08)
            side_ = nrm.cross(V(0, 0, 1)) if abs(nrm.z) < 0.9 else V(1, 0, 0)
            if side_.length < 0.1: side_ = V(1, 0, 0)
            side_.normalize()
            o2 = side_.cross(nrm).normalized()
            for dv in (side_, -side_, o2, -o2):
                slab(q, q + dv * sz + nrm * 0.01, sz * 0.7, 0.02, pm, "Petal", bevel=0.004, side=nrm.cross(dv) if nrm.cross(dv).length > 0.1 else V(0, 0, 1), w2=sz * 0.4)
            slab(q, q + nrm * 0.03, sz * 0.45, sz * 0.45, cm, "Bud", bevel=0.004, side=side_)
            slab(q - side_ * sz * 0.2, q - side_ * sz * 1.4 + nrm * 0.01, 0.04, 0.012, leaf, "Leaf", bevel=0.003, side=o2, w2=0.015)
    if B.get("branches"):
        wood, leafc = mat(B["branches"][0], 0.7), mat(B["branches"][1], 0.55, emit=(B["branches"][1], 0.3))
        for s in (-1, 1):
            a = p0 + u * 0.1 * hs + Y * s * 0.07 * hs
            b1 = a + V(-0.06, s * 0.13, 0.3)
            b2 = b1 + V(-0.14, s * 0.13, 0.2)
            slab(a, b1, 0.05, 0.05, wood, "Antler", bevel=0.008, w2=0.04, d2=0.04)
            slab(b1, b2, 0.04, 0.04, wood, "Antler", bevel=0.006, w2=0.025, d2=0.025)
            b3 = b1 + V(0.1, s * 0.06, 0.15)
            slab(b1, b3, 0.03, 0.03, wood, "Antler", bevel=0.006, w2=0.02, d2=0.02)
            for tip in (b2, b3, b1.lerp(b2, 0.5) + V(-0.06, 0, 0.02)):
                slab(tip, tip + V(0.03, s * 0.05, 0.06), 0.08, 0.025, leafc, "AntlerLeaf", bevel=0.004, side=V(1, 0, 0), w2=0.02)
    if B.get("hoard"):
        gold, gem = mat("#e2b34a", 0.25, 0.95), mat(B["hoard"], 0.15, 0.2, emit=(B["hoard"], 0.8))
        # coin garlands swagged along the neck and flank
        for s in (-1, 1):
            for (xa, za), (xb, zb), sag in (((-0.7, 0.85), (0.1, 0.85), 0.32), ((0.1, 0.85), (0.6, 0.6), 0.22)):
                pa, pb = surf(xa, s, za), surf(xb, s, zb)
                for k in range(13):
                    f = k / 12
                    q = pa.lerp(pb, f) + V(0, s * 0.035, -math.sin(f * math.pi) * sag)
                    slab(q - V(0, 0, 0.025), q + V(0, 0, 0.025), 0.05, 0.015, gold, "Coin", bevel=0.004, side=V(1, 0, 0))
                    if k % 4 == 2:
                        slab(q + V(0, s * 0.012, -0.05), q + V(0, s * 0.012, -0.11), 0.05, 0.03, gem, "Jewel", bevel=0.006, side=V(1, 0, 0), w2=0.01)
            # saddlebags heaped full
            bag = mat("#5b2a3a", 0.6)
            q = surf(-0.45, s, 0.55) + V(0, s * 0.09, 0)
            slab(q + V(0, 0, 0.18), q + V(0, 0, -0.2), 0.34, 0.16, bag, "Bag", bevel=0.03, side=V(1, 0, 0))
            for k in range(7):
                g = q + V(rr2.uniform(-0.12, 0.12), s * rr2.uniform(-0.03, 0.05), 0.2 + rr2.uniform(0, 0.08))
                slab(g, g + V(0, 0, 0.04), 0.06, 0.06, gold if k % 3 else gem, "Spill", bevel=0.006)
        # a heavy gold neck collar
        c, tg, upv = crest(0.15)
        loft([(nk(0.12), 0.62 * W * B["nt"] + 0.08, 0.86 * D * B["nt"] + 0.08), (nk(0.2), 0.58 * W * B["nt"] + 0.08, 0.8 * D * B["nt"] + 0.08)], gold, "GoldCollar", bevel=0.01, ch=0.55)
    if B.get("nimbus"):
        nc, nr, nstr, rays = B["nimbus"]
        nm = mat(nc, 0.3, 0.6, emit=(nc, nstr))
        cen = p0 + u * 0.1 * hs - d * 0.12 * hs + V(0, 0.2, 0.0)
        for rr_, th in ((nr, 0.06), (nr * 0.74, 0.03)):
            n = 28
            for k in range(n):
                a0, a1 = TAU_ * k / n, TAU_ * (k + 1) / n
                q0 = cen + V(math.cos(a0) * rr_, 0, math.sin(a0) * rr_)
                q1 = cen + V(math.cos(a1) * rr_, 0, math.sin(a1) * rr_)
                slab(q0, q1, 0.03, th, nm, "Nimbus", bevel=0.004, side=Y)
        for k in range(rays):
            a = TAU_ * k / rays + math.pi / 2
            dv = V(math.cos(a), 0, math.sin(a))
            L = 0.17 if k % 2 == 0 else 0.08
            q = cen + dv * (nr + 0.04)
            slab(q, q + dv * L, 0.025, 0.07, nm, "Ray", bevel=0.004, side=Y, w2=0.01, d2=0.006)
    if B.get("chanfron"):
        metal, horn, gemc = B["chanfron"]
        mm = mat(metal, 0.28, 0.9)
        slab(hp(0.0, 0.135), hp(0.78, 0.1), 0.22 * hs, 0.035, mm, "Chanfron", bevel=0.008, side=Y, w2=0.16 * hs)
        if horn > 0:
            base = hp(0.1, 0.17)
            dv = (d * 0.62 + u * 0.78).normalized()
            slab(base, base + dv * horn, 0.08, 0.08, mm, "Horn", bevel=0.006, w2=0.006, d2=0.006, side=Y)
            slab(base + dv * horn * 0.15, base + dv * horn * 0.22, 0.1, 0.1, mm, "HornRing", bevel=0.004, side=Y)
        if gemc:
            gm = mat(gemc, 0.15, 0.2, emit=(gemc, 3.0))
            slab(hp(0.32, 0.16), hp(0.42, 0.155), 0.07, 0.05, gm, "BrowGem", bevel=0.01, side=Y)
    if B.get("peytral"):
        metal, trimc = B["peytral"]
        mm, tm = mat(metal, 0.28, 0.9), mat(trimc, 0.25, 0.9)
        loft([(nk(-0.04), 0.56 * W * B["nt"] + 0.12, 0.9 * D * B["nt"] + 0.1), (nk(0.1), 0.6 * W * B["nt"] + 0.1, 0.78 * D * B["nt"] + 0.08)], mm, "Peytral", bevel=0.012, ch=0.5)
        loft([(nk(-0.07), 0.56 * W * B["nt"] + 0.15, 0.9 * D * B["nt"] + 0.13), (nk(-0.03), 0.56 * W * B["nt"] + 0.15, 0.9 * D * B["nt"] + 0.13)], tm, "PeyTrim", bevel=0.008, ch=0.5)
        for t in (0.15, 0.32, 0.49, 0.66):  # crinet plates down the neck
            c, tg, upv = crest(t)
            slab(c - upv * 0.06, c + upv * 0.03, 0.22 * (1.1 - t * 0.5), 0.13, mm, "Crinet", bevel=0.008, side=Y)
    # floating motes: embers, stars, ash
    if B.get("motes"):
        mc, cnt, where, sz, strength = B["motes"]
        mm = mat(mc, 0.4, emit=(mc, strength))
        rr = random.Random(11)
        for k in range(cnt):
            if where == "mane":
                c, tg, upv = crest(rr.uniform(0.05, 1.0))
                p = c + upv * rr.uniform(0.1, 0.32) + V(rr.uniform(-0.2, 0.05), rr.uniform(-0.25, 0.25), rr.uniform(0, 0.12))
            elif where == "hooves":
                hv = HOOVES[rr.randrange(len(HOOVES))]
                p = hv + V(rr.uniform(-0.3, 0.2), rr.uniform(-0.25, 0.25), rr.uniform(0.02, 0.45))
            else:
                p = V(rr.uniform(-1.3 * H, 1.4 * H), rr.uniform(-0.7, 0.7), rr.uniform(0.4, zc + 1.0))
            e = sz * rr.uniform(0.6, 1.3)
            ax = V(rr.uniform(-1, 1), rr.uniform(-1, 1), rr.uniform(-1, 1)).normalized()
            sd = V(rr.uniform(-1, 1), rr.uniform(-1, 1), rr.uniform(-1, 1)).normalized()
            slab(p - ax * e / 2, p + ax * e / 2, e, e, mm, "Mote", bevel=0, side=sd)
    # dorsal stripe (dun)
    if B.get("dorsal"):
        pts = [V(x * H, 0, zc + zo * D + hf * D / 2 + 0.003) for x, zo, wf, hf, tw, bw_ in T[1:-2]]
        for a, c in zip(pts, pts[1:]):
            slab(a, c, 0.06, 0.012, ptsM, "Dorsal", bevel=0)

    # tack: sleek saddle, cloth, bridle
    if B.get("tack"):
        tk = B["tack"] if isinstance(B["tack"], dict) else {}
        cloth = mat(tk.get("cloth", "#7c1f27"), 0.6)
        gilt = mat(tk.get("metal", "#d6ad52"), 0.3, 0.85)
        leather = mat(tk.get("leather", "#4a2b19"), 0.45)
        sx = 0.08 * H
        top = zc + 0.46 * D
        loft([(V(sx - 0.26, 0, top - 0.06), W * 0.82, 0.16, 1, 1), (V(sx + 0.24, 0, top - 0.05), W * 0.8, 0.16, 1, 1)], gilt, "ClothTrim", bevel=0.01)
        loft([(V(sx - 0.24, 0, top - 0.04), W * 0.84, 0.17, 1, 1), (V(sx + 0.22, 0, top - 0.03), W * 0.82, 0.17, 1, 1)], cloth, "Cloth", bevel=0.01)
        for s in (-1, 1):
            slab(V(sx - 0.2, s * W * 0.43, top - 0.02), V(sx + 0.2, s * W * 0.43, top - 0.02), 0.03, 0.0, cloth, "x", bevel=0) if False else None
            pass
        loft([(V(sx - 0.2, 0, top + 0.06), 0.3, 0.1), (V(sx, 0, top + 0.04), 0.27, 0.06), (V(sx + 0.17, 0, top + 0.07), 0.2, 0.1)], leather, "Seat", bevel=0.012)
        slab(V(sx - 0.17, 0, top + 0.06), V(sx - 0.21, 0, top + 0.13), 0.3, 0.07, leather, "Cantle", bevel=0.012, w2=0.27)
        slab(V(sx + 0.15, 0, top + 0.06), V(sx + 0.18, 0, top + 0.12), 0.18, 0.08, leather, "Pommel", bevel=0.012, w2=0.13)
        slab(V(sx + 0.18, 0, top + 0.12), V(sx + 0.185, 0, top + 0.15), 0.06, 0.06, gilt, "Horn", bevel=0.006)
        for s in (-1, 1):
            a = V(sx - 0.01, s * (W * 0.47), top - 0.02)
            slab(a, a + V(0, 0, -0.42), 0.035, 0.01, leather, "Leather", bevel=0, side=V(1, 0, 0))
            st = a + V(0, s * 0.015, -0.45)
            slab(st, st + V(0, 0, -0.05), 0.1, 0.04, gilt, "Stirrup", bevel=0.008, side=V(1, 0, 0))
        # bridle: noseband and cheek straps, gold browband
        for t in (0.72,):
            slab(hp(t, 0.0) - d * 0.02, hp(t, 0.0) + d * 0.02, 0.215 * hs, 0.255 * hs, leather, "Noseband", bevel=0.005)
        slab(p0 + u * 0.12 * hs - d * 0.01, p0 + u * 0.12 * hs + d * 0.02, 0.27 * hs, 0.04, gilt, "Browband", bevel=0.005)
        for s in (-1, 1):
            a = p0 + Y * s * 0.125 * hs + d * 0.03
            slab(a, hp(0.72, 0.0) + Y * s * 0.11 * hs, 0.012, 0.03, leather, "Cheek", bevel=0)

    if B.get("emblem"):
        # an original brand: a five-point star inside a broken crest ring, on both sides of the neck
        ec, rc = mat(B["emblem"][0], 0.35, emit=(B["emblem"][0], 0.6)), mat(B["emblem"][1], 0.3, 0.8)
        for s in (-1, 1):
            c0 = nk(0.5)
            tg = (nk(0.52) - nk(0.48)).normalized()
            upv = tg.cross(Y).normalized()
            cen = c0 + Y * s * (0.5 * W * nt * 0.5 + 0.012)
            R1, R2 = 0.11, 0.045
            for k in range(5):
                a0 = TAU_ * k / 5 + math.pi / 2
                tip = cen + (upv * math.sin(a0) + tg * math.cos(a0)) * R1
                for dk in (-1, 1):
                    a1 = a0 + dk * TAU_ / 10
                    inn = cen + (upv * math.sin(a1) + tg * math.cos(a1)) * R2
                    slab(inn, tip, 0.03, 0.01, ec, "Emblem", bevel=0, side=Y, w2=0.006)
            for k in range(12):
                if k in (2, 8): continue
                a0, a1 = TAU_ * k / 12, TAU_ * (k + 0.75) / 12
                q0 = cen + (upv * math.sin(a0) + tg * math.cos(a0)) * 0.15
                q1 = cen + (upv * math.sin(a1) + tg * math.cos(a1)) * 0.15
                slab(q0, q1, 0.022, 0.01, rc, "Crest", bevel=0, side=Y)
    if B.get("muscle"):
        # heavy muscle: shoulder, forearm and quarter masses laid over the body
        for s in (-1, 1):
            for xf, zf, w_, h_, L_ in ((0.55, 0.15, 0.2, 0.34, 0.34), (-0.62, 0.25, 0.26, 0.4, 0.44), (0.2, -0.35, 0.16, 0.22, 0.5)):
                q = surf(xf, s, zf) - V(0, s * w_ * 0.12, 0)
                loft([(q + V(L_ / 2, 0, 0), h_ * 0.45, w_ * 0.2), (q + V(L_ * 0.1, 0, 0), h_, w_ * 0.42), (q - V(L_ * 0.25, 0, 0), h_ * 0.9, w_ * 0.38), (q - V(L_ / 2, 0, 0), h_ * 0.4, w_ * 0.16)],
                     coatM, "Muscle", bevel=0.02, ch=0.48, side=V(0, 0, 1))
    if PRIM:
        # summer bloom over the barrel, spring buds on the chest, frost where neck meets chest
        for k in range(46):
            s = rp.choice((-1, 1)); xf = rp.uniform(-0.35, 0.75); zf = rp.uniform(-0.2, 1.0)
            q = surf(xf, s, zf); nrm = V(0, s, 0.5 if zf > 0.6 else 0.1).normalized()
            pal = BLOOMS if xf < 0.35 else BUDS
            sz = rp.uniform(0.04, 0.075) if xf < 0.35 else rp.uniform(0.03, 0.045)
            sd = nrm.cross(V(1, 0, 0)).normalized()
            for dv in (sd, -sd, V(1, 0, 0), V(-1, 0, 0)):
                slab(q, q + dv * sz + nrm * 0.01, sz * 0.7, 0.015, rp.choice(pal), "Petal", bevel=0, side=nrm.cross(dv) if nrm.cross(dv).length > 0.1 else V(0, 0, 1), w2=sz * 0.35)
            slab(q, q + nrm * 0.025, sz * 0.4, sz * 0.4, km("#f2c230", 0.5, "Petal"), "Bud", bevel=0, side=sd)
        for k in range(20):
            s = rp.choice((-1, 1)); q = surf(rp.uniform(-1.0, -0.4), s, rp.uniform(-0.4, 1.0))
            dv = V(rp.uniform(-0.5, 0.2), s * 0.6, rp.uniform(-0.6, 0.4)).normalized()
            slab(q, q + dv * 0.13, 0.09, 0.012, rp.choice(LEAVES), "Leaf", bevel=0, side=V(0, 0, 1) if abs(dv.z) < 0.9 else Y, w2=0.02)
    root = bpy.data.objects.new("Horse", None)
    bpy.context.collection.objects.link(root)
    for o in PARTS:
        o.parent = root
    sc_ = B.get("scale", 1.0)
    root.scale = (sc_, sc_, sc_)
    root.location = origin
    root.rotation_euler = (0, 0, yaw)
    return root

def variant(base, **kw):
    v = dict(BREEDS[base]); v.update(kw); v["breed"] = base
    return v

SHEET = [
    ("Sandrunner  /  Palomino", variant("Sandrunner", coat="#d6a34f", points="#d6a34f", mane="#f6efe0", dapple=None, hoof="#6a5a48",
                                       face="stripe", socks=("FL", "BR"), maneLen=1.0)),
    ("Destrier  /  Bay, braided", variant("Destrier", coat="#6e3b1f", points="#1c1512", mane="#1a1412", face="star", socks=(),
                                          maneStyle="braided", tailStyle="knot", tack=dict(cloth="#1f3155", metal="#c9ccd2", leather="#2d1c12"))),
    ("Draft  /  Blue roan", variant("Draft", coat="#4c5159", pattern=("roan", "#c6cad0"), points="#1f2024", mane="#1f2024", hoof="#3a3a3c",
                                     face="bald", seed=2, tailStyle="braided")),
    ("Steppe  /  Tobiano pinto", variant("Steppe", coat="#8c5530", points="#8c5530", pattern=("pinto", "#f0ebe2"), mane="#e9e2d4", hoof="#6b5a4a",
                                          face="blaze", dorsal=False, seed=5, maneStyle="mohawk", tail=(0.05, 1.0))),
    ("Sandrunner  /  Blanket appaloosa", variant("Sandrunner", coat="#5e3f2b", points="#2a201a", pattern=("appaloosa", "#efe8dc"), dapple=None,
                                                 mane="#2a201a", hoof="#3c3430", face="snip", seed=1, tail=(0.3, 1.25))),
    ("Destrier  /  Buckskin", variant("Destrier", coat="#c9a26a", points="#1d1713", mane="#1d1713", face=None, socks=(), maneLen=1.5,
                                      tack=dict(cloth="#2f4a2c", metal="#d6ad52", leather="#4a2b19"))),
    ("Steppe  /  Grulla dun", variant("Steppe", coat="#867c70", points="#26211d", mane="#26211d", face="starsnip", stockings=True, socks=("FR",))),
    ("ICONIC  /  Emberhoof", variant("Destrier", coat="#2a211e", pattern=("sooty", "#0f0b0a"), points="#120e0d", mane="#ff6a14", glow="#ff5a0a",
                                      glowHooves=True, hoof="#ff8a3a", face=None, socks=(), maneStyle="mohawk", tack=False, tail=(0.15, 1.3))),
]

def label(text, loc):
    bpy.ops.object.text_add(location=loc)
    t = bpy.context.object
    t.data.body = text
    t.data.size = 0.26
    t.data.align_x = "CENTER"
    t.data.extrude = 0.004
    t.rotation_euler = (math.radians(70), 0, 0)
    t.data.materials.append(mat("#3b332c", 0.6))

ICONIC = [
    ("Emberhoof  /  Iconic Destrier", variant("Destrier", coat="#1d1716", pattern=("sooty", "#0c0909"), points="#0f0c0b", mane="#ff5a0a", glow="#ff4400",
        glowHooves=True, hoof="#ff5a14", face=None, socks=(), maneStyle="flow", maneLen=1.5, tail=(0.15, 1.3), scale=1.08,
        tack=dict(cloth="#1a1414", metal="#d6ad52", leather="#231812"), motes=("#ff5a10", 26, "mane", 0.035, 3.0))),
    ("Hollowstar  /  Iconic Palfrey", variant("Sandrunner", bd=0.95, ll=1.05, bb=0.92, coat="#9aa0a8", pattern=("dapple", "#c9d0da"), dapple=None, seed=7,
        points="#4a4f57", mane="#dfe8ff", glow="#9fc0ff", hoof="#3a3a3e", face="star", markGlow="#bcd4ff", socks=(), maneLen=1.4,
        coronet="#d9dee6", tail=(0.25, 1.3), motes=("#cfe0ff", 22, "around", 0.03, 8.0))),
    ("Old Brewer  /  Iconic Draft", variant("Draft", coat="#8a4320", points="#8a4320", mane="#e2cc95", hoof="#c9b89a", face="bald",
        stockings=True, scale=1.18, tailStyle="braided", collar=True)),
    ("The Pale Courser  /  Iconic Sandrunner", variant("Sandrunner", coat="#efebe3", points="#e4ded3", dapple=None, mane="#e6c46e", glow="#d9a93a",
        hoof="#e0c06a", glowHooves=True, face=None, socks=(), maneStyle="mohawk", coronet="#e0b54e", tail=(0.4, 1.35),
        motes=("#f0d48a", 16, "hooves", 0.03, 5.0))),
    ("Ashwalker  /  Iconic Steppe", variant("Steppe", coat="#6b665e", points="#1a1817", mane="#b9b4ac", hoof="#2a2724", face="snip",
        scale=0.92, maneStyle="flow", maneLen=1.1, barring=True, motes=("#8f8a84", 30, "hooves", 0.05, 0.0))),
]
AMARIAN = "#f0a274"   # her rose-gold light, shared by all four mounts
HORSEMEN = [
    ("Accord  /  Mount of the Horseman of Peace", variant("Destrier", coat="#f2ede4", points="#e6dfd2", mane="#fff1c8", glow="#ffd88a", glowHooves=True, hoof="#f0c860",
        face=None, socks=(), maneLen=1.8, tail=(0.1, 1.45), scale=1.14, tack=dict(cloth="#253a6e", metal="#e8b84e", leather="#efe4cc"),
        nimbus=("#ffcf7a", 0.36, 3.0, 16), chanfron=("#e8b84e", 0, "#7fc4ff"), peytral=("#e8b84e", "#f6e2a8"), eyeGlow="#ffe2b0",
        motes=("#ffe7a8", 26, "around", 0.03, 6.0))),
    ("Unswerving  /  Mount of the Horseman of Purpose", variant("Destrier", bl=1.34, bd=1.1, bw=1.14, bb=1.22, nt=1.22, hs=1.06, legs6=True, coat="#3a3d44", pattern=("sooty", "#16171b"),
        points="#121316", mane="#121316", hoof="#9a9fa8", face=None, socks=(), maneStyle="roach", tailStyle="knot", scale=1.08, tack=False,
        blinkers="#5b5f68", chanfron=("#6d727c", 0.62, "#ff5a3c"), peytral=("#6d727c", "#ff6a48"), nimbus=("#ff7a52", 0.36, 3.0, 4),
        eyeGlow="#ff6a48", motes=("#ff8a5a", 22, "hooves", 0.03, 5.0))),
    ("Everbloom  /  Mount of the Horseman of Life", variant("Sandrunner", bd=0.98, coat="#e8e0c8", pattern=("roan", "#a9c28f"), dapple=None, seed=4,
        points="#5f7d48", mane="#9fdc6e", glow="#a8e27a", hoof="#6b5a40", face=None, socks=(), maneLen=1.7, tail=(0.2, 1.4), scale=1.06,
        branches=("#6b4f35", "#b9e38c"), blossoms=("#f8a8c4", "#ffe7a0", 46), nimbus=("#c6f08a", 0.36, 2.6, 10), eyeGlow="#d8ffb0",
        motes=("#ffb6d0", 30, "around", 0.035, 3.0))),
    ("Gilded Plenty  /  Mount of the Horseman of Satiety", variant("Draft", bw=1.42, bd=1.26, coat="#4d2130", pattern=("sooty", "#2a0f19"), points="#2a0f19",
        mane="#f0cc6a", hoof="#e8b84e", glow="#ffcf5a", glowHooves=True, face=None, socks=(), maneStyle="braided", tailStyle="braided", scale=1.2,
        hoard="#e8365c", chanfron=("#e8b84e", 0, "#e8365c"), peytral=("#e8b84e", "#e8365c"), nimbus=("#ffcf5a", 0.36, 3.0, 8),
        eyeGlow="#ff7a90", motes=("#ffd76a", 34, "hooves", 0.035, 5.0))),
]
SPECIAL = {
    # working name: Platinum Star. A deep purple, heavily muscled warhorse with a wild dark mane and an original brand.
    "PlatinumStar": variant("Destrier", bw=1.18, bd=1.1, bb=1.2, nt=1.25, hs=1.04, arch=0.2, coat="#4b2a6e", pattern=("sooty", "#2a1440"),
        points="#24123a", mane="#1a1626", hoof="#2a2430", face=None, socks=(), maneStyle="wild", tailStyle="full", tail=(0.2, 1.1),
        tack=False, muscle=True, emblem=("#e9d7ff", "#c9a14a")),
    # the first horse, made by the goddess of nature. Boss reward, never rolled.
    "Primordial": variant("Draft", bl=1.12, bd=1.1, bw=1.15, ll=1.06, bb=1.4, nt=1.2, hs=1.08, arch=0.1, coat="#4f8a2f", points="#3f2b1d",
        mane="#5fa03a", hoof="#3f2b1d", face=None, socks=(), feather=False, maneStyle="flow", tack=False, primordial=True),
}
ITILE = next((int(a[6:]) for a in argv if a.startswith("itile=")), None)
HTILE = next((int(a[6:]) for a in argv if a.startswith("htile=")), None)
if HTILE is not None:
    SHEET, ITILE = HORSEMEN, HTILE
elif ITILE is not None:
    SHEET = ICONIC
STILE = next((a[6:] for a in argv if a.startswith("stile=")), None)
if STILE: SHEET, ITILE = [(STILE, SPECIAL[STILE])], 0
TILE = next((int(a[5:]) for a in argv if a.startswith("tile=")), ITILE)
if TILE is not None:
    name, B = SHEET[TILE]
    build(B, (0, 0, 0), math.radians(-30))
    order = ["tile"]
    VIEW = "three"
elif "sheet" in argv:
    for i, (name, B) in enumerate(SHEET):
        row, col = divmod(i, 4)
        x = (col - 1.5) * 3.5 + (1.4 if row else 0)
        yv = 5.0 * row
        build(B, (x, yv, 0), math.radians(-30))
        label(name, (x + 0.2, yv - 1.35, 0.06))
    order = ["sheet"] * 8
else:
    order = ["Sandrunner", "Destrier", "Draft", "Steppe"] if not ONLY else [ONLY]
    for i, k in enumerate(order):
        yaw = math.radians(-30) if VIEW == "three" else 0.0
        build(BREEDS[k], ((i - (len(order) - 1) / 2) * 2.9, 0, 0), yaw)

# ---- coat patterns baked to textures (white pattern, alpha = where it shows), one atlas per body.
# Sizes follow real coats (1 unit here is about 1 m): leopard spots 5-12 cm, dapple rings ~10 cm,
# tobiano patches 30-100 cm, flea-bites 1-2 cm.
PATTERNS = ["dapple", "roan", "fleabit", "leopard", "appaloosa", "pinto", "dorsal", "sooty", "cracks", "feathers"]
# extra marks for the iconic horses, baked only onto the bodies that wear them
BODY_KINDS = {
    "Destrier": PATTERNS + ["embers"], "Sandrunner": PATTERNS + ["stars"], "Draft": PATTERNS, "Steppe": PATTERNS,
    "hm0": ["filigree"], "hm1": ["scales"], "hm2": ["vines"], "hm3": ["filigree"], "PlatinumStar": ["stars", "sooty"],
}
METAL = ("filigree", "scales")      # these also get a metalness mask: gold and iron that catch the light
PATTERN_RES = 1024
def bake_masks(coats, base, seed=0, kinds=PATTERNS):
    PATTERNS = list(kinds) + ["none"]
    import numpy as np
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 4
    bpy.ops.object.select_all(action="DESELECT")
    for o in coats: o.select_set(True)
    bpy.context.view_layer.objects.active = coats[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.012)
    try: bpy.ops.uv.pack_islands(margin=0.012)
    except Exception as e: print("pack skipped", e)
    bpy.ops.object.mode_set(mode="OBJECT")
    keep = [list(o.data.materials) for o in coats]
    files = {}
    for kind in PATTERNS:
        img = bpy.data.images.new("pat_" + kind, PATTERN_RES, PATTERN_RES, alpha=True)
        img.colorspace_settings.name = "Non-Color"
        m = bpy.data.materials.new("mask_" + kind); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear()
        N, L = nt.nodes.new, nt.links.new
        out = N("ShaderNodeOutputMaterial"); em = N("ShaderNodeEmission"); L(em.outputs[0], out.inputs["Surface"])
        geo = N("ShaderNodeNewGeometry")
        sep = N("ShaderNodeSeparateXYZ"); L(geo.outputs["Position"], sep.inputs[0])
        X, Yy, Z = sep.outputs["X"], sep.outputs["Y"], sep.outputs["Z"]
        mp = N("ShaderNodeMapping"); mp.inputs["Location"].default_value = (seed * 3.17 + 0.37, seed * 1.73 + 0.11, seed * 0.91)
        L(geo.outputs["Position"], mp.inputs["Vector"])
        P = mp.outputs["Vector"]
        def step(val, lo, hi, a=0.0, b=1.0):
            r = N("ShaderNodeMapRange")
            r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = lo, hi
            r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = a, b
            L(val, r.inputs["Value"]); return r.outputs["Result"]
        def op(kind_, a, b):
            n = N("ShaderNodeMath"); n.operation = kind_
            for i, v in enumerate((a, b)):
                if isinstance(v, (int, float)): n.inputs[i].default_value = v
                else: L(v, n.inputs[i])
            return n.outputs[0]
        mul = lambda a, b: op("MULTIPLY", a, b)
        def vor(scale, feature="F1", vec=P):
            v = N("ShaderNodeTexVoronoi"); v.feature = feature; v.inputs["Scale"].default_value = scale
            L(vec, v.inputs["Vector"]); return v
        def rnd(v):  # one random number per voronoi cell
            sc = N("ShaderNodeSeparateColor"); L(v.outputs["Color"], sc.inputs[0]); return sc.outputs["Red"]
        def noise(scale, detail=2.0):
            n = N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale; n.inputs["Detail"].default_value = detail
            L(P, n.inputs["Vector"]); return n
        def warped(amount, scale):  # position pushed about by noise, for ragged natural edges
            n = noise(scale)
            vm = N("ShaderNodeVectorMath"); vm.operation = "SCALE"; vm.inputs["Scale"].default_value = amount
            L(n.outputs["Color"], vm.inputs[0])
            va = N("ShaderNodeVectorMath"); va.operation = "ADD"; L(P, va.inputs[0]); L(vm.outputs[0], va.inputs[1])
            return va.outputs[0]
        head = step(X, 0.95, 1.1, 1.0, 0.0)            # 1 behind the head, 0 on it
        upper = step(Z, 0.95, 1.2)                      # fades out down the legs
        if kind == "dapple":
            v = vor(8.0, "F1", warped(0.04, 6.0))      # soft pale discs about 10 cm across, in a darker net
            fac = mul(mul(step(v.outputs["Distance"], 0.2, 0.42, 1.0, 0.0), upper), 0.75)
        elif kind == "roan":
            n = noise(85.0, 3.0)
            fac = mul(mul(step(n.outputs["Fac"], 0.47, 0.56, 0.0, 0.8), step(Z, 1.05, 1.3)), step(X, 1.25, 1.45, 1.0, 0.0))
        elif kind == "fleabit":
            v = vor(42.0)
            fac = mul(mul(step(v.outputs["Distance"], 0.2, 0.26, 1.0, 0.0), step(rnd(v), 0.5, 0.52)), step(Z, 0.6, 0.8))
        elif kind == "leopard":
            v = vor(11.0, "F1", warped(0.03, 9.0))
            fac = mul(mul(step(v.outputs["Distance"], 0.3, 0.36, 1.0, 0.0), step(rnd(v), 0.22, 0.24)), step(Z, 0.55, 0.7))
        elif kind == "appaloosa":
            wx = N("ShaderNodeSeparateXYZ"); L(warped(0.25, 3.0), wx.inputs[0])
            blanket = mul(step(wx.outputs["X"], 0.12, 0.02), step(wx.outputs["Z"], 1.18, 1.3))
            v = vor(9.0, "F1", warped(0.03, 9.0))
            spots = mul(step(v.outputs["Distance"], 0.3, 0.36, 1.0, 0.0), step(rnd(v), 0.3, 0.32))
            fac = mul(blanket, op("SUBTRACT", 1.0, spots))
        elif kind == "pinto":
            v = vor(1.9, "F1", warped(0.3, 2.2))
            fac = mul(step(rnd(v), 0.44, 0.455), step(Z, 0.75, 0.8))
        elif kind == "dorsal":
            ay = op("ABSOLUTE", Yy, 0.0)
            fac = mul(mul(step(ay, 0.03, 0.045, 1.0, 0.0), step(Z, 1.3, 1.35)), step(X, 0.62, 0.7, 1.0, 0.0))
        elif kind == "cracks":
            # fine dark cracks through caked ash
            v = vor(14.0, "DISTANCE_TO_EDGE", warped(0.05, 8.0))
            v2 = vor(31.0, "DISTANCE_TO_EDGE", warped(0.03, 15.0))
            fac = op("MAXIMUM", step(v.outputs["Distance"], 0.035, 0.0), mul(step(v2.outputs["Distance"], 0.03, 0.0), 0.6))
        elif kind == "feathers":
            # overlapping feather scales: rounded cells shaded darker toward the back edge
            v = vor(26.0, "F1", P)
            edge = step(v.outputs["Distance"], 0.28, 0.42)
            fac = mul(edge, mul(step(rnd(v), 0.0, 1.0, 0.55, 1.0), 0.9))
        elif kind == "embers":
            # glowing seams through a dark hide, densest on the legs and chest
            v = vor(9.0, "DISTANCE_TO_EDGE", warped(0.08, 5.0))
            v2 = vor(23.0, "DISTANCE_TO_EDGE", warped(0.04, 11.0))
            low = step(Z, 1.6, 0.9, 0.45, 1.0)
            fac = mul(op("MAXIMUM", step(v.outputs["Distance"], 0.05, 0.0), mul(step(v2.outputs["Distance"], 0.035, 0.0), 0.7)), low)
        elif kind == "stars":
            # a night sky in the coat: fine specks, a few bright stars, faint drifting wisps
            v = vor(70.0)
            specks = mul(step(v.outputs["Distance"], 0.12, 0.2, 1.0, 0.0), step(rnd(v), 0.86, 0.88))
            v2 = vor(18.0)
            stars = mul(step(v2.outputs["Distance"], 0.07, 0.13, 1.0, 0.0), step(rnd(v2), 0.9, 0.92))
            n = noise(2.2, 6.0)
            wisps = mul(step(n.outputs["Fac"], 0.55, 0.75), 0.35)
            fac = op("MAXIMUM", op("MAXIMUM", specks, stars), wisps)
        elif kind == "vines":
            # thin climbing vines with leaf buds, rising from the hooves
            n = noise(3.5, 4.0)
            band = op("ABSOLUTE", op("SUBTRACT", n.outputs["Fac"], 0.5), 0.0)
            vine = step(band, 0.018, 0.006)
            v = vor(16.0, "F1", warped(0.1, 4.0))
            buds = mul(step(v.outputs["Distance"], 0.14, 0.2, 1.0, 0.0), mul(step(band, 0.06, 0.02), step(rnd(v), 0.6, 0.62)))
            fac = op("MAXIMUM", vine, buds)
        elif kind == "filigree":
            # fine gold scrollwork: thin curling lines and small studs along the topline and quarters
            n = noise(5.0, 3.0)
            band = op("ABSOLUTE", op("SUBTRACT", n.outputs["Fac"], 0.5), 0.0)
            lines = step(band, 0.012, 0.004)
            n2 = noise(11.0, 2.0)
            band2 = op("ABSOLUTE", op("SUBTRACT", n2.outputs["Fac"], 0.5), 0.0)
            fine = mul(step(band2, 0.008, 0.003), 0.7)
            fac = mul(op("MAXIMUM", lines, fine), step(Z, 1.0, 1.25))
        elif kind == "scales":
            # overlapping iron plates over the barrel and neck
            v = vor(13.0, "F1", P)
            plate = step(v.outputs["Distance"], 0.42, 0.3)
            edge = step(v.outputs["Distance"], 0.36, 0.42)
            fac = mul(op("MAXIMUM", mul(plate, 0.55), edge), step(Z, 0.95, 1.15))
        elif kind == "none":
            fac = mul(X, 0.0)
        else:  # sooty: darker along the topline
            n = noise(6.0)
            fac = mul(step(op("ADD", Z, mul(n.outputs["Fac"], 0.25)), 1.4, 1.85), 0.85)
        L(fac, em.inputs["Color"])
        tex = N("ShaderNodeTexImage"); tex.image = img; nt.nodes.active = tex
        for o in coats:
            o.data.materials.clear(); o.data.materials.append(m)
        bpy.ops.object.select_all(action="DESELECT")
        for o in coats: o.select_set(True)
        bpy.context.view_layer.objects.active = coats[0]
        bpy.ops.object.bake(type="EMIT", margin=6, use_clear=True)
        a = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
        mask = a[:, 0].copy()
        a[:, 0:3] = 1.0; a[:, 3] = mask
        img.pixels[:] = a.ravel()
        img.filepath_raw = base + "_" + kind + ".png"; img.file_format = "PNG"; img.save()
        files[kind] = img
        print("BAKED", kind, "coverage %.3f" % float(mask.mean()))
        if kind in METAL:
            mi = bpy.data.images.new("pat_" + kind + "M", PATTERN_RES, PATTERN_RES, alpha=False)
            mi.colorspace_settings.name = "Non-Color"
            b_ = np.ones((mask.size, 4), dtype=np.float32); b_[:, 0] = b_[:, 1] = b_[:, 2] = np.clip(mask * 1.2, 0, 1)
            mi.pixels[:] = b_.ravel()
            mi.filepath_raw = base + "_" + kind + "M.png"; mi.file_format = "PNG"; mi.save()
            files[kind + "M"] = mi
    # coat texture for every horse: hair running nose to tail on the body and down the legs,
    # muscle shape underneath, and a satin sheen (normal + roughness maps)
    for kind in ("furN", "furR"):
        img = bpy.data.images.new("pat_" + kind, PATTERN_RES, PATTERN_RES, alpha=False)
        img.colorspace_settings.name = "Non-Color"
        m = bpy.data.materials.new("bake_" + kind); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear(); N, L = nt.nodes.new, nt.links.new
        out = N("ShaderNodeOutputMaterial")
        geo = N("ShaderNodeNewGeometry")
        sep = N("ShaderNodeSeparateXYZ"); L(geo.outputs["Position"], sep.inputs[0])
        def strands(sx, sy, sz):
            mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (sx, sy, sz)
            L(geo.outputs["Position"], mp.inputs["Vector"])
            n = N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 1.0; n.inputs["Detail"].default_value = 4.0
            L(mp.outputs["Vector"], n.inputs["Vector"]); return n.outputs["Fac"]
        body_h, leg_h = strands(4, 48, 48), strands(48, 48, 4)
        up = N("ShaderNodeMapRange"); up.inputs["From Min"].default_value, up.inputs["From Max"].default_value = 0.9, 1.15
        L(sep.outputs["Z"], up.inputs["Value"])
        mix = N("ShaderNodeMix"); mix.data_type = "FLOAT"
        L(up.outputs["Result"], mix.inputs["Factor"]); L(leg_h, mix.inputs["A"]); L(body_h, mix.inputs["B"])
        hair = mix.outputs["Result"]
        if kind == "furN":
            musc = N("ShaderNodeTexNoise"); musc.inputs["Scale"].default_value = 2.5; musc.inputs["Detail"].default_value = 1.0
            L(geo.outputs["Position"], musc.inputs["Vector"])
            b1 = N("ShaderNodeBump"); b1.inputs["Strength"].default_value = 0.35; b1.inputs["Distance"].default_value = 0.1
            L(musc.outputs["Fac"], b1.inputs["Height"])
            b2 = N("ShaderNodeBump"); b2.inputs["Strength"].default_value = 0.7; b2.inputs["Distance"].default_value = 0.03
            L(hair, b2.inputs["Height"]); L(b1.outputs["Normal"], b2.inputs["Normal"])
            bs = N("ShaderNodeBsdfDiffuse"); L(b2.outputs["Normal"], bs.inputs["Normal"]); L(bs.outputs[0], out.inputs["Surface"])
        else:
            r = N("ShaderNodeMapRange"); r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = 0.42, 0.7
            L(hair, r.inputs["Value"])
            em = N("ShaderNodeEmission"); L(r.outputs["Result"], em.inputs["Color"]); L(em.outputs[0], out.inputs["Surface"])
        tex = N("ShaderNodeTexImage"); tex.image = img; nt.nodes.active = tex
        for o in coats:
            o.data.materials.clear(); o.data.materials.append(m)
        bpy.ops.object.select_all(action="DESELECT")
        for o in coats: o.select_set(True)
        bpy.context.view_layer.objects.active = coats[0]
        if kind == "furN":
            bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", margin=6, use_clear=True)
        else:
            bpy.ops.object.bake(type="EMIT", margin=6, use_clear=True)
        img.filepath_raw = base + "_" + kind + ".png"; img.file_format = "PNG"; img.save()
        files[kind] = img
        print("BAKED", kind)
    for o, ms in zip(coats, keep):
        o.data.materials.clear()
        for mm in ms: o.data.materials.append(mm)
    # carrier quads: importing them uploads the textures alongside the meshes
    for i, kind in enumerate(files.keys()):
        me = bpy.data.meshes.new("Pat_" + kind)
        s = 0.02
        me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
        uv = me.uv_layers.new()
        for li, c in zip(range(4), ((0, 0), (1, 0), (1, 1), (0, 1))): uv.data[li].uv = c
        ob = bpy.data.objects.new("Pat_" + kind, me); bpy.context.collection.objects.link(ob)
        ob.location = (0.1 * i - 0.35, 0, 1.3)
        m = bpy.data.materials.new("pat_" + kind); m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = files[kind]
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if kind in PATTERNS:
            m.node_tree.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        me.materials.append(m)

# ---- export for Roblox: one FBX per horse, meshes grouped by rig segment and colour role
EXPORT = next((a[7:] for a in argv if a.startswith("export=")), None)
if EXPORT:
    import sys
    key = next((a[4:] for a in argv if a.startswith("set=")), "Destrier")
    if key.startswith("hm"):
        B = dict(HORSEMEN[int(key[2:])][1])
        for k_ in ("halo", "nimbus", "motes"): B.pop(k_, None)   # the game draws these as light and particles
    elif key in SPECIAL:
        B = dict(SPECIAL[key])
    else:
        B = variant(key, face=None, socks=(), pattern=None, dapple=None, tack=False)
        ALLHAIR = True
    B["scale"] = 1.0      # the game sizes each horse itself
    for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
    root = build(B, (0, 0, 0), 0.0)
    rig = dict(RIG)
    bpy.context.view_layer.update()
    roles = {}
    def role(m):
        for nm, col in (("Coat", B["coat"]), ("Points", B["points"]), ("Mane", B["mane"]), ("Hoof", B["hoof"]), ("White", "#f1ece3"), ("Ink", "#120d0b")):
            if m.name.startswith("('%s'" % col): return nm
        if "#fbf7ef" in m.name: return "Glint"
        return "Trim%d" % roles.setdefault(m.name, len(roles) + 1)
    def segment(ob):
        n = ob.name.split(".")[0]
        if ob.get("seg"): return ob["seg"]
        if n[:3] in ("FL_", "FR_", "BL_", "BR_", "ML_", "MR_"):
            return n[:2] + ("Upper" if n.endswith("_Upper") or n == "Barring" else "Lower")
        if n in ("Feather", "Barring"):
            p = ob.matrix_world.translation if not ob.data.vertices else ob.matrix_world @ ob.data.vertices[0].co
            leg = ("F" if p.x > 0.3 else ("B" if p.x < -0.35 or "ML_Upper" not in bpy.data.objects else "M")) + ("L" if p.y > 0 else "R")
            return leg + ("Upper" if n == "Barring" else "Lower")
        if n.startswith(("Tail", "Braid")): return "Tail"
        if n.startswith(("Neck", "Head", "Nose", "Eye", "Glint", "Brow", "Ear", "Nostril", "Mouth", "Marking", "Mane", "Knot", "Plait",
                         "Forelock", "Socket", "Tooth", "Emblem", "Crest", "Halo", "Nimbus", "Ray", "Chanfron", "Horn", "BrowGem", "Blinker", "Antler", "Crinet", "Bridle", "Bit", "Rein")):
            return "Neck"
        return "Body"
    groups = {}
    for ob in [o for o in bpy.data.objects if o.type == "MESH"]:
        if ob.name.startswith("Mote"): bpy.data.objects.remove(ob); continue
        m = ob.data.materials[0] if ob.data.materials else None
        k = segment(ob) + "_" + (role(m) if m else "Coat")
        groups.setdefault(k, []).append(ob)
    info = []
    for k, obs in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs:
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
            for md in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=md.name)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
        if len(obs) > 1: bpy.ops.object.join()
        j = bpy.context.view_layer.objects.active
        j.name = k
        m = j.data.materials[0]
        if k.startswith("Pat_"): continue
        c = m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value
        e = m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value
        info.append('%s=%.3f,%.3f,%.3f,%.2f,%s' % (k, c[0], c[1], c[2], e, MATKIND.get(m.name, '')))
    for o in list(bpy.data.objects):
        if o.type != "MESH": bpy.data.objects.remove(o)
    # the rig, in the game's own frame: studs, Y up, head toward -Z, hooves on y = 0
    S_ = 2.6
    def studs(p): return (-p.y * S_, p.z * S_, -p.x * S_ + 0.05)
    lines = []
    for sname, (par, piv) in sorted(rig.items()):
        lines.append("J %s %s %.4f %.4f %.4f" % ((sname, par) + studs(piv)))
    bpy.context.view_layer.update()
    for o in bpy.data.objects:
        cs = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = Vector((min(c.x for c in cs), min(c.y for c in cs), min(c.z for c in cs)))
        hi = Vector((max(c.x for c in cs), max(c.y for c in cs), max(c.z for c in cs)))
        c_ = studs((lo + hi) / 2); e_ = (hi - lo) * S_
        lines.append("M %s %.4f %.4f %.4f %.4f %.4f %.4f" % ((o.name,) + c_ + (e_.y, e_.z, e_.x)))
    open(EXPORT[:-4] + ".rig.txt", "w").write("\n".join(lines))
    if key in BODY_KINDS and "nopat" not in argv:
        bake_masks([o for o in bpy.data.objects if o.name.endswith(("_Coat", "_Points"))], EXPORT[:-4], kinds=BODY_KINDS[key])
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.fbx(filepath=EXPORT, path_mode="COPY", embed_textures=True, use_selection=True, apply_unit_scale=True, global_scale=2.6,
                             axis_forward="-Z", axis_up="Y", use_mesh_modifiers=True, mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False)
    open(EXPORT[:-4] + ".txt", "w").write("\n".join(sorted(info)))
    print("EXPORTED", EXPORT, len(groups), "meshes")
    sys.exit(0)

# studio set: seamless backdrop, warm key, cool rim, soft fill
bm = bmesh.new()
prof = [(-60, -20, 0), (60, -20, 0)]
verts = []
for k in range(13):
    a = math.radians(90 * k / 12)
    yy = 8 + 6 * math.sin(a)
    zz = 6 - 6 * math.cos(a)
    verts.append((yy, zz))
pts = [(-30, 0)] + verts + [(14, 30)]
pts = [(-30, 0)] + [(v[0], v[1]) for v in verts] + [(14, 30)]
rows = []
for yy, zz in pts:
    rows.append([bm.verts.new((x, yy, zz)) for x in (-60, 60)])
for a, b in zip(rows, rows[1:]):
    bm.faces.new((a[0], a[1], b[1], b[0]))
me = bpy.data.meshes.new("Backdrop"); bm.to_mesh(me); bm.free()
for p in me.polygons: p.use_smooth = True
bd_ob = bpy.data.objects.new("Backdrop", me); bpy.context.collection.objects.link(bd_ob)
bd_ob.data.materials.append(mat("#3b3531" if ITILE is not None else "#d9d1c3", 0.95))

def area(loc, energy, size, color=(1, 1, 1), target=(0, 0, 1)):
    bpy.ops.object.light_add(type="AREA", location=loc)
    l = bpy.context.object
    l.data.energy, l.data.size, l.data.color = energy, size, color
    l.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
area((-6, -8, 9), 2600, 7, (1, 0.95, 0.88))
area((7, 6, 5), 1400, 5, (0.8, 0.88, 1.0))
area((4, -10, 2), 500, 10, (1, 1, 1))
w = bpy.data.worlds.new("w"); scene.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (*hexc("#e8e0d2"), 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.12 if ITILE is not None else 0.3

bpy.ops.object.camera_add()
cam = bpy.context.object
if len(order) == 1:
    cam.location = (0.3, -8.6, 1.6) if VIEW == "side" else (3.4, -8.2, 2.1)
    tgt = Vector((0.0, 0, 1.3))
    if TILE is not None:
        cam.location, tgt = Vector((2.3, -6.6, 2.3)), Vector((0.3, 0, 1.12))
        if HTILE is not None:
            cam.location, tgt = Vector((3.0, -8.6, 2.7)), Vector((0.35, 0, 1.5))
elif "sheet" in argv:
    cam.location = (0.7, -19.5, 7.0)
    tgt = Vector((0.7, 2.4, 0.8))
else:
    cam.location = (0, -16.5, 3.0)
    tgt = Vector((0, 0, 1.05))
cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 50
scene.camera = cam
if TILE is not None:
    bpy.ops.object.text_add()
    t = bpy.context.object
    t.data.body = SHEET[TILE][0]
    t.data.size = 0.042
    t.data.align_x = "CENTER"
    t.data.materials.append(mat("#e9dcc6", 0.6, emit=("#e9dcc6", 1.0)) if ITILE is not None else mat("#3b332c", 0.6, emit=("#3b332c", 0.0)))
    t.parent = cam
    t.location = (0, -0.39, -1.5)
    t.rotation_euler = (0, 0, 0)
scene.render.engine = "CYCLES"
scene.cycles.samples = 24 if QUICK else (96 if TILE is not None else 160)
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = (900, 760) if TILE is not None else ((1000, 500) if QUICK else (2400, 1200)) if "sheet" not in argv else ((1000, 640) if QUICK else (2400, 1536))
scene.view_settings.view_transform = "AgX"
looks = [i.identifier for i in bpy.types.ColorManagedViewSettings.bl_rna.properties["look"].enum_items]
for lk in ("AgX - Medium High Contrast", "AgX - Base Contrast"):
    if lk in looks:
        scene.view_settings.look = lk; break
if ITILE is not None:
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
scene.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("RENDERED", OUT)
