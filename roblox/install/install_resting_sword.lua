-- Elysium: installer of the arming sword and the cavalry sabre hang low by the leg when nobody fights. Before, they lay on the shoulder, and the rule that keeps a blade out of the arm swung them out sideways. Goes on top of install_weapon_styles.lua.
-- Built by roblox/combat/build_weapon_styles.py: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.WeaponStylesRestBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.StancePoses", hunks = {
{ [=[
		Guard = { RS = { 60, 0, 30 }, RE = { 80, 0, 0 }, RW = { -5, 0, 0 }, LS = { 20, 0, -15 }, LE = { 40, 0, 0 } },
		Idle = { RS = { 49, -2, -20 }, RE = { 106, 0, 0 }, RW = { 14, -2, 0 }, LS = { 0, 0, -6 }, LE = { 20, 0, 0 } },
		Block = { RS = { 48, 1, -22 }, RE = { 54, 0, 0 }, RW = { -12, -2, 0 }, LS = { 48, 0, 16 }, LE = { 72, 0, 0 } },
]=], [=[
		Guard = { RS = { 60, 0, 30 }, RE = { 80, 0, 0 }, RW = { -5, 0, 0 }, LS = { 20, 0, -15 }, LE = { 40, 0, 0 } },
		Idle = { RS = { 2, 0, 10 }, RE = { 20, 0, 0 }, RW = { -56, 2, 0 }, LS = { 0, 0, -6 }, LE = { 20, 0, 0 } },
		Block = { RS = { 48, 1, -22 }, RE = { 54, 0, 0 }, RW = { -12, -2, 0 }, LS = { 48, 0, 16 }, LE = { 72, 0, 0 } },
]=] },
{ [=[
		Guard = { RS = { 106, 0, 10 }, RE = { 30, 0, 0 }, RW = { -176, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 } },
		Idle = { RS = { 42, -1, -17 }, RE = { 110, 0, 0 }, RW = { 10, -1, 0 }, LS = { -8, 0, -6 }, LE = { 70, 0, 0 } },
		Block = { RS = { 68, 0, 14 }, RE = { 50, 0, 0 }, RW = { -40, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 } },
]=], [=[
		Guard = { RS = { 106, 0, 10 }, RE = { 30, 0, 0 }, RW = { -176, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 } },
		Idle = { RS = { -8, -4, 12 }, RE = { 28, 0, 0 }, RW = { -57, -2, 0 }, LS = { -8, 0, -6 }, LE = { 70, 0, 0 } },
		Block = { RS = { 68, 0, 14 }, RE = { 50, 0, 0 }, RW = { -40, 0, 0 }, LS = { -8, 0, -6 }, LE = { 72, 0, 0 } },
]=] }
} })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "WeaponStylesRestBackup"
local function log(line) table.insert(report, line) print("[WeaponStyles] " .. line) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
-- how often a piece is in a script: 0, 1 or 2 (more than once)
local function times(src, piece)
	local at = string.find(src, piece, 1, true)
	if not at then return 0 end
	return string.find(src, piece, at + 1, true) and 2 or 1, at
end

assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
assert(not RunService:IsRunning(), "Stop the play test first: this changes the place itself")
local back = MODE == "undo"
local planned, wrong, there, todo = {}, 0, 0, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if not (s and s:IsA("LuaSourceContainer")) then
		wrong += 1
		log("MISSING script " .. p.path)
		continue
	end
	local src, done = string.gsub(s.Source, "\r\n", "\n"), 0
	for i = 1, #p.hunks do
		local h = p.hunks[back and #p.hunks + 1 - i or i]
		local o = 0 -- a place with two forms (the climbing installer writes the second): the one that stands here counts
		if h[3] and times(src, h[1]) == 0 and times(src, h[2]) == 0 then o = 2 end
		local from, to = h[o + (back and 2 or 1)], h[o + (back and 1 or 2)]
		local n, at = times(src, from)
		if from == to and n == 1 then
			there += 1
		elseif n == 1 then
			src = string.sub(src, 1, at - 1) .. to .. string.sub(src, at + #from)
			done += 1
		elseif n == 0 and times(src, to) == 1 then
			there += 1
		else
			wrong += 1
			log(("DOES NOT FIT: %s, place %d (found %d times): %s"):format(p.path, i, n, string.sub(from, 1, 160)))
		end
	end
	todo += done
	if done > 0 then table.insert(planned, { script = s, source = src, path = p.path, places = done }) end
end
for _, n in ipairs(NEW) do
	if not find(string.match(n.path, "^(.*)%.[^%.]+$")) and not string.find(n.path, "^ReplicatedStorage%.WeaponStyles%.") then
		wrong += 1
		log("MISSING place for " .. n.path)
	end
end
log(("%s: %d places to change in %d scripts, %d already done, %d don't fit, %d modules of its own"):format(MODE, todo, #planned, there, wrong, #NEW))
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

local backup = ServerStorage:FindFirstChild(BACKUP)
if not back then
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = BACKUP
		backup.Parent = ServerStorage
	end
	for _, p in ipairs(planned) do
		if not backup:FindFirstChild(p.path) then
			local copy = p.script:Clone()
			copy.Name = p.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
	end
	for _, n in ipairs(NEW) do
		local parentPath, name = string.match(n.path, "^(.*)%.([^%.]+)$")
		local parent = find(parentPath)
		local s = parent:FindFirstChild(name)
		if not s then
			s = Instance.new("ModuleScript")
			s.Name = name
			s.Parent = parent
		end
		s.Source = n.source
	end
end
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("%s: %d places (%d characters)"):format(p.path, p.places, #p.source))
end
if back then -- its own modules last: nobody asks for them any more
	for i = #NEW, 1, -1 do
		local s = find(NEW[i].path)
		if s then s:Destroy() end
	end
end
-- read again what was written
for _, p in ipairs(planned) do assert(p.script.Source == p.source, "not written whole: " .. p.path) end
for _, n in ipairs(NEW) do
	local s = find(n.path)
	assert(back and not s or not back and s and s.Source == n.source, "not written whole: " .. n.path)
end
log(back and "taken out again" or "installed and read back; play it before you save")
return table.concat(report, "\n")
