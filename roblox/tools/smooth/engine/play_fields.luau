local E = require("./engine") local S = require("./fields_src")
local SERVER = { side = "server", name = "play" }
E.before = function()
local w = E.world
local V3, CF = E.lib.Vector3, E.lib.CFrame
local ws, SS = w:GetService("Workspace"), w:GetService("ServerStorage")
E.edit = true E.M.IsRunning = function() return false end w.Name = "Elysium playtest"
local map = ws.ElysiumMap local yards = map.Vineyards
local function nums(l) local q = string.split(l, ",") local v = {} for i = 2, #q do v[i - 1] = tonumber(q[i]) end return q[1], v end
local slabs = {}
for _, f in yards:GetChildren() do for _, p in f:GetChildren() do if p:IsA("Part") and p.Size.Y < 0.6 and math.min(p.Size.X, p.Size.Z) > 3 then table.insert(slabs, p) end end end
local grid, N = {}, 0
local green = E.raw("WedgePart", "G") green.Parent = map.Ground
for l in string.gmatch(S.ground, "[^\n]+") do local k, v = nums(l) N += 1
	local g = { w = k == "W", x = v[1], y = v[2], z = v[3], r = { unpack(v, 4, 12) }, s = { v[13], v[14], v[15] } }
	local e = {} for a = 0, 2 do e[a + 1] = (math.abs(g.r[a * 3 + 1]) * g.s[1] + math.abs(g.r[a * 3 + 2]) * g.s[2] + math.abs(g.r[a * 3 + 3]) * g.s[3]) / 2 end
	for a = (g.x - e[1]) // 32, (g.x + e[1]) // 32 do for b = (g.z - e[3]) // 32, (g.z + e[3]) // 32 do local key = a * 4096 + b grid[key] = grid[key] or {} table.insert(grid[key], g) end end
end
print("ground", N, "slabs", #slabs)
local lib = getmetatable(ws)
local PER = E.PER
local function ray(o, d)
	local best
	for _, g in grid[(o.X // 32) * 4096 + o.Z // 32] or {} do
		local r, h = g.r, { g.s[1] / 2, g.s[2] / 2, g.s[3] / 2 }
		local x, y, z = o.X - g.x, o.Y - g.y, o.Z - g.z
		local a = { x * r[1] + y * r[4] + z * r[7], x * r[2] + y * r[5] + z * r[8], x * r[3] + y * r[6] + z * r[9] }
		local dd = { -r[4], -r[5], -r[6] }
		local pl = { { 1, 0, 0, h[1] }, { -1, 0, 0, h[1] }, { 0, -1, 0, h[2] }, { 0, 0, 1, h[3] } }
		if g.w then table.insert(pl, { 0, g.s[3], -g.s[2], 0 }) else table.insert(pl, { 0, 1, 0, h[2] }) table.insert(pl, { 0, 0, -1, h[3] }) end
		local t0, t1 = 0, -d.Y
		for _, q in pl do local nd = q[1] * dd[1] + q[2] * dd[2] + q[3] * dd[3] local na = q[1] * a[1] + q[2] * a[2] + q[3] * a[3] - q[4]
			if math.abs(nd) < 1e-9 then if na > 0 then t1 = -1 end elseif nd < 0 then t0 = math.max(t0, -na / nd) else t1 = math.min(t1, -na / nd) end end
		if t0 <= t1 and t0 > 0 and (not best or t0 < best) then best = t0 end
	end
	return best and { Instance = green, Position = o - V3.new(0, best, 0), Normal = V3.new(0, 1, 0), Material = green.Material } or nil
end
PER["WorldRoot.Raycast"] = function(_, o, d) return ray(o, d) end
PER["WorldRoot.GetPartsInPart"] = function(_, q)
	local o = {}
	for _, p in slabs do
		if (p.Position - q.Position).Magnitude > 110 then continue end
		local hit = false
		for i = 0, 24 do local a, r = i * 0.785, q.Size.Y / 2 * (i // 8) / 3 if i == 24 then r = q.Size.Y / 2 end local l = p.CFrame:PointToObjectSpace((q.CFrame * CF.new(0.7, math.cos(a) * r, math.sin(a) * r)).Position) if math.abs(l.X) < p.Size.X / 2 and math.abs(l.Z) < p.Size.Z / 2 and math.abs(l.Y) < 1 then hit = true break end end
		if hit then table.insert(o, p) end
	end
	return o
end
local function mark() local h = 0 for _, p in slabs do h = (h * 31 + math.round(p.Color.R * 255) + math.round(p.Color.G * 255) * 3 + #tostring(p.Material) + #(p.MaterialVariant or "") + (p:GetAttribute("Before3") and 7 or 0)) % 1e9 end return h end
local n = 0
local function go(mode)
	n += 1 local o = E.raw("ModuleScript", "Turn" .. n) o.Parent = SS
	E.addSource(o, (string.gsub(S.text, 'local MODE = "check"', 'local MODE = "' .. mode .. '"', 1)))
	E.run(function() print(mode, pcall(E.require, o)) end, SERVER) o.Parent = nil
	local t = map:FindFirstChild("ThreeRepairs") local q, h = t and t:FindFirstChild("fields"), 0 for _, c in q and q:GetChildren() or {} do h = (h * 31 + c.Position.X * 100 + c.Position.Z * 10 + c.Size.Y) % 1e9 end
	print("   ", q and #q:GetChildren(), h, mark())
end
print(mark()) go("check") go("build")
for _, c in map.ThreeRepairs.fields:GetChildren() do local p, u = c.Position, c.CFrame.RightVector print("T", p.X, p.Y, p.Z, u.X, u.Y, u.Z, c.Size.Y) end
go("build") go("undo") go("undo") go("build") go("undo")
E.report("Error") error("end of test")
end
require("./player")
