-- 15_cliff_and_ground.lua: the Rope Harbour's new cliff, the Halfway Rock's new ground, and the quiet stone picture on every rock that wore the blotched one. Built by tools/winch.py.
-- Edit mode, after 14; safe to run again. The old shapes stay where they are, unseen: they still carry and stop people, so every way is as it was walked.
-- Only the harbour's western cliff and the dark sheet behind it let go: their solid shape reached into the winch hall. Plain unseen boxes stand in their place.
-- Undo: _G.BelowUndo = true, then run again.
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local CS = game:GetService("CollectionService")
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local lib = assert(ServerStorage:FindFirstChild("BelowLibrary"), "no BelowLibrary")
local home = workspace.Below
local NEW, HIDDEN, RESTONED = "BelowNewShape", "BelowOldShape", "BelowNewStone"
for _, d in CS:GetTagged(NEW) do d.Parent = nil end
for _, p in CS:GetTagged(HIDDEN) do
	if p:GetAttribute("LetGo") then p.CanCollide = true p:SetAttribute("LetGo", nil) end
	p.Transparency, p.CastShadow = 0, p:GetAttribute("Shadow") == true CS:RemoveTag(p, HIDDEN)
end
for _, p in CS:GetTagged(RESTONED) do
	local a = p:FindFirstChildOfClass("SurfaceAppearance")
	if a then a.Parent = nil end
	lib.Surfaces.rock:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = p
	CS:RemoveTag(p, RESTONED)
end
if undo then log("old cliff, old ground and old stone are back") return done("CliffAndGround") end

local SETS = { -- island, middle, pieces, which surface wears which picture, old parts that go out of sight
	{ "RopeHarbour", Vector3.new(-12400, -3000, -2400), { "NewBasaltA", "NewBasaltB", "NewBasaltC", "NewBasaltD", "NewBasaltBack" }, { shore = "basalt_foot" }, "^rope%-harbour%.Basalt" },
	{ "HalfwayRock", Vector3.new(1130, -3000, -2525), { "NewGround1", "NewGround2", "NewGround3", "NewGround4" }, {}, "^halfway%-rock%.Ground" },
}
for _, set in SETS do -- everything there? otherwise nothing is touched
	assert(home:FindFirstChild("Below_" .. set[1]), "missing island " .. set[1])
	for _, name in set[3] do assert(lib.Pieces:FindFirstChild(name), "missing piece " .. name .. ", run 14 first") end
end
for _, name in { "basalt_col", "rock_beds", "basalt_foot", "shore", "shingle" } do assert(lib.Surfaces:FindFirstChild(name), "missing picture " .. name) end
for _, set in SETS do
	local model, n, m = home["Below_" .. set[1]], 0, 0
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and string.find(p.Name, set[5]) then
			p:SetAttribute("Shadow", p.CastShadow)
			p.Transparency, p.CastShadow = 1, false
			CS:AddTag(p, HIDDEN)
			if string.find(p.Name, "BasaltA__rock") or string.find(p.Name, "BasaltBack") then p.CanCollide = false p:SetAttribute("LetGo", true) end
			m += 1
		end
	end
	assert(m > 0, "no old shapes found on " .. set[1])
	for _, name in set[3] do
		for _, src in lib.Pieces[name]:GetChildren() do
			local p = src:Clone()
			local s = p:GetAttribute("Surface")
			local plate = lib.Surfaces:FindFirstChild(set[4][s] or s)
			assert(plate, "no picture " .. tostring(s))
			local a = plate:FindFirstChildOfClass("SurfaceAppearance")
			if a then a:Clone().Parent = p else p.TextureID = plate.TextureID end
			p:SetAttribute("Surface", nil)
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, name ~= "NewBasaltBack"
			p.CFrame = CFrame.new(set[2]) * src.CFrame
			CS:AddTag(p, NEW)
			p.Parent = model
			n += 1
		end
	end
	log(("%s: %d new shapes, %d old ones unseen"):format(set[1], n, m))
