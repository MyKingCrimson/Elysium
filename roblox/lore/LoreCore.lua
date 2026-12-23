--!strict
-- Purpose: the rules of the lore systems as pure functions over one character's lore state: quest stages, flags,
--   effects, one-time rules, standing (reputation) with ripples and swearing, greetings, dialogue views, journal.
-- Dependencies: LoreConditions (pure). No Roblox services: the server wraps it (QuestService, DialogueService) and
--   offline tests run it under plain Luau.
-- Public API: newState, normalize, context, setStage, setFlag, addRep, points, tier, swear, applyEffects, runRules,
--   greetingFor, view, choose, journal, hidden. Side effects the server must carry out come back in an `out` list.

local Conditions = require(script.Parent:WaitForChild("LoreConditions"))
local LoreRegistry = require(script.Parent:WaitForChild("LoreRegistry")) :: any

local M = {}

export type State = {
	v: number,
	q: { [string]: { s: string, d: boolean? } },
	f: { [string]: boolean },
	r: { [string]: number },
	sw: { [string]: { f: string, t: number } },
	pm: { id: string?, n: number, t: number, c: number }, -- the feud (faction PvP mission) held: id, marks, taken, cooldown until
	nf: number, -- flag count (kept so the cap check is O(1))
}

-- Side effects for the server (I/O): give/take items, gold, xp, documents, nodes to play, notices.
export type Out = { any }

M.VERSION = 1

local function flagCount(f: { [string]: boolean }): number
	local n = 0
	for _ in pairs(f) do
		n += 1
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------------------------------------------------
function M.newState(): State
	return { v = M.VERSION, q = {}, f = {}, r = {}, sw = {}, pm = { n = 0, t = 0, c = 0 }, nf = 0 }
end

-- A saved table (or nil) made safe: unknown quests and stages dropped, numbers clamped, types fixed.
function M.normalize(reg: any, raw: any): State
	local st = M.newState()
	if type(raw) ~= "table" then
		return st
	end
	if type(raw.q) == "table" then
		for qid, q in pairs(raw.q) do
			if type(q) == "table" and reg.order[qid] and type(q.s) == "string" and reg.order[qid][q.s] then
				st.q[qid] = { s = q.s, d = q.d == true or nil }
			end
		end
	end
	if type(raw.f) == "table" then
		for k, v in pairs(raw.f) do
			if type(k) == "string" and v == true then
				st.f[k] = true
			end
		end
	end
	if type(raw.r) == "table" then
		for k, v in pairs(raw.r) do
			if reg.factions[k] and type(v) == "number" and v == v then
				st.r[k] = math.clamp(math.floor(v), reg.config.Rep.Min, reg.config.Rep.Max)
			end
		end
	end
	if type(raw.sw) == "table" then
		for bloc, s in pairs(raw.sw) do
			if reg.blocs[bloc] and type(s) == "table" and reg.factions[s.f] and reg.factions[s.f].bloc == bloc then
				st.sw[bloc] = { f = s.f, t = tonumber(s.t) or 0 }
			end
		end
	end
	if type(raw.pm) == "table" then
		local pm = raw.pm
		local feud = type(pm.id) == "string" and reg.feuds and reg.feuds[pm.id]
		st.pm = {
			id = feud and pm.id or nil,
			n = feud and math.clamp(math.floor(tonumber(pm.n) or 0), 0, feud.marks - 1) or 0,
			t = tonumber(pm.t) or 0,
			c = tonumber(pm.c) or 0,
		}
	end
	st.nf = flagCount(st.f)
	return st
end

-- What is saved: the state without the derived count.
function M.pack(st: State): any
	return { v = st.v, q = st.q, f = st.f, r = st.r, sw = st.sw, pm = st.pm }
end

