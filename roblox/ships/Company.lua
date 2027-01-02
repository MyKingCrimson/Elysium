--!strict
-- Purpose: the rules of a ship's company: hands, officers and their stories, stores, dread, repairs, upgrades and parts. Pure, no instances.
-- Dependencies: CompanyData, ShipConfig.
-- Public: Company.clean(saved), .stats(c), .crew(c), .band(c), .quote(c, what, args, harbour) -> cost?, why, .apply(c, what, args, harbour), .tick(c, place, dt), .struck(c, share), .spend(c, weapon),
--   .dock(c, harbour), .see(c, place), .petition(c, now), .mendCost(c, share, sails, mast), .chapter(c, id, place), .sunk(c), .learn(fittings, items), .part(id), .load(c), .upgradeCost(c, key), .deed(c, work, by) -> step?, .earned(c, work), .workCost(c, work).
--
-- One table per character, saved as it is: numbers and short ids only. Money and items never change in here:
-- `quote` says what a thing costs, CompanyService takes it from the player, then `apply` does it. No step can half happen.

local Data = require("./CompanyData")
local ShipConfig = require("./ShipConfig")

local R = Data.Rules
local clamp, max, min, floor, ceil = math.clamp, math.max, math.min, math.floor, math.ceil

export type Stats = { [string]: number }
export type Cost = { gold: number, items: { [string]: number } }
export type Hulk = { lv: { [string]: number }, fit: { [string]: string }, hp: number, sl: number, down: boolean, gift: Stats, work: { [string]: number } }
export type Officer = { ch: number, path: string?, since: number }
export type Place = { deep: number, shore: number, night: boolean, harbour: string?, pier: string?, beast: boolean }
export type C = {
	v: number, ship: string?, ships: { [string]: Hulk }, hands: number, offs: { [string]: Officer }, gone: { [string]: boolean }, past: { [string]: Officer },
	hold: { [string]: number }, dread: number, lamp: boolean, lost: number, sound: number, seen: { [string]: boolean },
	eat: number, burn: number, hurt: number, prayed: number, soft: number, steady: boolean, away: number,
	deeds: { [string]: number }, -- what the captain has done at sea, for the small works; kept from ship to ship
}

local Company = {}
local VERSION = 1

---------------------------------------------------------------------- saved state

local function num(v: any, lo: number, hi: number, d: number): number
	return type(v) == "number" and v == v and clamp(v, lo, hi) or d
end

function Company.new(): C
	return {
		v = VERSION, ship = nil, ships = {}, hands = 0, offs = {}, gone = {}, past = {}, hold = { stores = 0, oil = 0, timber = 0, canvas = 0 },
		dread = 0, lamp = false, lost = 0, sound = 0, seen = {}, eat = 0, burn = 0, hurt = 0, prayed = 0, soft = 1, steady = true, away = 0, deeds = {},
	}
end

