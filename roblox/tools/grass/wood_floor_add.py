"""Puts a wood's floor into a Blender scene whose origin is (ex, 0, ez), x right, -z forward, y up, like five.py:
    exec(open('.../plants/plants.py').read()); add_floor('.../plants', NAME, ex, ez, C['fill'])
Every plant shape is one mesh used again and again. Material: the mesh's own colours x the plant's colour; lit from both sides the same."""
import json as _j, bpy as _b
from mathutils import Matrix as _M, Vector as _V


def add_floor(folder, wood, ex, ez, fill, sink=.08, light=1.0):
    old = set(_b.data.objects); _b.ops.import_scene.gltf(filepath=f"{folder}/{wood}.glb"); K = {}
    m = _b.data.materials.new("floorplants"); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N, L = t.nodes.new, t.links.new
    def mul(a, b):
        q = N("ShaderNodeMix"); q.data_type = "RGBA"; q.blend_type = "MULTIPLY"; q.inputs[0].default_value = 1; L(a, q.inputs[6])
        if hasattr(b, "links"): L(b, q.inputs[7])
        else: q.inputs[7].default_value = (*b, 1)
        return q.outputs[2]
    at = N("ShaderNodeVertexColor"); at.layer_name = "Color"; oi = N("ShaderNodeObjectInfo"); c = mul(at.outputs[0], oi.outputs["Color"])
    ge = N("ShaderNodeNewGeometry"); s = N("ShaderNodeMath"); s.operation = "MULTIPLY_ADD"; s.inputs[1].default_value = -2; s.inputs[2].default_value = 1; L(ge.outputs["Backfacing"], s.inputs[0])
    vm = N("ShaderNodeVectorMath"); vm.operation = "SCALE"; L(ge.outputs["Normal"], vm.inputs[0]); L(s.outputs[0], vm.inputs["Scale"])  # seen from behind a leaf keeps its normal
    d = N("ShaderNodeBsdfDiffuse"); L(c, d.inputs[0]); L(vm.outputs[0], d.inputs["Normal"])
    e = N("ShaderNodeEmission"); L(mul(c, tuple(fill)), e.inputs[0]); a = N("ShaderNodeAddShader"); L(d.outputs[0], a.inputs[0]); L(e.outputs[0], a.inputs[1]); o = N("ShaderNodeOutputMaterial"); L(a.outputs[0], o.inputs[0])
    for ob in set(_b.data.objects) - old:
        if ob.type == "MESH": ob.data.transform(ob.matrix_world); ob.data.materials.clear(); ob.data.materials.append(m); ob.data.color_attributes[0].name = "Color"; K[ob.name.split(".")[0]] = ob.data
        _b.data.objects.remove(ob)
    lin = lambda v: v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4
    R = _j.load(open(f"{folder}/{wood}.json"))["plants"]
    for k, x, y, z, w, h, turn, r, g, b, sx, sz in R:
        ob = _b.data.objects.new("plant", K[k]); _b.context.scene.collection.objects.link(ob); ob.color = (*(lin(v) * light for v in (r, g, b)), 1)
        ob.matrix_world = _M.Translation((x - ex, -(z - ez), y - sink)) @ _V((0, 0, 1)).rotation_difference(_V((-sx, sz, 1)).normalized()).to_matrix().to_4x4() @ _M.Rotation(turn, 4, "Z") @ _M.Diagonal((w, w, h, 1))
    print("floor", wood, len(R)); return len(R)
