-- Elysium: Progression installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[ProgressionInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
-- replaced as a whole: only over the version they were made from (length without trailing space), or over themselves
for path, bytes in pairs({ ["ServerScriptService.SkillService"] = 18174, ["ServerScriptService.SkillTests"] = 15140, ["StarterPlayer.StarterPlayerScripts.SkillsClient"] = 21929 }) do
	local s = find(path)
	assert(s, "missing script " .. path)
	local was = s.Source:gsub("\r\n", "\n"):gsub("%s+$", "")
	assert(#was == bytes or was:find("ElysiumProgression", 1, true), path .. " has changed since this installer was made: " .. #was .. " bytes, expected " .. bytes)
end
local kept = game:GetService("ServerStorage"):FindFirstChild("ProgressionInstallBackup") or Instance.new("Folder")
kept.Name = "ProgressionInstallBackup"
kept.Parent = game:GetService("ServerStorage")
for _, path in ipairs({ "ServerScriptService.SkillService", "ServerScriptService.SkillTests", "StarterPlayer.StarterPlayerScripts.SkillsClient" }) do
	if not kept:FindFirstChild(path) then
		local copy = find(path):Clone()
		copy.Name = path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = kept
	end
end
local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Progression") or Instance.new("Folder")
folder.Name = "Progression"
folder.Parent = game:GetService("ReplicatedStorage")
local NEW = {}
local PATCHES = {}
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
	Working = {} :: { [string]: boolean },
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
	Castable = {} :: { [string]: boolean }, -- abilities that can already be cast
}

---------------------------------------------------------------------------
-- JOBS (shared by all characters of a player)
---------------------------------------------------------------------------
C.Jobs = {
	Live = { Mining = true, Smithing = true, Hunting = true, Crafting = true, Alchemy = true }, -- the jobs that give XP today; only their cards are in the deck
	Max = 100,
	Echoes = 4,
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

return C
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionRules', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionBuild', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: one character's fighting build and one player's jobs as saved data, and every rule that changes them: levels, growth by use, points, locks, hands of cards, abilities, respec, moving old saves over.
-- Dependencies: ProgressionRules (and its config and decks). Pure data in, pure data out: no players, no instances, so it runs in the offline tests. Only the server calls the functions that change something.
-- Public API: new, clean, account, cleanAccount, migrate, who, gain, use, allocate, lock, deal, keep, freeze, burn, mark, pick, dealAbilities, keepAbility, equip, chooseJobPerk, refund, refundPrice, passed.

local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local C = R.C

export type Hand = { cards: { string }, picked: boolean? }
export type Build = {
	v: number, xp: number, free: number, held: number,
	stats: { [string]: number }, part: { [string]: number }, use: { [string]: number }, locks: { [string]: boolean },
	perks: { string }, hand: Hand?, hands: number, frozen: string?, marked: string?, markAge: number,
	burned: { string }, picks: number, passed: { [string]: boolean }, fresh: { any },
	abilities: { string }, abilityHand: Hand?, abilityHands: number, slots: { string },
}
export type Account = { v: number, xp: { [string]: number }, perks: { [string]: { [string]: number } }, echoes: number, lost: { [string]: boolean } }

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
		abilities = {}, abilityHands = 0, slots = {},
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
	return { v = B.AccountVersion, xp = xp, perks = {}, echoes = 0, lost = {} }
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

-- a character lost for good leaves an Echo when it had come far enough. id: that character, so it counts once.
function B.lose(acc: Account, b: Build, id: string): boolean
	if acc.echoes >= C.Rating.Echo.Most or acc.lost[id] or R.ratingForXP(b.xp) < C.Rating.Echo.From then return false end
	acc.lost[id] = true
	acc.echoes = math.min(C.Rating.Echo.Most, acc.echoes + 1)
	return true
end

return B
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
	{"LoyalHorse","Loyal Horse","Anyone","Common",{{"CR",10}},"Whistle and your horse comes from up to 400 studs away. It never throws you off when it is hit.","+8 stamina",{{"Stamina",8}}},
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
	{"HalfSword","Half-Sword","Medium weapons","Common",{{"Medium",25}},"Your heavy attack becomes a short thrust. It loses 1 stud of reach and ignores 20% of the target's armour.","+3 health",{{"Health",3}}},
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
	{"FollowTheWeight","Follow the Weight","Heavy weapons","Common",{{"Heavy",10}},"When a heavy attack misses, you recover 20% faster.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"LeanOnIt","Lean on It","Heavy weapons","Common",{{"Heavy",10}},"Stand still for 1 second with a heavy weapon drawn and stamina returns 20% faster until you move.","+4 health",{{"Health",4}}},
	{"LetItFall","Let It Fall","Heavy weapons","Common",{{"Heavy",25}},"A heavy attack made while falling hits everyone within 7 studs of where you land for half its damage.","+6 poise",{{"Poise",6}}},
	{"DoorBreaker","Door Breaker","Heavy weapons","Common",{{"Heavy",25}},"One heavy attack breaks wooden doors, barricades and barrels. Two break a weak stone wall.","+4% heavy weapon damage",{{"Heavy",4}}},
	{"WindUp","Wind-Up","Heavy weapons","Common",{{"Heavy",25}},"You can turn freely while charging a heavy attack, instead of at half speed.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"DragTheIron","Drag the Iron","Heavy weapons","Common",{{"Heavy",50}},"After sprinting for 2 seconds, your next heavy attack knocks the target into the air.","+4 stamina",{{"Stamina",4}}},
	{"BellRinger","Bell Ringer","Heavy weapons","Common",{{"Heavy",50}},"A fully charged heavy hit leaves the target almost deaf for 5 seconds and slows their stamina return by 20%.","+6 poise",{{"Poise",6}}},
	{"TreeFeller","Tree Feller","Heavy weapons","Common",{{"Heavy",50}},"Two heavy hits on the same target within 10 seconds bring them to one knee for 1 second. Works once per target every 30 seconds.","+2 health",{{"Health",2}}},
	{"Momentum","Momentum","Heavy weapons","Rare",{{"Heavy",75}},"Killing an enemy with a charged attack fully charges your next one for 6 seconds.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"Shieldbreaker","Shieldbreaker","Heavy weapons","Rare",{{"Heavy",75}},"Your heavy attacks deal 25% more poise damage to anyone who is blocking.","+6 poise",{{"Poise",6}}},
	{"DustCloud","Dust Cloud","Heavy weapons","Common",{{"Heavy",25}},"A heavy attack that misses throws up dust. Enemies within 5 studs lose their lock on you. 15 second cooldown.","+3 health",{{"Health",3}}},
	{"Aftershock","Aftershock","Heavy weapons","Rare",{{"after LetItFall",0},{"Heavy",75}},"Where you land, the ground stays broken for 4 seconds and slows enemies by 20%.","+6 poise",{{"Poise",6}}},
	{"PastTheLimit","Past the Limit","Heavy weapons","Rare",{{"after WindUp",0},{"Heavy",75}},"Hold a full charge for 1 more second and the attack deals 25% more damage. Holding it costs you 10 poise.","+3% heavy weapon damage",{{"Heavy",3}}},
	{"LetThemFlinch","Let Them Flinch","Heavy weapons","Common",{{"Heavy",50}},"Hold the button to delay a heavy attack by up to 0.25 seconds at the top of the swing. Works with Felling Blow too. Costs 8 stamina.","+1% heavy weapon damage",{{"Heavy",1}}},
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
	{"WarmHands","Warm Hands","Attunement","Common",{{"Attunement",10}},"Touch a campfire, lamp or torch to light it without tools.","+20 mana",{{"Mana",20}}},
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
	{"TuckAndRoll","Tuck and Roll","Dexterity","Common",{{"Dexterity",25}},"Rolling as you land removes all fall damage from up to 40 studs.","+4 health",{{"Health",4}}},
	{"OffTheWall","Off the Wall","Dexterity","Common",{{"Dexterity",50}},"An attack made straight out of a wall run deals 15% more damage.","+6 stamina",{{"Stamina",6}}},
	{"EmptySaddle","Empty Saddle","Dexterity","Common",{{"Dexterity",50}},"Jump off a galloping horse straight into an attack that deals 15 poise damage in a 5 stud circle.","+3 health",{{"Health",3}}},
	{"SlipAway","Slip Away","Dexterity","Common",{{"Dexterity",50}},"Dodging behind a tree, a wall or a fighter breaks the enemy's lock on you.","+4% stamina return",{{"StaminaReturn",4}}},
	{"HookAndBlade","Hook and Blade","Dexterity","Rare",{{"Dexterity",75}},"Your grappling hook can catch an enemy up to 30 studs away and pulls you to them. 20 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"Untouched","Untouched","Dexterity","Rare",{{"Dexterity",75}},"While you are at full health, your dodges cost 25% less stamina.","+3 health",{{"Health",3}}},
	{"KeepTheSpeed","Keep the Speed","Dexterity","Common",{{"Dexterity",25}},"After a pole swing or a slide, you keep your speed for 3 more seconds.","+8 stamina",{{"Stamina",8}}},
	{"FreeStep","Free Step","Dexterity","Common",{{"Dexterity",50}},"The first dodge within 1 second after you land a hit costs no stamina. 6 second cooldown.","+4 stamina",{{"Stamina",4}}},
	{"TwiceInTheAir","Twice in the Air","Dexterity","Rare",{{"after TurnInTheAir",0},{"Dexterity",75}},"You can dash a second time in one jump. The second dash costs twice as much stamina.","+6 stamina",{{"Stamina",6}}},
	{"Gone","Gone","Dexterity","Rare",{{"after SlipAway",0},{"Dexterity",100}},"When Slip Away breaks a lock, you are also invisible for 1.5 seconds. 30 second cooldown.","+4% stamina return",{{"StaminaReturn",4}}},
	{"Rooted","Rooted","Endurance","Common",{{"Endurance",10}},"You are pushed back 30% less while blocking.","+6 poise",{{"Poise",6}}},
	{"ShortRest","Short Rest","Endurance","Common",{{"Endurance",10}},"Sitting still outside a fight restores health and stamina twice as fast.","+8 stamina",{{"Stamina",8}}},
	{"LongRoad","Long Road","Endurance","Common",{{"Endurance",25}},"Sprinting outside a fight costs half the stamina.","+10 stamina",{{"Stamina",10}}},
	{"Weathered","Weathered","Endurance","Common",{{"Endurance",25}},"Cold, ash and marsh mist take twice as long to harm you.","+4 health",{{"Health",4}}},
	{"ThreeStepsBack","Three Steps Back","Endurance","Common",{{"Endurance",25}},"Each hit you block while walking backwards gives you 4 stamina.","+6% stamina return",{{"StaminaReturn",6}}},
	{"ArrowHabit","Arrow Habit","Endurance","Common",{{"Endurance",50}},"You can block arrows and thrown weapons from the front while sprinting.","+6 poise",{{"Poise",6}}},
	{"SecondWind","Second Wind","Endurance","Common",{{"Endurance",50}},"When your stamina reaches 0, you regain 30. 45 second cooldown.","+4% stamina return",{{"StaminaReturn",4}}},
	{"QuickRecovery","Quick Recovery","Endurance","Common",{{"Endurance",50}},"You recover from stagger 15% faster, except when you were parried.","+4 poise",{{"Poise",4}}},
	{"EmptyLungs","Empty Lungs","Endurance","Rare",{{"Endurance",75}},"With no stamina left, you can still dodge at a cost of 8 health.","+4 health",{{"Health",4}}},
	{"NotYet","Not Yet","Endurance","Rare",{{"Endurance",75}},"The first time your guard breaks in a fight, you keep half your poise and are not staggered.","+4 stamina",{{"Stamina",4}}},
	{"SmallAppetite","Small Appetite","Endurance","Common",{{"Endurance",25}},"You need food half as often.","+8 stamina",{{"Stamina",8}}},
	{"Braced","Braced","Endurance","Common",{{"Endurance",50}},"Crouch while blocking, and a horse, a boar or a sprinting enemy that runs into you is knocked down. 15 second cooldown.","+4 poise",{{"Poise",4}}},
	{"MovingWall","Moving Wall","Endurance","Rare",{{"after Rooted",0},{"Endurance",75}},"You walk at full speed while blocking.","+6 poise",{{"Poise",6}}},
	{"ThirdWind","Third Wind","Endurance","Rare",{{"after SecondWind",0},{"Endurance",100}},"Second Wind also gives you 30 poise, and its cooldown is 15 seconds shorter.","+4% stamina return",{{"StaminaReturn",4}}},
	{"ThickSkin","Thick Skin","Vigor","Common",{{"Vigor",10}},"Light hits don't interrupt you while you drink or bandage.","+4 health",{{"Health",4}}},
	{"IronStomach","Iron Stomach","Vigor","Common",{{"Vigor",10}},"Raw or spoiled food never makes you ill, and meals last 20% longer.","+5 health",{{"Health",5}}},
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
	{"QuietRoom","Quiet Room","Willpower","Common",{{"Willpower",25}},"Stand still for 3 seconds and you hear hidden players and secret doors within 20 studs.","+3 health",{{"Health",3}}},
	{"LookTwice","Look Twice","Willpower","Common",{{"Willpower",50}},"Decoys, disguises and false seals look faded to you.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"HardStareBack","Hard Stare Back","Willpower","Rare",{{"after NoNameForIt",0},{"Willpower",75}},"When fear on you ends, whoever caused it is slowed by 20% for 3 seconds.","+6% resistance to stuns, fear and slows",{{"Resist",6}}},
	{"StillUnmoved","Still Unmoved","Willpower","Rare",{{"after Unmoved",0},{"Willpower",100}},"After a stun ends, you can't be stunned again for 4 seconds.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"Spellblade","Spellblade","Two paths","Rare",{{"Medium",50},{"Attunement",50}},"Each parry restores 10 mana.","+12 mana",{{"Mana",12}}},
	{"UnderTheGuard","Under the Guard","Two paths","Rare",{{"Light",50},{"Dexterity",50}},"Slide into a blocking enemy to come up behind them. 12 second cooldown.","+6 stamina",{{"Stamina",6}}},
	{"TheKnifeSaysIt","The Knife Says It","Two paths","Rare",{{"Light",50},{"Attunement",50}},"Load a spell into a thrown light weapon. The spell goes off where the weapon lands.","+2% spell damage",{{"Spell",2}}},
	{"WeightOfTheSwing","Weight of the Swing","Two paths","Rare",{{"Heavy",50},{"Strength",50}},"While you charge a heavy attack, light hits can't stagger you.","+4 poise",{{"Poise",4}}},
	{"FallingStar","Falling Star","Two paths","Rare",{{"Heavy",50},{"Attunement",75}},"Cast a spell while charging a heavy attack and it goes off on the target when the attack hits.","+2% spell damage",{{"Spell",2}}},
	{"TowerAndGate","Tower and Gate","Two paths","Rare",{{"Heavy",50},{"Endurance",50}},"A heavy weapon blocks arrows and spells from the front as well as a shield does.","+3 health",{{"Health",3}}},
	{"FullLoad","Full Load","Two paths","Rare",{{"Strength",75},{"Endurance",50}},"When your load is above 60%, your dodge becomes a short charge that can't be staggered and deals 5 damage.","+4 poise",{{"Poise",4}}},
	{"WalkingWord","Walking Word","Two paths","Rare",{{"Attunement",50},{"Intelligence",25}},"You walk at full speed while you charge a spell.","+12 mana",{{"Mana",12}}},
	{"QuietCasting","Quiet Casting","Two paths","Rare",{{"Attunement",50},{"Dexterity",25}},"Spells you cast while crouching make no sound and no light until they hit.","+8% mana return",{{"ManaReturn",8}}},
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
	{"Crawl","Crawl","Two paths","Rare",{{"Vigor",50},{"Endurance",50}},"While you are down, you can crawl, and you last 10 seconds longer before you die.","+3 health",{{"Health",3}}},
	{"KipUp","Kip-Up","Two paths","Rare",{{"Vigor",25},{"Dexterity",50}},"When you are knocked down, press dodge to roll straight back onto your feet. It costs 20 stamina.","+6 stamina",{{"Stamina",6}}},
	{"ShorterBreath","Shorter Breath","Two paths","Rare",{{"Intelligence",75},{"Attunement",75}},"Each spell that hits takes 1 second off the cooldown of your other spells.","+4% mana return",{{"ManaReturn",4}}},
	{"InOneVoice","In One Voice","Two paths","Rare",{{"Attunement",50},{"Willpower",50}},"When you and a group member cast the same spell within 1 second of each other, both cost half.","+12 mana",{{"Mana",12}}},
	{"QuietPlate","Quiet Plate","Two paths","Rare",{{"Dexterity",50},{"Strength",50}},"Heavy armour makes no more noise on you than leather.","+6% stamina return",{{"StaminaReturn",6}}},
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
	{"MeatEater","Meat Eater","Bargains","Common",{{"Vigor",25}},"Meals with meat last twice as long. Other meals give you nothing.","+4 health",{{"Health",4}}},
	{"SlowToAnger","Slow to Anger","Bargains","Common",{{"Endurance",50}},"You deal 3% less damage in the first 10 seconds of a fight and 10% more after 20 seconds.","+4 stamina",{{"Stamina",4}}},
	{"LateMedicine","Late Medicine","Bargains","Rare",{{"Vigor",75}},"Healing you receive in a fight arrives 4 seconds later and is 40% stronger.","+6% healing received",{{"Healing",6}}},
	{"ColdShoulder","Cold Shoulder","Bargains","Rare",{{"Willpower",75}},"Friends can't heal you. Stuns, slows and fear last 30% shorter on you.","+4% resistance to stuns, fear and slows",{{"Resist",4}}},
	{"SecondHelping","Second Helping","Bargains","Common",{{"Endurance",25}},"You can have two meal bonuses at once, but you need food twice as often.","+8 carry weight",{{"Carry",8}}},
	{"CaveLungs","Cave Lungs","Mining","Rare",{{"Mining",25},{"Vigor",25}},"You can breathe bad air in caves for 5 minutes longer.","+2% Mining XP, +2 health",{{"XP Mining",2},{"Health",2}}},
	{"EchoTap","Echo Tap","Mining","Rare",{{"Mining",25},{"Intelligence",25}},"Tap a cave wall to see hidden rooms and weak walls within 25 studs. 30 second cooldown.","+2% Mining XP, +8 mana",{{"XP Mining",2},{"Mana",8}}},
	{"StoneSense","Stone Sense","Mining","Rare",{{"Mining",50},{"Endurance",25}},"You see ore through rock within 40 studs.","+2% Mining XP, +2 stamina",{{"XP Mining",2},{"Stamina",2}}},
	{"StrikeTheSeam","Strike the Seam","Mining","Rare",{{"Mining",50},{"Heavy",25}},"A charged heavy attack mines a vein at once, for half of its ore.","+2% Mining XP, +2% heavy weapon damage",{{"XP Mining",2},{"Heavy",2}}},
	{"BeforeItFalls","Before It Falls","Mining","Rare",{{"Mining",50},{"Dexterity",25}},"You are warned 1.5 seconds before rock falls, and see where it will land.","+2% Mining XP, +4 stamina",{{"XP Mining",2},{"Stamina",4}}},
	{"MinersArm","Miner's Arm","Mining","Rare",{{"Mining",75},{"Strength",50}},"Your hits deal 25% more damage to stone creatures and to armour made of stone.","+2% Mining XP, +2 poise",{{"XP Mining",2},{"Poise",2}}},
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
	{"TrophyOnTheWall","Trophy on the Wall","Hunting","Rare",{{"Hunting",50},{"Strength",25}},"Hang a rare animal's head at your camp. Everyone who rests there takes 5% less damage from its kind for one hour.","+2% Hunting XP, +2 health",{{"XP Hunting",2},{"Health",2}}},
	{"LieLow","Lie Low","Hunting","Rare",{{"Hunting",50},{"Endurance",25}},"Lie down in tall grass and nobody can see you from more than 15 studs away until you move.","+2% Hunting XP, +2 stamina",{{"XP Hunting",2},{"Stamina",2}}},
	{"WarmShapes","Warm Shapes","Hunting","Rare",{{"Hunting",75},{"Dexterity",50}},"At night, you see animals and players within 40 studs as faint outlines.","+1% Hunting XP, +2 stamina",{{"XP Hunting",1},{"Stamina",2}}},
	{"Needlework","Needlework","Crafting","Rare",{{"Crafting",25},{"Light",10}},"You can walk while you bandage yourself.","+2% Crafting XP, +4% healing received",{{"XP Crafting",2},{"Healing",4}}},
	{"QuickStrap","Quick Strap","Crafting","Rare",{{"Crafting",25},{"Endurance",25}},"You can change one piece of armour during a fight. It takes 2 seconds.","+2% Crafting XP, +4 poise",{{"XP Crafting",2},{"Poise",4}}},
	{"HiddenPocket","Hidden Pocket","Crafting","Rare",{{"Crafting",50},{"Willpower",25}},"Choose one item that weighs less than 1. It never drops when you die.","+1% Crafting XP, +1 health",{{"XP Crafting",1},{"Health",1}}},
	{"GoodSnare","Good Snare","Crafting","Rare",{{"Crafting",50},{"Strength",25}},"Set a rope snare that holds whoever steps in it for 1.5 seconds. You can have one out at a time.","+2% Crafting XP, +2 stamina",{{"XP Crafting",2},{"Stamina",2}}},
	{"SewnSpell","Sewn Spell","Crafting","Rare",{{"Crafting",50},{"Attunement",25}},"Sew one of your spells into a scroll that anyone can use once, at 60% power.","+2% Crafting XP, +4 mana",{{"XP Crafting",2},{"Mana",4}}},
	{"CloakOnTheWind","Cloak on the Wind","Crafting","Rare",{{"Crafting",75},{"Dexterity",50}},"Hold jump while wearing a cloak to fall at a third of the speed for 3 seconds.","+2% Crafting XP, +2 stamina",{{"XP Crafting",2},{"Stamina",2}}},
	{"Patchwork","Patchwork","Crafting","Rare",{{"Crafting",25},{"Vigor",10}},"Repair cloth and leather anywhere, up to 60% of its condition.","+2% Crafting XP, +2 health",{{"XP Crafting",2},{"Health",2}}},
	{"Banner","Banner","Crafting","Rare",{{"Crafting",25},{"Willpower",10}},"Sew a banner for your group and plant it. Members within 30 studs heal 20% faster outside fights.","+2% Crafting XP, +4% resistance to stuns, fear and slows",{{"XP Crafting",2},{"Resist",4}}},
	{"RopeBridge","Rope Bridge","Crafting","Rare",{{"Crafting",50},{"Strength",25}},"Stretch a rope between two points up to 60 studs apart. Anyone can cross it for 10 minutes.","+2% Crafting XP, +2 carry weight",{{"XP Crafting",2},{"Carry",2}}},
	{"SecondLining","Second Lining","Crafting","Rare",{{"Crafting",75},{"Attunement",25}},"Clothing you make has room for one more charm.","+1% Crafting XP, +4 mana",{{"XP Crafting",1},{"Mana",4}}},
	{"ShakeWell","Shake Well","Alchemy","Rare",{{"Alchemy",25},{"Dexterity",25}},"You can throw a potion. It works at 60% strength on everyone within 6 studs.","+2% Alchemy XP, +4 stamina",{{"XP Alchemy",2},{"Stamina",4}}},
	{"SmokeFlower","Smoke Flower","Alchemy","Rare",{{"Alchemy",50},{"Light",25}},"Use one flower to make smoke 10 studs wide for 4 seconds. 40 second cooldown.","+2% Alchemy XP, +1% light weapon damage",{{"XP Alchemy",2},{"Light",1}}},
	{"DippedArrows","Dipped Arrows","Alchemy","Rare",{{"Alchemy",50},{"Ranged",25}},"One vial of poison or oil coats 10 arrows instead of 3.","+2% Alchemy XP, +2% ranged damage",{{"XP Alchemy",2},{"Ranged",2}}},
	{"Hothouse","Hothouse","Alchemy","Rare",{{"Alchemy",50},{"Intelligence",25}},"Plant one wild flower at your camp. It grows back there every day.","+2% Alchemy XP, +8 mana",{{"XP Alchemy",2},{"Mana",8}}},
	{"SteepedBlade","Steeped Blade","Alchemy","Rare",{{"Alchemy",75},{"Intelligence",50}},"Weapon oils last twice as long.","+2% Alchemy XP, +4 mana",{{"XP Alchemy",2},{"Mana",4}}},
	{"BuiltUp","Built Up","Alchemy","Rare",{{"Alchemy",75},{"Vigor",50}},"Poison deals 30% less damage to you.","+2% Alchemy XP, +1 health",{{"XP Alchemy",2},{"Health",1}}},
	{"TasteTest","Taste Test","Alchemy","Rare",{{"Alchemy",25},{"Vigor",25}},"Taste any flower or potion to learn what it does. It can't harm you.","+2% Alchemy XP, +2 health",{{"XP Alchemy",2},{"Health",2}}},
	{"UnderTheTongue","Under the Tongue","Alchemy","Rare",{{"Alchemy",50},{"Endurance",25}},"Drink one potion ahead of time. It starts working when your health falls below 40%.","+1% Alchemy XP, +1 health",{{"XP Alchemy",1},{"Health",1}}},
	{"FireWater","Fire Water","Alchemy","Rare",{{"Alchemy",50},{"Strength",25}},"Throw a flask that burns the ground 6 studs wide for 4 seconds, for 3 damage each second. 30 second cooldown.","+2% Alchemy XP, +2 poise",{{"XP Alchemy",2},{"Poise",2}}},
	{"ThreeForOne","Three for One","Alchemy","Rare",{{"Alchemy",75},{"Intelligence",50}},"Turn three flowers of one kind into one rarer flower from the same region.","+1% Alchemy XP, +4 mana",{{"XP Alchemy",1},{"Mana",4}}},
	{"CompanyTable","Company Table","Cooking","Rare",{{"Cooking",25},{"Endurance",25}},"Everyone who eats at your fire gets your meal's bonus for 50% longer.","+2% Cooking XP, +4 stamina",{{"XP Cooking",2},{"Stamina",4}}},
	{"WellSalted","Well Salted","Cooking","Rare",{{"Cooking",25},{"Strength",25}},"Food you cook never spoils and weighs half as much.","+3% Cooking XP, +4 carry weight",{{"XP Cooking",3},{"Carry",4}}},
	{"SmellOfHome","Smell of Home","Cooking","Rare",{{"Cooking",50},{"Willpower",25}},"A travelling merchant with rare goods visits your campfire once a day.","+2% Cooking XP, +2 health",{{"XP Cooking",2},{"Health",2}}},
	{"GoodMorning","Good Morning","Cooking","Rare",{{"Cooking",50},{"Dexterity",25}},"For 20 minutes after a breakfast you cooked, sprinting and climbing cost 20% less stamina outside fights.","+2% Cooking XP, +4% stamina return",{{"XP Cooking",2},{"StaminaReturn",4}}},
	{"BoneBroth","Bone Broth","Cooking","Rare",{{"Cooking",50},{"Vigor",25}},"Everyone who shares your broth is 25% less likely to be wounded for 20 minutes.","+2% Cooking XP, +2% healing received",{{"XP Cooking",2},{"Healing",2}}},
	{"PetalsInThePot","Petals in the Pot","Cooking","Rare",{{"Cooking",75},{"Attunement",25}},"Cook with a rare bloom and the meal also gives 15 mana for one hour.","+2% Cooking XP, +2% mana return",{{"XP Cooking",2},{"ManaReturn",2}}},
	{"PackedLunch","Packed Lunch","Cooking","Rare",{{"Cooking",25},{"Endurance",10}},"You can eat while walking or riding.","+3% Cooking XP, +4 stamina",{{"XP Cooking",3},{"Stamina",4}}},
	{"TasteItFirst","Taste It First","Cooking","Rare",{{"Cooking",50},{"Intelligence",25}},"Before you cook, you see exactly which meal your ingredients will make.","+2% Cooking XP, +8 mana",{{"XP Cooking",2},{"Mana",8}}},
	{"PepperInTheEyes","Pepper in the Eyes","Cooking","Rare",{{"Cooking",50},{"Light",25}},"Throw a handful of spice to blur an enemy's sight for 1.5 seconds. 30 second cooldown.","+2% Cooking XP, +1% light weapon damage",{{"XP Cooking",2},{"Light",1}}},
	{"LongTable","Long Table","Cooking","Rare",{{"Cooking",75},{"Willpower",25}},"When four or more people eat your food together, each of them gets a second meal bonus.","+1% Cooking XP, +2% resistance to stuns, fear and slows",{{"XP Cooking",1},{"Resist",2}}},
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
	{"YouAreWhatYouAte","You Are What You Ate","Legendary","Legendary",{{"Heavy",75},{"Vigor",100},{"Cooking",93}},"Eat a creature you killed and cooked to gain its gift for a day. Wolf: hear enemies further away. Bear: 10 poise. Hare: jump higher.","+3 health",{{"Health",3}}},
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
table.insert(NEW, { path = 'ReplicatedStorage.Progression.AbilityDeck', class = 'ModuleScript', source = [=[
-- Purpose: every ability: what it asks for, its numbers and how enemies answer it.
-- Dependencies: none. GENERATED by roblox/progression/gen_data.py from the approved design files: change those, not this.
-- Public API: AbilityDeck.List, AbilityDeck.ById -> { id, name, group, asks, kind (C M S U), cost, cooldown, answer (P R G D N), damage, poise, effect, charged, magic, windup }.

local ROWS = {
	{"EmberBolt","Ember Bolt","Fire",{{"Attunement",5}},"C",15,5,"R",12,8,"Throw a glowing coal from your palm.","The coal keeps burning on the target: 6 more damage over 3 seconds.",true,0.35},
	{"TongueOfFire","Tongue of Fire","Fire",{{"Attunement",25}},"C",25,12,"P",18,10,"Breathe fire over 12 studs. Parrying the first flame ends the whole breath.","It reaches 20 studs.",true,0.4},
	{"BurntPath","Burnt Path","Fire",{{"Attunement",25}},"M",15,10,"N",0,0,"Dash 14 studs. The ground you crossed burns for 2 seconds and deals 3 damage each second.","The path burns for 4 seconds.",true,0},
	{"HotEdge","Hot Edge","Fire",{{"Attunement",25}},"S",20,20,"N",0,0,"Your next three weapon hits burn for 3 damage each.","It lasts for five hits.",true,0},
	{"ItFollowsYou","It Follows You","Fire",{{"Attunement",40}},"C",20,14,"P",15,8,"Light the grass. A small fire crawls after the nearest enemy for 5 seconds and strikes when it reaches them.","Two fires crawl, each for 10 damage.",true,0.4},
	{"Backdraft","Backdraft","Fire",{{"Attunement",50}},"C",30,16,"G",16,15,"The fire draws breath and drags enemies within 10 studs 5 studs closer. Then it bursts.","It drags them 9 studs.",true,0.5},
	{"SwallowFire","Swallow Fire","Fire",{{"Attunement",50}},"S",10,18,"N",0,0,"Take in every flame within 12 studs, also from burning friends. Each one gives you 5 mana, up to 25.","Each one also gives 2 health.",true,0},
	{"Kiln","Kiln","Fire",{{"Attunement",75}},"C",35,24,"P",15,10,"A ring of fire 8 studs wide closes around the target for 4 seconds. Crossing it costs 8 damage.","The ring shrinks slowly.",true,0.6},
	{"NothingLeftToBurn","Nothing Left to Burn","Fire",{{"Attunement",90}},"U",50,45,"D",24,30,"A wall of fire runs 30 studs straight ahead. It deals 6 extra damage to anyone already burning.","The wall is twice as wide.",true,0.8},
	{"HangingBolt","Hanging Bolt","Storm",{{"Attunement",5}},"C",15,7,"P",18,8,"Leave a splinter of light in the air above a spot. One second later, it comes down there.","It waits until an enemy steps under it, for up to 6 seconds.",true,0.6},
	{"StaticStep","Static Step","Storm",{{"Attunement",25}},"M",20,10,"P",10,10,"Vanish and appear 12 studs away. Lightning strikes the place you left 0.6 seconds later.","You can choose any direction, also upwards.",true,0.6},
	{"ThirdStrike","Third Strike","Storm",{{"Attunement",25}},"C",15,10,"R",8,4,"Put a spark on an enemy. Your next two weapon hits within 6 seconds add two more, and the third one calls a bolt for 10 damage.","The spark starts as two sparks.",true,0.35},
	{"GroundingPin","Grounding Pin","Storm",{{"Attunement",25}},"S",15,18,"N",0,0,"Drive a metal pin into the ground. For 8 seconds, every lightning strike within 15 studs hits the pin instead.","The pin gives back one stored bolt for 10 damage. It can be parried.",true,0},
	{"QuietBefore","Quiet Before","Storm",{{"Attunement",40}},"S",15,20,"N",0,0,"For 4 seconds, you make no sound at all. The warning flash of your spells stays visible.","It lasts for 7 seconds.",true,0},
	{"Fork","Fork","Storm",{{"Attunement",50}},"C",30,15,"R",15,8,"Lightning jumps between up to three enemies, 0.4 seconds apart. Whoever parries it sends it on to someone else, or back to you.","It can hit the same enemy twice.",true,0.4},
	{"Clap","Clap","Storm",{{"Attunement",50}},"C",25,16,"G",9,30,"Clap your hands. Everyone within 8 studs loses their hearing for 3 seconds.","The circle is 12 studs.",true,0.45},
	{"EyeOfTheStorm","Eye of the Storm","Storm",{{"Attunement",75}},"S",35,30,"N",0,0,"For 5 seconds, each attack you parry sends a small bolt back at the attacker for 8 damage.","It lasts for 8 seconds.",true,0},
	{"LateVerdict","Late Verdict","Storm",{{"Attunement",90}},"U",50,50,"D",0,20,"Mark an enemy for 3 seconds. Then half of all damage you dealt them in that time strikes again, up to 26.","The mark lasts for 4 seconds.",true,0.8},
	{"BurstMain","Burst Main","Sea",{{"Attunement",5}},"C",15,6,"P",12,14,"A hard white jet, straight ahead for 25 studs. It pushes the target back 6 studs.","It pushes 12 studs, and hitting a wall deals 5 more damage.",true,0.35},
	{"Breaker","Breaker","Sea",{{"Attunement",25}},"C",20,11,"P",18,18,"A wave leaps off your weapon and rolls 18 studs forward, 6 studs wide.","It is 12 studs wide.",true,0.4},
	{"RideTheSwell","Ride the Swell","Sea",{{"Attunement",25}},"M",15,10,"N",0,0,"Water lifts you 10 studs up and 14 forward.","You can strike from it. The landing hit deals 20 poise damage.",true,0},
	{"SaltInTheWound","Salt in the Wound","Sea",{{"Attunement",25}},"S",15,16,"N",0,0,"Your next weapon hit deals 6 extra damage if the target is bleeding or wounded.","It deals 10 extra damage.",true,0},
	{"DeepWater","Deep Water","Sea",{{"Attunement",40}},"C",25,16,"R",8,10,"For 3 seconds, the target feels the weight of the deep. They can't jump, and each dodge costs them twice the stamina.","It lasts for 5 seconds.",true,0.4},
	{"SeaWall","Sea Wall","Sea",{{"Attunement",50}},"S",25,18,"N",0,0,"Water shoots straight up, 10 studs wide, for 3 seconds. It stops arrows and thrown spells.","The wall moves forward with you.",true,0},
	{"Squeeze","Squeeze","Sea",{{"Attunement",50}},"C",30,16,"G",9,40,"Water closes around someone who holds their guard and presses it open.","It also slows them by 20% for 2 seconds.",true,0.5},
	{"ThreeFathoms","Three Fathoms","Sea",{{"Attunement",75}},"C",40,24,"P",30,24,"Three pulses press the target down, 0.7 seconds apart. Each deals 10 damage and can be parried by itself.","The target can't dodge between the second and the third.",true,0.5},
	{"TheSeaStandsUp","The Sea Stands Up","Sea",{{"Attunement",90}},"U",50,50,"D",26,40,"A wall of water 24 studs wide rolls 40 studs forward and knocks down everyone it meets.","You choose where along the way it breaks.",true,1},
	{"Mend","Mend","Holy",{},"S",25,20,"N",0,0,"Close wounds on yourself or a friend within 28 studs. It heals 14 health and 35 limb health.","It heals 22 health and 60 limb health.",true,0},
	{"FirstLink","First Link","Holy",{{"Attunement",5}},"C",15,6,"P",12,10,"A chain falls from above and catches one arm of the target. It slows them by 20% for 2 seconds.","It catches a leg too and slows by 35%.",true,0.4},
	{"StandHere","Stand Here","Holy",{{"Attunement",25}},"S",25,20,"N",0,0,"Draw a circle 10 studs wide for 6 seconds. Friends inside regain 2 health each second.","Friends inside also can't be pushed.",true,0},
	{"Hoist","Hoist","Holy",{{"Attunement",40}},"M",15,12,"N",0,0,"A chain pulls you to any spot or friend within 40 studs.","You can bring a friend beside you along.",true,0},
	{"BoundTogether","Bound Together","Holy",{{"Attunement",50}},"S",25,24,"N",0,0,"Chain yourself to a friend for 8 seconds. You share all damage equally, and each of you takes 10% less.","You can include a second friend.",true,0},
	{"Smite","Smite","Holy",{{"Attunement",50}},"C",30,14,"P",22,15,"Light falls on a spot. It deals 5 more damage to anyone held by a chain.","It falls on two spots, one after the other.",true,0.6},
	{"VowOfPeace","Vow of Peace","Holy",{{"Attunement",60}},"S",20,30,"N",0,0,"For 5 seconds, you take 40% less damage. If you attack before it ends, you lose 30 mana.","Friends within 8 studs take 20% less.",true,0},
	{"FourChains","Four Chains","Holy",{{"Attunement",75}},"C",40,28,"G",12,20,"Four chains catch arms and legs and hold the target for 1.2 seconds. A second ring closes at the end. Parry it and you land free.","They pull the target up, so everyone can see who is held.",true,0.6},
	{"PulledApart","Pulled Apart","Holy",{{"Attunement",90}},"U",55,55,"D",28,30,"Chains catch everyone within 14 studs, drag them to the middle and tear loose all at once.","The circle is 18 studs.",true,1},
	{"RedLash","Red Lash","Blood",{{"Attunement",5}},"C",15,5,"P",15,8,"A whip of blood, 14 studs long. Some of it stays on the target's back for 10 seconds.","It hits everyone in front of you.",true,0.35},
	{"CallItBack","Call It Back","Blood",{{"Attunement",25}},"C",15,12,"P",10,5,"All the blood you left on enemies within 25 studs returns to you. You regain 4 health for each enemy, up to 12.","Each deals 15 damage instead of 10.",true,0.4},
	{"OpenVein","Open Vein","Blood",{{"Attunement",25}},"S",0,20,"N",0,0,"Pay 10 health and gain 25 mana.","Pay 15 health and gain 40 mana.",true,0},
	{"Scab","Scab","Blood",{{"Attunement",25}},"S",15,16,"N",0,0,"Harden your own blood into a shield of 12 health for 6 seconds. It also stops bleeding.","When the shield breaks, it deals 6 damage to the attacker.",true,0},
	{"Leash","Leash","Blood",{{"Attunement",40}},"C",20,14,"R",8,5,"Tie an enemy to you for 5 seconds. They can't get further away than 18 studs. Press again to pull them 10 studs closer.","The pull also makes them stumble.",true,0.4},
	{"RedMist","Red Mist","Blood",{{"Attunement",50}},"M",20,12,"N",0,0,"Fall apart into mist and come together 12 studs further, straight through enemies.","Everyone you pass gets your blood on their back.",true,0},
	{"SharedWound","Shared Wound","Blood",{{"Attunement",50}},"S",25,24,"R",0,0,"For 5 seconds, 30% of the damage you take also hurts the target. Works on an enemy within 20 studs.","It is 45%.",true,0.4},
	{"RedRain","Red Rain","Blood",{{"Attunement",75}},"C",35,22,"P",25,10,"Drops hang in the air over 10 studs, then all fall at once.","They fall in two waves, each for 15 damage.",true,0.6},
	{"EveryDrop","Every Drop","Blood",{{"Attunement",90}},"U",50,50,"D",24,20,"Everything you left in an enemy comes out through their back and returns to you. You regain half the damage as health.","It works on two enemies.",true,0.8},
	{"PetalCut","Petal Cut","Nature",{{"Attunement",5}},"C",15,5,"R",15,6,"A line of petals that follows where you look for 1 second.","They turn round once and pass a second time for 5 damage.",true,0.35},
	{"Briar","Briar","Nature",{{"Attunement",25}},"C",20,11,"P",12,8,"Petals and thorns wind round the legs of the target and hold them for 0.8 seconds.","They catch everyone in a line of 16 studs.",true,0.5},
	{"OnTheWind","On the Wind","Nature",{{"Attunement",25}},"M",15,12,"N",0,0,"Petals carry you. You glide for 3 seconds.","You rise 12 studs first.",true,0},
	{"Pollen","Pollen","Nature",{{"Attunement",25}},"S",20,18,"N",0,0,"A cloud 8 studs wide for 3 seconds. Nobody can lock on to anyone inside it.","It moves with you.",true,0},
	{"WaitingBud","Waiting Bud","Nature",{{"Attunement",40}},"S",25,20,"N",0,0,"Put a bud on a friend for 20 seconds. When their health falls below half, it opens and heals 12.","It heals 18.",true,0},
	{"TurnOfTheSeason","Turn of the Season","Nature",{{"Attunement",50}},"S",20,24,"N",0,0,"For 8 seconds, spring heals 1 health each second, summer adds 5% damage, autumn makes one dodge free and winter slows whoever hits you.","You choose the season.",true,0},
	{"RingOfPetals","Ring of Petals","Nature",{{"Attunement",50}},"S",25,20,"P",10,4,"Petals circle you for 5 seconds and cut whoever comes within 6 studs, once each. A parry scatters the ring.","You can throw the ring as one cut for 10 damage.",true,0.4},
	{"ThousandSmallCuts","Thousand Small Cuts","Nature",{{"Attunement",75}},"C",40,24,"P",27,12,"Petals close in on the target in three waves of 9 damage. Each wave can be parried.","The waves come from three different sides.",true,0.5},
	{"TheWholeMeadow","The Whole Meadow","Nature",{{"Attunement",90}},"U",50,50,"D",24,20,"Every petal within 40 studs gathers in the air and comes down on one place, 16 studs wide.","You can move the place while they fall.",true,1},
	{"BlackSplinter","Black Splinter","Death",{{"Attunement",5}},"C",15,5,"R",12,6,"A splinter that stays in the target for 8 seconds. Up to three can be in one body.","You throw two.",true,0.35},
	{"ComeApart","Come Apart","Death",{{"Attunement",25}},"C",15,10,"P",8,8,"All your splinters in the target break loose, for 8 damage each.","They also deal 8 poise damage each.",true,0.4},
	{"DeadGround","Dead Ground","Death",{{"Attunement",25}},"S",20,22,"N",0,0,"For 5 seconds, nobody can heal within 10 studs of the spot you choose.","It lasts for 8 seconds.",true,0},
	{"NotQuiteHere","Not Quite Here","Death",{{"Attunement",40}},"M",20,12,"N",0,0,"Break into plates and come together 12 studs away. Nothing can hit you for 0.3 seconds.","You can wait for up to 1 second before you come together.",true,0},
	{"Rust","Rust","Death",{{"Attunement",50}},"C",20,16,"P",10,10,"For 6 seconds, every hit the target blocks costs them 30% more stamina.","Their armour also counts for 10% less.",true,0.4},
	{"BorrowedTime","Borrowed Time","Death",{{"Attunement",50}},"S",25,30,"N",0,0,"Damage you take in the next 3 seconds only arrives when they are over, and 20% of it never does.","It is 30%.",true,0},
	{"Unravel","Unravel","Death",{{"Attunement",60}},"C",30,20,"G",11,10,"Take away every shield and every good effect the target has.","You get one of them.",true,0.5},
	{"OldWound","Old Wound","Death",{{"Attunement",75}},"C",35,24,"R",18,10,"For 8 seconds, the target can't be healed above the health they have now.","It lasts for 12 seconds.",true,0.5},
	{"TheLastBound","The Last Bound","Death",{{"Attunement",90}},"U",50,55,"D",18,30,"The body forgets what holds it together. An enemy below 35% health takes 30 damage instead of 18.","It counts below 45% health.",true,0.9},
	{"Shove","Shove","Force",{{"Attunement",5}},"C",10,6,"P",10,22,"Push everyone in front of you back 10 studs.","You can push off a wall or the ground to throw yourself instead.",true,0.35},
	{"Aegis","Aegis","Force",{{"Attunement",25}},"S",30,16,"N",0,0,"A pane of hard air that takes 18 damage for you. It lasts 8 seconds.","It takes 30 damage.",true,0},
	{"GatherStones","Gather Stones","Force",{{"Attunement",25}},"S",20,16,"N",0,0,"Stones cling to your weapon for 8 seconds. Your next heavy attack deals 5 more damage and 30% more poise damage.","It counts for two heavy attacks.",true,0},
	{"LongStep","Long Step","Force",{{"Attunement",25}},"M",15,9,"N",0,0,"Push the ground away and leap 20 studs.","You leap 35 studs.",true,0},
	{"Heavier","Heavier","Force",{{"Attunement",40}},"C",20,14,"R",5,10,"For 5 seconds, the target's dodges go 25% less far and they can't climb.","They also fall twice as fast.",true,0.35},
	{"Lift","Lift","Force",{{"Attunement",50}},"C",30,18,"G",14,15,"Raise an enemy off the ground for 0.9 seconds and drop them. A second ring closes at the top. Parry it and you land on your feet.","You can throw them 15 studs.",true,0.5},
	{"StonesThrow","Stone's Throw","Force",{{"Attunement",50}},"C",25,14,"R",20,25,"Tear a rock out of the ground and throw it.","You can hold the rock in front of you as a shield for 3 seconds first.",true,0.5},
	{"ReturnToSender","Return to Sender","Force",{{"Attunement",60}},"S",20,22,"N",0,0,"For 0.5 seconds, every arrow and thrown spell that would hit you flies back.","It covers friends within 6 studs.",true,0},
	{"Down","Down","Force",{{"Attunement",75}},"C",35,22,"P",20,35,"Everything within 12 studs gets heavy at once and falls.","It also pulls down anyone in the air within 30 studs.",true,0.6},
	{"MountainOnYourBack","Mountain on Your Back","Force",{{"Attunement",90}},"U",50,50,"D",22,60,"One enemy carries the weight of a mountain for 2 seconds. They can walk and block, but not dodge or jump.","It also holds everyone within 6 studs of them.",true,1},
	{"GreyTouch","Grey Touch","Ash",{{"Attunement",5}},"C",10,6,"P",9,5,"The target loses 12 mana and 8 stamina.","You gain what they lose.",true,0.35},
	{"CloakOfAsh","Cloak of Ash","Ash",{{"Attunement",25}},"S",20,20,"N",0,0,"For 4 seconds, nobody can see you from more than 15 studs away.","It lasts for 7 seconds.",true,0},
	{"Drift","Drift","Ash",{{"Attunement",25}},"M",15,12,"N",0,0,"Fall into ash and drift 14 studs, through fences, bars and gaps.","You can go up as well.",true,0},
	{"WhyGoOn","Why Go On","Ash",{{"Attunement",40}},"C",20,16,"R",8,5,"For 6 seconds, the target's stamina returns 40% slower.","Their mana too.",true,0.4},
	{"Dull","Dull","Ash",{{"Attunement",50}},"C",20,16,"P",10,8,"The target's next three hits deal 20% less damage.","It counts for five hits.",true,0.4},
	{"NobodyWasHere","Nobody Was Here","Ash",{{"Attunement",50}},"S",20,24,"N",0,0,"Every lock and mark on you is gone, and your footprints with them.","It also works for friends within 10 studs.",true,0},
	{"WeightOfYears","Weight of Years","Ash",{{"Attunement",60}},"C",30,18,"G",13,25,"The target sinks to one knee for 0.6 seconds.","It hits everyone within 5 studs of them.",true,0.5},
	{"LongSorrow","Long Sorrow","Ash",{{"Attunement",75}},"C",40,26,"P",12,0,"Grey ground, 12 studs wide, for 6 seconds. Enemies inside regain no mana and no stamina. A parry as it rises protects you from all of it.","It is 18 studs wide.",true,0.6},
	{"Colourless","Colourless","Ash",{{"Attunement",90}},"U",50,50,"D",14,20,"For 8 seconds, one enemy sees a grey world. Health bars, marks and names are gone, and their hits deal 15% less.","It lasts for 11 seconds.",true,0.9},
	{"Viper","Viper","Light weapons",{{"Light",5}},"C",15,7,"P",12,8,"Three quick stabs. You can feint the last one.","",false,0.35},
	{"HeelCut","Heel Cut","Light weapons",{{"Light",25}},"C",15,10,"P",10,8,"A low cut that slows the target by 25% for 3 seconds. Jumping avoids it.","",false,0.35},
	{"CutTheBreath","Cut the Breath","Light weapons",{{"Light",25}},"C",15,14,"P",6,6,"A short stab at the throat. It breaks a spell that is still being charged.","",false,0.3},
	{"ReverseGrip","Reverse Grip","Light weapons",{{"Light",25}},"S",15,20,"N",0,0,"For 6 seconds, your light hits deal 5 more poise damage and reach 0.5 studs less.","",false,0},
	{"RoundTheSide","Round the Side","Light weapons",{{"Light",40}},"M",15,9,"N",0,0,"Slip round an enemy within 8 studs to their side.","",false,0},
	{"EmptySleeve","Empty Sleeve","Light weapons",{{"Light",50}},"C",20,16,"P",16,15,"Stand open for 0.6 seconds. If a melee attack hits you in that time, you slide past it and stab.","",false,0.3},
	{"ThroughAndOut","Through and Out","Light weapons",{{"Light",60}},"C",25,14,"P",16,10,"Dash straight through the target and cut on the way out.","",false,0.4},
	{"RainOfPoints","Rain of Points","Light weapons",{{"Light",75}},"C",30,22,"P",22,12,"Eight stabs. The first parry ends them all and leaves you open.","",false,0.35},
	{"OneThinLine","One Thin Line","Light weapons",{{"Light",90}},"U",45,45,"D",26,15,"Sheathe your blade. Everyone on a line of 20 studs in front of you is cut 0.9 seconds later.","",false,0.9},
	{"LongThrust","Long Thrust","Medium weapons",{{"Medium",5}},"C",15,7,"P",13,10,"A lunge that covers 10 studs.","",false,0.35},
	{"WheelCut","Wheel Cut","Medium weapons",{{"Medium",25}},"C",20,11,"P",12,18,"A full circle around you that pushes everyone back 5 studs.","",false,0.45},
	{"BeatAside","Beat Aside","Medium weapons",{{"Medium",25}},"C",15,12,"P",8,15,"Knock the enemy's weapon out of line. For 0.6 seconds, they can't block, but they can still parry.","",false,0.35},
	{"PassingStep","Passing Step","Medium weapons",{{"Medium",25}},"M",15,8,"N",0,0,"Step 8 studs past an enemy, always with your weapon between you.","",false,0},
	{"HighGuard","High Guard","Medium weapons",{{"Medium",40}},"S",15,18,"N",0,0,"For 5 seconds, blocking also protects your sides, and each hit you block adds 1 damage to your next attack, up to 5.","",false,0},
	{"Moulinet","Moulinet","Medium weapons",{{"Medium",50}},"C",25,14,"P",18,15,"Two turning cuts, one high and one low.","",false,0.4},
	{"HiltAndEdge","Hilt and Edge","Medium weapons",{{"Medium",50}},"C",25,16,"G",10,30,"Strike the guard open with the hilt, then cut.","",false,0.45},
	{"ChooseYourEnding","Choose Your Ending","Medium weapons",{{"Medium",75}},"C",30,22,"P",22,18,"A chain of three. Before the third blow, press light for a thrust, heavy for an overhead or jump for a leap back.","",false,0.4},
	{"EveningCut","Evening Cut","Medium weapons",{{"Medium",90}},"U",45,45,"D",26,25,"One wide, slow, perfect cut, 14 studs in front of you.","",false,0.9},
	{"FellingBlow","Felling Blow","Heavy weapons",{{"Heavy",5}},"C",20,13,"P",17,25,"One overhead chop with your whole weight behind it.","",false,0.55},
	{"LowSweep","Low Sweep","Heavy weapons",{{"Heavy",25}},"C",20,12,"G",9,20,"Sweep the ground for 7 studs. Whoever is hit falls. Jumping over it works too.","",false,0.5},
	{"NotMoving","Not Moving","Heavy weapons",{{"Heavy",25}},"S",20,18,"N",0,0,"For 1.5 seconds, light and medium hits can't interrupt you.","",false,0},
	{"DragAndRun","Drag and Run","Heavy weapons",{{"Heavy",25}},"M",20,12,"N",0,0,"Run 20 studs with your weapon dragging behind you. Your next heavy attack within 2 seconds deals 5 more damage.","",false,0},
	{"SplitTheGround","Split the Ground","Heavy weapons",{{"Heavy",40}},"C",25,14,"P",14,22,"A crack runs 20 studs forward from your blow.","",false,0.55},
	{"GraveDigger","Grave Digger","Heavy weapons",{{"Heavy",50}},"C",25,15,"P",14,25,"Swing upwards and throw the target into the air.","",false,0.5},
	{"GuardCrusher","Guard Crusher","Heavy weapons",{{"Heavy",60}},"C",30,18,"G",10,50,"One blow made for shields.","",false,0.6},
	{"HammerFall","Hammer Fall","Heavy weapons",{{"Heavy",75}},"C",35,24,"P",23,40,"Leap up to 16 studs and come down with everything.","",false,0.65},
	{"WorldSplitter","World Splitter","Heavy weapons",{{"Heavy",90}},"U",50,55,"D",30,60,"A blow that opens the ground 30 studs ahead. The crack stays for 5 seconds and slows enemies by 30%.","",false,1.1},
	{"TwinNock","Twin Nock","Ranged weapons",{{"Ranged",5}},"C",15,7,"P",16,6,"Two arrows, one after the other. Parrying the first doesn't stop the second.","",false,0.4},
	{"PinningShot","Pinning Shot","Ranged weapons",{{"Ranged",25}},"C",20,12,"P",11,8,"Hold the target's foot to the ground for 1 second.","",false,0.45},
	{"SmokeArrow","Smoke Arrow","Ranged weapons",{{"Ranged",25}},"S",15,20,"N",0,0,"Smoke, 10 studs wide, for 4 seconds, wherever the arrow lands.","",false,0},
	{"BackLeap","Back Leap","Ranged weapons",{{"Ranged",25}},"M",15,9,"P",6,6,"Leap 14 studs back and shoot on the way.","",false,0.35},
	{"SkipShot","Skip Shot","Ranged weapons",{{"Ranged",40}},"C",20,13,"P",16,8,"The arrow bounces off one wall and turns towards the nearest enemy.","",false,0.45},
	{"RopeArrow","Rope Arrow","Ranged weapons",{{"Ranged",40}},"M",15,14,"N",0,0,"Shoot a rope up to 60 studs and pull yourself to it.","",false,0},
	{"HeavyHead","Heavy Head","Ranged weapons",{{"Ranged",50}},"C",25,16,"G",15,35,"A blunt arrow that knocks a guard aside.","",false,0.55},
	{"Volley","Volley","Ranged weapons",{{"Ranged",75}},"C",35,24,"P",25,12,"Arrows fall on a circle of 14 studs. One parry keeps you safe from all of them.","",false,0.7},
	{"LastArrow","Last Arrow","Ranged weapons",{{"Ranged",90}},"U",45,50,"D",28,25,"Draw for just over a second. The arrow goes through everyone on its way, up to 100 studs.","",false,1.1},
	{"BodyBlow","Body Blow","Brawler",{{"Strength",5}},"C",10,6,"P",11,12,"A short punch below the ribs. The target loses 8 stamina.","",false,0.3},
	{"BullRush","Bull Rush","Brawler",{{"Strength",5}},"M",15,9,"N",0,0,"Run 12 studs straight ahead. One hit can't stop you.","",false,0},
	{"OneTwoBreak","One, Two, Break","Brawler",{{"Strength",25}},"C",15,9,"P",16,14,"Two quick punches and a hook that turns the target's head. You can stop after any of them.","",false,0.35},
	{"RollWithIt","Roll With It","Brawler",{{"Endurance",25}},"S",10,14,"N",0,0,"For 1 second, melee hits deal 40% less damage to you, and each gives you 10 stamina.","",false,0},
	{"Headbutt","Headbutt","Brawler",{{"Strength",40}},"C",15,12,"G",8,25,"You both lose 3 health. Only the other one stumbles.","",false,0.35},
	{"Haymaker","Haymaker","Brawler",{{"Strength",40}},"C",20,14,"P",18,25,"A huge swing with everything you have. Miss, and you stumble a step forward.","",false,0.5},
	{"LiverShot","Liver Shot","Brawler",{{"Strength",50}},"C",20,15,"P",13,15,"Half a second later, the pain arrives: the target can't sprint or dodge for 0.7 seconds.","",false,0.35},
	{"ClinchAndKnee","Clinch and Knee","Brawler",{{"Dexterity",50}},"C",20,15,"G",13,20,"Grab the back of the head and strike with the knee three times. A second ring closes after the first knee. Parry it and you are free.","",false,0.4},
	{"IronJaw","Iron Jaw","Brawler",{{"Vigor",50}},"S",15,24,"N",0,0,"The next heavy attack within 5 seconds can't stagger or knock you down.","",false,0},
	{"FlyingKnee","Flying Knee","Brawler",{{"Dexterity",60}},"C",25,16,"P",17,20,"Leap 14 studs, knee first.","",false,0.45},
	{"HundredFists","Hundred Fists","Brawler",{{"Strength",75}},"C",35,24,"P",24,20,"Twelve punches. The first parry ends them and leaves you open. Miss none of them and the last one throws the target 15 studs.","",false,0.35},
	{"LightsOut","Lights Out","Brawler",{{"Strength",90}},"U",45,55,"D",30,60,"Pull your arm all the way back. One punch.","",false,1},
	{"HipThrow","Hip Throw","Wrestler",{{"Strength",5}},"C",15,8,"G",9,15,"Turn in and throw the target 8 studs, in the direction you look.","",false,0.4},
	{"AnklePick","Ankle Pick","Wrestler",{{"Dexterity",25}},"C",10,10,"G",6,15,"Dive low and take a leg away. The target falls.","",false,0.35},
	{"CatchTheWrist","Catch the Wrist","Wrestler",{{"Dexterity",40}},"S",15,16,"N",0,0,"For 0.5 seconds, you catch any fist, dagger or sword that hits you and throw its owner over your shoulder for 12 damage.","",false,0},
	{"Suplex","Suplex","Wrestler",{{"Strength",40}},"C",25,14,"G",11,25,"Lift the target from behind or in front and fall backwards with them.","",false,0.45},
	{"HeadsUp","Heads Up","Wrestler",{{"Strength",40}},"S",20,16,"N",0,0,"Throw a friend up to 35 studs. They can attack as they land.","",false,0},
	{"ChokeHold","Choke Hold","Wrestler",{{"Strength",50}},"C",20,18,"G",8,0,"Hold on for up to 2 seconds. The target loses 15 stamina each second. Being hit by someone else ends it.","",false,0.45},
	{"WallMeetsFace","Wall Meets Face","Wrestler",{{"Strength",50}},"C",25,16,"G",12,25,"Drive the target forward up to 15 studs. Hitting a wall deals 8 more damage.","",false,0.45},
	{"SwingRound","Swing Round","Wrestler",{{"Strength",60}},"C",30,20,"G",10,20,"Take the target by the legs, turn twice and let go. Anyone they hit takes 10 damage and falls.","",false,0.5},
	{"ClimbTheGiant","Climb the Giant","Wrestler",{{"Dexterity",50}},"M",20,18,"N",0,0,"Jump onto a creature bigger than a horse and hold on. You can hit it while you ride.","",false,0},
	{"FromTheTop","From the Top","Wrestler",{{"Strength",60}},"M",20,16,"P",14,25,"Jump off a wall, a roof or a horse and land on someone with your whole body.","",false,0.5},
	{"Piledriver","Piledriver","Wrestler",{{"Strength",75}},"C",40,28,"G",14,40,"Up, over, and head first into the ground.","",false,0.55},
	{"ThrowTheWorld","Throw the World","Wrestler",{{"Strength",90}},"U",50,55,"D",26,45,"Pick up whatever is near, a boulder, a cart or a tree trunk, and throw it 40 studs.","",false,1},
	{"NoPresence","No Presence","Godless",{{"Attunement",0},{"CR",10}},"S",0,0,"N",0,0,"Always on while equipped. Marks, seeking spells and hidden senses can't find you.","",false,0},
	{"FourWeaponsDeep","Four Weapons Deep","Godless",{{"Attunement",0},{"Strength",25}},"S",10,6,"N",0,0,"Carry four weapons. Swap to the next one in the middle of a chain. The first hit after a swap deals 3 more damage.","",false,0},
	{"LongChain","Long Chain","Godless",{{"Attunement",0},{"Dexterity",25}},"C",20,11,"P",15,12,"Swing your weapon on a chain, 16 studs around you.","",false,0.45},
	{"ZeroDistance","Zero Distance","Godless",{{"Attunement",0},{"Dexterity",25}},"M",20,10,"N",0,0,"Run 30 studs in half a second. You need a clear path.","",false,0},
	{"CutTheSpell","Cut the Spell","Godless",{{"Attunement",0},{"Dexterity",40}},"C",20,18,"P",12,10,"Cut any spell in the air within 8 studs, whoever it is meant for. If you hit a caster instead, they can't cast for 1.5 seconds.","",false,0.35},
	{"LeaveItIn","Leave It In","Godless",{{"Attunement",0},{"Strength",40}},"C",20,14,"P",12,8,"Leave your weapon in the target and draw another. Pull it out within 8 seconds for 10 more damage.","",false,0.4},
	{"KickOffTheAir","Kick Off the Air","Godless",{{"Attunement",0},{"Dexterity",50}},"M",20,12,"N",0,0,"Jump twice more in the air, each time in a new direction.","",false,0},
	{"WhereItWillBe","Where It Will Be","Godless",{{"Attunement",0},{"Willpower",40}},"S",20,24,"N",0,0,"For 5 seconds, a thin line shows you where every attack near you is going to land.","",false,0},
	{"ReelIn","Reel In","Godless",{{"Attunement",0},{"Strength",50}},"C",20,15,"G",10,15,"Throw the chain 25 studs and pull the target to you, or yourself to something heavy.","",false,0.45},
	{"JustStrength","Just Strength","Godless",{{"Attunement",0},{"Strength",75}},"C",25,20,"P",20,40,"One blow with the flat of your weapon. The target flies 25 studs, through anything made of wood.","",false,0.45},
	{"EveryStepCounts","Every Step Counts","Godless",{{"Attunement",0},{"Dexterity",75}},"S",25,28,"N",0,0,"For 6 seconds, every dodge at the last moment adds 5 damage to your next hit.","",false,0},
	{"EverythingIHave","Everything I Have","Godless",{{"Attunement",0},{"Strength",90}},"U",60,60,"D",32,40,"Use every weapon you carry, one after the other, in one second. They lie around the target afterwards.","",false,1},
	{"Stomp","Stomp","Strength",{{"Strength",5}},"C",15,9,"P",9,20,"Shake the ground for 7 studs around you. Jumping avoids it.","",false,0.4},
	{"NearestThing","Nearest Thing","Strength",{{"Strength",25}},"C",15,12,"R",10,18,"Tear something loose and throw it: a stool, a stone, a fence post.","",false,0.45},
	{"WarShout","War Shout","Strength",{{"Strength",25}},"S",15,22,"N",0,0,"For 6 seconds, enemies within 15 studs of you lose 10% more poise from every hit.","",false,0},
	{"BreakLoose","Break Loose","Strength",{{"Strength",40}},"S",20,20,"N",0,0,"Free yourself from chains, roots, ropes and grabs, and push everyone back 6 studs.","",false,0},
	{"Overpower","Overpower","Strength",{{"Strength",50}},"C",25,18,"G",10,35,"Push your weapon against theirs and force them to their knees.","",false,0.5},
	{"ShakeTheEarth","Shake the Earth","Strength",{{"Strength",75}},"C",35,24,"P",18,35,"Strike the ground with both hands. Three rings run outwards, 15 studs far. Jump or parry each one.","",false,0.65},
	{"SideStep","Side Step","Dexterity",{{"Dexterity",5}},"M",10,5,"N",0,0,"A step of 5 studs to either side that you can use in the middle of a chain.","",false,0},
	{"CartwheelKick","Cartwheel Kick","Dexterity",{{"Dexterity",25}},"C",15,10,"P",12,12,"Kick while you turn over your hands. Low attacks pass under you.","",false,0.4},
	{"WallSpring","Wall Spring","Dexterity",{{"Dexterity",25}},"M",10,8,"P",10,10,"Kick off a wall or a tree and strike whoever is within 12 studs.","",false,0.35},
	{"Afterimage","Afterimage","Dexterity",{{"Dexterity",40}},"S",20,20,"N",0,0,"Leave an image of yourself for 1.5 seconds. It repeats your last move without hurting anyone.","",false,0},
	{"SpinningHeel","Spinning Heel","Dexterity",{{"Dexterity",50}},"C",20,14,"P",15,18,"A turning kick to the head. It goes over a raised shield.","",false,0.45},
	{"Flicker","Flicker","Dexterity",{{"Dexterity",75}},"M",25,18,"N",0,0,"Three short dashes in a row, each in any direction.","",false,0},
	{"PlantYourFeet","Plant Your Feet","Endurance",{{"Endurance",5}},"S",10,12,"N",0,0,"For 3 seconds, nothing can push or pull you.","",false,0},
	{"ShoulderCheck","Shoulder Check","Endurance",{{"Endurance",25}},"C",15,10,"P",10,22,"A short, hard bump from behind your guard. You keep blocking while you do it.","",false,0.35},
	{"Outlast","Outlast","Endurance",{{"Endurance",25}},"S",0,25,"N",0,0,"Regain 35 stamina over 5 seconds. Attacking stops it.","",false,0},
	{"RollingStone","Rolling Stone","Endurance",{{"Endurance",40}},"M",20,12,"P",9,20,"Roll 18 studs forward and knock over whoever is in the way.","",false,0.4},
	{"Shell","Shell","Endurance",{{"Endurance",50}},"S",20,24,"N",0,0,"Block in all directions at once for 2 seconds. You can't move.","",false,0},
	{"Unstoppable","Unstoppable","Endurance",{{"Endurance",75}},"M",30,26,"N",0,0,"Run for up to 4 seconds. Nothing but a parry can stop you, and enemies in your way are pushed aside.","",false,0},
	{"Grit","Grit","Vigor",{{"Vigor",5}},"S",10,18,"N",0,0,"For 4 seconds, you take 15% less damage.","",false,0},
	{"ReturnTheFavour","Return the Favour","Vigor",{{"Vigor",25}},"C",15,14,"P",10,10,"A blow that deals 1 more damage for every 5 damage you took in the last 5 seconds, up to 10 more.","",false,0.4},
	{"WalkThroughIt","Walk Through It","Vigor",{{"Vigor",40}},"M",15,15,"N",0,0,"Walk 12 studs forward. Hits during it deal full damage but can't stop you.","",false,0},
	{"SecondHeart","Second Heart","Vigor",{{"Vigor",50}},"S",20,40,"N",0,0,"Heal 15 health over 6 seconds. The next hit you take ends it.","",false,0},
	{"TooStubborn","Too Stubborn","Vigor",{{"Vigor",75}},"S",30,60,"N",0,0,"For 3 seconds, your health can't fall below 1.","",false,0},
	{"NameTheWeakness","Name the Weakness","Intelligence",{{"Intelligence",5}},"S",10,16,"R",0,0,"Mark an enemy within 30 studs. Your next hit on them deals 6 more damage, and its chance to wound is 10 points higher.","",false,0.35},
	{"SnareSeal","Snare Seal","Intelligence",{{"Intelligence",25}},"C",15,16,"P",10,10,"Put a hidden trap on the ground for 30 seconds. It holds one enemy for 0.8 seconds. The ring shows before it closes.","",false,0.5},
	{"CalledShot","Called Shot","Intelligence",{{"Intelligence",40}},"S",15,18,"N",0,0,"Guess: light, heavy or spell. If the next attack within 3 seconds is what you named and you parry it, the parry also deals 10 damage. A wrong guess costs you 10 stamina.","",false,0},
	{"MirrorLesson","Mirror Lesson","Intelligence",{{"Intelligence",50}},"S",20,30,"N",0,0,"Copy the last ability an enemy used within 30 studs. You can use it once, within 15 seconds, at 80% strength.","",false,0},
	{"SetTheTable","Set the Table","Intelligence",{{"Intelligence",50}},"S",15,25,"N",0,0,"Store one spell in a spot on the ground for 20 seconds. It goes off when you press the key again.","",false,0},
	{"StartOver","Start Over","Intelligence",{{"Intelligence",75}},"S",30,60,"N",0,0,"One of your abilities is ready again at once. It doesn't work on specials.","",false,0},
	{"SteelGaze","Steel Gaze","Willpower",{{"Willpower",5}},"C",10,14,"R",0,15,"Hold someone's eyes. For 3 seconds, they can't turn their back on you or sprint away.","",false,0.4},
	{"SteadyBreath","Steady Breath","Willpower",{{"Willpower",25}},"S",10,20,"N",0,0,"End fear, slowing and blindness on yourself.","",false,0},
	{"Refuse","Refuse","Willpower",{{"Willpower",40}},"S",15,22,"N",0,0,"For 1 second, no stun, grab, fear or chain can take hold of you.","",false,0},
	{"GetUp","Get Up","Willpower",{{"Willpower",50}},"S",25,45,"N",0,0,"Call to a fallen group member within 20 studs. They get up with 15 health.","",false,0},
	{"HeavyPresence","Heavy Presence","Willpower",{{"Willpower",50}},"C",25,22,"G",4,20,"Everyone within 12 studs has to stop for half a second and look at you.","",false,0.5},
	{"NotYours","Not Yours","Willpower",{{"Willpower",75}},"S",25,40,"N",0,0,"Send every bad effect on you back to whoever caused it.","",false,0},
	{"BladeAndWord","Blade and Word","Two paths",{{"Medium",50},{"Attunement",50}},"C",25,15,"P",14,14,"Cut, and the spell in your second slot goes off from the blade at half its strength and half its cost.","",false,0.4},
	{"ThrownSign","Thrown Sign","Two paths",{{"Light",50},{"Attunement",50}},"C",20,14,"P",8,6,"Throw your weapon and appear where it lands.","",false,0.4},
	{"FallingMountain","Falling Mountain","Two paths",{{"Heavy",50},{"Attunement",50}},"C",30,18,"P",18,35,"Your weapon grows heavy with stone as it falls.","",false,0.6},
	{"ArrowThatWaits","Arrow That Waits","Two paths",{{"Ranged",50},{"Intelligence",50}},"C",20,16,"P",15,8,"Shoot an arrow that stops in the air. Press again within 8 seconds and it flies on to where you look.","",false,0.4},
	{"Duel","Duel","Two paths",{{"Medium",50},{"Willpower",50}},"S",20,45,"N",0,0,"Challenge one enemy. For 10 seconds, you two deal 25% less damage to everyone else and take 25% less from them.","",false,0},
	{"SaddleThrow","Saddle Throw","Two paths",{{"Strength",50},{"Dexterity",25}},"C",20,16,"G",12,20,"Pull someone off a horse, or onto yours and off the other side.","",false,0.45},
	{"BattleMedic","Battle Medic","Two paths",{{"Vigor",50},{"Dexterity",50}},"M",20,20,"N",0,0,"Slide to a fallen friend within 25 studs and pull them 15 studs away with you.","",false,0},
	{"CounterTackle","Counter Tackle","Two paths",{{"Endurance",50},{"Strength",50}},"C",20,16,"P",14,25,"Wait behind your guard for 1 second. If a melee attack hits it, you tackle the attacker.","",false,0.3},
	{"FeatherAndStone","Feather and Stone","Two paths",{{"Dexterity",50},{"Heavy",50}},"C",25,16,"P",16,22,"Vault over your own weapon and pull it down after you.","",false,0.5},
	{"SmokeAndTeeth","Smoke and Teeth","Two paths",{{"Dexterity",50},{"Willpower",50}},"S",20,26,"N",0,0,"Vanish for 1.5 seconds. Your first hit out of it deals 6 more damage and gives you away with a sound.","",false,0},
}
local Deck = { List = {}, ById = {} }
for i, r in ipairs(ROWS) do
	local a = { id = r[1], name = r[2], group = r[3], asks = r[4], kind = r[5], cost = r[6], cooldown = r[7], answer = r[8], damage = r[9],
		poise = r[10], effect = r[11], charged = r[12], magic = r[13], windup = r[14], order = i }
	Deck.List[i] = a
	Deck.ById[a.id] = a
end
return Deck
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
	{ id = "Cooking", text = "Turn meat, fish and crops into meals for travel, rest and work.", opens = {{1,"roasted meat"},{25,"stews"},{50,"meals for a whole group"},{75,"dishes from rare blooms"},{93,"feasts that a town remembers"}}, paths = {"Camp Cook","Chef"}, perks = {{20,{"One Pot","Cook for four with the food for three."},{"Taste Memory","A dish you have eaten once can be learned."}},{40,{"Any Fire","Cook full meals on a small campfire."},{"Good Salt","Your dishes sell for 15% more."}},{60,{"Smoke House","Smoke 20 pieces of meat or fish at once."},{"Regional Dish","Learn one special dish in each town."}},{80,{"Leftovers","A finished meal leaves one portion for later."},{"Never Burnt","Your dishes can't fail."}},{100,{"Home Fire","Your campfire burns for a full day."},{"House Special","Invent a dish and name it. Others can buy the recipe."}}} },
	{ id = "Sailing", text = "Sail freight, hunt at sea and dive for what sank.", opens = {{1,"small boats and shallow dives"},{25,"trade routes"},{50,"wrecks"},{75,"great ships and deep dives"},{93,"the edges of the sea"}}, paths = {"Captain","Diver"}, perks = {{20,{"Trim Sails","Your ship turns 10% faster."},{"Slow Breath","Air lasts 15% longer while you stay still."}},{40,{"Good Pay","Hired hands cost 20% less."},{"Sharp Glass","You see 25% further under water."}},{60,{"Dry Hold","Freight never gets wet or spoils."},{"Lift Bag","Send heavy finds to the surface by themselves."}},{80,{"Known Waters","Ships and harbours you visited stay marked on your chart."},{"Pearl Hand","1 in 8 shells holds a pearl."}},{100,{"Named Ship","Your ship has its own name, flag and figurehead."},{"Wreck Rights","Once a day, you see the richest wreck in the region."}}} },
	{ id = "Forestry", text = "Fell trees, float logs down the river and saw planks for ships, bows and houses.", opens = {{1,"pine and birch"},{25,"oak"},{50,"white oak for ships"},{75,"bow wood"},{93,"ancient trees, one at a time"}}, paths = {"Logger","Forester"}, perks = {{20,{"Good Swing","Logs are cut in one stroke less."},{"Seedling","Every tree you fell leaves a seed."}},{40,{"River Man","Logs you put in the river arrive by themselves."},{"Straight Grain","You see which trees give the best wood."}},{60,{"Shoulder Load","Logs weigh 20% less on you."},{"Replanted","Trees you plant grow back twice as fast."}},{80,{"Saw Pit","Saw planks anywhere."},{"Resin","Every tree also gives resin for torches and oil."}},{100,{"Clear the Slope","Once a day, fell a whole group of trees with one stroke."},{"Ancient Wood","You may take one branch from each ancient tree, once a week."}}} },
	{ id = "Farming", text = "Rent a field and grow grain, vegetables, hops and herbs for cooks and brewers.", opens = {{1,"cabbage and wheat"},{25,"hops"},{50,"herbs"},{75,"vines"},{93,"plants from other regions"}}, paths = {"Grower","Keeper"}, perks = {{20,{"Early Start","Crops keep growing while you are away."},{"Full Trough","Feed your animals once every three days."}},{40,{"Good Soil","Planting different crops in turn gives 20% more."},{"Warm Barn","Animals give milk and wool in winter too."}},{60,{"Second Field","Rent one more field."},{"Bee Keeper","Hives give honey and wax."}},{80,{"Weather Eye","Rain and frost never ruin your crops."},{"Best in Show","Animals you raise sell for 25% more."}},{100,{"Giant","Once a week, one crop grows to ten times its size."},{"Farm Hand","Hire a helper who harvests for you."}}} },
	{ id = "Taming", text = "Catch, train and breed horses, dogs, hawks and stranger animals.", opens = {{1,"ponies and dogs"},{25,"hawks"},{50,"breeding for speed or colour"},{75,"war horses"},{93,"animals nobody has ridden"}}, paths = {"Trainer","Breeder"}, perks = {{20,{"Good Boy","Animals learn tricks in half the time."},{"Soft Hay","Your horse recovers twice as fast."}},{40,{"Long Whistle","Every animal of yours hears you from 200 studs further."},{"Read the Foal","See a foal's talents before you raise it."}},{60,{"Two at Heel","Two small animals can follow you."},{"Coat and Mane","Choose the colour of a foal from its parents."}},{80,{"Old Partner","An animal you have had for 30 days never gets tired outside fights."},{"Strong Line","Foals keep the best talent of each parent."}},{100,{"Speaks Your Name","Your first animal always comes back, wherever you lost it."},{"New Breed","Breed a horse that carries your name."}}} },
	{ id = "Delving", text = "Open ruins and tombs, read old tablets and bring home relics.", opens = {{1,"small ruins and simple locks"},{25,"maps"},{50,"sealed rooms"},{75,"great tombs"},{93,"places on no map"}}, paths = {"Scholar","Treasure hunter"}, perks = {{20,{"Rubbing","Copy a carved wall to read it later."},{"Quick Fingers","Chests open 30% faster."}},{40,{"Known Hand","You see which people built a ruin and what they feared."},{"Heavy Pockets","Relics weigh 30% less."}},{60,{"Joined Pieces","Put a broken tablet together from any three pieces."},{"Honest Price","You see what a relic is worth before you sell it."}},{80,{"Curator","Give relics to a town's museum. Your name stands beside them."},{"Second Look","Opened chests may hold one more thing for you."}},{100,{"Lost Chapter","Once a week, a tablet leads you to a place on no map."},{"Best of the Heap","Once a day, choose one of three relics from a chest."}}} },
} }
for _, j in ipairs(Jobs.List) do Jobs.ById[j.id] = j end
return Jobs
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionAdmin', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the "Fighter" tab of the F2 admin menu: Combat Rating, stats, points, hands, every perk card, every ability, jobs' choices and Echoes.
-- Dependencies: ProgressionRules (decks and stats), the menu's own building blocks (handed in by AdminClient). The server checks and does everything (ProgressionService.admin).
-- Public API: build(parts).

local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local C = R.C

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
	row(list, "Echoes", nil, "LOST LIVES THAT SPEED UP THIS ONE", echoes, nextO())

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
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionArt', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: which picture stands on which stat, job, card and ability. Pictures are cut from the game's own screenshots.
-- Dependencies: none.
-- Public API: image(key) -> asset id or nil, stat(id), job(id), card(card), ability(ability) -> key, hand(things) -> keys, Part.

local Art = {}

-- asset ids, filled in after the upload (roblox/progression/UPLOADS.md). Without one a picture shows the wedge ornament.
Art.Image = {
	Alchemy = "rbxassetid://93441676503325", Cooking = "rbxassetid://72450982720658", Crafting = "rbxassetid://133992338949585", Delving = "rbxassetid://74600372655938", Farming = "rbxassetid://109855977596072", Fishing = "rbxassetid://81532453910871", Forestry = "rbxassetid://76325645421650", Hunting = "rbxassetid://93962638022779", Mining = "rbxassetid://125616177932064",
	Sailing = "rbxassetid://77529825463314", Smithing = "rbxassetid://122682870776422", Taming = "rbxassetid://93928866832698",
	air = "rbxassetid://124267498448440", answer = "rbxassetid://103846295381244", blade = "rbxassetid://86969183545008", breath = "rbxassetid://82930073791208", clap = "rbxassetid://114217550174848", duel = "rbxassetid://91509772226678", echo = "rbxassetid://136674728766400", eye = "rbxassetid://118165235514487", falls = "rbxassetid://109513755508424", fork = "rbxassetid://92937777340085", grudge = "rbxassetid://97127860659107",
	hang2 = "rbxassetid://118617602233241", hanging = "rbxassetid://120148796929979", measure = "rbxassetid://123404755203403", mend = "rbxassetid://131237862231608", mind = "rbxassetid://95746354746710", rhythm = "rbxassetid://84693616326500", riposte = "rbxassetid://117472301240845", scar = "rbxassetid://86171534499050", soft = "rbxassetid://117672447495477", spellblade = "rbxassetid://118820150759224",
	step = "rbxassetid://95598878966988", storm = "rbxassetid://88731188890924", third = "rbxassetid://77070650252051", thrust = "rbxassetid://92579179072998", twice = "rbxassetid://109645809641830", walking = "rbxassetid://93300631739340",
} :: { [string]: string }

local STAT = {
	Light = "duel", Medium = "blade", Heavy = "rhythm", Ranged = "Hunting", Strength = "scar", Dexterity = "air", Endurance = "walking",
	Vigor = "breath", Attunement = "storm", Intelligence = "mind", Willpower = "soft",
} :: { [string]: string }

-- cards and abilities with a picture of their own; the others share the one of their group
local OWN = {
	Spellblade = "spellblade", ["Answer in Kind"] = "answer", ["Struck Twice"] = "twice", Riposte = "riposte", ["Steel Rhythm"] = "rhythm",
	["Leave It Hanging"] = "hang2", ["Walking Word"] = "walking", ["The Measure"] = "measure", ["Echo Tap"] = "echo", ["Turn in the Air"] = "air",
	["Clear Mind"] = "mind", ["Scar Tissue"] = "scar", ["Soft Feet"] = "soft", Grudge = "grudge", Duellist = "duel", ["Before It Falls"] = "falls",
	["Ring of Signs"] = "storm", ["Second Breath"] = "breath", Fork = "fork", Clap = "clap", ["Third Strike"] = "third", ["Static Step"] = "step",
	["Eye of the Storm"] = "eye", ["Hanging Bolt"] = "hanging", ["Long Thrust"] = "thrust", ["Blade and Word"] = "blade", Mend = "mend",
} :: { [string]: string }
-- the pictures a group shares; each of its cards always keeps the same one
local POOL = {
	Anyone = { "grudge", "walking", "falls" }, Bargains = { "twice", "hanging" }, Legendary = { "third", "twice", "eye", "hanging" },
	["Two paths"] = { "spellblade", "answer", "fork", "third" },
	["Light weapons"] = { "duel", "thrust", "air" }, ["Medium weapons"] = { "blade", "answer", "measure" }, ["Heavy weapons"] = { "rhythm", "scar", "riposte" },
	["Ranged weapons"] = { "Hunting" }, ["Sailing and diving"] = { "Sailing" },
	Strength = { "scar", "rhythm", "grudge" }, Dexterity = { "air", "thrust", "step" }, Endurance = { "walking", "falls", "breath" }, Vigor = { "breath", "grudge", "falls" },
	Attunement = { "storm", "fork", "hang2", "eye" }, Intelligence = { "mind", "echo", "eye" }, Willpower = { "soft", "mind", "echo" },
	Storm = { "storm", "clap", "hanging" }, Fire = { "Smithing" }, Sea = { "Delving" }, Holy = { "mend" }, Blood = { "scar" }, Nature = { "soft" }, Death = { "echo" },
	Force = { "hang2" }, Ash = { "eye" }, Brawler = { "measure", "grudge" }, Wrestler = { "grudge", "scar" }, Godless = { "riposte", "answer" },
} :: { [string]: { string } }

-- the cards anyone can draw show what their small bonus is about
local BONUS = {
	Health = { "breath", "falls", "answer" }, Stamina = { "walking", "air", "thrust" }, StaminaReturn = { "walking", "step", "measure" }, Poise = { "scar", "duel", "rhythm" },
	Carry = { "walking", "Forestry" }, Mana = { "mind", "eye" }, ManaReturn = { "mind", "echo", "hang2" }, Healing = { "breath", "soft" }, Resist = { "soft", "echo" },
	Light = { "duel", "thrust" }, Medium = { "blade", "measure" }, Heavy = { "rhythm", "scar" }, Ranged = { "Hunting" }, Spell = { "storm", "fork", "eye" },
} :: { [string]: { string } }

local MAGIC = { Attunement = true, Intelligence = true, Anyone = true } :: { [string]: boolean }

-- the part of each picture that shows, where an edge has to go
Art.Part = { Mining = Vector2.new(616, 462) } :: { [string]: Vector2 }

local function own(pool: { string }, name: string): string
	local sum = 0
	for i = 1, #name do sum += string.byte(name, i) * i end
	return pool[sum % #pool + 1]
end

local function pool(thing: any): { string }
	local group: string = thing.group
	local bonus = thing.bonus and thing.bonus[1]
	if MAGIC[group] and string.find(thing.effect, "fire", 1, true) then return POOL.Fire end
	if bonus and (group == "Anyone" or group == "Bargains") and BONUS[bonus[1]] then return BONUS[bonus[1]] end
	return POOL[group] or (Art.Image[group] and { group }) or POOL.Anyone
end

function Art.image(key: string): string?
	local id = Art.Image[key]
	return id ~= "" and id or nil
end
function Art.stat(id: string): string return STAT[id] or "blade" end
function Art.job(id: string): string return id end
-- a perk card or an ability
function Art.card(thing: any): string return OWN[thing.name] or own(pool(thing), thing.name) end
Art.ability = Art.card

-- two pictures of the same scene count as one in a hand
local TWIN = { blade = "answer", riposte = "rhythm", thrust = "measure", hanging = "clap" } :: { [string]: string }
local function scene(key: string): string return TWIN[key] or key end

-- the pictures of one hand, no picture twice as long as the groups have others
function Art.hand(things: { any }): { string }
	local used: { [string]: boolean }, keys: { string } = {}, {}
	for i, thing in ipairs(things) do
		local key = Art.card(thing)
		if used[scene(key)] then
			for _, set in ipairs({ pool(thing), POOL[thing.group] or {}, POOL.Anyone, { "measure", "air" } }) do
				for _, other in ipairs(set) do
					if used[scene(key)] and not used[scene(other)] then key = other end
				end
			end
		end
		used[scene(key)] = true
		keys[i] = key
	end
	return keys
end

return Art
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionKit', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the building blocks the character screens share: the page grid for wide screens and phones, pictures, rows, tracks, flags.
-- Dependencies: ElysiumUI (and through it ElysiumTheme: every colour, size and time), ProgressionArt.
-- Public API: layout(), stage(root), text, picture, prose, track, scroll, pair, rule, flag, rarity, press, button, ground, arrive, clear, count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local Art = require(script.Parent:WaitForChild("ProgressionArt")) :: any
local Col = UI.Color

local Kit = { UI = UI }

---------------------------------------------------------------------------
-- The grid. The screens were drawn at 1600 x 900, and at 844 x 390 for phones; the stage keeps that height and is as
-- wide as the screen allows.
---------------------------------------------------------------------------
export type Layout = { [string]: any }
local WIDE: Layout = {
	phone = false, height = 900, least = 1600,
	margin = 28, top = 28, left = 408, right = 408, pad = 24, tabHeight = 46, picture = 236, footer = 74,
	row = 46, gap = 10, tiles = 3, tileHeight = 126, tilePicture = 82, jobPicture = 76, jobHeight = 112,
	slot = 122, slotPicture = 92, slotRows = 1, centre = 660,
	card = { lift = 10, top = 168, height = 548, width = 324, gap = 24, picture = 234, pad = 24 },
}
local PHONE: Layout = {
	phone = true, height = 390, least = 844,
	margin = 0, top = 46, left = 300, right = 288, pad = 14, tabHeight = 46, picture = 92, footer = 56,
	row = 46, gap = 6, tiles = 2, tileHeight = 100, tilePicture = 58, jobPicture = 56, jobHeight = 90,
	slot = 52, slotPicture = 52, slotRows = 2, centre = 246,
	card = { lift = 4, top = 52, height = 268, width = 270, peek = 238, gap = 8, picture = 88, pad = 12 },
}

-- the layout for this screen and the scale that fits it
function Kit.layout(): (Layout, number)
	local camera = workspace.CurrentCamera
	local v = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	local L = (v.Y < 560 or v.X < 900) and PHONE or WIDE
	return L, math.min(v.Y / L.height, v.X / L.least) * (L.phone and 1 or UI.Settings.UIScale or 1)
end

-- a frame inside a UI.screen root, in the units of the layout
function Kit.stage(root: any): (Frame, Layout)
	local L, scale = Kit.layout()
	local base = root:FindFirstChildOfClass("UIScale")
	local s = scale / (base and base.Scale or 1)
	local stage = UI.new("Frame", { Name = "Stage", BackgroundTransparency = 1, Size = UDim2.fromScale(1 / s, 1 / s), Parent = root })
	UI.new("UIScale", { Scale = s, Parent = stage })
	return stage, L
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
-- a style of ElysiumTheme.Type; on a phone the style's phone size
function Kit.text(L: Layout, kind: string, text: string, props: any?): any
	local t = UI.Type[kind]
	local size = L.phone and t.phone or t.size
	local p = props or {}
	p.TextSize = p.TextSize or size
	p.Size = p.Size or UDim2.new(1, 0, 0, math.ceil(size * 1.35))
	return UI.text(kind, text, p)
end
-- a paragraph: as high as its text
function Kit.prose(L: Layout, kind: string, text: string, props: any?): any
	local p = props or {}
	p.TextWrapped, p.AutomaticSize, p.TextYAlignment = true, Enum.AutomaticSize.Y, Enum.TextYAlignment.Top
	p.Size = p.Size or UDim2.new(1, 0, 0, 0)
	p.LineHeight = 1.12
	return Kit.text(L, kind, text, p)
end

---------------------------------------------------------------------------
-- Pictures, tracks, flags
---------------------------------------------------------------------------
function Kit.picture(key: string, props: any): any
	local id = Art.image(key)
	local frame: any
	if id then
		frame = UI.new("ImageLabel", { Image = id, ScaleType = Enum.ScaleType.Crop, BackgroundColor3 = Col.Bg, BorderSizePixel = 0 })
		if Art.Part[key] then frame.ImageRectSize = Art.Part[key] end
	else
		frame = UI.new("Frame", { BackgroundColor3 = Col.Bg, BorderSizePixel = 0 })
		UI.image("Tailpiece", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.5, 0.36), Parent = frame }, Col.Fog)
	end
	frame.Name = "Picture"
	for k, v in pairs(props) do if k ~= "Parent" then frame[k] = v end end
	frame.Parent = props.Parent
	return frame
end

-- a thin line that fills. set(part) moves it; set(part, true) puts it there at once
function Kit.track(height: number, props: any, color: any?): (any, (number, boolean?) -> ())
	local back = UI.new("Frame", { Name = "Track", BackgroundColor3 = Col.Rule, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, height) })
	local fill = UI.new("Frame", { Name = "Fill", BackgroundColor3 = color or Col.InkSoft, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = back })
	for k, v in pairs(props) do if k ~= "Parent" then back[k] = v end end
	back.Parent = props.Parent
	return back, function(part: number, now: boolean?)
		local size = UDim2.fromScale(math.clamp(part, 0, 1), 1)
		if now then fill.Size = size else UI.tween(fill, UI.Motion.Travel, { Size = size }) end
	end
end

function Kit.scroll(props: any, gap: number?): any
	local s = UI.new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Fog,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false,
	})
	if gap then UI.list(s, gap) end
	for k, v in pairs(props) do if k ~= "Parent" then s[k] = v end end
	s.Parent = props.Parent
	return s
end

function Kit.rule(props: any?): any
	local r = UI.new("Frame", { Name = "Rule", BackgroundColor3 = Col.Rule, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1) })
	for k, v in pairs(props or {}) do if k ~= "Parent" then r[k] = v end end
	if props and props.Parent then r.Parent = props.Parent end
	return r
end

-- a name on the left, a number on the right
function Kit.pair(L: Layout, name: string, value: string, props: any?, color: any?): any
	local row = UI.new("Frame", { Name = "Pair", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 26 or 34) })
	Kit.text(L, "Soft", name, { Size = UDim2.new(0.7, 0, 1, 0), Parent = row })
	Kit.text(L, "Figure", value, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or Col.Ink, Parent = row })
	for k, v in pairs(props or {}) do if k ~= "Parent" then row[k] = v end end
	if props and props.Parent then row.Parent = props.Parent end
	return row
end

-- a small filled word on a picture
function Kit.flag(L: Layout, text: string, color: any, parent: any): any
	local f = UI.new("Frame", { Name = "Flag", BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(0, 18), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = parent })
	UI.corner(f, UI.RadiusXS)
	UI.padding(f, 0, 6)
	Kit.text(L, "Key", text, { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextSize = 10, TextColor3 = Col.OnAlarm, ZIndex = 3, Parent = f })
	return f
end

-- one to three wedges and the card's rarity in words
local RARITY = { Common = { 1, Col.InkSoft }, Rare = { 2, UI.Grade.superior.color }, Legendary = { 3, UI.Grade.masterwork.color } } :: { [string]: { any } }
function Kit.rarity(L: Layout, word: string, props: any?): any
	local r = RARITY[word] or RARITY.Common
	local row = UI.new("Frame", { Name = "Rarity", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16) })
	UI.list(row, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	UI.pips(r[1], r[2], row, 12)
	Kit.text(L, "Key", word, { LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = r[2], Parent = row })
	for k, v in pairs(props or {}) do if k ~= "Parent" then row[k] = v end end
	if props and props.Parent then row.Parent = props.Parent end
	return row
end

---------------------------------------------------------------------------
-- Things to press
---------------------------------------------------------------------------
-- a bare button with a border; paint(on) shows whether it is the chosen one. plain: no border until hovered or chosen
function Kit.press(props: any, onClick: () -> (), plain: boolean?): (any, (boolean) -> (), any)
	local b = UI.new("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = plain and Col.Wine or Col.Surface2, BackgroundTransparency = plain and 1 or 0, BorderSizePixel = 0 })
	local stroke = UI.stroke(b, Col.Rule, 1, plain and 1 or 0)
	local on, over = false, false
	local function paint()
		stroke.Color = on and Col.Wine or over and Col.WineSoft or Col.Rule
		stroke.Thickness = (on and not plain) and 2 or 1
		if plain then
			stroke.Transparency = on and 0 or 1
			UI.tween(b, UI.Motion.State, { BackgroundTransparency = on and UI.Alpha.Wash or over and 0.95 or 1 })
		else
			b.BackgroundColor3 = on and Col.Wine:Lerp(Col.Surface, UI.Alpha.Wash) or Col.Surface2
		end
	end
	b.MouseEnter:Connect(function() over = true paint() end)
	b.MouseLeave:Connect(function() over = false paint() end)
	UI.selectable(b)
	b.Activated:Connect(onClick)
	for k, v in pairs(props) do if k ~= "Parent" then b[k] = v end end
	b.Parent = props.Parent
	return b, function(chosen: boolean) on = chosen paint() end, stroke
end

function Kit.button(L: Layout, text: string, onClick: () -> (), props: any, variant: string?): (any, any)
	local b, label = UI.button(text, onClick, props, variant)
	label.TextSize = L.phone and 11 or 12
	if not variant then b.BackgroundColor3 = Col.Surface end
	return b, label
end

-- a button that stands on the world gets the plate's ground behind it
function Kit.ground(button: any)
	local g = UI.new("Frame", { Name = "Ground", BackgroundColor3 = Col.HudPlate, BackgroundTransparency = UI.Alpha.HudPlate, BorderSizePixel = 0, AnchorPoint = button.AnchorPoint, Position = button.Position, Size = button.Size, ZIndex = 0, Parent = button.Parent })
	UI.corner(g, UI.Radius)
	button.ZIndex = 2
end

-- new things arrive: they slide 8 px and are simply there afterwards
function Kit.arrive(frame: any, dx: number?, dy: number?)
	local at = frame.Position
	frame.Position = at + UDim2.fromOffset(dx or 0, dy or 0)
	UI.tween(frame, UI.Motion.Panel, { Position = at })
end

function Kit.clear(frame: any)
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("GuiObject") then child:Destroy() end
	end
end

function Kit.count(n: number, one: string, many: string): string return n .. " " .. (n == 1 and one or many) end

return Kit
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionPages', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the four pages of the character window: stats, abilities, perk cards, jobs. Each draws the server's last state and asks for changes.
-- Dependencies: ProgressionKit (blocks and grid), ProgressionRules (previews with the server's own arithmetic), SkillData (job curve, weapon levels).
-- Public API: pages[name](ctx) -> { update(), first }. ctx: { stage, L, player, state(), ask(action, value), jobLevel(id), jobPart(id), openDraw(kind), knife() }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent:WaitForChild("ProgressionKit")) :: any
local Art = require(script.Parent:WaitForChild("ProgressionArt")) :: any
local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData")) :: any
local UI, C, K = Kit.UI, R.C, D.K
local Col = UI.Color
local new, text, prose = UI.new, Kit.text, Kit.prose
local X, Y = Enum.AutomaticSize.X, Enum.AutomaticSize.Y
local Right, Centre = Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local DECK_SHOWN = 60 -- cards listed in the deck, nearest first
local HOLD = { Wait = 0.4, Every = 0.07 } -- a held + keeps adding

local Pages: { [string]: (any) -> any } = {}

---------------------------------------------------------------------------
-- The two sides
---------------------------------------------------------------------------
-- left: header (small line, title, number), a scrolling list, a footer. On a phone the header gives its place to the list.
local function leftSide(ctx: any, small: string, title: string, footer: boolean): any
	local L = ctx.L
	local p = UI.panel({ Name = "Left", Position = UDim2.fromOffset(L.margin, L.top), Size = UDim2.new(0, L.left, 1, -L.top - L.margin), Parent = ctx.stage }, { frieze = not L.phone })
	local top = 0
	local side: any = { frame = p }
	if not L.phone then
		text(L, "Key", small, { Position = UDim2.fromOffset(L.pad, 32), Size = UDim2.new(1, -2 * L.pad, 0, 18), Parent = p })
		text(L, "PageTitle", title, { Position = UDim2.fromOffset(L.pad, 50), Size = UDim2.new(1, -2 * L.pad, 0, 34), Parent = p })
		side.number = text(L, "PageNumber", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.pad, 0, 34), Size = UDim2.fromOffset(150, 52), TextXAlignment = Right, Parent = p })
		top = 98
	end
	local foot = footer and L.footer or 0
	side.top = top
	side.list = Kit.scroll({ Name = "List", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top - foot), Parent = p })
	if footer then
		side.foot = new("Frame", { Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, foot), Parent = p })
		Kit.rule({ Parent = side.foot })
	end
	Kit.arrive(p, -8)
	return side
