#!/usr/bin/env python3
"""The moray that waits in the wrecks: one skinned skin, straight, mouth closed, 14 studs from tail (0, 0, 0) to snout (0, 0, -14).
  python3 moray.py OUT_DIR      writes Moray.fbx, Moray_Mid.fbx, Moray.json, Moray_Color.png, Moray_Normal.png, Moray_Roughness.png and moray.npz (for the film)
Joints as agreed with the animation thread: Root, Body1..Body11, Head, Jaw. Axes of the files as creature_kit.py writes them. Needs numpy and bpy."""
import json, math, sys
from pathlib import Path
import numpy as np
from PIL import Image
from kit import noise

LONG, HINGE = 14.0, 12.42
JOINTS = {"Root": (None, (0, 0, 0)), **{f"Body{i}": ("Root" if i == 1 else f"Body{i - 1}", (0, 0, -(.62 + 1.1 * (i - 1)))) for i in range(1, 12)}, "Head": ("Body11", (0, .06, -12.12)), "Jaw": ("Head", (0, -.13, -HINGE))}
S = [0, .5, 1.5, 3.5, 6, 8.5, 10.4, 11.5, 12.3, 12.9, 13.4, 13.75, 14.0]
HIGH = np.interp  # half heights and widths along the body
TOP = [.05, .20, .38, .56, .66, .70, .74, .80, .72, .55, .40, .28, .10]
LOW = [.05, .20, .38, .56, .66, .70, .76, .84, .66, .44, .30, .20, .07]
WIDE = [.02, .07, .16, .30, .42, .50, .56, .58, .50, .42, .35, .27, .10]
OUT = .80  # share of the picture's height the skin uses; above it lie mouth, tooth, eye and fin


def smooth(s, y):
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(S, y)(s)


