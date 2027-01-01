--!strict
-- Purpose: one character's fighting build and one player's jobs as saved data, and every rule that changes them: levels, growth by use, points, locks, hands of cards, abilities, respec, moving old saves over.
-- Dependencies: ProgressionRules (and its config and decks). Pure data in, pure data out: no players, no instances, so it runs in the offline tests. Only the server calls the functions that change something.
-- Public API: new, clean, account, cleanAccount, migrate, who, gain, use, allocate, lock, deal, keep, freeze, burn, mark, pick, dealAbilities, keepAbility, equip, chooseJobPerk, hasJobPerk, daily, refund, refundPrice, passed.

local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local C = R.C
local COOK = require(script.Parent:WaitForChild("CookConfig")) :: any

export type Hand = { cards: { string }, picked: boolean? }
export type Build = {
	v: number, xp: number, free: number, held: number,
	stats: { [string]: number }, part: { [string]: number }, use: { [string]: number }, locks: { [string]: boolean },
	perks: { string }, hand: Hand?, hands: number, frozen: string?, marked: string?, markAge: number,
	burned: { string }, picks: number, passed: { [string]: boolean }, fresh: { any },
	abilities: { string }, abilityHand: Hand?, abilityHands: number, slots: { string },
	flower: string?, flowerDay: number?, truceDay: number?, meals: { any }?, -- the flower of Hothouse and the day it was last picked; the day of the last fire of truce
	oldFriend: string?, theft: boolean?, -- what two cards keep: the weapon chosen (Old Friend), already used (The Kindest Theft)
	prey: { [string]: number }, -- animals skinned, by kind (Know Your Prey)
}
export type Account = { v: number, xp: { [string]: number }, perks: { [string]: { [string]: number } }, daily: { [string]: number }, echoes: number, lost: { [string]: boolean } }

local B = { Version = 1, AccountVersion = 1 }

---------------------------------------------------------------------------
-- New, and cleaned from a save (a save is never trusted to be whole)
---------------------------------------------------------------------------
local function num(v: any, default: number?, least: number?): number
	local n = tonumber(v)
	if not n or n ~= n or n == math.huge or n == -math.huge then return default or 0 end
	return math.max(least or 0, n)
end
local function tab(v: any): any return type(v) == "table" and v or {} end

function B.new(): Build
	local b: any = {
		v = B.Version, xp = 0, free = C.Rating.StartPoints, held = 0, stats = {}, part = {}, use = {}, locks = {},
		perks = {}, hands = 0, markAge = 0, burned = {}, picks = 0, passed = {}, fresh = {},
		abilities = {}, abilityHands = 0, slots = {}, prey = {},
	}
	for _, id in ipairs(C.Stats.Order) do b.stats[id] = 0 end
	for i = 1, #C.Abilities.Slots do b.slots[i] = "" end
	return b
end

local function ids(list: any, deck: any, most: number?): { string }
	local out, seen = {}, {}
	for _, id in ipairs(tab(list)) do
		if type(id) == "string" and deck.ById[id] and not seen[id] and #out < (most or 1000) then
			seen[id] = true
			table.insert(out, id)
		end
	end
	return out
end
local function hand(raw: any, deck: any): Hand?
	if type(raw) ~= "table" then return nil end
	local cards = ids(raw.cards, deck, 5)
	if #cards == 0 then return nil end
	return { cards = cards }
end