end

-- right: what is chosen. body scrolls, picture first; foot is as high as asked
local function rightSide(ctx: any): any
	local L = ctx.L
	local p = UI.panel({ Name = "Right", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.margin, 0, L.top), Size = UDim2.new(0, L.right, 1, -L.top - L.margin), Parent = ctx.stage })
	Kit.arrive(p, 8)
	local side: any = { frame = p }
	-- draws the chosen thing anew: returns the column to fill and the footer (nil when footHeight is 0)
	function side.open(picture: string, footHeight: number): (any, any)
		Kit.clear(p)
		local body = Kit.scroll({ Name = "Detail", Size = UDim2.new(1, 0, 1, -footHeight), Parent = p }, 0)
		Kit.picture(picture, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, L.picture), Parent = body })
		Kit.rule({ LayoutOrder = 2, Parent = body })
		local column = new("Frame", { Name = "Column", LayoutOrder = 3, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = body })
		UI.padding(column, L.phone and 10 or 18, L.pad)
		UI.list(column, L.phone and 6 or 10)
		local foot: any
		if footHeight > 0 then
			foot = new("Frame", { Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, footHeight), Parent = p })
			Kit.rule({ Parent = foot })
		end
		return column, foot
	end
	return side
end

local function counter(): () -> number
	local n = 0
	return function(): number n += 1 return n end
