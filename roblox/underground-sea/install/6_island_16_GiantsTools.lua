-- Elysium, the underground sea: The Giant's Tools. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "GiantsTools", "The Giant's Tools", Vector3.new(-3900, -3000, 1200), 0
local SKIN = { rock = "crag", shore = "crag_foot", shingle = "gravel" }
local PIECES = { "Boulder2", "Boulder3", "Chisel", "Gangway", "GreatAnvil", "Hammer", "HangingLamp", "LeeRope", "LookPost", "Mussels", "NetRack", "RopeCoil", "RowBoat", "SeaBarrel", "SeaSack", "ShoreFire", "giants-tools.FringeShoal", "giants-tools.GroundFeet", "giants-tools.GroundShoal" }
local LAY = [[
5 0 0 0 0 1 0 0 0
3 0 0 0 0 1 0 0 0
4 -37.5 -6.2 65.8 0 1 0 0 0
16 10 -7 66 20 1.5 0 0 40
6 98 -46 0 8 1.05 -4 3 0
9 28 6 66 30 1 0 0 0
8 30 -13 65.6 -60 1 0 0 0
13 -150 -41 0.8 52 1 0 0 0
14 -132 -30 4 10 1 0 0 0
11 -121 -27 3.48 30 0.9 0 0 0
7 23.4 3.4 73.4 0 1.4 0 0 12
13 46 16 0.7 100 1 0 0 0
15 18 -13 66 40 1 0 0 0
12 24 -10 66 0 1 0 0 0
10 34.02 -16.48 1.22 27.1 1.002 0 0 0
10 17.95 -19.44 3.8 11.4 1.158 0 0 0
10 32.88 -16.98 5.01 25.5 0.713 0 0 0
10 -31.4 11.6 2.41 220.6 0.733 0 0 0
10 40.99 3.12 4.48 106.7 1.192 0 0 0
10 19.82 -19.35 1.39 12.9 1.053 0 0 0
10 -15.19 19.09 3.94 195.8 0.84 0 0 0
10 19.31 -19.38 5.43 12.5 1.193 0 0 0
10 35.34 -15.77 4.98 29.1 1.054 0 0 0
10 -31.82 -10.72 5.04 -43.1 0.745 0 0 0
10 -26.03 16.47 3.14 207.1 0.939 0 0 0
10 21.77 -19.22 0.67 14.5 0.731 0 0 0
10 34.42 16.28 5.28 152.3 0.766 0 0 0
10 17.05 19.48 1.76 169.4 1.012 0 0 0
10 19.18 -19.39 -0.03 12.4 1.166 0 0 0
10 13.09 -19.57 1.43 7.4 0.795 0 0 0
10 -29.28 -14.32 3.07 -33.1 0.834 0 0 0
10 28.87 18.2 4.1 159 1.036 0 0 0
10 23.36 -19.07 0.82 15.9 1.062 0 0 0
10 38.75 12.66 -0.46 142.4 0.79 0 0 0
10 19.16 -19.39 2.74 12.4 1.008 0 0 0
10 -29.55 -14.07 3.32 -33.8 0.861 0 0 0
10 -10.67 -19.41 -0.41 -12 0.889 0 0 0
10 39.8 10.77 0.25 137 1.152 0 0 0
10 -28.74 -14.79 4.25 -31.9 1.003 0 0 0
10 -30.93 -12.4 4.27 -38.3 1.012 0 0 0
10 88.65 -54.79 2.84 -44.4 0.984 0 0 0
10 84.86 -42.01 3.51 247.5 0.903 0 0 0
10 95.62 -59.58 2.41 -4.4 1.074 0 0 0
10 97.81 -59.08 -0.26 4.1 1.091 0 0 0
10 112.01 -47.46 1.49 78.4 1.066 0 0 0
10 111.22 -49.85 2.49 68.2 0.765 0 0 0
10 100.71 -57.7 4.53 16.3 0.856 0 0 0
10 96.4 -33.7 4.1 191.5 0.958 0 0 0
10 107.01 -36.7 0.67 138.8 0.809 0 0 0
10 92.16 -58.72 2.85 -19.2 0.959 0 0 0
10 84.89 -41.97 1.85 247.3 0.95 0 0 0
10 91.6 -58.31 2.89 -22.2 1.058 0 0 0
10 109.71 -40.97 3.99 111.4 0.945 0 0 0
10 110.73 -42.73 0.25 100.8 1.176 0 0 0
1 -111.48 -31.06 -7.79 183.8 0.989 0 0 0
2 -136.39 -44.67 -9.37 53.4 1.133 0 0 0
17 0 0 0 0 1 0 0 0
18 0 0 0 0 1 0 0 0
19 0 0 0 0 1 0 0 0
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