def build(rings=62, sides=16, teeth=9):
    P, U, F, W = [], [], [], []; n = 0
    def add(p, u, f, jaw=0.0, head=None):
        nonlocal n
        P.append(np.asarray(p, float).reshape(-1, 3)); U.append(np.asarray(u, float).reshape(-1, 2)); F.append(np.asarray(f).reshape(-1, 3) + n); k = len(P[-1]); W.append(np.c_[np.broadcast_to(jaw, k), np.full(k, -1.0 if head is None else head)]); n += k
    def grid(p, u, jaw=0.0, head=None, flip=False):
        a, b = p.shape[0] - 1, p.shape[1] - 1; i = np.arange(a)[:, None] * (b + 1) + np.arange(b)[None]; i = i.ravel(); f = np.stack([i, i + 1, i + b + 1, i + 1, i + b + 2, i + b + 1], 1)
        add(p, u, f[:, ::-1] if flip else f, jaw, head)
    # neck and body to a little past the hinge
    s = np.r_[np.linspace(0, 1.4, 8)[:-1], np.linspace(1.4, HINGE + .06, rings - 7)]; a = np.linspace(0, 2 * math.pi, sides + 1); t, l, w = smooth(s, TOP), smooth(s, LOW), smooth(s, WIDE)
    ca, sa = np.cos(a), np.sin(a); y = np.where(ca >= 0, ca * t[:, None], ca * l[:, None]); x = np.sign(sa) * np.abs(sa) ** .86 * w[:, None]
    gill = np.exp(-((s[:, None] - 11.35) / .11) ** 2) * np.exp(-((np.abs(np.abs(a - math.pi) - 1.45)) / .28) ** 2); x = x * (1 - .10 * gill)
    grid(np.stack([x, y, np.repeat(-s[:, None], sides + 1, 1)], 2), np.stack(np.broadcast_arrays(a[None] / (2 * math.pi), s[:, None] / LONG * OUT), 2), flip=True)
    # skull above the mouth: from corner over the crown to corner
    m = np.linspace(HINGE - .10, LONG, 15); b = np.linspace(-1, 1, sides + 1); t, w = smooth(m, TOP), smooth(m, WIDE); ang = b * (math.pi / 2 + .10)
    brow = .055 * np.exp(-((m[:, None] - 13.12) / .16) ** 2) * np.exp(-((np.abs(ang) - .78) / .26) ** 2); lip = .045 * np.exp(-((np.abs(ang) - 1.5) / .16) ** 2)
    base = -.13 - .10 * (m - HINGE) / (LONG - HINGE) + .05 * np.sin((m - HINGE) / (LONG - HINGE) * math.pi)  # the mouth runs down and curls: a sour smile
    join = np.clip((m - m[0]) / .75, 0, 1)[:, None]; join = join * join * (3 - 2 * join); base = base * join[:, 0]; lip, brow = lip * join, brow * join  # begins exactly as the neck ends: no step, the pattern runs on
    yy = base[:, None] + np.cos(ang)[None] * (t - base)[:, None] * (1 + brow); xx = np.sign(np.sin(ang))[None] * np.abs(np.sin(ang))[None] ** (.86 + .14 * join) * (w[:, None] * (1 + lip) + brow)
    zz = np.repeat(-m[:, None], sides + 1, 1); zz[-1] += .05 * np.cos(ang); up = np.stack([xx, yy, zz], 2); av = ang % (2 * math.pi)
    uv = np.stack(np.broadcast_arrays(ang[None] / (2 * math.pi) + .5, m[:, None] / LONG * OUT), 2); uv[..., 0] = (uv[..., 0] - .5) % 1  # crown at 0/1 as on the body
    half = sides // 2; left, right = uv.copy(), uv.copy(); left[..., 0] = np.where(ang <= 1e-9, ang / (2 * math.pi) + 1, ang / (2 * math.pi)); right[..., 0] = ang / (2 * math.pi)
    grid(up[:, :half + 1], left[:, :half + 1], head=1); grid(up[:, half:], right[:, half:], head=1)
    f = np.arange(sides - 1); c = up[-1]; add(np.r_[c, c.mean(0)[None] + [0, 0, -.03]], np.r_[left[-1], [[.02, OUT]]], np.stack([np.full(sides, sides + 1), np.arange(sides) + 1, np.arange(sides)], 1), head=1)
    pal = np.linspace(-1, 1, 7); R = up[:, [0]] * (1 - pal[None, :, None]) / 2 + up[:, [-1]] * (1 + pal[None, :, None]) / 2; R[..., 1] += .15 * (1 - pal ** 2) * np.sin(np.linspace(.35, 2.6, 15))[:, None]; R[..., 0] *= .97
    grid(R, np.stack(np.broadcast_arrays(.02 + .20 * (pal + 1) / 2, OUT + .03 + .14 * np.linspace(0, 1, 15)[:, None]), 2), head=1, flip=True)
    # lower jaw, a little narrower, starting inside the throat
    m2 = np.linspace(HINGE - .30, LONG - .10, 14); l, w = smooth(m2, LOW), smooth(m2, WIDE) * .955; k2 = np.clip((m2 - HINGE) / (LONG - HINGE), 0, 1); base2 = -.145 - .10 * k2 + .05 * np.sin(k2 * math.pi); sh = np.where(m2 < HINGE, .93, 1)
    yy = base2[:, None] - np.cos(ang)[None] * (l + base2)[:, None].clip(.05) * sh[:, None]; xx = np.sin(ang)[None] * w[:, None] * sh[:, None]; lo = np.stack([xx, yy, np.repeat(-m2[:, None], sides + 1, 1)], 2)
    grid(lo, np.stack(np.broadcast_arrays(.5 - ang[None] / (2 * math.pi), m2[:, None] / LONG * OUT), 2), jaw=1.0, head=1, flip=True)
    c = lo[-1]; add(np.r_[c, c.mean(0)[None] + [0, 0, -.03]], np.r_[np.c_[.5 - ang / (2 * math.pi), np.full(sides + 1, OUT * .98)], [[.5, OUT * .99]]], np.stack([np.full(sides, sides + 1), np.arange(sides), np.arange(sides) + 1], 1), 1.0, 1)
    R = lo[:, [0]] * (1 - pal[None, :, None]) / 2 + lo[:, [-1]] * (1 + pal[None, :, None]) / 2; R[..., 1] -= .13 * (1 - pal ** 2) * np.sin(np.linspace(.2, 2.7, 14))[:, None]; R[..., 0] *= .97
    grid(R, np.stack(np.broadcast_arrays(.02 + .20 * (pal + 1) / 2, OUT + .03 + .14 * np.linspace(0, 1, 14)[:, None]), 2), 1.0, 1)
    # teeth: long in front, leaning back
    for jaw, edge in ((0, up), (1.0, lo)):
        z0 = -edge[:, 0, 2]; pick = np.linspace(HINGE + .42, LONG - (.10 if jaw else .06), teeth)
        for q, zt in enumerate(pick):
            for side in (0, -1):
                e = np.array([np.interp(zt, z0, edge[:, side, i]) for i in range(3)]); e[0] *= .90; h = (.10 + .13 * (q / teeth) ** 1.5) * (1.12 if q % 3 == 1 else .85); d = -1 if not jaw else 1; r = .030 + .012 * q / teeth
                tip = e + [-np.sign(e[0]) * .015, d * h, h * .32]; ring = [e + [r * math.cos(v), -d * .03, r * 1.3 * math.sin(v)] for v in (0, 2.1, 4.2)]
                add(np.array(ring + [tip]), [[.30, .9], [.32, .9], [.31, .9], [.31, .95]], [[0, 1, 3], [1, 2, 3], [2, 0, 3]], jaw, 1)
    # eyes: a pale ring with a small dark middle
    for sd in (1, -1):
        g, h = np.meshgrid(np.linspace(0, 1, 4), np.linspace(0, 2 * math.pi, 11), indexing="ij"); r = .092 * np.sin(g * math.pi / 2); sx = float(smooth(13.12, WIDE)); o = np.array([sd * (sx * .72), float(smooth(13.12, TOP)) * .72, -13.12]); nrm = np.array([sd * .80, .52, -.30]); nrm /= np.linalg.norm(nrm); e1 = np.cross(nrm, [0, 1, 0]); e1 /= np.linalg.norm(e1); e2 = np.cross(nrm, e1)
        p = o + (r * np.cos(h))[..., None] * e1 + (r * np.sin(h))[..., None] * e2 + (.075 * np.cos(g * math.pi / 2))[..., None] * nrm; grid(p, np.stack([.45 + .045 * g * np.cos(h), OUT + .10 + .045 * g * np.sin(h)], 2), head=1, flip=False)
    # one fin from behind the head round the tail
    s = np.linspace(.0, 11.1, 34); h = .36 * np.sin(np.clip((11.3 - s) / 2.4, 0, 1) * math.pi / 2) * (1 + .10 * np.sin(s * 5.1)) * np.interp(s, [0, 1.2, 4], [.75, 1, 1]); y0 = smooth(s, TOP)
    grid(np.stack([np.stack([s * 0, y0 - .06, -s], 1), np.stack([.02 * np.sin(s * 3), y0 + h * .6, -s + .10], 1), np.stack([.04 * np.sin(s * 3), y0 + h, -s + .24], 1)], 1), np.stack(np.broadcast_arrays(np.array([.56, .60, .64])[None], OUT + .03 + .14 * (s / 11.1)[:, None]), 2), flip=True)
    s = np.linspace(.0, 5.2, 14); h = .09 * np.sin(np.clip((5.4 - s) / 2, 0, 1) * math.pi / 2); y0 = -smooth(s, LOW)
    grid(np.stack([np.stack([s * 0, y0 + .06, -s], 1), np.stack([s * 0, y0 - h, -s + .2], 1)], 1), np.stack(np.broadcast_arrays(np.array([.56, .64])[None], OUT + .03 + .14 * (s / 5.2)[:, None]), 2))
    P, U, F, W = map(np.concatenate, (P, U, F, W)); T = P[F]; ok = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) > 1e-7; return P, U, F[ok], W


