"""python3 rest_pack.py OUT PICTURES   "To rest" as files for Studio, two people (f2, m3) in four stages: the shadow, its strip, the sleeper (flat, with soft edges in their pictures), and the person who still or again stands.
PICTURES: WHO_shadow.png, WHO_strip.png (the same outline, sharp), WHO_sleep.png and hair_WHO.png, the person's own picture (project files, amaria-corruption/to-rest/src/people). AMARIA_GAME as for pack.py, whose reading and writing this uses. Writes OUT/Amaria_Rest*.fbx and OUT/Rest_<stage>.json (build_body.py).
The sizes are those of AmariaRestMotion.Stages; STAGES here must say the same (test_rest.py compares them)."""
import json, math, os, pathlib, sys
OUT, PICS = sys.argv[1:3]; HERE = pathlib.Path(__file__).resolve().parent; sys.argv = ["pack.py", OUT]
src = (HERE / "pack.py").read_text(); old = "me.materials.append(m)\n"; assert src.count(old) == 1
exec(src.replace(old, "me.materials.append(m)\n    if picture and ALPHA: m.node_tree.links.new(x.outputs[1],m.node_tree.nodes['Principled BSDF'].inputs['Alpha'])\n")); ALPHA = False
STAGES = {1: (8.4, 6.2, None), 2: (8.2, 6.6, None), 3: (10, 7.2, (10.5, 5.2)), 4: (15.5, 9.4, (16.5, 6.2))}; LINKS = 11; FEET, HEAD = .9494, .122
back = lambda p: np.stack([-p[..., 0], p[..., 2], p[..., 1]], -1)   # Roblox's axes to Blender's
LIES = {"S": ((0, 1, 0), (1, 0, 0)), "Z": ((0, 0, 1), (-1, 0, 0)), "T": ((0, 0, -1), (1, 0, 0))}
lin = lambda c: tuple(int(round(float(x) * 255)) for x in srgb(np.array(c)))


def crop(a):
    ys, xs = np.nonzero(a[..., 3] > 6); return max(xs.min() - 6, 0), min(xs.max() + 7, a.shape[1]), max(ys.min() - 6, 0), min(ys.max() + 7, a.shape[0])


def card_picture(w, kind):
    """the picture with its thin dark wine lines; colours run on under the clear part, so that no pale hair stands round the edge"""
    a = np.asarray(Image.open(f"{PICS}/{w}_{kind}.png").convert("RGBA").resize((1540, 1540), Image.LANCZOS)).astype(float); H, W = a.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]; ink = kind != "sleep"; fq = 4.6 if ink else 8
    d = np.abs(((xx / W * .30 + (1 - yy / H)) * fq + .5) % 1 - .5); line = np.clip((.016 if ink else .03) * 1.5 - d, 0, .008)[..., None] / .008 * (.75 if ink else .2)
    if ink: rgb = np.ones((H, W, 3)) * lin((.008, .010, .016))
    else:
        from scipy import ndimage as nd
        ix = nd.distance_transform_edt(a[..., 3] < 225, return_distances=False, return_indices=True); rgb = a[..., :3][ix[0], ix[1]]; g = rgb.mean(2, keepdims=True); rgb = np.clip((g + (rgb - g) * .8) * 1.06, 0, 255)
    rgb = rgb * (1 - line) + np.array(lin((.075, .004, .012) if ink else (.10, .012, .020))) * line; x0, x1, y0, y1 = crop(a)
    Image.fromarray(np.dstack([rgb, a[..., 3]])[y0:y1, x0:x1].clip(0, 255).astype("u1")).resize((512, 1024), Image.LANCZOS).save(f"{OUT}/Amaria_Rest_{kind}_{w}.png"); return a[..., 3], (x0 / W, x1 / W, y0 / H, y1 / H)


def drawn(s, long, wide):
    """where on a sleeper of this length each part of the picture lies: legs and robe are drawn out as an evening shadow is, the head hardly, so that it stays a face"""
    natural = (FEET - HEAD) * wide; top, soft = .74, .05; slope = 1.18 * natural / long; low = (1 - slope * (1 - top)) / top   # lengths per length of the picture, the whole being 1
    f = lambda q: low * q + (slope - low) * (soft * np.log1p(np.exp((q - top) / soft)))
    return (f(s) - f(0.)) / (f(1.) - f(0.))


