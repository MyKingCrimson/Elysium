-- 15_cliff_and_ground.lua: the Rope Harbour's new cliff, the Halfway Rock's new ground, and the quiet stone picture on every rock that wore the blotched one. Built by tools/winch.py.
-- Edit mode, after 14; safe to run again. The old shapes stay where they are, unseen: they still carry and stop people, so every way is as it was walked.
-- Only the harbour's western cliff and the dark sheet behind it let go: their solid shape reached into the winch hall. Plain unseen boxes stand in their place.
-- Undo: _G.BelowUndo = true, then run again.
--@BASE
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
for _, b in { @WALL } do -- east, north, up, then the size the same way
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
