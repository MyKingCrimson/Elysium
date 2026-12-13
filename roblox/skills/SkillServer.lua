-- Elysium: Ringbearers — skills wiring (server)
-- Put this Script in ServerScriptService, named "SkillServer".
--
-- Starts Hunting and the placeholder spells, and answers the clients:
--   ReplicatedStorage.SkillRemote (RemoteFunction)  "snapshot" (levels, bonuses, gates), "cast"
--   ReplicatedStorage.SkillEvent  (RemoteEvent)     server pushes: XP, LevelUp, Kill, Skin*, Cast FX
-- Every request is checked on the server; the client never decides XP, damage or loot.
--
-- Studio/test hook: ServerStorage.SkillDebug:Invoke(cmd, ...)
--   "selftest" [player]        exploit and rule tests (SkillTests); restores XP after
--   "rates"                    XP/hour estimates per skill at levels 1/30/60/90
--   "setxp", player, skill, xp | "setlevel", player, skill, level
--   "levels", player           -> { Strength = n, ... }
--   "spawn", id, position      a creature (no zone)
--   "zones"                    zone report     | "give", player, id, n

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")

local S = require(SSS:WaitForChild("SkillService"))
local HUNT = require(SSS:WaitForChild("HuntingService"))
local SPELL = require(SSS:WaitForChild("SpellService"))
local D, K = S.D, S.K

local function remote(class, name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if r and r.ClassName ~= class then r:Destroy() r = nil end
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end
local skillRemote = remote("RemoteFunction", "SkillRemote")
local skillEvent = remote("RemoteEvent", "SkillEvent")
S.setEvent(skillEvent)

SPELL.init(S)
local report = HUNT.init(S)
for _, line in ipairs(report) do print("[Hunting] " .. line) end

---------------------------------------------------------------------------
-- Characters
---------------------------------------------------------------------------
local function onCharacter(player, char)
	SPELL.initCharacter(player, char)
	task.defer(function() S.applyBonuses(player) end)
end
local function onPlayer(player)
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then onCharacter(player, player.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
local buckets = {}
local function allow(player)
	local b = buckets[player]
	local t = os.clock()
	if not b then b = { tokens = 10, t = t } buckets[player] = b end
	b.tokens = math.min(10, b.tokens + (t - b.t) * 6)
	b.t = t
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end
Players.PlayerRemoving:Connect(function(p) buckets[p] = nil end)

local function snapshot(player)
	local k = S.data(player)
	if not k then return nil end
	local out = { skills = {}, spells = {} }
	for _, skill in ipairs(K.Skills.Order) do
		local xp = k.xp[skill] or 0
		local lvl = D.levelForXp(skill, xp)
		table.insert(out.skills, {
			id = skill, name = K.Skills.Names[skill], xp = math.floor(xp), level = lvl,
			from = D.xpForLevel(skill, lvl), to = lvl < K.Skills.MaxLevel and D.xpForLevel(skill, lvl + 1) or nil,
			bonuses = D.bonusLines(skill, lvl),
		})
	end
	for _, id in ipairs(K.Spells.Order) do
		local sp = K.Spells[id]
		table.insert(out.spells, { id = id, name = sp.name, key = sp.key, cost = sp.cost, cooldown = sp.cooldown, desc = sp.desc })
	end
	local knife = HUNT.bestKnife(player)
	out.knife = knife and { tier = knife.tier, mat = knife.mat } or nil
	return out
end

skillRemote.OnServerInvoke = function(player, action, a, b)
	if not allow(player) then return nil end
	if action == "snapshot" then
		return snapshot(player)
	elseif action == "cast" then
		if type(a) ~= "string" then return false end
		local ok, res = SPELL.cast(player, a, b)
		if ok and type(res) == "table" then
			-- everyone nearby sees the spell
			skillEvent:FireAllClients("CastFX", player.Character, res.spell, res.from, res.to, res.target)
			return true, { healed = res.healed, dealt = res.dealt }
		end
		return false, res
	end
	return nil
end

---------------------------------------------------------------------------
-- Debug hook (Studio, tests, admin)
---------------------------------------------------------------------------
local hook = ServerStorage:FindFirstChild("SkillDebug") or Instance.new("BindableFunction")
hook.Name = "SkillDebug"
hook.OnInvoke = function(cmd, a, b, c)
	if cmd == "selftest" then
		local TESTS = require(SSS:WaitForChild("SkillTests"))
		return TESTS.run(S, HUNT, SPELL, a or Players:GetPlayers()[1])
	elseif cmd == "rates" then
		local TESTS = require(SSS:WaitForChild("SkillTests"))
		return TESTS.rates(S)
	elseif cmd == "setxp" then
		return S.setXP(a, b, c)
	elseif cmd == "setlevel" then
		return S.setXP(a, b, D.xpForLevel(b, c))
	elseif cmd == "levels" then
		return S.levels(a)
	elseif cmd == "spawn" then
		local m = HUNT.spawn(a, b)
		return m and m:GetFullName() or nil
	elseif cmd == "zones" then
		local out = {}
		for _, z in ipairs(HUNT.zones()) do
			table.insert(out, ("%s @ %s (%.0f, %.0f, %.0f) alive %d/%d"):format(z.id, z.anchor, z.center.X, z.center.Y, z.center.Z, z.alive, z.cap))
		end
		return table.concat(out, "\n")
	elseif cmd == "give" then
		local g = ServerStorage:FindFirstChild("GiveItem")
		return g and g:Invoke(a, b, c or 1)
	end
	return nil
end
hook.Parent = ServerStorage

ReplicatedStorage:SetAttribute("SkillsReady", true)