def card(alpha, box, prefix, long, wide, rows=40, cols=16):
    way, across = (np.array(v, float) for v in LIES[prefix]); full = wide * 7 / 5; x0, x1, y0, y1 = box; H, W = alpha.shape; P = []; UV = []; w = []; F = []
    for j in range(rows + 1):
        v = y0 + (y1 - y0) * j / rows; s = (FEET - v) / (FEET - HEAD); s = float(drawn(s, long, full)) if prefix == "Z" else s; k = min(max(s, 0), 1) * LINKS; i = min(int(k), LINKS - 1); f = k - i
        for c in range(cols + 1): u = x0 + (x1 - x0) * c / cols; P.append(np.array((0, .06, 0)) + way * s * long + across * (u - .5) * full); UV.append((c / cols, 1 - j / rows)); w.append({f"{prefix}{i}": 1 - f, f"{prefix}{i + 1}": f})
    for j in range(rows):
        for c in range(cols):
            q = alpha[int((y0 + (y1 - y0) * j / rows) * H):int((y0 + (y1 - y0) * (j + 1) / rows) * H) + 1, int((x0 + (x1 - x0) * c / cols) * W):int((x0 + (x1 - x0) * (c + 1) / cols) * W) + 1]
            if q.max() > 8: a = j * (cols + 1) + c; F += [a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2]
    P, UV, F = back(np.array(P)), np.array(UV), np.array(F); n = back(np.cross(across, way)); w = [{a: b for a, b in w[i].items() if b > 1e-3} for i in F]
    B = {f"{prefix}{i}": (None, back(np.array((0, .06, 0)) + way * long * i / LINKS)) for i in range(LINKS + 1)}; return dict(P=P[F], N=np.tile(n, (len(F), 1)), UV=UV[F], w=w), B


def robe(w, sit):
    """the night robe over their legs: hers closed and pleated, his an open coat with two tails; sit: spread over drawn-up knees"""
    her = w == "f2"; n, K = 44, 10; V = []; C = []; WT = []; F = []
    for j in range(K + 1):
        q = j / K; z = 2.95 - 2.5 * q; hw = 1.05 + (.42 if her else .38) * q ** .9; hd = .57 + (.42 if her else .30) * q ** .9
        for i in range(n):
            dl = 0 if her else .16 + .34 * q; a = -math.pi / 2 + dl + (2 * math.pi - 2 * dl) * i / (n if her else n - 1); c, s = math.cos(a), math.sin(a); e = .45 if q < .4 else .45 + .25 * (q - .4); pl = math.sin(a * (13 if her else 9) + .7 * math.sin(3 * a)); r = 1 + (.05 if her else .03) * q * pl
            x, y, zz = hw * math.copysign(abs(c) ** e, c) * r, hd * math.copysign(abs(s) ** e, s) * r, z + (.05 * math.sin(a * 6) if j == K else 0)
            if sit: x, y, zz = x, -(2.95 - zz) * .86 + .3, .62 - y * .72 * (1 if y < 0 else .8)
            V.append((x, y, zz)); C.append(.84 + .16 * pl * q - .10 * (1 - q)); leg = 0 if sit else .8 * min(1, q * 1.3); side = min(1, max(0, .5 + x / 1.3)); WT.append({k: u for k, u in (("Root", 1 - leg), ("LegR", leg * side), ("LegL", leg * (1 - side))) if u > 1e-3})
    for j in range(K):
        for i in range(n if her else n - 1): a, b, c, d = j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i; F += [a, d, b, b, d, c]
    V = np.array(V); F = np.array(F); t = V[F].reshape(-1, 3, 3); fn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); vn = np.zeros_like(V); np.add.at(vn, F, np.repeat(fn, 3, 0)); vn /= np.linalg.norm(vn, axis=1, keepdims=True) + 1e-9
    o = V - np.array((0, 0, 1.5)) * (not sit); out = (o[:, :2] * vn[:, :2]).sum() if not sit else vn[:, 2].sum(); vn *= 1 if out > 0 else -1
    dye = (.55, .485, .37) if her else (.084, .083, .126); return dict(P=V[F], N=vn[F], UV=np.zeros((len(F), 2)), w=[WT[i] for i in F], col=np.repeat(np.array(C)[F][:, None], 3, 1), dye=np.tile(dye, (len(F), 1)))


def turned(D, B, pose, drop):
    """the same body, bent for good: every bone keeps its turn in the mesh and rests upright again"""
    rot = lambda ax, d: (lambda c, s: np.array({"X": ((1, 0, 0), (0, c, -s), (0, s, c)), "Y": ((c, 0, s), (0, 1, 0), (-s, 0, c)), "Z": ((c, -s, 0), (s, c, 0), (0, 0, 1))}[ax]))(math.cos(math.radians(d)), math.sin(math.radians(d)))
    M = {}
    for n, (p, h) in B.items():
        R = np.eye(3)
        for ax, d in pose.get(n, []): R = R @ rot(ax, d)
        P0, R0 = M.get(p, (np.zeros(3), np.eye(3))); h0 = B[p][1] if p and p in B else np.zeros(3); M[n] = (P0 + R0 @ (h - h0), R0 @ R)
    P = np.zeros_like(D["P"]); N = np.zeros_like(D["N"])
    for i, ws in enumerate(D["w"]):
        for n, x in ws.items():
            if n not in M: P[i] += x * D["P"][i]; N[i] += x * D["N"][i]; continue
            a, R = M[n]; P[i] += x * (a + R @ (D["P"][i] - B[n][1])); N[i] += x * (R @ D["N"][i])
    down = np.array((0, 0, drop)); N /= np.linalg.norm(N, axis=1, keepdims=True); keep = ("Chest", "Head", "ArmR", "ArmL")
    w = [{} for _ in D["w"]]
    for i, ws in enumerate(D["w"]):
        for n, x in ws.items(): n = n if n in keep else "Root"; w[i][n] = w[i].get(n, 0) + x
    return dict(P=P - down, N=N, UV=D["UV"], w=w), {n: (B[n][0] if B[n][0] in keep else None, M[n][0] - down) for n in keep}


