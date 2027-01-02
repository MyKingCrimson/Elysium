-- Elysium, the underground sea: The Breathing Water. Built by /underground-sea/studio-turn/src/gen.py. Edit mode; safe to run again (the island is laid anew).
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

local NAME, TITLE, ORIGIN, TURN = "BreathingWater", "The Breathing Water", Vector3.new(-13900, -2975, 3770), 0
local SKIN = { rock = "wetrock", shore = "wetrock_foot", shingle = "gravel" }
local PIECES = { "Boulder1", "Boulder2", "Boulder3", "Boulder4", "Counter", "HangingLamp", "HullBow", "HullRibs", "KeeperCot", "LampPost", "Lid", "Marks", "Pearls", "Ring", "RopeCoil", "RopeDown", "RowBoat", "SeaBarrel", "ShellPale", "ShellRust", "ShellTar", "ShellTeal", "Shells", "ShipLantern", "SkinRope", "Staple", "StepStone", "Vent", "breathing-water.Back1", "breathing-water.Back2", "breathing-water.Back3", "breathing-water.Back4", "breathing-water.Back5", "breathing-water.Back6", "breathing-water.Back7", "breathing-water.Back8", "breathing-water.Ground1", "breathing-water.Ground2" }
local LAY = [[
28 -448 -108 109.25 99.1 1 0 0 0 1
28 -444 40 131.44 90.3 1.12 0 0 0 1
28 -446 178 140.68 95.5 0.9 0 0 0 1
11 -226.81 -260.68 2 62.4 1 0 0 0 1
26 -52 10 68 0 1.35 0 0 0
14 -70 10 33 0 1 0 0 0
12 -18 -78 -12 -6 1 0 0 0
16 -59 -14 60 90 1 0 0 0
27 -104 -62 -24.3 32.1 1.076 0 0 0
27 -126 -55 -24.3 353.1 1.035 0 0 0
27 -146 -48 -24.3 40.5 1.142 0 0 0 1
27 -94 -66 -24.6 243.4 0.8 0 0 0
27 -115 -59 -24.6 71 0.8 0 0 0
27 -136 -51 -24.6 241.9 0.8 0 0 0
10 -285.46 80.21 61.72 40 1.2 0 0 0 1
6 -282.96 82.31 73.52 0 1.5 0 0 130 1
10 -413.06 170.12 137.21 40 1.2 0 0 0 1
6 -410.56 172.22 149.01 0 1.5 0 0 130 1
10 -360.25 -247.82 47.15 -70 1.5 0 0 0 1
6 -358.95 -251.62 61.75 0 1.9 0 0 260 1
5 -20 -44 25 18 1 0 0 0
9 -32 -52 25.2 70 1 0 0 0
24 -17.6 -44.4 28.4 20 1 0 0 60
18 -26 -40 25 0 1 0 0 0
17 104 -22 1 70 1 0 0 0
15 92 -22 3.9 0 1 0 0 0
19 -376.82 436.01 10.9 152.2 0.62 16.1 0 0 1
8 -387.5 397.52 36.12 150.1 0.62 16.2 0 0 1
20 -345.28 -231.87 46.62 61.3 0.74 -23.5 0 0 1
8 -330.46 -309.56 10.9 42.2 0.7 -20.6 0 0 1
22 -396.4 328.55 88.44 139.5 0.8 14 0 0 1
7 -596.43 239.05 37.74 -104 0.6 -21.6 0 0 1
21 -559.81 -78.18 52.77 -79.2 0.7 -18.3 0 0 1
13 -274.85 321.75 11.8 260.6 0.849 0 0 0 1
23 -248.45 185 38.51 5.1 0.696 0 0 0 1
13 -355.18 371.65 37.4 208.9 0.801 0 0 0 1
23 -366.43 264.58 91.06 227.9 0.606 0 0 0 1
23 -265.91 182.63 38.49 255 0.638 0 0 0 1
13 -380.08 102.19 110.5 331.1 0.609 0 0 0 1
23 -383.52 -311.73 29.4 122.1 1.041 0 0 0 1
13 -337.55 -54.12 75.57 270.5 0.887 0 0 0 1
23 -347.45 -127.96 69.95 151.8 0.728 0 0 0 1
23 -263.32 303.49 11.8 289.5 0.661 0 0 0 1
13 -387.27 223.87 115.5 48.7 0.95 0 0 0 1
23 -244.87 -144.88 11.8 247.8 0.92 0 0 0 1
13 -412.77 296.54 114.67 106.4 1.035 0 0 0 1
23 -374.22 333.69 64.14 259.1 0.605 0 0 0 1
23 -347.86 -129.93 69.81 359.4 0.74 0 0 0 1
13 -385.17 209.47 115.45 269.2 0.778 0 0 0 1
23 -339.7 -322.97 11.8 204.4 0.836 0 0 0 1
23 -230.83 242.61 11.8 214.7 0.788 0 0 0 1
13 -307.82 276.65 38.58 212 0.894 0 0 0 1
23 -349.64 -329.93 11.8 228.4 1.075 0 0 0 1
23 -362.64 -184.91 66.48 311.4 1.072 0 0 0 1
13 -300.16 205.04 65.43 267.8 0.827 0 0 0 1
23 -242.68 75.67 36.78 334.8 0.604 0 0 0 1
13 -379.8 87.54 109.33 289.8 0.844 0 0 0 1
23 -221.39 220.11 11.8 7.1 0.695 0 0 0 1
13 -397.24 -254.46 64.04 338.3 0.615 0 0 0 1
23 -301.41 -217.63 29.82 112 0.945 0 0 0 1
13 -366.43 -128.48 87.79 23 0.747 0 0 0 1
23 -253.04 -50.43 33.48 4.2 0.605 0 0 0 1
23 -327.86 369.3 11.8 329.9 0.84 0 0 0 1
13 -273.87 96.28 62.65 280.9 0.772 0 0 0 1
23 -312.58 310.74 38.27 45.8 0.809 0 0 0 1
23 -376.58 -306.51 29.4 139.3 0.954 0 0 0 1
13 -390.18 386 37.19 219.3 1.019 0 0 0 1
23 -241.8 60.99 36.44 111.1 0.996 0 0 0 1
13 -340.42 88.68 86.45 100.9 0.716 0 0 0 1
23 -355.63 -197.09 65.89 28.5 0.773 0 0 0 1
13 -242.87 12.48 35.2 95 0.866 0 0 0 1
23 -405.03 325.41 89.47 97.1 1.019 0 0 0 1
23 -364.23 338.48 64 117.2 0.85 0 0 0 1
13 -342.27 -98.58 72.08 3.9 1.037 0 0 0 1
23 -366.47 -128.7 87.77 302.3 0.996 0 0 0 1
23 -358.96 -335.62 11.8 33.9 0.974 0 0 0 1
13 -348.65 363.67 37.52 128.1 0.617 0 0 0 1
23 -343.96 -286.69 29.4 260.7 0.704 0 0 0 1
13 -270.26 -108.31 31.96 326.9 1.068 0 0 0 1
23 -369.37 386.68 37.18 123.6 1.075 0 0 0 1
13 -291 175.63 65.06 196.9 1.009 0 0 0 1
13 -347.98 -328.83 11.8 200.9 0.751 0 0 0 1
23 -316.74 380.87 11.8 167.6 0.754 0 0 0 1
13 -364.35 -253.17 47.18 111.5 1.032 0 0 0 1
23 -340.3 -228.12 47.6 283.9 1.09 0 0 0 1
13 -365.58 104.15 110.65 226.7 0.998 0 0 0 1
23 -379.17 354.47 63.53 263.9 1.065 0 0 0 1
23 -404 -234.01 80.73 91.6 0.603 0 0 0 1
13 -206.03 107.41 11.8 315.8 0.648 0 0 0 1
23 -282.05 302.54 11.8 337.9 0.782 0 0 0 1
23 -260.47 -183.24 11.8 253.8 1.033 0 0 0 1
13 -258.39 209.9 38.63 134.6 0.844 0 0 0 1
23 -249.39 -196.66 11.8 254.6 0.951 0 0 0 1
23 -367.87 -136.83 87.05 83.7 0.761 0 0 0 1
13 -334.68 261.94 65.47 245.7 0.721 0 0 0 1
23 -307.02 301.66 38.37 318.2 0.626 0 0 0 1
23 -273.61 -245.13 11.8 129.3 0.682 0 0 0 1
13 -369.7 -204.48 65.57 110.8 1.051 0 0 0 1
23 -327.71 242.36 65.48 234.7 0.712 0 0 0 1
23 -575.13 193.91 65.33 324.9 0.674 0 0 0 1
13 -456.37 286.18 115.02 103.2 0.769 0 0 0 1
23 -353.88 214.43 91.09 39.7 0.937 0 0 0 1
13 -393.7 -326.55 29.4 296.1 0.767 0 0 0 1
23 -605.14 -53.95 33.39 32.3 0.79 0 0 0 1
23 -365.74 -124.07 88.19 204.4 1.056 0 0 0 1
13 -478.56 -323.29 29.4 199.5 0.935 0 0 0 1
23 -501.98 -16.91 99.14 345 0.929 0 0 0 1
13 -591.39 -30.45 34.03 263.2 0.92 0 0 0 1
23 -227.64 -94.27 11.8 118.5 0.913 0 0 0 1
23 -348.68 316.12 64.62 206.6 0.922 0 0 0 1
13 -251.29 -42.72 33.7 315.5 0.803 0 0 0 1
23 -533.4 346.7 37.78 153 1.079 0 0 0 1
13 -433.9 320.5 113.61 174.2 0.965 0 0 0 1
23 -547.75 366 11.8 202.3 1.01 0 0 0 1
23 -595.29 -139.4 31.22 142.5 0.927 0 0 0 1
23 -209.97 -20.45 11.8 165.1 0.847 0 0 0 1
13 -540.13 -175.3 49.16 91.4 0.857 0 0 0 1
23 -304.67 297.78 38.41 255.7 0.672 0 0 0 1
23 -597.61 -269.22 11.8 300 0.653 0 0 0 1
13 -490.2 97.55 110.14 124.3 0.784 0 0 0 1
23 -346.8 416.03 11.8 189.1 1.052 0 0 0 1
13 -224.23 41.34 35.96 20.4 0.75 0 0 0 1
23 -378.52 45.5 105.54 346.3 0.817 0 0 0 1
25 -382.26 79.21 133.56 94.6 0.643 0 0 0 1
25 -257.23 -168.43 35.8 72.6 0.618 0 0 0 1
25 -206.19 29.27 38.94 89.2 0.628 0 0 0 1
25 -326.71 231.17 96.1 110.2 0.497 0 0 0 1
25 -345.74 -209.07 70.47 59.6 0.709 0 0 0 1
25 -348.92 155.42 119.8 102.5 0.593 0 0 0 1
25 -403.47 275.31 142.8 134.4 0.556 0 0 0 1
25 -410.64 289.91 142.61 144.8 0.501 0 0 0 1
25 -382.74 -228.64 85.07 46.5 0.542 0 0 0 1
25 -357.41 -235.66 70.22 52.8 0.56 0 0 0 1
25 -377.64 -43.29 118.19 80.2 0.499 0 0 0 1
25 -382.26 79.05 131.54 94.6 0.65 0 0 0 1
25 -320.76 -221.63 49.94 61.4 0.504 0 0 0 1
25 -220.75 166.98 41.1 99.4 0.685 0 0 0 1
25 -244.96 36.79 63.21 89.8 0.786 0 0 0 1
25 -387.8 -161.55 105.36 60.1 0.646 0 0 0 1
25 -377.53 -70.76 115.11 76.6 0.786 0 0 0 1
25 -365.2 407.96 40.17 144.9 0.677 0 0 0 1
25 -296.28 84.31 92.14 93.9 0.527 0 0 0 1
25 -344.65 386.11 38.66 135.3 0.757 0 0 0 1
25 -370.46 -298.77 49.71 37.6 0.509 0 0 0 1
25 -294.33 62.14 91.85 91.9 0.588 0 0 0 1
25 -320.19 -138.24 71.25 71.9 0.793 0 0 0 1
25 -387.44 303.23 116.2 134.3 0.538 0 0 0 1
25 -318.62 -133.21 71.09 72.6 0.544 0 0 0 1
25 -331.7 369.77 38.75 129.9 0.699 0 0 0 1
25 -304.72 140.86 92.44 99.3 0.613 0 0 0 1
25 -245.19 28.98 65.3 89.2 0.559 0 0 0 1
25 -209.12 112.85 42.79 95.2 0.491 0 0 0 1
25 -263.55 -183.12 32.94 70.8 0.659 0 0 0 1
25 -390.61 -285.06 68.08 30.6 0.703 0 0 0 1
25 -381.5 -332.98 35.78 27.8 0.749 0 0 0 1
25 -316.16 -211.96 50.38 63.3 0.699 0 0 0 1
25 -398.06 -194.23 101.9 48.7 0.677 0 0 0 1
25 -410.99 -263.2 86.61 20.3 0.563 0 0 0 1
25 -375.19 280.93 118.86 125.1 0.635 0 0 0 1
25 -347.59 140.31 119.17 100.7 0.532 0 0 0 1
25 -384.74 -147.42 104.58 63.6 0.545 0 0 0 1
25 -394.01 245.72 145.61 122.4 0.489 0 0 0 1
25 -275.53 199.55 72.52 103.8 0.773 0 0 0 1
25 -382.72 105.82 138.21 97.8 0.456 0 0 0 1
25 -368.5 -296.81 52.54 38.6 0.629 0 0 0 1
25 -384.54 -231.98 83.18 45 0.724 0 0 0 1
25 -378.06 -271.04 65.74 39.4 0.625 0 0 0 1
25 -377.84 -82.96 114.46 74.9 0.713 0 0 0 1
25 -382.64 295.57 117.41 130.6 0.707 0 0 0 1
25 -380.29 22.65 129.34 88 0.562 0 0 0 1
25 -263.01 163.07 67.63 100.1 0.668 0 0 0 1
25 -378.48 -17.02 120.62 83.4 0.586 0 0 0 1
1 56.61 -86.75 -1.34 188.1 0.96 0 0 0
3 76.68 -65.77 0.56 280.7 0.777 0 0 0
3 116.23 7.89 -14.19 138.5 0.941 0 0 0
3 27.43 63.26 0.55 259.3 0.889 0 0 0
1 116.72 -9.96 -14.4 348.2 0.688 0 0 0
3 36.67 73.07 0.1 110.1 0.85 0 0 0
3 118.82 1.04 -14.95 39 1.223 0 0 0
4 95.45 28.6 0.16 252 0.627 0 0 0
2 110.97 -42.82 -3.57 75.2 0.578 0 0 0
4 88.33 -57.15 4.58 50.5 0.743 0 0 0
2 -1.28 74.34 0.72 289.5 0.762 0 0 0
2 105.83 -39.92 -0.15 168.2 0.621 0 0 0
2 30.51 -93.78 -0.65 285.8 0.583 0 0 0
3 95.56 -34.81 1.19 105.5 0.807 0 0 0
3 -19.76 55.69 6.14 200.9 0.943 0 0 0
4 111.14 -19.37 -3.48 106 1.329 0 0 0
4 102.33 15.75 -0.84 10 0.649 0 0 0
29 0 0 0 0 1 0 0 0 1
30 0 0 0 0 1 0 0 0 1
31 0 0 0 0 1 0 0 0 1
32 0 0 0 0 1 0 0 0 1
33 0 0 0 0 1 0 0 0 1
34 0 0 0 0 1 0 0 0 1
35 0 0 0 0 1 0 0 0 1
36 0 0 0 0 1 0 0 0 1
37 0 0 0 0 1 0 0 0
38 0 0 0 0 1 0 0 0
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
