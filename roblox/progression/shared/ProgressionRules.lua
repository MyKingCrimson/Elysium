--!strict
-- Purpose: the arithmetic of progression, the same on the server (which decides) and the client (which previews): levels, costs, stat effects, what a card asks for.
-- Dependencies: ProgressionConfig, PerkDeck, AbilityDeck, JobPerks beside it.
-- Public API: ratingForXP, xpForRating, stepCost, spent, handsDue, abilityHandsDue, handSize, burns, picks, bonuses, effects, damage, meets, asleep, abilityLevel, opens, stat.

local Folder = script.Parent
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local Perks = require(Folder:WaitForChild("PerkDeck")) :: any
local Abilities = require(Folder:WaitForChild("AbilityDeck")) :: any
local Jobs = require(Folder:WaitForChild("JobPerks")) :: any

export type Stats = { [string]: number }
export type Who = { rating: number, stats: Stats, jobs: Stats, perks: { string } }

local R = { C = C, Perks = Perks, Abilities = Abilities, Jobs = Jobs }

local isStat: { [string]: boolean } = {}
for _, id in ipairs(C.Stats.Order) do isStat[id] = true end

-- the stat a name stands for ("Magic" is Attunement), or nil
function R.stat(name: any): string?
	if type(name) ~= "string" then return nil end
	local id = C.Stats.Alias[name] or name
	return isStat[id] and id or nil
end

---------------------------------------------------------------------------
-- Combat Rating
---------------------------------------------------------------------------
local XP = { 0 }
do
	local H, P = C.Rating.Hours, C.Rating.XPPerHour
	local function hours(cr: number): number return H.Linear * (cr - 1) + H.Square * (cr - 1) ^ 2 end
	for cr = 1, C.Rating.Max - 1 do
		local rate = math.min(P.Max, P.Base + P.PerLevel * cr)
		XP[cr + 1] = XP[cr] + math.floor((hours(cr + 1) - hours(cr)) * rate + 0.5)
	end
end

function R.xpForRating(cr: number): number
	return XP[math.clamp(math.floor(cr), 1, C.Rating.Max)]
end

function R.ratingForXP(xp: number): number
	local lo, hi = 1, C.Rating.Max
	while lo < hi do
		local mid = math.ceil((lo + hi) / 2)
		if XP[mid] <= xp then lo = mid else hi = mid - 1 end
	end
	return lo
end

---------------------------------------------------------------------------
-- Points
---------------------------------------------------------------------------
-- what the step from value - 1 to value costs
function R.stepCost(value: number): number
	return value > C.Stats.Cap and 3 or value > C.Stats.Soft and 2 or 1
end
function R.spentOn(value: number): number
	local S = C.Stats
	return math.min(value, S.Soft) + 2 * math.clamp(value - S.Soft, 0, S.Cap - S.Soft) + 3 * math.max(0, value - S.Cap)
end
function R.spent(stats: Stats): number
	local n = 0
	for _, id in ipairs(C.Stats.Order) do n += R.spentOn(stats[id] or 0) end
	return n
end
function R.pointsAt(cr: number): number
	return C.Rating.StartPoints + (C.Rating.FreePoints + C.Rating.UsePoints) * (cr - 1)
end
-- the one stat past 100, or nil
function R.devoted(stats: Stats): string?
	for _, id in ipairs(C.Stats.Order) do
		if (stats[id] or 0) > C.Stats.Cap then return id end
	end
	return nil
end
-- how high this stat may go now
function R.capOf(stats: Stats, id: string): number
	local d = R.devoted(stats)
	return (d == nil or d == id) and C.Stats.Devoted or C.Stats.Cap
end

---------------------------------------------------------------------------
-- Hands
---------------------------------------------------------------------------
function R.handsDue(cr: number): number
	local P = C.Perks
	return math.min(cr, P.Until) // P.Every + math.max(0, cr - P.Until) // P.Then
end
function R.abilityHandsDue(cr: number): number
	local A = C.Abilities
	return (cr >= A.First and 1 or 0) + math.min(cr, A.Last) // A.Every
end
function R.handSize(stats: Stats): number
	local w, P = stats.Willpower or 0, C.Perks
	return P.Hand + (w >= P.FourthAt and 1 or 0) + (w >= P.FifthAt and 1 or 0)
end
function R.burns(cr: number, stats: Stats): number
	local P = C.Perks
	if cr < P.BurnFrom then return 0 end
	return P.Burns + ((stats.Willpower or 0) >= P.FifthAt and P.MoreBurns or 0)
end
function R.picks(cr: number): number
	local n = 0
	for _, at in ipairs(C.Perks.Pick) do if cr >= at then n += 1 end end
	return n
end

---------------------------------------------------------------------------
-- What a card or an ability asks for
---------------------------------------------------------------------------
local ANY = { ["any job"] = 1, ["any two jobs"] = 2, ["any eight jobs"] = 8 }