def weights(P, W):
    """Blended over about one joint length; the skull is stiff, the jaw its own."""
    names = list(JOINTS); at = np.array([-JOINTS[k][1][2] for k in names[1:13]]); s = -P[:, 2]; out = np.zeros((len(P), len(names)))
    for i in range(len(P)):
        if W[i, 0] > 0: out[i, names.index("Jaw")] = 1; continue
        if W[i, 1] > 0: out[i, names.index("Head")] = 1; continue
        # joint k carries at[k]..at[k + 1]; the blend is centred on the joint itself
        k = np.clip((s[i] - (at - .55)) / 1.1, 0, 1); k = k * k * (3 - 2 * k); k[0] = 1; k[11] = np.clip((s[i] - 11.75) / .5, 0, 1); own = k - np.r_[k[1:], 0]; out[i, 1:13] = np.clip(own, 0, 1)
    return names, out / out.sum(1, keepdims=True)


def paint(size=1024):
    """Dark olive skin under cream mottling that breaks up towards a pale belly; no seam, since it is painted round the body."""
    v, u = np.mgrid[0:size, 0:size] / size; v = 1 - v; a = u * 2 * math.pi; s = v / OUT * LONG; Q = np.stack([np.cos(a) * 1.1, np.sin(a) * 1.1, s], 2).reshape(-1, 3)
    big = noise(Q, .46, 2).reshape(size, size); fine = noise(Q + 9, .16, 2).reshape(size, size); wash = noise(Q * [1, 1, .25] + 4, .5, 2).reshape(size, size); side = -np.cos(a)  # 1 at the belly
    st = lambda x, lo, hi: np.clip((x - lo) / (hi - lo), 0, 1); mix = lambda A, B, k: A * (1 - k[..., None]) + np.asarray(B, float) * k[..., None]
    C = np.ones((size, size, 3)) * (98, 101, 68); C = mix(C, (72, 74, 54), st(wash, -.1, .35) * .8); spots = st(big + .30 * fine + .22 * side, .12, .19); C = mix(C, (176, 160, 104), spots * .92); C = mix(C, (118, 106, 66), spots * st(fine, .0, .3) * .7)
    C = mix(C, (196, 182, 142), st(side + .25 * big, .55, .95) * .8); C = mix(C, (52, 48, 38), .75 * np.exp(-((s - 11.35) / .05) ** 2) * np.exp(-((np.abs(np.abs(a - math.pi) - 1.45)) / .20) ** 2)); C = mix(C, (84, 78, 56), st(s, 13.0, 14.0) * .4)
    lines = np.exp(-(noise(Q * [1, 1, .5] + 20, .8, 2).reshape(size, size) / .025) ** 2); C *= (1 - .10 * lines[..., None]); relief = spots * .5 + fine * .35 - lines * .5; rough = 205 - 50 * spots
    t = v > OUT; C[t] = (52, 48, 40); m = t & (u < .25); C[m] = (112, 82, 98); C[m] *= (.62 + .5 * np.clip((v[m] - OUT) / .17, 0, 1))[:, None]; m = t & (u > .27) & (u < .36); C[m] = (222, 214, 190)
    d = np.hypot((u - .45), v - OUT - .10); m = t & (d < .06); C[m] = (196, 200, 160); C[m & (d > .038)] = (70, 68, 48); C[m & (d < .017)] = (14, 15, 16); rough = np.where(m, 60, rough)
    m = t & (u > .54) & (u < .67); ray = .5 + .5 * np.sin(v * 900); C[m] = (np.array((66, 62, 44)) + np.outer(ray[m], (26, 24, 14))) * (1 + .9 * np.clip((u[m] - .615) / .025, 0, 1))[:, None]; relief = np.where(t, ray * .3 * m, relief)
    gy, gx = np.gradient(relief); nx, ny = -gx * 5, gy * 5; l = np.sqrt(nx ** 2 + ny ** 2 + 1); N = np.stack([nx / l, ny / l, 1 / l], 2) * 127.5 + 127.5
    return C, N, rough


