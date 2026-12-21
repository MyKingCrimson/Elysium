"""Builds roblox/tools/grassaudit/grass_audit.lua: audit_body.lua with the current GrassSystem source
and the sites (settlements from roblox/map/src/MapData.lua, biome regions from GrassBiomes.lua)."""
import re, pathlib
root = pathlib.Path(__file__).resolve().parents[3]
src = (root / "roblox/src/shared/GrassSystem.lua").read_text()
lvl = 1
while ("]" + "=" * lvl + "]") in src: lvl += 1
eq = "=" * lvl
sites = []
md = (root / "roblox/map/src/MapData.lua").read_text()
for name, kind, x, z, size in re.findall(r'name = "([^"]*)", kind = "([a-z]*)"[^}]*?x = ([-0-9.]+), z = ([-0-9.]+), size = ([0-9.]+)', md):
    if kind in ("marker", "waterfall"): continue
    r = float(size) * 0.6
    sites.append((name, float(x), float(z), r, 600))
gb = (root / "roblox/src/shared/GrassBiomes.lua").read_text()
for x, z, r, s, note in re.findall(r'\{ x = ([-0-9]+), z = ([-0-9]+), r = ([0-9]+), set = "(\w+)".*?-- (.*)', gb):
    sites.append(("biome " + note.strip()[:16], float(x), float(z), float(r) * 0.8, 500))
tbl = "{\n" + "".join(f'\t{{ "{n}", {x}, {z}, {r}, {k} }},\n' for n, x, z, r, k in sites) + "}"
body = (root / "roblox/tools/grassaudit/audit_body.lua").read_text()
body = body.replace("GRASS_SOURCE", f"[{eq}[{src}]{eq}]", 1).replace("SITES_TABLE", tbl, 1)
out = root / "roblox/tools/grassaudit/grass_audit.lua"
out.write_text(body)
print(out, len(body), "bytes,", len(sites), "sites")