-- one line of a requirement: does it hold, and how far off is it?
function R.ask(who: Who, name: string, value: number): (boolean, number)
	local after = string.match(name, "^after (.+)$")
	if after then
		local held = table.find(who.perks, after) ~= nil
		return held, held and 0 or 1
	end
	local have: number
	if name == "CR" then
		have = who.rating
	elseif isStat[name] then
		have = who.stats[name] or 0
		if value == 0 then return have == 0, have end -- the Godless: none at all
	elseif ANY[name] then
		local best: { number } = {}
		for id in pairs(C.Jobs.Live) do table.insert(best, who.jobs[id] or 1) end
		table.sort(best, function(a, b) return a > b end)
		have = best[ANY[name]] or 0
	else
		have = who.jobs[name] or 1
	end
	return have >= value, math.max(0, value - have)
end

function R.meets(who: Who, asks: { any }): (boolean, number)
	local ok, off = true, 0
	for _, a in ipairs(asks) do
		local good, by = R.ask(who, a[1], a[2])
		ok = ok and good
		off += by
	end
	return ok, off
end

-- cards of jobs that are not in the game yet stay out of the deck
function R.inDeck(card: any): boolean
	for _, a in ipairs(card.asks) do
		if Jobs.ById[a[1]] and not C.Jobs.Live[a[1]] then return false end
		local after = string.match(a[1], "^after (.+)$")
		if after and not R.inDeck(Perks.ById[after]) then return false end
		if ANY[a[1]] then
			local live = 0
			for _ in pairs(C.Jobs.Live) do live += 1 end
			if live < ANY[a[1]] then return false end
		end
	end
	return true
end

-- a devoted character's other strong cards
function R.closed(card: any, stats: Stats): boolean
	local d = R.devoted(stats)
	if not d then return false end
	local strong = false
	for _, a in ipairs(card.asks) do
		if a[1] == d then return false end
		if isStat[a[1]] and a[2] > C.Stats.DevotionLimit then strong = true end
	end
	return strong
end
function R.asleep(card: any, who: Who): boolean
	return R.closed(card, who.stats) or not R.meets(who, card.asks)
end

local function askText(a: any): string
	local after = string.match(a[1], "^after (.+)$")
	if after then return "After " .. Perks.ById[after].name end
	if a[1] == "CR" then return "Combat Rating " .. a[2] end
	if a[2] == 0 then return "No " .. a[1] end
	return string.upper(string.sub(a[1], 1, 1)) .. string.sub(a[1], 2) .. " " .. a[2]
end
function R.askText(asks: { any }): string
	local out = {}
	for i, a in ipairs(asks) do out[i] = askText(a) end
	return table.concat(out, ", ")
end

---------------------------------------------------------------------------
-- What stats and cards do
---------------------------------------------------------------------------
-- the cards that are awake, as a set
function R.awake(who: Who): { [string]: boolean }
	local out = {}
	for _, id in ipairs(who.perks) do
		local card = Perks.ById[id]
		if card and not R.asleep(card, who) then out[id] = true end
	end
	return out
end

-- the small bonuses of the cards that are awake, each kind capped
function R.bonuses(who: Who): { [string]: number }
	local out: { [string]: number } = {}
	for _, id in ipairs(who.perks) do
		local card = Perks.ById[id]
		if card and not R.asleep(card, who) then
			for _, b in ipairs(card.bonus :: { any }) do out[b[1]] = (out[b[1]] or 0) + b[2] end
		end
	end
	for kind, v in pairs(out) do
		out[kind] = math.min(v, (C.Perks.Point[kind] or 1) * C.Perks.PointsMost)
	end
	return out
end

-- a stat's worth: past 100 each point counts half, so 150 is a quarter more
local function worth(v: number?): number
	local n = v or 0
	return math.min(n, C.Stats.Cap) + math.max(0, n - C.Stats.Cap) / 2
end
R.worth = worth

export type Effects = {
	Health: number, Stamina: number, Mana: number, ManaReturn: number, StaminaReturn: number, Poise: number, Carry: number,
	CarryFlat: number, Run: number, Resist: number, Healing: number, SpellEffect: number,
}
function R.effects(stats: Stats, bonus: { [string]: number }): Effects
	local P, B = C.Stats.Per, C.Stats.Base
	return {
		Health = math.floor(B.Health * (1 + P.Health * worth(stats.Vigor) / 100) + (bonus.Health or 0) + 0.5),
		Stamina = math.floor(B.Stamina * (1 + P.Stamina * worth(stats.Endurance) / 100) + (bonus.Stamina or 0) + 0.5),
		Mana = math.floor(B.Mana * (1 + P.Mana * worth(stats.Intelligence) / 100) + (bonus.Mana or 0) + 0.5),
		ManaReturn = 1 + (P.ManaReturn * worth(stats.Intelligence) + (bonus.ManaReturn or 0)) / 100,
		StaminaReturn = 1 + (bonus.StaminaReturn or 0) / 100,
		Poise = bonus.Poise or 0,
		Carry = 1 + P.Carry * worth(stats.Strength) / 100,
		CarryFlat = bonus.Carry or 0,
		Run = 1 + P.Run * worth(stats.Dexterity) / 100,
		Resist = math.min(0.75, (P.Resist * worth(stats.Willpower) + (bonus.Resist or 0)) / 100),
		Healing = 1 + (bonus.Healing or 0) / 100,
		SpellEffect = 1 + P.SpellEffect * worth(stats.Attunement) / 100,
	}
