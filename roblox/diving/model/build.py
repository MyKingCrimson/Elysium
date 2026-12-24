#!/usr/bin/env python3
"""Builds the models of the dive sites and of what can be taken there. Needs numpy and Blender's bpy (for the shadows baked into the corners).
  python3 build.py OUT_DIR [site|Finds|Life ...]      SHIP_MODELS = folder with jaeger.glb and whiteoak.glb"""
import sys, time
import finds, life, sites
from kit import save, shade

out = sys.argv[1]; want = sys.argv[2:] or [*sites.SITES, "Finds", "Life"]
for name in want:
    t = time.time()
    if name == "Finds":
        groups = {k: shade(list(f()), silted=.35, rays=26, reach=4) for k, f in finds.FINDS.items()}
    elif name == "Life":
        groups = {k: list(f()) for k, f in life.LIFE.items()}
    else:
        groups = {k: v for k, v in sites.SITES[name]().items() if v}
        if name in sites.DENS: groups["Dens"] = [m for k, at in enumerate(sites.DENS[name]) for m in sites.den(*at, 40 + k)]
        flat = shade([m for v in groups.values() for m in v]); i = 0
        for k, v in groups.items():
            groups[k] = flat[i:i + len(v)]; i += len(v)
    n = save(f"{out}/{name}.glb", groups); print(name, sum(n.values()), "triangles,", len(n), "meshes, largest", max(n.values()), f"{time.time() - t:.0f}s"); print("  ", n)
    if name == "Gardens":  # for DiveSites.glow: the strongest lights, far enough from each other
        far = []
        for x, y, z, kind, wide in sorted(sites.gardens.spots, key=lambda q: -q[4]):
            if all((x - a) ** 2 + (z - b) ** 2 > 18 ** 2 for a, _, b, _ in far): far.append((round(x), round(y), round(z), kind))
        print("   glow:", far[:12])
