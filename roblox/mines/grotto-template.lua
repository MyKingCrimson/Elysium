-- Elysium: the Sapphire Cave's new mouth, a blue grotto over a spring (2 January 2027). Studio, Edit mode, playtest file, after diamond_cave.lua. Safe to run again.
-- Made by roblox/mines/build_grotto.py. The person approved look and upload on 2 January 2027.
-- Before: 1. import SapphireMouth.glb (scale 1, "Import only as a model") and put the model SapphireMouth into ServerStorage.MineImport.
--         2. upload sapphire.png and sapphire-light.png and write their numbers into PICTURES.
-- 1 The old shore entrance and the old mouth's pieces go to ServerStorage.SapphireUndo; the mine behind stays as it is. 2 Grotto, pool bed, path, crystals and birches stand on the map;
-- the first stretch of the old tunnel makes room. 3 Water, day and lamps of the new pool. One wades in and swims, nothing loads and nobody is moved.
-- First "check", then "install"; "undo" puts everything back. After "install" it feels its way in and out and says where something unseen is in the way.
local MODE = "check"
local PICTURES = { sapphire = 0, light = 0 } -- the two uploaded pictures
local NEON = false -- true if the sapphires stay dark in Play: small Neon facets glow instead. Also live: workspace:SetAttribute("CaveGlowNeon", true)
local AT = Vector3.new(2480, 48, 2260)
local PIECES = { -- name in the file, surface, place, size, solid, on the map (else a piece of the mine)
--PIECES
}
local PATCHES = {
--PATCHES
}
local GROUND = { --GROUND } -- triangles one walks on, three corners each
local PROBES = { --PROBES } -- the way in, feet: studs of the mine
local GLOW = [==[
--GLOW
]==]
-- pieces of the old mouth; what has a new piece of the same name is shortened, the rest goes
local OLD = { "Turf_01", "Turf_02", "Turf_03", "Turf_04", "Turf_93", "Land_01", "Land_91", "Bark_birch_01", "Foliage_leaf_01", "Stone_stone_01", "Floor_01", "Bronze_bronze_01", "Rock_01", "Floor_02", "Crystal_gem_01", "Crystal_gem_02" }
-- own = a MaterialVariant of the game
local SURFACES: { [string]: any } = {
	Rock = { own = "WS_rock_pass_a", colour = Color3.fromRGB(196, 186, 168), fine = true },
	Turf = { own = "Painted_meadow", colour = Color3.fromRGB(92, 90, 60), ground = "Grass" }, -- takes the colour of the land beside it
	Earth = { own = "Painted_earth", colour = Color3.fromRGB(150, 124, 92), ground = "Earth" },
	Rope = { material = Enum.Material.Fabric, colour = Color3.fromRGB(150, 122, 82) },
	Root = { own = "MineBark", colour = Color3.fromRGB(132, 104, 76) },
	Iron = { material = Enum.Material.Metal, colour = Color3.fromRGB(44, 44, 50) },
	Birch = { material = Enum.Material.SmoothPlastic, colour = Color3.new(1, 1, 1) },
	Leaf = { material = Enum.Material.SmoothPlastic, colour = Color3.new(1, 1, 1) },
	Crystal = { picture = "sapphire", colour = Color3.new(1, 1, 1), glow = true },
	Core = { neon = true, core = true, colour = Color3.fromRGB(70, 140, 255), glow = true },
	Mine = {}, -- wears what the old piece wore
}
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local ServerStorage, MaterialService, AssetService = game:GetService("ServerStorage"), game:GetService("MaterialService"), game:GetService("AssetService")
local SES, CS = game:GetService("ScriptEditorService"), game:GetService("CollectionService")
local map = workspace:FindFirstChild("ElysiumMap")
local doors, ground = map and map:FindFirstChild("CaveEntrances"), map and map:FindFirstChild("Ground")
local home = doors and doors:FindFirstChild("SapphireCave")
local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local models = ServerStorage:FindFirstChild("MineModels")
local model = models and models:FindFirstChild("SapphireCave")
local kept = ServerStorage:FindFirstChild("SapphireUndo")
if not (home and ground and starter and model) then return "NOTHING CHANGED. CaveEntrances.SapphireCave, Ground, StarterPlayerScripts or MineModels.SapphireCave is missing" end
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
	local raw = box and box:FindFirstChild("SapphireMouth")
	for _, d in ipairs(raw and raw:GetDescendants() or {}) do if d:IsA("MeshPart") then found[(d.Name:gsub("%.%d+$", ""))] = d end end
	for _, q in ipairs(PIECES) do
		local p = found[q[1]]
		if not p then table.insert(wrong, q[1] .. " is not in ServerStorage.MineImport.SapphireMouth")
		elseif (p.Size - Vector3.new(q[6], q[7], q[8])).Magnitude > 0.15 then table.insert(wrong, q[1] .. " has another size: import it at scale 1") end
	end
	for _, n in OLD do if not model:FindFirstChild(n) then table.insert(wrong, "MineModels.SapphireCave has no " .. n) end end
	for n, id in PICTURES do if id == 0 then table.insert(wrong, "PICTURES." .. n .. " has no number yet") end end
	for n, s in SURFACES do if s.own and not MaterialService:FindFirstChild(s.own, true) then table.insert(wrong, n .. ": the surface " .. s.own .. " is not in MaterialService") end end
