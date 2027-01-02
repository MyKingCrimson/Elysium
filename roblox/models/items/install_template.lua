-- Elysium: installer of the twelve carved weapons (items, recipes, F2 menu, fighting data, models for hand and pictures) and the camp set.
-- Built by roblox/models/items/build_install.py: do not edit. Runs in Edit mode, uploads nothing, can be run again.
-- First bring in twelve-weapons.glb and camp-set.glb through the Import window; both stand in the workspace or in ServerStorage then. Goes AFTER install_weapon_styles.lua.
--   MODE "check"    changes nothing: says whether every place fits and every piece is there
--   MODE "install"  only if all fits; keeps what it replaces in ServerStorage.CarvedWeaponsBackup
--   MODE "undo"     takes exactly these changes out again
local MODE = "check"

--@DATA
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "CarvedWeaponsBackup"
local HALF = CFrame.Angles(0, math.pi, 0) -- the Import window turns a glb half round: its x and z come negated
local report, wrong = {}, 0
local function log(line) table.insert(report, line) print("[Carved] " .. line) end
local function bad(line) wrong += 1 log(line) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local function times(src, piece)
	local at = string.find(src, piece, 1, true)
	if not at then return 0 end
	return string.find(src, piece, at + 1, true) and 2 or 1, at
end
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local function count(t) local n = 0 for _ in pairs(t) do n += 1 end return n end

assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
assert(not RunService:IsRunning(), "Stop the play test first: this changes the place itself")
local back = MODE == "undo"

