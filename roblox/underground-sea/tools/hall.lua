-- 16_winch_hall.lua: the way from the mines' gallery to the Rope Harbour: two rooms where carts are turned, seven pieces of gallery, the winch hall, the floor that rides. Built by tools/winch.py.
-- Edit mode, after 14; safe to run again. Needs ServerStorage.MineModels.GalleryRun (the mines' own) and the library.
-- Undo: _G.BelowUndo = true, then run again: the hall goes, the old cargo floor and the mines' fence come back.
--@BASE
local CS = game:GetService("CollectionService")
local SSS, Starter = game:GetService("ServerScriptService"), game:GetService("StarterPlayer").StarterPlayerScripts
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local SOURCES = {
	Module = [==[@MODULE]==],
	Server = [==[@SERVER]==],
	Client = [==[@CLIENT]==],
}
local PATCHES = {
	{ "Below", RS, "		{ name = \"HalfwayRock\"", "		{ name = \"WinchHall\", title = \"Winch hall over the Rope Harbour\", arrive = Vector3.new(-12636.0, -2640.0, -2366.0), look = Vector3.new(-12646.0, -2640.0, -2312.0) }, -- [ElysiumWinch]\n" },
	{ "Below", RS, "		{ op = \"back\", title", "		{ op = \"winch\", title = \"Winch of the Rope Harbour\", text = \"SENDS THE CARGO FLOOR UP OR DOWN, 20 SECONDS\", button = \"Ride\" }, -- [ElysiumWinch]\n" },
	{ "BelowServer", SSS, "	elseif op == \"up\" then\n", "	elseif op == \"winch\" then -- [ElysiumWinch]\n		local winch = ServerStorage:FindFirstChild(\"BelowWinchHook\")\n		return if winch then winch:Invoke() else { ok = false, msg = \"The winch is not in this file yet.\" }\n" },
}
local home = workspace.Below
local harbour = assert(home:FindFirstChild("Below_RopeHarbour"), "no Rope Harbour")
local lib = assert(ServerStorage:FindFirstChild("BelowLibrary"), "no BelowLibrary")
local kept = lib:FindFirstChild("WinchKept") or Instance.new("Folder")
kept.Name, kept.Parent = "WinchKept", lib
local mines = ServerStorage:FindFirstChild("MineModels")

local ORIGIN = Vector3.new(-12400, -3000, -2400)
local shifted = 0
local function aside(back) -- the load that stood on the stage where the floor comes down
	for _, p in harbour:GetDescendants() do
		if not p:IsA("BasePart") then continue end
		local was = p:GetAttribute("BeforeWinch")
		local q = p.Position - ORIGIN
		if back then
			if was then p.CFrame = was p:SetAttribute("BeforeWinch", nil) end
		elseif not was and q.X > -247 and q.X < -226 and -q.Z > -102 and -q.Z < -62 and q.Y > 20 and q.Y < 25 and math.max(p.Size.X, p.Size.Z) < 9 then
			p:SetAttribute("BeforeWinch", p.CFrame)
			p.CFrame += if string.find(p.Name, "RopeCoil") then Vector3.new(26, 0, 22) else Vector3.new(24, 0, 0)
			shifted += 1
		end
	end
end

if undo then
	local old = home:FindFirstChild("Below_WinchHall")
	if old then old.Parent = nil end
	for _, p in kept:GetChildren() do
		local from = p:FindFirstChild("Home")
		if from then
			p.Parent = from.Value or mines.AxholmGallery
			from.Parent = nil
		else
			p.Parent = harbour
		end
	end
	for _, s in { RS:FindFirstChild("BelowWinch") or false, SSS:FindFirstChild("BelowWinchServer") or false, Starter:FindFirstChild("BelowWinchClient") or false } do if s then s.Parent = nil end end
	for _, p in PATCHES do
		local s = p[2][p[1]]
		local a = string.find(s.Source, p[4], 1, true)
		if a then s.Source = s.Source:sub(1, a - 1) .. s.Source:sub(a + #p[4]) end
	end
	aside(true)
	log("winch hall taken out")
	return done("WinchHall")
end

-- 0. everything there? otherwise nothing is touched
local plan = {}
for _, p in PATCHES do
	local s = assert(p[2]:FindFirstChild(p[1]), "missing script " .. p[1])
	local src = plan[s] or s.Source:gsub("\r\n", "\n")
	if not string.find(src, p[4], 1, true) then
		local a = assert(string.find(src, p[3], 1, true), "anchor not found in " .. p[1])
		src = src:sub(1, a - 1) .. p[4] .. src:sub(a)
	end
	plan[s] = src
end
local run = assert(mines and mines:FindFirstChild("GalleryRun"), "no ServerStorage.MineModels.GalleryRun")
local PIECES = { "TurnARock", "TurnA", "TurnBRock", "TurnB", "ThroatRock", "Throat", "WinchHall", "WinchDrum", "WinchWeight", "WinchBrake", "WinchRamp", "WinchBar", "CargoFloor", "HangingLamp", "SeaCrate", "SeaBarrel", "SeaSack", "RopeCoil", "HullBench", "LampPost" }
for _, name in PIECES do assert(lib.Pieces:FindFirstChild(name), "missing piece " .. name) end

local function at(x, y, z, yaw) return CFrame.new(ORIGIN + Vector3.new(x, z, -y)) * CFrame.Angles(0, math.rad(yaw or 0), 0) end -- the harbour's numbers: east, north, up
local old = home:FindFirstChild("Below_WinchHall")
if old then old.Parent = nil end
local hall = Instance.new("Model")
hall.Name = "Below_WinchHall"
hall:SetAttribute("Title", "Winch hall")
local GLOW = Color3.fromRGB(255, 190, 120)
local count = 0
local LOOK = { -- the hall's own looks: a picture the library has already, in another shade
	woodwet = { "wood", 94, 89, 89 },
	wooddamp = { "woodpale", 110, 105, 105 },
	woodworn = { "woodpale", 199, 184, 168 },
	hemp = { "rope", 184, 171, 153 },
	cave = { "rock_beds", 219, 230, 242 },
}
local function lay(piece, here, scale, into, shadow)
	local out = {}
	for _, src in lib.Pieces[piece]:GetChildren() do
		local p = src:Clone()
		local s = p:GetAttribute("Surface")
		local look = LOOK[s]
		local plate = lib.Surfaces:FindFirstChild(if look then look[1] else s)
		if plate then
			for _, c in p:GetChildren() do if c:IsA("SurfaceAppearance") then c.Parent = nil end end
			local a = plate:FindFirstChildOfClass("SurfaceAppearance")
			if a then
				local b = a:Clone()
				if look then b.Color = Color3.fromRGB(look[2], look[3], look[4]) end
				b.Parent = p
			else
				p.TextureID = plate.TextureID
			end
		end
		p:SetAttribute("Surface", nil)
		p.Size = src.Size * (scale or 1)
		p.CFrame = here * (src.CFrame.Rotation + src.CFrame.Position * (scale or 1))
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, shadow == true
		p.Parent = into or hall
		table.insert(out, p)
		count += 1
	end
	return out
end
local function box(name, size, here, into)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored, p.CanTouch, p.CastShadow, p.Material = name, size, here, 1, true, false, false, Enum.Material.WoodPlanks
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = into or hall
	return p
end
local SHINE = Color3.fromRGB(92, 205, 200) -- what comes in from the sea's roof
local function light(x, y, z, range, strength, into, colour)
	local p = box("HallLight", Vector3.one, at(x, y, z), into)
	p.CanCollide, p.CanQuery = false, false
	local l = Instance.new("PointLight")
	l.Name, l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = "HallLamp", colour or GLOW, range, strength, false, p
	return p
end

local function rope(a, b, wide)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1, beam.FaceCamera, beam.Segments = a, b, wide, wide, true, 1
	beam.Color, beam.LightInfluence, beam.Transparency = ColorSequence.new(Color3.fromRGB(88, 70, 50)), 1, NumberSequence.new(0)
	beam.Parent = a
end
local function knot(p, where) local k = Instance.new("Attachment") k.Parent = p k.WorldPosition = where return k end

-- 1. rooms, throat and hall
for i = 1, 7 do lay(PIECES[i], at(0, 0, 0), 1, hall, i == 7) end
for _, b in { @BOXES } do box(if b[8] == 1 then "Walk" else "Wall", Vector3.new(b[4], b[6], b[5]), at(b[1], b[2], b[3], b[7])) end

-- 2. the gallery between the two rooms: the mines' own piece, seven times, each from the last one's end
local HEAD = Vector3.new(@HEADX, 0, @HEADZ)
for i, p in { @STARTS } do
	local m = run:Clone()
	m.Name = "Gallery" .. i
	m.WorldPivot = CFrame.identity
	m:PivotTo(CFrame.fromMatrix(ORIGIN + Vector3.new(p[1], p[3], -p[2]), HEAD, Vector3.yAxis, HEAD:Cross(Vector3.yAxis)))
	m.Parent = hall
	local q = m:GetPivot() * Vector3.new(38.995, 6.05, -5.72)
	light(q.X - ORIGIN.X, ORIGIN.Z - q.Z, q.Y - ORIGIN.Y, 26, 1.1)
end

-- 3. lamps and what stands about
for _, l in { { -245.2, -72.2, 367.6, 1.15, 24, 1.7, 2.9 }, { -226.8, -72.2, 367.6, 1.15, 24, 1.7, 2.9 }, { -229, -46, 376.5, 1.3, 32, 1.2, 9 }, { -236, 2, 368.5, 1.1, 20, 0.8, 3.2 }, { @CA, 373, 1.5, 40, 1.5, 7 }, { @CB, 373, 1.5, 40, 1.5, 7 } } do
	local foot = lay("HangingLamp", at(l[1], l[2], l[3]), l[4])[1]
	rope(knot(foot, at(l[1], l[2], l[3] + 2 * l[4]).Position), knot(foot, at(l[1], l[2], l[3] + l[7]).Position), 0.25)
	light(l[1], l[2], l[3] - 1, l[5], l[6])
end
for _, q in { { "SeaCrate", -273, -34, 10, 1.6 }, { "SeaCrate", -268, -31.5, 40, 1.3 }, { "SeaBarrel", -275, -42, 0, 1.4 }, { "RopeCoil", -214.5, -47, 0, 1.3 }, { "RopeCoil", -272, -112, 0, 1.6 }, { "HullBench", -218, -104, 90, 1.1 }, { "SeaSack", -262, -31, 30, 1.3 }, { "SeaCrate", @CAX + 12, @CAY + 10, 25, 1.4 }, { "SeaBarrel", @CBX - 13, @CBY + 9, 0, 1.4 } } do
	lay(q[1], at(q[2], q[3], 360.03, q[4]), q[5])
	box("Stuff", Vector3.new(3, 4, 3) * q[5], at(q[2], q[3], 362, q[4]))
end
-- the sea's roof is felt before it is seen: nothing in the rooms, a breath of it at the passage's end, more at the front and round the shaft
light(-236, -17, 367, 22, 0.5, nil, SHINE)
light(-246, -126, 368, 48, 0.9, nil, SHINE)
light(-246, -88, 338, 44, 1, nil, SHINE)
local shaft = box("ShaftMist", Vector3.new(34, 1, 24), at(-246, -88, 351))
shaft.CanCollide, shaft.CanQuery = false, false
local mist = Instance.new("ParticleEmitter") -- thin, slow, few: about 30 in the air
mist.Name, mist.Texture = "Mist", "rbxasset://textures/particles/smoke_main.dds"
mist.Color, mist.LightEmission, mist.LightInfluence = ColorSequence.new(Color3.fromRGB(150, 178, 182)), 0.1, 0.9
mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 15) })
mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.9), NumberSequenceKeypoint.new(1, 1) })
mist.Rate, mist.Lifetime, mist.Speed, mist.Rotation = 4, NumberRange.new(6, 9), NumberRange.new(1, 2), NumberRange.new(0, 360)
mist.RotSpeed, mist.SpreadAngle, mist.EmissionDirection, mist.Parent = NumberRange.new(-8, 8), Vector2.new(25, 25), Enum.NormalId.Top, shaft
lay("WinchBrake", at(@LEVER))
lay("WinchBrake", at(-224, -66, 20), 1)
box("BrakeTop", Vector3.new(2, 6, 2), at(@LEVER + 3)).CanCollide = false
box("BrakeStage", Vector3.new(2, 6, 2), at(-224, -66, 23)).CanCollide = false
lay("WinchRamp", at(-237.5, -74, 20, 180))
box("Ramp", Vector3.new(17.4, 1, 10), at(-237.5, -69.2, 20.62) * CFrame.Angles(math.rad(13.2), 0, 0))

