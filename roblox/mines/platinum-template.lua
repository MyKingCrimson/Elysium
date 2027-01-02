-- Elysium: the new Platinum Cave, "The Scales": great stones on needles that tip under weight (2 January 2027). Studio, Edit mode, playtest file, after sapphire_mouth.lua. Safe to run again.
-- Made by roblox/mines/build_platinum.py. The person approved look and upload on 2 January 2027.
-- Before: import PlatinumCave.glb (scale 1, "Import only as a model") and put the model PlatinumCave into ServerStorage.MineImport. No pictures.
-- 1 The old entrance with its door and jump goes to ServerStorage.PlatinumUndo. 2 Cliff, steps and fall stand on the map, the cave itself becomes
-- ServerStorage.MineModels.PlatinumGoldCave: one walks in through the gap beside the fall, nothing loads and nobody is moved. 3 The stones (MineScales, ScalesView), the shortcut, light, water and ore.
-- 4 F2, Mines: go, deep, the last stone, weigh as much as a full sack.
-- First "check", then "install"; "undo" puts everything back. After "install" it feels its way in and out and says where something unseen is in the way.
local MODE = "check"
local AT, TURN = Vector3.new(1448, 349.4, -6280), CFrame.Angles(0, math.pi, 0) -- the mine's zero, half a turn round
local PIECES = { -- name in the file, surface, place, size, solid, moving piece
--PIECES
}
local PATCHES = {
--PATCHES
}
local GROUND = { --GROUND } -- triangles one walks on, three corners each
local OUTER = --OUTER -- so many of them lie before the mouth, on the map
local PROBES = { --PROBES } -- the way in and the climb out of the water, feet: studs of the mine
local FALLS = { -- from, to, width, outside
--FALLS
}
local STREAM = { --STREAM }
local ROPE = --TIP -- on the last stone, and on the shelf under it
local DATA = [==[
--DATA
]==]
local SCALES = [==[
--SCALES
]==]
local VIEW = [==[
--VIEW
]==]
-- own = a MaterialVariant of the game
local SURFACES: { [string]: any } = {
	Rock = { own = "WS_rock_pass_a", colour = Color3.fromRGB(180, 186, 202), fine = true },
	Cliff = { own = "WS_rock_pass_a", colour = Color3.fromRGB(190, 194, 202), fine = true },
	Ore = { material = Enum.Material.Metal, colour = Color3.new(1, 1, 1), shine = 0.14 }, -- its colours are in the model
	Turf = { own = "Painted_meadow", colour = Color3.fromRGB(128, 124, 88), ground = "Grass" }, -- takes the colour of the land beside it
	Earth = { own = "Painted_earth", colour = Color3.fromRGB(140, 128, 112), ground = "Earth" },
}
local OUTSIDE = { "^Rock_cliff", "^Rock_step", "^Rock_loose", "^Ground_" } -- stands on the map for everybody to see; the rest is the mine and comes when somebody is near
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local ServerStorage, MaterialService, AssetService = game:GetService("ServerStorage"), game:GetService("MaterialService"), game:GetService("AssetService")
local SES, CS, SSS = game:GetService("ScriptEditorService"), game:GetService("CollectionService"), game:GetService("ServerScriptService")
local map = workspace:FindFirstChild("ElysiumMap")
local doors, ground = map and map:FindFirstChild("CaveEntrances"), map and map:FindFirstChild("Ground")
local home = doors and doors:FindFirstChild("PlatinumGoldCave")
local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local mines, models = game:GetService("ReplicatedStorage"):FindFirstChild("Mines"), ServerStorage:FindFirstChild("MineModels")
local data = mines and mines:FindFirstChild("Data")
local kept = ServerStorage:FindFirstChild("PlatinumUndo")
if not (home and ground and starter and data and models) then return "NOTHING CHANGED. CaveEntrances.PlatinumGoldCave, Ground, StarterPlayerScripts, Mines.Data or MineModels is missing" end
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
	local raw = box and box:FindFirstChild("PlatinumCave")
	for _, d in ipairs(raw and raw:GetDescendants() or {}) do if d:IsA("MeshPart") then found[(d.Name:gsub("%.%d+$", ""))] = d end end
	for _, q in ipairs(PIECES) do
		local p = found[q[1]]
		if not p then table.insert(wrong, q[1] .. " is not in ServerStorage.MineImport.PlatinumCave")
		elseif (p.Size - Vector3.new(q[6], q[7], q[8])).Magnitude > 0.15 then table.insert(wrong, q[1] .. " has another size: import it at scale 1") end
	end
	for n, s in SURFACES do if s.own and not MaterialService:FindFirstChild(s.own, true) then table.insert(wrong, n .. ": the surface " .. s.own .. " is not in MaterialService") end end