def write(out):
    import bpy
    out = Path(out); out.mkdir(parents=True, exist_ok=True); C, N, R = paint(); q = lambda x: Image.fromarray(np.clip(x, 0, 255).astype(np.uint8)); q(C).save(out / "Moray_Color.png"); q(N).save(out / "Moray_Normal.png"); q(R).save(out / "Moray_Roughness.png")
    turn = lambda p: (-p[0], p[2], p[1]); meshes = {}
    for stem, cut in (("Moray", {}), ("Moray_Mid", dict(rings=34, sides=8, teeth=5))):
        P, U, F, W = build(**cut); names, w = weights(P, W)
        if stem == "Moray": np.savez(out / "moray.npz", P=P, U=U, F=F, w=w, names=names); P0, w0 = P, w
        bpy.ops.wm.read_factory_settings(use_empty=True); me = bpy.data.meshes.new(stem); me.from_pydata([turn(p) for p in P], [], F.tolist()); me.update()  # a turn with a mirror in it twice: the faces keep their side
        uv = me.uv_layers.new(name="UV"); uv.data.foreach_set("uv", U[F].reshape(-1).astype(np.float32)); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); ob = bpy.data.objects.new(stem, me); bpy.context.collection.objects.link(ob)
        mat = bpy.data.materials.new(stem); mat.use_nodes = True; bs = mat.node_tree.nodes["Principled BSDF"]
        for f, slot in (("Color", "Base Color"), ("Roughness", "Roughness")): t = mat.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(str(out / f"Moray_{f}.png")); mat.node_tree.links.new(t.outputs[0], bs.inputs[slot])
        me.materials.append(mat); arm = bpy.data.armatures.new(stem + "Rig"); rig = bpy.data.objects.new(stem + "Rig", arm); bpy.context.collection.objects.link(rig); bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT"); made = {}
        for k, (par, at) in JOINTS.items(): b = arm.edit_bones.new(k); b.head = turn(at); b.tail = (b.head[0], b.head[1], b.head[2] + .5); b.roll = 0; b.parent = made.get(par); made[k] = b
        bpy.ops.object.mode_set(mode="OBJECT")
        for j, k in enumerate(names):
            g = ob.vertex_groups.new(name=k)
            for i in np.flatnonzero(w[:, j] > .004): g.add([int(i)], float(w[i, j]), "REPLACE")
        ob.parent = rig; ob.modifiers.new("Skin", "ARMATURE").object = rig; bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); rig.select_set(True)
        bpy.ops.export_scene.fbx(filepath=str(out / f"{stem}.fbx"), use_selection=True, object_types={"MESH", "ARMATURE"}, mesh_smooth_type="FACE", bake_space_transform=True, add_leaf_bones=False, path_mode="COPY", embed_textures=True, global_scale=.01)
        lo, hi = P.min(0), P.max(0); meshes[stem] = {"mesh": stem, "size": (hi - lo).round(4).tolist(), "centre": ((hi + lo) / 2).round(4).tolist(), "triangles": len(F), "bones": len(names)}
    parts = {k: {"parent": par, "pivot": list(at), "centre": ((P0 * w0[:, [j]]).sum(0) / w0[:, j].sum()).round(4).tolist() if w0[:, j].sum() else list(at)} for j, (k, (par, at)) in enumerate(JOINTS.items())}
    (out / "Moray.json").write_text(json.dumps({"about": "Studs, Roblox axes: snout towards -Z, up +Y, origin under the tail's end. pivot = joint, centre = middle of the skin a joint carries. Straight, mouth closed.", "meshes": meshes, "parts": parts}, indent=1)); print(meshes, "most joints at a corner:", int((w0 > .004).sum(1).max()))


if __name__ == "__main__":
    write(sys.argv[1])
