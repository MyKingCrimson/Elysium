-- Elysium, the underground sea: The Spine. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
-- Undo: _G.BelowUndo = true, then run again: island and its water go, nothing else is touched.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local NAME, TITLE, ORIGIN, TURN = "Spine", "The Spine", Vector3.new(-8450, -3000, 1850), 90
local SKIN = { rock = "crag", shore = "crag_foot", shingle = "gravel" }
local PIECES = { "Barrel", "Birds", "Bollard", "ChartTable", "Crate", "Gangway", "MooringSail", "Roost1", "Roost2", "Roost3", "SpineCog", "SpineGreat", "SpineLong", "spine.AnchorChain", "spine.Face1a", "spine.Face1b", "spine.Face2a", "spine.Face2b", "spine.Face3a", "spine.Face3b", "spine.Face4a", "spine.Face4b", "spine.FallenMast", "spine.LedgeHigh", "spine.LedgeLow", "spine.LedgeMid", "spine.LedgeR1a", "spine.LedgeR1b", "spine.LedgeR2", "spine.LedgeR3", "spine.LedgeR6", "spine.LedgeR7", "spine.LedgeRest1", "spine.LedgeRest2", "spine.LedgeStub", "spine.LedgeWater", "spine.Net1", "spine.Net2", "spine.Net3", "spine.Wall1", "spine.Wall2", "spine.Wall3", "spine.Wall4", "spine.Wall5", "spine.Wall6", "spine.West1", "spine.West2", "spine.West3", "spine.West4", "spine.Window" }
local LAY = [[
11 45 -22.22 249.6 5.7 1 0 0 0
13 267.98 -5.88 299.8 -3.7 1 4 0 0
12 3.46 -14.49 454 -0.5 1 -3 -2.5 0
4 26.39 -27.09 252.2 20 1 0 0 0
5 51.67 -28.59 252.2 30 1 0 0 0
1 64.4 -15.26 252.2 0 1 0 0 0
5 69.18 -22.82 252.2 70 1 0 0 0
6 -24.24 -2.07 47.44 8.1 0.988 0 -26.2 0
6 86.78 -0.48 266.35 19.9 1.219 0 1.1 0
10 302.82 94.66 218.42 8.7 1.285 0 0 0
10 -138.1 44.34 333.69 -8.8 0.918 0 0 0
10 326.31 10.33 438.12 8.9 1.049 0 0 0
10 51.32 8.26 409.35 4.2 1.052 0 0 0
8 -14.61 63.44 332.95 5.3 1.2 0 0 0
8 -179.41 4.74 431.47 -3.7 1.19 0 0 0
10 -33.83 33.41 287.68 -8.6 0.918 0 0 0
8 38.36 1.38 319 0.2 1.267 0 0 0
8 74.06 12.15 536.07 8.9 0.919 0 0 0
9 -229.54 20.73 308.5 -3.1 0.953 0 0 0
10 303.27 11.78 458.3 6.9 1.059 0 0 0
10 87.88 11.79 345.22 -3.3 1.075 0 0 0
9 -172.98 24.55 252.39 -2.1 1.11 0 0 0
8 -202.83 25.21 267.91 -7.5 0.938 0 0 0
8 -166.81 3.38 468.17 -4.2 0.949 0 0 0
10 25.14 -5.01 373.75 8.4 0.962 0 0 0
8 -55.62 47.18 316.1 7 1.021 0 0 0
10 -37.14 48.74 364.1 8.9 0.959 0 0 0
9 37.99 34.24 350.08 1.4 1.181 0 0 0
8 8.59 -2.96 398.85 -8.5 1.12 0 0 0
9 192.91 75.47 424.12 -0 1.222 0 0 0
8 -160.94 -1.79 392.16 -2.4 1.097 0 0 0
10 -73.36 51.05 517.66 -8.5 1.177 0 0 0
9 98.47 -31.23 304.13 8.4 1.212 0 0 0
9 105.83 25.5 385.07 5.4 1.202 0 0 0
10 253.7 56.26 225.56 -4.8 1.276 0 0 0
8 106.35 -9.24 193.17 -7.5 1.09 0 0 0
8 -107.59 28.44 109.58 5.8 1.193 0 0 0
8 -27.73 78.31 504.63 -4.6 1.018 0 0 0
9 193.74 81.3 457.82 0.7 1.052 0 0 0
8 -129.81 54.11 505.17 -6.4 1.01 0 0 0
10 349.42 60.78 205.55 4.4 1.083 0 0 0
8 180.04 112.23 491.73 0.2 0.948 0 0 0
10 -78.62 48.39 416.61 -8.6 1.264 0 0 0
8 313.72 9.61 378.33 6.2 1.097 0 0 0
8 287.18 8.75 418.14 2.8 1.169 0 0 0
10 95.81 21.91 502.38 -0.9 0.94 0 0 0
10 221.17 61.83 534.97 -8.6 1.198 0 0 0
9 -124.76 23.42 244.98 5.8 0.926 0 0 0
9 51.46 -7.11 210.46 5.6 0.908 0 0 0
9 226.83 73.19 385.5 6.8 1.101 0 0 0
8 -264.15 3.02 363.3 -0.1 1.298 0 0 0
9 -162.61 11.49 120.4 4.3 1.112 0 0 0
10 -297.06 38.52 446.95 6.3 1.079 0 0 0
10 247.32 99.58 263.84 -3.9 1.221 0 0 0
10 -270.34 15.67 300.32 5.8 1.146 0 0 0
10 -178.06 12.98 305.13 -4.1 1.294 0 0 0
9 -59.68 44.79 344.08 5.6 0.967 0 0 0
9 -385.17 52.96 512.53 2.7 1.132 0 0 0
8 -220.56 19.04 381.34 -8.2 1.171 0 0 0
8 -102.96 42.51 324.79 -7.5 1.17 0 0 0
9 -121.9 48.36 302.01 2.5 1.253 0 0 0
8 -98.05 25.53 373.73 -3.8 1.131 0 0 0
9 -62.99 44.86 383.34 4.1 0.919 0 0 0
8 404.54 8.59 305.56 -5.5 1.14 0 0 0
9 -274.56 40.38 267.63 6.5 1.07 0 0 0
8 330.24 30.46 356.38 8.2 1.298 0 0 0
9 -216.13 -8.75 441.13 -1.9 1.046 0 0 0
10 382.4 1.72 330.53 2.8 1.16 0 0 0
10 188.95 100.29 260.98 7.4 0.98 0 0 0
8 286.95 98.18 240.14 7.6 1.09 0 0 0
9 353.1 53.31 256.11 -3.6 1.055 0 0 0
10 70.52 0.24 376.92 -5.1 1.017 0 0 0
8 -284.69 48.95 497.16 4.8 1.044 0 0 0
2 96.5 -9.26 86 240.1 1.1 0 0 0
2 137.62 6.81 86 144.1 1.1 0 0 0
2 -83.35 -5.54 165 217.5 1.1 0 0 0
2 -115.98 -4.7 165 7.8 1.1 0 0 0
2 74.53 7.1 250 284.3 1.1 0 0 0
2 242.92 -6.96 300 87.1 1.1 0 0 0
2 297.31 -7.74 300 212.9 1.1 0 0 0
2 103.64 14.97 434.27 41 0.9 0 0 0
2 203.35 16.38 352.31 273.2 0.9 0 0 0
7 -130.75 -16.49 4 0 1 0 0 0
3 -263.12 -30.6 5 0 1 0 0 0
3 -240.76 -31.82 5 0 1 0 0 0
14 0 0 0 0 1 0 0 0
15 0 0 0 0 1 0 0 0
16 0 0 0 0 1 0 0 0
17 0 0 0 0 1 0 0 0
18 0 0 0 0 1 0 0 0
19 0 0 0 0 1 0 0 0
20 0 0 0 0 1 0 0 0
21 0 0 0 0 1 0 0 0
22 0 0 0 0 1 0 0 0
23 0 0 0 0 1 0 0 0
24 0 0 0 0 1 0 0 0
25 0 0 0 0 1 0 0 0
26 0 0 0 0 1 0 0 0
27 0 0 0 0 1 0 0 0
28 0 0 0 0 1 0 0 0
29 0 0 0 0 1 0 0 0
30 0 0 0 0 1 0 0 0
31 0 0 0 0 1 0 0 0
32 0 0 0 0 1 0 0 0
33 0 0 0 0 1 0 0 0
34 0 0 0 0 1 0 0 0
35 0 0 0 0 1 0 0 0
36 0 0 0 0 1 0 0 0
37 0 0 0 0 1 0 0 0
38 0 0 0 0 1 0 0 0
39 0 0 0 0 1 0 0 0
40 0 0 0 0 1 0 0 0
41 0 0 0 0 1 0 0 0
42 0 0 0 0 1 0 0 0
43 0 0 0 0 1 0 0 0
44 0 0 0 0 1 0 0 0
45 0 0 0 0 1 0 0 0
46 0 0 0 0 1 0 0 0
47 0 0 0 0 1 0 0 0
48 0 0 0 0 1 0 0 0
49 0 0 0 0 1 0 0 0
50 0 0 0 0 1 0 0 0
]] -- piece, x, y, z, yaw, scale, tilt, lean, light (0 none, -1 a dark lamp, else its strength), 1 = belongs to what rises
local SEA, WIDE, DEEP = -3000, 2400, 40
local RING = nil -- a ring of water instead of a square: from, to, and how far the still dark surface reaches beyond
local function flood(material) -- in blocks of 400, or the call is refused as too large
	if RING then
		for x = -RING[2] + 200, RING[2] - 200, 400 do for z = -RING[2] + 200, RING[2] - 200, 400 do
			local d = math.sqrt(x * x + z * z)
			if d > RING[1] and d < RING[2] then
				workspace.Terrain:FillBlock(CFrame.new(ORIGIN.X + x, SEA - DEEP / 2, ORIGIN.Z + z), Vector3.new(400, DEEP, 400), material)
			end
		end end
		return
	end
	local n = WIDE / 400
	for i = 1, n do for k = 1, n do
		workspace.Terrain:FillBlock(CFrame.new(ORIGIN.X + (i - 0.5 - n / 2) * 400, SEA - DEEP / 2, ORIGIN.Z + (k - 0.5 - n / 2) * 400), Vector3.new(400, DEEP, 400), material)
	end end
