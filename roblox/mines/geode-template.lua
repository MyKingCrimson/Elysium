-- Elysium: the Amethyst Cave's new mouth, a broken geode (2 January 2027). Studio, Edit mode, playtest file, after cave_doors_2.lua. Safe to run again.
-- Made by roblox/mines/build_geode.py. The person approved look and upload on 2 January 2027.
-- Before: 1. import AmethystMouth.glb (scale 1, "Import only as a model") and put the model AmethystMouth into ServerStorage.MineImport.
--         2. upload crystal.png, crystal-light.png and rind.png and write their numbers into PICTURES.
-- 1 The old rock with its 1,725 unseen wedges goes to ServerStorage.GeodeUndo. 2 The geode stands in its place. 3 Crystals glow round whoever walks in (GeodeGlow).
-- 4 F2 Travel sets one down where the whole geode is in view.
-- First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local PICTURES = { crystal = 0, light = 0, rind = 0 } -- the three uploaded pictures
local NEON = false -- true if the crystals stay dark in Play: small Neon facets glow instead. Also live: workspace:SetAttribute("CaveGlowNeon", true)
local AT = Vector3.new(-5150, 207, 4752)
local PIECES = { -- name in the file, surface, place, size, solid
--PIECES
}
local LIGHTS = { { -2, 13, 1, 30, 1.1 }, { -14, 12, 4, 30, 1.3 }, { -25, 8, 3, 24, 1.1 } } -- place from the middle, reach, brightness with somebody near
local PATCHES = {
--PATCHES
}
local GLOW = [==[
--GLOW
]==]
-- own = a MaterialVariant of the game
local SURFACES: { [string]: any } = {
	Rock = { own = "WS_rock_pass_a", colour = Color3.fromRGB(206, 206, 216) },
	In = { own = "WS_rock_pass_a", colour = Color3.fromRGB(96, 66, 158) },
	Earth = { own = "Painted_earth", colour = Color3.fromRGB(150, 128, 112) },
	Turf = { own = "Painted_meadow", colour = Color3.fromRGB(98, 110, 66), ground = "Grass" }, -- takes the colour of the land beside it
	Root = { own = "MineBark", colour = Color3.fromRGB(134, 104, 80), soft = true },
	Rind = { picture = "rind", colour = Color3.new(1, 1, 1) },
	Crystal = { picture = "crystal", colour = Color3.new(1, 1, 1), glow = true },
	Core = { neon = true, colour = Color3.fromRGB(150, 62, 255), glow = true, soft = true },
}
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local ServerStorage, MaterialService, AssetService = game:GetService("ServerStorage"), game:GetService("MaterialService"), game:GetService("AssetService")
local SES, CS = game:GetService("ScriptEditorService"), game:GetService("CollectionService")
local map = workspace:FindFirstChild("ElysiumMap")
local doors = map and map:FindFirstChild("CaveEntrances")
local home = doors and doors:FindFirstChild("AmethystCave")
local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local kept = ServerStorage:FindFirstChild("GeodeUndo")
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
if not home then return "NOTHING CHANGED. CaveEntrances.AmethystCave is missing" end
if not starter then return "NOTHING CHANGED. StarterPlayerScripts is missing" end
for _, c in ipairs(PATCHES) do
	local at = at_(c[1])
	if not at then table.insert(wrong, c[1] .. " is missing") continue end
	local src = at.Source:gsub("\r\n", "\n")
	local from, to = c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if once(src, to) then table.insert(said, at.Name .. ": already done")
	elseif once(src, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once: " .. from:sub(1, 70)) end
end
local found: { [string]: MeshPart } = {}
if MODE ~= "undo" and not kept then
	local box = ServerStorage:FindFirstChild("MineImport")
	local raw = box and box:FindFirstChild("AmethystMouth")
	for _, d in ipairs(raw and raw:GetDescendants() or {}) do if d:IsA("MeshPart") then found[(d.Name:gsub("%.%d+$", ""))] = d end end
	for _, q in ipairs(PIECES) do
		local p = found[q[1]]
		if not p then table.insert(wrong, q[1] .. " is not in ServerStorage.MineImport.AmethystMouth")
		elseif (p.Size - Vector3.new(q[6], q[7], q[8])).Magnitude > 0.15 then table.insert(wrong, q[1] .. " has another size: import it at scale 1") end
	end
	for n, id in PICTURES do if id == 0 then table.insert(wrong, "PICTURES." .. n .. " has no number yet") end end
	for n, s in SURFACES do if s.own and not MaterialService:FindFirstChild(s.own, true) then table.insert(wrong, n .. ": the surface " .. s.own .. " is not in MaterialService") end end
end
if MODE == "undo" and not kept then table.insert(wrong, "nothing to undo: ServerStorage.GeodeUndo is missing") end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then return ("ready: %d texts to change, %s, %d old things go to storage\n%s"):format(#todo, kept and "the geode is in" or #PIECES .. " pieces to put in", kept and 0 or #home:GetChildren(), table.concat(said, "\n")) end

if MODE == "undo" then
	local g = home:FindFirstChild("Geode")
	if g then g:Destroy() end
	for _, c in ipairs((kept :: Instance):GetChildren()) do c.Parent = home end
	(kept :: Instance):Destroy()
	local s = starter:FindFirstChild("GeodeGlow")
	if s then s:Destroy() end
elseif not kept then
	-- the land beside the hole gives the turf its colour
	local best, colour, ground = math.huge, nil, map:FindFirstChild("Ground")
	local near = ground and ground:FindFirstChild("NewLandGround")
	for _, w in ipairs(near and near:GetDescendants() or {}) do
		if w:IsA("WedgePart") and w:GetAttribute("Ground") == "Grass" then
			local d = (w.Position - AT).Magnitude
			if d < best then best, colour = d, w.Color end
		end
	end
	local geode = Instance.new("Model")
	geode.Name, geode.WorldPivot = "Geode", CFrame.new(AT)
	local function skin(s: any): SurfaceAppearance
		local a = Instance.new("SurfaceAppearance") :: any
		a.ColorMapContent = Content.fromAssetId(PICTURES[s.picture])
		if s.glow then
			a.EmissiveMaskContent = Content.fromAssetId(PICTURES.light)
			a.EmissiveTint, a.EmissiveStrength = Color3.fromRGB(158, 84, 255), 0.35
		end
		return a
	end
	for _, q in ipairs(PIECES) do -- first make them all, then change the place
		local s, solid = SURFACES[q[2]], q[9]
		local p = found[q[1]]:Clone()
		p:ClearAllChildren()
		local made = AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = if solid then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }) -- the property alone does not change the real collision
		p:ApplyMesh(made)
		p.Name, p.Size = q[1], Vector3.new(q[6], q[7], q[8])
		p.CFrame = CFrame.new(AT + Vector3.new(q[3], q[4], q[5])) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
		p.Color = if s.ground and colour then colour else s.colour
		if s.own then
			local v = MaterialService:FindFirstChild(s.own, true) :: MaterialVariant
			p.Material, p.MaterialVariant = v.BaseMaterial, v.Name
		elseif s.neon then
			p.Material, p.Transparency = Enum.Material.Neon, 1
			p:SetAttribute("Core", true)
		else
			p.Material = Enum.Material.SmoothPlastic
			skin(s).Parent = p
		end
		if s.ground then p:SetAttribute("Ground", s.ground) end
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, solid, solid
		p.CastShadow = not s.soft and (solid or not s.glow)
		if solid and q[2] ~= "Earth" and q[2] ~= "Turf" then CS:AddTag(p, "NoParkour") end
		if s.glow then
			p:SetAttribute("Low", 0.3) p:SetAttribute("High", 1.7) p:SetAttribute("Reach", 30) -- PROPOSED, tune in Play
			CS:AddTag(p, "CaveGlow")
		end
		p.Parent = geode
	end
	for i, l in ipairs(LIGHTS) do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = "Light" .. i, Vector3.one, 1, true, false, false, false, false
		p.Position = AT + Vector3.new(l[1], l[2], l[3])
		local b = Instance.new("PointLight")
		b.Color, b.Range, b.Brightness, b.Shadows = Color3.fromRGB(164, 100, 255), l[4], 0.2, false
		b:SetAttribute("Low", 0.2) b:SetAttribute("High", l[5]) b:SetAttribute("Reach", 34)
		CS:AddTag(b, "CaveGlow")
		b.Parent = p
		p.Parent = geode
	end
	kept = Instance.new("Folder");
	(kept :: Folder).Name = "GeodeUndo";
	(kept :: Folder).Parent = ServerStorage
	for _, c in ipairs(home:GetChildren()) do c.Parent = kept end
	geode.Parent = home
end
workspace:SetAttribute("CaveGlowNeon", if MODE == "install" then NEON else nil)
if MODE == "install" then
	local s = starter:FindFirstChild("GeodeGlow") or Instance.new("LocalScript")
	s.Name = "GeodeGlow"
	s.Parent = starter
	SES:UpdateSourceAsync(s, function() return GLOW end)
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