-- Whatever a save brings back becomes a whole, valid company. Unknown ids are dropped, never an error.
function Company.clean(raw: any): C
	local c = Company.new()
	if type(raw) ~= "table" then
		return c
	end
	for id, s in type(raw.ships) == "table" and raw.ships or {} do
		if ShipConfig.Hulls[id] and type(s) == "table" then
			local h: Hulk = { lv = {}, fit = {}, hp = num(s.hp, 0, 1, 1), sl = num(s.sl, 0, 1, 1), down = s.down == true, gift = {}, work = {} }
			for key, up in ShipConfig.Upgrades :: any do
				h.lv[key] = floor(num(type(s.lv) == "table" and s.lv[key], 0, up.levels, 0))
			end
			for slot, part in type(s.fit) == "table" and s.fit or {} do
				if type(part) == "string" and table.find(ShipConfig.Slots, slot) then
					h.fit[slot] = part -- parts of other systems may not be loaded yet, so the id is kept as it is
				end
			end
			for stat, by in type(s.gift) == "table" and s.gift or {} do
				if type(by) == "number" then
					h.gift[stat] = clamp(by, 0.5, 1.5)
				end
			end
			for work in Data.Works do
				local step = floor(num(type(s.work) == "table" and s.work[work], 0, 3, 0))
				h.work[work] = step > 0 and step or nil
			end
			c.ships[id] = h
		end
	end
	c.ship = type(raw.ship) == "string" and c.ships[raw.ship] and raw.ship or next(c.ships)
	for _, field in { "offs", "past" } do
		for id, o in type(raw[field]) == "table" and raw[field] or {} do
			if Data.Officers[id] and type(o) == "table" then
				(c :: any)[field][id] = { ch = floor(num(o.ch, 0, #Data.Officers[id].chapters, 0)), path = (o.path == "a" or o.path == "b") and o.path or nil, since = num(o.since, 0, 1e6, 0) }
			end
		end
	end
	for id in type(raw.gone) == "table" and raw.gone or {} do
		if Data.Officers[id] then
			c.gone[id] = true
		end
	end
	for id in c.hold do
		c.hold[id] = floor(num(type(raw.hold) == "table" and raw.hold[id], 0, 999, 0))
	end
	for name, on in type(raw.seen) == "table" and raw.seen or {} do
		if type(name) == "string" and #name < 40 and on then
			c.seen[name] = true
		end
	end
	for work, w in Data.Works do
		local n = num(type(raw.deeds) == "table" and raw.deeds[work], 0, w.need[3], 0)
		c.deeds[work] = n > 0 and n or nil
	end
	c.dread, c.lamp = num(raw.dread, 0, 100, 0), raw.lamp == true
	c.lost, c.sound = floor(num(raw.lost, 0, 999, 0)), floor(num(raw.sound, 0, 1e6, 0))
	c.eat, c.burn, c.hurt = num(raw.eat, 0, 1, 0), num(raw.burn, 0, 1, 0), num(raw.hurt, 0, 1, 0)
	c.prayed, c.soft, c.steady, c.away = num(raw.prayed, 0, 1e12, 0), num(raw.soft, 0.3, 1, 1), raw.steady ~= false, num(raw.away, 0, 1e6, 0)
	c.hands = floor(num(raw.hands, 0, Company.quarters(c), 0))
	return c
end

function Company.hulk(c: C): Hulk?
	return c.ship and c.ships[c.ship] or nil
end

function Company.quarters(c: C): number
	return c.ship and Data.Ships[c.ship].hands or 0
end

function Company.room(c: C): number
	return c.ship and Data.Ships[c.ship].hold or 0
end

function Company.load(c: C): number
	local n = 0
	for _, k in c.hold do
		n += k
	end
	return n
end

---------------------------------------------------------------------- parts and officers

local foreign: { [string]: any } = {}

-- The great parts of the leviathans: { [itemId] = { slot, stats, from } } and their names from ItemData.
function Company.learn(fittings: any, items: any)
	for id, f in fittings or {} do
		local def = items and items[id] or {}
		foreign[id] = { name = def.name or id, slot = f.slot, stats = f.stats, note = f.note, desc = def.desc or "", great = true, from = f.from, yard = "sirens_end" }
	end
end

function Company.part(id: string?): any
	return id and ((Data.Parts :: any)[id] or foreign[id]) or nil
end

function Company.greatParts(): { [string]: any }
	return foreign
end

function Company.officerAt(c: C, post: string): string?
	for id in c.offs do
		if Data.Officers[id].post == post then
			return id
		end
	end
	return nil
end

local function officerStats(c: C, id: string): Stats
	local def, o = Data.Officers[id], c.offs[id]
	return o.path and (def.paths :: any)[o.path].stats or def.stats
end
Company.officerStats = officerStats

local function fold(into: Stats, by: Stats?)
	for stat, k in by or {} do
		into[stat] = (into[stat] or 1) * k
	end
end

-- Everything that is bolted on, built in or signed on, as multipliers: ShipConfig.Stats and CompanyData.CompanyStats together.
-- The ids of the parts on the ship, for those who draw it.
function Company.fitted(c: C): { string }
	local out = {}
	local h = Company.hulk(c)
	for _, slot in ShipConfig.Slots do
		if h and h.fit[slot] then
			table.insert(out, h.fit[slot])
		end
	end
	for _, work in h and Data.WorkOrder or {} do
		if (h :: Hulk).work[work] then
			table.insert(out, "Work_" .. work .. (h :: Hulk).work[work])
		end
	end
	return out
end

function Company.stats(c: C): Stats
	local out: Stats = {}
	local h = Company.hulk(c)
	if h then
		for key, up in ShipConfig.Upgrades :: any do
			local lv = h.lv[key] or 0
			if lv > 0 then
				out[up.field] = (out[up.field] or 1) * (1 + up.per * lv)
			end
		end
		for _, id in h.fit do
			local p = Company.part(id)
			fold(out, p and p.stats)
		end
		fold(out, h.gift)
		for work, step in h.work do
			local w = Data.Works[work]
			out[w.stat] = (out[w.stat] or 1) * (1 + w.per * step)
		end
	end
	for id in c.offs do
		fold(out, officerStats(c, id))
	end
	return out
end

-- What the state of the crew does to the ship just now. Changes at sea, so it stands apart from stats().
function Company.crew(c: C, out: Stats?): Stats
	local o: Stats = out or {}
	local quarters = max(1, Company.quarters(c))
	local short = clamp(1 - c.hands / quarters / R.HalfCrew, 0, 1) -- 0 with half her hands or more, 1 with nobody
	local band = Data.Bands[Company.band(c)]
	local full = Company.room(c) > 0 and Company.load(c) / Company.room(c) or 0
	local slow = (1 - (1 - R.HalfSpeed) * short)
	o.speed = slow * (1 - R.LoadSlow * full)
	o.accel = slow
	o.short, o.reloadBand = slow, band.reload -- the parts of it that a player at a post makes good (Muster.effects)
	o.turn = band.turn
	o.reload = (1 + R.HalfReload * short) * band.reload
	o.brace = band.brace
	o.load = full -- not a multiplier: 0 to 1, how full the hold is
	return o
end

function Company.band(c: C): number
	local at = 1
	for i, b in Data.Bands do
		if c.dread >= b.from then
			at = i
		end
	end
	return at
end

---------------------------------------------------------------------- what things cost

local function cost(gold: number, items: { [string]: number }?): Cost
	return { gold = max(0, ceil(gold)), items = items and table.clone(items) or {} }
end

function Company.upgradeCost(c: C, key: string): (Cost?, string?)
	local h, up = Company.hulk(c), (ShipConfig.Upgrades :: any)[key]
	if not h or not up then
		return nil, "You have no ship."
	end
	local lv = (h.lv[key] or 0) + 1
	if lv > up.levels then
		return nil, "There is nothing left to improve."
	end
	local tier = ShipConfig.hull(c.ship :: string).tier
	local items = {}
	for _, id in up.parts do
		items[id] = R.UpgradeParts * lv
	end
	if lv == up.levels then
		items[up.last] = 1
	end
	return cost(R.UpgradeGold * tier * lv, items), nil
end

function Company.earned(c: C, work: string): number
	local step = 0
	for i, need in Data.Works[work].need do
		step = (c.deeds[work] or 0) >= need and i or step
	end
	return step
end

-- One more deed of a kind. Returns the step it earned just now, or nil.
function Company.deed(c: C, work: string, by: number): number?
	local w, was = Data.Works[work], Company.earned(c, work)
	c.deeds[work] = min((c.deeds[work] or 0) + by, w.need[3])
	local now = Company.earned(c, work)
	return now > was and now or nil
end

-- The next step of a small work: its price, and why it cannot be had yet.
function Company.workCost(c: C, work: string): (Cost?, string?)
	local h, w = Company.hulk(c), Data.Works[work]
	if not h or not w then
		return nil, "You have no ship."
	end
	local step = (h.work[work] or 0) + 1
	if step > 3 then
		return nil, "Done, and done well."
	end
	local tier = ShipConfig.hull(c.ship :: string).tier
	return cost(R.WorkGold * tier * step, { [w.takes] = R.WorkParts * step }), step > Company.earned(c, work) and "Not earned yet." or nil
end

-- harbour nil: at a landing without a yard
function Company.yardRepair(c: C, harbour: string?): number
	local h = Company.hulk(c)
	if not h then
		return 0
	end
	local hull = ShipConfig.hull(c.ship :: string)
	return ceil(((1 - h.hp) * hull.hullHealth + (1 - h.sl) * hull.sailHealth * 0.5) * R.YardGold * (harbour and Data.Harbours[harbour] or Data.Landing).repair)
end

-- Is the next chapter of an officer's story open here? Returns whether, what is missing, and the chapter.
function Company.chapter(c: C, id: string, place: Place?): (boolean, string?, any)
	local def, o = Data.Officers[id], c.offs[id]
	if not def or not o then
		return false, "Not aboard.", nil
	end
	local ch = def.chapters[o.ch + 1]
	if not ch then
		return false, nil, nil
	end
	local n = ch.need
	if n.soundings and c.sound - o.since < n.soundings then
		return false, ch.asks, ch
	elseif n.harbour and (not place or place.harbour ~= n.harbour) then
		return false, ch.asks, ch
	elseif n.deep and (not place or place.deep < 0.5) then
		return false, ch.asks, ch
	end
	return true, nil, ch
end

type Deal = { quote: (C, any, string?, Place?) -> (Cost?, string?), apply: (C, any, string?) -> string? }
local Deals: { [string]: Deal } = {}

local function harbourOf(id: string?): any
	return id and Data.Harbours[id] or nil
end
-- a yard, or what a landing without one can do: a skiff, a laid-up ship, raising and repairs
local function yardOf(id: string?, place: Place?): any
	return harbourOf(id) or place and place.pier and Data.Landing or nil
end

Deals.buyShip = {
	quote = function(c: C, a: any, at: string?, place: Place?): (Cost?, string?)
		local h = yardOf(at, place)
		if not h or not table.find(h.hulls, a.id) then
			return nil, "She is not built here."
		elseif c.ships[a.id] then
			return nil, "You own one already."
		end
		local s = Data.Ships[a.id]
		return cost(s.gold, s.items), nil
	end,
	apply = function(c: C, a: any): string?
		local lv = {}
		for key in ShipConfig.Upgrades :: any do
			lv[key] = 0
		end
		c.ships[a.id] = { lv = lv, fit = {}, hp = 1, sl = 1, down = false, gift = {}, work = {} }
		c.ship = c.ship or a.id
		return ShipConfig.hull(a.id).name .. " is yours."
	end,
}

Deals.pickShip = {
	quote = function(c: C, a: any, at: string?, place: Place?): (Cost?, string?)
		if not yardOf(at, place) or not c.ships[a.id] or c.ship == a.id then
			return nil, "Not that one."
		elseif Company.load(c) > Data.Ships[a.id].hold then
			return nil, "Her hold is too small for what you carry."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		c.ship = a.id
		c.hands = min(c.hands, Company.quarters(c)) -- the rest stay ashore, paid
		return nil
	end,
}

Deals.raise = {
	quote = function(c: C, _a: any, at: string?, place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not yardOf(at, place) or not h or not h.down then
			return nil, "She is afloat."
		end
		return cost(Data.Ships[c.ship :: string].gold * R.Raise), nil
	end,
	apply = function(c: C, _a: any): string?
		local h = Company.hulk(c) :: Hulk
		h.down, h.hp, h.sl = false, 0.6, 0.6
		return "She is afloat again, and she remembers it."
	end,
}

Deals.repair = {
	quote = function(c: C, _a: any, at: string?, place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not yardOf(at, place) or not h then
			return nil, "No yard here."
		elseif h.down then
			return nil, "She lies on the bottom. Raise her first."
		elseif h.hp >= 1 and h.sl >= 1 then
			return nil, "She is whole."
		end
		return cost(Company.yardRepair(c, at)), nil
	end,
	apply = function(c: C, _a: any): string?
		local h = Company.hulk(c) :: Hulk
		h.hp, h.sl = 1, 1
		return "She is whole again."
	end,
}

Deals.upgrade = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h, up = harbourOf(at), (ShipConfig.Upgrades :: any)[a.key]
		local price, why = Company.upgradeCost(c, a.key)
		if not price or not h or not up then
			return nil, why or "No yard here."
		end
		local lv = (Company.hulk(c) :: Hulk).lv[a.key] + 1
		if lv == up.levels and not h.bone then
			return nil, "Only the bone-shipwrights of Siren's End work leviathan bone."
		elseif lv > h.levels then
			return nil, "Beyond this yard. Try a bigger one."
		end
		return price, nil
	end,
	apply = function(c: C, a: any): string?
		local h = Company.hulk(c) :: Hulk
		h.lv[a.key] += 1
		return nil
	end,
}

-- a.id: an item the player carries. The old part goes back into the pack (the service does that from what quote returned).
Deals.work = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		local price, why = Company.workCost(c, type(a.id) == "string" and a.id or "")
		if why or not price then
			return nil, why
		elseif not harbourOf(at) then
			return nil, "Earned. Any yard can do it."
		elseif h and h.down then
			return nil, "She lies on the bottom."
		end
		return price, nil
	end,
	apply = function(c: C, a: any): string?
		local h = Company.hulk(c) :: Hulk
		h.work[a.id] = (h.work[a.id] or 0) + 1
		return Data.Works[a.id].name .. ": done."
	end,
}

Deals.fit = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h, p = Company.hulk(c), Company.part(a.id)
		if not harbourOf(at) or not h or not p then
			return nil, "No yard here."
		elseif p.great and not Data.Harbours[at :: string].bone then
			return nil, "Only the bone-shipwrights of Siren's End fit such a part."
		elseif h.fit[p.slot] == a.id then
			return nil, "She carries it already."
		end
		return cost(0, { [a.id] = 1 }), nil
	end,
	apply = function(c: C, a: any): string?
		local h, p = Company.hulk(c) :: Hulk, Company.part(a.id)
		local old = h.fit[p.slot]
		h.fit[p.slot] = a.id
		return old and "give:" .. old or nil
	end,
}

Deals.unfit = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not harbourOf(at) or not h or not h.fit[a.slot] then
			return nil, "Nothing is fitted there."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		local h = Company.hulk(c) :: Hulk
		local old = h.fit[a.slot]
		h.fit[a.slot] = nil
		return "give:" .. old
	end,
}

Deals.buyPart = {
	quote = function(_c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local p = (Data.Parts :: any)[a.id]
		if not p or not harbourOf(at) or p.yard ~= at then
			return nil, "Not made here."
		end
		return cost(p.cost.gold, p.cost.items), nil
	end,
	apply = function(_c: C, a: any): string?
		return "give:" .. a.id
	end,
}

local function count(n: any): number?
	return type(n) == "number" and n == floor(n) and n >= 1 and n <= 99 and n or nil
end

Deals.buy = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h, n = harbourOf(at), count(a.n)
		if not h or not n or not Data.Goods[a.id] or not c.ship then
			return nil, "Not sold here."
		elseif Company.load(c) + n > Company.room(c) then
			return nil, "The hold is full."
		end
		return cost(h.prices[a.id] * n), nil
	end,
	apply = function(c: C, a: any): string?
		c.hold[a.id] += a.n
		return nil
	end,
}

-- from the pack into the hold: whale oil fills several flasks
Deals.stow = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local g = Data.Goods[a.id]
		if not harbourOf(at) or not g or not g.item or not c.ship then
			return nil, "That does not go into the hold."
		elseif Company.load(c) + g.per > Company.room(c) then
			return nil, "The hold is full."
		end
		return cost(0, { [g.item] = 1 }), nil
	end,
	apply = function(c: C, a: any): string?
		c.hold[a.id] += Data.Goods[a.id].per
		return nil
	end,
}

