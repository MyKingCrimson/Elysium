-- Elysium, the underground sea: Quiet Isle. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "QuietIsle", "Quiet Isle", Vector3.new(-7360, -3000, -5130), 0
local SKIN = { rock = "veil", shore = "veil_foot", shingle = "gravel" }
local PIECES = { "Boulder1", "Boulder2", "Boulder4", "ClearIce", "Fang", "Overhang", "RowBoat", "Shingle", "SilentBell", "SilkEdge", "SittingStones", "StillPool", "SweptPlace", "quiet-isle.Ground1", "quiet-isle.Ground2", "quiet-isle.Ground3", "quiet-isle.GroundPool" }
local LAY = [[
6 0 0 0 0 1 0 0 0
7 -196 -38 6.57 246.8 1.2 0 0 0
7 -175 -47 9.03 246.8 1.2 0 0 0
7 -154 -56 10.48 246.8 1.2 0 0 0
7 -133 -65 11.52 246.8 1.2 0 0 0
7 -112 -74 11.76 246.8 1.2 0 0 0
13 -218 -28.6 3.68 66.8 1.1 0 0 0
9 12 2 41.16 14 1.25 0 0 0
11 -60 -36 26.37 30 1 0 0 0
12 92 46 2.5 0 1.25 0 0 0
5 -78.08 -88.56 202.71 241.4 0.881 0 0 0
10 -29.83 9.59 176.6 168.5 1.449 0 0 0
5 -143.68 -107.33 221.69 241.4 1.463 0 0 0
5 137.45 193.48 187.12 146.9 0.954 0 0 0
5 240.94 101.12 181.2 280.4 0.941 0 0 0
10 -233.27 146 209.03 7.3 1.462 0 0 0
5 -232.74 74.05 193.34 150.8 1.027 0 0 0
5 -207.42 153.37 206.52 329.2 1.31 0 0 0
10 102.21 123.04 154.23 193 1.191 0 0 0
10 349.04 19.44 250.73 288.3 1.32 0 0 0
10 -6.75 112.17 172.44 221.9 1.106 0 0 0
5 -120.4 214.21 224.79 294.8 0.872 0 0 0
5 -38.78 145.9 206.76 316.5 1.474 0 0 0
10 -274.28 112.46 204.27 111.7 1.284 0 0 0
5 170.81 154.15 216.55 218.3 1.12 0 0 0
5 -225.28 39.39 175.52 43.7 0.876 0 0 0
10 2.03 159.62 195.34 309.4 1.175 0 0 0
5 228.36 -61.1 178.73 54 0.932 0 0 0
5 229.92 109.74 173.83 179.6 1.14 0 0 0
10 170.16 -82.18 191.61 270.9 0.935 0 0 0
5 170.78 -11.79 158.89 2.4 1.38 0 0 0
10 19.12 185.67 140.68 181.5 0.855 0 0 0
8 139.57 69.76 7.41 80.1 0.875 0 0 0
8 65.94 62.76 7.73 99.6 1.197 0 0 0
8 31.34 57.92 21.77 35.4 0.947 0 0 0
8 120.05 19.94 12.59 277 1.017 0 0 0
8 71.94 37.43 3.65 35.6 0.918 0 0 0
8 140.69 46.83 12.27 208.3 0.971 0 0 0
8 73.04 56.59 3.88 144.3 1.221 0 0 0
8 138.1 57.17 10.1 248.9 0.91 0 0 0
8 61.11 20.43 21.64 176 1.088 0 0 0
8 120.44 47.34 6.18 216.9 0.929 0 0 0
8 122.76 -5.47 24.25 44 1.203 0 0 0
8 59.34 -6.35 35.93 68 1.183 0 0 0
8 78.06 70.69 5.61 93.4 1.269 0 0 0
8 54.07 51.12 13.36 313.9 1.229 0 0 0
8 108.66 33.31 3.43 358.4 1.143 0 0 0
8 135.93 15.07 19.68 323.4 1.243 0 0 0
8 76.69 25.8 6.4 244.8 0.818 0 0 0
8 73.27 71.82 7.11 106.3 1.203 0 0 0
8 134.61 6.87 21.6 223.1 1.186 0 0 0
8 116.3 70.57 5.75 283.3 1.027 0 0 0
8 39.07 47.92 23.99 80.5 1.233 0 0 0
8 90.52 22.82 5.02 152.8 1.258 0 0 0
8 89.38 66.36 3.41 61.5 1.072 0 0 0
8 109.86 59.3 3.71 49.3 1.212 0 0 0
8 117.15 40.8 5.04 201 1.14 0 0 0
8 143.46 70.42 7.14 269.2 1.141 0 0 0
8 39.23 52.62 22.94 297 0.943 0 0 0
8 97.06 107.09 0.42 174.5 1.006 0 0 0
8 138.06 25.8 15.73 268.8 1.202 0 0 0
8 117.58 -2.58 23.23 16.7 1.295 0 0 0
8 94.07 22.53 4.89 259.6 1.154 0 0 0
8 59.29 46.34 9.05 194 0.881 0 0 0
8 135.95 8.93 21.02 327.6 1.096 0 0 0
8 92.15 67.93 3.49 208.8 1.058 0 0 0
8 117.98 46.27 5.29 348.3 1.176 0 0 0
8 119.71 26.98 8.85 155.4 1.092 0 0 0
8 74.59 58.31 3.81 169.1 1.133 0 0 0
8 55.21 91.88 7.67 335.8 0.814 0 0 0
8 52.86 68.91 13.94 146.8 1.289 0 0 0
8 73.66 100.72 3.61 124 1.243 0 0 0
10 92 46 60.23 36.3 0.3 0 0 0
10 84 40 70.69 306.6 0.3 0 0 0
10 100 52 72.61 303.1 0.3 0 0 0
3 52.12 -72.63 17.7 45.9 0.504 0 0 0
2 -9.44 109.24 3.93 76.9 0.781 0 0 0
4 161.47 -14.92 16.79 333.4 0.782 0 0 0
1 159.64 37.41 12.1 280.4 0.409 0 0 0
4 5.03 34.51 30.94 277 1.252 0 0 0
2 23.07 49.85 24.55 112.4 0.841 0 0 0
3 -19.25 -64.86 22.22 104.5 0.481 0 0 0
3 209.21 3.68 6.95 350.7 0.894 0 0 0
1 -152.26 52.11 6.9 204.2 0.769 0 0 0
4 55.97 -73.32 17.2 268.2 1.254 0 0 0
4 -59.56 -39.25 24.83 141.3 1.264 0 0 0
4 137.15 -66.89 13.11 46.5 1.239 0 0 0
14 0 0 0 0 1 0 0 0
15 0 0 0 0 1 0 0 0
16 0 0 0 0 1 0 0 0
17 0 0 0 0 1 0 0 0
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
