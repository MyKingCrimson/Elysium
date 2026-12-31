--!strict
-- Purpose: which picture stands on which stat, job, card and ability. Pictures are cut from the game's own screenshots.
-- Dependencies: none.
-- Public API: image(key) -> asset id or nil, stat(id), job(id), card(card), ability(ability) -> key.

local Art = {}

-- asset ids, filled in after the upload (roblox/progression/UPLOADS.md). Without one a picture shows the wedge ornament.
Art.Image = {
	Alchemy = "", Cooking = "", Crafting = "", Delving = "", Farming = "", Fishing = "", Forestry = "", Hunting = "", Mining = "",
	Sailing = "", Smithing = "", Taming = "",
	air = "", answer = "", blade = "", breath = "", clap = "", duel = "", echo = "", eye = "", falls = "", fork = "", grudge = "",
	hang2 = "", hanging = "", measure = "", mend = "", mind = "", rhythm = "", riposte = "", scar = "", soft = "", spellblade = "",
	step = "", storm = "", third = "", thrust = "", twice = "", walking = "",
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
local GROUP = {
	Anyone = "grudge", Bargains = "twice", Legendary = "third", ["Two paths"] = "spellblade",
	["Light weapons"] = "duel", ["Medium weapons"] = "blade", ["Heavy weapons"] = "rhythm", ["Ranged weapons"] = "Hunting",
	["Sailing and diving"] = "Sailing",
	Storm = "storm", Fire = "clap", Sea = "Delving", Holy = "mend", Blood = "scar", Nature = "soft", Death = "echo", Force = "hang2", Ash = "eye",
	Brawler = "measure", Wrestler = "grudge", Godless = "riposte",
} :: { [string]: string }

-- the cards anyone can draw show what their small bonus is about
local BONUS = {
	Health = "breath", Stamina = "walking", Poise = "scar", Carry = "walking", Mana = "mind", ManaReturn = "mind", StaminaReturn = "step",
	Light = "duel", Medium = "blade", Heavy = "rhythm", Ranged = "Hunting", Spell = "storm", Resist = "soft", Healing = "breath",
} :: { [string]: string }

local function group(name: string): string
	return GROUP[name] or STAT[name] or (Art.Image[name] and name) or "blade"
end

function Art.image(key: string): string?
	local id = Art.Image[key]
	return id ~= "" and id or nil
end
function Art.stat(id: string): string return STAT[id] or "blade" end
function Art.job(id: string): string return id end
function Art.card(card: any): string
	local bonus = (card.group == "Anyone" or card.group == "Bargains") and card.bonus[1] and BONUS[card.bonus[1][1]]
	return OWN[card.name] or bonus or group(card.group)
end
function Art.ability(ability: any): string return OWN[ability.name] or group(ability.group) end

return Art