-- over the side, to make room; works at sea as well
Deals.drop = {
	quote = function(c: C, a: any, _at: string?, _place: Place?): (Cost?, string?)
		if not Data.Goods[a.id] or c.hold[a.id] < (count(a.n) or 1e9) then
			return nil, "You have none."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		c.hold[a.id] -= a.n
		return nil
	end,
}

Deals.hands = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h, n = harbourOf(at), count(a.n)
		if not h or not n or not c.ship then
			return nil, "Nobody signs on here."
		elseif c.hands + n > Company.quarters(c) then
			return nil, "There are no more berths."
		end
		return cost(h.hand * n), nil
	end,
	apply = function(c: C, a: any): string?
		c.hands += a.n
		return nil
	end,
}

Deals.hire = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local def = Data.Officers[a.id]
		if not def or def.harbour ~= at then
			return nil, "Not here."
		elseif c.gone[a.id] or c.offs[a.id] then
			return nil, "Already spoken for."
		elseif not c.ship then
			return nil, "\"Officer of what?\""
		elseif Company.officerAt(c, def.post) then
			return nil, "That post is taken."
		end
		local n = 0
		for _ in c.offs do
			n += 1
		end
		if n >= Data.Ships[c.ship].posts then
			return nil, "No cabin left on this ship."
		end
		return cost(def.fee), nil
	end,
	apply = function(c: C, a: any): string?
		c.offs[a.id] = c.past[a.id] or { ch = 0, path = nil, since = c.sound }
		c.past[a.id] = nil
		return Data.Officers[a.id].name .. " comes aboard."
	end,
}