function B.clean(raw: any): Build
	local b: any = B.new()
	raw = tab(raw)
	b.xp, b.free, b.held = num(raw.xp), math.floor(num(raw.free)), num(raw.held)
	for _, id in ipairs(C.Stats.Order) do
		b.stats[id] = math.min(C.Stats.Devoted, math.floor(num(tab(raw.stats)[id])))
		local part, used = num(tab(raw.part)[id]), num(tab(raw.use)[id])
		b.part[id], b.use[id] = part > 0 and part or nil, used > 0 and used or nil
		b.locks[id] = tab(raw.locks)[id] == true or nil
	end
	b.perks = ids(raw.perks, R.Perks)
	b.burned = ids(raw.burned, R.Perks)
	b.hands, b.picks, b.markAge = num(raw.hands), num(raw.picks), num(raw.markAge)
	b.hand = hand(raw.hand, R.Perks)
	b.frozen = R.Perks.ById[raw.frozen] and raw.frozen or nil
	b.marked = R.Perks.ById[raw.marked] and raw.marked or nil
	for key, on in pairs(tab(raw.passed)) do if on == true and type(key) == "string" then b.passed[key] = true end end
	for _, f in ipairs(tab(raw.fresh)) do
		if type(f) == "table" and type(f[1]) == "string" and tonumber(f[2]) then table.insert(b.fresh, { f[1], tonumber(f[2]) }) end
	end
	for kind, n in pairs(tab(raw.prey)) do if type(kind) == "string" and #kind <= 40 then b.prey[kind] = math.clamp(math.floor(num(n)), 0, C.Perks.PreyMost) end end
	b.oldFriend = type(raw.oldFriend) == "string" and #raw.oldFriend <= 40 and raw.oldFriend or nil
	b.theft = raw.theft == true or nil
	b.flower = type(raw.flower) == "string" and #raw.flower <= 40 and raw.flower or nil
	b.meals = COOK.clean(raw.meals)
	b.flowerDay, b.truceDay = tonumber(raw.flowerDay), tonumber(raw.truceDay)
	b.abilities = ids(raw.abilities, R.Abilities)
	b.abilityHands, b.abilityHand = num(raw.abilityHands), hand(raw.abilityHand, R.Abilities)
	for i = 1, #C.Abilities.Slots do
		local id = tab(raw.slots)[i]
		b.slots[i] = type(id) == "string" and table.find(b.abilities, id) and id or ""
	end
	return b
end

function B.account(): Account
	local xp = {}
	for _, j in ipairs(R.Jobs.List) do xp[j.id] = 0 end
	return { v = B.AccountVersion, xp = xp, perks = {}, daily = {}, echoes = 0, lost = {} }
end
function B.cleanAccount(raw: any): Account
	local a = B.account()
	raw = tab(raw)
	for _, j in ipairs(R.Jobs.List) do
		a.xp[j.id] = num(tab(raw.xp)[j.id])
		for _, p in ipairs(j.perks) do
			local key = tostring(p[1])
			local pick = tab(tab(raw.perks)[j.id])[key]
			if pick == 1 or pick == 2 then
				a.perks[j.id] = a.perks[j.id] or {}
				a.perks[j.id][key] = pick
			end
			for i = 2, 3 do
				local day = num(tab(raw.daily)[p[i][1]])
				if day > 0 then a.daily[p[i][1]] = day end
			end
		end
	end
	a.echoes = math.min(C.Rating.Echo.Most, math.floor(num(raw.echoes)))
	for key, on in pairs(tab(raw.lost)) do if on == true and type(key) == "string" then a.lost[key] = true end end
	return a
end

---------------------------------------------------------------------------
-- Old saves. Version 1 kept XP per skill in every slot: jobs in craft.xp and skills.xp, fighting in skills.xp.
-- Jobs: the best of all slots becomes the player's own. Fighting: old levels (1 to 99) become points in the stat
-- they stand for, and the rating is the one that many points belong to. Nobody loses a point until the last rating.
---------------------------------------------------------------------------
local OLD = { Strength = "Strength", Dexterity = "Dexterity", Magic = "Attunement", Light = "Light", Medium = "Medium", Heavy = "Heavy" }

