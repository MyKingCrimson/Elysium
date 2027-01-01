-- Shared by update_sea_playtest.lua and its undo (pasted in by build.py). UNDO is set by build.py.
-- Replaces only the sea's own scripts; SeaSwim (the diving thread's) and everybody else's scripts stay as they are.
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local PLACES = { ReplicatedStorage = game:GetService("ReplicatedStorage"), ServerScriptService = game:GetService("ServerScriptService"), StarterPlayerScripts = SP }
local STORE = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local KEEP, MARKS, TAG = "SeaBefore_1jan", "CoastLandmarks", "CoastLandmark"
local log = {}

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

if UNDO then
	local kept = STORE:FindFirstChild(KEEP)
	assert(kept, "Nothing was changed: there is no " .. KEEP .. " in ServerStorage.")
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
			if not m.old or sum(s.Source) ~= m.old then
				table.insert(strange, m.name .. " was changed by somebody")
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
			old.Parent = kept
		end
		local s = Instance.new(m.class)
		s.Name, s.Source = m.name, m.source
		s:SetAttribute("ElysiumSea", true)
		s.Parent = PLACES[m.place]
	end
	table.insert(log, #todo .. " sea scripts are new, the old ones lie in ServerStorage." .. KEEP)
	-- 3. copies of Siren's End's great bones, for when the real ones are let go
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
