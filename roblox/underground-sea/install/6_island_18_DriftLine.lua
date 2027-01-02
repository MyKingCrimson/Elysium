-- Elysium, the underground sea: The Drift Line. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "DriftLine", "The Drift Line", Vector3.new(5100, -3000, 2600), 0
local SKIN = {  }
local PIECES = { "Flotsam", "Gangway", "HangingLamp", "Heap1", "Heap2", "Heap3", "HullBow", "HullRibs", "LampPost", "Rag", "RopeCoil", "RowBoat", "SalvorsHut", "SeaBarrel", "SeaCrate", "ShellPale", "ShellRust", "ShellTar", "SparBare", "SparRag", "Tangle", "Wrack1", "Wrack2" }
local LAY = [[
8 26 14 -17 12 2 7 0 0
7 -4 -46 -9.4 -16 1 8 -13 0
6 44 -26 -1 30 1.1 0 0 0
5 -24 -22 -0.6 200 1.2 0 0 0
4 86 -18 -0.6 90 1.3 0 0 0
20 70 20 -6 120 0.9 24 0 0
22 -215 -46 0 20.7 1 0 0 0
23 -178 -32 0 19.4 1 0 0 0
22 -141 -20 0 15.1 1 0 0 0
23 -104 -12 0 10.9 1 0 0 0
22 -68 -6 0 7.1 1 0 0 0
23 -32 -3 0 4.8 1 0 0 0
18 -128 16 -7.5 40 0.8 34 0 0
17 -262 10 -5 -10 0.9 -28 12 0
16 118 18 -3.4 20 0.9 168 0 0
12 -196 -66 0.6 20 1 0 0 0
4 126.98 51.87 5.14 283 0.719 12.2 0 0
21 88.2 0.22 9.69 327.3 1.035 -13.8 0 0
5 79.12 61.18 7.08 147.8 1.119 3.2 0 0
21 89.65 -3.14 -0.2 19.6 0.652 -5.6 0 0
21 69.75 -13.06 -8.06 270.3 0.806 -10 0 0
4 -50.76 -39.1 26.93 111.8 1.14 1.1 0 0
10 116.92 46.14 -1.32 158 0.612 -7.7 0 0
4 -78.84 2.05 16.4 348.7 0.859 -7.6 0 0
21 104.78 60.32 3.63 155.2 0.796 12.1 0 0
5 33.49 -12.41 17.94 350.9 0.95 -3 0 0
21 65.87 -21.58 22.45 33.8 0.733 1.7 0 0
19 21.61 28.69 26.91 188.2 0.626 74.3 0 0
21 145.16 14.08 5.91 304.7 0.925 1.3 0 0
4 -37.26 -19.97 13.29 281.1 0.644 10.7 0 0
10 100.09 38.79 26.27 20.3 1.117 -6.9 0 0
4 -9.9 24.15 0.42 203.9 0.646 -4.1 0 0
21 -45.78 -32.4 0.01 30.9 0.609 12.6 0 0
5 -15.4 39.43 1.08 59.1 0.653 -13.1 0 0
21 -29.2 17.46 2.99 301.6 1.093 12.3 0 0
19 112.26 45.97 1.8 130.7 0.628 69.5 0 0
21 -7.73 23.76 11.07 335.9 0.629 3.5 0 0
4 107.82 9.36 6.59 285.3 1.064 -9.1 0 0
10 30.82 24.11 29.32 260.8 1.053 -9.7 0 0
4 -76.69 -38.2 5.27 53.6 0.824 -0.1 0 0
21 -61.06 -44.99 20.12 272.6 0.702 18.5 0 0
5 -49.73 -30.67 -0.57 124.4 1.111 7.9 0 0
21 -55.23 -41.92 0.74 142.2 0.925 -18.3 0 0
19 -79.3 16.71 14.06 230 0.738 71.4 0 0
21 -60.51 -43.55 5.64 139.4 1.074 -16.5 0 0
4 24.01 28.81 32.54 350.2 0.868 13.1 0 0
10 55.48 38.22 17.9 7.6 0.835 -4.5 0 0
4 -68.04 -47.01 15.06 32.1 0.833 5.3 0 0
21 34.21 -1.9 24.85 166.8 0.801 18.8 0 0
5 66.44 35.54 8.09 44.2 0.916 -15.2 0 0
21 76.69 47.53 2.63 25.4 1.027 3.6 0 0
19 -11.95 30.5 2.86 231.9 0.832 66.4 0 0
21 -5.04 -13.23 23.91 280.6 0.696 2 0 0
10 87.93 5.68 7.56 218.9 0.94 -10.3 0 0
4 55.47 -16.93 25.41 231.9 1.08 8.7 0 0
21 62.64 -4.9 17.01 336.7 0.853 -12.9 0 0
5 81.94 38.07 11.64 76.9 0.74 11.5 0 0
21 -21.54 19.53 23.35 116.6 0.994 -14 0 0
19 -34.47 -33.12 11.72 1.8 0.97 70.9 0 0
21 33.16 33.47 29.18 259.7 0.628 14.2 0 0
4 87.8 45.84 27.66 147.6 0.608 -5.9 0 0
10 48.95 -20.78 7.27 15.6 1.138 3.4 0 0
4 123.38 65.37 15.18 142.7 1.075 -2.6 0 0
21 -72.64 -45.82 6.88 267.3 0.77 18.5 0 0
5 99.43 1.87 21.91 131.3 0.721 -17.1 0 0
21 6.95 28.62 -0.17 217.3 0.998 -16.1 0 0
19 87.73 55.25 26.9 323.2 1.126 74.6 0 0
21 100.65 -10.54 17.45 81.8 0.997 5.8 0 0
4 143.28 6.42 18.8 135.6 0.999 -18.3 0 0
10 -52.57 -35.23 15.29 301.7 0.646 -14.2 0 0
4 -19.78 13.25 25.15 344.3 1.115 6 0 0
21 117.77 52.97 19.99 250.1 0.863 15.8 0 0
18 -37.13 22.44 5.78 80 0.7 40 0 0
17 75.84 -8.84 3.17 100 0.75 -50 0 0
18 112.67 48.73 17.2 30 0.6 120 0 0
22 0.48 12.79 -0.4 115.6 0.978 0 0 0
1 104.65 16.06 -0.4 27.4 0.805 0 0 0
23 32.08 23.44 -0.4 28 0.605 0 0 0
4 127.18 -41.06 -0.4 55.2 0.663 0 0 0
1 -63.43 -21.33 -0.4 8.7 0.967 0 0 0
21 126.6 11.82 -0.4 146.9 0.817 0 0 0
22 146.63 15.88 -0.4 135 0.649 0 0 0
1 -127.39 0.79 -0.4 271.9 0.912 0 0 0
23 124.12 -46.51 -0.4 226 0.605 0 0 0
4 24.03 11.89 -0.4 304.9 0.715 0 0 0
1 115.06 20.52 -0.4 70.1 0.774 0 0 0
21 146.56 22.61 -0.4 215.3 0.641 0 0 0
22 141.46 -37.79 -0.4 70.9 0.617 0 0 0
1 -74.16 27.45 -0.4 23.2 0.629 0 0 0
23 68.57 -39.89 -0.4 208.4 0.753 0 0 0
4 60.95 14.32 -0.4 183.1 0.864 0 0 0
1 144.73 -44.18 -0.4 218.7 0.723 0 0 0
21 -104.74 17.97 -0.4 212.8 0.702 0 0 0
22 114.19 -25.23 -0.4 129.7 0.994 0 0 0
1 -99.03 -48.08 -0.4 358.3 0.934 0 0 0
23 -78.15 -25.62 -0.4 131 0.726 0 0 0
4 0.51 -18.21 -0.4 324.8 0.653 0 0 0
1 -60.49 -40.31 -0.4 140.6 0.979 0 0 0
21 -70.7 26.96 -0.4 277.3 0.936 0 0 0
22 -8.1 29.47 -0.4 325.3 0.665 0 0 0
1 107.05 -30.83 -0.4 231.6 0.851 0 0 0
23 96.61 -32.38 -0.4 157.1 0.712 0 0 0
4 28.42 30.36 -0.4 260.1 0.791 0 0 0
1 -57.62 -33.11 -0.4 71.9 0.701 0 0 0
21 -110.64 -30.95 -0.4 280.1 0.959 0 0 0
22 -39.76 -20.67 -0.4 340.9 0.641 0 0 0
1 113.19 -28.12 -0.4 106.1 0.738 0 0 0
23 62.6 -42.7 -0.4 117.7 0.687 0 0 0
4 -41.49 8.24 -0.4 259.4 0.765 0 0 0
1 36.31 23.62 -0.4 23.9 0.707 0 0 0
21 -62.51 29.22 -0.4 93.8 0.978 0 0 0
22 -165.51 3.1 -0.4 257.8 0.842 0 0 0
1 -75.91 -35.28 -0.4 256.7 0.605 0 0 0
23 -118.24 2.41 -0.4 141.2 0.841 0 0 0
4 62.25 15.46 -0.4 80.6 0.865 0 0 0
1 143.03 -35.24 -0.4 343.5 0.827 0 0 0
21 10.46 -42.15 -0.4 179.4 0.983 0 0 0
22 -117.68 11.09 -0.4 295.6 0.983 0 0 0
1 -140.45 18.01 -0.4 242 0.63 0 0 0
23 -132.37 16.8 -0.4 99.8 0.73 0 0 0
4 -103.72 -49.51 -0.4 241 0.651 0 0 0
9 -37 -15 1 -60 1.25 0 0 0
3 -35.3 -18 13.2 0 1.7 0 0 330
9 30 -9 24 -80 1.2 8 0 0
3 30.6 -12.4 36 0 1.6 0 0 260
1 159.32 -9.53 0 326.3 1.001 0 0 0
14 -428.13 -19.72 -1.9 247.1 1.038 10.3 0 0
22 -435.16 50.6 0 314.4 0.931 0 0 0
14 -709.99 184.73 -1.9 229.1 0.881 65.9 0 0
1 -338.34 -55.6 0 353.1 1.133 0 0 0
15 288.09 -30.55 -1.9 217.2 1.022 -3 0 0
1 -452.51 34.02 0 99.1 0.85 0 0 0
14 -300.06 -36 -1.9 163.2 0.972 9.9 0 0
22 -832.58 80.76 0 214.4 1.11 0 0 0
14 -738.55 41.91 -1.9 50.9 0.902 -2.6 0 0
1 295.75 -26.41 0 206.3 1.08 0 0 0
15 -421.21 -20.02 -1.9 246.1 0.905 -13.7 0 0
1 -784.91 114.89 0 128.5 0.961 0 0 0
14 -765.9 13.28 -1.9 262.1 1.129 -19.2 0 0
22 -692.27 44.32 0 4.5 1 0 0 0
14 243.61 -124.87 -1.9 237.5 0.963 21.3 0 0
1 -404.46 -20.22 0 217.2 1.006 0 0 0
15 -787.02 165.29 -1.9 39.3 1.093 -19.4 0 0
1 -368.29 -53.3 0 30.4 0.983 0 0 0
14 -311.9 -11.92 -1.9 154.4 0.99 41.5 0 0
22 149.87 -50.38 0 345.1 0.862 0 0 0
14 -441.08 -20.78 -1.9 160 0.955 3.7 0 0
1 -756.5 11.41 0 88.9 1.086 0 0 0
15 -366.99 -8.02 -1.9 259.4 0.859 50.4 0 0
1 -627.93 -25.93 0 29.4 1.121 0 0 0
14 280.41 -32.96 -1.9 287.9 0.997 33.6 0 0
22 -296.03 -14.5 0 236.7 1.014 0 0 0
14 -329.61 -32.17 -1.9 135.4 1.013 66.4 0 0
1 -468.64 -4.04 0 230.2 1.11 0 0 0
15 -835 60.94 -1.9 0.4 1 52.9 0 0
1 207.34 -60.58 0 283.7 0.955 0 0 0
14 -285.93 -18.62 -1.9 93.8 0.98 20.1 0 0
22 -823.73 110.35 0 270.1 0.967 0 0 0
14 -485.38 33.66 -1.9 216.2 0.885 -5.1 0 0
1 -466.99 -23.53 0 38.5 1.126 0 0 0
15 180.13 -6.54 -1.9 156.6 1.111 52.8 0 0
1 -414.98 -22.45 0 300.6 1.025 0 0 0
14 -586.25 127.74 -1.9 125.3 1.038 -6.9 0 0
22 -689.57 51.19 0 77.6 1.067 0 0 0
14 -575.63 69.2 -1.9 169.4 1.037 69.9 0 0
1 160.78 -109.75 0 222.1 0.914 0 0 0
15 -673.5 68.24 -1.9 345.6 1.033 64 0 0
1 -699.27 194.74 0 136.8 1.079 0 0 0
14 -574.79 20.74 -1.9 124.8 1.137 44.7 0 0
22 -653.09 37.13 0 121.8 0.899 0 0 0
14 163.55 -115.11 -1.9 11.3 0.932 13.8 0 0
14 -150 -14 1.2 30 1 0 0 0
14 -92 -15 1.2 100 1 0 0 0
14 -60 -10 1.2 200 1 0 0 0
14 -206 -50 1.2 10 1 0 0 0
13 24.26 -57.23 19.54 -16 1 0 -13 0
15 15.07 -46.3 17.54 20 1 0 0 0
15 11.62 -44.25 16.58 50 1 0 0 0
11 13.06 -62.2 15.82 0 1 0 0 0
3 29.01 -62.84 28.65 0 1.5 0 0 12
2 -15.61 -45.57 8.32 -16 1.05 0 18 0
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