end

-- the name line of a detail: a large name, and a number when it has one
local function nameLine(L: any, name: string, value: string?, order: number, parent: any, color: any?): any
	local row = new("Frame", { Name = "Name", LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = parent })
	prose(L, "ThingName", name, { Size = UDim2.new(value and 0.74 or 1, 0, 0, 0), Parent = row })
	if value then
		text(L, "ThingNumber", value, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.3, 0, 0, L.phone and 28 or 40), TextXAlignment = Right, TextColor3 = color or Col.Ink, Parent = row })
	end
	return row
end

-- the footer's sentence on the left and a button on the right
local function footLine(L: any, foot: any, words: string, button: string?, onClick: (() -> ())?, variant: string?, color: any?)
	local w = button and (L.phone and 84 or 116) or 0
	prose(L, "Soft", words, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.pad, 0.5, 0), Size = UDim2.new(1, -2 * L.pad - w - 8, 0, 0), TextColor3 = color or Col.InkSoft, Parent = foot })
	if button and onClick then
		Kit.button(L, button, onClick, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -L.pad, 0.5, 0), Size = UDim2.fromOffset(w, 44), Parent = foot }, variant)
	end
end

-- a plate under the character that says a hand is waiting
local function waitingPlate(ctx: any, words: string, kind: string, bottom: number): any
	local L = ctx.L
	local p = UI.panel({ Name = "Waiting", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, -bottom), Size = UDim2.fromOffset(L.phone and L.centre - 8 or 480, L.phone and 60 or 76), Visible = false, Parent = ctx.stage }, { plate = true })
	UI.stroke(p, Col.WineSoft)
	prose(L, "Reading", words, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.phone and 10 or 22, 0.5, 0), Size = UDim2.new(1, L.phone and -96 or -150, 0, 0), Parent = p })
	Kit.button(L, "Draw", function() ctx.openDraw(kind) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -8 or -16, 0.5, 0), Size = UDim2.fromOffset(L.phone and 72 or 90, 46), Parent = p }, "primary")
	return p
