-- Elysium: Cooking installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[CookingInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.Progression.CookConfig', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ServerScriptService.CampSet', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the carved pieces of the camp (fire, pot, spit, ladle, bowl, stew, trophy post, pelt, heart, banner), set down where the code wants them. A piece that was not imported is nil, and the caller builds its plain stand-in.
-- Dependencies: CampConfig (Set: each piece's size and where its middle lies); ServerStorage.CampSet, a folder with one MeshPart for each piece, named as in Set.
-- Public API: place(parent, id, at, scale?, tint?) -> MeshPart?: at is the piece's own origin (middle of the fire on the ground, foot of the post, middle of the scoop or the bowl); has(id) -> boolean; tint(part, colour).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SET = (require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CampConfig")) :: any).Set

local M = {}

local function find(id: string): BasePart?
	local folder = ServerStorage:FindFirstChild("CampSet")
	local piece = folder and folder:FindFirstChild(id)
	return piece and SET[id] and piece:IsA("BasePart") and piece or nil
end
function M.has(id: string): boolean return find(id) ~= nil end

function M.tint(p: BasePart, color: Color3)
	p.Color = color
	local skin = p:FindFirstChildWhichIsA("SurfaceAppearance")
	if skin then (skin :: any).Color = color end
end
function M.place(parent: Instance, id: string, at: CFrame, scale: number?, tint: Color3?): BasePart?
	local from = find(id)
	if not from then return nil end
	local row, by = SET[id], scale or 1
	local p = from:Clone()
	local middle = Vector3.new(row.at[1], row.at[2], row.at[3]) * by
	-- size and middle come from the table, not from the import: an importer may scale a model or move its pivot
	p.Name, p.Size, p.PivotOffset = id, Vector3.new(row.size[1], row.size[2], row.size[3]) * by, CFrame.new(-middle)
	p.CFrame = at * CFrame.new(middle)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	if tint then M.tint(p, tint) end
	p.Parent = parent
	return p
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.CookModels', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what stands over the fire while somebody cooks: a pot on a chain under three poles, or a roast on a spit; what each good turn changes in it; the ladle; the bowls in people's hands. Carved pieces where CampSet has them, else plain stand-ins from a few parts.
-- Dependencies: ElysiumTheme (colours), CookConfig (Scene: sizes, colours, what goes in), CampSet (PotRack, Spit, Ladle, Bowl).
-- Public API: kitchen(camp, at, toward, dish) -> Model (tag "CookPot"; attributes Turn, Goal, Spit: CookScene moves the ladle on each client); season(kitchen, dish, n, of); burnt(kitchen); served(kitchen) (the ladle goes); bowl(char, torso, dish) -> Model.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local K = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CookConfig")) :: any
local T = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local SET = require(game:GetService("ServerScriptService"):WaitForChild("CampSet")) :: any
local S = K.Scene

local M = {}
local V, CF, ANG, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local WOOD, METAL, FOOD = Enum.Material.Wood, Enum.Material.Metal, Enum.Material.SmoothPlastic
local UP = ANG(0, 0, rad(90)) -- a cylinder lies along its X: this stands it up

local function part(m: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, shape: string?): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, at, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape == "Cylinder" then p.Shape = Enum.PartType.Cylinder end
	if shape == "Egg" then -- a ball part is always round: the mesh lets it be longer than it is high
		local s = Instance.new("SpecialMesh")
		s.MeshType, s.Parent = Enum.MeshType.Sphere, p
	end
	p.Parent = m
	return p
end
-- a pole between two points
local function rod(m: Instance, name: string, a: Vector3, b: Vector3, thick: number, color: Color3, material: Enum.Material): Part
	return part(m, name, V((b - a).Magnitude, thick, thick), CFrame.lookAt((a + b) / 2, b) * ANG(0, rad(90), 0), color, material, "Cylinder")
end
local function steam(from: BasePart, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Rate, e.Lifetime, e.Speed = "Steam", rate, NumberRange.new(1.4, 2.4), NumberRange.new(1.2, 2)
	e.Texture, e.Color = "rbxasset://textures/particles/smoke_main.dds", ColorSequence.new(T.Color.Ink)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.8) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.58), NumberSequenceKeypoint.new(1, 1) })
	e.SpreadAngle, e.EmissionDirection, e.LightInfluence, e.Parent = Vector2.new(14, 14), Enum.NormalId.Top, 0.6, from
	return e
end
local function colour(dish: any, done: number): Color3
	local look = K.look(dish)
	return Color3.fromHex(look.from):Lerp(Color3.fromHex(look.to), look.spit and done or S.Broth + (1 - S.Broth) * done)
end

-- the stew is painted brown already: a thin veil of the dish's colour, or brown on brown turns red
local function veil(c: Color3): Color3 return c:Lerp(Color3.new(1, 1, 1), S.Carved.veil) end
local function paint(m: Model, c: Color3)
	local painted = m:FindFirstChild("Stew") ~= nil
	for _, p in ipairs(m:GetChildren()) do
		if p.Name == "Food" then (p :: BasePart).Color = painted and c:Lerp(Color3.fromHex(S.Carved.broth), 0.75) or c elseif p.Name == "Stew" then SET.tint(p, veil(c)) end
	end
end
-- the broth and where the ladle goes round; down: how far under the rim, wide: of the broth
local function broth(m: Model, f: CFrame, dish: any, down: number, wide: number)
	local food = part(m, "Food", V(0.06, wide, wide), f * CF(0, S.Rim - down - 0.02, 0) * UP, colour(dish, 0), FOOD, "Cylinder")
	food.Reflectance = 0.06
	m:SetAttribute("Goal", f * V(0, S.Rim - down, 0))
	m:SetAttribute("Stir", S.Wide * 0.45)
end
local function hung(m: Model, f: CFrame, dish: any)
	if SET.place(m, "PotRack", f) then
		broth(m, f, dish, S.Carved.down, S.Carved.wide)
		SET.place(m, "Stew", f * CF(0, S.Rim - S.Carved.down - S.Carved.sunk, 0), S.Carved.stew, veil(colour(dish, 0))) -- under the broth; each good turn brings it up
		paint(m, colour(dish, 0))
		return
	end
	local iron, dark = T.Sea.Finds.Metal, T.Sea.Finds.Metal:Lerp(T.Color.Bg, 0.6)
	local top = f * V(0, S.Apex, 0)
	for _, turn in ipairs(S.Turned) do
		local foot = f * (ANG(0, rad(turn), 0) * V(0, 0, -S.Poles))
		rod(m, "Pole", foot, top + (top - foot).Unit * 0.5, 0.22, T.Sea.Finds.Wood, WOOD)
	end
	part(m, "Knot", V(0.3, 0.42, 0.42), CF(top - V(0, 0.12, 0)) * UP, T.Sea.Finds.Wood:Lerp(T.Color.Ink, 0.3), Enum.Material.Fabric, "Cylinder")
	rod(m, "Chain", top, f * V(0, S.Rim + 0.95, 0), 0.09, iron, METAL)
	for _, side in ipairs({ -1, 1 }) do rod(m, "Handle", f * V(0, S.Rim + 0.95, 0), f * V(side * S.Wide, S.Rim, 0), 0.08, iron, METAL) end
	-- the belly, narrower towards the fire
	for _, c in ipairs({ { 0.98, 0.2, 0.62 }, { 0.8, 0.22, 0.84 }, { 0.5, 0.42, 1 }, { 0.16, 0.3, 0.95 } }) do
		part(m, "Belly", V(c[2], S.Wide * 2 * c[3], S.Wide * 2 * c[3]), f * CF(0, S.Rim - c[1], 0) * UP, dark, METAL, "Cylinder")
	end
	for i = 1, 14 do
		part(m, "Lip", V(0.14, 0.16, S.Wide * 2 * math.sin(math.pi / 14) + 0.04), f * CF(0, S.Rim, 0) * ANG(0, i / 14 * 2 * math.pi, 0) * CF(S.Wide, 0, 0), iron, METAL)
	end
	broth(m, f, dish, 0, S.Wide * 1.9)
end
local function spit(m: Model, f: CFrame, dish: any)
	local big = dish.way == "feast" and 1.35 or 1
	local carved = SET.place(m, "Spit", f) ~= nil
	for _, side in ipairs(carved and {} or { -1, 1 }) do
		local foot = f * V(side * S.Forks, 0, 0)
		rod(m, "Fork", foot, f * V(side * S.Forks, S.Rim + 0.1, 0), 0.2, T.Sea.Finds.Wood, WOOD)
		for _, lean in ipairs({ -1, 1 }) do rod(m, "Prong", f * V(side * S.Forks, S.Rim, 0), f * V(side * S.Forks, S.Rim + 0.45, lean * 0.26), 0.13, T.Sea.Finds.Wood, WOOD) end
	end
	local bar = rod(m, "Bar", f * V(-S.Forks - 0.5, S.Rim + 0.2, 0), f * V(S.Forks + 0.5, S.Rim + 0.2, 0), 0.1, T.Sea.Finds.Metal, METAL)
	if carved then bar.Transparency = 1 end -- still the axis the roast turns round
	-- a joint tied on the bar: broad at the shoulder, two legs pressed along it
	local at, c = f * CF(0, S.Rim + 0.2, 0), colour(dish, 0)
	part(m, "Food", V(1.5, 0.95, 0.9) * big, at, c, FOOD, "Egg")
	part(m, "Food", V(0.95, 1.05, 1) * big, at * CF(-0.4 * big, 0.02, 0), c, FOOD, "Egg")
	for _, z in ipairs({ -1, 1 }) do
		part(m, "Food", V(0.95, 0.42, 0.4) * big, at * CF(0.62 * big, 0.06, z * 0.26 * big) * ANG(0, rad(z * 10), rad(-8)), c, FOOD, "Egg")
		part(m, "Bone", V(0.42, 0.13, 0.13) * big, at * CF(1.16 * big, -0.02, z * 0.33 * big) * ANG(0, rad(z * 10), rad(-8)), Color3.fromHex(S.Bone), FOOD, "Cylinder")
	end
	for _, x in ipairs({ { -0.66, 0.99 }, { -0.16, 1.03 }, { 0.4, 0.86 } }) do part(m, "String", V(0.07, x[2], x[2]) * big, at * CF(x[1] * big, 0.01, 0), Color3.fromHex(S.Bone), Enum.Material.Fabric, "Egg") end
	m:SetAttribute("Goal", at * V(0, 0.55 * big, 0))
	m:SetAttribute("Stir", 0.2)
	m:SetAttribute("Spit", true)
end

-- toward: where the cook sits. The camp takes it along when the fire goes out
function M.kitchen(camp: Instance, at: Vector3, toward: Vector3, dish: any, cook: Player?): Model
	local m = Instance.new("Model")
	m.Name = "Kitchen"
	local flat = (toward - at) * V(1, 0, 1)
	local f = CFrame.lookAt(at, at + (flat.Magnitude > 0.05 and flat or V(0, 0, -1)))
	if K.look(dish).spit then spit(m, f, dish) else hung(m, f, dish) end
	local goal = m:GetAttribute("Goal") :: Vector3
	local rest = goal + f.LookVector * 1.3 + V(0, 0.6, 0)
	if not SET.place(m, "Ladle", CF(goal), S.Carved.ladle) then
		rod(m, "Ladle", goal, rest, 0.11, T.Sea.Finds.Wood, WOOD)
		part(m, "Scoop", V(0.4, 0.26, 0.4), CF(goal), T.Sea.Finds.Metal, METAL, "Egg")
	end
	steam(m:FindFirstChild("Food") :: BasePart, S.Steam[1])
	m:SetAttribute("Turn", 0)
	m:SetAttribute("Cook", cook and cook.UserId or nil)
	CollectionService:AddTag(m, "CookPot")
	m.Parent = camp
	return m
end

-- one more good turn: deeper colour, more steam, and the next thing goes in
function M.season(m: Model, dish: any, n: number, of: number)
	local look = K.look(dish)
	local goal = m:GetAttribute("Goal") :: Vector3
	local c = colour(dish, n / of)
	paint(m, c)
	local stew = m:FindFirstChild("Stew") :: BasePart?
	if stew then -- up through the broth, most of it with the first turns
		local left = 1 - n / of
		stew.CFrame = CF(0, goal.Y + 0.02 * (1 - left) - S.Carved.sunk * left * left - stew:GetPivot().Position.Y, 0) * stew.CFrame
	end
	local e = m:FindFirstChild("Steam", true) :: ParticleEmitter?
	if e then
		e.Rate = S.Steam[1] + (S.Steam[2] - S.Steam[1]) * n / of
		e:Emit(6)
	end
	local put = look.puts[math.min(n, #look.puts)]
	if stew and S.Carved.has[put] then return end
	local what = S.In[put]
	for i = 1, look.spit and 5 or what.n do
		local a = (n * 1.7 + i) * 2.4 -- the golden angle: spread without rows
		local r = (look.spit and 0.3 or S.Wide * 0.72) * math.sqrt((i - 0.4) / what.n)
		local at = CF(goal) * ANG(0, a, 0) * CF(r, look.spit and 0.02 or 0.03, 0) * ANG(rad(12 * (i % 3 - 1)), a, rad(8))
		part(m, "Piece", V(what.size[1], what.size[2], what.size[3]) * (stew and S.Carved.piece or 1), at, Color3.fromHex(what.color or look.to):Lerp(T.Color.Ink, 0.08 * (i % 3)), FOOD, what.round and "Egg" or nil)
	end
end
-- the ladle is out of the cook's hand
function M.served(m: Model)
	for _, id in ipairs({ "Ladle", "Scoop" }) do
		local p = m:FindFirstChild(id)
		if p then p:Destroy() end
	end
end
function M.burnt(m: Model)
	paint(m, T.Color.Surface2)
	local e = m:FindFirstChild("Steam", true) :: ParticleEmitter?
	if e then e.Color, e.Rate = ColorSequence.new(T.Color.Fog), S.Steam[2] end
end

-- between both hands of somebody who sits; it goes with the body
function M.bowl(char: Instance, torso: BasePart, dish: any): Model
	local m = Instance.new("Model")
	m.Name = "MealBowl"
	local at = torso.CFrame * CF(S.Held[1], S.Held[2], S.Held[3]) * ANG(rad(S.Lean), 0, 0)
	local clay, food = Color3.fromHex(S.Clay), colour(dish, 1)
	local deep = S.Carved.meal
	if not SET.place(m, "Bowl", at) then
		deep = 0
		part(m, "Foot", V(0.16, 0.5, 0.5), at * CF(0, -0.2, 0) * UP, clay:Lerp(T.Color.Bg, 0.3), Enum.Material.Slate, "Cylinder")
		part(m, "Bowl", V(0.3, 0.84, 0.84), at * UP, clay, Enum.Material.Slate, "Cylinder")
	end
	local stew = SET.has("Bowl") and SET.place(m, "Stew", at * CF(0, 0.15 - deep + 0.03, 0), S.Carved.helping, veil(food))
	part(m, "Meal", V(0.05, 0.72, 0.72), at * CF(0, 0.15 - deep, 0) * UP, food, FOOD, "Cylinder")
	for i = 1, stew and 0 or 4 do part(m, "Piece", V(0.2, 0.13, 0.16), at * CF(0.2 * math.cos(i * 2.4), 0.19 - deep, 0.2 * math.sin(i * 2.4)) * ANG(0, i, 0.2), i == 4 and Color3.fromHex(S.In.herb.color) or food:Lerp(T.Color.Ink, 0.18), FOOD) end
	for _, p in ipairs(m:GetChildren()) do
		local b = p :: BasePart
		b.Massless, b.CastShadow = true, false
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = torso, b, b
		b.Anchored = false
	end
	steam(m:FindFirstChild("Meal") :: BasePart, S.Steam[1]).Size = NumberSequence.new(0.3, 0.8)
	m.Parent = char
	return m
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.CookService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: cooking at a campfire and eating: the turns of the pot, portions, the job Cooking, what a meal does, and the cards and job perks about food.
-- Dependencies: CookConfig (all rules and numbers), CookModels (the pot over the fire, bowls), CampService (fires), StanceService (who sits), CardEffects, ProgressionService, SkillService, GroupService through AbilityService (handed in by bind), ServerStorage hooks CountItem, TakeItem, GiveItem.
-- Public API: bind(A), over(hooks) -> hooks, request(player, a) -> ok, words, state (SkillRemote "cook": look, start, turn, take, eat, share); use(player, id) (GameServer.useItem); admin(player). CardRemote "Cooked" tells how a dish came out.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local K = require(Progression:WaitForChild("CookConfig")) :: any
local BODY = require(Progression:WaitForChild("BodyConfig")) :: any
local STANCE = require(ServerScriptService:WaitForChild("StanceService")) :: any
local CAMP = require(ServerScriptService:WaitForChild("CampService")) :: any
local MODELS = require(ServerScriptService:WaitForChild("CookModels")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any
local FEAR = require(ServerScriptService:WaitForChild("FearService")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any

type Fighter = any
type Dict = { [string]: any }
type Pot = { dish: any, times: number, turns: { number }, at: number, next: number, sum: number, wide: number, fire: any, flower: string?, done: boolean?, good: number, kitchen: any, char: any }

local M = {}
local A: any
local has = CARDS.has
local pots: { [Player]: Pot } = {}
local kept: { [Player]: { id: string, n: number } } = {} -- portions that did not fit in the bag
local eating: { [Player]: number } = {}
local askedAt: { [Player]: number } = {}
local tables: { [any]: { { player: Player, at: number } } } = setmetatable({}, { __mode = "k" }) :: any -- who ate at which fire
local random = Random.new()
function M.roll(): number return random:NextNumber() end -- the tests put their own here

local function hook(name: string, player: Player, ...): any
	local b = ServerStorage:FindFirstChild(name) :: any
	if not b then return nil end
	local ok, res = pcall(b.Invoke, b, player, ...)
	return ok and res or nil
end
local function count(player: Player, id: string): number return hook("CountItem", player, id) or 0 end
local function skills(): any return require(ServerScriptService:WaitForChild("SkillService")) end -- asked for late: it needs ProgressionService too
local function flowers(): any
	local folder = ReplicatedStorage:FindFirstChild("Alchemy")
	local list = folder and folder:FindFirstChild("AlchemyFlowers")
	return list and require(list) :: any or nil
end
local function now(): number return os.time() end
local function sits(f: Fighter): boolean
	local stance = STANCE.of(f)
	return stance == "sit" or stance == "lie"
end
local function on(): boolean return BODY.value("CookOn") == 1 end
local function of(player: Player): Fighter? return A and player.Character and A.of(player.Character) or nil end
local function perks(player: Player): Dict return { onePot = PROG.jobPerk(player, "One Pot") } end

---------------------------------------------------------------------------
-- What the window shows
---------------------------------------------------------------------------
local function mine(player: Player): { any }
	local b = PROG.data(player)
	local out = {}
	for _, m in ipairs(b and b.meals or {}) do if m.till > now() then table.insert(out, { id = m.id, left = m.till - now(), more = m.more }) end end
	return out
end
function M.state(player: Player): Dict
	local have: { [string]: number } = { Bone = count(player, "Bone") }
	for _, m in pairs(K.Meat) do have[m.raw] = count(player, m.raw) end
	local bag = {}
	for _, d in ipairs(K.List) do
		local n = count(player, d.id)
		if n > 0 then table.insert(bag, { id = d.id, n = n }) end
	end
	local list = flowers()
	local function n(id: string): number return count(player, id) end
	return {
		level = skills().level(player, "Cooking"), have = have, bag = bag, meals = mine(player), kept = kept[player],
		flowers = { stew = K.flower(K.Ways.stew, list, n), pot = K.flower(K.Ways.pot, list, n), bloom = K.flower(K.Ways.bloom, list, n), feast = K.flower(K.Ways.feast, list, n) },
		onePot = PROG.jobPerk(player, "One Pot") or nil, most = PROG.jobPerk(player, "Smoke House") and K.AtOnce.smoke or K.AtOnce.roast,
	}
end

---------------------------------------------------------------------------
-- The pot
---------------------------------------------------------------------------
local function put(player: Player, id: string, n: number)
	local left = hook("GiveItem", player, id, n)
	left = type(left) == "number" and left or n
	kept[player] = left > 0 and { id = id, n = left } or nil
end
-- a bowl in both hands for a while
local function hold(f: Fighter, d: any, seconds: number)
	local torso = f.char:FindFirstChild("UpperTorso")
	if not torso or f.char:FindFirstChild("MealBowl") then return end
	local bowl = MODELS.bowl(f.char, torso, d)
	f.char:SetAttribute("Hands", "bowl")
	A.later(seconds, function()
		bowl:Destroy()
		if f.char:GetAttribute("Hands") == "bowl" then f.char:SetAttribute("Hands", nil) end
	end)
end
-- who of the group sits by this fire
local function guests(f: Fighter, fire: any): { Fighter }
	local out = {}
	for _, g in ipairs(A.friends(f, K.Near * 2)) do
		if g ~= f and g.player and A.mates(f, g) and sits(g) and (g.root.Position - fire.at).Magnitude <= K.Near then table.insert(out, g) end
	end
	return out
end
local function hand(f: Fighter, g: Fighter, d: any): boolean
	if hook("GiveItem", g.player, d.id, 1) ~= 0 then return false end
	A.FX.say(g, ("%s hands you %s."):format(f.player:GetAttribute("CharacterName") or "Somebody", d.name))
	return true
end
-- the pot is off the fire: a portion for everybody of the group who sits here and has none yet, the last one always stays with the cook
local function serve(f: Fighter, p: Pot, n: number): (number, { Fighter })
	local holds = { f }
	for _, g in ipairs(guests(f, p.fire)) do
		if n > 1 and count(g.player, p.dish.id) == 0 and hand(f, g, p.dish) then n -= 1 end
		if count(g.player, p.dish.id) > 0 then table.insert(holds, g) end
	end
	return n, holds
end
local function finish(player: Player, p: Pot)
	if p.done then return end
	p.done = true
	if pots[player] == p then pots[player] = nil end
	local holds: { Fighter } = {}
	p.kitchen:SetAttribute("Turn", #p.turns + 1) -- the last time round: the ladle fills the bowls
	A.later(K.Scene.Scoop, function()
		if p.char:GetAttribute("Hands") == "ladle" then p.char:SetAttribute("Hands", nil) end
		MODELS.served(p.kitchen)
		for _, g in ipairs(holds) do if g.char.Parent and sits(g) then hold(g, p.dish, K.Scene.Hold) end end
	end)
	A.later(K.Scene.Scoop + K.Scene.Hold, function() p.kitchen:Destroy() end)
	if not player.Parent then return end
	local score = p.sum / #p.turns
	local how, n, share = K.result(p.dish, p.times, score, PROG.jobPerk(player, "Never Burnt"))
	if (p.dish.way == "pot" or p.dish.way == "feast") and PROG.jobPerk(player, "Leftovers") then n += K.Perks.Leftovers end
	if how == "scorched" then MODELS.burnt(p.kitchen) end
	local f = of(player)
	local made = n
	if f and not p.fire.out and sits(f) then n, holds = serve(f, p, n) end
	put(player, p.dish.id, n)
	skills().addXP(player, "Cooking", math.floor(p.dish.xp * p.times * share + 0.5))
	CARDS.send(player, "Cooked", { id = p.dish.id, how = how, n = made, kept = kept[player] and kept[player].n or nil })
end
-- a free place at the pot, as near as can be to where the cook sits now; nil when there is none, then the cook stays and the ladle moves alone
local function seat(f: Fighter, fire: any): Vector3?
	local S = K.Scene
	local out = A.flat(f.root.Position - fire.at)
	local from = out.Magnitude > 0.1 and out.Unit or Vector3.new(0, 0, 1)
	for _, turned in ipairs(S.Tries) do
		local a = math.rad(turned)
		local way = Vector3.new(from.X * math.cos(a) + from.Z * math.sin(a), 0, from.Z * math.cos(a) - from.X * math.sin(a))
		local at = Vector3.new(fire.at.X, f.root.Position.Y, fire.at.Z) + way * S.Seat
		local free = not A.wall(f.root.Position, at)
		if free then A.FX.each(function(g: Fighter) if g ~= f and (g.root.Position - at).Magnitude < S.Elbow then free = false end end) end
		if free then return at end
	end
	return nil
end
local function start(player: Player, a: Dict): (boolean, string?, Dict?)
	local f = of(player)
	local d = type(a.id) == "string" and K.Dishes[a.id]
	local times = tonumber(a.times) or 1
	if not f or not d or pots[player] then return false, nil, nil end
	if times ~= times then return false, nil, nil end
	times = d.way == "roast" and math.clamp(math.floor(times), 1, PROG.jobPerk(player, "Smoke House") and K.AtOnce.smoke or K.AtOnce.roast) or 1
	if kept[player] then return false, "First take what is still in the pot.", nil end
	if not sits(f) then return false, "Sit down by the fire first.", nil end
	if CARDS.fighting(player) then return false, "Not in a fight.", nil end
	local fire = CAMP.near(f.root.Position, K.Near)
	if not fire then return false, "You need a campfire.", nil end
	if fire.cooks and not fire.cooks.done then return false, "Somebody is cooking here already.", nil end
	local level = skills().level(player, "Cooking")
	if level < d.level then return false, ("Needs Cooking %d."):format(d.level), nil end
	if (d.way == "pot" or d.way == "feast") and fire.owner ~= player and not PROG.jobPerk(player, "Any Fire") then return false, "A pot this size needs your own fire.", nil end
	local needs = K.needs(d, times, perks(player))
	local way, flower = K.Ways[d.way], nil :: string?
	if way.flowers then
		flower = K.flower(way, flowers(), function(id: string): number return count(player, id) end)
		if not flower then return false, way.rare and "You need a rare bloom." or "You need a flower.", nil end
		table.insert(needs, { flower, way.flowers })
	end
	for _, need in ipairs(needs) do if count(player, need[1]) < need[2] then return false, "Something is missing.", nil end end
	-- all or nothing: what was taken goes back when a later piece is gone
	local taken: { { any } } = {}
	for _, need in ipairs(needs) do
		local got = hook("TakeItem", player, need[1], need[2]) or 0
		table.insert(taken, { need[1], got })
		if got < need[2] then
			for _, t in ipairs(taken) do if t[2] > 0 then hook("GiveItem", player, t[1], t[2]) end end
			return false, "Something is missing.", nil
		end
	end
	local p: Pot = {
		dish = d, times = times, turns = K.turns(d, level, M.roll), at = A.now(), next = 1, sum = 0,
		wide = has(f, "TasteItFirst") and K.Cards.TasteItFirst or 1, fire = fire, flower = flower, good = 0, char = f.char,
	}
	if fire.cooks then fire.cooks.kitchen:Destroy() end
	local old = f.char:FindFirstChild("MealBowl")
	if old then old:Destroy() end
	fire.cooks = p
	local spot = seat(f, fire)
	p.kitchen = MODELS.kitchen(fire.model, fire.at, spot or f.root.Position, d, player)
	if spot then f.char:SetAttribute("Hands", "ladle") end
	pots[player] = p
	A.later(p.turns[#p.turns] + K.Window.good * p.wide + K.Window.late + 0.1, function() finish(player, p) end)
	return true, nil, { turns = p.turns, wide = p.wide, id = d.id, flower = flower, fire = fire.at, seat = spot, kitchen = p.kitchen }
end
-- one press. The player's clock says when, the server's own clock how far that can be true
local function turn(player: Player, a: Dict): (boolean, string?, Dict?)
	local p = pots[player]
	local i, at = tonumber(a.i), tonumber(a.at)
	if not p or p.done or not i or not at or i ~= i or at ~= at or i < p.next or i > #p.turns or i % 1 ~= 0 then return false, nil, nil end
	local clock = A.now() - p.at
	if at > clock + 0.1 or at < clock - K.Window.late then at = clock end
	if at < p.turns[i] - K.Turn.ring then return false, nil, nil end -- its ring is not there yet
	p.next = i + 1
	local score = K.judge(at - p.turns[i], p.wide)
	p.sum += score
	if score > 0 then
		p.good += 1
		MODELS.season(p.kitchen, p.dish, p.good, #p.turns)
	end
	p.kitchen:SetAttribute("Turn", i) -- the ladle goes round for everybody who looks
	return true, nil, { score = score }
end

---------------------------------------------------------------------------
-- Eating
---------------------------------------------------------------------------
local function may(f: Fighter): (boolean, string?)
	if f.state == "dead" or f.state == "downed" then return false, nil end
	if CARDS.fighting(f.player) then return false, "Not in a fight." end
	if has(f, "PackedLunch") then return true, nil end
	if not sits(f) then return false, "Sit down to eat: hold C." end
	return true, nil
end
local function company(f: Fighter, fire: any)
	local list = tables[fire] or {}
	tables[fire] = list
	for i = #list, 1, -1 do if A.now() - list[i].at > K.Cards.LongTable.within or list[i].player == f.player then table.remove(list, i) end end
	table.insert(list, { player = f.player, at = A.now() })
	local group, card = {}, false
	for _, l in ipairs(list) do
		local g = of(l.player)
		if g and (g == f or A.mates(f, g)) then
			table.insert(group, g)
			card = card or has(g, "LongTable")
		end
	end
	if not card or #group < K.Cards.LongTable.people then return end
	for _, g in ipairs(group) do
		local b = PROG.data(g.player)
		local m = b and b.meals and b.meals[#b.meals]
		if m and m.till > now() and not m.long then
			m.long, m.more = true, m.more or {}
			for k, v in pairs(K.Cards.LongTable.bonus) do m.more[k] = (m.more[k] or 0) + v end
			PROG.publish(g.player)
			A.FX.say(g, "A long table: more for everyone.")
		end
	end
end
local function eaten(f: Fighter, d: any)
	local player, N = f.player, K.Cards
	local b = PROG.data(player)
	if not b then return end
	local fire = CAMP.near(f.root.Position, K.Near)
	local host = fire and of(fire.owner)
	local time, more, calm = d.time, {} :: { [string]: number }, nil :: boolean?
	if has(f, "SmallAppetite") then time *= N.SmallAppetite end
	if has(f, "IronStomach") then time *= N.IronStomach.time end
	if has(f, "MeatEater") and d.way == "roast" then time *= N.MeatEater end
	if has(f, "SecondHelping") then time *= N.SecondHelping end
	if host and has(host, "CompanyTable") then time *= N.CompanyTable end
	if host and has(host, "PetalsInThePot") and K.Ways[d.way].rare then more.Mana = N.Petals.mana end
	if host and has(host, "BoneBroth") and d.way == "broth" then calm = true end
	if has(f, "YouAreWhatYouAte") then for k, v in pairs((d.meat and N.Gift[d.meat] or {}) :: { [string]: number }) do more[k] = (more[k] or 0) + v end end
	local old = {}
	for _, m in ipairs(b.meals or {}) do if m.till > now() and m.id ~= d.id then table.insert(old, m) end end
	while #old >= (has(f, "SecondHelping") and K.Most or 1) do table.remove(old, 1) end
	table.insert(old, { id = d.id, till = now() + math.floor(time), more = next(more) and more or nil, calm = calm })
	b.meals = old
	local hour = game:GetService("Lighting").ClockTime
	if has(f, "GoodMorning") and hour >= N.GoodMorning.from and hour <= N.GoodMorning.to then A.mod(f, "GoodMorning", N.GoodMorning.time, {}) end
	PROG.publish(player)
	f.hum.Health = math.min(f.hum.MaxHealth, f.hum.Health + K.Eat.health * (has(f, "IronStomach") and N.IronStomach.health or 1))
	A.FX.say(f, ("%s, for %d minutes."):format(K.tell(K.bonus({ old[#old] }, now())), math.floor(time / 60 + 0.5)))
	if fire then company(f, fire) end
end
local function eat(player: Player, id: any): (boolean, string?, Dict?)
	local f = of(player)
	local d = type(id) == "string" and K.Dishes[id]
	if not f or not d or eating[player] then return false, nil, nil end
	if not on() then return false, "Cooking is switched off.", nil end
	if has(f, "MeatEater") and d.way == "broth" then return false, "There is no meat in it.", nil end
	local ok, words = may(f)
	if not ok then return false, words, nil end
	if count(player, d.id) < 1 then return false, nil, nil end
	local this = A.now()
	eating[player] = this
	if sits(f) and not pots[player] then hold(f, d, K.Eat.time + 1) end
	A.later(K.Eat.time, function()
		if eating[player] ~= this then return end
		eating[player] = nil
		if of(player) ~= f or not may(f) then return end
		if (hook("TakeItem", player, d.id, 1) or 0) < 1 then return end -- paid for only when it is eaten
		eaten(f, d)
		CARDS.send(player, "Ate", { id = d.id })
	end)
	return true, nil, nil
end
function M.use(player: Player, id: string): string? -- the bag's Use button
	local ok, words = eat(player, id)
	return not ok and words or nil
end
-- one portion for everybody of your group who sits by this fire
local function share(player: Player, id: any): (boolean, string?, Dict?)
	local f = of(player)
	local d = type(id) == "string" and K.Dishes[id]
	local fire = f and CAMP.near(f.root.Position, K.Near)
	if not f or not d or not fire then return false, "You need a campfire.", nil end
	local n = 0
	for _, g in ipairs(guests(f, fire)) do
		if count(player, d.id) > 0 and (hook("TakeItem", player, d.id, 1) or 0) == 1 then
			if hand(f, g, d) then
				n += 1
				hold(g, d, K.Scene.Hold)
			else
				hook("GiveItem", player, d.id, 1)
			end
		end
	end
	return n > 0, n > 0 and ("%d shared."):format(n) or "Nobody of your group sits by this fire.", nil
end

local does: { [string]: (Player, Dict) -> (boolean, string?, Dict?) } = {
	look = function() return true, nil, nil end,
	start = start,
	eat = function(player, a) return eat(player, a.id) end,
	share = function(player, a) return share(player, a.id) end,
	take = function(player)
		local k = kept[player]
		if not k then return false, nil, nil end
		put(player, k.id, k.n)
		return kept[player] == nil, kept[player] and "Your bag is full." or nil, nil
	end,
}
function M.request(player: Player, a: any): (boolean, string?, Dict?)
	if type(a) ~= "table" or not A then return false, nil, nil end
	if not on() then return false, "Cooking is switched off.", nil end
	if a.op == "turn" then return turn(player, a) end
	local op = type(a.op) == "string" and does[a.op]
	if not op or A.now() - (askedAt[player] or -math.huge) < 0.2 then return false, nil, nil end
	askedAt[player] = A.now()
	local ok, words, extra = op(player, a)
	local s = M.state(player)
	s.pot = extra
	return ok, words, s
end

---------------------------------------------------------------------------
-- In the fight and on the road
---------------------------------------------------------------------------
function M.bind(api: any)
	A = api
	function A.breakfast(f: Fighter): number return A.has(f, "GoodMorning") and K.Cards.GoodMorning.run or 1 end -- StaminaService asks
	local chance = CARDS.woundChance
	function CARDS.woundChance(attacker: any, target: any, blow: string?, c: number): number
		c = chance(attacker, target, blow, c)
		local g = target and A.of(target)
		local player = g and g.player
		local b = player and PROG.data(player)
		for _, m in ipairs(b and b.meals or {}) do if m.calm and m.till > now() then return c * K.Cards.BoneBroth.less end end
		return c
	end
	function A.CardDeeds.Keyed.PepperInTheEyes(f: Fighter, way: Vector3): boolean
		local P, best, least = K.Cards.Pepper, nil, math.huge
		for _, g in ipairs(A.near(f, f.root.Position, P.studs)) do
			local to = A.flat(g.root.Position - f.root.Position)
			if g.player and not A.gentle(f, g) and to.Magnitude > 0.05 and to.Unit:Dot(A.flat(way).Unit) >= P.toward and to.Magnitude < least then best, least = g, to.Magnitude end
		end
		if not best then
			A.FX.say(f, "Nobody in front of you.")
			return false
		end
		FEAR.blind(best, "Dark")
		A.show(f.root.Position, "Smoke", { at = best.root.Position, radius = 2, time = 0.6 })
		return true
	end
end
function M.over(hooks: any): any
	local o = setmetatable({}, { __index = hooks })
	local looked: { [Fighter]: number } = setmetatable({}, { __mode = "k" }) :: any
	function o.tick(f: Fighter)
		hooks.tick(f)
		local player = f.player
		if not player or A.now() < (looked[f] or 0) then return end
		looked[f] = A.now() + 1
		local p = pots[player]
		if p and (not sits(f) or p.fire.out) then finish(player, p) end -- who walks away from the pot gets what is in it
		local b = PROG.data(player)
		if not (b and b.meals) then return end
		local gone = false
		for i = #b.meals, 1, -1 do
			if b.meals[i].till <= now() then
				table.remove(b.meals, i)
				gone = true
			end
		end
		if #b.meals == 0 then b.meals = nil end
		if gone then
			PROG.publish(player)
			A.FX.say(f, "Your meal has worn off.")
		end
	end
	return o
end

-- F2, tab Fighter, row Cooking: everything a pot can ask for
function M.admin(player: Player): (boolean, string)
	for _, m in pairs(K.Meat) do hook("GiveItem", player, m.raw, 12) end
	hook("GiveItem", player, "Bone", 12)
	local list = flowers()
	for _, grade in ipairs({ "Common", "Superior" }) do
		for _, id in ipairs(list and list.Order or {}) do
			if list[id].grade == grade then
				hook("GiveItem", player, id, 8)
				break
			end
		end
	end
	return true, "Meat, bones and flowers. Sit by a fire and hold C."
end

Players.PlayerRemoving:Connect(function(player: Player)
	pots[player], kept[player], eating[player], askedAt[player] = nil, nil, nil, nil
end)

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.CookScene', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what moves while somebody cooks, on every client near a fire: the ladle follows the cook's hand and goes round, the roast turns on its bar, the pot hisses; the light of every campfire flickers. Also the camera over the cook's shoulder.
-- Dependencies: CookConfig (View), CampConfig (Fire; tag "CampFlames": CampModels), QualityService, StancePoses (the arm), CookModels (tag "CookPot"; attributes Goal, Stir, Spit, Turn, Cook; parts Ladle, Scoop, Food, Bone, String, Piece).
-- Public API: watch(); stir(kitchen) (at once for who pressed; the others see it through the attribute Turn); hiss(kitchen); look(fire, seat) -> release() (the camera), pull(far).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Folder = ReplicatedStorage:WaitForChild("Progression")
local V = (require(Folder:WaitForChild("CookConfig")) :: any).View
local CAMP = require(Folder:WaitForChild("CampConfig")) :: any
local FIRE = CAMP.Fire
local QUALITY = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local POSES = require(Folder:WaitForChild("StancePoses")) :: any

type Kitchen = { m: Model, goal: Vector3, wide: number, spit: boolean, turned: number, toward: number, rest: { [BasePart]: CFrame }, at: number, conns: { RBXScriptConnection } }

local M = {}
local pots: { [Model]: Kitchen } = {}
local frame: RBXScriptConnection? = nil
local TURNS = { Food = true, Bone = true, String = true, Piece = true }

local function cook(k: Kitchen): Model?
	local id = k.m:GetAttribute("Cook")
	local p = id and Players:GetPlayerByUserId(id :: number)
	local char = p and p.Character
	return char and char:GetAttribute("Hands") == "ladle" and char or nil
end
local function ladle(k: Kitchen, char: Model?)
	local rod, scoop = k.m:FindFirstChild("Ladle") :: BasePart?, k.m:FindFirstChild("Scoop") :: BasePart?
	if not rod then return end
	local hand = char and char:FindFirstChild("RightHand") :: BasePart?
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local right, back = Vector3.xAxis, Vector3.zAxis
	if root then right, back = root.CFrame.RightVector, -root.CFrame.LookVector end
	local a = 0
	if char then a = POSES.stirred(char) else
		local t = math.clamp((os.clock() - k.at) / V.Stir, 0, 1)
		a = t * t * (3 - 2 * t) * 2 * math.pi
	end
	local low = k.goal + right * math.cos(a) * k.wide + back * math.sin(a) * k.wide - Vector3.new(0, V.Dip, 0)
	local top = hand and hand.CFrame * Vector3.new(0, -0.15, 0) or k.goal + back * 1.3 + Vector3.new(0, 0.7, 0)
	local way = top - low
	if way.Magnitude < 0.1 or way.Magnitude > V.Longest then return end -- the cook sits elsewhere or has gone
	local long = way.Magnitude + V.Past
	if not scoop then -- the carved ladle is one piece: its origin is the scoop, the stem goes up
		rod.CFrame = CFrame.lookAt(low, top) * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.new(-rod.PivotOffset.Position)
		return
	end
	rod.Size = Vector3.new(long, rod.Size.Y, rod.Size.Z)
	rod.CFrame = CFrame.lookAt(low + way.Unit * long / 2, low + way.Unit * (long + 1)) * CFrame.Angles(0, math.rad(90), 0)
	scoop.CFrame = CFrame.new(low)
end
local function roast(k: Kitchen, dt: number)
	if k.turned == k.toward and next(k.rest) then return end
	k.turned = math.abs(k.toward - k.turned) < 0.01 and k.toward or k.turned + (k.toward - k.turned) * (1 - math.exp(-dt * 5))
	local bar = k.m:FindFirstChild("Bar") :: BasePart?
	if not bar then return end
	local axis = bar.CFrame
	for _, p in ipairs(k.m:GetChildren()) do
		if p:IsA("BasePart") and TURNS[p.Name] then
			if not k.rest[p] then k.rest[p] = CFrame.Angles(-k.turned, 0, 0) * axis:ToObjectSpace(p.CFrame) end
			p.CFrame = axis * CFrame.Angles(k.turned, 0, 0) * k.rest[p]
		end
	end
end
local function step(dt: number)
	local cam = workspace.CurrentCamera
	for m, k in pairs(pots) do
		if cam and (cam.CFrame.Position - k.goal).Magnitude <= V.Far then
			ladle(k, cook(k))
			if k.spit then roast(k, dt) end
		end
	end
end
function M.stir(m: Model?)
	local k = m and pots[m]
	if not k or os.clock() - k.at < V.Stir * 0.6 then return end -- the server tells the cook what the cook already saw
	k.at = os.clock()
	k.toward += math.pi
	local char = cook(k)
	if char then POSES.stir(char) end
end
function M.hiss(m: Model?)
	local food = m and m:FindFirstChild("Food")
	if not food then return end
	local s = food:FindFirstChild("Hiss") :: Sound?
	if not s then
		local new = Instance.new("Sound")
		new.Name, new.SoundId, new.Volume, new.PlaybackSpeed, new.RollOffMaxDistance, new.Parent = "Hiss", V.Hiss.id, V.Hiss.volume, V.Hiss.speed, V.Far, food
		s = new
	end
	(s :: Sound):Play()
end
local function add(x: Instance)
	local goal = x:GetAttribute("Goal")
	if not x:IsA("Model") or not x:IsDescendantOf(workspace) or typeof(goal) ~= "Vector3" or pots[x] then return end
	local k: Kitchen = { m = x, goal = goal :: Vector3, wide = x:GetAttribute("Stir") :: number? or 0.3, spit = x:GetAttribute("Spit") == true, turned = 0, toward = 0, rest = {}, at = -math.huge, conns = {} }
	pots[x] = k
	table.insert(k.conns, x:GetAttributeChangedSignal("Turn"):Connect(function() M.stir(x) end))
	table.insert(k.conns, x.ChildAdded:Connect(function(p) if k.spit and p:IsA("BasePart") and TURNS[p.Name] then k.rest[p] = CFrame.Angles(-k.turned, 0, 0) * ((x:FindFirstChild("Bar") :: BasePart).CFrame:ToObjectSpace(p.CFrame)) end end))
	frame = frame or RunService.RenderStepped:Connect(step)
end
local function remove(x: Instance)
	local k = pots[x :: Model]
	if not k then return end
	for _, c in ipairs(k.conns) do c:Disconnect() end
	pots[x :: Model] = nil
	if frame and not next(pots) then
		frame:Disconnect()
		frame = nil
	end
end
---------------------------------------------------------------------------
-- Every campfire near you lives: flames, sparks, smoke, and two slow beats on its lamp that never meet (the engine
-- runs them, no frame of ours). Far away only the lamp burns
---------------------------------------------------------------------------
type Fire = { lamp: PointLight, shown: number, beats: { Tween } }
local fires: { [BasePart]: Fire } = {}
local looking = false
local function still(f: Fire)
	for _, t in ipairs(f.beats) do t:Cancel() end
	f.beats = {}
	f.lamp.Brightness, f.lamp.Range = FIRE.power, CAMP.Light
end
-- level: of the quality, or -1 for a fire too far away
local function show(core: BasePart, f: Fire, level: number)
	if f.shown == level then return end
	f.shown = level
	for _, name in ipairs({ "Flame", "Sparks", "Smoke" }) do
		local e = core:FindFirstChild(name) :: ParticleEmitter?
		if e then
			e.Enabled = level >= (name == "Smoke" and 2 or 0)
			e.Rate = FIRE[name].rate * (name == "Smoke" and 1 or FIRE.Share[math.max(level, 0)] or 1)
		end
	end
	still(f)
	if level < 1 then return end
	local F = FIRE.Flicker
	local function beat(seconds: number, goal: { [string]: any })
		local t = TweenService:Create(f.lamp, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), goal)
		t:Play()
		table.insert(f.beats, t)
	end
	beat(F.every, { Brightness = FIRE.power * (1 - F.power) })
	beat(F.beat, { Range = CAMP.Light * (1 - F.reach) })
end
local function tend()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye, level = cam.CFrame.Position, QUALITY.GetLevel()
	for core, f in pairs(fires) do
		local far = (core.Position - eye).Magnitude
		-- a little slack, so that nobody at the edge sees it start and stop
		show(core, f, far <= FIRE.Far + (f.shown >= 0 and FIRE.Slack or 0) and level or -1)
	end
end
local function dies(core: Instance)
	local f = fires[core :: BasePart]
	if f then still(f) end
	fires[core :: BasePart] = nil
end
local function lives(core: Instance)
	local lamp = core:WaitForChild("PointLight", 5) :: PointLight?
	if not (lamp and core:IsA("BasePart") and core.Parent) or fires[core] then return end
	fires[core] = { lamp = lamp, shown = -2, beats = {} }
	tend()
	if looking then return end
	looking = true
	task.spawn(function() -- only while there is a fire anywhere
		while next(fires) do
			task.wait(FIRE.Look)
			tend()
		end
		looking = false
	end)
end
function M.watch()
	CollectionService:GetInstanceAddedSignal("CampFlames"):Connect(lives)
	CollectionService:GetInstanceRemovedSignal("CampFlames"):Connect(dies)
	QUALITY.OnChanged(tend)
	for _, x in ipairs(CollectionService:GetTagged("CampFlames")) do task.spawn(lives, x) end
	CollectionService:GetInstanceAddedSignal("CookPot"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("CookPot"):Connect(remove)
	for _, x in ipairs(CollectionService:GetTagged("CookPot")) do add(x) end
end

---------------------------------------------------------------------------
-- The camera: over the right shoulder, the pot in the middle, whoever sits across from you behind it
---------------------------------------------------------------------------
local held: { cam: Camera, kind: Enum.CameraType, fov: number, from: CFrame, to: CFrame, t: number, conn: RBXScriptConnection }? = nil
function M.release()
	local h = held
	held = nil
	if not h then return end
	h.conn:Disconnect()
	if h.cam.CameraType == Enum.CameraType.Scriptable then h.cam.CameraType, h.cam.FieldOfView = h.kind, h.fov end -- unless a menu has taken it since
end
-- fire: on the ground; seat: where the cook's root is
function M.look(fire: Vector3, seat: Vector3, skip: { Instance })
	M.release()
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType == Enum.CameraType.Scriptable then return end
	local out = (seat - fire) * Vector3.new(1, 0, 1)
	if out.Magnitude < 0.1 then return end
	local way = out.Unit
	local right = Vector3.new(way.Z, 0, -way.X) -- of somebody who looks at the fire
	local at = fire + Vector3.new(0, V.At, 0) + right * V.Beside
	local eye = fire + way * (out.Magnitude + V.Behind) + right * V.Right + Vector3.new(0, V.Up, 0)
	local rules = RaycastParams.new()
	rules.FilterType, rules.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, skip
	local hit = workspace:Raycast(at, eye - at, rules)
	if hit then eye = at + (eye - at).Unit * math.max(V.Least, (hit.Position - at).Magnitude - 0.5) end
	local h: any = { cam = cam, kind = cam.CameraType, fov = cam.FieldOfView, from = cam.CFrame, to = CFrame.lookAt(eye, at), t = 0 }
	cam.CameraType = Enum.CameraType.Scriptable
	h.conn = RunService.RenderStepped:Connect(function(dt: number)
		if cam.CameraType ~= Enum.CameraType.Scriptable then return M.release() end
		if h.t >= 1 then return end
		h.t = math.min(1, h.t + dt / V.Ease)
		local w = h.t * h.t * (3 - 2 * h.t)
		cam.CFrame, cam.FieldOfView = h.from:Lerp(h.to, w), cam.FieldOfView + (V.Fov - cam.FieldOfView) * w
	end)
	held = h
end
-- a little further back, for the moment when the bowls go round
function M.pull(far: number)
	local h = held
	if h then h.from, h.to, h.t = h.cam.CFrame, h.to * CFrame.new(0, far * 0.25, far), 0 end
end

return M
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.CookClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: cooking: the window with the dishes and your bag, and the turning of the pot over the fire: a ring closes round the real pot, press as it meets the rim.
-- Dependencies: CookService (SkillRemote "cook"; CardRemote "Cooked", "Ate"), CookConfig, CookScene (ladle, hiss, camera), ElysiumUI, ItemData; BodyClient opens the window through _G.CookUI (hold the crouch key while you sit by a fire).
-- Public API: _G.CookUI.near() -> boolean, _G.CookUI.open().

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer :: Player
local K = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CookConfig")) :: any
local SCENE = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CookScene")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent
local Col = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local CUT, CENTRE = Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Center

local CFG = { Window = { 480, 800 }, Order = 30, Line = 64, Icon = 60, Ahead = 2, Missing = 6, Button = { 86, 44 }, Touch = { 102, 62 }, Pot = 260, Phone = 1.22, Words = 1.45, Wide = 2, Dot = 18, Shown = 4.5, Late = 4 } -- Pot: the rim at 1080p; Phone: how much larger it is there, Words: the plate under it once more
type Dict = { [string]: any }

local function itemName(id: string): string
	local def = ITEMS.Items and ITEMS.Items[id]
	return def and def.name or id
end
local function near(): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camps = workspace:FindFirstChild("Camps")
	if not root or not camps then return false end
	for _, m in ipairs(camps:GetChildren()) do
		if m:IsA("Model") and m.Name == "Campfire" and (m:GetPivot().Position - root.Position).Magnitude <= K.Near then return true end
	end
	return false
end
-- on a phone the 1080p design is drawn at half size: what a finger has to hit gets its size back
local function finger(screen: any): number
	local scale = screen:FindFirstChildOfClass("UIScale")
	return UI.isTouch() and math.clamp(1 / (scale and scale.Scale or 1), 1, 2) or 1
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumCook", CFG.Order)
gui.Enabled = false
local window = UI.panel({ Name = "Cook", Size = off(CFG.Window[1], CFG.Window[2]), Visible = false, Parent = root })
local dock = UI.dock(window, "right", CFG.Window[1], CFG.Window[2])
UI.padding(window, 18, 22)
UI.text("WindowTitle", "Cooking", { Size = U(1, -100, 0, 28), Parent = window })
local notice = UI.text("Small", "", { Name = "Notice", Position = off(0, 32), Size = U(1, -100, 0, 18), TextTruncate = CUT, Parent = window })
local windowScale = UI.new("UIScale", { Parent = window })
local open = false
local state: Dict? = nil
local asking = false
local setOpen: (boolean) -> ()
local render: () -> ()
local begin: (Dict) -> ()
local close = UI.button("Close", function() setOpen(false) end, { AnchorPoint = V2(1, 0), Position = U(1, 0, 0, -6), Size = off(88, 44), Parent = window })
local page = UI.new("ScrollingFrame", {
	Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0, Position = off(0, 58), Size = U(1, 0, 1, -58), CanvasSize = U(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Rule, Parent = window,
})
UI.list(page, 6)
UI.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), Parent = page }) -- room for the edges

local function fit()
	local s = finger(root)
	local cam = workspace.CurrentCamera
	local own = root:FindFirstChildOfClass("UIScale")
	local high = (cam and cam.ViewportSize.Y or 1080) / (own and own.Scale or 1) / s
	windowScale.Scale = s
	window.Size = off(CFG.Window[1], math.min(CFG.Window[2], high - 2 * UI.Size.HudMargin / s))
end
local said = 0
local function minutes(seconds: number): string
	local n = math.max(1, math.floor(seconds / 60 + 0.5))
	return UI.isTouch() and n .. " min" or n == 1 and "1 minute" or n .. " minutes"
end
-- the line under the title: your level, and the meal you have in you
local function rest(): string
	if not state then return "" end
	local out = { ("Level %d"):format(state.level) }
	for _, m in ipairs(state.meals) do table.insert(out, ("%s, %s"):format(itemName(m.id), minutes(m.left))) end
	return table.concat(out, "  ·  ")
end
local function say(words: string, bad: boolean?)
	if not open then return UI.toast("Cooking", words, nil, bad and "warn" or nil, 4) end
	said += 1
	local this = said
	notice.Text, notice.TextColor3 = words, bad and Col.Alarm or Col.Ink
	task.delay(5, function() if said == this then notice.Text, notice.TextColor3 = rest(), Col.InkSoft end end)
end
local function ask(op: string, more: Dict?)
	if asking then return end
	asking = true
	local a: Dict = { op = op }
	for k, v in pairs(more or {}) do a[k] = v end
	task.spawn(function()
		local sent, ok, words, now = pcall(function(): (any, any, any) return skills:InvokeServer("cook", a) end)
		asking = false
		if not sent then return end
		if now then
			state = now
			if open then
				if notice.Text == "" or op == "look" then notice.Text, notice.TextColor3 = rest(), Col.InkSoft end
				render()
			end
		end
		if words then say(words, not ok) end
		if ok and op == "start" and now and now.pot then begin(now.pot) end
	end)
end

local order = 0
local function nextO(): number order += 1 return order end
local function heading(words: string) UI.text("Eyebrow", words, { Size = U(1, -8, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = nextO(), Parent = page }) end
local function prose(words: string) UI.text("Small", words, { Size = U(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = nextO(), Parent = page }) end
type Act = { text: string, run: () -> (), primary: boolean? }
-- one dish: its picture, its name, one or two words under it, and what you can do
local function line(id: string, name: string, first: string, second: string?, acts: { Act }, missing: boolean?)
	local b = UI.isTouch() and CFG.Touch or CFG.Button
	local step = b[1] + 6
	local f = UI.panel({ Size = U(1, -8, 0, second and CFG.Line + 16 or math.max(CFG.Line, b[2] + 8)), LayoutOrder = nextO(), Parent = page }, { raised = true })
	local well = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = V2(0, 0.5), Position = U(0, 8, 0.5, 0), Size = off(CFG.Icon, CFG.Icon), Parent = f })
	local def = ITEMS.Items and ITEMS.Items[id]
	if def then UI.itemIcon(def, well) end
	local wide = -(CFG.Icon + 24 + #acts * step)
	local x = CFG.Icon + 18
	local tint = missing and Col.InkSoft or nil
	UI.text("CardTitle", name, { Position = off(x, 9), Size = U(1, wide, 0, 20), TextTruncate = CUT, TextColor3 = tint or Col.Ink, Parent = f })
	UI.text("Small", first, { Position = off(x, 32), Size = U(1, wide, 0, 16), TextTruncate = CUT, TextColor3 = missing and Col.Alarm or Col.InkSoft, Parent = f })
	if second then UI.text("Small", second, { Position = off(x, 50), Size = U(1, wide, 0, 16), TextTruncate = CUT, Parent = f }) end
	for i, a in ipairs(acts) do
		UI.button(a.text, a.run, { AnchorPoint = V2(1, 0.5), Position = U(1, -6 - (#acts - i) * step, 0.5, 0), Size = off(b[1], b[2]), Parent = f }, a.primary and "primary" or nil)
	end
end
-- what a dish needs, in words; how often there is enough for it; and what is missing
local function needs(s: Dict, d: any): (string, number, string)
	local parts, often, lacks = {}, math.huge, {}
	for _, n in ipairs(K.needs(d, 1, { onePot = s.onePot })) do
		local short = n[2] - (s.have[n[1]] or 0)
		table.insert(parts, ("%d %s"):format(n[2], itemName(n[1])))
		if short > 0 then table.insert(lacks, ("%d %s"):format(short, itemName(n[1]))) end
		often = math.min(often, math.floor((s.have[n[1]] or 0) / n[2]))
	end
	local way = K.Ways[d.way]
	if way.flowers then
		local id = s.flowers[d.way == "broth" and "stew" or d.way]
		local words = ("%d %s"):format(way.flowers, id and itemName(id) or way.rare and "rare bloom" or (way.flowers == 1 and "flower" or "flowers"))
		table.insert(parts, words)
		if not id then
			often = 0
			table.insert(lacks, words)
		end
	end
	return table.concat(parts, ", "), often, table.concat(lacks, ", ")
end
function render()
	if not open then return end
	for _, x in ipairs(page:GetChildren()) do if x:IsA("GuiObject") then x:Destroy() end end
	order = 0
	local s = state
	if not s then return end
	if s.kept then
		heading("Still in the pot")
		line(s.kept.id, itemName(s.kept.id), ("%d did not fit in your bag"):format(s.kept.n), nil, { { text = "Take", run = function() ask("take") end, primary = true } })
	end
	local ready, short, later = {}, {}, {}
	for _, d in ipairs(K.List) do
		local words, often, lacks = needs(s, d)
		table.insert(d.level > s.level and later or often > 0 and ready or short, { d = d, words = words, often = often, lacks = lacks })
	end
	heading(#ready > 0 and "You can cook" or "Nothing to cook yet")
	if #ready == 0 then prose("Hunters bring meat and bones, flowers grow in every region. Both are sold at the market.") end
	for i = #ready, 1, -1 do -- the best you can make stands first
		local r = ready[i]
		local d = r.d
		local times = d.way == "roast" and math.min(s.most, r.often) or 1
		local n = d.makes * times
		line(d.id, n > 1 and ("%s x%d"):format(d.name, n) or d.name, r.words .. (times > 1 and (" each") or ""), ("%s, %s"):format(K.tell(d.bonus, true), minutes(d.time)), {
			{ text = "Cook", run = function() ask("start", { id = d.id, times = times }) end, primary = i == #ready },
		})
	end
	if #s.bag > 0 then
		heading("In your bag")
		for _, b in ipairs(s.bag) do
			local d = K.Dishes[b.id]
			line(b.id, ("%s x%d"):format(d.name, b.n), K.tell(d.bonus, true), nil, {
				{ text = "Share", run = function() ask("share", { id = b.id }) end }, { text = "Eat", run = function() ask("eat", { id = b.id }) say("You start to eat.") end },
			})
		end
		prose("Share hands one to everybody of your group who sits by this fire.")
	end
	if #short > 0 then heading("You know how, but something is missing") end
	for i = #short, math.max(1, #short - CFG.Missing + 1), -1 do
		local d = short[i].d
		line(d.id, d.name, "Missing: " .. short[i].lacks, ("%s, %s"):format(K.tell(d.bonus, true), minutes(d.time)), {}, true)
	end
	if #later > 0 then heading("Later") end
	for i = 1, math.min(CFG.Ahead, #later) do
		local d = later[i].d
		line(d.id, d.name, ("At level %d"):format(d.level), ("%s, %s"):format(K.tell(d.bonus, true), minutes(d.time)), {})
	end
	if UI.isGamepad() then UI.select(close) end
end
function setOpen(on: boolean)
	if on == open or on and (player:GetAttribute("CharacterName") == nil or UI.anyOverlay("Cook")) then return end
	open = on
	UI.setOverlay("Cook", on)
	if on then
		gui.Enabled = true
		fit()
		state = nil
		notice.Text = ""
		render()
		dock.show()
		ask("look")
	else
		dock.hide()
		if UI.isGamepad() then UI.clearSelection() end
		task.delay(UI.dur(UI.Motion.Panel) + 0.05, function() if not open then gui.Enabled = false end end)
	end
end
game:GetService("UserInputService").InputBegan:Connect(function(input)
	if open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then setOpen(false) end
end)
player:GetAttributeChangedSignal("CharacterName"):Connect(function() if player:GetAttribute("CharacterName") == nil then setOpen(false) end end)

---------------------------------------------------------------------------
-- The pot: it hangs over the fire in the world. On the screen only a rim round it, a ring that closes, and a dot for every turn
---------------------------------------------------------------------------
local hud, hudGui = UI.screen("CookHUD", CFG.Order - 1)
hudGui.Enabled = false
local board = UI.new("Frame", { Name = "Pot", BackgroundTransparency = 1, AnchorPoint = V2(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = off(CFG.Pot, CFG.Pot), Visible = false, ZIndex = 2, Parent = hud })
local boardScale = UI.new("UIScale", { Parent = board })
-- anywhere on the screen counts, also where the phone has its own buttons
local anywhere = UI.new("TextButton", { Name = "Anywhere", BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, Size = UDim2.fromScale(1, 1), Visible = false, Parent = hud })
local function round(size: number, props: Dict): any
	props.AnchorPoint, props.Position, props.Size, props.BorderSizePixel, props.BackgroundTransparency, props.Parent = V2(0.5, 0.5), UDim2.fromScale(0.5, 0.5), off(size, size), 0, 1, board
	local f = UI.new("Frame", props)
	UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
	return f
end
local glow = UI.stroke(round(CFG.Pot, { Name = "Glow" }), Col.Ink, 16) -- lights up as the two meet
glow.Transparency = 1
local rim = UI.stroke(round(CFG.Pot, { Name = "Rim" }), Col.Ink, 4)
local ring = round(CFG.Pot, { Name = "Ring", Visible = false })
local ringLine = UI.stroke(ring, Col.Wine, 7)
-- under the rim: the turns, the dish, what the last turn was
local foot = UI.new("Frame", { Name = "Foot", BackgroundTransparency = 1, AnchorPoint = V2(0.5, 0), Position = U(0.5, 0, 1, 16), Size = off(300, 94), Parent = board })
local footScale = UI.new("UIScale", { Parent = foot })
UI.panel({ Name = "Plate", Size = UDim2.fromScale(1, 1), Parent = foot }, { plate = true })
local dots = UI.new("Frame", { Name = "Turns", BackgroundTransparency = 1, Position = off(0, 8), Size = U(1, 0, 0, 26), Parent = foot })
local name = UI.text("CardTitle", "", { Name = "Name", Position = off(0, 38), Size = U(1, 0, 0, 22), TextXAlignment = CENTRE, Parent = foot })
local word = UI.text("Body", "", { Name = "Word", Position = off(0, 62), Size = U(1, 0, 0, 22), TextXAlignment = CENTRE, Parent = foot })
UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = dots })

local buzzer: any = nil
local function buzz()
	if not buzzer then
		local made, h = pcall(function() return Instance.new("HapticEffect" :: any) :: any end)
		if not made then return end
		buzzer = h
		h.Type = (Enum :: any).HapticEffectType.UIClick
		h.Parent = workspace
	end
	pcall(function() buzzer:Play() end)
end

local KEYS = "CookTurn"
local pot: Dict? = nil
local frame: RBXScriptConnection? = nil
local function stop()
	if frame then frame:Disconnect() end
	frame = nil
	ring.Visible, anywhere.Visible, glow.Transparency = false, false, 1
	ContextActionService:UnbindAction(KEYS)
end
local function mark(p: Dict, i: number, score: number)
	local d = p.dots[i]
	local good = score > 0
	d.dot.BackgroundColor3, d.dot.BackgroundTransparency, d.edge.Color = good and Col.Ink or Col.Alarm, good and 0 or 1, good and Col.Ink or Col.Alarm
	d.dot.Size = score == K.Score.perfect and off(CFG.Dot + 6, CFG.Dot + 6) or off(CFG.Dot, CFG.Dot)
	word.Text, word.TextColor3 = score == K.Score.perfect and "Just right" or good and "Good" or "Missed", good and Col.Ink or Col.Alarm
	rim.Thickness, rim.Color = good and 10 or 3, good and Col.Ink or Col.Alarm
	UI.tween(rim, UI.Motion.Panel, { Thickness = 4, Color = Col.Ink })
	glow.Transparency = 1
	if good then SCENE.stir(p.kitchen) end
end
local close_: () -> ()
local function press()
	local p = pot
	if not p then return end
	local at = os.clock() - p.from
	local i = p.next
	local due = p.turns[i]
	if not due or at < due - K.Turn.ring then return end
	p.next = i + 1
	mark(p, i, K.judge(at - due, p.wide)) -- what you see at once; the server judges the same way and decides
	task.spawn(pcall, function() skills:InvokeServer("cook", { op = "turn", i = i, at = at }) end)
end
local function step()
	local p = pot
	if not p then return end
	local at = os.clock() - p.from
	local i = p.next
	local due = p.turns[i]
	if due and at > due + K.Window.good * p.wide then
		p.next = i + 1
		mark(p, i, 0)
		return
	end
	local left = due and due - at or nil
	ring.Visible = left ~= nil and left <= K.Turn.ring
	if left and ring.Visible then
		local wide = math.max(0.85, 1 + (CFG.Wide - 1) * left / K.Turn.ring)
		ring.Size = off(CFG.Pot * wide, CFG.Pot * wide)
		ringLine.Transparency = math.clamp((left / K.Turn.ring - 0.75) / 0.25, 0, 0.9)
		-- the two meet: the rim lights up, the pot hisses, the phone buzzes once
		local meet = math.clamp(1 - math.abs(left) / (K.Window.good * p.wide), 0, 1)
		glow.Transparency = 1 - 0.75 * meet
		rim.Thickness = 4 + 5 * meet
		if left <= K.Window.perfect and p.told ~= i then
			p.told = i
			SCENE.hiss(p.kitchen)
			buzz()
		end
	end
	if at > p.turns[#p.turns] + CFG.Late then close_() end -- the server never answered
end
-- the rim lies round the real pot, wherever the camera shows it
local function place()
	local p, cam = pot, workspace.CurrentCamera
	local goal = p and p.kitchen and p.kitchen.Parent and p.kitchen:GetAttribute("Goal")
	if not cam or typeof(goal) ~= "Vector3" then return end
	local at, seen = cam:WorldToViewportPoint(goal - Vector3.new(0, 0.35, 0))
	if seen then board.Position = UDim2.fromScale(math.clamp(at.X / cam.ViewportSize.X, 0.2, 0.8), math.clamp(at.Y / cam.ViewportSize.Y, 0.25, 0.56)) end
end
function close_()
	stop()
	pot = nil
	board.Visible, hudGui.Enabled = false, false
	SCENE.release()
end
-- a few steps to the pot, turned to the fire
local function slide(p: Dict)
	local char = player.Character
	local body = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (char and body and p.fire) then return end
	local seat: Vector3 = p.seat or body.Position
	if p.seat then
		local goal = CFrame.lookAt(seat, Vector3.new(p.fire.X, seat.Y, p.fire.Z))
		game:GetService("TweenService"):Create(body, TweenInfo.new(K.View.Slide, Enum.EasingStyle.Sine), { CFrame = goal }):Play()
	end
	SCENE.look(p.fire, seat, { char, workspace:FindFirstChild("Camps") :: any })
end
function begin(p: Dict)
	setOpen(false)
	stop()
	p.from, p.next, p.dots = os.clock(), 1, {}
	pot = p
	for _, x in ipairs(dots:GetChildren()) do if x:IsA("Frame") then x:Destroy() end end
	for i = 1, #p.turns do
		local d = UI.new("Frame", { BackgroundColor3 = Col.Bg, BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = off(CFG.Dot, CFG.Dot), LayoutOrder = i, Parent = dots })
		UI.new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = d })
		p.dots[i] = { dot = d, edge = UI.stroke(d, Col.Ink, 2) }
	end
	name.Text = itemName(p.id)
	word.TextColor3 = Col.Ink
	word.Text = UI.isTouch() and "Tap as the ring meets the rim" or UI.isGamepad() and "Press A as the ring meets the rim" or "Press Space as the ring meets the rim"
	boardScale.Scale, footScale.Scale = UI.isTouch() and CFG.Phone or 1, UI.isTouch() and CFG.Words or 1
	hudGui.Enabled, board.Visible, anywhere.Visible = true, true, true
	slide(p)
	ContextActionService:BindActionAtPriority(KEYS, function(_, press_: Enum.UserInputState): Enum.ContextActionResult
		if UI.anyOverlay() then return Enum.ContextActionResult.Pass end
		if press_ == Enum.UserInputState.Begin then press() end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	frame = RunService.RenderStepped:Connect(function()
		place()
		step()
	end)
end
anywhere.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then press() end
end)
player.CharacterRemoving:Connect(function() if pot then close_() end end)
SCENE.watch()
local OUT = { fine = "Cooked to perfection", plain = "Done", scorched = "Scorched, half of it is lost" }
remote.OnClientEvent:Connect(function(kind: string, d: any)
	if type(d) ~= "table" then return end
	if kind == "Ate" then
		if open then ask("look") end
	elseif kind == "Cooked" then
		stop()
		local this = pot
		name.Text = ("%s x%d"):format(itemName(d.id), d.n)
		word.Text, word.TextColor3 = OUT[d.how] or "Done", d.how == "scorched" and Col.Alarm or Col.Ink
		SCENE.pull(K.View.Pull) -- the bowls go round
		if d.kept then UI.toast("Cooking", ("Your bag is full: %d wait in the pot."):format(d.kept), nil, "warn", 5) end
		task.delay(CFG.Shown, function()
			if pot ~= this then return end
			close_()
			if near() and not UI.anyOverlay() then setOpen(true) end -- the next dish is one press away
		end)
	end
end)

_G.CookUI = { near = near, open = function() if not pot then setOpen(true) end end }
]=] })
table.insert(NEW, { path = 'ServerScriptService.JobPerkService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the permanent job perks do in mining, smithing, hunting, crafting and alchemy. The craft scripts each ask one small question here.
-- Dependencies: ProgressionService (which perks a player chose, once a day), ProgressionConfig.Jobs.Perks (numbers), ItemData.
-- Public API: weights(player) -> (id, def) -> share, vein, veinGone, beats, grade, time, coal, skin, free, regrow, bloom. seam (Strike the Seam), nearVeins (Stone Sense). Each answers "no change" for a player without the perk.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local N = C.Jobs.Perks

local J = {}
local random = Random.new()
function J.roll(): number return random:NextNumber() end -- the tests put their own here

local has = PROG.jobPerk
local COAL = "Ore_Coal"
local GAME = { hide = true, meat = true } -- the icons of what an animal gives to carry

---------------------------------------------------------------------------
-- Carrying: Good Basket, Light Bundle
---------------------------------------------------------------------------
-- share of its weight an item keeps. Asked once per pack, so the two answers are worked out first.
function J.weights(player: Player?): (string, any) -> number
	local ore = player and has(player, "Good Basket") and N.OreWeight or 1
	local meat = player and has(player, "Light Bundle") and N.GameWeight or 1
	local meal = player and PROG.awake(player, "WellSalted") and N.MealWeight or 1
	return function(id: string, def: any): number
		if ore ~= 1 and string.sub(id, 1, 4) == "Ore_" then return ore end
		if meal ~= 1 and def and def.meal then return meal end
		if meat ~= 1 and def and GAME[def.icon] then return meat end
		return 1
	end
end

---------------------------------------------------------------------------
-- Mining
---------------------------------------------------------------------------
-- extra ore of a vein that just broke, as lines { text, ore, kind } (the tally of the new minigame shows them).
-- n: what it gives so far; active: CraftConfig.Mining.Active; crits: critical hits on this vein, where there are any
function J.vein(player: Player, n: number, active: any, crits: number?): { any }
	local lines = {}
	if (crits or 0) > 0 and has(player, "Double Strike") then table.insert(lines, { "Double Strike", (crits :: number) * N.CritOre, "luck" }) end
	if PROG.daily(player, "First Light", true) then
		table.insert(lines, { "First Light", math.max(1, active.Yield[2] + active.BonusRolls - n), "luck" })
	end
	return lines
end

-- Follow the Vein: the nearest vein of the same ore that still stands. The client draws the mark from the attribute.
function J.veinGone(player: Player, vein: any, depleted: (any) -> boolean)
	if not has(player, "Follow the Vein") then return end
	local ore, from = vein:GetAttribute("Ore"), vein:GetPivot().Position
	local best, near = nil, math.huge
	for _, v in ipairs(vein.Parent and vein.Parent:GetChildren() or {}) do
		if v ~= vein and v:GetAttribute("Ore") == ore and not depleted(v) then
			local d = (v:GetPivot().Position - from).Magnitude
			if d < near then best, near = v, d end
		end
	end
	player:SetAttribute("NextVein", best and best:GetPivot().Position or nil)
	player:SetAttribute("NextVeinOre", best and ore or nil)
end

-- set by MiningService: every vein { id = model }, whether this player worked one out, and taking one down by a blow
J.veins = nil :: any
J.depleted = nil :: any
J.strike = nil :: any
-- the vein in front of someone, or nil
local function reach(vein: any): number return vein.PrimaryPart and vein.PrimaryPart.Size.Magnitude / 2 or 2 end
function J.seam(player: Player, at: Vector3, dir: Vector3): boolean
	if not (J.veins and PROG.awake(player, "StrikeTheSeam")) then return false end
	local best, near = nil, N.SeamReach
	for _, v in pairs(J.veins()) do
		local to = v:GetPivot().Position - at
		local gap = to.Magnitude - reach(v)
		if gap < near and (to * Vector3.new(1, 0, 1)):Dot(dir) > 0.4 * to.Magnitude and not J.depleted(player, v:GetAttribute("VeinId")) then best, near = v, gap end
	end
	return best ~= nil and J.strike(player, best) == true
end
-- half of what a vein gives on average
function J.half(yield: { number }): number return math.max(1, math.floor((yield[1] + yield[2]) / 4 + 0.5)) end
-- Stone Sense: the nearest veins that still stand
function J.nearVeins(player: Player, at: Vector3, studs: number): { any }
	local list = {}
	for _, v in pairs(J.veins and J.veins() or {}) do
		local far = (v:GetPivot().Position - at).Magnitude
		if far <= studs and v.Parent and not J.depleted(player, v:GetAttribute("VeinId")) then table.insert(list, { v, far }) end
	end
	table.sort(list, function(a, b) return a[2] < b[2] end)
	local out = {}
	for i = 1, math.min(#list, N.SeenVeins) do out[i] = list[i][1] end
	return out
end

---------------------------------------------------------------------------
-- Smithing
---------------------------------------------------------------------------
-- Warm Hammer: the first beat counts as struck well, whatever the hand did. The other taps are untouched.
function J.beats(player: Player, plan: any, inputs: any): any
	local first = plan and plan.beats and plan.beats[1]
	if not first or type(inputs) ~= "table" or not has(player, "Warm Hammer") then return inputs end
	local out, second = table.clone(inputs), plan.beats[2]
	local hits = {}
	-- the tap that was meant for it goes, so that it isn't counted for the second beat
	local till = second and (first.t + second.t) / 2 or math.huge
	for _, h in ipairs(type(inputs.hits) == "table" and inputs.hits or {}) do
		if type(h) == "table" and type(h[1]) == "number" and h[1] >= till then table.insert(hits, h) end
	end
	table.insert(hits, 1, { first.t, first.x })
	out.hits = hits
	return out
end

-- Steady Grade: work done by hand is never more than one grade below the smith's best at that piece.
-- The best is kept for every smith, in the recipe book that saves with the character.
function J.grade(player: Player, book: any, rec: any, grade: string?, order: { string }): string?
	local at = grade and table.find(order, grade)
	if not at or rec.skill ~= "Smithing" or type(book) ~= "table" then return grade end
	book.grades = type(book.grades) == "table" and book.grades or {}
	local best = tonumber(book.grades[rec.id]) or 0
	if has(player, "Steady Grade") then at = math.max(at, math.min(best - 1, #order)) end
	book.grades[rec.id] = math.max(best, at :: number)
	return order[at :: number]
end

-- how long one piece of a bulk craft takes, as a share: Full Furnace, Many Hands
function J.time(player: Player, rec: any): number
	if rec.minigame == "smelt" and has(player, "Full Furnace") then return N.FurnaceTime end
	if rec.category == "Bandages" and has(player, "Many Hands") then return 1 / N.BandagesAtOnce end
	return 1
end

-- Coal Saver: how much of the coal of one smelt comes back
function J.coal(player: Player, rec: any, inputs: any): number
	local coal = rec.minigame == "smelt" and inputs[COAL] or 0
	if coal <= 0 or not has(player, "Coal Saver") then return 0 end
	local back = 0
	for _ = 1, coal do if J.roll() < N.Coal then back += 1 end end
	return back
end

---------------------------------------------------------------------------
-- Hunting: Nothing Wasted
---------------------------------------------------------------------------
function J.skin(player: Player, loot: { [string]: number }): { [string]: number }
	if has(player, "Nothing Wasted") then
		local id = J.roll() < 0.5 and "Sinew" or "Bone"
		loot[id] = (loot[id] or 0) + 1
	end
	return loot
end

---------------------------------------------------------------------------
-- Crafting: Never Empty. True once a day, when this may be made without materials and some are missing.
---------------------------------------------------------------------------
function J.free(player: Player, rec: any, enough: boolean): boolean
	if enough or not N.FreeKinds[rec.category] then return false end
	if not PROG.daily(player, "Never Empty", true) then return false end
	player:SetAttribute("NeverEmpty", nil)
	return true
end

---------------------------------------------------------------------------
-- Alchemy
---------------------------------------------------------------------------
-- seconds until a picked flower stands again. twice: a table kept per player, so a flower is never picked a third time.
local again: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
function J.regrow(player: Player, siteId: string, seconds: number): number
	local mine = again[player]
	if mine and mine[siteId] then
		mine[siteId] = nil
	elseif has(player, "Gentle Fingers") and J.roll() < N.PickTwice then
		mine = mine or {}
		mine[siteId] = true
		again[player] = mine
		return N.PickAgain
	end
	return has(player, "Regrowth") and seconds * N.Regrow or seconds
end

-- Garden of One: the rare bloom beside today's first flower, one this player has the level for and nobody hunts them for
function J.bloom(player: Player, flowers: { [string]: any }, level: number): string?
	if not PROG.daily(player, "Garden of One") then return nil end
	local list = {}
	for id, f in pairs(flowers) do
		if f.rare and not f.inquisition and f.level <= level then table.insert(list, id) end
	end
	if #list == 0 then return nil end
	table.sort(list)
	PROG.daily(player, "Garden of One", true)
	return list[math.min(#list, 1 + math.floor(J.roll() * #list))]
end

return J
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.JobPerks', class = 'ModuleScript', source = [=[
-- Purpose: the twelve jobs, what their levels open and their ten permanent perks.
-- Dependencies: none. GENERATED by roblox/progression/gen_data.py from the approved design files: change those, not this.
-- Public API: JobPerks.List, JobPerks.ById -> { id, text, opens = { {level, text} }, paths, perks = { {level, {name, text}, {name, text}} } }.

local Jobs = { ById = {}, List = {
	{ id = "Mining", text = "Break ore, coal and gems out of seven mines and carry them up.", opens = {{1,"copper and coal in the upper mine"},{25,"deeper floors and better pickaxes"},{50,"gem veins"},{75,"mithral"},{93,"the richest seams at the bottom"}}, paths = {"Prospector","Hauler"}, perks = {{20,{"Sharp Eye","Rich veins sparkle faintly from 60 studs away."},{"Good Basket","Ore weighs 15% less on you."}},{40,{"Clean Break","A perfect swing never damages a gem."},{"Mine Cart","Carts you push run by themselves on the rails."}},{60,{"Follow the Vein","When a vein runs out, you see the nearest one of the same ore."},{"Rest Below","You can set up camp underground."}},{80,{"Double Strike","A critical hit on a vein gives 1 extra ore."},{"Sort It Below","Smelt copper, iron and lead at a camp in the mine."}},{100,{"First Light","Once a day, a vein you touch turns into the richest of its kind."},{"Company Lift","Your group rides the lifts at twice the speed."}}} },
	{ id = "Smithing", text = "Smelt ore and forge weapons, armour, tools and ship fittings.", opens = {{1,"copper tools"},{25,"steel"},{50,"gems set in metal"},{75,"mithral"},{93,"the rarest metals and one named masterwork"}}, paths = {"Weaponsmith","Founder"}, perks = {{20,{"Warm Hammer","The first hammer beat of each piece is always good."},{"Save the Scraps","Failed work returns half its metal."}},{40,{"Two Tries","Once a day, repeat the last beat of the forge."},{"Full Furnace","Smelt 10 bars in the time of 7."}},{60,{"Pattern Book","Choose between three looks for everything you forge."},{"Coal Saver","Smelting uses 25% less coal."}},{80,{"Steady Grade","Your work never comes out more than one grade below your best."},{"Tool Maker","Tools you make last 30% longer."}},{100,{"Signature","Your name and mark show on the blade, and you choose its name."},{"Nothing Lost","Melting your own work returns all of its metal."}}} },
	{ id = "Hunting", text = "Track animals, take them cleanly and bring back hide, meat and rare parts.", opens = {{1,"hares and grouse"},{25,"wolves"},{50,"the Moonmarked Wolf"},{75,"the great beasts"},{93,"beasts that only show themselves to a master"}}, paths = {"Tracker","Skinner"}, perks = {{20,{"Fresh Print","Tracks stay visible for you twice as long."},{"Clean Knife","Hides lose no quality when you skin slowly."}},{40,{"Known Paths","Your map shows where each animal drinks and sleeps."},{"Nothing Wasted","Every animal also gives sinew or bone."}},{60,{"Downwind","An arrow on your screen shows the wind and who can smell you."},{"Light Bundle","Hides and meat weigh 25% less."}},{80,{"Season Book","You see which rare animals are out today."},{"Perfect Hide","1 in 10 hides is perfect."}},{100,{"Old Rivals","Once a week, a named beast comes to your region for you."},{"Whole Beast","A great beast gives its trophy and its hide."}}} },
	{ id = "Crafting", text = "Turn hide, cloth and metal into clothing, bags, bandages, ropes and charms.", opens = {{1,"bandages and simple bags"},{25,"leather"},{50,"charms"},{75,"fine cloaks and large bags"},{93,"clothing made for one person"}}, paths = {"Tailor","Outfitter"}, perks = {{20,{"Straight Seam","Clothing you make lasts 20% longer."},{"Many Hands","Make bandages five at a time."}},{40,{"Own Colours","Use two dyes on one piece."},{"Extra Loop","Bags you make hold 2 more places."}},{60,{"Made to Measure","Clothing made for a named player weighs 10% less on them."},{"Rope Maker","Ropes and hooks you make never break."}},{80,{"Hidden Seam","Change the look of any clothing and keep its stats."},{"Tent Maker","Your tents hold your whole group."}},{100,{"A Coat with a Name","Once a week, make a piece with a pattern that nobody else can make."},{"Never Empty","Once a day, make any bandage, rope or bag without materials."}}} },
	{ id = "Alchemy", text = "Pick flowers in every region and brew potions, oils and dyes.", opens = {{1,"Wayside Marigold and simple potions"},{25,"Frostcap and Duskrose"},{50,"Serpent's Sap"},{75,"rare blooms"},{93,"the last rare blooms, up to Horseman's Step"}}, paths = {"Gatherer","Brewer"}, perks = {{20,{"Gentle Fingers","1 in 5 flowers can be picked twice."},{"Bigger Pot","Brew three potions at once."}},{40,{"Flower Press","Picked flowers never wilt."},{"Clear Glass","You see how strong a potion will be before you finish it."}},{60,{"Regrowth","Flowers you pick grow back 30% sooner for you."},{"Second Brew","Use the leftovers for a weak extra potion."}},{80,{"Bloom Watch","You are told when a rare bloom opens in your region."},{"Own Label","Name your potions and choose their colour."}},{100,{"Garden of One","Once a day, the flower you kneel beside is a rare bloom."},{"Master's Mix","Put two effects in one bottle."}}} },
	{ id = "Fishing", text = "Catch fish in rivers, bays and the open sea.", opens = {{1,"river fish"},{25,"coast"},{50,"deep water by boat"},{75,"night fish"},{93,"one named fish in every region"}}, paths = {"Angler","Trapper"}, perks = {{20,{"Soft Cast","Your cast doesn't scare fish away."},{"Basket Trap","Leave two fish baskets that fill while you do other things."}},{40,{"Good Company","Fish bite 15% faster when a friend fishes beside you."},{"Better Bait","Make bait from any leftover food."}},{60,{"Fish Book","Your map shows where and when you caught each kind."},{"Full Net","Nets bring up shells and driftwood too."}},{80,{"Patience","Every minute without a bite makes the next fish bigger."},{"Six Baskets","You can have six baskets out."}},{100,{"The One That Got Away","A fish that escaped can be found again at the same spot."},{"Tide Reader","Baskets never come up empty."}}} },
	{ id = "Cooking", text = "Turn meat, bones and flowers into meals, at a campfire, for yourself and your group.", opens = {{1,"roasted meat"},{25,"stews"},{50,"meals for a whole group"},{75,"dishes from rare blooms"},{93,"feasts that a town remembers"}}, paths = {"Camp Cook","Chef"}, perks = {{20,{"One Pot","A great pot needs one piece of meat less."},{"Taste Memory","A dish you have eaten once can be learned."}},{40,{"Any Fire","Cook great pots and feasts at anybody's fire, not only your own."},{"Good Salt","Your dishes sell for 15% more."}},{60,{"Smoke House","Roast 20 pieces of meat at once."},{"Regional Dish","Learn one special dish in each town."}},{80,{"Leftovers","Great pots and feasts give one portion more."},{"Never Burnt","Your dishes never scorch."}},{100,{"Home Fire","Your campfire never goes out while you are in the world."},{"House Special","Invent a dish and name it. Others can buy the recipe."}}} },
	{ id = "Sailing", text = "Sail freight, hunt at sea and dive for what sank.", opens = {{1,"small boats and shallow dives"},{25,"trade routes"},{50,"wrecks"},{75,"great ships and deep dives"},{93,"the edges of the sea"}}, paths = {"Captain","Diver"}, perks = {{20,{"Trim Sails","Your ship turns 10% faster."},{"Slow Breath","Air lasts 15% longer while you stay still."}},{40,{"Good Pay","Hired hands cost 20% less."},{"Sharp Glass","You see 25% further under water."}},{60,{"Dry Hold","Freight never gets wet or spoils."},{"Lift Bag","Send heavy finds to the surface by themselves."}},{80,{"Known Waters","Ships and harbours you visited stay marked on your chart."},{"Pearl Hand","1 in 8 shells holds a pearl."}},{100,{"Named Ship","Your ship has its own name, flag and figurehead."},{"Wreck Rights","Once a day, you see the richest wreck in the region."}}} },
	{ id = "Forestry", text = "Fell trees, float logs down the river and saw planks for ships, bows and houses.", opens = {{1,"pine and birch"},{25,"oak"},{50,"white oak for ships"},{75,"bow wood"},{93,"ancient trees, one at a time"}}, paths = {"Logger","Forester"}, perks = {{20,{"Good Swing","Logs are cut in one stroke less."},{"Seedling","Every tree you fell leaves a seed."}},{40,{"River Man","Logs you put in the river arrive by themselves."},{"Straight Grain","You see which trees give the best wood."}},{60,{"Shoulder Load","Logs weigh 20% less on you."},{"Replanted","Trees you plant grow back twice as fast."}},{80,{"Saw Pit","Saw planks anywhere."},{"Resin","Every tree also gives resin for torches and oil."}},{100,{"Clear the Slope","Once a day, fell a whole group of trees with one stroke."},{"Ancient Wood","You may take one branch from each ancient tree, once a week."}}} },
	{ id = "Farming", text = "Rent a field and grow grain, vegetables, hops and herbs for cooks and brewers.", opens = {{1,"cabbage and wheat"},{25,"hops"},{50,"herbs"},{75,"vines"},{93,"plants from other regions"}}, paths = {"Grower","Keeper"}, perks = {{20,{"Early Start","Crops keep growing while you are away."},{"Full Trough","Feed your animals once every three days."}},{40,{"Good Soil","Planting different crops in turn gives 20% more."},{"Warm Barn","Animals give milk and wool in winter too."}},{60,{"Second Field","Rent one more field."},{"Bee Keeper","Hives give honey and wax."}},{80,{"Weather Eye","Rain and frost never ruin your crops."},{"Best in Show","Animals you raise sell for 25% more."}},{100,{"Giant","Once a week, one crop grows to ten times its size."},{"Farm Hand","Hire a helper who harvests for you."}}} },
	{ id = "Taming", text = "Catch, train and breed horses, dogs, hawks and stranger animals.", opens = {{1,"ponies and dogs"},{25,"hawks"},{50,"breeding for speed or colour"},{75,"war horses"},{93,"animals nobody has ridden"}}, paths = {"Trainer","Breeder"}, perks = {{20,{"Good Boy","Animals learn tricks in half the time."},{"Soft Hay","Your horse recovers twice as fast."}},{40,{"Long Whistle","Every animal of yours hears you from 200 studs further."},{"Read the Foal","See a foal's talents before you raise it."}},{60,{"Two at Heel","Two small animals can follow you."},{"Coat and Mane","Choose the colour of a foal from its parents."}},{80,{"Old Partner","An animal you have had for 30 days never gets tired outside fights."},{"Strong Line","Foals keep the best talent of each parent."}},{100,{"Speaks Your Name","Your first animal always comes back, wherever you lost it."},{"New Breed","Breed a horse that carries your name."}}} },
	{ id = "Delving", text = "Open ruins and tombs, read old tablets and bring home relics.", opens = {{1,"small ruins and simple locks"},{25,"maps"},{50,"sealed rooms"},{75,"great tombs"},{93,"places on no map"}}, paths = {"Scholar","Treasure hunter"}, perks = {{20,{"Rubbing","Copy a carved wall to read it later."},{"Quick Fingers","Chests open 30% faster."}},{40,{"Known Hand","You see which people built a ruin and what they feared."},{"Heavy Pockets","Relics weigh 30% less."}},{60,{"Joined Pieces","Put a broken tablet together from any three pieces."},{"Honest Price","You see what a relic is worth before you sell it."}},{80,{"Curator","Give relics to a town's museum. Your name stands beside them."},{"Second Look","Opened chests may hold one more thing for you."}},{100,{"Lost Chapter","Once a week, a tablet leads you to a place on no map."},{"Best of the Heap","Once a day, choose one of three relics from a chest."}}} },
} }
for _, j in ipairs(Jobs.List) do Jobs.ById[j.id] = j end
return Jobs
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.BodyConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number of crouching, sitting, crawling, fear, blinding, stamina for moving, and falls.
-- Dependencies: none.
-- Public API: Stance, Fear, Blind, Stamina, Fall, fallHurt(studs), drop(height, fastest, gravity); Tune (what F2 may change while the game runs), value(id), Changed(id, fn), tune(id, number?) on the server. To keep a number found in play, write it here.

local B = {}

B.Stance = {
	Key = "C", Pad = "DPadLeft", -- by place on the keyboard; on a pad together with the left trigger
	Hold = 0.3, -- seconds the key is held for sitting
	Every = 0.25, -- seconds between two changes
	Crouch = { speed = 0.5, notice = 0.7, sink = 0.72, camera = 1.1, step = 20, rate = 18 }, -- rate: how fast the drawn crouch follows, 1/s; share of the walk; share of the distance from which creatures notice you; studs the hips and the camera go down; studs at which steps are heard
	Plate = { from = 3, notice = 0.85, step = 45 }, -- so many pieces of plate make a crouched body louder (not with Quiet Plate)
	Lie = { studs = 15, notice = 0.3, sink = 1.5, camera = 2 }, -- Lie Low: studs from which others see you; share for creatures and animals
	Grass = { hue = { 48, 170 }, dull = 0.12, dark = 0.16, reach = 7 }, -- ground that carries grass, by its colour, as GrassSystem reads it
	Sit = { sink = 1.58, camera = 1.9, health = 1, still = 1.5 }, -- health a second outside a fight; studs a second under which somebody counts as still
	Crawl = { speed = 4, sooner = 5 }, -- studs a second; seconds sooner back on your feet
	Warm = { studs = 10, more = 0.25 },
	ShortRest = 2, -- times the health and the stamina
	SameWind = 0.5,
	Braced = { studs = 5.5, speed = 12, toward = 0.6, push = 3, wait = 15, boar = "Boar" }, -- speed: how fast they must come; toward: how straight (dot)
	Ease = 0.18, -- seconds from standing to crouched
}

-- A creature that frightens does it once when it first sees you: a warning, then the fear. A raised guard at that moment keeps it out.
B.Fear = {
	Who = { -- the creature's id: studs from which it frightens, seconds the fear lasts
		Keeper = { studs = 45, time = 1.4 }, Stooper = { studs = 40, time = 1.2 }, ElderMind = { studs = 70, time = 1.8 },
		MoonmarkedWolf = { studs = 50, time = 1.4 },
	} :: { [string]: { studs: number, time: number } },
	Warn = 1, -- seconds between the warning and the fear
	Again = 90, -- seconds before the same creature can frighten the same person
	Look = 0.5, -- seconds between two looks around
	Dark = 1.25, -- times as long in the dark without a light
	Run = 1.12, Slow = 0.2, -- speed while you run from it; slower instead with No Name for It
	Company = { studs = 20, less = 0.25 }, -- Steady Company
	StareBack = { slow = 0.2, time = 3 },
}

-- A fully charged spell of these schools dazzles or darkens the sight of whoever it hits
B.Blind = {
	Bright = { Storm = true, Holy = true } :: { [string]: boolean },
	Dark = { Ash = true, Death = true } :: { [string]: boolean },
	Time = 1, NightEyes = 2, -- seconds; times as long for who sees in the dark
	Cover = 0.72, -- how much of the picture goes at the worst: shapes stay visible
	In = 0.15, -- seconds until then, so nothing flickers
	Eyes = { brightness = 0.1, contrast = -0.08, ease = 1.5 }, -- Night Eyes: what the dark looks like
	Night = { 18.5, 6 },
}

B.Stamina = {
	Run = 2, RunInFight = 4, -- a second
	Spare = 20, Again = 35, -- running never takes the last ones; it starts again from here
	Climb = { climb = 5, wallrun = 5 } :: { [string]: number }, -- once for each
	Scale = 3, ScaleMoves = 1, Hang = 2, -- a second while you move on the wall at so many studs a second; what comes back a second while you hang still
	ArrowHabit = { cost = 5, front = 0.3 }, -- stamina for each; front: how straight it must come (dot)
	LongRoad = 0.5, ClimbersArms = 0.7,
	Runner = { time = 4, wait = 40, away = 0.5 }, -- away: how straight from the fight (dot)
	Road = 20, -- studs
}

B.Fall = {
	Free = 30, Each = 1, -- studs that cost nothing; health for each stud after that
	Roll = 0.5, -- share that is left after rolling
	TuckAndRoll = 60, -- studs without any damage when you roll
	Falling = 20, Landed = 5, -- studs a second downward: faster is falling, slower again is landed
	Wait = 0.15, -- seconds the server waits for the roll
	Trust = 1.15, -- the speed of the landing may not say more than this share of the height
}

-- Ten cards about weight, cover and care (FootworkCards; Loyal Horse in MountServer)
B.Footwork = {
	AttackMove = 0.4, -- AnimConfig.Input.AttackMove: what Wind-Up gives back
	Weight = 10, -- stamina
	Dust = { studs = 5, time = 1, wait = 15 },
	Flinch = { studs = 10, more = 0.2 },
	Half = { less = 0.2, poise = 0.25 },
	Gate = 0.4,
	Slip = { studs = 30, after = 0.45, wide = 2, stamina = 10, wait = 4 }, -- seconds after the start of the dodge; how near a fighter must stand to the line of sight
	Gone = { time = 1.5, wait = 30 },
	Needle = { studs = 8, share = 0.5 },
	Horse = { less = 0.25, rest = 0.5 },
}

-- Whole pieces that can be taken out (1: in the game, 0: not). F2, tab Fighter, "Pieces to switch off"
B.On = { fallen = 1, weakness = 1, lamp = 1, cook = 1 }

-- The small lamp everybody carries at the belt: seen by others, and it keeps the dark out of fear
B.Lamp = {
	Key = "L", Pad = "DPadDown", -- on a pad together with the left trigger; in the mines without it (MineConfig)
	Every = 0.4,
	range = 22, power = 0.9, colour = { 255, 190, 120 }, -- as the lamp of the mines
	notice = 1.3, -- creatures and animals notice you from so many times as far
	longer = 1.4, -- Longer Light, underground
	Night = { 18.25, 6.25 }, -- outside these hours the key does nothing in the open
}

-- The fallen of your own group
B.Rescue = {
	Reach = 7, -- studs
	Raise = { time = 4, health = 0.3, trust = 0.85 }, -- seconds the key is held; share of the health they get up with; share of the time the server must have seen
	Carry = { hold = 0.4, speed = 0.55, ahead = 2.5, at = { 0.2, 1.75, 0.25 } }, -- share of the walk; studs: where over the shoulders, face down
	Meadow = { studs = 12, time = 10, faster = 0.5, flowers = 12 }, -- Where They Fell
}

function B.fallHurt(studs: number): number return math.max(0, studs - B.Fall.Free) * B.Fall.Each end
-- the drop that counts: by height, and never more than a fall of that speed can have been (a lift or a rope is no fall)
function B.drop(height: number, fastest: number, gravity: number): number
	return math.max(0, math.min(height, fastest * fastest / (2 * gravity) * B.Fall.Trust))
end

-- F2, tab Fighter, "Body numbers": changed there they hold until the server stops. Attributes of this script carry them to the menu
type Number = { switch: boolean?, id: string, name: string, note: string, path: { string }, least: number, most: number, step: number }
B.Tune = {
	{ switch = true, id = "FallenOn", name = "Raising and carrying", note = "YOUR GROUP'S FALLEN", path = { "On", "fallen" }, least = 0, most = 1, step = 1 },
	{ switch = true, id = "WeaknessOn", name = "Creature weaknesses", note = "15% MORE OR LESS DAMAGE", path = { "On", "weakness" }, least = 0, most = 1, step = 1 },
	{ switch = true, id = "LampOn", name = "Lamp at the belt", note = "THE KEY L, AT NIGHT AND IN MINES", path = { "On", "lamp" }, least = 0, most = 1, step = 1 },
	{ switch = true, id = "CookOn", name = "Cooking", note = "THE POT AT THE CAMPFIRE, AND EATING", path = { "On", "cook" }, least = 0, most = 1, step = 1 },
	{ id = "Run", name = "Running", note = "STAMINA A SECOND, OUTSIDE A FIGHT", path = { "Stamina", "Run" }, least = 0, most = 20, step = 0.5 },
	{ id = "RunInFight", name = "Running in a fight", note = "STAMINA A SECOND", path = { "Stamina", "RunInFight" }, least = 0, most = 20, step = 0.5 },
	{ id = "Spare", name = "Kept from running", note = "STAMINA THAT RUNNING NEVER TAKES", path = { "Stamina", "Spare" }, least = 0, most = 60, step = 5 },
	{ id = "Climb", name = "Climbing up a wall", note = "STAMINA, ONCE", path = { "Stamina", "Climb", "climb" }, least = 0, most = 40, step = 1 },
	{ id = "WallRun", name = "Running along a wall", note = "STAMINA, ONCE", path = { "Stamina", "Climb", "wallrun" }, least = 0, most = 40, step = 1 },
	{ id = "Scale", name = "Slow climbing", note = "STAMINA A SECOND WHILE YOU MOVE", path = { "Stamina", "Scale" }, least = 0, most = 20, step = 0.5 },
	{ id = "Hang", name = "Breath while hanging on a wall", note = "STAMINA A SECOND THAT COMES BACK", path = { "Stamina", "Hang" }, least = 0, most = 10, step = 0.5 },
	{ id = "FallFree", name = "Free fall height", note = "STUDS THAT DO NO HARM", path = { "Fall", "Free" }, least = 5, most = 200, step = 5 },
	{ id = "FallEach", name = "Fall damage", note = "HEALTH FOR EACH STUD AFTER THAT", path = { "Fall", "Each" }, least = 0, most = 5, step = 0.1 },
	{ id = "FallRoll", name = "Fall damage after a roll", note = "SHARE THAT IS LEFT, 0 TO 1", path = { "Fall", "Roll" }, least = 0, most = 1, step = 0.1 },
	{ id = "CrouchSpeed", name = "Crouched walk", note = "SHARE OF THE WALK, 0.1 TO 1", path = { "Stance", "Crouch", "speed" }, least = 0.1, most = 1, step = 0.05 },
	{ id = "CrouchNotice", name = "Noticed while crouched", note = "SHARE OF THE DISTANCE, 0.1 TO 1", path = { "Stance", "Crouch", "notice" }, least = 0.1, most = 1, step = 0.05 },
	{ id = "PlateNotice", name = "Crouched in heavy armour", note = "SHARE OF THE DISTANCE, 0.1 TO 1", path = { "Stance", "Plate", "notice" }, least = 0.1, most = 1, step = 0.05 },
	{ id = "LieSeen", name = "Seen while lying low", note = "STUDS", path = { "Stance", "Lie", "studs" }, least = 3, most = 60, step = 1 },
	{ id = "SitHealth", name = "Healing while you sit", note = "HEALTH A SECOND, OUTSIDE A FIGHT", path = { "Stance", "Sit", "health" }, least = 0, most = 20, step = 0.5 },
	{ id = "CrawlSpeed", name = "Crawling", note = "STUDS A SECOND", path = { "Stance", "Crawl", "speed" }, least = 1, most = 12, step = 0.5 },
	{ id = "LampNotice", name = "Noticed with a lit lamp", note = "SHARE OF THE DISTANCE, 1 TO 3", path = { "Lamp", "notice" }, least = 1, most = 3, step = 0.1 },
	{ id = "RaiseTime", name = "Raising the fallen", note = "SECONDS THE KEY IS HELD", path = { "Rescue", "Raise", "time" }, least = 0.5, most = 15, step = 0.5 },
	{ id = "RaiseHealth", name = "Health when raised", note = "SHARE OF THE HEALTH, 0.05 TO 1", path = { "Rescue", "Raise", "health" }, least = 0.05, most = 1, step = 0.05 },
	{ id = "FrightSpeed", name = "Running from a fright", note = "TIMES YOUR USUAL SPEED", path = { "Fear", "Run" }, least = 0.5, most = 1.6, step = 0.02 },
	{ id = "CarrySpeed", name = "Walking with somebody on your back", note = "SHARE OF THE WALK, 0.1 TO 1", path = { "Rescue", "Carry", "speed" }, least = 0.1, most = 1, step = 0.05 },
	{ id = "FearWarn", name = "Warning before fear", note = "SECONDS TO RAISE YOUR GUARD", path = { "Fear", "Warn" }, least = 0.3, most = 4, step = 0.1 },
	{ id = "FearAgain", name = "Time between fears", note = "SECONDS, FOR THE SAME CREATURE", path = { "Fear", "Again" }, least = 5, most = 600, step = 5 },
	{ id = "BlindTime", name = "Dazzled or darkened", note = "SECONDS", path = { "Blind", "Time" }, least = 0, most = 5, step = 0.1 },
} :: { Number }
local byId: { [string]: { row: Number, built: number } } = {}
local function home(row: Number): any
	local at = B :: any
	for i = 1, #row.path - 1 do at = at[row.path[i]] end
	return at
end
for _, row in ipairs(B.Tune) do byId[row.id] = { row = row, built = home(row)[row.path[#row.path]] } end

function B.value(id: string): number
	return script:GetAttribute(id) or byId[id].built
end
function B.Changed(id: string, fn: () -> ()): RBXScriptConnection return script:GetAttributeChangedSignal(id):Connect(fn) end
-- n: the new number, or nil for the one the game was built with
function B.tune(id: any, n: any): (boolean, string)
	local e = byId[id]
	if not e then return false, "No such number." end
	local v = tonumber(n)
	if v and v ~= v then return false, "That is no number." end
	local new = v and math.clamp(v, e.row.least, e.row.most) or e.built
	home(e.row)[e.row.path[#e.row.path]] = new
	script:SetAttribute(id, if new ~= e.built then new else nil)
	return true, ("%s: %g%s"):format(e.row.name, new, new ~= e.built and (", built with %g"):format(e.built) or "")
end

return B
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.StancePoses', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how a body crouches, sits on the ground, lies, crawls, carries and is carried: a drop of the hips and turns of the joints over whatever CombatClient shows. Plain stand-ins, each until the drawn pose of that stance is there (Drawn).
-- Dependencies: BodyConfig, WeaponAnims (toJoint); character attributes Stance (StanceService) and Hands ("ladle", "bowl": CookService).
-- Public API: sink(char, dt, pace) -> studs the hips go down; apply(char, key, joint, result) -> CFrame; stir(char) (one round of the ladle), stirred(char) -> radians, 0 to 1.
--   Drawn[stance] = true: whoever draws that stance (CombatClient with LowStances) says so once, and this module leaves the body alone in it, except for the arms at the pot; low(char) -> 0 to 1: how far the crouch is there, for opts.low of Locomotion and LowStances.crouch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local N = (require(script.Parent:WaitForChild("BodyConfig")) :: any).Stance
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any

type Angles = { [string]: { number } }
type Body = { stance: string, w: number, low: number, sunk: number, stride: number, goes: number, hands: string?, h: number, holds: string }

local P = {}
P.Drawn = {} :: { [string]: boolean }
local bodies: { [Model]: Body } = setmetatable({}, { __mode = "k" }) :: any

-- degrees; the same axes as the clips. Hips 0.42 over the ground, knees up, feet flat, the arms round the knees
local SIT: Angles = {
	R = { 0, 0, 0 }, W = { -14, 0, 0 }, N = { 10, 0, 0 },
	RH = { 135, 0, 7 }, LH = { 135, 0, -7 }, RK = { -99, 0, 0 }, LK = { -99, 0, 0 }, RA = { -36, 0, 0 }, LA = { -36, 0, 0 },
	RS = { 62, 0, -6 }, LS = { 62, 0, 6 }, RE = { 34, 0, 0 }, LE = { 34, 0, 0 },
}
-- at the pot: the right hand leads a ladle round (Mid, and how far it goes with the cosine and the sine of the round); in both hands a bowl before the chest
local AT_FIRE: { [string]: Angles } = {
	ladle = { W = { -20, 0, 0 }, N = { 4, 0, 0 }, RS = { 100, 39, -29 }, RE = { 73, 0, 0 } },
	bowl = { W = { -10, 0, 0 }, N = { -6, 0, 0 }, RS = { 25, 47, -21 }, RE = { 116, 0, 0 }, LS = { 25, -47, 21 }, LE = { 116, 0, 0 } },
}
local ROUND: { [string]: { { number } } } = { RS = { { -1.4, -2.5, 2.6 }, { -7.4, 6.3, -6 } }, RE = { { 9.5, 0, 0 }, { 18, 0, 0 } } }
local STIR, HANDS = 1.1, 0.35 -- seconds for one round; seconds until the hands are there
local stirs: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
-- flat on the front, the chin up, the arms folded under it
local LIE: Angles = {
	R = { -86, 0, 0 }, W = { 4, 0, 0 }, N = { 52, 0, 0 },
	RH = { -4, 0, 8 }, LH = { -4, 0, -8 }, RK = { -6, 0, 0 }, LK = { -6, 0, 0 }, RA = { -50, 0, 0 }, LA = { -50, 0, 0 },
	RS = { 128, 0, -16 }, LS = { 128, 0, 16 }, RE = { 70, 0, 0 }, LE = { 70, 0, 0 },
}
-- over somebody's shoulders, face down: bent in the middle, arms and legs hang
local CARRIED: Angles = {
	R = { 0, 0, 0 }, W = { -34, 0, 0 }, N = { -24, 0, 0 },
	RH = { 52, 0, 4 }, LH = { 46, 0, -4 }, RK = { -22, 0, 0 }, LK = { -14, 0, 0 }, RA = { -24, 0, 0 }, LA = { -24, 0, 0 },
	RS = { 104, 0, -6 }, LS = { 96, 0, 6 }, RE = { 12, 0, 0 }, LE = { 18, 0, 0 },
}
-- the one who carries: both hands up at the load, a little bent; the legs walk
local CARRY: Angles = { W = { -8, 0, 0 }, N = { -6, 0, 0 }, RS = { 118, 0, 34 }, LS = { 118, 0, -34 }, RE = { 78, 0, 0 }, LE = { 78, 0, 0 } }
local BENT: Angles = { W = { -20, 0, 0 }, N = { 16, 0, 0 } } -- added to the crouch; the feet are found by the movement layer
-- on hands and knees; side: the limb's own half of the stride
local crawl: Angles = {}
local function crawling(stride: number): Angles
	local function set(key: string, x: number, z: number)
		local a = crawl[key]
		if not a then
			a = { 0, 0, 0 }
			crawl[key] = a
		end
		a[1], a[3] = x, z
	end
	local s = math.sin(stride)
	set("R", -72, 0) set("W", -6, 3 * s) set("N", 46, 0)
	set("RH", 72 + 20 * s, 4) set("LH", 72 - 20 * s, -4)
	set("RK", -88 - 8 * s, 0) set("LK", -88 + 8 * s, 0)
	set("RA", -24, 0) set("LA", -24, 0)
	set("RS", 82 - 22 * s, 6) set("LS", 82 + 22 * s, -6)
	set("RE", 16, 0) set("LE", 16, 0)
	return crawl
end

-- pace: studs a second over the ground
function P.sink(char: Model, dt: number, pace: number): number
	local b = bodies[char]
	local stance = char:GetAttribute("Stance") :: string?
	if not b then
		if not stance then return 0 end
		b = { stance = stance, w = 0, low = 0, sunk = 0, stride = 0, goes = 0, hands = nil, h = 0, holds = "bowl" }
		bodies[char] = b
	end
	local mine = if stance and P.Drawn[stance] then nil else stance -- the stance this module has to draw
	if mine then b.stance = mine end
	b.low += ((stance == "crouch" and 1 or 0) - b.low) * (1 - math.exp(-dt * N.Crouch.rate))
	b.goes = b.stance == "crawl" and math.clamp(pace / N.Crawl.speed, 0, 1.3) or 0
	b.stride = (b.stride + dt * 5 * b.goes) % (2 * math.pi)
	local ease = 1 - math.exp(-dt * 3 / N.Ease)
	b.hands = char:GetAttribute("Hands") :: string?
	if b.hands and b.h < 0.05 then b.holds = b.hands end
	b.h += ((b.hands == b.holds and stance == "sit" and 1 or 0) - b.h) * (1 - math.exp(-dt * 3 / HANDS)) -- from the ladle to the bowl by way of the knees
	b.w += ((mine and 1 or 0) - b.w) * ease
	-- somebody down already kneels: the clip has let the hips down
	local goal = mine == "crouch" and N.Crouch.sink or mine == "sit" and N.Sit.sink or mine == "lie" and N.Lie.sink or 0
	b.sunk += (goal - b.sunk) * ease
	if not stance and math.max(b.w, b.low, b.h) < 0.01 then
		bodies[char] = nil
		return 0
	end
	return b.sunk
end
function P.low(char: Model): number return bodies[char] and bodies[char].low or 0 end

-- the ladle goes round once; CookScene puts the ladle itself into the hand
function P.stir(char: Model) stirs[char] = os.clock() end
function P.stirred(char: Model): (number, number)
	local t = math.clamp((os.clock() - (stirs[char] or -math.huge)) / STIR, 0, 1)
	return t * t * (3 - 2 * t) * 2 * math.pi, t < 1 and math.sin(t * math.pi) or 0
end

local turn = { 0, 0, 0 }
local function smooth(x: number): number return x * x * (3 - 2 * x) end
-- rest: the seated pose the arms come from; nil: all the way at the pot
local function atFire(b: Body, char: Model, key: string, rest: { number }?): { number }?
	local at = AT_FIRE[b.holds] and AT_FIRE[b.holds][key]
	if b.h < 0.01 or not at then return rest end
	local w = smooth(b.h)
	local round = b.holds == "ladle" and ROUND[key]
	local a = round and P.stirred(char) or 0
	for i = 1, 3 do
		local there = at[i] + (round and round[1][i] * math.cos(a) + round[2][i] * math.sin(a) or 0)
		turn[i] = rest and rest[i] + (there - rest[i]) * w or there
	end
	return turn
end
function P.apply(char: Model, key: string, joint: any, result: CFrame): CFrame
	local b = bodies[char]
	if not b then return result end
	if P.Drawn.sit then -- the clip sits; only the arms at the pot are laid over it
		local arm = atFire(b, char, key, nil)
		if arm then result = result:Lerp(ANIM.toJoint(joint, arm), smooth(b.h)) end
	end
	if b.w < 0.001 then return result end
	local w = smooth(b.w)
	if b.stance == "crouch" then
		local a = BENT[key]
		if not a then return result end
		turn[1] = a[1] * w
		return ANIM.toJoint(joint, turn) * result
	end
	local a = b.stance == "sit" and atFire(b, char, key, SIT[key]) or (b.stance == "sit" and SIT or b.stance == "lie" and LIE or b.stance == "carried" and CARRIED or b.stance == "carry" and CARRY or crawling(b.stride))[key]
	if not a then return result end
	local goal = ANIM.toJoint(joint, a)
	if key == "R" and b.stance ~= "carried" then return CFrame.new(result.Position) * result.Rotation:Lerp(goal, w) end -- the hips keep their height
	return result:Lerp(goal, w)
end

return P
]=] })
table.insert(NEW, { path = 'ServerScriptService.StanceService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: crouching, sitting on the ground and crawling while down, with the cards about them (Braced, Quiet Casting, Short Rest, Warm Company, Crawl, Same Wind, Lie Low, Quiet Plate).
-- Dependencies: BodyConfig, MeadowMap (bare earth and paths, if it is in the place), CardEffects (who has which card, who fights), AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks, request(player, { want }), set(fighter, stance?), of(fighter), admin(player, how). Character attributes: Stance ("crouch" | "sit" | "lie" | "crawl"; "carry" | "carried" by RescueService), Loud (crouched in heavy armour), Notice and NoticeWild (share of the distance from which creatures and animals notice you).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BODY = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, LAMP = BODY.Stance, BODY.Lamp
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

local meadow = ReplicatedStorage:FindFirstChild("MeadowMap")
local MEADOW: any = meadow and require(meadow) or nil
local FOREVER = 1e7

type Fighter = any
type Dict = { [string]: any }

local M = {}
local A: any
local has = CARDS.has
local kept: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function stateOf(f: Fighter): Dict
	local s = kept[f]
	if not s then
		s = { changedAt = -math.huge, bracedAt = -math.huge }
		kept[f] = s
	end
	return s
end
local function flatSpeed(f: Fighter): number return A.flat(f.root.AssemblyLinearVelocity).Magnitude end

function M.of(f: Fighter): string? return kept[f] and kept[f].stance end

-- how far creatures notice somebody: how low they keep, and whether their lamp burns (LampService calls this too)
function M.noticed(f: Fighter)
	local stance, lamp = M.of(f), f.char:GetAttribute("Lamp") and LAMP.notice or 1
	local low = stance == "crouch"
	local notice = stance == "lie" and N.Lie.notice or low and (f.char:GetAttribute("Loud") and N.Plate.notice or N.Crouch.notice) or 1
	local wild = low and has(f, "SameWind") and N.SameWind or notice
	f.char:SetAttribute("Notice", notice * lamp ~= 1 and notice * lamp or nil)
	f.char:SetAttribute("NoticeWild", wild * lamp ~= 1 and wild * lamp or nil)
end
function M.set(f: Fighter, stance: string?)
	local s = stateOf(f)
	if s.stance == stance then return end
	s.stance, s.changedAt, s.restAt = stance, A.now(), A.now() + 1
	local low, lies = stance == "crouch", stance == "lie"
	local loud = low and (f.char:GetAttribute("WornPlate") or 0) >= N.Plate.from and not has(f, "QuietPlate")
	f.char:SetAttribute("Stance", stance)
	f.char:SetAttribute("Loud", loud or nil)
	M.noticed(f)
	if lies then A.mod(f, "LieLow", FOREVER, { good = true, veil = N.Lie.studs, attr = "Veil", value = N.Lie.studs }) else A.unmod(f, "LieLow") end
	A.FX.speed(f)
end

-- grass under somebody: a green ground, and no path or bare earth on it
local function grass(f: Fighter): boolean
	local hit = A.wall(f.root.Position, f.root.Position - Vector3.new(0, N.Grass.reach, 0))
	if not hit then return false end
	local kind = MEADOW and MEADOW.at(hit.Position.X, hit.Position.Z)
	if kind == "path" or kind == "earth" then return false end
	if hit.Instance:IsA("Terrain") then return hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass end
	if hit.Instance:GetAttribute("Ground") == "Grass" then return true end
	local h, s, v = hit.Instance.Color:ToHSV()
	return s > N.Grass.dull and v >= N.Grass.dark and h * 360 >= N.Grass.hue[1] and h * 360 <= N.Grass.hue[2]
end

-- where somebody can go down: on their own feet on dry ground, with nothing else going on
local function may(f: Fighter, want: string): boolean
	local char = f.char
	if f.state ~= "idle" and not (want == "crouch" and f.state == "casting") then return false end
	if f.hum.Sit or f.dash or f.sprinting or char:GetAttribute("Swim") or char:GetAttribute("Parkour") or char:GetAttribute("Traverse") or char:GetAttribute("Skinning") then return false end
	if A.FX.airborne(f) then return false end
	return want == "crouch" or not f.blocking and not CARDS.fighting(f.player)
end

function M.request(player: Player, a: any): (boolean, string?, Dict?)
	local want = type(a) == "table" and a.want
	local f = A and player.Character and A.of(player.Character)
	if not f or f.state == "dead" or f.state == "downed" then return false, nil, nil end
	if want == "lampOn" or want == "lampOff" then
		(require(ServerScriptService:WaitForChild("LampService")) :: any).light(f, want == "lampOn")
		return true, nil, nil
	end
	local s = stateOf(f)
	if s.stance == "carry" then -- any use of the key puts down whom you carry
		(require(ServerScriptService:WaitForChild("RescueService")) :: any).putDown(f)
		return true, nil, nil
	end
	if want == "stand" then
		M.set(f, nil)
		return true, nil, nil
	end
	if want == "camp" then
		local ok, words = (require(ServerScriptService:WaitForChild("CampService")) :: any).make(player)
		return ok, words, nil
	end
	if want ~= "crouch" and want ~= "sit" then return false, nil, nil end
	if A.now() - s.changedAt < N.Every then return false, nil, nil end
	if not may(f, want) then return false, want == "sit" and CARDS.fighting(player) and "Not in a fight." or nil, nil end
	M.set(f, if want == "sit" and has(f, "LieLow") and grass(f) then "lie" else want)
	return true, nil, nil
end
local function rests(stance: string?): boolean return stance == "sit" or stance == "lie" end

-- what ends it: every other thing a body does
local function over(f: Fighter, s: Dict): boolean
	local char, sitting = f.char, rests(s.stance)
	if f.state ~= "idle" and (sitting or f.state ~= "casting" and f.state ~= "parry") then return true end
	if f.atk or f.dash or f.sprinting or f.hum.Sit then return true end
	if char:GetAttribute("Parkour") or char:GetAttribute("Traverse") or char:GetAttribute("Swim") then return true end
	return sitting and (f.blocking or CARDS.fighting(f.player) or char:GetAttribute("Skinning") == true)
end

local function rest(f: Fighter, s: Dict)
	local t = A.now()
	if t < s.restAt or flatSpeed(f) > N.Sit.still then return end
	s.restAt = t + 1
	if f.hum.Health >= f.hum.MaxHealth then return end
	local more = has(f, "ShortRest") and N.ShortRest or 1
	for _, g in ipairs(A.friends(f, N.Warm.studs)) do
		if g ~= f and A.mates(f, g) and has(g, "WarmCompany") then
			more *= 1 + N.Warm.more
			break
		end
	end
	if A.comfort then more *= A.comfort(f) end -- a fire, a banner (CampService)
	f.hum.Health = math.min(f.hum.MaxHealth, f.hum.Health + N.Sit.health * more)
end

-- Braced: whoever runs into a low guard goes down. A rider loses the saddle
local function braced(f: Fighter, s: Dict)
	local B, t = N.Braced, A.now()
	if t - s.bracedAt < B.wait or not has(f, "Braced") then return end
	for _, g in ipairs(A.near(f, f.root.Position, B.studs)) do
		local off, v = A.flat(f.root.Position - g.root.Position), A.flat(g.root.AssemblyLinearVelocity)
		local seat = g.hum.SeatPart
		local horse = seat and seat.Parent and seat.Parent:GetAttribute("GallopSpeed") ~= nil
		if (horse or g.creature == B.boar or g.sprinting) and v.Magnitude >= B.speed and off.Magnitude > 0.05 and v.Unit:Dot(off.Unit) >= B.toward then
			s.bracedAt = t
			if horse then
				g.hum.Sit = false
				local weld = seat:FindFirstChild("SeatWeld")
				if weld then weld:Destroy() end
			end
			A.knock(g, -off.Unit, B.push)
			A.show(f.root.Position, "Spark", { target = g.char, id = "Braced" })
			return
		end
	end
end

-- F2, tab Fighter, row Body
function M.admin(player: Player, how: any): (boolean, string)
	local f = A and player.Character and A.of(player.Character)
	if not f or f.state == "dead" or f.state == "downed" then return false, "Stand up first." end
	local fear = require(ServerScriptService:WaitForChild("FearService")) :: any
	if how == "down" then A.FX.hurt(f, 1e5, nil, { Ill = "Fall" }) return true, "Down." end
	if how == "fear" then
		local near: Fighter? = nil
		A.FX.each(function(g: Fighter) if g ~= f and g.creature and (not near or (g.root.Position - f.root.Position).Magnitude < (near.root.Position - f.root.Position).Magnitude) then near = g end end)
		if near then fear.warn(f, near, 1.5, math.huge) return true, "Guard up within a second." end
		return fear.frighten(f, nil, 1.5), "No creature near: fear without a cause."
	end
	if how == "bright" or how == "dark" then fear.blind(f, how == "bright" and "Bright" or "Dark") return true, "Look." end
	if how == "fall" then A.FX.hurt(f, (require(ServerScriptService:WaitForChild("StaminaService")) :: any).fell(f, 60, false), nil, { Ill = "Fall" }) return true, "As after 60 studs." end
	return false, "Unknown."
end

function M.bind(api: any)
	A = api
	-- others don't see or hear a spell being charged by somebody who crouches; the sign that says how to answer it stays
	function A.quiet(f: Fighter): boolean return M.of(f) == "crouch" and has(f, "QuietCasting") end
end

function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		if not f.player then return end
		if M.of(f) == "carry" or M.of(f) == "carried" then return end
		if f.state == "downed" then
			if M.of(f) ~= "crawl" then M.set(f, has(f, "Crawl") and "crawl" or nil) end
			return
		end
		local s = kept[f]
		if not (s and s.stance) then return end
		if s.stance == "crawl" or over(f, s) then return M.set(f, nil) end
		if rests(s.stance) then rest(f, s) elseif f.blocking then braced(f, s) end
	end
	function out.speed(f: Fighter, speed: number): number
		speed = hooks.speed(f, speed)
		local stance = M.of(f)
		if rests(stance) then return 0 end
		return stance == "crouch" and not f.blocking and speed * N.Crouch.speed or speed
	end
	function out.regen(f: Fighter): number
		return hooks.regen(f) * (rests(M.of(f)) and has(f, "ShortRest") and N.ShortRest or 1)
	end
	function out.canSprint(f: Fighter): boolean
		if not hooks.canSprint(f) then return false end
		if M.of(f) and M.of(f) ~= "carry" then M.set(f, nil) end
		return true
	end
	function out.spawned(f: Fighter)
		hooks.spawned(f)
		kept[f] = nil
	end
	-- lying down with Crawl: the speed, and how long it lasts
	function out.crawl(f: Fighter): number return f.player and has(f, "Crawl") and N.Crawl.speed or 0 end
	function out.downTime(f: Fighter, seconds: number): number return f.player and has(f, "Crawl") and math.max(1, seconds - N.Crawl.sooner) or seconds end
	return out
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.FearService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: fear (the great creatures frighten whoever they see first) and blinding (fully charged bright or dark spells), with the cards about them: No Name for It, Hard Stare Back, Steady Company, Eyes Front, Night Eyes.
-- Dependencies: BodyConfig, CardEffects, AbilityService (handed in by bind), the character's Lantern light and the player attribute InCave. BodyClient shows it.
-- Public API: bind(A), over(hooks) -> hooks, around(model, studs, seconds) -> how many were warned (a roar), warn(fighter, by, seconds, studs) (a warning, then the fear), frighten(fighter, by, seconds) -> boolean, blind(fighter, "Bright" | "Dark"). Any creature of another thread may call warn.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local B = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, BLIND = B.Fear, B.Blind
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [string]: any }

local M = {}
local A: any
local has = CARDS.has
local kept: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function stateOf(f: Fighter): Dict
	local s = kept[f]
	if not s then
		s = { lookAt = 0, met = setmetatable({}, { __mode = "k" }) }
		kept[f] = s
	end
	return s
end
local function up(f: Fighter): boolean return f.state ~= "dead" and f.state ~= "downed" and f.hum.Health > 0 end

-- in a cave or outside at night, with nobody's light in the own hand
local function dark(f: Fighter): boolean
	local hour = Lighting.ClockTime
	local night = hour > BLIND.Night[1] or hour < BLIND.Night[2]
	if not (night or f.player and f.player:GetAttribute("InCave")) then return false end
	if A.lit and A.lit(f.root.Position) then return false end -- a campfire
	local light = f.char:FindFirstChildWhichIsA("PointLight", true)
	return not (light and light.Enabled)
end

-- how long a fear of so many seconds holds f. 0: not at all
local function lasts(f: Fighter, seconds: number): number
	if A.any(f, "sturdy") then return 0 end
	seconds = CARDS.fearFor(f, seconds) * (f.char:GetAttribute("SkillStunMul") or 1)
	if dark(f) then seconds *= N.Dark end
	for _, g in ipairs(A.friends(f, N.Company.studs)) do
		if g ~= f and A.mates(f, g) and has(g, "SteadyCompany") then return seconds * (1 - N.Company.less) end
	end
	return seconds
end

function M.frighten(f: Fighter, by: Fighter?, seconds: number): boolean
	if not up(f) then return false end
	seconds = lasts(f, seconds)
	if seconds <= 0 then return false end
	local calm = has(f, "NoNameForIt")
	A.mod(f, "Fear", seconds, {
		bad = true, by = by, speed = calm and 1 - N.Slow or N.Run, noGuard = not calm or nil, attr = "Afraid", value = calm and "slow" or "run",
		ends = function()
			if by and by.char.Parent and up(by) and up(f) and has(f, "HardStareBack") then A.mod(by, "StareBack", N.StareBack.time, { bad = true, by = f, speed = 1 - N.StareBack.slow }) end
		end,
	})
	if not A.has(f, "Fear") then return false end
	if not calm and by and f.player then CARDS.send(f.player, "Flee", { from = by.root.Position, time = seconds }) end
	return true
end

-- the warning, then the fear, unless the guard is up at that moment
function M.warn(f: Fighter, by: Fighter, seconds: number, studs: number)
	if f.player then CARDS.send(f.player, "Dread", { time = N.Warn }) end
	A.later(N.Warn, function()
		if not (f.char.Parent and by.char.Parent and up(f) and up(by)) or (f.root.Position - by.root.Position).Magnitude > studs * 1.3 then return end
		if f.blocking or f.state == "parry" then
			if f.player then CARDS.send(f.player, "Firm", {}) end
			return
		end
		M.frighten(f, by, seconds)
	end)
end

-- a creature's roar: everybody within studs whom it can see is warned, each at most once in N.Again seconds by the same creature
function M.around(model: Model, studs: number, seconds: number): number
	local by = A and A.of(model)
	if not by or not up(by) then return 0 end
	local n = 0
	A.FX.each(function(f: Fighter)
		if f == by or not f.player or not up(f) or (f.root.Position - by.root.Position).Magnitude > studs then return end
		local met = stateOf(f).met
		if A.now() < (met[by] or 0) or not A.sees(by, f) then return end
		met[by] = A.now() + N.Again
		n += 1
		M.warn(f, by, seconds, studs)
	end)
	return n
end

local function look(f: Fighter, s: Dict)
	A.FX.each(function(g: Fighter)
		local who = g.creature and N.Who[g.creature]
		if not who or g == f or not up(g) then return end
		if (g.root.Position - f.root.Position).Magnitude > who.studs or A.now() < (s.met[g] or 0) then return end
		if not A.sees(g, f) then return end
		s.met[g] = A.now() + N.Again
		M.warn(f, g, who.time, who.studs)
	end)
end

---------------------------------------------------------------------------
-- Blinding. The picture is the client's; the server says when and how long
---------------------------------------------------------------------------
function M.blind(f: Fighter, kind: string)
	if not f.player or not up(f) or has(f, "EyesFront") then return end
	local time = BLIND.Time * (kind == "Bright" and has(f, "NightEyes") and BLIND.NightEyes or 1)
	A.mod(f, "Blind", time, { bad = true, attr = "Blind", value = kind })
	if A.has(f, "Blind") then CARDS.send(f.player, "Blind", { kind = kind, time = time }) end
end

function M.bind(api: any)
	A = api
	local blow = A.blow
	function A.blow(c: Dict, g: Fighter, o: Dict): any
		local kind = c.full and c.def.magic and (BLIND.Bright[c.def.group] and "Bright" or BLIND.Dark[c.def.group] and "Dark") or nil
		if not kind or o.back then return blow(c, g, o) end
		o = table.clone(o)
		local done = o.done
		o.done = function(target: Fighter, what: string)
			if done then done(target, what) end
			if what == "hit" and not A.gentle(c.f, target) then M.blind(target, kind) end
		end
		return blow(c, g, o)
	end
end

function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		if not f.player or not up(f) then return end
		local s, t = stateOf(f), A.now()
		if t < s.lookAt then return end
		s.lookAt = t + N.Look
		look(f, s)
	end
	return out
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.StaminaService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what running and climbing cost, and falls that hurt, with the cards about them: Long Road, Runner's Heart, The Road Remembers, Climber's Arms, Tuck and Roll, Arrow Habit.
-- Dependencies: BodyConfig, CardEffects, AbilityService (handed in by bind); character attributes Parkour (ParkourServer), Traverse, Swim.
-- Public API: bind(A), over(hooks) -> hooks, fell(fighter, studs, rolled) -> damage. Character attribute Winded: nothing left to climb or run with (the climber slides down slowly).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local B = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, FALL = B.Stamina, B.Fall
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [string]: any }

local M = {}
local A: any
local has = CARDS.has
local HOLDS: { [string]: boolean } = { scale = true, climb = true, wallrun = true }
local kept: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function stateOf(f: Fighter): Dict
	local s = kept[f]
	if not s then
		s = { at = A.now(), runnerAt = -math.huge, runTill = -math.huge, top = f.root.Position.Y }
		kept[f] = s
	end
	return s
end
local function winded(f: Fighter, on: boolean)
	if (f.char:GetAttribute("Winded") == true) ~= on then f.char:SetAttribute("Winded", on or nil) end
end

---------------------------------------------------------------------------
-- Running and climbing
---------------------------------------------------------------------------
-- away from everyone near who fights
local function leaving(f: Fighter): boolean
	local v = A.flat(f.root.AssemblyLinearVelocity)
	if v.Magnitude < 1 then return false end
	local foe = CARDS.lastFoe(f)
	if not foe then return false end
	local off = A.flat(f.root.Position - foe.root.Position)
	return off.Magnitude > 0.1 and v.Unit:Dot(off.Unit) >= N.Runner.away
end
local function runCost(f: Fighter, s: Dict): number
	local t = A.now()
	if CARDS.fighting(f.player) then
		if t < s.runTill then return 0 end
		if t - s.runnerAt >= N.Runner.wait and has(f, "RunnersHeart") and leaving(f) then
			s.runnerAt, s.runTill = t, t + N.Runner.time
			return 0
		end
		return N.RunInFight
	end
	if t >= (s.roadAt or 0) then -- who is near changes slowly
		s.roadAt, s.road = t + 1, has(f, "TheRoadRemembers")
		if not s.road then for _, g in ipairs(A.friends(f, N.Road)) do if g.player and has(g, "TheRoadRemembers") and not CARDS.fighting(g.player) then s.road = true break end end end
	end
	return s.road and 0 or N.Run * (has(f, "LongRoad") and N.LongRoad or 1) * (A.breakfast and A.breakfast(f) or 1)
end
-- on the move on a wall, not hanging still
local function climbs(f: Fighter): boolean return f.root.AssemblyLinearVelocity.Magnitude >= N.ScaleMoves end
-- rest: what cards and spells leave of the usual recovery, 0 to 1 and over
local function moving(f: Fighter, s: Dict, dt: number, rest: number)
	local pose = f.char:GetAttribute("Parkour")
	if pose ~= s.pose then
		s.pose = pose
		local once = pose and N.Climb[pose]
		if once then f.resolve = math.max(0, f.resolve - once * (has(f, "ClimbersArms") and N.ClimbersArms or 1)) end
	end
	if pose == "scale" then
		if climbs(f) then
			f.resolve = math.max(0, f.resolve - N.Scale * (has(f, "ClimbersArms") and N.ClimbersArms or 1) * dt)
		elseif not f.char:GetAttribute("Winded") then
			A.gain(f, "stamina", N.Hang * rest * dt) -- some breath, unless it is gone already
		end
		if f.resolve < 1 then winded(f, true) end
	elseif f.sprinting then
		if A.flat(f.root.AssemblyLinearVelocity).Magnitude > 1 then f.resolve = math.max(math.min(f.resolve, N.Spare), f.resolve - runCost(f, s) * dt) end
		if f.resolve <= N.Spare then
			winded(f, true)
			f.sprinting = false
			f.char:SetAttribute("Sprinting", false)
			A.FX.speed(f)
		end
	elseif f.resolve >= N.Again then
		winded(f, false)
	end
end

---------------------------------------------------------------------------
-- Falls
---------------------------------------------------------------------------
function M.fell(f: Fighter, studs: number, rolled: boolean): number
	if rolled and studs <= FALL.TuckAndRoll and has(f, "TuckAndRoll") then return 0 end
	return B.fallHurt(studs) * (rolled and FALL.Roll or 1)
end
local function wet(f: Fighter): boolean
	return f.char:GetAttribute("Swim") ~= nil or f.hum:GetState() == Enum.HumanoidStateType.Swimming
end
local function falling(f: Fighter, s: Dict)
	local y, down = f.root.Position.Y, -f.root.AssemblyLinearVelocity.Y
	local char = f.char
	if f.hum.Sit or char:GetAttribute("Traverse") or HOLDS[char:GetAttribute("Parkour")] or wet(f) then
		s.top, s.fast = y, nil
		return
	end
	if not s.fast then
		if down >= FALL.Falling then s.fast = down elseif down <= 0 or y > s.top then s.top = y end
		return
	end
	s.fast = math.max(s.fast, down)
	if down > FALL.Landed then return end
	local studs = B.drop(s.top - y, s.fast, workspace.Gravity)
	s.top, s.fast = y, nil
	if B.fallHurt(studs) <= 0 then return end
	A.later(FALL.Wait, function()
		if not char.Parent or f.state == "dead" or f.state == "downed" or wet(f) or A.FX.airborne(f) then return end
		local hurt = M.fell(f, studs, char:GetAttribute("Parkour") == "roll")
		if hurt > 0 then A.FX.hurt(f, hurt, nil, { Ill = "Fall" }) end
	end)
end

-- Arrow Habit: a weapon thrown at the front of somebody who runs stops at their guard
local function catches(c: Dict, g: Fighter): boolean
	local by = c.f
	if not c.deed.thrown or c.def.magic or not g.player or not g.sprinting or g.state ~= "idle" or g.resolve < N.ArrowHabit.cost or not has(g, "ArrowHabit") then return false end
	local from = A.flat(by.root.Position - g.root.Position)
	return from.Magnitude > 0.1 and A.flat(g.root.CFrame.LookVector).Unit:Dot(from.Unit) >= N.ArrowHabit.front
end

function M.bind(api: any)
	A = api
	local blow = A.blow
	function A.blow(c: Dict, g: Fighter, o: Dict): any
		if not catches(c, g) then return blow(c, g, o) end
		A.gain(g, "stamina", -N.ArrowHabit.cost)
		A.show(g.root.Position, "Spark", { target = g.char, id = "ArrowHabit" })
		if o.done then o.done(g, "blocked") end
		return nil
	end
end

function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		if not f.player or f.state == "dead" then return end
		local s, t = stateOf(f), A.now()
		local dt = math.min(t - s.at, 0.1)
		s.at = t
		if f.state ~= "downed" then moving(f, s, dt, hooks.regen(f)) end
		falling(f, s)
	end
	-- nothing comes back while you run or climb; what hanging still gives back is in moving()
	function out.regen(f: Fighter): number
		if f.player and (f.sprinting or f.char:GetAttribute("Parkour") == "scale") then return 0 end
		return hooks.regen(f)
	end
	function out.canSprint(f: Fighter): boolean
		return hooks.canSprint(f) and not (f.player and f.char:GetAttribute("Winded"))
	end
	function out.spawned(f: Fighter)
		hooks.spawned(f)
		kept[f] = nil
		winded(f, false)
	end
	return out
end

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.CampConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number of camps, and of the cards that need one.
-- Dependencies: none.
-- Public API: the table itself.

return {
	Hold = 0.8, -- seconds the crouch key is held, while you sit, to light a fire
	Price = { id = "Coal", n = 1, name = "a piece of coal" },
	Every = 15, -- seconds between two fires of one player
	Ahead = 4, -- studs in front of whoever sits
	Apart = 30, Clear = 14, -- studs to the next camp; to a door, an anvil or anything else with a prompt
	Steep = 0.75, -- how level the ground must be (1: flat)
	Most = 30, -- fires at once on one server: then the oldest without anybody goes out
	Alone = 120, Look = 5, Keep = 60, -- seconds a fire burns with nobody within Keep studs; seconds between two looks
	Warm = { studs = 12, more = 1.5 }, -- sitting this near heals so many times as fast
	Light = 24, -- studs, for the lamp and for who counts as standing in the light
	Fire = { -- low flames between the logs: under a pot they end at its foot. The engine thins all of it on weak devices, and CookScene by quality level
		Far = 250, Slack = 15, Look = 1, -- studs from the camera where flames and flicker stop, and only the lamp burns on; seconds between two looks
		up = 0.42, wide = 1.1, power = 2.4, warm = 0.35, -- studs over the ground; studs across; how strong the lamp is; 0 to 1 from the flame's colour to the hottest
		Flame = { texture = "rbxasset://textures/particles/fire_main.dds", rate = 24, life = { 0.4, 0.8 }, speed = { 0.9, 1.7 }, spread = 9, turn = 20, size = { { 0, 0.7 }, { 0.3, 0.9 }, { 1, 0.15 } }, clear = { { 0, 0.55 }, { 0.2, 0.15 }, { 0.7, 0.35 }, { 1, 1 } }, glow = 0.85, lit = 0 },
		Sparks = { texture = "rbxasset://textures/particles/sparkles_main.dds", rate = 5, life = { 1.1, 2.2 }, speed = { 1.4, 2.8 }, spread = 24, turn = 90, size = { { 0, 0.16 }, { 1, 0.05 } }, clear = { { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } }, glow = 1, lit = 0 },
		Smoke = { texture = "rbxasset://textures/particles/smoke_main.dds", rate = 1.6, life = { 3, 4.5 }, speed = { 1.5, 2 }, spread = 4, turn = 25, size = { { 0, 0.35 }, { 1, 1.5 } }, clear = { { 0, 1 }, { 0.2, 0.76 }, { 1, 1 } }, glow = 0, lit = 1 },
		Share = { [0] = 0.5, 0.75, 1, 1 }, -- of the flames and sparks by quality level; smoke only from level 2
		Flicker = { power = 0.22, every = 0.31, reach = 0.06, beat = 0.47 }, -- the lamp: how far down it goes and in how many seconds, the same for how far it shines; the two never meet
	},
	Hammer = 50, -- Camp Hammer: the wear that is left
	Edge = { more = 0.03, time = 1800, studs = 10 },
	Trophy = { less = 0.05, time = 3600, rest = 5, away = 5.6, step = 2, -- seconds of sitting by it; studs from the fire, behind whoever sits there; how much higher or lower the ground may be there
		Of = { -- what can hang there -> the kinds of creature it speaks of
			{ id = "AlphaWolfPelt", name = "wolves", kinds = { Wolf = true } },
			{ id = "GreatBearHeart", piece = "Heart", name = "bears", kinds = { Bear = true } },
			{ id = "MoonmarkedPelt", name = "moonmarked wolves", kinds = { MoonmarkedWolf = true } },
		},
	},
	Banner = { studs = 30, more = 1.2, time = 600 },
	Truce = { studs = 15, time = 180 },
	Set = { -- the carved pieces in ServerStorage.CampSet: studs; at: the middle of the piece from its own origin (the front of a camp is -Z, trophy and cloth hang at +Z)
		Campfire = { size = { 3.558, 0.774, 3.586 }, at = { 0.072, 0.294, 0.038 } },
		PotRack = { size = { 3.517, 5.655, 3.761 }, at = { -0.366, 2.676, 0.144 } },
		Spit = { size = { 5.021, 3.052, 0.792 }, at = { 0.152, 1.365, 0.012 } },
		TrophyPost = { size = { 3.255, 4.871, 0.976 }, at = { 0.953, 2.258, -0.034 } },
		Pelt = { size = { 2.01, 3.502, 0.562 }, at = { 1.328, 2.948, 0.214 } },
		Heart = { size = { 1.217, 2.408, 0.872 }, at = { 1.437, 3.508, 0.13 } },
		Banner = { size = { 2.684, 9.414, 0.89 }, at = { -0.008, 4.548, 0.01 } },
		BannerCloth = { size = { 2.298, 4.659, 0.633 }, at = { -0.002, 6.109, 0.26 } },
		Bowl = { size = { 0.852, 0.447, 0.854 }, at = { -0.002, -0.059, 0.001 } },
		Ladle = { size = { 0.41, 1.716, 0.402 }, at = { 0.007, 0.696, -0.001 } },
		Stew = { size = { 1.598, 0.166, 1.598 }, at = { 0, 0.028, -0.002 } },
	},
}
]=] })
table.insert(NEW, { path = 'ServerScriptService.CampModels', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what a camp is made of: the fire in its ring of stones, a trophy on a post, a flower in a pot, a banner. Plain stand-ins from a few parts.
-- Dependencies: ElysiumTheme (colours), CampConfig, AlchemyData (the pieces of a flower).
-- Public API: fire(at, truce) -> Model; post(model, at), pot(model, at, id, parts) -> added to a fire; banner(at) -> Model; meadow(at, studs, count) -> Model? (Where They Fell); lamp(char, root, numbers) -> Model, PointLight.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local N = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CampConfig")) :: any
local T = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local CollectionService = game:GetService("CollectionService")
local SET = require(game:GetService("ServerScriptService"):WaitForChild("CampSet")) :: any -- the carved pieces, when they are there

local M = {}
local STONES, LOGS = 7, 3
local FIRE = N.Fire

local function folder(): Instance
	local f = workspace:FindFirstChild("Camps")
	if f then return f end
	local new = Instance.new("Folder")
	new.Name, new.Parent = "Camps", workspace
	return new
end
local function part(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, at, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function curve(list: { { number } }): NumberSequence
	local keys = {}
	for i, k in ipairs(list) do keys[i] = NumberSequenceKeypoint.new(k[1], k[2]) end
	return NumberSequence.new(keys)
end
local function burns(core: BasePart, name: string, color: ColorSequence)
	local n = FIRE[name]
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Color, e.Rate = name, n.texture, color, n.rate
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(n.life[1], n.life[2]), NumberRange.new(n.speed[1], n.speed[2]), Vector2.new(n.spread, n.spread)
	e.Rotation, e.RotSpeed = NumberRange.new(-n.turn, n.turn), NumberRange.new(-n.turn, n.turn)
	e.Size, e.Transparency = curve(n.size), curve(n.clear)
	e.LightEmission, e.LightInfluence, e.EmissionDirection = n.glow, n.lit, Enum.NormalId.Top
	e.Parent = core
end

function M.fire(at: Vector3, truce: boolean): Model
	local m = Instance.new("Model")
	m.Name = truce and "TruceFire" or "Campfire"
	local carved = SET.place(m, "Campfire", CFrame.new(at)) ~= nil
	for i = 1, carved and 0 or STONES do
		local turn = i / STONES * 2 * math.pi
		local size = Vector3.new(0.9, 0.55 + 0.1 * (i % 3), 0.7)
		part(m, "Stone", size, CFrame.new(at) * CFrame.Angles(0, turn, 0) * CFrame.new(0, size.Y * 0.35, 1.35) * CFrame.Angles(0.1 * (i % 2), 0.3 * (i % 3), 0), T.Sea.Finds.Metal, Enum.Material.Slate)
	end
	for i = 1, carved and 0 or LOGS do
		part(m, "Log", Vector3.new(0.35, 0.35, 1.9), CFrame.new(at) * CFrame.Angles(0, i / LOGS * math.pi, 0) * CFrame.new(0, 0.35, 0) * CFrame.Angles(0.25, 0, 0), T.Sea.Finds.Wood, Enum.Material.Wood)
	end
	-- other scripts look for this name: a blade is held in any fire (Red Iron)
	local core = part(m, "Flames", Vector3.new(FIRE.wide, 0.3, FIRE.wide), CFrame.new(at + Vector3.new(0, FIRE.up, 0)), T.Strike.Fire, Enum.Material.Neon)
	core.Transparency, core.CanQuery = 1, true
	local hot, cool = truce and T.Color.Ink or T.Strike.FireHot, truce and T.Color.Tide or T.Strike.Fire
	burns(core, "Flame", ColorSequence.new(hot, cool))
	burns(core, "Sparks", ColorSequence.new(hot, cool))
	burns(core, "Smoke", ColorSequence.new(T.Color.Fog))
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = cool:Lerp(hot, FIRE.warm), N.Light, FIRE.power, false, core
	CollectionService:AddTag(core, "CampFlames") -- each client lets it flicker (CookScene)
	m.PrimaryPart = core
	m.Parent = folder()
	return m
end

local function wood(m: Instance, name: string, size: Vector3, at: CFrame): Part return part(m, name, size, at, T.Sea.Finds.Wood, Enum.Material.Wood) end
-- at: on the ground; the trophy looks at the fire. what: "Pelt" or "Heart"
function M.post(m: Model, at: Vector3, fire: Vector3, what: string?)
	local p = CFrame.lookAt(at, at + (at - fire) * Vector3.new(1, 0, 1)) -- its front is +Z
	local hung = what or "Pelt"
	if SET.has("TrophyPost") and SET.has(hung) then
		SET.place(m, "TrophyPost", p)
		SET.place(m, hung, p)
		return
	end
	wood(m, "Post", Vector3.new(0.3, 4.6, 0.3), p * CFrame.new(0, 2.3, 0))
	wood(m, "Arm", Vector3.new(1.7, 0.22, 0.22), p * CFrame.new(0, 4.1, 0))
	part(m, "Trophy", Vector3.new(1.4, 1.9, 0.14), p * CFrame.new(0, 3, 0.16), T.Sea.Finds.Metal, Enum.Material.Fabric)
end
-- the flower itself, from the same pieces as those in the grass
function M.pot(m: Model, at: Vector3, id: string, parts: { [string]: any })
	local p = CFrame.new(at + Vector3.new(-2.5, 0, 0))
	part(m, "Pot", Vector3.new(0.9, 0.5, 0.9), p * CFrame.new(0, 0.25, 0), T.Sea.Finds.Metal, Enum.Material.Slate)
	local flowers = require(ReplicatedStorage:WaitForChild("Alchemy"):WaitForChild("AlchemyData")) :: any
	for name, spec in pairs(parts) do
		local b = flowers.newPart(id, name, 1) :: BasePart
		b.Anchored, b.CanCollide, b.CanTouch, b.CanQuery = true, false, false, false
		b.CFrame = p * CFrame.new(spec.offset + Vector3.new(0, 0.45, 0))
		b.Parent = m
	end
end
-- the small lamp at somebody's belt; its light is named for LampService and BodyClient
function M.lamp(char: Model, root: BasePart, n: any): (Model, PointLight)
	local m = Instance.new("Model")
	m.Name = "BeltLamp"
	local at = root.CFrame * CFrame.new(1.05, -0.95, -0.35)
	local glass = part(m, "Glass", Vector3.new(0.26, 0.34, 0.26), at, Color3.fromRGB(n.colour[1], n.colour[2], n.colour[3]), Enum.Material.Neon)
	for _, up in ipairs({ 0.21, -0.21 }) do part(m, "Cap", Vector3.new(0.34, 0.09, 0.34), at * CFrame.new(0, up, 0), T.Sea.Finds.Metal, Enum.Material.Metal) end
	for _, p in ipairs(m:GetChildren()) do
		if p:IsA("BasePart") then
			p.Massless, p.CastShadow = true, false
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = root, p, p
			p.Anchored = false
		end
	end
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness, light.Shadows, light.Parent = "BeltLight", glass.Color, n.range, n.power, false, glass
	m.Parent = char
	return m, light
end
-- a ring of the flowers of the fields around somebody who fell
function M.meadow(at: Vector3, studs: number, count: number): Model?
	local alchemy = ReplicatedStorage:FindFirstChild("Alchemy")
	local list = alchemy and alchemy:FindFirstChild("AlchemyFlowers")
	if not (alchemy and list) then return nil end
	local kinds = require(list) :: any
	local flowers = require(alchemy:WaitForChild("AlchemyData") :: any) :: any
	local m = Instance.new("Model")
	m.Name = "WhereTheyFell"
	for i = 1, count do
		local id = kinds.Order[(i - 1) % #kinds.Order + 1]
		local turn = i * 2.4 -- the golden angle: evenly spread without rows
		local p = CFrame.new(at) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, studs * math.sqrt(i / count) * 0.95)
		for name, spec in pairs(kinds[id].parts) do
			local b = flowers.newPart(id, name, 1) :: BasePart
			b.Anchored, b.CanCollide, b.CanTouch, b.CanQuery, b.CastShadow = true, false, false, false, false
			b.CFrame = p * CFrame.new(spec.offset)
			b.Parent = m
		end
	end
	m.Parent = folder()
	return m
end
-- toward: the cloth shows its front there
function M.banner(at: Vector3, toward: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "Banner"
	local away = (at - toward) * Vector3.new(1, 0, 1)
	local p = CFrame.lookAt(at, at + (if away.Magnitude > 0.05 then away else Vector3.zAxis))
	if SET.has("Banner") and SET.has("BannerCloth") then
		m.PrimaryPart = SET.place(m, "Banner", p)
		SET.place(m, "BannerCloth", p, 1, T.Color.Blood)
		m.Parent = folder()
		return m
	end
	m.PrimaryPart = wood(m, "Pole", Vector3.new(0.25, 9, 0.25), p * CFrame.new(0, 4.5, 0))
	wood(m, "Yard", Vector3.new(2.6, 0.18, 0.18), p * CFrame.new(0, 8.3, 0))
	part(m, "Cloth", Vector3.new(2.3, 4.2, 0.1), p * CFrame.new(0, 6.1, 0.1), T.Color.Blood, Enum.Material.Fabric)
	m.Parent = folder()
	return m
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.CampService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: camps: a fire anybody lights while they sit, what it gives, and the cards that need one (Warm Hands, Camp Hammer, Borrowed Edge, Trophy on the Wall, Hothouse, Banner, The Table Is Set).
-- Dependencies: CampConfig, CampModels, StanceService (who sits), CardEffects, CardDeeds (the card key), GearService (mending), ProgressionService (what a character keeps), AbilityService (handed in by bind), ServerStorage hooks CountItem, TakeItem, GiveItem.
-- Public API: bind(A), over(hooks) -> hooks, make(player) -> ok, words; near(position, studs) -> camp; admin(player). Fires stand in workspace.Camps.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local N = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CampConfig")) :: any
local MODELS = require(ServerScriptService:WaitForChild("CampModels")) :: any
local STANCE = require(ServerScriptService:WaitForChild("StanceService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [string]: any }
type Camp = { owner: Player, at: Vector3, model: Model, usedAt: number, trophy: any, out: boolean?, pot: boolean? }

local M = {}
local A: any
local has = CARDS.has
local camps: { Camp } = {}
local banners: { [Player]: { at: Vector3, model: Model, till: number, owner: Fighter } } = {}
local truces: { { at: Vector3, till: number, model: Model } } = {}
local litAt: { [Player]: number } = {}
local edges: { [Player]: { weapon: string, till: number } } = {}
local told: { [Player]: { [string]: number } } = {} -- until when somebody knows a kind of creature (Trophy on the Wall)
local rests: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any

local function hook(name: string, player: Player, ...): any
	local b = ServerStorage:FindFirstChild(name) :: any
	if not b then return nil end
	local ok, res = pcall(b.Invoke, b, player, ...)
	return ok and res or nil
end
local function say(f: Fighter, words: string): boolean
	A.FX.say(f, words)
	return false
end
local function sits(f: Fighter): boolean
	local stance = STANCE.of(f)
	return stance == "sit" or stance == "lie"
end
local function today(): number return math.floor(os.time() / 86400) end
local function progress(): any return require(ServerScriptService:WaitForChild("ProgressionService")) end

---------------------------------------------------------------------------
-- The fire
---------------------------------------------------------------------------
function M.near(at: Vector3, studs: number): Camp?
	local best, least = nil, studs
	for _, c in ipairs(camps) do
		local far = (c.at - at).Magnitude
		if far <= least then best, least = c, far end
	end
	return best
end
local function own(f: Fighter): Camp?
	for _, c in ipairs(camps) do if c.owner == f.player and (c.at - f.root.Position).Magnitude <= N.Warm.studs then return c end end
	return nil
end
local function out(c: Camp)
	if c.out then return end
	c.out = true
	c.model:Destroy()
	local i = table.find(camps, c)
	if i then table.remove(camps, i) end
end
local function watch(c: Camp)
	A.later(N.Look, function()
		if c.out then return end
		A.FX.each(function(f: Fighter) if f.player and (f.root.Position - c.at).Magnitude <= N.Keep then c.usedAt = A.now() end end)
		if A.now() - c.usedAt >= N.Alone and not progress().jobPerk(c.owner, "Home Fire") then out(c) else watch(c) end
	end)
end
-- level, solid ground that nobody has a use for; anything that floats or moves is no ground
local function place(f: Fighter): (Vector3?, string?)
	local ahead = f.root.Position + A.flat(f.root.CFrame.LookVector).Unit * N.Ahead
	if A.wall(f.root.Position, ahead) then return nil, "There is no room for a fire here." end
	local hit = A.wall(ahead + Vector3.new(0, 2, 0), ahead - Vector3.new(0, 7, 0))
	if not hit or hit.Normal.Y < N.Steep or hit.Instance.Anchored == false then return nil, "A fire needs level ground." end
	if hit.Material == Enum.Material.Water then return nil, "A fire needs dry ground." end
	if M.near(hit.Position, N.Apart) then return nil, "There is a camp close by already." end
	for _, p in ipairs(workspace:GetPartBoundsInRadius(hit.Position, N.Clear)) do
		if p:FindFirstChildWhichIsA("ProximityPrompt") then return nil, "Not so close to other people's work." end
	end
	return hit.Position, nil
end
local function light(f: Fighter, at: Vector3)
	local player = f.player
	for i = #camps, 1, -1 do if camps[i].owner == player then out(camps[i]) end end
	if #camps >= N.Most then
		local oldest = camps[1]
		for _, c in ipairs(camps) do if c.usedAt < oldest.usedAt then oldest = c end end
		out(oldest)
	end
	local c: Camp = { owner = player, at = at, model = MODELS.fire(at, false), usedAt = A.now(), trophy = nil }
	table.insert(camps, c)
	watch(c)
	local flower = progress().keep(player, "flower")
	if flower then M.grow(c, flower) end
end
function M.make(player: Player): (boolean, string?)
	local f = A and player.Character and A.of(player.Character)
	if not f or not sits(f) then return false, "Sit down first." end
	if CARDS.fighting(player) then return false, "Not in a fight." end
	if A.now() - (litAt[player] or -math.huge) < N.Every then return false, "Wait a moment before the next fire." end
	local at, words = place(f)
	if not at then return false, words end
	if not has(f, "WarmHands") and (hook("TakeItem", player, N.Price.id, N.Price.n) or 0) < N.Price.n then return false, ("You need %s for a fire."):format(N.Price.name) end
	litAt[player] = A.now()
	light(f, at)
	return true, nil
end

-- how many times as fast somebody who sits is healed
local function comfort(f: Fighter): number
	local more = M.near(f.root.Position, N.Warm.studs) and N.Warm.more or 1
	for _, b in pairs(banners) do
		if b.till > A.now() and (b.at - f.root.Position).Magnitude <= N.Banner.studs and (b.owner == f or A.mates(b.owner, f)) then return more * N.Banner.more end
	end
	return more
end
local function truce(f: Fighter): boolean
	for i = #truces, 1, -1 do
		local t = truces[i]
		if t.till > A.now() and (t.at - f.root.Position).Magnitude <= N.Truce.studs then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- The cards
---------------------------------------------------------------------------
local function catalogue(): any
	local alchemy = ReplicatedStorage:FindFirstChild("Alchemy")
	local list = alchemy and alchemy:FindFirstChild("AlchemyFlowers")
	return list and require(list) or nil
end
function M.grow(c: Camp, id: string)
	local list = catalogue()
	local def = list and list[id]
	if c.pot or not def then return end
	c.pot = true
	MODELS.pot(c.model, c.at, id, def.parts)
end
local function cards(KEYED: { [string]: (Fighter, Vector3) -> boolean })
	function KEYED.CampHammer(f: Fighter): boolean
		if not f.player or not M.near(f.root.Position, N.Warm.studs) then return say(f, "You need a campfire.") end
		if (require(ServerScriptService:WaitForChild("GearService")) :: any).campMend(f.player, N.Hammer) then return true end
		return say(f, "Nothing here is worn that far.")
	end
	function KEYED.BorrowedEdge(f: Fighter): boolean
		if not M.near(f.root.Position, N.Warm.studs) then return say(f, "You need a campfire.") end
		local best, least = nil, N.Edge.studs
		for _, g in ipairs(A.friends(f, N.Edge.studs)) do
			local far = (g.root.Position - f.root.Position).Magnitude
			if g ~= f and g.player and g.weapon ~= "Fists" and far <= least then best, least = g, far end
		end
		if not best then return say(f, "Nobody near holds a weapon.") end
		edges[best.player] = { weapon = best.weapon, till = A.now() + N.Edge.time }
		A.show(best.root.Position, "Spark", { target = best.char, id = "BorrowedEdge" })
		A.FX.say(best, "Your weapon has been sharpened.")
		return true
	end
	function KEYED.TrophyOnTheWall(f: Fighter): boolean
		local c = own(f)
		if not c then return say(f, "You need your own campfire.") end
		if c.trophy then return say(f, "Something hangs here already.") end
		for _, t in ipairs(N.Trophy.Of) do
			if (hook("CountItem", f.player, t.id) or 0) > 0 then
				c.trophy = t
				local spot = A.floor(c.at + Vector3.new(N.Trophy.away, 0, 0))
				if math.abs(spot.Y - c.at.Y) > N.Trophy.step then spot = c.at + Vector3.new(N.Trophy.away, 0, 0) end
				MODELS.post(c.model, spot, c.at, t.piece)
				return true
			end
		end
		return say(f, "You need a rare piece of a wolf or a bear.")
	end
	function KEYED.Hothouse(f: Fighter): boolean
		local c = own(f)
		if not c then return say(f, "You need your own campfire.") end
		local keep = progress().keep
		local flower = keep(f.player, "flower")
		if not flower then
			for _, id in ipairs((catalogue() or { Order = {} }).Order) do
				if (hook("TakeItem", f.player, id, 1) or 0) > 0 then
					keep(f.player, "flower", id)
					keep(f.player, "flowerDay", today())
					M.grow(c, id)
					return true
				end
			end
			return say(f, "You need a flower to plant.")
		end
		if (keep(f.player, "flowerDay") or 0) >= today() then return say(f, "It has not grown back yet.") end
		if hook("GiveItem", f.player, flower, 1) ~= 0 then return say(f, "Your bag is full.") end
		keep(f.player, "flowerDay", today())
		return true
	end
	function KEYED.Banner(f: Fighter): boolean
		if CARDS.fighting(f.player) then return say(f, "Not in a fight.") end
		local old = banners[f.player]
		if old then old.model:Destroy() end
		local b = { at = A.floor(f.root.Position + f.root.CFrame.LookVector * 2), till = A.now() + N.Banner.time, owner = f } :: any
		b.model = MODELS.banner(b.at, f.root.Position)
		banners[f.player] = b
		A.later(N.Banner.time, function()
			b.model:Destroy()
			for p, x in pairs(banners) do if x == b then banners[p] = nil end end
		end)
		return true
	end
	function KEYED.TheTableIsSet(f: Fighter): boolean
		if CARDS.fighting(f.player) then return say(f, "Not in a fight.") end
		local keep = progress().keep
		if (keep(f.player, "truceDay") or 0) >= today() then return say(f, "Once a day.") end
		local at = A.floor(f.root.Position + f.root.CFrame.LookVector * 3)
		keep(f.player, "truceDay", today())
		local t = { at = at, till = A.now() + N.Truce.time, model = MODELS.fire(at, true) }
		table.insert(truces, t)
		A.later(N.Truce.time, function()
			t.model:Destroy()
			local i = table.find(truces, t)
			if i then table.remove(truces, i) end
		end)
		return true
	end
end

---------------------------------------------------------------------------
function M.bind(api: any)
	A = api
	A.comfort = comfort
	function A.lit(at: Vector3): boolean return M.near(at, N.Light) ~= nil end
	cards(A.CardDeeds.Keyed)
end

-- sitting by a trophy: after a moment you know what you may meet
local function learn(f: Fighter)
	local s = rests[f]
	if not s then
		s = { lookAt = 0 }
		rests[f] = s
	end
	local t = A.now()
	if t < s.lookAt then return end
	s.lookAt = t + 1
	local c = sits(f) and M.near(f.root.Position, N.Warm.studs) or nil
	if not (c and c.trophy) then
		s.since = nil
		return
	end
	s.since = s.since or t
	if t - s.since < N.Trophy.rest then return end
	local known = told[f.player] or {}
	told[f.player] = known
	local new = false
	for kind in pairs(c.trophy.kinds) do
		if (known[kind] or 0) < t then new = true end
		known[kind] = t + N.Trophy.time
	end
	if new then A.FX.say(f, ("For an hour %s do you less harm."):format(c.trophy.name)) end
end

function M.over(hooks: any): any
	local o = setmetatable({}, { __index = hooks })
	function o.tick(f: Fighter)
		hooks.tick(f)
		if f.player and #camps > 0 then learn(f) end
	end
	function o.gentle(f: Fighter, by: Fighter): boolean return hooks.gentle(f, by) or #truces > 0 and (truce(f) or truce(by)) end
	function o.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		if #truces > 0 and by and by ~= f and (truce(f) or truce(by)) then return 0 end
		amount = hooks.damage(f, amount, by, atk, a, blocking)
		if not by or by == f then return amount end
		local edge = by.player and f.creature and a and not a.ability and edges[by.player]
		if edge and edge.till > A.now() and edge.weapon == by.weapon then amount *= 1 + N.Edge.more end
		local known = f.player and by.creature and told[f.player]
		if known and (known[by.creature] or 0) > A.now() then amount *= 1 - N.Trophy.less end
		return amount
	end
	return o
end

-- F2, tab Fighter, row Camp: a fire in front of you, without coal and without sitting
function M.admin(player: Player): (boolean, string)
	local f = A and player.Character and A.of(player.Character)
	if not f then return false, "Play a character first." end
	local at, words = place(f)
	if not at then return false, words or "" end
	light(f, at)
	return true, "A fire. Sit down by it: hold C."
end

Players.PlayerRemoving:Connect(function(player: Player)
	for i = #camps, 1, -1 do if camps[i].owner == player then out(camps[i]) end end
	local b = banners[player]
	if b then b.model:Destroy() end
	banners[player], litAt[player], edges[player], told[player] = nil, nil, nil, nil
end)

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.RescueService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the fallen: raising a group member by hand, carrying them away over the shoulder, and the cards about it (Broad Back, Where They Fell).
-- Dependencies: BodyConfig (Rescue), LowStances (Carried.at, when it is there), CampModels (flowers), StanceService (stances "carry" and "carried"), CardEffects (who has which card), AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks, putDown(fighter), carriedBy(fighter) -> fighter?, admin(player). Prompts carry the tag Fallen; BodyClient shows them to the group only.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BODY = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, ON = BODY.Rescue, BODY.On
local MODELS = require(ServerScriptService:WaitForChild("CampModels")) :: any
local STANCE = require(ServerScriptService:WaitForChild("StanceService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Dict = { [string]: any }
type Load = { by: Fighter, who: Fighter, weld: Weld, light: { [BasePart]: boolean } }

local M = {}
local A: any
local has = CARDS.has
local loads: { [Fighter]: Load } = {} -- by who carries
local carried: { [Fighter]: Load } = {} -- by who is carried
local fallen: { [Fighter]: { ProximityPrompt } } = {}
local raising: { [Fighter]: { who: Fighter, at: number } } = {}
local meadows: { { at: Vector3, till: number, by: Fighter, model: Model? } } = {} -- Where They Fell

local function up(f: Fighter?): boolean return f ~= nil and f.char.Parent ~= nil and f.state ~= "dead" and f.state ~= "downed" end
local function apart(f: Fighter, g: Fighter): number return (f.root.Position - g.root.Position).Magnitude end
function M.carriedBy(f: Fighter): Fighter? return carried[f] and carried[f].by or nil end

---------------------------------------------------------------------------
-- Where They Fell
---------------------------------------------------------------------------
local function among(f: Fighter): boolean
	for _, m in ipairs(meadows) do
		if m.till > A.now() and (m.at - f.root.Position).Magnitude <= N.Meadow.studs and (m.by == f or A.mates(m.by, f)) then return true end
	end
	return false
end
-- how long the key is held, for everybody who lies there now
local function pace()
	for g, prompts in pairs(fallen) do prompts[1].HoldDuration = N.Raise.time * (among(g) and N.Meadow.faster or 1) end
end
local function bloom(who: Fighter)
	local by: Fighter? = nil
	A.FX.each(function(g: Fighter) if not by and g.player and has(g, "WhereTheyFell") and (g == who or A.mates(g, who)) then by = g end end)
	if not by then return end
	local at = A.floor(who.root.Position)
	local m = { at = at, till = A.now() + N.Meadow.time, by = by, model = MODELS.meadow(at, N.Meadow.studs, N.Meadow.flowers) }
	table.insert(meadows, m)
	pace()
	A.later(N.Meadow.time, function()
		if m.model then m.model:Destroy() end
		local i = table.find(meadows, m)
		if i then table.remove(meadows, i) end
		pace()
	end)
end

---------------------------------------------------------------------------
-- Carrying
---------------------------------------------------------------------------
-- where on the back: the drawn clips know it better than the stand-in poses do, so their number wins once they are in the game
local place: { number }? = nil
local function onTheBack(): { number }
	if place then return place end
	local drawn = ReplicatedStorage:FindFirstChild("LowStances")
	local ok, clips = false, nil :: any
	if drawn then ok, clips = pcall(require, drawn :: any) end
	local at = ok and type(clips) == "table" and type(clips.Carried) == "table" and clips.Carried.at
	local found: { number } = if type(at) == "table" and #at == 3 then at else N.Carry.at
	place = found
	return found
end
-- whoever is carried weighs nothing and has no say: one body, moved by the one who walks
local function pickUp(f: Fighter, g: Fighter)
	local at = onTheBack()
	local OVER = CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-90), 0, 0)
	local weld = Instance.new("Weld")
	local light: { [BasePart]: boolean } = {}
	for _, p in ipairs(g.char:GetDescendants()) do
		if p:IsA("BasePart") then
			light[p] = p.Massless
			p.Massless = true
		end
	end
	local load: Load = { by = f, who = g, weld = weld, light = light }
	loads[f], carried[g] = load, load
	STANCE.set(g, "carried")
	STANCE.set(f, "carry")
	g.hum.PlatformStand = true
	f.root.RootPriority = 1
	weld.Name, weld.Part0, weld.Part1, weld.C0, weld.Parent = "Carry", f.root, g.root, OVER, f.root
	for _, prompt in ipairs(fallen[g] or {}) do prompt.Enabled = false end
	A.FX.speed(f)
end
function M.putDown(f: Fighter)
	local load = loads[f]
	if not load then return end
	local g = load.who
	loads[f], carried[g] = nil, nil
	load.weld:Destroy()
	for p, was in pairs(load.light) do if p.Parent then p.Massless = was end end
	if f.root.Parent then f.root.RootPriority = 0 end
	if STANCE.of(f) == "carry" then STANCE.set(f, nil) end
	if STANCE.of(g) == "carried" then STANCE.set(g, nil) end
	if not (g.char.Parent and g.root.Parent) then return end
	g.hum.PlatformStand = false
	if f.root.Parent then
		local ahead = f.root.Position + A.flat(f.root.CFrame.LookVector).Unit * N.Carry.ahead
		local at = A.wall(f.root.Position, ahead) and f.root.Position or ahead
		g.root.CFrame = f.root.CFrame.Rotation + at
		g.root.AssemblyLinearVelocity = Vector3.zero
	end
	if g.player then pcall(function() g.root:SetNetworkOwner(g.player) end) end
	for _, prompt in ipairs(fallen[g] or {}) do prompt.Enabled = true end
end

---------------------------------------------------------------------------
-- The two prompts on a body
---------------------------------------------------------------------------
local function helper(player: Player, g: Fighter): Fighter?
	local f = player.Character and A.of(player.Character)
	if not f or f == g or not up(f) or g.state ~= "downed" or carried[g] or loads[f] then return nil end
	if f.hum.Sit or f.char:GetAttribute("Swim") or apart(f, g) > N.Reach + 3 or not A.mates(f, g) then return nil end
	return f
end
local function stop(f: Fighter)
	if not raising[f] then return end
	raising[f] = nil
	if STANCE.of(f) == "crouch" then STANCE.set(f, nil) end
	if f.player then CARDS.send(f.player, "LetGo", {}) end
end
local function prompt(g: Fighter, name: string, key: Enum.KeyCode, pad: Enum.KeyCode, hold: number, row: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name, p.ActionText, p.ObjectText = name, name, g.player and (g.player:GetAttribute("CharacterName") or g.player.DisplayName) or "Training dummy"
	p.KeyboardKeyCode, p.GamepadKeyCode, p.HoldDuration = key, pad, hold
	p.MaxActivationDistance, p.RequiresLineOfSight, p.UIOffset = N.Reach, false, Vector2.new(0, row * 76)
	p.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	CollectionService:AddTag(p, "Fallen")
	p.Parent = g.root
	return p
end
local function lies(g: Fighter)
	local raise = prompt(g, "Raise", Enum.KeyCode.E, Enum.KeyCode.ButtonX, N.Raise.time * (among(g) and N.Meadow.faster or 1), 0)
	local carry = prompt(g, "Carry", Enum.KeyCode.G, Enum.KeyCode.ButtonY, N.Carry.hold, 1)
	fallen[g] = { raise, carry }
	raise.PromptButtonHoldBegan:Connect(function(player: Player)
		local f = helper(player, g)
		if not f then return end
		raising[f] = { who = g, at = A.now() }
		STANCE.set(f, "crouch")
	end)
	raise.PromptButtonHoldEnded:Connect(function(player: Player)
		local f = player.Character and A.of(player.Character)
		-- the end of the hold and its success arrive together: let the success be heard first
		task.defer(function() if f and raising[f] and raising[f].who == g then stop(f) end end)
	end)
	raise.Triggered:Connect(function(player: Player)
		local f = helper(player, g)
		local work = f and raising[f]
		if not f or not work or work.who ~= g or A.now() - work.at < raise.HoldDuration * N.Raise.trust then return end
		stop(f)
		A.FX.raise(g, g.hum.MaxHealth * N.Raise.health)
		A.show(g.root.Position, "Spark", { target = g.char, id = "GetUp" })
	end)
	carry.Triggered:Connect(function(player: Player)
		local f = helper(player, g)
		if f and f.state == "idle" and not f.blocking and not f.atk then
			stop(f)
			pickUp(f, g)
		end
	end)
end
local function rises(g: Fighter)
	local load = carried[g]
	if load then M.putDown(load.by) end
	for _, p in ipairs(fallen[g] or {}) do p:Destroy() end
	fallen[g] = nil
end

---------------------------------------------------------------------------
function M.bind(api: any) A = api end

function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		local down = f.state == "downed" and ON.fallen == 1
		if down and not fallen[f] then
			bloom(f)
			lies(f)
		elseif not down and fallen[f] then
			rises(f)
		end
		if loads[f] and (f.state ~= "idle" or f.atk or f.dash or f.blocking or f.hum.Sit or f.char:GetAttribute("Swim") or f.char:GetAttribute("Traverse") or not loads[f].who.char.Parent or not A.mates(f, loads[f].who)) then M.putDown(f) end
		local work = raising[f]
		if work and (not up(f) or work.who.state ~= "downed" or carried[work.who] or f.atk or f.dash or f.blocking or apart(f, work.who) > N.Reach + 3) then stop(f) end
		if #meadows > 0 and not down and among(f) then A.mod(f, "WhereTheyFell", 0.3, { good = true, steady = true }) end
	end
	-- a blow breaks off the raising, and makes the one who carries let go
	function out.damaged(f: Fighter, by: Fighter?, before: number, after: number)
		hooks.damaged(f, by, before, after)
		if raising[f] and after < before and by and by ~= f then stop(f) end
	end
	function out.speed(f: Fighter, speed: number): number
		speed = hooks.speed(f, speed)
		return loads[f] and not has(f, "BroadBack") and speed * N.Carry.speed or speed
	end
	function out.canSprint(f: Fighter): boolean
		if loads[f] and not has(f, "BroadBack") then return false end
		return hooks.canSprint(f)
	end
	function out.spawned(f: Fighter)
		hooks.spawned(f)
		-- bodies that left the world take their prompts, loads and work with them
		for g in pairs(fallen) do if not g.char.Parent then rises(g) end end
		for g in pairs(loads) do if not g.char.Parent then M.putDown(g) end end
		for g in pairs(raising) do if not g.char.Parent then raising[g] = nil end end
	end
	return out
end

-- F2, tab Fighter, row Fallen: the nearest of your group goes down
function M.admin(player: Player): (boolean, string)
	local f = A and player.Character and A.of(player.Character)
	local best: Fighter? = nil
	if f then
		A.FX.each(function(g: Fighter) if g ~= f and not g.creature and up(g) and A.mates(f, g) and (not best or apart(f, g) < apart(f, best)) then best = g end end)
	end
	if not best then return false, "Group, Joins first, beside a training dummy." end
	A.FX.hurt(best, 1e5, nil, { Ill = "Fall" })
	return true, "Down. Hold E to raise, G to carry, C to put down."
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.FootworkCards', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: ten cards about weight, cover and care: Follow the Weight, Dust Cloud, Wind-Up, Let Them Flinch, Half-Sword, Tower and Gate, Slip Away, Gone, Needlework (Loyal Horse lives in MountServer).
-- Dependencies: BodyConfig (Footwork), GearConfig (armour), CardEffects, FearService (dust in the eyes), AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Progression = ReplicatedStorage:WaitForChild("Progression")

local N = (require(Progression:WaitForChild("BodyConfig")) :: any).Footwork
local G = require(Progression:WaitForChild("GearConfig")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any
local FEAR = require(ServerScriptService:WaitForChild("FearService")) :: any

type Fighter = any
type State = { atk: any, judged: any, raised: any, foes: { [Fighter]: boolean }, dash: any, slip: { at: number, foe: Fighter }?, dustAt: number, slipAt: number, goneAt: number }

local M = {}
local A: any
local has = CARDS.has
local kept: { [Fighter]: State } = setmetatable({}, { __mode = "k" }) :: any
local function stateOf(f: Fighter): State
	local s = kept[f]
	if not s then
		s = { foes = {}, dustAt = -math.huge, slipAt = -math.huge, goneAt = -math.huge } :: any
		kept[f] = s
	end
	return s
end
local function armed(f: Fighter, id: string, class: string): boolean return has(f, id) and A.classOf(f) == class end
local function gain(f: Fighter, amount: number) f.resolve = math.min(f.char:GetAttribute("MaxResolve") or 100, f.resolve + amount) end
local function heavy(a: any): boolean return a ~= nil and a.kind == "heavy" and not a.ability end

-- a heavy blow that came down on nothing
local function missed(f: Fighter, s: State)
	if armed(f, "FollowTheWeight", "Heavy") then gain(f, N.Weight) end
	if armed(f, "DustCloud", "Heavy") and A.now() - s.dustAt >= N.Dust.wait then
		s.dustAt = A.now()
		A.show(f.root.Position, "Smoke", { at = f.root.Position, radius = N.Dust.studs, time = N.Dust.time })
		for _, g in ipairs(A.near(f, f.root.Position, N.Dust.studs)) do if not A.gentle(f, g) then FEAR.blind(g, "Dark") end end
	end
end

-- the raised blow: who dodges or guards too early pays for it
local function tempt(f: Fighter, s: State)
	local a = f.atk
	local up = a ~= nil and a.charging == true and a or nil
	if up ~= s.raised then
		s.raised = up
		table.clear(s.foes)
		if has(f, "WindUp") then A.FX.speed(f) end
		if up and armed(f, "LetThemFlinch", "Heavy") then for _, g in ipairs(A.near(f, f.root.Position, N.Flinch.studs)) do s.foes[g] = g.blocking == true or g.dash ~= nil end end
		return
	end
	if not up or up.flinched or not armed(f, "LetThemFlinch", "Heavy") then return end
	for _, g in ipairs(A.near(f, f.root.Position, N.Flinch.studs)) do
		local busy = g.blocking == true or g.dash ~= nil
		if busy and s.foes[g] == false then
			up.flinched = true
			A.show(f.root.Position, "Spark", { target = f.char, id = "LetThemFlinch" })
			return
		end
		s.foes[g] = busy
	end
end

-- Slip Away: whoever watched you at the start of the dodge has lost you at its end
local function watcher(f: Fighter): Fighter?
	local last = CARDS.lastFoe(f)
	if last and A.alive(last) and (last.root.Position - f.root.Position).Magnitude <= N.Slip.studs and A.sees(last, f) then return last end
	local best: Fighter? = nil
	local least = N.Slip.studs
	for _, g in ipairs(A.near(f, f.root.Position, N.Slip.studs)) do
		local far = (g.root.Position - f.root.Position).Magnitude
		if far <= least and not A.mates(f, g) and A.sees(g, f) then best, least = g, far end
	end
	return best
end
local function hidden(f: Fighter, by: Fighter): boolean
	if not A.sees(by, f) then return true end
	local from = by.root.Position
	local way = A.flat(f.root.Position - from)
	if way.Magnitude < 1 then return false end
	local found = false
	A.FX.each(function(g: Fighter)
		if g == f or g == by or not A.alive(g) then return end
		local off = A.flat(g.root.Position - from)
		local along = off:Dot(way.Unit)
		if along > 1 and along < way.Magnitude - 1 and (off - way.Unit * along).Magnitude <= N.Slip.wide then found = true end
	end)
	return found
end
local function slip(f: Fighter, s: State)
	local t = A.now()
	if f.dash ~= s.dash then
		s.dash = f.dash
		if f.dash and t - s.slipAt >= N.Slip.wait then
			local by = watcher(f)
			s.slip = by and { at = t + N.Slip.after, foe = by } or nil
		end
	end
	local w = s.slip
	if not w or t < w.at then return end
	s.slip = nil
	if not A.alive(w.foe) or not hidden(f, w.foe) then return end
	s.slipAt = t
	gain(f, N.Slip.stamina)
	if has(f, "Gone") and t - s.goneAt >= N.Gone.wait then
		s.goneAt = t
		A.mod(f, "Gone", N.Gone.time, { good = true, veil = 0, attr = "Veil", value = 0 })
	end
end

function M.bind(api: any)
	A = api
	-- Needlework: a bandage on yourself also helps the friend who needs it most
	function CARDS.bandaged(f: Fighter, amount: number)
		if not has(f, "Needlework") then return end
		local best: Fighter? = nil
		local least = 1
		for _, g in ipairs(A.friends(f, N.Needle.studs)) do
			local share = g.hum.Health / g.hum.MaxHealth
			if g ~= f and A.mates(f, g) and share < least then best, least = g, share end
		end
		if best then best.hum.Health = math.min(best.hum.MaxHealth, best.hum.Health + amount * N.Needle.share) end
	end
end
function M.over(hooks: any): any
	local o = setmetatable({}, { __index = hooks })
	function o.tick(f: Fighter)
		hooks.tick(f)
		if not f.player and not f.cards then return end
		local s = stateOf(f)
		if f.state == "recovery" and heavy(f.atk) and s.judged ~= f.atk then
			s.judged = f.atk
			if next(f.atk.hits) == nil then missed(f, s) end
		end
		if s.raised or f.atk and f.atk.charging then tempt(f, s) end
		if s.slip or f.dash ~= s.dash then
			if has(f, "SlipAway") then slip(f, s) else s.dash, s.slip = f.dash, nil end
		end
	end
	function o.speed(f: Fighter, speed: number): number
		speed = hooks.speed(f, speed)
		return f.atk and f.atk.charging and not f.atk.freed and armed(f, "WindUp", "Heavy") and speed / N.AttackMove or speed
	end
	function o.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		amount = hooks.damage(f, amount, by, atk, a, blocking)
		if not by or by == f or not heavy(a) then return amount end
		if a.flinched then amount *= 1 + N.Flinch.more end
		if armed(by, "HalfSword", "Medium") then
			-- give back a fifth of what the armour took
			local stops = G.guard(f.char:GetAttribute("GearArmor") or 0)
			amount *= (1 - stops * (1 - N.Half.less)) / (1 - stops)
		end
		return amount
	end
	function o.poise(f: Fighter, amount: number, by: Fighter, a: any, blocking: boolean?): number
		amount = hooks.poise(f, amount, by, a, blocking)
		if heavy(a) and armed(by, "HalfSword", "Medium") then amount *= 1 - N.Half.poise end
		if blocking and a.ability and a.magic and armed(f, "TowerAndGate", "Heavy") then amount *= 1 - N.Gate end
		return amount
	end
	return o
end

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.BeastLore', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what every creature is weak to and what it resists, and the numbers of the cards about it (Read the Beast, Lecture, Miner's Arm).
-- Dependencies: none. Ids are those of SkillConfig.Creatures and CreatureData.Kinds; kinds of blows are the weapon classes and the magic schools.
-- Public API: More, Less, Look, Lecture, Stone, Of[creature] = { weak, resists, stone }, Words[kind], of(creature), mul(creature, class?, school?) -> number, line(list) -> text.

type Beast = { weak: { string }, resists: { string }?, stone: boolean? }
local B = {}

B.More, B.Less = 0.15, 0.15 -- damage more to a weakness, less to what it resists; for everybody, with or without a card
B.Look = { time = 5, studs = 45, dot = 0.85, lapse = 0.6, every = 0.2, known = 60 } -- seconds; studs; how straight you face it; seconds you may look away; between two looks; seconds it then stays readable
B.Lecture = { more = 0.05, time = 300 }
B.Stone = 0.25 -- Miner's Arm

local function stone(): Beast return { weak = { "Heavy", "Force" }, resists = { "Light", "Fire" }, stone = true } end
B.Of = {
	Boar = { weak = { "Heavy" }, resists = { "Light" } },
	Wolf = { weak = { "Light", "Fire" }, resists = { "Sea" } },
	Bear = { weak = { "Medium", "Fire" }, resists = { "Light" } },
	MoonmarkedWolf = { weak = { "Medium", "Fire" }, resists = { "Sea" } },
	Clinger = { weak = { "Light", "Fire" } },
	Keeper = { weak = { "Medium", "Fire" }, resists = { "Sea" } },
	Stooper = { weak = { "Heavy", "Fire" }, resists = { "Sea" } },
	ElderMind = { weak = { "Heavy", "Storm" }, resists = { "Light", "Sea" } },
	ElderRest = { weak = { "Heavy", "Storm" }, resists = { "Light", "Sea" } },
	Cradle = { weak = { "Fire", "Storm" }, resists = { "Sea" } },
	KoboldClaw = { weak = { "Light" } },
	KoboldHorn = { weak = { "Medium" }, resists = { "Heavy" } },
	KoboldScale = { weak = { "Heavy" }, resists = { "Light" } },
	KoboldTail = { weak = { "Light", "Sea" } },
	KoboldElder = { weak = { "Light" }, resists = { "Force" } },
	KoboldYoung = { weak = { "Force" } },
	FeralDrake = { weak = { "Heavy", "Storm" }, resists = { "Fire", "Sea" } }, -- proposed by the creatures thread
	BoulderMeadow = stone(), BoulderShore = stone(), BoulderMoor = stone(), BoulderForest = stone(), BoulderBasalt = stone(), BoulderYoung = stone(),
} :: { [string]: Beast }

B.Words = {
	Light = "light weapons", Medium = "medium weapons", Heavy = "heavy weapons",
	Fire = "fire", Storm = "storm", Sea = "sea and ice", Holy = "holy magic", Blood = "blood magic", Nature = "nature", Death = "death magic", Force = "force", Ash = "ash",
} :: { [string]: string }

-- the small and tiny ones share the row of the full grown
function B.of(creature: any): Beast?
	if type(creature) ~= "string" then return nil end
	return B.Of[creature] or B.Of[(creature:gsub("Small$", ""):gsub("Tiny$", ""))]
end
function B.mul(creature: string, class: string?, school: string?): number
	local b = B.of(creature)
	local kind = school or class
	if not (b and kind) then return 1 end
	if table.find(b.weak, kind) then return 1 + B.More end
	return b.resists and table.find(b.resists, kind) and 1 - B.Less or 1
end
function B.line(list: { string }?): string
	local out = {}
	for _, kind in ipairs(list or {}) do table.insert(out, B.Words[kind]) end
	return #out > 0 and table.concat(out, ", ") or "nothing"
end

return B
]=] })
table.insert(NEW, { path = 'ServerScriptService.BeastService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: weaknesses of creatures: what they do to the damage, and the cards that read them or use them (Read the Beast, Lecture, Miner's Arm).
-- Dependencies: BeastLore, CreatureData and SkillConfig (names), AbilityDeck (the school of a spell), CardEffects, AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks, admin(player). Tells CardClient "Beast".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Progression = ReplicatedStorage:WaitForChild("Progression")

local L = require(Progression:WaitForChild("BeastLore")) :: any
local Deck = require(Progression:WaitForChild("AbilityDeck")) :: any
local SCHOOLS = (require(Progression:WaitForChild("ProgressionConfig")) :: any).Abilities.Schools
local K = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillConfig")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

local ON = (require(Progression:WaitForChild("BodyConfig")) :: any).On

type Fighter = any
type Looking = { at: Fighter?, since: number, seen: number, next: number }

local M = {}
local A: any
local has = CARDS.has
local looks: { [Fighter]: Looking } = setmetatable({}, { __mode = "k" }) :: any
local lessons: { [Fighter]: { [Fighter]: number } } = setmetatable({}, { __mode = "k" }) :: any -- creature -> who taught it -> until when

local function kindOf(id: string): any
	local data = ReplicatedStorage:FindFirstChild("CreatureData")
	return data and (require(data) :: any).Kinds[id] or nil
end
local function row(id: string): any return kindOf(id) or K.Creatures[id] end
local function nameOf(id: string): string
	local def = row(id)
	return def and def.name or id
end
local function tell(f: Fighter, g: Fighter, seconds: number)
	local b = L.of(g.creature)
	CARDS.tell(f, "Beast", { char = g.char, name = nameOf(g.creature), weak = b and b.weak or {}, resists = b and b.resists or {}, time = seconds })
end

-- the creature somebody faces, in the open
local function faced(f: Fighter): Fighter?
	local best: Fighter? = nil
	local most = L.Look.dot
	local look = A.flat(f.root.CFrame.LookVector)
	A.FX.each(function(g: Fighter)
		if not g.creature or not A.alive(g) then return end
		local off = A.flat(g.root.Position - f.root.Position)
		local def = kindOf(g.creature)
		if off.Magnitude > L.Look.studs + (def and def.wide or 0) / 2 or off.Magnitude < 0.1 then return end
		local dot = look.Unit:Dot(off.Unit)
		if dot >= most and not A.wall(f.root.Position, g.root.Position) then best, most = g, dot end
	end)
	return best
end
local function found(f: Fighter, g: Fighter)
	if not has(f, "Lecture") then return tell(f, g, L.Look.known) end
	local list = lessons[g] or {}
	lessons[g] = list
	list[f] = A.now() + L.Lecture.time
	tell(f, g, L.Lecture.time)
	A.FX.each(function(m: Fighter) if m.player and A.mates(f, m) then tell(m, g, L.Lecture.time) end end)
end
local function look(f: Fighter)
	local t = A.now()
	local s = looks[f]
	if not s then
		s = { at = nil, since = t, seen = t, next = t }
		looks[f] = s
	end
	if t < s.next then return end
	s.next = t + L.Look.every
	local g = faced(f)
	if g and g == s.at then
		s.seen = t
		if t - s.since >= L.Look.time then
			s.since = t
			found(f, g)
		end
	elseif g and s.at ~= g and (s.at == nil or t - s.seen > L.Look.lapse) or not g and t - s.seen > L.Look.lapse then
		s.at, s.since, s.seen = g, t, t
	end
end
local function taught(by: Fighter, g: Fighter): boolean
	for who, till in pairs(lessons[g] or {}) do
		if till > A.now() and (who == by or A.mates(who, by)) then return true end
	end
	return false
end

function M.bind(api: any) A = api end
function M.over(hooks: any): any
	local out = setmetatable({}, { __index = hooks })
	function out.tick(f: Fighter)
		hooks.tick(f)
		if ON.weakness == 1 and f.player and (has(f, "ReadTheBeast") or has(f, "Lecture")) and A.alive(f) then look(f) end
	end
	function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		amount = hooks.damage(f, amount, by, atk, a, blocking)
		if ON.weakness ~= 1 or not (f.creature and by and by.player and a) then return amount end
		local def = a.ability and Deck.ById[a.ability]
		local school = def and SCHOOLS[def.group] and def.group or nil
		amount *= L.mul(f.creature, not (def and def.magic) and A.classOf(by) or nil, school)
		if taught(by, f) then amount *= 1 + L.Lecture.more end
		local b = L.of(f.creature)
		if b and b.stone and has(by, "MinersArm") then amount *= 1 + L.Stone end
		return amount
	end
	return out
end

-- F2, tab Fighter, row Creature: what the nearest one is weak to
function M.admin(player: Player): (boolean, string)
	local f = A and player.Character and A.of(player.Character)
	local best: Fighter? = nil
	if f then
		A.FX.each(function(g: Fighter) if g.creature and A.alive(g) and (not best or (g.root.Position - f.root.Position).Magnitude < (best.root.Position - f.root.Position).Magnitude) then best = g end end)
	end
	if not (f and best) then return false, "No creature near." end
	tell(f, best, L.Look.known)
	local b = L.of(best.creature)
	return true, ("%s: weak to %s."):format(nameOf(best.creature), L.line(b and b.weak))
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.LampService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the small lamp at the belt: lit and put out by its owner, seen by everybody, with what it costs (creatures notice you from further) and the card Longer Light.
-- Dependencies: BodyConfig (Lamp), CampModels (the lamp itself), StanceService (how far you are noticed), CardEffects, AbilityService (handed in by bind).
-- Public API: bind(A), over(hooks) -> hooks, light(fighter, on). Character attribute Lamp. FearService finds its PointLight.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BODY = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, ON = BODY.Lamp, BODY.On
local MODELS = require(ServerScriptService:WaitForChild("CampModels")) :: any
local STANCE = require(ServerScriptService:WaitForChild("StanceService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any
type Lit = { model: any, lamp: any, far: boolean? }

local M = {}
local A: any
local lit: { [Fighter]: Lit } = setmetatable({}, { __mode = "k" }) :: any
local changed: { [Fighter]: number } = setmetatable({}, { __mode = "k" }) :: any

local function dark(f: Fighter): boolean
	local hour = Lighting.ClockTime
	return hour > N.Night[1] or hour < N.Night[2] or f.player:GetAttribute("InCave") ~= nil
end
local function out(f: Fighter)
	local l = lit[f]
	if not l then return end
	lit[f] = nil
	l.model:Destroy()
	f.char:SetAttribute("Lamp", nil)
	STANCE.noticed(f)
end
function M.light(f: Fighter, on: boolean)
	if on == (lit[f] ~= nil) or not f.player then return end
	if on and (ON.lamp ~= 1 or A.now() - (changed[f] or -math.huge) < N.Every or not dark(f) or f.char:GetAttribute("Swim")) then return end
	changed[f] = A.now()
	if not on then return out(f) end
	local model, lamp = MODELS.lamp(f.char, f.root, N)
	lit[f] = { model = model, lamp = lamp }
	f.char:SetAttribute("Lamp", true)
	STANCE.noticed(f)
end

function M.bind(api: any) A = api end
function M.over(hooks: any): any
	local o = setmetatable({}, { __index = hooks })
	function o.tick(f: Fighter)
		hooks.tick(f)
		local l = lit[f]
		if not l then return end
		-- water, daylight and death put it out
		if ON.lamp ~= 1 or f.state == "dead" or f.char:GetAttribute("Swim") or not dark(f) then return out(f) end
		local far = f.player:GetAttribute("InCave") ~= nil and CARDS.has(f, "LongerLight")
		if far ~= l.far then
			l.far = far
			l.lamp.Range = N.range * (far and N.longer or 1)
		end
	end
	function o.spawned(f: Fighter)
		hooks.spawned(f)
		lit[f] = nil
	end
	return o
end

return M
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.CardClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: what perk cards show or do only for their owner: outlines behind walls, a name over a caster, bars and ready skills over an enemy, footprints, a warning tone, falling slowly under a cloak. Cosmetic, but for the cloak, which moves only the player's own body.
-- Dependencies: CardEffects (ReplicatedStorage.CardRemote says what to show), player attribute CardCloakOnTheWind (ProgressionService), character attribute WornCloak (EquipmentService), ProgressionConfig.Perks, AbilityDeck (names), ElysiumUI, ObjectPool, Parkour.
-- Public API: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = (require(Folder:WaitForChild("ProgressionConfig")) :: any)
local Deck = require(Folder:WaitForChild("AbilityDeck")) :: any
local BEASTS = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BeastLore")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local player = Players.LocalPlayer :: Player
local SIGHT, MOVE, SLOTS = C.Perks.Sight, C.Perks.Move, #C.Abilities.Slots

local function rootOf(char: any): BasePart? return typeof(char) == "Instance" and char.Parent and char:FindFirstChild("HumanoidRootPart") or nil end

---------------------------------------------------------------------------
-- Outlines through walls: people and animals in ink, veins in the pale colour of stone
---------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "CardSight"
folder.Parent = workspace
type Outline = { light: Highlight, by: { [string]: boolean } }
local outlines: { [any]: Outline } = {}
local spare: { Highlight } = {}

local function drop(model: any)
	local o = outlines[model]
	if not o then return end
	outlines[model] = nil
	o.light.Enabled, o.light.Adornee = false, nil
	table.insert(spare, o.light)
end
local function tone(at: Instance?): Sound
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.Parent = SIGHT.tone, SIGHT.volume, SIGHT.speed, at or folder
	s.Ended:Once(function() s:Destroy() end)
	s:Play()
	task.delay(4, function() if s.Parent then s:Destroy() end end)
	return s
end
local heard = false
-- Quiet Room: a soft tone from where they are, again and again while they stay
local hearing: { any } = {}
local function listen(list: { any })
	local begins = #hearing == 0 and #list > 0
	hearing = list
	if not begins then return end
	task.spawn(function()
		while #hearing > 0 do
			for _, model in pairs(hearing) do
				local root = rootOf(model)
				if root then
					local s = tone(root)
					s.RollOffMaxDistance = SIGHT.hearFar
				end
			end
			task.wait(SIGHT.hearEvery)
		end
	end)
end
local function see(what: string, list: { any })
	if what == "QuietRoom" then listen(list) end
	if what == "Canary" then
		-- a creature came near underground: one soft tone, not one for every step it takes
		if #list > 0 and not heard then tone() end
		heard = #list > 0
		return
	end
	local want, count = {}, 0
	for _, model in pairs(list) do -- a gap in the list: something that has not streamed in
		if typeof(model) == "Instance" and count < SIGHT.most then want[model] = true count += 1 end
	end
	for model, o in pairs(outlines) do
		if o.by[what] and not want[model] then
			o.by[what] = nil
			if next(o.by) == nil then drop(model) end
		end
	end
	for model in pairs(want) do
		local o = outlines[model]
		if not o then
			local light = table.remove(spare)
			if not light then
				light = Instance.new("Highlight")
				light.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				light.Parent = folder
			end
			local h = light :: Highlight
			local color = what == "StoneSense" and UI.Color.Tide or UI.Color.Ink
			h.FillColor, h.OutlineColor, h.FillTransparency, h.OutlineTransparency = color, color, SIGHT.fill, 0.35
			h.Adornee, h.Enabled = model, true
			o = { light = h, by = {} }
			outlines[model] = o
		end
		(o :: Outline).by[what] = true
	end
end

---------------------------------------------------------------------------
-- Over an enemy: the name of the spell they charge, their stamina and poise, their ready skills
---------------------------------------------------------------------------
type Board = { gui: BillboardGui, name: TextLabel, skills: TextLabel, bars: Frame, fills: { [string]: Frame }, spell: string?, reads: boolean?, who: Player?, beast: any, beasts: TextLabel?, clean: { RBXScriptConnection } }
local boards: { [any]: Board } = {}

local function refresh(char: any)
	local b = boards[char]
	if not b then return end
	if b.spell and char:GetAttribute("Ability") ~= b.spell and char:GetAttribute("CombatState") ~= "casting" then b.spell = nil end
	b.name.Text = b.spell and Deck.ById[b.spell].name or ""
	b.name.Visible = b.spell ~= nil
	b.bars.Visible = b.reads == true
	for name, fill in pairs(b.fills) do
		local most = char:GetAttribute("Max" .. name) or 100
		fill.Size = UDim2.fromScale(math.clamp((char:GetAttribute(name) or 0) / math.max(1, most), 0, 1), 1)
	end
	local who = b.who
	if who then
		local now, ready = workspace:GetServerTimeNow(), {}
		for i = 1, SLOTS do
			local id = who:GetAttribute("Slot" .. i) :: any
			if id and Deck.ById[id] and ((who:GetAttribute("CD_" .. id) :: any) or 0) <= now then table.insert(ready, Deck.ById[id].name) end
		end
		b.skills.Text = #ready > 0 and "Ready: " .. table.concat(ready, ", ") or "Nothing ready"
	end
	b.skills.Visible = who ~= nil
	local beast = b.beast
	local hum = beast and char:FindFirstChildOfClass("Humanoid")
	if beast and (os.clock() > beast.till or hum and hum.Health <= 0) then
		b.beast, beast = nil, nil
	end
	if b.beasts then b.beasts.Visible = beast ~= nil end
	if beast then
		b.name.Visible, b.skills.Visible = true, true
		b.name.Text = hum and ("%s, health %d of %d"):format(beast.name, math.ceil(hum.Health), math.ceil(hum.MaxHealth)) or beast.name
		b.skills.Text = "Weak to: " .. BEASTS.line(beast.weak)
		if b.beasts then b.beasts.Text = "Resists: " .. BEASTS.line(beast.resists) end
	end
	if not (b.spell or b.reads or b.who or b.beast) or not char.Parent then
		boards[char] = nil
		for _, c in ipairs(b.clean) do c:Disconnect() end
		b.gui:Destroy()
	end
end
local function boardOf(char: any): Board?
	if boards[char] then return boards[char] end
	local root = rootOf(char)
	if not root then return nil end
	local gui = UI.new("BillboardGui", { Size = UDim2.fromOffset(260, 56), StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = SIGHT.tag, Adornee = root, Parent = folder })
	UI.list(gui, 2, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
	local centre = Enum.TextXAlignment.Center
	local name = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 18), TextXAlignment = centre, TextColor3 = UI.Color.Ink, LayoutOrder = 1, Parent = gui })
	local skills = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 16), TextXAlignment = centre, TextColor3 = UI.Color.InkSoft, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 2, Parent = gui })
	UI.halo(name)
	UI.halo(skills)
	local bars = UI.new("Frame", { Size = UDim2.fromOffset(90, 9), BackgroundTransparency = 1, LayoutOrder = 3, Parent = gui })
	local fills = {}
	for i, id in ipairs({ "Resolve", "Poise" }) do
		local back = UI.new("Frame", { Position = UDim2.fromOffset(0, (i - 1) * 5), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = UI.Color.Bg, BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = bars })
		fills[id] = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Color[id], BorderSizePixel = 0, Parent = back })
	end
	local b: Board = { gui = gui, name = name, skills = skills, bars = bars, fills = fills, clean = {} }
	boards[char] = b
	for _, id in ipairs({ "Resolve", "Poise", "Ability", "CombatState" }) do table.insert(b.clean, char:GetAttributeChangedSignal(id):Connect(function() refresh(char) end)) end
	table.insert(b.clean, char.AncestryChanged:Connect(function() refresh(char) end))
	return b
end
-- Read the Beast, Lecture: what a long look at a creature told
local function readBeast(d: any)
	local b = boardOf(d.char)
	if not b then return end
	if not b.beasts then
		local line = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.InkSoft, LayoutOrder = 4, Parent = b.gui })
		UI.halo(line)
		b.beasts = line
		b.gui.Size = UDim2.fromOffset(300, 74)
		local hum = d.char:FindFirstChildOfClass("Humanoid")
		if hum then table.insert(b.clean, hum.HealthChanged:Connect(function() refresh(d.char) end)) end
	end
	b.beast = { name = d.name, weak = d.weak, resists = d.resists, till = os.clock() + d.time }
	refresh(d.char)
	task.delay(d.time + 0.1, refresh, d.char)
end
-- skills come back by the clock, nothing tells it: looked at while such a board stands
local ticking = false
local function watchClock()
	if ticking then return end
	ticking = true
	task.spawn(function()
		while true do
			local any = false
			for char, b in pairs(boards) do if b.who then any = true refresh(char) end end
			if not any then break end
			task.wait(0.5)
		end
		ticking = false
	end)
end
local function clearAll(field: string)
	for char, b in pairs(boards) do
		(b :: any)[field] = nil
		refresh(char)
	end
end

---------------------------------------------------------------------------
-- Red Thread: footprints
---------------------------------------------------------------------------
local prints: { Part } = {}
local nextPrint, threads = 0, {} :: { [any]: number }
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local function step(root: BasePart, char: any, left: boolean, till: number)
	rays.FilterDescendantsInstances = { char, folder }
	local side = root.CFrame.RightVector * (left and -0.5 or 0.5)
	local hit = workspace:Raycast(root.Position + side, Vector3.new(0, -8, 0), rays)
	if not hit then return end
	nextPrint = nextPrint % SIGHT.steps + 1
	local p = prints[nextPrint]
	if not p then
		p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Size = Enum.Material.Neon, UI.Strike.BloodEdge, Vector3.new(SIGHT.stepSize * 0.45, 0.05, SIGHT.stepSize)
		prints[nextPrint] = p
	end
	local look = root.CFrame.LookVector
	local ahead = look - hit.Normal * look:Dot(hit.Normal)
	if ahead.Magnitude < 0.05 then return end
	p.CFrame = CFrame.lookAt(hit.Position + hit.Normal * 0.03, hit.Position + hit.Normal * 0.03 + ahead, hit.Normal)
	p.Transparency, p.Parent = 0.25, folder
	local stamp = os.clock()
	p:SetAttribute("Made", stamp)
	task.delay(math.max(0.5, till - stamp), function() if p:GetAttribute("Made") == stamp then p.Parent = nil end end)
end
local function thread(char: any, seconds: number)
	local running = threads[char] ~= nil
	threads[char] = os.clock() + seconds
	if running then return end
	task.spawn(function()
		local last: Vector3? = nil
		local left = false
		while threads[char] and os.clock() < threads[char] do
			local root = rootOf(char)
			if not root then break end
			if not last or (root.Position - last).Magnitude > 2.2 then
				last, left = root.Position, not left
				step(root, char, left, threads[char])
			end
			task.wait(SIGHT.step / 3)
		end
		threads[char] = nil
	end)
end

---------------------------------------------------------------------------
-- Cloak on the Wind: hold jump in the air
---------------------------------------------------------------------------
local gliding: RBXScriptConnection? = nil
local used = 0 -- seconds of this fall already carried
local function stopGlide()
	if gliding then gliding:Disconnect() end
	gliding = nil
end
local function jumpHeld(hum: Humanoid): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA) or hum.Jump
end
local function glide(char: Model, hum: Humanoid)
	local root = rootOf(char)
	if gliding or not root or player:GetAttribute("CardCloakOnTheWind") ~= true or not char:GetAttribute("WornCloak") then return end
	local fallen = 0
	gliding = RunService.Heartbeat:Connect(function(dt: number)
		if hum.FloorMaterial ~= Enum.Material.Air or hum.Health <= 0 or not root.Parent or char:GetAttribute("Swim") then
			used = 0
			return stopGlide()
		end
		local v = root.AssemblyLinearVelocity
		if v.Y >= 0 or PARKOUR.Local.busy or used >= MOVE.cloak or not jumpHeld(hum) then
			fallen = 0
			return
		end
		used += dt
		-- a third of the speed they would fall at
		fallen = math.max(fallen, -v.Y / 3) + workspace.Gravity * dt / 9
		root.AssemblyLinearVelocity = Vector3.new(v.X, -fallen, v.Z)
	end)
end
local function onCharacter(char: Model)
	stopGlide()
	local hum = char:WaitForChild("Humanoid", 20) :: Humanoid?
	if not hum then return end
	hum.StateChanged:Connect(function(_, new) if new == Enum.HumanoidStateType.Freefall then glide(char, hum) end end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end

---------------------------------------------------------------------------
-- The Long Hunt: the one who hunts you can't be heard
---------------------------------------------------------------------------
local hushed: { [any]: { link: RBXScriptConnection, was: { [Sound]: number } } } = {}
local function hush(char: any, on: boolean)
	local h = hushed[char]
	if h then
		hushed[char] = nil
		h.link:Disconnect()
		for s, v in pairs(h.was) do if s.Parent then s.Volume = v end end
	end
	if not on or typeof(char) ~= "Instance" then return end
	local was: { [Sound]: number } = {}
	local function mute(x: Instance)
		if x:IsA("Sound") then
			was[x] = x.Volume
			x.Volume = 0
		end
	end
	for _, x in ipairs(char:GetDescendants()) do mute(x) end
	hushed[char] = { link = char.DescendantAdded:Connect(mute), was = was }
end

---------------------------------------------------------------------------
-- From the server
---------------------------------------------------------------------------
local SHOW: { [string]: (any) -> () } = {
	See = function(d) see(d.what, d.list) end,
	Named = function(d)
		local b = Deck.ById[d.id] and d.char and boardOf(d.char)
		if not b then return end
		b.spell = d.id
		b.name.Text, b.name.Visible = Deck.ById[d.id].name, true
		-- the charge may never be seen here (it came and went between two messages)
		task.delay(6, function() if b.spell == d.id then b.spell = nil refresh(d.char) end end)
		task.delay(0.4, function() refresh(d.char) end)
	end,
	Bars = function(d)
		if not d.on then return clearAll("reads") end
		local b = d.char and boardOf(d.char)
		if b then b.reads = true refresh(d.char) end
	end,
	Skills = function(d)
		if not d.on then return clearAll("who") end
		local b = d.char and boardOf(d.char)
		if b then
			b.who = d.player
			refresh(d.char)
			watchClock()
		end
	end,
	Beast = function(d) if typeof(d.char) == "Instance" and d.char:IsA("Model") then readBeast(d) end end,
	Thread = function(d) if d.char then thread(d.char, d.time) end end,
	Hush = function(d) if d.char then hush(d.char, d.on == true) end end,
}
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent?
if remote then
	remote.OnClientEvent:Connect(function(kind: string, d: any)
		local fn = SHOW[kind]
		if fn and type(d) == "table" then fn(d) end
	end)
end
]=] })
table.insert(NEW, { path = 'ServerScriptService.GearService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: single pieces of gear: the maker's mark, a name of their own, wear from fighting, mending (at an anvil, by your own hand, by a player beside you), melting down, sharpening, the hidden pocket.
-- Dependencies: GearConfig (numbers), ProgressionService (job perks, cards), CraftService (gold, levels, packs), SmithingService (stations), CardEffects (messages), GameServer hands in the character (init).
-- Public API: init(api), made(player, c, station, rec, id, qty, give) -> boxed, publish(player), held(player) -> slot, def, key(player), wearHeld(player, n), wearWorn(player, damage, faster), lighter(player) -> (slot, def) -> share, wornLighter(player, c) -> weight, pocketed(player, c, slot), quote(player, list) -> gold, request(player, a), admin(player, how).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local G = require(Folder:WaitForChild("GearConfig")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local DEF = ITEMS.Items

type Dict = { [any]: any }
local M = {}
local api: Dict = {} -- current(player), sync(player), notify(player, words), refresh(player): what is worn changed

-- asked for late: these look back at this one
local mods: Dict = {}
local function mod(name: string): any
	if not mods[name] then mods[name] = (require :: any)(ServerScriptService:WaitForChild(name)) end
	return mods[name]
end
local function craft(): any return mod("CraftService") end

function M.init(a: Dict) api = a end

local function nameOf(player: Player): string return tostring(player:GetAttribute("CharacterName") or player.DisplayName) end
local function keyOf(player: Player): string? return craft().ownerKey(player) end
local function near(a: Player, b: Player, studs: number): boolean
	local p = a.Character and a.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local q = b.Character and b.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return p ~= nil and q ~= nil and (p.Position - q.Position).Magnitude <= studs
end
local function busy(player: Player): boolean
	local char = player.Character
	local state = char and char:GetAttribute("CombatState")
	return not char or state ~= nil and state ~= "idle" or PROG.inFight(player)
end

---------------------------------------------------------------------------
-- Made by hand: the mark
---------------------------------------------------------------------------
-- gives what was just made. give() is the way things were given before; it is still used for everything without a mark.
function M.made(player: Player, c: Dict, station: string, rec: Dict, id: string, qty: number, give: () -> number): number
	local def = DEF[id]
	local key = api.current and api.current(player) == c and keyOf(player)
	if not (def and key and qty == 1 and def.stack == 1) then return give() end
	local mk: Dict = { by = key, who = nameOf(player), job = rec.skill }
	if rec.skill == "Crafting" and PROG.jobPerk(player, "Straight Seam") then mk.long = G.Longer.Clothes end
	if def.slot == "Underarmor" then -- it goes to the wardrobe
		local list = c.wardrobe
		local before = list and #list or 0
		local boxed = give()
		if c.wardrobe and #c.wardrobe > before then c.wardrobe[#c.wardrobe].mk = mk end
		return boxed
	end
	if not (def.kind == "weapon" or def.kind == "armor" or def.kind == "tool") then return give() end
	if def.kind == "tool" and PROG.jobPerk(player, "Tool Maker") then mk.long = G.Longer.Tool end
	if def.kind == "weapon" and PROG.awake(player, "TwiceFolded") then mk.long = G.Longer.Folded end
	for i, s in ipairs(c.inv.bag) do
		if not s then
			c.inv.bag[i] = { id = id, count = 1, mk = mk }
			api.sync(player)
			return 0
		end
	end
	local boxed = give() -- the box at the station keeps counts, not pieces
	if boxed > 0 then api.notify(player, "Your pack was full, so this piece went to the box without your mark.") end
	return boxed
end

---------------------------------------------------------------------------
-- Weight
---------------------------------------------------------------------------
local function fits(key: string?, own: boolean, s: any, def: any): boolean
	local mk = s and s.mk
	if not (mk and key and def and def.kind == "armor") then return false end
	return mk.to ~= nil and mk.to.key == key or own and mk.by == key and mk.job == "Smithing"
end
function M.lighter(player: Player?): (any, any) -> number
	local key = player and keyOf(player)
	local own = player ~= nil and PROG.awake(player, "CutToFit")
	return function(s: any, def: any): number return fits(key, own, s, def) and G.Lighter or 1 end
end
-- how much less the worn pieces weigh, before the share at which worn gear counts
function M.wornLighter(player: Player?, c: Dict): number
	local share, less = M.lighter(player), 0
	for _, s in pairs(c.equipment or {}) do
		local def = type(s) == "table" and DEF[s.id]
		if def then less += (def.weight or 0) * (1 - share(s, def)) end
	end
	return less
end

---------------------------------------------------------------------------
-- Wear
---------------------------------------------------------------------------
M.key = keyOf
function M.held(player: Player): (any, any)
	local c = api.current and api.current(player)
	local s = c and c.inv and c.inv.bar[c.inv.active]
	local def = s and DEF[s.id]
	if def and def.kind == "weapon" then return s, def end
	return nil, nil
end
local function average(c: Dict): number
	local sum, n = 0, 0
	for _, s in pairs(c.equipment or {}) do
		if type(s) == "table" and G.wears(DEF[s.id]) then
			sum += s.wear or 0
			n += 1
		end
	end
	return n > 0 and sum / n or 0
end
-- what a fight asks for, on the character: the blade's edge, and how worn weapon and armour are (Smith's Eye)
function M.publish(player: Player)
	local char, c = player.Character, api.current and api.current(player)
	if not (char and c) then return end
	local s, def = M.held(player)
	local function put(name: string, v: any) if char:GetAttribute(name) ~= v then char:SetAttribute(name, v) end end
	put("GearEdge", s and G.edge(def, s.wear) or nil)
	put("WeaponWear", s and math.floor(s.wear or 0) or nil)
	put("ArmourWear", math.floor(average(c)))
end
-- returns whether the screens should hear of it
local function wear(player: Player, s: any, def: any, n: number): boolean
	local before = s.wear or 0
	local after = math.min(100, before + n / G.lasts(s))
	if after == before then return false end
	s.wear = after
	for _, at in ipairs(G.Wear.Warn) do
		if before < at and after >= at then api.notify(player, at >= 90 and ("%s is nearly worn through. Have it mended."):format(G.title(def, s)) or ("%s is wearing down. An anvil or a smith can mend it."):format(G.title(def, s))) end
	end
	return math.floor(before / G.Wear.Step) ~= math.floor(after / G.Wear.Step)
end
function M.wearHeld(player: Player, n: number)
	local s, def = M.held(player)
	if s and wear(player, s, def, n) then api.sync(player) end
end
function M.wearWorn(player: Player, damage: number, faster: number?)
	local c = api.current and api.current(player)
	if not c or damage <= 0 then return end
	local told = false
	for _, s in pairs(c.equipment or {}) do
		local def = type(s) == "table" and DEF[s.id]
		if def and G.wears(def) then told = wear(player, s, def, damage * G.Wear.Armour * (faster or 1)) or told end
	end
	if told then api.refresh(player) end
end

---------------------------------------------------------------------------
-- Mending, melting, naming
---------------------------------------------------------------------------
local function guide(id: string): number return craft().D.guideValue(id) or 0 end
local function cost(s: any, def: any): number return G.price(def, guide(s.id), s.wear) end
-- the anvil's own "Repair" counts these too: adds { slot, cost } to the list, returns the gold
function M.quote(player: Player, list: { any }): number
	local c = api.current and api.current(player)
	local sum = 0
	local function look(s: any)
		local def = type(s) == "table" and DEF[s.id]
		if def and G.wears(def) and (s.wear or 0) >= 1 then
			local n = cost(s, def)
			sum += n
			table.insert(list, { slot = s, cost = n })
		end
	end
	if c then
		for _, l in ipairs({ c.inv.bar, c.inv.bag }) do for _, s in ipairs(l) do look(s) end end
		for _, s in pairs(c.equipment or {}) do look(s) end
	end
	return sum
end
function M.mended(player: Player) if api.refresh then api.refresh(player) end end

-- what mending by hand takes: the job, its level, the material, how many
local function handwork(s: any, def: any): (string, number, string, number)
	local D = craft().D
	local info = D.parse(s.id)
	local n = math.max(1, math.ceil((s.wear or 0) / G.Mend.Bars))
	if info then return "Smithing", def.craft and def.craft.lvl or 1, D.materialItem(info.mat), n end
	return (def.kind == "weapon" or def.look and (def.look.style == "plate" or def.look.style == "mail")) and "Smithing" or "Crafting", 1, G.Mend.Strap, n
end
local function practice(player: Player, s: any, job: string, worn: number)
	local D = craft().D
	local info = D.parse(s.id)
	local xp = (info and D.forgeXP(info.type, info.mat, info.gem) or 20) * G.Mend.XP * worn / 100
	if xp >= 1 then craft().addXP(player, job, math.floor(xp)) end
end

-- the piece a request names: in the pack, on the hotbar, or worn
local function piece(player: Player, a: Dict): (any, any, any, any)
	local c = api.current and api.current(player)
	if not c then return nil end
	local list = a.where == "bag" and c.inv.bag or a.where == "bar" and c.inv.bar or a.where == "worn" and c.equipment or nil
	if not list or type(a.i) ~= (a.where == "worn" and "string" or "number") then return nil end
	local s = list[a.i]
	local def = type(s) == "table" and DEF[s.id]
	if not def then return nil end
	return s, def, list, c
end
local function station(player: Player, part: any, does: string): boolean
	local kind = mod("SmithingService").atStation(player, part)
	if not kind then return false end
	local st = craft().C.Smithing.Stations[kind]
	return does == "forge" and kind == "Anvil" or st ~= nil and st.does == does
end
-- the bars that come back out of a piece
local function melts(player: Player, s: any): (string?, number)
	local D = craft().D
	local info = D.parse(s.id)
	if not info then return nil, 0 end
	local bar = D.materialItem(info.mat)
	local n = D.forgeInputs(info.type, info.mat, info.gem)[bar] or 0
	local share = s.mk and s.mk.by == keyOf(player) and PROG.jobPerk(player, "Nothing Lost") and G.Melt.Own or PROG.awake(player, "BackToTheFire") and G.Melt.Card or 0
	return bar, math.floor(n * share + 0.5)
end
local function pocketable(s: any, def: any): boolean return (def.weight or 0) * (s.count or 1) < G.Cards.Pocket end
function M.pocketed(player: Player, c: Dict, s: any): boolean
	local book = c.craft and c.craft.book
	if not book or book.pocket ~= s.id then return false end
	for _, other in ipairs(c.inv.bag) do -- one of them, not all of a kind
		if other == s then break end
		if other and other.id == s.id then return false end
	end
	return pocketable(s, DEF[s.id]) and PROG.awake(player, "HiddenPocket")
end

type Ask = { from: Player, s: any, c: any, pay: number, till: number }
local asks: { [Player]: { [Player]: Ask } } = {}
local naming: { [Player]: boolean } = {}
local last: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(p)
	asks[p], naming[p], last[p] = nil, nil, nil
	for _, mine in pairs(asks) do mine[p] = nil end
end)

-- a piece and everything that can be done with it, for the window
local function look(player: Player, a: Dict): Dict?
	local c = api.current and api.current(player)
	if not c then return nil end
	local worn = {}
	for slot, s in pairs(c.equipment or {}) do
		local def = type(s) == "table" and DEF[s.id]
		if def and G.wears(def) then table.insert(worn, { i = slot, name = G.title(def, s), wear = s.wear }) end
	end
	table.sort(worn, function(x, y) return x.i < y.i end)
	local out: Dict = { worn = worn }
	local s, def = piece(player, a)
	if not s then return out end
	local key = keyOf(player)
	local own = s.mk ~= nil and s.mk.by == key
	local p: Dict = { where = a.where, i = a.i, id = s.id, title = G.title(def, s), rows = G.rows(def, s), caption = def.caption or def.kind, wear = s.wear }
	if G.wears(def) and (s.wear or 0) >= 1 then
		local job, level, bar, n = handwork(s, def)
		p.price, p.job, p.level, p.bar, p.bars = cost(s, def), job, level, DEF[bar] and DEF[bar].name or bar, n
		p.able = craft().level(player, job) >= level
		p.pay = math.max(1, math.floor(p.price * G.Mend.Smith + 0.5))
		p.smiths = {}
		for _, o in ipairs(Players:GetPlayers()) do
			if o ~= player and near(player, o, G.Mend.Near) and api.current(o) and craft().level(o, job) >= level then table.insert(p.smiths, { id = o.UserId, name = nameOf(o) }) end
		end
	end
	p.sign = own and not s.mk.name and PROG.jobPerk(player, "Signature")
	if own and not s.mk.to and s.mk.job == "Crafting" and def.kind == "armor" and PROG.jobPerk(player, "Made to Measure") then
		p.fit = { { id = player.UserId, name = nameOf(player) } }
		for _, o in ipairs(Players:GetPlayers()) do if o ~= player and near(player, o, G.Mend.Near) and api.current(o) then table.insert(p.fit, { id = o.UserId, name = nameOf(o) }) end end
	end
	if a.where ~= "worn" then
		local bar, n = melts(player, s)
		if bar and n > 0 then p.melt = { n = n, name = DEF[bar] and DEF[bar].name or bar } end
		if PROG.awake(player, "HiddenPocket") and pocketable(s, def) then p.pocket = M.pocketed(player, c, s) and "in" or "out" end
	end
	p.sharpen = def.kind == "weapon" and own and PROG.awake(player, "FreshFromTheFire")
	out.piece = p
	return out
end

local OPS: { [string]: (Player, Dict) -> (boolean, string?) } = {}
function OPS.look() return true, nil end
function OPS.sign(player, a)
	local s, def = piece(player, a)
	if not s or naming[player] then return false, nil end
	if not (s.mk and s.mk.by == keyOf(player)) then return false, "Only its maker can name it." end
	if s.mk.name then return false, "It has a name already." end
	if not PROG.jobPerk(player, "Signature") then return false, "You need the job perk Signature." end
	local words = type(a.text) == "string" and a.text:gsub("%c", ""):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
	local length = utf8.len(words)
	if not length or length < G.Name.Least or length > G.Name.Most then return false, ("A name has %d to %d letters."):format(G.Name.Least, G.Name.Most) end
	naming[player] = true -- the check takes a moment: one at a time
	local ok, clean = pcall(function() return TextService:FilterStringAsync(words, player.UserId):GetNonChatStringForBroadcastAsync() end)
	naming[player] = nil
	if not ok then return false, "The name could not be checked. Try again." end
	if clean ~= words then return false, "That name can't be used." end
	if piece(player, a) ~= s or s.mk.name then return false, "The piece is not there any more." end
	s.mk.name = words
	return true, ("It is called %s from now on."):format(words)
end
function OPS.fit(player, a)
	local s, def = piece(player, a)
	local to = Players:GetPlayerByUserId(tonumber(a.id) or 0)
	if not (s and to) then return false, nil end
	if not (s.mk and s.mk.by == keyOf(player) and s.mk.job == "Crafting" and def.kind == "armor") then return false, "Only clothes you made yourself." end
	if s.mk.to then return false, "It was made for somebody already." end
	if not PROG.jobPerk(player, "Made to Measure") then return false, "You need the job perk Made to Measure." end
	local key = keyOf(to)
	if not key or to ~= player and not near(player, to, G.Mend.Near) then return false, "They have to stand beside you." end
	s.mk.to = { key = key, who = nameOf(to) }
	return true, ("It fits %s now, and weighs 10%% less on them."):format(s.mk.to.who)
end
function OPS.pocket(player, a)
	local s, def, _, c = piece(player, a)
	if not s or a.where == "worn" then return false, nil end
	if not PROG.awake(player, "HiddenPocket") then return false, "You need the card Hidden Pocket." end
	if M.pocketed(player, c, s) then
		c.craft.book.pocket = nil
		return true, "Out of the pocket again."
	end
	if not pocketable(s, def) then return false, "That is too heavy for a pocket." end
	c.craft.book.pocket = s.id
	return true, "It stays with you when you die."
end
function OPS.melt(player, a)
	local s, def, list, c = piece(player, a)
	if not s or a.where == "worn" then return false, nil end
	if not station(player, a.part, "smelt") then return false, "Stand at a furnace." end
	local bar, n = melts(player, s)
	if not bar or n < 1 then return false, "You can't melt this down." end
	if list == c.inv.bar and a.i == c.inv.active then return false, "Put it out of your hand first." end
	-- the piece goes first: the place it leaves is room for the bars
	list[a.i] = false
	local left = craft().add(player, bar, n)
	if left > 0 then
		if left < n then craft().remove(player, bar, n - left, true) end
		list[a.i] = s
		return false, "Your pack is full."
	end
	return true, ("%d x %s out of the fire."):format(n, DEF[bar] and DEF[bar].name or bar)
end
function OPS.sharpen(player, a)
	local s, def = piece(player, a)
	if not s then return false, nil end
	if not (def.kind == "weapon" and s.mk and s.mk.by == keyOf(player) and PROG.awake(player, "FreshFromTheFire")) then return false, "Only a weapon you forged yourself." end
	if not station(player, a.part, "forge") then return false, "Stand at an anvil." end
	s.mk.sharp = os.time() + G.Cards.Sharp.time
	return true, "Sharp for an hour: 5% more damage to monsters."
end
-- by your own hand at an anvil or a workbench
local function bench(player: Player, part: any, job: string): boolean
	if job == "Smithing" then return station(player, part, "forge") end
	return mod("SmithingService").atStation(player, part) == "Workbench" or station(player, part, "forge")
end
function OPS.mend(player, a)
	local s, def = piece(player, a)
	if not s or not G.wears(def) or (s.wear or 0) < 1 then return false, "It needs no mending." end
	local job, level, bar, n = handwork(s, def)
	if craft().level(player, job) < level then return false, ("You need %s %d."):format(job, level) end
	if not bench(player, a.part, job) then return false, job == "Smithing" and "Stand at an anvil." or "Stand at a workbench or an anvil." end
	if not craft().remove(player, bar, n, true) then return false, ("You need %d %s."):format(n, DEF[bar] and DEF[bar].name or bar) end
	local worn = s.wear
	s.wear = nil
	practice(player, s, job, worn)
	return true, ("%s is whole again."):format(G.title(def, s))
end
function OPS.askMend(player, a)
	local s, def, _, c = piece(player, a)
	local smith = Players:GetPlayerByUserId(tonumber(a.id) or 0)
	if not (s and smith) or smith == player then return false, nil end
	if not G.wears(def) or (s.wear or 0) < 1 then return false, "It needs no mending." end
	if busy(player) or busy(smith) then return false, "Not during a fight." end
	if not near(player, smith, G.Mend.Near) then return false, "They have to stand beside you." end
	local job, level, bar, n = handwork(s, def)
	if craft().level(smith, job) < level then return false, "They can't mend this." end
	local mine = asks[smith] or {}
	asks[smith] = mine
	if mine[player] and mine[player].till > os.clock() then return false, "They are still thinking about it." end
	local pay = math.max(1, math.floor(cost(s, def) * G.Mend.Smith + 0.5))
	if craft().gold(player) < pay then return false, ("You need %d gold."):format(pay) end
	mine[player] = { from = player, s = s, c = c, pay = pay, till = os.clock() + G.Mend.Asked }
	mod("CardEffects").send(smith, "GearAsk", { id = player.UserId, name = nameOf(player), item = G.title(def, s), pay = pay, bar = DEF[bar] and DEF[bar].name or bar, n = n, time = G.Mend.Asked, job = job })
	return true, ("You asked %s. It costs %d gold."):format(nameOf(smith), pay)
end
-- does this character still have that very piece?
local function has(c: Dict, s: any): boolean
	for _, list in ipairs({ c.inv.bar, c.inv.bag }) do if table.find(list, s) then return true end end
	for _, e in pairs(c.equipment or {}) do if e == s then return true end end
	return false
end
function OPS.mendNo(player, a)
	local from = Players:GetPlayerByUserId(tonumber(a.id) or 0)
	local mine = asks[player]
	if from and mine and mine[from] then
		mine[from] = nil
		api.notify(from, nameOf(player) .. " would rather not.")
	end
	return true, nil
end
function OPS.mendYes(player, a)
	local from = Players:GetPlayerByUserId(tonumber(a.id) or 0)
	local mine = asks[player]
	local ask = from and mine and mine[from]
	if not (from and ask) or ask.till + 2 < os.clock() then return false, "They are not asking any more." end
	local s, def = ask.s, DEF[ask.s.id]
	if api.current(from) ~= ask.c or not has(ask.c, s) or (s.wear or 0) < 1 then
		mine[from] = nil
		return false, "The piece is not there any more."
	end
	if not near(player, from, G.Mend.Near) then return false, "They are too far away." end
	local job, level, bar, n = handwork(s, def)
	if craft().level(player, job) < level then return false, "You can't mend this." end
	if not bench(player, a.part, job) then return false, job == "Smithing" and "Stand at an anvil, then say yes." or "Stand at a workbench, then say yes." end
	if craft().count(player, bar) < n then return false, ("You need %d %s."):format(n, DEF[bar] and DEF[bar].name or bar) end
	if craft().gold(from) < ask.pay then return false, "They don't have the gold any more." end
	-- nothing below waits for anything: all of it happens, or none
	mine[from] = nil
	if not craft().spendGold(from, ask.pay) then return false, "They don't have the gold any more." end
	craft().remove(player, bar, n, true)
	craft().addGold(player, ask.pay)
	local worn = s.wear
	s.wear = nil
	practice(player, s, job, worn)
	api.refresh(from)
	api.notify(from, ("%s mended %s for %d gold."):format(nameOf(player), G.title(def, s), ask.pay))
	return true, ("%d gold for mending %s."):format(ask.pay, G.title(def, s))
end

local FREE = { look = true, mendNo = true }
function M.request(player: Player, a: any): (boolean, string?, Dict?)
	a = type(a) == "table" and a or {}
	local op = type(a.op) == "string" and OPS[a.op]
	if not op or not (api.current and api.current(player)) then return false, nil, nil end
	local t = os.clock()
	if t - (last[player] or 0) < 0.1 then return false, nil, nil end
	last[player] = t
	if not FREE[a.op] and busy(player) then return false, "Not during a fight.", look(player, a) end
	local ok, words = op(player, a)
	if ok and not FREE[a.op] and a.op ~= "askMend" then api.refresh(player) end
	return ok, words, look(player, a)
end

-- Patchwork: cloth and leather, anywhere
function M.patch(player: Player): boolean
	local c = api.current and api.current(player)
	if not c or busy(player) then return false end
	local n = 0
	local P = G.Cards.Patch
	local function one(s: any)
		local def = type(s) == "table" and DEF[s.id]
		if not def then return end
		if def.slot == "Underarmor" then
			if s.dur and s.dur < P.dur then
				s.dur = P.dur
				n += 1
			end
		elseif def.kind == "armor" and def.look and (def.look.style == "cloth" or def.look.style == "leather") and (s.wear or 0) > P.to then
			s.wear = P.to
			n += 1
		end
	end
	for _, s in pairs(c.equipment or {}) do one(s) end
	for _, list in ipairs({ c.inv.bar, c.inv.bag }) do for _, s in ipairs(list) do one(s) end end
	if n == 0 then return false end
	api.refresh(player)
	api.notify(player, n == 1 and "One piece patched up." or ("%d pieces patched up."):format(n))
	return true
end

-- Camp Hammer: everything worn further than this, by a fire
function M.campMend(player: Player, to: number): boolean
	local c = api.current and api.current(player)
	if not c or busy(player) then return false end
	local n = 0
	for _, list in ipairs({ c.equipment or {}, c.inv.bar, c.inv.bag }) do
		for _, s in pairs(list) do
			if type(s) == "table" and G.wears(DEF[s.id]) and (s.wear or 0) > to then
				s.wear = to
				n += 1
			end
		end
	end
	if n == 0 then return false end
	api.refresh(player)
	api.notify(player, n == 1 and "One piece mended." or ("%d pieces mended."):format(n))
	return true
end

-- F2: try it without an hour at the anvil
function M.admin(player: Player, how: any): (boolean, string)
	local c = api.current and api.current(player)
	if not c then return false, "Play a character first." end
	if how == "mark" then
		local s, def = M.held(player)
		if not s then return false, "Hold a weapon first." end
		s.mk = { by = keyOf(player), who = nameOf(player), job = "Smithing" }
		api.refresh(player)
		return true, ("%s now bears your mark."):format(def.name)
	elseif how == "wear" or how == "mend" then
		for _, list in ipairs({ c.inv.bar, c.inv.bag, c.equipment or {} }) do
			for _, s in pairs(list) do if type(s) == "table" and G.wears(DEF[s.id]) then s.wear = how == "wear" and 80 or nil end end
		end
		api.refresh(player)
		return true, how == "wear" and "All your gear is 80% worn." or "All your gear is whole."
	end
	return false, "Nothing of that name."
end

return M
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionBuild', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.BodyClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: crouching and sitting with the key, the pad and the touch button; the lower camera; what fear, dazzling and darkness look like; running away while afraid; seeing in the dark (Night Eyes).
-- Dependencies: BodyConfig, ElysiumUI, Parkour, SkillRemote ("stance"), CardRemote (Dread, Firm, Flee, Blind), character attribute Stance, player attributes CardNightEyes and InCave.
-- Public API: none. The server decides the stance and the fear (StanceService, FearService).

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local B = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, BLIND = B.Stance, B.Blind
local CAMP = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CampConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local player = Players.LocalPlayer :: Player
local PRIORITY = 1900 -- under the cards (CardKeyClient), over the plain buttons of the pad

local function body(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return char, hum, root and root:IsA("BasePart") and root or nil
end

---------------------------------------------------------------------------
-- The key: a tap crouches or stands up, holding sits down
---------------------------------------------------------------------------
local askedAt, hinted = 0, false
local function ask(want: string)
	if os.clock() - askedAt < N.Every then return end
	askedAt = os.clock()
	task.spawn(function()
		local sent, ok, words = pcall(function(): (any, any) return skills:InvokeServer("stance", { want = want }) end)
		if sent and not ok and words then UI.toast(want == "camp" and "Camp" or "Stance", words, nil, nil, 2) end
		if sent and ok and want == "sit" and not hinted then
			hinted = true
			UI.toast("Camp", "Hold the same key again to light a fire, or to cook at one.", nil, nil, 4)
		end
	end)
end
-- the slide, climbs, ropes, the saddle and the water keep the key
local function free(): boolean
	local char, hum, root = body()
	if not (char and hum and root) or UI.anyOverlay() then return false end
	if hum.SeatPart or PARKOUR.Local.busy or char:GetAttribute("Swim") or char:GetAttribute("Traverse") or char:GetAttribute("Parkour") then return false end
	if hum.FloorMaterial == Enum.Material.Air then return false end
	return char:GetAttribute("Stance") ~= nil or not PARKOUR.fastEnough(root, hum)
end
local down: number? = nil
local function press(state: Enum.UserInputState): boolean
	if state == Enum.UserInputState.Begin then
		if not free() then return false end
		local at = os.clock()
		down = at
		local char = player.Character
		local stance = char and char:GetAttribute("Stance")
		local sitting = stance == "sit" or stance == "lie"
		task.delay(sitting and CAMP.Hold or N.Hold, function()
			if down ~= at then return end
			down = nil
			if not free() then return end
			local cook = sitting and B.value("CookOn") == 1 and _G.CookUI
			if cook and cook.near() then cook.open() else ask(sitting and "camp" or "sit") end
		end)
		return true
	end
	if down then
		down = nil
		local char = player.Character
		if state == Enum.UserInputState.End and char then ask(char:GetAttribute("Stance") and "stand" or "crouch") end
	end
	return false
end
ContextActionService:BindActionAtPriority("BodyLow", function(_, state: Enum.UserInputState): Enum.ContextActionResult
	press(state)
	return Enum.ContextActionResult.Pass -- others use this key in the air, in the water and on a ship
end, true, PRIORITY, (Enum.KeyCode :: any)[N.Key])
ContextActionService:SetTitle("BodyLow", "Crouch")
ContextActionService:BindActionAtPriority("BodyLowPad", function(_, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin and not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then return Enum.ContextActionResult.Pass end
	return press(state) and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
end, false, PRIORITY, (Enum.KeyCode :: any)[N.Pad])
UserInputService.JumpRequest:Connect(function()
	local char = player.Character
	local stance = char and char:GetAttribute("Stance")
	if stance == "crouch" or stance == "sit" or stance == "lie" then ask("stand") end
end)

---------------------------------------------------------------------------
-- The lamp at the belt: in the dark under the open sky here, in the mines by MineView
---------------------------------------------------------------------------
local offered = false
local function lampKey(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	local pad = input.KeyCode == (Enum.KeyCode :: any)[B.Lamp.Pad]
	if state ~= Enum.UserInputState.Begin or UI.anyOverlay() or pad and not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then return Enum.ContextActionResult.Pass end
	local char = player.Character
	if char then ask(char:GetAttribute("Lamp") and "lampOff" or "lampOn") end
	return pad and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
end
local function offerLamp()
	local hour = Lighting.ClockTime
	local want = B.value("LampOn") == 1 and (hour > B.Lamp.Night[1] or hour < B.Lamp.Night[2]) and player:GetAttribute("InCave") == nil
	if want == offered then return end
	offered = want
	if not want then return ContextActionService:UnbindAction("BodyLamp") end
	ContextActionService:BindActionAtPriority("BodyLamp", lampKey, true, PRIORITY, (Enum.KeyCode :: any)[B.Lamp.Key], (Enum.KeyCode :: any)[B.Lamp.Pad])
	ContextActionService:SetTitle("BodyLamp", "Lamp")
end
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(offerLamp)
player:GetAttributeChangedSignal("InCave"):Connect(offerLamp)
B.Changed("LampOn", offerLamp)
offerLamp()
-- in the mines MineView already lights the way for its own player: not twice
local function ownLamp()
	local char = player.Character
	local light = char and char:FindFirstChild("BeltLight", true)
	if light and light:IsA("PointLight") then light.Enabled = player:GetAttribute("InCave") == nil end
end
local function watchLamp(char: Model)
	char.ChildAdded:Connect(function(x)
		if x.Name ~= "BeltLamp" then return end
		local glass = x:WaitForChild("Glass", 2)
		if glass and glass:WaitForChild("BeltLight", 2) then ownLamp() end
	end)
end
if player.Character then watchLamp(player.Character) end
player.CharacterAdded:Connect(watchLamp)
player:GetAttributeChangedSignal("InCave"):Connect(ownLamp)

---------------------------------------------------------------------------
-- The picture: dark edges before a fear, a pale or dark veil when blinded
---------------------------------------------------------------------------
local root = UI.screen("ElysiumBody", 3)
local function veil(name: string, props: any): Frame
	props.Name, props.BorderSizePixel, props.BackgroundTransparency, props.Visible, props.Parent = name, 0, 1, false, root
	return UI.new("Frame", props)
end
local EDGE = 0.34 -- of the screen, from each side
local edges: { Frame } = {}
for i, turn in ipairs({ 0, 90, 180, 270 }) do
	local flat = turn % 180 == 0
	local e = veil("Edge" .. i, {
		BackgroundColor3 = UI.Color.Scrim, Size = flat and UDim2.fromScale(EDGE, 1) or UDim2.fromScale(1, EDGE),
		AnchorPoint = Vector2.new(turn == 180 and 1 or 0, turn == 270 and 1 or 0), Position = UDim2.fromScale(turn == 180 and 1 or 0, turn == 270 and 1 or 0),
	})
	UI.new("UIGradient", { Rotation = turn, Transparency = NumberSequence.new(0, 1), Parent = e })
	table.insert(edges, e)
end
local cover = veil("Cover", { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
local words = UI.text("Judgement", "", { Name = "Words", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.8, 0.08), TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, ZIndex = 3, Parent = root })
UI.halo(words)

local EDGES_AT = 0.4 -- how see-through the edges are at their darkest
local turns: { [any]: number } = {}
-- fades something in, keeps it, and lets it go; a newer call wins
local function swell(key: any, things: { Frame }, peak: number, inFor: number, stay: number, outFor: number)
	local mine = (turns[key] or 0) + 1
	turns[key] = mine
	for _, t in ipairs(things) do
		t.Visible = true
		UI.tween(t, inFor, { BackgroundTransparency = peak })
	end
	task.delay(inFor + stay, function()
		if turns[key] ~= mine then return end
		for _, t in ipairs(things) do UI.tween(t, outFor, { BackgroundTransparency = 1 }) end
		task.wait(outFor + 0.05)
		if turns[key] == mine then for _, t in ipairs(things) do t.Visible = false end end
	end)
end
local spoken = 0
local function say(text: string, seconds: number)
	spoken += 1
	local mine = spoken
	words.Text = UI.styleText("Judgement", text)
	UI.tween(words, UI.Motion.Panel, { TextTransparency = 0 })
	task.delay(seconds, function() if spoken == mine then UI.tween(words, UI.Motion.Panel, { TextTransparency = 1 }) end end)
end

---------------------------------------------------------------------------
-- What the server tells
---------------------------------------------------------------------------
local flee: { from: Vector3, till: number }? = nil
local SHOW: { [string]: (any) -> () } = {
	Dread = function(d)
		swell("edges", edges, EDGES_AT, d.time, 0.2, 0.5)
		say("Raise your guard", d.time)
	end,
	Firm = function() say("You stand firm", 1.2) end,
	Flee = function(d)
		flee = { from = d.from, till = os.clock() + d.time }
		swell("edges", edges, EDGES_AT, 0.1, math.max(0, d.time - 0.4), 0.4)
		say("Fear takes you", d.time)
	end,
	Blind = function(d)
		cover.BackgroundColor3 = d.kind == "Bright" and UI.Color.Ink or UI.Color.Abyss
		swell("cover", { cover }, 1 - BLIND.Cover, BLIND.In, d.time * 0.4, d.time * 0.6)
	end,
}
-- the prompts on the fallen: for their own group only
local CollectionService = game:GetService("CollectionService")
local mates: { [Instance]: boolean } = {}
local members: { any } = {}
local function known(p: Instance)
	if not p:IsA("ProximityPrompt") then return end
	local char = p:FindFirstAncestorOfClass("Model")
	-- the server hides both while somebody is carried; here only the distance says no
	p.MaxActivationDistance = char and char ~= player.Character and mates[char] and B.Rescue.Reach or 0
end
local function sort()
	table.clear(mates)
	for _, m in ipairs(members) do
		local who = m.id and Players:GetPlayerByUserId(m.id)
		local char = m.char or who and who.Character
		if char then mates[char] = true end
	end
	for _, p in ipairs(CollectionService:GetTagged("Fallen")) do known(p) end
end
CollectionService:GetInstanceAddedSignal("Fallen"):Connect(sort)
SHOW.Group = function(d)
	members = d.members or {}
	sort()
end
SHOW.LetGo = function() for _, p in ipairs(CollectionService:GetTagged("Fallen")) do if p:IsA("ProximityPrompt") then p:InputHoldEnd() end end end
task.spawn(function()
	local wire = ReplicatedStorage:WaitForChild("CardRemote", 60)
	if not (wire and wire:IsA("RemoteEvent")) then return end
	wire.OnClientEvent:Connect(function(kind: string, d: any)
		local fn = SHOW[kind]
		if fn and type(d) == "table" then fn(d) end
	end)
end)

-- after the controls of the game have spoken, fear has the last word on where the feet go
RunService:BindToRenderStep("ElysiumBodyFlee", Enum.RenderPriority.Input.Value + 1, function()
	local f = flee
	if not f then return end
	local char, hum, at = body()
	if os.clock() > f.till or not (char and hum and at) or char:GetAttribute("Afraid") == nil and os.clock() > f.till - 0.8 then
		flee = nil
		return
	end
	local off = (at.Position - f.from) * Vector3.new(1, 0, 1)
	if off.Magnitude > 0.1 then hum:Move(off.Unit, false) end
end)

---------------------------------------------------------------------------
-- The camera goes down with the body; steps end the sitting
---------------------------------------------------------------------------
local low = 0
RunService:BindToRenderStep("ElysiumBodyCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local char, hum = body()
	local stance = char and char:GetAttribute("Stance")
	local goal = stance == "crouch" and N.Crouch.camera or stance == "lie" and N.Lie.camera or (stance == "sit" or stance == "crawl") and N.Sit.camera or 0
	if (stance == "sit" or stance == "lie") and hum and hum.MoveDirection.Magnitude > 0.3 then ask("stand") end
	if goal == 0 and low < 0.01 then
		low = 0
		return
	end
	low += (goal - low) * (1 - math.exp(-dt * 3 / N.Ease))
	local cam = workspace.CurrentCamera
	if cam and cam.CameraType ~= Enum.CameraType.Scriptable then cam.CFrame += Vector3.new(0, -low, 0) end
end)

---------------------------------------------------------------------------
-- Night Eyes: the dark is less dark, for this player only
---------------------------------------------------------------------------
local eyes: ColorCorrectionEffect? = nil
local lit = false
local function see()
	local hour = Lighting.ClockTime
	local want = player:GetAttribute("CardNightEyes") ~= nil and (player:GetAttribute("InCave") ~= nil or hour > BLIND.Night[1] or hour < BLIND.Night[2])
	if want == lit then return end
	lit = want
	local e = eyes
	if not e then
		e = Instance.new("ColorCorrectionEffect")
		e.Name, e.Parent = "NightEyes", Lighting
		eyes = e
	end
	UI.tween(e, BLIND.Eyes.ease, { Brightness = want and BLIND.Eyes.brightness or 0, Contrast = want and BLIND.Eyes.contrast or 0 })
end
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(see)
player:GetAttributeChangedSignal("InCave"):Connect(see)
player:GetAttributeChangedSignal("CardNightEyes"):Connect(see)
see()
]=] })
table.insert(NEW, { path = 'ServerScriptService.AbilityService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: using abilities in a fight: charge, sign, hit, answer. The server decides everything; AbilityClient sends keys and draws. What each ability does: AbilityDeeds.
-- Dependencies: ProgressionService (what a player has equipped), SkillService (XP, heals, shields), SpellService (mana), AbilityDeck, ProgressionConfig, CardEffects, AbilityDeeds, CardDeeds; CombatServer lends its hands through bind.
-- Public API: bind(fx), over(cards) -> the hooks CombatServer calls, start(), hold(f, slot, aim), release(f, aim), drop(f, why), setBack(f), casting(f), step(), use(f, id, aim, full); helpers for AbilityDeeds: see "What a deed may do".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local C = require(Progression:WaitForChild("ProgressionConfig")) :: any
local R = require(Progression:WaitForChild("ProgressionRules")) :: any
local Deck = require(Progression:WaitForChild("AbilityDeck")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local S = require(ServerScriptService:WaitForChild("SkillService")) :: any
local SPELL = require(ServerScriptService:WaitForChild("SpellService")) :: any
local LIMBS = require(ServerScriptService:WaitForChild("LimbService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any
local K = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillConfig")) :: any

type Fighter = any -- CombatServer's own state table of a fighter
type Cast = any
type Dict = { [any]: any }

local N = C.Abilities.Cast -- every number of casting lies in ProgressionConfig

local A = {}
local FX: any = nil
local DEEDS: any = nil
local CDEEDS: any = nil -- the cards you use yourself (CardDeeds)
local remote: RemoteEvent? = nil

local casts: { [Fighter]: Cast } = {}
local mods: { [Fighter]: { [string]: Dict } } = {} -- what lies on a fighter for a while
local fought: { [Fighter]: { [Fighter]: number } } = setmetatable({}, { __mode = "k" }) :: any
local ready: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any -- per player (or fighter): ability -> when it is ready
local soon: { Dict } = {} -- things to do later: { at, fn }
local zones: { Dict } = {}
local arts: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any -- what the cards of magic count: signs, the last spells
local taken: { [Fighter]: { Dict } } = setmetatable({}, { __mode = "k" }) :: any -- damage of the last seconds, for abilities that count it

local function flat(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function alive(f: Fighter?): boolean return f ~= nil and f.char.Parent ~= nil and f.state ~= "dead" and f.state ~= "downed" end
local function key(f: Fighter): any return f.player or f end
A.flat, A.alive = flat, alive
local P = N.Cards
local function art(f: Fighter): Dict
	local s = arts[f]
	if not s then
		s = { signs = 0, row = {}, full = 0 }
		arts[f] = s
	end
	return s
end
function A.card(f: Fighter, id: string): boolean return CARDS.has(f, id) end
local card = A.card
local function setSigns(f: Fighter, n: number)
	art(f).signs = n
	f.char:SetAttribute("Signs", n > 0 and n or nil)
end
local function raining(): boolean
	local now = ReplicatedStorage:GetAttribute("W_To")
	return now == "Rain" or now == "Storm"
end

---------------------------------------------------------------------------
-- Telling the clients
---------------------------------------------------------------------------
local function show(at: Vector3, kind: string, data: Dict)
	if not remote then return end
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - at).Magnitude <= N.ShowRange then remote:FireClient(p, kind, data) end
	end
end
local function tell(f: Fighter, kind: string, data: Dict?)
	if remote and f.player then remote:FireClient(f.player, kind, data) end
end
A.show, A.tell = show, tell
function A.quiet(_f: Fighter): boolean return false end -- charges without sound and light (StanceService puts the real one here)
local function charging(f: Fighter, id: string, held: number)
	local data = { char = f.char, id = id, held = held }
	if A.quiet(f) then tell(f, "Charge", data) else show(f.root.Position, "Charge", data) end
end

---------------------------------------------------------------------------
-- What lies on a fighter for a while (mods). Fields: see `over`
---------------------------------------------------------------------------
function A.gentle(_f: Fighter, _g: Fighter): boolean return false end -- friends of one group, whose blows count for less (GroupCards puts the real ones here)
function A.mates(_f: Fighter, _g: Fighter): boolean return false end
function A.mod(f: Fighter, name: string, seconds: number, fields: Dict?): Dict
	local list = mods[f]
	if not list then
		list = {}
		mods[f] = list
	end
	local m: Dict = fields or {}
	m.name, m.till = name, FX.now() + seconds
	if m.bad and (m.by and A.gentle(m.by, f) or A.spared(f)) then -- between friends nothing bad stays
		m.till = 0
		return m
	end
	if m.bad and m.speed and m.by and CARDS.stateOf(f).calm == m.by then m.speed = nil end -- Say It Aloud: the one you named can't slow you
	if m.bad and m.speed and CARDS.has(f, "HoldFast") then m.speed = 1 - (1 - m.speed) * 0.75 end
	list[name] = m
	if m.attr then f.char:SetAttribute(m.attr, m.value == nil and true or m.value) end
	if m.speed then FX.speed(f) end
	return m
end
function A.has(f: Fighter, name: string): Dict?
	local m = mods[f] and mods[f][name]
	return m and m.till > FX.now() and m or nil
end
function A.unmod(f: Fighter, name: string, early: boolean?)
	local m = mods[f] and mods[f][name]
	if not m then return end
	mods[f][name] = nil
	if m.attr then
		-- another one may still ask for the same thing
		local still = nil
		for _, o in pairs(mods[f]) do if o.attr == m.attr and o.till > FX.now() then still = o end end
		f.char:SetAttribute(m.attr, still and (still.value == nil and true or still.value) or nil)
	end
	if m.speed then FX.speed(f) end
	if m.ends then m.ends(early == true) end
end
function A.modsOf(f: Fighter): { [string]: Dict } return mods[f] or {} end
-- the product of one field over everything that lies on f
local function product(f: Fighter, field: string): number
	local v, t = 1, FX.now()
	for _, m in pairs(mods[f] or {}) do
		if m[field] and m.till > t then v *= m[field] end
	end
	return v
end
local function any(f: Fighter, field: string): Dict?
	local t = FX.now()
	for _, m in pairs(mods[f] or {}) do
		if m[field] and m.till > t then return m end
	end
	return nil
end
A.any = any

---------------------------------------------------------------------------
-- What a deed may do
---------------------------------------------------------------------------
function A.now(): number return FX.now() end
-- who acts right now: what they do to a friend of their group holds nobody, pushes nobody and throws nobody, while blows between them count for less
local acting: Fighter? = nil
local function as(f: Fighter?, fn: (...any) -> (), ...: any)
	local was = acting
	acting = f
	fn(...)
	acting = was
end
local function spared(g: Fighter): boolean return acting ~= nil and A.gentle(acting, g) end
A.spared = spared
function A.later(seconds: number, fn: () -> ())
	local who = acting
	table.insert(soon, { at = FX.now() + seconds, fn = who and function() as(who, fn) end or fn })
end
function A.of(char: any): Fighter? return FX.of(char) end

local eyes = RaycastParams.new()
eyes.FilterType = Enum.RaycastFilterType.Exclude
eyes.RespectCanCollide = true
-- walls count, bodies do not
local function wall(from: Vector3, to: Vector3): RaycastResult?
	local skip = {}
	FX.each(function(g) table.insert(skip, g.char) end)
	eyes.FilterDescendantsInstances = skip
	return workspace:Raycast(from, to - from, eyes)
end
A.wall = wall
local function sees(f: Fighter, g: Fighter): boolean
	return wall(f.root.Position + Vector3.new(0, 1.5, 0), g.root.Position + Vector3.new(0, 1, 0)) == nil
end
A.sees = sees

-- friend: a player who has not traded blows with you lately
function A.friendly(f: Fighter, g: Fighter): boolean
	if f == g then return true end
	if A.mates(f, g) then return true end
	if not (g.player or g.friend) then return false end
	local t, a, b = FX.now(), fought[f], fought[g]
	return t - (a and a[g] or -math.huge) > N.FriendAfter and t - (b and b[f] or -math.huge) > N.FriendAfter
end
function A.gap(f: Fighter, g: Fighter): number return math.max(0, (g.root.Position - f.root.Position).Magnitude - (g.hitRadius or N.Body)) end

local function hiddenFrom(f: Fighter, g: Fighter): boolean
	local m = any(g, "veil")
	return m ~= nil and (g.root.Position - f.root.Position).Magnitude > m.veil
end

-- the one in front within range, nearest to where f looks
function A.aimed(f: Fighter, dir: Vector3, range: number, dot: number?, want: string?): Fighter?
	local best, score = nil, -math.huge
	FX.each(function(g: Fighter)
		if g == f then return end
		local friend = want == "friend" or want == "fallen"
		if want == "fallen" and not A.mates(f, g) or friend and not A.friendly(f, g) or not friend and (not FX.foe(f, g) or A.gentle(f, g)) then return end
		if (want == "fallen") ~= (g.state == "downed") or hiddenFrom(f, g) then return end
		local off = g.root.Position - f.root.Position
		local d = A.gap(f, g)
		if d > range then return end
		local face = flat(off).Magnitude < 0.5 and 1 or flat(off).Unit:Dot(dir)
		if face < (dot or N.Aim) then return end
		local s = face * 40 - d
		if s > score and sees(f, g) then best, score = g, s end
	end)
	return best
end
-- everyone f may harm around a point; reach counts from their skin
function A.near(f: Fighter, at: Vector3, radius: number, tall: number?): { Fighter }
	local out = {}
	FX.each(function(g: Fighter)
		if not (alive(g) and FX.foe(f, g)) then return end
		local off = g.root.Position - at
		if flat(off).Magnitude <= radius + (g.hitRadius or N.Body) and math.abs(off.Y) <= (tall or N.Tall) + (g.hitHalf or 0) then table.insert(out, g) end
	end)
	return out
end
function A.friends(f: Fighter, radius: number): { Fighter }
	local out = {}
	FX.each(function(g: Fighter)
		if alive(g) and A.friendly(f, g) and (g.root.Position - f.root.Position).Magnitude <= radius then table.insert(out, g) end
	end)
	return out
end
-- the ground where f aims, at most range away
function A.ground(f: Fighter, dir: Vector3, range: number): Vector3
	local from = f.root.Position
	local hit = wall(from, from + dir * range)
	local at = hit and hit.Position - dir * 2 or from + dir * range
	local floor = wall(at + Vector3.new(0, 4, 0), at - Vector3.new(0, 40, 0))
	return floor and floor.Position or Vector3.new(at.X, from.Y - 3, at.Z)
end

function A.heal(c: Cast?, g: Fighter, amount: number)
	if not alive(g) or amount <= 0 then return end
	local f = c and c.f or g
	S.heal(f.player, g.char, amount * (c and c.power or 1))
end
function A.gain(f: Fighter, what: string, amount: number): number
	if what == "mana" then
		local had = f.char:GetAttribute("Mana") or 0
		local new = math.clamp(had + amount, 0, f.char:GetAttribute("MaxMana") or had)
		f.char:SetAttribute("Mana", new)
		return new - had
	end
	local had = f.resolve
	f.resolve = math.clamp(had + amount, 0, f.char:GetAttribute("MaxResolve") or 100)
	return f.resolve - had
end
function A.burn(c: Cast, g: Fighter, damage: number, seconds: number) CARDS.burn(g, c.f, "Burning", damage, seconds) end
function A.bleed(c: Cast, g: Fighter, damage: number, seconds: number) CARDS.burn(g, c.f, "Bleeding", damage, seconds) end
function A.slow(c: Cast, g: Fighter, share: number, seconds: number)
	if any(g, "sturdy") or A.gentle(c.f, g) then return end
	A.mod(g, "Slow", seconds, { speed = 1 - share, bad = true, by = c.f })
end
local function held(g: Fighter): boolean return spared(g) or any(g, "sturdy") ~= nil or any(g, "anchor") ~= nil end
function A.push(g: Fighter, dir: Vector3, studs: number, frames: number?)
	if held(g) or flat(dir).Magnitude < 0.01 then return end
	FX.push(g, flat(dir).Unit, studs * CARDS.pushMul(g), frames or 14)
end
function A.pull(c: Cast, g: Fighter, studs: number)
	local off = flat(c.f.root.Position - g.root.Position)
	A.push(g, off, math.min(studs, math.max(0, off.Magnitude - 3)))
	if c.def.group == "Sea" and card(c.f, "OffYourFeet") then A.mod(g, "OffFeet", P.OffYourFeet, { bad = true, by = c.f, noDodge = true, attr = "NoJump" }) end
end
function A.stop(g: Fighter, seconds: number, dir: Vector3?)
	if alive(g) and not any(g, "sturdy") and not spared(g) then FX.stun(g, seconds, "stagger", dir or Vector3.zero) end
end
function A.knock(g: Fighter, dir: Vector3, studs: number?)
	if not alive(g) or any(g, "sturdy") or any(g, "steady") or spared(g) then return end
	if g.noKnockdown then return FX.stun(g, 0.55, "stagger", dir) end
	if CARDS.onlyPushed(g, dir) then return end
	FX.knockdown(g, dir, held(g) and 0 or studs or 3)
end
-- throws a fighter through the air: a player's own body moves on their machine, everyone else is slid
function A.toss(g: Fighter, dir: Vector3, studs: number, up: number?)
	if held(g) then return end
	if g.player then tell(g, "Move", { dir = dir, dist = studs, time = 0.45, up = up or 6, thrown = true }) else A.push(g, dir, studs, 26) end
end
-- moves the caster. opts: up, through (bodies), time, slip (seconds nothing can hit them)
function A.dash(f: Fighter, dir: Vector3, studs: number, opts: Dict?)
	local o = opts or {}
	local time = o.time or math.clamp(studs / 60, 0.15, 0.6)
	if o.slip then
		f.iStart, f.iEnd = FX.now(), FX.now() + o.slip
	end
	if f.player then
		tell(f, "Move", { dir = dir, dist = studs, time = time, up = o.up })
	else
		FX.push(f, flat(dir).Unit, studs, math.floor(time * 60))
	end
end
-- vanish here, stand there. Stops before a wall
function A.blink(f: Fighter, dir: Vector3, studs: number): (Vector3, Vector3)
	local from = f.root.Position
	local hit = wall(from, from + dir * (studs + 2))
	local go = hit and math.max(0, (hit.Position - from).Magnitude - 2) or studs
	local to = from + dir * go
	f.root.CFrame = f.root.CFrame.Rotation + to
	show(from, "Blink", { char = f.char, from = from, to = to })
	return from, to
end
-- a place that keeps doing something. z: at (or on = fighter), radius, till, every, each(g), friends(g), ends()
function A.zone(c: Cast, z: Dict): Dict
	z.c, z.born, z.next = c, FX.now(), FX.now() + (z.wait or 0)
	z.till = z.born + z.time
	if #zones >= N.MostZones then table.remove(zones, 1) end
	table.insert(zones, z)
	show(z.at or z.on.root.Position, "Zone", { id = c.id, at = z.at, on = z.on and z.on.char, radius = z.radius, time = z.time, width = z.width, dir = z.dir, answer = z.answer })
	return z
end
function A.shield(c: Cast, g: Fighter, points: number, seconds: number)
	if c.id == "Aegis" and card(c.f, "GlassShield") then art(g).glass = { by = c.f, till = FX.now() + seconds - 0.05 } end
	S.setShield(g.char, points * c.power, seconds, c.f.player)
end
function A.unshield(g: Fighter) if g.char:GetAttribute("Shield") then S.setShield(g.char, 0, 0, nil) g.char:SetAttribute("Shield", nil) end end
-- the caster's next blows with a weapon. o: count, damage, only ("heavy"), fn(by, g, swing)
function A.next(c: Cast, seconds: number, o: Dict) o.nextBlow = true o.good = true A.mod(c.f, c.id, seconds, o) end
function A.cleanse(g: Fighter): { Dict }
	local out = {}
	for name, m in pairs(mods[g] or {}) do
		if m.bad then
			table.insert(out, m)
			A.unmod(g, name, true)
		end
	end
	return out
end
function A.recent(f: Fighter, seconds: number, by: Fighter?): number
	local sum, t = 0, FX.now()
	for _, d in ipairs(taken[f] or {}) do
		if t - d.at <= seconds and (by == nil or d.by == by) then sum += d.amount end
	end
	return sum
end
function A.readyAt(f: Fighter): { [string]: number }
	local list = ready[key(f)]
	if not list then
		list = {}
		ready[key(f)] = list
	end
	return list
end
function A.setReady(f: Fighter, id: string, at: number)
	A.readyAt(f)[id] = at
	if f.player then f.player:SetAttribute("CD_" .. id, workspace:GetServerTimeNow() + math.max(0, at - FX.now())) end
end

function A.floor(at: Vector3): Vector3
	local hit = wall(at + Vector3.new(0, 1, 0), at - Vector3.new(0, 40, 0))
	return hit and hit.Position or at - Vector3.new(0, 3, 0)
end
-- puts the caster somewhere near, looking at a point; never through a wall
function A.place(f: Fighter, at: Vector3, look: Vector3)
	local from = f.root.Position
	local hit = wall(from, at)
	if hit then at = hit.Position - (at - from).Unit * 2 end
	local face = flat(look - at)
	f.root.CFrame = if face.Magnitude > 0.1 then CFrame.lookAt(at, at + face) else f.root.CFrame.Rotation + at
	show(from, "Blink", { char = f.char, from = from, to = at })
end
-- stands open for `seconds`: a melee blow that comes is slipped, and fn(by) answers it
function A.wait(c: Cast, seconds: number, fn: (Fighter) -> (), test: ((Fighter) -> boolean)?) A.mod(c.f, c.id, seconds, { good = true, catch = fn, test = test, cast = c }) end
function A.height(f: Fighter): number
	local at = f.root.Position
	local floor = wall(at, at - Vector3.new(0, 60, 0))
	return floor and (at - floor.Position).Magnitude - 3 or 60
end
-- lets someone go who is held
function A.free(g: Fighter) if g.state == "stunned" then FX.idle(g) end end
function A.douse(g: Fighter) CARDS.cure(g, "Burning") end
function A.stanch(g: Fighter) CARDS.cure(g, "Bleeding") end
function A.eatZones(at: Vector3, radius: number, group: string): number
	local n = 0
	for _, z in ipairs(zones) do
		if z.at and z.c.def.group == group and not z.gone and flat(z.at - at).Magnitude <= radius then
			z.gone = true
			n += 1
		end
	end
	return n
end
function A.wounded(g: Fighter): boolean return LIMBS.isHurt(g.char) end
function A.mendLimbs(f: Fighter, g: Fighter, amount: number) LIMBS.treat(g.char, amount) show(g.root.Position, "Mended", { char = f.char, target = g.char }) end
function A.classOf(f: Fighter): string? return K.Mastery.Class[f.weapon] end
function A.slotOf(f: Fighter, slot: number): string?
	local b = f.player and PROG.data(f.player)
	local id = b and b.slots[slot] or f.slots and f.slots[slot]
	return if id ~= "" then id else nil -- an empty place is nothing, for every ability that looks at its neighbour
end
function A.isSpell(id: string): boolean return Deck.ById[id].magic end
function A.kindOf(id: string): string return Deck.ById[id].kind end
function A.costOf(id: string): number return Deck.ById[id].cost end
function A.answerOf(id: string): string return Deck.ById[id].answer end
function A.windupOf(id: string): number return Deck.ById[id].windup end

-- does the way from one to the other go through a standing wall of water?
local function crosses(from: Vector3, to: Vector3, z: Dict): boolean
	local at, side = z.at, Vector3.new(-z.dir.Z, 0, z.dir.X)
	local a, b = flat(from - at):Dot(z.dir), flat(to - at):Dot(z.dir)
	if a * b > 0 or a == b then return false end
	local p = from + (to - from) * (a / (a - b))
	return math.abs(flat(p - at):Dot(side)) <= z.width / 2
end

---------------------------------------------------------------------------
-- One hit of an ability, through CombatServer: dodge, parry and block count as they do for a weapon
---------------------------------------------------------------------------
-- o: damage, poise, answer, frames (parry window), react, push, hold, on(g), back (thrown back already)
function A.blow(c: Cast, g: Fighter, o: Dict)
	local f, def = o.from or c.f, c.def
	local answer = o.answer or def.answer
	if o.grab and A.has(g, "Thrown") then return end -- nobody is grabbed again so soon
	local thrown = answer == "R" or c.deed.thrown
	local other = casts[g]
	if thrown and def.magic and not o.back and other and other.stage == "sign" and other.def.magic and other.def.group == def.group and (card(f, "FireWithFire") or card(g, "FireWithFire")) then
		-- two spells of one school meet: both are gone
		show(g.root.Position, "Parried", { char = f.char, by = g.char, id = c.id })
		if card(f, "FireWithFire") then A.gain(f, "mana", c.paid or 0) end
		if card(g, "FireWithFire") then A.gain(g, "mana", other.paid or 0) end
		c.parried = true
		A.drop(g, "hit")
		return
	end
	local body = thrown and any(g, "wall") -- Living Shield: what is thrown hits the one held in front
	if body and body.wall ~= f and alive(body.wall) and not o.back then return A.blow(c, body.wall, o) end
	if def.group == "Storm" then
		for _, z in ipairs(zones) do
			if z.pin and z.c.f ~= f and flat(z.at - g.root.Position).Magnitude <= z.radius then
				z.stored = true
				show(z.at, "Spark", { at = z.at, id = z.c.id })
				return
			end
		end
	end
	if thrown then
		for _, z in ipairs(zones) do
			if z.stops and crosses(f.root.Position, g.root.Position, z) then return show(z.at, "Spark", { at = z.at, id = z.c.id }) end
		end
		local mirror = any(g, "sender")
		if not mirror then FX.each(function(x) if not mirror and x ~= f and (x.root.Position - g.root.Position).Magnitude <= 8 then local m = any(x, "sender") mirror = m and m.breaks and m end end) end
		if mirror then
			show(g.root.Position, "Parried", { char = f.char, by = g.char, id = c.id })
			if not mirror.breaks and not o.back then A.blow(c, f, { from = g, damage = o.damage, poise = o.poise, answer = "R", back = true, on = o.on }) end
			return
		end
	end
	local a: Dict
	a = {
		kind = "spell", slot = "Ability", move = { id = "Ability" .. c.id }, charge = 0, dmgMul = 1, hits = {}, ability = c.id, magic = def.magic,
		atk = { Damage = o.damage * c.power, Poise = o.poise or 0, Tag = def.magic and { MAG = 100 } or nil, Fire = def.group == "Fire", Spell = def.magic and c.id or nil, Ability = c.id },
		frames = o.frames or N.ParryFrames,
		unblockable = answer == "G" or answer == "D" or c.deed.overGuard and N.Shields[g.weapon] or nil, dodgeOnly = answer == "D" or nil,
	}
	a.parried = function(target: Fighter): boolean
		c.parried = true
		show(target.root.Position, "Parried", { char = f.char, by = target.char, id = c.id })
		if o.parried then o.parried(target) end
		if c.deed.onParried then c.deed.onParried(c, target) end
		local far = (target.root.Position - f.root.Position).Magnitude
		if far <= N.Near then
			-- the caster is held for as long as the parrier needs to reach them
			a.longer = math.clamp((far - 4) / N.ReachSpeed, 0, N.LongerMost)
			return false
		end
		if thrown and not o.back and alive(f) then
			-- from afar a thrown one flies back at half its strength; parried once more it is gone
			show(target.root.Position, "Sign", { char = target.char, target = f.char, id = c.id, answer = "R", time = N.BackAfter, shape = "bolt", back = true })
			A.later(N.BackAfter, function()
				if alive(f) and alive(target) then A.blow(c, f, { from = target, damage = o.damage / 2, poise = (o.poise or 0) / 2, answer = "R", back = true, on = o.on and function(x) o.on(x) end }) end
			end)
		end
		return true
	end
	a.react = function(target: Fighter, dir: Vector3): string
		if o.grab then
			A.mod(target, "Thrown", N.GrabAgain)
			if CARDS.tearFree(target, f) then return "armor" end
		end
		local pull = def.group == "Sea" and def.magic and o.push and card(f, "Undertow")
		if o.react == "none" then return "armor" end
		if o.hold then
			A.stop(target, o.hold, dir)
			return "stagger"
		end
		if o.react == "down" then
			A.knock(target, pull and -dir or dir, pull and P.Undertow or o.push)
			return "knockdown"
		end
		local heavy = o.react == "stagger" or (o.poise or 0) >= N.StaggerPoise and o.react ~= "flinch"
		FX.stun(target, heavy and 0.55 or 0.3, heavy and "stagger" or "flinch", dir)
		if pull then A.pull(c, target, P.Undertow) elseif o.push then A.push(target, dir, o.push) end
		return heavy and "stagger" or "flinch"
	end
	a.done = function(target: Fighter, what: string)
		if what == "dodged" and def.magic then CDEEDS.slipped(target, c.id) end
		if def.magic then CARDS.answered(target, o.from or f, c.id, def.group, what) end
		if what == "hit" then
			c.landed = (c.landed or 0) + 1
			if c.landed == 1 and def.magic and not o.back then A.struck(c) end
		end
		if what == "hit" and o.on and target.state ~= "dead" then as(f, o.on, target) end
		if o.done then as(f, o.done, target, what) end
	end
	FX.hit(f, g, a)
	return a
end

---------------------------------------------------------------------------
-- Casting
---------------------------------------------------------------------------
function A.casting(f: Fighter): Cast? return casts[f] end

local function finish(c: Cast)
	if casts[c.f] ~= c then return end
	casts[c.f] = nil
	c.f.char:SetAttribute("CastMoveMul", nil)
	c.f.char:SetAttribute("Ability", nil)
	if c.f.state == "casting" then FX.idle(c.f) end
end
function A.drop(f: Fighter, why: string): boolean
	local c = casts[f]
	if not c or c.stage == "act" and why ~= "hit" then return false end
	if why == "guard" then
		if c.stage ~= "charge" and c.stage ~= "wait" then return false end
		A.gain(f, "stamina", -N.DropCost)
	end
	c.over = true
	show(f.root.Position, "Drop", { char = f.char, id = c.id })
	finish(c)
	return true
end
-- a light hit does not ruin a spell, it only sets the charge back
function A.setBack(f: Fighter): boolean
	local c = casts[f]
	if not (c and c.stage == "charge" and c.def.magic) then return false end
	c.t0 = math.min(FX.now(), c.t0 + N.SetBack)
	charging(f, c.face or c.id, FX.now() - c.t0) -- face: what False Seal lets them see
	return true
end

local ARMED = { ["Light weapons"] = "Light", ["Medium weapons"] = "Medium", ["Heavy weapons"] = "Heavy", Brawler = "Fists", Wrestler = "Fists" }
local function armedFor(f: Fighter, def: Dict): string?
	local need = ARMED[def.group]
	if not need or f.anyWeapon then return nil end
	if need == "Fists" then return f.weapon ~= "Fists" and "You need empty hands." or nil end
	return (f.weapon == "Fists" or K.Mastery.Class[f.weapon] ~= need) and ("You need a %s weapon."):format(need:lower()) or nil
end
-- Pay in Red: health in place of mana
local function red(c: Cast): boolean
	return c.def.group == "Blood" and c.def.magic and c.f.hum.Health < c.f.hum.MaxHealth * P.PayInRed.below and c.f.hum.Health > P.PayInRed.health and card(c.f, "PayInRed")
end
local function price(c: Cast): number
	local mul = c.def.magic and (c.f.char:GetAttribute("SkillSpellCost") or 1) or 1
	if c.def.magic then
		if red(c) then return 0 end
		if card(c.f, "OneSong") then mul *= 1 - P.OneSong.cost end
		if (c.def.group == "Sea" or c.def.group == "Storm") and raining() and card(c.f, "BorrowTheRain") then mul *= 1 - P.BorrowTheRain end
		if c.full and (art(c.f).quickTill or 0) > FX.now() and card(c.f, "UnfinishedSign") then mul *= 1 - P.UnfinishedSign.less end
	end
	return c.def.cost * mul * (c.perfect and 1 - N.PerfectSaves or 1) * (c.cheap or 1)
end
local function canPay(c: Cast): boolean
	if c.def.magic then
		local missing = price(c) - (c.f.char:GetAttribute("Mana") or 0)
		return c.f.char:GetAttribute("MaxMana") == nil or missing <= 0 or card(c.f, "Overdraw") and c.f.hum.Health > missing / P.Overdraw
	end
	return c.f.resolve >= price(c)
end
local function pay(c: Cast)
	local f, cost = c.f, price(c)
	c.paid = cost
	if not c.def.magic then return A.gain(f, "stamina", -cost) end
	if red(c) then f.hum.Health -= P.PayInRed.health end
	local missing = cost - (f.char:GetAttribute("Mana") or cost)
	if missing > 0 and f.char:GetAttribute("MaxMana") then f.hum.Health = math.max(1, f.hum.Health - missing / P.Overdraw) end
	return A.gain(f, "mana", -cost)
end
local function refund(c: Cast) A.gain(c.f, c.def.magic and "mana" or "stamina", c.paid or price(c)) end
local function cooldown(c: Cast): number
	return c.def.cooldown * (c.def.magic and card(c.f, "OneSong") and 1 - P.OneSong.cooldown or 1) + (c.more or 0)
end
function A.voice(_c: Cast) end -- In One Voice (GroupCards)
-- the cards of magic, as a spell is paid for: how much stronger it is. mana: the share left before paying
local function spoken(c: Cast, mana: number): number
	local f, s, t, power = c.f, art(c.f), FX.now(), 1
	if s.last == c.id and card(f, "SecondSignature") then power *= 1 + P.SecondSignature end
	s.last = c.id
	if card(f, "BurningLow") then power *= mana < 0.5 and 1 + P.BurningLow.more or 1 - P.BurningLow.less end
	if c.full and s.signs > 0 then
		if card(f, "RingOfSigns") then power *= 1 + P.RingOfSigns.each * s.signs end
		setSigns(f, 0)
	end
	s.quickTill = not c.full and t + P.UnfinishedSign.within or nil
	if card(f, "TrainOfThought") then
		if table.find(s.row, c.id) then s.row = {} end
		table.insert(s.row, c.id)
		if #s.row == 3 then
			s.row = {}
			A.gain(f, "mana", P.TrainOfThought)
		end
	end
	if c.def.group == "Storm" and card(f, "LightningInTheHeel") then s.heelTill, s.heel = t + P.LightningInTheHeel.within, {} end
	if c.def.group == "Fire" and f.char:GetAttribute("Bleeding") and f.hum.Health > P.BurnItShut and card(f, "BurnItShut") then
		A.stanch(f)
		f.hum.Health -= P.BurnItShut
	end
	return power
end
-- the first hit of a spell
function A.struck(c: Cast)
	local f = c.f
	if card(f, "RingOfSigns") then setSigns(f, math.min(P.RingOfSigns.most, art(f).signs + 1)) end
	if card(f, "ShorterBreath") then
		for id, at in pairs(A.readyAt(f)) do
			if id ~= c.id and at > FX.now() and Deck.ById[id].magic then
				A.setReady(f, id, at - P.ShorterBreath)
				tell(f, "Cooldown", { id = id, time = math.max(0, at - P.ShorterBreath - FX.now()) })
			end
		end
	end
end
-- nil when it may start, else the reason
local function refused(f: Fighter, id: string, def: Dict): string?
	if not alive(f) then return "" end
	if casts[f] then return "" end
	if not DEEDS.ById[id] then return "Using this ability comes later." end
	if f.char:GetAttribute("Swim") or f.char:GetAttribute("Skinning") or f.hum.Sit then return "Not here." end
	if A.readyAt(f)[id] and A.readyAt(f)[id] > FX.now() then return "" end
	if def.magic and any(f, "silent") then return "Your magic doesn't answer." end
	if def.magic and card(f, "OneSong") then
		local n = 0
		for slot = 1, #C.Abilities.Slots do
			local x = A.slotOf(f, slot)
			if x and x ~= "" and Deck.ById[x].magic then n += 1 end
		end
		if n > 1 then return "One Song: you can carry only one spell." end
	end
	return armedFor(f, def)
end

local function aimOf(f: Fighter, aim: any): Vector3
	if typeof(aim) == "Vector3" and aim == aim and aim.Magnitude > 0.5 and aim.Magnitude < 2 then return aim.Unit end
	return f.root.CFrame.LookVector
end
local function level(f: Fighter, def: Dict): number
	local b = f.player and PROG.data(f.player)
	return b and (R.abilityLevel(def, b.stats)) or 1
end

-- the ability found nothing to work on: the price comes back
function A.refund(c: Cast, words: string)
	FX.say(c.f, words)
	refund(c)
	A.setReady(c.f, c.id, FX.now())
	tell(c.f, "Cooldown", { id = c.id, time = 0 })
end

local function run(c: Cast)
	local f, deed = c.f, c.deed
	c.stage = "act"
	as(f, function()
		if deed.act then deed.act(c) end
		if deed.s then A.strike(c) end
		if deed.after then deed.after(c) end
	end)
	local stay = deed.stay or (deed.s and N.Stay or 0)
	if deed.grab and not c.landed then stay = math.max(stay, N.MissedGrab) end -- a missed grab leaves you open
	stay += ((deed.n or 1) - 1) * (deed.gap or 0)
	c.stage, c.till = "stay", FX.now() + stay
	if stay <= 0 then finish(c) end
	return f
end

-- how to answer it, where and when
function A.sign(c: Cast, time: number)
	local f, def, deed = c.f, c.def, c.deed
	show(f.root.Position, "Sign", {
		char = f.char, target = deed.s == "bolt" and c.target and c.target.char or nil, id = c.id, answer = def.answer, time = time, shape = deed.s or "around",
		r = deed.w or deed.r, long = deed.r, arc = deed.dot, dir = c.dir, at = deed.s == "spot" and c.at or nil, n = deed.n, gap = deed.gap, full = c.full or nil,
	})
end
-- pays, starts the cooldown and shows the sign
local function go(c: Cast)
	local f, def = c.f, c.def
	c.full = def.magic and def.charged ~= "" and c.charge >= N.Full
	if not canPay(c) then
		FX.say(f, def.magic and "Not enough mana." or "Not enough stamina.")
		A.drop(f, "cost")
		return
	end
	if c.full and c.deed.full then
		local merged = table.clone(c.deed)
		for k, v in pairs(c.deed.full) do merged[k] = v end
		c.deed = merged
	end
	local mana = (f.char:GetAttribute("Mana") or 0) / math.max(1, f.char:GetAttribute("MaxMana") or 1)
	pay(c)
	local wait = cooldown(c)
	A.setReady(f, c.id, FX.now() + wait)
	if f.player then
		if def.magic then
			SPELL.state(f.player).lastCast = FX.now()
			S.addXP(f.player, "Magic", def.cost * K.SpellXP.CastShare, "cast")
		end
		tell(f, "Cooldown", { id = c.id, time = wait })
	end
	c.power = (1 + N.PerLevel * (level(f, def) - 1)) * (c.power or 1)
	if def.magic and def.damage == 0 then c.power *= f.char:GetAttribute("SkillSpellEffect") or 1 end
	c.dir = flat(c.aim).Magnitude > 0.05 and flat(c.aim).Unit or f.root.CFrame.LookVector
	f.last = c.id -- what Mirror Lesson copies
	f.lastAt = FX.now()
	local deed = c.deed
	if deed.s or deed.pick then
		c.target = A.aimed(f, c.dir, deed.r or 8, deed.dot)
	end
	if deed.needs and not c.target then
		-- nobody there: nothing is spent
		refund(c)
		A.setReady(f, c.id, FX.now())
		FX.say(f, "Nobody there.")
		A.drop(f, "cost")
		return
	end
	if def.magic then
		c.power *= spoken(c, mana)
		A.voice(c)
	end
	if def.windup <= 0 or deed.now then return run(c) end
	c.stage, c.till = "sign", FX.now() + def.windup
	c.at = c.target and c.target.root.Position or A.ground(f, c.dir, deed.s == "spot" and deed.r or 1)
	f.char:SetAttribute("CastMoveMul", def.magic and N.SignWalk or N.BlowWalk)
	FX.speed(f)
	if not def.magic then FX.motion(f, deed.body or (def.poise >= 18 and "Heavy" or "Light"), def.windup) end
	if deed.lunge then
		local far = c.target and math.max(0, A.gap(f, c.target) - 2) or deed.lunge
		A.dash(f, c.target and flat(c.target.root.Position - f.root.Position) or c.dir, math.min(far, deed.lunge), { time = def.windup, up = deed.leap })
	end
	if deed.start then as(f, deed.start, c) end
	A.sign(c, def.windup)
end

-- the ones an ability of this shape meets now
function A.met(c: Cast): { Fighter }
	local f, d = c.f, c.deed
	local out = {}
	if d.s == "bolt" then
		local g = c.target
		if g and alive(g) and A.gap(f, g) <= d.r * N.Follow and sees(f, g) then out[1] = g end
	elseif d.s == "around" then
		out = A.near(f, f.root.Position, d.r)
	elseif d.s == "spot" then
		out = A.near(f, c.at, d.w)
	else
		local look = c.def.magic and c.dir or f.root.CFrame.LookVector
		for _, g in ipairs(A.near(f, f.root.Position, d.r)) do
			local off = flat(g.root.Position - f.root.Position)
			local along = off:Dot(look)
			local ok
			if d.s == "line" then
				ok = along > -1 and (off - look * along).Magnitude <= d.w / 2 + (g.hitRadius or N.Body)
			else
				ok = off.Magnitude < 2 or off.Unit:Dot(look) >= (d.dot or 0.5)
			end
			if ok and sees(f, g) then table.insert(out, g) end
		end
		if d.one and #out > 1 then
			table.sort(out, function(x, y) return A.gap(f, x) < A.gap(f, y) end)
			out = { out[1] }
		end
	end
	if d.low then
		for i = #out, 1, -1 do if FX.airborne(out[i]) or any(out[i], "overLow") then table.remove(out, i) end end
	end
	if d.only then
		for i = #out, 1, -1 do if not d.only(c, out[i]) then table.remove(out, i) end end
	end
	return out
end
function A.strike(c: Cast)
	local d, def, f = c.deed, c.def, c.f
	local n = d.n or 1
	local total = (type(d.damage) == "function" and d.damage(c) or d.damage or def.damage) * (c.share or 1)
	local function once(i: number)
		if c.over or i > 1 and (c.parried and not d.all or not alive(f) or f.state ~= "casting" and not d.free) then return end
		if d.each then d.each(c, i) end
		d = c.deed
		for _, g in ipairs(A.met(c)) do
			A.blow(c, g, {
				damage = total / n, poise = def.poise / n, frames = i > 1 and N.ParryFramesNext or nil, grab = d.grab,
				react = i < n and "flinch" or d.react, push = i == n and d.push or nil, hold = i == n and d.hold or nil,
				on = d.hit and function(x) d.hit(c, x, i) end,
			})
		end
	end
	once(1)
	for i = 2, n do A.later((i - 1) * (d.gap or 0.2), function() once(i) end) end
	show(f.root.Position, "Land", { char = f.char, id = c.id, shape = d.s, r = d.w or d.r, long = d.r, arc = d.dot, dir = c.dir, at = d.s == "spot" and c.at or nil,
		target = d.s == "bolt" and c.target and c.target.char or nil, n = n, gap = d.gap })
end

---------------------------------------------------------------------------
-- A spell that is not cast but carried: by a blow, a thrown weapon, the air, a friend's blade (cards)
---------------------------------------------------------------------------
-- only those that strike a body by themselves can be carried
function A.lands(id: string): boolean
	local def, deed = Deck.ById[id], DEEDS.ById[id]
	return def ~= nil and deed ~= nil and def.magic == true and deed.s ~= nil and deed.act == nil and deed.each == nil and type(deed.damage) ~= "function" and (def.damage or 0) > 0
end
local function carry(c: Cast): Dict?
	local f, def = c.f, c.def
	if not canPay(c) then
		FX.say(f, "Not enough mana.")
		return nil
	end
	local mana = (f.char:GetAttribute("Mana") or 0) / math.max(1, f.char:GetAttribute("MaxMana") or 1)
	pay(c)
	local wait = cooldown(c)
	A.setReady(f, c.id, FX.now() + wait)
	tell(f, "Cooldown", { id = c.id, time = wait })
	if f.player then
		SPELL.state(f.player).lastCast = FX.now()
		S.addXP(f.player, "Magic", def.cost * K.SpellXP.CastShare, "cast")
	end
	A.voice(c)
	return { f = f, id = c.id, full = c.full, power = (1 + N.PerLevel * (level(f, def) - 1)) * spoken(c, mana) }
end
-- takes the spell f is charging out of their hand, paid for
function A.unload(f: Fighter): Dict?
	local c = casts[f]
	if not (c and c.stage == "charge" and c.def.magic and FX.now() - c.t0 >= N.Least) then return nil end
	if not A.lands(c.id) then
		FX.say(f, "This spell can't be carried.")
		return nil
	end
	c.charge = FX.now() - c.t0
	c.full = c.def.charged ~= "" and c.charge >= N.Full
	local load = carry(c)
	c.over = true
	show(f.root.Position, "Drop", { char = f.char, id = c.id })
	finish(c)
	return load
end
-- Falling Star: a spell key while a heavy blow is raised
local function onBlow(f: Fighter, id: string, def: Dict): boolean
	local a = f.atk
	if not (a and a.charging and a.slot == "Heavy" and not a.star and def.magic and A.classOf(f) == "Heavy" and card(f, "FallingStar") and A.lands(id)) then return false end
	a.star = carry({ f = f, id = id, def = def, deed = DEEDS.ById[id], charge = 0 })
	if a.star then show(f.root.Position, "Spark", { target = f.char, id = id }) end
	return true
end
-- it goes off at a place; everyone it reaches may still parry, block or dodge it
function A.land(load: Dict, at: Vector3, target: Fighter?, least: number)
	local deed = table.clone(DEEDS.ById[load.id])
	if load.full and deed.full then for k, v in pairs(deed.full) do deed[k] = v end end
	deed.w = math.max(least, deed.s == "spot" and deed.w or deed.s == "around" and deed.r or 0)
	deed.s, deed.free = "spot", true
	local f = load.f
	local c: Cast = { f = f, id = load.id, def = Deck.ById[load.id], deed = deed, t0 = FX.now(), aim = f.root.CFrame.LookVector, dir = f.root.CFrame.LookVector, charge = 0, full = load.full, power = load.power, stage = "act", loose = true, at = at, target = target }
	A.strike(c)
end
-- a spell that costs nothing now, with its sign: wind(f, seconds, fn) keeps the body busy meanwhile
function A.speak(f: Fighter, id: string, aim: Vector3, full: boolean, wind: (Fighter, number, () -> ()) -> ())
	local def, deed = Deck.ById[id], DEEDS.ById[id]
	local c: Cast = { f = f, id = id, def = def, deed = deed, dir = aim, full = full, charge = 0 }
	if full and deed.full then
		c.deed = table.clone(deed)
		for k, v in pairs(deed.full) do c.deed[k] = v end
	end
	c.target = A.aimed(f, aim, c.deed.r or 8, c.deed.dot)
	c.at = c.target and c.target.root.Position or A.ground(f, aim, c.deed.s == "spot" and c.deed.r or 1)
	local time = math.max(def.windup, N.Least)
	A.sign(c, time)
	wind(f, time, function() A.use(f, id, aim, full) end)
end

-- the key goes down
function A.hold(f: Fighter, slot: number, aim: any): (boolean, string?)
	local b = f.player and PROG.data(f.player)
	local id = b and b.slots[slot] or f.slots and f.slots[slot]
	if not id or id == "" then return false, "" end
	local open = casts[f]
	if open and open.id == id and open.deed.again and open.stage == "stay" then open.deed.again(open, aimOf(f, aim)) return true, nil end
	local m = mods[f] and mods[f][id]
	if m and m.again and m.till > FX.now() then -- the second press of an ability that has one
		m.again(aimOf(f, aim))
		return true, nil
	end
	if open and CDEEDS.swapSeal(f, open, id) then return true, nil end -- False Seal
	return A.begin(f, id, aim, true)
end
function A.begin(f: Fighter, id: string, aim: any, holding: boolean): (boolean, string?)
	local def = Deck.ById[id]
	if not def then return false, "" end
	local deed = DEEDS.ById[id]
	if deed and deed.evenHeld and f.state == "stunned" and (A.has(f, "Thrown") or A.has(f, "Chained")) then A.free(f) end
	local why = refused(f, id, def)
	if why then
		if why ~= "" then FX.say(f, why) end
		return false, why
	end
	if onBlow(f, id, def) then return true, nil end
	local t = FX.now()
	if f.state ~= "idle" and not (f.atk or f.state == "dash" or f.state == "recovery") then return false, "" end
	local c: Cast = { f = f, id = id, def = def, deed = DEEDS.ById[id], t0 = t, asked = t, held = holding and def.magic, aim = aimOf(f, aim), stage = "wait", charge = 0 }
	if not canPay(c) then
		FX.say(f, def.magic and "Not enough mana." or "Not enough stamina.")
		return false, "cost"
	end
	if deed.whileSwinging and f.state ~= "idle" then -- a step inside a chain: the swing goes on
		if f.state == "dash" then return false, "" end
		c.power, c.dir = 1, f.root.CFrame.LookVector
		A.gain(f, "stamina", -price(c))
		A.setReady(f, id, t + def.cooldown)
		tell(f, "Cooldown", { id = id, time = def.cooldown })
		deed.act(c)
		return true, nil
	end
	casts[f] = c
	if def.magic then
		charging(f, id, 0)
		CARDS.begins(f, id)
	end
	A.tick(c)
	return true, nil
end
function A.release(f: Fighter, aim: any)
	local c = casts[f]
	if not c or not c.held then return end
	c.held = false
	c.aim = aimOf(f, aim)
	c.letGo = FX.now()
	A.tick(c)
end
-- for tests, creatures and abilities that set off another one: no charging, no price
function A.use(f: Fighter, id: string, aim: any, full: boolean?, share: number?): Cast?
	local def = Deck.ById[id]
	local deed = def and DEEDS.ById[id]
	if not deed then return nil end
	local c: Cast = { f = f, id = id, def = def, deed = deed, t0 = FX.now(), aim = aimOf(f, aim), dir = aimOf(f, aim), charge = 0, full = full, power = share or 1, stage = "act", loose = true }
	c.dir = flat(c.dir).Magnitude > 0.05 and flat(c.dir).Unit or f.root.CFrame.LookVector
	if full and deed.full then
		local merged = table.clone(deed)
		for k, v in pairs(deed.full) do merged[k] = v end
		c.deed = merged
	end
	c.target = A.aimed(f, c.dir, c.deed.r or 8, c.deed.dot)
	c.at = c.target and c.target.root.Position or A.ground(f, c.dir, c.deed.r or 1)
	if c.deed.needs and not c.target then return nil end
	as(f, function()
		if c.deed.act then c.deed.act(c) end
		if c.deed.s then A.strike(c) end
	end)
	return c
end

function A.tick(c: Cast)
	local f, t = c.f, FX.now()
	if casts[f] ~= c then return end
	if c.stage == "wait" then
		if not alive(f) or f.state == "stunned" or f.state == "knockdown" or t - c.asked > (c.def.magic and N.WaitSpell or N.WaitBlow) then return A.drop(f, "late") end
		if f.state ~= "idle" or f.blocking then return end
		c.stage = "charge"
		FX.state(f, "casting")
		f.char:SetAttribute("Ability", c.id)
		f.char:SetAttribute("CastMoveMul", c.def.magic and card(f, "WalkingWord") and 1 or N.ChargeWalk)
		FX.speed(f)
	end
	if f.state ~= "casting" then
		c.over = true
		show(f.root.Position, "Drop", { char = f.char, id = c.id })
		return finish(c)
	end
	if c.stage == "charge" then
		if not c.def.magic then return go(c) end
		c.charge = (c.letGo or t) - c.t0
		if c.held and c.charge < N.Full + N.HoldFor then return end
		if t - c.t0 < N.Least then return end
		c.charge = math.max(c.charge, N.Least)
		c.perfect = c.letGo ~= nil and math.abs(c.letGo - c.t0 - N.Full) <= N.Perfect
		if c.perfect then c.charge = math.max(c.charge, N.Full) end
		c.held = false
		go(c)
	elseif c.stage == "sign" and t >= c.till then
		run(c)
	elseif c.stage == "stay" and t >= c.till then
		finish(c)
	end
end

local zoneAt, brimAt = 0, 0
function A.step()
	local t = FX.now()
	acting = nil -- an error inside a deed may have left somebody here
	for i = #soon, 1, -1 do
		if t >= soon[i].at then
			local fn = table.remove(soon, i).fn
			local ok, err = pcall(fn)
			if not ok then warn("[Abilities] " .. tostring(err)) end
		end
	end
	for f, c in pairs(casts) do
		if f.char.Parent then
			local ok, err = pcall(A.tick, c)
			if not ok then
				warn("[Abilities] " .. tostring(err))
				finish(c)
			end
		else
			casts[f] = nil
		end
	end
	for f, s in pairs(arts) do
		if s.heelTill and f.dash and s.heelTill > t then
			for _, g in ipairs(A.near(f, f.root.Position, P.LightningInTheHeel.studs)) do
				if s.heel[g] ~= f.dash then
					s.heel[g] = f.dash
					FX.hurt(g, P.LightningInTheHeel.damage, f, { Ability = "StaticStep" })
				end
			end
		end
	end
	if t < zoneAt then return end
	zoneAt = t + N.Slowly
	if t >= brimAt then
		brimAt = t + 1
		FX.each(function(f: Fighter)
			if not (alive(f) and (f.player or f.cards)) or not card(f, "RunningOver") then return end
			local s, has = art(f), f.char:GetAttribute("Shield") or 0
			if has > (s.brim or 0) or (f.char:GetAttribute("Mana") or 0) < (f.char:GetAttribute("MaxMana") or math.huge) then
				s.brim = has <= (s.brim or 0) and has or nil
				if s.brim and s.brim > 0 then S.setShield(f.char, s.brim, 2.5, nil) end -- what was built stays, but grows no more
				return
			end
			s.brim = math.min(P.RunningOver, has + 1)
			S.setShield(f.char, s.brim, 2.5, nil)
		end)
	end
	for f, list in pairs(mods) do
		if not f.char.Parent then
			mods[f] = nil
		else
			for name, m in pairs(list) do
				if f.state == "dead" or f.state == "downed" and not m.stays then
					A.unmod(f, name, true)
				else
					if m.every and t >= (m.nextAt or 0) then
						m.nextAt = t + m.every
						m.fn(f)
					end
					if t >= m.till and list[name] == m then A.unmod(f, name, false) end
				end
			end
			if next(list) == nil then mods[f] = nil end
		end
	end
	for i = #zones, 1, -1 do
		local z = zones[i]
		local at = z.on and z.on.root.Position or z.at
		if t >= z.till or z.gone or z.on and not alive(z.on) then
			table.remove(zones, i)
			if z.ends and not z.gone then z.ends(z) end
		elseif t >= z.next then
			z.next = t + (z.every or 0.2)
			if z.each then
				for _, g in ipairs(z.width and A.near(z.c.f, at, z.radius) or A.near(z.c.f, at, z.radius)) do
					if z.gone then break end
					if not z.width or math.abs(flat(g.root.Position - at):Dot(Vector3.new(-z.dir.Z, 0, z.dir.X))) <= z.width / 2 + N.Body then as(z.c.f, z.each, g, z) end
				end
			end
			if z.friends then
				FX.each(function(g) if alive(g) and A.friendly(z.c.f, g) and flat(g.root.Position - at).Magnitude <= z.radius then z.friends(g, z) end end)
			end
		end
	end
end

---------------------------------------------------------------------------
-- What CombatServer asks: the cards answer first, then what lies on the fighters
---------------------------------------------------------------------------
-- Fields of a mod: speed, take, takeBlow (weapon blows), deal, regen, dodgeCost (all factors); noDodge, noSprint, noGuard, silent, anchor (no pushes),
-- sturdy (nothing holds them), steady (no stagger or fall from a blow), kindsOnly, stubborn (health stops at 1); nextBlow (with count, damage, only, fn);
-- onHurt(f, by, amount), onParry(f, by, a), onDodge(f, by, into), onBlock(f, by), veil (studs), store (damage waits), every + fn, ends(early), bad / good.
function A.over(cards: any): any
	local out = setmetatable({}, { __index = cards })
	function out.speed(f: Fighter, v: number): number return cards.speed(f, v) * product(f, "speed") end
	function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		amount = cards.damage(f, amount, by, atk, a, blocking)
		local weapon = a ~= nil and a.kind ~= "spell" and a.kind ~= "shock"
		if by then
			local t = FX.now()
			for _, m in pairs(mods[by] or {}) do
				if m.till > t then
					if m.deal and (not m.only or m.only ~= f) then amount *= m.deal end
					if weapon and not blocking and m.nextBlow and (m.only ~= "heavy" or a.kind == "heavy") then amount += type(m.damage) == "function" and m.damage(by, f) or m.damage or 0 end
				end
			end
		end
		for _, m in pairs(mods[f] or {}) do
			if m.till > FX.now() then
				if m.take and (not m.from or m.from == by) then amount *= m.take end
				if weapon and m.takeBlow then amount *= m.takeBlow end
				if m.duel and m.duel ~= by then amount *= m.takeOther end
				if m.halve and alive(m.halve) then
					local mate = m.halve
					local half = amount * 0.5 * 0.9
					amount = half
					A.later(0, function() if alive(mate) then FX.hurt(mate, half, by, { Ill = "Shared" }) end end)
				end
			end
		end
		if a and a.magic and f.player then
			local b = PROG.data(f.player)
			if b and b.abilities[1] and Deck.ById[b.abilities[1]].group == "Godless" then amount *= N.GodlessTakes end
		end
		local store = any(f, "store")
		if store then
			store.sum = (store.sum or 0) + amount
			store.who = by
			return 0
		end
		return amount
	end
	-- a blow that someone was waiting for
	function out.caught(f: Fighter, by: Fighter, a: any): boolean
		local m = any(f, "catch")
		if not m or a.kind == "spell" or m.test and not m.test(by) then return false end
		A.unmod(f, m.name, true)
		m.cast.landed = 1
		m.catch(by)
		if casts[f] == m.cast then finish(m.cast) end
		return true
	end
	function out.wideGuard(f: Fighter): boolean return any(f, "wideGuard") ~= nil end
	function out.poise(f: Fighter, amount: number, by: Fighter, a: any, blocking: boolean?): number return cards.poise(f, amount, by, a, blocking) * product(f, "shaken") end
	function out.setBack(f: Fighter): boolean return A.setBack(f) end
	function out.drop(f: Fighter): boolean return A.drop(f, "guard") end
	function out.damaged(f: Fighter, by: Fighter?, before: number, after: number)
		cards.damaged(f, by, before, after)
		local glass = arts[f] and arts[f].glass
		if glass and not f.char:GetAttribute("Shield") then
			arts[f].glass = nil
			if FX.now() < glass.till then
				for _, g in ipairs(A.near(glass.by, f.root.Position, P.GlassShield.studs)) do if g ~= f then FX.hurt(g, P.GlassShield.damage, glass.by, { Ability = "Aegis" }) end end
				show(f.root.Position, "Spark", { at = f.root.Position, id = "Aegis" })
			end
		end
		local lost = before - after
		if lost <= 0 then return end
		local t = FX.now()
		if by and by ~= f then
			fought[f] = fought[f] or setmetatable({}, { __mode = "k" }) :: any
			fought[f][by] = t
		end
		local list = taken[f] or {}
		taken[f] = list
		table.insert(list, { at = t, amount = lost, by = by })
		while list[1] and t - list[1].at > N.Remember do table.remove(list, 1) end
		for _, m in pairs(mods[f] or {}) do if m.onHurt and m.till > t then m.onHurt(f, by, lost) end end
		if by then for _, m in pairs(mods[by] or {}) do if m.onDeal and m.till > t then m.onDeal(by, f, lost) end end end
	end
	function out.hit(f: Fighter, by: Fighter, a: any, broke: any)
		if a.kind ~= "spell" and a.kind ~= "shock" then
			local c = casts[f]
			if c and c.def.magic and not c.more and A.classOf(by) == "Light" and card(by, "CutTheWord") then c.more = P.CutTheWord end
			for name, m in pairs(mods[by] or {}) do
				if m.nextBlow and m.till > FX.now() and (m.only ~= "heavy" or a.kind == "heavy") then
					m.count = (m.count or 1) - 1
					if m.fn then m.fn(by, f, a) end
					if m.count <= 0 then A.unmod(by, name, true) end
				end
			end
		end
		cards.hit(f, by, a, broke)
	end
	function out.swing(f: Fighter, a: any)
		cards.swing(f, a)
		for name, m in pairs(mods[f] or {}) do if m.onSwing then m.onSwing(f, a) end end
	end
	function out.parried(f: Fighter, by: Fighter, a: any)
		cards.parried(f, by, a)
		for _, m in pairs(mods[f] or {}) do if m.onParry and m.till > FX.now() then m.onParry(f, by, a) end end
	end
	function out.dodged(f: Fighter, by: Fighter, into: number)
		cards.dodged(f, by, into)
		for _, m in pairs(mods[f] or {}) do if m.onDodge and m.till > FX.now() then m.onDodge(f, by, into) end end
	end
	function out.blocked(f: Fighter, by: Fighter)
		cards.blocked(f, by)
		for _, m in pairs(mods[f] or {}) do if m.onBlock and m.till > FX.now() then m.onBlock(f, by) end end
	end
	function out.canDodge(f: Fighter): boolean return not any(f, "noDodge") and cards.canDodge(f) end
	function out.canSprint(f: Fighter): boolean return not any(f, "noSprint") and cards.canSprint(f) end
	function out.dodgeCost(f: Fighter, cost: number, pay: boolean?): number
		cost = cards.dodgeCost(f, cost, pay) * product(f, "dodgeCost")
		local free = any(f, "freeDodge")
		if free then
			if pay then A.unmod(f, free.name, true) end
			return 0
		end
		return cost
	end
	function out.noGuard(f: Fighter): boolean return any(f, "noGuard") ~= nil or cards.noGuard(f) end
	function out.pushMul(f: Fighter): number return held(f) and 0 or cards.pushMul(f) end
	function out.onlyPushed(f: Fighter, dir: Vector3): boolean return any(f, "sturdy") ~= nil or any(f, "steady") ~= nil or cards.onlyPushed(f, dir) end
	function out.regen(f: Fighter): number return cards.regen(f) * product(f, "regen") end
	function out.stunFor(f: Fighter, seconds: number, reaction: string?): number
		-- what a parry or a broken guard earns is never taken away
		if reaction ~= "parried" and reaction ~= "guardbreak" and any(f, "sturdy") then return 0 end
		seconds = cards.stunFor(f, seconds, reaction)
		if seconds > 0 and reaction ~= "flinch" and arts[f] and arts[f].signs > 0 then setSigns(f, 0) end
		return seconds
	end
	function out.armored(f: Fighter, by: Fighter, a: any): boolean
		local m = any(f, "steady")
		if m and (not m.kinds or m.kinds[a.kind]) then
			if m.once then A.unmod(f, m.name, true) end
			return true
		end
		return cards.armored(f, by, a)
	end
	function out.deadly(f: Fighter, by: Fighter?): boolean
		if any(f, "stubborn") then
			f.hum.Health = 1
			return true
		end
		return cards.deadly(f, by)
	end
	CDEEDS = require(ServerScriptService:WaitForChild("CardDeeds"))(A)
	A.CardDeeds = CDEEDS
	local hooks = require(ServerScriptService:WaitForChild("GroupCards"))(A, CDEEDS).over(CDEEDS.over(out))
	hooks = (require(ServerScriptService:WaitForChild("GearCards")) :: any)(A, CDEEDS).over(hooks)
	for _, name in ipairs({ "StanceService", "FearService", "StaminaService", "CampService", "RescueService", "BeastService", "LampService", "FootworkCards", "CookService" }) do -- the body: crouching, fear, running and falling; camps
		local body = require(ServerScriptService:WaitForChild(name) :: any) :: any
		body.bind(A)
		hooks = body.over(hooks)
	end
	return hooks
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
function A.bind(fx: any)
	FX = fx
	A.FX = fx
	S.medicine = CARDS.medicine -- Late Medicine: healing waits
	-- what a card does to the ground
	function CARDS.shake(at: Vector3, studs: number, seconds: number)
		show(at, "Quake", { at = at, r = studs, id = "Down" })
		if seconds > 0 then show(at, "Zone", { id = "Down", at = at, radius = studs, time = seconds }) end
	end
	DEEDS = require(ServerScriptService:WaitForChild("AbilityDeeds"))(A)
	A.Deeds = DEEDS
end

local budget: { [Player]: Dict } = {}
local function allow(p: Player): boolean
	local t = os.clock()
	local b = budget[p] or { left = N.Requests, at = t }
	budget[p] = b
	b.left = math.min(N.Requests, b.left + (t - b.at) * N.RequestsPerSecond)
	b.at = t
	if b.left < 1 then return false end
	b.left -= 1
	return true
end
function A.start()
	if remote then return end
	local r = ReplicatedStorage:FindFirstChild("AbilityRemote") or Instance.new("RemoteEvent")
	r.Name = "AbilityRemote"
	r.Parent = ReplicatedStorage
	remote = r :: RemoteEvent
	;(r :: RemoteEvent).OnServerEvent:Connect(function(player: Player, what: unknown, slot: unknown, aim: unknown)
		if not allow(player) then return end
		local f = player.Character and FX.of(player.Character)
		if not f then return end
		if what == "hold" and type(slot) == "number" and C.Abilities.Slots[slot] then
			A.hold(f, slot, aim)
		elseif what == "release" then
			A.release(f, aim)
		elseif what == "card" and type(slot) == "string" then
			CDEEDS.use(f, slot, aim)
		end
	end)
	Players.PlayerRemoving:Connect(function(p) budget[p] = nil end)
	RunService.Heartbeat:Connect(A.step)
end

return A
]=] })
table.insert(NEW, { path = 'ServerScriptService.CardEffects', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what the perk cards do in a fight. CombatServer tells what happens, this module answers with numbers and pushes; it never touches a swing's timing.
-- Dependencies: ProgressionService (which cards a player has awake), Skills.SkillConfig (weapon classes).
-- Public API: bind, has, rise, hold, tearFree, spawned, swing, charged, damage, poise, stunFor, armored, parryFrames, canBlock, canSprint, canDodge, dodgeCost, feintCost, feinted, dodged, parried, blocked, hit, guardBroken, beaten, deadly, drew, stance, speed, blockSpeed, pushMul, regen, tick;
--   for other scripts: touched, swapped, unshaken (bandages), steady (work), spared (death), breaks, healed, stubborn (limbs), woundChance (limbs), medicine (healing), turnPage (slots), unslow, skinTime, cowed (hunting), begins, answered, bled (spells); what only one player sees goes through tell (CardClient).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local K = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillConfig")) :: any

type Fighter = any -- CombatServer's own state table of a fighter
type Swing = any -- CombatServer's running attack
type Dict = { [any]: any }

-- the numbers of the cards. A number a card's text names must be the same here (tests compare them)
local N = {
	FightEnds = 12, -- seconds without a blow after which "a fight" is over
	LastMoment = 0.12, -- a blow that lands this early in the dodge was slipped at the last moment
	FeintBait = 0.6, -- a dodge this short before the feint was made because of it
	ToughStart = { less = 0.15, time = 60 },
	Finisher = 25, Grudge = 0.06, LastCrack = { cracks = 4, more = 0.05 },
	KnuckleTap = { stamina = 6, every = 4 }, Hamstring = 2, DrawnIsStruck = { time = 1, more = 0.15 }, BleedingEdge = { damage = 6, time = 6 },
	CloseQuarters = { studs = 4, less = 0.08 }, OffBalance = 20, SevenSmallWounds = 7, HeldBack = { wait = 4, more = 0.4 },
	NowhereToRun = { within = 5, time = 1, every = 12 },
	WideBerth = { studs = 6, push = 5 }, SteelRhythm = { more = 0.04, time = 5, most = 3 }, SameAgain = { time = 10, frames = 2 },
	Riposte = { time = 1, more = 0.12 }, OldAcquaintance = 15, AnswerInKind = { health = 5, every = 8 }, ChangeOfStance = { share = 0.08, every = 5 },
	LeanOnIt = { wait = 1, more = 0.2 }, TreeFeller = { within = 10, kneel = 1, every = 30 }, Momentum = 6, Shieldbreaker = 0.25, SplitTheShield = 1.5,
	Grip = 0.15, HeavyHitter = 0.2, CrushingWeight = 0.15, ShoulderFirst = { studs = 4, every = 12 },
	Untouched = 0.25, FreeStep = { within = 1, every = 6 },
	Rooted = 0.3, ThreeStepsBack = 4, SecondWind = { stamina = 30, every = 45, sooner = 15, poise = 30 }, QuickRecovery = 0.15, EmptyLungs = 8, NotYet = 0.5,
	BloodUp = { damage = 25, stamina = 15 }, PaidBack = { within = 5, health = 8, every = 15 }, SecondBreath = 0.3, Clotting = 0.5, LongGoodbye = { time = 2, health = 5 },
	HoldFast = 0.25, Unmoved = 0.5, StillUnmoved = 4, Again = 0.06, OnlyPushed = { studs = 5, every = 15 },
	Spellblade = 10, Duellist = { studs = 20, share = 0.03 }, WardensStance = { after = 2, less = 0.1 }, DancingGuard = { studs = 8, slow = 0.2, time = 2 },
	GlassEdge = 0.08, NoGuard = { more = 0.15, dodge = 0.5, frames = 5 }, AllIn = 4, SlowToAnger = { before = 10, less = 0.03, after = 20, more = 0.1 }, ColdShoulder = 0.3,
	Kick = { damage = 5, push = 6, reach = 10 }, KipUp = 20,
	HoldMost = 0.25, HoldLeast = 10 / 60, -- seconds; least: once begun, for a blow that opens no string, so that it can still be parried on sight
	 WrongBeat = 5, LastWord = 0.2, WaitForIt = 5, NeverRushed = { gain = 20, lose = 15 }, -- held blows, agreed with the combat thread
	ThreeGoodCuts = { within = 10, poise = 15 }, BellRinger = { time = 5, less = 0.2 }, SlowBlood = 0.5, Kindling = 0.25, SpreadingFire = 10,
	WhatTheTideOwes = { studs = 15, push = 12 }, HeartOfTheMountain = 1, FractureLine = { after = 10, poise = 40 }, TearFree = 10,
	OffTheWall = { within = 1, more = 0.15 }, EmptySaddle = { within = 1.5, gallop = 0.7, studs = 5, poise = 15 }, KnowYourPrey = { skins = 10, more = 0.1 },
	Measure = { from = 0.75, more = 0.06 }, QuickSwap = 8, RedIron = { hold = 2, near = 5, hits = 3, burn = 4, time = 4, lasts = 30 },
	LetItFall = { studs = 7, share = 0.5 }, Aftershock = { time = 4, slow = 0.2 },
	BeneathYou = { above = 40, within = 60 }, ScarTissue = { chance = 0.5, time = 3600 }, StubbornBones = 10,
	SteadyHands = { every = 30, grace = 1.5 }, FieldButcher = 0.6, FieldDressing = 0.75, StareItDown = { dot = 0.6, speed = 17, angry = 10 },
	BattleReader = 3, LongGame = 45, MarginNotes = 60, ToldYouSo = 10, RedThread = { time = 15, every = 0.4, faster = 0.1, near = 5 },
	LoudHeart = { below = 0.4, studs = 20 }, WarmShapes = 40, QuietRoom = { still = 3, studs = 20 }, Canary = 40, StoneSense = 40, SeeAgain = 3,
	LanceArm = { more = 0.25, every = 10, within = 1 }, LateMedicine = { after = 4, more = 0.4 }, BiteTheTongue = 0.5, PaperCuts = 0.1, TurnThePage = 2, -- PaperCuts: what it adds to the chance of 15%
	MostParryFrames = 15, -- agreed with the combat thread: never a wider window than this, whatever adds to it
}

local M = { N = N }
local FX: any = nil -- what CombatServer lends: now, each, stun, knockdown, push, damagePoise, hurt, speed, say, maxPoise

type State = { fight: Dict, first: number, last: number, [string]: any }
local states: { [Fighter]: State } = setmetatable({}, { __mode = "k" }) :: any
type Life = { died: boolean?, killer: any, killedAt: number?, scars: { [string]: number }?, spells: { [string]: boolean }? }
local lives: { [any]: Life } = setmetatable({}, { __mode = "k" }) :: any -- per player, over their deaths
local bodies: { [any]: Fighter } = setmetatable({}, { __mode = "k" }) :: any -- the fighter of a character, for scripts that only know the character
local function jobs(): any return require(ServerScriptService:WaitForChild("JobPerkService")) end -- asked for late: it is newer than this module
local random = Random.new()
function M.roll(): number return random:NextNumber() end -- the tests put their own here
-- something only this player sees or hears (CardClient)
local remote: any = nil
local function wire(): any
	remote = remote or ReplicatedStorage:FindFirstChild("CardRemote")
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = "CardRemote"
		remote.Parent = ReplicatedStorage
	end
	return remote
end
function M.send(player: any, kind: string, data: Dict) wire():FireClient(player, kind, data) end
function M.tell(f: Fighter, kind: string, data: Dict) if f.player then M.send(f.player, kind, data) end end

function M.bind(fx: any)
	FX = fx
	wire() -- there from the start: a player's CardClient listens for it once
end

local function stateOf(f: Fighter): State
	local s = states[f]
	if not s then
		s = { fight = {}, first = 0, last = -math.huge }
		states[f] = s
	elseif next(s.fight) ~= nil and FX.now() - s.last > N.FightEnds then
		s.fight = {} -- that fight is over: what counts once per fight is ready again
	end
	return s
end
M.stateOf = stateOf

function M.has(f: Fighter, id: string): boolean
	if not f then return false end
	if f.cards then return f.cards[id] == true end -- a creature or a dummy that was given cards
	return f.player ~= nil and PROG.awake(f.player, id)
end
local has = M.has

local HEAVY = { heavy = true, skill = true, air = true }
local function class(f: Fighter): string? return K.Mastery.Class[f.weapon] end
-- the cards of a weapon class ask for that weapon in the hand
local function armed(f: Fighter, id: string, with: string): boolean return class(f) == with and has(f, id) end

-- true once every `seconds` for this key
local function ready(s: State, key: string, seconds: number): boolean
	local t = FX.now()
	if t < (s[key] or -math.huge) then return false end
	s[key] = t + seconds
	return true
end
local function flat(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function apart(a: Fighter, b: Fighter): number return (a.root.Position - b.root.Position).Magnitude end
local function gain(f: Fighter, amount: number)
	f.resolve = math.min(f.char:GetAttribute("MaxResolve") or 100, f.resolve + amount)
end
local function lose(f: Fighter, amount: number) f.resolve = math.max(0, f.resolve - amount) end
local function heal(f: Fighter, amount: number)
	local function give(n: number) if f.hum.Health > 0 then f.hum.Health = math.min(f.hum.MaxHealth, f.hum.Health + n) end end
	amount *= f.char:GetAttribute("SkillHealMul") or 1
	if not M.medicine(f.char, amount, give) then give(amount) end
end
-- who someone is, over their deaths: the player, or the kind of creature
local function identity(f: Fighter): any return f.player or f.creature or f.char.Name end

-- both are trading blows. After a quiet spell a new fight begins and everything "once per fight" is ready again
local function touch(f: Fighter): State
	local s, t = stateOf(f), FX.now()
	if t - s.last > N.FightEnds then
		s.first, s.fight = t, {}
	end
	s.last = t
	return s
end
local function fighting(s: State): boolean return FX.now() - s.last <= N.FightEnds end

---------------------------------------------------------------------------
-- Life and death
---------------------------------------------------------------------------
function M.spawned(f: Fighter)
	bodies[f.char] = f
	local life = f.player and lives[f.player]
	if life and life.died then
		life.died = false
		if has(f, "ToughStart") then stateOf(f).tough = FX.now() + N.ToughStart.time end
	end
end
function M.died(f: Fighter, by: Fighter?)
	if not f.player then return end
	local life = lives[f.player] or {}
	lives[f.player] = life
	life.died = true
	if by and by ~= f then life.killer, life.killedAt = identity(by), FX.now() end
end

-- by beat f: a creature died, a fighter went down. a: the swing, or nil
function M.beaten(f: Fighter, by: Fighter?, a: Swing?)
	if f.player and by then
		local life = lives[f.player] or {}
		lives[f.player] = life
		life.killer, life.killedAt = identity(by), FX.now()
	end
	if not by then return end
	local fire = states[f] and states[f].ills and states[f].ills.Burning
	if fire and has(fire.by, "SpreadingFire") then
		local best, far = nil, N.SpreadingFire
		FX.each(function(g: Fighter)
			if g ~= f and FX.foe(fire.by, g) and g.state ~= "downed" and apart(f, g) <= far then best, far = g, apart(f, g) end
		end)
		if best then M.burn(best, fire.by, "Burning", fire.each * fire.left, fire.left) end
	end
	local s = stateOf(by)
	if has(by, "Finisher") then gain(by, N.Finisher) end
	if a and (a.charge or 0) > 0 and armed(by, "Momentum", "Heavy") then s.momentum = FX.now() + N.Momentum end
	local life = by.player and lives[by.player]
	if life and life.killer == identity(f) then life.killer = nil end
	if s.dying and s.dying.by == f then
		s.dying = nil
		by.hum.Health = math.max(by.hum.Health, N.LongGoodbye.health)
	end
end

-- a blow that would end f. True when the card keeps them standing for now
function M.deadly(f: Fighter, by: Fighter?): boolean
	local s = stateOf(f)
	if s.dying then return true end
	if by and by ~= f and not s.fight.tide and has(f, "WhatTheTideOwes") then
		touch(f).fight.tide = true
		f.hum.Health = 1
		FX.each(function(g: Fighter)
			if FX.foe(f, g) and apart(f, g) <= N.WhatTheTideOwes.studs then
				local away = flat(g.root.Position - f.root.Position)
				FX.push(g, away.Magnitude > 0.1 and away.Unit or f.root.CFrame.LookVector, N.WhatTheTideOwes.push, 20)
			end
		end)
		return true
	end
	if not by or s.fight.goodbye or not has(f, "LongGoodbye") then return false end
	touch(f).fight.goodbye = true
	f.hum.Health = 1
	s.dying = { by = by, till = FX.now() + N.LongGoodbye.time }
	return true
end

---------------------------------------------------------------------------
-- Swinging
---------------------------------------------------------------------------
-- a new attack a of f has begun
function M.swing(f: Fighter, a: Swing)
	local s, t = stateOf(f), FX.now()
	s.tough, s.stillAt = nil, nil
	if a.slot == "Light" and f.chain == 1 or a.slot == "Heavy" then s.held = nil end
	local quiet = t - (s.swungAt or s.first)
	s.swungAt = t
	a.offWall = s.wallAt ~= nil and t - s.wallAt <= N.OffTheWall.within and has(f, "OffTheWall") or nil
	a.saddle = s.saddleAt ~= nil and t - s.saddleAt <= N.EmptySaddle.within and has(f, "EmptySaddle") or nil
	if a.slot == "Air" and f.heavyHeld and armed(f, "LetItFall", "Heavy") then s.falling = a end
	a.drawn = s.drewAt ~= nil and t - s.drewAt <= N.DrawnIsStruck.time and armed(f, "DrawnIsStruck", "Light") or nil
	s.drewAt = nil
	if a.slot == "Light" then -- Paper Cuts: how many blows of this chain have landed
		if f.chain == 1 then s.landed = 0 end
		s.strokes = f.chain
	end
	a.heldBack = quiet >= N.HeldBack.wait and fighting(s) and a.kind == "light" and armed(f, "HeldBack", "Light") or nil
	if a.slot == "Light" and f.chain == 1 and a.kind == "light" then s.feinted = nil end
	if a.canCharge and (s.momentum or 0) > t and armed(f, "Momentum", "Heavy") then
		s.momentum = nil
		a.charged, a.charge = true, 1
		a.dmgMul = 1 + (a.move.charge.bonus or 0)
		M.charged(f, a)
	end
end
function M.drew(f: Fighter) stateOf(f).drewAt = FX.now() end
-- where on the blade a sweep met g: The Measure counts the last quarter
function M.touched(f: Fighter, g: Fighter, a: Swing, at: Vector3, from: Vector3, tip: Vector3)
	if not armed(f, "TheMeasure", "Medium") then return end
	local blade = tip - from
	if (at - from):Dot(blade) < N.Measure.from * blade:Dot(blade) then return end
	a.tips = a.tips or {}
	a.tips[g] = true
end
-- another weapon in the hand: how far the chain is now
function M.swapped(f: Fighter, before: string, chain: number): number
	if chain > 0 and K.Mastery.Class[before] == "Light" and armed(f, "QuickSwap", "Heavy") and ready(stateOf(f), "swapAt", N.QuickSwap) then return chain end
	return 0
end

-- a charge was let go (a.charge 0 to 1)
function M.charged(f: Fighter, a: Swing)
	if a.charge >= 0.99 and has(f, "StrikeTheSeam") then a.seam = true end
	if a.charge >= 0.99 and has(f, "AllIn") then
		a.allIn = f.resolve / N.AllIn / 100
		f.resolve = 0
	end
end

function M.feintCost(f: Fighter, cost: number): number
	local s = stateOf(f)
	if not s.feinted and armed(f, "ChangeOfMind", "Medium") then return 0 end
	return cost
end
function M.feinted(f: Fighter)
	stateOf(f).feinted = true
	local t = FX.now()
	FX.each(function(g: Fighter)
		local d = g ~= f and stateOf(g).lastDodge
		if d and t - d.at <= N.FeintBait and apart(f, g) <= 14 and has(g, "BaitTaken") then
			gain(g, d.cost)
			d.cost = 0
		end
	end)
end

-- block and heavy together: another stance
function M.stance(f: Fighter): boolean
	if not armed(f, "ChangeOfStance", "Medium") then return false end
	local s = stateOf(f)
	if not ready(s, "stanceAt", N.ChangeOfStance.every) then return true end
	s.stance = s.stance == "Open" and "Closed" or "Open"
	f.char:SetAttribute("CardStance", s.stance)
	FX.say(f, s.stance == "Open" and "Open stance: you deal and take 8% more." or "Closed stance: you deal and take 8% less.")
	return true
end

-- may this blow wait at the top of its swing while the key is down? Seconds, 0: no. opens: it begins a new string of light blows, after a pause
function M.hold(f: Fighter, a: Swing, opens: boolean?): number
	local s = stateOf(f)
	if s.held or a.canCharge then return 0 end
	local last = a.slot == "Light" and a.set ~= nil and f.chain == a.set.Chain
	local price = nil
	if f.weapon == "Fists" then
		if (last or a.slot == "Heavy") and has(f, "WaitForIt") then price = N.WaitForIt end
	elseif opens and f.chain > 1 and a.slot == "Light" and armed(f, "WrongBeat", "Light") then
		price = N.WrongBeat
	elseif last and armed(f, "LastWord", "Medium") then
		price = 0
		a.late = true
	end
	if not price or f.resolve < price then return 0 end
	lose(f, price)
	s.held, a.held = true, true
	a.holdLeast = opens and 0 or N.HoldLeast
	return N.HoldMost
end
-- lying on the ground: a key brings f back up at once. True when it did
function M.rise(f: Fighter, action: string): boolean
	if action == "Dodge" then
		if f.resolve < N.KipUp or not has(f, "KipUp") or not FX.rise(f) then return false end
		lose(f, N.KipUp)
		return true
	end
	if not has(f, "BackOnYourFeet") or not FX.rise(f) then return false end
	local by = stateOf(f).hurtBy
	if by and FX.foe(f, by) and by.state ~= "downed" and apart(f, by) <= N.Kick.reach then
		FX.hurt(by, N.Kick.damage, f, { Ill = "Kick" })
		local away = flat(by.root.Position - f.root.Position)
		FX.push(by, away.Magnitude > 0.1 and away.Unit or f.root.CFrame.LookVector, N.Kick.push, 14)
	end
	return true
end
-- someone grabs f. True: f tears free
function M.tearFree(f: Fighter, by: Fighter): boolean
	if stateOf(f).fight.torn or not has(f, "TearFree") then return false end
	touch(f).fight.torn = true
	FX.hurt(by, N.TearFree, f, { Ill = "Torn" })
	return true
end

---------------------------------------------------------------------------
-- Damage: `amount` that by's blow or spell is about to do to f
---------------------------------------------------------------------------
local function lone(f: Fighter): boolean
	local n = 0
	FX.each(function(g: Fighter) if g ~= f and FX.foe(f, g) and apart(f, g) <= N.Duellist.studs then n += 1 end end)
	return n == 1
end

function M.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: Swing?, blocking: boolean?): number
	if amount <= 0 then return amount end
	local t, more, less = FX.now(), 0, 0
	if by and by ~= f then
		local s = stateOf(by)
		if has(by, "GlassEdge") then more += N.GlassEdge end
		if has(by, "NoGuard") then more += N.NoGuard.more end
		if s.stance and armed(by, "ChangeOfStance", "Medium") then more += s.stance == "Open" and N.ChangeOfStance.share or -N.ChangeOfStance.share end
		if has(by, "LastCrack") and by.player and (by.player:GetAttribute("RingCracks") or 0) >= N.LastCrack.cracks then more += N.LastCrack.more end
		if s.fight.grudge and s.fight.grudge[f] and fighting(s) and has(by, "Grudge") then more += N.Grudge end
		if has(by, "Duellist") and lone(by) then more += N.Duellist.share end
		local life = by.player and lives[by.player]
		if life and life.killer ~= nil and life.killer == identity(f) and has(by, "Again") then more += N.Again end
		local kind = by.player and f.creature
		if kind and has(by, "KnowYourPrey") and PROG.prey(by.player, kind) >= N.KnowYourPrey.skins then more += N.KnowYourPrey.more end
		if has(by, "SlowToAnger") and fighting(s) then
			local into = t - s.first
			if into <= N.SlowToAnger.before then more -= N.SlowToAnger.less elseif into >= N.SlowToAnger.after then more += N.SlowToAnger.more end
		end
		if a and a.kind ~= "spell" and a.kind ~= "shock" and by.hum.SeatPart and s.gallopAt and t - s.gallopAt <= N.LanceArm.within and not blocking and armed(by, "LanceArm", "Medium") and ready(s, "lanceAt", N.LanceArm.every) then
			more += N.LanceArm.more
		end
		if a then -- a blow with the weapon
			if s.rhythm and s.rhythm.till > t and armed(by, "SteelRhythm", "Medium") then more += N.SteelRhythm.more * s.rhythm.n end
			if s.riposteTill and s.riposteTill > t and not blocking and armed(by, "Riposte", "Medium") then
				more += N.Riposte.more
				a.riposte = true
			end
			if a.drawn then more += N.DrawnIsStruck.more end
			if a.heldBack then more += N.HeldBack.more end
			if a.allIn then more += a.allIn end
			if a.offWall then more += N.OffTheWall.more end
			if a.tips and a.tips[f] then more += N.Measure.more end
			if f.state == "knockdown" and has(by, "CrushingWeight") then more += N.CrushingWeight end
			local count = s.small and s.small.on == f and s.small.n or 0
			if a.kind == "light" or a.kind == "finisher" then
				if count == N.SevenSmallWounds - 1 and not blocking and armed(by, "SevenSmallWounds", "Light") then amount *= 2 end
			end
		end
	end
	local s = stateOf(f)
	if s.tough and s.tough > t and has(f, "ToughStart") then less += N.ToughStart.less end
	if has(f, "GlassEdge") then less -= N.GlassEdge end
	if s.stance and armed(f, "ChangeOfStance", "Medium") then less += s.stance == "Open" and -N.ChangeOfStance.share or N.ChangeOfStance.share end
	if f.blocking and not M.noGuard(f) and s.guardAt and t - s.guardAt >= N.WardensStance.after and has(f, "WardensStance") then less += N.WardensStance.less end
	if by and by ~= f then
		if a and apart(f, by) <= N.CloseQuarters.studs and class(by) ~= "Light" and armed(f, "CloseQuarters", "Light") then less += N.CloseQuarters.less end
		if has(f, "Duellist") and lone(f) then less += N.Duellist.share end
	end
	return amount * math.max(0, 1 + more) * math.max(0, 1 - less)
end

-- after the damage. before, after: f's health around it
function M.damaged(f: Fighter, by: Fighter?, before: number, after: number)
	local lost = before - after
	if lost <= 0 then return end
	local s = touch(f)
	s.hurtAt = FX.now()
	if by and by ~= f then
		local o = touch(by)
		s.hurtBy = by
		s.fight.foes, o.fight.foes = s.fight.foes or {}, o.fight.foes or {}
		s.fight.foes[by], o.fight.foes[f] = s.fight.foes[by] or FX.now(), o.fight.foes[f] or FX.now()
	end
	if after <= 0 or f.state == "downed" or f.state == "dead" then return end
	if lost >= N.BloodUp.damage and has(f, "BloodUp") then
		gain(f, N.BloodUp.stamina)
		if has(f, "PaidBack") and ready(s, "paidAt", N.PaidBack.every) then s.payBack = FX.now() + N.PaidBack.within end
	end
	if not s.fight.breath and after < f.hum.MaxHealth * N.SecondBreath and has(f, "SecondBreath") then
		s.fight.breath = true
		gain(f, math.huge)
	end
end

-- poise damage of a blow
function M.poise(f: Fighter, amount: number, by: Fighter, a: Swing, blocking: boolean?): number
	if a.kind == "finisher" and has(by, "HeavyHitter") then amount *= 1 + N.HeavyHitter end
	if a.late then amount *= 1 + N.LastWord end
	if blocking then
		if HEAVY[a.kind] and armed(by, "Shieldbreaker", "Heavy") then amount *= 1 + N.Shieldbreaker end
		if HEAVY[a.kind] and has(f, "Grip") then amount *= 1 - N.Grip end
	end
	return amount
end

---------------------------------------------------------------------------
-- Stuns
---------------------------------------------------------------------------
-- how long a stun lasts on f; 0: none at all. The opening a parry earns is never made shorter, nor the flinch that links a string of light blows
-- Heart of the Mountain: who stands still for a second is as firm as a rock
local function rock(f: Fighter): boolean
	local s = stateOf(f)
	return s.stillAt ~= nil and FX.now() - s.stillAt >= N.HeartOfTheMountain and has(f, "HeartOfTheMountain")
end
-- It Said No: the first thing in a fight that would hold f
local function no(f: Fighter): boolean
	if stateOf(f).fight.no or not has(f, "ItSaidNo") then return false end
	touch(f).fight.no = true
	return true
end
function M.stunFor(f: Fighter, seconds: number, reaction: string?): number
	if reaction == "parried" or reaction == "flinch" or f.atk then return seconds end -- a parry can also break the poise of the attacker: that is why f.atk
	local s, t = stateOf(f), FX.now()
	if s.cannotStun and t < s.cannotStun and has(f, "StillUnmoved") then return 0 end
	if reaction == "guardbreak" and f.blocking and not s.fight.notYet and has(f, "NotYet") then
		touch(f).fight.notYet = true
		f.poise = FX.maxPoise * N.NotYet
		f.guardBrokenUntil = 0
		return 0
	end
	if reaction ~= "guardbreak" and (rock(f) or no(f)) then return 0 end
	local share = 1
	if reaction == "stagger" and has(f, "QuickRecovery") then share -= N.QuickRecovery end
	if has(f, "ColdShoulder") then share *= 1 - N.ColdShoulder end
	if has(f, "Unmoved") and not touch(f).fight.unmoved then
		s.fight.unmoved = true
		share *= N.Unmoved
	end
	if has(f, "StillUnmoved") then s.cannotStun = t + seconds * share + N.StillUnmoved end
	return seconds * share
end

-- by's blow meets f in the middle of their own: does it leave them standing?
function M.armored(f: Fighter, by: Fighter, a: Swing): boolean
	local own = f.atk
	if not own then return false end
	if own.charging and a.kind == "light" and has(f, "WeightOfTheSwing") then return true end
	if f.state == "active" and by.state == "active" and not own.simple and armed(f, "TheBind", "Medium") then
		task.defer(FX.stun, by, 0.3, "flinch", (by.root.Position - f.root.Position))
		return true
	end
	return false
end

-- true: f is pushed back instead of falling
function M.onlyPushed(f: Fighter, dir: Vector3): boolean
	if rock(f) or no(f) then return true end
	if not (has(f, "OnlyPushed") and ready(stateOf(f), "pushedAt", N.OnlyPushed.every)) then return false end
	FX.push(f, dir, N.OnlyPushed.studs, 14)
	return true
end

---------------------------------------------------------------------------
-- Guard and parry
---------------------------------------------------------------------------
function M.parryFrames(f: Fighter, frames: number, by: Fighter?, a: Swing?): number
	if has(f, "NoGuard") then frames += N.NoGuard.frames end
	if a and a.move then
		local seen = stateOf(f).seen
		if seen and seen.move == a.move.id and seen.till > FX.now() and armed(f, "SameAgain", "Medium") then frames += N.SameAgain.frames end
	end
	return math.min(frames, N.MostParryFrames)
end
-- a guard that may still parry, but holds nothing back
function M.noGuard(f: Fighter): boolean
	return has(f, "NoGuard") or (stateOf(f).split or 0) > FX.now()
end
function M.guardUp(f: Fighter) stateOf(f).guardAt = FX.now() end

function M.parried(f: Fighter, by: Fighter, a: Swing)
	local s, t = touch(f), FX.now()
	touch(by)
	if a.held and has(f, "NeverRushed") then
		gain(f, N.NeverRushed.gain)
		lose(by, N.NeverRushed.lose)
	end
	if armed(f, "SteelRhythm", "Medium") then
		local r = s.rhythm
		s.rhythm = { n = math.min(N.SteelRhythm.most, (r and r.till > t and r.n or 0) + 1), till = t + N.SteelRhythm.time }
	end
	s.riposteTill = t + N.Riposte.time
	if has(f, "BattleReader") then
		s.fight.read = s.fight.read or {}
		s.fight.read[by] = (s.fight.read[by] or 0) + 1
		if s.fight.read[by] == N.BattleReader then M.tell(f, "Bars", { char = by.char, on = true }) end
	end
	local seen = s.seen
	if seen and a.move and seen.move == a.move.id and seen.till > t and armed(f, "OldAcquaintance", "Medium") then lose(by, N.OldAcquaintance) end
	if has(f, "Spellblade") then
		local char = f.char
		char:SetAttribute("Mana", math.min(char:GetAttribute("MaxMana") or 0, (char:GetAttribute("Mana") or 0) + N.Spellblade))
	end
	if has(f, "DancingGuard") then
		FX.each(function(g: Fighter) if FX.foe(f, g) and apart(f, g) <= N.DancingGuard.studs then M.slow(g, N.DancingGuard.slow, N.DancingGuard.time) end end)
	end
end

function M.blocked(f: Fighter, by: Fighter)
	touch(f)
	touch(by)
	local v, away = flat(f.root.AssemblyLinearVelocity), flat(f.root.Position - by.root.Position)
	if away.Magnitude > 0.1 and v:Dot(away.Unit) > 2 and has(f, "ThreeStepsBack") then gain(f, N.ThreeStepsBack) end
end
function M.guardBroken(f: Fighter, by: Fighter)
	if armed(by, "SplitTheShield", "Heavy") and f.state == "stunned" then stateOf(f).split = (f.stateUntil or FX.now()) + N.SplitTheShield end
end

---------------------------------------------------------------------------
-- A clean hit, before its reaction of by's swing a on f. broke: it broke a limb
---------------------------------------------------------------------------
function M.hit(f: Fighter, by: Fighter, a: Swing, broke: boolean?)
	local s, o, t = touch(by), touch(f), FX.now()
	s.hitAt = t
	o.small = nil
	if a.move then o.seen = { move = a.move.id, till = t + N.SameAgain.time } end
	if broke then
		o.fight.grudge = o.fight.grudge or {}
		o.fight.grudge[by] = true
	end
	if s.payBack and s.payBack > t then
		s.payBack = nil
		heal(by, N.PaidBack.health)
	end
	if a.riposte then
		s.riposteTill, a.riposte = nil, nil
		if has(by, "AnswerInKind") and ready(s, "answerAt", N.AnswerInKind.every) then heal(by, N.AnswerInKind.health) end
	end
	if a.kind == "light" then o.lightAt = t end
	if a.slot == "Light" and not a.counted then
		a.counted = true
		s.landed = (s.landed or 0) + 1
	end
	if a.saddle then
		a.saddle = nil
		s.saddleAt = nil
		FX.each(function(g: Fighter) if FX.foe(by, g) and apart(f, g) <= N.EmptySaddle.studs then FX.damagePoise(g, N.EmptySaddle.poise) end end)
	end
	if s.redHot and a.kind ~= "spell" and a.kind ~= "shock" then
		if s.redHot.till > t and armed(by, "RedIron", "Heavy") then
			M.burn(f, by, "Burning", N.RedIron.burn, N.RedIron.time)
			s.redHot.left -= 1
		else
			s.redHot.left = 0
		end
		if s.redHot.left <= 0 then
			s.redHot = nil
			by.char:SetAttribute("RedHot", nil)
		end
	end
	local mine = class(by)
	local sort = a.kind == "spell" and "ability" or a.kind == "heavy" and "heavy" or (a.kind == "light" or a.kind == "finisher") and "light" or nil
	if sort and armed(by, "ThreeGoodCuts", "Medium") then
		s.cuts = s.cuts and s.cuts.on == f and s.cuts or { on = f }
		s.cuts[sort] = t
		local since = t - N.ThreeGoodCuts.within
		if (s.cuts.ability or 0) >= since and (s.cuts.heavy or 0) >= since and (s.cuts.light or 0) >= since then
			s.cuts = nil
			FX.damagePoise(f, N.ThreeGoodCuts.poise)
		end
	end
	if a.kind == "heavy" and (a.charge or 0) >= 0.99 and armed(by, "BellRinger", "Heavy") then
		o.bellTill = t + N.BellRinger.time
		f.char:SetAttribute("Deaf", true)
	end
	if a.kind == "heavy" and s.weak and s.weak[f] then
		s.weak[f] = false
		f.char:SetAttribute("WeakPoint", nil)
		FX.damagePoise(f, N.FractureLine.poise)
	end
	if a.kind == "light" or a.kind == "finisher" then
		if mine == "Light" then
			local n = (s.small and s.small.on == f and s.small.n or 0) + 1
			s.small = { on = f, n = n % N.SevenSmallWounds }
			if f.sprinting and has(by, "Hamstring") then
				f.sprinting = false
				f.char:SetAttribute("Sprinting", false)
				o.lameTill, o.lameBy = t + N.Hamstring, { by = by, at = t }
				FX.speed(f)
			end
		end
	end
	if a.kind == "finisher" then
		if mine == "Light" then
			o.taps = o.taps or {}
			if has(by, "KnuckleTap") and t >= (o.taps[by] or 0) then
				o.taps[by] = t + N.KnuckleTap.every
				lose(f, N.KnuckleTap.stamina)
			end
			if has(by, "BleedingEdge") then M.burn(f, by, "Bleeding", N.BleedingEdge.damage, N.BleedingEdge.time) end
			local lame = o.lameBy
			if lame and lame.by == by and t - lame.at <= N.NowhereToRun.within and has(by, "NowhereToRun") and ready(s, "nowhereAt", N.NowhereToRun.every) then
				o.pinnedTill = t + N.NowhereToRun.time
			end
		elseif mine == "Medium" and has(by, "WideBerth") then
			FX.each(function(g: Fighter)
				if g ~= f and FX.foe(by, g) and apart(by, g) <= N.WideBerth.studs then
					local away = flat(g.root.Position - by.root.Position)
					FX.push(g, away.Magnitude > 0.1 and away.Unit or by.root.CFrame.LookVector, N.WideBerth.push, 14)
				end
			end)
		end
	elseif a.kind == "heavy" and mine == "Heavy" and has(by, "TreeFeller") then
		o.felled = o.felled or {}
		local mark = o.felled[by]
		if mark and mark.rest and t < mark.rest then return end
		if mark and mark.at and t - mark.at <= N.TreeFeller.within then
			o.felled[by] = { rest = t + N.TreeFeller.every }
			task.defer(function() -- after the blow's own reaction
				if f.state ~= "downed" and f.state ~= "dead" and f.state ~= "knockdown" then
					FX.stun(f, N.TreeFeller.kneel, "stagger", flat(f.root.Position - by.root.Position))
				end
			end)
		else
			o.felled[by] = { at = t }
		end
	end
end

---------------------------------------------------------------------------
-- Dodging and moving
---------------------------------------------------------------------------
function M.canDodge(f: Fighter): boolean return (stateOf(f).pinnedTill or 0) <= FX.now() end
function M.canSprint(f: Fighter): boolean return (stateOf(f).lameTill or 0) <= FX.now() end

-- how long a fear of so many seconds lasts on f (FearService): the first hold of a fight meets It Said No
function M.fearFor(f: Fighter, seconds: number): number
	if no(f) then return 0 end
	return has(f, "ColdShoulder") and seconds * (1 - N.ColdShoulder) or seconds
end
-- whoever f fights, the one who hurt them last first
function M.lastFoe(f: Fighter): Fighter?
	local s = states[f]
	if not s or not fighting(s) then return nil end
	if s.hurtBy and s.hurtBy.char.Parent and s.hurtBy.state ~= "dead" then return s.hurtBy end
	for g in pairs(s.fight.foes or {}) do if g.char.Parent and g.state ~= "dead" then return g end end
	return nil
end
-- what this dodge costs f. pay = false: only asking
function M.dodgeCost(f: Fighter, cost: number, pay: boolean?): number
	local s, t = stateOf(f), FX.now()
	if s.hitAt and t - s.hitAt <= N.FreeStep.within and t >= (s.freeStepAt or 0) and has(f, "FreeStep") then
		if pay then s.freeStepAt = t + N.FreeStep.every end
		cost = 0
	end
	if has(f, "NoGuard") then cost *= N.NoGuard.dodge end
	if f.hum.Health >= f.hum.MaxHealth - 0.5 and has(f, "Untouched") then cost *= 1 - N.Untouched end
	if f.resolve < cost and f.hum.Health > N.EmptyLungs and has(f, "EmptyLungs") then
		if pay then f.hum.Health -= N.EmptyLungs end
		return 0
	end
	if pay then s.lastDodge = { at = t, cost = cost } end
	return cost
end
-- f slipped by's blow, which met them `into` seconds into the dodge
function M.dodged(f: Fighter, by: Fighter, into: number)
	touch(f)
	touch(by)
	if into <= N.LastMoment and armed(f, "OffBalance", "Light") then FX.damagePoise(by, N.OffBalance) end
end

function M.slow(f: Fighter, share: number, seconds: number)
	if has(f, "HoldFast") then share *= 1 - N.HoldFast end
	if has(f, "ColdShoulder") then seconds *= 1 - N.ColdShoulder end
	local s, t = stateOf(f), FX.now()
	if s.slow and s.slow.till > t and s.slow.share > share then return end
	s.slow = { share = share, till = t + seconds }
	FX.speed(f)
end
-- Clean Slate
function M.unslow(f: Fighter)
	local s = stateOf(f)
	s.slow, s.lameTill, s.pinnedTill = nil, nil, nil
	FX.speed(f)
end
function M.speed(f: Fighter, speed: number): number
	local slow, held = stateOf(f).slow, f.char:GetAttribute("HeldMul")
	if type(held) == "number" and held > 0 and held < 1 and has(f, "HoldFast") then speed *= (1 - (1 - held) * (1 - N.HoldFast)) / held end
	if stateOf(f).following then speed *= 1 + N.RedThread.faster end
	return slow and slow.till > FX.now() and speed * (1 - slow.share) or speed
end
function M.blockSpeed(f: Fighter, speed: number, full: number): number return has(f, "MovingWall") and full or speed end
function M.pushMul(f: Fighter): number return rock(f) and 0 or has(f, "Rooted") and 1 - N.Rooted or 1 end

---------------------------------------------------------------------------
-- Questions of the other scripts
---------------------------------------------------------------------------
local function of(who: any): Fighter? return bodies[who] or bodies[who and who.Character] end -- a character or a player

-- groups (GroupCards puts the real ones here): what a blow is worth between friends; somebody near takes the wound
function M.share(_attacker: any, _target: any): number return 1 end
function M.burden(_f: Fighter, _limb: string): boolean return false end
-- is a player (or a dummy's model) in a fight? Blows within the last seconds, or lying down
function M.fighting(who: any): boolean
	local f = of(who)
	local s = f and states[f]
	return f ~= nil and f.state ~= "dead" and (f.state == "downed" or s ~= nil and fighting(s))
end
-- the admin menu: the model of the nearest body without a player
function M.nearestDummy(player: any, test: (any) -> boolean): any
	local f = of(player)
	local best, far = nil, 60
	if f then
		FX.each(function(g: Fighter) if not g.player and g.state ~= "dead" and apart(f, g) < far and test(g.char) then best, far = g.char, apart(f, g) end end)
	end
	return best
end

-- LimbService: the chance that this blow wounds. blow "Ending" is the last one of a light chain
function M.woundChance(attacker: any, target: any, blow: string?, chance: number): number
	local f = of(attacker)
	local s = f and states[f]
	if blow == "Ending" and f and s and (s.strokes or 0) > 1 and (s.landed or 0) >= s.strokes - 1 and armed(f, "PaperCuts", "Light") then chance += N.PaperCuts end
	return chance * M.share(attacker, target)
end
function M.bandaged(_f: Fighter, _amount: number) end -- FootworkCards fills it in (Needlework)
-- healing is about to reach someone. True: it comes later and stronger, through give(amount)
function M.medicine(char: any, amount: number, give: (number) -> ()): boolean
	local f = of(char)
	if f then M.bandaged(f, amount) end
	if not f or not fighting(stateOf(f)) or not has(f, "LateMedicine") then return false end
	local s = stateOf(f)
	s.medicine = s.medicine or {}
	table.insert(s.medicine, { at = FX.now() + N.LateMedicine.after, amount = amount * (1 + N.LateMedicine.more), give = give })
	return true
end
-- Turn the Page: another spell in a slot in the middle of a fight, once. done() runs when the page has turned
function M.turnPage(player: any, done: () -> ()): boolean
	local f = of(player)
	if not f or f.state ~= "idle" or not has(f, "TurnThePage") or not fighting(stateOf(f)) or stateOf(f).fight.page then return false end
	stateOf(f).fight.page = true
	task.delay(N.TurnThePage, function() if f.char.Parent and f.hum.Health > 0 and f.state ~= "downed" then done() end end)
	return true
end
-- GameServer: a bandage was hit. True: it was only a light blow, the bandage stays
function M.unshaken(char: any): boolean
	local f = of(char)
	if not f or not has(f, "ThickSkin") then return false end
	local s = stateOf(f)
	return s.lightAt ~= nil and s.hurtAt ~= nil and math.abs(s.hurtAt - s.lightAt) < 0.05
end
function M.bandageTime(player: any, seconds: number): number return PROG.awake(player, "FieldDressing") and seconds * N.FieldDressing or seconds end
-- mining and skinning: does the work go on although they were hit? For a moment after it nothing about the blow counts
function M.steady(player: any, hit: boolean?): boolean
	local f = of(player)
	if not f then return false end
	local s, t = stateOf(f), FX.now()
	if (s.steadyTill or 0) > t then return true end
	if not hit or not has(f, "SteadyHands") or not ready(s, "steadyAt", N.SteadyHands.every) then return false end
	s.steadyTill = t + N.SteadyHands.grace
	return true
end
-- death: does the bag stay shut, because someone far above them did it?
function M.spared(player: any): boolean
	local life = lives[player]
	local by = life and life.killer
	if not by or by == player or type(by) == "string" or FX.now() - (life.killedAt or -math.huge) > N.BeneathYou.within then return false end
	return PROG.awake(player, "BeneathYou") and PROG.rating(by) - PROG.rating(player) >= N.BeneathYou.above
end
-- limbs: a limb is about to break. False: the scar holds
function M.breaks(char: any, limb: string): boolean
	local f = of(char)
	local life = f and f.player and lives[f.player]
	local scar = life and life.scars and life.scars[limb]
	if scar and scar > FX.now() and has(f, "ScarTissue") and M.roll() < N.ScarTissue.chance then return false end
	return not (f and M.burden(f, limb))
end
function M.healed(char: any, limb: string)
	local f = of(char)
	if not (f and f.player) then return end
	local life = lives[f.player] or {}
	lives[f.player] = life
	life.scars = life.scars or {}
	;(life.scars :: any)[limb] = FX.now() + N.ScarTissue.time
end
-- seconds a limb that just broke keeps working
function M.stubborn(char: any, limb: string): number
	local f = of(char)
	if not f or not has(f, "StubbornBones") then return 0 end
	local s = touch(f)
	if s.fight["bone" .. limb] then return 0 end
	s.fight["bone" .. limb] = true
	return N.StubbornBones
end
-- hunting
function M.skinTime(player: any, seconds: number): number
	local f = of(player)
	return f and armed(f, "FieldButcher", "Light") and seconds * N.FieldButcher or seconds
end
-- does a wild animal of this level leave them alone, because they face it and walk? angryFor: seconds since they hurt it
function M.cowed(player: any, at: Vector3, level: number, angryFor: number): boolean
	local f = of(player)
	if not f or angryFor < N.StareItDown.angry or not has(f, "StareItDown") or level >= PROG.rating(player) then return false end
	local to = flat(at - f.root.Position)
	if to.Magnitude < 0.1 or f.sprinting or flat(f.root.AssemblyLinearVelocity).Magnitude > N.StareItDown.speed then return false end
	return f.root.CFrame.LookVector:Dot(to.Unit) >= N.StareItDown.dot
end

-- spells. f begins to charge this one: who has met it before reads its name
local function knows(g: Fighter, id: string): boolean
	local life = g.player and lives[g.player]
	return life ~= nil and life.spells ~= nil and life.spells[id] == true and has(g, "MarginNotes")
end
function M.begins(f: Fighter, id: string)
	FX.each(function(g: Fighter)
		if g ~= f and knows(g, id) and FX.foe(g, f) and apart(f, g) <= N.MarginNotes then M.tell(g, "Named", { char = f.char, id = id }) end
	end)
end
-- what became of a spell of f on g: "hit", "dodged", "blocked", "parried"
function M.answered(g: Fighter, f: Fighter, id: string, group: string, what: string)
	if what == "hit" then
		if g.player then
			local life = lives[g.player] or {}
			lives[g.player] = life
			life.spells = life.spells or {}
			;(life.spells :: any)[id] = true
		end
		if group == "Blood" and has(f, "RedThread") and not has(g, "SoftFeet") then -- who walks on soft feet leaves no tracks
			stateOf(f).thread = { on = g, till = FX.now() + N.RedThread.time, next = 0, steps = {} }
			M.tell(f, "Thread", { char = g.char, time = N.RedThread.time })
		end
	elseif (what == "dodged" or what == "blocked") and knows(g, id) and has(g, "ToldYouSo") then
		local char = g.char
		char:SetAttribute("Mana", math.min(char:GetAttribute("MaxMana") or 0, (char:GetAttribute("Mana") or 0) + N.ToldYouSo))
	end
end

---------------------------------------------------------------------------
-- What a card lets its owner see: looked up twice a second, sent only when it changed
---------------------------------------------------------------------------
-- a creature that would come for you; a hare or a deer is no danger
local function wild(g: Fighter): boolean
	local def = g.creature and K.Creatures[g.creature]
	return def == nil or def.behaviour ~= "flee"
end
-- a creature or a bandit that means harm
function M.wild(g: Fighter): boolean return g.creature ~= nil and wild(g) or g.char:GetAttribute("NpcMode") == "bandit" end
local function look(f: Fighter, s: State, t: number)
	local function show(what: string, on: boolean, studs: number, test: ((Fighter) -> boolean)?)
		local list, key = {}, {}
		if on then
			FX.each(function(g: Fighter)
				if g ~= f and g.state ~= "dead" and apart(f, g) <= studs and (not test or test(g)) then table.insert(list, g.char) key[g.char] = true end
			end)
		end
		s.shown = s.shown or {}
		local old = s.shown[what] or {}
		local same = true
		for c in pairs(old) do if not key[c] then same = false end end
		for c in pairs(key) do if not old[c] then same = false end end
		s.shown[what] = key
		if not same then M.tell(f, "See", { what = what, list = list }) end
	end
	local function foe(g: Fighter): boolean return FX.foe(f, g) end
	if has(f, "StoneSense") then
		local veins = jobs().nearVeins(f.player, f.root.Position, N.StoneSense)
		local key = {}
		for _, v in ipairs(veins) do key[v] = true end
		local same = true
		for v in pairs(s.veins or {}) do if not key[v] then same = false end end
		for v in pairs(key) do if not (s.veins and s.veins[v]) then same = false end end
		s.veins = key
		-- told again now and then: a vein that had not streamed in yet reached the player as nothing
		if not same or #veins > 0 and t >= (s.veinsAt or 0) then
			s.veinsAt = t + N.SeeAgain
			M.tell(f, "See", { what = "StoneSense", list = veins })
		end
	elseif s.veins then
		s.veins = nil
		M.tell(f, "See", { what = "StoneSense", list = {} })
	end
	show("LoudHeart", f.hum.Health < f.hum.MaxHealth * N.LoudHeart.below and has(f, "LoudHeart"), N.LoudHeart.studs, foe)
	show("WarmShapes", FX.night() and has(f, "WarmShapes"), N.WarmShapes, function(g) return g.player ~= nil or g.creature ~= nil end)
	-- whoever keeps low or goes unseen
	show("QuietRoom", s.stillAt ~= nil and t - s.stillAt >= N.QuietRoom.still and has(f, "QuietRoom"), N.QuietRoom.studs, function(g)
		local stance = g.char:GetAttribute("Stance")
		return g.player ~= nil and foe(g) and (stance == "crouch" or stance == "lie" or g.char:GetAttribute("Veil") ~= nil)
	end)
	show("Canary", f.player:GetAttribute("InCave") ~= nil and has(f, "Canary"), N.Canary, function(g)
		return g.player == nil and foe(g) and M.wild(g)
	end)
	if has(f, "LongGame") then
		for g, since in pairs(fighting(s) and s.fight.foes or {}) do
			s.fight.studied = s.fight.studied or {}
			if g.player and not s.fight.studied[g] and t - since >= N.LongGame then
				s.fight.studied[g] = true
				M.tell(f, "Skills", { char = g.char, player = g.player, on = true })
			end
		end
	end
	if not fighting(s) and s.reading then
		s.reading = nil
		M.tell(f, "Bars", { on = false })
		M.tell(f, "Skills", { on = false })
	elseif fighting(s) and (s.fight.read or s.fight.studied) then
		s.reading = true
	end
end

-- Red Thread and Follow the Red: where the bleeding one walked, and whether f runs along it
local function follow(f: Fighter, s: State, t: number)
	local th = s.thread
	local on = false
	if th and (t >= th.till or th.on.state == "dead") then
		s.thread, th = nil, nil
	end
	if th then
		if t >= th.next then
			th.next = t + N.RedThread.every
			table.insert(th.steps, th.on.root.Position)
		end
		if has(f, "FollowTheRed") and f.sprinting then
			for i = 1, #th.steps - 1 do if flat(th.steps[i] - f.root.Position).Magnitude <= N.RedThread.near then on = true break end end
		end
	end
	if on ~= (s.following == true) then
		s.following = on or nil
		FX.speed(f)
	end
end

function M.shake(_at: Vector3, _studs: number, _seconds: number) end -- AbilityService draws it
-- Let It Fall: the blow that came down with f strikes the ground
local function land(f: Fighter, s: State, a: Swing)
	local at, t = f.root.Position, FX.now()
	local atk = { Damage = (a.atk and a.atk.Damage or 0) * N.LetItFall.share, Poise = (a.atk and a.atk.Poise or 0) * N.LetItFall.share }
	FX.each(function(g: Fighter)
		if FX.foe(f, g) and not a.hits[g] and g.state ~= "downed" and flat(g.root.Position - at).Magnitude <= N.LetItFall.studs and math.abs(g.root.Position.Y - at.Y) <= 6 then
			FX.hit(f, g, { kind = "shock", slot = "Card", move = { id = "LetItFall" }, atk = atk, charge = 0, dmgMul = 1, hits = {}, wdef = a.wdef, set = a.set })
		end
	end)
	if has(f, "Aftershock") then s.broken = { at = at, till = t + N.Aftershock.time } end
	M.shake(at, N.LetItFall.studs, has(f, "Aftershock") and N.Aftershock.time or 0)
end

---------------------------------------------------------------------------
-- What runs on
---------------------------------------------------------------------------
-- bleeding or burning: one of a kind on a fighter at a time
function M.burn(f: Fighter, by: Fighter, kind: string, damage: number, seconds: number)
	local s = stateOf(f)
	s.ills = s.ills or {}
	if s.ills[kind] then return end
	if kind == "Bleeding" and has(f, "Clotting") then
		seconds *= N.Clotting
		damage *= N.Clotting
	end
	if kind ~= "Bleeding" and has(f, "SlowBlood") then
		seconds *= N.SlowBlood
		damage *= N.SlowBlood
	end
	s.ills[kind] = { by = by, left = math.floor(seconds + 0.5), each = damage / math.max(1, math.floor(seconds + 0.5)), at = FX.now() + 1 }
	f.char:SetAttribute(kind, true)
end

-- how fast stamina comes back
function M.regen(f: Fighter): number
	local s = stateOf(f)
	local more = s.stillAt and FX.now() - s.stillAt >= N.LeanOnIt.wait and armed(f, "LeanOnIt", "Heavy") and 1 + N.LeanOnIt.more or 1
	return s.bellTill and s.bellTill > FX.now() and more * (1 - N.BellRinger.less) or more
end

function M.cure(f: Fighter, kind: string)
	local s = states[f]
	if not (s and s.ills and s.ills[kind]) then return end
	s.ills[kind] = nil
	f.char:SetAttribute(kind, nil)
end

function M.tick(f: Fighter)
	local s = states[f]
	if not s then
		if not (f.player or f.cards) then return end
		s = stateOf(f)
	end
	local t = FX.now()
	if s.ills then
		for kind, ill in pairs(s.ills) do
			if f.state == "dead" or f.state == "downed" then
				s.ills[kind] = nil
				f.char:SetAttribute(kind, nil)
			elseif t >= ill.at then
				ill.at += 1
				ill.left -= 1
				if ill.left <= 0 then
					s.ills[kind] = nil
					f.char:SetAttribute(kind, nil)
				end
				FX.hurt(f, ill.each * (kind == "Burning" and f.sprinting and has(ill.by, "Kindling") and 1 + N.Kindling or 1), ill.by, { Ill = kind })
			end
		end
	end
	if s.slow and s.slow.till <= t then
		s.slow = nil
		FX.speed(f)
	end
	if s.bellTill and t >= s.bellTill then
		s.bellTill = nil
		f.char:SetAttribute("Deaf", nil)
	end
	while s.medicine and s.medicine[1] and t >= s.medicine[1].at do
		local m = table.remove(s.medicine, 1)
		if f.state ~= "dead" and f.state ~= "downed" then m.give(m.amount) end
	end
	if s.dying and t >= s.dying.till then
		local by = s.dying.by
		s.dying = nil
		if f.state ~= "dead" and f.state ~= "downed" then FX.finish(f, by) end
	end
	if not (f.player or f.cards) or f.state == "dead" or f.state == "downed" then return end
	if flat(f.root.AssemblyLinearVelocity).Magnitude > 0.5 then s.stillAt = nil elseif not s.stillAt then s.stillAt = t end
	local move = f.char:GetAttribute("Parkour")
	if move == "wallrunL" or move == "wallrunR" then s.wallAt = t end
	if s.falling and not FX.airborne(f) then
		local a = s.falling
		s.falling = nil
		if f.atk == a and f.state ~= "windup" then land(f, s, a) elseif f.atk == a then s.falling = a end -- it strikes when the blow does
	elseif s.falling and f.atk ~= s.falling then
		s.falling = nil
	end
	if s.broken then
		if t >= s.broken.till then s.broken = nil else
			FX.each(function(g: Fighter)
				if FX.foe(f, g) and flat(g.root.Position - s.broken.at).Magnitude <= N.LetItFall.studs and not (s.slowed and (s.slowed[g] or 0) > t) then
					s.slowed = s.slowed or {}
					s.slowed[g] = t + 0.25
					M.slow(g, N.Aftershock.slow, 0.35)
				end
			end)
		end
	end
	if s.thread or s.following then follow(f, s, t) end
	if f.atk and f.atk.seam and f.state == "active" then
		f.atk.seam = nil
		if f.player then jobs().seam(f.player, f.root.Position, f.root.CFrame.LookVector) end
	end
	if f.player and t >= (s.eyesAt or 0) then
		s.eyesAt = t + 0.5
		look(f, s, t)
		if has(f, "BiteTheTongue") or s.hides then
			s.hides = has(f, "BiteTheTongue") or nil
			local want = s.hides and f.hum.Health >= f.hum.MaxHealth * N.BiteTheTongue and Enum.HumanoidHealthDisplayType.AlwaysOff or Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
			if f.hum.HealthDisplayType ~= want then f.hum.HealthDisplayType = want end
		end
		local seat = f.hum.SeatPart
		local horse = seat and seat.Parent
		local gallop = horse and horse:GetAttribute("GallopSpeed")
		if gallop and flat(seat.AssemblyLinearVelocity).Magnitude >= gallop * N.EmptySaddle.gallop then s.gallopAt = t end
		-- Red Iron: standing still with the weapon at a fire
		if s.stillAt and t - s.stillAt >= N.RedIron.hold and not s.redHot and f.state == "idle" and armed(f, "RedIron", "Heavy") and FX.fire(f.root.Position, N.RedIron.near) then
			s.redHot = { left = N.RedIron.hits, till = t + N.RedIron.lasts }
			f.char:SetAttribute("RedHot", true)
			FX.say(f, "Your weapon glows. Its next three hits burn.")
		elseif s.redHot and s.redHot.till <= t then
			s.redHot = nil
			f.char:SetAttribute("RedHot", nil)
		end
	end
	if f.hum.SeatPart then s.seated = true elseif s.seated then
		s.seated = nil
		if s.gallopAt and t - s.gallopAt <= 1 then s.saddleAt = t end
	end
	if (s.fight.foes or s.weak) and t >= (s.lookAt or 0) then -- the weak point of who you have fought for a while
		s.lookAt = t + 0.5
		local on = fighting(s) and has(f, "FractureLine")
		s.weak = s.weak or setmetatable({}, { __mode = "k" }) -- true: it shows, false: already struck
		if on then
			for g, since in pairs(s.fight.foes or {}) do
				if s.weak[g] == nil and t - since >= N.FractureLine.after and g.state ~= "dead" and g.state ~= "downed" then
					s.weak[g] = true
					g.char:SetAttribute("WeakPoint", true)
				end
			end
		else
			for g, shows in pairs(s.weak) do
				if shows then
					s.weak[g] = nil
					g.char:SetAttribute("WeakPoint", nil)
				end
			end
		end
	end
	if f.resolve < 1 and has(f, "SecondWind") then
		local third = has(f, "ThirdWind")
		if ready(s, "windAt", N.SecondWind.every - (third and N.SecondWind.sooner or 0)) then
			gain(f, N.SecondWind.stamina)
			if third then f.poise = math.min(FX.maxPoise, f.poise + N.SecondWind.poise) end
		end
	end
	if f.sprinting and f.state == "idle" and t >= (s.shoulderAt or 0) and has(f, "ShoulderFirst") then
		FX.each(function(g: Fighter)
			if t >= (s.shoulderAt or 0) and FX.foe(f, g) and g.state == "stunned" and apart(f, g) <= N.ShoulderFirst.studs then
				local way = flat(g.root.Position - f.root.Position)
				if way.Magnitude < 0.5 or way.Unit:Dot(f.root.CFrame.LookVector) > 0.5 then
					s.shoulderAt = t + N.ShoulderFirst.every
					FX.knockdown(g, way.Magnitude > 0.1 and way.Unit or f.root.CFrame.LookVector, 4)
				end
			end
		end)
	end
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.ProgressionService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: Combat Rating, stats, cards, abilities and job perks of the players on this server: joins the pure rules (ProgressionBuild) to profiles, characters and clients.
-- Dependencies: ReplicatedStorage.Progression (rules), Skills.SkillData (the job curve), CraftService (gold; asked for when needed). SkillService and GameServer call in here.
-- Public API: load, packAccount, init, onPlay, onLost, data, stat, level, award, use, fight, keep, publish, apply, effects, awake, damage, setPush, request, handles, jobChanged, admin.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local R = require(Progression:WaitForChild("ProgressionRules")) :: any
local B = require(Progression:WaitForChild("ProgressionBuild")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local C = R.C
local COOK = require(Progression:WaitForChild("CookConfig")) :: any

type Player_ = Player
type Dict = { [string]: any }

local P = { R = R, B = B }
local api: any = {} -- { current(player), account(player), sync(player), notify(player, text) }
local push: (Player, ...any) -> () = function() end
local random = Random.new()
local function craft(): any return require(ServerScriptService:WaitForChild("CraftService")) end -- asked for late: it needs this module too
local function rng(): number return random:NextNumber() end
local fights: { [Player]: number } = {} -- until when a player counts as fighting an enemy of the world

---------------------------------------------------------------------------
-- Saving (GameServer calls these; the profile is session-locked and saved there)
---------------------------------------------------------------------------
-- after GameServer has read the slots: the player's account, and a build for every character
function P.load(profile: Dict, raw: any)
	local account, moved = B.migrate(raw, D.levelForXp)
	profile.account = account
	for slot, c in pairs(profile.slots) do
		if type(c) == "table" then
			local saved = raw and raw.slots and raw.slots[slot]
			c.build = moved[slot] or B.clean(saved and saved.build)
		end
	end
end
function P.packAccount(profile: Dict): any return profile.account end

function P.init(a: Dict) api = a end
function P.setPush(fn: (Player, ...any) -> ()) push = fn end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------
-- the build, account and character of the slot being played, or nil
function P.data(player: Player): (any, any, any)
	local c = api.current and api.current(player)
	local account = c and api.account(player)
	if not (c and account) then return nil, nil, nil end
	if not c.build then
		c.build = B.new()
	end
	return c.build, account, c
end

local function jobLevels(account: any): { [string]: number }
	local out = {}
	for id, xp in pairs(account.xp) do out[id] = D.levelForXp(id, xp) end
	return out
end
P.jobLevels = jobLevels

function P.stat(player: Player, name: string): number
	local b = P.data(player)
	local id = R.stat(name)
	return b and id and b.stats[id] or 0
end
-- what older scripts call a skill level: never below 1
function P.level(player: Player, name: string): number return math.max(1, P.stat(player, name)) end
function P.rating(player: Player): number
	local b = P.data(player)
	return b and R.ratingForXP(b.xp) or 1
end

local function bonuses(b: any, account: any): { [string]: number }
	return #b.perks > 0 and R.bonuses(B.who(b, jobLevels(account))) or {}
end
-- cached per build: a blow asks for these several times a second. Cleared by publish.
local cache: { [any]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function worked(b: any, account: any): Dict
	local hit = cache[b]
	if not hit then
		local bonus = bonuses(b, account)
		for kind, v in pairs(COOK.bonus(b.meals, os.time())) do bonus[kind] = (bonus[kind] or 0) + v end -- what you ate
		hit = { bonus = bonus, effects = R.effects(b.stats, bonus), awake = R.awake(B.who(b, jobLevels(account))) }
		cache[b] = hit
	end
	return hit
end
function P.effects(player: Player): any
	local b, account = P.data(player)
	return b and worked(b, account).effects or nil
end
-- does this player have the card, and is it awake?
function P.awake(player: Player, id: string): boolean
	local b, account = P.data(player)
	return b ~= nil and #b.perks > 0 and worked(b, account).awake[id] == true
end
-- for the carry limit, which GameServer works out from the character
function P.carry(c: any): (number, number)
	local hit = c and c.build and cache[c.build]
	if not hit then return c and c.build and R.effects(c.build.stats, {}).Carry or 1, 0 end
	return hit.effects.Carry, hit.effects.CarryFlat
end
-- job perks (JobPerkService): chosen for good, shared by all characters
function P.jobPerk(player: Player, name: string): boolean
	local b, account = P.data(player)
	return b ~= nil and B.hasJobPerk(account, name)
end
function P.daily(player: Player, name: string, spend: boolean?): boolean
	local b, account = P.data(player)
	return b ~= nil and B.daily(account, name, os.time(), spend)
end
-- how many of a kind of animal this character has skinned (Know Your Prey counts to ten)
function P.prey(player: Player, kind: string): number
	local b = P.data(player)
	return b and b.prey[kind] or 0
end
function P.skinned(player: Player, kind: string)
	local b = P.data(player)
	if b then b.prey[kind] = math.min(C.Perks.PreyMost, (b.prey[kind] or 0) + 1) end
end
-- what a card keeps for this character: "oldFriend" (a weapon's name), "theft" (used). With a value: write it
local KEEPS = { oldFriend = true, theft = true, flower = true, flowerDay = true, truceDay = true }
function P.keep(player: Player, name: string, value: any): any
	local b = P.data(player)
	if not b or not KEEPS[name] then return nil end
	if value ~= nil then b[name] = value end
	return b[name]
end
function P.damage(player: Player, class: string, magic: number?, pvp: boolean?): number
	local b, account = P.data(player)
	return b and R.damage(b.stats, worked(b, account).bonus, class, magic, pvp) or 1
end
-- percent more XP in a job from cards
function P.jobBonus(player: Player, job: string): number
	local b, account = P.data(player)
	return b and 1 + (worked(b, account).bonus["XP " .. job] or 0) / 100 or 1
end

---------------------------------------------------------------------------
-- Publishing: player attributes (levels) and character attributes (what combat, magic and movement read)
---------------------------------------------------------------------------
function P.apply(player: Player)
	local e, char = P.effects(player), player.Character
	if not (e and char) then return end
	local function set(name: string, v: number)
		v = math.floor(v * 10000 + 0.5) / 10000
		if char:GetAttribute(name) ~= v then char:SetAttribute(name, v) end
	end
	set("SkillRunMul", e.Run)
	set("SkillResolveMul", e.StaminaReturn)
	set("SkillPoiseMul", 1 / (1 + e.Poise / 100))
	set("SkillSpellCost", 1)
	set("SkillSpellEffect", e.SpellEffect)
	set("SkillStunMul", 1 - e.Resist)
	set("SkillManaReturn", e.ManaReturn)
	set("SkillHealMul", e.Healing)
	set("MaxResolve", e.Stamina)
	set("SkillManaSooner", P.awake(player, "ClearMind") and C.Perks.ManaSooner or 0)
	set("WoundCloseMul", P.awake(player, "WalkItOff") and C.Perks.WalkItOff or 1)
	set("CarryGrace", P.awake(player, "TravellersPack") and C.Perks.TravellersPack or 1)
	set("LungsMul", P.awake(player, "DeepLungs") and C.Perks.DeepLungs or 1)
	set("PlatePoise", P.awake(player, "IronMantle") and C.Perks.IronMantle or 0)
	set("BarePoise", P.awake(player, "BareChest") and C.Perks.BareChest or 0)
	char:SetAttribute("SoftFeet", P.awake(player, "SoftFeet") or nil)
	set("ColdMul", P.awake(player, "Weathered") and C.Perks.Weathered or 1)
	local full = char:GetAttribute("MaxMana")
	if full ~= e.Mana then
		local mana = char:GetAttribute("Mana")
		char:SetAttribute("MaxMana", e.Mana)
		if type(mana) == "number" and type(full) == "number" and full > 0 then char:SetAttribute("Mana", math.floor(mana / full * e.Mana + 0.5)) end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and hum.MaxHealth ~= e.Health then
		local share = hum.Health / math.max(1, hum.MaxHealth)
		hum.MaxHealth = e.Health
		hum.Health = math.max(1, share * e.Health)
	end
end

function P.publish(player: Player)
	local b, account, c = P.data(player)
	if not b then return end
	cache[b] = nil
	local function set(name: string, v: any) if player:GetAttribute(name) ~= v then player:SetAttribute(name, v) end end
	for id in pairs(C.Perks.Keyed) do set("Card" .. id, P.awake(player, id) or nil) end -- the cards you use yourself (CardKeyClient)
	set("CombatRating", R.ratingForXP(b.xp))
	for _, id in ipairs(C.Stats.Order) do set(id .. "Level", math.max(1, b.stats[id])) end
	for old, id in pairs(C.Stats.Alias) do set(old .. "Level", math.max(1, b.stats[id])) end
	for i = 1, #C.Abilities.Slots do set("Slot" .. i, b.slots[i] and b.slots[i] ~= "" and b.slots[i] or nil) end -- AbilityClient draws them
	c.attributes = c.attributes or {}
	c.attributes.Vigor = b.stats.Vigor -- carry weight and breath under water read it there
	-- the crafting book lets one bandage or bag be made without materials
	for _, id in ipairs(C.Perks.OnClient) do set("Card" .. id, P.awake(player, id) or nil) end -- cards that move the player's own body
	for name, a in pairs(C.Jobs.OnClient) do set(a[1], P.jobPerk(player, name) and C.Jobs.Sailing[a[2]] or nil) end
	set("NeverEmpty", P.daily(player, "Never Empty") or nil)
	P.apply(player)
end

-- everything the screens draw. Small: ids and numbers, the texts are on the client.
function P.state(player: Player): Dict?
	local b, account = P.data(player)
	if not b then return nil end
	local cr = R.ratingForXP(b.xp)
	return {
		rating = cr, xp = b.xp, from = R.xpForRating(cr), to = R.xpForRating(math.min(cr + 1, C.Rating.Max)),
		free = b.free, stats = b.stats, locks = b.locks, perks = b.perks, hand = b.hand and b.hand.cards or nil, owed = B.owed(b),
		frozen = b.frozen, marked = b.marked, burned = b.burned, burnsLeft = B.burnsLeft(b), picksLeft = B.picksLeft(b),
		abilities = b.abilities, abilityHand = b.abilityHand and b.abilityHand.cards or nil, slots = b.slots,
		jobXP = account.xp, jobPerks = account.perks, echoes = account.echoes,
		respec = B.refundPrice(cr),
	}
end
local function send(player: Player, news: Dict?) push(player, "Progress", P.state(player), news) end

-- hands that are owed are dealt at once and saved, so nobody can leave to be dealt better ones
local function deal(b: any, account: any)
	local jobs = jobLevels(account)
	B.passed(b, jobs)
	B.deal(b, jobs, rng)
	B.dealAbilities(b, jobs, rng)
end

-- a slot starts. The jobs of the account take the place of the old per-character ones, in the tables
-- SkillService (c.skills.xp) and CraftService (c.craft.xp) already work with.
function P.onPlay(player: Player, c: any)
	local b, account = P.data(player)
	if not b then return end
	c.skills = c.skills or { weapons = {} }
	craft().data(player).xp = account.xp
	c.skills.xp = account.xp
	if next(b.passed) == nil then B.passed(b, jobLevels(account), true) end
	deal(b, account)
	P.publish(player)
	send(player)
end

-- the ring has shattered: the character is gone, the jobs stay, a far-travelled one leaves an Echo
function P.onLost(player: Player, c: any)
	local account = api.account(player)
	if account and c.build and B.lose(account, c.build, tostring(c.created or c.name)) then
		api.notify(player, "An Echo stays behind. Your next life learns to fight faster.")
	end
end

---------------------------------------------------------------------------
-- Growing
---------------------------------------------------------------------------
-- trading blows with an enemy of the world: for a while, stamina and mana spent count toward stats
function P.fight(player: Player) fights[player] = os.clock() + C.Use.InFight end
function P.inFight(player: Player): boolean return (fights[player] or 0) > os.clock() end

function P.use(player: Player, name: string, weight: number)
	local b = P.data(player)
	local id = R.stat(name)
	if b and id then B.use(b, id, weight) end
end

-- combat XP. The stats behind it are told apart by P.use, before this.
function P.award(player: Player, amount: number): number
	local b, account = P.data(player)
	if not b or not (amount > 0) then return 0 end
	if P.awake(player, "LightPurse") then amount *= (player:GetAttribute("Gold") or 0) < C.Perks.LightPurse.under and C.Perks.LightPurse.more or C.Perks.LightPurse.less end
	local before: any = table.clone(b.stats)
	local gained = B.gain(b, amount, account)
	if gained > 0 then
		deal(b, account)
		P.publish(player)
		if api.sync then api.sync(player) end -- the carry limit
		local marks = {}
		for _, id in ipairs(C.Stats.Order) do
			for _, at in ipairs(C.Stats.Marks) do
				if before[id] < at and b.stats[id] >= at then table.insert(marks, { id, at }) end
			end
		end
		send(player, { level = R.ratingForXP(b.xp), marks = marks })
	end
	return amount
end

-- a job rose (SkillService, CraftService): its cards may join the deck
function P.jobChanged(player: Player)
	local b, account = P.data(player)
	if not b then return end
	deal(b, account)
	P.publish(player)
	send(player)
end

---------------------------------------------------------------------------
-- What a player may ask for. Everything is checked here; the client only shows.
---------------------------------------------------------------------------
local function idle(player: Player): boolean
	local state = player.Character and player.Character:GetAttribute("CombatState")
	return (state == nil or state == "idle") and not P.inFight(player)
end
local BUSY = "Not while fighting."

local function atShrine(player: Player): boolean
	local shrines = CollectionService:GetTagged(C.Respec.ShrineTag)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if #shrines == 0 then return true end
	if not root then return false end
	for _, s in ipairs(shrines :: { any }) do
		if s:IsA("BasePart") and (s.Position - root.Position).Magnitude <= C.Respec.Range then return true end
	end
	return false
end

local actions: { [string]: (Player, any, any, any, any) -> ...any } = {}
function actions.place(_, b, _, wanted) return B.allocate(b, wanted) end
function actions.lock(_, b, _, how)
	if type(how) ~= "table" then return false end
	return B.lock(b, how[1], how[2])
end
function actions.keep(_, b, _, id) return B.keep(b, id) end
function actions.freeze(_, b, _, id) return B.freeze(b, id) end
function actions.burn(_, b, _, id) return B.burn(b, id) end
function actions.mark(_, b, _, id) return B.mark(b, id) end
function actions.pick(_, b, account, id) return B.pick(b, id, jobLevels(account)) end
function actions.keepAbility(_, b, _, id) return B.keepAbility(b, id) end
function actions.equip(player, b, _, how)
	if type(how) ~= "table" then return false end
	if not idle(player) then
		-- Turn the Page: one spell for another, once in a fight
		local function spell(id: any): boolean return type(id) == "string" and R.Abilities.ById[id] ~= nil and R.Abilities.ById[id].magic == true end
		local slot, id = how[1], how[2]
		if not (type(slot) == "number" and spell(b.slots[slot]) and spell(id) and table.find(b.abilities, id) and not table.find(b.slots, id)) then return false, BUSY end
		local cards = require(ServerScriptService:WaitForChild("CardEffects")) :: any
		local turning = cards.turnPage(player, function()
			if P.data(player) ~= b or not B.equip(b, slot, id) then return end
			P.publish(player)
			send(player)
		end)
		return false, turning and "The page turns." or BUSY
	end
	return B.equip(b, how[1], how[2])
end
function actions.jobPerk(_, _, account, how)
	if type(how) ~= "table" then return false end
	return B.chooseJobPerk(account, jobLevels(account), how[1], how[2], how[3])
end
function actions.respec(player, b, _, id)
	if not idle(player) then return false, BUSY end
	if not atShrine(player) then return false, "Stand at a shrine." end
	if type(id) ~= "string" or (b.stats[id] or 0) <= 0 then return false end
	local price = B.refundPrice(R.ratingForXP(b.xp))
	if not craft().spendGold(player, price) then return false, ("It costs %d gold."):format(price) end
	B.refund(b, id)
	return true
end

function P.handles(action: any): boolean return action == "progress" or action == "group" or action == "gear" or action == "stance" or action == "cook" or (type(action) == "string" and actions[action] ~= nil) end

-- returns ok, message, state
local function groups(): any return require(ServerScriptService:WaitForChild("GroupService")) end -- asked for late: it needs the combat modules
local function gear(): any return require(ServerScriptService:WaitForChild("GearService")) end
local function stances(): any return require(ServerScriptService:WaitForChild("StanceService")) end
function P.request(player: Player, action: string, a: any): (boolean, string?, Dict?)
	if action == "group" then return groups().request(player, a) end
	if action == "gear" then return gear().request(player, a) end
	if action == "stance" then return stances().request(player, a) end
	if action == "cook" then return (require(ServerScriptService:WaitForChild("CookService")) :: any).request(player, a) end
	local b, account = P.data(player)
	if not b then return false, nil, nil end
	if action == "progress" then return true, nil, P.state(player) end
	local ok, msg = actions[action](player, b, account, a)
	if ok then
		deal(b, account)
		P.publish(player)
		if api.sync and (action == "place" or action == "respec" or action == "keep" or action == "pick" or action == "jobPerk") then api.sync(player) end
	end
	return ok, msg, P.state(player)
end

---------------------------------------------------------------------------
-- Admin (F2) and tests: every card, ability, stat and job perk can be set by hand
---------------------------------------------------------------------------
local function toggle(list: { string }, id: string)
	local at = table.find(list, id)
	if at then table.remove(list, at) else table.insert(list, id) end
end
function P.admin(player: Player, op: string, a: any): (boolean, string)
	local b, account, c = P.data(player)
	if not b then return false, "Play a character first." end
	a = type(a) == "table" and a or {}
	if op == "group" then return groups().admin(player, a.how) end
	if op == "gear" then return gear().admin(player, a.how) end
	if op == "tune" then return (require(Progression:WaitForChild("BodyConfig")) :: any).tune(a.id, a.level) end
	if op == "fallen" then return (require(ServerScriptService:WaitForChild("RescueService")) :: any).admin(player) end
	if op == "beast" then return (require(ServerScriptService:WaitForChild("BeastService")) :: any).admin(player) end
	if op == "camp" then return (require(ServerScriptService:WaitForChild("CampService")) :: any).admin(player) end
	if op == "cook" then return (require(ServerScriptService:WaitForChild("CookService")) :: any).admin(player) end
	if op == "body" then return stances().admin(player, a.how) end
	local n = tonumber(a.level)
	local whole = n and n == n and math.floor(n) or nil
	local msg
	if op == "rating" and whole then
		-- a real character of that rating: its points are there to place
		local cr = math.clamp(whole, 1, C.Rating.Max)
		b.xp = R.xpForRating(cr)
		b.free = math.max(0, R.pointsAt(cr) - R.spent(b.stats))
		msg = ("Combat Rating %d, %d points to place."):format(cr, b.free)
	elseif op == "stat" and whole and b.stats[a.id] then
		b.stats[a.id] = math.clamp(whole, 0, C.Stats.Devoted)
		msg = ("%s is %d."):format(a.id, b.stats[a.id])
	elseif op == "points" and whole then
		b.free = math.clamp(whole, 0, 1000)
		msg = ("%d points to place."):format(b.free)
	elseif op == "xp" and whole then
		P.award(player, math.clamp(whole, 1, 1e7))
		msg = ("%d combat XP."):format(whole)
	elseif op == "perk" and R.Perks.ById[a.id] then
		toggle(b.perks, a.id)
		msg = R.Perks.ById[a.id].name .. (table.find(b.perks, a.id) and " is yours." or " is gone.")
	elseif op == "ability" and R.Abilities.ById[a.id] then
		toggle(b.abilities, a.id)
		for i, id in ipairs(b.slots) do if id == a.id then b.slots[i] = "" end end
		msg = R.Abilities.ById[a.id].name .. (table.find(b.abilities, a.id) and " is learned." or " is forgotten.")
	elseif op == "hand" then -- one more hand than the rating gives
		b.hand = nil
		b.hands = R.handsDue(R.ratingForXP(b.xp)) - 1
		msg = "A hand of cards is waiting."
	elseif op == "abilityHand" then
		b.abilityHand = nil
		b.abilityHands = R.abilityHandsDue(R.ratingForXP(b.xp)) - 1
		msg = "A hand of abilities is waiting."
	elseif op == "refill" then
		b.burned, b.picks = {}, 0
		msg = "Burns and picks are back."
	elseif op == "jobPerks" then
		account.perks, account.daily = {}, {}
		msg = "Job perks can be chosen again."
	elseif op == "echoes" and whole then
		account.echoes = math.clamp(whole, 0, C.Rating.Echo.Most)
		msg = ("%d Echoes."):format(account.echoes)
	elseif op == "all" then
		for _, id in ipairs(C.Stats.Order) do b.stats[id] = a.max == true and C.Stats.Cap or 0 end
		b.xp = R.xpForRating(a.max == true and C.Rating.Max or 1)
		b.free = a.max == true and 0 or C.Rating.StartPoints
		msg = a.max == true and "Every stat is 100." or "Every stat is 0."
	elseif op == "reset" then
		c.build = B.new()
		msg = "A new fighter. Jobs are kept."
	else
		return false, "That can't be set."
	end
	b, account = P.data(player)
	deal(b, account)
	P.publish(player)
	if api.sync then api.sync(player) end
	send(player)
	return true, msg
end

Players.PlayerRemoving:Connect(function(p: Player) fights[p] = nil end)

return P
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.AbilityClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: using abilities on this client: keys, pad and touch, the slots on the screen, being moved by an ability, and what a spell does to your eyes, ears and legs. The server decides everything.
-- Dependencies: AbilityService (ReplicatedStorage.AbilityRemote), AbilityFX (drawing), ProgressionKit and ProgressionArt (slot pictures), AbilityDeck, ProgressionConfig; player attributes Slot1 to Slot6 (ProgressionService) and CD_<ability>.
-- Public API: none. Player attribute SupportSlot is read by MagicClient: with an ability in the support slot the old Mend key is that ability's.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer :: Player
local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local Deck = require(Folder:WaitForChild("AbilityDeck")) :: any
local LOW = (require(Folder:WaitForChild("BodyConfig")) :: any).Stance
local Kit = require(Folder:WaitForChild("ProgressionKit")) :: any
local Art = require(Folder:WaitForChild("ProgressionArt")) :: any
local FX = require(Folder:WaitForChild("AbilityFX")) :: any
local remote = ReplicatedStorage:WaitForChild("AbilityRemote") :: RemoteEvent
local UI = Kit.UI
local Col = UI.Color

local A = C.Abilities
local CAST = A.Cast
local SLOTS = #A.Slots
local SUPPORT = 5
local CFG = {
	Tile = 52, TouchTile = 88, Gap = 6, Bottom = 118, TouchBottom = 124, -- pixels at 1080p; the hotbar lies below
	Order = 6, -- above the other bars of the HUD
	Priority = Enum.ContextActionPriority.High.Value - 50, -- the wheel of a ship and open windows come first
	GlideFall = 9, -- studs a second
	WatchRange = 60, WatchEvery = 0.25, -- hiding, and marks over heads
	ForesightRange = 22, ForesightReach = 7,
	WallGap = 1.5,
	SealFrom = 0.35, -- False Seal: seconds of charge before the change (the server asks for 0.3)
	SoftStep = 10, Step = 150, -- Soft Feet: studs at which footsteps are heard, and those of everyone else
	Grey = -0.92,
}

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
type Held = { slot: number, id: string, at: number }
local held: Held? = nil

local function character(): (any, any, any)
	local char = player.Character :: any
	return char, char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
end
local function inSlot(slot: number): any
	local id = player:GetAttribute("Slot" .. slot)
	return type(id) == "string" and Deck.ById[id] or nil
end
local function left(id: string): number
	local at = player:GetAttribute("CD_" .. id)
	return typeof(at) == "number" and at - workspace:GetServerTimeNow() or 0
end
local function free(): boolean
	local char, root, hum = character()
	if not (char and root and hum) or hum.Health <= 0 or hum.Sit or char:GetAttribute("Swim") then return false end
	return player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end
local function aim(): Vector3
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
end

---------------------------------------------------------------------------
-- The slots on the screen
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("AbilityHUD", CFG.Order)
local bar = UI.new("Frame", { Name = "Slots", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Parent = hudRoot })
UI.list(bar, CFG.Gap, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
type Tile = { id: string, button: any, shade: any, count: any, charge: any, picture: any, stroke: any, total: number }
local tiles: { [number]: Tile } = {}

local press: (number) -> boolean
local letGo: (number) -> ()

local function buildTile(slot: number, def: any): Tile
	local touch = UI.isTouch()
	local size = touch and CFG.TouchTile or CFG.Tile
	local b = UI.new("TextButton", {
		Name = def.id, LayoutOrder = slot, Text = "", AutoButtonColor = false, Selectable = false, Active = touch,
		Size = UDim2.fromOffset(size, size), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = bar,
	})
	local stroke = UI.stroke(b, Col.Rule)
	local picture = Kit.picture(Art.ability(def), { Size = UDim2.fromScale(1, 1), Parent = b })
	local shade = UI.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Col.Bg, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 2, Parent = b })
	local charge = UI.new("Frame", { Name = "Charge", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(0, 0.09), BackgroundColor3 = Col.Ink, BorderSizePixel = 0, ZIndex = 3, Parent = b })
	local count = UI.text("Number", "", { TextSize = 22, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4, Parent = b })
	UI.halo(count)
	if not touch then UI.keycap(Kit.abilityKey(slot), { Position = UDim2.fromOffset(-4, -8), Size = UDim2.fromOffset(18, 16), TextSize = 10, ZIndex = 5, Parent = b }) end
	if touch then
		b.InputBegan:Connect(function(input: InputObject) if input.UserInputType == Enum.UserInputType.Touch then press(slot) end end)
		b.InputEnded:Connect(function(input: InputObject) if input.UserInputType == Enum.UserInputType.Touch then letGo(slot) end end)
	end
	return { id = def.id, button = b, shade = shade, count = count, charge = charge, picture = picture, stroke = stroke, total = def.cooldown }
end

local MEND = Deck.ById.Mend
local function build()
	for slot, t in pairs(tiles) do
		t.button:Destroy()
		tiles[slot] = nil
	end
	local touch = UI.isTouch()
	local size, shown = touch and CFG.TouchTile or CFG.Tile, 0
	for slot = 1, SLOTS do
		-- with nothing in the support slot its key still mends, as before (MagicService)
		local def = inSlot(slot) or slot == SUPPORT and MEND or nil
		if def then
			tiles[slot] = buildTile(slot, def)
			shown += 1
		end
	end
	bar.Size = UDim2.fromOffset(shown * (size + CFG.Gap), size)
	bar.Position = UDim2.new(0.5, 0, 1, -(touch and CFG.TouchBottom or CFG.Bottom))
	local support = inSlot(SUPPORT)
	player:SetAttribute("SupportSlot", support and support.id or nil)
end

local function price(def: any): number
	local char = player.Character :: any
	return def.cost * (def.magic and char and char:GetAttribute("SkillSpellCost") or 1)
end
local function put(o: any, name: string, v: any) if o[name] ~= v then o[name] = v end end -- a resting bar writes nothing
local function paint()
	local char = player.Character :: any
	for slot, t in pairs(tiles) do
		local def = Deck.ById[t.id]
		local wait = left(t.id)
		put(t.shade, "Size", UDim2.fromScale(1, wait > 0 and math.clamp(wait / t.total, 0, 1) or 0))
		local words = wait > 0 and (wait >= 1 and tostring(math.ceil(wait)) or ("%.1f"):format(wait)) or ""
		if t.count.Text ~= words then t.count.Text = words end
		local have = char and char:GetAttribute(def.magic and "Mana" or "Resolve")
		local poor = type(have) == "number" and have < price(def)
		local dim = (poor or not C.Abilities.Castable[t.id]) and 0.6 or 0
		if t.picture:IsA("ImageLabel") and t.picture.ImageTransparency ~= dim then t.picture.ImageTransparency = dim end
		local h = held
		local mine = h ~= nil and h.slot == slot and def.magic
		local u = mine and math.clamp((os.clock() - (h :: Held).at) / CAST.Full, 0, 1) or 0
		put(t.charge, "Size", UDim2.fromScale(u, 0.09))
		put(t.stroke, "Color", u >= 1 and Col.Ink or mine and Col.InkSoft or Col.Rule)
	end
end

local function refreshHUD()
	local char = player.Character
	hudGui.Enabled = char ~= nil and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end

---------------------------------------------------------------------------
-- Keys: down = begin (a spell charges while it is held), up = let go
---------------------------------------------------------------------------
function press(slot: number): boolean
	local def = inSlot(slot)
	if not def or not free() then return false end
	local wait = left(def.id)
	local char = player.Character :: any
	-- False Seal: another spell key halfway through a charge changes the spell, the charge goes on
	local h = held
	if h and def.magic and h.slot ~= slot and wait <= 0 and Deck.ById[h.id].magic and player:GetAttribute("CardFalseSeal") and left("FalseSeal") <= 0 and os.clock() - h.at >= CFG.SealFrom then
		remote:FireServer("hold", slot, aim())
		held = { slot = slot, id = def.id, at = h.at }
		return true
	end
	if held then letGo((held :: Held).slot) end
	-- a second press of the same ability may mean something while it runs, so a cooldown does not stop the message
	if wait > 0 and wait < def.cooldown - 15 then return true end
	remote:FireServer("hold", slot, aim())
	if wait <= 0 and char then held = { slot = slot, id = def.id, at = os.clock() } end
	return true
end
function letGo(slot: number)
	local h = held
	if not h or h.slot ~= slot then return end
	held = nil
	remote:FireServer("release", nil, aim())
end

local padHeld: { [number]: boolean } = {}
for slot = 1, SLOTS do
	ContextActionService:BindActionAtPriority("Ability" .. slot, function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			return press(slot) and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
		end
		letGo(slot)
		return Enum.ContextActionResult.Pass
	end, false, CFG.Priority, (Enum.KeyCode :: any)[A.Keys[slot]])
	-- on a pad: the button together with the left trigger; the support slot has a button of its own
	local pad = (Enum.KeyCode :: any)[A.Pads[slot]]
	ContextActionService:BindActionAtPriority("AbilityPad" .. slot, function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			local with = slot == SUPPORT or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2)
			if not with or not press(slot) then return Enum.ContextActionResult.Pass end
			padHeld[slot] = true
			return Enum.ContextActionResult.Sink
		end
		if not padHeld[slot] then return Enum.ContextActionResult.Pass end
		padHeld[slot] = nil
		letGo(slot)
		return Enum.ContextActionResult.Sink
	end, false, CFG.Priority + 5, pad)
end
UserInputService.WindowFocusReleased:Connect(function() if held then letGo((held :: Held).slot) end end)

---------------------------------------------------------------------------
-- Being moved by an ability (your own body moves on your own machine)
---------------------------------------------------------------------------
type Move = { dir: Vector3, dist: number, time: number, t0: number, last: number }
local move: Move? = nil
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.RespectCanCollide = true

local function startMove(d: any)
	local _, root = character()
	if not root or typeof(d.dir) ~= "Vector3" then return end
	local f = Vector3.new(d.dir.X, 0, d.dir.Z)
	if d.dist and d.dist > 0 and f.Magnitude > 0.01 then move = { dir = f.Unit, dist = d.dist, time = math.max(0.05, d.time or 0.3), t0 = os.clock(), last = 0 } end
	if d.up and d.up ~= 0 then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, d.up, v.Z)
	end
end
local function stepMove(root: any)
	local m = move
	if not m then return end
	local u = math.clamp((os.clock() - m.t0) / m.time, 0, 1)
	local e = 1 - (1 - u) * (1 - u)
	local step = (e - m.last) * m.dist
	m.last = e
	rays.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(root.Position, m.dir * (step + CFG.WallGap), rays)
	if hit then
		step = math.min(step, math.max(0, hit.Distance - CFG.WallGap))
		u = 1 -- a wall ends it
	end
	if step > 0 then root.CFrame += m.dir * step end
	if u >= 1 then move = nil end
end

---------------------------------------------------------------------------
-- What lies on you: legs, eyes, ears
---------------------------------------------------------------------------
local grey: ColorCorrectionEffect? = nil
local dulled: { [any]: boolean } = {}
local function colourless(on: boolean)
	if on and not grey then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name, g.Parent = "AbilityColourless", Lighting
		grey = g
		UI.tween(g, UI.Motion.Panel, { Saturation = CFG.Grey })
	elseif not on and grey then
		local g = grey
		grey = nil
		UI.tween(g, UI.Motion.Panel, { Saturation = 0 })
		task.delay(UI.Motion.Panel, function() g:Destroy() end)
	end
	-- names and health bars over other heads go away with the colours
	for _, p in ipairs(Players:GetPlayers()) do
		local hum = p ~= player and p.Character and p.Character:FindFirstChildOfClass("Humanoid") :: any
		if hum and on and not dulled[hum] and hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
			dulled[hum] = hum.DisplayDistanceType
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	if not on then
		for hum, was in pairs(dulled) do hum.DisplayDistanceType = was end
		table.clear(dulled)
	end
end
local deaf = false
local function setDeaf(on: boolean)
	if on == deaf then return end
	deaf = on
	-- the ears are put far away: every sound of the world falls silent, the interface stays
	if on then SoundService:SetListener(Enum.ListenerType.CFrame, CFrame.new(0, 1e6, 0)) else SoundService:SetListener(Enum.ListenerType.Camera) end
end
local function setJump(char: any, hum: any)
	local phase = char:GetAttribute("CombatPhase") or "idle"
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not char:GetAttribute("NoJump") and (phase == "idle" or phase == "dash"))
end

local links: { RBXScriptConnection } = {}
local function watchSelf(char: any)
	for _, l in ipairs(links) do l:Disconnect() end
	table.clear(links)
	held, move = nil, nil
	setDeaf(false)
	colourless(false)
	local hum = char:WaitForChild("Humanoid", 20)
	if not hum then return end
	local function on(name: string, fn: () -> ())
		table.insert(links, char:GetAttributeChangedSignal(name):Connect(fn))
	end
	on("NoJump", function() setJump(char, hum) end)
	on("Deaf", function() setDeaf(char:GetAttribute("Deaf") ~= nil) end)
	on("Colourless", function() colourless(char:GetAttribute("Colourless") ~= nil) end)
	refreshHUD()
end

-- the things that need every physics step, and only while one of them is on
local function stepBody(dt: number)
	local char, root, hum = character()
	if not (root and hum) then move = nil return end
	stepMove(root)
	local gliding, heavy, gazer = char:GetAttribute("Glide"), char:GetAttribute("Heavier"), char:GetAttribute("GazeOf")
	if not (gliding or heavy == 2 or gazer) then return end
	local v = root.AssemblyLinearVelocity
	if gliding and v.Y < -CFG.GlideFall then
		root.AssemblyLinearVelocity = Vector3.new(v.X, -CFG.GlideFall, v.Z)
	elseif heavy == 2 and hum.FloorMaterial == Enum.Material.Air and v.Y < 0 then
		root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y - workspace.Gravity * dt, v.Z)
	end
	if gazer then
		-- you can't turn your back on them
		local who = nil
		for _, p in ipairs(Players:GetPlayers()) do if p.Character and p.Character.Name == gazer then who = p.Character:FindFirstChild("HumanoidRootPart") end end
		if who then
			local to = (who.Position - root.Position) * Vector3.new(1, 0, 1)
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if to.Magnitude > 0.5 and look.Magnitude > 0.01 and look.Unit:Dot(to.Unit) < 0 then
				local side = Vector3.new(-to.Unit.Z, 0, to.Unit.X)
				if side:Dot(look) < 0 then side = -side end
				root.CFrame = CFrame.lookAt(root.Position, root.Position + side)
			end
		end
	end
end
RunService.Heartbeat:Connect(stepBody)

---------------------------------------------------------------------------
-- What lies on others: hidden ones, marks over heads
---------------------------------------------------------------------------
local hidden: { [any]: { [any]: number } } = {}
local function setHidden(char: any, on: number?)
	local parts = hidden[char]
	if on and not parts then
		parts = {}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") then
				parts[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = on
			end
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and on >= 1 then
			parts[hum] = hum.NameDisplayDistance
			hum.NameDisplayDistance = 0
		end
		hidden[char] = parts
	elseif not on and parts then
		for d, was in pairs(parts) do
			if d.Parent then if d:IsA("Humanoid") then d.NameDisplayDistance = was else d.LocalTransparencyModifier = was end end
		end
		hidden[char] = nil
	end
end
local watched: { [any]: () -> () } = {}
local softened: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function look()
	local cam = workspace.CurrentCamera
	local mine, root = character()
	if not cam then return end
	local eye = root and root.Position or cam.CFrame.Position
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character :: any
		local r = char and char:FindFirstChild("HumanoidRootPart")
		if r then
			local far = (r.Position - eye).Magnitude
			local close = far <= CFG.WatchRange
			if close and not watched[char] then watched[char] = FX.watch(char) elseif not close and watched[char] then
				watched[char]()
				watched[char] = nil
			end
			local veil = char:GetAttribute("Veil")
			local apart = char:GetAttribute("Apart")
			local gone = apart or veil and char ~= mine and far > veil
			setHidden(char, gone and 1 or nil)
			local low = char:GetAttribute("SoftFeet") or char:GetAttribute("Stance") == "crouch"
			if char ~= mine and (low or softened[char]) then
				local steps = r:FindFirstChild("Running")
				local soft = low and not char:GetAttribute("Sprinting")
				softened[char] = low and true or nil
				if steps and steps:IsA("Sound") then steps.RollOffMaxDistance = if not soft then CFG.Step elseif char:GetAttribute("SoftFeet") then CFG.SoftStep elseif char:GetAttribute("Loud") then LOW.Plate.step else LOW.Crouch.step end
			end
		end
	end
	for char, stop in pairs(watched) do
		if not char.Parent then
			stop()
			watched[char] = nil
		end
	end
	for char in pairs(hidden) do if not char.Parent then hidden[char] = nil end end
end
task.spawn(function()
	while true do
		task.wait(CFG.WatchEvery)
		look()
	end
end)

---------------------------------------------------------------------------
-- From the server
---------------------------------------------------------------------------
local SHOW: { [string]: (any) -> () } = {
	Charge = FX.charge, Sign = FX.sign, Land = FX.land, Zone = FX.zone, Quake = FX.quake, Crawl = FX.crawl, Spark = FX.spark, Blink = FX.blink, Parried = FX.parried, Tether = FX.tether, Smoke = FX.smoke, Unzone = FX.unzone,
	Decoy = function(d)
		d.faded = player:GetAttribute("CardLookTwice") == true and d.char ~= player.Character
		FX.decoy(d)
	end,
	Mended = function(d) FX.spark({ target = d.target, id = "Mend" }) end,
	Move = startMove,
	Drop = function(d)
		FX.drop(d)
		if d.char == player.Character then held = nil end
	end,
	Cooldown = function(d)
		for slot, t in pairs(tiles) do if t.id == d.id then t.total = math.max(0.1, d.time) end end
		if held and held.id == d.id and d.time > 0 then held = nil end
	end,
}
remote.OnClientEvent:Connect(function(kind: string, d: any)
	local fn = SHOW[kind]
	if fn and type(d) == "table" then fn(d) end
end)

-- "Where It Will Be": a line under every swing near you
local combat = ReplicatedStorage:WaitForChild("CombatRemote", 60) :: RemoteEvent?
if combat then
	combat.OnClientEvent:Connect(function(kind: string, char: any, _: any, _: any, _: any, windup: any)
		if kind ~= "Swing" or type(windup) ~= "number" or typeof(char) ~= "Instance" then return end
		local mine, root = character()
		if not root or char == mine or not mine:GetAttribute("Foresight") then return end
		local r = char:FindFirstChild("HumanoidRootPart") :: any
		if r and (r.Position - root.Position).Magnitude <= CFG.ForesightRange then FX.line(char, CFG.ForesightReach, windup) end
	end)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
for slot = 1, SLOTS do player:GetAttributeChangedSignal("Slot" .. slot):Connect(build) end
player:GetAttributeChangedSignal("CharacterName"):Connect(refreshHUD)
UI.OverlayChanged:Connect(function()
	refreshHUD()
	if held and not free() then letGo((held :: Held).slot) end
end)
UI.InputModeChanged:Connect(build)
player.CharacterAdded:Connect(watchSelf)
if player.Character then task.spawn(watchSelf, player.Character) end
build()
refreshHUD()
RunService.RenderStepped:Connect(function() if hudGui.Enabled then paint() end end)
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.PerkDeck', class = 'ModuleScript', source = [=[
-- Purpose: every perk card: what it asks for, what it does, its small stat bonus.
-- Dependencies: none. GENERATED by roblox/progression/gen_data.py from the approved design files: change those, not this.
-- Public API: PerkDeck.List, PerkDeck.ById -> { id, name, group, rarity, asks, effect, bonusText, bonus }.

local ROWS = {
	{"ToughStart","Tough Start","Anyone","Common",{{"CR",1}},"After a respawn, you take 15% less damage for 60 seconds, until you attack someone.","+4 health",{{"Health",4}}},
	{"BackOnYourFeet","Back on Your Feet","Anyone","Common",{{"CR",1}},"When you are knocked down, press attack to get up with a kick. It deals 5 damage and pushes the attacker back 6 studs.","+6 poise",{{"Poise",6}}},
	{"FieldDressing","Field Dressing","Anyone","Common",{{"CR",1}},"Bandages take 25% less time to apply, to yourself and to others.","+8% healing received",{{"Healing",8}}},
	{"TravellersPack","Traveller's Pack","Anyone","Common",{{"CR",1}},"You move at full speed until you carry 10% more than your limit.","+10 carry weight",{{"Carry",10}}},
	{"SteadyHands","Steady Hands","Anyone","Common",{{"CR",1}},"Being hit while you mine, pick or skin no longer interrupts the work, once every 30 seconds.","+10 stamina",{{"Stamina",10}}},
	{"LoyalHorse","Loyal Horse","Anyone","Common",{{"CR",10}},"Your horse takes 25% less damage, and when it goes down it rests only half as long.","+8 stamina",{{"Stamina",8}}},
	{"Finisher","Finisher","Anyone","Common",{{"CR",10}},"Killing an enemy returns 25 stamina.","+6 stamina",{{"Stamina",6}}},
	{"BeneathYou","Beneath You","Anyone","Common",{{"CR",10}},"If a player 40 or more CR above you kills you, no items drop from your bag. Gold still drops.","+3 health",{{"Health",3}}},
	{"Grudge","Grudge","Anyone","Common",{{"CR",20}},"Whoever wounds one of your limbs takes 6% more damage from you until the fight ends.","+3 health",{{"Health",3}}},
	{"NeverAlone","Never Alone","Anyone","Common",{{"CR",20}},"While a group member is within 25 studs, you both regain poise 15% faster.","+6 poise",{{"Poise",6}}},
	{"BadCompany","Bad Company","Anyone","Common",{{"CR",40}},"When a group member falls, their killer is visible to your group through walls for 8 seconds.","+3 health",{{"Health",3}}},
	{"LastCrack","Last Crack","Anyone","Common",{{"CR",40}},"With four or more ring cracks, you deal 5% more damage.","+6 stamina",{{"Stamina",6}}},
	{"QuickHands","Quick Hands","Light weapons","Common",{{"Light",10}},"After a dodge, your next light attack within 1 second reaches 1.5 studs further.","+3% light weapon damage",{{"Light",3}}},
	{"KnuckleTap","Knuckle Tap","Light weapons","Common",{{"Light",10}},"The last light hit of a chain costs the target 6 stamina. Works on the same target every 4 seconds.","+8 stamina",{{"Stamina",8}}},
	{"PaperCuts","Paper Cuts","Light weapons","Common",{{"Light",25}},"Land every hit of a light chain and its last hit has a 25% chance to wound instead of 15%.","+3% light weapon damage",{{"Light",3}}},
	{"Hamstring","Hamstring","Light weapons","Common",{{"Light",25}},"A light hit on a sprinting enemy stops their sprint for 2 seconds.","+6 stamina",{{"Stamina",6}}},
	{"DrawnIsStruck","Drawn Is Struck","Light weapons","Common",{{"Light",25}},"Attack within 1 second of drawing your weapon and that hit deals 15% more damage.","+4% light weapon damage",{{"Light",4}}},
	{"ComeBackHere","Come Back Here","Light weapons","Common",{{"Light",50}},"Throw your light weapon for 8 damage, up to 40 studs. Pick it up within 10 seconds and the throw costs no stamina.","+6 stamina",{{"Stamina",6}}},
	{"BleedingEdge","Bleeding Edge","Light weapons","Common",{{"Light",50}},"The last hit of a full light chain causes bleeding: 6 damage over 6 seconds. It does not stack.","+2% light weapon damage",{{"Light",2}}},
	{"CloseQuarters","Close Quarters","Light weapons","Common",{{"Light",50}},"Within 4 studs of your target, you take 8% less damage from medium and heavy weapons.","+3 health",{{"Health",3}}},
	{"OffBalance","Off Balance","Light weapons","Rare",{{"Light",75}},"When you dodge an attack at the last moment, the attacker loses 20 poise.","+6 stamina",{{"Stamina",6}}},
	{"SevenSmallWounds","Seven Small Wounds","Light weapons","Rare",{{"Light",75}},"Land seven light hits on one enemy without being hit, and the seventh deals double damage.","+3% light weapon damage",{{"Light",3}}},
	{"HeldBack","Held Back","Light weapons","Common",{{"Light",25}},"Don't attack for 4 seconds during a fight, and your next light attack deals 40% more damage.","+2% light weapon damage",{{"Light",2}}},
	{"WrongBeat","Wrong Beat","Light weapons","Common",{{"Light",50}},"With a light weapon, hold the button in the pause of your chain to delay the next hit by up to 0.25 seconds. Once per chain, for 5 stamina.","+1% light weapon damage",{{"Light",1}}},
	{"PocketFullOfKnives","Pocket Full of Knives","Light weapons","Common",{{"Light",50}},"You carry three throwing knives. Each deals 4 damage at up to 30 studs. Resting for 5 seconds outside a fight refills them.","+2% light weapon damage",{{"Light",2}}},
	{"QuickerStill","Quicker Still","Light weapons","Rare",{{"after QuickHands",0},{"Light",75}},"You can feint the attack from Quick Hands, and that feint costs no stamina.","+6 stamina",{{"Stamina",6}}},
	{"NowhereToRun","Nowhere to Run","Light weapons","Rare",{{"after Hamstring",0},{"Light",75}},"Finish a chain on the same enemy within 5 seconds of a Hamstring and they can't dodge for 1 second. 12 second cooldown.","+2% light weapon damage",{{"Light",2}}},
	{"TheMeasure","The Measure","Medium weapons","Common",{{"Medium",10}},"Hits with the last quarter of your blade deal 6% more damage.","+4% medium weapon damage",{{"Medium",4}}},
	{"WideBerth","Wide Berth","Medium weapons","Common",{{"Medium",10}},"The last hit of your chain also pushes back every other enemy within 6 studs of you.","+8 poise",{{"Poise",8}}},
	{"HalfSword","Half-Sword","Medium weapons","Common",{{"Medium",25}},"Your heavy attacks ignore 20% of the target's armour, but deal 25% less poise damage.","+3 health",{{"Health",3}}},
	{"ChangeOfMind","Change of Mind","Medium weapons","Common",{{"Medium",25}},"The first feint in each chain costs no stamina.","+6 stamina",{{"Stamina",6}}},
	{"SteelRhythm","Steel Rhythm","Medium weapons","Common",{{"Medium",25}},"Each parry gives you 4% more damage for 5 seconds, up to 3 times.","+3% medium weapon damage",{{"Medium",3}}},
	{"TheBind","The Bind","Medium weapons","Common",{{"Medium",50}},"If your attack and an enemy's attack hit each other at the same time, only theirs is stopped.","+4 poise",{{"Poise",4}}},
	{"SameAgain","Same Again","Medium weapons","Common",{{"Medium",50}},"For 10 seconds after a move hits you, your parry window against that same move is 2 frames longer.","+6 stamina",{{"Stamina",6}}},
	{"Riposte","Riposte","Medium weapons","Common",{{"Medium",50}},"Your first hit within 1 second after a parry deals 12% more damage.","+2% medium weapon damage",{{"Medium",2}}},
	{"PommelStrike","Pommel Strike","Medium weapons","Rare",{{"Medium",75}},"Press block during the pause in your chain to strike with the hilt. It deals 4 damage and interrupts a spell. 6 second cooldown.","+8 poise",{{"Poise",8}}},
	{"LastWord","Last Word","Medium weapons","Rare",{{"Medium",75}},"Hold the button to delay the final hit of a chain by up to 0.25 seconds. A delayed hit deals 20% more poise damage.","+4% medium weapon damage",{{"Medium",4}}},
	{"ThreeGoodCuts","Three Good Cuts","Medium weapons","Common",{{"Medium",25}},"Hit an enemy with a light attack, a heavy attack and an ability within 10 seconds and they lose 15 poise.","+3% medium weapon damage",{{"Medium",3}}},
	{"ChangeOfStance","Change of Stance","Medium weapons","Common",{{"Medium",50}},"Hold block and press heavy to switch stance. Open: you deal and take 8% more damage. Closed: you deal and take 8% less. 5 second cooldown.","+1% medium weapon damage",{{"Medium",1}}},
	{"OldAcquaintance","Old Acquaintance","Medium weapons","Rare",{{"after SameAgain",0},{"Medium",75}},"Parry the move that Same Again is watching for, and the attacker loses 15 stamina.","+6 stamina",{{"Stamina",6}}},
	{"AnswerInKind","Answer in Kind","Medium weapons","Rare",{{"after Riposte",0},{"Medium",75}},"Your Riposte hit also gives you back 5 health. 8 second cooldown.","+3 health",{{"Health",3}}},
	{"FollowTheWeight","Follow the Weight","Heavy weapons","Common",{{"Heavy",10}},"When a heavy attack misses, you get 10 stamina back.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"LeanOnIt","Lean on It","Heavy weapons","Common",{{"Heavy",10}},"Stand still for 1 second with a heavy weapon drawn and stamina returns 20% faster until you move.","+4 health",{{"Health",4}}},
	{"LetItFall","Let It Fall","Heavy weapons","Common",{{"Heavy",25}},"A heavy attack made while falling hits everyone within 7 studs of where you land for half its damage.","+6 poise",{{"Poise",6}}},
	{"DoorBreaker","Door Breaker","Heavy weapons","Common",{{"Heavy",25}},"One heavy attack breaks wooden doors, barricades and barrels. Two break a weak stone wall.","+4% heavy weapon damage",{{"Heavy",4}}},
	{"WindUp","Wind-Up","Heavy weapons","Common",{{"Heavy",25}},"You walk at full speed while charging a heavy attack.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"DragTheIron","Drag the Iron","Heavy weapons","Common",{{"Heavy",50}},"After sprinting for 2 seconds, your next heavy attack knocks the target into the air.","+4 stamina",{{"Stamina",4}}},
	{"BellRinger","Bell Ringer","Heavy weapons","Common",{{"Heavy",50}},"A fully charged heavy hit leaves the target almost deaf for 5 seconds and slows their stamina return by 20%.","+6 poise",{{"Poise",6}}},
	{"TreeFeller","Tree Feller","Heavy weapons","Common",{{"Heavy",50}},"Two heavy hits on the same target within 10 seconds bring them to one knee for 1 second. Works once per target every 30 seconds.","+2 health",{{"Health",2}}},
	{"Momentum","Momentum","Heavy weapons","Rare",{{"Heavy",75}},"Killing an enemy with a charged attack fully charges your next one for 6 seconds.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"Shieldbreaker","Shieldbreaker","Heavy weapons","Rare",{{"Heavy",75}},"Your heavy attacks deal 25% more poise damage to anyone who is blocking.","+6 poise",{{"Poise",6}}},
	{"DustCloud","Dust Cloud","Heavy weapons","Common",{{"Heavy",25}},"A heavy attack that misses throws up dust. It darkens the sight of enemy players within 5 studs for 1 second. 15 second cooldown.","+3 health",{{"Health",3}}},
	{"Aftershock","Aftershock","Heavy weapons","Rare",{{"after LetItFall",0},{"Heavy",75}},"Where you land, the ground stays broken for 4 seconds and slows enemies by 20%.","+6 poise",{{"Poise",6}}},
	{"PastTheLimit","Past the Limit","Heavy weapons","Rare",{{"after WindUp",0},{"Heavy",75}},"Hold a full charge for 1 more second and the attack deals 25% more damage. Holding it costs you 10 poise.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"LetThemFlinch","Let Them Flinch","Heavy weapons","Common",{{"Heavy",50}},"While you charge a heavy attack, an enemy within 10 studs who dodges or raises their guard too early makes it deal 20% more damage.","+1% heavy weapon damage",{{"Heavy",1}}},
	{"SplitTheShield","Split the Shield","Heavy weapons","Rare",{{"after Shieldbreaker",0},{"Heavy",100}},"An enemy whose guard you break can't block again for 1.5 seconds longer.","+2% heavy weapon damage",{{"Heavy",2}}},
	{"HeldBreath","Held Breath","Ranged weapons","Common",{{"Ranged",10}},"Stand still for 1 second while aiming and your sway drops by 80%.","+4% ranged damage",{{"Ranged",4}}},
	{"SecondQuiver","Second Quiver","Ranged weapons","Common",{{"Ranged",10}},"You can pick up 60% of the arrows you shoot.","+8 carry weight",{{"Carry",8}}},
	{"WhereItFalls","Where It Falls","Ranged weapons","Common",{{"Ranged",25}},"While you crouch and aim, a faint line shows where your shot will land.","+4% ranged damage",{{"Ranged",4}}},
	{"CutTheRope","Cut the Rope","Ranged weapons","Common",{{"Ranged",25}},"Your shots cut ropes, lamp chains and snares, for you and against you.","+8 stamina",{{"Stamina",8}}},
	{"Backpedal","Backpedal","Ranged weapons","Common",{{"Ranged",25}},"You walk backwards at full speed while aiming.","+6 stamina",{{"Stamina",6}}},
	{"Pinned","Pinned","Ranged weapons","Common",{{"Ranged",50}},"A shot that hits an enemy within 3 studs of a wall holds them in place for 0.8 seconds. 15 second cooldown.","+2% ranged damage",{{"Ranged",2}}},
	{"LimbShot","Limb Shot","Ranged weapons","Common",{{"Ranged",50}},"Your critical shots have a 55% chance to wound instead of 40%.","+3% ranged damage",{{"Ranged",3}}},
	{"BackwardsInTheSaddle","Backwards in the Saddle","Ranged weapons","Common",{{"Ranged",50}},"You can aim in every direction while riding, and your horse does not slow down.","+6 stamina",{{"Stamina",6}}},
	{"AtTheFlash","At the Flash","Ranged weapons","Rare",{{"Ranged",75}},"A shot that hits someone while they cast interrupts the spell and burns 15 of their mana.","+3 health",{{"Health",3}}},
	{"TwoOnTheString","Two on the String","Ranged weapons","Rare",{{"Ranged",75}},"Shoot two arrows at once, each for 60% damage. 10 second cooldown.","+3% ranged damage",{{"Ranged",3}}},
	{"HighArc","High Arc","Ranged weapons","Common",{{"Ranged",25}},"Aim upwards to drop an arrow behind a raised guard. It can't be blocked, but deals 35% less damage.","+2% ranged damage",{{"Ranged",2}}},
	{"BrokenShaft","Broken Shaft","Ranged weapons","Common",{{"Ranged",50}},"Your arrows stay in the target for 10 seconds. The next melee hit on them, by anyone, deals 4 extra damage.","+2% ranged damage",{{"Ranged",2}}},
	{"WalkAndWait","Walk and Wait","Ranged weapons","Rare",{{"after HeldBreath",0},{"Ranged",50}},"You can walk with a drawn bow for up to 10 seconds without using stamina.","+6 stamina",{{"Stamina",6}}},
	{"MarkedQuarry","Marked Quarry","Ranged weapons","Rare",{{"after LimbShot",0},{"Ranged",75}},"Shoot the same enemy twice within 8 seconds and you see them through walls for 10 seconds.","+3% ranged damage",{{"Ranged",3}}},
	{"WarmHands","Warm Hands","Attunement","Common",{{"Attunement",10}},"You light a campfire with your bare hands, without coal.","+20 mana",{{"Mana",20}}},
	{"SteadyLight","Steady Light","Attunement","Common",{{"Attunement",10}},"Mend heals a second friend within 10 studs for 40% of its value.","+6% healing received",{{"Healing",6}}},
	{"Kindling","Kindling","Attunement","Common",{{"Attunement",25}},"Your fire deals 25% more burning damage to an enemy who is sprinting.","+3% spell damage",{{"Spell",3}}},
	{"LeaveItHanging","Leave It Hanging","Attunement","Common",{{"Attunement",25}},"You can place a storm strike in the air for 6 seconds. It hits the first enemy to walk under it.","+12 mana",{{"Mana",12}}},
	{"Undertow","Undertow","Attunement","Common",{{"Attunement",25}},"Your sea spells pull targets 6 studs towards you instead of pushing them away.","+3% spell damage",{{"Spell",3}}},
	{"UnfinishedSign","Unfinished Sign","Attunement","Common",{{"Attunement",25}},"After a quick cast, your next fully charged spell within 4 seconds costs 30% less.","+6% mana return",{{"ManaReturn",6}}},
	{"RedThread","Red Thread","Attunement","Common",{{"Attunement",50}},"An enemy hit by your blood magic leaves glowing footprints that you can see for 15 seconds.","+3 health",{{"Health",3}}},
	{"GlassShield","Glass Shield","Attunement","Common",{{"Attunement",50}},"When your Aegis breaks, it deals 10 damage to everyone within 8 studs.","+4 poise",{{"Poise",4}}},
	{"SecondSignature","Second Signature","Attunement","Rare",{{"Attunement",75}},"Cast the same spell twice in a row and the second cast is 15% stronger.","+3% spell damage",{{"Spell",3}}},
	{"FireWithFire","Fire With Fire","Attunement","Rare",{{"Attunement",75}},"If your spell meets an enemy spell of the same school, both vanish and you regain what yours cost.","+12 mana",{{"Mana",12}}},
	{"BorrowTheRain","Borrow the Rain","Attunement","Common",{{"Attunement",50}},"In rain, your sea and storm spells cost 15% less.","+6% mana return",{{"ManaReturn",6}}},
	{"RingOfSigns","Ring of Signs","Attunement","Common",{{"Attunement",50}},"Every spell that hits adds a sign around you, up to five. Your next charged spell uses them all and gains 4% power for each. Being staggered breaks them.","+8 mana",{{"Mana",8}}},
	{"SpreadingFire","Spreading Fire","Attunement","Rare",{{"after Kindling",0},{"Attunement",75}},"When a burning enemy falls, the fire jumps to the nearest enemy within 10 studs.","+3% spell damage",{{"Spell",3}}},
	{"StruckTwice","Struck Twice","Attunement","Rare",{{"after LeaveItHanging",0},{"Attunement",75}},"Your hanging storm strike also hits a second enemy within 10 studs for half its damage.","+3% spell damage",{{"Spell",3}}},
	{"OffYourFeet","Off Your Feet","Attunement","Rare",{{"after Undertow",0},{"Attunement",75}},"Enemies pulled by your sea spells can't jump or dodge for 0.5 seconds.","+8 mana",{{"Mana",8}}},
	{"FollowTheRed","Follow the Red","Attunement","Rare",{{"after RedThread",0},{"Attunement",75}},"You run 10% faster while you follow the footprints of Red Thread.","+8% mana return",{{"ManaReturn",8}}},
	{"CleanLight","Clean Light","Attunement","Rare",{{"after SteadyLight",0},{"Attunement",75}},"Your Mend also stops bleeding, burning and poison on everyone it heals.","+6% healing received",{{"Healing",6}}},
	{"BroadBack","Broad Back","Strength","Common",{{"Strength",10}},"Carrying a fallen friend no longer slows you.","+6 carry weight, +2 health",{{"Carry",6},{"Health",2}}},
	{"Grip","Grip","Strength","Common",{{"Strength",10}},"Blocking a heavy attack costs you 15% less poise.","+6 poise",{{"Poise",6}}},
	{"BeltGrab","Belt Grab","Strength","Common",{{"Strength",25}},"Press block as an enemy dodges past you to stop their dodge. 20 second cooldown.","+3 health",{{"Health",3}}},
	{"UpYouGo","Up You Go","Strength","Common",{{"Strength",25}},"Throw a friend up onto a ledge up to 14 studs high.","+8 stamina",{{"Stamina",8}}},
	{"ClimbersArms","Climber's Arms","Strength","Common",{{"Strength",25}},"Climbing costs 30% less stamina.","+8 carry weight",{{"Carry",8}}},
	{"ShoulderFirst","Shoulder First","Strength","Common",{{"Strength",50}},"Sprint into a staggered enemy to knock them down. 12 second cooldown.","+4 poise",{{"Poise",4}}},
	{"WhateverIsNearest","Whatever Is Nearest","Strength","Common",{{"Strength",50}},"Pick up stools, barrels and stones and throw them for 10 damage and 15 poise damage.","+3 health",{{"Health",3}}},
	{"TearFree","Tear Free","Strength","Common",{{"Strength",50}},"Once per fight, break out of a grab at once and deal 10 damage to whoever held you.","+2 health",{{"Health",2}}},
	{"HeavyHitter","Heavy Hitter","Strength","Rare",{{"Strength",75}},"Your last hit in any chain deals 20% more poise damage.","+3 health",{{"Health",3}}},
	{"CrushingWeight","Crushing Weight","Strength","Rare",{{"Strength",75}},"Hitting a knocked-down enemy deals 15% more damage.","+6 poise",{{"Poise",6}}},
	{"TwoOnTheHandle","Two on the Handle","Strength","Common",{{"Strength",25}},"Help a friend carry a great block of ore, a trophy or a log, and you both walk at full speed.","+6 carry weight",{{"Carry",6}}},
	{"LivingShield","Living Shield","Strength","Common",{{"Strength",50}},"Grab a staggered enemy and hold them for 1.5 seconds. Arrows and spells hit them instead of you. 25 second cooldown.","+1 health",{{"Health",1}}},
	{"WaitForIt","Wait for It","Strength","Rare",{{"Strength",50},{"Dexterity",25}},"With bare hands, hold the button to delay a Haymaker or the last punch of a chain by up to 0.25 seconds. Costs 5 stamina.","+6 stamina",{{"Stamina",6}}},
	{"SendThemBack","Send Them Back","Strength","Rare",{{"after BeltGrab",0},{"Strength",75}},"An enemy you stop with Belt Grab is thrown 10 studs and takes 10 damage.","+6 poise",{{"Poise",6}}},
	{"ThroughTheWall","Through the Wall","Strength","Rare",{{"after ShoulderFirst",0},{"Strength",75}},"Your shoulder charge breaks wooden walls. Enemies you push into stone take 8 extra damage.","+3 health",{{"Health",3}}},
	{"SecondHandhold","Second Handhold","Dexterity","Common",{{"Dexterity",10}},"If you miss a ledge by less than 2 studs, you grab it anyway.","+8 stamina",{{"Stamina",8}}},
	{"SoftFeet","Soft Feet","Dexterity","Common",{{"Dexterity",10}},"Your footsteps can't be heard beyond 10 studs while you walk or crouch, and you leave no tracks.","+8% stamina return",{{"StaminaReturn",8}}},
	{"TurnInTheAir","Turn in the Air","Dexterity","Common",{{"Dexterity",25}},"You can change direction once during each jump.","+6 stamina",{{"Stamina",6}}},
	{"BeamWalker","Beam Walker","Dexterity","Common",{{"Dexterity",25}},"You run at full speed on ropes, beams and rails, and can't be pushed off them by wind.","+6 stamina, +2 health",{{"Stamina",6},{"Health",2}}},
	{"TuckAndRoll","Tuck and Roll","Dexterity","Common",{{"Dexterity",25}},"Rolling as you land removes all fall damage from up to 60 studs.","+4 health",{{"Health",4}}},
	{"OffTheWall","Off the Wall","Dexterity","Common",{{"Dexterity",50}},"An attack made straight out of a wall run deals 15% more damage.","+6 stamina",{{"Stamina",6}}},
	{"EmptySaddle","Empty Saddle","Dexterity","Common",{{"Dexterity",50}},"Jump off a galloping horse straight into an attack that deals 15 poise damage in a 5 stud circle.","+3 health",{{"Health",3}}},
	{"SlipAway","Slip Away","Dexterity","Common",{{"Dexterity",50}},"Dodge out of an enemy's sight behind a tree, a wall or another fighter and you get 10 stamina back. 4 second cooldown.","+4% stamina return",{{"StaminaReturn",4}}},
	{"HookAndBlade","Hook and Blade","Dexterity","Rare",{{"Dexterity",75}},"Your grappling hook can catch an enemy up to 30 studs away and pulls you to them. 20 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"Untouched","Untouched","Dexterity","Rare",{{"Dexterity",75}},"While you are at full health, your dodges cost 25% less stamina.","+3 health",{{"Health",3}}},
	{"KeepTheSpeed","Keep the Speed","Dexterity","Common",{{"Dexterity",25}},"After a pole swing or a slide, you keep your speed for 3 more seconds.","+8 stamina",{{"Stamina",8}}},
	{"FreeStep","Free Step","Dexterity","Common",{{"Dexterity",50}},"The first dodge within 1 second after you land a hit costs no stamina. 6 second cooldown.","+4 stamina",{{"Stamina",4}}},
	{"TwiceInTheAir","Twice in the Air","Dexterity","Rare",{{"after TurnInTheAir",0},{"Dexterity",75}},"You can dash a second time in one jump.","+6 stamina",{{"Stamina",6}}},
	{"Gone","Gone","Dexterity","Rare",{{"after SlipAway",0},{"Dexterity",100}},"When Slip Away works, you are also invisible for 1.5 seconds. 30 second cooldown.","+4% stamina return",{{"StaminaReturn",4}}},
	{"Rooted","Rooted","Endurance","Common",{{"Endurance",10}},"You are pushed back 30% less while blocking.","+6 poise",{{"Poise",6}}},
	{"ShortRest","Short Rest","Endurance","Common",{{"Endurance",10}},"Sitting still outside a fight restores health and stamina twice as fast.","+8 stamina",{{"Stamina",8}}},
	{"LongRoad","Long Road","Endurance","Common",{{"Endurance",25}},"Sprinting outside a fight costs half the stamina.","+10 stamina",{{"Stamina",10}}},
	{"Weathered","Weathered","Endurance","Common",{{"Endurance",25}},"Cold, ash and marsh mist take twice as long to harm you.","+4 health",{{"Health",4}}},
	{"ThreeStepsBack","Three Steps Back","Endurance","Common",{{"Endurance",25}},"Each hit you block while walking backwards gives you 4 stamina.","+6% stamina return",{{"StaminaReturn",6}}},
	{"ArrowHabit","Arrow Habit","Endurance","Common",{{"Endurance",50}},"You can block arrows and thrown weapons from the front while sprinting. Each one costs 5 stamina.","+6 poise",{{"Poise",6}}},
	{"SecondWind","Second Wind","Endurance","Common",{{"Endurance",50}},"When your stamina reaches 0, you regain 30. 45 second cooldown.","+4% stamina return",{{"StaminaReturn",4}}},
	{"QuickRecovery","Quick Recovery","Endurance","Common",{{"Endurance",50}},"You recover from stagger 15% faster, except when you were parried.","+4 poise",{{"Poise",4}}},
	{"EmptyLungs","Empty Lungs","Endurance","Rare",{{"Endurance",75}},"With no stamina left, you can still dodge at a cost of 8 health.","+4 health",{{"Health",4}}},
	{"NotYet","Not Yet","Endurance","Rare",{{"Endurance",75}},"The first time your guard breaks in a fight, you keep half your poise and are not staggered.","+4 stamina",{{"Stamina",4}}},
	{"SmallAppetite","Small Appetite","Endurance","Common",{{"Endurance",25}},"Meals last 50% longer for you.","+8 stamina",{{"Stamina",8}}},
	{"Braced","Braced","Endurance","Common",{{"Endurance",50}},"Crouch while blocking, and a horse, a boar or a sprinting enemy that runs into you is knocked down. 15 second cooldown.","+4 poise",{{"Poise",4}}},
	{"MovingWall","Moving Wall","Endurance","Rare",{{"after Rooted",0},{"Endurance",75}},"You walk at full speed while blocking.","+6 poise",{{"Poise",6}}},
	{"ThirdWind","Third Wind","Endurance","Rare",{{"after SecondWind",0},{"Endurance",100}},"Second Wind also gives you 30 poise, and its cooldown is 15 seconds shorter.","+4% stamina return",{{"StaminaReturn",4}}},
	{"ThickSkin","Thick Skin","Vigor","Common",{{"Vigor",10}},"Light hits don't interrupt you while you drink or bandage.","+4 health",{{"Health",4}}},
	{"IronStomach","Iron Stomach","Vigor","Common",{{"Vigor",10}},"Meals last 20% longer, and the health you get from eating is doubled.","+5 health",{{"Health",5}}},
	{"ScarTissue","Scar Tissue","Vigor","Common",{{"Vigor",25}},"A limb that has healed from a wound is half as likely to be wounded again for one hour.","+3 health",{{"Health",3}}},
	{"WalkItOff","Walk It Off","Vigor","Common",{{"Vigor",25}},"Your wounds close 5 seconds after a fight instead of 10.","+8% healing received",{{"Healing",8}}},
	{"BloodUp","Blood Up","Vigor","Common",{{"Vigor",25}},"Taking 25 or more damage from one hit gives you 15 stamina.","+6 stamina",{{"Stamina",6}}},
	{"SecondBreath","Second Breath","Vigor","Common",{{"Vigor",50}},"Once per fight, falling below 30% health restores all your stamina.","+2 health",{{"Health",2}}},
	{"Clotting","Clotting","Vigor","Common",{{"Vigor",50}},"Bleeding lasts half as long on you.","+6% healing received",{{"Healing",6}}},
	{"LoudHeart","Loud Heart","Vigor","Common",{{"Vigor",50}},"Below 40% health, you can see enemies through walls within 20 studs.","+3 health",{{"Health",3}}},
	{"LastOneUp","Last One Up","Vigor","Rare",{{"Vigor",75}},"When everyone else in your group is down, you take 15% less damage.","+3 health",{{"Health",3}}},
	{"LongGoodbye","Long Goodbye","Vigor","Rare",{{"Vigor",75}},"A blow that would kill you leaves you fighting for 2 more seconds. Kill your attacker in that time and you survive with 5 health. Once per fight.","+3 health",{{"Health",3}}},
	{"WarmCompany","Warm Company","Vigor","Common",{{"Vigor",25}},"Friends who rest within 10 studs of you heal 25% faster.","+4 health",{{"Health",4}}},
	{"StubbornBones","Stubborn Bones","Vigor","Common",{{"Vigor",50}},"A wounded limb keeps working normally for another 10 seconds. Once per limb in each fight.","+2 health",{{"Health",2}}},
	{"PaidBack","Paid Back","Vigor","Rare",{{"after BloodUp",0},{"Vigor",75}},"After a hit that triggers Blood Up, your next hit within 5 seconds gives you back 8 health. 15 second cooldown.","+3 health",{{"Health",3}}},
	{"SlowBlood","Slow Blood","Vigor","Rare",{{"after Clotting",0},{"Vigor",75}},"Poison and burning also last half as long on you.","+6% healing received",{{"Healing",6}}},
	{"ClearMind","Clear Mind","Intelligence","Common",{{"Intelligence",10}},"Mana starts to return 0.3 seconds sooner after a cast.","+16 mana",{{"Mana",16}}},
	{"ReadTheBeast","Read the Beast","Intelligence","Common",{{"Intelligence",10}},"Look at a creature for 5 seconds to see its health, its weakness and what it resists.","+4 health",{{"Health",4}}},
	{"MarginNotes","Margin Notes","Intelligence","Common",{{"Intelligence",25}},"Once a spell has hit you, you see its name as soon as an enemy begins to cast it.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"Mapmaker","Mapmaker","Intelligence","Common",{{"Intelligence",25}},"Everything you discover is added to the map of every group member.","+12 mana, +4 stamina",{{"Mana",12},{"Stamina",4}}},
	{"FalseSeal","False Seal","Intelligence","Common",{{"Intelligence",25}},"Start charging one spell and switch to another halfway. The enemy sees only the first seal. 15 second cooldown.","+12 mana",{{"Mana",12}}},
	{"SpareThought","Spare Thought","Intelligence","Common",{{"Intelligence",50}},"You get one more ability slot, for spells only.","+8 mana",{{"Mana",8}}},
	{"RunningOver","Running Over","Intelligence","Common",{{"Intelligence",50}},"At full mana, you slowly build a shield of up to 10 health.","+4% mana return",{{"ManaReturn",4}}},
	{"DeadLanguages","Dead Languages","Intelligence","Common",{{"Intelligence",50}},"You can read old inscriptions. They open sealed rooms and show where treasure lies.","+8% mana return",{{"ManaReturn",8}}},
	{"CleanSlate","Clean Slate","Intelligence","Rare",{{"Intelligence",75}},"Spend 50 mana to remove poison, bleeding, burning and slowing from yourself. 30 second cooldown.","+12 mana",{{"Mana",12}}},
	{"LongGame","Long Game","Intelligence","Rare",{{"Intelligence",75}},"After 45 seconds of fighting an enemy, you see which of their skills are ready.","+6% mana return",{{"ManaReturn",6}}},
	{"Lecture","Lecture","Intelligence","Common",{{"Intelligence",25}},"Weaknesses you find with a long look at a creature are shown to your whole group. You all deal 5% more damage to it for 5 minutes.","+12 mana",{{"Mana",12}}},
	{"TrainOfThought","Train of Thought","Intelligence","Common",{{"Intelligence",50}},"Three different spells in a row give back 20 mana.","+8 mana",{{"Mana",8}}},
	{"ToldYouSo","Told You So","Intelligence","Rare",{{"after MarginNotes",0},{"Intelligence",75}},"Dodge or block a spell whose name you could read, and you gain 10 mana.","+12 mana",{{"Mana",12}}},
	{"TurnThePage","Turn the Page","Intelligence","Rare",{{"after SpareThought",0},{"Intelligence",100}},"You can swap one equipped spell during a fight. It takes 2 seconds. Once per fight.","+4% mana return",{{"ManaReturn",4}}},
	{"EyesFront","Eyes Front","Willpower","Common",{{"Willpower",10}},"Bright flashes and sudden darkness can't blind you.","+8% resistance to stuns, fear and slows",{{"Resist",8}}},
	{"StareItDown","Stare It Down","Willpower","Common",{{"Willpower",10}},"Wild animals of a lower level than you won't attack while you face them and walk slowly.","+4 health",{{"Health",4}}},
	{"NoNameForIt","No Name for It","Willpower","Common",{{"Willpower",25}},"Fear slows you by 20% instead of making you run.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"BiteTheTongue","Bite the Tongue","Willpower","Common",{{"Willpower",25}},"Enemies can't see your health bar until it falls below half.","+8 poise",{{"Poise",8}}},
	{"HoldFast","Hold Fast","Willpower","Common",{{"Willpower",25}},"Slowing effects on you are 25% weaker.","+3 health",{{"Health",3}}},
	{"NeverRushed","Never Rushed","Willpower","Common",{{"Willpower",50}},"When you parry an attack that was held back, you regain 20 stamina and the attacker loses 15 stamina.","+4 poise",{{"Poise",4}}},
	{"Unmoved","Unmoved","Willpower","Common",{{"Willpower",50}},"The first stun in each fight lasts half as long.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"Again","Again","Willpower","Common",{{"Willpower",50}},"You deal 6% more damage to the last player or creature that killed you, until you beat them.","+3 health",{{"Health",3}}},
	{"SteadyCompany","Steady Company","Willpower","Common",{{"Willpower",50}},"Group members within 20 studs resist fear 25% better.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"OnlyPushed","Only Pushed","Willpower","Rare",{{"Willpower",75}},"Attacks that would knock you down push you back instead. 15 second cooldown.","+6 poise",{{"Poise",6}}},
	{"SayItAloud","Say It Aloud","Willpower","Rare",{{"Willpower",75}},"Name one enemy at the start of a fight. They can't slow you, and your damage to everyone else falls by 15%. 2 minute cooldown.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"QuietRoom","Quiet Room","Willpower","Common",{{"Willpower",25}},"Stand still for 3 seconds and you hear players who crouch, lie low or hide within 20 studs.","+3 health",{{"Health",3}}},
	{"LookTwice","Look Twice","Willpower","Common",{{"Willpower",50}},"Decoys, disguises and false seals look faded to you.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"HardStareBack","Hard Stare Back","Willpower","Rare",{{"after NoNameForIt",0},{"Willpower",75}},"When fear on you ends, whoever caused it is slowed by 20% for 3 seconds.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"StillUnmoved","Still Unmoved","Willpower","Rare",{{"after Unmoved",0},{"Willpower",100}},"After a stun ends, you can't be stunned again for 4 seconds.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"Spellblade","Spellblade","Two paths","Rare",{{"Medium",50},{"Attunement",50}},"Each parry restores 10 mana.","+12 mana",{{"Mana",12}}},
	{"UnderTheGuard","Under the Guard","Two paths","Rare",{{"Light",50},{"Dexterity",50}},"Slide into a blocking enemy to come up behind them. 12 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"TheKnifeSaysIt","The Knife Says It","Two paths","Rare",{{"Light",50},{"Attunement",50}},"Load a spell into a thrown light weapon. The spell goes off where the weapon lands.","+2% spell damage",{{"Spell",2}}},
	{"WeightOfTheSwing","Weight of the Swing","Two paths","Rare",{{"Heavy",50},{"Strength",50}},"While you charge a heavy attack, light hits can't stagger you.","+4 poise",{{"Poise",4}}},
	{"FallingStar","Falling Star","Two paths","Rare",{{"Heavy",50},{"Attunement",75}},"Cast a spell while charging a heavy attack and it goes off on the target when the attack hits.","+2% spell damage",{{"Spell",2}}},
	{"TowerAndGate","Tower and Gate","Two paths","Rare",{{"Heavy",50},{"Endurance",50}},"Spells you block with a heavy weapon take 40% less poise from you.","+3 health",{{"Health",3}}},
	{"FullLoad","Full Load","Two paths","Rare",{{"Strength",75},{"Endurance",50}},"When your load is above 60%, your dodge becomes a short charge that can't be staggered and deals 5 damage.","+4 poise",{{"Poise",4}}},
	{"WalkingWord","Walking Word","Two paths","Rare",{{"Attunement",50},{"Intelligence",25}},"You walk at full speed while you charge a spell.","+12 mana",{{"Mana",12}}},
	{"QuietCasting","Quiet Casting","Two paths","Rare",{{"Attunement",50},{"Dexterity",25}},"While you crouch, others don't see or hear you charge a spell. Only the sign just before it strikes gives you away.","+8% mana return",{{"ManaReturn",8}}},
	{"PayInRed","Pay in Red","Two paths","Rare",{{"Attunement",50},{"Vigor",50}},"Below 40% health, your blood spells cost 5 health instead of mana.","+3 health",{{"Health",3}}},
	{"QuickSwap","Quick Swap","Two paths","Rare",{{"Light",50},{"Heavy",50}},"Change from a light to a heavy weapon in the middle of a chain without ending it. 8 second cooldown.","+4 stamina",{{"Stamina",4}}},
	{"Duellist","Duellist","Two paths","Rare",{{"Medium",50},{"Dexterity",50}},"With only one enemy within 20 studs, you deal 3% more damage and take 3% less.","+3% medium weapon damage",{{"Medium",3}}},
	{"RopeAndRider","Rope and Rider","Two paths","Rare",{{"Strength",50},{"Dexterity",25}},"Your grappling hook can pull a rider off a horse from up to 30 studs away. 20 second cooldown.","+8 poise",{{"Poise",8}}},
	{"HitAndRun","Hit and Run","Two paths","Rare",{{"Ranged",50},{"Dexterity",50}},"After a dodge, your next shot within 2 seconds deals 3 more damage.","+3% ranged damage",{{"Ranged",3}}},
	{"TradingPlaces","Trading Places","Two paths","Rare",{{"Willpower",25},{"Dexterity",25}},"Dodge through a group member to swap places with them. 15 second cooldown.","+4 health",{{"Health",4}}},
	{"SharedBurden","Shared Burden","Two paths","Rare",{{"Vigor",50},{"Willpower",25}},"When a group member within 15 studs would be wounded, you take the wound for them. Once per fight.","+4 health",{{"Health",4}}},
	{"WardensStance","Warden's Stance","Two paths","Rare",{{"Endurance",50},{"Willpower",50}},"After you block for 2 seconds without pause, you take 10% less damage until you lower your guard.","+4 poise",{{"Poise",4}}},
	{"BattleReader","Battle Reader","Two paths","Rare",{{"Intelligence",50},{"Medium",25}},"After you parry the same enemy three times, you see their stamina and poise for the rest of the fight.","+6 stamina",{{"Stamina",6}}},
	{"RunnersHeart","Runner's Heart","Two paths","Rare",{{"Dexterity",50},{"Vigor",25}},"Sprinting straight away from a fight costs no stamina for 4 seconds. 40 second cooldown.","+8% stamina return",{{"StaminaReturn",8}}},
	{"IronMantle","Iron Mantle","Two paths","Rare",{{"Strength",50},{"Vigor",50}},"Each piece of plate you wear gives 1 more poise.","+3 health",{{"Health",3}}},
	{"DancingGuard","Dancing Guard","Two paths","Rare",{{"Medium",50},{"Endurance",50}},"A parry slows every enemy within 8 studs by 20% for 2 seconds.","+4 poise",{{"Poise",4}}},
	{"CutTheWord","Cut the Word","Two paths","Rare",{{"Light",50},{"Willpower",50}},"Hit a casting enemy with a light weapon, and that spell's cooldown lasts 3 seconds longer.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"BorrowedSpell","Borrowed Spell","Two paths","Rare",{{"Dexterity",50},{"Attunement",50}},"Dodge a spell at the last moment and you can cast it once yourself within 10 seconds. 40 second cooldown.","+1% spell damage",{{"Spell",1}}},
	{"LightningInTheHeel","Lightning in the Heel","Two paths","Rare",{{"Dexterity",75},{"Attunement",50}},"Within 3 seconds after a storm spell, dashing through an enemy deals 8 damage to them.","+3% spell damage",{{"Spell",3}}},
	{"BurnItShut","Burn It Shut","Two paths","Rare",{{"Attunement",50},{"Endurance",25}},"Use your own fire to stop your bleeding at once. It costs 5 health.","+8% healing received",{{"Healing",8}}},
	{"RedIron","Red Iron","Two paths","Rare",{{"Heavy",50},{"Attunement",50}},"Hold your weapon in any fire for 2 seconds. Its next three hits burn for 4 damage each.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"ShieldThrow","Shield Throw","Two paths","Rare",{{"Strength",50},{"Endurance",25}},"Throw your shield up to 30 studs for 9 damage and 20 poise damage. It returns after 12 seconds.","+6 poise",{{"Poise",6}}},
	{"LanceArm","Lance Arm","Two paths","Rare",{{"Medium",50},{"Endurance",25}},"From a galloping horse, your first hit deals 25% more damage. 10 second cooldown.","+3% medium weapon damage",{{"Medium",3}}},
	{"LightningRod","Lightning Rod","Two paths","Rare",{{"Ranged",50},{"Attunement",50}},"Your storm spells always strike an enemy who has your arrow in them, up to 40 studs away. The arrow breaks.","+2% ranged damage",{{"Ranged",2}}},
	{"TooClose","Too Close","Two paths","Rare",{{"Ranged",50},{"Strength",50}},"A shot at an enemy within 8 studs pushes them back 8 studs. 12 second cooldown.","+3% ranged damage",{{"Ranged",3}}},
	{"TheGapInThePlate","The Gap in the Plate","Two paths","Rare",{{"Ranged",75},{"Intelligence",50}},"Aim at one enemy for 4 seconds and your next shot ignores 30% of their armour.","+2% ranged damage",{{"Ranged",2}}},
	{"BehindYou","Behind You","Two paths","Rare",{{"Willpower",50},{"Dexterity",50}},"When an enemy comes within 30 studs behind a group member, both of you see a warning.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"BattleCry","Battle Cry","Two paths","Rare",{{"Strength",50},{"Willpower",50}},"Shout to give yourself and your group within 20 studs 20 stamina. 45 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"PointThemOut","Point Them Out","Two paths","Rare",{{"Intelligence",50},{"Willpower",50}},"Mark one enemy for 10 seconds. Your group sees them through walls. 60 second cooldown.","+12 mana",{{"Mana",12}}},
	{"Crawl","Crawl","Two paths","Rare",{{"Vigor",50},{"Endurance",50}},"While you are down, you can crawl, and you are back on your feet 5 seconds sooner.","+3 health",{{"Health",3}}},
	{"KipUp","Kip-Up","Two paths","Rare",{{"Vigor",25},{"Dexterity",50}},"When you are knocked down, press dodge to roll straight back onto your feet. It costs 20 stamina.","+6 stamina",{{"Stamina",6}}},
	{"ShorterBreath","Shorter Breath","Two paths","Rare",{{"Intelligence",75},{"Attunement",75}},"Each spell that hits takes 1 second off the cooldown of your other spells.","+4% mana return",{{"ManaReturn",4}}},
	{"InOneVoice","In One Voice","Two paths","Rare",{{"Attunement",50},{"Willpower",50}},"When you and a group member cast the same spell within 1 second of each other, both cost half.","+12 mana",{{"Mana",12}}},
	{"QuietPlate","Quiet Plate","Two paths","Rare",{{"Dexterity",50},{"Strength",50}},"Heavy armour makes no more noise on you than leather, so it no longer gives you away while you crouch.","+6% stamina return",{{"StaminaReturn",6}}},
	{"TurnWithIt","Turn With It","Two paths","Rare",{{"Heavy",50},{"Dexterity",50}},"You can dodge once while charging a heavy attack without losing the charge. 8 second cooldown.","+2% heavy weapon damage",{{"Heavy",2}}},
	{"BaitTaken","Bait Taken","Two paths","Rare",{{"Intelligence",50},{"Dexterity",50}},"When you dodge because of an enemy's feint, you get the stamina back.","+6 stamina",{{"Stamina",6}}},
	{"GlassEdge","Glass Edge","Bargains","Common",{{"CR",20}},"You deal 8% more damage and take 8% more damage.","+4 stamina",{{"Stamina",4}}},
	{"LoneWolf","Lone Wolf","Bargains","Common",{{"CR",20}},"With no group member within 60 studs, you deal 4% more damage. With one nearby, you deal 4% less.","+6% stamina return",{{"StaminaReturn",6}}},
	{"LightPurse","Light Purse","Bargains","Common",{{"CR",10}},"You earn 10% more combat XP while you carry less than 100 gold, and 5% less while you carry more.","+3 health",{{"Health",3}}},
	{"OldFriend","Old Friend","Bargains","Common",{{"CR",40}},"Choose one weapon. You deal 6% more damage with it and 6% less with every other weapon. You can choose again after a respec.","+3 health",{{"Health",3}}},
	{"NoGuard","No Guard","Bargains","Common",{{"Light",50}},"You can no longer block. You deal 15% more damage, your dodges cost half as much stamina and your parry window is 5 frames longer.","+2% light weapon damage",{{"Light",2}}},
	{"AllIn","All In","Bargains","Common",{{"Heavy",50}},"A fully charged attack spends all your stamina. It deals 1% more damage for every 4 stamina spent.","+2% heavy weapon damage",{{"Heavy",2}}},
	{"BareChest","Bare Chest","Bargains","Common",{{"Strength",50}},"Without chest armour, you have 15 more poise.","+2 health",{{"Health",2}}},
	{"Overdraw","Overdraw","Bargains","Common",{{"Attunement",50}},"You can cast without enough mana. Each 2 missing mana costs you 1 health.","+8 mana",{{"Mana",8}}},
	{"OneSong","One Song","Bargains","Common",{{"Attunement",50}},"You can equip only one spell. It costs 40% less and its cooldown is 30% shorter.","+1% spell damage",{{"Spell",1}}},
	{"BurningLow","Burning Low","Bargains","Rare",{{"Attunement",75}},"Your spells are 15% stronger below half mana and 5% weaker above it.","+6% mana return",{{"ManaReturn",6}}},
	{"NightEyes","Night Eyes","Bargains","Common",{{"Dexterity",25}},"You see clearly in the dark, but bright flashes blind you for twice as long.","+8 stamina",{{"Stamina",8}}},
	{"MeatEater","Meat Eater","Bargains","Common",{{"Vigor",25}},"Roasted meat lasts twice as long. Broth gives you nothing.","+4 health",{{"Health",4}}},
	{"SlowToAnger","Slow to Anger","Bargains","Common",{{"Endurance",50}},"You deal 3% less damage in the first 10 seconds of a fight and 10% more after 20 seconds.","+4 stamina",{{"Stamina",4}}},
	{"LateMedicine","Late Medicine","Bargains","Rare",{{"Vigor",75}},"Healing you receive in a fight arrives 4 seconds later and is 40% stronger.","+6% healing received",{{"Healing",6}}},
	{"ColdShoulder","Cold Shoulder","Bargains","Rare",{{"Willpower",75}},"Friends can't heal you. Stuns, slows and fear last 30% shorter on you.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"SecondHelping","Second Helping","Bargains","Common",{{"Endurance",25}},"You can have two meal bonuses at once, but each of them lasts half as long.","+8 carry weight",{{"Carry",8}}},
	{"CaveLungs","Cave Lungs","Mining","Rare",{{"Mining",25},{"Vigor",25}},"You can breathe bad air in caves for 5 minutes longer.","+2% Mining XP, +2 health",{{"XP Mining",2},{"Health",2}}},
	{"EchoTap","Echo Tap","Mining","Rare",{{"Mining",25},{"Intelligence",25}},"Tap a cave wall to see hidden rooms and weak walls within 25 studs. 30 second cooldown.","+2% Mining XP, +8 mana",{{"XP Mining",2},{"Mana",8}}},
	{"StoneSense","Stone Sense","Mining","Rare",{{"Mining",50},{"Endurance",25}},"You see ore through rock within 40 studs.","+2% Mining XP, +2 stamina",{{"XP Mining",2},{"Stamina",2}}},
	{"StrikeTheSeam","Strike the Seam","Mining","Rare",{{"Mining",50},{"Heavy",25}},"A charged heavy attack mines a vein at once, for half of its ore.","+2% Mining XP, +2% heavy weapon damage",{{"XP Mining",2},{"Heavy",2}}},
	{"BeforeItFalls","Before It Falls","Mining","Rare",{{"Mining",50},{"Dexterity",25}},"You are warned 1.5 seconds before rock falls, and see where it will land.","+2% Mining XP, +4 stamina",{{"XP Mining",2},{"Stamina",4}}},
	{"MinersArm","Miner's Arm","Mining","Rare",{{"Mining",75},{"Strength",50}},"Your hits deal 25% more damage to creatures of stone, such as boulder crabs.","+2% Mining XP, +2 poise",{{"XP Mining",2},{"Poise",2}}},
	{"Canary","Canary","Mining","Rare",{{"Mining",25},{"Willpower",25}},"Underground, you hear a soft tone when an unfriendly creature is within 40 studs.","+2% Mining XP, +2 health",{{"XP Mining",2},{"Health",2}}},
	{"LongerLight","Longer Light","Mining","Rare",{{"Mining",25},{"Intelligence",10}},"Lamps you carry shine 40% further underground.","+2% Mining XP, +8 mana",{{"XP Mining",2},{"Mana",8}}},
	{"HoldItUp","Hold It Up","Mining","Rare",{{"Mining",50},{"Strength",25}},"Hold up a falling roof with your back for 6 seconds, so your group can get out.","+2% Mining XP, +2 carry weight",{{"XP Mining",2},{"Carry",2}}},
	{"GemSplitter","Gem Splitter","Mining","Rare",{{"Mining",75},{"Light",25}},"Finish a gem vein with a light weapon and there is a 20% chance of a second gem.","+2% Mining XP, +1% light weapon damage",{{"XP Mining",2},{"Light",1}}},
	{"LooseCeiling","Loose Ceiling","Mining","Rare",{{"Mining",75},{"Heavy",50}},"Hit a cave wall with a charged attack to bring rocks down within 8 studs. They deal 12 damage. 40 second cooldown.","+1% Mining XP, +1% heavy weapon damage",{{"XP Mining",1},{"Heavy",1}}},
	{"CampHammer","Camp Hammer","Smithing","Rare",{{"Smithing",25},{"Strength",25}},"Repair gear at any campfire, up to 50% of its condition.","+2% Smithing XP, +4 carry weight",{{"XP Smithing",2},{"Carry",4}}},
	{"SmithsEye","Smith's Eye","Smithing","Rare",{{"Smithing",50},{"Strength",25}},"You see how worn an enemy's weapon and armour are.","+2% Smithing XP, +2 health",{{"XP Smithing",2},{"Health",2}}},
	{"CutToFit","Cut to Fit","Smithing","Rare",{{"Smithing",50},{"Endurance",25}},"Armour you forge for yourself weighs 10% less on you.","+2% Smithing XP, +2 stamina",{{"XP Smithing",2},{"Stamina",2}}},
	{"FreshFromTheFire","Fresh from the Fire","Smithing","Rare",{{"Smithing",50},{"Attunement",25}},"A weapon you forged deals 5% more damage to monsters for one hour after you sharpen it at a forge.","+2% Smithing XP, +2% spell damage",{{"XP Smithing",2},{"Spell",2}}},
	{"TwiceFolded","Twice Folded","Smithing","Rare",{{"Smithing",75},{"Medium",50}},"Weapons you forge lose condition 40% slower, no matter who uses them.","+2% Smithing XP, +1% medium weapon damage",{{"XP Smithing",2},{"Medium",1}}},
	{"LooseRivet","Loose Rivet","Smithing","Rare",{{"Smithing",75},{"Dexterity",50}},"Your hits wear down enemy armour 50% faster.","+1% Smithing XP, +2 stamina",{{"XP Smithing",1},{"Stamina",2}}},
	{"BorrowedEdge","Borrowed Edge","Smithing","Rare",{{"Smithing",25},{"Light",25}},"Sharpen a friend's weapon at a camp. It deals 3% more damage to monsters for 30 minutes.","+2% Smithing XP, +2% light weapon damage",{{"XP Smithing",2},{"Light",2}}},
	{"WellShod","Well Shod","Smithing","Rare",{{"Smithing",25},{"Dexterity",25}},"Horses you shoe run 5% faster on roads for one day.","+2% Smithing XP, +4 stamina",{{"XP Smithing",2},{"Stamina",4}}},
	{"BackToTheFire","Back to the Fire","Smithing","Rare",{{"Smithing",50},{"Intelligence",25}},"Melt down anything forged and get 70% of its metal back.","+2% Smithing XP, +4 mana",{{"XP Smithing",2},{"Mana",4}}},
	{"RingingSteel","Ringing Steel","Smithing","Rare",{{"Smithing",50},{"Medium",25}},"Parry with a weapon you forged and the attacker's weapon loses 2% of its condition.","+2% Smithing XP, +1% medium weapon damage",{{"XP Smithing",2},{"Medium",1}}},
	{"TwoHeads","Two Heads","Smithing","Rare",{{"Smithing",75},{"Strength",50}},"Forge a weapon that has two heads. Outside a fight, you can switch it between two weight classes.","+1% Smithing XP, +2 carry weight",{{"XP Smithing",1},{"Carry",2}}},
	{"SameWind","Same Wind","Hunting","Rare",{{"Hunting",25},{"Dexterity",25}},"Animals notice you from half the distance while you crouch.","+2% Hunting XP, +4 stamina",{{"XP Hunting",2},{"Stamina",4}}},
	{"FieldButcher","Field Butcher","Hunting","Rare",{{"Hunting",25},{"Light",25}},"You skin animals 40% faster with a light weapon in hand.","+2% Hunting XP, +2% light weapon damage",{{"XP Hunting",2},{"Light",2}}},
	{"ColdTracks","Cold Tracks","Hunting","Rare",{{"Hunting",50},{"Intelligence",25}},"Tracks show you what passed, how long ago and in which direction, for animals and players.","+2% Hunting XP, +8 mana",{{"XP Hunting",2},{"Mana",8}}},
	{"OneCleanShot","One Clean Shot","Hunting","Rare",{{"Hunting",50},{"Ranged",50}},"Killing an animal with one shot always gives its best hide.","+2% Hunting XP, +1% ranged damage",{{"XP Hunting",2},{"Ranged",1}}},
	{"BaitTheOldOne","Bait the Old One","Hunting","Rare",{{"Hunting",50},{"Willpower",25}},"Lay bait that draws the rarest animal of the area within 3 minutes. Once an hour.","+2% Hunting XP, +1 health",{{"XP Hunting",2},{"Health",1}}},
	{"KnowYourPrey","Know Your Prey","Hunting","Rare",{{"Hunting",75},{"Medium",25}},"After you have skinned ten of a creature, you deal 10% more damage to its kind.","+2% Hunting XP, +2 stamina",{{"XP Hunting",2},{"Stamina",2}}},
	{"BorrowedVoice","Borrowed Voice","Hunting","Rare",{{"Hunting",25},{"Willpower",10}},"Make an animal's call come from any spot within 100 studs. Animals and players both hear it. 30 second cooldown.","+2% Hunting XP, +2 health",{{"XP Hunting",2},{"Health",2}}},
	{"TrophyOnTheWall","Trophy on the Wall","Hunting","Rare",{{"Hunting",50},{"Strength",25}},"Hang a rare piece of a wolf or a bear at your camp. It stays yours. Everyone who rests there takes 5% less damage from its kind for one hour.","+2% Hunting XP, +2 health",{{"XP Hunting",2},{"Health",2}}},
	{"LieLow","Lie Low","Hunting","Rare",{{"Hunting",50},{"Endurance",25}},"Sitting down on grass becomes lying down. Nobody can see you from more than 15 studs away until you move.","+2% Hunting XP, +2 stamina",{{"XP Hunting",2},{"Stamina",2}}},
	{"WarmShapes","Warm Shapes","Hunting","Rare",{{"Hunting",75},{"Dexterity",50}},"At night, you see animals and players within 40 studs as faint outlines.","+1% Hunting XP, +2 stamina",{{"XP Hunting",1},{"Stamina",2}}},
	{"Needlework","Needlework","Crafting","Rare",{{"Crafting",25},{"Light",10}},"When you bandage yourself, the group member within 8 studs who needs it most heals half as much.","+2% Crafting XP, +4% healing received",{{"XP Crafting",2},{"Healing",4}}},
	{"QuickStrap","Quick Strap","Crafting","Rare",{{"Crafting",25},{"Endurance",25}},"You can change one piece of armour during a fight. It takes 2 seconds.","+2% Crafting XP, +4 poise",{{"XP Crafting",2},{"Poise",4}}},
	{"HiddenPocket","Hidden Pocket","Crafting","Rare",{{"Crafting",50},{"Willpower",25}},"Choose one item that weighs less than 1. It never drops when you die.","+1% Crafting XP, +1 health",{{"XP Crafting",1},{"Health",1}}},
	{"GoodSnare","Good Snare","Crafting","Rare",{{"Crafting",50},{"Strength",25}},"Set a rope snare that holds whoever steps in it for 1.5 seconds. You can have one out at a time.","+2% Crafting XP, +2 stamina",{{"XP Crafting",2},{"Stamina",2}}},
	{"SewnSpell","Sewn Spell","Crafting","Rare",{{"Crafting",50},{"Attunement",25}},"Sew one of your spells into a scroll that anyone can use once, at 60% power.","+2% Crafting XP, +4 mana",{{"XP Crafting",2},{"Mana",4}}},
	{"CloakOnTheWind","Cloak on the Wind","Crafting","Rare",{{"Crafting",75},{"Dexterity",50}},"Hold jump while wearing a cloak to fall at a third of the speed for 3 seconds.","+2% Crafting XP, +2 stamina",{{"XP Crafting",2},{"Stamina",2}}},
	{"Patchwork","Patchwork","Crafting","Rare",{{"Crafting",25},{"Vigor",10}},"Repair cloth and leather anywhere, up to 60% of its condition.","+2% Crafting XP, +2 health",{{"XP Crafting",2},{"Health",2}}},
	{"Banner","Banner","Crafting","Rare",{{"Crafting",25},{"Willpower",10}},"Plant a banner for your group. For 10 minutes, members within 30 studs heal 20% faster while they rest.","+2% Crafting XP, +4% resistance to stuns, fear and slows",{{"XP Crafting",2},{"Resist",4}}},
	{"RopeBridge","Rope Bridge","Crafting","Rare",{{"Crafting",50},{"Strength",25}},"Stretch a rope between two points up to 60 studs apart. Anyone can cross it for 10 minutes.","+2% Crafting XP, +2 carry weight",{{"XP Crafting",2},{"Carry",2}}},
	{"SecondLining","Second Lining","Crafting","Rare",{{"Crafting",75},{"Attunement",25}},"Clothing you make has room for one more charm.","+1% Crafting XP, +4 mana",{{"XP Crafting",1},{"Mana",4}}},
	{"ShakeWell","Shake Well","Alchemy","Rare",{{"Alchemy",25},{"Dexterity",25}},"You can throw a potion. It works at 60% strength on everyone within 6 studs.","+2% Alchemy XP, +4 stamina",{{"XP Alchemy",2},{"Stamina",4}}},
	{"SmokeFlower","Smoke Flower","Alchemy","Rare",{{"Alchemy",50},{"Light",25}},"Use one flower to make smoke 10 studs wide for 4 seconds. 40 second cooldown.","+2% Alchemy XP, +1% light weapon damage",{{"XP Alchemy",2},{"Light",1}}},
	{"DippedArrows","Dipped Arrows","Alchemy","Rare",{{"Alchemy",50},{"Ranged",25}},"One vial of poison or oil coats 10 arrows instead of 3.","+2% Alchemy XP, +2% ranged damage",{{"XP Alchemy",2},{"Ranged",2}}},
	{"Hothouse","Hothouse","Alchemy","Rare",{{"Alchemy",50},{"Intelligence",25}},"Plant one wild flower. It stands at every camp you make, and you can pick it once a day.","+2% Alchemy XP, +8 mana",{{"XP Alchemy",2},{"Mana",8}}},
	{"SteepedBlade","Steeped Blade","Alchemy","Rare",{{"Alchemy",75},{"Intelligence",50}},"Weapon oils last twice as long.","+2% Alchemy XP, +4 mana",{{"XP Alchemy",2},{"Mana",4}}},
	{"BuiltUp","Built Up","Alchemy","Rare",{{"Alchemy",75},{"Vigor",50}},"Poison deals 30% less damage to you.","+2% Alchemy XP, +1 health",{{"XP Alchemy",2},{"Health",1}}},
	{"TasteTest","Taste Test","Alchemy","Rare",{{"Alchemy",25},{"Vigor",25}},"Taste any flower or potion to learn what it does. It can't harm you.","+2% Alchemy XP, +2 health",{{"XP Alchemy",2},{"Health",2}}},
	{"UnderTheTongue","Under the Tongue","Alchemy","Rare",{{"Alchemy",50},{"Endurance",25}},"Drink one potion ahead of time. It starts working when your health falls below 40%.","+1% Alchemy XP, +1 health",{{"XP Alchemy",1},{"Health",1}}},
	{"FireWater","Fire Water","Alchemy","Rare",{{"Alchemy",50},{"Strength",25}},"Throw a flask that burns the ground 6 studs wide for 4 seconds, for 3 damage each second. 30 second cooldown.","+2% Alchemy XP, +2 poise",{{"XP Alchemy",2},{"Poise",2}}},
	{"ThreeForOne","Three for One","Alchemy","Rare",{{"Alchemy",75},{"Intelligence",50}},"Turn three flowers of one kind into one rarer flower from the same region.","+1% Alchemy XP, +4 mana",{{"XP Alchemy",1},{"Mana",4}}},
	{"CompanyTable","Company Table","Cooking","Rare",{{"Cooking",25},{"Endurance",25}},"Meals eaten at your fire last 50% longer, for everyone.","+2% Cooking XP, +4 stamina",{{"XP Cooking",2},{"Stamina",4}}},
	{"WellSalted","Well Salted","Cooking","Rare",{{"Cooking",25},{"Strength",25}},"Meals weigh half as much in your bag.","+3% Cooking XP, +4 carry weight",{{"XP Cooking",3},{"Carry",4}}},
	{"SmellOfHome","Smell of Home","Cooking","Rare",{{"Cooking",50},{"Willpower",25}},"A travelling merchant with rare goods visits your campfire once a day.","+2% Cooking XP, +2 health",{{"XP Cooking",2},{"Health",2}}},
	{"GoodMorning","Good Morning","Cooking","Rare",{{"Cooking",50},{"Dexterity",25}},"A meal eaten in the morning also makes running cost 20% less stamina outside fights, for 20 minutes.","+2% Cooking XP, +4% stamina return",{{"XP Cooking",2},{"StaminaReturn",4}}},
	{"BoneBroth","Bone Broth","Cooking","Rare",{{"Cooking",50},{"Vigor",25}},"Everyone who eats bone broth at your fire is 25% less likely to be wounded, as long as the meal lasts.","+2% Cooking XP, +2% healing received",{{"XP Cooking",2},{"Healing",2}}},
	{"PetalsInThePot","Petals in the Pot","Cooking","Rare",{{"Cooking",75},{"Attunement",25}},"A dish with a rare bloom, eaten at your fire, also gives 15 mana.","+2% Cooking XP, +2% mana return",{{"XP Cooking",2},{"ManaReturn",2}}},
	{"PackedLunch","Packed Lunch","Cooking","Rare",{{"Cooking",25},{"Endurance",10}},"You can eat while standing, walking or riding, but not in a fight.","+3% Cooking XP, +4 stamina",{{"XP Cooking",3},{"Stamina",4}}},
	{"TasteItFirst","Taste It First","Cooking","Rare",{{"Cooking",50},{"Intelligence",25}},"When you cook, you have 25% more time to turn the pot at the right moment.","+2% Cooking XP, +8 mana",{{"XP Cooking",2},{"Mana",8}}},
	{"PepperInTheEyes","Pepper in the Eyes","Cooking","Rare",{{"Cooking",50},{"Light",25}},"Throw spice at the nearest enemy player in front of you, within 10 studs, to darken their sight for a moment. 30 second cooldown.","+2% Cooking XP, +1% light weapon damage",{{"XP Cooking",2},{"Light",1}}},
	{"LongTable","Long Table","Cooking","Rare",{{"Cooking",75},{"Willpower",25}},"When four or more of your group eat at one fire within a minute, each of them also gets 5 health and 10 stamina.","+1% Cooking XP, +2% resistance to stuns, fear and slows",{{"XP Cooking",1},{"Resist",2}}},
	{"StillWater","Still Water","Fishing","Rare",{{"Fishing",25},{"Willpower",25}},"Creatures don't notice you while you stand still within 5 studs of water.","+2% Fishing XP, +2 health",{{"XP Fishing",2},{"Health",2}}},
	{"LineAndHook","Line and Hook","Fishing","Rare",{{"Fishing",50},{"Dexterity",25}},"Cast your line to pull an item on the ground to you from up to 50 studs away.","+2% Fishing XP, +4 stamina",{{"XP Fishing",2},{"Stamina",4}}},
	{"CastNet","Cast Net","Fishing","Rare",{{"Fishing",50},{"Strength",25}},"Throw a net that holds a creature for 3 seconds, or a player for 0.8. 30 second cooldown.","+2% Fishing XP, +2 poise",{{"XP Fishing",2},{"Poise",2}}},
	{"NightCatch","Night Catch","Fishing","Rare",{{"Fishing",75},{"Attunement",25}},"With a lamp lit at night, rare fish bite 30% more often.","+2% Fishing XP, +4 mana",{{"XP Fishing",2},{"Mana",4}}},
	{"ReadTheWater","Read the Water","Fishing","Rare",{{"Fishing",25},{"Intelligence",25}},"Ripples show you which kind of fish is there before you cast.","+2% Fishing XP, +8 mana",{{"XP Fishing",2},{"Mana",8}}},
	{"LetItTire","Let It Tire","Fishing","Rare",{{"Fishing",50},{"Endurance",25}},"Big fish on your line tire 25% faster.","+2% Fishing XP, +2 stamina",{{"XP Fishing",2},{"Stamina",2}}},
	{"LetterInABottle","Letter in a Bottle","Fishing","Rare",{{"Fishing",50},{"Willpower",10}},"About 2 in 100 catches are a bottle with a map to sunken treasure.","+2% Fishing XP, +2 health",{{"XP Fishing",2},{"Health",2}}},
	{"Harpoon","Harpoon","Fishing","Rare",{{"Fishing",75},{"Ranged",50}},"Throw a harpoon on a line for 10 damage. For 4 seconds, the target can't get more than 30 studs away from you. 30 second cooldown.","+1% Fishing XP, +1% ranged damage",{{"XP Fishing",1},{"Ranged",1}}},
	{"WeatherNose","Weather Nose","Sailing and diving","Rare",{{"Sailing",25},{"Intelligence",25}},"You see a storm on your map 10 minutes before it comes.","+3% Sailing XP, +8 mana",{{"XP Sailing",3},{"Mana",8}}},
	{"SeaLegs","Sea Legs","Sailing and diving","Rare",{{"Sailing",25},{"Dexterity",25}},"Waves and rolling decks no longer slow you or push you.","+2% Sailing XP, +4 stamina",{{"XP Sailing",2},{"Stamina",4}}},
	{"DeepLungs","Deep Lungs","Sailing and diving","Rare",{{"Sailing",50},{"Vigor",25}},"You can hold your breath 50% longer.","+2% Sailing XP, +1 health",{{"XP Sailing",2},{"Health",1}}},
	{"SwimInIron","Swim in Iron","Sailing and diving","Rare",{{"Sailing",50},{"Strength",25}},"Heavy armour no longer slows you under water.","+2% Sailing XP, +4 carry weight",{{"XP Sailing",2},{"Carry",4}}},
	{"SingThemOn","Sing Them On","Sailing and diving","Rare",{{"Sailing",50},{"Willpower",25}},"The crew's dread rises 40% slower while you are at your post.","+2% Sailing XP, +4% resistance to stuns, fear and slows",{{"XP Sailing",2},{"Resist",4}}},
	{"SafetyLine","Safety Line","Sailing and diving","Rare",{{"Sailing",50},{"Endurance",25}},"If you fall overboard within 60 studs of your ship, you can pull yourself back on deck once every 2 minutes.","+2% Sailing XP, +4 stamina",{{"XP Sailing",2},{"Stamina",4}}},
	{"FirstAboard","First Aboard","Sailing and diving","Rare",{{"Sailing",50},{"Medium",25}},"After you jump onto an enemy ship, you take 10% less damage for 6 seconds.","+2% Sailing XP, +1% medium weapon damage",{{"XP Sailing",2},{"Medium",1}}},
	{"FireOnTheWater","Fire on the Water","Sailing and diving","Rare",{{"Sailing",75},{"Attunement",50}},"You can light spilled oil with a spell from up to 120 studs away.","+1% Sailing XP, +1% spell damage",{{"XP Sailing",1},{"Spell",1}}},
	{"SwingAcross","Swing Across","Sailing and diving","Rare",{{"Sailing",50},{"Dexterity",50}},"Swing on a rope from your ship to another one up to 50 studs away.","+2% Sailing XP, +2 stamina",{{"XP Sailing",2},{"Stamina",2}}},
	{"WhereItSank","Where It Sank","Sailing and diving","Rare",{{"Sailing",75},{"Intelligence",25}},"You see wrecks on the sea floor within 300 studs of your ship.","+2% Sailing XP, +4 mana",{{"XP Sailing",2},{"Mana",4}}},
	{"UsedToTheDeep","Used to the Deep","Sailing and diving","Rare",{{"Sailing",75},{"Endurance",50}},"You can dive 30% deeper before the pressure harms you.","+1% Sailing XP, +2 stamina",{{"XP Sailing",1},{"Stamina",2}}},
	{"GunnersEye","Gunner's Eye","Sailing and diving","Rare",{{"Sailing",75},{"Ranged",25}},"When you fire a ship's weapon, you see where the shot will land.","+2% Sailing XP, +1% ranged damage",{{"XP Sailing",2},{"Ranged",1}}},
	{"Timber","Timber","Forestry","Rare",{{"Forestry",25},{"Strength",25}},"You choose which way a tree falls. It deals 25 damage to whoever it lands on.","+2% Forestry XP, +1 health",{{"XP Forestry",2},{"Health",1}}},
	{"Charcoal","Charcoal","Forestry","Rare",{{"Forestry",25},{"Attunement",10}},"Turn two logs into one coal at any campfire.","+2% Forestry XP, +8 mana",{{"XP Forestry",2},{"Mana",8}}},
	{"AskTheTree","Ask the Tree","Forestry","Rare",{{"Forestry",25},{"Intelligence",25}},"Touch a tree to see who passed within 20 studs of it in the last 10 minutes.","+2% Forestry XP, +8 mana",{{"XP Forestry",2},{"Mana",8}}},
	{"UpTheTrunk","Up the Trunk","Forestry","Rare",{{"Forestry",50},{"Dexterity",25}},"You can climb any tree thick enough to hold you.","+2% Forestry XP, +4 stamina",{{"XP Forestry",2},{"Stamina",4}}},
	{"AnyAxeWillDo","Any Axe Will Do","Forestry","Rare",{{"Forestry",50},{"Heavy",25}},"Heavy weapons fell trees as well as a good axe.","+2% Forestry XP, +2% heavy weapon damage",{{"XP Forestry",2},{"Heavy",2}}},
	{"TenLogs","Ten Logs","Forestry","Rare",{{"Forestry",50},{"Endurance",25}},"Build a raft for two people from ten logs. It takes 30 seconds.","+2% Forestry XP, +2 carry weight",{{"XP Forestry",2},{"Carry",2}}},
	{"Barricade","Barricade","Forestry","Rare",{{"Forestry",50},{"Strength",50}},"Set up a wooden wall 6 studs wide with 60 health. 60 second cooldown.","+2% Forestry XP, +2 poise",{{"XP Forestry",2},{"Poise",2}}},
	{"GoodBowWood","Good Bow Wood","Forestry","Rare",{{"Forestry",75},{"Ranged",50}},"Bows made from wood you cut shoot 10 studs further, no matter who uses them.","+1% Forestry XP, +1% ranged damage",{{"XP Forestry",1},{"Ranged",1}}},
	{"UnderTheLeaves","Under the Leaves","Forestry","Rare",{{"Forestry",75},{"Willpower",25}},"In the woods, your whole group leaves no tracks and makes half as much noise.","+2% Forestry XP, +2% resistance to stuns, fear and slows",{{"XP Forestry",2},{"Resist",2}}},
	{"GreenHand","Green Hand","Farming","Rare",{{"Farming",25},{"Attunement",10}},"Cast Mend on a crop to move it one stage closer to ripe. Once per crop.","+2% Farming XP, +8 mana",{{"XP Farming",2},{"Mana",8}}},
	{"Scarecrow","Scarecrow","Farming","Rare",{{"Farming",25},{"Willpower",10}},"Put up a scarecrow and wild animals stay 30 studs away from your camp for the night.","+2% Farming XP, +2 health",{{"XP Farming",2},{"Health",2}}},
	{"Pitchfork","Pitchfork","Farming","Rare",{{"Farming",25},{"Medium",25}},"You can fight with farm tools as medium weapons, at 80% of a sword's damage.","+2% Farming XP, +2% medium weapon damage",{{"XP Farming",2},{"Medium",2}}},
	{"StrongBeer","Strong Beer","Farming","Rare",{{"Farming",50},{"Vigor",25}},"Beer you brew protects against cold and fear for 10 minutes.","+2% Farming XP, +1 health",{{"XP Farming",2},{"Health",1}}},
	{"HandfulOfSeed","Handful of Seed","Farming","Rare",{{"Farming",50},{"Dexterity",25}},"Throw seed to grow tall grass 8 studs wide. It hides people for 60 seconds.","+2% Farming XP, +2 stamina",{{"XP Farming",2},{"Stamina",2}}},
	{"OpenGranary","Open Granary","Farming","Rare",{{"Farming",50},{"Endurance",25}},"Group members can take food from your store in any town.","+2% Farming XP, +4 stamina",{{"XP Farming",2},{"Stamina",4}}},
	{"ThornHedge","Thorn Hedge","Farming","Rare",{{"Farming",75},{"Strength",25}},"Grow a hedge 10 studs long for 15 seconds. Pushing through it deals 10 damage and slows by 30%. 60 second cooldown.","+2% Farming XP, +2 poise",{{"XP Farming",2},{"Poise",2}}},
	{"TwoInOne","Two in One","Farming","Rare",{{"Farming",75},{"Intelligence",50}},"Cross two crops to grow one that has both their effects.","+1% Farming XP, +4 mana",{{"XP Farming",1},{"Mana",4}}},
	{"Packhorse","Packhorse","Taming","Rare",{{"Taming",50},{"Endurance",25}},"You can lead a second horse that carries goods.","+2% Taming XP, +2 carry weight",{{"XP Taming",2},{"Carry",2}}},
	{"SecondSaddle","Second Saddle","Taming","Rare",{{"Taming",25},{"Strength",10}},"A friend can ride behind you without slowing your horse.","+2% Taming XP, +4 carry weight",{{"XP Taming",2},{"Carry",4}}},
	{"GoodDog","Good Dog","Taming","Rare",{{"Taming",25},{"Willpower",25}},"Raise a dog that follows you and barks at hidden enemies within 30 studs.","+2% Taming XP, +1 health",{{"XP Taming",2},{"Health",1}}},
	{"CarrierBird","Carrier Bird","Taming","Rare",{{"Taming",50},{"Intelligence",25}},"Send an item that weighs up to 2 to any friend by bird. 10 minute cooldown.","+2% Taming XP, +8 mana",{{"XP Taming",2},{"Mana",8}}},
	{"HushNow","Hush Now","Taming","Rare",{{"Taming",50},{"Attunement",25}},"Touch an angry animal and it stops fighting for 20 seconds. It doesn't work on bosses.","+2% Taming XP, +4 mana",{{"XP Taming",2},{"Mana",4}}},
	{"StrongSwimmer","Strong Swimmer","Taming","Rare",{{"Taming",50},{"Endurance",25}},"Your horse can swim, and it jumps 30% further.","+2% Taming XP, +4 stamina",{{"XP Taming",2},{"Stamina",4}}},
	{"Kick","Kick","Taming","Rare",{{"Taming",50},{"Strength",25}},"Your horse kicks when you tell it to, for 12 damage, and pushes the target back 8 studs. 20 second cooldown.","+2% Taming XP, +2 poise",{{"XP Taming",2},{"Poise",2}}},
	{"BirdsEye","Bird's Eye","Taming","Rare",{{"Taming",75},{"Ranged",25}},"Send up a hawk that shows you everyone within 150 studs for 10 seconds. 2 minute cooldown.","+1% Taming XP, +1% ranged damage",{{"XP Taming",1},{"Ranged",1}}},
	{"WarHorse","War Horse","Taming","Rare",{{"Taming",75},{"Endurance",50}},"Your horse takes 40% less damage and never runs from a fight.","+1% Taming XP, +2 stamina",{{"XP Taming",1},{"Stamina",2}}},
	{"RideThemDown","Ride Them Down","Taming","Rare",{{"Taming",75},{"Heavy",50}},"Your horse knocks down anyone it hits at full gallop. 30 second cooldown.","+1% Taming XP, +1% heavy weapon damage",{{"XP Taming",1},{"Heavy",1}}},
	{"LockHand","Lock Hand","Delving","Rare",{{"Delving",25},{"Dexterity",25}},"You can open simple locks without tools.","+2% Delving XP, +4 stamina",{{"XP Delving",2},{"Stamina",4}}},
	{"LooseTile","Loose Tile","Delving","Rare",{{"Delving",25},{"Intelligence",10}},"You see traps within 15 studs, including the snares of other players.","+2% Delving XP, +8 mana",{{"XP Delving",2},{"Mana",8}}},
	{"WayBack","Way Back","Delving","Rare",{{"Delving",50},{"Endurance",25}},"In ruins and caves, a faint thread shows you the way to the exit.","+2% Delving XP, +4 stamina",{{"XP Delving",2},{"Stamina",4}}},
	{"DustOnTheBlade","Dust on the Blade","Delving","Rare",{{"Delving",50},{"Medium",25}},"You deal 10% more damage to the guardians of tombs and ruins.","+2% Delving XP, +1% medium weapon damage",{{"XP Delving",2},{"Medium",1}}},
	{"DigHere","Dig Here","Delving","Rare",{{"Delving",50},{"Strength",25}},"Once every 30 minutes, you see buried treasure within 200 studs.","+2% Delving XP, +2 carry weight",{{"XP Delving",2},{"Carry",2}}},
	{"GoodCopy","Good Copy","Delving","Rare",{{"Delving",50},{"Crafting",25}},"Make a copy of one item you carry. If you die, the copy drops instead of the real one. A copy works once.","+1% Delving XP, +1 health",{{"XP Delving",1},{"Health",1}}},
	{"LongerRope","Longer Rope","Delving","Rare",{{"Delving",75},{"Dexterity",50}},"Your grappling hook reaches 40% further.","+2% Delving XP, +2 stamina",{{"XP Delving",2},{"Stamina",2}}},
	{"OneMoreRelic","One More Relic","Delving","Rare",{{"Delving",75},{"Willpower",50}},"You can wear one more accessory.","+1% Delving XP",{{"XP Delving",1}}},
	{"HammerAndAnvil","Hammer and Anvil","Legendary","Legendary",{{"Heavy",100},{"Strength",75},{"Smithing",93}},"When you break an enemy's guard, their armour counts for 30% less for 8 seconds.","+2% heavy weapon damage",{{"Heavy",2}}},
	{"WhatTheTideOwes","What the Tide Owes","Legendary","Legendary",{{"Attunement",75},{"Willpower",50},{"Fishing",93}},"A blow that would kill you leaves you at 1 health and throws every enemy within 15 studs back. Once per fight.","+2 health",{{"Health",2}}},
	{"TheLongHunt","The Long Hunt","Legendary","Legendary",{{"Light",100},{"Dexterity",75},{"Hunting",95}},"Mark one enemy for 30 seconds. They can't hear you, and your first hit from behind deals 40% more damage. 3 minute cooldown.","+2% light weapon damage",{{"Light",2}}},
	{"HeartOfTheMountain","Heart of the Mountain","Legendary","Legendary",{{"Vigor",100},{"Endurance",75},{"Mining",95}},"Stand still for 1 second and you can't be pushed, staggered or knocked down until you move or attack.","+3 health",{{"Health",3}}},
	{"ItSaidNo","It Said No","Legendary","Legendary",{{"Willpower",100},{"any two jobs",93}},"The first stun, knockdown, fear or grab in each fight has no effect on you.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"TheUnfinishedBlade","The Unfinished Blade","Legendary","Legendary",{{"Medium",100},{"Intelligence",50},{"Smithing",95}},"Forge one sword that is yours alone. Once a week, choose a new trait for it: lighter, heavier, longer, or stronger with magic.","+3% medium weapon damage",{{"Medium",3}}},
	{"TheTableIsSet","The Table Is Set","Legendary","Legendary",{{"Vigor",75},{"Willpower",50},{"Cooking",95}},"Light a fire of truce. For 3 minutes, nobody within 15 studs of it can deal or take damage. Can't be used in a fight. Once a day.","+4 health",{{"Health",4}}},
	{"AQuietPoison","A Quiet Poison","Legendary","Legendary",{{"Light",75},{"Intelligence",75},{"Alchemy",95}},"Your poison does nothing until you press the skill key. Then all of its damage lands within 2 seconds, at 80%.","+2% light weapon damage",{{"Light",2}}},
	{"TheCloakStays","The Cloak Stays","Legendary","Legendary",{{"Dexterity",100},{"Light",75},{"Crafting",95}},"Leave a copy of yourself standing where you were and turn invisible for 2 seconds. 45 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"Keelbreaker","Keelbreaker","Legendary","Legendary",{{"Heavy",100},{"Strength",100},{"Sailing",95}},"Your charged attacks deal triple damage to ships, gates and walls.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"TheCalm","The Calm","Legendary","Legendary",{{"Attunement",100},{"Willpower",50},{"Sailing",93}},"Create a circle 20 studs wide for 6 seconds in which nobody can cast, you included. 90 second cooldown.","+8 mana",{{"Mana",8}}},
	{"OneWhiteArrow","One White Arrow","Legendary","Legendary",{{"Ranged",100},{"Dexterity",50},{"Hunting",95}},"A shot that takes 3 seconds to draw, flies straight at any distance and can't be blocked, only dodged. 2 minute cooldown.","+2% ranged damage",{{"Ranged",2}}},
	{"SomeoneElsesFace","Someone Else's Face","Legendary","Legendary",{{"Willpower",75},{"Intelligence",75},{"Crafting",93}},"Wear the look and name of a player you have met, for 10 minutes or until you attack. Once an hour.","+12 mana",{{"Mana",12}}},
	{"CalledHome","Called Home","Legendary","Legendary",{{"Strength",75},{"Willpower",75},{"Smithing",93}},"If your weapon breaks or leaves your hand, call any weapon you forged and still own to your hand. 2 minute cooldown.","+3 health",{{"Health",3}}},
	{"MoonOnAHook","Moon on a Hook","Legendary","Legendary",{{"Attunement",75},{"Dexterity",50},{"Fishing",95}},"Tie yourself to one enemy with a line of light. For 8 seconds, neither of you can get more than 20 studs away. 60 second cooldown.","+8 mana",{{"Mana",8}}},
	{"WhereTheyFell","Where They Fell","Legendary","Legendary",{{"Attunement",75},{"Vigor",50},{"Alchemy",93}},"When a group member falls, flowers cover 12 studs around them for 10 seconds. Friends inside can't be staggered and revive others twice as fast.","+4% healing received",{{"Healing",4}}},
	{"YouAreWhatYouAte","You Are What You Ate","Legendary","Legendary",{{"Heavy",75},{"Vigor",100},{"Cooking",93}},"A meal also gives you the animal's gift. Hare: 20 stamina. Wolf: 10% resistance to stuns, fear and slows. Bear: 10 poise.","+3 health",{{"Health",3}}},
	{"TwoHandsOneSeal","Two Hands, One Seal","Legendary","Legendary",{{"Medium",75},{"Attunement",75},{"Smithing",95}},"A friend can store one of their spells in your weapon. You release it once, at full power, without spending mana.","+12 mana",{{"Mana",12}}},
	{"TheKindestTheft","The Kindest Theft","Legendary","Legendary",{{"Attunement",75},{"Willpower",75},{"Crafting",95}},"Take one ring crack from another player onto your own ring. Once per character.","+1 health",{{"Health",1}}},
	{"FractureLine","Fracture Line","Legendary","Legendary",{{"Intelligence",100},{"Medium",50},{"Mining",95}},"After 10 seconds of fighting an enemy, a weak point shows on them. Your next heavy hit on it deals 40 extra poise damage. Once per enemy.","+8 mana",{{"Mana",8}}},
	{"HarbourInTheDark","Harbour in the Dark","Legendary","Legendary",{{"Willpower",75},{"Vigor",50},{"Sailing",100}},"While your ship's lantern is lit, your crew gains no dread, and your group sees the ship on the map from anywhere.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"TheBeastKnowsYou","The Beast Knows You","Legendary","Legendary",{{"Willpower",75},{"Strength",50},{"Taming",95}},"Tame one wild animal. It follows you, fights for you, and comes back a day after it falls.","+2 health",{{"Health",2}}},
	{"TheRoadRemembers","The Road Remembers","Legendary","Legendary",{{"Endurance",100},{"Willpower",25},{"any job",93}},"Outside a fight, you and everyone within 20 studs of you sprint without using stamina.","+6 stamina",{{"Stamina",6}}},
	{"EightTrades","Eight Trades","Legendary","Legendary",{{"Intelligence",50},{"any eight jobs",93}},"Once a day, craft any item in the game without knowing its recipe. You still need the materials.","+8 mana, +1 health",{{"Mana",8},{"Health",1}}},
	{"RingOfRoots","Ring of Roots","Legendary","Legendary",{{"Attunement",100},{"Willpower",50},{"Forestry",95}},"Raise roots in a circle 12 studs wide for 5 seconds. They slow enemies inside by 40%. 60 second cooldown.","+8 mana",{{"Mana",8}}},
	{"TheOldestTree","The Oldest Tree","Legendary","Legendary",{{"Vigor",75},{"Endurance",75},{"Forestry",95}},"Plant one great tree. Your group can return to life beside it instead of in a town. You can move it once a week.","+3 health",{{"Health",3}}},
	{"HarvestHome","Harvest Home","Legendary","Legendary",{{"Attunement",75},{"Vigor",75},{"Farming",95}},"Create a field of wheat 20 studs wide for 10 seconds. Friends in it regain 3 health each second. 3 minute cooldown.","+4% healing received",{{"Healing",4}}},
	{"TheLastSeed","The Last Seed","Legendary","Legendary",{{"Willpower",75},{"Intelligence",50},{"Farming",93}},"You can grow every flower in the game on your farm, even the rarest blooms.","+12 mana",{{"Mana",12}}},
	{"AtAFullGallop","At a Full Gallop","Legendary","Legendary",{{"Dexterity",75},{"Endurance",75},{"Taming",93}},"Call your horse in the middle of a fight. It arrives within 2 seconds, and you mount without stopping. 60 second cooldown.","+4 stamina",{{"Stamina",4}}},
	{"AnyDoor","Any Door","Legendary","Legendary",{{"Dexterity",75},{"Willpower",50},{"Delving",95}},"Once a day, open any lock or sealed door in the world.","+6 stamina",{{"Stamina",6}}},
	{"TheStatueWakes","The Statue Wakes","Legendary","Legendary",{{"Intelligence",75},{"Attunement",50},{"Delving",93}},"In a ruin, wake a stone guardian. It fights for you for 60 seconds. 30 minute cooldown.","+8 mana",{{"Mana",8}}},
	{"KingOfEveryRiver","King of Every River","Legendary","Legendary",{{"Endurance",75},{"Strength",50},{"Fishing",95}},"Each region has one named fish. The first time you catch it, you gain 1 health for good, up to 8.","+3 health",{{"Health",3}}},
	{"Counterweight","Counterweight","Legendary","Legendary",{{"Heavy",75},{"Dexterity",100},{"Delving",93}},"Hook a heavy weapon to your grappling rope and swing it in a full circle, 18 studs wide, for one heavy hit on everyone. 45 second cooldown.","+2% heavy weapon damage",{{"Heavy",2}}},
}
local Deck = { List = {}, ById = {} }
for i, r in ipairs(ROWS) do
	local c = { id = r[1], name = r[2], group = r[3], rarity = r[4], asks = r[5], effect = r[6], bonusText = r[7], bonus = r[8], order = i }
	Deck.List[i] = c
	Deck.ById[c.id] = c
end
return Deck
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number of Combat Rating, stats, cards, abilities, jobs and respec. Change balance here, nowhere else.
-- Dependencies: none.
-- Public API: a plain table (see the sections below).

local C = {}

---------------------------------------------------------------------------
-- SAVES
-- The main game and older copies save in "ElysiumProfiles_v1" and cannot read a version 2 save. This file never opens that
-- store. The day the system goes into the main game: set Store to "ElysiumProfiles_v1" THERE. Every save is then converted
-- when it is loaded, and the old one is kept once under the player's key + "_v1".
---------------------------------------------------------------------------
C.Save = { Store = "ElysiumProfiles_Playtest_v2" }

---------------------------------------------------------------------------
-- STATS
---------------------------------------------------------------------------
C.Stats = {
	Order = { "Light", "Medium", "Heavy", "Ranged", "Strength", "Dexterity", "Endurance", "Vigor", "Attunement", "Intelligence", "Willpower" },
	Groups = {
		{ name = "Weapons", stats = { "Light", "Medium", "Heavy", "Ranged" } },
		{ name = "Body", stats = { "Strength", "Dexterity", "Endurance", "Vigor" } },
		{ name = "Mind", stats = { "Attunement", "Intelligence", "Willpower" } },
	},
	-- names other scripts used before this system: they keep working
	Alias = { Magic = "Attunement" },
	Text = {
		Light = "Light weapons deal more damage.",
		Medium = "Medium weapons deal more damage.",
		Heavy = "Heavy weapons deal more damage.",
		Ranged = "Bows deal more damage.",
		Strength = "Heavy and medium weapons hit harder, and you carry more.",
		Dexterity = "Light and medium weapons hit harder, and you run a little faster.",
		Endurance = "More stamina, and you hold your ground.",
		Vigor = "More health, and you carry a little more.",
		Attunement = "Your spells are stronger.",
		Intelligence = "More mana, and it returns faster.",
		Willpower = "It does not say.",
	},
	Soft = 75, -- points above this cost 2 each
	Cap = 100, -- one stat, and only one, may go past this (devotion); points above it cost 3
	Devoted = 150,
	DevotionLimit = 50, -- once devoted, cards asking for more than this in another stat fall asleep
	Marks = { 25, 50, 75, 100, 125 }, -- passing one puts its new cards in the next hand
	-- per point: percent, or units for Health / Stamina / Mana (the bases are 100)
	Per = {
		Class = 0.3, Main = 0.3, Half = 0.15, -- weapon class, its stat, and the two halves of a medium weapon
		FistStrength = 0.36, FistDexterity = 0.24,
		Spell = 0.9, SpellMetal = 0.6, SpellEffect = 0.45, -- spell damage; the magic share of a silver blade; heals and shields
		Health = 0.4, Stamina = 0.5, Mana = 1, ManaReturn = 0.5,
		Carry = 0.25, Run = 0.04, Resist = 0.3,
	},
	Base = { Health = 100, Stamina = 100, Mana = 100 },
	PvPDamage = 0.5, -- damage from stats and cards counts this much against players
	-- who fights with what: weapon class -> the stats that carry its second half
	Support = { Light = { Dexterity = 0.3 }, Medium = { Strength = 0.15, Dexterity = 0.15 }, Heavy = { Strength = 0.3 }, Ranged = { Dexterity = 0.3 } },
}

---------------------------------------------------------------------------
-- COMBAT RATING
-- Time to a rating (design): hours = Linear * (CR - 1) + Square * (CR - 1)^2, so 4.4 h to 50 and 25 h to 150.
-- XP a rating needs = those hours x what a fighter of that rating earns in an hour (XPPerHour, a model:
-- 12 damage per second for 40 % of the hour at 0.4 XP per damage, on creatures worth more as they get harder).
---------------------------------------------------------------------------
C.Rating = {
	Max = 150,
	Hours = { Linear = 0.0517, Square = 0.000783 },
	XPPerHour = { Base = 7000, PerLevel = 200, Max = 19000 },
	StartPoints = 15,
	FreePoints = 1, UsePoints = 2, -- a level gives one point to place and two to what you fought with
	HeldMost = 2, -- waits when everything you used is locked
	CreatureScale = 2 / 3, -- creature levels run to about 100, Combat Rating to 150
	Echo = { From = 75, Bonus = 0.25, Most = 4 }, -- a lost character of this rating speeds up the next ones
}

-- What a deed is worth to the stat behind it. It only decides where the two points go, never how fast you level.
C.Use = {
	Class = 1, Heavy = 0.6, Light = 0.5, -- per XP of a hit: the weapon class, then Strength (heavy blows) or Dexterity (light ones)
	Spell = 1, Taken = 0.4, Stamina = 0.14, Mana = 0.2, -- per XP of a spell; per health lost, stamina and mana spent
	Dodge = 3, GuardBreak = 6, LastQuarter = 0.4, -- a dodge, a guard broken, per health of a foe beaten while under a quarter health
	InFight = 12, -- seconds after trading blows with an enemy of the world that count as a fight
}

---------------------------------------------------------------------------
-- PERK CARDS
---------------------------------------------------------------------------
C.Perks = {
	-- a hand every 5 ratings to 50, then every 10
	Every = 5, Until = 50, Then = 10,
	Hand = 3, FourthAt = 30, FifthAt = 75, -- Willpower
	Weight = { Common = 10, Rare = 7, Legendary = 2 },
	Legendaries = 2,
	FreezeFrom = 20,
	BurnFrom = 40, Burns = 3, MoreBurns = 3, -- the second three come with the fifth card
	Pick = { 75, 150 }, -- at these ratings one hand may be answered with any card you qualify for
	MarkWithin = 3, -- a marked card comes within this many hands once you qualify
	JobMarks = { 25, 50, 75, 93 },
	-- small stat bonuses: how much of each one point buys, and the most points of one kind
	Point = { Health = 1, Stamina = 2, Mana = 4, Poise = 2, Carry = 2, Light = 1, Medium = 1, Heavy = 1, Ranged = 1, Spell = 1, Resist = 2, Healing = 2, StaminaReturn = 2, ManaReturn = 2 },
	PointsMost = 15,
	-- cards whose main effect works in a fight already (their small bonus always does)
	ManaSooner = 0.3, -- Clear Mind, seconds
	WalkItOff = 0.5, TravellersPack = 1.1, DeepLungs = 1.5, IronMantle = 1, BareChest = 15, -- wounds close in half the time, load before you slow down, breath, poise for each piece of plate and without a chestpiece
	Weathered = 0.5, PreyMost = 10,
	Sight = { fill = 0.86, tag = 60, most = 12, step = 0.35, steps = 48, stepSize = 0.7, tone = "rbxasset://sounds/electronicpingshort.wav", volume = 0.18, speed = 0.5, hearEvery = 2.5, hearFar = 40 }, -- what CardClient draws: outlines, names, footprints; the tone of Canary
	OnClient = { "KeepTheSpeed", "SecondHandhold", "TwiceInTheAir", "CloakOnTheWind", "LookTwice", "FalseSeal", "SwimInIron", "SmithsEye", "NightEyes", "LongerLight", "LoyalHorse" }, -- published as Card<id>: the player's own movement asks for them
	Move = { keep = 3, reach = 2, dashes = 1, cloak = 3 }, -- seconds a speed is kept, studs a ledge may be missed by, dashes more, seconds a cloak carries
	LightPurse = { under = 100, more = 1.1, less = 0.95 }, -- combat XP by the gold carried
	-- cards you use yourself, with the card key (CardKeyClient, CardDeeds). wait: seconds until the next time
	Key = "Tab", Pad = "ButtonY", PadNext = "DPadRight", -- by place on the keyboard; on a pad together with the left trigger
	Keyed = {
		PepperInTheEyes = { wait = 30 },
		ComeBackHere = { wait = 0 }, PocketFullOfKnives = { wait = 0.5 }, ShieldThrow = { wait = 12 }, LivingShield = { wait = 25 }, HookAndBlade = { wait = 20 }, RopeAndRider = { wait = 20 },
		LeaveItHanging = { wait = 0 }, BorrowedSpell = { wait = 40 }, TwoHandsOneSeal = { wait = 0 }, SayItAloud = { wait = 120 }, CleanSlate = { wait = 30 }, OldFriend = { wait = 0 },
		SmokeFlower = { wait = 40 }, FireWater = { wait = 30 }, GoodSnare = { wait = 0 }, TheLongHunt = { wait = 180 }, TheCloakStays = { wait = 45 }, TheKindestTheft = { wait = 0 },
		TheCalm = { wait = 90 }, RingOfRoots = { wait = 60 }, HarvestHome = { wait = 180 }, MoonOnAHook = { wait = 60 }, Counterweight = { wait = 45 },
		SafetyLine = { wait = 120 },
		CampHammer = { wait = 5 }, BorrowedEdge = { wait = 10 }, TrophyOnTheWall = { wait = 2 }, Hothouse = { wait = 2 }, Banner = { wait = 120 }, TheTableIsSet = { wait = 5 },
		BattleCry = { wait = 45 }, PointThemOut = { wait = 60 }, UpYouGo = { wait = 8 }, Patchwork = { wait = 30 },
	} :: { [string]: { wait: number } },
	Working = {
		QuickHands = true, QuickerStill = true, ComeBackHere = true, PocketFullOfKnives = true, PommelStrike = true, PastTheLimit = true, DragTheIron = true, LeaveItHanging = true,
		BeltGrab = true, SendThemBack = true, LivingShield = true, HookAndBlade = true, SoftFeet = true, FalseSeal = true, CleanSlate = true, TurnThePage = true, BiteTheTongue = true,
		SayItAloud = true, LookTwice = true, UnderTheGuard = true, TheKnifeSaysIt = true, FallingStar = true, FullLoad = true, RopeAndRider = true, BorrowedSpell = true,
		ShieldThrow = true, LanceArm = true, TurnWithIt = true, OldFriend = true, LateMedicine = true, SmokeFlower = true, FireWater = true, GoodSnare = true,
		TheLongHunt = true, TheCloakStays = true, TheKindestTheft = true, TwoHandsOneSeal = true, TheCalm = true, RingOfRoots = true, HarvestHome = true, MoonOnAHook = true, Counterweight = true,
		NeverAlone = true, BadCompany = true, LastOneUp = true, LoneWolf = true, BattleCry = true, PointThemOut = true, TradingPlaces = true, BehindYou = true, SharedBurden = true, InOneVoice = true, UpYouGo = true,
		CutToFit = true, TwiceFolded = true, FreshFromTheFire = true, RingingSteel = true, SmithsEye = true, LooseRivet = true, BackToTheFire = true, Patchwork = true, HiddenPocket = true, HammerAndAnvil = true, -- GearService, GearCards
		Braced = true, QuietCasting = true, ShortRest = true, WarmCompany = true, Crawl = true, SameWind = true, LieLow = true, QuietPlate = true, QuietRoom = true, -- StanceService, CardEffects
		NoNameForIt = true, HardStareBack = true, SteadyCompany = true, EyesFront = true, NightEyes = true, -- FearService
		LongRoad = true, RunnersHeart = true, TheRoadRemembers = true, ClimbersArms = true, TuckAndRoll = true, ArrowHabit = true, -- StaminaService
		BroadBack = true, WhereTheyFell = true, ReadTheBeast = true, Lecture = true, MinersArm = true, LongerLight = true,
		LoyalHorse = true, Needlework = true, WindUp = true, LetThemFlinch = true, TowerAndGate = true, FollowTheWeight = true, HalfSword = true, DustCloud = true, SlipAway = true, Gone = true, -- FootworkCards
		WarmHands = true, CampHammer = true, BorrowedEdge = true, TrophyOnTheWall = true, Hothouse = true, Banner = true, TheTableIsSet = true, -- CampService
		SmallAppetite = true, IronStomach = true, MeatEater = true, SecondHelping = true, CompanyTable = true, WellSalted = true, GoodMorning = true, BoneBroth = true, -- CookService
		PetalsInThePot = true, PackedLunch = true, TasteItFirst = true, PepperInTheEyes = true, LongTable = true, YouAreWhatYouAte = true,
		SafetyLine = true, FirstAboard = true, SingThemOn = true, UsedToTheDeep = true, SwimInIron = true, WhereItSank = true,
		ToughStart = true, Finisher = true, Grudge = true, LastCrack = true, KnuckleTap = true, Hamstring = true, DrawnIsStruck = true, BleedingEdge = true,
		CloseQuarters = true, OffBalance = true, SevenSmallWounds = true, HeldBack = true, NowhereToRun = true, WideBerth = true, ChangeOfMind = true, SteelRhythm = true,
		TheBind = true, SameAgain = true, OldAcquaintance = true, Riposte = true, AnswerInKind = true, ChangeOfStance = true, LeanOnIt = true, TreeFeller = true,
		Momentum = true, Shieldbreaker = true, SplitTheShield = true, Grip = true, HeavyHitter = true, CrushingWeight = true, ShoulderFirst = true, Untouched = true,
		FreeStep = true, Rooted = true, ThreeStepsBack = true, SecondWind = true, ThirdWind = true, QuickRecovery = true, EmptyLungs = true, NotYet = true,
		MovingWall = true, BloodUp = true, PaidBack = true, SecondBreath = true, Clotting = true, LongGoodbye = true, ClearMind = true, HoldFast = true,
		Unmoved = true, StillUnmoved = true, Again = true, OnlyPushed = true, Spellblade = true, WeightOfTheSwing = true, Duellist = true, WardensStance = true,
		DancingGuard = true, BaitTaken = true, GlassEdge = true, LightPurse = true, NoGuard = true, AllIn = true, SlowToAnger = true, ColdShoulder = true,
		BackOnYourFeet = true, KipUp = true, WrongBeat = true, LastWord = true, WaitForIt = true, NeverRushed = true, ThreeGoodCuts = true, BellRinger = true,
		SlowBlood = true, WhatTheTideOwes = true, HeartOfTheMountain = true, ItSaidNo = true, FractureLine = true, TearFree = true, IronMantle = true, BareChest = true,
		SteadyLight = true, CleanLight = true, Kindling = true, Undertow = true, OffYourFeet = true, SpreadingFire = true, StruckTwice = true, FireWithFire = true,
		BorrowTheRain = true, GlassShield = true, UnfinishedSign = true, SecondSignature = true, RingOfSigns = true, RunningOver = true, TrainOfThought = true, WalkingWord = true,
		PayInRed = true, Overdraw = true, OneSong = true, BurningLow = true, ShorterBreath = true, CutTheWord = true, LightningInTheHeel = true, BurnItShut = true,
		WalkItOff = true, TravellersPack = true, DeepLungs = true,
		FieldDressing = true, SteadyHands = true, BeneathYou = true, ThickSkin = true, ScarTissue = true, StubbornBones = true, Weathered = true, LoudHeart = true,
		StareItDown = true, FieldButcher = true, KnowYourPrey = true, WarmShapes = true, OffTheWall = true, EmptySaddle = true, KeepTheSpeed = true, SecondHandhold = true,
		TwiceInTheAir = true, CloakOnTheWind = true, TheMeasure = true, QuickSwap = true, LetItFall = true, Aftershock = true, RedIron = true, StoneSense = true,
		StrikeTheSeam = true, Canary = true, BattleReader = true, LongGame = true, MarginNotes = true, ToldYouSo = true, RedThread = true, FollowTheRed = true,
	} :: { [string]: boolean },
}

---------------------------------------------------------------------------
-- ABILITIES
---------------------------------------------------------------------------
C.Abilities = {
	First = 2, Every = 12, Last = 144, -- draws at Combat Rating 2, then 12, 24 ... 144
	Hand = 3, FirstAsks = 5, -- the first hand ignores requirements up to this
	SecondSchool = 60, -- Attunement
	LevelEvery = 20, Levels = 5,
	Schools = { Fire = true, Storm = true, Sea = true, Holy = true, Blood = true, Nature = true, Death = true, Force = true, Ash = true },
	Open = { Mend = true }, -- taught to every school
	Slots = { "CU", "CU", "CU", "M", "S", "CUMS" },
	SlotNames = { "Combat", "Combat", "Combat", "Movement", "Support", "Any" },
	KindNames = { C = "Combat", M = "Movement", S = "Support", U = "Special" },
	Castable = {} :: { [string]: boolean }, -- abilities that can already be used (filled below)
	Cast = { -- seconds and studs unless it says otherwise
		Least = 0.3, Full = 0.9, HoldFor = 2, Perfect = 0.12, PerfectSaves = 0.25, -- a spell: earliest release, fully charged, how long it can be kept, releasing on the ring
		SetBack = 0.3, DropCost = 10, -- a light hit; the stamina it costs to give up a charge
		ChargeWalk = 0.7, SignWalk = 0.5, BlowWalk = 0.4, -- shares of walk speed
		WaitSpell = 1.2, WaitBlow = 0.35, -- how long a key pressed during a swing or a dodge is kept
		ParryFrames = 10, ParryFramesNext = 8, -- agreed with the combat thread: 0.17 s, and 0.13 s for the later blows of one ability
		Near = 12, ReachSpeed = 20, LongerMost = 0.5, BackAfter = 0.6, -- a parried caster this near is held until the parrier can reach them; from further away a thrown spell flies back
		Stay = 0.25, MissedGrab = 0.8, GrabAgain = 8, StaggerPoise = 22,
		Aim = 0.7, Body = 1.5, Tall = 8, Follow = 1.25, -- how straight you must look (dot), a body's radius, height of what hits around a point, how far past its range a thrown thing still arrives (factor)
		FriendAfter = 30, Remember = 12, PerLevel = 0.08, GodlessTakes = 0.8,
		Shields = { Gladius = true, Hoplite = true, VikingAxe = true }, -- weapons whose guard is a shield
		Cards = { -- what perk cards do to spells
			OffYourFeet = 0.5, Undertow = 6, UnfinishedSign = { within = 4, less = 0.3 }, SecondSignature = 0.15, BorrowTheRain = 0.15, RingOfSigns = { most = 5, each = 0.04 },
			GlassShield = { damage = 10, studs = 8 }, RunningOver = 10, TrainOfThought = 20, PayInRed = { below = 0.4, health = 5 }, Overdraw = 2, -- mana for one health
			OneSong = { cost = 0.4, cooldown = 0.3 }, BurningLow = { more = 0.15, less = 0.05 }, ShorterBreath = 1, CutTheWord = 3,
			LightningInTheHeel = { within = 3, damage = 8, studs = 3 }, BurnItShut = 5,
		},
		ShowRange = 160, MostZones = 40, Slowly = 0.1, Requests = 12, RequestsPerSecond = 8,
	},
	Keys = { "Z", "V", "G", "LeftAlt", "X", "U" }, -- by place on the keyboard (C slides, Y throws the hook). X stays Mend while the support slot is empty
	Pads = { "ButtonX", "ButtonB", "ButtonR1", "ButtonA", "ButtonR3", "ButtonL1" }, -- together with the left trigger; R3 alone
	PadNames = { "LT X", "LT B", "LT RB", "LT A", "R3", "LT LB" },
}

---------------------------------------------------------------------------
-- JOBS (shared by all characters of a player)
---------------------------------------------------------------------------
C.Jobs = {
	Live = { Mining = true, Smithing = true, Hunting = true, Crafting = true, Alchemy = true, Sailing = true, Cooking = true }, -- the jobs that give XP today; only their cards are in the deck
	Max = 100,
	Echoes = 4,
	-- the job perks that do something today (JobPerkService); the screens say "Comes later" on every other one
	Working = {
		["Good Basket"] = true, ["Follow the Vein"] = true, ["First Light"] = true,
		["Warm Hammer"] = true, ["Full Furnace"] = true, ["Coal Saver"] = true, ["Steady Grade"] = true,
		["Nothing Wasted"] = true, ["Light Bundle"] = true,
		["Many Hands"] = true, ["Never Empty"] = true,
		["Tool Maker"] = true, ["Signature"] = true, ["Nothing Lost"] = true, ["Straight Seam"] = true, ["Made to Measure"] = true, -- GearService
		["Gentle Fingers"] = true, ["Regrowth"] = true, ["Garden of One"] = true,
		["Trim Sails"] = true, ["Good Pay"] = true, ["Slow Breath"] = true, ["Sharp Glass"] = true, ["Lift Bag"] = true, ["Pearl Hand"] = true, ["Wreck Rights"] = true,
		["One Pot"] = true, ["Any Fire"] = true, ["Smoke House"] = true, ["Leftovers"] = true, ["Never Burnt"] = true, ["Home Fire"] = true, -- CookService, CampService
	},
	OnClient = { ["Sharp Glass"] = { "SharpGlass", "SharpGlass" }, ["Good Pay"] = { "GoodPay", "GoodPay" } }, -- published as a player attribute with a number of Sailing below: the player's own screen asks
	Sailing = { -- SailingJob. XP is meant to reach level 100 in about 80 hours
		Ships = { 1, 15, 35, 55, 75 }, Depths = { 1, 20, 45, 70 }, -- the levels from which a ship of that tier, or water that deep, teaches its full worth
		Voyage = { 0.12, 0.25, 0.55, 1.05, 2.4 }, -- XP for each stud between two piers, by the ship's tier
		VoyageFrom = 1500, Rough = 0.5, Serve = 30, -- studs; deep water and night add up to this share; seconds aboard before a hand has a part
		Sunk = { 400, 1500, 5000, 10000, 18000 }, Beast = { 1500, 4000, 9000, 16000, 25000 }, -- a ship sunk, a leviathan slain
		Again = 0.75, Least = 0.2, Rest = 7200, -- the same class pays this share less each time, never under Least, until Rest seconds without one
		Finds = { 120, 450, 1200, 2600 }, Page = 300, -- one find, by depth; a new harbour or a new sea
		TrimSails = 1.1, GoodPay = 0.8, SlowBreath = 1.15, SharpGlass = 1.25,
		LiftBag = { weight = 6, full = 0.9 }, -- finds this heavy go up by themselves, and everything that floats once the pack is this full
		PearlHand = { chance = 1 / 8, shells = { clam = "SeaPearl", dark_clam = "BlackPearl" } },
		SingThemOn = 0.6, FirstAboard = { time = 6, less = 0.1, every = 20 }, Rope = 60, UsedToTheDeep = 1.3, WhereItSank = 300,
		Look = 5, LookEvery = 5, -- seconds between two looks for wrecks (a swimmer), beats between two (a ship)
		Wrecks = { iron = true, oak = true, copper = true, cask = true, bell = true, chest = true }, -- a site with one of these is a wreck
		MarkFor = 1200, MarkNear = 60, -- seconds the mark of Wreck Rights stays, studs at which it goes
	},
	Day = 86400, -- seconds in "once a day"; a day starts at midnight UTC
	Perks = {
		OreWeight = 0.85, GameWeight = 0.75, MealWeight = 0.5, -- Good Basket; Light Bundle; the card Well Salted
		CritOre = 1, -- Double Strike: ore for each critical hit
		FurnaceTime = 0.7, Coal = 0.25, -- Full Furnace; Coal Saver: chance to get each piece of coal back
		BandagesAtOnce = 5, FreeKinds = { Bandages = true, Bags = true }, -- Many Hands; Never Empty: recipe categories
		PickTwice = 0.2, PickAgain = 2, Regrow = 0.7, -- Gentle Fingers: chance, seconds until it stands again; Regrowth
		SeamReach = 7, SeenVeins = 6, -- Strike the Seam (studs), Stone Sense (outlines at once)
		VeinShown = 90, VeinNear = 14, -- Follow the Vein: seconds the mark stays, studs at which it goes
	},
}

---------------------------------------------------------------------------
-- RESPEC
---------------------------------------------------------------------------
C.Respec = {
	Points = 10, -- given back at a time
	GoldBase = 20, GoldPerRating = 4,
	-- parts tagged with this are the shrines; while the world has none, it works anywhere out of a fight
	ShrineTag = "RespecShrine", Range = 14,
}

-- the same list as AbilityDeeds (tests compare them)
for id in string.gmatch([[
	EmberBolt TongueOfFire BurntPath HotEdge ItFollowsYou Backdraft SwallowFire Kiln NothingLeftToBurn HangingBolt StaticStep ThirdStrike GroundingPin Fork Clap
	EyeOfTheStorm LateVerdict BurstMain Breaker RideTheSwell SaltInTheWound DeepWater SeaWall Squeeze ThreeFathoms TheSeaStandsUp Mend FirstLink StandHere Hoist
	BoundTogether Smite VowOfPeace FourChains PulledApart RedLash CallItBack OpenVein Scab Leash RedMist SharedWound RedRain EveryDrop PetalCut Briar OnTheWind Pollen
	WaitingBud TurnOfTheSeason RingOfPetals ThousandSmallCuts TheWholeMeadow BlackSplinter ComeApart DeadGround NotQuiteHere Rust BorrowedTime Unravel OldWound TheLastBound
	Shove Aegis GatherStones LongStep Heavier Lift StonesThrow ReturnToSender Down MountainOnYourBack GreyTouch CloakOfAsh WhyGoOn Dull WeightOfYears LongSorrow Colourless
	Viper HeelCut CutTheBreath ReverseGrip RoundTheSide EmptySleeve ThroughAndOut RainOfPoints OneThinLine LongThrust WheelCut BeatAside PassingStep HighGuard Moulinet
	HiltAndEdge ChooseYourEnding EveningCut FellingBlow LowSweep NotMoving DragAndRun SplitTheGround GraveDigger GuardCrusher HammerFall WorldSplitter BodyBlow BullRush
	OneTwoBreak RollWithIt Headbutt Haymaker LiverShot ClinchAndKnee IronJaw FlyingKnee HundredFists LightsOut HipThrow AnklePick CatchTheWrist Suplex ChokeHold
	WallMeetsFace SwingRound FromTheTop Piledriver ThrowTheWorld LongChain ZeroDistance CutTheSpell LeaveItIn KickOffTheAir WhereItWillBe ReelIn JustStrength EveryStepCounts
	EverythingIHave Stomp NearestThing WarShout BreakLoose Overpower ShakeTheEarth SideStep CartwheelKick WallSpring SpinningHeel Flicker PlantYourFeet ShoulderCheck Outlast
	RollingStone Shell Unstoppable Grit ReturnTheFavour WalkThroughIt SecondHeart TooStubborn NameTheWeakness SnareSeal CalledShot MirrorLesson StartOver SteelGaze
	SteadyBreath Refuse GetUp HeavyPresence NotYours BladeAndWord ThrownSign FallingMountain Duel BattleMedic CounterTackle FeatherAndStone SmokeAndTeeth
]], "%a+") do C.Abilities.Castable[id] = true end

-- Paper Cuts asks the limbs for a better chance: only where the limb rules that know it are in the place
do
	local ok, limb = pcall(function(): any return (require :: any)((game:GetService("ReplicatedStorage") :: any).LimbData) end)
	if ok and type(limb) == "table" and limb.woundChance then C.Perks.Working.PaperCuts = true end
end

-- groups of players. Two choices of the game's owner: how many, and how much a blow between friends does
C.Groups = {
	Most = 8,
	Share = { two = 0.25, full = 1 }, -- of damage, poise and wounds: this much in a group of two, in even steps up to a group of Most
	Invite = { time = 30, every = 2, again = 20 }, -- seconds an invitation stands, between two invitations, before the same player can be asked again
	Near = 100, -- studs: players this close stand first in the list
}

return C
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionAdmin', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the "Fighter" tab of the F2 admin menu: Combat Rating, stats, points, hands, every perk card, every ability, jobs' choices and Echoes.
-- Dependencies: ProgressionRules (decks and stats), the menu's own building blocks (handed in by AdminClient). The server checks and does everything (ProgressionService.admin).
-- Public API: build(parts).

local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local C = R.C
local B = require(script.Parent:WaitForChild("BodyConfig")) :: any
local UI = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumUI")) :: any

local SHOWN = 24 -- list rows on screen at once

local M = {}

-- parts: { player, list (scrolling frame), row, textBox, label, call, heading }
function M.build(parts: any)
	local player, list, row, textBox = parts.player, parts.list, parts.row, parts.textBox
	local order = 0
	local function nextO(): number order += 1 return order end
	local function ask(op: string, a: any?) return parts.call("Stats", "fighter", { op = op, a = a or {} }) end

	local function number(name: string, note: string, least: number, most: number, read: () -> number, attr: string?, op: string, id: string?)
		local function set(n: number) ask(op, { id = id, level = math.clamp(n, least, most) }) end
		local buttons = {}
		for _, step in ipairs({ -10, -1, 1, 10 }) do
			table.insert(buttons, { text = (step > 0 and "+" or "") .. step, width = 48, onClick = function() set(read() + step) end })
		end
		local r = row(list, name, nil, note, buttons, nextO())
		local box = textBox(r, tostring(least), 60, tostring(read()))
		box.AnchorPoint = Vector2.new(1, 0.5)
		box.Position = UDim2.new(1, -228, 0.5, 0)
		box.FocusLost:Connect(function()
			local n = tonumber(box.Text)
			if n and math.floor(n) ~= read() then set(math.floor(n)) end
			box.Text = tostring(read())
		end)
		if attr then
			player:GetAttributeChangedSignal(attr):Connect(function() if not box:IsFocused() then box.Text = tostring(read()) end end)
		end
	end

	row(list, "Everything at once", nil, "RATING AND ALL STATS", {
		{ text = "New fighter", width = 110, onClick = function() ask("reset") end },
		{ text = "All to 100", width = 100, variant = "primary", onClick = function() ask("all", { max = true }) end },
	}, nextO())
	number("Combat Rating", "1 TO " .. C.Rating.Max .. ". ITS POINTS ARE THERE TO PLACE", 1, C.Rating.Max, function() return player:GetAttribute("CombatRating") or 1 end, "CombatRating", "rating")
	local gifts = {}
	for _, n in ipairs({ 100, 1000, 10000 }) do table.insert(gifts, { text = "+" .. n, width = 70, onClick = function() ask("xp", { level = n }) end }) end
	row(list, "Combat XP", nil, "AS IF WON IN A FIGHT", gifts, nextO())
	local points = {}
	for _, n in ipairs({ 0, 10, 50, 200 }) do table.insert(points, { text = tostring(n), width = 48, onClick = function() ask("points", { level = n }) end }) end
	row(list, "Points to place", nil, "SETS HOW MANY ARE WAITING", points, nextO())

	parts.heading("Stats", nextO())
	for _, id in ipairs(C.Stats.Order) do
		number(id, "0 TO " .. C.Stats.Devoted .. ", ANY MIX", 0, C.Stats.Devoted, function()
			local v = player:GetAttribute(id .. "Level") or 1
			return v <= 1 and 0 or v
		end, id .. "Level", "stat", id)
	end

	parts.heading("Cards, abilities, jobs", nextO())
	row(list, "Deal a hand", nil, "FROM WHAT YOUR STATS AND JOBS ALLOW", {
		{ text = "Abilities", width = 90, onClick = function() ask("abilityHand") end },
		{ text = "Perk cards", width = 100, variant = "primary", onClick = function() ask("hand") end },
	}, nextO())
	row(list, "Burns and picks", nil, "BURNED CARDS COME BACK TOO", { { text = "Refill", width = 80, onClick = function() ask("refill") end } }, nextO())
	row(list, "Job perks", nil, "CHOOSE THEM AGAIN", { { text = "Clear", width = 80, onClick = function() ask("jobPerks") end } }, nextO())
	local echoes = {}
	for n = 0, C.Rating.Echo.Most do table.insert(echoes, { text = tostring(n), width = 40, onClick = function() ask("echoes", { level = n }) end }) end
	row(list, "Group", nil, "THE NEAREST DUMMY OR CREATURE JOINS YOU, UP TO " .. C.Groups.Most, {
		{ text = "Joins", width = 70, onClick = function() ask("group", { how = "dummy" }) end },
		{ text = "Leave", width = 70, onClick = function() ask("group", { how = "leave" }) end },
	}, nextO())
	row(list, "Gear", nil, "THE WEAPON IN YOUR HAND BEARS YOUR MARK; WEAR FOR ALL YOU CARRY AND WEAR", {
		{ text = "My mark", width = 84, onClick = function() ask("gear", { how = "mark" }) end },
		{ text = "Worn 80%", width = 90, onClick = function() ask("gear", { how = "wear" }) end },
		{ text = "Whole", width = 70, onClick = function() ask("gear", { how = "mend" }) end },
	}, nextO())
	row(list, "Body", nil, "LIE DOWN TO CRAWL WITH THE CARD CRAWL; STAND FIRM AGAINST FEAR WITH YOUR GUARD UP", {
		{ text = "Down", width = 64, onClick = function() ask("body", { how = "down" }) end },
		{ text = "Frighten", width = 84, onClick = function() ask("body", { how = "fear" }) end },
		{ text = "Dazzle", width = 72, onClick = function() ask("body", { how = "bright" }) end },
		{ text = "Darken", width = 76, onClick = function() ask("body", { how = "dark" }) end },
		{ text = "Fall 60", width = 74, onClick = function() ask("body", { how = "fall" }) end },
	}, nextO())
	row(list, "Fallen", nil, "THE NEAREST OF YOUR GROUP GOES DOWN", {
		{ text = "Friend down", width = 110, onClick = function() ask("fallen", {}) end },
	}, nextO())
	row(list, "Creature", nil, "HEALTH, WEAKNESS AND RESISTANCE OF THE NEAREST ONE", {
		{ text = "Read", width = 70, onClick = function() ask("beast", {}) end },
	}, nextO())
	row(list, "Camp", nil, "A FIRE IN FRONT OF YOU, WITHOUT COAL", {
		{ text = "Light", width = 70, onClick = function() ask("camp", {}) end },
	}, nextO())
	row(list, "Cooking", nil, "MEAT, BONES AND FLOWERS FOR THE POT", {
		{ text = "Give", width = 70, onClick = function() ask("cook", {}) end },
	}, nextO())
	row(list, "Echoes", nil, "LOST LIVES THAT SPEED UP THIS ONE", echoes, nextO())

	-- stamina, falls, crouching and fear, tried out while playing
	parts.heading("Pieces to switch off", nextO())
	for _, t in ipairs(B.Tune) do
		if not t.switch then continue end
		local id = t.id
		local function read(): string return B.value(id) == 1 and "ON" or "OFF" end
		local r = row(list, t.name, nil, t.note, {
			{ text = "On", width = 56, onClick = function() ask("tune", { id = id, level = 1 }) end },
			{ text = "Off", width = 56, onClick = function() ask("tune", { id = id, level = 0 }) end },
		}, nextO())
		local state = UI.text("Small", read(), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -136, 0.5, 0), Size = UDim2.fromOffset(40, 18), TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
		B.Changed(id, function() state.Text = read() end)
	end
	parts.heading("Body numbers", nextO())
	for _, t in ipairs(B.Tune) do
		if t.switch then continue end
		local id = t.id
		local function set(n: number?) ask("tune", { id = id, level = n }) end
		local r = row(list, t.name, nil, t.note, {
			{ text = "-", width = 44, onClick = function() set(B.value(id) - t.step) end },
			{ text = "+", width = 44, onClick = function() set(B.value(id) + t.step) end },
			{ text = "As built", width = 84, onClick = function() set(nil) end },
		}, nextO())
		local function read(): string return ("%g"):format(B.value(id)) end
		local box = textBox(r, tostring(t.least), 60, read())
		box.AnchorPoint = Vector2.new(1, 0.5)
		box.Position = UDim2.new(1, -228, 0.5, 0)
		box.FocusLost:Connect(function()
			local n = tonumber(box.Text)
			if n and n ~= B.value(id) then set(n) end
			box.Text = read()
		end)
		B.Changed(id, function() if not box:IsFocused() then box.Text = read() end end)
	end

	-- every card and ability, found by name
	local finder = row(list, "Find a card or ability", nil, "NAME, GROUP OR RARITY. GIVE AND TAKE", {}, nextO())
	local box = textBox(finder, "Type a name", 240, "")
	box.AnchorPoint = Vector2.new(1, 0.5)
	box.Position = UDim2.new(1, -8, 0.5, 0)
	local all: { any } = {}
	for _, c in ipairs(R.Perks.List) do table.insert(all, { op = "perk", id = c.id, name = c.name, note = ("CARD · %s · %s"):format(c.group, c.rarity) }) end
	for _, a in ipairs(R.Abilities.List) do table.insert(all, { op = "ability", id = a.id, name = a.name, note = ("ABILITY · %s"):format(a.group) }) end
	for _, e in ipairs(all) do e.find = (e.name .. " " .. e.note):lower() end
	local shown: { GuiObject } = {}
	local first = order
	local function search()
		for _, r in ipairs(shown) do r:Destroy() end
		table.clear(shown)
		local want = box.Text:lower()
		for _, e in ipairs(all) do
			if #shown >= SHOWN then break end
			if want == "" or e.find:find(want, 1, true) then
				table.insert(shown, row(list, e.name, nil, e.note:upper(), { { text = "Give / take", width = 100, onClick = function() ask(e.op, { id = e.id }) end } }, first + 1 + #shown))
			end
		end
	end
	box:GetPropertyChangedSignal("Text"):Connect(search)
	search()
end

return M
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
		f.hum.WalkSpeed = 0
	elseif f.blocking then
]=], [=[
		f.hum.WalkSpeed = s == "downed" and card("crawl", 0, f) or 0 -- [ElysiumBody]
	elseif f.blocking then
]=] }, { [=[
	send("React", f.char, "downed", CFG.DownedTime)
	after(f, CFG.DownedTime, function()
]=], [=[
	local lies = card("downTime", CFG.DownedTime, f, CFG.DownedTime) -- [ElysiumBody]
	send("React", f.char, "downed", lies)
	after(f, lies, function()
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.CreatureService', hunks = { { [=[
		if far < least then best, least = player.Character, far end
]=], [=[
		local seen = far / (player.Character and tonumber(player.Character:GetAttribute("Notice")) or 1) -- [ElysiumBody] who crouches is noticed later
		if far < least and seen < within then best, least = player.Character, far end
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.HuntingService', hunks = { { [=[
		if d < radius and (not bd or d < bd) and not (st and cowed(st, r)) then best, bd = r, d end
]=], [=[
		local char = r.root.Parent -- [ElysiumBody] who crouches is noticed later
		local seen = d / (char and tonumber(char:GetAttribute("NoticeWild")) or 1)
		if seen < radius and (not bd or d < bd) and not (st and cowed(st, r)) then best, bd = r, d end
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
		shown, roll, yaw, cdrop = CLIPS.blendApply(r, src, roll, yaw, cdrop, t)
]=], [=[
		shown, roll, yaw, cdrop = CLIPS.blendApply(r, src, roll, yaw, cdrop, t)
		cdrop += STANCES.sink(char, dt, root and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude or 0) -- [ElysiumBody]
]=] }, { [=[
			joint.Transform = LAYERS.apply(char, key, joint, result) -- [ElysiumFight]
]=], [=[
			joint.Transform = LAYERS.apply(char, key, joint, STANCES.apply(char, key, joint, result)) -- [ElysiumFight] [ElysiumBody]
]=] }, { [=[
RunService.PreSimulation:Connect(function(dt)
	local t = clock()
	for char, r in pairs(rigs) do
]=], [=[
local STANCES = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("StancePoses")) -- [ElysiumBody]
RunService.PreSimulation:Connect(function(dt)
	local t = clock()
	for char, r in pairs(rigs) do
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.MountServer', hunks = { { [=[
		if hp < last and hp > 0 and stats.guard > 0 then
			local back = (last - hp) * stats.guard
]=], [=[
		local guard = stats.guard + (player:GetAttribute("CardLoyalHorse") and 0.25 or 0) -- [ElysiumBody] Loyal Horse
		if hp < last and hp > 0 and guard > 0 then
			local back = (last - hp) * math.min(0.8, guard)
]=] }, { [=[
		resting[h.id] = os.clock() + 45
		stableEvent:FireClient(player, "Notice", ("%s is down. It needs 45 seconds of rest."):format(h.name))
]=], [=[
		local rest = player:GetAttribute("CardLoyalHorse") and 22.5 or 45 -- [ElysiumBody]
		resting[h.id] = os.clock() + rest
		stableEvent:FireClient(player, "Notice", ("%s is down. It needs %d seconds of rest."):format(h.name, math.ceil(rest)))
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MenuClient', hunks = { { [=[
	elseif input.KeyCode == Enum.KeyCode.DPadDown then
		togglePause()]=], [=[
	elseif input.KeyCode == Enum.KeyCode.DPadDown and not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then -- [ElysiumBody] with LT it is the lamp
		togglePause()]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MineView', hunks = { { [=[
local function handLamp(on: boolean)
]=], [=[
local BODY = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any -- [ElysiumBody] others see the lamp too, and the server knows who has light
local lampAsk = 0
local function tellLamp(lit: boolean)
	local char = player.Character
	if not char or BODY.value("LampOn") ~= 1 or os.clock() < lampAsk or (char:GetAttribute("Lamp") == true) == lit or char:GetAttribute("Swim") then return end
	lampAsk = os.clock() + 0.7
	task.spawn(pcall, function() (ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction):InvokeServer("stance", { want = lit and "lampOn" or "lampOff" }) end)
end
local function handLamp(on: boolean)
]=] }, { [=[
		local h = hand :: PointLight
]=], [=[
		local h = hand :: PointLight
		h.Range = G.Light.Hand.range * (player:GetAttribute("CardLongerLight") and BODY.Lamp.longer or 1) -- [ElysiumBody] Longer Light
		tellLamp(not lampOut)
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
		{ text = "Vault: sprint at a low edge",]=], [=[
		{ text = "Crouch: tap while you stand or walk. Sit down: hold. (Gamepad: with LT)", kb = { K.C }, pad = { K.DPadLeft } }, -- [ElysiumBody]
		{ text = "Vault: sprint at a low edge",]=] }, { [=[
		{ text = "Crouch: tap while you stand or walk. Sit down: hold. (Gamepad: with LT)", kb = { K.C }, pad = { K.DPadLeft } }, -- [ElysiumBody]
]=], [=[
		{ text = "Light your lamp or put it out, in the dark. (Gamepad: with LT)", kb = { K.L }, pad = { K.DPadDown } }, -- [ElysiumBody]
		{ text = "Raise the fallen of your group: hold. Or carry them; crouch puts them down", kb = { K.E, K.G }, pad = { K.ButtonX, K.ButtonY } }, -- [ElysiumBody]
		{ text = "Crouch: tap while you stand or walk. Sit down: hold. (Gamepad: with LT)", kb = { K.C }, pad = { K.DPadLeft } }, -- [ElysiumBody]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillConfig', hunks = { { [=[
	Order = { "Hunting", "Alchemy", "Sailing" },]=], [=[
	Order = { "Hunting", "Alchemy", "Sailing", "Cooking" },]=] }, { [=[
Sailing = "Sailing" },]=], [=[
Sailing = "Sailing", Cooking = "Cooking" },]=] }, { [=[
Hunting = 1.3, Alchemy = 1.3 },]=], [=[
Hunting = 1.3, Alchemy = 1.3, Cooking = 1.3 },]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillData', hunks = { { [=[
	for id, def in pairs(Items) do rawset(itemTable, id, def) end
]=], [=[
	for id, def in pairs(Items) do rawset(itemTable, id, def) end
	local COOK = require(Skills.Parent:WaitForChild("Progression"):WaitForChild("CookConfig")) -- [ElysiumCook]
	COOK.install(itemTable) -- [ElysiumCook]
]=] }, { [=[
				CD.Items[id] = CD.Items[id] or Items[id]
			end
]=], [=[
				CD.Items[id] = CD.Items[id] or Items[id]
			end
			COOK.install(CD.Items, CD.C.ByProducts) -- [ElysiumCook]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumUI', hunks = { { [=[
function SHAPE.bar(m, c)
]=], [=[
-- [ElysiumCook] meals. Each animal has its own roast: a leg of hare, a whole grouse, a rack of venison, a tied ham of boar, wolf on a stick, a thick rib of bear; the other ways show that roast in their own dish
local CLAY, BONE, CRUMB = hex("#8A6A50"), hex("#E3D8C0"), hex("#C9A36A")
local ROOT, HERB, BLACK, PETAL = hex("#C07B3E"), hex("#7E9150"), Color3.new(0, 0, 0), UI.Rarity.rare
local function egg(m, size, cf, color) -- a ball part is always round; the mesh lets it be long or flat
	local p = mk(m, size, cf, color)
	local s = Instance.new("SpecialMesh")
	s.MeshType = Enum.MeshType.Sphere
	s.Parent = p
	return p
end
local function bone(m, at, long, thick)
	mk(m, V3(long, thick, thick), at, BONE, Enum.Material.SmoothPlastic, "Cylinder")
	for _, z in ipairs({ -1, 1 }) do egg(m, V3(thick * 1.5, thick * 1.5, thick * 1.3), at * CF(long / 2, 0, z * thick * 0.5), BONE) end
end
local function sprig(m, at, n, s)
	for i = 1, n do egg(m, V3(0.34 * s, 0.07 * s, 0.15 * s), at * CF(0.16 * s * i, 0, 0) * ANG(0, rad(i % 2 == 0 and 48 or -48), rad(12)) * CF(0.13 * s, 0, 0), HERB:Lerp(BONE, 0.12 * (i % 3))) end
	mk(m, V3(0.18 * s * n, 0.05 * s, 0.05 * s), at * CF(0.09 * s * n, 0, 0), HERB:Lerp(BLACK, 0.3), nil, "Cylinder")
end
-- at: the middle; s: how large; c: the browned skin
local ROASTS = {}
function ROASTS.hare(m, at, s, c) -- a hind leg, torn off: thick above, thin below, the bone out
	egg(m, V3(1.15, 0.8, 0.72) * s, at * CF(-0.32 * s, 0, 0) * ANG(0, 0, rad(-14)), c)
	egg(m, V3(0.8, 0.5, 0.48) * s, at * CF(0.28 * s, 0.1 * s, 0) * ANG(0, 0, rad(16)), c:Lerp(BLACK, 0.1))
	egg(m, V3(0.34, 0.56, 0.5) * s, at * CF(-0.84 * s, -0.1 * s, 0) * ANG(0, 0, rad(-14)), c:Lerp(BONE, 0.45)) -- where it was torn: pale
	for i = -1, 1 do egg(m, V3(0.12, 0.05, 0.62) * s, at * CF((-0.34 + i * 0.25) * s, (0.37 - 0.04 * i * i) * s, 0.02 * s) * ANG(0, rad(18), rad(-14)), c:Lerp(BLACK, 0.4)) end
	bone(m, at * CF(0.82 * s, 0.27 * s, 0) * ANG(0, 0, rad(18)), 0.55 * s, 0.13 * s)
end
function ROASTS.grouse(m, at, s, c) -- the whole bird on its back, the legs up, a wing at each side
	egg(m, V3(1.25, 0.86, 1.02) * s, at, c)
	egg(m, V3(0.9, 0.5, 0.78) * s, at * CF(-0.24 * s, 0.22 * s, 0) * ANG(0, 0, rad(12)), c:Lerp(BONE, 0.1))
	for _, z in ipairs({ -1, 1 }) do
		egg(m, V3(0.66, 0.4, 0.36) * s, at * CF(0.42 * s, 0.18 * s, z * 0.4 * s) * ANG(0, rad(z * 14), rad(38)), c:Lerp(BLACK, 0.12))
		bone(m, at * CF(0.76 * s, 0.47 * s, z * 0.46 * s) * ANG(0, rad(z * 14), rad(38)), 0.4 * s, 0.1 * s)
		egg(m, V3(0.56, 0.17, 0.28) * s, at * CF(-0.24 * s, 0, z * 0.53 * s) * ANG(rad(z * 24), rad(z * -14), 0), c:Lerp(BLACK, 0.26))
	end
end
function ROASTS.deer(m, at, s, c) -- a rack: five ribs, the crust dark on the back of it
	for i = -2, 2 do
		local r = at * ANG(0, rad(i * 7), 0) * CF(i * 0.3 * s, 0, 0)
		egg(m, V3(0.44, 0.74, 0.66) * s, r * CF(0, -0.14 * s, 0), c:Lerp(BLACK, 0.06 * (i % 2)))
		egg(m, V3(0.4, 0.3, 0.6) * s, r * CF(0, 0.1 * s, -0.1 * s), c:Lerp(BLACK, 0.36))
		bone(m, r * CF(0, 0.52 * s, 0.13 * s) * ANG(rad(16), 0, rad(90)), 0.66 * s, 0.1 * s)
	end
	egg(m, V3(0.1, 0.44, 0.42) * s, at * ANG(0, rad(-14), 0) * CF(-0.82 * s, -0.14 * s, 0), c:Lerp(BONE, 0.4))
end
function ROASTS.boar(m, at, s, c) -- a ham, scored crosswise, tied
	egg(m, V3(1.35, 0.98, 1) * s, at * CF(-0.15 * s, 0, 0), c)
	egg(m, V3(0.66, 0.62, 0.62) * s, at * CF(0.55 * s, 0.05 * s, 0), c:Lerp(BLACK, 0.1))
	for i = -2, 2 do egg(m, V3(0.06, 1.01 - 0.07 * i * i, 1.03 - 0.07 * i * i) * s, at * CF((-0.15 + i * 0.24) * s, 0.01 * s, 0) * ANG(0, 0, rad(14)), (i == 0 or i == 2) and BONE or c:Lerp(BLACK, 0.42)) end
	egg(m, V3(1.3, 1, 0.06) * s, at * CF(-0.15 * s, 0.015 * s, 0.13 * s), c:Lerp(BLACK, 0.42))
	bone(m, at * CF(0.98 * s, 0.1 * s, 0) * ANG(0, 0, rad(6)), 0.46 * s, 0.17 * s)
end
function ROASTS.wolf(m, at, s, c) -- rough pieces on a green stick, a slice of root between
	local r = at * ANG(0, 0, rad(16))
	mk(m, V3(2.3, 0.09, 0.09) * s, r, HERB:Lerp(TIMBER, 0.6), WOODM, "Cylinder")
	for i, x in ipairs({ -0.72, -0.16, 0.42 }) do egg(m, V3(0.5, 0.56 + 0.06 * (i % 2), 0.5) * s, r * CF(x * s, 0, 0) * ANG(rad(i * 50), 0, rad(i * 9)), c:Lerp(BLACK, 0.14 * (i % 2))) egg(m, V3(0.3, 0.2, 0.36) * s, r * CF(x * s, 0.19 * s, 0.05 * s), c:Lerp(BLACK, 0.42)) end
	for _, x in ipairs({ -0.44, 0.14, 0.72 }) do mk(m, V3(0.12, 0.44, 0.44) * s, r * CF(x * s, 0, 0), ROOT, nil, "Cylinder") end
end
function ROASTS.bear(m, at, s, c) -- one rib as thick as a fist, its bone long and bent
	local r = at * ANG(rad(-20), 0, rad(-12))
	mk(m, V3(0.42, 1.12, 1.12) * s, r * CF(-0.42 * s, 0, 0) * ANG(0, rad(90), 0), c:Lerp(BLACK, 0.3), nil, "Cylinder")
	egg(m, V3(1.06, 1.06, 0.5) * s, r * CF(-0.42 * s, 0, 0), c)
	egg(m, V3(0.3, 0.44, 0.56) * s, r * CF(-0.3 * s, 0.05 * s, 0.01 * s), c:Lerp(BONE, 0.3))
	for i = -1, 1 do mk(m, V3(0.78, 0.07, 0.06) * s, r * CF((-0.42 + i * 0.05) * s, i * 0.26 * s, 0.235 * s) * ANG(0, 0, rad(35)), c:Lerp(BLACK, 0.5)) end
	local last = V3(-0.02, 0.12, 0)
	for i = 1, 6 do
		local to = V3(-0.02 + i * 0.22, 0.12 + i * 0.05 + i * i * 0.011, 0)
		mk(m, V3((to - last).Magnitude + 0.05, 0.17, 0.17) * s, r * CF((to + last) / 2 * s) * ANG(0, 0, math.atan2(to.Y - last.Y, to.X - last.X)), BONE, nil, "Cylinder")
		last = to
	end
	for _, z in ipairs({ -1, 1 }) do egg(m, V3(0.26, 0.26, 0.2) * s, r * CF(last * s) * CF(0, 0, z * 0.07 * s), BONE) end
end
local function vessel(m, radius, high, color, broth)
	for i, w in ipairs({ 1.2, 1.55, 1.8 }) do mk(m, V3(high * 0.3, radius * w, radius * w), CF(0, high * (0.27 * i - 0.72), 0) * ANG(0, 0, rad(90)), color:Lerp(BLACK, 0.3 - 0.08 * i), STONE, "Cylinder") end
	band(m, radius * 0.94, 0.13, CF(0, high * 0.26, 0), color:Lerp(Color3.new(1, 1, 1), 0.14), STONE, 18)
	mk(m, V3(0.06, radius * 1.82, radius * 1.82), CF(0, high * 0.24, 0) * ANG(0, 0, rad(90)), broth, Enum.Material.SmoothPlastic, "Cylinder")
end
-- slices of root, lumps of meat and green, spread without rows
local function swims(m, c, radius, y, n)
	for i = 1, n do
		local a, r = i * 2.4, radius * 0.86 * math.sqrt((i - 0.3) / n)
		local at = CF(math.cos(a) * r, y, math.sin(a) * r) * ANG(rad(12 * (i % 3 - 1)), a, rad(8))
		if i % 3 == 0 then mk(m, V3(0.1, 0.27, 0.27), at * ANG(0, 0, rad(78)), ROOT:Lerp(BONE, 0.1 * (i % 2)), nil, "Cylinder")
		elseif i % 3 == 1 then egg(m, V3(0.32, 0.05, 0.14), at, HERB)
		else egg(m, V3(0.32, 0.22, 0.26), at, c:Lerp(BONE, 0.2)) end
	end
end
local function blossom(m, at, s)
	for i = 1, 5 do egg(m, V3(0.34, 0.06, 0.2) * s, at * ANG(0, i / 5 * math.pi * 2, 0) * CF(0.2 * s, 0, 0) * ANG(0, 0, rad(24)), PETAL) end
	egg(m, V3(0.15, 0.12, 0.15) * s, at * CF(0, 0.05 * s, 0), ROOT)
end
local function oatcake(m, at, s)
	mk(m, V3(0.13, 0.72, 0.72) * s, at * ANG(0, 0, rad(90)), CRUMB, Enum.Material.Sand, "Cylinder")
	for i = 1, 4 do egg(m, V3(0.1, 0.03, 0.08) * s, at * CF(math.cos(i * 2.4) * 0.2 * s, 0.07 * s, math.sin(i * 2.4) * 0.2 * s), CRUMB:Lerp(BLACK, 0.35)) end
end
local function plate(m, wide, deep, color)
	local p = egg(m, V3(wide, 0.24, deep), CF(0, -0.52, 0), color:Lerp(BLACK, 0.2))
	egg(m, V3(wide * 0.9, 0.2, deep * 0.88), CF(0, -0.46, 0), color)
	return p
end
function SHAPE.broth(m, c)
	vessel(m, 0.95, 0.95, CLAY, c)
	bone(m, CF(0.1, 0.34, 0) * ANG(0, rad(35), rad(20)), 0.9, 0.17)
	for i = 1, 5 do egg(m, V3(0.3, 0.05, 0.13), CF(math.cos(i * 2.4) * 0.6, 0.27, math.sin(i * 2.4) * 0.6) * ANG(0, i, 0), HERB) end
end
for kind, roast in pairs(ROASTS) do
	SHAPE["roast_" .. kind] = function(m, c)
		roast(m, CF(0, 0, 0), 1, c)
		sprig(m, CF(-0.75, -0.44, 0.5) * ANG(0, rad(10), 0), 5, 1)
	end
	SHAPE["stew_" .. kind] = function(m, c)
		vessel(m, 0.95, 0.95, CLAY, c:Lerp(BLACK, 0.15))
		swims(m, c, 0.95, 0.27, 9)
		roast(m, CF(0.06, 0.5, -0.18) * ANG(0, rad(-12), rad(12)), 0.56, c)
	end
	SHAPE["pot_" .. kind] = function(m, c)
		vessel(m, 1.05, 1.5, IRON:Lerp(BLACK, 0.35), c:Lerp(BLACK, 0.15))
		swims(m, c, 1.05, 0.42, 14)
		roast(m, CF(0.05, 0.66, -0.2) * ANG(0, rad(-12), rad(14)), 0.62, c)
		for _, x in ipairs({ -1, 1 }) do band(m, 0.2, 0.08, CF(x * 1.12, 0.3, 0) * ANG(rad(90), 0, 0), IRON, METAL, 8) end
	end
	SHAPE["blooms_" .. kind] = function(m, c)
		plate(m, 2.3, 1.7, CLAY)
		roast(m, CF(0, 0, -0.2), 0.82, c)
		for _, p in ipairs({ { -0.78, 0.35 }, { -0.28, 0.56 }, { 0.3, 0.56 }, { 0.8, 0.32 } }) do blossom(m, CF(p[1], -0.3, p[2]) * ANG(rad(16), 0, 0), 0.9) end
	end
	SHAPE["feast_" .. kind] = function(m, c)
		plate(m, 3, 2.1, IRON:Lerp(BONE, 0.2))
		roast(m, CF(-0.1, 0.16, -0.32), 1.1, c)
		for i, p in ipairs({ { 0.95, 0.42, 20 }, { 0.72, 0.56, -8 }, { 0.5, 0.62, 12 } }) do oatcake(m, CF(p[1], -0.4 + 0.1 * i, p[2]) * ANG(rad(18), 0, rad(p[3])), 0.8) end
		for i = 0, 2 do egg(m, V3(0.62, 0.24, 0.24), CF(-0.95 + i * 0.2, -0.3 + 0.03 * i, 0.5 + 0.12 * i) * ANG(0, rad(-25 - i * 12), 0), ROOT:Lerp(BONE, 0.08 * i)) end
		blossom(m, CF(-0.05, -0.28, 0.76) * ANG(rad(16), 0, 0), 0.8)
		sprig(m, CF(-1.3, -0.34, 0.1) * ANG(0, rad(60), 0), 4, 0.8)
	end
end
function SHAPE.bar(m, c)
]=] }, { [=[
	loaf = { 25, 30, 0 }, roll]=], [=[
	broth = { 34, 20, 0 }, loaf = { 25, 30, 0 }, roll]=] }, { [=[

-- A Model of the item, or nil when nothing can be shown.]=], [=[
for kind in pairs(ROASTS) do -- [ElysiumCook]
	POSE["roast_" .. kind], POSE["stew_" .. kind], POSE["pot_" .. kind] = { 20, 24, 0 }, { 36, 20, 0 }, { 34, 24, 0 }
	POSE["blooms_" .. kind], POSE["feast_" .. kind] = { 30, 18, 0 }, { 30, 20, 0 }
end

-- A Model of the item, or nil when nothing can be shown.]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]
]=], [=[
	if DIVE.handles(def) then DIVE.use(player, list, i) return end -- [ElysiumDiving]
	if def.meal then -- [ElysiumCook] sit down and eat
		local words = require(game:GetService("ServerScriptService"):WaitForChild("CookService")).use(player, s.id)
		if words then notify(player, words) end
		return
	end
]=] } }, either = {  } })
local WAS = {  }

-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local MARK = "this set has no mark"
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for _, w in ipairs(WAS) do -- an earlier install of this set: its old lines first
		local at = w[1] == p.path and not string.find(src, w[3], 1, true) and string.find(src, w[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. w[3] .. src:sub(at + #w[2])
			applied += 1
		end
	end
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		local piece = own(a, r)
		local there = string.find(src, piece, 1, true)
		while there do -- earlier installs wrote the same piece again when another thread's lines had come between: one stays
			local again = string.find(src, piece, there + #piece, true)
			if not again then break end
			src = src:sub(1, again - 1) .. src:sub(again + #piece)
			applied += 1
		end
		if not there then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	for i, alts in ipairs(p.either) do
		local there, fits = false, nil
		for _, h in ipairs(alts) do
			if string.find(src, h[2], 1, true) then there = true end
			if string.find(src, h[1], 1, true) then fits = fits or h end
		end
		if not there then
			assert(fits, ("choice %d not found in %s"):format(i, p.path))
			local at = string.find(src, fits[1], 1, true)
			src = src:sub(1, at - 1) .. fits[2] .. src:sub(at + #fits[1])
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("CookingInstallBackup") or Instance.new("Folder")
backup.Name = "CookingInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("CookingInstallReport") or Instance.new("StringValue")
rv.Name = "CookingInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[CookingInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