end
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local home = workspace:FindFirstChild("Below") or Instance.new("Folder")
home.Name, home.Parent = "Below", workspace
local old = home:FindFirstChild("Below_" .. NAME)
if undo then
	if old then old.Parent = nil end
	flood(Enum.Material.Air)
	log(TITLE .. " taken out")
	return done(NAME)
end
local lib = ServerStorage:FindFirstChild("BelowLibrary")
assert(lib, "run 1_library.lua first")
local bank, plates = lib.Pieces, lib.Surfaces
-- 1. everything there? otherwise nothing is laid
local gone = {}
for _, p in PIECES do if not bank:FindFirstChild(p) then table.insert(gone, p) end end
assert(#gone == 0, "missing in the library: " .. table.concat(gone, ", "))
local function lit(a): boolean -- has this surface a picture of where it glows?
	local ok, mask = pcall(function() return a.EmissiveMaskContent end)
	return ok and mask ~= nil and mask ~= Content.none
end
-- 2. the pieces of this island in its own skin, each made once
local ready = {}
for _, name in PIECES do
	local set = {}
	for _, src in bank[name]:GetChildren() do
		local part = src:Clone()
		local s = part:GetAttribute("Surface")
		local look = SKIN[s] or s
		local plate = plates:FindFirstChild(look)
		if plate then
			local a = plate:FindFirstChildOfClass("SurfaceAppearance")
			if a then
				a:Clone().Parent = part
				if look == "core_fire" and not lit(a) then -- the picture came in without its glow: plain glowing colour instead
					part:FindFirstChildOfClass("SurfaceAppearance").Parent = nil
					part.Material, part.Color = Enum.Material.Neon, Color3.fromRGB(255, 120, 40)
				end
			else part.TextureID = plate.TextureID end
		elseif part.Material ~= Enum.Material.Neon and s ~= "Body" then
			error("no surface " .. look .. " for " .. name)
		end
		part:SetAttribute("Surface", nil)
		table.insert(set, { part = part, at = src.CFrame, size = src.Size, glow = s == "Glow" or s == "Pane", green = s == "green" })
	end
	ready[name] = set
end
-- 3. lay it
local model = Instance.new("Model")
model.Name = "Below_" .. NAME
model:SetAttribute("Title", TITLE)
local origin = CFrame.new(ORIGIN) * CFrame.Angles(0, math.rad(TURN), 0)
local parts, lights, strongest, best = 0, 0, 0, nil
local rising -- what rises and sinks as one: everything in it hangs on one anchored root
for line in string.gmatch(LAY, "[^\n]+") do
	local w = string.split(line, " ")
	local name = PIECES[tonumber(w[1]) :: number]
	local n = {}
	for i = 2, #w do n[i - 1] = tonumber(w[i]) end
	local x, y, z, yaw, scale, tilt, lean, light, rises = table.unpack(n)
	local here = origin * CFrame.new(x, z, -y) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(0, 0, -math.rad(lean)) * CFrame.Angles(math.rad(tilt), 0, 0)
	local holder, green = nil, false
	for _, r in ready[name] do
		local part = r.part:Clone()
		part.Size = r.size * scale
		part.CFrame = here * (r.at - r.at.Position + r.at.Position * scale)
		if r.glow and light <= 0 then part.Material, part.Color = Enum.Material.Glass, Color3.fromRGB(38, 34, 30) end
		if rises == 1 then
			if not rising then
				rising = Instance.new("Model")
				rising.Name = "Rising"
				local root = Instance.new("Part")
				root.Name, root.Size, root.Transparency = "Root", Vector3.one, 1
				root.Anchored, root.CanCollide, root.CanTouch, root.CanQuery = true, false, false, false
				root.CFrame = origin
				root.Parent = rising
				rising.PrimaryPart = root
				rising.Parent = model
			end
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = rising.PrimaryPart, part
			weld.Parent = part
			part.Anchored, part.Massless = false, true
			part.Parent = rising
		else part.Parent = model end
		parts += 1
		if holder == nil or r.glow or r.green then holder = part end
		if r.green then green = true end
	end
	if light > 0 and holder then
		local big = light >= 100
		local lamp = Instance.new("PointLight")
		lamp.Name = "Lamp"
		lamp.Color = if green then Color3.fromRGB(120, 215, 130) else Color3.fromRGB(255, 190, 120)
		lamp.Range = math.clamp(16 + 3.2 * math.sqrt(light), 18, 60)
		lamp.Brightness = if big then 2 else 1.3
		lamp.Shadows = false
		lamp.Parent = holder
		lights += 1
		if light > strongest then strongest, best = light, lamp end
	end
end
for _, f in {  } do -- fires that belong to no lamp: x, y, z, range, green?
	local seat = Instance.new("Part")
	seat.Name, seat.Size, seat.Transparency = "Fire", Vector3.one, 1
	seat.Anchored, seat.CanCollide, seat.CanTouch, seat.CanQuery = true, false, false, false
	seat.CFrame = origin * CFrame.new(f[1], f[3], -f[2])
	seat.Parent = model
	local lamp = Instance.new("PointLight")
	lamp.Name = "Fire"
	lamp.Color = if f[5] then Color3.fromRGB(120, 215, 130) else Color3.fromRGB(255, 150, 70)
	lamp.Range, lamp.Brightness, lamp.Shadows = f[4], 2.2, false
	lamp.Parent = seat
	lights += 1
	if f[4] * 10 > strongest then strongest, best = f[4] * 10, lamp end
end
if best then best.Shadows = true end -- the one light of the island that throws shadows
local function slab(name, y, size, x, z, solid)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanTouch, p.CastShadow, p.CanCollide, p.CanQuery = name, true, false, false, solid, solid
	p.Size, p.Color, p.Material = Vector3.new(size, 4, size), Color3.fromRGB(12, 7, 5), solid and Enum.Material.Slate or Enum.Material.Glass
	p.Reflectance = solid and 0 or 0.12
	p.CFrame = CFrame.new(ORIGIN.X + x, y, ORIGIN.Z + z)
	p.Parent = model
end
if RING then -- the floor under the ring, and far off, where water is not loaded, its still surface
	for x = -2400, 2400, 1600 do for z = -2400, 2400, 1600 do slab("SeaFloor", SEA - DEEP - 2, 1600, x, z, true) end end
	local n = math.ceil(RING[3] / 1000)
	for i = 1, n do for k = 1, n do slab("FarWater", SEA - 10, 2000, (i - 0.5 - n / 2) * 2000, (k - 0.5 - n / 2) * 2000, false) end end
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer -- BelowServer adds whoever is in the hall
end
for i = -1, RING and -2 or 1, 2 do for k = -1, 1, 2 do -- the sea's floor, so that nobody falls out of the world
	local floor = Instance.new("Part")
	floor.Name, floor.Anchored, floor.CanTouch, floor.CastShadow = "SeaFloor", true, false, false
	floor.Size, floor.Color, floor.Material = Vector3.new(WIDE / 2, 4, WIDE / 2), Color3.fromRGB(8, 12, 14), Enum.Material.Slate
	floor.CFrame = CFrame.new(ORIGIN.X + i * WIDE / 4, SEA - DEEP - 2, ORIGIN.Z + k * WIDE / 4)
	floor.Parent = model
end end
if old then old.Parent = nil end
model.Parent = home
flood(Enum.Material.Water)
log(("%s: %d parts, %d lights"):format(TITLE, parts, lights))
return done(NAME)