end

---------------------------------------------------------------------------
-- CHARACTER
---------------------------------------------------------------------------
local VITALS = { { "Health", "Health", "Health" }, { "Stamina", "Stamina", "Stamina" }, { "Mana", "Mana", "Mana" } }

-- the weapons of a class this character has used: "Katana 24"
local function weaponsOf(player: Player, class: string): { { any } }
	local out = {}
	for weapon, of in pairs(K.Mastery.Class) do
		local xp = of == class and player:GetAttribute("WeaponXP_" .. weapon)
		if type(xp) == "number" then
			table.insert(out, { WEAPONS[weapon] and WEAPONS[weapon].Name or weapon, D.levelForXp("Weapon", xp) })
		end
	end
	table.sort(out, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
	return out
end

function Pages.Character(ctx: any): any
	local L, player = ctx.L, ctx.player
	local add: { [string]: number } = {} -- points placed here, not confirmed yet
	local chosen, takeBack = "Vigor", false
	local page: any = {}
	local left = leftSide(ctx, player:GetAttribute("CharacterName") or player.Name, "Combat Rating", true)
	local right = rightSide(ctx)
	UI.list(left.list, 0)

	local ratingLine, setRating
	if L.phone then
		local r = new("Frame", { LayoutOrder = 0, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = left.list })
		text(L, "StatName", "Combat Rating", { Position = UDim2.fromOffset(L.pad, 0), Size = UDim2.new(0.7, 0, 0, 32), Parent = r })
		ratingLine = text(L, "StatValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.pad, 0, 0), Size = UDim2.fromOffset(70, 32), TextXAlignment = Right, Parent = r })
		local _, set = Kit.track(3, { Position = UDim2.fromOffset(L.pad, 34), Size = UDim2.new(1, -2 * L.pad, 0, 3), Parent = r })
		setRating = set
	else
		ratingLine = left.number
		local _, set = Kit.track(4, { Position = UDim2.fromOffset(L.pad, 94), Size = UDim2.new(1, -2 * L.pad, 0, 4), Parent = left.frame })
		setRating = set
		left.list.Position, left.list.Size = UDim2.fromOffset(0, 104), UDim2.new(1, 0, 1, -104 - L.footer)
	end

	local function wanted(id: string): number return (ctx.state().stats[id] or 0) + (add[id] or 0) end
	local function planned(): { [string]: number }
		local out = {}
		for _, id in ipairs(C.Stats.Order) do out[id] = wanted(id) end
		return out
	end
	local function pointsLeft(): number
		local s = ctx.state()
		return s.free - (R.spent(planned()) - R.spent(s.stats))
	end
	local function canAdd(id: string): boolean
		local v = wanted(id)
		return v < R.capOf(planned(), id) and pointsLeft() >= R.stepCost(v + 1)
	end

	-- rows
	local rows: { [string]: any } = {}
	local order = counter()
	local function plus(id: string): boolean
		if not canAdd(id) then return false end
		add[id] = (add[id] or 0) + 1
		if chosen ~= id then chosen, takeBack = id, false end
		page.update()
		return true
	end
	for _, g in ipairs(C.Stats.Groups) do
		local title = text(L, "Key", g.name, { LayoutOrder = order(), Size = UDim2.new(1, 0, 0, L.phone and 28 or 38), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = left.list })
		UI.padding(title, 0, L.pad)
		for _, id in ipairs(g.stats) do
			local holder = new("Frame", { Name = "Row", LayoutOrder = order(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.row), Parent = left.list })
			local row, paint = Kit.press({ Name = id, Position = UDim2.fromOffset(L.phone and 4 or 14, 0), Size = UDim2.new(1, L.phone and -8 or -28, 1, 0), Parent = holder }, function()
				chosen, takeBack = id, false
				page.update()
			end, true)
			local nameWidth = L.phone and 108 or 134
			text(L, "StatName", id, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, nameWidth, 1, 0), Parent = row })
			local barEnd = L.phone and 96 or 104
			local bar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, nameWidth + 12, 0.5, -8), Size = UDim2.new(1, -nameWidth - 12 - barEnd, 0, 16), Parent = row })
			local _, set = Kit.track(4, { Position = UDim2.fromOffset(0, 10), Parent = bar })
			local marks = {}
			for i, at in ipairs({ 25, 50, 75 }) do
				marks[i] = { at = at, mark = text(L, "Mark", "\u{25BC}", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(at / 100, 0, 0, -2), Size = UDim2.fromOffset(12, 10), TextXAlignment = Centre, Parent = bar }) }
			end
			local value = text(L, "StatValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -52, 0, 0), Size = UDim2.new(0, 44, 1, 0), TextXAlignment = Right, Parent = row })
			local lock = text(L, "Key", "Locked", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(46, 16), TextXAlignment = Right, TextSize = 9, Visible = false, Parent = row })
			local button = Kit.button(L, "+", function() end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0), Size = UDim2.fromOffset(44, 44), Parent = row })
			button.Label.TextSize = 20
			-- a tap adds one; holding keeps adding
			local held = 0
			button.InputBegan:Connect(function(input: any)
				local t = input.UserInputType
				if not (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA) then return end
				held += 1
				local mine = held
				if not plus(id) then return end
				task.delay(HOLD.Wait, function()
					while held == mine and button.Parent and plus(id) do task.wait(HOLD.Every) end
				end)
			end)
			button.InputEnded:Connect(function() held += 1 end)
			button.MouseLeave:Connect(function() held += 1 end)
			rows[id] = { paint = paint, set = set, marks = marks, value = value, button = button, lock = lock, press = row }
		end
	end

	-- footer: points
	local pointsRow = new("Frame", { Name = "Points", BackgroundTransparency = 1, Position = UDim2.fromOffset(L.pad, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = left.foot })
	UI.list(pointsRow, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local points = text(L, "Points", "", { LayoutOrder = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = X, Parent = pointsRow })
	local pointsText = text(L, "Soft", "", { LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = X, Parent = pointsRow })
	local undo = Kit.button(L, "Undo", function() table.clear(add) page.update() end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -96 or -132, 0.5, 0), Size = UDim2.fromOffset(L.phone and 60 or 74, 44), Parent = left.foot })
	local confirm = Kit.button(L, "Confirm", function()
		local want = table.clone(add)
		table.clear(add)
		ctx.ask("place", want)
	end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -8 or -L.pad, 0.5, 0), Size = UDim2.fromOffset(L.phone and 82 or 100, 44), Parent = left.foot }, "primary")

	-- health, stamina and mana under the character
	local vitals: { [string]: any } = {}
	do
		local h = L.phone and 84 or 82
		local plate = UI.panel({ Name = "Vitals", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, L.phone and -8 or -L.margin), Size = UDim2.fromOffset(L.phone and L.centre - 8 or L.centre, h), Parent = ctx.stage }, { plate = true })
		for i, v in ipairs(VITALS) do
			local cell: any
			if L.phone then
				cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 6 + (i - 1) * 25), Size = UDim2.new(1, -20, 0, 22), Parent = plate })
			else
				cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new((i - 1) / 3, 14, 0, 12), Size = UDim2.new(1 / 3, -28, 1, -24), Parent = plate })
			end
			text(L, "Key", v[1], { Size = UDim2.new(0, 90, 0, 24), Parent = cell })
			local value = text(L, "Figure", "", { AnchorPoint = L.phone and Vector2.zero or Vector2.new(1, 0), Position = L.phone and UDim2.fromOffset(74, 0) or UDim2.fromScale(1, 0), Size = UDim2.new(0, L.phone and 46 or 120, 0, 24), TextXAlignment = Right, Parent = cell })
			local _, set = Kit.track(L.phone and 6 or 9, { Position = L.phone and UDim2.fromOffset(128, 9) or UDim2.fromOffset(0, 40), Size = L.phone and UDim2.new(1, -128, 0, 6) or UDim2.new(1, 0, 0, 9), Parent = cell }, Col[v[3]])
			vitals[v[2]] = { value = value, set = set }
		end
	end

	local function showVitals()
		local s = ctx.state()
		local who = ctx.who()
		local bonus = R.bonuses(who)
		local now, after = R.effects(s.stats, bonus), R.effects(planned(), bonus)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local have = {
			Health = hum and hum.Health / math.max(1, hum.MaxHealth) or 1,
			Stamina = char and (char:GetAttribute("Resolve") or 0) / math.max(1, char:GetAttribute("MaxResolve") or 1) or 1,
			Mana = char and (char:GetAttribute("Mana") or 0) / math.max(1, char:GetAttribute("MaxMana") or 1) or 1,
		} :: { [string]: number }
		for key, v in pairs(vitals) do
			v.value.Text = tostring(after[key])
			v.value.TextColor3 = after[key] > now[key] and Col.Verdigris or Col.Ink
			v.set(have[key])
		end
	end

	local function showDetail()
		local s = ctx.state()
		local before, value = s.stats[chosen], wanted(chosen)
		local column, foot = right.open(Art.stat(chosen), L.footer)
		local at = counter()
		nameLine(L, chosen, tostring(value), at(), column, value > before and Col.Verdigris or nil)
		prose(L, "Reading", C.Stats.Text[chosen], { LayoutOrder = at(), Parent = column })
		local old = R.lines(chosen, before)
		for i, line in ipairs(R.lines(chosen, value)) do
			Kit.pair(L, line[1], line[2], { LayoutOrder = at(), Parent = column }, old[i][2] ~= line[2] and Col.Verdigris or nil)
			Kit.rule({ LayoutOrder = at(), Parent = column })
		end
		if chosen ~= "Willpower" then
			local nextRow, opened
			for _, row in ipairs(R.opens(chosen)) do
				if row.at > value then nextRow = row break end
				if row.at > before then opened = row end
			end
			local function count(row: any): string
				local parts: { string } = {}
				if row.cards > 0 then table.insert(parts, Kit.count(row.cards, "card", "cards")) end
				if row.abilities > 0 then table.insert(parts, Kit.count(row.abilities, "ability", "abilities")) end
				return table.concat(parts, " and ")
			end
			if opened then
				prose(L, "Reading", "Opens " .. count(opened) .. ".", { LayoutOrder = at(), TextColor3 = Col.Verdigris, Parent = column })
			end
			if nextRow then
				text(L, "Key", "Next", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
				local head = new("Frame", { LayoutOrder = at(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 22 or 28), Parent = column })
				text(L, "StatName", chosen .. " " .. nextRow.at, { Size = UDim2.new(0.7, 0, 1, 0), Parent = head })
				text(L, "Soft", (nextRow.at - value) .. " to go", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Right, Parent = head })
				local _, set = Kit.track(4, { LayoutOrder = at(), Parent = column })
				set(value / nextRow.at, true)
				prose(L, "Reading", count(nextRow), { LayoutOrder = at(), Parent = column })
				local more = nextRow.cards + nextRow.abilities > 3
				prose(L, "Soft", table.concat(nextRow.names, ", ", 1, math.min(3, #nextRow.names)) .. (more and " and more" or ""), { LayoutOrder = at(), Parent = column })
			end
		end
		-- what a point costs up here
		if value >= C.Stats.Cap then
			local devoted = R.devoted(planned())
			local words = (devoted == nil or devoted == chosen) and "Past 100 this is your one devotion. Each point costs 3." or devoted .. " is your devotion. This stops at 100."
			prose(L, "Soft", words, { LayoutOrder = at(), Parent = column })
		elseif value >= C.Stats.Soft then
			prose(L, "Soft", "From here each point costs 2.", { LayoutOrder = at(), Parent = column })
		end
		-- weapons of this class
		local used = C.Stats.Support[chosen] and weaponsOf(player, chosen) or {}
		if #used > 0 then
			text(L, "Key", "Your weapons", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
			for _, w in ipairs(used) do Kit.pair(L, w[1], tostring(w[2]), { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 26), Parent = column }) end
		end
		-- respec, in two taps
		if before > 0 and next(add) == nil then
			local b = Kit.button(L, takeBack and ("Pay %d gold"):format(s.respec) or ("Take back %d points"):format(C.Respec.Points), function()
				if takeBack then
					takeBack = false
					ctx.ask("respec", chosen)
				else
					takeBack = true
					page.update()
				end
			end, { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 44), Parent = column })
			if takeBack then b.UIStroke.Color = Col.Alarm end
			if takeBack then prose(L, "Soft", "The points come back to place again.", { LayoutOrder = at(), Parent = column }) end
		end
		local locked = s.locks[chosen] == true
		footLine(L, foot, locked and "Locked. It stays as it is." or "Grows as you fight.", locked and "Unlock" or "Lock", function() ctx.ask("lock", { chosen, not locked }) end)
	end

	function page.update()
		local s = ctx.state()
		local n = pointsLeft()
		if n < 0 then table.clear(add) n = pointsLeft() end
		ratingLine.Text = tostring(s.rating)
		setRating(s.to > s.from and (s.xp - s.from) / (s.to - s.from) or 1)
		for id, r in pairs(rows) do
			local v, more = wanted(id), (add[id] or 0) > 0
			r.paint(id == chosen)
			r.set(v / 100)
			r.value.Text = tostring(v)
			r.value.TextColor3 = more and Col.Verdigris or Col.Ink
			for _, m in ipairs(r.marks) do m.mark.TextColor3 = v >= m.at and Col.Ink or Col.Fog end
			local open = n > 0
			r.button.Visible = open
			r.button.Active = canAdd(id)
			r.button.UIStroke.Color = r.button.Active and Col.WineSoft or Col.Rule
			r.lock.Visible = s.locks[id] == true and not open
		end
		local placing = next(add) ~= nil
		points.Text = tostring(n)
		points.Visible = n > 0
		pointsText.Text = n > 0 and (L.phone and placing and "" or n == 1 and "point to place" or "points to place") or placing and "" or "All points placed"
		undo.Visible, confirm.Visible = placing, placing
		showVitals()
		showDetail()
	end
	page.vitals = showVitals
	page.first = rows.Light.press
	return page
end

---------------------------------------------------------------------------
-- ABILITIES
---------------------------------------------------------------------------
local ANSWER = {
	P = "Enemies can parry or block it.", R = "Enemies can parry it, or send it back from afar.", G = "It breaks a block. Enemies must parry or dodge.",
	D = "Enemies can only dodge it.", N = "Enemies see no sign.",
} :: { [string]: string }

function Pages.Abilities(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local left = leftSide(ctx, "Learned", "Abilities", false)
	local right = rightSide(ctx)
	UI.list(left.list, 0)
	UI.padding(left.list, 2, L.phone and 4 or 14)
	local chosen: string? = nil
	local moving = false
	local rowHeight = L.phone and 60 or 74

	local plate = waitingPlate(ctx, "A new ability is waiting", "ability", L.phone and 124 or L.margin + L.slot + 14)
	-- six slots under the character
	local slots: { any } = {}
	local across = #C.Abilities.Slots / L.slotRows
	local width = L.phone and L.centre - 8 or L.centre
	local bar = new("Frame", { Name = "Slots", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, L.phone and -6 or -L.margin), Size = UDim2.fromOffset(width, L.slot * L.slotRows + 4 * (L.slotRows - 1)), BackgroundTransparency = 1, Parent = ctx.stage })
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(L.phone and 4 or 8, 4), CellSize = UDim2.fromOffset((width - (across - 1) * (L.phone and 4 or 8)) / across, L.slot), SortOrder = Enum.SortOrder.LayoutOrder, Parent = bar })
	local function fits(i: number): boolean
		local a = chosen and R.Abilities.ById[chosen]
		return a ~= nil and R.fits(i, a.kind)
	end
	for i = 1, #C.Abilities.Slots do
		local b, _, stroke = Kit.press({ Name = "Slot" .. i, LayoutOrder = i, ClipsDescendants = true, Parent = bar }, function()
			local s = ctx.state()
			local here = s.slots[i]
			local placed = chosen and table.find(s.slots, chosen)
			if chosen and (moving or not placed) and fits(i) and here ~= chosen then
				moving = false
				ctx.ask("equip", { i, chosen })
			elseif here ~= "" then
				chosen, moving = here, false
				page.update()
			end
		end)
		slots[i] = { press = b, stroke = stroke }
	end

	local list: { [string]: any } = {}
	local shown = ""
	local function showList()
		local s = ctx.state()
		local key = table.concat(s.abilities, " ") .. "|" .. table.concat(s.slots, " ")
		if key ~= shown then
			shown = key
			Kit.clear(left.list)
			table.clear(list)
			local order = counter()
			if #s.abilities == 0 then
				local none = prose(L, "Soft", s.abilityHand and "None yet. Your first is waiting." or "None yet. The first comes at Combat Rating " .. C.Abilities.First .. ".", { LayoutOrder = order(), Parent = left.list })
				new("UIPadding", { PaddingLeft = UDim.new(0, L.phone and 4 or 10), Parent = none })
			end
			for _, id in ipairs(s.abilities) do
				local a = R.Abilities.ById[id]
				local row, paint = Kit.press({ Name = id, LayoutOrder = order(), Size = UDim2.new(1, 0, 0, rowHeight), Parent = left.list }, function()
					chosen, moving = id, false
					page.update()
				end, true)
				local pw, ph = L.phone and 60 or 80, L.phone and 46 or 60
				Kit.picture(Art.ability(a), { Position = UDim2.new(0, 6, 0.5, -ph / 2), Size = UDim2.fromOffset(pw, ph), Parent = row })
				text(L, "StatName", a.name, { Position = UDim2.new(0, pw + 18, 0.5, -24), Size = UDim2.new(1, -pw - 60, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
				text(L, "Soft", a.group .. ", " .. string.lower(C.Abilities.KindNames[a.kind]), { Position = UDim2.new(0, pw + 18, 0.5, 0), Size = UDim2.new(1, -pw - 60, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
				local slot = table.find(s.slots, id)
				if slot then UI.keycap(tostring(slot), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(24, 24), Parent = row }) end
				list[id] = { paint = paint, press = row }
			end
			-- the first spells of the game, with keys of their own
			local title = text(L, "Key", "Known by everyone", { LayoutOrder = order(), Size = UDim2.new(1, 0, 0, 44), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = left.list })
			UI.padding(title, 4, 6)
			for _, id in ipairs(K.Spells.Order) do
				local sp = K.Spells[id]
				local row = new("Frame", { Name = id, LayoutOrder = order(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 48), Parent = left.list })
				text(L, "StatName", sp.name, { Position = UDim2.fromOffset(6, 2), Size = UDim2.new(1, -50, 0, 22), Parent = row })
				text(L, "Soft", ("%d mana, %g s"):format(sp.cost, sp.cooldown), { Position = UDim2.fromOffset(6, 24), Size = UDim2.new(1, -50, 0, 20), Parent = row })
				UI.keycap(ctx.spellKey(sp), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(24, 24), Parent = row })
			end
		end
		for id, r in pairs(list) do r.paint(id == chosen) end
	end

	local function showSlots()
		local s = ctx.state()
		local placed = chosen and table.find(s.slots, chosen)
		local choosing = chosen ~= nil and (moving or not placed)
		for i, slot in ipairs(slots) do
			local id = s.slots[i]
			local b = slot.press
			Kit.clear(b)
			local a = R.Abilities.ById[id]
			local go = choosing and fits(i) and id ~= chosen
			if a then Kit.picture(Art.ability(a), { Size = UDim2.new(1, 0, 0, L.slotPicture), Parent = b }) end
			UI.keycap(tostring(i), { Position = UDim2.fromOffset(5, 5), ZIndex = 3, Parent = b })
			if not L.phone then
				text(L, "Key", C.Abilities.SlotNames[i], { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Centre, TextSize = 10, TextColor3 = go and Col.Verdigris or Col.InkSoft, Parent = b })
			elseif not a then
				text(L, "Key", C.Abilities.SlotNames[i], { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 14), TextXAlignment = Centre, TextSize = 9, TextColor3 = go and Col.Verdigris or Col.InkSoft, Parent = b })
			end
			slot.stroke.Color = go and Col.Verdigris or (id ~= "" and id == chosen) and Col.Wine or Col.Fog
			slot.stroke.Thickness = (go or (id ~= "" and id == chosen)) and 2 or 1
		end
	end

	local function showDetail()
		local s = ctx.state()
		local a = chosen and R.Abilities.ById[chosen]
		if not a then
			local column = right.open("storm", 0)
			nameLine(L, "No ability yet", nil, 1, column)
			prose(L, "Reading", s.abilityHand and "Draw, and choose your first from three." or "At Combat Rating " .. C.Abilities.First .. " you choose your first from three.", { LayoutOrder = 2, Parent = column })
			return
		end
		local column, foot = right.open(Art.ability(a), L.footer)
		local at = counter()
		nameLine(L, a.name, nil, at(), column)
		local level, stat, from = R.abilityLevel(a, s.stats)
		local line = new("Frame", { LayoutOrder = at(), Visible = stat ~= nil or level > 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Parent = column })
		local _, pips = UI.pips(C.Abilities.Levels, Col.Ink, line, 11)
		pips[1].Parent.Position = UDim2.fromOffset(0, 4)
		for i, p in ipairs(pips) do
			if i > level then if p:IsA("ImageLabel") then p.ImageColor3 = Col.Fog else p.BackgroundColor3 = Col.Fog end end
		end
		text(L, "Key", "Level " .. level, { Position = UDim2.fromOffset(76, 0), Size = UDim2.new(0, 80, 1, 0), Parent = line })
		text(L, "Soft", stat and (L.phone and "%s %d" or "Next at %s %d"):format(stat, from or 0) or "Highest level", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(1, -150, 1, 0), TextXAlignment = Right, TextTruncate = Enum.TextTruncate.AtEnd, Parent = line })
		prose(L, "Reading", a.effect, { LayoutOrder = at(), Parent = column })
		if a.charged ~= "" then
			text(L, "Key", "Hold to charge", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 24), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
			prose(L, "Reading", a.charged, { LayoutOrder = at(), Parent = column })
		end
		local facts = new("Frame", { LayoutOrder = at(), Visible = a.damage > 0 or a.cost > 0 or a.cooldown > 0, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 54 or 74), Parent = column })
		Kit.rule({ Parent = facts })
		Kit.rule({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Parent = facts })
		for i, f in ipairs({ { a.damage > 0 and tostring(a.damage) or "None", "Damage" }, { a.cost > 0 and tostring(a.cost) or "None", a.magic and "Mana" or "Stamina" }, { a.cooldown > 0 and a.cooldown .. " s" or "None", "Cooldown" } }) do
			local cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale((i - 1) / 3, 0), Size = UDim2.fromScale(1 / 3, 1), Parent = facts })
			text(L, "Fact", f[1], { Position = UDim2.fromOffset(0, L.phone and 6 or 10), Size = UDim2.new(1, 0, 0, L.phone and 24 or 32), TextXAlignment = Centre, Parent = cell })
			text(L, "Key", f[2], { Position = UDim2.fromOffset(0, L.phone and 30 or 44), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Centre, Parent = cell })
		end
		prose(L, "Soft", ANSWER[a.answer], { LayoutOrder = at(), Parent = column })
		if not C.Abilities.Castable[a.id] then
			prose(L, "Soft", "You can learn and place it. Using it in a fight comes later.", { LayoutOrder = at(), Parent = column })
		end
		local slot = table.find(s.slots, a.id)
		if slot and not moving then
			footLine(L, foot, "In slot " .. slot, "Move", function() moving = true page.update() end)
		elseif slot then
			footLine(L, foot, "Choose a lit slot", "Take out", function() moving = false ctx.ask("equip", { slot, "" }) end)
		else
			footLine(L, foot, "Choose a lit slot for " .. a.name)
		end
	end

	function page.update()
		local s = ctx.state()
		if not (chosen and table.find(s.abilities, chosen)) then chosen, moving = s.abilities[1], false end
		if left.number then left.number.Text = tostring(#s.abilities) end
		plate.Visible = s.abilityHand ~= nil
		showList()
		showSlots()
		showDetail()
		page.first = chosen and list[chosen] and list[chosen].press or slots[1].press
	end
	return page
end

---------------------------------------------------------------------------
-- PERKS
---------------------------------------------------------------------------
local BONUS = {
	{ "Health", "Health", "" }, { "Stamina", "Stamina", "" }, { "Mana", "Mana", "" }, { "Poise", "Poise", "" }, { "Carry", "Carry weight", "" },
	{ "Light", "Light weapon damage", "%" }, { "Medium", "Medium weapon damage", "%" }, { "Heavy", "Heavy weapon damage", "%" }, { "Ranged", "Bow damage", "%" },
	{ "Spell", "Spell damage", "%" }, { "Resist", "Resistance", "%" }, { "Healing", "Healing received", "%" }, { "StaminaReturn", "Stamina return", "%" }, { "ManaReturn", "Mana return", "%" },
}
local MOST = R.handsDue(C.Rating.Max)

function Pages.Perks(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local deck, chosen = false, nil :: string?
	local left = leftSide(ctx, "Your cards", "Perks", false)
	local right = rightSide(ctx)
	local plate = waitingPlate(ctx, "A new card is waiting", "perk", L.phone and 8 or L.margin)

	-- yours, or the deck
	local switch = new("Frame", { Name = "Switch", BackgroundTransparency = 1, Position = UDim2.fromOffset(L.phone and 8 or 20, left.top + (L.phone and 6 or 0)), Size = UDim2.new(1, L.phone and -16 or -40, 0, 44), Parent = left.frame })
	local setYours, setDeck
	for i, name in ipairs({ "Yours", "Deck" }) do
		local b, set = UI.tabButton(name, switch)
		b.Position, b.Size = UDim2.new((i - 1) / 2, i == 2 and 4 or 0, 0, 0), UDim2.new(0.5, -4, 1, 0)
		b.TextSize = L.phone and 11 or 12
		b.Activated:Connect(function()
			deck, chosen = i == 2, nil
			page.update(true)
		end)
		if i == 1 then setYours = set else setDeck = set end
	end
	local under = left.top + (L.phone and 56 or 54)
	left.list.Position, left.list.Size = UDim2.fromOffset(0, under), UDim2.new(1, 0, 1, -under)
	local gap = L.phone and 6 or 9
	UI.padding(left.list, L.phone and 2 or 4, L.phone and 8 or 20)
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(gap, gap), CellSize = UDim2.new(1 / L.tiles, -math.ceil(gap * (L.tiles - 1) / L.tiles) - 1, 0, L.tileHeight), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left.list })

	local tiles: { [string]: any } = {}
	local function nearest(): { any }
		local s, who = ctx.state(), ctx.who()
		local out: { any } = {}
		for _, c in ipairs(R.Perks.List) do
			if R.inDeck(c) and not table.find(s.perks, c.id) and not table.find(s.burned, c.id) then
				local ok, off = R.meets(who, c.asks)
				table.insert(out, { card = c, off = ok and -1 or off })
			end
		end
		table.sort(out, function(a, b) return a.off < b.off or (a.off == b.off and a.card.order < b.card.order) end)
		local cards = {}
		if s.marked then table.insert(cards, R.Perks.ById[s.marked]) end
		for _, e in ipairs(out) do
			if #cards >= DECK_SHOWN then break end
			if e.card.id ~= s.marked then table.insert(cards, e.card) end
		end
		return cards
	end
	local cards: { any } = {}
	local shown = ""
	local function showTiles()
		local s, who = ctx.state(), ctx.who()
		cards = {}
		if deck then
			cards = nearest()
		else
			for i = #s.perks, 1, -1 do table.insert(cards, R.Perks.ById[s.perks[i]]) end -- the newest first
			if s.marked then table.insert(cards, R.Perks.ById[s.marked]) end
		end
		local ids = {}
		for i, c in ipairs(cards) do ids[i] = c.id .. (R.asleep(c, who) and "-" or "") end
		local key = tostring(deck) .. table.concat(ids, " ") .. tostring(s.marked)
		if key == shown then return end
		shown = key
		Kit.clear(left.list)
		table.clear(tiles)
		for i, c in ipairs(cards) do
			local tile, paint = Kit.press({ Name = c.id, LayoutOrder = i, Parent = left.list }, function() chosen = c.id page.update() end)
			local asleep = R.asleep(c, who)
			local pic = Kit.picture(Art.card(c), { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 0, L.tilePicture), Parent = tile })
			if asleep and pic:IsA("ImageLabel") then pic.ImageTransparency = 0.55 end
			prose(L, "TileName", c.name, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 1, -(L.tileHeight - L.tilePicture) / 2), Size = UDim2.new(1, -8, 0, 0), TextXAlignment = Centre, TextColor3 = asleep and Col.InkFaint or Col.Ink, Parent = tile })
			if c.id == s.marked then Kit.flag(L, "Marked", Col.Alarm, tile)
			elseif asleep and not deck then Kit.flag(L, "Asleep", Col.InkFaint, tile) end
			tiles[c.id] = { paint = paint, press = tile }
		end
	end

	local function totals(foot: any)
		local s = R.bonuses(ctx.who())
		text(L, "Key", "All cards together", { Position = UDim2.fromOffset(L.pad, 12), Size = UDim2.new(1, -2 * L.pad, 0, 20), Parent = foot })
		local list = Kit.scroll({ Position = UDim2.fromOffset(L.pad, 36), Size = UDim2.new(1, -2 * L.pad, 1, -42), Parent = foot }, 0)
		local n = 0
		for i, b in ipairs(BONUS) do
			if s[b[1]] then n += 1 Kit.pair(L, b[2], "+" .. s[b[1]] .. b[3], { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 30), Parent = list }, Col.Verdigris) end
		end
		for _, j in ipairs(R.Jobs.List) do
			local v = s["XP " .. j.id]
			if v then n += 1 Kit.pair(L, j.id .. " XP", "+" .. v .. "%", { LayoutOrder = 100, Size = UDim2.new(1, 0, 0, 30), Parent = list }, Col.Verdigris) end
		end
		if n == 0 then prose(L, "Soft", "Nothing yet.", { Parent = list }) end
	end

	local function showDetail()
		local s, who = ctx.state(), ctx.who()
		local c = chosen and R.Perks.ById[chosen]
		if not c then
			local column = right.open("spellblade", 0)
			nameLine(L, "No cards yet", nil, 1, column)
			prose(L, "Reading", s.hand and "Draw, and choose your first card from three." or "At Combat Rating " .. C.Perks.Every .. " you choose your first card from three.", { LayoutOrder = 2, Parent = column })
			prose(L, "Soft", "Look through the deck to see what your stats and jobs can bring you.", { LayoutOrder = 3, Parent = column })
			return
		end
		local mine = table.find(s.perks, c.id) ~= nil
		local ready = R.meets(who, c.asks)
		local canPick = not mine and s.picksLeft > 0 and s.hand ~= nil and ready
		local column, foot = right.open(Art.card(c), mine and (L.phone and 0 or 226) or (canPick and L.footer * 2 or L.footer))
		local at = counter()
		nameLine(L, c.name, nil, at(), column)
		Kit.rarity(L, c.rarity, { LayoutOrder = at(), Parent = column })
		prose(L, "Reading", c.effect, { LayoutOrder = at(), Parent = column })
		prose(L, "Reading", c.bonusText, { LayoutOrder = at(), TextColor3 = Col.Verdigris, Parent = column })
		if not C.Perks.Working[c.id] then
			prose(L, "Soft", "For now only the green line works.", { LayoutOrder = at(), Parent = column })
		end
		if mine and R.asleep(c, who) then
			prose(L, "Soft", R.closed(c, s.stats) and "Asleep: it does not go with your devotion." or "Asleep until you meet what it asks for.", { LayoutOrder = at(), TextColor3 = Col.Alarm, Parent = column })
		end
		text(L, "Key", "Asks for", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
		for _, a in ipairs(c.asks :: { any }) do
			local ok, off = R.ask(who, a[1], a[2])
			Kit.pair(L, R.askText({ a }), ok and "Met" or a[2] == 0 and "" or string.find(a[1], "^after ") and "" or off .. " to go", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 28), Parent = column }, ok and Col.Verdigris or Col.InkSoft)
		end
		if mine then
			if foot then totals(foot) end
			return
		end
		local marked = s.marked == c.id
		local markFoot = foot
		if canPick then
			local pickFoot = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0.5, 0), Parent = foot })
			footLine(L, pickFoot, "Take it instead of the waiting hand.", "Take it", function() ctx.ask("pick", c.id) end, "primary")
			markFoot = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0.5, 0), Parent = foot })
			Kit.rule({ Parent = markFoot })
		end
		footLine(L, markFoot, marked and (ready and "Marked. It comes within three hands." or "Marked. It comes once you meet it.") or "Mark it and it comes sooner.", marked and "Unmark" or "Mark", function() ctx.ask("mark", c.id) end)
	end

	function page.update(jump: boolean?)
		local s = ctx.state()
		setYours(not deck)
		setDeck(deck)
		if left.number then left.number.Text = ('%d<font size="16" color="#%s"> of %d</font>'):format(#s.perks, Col.InkSoft:ToHex(), MOST) end
		plate.Visible = s.hand ~= nil
		showTiles()
		if not (chosen and tiles[chosen]) then chosen = cards[1] and cards[1].id or nil end
		for id, t in pairs(tiles) do t.paint(id == chosen) end
		showDetail()
		if jump then left.list.CanvasPosition = Vector2.zero end
		page.first = chosen and tiles[chosen] and tiles[chosen].press or switch:FindFirstChildOfClass("TextButton")
	end
	return page
end

---------------------------------------------------------------------------
-- JOBS
---------------------------------------------------------------------------
-- the first level whose perk is still to be chosen, or nil
local function choiceOf(ctx: any, job: any): number?
	if not C.Jobs.Live[job.id] then return nil end
	local own = ctx.state().jobPerks[job.id] or {}
	for _, p in ipairs(job.perks) do
		if ctx.jobLevel(job.id) >= p[1] and not own[tostring(p[1])] then return p[1] end
	end
	return nil
end
function Pages.jobChoices(ctx: any): number
	local n = 0
	for _, j in ipairs(R.Jobs.List) do if choiceOf(ctx, j) then n += 1 end end
	return n
end

function Pages.Jobs(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local left = leftSide(ctx, "Shared by all your characters", "Jobs", false)
	local right = rightSide(ctx)
	local chosen, sure = "Mining", nil :: string?
	local gap = L.phone and 6 or 9
	UI.padding(left.list, L.phone and 6 or 2, L.phone and 8 or 20)
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(gap, gap), CellSize = UDim2.new(0.5, -math.ceil(gap / 2) - 1, 0, L.jobHeight), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left.list })

	local tiles: { [string]: any } = {}
	for i, j in ipairs(R.Jobs.List) do
		local live = C.Jobs.Live[j.id] == true
		local tile, paint = Kit.press({ Name = j.id, LayoutOrder = live and i or 100 + i, Parent = left.list }, function() chosen, sure = j.id, nil page.update() end)
		local pic = Kit.picture(Art.job(j.id), { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 0, L.jobPicture), Parent = tile })
		if not live and pic:IsA("ImageLabel") then pic.ImageTransparency = 0.55 end
		text(L, "TileTitle", j.id, { Position = UDim2.fromOffset(L.phone and 8 or 10, L.jobPicture), Size = UDim2.new(1, -50, 0, L.jobHeight - L.jobPicture - 3), TextColor3 = live and Col.Ink or Col.InkFaint, Parent = tile })
		local level = text(L, "Figure", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, L.phone and -8 or -10, 0, L.jobPicture), Size = UDim2.fromOffset(40, L.jobHeight - L.jobPicture - 3), TextXAlignment = Right, Parent = tile })
		local track, set = Kit.track(3, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Parent = tile })
		track.Visible = live
		local flag = Kit.flag(L, "Choose", Col.Alarm, tile)
		tiles[j.id] = { paint = paint, press = tile, level = level, set = set, flag = flag, live = live, job = j }
	end

	local function showDetail()
		local j = R.Jobs.ById[chosen]
		local live, level = C.Jobs.Live[j.id] == true, ctx.jobLevel(j.id)
		local own = ctx.state().jobPerks[j.id] or {}
		local column = right.open(Art.job(j.id), 0)
		local at = counter()
		nameLine(L, j.id, live and tostring(level) or nil, at(), column)
		if live then
			local _, set = Kit.track(4, { LayoutOrder = at(), Parent = column })
			set(ctx.jobPart(j.id), true)
		else
			prose(L, "Soft", "Not in the game yet.", { LayoutOrder = at(), Parent = column })
		end
		prose(L, "Reading", j.text, { LayoutOrder = at(), Parent = column })
		for _, o in ipairs(j.opens) do
			if o[1] > level then prose(L, "Soft", ("At %d: %s"):format(o[1], o[2]), { LayoutOrder = at(), Parent = column }) break end
		end
		if j.id == "Hunting" then
			local knife = ctx.knife()
			prose(L, "Soft", knife and ("Skinning knife: %s"):format(knife.mat) or "No skinning knife. Forge one at an anvil.", { LayoutOrder = at(), Parent = column })
		end
		for _, p in ipairs(j.perks) do
			local reached, pick = live and level >= p[1], own[tostring(p[1])]
			Kit.rule({ LayoutOrder = at(), Parent = column })
			local row = new("Frame", { LayoutOrder = at(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = column })
			text(L, "Figure", tostring(p[1]), { Size = UDim2.fromOffset(44, 24), TextColor3 = reached and Col.Ink or Col.InkFaint, Parent = row })
			local cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -44, 0, 0), AutomaticSize = Y, Parent = row })
			UI.list(cell, 6)
			if pick then
				prose(L, "TileTitle", p[1 + pick][1], { LayoutOrder = 1, Parent = cell })
				prose(L, "Soft", p[1 + pick][2], { LayoutOrder = 2, Parent = cell })
			elseif reached then
				text(L, "Key", "Choose one, for good", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 22), TextColor3 = Col.Alarm, Parent = cell })
				for i = 1, 2 do
					local key = p[1] .. "/" .. i
					local b, _, stroke = Kit.press({ LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, 44), AutomaticSize = Y, Parent = cell }, function()
						if sure == key then
							sure = nil
							ctx.ask("jobPerk", { j.id, p[1], i })
						else
							sure = key
							page.update()
						end
					end)
					stroke.Color = Col.Alarm
					UI.padding(b, 9, 12)
					UI.list(b, 2)
					prose(L, "TileTitle", p[1 + i][1], { LayoutOrder = 1, Parent = b })
					prose(L, "Soft", p[1 + i][2], { LayoutOrder = 2, Parent = b })
					if sure == key then prose(L, "Key", "Tap again to choose it", { LayoutOrder = 3, TextColor3 = Col.Alarm, Parent = b }) end
				end
			else
				prose(L, "Soft", p[2][1] .. " or " .. p[3][1], { TextColor3 = Col.InkFaint, Parent = cell })
			end
		end
		if live then prose(L, "Soft", "Job perks can be chosen now. What they do comes job by job.", { LayoutOrder = at(), Parent = column }) end
	end

	function page.update()
		for id, t in pairs(tiles) do
			t.paint(id == chosen)
			t.level.Text = t.live and tostring(ctx.jobLevel(id)) or ""
			t.set(t.live and ctx.jobPart(id) or 0)
			t.flag.Visible = choiceOf(ctx, t.job) ~= nil
		end
		showDetail()
		page.first = tiles[chosen].press
	end
	return page
