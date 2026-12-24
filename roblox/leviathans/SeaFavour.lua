--!strict
-- Purpose: the sea goddess's favour as plain rules: points, steps, boons, skills, gifts and the captain's mark. No instances.
-- Dependencies: LeviathanConfig.
-- Public: new, clean(saved), tier(state) -> index, tierInfo, deed(state, name) -> points, can(state, id), carry(state, id, on) -> ok, why,
--   owed(state) -> a blessing waits, bless(state) -> what it opened,
--   get(state) -> { [stat] = mult }, peace(state, region, now, seconds), pass(state, kind, now, seconds?) -> left, left(state, region, now), giveGift; Boons, Order.
local Config = require("./LeviathanConfig")
local F = Config.Favour
local CARRY: { [string]: number }, DEED: { [string]: number } = F.Carry :: any, F.Deed :: any

export type Boon = { id: string, name: string, kind: string, tier: number, text: string, stats: { [string]: number }?, skill: string?, wait: number?, gift: string? }
export type State = { v: number, p: number, on: { string }, g: { [string]: boolean }, s: { [string]: number }, m: string?, r: { [string]: number }, w: { [string]: number }, b: number, h: { [string]: boolean }, o: number, n: number?, nt: number? }

local Favour = {}

-- Stat keys are those of ShipConfig.Stats, the crew's `dread` and `stores`, a diver's `breath`, `cold` and `press` (how fast each one runs, so below 1 is better).
-- Skill key "light" belongs to the divers. Skill keys "gust" and "mend" belong to the ships, "calm" and "wave" to the sea.
Favour.List = {
	{ id = "read", name = "Read water", kind = "boon", tier = 4, text = "Currents and coming great waves show as faint lines." },
	{ id = "follow", name = "Following sea", kind = "boon", tier = 4, text = "Speed +6%.", stats = { speed = 1.06 } },
	{ id = "steady", name = "Steady hearts", kind = "boon", tier = 4, text = "The crew's dread rises 20% slower.", stats = { dread = 0.8 } },
	{ id = "lungs", name = "Long breath", kind = "boon", tier = 4, text = "Under water your breath lasts 25% longer.", stats = { breath = 0.8 } },
	{ id = "tight", name = "Tight seams", kind = "boon", tier = 4, text = "Leaks 20% slower.", stats = { flood = 0.8 } },
	{ id = "mend", name = "Barnacle mend", kind = "skill", tier = 4, text = "Leaks close by themselves for a while.", skill = "mend", wait = 90 },
	{ id = "climb", name = "Climbing heart", kind = "boon", tier = 5, text = "Loses 12% less speed uphill on a wave.", stats = { slopePull = 0.88 } },
	{ id = "table", name = "Her table", kind = "boon", tier = 5, text = "Fish come to your nets: food lasts 25% longer.", stats = { stores = 0.8 } },
	{ id = "salt", name = "Salt in the blood", kind = "boon", tier = 5, text = "Cold and depth press you 20% less.", stats = { cold = 0.8, press = 0.8 } },
	{ id = "light", name = "Drowning light", kind = "skill", tier = 5, text = "Under water her pale light shows finds and the way up.", skill = "light", wait = 90 },
	{ id = "berth", name = "Easy berth", kind = "boon", tier = 5, text = "Waves hurt the hull 15% less.", stats = { waveDamage = 0.85 } },
	{ id = "breath", name = "Breath of the deep", kind = "skill", tier = 5, text = "The sails fill at once.", skill = "gust", wait = 60 },
	{ id = "blue", name = "Blue fire", kind = "skill", tier = 5, text = "Your lanterns burn under water and show weak points.", skill = "reveal", wait = 75 },
	{ id = "quiet", name = "Quiet wake", kind = "boon", tier = 6, text = "Heard 20% less.", stats = { noise = 0.8 } },
	{ id = "hush", name = "Her hush", kind = "skill", tier = 6, text = "The sea around your ship falls flat.", skill = "calm", wait = 150 },
	{ id = "ninth", name = "The ninth wave", kind = "skill", tier = 6, text = "One great wave rises and runs where you point.", skill = "wave", wait = 180 },
	{ id = "carry", name = "Carry me back", kind = "skill", tier = 6, text = "Overboard, a wave returns you to your deck.", skill = "carry", wait = 1800 },
	{ id = "reef", name = "Standing reef", kind = "gift", tier = 6, text = "Rock rises behind your ship and stays for twenty seconds.", skill = "reef", wait = 120, gift = "Kishar" },
	{ id = "thunder", name = "Borrowed thunder", kind = "gift", tier = 6, text = "Your next hit within ten seconds calls a bolt on that spot.", skill = "thunder", wait = 120, gift = "Lotan" },
	{ id = "echo", name = "No echo", kind = "gift", tier = 6, text = "For twelve seconds nothing at sea can hear your ship.", skill = "echo", wait = 120, gift = "Shaqum" },
	{ id = "harbour", name = "False harbour", kind = "gift", tier = 6, text = "A lantern on the water that beasts and lookouts take for your ship.", skill = "harbour", wait = 120, gift = "Nuru" },
	{ id = "ring", name = "The ring closes", kind = "gift", tier = 6, text = "A small whirlpool that drags at everything in it but you.", skill = "ring", wait = 120, gift = "Labbu" },
} :: { Boon }
Favour.Boons = {} :: { [string]: Boon }
for _, b in Favour.List do
	Favour.Boons[b.id] = b
end

function Favour.new(): State
	return { v = 1, p = 0, on = {}, g = {}, s = {}, m = nil, r = {}, w = {}, b = 0, h = {}, o = 0 }
end

