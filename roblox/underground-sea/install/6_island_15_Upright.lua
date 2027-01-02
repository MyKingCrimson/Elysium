-- Elysium, the underground sea: The Upright. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "Upright", "The Upright", Vector3.new(-2200, -3000, -900), 0
local SKIN = { rock = "crag", shore = "crag_foot", shingle = "gravel" }
local PIECES = { "Anchor", "Boulder1", "Boulder2", "Boulder3", "Boulder4", "DryLamp", "Gangway", "HangingLamp", "Heap2", "LampHook", "Landing", "LongRungs", "RockStep1", "RockStep2", "RockStep3", "RopeCoil", "RowBoat", "SeaBarrel", "SeaChest", "SeaCrate", "ShipCog", "SparRag", "SternFloor", "TornRope", "Weed", "upright.FringeRock", "upright.GroundBow", "upright.GroundRock", "upright.Mark" }
local LAY = [[
21 0 0 9 0 1 -7 76 0
11 26.6 0 6.4 0 1 0 0 0
12 22.1 -4.2 7 0 1.05 0 0 0
23 5.52 2.07 62.23 0 0.95 0 0 0
6 12.92 8.57 62.03 20 1.35 0 0 0
7 44.5 3 10 3 1 0 -8 0
19 17.62 1.1 -24.74 20 1.1 14 0 0
17 121 -46 0.8 -38 1 0 0 0
18 89 14 6.12 0 1 0 0 0
20 94 11 5.96 24 1 0 0 0
16 72 1 12.87 0 1 0 0 0
8 76.5 17 14.24 0 1.4 0 0 12
10 72.5 17 13.64 0 1.3 0 0 0
22 66 32 -3 200 0.8 58 0 0
9 34 -40 -40 20 1.3 0 0 0
1 98 20 -6.1 40 1.1 70 0 0
5 53.85 -2.43 2.99 138 0.868 0 0 0
2 104.88 5.19 -5.44 359.7 1.087 0 0 0
3 73.74 19.72 -0.99 161.5 1.219 0 0 0
4 86.89 26.67 -9.8 288 0.956 0 0 0
3 57.1 -8.37 -2.95 242.8 1.116 0 0 0
4 68.87 -15.67 -0.34 249.2 1.072 0 0 0
2 95.75 27.17 -12.45 137 1.142 0 0 0
14 104 26 -17.14 40 1.1 0 0 0
15 70 -34 -36.35 190 1 0 0 0
13 118 6 -25.38 80 0.9 0 0 0
25 11.57 17.12 37.41 151.3 1.884 0 0 0
25 24.94 -15.28 13.93 356 1.263 0 0 0
25 14.55 19.98 16.15 26.5 2.201 0 0 0
25 18.73 -15.61 16.93 92.9 1.688 0 0 0
25 12.08 18.64 27.11 100.3 1.626 0 0 0
25 10.71 -9.41 48.41 123 2.299 0 0 0
25 17.42 20.58 13.98 240.1 2.202 0 0 0
25 18.11 -12.06 38.08 213.9 2.032 0 0 0
25 15.35 18.89 30.22 2.1 1.055 0 0 0
25 12.75 -10.32 44.94 17.6 1.304 0 0 0
25 17.28 19.54 26.47 131.9 1.583 0 0 0
25 21.9 -14.35 24.04 135.3 1.989 0 0 0
25 14.74 17.74 37.09 313.6 1.707 0 0 0
25 20.07 -14.78 21.79 177.9 1.071 0 0 0
25 11.82 14.32 49.23 299.9 1.028 0 0 0
25 18.25 -14.01 28.56 262.6 1.735 0 0 0
25 14.52 19.02 27.36 89.3 1.774 0 0 0
25 17.86 -14.82 23.36 268.7 2.337 0 0 0
25 12.02 16.91 38.47 16.8 1.023 0 0 0
25 17.73 -10.93 41.96 248.3 1.349 0 0 0
25 9.84 14.27 47.71 180.6 1.769 0 0 0
25 15.57 -13.7 32.41 332.1 1.282 0 0 0
25 14.1 19.63 20.01 116.6 1.13 0 0 0
25 21.02 -15.76 12.97 0 1.085 0 0 0
25 11.87 16.04 41.78 353.2 2.247 0 0 0
25 16.77 -11.09 41.73 36.6 2.196 0 0 0
25 14.76 18.28 34.72 225.3 1.71 0 0 0
25 16.76 -9.33 47.72 173.9 1.543 0 0 0
25 17.71 20.52 11.45 150.7 1.523 0 0 0
25 13.2 -12.97 35.84 82.6 1.087 0 0 0
25 13.39 18.88 28.15 56.1 2.286 0 0 0
25 14.47 -10 45.85 40.8 1.574 0 0 0
25 13.07 19.76 16.83 334.8 1.958 0 0 0
25 15.34 -11.42 40.73 321.3 2.33 0 0 0
24 15.66 -11.81 43.82 10 1 0 0 0
24 16.8 20.02 25.56 200 1.3 0 0 0
24 16.28 18.85 35.73 160 0.8 0 0 0
24 22.8 -14.89 16.75 -30 1.2 0 0 0
24 11.98 11.93 57.33 80 1.5 0 0 0
24 15.92 -6.43 54.19 20 1.2 0 0 0
8 19.15 9.04 18.17 0 1.5 0 0 60
26 0 0 0 0 1 0 0 0
27 0 0 0 0 1 0 0 0
28 0 0 0 0 1 0 0 0
29 0 0 0 0 1 0 0 0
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
