-- Elysium: the new Diamond Cave, the old volcano that breathes (2 January 2027). Studio, Edit mode, playtest file, after cave_doors_2.lua and amethyst_geode.lua. Safe to run again.
-- Made by roblox/mines/build_diamond.py. The person approved look and upload on 2 January 2027.
-- Before: 1. import DiamondCave.glb (scale 1, "Import only as a model") and put the model DiamondCave into ServerStorage.MineImport.
--         2. upload gem.png and gem-light.png and write their numbers into PICTURES.
-- 1 The old entrance with its jump and loading screen goes to ServerStorage.DiamondUndo. 2 Cliff and ground stand at the mouth, the cave itself becomes
-- ServerStorage.MineModels.DiamondCave: one walks in, nothing loads. 3 The breath (MineBreath, BreathView), the shortcut, light and ore. 4 F2, Mines: go, deep, crust, breath now.
-- First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local PICTURES = { gem = 0, light = 0 } -- the two uploaded pictures
local NEON = false -- true if the diamonds stay dark in Play: small Neon facets glow instead. Also live: workspace:SetAttribute("CaveGlowNeon", true)
local AT = Vector3.new(3504, 478, -10728)
local PIECES = { -- name in the file, surface, place, size, solid, moving piece
--PIECES
}
local PATCHES = {
--PATCHES
}
local DATA = [==[
--DATA
]==]
local BREATH = [==[
--BREATH
]==]
local VIEW = [==[
--VIEW
]==]
local GLOW = [==[
--GLOW
]==]
-- own = a MaterialVariant of the game
local SURFACES: { [string]: any } = {
	Basalt = { own = "WS_rock_pass_a", colour = Color3.fromRGB(112, 112, 124), fine = true },
	Lava = { own = "WS_rock_pass_a", colour = Color3.fromRGB(92, 86, 88), fine = true },
	Crust = { own = "WS_rock_pass_a", colour = Color3.fromRGB(70, 62, 62) },
	Fire = { neon = true, colour = Color3.fromRGB(255, 96, 28) },
	Turf = { own = "Painted_meadow", colour = Color3.fromRGB(128, 124, 88), ground = "Grass" }, -- takes the colour of the land beside it
	Hill = { own = "WS_rock_pass_a", colour = Color3.fromRGB(150, 150, 160) },
	Gem = { picture = "gem", colour = Color3.new(1, 1, 1), glow = true },
	Core = { neon = true, core = true, colour = Color3.fromRGB(168, 204, 255), glow = true },
}
local OUTSIDE = { "^Basalt_Front", "^Ground_", "^Glow_front", "^Core_front" } -- stands on the map for everybody to see; the rest is the mine and comes when somebody is near
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local ServerStorage, MaterialService, AssetService = game:GetService("ServerStorage"), game:GetService("MaterialService"), game:GetService("AssetService")
local SES, CS, SSS = game:GetService("ScriptEditorService"), game:GetService("CollectionService"), game:GetService("ServerScriptService")
local map = workspace:FindFirstChild("ElysiumMap")
local doors, ground = map and map:FindFirstChild("CaveEntrances"), map and map:FindFirstChild("Ground")
local home = doors and doors:FindFirstChild("DiamondCave")
local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local mines, models = game:GetService("ReplicatedStorage"):FindFirstChild("Mines"), ServerStorage:FindFirstChild("MineModels")
local data = mines and mines:FindFirstChild("Data")
local kept = ServerStorage:FindFirstChild("DiamondUndo")
if not (home and ground and starter and data and models) then return "NOTHING CHANGED. CaveEntrances.DiamondCave, Ground, StarterPlayerScripts, Mines.Data or MineModels is missing" end
local said, wrong, todo = {}, {}, {}
local function at_(path: string): any
	local at: any = game
	for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end
	return at
end
local function once(s: string, t: string): number?
	local a, b = s:find(t, 1, true)
	return (a and not s:find(t, b + 1, true)) and a or nil