-- raw: the whole save as it lies on disk. levelOf(skill, xp): the old curve. Returns the account; builds[slot] for slots without one.
function B.migrate(raw: any, levelOf: (string, number) -> number): (Account, { [number]: Build })
	raw = tab(raw)
	local acc = B.cleanAccount(raw.account)
	local builds = {}
	for slot, c in pairs(tab(raw.slots)) do
		if type(c) == "table" and type(slot) == "number" then
			local fight, craft = tab(tab(c.skills).xp), tab(tab(c.craft).xp)
			if type(raw.account) ~= "table" then
				for _, j in ipairs(R.Jobs.List) do
					acc.xp[j.id] = math.max(acc.xp[j.id], num(fight[j.id]), num(craft[j.id]))
				end
			end
			if type(c.build) ~= "table" then
				local b = B.new()
				local want: { [string]: number } = {}
				for old, id in pairs(OLD) do want[id] = math.min(C.Stats.Cap, levelOf(old, num(fight[old])) - 1) end
				want.Vigor = math.min(C.Stats.Cap, math.floor(num(tab(c.attributes).Vigor)))
				-- more points than the last rating has: everything shrinks alike
				local most, scale = R.pointsAt(C.Rating.Max), 1
				while true do
					for id, v in pairs(want) do b.stats[id] = math.floor(v * scale) end
					if R.spent(b.stats) <= most then break end
					scale -= 0.01
				end
				local spent = R.spent(b.stats)
				local cr = 1
				while R.pointsAt(cr) < spent do cr += 1 end
				b.xp = R.xpForRating(cr)
				b.free = R.pointsAt(cr) - spent
				builds[slot] = b
			end
		end
	end
	return acc, builds
end

---------------------------------------------------------------------------
-- Looking at a build
---------------------------------------------------------------------------
function B.who(b: Build, jobs: { [string]: number }): any
	return { rating = R.ratingForXP(b.xp), stats = b.stats, jobs = jobs, perks = b.perks }
end

-- notes which marks (25, 50, 75 ...) are passed; new ones put their cards in the coming hands.
-- quiet: a new or moved character starts with what it has, without a queue of old marks.
function B.passed(b: Build, jobs: { [string]: number }, quiet: boolean?)
	local function look(name: string, value: number, marks: { number })
		for _, at in ipairs(marks) do
			local key = name .. at
			if value >= at and not b.passed[key] then
				b.passed[key] = true
				if not quiet then table.insert(b.fresh, 1, { name, at }) end
			end
		end
	end
	for _, id in ipairs(C.Stats.Order) do look(id, b.stats[id], C.Stats.Marks) end
	for id in pairs(C.Jobs.Live) do look(id, jobs[id] or 1, C.Perks.JobMarks) end
	while #b.fresh > 12 do table.remove(b.fresh) end
end

---------------------------------------------------------------------------
-- Growing by fighting
---------------------------------------------------------------------------
function B.use(b: Build, stat: string, weight: number)
	if weight > 0 and weight == weight and b.stats[stat] then b.use[stat] = (b.use[stat] or 0) + weight end
end

local function room(b: Build, id: string): boolean
	-- fighting never devotes you by itself: past 100 is a point you place
	return b.stats[id] < (R.devoted(b.stats) == id and C.Stats.Devoted or C.Stats.Cap)
end

-- gives points to what was fought with, each stat its share; fractions wait in b.part for the next level
local function grow(b: Build, points: number)
	local total, uses = 0, b.use
	for id, w in pairs(uses) do if not b.locks[id] and room(b, id) then total += w end end
	b.use = {}
	points += b.held
	b.held = 0
	if total <= 0 then
		b.held = math.min(C.Rating.HeldMost, points)
		return
	end
	local open: { string } = {}
	for id in pairs(uses) do if not b.locks[id] and room(b, id) then table.insert(open, id) end end
	for _, id in ipairs(open) do
		local part = (b.part[id] or 0) + points * uses[id] / total
		while room(b, id) and part + 1e-6 >= R.stepCost(b.stats[id] + 1) do
			b.stats[id] += 1
			part -= R.stepCost(b.stats[id])
		end
		if not room(b, id) then -- full: what is left over waits
			b.held = math.min(C.Rating.HeldMost, b.held + math.max(0, part))
			part = 0
		end
		b.part[id] = part > 1e-6 and part or nil
	end