-- An officer put ashore waits where you met. The story keeps its place; only the fee is asked again.
Deals.dismiss = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		if not harbourOf(at) or not c.offs[a.id] then
			return nil, "Not here."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		c.past[a.id] = c.offs[a.id]
		c.offs[a.id] = nil
		return nil
	end,
}

Deals.story = {
	quote = function(c: C, a: any, _at: string?, place: Place?): (Cost?, string?)
		local open, why, ch = Company.chapter(c, a.id, place)
		if not open then
			return nil, why or "Nothing more to tell."
		end
		return cost(ch.need.gold or 0, ch.need.items), nil
	end,
	apply = function(c: C, a: any): string?
		local o = c.offs[a.id]
		o.ch += 1
		o.since = c.sound
		return nil
	end,
}

Deals.choose = {
	quote = function(c: C, a: any, _at: string?, _place: Place?): (Cost?, string?)
		local o = c.offs[a.id]
		if not o or o.path or o.ch < #Data.Officers[a.id].chapters or (a.path ~= "a" and a.path ~= "b") then
			return nil, "Not yet."
		end
		return cost(0), nil
	end,
	apply = function(c: C, a: any): string?
		local path = (Data.Officers[a.id].paths :: any)[a.path]
		c.offs[a.id].path = a.path
		if path.leaves then
			c.offs[a.id] = nil
			c.gone[a.id] = true
			local h = Company.hulk(c)
			if h then
				fold(h.gift, path.keeps)
			end
		end
		return nil
	end,
}