-- 4. the gate of the boarding place: one solid leaf, the piece hangs on it; the server lifts it between its posts
local bar = box("Bar", Vector3.new(12.2, 5, 0.8), at(-236, -72.2, 362.7))
bar:SetAttribute("Shut", bar.CFrame)
for _, p in lay("WinchBar", at(-236, -72.2, 360)) do
	local w = Instance.new("WeldConstraint")
	p.Anchored, p.Massless = false, true
	w.Part0, w.Part1, w.Parent = bar, p, p
end

-- 5. what moves: one anchored root, everything else hangs on it
local moves = Instance.new("Model")
moves.Name, moves.ModelStreamingMode = "Moves", Enum.ModelStreamingMode.Atomic
local root = box("Floor", Vector3.new(38, 1, 28), at(-246, -88, 359.5, 180), moves)
moves.PrimaryPart = root
local function hang(p)
	local w = Instance.new("WeldConstraint")
	p.Anchored, p.Massless = false, true
	w.Part0, w.Part1, w.Parent = root, p, p
end
for _, p in lay("CargoFloor", at(-246, -88, 360, 180), 1, moves, true) do hang(p) end
for _, b in { { 19, 0, 1, 28 }, { -19, 0, 1, 28 }, { 0, -14, 38, 1 } } do hang(box("Rail", Vector3.new(b[3], 6, b[4]), at(-246 + b[1], -88 + b[2], 363), moves)) end
for _, q in { { "SeaCrate", -260, -96, 10, 1.5 }, { "SeaBarrel", -232, -97, 0, 1.4 }, { "SeaSack", -235.5, -98, 20, 1.2 } } do
	for _, p in lay(q[1], at(q[2], q[3], 360.03, q[4]), q[5], moves) do hang(p) end
	hang(box("Stuff", Vector3.new(3, 4, 3) * q[5], at(q[2], q[3], 362, q[4]), moves))