end

return Pages
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionDraw', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the draw: three to five cards stand in the middle of the screen and one is kept. The server dealt them; this shows them and sends the choice.
-- Dependencies: ProgressionKit, ProgressionArt, ProgressionRules.
-- Public API: Draw.build(ctx, kind, onClose) -> { update(), first }. kind: "perk" or "ability". ctx as in ProgressionPages.

local Kit = require(script.Parent:WaitForChild("ProgressionKit")) :: any
local Art = require(script.Parent:WaitForChild("ProgressionArt")) :: any
local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local UI, C = Kit.UI, R.C
local Col = UI.Color
local new, text, prose = UI.new, Kit.text, Kit.prose
local Centre = Enum.TextXAlignment.Center

local EDGE = 3 -- room for the border of the lifted card
local DEAL = 0.06 -- between one card arriving and the next

local Draw = {}

local function fact(L: any, name: string, value: string, order: number, parent: any)
	Kit.pair(L, name, value, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, L.phone and 18 or 28), Parent = parent })
end

function Draw.build(ctx: any, kind: string, onClose: () -> ()): any
	local L = ctx.L
	local perk = kind == "perk"
	local K = L.card
	local LIFT = K.lift -- how far the chosen card stands above the others
	local draw: any = {}
	local chosen: string? = nil
	local burning, dealt = false, ""
	local width = workspace.CurrentCamera.ViewportSize.X / select(2, Kit.layout())

	-- header
	local head = UI.panel({ Name = "Head", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, L.phone and 0 or 34), Size = UDim2.fromOffset(L.phone and 420 or 520, L.phone and 42 or 104), Parent = ctx.stage }, { plate = true })
	UI.topRule(head, Col.Gold)
	local rating = text(L, "Key", "", { Position = UDim2.fromOffset(0, L.phone and 4 or 14), Size = UDim2.new(1, 0, 0, L.phone and 12 or 18), TextXAlignment = Centre, Parent = head })
	text(L, "ThingName", perk and "Choose one card" or "Choose one ability", { Position = UDim2.fromOffset(0, L.phone and 15 or 34), Size = UDim2.new(1, 0, 0, L.phone and 24 or 42), TextXAlignment = Centre, Parent = head })
	if not L.phone then UI.divider({ Position = UDim2.new(0, 60, 1, -20), Size = UDim2.new(1, -120, 0, 9), Parent = head }, { wedge = true, gold = true }) end
	Kit.arrive(head, 0, -8)
	local later = Kit.button(L, "Later", onClose, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, L.phone and -8 or -L.margin, 0, L.phone and 1 or L.margin), Size = UDim2.fromOffset(L.phone and 76 or 110, 44), Parent = ctx.stage })
	Kit.ground(later)

	-- the cards: a row in the middle, wider than the screen only on a phone (then it scrolls)
	local row = new("ScrollingFrame", {
		Name = "Cards", BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, Selectable = false,
		ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(0, K.top - LIFT - EDGE), Size = UDim2.new(1, 0, 0, K.height + LIFT + 2 * EDGE), Parent = ctx.stage,
	})
	local foot = UI.panel({ Name = "Footer", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, L.phone and 0 or -34), Size = UDim2.fromOffset(L.phone and 520 or 680, L.phone and 62 or 108), Parent = ctx.stage }, { plate = true })

	local cards: { [string]: any } = {}
	local function list(): { string } return (perk and ctx.state().hand or ctx.state().abilityHand) or {} end

	local function fillPerk(c: any, column: any)
		Kit.rarity(L, c.rarity, { LayoutOrder = 2, Parent = column })
		prose(L, "Reading", c.effect, { LayoutOrder = 3, Parent = column })
		prose(L, "Reading", c.bonusText, { LayoutOrder = 4, TextColor3 = Col.Verdigris, Parent = column })
		if not C.Perks.Working[c.id] then prose(L, "Soft", "For now only the green line works.", { LayoutOrder = 5, Parent = column }) end
	end
	local function fillAbility(a: any, column: any)
		text(L, "Key", a.group .. ", " .. C.Abilities.KindNames[a.kind], { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 16), Parent = column })
		prose(L, "Reading", a.effect, { LayoutOrder = 3, Parent = column })
		if a.damage > 0 then fact(L, "Damage", tostring(a.damage), 4, column) end
		if a.cost > 0 then fact(L, a.magic and "Mana" or "Stamina", tostring(a.cost), 5, column) end
		if a.cooldown > 0 then fact(L, "Cooldown", a.cooldown .. " s", 6, column) end
		if not C.Abilities.Castable[a.id] then prose(L, "Soft", "Using it in a fight comes later.", { LayoutOrder = 7, Parent = column }) end
	end

	local function deal(ids: { string })
		Kit.clear(row)
		table.clear(cards)
		local n = #ids
		local w = L.phone and (n > 3 and K.peek or K.width) or math.min(K.width, (width - 2 * L.margin - (n - 1) * K.gap) / n)
		local total = n * w + (n - 1) * K.gap
		row.CanvasSize = UDim2.fromOffset(total > width and total + 16 or 0, 0)
		local left = total > width and 8 or (width - total) / 2
		local things = {}
		for i, id in ipairs(ids) do things[i] = perk and R.Perks.ById[id] or R.Abilities.ById[id] end
		local pictures = Art.hand(things)
		for i, id in ipairs(ids) do
			local c = things[i]
			local at = UDim2.fromOffset(left + (i - 1) * (w + K.gap), LIFT + EDGE)
			local card, paint = Kit.press({ Name = id, Position = at, Size = UDim2.fromOffset(w, K.height), Parent = row }, function()
				chosen, burning = id, false
				draw.update()
			end)
			card.BackgroundColor3 = Col.Surface
			Kit.picture(pictures[i], { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 0, K.picture), Parent = card })
			local column = Kit.scroll({ Name = "Text", Position = UDim2.fromOffset(K.pad, K.picture + (L.phone and 6 or 16)), Size = UDim2.new(1, -2 * K.pad, 1, -K.picture - (L.phone and 10 or 26)), Active = false, Parent = card }, L.phone and 4 or 10)
			prose(L, "CardName", c.name, { LayoutOrder = 1, Parent = column })
			if perk then fillPerk(c, column) else fillAbility(c, column) end
			local flag = Kit.flag(L, "Frozen", Col.InkFaint, card)
			cards[id] = { card = card, paint = paint, at = at, flag = flag }
			-- dealt one after another
			if not UI.Settings.ReducedMotion then
				card.Visible = false
				task.delay((i - 1) * DEAL, function()
					if not card.Parent then return end
					card.Visible = true
					card.Position = at + UDim2.fromOffset(0, 8)
					UI.tween(card, UI.Motion.Panel, { Position = id == chosen and at - UDim2.fromOffset(0, LIFT) or at })
				end)
			end
		end
	end

	local function showFoot(ids: { string })
		Kit.clear(foot)
		local s = ctx.state()
		local h, y = 44, L.phone and 16 or 48
		local name = chosen and (perk and R.Perks.ById[chosen] or R.Abilities.ById[chosen]).name or ""
		local tip = perk and "The others go back into your deck." or "The others can come again."
		if perk and s.frozen == chosen then tip = name .. " is frozen. It waits for your next hand." end
		if burning then tip = "You will never see " .. name .. " again." end
		text(L, "Soft", tip, { Position = UDim2.fromOffset(0, L.phone and 1 or 14), Size = UDim2.new(1, 0, 0, L.phone and 16 or 24), TextXAlignment = Centre, TextColor3 = burning and Col.Alarm or Col.InkSoft, Parent = foot })
		local keepWidth, side = L.phone and 200 or 260, L.phone and 130 or 170
		Kit.button(L, perk and "Keep this card" or "Learn this ability", function()
			if chosen then ctx.ask(perk and "keep" or "keepAbility", chosen) end
		end, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(keepWidth, h), Parent = foot }, "primary")
		if not perk then return end
		if s.rating >= C.Perks.FreezeFrom then
			Kit.button(L, s.frozen == chosen and "Thaw" or "Freeze", function() if chosen then ctx.ask("freeze", chosen) end end,
				{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -keepWidth / 2 - 12, 0, y), Size = UDim2.fromOffset(side, h), Parent = foot })
		end
		if s.rating >= C.Perks.BurnFrom and s.burnsLeft > 0 and #ids > 1 then
			local b = Kit.button(L, burning and "Burn for good?" or ("Burn (%d left)"):format(s.burnsLeft), function()
				if burning and chosen then
					burning = false
					ctx.ask("burn", chosen)
				else
					burning = true
					draw.update()
				end
			end, { Position = UDim2.new(0.5, keepWidth / 2 + 12, 0, y), Size = UDim2.fromOffset(side, h), Parent = foot })
			if burning then b.UIStroke.Color = Col.Alarm end
		end
	end

	function draw.update()
		local ids = list()
		if #ids == 0 then onClose() return end
		if not (chosen and table.find(ids, chosen)) then chosen, burning = ids[math.ceil(#ids / 2)], false end
		rating.Text = UI.styleText("Key", "Combat Rating " .. ctx.state().rating)
		local key = table.concat(ids, " ")
		if key ~= dealt then dealt = key deal(ids) end
		for id, c in pairs(cards) do
			local on = id == chosen
			c.paint(on)
			c.card.BackgroundColor3 = Col.Surface
			c.flag.Visible = perk and ctx.state().frozen == id
			UI.tween(c.card, UI.Motion.State, { Position = on and c.at - UDim2.fromOffset(0, LIFT) or c.at })
		end
		showFoot(ids)
		draw.first = chosen and cards[chosen].card
	end
	return draw
end

return Draw
]=] })
table.insert(NEW, { path = 'ServerScriptService.ProgressionService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: Combat Rating, stats, cards, abilities and job perks of the players on this server: joins the pure rules (ProgressionBuild) to profiles, characters and clients.
-- Dependencies: ReplicatedStorage.Progression (rules), Skills.SkillData (the job curve), CraftService (gold; asked for when needed). SkillService and GameServer call in here.
-- Public API: load, packAccount, init, onPlay, onLost, data, stat, level, award, use, fight, publish, apply, effects, damage, setPush, request, handles, jobChanged, admin.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local R = require(Progression:WaitForChild("ProgressionRules")) :: any
local B = require(Progression:WaitForChild("ProgressionBuild")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local C = R.C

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
		hit = { bonus = bonus, effects = R.effects(b.stats, bonus) }
		cache[b] = hit
	end
	return hit
end
function P.effects(player: Player): any
	local b, account = P.data(player)
	return b and worked(b, account).effects or nil
end
-- for the carry limit, which GameServer works out from the character
function P.carry(c: any): (number, number)
	local hit = c and c.build and cache[c.build]
	if not hit then return c and c.build and R.effects(c.build.stats, {}).Carry or 1, 0 end
	return hit.effects.Carry, hit.effects.CarryFlat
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
	set("CombatRating", R.ratingForXP(b.xp))
	for _, id in ipairs(C.Stats.Order) do set(id .. "Level", math.max(1, b.stats[id])) end
	for old, id in pairs(C.Stats.Alias) do set(old .. "Level", math.max(1, b.stats[id])) end
	c.attributes = c.attributes or {}
	c.attributes.Vigor = b.stats.Vigor -- carry weight and breath under water read it there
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
	if not idle(player) then return false, BUSY end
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

function P.handles(action: any): boolean return action == "progress" or (type(action) == "string" and actions[action] ~= nil) end

-- returns ok, message, state
function P.request(player: Player, action: string, a: any): (boolean, string?, Dict?)
	local b, account = P.data(player)
	if not b then return false, nil, nil end
	if action == "progress" then return true, nil, P.state(player) end
	local ok, msg = actions[action](player, b, account, a)
	if ok then
		deal(b, account)
		P.publish(player)
		if api.sync and (action == "place" or action == "respec" or action == "keep" or action == "pick") then api.sync(player) end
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
		account.perks = {}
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
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.ProgressionClient', class = 'LocalScript', source = [=[
--!strict
-- [ElysiumProgression] Purpose: opens and closes the character window (stats, abilities, perks, jobs), the card draw and the level gained plate. The server decides; this shows its state and sends requests.
-- Dependencies: ProgressionKit, ProgressionPages, ProgressionDraw, ProgressionRules, SkillRemote / SkillEvent (SkillServer), SkillsClient.ToggleSkills.
-- Public API: none. Key J, the "Skills" button of the character menu, or the plate above the spell bar.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer :: Player
local Folder = ReplicatedStorage:WaitForChild("Progression")
local Kit = require(Folder:WaitForChild("ProgressionKit")) :: any
local Pages = require(Folder:WaitForChild("ProgressionPages")) :: any
local Draw = require(Folder:WaitForChild("ProgressionDraw")) :: any
local R = require(Folder:WaitForChild("ProgressionRules")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local remote = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local event = ReplicatedStorage:WaitForChild("SkillEvent") :: RemoteEvent
local UI = Kit.UI
local Col = UI.Color
local new, text = UI.new, Kit.text

local NAME = "ElysiumSkills" -- the overlay's name, known to MenuMouse
local ORDER = 33
local TABS = { "Character", "Abilities", "Perks", "Jobs" }
local CFG = {
	Key = "J",
	Camera = { Distance = 7.5, Nearest = 4, Height = 0.4, Turn = 0.006, Yaws = { 0, 25, -25, 50, -50, 80, -80, 120, -120, 180 } },
	Leave = 5, -- studs walked that close the window
	PlateSeconds = 4,
	Vitals = 0.25, -- the bars of the window follow at most this often
}

local state: any = nil
local knife: any = nil
local busy = false
local open: any = nil -- { tab, page, draw, tabs, back }
local lastTab = "Character"

local function playing(): boolean return player:GetAttribute("CharacterName") ~= nil end

---------------------------------------------------------------------------
-- What pages may use
---------------------------------------------------------------------------
local refresh: () -> ()
local ctx: any = { player = player }
function ctx.state(): any return state end
function ctx.jobLevel(id: string): number
	local v = player:GetAttribute(id .. "Level")
	return type(v) == "number" and v or 1
end
-- how much of the current level is done, 0 to 1
function ctx.jobPart(id: string): number
	local xp = player:GetAttribute(id .. "XP")
	return type(xp) == "number" and (D.progress(id, xp)) or 0
end
function ctx.who(): any
	local jobs = {}
	for id in pairs(R.C.Jobs.Live) do jobs[id] = ctx.jobLevel(id) end
	return { rating = state.rating, stats = state.stats, jobs = jobs, perks = state.perks }
end
function ctx.knife(): any return knife end
function ctx.spellKey(spell: any): string
	if spell.keyCode then
		local ok, s = pcall(UserInputService.GetStringForKeyCode, UserInputService, spell.keyCode)
		if ok and type(s) == "string" and s ~= "" then return string.upper(s) end
	end
	return spell.key
end
function ctx.ask(action: string, value: any)
	if busy then return end
	busy = true
	task.spawn(function()
		local sent, ok, message, now = pcall(function(): (any, any, any) return remote:InvokeServer(action, value) end)
		busy = false
		if not sent then
			UI.toast("Skills", "The server did not answer. Try again.", nil, "warn")
		elseif not ok and type(message) == "string" then
			UI.toast("Skills", message, nil, "warn")
		end
		if sent and type(now) == "table" then state = now end
		refresh()
	end)
end

---------------------------------------------------------------------------
-- The camera stands in front of the character
---------------------------------------------------------------------------
local view: any = nil -- { yaw, distance, from, t, before, at }
local function rootOf(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function viewAt(root: BasePart, yaw: number, distance: number): CFrame
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local flat = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local dir = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(flat)
	local focus = root.Position + Vector3.new(0, CFG.Camera.Height, 0)
	return CFrame.lookAt(focus + dir * distance + Vector3.new(0, 0.6, 0), focus)
end
local function startView()
	local camera, root = workspace.CurrentCamera, rootOf()
	if not (camera and root) or camera.CameraType == Enum.CameraType.Scriptable then return end
	-- the first side with room for the camera, else the roomiest
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local best, room = 0, 0
	for _, degrees in ipairs(CFG.Camera.Yaws :: { number }) do
		local yaw = math.rad(degrees)
		local target = viewAt(root, yaw, CFG.Camera.Distance).Position
		local way = target - root.Position
		local hit = workspace:Raycast(root.Position, way, params)
		local free = hit and hit.Distance - 0.6 or way.Magnitude
		if free > room + 0.01 then best, room = yaw, free end
		if not hit then break end
	end
	view = { yaw = best, distance = math.clamp(room, CFG.Camera.Nearest, CFG.Camera.Distance), from = camera.CFrame, t = 0, before = camera.CameraType, at = root.Position }
	camera.CameraType = Enum.CameraType.Scriptable
end
local function endView()
	local camera = workspace.CurrentCamera
	if view and camera and camera.CameraType == Enum.CameraType.Scriptable then camera.CameraType = view.before end
	view = nil
end

---------------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------------
local root, gui = UI.screen(NAME, ORDER)
gui.Enabled = false
local hidden: { ScreenGui } = {}
local whileOpen: { any } = {}
local show: (string) -> ()
local bindKeys: () -> ()
local close: () -> ()

-- the HUD makes room, and comes back exactly as it was
local function hideOthers()
	for _, g in ipairs((player:WaitForChild("PlayerGui") :: any):GetChildren() :: { any }) do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.DisplayOrder < ORDER then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
end
local function showOthers()
	for _, g in ipairs(hidden) do if g.Parent then g.Enabled = true end end
	table.clear(hidden)
end

local function badges(): { [string]: number }
	return {
		Character = state.free, Abilities = state.abilityHand and 1 or 0,
		Perks = state.hand and math.max(1, state.owed) or 0, Jobs = Pages.jobChoices(ctx),
	}
end

local function paintTabs()
	if not (open and open.tabs) then return end
	local waiting = badges()
	for id, t in pairs(open.tabs :: { [string]: any }) do
		t.set(id == open.tab)
		local n = waiting[id]
		t.badge.Visible = n > 0
		t.count.Text = n > 99 and "99" or tostring(n)
	end
end

local function buildTabs(stage: any, L: any)
	local width = L.phone and 116 or 122
	local gap = 6
	local side = (UI.isTouch() or L.phone) and 0 or 34
	local bar = new("Frame", { Name = "Tabs", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, L.phone and -40 or -46, 0, L.phone and 1 or L.top), Size = UDim2.fromOffset(#TABS * width + (#TABS - 1) * gap + 2 * side, 44), Parent = stage })
	local tabs = {}
	for i, id in ipairs(TABS) do
		local b, set = UI.tabButton(id, bar)
		b.Name, b.TextSize = id, L.phone and 11 or 12
		b.Position, b.Size = UDim2.fromOffset(side + (i - 1) * (width + gap), 0), UDim2.fromOffset(width, 44)
		Kit.ground(b)
		b.Activated:Connect(function() show(id) end)
		local badge = new("Frame", { Name = "Badge", BackgroundColor3 = Col.Alarm, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(20, 16), ZIndex = 3, Parent = b })
		UI.corner(badge, UI.RadiusXS)
		local count = text(L, "Figure", "", { Size = UDim2.fromScale(1, 1), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.OnAlarm, ZIndex = 3, Parent = badge })
		tabs[id] = { set = set, badge = badge, count = count }
	end
	if side > 0 then
		local pad = UI.isGamepad()
		UI.keycap(pad and "LB" or "Q", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(24, 24), Parent = bar })
		UI.keycap(pad and "RB" or "E", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(24, 24), Parent = bar })
	end
	return tabs
end

-- builds what is open anew: on opening, on another tab, when the screen changes shape
local function build()
	for _, child in ipairs(root:GetChildren()) do if child.Name == "Stage" then child:Destroy() end end
	local stage, L = Kit.stage(root)
	ctx.stage, ctx.L = stage, L
	open.page, open.draw, open.tabs = nil, nil, nil
	if open.kind then
		open.draw = Draw.build(ctx, open.kind, function()
			if open.back then
				open.kind = nil
				build()
			else
				close()
			end
		end)
		open.draw.update()
		if not open then return end -- the hand was empty: it closed itself
		if open.draw then UI.select(open.draw.first) end
		return
	end
	open.page = Pages[open.tab](ctx)
	open.tabs = buildTabs(stage, L)
	local shut = Kit.button(L, "Close", close, { AnchorPoint = Vector2.new(1, 0), Position = L.phone and UDim2.new(1, -6, 0, 1) or UDim2.new(1, -L.margin - L.right - 12, 0, L.top), Size = UDim2.fromOffset(L.phone and 76 or 84, 44), Parent = stage })
	Kit.ground(shut)
	open.page.update()
	paintTabs()
	UI.select(open.page.first)
end

refresh = function()
	if not (open and state) then return end
	if open.draw then
		open.draw.update()
	elseif open.page then
		open.page.update()
		paintTabs()
	end
end

local function start(tab: string, kind: string?)
	if not (playing() and state) then return end
	open = { tab = tab, kind = kind, back = kind ~= nil } -- Later leads to the pages, never straight out
	hideOthers()
	gui.Enabled = true
	UI.setOverlay(NAME, true)
	bindKeys()
	startView()
	build()
	if not open then return end
	-- a blow, a walk or a lost body ends it
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local due = false
	local function vitals()
		if due then return end
		due = true
		task.delay(CFG.Vitals, function()
			due = false
			if open and open.page and open.page.vitals then open.page.vitals() end
		end)
	end
	if char and hum then
		local health = hum.Health
		-- points taken out of Vigor lower the health too, which is no blow
		local mine, resized = open, 0
		table.insert(whileOpen, hum:GetPropertyChangedSignal("MaxHealth"):Connect(function() resized = os.clock() end))
		table.insert(whileOpen, hum.HealthChanged:Connect(function(now: number)
			local fell = now < health - 0.5
			health = now
			vitals()
			if fell then
				task.delay(0.1, function() if open == mine and os.clock() - resized > 0.4 then close() end end)
			end
		end))
		for _, name in ipairs({ "Mana", "Resolve" }) do table.insert(whileOpen, char:GetAttributeChangedSignal(name):Connect(vitals)) end
	end
	for id in pairs(R.C.Jobs.Live) do
		table.insert(whileOpen, player:GetAttributeChangedSignal(id .. "XP"):Connect(function()
			if open and open.tab == "Jobs" then refresh() end
		end))
	end
	local at = rootOf()
	local from = at and at.Position
	table.insert(whileOpen, RunService.RenderStepped:Connect(function(dt: number)
		local r, camera = rootOf(), workspace.CurrentCamera
		if not r or (from and (r.Position - from).Magnitude > CFG.Leave) then close() return end
		if not (view and camera) then return end
		local travel = UI.dur(UI.Motion.Travel)
		view.t += dt
		local a = travel > 0 and math.min(1, view.t / travel) or 1
		camera.CFrame = view.from:Lerp(viewAt(r, view.yaw, view.distance), 1 - (1 - a) ^ 3)
	end))
	-- the knife is only known to the server
	task.spawn(function()
		local ok, snap = pcall(function(): any return remote:InvokeServer("snapshot") end)
		knife = ok and type(snap) == "table" and snap.knife or nil
		if open and open.tab == "Jobs" then refresh() end
	end)
end

close = function()
	if not open then return end
	if not open.kind then lastTab = open.tab end
	open = nil
	for _, c in ipairs(whileOpen) do c:Disconnect() end
	table.clear(whileOpen)
	endView()
	ContextActionService:UnbindAction(NAME)
	gui.Enabled = false
	UI.clearSelection()
	showOthers()
	UI.setOverlay(NAME, false)
	for _, child in ipairs(root:GetChildren()) do if child.Name == "Stage" then child:Destroy() end end
end

show = function(tab: string)
	if not open then
		start(tab)
	elseif open.kind or open.tab ~= tab then
		open.tab, open.kind = tab, nil
		build()
	end
end

function ctx.openDraw(kind: string)
	if open then
		open.kind, open.back = kind, true
		build()
	else
		start(kind == "perk" and "Perks" or "Abilities", kind)
	end
end

-- the empty middle of the screen turns the character
local ground = new("TextButton", { Name = "Ground", AutoButtonColor = false, Text = "", Modal = true, BackgroundTransparency = 1, Selectable = false, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
local drag: InputObject? = nil
ground.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then drag = input end
end)
UserInputService.InputChanged:Connect(function(input: InputObject)
	if not (drag and view) then return end
	if input == drag or (drag.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
		view.yaw -= input.Delta.X * CFG.Camera.Turn
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseButton1) then drag = nil end
end)

---------------------------------------------------------------------------
-- On the HUD: what waits, and a level gained
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("ElysiumProgress", 13)
local prompt: any, plate: any = nil, nil
local function waiting(): (string?, string?)
	if not state then return nil, nil end
	if state.hand then return "Draw a card", "perk" end
	if state.abilityHand then return "Choose an ability", "ability" end
	if state.free > 0 then return "Place " .. Kit.count(state.free, "point", "points"), nil end
	return nil, nil
end
local function openWaiting()
	local words, kind = waiting()
	if kind then ctx.openDraw(kind) elseif words then show("Character") end
end
local function refreshPrompt()
	if prompt then prompt:Destroy() prompt = nil end
	local words = waiting()
	hudGui.Enabled = playing() and not UI.anyOverlay()
	if not words or not hudGui.Enabled then return end
	local stage, L = Kit.stage(hudRoot)
	prompt = stage
	local b = Kit.press({ Name = "Waiting", BackgroundColor3 = Col.HudPlate, AnchorPoint = Vector2.new(0.5, L.phone and 0 or 1), Position = L.phone and UDim2.new(0.5, 0, 0, 44) or UDim2.new(0.5, 0, 1, -162), Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, Parent = stage }, openWaiting)
	b.Selectable = false
	UI.padding(b, 0, 16)
	UI.list(b, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	if not (UI.isTouch() or UI.isGamepad()) then UI.keycap(CFG.Key, { LayoutOrder = 1, Parent = b }) end
	text(L, "StatName", words, { LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = b })
end

local function levelGained(level: number)
	if plate then plate:Destroy() end
	local stage, L = Kit.stage(hudRoot)
	plate = stage
	stage.Name = "Level"
	local h = L.phone and 104 or 176
	local p = UI.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, L.phone and 92 or 96), Size = UDim2.fromOffset(L.phone and 260 or 380, h), Parent = stage }, { plate = true })
	UI.topRule(p, Col.Gold)
	text(L, "Key", "Combat Rating", { Position = UDim2.fromOffset(0, L.phone and 8 or 16), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, Parent = p })
	text(L, "LevelNumber", tostring(level), { Position = UDim2.fromOffset(0, L.phone and 24 or 36), Size = UDim2.new(1, 0, 0, L.phone and 48 or 88), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.Gold, Parent = p })
	local gains = {}
	if state.free > 0 then table.insert(gains, Kit.count(state.free, "point", "points") .. " to place") end
	if state.hand then table.insert(gains, "a card") end
	if state.abilityHand then table.insert(gains, "an ability") end
	local words = table.concat(gains, ", ")
	text(L, "Soft", words, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, L.phone and -8 or -16), Size = UDim2.new(1, 0, 0, L.phone and 18 or 24), TextXAlignment = Enum.TextXAlignment.Center, Parent = p })
	Kit.arrive(p, 0, -8)
	task.delay(CFG.PlateSeconds, function()
		if plate == stage then
			plate = nil
			stage:Destroy()
		end
	end)
end

event.OnClientEvent:Connect(function(kind: string, now: any, news: any)
	if kind ~= "Progress" or type(now) ~= "table" then return end
	state = now
	refresh()
	refreshPrompt()
	if type(news) ~= "table" then return end
	if type(news.level) == "number" then levelGained(news.level) end
	for _, mark in ipairs((news.marks or {}) :: { any }) do
		for _, row in ipairs(R.opens(mark[1]) :: { any }) do
			if row.at == mark[2] and row.cards > 0 and mark[1] ~= "Willpower" then
				UI.toast(mark[1], mark[1] .. " " .. mark[2], Kit.count(row.cards, "new card", "new cards") .. " in your deck", "hope")
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------
local function step(by: number)
	if not open or open.kind then return end
	local i = table.find(TABS, open.tab) or 1
	show(TABS[(i - 1 + by) % #TABS + 1])
end
local function toggle()
	if open then close() elseif playing() and state then
		local _, kind = waiting()
		if kind then ctx.openDraw(kind) else start(state.free > 0 and "Character" or lastTab) end
	end
end
local function back()
	if open and open.kind and open.back then
		open.kind = nil
		build()
	else
		close()
	end
end
-- While the window is open its keys belong to it: Q would dodge otherwise. Every letter and number is held back except
-- the walking keys, unless one of those carries the printed Q or E (on AZERTY, Q sits where A is).
local WALK = { W = true, A = true, S = true, D = true }
local PAD = { Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2 }
bindKeys = function()
	local keys: { any } = table.clone(PAD)
	for code = string.byte("A"), string.byte("Z") do
		local letter = string.char(code)
		local key = (Enum.KeyCode :: any)[letter]
		local printed = { KeyCode = key }
		if not WALK[letter] or UI.keyIs(printed, "Q") or UI.keyIs(printed, "E") then table.insert(keys, key) end
	end
	for _, digit in ipairs({ "One", "Two", "Three", "Four", "Five", "Six" }) do table.insert(keys, (Enum.KeyCode :: any)[digit]) end
	ContextActionService:BindActionAtPriority(NAME, function(_: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if inputState ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
		local key = input.KeyCode
		if key == Enum.KeyCode.ButtonB then back()
		elseif key == Enum.KeyCode.ButtonL1 then step(-1)
		elseif key == Enum.KeyCode.ButtonR1 then step(1)
		elseif input.UserInputType == Enum.UserInputType.Keyboard then
			if UI.keyIs(input, CFG.Key) then close()
			elseif UI.keyIs(input, "Q") then step(-1)
			elseif UI.keyIs(input, "E") then step(1) end
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, table.unpack(keys))
end
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if UserInputService:GetFocusedTextBox() then return end
	if open then
		if input.KeyCode == Enum.KeyCode.Escape then back() end
	elseif not processed and input.UserInputType == Enum.UserInputType.Keyboard and UI.keyIs(input, CFG.Key) and not UI.anyOverlay() then
		toggle()
	end
end)
-- the "Skills" button of the character menu
task.spawn(function()
	local client = script.Parent:WaitForChild("SkillsClient")
	local hook = client:WaitForChild("ToggleSkills") :: BindableEvent
	hook.Event:Connect(function() if open then close() else start(lastTab) end end)
end)

---------------------------------------------------------------------------
-- Life of the character and the screen
---------------------------------------------------------------------------
player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	if not playing() then close() end
	refreshPrompt()
end)
player.CharacterRemoving:Connect(function() close() end)
UI.OverlayChanged:Connect(refreshPrompt)
UI.InputModeChanged:Connect(function()
	if open and open.page then build() end
	refreshPrompt()
end)
local shape = ""
local function reshape()
	local L, scale = Kit.layout()
	local now = ("%s %.3f"):format(tostring(L.phone), scale)
	if now == shape then return end
	shape = now
	if open then build() end
	refreshPrompt()
end
local camera = workspace.CurrentCamera
if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(function() task.defer(reshape) end) end
UI.SettingsChanged:Connect(function() task.defer(reshape) end)
reshape()

task.spawn(function()
	local ok, _, _, now = pcall(function(): (any, any, any) return remote:InvokeServer("progress") end)
	if ok and type(now) == "table" and not state then state = now refreshPrompt() end
end)
]=] })
table.insert(NEW, { path = 'ServerScriptService.SkillService', class = 'ModuleScript', source = [=[
-- Elysium: Ringbearers — combat and gathering skills: XP, bonuses, gates, damage attribution (server)
-- Put this ModuleScript in ServerScriptService, named "SkillService".
--
-- GameServer owns the profile and calls in here ([ElysiumSkills] patches):
--   SKILLS.init(api)                 api = { current, sync, notify }
--   SKILLS.pack(c) / SKILLS.unpackInto(slot, raw)   the "skills" part of a character save
--   SKILLS.onPlay(player, c)         a character slot starts
--   SKILLS.carryMul(c)               carry limit multiplier (Strength)
-- The save is GameServer's session-locked profile, so skill XP is written with
-- the rest of the character (and the craft data) in one UpdateAsync.
--
-- CombatServer calls the damage hooks ([ElysiumSkills] patch) with its fighter
-- tables (f.char, f.player, f.weapon, f.creature, f.hum ...):
--   SKILLS.scaleAttack(f, atk) -> atk     DEX attack speed
--   SKILLS.outgoing(attacker, target, amount, atk) -> amount   STR / DEX / MAG damage
--   SKILLS.absorb(target, amount, attacker) -> amount          Aegis shields
--   SKILLS.damaged(target, attacker, before, after, requested, atk)   XP and kill credit
--   SKILLS.poiseMul(char)                 poise damage and knockback taken
--   SKILLS.use(f, deed, other)            a dodge or a broken guard ([ElysiumProgression])
-- [ElysiumProgression] fighting skills are STATS now (0 to 150, ProgressionService, c.build): fighting gives one combat XP,
-- the Combat Rating rises with it and the points go where the fighting was. level(), levels() and the <Skill>Level
-- attributes still answer for Strength, Dexterity, Magic, Light, Medium and Heavy. Hunting and Alchemy are jobs: their XP
-- lies in the player's account, shared by every character (c.skills.xp is that table).
-- Per character (c.skills): weapons = { [weapon] = xp } for every weapon used ([ElysiumMastery]; SKILLS.weaponLevel(player, weapon))
--
-- Phase 1 rules (the damage ledger):
--   * XP comes only from HP that was actually removed (before - after).
--     Overkill, damage a shield took, damage to invulnerable or dead targets: 0.
--   * Per target, XP-eligible damage is capped at its max HP for its whole life,
--     so healing a creature (or a dummy getting back up) never makes more XP.
--   * Only creatures and hostile NPCs give full XP. Players give 0. Dummies give
--     CombatXP.Dummy.Mult while the skill is below Dummy.UntilLevel.
--   * Targets far below the skill's level give less (CombatXP.LevelPenalty).
--   * Hybrid attacks split the XP by their tag.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local K = D.K
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local PROG = require(game:GetService("ServerScriptService"):WaitForChild("ProgressionService")) -- [ElysiumProgression]

local S = { D = D, K = K, PROG = PROG }
local api = {}

-- the jobs kept here (Hunting, Alchemy); [ElysiumMastery] the levels at which attacks look adept and master
local ALL = K.Skills.Order
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local GRADES = { { name = "adept" }, { name = "master" } }
do
	local mod = ReplicatedStorage:FindFirstChild("AnimConfig")
	local ok, cfg = pcall(function() return mod and require(mod) end)
	local from = ok and cfg and cfg.Mastery and cfg.Mastery.From or {}
	for i, g in ipairs(GRADES) do g.from = from[i + 1] or math.huge end
end

---------------------------------------------------------------------------
-- Profile glue
---------------------------------------------------------------------------
local function defaults(raw)
	raw = type(raw) == "table" and raw or {}
	local out = { xp = {}, weapons = {} } -- xp: the account's table takes its place when the slot starts
	for weapon in pairs(K.Mastery.Class) do -- [ElysiumMastery] weapons no longer in the game are dropped
		local v = type(raw.weapons) == "table" and tonumber(raw.weapons[weapon]) or 0
		if v == v and v > 0 then out.weapons[weapon] = v end
	end
	return out
end

function S.init(a)
	api = a
	PROG.init(a)
end
function S.pack(c)
	local k = c.skills or defaults(nil)
	return { weapons = k.weapons }
end
function S.unpackInto(slot, raw)
	slot.skills = defaults(raw and raw.skills)
end

function S.current(player)
	return api.current and api.current(player) or nil
end
function S.data(player)
	local c = S.current(player)
	if not c then return nil end
	c.skills = c.skills or defaults(nil)
	return c.skills, c
end
function S.notify(player, text)
	if api.notify then api.notify(player, text) end
end

local event -- RemoteEvent (SkillServer sets it)
function S.setEvent(ev) event = ev end
function S.fire(player, ...)
	if event and player and player.Parent then event:FireClient(player, ...) end
end

---------------------------------------------------------------------------
-- Levels, XP, published attributes
---------------------------------------------------------------------------
-- a stat's value (never below 1) or a job's level
function S.level(player, skill)
	if PROG.R.stat(skill) then return PROG.level(player, skill) end
	local k = S.data(player)
	return k and D.levelForXp(skill, k.xp[skill] or 0) or 1
end

local FIGHTING = { "Strength", "Dexterity", "Magic", "Light", "Medium", "Heavy" }
function S.levels(player)
	local out = {}
	for _, skill in ipairs(FIGHTING) do out[skill] = PROG.level(player, skill) end
	for _, skill in ipairs(ALL) do out[skill] = S.level(player, skill) end
	return out
end

-- the numbers combat, magic and movement read from the character
S.applyBonuses = PROG.apply

-- [ElysiumMastery] how well this character knows a weapon: its own level and its class level together
function S.weaponLevel(player, weapon)
	local k = S.data(player)
	if not k then return 1 end
	local own = D.levelForXp("Weapon", k.weapons and k.weapons[weapon] or 0)
	local class = K.Mastery.Class[weapon]
	return class and D.mastery(own, math.min(PROG.level(player, class), K.Skills.MaxLevel)) or own
end

function S.publish(player)
	local k = S.data(player)
	if not k then return end
	for _, skill in ipairs(ALL) do
		local xp = k.xp[skill] or 0
		player:SetAttribute(skill .. "XP", math.floor(xp))
		player:SetAttribute(skill .. "Level", D.levelForXp(skill, xp))
	end
	for weapon in pairs(K.Mastery.Class) do
		local xp = k.weapons and k.weapons[weapon]
		player:SetAttribute("WeaponXP_" .. weapon, xp and math.floor(xp) or nil)
	end
	PROG.publish(player)
end

local pending = {} -- [player] = { [skill] = xp } for batched popups
local function popup(player, skill, amount)
	local p = pending[player] or {}
	pending[player] = p
	p[skill] = (p[skill] or 0) + amount
end
-- [ElysiumProgression] combat XP: the rating rises with it, and stat says where the points go (nil: told before)
function S.addCombatXP(player, stat, amount)
	if not (type(amount) == "number" and amount > 0 and amount == amount) then return 0 end
	if stat then PROG.use(player, stat, amount) end
	if PROG.award(player, amount) <= 0 then return 0 end
	popup(player, "Combat", amount)
	return amount
end
function S.addXP(player, skill, amount, why)
	if PROG.R.stat(skill) then
		-- a cast that hit nothing teaches where the points go, not more: only enemies of the world give combat XP
		if why == "cast" then
			if PROG.inFight(player) then PROG.use(player, skill, amount) end
			return 0
		end
		return S.addCombatXP(player, skill, amount)
	end
	local k = S.data(player)
	if not (k and type(amount) == "number" and amount > 0 and amount == amount and k.xp[skill]) then return 0 end
	amount *= PROG.jobBonus(player, skill)
	local before = D.levelForXp(skill, k.xp[skill])
	local cap = D.xpForLevel(skill, K.Skills.MaxLevel) + 200000000
	k.xp[skill] = math.min(k.xp[skill] + amount, cap)
	local after = D.levelForXp(skill, k.xp[skill])
	popup(player, skill, amount)
	player:SetAttribute(skill .. "XP", math.floor(k.xp[skill]))
	if after ~= before then
		player:SetAttribute(skill .. "Level", after)
		PROG.jobChanged(player)
		S.notify(player, ("%s level %d."):format(K.Skills.Names[skill] or skill, after))
		S.fire(player, "LevelUp", skill, after)
	end
	return amount
end

-- [ElysiumMastery] one hit with a weapon: the weapon learns
function S.addWeaponXP(player, weapon, base, factor)
	local k = S.data(player)
	local class = K.Mastery.Class[weapon]
	if not (k and class and type(base) == "number" and base > 0 and base == base) then return end
	k.weapons = k.weapons or {}
	local before = S.weaponLevel(player, weapon)
	local had = k.weapons[weapon] or 0
	local cap = D.xpForLevel("Weapon", K.Skills.MaxLevel)
	k.weapons[weapon] = math.min(had + base * factor(D.levelForXp("Weapon", had)), cap)
	if math.floor(had) ~= math.floor(k.weapons[weapon]) then
		player:SetAttribute("WeaponXP_" .. weapon, math.floor(k.weapons[weapon]))
	end
	local after = S.weaponLevel(player, weapon)
	for _, g in ipairs(GRADES) do
		if before < g.from and after >= g.from then
			local def = WEAPONS[weapon]
			S.notify(player, ("%s: you now fight as %s %s."):format(def and def.Name or weapon, g.name == "adept" and "an" or "a", g.name))
		end
	end
end

-- [ElysiumStats] set one weapon's own XP directly (admin / tests)
function S.setWeaponXP(player, weapon, xp)
	local k = S.data(player)
	if not (k and K.Mastery.Class[weapon] and type(xp) == "number" and xp == xp) then return false end
	k.weapons = k.weapons or {}
	k.weapons[weapon] = xp > 0 and math.min(xp, D.xpForLevel("Weapon", K.Skills.MaxLevel)) or nil
	S.publish(player)
	return true
end

-- set XP directly (admin / tests)
function S.setXP(player, skill, xp)
	if type(xp) ~= "number" then return false end
	local stat = PROG.R.stat(skill)
	if stat then return (PROG.admin(player, "stat", { id = stat, level = D.levelForXp(skill, xp) })) end
	local k = S.data(player)
	if not (k and k.xp[skill]) then return false end
	k.xp[skill] = math.max(0, xp)
	PROG.jobChanged(player)
	S.publish(player)
	if api.sync then api.sync(player) end
	return true
end

task.spawn(function()
	while true do
		task.wait(K.CombatXP.PopupEvery)
		for player, p in pairs(pending) do
			pending[player] = nil
			if player.Parent then
				for skill, amount in pairs(p) do S.fire(player, "XP", skill, amount) end
			end
		end
	end
end)

function S.onPlay(player, c)
	c.skills = c.skills or defaults(nil)
	PROG.onPlay(player, c) -- the build, the shared jobs, hands of cards that are owed
	S.publish(player)
end

-- the Strength carry bonus (GameServer's carry limit x this), and what cards add on top
function S.carryMul(c)
	return PROG.carry(c)
end

---------------------------------------------------------------------------
-- Gates
---------------------------------------------------------------------------
-- [ElysiumProgression] owner's ruling Dec 31: armour is never locked by a skill; weight is what it costs
function S.canWear() return true end
function S.canInstallImplant(player, upgradeId)
	local u = K.Gates.Implants[upgradeId]
	if not (u and u.skill) then return true end
	return D.meetsGate(u.skill, S.levels(player))
end

---------------------------------------------------------------------------
-- Combat hooks
---------------------------------------------------------------------------
-- the item def in the active hotbar slot (forged weapons carry their metal)
function S.heldDef(player)
	local c = S.current(player)
	local inv = c and c.inv
	local s = inv and inv.active and inv.active > 0 and inv.bar[inv.active]
	return s and DEF[s.id] or nil, s and s.id
end

-- scaling tag of an attack: atk.Tag (spells), or the fighter's weapon
function S.tagOf(f, atk)
	if atk and atk.Tag then return atk.Tag end
	if not f or f.creature then return nil end
	local def = f.player and S.heldDef(f.player) or nil
	return D.weaponTag(f.weapon, def)
end

-- what kind of target f is for XP: creature | hostile | dummy | player | neutral
function S.classify(f)
	if not f then return "neutral" end
	if f.player then return "player" end
	if f.creature then return "creature" end
	local char = f.char
	local mode = char and char:GetAttribute("NpcMode")
	if char and (char:GetAttribute("Hostile") == true or mode == "bandit") then return "hostile" end
	if f.provoked or mode == "training" or mode == "passive" or mode == "wanderer"
		or (char and char.Name == "Training Dummy") then
		return "dummy"
	end
	return "neutral"
end
local function hostileSource(f)
	local k = S.classify(f)
	return k == "creature" or k == "hostile"
end
S.hostileSource = hostileSource

-- attacks keep their timing: a parry window must not depend on the attacker's stats
function S.scaleAttack(_, atk) return atk end

-- weapon class of a blow, and the share of it that a silver or gold blade deals as magic
local function classOf(f, atk)
	if atk and atk.Tag then
		if (atk.Tag.MAG or 0) > 0 then return "Spell", 0 end
	end
	if not f or f.creature then return nil, 0 end
	local weapon = f.weapon
	if weapon == "Fists" then return "Fists", 0 end
	local tag = D.weaponTag(weapon, f.player and S.heldDef(f.player) or nil)
	local total = 0
	for _, v in pairs(tag or {}) do total += v end
	return K.Mastery.Class[weapon], total > 0 and (tag.MAG or 0) / total or 0
end

function S.outgoing(attacker, target, amount, atk)
	if not (attacker and attacker.player and type(amount) == "number") then return amount end
	local class, magic = classOf(attacker, atk)
	if not class then return amount end
	return amount * PROG.damage(attacker.player, class, magic, target ~= nil and target.player ~= nil)
end

function S.poiseMul(char)
	return char and char:GetAttribute("SkillPoiseMul") or 1
end

---------------------------------------------------------------------------
-- Shields (Aegis) and wound pools (heal XP)
---------------------------------------------------------------------------
local shields = setmetatable({}, { __mode = "k" }) -- [char] = { hp, untilT, caster }
local wounds = setmetatable({}, { __mode = "k" }) -- [char] = hostile damage not yet healed for XP

function S.setShield(char, hp, duration, caster)
	shields[char] = { hp = hp, untilT = os.clock() + duration, caster = caster }
	char:SetAttribute("Shield", math.floor(hp))
	task.delay(duration, function()
		local s = shields[char]
		if s and os.clock() >= s.untilT - 0.01 then
			shields[char] = nil
			if char.Parent then char:SetAttribute("Shield", nil) end
		end
	end)
end

function S.absorb(target, amount, attacker)
	local char = target and target.char
	local s = char and shields[char]
	if not s or os.clock() > s.untilT or amount <= 0 then return amount, 0 end
	local took = math.min(s.hp, amount)
	s.hp -= took
	if s.hp <= 0.001 then
		shields[char] = nil
		char:SetAttribute("Shield", nil)
	else
		char:SetAttribute("Shield", math.floor(s.hp))
	end
	-- the caster learns from shield points that stopped hostile damage
	if took > 0 and s.caster and s.caster.Parent and hostileSource(attacker) then
		S.addXP(s.caster, "Magic", took * K.SpellXP.ShieldXPPerPoint, "shield")
	end
	return amount - took, took
end

-- heal a character; XP for the healer from hostile wounds only. Returns healed, xp
function S.heal(healer, char, amount)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hum and hum.Health > 0 and amount > 0) then return 0, 0 end
	if char:GetAttribute("CombatState") == "downed" then return 0, 0 end
	local before = hum.Health
	hum.Health = math.min(hum.MaxHealth, before + amount * (char:GetAttribute("SkillHealMul") or 1))
	local healed = hum.Health - before
	local pool = wounds[char] or 0
	local eligible = math.min(healed, pool)
	wounds[char] = pool - eligible
	local xp = 0
	if eligible > 0 and healer then
		xp = S.addXP(healer, "Magic", eligible * K.SpellXP.HealXPPerPoint, "heal")
	end
	return healed, xp
end
function S.wounds(char) return wounds[char] or 0 end

---------------------------------------------------------------------------
-- The damage ledger
---------------------------------------------------------------------------
local ledgers = setmetatable({}, { __mode = "k" }) -- [target char] = ledger
-- ledger = { maxHp, credited (XP-eligible total), dealt = { [player] = effective }, last = {fire, overkill, player} }
local function ledgerOf(f)
	local l = ledgers[f.char]
	if not l then
		l = { maxHp = f.hum.MaxHealth, credited = 0, dealt = {}, last = nil }
		ledgers[f.char] = l
	end
	return l
end
function S.ledger(char) return ledgers[char] end

local function targetInfo(f)
	local kind = S.classify(f)
	if kind == "creature" then
		local c = K.Creatures[f.creature]
		return kind, c and c.xpMult or 1, c and c.level or 1
	elseif kind == "hostile" then
		return kind, K.CombatXP.HostileNpcMult, (f.char:GetAttribute("Level") or K.CombatXP.HostileNpcLevel)
	elseif kind == "dummy" then
		return kind, K.CombatXP.Dummy.Mult, K.CombatXP.Dummy.Level
	end
	return kind, 0, 1
end
S.targetInfo = targetInfo

local USE, RATE = PROG.R.C.Use, PROG.R.C.Rating
local creatureListeners = {}
function S.onCreatureDamaged(fn) table.insert(creatureListeners, fn) end

function S.damaged(target, attacker, before, after, requested, atk)
	if not (target and target.hum) then return end
	local eff = math.max(0, (before or 0) - math.max(after or 0, 0))
	if before <= 0 then eff = 0 end -- already dead
	-- players hurt by hostile NPCs and creatures build a wound pool (heal XP), and learn to take it
	if target.player and eff > 0 and hostileSource(attacker) then
		wounds[target.char] = (wounds[target.char] or 0) + eff
		PROG.fight(target.player)
		PROG.use(target.player, "Vigor", eff * USE.Taken)
	end
	if not (attacker and attacker.player) then return end
	local l = ledgerOf(target)
	l.dealt[attacker.player] = (l.dealt[attacker.player] or 0) + eff
	l.last = { player = attacker.player, fire = atk and atk.Fire == true, overkill = math.max(0, (requested or 0) - (before or 0)), killed = (after or 1) <= 0 }
	if target.creature then
		for _, fn in ipairs(creatureListeners) do task.spawn(fn, target, attacker, eff, l) end
	end
	-- XP
	local kind, mult, tLevel = targetInfo(target)
	if mult <= 0 or eff <= 0 then return end
	local eligible = math.min(eff, math.max(0, l.maxHp - l.credited))
	if eligible <= 0 then return end
	l.credited += eligible
	local class = classOf(attacker, atk)
	if not class then return end
	local player = attacker.player
	local function factor(lvl) -- what a target is worth to a skill of this level
		if kind == "dummy" and lvl >= K.CombatXP.Dummy.UntilLevel then return 0 end
		return mult * D.levelPenalty(lvl, tLevel)
	end
	if class ~= "Spell" then S.addWeaponXP(player, attacker.weapon, eligible * K.CombatXP.XPPerDamage, factor) end -- [ElysiumMastery] spells train no weapon
	-- [ElysiumProgression] one combat XP for the blow; what it was made of decides where the points go
	local xp = eligible * K.CombatXP.XPPerDamage * factor(math.max(1, PROG.rating(player) * RATE.CreatureScale))
	if xp <= 0 then return end
	if kind ~= "dummy" then PROG.fight(player) end
	if class == "Spell" then
		PROG.use(player, "Attunement", xp * USE.Spell)
	else
		if class ~= "Fists" then PROG.use(player, class, xp * USE.Class) end
		local swing = attacker.atk and attacker.atk.kind
		if swing == "heavy" or swing == "finisher" or swing == "skill" or swing == "air" or class == "Heavy" then
			PROG.use(player, "Strength", xp * USE.Heavy)
		else
			PROG.use(player, "Dexterity", xp * USE.Light)
		end
		PROG.use(player, "Endurance", (atk and atk.Cost or 0) * USE.Stamina)
	end
	local hum = attacker.hum
	if l.last.killed and hum and hum.Health < hum.MaxHealth * 0.25 then
		PROG.use(player, "Willpower", l.maxHp * USE.LastQuarter * mult)
	end
	S.addCombatXP(player, nil, xp)
end

-- [ElysiumProgression] deeds without damage. deed: "dodge" (f slipped a blow of other), "guard" (f broke other's guard),
-- "block" (f held a blow of other; amount = stamina it cost)
function S.use(f, deed, other, amount)
	if not (f and f.player and hostileSource(other)) then return end
	PROG.fight(f.player)
	if deed == "dodge" then
		PROG.use(f.player, "Dexterity", USE.Dodge)
	elseif deed == "guard" then
		PROG.use(f.player, "Strength", USE.GuardBreak)
	elseif deed == "block" then
		PROG.use(f.player, "Endurance", (amount or 0) * USE.Stamina)
	end
end

Players.PlayerRemoving:Connect(function(p)
	pending[p] = nil
end)

return S
]=] })
table.insert(NEW, { path = 'ServerScriptService.SkillTests', class = 'ModuleScript', source = [=[
-- Elysium: Ringbearers — skill rule and exploit tests, XP/hour model (server)
-- Put this ModuleScript in ServerScriptService, named "SkillTests".
-- Run in Play with a character slot playing:
--   ServerStorage.SkillDebug:Invoke("selftest")  -> report text (XP is restored afterwards)
--   ServerStorage.SkillDebug:Invoke("rates")     -> XP/hour table

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local T = {}

local function fakeModel(name, hp, attrs)
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.Position = Vector3.new(0, -400, 0)
	root.Parent = m
	m.PrimaryPart = root
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = hp
	hum.Health = hp
	hum.Parent = m
	for k, v in pairs(attrs or {}) do m:SetAttribute(k, v) end
	m.Parent = workspace
	return m, hum
end

local function near(a, b, eps) return math.abs(a - b) <= (eps or 0.01) end

function T.run(S, HUNT, SPELL, player)
	local D, K = S.D, S.K
	local out, pass, fail = {}, 0, 0
	local function check(name, ok, detail)
		if ok then pass += 1 else fail += 1 end
		table.insert(out, (ok and "PASS " or "FAIL ") .. name .. (detail and ("  (" .. detail .. ")") or ""))
	end
	if not player then return "no player" end
	local k, c = S.data(player)
	if not k then return "no character slot playing: press Play on a slot first" end
	local saved, savedWeapons = table.clone(k.xp), table.clone(k.weapons or {}) -- [ElysiumMastery]
	-- [ElysiumProgression] a fresh fighter for the tests; the real one is put back at the end
	local PROG = S.PROG
	local savedBuild, account = c.build, select(2, PROG.data(player))
	local savedEchoes = account.echoes
	account.echoes = 0
	c.build = PROG.B.new()
	local made = {}
	local function combat() return c.build.xp end
	local function rating(cr) c.build = PROG.B.new() c.build.xp = PROG.R.xpForRating(cr) end
	local function setLevel(skill, l) k.xp[skill] = D.xpForLevel(skill, l) end
	local function hit(target, weapon, before, after, requested, atk)
		S.damaged(target, { player = player, weapon = weapon, char = player.Character }, before, after, requested or (before - after), atk)
	end
	local rate = K.CombatXP.XPPerDamage

	local ok, err = pcall(function()
		for _, s in ipairs(K.Skills.Order) do setLevel(s, 1) end

		-- 1. dummy farming
		local dm, dh = fakeModel("Training Dummy", 100, { NpcMode = "training" })
		table.insert(made, dm)
		local dummy = { char = dm, hum = dh, provoked = {} }
		local x0 = combat()
		hit(dummy, "Greataxe", 100, 60)
		local got = combat() - x0
		check("a dummy gives a new fighter reduced XP", near(got, 40 * rate * K.CombatXP.Dummy.Mult), ("%.2f xp"):format(got))
		rating(20)
		x0 = combat()
		hit(dummy, "Greataxe", 60, 20)
		check("a dummy gives nothing from rating 15 on", combat() == x0)
		rating(1)

		-- [ElysiumMastery] weapon levels
		k.weapons = {}
		local wm, wh = fakeModel("Deer", 100, {})
		table.insert(made, wm)
		local prey = { char = wm, hum = wh, creature = "Deer" }
		hit(prey, "Katana", 100, 60)
		check("a katana hit trains the katana, and points lean to Medium and Dexterity", near(k.weapons.Katana or 0, 40 * rate)
			and next(k.weapons, "Katana") == nil and (c.build.use.Medium or 0) > (c.build.use.Dexterity or 0) and (c.build.use.Dexterity or 0) > 0 and c.build.use.Light == nil)
		hit(prey, "Katana", 60, 40, 20, { Tag = { MAG = 100 } })
		check("a spell trains no weapon, its points lean to Attunement", near(k.weapons.Katana, 40 * rate) and (c.build.use.Attunement or 0) > 0)
		c.build.stats.Medium = 40
		k.weapons.Katana = D.xpForLevel("Weapon", 20)
		check("weapon 20 and class 40 make mastery 30", S.weaponLevel(player, "Katana") == 30, tostring(S.weaponLevel(player, "Katana")))
		check("another medium weapon starts from the class", S.weaponLevel(player, "Sabre") == 20 and S.weaponLevel(player, "Dagger") == 1)
		local covered = true
		for id, def in pairs(require(game:GetService("ReplicatedStorage").WeaponData)) do
			if type(def) == "table" and def.Moveset and not K.Mastery.Class[id] then covered = false end
		end
		check("every weapon has a class", covered)
		rating(1)

		-- 2. healing loop: a creature healed back to full gives nothing more
		local cm, ch = fakeModel("Deer", 100, {})
		table.insert(made, cm)
		local deer = { char = cm, hum = ch, creature = "Deer" }
		x0 = combat()
		hit(deer, "Greataxe", 100, 1)
		local first = combat() - x0
		ch.Health = 100 -- healed
		x0 = combat()
		hit(deer, "Greataxe", 100, 1)
		hit(deer, "Greataxe", 100, 1)
		local second = combat() - x0
		check("damage XP capped at max HP per creature (heal loop)", near(first, 99 * rate) and second <= 1 * rate + 0.01,
			("first %.1f, after heals %.2f"):format(first, second))

		-- 3. PvP boosting
		local pm, ph = fakeModel("OtherPlayer", 100, {})
		table.insert(made, pm)
		x0 = combat()
		hit({ char = pm, hum = ph, player = { Name = "Other", Parent = Players } }, "Greataxe", 100, 0)
		check("PvP damage gives 0 XP", combat() == x0)

		-- 4. overkill and dead targets
		local om, oh = fakeModel("Boar", 140, {})
		table.insert(made, om)
		local boar = { char = om, hum = oh, creature = "Boar" }
		x0 = combat()
		hit(boar, "Greataxe", 10, 0, 50)
		got = combat() - x0
		check("overkill: only HP actually removed counts", near(got, 10 * rate * K.Creatures.Boar.xpMult), ("%.2f xp from a 50 hit on 10 HP"):format(got))
		x0 = combat()
		hit(boar, "Greataxe", 0, 0, 30)
		check("damage to a dead target gives 0 XP", combat() == x0)

		-- 5. levelling: points follow the fighting, locks hold, armour is open to all
		rating(1)
		c.build.locks.Dexterity = true
		c.build.use = { Medium = 3, Dexterity = 1 }
		PROG.award(player, PROG.R.xpForRating(2) + 1)
		check("a rating gives 2 points by use and 1 to place", c.build.stats.Medium == 2 and c.build.stats.Dexterity == 0 and c.build.free == PROG.R.C.Rating.StartPoints + 1)
		check("ability hand waits at rating 2", c.build.abilityHand ~= nil and #c.build.abilityHand.cards == 3)
		check("armour is locked by nothing", S.canWear(player, "Cuirass_Adamantine@Common") == true)

		-- 6. level penalty (creature levels run to 100, ratings to 150)
		rating(60)
		local lm, lh = fakeModel("Deer", 100, {})
		table.insert(made, lm)
		x0 = combat()
		hit({ char = lm, hum = lh, creature = "Deer" }, "Greataxe", 100, 60)
		got = combat() - x0
		check("a creature 35 levels below gives half", near(got, 40 * rate * 0.5), ("%.2f xp"):format(got))
		rating(1)

		-- 7. shields: PvP absorption gives no XP, hostile absorption does
		local char = player.Character
		if char then
			S.setShield(char, 30, 5, player)
			x0 = combat()
			S.absorb({ char = char }, 20, { player = { Name = "Other" }, char = pm })
			check("shield absorbing PvP damage gives 0 XP", combat() == x0)
			local wm, wh = fakeModel("Wolf", 120, {})
			table.insert(made, wm)
			x0 = combat()
			local left = S.absorb({ char = char }, 20, { creature = "Wolf", char = wm, hum = wh })
			got = combat() - x0
			check("shield absorbing creature damage gives XP for points absorbed", near(got, 10 * K.SpellXP.ShieldXPPerPoint) and near(left, 10),
				("%.2f xp, %.0f passed through"):format(got, left))
		end

		-- 8. healing loops: only hostile wounds count
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			local pmPlayer = { player = { Name = "Other" }, char = pm }
			hum.Health = hum.MaxHealth
			S.damaged({ char = char, hum = hum, player = player }, pmPlayer, hum.MaxHealth, hum.MaxHealth - 40, 40)
			hum.Health = hum.MaxHealth - 40
			x0 = combat()
			local healed = S.heal(player, char, 40)
			check("healing PvP wounds gives 0 XP", combat() == x0 and healed > 0, ("healed %.0f"):format(healed))
			local wm2, wh2 = fakeModel("Wolf", 120, {})
			table.insert(made, wm2)
			S.damaged({ char = char, hum = hum, player = player }, { creature = "Wolf", char = wm2, hum = wh2 }, hum.MaxHealth, hum.MaxHealth - 30, 30)
			hum.Health = hum.MaxHealth - 30
			x0 = combat()
			S.heal(player, char, 25)
			S.heal(player, char, 25) -- second heal: only 5 wound points left
			got = combat() - x0
			check("healing hostile wounds: XP for wound points only", near(got, 30 * K.SpellXP.HealXPPerPoint), ("%.2f xp for 30 wound points"):format(got))
			hum.Health = hum.MaxHealth
		end

		-- 9. cast spam: flat cast XP once per cooldown per spell
		if char and SPELL then
			SPELL.reset(player)
			x0 = combat()
			local casts = 0
			for _ = 1, 5 do
				SPELL.state(player).cd.EmberBolt = 0
				char:SetAttribute("Mana", 100)
				if SPELL.cast(player, "EmberBolt", Vector3.new(0, 1, 0)) then casts += 1 end
			end
			got = combat() - x0
			check("casting at nothing gives no combat XP", casts == 5 and got == 0,
				("%d casts, %.2f xp"):format(casts, got))
			SPELL.reset(player)
		end

		-- 10. kill credit: 15 % threshold
		local km, kh = fakeModel("Wolf", 100, {})
		table.insert(made, km)
		local wolf = { char = km, hum = kh, creature = "Wolf" }
		local a = { player = { Name = "A", Parent = Players }, weapon = "Dagger" }
		local b = { player = { Name = "B", Parent = Players }, weapon = "Dagger" }
		S.damaged(wolf, a, 100, 90, 10) -- 10 %
		S.damaged(wolf, b, 90, 0, 90) -- 90 %
		local owners = HUNT.ownersOf(km)
		check("kill credit needs >= 15 % of max HP", owners[b.player] == true and owners[a.player] == nil)

		-- 11. skinning yield, knife tiers, rare parts, scorch
		local r = Random.new(7)
		local function avg(level, knife, n)
			local parts, rares = 0, 0
			for _ = 1, n do
				for id, cnt in pairs(HUNT.roll("Wolf", level, knife, false, r)) do
					parts += cnt
					if id == "AlphaWolfPelt" then rares += cnt end
				end
			end
			return parts / n, rares / n
		end
		local p1, r1 = avg(25, { tier = 1, yield = 0, rare = 1 }, 3000)
		local p2, r2 = avg(100, { tier = 7, yield = 2, rare = 2 }, 3000)
		check("hunting level + knife tier raise parts and rare chance", p2 > p1 + 1.5 and r2 > r1 * 2.5,
			("L25 copper %.2f parts %.3f rare; L100 adamantine %.2f parts %.3f rare"):format(p1, r1, p2, r2))
		local sc = HUNT.roll("Wolf", 50, { tier = 3, yield = 1, rare = 1.2 }, true, r)
		check("fire overkill scorches the hide", sc.WolfPelt == nil and (sc.ScorchedHide or 0) >= 1)

		-- 12. gates and carry
		c.build.stats.Strength = 100
		PROG.publish(player)
		check("Strength 100: carry limit x1.25", near(S.carryMul(c), 1.25))
		rating(1)
		check("Hunting levels faster (curve x1.3)", D.levelForXp("Hunting", D.XPTable[30] / 1.3 + 1) == 30 and D.levelForXp("Strength", D.XPTable[30] / 1.3 + 1) < 30)

		-- 13. end to end: a hare killed through CombatServer, kill XP, corpse, knife check
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and ServerStorage:FindFirstChild("CombatNPC") then
			local hare = HUNT.spawn("Hare", root.Position + root.CFrame.LookVector * 6)
			if hare then
				table.insert(made, hare)
				task.wait(0.3)
				local h0 = k.xp.Hunting
				ServerStorage.CombatNPC:Invoke("damage", char, hare, 50, { Tag = { STR = 100 } })
				task.wait(0.3)
				check("killing a hare through combat gives kill XP", near(k.xp.Hunting - h0, K.Creatures.Hare.xp),
					("%.1f hunting xp"):format(k.xp.Hunting - h0))
				check("the hare leaves a corpse with a skin prompt", hare:GetAttribute("Corpse") == true and hare:FindFirstChild("SkinPrompt", true) ~= nil)
				local hasKnife = HUNT.bestKnife(player) ~= nil
				local can, why = HUNT.canSkin(player, hare)
				check("skinning checks the knife", can == hasKnife, why)
			else
				check("spawn a hare", false)
			end
		end
	end)
	if not ok then check("tests ran without error", false, tostring(err)) end

	-- restore
	for skill, v in pairs(saved) do k.xp[skill] = v end
	k.weapons = savedWeapons
	c.build, account.echoes = savedBuild, savedEchoes
	S.publish(player)
	for _, m in ipairs(made) do if m.Parent then m:Destroy() end end
	table.insert(out, 1, ("%d passed, %d failed"):format(pass, fail))
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- XP/hour model (assumptions in SKILLS-REPORT.md)
---------------------------------------------------------------------------
T.Model = {
	MeleeDPS = 12, -- raw damage per second while swinging (starter weapons average)
	MeleeUptime = 0.4, -- share of the hour spent landing hits (finding, chasing, dodging, skinning)
	FightAbove = 5, -- a player fights creatures up to this many levels above their own
	Cycle = { Hare = 20, Grouse = 20, Deer = 35, Boar = 50, Wolf = 55, Bear = 90, MoonmarkedWolf = 150 }, -- s per find-kill-skin
}

function T.rates(S)
	local D, K = S.D, S.K
	local M = T.Model
	local lines = { "| Skill | Level | Target | XP/hour |", "|---|---|---|---|" }
	local function bestTarget(level, allowMoon)
		local best, bv
		for _, id in ipairs(K.CreatureOrder) do
			local c = K.Creatures[id]
			if (allowMoon or c.active ~= "fullmoon") and c.level <= level + M.FightAbove then
				local v = c.xpMult * D.levelPenalty(level, c.level)
				if not bv or v > bv then best, bv = id, v end
			end
		end
		return best, bv
	end
	for _, lvl in ipairs({ 1, 30, 60, 90 }) do
		for _, moon in ipairs({ false, true }) do
			local id, mult = bestTarget(lvl, moon)
			if not id or (moon and K.Creatures[id].active ~= "fullmoon") then break end
			local tag = moon and " (full moon)" or ""
			-- [ElysiumProgression] one combat XP for every way of fighting; what it is worth in time is in ProgressionConfig.Rating
			table.insert(lines, ("| Combat | %d | %s%s | %s |"):format(lvl, id, tag, math.floor(M.MeleeDPS * M.MeleeUptime * 3600 * K.CombatXP.XPPerDamage * mult)))
		end
		-- Hunting: best creature the level can skin
		local best, bxp
		for _, id in ipairs(K.CreatureOrder) do
			local c = K.Creatures[id]
			if c.active ~= "fullmoon" and c.level <= lvl + M.FightAbove then
				local skin = lvl >= c.huntLvl and K.Hunting.SkinXPShare or 0
				local v = 3600 / M.Cycle[id] * c.xp * (1 + skin)
				if not bxp or v > bxp then best, bxp = id, v end
			end
		end
		table.insert(lines, ("| Hunting | %d | %s | %s |"):format(lvl, best, math.floor(bxp)))
	end
	return table.concat(lines, "\n")
end

return T
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.SkillsClient', class = 'LocalScript', source = [=[
-- Elysium: Ringbearers — mana, spells, skinning and creature animation (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "SkillsClient".
--
--   The window (key J) is ProgressionClient's since [ElysiumProgression].
--   Z / X / V: Ember Bolt / Mend / Aegis (placeholder spells). The server picks
--     the target from where the camera looks.
--   XP popups, the mana bar, the skinning progress bar and spell effects.
--   Creature legs, necks and tails swing from their speed (CreatureModels.animate).
-- The server decides everything; this script draws it and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local MODELS = require(Skills:WaitForChild("CreatureModels"))
local K = D.K
-- [ElysiumControls] a spell's key: by position (keyCode) when it has one, else by printed letter
local function spellKeyText(sp)
	if sp.keyCode then
		local ok, s = pcall(UserInputService.GetStringForKeyCode, UserInputService, sp.keyCode)
		if ok and type(s) == "string" and s ~= "" then return string.upper(s) end
	end
	return sp.key
end
local function spellKeyIs(input, sp)
	if sp.keyCode then return input.KeyCode == sp.keyCode end
	return UI.keyIs(input, sp.key)
end
local skillRemote = ReplicatedStorage:WaitForChild("SkillRemote", 60)
local skillEvent = ReplicatedStorage:WaitForChild("SkillEvent", 60)
local Col = UI.Color

local CFG = {
	ManaColor = Col.Mana,
	AnimRadius = 260,
}

-- the character menu's "Skills" button fires this; ProgressionClient opens the window
local toggleHook = Instance.new("BindableEvent")
toggleHook.Name = "ToggleSkills"
toggleHook.Parent = script

local function playing() return player:GetAttribute("CharacterName") ~= nil end

---------------------------------------------------------------------------
-- HUD: mana, shield, spell keys, XP popups, skinning bar
---------------------------------------------------------------------------
local hudRoot = UI.screen("SkillsHUD", 5)
local hud = UI.new("Frame", {
	Name = "Magic", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -118),
	Size = UDim2.fromOffset(300, 46), BackgroundTransparency = 1, Visible = false, Parent = hudRoot,
})
local manaBar = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = hud })
UI.stroke(manaBar, Col.Line)
local manaFill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CFG.ManaColor, BorderSizePixel = 0, Parent = manaBar })
local shieldLabel = UI.text("Caption", "", { Position = UDim2.fromOffset(0, -18), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.Tide, Parent = hud })
local spellRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = hud })
UI.list(spellRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
local spellTiles = {}
for i, id in ipairs(K.Spells.Order) do
	local sp = K.Spells[id]
	local tile = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(92, 28), BackgroundColor3 = Col.Panel2, BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = spellRow })
	UI.stroke(tile, Col.Line)
	UI.text("Caption", spellKeyText(sp) .. "  " .. sp.name, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = tile })
	local cd = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.Black, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = tile })
	spellTiles[id] = { tile = tile, cd = cd, readyAt = 0, dur = sp.cooldown or 1 }
	if sp.via == "Magic" then
		-- run by MagicService (its key is bound by MagicClient): the tile follows the cooldown it publishes
		local name = "CD_" .. id
		local function follow()
			local at = player:GetAttribute(name)
			if typeof(at) ~= "number" then return end
			local left = at - workspace:GetServerTimeNow()
			spellTiles[id].readyAt = os.clock() + left
			spellTiles[id].dur = math.max(left, 0.1)
		end
		player:GetAttributeChangedSignal(name):Connect(follow)
		follow()
	end
