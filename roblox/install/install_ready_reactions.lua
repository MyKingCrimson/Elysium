-- Elysium: installer of Staggers and falls are made ready before a fight needs them
-- Built by roblox/combat/build_weapon_styles.py: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.WeaponStylesReadyBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.Reactions", hunks = {
{ [=[
--
--   Reactions.clip(name, seconds, stance) -> clip (len, sink, hold, alive)
--   lengths come from AnimConfig.React; the poses are stretched to fit.
]=], [=[
--
--   Reactions.clip(name, seconds, stance) -> clip (len, sink, hold, alive), rate (how fast it is to be played)
--   Reactions.prepare(stance): makes them all ahead of time, spread over many frames
--   lengths come from AnimConfig.React; the poses are stretched to fit.
]=] },
{ [=[
end

--[[ keys: { f = frame, pose = {...}, sink = studs (standing), down = 0..1 (1: lies on its lowest
]=], [=[
end

local ahead: thread? = nil -- the one thread that makes clips before they are needed

--[[ keys: { f = frame, pose = {...}, sink = studs (standing), down = 0..1 (1: lies on its lowest
]=] },
{ [=[
		if f >= len then break end
		f = (f + STEP > len - 1) and len or f + STEP
]=], [=[
		if f >= len then break end
		if coroutine.running() == ahead and #knots % 3 == 0 then task.wait() end -- made ahead of time: a few knots a frame
		f = (f + STEP > len - 1) and len or f + STEP
]=] },
{ [=[
	if not mine then mine = {} cache[stance] = mine end
	local id = name .. fr(seconds or 0.5)
]=], [=[
	if not mine then mine = {} cache[stance] = mine end
	local rate = 1
	if name == "stagger" then -- one clip for every length: played faster or slower
		rate = CFG.React.Stagger / math.clamp(seconds or CFG.React.Stagger, CFG.React.Stagger * 0.6, CFG.React.Stagger * 1.7)
		seconds = CFG.React.Stagger
	elseif name == "downed" then -- its length is its own
		seconds = nil
	end
	local id = name .. fr(seconds or 0.5)
]=] },
{ [=[
	if not mine[id] then mine[id] = build(seconds or 0.5, stance) end
	return mine[id]
end
]=], [=[
	if not mine[id] then mine[id] = build(seconds or 0.5, stance) end
	return mine[id], rate
end

-- Makes the clips of a stance ahead of time, a few knots a frame, so that the first fall of a fight costs no frame.
local wanted, asked = {}, setmetatable({}, { __mode = "k" })
function R.prepare(stance)
	stance = stance and next(stance) and stance or NO_STANCE
	if asked[stance] then return end
	asked[stance] = true
	table.insert(wanted, stance)
	if ahead then return end
	ahead = task.spawn(function()
		task.wait() -- `ahead` is known from here
		local lengths = { stagger = CFG.React.Stagger, knockdown = CFG.React.Knockdown.fall + CFG.React.Knockdown.lie, getup = CFG.React.Knockdown.getUp, death = CFG.React.Death }
		while #wanted > 0 do
			local stanceNow = table.remove(wanted, 1)
			for _, name in ipairs(R.Names) do
				R.clip(name, lengths[name], stanceNow)
				task.wait()
			end
		end
		ahead = nil
	end)
end
]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.CombatClient", hunks = {
{ [=[
	r.set = r.wdef and MOVESETS.forWeapon(r.wdef, style) or nil
	r.welds = {}
]=], [=[
	r.set = r.wdef and MOVESETS.forWeapon(r.wdef, style) or nil
	REACTIONS.prepare(r.set and r.set.Guard)
	r.welds = {}
]=] },
{ [=[
	local set = r.set
	local clip = REACTIONS.clip(name, seconds, set and set.Guard or {})
	if not clip then return end
	local p = play(r, clip, { kind = "react", blend = 3 })
	p.react = name
]=], [=[
	local set = r.set
	local clip, rate = REACTIONS.clip(name, seconds, set and set.Guard or {})
	if not clip then return end
	local p = play(r, clip, { kind = "react", blend = 3, rate = rate })
	p.react = name
]=] }
} })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "WeaponStylesReadyBackup"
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
