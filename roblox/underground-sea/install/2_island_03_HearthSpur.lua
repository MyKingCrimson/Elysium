-- Elysium, the underground sea: Hearth Spur. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "HearthSpur", "Hearth Spur", Vector3.new(-5990, -3000, 4040), 0
local SKIN = { rock = "band", shore = "band_foot" }
local PIECES = { "Anchor", "Bollard", "Boulder1", "Boulder2", "Boulder3", "Boulder4", "BrowRope", "ColourMast", "Crag3", "Crag4", "CrewChest", "CrowsNest", "HangRock1", "HangRock2", "HangingLamp", "HearthRing", "HullBench", "LampPost", "MarkStone", "MastStair", "MouthArch", "NetFrame", "OldShelf", "PierBay", "RockStep1", "RockStep3", "RopeCoil", "RowBoat", "SeaBarrel", "SeaCrate", "SeaSack", "Stack", "StairDoor", "hearth-spur.BackWall", "hearth-spur.Cave", "hearth-spur.CaveFloor", "hearth-spur.Chimney", "hearth-spur.Cliff1", "hearth-spur.Cliff2", "hearth-spur.Cliff3", "hearth-spur.Stream", "hearth-spur.Top1", "hearth-spur.Top2", "hearth-spur.Top3", "hearth-spur.Top4" }
local LAY = [[
21 0 0 0 0 1 0 0 0
10 -206 -206 0 4 0.8 0 0 0
10 300 -150 0 50 0.8 0 0 0
10 316 40 0 94 0.9 0 0 0
9 -330 -176 0 -30 0.9 0 0 0
32 338 -136 0 20 0.92 0 0 0
32 392 -88 0 130 0.55 0 0 0
32 -112 -176 0 70 0.4 0 0 0
28 -124 -206 0.4 14 1 0 0 0
15 -126 -204 7.5 0 1.8 0 0 12
16 0 -6 14.2 8 1 0 0 0
11 34 26 14.8 -28 1 0 0 0
23 -42 62 14.8 20 1 0 0 0
19 58 60 14.8 -34 1 0 0 0
33 -38 160 47 0 1 0 0 0
20 80 4 62 0 1 0 0 0
12 80.4 4 150 0 1 0 0 0
7 -30 -172 149 0 1 0 0 0
8 -98 -150 6.12 -14 0.95 0 0 0
8 98 -150 66 194 0.95 0 0 0
17 -13.5 -9 14.27 -78 1 0 0 0
17 4 -19.5 13.88 8 1 0 0 0
17 13 2 14.31 110 1 0 0 0
30 38 34 14.76 10 1.1 0 0 0
29 44 30 14.62 0 1.2 0 0 0
31 28 31 14.99 40 1 0 0 0
29 -50 58 14.65 20 1.15 0 0 0
22 -66 -60 14.04 35 1.1 0 0 0
30 -52 -94 9.1 20 1.15 0 0 0
29 -56 -90 9.74 0 1.2 0 0 0
28 58 -138 8.17 64 1 0 0 0
1 -70 -132 5.52 30 1.5 0 0 0
24 -42 -176 0.9 270 1 0 0 0
24 -42 -192 0.9 270 1 0 0 0
24 -42 -208 0.9 270 1 0 0 0
24 -42 -224 0.9 270 1 0 0 0
24 -42 -240 0.9 270 1 0 0 0
24 -42 -256 0.9 270 1 0 0 0
24 -42 -272 0.9 270 1 0 0 0
18 -37 -192 4.3 0 1 0 0 0
15 -34.3 -192 14.15 0 1.3 0 0 12
18 -47 -264 4.3 180 1 0 0 0
15 -49.7 -264 14.15 0 1.3 0 0 12
2 -37.2 -206 4.4 0 1 0 0 0
2 -46.8 -232 4.4 0 1 0 0 0
2 -37.2 -256 4.4 0 1 0 0 0
2 -37.2 -272 4.4 0 1 0 0 0
27 -38.6 -242 4.55 0 1 0 0 0
30 -45.4 -216 4.5 14 1.1 0 0 0
18 -60 100 15.66 -59 1 0 0 0
15 -58.61 97.68 25.51 0 1.3 0 0 -1
18 72 110 55.42 -123.2 1 0 0 0
15 70.52 107.74 65.27 0 1.3 0 0 -1
13 -52 40 116.76 0 1.15 0 0 0
13 30 70 115.08 80 1.3 0 0 0
14 -20 96 111.53 30 1.1 0 0 0
13 -20 -58 127.11 200 0.9 0 0 0
14 34 -10 124.87 70 1.1 0 0 0
13 50 118 93.81 150 1 0 0 0
14 -70 -34 111.52 10 1 0 0 0
13 14 14 124.78 20 0.8 0 0 0
26 38.79 107.97 15.13 -51.3 1.624 0 0 0
26 73.05 -30.52 13.54 -80.9 1.9 0 0 0
26 63 -109.95 6.51 266.1 1.9 0 0 0
26 53.1 -124.22 5.35 258 1.9 0 0 0
26 78.21 48.9 13.63 -63.8 1.9 0 0 0
26 58.78 87.98 14.26 -44.1 1.783 0 0 0
26 10.52 127.04 14.9 -13.8 1.449 0 0 0
26 73.01 -44.75 13.28 268.7 1.9 0 0 0
26 73.2 26.08 13.9 243.2 1.9 0 0 0
25 -71.05 69.48 14.43 75.7 0.784 0 0 0
26 58 -140 3.91 -87.6 1.9 0 0 0
26 68.05 -89.47 9.28 257.6 1.9 0 0 0
26 -47.48 117.42 14.94 34.5 1.283 0 0 0
26 73.01 75.19 14.14 268.6 1.895 0 0 0
26 -61.68 103.1 14.94 52.5 1.103 0 0 0
25 -71.06 84.42 14.12 80.1 1.07 0 0 0
26 68.06 -15.6 13.45 -73.5 1.9 0 0 0
26 68.05 -69.43 12.98 263.1 1.9 0 0 0
26 68.21 11.09 13.56 243 1.9 0 0 0
26 24.66 117.32 15.03 -20.8 1.53 0 0 0
26 -14.02 127 15.15 -1.3 1.376 0 0 0
3 -50.05 98.29 14.54 273.9 0.899 0 0 0
5 -6.17 54.01 14 135.2 0.509 0 0 0
5 60.07 -187.68 65.35 20.9 0.653 0 0 0
5 100.84 -123.56 65.06 339.9 0.555 0 0 0
3 7.75 50.44 13.54 251.9 0.858 0 0 0
5 -105.27 95.76 35.41 280.7 0.593 0 0 0
3 -18.44 26.5 14.05 9.1 0.52 0 0 0
6 -105.28 23.01 20.29 290.4 0.422 0 0 0
5 -63.64 154.78 45.61 94.2 0.487 0 0 0
3 -46.16 -44.37 13.49 3.7 0.316 0 0 0
4 13.24 -57.98 13.05 290.8 0.768 0 0 0
4 -18.48 -179.63 -7.52 254.7 0.532 0 0 0
3 24.48 107.22 14.94 151.1 0.709 0 0 0
4 96.98 -5.29 61.54 285.3 0.706 0 0 0
3 13.94 89.3 14.52 65.1 0.468 0 0 0
5 21.32 -161.94 -1.29 100 0.507 0 0 0
5 -53.84 -106.91 6.6 95 0.584 0 0 0
3 7.21 161.62 48.36 302 0.601 0 0 0
5 -53.45 -137.92 3.71 14.5 0.804 0 0 0
3 -46.74 -63.65 13.83 23 0.32 0 0 0
5 -7.59 -93.94 8.61 124.8 0.612 0 0 0
5 -81.96 4.2 13.66 94.9 0.791 0 0 0
3 -30.72 69.07 14.41 115.6 0.634 0 0 0
5 53.82 -168.21 -3.49 108.9 0.541 0 0 0
5 -89.48 -6.44 14 59 0.486 0 0 0
4 -102.79 89.92 33.92 313.5 0.888 0 0 0
5 29.06 92.86 14.86 263.9 0.87 0 0 0
3 96.35 -180.46 65.69 2.4 0.306 0 0 0
3 13.42 -119.78 5.09 278.2 0.826 0 0 0
3 -80.48 -57.26 13.42 336.4 0.592 0 0 0
3 -59.92 -75.55 11.46 245.7 0.766 0 0 0
5 -57.91 91.61 14.92 18.7 0.396 0 0 0
3 -64.2 43.28 14.07 54.1 0.516 0 0 0
5 5.14 -80.77 10.2 176.4 0.842 0 0 0
3 -15.42 96.67 14.97 115.3 0.842 0 0 0
3 61.29 -88.27 9.36 301 0.503 0 0 0
3 -91.36 -96.21 8.01 282.4 0.855 0 0 0
6 70.24 -158.15 65.47 95.2 0.528 0 0 0
6 12.13 48.17 14.08 151.4 0.339 0 0 0
4 31.58 146.55 50.22 225.3 0.642 0 0 0
5 -78.75 -109.35 6.65 347.7 0.644 0 0 0
5 -21.08 -179 -7.33 132.8 0.538 0 0 0
6 -33.38 99.52 15.08 93.2 0.555 0 0 0
4 -89.94 -18.21 13.18 87.9 0.738 0 0 0
5 13.88 101.43 15.08 142.5 0.645 0 0 0
5 -1.13 70.1 14.03 107.2 0.583 0 0 0
3 -125.57 29.63 142.43 255.7 0.656 0 0 0
3 -178.95 68.41 141.56 300 1.697 0 0 0
4 -197.77 13.14 155.45 132.4 1.217 0 0 0
4 218.94 -94.82 76.68 281.4 1.604 0 0 0
6 -159.84 -20.52 141.96 0.2 1.183 0 0 0
6 188.65 -130.21 90.27 1.2 0.889 0 0 0
4 224.93 186.67 78.59 18.2 1.064 0 0 0
6 21.66 -28.1 155.65 110.6 1.217 0 0 0
6 -8.55 21.86 156.22 258.6 0.954 0 0 0
4 59.98 -102.85 147.08 71.6 1.359 0 0 0
4 67.83 109.06 145.12 147.1 1.336 0 0 0
6 235.53 160.21 71.61 109 1.19 0 0 0
4 208.36 51.91 85.42 42.6 0.689 0 0 0
4 -10.38 -57.96 168.2 273.4 0.701 0 0 0
6 -96.67 184.83 182.28 105.2 1.397 0 0 0
4 -180.81 -27 143.74 5.2 1.22 0 0 0
3 -168.94 -96.36 141.96 93.1 0.876 0 0 0
4 -76.24 186.26 182.06 73.1 1.715 0 0 0
3 -21.3 45.51 154.32 345.4 0.952 0 0 0
4 40.14 177.57 155.38 233.1 0.951 0 0 0
4 17.75 127.66 155.85 291.7 0.784 0 0 0
3 186.5 -134.14 90.61 172.2 1.642 0 0 0
3 -213.23 -62.07 182.33 358.4 0.72 0 0 0
4 -56.33 90.97 155.14 48.2 0.891 0 0 0
3 229.75 159.9 75.7 195.4 0.629 0 0 0
3 115.13 -42.51 133.07 96.9 0.566 0 0 0
6 26.58 151.48 156.32 218.9 0.525 0 0 0
6 -88.23 12.97 156.33 176.4 0.551 0 0 0
3 127.01 -40.56 129.02 42.3 1.229 0 0 0
6 -44.25 -48.21 166.28 215 0.803 0 0 0
3 -227.68 29.83 180.46 12.3 1.44 0 0 0
3 173.11 148.63 105.61 305.9 0.941 0 0 0
3 -139.08 -80.27 140.87 128.3 1.425 0 0 0
3 -246.9 168.41 238.07 95.5 0.921 0 0 0
18 97 24 61.28 200 1 0 0 0
15 94.46 23.08 71.13 0 1.3 0 0 12
18 -18 150 47.62 200 1 0 0 0
15 -20.54 149.08 57.47 0 1.3 0 0 12
15 83.6 -1.9 247 0 1.8 0 0 12
18 58 -22 150.6 40 1 0 0 0
15 60.07 -20.26 160.45 0 1.3 0 0 12
18 -14 -140 153 60 1 0 0 0
15 -12.65 -137.66 162.85 0 1.3 0 0 -1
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
for _, f in { { 0, -6, 16, 48 } } do -- fires that belong to no lamp: x, y, z, range, green?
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
