-- Elysium mines: what one fell into, stood on or got stuck behind without seeing it (1 January 2027). Studio, Edit mode, playtest file. Safe to run again.
-- Made by roblox/mines/build_faults.py from faults.json, found and tried out by roblox/tools/mines/faults (a walking body on the saved file's own collision shapes).
-- 1 Floors whose solid shape closed a hole that is seen: not solid any more, their seen triangles carry instead (unseen thin wedges, folder Floor_unseen).
-- 2 Mushroom stems and lead bars were one big unseen block each: solid as they are seen.
-- 3 Lids: thin unseen parts over the slits and the narrow pits one was wedged in (folder Lids_unseen).
-- 4 Roots and rock one may climb without the climb running out (tag Climbable), where a floor had no other way up.
-- 5 Scripts: MineView says when the sea is hidden, SeaRender lets its waves rest then; FallRescue knows the foot of the Coal Cave's lift shaft.
-- No uploads. First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local DATA = {
--DATA
}
local SOLID = { CoalCave = { "MushStem_mush_01", "MushStem_mush_02", "MushStem_mush_03" }, LeadCave = { "LeadBar_lead_01" }, NeedleLake = { "MushStem_mush_01" }, RootWater = { "MushStem_mush_01", "MushStem_mush_02" } }
local PATCHES = {
--PATCHES
}
assert(not game:GetService("RunService"):IsRunning(), "Edit mode only")
local AssetService, Tags, SES = game:GetService("AssetService"), game:GetService("CollectionService"), game:GetService("ScriptEditorService")
local models = game:GetService("ServerStorage"):FindFirstChild("MineModels")
assert(models, "ServerStorage.MineModels is missing")
local said, wrong = {}, {}
local function say(s: string) table.insert(said, s) end
local function piece(site: string, name: string): MeshPart?
	local m = models:FindFirstChild(site)
	local p = m and m:FindFirstChild(name, true)
	if not p then table.insert(wrong, site .. "." .. name .. " is missing") end
	return p
end
local function script_(path: string): any
	local at: any = game
	for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end
	return at
end
local function once(s: string, t: string): number?
	local a, b = s:find(t, 1, true)
	return (a and not s:find(t, b + 1, true)) and a or nil
end

-- what is there, before anything is changed
local todo = {}
for _, c in ipairs(PATCHES) do
	local at = script_(c[1])
	if MODE == "undo" and c[1]:find("SeaRender", 1, true) then continue end -- the sea's own version has the same line, and without MineView it does nothing
	if not at then table.insert(wrong, c[1] .. " is missing") continue end
	local from, to = c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if (at.Source:find(c[3], 1, true) == nil) == (MODE == "undo") and at.Source:find(to, 1, true) then say(at.Name .. ": already done")
	elseif once(at.Source, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once: " .. from:sub(1, 60)) end
end
for site, d in pairs(DATA) do
	if not models:FindFirstChild(site) then table.insert(wrong, site .. " is missing") continue end
	for _, n in ipairs(d.climb) do piece(site, n) end
	for n in pairs(d.floors) do piece(site, n) end
end
for site, list in pairs(SOLID) do for _, n in ipairs(list) do piece(site, n) end end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then
	local lids, tris = 0, 0
	for _, d in pairs(DATA) do lids += #d.lids for _, f in pairs(d.floors) do tris += #f end end
	return ("ready: %d texts to change, %d lids, %d triangles of floor\n%s"):format(#todo, lids, tris, table.concat(said, "\n"))
end

local function unseen(p: BasePart, like: BasePart?, home: Instance)
	p.Transparency, p.Anchored, p.CanTouch, p.CastShadow = 1, true, false, false
	p.Material = like and like.Material or Enum.Material.Rock
	if like and Tags:HasTag(like, "GrassGround") then
		p:SetAttribute("Ground", "Grass")
		Tags:AddTag(p, "GrassGround")
	end
	p.Parent = home
end
local function folder(mine: Instance, name: string): Folder?
	local old = mine:FindFirstChild(name)
	while old do old:Destroy() old = mine:FindFirstChild(name) end
	if MODE == "undo" then return nil end
	local f = Instance.new("Folder")
	f.Name = name
	return f
end
for site, d in pairs(DATA) do
	local mine = models[site]
	local at = CFrame.identity -- the models lie with the mouth of the mine in the middle of the world
	local lids, floors = folder(mine, "Lids_unseen"), folder(mine, "Floor_unseen")
	local n = 0
	for _, b in ipairs(lids and d.lids or {}) do
		local p = Instance.new("Part")
		p.Size, p.CFrame = Vector3.new(b[4], b[5], b[6]), at * CFrame.new(b[1], b[2], b[3])
		unseen(p, nil, lids :: Folder)
	end
	for name, list in pairs(d.floors) do
		local mesh = piece(site, name) :: MeshPart
		mesh.CanCollide, mesh.CanQuery = MODE == "undo", MODE == "undo"
		for _, t in ipairs(floors and list or {}) do
			local a, b, c = at * Vector3.new(t[1], t[2], t[3]), at * Vector3.new(t[4], t[5], t[6]), at * Vector3.new(t[7], t[8], t[9])
			local ab, ac, bc = b - a, c - a, c - b -- a becomes the corner across from the longest side
			if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then c, a = a, c elseif ac:Dot(ac) > bc:Dot(bc) and ac:Dot(ac) > ab:Dot(ab) then a, b = b, a end
			ab, ac, bc = b - a, c - a, c - b
			if ac:Cross(ab).Magnitude < 0.05 then continue end
			local right = ac:Cross(ab).Unit
			local up, along = bc:Cross(right).Unit, bc.Unit
			local sink = Vector3.yAxis * -0.15 -- the top of the wedge lies in the seen floor
			local height = math.max(math.abs(ab:Dot(up)), 0.05)
			for _, w in ipairs({ { (a + b) / 2, right, up, along, math.abs(ab:Dot(along)) }, { (a + c) / 2, right * -1, up, along * -1, math.abs(ac:Dot(along)) } }) do
				local p = Instance.new("WedgePart")
				p.Size, p.CFrame = Vector3.new(0.3, height, math.max(w[5], 0.05)), CFrame.fromMatrix(w[1] + sink, w[2], w[3], w[4])
				unseen(p, mesh, floors :: Folder)
				n += 1
			end
		end
	end
	if lids and #d.lids > 0 then lids.Parent = mine end
	if floors and n > 0 then floors.Parent = mine end
	for _, name in ipairs(d.climb) do
		local p = piece(site, name) :: MeshPart
		if MODE == "undo" then Tags:RemoveTag(p, "Climbable") else Tags:AddTag(p, "Climbable") end
	end
	say(("%s: %d lids, %d wedges, %d to climb"):format(site, lids and #d.lids or 0, n, MODE == "undo" and 0 or #d.climb))
end

-- the property alone does nothing: a new mesh part has to be made from the same mesh
local exact = MODE ~= "undo"
for site, list in pairs(SOLID) do
	for _, name in ipairs(list) do
		local p = piece(site, name) :: MeshPart
		if (p:GetAttribute("Exact") == true) == exact then continue end
		local size = p.Size
		local ok, made = pcall(function()
			return AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = exact and Enum.CollisionFidelity.PreciseConvexDecomposition or Enum.CollisionFidelity.Hull, RenderFidelity = p.RenderFidelity })
		end)
		if ok then
			p:ApplyMesh(made)
			p.Size, p.CanCollide = size, true
			p:SetAttribute("Exact", exact or nil)
			say(site .. "." .. name .. (exact and ": solid as it is seen" or ": one block again"))
		else -- better to walk through a stem than into an unseen wall
			p.CanCollide = not exact
			say(site .. "." .. name .. ": could not be remade, left without a solid shape: " .. tostring(made))
		end
	end
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	say(t[1].Name .. ": changed")
end
return MODE .. " done\n" .. table.concat(said, "\n")
