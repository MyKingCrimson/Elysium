-- Elysium, the underground sea: The Tether. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "Tether", "The Tether", Vector3.new(7800, -3000, -2900), 0
local SKIN = {  }
local PIECES = { "Awning1", "Awning2", "Awning3", "BoardingPlank", "BottleLamp", "BrassScales", "ChainHut", "ChartTable", "FishRack", "Gangway", "GreatChain", "HangingLamp", "HullBench", "MarketCoaster", "MarketCog", "MarketHall", "MarketOpen", "NestBridge", "NetFrame", "OilFlask", "OilRack", "OverdueBoard", "Raft", "RopeCoil", "RowBoat", "SeaBarrel", "SeaCrate", "SeaSack", "ShipLantern", "ShoreFire", "WreckStall" }
local LAY = [[
11 0 0 0 0 1 0 0 0
14 -46.37 -104.14 -4.84 426 1 1.1 0 0
15 -90.28 -69.61 -9.92 397.6 1 0.6 0 0
14 -112.51 -18.37 -4.84 369.3 1 -0.9 0 0
17 -107.73 37.29 -2.84 340.9 1 0.8 0 0
15 -77.08 83.99 -9.92 312.5 1 0.8 0 0
14 -27.93 110.53 -4.84 284.2 1 -0.4 0 0
16 27.36 108.25 -12.82 255.8 1 -0 -9 0
15 77.08 83.99 -9.92 227.5 1 0 0 0
15 107.73 37.29 -9.92 199.1 1 0.2 0 0
17 112.51 -18.37 -2.84 170.7 1 -0.4 0 0
14 90.28 -69.61 -4.84 142.4 1 0.3 0 0
15 46.37 -104.14 -9.92 114 1 0.6 0 0
10 -67.84 -91.76 5.8 144.5 1.183 0 -3.2 0
10 -105.99 -42.29 5.8 110.7 1.183 0 3.2 0
10 -112.93 9.31 3.7 85.4 1.379 0 3 0
10 -97.1 60.12 4.7 59.2 1.164 0 -6.8 0
10 -51.2 101.99 5.8 25.6 1.183 0 3.2 0
10 -5.53 114.61 7.1 5 1.055 0 -8.2 0
10 56.73 100.59 8.1 -30.8 0.823 0 5.9 0
10 96.09 63.05 6.8 -56.7 0.957 0 -0 0
10 114 6.78 4.7 -87.6 1.164 0 6.8 0
10 103.79 -45.45 3.7 -113.7 1.379 0 -3 0
10 73.18 -87.57 5.8 -139.1 1.183 0 -3.2 0
2 -39.55 -86.38 4.4 516 0.62 0 0 0
12 -39.55 -86.38 9.36 0 1.2 0 0 -1
1 -66.52 -51.29 6.4 487.6 1 0 0 0
5 -66.52 -51.29 14.6 77.5 1.3 0 0 12
3 -86.94 30.09 2.2 430.9 0.85 0 0 0
12 -86.94 30.09 9 0 1.2 0 0 12
2 -56.86 60.47 6.4 402.5 1 0 0 0
5 -56.86 60.47 14.6 30.4 1.3 0 0 12
3 56.8 61.89 6.4 317.5 1 0 0 0
12 56.8 61.89 14.4 0 1.2 0 0 -1
1 78.76 26.2 6.4 289.1 1 0 0 0
5 78.76 26.2 14.6 38.6 1.3 0 0 12
2 138.17 -22.56 2.2 80.7 0.85 0 0 0
12 138.17 -22.56 9 0 1.2 0 0 12
1 34.17 -76.74 6.4 204 1 0 0 0
12 34.17 -76.74 14.4 0 1.2 0 0 -1
6 -65.3 -52.88 6.45 487.6 1 0 0 0
27 -58.47 -55.19 6.45 417.6 1.2 0 0 0
27 -60.23 -57.81 6.45 447.6 1 0 0 0
26 -74.39 -46 6.45 397.6 1.2 0 0 0
26 -77.38 -47.04 6.45 397.6 1.2 0 0 0
19 -79.38 27.47 2.25 430.9 1 0 0 0
9 -129.76 47.03 2.25 340.9 1.2 0 0 0
28 -59.19 55.62 6.45 342.5 1.2 0 0 0
28 -61.96 57.15 6.45 392.5 1 0 0 0
27 -50.41 62.32 6.45 312.5 1.3 0 0 0
31 77.45 29.98 6.45 289.1 0.9 0 0 0
13 55.2 66.06 6.45 307.5 1 0 0 0
13 57.72 56.97 6.45 327.5 1 0 0 0
26 56.12 61.15 6.45 227.5 1.2 0 0 0
27 142.76 -19.26 2.25 190.7 1.2 0 0 0
26 135.55 -26.18 2.25 170.7 1.2 0 0 0
22 31.43 -77.96 6.45 204 1 0 0 0
27 38.43 -71.56 6.45 154 1.2 0 0 0
26 -25.94 90.4 4.45 284.2 1 0 0 0
27 72.61 -59.78 4.45 162.4 1 0 0 0
24 -92.45 -17.12 4.45 369.3 1.2 0 0 0
29 -96.38 -11.68 4.45 369.3 1.2 0 0 0
31 33.87 97.3 -5.87 255.8 1 -0 -9 0
31 12.06 80.39 -2.43 435.8 1 0 9 0
8 35.81 113.11 -8.37 265.8 1 1.6 -8.9 0
6 35.92 113.56 -5.46 265.8 1 1.6 -8.9 0
27 30.97 81.73 -3.37 275.8 1.3 3.1 -8.5 0
27 29.27 79.1 -2.9 315.8 1.1 7.8 -4.5 0
26 20.79 70.04 -1.18 255.8 1.2 -0 -9 0
26 13.52 73.92 -1.49 255.8 1.2 -0 -9 0
28 16.42 109.86 -7.12 295.8 1.1 5.8 -6.9 0
13 16.18 92.6 -4.46 265.8 1 1.6 -8.9 0
13 16.42 97.63 -5.24 315.8 1 7.8 -4.5 0
30 22.72 89.93 -4.3 255.8 0.9 -0 -9 40
21 15.95 63.11 0.08 165.8 1 -9 0 0
20 15.46 65.27 -0.24 255.8 1 -0 -9 0
5 33.59 132.93 20.01 53.5 1.5 3.4 8.3 12
5 33.41 107.72 18.82 87.8 1.5 -1.9 8.8 12
5 17.98 91.56 23.93 83.5 1.5 -1.2 8.9 12
5 17.83 70.58 23.11 5.3 1.5 8.5 3 12
7 7.8 70.03 120.37 50.2 1.36 3.9 8.1 0
12 -3.11 72.99 132.49 0 1.7 8.7 2.2 90
12 6.32 57.71 119.28 0 1.6 8.7 2.2 70
18 81.06 53.19 39.8 -56.7 0.527 0 0 0
23 -3.2 -109.98 0.4 -2.3 1 0 0 0
4 32.52 -111.4 7 -92.3 0.582 11.2 0 0
10 -26.05 -109.07 3.35 -2.3 0.85 0 6.9 0
25 22 -22 0.4 30 1 0 0 0
25 -30 -14 0.4 140 1 0 0 0
25 2 -44 0.4 200 1 0 0 0
12 -125.12 -96.48 23.4 0 1.3 0 0 12
12 -106.84 116.41 23.4 0 1.3 0 0 -1
12 64.26 -144.34 23.4 0 1.3 0 0 12
]] -- piece, x, y, z, yaw, scale, tilt, lean, light (0 none, -1 a dark lamp, else its strength), 1 = belongs to what rises
local SEA, WIDE, DEEP = -3000, 1600, 40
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
