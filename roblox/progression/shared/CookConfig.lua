--!strict
-- Purpose: cooking: every dish, what goes into it and what it gives, the turns of the pot, and all numbers. Pure: no players, no instances.
-- Dependencies: none (the flowers' catalogue is handed in).
-- Public API: Scene, View, look(dish) -> what stands over the fire, Dishes, List, install(Items, trade), flower(need, flowers, count) -> id, needs(dish, perks) -> { { id, n } }, makes, turns(dish, roll) -> times, judge(off, wide) -> score, result(scores), bonus(meals, now) -> bonuses, clean(raw).

export type Dish = {
	id: string, name: string, way: string, meat: string?, level: number, xp: number, makes: number, time: number,
	bonus: { [string]: number }, words: string,
}
export type Meal = { id: string, till: number, more: { [string]: number }?, calm: boolean? }

local K = {}

K.Near = 12 -- studs to a fire
K.Turn = { first = 1.7, gap = 1.35, quicker = 0.35, stray = 0.2, ring = 1.2 } -- seconds: to the first turn, between two, how much less at level 100, how far one may stray, how long a ring closes
K.Window = { good = 0.28, perfect = 0.11, late = 0.35 } -- seconds off; how far the player's clock may differ from the server's
K.Score = { perfect = 1, good = 0.6, fine = 0.85, scorched = 0.2 }
K.Share = { fineXP = 1.25, scorchedXP = 0.5, bulkFine = 5 } -- a fine batch of roasts gives one more for every five
K.AtOnce = { roast = 5, smoke = 20 } -- Smoke House
K.Eat = { time = 2, health = 12, still = 2 } -- seconds; health given; studs a second that still count as sitting still
K.Most = 2 -- meals at once, with Second Helping
K.Cards = {
	SmallAppetite = 1.5, IronStomach = { time = 1.2, health = 2 }, MeatEater = 2, SecondHelping = 0.5, CompanyTable = 1.5, WellSalted = 0.5,
	GoodMorning = { from = 5, to = 10, run = 0.8, time = 1200 }, BoneBroth = { less = 0.75, time = 1200 }, Petals = { mana = 15, time = 3600 }, TasteItFirst = 1.25,
	Pepper = { studs = 10, toward = 0.6 }, LongTable = { people = 4, within = 60, bonus = { Health = 5, Stamina = 10 } },
	Gift = { Hare = { Stamina = 20 }, Wolf = { Resist = 10 }, Bear = { Poise = 10 } }, -- You Are What You Ate
}
K.Perks = { OnePot = 1, Leftovers = 1 } -- pieces of meat less, portions more
-- what stands over the fire, in studs from its middle and from the ground
K.View = { -- what each client draws of it: studs, seconds
	Far = 90, Stir = 1.1, Dip = 0.12, Longest = 4.5, Past = 0.8, -- drawn up to here; one round of the ladle; how deep it hangs, how long it can be, how far it sticks out of the hand
	Behind = 2.3, Right = 4.4, Up = 6.3, At = 1.75, Beside = 0, Least = 3, Fov = 52, Ease = 0.7, Pull = 1.4, -- the camera over the cook's shoulder
	Slide = 0.35, Hiss = { id = "rbxasset://sounds/impact_water.mp3", volume = 0.22, speed = 1.9 },
}
K.Scene = {
	Seat = 3.6, Elbow = 2.3, Tries = { 0, 45, -45, 90, -90, 135, -135, 180 }, -- where the cook sits, how far from the next person, degrees round the fire to try
	Turned = { 82, -38, -158 }, Apex = 4.7, Poles = 2.05, Rim = 2.05, Wide = 0.95, Forks = 1.75, Steam = { 3, 14 }, -- the three poles: where round the fire (none before the cook or the camera), how high, how wide; the pot's rim and half its width, the forks of a spit; steam at the start and at the end, puffs a second
	Held = { 0, -0.32, -1.18 }, Lean = 20, Hold = 7, Scoop = 1.2, -- a bowl before the chest; seconds it stays in the hands; seconds until it is handed out
	Carved = { down = 0.07, wide = 1.68, ladle = 1.6, meal = 0.09, stew = 1.04, sunk = 0.11, helping = 0.44, veil = 0.72, broth = "#70401F", piece = 0.72, has = { root = true, herb = true } }, -- veil: how much of the dish's colour the painted stew is spared; broth: its own brown; piece: how large the pieces are beside its own; has: what floats in it already; stew, helping: times the size of the stew in the pot and in a bowl; sunk: how deep it starts under the broth; with the carved pieces: studs the broth stands under the rim, how wide it is; times the ladle's size; studs the meal lies deeper
	Clay = "#8A6A50", Bone = "#E3D8C0", Broth = 0.45, -- how far a broth has its last colour from the start
	In = { -- what one good turn puts in
		meat = { n = 5, size = { 0.34, 0.2, 0.28 } }, bone = { n = 3, size = { 0.5, 0.14, 0.14 }, color = "#E3D8C0", round = true },
		root = { n = 5, size = { 0.3, 0.18, 0.2 }, color = "#C07B3E", round = true }, herb = { n = 7, size = { 0.3, 0.05, 0.12 }, color = "#7E9150" },
		petal = { n = 6, size = { 0.28, 0.05, 0.18 }, color = "#9DB4D2", round = true },
	},
}

-- the ways to cook: from which level, over how many levels the animals spread, what goes in, what comes out
local Ways = {
	{ id = "roast", from = 1, span = 20, meat = 1, makes = 1, turns = 2, xp = 70, time = 900, scale = 1 },
	{ id = "broth", from = 15, span = 0, bones = 3, flowers = 1, makes = 2, turns = 3, xp = 200, time = 1200, scale = 1 },
	{ id = "stew", from = 25, span = 20, meat = 1, flowers = 1, makes = 2, turns = 3, xp = 330, time = 1200, scale = 1.5, extra = { Healing = 5 } },
	{ id = "pot", from = 50, span = 20, meat = 4, flowers = 2, makes = 6, turns = 4, xp = 1500, time = 1800, scale = 1.5, extra = { Stamina = 6 } },
	{ id = "bloom", from = 75, span = 15, meat = 2, flowers = 1, rare = true, makes = 2, turns = 4, xp = 1300, time = 1800, scale = 2, extra = { ManaReturn = 5 } },
	{ id = "feast", from = 93, span = 7, meat = 6, flowers = 2, rare = true, makes = 12, turns = 5, xp = 4200, time = 3600, scale = 2, extra = { Healing = 5, Carry = 10 } },
}
K.Ways = {} :: { [string]: any }
for _, w in ipairs(Ways) do K.Ways[w.id] = w end

local Meats = {
	{ kind = "Hare", raw = "RawHare", word = "Hare", at = 0, xp = 1, bonus = { Stamina = 4 }, color = "#b98a52" },
	{ kind = "Grouse", raw = "RawGrouse", word = "Grouse", at = 0.15, xp = 1.1, bonus = { StaminaReturn = 4 }, color = "#c9a06a" },
	{ kind = "Deer", raw = "RawVenison", word = "Venison", at = 0.3, xp = 1.35, bonus = { Health = 4 }, color = "#8f5636" },
	{ kind = "Boar", raw = "RawBoar", word = "Boar", at = 0.5, xp = 1.6, bonus = { Poise = 4 }, color = "#a2643c" },
	{ kind = "Wolf", raw = "RawWolf", word = "Wolf", at = 0.75, xp = 1.9, bonus = { Resist = 4 }, color = "#74462f" },
	{ kind = "Bear", raw = "RawBear", word = "Bear", at = 1, xp = 2.3, bonus = { Health = 6 }, color = "#5f3a29" },
}
local NAMES = { roast = "Roast %s", stew = "%s Stew", pot = "%s in the Great Pot", bloom = "%s in Blooms", feast = "%s Feast" }
local WORDS = {
	roast = "Turned over a campfire until the skin cracks.", stew = "Cut small, cooked slowly, with one flower for the smell.",
	pot = "Enough for everyone at the fire, and then somebody comes back for more.", bloom = "A rare bloom goes in last, when the fire is almost out.",
	feast = "People will ask whose fire this was.",
}
-- what a bonus is called on the screens (units as in the perk cards)
K.Words = {
	{ "Health", "%g health" }, { "Stamina", "%g stamina" }, { "StaminaReturn", "%g%% stamina return" }, { "Mana", "%g mana" }, { "ManaReturn", "%g%% mana return" },
	{ "Poise", "%g poise" }, { "Resist", "%g%% resistance to stuns, fear and slows", "%g%% resistance" }, { "Healing", "%g%% healing received", "%g%% healing" }, { "Carry", "%g carry weight" },
}
function K.tell(bonus: { [string]: number }, short: boolean?): string
	local out = {}
	for _, w in ipairs(K.Words) do if bonus[w[1]] then table.insert(out, "+" .. (short and w[3] or w[2]):format(bonus[w[1]])) end end
	return table.concat(out, ", ")
end

K.Dishes = {} :: { [string]: Dish }
K.List = {} :: { Dish }
K.Meat = {} :: { [string]: any } -- by the kind of animal
for _, m in ipairs(Meats) do K.Meat[m.kind] = m end
local LOOK = {} :: { [string]: string }
local function add(d: Dish, color: string)
	K.Dishes[d.id] = d
	table.insert(K.List, d)
	LOOK[d.id] = color
end
for _, w in ipairs(Ways) do
	if w.id == "broth" then
		add({ id = "Meal_Broth", name = "Bone Broth", way = "broth", level = w.from, xp = w.xp, makes = w.makes, time = w.time, bonus = { Healing = 8 }, words = "Bones, water and patience. The smell alone does some of the work." }, "#c9b07a")
		continue
	end
	for _, m in ipairs(Meats) do
		local bonus: { [string]: number } = {}
		for k, v in pairs(m.bonus) do bonus[k] = math.floor(v * w.scale + 0.5) end
		for k, v in pairs((w.extra or {}) :: { [string]: number }) do bonus[k] = (bonus[k] or 0) + v end
		add({
			id = ("Meal_%s_%s"):format(w.id, m.kind), name = NAMES[w.id]:format(m.word), way = w.id, meat = m.kind,
			level = math.min(100, w.from + math.floor(m.at * w.span + 0.5)), xp = math.floor(w.xp * m.xp + 0.5), makes = w.makes, time = w.time, bonus = bonus, words = WORDS[w.id],
		}, m.color)
	end
end
table.sort(K.List, function(a, b) return a.level == b.level and a.id < b.id or a.level < b.level end)

local OVER = {
	roast = { spit = true, puts = { "herb" } }, feast = { spit = true, puts = { "herb", "petal" } }, broth = { puts = { "bone", "herb" } },
	stew = { puts = { "meat", "root", "herb" } }, pot = { puts = { "meat", "root", "meat", "herb" } }, bloom = { puts = { "meat", "root", "herb", "petal" } },
}
-- spit or pot, its colour before and after, and what goes in turn by turn
function K.look(d: Dish): { spit: boolean?, puts: { string }, from: string, to: string }
	local o = OVER[d.way]
	return { spit = o.spit, puts = o.puts, from = o.spit and "#CDB496" or "#8F8468", to = LOOK[d.id] }
end
local SHAPES = { roast = "roast", broth = "broth", stew = "stew", pot = "pot", bloom = "blooms", feast = "feast" } -- drawn in ElysiumUI, one for each animal
-- meals are ordinary items: they stack, trade, drop and lie in the F2 menu like the others
function K.install(items: any, trade: any?)
	for _, d in ipairs(K.List) do
		local value = math.floor(4 + d.xp / d.makes * 0.05 + 0.5)
		rawset(items, d.id, {
			name = d.name, kind = "consumable", rarity = d.way == "feast" and "rare" or d.way == "bloom" and "uncommon" or "common", stack = 20, weight = 0.5,
			icon = d.meat and ("%s_%s"):format(SHAPES[d.way], d.meat:lower()) or SHAPES[d.way], iconColor = Color3.fromHex(LOOK[d.id]), caption = "Meal", meal = true, value = value,
			desc = ("%s %s for %d minutes. Sit down to eat."):format(d.words, K.tell(d.bonus), d.time / 60),
			craft = { cat = "cooking", lvl = d.level },
		})
		if trade then trade[d.id] = trade[d.id] or { name = d.name, value = value, color = LOOK[d.id], desc = d.words } end
	end
end

-- the plainest flower that will do, so nobody cooks a treasure by accident. flowers: AlchemyFlowers; count: id -> how many you have
local RARE = { Superior = true, Masterwork = true, Relic = true, Mythic = true }
function K.flower(way: any, flowers: any, count: (string) -> number): string?
	if not way.flowers or not flowers then return nil end
	for _, id in ipairs(flowers.Order) do
		local def = flowers[id]
		if def and (RARE[def.grade] == true) == (way.rare == true) and count(id) >= way.flowers then return id end
	end
	return nil
end
function K.needs(d: Dish, times: number, perks: { onePot: boolean? }): { { any } }
	local w = K.Ways[d.way]
	if w.bones then return { { "Bone", w.bones * times } } end
	return { { K.Meat[d.meat :: string].raw, (w.meat - (d.way == "pot" and perks.onePot and K.Perks.OnePot or 0)) * times } }
end

-- when the pot wants to be turned, in seconds from the start
function K.turns(d: Dish, level: number, roll: () -> number): { number }
	local T, out, at = K.Turn, {}, K.Turn.first
	local gap = T.gap - T.quicker * math.clamp(level, 1, 100) / 100
	for _ = 1, K.Ways[d.way].turns do
		table.insert(out, math.floor((at + (roll() * 2 - 1) * T.stray) * 100 + 0.5) / 100)
		at += gap
	end
	return out
end
function K.judge(off: number, wide: number): number
	local o = math.abs(off)
	return o <= K.Window.perfect * wide and K.Score.perfect or o <= K.Window.good * wide and K.Score.good or 0
end
-- how it came out, how many portions, and the share of the experience
function K.result(d: Dish, times: number, score: number, safe: boolean): (string, number, number)
	local n = d.makes * times
	if score >= K.Score.fine then return "fine", n + (d.way == "roast" and math.floor(times / K.Share.bulkFine) or 1), K.Share.fineXP end
	if score < K.Score.scorched and not safe then return "scorched", math.ceil(n / 2), K.Share.scorchedXP end
	return "plain", n, 1
end

function K.bonus(meals: { Meal }?, now: number): { [string]: number }
	local out = {}
	for _, m in ipairs(meals or {}) do
		local d = K.Dishes[m.id]
		if d and m.till > now then
			for k, v in pairs(d.bonus) do out[k] = (out[k] or 0) + v end
			for k, v in pairs((m.more or {}) :: { [string]: number }) do out[k] = (out[k] or 0) + v end
		end
	end
	return out
end
-- what a save may hold
function K.clean(raw: any): { Meal }?
	if type(raw) ~= "table" then return nil end
	local out: { Meal } = {}
	local known = {}
	for _, w in ipairs(K.Words) do known[w[1]] = true end
	for _, m in ipairs(raw) do
		if type(m) == "table" and K.Dishes[m.id] and tonumber(m.till) and #out < K.Most then
			local more = nil
			for k, v in pairs(type(m.more) == "table" and m.more or {}) do
				if known[k] and tonumber(v) then
					more = more or {}
					more[k] = math.clamp(tonumber(v) :: number, 0, 40)
				end
			end
			table.insert(out, { id = m.id, till = tonumber(m.till) :: number, more = more, calm = m.calm == true or nil })
		end
	end
	return #out > 0 and out or nil
end

return K
