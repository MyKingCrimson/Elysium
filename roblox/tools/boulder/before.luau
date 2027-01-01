-- What the boulder crabs need of the engine besides (put before the scripts start): the real ground along their roads, their templates.
local ROWS = {}
local function heightAt(site, x, z)
	local w = WHERE[site]
	local i, j = (x - w.x) / 8, (z - w.z) / 8
	local a, b = math.floor(i), math.floor(j)
	local function h(q, r)
		local key = site .. r
		ROWS[key] = ROWS[key] or string.split(w.rows[math.clamp(r + 1, 1, #w.rows)], ",")
		return tonumber(ROWS[key][math.clamp(q + 1, 1, w.nx)]) / 10
	end
	local u, v = i - a, j - b
	return (h(a, b) * (1 - u) + h(a + 1, b) * u) * (1 - v) + (h(a, b + 1) * (1 - u) + h(a + 1, b + 1) * u) * v
end
function LAND(x, z)
	for site, w in WHERE do
		if x > w.x and z > w.z and x < w.x + 8 * w.nx and z < w.z + 8 * #w.rows then return heightAt(site, x, z) end
	end
	return 0
end
RAYS = 0
function I.Raycast(_, from, way)
	RAYS += 1
	local y = LAND(from.X, from.Z)
	if from.Y > y and from.Y + way.Y < y then return { Position = Vector3.new(from.X, y, from.Z), Normal = Vector3.yAxis } end
	return nil
end
services.Players.LocalPlayer = {}
NumberSequenceKeypoint = NumberSequenceKeypoint or { new = function() return 0 end }
NumberSequence, NumberRange, ColorSequence = NumberSequence or { new = function() return 0 end }, NumberRange or { new = function() return 0 end }, ColorSequence or { new = function() return 0 end }
Vector2 = Vector2 or { new = function() return 0 end }
CACHE.StrikeData = CACHE.StrikeData or { Assets = { Dust = 1 } }
CACHE.ElysiumTheme.Color.Fog = Color3.fromRGB(200, 200, 200)
Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end })
PUFFS = 0
function I.Emit() PUFFS += 1 end
CACHE.WorldTime = { on = function(_, fn) DAWN = fn end }
new("ModuleScript", "WorldTime", rs, { __mod = "WorldTime" })
do
	local kinds = require({ __mod = "BoulderData" })
	local folder = rs:FindFirstChild("Creatures")
	for _, kind in kinds.Order do
		new("Model", kind, folder)
		local husk, solid = new("Model", kind .. "Husk", folder), new("Model", kind .. "Solid", folder)
		for _, detail in { "Near", "Mid" } do
			local mesh = new("MeshPart", detail, husk, { Color = Color3.fromRGB(120, 120, 120), Transparency = 0, CFrame = CFrame.new() })
			mesh:SetAttribute("Detail", detail) mesh:SetAttribute("Rest", CFrame.new())
			for name in require({ __mod = "BoulderRig" })[string.sub(kind, 8)].Husk do new("Bone", name, mesh, { Transform = CFrame.new() }) end
		end
		new("MeshPart", "Rock", solid, { CFrame = CFrame.new() }):SetAttribute("Rest", CFrame.new())
	end
end
local attach = CACHE.CreatureVisuals.attach
CACHE.CreatureVisuals.attach = function(rig, id) -- the shapes of a boulder crab
	if string.sub(id, 1, 7) ~= "Boulder" then return attach(rig, id) end
	local root, b = rig:FindFirstChild("HumanoidRootPart"), new("Model", id)
	b:SetAttribute("MidFrom", 220) b:SetAttribute("FarFrom", 520)
	for name, one in { Rock = { "Main", "Near" }, Top = { "Top", "Near" }, Limbs = { "Limbs", "Near" }, Mid = { "Main", "Mid" }, Far = { "Main", "Far" } } do
		local mesh = new("MeshPart", name, b, { Color = Color3.fromRGB(200, 200, 200), Transparency = 0, CFrame = root.CFrame })
		mesh:SetAttribute("Shape", one[1]) mesh:SetAttribute("Detail", one[2]) mesh:SetAttribute("Rest", CFrame.new())
		new("Weld", "ToRoot", mesh, { C0 = CFrame.new(), Part0 = root, Part1 = mesh })
		for bone in require({ __mod = "BoulderRig" })[string.sub(id, 8)].Body do new("Bone", bone, mesh, { Transform = CFrame.new(), TransformedWorldCFrame = CFrame.new() }) end
	end
	b.Parent = rig
	return b
end
