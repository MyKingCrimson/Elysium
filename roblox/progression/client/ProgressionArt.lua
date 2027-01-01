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
