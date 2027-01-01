-- Shared by update_sea_playtest.lua and its undo (pasted in by build.py). UNDO is set by build.py.
-- Replaces the sea's own scripts, adds the colours of the seas under the ground to ElysiumTheme, takes the old water out of BelowClient, and
-- takes the engine's water out wherever it lay at the level of a sea. SeaSwim (the diving thread's) and everybody else's scripts stay as they are.
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local PLACES = { ReplicatedStorage = game:GetService("ReplicatedStorage"), ServerScriptService = game:GetService("ServerScriptService"), StarterPlayerScripts = SP }
local STORE = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local KEEP, MARKS, TAG = "SeaBefore_1jan", "CoastLandmarks", "CoastLandmark"
local log = {}
-- SeaMesh was this update's name for SeaFixed: the ships' bow water (ShipSpray) wakes up when it finds that name, and it is far too slow yet
local function takeOld()
	local s = SP:FindFirstChild("SeaMesh")
	if s and s:GetAttribute("ElysiumSea") then
		s:Destroy()
	end
end

local function plain(text)
	return (string.gsub(string.gsub(text, "\r\n", "\n"), "%s+$", ""))
end
local function sum(text)
	text = plain(text)
	local n = #text
	for i = 1, #text do
		n = (n * 31 + string.byte(text, i)) % 1000000007
	end
	return n
end

-- the whole text of a script with our changes in it; nil and the reason when a line is not there just once
local function patched(name, text)
	text = string.gsub(text, "\r\n", "\n")
	for _, p in PATCHES do
		if p.name == name then
			local a, b = string.find(text, p.find, 1, true)
			if not a or string.find(text, p.find, b + 1, true) then
				return nil
			end
			text = string.sub(text, 1, a - 1) .. p.put .. string.sub(text, b + 1)
		end
	end
	return text
end
local PATCHED = {}
for _, p in PATCHES do
	PATCHED[p.name] = PLACES[p.place]
end

-- The engine's water at the level of a sea: out, or back in.
local function terrain()
	local T, WATER, AIR, TILE = workspace.Terrain, Enum.Material.Water, Enum.Material.Air, 512
	local clock = os.clock()
	for _, sheet in OLD_WATER do
		for _, b in sheet.boxes do
			for x = b[1], b[3] - 1, TILE do
				for z = b[2], b[4] - 1, TILE do
					local region = Region3.new(Vector3.new(x, sheet.top - sheet.deep, z), Vector3.new(math.min(x + TILE, b[3]), sheet.top, math.min(z + TILE, b[4])))
					T:ReplaceMaterial(region, 4, if UNDO then AIR else WATER, if UNDO then WATER else AIR)
					if os.clock() - clock > 0.5 then
						task.wait()
						clock = os.clock()
					end
				end
			end
		end
	end
end

if UNDO then
	local kept = STORE:FindFirstChild(KEEP)
	assert(kept, "Nothing was changed: there is no " .. KEEP .. " in ServerStorage.")
	for name, place in PATCHED do
		local now, old = place:FindFirstChild(name), kept:FindFirstChild(name)
		if old and plain(now.Source) ~= plain(patched(name, old.Source)) then
			error("Nothing was changed. Somebody worked on " .. name .. " after this update: take our lines out of it by hand first.")
		end
	end
	for name, place in PATCHED do
		local old = kept:FindFirstChild(name)
		if old then
			place:FindFirstChild(name).Source = old.Source
			old:Destroy()
		end
	end
	local plates = kept:FindFirstChild("Plates")
	for _, holder in if plates then plates:GetChildren() else {} do
		local home = holder:FindFirstChild("Home")
		for _, part in holder:GetChildren() do
			if part ~= home then
				part.Parent = home.Value
			end
		end
	end
	terrain()
	for _, m in MODULES do
		local now, old = PLACES[m.place]:FindFirstChild(m.name), kept:FindFirstChild(m.name)
		if old then
			if now then
				now:Destroy()
			end
			old.Parent = PLACES[m.place]
			if old:IsA("BaseScript") then
				old.Enabled = true
			end
		elseif now and now:GetAttribute("ElysiumSea") then
			now:Destroy()
		end
	end
	takeOld()
	kept:Destroy()
	local marks = PLACES.ReplicatedStorage:FindFirstChild(MARKS)
	if marks then
		marks:Destroy()
	end
	for _, part in CollectionService:GetTagged(TAG) do
		part:SetAttribute("Landmark", nil)
		part:RemoveTag(TAG)
	end
	table.insert(log, "the sea is as it was before")