end

-- damage multiplier of a blow. class: a weapon class, "Fists" or "Spell"; magic: share of a weapon that hits as magic (0 to 1)
function R.damage(stats: Stats, bonus: { [string]: number }, class: string, magic: number?, pvp: boolean?): number
	local P = C.Stats.Per
	local pct: number
	if class == "Spell" then
		pct = P.Spell * worth(stats.Attunement) + (bonus.Spell or 0)
	else
		if class == "Fists" then
			pct = P.FistStrength * worth(stats.Strength) + P.FistDexterity * worth(stats.Dexterity)
		else
			pct = P.Class * worth(stats[class]) + (bonus[class] or 0)
			for id, per in pairs((C.Stats.Support[class] or {}) :: Stats) do pct += per * worth(stats[id]) end
		end
		local m = math.clamp(magic or 0, 0, 1)
		pct = pct * (1 - m) + P.SpellMetal * worth(stats.Attunement) * m
	end
	return 1 + pct / 100 * (pvp and C.Stats.PvPDamage or 1)
end

-- the lines under a stat: { {name, value text} }
function R.lines(id: string, value: number): { { string } }
	local P, w = C.Stats.Per, worth(value)
	local function pct(per: number): string return "+" .. math.floor(per * w + 0.5) .. "%" end
	if id == "Light" or id == "Medium" or id == "Heavy" then return { { id .. " weapon damage", pct(P.Class) } } end
	if id == "Ranged" then return { { "Bow damage", pct(P.Class) } } end
	if id == "Strength" then return { { "Heavy weapon damage", pct(P.Main) }, { "Medium weapon damage", pct(P.Half) }, { "Carry weight", pct(P.Carry) } } end
	if id == "Dexterity" then return { { "Light weapon damage", pct(P.Main) }, { "Medium weapon damage", pct(P.Half) } } end
	if id == "Endurance" then return { { "Stamina", pct(P.Stamina) } } end
	if id == "Vigor" then return { { "Health", pct(P.Health) } } end
	if id == "Attunement" then return { { "Spell damage", pct(P.Spell) }, { "Heals and shields", pct(P.SpellEffect) } } end
	if id == "Intelligence" then return { { "Mana", pct(P.Mana) }, { "Mana return", pct(P.ManaReturn) } } end
	return {}
end

---------------------------------------------------------------------------
-- Abilities
---------------------------------------------------------------------------
-- the requirement an ability grows with: its highest stat
local function mainAsk(a: any): (string?, number)
	local id, v = nil, 0
	for _, q in ipairs(a.asks) do
		if isStat[q[1]] and q[2] > v then id, v = q[1], q[2] end
	end
	return id, v
end
-- level now, and what the next level asks for (nil at the last)
function R.abilityLevel(a: any, stats: Stats): (number, string?, number?)
	local A = C.Abilities
	local id, from = mainAsk(a)
	if not id then return 1, nil, nil end
	local lvl = math.clamp(1 + ((stats[id] or 0) - from) // A.LevelEvery, 1, A.Levels)
	local at = from + A.LevelEvery * lvl
	if lvl >= A.Levels or at > C.Stats.Devoted then return lvl, nil, nil end
	return lvl, id, at
end
function R.fits(slot: number, kind: string): boolean
	local s = C.Abilities.Slots[slot]
	return s ~= nil and string.find(s, kind, 1, true) ~= nil
end

---------------------------------------------------------------------------
-- The next thing a stat opens: { at, cards, abilities, names }
---------------------------------------------------------------------------
local openCache: { [string]: { any } } = {}
function R.opens(id: string): { any }
	local hit = openCache[id]
	if hit then return hit end
	local at: { [number]: any } = {}
	local function add(list: { any }, field: string)
		for _, c in ipairs(list) do
			for _, a in ipairs(c.asks) do
				if a[1] == id and a[2] > 0 and (field == "abilities" or R.inDeck(c)) then
					local row = at[a[2]] or { at = a[2], cards = 0, abilities = 0, names = {} }
					at[a[2]] = row
					row[field] += 1
					if #row.names < 4 then table.insert(row.names, c.name) end
				end
			end
		end
	end
	add(Perks.List, "cards")
	add(Abilities.List, "abilities")
	local out: { any } = {}
	for _, row in pairs(at) do table.insert(out, row) end
	table.sort(out, function(a, b) return a.at < b.at end)
	openCache[id] = out
	return out
end

return R
