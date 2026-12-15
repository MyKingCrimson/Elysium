"""Fog zones for the remade world, as data: writes roblox/src/shared/FogZoneData.lua.

Usage: python3 roblox/tools/fog_zone_plan.py <heightplan.json from the map remake>
River courses and water levels come from heightplan.json (world studs). Other features
(basins, biomes in biomes.json, Kairos, the Neck) are the map remake's own, in OLD map
coordinates (heightplan.js); the built world is that times S = 0.8 in X and Z, heights unchanged. River zones are boxes along each river, cut every ~600 studs, from 40 studs under
the water up to about half the gorge wall, so the valley floor fogs at dawn and the rim does not.
"""
import json, math, pathlib, sys
D = json.load(open(sys.argv[1]))
W, H = D['w'], D['h']; hs, rv = D['heights'], D['river']
X0, Z0, CELL, S = -24600, -18800, 100, 0.8
def at(arr, ox, oz):
    i = max(0, min(W-1, round((ox-X0)/CELL))); j = max(0, min(H-1, round((oz-Z0)/CELL)))
    return arr[j*W+i]
def ground(ox, oz): return at(hs, ox, oz)
def water(ox, oz):
    v = at(rv, ox, oz); return v if v > -900 else None
def stats(ox, oz, r):
    vals=[ground(ox+dx, oz+dz) for dx in range(-int(r), int(r)+1, 100) for dz in range(-int(r), int(r)+1, 100) if dx*dx+dz*dz<=r*r]
    vals.sort(); return vals[0], vals[len(vals)//2], vals[-1]
zones = []
def add(name, look, shape, ox, cy, oz, sx, sy, sz, rot=0, **a):
    zones.append(dict(name=name, look=look, shape=shape, x=round(ox*S), y=round(cy), z=round(oz*S), sx=round(sx), sy=round(sy), sz=round(sz), rot=round(rot), **a))
# gorge width (half, old studs) and wall height per river, from heightplan.js RIVERS;
# the courses and water levels themselves come from heightplan.json "rivers" (world studs)
GORGE = {"River of Wine": (330, 230), "Colum Falls River": (300, 200), "Hearthholm ravine": (190, 270),
         "Astorre meltwater": (260, 180), "Arrendell stream": (240, 120)}
BRANCH = (100, 60)  # side channels and leats: narrow, low banks
PIECE = 600  # studs of river per zone
for r in D["rivers"]:
    name = r["name"]
    w, wall = next((v for k, v in GORGE.items() if name.startswith(k)), BRANCH)
    pts = r["pts"]
    # walk the polyline, cutting a zone every PIECE studs
    run, start, n = 0.0, 0, 0
    for k in range(1, len(pts)):
        run += math.hypot(pts[k][0] - pts[k-1][0], pts[k][1] - pts[k-1][1])
        if run < PIECE and k < len(pts) - 1:
            continue
        seg = pts[start:k+1]
        (ax, az, _), (bx, bz, _) = seg[0], seg[-1]
        levels = [p[2] for p in seg]
        lo, hi = min(levels), max(levels)
        length = max(math.hypot(bx - ax, bz - az), 1)
        ang = math.degrees(math.atan2(-(bz - az), bx - ax))
        bot, top = lo - 40, hi + wall * 0.55
        n += 1
        add(f"{name} {n}", "River", "Block", (ax + bx) / 2 / S, (top + bot) / 2, (az + bz) / 2 / S,
            length + 120, top - bot, 2 * w * S + 160, ang, When="Dawn", FeatherIn=60)
        run, start = 0.0, k

# basins and lowland valleys (old coords, heightplan.js BASINS and the Vessina open valley)
for name, ox, oz, r, look, when, strength in [
    ("Arrendell jungle valley", 1944, 8054, 1700, "Jungle", "Always", 1),
    ("Vessina open valley", -7766, 2064, 1500, "River", "Dawn", 1)]:
    lo, med, hi = stats(ox, oz, r)
    add(name, look, "Ball", ox, med, oz, 2*r*S, 500, 2*r*S, When=when, Strength=strength, FeatherIn=round(r*S*0.35))  # a low, wide ellipsoid
# biomes (biomes.json, old coords): the Sunless Wastes under the ash roof, the Kairos marsh
lo, med, hi = stats(8200, 12200, 3000)
add("Sunless Wastes (ash roof)", "AshRoof", "Ball", 8200, med + 200, 12200, 2*4600*S, 1600, 2*4600*S, FeatherIn=500, FeatherOut=200)
lo, med, hi = stats(14942, 10027, 3000)
add("Kairos marsh", "Marsh", "Ball", 14942, max(med, 0), 10027, 2*3000*S, 500, 2*3000*S, When="Dawn", FeatherIn=300)
# the volcanic ash lands (the ground builder's ash rule: new x > 600, z < -8600)
lo, med, hi = stats(4000, -12500, 2500)
add("Volcanic ash lands", "Ashfall", "Block", 5600, med+300, -13300, 10000*S, 2200, 6000*S, FeatherIn=400)
# Kairos: a ring of fog round a clear city
lo, med, hi = stats(14942, 10027, 1100)
med = 150  # the obsidian shelf top (PLATEAUS)
add('Kairos fog wall', 'FogWall', 'Ball', 14942, med, 10027, 2*1500*S, 2*1500*S, 2*1500*S, FeatherIn=250, FeatherOut=300)
add('Kairos inside', 'Clear', 'Ball', 14942, med, 10027, 2*950*S, 2*950*S, 2*950*S, Priority=1, FeatherIn=150)
# high cloud on the Colum and the northern peaks (above 1,100 studs)
add('High cloud, northern range', 'HighCloud', 'Block', -2000, 1100+600, -14000, 26000*S, 1200, 9000*S, FeatherIn=250)
# The Neck (low land between seas)
lo, med, hi = stats(-1966, 16589, 900)
add('The Neck', 'Marsh', 'Ball', -1966, med, 16589, 1800*S, 400, 1800*S, When='Dawn', FeatherIn=200)
# Forests (world studs from the map thread: centre X, Z and radius). Teal "Forest" look all day,
# above the river zones (Priority 1) so a grove by the water keeps its own mist.
FORESTS = [("Pilot forest grove", -4700, 2250, 330)]
for name, wx, wz, r in FORESTS:
    lo, med, hi = stats(wx/S, wz/S, r/S)
    add(name, 'Forest', 'Ball', wx/S, med + 40, wz/S, 2*r, (hi - lo) + 160, 2*r, Strength=0.85, FeatherIn=90, Priority=1)

KEYS = ["name", "FogLook", "shape", "x", "y", "z", "sx", "sy", "sz", "rot", "When", "Strength", "FeatherIn", "FeatherOut", "Priority"]
def lua(v):
    return json.dumps(v) if isinstance(v, str) else repr(v)
lines = ["-- Fog zones of the remade world (generated by roblox/tools/fog_zone_plan.py; do not edit).",
         "-- Read by FogService. Positions are world studs (map remake, 0.8 layout scale); rot is degrees about Y.",
         "return {"]
for z in zones:
    z["FogLook"] = z.pop("look")
    lines.append("\t{ " + ", ".join(f"{k} = {lua(z[k])}" for k in KEYS if k in z) + " },")
lines.append("}")
out = pathlib.Path(__file__).resolve().parents[1] / "src/shared/FogZoneData.lua"
out.write_text("\n".join(lines) + "\n")
print(out, len(zones), "zones")
