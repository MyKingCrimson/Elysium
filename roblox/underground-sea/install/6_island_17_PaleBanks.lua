-- Elysium, the underground sea: The Pale Banks. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "PaleBanks", "The Pale Banks", Vector3.new(-5710, -3000, -2530), 0
local SKIN = { shingle = "sand", shore = "sand", rock = "sand" }
local PIECES = { "Bollard", "Boulder1", "FishBasket", "FishLine", "FishRack", "HangingLamp", "IronStove", "KeeperCot", "LampHook", "LookLadder", "NetRack", "RowBoat", "SeaBarrel", "Shoal", "SmokeHouse", "Weir", "WeirWalk", "pale-banks.GroundSand1", "pale-banks.GroundSand2", "pale-banks.GroundSand3" }
local LAY = [[
15 48 -6 17 0 1 0 0 0
10 34 -20.4 3.8 0 1 0 0 0
4 42 -16.4 25.3 0 1 0 0 0
4 54 -16.4 25.3 0 1 0 0 0
4 42 5 25.1 0 1 0 0 0
4 54 5 25.1 0 1 0 0 0
7 44 -2 17.4 180 1 0 0 14
8 53 -1 17.4 90 1 0 0 0
3 61 -14 17.4 0 1 0 0 0
13 34 1 17.4 0 1 0 0 0
6 47 -14.6 26.4 0 1.5 0 0 12
6 62 -5.5 24.6 0 1.3 0 0 12
9 57.4 -5.5 24 0 1.1 0 0 0
12 -36 -103 0.7 62 1 0 0 0
11 -2 -62 -3.05 20 1 0 0 0
5 8 -54 -6.39 30 1 0 0 0
3 2 -48 1.92 50 1 0 0 0
1 -24 -92 1.4 0 1 0 0 0
17 78 52 7.4 12.1 1 0 0 0
17 99 56.31 7.4 10.7 1 0 0 0
17 120 59.57 7.4 6.6 1 0 0 0
17 141 60.98 7.4 0.9 1 0 0 0
17 162 60.18 7.4 -5.1 1 0 0 0
17 183 57.39 7.4 -9.7 1 0 0 0
17 204 53.27 7.4 -12 1 0 0 0
16 88 78 1.2 22 1 0 0 0
16 108.4 86.24 1.2 27 1 0 0 0
16 128 96.23 1.2 32 1 0 0 0
16 146.66 107.89 1.2 37 1 0 0 0
16 164.23 121.13 1.2 42 1 0 0 0
16 180.58 135.85 1.2 47 1 0 0 0
16 250 92 1.2 150 1 0 0 0
16 230.95 103 1.2 144 1 0 0 0
16 213.15 115.93 1.2 138 1 0 0 0
16 196.8 130.65 1.2 132 1 0 0 0
16 182.08 147 1.2 126 1 0 0 0
16 -40 16 1.2 196 1 0 0 0
16 -61.15 9.94 1.2 201 1 0 0 0
16 -81.69 2.05 1.2 206 1 0 0 0
16 -101.46 -7.59 1.2 211 1 0 0 0
16 -120.32 -18.92 1.2 216 1 0 0 0
16 -138.12 -31.85 1.2 221 1 0 0 0
16 -150 -20 1.2 70 1 0 0 0
16 -142.48 0.67 1.2 78 1 0 0 0
16 -137.9 22.19 1.2 86 1 0 0 0
16 -136.37 44.14 1.2 94 1 0 0 0
10 66.2 48.76 1.4 90 0.34 0 0 0
14 316.09 -53.71 -0.1 34.9 1.213 0 0 0
14 149.71 -88 -0.1 36.3 1.101 0 0 0
14 -60.49 135.4 -0.1 25 1.231 0 0 0
14 -32.06 104.93 -0.1 27.3 1.288 0 0 0
14 128.04 -23.37 -0.1 32.9 0.879 0 0 0
14 22.72 150.06 -0.1 31.2 0.887 0 0 0
14 197.81 -48.23 -0.1 26.2 1.249 0 0 0
14 131.66 -48.37 -0.1 26.9 1.297 0 0 0
14 245.68 73.05 -0.1 53.2 1.155 0 0 0
14 166.79 -70.68 -0.1 13.6 0.925 0 0 0
14 217.46 -150.52 -0.1 55.6 1.079 0 0 0
14 132.47 -43.09 -0.1 36.2 0.985 0 0 0
14 -184.25 102.4 -0.1 16.1 0.826 0 0 0
14 54.96 216.25 -0.1 13.6 1.161 0 0 0
14 18.74 112.69 -0.1 26.8 1.204 0 0 0
14 348.06 59.42 -0.1 29 1.111 0 0 0
14 -21.67 -19.04 -0.1 49.2 1.123 0 0 0
14 296.75 -51.66 -0.1 26.7 0.867 0 0 0
14 -118.31 86.19 -0.1 53.9 0.864 0 0 0
14 -65.75 -125.78 -0.1 25.5 1.233 0 0 0
14 -191.27 -15.83 -0.1 24.2 1.177 0 0 0
14 -181.18 52.97 -0.1 18.5 1.213 0 0 0
14 -97.78 2 -0.1 32 0.909 0 0 0
14 94.12 189.29 -0.1 26.1 1.212 0 0 0
14 319.45 -22.55 -0.1 22.3 1.226 0 0 0
14 -194.79 48.17 -0.1 35.8 0.929 0 0 0
14 -79.11 -131.52 -0.1 41 1.195 0 0 0
14 -149.18 41.13 -0.1 37.2 1.007 0 0 0
14 54.23 -78.28 -0.1 19.7 1.278 0 0 0
14 143.95 -22.18 -0.1 41.6 0.909 0 0 0
2 213.65 -20.65 1.2 212.4 0.548 0 0 0
2 -57.2 89.83 -2.43 285.8 0.481 0 0 0
2 225.68 17.93 1.07 305.3 0.387 0 0 0
2 28.59 63.82 1.33 223 0.326 0 0 0
18 0 0 0 0 1 0 0 0
19 0 0 0 0 1 0 0 0
20 0 0 0 0 1 0 0 0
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
