-- Elysium mines: the five ways between the mines (made by mines/build_joins.py). Run in Studio, Edit mode, playtest file only.
-- Before: import the six glb files of studio-turn-joins with the 3D Importer (scale 1, "Import only as a model" on) and put the models,
--   named like their files (ShieldPool, RedCistern, RootWater, NeedleLake, BucketWell, MineOpenings), into ServerStorage.MineImport.
-- MODE "check" changes nothing and says what would stand in the way; "install" checks first and stops at any fault; "undo" puts everything back.
local MODE = "check"
local PATCHES = { -- script, old text, new text
--PATCHES--
}
local DATA = {
--DATA--
}
local PARTS = { -- the ways: name, surface, place, size, moving piece
--PARTS--
}
local OPENINGS = { -- pieces of the mines with their doorway: name, surface, place, size
--OPENINGS--
}
local ServerStorage = game:GetService("ServerStorage")
local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local models, mines = ServerStorage:FindFirstChild("MineModels"), ReplicatedStorage:FindFirstChild("Mines")
local faults = {}
local function fault(...) table.insert(faults, string.format(...)) end
if not (models and mines) then error("[joins] the seven mines are not in this file") end
if game:GetService("RunService"):IsRunning() then error("[joins] stop the playtest first") end

local function scriptAt(path)
	local at = game
	for name in path:gmatch("[^%.]+") do
		at = at and (at == game and game:GetService(name) or at:FindFirstChild(name))
	end
	return at
end
local function plain(s) return (s:gsub("\r\n", "\n")) end
local function count(s, what)
	local n, from = 0, 1
	while true do
		local a, b = s:find(what, from, true)
		if not a then return n, n end
		n, from = n + 1, b + 1
	end
end
-- what a script would read after its patches; forwards or back
local function patched(path, back)
	local s = scriptAt(path)
	if not s then fault("no script %s", path) return nil end
	local source, changed = plain(s.Source), 0
	for i, p in ipairs(PATCHES) do
		if p[1] == path then
			local old, new = back and p[3] or p[2], back and p[2] or p[3]
			if (count(source, p[3]) > 0) ~= (back == true) then continue end -- is so already
			if count(source, old) ~= 1 then
				fault("%s: text %d stands there %d times: %s", path, i, count(source, old), old:sub(1, 60))
				continue
			end
			local a, b = source:find(old, 1, true)
			source, changed = source:sub(1, a - 1) .. new .. source:sub(b + 1), changed + 1
		end
	end
	return source, changed, s
end
local function write(back)
	local seen = {}
	for _, p in ipairs(PATCHES) do
		if not seen[p[1]] then
			seen[p[1]] = true
			local source, changed, s = patched(p[1], back)
			if s and changed > 0 then
				ScriptEditorService:UpdateSourceAsync(s, function() return source end)
				print(("[joins] %s: %d places changed"):format(p[1], changed))
			end
		end
	end
end

-- where an opening belongs: "LeadCave__Rock_13" is the piece Rock_13 of the Lead Cave; a Rock_way_ piece is new
local function home(name) return name:match("^(%w-)__(.+)$") end
local kept = ServerStorage:FindFirstChild("MineJoinUndo")

if MODE == "undo" then
	if not kept then error("[joins] nothing to undo") end
	for _, q in ipairs(OPENINGS) do
		local site, piece = home(q[1])
		local now = models[site]:FindFirstChild(piece)
		local was = kept:FindFirstChild(site) and kept[site]:FindFirstChild(piece)
		if now and (was or piece:find("^Rock_way_")) then now:Destroy() end
		if was then was.Parent = models[site] end
	end
	for site in pairs(PARTS) do
		if models:FindFirstChild(site) then models[site]:Destroy() end
		if mines.Data:FindFirstChild(site) then mines.Data[site]:Destroy() end
	end
	write(true)
	kept:Destroy()
	for _, f in ipairs(faults) do warn("[joins] " .. f) end
	print("[joins] undone")
	return
end

-- check ------------------------------------------------------------------------------------------------------------------
local source = ServerStorage:FindFirstChild("MineImport")
local found = {}
local function collect(file)
	local raw = source and source:FindFirstChild(file)
	found[file] = {}
	if not raw then fault("%s is not imported", file) return end
	for _, d in ipairs(raw:GetDescendants()) do
		if d:IsA("MeshPart") then found[file][(d.Name:gsub("%.%d+$", ""))] = d end
	end