SIT = {"LegR": [("X", -88), ("Z", 6)], "LegL": [("X", -88), ("Z", -6)], "Chest": [("X", 9)], "Head": [("X", 14)], "ArmR": [("X", -16), ("Y", -5)], "ArmL": [("X", -16), ("Y", 5)]}
T = {s: {} for s in STAGES}; R = {s: {} for s in STAGES}
def put(stage, label, D, B, shape, detail, picture=None, ratio=1., **more): ROWS.clear(); write(label, D, B, shape, detail, picture, ratio, **more); R[stage].update(ROWS); return label
for w in ("f2", "m3"):
    B, parts = read("Folk", 1, w); im = Image.open(f"{PICS}/hair_{w}.png").convert("RGB"); hair = parts["hair"]; body = parts["body"]; B = {n: (None if p == "Root" else p, h) for n, (p, h) in B.items() if n != "Root"}
    rs, rt = robe(w, False), robe(w, True); H = {k: (sum((d[k] for d in (hair, rs, rt)), []) if k == "w" else np.concatenate([d[k] for d in (hair, rs, rt)])) for k in ("P", "N", "col", "dye", "w")}; im = strip(im, H); pic = f"Amaria_Rest_person_{w}.png"; im.save(f"{OUT}/{pic}"); n1, n2 = len(hair["P"]), len(rs["P"])
    hair["UV"], rs["UV"], rt["UV"] = H["UV"][:n1], H["UV"][n1:n1 + n2], H["UV"][n1 + n2:]; awake = f"Amaria_Rest1_Awake_{w}"; stands = glue(body, hair, rs); sits, SB = turned(glue(body, hair), B, SIT, 2.25)
    ALPHA = False; put(1, awake, stands, B, "Awake", "Near", pic); put(1, awake + "_Mid", stands, B, "Awake", "Mid", None, LIGHT, look=awake)
    sat = f"Amaria_Rest2_Sits_{w}"; both = glue(sits, rt); put(2, sat, both, SB, "Sits", "Near", None, look=awake); put(2, sat + "_Mid", both, SB, "Sits", "Mid", None, LIGHT, look=awake)
    for s in (2, 3, 4): put(s, f"Amaria_Rest{s}_Person_{w}", stands, B, "Person", "Near", None, look=awake) if s == 2 else None
    for s in (3, 4): R[s][f"Amaria_Rest2_Person_{w}"] = R[2][f"Amaria_Rest2_Person_{w}"]
    ALPHA = True; ash, abox = card_picture(w, "shadow"); asl, sbox = card_picture(w, "sleep"); asp, pbox = card_picture(w, "strip"); first, edge, sleeps = f"Amaria_Rest4_Shadow_{w}", f"Amaria_Rest4_Strip_{w}", f"Amaria_Rest4_Sleep_{w}"
    for s in (4, 3, 2, 1):
        long, wide, lies = STAGES[s]; a = f"Amaria_Rest{s}_Shadow_{w}"; D, CB = card(ash, abox, "S", long, wide); put(s, a, D, CB, "", "Near", f"Amaria_Rest_shadow_{w}.png" if s == 4 else None, card="ink", look=first); D, _ = card(ash, abox, "S", long, wide, 22, 8); put(s, a + "_Mid", D, CB, "", "Mid", None, card="ink", look=first)
        b = f"Amaria_Rest{s}_Strip_{w}"; D, CB = card(asp, pbox, "T", long, wide, 24, 8); put(s, b, D, CB, "Strip", "Near", f"Amaria_Rest_strip_{w}.png" if s == 4 else None, card="ink", look=edge); L = [a, a + "_Mid", b]
        if lies: c = f"Amaria_Rest{s}_Sleep_{w}"; D, CB = card(asl, sbox, "Z", *lies); put(s, c, D, CB, "Sleep", "Near", f"Amaria_Rest_sleep_{w}.png" if s == 4 else None, card="skin", look=sleeps); L += [c, f"Amaria_Rest2_Person_{w}"]
        L += [awake, awake + "_Mid"] if s == 1 else [sat, sat + "_Mid", f"Amaria_Rest2_Person_{w}"] if s == 2 else []; T[s][w] = dict(meshes=L, picture=pic)
for s in STAGES: json.dump(dict(meshes=R[s], people=T[s]), open(f"{OUT}/Rest_{s}.json", "w"), indent=1)
print(len({m for r in R.values() for m in r}), "meshes")