-- 1. the places in the scripts
local planned, there, todo = {}, 0, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if not (s and s:IsA("LuaSourceContainer")) then
		bad("MISSING script " .. p.path)
		continue
	end
	local src, done = string.gsub(s.Source, "\r\n", "\n"), 0
	for i = 1, #p.hunks do
		local h = p.hunks[back and #p.hunks + 1 - i or i]
		local old, new = h[1], h[2]
		local has, at = times(src, new)
		if has == 1 then -- (asked first: an added line keeps the old one inside it)
			if back then
				src = string.sub(src, 1, at - 1) .. old .. string.sub(src, at + #new)
				done += 1
			else
				there += 1
			end
			continue
		end
		local n, from = times(src, old)
		if n == 1 and has == 0 then
			if back then
				there += 1
			else
				src = string.sub(src, 1, from - 1) .. new .. string.sub(src, from + #old)
				done += 1
			end
		else
			bad(("DOES NOT FIT: %s, place %d (old %d, new %d): %s"):format(p.path, i, n, has, string.sub(old, 1, 140)))
		end
	end
	todo += done
	if done > 0 then table.insert(planned, { script = s, source = src, path = p.path, places = done }) end
end

-- 2. the pieces: a set as it came out of the Import window (one thing in the workspace or ServerStorage that holds them all), or already filed
local meshes = ReplicatedStorage:FindFirstChild("ItemMeshes")
local weapons = ReplicatedStorage:FindFirstChild("Weapons")
if not (meshes and weapons) then bad("MISSING ReplicatedStorage.ItemMeshes or ReplicatedStorage.Weapons") end
local function pieces(from, want)
	local got = {}
	for _, d in ipairs(from:GetDescendants()) do
		if d:IsA("MeshPart") and want[d.Name] and not got[d.Name] then got[d.Name] = d end
	end
	return got
end
local function imported(want, what)
	local best, most = nil, 0
	local places = workspace:GetChildren()
	for _, child in ipairs(ServerStorage:GetChildren()) do -- (brought in on an earlier turn and parked here)
		if child.Name ~= "CampSet" and child.Name ~= BACKUP then table.insert(places, child) end
	end
	local kept = ServerStorage:FindFirstChild(BACKUP)
	kept = kept and kept:FindFirstChild("Carved") -- (taken out with "undo" before)
	if kept then table.insert(places, kept) end
	for _, child in ipairs(places) do
		if child:IsA("Model") or child:IsA("Folder") then
			local n = count(pieces(child, want))
			if n > most then best, most = child, n end
		end
	end
	if most < count(want) then
		if most * 2 >= count(want) then
			local got = pieces(best, want)
			for name in pairs(want) do if not got[name] then log(("%s: no %s in %s"):format(what, name, best:GetFullName())) end end
		end
		return nil
	end
	return best, pieces(best, want)
end
-- a piece carries its pictures and has the proportions it was carved with (a wrong axis shows here)
local function inspect(part, m, what)
	local look = part:FindFirstChildOfClass("SurfaceAppearance")
	if not look then
		bad(what .. ": no SurfaceAppearance (pictures not brought in?)")
	elseif look.ColorMap == "" or look.NormalMap == "" then
		bad(what .. ": a picture is missing in its SurfaceAppearance")
	end
	local s = part.Size
	local k = m.size.Y / s.Y
	if math.abs(s.X * k - m.size.X) > 0.03 * m.size.Y or math.abs(s.Z * k - m.size.Z) > 0.03 * m.size.Y then
		bad(("%s: other proportions than carved (%.2f %.2f %.2f)"):format(what, s.X, s.Y, s.Z))
	end
end
local camp = ServerStorage:FindFirstChild("CampSet")
local filed = { weapons = true, camp = true }
for name in pairs(WEAPONS) do
	local part = meshes and meshes:FindFirstChild(name)
	if not (part and part:GetAttribute("Carved")) then filed.weapons = false end
end
for name in pairs(CAMP) do if not (camp and camp:FindFirstChild(name)) then filed.camp = false end end
local sets = {}
if not back then
	for _, set in ipairs({ { id = "weapons", want = WEAPONS, name = "twelve-weapons.glb" }, { id = "camp", want = CAMP, name = "camp-set.glb" } }) do
		local model, got = imported(set.want, set.name)
		if model then
			for name, part in pairs(got) do inspect(part, set.want[name], name) end
			sets[set.id] = { model = model, got = got }
			log(("%s stands in %s"):format(set.name, model:GetFullName()))
		elseif filed[set.id] then
			log(set.name .. " is already in its place")
		else
			bad(set.name .. " is neither in the workspace nor in ServerStorage: bring it in through the Import window first")
		end
	end
end
log(("%s: %d places to change in %d scripts, %d already done, %d wrong"):format(MODE, todo, #planned, there, wrong))
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

-- 3. scripts
local backup = folder(ServerStorage, BACKUP)
local oldScripts, oldMeshes, oldWeapons = folder(backup, "Scripts"), folder(backup, "ItemMeshes"), folder(backup, "Weapons")
for _, p in ipairs(planned) do
	if not back and not oldScripts:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = oldScripts
	end
	p.script.Source = p.source
	assert(p.script.Source == p.source, "not written whole: " .. p.path)
	log(("%s: %d places"):format(p.path, p.places))
end

-- 4. pieces
local function still(part)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.Massless = true
	pcall(function() part.CollisionFidelity = Enum.CollisionFidelity.Box end)
	pcall(function() part.RenderFidelity = Enum.RenderFidelity.Automatic end)
end
-- the model a hand holds: a Grip at the origin, the mesh welded to it
local function inHand(mesh)
	local model, grip = Instance.new("Model"), Instance.new("Part")
	model.Name = mesh.Name
	grip.Name, grip.Size, grip.Transparency = "Grip", Vector3.new(0.2, 0.2, 0.2), 1
	grip.CanCollide, grip.CanQuery, grip.CanTouch, grip.Massless = false, false, false, true
	grip.CFrame = CFrame.new()
	grip.Parent = model
	model.PrimaryPart = grip
	local copy = mesh:Clone()
	copy.CFrame = mesh:GetAttribute("Rel")
	copy.Anchored = false
	copy.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = grip, copy
	weld.Parent = copy
	model:SetAttribute("MeshBuilt", true)
	return model
end
if back then
	for name in pairs(WEAPONS) do
		for _, place in ipairs({ meshes, weapons }) do
			local part = place:FindFirstChild(name)
			if part and part:GetAttribute("Carved") then part.Parent = folder(backup, place == meshes and "Carved" or "CarvedModels") end
		end
	end
	for _, pair in ipairs({ { oldMeshes, meshes }, { oldWeapons, weapons } }) do
		for _, d in ipairs(pair[1]:GetChildren()) do d.Parent = pair[2] end
	end
	log("the older models are back; the carved ones wait in " .. backup:GetFullName() .. ". ServerStorage.CampSet stays: nothing asks for it without the camp's own code")
	return table.concat(report, "\n")
end
if sets.weapons then
	for name, m in pairs(WEAPONS) do
		for _, old in ipairs({ name, name .. "_Tint" }) do
			local d = meshes:FindFirstChild(old)
			if d and not d:GetAttribute("Carved") and not oldMeshes:FindFirstChild(old) then d.Parent = oldMeshes elseif d then d:Destroy() end
		end
		local d = weapons:FindFirstChild(name)
		if d and not d:GetAttribute("Carved") and not oldWeapons:FindFirstChild(name) then d.Parent = oldWeapons elseif d then d:Destroy() end
		local part = sets.weapons.got[name]
		still(part)
		part.Size = m.size
		local rel = CFrame.new(m.at) * HALF
		part.CFrame = rel
		part:SetAttribute("Rel", rel)
		part:SetAttribute("Carved", true)
		part.Parent = meshes
		local model = inHand(part)
		model:SetAttribute("Carved", true)
		model.Parent = weapons
	end
	sets.weapons.model:Destroy()
	log(count(WEAPONS) .. " weapons filed in ItemMeshes and built in Weapons")
end
if sets.camp then
	camp = folder(ServerStorage, "CampSet")
	camp:ClearAllChildren()
	for name, m in pairs(CAMP) do
		local part = sets.camp.got[name]
		still(part)
		part.Massless = false
		part.Size = m.size
		part.CFrame = CFrame.new(m.at) -- (camp-set.glb lies half round in its file already, so the import brings it out right)
		part.Parent = camp
	end
	sets.camp.model:Destroy()
	log(count(CAMP) .. " pieces of the camp filed in ServerStorage.CampSet")
end
log("installed; play it before you save")
return table.concat(report, "\n")
