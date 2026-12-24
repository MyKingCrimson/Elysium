#!/usr/bin/env python3
"""Builds the models of the dive sites and of what can be taken there. Needs numpy and Blender's bpy (for the shadows baked into the corners).
  python3 build.py OUT_DIR [site|Finds|Life|Beasts ...]      SHIP_MODELS = folder with jaeger.glb and whiteoak.glb"""
import sys, time
import finds, life, sites
from kit import join, lighter, save, shade, thin

out = sys.argv[1]; want = sys.argv[2:] or [*sites.SITES, "Finds", "Life", "Beasts"]
THIN = {"Gardens": ({"coral": .52, "stone": .60}, {"coral": .40, "stone": .36, "silt": .6, "glow": .5})}  # share of the triangles that stays, by material
for name in want:
    t = time.time()
    if name == "Finds":
        groups = {k: shade(list(f()), silted=.35, rays=26, reach=4) for k, f in finds.FINDS.items()}
    elif name == "Beasts":
        groups = {k: list(f()) for k, f in life.BEASTS.items()}
        for m in [m for v in groups.values() for m in v]: m.C = m.C * 1.6  # they wear no picture, so nothing gives back what save() divides by (a viewer that multiplies by 1.6 shows them too bright)
    elif name == "Life":
        groups = {k: list(f()) for k, f in life.LIFE.items()}
    else:
        groups = {k: v for k, v in sites.SITES[name]().items() if v}
        if name in sites.DENS: groups["Dens"] = [m for k, at in enumerate(sites.DENS[name]) for m in sites.den(*at, 40 + k)]
        flat = shade([m for v in groups.values() for m in v]); i = 0
        for k, v in groups.items():
            groups[k] = flat[i:i + len(v)]; i += len(v)
    if name in THIN:  # the full place, and a lighter one for weak devices (DiveScene takes <Site>_Low there)
        most, low = THIN[name]
        n = save(f"{out}/{name}_Low.glb", {k: [lighter(m, low.get(m.mat, 1)) if m.mat in low else m for m in v] for k, v in groups.items()}); print(name + "_Low", sum(n.values()), "triangles,", len(n), "meshes"); print("  ", n)
        groups = {k: [thin(m, most[m.mat]) if m.mat in most else m for m in join(v)] for k, v in groups.items()}
    n = save(f"{out}/{name}.glb", groups); print(name, sum(n.values()), "triangles,", len(n), "meshes, largest", max(n.values()), f"{time.time() - t:.0f}s"); print("  ", n)
    if name == "Gardens": print("   DiveSites.glow:", sites.gardens.glow)