end

local skinBack = UI.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.62, 0), Size = UDim2.fromOffset(260, 34),
	BackgroundColor3 = Col.Panel, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, Parent = hudRoot,
})
UI.stroke(skinBack, Col.Line)
local skinText = UI.text("Caption", "Skinning", { Position = UDim2.fromOffset(10, 2), Size = UDim2.new(1, -20, 0, 16), Parent = skinBack })
local skinTrack = UI.new("Frame", { Position = UDim2.fromOffset(10, 21), Size = UDim2.new(1, -20, 0, 5), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = skinBack })
local skinFill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.InkSoft, BorderSizePixel = 0, Parent = skinTrack })
local skinning = nil -- { t0, dur }

local popY = 0
local function popup(text, color)
	popY = (popY + 1) % 4
	local t = UI.text("Number", text, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 500 + popY * 20), Size = UDim2.fromOffset(300, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or Col.Ink, Parent = hudRoot,
	})
	UI.halo(t)
	UI.tween(t, 1.8, { TextTransparency = 1 })
	Debris:AddItem(t, 1.9)
end

local function refreshHUD()
	local char = player.Character
	local mx = char and char:GetAttribute("MaxMana")
	hud.Visible = playing() and mx ~= nil and not UI.anyOverlay("SkillsHUD")
	if mx then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / mx, 0, 1), 1)
		local sh = char:GetAttribute("Shield")
		shieldLabel.Text = sh and ("Aegis  %d"):format(sh) or ""
	end