end
for _, c in ipairs(PATCHES) do
	local at = at_(c[1])
	if not at then table.insert(wrong, c[1] .. " is missing") continue end
	local src = at.Source:gsub("\r\n", "\n")
	local inside = once(src, c[3]) ~= nil -- the new text may hold the old one in it
	local from, to = c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if inside ~= (MODE == "undo") then table.insert(said, at.Name .. ": already done")
	elseif once(src, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once: " .. from:sub(1, 70)) end
end
local found: { [string]: MeshPart } = {}
if MODE ~= "undo" and not kept then
	local box = ServerStorage:FindFirstChild("MineImport")
	local raw = box and box:FindFirstChild("DiamondCave")
	for _, d in ipairs(raw and raw:GetDescendants() or {}) do if d:IsA("MeshPart") then found[(d.Name:gsub("%.%d+$", ""))] = d end end
	for _, q in ipairs(PIECES) do
		local p = found[q[1]]
		if not p then table.insert(wrong, q[1] .. " is not in ServerStorage.MineImport.DiamondCave")
		elseif (p.Size - Vector3.new(q[6], q[7], q[8])).Magnitude > 0.15 then table.insert(wrong, q[1] .. " has another size: import it at scale 1") end
	end
	for n, id in PICTURES do if id == 0 then table.insert(wrong, "PICTURES." .. n .. " has no number yet") end end
	for n, s in SURFACES do if s.own and not MaterialService:FindFirstChild(s.own, true) then table.insert(wrong, n .. ": the surface " .. s.own .. " is not in MaterialService") end end
end
if MODE == "undo" and not kept then table.insert(wrong, "nothing to undo: ServerStorage.DiamondUndo is missing") end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then return ("ready: %d texts to change, %s, %d old things go to storage\n%s"):format(#todo, kept and "the cave is in" or #PIECES .. " pieces to put in", kept and 0 or #home:GetChildren(), table.concat(said, "\n")) end

local function put(parent: Instance, class: string, name: string, source: string)
	local s = parent:FindFirstChild(name) or Instance.new(class)
	s.Name = name
	s.Parent = parent
	SES:UpdateSourceAsync(s, function() return source end)
end
if MODE == "undo" then
	for _, q in { { home, "Cliff" }, { models, "DiamondCave" }, { ground, "Mine_DiamondCave" }, { data, "DiamondCave" }, { SSS, "MineBreath" }, { starter, "BreathView" } } do
		local g = q[1]:FindFirstChild(q[2])
		if g then g:Destroy() end
	end
	for _, c in ipairs((kept :: Instance):GetChildren()) do c.Parent = home end
	(kept :: Instance):Destroy() -- GeodeGlow stays: the Amethyst Cave uses it too
elseif not kept then
	-- the land beside the mouth gives the turf its colour
	local best, colour = math.huge, nil
	local near = ground:FindFirstChild("NewLandGround")
	for _, w in ipairs(near and near:GetDescendants() or {}) do
		if w:IsA("WedgePart") and w:GetAttribute("Ground") == "Grass" then
			local d = (w.Position - AT - Vector3.new(-52, 0, -105)).Magnitude
			if d < best then best, colour = d, w.Color end
		end
	end
	local cliff, cave, pieces = Instance.new("Model"), Instance.new("Model"), Instance.new("Folder")
	cliff.Name, cliff.WorldPivot, cliff.ModelStreamingMode = "Cliff", CFrame.new(AT), Enum.ModelStreamingMode.Atomic
	cave.Name, cave.WorldPivot = "DiamondCave", CFrame.new() -- a mine's model lies with its zero in the middle of the world; MinePlace puts it where it belongs
	pieces.Name = "Pieces"
	pieces.Parent = cave
	local function skin(s: any): SurfaceAppearance
		local a = Instance.new("SurfaceAppearance") :: any
		a.ColorMapContent = Content.fromAssetId(PICTURES[s.picture])
		a.EmissiveMaskContent = Content.fromAssetId(PICTURES.light)
		a.EmissiveTint, a.EmissiveStrength = Color3.fromRGB(190, 214, 255), 0.3
		return a
	end
	for _, q in ipairs(PIECES) do -- first make them all, then change the place
		local s, solid, out = SURFACES[q[2]], q[9], false
		for _, n in OUTSIDE do out = out or string.match(q[1], n) ~= nil end
		local p = found[q[1]]:Clone()
		p:ClearAllChildren()
		-- the property alone does not change the real collision; rock pieces must meet without cracks, so the fine ones stay whole from afar
		local made = AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = if solid then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box, RenderFidelity = if s.fine then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic })
		p:ApplyMesh(made)
		p.Name, p.Size = q[1], Vector3.new(q[6], q[7], q[8])
		p.CFrame = CFrame.new((if out then AT else Vector3.zero) + Vector3.new(q[3], q[4], q[5])) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
		p.Color = if s.ground and colour then colour else s.colour
		if s.own then
			local v = MaterialService:FindFirstChild(s.own, true) :: MaterialVariant
			p.Material, p.MaterialVariant = v.BaseMaterial, v.Name
		elseif s.neon then
			p.Material, p.Transparency = Enum.Material.Neon, if s.core then 1 else 0
			if s.core then p:SetAttribute("Core", true) end
		else
			p.Material = Enum.Material.SmoothPlastic
			skin(s).Parent = p
		end
		if s.ground then p:SetAttribute("Ground", s.ground) end
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, solid, solid
		p.CastShadow = not s.neon and (solid or not s.glow)
		if solid and q[2] ~= "Turf" then CS:AddTag(p, "NoParkour") end -- the breath is the only way up
		if s.glow then
			p:SetAttribute("Low", 0.25) p:SetAttribute("High", 1.3) p:SetAttribute("Reach", 34) -- PROPOSED, tune in Play
			CS:AddTag(p, "CaveGlow")
		end
		if q[10] then -- the thin crust: seven pieces, each its own model
			local m = Instance.new("Model")
			m.Name = q[10]
			p:SetAttribute("Solid", true)
			p.Parent = m
			m.WorldPivot = CFrame.new(q[3], q[4], q[5])
			m.Parent = pieces
		else
			p.Parent = if out then cliff else cave
		end
	end
	local box = Instance.new("Folder")
	box.Name = "DiamondUndo"
	box.Parent = ServerStorage
	for _, c in ipairs(home:GetChildren()) do c.Parent = box end
	kept = box
	cliff.Parent, cave.Parent = home, models
	local mark = Instance.new("Folder") -- tells MinePlace that the ground is open here
	mark.Name = "Mine_DiamondCave"
	mark.Parent = ground
end
if MODE == "install" then
	if NEON then workspace:SetAttribute("CaveGlowNeon", true) end
	put(starter, "LocalScript", "GeodeGlow", GLOW)
	put(starter, "LocalScript", "BreathView", VIEW)
	put(SSS, "ModuleScript", "MineBreath", BREATH)
	put(data, "ModuleScript", "DiamondCave", DATA)
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		s = s:gsub("\r\n", "\n")
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	table.insert(said, t[1].Name .. ": changed")
end
return MODE .. " done\n" .. table.concat(said, "\n")