end
if MODE == "undo" and not kept then table.insert(wrong, "nothing to undo: ServerStorage.SapphireUndo is missing") end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then return ("ready: %d texts to change, %s, %d old things go to storage\n%s"):format(#todo, kept and "the grotto is in" or #PIECES .. " pieces to put in", kept and 0 or #home:GetChildren() + #OLD, table.concat(said, "\n")) end

local function put(parent: Instance, class: string, name: string, source: string)
	local s = parent:FindFirstChild(name) or Instance.new(class)
	s.Name = name
	s.Parent = parent
	SES:UpdateSourceAsync(s, function() return source end)
end
local function folder(parent: Instance, name: string): Instance
	local f = parent:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function grows(p: BasePart)
	p:SetAttribute("Ground", "Grass")
	CS:AddTag(p, "GrassGround")
end
if MODE == "undo" then
	local new = home:FindFirstChild("Grotto")
	if new then new:Destroy() end
	for _, q in ipairs(PIECES) do
		local p = not q[10] and model:FindFirstChild(q[1])
		if p then p:Destroy() end
	end
	for _, c in ipairs(kept.Entrance:GetChildren()) do c.Parent = home end
	for _, c in ipairs(kept.Mine:GetChildren()) do c.Parent = model end
	for _, f in ipairs(kept.Unseen:GetChildren()) do
		for _, c in ipairs(f:GetChildren()) do c.Parent = folder(model, f.Name) end
	end
	kept:Destroy() -- GeodeGlow stays: the other crystal caves use it too
elseif not kept then
	-- the land beside the mouth gives the turf its colour
	local best, colour = math.huge, nil
	local near = ground:FindFirstChild("NewLandGround")
	for _, w in ipairs(near and near:GetDescendants() or {}) do
		if w:IsA("WedgePart") and w:GetAttribute("Ground") == "Grass" then
			local d = (w.Position - AT - Vector3.new(0, 4, 50)).Magnitude
			if d < best then best, colour = d, w.Color end
		end
	end
	local short = {} -- the shortened pieces of the mine, put in at the end
	local grotto = Instance.new("Model")
	grotto.Name, grotto.WorldPivot, grotto.ModelStreamingMode = "Grotto", CFrame.new(AT), Enum.ModelStreamingMode.Atomic
	for _, q in ipairs(PIECES) do -- first make them all, then change the place
		local s, solid = SURFACES[q[2]], q[9]
		local p = found[q[1]]:Clone()
		p:ClearAllChildren()
		-- the property alone does not change the real collision; rock pieces must meet without cracks, so the fine ones stay whole from afar
		local made = AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = if solid then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box, RenderFidelity = if s.fine or not q[10] then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic })
		p:ApplyMesh(made)
		p.Name, p.Size = q[1], Vector3.new(q[6], q[7], q[8])
		p.CFrame = CFrame.new((if q[10] then AT else Vector3.zero) + Vector3.new(q[3], q[4], q[5])) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, solid, solid
		if not q[10] then
			local o = model:FindFirstChild(q[1])
			p.Color, p.Material, p.MaterialVariant, p.Transparency, p.Reflectance, p.CastShadow, p.DoubleSided = o.Color, o.Material, o.MaterialVariant, o.Transparency, o.Reflectance, o.CastShadow, o.DoubleSided
			for n, v in o:GetAttributes() do p:SetAttribute(n, v) end
			for _, t in CS:GetTags(o) do CS:AddTag(p, t) end
			for _, c in ipairs(o:GetChildren()) do c:Clone().Parent = p end
			table.insert(short, p)
			continue
		end
		p.Color = if s.ground == "Grass" and colour then colour else s.colour
		if s.own then
			local v = MaterialService:FindFirstChild(s.own, true) :: MaterialVariant
			p.Material, p.MaterialVariant = v.BaseMaterial, v.Name
		elseif s.neon then
			p.Material, p.Transparency = Enum.Material.Neon, 1
			p:SetAttribute("Core", true)
		elseif s.picture then
			p.Material = Enum.Material.SmoothPlastic
			local a = Instance.new("SurfaceAppearance") :: any
			a.ColorMapContent = Content.fromAssetId(PICTURES[s.picture])
			a.EmissiveMaskContent = Content.fromAssetId(PICTURES.light)
			a.EmissiveTint, a.EmissiveStrength = Color3.fromRGB(110, 176, 255), 0.3
			a.Parent = p
		else p.Material = s.material end
		if s.ground == "Grass" then grows(p) elseif s.ground then p:SetAttribute("Ground", s.ground) end
		p.DoubleSided = s.fine or s.ground ~= nil
		p.CastShadow = not s.neon and (solid or not s.glow)
		if s.glow then
			p:SetAttribute("Low", 0.35) p:SetAttribute("High", 1.4) p:SetAttribute("Reach", 40) -- PROPOSED, tune in Play
			CS:AddTag(p, "CaveGlow")
		end
		p.Parent = grotto
	end
	-- Roblox's own collision would close the pool with an unseen lid, so its bed is walked on through thin unseen wedges
	local bed = folder(grotto, "Bed")
	for i = 1, #GROUND, 9 do
		local function corner(k: number): Vector3 return AT + Vector3.new(GROUND[i + k], GROUND[i + k + 1], GROUND[i + k + 2]) end
		local a, b, c = corner(0), corner(3), corner(6)
		local ab, ac, bc = b - a, c - a, c - b -- a becomes the corner across from the longest side
		if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then c, a = a, c elseif ac:Dot(ac) > bc:Dot(bc) and ac:Dot(ac) > ab:Dot(ab) then a, b = b, a end
		ab, ac, bc = b - a, c - a, c - b
		if ac:Cross(ab).Magnitude < 0.05 then continue end
		local right = ac:Cross(ab).Unit
		local up, back = bc:Cross(right).Unit, bc.Unit
		local height = math.max(math.abs(ab:Dot(up)), 0.05)
		local down = if right.Y > 0 then right * -0.15 else right * 0.15 -- its upper side lies on the ground one sees
		for _, w in { { (a + b) / 2, right, up, back, math.abs(ab:Dot(back)) }, { (a + c) / 2, right * -1, up, back * -1, math.abs(ac:Dot(back)) } } do
			local p = Instance.new("WedgePart")
			p.Name, p.Size, p.CFrame = "Bed", Vector3.new(0.3, height, math.max(w[5], 0.05)), CFrame.fromMatrix(w[1] + down, w[2], w[3], w[4])
			p.Transparency, p.Anchored, p.CanTouch, p.CastShadow, p.Material = 1, true, false, false, Enum.Material.Ground
			p.Parent = bed
		end
	end
	for _, l in { { 0, -7.6, -15.5, 1.9, 30 }, { -3, -2.4, -8, 0.9, 22 } } do -- the light that says: dive here. East, up, south of the spring; brightness, reach
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position = "Light", Vector3.one, AT + Vector3.new(l[1], l[2], l[3])
		p.Transparency, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = 1, true, false, false, false, false
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Shadows, light.Brightness = Color3.fromRGB(70, 150, 255), l[5], false, 0
		light:SetAttribute("Low", l[4] * 0.6) light:SetAttribute("High", l[4]) light:SetAttribute("Reach", 60)
		light.Parent = p
		CS:AddTag(light, "CaveGlow")
		p.Parent = grotto
	end
	local glass = Instance.new("Part")
	glass.Name, glass.Size, glass.Position, glass.Color, glass.Material = "LampGlass", Vector3.new(0.9, 1.3, 0.9), AT + Vector3.new(--LAMP), Color3.fromRGB(255, 150, 64), Enum.Material.Neon
	glass.Anchored, glass.CanCollide, glass.CanTouch, glass.CanQuery, glass.CastShadow = true, false, false, false, false
	glass.Parent = grotto
	-- everything is made: now the places change
	kept = Instance.new("Folder")
	kept.Name = "SapphireUndo"
	local was, mine, unseen = folder(kept, "Entrance"), folder(kept, "Mine"), folder(kept, "Unseen")
	for _, c in ipairs(home:GetChildren()) do c.Parent = was end
	for _, n in OLD do model:FindFirstChild(n).Parent = mine end
	local ridge = model:FindFirstChild("Ridge") -- the unseen ground of the old turf
	if ridge then ridge.Parent = mine end
	for _, f in ipairs(model:GetChildren()) do -- unseen plugs and floors of the old mouth would stand in the new one
		if f:IsA("Folder") and f.Name ~= "Pieces" then
			for _, p in ipairs(f:GetChildren()) do
				if p:IsA("BasePart") and p.Position.X < 14 and p.Position.Y > -24 then p.Parent = folder(unseen, f.Name) end
			end
		end
	end
	kept.Parent = ServerStorage
	for _, p in ipairs(short) do p.Parent = model end
	grotto.Parent = home