else
	-- 1. every script must be the one this update was made from, or already the new one
	local strange, todo = {}, {}
	for _, m in MODULES do
		local s = PLACES[m.place]:FindFirstChild(m.name)
		if not s then
			table.insert(todo, m)
			if m.old then
				table.insert(strange, m.name .. " is missing")
			end
		elseif plain(s.Source) ~= plain(m.source) then
			table.insert(todo, m)
			local n = sum(s.Source)
			if not table.find(m.ours, n) and not (m.old and table.find(m.old, n)) then
				table.insert(strange, m.name .. " was changed by somebody")
			end
		end
	end
	local inner = PLACES.ReplicatedStorage:FindFirstChild("Diving") and PLACES.ReplicatedStorage.Diving:FindFirstChild("InnerWater")
	if not inner or not string.find(inner.Source, "Sea.at", 1, true) then
		table.insert(strange, "Diving.InnerWater does not know the seas under the ground yet: run the diving thread's installer first, or nobody can swim there")
	end
	local lines = {}
	for name, place in PATCHED do
		local s = place:FindFirstChild(name)
		if not (STORE:FindFirstChild(KEEP) and STORE[KEEP]:FindFirstChild(name)) then
			lines[name] = s and patched(name, s.Source)
			if not lines[name] then
				table.insert(strange, name .. " has not the lines this update changes")
			end
		end
	end
	if #strange > 0 then
		error("Nothing was changed. Take these into the sea's own version first:\n" .. table.concat(strange, "\n"))
	end
	-- 2. the old ones go to ServerStorage, switched off
	local kept = STORE:FindFirstChild(KEEP) or Instance.new("Folder")
	kept.Name, kept.Parent = KEEP, STORE
	for _, m in todo do
		local old = PLACES[m.place]:FindFirstChild(m.name)
		if old then
			if old:IsA("BaseScript") then
				old.Enabled = false
			end
			if table.find(m.ours, sum(old.Source)) then
				old:Destroy() -- an earlier version of this update: the one from before it lies in `kept` already
			else
				old.Parent = kept
			end
		end
		local s = Instance.new(m.class)
		s.Name, s.Source = m.name, m.source
		s:SetAttribute("ElysiumSea", true)
		s.Parent = PLACES[m.place]
	end
	takeOld()
	table.insert(log, #todo .. " sea scripts are new, the old ones lie in ServerStorage." .. KEEP)
	for name, text in lines do
		local s = PATCHED[name]:FindFirstChild(name)
		local old = Instance.new(s.ClassName)
		old.Name, old.Source = name, s.Source
		if old:IsA("BaseScript") then
			old.Enabled = false
		end
		old.Parent = kept
		s.Source = text
		table.insert(log, name .. " changed")
	end
	-- 3. one water: the engine's leaves every sea, and the plates of older waters with it
	terrain()
	table.insert(log, "the engine's water is out of the Sunless Sea, Siren's End's harbour, the islands below and the core's hall")
	local plates = kept:FindFirstChild("Plates") or Instance.new("Folder")
	plates.Name, plates.Parent = "Plates", kept
	local gone = 0
	for _, part in workspace:GetDescendants() do
		if part:IsA("BasePart") and table.find(PLATES, part.Name) then
			local holder = Instance.new("Folder")
			local home = Instance.new("ObjectValue")
			home.Name, home.Value, home.Parent = "Home", part.Parent, holder
			holder.Name, holder.Parent = part.Name, plates
			part.Parent = holder
			gone += 1
		end
	end
	table.insert(log, gone .. " old water plates lie in ServerStorage." .. KEEP .. ".Plates")
	-- 4. copies of Siren's End's great bones, for when the real ones are let go
	local marks = PLACES.ReplicatedStorage:FindFirstChild(MARKS) or Instance.new("Folder")
	marks.Name, marks.Parent = MARKS, PLACES.ReplicatedStorage
	marks:ClearAllChildren()
	local map = workspace:FindFirstChild("ElysiumMap")
	local town = map and map:FindFirstChild("SirensEndNew")
	local n = 0
	for _, part in if town then town:GetDescendants() else {} do
		if part:IsA("MeshPart") then
			for _, name in LANDMARKS do
				if part.Name == name then
					n += 1
					part:SetAttribute("Landmark", n)
					local copy = part:Clone()
					copy:ClearAllChildren()
					local skin = part:FindFirstChildOfClass("SurfaceAppearance")
					if skin then
						skin:Clone().Parent = copy
					end
					copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.CastShadow = true, false, false, false, false
					copy.Parent = marks
					part:AddTag(TAG)
					break
				end
			end
		end
	end
	table.insert(log, n .. " landmarks of Siren's End copied")
end
print("[ElysiumSea]\n" .. table.concat(log, "\n"))
return table.concat(log, "\n")