Deals.funeral = {
	quote = function(c: C, _a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = harbourOf(at)
		if not h or not h.funeral then
			return nil, "Nobody here would raise their voice."
		elseif c.lost < 1 then
			return nil, "Nobody to mourn."
		end
		return cost(R.FuneralGold * c.lost), nil
	end,
	apply = function(c: C, _a: any): string?
		c.lost, c.dread, c.soft = 0, 0, min(c.soft, R.FuneralDread)
		return "Their names are read until dark. The whole pier answers."
	end,
}

Deals.lamp = {
	quote = function(c: C, _a: any, _at: string?, _place: Place?): (Cost?, string?)
		if not c.lamp and c.hold.oil < 1 then
			return nil, "There is no oil for it."
		end
		return cost(0), nil
	end,
	apply = function(c: C, _a: any): string?
		c.lamp = not c.lamp
		return nil
	end,
}

-- harbour: the id of the pier the captain stands at, or nil at sea. Only story, choose, lamp and drop work out there.
function Company.quote(c: C, what: string, args: any, harbour: string?, place: Place?): (Cost?, string?)
	local d = Deals[what]
	if not d or type(args) ~= "table" then
		return nil, "Not possible."
	end
	return d.quote(c, args, harbour, place)
end

-- Only after quote said yes and the price was paid. Returns a line to show, or "give:<itemId>".
function Company.apply(c: C, what: string, args: any, harbour: string?): string?
	return Deals[what].apply(c, args, harbour)
end

---------------------------------------------------------------------- at sea

-- How fast dread moves here, per minute, and why (for the screen: the one strongest reason).
function Company.dreadRate(c: C, at: Place, stats: Stats): (number, string)
	if at.harbour then
		return R.Harbour, "In harbour"
	end
	local up, why = 0, ""
	if at.shore < R.Shelf and not at.beast then
		up = R.Coast
		why = "Land in sight"
	else
		local dark = R.Deep * at.deep + (at.night and R.Night or 0)
		local lit = c.lamp and c.hold.oil > 0
		up = dark * (lit and R.Lit or 1)
		why = at.night and (lit and "Night, by lantern" or "Night, and no light") or at.deep > 0.3 and "Deep water" or "Open sea"
	end
	if at.beast then
		up += R.Beast
		why = "Something is beside the ship"
	end
	if c.hold.stores < 1 and c.hands > 0 then
		up = max(up, 0) + R.Hungry
		why = at.beast and why or "The stores are gone"
	end
	if c.hands < Company.quarters(c) * R.HalfCrew and up > 0 then
		up += R.Short
	end
	return up > 0 and up * (stats.dread or 1) * c.soft or up, why
end

-- Moves dread and says what follows from it: { kind, ... } records in `out`.
function Company.addDread(c: C, by: number, out: { any })
	local was = Company.band(c)
	c.dread = clamp(c.dread + by, 0, R.Break)
	local now = Company.band(c)
	if now > was then
		table.insert(out, { kind = "band", band = now })
	elseif now < was then
		table.insert(out, { kind = "calmer", band = now })
	end
	if c.dread < R.Break then
		return
	end
	local mate = Company.officerAt(c, "mate")
	local o = mate and c.offs[mate]
	if c.steady and o and (o.path or o.ch >= 2) then
		-- a mate who has told you most of the story stands between you and them, once a voyage
		c.steady, c.dread = false, R.Break - R.Steady
		table.insert(out, { kind = "steadied", officer = mate })
		return
	end
	local left = ceil(c.hands * R.BreakHands)
	c.hands -= left
	c.dread = R.AfterBreak
	table.insert(out, { kind = "break", hands = left, seconds = R.BreakSeconds })
end

-- One beat of the clock (about once a second) while the ship is out. Returns what the crew has to say about it.
function Company.tick(c: C, at: Place, dt: number, stats: Stats): { any }
	local out: { any } = {}
	local m = dt / 60
	if not at.harbour then
		c.away += dt
		if c.hands > 0 and c.hold.stores > 0 then
			c.eat += c.hands * R.StoresPerHand * (stats.stores or 1) * m
			while c.eat >= 1 and c.hold.stores > 0 do
				c.eat -= 1
				c.hold.stores -= 1
				if c.hold.stores == 0 then
					table.insert(out, { kind = "hungry" })
				elseif c.hold.stores == 3 then
					table.insert(out, { kind = "low", good = "stores" })
				end
			end
		end
		if c.lamp then
			c.burn += R.Lamp * (stats.lamp or 1) * m
			while c.burn >= 1 and c.hold.oil > 0 do
				c.burn -= 1
				c.hold.oil -= 1
			end
			if c.hold.oil <= 0 then
				c.lamp, c.burn = false, 0
				table.insert(out, { kind = "dark" })
			end
		end
	end
	Company.addDread(c, (Company.dreadRate(c, at, stats)) * m, out)
	return out
end

-- A blow took `share` of the whole hull (after bracing). Some of the hands go with it. Returns how many.
function Company.struck(c: C, share: number, stats: Stats, out: { any }): number
	c.hurt += Company.quarters(c) * R.Losses * min(share, 1) * (stats.losses or 1)
	local n = min(floor(c.hurt), c.hands)
	c.hurt -= floor(c.hurt)
	if n > 0 then
		c.hands -= n
		c.lost += n
		table.insert(out, { kind = "lost", hands = n })
		Company.addDread(c, n * R.Lost * (stats.dread or 1), out)
	end
	return n
end

-- Oil for one volley. false: there is not enough.
function Company.spend(c: C, weapon: string, stats: Stats): boolean
	local need = (R.Spend :: any)[weapon]
	if not need then
		return true
	end
	local n = max(1, math.round(need * (stats.oil or 1)))
	if c.hold.oil < n then
		return false
	end
	c.hold.oil -= n
	return true
end

-- The Sailor's Petition: coin, fish and name. The coin comes from the pack (the service takes it), the fish from the stores.
function Company.petition(c: C, now: number): (boolean, string?)
	if now - c.prayed < R.PetitionEvery then
		return false, ("She has your name already. Wait %d minutes."):format(ceil((R.PetitionEvery - (now - c.prayed)) / 60))
	elseif c.hold.stores < 1 then
		return false, "There is no fish left to give."
	end
	return true, nil
end

function Company.petitioned(c: C, now: number, stats: Stats, out: { any })
	c.prayed = now
	c.hold.stores -= 1
	c.soft = min(c.soft, R.PetitionSea)
	Company.addDread(c, R.PetitionDread * (stats.calm or 1), out)
end

-- One step of repairs at sea. hull, sails: shares left; mast: does it stand. Returns what it takes, or nil and why.
function Company.mendCost(c: C, hull: number, sails: number, mast: boolean, stats: Stats, manned: boolean?): ({ timber: number, canvas: number, hull: number, sails: number, mast: boolean }?, string?)
	if c.hands < 1 and not manned then
		return nil, "There is nobody to do it."
	end
	local ready = hull >= ShipConfig.Combat.MastHealth + 0.02 and sails >= ShipConfig.Combat.MastSails + 0.02
	local t = max(1, math.round(R.MastTimber * (stats.timber or 1)))
	if not mast and ready and c.hold.timber >= t and c.hold.canvas >= R.MastCanvas then
		return { timber = t, canvas = R.MastCanvas, hull = 0, sails = 0, mast = true }, nil
	end
	if hull < R.MendMost and c.hold.timber > 0 then
		return { timber = R.MendTimber * (stats.timber or 1), canvas = 0, hull = min(R.MendShare, R.MendMost - hull), sails = 0, mast = false }, nil
	elseif sails < R.MendMost and c.hold.canvas > 0 then
		return { timber = 0, canvas = 1, hull = 0, sails = min(R.MendShare * 2, R.MendMost - sails), mast = false }, nil
	elseif not mast and ready then
		return nil, ("A new mast takes %d timber and %d sailcloth."):format(t, R.MastCanvas)
	elseif hull >= R.MendMost and sails >= R.MendMost then
		return nil, "The rest needs a yard."
	end
	return nil, hull < R.MendMost and "There is no timber left." or "There is no sailcloth left."
end

-- Hands work faster when there are more of them.
-- manned: a player stands at the repairs, which is worth all the hands who would
function Company.mendSeconds(c: C, manned: boolean?): number
	return manned and R.MendSeconds or R.MendSeconds / clamp(c.hands / max(1, Company.quarters(c)), 0.35, 1)
end

---------------------------------------------------------------------- coming home

-- A place on the chart or a harbour seen for the first time. Officers count these.
function Company.see(c: C, place: string): boolean
	if c.seen[place] then
		return false
	end
	c.seen[place] = true
	c.sound += 1
	return true
end

function Company.wages(c: C): number
	local n = c.hands * R.Wage
	for _ in c.offs do
		n += R.OfficerWage
	end
	return n
end

-- Tied up after a voyage. paid: could the captain pay. Unpaid, half the hands walk down the pier.
function Company.dock(c: C, paid: boolean): number
	c.steady, c.away = true, 0
	c.soft = min(1, c.soft < 1 and c.dread < 25 and 1 or c.soft)
	if paid then
		return 0
	end
	local left = ceil(c.hands / 2)
	c.hands -= left
	return left
end

-- She went down. The hold is lost, half the hands, never an officer: they are hard to drown. Hull upgrades and parts stay with the wreck and come up with it.
function Company.sunk(c: C)
	local h = Company.hulk(c)
	if not h then
		return
	end
	local gone = floor(c.hands * R.SunkHands)
	c.hands -= gone
	c.lost += gone
	for id in c.hold do
		c.hold[id] = 0
	end
	h.down, h.hp, h.sl, c.lamp = true, 0, 0, false
	c.dread = max(c.dread, 50)
end

-- The air as frightened people see it: what to add to the fog at this hour, or nil. lit: the lantern burns and has oil.
function Company.mood(dread: number, lit: boolean, clock: number): { Density: number, Haze: number, Tint: number }?
	local M = Data.Mood
	local dark = max(clamp((clock - M.Dusk[1]) / (M.Dusk[2] - M.Dusk[1]), 0, 1), clock < 12 and 1 - clamp((clock - M.Dawn[1]) / (M.Dawn[2] - M.Dawn[1]), 0, 1) or 0)
	local k = dark * clamp((dread - M.From) / (M.Full - M.From), 0, 1)
	if k < 0.02 then
		return nil
	end
	local most = lit and M.Lit or M.Dark
	return { Density = most.Density * k, Haze = most.Haze * k, Tint = most.Tint * k }
end

return Company
