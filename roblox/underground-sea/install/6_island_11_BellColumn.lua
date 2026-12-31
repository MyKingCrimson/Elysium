-- Elysium, the underground sea: The Bell Column. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "BellColumn", "The Bell Column", Vector3.new(-1710, -3000, -6150), 0
local SKIN = { rock = "flute", shore = "flute_foot", shingle = "step" }
local PIECES = { "BellLink", "Bend", "BendDark", "BendRock", "Bollard", "Counterstone", "Cradle", "CradleBoom", "CradleRope", "Dome", "DripGroup1", "GreatBell", "HangingLamp", "KeeperCot", "LampPost", "Lectern", "LittleBells", "LookOut", "NicheFloor", "OilFlask", "PierBay", "RailArc", "RopeCoil", "RowBoat", "SeaBarrel", "SeaCrate", "ShoreFire", "StairArc", "StairBroken", "StairWorn", "Striker", "Stub1", "Stub2", "StuckDoor", "WallHook", "Yoke", "bell-column.Crown1", "bell-column.Crown2", "bell-column.Ground1", "bell-column.Shell1", "bell-column.Shell2", "bell-column.Shell3", "bell-column.Shell4", "bell-column.Shell5", "bell-column.Shell6" }
local LAY = [[
28 0 0 6.6 90 1 0 0 0
22 0 0 6.6 90 1 0 0 0
28 0 0 15.35 120 1 0 0 0
22 0 0 15.35 120 1 0 0 0
28 0 0 24.1 150 1 0 0 0
22 0 0 24.1 150 1 0 0 0
30 0 0 32.85 180 1 0 0 0
22 0 0 32.85 180 1 0 0 0
30 0 0 41.6 210 1 0 0 0
22 0 0 41.6 210 1 0 0 0
30 0 0 50.35 240 1 0 0 0
22 0 0 50.35 240 1 0 0 0
28 0 0 59.1 270 1 0 0 0
22 0 0 59.1 270 1 0 0 0
28 0 0 67.85 300 1 0 0 0
28 0 0 76.6 330 1 0 0 0
22 0 0 76.6 330 1 0 0 0
30 0 0 85.35 360 1 0 0 0
22 0 0 85.35 360 1 0 0 0
30 0 0 94.1 390 1 0 0 0
22 0 0 94.1 390 1 0 0 0
29 0 0 102.85 420 1 0 0 0
28 0 0 111.6 450 1 0 0 0
22 0 0 111.6 450 1 0 0 0
28 0 0 120.35 480 1 0 0 0
22 0 0 120.35 480 1 0 0 0
28 0 0 129.1 510 1 0 0 0
22 0 0 129.1 510 1 0 0 0
30 0 0 137.85 540 1 0 0 0
22 0 0 137.85 540 1 0 0 0
30 0 0 146.6 570 1 0 0 0
30 0 0 155.35 600 1 0 0 0
22 0 0 155.35 600 1 0 0 0
28 0 0 164.1 630 1 0 0 0
22 0 0 164.1 630 1 0 0 0
28 0 0 172.85 660 1 0 0 0
28 0 0 181.6 690 1 0 0 0
30 0 0 190.35 720 1 0 0 0
30 0 0 199.1 750 1 0 0 0
30 0 0 207.85 780 1 0 0 0
22 0 0 207.85 780 1 0 0 0
28 0 0 216.6 810 1 0 0 0
22 0 0 216.6 810 1 0 0 0
28 0 0 225.35 840 1 0 0 0
28 0 0 234.1 870 1 0 0 0
22 0 0 234.1 870 1 0 0 0
30 0 0 242.85 900 1 0 0 0
22 0 0 242.85 900 1 0 0 0
30 0 0 251.6 930 1 0 0 0
22 0 0 251.6 930 1 0 0 0
30 0 0 260.35 960 1 0 0 0
22 0 0 260.35 960 1 0 0 0
28 0 0 269.1 990 1 0 0 0
22 0 0 269.1 990 1 0 0 0
28 0 0 277.85 1020 1 0 0 0
28 0 0 286.6 1050 1 0 0 0
22 0 0 286.6 1050 1 0 0 0
30 0 0 295.35 1080 1 0 0 0
22 0 0 295.35 1080 1 0 0 0
30 0 0 304.1 1110 1 0 0 0
30 0 0 312.85 1140 1 0 0 0
22 0 0 312.85 1140 1 0 0 0
28 0 0 321.6 1170 1 0 0 0
22 0 0 321.6 1170 1 0 0 0
34 0 0 330.55 1200 1 0 0 0
4 0 0 330.35 1200.6 1 0 0 0
2 0 0 330.35 1200 1 0 0 0
2 0 0 339.1 1230 1 0 0 0
2 0 0 347.85 1260 1 0 0 0
2 0 0 356.6 1290 1 0 0 0
2 0 0 365.35 1320 1 0 0 0
2 0 0 374.1 1350 1 0 0 0
2 0 0 382.85 1380 1 0 0 0
2 0 0 391.6 1410 1 0 0 0
2 0 0 400.35 1440 1 0 0 0
2 0 0 409.1 1470 1 0 0 0
2 0 0 417.85 1500 1 0 0 0
2 0 0 426.6 1530 1 0 0 0
3 0 0 435.35 1560 1 0 0 0
10 0 0 0 0 1 0 0 0
12 0 0 30 12 1 0 0 0
36 0 0 58 122 1 0 0 0
1 0 0 63.8 12 1 0 0 0
1 0 0 70.1 102 1 0 0 0
1 0 0 76.4 12 1 0 0 0
1 0 0 82.7 102 1 0 0 0
1 0 0 89 12 1 0 0 0
1 0 0 95.3 102 1 0 0 0
1 0 0 101.6 12 1 0 0 0
1 0 0 107.9 102 1 0 0 0
1 0 0 114.2 12 1 0 0 0
1 0 0 120.5 102 1 0 0 0
1 0 0 126.8 12 1 0 0 0
1 0 0 133.1 102 1 0 0 0
1 0 0 139.4 12 1 0 0 0
1 0 0 145.7 102 1 0 0 0
1 0 0 152 12 1 0 0 0
1 0 0 158.3 102 1 0 0 0
1 0 0 164.6 12 1 0 0 0
1 0 0 170.9 102 1 0 0 0
1 0 0 177.2 12 1 0 0 0
1 0 0 183.5 102 1 0 0 0
1 0 0 189.8 12 1 0 0 0
1 0 0 196.1 102 1 0 0 0
1 0 0 202.4 12 1 0 0 0
1 0 0 208.7 102 1 0 0 0
1 0 0 215 12 1 0 0 0
1 0 0 221.3 102 1 0 0 0
1 0 0 227.6 12 1 0 0 0
1 0 0 233.9 102 1 0 0 0
1 0 0 240.2 12 1 0 0 0
1 0 0 246.5 102 1 0 0 0
1 0 0 252.8 12 1 0 0 0
1 0 0 259.1 102 1 0 0 0
1 0 0 265.4 12 1 0 0 0
1 0 0 271.7 102 1 0 0 0
1 0 0 278 12 1 0 0 0
1 0 0 284.3 102 1 0 0 0
1 0 0 290.6 12 1 0 0 0
1 0 0 296.9 102 1 0 0 0
1 0 0 303.2 12 1 0 0 0
1 0 0 309.5 102 1 0 0 0
1 0 0 315.8 12 1 0 0 0
1 0 0 322.1 102 1 0 0 0
1 0 0 328.4 12 1 0 0 0
1 0 0 334.7 102 1 0 0 0
1 0 0 341 12 1 0 0 0
1 0 0 347.3 102 1 0 0 0
31 12.59 4.58 37.5 20 1 0 0 0
17 0 -31.5 102 0 0.62 0 0 0
17 8.75 15.16 38 150 0.78 0 0 0
13 9.18 21.63 36.6 0 1.05 0 0 34
17 -17.43 -1.53 56 275 0.78 0 0 0
13 -22.99 -4.89 54.6 0 1.05 0 0 34
17 10.04 -14.34 74 395 0.78 0 0 0
13 15.72 -17.46 72.6 0 1.05 0 0 34
19 0 0 234.6 0 1 0 0 0
8 0 0 234.6 157 1 0 0 0
7 -18.96 8.05 234.6 157 1 0 0 0
9 -18.96 8.05 245.6 0 0.02 0 0 0
9 -24.12 10.24 247.6 0 1.7 0 0 0
6 -24.12 10.24 43.6 30 0.8 0 0 0
14 -48.75 -8.6 234.6 190 1 0 0 0
27 -9.5 12.5 5.39 20 1.3 0 0 40
16 -48.97 1.71 234.6 85 1 0 0 0
25 -48.51 12.1 234.6 0 1 0 0 0
26 -47.01 7.45 234.6 30 1 0 0 0
20 -37.16 -17.33 234.6 0 1 0 0 0
23 -43.23 15.73 234.6 0 0.9 0 0 0
18 0 0 176.2 308 1 0 0 0
35 -12.96 32.08 22.62 112 1 0 0 0
13 -12.96 32.08 22.62 0 1.2 0 0 -1
35 -22.24 -26.51 57.03 230 1 0 0 0
13 -22.24 -26.51 57.03 0 1.2 0 0 -1
35 29.96 -17.3 86.2 330 1 0 0 0
13 29.96 -17.3 86.2 0 1.2 0 0 12
35 -3.02 34.47 122.66 455 1 0 0 0
13 -3.02 34.47 122.66 0 1.2 0 0 -1
35 -31.1 -15.17 155.03 566 1 0 0 0
13 -31.1 -15.17 155.03 0 1.2 0 0 -1
35 18.34 -29.34 183.03 662 1 0 0 0
13 18.34 -29.34 183.03 0 1.2 0 0 12
35 25.71 23.15 212.2 762 1 0 0 0
13 25.71 23.15 212.2 0 1.2 0 0 12
35 -33.26 9.54 247.78 884 1 0 0 0
13 -33.26 9.54 247.78 0 1.2 0 0 12
35 7.78 -33.71 282.49 1003 1 0 0 0
13 7.78 -33.71 282.49 0 1.2 0 0 12
35 11.83 32.51 325.37 1150 1 0 0 0
13 11.83 32.51 325.37 0 1.2 0 0 12
21 -20.28 -99.99 0.9 -94 1 0 0 0
21 -21.4 -115.95 0.9 -94 1 0 0 0
21 -22.51 -131.91 0.9 -94 1 0 0 0
15 -25.85 -93.59 5.2 86 1 0 0 0
13 -25.66 -90.89 15.05 0 1.3 0 0 12
15 -17.66 -134.26 4.3 266 1 0 0 0
13 -17.85 -136.95 14.15 0 1.3 0 0 12
5 -15.77 -104.32 4.4 0 1 0 0 0
5 -26.6 -121.6 4.4 0 1 0 0 0
23 -19.1 -126.14 4.4 0 1 0 0 0
24 10 -24 0.1 84 1 0 0 0
5 -13.5 -30 6.19 0 1 0 0 0
25 -36 24 6.28 0 1 0 0 0
26 -32 28 6.23 20 1 0 0 0
25 -39.5 20 6.48 0 1 0 0 0
32 78 -66 -4 289.8 1 0 0 0
33 -72 -58 -4 290.9 1.1 0 0 0
32 -96 20 -4 185.5 0.8 0 0 0
33 92 34 -4 102.9 1.3 0 0 0
32 40 96 -4 19.4 1.1 0 0 0
33 104 -22 -4 138 0.9 0 0 0
33 -50 92 -4 147.1 1 0 0 0
33 34 -84 -4 16.3 0.75 0 0 0
11 27.95 -1.46 344 357 0.824 0 0 0
11 10.73 -15.24 344 305.1 0.721 0 0 0
11 -7.66 17.02 344 114.2 0.5 0 0 0
11 31 -13.43 344 336.6 0.631 0 0 0
11 12.41 -0.87 344 356 0.829 0 0 0
11 10.32 15.65 344 56.6 0.529 0 0 0
11 19.49 -24.15 344 308.9 0.556 0 0 0
11 -14.28 -2.46 344 189.8 0.697 0 0 0
11 -9.52 -3.31 344 199.2 0.846 0 0 0
11 -3.58 19.64 344 100.3 0.523 0 0 0
11 12.66 0.22 344 1 0.637 0 0 0
11 29.51 -14.32 344 334.1 0.692 0 0 0
11 10.6 -13.01 344 309.2 0.817 0 0 0
37 0 0 0 0 1 0 0 0
38 0 0 0 0 1 0 0 0
39 0 0 0 0 1 0 0 0
40 0 0 0 0 1 0 0 0
41 0 0 0 0 1 0 0 0
42 0 0 0 0 1 0 0 0
43 0 0 0 0 1 0 0 0
44 0 0 0 0 1 0 0 0
45 0 0 0 0 1 0 0 0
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