end

-- XP from an enemy of the world. Returns how many ratings were gained.
function B.gain(b: Build, amount: number, account: Account?): number
	if not (amount > 0 and amount == amount and amount < math.huge) then return 0 end
	local before = R.ratingForXP(b.xp)
	local echo = account and account.echoes or 0
	b.xp = math.min(b.xp + amount * (1 + C.Rating.Echo.Bonus * math.min(echo, C.Rating.Echo.Most)), R.xpForRating(C.Rating.Max))
	local after = R.ratingForXP(b.xp)
	if after > before then
		b.free += C.Rating.FreePoints * (after - before)
		grow(b, C.Rating.UsePoints * (after - before))
	end
	return after - before
end

---------------------------------------------------------------------------
-- Points you place, locks, respec
---------------------------------------------------------------------------
-- wanted: { [stat] = points of value }. All of it or nothing.
function B.allocate(b: Build, wanted: any): (boolean, string?)
	if type(wanted) ~= "table" then return false, nil end
	local stats, cost, any = table.clone(b.stats), 0, false
	for id, n in pairs(wanted) do
		if type(id) ~= "string" or not stats[id] or type(n) ~= "number" or n ~= math.floor(n) or n < 0 or n > C.Stats.Devoted then return false, nil end
		if n > 0 then
			any = true
			cost += R.spentOn(stats[id] + n) - R.spentOn(stats[id])
			stats[id] += n
		end
	end
	if not any then return false, nil end
	if cost > b.free then return false, "You have " .. b.free .. " to place." end
	local over = 0
	for _, id in ipairs(C.Stats.Order) do
		if stats[id] > C.Stats.Devoted then return false, "That is as far as it goes." end
		if stats[id] > C.Stats.Cap then over += 1 end
	end
	if over > 1 then return false, "Only one stat can go past " .. C.Stats.Cap .. "." end
	b.stats = stats
	b.free -= cost
	return true, nil
end

function B.lock(b: Build, stat: any, on: any): boolean
	if type(stat) ~= "string" or not b.stats[stat] then return false end
	b.locks[stat] = on == true or nil
	return true
end

function B.refundPrice(cr: number): number
	return C.Respec.GoldBase + C.Respec.GoldPerRating * cr
end
-- takes up to ten points out of a stat and gives them back to place. Returns how many came back.
function B.refund(b: Build, stat: any): number
	if type(stat) ~= "string" or not b.stats[stat] then return 0 end
	local back = 0
	while b.stats[stat] > 0 and back + R.stepCost(b.stats[stat]) <= C.Respec.Points do
		back += R.stepCost(b.stats[stat])
		b.stats[stat] -= 1
	end
	b.free += back
	if back > 0 then b.oldFriend = nil end -- it may be chosen again
	return back
end

---------------------------------------------------------------------------
-- Hands of cards. rng() gives 0 to 1. A hand is saved as dealt, so leaving and coming back never deals another.
---------------------------------------------------------------------------
type Rng = () -> number

local function takeWeighted(pool: { any }, weight: (any) -> number, rng: Rng): any
	local total = 0
	for _, c in ipairs(pool) do total += weight(c) end
	if total <= 0 then return nil end
	local at = rng() * total
	for i, c in ipairs(pool) do
		at -= weight(c)
		if at <= 0 or i == #pool then return table.remove(pool, i) end
	end
	return nil
end
local function takeId(pool: { any }, id: string): any
	for i, c in ipairs(pool) do if c.id == id then return table.remove(pool, i) end end
	return nil
end