function M.context(reg: any, st: State, raceId: string?): Conditions.Context
	return {
		state = st :: any,
		people = Conditions.peopleOf(raceId),
		order = reg.order,
		marked = reg.marked,
		tier = function(faction: string): number
			return M.tier(reg, st, faction, raceId)
		end,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- Flags and stages
---------------------------------------------------------------------------------------------------------------------
function M.setFlag(reg: any, st: State, flag: string): boolean
	if st.f[flag] then
		return false
	end
	if st.nf >= reg.config.Quest.MaxFlags then
		return false
	end
	st.f[flag] = true
	st.nf += 1
	return true
end

function M.clearFlag(st: State, flag: string)
	if st.f[flag] then
		st.f[flag] = nil
		st.nf -= 1
	end
end

-- Moves a quest forward to `stage` (starting it if needed). Never moves back unless forced (admin tools).
function M.setStage(reg: any, st: State, quest: string, stage: string, force: boolean?, out: Out?): boolean
	local order = reg.order[quest]
	local want = order and order[stage]
	if not want then
		return false
	end
	local q = st.q[quest]
	if q and not force then
		local now = order[q.s] or 0
		if want <= now then
			return false
		end
	end
	local started = q == nil
	st.q[quest] = { s = stage, d = q and q.d or nil }
	if out then
		table.insert(out, { kind = "stage", quest = quest, stage = stage, started = started })
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Standing
---------------------------------------------------------------------------------------------------------------------
local function startPoints(reg: any, faction: string, raceId: string?): number
	local f = reg.factions[faction]
	local off = 0
	if f and f.start then
		off += f.start.Ringbearer or 0
		local people = Conditions.peopleOf(raceId)
		if people then
			off += f.start[people] or 0
		end
	end
	local t = math.clamp(3 + off, 1, 6)
	return reg.config.Rep.TierStart[t]
end

function M.points(reg: any, st: State, faction: string, raceId: string?): number
	return st.r[faction] or startPoints(reg, faction, raceId)
end

function M.tierOfPoints(reg: any, pts: number): number
	local th = reg.config.Rep.Thresholds
	local t = 1
	for i = 1, #th do
		if pts >= th[i] then
			t = i
		end
	end
	return t
end

function M.tier(reg: any, st: State, faction: string, raceId: string?): number
	return M.tierOfPoints(reg, M.points(reg, st, faction, raceId))
end

local function change(reg: any, st: State, faction: string, amount: number, raceId: string?, out: Out?)
	local cfg = reg.config.Rep
	local before = M.points(reg, st, faction, raceId)
	local after = math.clamp(math.floor(before + amount + 0.5), cfg.Min, cfg.Max)
	if after == before then
		return
	end
	st.r[faction] = after
	if out then
		local t0, t1 = M.tierOfPoints(reg, before), M.tierOfPoints(reg, after)
		table.insert(out, { kind = "rep", faction = faction, delta = after - before, tier = t1, tierChanged = t0 ~= t1 })
	end
end

-- Adds standing with a faction (or every faction of "bloc:<id>"), then ripples once to its relations.
function M.addRep(reg: any, st: State, key: string, amount: number, raceId: string?, out: Out?)
	local direct = LoreRegistry.factionsOf(reg, key)
	local isDirect: { [string]: boolean } = {}
	for _, f in ipairs(direct) do
		isDirect[f] = true
		change(reg, st, f, amount, raceId, out)
	end
	local ripple: { [string]: number } = {}
	for _, rel in ipairs(reg.relations) do
		local share = reg.config.Rep.Ripple[rel.kind] or 0
		local as, bs = LoreRegistry.factionsOf(reg, rel.a), LoreRegistry.factionsOf(reg, rel.b)
		for _, a in ipairs(as) do
			for _, b in ipairs(bs) do
				-- "owes" runs one way (a owes b): b's gain makes a's standing rise a little; ally/rival/enemy both ways
				if isDirect[a] and not isDirect[b] and rel.kind ~= "owes" then
					ripple[b] = (ripple[b] or 0) + amount * share
				end
				if isDirect[b] and not isDirect[a] then
					ripple[a] = (ripple[a] or 0) + amount * share
				end
			end
		end
	end
	for f, d in pairs(ripple) do
		if math.abs(d) >= 1 then
			change(reg, st, f, d, raceId, out)
		end
	end
end

-- Sworn to one faction per bloc (needed for faction missions, PvP among them). now = os.time().
function M.swear(reg: any, st: State, faction: string, raceId: string?, now: number, out: Out?): (boolean, string)
	local f = reg.factions[faction]
	if not f then
		return false, "There is no such faction."
	end
	local cfg = reg.config.Rep
	if M.tier(reg, st, faction, raceId) < cfg.SwearTier then
		local ladder = reg.tiers[f.tiers]
		return false, string.format("%s will take your oath once you are %s.", f.name, ladder and ladder[cfg.SwearTier] or "trusted")
	end
	local cur = st.sw[f.bloc]
	if cur and cur.f == faction then
		return false, "You are already sworn to " .. f.name .. "."
	end
	if cur then
		local wait = cur.t + cfg.SwearCooldownHours * 3600 - now
		if wait > 0 then
			return false, string.format("Your oath to %s still holds for %d hours.", reg.factions[cur.f].name, math.ceil(wait / 3600))
		end
		change(reg, st, cur.f, -cfg.UnswearPenalty, raceId, out)
	end
	st.sw[f.bloc] = { f = faction, t = now }
	if out then
		table.insert(out, { kind = "sworn", faction = faction, bloc = f.bloc })
	end
	return true, "You are sworn to " .. f.name .. "."
end

---------------------------------------------------------------------------------------------------------------------
-- Effects and rules
---------------------------------------------------------------------------------------------------------------------
local function giveReward(reg: any, st: State, key: string, raceId: string?, out: Out)
	local r = reg.config.Rewards[key]
	if not r then
		return
	end
	if r.gold and r.gold ~= 0 then
		table.insert(out, { kind = "gold", amount = r.gold })
	end
	for _, e in ipairs(r.items or {}) do
		table.insert(out, { kind = "give", item = e[1], count = e[2] or 1 })
	end
	for _, e in ipairs(r.take or {}) do
		table.insert(out, { kind = "take", item = e[1], count = e[2] or 1 })
	end
	for _, e in ipairs(r.xp or {}) do
		table.insert(out, { kind = "xp", skill = e[1], amount = e[2] })
	end
	for _, e in ipairs(r.rep or {}) do
		M.addRep(reg, st, e[1], e[2], raceId, out)
	end
	local ctx = M.context(reg, st, raceId)
	for _, e in ipairs(r.repIf or {}) do
		if Conditions.eval({ flag = e.flag, notFlag = e.notFlag }, ctx) then
			M.addRep(reg, st, e.faction, e.amount, raceId, out)
		end
	end
	if r.completes and st.q[r.completes] and not st.q[r.completes].d then
		st.q[r.completes].d = true
		table.insert(out, { kind = "done", quest = r.completes })
	end
end

-- Applies a list of LoreTypes effects. quest = the questline they belong to (documents and plays resolve in it).
function M.applyEffects(reg: any, st: State, effects: any, quest: string, raceId: string?, out: Out)
	if type(effects) ~= "table" then
		return
	end
	local cfg = reg.config.Quest
	for _, e in ipairs(effects) do
		if (e.marked and not reg.marked[e.marked]) or (e.notMarked and reg.marked[e.notMarked]) then
			continue -- belongs to the other state of the map
		end
		if e.setFlag then
			M.setFlag(reg, st, e.setFlag)
		end
		if e.clearFlag then
			M.clearFlag(st, e.clearFlag)
		end
		if e.startQuest then
			local alias = cfg.Aliases[e.startQuest]
			if alias then
				if alias.flag then
					M.setFlag(reg, st, alias.flag)
				end
				if alias.quest and not st.q[alias.quest] then
					local first = reg.quests[alias.quest].stages[1].id
					M.setStage(reg, st, alias.quest, first, false, out)
				end
			elseif reg.quests[e.startQuest] and not st.q[e.startQuest] then
				M.setStage(reg, st, e.startQuest, reg.quests[e.startQuest].stages[1].id, false, out)
			end
		end
		if e.setStage then
			M.setStage(reg, st, e.setStage.quest, e.setStage.stage, false, out)
		end
		if e.giveItem then
			local alias = cfg.ItemAliases[e.giveItem]
			local id = if alias == nil then e.giveItem else alias
			if id then
				table.insert(out, { kind = "give", item = id, count = 1 })
			end
		end
		if e.openDocument then
			table.insert(out, { kind = "doc", quest = quest, doc = e.openDocument })
		end
		if e.reward then
			giveReward(reg, st, e.reward, raceId, out)
		end
		if e.play then
			local pq = type(e.play) == "table" and e.play.quest or quest
			local pn = type(e.play) == "table" and e.play.node or e.play
			table.insert(out, { kind = "play", quest = pq, node = pn })
		end
		if e.swear then
			M.swear(reg, st, e.swear, raceId, os.time(), out)
		end
		if e.toast then
			table.insert(out, { kind = "toast", text = e.toast })
		end
	end
end

-- Fires every one-time rule whose condition holds; repeats while rules keep changing the state (capped).
function M.runRules(reg: any, st: State, raceId: string?, out: Out)
	local prefix = reg.config.Quest.RuleFlagPrefix
	for _ = 1, 8 do
		local fired = false
		local ctx = M.context(reg, st, raceId)
		for _, rule in ipairs(reg.rules) do
			local flag = prefix .. rule.id
			if not st.f[flag] and Conditions.eval(rule.when, ctx) then
				M.setFlag(reg, st, flag)
				M.applyEffects(reg, st, rule.effects, rule.quest or "", raceId, out)
				fired = true
				ctx = M.context(reg, st, raceId)
			end
		end
		if not fired then
			return
		end
	end
end

-- Starts a new character's story (the Carriage).
function M.begin(reg: any, st: State, out: Out)
	for _, s in ipairs(reg.config.Quest.Start) do
		if not st.q[s.quest] then
			M.setStage(reg, st, s.quest, s.stage, false, out)
			if s.play then
				table.insert(out, { kind = "play", quest = s.quest, node = s.play })
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Talking
---------------------------------------------------------------------------------------------------------------------
-- Which node a world spawn opens with for this character: (quest, node) or nil.
function M.greetingFor(reg: any, st: State, raceId: string?, spawnId: string): (string?, string?)
	local spawn = reg.spawns[spawnId]
	if not spawn then
		return nil, nil
	end
	local ctx = M.context(reg, st, raceId)
	local list = reg.greetings[spawnId]
	if list then
		for _, g in ipairs(list) do
			if Conditions.eval(g.when, ctx) then
				return g.quest, g.node
			end
		end
		if list.fallback == false then
			return nil, nil
		end
	end
	if spawn.quest and spawn.greeting then
		return spawn.quest, spawn.greeting
	end
	return nil, nil
end

export type View = {
	who: string, role: string, self: boolean, text: string,
	replies: { { text: string, tag: string? } },
	map: { number },     -- shown reply i -> index in node.replies
	continue: boolean,   -- one "Continue" (node.next) or "Leave" choice when there are no replies
	last: boolean,       -- no replies and no next: the talk ends after this
}

-- Who speaks a node: the NPC's name and role (quest-specific entry first).
local function speaker(reg: any, quest: string, id: string): (string, string)
	local q = reg.quests[quest]
	if q then
		for _, n in ipairs(q.npcs) do
			if n.id == id then
				return n.name, n.role
			end
		end
	end
	local e = reg.npcs[id]
	if e then
		return e.def.name, e.def.role
	end
	return id, ""
end

function M.view(reg: any, st: State, raceId: string?, quest: string, nodeId: string): View?
	local q = reg.quests[quest]
	local node = q and q.dialogue[nodeId]
	if not node then
		return nil
	end
	local ctx = M.context(reg, st, raceId)
	local text = node.text
	for _, v in ipairs(node.variants or {}) do
		if Conditions.eval(v.when, ctx) then
			text = v.text
			break
		end
	end
	local isSelf = node.speaker == "self"
	local who, role = "", ""
	if not isSelf then
		who, role = speaker(reg, quest, node.speaker)
	end
	local replies, map = {}, {}
	for i, r in ipairs(node.replies or {}) do
		if #replies < reg.config.Talk.MaxReplies and Conditions.eval(r.when, ctx) then
			table.insert(replies, { text = r.text, tag = r.tag })
			table.insert(map, i)
		end
	end
	return {
		who = who, role = role, self = isSelf, text = text, replies = replies, map = map,
		continue = #replies == 0, last = #replies == 0 and node.next == nil,
	}
end

-- Shows a node: applies its own effects (once per showing), then builds the view.
function M.enter(reg: any, st: State, raceId: string?, quest: string, nodeId: string, out: Out): View?
	local q = reg.quests[quest]
	local node = q and q.dialogue[nodeId]
	if not node then
		return nil
	end
	M.applyEffects(reg, st, node.effects, quest, raceId, out)
	return M.view(reg, st, raceId, quest, nodeId)
end

-- The player picks shown reply `pick` (1-based) of the view, or 0 for Continue. Returns the next node id (nil = the
-- talk ends) after applying the reply's effects.
function M.choose(reg: any, st: State, raceId: string?, quest: string, nodeId: string, view: View, pick: number, out: Out): string?
	local node = reg.quests[quest].dialogue[nodeId]
	if pick == 0 then
		return node.next
	end
	local idx = view.map[pick]
	local r = idx and node.replies[idx]
	if not r then
		return nil
	end
	M.applyEffects(reg, st, r.effects, quest, raceId, out)
	return r.go
end

---------------------------------------------------------------------------------------------------------------------
-- What the client is told (the journal, and what to hide)
---------------------------------------------------------------------------------------------------------------------
-- A stage's title and objective, as they read in this state of the map and of the character.
function M.stageText(reg: any, st: State, raceId: string?, stage: any): (string, string)
	if stage.variants then
		local ctx = M.context(reg, st, raceId)
		for _, v in ipairs(stage.variants) do
			if Conditions.eval(v.when, ctx) then
				return v.title or stage.title, v.objective or stage.objective
			end
		end
	end
	return stage.title, stage.objective
end

function M.journal(reg: any, st: State, raceId: string?): any
	local quests = {}
	for _, qid in ipairs(reg.questOrder) do
		local q = reg.quests[qid]
		local s = st.q[qid]
		if s then
			local idx = reg.order[qid][s.s]
			local stage = q.stages[idx]
			local log = {}
			for i = 1, idx - 1 do
				table.insert(log, (M.stageText(reg, st, raceId, q.stages[i])))
			end
			local heading, objective = M.stageText(reg, st, raceId, stage)
			table.insert(quests, {
				id = qid, title = q.title, region = q.region, done = s.d == true,
				stage = stage.id, heading = heading, objective = objective, log = log,
			})
		end
	end
	local standing = {}
	local showAt = reg.config.Rep.ShowHiddenAt
	for _, fid in ipairs(reg.factionOrder) do
		local f = reg.factions[fid]
		local pts = M.points(reg, st, fid, raceId)
		local start = startPoints(reg, fid, raceId)
		if not f.hidden or math.abs(pts - start) >= showAt then
			local t = M.tierOfPoints(reg, pts)
			local ladder = reg.tiers[f.tiers] or {}
			local th = reg.config.Rep.Thresholds
			local lo = th[t] == -math.huge and reg.config.Rep.Min or th[t]
			local hi = th[t + 1] or reg.config.Rep.Max
			table.insert(standing, {
				id = fid, name = f.name, bloc = f.bloc, tier = t, tierName = ladder[t] or "",
				progress = math.clamp((pts - lo) / math.max(1, hi - lo), 0, 1),
				sworn = st.sw[f.bloc] ~= nil and st.sw[f.bloc].f == fid,
				canSwear = t >= reg.config.Rep.SwearTier,
			})
		end
	end
	local blocs = {}
	for _, bid in ipairs(reg.blocOrder) do
		table.insert(blocs, { id = bid, name = reg.blocs[bid].name })
	end
	return { quests = quests, standing = standing, blocs = blocs }
end

-- Ids of the map gates that stand open for this character.
function M.gates(reg: any, st: State, raceId: string?): { string }
	local ctx = M.context(reg, st, raceId)
	local out = {}
	for id, when in pairs(reg.gates) do
		if Conditions.eval(when, ctx) then
			table.insert(out, id)
		end
	end
	return out
end

export type BarkLine = { text: string, time: string?, weather: string?, by: { string }?, never: { string }? }

-- The walk-past lines this character may hear now, by place, and a key that changes when the set does. Story
-- conditions are settled here, so the client never learns of a line, flag or stage before its time.
function M.barks(reg: any, st: State, raceId: string?): ({ [string]: { BarkLine } }, string)
	local ctx = M.context(reg, st, raceId)
	local places, parts = {}, {}
	for place, list in pairs(reg.barks) do
		local lines = {}
		for i, b in ipairs(list) do
			if Conditions.eval(b.when, ctx) then
				table.insert(lines, { text = b.text, time = b.when and b.when.time, weather = b.when and b.when.weather, by = b.by, never = b.never })
				table.insert(parts, place .. i)
			end
		end
		places[place] = lines
	end
	table.sort(parts)
	return places, table.concat(parts, ",")
end

-- World spawns and objects this character must not see (onlyWhen / when / once fail).
function M.hidden(reg: any, st: State, raceId: string?): { string }
	local ctx = M.context(reg, st, raceId)
	local out = {}
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		if s.onlyWhen and not Conditions.eval(s.onlyWhen, ctx) then
			table.insert(out, id)
		end
	end
	for _, e in ipairs(reg.extras) do
		if e.onlyWhen and not Conditions.eval(e.onlyWhen, ctx) then
			table.insert(out, e.id)
		end
	end
	for _, e in ipairs(reg.scenery) do
		if Conditions.eval(e.goneWhen, ctx) then
			table.insert(out, e.id)
		end
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		if (o.when and not Conditions.eval(o.when, ctx)) or (o.once and st.f["used_" .. id]) then
			table.insert(out, id)
		end
	end
	return out
end

return M