end
for _, x in { -264, -228 } do
	for _, p in lay("HangingLamp", at(x, -101, 367), 1.6, moves) do hang(p) end
	hang(light(x, -101, 362, 30, 1.5, moves))
end
local brake = lay("WinchBrake", at(-229.5, -84, 360), 0.8, moves)
for _, p in brake do hang(p) end
local hold = box("Brake", Vector3.new(2, 5, 2), at(-229.5, -84, 362.5), moves)
hold.CanCollide = false
hang(hold)
local sheaves = box("Sheaves", Vector3.one, at(-246, -88, 386))
sheaves.CanCollide, sheaves.CanQuery = false, false
for _, x in { -18, 18 } do for _, y in { -13, 13 } do
	rope(knot(sheaves, at(-246 + x, -88.25 + y, 383.2).Position), knot(root, at(-246 + x, -88 + y, 366.4).Position), 0.7)
end end
CS:AddTag(moves, "BelowWinch")
moves.Parent = hall

local function turning(name, piece, here)
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic
	local r = box("Root", Vector3.one, here, m)
	r.CanCollide, r.CanQuery = false, false
	m.PrimaryPart = r
	for _, p in lay(piece, here, 1, m, true) do
		local w = Instance.new("WeldConstraint")
		p.Anchored, p.Massless = false, true
		w.Part0, w.Part1, w.Parent = r, p, p
	end
	m:SetAttribute("Home", here)
	m.Parent = hall
	return r
