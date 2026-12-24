--!strict
-- Purpose: checks lore conditions (quest stages, flags, people, standing) against one character's lore state.
-- Dependencies: none at run time; the caller passes a context (state, people, stage order, standing tier).
-- Public API: LoreConditions.eval(cond, ctx) -> boolean; LoreConditions.stageIndex(ctx, quest, stage) -> number?;
--   LoreConditions.peopleOf(raceId) -> lore people name. Used by the server (truth) and the client (barks only).

local M = {}

export type QuestState = { s: string, d: boolean? }
export type State = { q: { [string]: QuestState }, f: { [string]: boolean }, r: { [string]: number }? }
export type Context = {
	state: State,
	people: string?,                                   -- lore people name of the character (Human, SwampbornElf ...)
	order: { [string]: { [string]: number } },         -- quest id -> stage id -> index
	tier: ((faction: string) -> number)?,              -- standing tier 1..6 of a faction
	marked: { [string]: boolean }?,                    -- place ids the map marks itself (what the world holds by now)
}

-- RaceData ids that the lore spells differently
local LORE_PEOPLE: { [string]: string } = { WoodElf = "SwampbornElf" }

function M.peopleOf(raceId: string?): string?
	if raceId == nil then
		return nil
	end
	return LORE_PEOPLE[raceId] or raceId
end

function M.stageIndex(ctx: Context, quest: string, stage: string): number?
	local order = ctx.order[quest]
	return order and order[stage]
end

-- index of the character's current stage in a quest, or nil when it has not started
local function current(ctx: Context, quest: string): number?
	local q = ctx.state.q[quest]
	if not q then
		return nil
	end
	return M.stageIndex(ctx, quest, q.s)
end

local function stageCheck(ctx: Context, spec: any, kind: string): boolean
	if type(spec) ~= "table" or type(spec.quest) ~= "string" or type(spec.stage) ~= "string" then
		return false
	end
	local want = M.stageIndex(ctx, spec.quest, spec.stage)
	if want == nil then
		return false
	end
	local now = current(ctx, spec.quest)
	if kind == "is" then
		return now == want
	elseif kind == "atLeast" then
		return now ~= nil and now >= want
	end
	return now == nil or now < want -- "before"
end

function M.eval(cond: any, ctx: Context): boolean
	if cond == nil then
		return true
	end
	if type(cond) ~= "table" then
		return false
	end
	local flags = ctx.state.f
	if cond.flag ~= nil and not flags[cond.flag] then
		return false
	end
	if cond.notFlag ~= nil and flags[cond.notFlag] then
		return false
	end
	if cond.flags then
		for _, f in ipairs(cond.flags) do
			if not flags[f] then
				return false
			end
		end
	end
	if cond.anyFlag then
		local found = false
		for _, f in ipairs(cond.anyFlag) do
			if flags[f] then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	if cond.stageIs ~= nil and not stageCheck(ctx, cond.stageIs, "is") then
		return false
	end
	if cond.stageAtLeast ~= nil and not stageCheck(ctx, cond.stageAtLeast, "atLeast") then
		return false
	end
	if cond.stageBefore ~= nil and not stageCheck(ctx, cond.stageBefore, "before") then
		return false
	end
	-- a place id the map has a marker for, so text and routes change over together with the map
	if cond.marked ~= nil and not (ctx.marked and ctx.marked[cond.marked]) then
		return false
	end
	if cond.notMarked ~= nil and ctx.marked and ctx.marked[cond.notMarked] then
		return false
	end
	if cond.questDone ~= nil then
		local q = ctx.state.q[cond.questDone]
		if not (q and q.d) then
			return false
		end
	end
	if cond.people ~= nil then
		local found = false
		for _, p in ipairs(cond.people) do
			if p == ctx.people then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	if cond.repAtLeast ~= nil then
		local spec = cond.repAtLeast
		if not (ctx.tier and type(spec) == "table" and ctx.tier(spec.faction) >= (spec.tier or 99)) then
			return false
		end
	end
	if cond.any ~= nil then
		local found = false
		for _, sub in ipairs(cond.any) do
			if M.eval(sub, ctx) then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	return true
end

return M
