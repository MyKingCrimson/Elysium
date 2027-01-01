"""python3 check_files.py FILES   Reads every Hunt_*.fbx back as Studio would: no piece may face inward (Roblox draws only the outside)."""
import bpy, sys, numpy as np
from pathlib import Path
bad = 0
for p in sorted(Path(sys.argv[1]).glob("Hunt_*.fbx")):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=str(p)); o = next(o for o in bpy.data.objects if o.type == "MESH"); o.data.calc_loop_triangles()
    V = np.array([v.co[:] for v in o.data.vertices]); F = np.array([t.vertices[:] for t in o.data.loop_triangles]); k = np.arange(len(V))
    while True:
        q = k.copy(); m = k[F].min(1); [np.minimum.at(q, F[:, i], m) for i in range(3)]
        if (q == k).all(): break
        k = q
    v = V - V[k]; s = np.bincount(k[F[:, 0]], np.einsum("ij,ij->i", v[F[:, 0]], np.cross(v[F[:, 1]], v[F[:, 2]])), len(V)); a = np.bincount(k[F[:, 0]], np.linalg.norm(np.cross(v[F[:, 1]] - v[F[:, 0]], v[F[:, 2]] - v[F[:, 0]]), axis=1), len(V)); n = int((s < -1e-3 * a ** 1.5).sum()); bad += n; print(p.name, len(F), "triangles,", n, "pieces face inward")
# (a flat feather has no inside: what holds hardly any room for its area does not count)
sys.exit(bad > 0)