end
turning("Drum", "WinchDrum", at(-246, -64, 378))
local weight = turning("Weight", "WinchWeight", at(-284.5, -76, 40))
rope(knot(sheaves, at(-284.5, -76, 383.5).Position), knot(weight, weight.Position), 0.8)

-- 6. the old cargo floor that hung there for show, with its load
local gone = 0
for _, p in harbour:GetDescendants() do
	if p:IsA("BasePart") and not p:IsA("Terrain") then
		local q = p.Position - ORIGIN
		if math.abs(q.X + 246) < 21 and math.abs(-q.Z + 88) < 16 and q.Y > 58 and q.Y < 72 then p.Parent = kept gone += 1 end
	end
end
aside(false)
hall.Parent = home

-- 7. scripts, then the mines' fence
local function script(class, name, parent, source)
	local s = parent:FindFirstChild(name) or Instance.new(class)
	s.Name, s.Source, s.Parent = name, source, parent
end
script("ModuleScript", "BelowWinch", RS, SOURCES.Module)
script("Script", "BelowWinchServer", SSS, SOURCES.Server)
script("LocalScript", "BelowWinchClient", Starter, SOURCES.Client)
for s, src in plan do s.Source = src end
local fences = 0
for _, place in { ServerStorage, workspace } do -- the mines keep two copies of their gallery
	for _, f in place:GetDescendants() do
		if f.Name ~= "MouthFence" or f:IsDescendantOf(kept) then continue end
		local home_ = Instance.new("ObjectValue")
		home_.Name, home_.Value, home_.Parent = "Home", f.Parent, f
		f.Parent = kept
		fences += 1
	end
end
log(("winch hall: %d shapes, %d old parts of the cargo floor put away, %d things on the stage moved aside, %d fences put away"):format(count, gone, shifted, fences))
return done("WinchHall")