end
local wall = Instance.new("Model")
wall.Name = "CliffWall"
for _, b in { { -466, -188, 20, 28, 8, 80 }, { -466, -194, 20, 20, 4, 80 }, { -462, -174, 20, 28, 20, 80 }, { -466, -198, 20, 12, 4, 80 }, { -444, -158, 20, 48, 4, 80 }, { -446, -162, 20, 36, 4, 80 }, { -434, -154, 20, 44, 4, 80 }, { -430, -150, 20, 44, 4, 80 }, { -446, -172, 20, 4, 16, 80 }, { -442, -170, 20, 4, 12, 80 }, { -424, -142, 20, 40, 12, 80 }, { -438, -168, 20, 4, 8, 80 }, { -434, -166, 20, 4, 4, 80 }, { -430, -130, 20, 4, 4, 80 }, { -402, -132, 20, 28, 8, 80 }, { -410, -126, 20, 4, 4, 80 }, { -402, -140, 20, 4, 8, 80 }, { -390, -124, 20, 28, 8, 80 }, { -398, -138, 20, 4, 4, 80 }, { -376, -118, 20, 40, 4, 80 }, { -394, -112, 20, 4, 8, 80 }, { -386, -130, 20, 4, 4, 80 }, { -368, -114, 20, 40, 4, 80 }, { -384, -102, 20, 8, 4, 80 }, { -366, -108, 20, 36, 8, 80 }, { -372, -122, 20, 8, 4, 80 }, { -338, -38, 20, 76, 4, 80 }, { -354, -102, 20, 36, 4, 80 }, { -364, -34, 20, 8, 4, 80 }, { -366, -30, 20, 4, 4, 80 }, { -344, -98, 20, 40, 4, 80 }, { -360, -42, 20, 8, 4, 80 }, { -342, -94, 20, 36, 4, 80 }, { -356, -46, 20, 8, 4, 80 }, { -352, -54, 20, 8, 4, 80 }, { -354, -50, 20, 4, 4, 80 }, { -338, -90, 20, 28, 4, 80 }, { -340, -62, 20, 24, 4, 80 }, { -350, -58, 20, 4, 4, 80 }, { -346, -106, 20, 4, 4, 80 }, { -338, -66, 20, 20, 4, 80 }, { -330, -82, 20, 28, 12, 80 }, { -334, -72, 20, 20, 8, 80 }, { -334, -56, 20, 20, 8, 80 }, { -328, -48, 20, 24, 8, 80 }, { -316, -42, 20, 32, 4, 80 }, { -310, -34, 20, 28, 4, 80 }, { -308, -74, 20, 24, 4, 80 }, { -312, -80, 20, 8, 8, 80 }, { -314, -46, 20, 4, 4, 80 }, { -300, -30, 20, 32, 4, 80 }, { -298, -70, 20, 28, 4, 80 }, { -304, -78, 20, 8, 4, 80 }, { -290, -24, 20, 36, 8, 80 }, { -290, -66, 20, 28, 4, 80 }, { -270, -18, 20, 60, 4, 80 }, { -280, -62, 20, 32, 4, 80 }, { -264, -14, 20, 64, 4, 80 }, { -260, -10, 20, 64, 4, 80 }, { -254, -6, 20, 68, 4, 80 }, { -270, -58, 20, 28, 4, 80 }, { -262, -54, 20, 28, 4, 80 }, { -240, -2, 20, 72, 4, 80 }, { -272, 2, 20, 8, 4, 80 }, { -274, 6, 20, 4, 4, 80 }, { -266, -22, 20, 12, 4, 80 }, { -254, -50, 20, 28, 4, 80 }, { -262, 10, 20, 4, 4, 80 }, { -242, -46, 20, 36, 4, 80 }, { -256, 6, 20, 8, 4, 80 }, { -250, -22, 20, 12, 4, 80 }, { -254, 2, 20, 4, 4, 80 }, { -232, -42, 20, 40, 4, 80 }, { -204, 54, 20, 96, 4, 80 }, { -224, 4, 20, 48, 8, 80 }, { -220, -38, 20, 40, 4, 80 }, { -232, 66, 20, 8, 4, 80 }, { -234, 70, 20, 4, 4, 80 }, { -206, 10, 20, 52, 4, 80 }, { -230, 60, 20, 4, 8, 80 }, { -208, -34, 20, 40, 4, 80 }, { -226, 46, 20, 4, 12, 80 }, { -222, -30, 20, 4, 4, 80 }, { -214, 30, 20, 20, 4, 80 }, { -222, 38, 20, 4, 12, 80 }, { -206, 18, 20, 28, 4, 80 }, { -212, 24, 20, 16, 8, 80 }, { -194, -30, 20, 44, 4, 80 }, { -188, 14, 20, 56, 4, 80 }, { -208, 42, 20, 16, 20, 80 }, { 60, 226, 20, 544, 4, 80 }, { -182, -26, 20, 52, 4, 80 }, { -192, 6, 20, 16, 4, 80 }, { -194, 42, 20, 12, 4, 80 }, { -198, 48, 20, 4, 8, 80 }, { -174, 58, 20, 44, 4, 80 }, { -190, 48, 20, 4, 8, 80 }, { -170, -22, 20, 36, 4, 80 }, { -170, 18, 20, 36, 4, 80 }, { -178, 50, 20, 20, 4, 80 }, { -168, 22, 20, 32, 4, 80 }, { -168, 62, 20, 32, 4, 80 }, { -166, -18, 20, 28, 4, 80 }, { -178, 26, 20, 4, 4, 80 }, { -158, 66, 20, 20, 4, 80 }, { -160, -14, 20, 8, 4, 80 }, { -160, 26, 20, 8, 4, 80 }, { -148, 70, 20, 8, 4, 80 }, { 230, 6, 20, 12, 4, 80 }, { 260, 2, 20, 64, 4, 80 }, { 232, 30, 20, 8, 44, 80 }, { 230, 122, 20, 4, 60, 80 }, { 234, 80, 20, 4, 56, 80 }, { 238, 34, 20, 4, 12, 80 }, { 242, 44, 20, 4, 16, 80 }, { 246, 56, 20, 4, 16, 80 }, { 250, 64, 20, 4, 8, 80 }, { 260, -46, 20, 16, 4, 80 }, { 254, -40, 20, 4, 8, 80 }, { 262, -38, 20, 12, 4, 80 }, { 260, -32, 20, 8, 8, 80 }, { 262, -52, 20, 4, 8, 80 }, { 262, -42, 20, 4, 4, 80 }, { 264, -20, 20, 8, 16, 80 }, { 270, -50, 20, 12, 4, 80 }, { 268, -10, 20, 8, 4, 80 }, { 270, -4, 20, 4, 8, 80 }, { 278, -54, 20, 12, 4, 80 }, { 274, -2, 20, 4, 4, 80 }, { 274, 8, 20, 4, 8, 80 }, { 278, 12, 20, 4, 8, 80 }, { 292, -58, 20, 24, 4, 80 }, { 302, -62, 20, 20, 4, 80 }, { 312, -66, 20, 24, 4, 80 }, { 326, -74, 20, 28, 4, 80 }, { 324, -70, 20, 24, 4, 80 }, { 330, -78, 20, 20, 4, 80 }, { 326, 128, 20, 4, 192, 80 }, { 336, -82, 20, 16, 4, 80 }, { 340, -86, 20, 8, 4, 80 }, { 346, -90, 20, 12, 4, 80 }, { 352, -94, 20, 8, 4, 80 }, { 358, -98, 20, 12, 4, 80 }, { 366, -102, 20, 12, 4, 80 }, { 372, -106, 20, 8, 4, 80 }, { 378, -110, 20, 12, 4, 80 }, { 386, -114, 20, 12, 4, 80 }, { 390, -118, 20, 12, 4, 80 }, { 396, -122, 20, 8, 4, 80 }, { 400, -126, 20, 8, 4, 80 }, { 406, -130, 20, 12, 4, 80 }, { 416, -134, 20, 16, 4, 80 }, { 420, -138, 20, 16, 4, 80 }, { 422, -142, 20, 12, 4, 80 }, { 428, -146, 20, 8, 4, 80 }, { 434, -150, 20, 12, 4, 80 }, { 440, -154, 20, 16, 4, 80 }, { 446, -158, 20, 12, 4, 80 }, { 448, -162, 20, 8, 4, 80 }, { 452, -166, 20, 8, 4, 80 }, { 456, -170, 20, 8, 4, 80 }, { 466, -174, 20, 20, 4, 80 }, { 470, -178, 20, 12, 4, 80 }, { 470, -182, 20, 4, 4, 80 }, { -460, -180, 200, 40, 40, 280 }, { -452, -204, 200, 40, 8, 280 }, { -412, -152, 200, 120, 16, 280 }, { -444, -212, 200, 40, 8, 280 }, { -408, -140, 200, 112, 8, 280 }, { -440, -220, 200, 32, 8, 280 }, { -436, -228, 200, 24, 8, 280 }, { -392, -132, 200, 112, 8, 280 }, { -432, -236, 200, 16, 8, 280 }, { -432, -172, 200, 16, 24, 280 }, { -388, -124, 200, 104, 8, 280 }, { -400, -168, 200, 48, 16, 280 }, { -400, -180, 200, 32, 8, 280 }, { -376, -116, 200, 80, 8, 280 }, { -372, -108, 200, 72, 8, 280 }, { -384, -100, 200, 16, 8, 280 }, { -372, -164, 200, 8, 8, 280 }, { -320, -40, 200, 112, 16, 280 }, { -344, -100, 200, 48, 8, 280 }, { -364, -28, 200, 8, 8, 280 }, { -340, -92, 200, 40, 8, 280 }, { -320, -52, 200, 80, 8, 280 }, { -336, -84, 200, 32, 8, 280 }, { -340, -68, 200, 24, 24, 280 }, { -324, -60, 200, 8, 8, 280 }, { -268, -28, 200, 104, 8, 280 }, { -264, -20, 200, 96, 8, 280 }, { -256, -8, 200, 96, 16, 280 }, { -284, -68, 200, 24, 8, 280 }, { -244, 4, 200, 104, 8, 280 }, { -272, -60, 200, 32, 8, 280 }, { -240, 12, 200, 96, 8, 280 }, { -268, 20, 200, 24, 8, 280 }, { -256, -52, 200, 32, 8, 280 }, { -232, -44, 200, 48, 8, 280 }, { -244, -36, 200, 24, 8, 280 }, { -200, 52, 200, 112, 8, 280 }, { -216, 20, 200, 48, 8, 280 }, { -220, 28, 200, 40, 8, 280 }, { -232, 68, 200, 16, 8, 280 }, { -196, 40, 200, 72, 16, 280 }, { -228, 60, 200, 8, 8, 280 }, { -208, -36, 200, 32, 8, 280 }, { 60, 228, 200, 552, 8, 280 }, { -200, -28, 200, 16, 8, 280 }, { -200, -4, 200, 16, 8, 280 }, { -172, 60, 200, 72, 8, 280 }, { -164, 68, 200, 56, 8, 280 }, { -160, 76, 200, 48, 8, 280 }, { -156, 44, 200, 8, 8, 280 }, { -148, 92, 200, 24, 24, 280 }, { -112, 108, 200, 64, 8, 280 }, { -120, 100, 200, 32, 8, 280 }, { -100, 116, 200, 40, 8, 280 }, { -84, 136, 200, 24, 32, 280 }, { -32, 148, 200, 80, 8, 280 }, { -44, 140, 200, 24, 8, 280 }, { -24, 156, 200, 64, 8, 280 }, { -12, 164, 200, 40, 8, 280 }, { 0, 172, 200, 32, 8, 280 }, { -8, 184, 200, 16, 16, 280 }, { 40, 184, 200, 64, 16, 280 }, { 44, 172, 200, 40, 8, 280 }, { 36, 196, 200, 24, 8, 280 }, { 40, 164, 200, 16, 8, 280 }, { 60, 164, 200, 8, 8, 280 }, { 92, 196, 200, 72, 8, 280 }, { 88, 208, 200, 64, 16, 280 }, { 84, 220, 200, 56, 8, 280 }, { 100, 188, 200, 56, 8, 280 }, { 100, 180, 200, 8, 8, 280 }, { 152, 180, 200, 80, 8, 280 }, { 160, 172, 200, 80, 8, 280 }, { 140, 164, 200, 24, 8, 280 }, { 160, 188, 200, 16, 8, 280 }, { 184, 164, 200, 48, 8, 280 }, { 236, 156, 200, 72, 8, 280 }, { 260, 4, 200, 72, 8, 280 }, { 232, 16, 200, 16, 16, 280 }, { 232, 128, 200, 16, 48, 280 }, { 264, -4, 200, 64, 8, 280 }, { 236, 64, 200, 8, 80, 280 }, { 244, 48, 200, 8, 32, 280 }, { 292, -52, 200, 88, 8, 280 }, { 260, -40, 200, 24, 16, 280 }, { 252, 64, 200, 8, 16, 280 }, { 264, -24, 200, 16, 16, 280 }, { 268, -12, 200, 8, 8, 280 }, { 276, 12, 200, 8, 8, 280 }, { 316, -60, 200, 72, 8, 280 }, { 300, -44, 200, 24, 8, 280 }, { 324, -68, 200, 56, 8, 280 }, { 336, -76, 200, 32, 8, 280 }, { 324, 128, 200, 8, 192, 280 }, { 360, -100, 200, 48, 8, 280 }, { 352, -92, 200, 32, 8, 280 }, { 348, -84, 200, 24, 8, 280 }, { 372, -108, 200, 40, 8, 280 }, { 384, -124, 200, 48, 8, 280 }, { 380, -116, 200, 40, 8, 280 }, { 404, -132, 200, 56, 8, 280 }, { 420, -148, 200, 72, 8, 280 }, { 416, -140, 200, 64, 8, 280 }, { 440, -156, 200, 32, 8, 280 }, { 452, -180, 200, 40, 24, 280 }, { 444, -196, 200, 8, 8, 280 }, { 448, -164, 200, 16, 8, 280 }, { 476, -176, 200, 8, 16, 280 }, { 484, -172, 200, 8, 8, 280 } } do -- east, north, up, then the size the same way
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency, p.CanTouch, p.CastShadow, p.Material = "CliffWall", true, 1, false, false, Enum.Material.Basalt
	p.Size = Vector3.new(b[4], b[6], b[5])
	p.CFrame = CFrame.new(Vector3.new(-12400, -3000, -2400) + Vector3.new(b[1], b[3], -b[2]))
	p.Parent = wall
end
CS:AddTag(wall, NEW)
wall.Parent = home.Below_RopeHarbour
log(#wall:GetChildren() .. " unseen boxes for the western cliff")
local blotched = lib.Surfaces.rock:FindFirstChildOfClass("SurfaceAppearance")
local quiet = lib.Surfaces.rock_beds:FindFirstChildOfClass("SurfaceAppearance")
local count = 0
for _, d in home:GetDescendants() do
	if d:IsA("SurfaceAppearance") and d.ColorMap == blotched.ColorMap and d.Parent and d.Parent:IsA("MeshPart") then
		local p = d.Parent
		local a = quiet:Clone()
		a.Color = d.Color
		a.Parent = p
		d.Parent = nil
		CS:AddTag(p, RESTONED)
		count += 1
	end
end
log(("quiet stone on %d rocks"):format(count))
return done("CliffAndGround")
