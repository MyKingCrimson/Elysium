-- Elysium cave doors, second part (2 January 2027). Studio, Edit mode, playtest file, after cave_doors.lua. Safe to run again. No uploads.
-- Made by roblox/mines/build_cavedoors2.py.
-- 1 Platinum: the way in stood 24 studs down a crack that is barely wider than a person. It now stands at the front of that crack and answers twice:
--   when one walks into it and when one presses the key. Admins (F2) pass without Mining 80 and are told so. A pale unseen light shows the way.
-- 2 Diamond: the same key on its way in, until its new cave is there.
-- 3 Ruby, Amethyst, Platinum: Travel sets one down straight before the opening, and the camera looks where the player looks.
-- 4 The rock round these three doors can no longer be climbed (the movement system's own tag NoParkour).
-- First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local PATCHES = {
--PATCHES
}
local LOOK = [==[
--LOOK
]==]
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local SES = game:GetService("ScriptEditorService")
local CS = game:GetService("CollectionService")
local map = workspace:FindFirstChild("ElysiumMap")
local doors = map and map:FindFirstChild("CaveEntrances")
local starter = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
local said, wrong, todo = {}, {}, {}
local function script_(path: string): any
	local at: any = game
	for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end
	return at
end
local function once(s: string, t: string): number?
	local a, b = s:find(t, 1, true)
	return (a and not s:find(t, b + 1, true)) and a or nil
end
local function way(id: string): BasePart?
	local d = doors and doors:FindFirstChild(id)
	return d and d:FindFirstChild("WayIn", true) :: BasePart?
end
if not starter then table.insert(wrong, "StarterPlayerScripts is missing") end
for _, id in { "RubyCave", "AmethystCave", "PlatinumGoldCave" } do if not (doors and doors:FindFirstChild(id)) then table.insert(wrong, "CaveEntrances." .. id .. " is missing") end end
for _, id in { "PlatinumGoldCave", "DiamondCave" } do if not way(id) then table.insert(wrong, id .. " has no WayIn") elseif not (way(id) :: BasePart):GetAttribute("CaveEntrance") then table.insert(wrong, id .. ".WayIn has no CaveEntrance") end end
for _, c in ipairs(PATCHES) do
	local at = script_(c[1])
	if not at then table.insert(wrong, c[1] .. " is missing") continue end
	local src = at.Source:gsub("\r\n", "\n")
	local done = once(src, c[3]) ~= nil
	local from, to = c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if done ~= (MODE == "undo") then table.insert(said, at.Name .. ": already done")
	elseif once(src, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once: " .. from:sub(1, 70)) end
end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then return ("ready: %d texts to change\n%s"):format(#todo, table.concat(said, "\n")) end
local back = MODE == "undo"

-- the door of Platinum: to the front of the crack, and back
local door = way("PlatinumGoldCave") :: BasePart
if back then
	local was = door:GetAttribute("Was")
	if was then door.CFrame = was door:SetAttribute("Was", nil) end
elseif not door:GetAttribute("Was") then
	door:SetAttribute("Was", door.CFrame)
	door.CFrame = door.CFrame.Rotation + Vector3.new(1438, 353, -6291)
end
for _, id in { "PlatinumGoldCave", "DiamondCave" } do
	local d = way(id) :: BasePart
	for _, n in { "AskIn", "WayLight" } do local o = d:FindFirstChild(n) if o then o:Destroy() end end
	if back then continue end
	local ask = Instance.new("ProximityPrompt") -- CraftServer already hears every prompt on a part with CaveEntrance
	ask.Name, ask.ActionText, ask.ObjectText, ask.MaxActivationDistance, ask.RequiresLineOfSight = "AskIn", "Go in", "", 14, false
	ask.Parent = d
	if id == "PlatinumGoldCave" then
		local l = Instance.new("PointLight") -- pale daylight, never gold: gold light belongs to holy magic
		l.Name, l.Color, l.Brightness, l.Range, l.Shadows = "WayLight", Color3.fromRGB(196, 206, 224), 0.9, 26, false
		l.Parent = d
	end
end
-- rock that can't be climbed
local tagged = 0
for _, id in { "RubyCave", "AmethystCave", "PlatinumGoldCave" } do
	for _, p in doors[id]:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			if back then
				if p:GetAttribute("NoParkourByCaves") then CS:RemoveTag(p, "NoParkour") p:SetAttribute("NoParkourByCaves", nil) end
			elseif not CS:HasTag(p, "NoParkour") then
				CS:AddTag(p, "NoParkour")
				p:SetAttribute("NoParkourByCaves", true)
				tagged += 1
			end
		end
	end
end
local old = starter:FindFirstChild("TravelLook")
if old then old:Destroy() end
if not back then
	local s = Instance.new("LocalScript")
	s.Name, s.Source = "TravelLook", LOOK
	s.Parent = starter
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		s = s:gsub("\r\n", "\n")
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	table.insert(said, t[1].Name .. ": changed")
end
return ("%s done, %d rocks no longer climbed\n%s"):format(MODE, tagged, table.concat(said, "\n"))
