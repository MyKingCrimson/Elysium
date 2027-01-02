-- Elysium, the underground sea: The Lamp Field. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "LampField", "The Lamp Field", Vector3.new(3600, -3000, -3000), 0
local SKIN = { rock = "band", shore = "band_foot", shingle = "gravel" }
local PIECES = { "Boulder1", "Boulder2", "Boulder3", "Boulder4", "Garland", "HangingLamp", "LampOne", "LampPost", "Lamps1", "Lamps2", "RowBoat", "ShipOpen", "WardenStone", "lamp-field.FringeRock", "lamp-field.GroundRock", "lamp-field.GroundShoal" }
local LAY = [[
12 -62 14 1.1 14 1.12 9 -3 0
13 66 -7 35.97 40 1 0 0 0
11 12 -66 0.8 64 1 0 0 0
6 27.5 -49.6 11.8 0 1.4 0 0 12
8 24.8 -49.6 2 0 1 0 0 0
5 -109.68 -6.51 15.53 -0.4 1.111 0 9.6 0
5 -92.42 -5.72 13.39 5.7 1.07 0 4.4 0
5 -75.62 -3.42 12.74 9.9 1.054 0 0 0
5 -59.17 0.05 13.17 14 1.05 0 -3 0
5 -43.06 4.69 14.49 18.2 1.054 0 -6 0
5 -27.31 10.51 16.91 22.4 1.07 0 -10.3 0
5 -12.01 17.84 20.81 28.8 1.111 0 -15.4 0
5 -112.44 4.18 17.28 31.6 1.111 0 4.6 0
5 -97.08 12.32 16.34 24.1 1.07 0 1.5 0
5 -81.29 18.54 16.32 18.9 1.054 0 -1.4 0
5 -65.17 23.3 16.97 14 1.05 0 -3 0
5 -48.74 26.66 18.08 9.1 1.054 0 -4.6 0
5 -31.96 28.55 19.86 3.8 1.07 0 -7.4 0
5 -14.77 28.53 22.56 -3.8 1.111 0 -10.4 0
9 -96.28 0.32 5.89 242.2 0.55 0 0 0
9 -89.73 7.51 7.17 14.3 0.55 0 0 0
9 -80.69 5.2 6.9 352.3 0.55 0 0 0
9 -70.75 11.45 8.06 354.2 0.55 0 0 0
9 -58.39 11.06 8.15 152.8 0.55 0 0 0
9 -51.4 13.49 8.64 108.8 0.55 0 0 0
9 -43.23 20.61 9.93 322.9 0.55 0 0 0
9 -30.84 21.81 10.28 214.3 0.55 0 0 0
9 -21.25 27.48 11.35 208 0.55 0 0 0
7 -122.51 -4.7 19.98 51.1 0.8 0 0 0
7 -124.28 -5.67 23.09 249.4 0.8 0 0 0
7 -126.06 -6.64 26.2 248.6 0.8 0 0 0
7 -127.84 -7.6 29.31 307.5 0.8 0 0 0
7 -129.61 -8.57 32.42 244.8 0.8 0 0 0
7 -2.05 25.33 26.49 116.4 0.8 0 0 0
7 -0.35 25.23 29.79 14.7 0.8 0 0 0
7 1.35 25.13 33.09 161.3 0.8 0 0 0
7 3.04 25.03 36.38 226.2 0.8 0 0 0
7 4.74 24.93 39.68 264.3 0.8 0 0 0
9 -102.36 -22.52 0.12 217.7 0.84 0 0 0
10 -117.82 31.86 0.12 15 1.271 0 0 0
9 7.99 33 0.12 285.3 0.833 0 0 0
10 -109.26 36.57 0.12 11.2 0.955 0 0 0
9 -60.45 -21.71 0.12 226 0.957 0 0 0
10 -111.96 -6.67 0.12 243.2 1.238 0 0 0
9 -28.39 -2.27 0.12 149.8 1.119 0 0 0
10 37.08 -62.97 0.12 224.7 0.934 0 0 0
9 163.55 -10.99 0.12 151.1 1.211 0 0 0
10 -134.53 83.02 0.12 239.8 0.891 0 0 0
9 -87.05 36.83 0.12 312.7 1.096 0 0 0
10 -3.5 20.9 0.12 339.1 0.95 0 0 0
9 -15.16 -4.19 0.12 80.1 0.912 0 0 0
10 -49.19 42.37 0.12 245.6 1.163 0 0 0
9 3.78 25.23 0.12 24.8 1.252 0 0 0
10 -133.17 18.42 0.12 4.5 0.78 0 0 0
10 0.16 -36.98 0.12 30.7 1.033 0 0 0
9 13.67 40.39 0.12 104.3 1.154 0 0 0
10 216.48 140.71 0.12 43.6 1.18 0 0 0
9 -88.68 -21.1 0.12 52.2 0.933 0 0 0
10 -125.74 24.49 0.12 223.9 1.062 0 0 0
9 -55.64 56.68 0.12 322.3 0.86 0 0 0
10 -1.4 -4 0.12 116.6 1.204 0 0 0
9 -113.7 -22.82 0.12 124.8 0.715 0 0 0
10 -5.38 1.7 0.12 197.7 1.08 0 0 0
9 -46.61 -5.37 0.12 79.4 0.745 0 0 0
10 155.92 -13.66 0.12 138.1 1.173 0 0 0
9 -2.75 4.44 0.12 345.5 1.07 0 0 0
9 -129.19 11.46 0.12 147.2 1.133 0 0 0
9 -0.04 30.31 0.12 195.2 0.737 0 0 0
10 -111.85 40.17 0.12 168.4 1.204 0 0 0
9 -107.47 0.72 0.12 9.8 0.847 0 0 0
10 112.75 50.02 0.12 308.3 1.101 0 0 0
9 102.52 78.16 0.12 222.7 1.141 0 0 0
10 243.28 182.35 0.12 327.5 0.728 0 0 0
9 -72.95 -9.03 0.12 97.5 1.02 0 0 0
10 -26.98 -3.68 0.12 136.9 1.237 0 0 0
9 -123.66 16.41 0.12 291.6 0.985 0 0 0
10 -67.85 35.38 0.12 194.4 1.107 0 0 0
10 -84.97 -13.84 0.12 54.5 1.135 0 0 0
9 -63.14 46.5 0.12 332.9 1.101 0 0 0
10 62.94 71.45 0.12 130 1.185 0 0 0
9 20.03 52.62 0.12 143.2 0.742 0 0 0
10 216.25 -5 0.12 286 0.985 0 0 0
9 -50.86 -6.41 0.12 353.2 1.099 0 0 0
10 -116.99 28.07 0.12 94.5 1.264 0 0 0
9 -27.7 -3.16 0.12 92.8 0.722 0 0 0
10 -129.54 5.11 0.12 242.1 0.74 0 0 0
9 -121.19 37.43 0.12 152.6 1.072 0 0 0
10 -90.99 45.62 0.12 325.4 1.232 0 0 0
9 -41.1 -45.54 0.12 263.9 1.036 0 0 0
10 107.37 65 0.12 97.6 1.014 0 0 0
9 150.9 -26.19 0.12 338.3 1.257 0 0 0
10 64.28 114.68 0.12 94.3 1.046 0 0 0
10 -4.99 22.69 0.12 74.3 1.199 0 0 0
9 -108.14 54.85 0.12 50.4 1.244 0 0 0
10 -110.95 34.32 0.12 106.7 0.875 0 0 0
9 -36.66 -11.9 0.12 330.7 1.066 0 0 0
10 -6.45 28.38 0.12 211.8 0.929 0 0 0
9 -100.54 -18.58 0.12 212.8 1.287 0 0 0
10 152.31 7.62 0.12 180.5 1.233 0 0 0
9 75.81 63.51 0.12 4.8 0.956 0 0 0
10 -47.63 -76.37 0.12 284.7 0.755 0 0 0
10 -44.67 40.53 0.12 110.1 0.737 0 0 0
9 -86.37 55.48 0.12 3.4 0.836 0 0 0
10 -92.53 72.02 0.12 112.2 0.96 0 0 0
9 -69.19 41.49 0.12 331.3 1.274 0 0 0
10 -71.43 -5.1 0.12 75.4 0.891 0 0 0
9 -53.42 47.76 0.12 5.5 1.08 0 0 0
10 -0.82 -0.61 0.12 27.8 0.899 0 0 0
9 -15.66 17.52 0.12 242.6 1.291 0 0 0
10 -248.43 -161.78 0.12 276.5 1.143 0 0 0
9 -48.68 -17.85 0.12 339.6 1.228 0 0 0
10 -39.93 41.04 0.12 149 0.95 0 0 0
9 -134.72 7.33 0.12 0.1 1.104 0 0 0
10 -82.14 36.55 0.12 46 1.243 0 0 0
10 2.14 24.73 0.12 314.7 0.711 0 0 0
9 -77.59 -26.61 0.12 145.2 0.737 0 0 0
10 -5.96 -13.06 0.12 291.8 0.773 0 0 0
9 14.21 43.55 0.12 149.7 0.96 0 0 0
10 242.96 -81.07 0.12 150.3 1.226 0 0 0
9 -66.4 -12.26 0.12 263.3 0.779 0 0 0
10 -93.91 -24.68 0.12 247.1 0.97 0 0 0
9 -1.84 5.18 0.12 22 0.737 0 0 0
9 -149.83 -5.76 0.12 103.8 1.088 0 0 0
9 -46.9 44.87 0.12 210.2 0.809 0 0 0
10 118.16 51.66 0.12 40.2 1.144 0 0 0
9 -0.57 -0.6 0.12 32.2 0.719 0 0 0
10 62.12 -91.33 0.12 124.5 0.742 0 0 0
9 -36.21 39.82 0.12 315.4 0.982 0 0 0
10 -129.96 -20.67 0.12 327.7 1.069 0 0 0
9 -125.68 -5.25 0.12 107.4 0.974 0 0 0
10 0.59 -10.4 0.12 299.8 0.829 0 0 0
9 -18.6 -15.48 0.12 40.7 1.218 0 0 0
10 -94.35 -30.39 0.12 112.7 1.173 0 0 0
9 -120.16 45.79 0.12 180.9 1.054 0 0 0
10 45.2 61.97 0.12 94.5 1.211 0 0 0
9 101.91 65.46 0.12 114.1 0.872 0 0 0
10 -129.27 185.53 0.12 293.4 1.25 0 0 0
9 -16.64 -15.98 0.12 343.5 1.297 0 0 0
9 -87.28 -5.49 0.12 290 1.013 0 0 0
10 -78.14 -40.41 0.12 131.4 0.807 0 0 0
9 -89.72 -20.56 0.12 62.3 1.209 0 0 0
10 -74.31 -33.72 0.12 298.3 0.768 0 0 0
9 -3.39 -2.93 0.12 230.7 1.013 0 0 0
10 129.54 48.06 0.12 94.2 0.835 0 0 0
10 -74.53 -125.76 0.12 179.5 0.973 0 0 0
10 -121.63 -6.72 0.12 218 0.94 0 0 0
9 -41.69 -22.62 0.12 191.4 1.13 0 0 0
10 -8.32 2.74 0.12 133.2 1.24 0 0 0
9 -96.53 -18.3 0.12 249 0.8 0 0 0
10 -78.69 -8.22 0.12 166.3 0.909 0 0 0
9 116.98 -46.76 0.12 28 0.793 0 0 0
10 -211.31 -28.41 0.12 2.7 1.181 0 0 0
9 -120.69 -0.2 0.12 263.8 1.068 0 0 0
10 -121.49 25.43 0.12 283.5 0.755 0 0 0
9 -102.38 -9.5 0.12 128.5 0.872 0 0 0
10 -45.34 -39.22 0.12 20.9 0.758 0 0 0
9 -82.76 -12.64 0.12 133.2 0.922 0 0 0
9 -13.33 -8.75 0.12 260 0.722 0 0 0
10 52.29 -67.57 0.12 178.4 0.825 0 0 0
10 -126.3 146.96 0.12 259.5 1.07 0 0 0
9 -26.73 35.24 0.12 281.5 1.169 0 0 0
10 -40.15 42.05 0.12 189.6 0.778 0 0 0
9 -61.53 -13.95 0.12 326.8 1.233 0 0 0
10 -131.96 17.68 0.12 129.8 1.144 0 0 0
9 -81.96 65.82 0.12 323.1 0.903 0 0 0
10 -130.62 8.69 0.12 324.8 0.876 0 0 0
9 -133.7 7.25 0.12 349.5 0.841 0 0 0
10 57.37 66.86 0.12 122 0.778 0 0 0
9 2.53 -33.35 0.12 231.1 0.767 0 0 0
10 -180.19 33.12 0.12 75.9 0.862 0 0 0
9 69 1 35.04 109 0.6 0 0 0
9 71.29 3.25 35.04 253.3 0.6 0 0 0
9 70.02 7.9 35.04 85.6 0.6 0 0 0
9 69 1 35.04 359.2 0.6 0 0 0
3 -0.84 8.2 -3.61 205.7 0.432 0 0 0
1 13.1 12.79 10.2 168.4 0.428 0 0 0
2 18.59 -15.91 12.21 94.4 0.802 0 0 0
4 19.36 -14.13 13.61 298.5 0.446 0 0 0
4 115.12 31.44 9.95 329.4 0.887 0 0 0
3 134.74 2.84 2.84 321.4 0.893 0 0 0
3 123.41 28.89 5.76 180.4 0.861 0 0 0
4 14.17 23.86 7.32 248.6 0.748 0 0 0
4 23.86 -19.38 15.22 201 0.821 0 0 0
3 111.95 -41.38 5.42 47.1 0.474 0 0 0
4 60.33 50.71 8.03 41 0.733 0 0 0
3 63.16 -59.19 -4.17 206.5 0.882 0 0 0
2 103.07 43.6 7.83 4.5 0.573 0 0 0
3 39.91 -55.35 -5.21 27.8 0.414 0 0 0
4 -1.88 21.12 -8.01 157.7 0.562 0 0 0
1 3.07 11.11 0.8 207.9 0.894 0 0 0
2 22.67 20.22 15.48 72.9 0.718 0 0 0
3 11.1 5.98 9.53 27.7 0.527 0 0 0
3 33.45 -26 18.92 278.2 0.632 0 0 0
1 34.64 55.77 -7.76 302.7 0.473 0 0 0
14 0 0 0 0 1 0 0 0
15 0 0 0 0 1 0 0 0
16 0 0 0 0 1 0 0 0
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
