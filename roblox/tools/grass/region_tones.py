"""Mean blade colour per kind of ground in every drawn region, against its tones. python3 region_tones.py LUAU MeadowMap.lua"""
import os, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__)); s = open(H + "/test_meadow.py").read(); s = s[s.index('STUBS = r"""') + 12:]; lua = s[:s.index('\n"""')]
t = lambda p: open(p).read().replace("--!native", "").replace("--!strict", "").replace("export type", "type")
for n in ("GrassBiomes", "GrassMeadowMeshes", "GrassMeadow"): lua += f'\ninst("ModuleScript", "{n}", ReplicatedStorage)\nloaders.{n} = function()\n{t(H + "/../../src/shared/" + n + ".lua")}\nend\n'
lua += "local Map = (function()\n" + t(sys.argv[2]) + "\nend)()\n" + r'''
local L = require(ReplicatedStorage.GrassMeadow) L.setLook(true) L.setMap(Map)
for _, a in Map.AREAS do
	local sum, r = {}, Random.new(7)
	for i = 1, 6000 do
		local x, z = a.x + (r:NextNumber() - .5) * a.r * 1.2, a.z + (r:NextNumber() - .5) * a.r * 1.2
		local kind, k = Map.at(x, z) local s = L.spot(x, 60, z, "Grass")
		if kind and k > .8 or kind == "grass" then local c, q = L.lit(s.color), sum[kind] or { 0, 0, 0, 0, 0, 0 } sum[kind] = q q[1] += c.R q[2] += c.G q[3] += c.B q[4] += 1 q[5] += s.height q[6] += s.density end
	end
	print(a.name)
	for _, k in { "grass", "dry", "moss", "earth" } do local q, T = sum[k], a.tones[k] if q then print(string.format("   %-6s blades %3d %3d %3d   tone %3d %3d %3d   height %.2f thick %.2f share %.2f", k, q[1] / q[4] * 255, q[2] / q[4] * 255, q[3] / q[4] * 255, T[1], T[2], T[3], q[5] / q[4], q[6] / q[4], q[4] / 6000)) end end
end
'''
p = "/tmp/region_tones.lua"; open(p, "w").write(lua); r = subprocess.run([sys.argv[1], p], capture_output=True, text=True); print(r.stdout + r.stderr[:800])
