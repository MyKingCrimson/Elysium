-- Elysium, the underground sea: The Low Roof. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "LowRoof", "The Low Roof", Vector3.new(-9820, -3000, -5000), 0
local SKIN = { rock = "wetrock", shore = "wetrock_foot" }
local PIECES = { "CutterFloor", "DropRope", "Gangway", "HangingLamp", "LongLadder", "RoofRock", "RowBoat", "Scar", "SeaBarrel", "SeaCrate", "SeaSack", "ShipCog", "SilkRack", "SparBare", "SparRag", "SplitCollar", "Worms1", "Worms2" }
local LAY = [[
6 0 0 0 0 1 0 0 0
12 0 0 -7.8 0 1 3 0 0
1 17 0.3 44 0 1 0 0 0
5 25.4 -6.1 8.9 0 1 0 0 0
16 18 0 68.27 0 1 0 0 0
13 6 8 44.3 0 0.95 0 0 0
10 10 -8 44.3 20 1 0 0 0
11 5 -7.6 44.3 60 1 0 0 0
4 27 7.6 52 0 1.6 0 0 120
4 12 -7 53 0 1.6 0 0 120
4 21.4 -4.2 57.6 0 1.2 0 0 60
2 32.4 3 44.3 0 1 0 0 0
3 47 0.3 47 0 1.05 0 -9 0
1 77 0.3 49.4 0 0.92 0 0 0
14 77 0.3 86 0 0.9 180 0 0
13 70 -7 49.7 0 0.9 0 0 0
9 84 6.6 49.7 0 1 0 0 0
7 46 -19 0.8 8 1 0 0 0
15 -150 -92 108.03 40 0.9 172 0 0
14 188 96 105.01 120 1 186 0 0
14 -70 130 107.66 70 0.8 176 0 0
8 163.99 31.46 85.6 -8.1 0.653 0 0 0
8 84.28 125.2 86.02 0.8 0.667 0 0 0
8 257.88 49 89.35 13.3 1.003 0 0 0
8 276.15 -67.63 72.98 22 1.019 0 0 0
8 -132.51 -73.81 85.28 -1.2 0.804 0 0 0
8 -16.06 44.02 81.19 0.6 0.6 0 0 0
8 -112.06 -1.94 84.78 9.1 0.964 0 0 0
8 -22 -72.24 83.36 12.5 0.712 0 0 0
8 133.6 4.35 86.33 12.7 0.83 0 0 0
8 -142.41 -77.56 85.37 10.1 0.766 0 0 0
8 -242.46 -71.84 85.03 4.9 1.027 0 0 0
8 57.54 -19.59 71.89 -4.3 0.758 0 0 0
8 85.53 -117 84.65 5.6 1.184 0 0 0
8 125.44 -100.82 84.4 18.6 0.79 0 0 0
8 237.44 -115.47 83.14 9 0.658 0 0 0
8 -70.17 100.6 89 1.8 0.997 0 0 0
17 103.18 110.6 86.16 100.6 0.926 0 0 0
18 -39.09 -87.65 84.32 321.5 1.363 0 0 0
17 -246.51 124.88 79.22 48.7 1.291 0 0 0
18 -107.62 140.84 88.33 230.5 1.22 0 0 0
17 349.46 -17.49 90.2 313 1.443 0 0 0
18 203.23 97.94 86.38 99.6 1.368 0 0 0
17 -4 84.94 88.47 214.7 1.063 0 0 0
18 107.82 190.07 86.35 153 1.405 0 0 0
17 137.33 182.01 84.74 251.9 1.44 0 0 0
18 -71.71 -95.27 88.26 10.8 1.363 0 0 0
17 90.81 -43.37 83.76 9.1 1.099 0 0 0
18 146.47 -85.31 86.61 23 1.006 0 0 0
17 -46.94 -179.15 91.76 3.7 1.416 0 0 0
18 -43.75 176.6 84.88 201.3 1.06 0 0 0
17 -59.82 -139.13 91.63 10.5 1.071 0 0 0
18 -63.01 93.03 90.29 56 1.227 0 0 0
17 -40.34 183.18 84.64 243.4 1.016 0 0 0
18 -136.7 -97.09 85.33 214.3 0.855 0 0 0
17 -91.55 75.74 93.15 93.5 0.964 0 0 0
18 -3.43 112.5 84.97 191.6 1.493 0 0 0
17 15.77 -82.08 86.9 325.9 1.323 0 0 0
18 -128.98 -47.64 85.08 36.2 0.845 0 0 0
17 -90.71 -84.64 88.37 336.7 1.127 0 0 0
18 47.46 137.43 88.59 94.9 1.054 0 0 0
17 -108.48 106.11 86.91 144.7 1.191 0 0 0
18 -121.19 84.42 89.7 336.6 1.329 0 0 0
17 -116.21 155.77 86.33 14.8 1.352 0 0 0
18 165.85 124.56 86.59 182.4 1.241 0 0 0
17 -108.45 92.01 89.69 241 0.899 0 0 0
18 -107.55 120.62 86.26 245.7 0.969 0 0 0
17 -82.11 -124.78 89.99 188.3 1.015 0 0 0
18 119.82 -100.48 86.31 290.7 1.432 0 0 0
17 -227.48 -61.86 85.5 103.2 1.037 0 0 0
18 -262.49 144.46 83.45 242.9 0.864 0 0 0
17 -39.83 23.96 84.23 113.1 1.471 0 0 0
18 63.25 -58.3 86.19 53.4 0.959 0 0 0
17 -304.35 160.5 88.22 11.2 1.078 0 0 0
18 83.14 -42.48 83.73 293.6 1.097 0 0 0
17 3.9 101.7 86.07 87.9 1.193 0 0 0
18 -56.89 71.71 91.1 28.3 1.484 0 0 0
17 -31.58 -6.53 75.46 263.8 1.13 0 0 0
18 88.37 -70.86 88.49 184.8 0.884 0 0 0
17 100.58 178.16 87.05 38.4 1.126 0 0 0
18 50.32 -51.84 83.56 344.5 0.91 0 0 0
17 -329.64 168.08 90.86 107.7 0.802 0 0 0
18 338.78 194.76 120.18 255.5 0.835 0 0 0
17 52.54 -50.68 83.61 110.6 1.266 0 0 0
18 113.5 126.35 86.83 356.7 1.42 0 0 0
17 36.01 -68.87 85.45 207.7 0.902 0 0 0
18 -46.93 -142.63 90.74 94.7 0.908 0 0 0
17 194 -64.83 80.24 248.3 1.07 0 0 0
18 52.38 -184.2 92.36 76.5 0.916 0 0 0
17 78.56 184.36 87.62 233.1 1.182 0 0 0
18 217.39 -102.47 82.11 291.7 1.424 0 0 0
17 -298.74 161.28 87.15 27 0.976 0 0 0
18 -57.28 85.39 90.96 48.2 1.485 0 0 0
17 44.44 108.06 87.5 18.3 0.989 0 0 0
18 59.47 154.55 90.2 256.2 1.226 0 0 0
17 8.04 117.76 86.69 202 1.271 0 0 0
18 -248.88 -22.04 88.95 83.8 1.218 0 0 0
17 -239.84 -47.47 85.25 94.3 0.804 0 0 0
18 28.5 143.01 88.42 190.7 1.349 0 0 0
17 -168.65 -98.37 84.51 97.9 0.963 0 0 0
18 22.42 81.35 87.99 70.3 1.348 0 0 0
17 119.86 -57.88 86.63 270.9 1.406 0 0 0
18 -156.82 103.4 81.5 171.4 1.316 0 0 0
17 -241.65 -34.92 86.97 61.8 1.346 0 0 0
18 207.94 -66.81 75.78 334.8 1.069 0 0 0
17 -181.01 -87.5 85.25 259.3 1.102 0 0 0
18 357.88 163.58 92.14 75.2 0.944 0 0 0
17 -5.95 89.98 88.25 337.3 1.495 0 0 0
18 -26.7 67.29 89.57 259.4 1.306 0 0 0
17 -166.9 -84.22 86.58 289.5 1.004 0 0 0
18 -7.62 -136.03 90.91 328.7 1.356 0 0 0
17 -266.22 186.92 86.72 213.7 1.005 0 0 0
18 -94.37 -68.58 88.97 200.9 1.145 0 0 0
17 121.16 -34.56 86.57 258.6 1.325 0 0 0
18 -67.34 137.18 85.79 18.6 0.96 0 0 0
17 -158.97 -39.16 84.6 248.8 0.851 0 0 0
18 195.98 -77.65 81.26 132.7 1.16 0 0 0
17 238.61 -103.97 81.38 277.2 1.292 0 0 0
18 -81.77 -97.34 87.48 278 1.298 0 0 0
17 -106.29 -122.33 89.69 167.8 1.216 0 0 0
18 -91.56 -73.25 89.1 188.8 1.25 0 0 0
17 -148.97 -62.31 84.87 200.9 1.121 0 0 0
18 -113.49 148.88 87.58 336.8 1.364 0 0 0
17 -23.6 114.98 84.42 266.2 1.104 0 0 0
18 169.58 161.39 84.6 189.9 1.027 0 0 0
17 149.05 168.12 85.61 263.6 0.8 0 0 0
18 -55.05 64.09 90.61 15.8 1.207 0 0 0
17 -21.93 -60.62 82.47 259 0.979 0 0 0
18 116.99 166.92 88.01 164.5 0.815 0 0 0
17 32.47 136.17 87.58 292.8 1.214 0 0 0
18 -261.43 -43.1 84.58 217.1 1.204 0 0 0
17 9.85 -185.51 92.71 203.1 1.374 0 0 0
18 -227.67 150.28 82 112.1 1.02 0 0 0
17 -19.29 -4.01 72.82 242.7 1.129 0 0 0
18 194.78 -81.57 81.92 217 1.389 0 0 0
17 13.48 -39.43 74.83 73.8 1.315 0 0 0
18 359.87 164.86 94.04 341.3 1.112 0 0 0
17 174.99 136.62 86.71 54.3 0.98 0 0 0
18 23.69 -138.64 90.39 235.2 1.379 0 0 0
17 149.91 -89.6 86.23 144.6 1.216 0 0 0
18 68.33 -42.87 83.47 73.7 0.818 0 0 0
17 59.66 -69.34 86.89 157.9 1.014 0 0 0
18 151.12 -105.13 87.42 3.8 1.076 0 0 0
17 -307.51 -37.84 88.31 321.3 0.829 0 0 0
18 219.69 -94.37 80.19 314.9 0.934 0 0 0
17 123.97 -52.06 86.67 114.6 0.815 0 0 0
18 188.64 118.06 85.27 19.6 1.478 0 0 0
17 -241.18 159.13 83.75 275.8 1.029 0 0 0
18 -43.68 152.23 86.16 149 1.219 0 0 0
17 319.69 173.36 86.15 62.1 1.183 0 0 0
18 -3.72 148.03 86.83 145.4 1.161 0 0 0
17 8.77 -115.55 85.49 134 1.239 0 0 0
18 12.4 -103.26 84.63 12.5 1.434 0 0 0
17 346.07 185.8 108.96 335 1.421 0 0 0
18 35.91 136.35 87.73 270 1.421 0 0 0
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