end
if MODE == "install" then
	if NEON then workspace:SetAttribute("CaveGlowNeon", true) end
	put(starter, "LocalScript", "GeodeGlow", GLOW)
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		s = s:gsub("\r\n", "\n")
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	table.insert(said, t[1].Name .. ": changed")
end
if MODE == "install" then -- feel the way in and out: is there ground, and is the water free
	local spot = CFrame.new(AT) * CFrame.Angles(0, math.pi / 2, 0)
	local try = model:Clone()
	try.WorldPivot = CFrame.identity
	try:PivotTo(spot)
	try.Parent = workspace
	local odd = 0
	local function note(s: string) odd += 1 if odd <= 12 then table.insert(said, "LOOK AT: " .. s) end end
	local function name(r: RaycastResult?): string return if r then r.Instance:GetFullName() else "nothing" end
	local before: Vector3?
	for _, q in ipairs(PROBES) do
		local eye = spot * Vector3.new(q[1], q[2] + 3.4, q[3])
		local r = workspace:Raycast(eye, Vector3.new(0, -12, 0))
		if not r or math.abs(r.Position.Y - AT.Y - q[2]) > 1 then note(("ground at %.0f, %.1f, %.0f is %s (%s)"):format(q[1], q[2], q[3], r and ("%.1f"):format(r.Position.Y - AT.Y) or "missing", name(r))) end
		if before then
			local f = workspace:Raycast(before, eye - before) or workspace:Raycast(eye, before - eye)
			if f then note(("something in the way before %.0f, %.1f, %.0f: %s"):format(q[1], q[2], q[3], name(f))) end
		end
		before = eye
	end
	try:Destroy()
	table.insert(said, ("felt the way in: %d places, %d to look at"):format(#PROBES, odd))
end
return MODE .. " done\n" .. table.concat(said, "\n")
