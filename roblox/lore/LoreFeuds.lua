--!strict
-- Purpose: the rules of feuds (faction PvP missions between sworn rivals) as pure functions over one character's lore
--   state: which feuds a character may take, taking and dropping one, counting a mark, the reward, the journal rows.
-- Dependencies: LoreCore (standing, tiers), LoreRegistry (hostile pairs). No Roblox services: FeudService wraps it
--   (who downed whom, positions, per-server caps) and the offline tests run it under plain Luau.
-- Public API: offered(reg, st) -> { feudId }, take(reg, st, feudId, now) -> (ok, msg), drop(reg, st, now) -> (ok, msg),
--   counts(reg, st, victimSworn) -> boolean, mark(reg, st, now, raceId, out) -> (done, feud), journal(reg, st, now).

local Core = require(script.Parent:WaitForChild("LoreCore")) :: any

local M = {}

-- The faction a character is sworn to in the feud's bloc is the feud's own faction.
local function swornTo(reg: any, st: any, faction: string): boolean
	local f = reg.factions[faction]
	local s = f and st.sw[f.bloc]
	return s ~= nil and s.f == faction
end

-- Feuds this character may hold: those of factions it is sworn to.
function M.offered(reg: any, st: any): { string }
	local out = {}
	for _, id in ipairs(reg.feudOrder) do
		if swornTo(reg, st, reg.feuds[id].faction) then
			table.insert(out, id)
		end
	end
	return out
end

function M.take(reg: any, st: any, feudId: string, now: number): (boolean, string)
	local feud = reg.feuds[feudId]
	if not feud then
		return false, "There is no such feud."
	end
	local fname = reg.factions[feud.faction].name
	if not swornTo(reg, st, feud.faction) then
		return false, "Only those sworn to " .. fname .. " are given its feuds."
	end
	if st.pm.id == feudId then
		return false, "You already carry this feud."
	end
	if st.pm.id then
		return false, "Finish or drop the feud you carry first."
	end
	if now < st.pm.c then
		return false, string.format("%s has no work for you for another %d minutes.", fname, math.ceil((st.pm.c - now) / 60))
	end
	st.pm = { id = feudId, n = 0, t = now, c = 0 }
	return true, "Feud taken: " .. feud.title .. "."
end

function M.drop(reg: any, st: any, now: number): (boolean, string)
	local feud = st.pm.id and reg.feuds[st.pm.id]
	if not feud then
		return false, "You carry no feud."
	end
	st.pm = { n = 0, t = 0, c = now + reg.config.Feud.CooldownMinutes * 60 }
	return true, "Feud dropped: " .. feud.title .. "."
end

-- Does a player sworn to these factions ({ [factionId] = true }) count as a mark for this holder's feud?
-- Never an unsworn player: an empty set never counts.
function M.counts(reg: any, st: any, victimSworn: { [string]: boolean }): boolean
	local feud = st.pm.id and reg.feuds[st.pm.id]
	if not feud or not swornTo(reg, st, feud.faction) then
		return false
	end
	for _, a in ipairs(feud.against) do
		if victimSworn[a] then
			return true
		end
	end
	return false
end

-- Counts one mark (FeudService has checked counts, place and caps). On the last mark: reward, cooldown.
-- Returns (done, feud). Side effects for the server go into out (gold, rep, toast).
function M.mark(reg: any, st: any, now: number, raceId: string?, out: { any }): (boolean, any)
	local feud = st.pm.id and reg.feuds[st.pm.id]
	if not feud then
		return false, nil
	end
	local cfg = reg.config.Feud
	st.pm.n += 1
	Core.addRep(reg, st, feud.faction, cfg.MarkStanding, raceId, out)
	if st.pm.n < feud.marks then
		table.insert(out, { kind = "toast", text = string.format("%s: mark %d of %d.", feud.title, st.pm.n, feud.marks) })
		return false, feud
	end
	local r = cfg.Rewards[feud.reward]
	st.pm = { n = 0, t = 0, c = now + cfg.CooldownMinutes * 60 }
	if r.gold and r.gold > 0 then
		table.insert(out, { kind = "gold", amount = r.gold })
	end
	if r.standing and r.standing ~= 0 then
		Core.addRep(reg, st, feud.faction, r.standing, raceId, out)
	end
	table.insert(out, { kind = "toast", text = "Feud settled: " .. feud.title .. "." })
	return true, feud
end

-- Journal rows: the feud carried (with progress) and the ones on offer, with names already resolved.
function M.journal(reg: any, st: any, now: number): any
	local rows = {}
	local function names(list: { string }): string
		local out = {}
		for _, id in ipairs(list) do
			table.insert(out, reg.factions[id].name)
		end
		return table.concat(out, ", ")
	end
	local wait = math.max(0, st.pm.c - now)
	local list = M.offered(reg, st)
	-- a feud carried from an oath since broken stays listed, so it can be dropped
	if st.pm.id and not table.find(list, st.pm.id) then
		table.insert(list, 1, st.pm.id)
	end
	for _, id in ipairs(list) do
		local f = reg.feuds[id]
		table.insert(rows, {
			id = id, title = f.title, brief = f.brief, giver = reg.factions[f.faction].name, against = names(f.against),
			marks = f.marks, n = st.pm.id == id and st.pm.n or 0, active = st.pm.id == id,
			canTake = st.pm.id == nil and wait == 0, waitMinutes = math.ceil(wait / 60),
		})
	end
	return rows
end

return M
