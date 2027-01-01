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
