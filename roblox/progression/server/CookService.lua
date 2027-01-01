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
