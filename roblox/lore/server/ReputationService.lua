--!strict
-- Purpose: standing (reputation) with the factions of Elysium for other server systems: read points and tiers,
--   add or remove standing (with ripples to allies and rivals), oaths (one faction per bloc), PvP eligibility.
-- Dependencies: QuestService (owns the state), LoreCore (rules), LoreConfig.Rep (numbers).
-- Public API: points(player, faction), tier(player, faction), tierName(player, faction), add(player, factionKey, amount),
--   sworn(player, bloc) -> factionId?, swear(player, faction) -> (ok, msg), hostile(a, b) -> boolean (sworn rivals or
--   enemies: the only pairs faction PvP missions may set against each other).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Lore = ReplicatedStorage:WaitForChild("Lore")
local Core = require(Lore:WaitForChild("LoreCore")) :: any
local Registry = require(Lore:WaitForChild("LoreRegistry")) :: any
local Quests = require(ServerScriptService:WaitForChild("QuestService")) :: any

local R = {}

function R.points(player: Player, faction: string): number?
	local st = Quests.state(player)
	return st and Core.points(Quests.registry(), st, faction, Quests.race(player))
end

function R.tier(player: Player, faction: string): number?
	local st = Quests.state(player)
	return st and Core.tier(Quests.registry(), st, faction, Quests.race(player))
end

function R.tierName(player: Player, faction: string): string?
	local reg = Quests.registry()
	local t = R.tier(player, faction)
	local f = reg.factions[faction]
	return t and f and (reg.tiers[f.tiers] or {})[t]
end

-- amount is a size from config (never a client value). factionKey may be "bloc:<id>".
function R.add(player: Player, factionKey: string, amount: number): boolean
	if type(amount) ~= "number" or amount ~= amount then
		return false
	end
	return Quests.mutate(player, function(st, out, race)
		Core.addRep(Quests.registry(), st, factionKey, amount, race, out)
	end)
end

function R.sworn(player: Player, bloc: string): string?
	local st = Quests.state(player)
	local s = st and st.sw[bloc]
	return s and s.f
end

function R.swear(player: Player, faction: string): (boolean, string)
	local ok, msg = false, "Play a character first."
	Quests.mutate(player, function(st, out, race)
		ok, msg = Core.swear(Quests.registry(), st, faction, race, os.time(), out)
	end)
	return ok, msg
end

-- Two players sworn to factions that are rivals or enemies of each other (within any bloc).
function R.hostile(a: Player, b: Player): boolean
	local reg = Quests.registry()
	local sa, sb = Quests.state(a), Quests.state(b)
	if not (sa and sb) then
		return false
	end
	local mine, theirs = {}, {}
	for _, s in pairs(sa.sw) do
		mine[s.f] = true
	end
	for _, s in pairs(sb.sw) do
		theirs[s.f] = true
	end
	for _, rel in ipairs(reg.relations) do
		if rel.kind == "rival" or rel.kind == "enemy" then
			for _, x in ipairs(Registry.factionsOf(reg, rel.a)) do
				for _, y in ipairs(Registry.factionsOf(reg, rel.b)) do
					if (mine[x] and theirs[y]) or (mine[y] and theirs[x]) then
						return true
					end
				end
			end
		end
	end
	return false
end

return R
