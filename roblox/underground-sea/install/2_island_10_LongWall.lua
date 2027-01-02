-- Elysium, the underground sea: Long Wall's gap. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "LongWall", "Long Wall's gap", Vector3.new(9770, -3000, 3412), 180
local SKIN = { rock = "drape", shore = "crag_foot", shingle = "gravel" }
local PIECES = { "Bollard", "ChainEnd", "Fallen1", "Fallen2", "Fallen3", "GreasePot", "GreatShackle", "Heap1", "Heap2", "Heap3", "HullBow", "RopeCoil", "ShellPale", "ShellRust", "ShellTar", "SparBare", "SparRag", "long-wall.Chain1", "long-wall.Chain2", "long-wall.Chain3", "long-wall.Chain4", "long-wall.CliffEast1", "long-wall.CliffEast2", "long-wall.CliffEast3", "long-wall.CliffWest1", "long-wall.CliffWest2", "long-wall.CliffWest3", "long-wall.LedgeFoot", "long-wall.LedgeRise", "long-wall.LedgeSill" }
local LAY = [[
7 -67.55 5.28 58.18 91.2 1 0 0 0
7 75.53 8.21 63.82 -88.8 1 0 0 0
7 -78.46 39.44 149.46 89.8 1 0 0 0
7 73.34 38.97 132.54 -90.2 1 0 0 0
7 -73.19 69.67 226.72 88.5 1 0 0 0
7 76.89 65.84 249.28 -91.5 1 0 0 0
7 -67.02 15.4 337.4 89.3 1 0 0 0
7 66.49 13.68 318.6 -90.7 1 0 0 0
2 -35.59 5.93 44.85 86.4 0.65 0 0 0
2 29.73 39.11 112.2 252 1.1 0 0 0
2 -57.47 39.38 130.99 57.6 1.75 0 0 0
2 -14.12 68.16 212.56 144 1.5 0 0 0
2 13.94 14.35 293.36 216 1.3 0 0 0
2 -40.03 15.05 310.26 79.2 0.75 0 0 0
2 52.94 66.45 231.51 295.2 0.9 0 0 0
11 22.26 1.12 15.87 62 0.95 8 24 0
15 -9.02 36.23 102.91 12 1.05 28 -14 0
14 11.43 67.51 207.79 160 1.2 -34 16 0
13 -30.63 -2.13 -0.41 -38 0.95 -22 -20 0
10 32.96 39.1 109.85 352.8 1.2 0 0 0
9 -20.5 68.32 210.52 176.4 1.2 0 0 0
9 -2.1 6.62 37.89 225.4 1.2 0 0 0
8 -8.78 14.65 293.69 215.6 1.2 0 0 0
17 -34.86 39.31 119.4 20 1 64 10 0
16 33.78 66.94 222.64 200 1 -70 20 0
16 49.66 7.68 50 120 1 40 60 0
4 -558.1 -14.5 -6 32.1 0.972 13.5 -2.1 0
5 -697.77 -43.47 -6 71 0.968 13.8 -8.1 0
5 -609.96 -25.63 -6 66.5 1.189 -4.5 -1.6 0
3 -473.31 -19.7 -6 0.1 0.707 -0.8 7.3 0
3 -439.62 -28.41 -6 282.5 0.641 6.3 -0.1 0
3 -402.85 -37.54 -6 73.1 0.639 4 -6.3 0
4 -664.45 -38.43 -6 144.6 1.068 -6.6 3.7 0
4 -470.21 -36.93 -6 255 0.386 2.6 -5.1 0
4 -667.52 -17.81 -6 34.6 0.953 10.7 1.8 0
3 -474.85 -7.11 -6 62.9 0.99 3.6 7 0
4 -417.08 -30.21 -6 151.8 0.761 7.3 11 0
3 -575.9 -1.72 -6 283.4 0.55 -10.2 5.6 0
4 587.54 -26.31 -6 216.2 1.162 9.3 -13.2 0
4 716.32 -54.99 -6 106.4 1.297 11.7 7.6 0
5 513.98 -5.32 -6 292.4 1.727 -6.1 7.3 0
3 148.4 -78.45 -6 128.4 0.448 -9.1 1.9 0
3 347.54 -61.02 -6 214.7 0.714 7.5 -13.8 0
4 426.08 -42.32 -6 20.9 1.1 3.8 12.6 0
4 183.6 -72.64 -6 339.9 1.123 -4.1 6.8 0
5 335.38 -58.52 -6 243.8 1.283 -13.8 5.6 0
3 655.54 -36.81 -6 205.1 0.503 8.5 -0.3 0
3 478.91 -35.4 -6 7.1 0.528 -2.3 3.1 0
4 281.16 -60.14 -6 153.9 1.471 -13.2 2.8 0
3 191.74 -89.33 -6 290.4 0.483 13.2 -5.3 0
3 494.38 -16.28 -6 23 0.807 -2.5 -13.2 0
3 123.07 -49.56 -6 316.8 1.045 11.7 -0.6 0
5 403.86 -40.94 -6 123.5 1.275 -3 -10.4 0
5 310.13 -47.62 -6 139.4 1.004 5.8 14 0
4 167.94 -77.01 -6 245.5 0.622 -2.2 12.1 0
6 -73.14 -11.72 44 30 1 0 0 0
1 -285.86 -48.56 5 0 1 0 0 0
12 -268.28 -37.87 5 0 1 0 0 0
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