function Favour.tier(state: State): number
	if state.p == 0 and next(state.r) == nil then
		return F.Unmet
	end
	local at = 1
	for i, t in F.Tiers do
		if state.p >= t.from then
			at = i
		end
	end
	return at
end

function Favour.tierInfo(state: State): (string, number?)
	local i = Favour.tier(state)
	local after = F.Tiers[i + 1]
	return F.Tiers[i].name, after and after.from or nil
end

function Favour.can(state: State, id: string): (boolean, string?)
	local b = Favour.Boons[id]
	if not b then
		return false, "She knows no such boon."
	elseif b.gift then
		-- the gift comes with the heart-bone, whatever the step: it was given back
		return state.g[id] == true, "Give that leviathan's heart-bone back to the sea, then go down to her."
	end
	if Favour.tier(state) < b.tier then
		return false, "Her favour does not reach that far yet."
	end
	return state.b >= b.tier, "She gives this herself. Go down to her in deep water."
end

-- She blesses once for every step that offers something new, and for every heart-bone that came back to her.
function Favour.owed(state: State): boolean
	local tier = Favour.tier(state)
	return next(state.h) ~= nil or (tier >= Favour.List[1].tier and tier > state.b)
end

-- The blessing itself: opens the boons of this step and the gifts of the hearts. Gives back their names.
function Favour.bless(state: State): { string }
	local was, names = state.b, {}
	state.b = math.max(was, Favour.tier(state))
	for _, b in Favour.List do
		if b.gift and state.h[b.id] then
			state.g[b.id] = true
			table.insert(names, b.name)
		elseif not b.gift and b.tier > was and b.tier <= state.b then
			table.insert(names, b.name)
		end
	end
	state.h = {}
	return names
end

function Favour.carry(state: State, id: string, on: boolean): (boolean, string?)
	local at = table.find(state.on, id)
	if not on then
		if at then
			table.remove(state.on, at)
		end
		return true, nil
	elseif at then
		return true, nil
	end
	local ok, why = Favour.can(state, id)
	if not ok then
		return false, why
	end
	local kind, n = Favour.Boons[id].kind, 0
	for _, other in state.on do
		if Favour.Boons[other].kind == kind then
			n += 1
		end
	end
	if n >= CARRY[kind] then
		return false, ("You carry %d of these already."):format(n)
	end
	table.insert(state.on, id)
	return true, nil
end

-- What falls out of reach is laid down, so a lost step never leaves a boon working.
local function settle(state: State)
	for i = #state.on, 1, -1 do
		if not Favour.can(state, state.on[i]) then
			table.remove(state.on, i)
		end
	end
end

function Favour.add(state: State, points: number): number
	local was = state.p
	state.p = math.clamp(state.p + points, F.Low, F.High)
	settle(state)
	return state.p - was
end

function Favour.deed(state: State, name: string, now: number?): number
	if name == "offering" then
		if (now or 0) - state.o < F.OfferingRest then
			return 0
		end
		state.o = now or 0
	end
	if name == "name_returned" then
		local t = now or 0
		if t - (state.nt or 0) >= F.Names.Rest then
			state.nt, state.n = t, 0
		end
		if (state.n or 0) >= F.Names.Most then
			return 0
		end
		state.n = (state.n or 0) + 1
	end
	return Favour.add(state, DEED[name])
end

function Favour.giveGift(state: State, id: string)
	state.g[id] = true
end

function Favour.get(state: State): { [string]: number }
	local out: { [string]: number } = {}
	for _, id in state.on do
		for stat, k in Favour.Boons[id].stats or {} do
			out[stat] = (out[stat] or 1) * k
		end
	end
	return out
end

function Favour.peace(state: State, region: string, now: number, seconds: number)
	state.s[region] = now + seconds
end

-- The leviathan's leave to dive at the place she holds, until a moment in real time. A shorter leave never cuts a longer one.
function Favour.pass(state: State, kind: string, now: number, seconds: number?): number
	if seconds and seconds > 0 then
		state.w[kind] = math.max(state.w[kind] or 0, now + seconds)
	end
	return math.max(0, (state.w[kind] or 0) - now)
end

function Favour.left(state: State, region: string, now: number): number
	return math.max(0, (state.s[region] or 0) - now)
end

-- Saved data comes from a store: every field is checked and unknown ones are dropped.
function Favour.clean(raw: any): State
	local s = Favour.new()
	if type(raw) ~= "table" then
		return s
	end
	local function num(v: any): number
		return (type(v) == "number" and v == v) and v or 0
	end
	s.p, s.o = math.clamp(num(raw.p), F.Low, F.High), num(raw.o)
	s.n, s.nt = num(raw.n), num(raw.nt)
	s.b = math.clamp(num(raw.b), 0, #F.Tiers)
	s.m = type(raw.m) == "string" and raw.m or nil
	for id in type(raw.g) == "table" and raw.g or {} do
		if Favour.Boons[id] and Favour.Boons[id].gift then
			s.g[id] = true
		end
	end
	for id in type(raw.h) == "table" and raw.h or {} do
		if Favour.Boons[id] and Favour.Boons[id].gift then
			s.h[id] = true
		end
	end
	for k, v in type(raw.s) == "table" and raw.s or {} do
		if type(k) == "string" and num(v) > 0 then
			s.s[k] = v
		end
	end
	for k, v in type(raw.w) == "table" and raw.w or {} do
		if type(k) == "string" and num(v) > 0 then
			s.w[k] = v
		end
	end
	for k, v in type(raw.r) == "table" and raw.r or {} do
		if type(k) == "string" and num(v) > 0 then
			s.r[k] = v
		end
	end
	for _, id in type(raw.on) == "table" and raw.on or {} do
		if type(id) == "string" then
			Favour.carry(s, id, true)
		end
	end
	return s
end

return Favour