end
local function wanted(file, list)
	collect(file)
	for _, q in ipairs(list) do
		local p = found[file][q[1]]
		if p then
			local d = p.Size - Vector3.new(math.max(q[6], 0.05), math.max(q[7], 0.05), math.max(q[8], 0.05))
			if d.Magnitude > 0.3 then fault("%s %s has another size: import it at scale 1", file, q[1]) end
		elseif next(found[file]) then
			fault("%s: %s is missing", file, q[1])
		end
	end
end
for site, list in pairs(PARTS) do wanted(site, list) end
wanted("MineOpenings", OPENINGS)
for _, q in ipairs(OPENINGS) do
	local site, piece = home(q[1])
	local was = models:FindFirstChild(site) and models[site]:FindFirstChild(piece)
	if not was and not piece:find("^Rock_way_") then fault("%s has no piece %s", site, piece) end
	if was and piece:find("^Rock_way_") then fault("%s has its doorway %s already: run undo first", site, piece) end
end
local done = {}
for _, p in ipairs(PATCHES) do
	if not done[p[1]] then
		done[p[1]] = true
		patched(p[1], false)
	end
end
if not game:GetService("ServerScriptService"):FindFirstChild("PassageService") then fault("the Passage service is not in") end
-- nothing of the world may stand in a way, and every way needs ground over it
do
	local spots = loadstring(plain(mines.MineConfig.Source))().Spots
	local function spot(site)
		local n = spots[site]
		return CFrame.new(n[1], n[2], n[3]) * CFrame.Angles(0, n[4] * math.pi / 2, 0)
	end
	local map = workspace:FindFirstChild("ElysiumMap")
	local look, up = OverlapParams.new(), RaycastParams.new()
	look.MaxParts = 40
	up.FilterType, up.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { map }
	local copies = { --COPIES--
	}
	for _, c in ipairs(copies) do
		local data = loadstring(DATA[c.way])()
		local last, air = data.path[#data.path], data.air
		local at = spot(c.mine) * CFrame.new(c.at[1], c.at[2], c.at[3]) * CFrame.Angles(0, c.turn * math.pi / 2, 0)
		if c.far then at = at * CFrame.new(-last[1], -last[2], -last[3]) end
		local names, thin = {}, 0
		for i = 1, #air, 6 do
			local middle = at * CFrame.new(air[i] + air[i + 3] / 2, air[i + 1] + air[i + 4] / 2, air[i + 2] + air[i + 5] / 2)
			for _, p in ipairs(workspace:GetPartBoundsInBox(middle, Vector3.new(air[i + 3] - 1, air[i + 4] - 1, air[i + 5] - 1), look)) do
				if p.Transparency < 1 and not (p:IsA("MeshPart") and p.Size.Magnitude > 200) then names[p:GetFullName()] = true end
			end
			local h = workspace:Raycast(middle.Position + Vector3.new(0, 400, 0), Vector3.new(0, -400, 0), up)
			if not h then thin += 1 end
		end
		local n = 0
		for name in pairs(names) do
			n += 1
			if n <= 3 then print(("[joins] look at it: %s stands in %s at %s"):format(name, c.way, c.mine)) end
		end
		print(("[joins] %s at %s: %d things in the way, %d of %d boxes without ground over them"):format(c.way, c.mine, n, thin, #air / 6))
	end
end
for _, f in ipairs(faults) do warn("[joins] " .. f) end
if MODE ~= "install" then
	print(("[joins] check: %d faults. Nothing was changed."):format(#faults))
	return
end
if #faults > 0 then error("[joins] not installed: first the faults above") end

-- install ----------------------------------------------------------------------------------------------------------------
if not kept then
	kept = Instance.new("Folder")
	kept.Name = "MineJoinUndo"
	kept.Parent = ServerStorage
end
write(false)
for site, text in pairs(DATA) do
	local s = mines.Data:FindFirstChild(site) or Instance.new("ModuleScript")
	s.Name, s.Source = site, text
	s.Parent = mines.Data
end
local G = loadstring(plain(mines.MineConfig.Source))()
local SOLID = { exact = Enum.CollisionFidelity.PreciseConvexDecomposition, hull = Enum.CollisionFidelity.Hull, none = Enum.CollisionFidelity.Box }
local function rgb(c) return Color3.fromRGB(c[1], c[2], c[3]) end
local soft = {}
local function shape(raw, name, q)
	local s = G.Surfaces[q[2]]
	local p = raw:Clone()
	p:ClearAllChildren()
	local size = Vector3.new(math.max(q[6], 0.05), math.max(q[7], 0.05), math.max(q[8], 0.05))
	p.Name, p.Size = name, size
	p.CFrame = CFrame.new(q[3], q[4], q[5]) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
	p.Anchored, p.CanTouch, p.Massless = true, false, false
	local ok, made = pcall(function() -- the property alone does not change the real collision: the mesh has to be made with it
		return AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = SOLID[s.solid], RenderFidelity = s.fine and Enum.RenderFidelity.Precise or Enum.RenderFidelity.Automatic })
	end)
	if ok then
		p:ApplyMesh(made)
		p.Size = size
	else
		table.insert(soft, name)
	end
	return p, s
end
for site, list in pairs(PARTS) do
	local look = loadstring(DATA[site])().look
	local model, pieces = Instance.new("Model"), Instance.new("Folder")
	model.Name, pieces.Name = site, "Pieces"
	pieces.Parent = model
	for _, q in ipairs(list) do
		local p, s = shape(found[site][q[1]], q[1], q)
		p.Color = rgb(type(s.colour) == "string" and look[s.colour] or s.colour)
		p.Material = Enum.Material[s.material]
		local stone = s.own == "MineRock" and look.stone
		if stone and MaterialService:FindFirstChild(stone, true) then
			p.MaterialVariant, p.Color = stone, rgb(look.tint)
		elseif s.own and MaterialService:FindFirstChild(s.own, true) then
			p.MaterialVariant = s.own
			if s.tint then p.Color = rgb(s.tint) end
		end
		local picture = s.picture and ServerStorage:FindFirstChild(s.picture)
		if picture then
			local own = picture:Clone()
			if s.tint then own.Color = rgb(s.tint) end
			own.Parent = p
		end
		p.Reflectance = s.shine or 0
		p.CanCollide = s.solid ~= "none"
		p.CanQuery, p.CastShadow = p.CanCollide, p.CanCollide
		if q[9] then
			local m = pieces:FindFirstChild(q[9])
			if not m then
				m = Instance.new("Model")
				m.Name, m.WorldPivot = q[9], CFrame.new()
				m.Parent = pieces
			end
			p:SetAttribute("Solid", p.CanCollide or nil)
			p.Parent = m
		else
			p.Parent = model
		end
	end
	model.WorldPivot = CFrame.new()
	local old = models:FindFirstChild(site)
	if old then old:Destroy() end
	model.Parent = models
	print(("[joins] %s: %d parts"):format(site, #list))
end
-- the pieces with a doorway look like the ones they replace, whatever was done to those since
local function dress(p, like)
	for _, k in ipairs({ "Color", "Material", "MaterialVariant", "Reflectance", "CastShadow", "CanCollide", "CanQuery", "CanTouch", "Transparency" }) do p[k] = like[k] end
	for k, v in pairs(like:GetAttributes()) do p:SetAttribute(k, v) end
	for _, c in ipairs(like:GetChildren()) do c:Clone().Parent = p end
end
local rock = {}
for _, sleeves in ipairs({ false, true }) do
	for _, q in ipairs(OPENINGS) do
		local site, piece = home(q[1])
		if (piece:find("^Rock_way_") ~= nil) == sleeves then
			local was = models[site]:FindFirstChild(piece)
			local p = shape(found.MineOpenings[q[1]], piece, q)
			local like = was or rock[site]
			dress(p, like)
			if was then
				if q[2] == "Rock" then rock[site] = was end
				local shelf = kept:FindFirstChild(site) or Instance.new("Folder")
				shelf.Name, shelf.Parent = site, kept
				was.Parent = shelf
			end
			p.Parent = models[site]
		end
	end
end
if #soft > 0 then warn("[joins] no exact collision for " .. table.concat(soft, " ")) end
print("[joins] in. Press Play: the output says that all seven ways stand; F2, Mines, lists them with Go, Deep and Open.")
