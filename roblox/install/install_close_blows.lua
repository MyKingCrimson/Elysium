-- Elysium: installer of a blow also lands on somebody who stands chest to chest in front of the striker. Before, the blade began beyond them and passed by. Goes on top of install_weapon_styles.lua.
-- Built by roblox/combat/build_weapon_styles.py: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.WeaponStylesCloseBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.HitboxData", hunks = {
{ [=[
HitboxData.Margin = 0.2 -- studs added all round: between two reports of a moving body its true place is uncertain by about this much

]=], [=[
HitboxData.Margin = 0.2 -- studs added all round: between two reports of a moving body its true place is uncertain by about this much
-- Somebody who stands inside the blade (two chests meet at 1 stud, the hilt is further out than that): the forearm and the hilt strike as well.
-- Range: studs between the two roots, over the ground; Ahead: the least share of that which lies straight ahead; Same: nearer than this there is no direction.
HitboxData.Close = { Range = 1.8, Ahead = 0.5, Same = 0.6 }

]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.CombatServer", hunks = {
{ [=[
	return near
end

local function sweep(f, a, f0, f1, t)
	local clip, move, look = a.clip, a.move, f.root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z).Unit
]=], [=[
	return near
end

-- does `pos` stand so near in front of `from` that the blade begins beyond it (HitboxData.Close)
local function insideBlade(from, look, pos)
	local near, off = BOXES.Close, Vector3.new(pos.X - from.X, 0, pos.Z - from.Z)
	local far = off.Magnitude
	return far <= near.Range and (far < near.Same or off:Dot(look) >= far * near.Ahead)
end

local function sweep(f, a, f0, f1, t)
	local clip, move, look = a.clip, a.move, f.root.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z).Unit
]=] },
{ [=[
			pos -= beside
			if lead > 0 then pos -= look * leadTo(a, rootCF.Position, look, lead, pos) end -- (the target nearer is the attacker further)
]=], [=[
			pos -= beside
			local here = pos
			if lead > 0 then pos -= look * leadTo(a, rootCF.Position, look, lead, pos) end -- (the target nearer is the attacker further)
]=] },
{ [=[
			if gap > 0 and prevTip then gap = gapTo(target, pos, prevTip, wt) - wide end -- the path of the point between samples
			if gap <= 0 then
]=], [=[
			if gap > 0 and prevTip then gap = gapTo(target, pos, prevTip, wt) - wide end -- the path of the point between samples
			if gap > 0 and insideBlade(rootCF.Position, look, here) then gap = gapTo(target, here, rootCF.Position, wb) - wide end
			if gap <= 0 then
]=] }
} })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "WeaponStylesCloseBackup"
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
