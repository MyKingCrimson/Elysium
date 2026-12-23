"""python3 dress.py SET.blend OUT.json : a dressed preview body as film.cjs wears it ("wear": [...]) and run.py measures it (env ARMOUR=OUT.json).
SET.blend is a figure of the armour preview tool look.py, saved before it is posed: every mesh marked "worn", with its "part" and side "s".
OUT = [{ limb, p, n, uv, maps, tint }], points in the limb's own space in studs, in Studio's axes. Needs Blender's Python module (bpy)."""
import base64, json, sys, tempfile, os
import bpy, numpy as np
blend, out = sys.argv[1:3]
bpy.ops.wm.open_mainfile(filepath=blend)
PLACE = {"Head": (0, 5.3), "UpperTorso": (0, 3.9), "LowerTorso": (0, 2.9), "UpperArm": (1.5, 4.1), "LowerArm": (1.5, 2.97), "Hand": (1.5, 2.3),
         "UpperLeg": (0.5, 2.1), "LowerLeg": (0.5, 0.9), "Foot": (0.5, 0.15)}
FRONT = 300  # look.py builds its figure this far down the y axis
studio = lambda q: np.stack([-q[:, 0], q[:, 2], q[:, 1]], 1)


def picture(image):
    with tempfile.TemporaryDirectory() as d:
        copy = image.copy(); path = os.path.join(d, "a.png")
        if max(copy.size) > 512: copy.scale(*[int(k * 512 / max(copy.size)) for k in copy.size])
        copy.file_format = "PNG"; copy.filepath_raw = path; copy.save()
        return "data:image/png;base64," + base64.b64encode(open(path, "rb").read()).decode()


def look(mat):
    """The maps and plain values behind a Principled material."""
    nodes = mat.node_tree.nodes; bsdf = nodes["Principled BSDF"]; made = {"tint": [1, 1, 1], "maps": {}}
    def back(socket, name):
        for link in socket.links:
            node = link.from_node
            if node.type == "TEX_IMAGE": made["maps"][name] = picture(node.image)
            elif node.type == "MIX":  # a tint over a map, or a drawn face over skin
                plain = [s for s in node.inputs if s.enabled and s.type == "RGBA" and not s.links]
                if plain: made["tint"] = list(plain[0].default_value)[:3]
                if node.blend_type == "MIX": made["over"] = True
                for s in node.inputs:
                    if s.enabled and s.type == "RGBA": back(s, name)
            elif node.type == "NORMAL_MAP": back(node.inputs["Color"], name)
            elif node.type in ("VERTEX_COLOR", "VECT_MATH"):
                made["painted"] = True
                if node.type == "VECT_MATH": made["tint"] = list(node.inputs[1].default_value)[:3]
    for socket, name in (("Base Color", "color"), ("Roughness", "rough"), ("Metallic", "metal"), ("Normal", "normal")): back(bsdf.inputs[socket], name)
    if not bsdf.inputs["Base Color"].links: made["tint"] = list(bsdf.inputs["Base Color"].default_value)[:3]
    made["rough"] = bsdf.inputs["Roughness"].default_value
    return made


looks, pieces = {}, []
graph = bpy.context.evaluated_depsgraph_get()
for obj in bpy.context.scene.objects:
    if obj.type != "MESH" or "worn" not in obj: continue
    part, side = obj.get("part", "Head"), obj.get("s", 1)
    x, z = PLACE[part]
    mesh = obj.evaluated_get(graph).to_mesh(); mesh.calc_loop_triangles()
    turn = np.array(obj.matrix_world); flip = np.linalg.det(turn[:3, :3]) < 0
    points = np.empty(len(mesh.vertices) * 3); mesh.vertices.foreach_get("co", points); points = points.reshape(-1, 3)
    points = points @ turn[:3, :3].T + turn[:3, 3] - np.array([x * side, FRONT, z])
    loops = np.array([t.loops for t in mesh.loop_triangles])
    if flip: loops = loops[:, ::-1]
    loops = loops.reshape(-1)
    corner = np.array([mesh.loops[i].vertex_index for i in loops])
    normals = np.array([mesh.corner_normals[i].vector for i in loops]) @ np.linalg.inv(turn[:3, :3]); normals /= np.linalg.norm(normals, axis=1, keepdims=True) + 1e-9
    uv = np.array([mesh.uv_layers.active.data[i].uv for i in loops]) if mesh.uv_layers.active else np.zeros((len(loops), 2))
    mat = obj.data.materials[0]
    if mat.name not in looks: looks[mat.name] = look(mat)
    piece = {"limb": part if part in ("Head", "UpperTorso", "LowerTorso") else ("Left" if side > 0 else "Right") + part, "look": mat.name, "body": obj.name.startswith("Cube") or "part" not in obj,
             "p": studio(points[corner]).round(4).ravel().tolist(), "n": studio(normals).round(3).ravel().tolist(), "uv": uv.round(4).ravel().tolist()}
    if looks[mat.name].get("painted") and mesh.color_attributes:
        colours = mesh.color_attributes[0]; pick = loops if colours.domain == "CORNER" else corner
        piece["c"] = [round(float(k), 3) for i in pick for k in colours.data[i].color[:3]]
    pieces.append(piece)
json.dump({"looks": looks, "pieces": pieces}, open(out, "w"))
print(out, len(pieces), "pieces", sum(len(p["p"]) for p in pieces) // 9, "triangles")