-- every card this character could be dealt now
function B.pool(b: Build, jobs: { [string]: number }): { any }
	local who = B.who(b, jobs)
	local legends = 0
	for _, id in ipairs(b.perks) do if R.Perks.ById[id].rarity == "Legendary" then legends += 1 end end
	local out = {}
	for _, c in ipairs(R.Perks.List) do
		if R.inDeck(c) and not table.find(b.perks, c.id) and not table.find(b.burned, c.id)
			and not (c.rarity == "Legendary" and legends >= C.Perks.Legendaries) and not R.asleep(c, who) then
			table.insert(out, c)
		end
	end
	return out
end

function B.owed(b: Build): number
	return math.max(0, R.handsDue(R.ratingForXP(b.xp)) - b.hands)
end
function B.abilityOwed(b: Build): number
	return math.max(0, R.abilityHandsDue(R.ratingForXP(b.xp)) - b.abilityHands)
end

-- deals the next perk hand when one is owed and none is waiting. True when there is a hand.
function B.deal(b: Build, jobs: { [string]: number }, rng: Rng): boolean
	if b.hand then return true end
	if B.owed(b) == 0 then return false end
	local size, pool, cards = R.handSize(b.stats), B.pool(b, jobs), {}
	local function add(c: any) if c then table.insert(cards, c.id) end end
	if b.frozen then
		add(takeId(pool, b.frozen))
		b.frozen = nil
	end
	if b.marked then
		if table.find(b.perks, b.marked) or table.find(b.burned, b.marked) then
			b.marked = nil
		elseif table.find(cards, b.marked) then
			b.markAge = 0
		else
			local card = R.Perks.ById[b.marked]
			if table.find(pool, card) then
				b.markAge += 1
				if #cards < size and rng() * (C.Perks.MarkWithin - b.markAge + 1) <= 1 then
					add(takeId(pool, b.marked))
					b.markAge = 0
				end
			end
		end
	end
	-- what a stat or a job just opened: each mark brings one of its cards
	local later = {}
	for _, f in ipairs(b.fresh) do
		local new = {}
		for _, c in ipairs(pool) do
			for _, a in ipairs(c.asks) do
				if a[1] == f[1] and a[2] == f[2] then table.insert(new, c) break end
			end
		end
		if #new > 0 then
			if #cards < size then
				add(takeId(pool, new[math.min(#new, 1 + math.floor(rng() * #new))].id))
			else
				table.insert(later, f)
			end
		end
	end
	b.fresh = later
	while #cards < size and #pool > 0 do
		add(takeWeighted(pool, function(c) return C.Perks.Weight[c.rarity] or 1 end, rng))
	end
	if #cards == 0 then return false end -- nothing qualifies yet: the hand waits
	b.hand = { cards = cards }
	return true
end

local function inHand(h: Hand?, id: any): number?
	return h and type(id) == "string" and table.find(h.cards, id) or nil
end

local function take(b: Build, id: string)
	table.insert(b.perks, id)
	if b.marked == id then b.marked, b.markAge = nil, 0 end
	if b.frozen == id then b.frozen = nil end
	b.hand = nil
	b.hands += 1
end

function B.keep(b: Build, id: any): boolean
	if not inHand(b.hand, id) then return false end
	take(b, id)
	return true
end

function B.freeze(b: Build, id: any): (boolean, string?)
	if R.ratingForXP(b.xp) < C.Perks.FreezeFrom then return false, "Freezing opens at Combat Rating " .. C.Perks.FreezeFrom .. "." end
	if not inHand(b.hand, id) then return false, nil end
	b.frozen = b.frozen ~= id and id or nil
	return true, nil
end

function B.burnsLeft(b: Build): number
	return math.max(0, R.burns(R.ratingForXP(b.xp), b.stats) - #b.burned)
end
function B.burn(b: Build, id: any): (boolean, string?)
	local cr = R.ratingForXP(b.xp)
	if cr < C.Perks.BurnFrom then return false, "Burning opens at Combat Rating " .. C.Perks.BurnFrom .. "." end
	if B.burnsLeft(b) == 0 then return false, "You have no burns left." end
	local at = inHand(b.hand, id)
	if not at or not b.hand then return false, nil end
	if #b.hand.cards <= 1 then return false, "Keep this one. It is the last of the hand." end
	table.remove(b.hand.cards, at)
	table.insert(b.burned, id)
	if b.frozen == id then b.frozen = nil end
	if b.marked == id then b.marked = nil end
	return true, nil
end

function B.mark(b: Build, id: any): boolean
	if id == nil or id == b.marked then
		b.marked, b.markAge = nil, 0
		return true
	end
	local card = type(id) == "string" and R.Perks.ById[id]
	if not card or not R.inDeck(card) or table.find(b.perks, id) or table.find(b.burned, id) then return false end
	b.marked, b.markAge = id, 0
	return true
end

function B.picksLeft(b: Build): number
	return math.max(0, R.picks(R.ratingForXP(b.xp)) - b.picks)
end
-- answers a waiting hand with any card you qualify for
function B.pick(b: Build, id: any, jobs: { [string]: number }): (boolean, string?)
	if B.picksLeft(b) == 0 then return false, nil end
	if not b.hand then return false, "It takes the place of a hand. Wait for the next one." end
	for _, c in ipairs(B.pool(b, jobs)) do
		if c.id == id then
			b.picks += 1
			take(b, id)
			return true, nil
		end
	end
	return false, "You don't meet what it asks for yet."
end

---------------------------------------------------------------------------
-- Abilities
---------------------------------------------------------------------------
local function schools(b: Build): ({ [string]: boolean }, number, boolean)
	local own, n, godless = {}, 0, false
	for _, id in ipairs(b.abilities) do
		local a = R.Abilities.ById[id]
		if a.group == "Godless" then godless = true end
		if C.Abilities.Schools[a.group] and not C.Abilities.Open[id] and not own[a.group] then
			own[a.group] = true
			n += 1
		end
	end
	return own, n, godless
end

function B.abilityPool(b: Build, jobs: { [string]: number }): { any }
	local who = B.who(b, jobs)
	local own, n, godless = schools(b)
	local first = b.abilityHands == 0
	local anyMagic = false
	for _, id in ipairs(b.abilities) do if R.Abilities.ById[id].magic then anyMagic = true end end
	local out = {}
	for _, a in ipairs(R.Abilities.List) do
		local ok = not table.find(b.abilities, a.id)
		if ok then
			ok = R.meets(who, a.asks)
			if not ok and first then
				ok = true
				for _, q in ipairs(a.asks) do if q[2] > C.Abilities.FirstAsks then ok = false end end
			end
		end
		if ok and a.magic and godless then ok = false end
		if ok and a.group == "Godless" and anyMagic then ok = false end
		if ok and C.Abilities.Schools[a.group] and not C.Abilities.Open[a.id] and not own[a.group] then
			ok = n == 0 or (n == 1 and (b.stats.Attunement or 0) >= C.Abilities.SecondSchool)
		end
		if ok then table.insert(out, a) end
	end
	return out
end

function B.dealAbilities(b: Build, jobs: { [string]: number }, rng: Rng): boolean
	if b.abilityHand then return true end
	if B.abilityOwed(b) == 0 then return false end
	local pool, cards = B.abilityPool(b, jobs), {}
	-- one is always of your highest stat
	local best, most = nil, 0
	for _, id in ipairs(C.Stats.Order) do if b.stats[id] > most then best, most = id, b.stats[id] end end
	if best then
		local own = {}
		for _, a in ipairs(pool) do
			for _, q in ipairs(a.asks) do if q[1] == best and q[2] > 0 then table.insert(own, a) break end end
		end
		if #own > 0 then
			local a = own[math.min(#own, 1 + math.floor(rng() * #own))]
			table.insert(cards, takeId(pool, a.id).id)
		end
	end
	while #cards < C.Abilities.Hand and #pool > 0 do
		table.insert(cards, takeWeighted(pool, function() return 1 end, rng).id)
	end
	if #cards == 0 then return false end
	b.abilityHand = { cards = cards }
	return true
end

function B.keepAbility(b: Build, id: any): boolean
	if not inHand(b.abilityHand, id) then return false end
	table.insert(b.abilities, id)
	b.abilityHand = nil
	b.abilityHands += 1
	local kind = R.Abilities.ById[id].kind
	for i, now in ipairs(b.slots) do
		if now == "" and R.fits(i, kind) then
			B.equip(b, i, id)
			break
		end
	end
	return true
end

-- puts an ability in a slot; what was there goes to the place it came from when it fits. id "" empties the slot.
function B.equip(b: Build, slot: any, id: any): (boolean, string?)
	if type(slot) ~= "number" or not b.slots[slot] or type(id) ~= "string" then return false, nil end
	if id == "" then
		b.slots[slot] = ""
		return true, nil
	end
	local a = R.Abilities.ById[id]
	if not a or not table.find(b.abilities, id) or not R.fits(slot, a.kind) then return false, nil end
	local from, other = table.find(b.slots, id), b.slots[slot]
	if a.kind == "U" then
		for i, x in ipairs(b.slots) do
			if i ~= slot and x ~= id and x ~= "" and R.Abilities.ById[x].kind == "U" then return false, "You can carry one special at a time." end
		end
	end
	if from then
		b.slots[from] = other ~= "" and R.fits(from, R.Abilities.ById[other].kind) and other or ""
	end
	b.slots[slot] = id
	return true, nil
end

---------------------------------------------------------------------------
-- Jobs
---------------------------------------------------------------------------
-- a job's level picks one of two perks, for good and for every character
function B.chooseJobPerk(acc: Account, jobs: { [string]: number }, job: any, level: any, pick: any): boolean
	local def = type(job) == "string" and R.Jobs.ById[job]
	if not def or not C.Jobs.Live[job] or (pick ~= 1 and pick ~= 2) then return false end
	for _, p in ipairs(def.perks) do
		if p[1] == level then
			local key = tostring(level)
			local own = acc.perks[job] or {}
			if (jobs[job] or 1) < level or own[key] then return false end
			own[key] = pick
			acc.perks[job] = own
			return true
		end
	end
	return false
end

-- where each job perk stands: { job, level as text, 1 or 2 }
local perkAt: { [string]: { any } } = {}
for _, j in ipairs(R.Jobs.List) do
	for _, p in ipairs(j.perks) do
		for i = 1, 2 do perkAt[p[1 + i][1]] = { j.id, tostring(p[1]), i } end
	end
end
function B.hasJobPerk(acc: Account, name: string): boolean
	local at = perkAt[name]
	local own = at and acc.perks[at[1]]
	return own ~= nil and own[at[2]] == at[3]
end
-- perks that work once a day: still unused today? spend: use it now
function B.daily(acc: Account, name: string, seconds: number, spend: boolean?): boolean
	if not B.hasJobPerk(acc, name) then return false end
	local today = math.floor(seconds / C.Jobs.Day)
	if acc.daily[name] == today then return false end
	if spend then acc.daily[name] = today end
	return true
end

-- a character lost for good leaves an Echo when it had come far enough. id: that character, so it counts once.
function B.lose(acc: Account, b: Build, id: string): boolean
	if acc.echoes >= C.Rating.Echo.Most or acc.lost[id] or R.ratingForXP(b.xp) < C.Rating.Echo.From then return false end
	acc.lost[id] = true
	acc.echoes = math.min(C.Rating.Echo.Most, acc.echoes + 1)
	return true
end

return B
