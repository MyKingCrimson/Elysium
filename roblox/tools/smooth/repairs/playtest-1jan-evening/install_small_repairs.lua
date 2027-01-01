-- Elysium: five small repairs from the read-through of the playtest file of Jan 1 2027, 19:45 (README.md beside this file).
-- Run in Edit mode, playtest file only. "check" changes nothing; "install" checks first and changes nothing if one text does not fit.
-- Safe to run twice, and before or after the other installers of that evening.
local MODE = "check"
local PATCHES = { -- script, old text, new text, how often the old text may stand there, which one to change
	-- the boulder crabs asked for a fighter before CombatServer had made its hook: a warning and a second try at every start
	{ "ServerScriptService.CreatureService", [==[
	MINDS.start(World)
	local struck =]==], [==[
	ServerStorage:WaitForChild("CombatNPC") -- CombatServer makes it last; the minds ask for fighters at once
	MINDS.start(World)
	local struck =]==] },
	-- setRough wrote a global of the same name, so the moment kept in `use` was never forgotten
	{ "ReplicatedStorage.Sea", [==[
local disturbances: { Disturbance } = {}
]==], [==[
local disturbances: { Disturbance } = {}
local roughAt, roughNow = -1, 1 -- Sea.rough of the moment asked last
]==] },
	{ "ReplicatedStorage.Sea", [==[
local roughAt, roughNow = -1, 1
local function use(]==], [==[
local function use(]==] },
	-- who leaves the game no longer stays in the table
	{ "ServerScriptService.AdminServer", [==[
local lastCall = {}
]==], [==[
local lastCall = setmetatable({}, { __mode = "k" })
]==] },
	-- crystals at a cave mouth went on and off for someone standing just at the edge
	{ "StarterPlayer.StarterPlayerScripts.CaveLook", [==[
far = 260, near = 110, lowLevel = 3 }]==], [==[
far = 260, near = 110, leave = 1.08, lowLevel = 3 } -- leave: what shows goes again a little further out than it came]==] },
	{ "StarterPlayer.StarterPlayerScripts.CaveLook", [==[
math.max(p.Size.X, p.Size.Z) / 2 < reach
]==], [==[
math.max(p.Size.X, p.Size.Z) / 2 < reach * (if p.LocalTransparencyModifier < 0.5 then CONFIG.leave else 1)
]==] },
}
-- F2 showed the two rows of strike schools twice
local TWICE = { "StarterPlayer.StarterPlayerScripts.AdminClient", "\t-- [ElysiumStrikes] every school in StrikeData.Schools.Order is listed here by itself\n", "\n\tend\n" }

local ScriptEditorService = game:GetService("ScriptEditorService")
if game:GetService("RunService"):IsRunning() then error("[small repairs] stop the playtest first") end
local function scriptAt(path)
	local at = game
	for name in path:gmatch("[^%.]+") do
		at = at and (at == game and game:GetService(name) or at:FindFirstChild(name))
	end
	return at
end
local function spot(s, what, from) return s:find(what, from or 1, true) end

local sources, order, faults = {}, {}, {}
local function read(path)
	if not sources[path] then
		local s = scriptAt(path)
		if not s then table.insert(faults, "no script " .. path) return nil end
		sources[path] = { script = s, text = (s.Source:gsub("\r\n", "\n")), changed = 0 }
		table.insert(order, path)
	end
	return sources[path]
end
for i, p in ipairs(PATCHES) do
	local s = read(p[1])
	if s and not (spot(s.text, p[3]) and not (#p[3] < #p[2] and spot(s.text, p[2]))) then
		local a, b = spot(s.text, p[2])
		if not a or spot(s.text, p[2], b + 1) then
			table.insert(faults, ("%s: text %d does not stand there exactly once"):format(p[1], i))
		else
			s.text, s.changed = s.text:sub(1, a - 1) .. p[3] .. s.text:sub(b + 1), s.changed + 1
		end
	end
end
do
	local s = read(TWICE[1])
	local a, b = nil, nil
	if s then a, b = spot(s.text, TWICE[2]) end
	local c = a and spot(s.text, TWICE[2], b + 1)
	if c then
		local _, e1 = spot(s.text, TWICE[3], a)
		local _, e2 = spot(s.text, TWICE[3], c)
		if e1 and e2 and s.text:sub(a, e1) == s.text:sub(c, e2) then
			s.text, s.changed = s.text:sub(1, c - 1) .. s.text:sub(e2 + 1), s.changed + 1
		else
			table.insert(faults, "AdminClient: the two strike blocks differ; look by hand")
		end
	end
end
for _, f in ipairs(faults) do warn("[small repairs] " .. f) end
if #faults > 0 then print("[small repairs] nothing changed") return end
for _, path in ipairs(order) do
	local s = sources[path]
	if s.changed == 0 then
		print("[small repairs] already so: " .. path)
	elseif MODE == "install" then
		ScriptEditorService:UpdateSourceAsync(s.script, function() return s.text end)
		print(("[small repairs] %s: %d places"):format(path, s.changed))
	else
		print(("[small repairs] would change %s: %d places"):format(path, s.changed))
	end
end