end

player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	refreshHUD()
end)
UI.OverlayChanged:Connect(refreshHUD)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local camera = workspace.CurrentCamera
local function cast(id)
	local tile = spellTiles[id]
	if not tile or os.clock() < tile.readyAt then return end
	-- a spell run by MagicService (Mend): MagicClient has its key, pad button and touch button
	if K.Spells[id].via then return end
	local look = (workspace.CurrentCamera or camera).CFrame.LookVector
	task.spawn(function()
		local ok, done = pcall(skillRemote.InvokeServer, skillRemote, "cast", id, look)
		if ok and done then
			tile.readyAt = os.clock() + K.Spells[id].cooldown
		end
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then return end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if not playing() or UI.anyOverlay() then return end
	for _, id in ipairs(K.Spells.Order) do
		if spellKeyIs(input, K.Spells[id]) then cast(id) return end
	end
end)

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "SkillFX"
fxFolder.Parent = workspace

local function bolt(from, to)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.8, 0.8, 0.8)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#ff8a3a")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CFrame = CFrame.new(from)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 4
	fire.Parent = p
	local light = Instance.new("PointLight")
	light.Color = p.Color
	light.Range = 12
	light.Parent = p
	p.Parent = fxFolder
	local dist = (to - from).Magnitude
	local tw = game:GetService("TweenService"):Create(p, TweenInfo.new(math.clamp(dist / 120, 0.08, 0.5), Enum.EasingStyle.Linear), { CFrame = CFrame.new(to) })
	tw:Play()
	tw.Completed:Connect(function()
		fire.Enabled = false
		p.Transparency = 1
		Debris:AddItem(p, 1)
	end)
