-- Elysium, the underground sea: Burning Shore. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "BurningShore", "Burning Shore", Vector3.new(10500, -3000, -5500), 0
local SKIN = { rock = "flow", shore = "flow_foot", shingle = "ash" }
local PIECES = { "Anvil", "Bellows", "Bollard", "Boulder1", "Boulder2", "Boulder3", "Boulder4", "Brake", "CrustBridge", "ForgeArch", "ForgeHall", "GlassTeeth1", "GlassTeeth2", "GlassTeeth3", "HangingLamp", "Hearth", "HullBench", "LampPost", "LavaRun1", "LavaRun2", "Lobe1", "Lobe2", "Lobe3", "MouthLip", "OreCopper", "OreIron", "OreSilver", "OreSled", "PierBay", "Plates", "QuenchTub", "RopeCoil", "SeaBarrel", "SeaCrate", "SeaSack", "SkyPost", "ToolRack", "Tube", "burning-shore.Fringe1", "burning-shore.Fringe2", "burning-shore.Fringe3", "burning-shore.Fringe4", "burning-shore.Fringe5", "burning-shore.Fringe6", "burning-shore.Ground1", "burning-shore.Ground2", "burning-shore.Ground3", "burning-shore.Ground4", "burning-shore.Ground5", "burning-shore.Ground6", "burning-shore.Mountain", "burning-shore.OldFlows" }
local LAY = [[
19 0 0 0 0 1 0 0 0
20 0 0 0 0 1 0 0 0
9 28 142.1 94.6 -174.2 1 0 -12.6 0
10 -34 18 16 0 1 0 0 0
11 -34 18 16 0 1 0 0 0
16 -34 56 16 0 1 0 0 0
1 -24 38 16.1 20 1.15 0 0 0
1 -45 34 16.1 200 1 0 0 0
2 -55 55 16.1 180 1 0 0 0
31 -52 30 16.1 0 1 0 0 0
37 -56 44 16.1 90 1 0 0 0
34 -13 34 16.1 12 1.2 0 0 0
33 -13 41 16.1 0 1.2 0 0 0
15 -52 14 37 0 1.6 0 0 12
15 -16 14 37 0 1.6 0 0 12
23 -34 88 62 0 1.7 0 0 0
21 -92 62 24 -26 1.35 0 0 0
23 -82 92 44 -12 1.2 0 0 0
21 -6 96 58 6 1.2 0 0 0
22 -34 52 63 4 1.6 0 0 0
22 -98 34 12 -20 1.2 0 0 0
23 315.46 -0.39 5.59 13.7 0.954 0 0 0
22 96.2 -11.7 2.08 11.8 0.938 0 0 0
23 -184.95 16.88 35.12 14.5 1.12 0 0 0
21 237.27 7.12 5.55 -13.4 1.262 0 0 0
22 279.83 3.53 6.11 -20 1.217 0 0 0
22 -227.35 28.35 42.51 -16.6 1.224 0 0 0
22 57.01 -22.15 0.4 0.7 1.208 0 0 0
23 -316.16 0.04 3.81 -3.7 1.117 0 0 0
21 118.87 19.5 4.86 -10.7 0.986 0 0 0
22 -160.63 -30.24 3.77 -7.2 1.048 0 0 0
23 178.8 19.63 4.66 -6.2 1.274 0 0 0
23 149.42 -18.59 2.17 -3.4 1.09 0 0 0
21 285.44 38.28 32.79 -12 1.114 0 0 0
23 223.08 41.15 16.9 6.7 0.921 0 0 0
23 -200.09 -27.29 3.85 14.6 0.952 0 0 0
22 -347.95 -19.34 2.19 3.3 1.094 0 0 0
22 159.19 50.61 30.08 -8.2 1.024 0 0 0
13 -222 284 203.12 -8 1.955 -10 8 0
12 -196 276 200.55 24 1.495 -14 11.2 0
14 -246 290 204.14 10 1.38 -6 4.8 0
14 -196 196 191.15 30 0.805 -12 9.6 0
13 66 300 211.08 12 2.185 -9 7.2 0
12 44 290 222.62 -20 1.38 -16 12.8 0
14 96 306 221.97 6 1.495 -6 4.8 0
13 262 284 177.83 16 1.725 -12 9.6 0
12 288 276 191.79 -14 1.38 -8 6.4 0
25 150 72 78.57 149.3 1.369 0 0 0
26 92 142 93.89 12.7 1.489 0 0 0
27 20 158 106.3 233.5 1.386 0 0 0
25 -82 170 179.21 213.9 1.164 0 0 0
26 -160 186 193.36 2.1 1.491 0 0 0
28 112 62 42.83 -150 1 0 0 0
8 92 30 34.5 0 1 0 0 0
8 144 84 68.02 0 1 0 0 0
8 76 146 104.38 0 1 0 0 0
8 -40 158 112.91 0 1 0 0 0
38 0 0 0 0 1 0 0 0
15 -169.58 140.67 89.67 0 1.1 0 0 26
15 -193.33 112.36 75.6 0 1.2 0 0 12
24 -128.68 -3.08 10.43 5.4 1 0 0 0
32 -121 162 127.11 0 1 0 0 0
30 90.19 252.14 184.57 -211.4 0.501 -33.6 0 0
30 67.05 224.73 159.97 -226.9 0.73 -34.8 0 0
30 48.24 198.08 132.03 -193.6 0.633 -46.5 0 0
30 42.64 170.69 103.5 -204.3 0.495 -40 0 0
30 30.47 148.02 85.08 -195.5 0.719 -35.3 0 0
30 32.41 124.56 69.85 -166 0.618 -31.2 0 0
30 38.24 106.16 56.64 -159 0.468 -36.2 0 0
30 38.42 90.85 46.24 -200.7 0.681 -28 0 0
30 29.14 76.7 39.12 -223.4 0.57 -17 0 0
5 191.92 -5.83 5.07 125.2 0.721 0 0 0
7 73.18 10.56 5.17 60.7 1.329 0 0 0
4 -180.19 -82.97 2.02 70.2 0.783 0 0 0
6 334.91 -27.35 4.63 142.3 0.908 0 0 0
7 -69.35 -34.96 3.68 250.9 0.676 0 0 0
7 160.99 -36.12 2.66 310.7 1.432 0 0 0
7 255.11 -99.42 -6.4 309.4 1.621 0 0 0
5 316.87 -38.17 4.28 113.4 1.358 0 0 0
7 55.33 2.91 4.15 60.4 0.847 0 0 0
6 295.21 -42.79 4.79 86.3 1.582 0 0 0
5 -179.13 -49.57 4.32 262.3 1.691 0 0 0
6 185.46 -6.36 4.92 48.7 0.512 0 0 0
5 214.69 -82.06 -6.4 336.2 1.408 0 0 0
5 -5.81 -31.5 2.75 57.2 1.464 0 0 0
5 120.65 -30.58 3.27 91.7 1.453 0 0 0
4 141.12 -50.83 1.26 335.1 0.519 0 0 0
4 129.14 -76.58 -6.4 82.1 1.618 0 0 0
6 82.52 -60.23 -6.4 82.2 0.878 0 0 0
4 -59.7 -71.03 -2 60.2 1.294 0 0 0
7 -223.1 -63.43 2.67 303.5 0.652 0 0 0
4 -65.51 -55.26 2.62 245 0.767 0 0 0
5 146.1 -39.62 2.99 301.3 1.365 0 0 0
6 99.71 -23.17 3.46 295.9 0.583 0 0 0
5 -50.23 -77.99 -5.87 22.7 1.18 0 0 0
7 -181.17 -99.97 -5.69 78.1 0.553 0 0 0
4 213.63 -34.62 3.57 28.9 0.525 0 0 0
7 -291.27 -15.24 3.13 185.8 1.483 0 0 0
5 310.8 -91.32 -6.4 27.3 0.606 0 0 0
6 95.66 -14.23 4.62 126.8 1.094 0 0 0
7 -336.7 -61.65 -0.14 93.5 0.761 0 0 0
7 -48.52 -41.48 3.2 239.3 0.505 0 0 0
5 324.47 -76.76 -1.52 351.7 0.99 0 0 0
6 299.96 -93.26 -5.27 18.9 0.755 0 0 0
6 70.65 -56.29 -6.4 50.5 1.653 0 0 0
6 239.69 -46.71 3.76 301.8 0.534 0 0 0
7 204.72 -50.11 2.6 65.9 1.691 0 0 0
4 205.51 -38.36 2.99 96.8 1.405 0 0 0
4 -156.93 -96.58 -6.4 24.8 0.617 0 0 0
7 51.35 -36.78 -1.84 174.7 0.733 0 0 0
5 -0.93 -49.48 -1.32 157 1.455 0 0 0
29 34 -68 0.9 -90 1 0 0 0
29 34 -84 0.9 -90 1 0 0 0
29 34 -100 0.9 -90 1 0 0 0
29 34 -116 0.9 -90 1 0 0 0
29 34 -132 0.9 -90 1 0 0 0
18 39 -78 4.3 0 1 0 0 0
15 41.7 -78 14.15 0 1.3 0 0 12
18 29 -136 4.3 180 1 0 0 0
15 26.3 -136 14.15 0 1.3 0 0 12
3 38.8 -94 4.4 0 1 0 0 0
3 29.2 -112 4.4 0 1 0 0 0
3 38.8 -130 4.4 0 1 0 0 0
34 30.8 -86 4.5 8 1.2 0 0 0
28 52 -34 0.85 70 1 0 0 0
17 -70 8 16 -20 1 0 0 0
35 -78 2 16 30 1.2 0 0 0
33 -82 8 16 0 1.2 0 0 0
18 86 30 30.85 110 1 0 0 0
15 85.08 32.54 40.7 0 1.3 0 0 12
18 -24 162 182.35 -90 1 0 0 0
15 -24 159.3 192.2 0 1.3 0 0 12
18 -112 250 193.48 -60 1 0 0 0
15 -110.65 247.66 203.33 0 1.3 0 0 -1
36 38 268 199.85 -90 1 0 0 0
15 38 263.6 216.05 0 1.7 0 0 60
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
51 0 0 0 0 1 0 0 0
52 0 0 0 0 1 0 0 0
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
for _, f in { { -19, 49, 28, 60 }, { -34, 10, 34, 60 } } do -- fires that belong to no lamp: x, y, z, range, green?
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