end
if MODE == "undo" and not kept then table.insert(wrong, "nothing to undo: ServerStorage.PlatinumUndo is missing") end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then return ("ready: %d texts to change, %s, %d old things go to storage\n%s"):format(#todo, kept and "the cave is in" or #PIECES .. " pieces to put in", kept and 0 or #home:GetChildren(), table.concat(said, "\n")) end

local function put(parent: Instance, class: string, name: string, source: string)
	local s = parent:FindFirstChild(name) or Instance.new(class)
	s.Name = name
	s.Parent = parent
	SES:UpdateSourceAsync(s, function() return source end)
end
if MODE == "undo" then
	for _, q in { { home, "Cliff" }, { models, "PlatinumGoldCave" }, { ground, "Mine_PlatinumGoldCave" }, { data, "PlatinumGoldCave" }, { SSS, "MineScales" }, { starter, "ScalesView" } } do
		local g = q[1]:FindFirstChild(q[2])
		if g then g:Destroy() end
	end
	for _, c in ipairs((kept :: Instance):GetChildren()) do c.Parent = home end
	(kept :: Instance):Destroy()
elseif not kept then
	-- the land beside the mouth gives the turf its colour
	local best, colour = math.huge, nil
	local near = ground:FindFirstChild("NewLandGround")
	for _, w in ipairs(near and near:GetDescendants() or {}) do
		if w:IsA("WedgePart") and w:GetAttribute("Ground") == "Grass" then
			local d = (w.Position - AT - Vector3.new(15, -36, 62)).Magnitude
			if d < best then best, colour = d, w.Color end
		end
	end
	local cliff, cave, pieces = Instance.new("Model"), Instance.new("Model"), Instance.new("Folder")
	cliff.Name, cliff.WorldPivot, cliff.ModelStreamingMode = "Cliff", CFrame.new(AT), Enum.ModelStreamingMode.Atomic
	cave.Name, cave.WorldPivot = "PlatinumGoldCave", CFrame.new() -- a mine's model lies with its zero in the middle of the world; MinePlace puts it where it belongs
	pieces.Name = "Pieces"
	pieces.Parent = cave
	local function piece(name: string): Model
		local m = pieces:FindFirstChild(name) or Instance.new("Model")
		m.Name = name;
		(m :: Model).WorldPivot = CFrame.identity
		m.Parent = pieces
		return m :: Model
	end
	for _, q in ipairs(PIECES) do -- first make them all, then change the place
		local s, solid, out = SURFACES[q[2]], q[9], false
		for _, n in OUTSIDE do out = out or string.match(q[1], n) ~= nil end
		local p = found[q[1]]:Clone()
		p:ClearAllChildren()
		-- the property alone does not change the real collision; rock pieces must meet without cracks, so the fine ones stay whole from afar
		local made = AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = if q[10] then Enum.CollisionFidelity.Hull elseif solid then Enum.CollisionFidelity.PreciseConvexDecomposition else Enum.CollisionFidelity.Box, RenderFidelity = if s.fine then Enum.RenderFidelity.Precise else Enum.RenderFidelity.Automatic })
		p:ApplyMesh(made)
		p.Name, p.Size = q[1], Vector3.new(q[6], q[7], q[8])
		p.CFrame = (if out then CFrame.new(AT) * TURN else CFrame.identity) * CFrame.new(q[3], q[4], q[5]) * TURN -- the importer lays every shape down half a turn round
		p.Color = if s.ground == "Grass" and colour then colour else s.colour
		if s.own then
			local v = MaterialService:FindFirstChild(s.own, true) :: MaterialVariant
			p.Material, p.MaterialVariant = v.BaseMaterial, v.Name
		else
			p.Material, p.Reflectance = s.material, s.shine
		end
		if s.ground then p:SetAttribute("Ground", s.ground) end
		if s.ground == "Grass" and not solid then CS:AddTag(p, "GrassGround") end
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, solid, solid
		p.DoubleSided = s.fine or s.ground ~= nil
		p.CastShadow = solid
		if solid and not out then CS:AddTag(p, "NoParkour") end -- the stones and the ledge are the way up, not the walls
		if q[10] then -- a stone or the ore that lies on it; its zero is the top of its needle
			p:SetAttribute("Solid", true)
			p.Parent = piece(q[10])
		else
			p.Parent = if out then cliff else cave
		end
	end
	-- a sheet's own collision lays an unseen lid over every hollow, so sheets are not solid and one walks on thin unseen wedges: outside on the map, inside in the mine
	local outer, inner = Instance.new("Folder"), Instance.new("Folder")
	outer.Name, inner.Name = "Bed", "Bed"
	outer.Parent, inner.Parent = cliff, cave
	for i = 1, #GROUND, 9 do
		local function corner(k: number): Vector3 return Vector3.new(GROUND[i + k], GROUND[i + k + 1], GROUND[i + k + 2]) end
		local a, b, c = corner(0), corner(3), corner(6)
		local ab, ac, bc = b - a, c - a, c - b -- a becomes the corner across from the longest side
		if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then c, a = a, c elseif ac:Dot(ac) > bc:Dot(bc) and ac:Dot(ac) > ab:Dot(ab) then a, b = b, a end
		ab, ac, bc = b - a, c - a, c - b
		if ac:Cross(ab).Magnitude < 0.05 then continue end
		local out = i <= OUTER * 9
		local right = ac:Cross(ab).Unit
		local up, back = bc:Cross(right).Unit, bc.Unit
		local height = math.max(math.abs(ab:Dot(up)), 0.05)
		local down = if right.Y > 0 then right * -0.15 else right * 0.15 -- its upper side lies on the ground one sees
		for _, w in { { (a + b) / 2, right, up, back, math.abs(ab:Dot(back)) }, { (a + c) / 2, right * -1, up, back * -1, math.abs(ac:Dot(back)) } } do
			local p = Instance.new("WedgePart")
			p.Name, p.Size, p.CFrame = "Bed", Vector3.new(0.3, height, math.max(w[5], 0.05)), (if out then CFrame.new(AT) * TURN else CFrame.identity) * CFrame.fromMatrix(w[1] + down, w[2], w[3], w[4])
			p.Transparency, p.Anchored, p.CanTouch, p.CastShadow, p.Material = 1, true, false, false, Enum.Material.Ground
			p.Parent = if out then outer else inner
		end
	end
	-- falling water and the brook: two soft bands each, moved by the engine, and mist where it lands
	local function still(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, cf
		p.Transparency, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = 1, true, false, false, false, false
		p.Parent = parent
		return p
	end
	local function water(parent: Instance, place: CFrame, a: Vector3, b: Vector3, wide: number, flat: boolean, fade: number)
		local from, to = place * a, place * b
		local p = still("Water", Vector3.one, CFrame.new(from), parent)
		for i, k in { 1, 0.55 } do
			local one, two = Instance.new("Attachment"), Instance.new("Attachment")
			one.Parent, two.Parent = p, p
			local along = (to - from).Unit
			local side = along:Cross(Vector3.yAxis).Unit -- the band lies across its way
			one.WorldCFrame, two.WorldCFrame = CFrame.fromMatrix(from, along, side:Cross(along), side), CFrame.fromMatrix(to, along, side:Cross(along), side)
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1 = one, two, wide * k * (if flat then 1 else 0.7), wide * k * (if flat then 1 else 1.25)
			beam.FaceCamera, beam.Segments = not flat, if flat then 2 else 10
			if not flat then beam.CurveSize0, beam.CurveSize1 = 0, 0 end
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = "rbxasset://textures/particles/smoke_main.dds", Enum.TextureMode.Wrap, if i == 1 then 22 else 13, if flat then 0.5 else 1.6 + i * 0.5
			beam.Color, beam.LightEmission, beam.LightInfluence = ColorSequence.new(Color3.fromRGB(214, 228, 242)), 0.2, 0.8
			beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.15, if i == 1 then 0.45 else 0.25), NumberSequenceKeypoint.new(1, fade) })
			beam.Parent = p
		end
	end
	local spot = CFrame.new(AT) * TURN
	for _, f in FALLS do
		local parent, place = if f[4] then cliff else cave, if f[4] then spot else CFrame.identity
		local a, b = Vector3.new(f[1][1], f[1][2], f[1][3]), Vector3.new(f[2][1], f[2][2], f[2][3])
		water(parent, place, a, b, f[3], false, 0.4)
		local mist = Instance.new("ParticleEmitter")
		mist.Texture, mist.Rate, mist.Lifetime, mist.Speed = "rbxasset://textures/particles/smoke_main.dds", 4, NumberRange.new(2, 3.5), NumberRange.new(1, 3)
		mist.Size, mist.SpreadAngle = NumberSequence.new({ NumberSequenceKeypoint.new(0, f[3] * 0.8), NumberSequenceKeypoint.new(1, f[3] * 2.2) }), Vector2.new(60, 60)
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.8), NumberSequenceKeypoint.new(1, 1) })
		mist.Color, mist.LightInfluence = ColorSequence.new(Color3.fromRGB(222, 232, 242)), 1
		mist.Parent = still("Mist", Vector3.new(f[3], 1, f[3]), place * CFrame.new(b), parent)
	end
	for i = 1, #STREAM - 1 do
		local a, b = STREAM[i], STREAM[i + 1]
		water(cliff, spot, Vector3.new(a[1], a[2], a[3]), Vector3.new(b[1], b[2], b[3]), 4.5, true, if i == #STREAM - 1 then 1 else 0.5)
	end
	-- the rope that pulls the last stone down, from the shelf it will lead to
	local ring = still("RopeRing", Vector3.new(0.5, 1.2, 0.5), CFrame.new(ROPE[2][1], ROPE[2][2], ROPE[2][3]), cave)
	ring.Transparency, ring.Material, ring.Color = 0, Enum.Material.Metal, Color3.fromRGB(70, 68, 70)
	local beam = piece("last"):FindFirstChild("Move_last") :: BasePart
	local top, foot, rope = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("RopeConstraint")
	top.Position = beam.CFrame:PointToObjectSpace(Vector3.new(ROPE[1][1], ROPE[1][2], ROPE[1][3]))
	top.Parent, foot.Parent = beam, ring
	rope.Attachment0, rope.Attachment1, rope.Length, rope.Visible, rope.Thickness, rope.Color = top, foot, 23, true, 0.16, BrickColor.new("Burlap")
	rope.Parent = ring
	local box = Instance.new("Folder")
	box.Name = "PlatinumUndo"
	box.Parent = ServerStorage
	for _, c in ipairs(home:GetChildren()) do c.Parent = box end
	kept = box
	cliff.Parent, cave.Parent = home, models
	local mark = Instance.new("Folder") -- tells MinePlace that the ground is open here
	mark.Name = "Mine_PlatinumGoldCave"
	mark.Parent = ground
end
if MODE == "install" then
	put(starter, "LocalScript", "ScalesView", VIEW)
	put(SSS, "ModuleScript", "MineScales", SCALES)
	put(data, "ModuleScript", "PlatinumGoldCave", DATA)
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
	local spot = CFrame.new(AT) * TURN
	local try = (models:FindFirstChild("PlatinumGoldCave") :: Model):Clone()
	local box = try:FindFirstChild("Pieces") -- the stones lie at their zero in storage
	if box then box:Destroy() end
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