end

local function sparkle(model, color)
	local r = model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
	if not r then return end
	local a = Instance.new("Attachment")
	a.Parent = r
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.35, 0)
	pe.Lifetime = NumberRange.new(0.6, 1)
	pe.Speed = NumberRange.new(2, 4)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	pe.Parent = a
	pe:Emit(30)
	Debris:AddItem(a, 1.5)
end

skillEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e)
	if kind == "XP" then
		-- a = skill, b = amount (SkillService batches them)
		local n = tonumber(b) or 0
		popup(("+%s %s"):format(n >= 10 and tostring(math.floor(n)) or ("%.1f"):format(n), K.Skills.Names[a] or tostring(a)), Col.InkSoft)
	elseif kind == "LevelUp" then
		-- a level gained is announced, not cheered: the one gold thing on the HUD
		UI.toast("Level gained", ("%s %d"):format(K.Skills.Names[a] or a, b), nil, "hope")
	elseif kind == "Kill" then
		popup(("%s hunted"):format(a), Col.Ink)
	elseif kind == "SkinStart" then
		skinning = { t0 = os.clock(), dur = a }
		skinText.Text = "Skinning " .. tostring(b or "")
		skinBack.Visible = true
	elseif kind == "SkinEnd" then
		skinning = nil
		skinBack.Visible = false
		local why = ({ moved = "You moved: skinning stopped.", hit = "You were struck: skinning stopped.", taken = "Someone else took it first." })[a]
		if why then UI.toast("Skinning", why, nil, "warn") end
	elseif kind == "SkinDone" then
		skinning = nil
		skinBack.Visible = false
		for _, g in ipairs(a or {}) do
			local def = require(ReplicatedStorage:WaitForChild("ItemData")).Items[g.id]
			popup(("%d x %s"):format(g.n, def and def.name or g.id), Col.Ink)
		end
	elseif kind == "CastFX" then
		-- a = caster, b = spell, c = from, d = to, e = target
		if b == "EmberBolt" and typeof(c) == "Vector3" and typeof(d) == "Vector3" then
			bolt(c, d)
		elseif b == "Mend" then
			sparkle(e or a, Color3.fromHex("#9fe0a0"))
		elseif b == "Aegis" then
			sparkle(e or a, Color3.fromHex("#9fb4ff"))
		end
	end
end)

---------------------------------------------------------------------------
-- Per frame: HUD bars, spell cooldowns, shields, creatures
---------------------------------------------------------------------------
local animState = setmetatable({}, { __mode = "k" })
local bubbles = {} -- [char] = sphere
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for _, tile in pairs(spellTiles) do
		local left = tile.readyAt - t
		tile.cd.Size = UDim2.fromScale(left > 0 and math.clamp(left / tile.dur, 0, 1) or 0, 1)
	end
	if skinning then
		skinFill.Size = UDim2.fromScale(math.clamp((t - skinning.t0) / skinning.dur, 0, 1), 1)
	end
	local char = player.Character
	if char and char:GetAttribute("MaxMana") then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / char:GetAttribute("MaxMana"), 0, 1), 1)
	end
	-- Aegis bubbles on every shielded character in view
	for _, p in ipairs(Players:GetPlayers()) do
		local ch = p.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		local sh = ch and ch:GetAttribute("Shield")
		local b = ch and bubbles[ch]
		if sh and r then
			if not b then
				b = Instance.new("Part")
				b.Shape = Enum.PartType.Ball
				b.Size = Vector3.new(7, 7, 7)
				b.Material = Enum.Material.ForceField
				b.Color = Color3.fromHex("#9fb4ff")
				b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
				b.Parent = fxFolder
				bubbles[ch] = b
			end
			b.CFrame = r.CFrame
		elseif b then
			b:Destroy()
			bubbles[ch] = nil
		end
	end
	for ch, b in pairs(bubbles) do
		if not ch.Parent then b:Destroy() bubbles[ch] = nil end
	end
	-- creatures
	local cf = workspace:FindFirstChild("Creatures")
	local cam = workspace.CurrentCamera
	if cf and cam then
		local cp = cam.CFrame.Position
		for _, m in ipairs(cf:GetChildren()) do
			local r = m.PrimaryPart
			if r and (r.Position - cp).Magnitude < CFG.AnimRadius then
				local st = animState[m]
				if not st then st = {} animState[m] = st end
				MODELS.animate(m, st, dt)
			end
		end
	end
end)

local function watchChar(char)
	char:GetAttributeChangedSignal("Mana"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("Shield"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("MaxMana"):Connect(refreshHUD)
	refreshHUD()
end
player.CharacterAdded:Connect(watchChar)
if player.Character then watchChar(player.Character) end
refreshHUD()
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))]=], [=[
local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))
local PROG = SKILLS.PROG -- [ElysiumProgression] ProgressionService: stats, cards, abilities, shared jobs]=] }, { [=[
local STORE_NAME = "ElysiumProfiles_v1"]=], [=[
-- [ElysiumProgression] this file saves apart from the main game: see Save in ProgressionConfig before changing it
local STORE_NAME = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("ProgressionConfig")).Save.Store]=] }, { [=[
	local out = { version = 1, slots = {} }]=], [=[
	-- [ElysiumProgression] version 2: jobs lie in account (shared by the slots), the fighting build in each slot
	local out = { version = 2, slots = {}, account = PROG.packAccount(profile) }]=] }, { [=[
				skills = SKILLS.pack(c), -- [ElysiumSkills]]=], [=[
				skills = SKILLS.pack(c), -- [ElysiumSkills]
				build = c.build, -- [ElysiumProgression]]=] }, { [=[
			profile.slots[i] = false
		end
	end
	return profile]=], [=[
			profile.slots[i] = false
		end
	end
	PROG.load(profile, raw) -- [ElysiumProgression] moves a version 1 save over
	return profile]=] }, { [=[
			entry.data = deserialize(raw)
			entry.saving = true]=], [=[
			entry.data = deserialize(raw)
			entry.saving = true
			-- [ElysiumProgression] the save as it was before version 2 is kept once, untouched
			if type(raw) == "table" and (raw.version or 1) < 2 then
				local kept, err = pcall(function()
					store:UpdateAsync(key(player) .. "_v1", function(old) return old == nil and raw or nil end)
				end)
				if not kept then warn("GameServer: no copy of the old save of " .. player.Name .. ": " .. tostring(err)) end
			end]=] }, { [=[
	capacity *= SKILLS.carryMul(c) -- [ElysiumSkills] Strength skill]=], [=[
	local strong, cards = SKILLS.carryMul(c) -- [ElysiumSkills] Strength; [ElysiumProgression] what cards add
	capacity = capacity * strong + cards]=] }, { [=[
		c.shattered = true
		c.cracks = 5
]=], [=[
		c.shattered = true
		c.cracks = 5
		PROG.onLost(player, c) -- [ElysiumProgression]
]=] }, { [=[
SKILLS.init({ current = current, sync = sync, notify = notify })]=], [=[
SKILLS.init({ current = current, sync = sync, notify = notify,
	account = function(player) local e = profiles[player] return e and e.data.account end }) -- [ElysiumProgression]]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CraftService', hunks = { { [=[
	local before = D.levelForXp(k.xp[skill] or 0)
	k.xp[skill] = math.min(]=], [=[
	local PROG = require(game:GetService("ServerScriptService"):WaitForChild("ProgressionService")) -- [ElysiumProgression]
	amount *= PROG.jobBonus(player, skill)
	local before = D.levelForXp(k.xp[skill] or 0)
	k.xp[skill] = math.min(]=] }, { [=[
	if after > before then
		S.notify(player, ("%s level %d."):format(skill, after))]=], [=[
	if after > before then
		PROG.jobChanged(player)
		S.notify(player, ("%s level %d."):format(skill, after))]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
	char:SetAttribute("MaxResolve", CFG.MaxResolve)]=], [=[
	if not char:GetAttribute("MaxResolve") then char:SetAttribute("MaxResolve", CFG.MaxResolve) end -- [ElysiumProgression] Endurance may have set it
	f.resolve = char:GetAttribute("MaxResolve")
	local born = now()
	char:GetAttributeChangedSignal("MaxResolve"):Once(function() -- set just after the spawn: start full
		if now() - born < 3 and f.state == "idle" then f.resolve = math.max(f.resolve, char:GetAttribute("MaxResolve")) end
	end)]=] }, { [=[
				f.resolve = math.min(CFG.MaxResolve, f.resolve +]=], [=[
				f.resolve = math.min(char:GetAttribute("MaxResolve") or CFG.MaxResolve, f.resolve +]=] }, { [=[
	local t = now()
	cancelSwing(f, "hit")
	f.chain = 0]=], [=[
	local t = now()
	-- [ElysiumProgression] Willpower shortens being staggered, never the opening a parry earns, nor the flinch that links a string of light blows
	if reaction and reaction ~= "parried" and reaction ~= "flinch" then duration *= f.char:GetAttribute("SkillStunMul") or 1 end
	cancelSwing(f, "hit")
	f.chain = 0]=] }, { [=[
		send("Dodged", target.char, attacker.char)
]=], [=[
		send("Dodged", target.char, attacker.char)
		if SKILLS.use then skillsCall(SKILLS.use, nil, target, "dodge", attacker) end -- [ElysiumProgression]
]=] }, { [=[
		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise)
]=], [=[
		target.resolve = math.max(0, target.resolve - atk.Poise * B.StaminaPerPoise)
		if SKILLS.use then skillsCall(SKILLS.use, nil, target, "block", attacker, atk.Poise * B.StaminaPerPoise) end -- [ElysiumProgression]
]=] }, { [=[
			stun(target, B.GuardBreakStun, "Stunned", "guardbreak", dir)
			send("GuardBreak", target.char)
]=], [=[
			stun(target, B.GuardBreakStun, "Stunned", "guardbreak", dir)
			send("GuardBreak", target.char)
			if SKILLS.use then skillsCall(SKILLS.use, nil, attacker, "guard", target) end -- [ElysiumProgression]
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.SpellService', hunks = { { [=[
math.min(mx, m + K.Mana.Regen * step)]=], [=[
math.min(mx, m + K.Mana.Regen * (char:GetAttribute("SkillManaReturn") or 1) * step)]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.SkillServer', hunks = { { [=[
	if action == "snapshot" then
		return snapshot(player)]=], [=[
	if S.PROG.handles(action) then return S.PROG.request(player, action, a) -- [ElysiumProgression] stats, cards, abilities, job perks
	elseif action == "snapshot" then
		return snapshot(player)]=] }, { [=[
S.setEvent(skillEvent)]=], [=[
S.setEvent(skillEvent)
S.PROG.setPush(S.fire) -- [ElysiumProgression]]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Skills.SkillConfig', hunks = { { [=[
-- Levels 1-99 on the same XP curve as Mining and Smithing (CraftConfig.Skills.Curve).]=], [=[
-- [ElysiumProgression] fighting skills are stats now (Progression.ProgressionConfig); what is left here: the jobs
-- Hunting and Alchemy, 1-100 on the curve of Mining and Smithing (CraftConfig.Skills.Curve), weapon levels, combat XP.]=] }, { [=[
	Order = { "Strength", "Dexterity", "Magic", "Hunting", "Alchemy" }, -- [ElysiumAlchemy]]=], [=[
	Order = { "Hunting", "Alchemy" }, -- [ElysiumAlchemy] [ElysiumProgression]]=] }, { [=[
	Weapons = { "Light", "Medium", "Heavy" },]=], [=[
	Weapons = {},]=] }, { [=[
	Names = { Light = "Light Weapons",]=], [=[
	Names = { Combat = "Combat XP", Light = "Light Weapons",]=] }, { [=[
	MaxLevel = 99,]=], [=[
	MaxLevel = 100,]=] }, { [=[
	ForgedArmour = { Copper = 1, Iron = 10, Silver = 15, Steel = 20, ColdIron = 30, Gold = 35, Obsidian = 40, CrimsonSteel = 45, Platinum = 50, Mithral = 55, Adamantine = 70 },]=], [=[
	-- [ElysiumProgression] armour is locked by nothing (owner, Dec 31): anyone wears anything, weight is what it costs
	ForgedArmour = {},]=] }, { [=[
		plate = { skill = "Strength", lvl = 20 }, -- heavy
		mail = { skill = "Strength", lvl = 10 }, -- medium
		leather = { skill = "Dexterity", lvl = 1 }, -- light (tier 1 is ungated; leatherworking tiers raise it)
		robe = { skill = "Magic", lvl = 10 }, -- robes (none exist yet)
]=], [=[
		-- none: see ForgedArmour
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ElysiumTheme', hunks = { { [=[
	Number = { font = "LabelBold", size = 13, color = "Ink" },
}]=], [=[
	Number = { font = "LabelBold", size = 13, color = "Ink" },
	-- [ElysiumProgression] the character window: drawn at 1600 x 900; phone = the size at 844 x 390
	PageTitle = { font = "DisplayBold", size = 24, phone = 18, caps = true, color = "Ink" },
	PageNumber = { font = "LabelBold", size = 46, phone = 24, color = "Ink" },
	LevelNumber = { font = "DisplayBold", size = 76, phone = 46, color = "Ink" },
	ThingName = { font = "Display", size = 30, phone = 21, color = "Ink" },
	ThingNumber = { font = "LabelBold", size = 34, phone = 22, color = "Ink" },
	Points = { font = "DisplayBold", size = 34, phone = 24, color = "Ink" },
	CardName = { font = "Display", size = 26, phone = 17, color = "Ink" },
	StatName = { font = "Display", size = 18, phone = 15, color = "Ink" },
	StatValue = { font = "LabelBold", size = 20, phone = 17, color = "Ink" },
	TileTitle = { font = "Display", size = 17, phone = 14, color = "Ink" },
	TileName = { font = "Display", size = 14, phone = 12, color = "Ink" },
	Fact = { font = "LabelBold", size = 26, phone = 19, color = "Ink" },
	Figure = { font = "LabelBold", size = 18, phone = 14, color = "Ink" },
	Reading = { font = "Body", size = 17, phone = 13, color = "Ink" },
	Soft = { font = "Body", size = 15, phone = 12, color = "InkSoft" },
	Key = { font = "LabelBold", size = 12, phone = 10, caps = true, track = true, color = "InkSoft" },
	Mark = { font = "Label", size = 9, phone = 8, color = "InkFaint" },
}]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.Craft.CraftConfig', hunks = { { [=[
	MaxLevel = 99,]=], [=[
	MaxLevel = 100, -- [ElysiumProgression]]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CraftClient', hunks = { { [=[
frac = l >= 99 and 1 or]=], [=[
frac = l >= C.Skills.MaxLevel and 1 or]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
{ text = "Skills", kb = { "=J" } }]=], [=[
{ text = "Character", kb = { "=J" } }]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
	level = math.clamp(math.floor(level), 1, 99)
	local S = service("SkillService")]=], [=[
	level = math.clamp(math.floor(level), 1, 100)
	local S = service("SkillService")]=] }, { [=[
		return hook:Invoke("level", player, id, level) == level
]=], [=[
		local set = hook:Invoke("level", player, id, level) == level
		if set and S then S.PROG.jobChanged(player) end -- [ElysiumProgression]
		return set
]=] }, { [=[
msg = "Type a level from 1 to 99." }]=], [=[
msg = "Type a level from 1 to 100." }]=] }, { [=[
format(a.id, math.clamp(math.floor(level), 1, 99)) }
	elseif op == "vigor" then]=], [=[
format(a.id, math.clamp(math.floor(level), 1, 100)) }
	elseif op == "fighter" then -- [ElysiumProgression] rating, stats, cards, abilities (ProgressionService.admin)
		local ok, msg = S.PROG.admin(player, tostring(a.op), a.a)
		return { ok = ok, msg = msg }
	elseif op == "vigor" then]=] }, { [=[
		local hook, n = ServerStorage:FindFirstChild("SetAttributePoints"), tonumber(a.level)
		if not hook or not n or n ~= n then return { ok = false, msg = "That can't be set." } end
		n = math.clamp(math.floor(n), 0, 99)
		return { ok = hook:Invoke(player, "Vigor", n) == true, msg = ("Vigor is %d."):format(n) }]=], [=[
		local ok, msg = S.PROG.admin(player, "stat", { id = "Vigor", level = a.level }) -- [ElysiumProgression]
		return { ok = ok, msg = msg }]=] }, { [=[
		local level = a.max == true and 99 or 1
]=], [=[
		local level = a.max == true and 100 or 1
]=] }, { [=[
		handlers.Stats(player, "vigor", { level = a.max == true and 99 or 0 })
]=], [=[
		S.PROG.admin(player, "all", { max = a.max == true }) -- [ElysiumProgression]
]=] }, { [=[
"Every skill is level 99."]=], [=[
"Every skill is level 100."]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
row(sl, "All skills", nil, "SKILLS, WEAPONS, CRAFTS AND VIGOR AT ONCE", {]=], [=[
row(sl, "Everything", nil, "RATING, STATS, WEAPONS AND JOBS AT ONCE", {]=] }, { [=[
set(math.clamp(now() + step, 1, 99))]=], [=[
set(math.clamp(now() + step, 1, 100))]=] }, { [=[
"LEVEL 1 TO 99, TYPE OR STEP"]=], [=[
"LEVEL 1 TO 100, TYPE OR STEP"]=] }, { [=[
		heading("Skills")
]=], [=[
		heading("Jobs, shared by all your characters")
]=] }, { [=[
		local vigor = {}
		for _, n in ipairs({ 0, 25, 50, 99 }) do table.insert(vigor, { text = tostring(n), width = 48, onClick = function() call("Stats", "vigor", { level = n }) end }) end
		row(sl, "Vigor", nil, "CARRY WEIGHT AND BREATH UNDER WATER", vigor, nextO())
		heading("Crafts")
]=], [=[
		-- crafts are jobs like the rest
]=] }, { [=[
		heading("Weapon classes")
		for _, id in ipairs(K.Skills.Weapons) do levelRow("skill", id, K.Skills.Names[id] or id, id .. "Level", same) end
]=], [=[
		-- the weapon classes are stats now: tab Fighter
]=] }, { [=[
	end -- [ElysiumStats] end
	showTab("Items")]=], [=[
	end -- [ElysiumStats] end
	-- [ElysiumProgression] rating, stats, hands and every card and ability of the decks, by themselves
	local progression = game:GetService("ReplicatedStorage"):FindFirstChild("Progression")
	if progression then
		local fl = scroller(addTab("Fighter", 2), { Size = UDim2.fromScale(1, 1) })
		require(progression:WaitForChild("ProgressionAdmin")).build({
			player = player, list = fl, row = row, textBox = textBox, call = call,
			heading = function(text, at) label(string.upper(text), 13, C.WineOnSurface, UI.Font.LabelBold, fl, { LayoutOrder = at, Size = UDim2.new(1, 0, 0, 24) }) end,
		})
	end
	showTab("Items")]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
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
local backup = ServerStorage:FindFirstChild("ProgressionInstallBackup") or Instance.new("Folder")
backup.Name = "ProgressionInstallBackup"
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
local rv = ServerStorage:FindFirstChild("ProgressionInstallReport") or Instance.new("StringValue")
rv.Name = "ProgressionInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[ProgressionInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

