
-- Roblox stand-ins (only what the data and pure modules touch)
Color3 = { fromHex = function(s) return { hex = s } end, fromRGB = function(r, g, b) return { r, g, b } end }
Enum = setmetatable({}, { __index = function(_, k)
	return setmetatable({}, { __index = function(_, v) return k .. "." .. v end })
end })
local Node = {}
Node.__index = function(t, k) return Node[k] or rawget(t, "_kids")[k] end
local function node(name, parent, file)
	local n = setmetatable({ Name = name, Parent = parent, _kids = {}, _file = file }, Node)
	if parent then parent._kids[name] = n end
	return n
end
function Node:WaitForChild(name) local c = self._kids[name]; assert(c, "missing child " .. name .. " of " .. self.Name); return c end
function Node:FindFirstChild(name) return self._kids[name] end
function Node:GetChildren() local t = {} for _, c in pairs(self._kids) do table.insert(t, c) end return t end
function Node:IsA(cls) if cls == "ModuleScript" then return self._file ~= nil end return cls == "Folder" and self._file == nil end
local MODS, CACHE = {}, {}
local realRequire = require
function require(x)
	if type(x) == "table" and x._file then
		if CACHE[x] == nil then CACHE[x] = { MODS[x._file](x) } end
		return CACHE[x][1]
	end
	return realRequire(x)
end
local ROOT = node("Lore", nil, nil)

KNOWN_ITEMS = {Accessory = true, AesirBoots = true, AesirChest = true, AesirGloves = true, AesirGreaves = true, AesirGreaveweave = true, AesirHelm = true, AesirWeave = true, AglioneroDoublet = true, AlphaWolfBoots = true, AlphaWolfChest = true, AlphaWolfGloves = true, AlphaWolfGreaves = true, AlphaWolfHelm = true, AmarantisRobe = true, ArmingDoublet = true, ArrendellBoots = true, ArrendellChest = true, ArrendellGloves = true, ArrendellGreaves = true, ArrendellHelm = true, AshLegBindings = true, AshMournerShift = true, AshPendant = true, AstorreBoots = true, AstorreChest = true, AstorreGloves = true, AstorreGreaves = true, AstorreHelm = true, BagOfHolding = true, Bandage = true, BarolerisCoat = true, BearBoots = true, BearChest = true, BearGloves = true, BearGreaves = true, BearHelm = true, BelethHides = true, BelethLegwraps = true, Belt = true, BoarBoots = true, BoarChest = true, BoarGloves = true, BoarGreaves = true, BoarHelm = true, Boots = true, Brigandine = true, Brocade = true, BrunelciaVest = true, CaptainsCoat = true, CaptainsGreatcoat = true, Carry = true, Chest = true, Dagger = true, DeathLoss = true, DeckSlops = true, DeckhandStripes = true, DeerBoots = true, DeerChest = true, DeerGloves = true, DeerGreaves = true, DeerHelm = true, Emberwrap = true, FellLegionBoots = true, FellLegionChest = true, FellLegionGloves = true, FellLegionGreaves = true, FellLegionHelm = true, FighterWraps = true, FurTunic = true, Gambeson = true, GladiatorBoots = true, GladiatorChest = true, GladiatorGloves = true, GladiatorGreaves = true, GladiatorHelm = true, Gloves = true, GrapplingHook = true, Greataxe = true, GreenGuildSmock = true, GuildLivery = true, HareBoots = true, HareChest = true, HareGloves = true, HareGreaves = true, HareHelm = true, Helmet = true, HuntersCharm = true, InquisitorBoots = true, InquisitorCassock = true, InquisitorChest = true, InquisitorGloves = true, InquisitorGreatcoat = true, InquisitorGreaves = true, InquisitorHelm = true, InquisitorHose = true, IronBand = true, KindOrder = true, LamellarCorselet = true, LeatherBelt = true, LeatherBreeches = true, LeatherJack = true, LeviathanBoots = true, LeviathanChest = true, LeviathanGloves = true, LeviathanGreaves = true, LeviathanHelm = true, LevitharCoat = true, LinenShirt = true, MailChausses = true, MailHauberk = true, MailShirt = true, MalbecariSilks = true, MontefalcorTunic = true, MoonmarkedBoots = true, MoonmarkedChest = true, MoonmarkedGloves = true, MoonmarkedGreaves = true, MoonmarkedHelm = true, NaturalistCoat = true, NebbiarnoHabit = true, NoNameWaistcoat = true, OrchardRing = true, PaddedHose = true, Pants = true, PathCoin = true, PilgrimWrap = true, PlateHarness = true, PlatedLegs = true, Ration = true, RebelCoat = true, Ring = true, RingbearerRing = true, RoadTrenchcoat = true, SangiovessaDoublet = true, SangrataSignet = true, Satchel = true, ScaleVest = true, ShamanBindings = true, ShipwrightRig = true, Shroud = true, ShudderingCoat = true, Spear = true, SplintedGambeson = true, SplintedLeggings = true, StormWallBoots = true, StormWallChest = true, StormWallGloves = true, StormWallGreaves = true, StormWallHelm = true, StormwallOilskin = true, SunlessDuster = true, SwampbornLegwraps = true, SwampbornWrap = true, Sword = true, SyrahvorraJack = true, TempranissioCoat = true, Tidecloth = true, TravelCloak = true, Underarmor = true, ValleyVestment = true, Vanguard = true, VanguardCuirass = true, VanguardGauntlets = true, VanguardGreaves = true, VanguardHelm = true, VanguardSabatons = true, VessinaBoots = true, VessinaChest = true, VessinaGloves = true, VessinaGreaves = true, VessinaHelm = true, VessinaHose = true, ViaticBoots = true, ViaticBreeches = true, ViaticChest = true, ViaticCoat = true, ViaticGloves = true, ViaticGreaves = true, ViaticHelm = true, VigilShirt = true, WailRags = true, WallPaladinBoots = true, WallPaladinChest = true, WallPaladinGloves = true, WallPaladinGreaves = true, WallPaladinHelm = true, Warden = true, WardenBelt = true, WardenChausses = true, WardenCloak = true, WardenCoif = true, WardenGauntlets = true, WardenHauberk = true, WardenSabatons = true, Wardweave = true, Wayfarer = true, WayfarerBoots = true, WayfarerGloves = true, WayfarerHood = true, WayfarerJerkin = true, WayfarerTrousers = true, WhaleOil = true, WolfBoots = true, WolfChest = true, WolfGloves = true, WolfGreaves = true, WolfHelm = true, WoolTunic = true, bag = true, bar = true}
local F1 = node("Data", ROOT, nil)
MODS["Data/LoreTypes.lua"] = function(script)
--!strict
-- Purpose: shared types for lore data (questlines, NPCs, dialogue, in-world documents).
-- Dependencies: none. Pure type definitions; no logic.
-- Public API: exported types QuestLine, Stage, Npc, DialogueNode, Reply, Condition, Effect, Document.

-- How faithful a piece of text is to the sourcebook:
--   "book"    = taken from the book (quoted or closely paraphrased); src names the entry.
--   "derived" = new wording, but every fact in it is in the book.
--   "new"     = invented for the game; needs the owner's OK before it ships.
type Canon = "book" | "derived" | "new"

-- The ten playable peoples, spelled as the game shows them.
type People = "Human" | "Dwarf" | "Vampire" | "Werewolf" | "HighElf"
	| "SwampbornElf" | "Tiefling" | "Orc" | "Aesir" | "Vanir"

-- Conditions are checked on the server. All listed conditions must hold.
type Condition = {
	stageAtLeast: { quest: string, stage: string }?,
	stageIs: { quest: string, stage: string }?,
	flag: string?,        -- per-player flag is set
	notFlag: string?,     -- per-player flag is not set
	marked: string?,      -- place id: the map has a marker of that name
	notMarked: string?,   -- place id: it has none yet
	people: { People }?,  -- speaker's people is one of these
}

-- Effects are applied by the server only, never by the client.
-- Amounts (xp, coin) live in game config under the named key, never here.
type Effect = {
	setFlag: string?,
	startQuest: string?,
	setStage: { quest: string, stage: string }?,
	giveItem: string?,       -- item id from ItemData
	openDocument: string?,   -- document id in this file's documents table
	reward: string?,         -- reward key in the reward config
	marked: string?,         -- place id: applied only once the map marks it
	notMarked: string?,      -- place id: applied only until then
}

type Variant = { when: Condition, text: string }

type Reply = {
	text: string,            -- first person, sentence case, one line
	tag: string?,            -- shown after " · ": "starts a quest", "costs coin", ...
	when: Condition?,        -- hidden unless this holds
	go: string?,             -- next node id; nil ends the talk
	effects: { Effect }?,
}

type DialogueNode = {
	speaker: string,         -- npc id, or "self" for the player's own thought
	text: string,            -- one paragraph, three lines at most
	variants: { Variant }?,  -- first match replaces text
	replies: { Reply }?,     -- at most four; nil = "Continue" then go/next
	next: string?,
	effects: { Effect }?,    -- applied when the node is shown
	canon: Canon,
	src: string?,            -- sourcebook entry the facts come from
}

type Npc = {
	id: string,
	name: string,            -- canon spelling; a title when the book gives no name
	role: string,            -- the line under the name in the Dialogue panel
	people: string,
	place: string,           -- place id in the world map
	greeting: string,        -- dialogue node id when talked to
	canon: Canon,
	src: string,
	notes: string?,          -- for writers only, never shown in game
}

type Stage = {
	id: string,
	title: string,           -- journal heading, sentence case
	objective: string,       -- the interface's voice: plain, present tense
	variants: { { when: Condition, title: string?, objective: string? } }?, -- first match replaces title and objective
	canon: Canon,
	src: string?,
}

type Document = {
	id: string,
	head: string,            -- what the document is, sentence case
	body: { string },        -- paragraphs, in the world's hand
	foot: string?,
	canon: Canon,
	src: string?,
}

type QuestLine = {
	id: string,
	title: string,
	region: string,
	levels: { number },      -- { min, max }
	summary: string,         -- for writers and the journal's first page
	next: { string }?,       -- questline ids this one leads into
	stages: { Stage },
	npcs: { Npc },
	dialogue: { [string]: DialogueNode },
	documents: { [string]: Document },
}

return nil
end
node("LoreTypes", F1, "Data/LoreTypes.lua")
local F2 = node("ambient", F1, nil)
MODS["Data/ambient/Barks.lua"] = function(script)
--!strict
-- Purpose: ambient one-liners ("barks") that townsfolk say when a player walks past, by place, with optional
-- conditions (time of day, weather, quest stage, the player's people, flags). Pure flavour: no effects.
-- Dependencies: none (pure data). Server only: LoreCore.barks sends a player the lines they may hear.
-- Public API: returns { rules, places: { [placeId]: { Bark } } }.
-- Source: Elysium, The First Sourcebook, Books VII to X; each line's src names the fact it rests on.

type Canon = "book" | "derived" | "new"
type When = {
	time: ("dawn" | "day" | "dusk" | "night")?,
	weather: ("rain" | "storm" | "fog")?,
	stageBefore: { quest: string, stage: string }?,  -- only before the player reaches this stage
	stageAtLeast: { quest: string, stage: string }?,
	people: { string }?,                             -- the passing player's people
	flag: string?,
}
type Bark = { text: string, when: When?, src: string?, canon: Canon }

-- How barks play (numbers are proposals for the client config, here only as guidance for writers).
local rules = {
	length = "One line, 70 characters at most. Overhead bubble in prose face, fades after a few seconds.",
	voice = "The world's voice: what this person would actually mutter. Never interface words, never quest hints by name.",
	repeat_ = "An NPC never repeats a line to the same player within a session; a place cycles its lines before reusing.",
	range = "Said only to the nearest passing player, within a few studs, and only in the player's own client.",
}

local places: { [string]: { Bark } } = {
	-- Hearthholm --------------------------------------------------------------------------------------------
	hearthholm = {
		{ text = "Warm your hands at the hearth. It's free. It's always been free.", canon = "book", src = "IX Hearthholm (the hearth on the green)" },
		{ text = "Four times they've relaid that hearth. Never once let it go out.", canon = "book", src = "IX Hearthholm" },
		{ text = "Don't look at the keep. Just... don't.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "My mother's in there. My mother's in the keep.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Joe hasn't slept in three days. Somebody make him sit.", when = { stageBefore = { quest = "sealed_keep", stage = "hold_green" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Shutters closed and the light's coming in like morning. At midnight.", when = { time = "night", stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "book", src = "VI Angels of Amaria (the signs)" },
		{ text = "The cows won't go near the keep wall. Won't, and I don't blame them.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "book", src = "VI Angels of Amaria (livestock behaving strangely)" },
		{ text = "You brought them out. You brought my boy out.", when = { stageAtLeast = { quest = "sealed_keep", stage = "aftermath" } }, canon = "new" },
		{ text = "You look like you haven't slept. None of us have, since the Inquisition came.", when = { flag = "restless_month" }, canon = "book", src = "VI Angels of Amaria (everyone present sleeps badly for a month)" },
		{ text = "Sixty years since the bridge went. Sixty years of the long way round.", canon = "book", src = "IX Hearthholm (the broken pass)" },
		{ text = "One road out now. North, to Vessina. Mind the second glass.", when = { marked = "hearthholm.graveyard" }, canon = "derived", src = "Owner, Dec 22 (the course of the roads); IX Vessina Sangrata (the hospitality tradition)" },
		{ text = "Joe's a tavern-keeper. That's all. Don't ask him about the Wall.", canon = "book", src = "IX Hearthholm (the tavern)" },
		{ text = "Off the Carriage? Thought so. You've got that look.", canon = "derived", src = "X Ringbearers (most understand within the hour)" },
		{ text = "Mind the Brannocks' anvil. That forge hasn't gone cold since my granddad.", canon = "derived", src = "IX Hearthholm (the dwarven smithy, three generations)" },
		{ text = "Another dwarf on the green! Haldor'll be pleased, see if he isn't.", when = { people = { "Dwarf" } }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},

	-- The Gilded Path ------------------------------------------------------------------------------------
	gilded_path = {
		{ text = "Look at it glow. Hour before dawn, every day. Never gets old.", when = { time = "dawn" }, canon = "book", src = "VII (in the hour before dawn it glows very faintly)" },
		{ text = "Stay on the stones after dark, friend.", when = { time = "dusk" }, canon = "book", src = "VII (step off the road and you step out of his protection)" },
		{ text = "Drop you copper, drop you gold, the road remembers what is told...", canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "One for the road. It was my mother's, and she'd have wanted it here.", canon = "derived", src = "II The Warden of the Way (the offering)" },
		{ text = "Step you light upon the gilded road, step you light, the toll is owed...", canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "Horse coming. Mind your side.", canon = "new" },
		{ text = "Astorre to Auramvale to the Wall. No road shines like it.", canon = "derived", src = "Owner, Dec 22 (the trade road that supplies the Wall)" },
		{ text = "Pressed my last copper at the Vessina crossroads. Never felt safer.", when = { marked = "gilded_path.vessina_road" }, canon = "book", src = "II The Warden of the Way (the offering)" },
		{ text = "Loaded at Vessina, bound for the Wall. They weighed every crate.", canon = "book", src = "IX Lumengard (the vampire houses bill the Inquisition by weight)" },
		{ text = "Shelter, a meal and a blessing, they say. Never once turned anyone away.", canon = "book", src = "X The Viatics (the waystations)" },
		{ text = "Paladin coming home. Twenty-eight days off. Look at his eyes.", canon = "book", src = "X The Inquisition (eleven days on, twenty-eight off)" },
		{ text = "This stretch is worn smooth. Can't feel the coins. Walk faster.", when = { flag = "worn_stretch_open" }, canon = "book", src = "VII (its upkeep)" },
	},

	-- Where a Viatic crew works on the Path -------------------------------------------------------------
	road_works = {
		{ text = "Mortar, stone, coin. Mortar, stone, coin.", canon = "book", src = "VII (its upkeep: mortar, stone and embedded coin)" },
		{ text = "Not there. That one's still setting.", canon = "new" },
		{ text = "Five months in, and not one complaint. My knees don't count.", canon = "derived", src = "X The Viatics (joining)" },
		{ text = "Somebody's last copper, this one. Set it where it shows.", canon = "derived", src = "X The Viatics (the road-coin)" },
		{ text = "Feel that underfoot? That's how it should be.", canon = "derived", src = "VII (its upkeep)" },
	},

	-- Brewham ---------------------------------------------------------------------------------------------
	brewham = {
		{ text = "Don't know you.", canon = "book", src = "IX Brewham (strangers mistrusted on principle)" },
		{ text = "Stranger. Keep your hands where Rosamund can see them.", canon = "derived", src = "IX Brewham" },
		{ text = "Our ale goes up to Astorre and down to the Wall. Yours doesn't.", canon = "book", src = "IX Brewham (its ales travel the Path)" },
		{ text = "A Viatic never says no to a Brewham ale. Don't ask why. Nobody wrote it down.", canon = "book", src = "IX Brewham" },
		{ text = "Barley's good this year. Tell the river houses we're not selling.", canon = "new" },
		{ text = "Evening, neighbour.", when = { flag = "brewham_friend" }, canon = "derived", src = "IX Brewham (neighbours defended at any cost)" },
		{ text = "That's the one who brought back the fund. Pour them one.", when = { flag = "brewham_friend" }, canon = "new" },
	},

	-- Auramvale ---------------------------------------------------------------------------------------------
	auramvale = {
		{ text = "Hear that? Three hundred shutters. The city remembering it's alive.", when = { time = "dawn" }, canon = "book", src = "IX Auramvale (at sunrise three hundred shopfronts open together)" },
		{ text = "Ten on the Guild's man. No, wait, what did you hear last night?", canon = "book", src = "IX Auramvale (betting; outcomes agreed the night before)" },
		{ text = "Licence? I've got a licence. I've got two. One from each.", canon = "book", src = "IX Auramvale (two-tiered governance)" },
		{ text = "There's no such thing as the Mafia. My cousin says so. He's in it.", canon = "derived", src = "IX Auramvale (the Mafia does not exist, on paper)" },
		{ text = "A bird spoke to me in my father's voice. I paid for it. I think.", canon = "book", src = "IX Auramvale (the Fey Marketplace)" },
		{ text = "Mind the step, love.", canon = "new", src = "Thirty names (the shared turn of phrase)" },
		{ text = "The University wants rocks from the Colum. Good money. Go on.", canon = "derived", src = "IX Auramvale (the learned city)" },
		{ text = "Scholars and smugglers, same tavern, same table. That's Auramvale.", canon = "book", src = "IX Auramvale" },
		{ text = "The Guild Mistress came off a Carriage too, you know. Look at her now.", canon = "book", src = "X Ringbearers (the head of the Guild is a Ringbearer)" },
		{ text = "Don't let a priest tell you your mark's the Valley's. It isn't.", when = { people = { "Tiefling" } }, canon = "book", src = "VIII Tieflings and Aasimar" },
	},

	-- Sedgecombe (quiet village) -------------------------------------------------------------------------
	sedgecombe = {
		{ text = "Bread comes up at dusk.", canon = "derived", src = "XI Mindflayers (dependence)" },
		{ text = "Afternoon.", canon = "derived", src = "DM notes Mindflayers (incurious)" },
		{ text = "No need to go past the hedge.", canon = "derived", src = "XI Mindflayers (limiting movement)" },
		{ text = "Did you say something? No? I thought... no.", canon = "new" },
		{ text = "I asked my wife what she wanted for supper. She cried.", when = { stageAtLeast = { quest = "quiet_village", stage = "after" } }, canon = "new" },
	},

	-- Vessina Sangrata ---------------------------------------------------------------------------------------
	vessina = {
		{ text = "Drink the first glass. The first sip belongs to the city.", canon = "book", src = "IX Vessina Sangrata (the hospitality tradition)" },
		{ text = "The host drinks last. Always. Remember it.", canon = "book", src = "IX Vessina Sangrata" },
		{ text = "Look at the river. Red for miles tonight.", when = { time = "dusk" }, canon = "book", src = "VII (the River of Wine runs red at certain sunsets)" },
		{ text = "Collectors come round tomorrow. Needle or gold, your choice.", canon = "book", src = "IX Vessina Sangrata (the Blood Tax)" },
		{ text = "My family's served Montefalcor since the house came to the river.", canon = "book", src = "IX Vessina Sangrata (donors from families that have served one house)" },
		{ text = "Have you tasted the new wave's stuff? Don't tell anyone I asked.", canon = "book", src = "IX Vessina Sangrata (the new wave)" },
		{ text = "Aglionero's men again. Step aside and let them pass.", canon = "derived", src = "IX Vessina Sangrata (House Aglionero, arrogant and dominant)" },
		{ text = "A Syrahvorra duel at the fountain. Someone insulted a vintage.", canon = "derived", src = "IX Vessina Sangrata (House Syrahvorra's duellists)" },
		{ text = "That's the one who refused the glass. Don't pour for them.", when = { flag = "refused_first_glass" }, canon = "book", src = "DM notes Vessina (refusing the first glass insults the city)" },
		{ text = "Sangiovessa's shutters stayed closed all day. Something's happened up there.", when = { flag = "saw_sanguinius_letter" }, canon = "new" },
		{ text = "Welcome home, cousin of the blood.", when = { people = { "Vampire" } }, canon = "derived", src = "VIII The Blooded Nations (home: Vessina Sangrata)" },
	},

	-- Lumengard -------------------------------------------------------------------------------------------------
	kairos = {
		{ text = "Mind the jellyfish. Don't look too long. Nobody says why.", canon = "book", src = "IX The City of Kairos (the jellyfish decree)" },
		{ text = "Treatment's free in the Outer Ring. That's why I came.", canon = "book", src = "IX The City of Kairos (medical care costs nothing)" },
		{ text = "His Lordship is very kind. Very kind. Say it warmly.", canon = "book", src = "IX The City of Kairos (manner three)" },
		{ text = "Before nightfall they'll offer you the Contract. Listen politely.", when = { stageBefore = { quest = "fog_parts", stage = "outsider" } }, canon = "book", src = "IX The City of Kairos (the Contract)" },
		{ text = "The Third Ring keeps no hours. Neither do the doctors.", canon = "book", src = "IX The City of Kairos (the Third Ring)" },
		{ text = "Is it evening? It's always this green. You stop asking.", canon = "book", src = "IX The City of Kairos (permanent green twilight)" },
		{ text = "A Hound went by. Don't look at the Houndmaster, look at the Hound.", canon = "derived", src = "IX The City of Kairos (Hounds and Houndmasters)" },
		{ text = "Sixty-four statues and I still can't tell you what he looks like.", canon = "derived", src = "IX The City of Kairos (sixty-four identities)" },
	},
	lumengard = {
		{ text = "Look. The Wall's gold against the dusk. Every evening.", when = { time = "dusk" }, canon = "book", src = "IX Lumengard (from the high towers the Wall glows gold)" },
		{ text = "Seven to a team, four hours to a shift. The bed's still warm when you lie down.", canon = "book", src = "IX Lumengard (the reservoirs)" },
		{ text = "Day nine. Two more and I'm off the line.", canon = "book", src = "IX Lumengard (eleven days on, twenty-eight off)" },
		{ text = "Confirm the burn.", canon = "book", src = "X The Inquisition (every report ends)" },
		{ text = "Don't stare at the statue. The one with no face. The paladins notice.", canon = "book", src = "IX Lumengard; VI The Four Horsemen (two paladins at his statue)" },
		{ text = "What does it say under the banner? Nobody reads it aloud any more.", canon = "book", src = "IX Lumengard (the inscription under the banner)" },
		{ text = "A ring. They'll have written you down already, Ringbearer.", canon = "book", src = "X Ringbearers (the Inquisition notices)" },
		{ text = "They watch for twelve. Twelve's nothing. Twelve fits in a barn.", canon = "book", src = "X The Inquisition (the daily war: arithmetic)" },
	},

	-- Siren's End ---------------------------------------------------------------------------------------------
	sirens_end = {
		{ text = "LOUDER! He can't hear you from the seabed if you whisper!", canon = "book", src = "IX Siren's End (the city survives by being heard)" },
		{ text = "Wind's from the east. Noon'll be dim today.", canon = "book", src = "IX Siren's End (daylight depends on the wind)" },
		{ text = "Great-grandmother's marrying my cousin off on Sunday. She's been dead forty years.", canon = "book", src = "IX Siren's End (the continuous dead)" },
		{ text = "Ferry came for the crew again. Sealed. They never come back.", canon = "book", src = "IX Siren's End (the common crew go to Kairos)" },
		{ text = "A man killed a leviathan with his bare hands, they say. Ha!", canon = "book", src = "IX Siren's End (the story the hunters dismiss)" },
		{ text = "Fifteen years on a Jaeger before they'll look at you for a Titan.", canon = "book", src = "IX Siren's End (the fleet)" },
		{ text = "Feel the hull? It's beating. Faint, but it's beating.", canon = "book", src = "IX Siren's End (a Titan's hull pulses)" },
	},

	-- The City of Kairos ------------------------------------------------------------------------------------
	kairos = {
		{ text = "His Lordship is very generous. Very. Say so.", canon = "book", src = "IX The City of Kairos (do not speak of his Lordship with indifference)" },
		{ text = "Don't look at the jellyfish too long. People talk.", canon = "book", src = "IX The City of Kairos (do not study the jellyfish)" },
		{ text = "They'll offer you the Contract before nightfall. Everyone gets offered.", when = { time = "dusk" }, canon = "book", src = "X The Contract of Second Life" },
		{ text = "Treatment's free. You only pay later. Or after.", canon = "derived", src = "IX The City of Kairos (costs nothing at the point of treatment)" },
		{ text = "Sixty-four statues and I still can't tell which face is the real one.", canon = "book", src = "IX The City of Kairos (sixty-four identities)" },
		{ text = "Mind the Hound. It isn't being rude. It's listening.", canon = "derived", src = "IX The City of Kairos (Hounds built for interrogation or watching)" },
		{ text = "Welcome back, citizen.", when = { flag = "kairos_citizen" }, canon = "derived", src = "X The Contract (citizenship)" },
	},

	-- Astorre City ----------------------------------------------------------------------------------------
	astorre = {
		{ text = "Hear the lift? Soft as a heartbeat. Can't sleep without it now.", when = { time = "night" }, canon = "book", src = "IX Astorre City (the lift)" },
		{ text = "Two thrones, one family. Second cousins, this lot.", canon = "book", src = "IX Astorre City (the two thrones)" },
		{ text = "Aesir in the square again, trading. Mind your elbows.", canon = "book", src = "IX Astorre City (the Aesir trade)" },
		{ text = "The deeper doors? Nobody goes to the deeper doors.", canon = "book", src = "IX Astorre City (beneath the city)" },
		{ text = "Forge hasn't gone cold in a generation up there. Listen to it.", canon = "book", src = "IX Astorre City (forge vents)" },
		{ text = "Welcome home, kin of the Colum!", when = { people = { "Dwarf" } }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},
}

return { rules = rules, places = places }
end
node("Barks", F2, "Data/ambient/Barks.lua")
local F3 = node("factions", F1, nil)
MODS["Data/factions/Factions.lua"] = function(script)
--!strict
-- Purpose: every faction a player can hold standing with: names, blocs, tier names, starting standing, relations.
-- Dependencies: none (pure data). Read by a future ReputationService on the server; numbers (tier thresholds,
-- ripple strength, decay) live in that service's config, never here.
-- Public API: returns { blocs: {Bloc}, factions: {Faction}, tiers: {[string]: {string}}, relations: {Relation} }.
-- Source: Elysium, The First Sourcebook, Books IX (The Cities) and X (Orders and Bargains) unless noted.

type Canon = "book" | "derived" | "new"

type Faction = {
	id: string,
	name: string,
	bloc: string,
	tiers: string,            -- key into tiers; the ladder this faction speaks in
	values: string,           -- what raises standing, in one line, for quest writers
	scorns: string,           -- what lowers it
	start: { [string]: number }?, -- starting tier offset by people or "Ringbearer" (0 = neutral tier)
	hidden: boolean?,         -- not shown until discovered in play
	canon: Canon,
	src: string,
}

-- a or b may name a whole bloc as "bloc:<id>".
type Relation = { a: string, b: string, kind: "ally" | "rival" | "enemy" | "owes" }

-- Tier ladders, lowest to highest. The middle entry (index 3) is neutral.
local tiers: { [string]: { string } } = {
	sangrata   = { "Insulted the city", "Unpoured", "Guest", "Poured first", "Laid down", "Of the vintage" },
	cradle     = { "Fed to the deep", "Landsman", "Deckhand", "Jaeger crew", "Titan crew", "Read at the anniversary" },
	spire      = { "Shown the fog", "Unmannered", "Visitor", "Citizen", "Valued", "Received at the spire" },
	inquisition = { "Burn order", "Watched", "Unremarked", "Initiate", "Agent", "Inquisitor" },
	wall       = { "Turned back", "Doubted", "Passing through", "Shield-friend", "Line-tested", "Eleven days held" },
	viaticum   = { "Forgotten by the road", "Remembered", "Traveller", "Novice", "Road priest", "Sent to find the lost" },
	auramvale  = { "Marked", "Stranger", "Customer", "Known face", "Trusted", "One of ours" },
	common     = { "Hated", "Distrusted", "Stranger", "Welcome", "Friend", "Kin" },
	cult       = { "Heretic", "Unclean", "Unknown", "Listener", "Initiate", "Inner circle" },
}

local blocs = {
	{ id = "sangrata", name = "The Ten Houses of Vessina Sangrata", canon = "book", src = "IX Vessina Sangrata" },
	{ id = "sirens_end", name = "The Titan Houses of Siren's End", canon = "book", src = "IX Siren's End" },
	{ id = "kairos", name = "The City of Kairos", canon = "book", src = "IX The City of Kairos; X The Contract of Second Life" },
	{ id = "lumengard", name = "Lumengard and the Wall", canon = "book", src = "IX Lumengard; X The Inquisition" },
	{ id = "road", name = "The Gilded Path", canon = "book", src = "X The Viatics" },
	{ id = "auramvale", name = "Auramvale", canon = "book", src = "IX Auramvale" },
	{ id = "orchard", name = "Towns of the Orchard", canon = "book", src = "IX Hearthholm, Brewham, Astorre City" },
	{ id = "east", name = "The East and the Colum", canon = "book", src = "IX AshenFell" },
	{ id = "west", name = "The Western Reach", canon = "book", src = "IX StormWall" },
	{ id = "arrendell", name = "Arrendell", canon = "book", src = "IX Arrendell" },
	{ id = "beleth", name = "Beleth", canon = "book", src = "VII Beleth; VIII The Blooded Nations" },
	{ id = "babili", name = "Babili", canon = "book", src = "IX Babili" },
	{ id = "cults", name = "The Cults", canon = "book", src = "VI The Cults of Amaria; X The Three Cults of Deimos" },
}

local V = "IX Vessina Sangrata (the ten houses)"
local S = "IX Siren's End"

local factions: { Faction } = {
	-- The Ten Houses ------------------------------------------------------------------------------
	{ id = "h_sangiovessa", name = "House Sangiovessa", bloc = "sangrata", tiers = "sangrata",
		values = "Patience, tradition, keeping your word over years", scorns = "Haste, broken hospitality, refusing the first glass",
		start = { Vampire = 1 }, canon = "book", src = V },
	{ id = "h_aglionero", name = "House Aglionero", bloc = "sangrata", tiers = "sangrata",
		values = "Strength shown openly, vampire dominion", scorns = "Weakness, mortals who forget their place",
		start = { Vampire = 1, Human = -1 }, canon = "book", src = V },
	{ id = "h_baroleris", name = "House Baroleris", bloc = "sangrata", tiers = "sangrata",
		values = "Brokered peace between houses, balanced dealing", scorns = "Feuds started for pride", canon = "book", src = V },
	{ id = "h_amarantis", name = "House Amarantis", bloc = "sangrata", tiers = "sangrata",
		values = "Art, books, salons, rare texts brought home", scorns = "Burned books, philistines", canon = "book", src = V },
	{ id = "h_brunelcia", name = "House Brunelcia", bloc = "sangrata", tiers = "sangrata",
		values = "Long plans, old vintages, things that keep", scorns = "Waste, short-term gain", canon = "book", src = V },
	{ id = "h_montefalcor", name = "House Montefalcor", bloc = "sangrata", tiers = "sangrata",
		values = "Care of the land and the mortal labourers", scorns = "Harm to the vineyard families", canon = "book", src = V },
	{ id = "h_nebbiarno", name = "House Nebbiarno", bloc = "sangrata", tiers = "sangrata",
		values = "Blood-lore, what blood remembers, secrets kept", scorns = "Leaks to the Inquisition", canon = "book", src = V },
	{ id = "h_syrahvorra", name = "House Syrahvorra", bloc = "sangrata", tiers = "sangrata",
		values = "Duels fought cleanly, the watch, discreet enforcement", scorns = "Brawling, cowardice in a duel", canon = "book", src = V },
	{ id = "h_malbecari", name = "House Malbecari", bloc = "sangrata", tiers = "sangrata",
		values = "Pleasure, good company, philosophy after the party", scorns = "Bores and prigs", canon = "book", src = V },
	{ id = "h_tempranissio", name = "House Tempranissio", bloc = "sangrata", tiers = "sangrata",
		values = "New method on old tradition", scorns = "Blind tradition", canon = "book", src = V },
	{ id = "new_wave", name = "The new wave", bloc = "sangrata", tiers = "common",
		values = "Running stills outside the walls, breaking the monopoly", scorns = "House informers", canon = "book",
		src = "IX Vessina Sangrata (three customs: the new wave)" },

	-- The Titan Houses (only Levithar is named in the book; the other five names approved by the owner Dec 15) --------
	{ id = "h_levithar", name = "House Levithar", bloc = "sirens_end", tiers = "cradle",
		values = "Long routes kept on schedule; the Ghostwood; bringing the dead home", scorns = "Cowardice at sea",
		canon = "book", src = S .. " (the Ghostwood); Captain Veranth Levithar's letter" },
	{ id = "h_balaenor", name = "House Balaenor", bloc = "sirens_end", tiers = "cradle",
		values = "Dwarf whale oil, the Sunless Sea voyages", scorns = "Lost barrels", canon = "new", src = S .. " (name approved Dec 15)" },
	{ id = "h_ceterin", name = "House Ceterin", bloc = "sirens_end", tiers = "cradle",
		values = "Loud funerals, names read aloud, honouring crews", scorns = "Quiet grief, forgetting the dead", canon = "new", src = S .. " (name approved Dec 15)" },
	{ id = "h_pristane", name = "House Pristane", bloc = "sirens_end", tiers = "cradle",
		values = "The old rite: an heir who will hunt a leviathan", scorns = "Houses that rest on a founder's kill", canon = "new", src = S .. " (name approved Dec 15)" },
	{ id = "h_morrow", name = "House Morrow", bloc = "sirens_end", tiers = "cradle",
		values = "The Kairos contract kept to the letter; undead captains", scorns = "Questions about where the crews go", canon = "new", src = S .. " (name approved Dec 15)" },
	{ id = "h_skerrin", name = "House Skerrin", bloc = "sirens_end", tiers = "cradle",
		values = "Jaeger patrols, training junior captains", scorns = "Reckless deep-water risks", canon = "new", src = S .. " (name approved Dec 15)" },
	{ id = "bone_guild", name = "The bone-shipwrights", bloc = "sirens_end", tiers = "common",
		values = "Leviathan bone brought in whole, the craft kept secret", scorns = "Prying into the resins", canon = "book",
		src = S .. " (the fleet)" },

	-- Kairos -------------------------------------------------------------------------------------------
	{ id = "spire", name = "The Court of the Spire", bloc = "kairos", tiers = "spire",
		values = "The three manners kept, contracts honoured, his Lordship spoken of with warmth",
		scorns = "Remarks on lineage, study of the jellyfish, indifference", canon = "book", src = "IX The City of Kairos (the manners)" },
	{ id = "third_ring", name = "The physicians of the Third Ring", bloc = "kairos", tiers = "common",
		values = "Rare specimens, bodies for study, skill in medicine", scorns = "Interference with treatment", canon = "book",
		src = "IX The City of Kairos (the four districts)" },
	{ id = "houndmasters", name = "The Houndmasters", bloc = "kairos", tiers = "common",
		values = "Tracking, finding what fled the city", scorns = "Harm to a Hound", canon = "book",
		src = "IX The City of Kairos (thinking machines and hounds)" },
	{ id = "rebellion", name = "The brothers' rebellion", bloc = "kairos", tiers = "cult", hidden = true,
		values = "Quiet help to the Heartless Commander and the Soulful Dead", scorns = "Betrayal to the watch", canon = "book",
		src = "IX The City of Kairos (the rebellion); DM notes Luprecal" },

	-- Lumengard and the Wall ---------------------------------------------------------------------------
	{ id = "inquisition", name = "The Inquisition", bloc = "lumengard", tiers = "inquisition",
		values = "Corruption found early, the burn confirmed, desire held down", scorns = "Hidden corruption, unburned dead, Valley relics",
		start = { Ringbearer = -1, Tiefling = -1 }, canon = "book", src = "X The Inquisition; X Ringbearers (the ring marks its bearer)" },
	{ id = "paladins", name = "The paladins of the Wall", bloc = "lumengard", tiers = "wall",
		values = "Shifts on the line, supply convoys delivered", scorns = "Deserters, Wall supplies sabotaged", canon = "book",
		src = "IX Lumengard; X The Inquisition (the paladins)" },
	{ id = "asthopholean", name = "The clergy of Asthopholes", bloc = "lumengard", tiers = "common",
		values = "Tithes paid by weight, the First Flame tended", scorns = "Doubt about the founder", canon = "book",
		src = "IX Lumengard; II Asthopholes" },

	-- The road -----------------------------------------------------------------------------------------
	{ id = "viaticum", name = "The Viaticum", bloc = "road", tiers = "viaticum",
		values = "Coins pressed honestly, the road repaired, travellers protected", scorns = "Blood spilled on the road for cruel reason",
		canon = "book", src = "X The Viatics; II The Warden of the Way" },

	-- Auramvale ----------------------------------------------------------------------------------------
	{ id = "guild", name = "The Merchant's Guild", bloc = "auramvale", tiers = "auramvale",
		values = "Contracts kept, trade moved, Arena bouts fought as agreed", scorns = "Broken contracts", canon = "book", src = "IX Auramvale" },
	{ id = "mafia", name = "The Mafia", bloc = "auramvale", tiers = "auramvale",
		values = "Favours repaid, silence", scorns = "Talking to the Guild", canon = "book",
		src = "IX Auramvale; VIII The Changelings of Auramvale" },
	{ id = "university", name = "Auramvale University", bloc = "auramvale", tiers = "common",
		values = "Specimens, maps, star charts, records brought in", scorns = "Lost or burned records", canon = "book", src = "IX Auramvale" },

	-- Towns of the Orchard -----------------------------------------------------------------------------
	{ id = "hearthholm", name = "Hearthholm", bloc = "orchard", tiers = "common",
		values = "The keep emptied, the village defended", scorns = "Harm on the green", canon = "book", src = "IX Hearthholm" },
	{ id = "brewham", name = "Brewham", bloc = "orchard", tiers = "common",
		values = "Neighbours defended, the road fund paid", scorns = "Strangers who take sides", start = { Ringbearer = -1 },
		canon = "book", src = "IX Brewham (strangers mistrusted on principle)" },
	{ id = "astorre", name = "The Joined Throne of Astorre", bloc = "orchard", tiers = "common",
		values = "Dwarf and human kept together, the seals left shut", scorns = "Opening the deeper doors",
		start = { Dwarf = 1 }, canon = "book", src = "IX Astorre City" },

	-- Further regions (written in full when the map reaches them) --------------------------------------
	{ id = "ashenfell", name = "The council of AshenFell", bloc = "east", tiers = "common",
		values = "Ghostwood kept from wrong buyers, the medicine arriving", scorns = "Threats to the contract", canon = "book", src = "IX AshenFell" },
	{ id = "stormwall", name = "The Council of Captains", bloc = "west", tiers = "common",
		values = "Tariffs paid, weather read well", scorns = "Sailing west without permission", canon = "book", src = "IX StormWall" },
	{ id = "high_seers", name = "The High Seers", bloc = "arrendell", tiers = "common",
		start = { HighElf = 1, SwampbornElf = -1 }, values = "Harvests delivered, the haze undisturbed", scorns = "Unrest among the Swampborn",
		canon = "book", src = "IX Arrendell" },
	{ id = "green_guild", name = "The Green Guild", bloc = "arrendell", tiers = "common",
		values = "Trade, botany, translation", scorns = "Smuggled narcotics", canon = "book", src = "IX Arrendell" },
	{ id = "swampborn", name = "The Swampborn", bloc = "arrendell", tiers = "common",
		start = { SwampbornElf = 1 }, values = "Help with the harvest, shelter from their masters", scorns = "Siding with the High Seers",
		canon = "book", src = "IX Arrendell; VIII The Elves" },
	{ id = "beleth_tribes", name = "The tribes of Beleth", bloc = "beleth", tiers = "common",
		start = { Werewolf = 1, Aesir = 0 }, values = "Root-shrines honoured, the wolves respected", scorns = "Felling the forests",
		canon = "book", src = "VII Beleth; II Aranyi" },
	{ id = "babili", name = "The factions of Babili", bloc = "babili", tiers = "common",
		values = "Knowledge brought in, anything at all", scorns = "Hoarded knowledge", canon = "book", src = "IX Babili" },

	-- Cults (hidden until met) -------------------------------------------------------------------------
	{ id = "thirteenth", name = "The Thirteenth", bloc = "cults", tiers = "cult", hidden = true,
		values = "Fighting the other cults; the Wall kept standing, by their own means", scorns = "Inquisition informers",
		canon = "book", src = "VI The Cults of Amaria; DM notes" },
	{ id = "amaria_cults", name = "The Cults of Amaria", bloc = "cults", tiers = "cult", hidden = true,
		values = "Carrying her love outward", scorns = "Burning the corrupted", canon = "book", src = "VI The Cults of Amaria" },
	{ id = "trembling", name = "The Trembling Fraternity", bloc = "cults", tiers = "cult", hidden = true,
		values = "Tender vigils, shared fear", scorns = "Mockery of the afraid", canon = "book", src = "X The Three Cults of Deimos" },
	{ id = "echos_wail", name = "The Echo's Wail", bloc = "cults", tiers = "cult", hidden = true,
		values = "Hunting the frightened", scorns = "The Shuddering Order", canon = "book", src = "X The Three Cults of Deimos" },
	{ id = "shuddering", name = "The Shuddering Order", bloc = "cults", tiers = "cult", hidden = true,
		values = "The trial, entered alone and unarmed", scorns = "The Echo's Wail", canon = "book", src = "X The Three Cults of Deimos" },
}

-- Ripples: standing gained with one faction moves the other by the config's ripple strength.
local relations: { Relation } = {
	{ a = "h_sangiovessa", b = "h_aglionero", kind = "rival" },      -- the two ends of the city's politics
	{ a = "h_baroleris", b = "h_sangiovessa", kind = "ally" },
	{ a = "h_baroleris", b = "h_aglionero", kind = "ally" },
	{ a = "h_tempranissio", b = "viaticum", kind = "ally" },          -- the only house sometimes allied with the Viatics
	{ a = "new_wave", b = "h_sangiovessa", kind = "rival" },
	{ a = "new_wave", b = "h_brunelcia", kind = "rival" },
	{ a = "h_nebbiarno", b = "inquisition", kind = "enemy" },          -- the Inquisition wants the barred research
	{ a = "bloc:sangrata", b = "inquisition", kind = "owes" },          -- the road: the houses bill the Inquisition by weight
	{ a = "bloc:sirens_end", b = "spire", kind = "owes" },               -- all six Titan houses hold Kairos contracts
	{ a = "ashenfell", b = "spire", kind = "owes" },
	{ a = "rebellion", b = "spire", kind = "enemy" },
	{ a = "guild", b = "mafia", kind = "rival" },
	{ a = "inquisition", b = "amaria_cults", kind = "enemy" },
	{ a = "inquisition", b = "thirteenth", kind = "enemy" },
	{ a = "thirteenth", b = "amaria_cults", kind = "enemy" },
	{ a = "paladins", b = "inquisition", kind = "ally" },
	{ a = "high_seers", b = "swampborn", kind = "enemy" },
	{ a = "echos_wail", b = "shuddering", kind = "rival" },
	{ a = "university", b = "inquisition", kind = "rival" },          -- Naturalist Society's complaints on tiefling misdiagnosis
}

return { blocs = blocs, factions = factions, tiers = tiers, relations = relations }
end
node("Factions", F3, "Data/factions/Factions.lua")
MODS["Data/factions/Feuds.lua"] = function(script)
--!strict
-- Purpose: faction PvP missions ("feuds"): a faction a character is sworn to asks for marks taken from players sworn
--   to one of its rivals or enemies. Owner's rules (Dec 15): only between sworn rivals, never against an unsworn
--   player, never on the Gilded Path (CombatServer's NoPvP parts already stop player hits there).
-- Dependencies: none (pure data). Read by LoreRegistry (checks every faction and that each pair is rival or enemy in
--   Factions.relations), LoreFeuds (rules) and FeudService (credit). Rewards are keys in LoreConfig.Rewards.
-- Public API: returns { feuds = { Feud } }.
--
-- A mark is a player of an `against` faction downed by the feud's holder (CombatServer's CombatDefeat event).
-- Briefs follow the design-system Dialogue panel: one paragraph, at most three lines. canon: derived = from the
-- book's values and scorns of the two factions; the quarrels themselves are in the book.

type Feud = {
	id: string,
	faction: string, -- the faction that gives it; the holder must be sworn to it
	against: { string }, -- factions whose sworn players count; each is a rival or enemy of `faction`
	title: string,
	brief: string,
	marks: number,
	reward: string,
	canon: string,
	src: string,
}

local V = "IX Vessina Sangrata (the ten houses, three customs)"

local feuds: { Feud } = {
	-- Vessina Sangrata ---------------------------------------------------------------------------------------------
	{ id = "feud_first_glass", faction = "h_sangiovessa", against = { "h_aglionero", "new_wave" },
		title = "The first glass refused",
		brief = "Aglionero pours for itself and the stills outside the walls pour for anyone. The house keeps its word over years; remind them what a broken welcome costs. Three of theirs, brought low where the road allows it.",
		marks = 3, reward = "feud_house", canon = "derived", src = V },
	{ id = "feud_open_hand", faction = "h_aglionero", against = { "h_sangiovessa" },
		title = "Strength shown openly",
		brief = "Sangiovessa calls its patience a virtue. Aglionero calls it hiding. Show the city whose hand is stronger: three of the patient house, put on the ground in the open.",
		marks = 3, reward = "feud_house", canon = "derived", src = V },
	{ id = "feud_still_runners", faction = "new_wave", against = { "h_sangiovessa", "h_brunelcia" },
		title = "Break the monopoly",
		brief = "The old houses send their sworn to watch our stills. Every one of them we send home bruised is a night the copper runs. Three marks, and the next barrel has your name chalked on it.",
		marks = 3, reward = "feud_common", canon = "derived", src = V },
	{ id = "feud_barred_pages", faction = "h_nebbiarno", against = { "inquisition" },
		title = "What blood remembers",
		brief = "The Inquisition wants the barred research and sends its sworn to sniff at our doors. Blood remembers who came knocking. Turn two of them back, and make sure they remember it too.",
		marks = 2, reward = "feud_house", canon = "derived", src = V .. "; X The Inquisition" },

	-- Lumengard and the cults -----------------------------------------------------------------------------------------
	{ id = "feud_hidden_corruption", faction = "inquisition", against = { "amaria_cults", "thirteenth", "h_nebbiarno" },
		title = "Corruption found early",
		brief = "Some who swear to cults walk the roads wearing ordinary faces. Find those sworn to Amaria's love, to the Thirteenth or to Nebbiarno's barred work, and bring three of them down. The burn is confirmed later.",
		marks = 3, reward = "feud_inquisition", canon = "derived", src = "X The Inquisition; VI The Cults of Amaria" },
	{ id = "feud_informers", faction = "thirteenth", against = { "inquisition", "amaria_cults" },
		title = "By our own means",
		brief = "The Wall stands because someone fights what crawls toward it, and the Inquisition burns us for the trouble. Its informers and Amaria's carriers both walk the roads. Three of either, put down.",
		marks = 3, reward = "feud_cult", canon = "derived", src = "VI The Cults of Amaria; DM notes" },
	{ id = "feud_carry_her_love", faction = "amaria_cults", against = { "inquisition", "thirteenth" },
		title = "Those who burn the loved",
		brief = "They burn what she touched and call it mercy. Her love goes outward through us, and those sworn to the pyre stand in its way. Lay three of them in the dirt.",
		marks = 3, reward = "feud_cult", canon = "derived", src = "VI The Cults of Amaria" },
	{ id = "feud_the_hunt", faction = "echos_wail", against = { "shuddering" },
		title = "The frightened run",
		brief = "The Shuddering Order walks into its trial unarmed and calls that courage. Teach them what the Wail hunts. Two of the Order, caught and brought down.",
		marks = 2, reward = "feud_cult", canon = "derived", src = "X The Three Cults of Deimos" },
	{ id = "feud_the_trial", faction = "shuddering", against = { "echos_wail" },
		title = "Fear, faced",
		brief = "The Wail feeds on those who run. Do not run. Find two who are sworn to it and stand your ground until they are the ones on the floor.",
		marks = 2, reward = "feud_cult", canon = "derived", src = "X The Three Cults of Deimos" },

	-- Kairos -------------------------------------------------------------------------------------------------------------
	{ id = "feud_torn_contracts", faction = "rebellion", against = { "spire" },
		title = "Contracts torn",
		brief = "Those sworn to the Court keep the manners and report what they see. Every one we lay down is a night the watch looks the other way. Three of the Court's sworn.",
		marks = 3, reward = "feud_cult", canon = "derived", src = "IX The City of Kairos (the rebellion)" },
	{ id = "feud_bad_debts", faction = "spire", against = { "rebellion" },
		title = "A debt of manners",
		brief = "His Lordship speaks warmly of everyone, even those who help the Heartless Commander. The Court does not need to. Three of the brothers' sworn, brought down, and nothing said of it at dinner.",
		marks = 3, reward = "feud_spire", canon = "derived", src = "IX The City of Kairos (the manners)" },

	-- Auramvale ----------------------------------------------------------------------------------------------------------
	{ id = "feud_broken_contracts", faction = "guild", against = { "mafia" },
		title = "Contracts kept",
		brief = "The Guild settles its quarrels in the Arena, as agreed. The Mafia's sworn settle theirs in alleys. Meet three of them anywhere off the Gilded Path and settle it the Guild's way: openly.",
		marks = 3, reward = "feud_auramvale", canon = "derived", src = "IX Auramvale" },
	{ id = "feud_dues", faction = "mafia", against = { "guild" },
		title = "Favours repaid",
		brief = "The Guild's sworn talk too much and pay too little. Three of them, quietly put on the ground. Nobody saw anything. Nobody ever does.",
		marks = 3, reward = "feud_auramvale", canon = "derived", src = "IX Auramvale" },
	{ id = "feud_lost_records", faction = "university", against = { "inquisition" },
		title = "Records unburned",
		brief = "The Naturalist Society's complaints went unanswered and its specimens went to the pyre. Two of the Inquisition's sworn, stopped before they reach the archive. Bring back nothing burned.",
		marks = 2, reward = "feud_common", canon = "derived", src = "IX Auramvale" },

	-- Arrendell ----------------------------------------------------------------------------------------------------------
	{ id = "feud_the_haze", faction = "high_seers", against = { "swampborn" },
		title = "The haze undisturbed",
		brief = "Unrest spreads through the fields and the harvest comes in late. Those sworn to the Swampborn stir it. Three of them, put down before the haze is broken.",
		marks = 3, reward = "feud_common", canon = "derived", src = "IX Arrendell" },
	{ id = "feud_shelter", faction = "swampborn", against = { "high_seers" },
		title = "Shelter from the masters",
		brief = "The Seers send their sworn to count our backs in the fields. Three of them, laid low, and the overseers will think twice before the next count.",
		marks = 3, reward = "feud_common", canon = "derived", src = "IX Arrendell; VIII The Elves" },
}

return { feuds = feuds }
end
node("Feuds", F3, "Data/factions/Feuds.lua")
local F4 = node("flow", F1, nil)
MODS["Data/flow/QuestFlow.lua"] = function(script)
--!strict
-- Purpose: how the written questlines run in the world: which greeting an NPC uses at each point, scenes that play
-- when a player arrives somewhere, quest fights, and one-time rules that move stages when their conditions hold.
-- Dependencies: none (pure data, LoreTypes conditions and effects). Read by QuestService and NpcService (server).
-- Public API: returns { greetings, scenes, foes, rules }.
--
-- Conditions are LoreTypes.Condition plus: flags = { all of these }, anyFlag = { one of these },
-- stageBefore = { quest, stage }, any = { Condition, ... } (one of them holds), repAtLeast = { faction, tier }.
-- Automatic flags: talked_<spawnId> when a talk with that NPC starts; scene_<sceneId> when a scene has played.
-- Writing rules: what is said lives in the questline files; this file only says when and where.

-- Greetings: per world spawn id, the first entry whose `when` holds is used. With fallback = false the NPC has
-- nothing to say outside these entries; otherwise it falls back to its NPC entry's greeting.
local greetings = {
	joe = {
		{ quest = "eleventh_day", node = "joe_after_unmaking", when = { stageIs = { quest = "eleventh_day", stage = "unmaking" }, flag = "keep_held" } },
		{ quest = "sealed_keep", node = "joe_after", when = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, flag = "lady_defeated" } },
	},
	lady = { fallback = true },
	lady_gate = { fallback = true },
	aldith = {
		{ quest = "road_remembers", node = "aldith_report", when = { stageIs = { quest = "road_remembers", stage = "report" } } },
	},
	crew_lead = {
		{ quest = "road_remembers", node = "crew_done", when = { stageIs = { quest = "road_remembers", stage = "relay" }, flag = "coin_for_harl" } },
	},
	harl = { fallback = true },
	rosamund = {
		{ quest = "second_pour", node = "rosa_return", when = { stageIs = { quest = "second_pour", stage = "choice" } } },
	},
	mistress = {
		{ quest = "thirty_names", node = "vey_done", when = { stageIs = { quest = "thirty_names", stage = "hunted" }, anyFlag = { "ottilie_hunt", "ottilie_paid" } } },
		{ quest = "thirty_names", node = "arena_after_win", when = { stageIs = { quest = "thirty_names", stage = "arena" }, flag = "arena_won" } },
		{ quest = "thirty_names", node = "arena_after_throw", when = { stageIs = { quest = "thirty_names", stage = "arena" }, flag = "arena_throw" } },
	},
	champion = {
		fallback = false,
		{ quest = "thirty_names", node = "brannagh_hello", when = { stageAtLeast = { quest = "thirty_names", stage = "market" }, notFlag = "arena_won" } },
	},
	ottilie = {
		fallback = false,
		{ quest = "thirty_names", node = "ottilie_hello", when = { stageAtLeast = { quest = "thirty_names", stage = "hunted" } } },
	},
	nell = {
		{ quest = "quiet_village", node = "nell_after", when = { stageIs = { quest = "quiet_village", stage = "speak" }, anyFlag = { "flayer_killed", "talked_flayer" } } },
	},
	reeve = {
		{ quest = "quiet_village", node = "reeve_after", when = { stageAtLeast = { quest = "quiet_village", stage = "after" } } },
	},
	tolliver = {
		{ quest = "seam_not_mined", node = "tolliver_after", when = { stageAtLeast = { quest = "seam_not_mined", stage = "after" } } },
		{ quest = "seam_not_mined", node = "tolliver_report", when = { stageIs = { quest = "seam_not_mined", stage = "choice" } } },
		{ quest = "seam_not_mined", node = "tolliver_go", when = { stageAtLeast = { quest = "seam_not_mined", stage = "survey" } } },
	},
	orrin = {
		fallback = false,
		{ quest = "seam_not_mined", node = "orrin_hello", when = { stageAtLeast = { quest = "seam_not_mined", stage = "library" } } },
	},
	corvin = {
		fallback = false,
		{ quest = "fog_parts", node = "corvin_offer", when = { stageIs = { quest = "fog_parts", stage = "nightfall" } } },
	},
	ysolde = {
		fallback = false,
		{ quest = "fog_parts", node = "ysolde_hello", when = { stageIs = { quest = "fog_parts", stage = "outsider" } } },
		{ quest = "fog_parts", node = "ysolde_go", when = { stageIs = { quest = "fog_parts", stage = "courier" } } },
	},
	nim = {
		fallback = false,
		{ quest = "fog_parts", node = "nim_collect", when = { stageIs = { quest = "fog_parts", stage = "courier" } } },
		{ quest = "fog_parts", node = "nim_warned", when = { flag = "warned_courier" } },
	},
	soulful = {
		fallback = false,
		{ quest = "fog_parts", node = "soulful_hello", when = { flag = "warned_courier" } },
	},
	sorter = {
		{ quest = "fog_parts", node = "sorter_hello", when = { stageAtLeast = { quest = "fog_parts", stage = "dead_file" } } },
	},
	hesper = {
		{ quest = "fog_parts", node = "hesper_contract", when = { stageAtLeast = { quest = "fog_parts", stage = "nightfall" } } },
	},
	luprecal = {
		fallback = false,
		{ quest = "fog_parts", node = "luprecal_hello", when = { stageIs = { quest = "fog_parts", stage = "court" } } },
		{ quest = "fog_parts", node = "luprecal_public", when = {} },
	},
	ilaria = {
		{ quest = "host_drinks_last", node = "ilaria_refused", when = { flag = "refused_first_glass" } },
		{ quest = "host_drinks_last", node = "ilaria_drunk", when = { stageAtLeast = { quest = "host_drinks_last", stage = "seal" } } },
	},
	cassio = {
		fallback = false,
		{ quest = "host_drinks_last", node = "cassio_hello", when = { stageIs = { quest = "host_drinks_last", stage = "seal" } } },
	},
	teo = {
		fallback = false,
		{ quest = "host_drinks_last", node = "teo_hello", when = { stageIs = { quest = "host_drinks_last", stage = "still" } } },
	},
	saule = {
		fallback = false,
		{ quest = "host_drinks_last", node = "saule_hello", when = { stageIs = { quest = "host_drinks_last", stage = "still" }, anyFlag = { "burned_still", "new_wave_barge" } } },
	},
	livia = {
		fallback = false,
		{ quest = "host_drinks_last", node = "livia_hello", when = { stageIs = { quest = "host_drinks_last", stage = "chamber" }, anyFlag = { "opened_chamber", "left_chamber_shut" } } },
	},
	sanguinius = {
		fallback = false,
		{ quest = "host_drinks_last", node = "sanguinius_audience", when = { stageIs = { quest = "host_drinks_last", stage = "audience" } } },
	},
	holt = {
		fallback = false,
		{ quest = "eleventh_day", node = "holt_hello", when = { stageIs = { quest = "eleventh_day", stage = "report" } } },
	},
	holt_hearthholm = {
		fallback = false,
		{ quest = "eleventh_day", node = "holt_joe", when = { stageAtLeast = { quest = "eleventh_day", stage = "unmaking" } } },
	},
	venn = {
		fallback = false,
		{ quest = "eleventh_day", node = "venn_hello", when = { stageIs = { quest = "eleventh_day", stage = "component" } } },
	},
	corwen = {
		fallback = false,
		{ quest = "eleventh_day", node = "corwen_hello", when = { stageAtLeast = { quest = "eleventh_day", stage = "paladin" }, notFlag = "convoy_fought" } },
	},
}

-- Scenes: a node plays once per character when the player comes within radius of the place while `when` holds
-- (and the player is not already talking).
local scenes = {
	{ id = "astorre_deep_song", quest = "seam_not_mined", node = "deep_song", place = "astorre.deep_cellar", radius = 12,
		when = { stageAtLeast = { quest = "seam_not_mined", stage = "smith" } } },
	{ id = "kairos_fog", quest = "fog_parts", node = "fog_enter", place = "kairos.outer_ring", radius = 60,
		when = { stageIs = { quest = "fog_parts", stage = "fog" } } },
	{ id = "mansion_enter", quest = "sealed_keep", node = "mansion_enter", place = "hearthholm.mansion",
		when = { stageIs = { quest = "sealed_keep", stage = "hold_green" }, flag = "green_held" } },
	{ id = "crypt_enter", quest = "sealed_keep", node = "crypt_enter", place = "hearthholm.crypt", radius = 14,
		when = { stageIs = { quest = "sealed_keep", stage = "crypt" }, marked = "hearthholm.crypt_door" } },
	{ id = "lady_comes_out", quest = "sealed_keep", node = "lady_comes_out", place = "hearthholm.keep_gate", radius = 24,
		when = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, notMarked = "hearthholm.crypt_door", notFlag = "lady_defeated" } },
	{ id = "worn_feel", quest = "road_remembers", node = "worn_feel", place = "gilded_path.worn_stretch",
		when = { stageIs = { quest = "road_remembers", stage = "worn_stretch" } } },
	{ id = "tobin_trail", quest = "road_remembers", node = "tobin_trail", place = "orchard.wood_east_of_path", radius = 24,
		when = { stageIs = { quest = "road_remembers", stage = "letters" } } },
	{ id = "jelly_sting", quest = "quiet_village", node = "jelly_sting", place = "sedgecombe.well", radius = 10,
		when = { stageIs = { quest = "quiet_village", stage = "sting" } } },
	{ id = "tunnels_enter", quest = "quiet_village", node = "tunnels_enter", place = "sedgecombe.tunnels.deep",
		when = { stageIs = { quest = "quiet_village", stage = "tunnels" } } },
	{ id = "gates_banner", quest = "eleventh_day", node = "gates_banner", place = "lumengard.gate", radius = 24,
		when = { stageAtLeast = { quest = "host_drinks_last", stage = "convoy" } } },
	{ id = "wall_up", quest = "eleventh_day", node = "wall_up", place = "lumengard.wall.third_reservoir",
		when = { stageIs = { quest = "eleventh_day", stage = "component" } } },
	{ id = "axle_cut", quest = "eleventh_day", node = "axle_cut", place = "vessina.long_road", radius = 30,
		when = { flag = "convoy_fought", notFlag = "met_thirteenth" } },
	{ id = "angel_through_door", quest = "eleventh_day", node = "angel_through_door", place = "hearthholm.keep_gate",
		when = { stageIs = { quest = "eleventh_day", stage = "convoy" } } },
}

-- Quest fights. A foe group appears (CombatServer fighters, dressed like any NPC) when an eligible player comes
-- near its place; when the whole group has fallen, every eligible player near gets onDefeat, then `play` runs.
-- from: where the group appears instead, when the map marks that place; it then walks to `place`.
-- creature, creatureWeapon: a creature body and weapon used once the place has them; outfit and weapon until then.
-- hides: a world spawn that the eligible players stop seeing while the fight is on.
local foes = {
	{ id = "green_fallen", quest = "sealed_keep", name = "One of the fallen", place = "hearthholm.green",
		from = "hearthholm.wharf_path", count = 3,
		outfit = "corrupted", weapon = "Dagger",
		when = { stageIs = { quest = "sealed_keep", stage = "hold_green" }, notFlag = "green_held" },
		onDefeat = { { setFlag = "green_held" }, { reward = "green_held" } } },
	{ id = "lord_guardian", quest = "sealed_keep", name = "Edmund Varrow", place = "hearthholm.crypt", outfit = "lord_varrow",
		weapon = "Sword", when = { stageIs = { quest = "sealed_keep", stage = "crypt" }, flag = "scene_crypt_enter", marked = "hearthholm.crypt_door" },
		play = "lord_body" },
	{ id = "lord_pyre", quest = "sealed_keep", name = "Edmund Varrow", place = "hearthholm.graveyard", outfit = "lord_varrow",
		weapon = "Sword", when = { stageIs = { quest = "sealed_keep", stage = "crypt" }, notMarked = "hearthholm.crypt_door" },
		play = "lord_pyre" },
	{ id = "lady_isolde", quest = "sealed_keep", name = "Isolde Varrow", place = "hearthholm.keep.throne", outfit = "lady_varrow",
		weapon = "Dagger", hides = "lady",
		when = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, flag = "lady_fight", notFlag = "lady_defeated", marked = "hearthholm.crypt_door" },
		onDefeat = { { setFlag = "lady_defeated" } } },
	{ id = "lady_isolde_gate", quest = "sealed_keep", name = "Isolde Varrow", place = "hearthholm.keep_gate", outfit = "lady_varrow",
		weapon = "Dagger", hides = "lady_gate",
		when = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, flag = "lady_fight", notFlag = "lady_defeated", notMarked = "hearthholm.crypt_door" },
		onDefeat = { { setFlag = "lady_defeated" } } },
	{ id = "harl_band", quest = "road_remembers", name = "Harl", place = "gilded_path.worn_stretch", outfit = "bandit",
		weapon = "Sword", count = 1,
		when = { stageAtLeast = { quest = "road_remembers", stage = "worn_stretch" }, flag = "harl_fight", notFlag = "saw_seventh_step" },
		onDefeat = { { reward = "harl_driven_off" } }, play = "harl_flees" },
	{ id = "brannagh_bout", quest = "thirty_names", name = "Brannagh the Wall", place = "auramvale.arena", outfit = "gladiator_bout",
		race = "Orc", weapon = "Greataxe", hides = "champion",
		when = { flag = "arena_win", notFlag = "arena_won" },
		onDefeat = { { setFlag = "arena_won" }, { reward = "brannagh_beaten" } } },
	{ id = "flayer_fight", quest = "quiet_village", name = "The one who keeps the field", place = "sedgecombe.tunnels.deep",
		outfit = "mindflayer", look = { skin = 6, hideHair = true }, weapon = "Dagger", -- both until the creature is in
		creature = "FieldKeeper", creatureWeapon = "KeeperTendrils",
		when = { stageAtLeast = { quest = "quiet_village", stage = "tunnels" }, flag = "flayer_fight", notFlag = "flayer_killed" },
		onDefeat = { { setFlag = "flayer_killed" }, { reward = "flayer_killed" } } },
	{ id = "convoy_raiders", quest = "eleventh_day", name = "Raider", place = "vessina.long_road", count = 3, outfit = "raider",
		weapon = "Spear",
		when = { stageAtLeast = { quest = "eleventh_day", stage = "paladin" }, flag = "talked_corwen", notFlag = "convoy_fought" },
		onDefeat = { { setFlag = "convoy_fought" }, { reward = "convoy_held" } }, play = "corwen_glove" },
	{ id = "keep_wave", quest = "eleventh_day", name = "One of the joyful", place = "hearthholm.keep_gate", count = 3, outfit = "corrupted",
		weapon = "Dagger",
		when = { stageIs = { quest = "eleventh_day", stage = "unmaking" }, notFlag = "keep_held" },
		onDefeat = { { setFlag = "keep_held" } } },
}

-- One-time rules: checked after every change to a character's quest state; each fires once per character.
local rules = {
	{ id = "sk_hold_green", when = { stageIs = { quest = "sealed_keep", stage = "prepare" }, flags = { "saw_smith", "saw_shrinekeeper" } },
		effects = { { setStage = { quest = "sealed_keep", stage = "hold_green" } } } },
	{ id = "sk_crypt_burned", when = { flag = "crypt_burned" }, effects = { { reward = "crypt_burned" } } },
	{ id = "sk_household", when = { stageIs = { quest = "sealed_keep", stage = "household" }, flags = { "household_1", "household_2", "household_3" } },
		effects = { { setStage = { quest = "sealed_keep", stage = "throne_room" } }, { reward = "household_saved" } } },
	{ id = "rr_seven_steps_fight", when = { stageIs = { quest = "road_remembers", stage = "worn_stretch" }, flag = "harl_fight" },
		effects = { { setStage = { quest = "road_remembers", stage = "seven_steps" } } } },
	{ id = "rr_seven_steps_paid", when = { stageIs = { quest = "road_remembers", stage = "worn_stretch" }, flag = "paid_harl" },
		effects = { { setStage = { quest = "road_remembers", stage = "seven_steps" } }, { play = { quest = "road_remembers", node = "harl_flees" } } } },
	{ id = "sp_choice", when = { stageIs = { quest = "second_pour", stage = "factor" }, flag = "talked_corrado" },
		effects = { { setStage = { quest = "second_pour", stage = "choice" } } } },
	{ id = "tn_arena_throw", when = { stageAtLeast = { quest = "thirty_names", stage = "market" }, flag = "arena_throw" },
		effects = { { setStage = { quest = "thirty_names", stage = "arena" } } } },
	{ id = "tn_arena_win", when = { stageAtLeast = { quest = "thirty_names", stage = "market" }, flag = "arena_win" },
		effects = { { setStage = { quest = "thirty_names", stage = "arena" } } } },
	{ id = "qv_speak", when = { stageIs = { quest = "quiet_village", stage = "tunnels" }, flag = "scene_tunnels_enter" },
		effects = { { setStage = { quest = "quiet_village", stage = "speak" } } } },
	{ id = "hd_refused_glass", when = { flag = "refused_first_glass" }, effects = { { reward = "refused_first_glass" } } },
	{ id = "fp_exiled", when = { flag = "kairos_exiled" }, effects = { { reward = "kairos_exiled" } } },
	{ id = "ed_flame", when = { stageIs = { quest = "eleventh_day", stage = "paladin" }, flag = "talked_pell" },
		effects = { { setStage = { quest = "eleventh_day", stage = "flame" } } } },
	{ id = "ed_unmaking", when = { stageIs = { quest = "eleventh_day", stage = "convoy" }, flag = "scene_angel_through_door" },
		effects = { { setStage = { quest = "eleventh_day", stage = "unmaking" } } } },
}

-- Gates of the map (tag QuestGate, attribute GateId) that stand open for a character while the condition holds. Each
-- player's own game opens them, so one player's key opens nothing for the others.
local gates = {
	["hearthholm.crypt"] = { stageAtLeast = { quest = "sealed_keep", stage = "crypt" } }, -- "Unlock the grate."
}

return { greetings = greetings, scenes = scenes, foes = foes, rules = rules, gates = gates }
end
node("QuestFlow", F4, "Data/flow/QuestFlow.lua")
local F5 = node("kairos", F1, nil)
MODS["Data/kairos/Q_FogParts.lua"] = function(script)
--!strict
-- Purpose: questline "The fog parts" (the City of Kairos, levels 30-38): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX The City of Kairos (the ferry, the four districts, the three manners, the
-- jellyfish, the undead upper class, Thinking Machines and Hounds, beneath the spire, the rebellion); IX Luprecal;
-- X The Contract of Second Life; DM notes Kairos and Luprecal (who pays for the rebellion; outsiders are not yet watched).
-- Canon guards: Kairos never appears in person (only his sixty-four statues). Luprecal never admits anything; a player
-- who works out the truth holds "the most dangerous secret in Kairos" (flag knows_dead_file) and nobody confirms it.
-- The rebellion's leaders stay titled (the Heartless Commander, the Soulful Dead). Thane is never named in game.
-- Ties to the undeath system: signing the Contract here sets flag second_life_signed (SecondLife.lua reads it later).

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "fog_parts"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The fog parts",
	region = "kairos",
	levels = { 30, 38 },
	summary = "Every dock keeps one berth empty. A Ringbearer who ties up in it pays the ferryman one obol and wakes in "
		.. "the green twilight of Kairos, where three manners matter more than laws and every visitor is offered the "
		.. "Contract of Second Life before nightfall. In the Third Ring a Houndmaster wants an outsider's eyes, and a "
		.. "rebellion wants an outsider's hands, because outsiders are not yet watched. Whichever way the player turns, "
		.. "the report they carry ends in a dead file, and the dead files lead to the most loyal lich in the city.",

	stages = {
		{ id = "berth", title = "The empty berth", objective = "Pay the ferryman one obol.", canon = "book",
			src = "IX The City of Kairos (the ferry: one empty berth at every dock; one obol)" },
		{ id = "fog", title = "The fog parts", objective = "Go into the fog and speak with the clerk of the Outer Ring.", canon = "derived",
			src = "IX The City of Kairos (the fog parts for those the Lord wishes to receive)" },
		{ id = "nightfall", title = "Before nightfall", objective = "Hear the Contract of Second Life in the Second Ring.", canon = "book",
			src = "IX The City of Kairos (before nightfall every visitor is offered the Contract)" },
		{ id = "outsider", title = "Not yet watched", objective = "Find the Houndmaster in the Third Ring.", canon = "derived",
			src = "DM notes Kairos (the rebellion needs people from outside, because outsiders are not yet watched)" },
		{ id = "courier", title = "A sealed vial", objective = "Carry the vial to the prosthetic atelier and see who collects it.", canon = "new" },
		{ id = "dead_file", title = "The dead files", objective = "Ask the archive what became of your report.", canon = "derived",
			src = "DM notes Luprecal (twice he has stopped a purge by sending the intelligence to a dead file)" },
		{ id = "court", title = "The court of heads", objective = "Attend Luprecal at the edge of the high court.", canon = "derived",
			src = "IX Luprecal" },
		{ id = "after", title = "One obol home", objective = "Take the ferry when you are ready.", canon = "derived",
			src = "IX The City of Kairos (the ferry)" },
	},

	npcs = {
		{ id = "ferryman", name = "The ferryman", role = "Does not announce his arrivals", people = "Unknown",
			place = "auramvale.river_wharves", greeting = "ferryman_berth", canon = "book", src = "IX The City of Kairos (the ferry)",
			notes = "Never spawned as a rig: he speaks through the empty berth object. Says almost nothing." },
		{ id = "hesper", name = "Hesper Valk", role = "Clerk of welcome, Outer Ring", people = "Human", place = "kairos.outer_ring",
			greeting = "hesper_welcome", canon = "new", src = "IX The City of Kairos (the Outer Ring: the living commune)",
			notes = "Living, came willingly for the medicine. Warm, exact. Recites the manners like a prayer she likes." },
		{ id = "corvin", name = "Notary Corvin Ashe", role = "Contracts of the Second Ring", people = "Human", place = "kairos.second_ring",
			greeting = "corvin_offer", canon = "new", src = "X The Contract of Second Life; IX The City of Kairos (the Second Ring)",
			notes = "Undead (continued) for ninety years. Never hurries. Treats a refusal as a postponement." },
		{ id = "ysolde", name = "Houndmaster Ysolde Marr", role = "Handler of a tracking Hound", people = "Human", place = "kairos.third_ring",
			greeting = "ysolde_hello", canon = "new", src = "IX The City of Kairos (Hounds and Houndmasters)",
			notes = "Living. Her Hound extends her judgement and never overrides it; she speaks to it like a colleague." },
		{ id = "nim", name = "Nim Calloway", role = "Apprentice at a prosthetic atelier", people = "Human", place = "kairos.atelier",
			greeting = "nim_collect", canon = "new", src = "IX The City of Kairos (prosthetic ateliers in the Third Ring); the rebellion",
			notes = "Living, from the Outer Ring. Carries for the rebellion. Frightened and stubborn." },
		{ id = "soulful", name = "The Soulful Dead", role = "Keeps everything his brother lost", people = "Human", place = "kairos.mortuary",
			greeting = "soulful_hello", canon = "book", src = "IX The City of Kairos (the rebellion)",
			notes = "Undead, and more alive than anyone in the city. Never named. Never says who pays." },
		{ id = "sorter", name = "A Thinking Machine", role = "Sorts the dead files", people = "Unknown", place = "kairos.archive",
			greeting = "sorter_hello", canon = "derived", src = "IX The City of Kairos (Thinking Machines: some sort a library for a century)",
			notes = "Grafted flesh, exactly as much will as its task needs. Answers what is asked, literally." },
		{ id = "luprecal", name = "Luprecal", role = "First student of his Lordship", people = "Unknown", place = "kairos.high_court",
			greeting = "luprecal_hello", canon = "book", src = "IX Luprecal",
			notes = "The most loyal lich to anyone who watches. Fawning in public, patient beyond measure. Never admits. "
				.. "Viatic rule: do not approach, warn or threaten him." },
	},

	dialogue = {
		-- The berth (a quest object at a dock) ----------------------------------------------------------------------
		ferryman_berth = {
			speaker = "ferryman",
			text = "A long boat lies in the berth nobody uses, with a cloaked figure at the stern. A hand comes out, palm up. "
				.. "It wants one obol, the common coin of the road. Nothing else is said.",
			replies = {
				{ text = "Put an obol in the hand.", tag = "costs an obol", go = "ferryman_paid",
					effects = { { reward = "kairos_ferry" }, { setFlag = "kairos_ferry_paid" }, { setStage = { quest = Q, stage = "fog" } } } },
				{ text = "Step back onto the dock.", },
			},
			canon = "book", src = "IX The City of Kairos (the ferry; the ferryman charges one obol)",
		},
		ferryman_paid = {
			speaker = "self",
			text = "The boat goes down instead of out. Tunnels pass overhead that are on no chart, lit by drifting jellyfish. "
				.. "When it rises again, the air is green and the fog is already parting.",
			canon = "derived", src = "IX The City of Kairos (underwater tunnels on no chart; the jellyfish light; green twilight)",
		},

		-- The Outer Ring -------------------------------------------------------------------------------------------------
		fog_enter = {
			speaker = "self",
			text = "A ring of fog lit from inside by green fire that gives no warmth. It parts for you, politely, the way a "
				.. "servant steps aside. Behind it the streets are clean and the twilight never changes.",
			canon = "book", src = "IX The City of Kairos (fog ring lit by green fell-fire that gives no warmth; permanent green twilight)",
		},
		hesper_welcome = {
			speaker = "hesper",
			effects = { { openDocument = "manners" } },
			text = "You've come a long way. The fog parts for those the Lord wishes to receive, and it has parted for you. "
				.. "Welcome. Three manners, guest, and they matter more than our laws.",
			replies = {
				{ text = "Tell me the manners.", go = "hesper_manners" },
				{ text = "Who is the Lord?", go = "hesper_lord" },
			},
			canon = "book", src = "IX The City of Kairos (the welcome; the manners enforced more strictly than the laws)",
		},
		hesper_lord = {
			speaker = "hesper",
			text = "His Lordship. Look up: the spire is visible from every district, and so are his statues. Sixty-four of "
				.. "them. You'll learn to say his name warmly. Everyone does.",
			next = "hesper_manners",
			canon = "book", src = "IX The City of Kairos (the obsidian spire; sixty-four identities; manner three)",
		},
		hesper_manners = {
			speaker = "hesper",
			text = "Do not remark on the lineage of any citizen of rank. Do not study the jellyfish. Do not speak of his "
				.. "Lordship with indifference. Guests without manners leave by the fog that brought them.",
			replies = {
				{ text = "Why not study the jellyfish?", go = "hesper_jelly" },
				{ text = "I'll keep them.", go = "hesper_contract", effects = { { setStage = { quest = Q, stage = "nightfall" } } } },
			},
			canon = "book", src = "IX The City of Kairos (the three manners)",
		},
		hesper_jelly = {
			speaker = "hesper",
			text = "They were the first creatures to reach immortality, and his Lordship reveres them. As for why no one may "
				.. "study them: no reason has ever been given in public. I wouldn't ask twice.",
			replies = {
				{ text = "Then I won't.", go = "hesper_manners" },
				{ text = "I'd like a closer look at one all the same.", tag = "breaks a manner", go = "walked_out" },
			},
			canon = "book", src = "IX The City of Kairos (the jellyfish; the decree has no public reason)",
		},
		hesper_contract = {
			speaker = "hesper",
			text = "Then before nightfall, a notary of the Second Ring will offer you the Contract. Every visitor hears it. "
				.. "It isn't rude to refuse. It's only rude not to listen.",
			canon = "book", src = "IX The City of Kairos (before nightfall every visitor is offered the Contract of Second Life)",
		},

		-- The Second Ring: the Contract -----------------------------------------------------------------------------
		corvin_offer = {
			speaker = "corvin",
			effects = { { openDocument = "contract_summary" } },
			text = "The Contract of Second Life. If you die finally, you wake here instead, in this ring, continued. Your "
				.. "term is set by what you are; your citizenship comes after. Read it. I've time.",
			replies = {
				{ text = "I'll sign.", tag = "Contract of Second Life", go = "corvin_signed",
					effects = { { setFlag = "second_life_signed" } } },
				{ text = "What does it cost?", go = "corvin_cost" },
				{ text = "Not tonight.", go = "corvin_later" },
			},
			canon = "derived", src = "X The Contract of Second Life; IX The City of Kairos (the Second Ring); lore SecondLife.lua (default terms)",
		},
		corvin_cost = {
			speaker = "corvin",
			text = "Less than it costs the rich, who pay for extensions with money that outlives them. The oldest of us were "
				.. "continued before the Wall was lit. You didn't hear that from me.",
			next = "corvin_offer",
			canon = "book", src = "IX The City of Kairos (the undead upper class: saying it in public is punished by exile)",
		},
		corvin_signed = {
			speaker = "corvin",
			text = "Signed and witnessed. Go and live, guest. You're expected in the Third Ring; a Houndmaster asked for an "
				.. "outsider, and you're the only one we have this week.",
			effects = { { setStage = { quest = Q, stage = "outsider" } } },
			canon = "new",
		},
		corvin_later = {
			speaker = "corvin",
			text = "Postponed, then. Nobody refuses; they postpone. You're expected in the Third Ring. A Houndmaster asked "
				.. "for an outsider, and you're the only one we have this week.",
			effects = { { setFlag = "second_life_postponed" }, { setStage = { quest = Q, stage = "outsider" } } },
			canon = "new",
		},

		-- The Third Ring: the Hound and the vial ----------------------------------------------------------------------
		ysolde_hello = {
			speaker = "ysolde",
			text = "You're the outsider. Good: nobody watches you yet. Something leaves the atelier on Wire Street every "
				.. "week and my Hound loses it at the door. Carry this vial there and see who takes it.",
			replies = {
				{ text = "Why can't your Hound follow it?", go = "ysolde_hound" },
				{ text = "I'll carry it.", tag = "takes a sealed vial", go = "ysolde_go",
					effects = { { setStage = { quest = Q, stage = "courier" } } } },
			},
			canon = "new", src = "IX The City of Kairos (Hounds are built towards one mastery; outsiders not yet watched)",
		},
		ysolde_hound = {
			speaker = "ysolde",
			text = "She tracks, and she's the best in the ring. But a Hound extends my judgement; she never overrides it. "
				.. "If she loses a trail, someone taught it to be lost. That's what worries me.",
			next = "ysolde_hello",
			canon = "derived", src = "IX The City of Kairos (each Hound extends its Houndmaster's judgement and never overrides it)",
		},
		ysolde_go = {
			speaker = "ysolde",
			text = "Come back and tell me a face. Only a face; I'll do the rest. And guest: in this ring we don't ask what "
				.. "the clinics are for.",
			canon = "new",
		},
		nim_collect = {
			speaker = "nim",
			text = "That's mine. Please. It's for a man in the Second Ring who isn't supposed to need medicine, and does. "
				.. "If the Houndmaster sent you, then you've already seen my face. What will you tell her?",
			replies = {
				{ text = "Nothing. Take it and go.", go = "nim_warned", effects = { { setFlag = "warned_courier" }, { setStage = { quest = Q, stage = "dead_file" } } } },
				{ text = "Your face. It's my job.", go = "nim_reported", effects = { { setFlag = "reported_courier" }, { setStage = { quest = Q, stage = "dead_file" } } } },
				{ text = "Who is the man?", go = "nim_who" },
			},
			canon = "new", src = "IX The City of Kairos (the rebellion builds; the Soulful Dead)",
		},
		nim_who = {
			speaker = "nim",
			text = "Someone who kept everything his brother lost. That's all I'll say to a stranger with a Hound behind them.",
			next = "nim_collect",
			canon = "derived", src = "IX The City of Kairos (the Soulful Dead kept everything his brother lost)",
		},
		nim_warned = {
			speaker = "nim",
			text = "Then come to the mortuary architect's on Lamp Row, after. Someone wants to thank you. Don't bring the "
				.. "Houndmaster's question with you.",
			canon = "new",
		},
		nim_reported = {
			speaker = "self",
			text = "You give Ysolde the face. She writes it down, thanks you, and files the page. Two days later the purge she "
				.. "promised has not happened, and nobody in the ring will say why.",
			canon = "derived", src = "DM notes Luprecal (twice he stopped a purge of a rebel cell by sending the intelligence to a dead file)",
		},
		soulful_hello = {
			speaker = "soulful",
			text = "You let Nim go. Thank you. My brother would have asked what you want for it; he can't help asking. I'll "
				.. "only say that someone inside this city warns us, and we have never learned who.",
			replies = {
				{ text = "How do the warnings come?", go = "soulful_how" },
				{ text = "I'll keep your secret.", effects = { { setFlag = "met_soulful" } } },
			},
			canon = "derived", src = "IX The City of Kairos (the rebellion; the brothers); DM notes Kairos (someone inside pays)",
		},
		soulful_how = {
			speaker = "soulful",
			text = "A file goes missing, a purge goes quiet, two people meet who never should have. The archive calls those "
				.. "pages dead. Ask it, if you like. It only answers what it is asked.",
			effects = { { setFlag = "met_soulful" } },
			canon = "derived", src = "DM notes Luprecal (information, arranged meetings, intelligence sent to a dead file)",
		},

		-- The archive -------------------------------------------------------------------------------------------------
		sorter_hello = {
			speaker = "sorter",
			text = "Files: living, continued, dead. Which file is asked for.",
			replies = {
				{ text = "The Houndmaster's report on Wire Street.", go = "sorter_dead", when = { flag = "reported_courier" } },
				{ text = "The pages that go quiet.", go = "sorter_dead", when = { flag = "met_soulful" } },
				{ text = "Nothing. Thank you.", },
			},
			canon = "derived", src = "IX The City of Kairos (Thinking Machines: exactly as much will as the task needs)",
		},
		sorter_dead = {
			speaker = "sorter",
			text = "Dead file. Transferred by order of an office of the high court. Seal: a lich's seal. The office is "
				.. "asked for. The office is the First Student's. No further question is asked.",
			effects = { { setFlag = "knows_dead_file" }, { setStage = { quest = Q, stage = "court" } } },
			canon = "derived", src = "DM notes Luprecal (the dead files are his doing)",
		},

		-- The high court ----------------------------------------------------------------------------------------------
		luprecal_hello = {
			speaker = "luprecal",
			text = "A Ringbearer, in our city, with manners. How rare, and how welcome. His Lordship's hospitality is the "
				.. "finest on Aster Eve; I have had a very long time to be certain of it.",
			replies = {
				{ text = "You were his first student.", go = "luprecal_student" },
				{ text = "The dead files carry your seal.", go = "luprecal_files", when = { flag = "knows_dead_file" } },
				{ text = "Thank you for the welcome.", go = "luprecal_farewell" },
			},
			canon = "derived", src = "IX Luprecal (the most outwardly loyal, most fawning lich in the network)",
		},
		luprecal_public = {
			speaker = "luprecal",
			text = "Welcome, welcome. Have you seen the statues? Sixty-four, and every one a likeness. His Lordship is "
				.. "generous with his faces. Enjoy the city, Ringbearer.",
			canon = "derived", src = "IX Luprecal (fawning in public); IX The City of Kairos (sixty-four statues)",
		},
		luprecal_student = {
			speaker = "luprecal",
			text = "His first, and I like to think his most grateful. He opened a door to a cold child once. Some people "
				.. "spend their whole lives deciding what that was worth. I have decided.",
			next = "luprecal_hello",
			canon = "derived", src = "IX Luprecal (a foundling on the spire's doorstep; kept for a likeness)",
		},
		luprecal_files = {
			speaker = "luprecal",
			text = "Do they? Then the office is careless, and I'll speak to it. A failed thing has still happened, you "
				.. "know. Its happening changes what a city is. Good evening, Ringbearer.",
			effects = { { setFlag = "luprecal_knows_you_know" } },
			next = "luprecal_farewell",
			canon = "derived", src = "DM notes Luprecal (a rebellion that fails has still happened, and its happening changes what the city is)",
			-- Canon guard: he admits nothing. The line is his reasoning, never a confession.
		},
		luprecal_farewell = {
			speaker = "luprecal",
			text = "Go gently. The fog will part for you again; it remembers manners. And it remembers the other thing too.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { reward = "fog_parts_complete" } },
			canon = "new",
		},

		-- Exile: a broken manner (the jellyfish question) --------------------------------------------------------------
		walked_out = {
			speaker = "self",
			text = "Two of the watch, both dead, take your elbows without unkindness and walk you back into the fog. When it "
				.. "thins, you are on a dock you don't recognise, beside one empty berth.",
			effects = { { setFlag = "kairos_exiled" } },
			canon = "book", src = "IX The City of Kairos (guests without manners leave by the fog; the watch is entirely undead)",
		},
	},

	documents = {
		manners = {
			id = "manners",
			head = "A card pressed into a guest's hand at the edge of the fog",
			body = {
				"His Lordship welcomes you. The city keeps three manners:",
				"1. Do not remark on the lineage of any citizen of rank.",
				"2. Do not study the jellyfish.",
				"3. Do not speak of his Lordship with indifference.",
			},
			foot = "Guests without manners are encouraged to leave by the same fog that brought them.",
			canon = "book", src = "IX The City of Kairos (the manners)",
		},
		contract_summary = {
			id = "contract_summary",
			head = "The Contract of Second Life, as a notary reads it aloud",
			body = {
				"On the final death of the undersigned, the Contract acts: the undersigned wakes in the Second Ring of the "
					.. "City of Kairos, continued.",
				"The term of continuance is set by the nature of the undersigned. Citizenship follows the term.",
				"Extensions may be purchased.",
			},
			foot = "Witnessed under the spire.",
			canon = "derived", src = "X The Contract of Second Life; lore SecondLife.lua (default terms, owner-approved Dec 15)",
		},
	},
}

return quest
end
node("Q_FogParts", F5, "Data/kairos/Q_FogParts.lua")
local F6 = node("orchard", F1, nil)
MODS["Data/orchard/Q_EleventhDay.lua"] = function(script)
--!strict
-- Purpose: questline "The eleventh day" (Lumengard, the Wall, and back to Hearthholm, levels 12-18): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Lumengard; X The Inquisition; VI Angels of Amaria (the protocol);
-- VI The Cults of Amaria (the Thirteenth); DM notes Lumengard, Inquisition, Cults, Hearthholm.
-- Ends the long road south. Canon guards: the founding inscription is never read out (open canon); Joe's past is only
-- hinted; the Inquisition's standing order for its fallen is never stated.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "eleventh_day"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The eleventh day",
	region = "south.lumengard",
	levels = { 12, 18 },
	summary = "The player reaches Lumengard with word of the Hearthholm Angel. The Inquisition's protocol needs three "
		.. "Senior Inquisitors, a priest of Asthopholes, a reservoir component from the Wall's reserve stores and four to "
		.. "nine hours. Signing out the component takes the player onto the Wall, where a paladin on his eleventh day "
		.. "asks whether they feel it too. The convoy back north through Vessina is struck by a member of the Thirteenth "
		.. "who fought beside them the day before, and the unmaking itself is a long night of holding the keep at Hearthholm.",
	next = {},

	stages = {
		{ id = "gates", title = "Under the banner", objective = "Enter Lumengard.", canon = "book", src = "IX Lumengard" },
		{ id = "report", title = "Twelve", objective = "Report the Angel to the Inquisition.", canon = "book", src = "VI Angels of Amaria (the protocol)" },
		{ id = "component", title = "The reserve stores", objective = "Sign out a reservoir component on the Wall.", canon = "book",
			src = "VI Angels of Amaria (a reservoir component from the Wall's reserve stores)" },
		{ id = "paladin", title = "The eleventh day", objective = "Speak to the paladin at the third reservoir.", canon = "book",
			src = "DM notes Lumengard (a paladin on his eleventh day feels welcomed)" },
		{ id = "flame", title = "The First Flame", objective = "Optional: help the priest of Agni.", canon = "book",
			src = "DM notes Lumengard (the young priest of Agni)" },
		{ id = "convoy", title = "North again", objective = "Escort the convoy to Hearthholm.", canon = "derived",
			src = "IX Lumengard (supplies go the long way through Vessina)" },
		{ id = "unmaking", title = "Four to nine hours", objective = "Hold the keep while the Angel is unmade.", canon = "book",
			src = "VI Angels of Amaria (the Inquisition's protocol)" },
		{ id = "after", title = "Sleeping badly", objective = "Speak to Joe on the green.", canon = "book",
			src = "VI Angels of Amaria (everyone present sleeps badly for a month)" },
	},

	npcs = {
		{ id = "holt", name = "Senior Inquisitor Maren Holt", role = "Senior Inquisitor", people = "Human",
			place = "lumengard.inquisition_hall", greeting = "holt_hello", canon = "new", src = "X The Inquisition (ranks)",
			notes = "Thirty years holding everything down. Cold precision. Has begun, very slightly, to crack (DM hook); "
				.. "only a player close enough sees it. Knew Joe at the Wall; neither says how." },
		{ id = "venn", name = "Aldo Venn", role = "Paladin of the Wall, day eleven", people = "Human", place = "lumengard.wall.third_reservoir",
			greeting = "venn_hello", canon = "new", src = "DM notes Lumengard (a paladin on his eleventh day feels welcomed)",
			notes = "Cased in moving gold light. Good man, deeply suppressed, exactly what the Inquisition recruits." },
		{ id = "pell", name = "Sister Pell", role = "Priest of Agni at the First Flame", people = "Human",
			place = "lumengard.first_flame", greeting = "pell_hello", canon = "new",
			src = "DM notes Lumengard (the First Flame takes a soul for an avatar of fire; a young priest studies the rite with nobody left to guide her)" },
		{ id = "corwen", name = "Corwen", role = "Hired blade on the convoy", people = "Human", place = "vessina.long_road",
			greeting = "corwen_hello", canon = "new",
			src = "DM notes Cults of Amaria (a member of the Thirteenth fights beside the players with a corrupted arm grafted at the shoulder, then sabotages a Wall supply route)",
			notes = "Thirteenth. Wears a long glove over the grafted arm. Means it when he says he wants the Wall to hold." },
		{ id = "cleric", name = "Prior Anselm", role = "Priest of Asthopholes", people = "Human", place = "lumengard.convoy",
			greeting = "anselm_hello", canon = "new", src = "VI Angels of Amaria (one priest of Asthopholes)" },
	},

	dialogue = {
		gates_banner = {
			speaker = "self",
			text = "Over the gates hangs the banner of Asthopholes. Under its hem, where the wind lifts it, you glimpse "
				.. "letters cut in an old script nobody here reads aloud.",
			effects = { { setStage = { quest = Q, stage = "report" } } },
			canon = "book", src = "IX Lumengard (the inscription is still on the gates, but a banner hangs over it)",
		},
		holt_hello = {
			speaker = "holt",
			text = "Hearthholm. Of course. A ringed messenger, three weeks late by the long road. How many were in the keep?",
			replies = {
				{ text = "More than twelve. We got the rest out.", go = "holt_twelve" },
				{ text = "Why didn't you come sooner?", go = "holt_sooner" },
			},
			canon = "derived", src = "X The Inquisition; DM notes Hearthholm",
		},
		holt_sooner = {
			speaker = "holt",
			text = "Because we watch for twelve, and Hearthholm is half a day's ride we no longer have. Ask the bridge. Ask the "
				.. "vampires who weigh our crates. Then ask me again.",
			next = "holt_hello",
			canon = "derived", src = "X The Inquisition (the daily war); IX Lumengard",
		},
		holt_twelve = {
			speaker = "holt",
			effects = { { openDocument = "protocol" } },
			text = "Then it stopped growing. Good. It still has to be unmade. Three Seniors, a priest, a component from "
				.. "the reserve stores, and between four and nine hours. You'll fetch the component.",
			replies = {
				{ text = "Where are the stores?", go = "holt_stores" },
			},
			canon = "book", src = "VI Angels of Amaria (the Inquisition's protocol)",
		},
		holt_stores = {
			speaker = "holt",
			text = "On the Wall. Show this chit at the third reservoir. And Ringbearer: you'll be written down after this. "
				.. "Everyone the ring marks is.",
			effects = { { giveItem = "reserve_store_chit" }, { setStage = { quest = Q, stage = "component" } } },
			canon = "derived", src = "X Ringbearers (the ring marks its bearer to the Inquisition)",
		},

		wall_up = {
			speaker = "self",
			text = "Seven clerics kneel at a reservoir the size of a cistern, praying into it in shifts. The bed one of them "
				.. "just left is still warm. Past the parapet, the Valley is very quiet.",
			canon = "book", src = "IX Lumengard (the Wall of Light; clerics pray in teams of seven, four hours to a shift)",
		},
		venn_hello = {
			speaker = "venn",
			text = "Chit? Third rack. Take it. ...Ringbearer. Wait. Day eleven, last day. Do you feel that? Out there. "
				.. "Like someone you love just opened a door.",
			replies = {
				{ text = "I feel it. Get off the line, now.", go = "venn_off" },
				{ text = "I feel nothing. You need rest.", go = "venn_rest" },
				{ text = "I'll tell your commander.", go = "venn_report", effects = { { setFlag = "reported_venn" } } },
			},
			canon = "book", src = "DM notes Lumengard (asks a player character whether they feel it too); X The Inquisition (the rotation)",
		},
		venn_off = {
			speaker = "venn",
			text = "Twenty-eight days. Twenty-eight days and I'll be myself again. That's what the schedule's for. "
				.. "Seraphion worked it out. It works. Doesn't it?",
			effects = { { giveItem = "reservoir_component" }, { setFlag = "venn_kept_confidence" }, { setStage = { quest = Q, stage = "paladin" } } },
			canon = "derived", src = "X The Inquisition (eleven days on, twenty-eight off; unchanged in ninety years)",
		},
		venn_rest = {
			speaker = "venn",
			text = "Yes. Rest. That's all it is. Forget I said anything. Please.",
			effects = { { giveItem = "reservoir_component" }, { setFlag = "venn_kept_confidence" }, { setStage = { quest = Q, stage = "paladin" } } },
			canon = "new",
		},
		venn_report = {
			speaker = "venn",
			text = "...Right. That's right. That's what I'd do. I'd do it to anyone. Go on.",
			effects = { { giveItem = "reservoir_component" }, { setStage = { quest = Q, stage = "paladin" } } },
			-- Server: Venn is pulled from the line. What happens to him is the Inquisition's unwritten order; never shown.
			canon = "derived", src = "X The Inquisition (the standing order for its fallen is written down nowhere)",
		},

		pell_hello = {
			speaker = "pell",
			text = "The First Flame takes a soul for an avatar of fire. The last priest who knew the rite died at Midwinter, "
				.. "and his notes stop halfway. I'm not supposed to tell outsiders that.",
			replies = {
				{ text = "Where would the rest of the rite be?", go = "pell_where" },
				{ text = "Should anyone be doing this alone?", go = "pell_alone" },
			},
			canon = "book", src = "DM notes Lumengard (the First Flame; the young priest of Agni)",
		},
		pell_where = {
			speaker = "pell",
			text = "In the old library, probably. The sealed one. His library. We don't say his name.",
			effects = { { setFlag = "pell_sealed_library" } },
			canon = "book", src = "IX Lumengard (his library is sealed; the city no longer says his name)",
		},
		pell_alone = {
			speaker = "pell",
			text = "No. But the Flame's still lit, and somebody has to know how to keep it when it asks. "
				.. "It hasn't asked yet. I pray it waits till I'm ready.",
			next = "pell_hello",
			canon = "new",
		},

		corwen_hello = {
			speaker = "corwen",
			text = "Corwen. Hired blade for the convoy. You're the one who brought them out of Hearthholm? Good work. "
				.. "Cult raiders in the hills tonight. Stay by me.",
			canon = "derived", src = "DM notes Cults of Amaria (fights beside the players against another cult)",
		},
		corwen_glove = {
			speaker = "self",
			text = "In the fight his glove tears. Under it the arm is not his: smooth, pale, faintly warm, grafted at the "
				.. "shoulder with neat stitches. He sees you see it.",
			replies = {
				{ text = "What are you?", go = "corwen_what" },
			},
			canon = "book", src = "DM notes Cults of Amaria (a corrupted arm grafted at the shoulder)",
		},
		corwen_what = {
			speaker = "corwen",
			text = "Someone who wants the Wall to hold, same as you. Just not their way. Sleep well tonight, Ringbearer. "
				.. "Check the axles in the morning.",
			canon = "derived", src = "DM notes Cults of Amaria (the Thirteenth; Seraphion still wants the Wall to hold)",
		},
		axle_cut = {
			speaker = "self",
			text = "Dawn. Two wagons' axles are sawn half through, and Corwen is gone. The component crate is untouched. "
				.. "Beside it someone has chalked a thirteenth notch.",
			effects = { { setFlag = "met_thirteenth" }, { setStage = { quest = Q, stage = "convoy" } } },
			canon = "derived", src = "DM notes Cults of Amaria (next session, the same agent sabotages a Wall supply route)",
		},

		anselm_hello = {
			speaker = "cleric",
			text = "Four hours if it is young and willing. Nine if it remembers it was ever people. Hold the doors. "
				.. "Whatever it says through them, do not answer.",
			canon = "derived", src = "VI Angels of Amaria (four to nine hours; it wants to share)",
		},
		angel_through_door = {
			speaker = "self",
			text = "Through the throne room doors, many voices at once, weeping with joy, calling you by a name you had "
				.. "on the Gardens. Nobody here could know that name.",
			variants = {
				{ when = { notMarked = "hearthholm.crypt_door" }, text = "Through the gate of the keep, many voices at once, weeping with joy, "
					.. "calling you by a name you had on the Gardens. Nobody here could know that name." },
			},
			canon = "derived", src = "VI Angels of Amaria (weeping with joy from hundreds of mouths; among the most compelling things)",
		},
		holt_joe = {
			speaker = "holt",
			text = "Tavern-keeper.",
			next = "joe_holt",
			canon = "new",
		},
		joe_holt = {
			speaker = "joe",
			text = "Maren. You've gone grey.",
			canon = "new",
			-- OPEN CANON: neither says more. Never explain how they know each other.
		},
		joe_after_unmaking = {
			speaker = "joe",
			text = "It's done. You'll sleep badly for a month; we all will. They say that at the Wall. Sit. The cup's paid for. "
				.. "It's always going to be paid for, for you.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { setFlag = "restless_month" }, { reward = "eleventh_day_complete" } },
			canon = "derived", src = "VI Angels of Amaria (everyone present sleeps badly for a month); IX Hearthholm",
		},
	},

	documents = {
		protocol = {
			id = "protocol",
			head = "A field card from the Inquisition's protocol, issued to escorts",
			body = {
				"Do not engage the Angel. Engage what surrounds it. Required: three Senior Inquisitors; one priest of Asthopholes; "
					.. "one reservoir component, reserve stores; four to nine hours.",
				"The Inquisition does not watch for thousands. It watches for twelve.",
				"Confirm the burn.",
			},
			canon = "book", src = "VI Angels of Amaria (the Inquisition's protocol; the standing instruction); X The Inquisition",
		},
	},
}

return quest
end
node("Q_EleventhDay", F6, "Data/orchard/Q_EleventhDay.lua")
MODS["Data/orchard/Q_HostDrinksLast.lua"] = function(script)
--!strict
-- Purpose: questline "The host drinks last" (Vessina Sangrata and the River of Wine, levels 8-14): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Vessina Sangrata (the ten houses, blood and wine, three customs, the three
-- pillars); IX Sanguinius of House Sangiovessa; VII The Orchard (the River of Wine); DM notes Vessina and Sanguinius.
-- Part of the long road south: the player carries word of the Hearthholm Angel toward the Wall.
-- Canon guard: inside Sangrata his true name goes unsaid (IX Sanguinius), so no text a player reads in Vessina uses it.
-- Canon guard: Noctyr's survival is a DM truth. The game shows Sanguinius receiving a letter; it never says from whom.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "host_drinks_last"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The host drinks last",
	region = "orchard.vessina_sangrata",
	levels = { 8, 14 },
	summary = "Since the pass at Hearthholm fell, the coast's only road to the Wall goes through Vessina Sangrata, and the "
		.. "houses weigh every crate that leaves it. The player needs a house's seal to send word of the Hearthholm Angel south on the "
		.. "next Inquisition convoy. House Aglionero offers it for burning a new wave still; the new wave offers a "
		.. "faster way for protecting it; an Inquisition agent wants House Nebbiarno's barred research on the side. "
		.. "Whatever the player chooses, the seal is finally pressed by Sanguinius himself, who is handed a letter "
		.. "while they stand there and goes very still.",
	next = { "eleventh_day" },

	stages = {
		{ id = "gates", title = "The first glass", objective = "Enter Vessina Sangrata.", canon = "book", src = "IX Vessina Sangrata (the hospitality tradition)" },
		{ id = "seal", title = "Weighed by the crate", objective = "Find a house that will seal your message for the convoy.", canon = "derived",
			src = "IX Vessina Sangrata (the road: every convoy for the Wall negotiates with Sangrata)" },
		{ id = "still", title = "Outside the walls", objective = "Decide what becomes of the new wave's still.", canon = "book",
			src = "DM notes Vessina (a player can be hired by either side, or both)" },
		{ id = "chamber", title = "The restricted chamber", objective = "Optional: learn what House Nebbiarno keeps.", canon = "book",
			src = "DM notes Vessina (the Inquisition would pay anyone who got it)" },
		{ id = "audience", title = "He who has time", objective = "Attend House Sangiovessa.", canon = "derived", src = "IX Sanguinius" },
		{ id = "convoy", title = "South with the convoy", objective = "Join the Inquisition convoy for Lumengard.", canon = "derived",
			src = "IX Lumengard (every convoy goes the long way, west through Vessina Sangrata)" },
	},

	npcs = {
		{ id = "ilaria", name = "Ilaria Corsi", role = "Pours at the Wine Gate", people = "Human", place = "vessina.wine_gate",
			greeting = "ilaria_gate", canon = "new", src = "IX Vessina Sangrata (greeting card at the gates; humans who serve the houses)",
			notes = "Her family has given blood to House Montefalcor since the house came to the river. Proud of it." },
		{ id = "cassio", name = "Cassio of Aglionero", role = "Speaks for House Aglionero on the road", people = "Vampire",
			place = "vessina.aglionero_court", greeting = "cassio_hello", canon = "new",
			src = "IX Vessina Sangrata (House Aglionero: arrogant, dominant, openly for vampire supremacy)",
			notes = "Motto on his signet: Strength in Blood, Power in Dominion." },
		{ id = "teo", name = "Teo Marrane", role = "Runs a still for the new wave", people = "Vampire", place = "vessina.outside_walls.still",
			greeting = "teo_hello", canon = "new", src = "IX Vessina Sangrata (the new wave)",
			notes = "Young by vampire standards (eighty). Thinks the houses are a museum with teeth." },
		{ id = "livia", name = "Madonna Livia of Baroleris", role = "Broker between the houses", people = "Vampire",
			place = "vessina.baroleris_salon", greeting = "livia_hello", canon = "new",
			src = "IX Vessina Sangrata (House Baroleris: mediators; their wine famously balanced)" },
		{ id = "saule", name = "Henrik Saule", role = "A wine buyer from Lumengard, he says", people = "Human",
			place = "vessina.river_inn", greeting = "saule_hello", canon = "new",
			src = "X The Inquisition; DM notes Vessina (the Inquisition has failed to get Nebbiarno's research)",
			notes = "An Inquisition agent. Polite, tired, holds himself very still. Never says 'Inquisition' first." },
		{ id = "sanguinius", name = "The Patriarch of House Sangiovessa", role = "The last word", people = "Vampire",
			place = "vessina.sangiovessa_house", greeting = "sanguinius_audience", canon = "book", src = "IX Sanguinius",
			notes = "Measured, long-sighted. Cares whether he is right, not who gets credit. Speaks rarely and briefly. "
				.. "His true name is never said inside Sangrata. Knows Noctyr lives; never says so." },
	},

	dialogue = {
		ilaria_gate = {
			speaker = "ilaria",
			effects = { { openDocument = "greeting_card" } },
			text = "Welcome to Vessina Sangrata. Your glass. The first sip belongs to the city; the second belongs to you. "
				.. "The host drinks last. Drink.",
			replies = {
				{ text = "Drink the glass.", go = "ilaria_drunk", effects = { { setStage = { quest = Q, stage = "seal" } } } },
				{ text = "Why does the host drink last?", go = "ilaria_why" },
				{ text = "No, thank you.", go = "ilaria_refused", effects = { { setFlag = "refused_first_glass" } } },
			},
			canon = "book", src = "IX Vessina Sangrata (from the Sangratan hospitality tradition)",
		},
		ilaria_why = {
			speaker = "ilaria",
			text = "So the wine of welcome is tested against the host's own integrity before it reaches you. It's older than "
				.. "the houses. Older than the rebellion.",
			next = "ilaria_gate",
			canon = "book", src = "IX Vessina Sangrata (the hospitality tradition)",
		},
		ilaria_refused = {
			speaker = "ilaria",
			text = "Oh. Oh, no. You have insulted the city, and the city will remember. Go in, then. Nobody will pour for you.",
			effects = { { setStage = { quest = Q, stage = "seal" } } },
			canon = "book", src = "DM notes Vessina (a guest who refuses the first glass has insulted the city)",
		},
		ilaria_drunk = {
			speaker = "ilaria",
			text = "There. Now you're a guest. Bound for the Wall? Then you'll need a house's seal, and every house "
				.. "will want something for it. Try Aglionero. They're quickest, and they never let you forget it.",
			canon = "derived", src = "IX Vessina Sangrata (the road)",
		},

		cassio_hello = {
			speaker = "cassio",
			text = "A Ringbearer with a message for the Wall. How urgent. Our seal moves a crate past every scale on the "
				.. "river by morning. Our price: there is a still outside the walls. Burn it.",
			replies = {
				{ text = "Why burn it?", go = "cassio_why" },
				{ text = "Consider it burned.", tag = "starts a task", go = nil, effects = { { setFlag = "aglionero_task" }, { setStage = { quest = Q, stage = "still" } } } },
				{ text = "I'll find another house.", go = nil },
			},
			canon = "derived", src = "IX Vessina Sangrata (House Aglionero; the houses prosecute the new wave)",
		},
		cassio_why = {
			speaker = "cassio",
			text = "It is theft. Every bottle on the river belongs to a house. The young think the monopoly is a habit. "
				.. "It is property, and property is strength.",
			next = "cassio_hello",
			canon = "book", src = "IX Vessina Sangrata (prosecuted as a crime against property)",
		},
		teo_hello = {
			speaker = "teo",
			text = "Aglionero sent you, I can smell it. Before you light anything: taste this. Pear and black pepper, "
				.. "eighty days in oak. No house on the river makes anything like it.",
			replies = {
				{ text = "Taste it.", go = "teo_taste" },
				{ text = "Sorry. Orders.", tag = "starts a fight", go = nil, effects = { { setFlag = "burned_still" } } },
				{ text = "What would you give me to leave it?", go = "teo_offer" },
			},
			canon = "derived", src = "IX Vessina Sangrata (the new wave make liquors of their own)",
		},
		teo_taste = {
			speaker = "teo",
			text = "See? The houses would rather the river stood still for a thousand years. Half the money in Sangrata "
				.. "already buys from us. They just do it through a cousin.",
			next = "teo_hello",
			canon = "book", src = "IX Vessina Sangrata (the shrewdest money buys into both)",
		},
		teo_offer = {
			speaker = "teo",
			text = "A barge. Ours goes downriver past the scales at night, with no seal at all. Your message reaches the "
				.. "convoy a day ahead of Aglionero's. Or tell him it's burned, and take both.",
			replies = {
				{ text = "Take the barge.", go = nil, effects = { { setFlag = "new_wave_barge" } } },
				{ text = "Tell Cassio it burned, and take the barge.", go = nil, effects = { { setFlag = "new_wave_barge" }, { setFlag = "lied_to_aglionero" } } },
			},
			canon = "book", src = "DM notes Vessina (hired by either side, or both)",
		},

		saule_hello = {
			speaker = "saule",
			text = "Henrik Saule. I buy wine for Lumengard. Mostly. You're carrying word south about Hearthholm. "
				.. "Don't look surprised. Everyone who matters reads the convoy lists.",
			replies = {
				{ text = "Who are you really?", go = "saule_real" },
				{ text = "What do you want?", go = "saule_want" },
			},
			canon = "derived", src = "X The Inquisition; X Ringbearers (the Inquisition notices ringed people)",
		},
		saule_real = {
			speaker = "saule",
			text = "Someone who counts to twelve for a living. Leave it there.",
			next = "saule_hello",
			canon = "derived", src = "X The Inquisition (the order that counts to twelve)",
		},
		saule_want = {
			speaker = "saule",
			text = "House Nebbiarno studies what blood remembers. They found something that frightened the other nine. "
				.. "We've failed to get it for years. A guest might simply be shown it.",
			replies = {
				{ text = "I'll see what I'm shown.", tag = "starts a task", go = nil, effects = { { setStage = { quest = Q, stage = "chamber" } } } },
				{ text = "I'm a guest here. I won't spy.", go = nil, effects = { { setFlag = "refused_saule" } } },
			},
			canon = "book", src = "IX Vessina Sangrata (the restricted research); DM notes (the Inquisition would pay)",
		},
		nebbiarno_door = {
			speaker = "self",
			text = "A door of black iron in a Nebbiarno cellar, and a scholar asleep beside it with a pen in his hand. "
				.. "The latch is warm. Whatever is in there, nine houses agreed nobody should read it.",
			replies = {
				{ text = "Leave it shut.", go = nil, effects = { { setFlag = "left_chamber_shut" } } },
				{ text = "Open it.", go = nil, effects = { { setFlag = "opened_chamber" } } },
			},
			-- Opening it reveals nothing readable in this arc: what Nebbiarno found is OPEN CANON.
			canon = "derived", src = "IX Vessina Sangrata (the restricted chamber; open canon: what the blood-lore found)",
		},

		livia_hello = {
			speaker = "livia",
			text = "Everyone in the city knows what you did outside the walls, and everyone is pretending not to. "
				.. "That is what balance tastes like. Come. Sangiovessa will see you.",
			effects = { { setStage = { quest = Q, stage = "audience" } } },
			canon = "derived", src = "IX Vessina Sangrata (House Baroleris: brokers between caution and ambition)",
		},
		sanguinius_audience = {
			speaker = "sanguinius",
			text = "An Angel at Hearthholm. The Wall will want to know before it is a hundred. Your message goes on the "
				.. "morning convoy under my seal. You owe the house nothing. Remember that we said so.",
			replies = {
				{ text = "Thank you.", go = "sanguinius_letter" },
				{ text = "Why help me?", go = "sanguinius_why" },
			},
			canon = "derived", src = "IX Sanguinius (measured and long-sighted; cares whether he is right)",
		},
		sanguinius_why = {
			speaker = "sanguinius",
			text = "Because the Wall feeds this city, and this city feeds the Wall, and I have watched what happens when "
				.. "one hand forgets the other. I have time. I prefer to spend it well.",
			next = "sanguinius_letter",
			canon = "derived", src = "IX Vessina Sangrata (the three pillars); IX Sanguinius (He who has time)",
		},
		sanguinius_letter = {
			speaker = "self",
			text = "A servant brings a letter on a silver tray. The Patriarch breaks the seal, reads one line, and goes so still "
				.. "the candle flames stop moving. 'Leave us,' he says, very quietly.",
			effects = { { setFlag = "saw_sanguinius_letter" }, { setStage = { quest = Q, stage = "convoy" } }, { reward = "host_drinks_last_complete" } },
			canon = "book", src = "DM notes Sanguinius (something reaches him that only Noctyr could have written)",
		},
	},

	documents = {
		greeting_card = {
			id = "greeting_card",
			head = "A greeting card given out at the Vessina gates",
			body = {
				"In our city, the guest is served first. The host drinks last. The host drinks last because the wine of "
					.. "welcome must be tested against the host's own integrity before it reaches the guest's lips.",
				"You will be poured a glass when you arrive. Drink it. The first sip belongs to the city. The second belongs to you.",
			},
			foot = "From the Sangratan hospitality tradition",
			canon = "book", src = "IX Vessina Sangrata (quoted, abridged)",
		},
		toll_slip = {
			id = "toll_slip",
			head = "A road-toll slip, stamped at the river scales",
			body = {
				"One crate, sealed, for Lumengard. Weighed. Billed to the Inquisition by weight. "
					.. "Viaticum road-toll levied and protested, as usual.",
			},
			canon = "derived", src = "IX Vessina Sangrata (the houses bill the Inquisition by weight; the Viatics find the toll objectionable)",
		},
	},
}

return quest
end
node("Q_HostDrinksLast", F6, "Data/orchard/Q_HostDrinksLast.lua")
MODS["Data/orchard/Q_QuietVillage.lua"] = function(script)
--!strict
-- Purpose: questline "The quiet village" (Sedgecombe, southern Orchard, levels 6-10): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: XI Mindflayers; XI The Jellyfish of Elysium; DM notes for both
-- ("a village in the southern Orchard has grown quiet, dependent and strangely incurious over two generations";
-- "a mindflayer brought to speak tells the truth, and nothing you did not ask for"; a sting tells what Athazagora
-- wants half remembered). Open canon kept: why mindflayers avoid the Valley is never answered.
-- STORY SECRET (owner's canon, Dec 22; server only, players only get the hint in flayer_before):
-- mindflayers were parasites attached to whatever form Amaria had in the void. She transformed, so they need new hosts.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "quiet_village"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The quiet village",
	region = "orchard.south.sedgecombe",
	levels = { 6, 10 },
	summary = "Sedgecombe, off the Path in the southern Orchard, has grown quiet, dependent and incurious over two "
		.. "generations. Nobody goes past the hedge; bread comes up from the cellars; nobody asks the stranger's name. "
		.. "Something in the tunnels under it is farming the village's minds. A Ringbearer's mind, sharp and marked, is "
		.. "the best crop it has seen in years.",
	next = {},

	stages = {
		{ id = "hedge", title = "Past the hedge", objective = "Visit Sedgecombe.", canon = "new" },
		{ id = "questions", title = "Nobody asks", objective = "Find someone in Sedgecombe who asks questions.", canon = "derived",
			src = "DM notes Mindflayers (strangely incurious)" },
		{ id = "sting", title = "A moment's confusion", objective = "Follow the glow by the well.", canon = "derived",
			src = "XI The Jellyfish (breed in forgotten places; the sting); DM notes Jellyfish" },
		{ id = "tunnels", title = "The field below", objective = "Go down the well into the tunnels.", canon = "book",
			src = "XI Mindflayers (the tunnels under the southern Orchard)" },
		{ id = "speak", title = "Brought to speak", objective = "Question the mindflayer.", canon = "book",
			src = "DM notes Mindflayers (tells the truth, and nothing you did not ask for)" },
		{ id = "after", title = "What the village does now", objective = "Return to Nell Atwood.", canon = "new" },
	},

	npcs = {
		{ id = "nell", name = "Nell Atwood", role = "Twelve, and still asks questions", people = "Human",
			place = "sedgecombe.green", greeting = "nell_hello", canon = "new", src = "XI Mindflayers",
			notes = "The one mind in Sedgecombe that still knows itself loudly; the farm is saving her for later." },
		{ id = "reeve", name = "Old Barnaby Cole", role = "Reeve of Sedgecombe", people = "Human",
			place = "sedgecombe.green", greeting = "reeve_hello", canon = "new",
			src = "XI Mindflayers (limited movement, dependence, learned helplessness)",
			notes = "Content, kind and blank. Has not left the village in forty years and cannot say why." },
		{ id = "flayer", name = "The one who keeps the field", role = "", people = "Mindflayer", place = "sedgecombe.tunnels.deep",
			greeting = "flayer_cornered", canon = "derived", src = "XI Mindflayers",
			notes = "Answers only exactly what is asked, always truthfully, never more. Never volunteers. Describes people "
				.. "as a farmer describes a field. Never says why mindflayers avoid the Valley (open canon)." },
	},

	dialogue = {
		reeve_hello = {
			speaker = "reeve",
			text = "Afternoon. You'll want the bread? It comes up from the cellars at dusk. There's always enough. "
				.. "No need to go anywhere.",
			replies = {
				{ text = "Who bakes it?", go = "reeve_bread" },
				{ text = "When did you last leave the village?", go = "reeve_leave" },
				{ text = "Don't you want to know who I am?", go = "reeve_name" },
			},
			canon = "derived", src = "XI Mindflayers (increasing their dependence)",
		},
		reeve_bread = {
			speaker = "reeve",
			text = "Bakes it? It comes up. It always has. My father ate it. Funny, I've never thought to ask.",
			next = "reeve_hello",
			canon = "derived", src = "XI Mindflayers (learned helplessness, kept up for generations)",
		},
		reeve_leave = {
			speaker = "reeve",
			text = "Past the hedge? Oh, there's nothing past the hedge we need. My grandmother went to market at Auramvale "
				.. "once, I think. Or that was a story.",
			next = "reeve_hello",
			canon = "derived", src = "XI Mindflayers (limiting their movement)",
		},
		reeve_name = {
			speaker = "reeve",
			text = "Should I? You're here now. That's enough, isn't it. Have some bread.",
			effects = { { setStage = { quest = Q, stage = "questions" } } },
			canon = "derived", src = "DM notes Mindflayers (strangely incurious)",
		},
		nell_hello = {
			speaker = "nell",
			text = "You're from outside! What's it like? Is the sea real? Why is your ring like that? Why does nobody here "
				.. "ask things? Do you know where the bread comes from?",
			replies = {
				{ text = "Where do you think it comes from?", go = "nell_bread" },
				{ text = "Have you seen anything strange?", go = "nell_strange" },
			},
			canon = "new",
		},
		nell_bread = {
			speaker = "nell",
			text = "From under the well. I heard knocking down there. When I told Mam, she forgot by supper. "
				.. "She forgets everything I tell her that matters.",
			next = "nell_hello",
			canon = "new",
		},
		nell_strange = {
			speaker = "nell",
			text = "There's a glowing thing that floats by the well at night, like a jelly in the air. It's always there. "
				.. "It's the only thing here that looks at me properly.",
			effects = { { setStage = { quest = Q, stage = "sting" } } },
			canon = "derived", src = "XI The Jellyfish (they breed in forgotten places; every one is an eye of Athazagora)",
		},
		jelly_sting = {
			speaker = "self",
			text = "It drifts down and touches your wrist. A moment's confusion, a glowing mark. Then something you never "
				.. "learned, half remembered: the well goes down farther than any water does.",
			effects = { { setFlag = "stung_by_watcher" }, { setStage = { quest = Q, stage = "tunnels" } } },
			canon = "derived", src = "XI The Jellyfish (the sting); DM notes (something the Forgotten God wants half remembered)",
		},
		tunnels_enter = {
			speaker = "self",
			text = "Below the waterline the well opens into dry tunnels, smooth as gullets. Ovens. Racks of bread. "
				.. "And in side passages, villagers asleep on their feet, faces slack, as if being listened to.",
			canon = "derived", src = "XI Mindflayers (they feed on thought itself; farm thinking peoples)",
		},

		flayer_meet = {
			-- Only with the creature's own body in the place: its head closes over its victim's, it has no mouth, and it
			-- speaks through the sleeper (owner, Dec 22).
			speaker = "self",
			text = "Someone from the village stands asleep in the dark. A pale head has closed over theirs, as gently as a "
				.. "hood. It has no mouth. When the voice comes, it is the sleeper's.",
			next = "flayer_cornered",
			canon = "new", src = "Owner, Dec 22 (how it holds its victims)",
		},
		flayer_cornered = {
			speaker = "flayer",
			text = "You may ask.",
			replies = {
				{ text = "What are you doing to them?", go = "flayer_doing" },
				{ text = "How long have you been here?", go = "flayer_long" },
				{ text = "What do you want with me?", go = "flayer_me" },
				{ text = "Enough. It ends here.", tag = "starts a fight", go = nil, effects = { { setFlag = "flayer_fight" } } },
			},
			canon = "book", src = "DM notes Mindflayers (a mindflayer brought to speak tells the truth)",
		},
		flayer_doing = {
			speaker = "flayer",
			text = "Feeding. A mind that knows itself gives off what we eat. We keep the field from wandering and keep it "
				.. "fed. It yields each night.",
			next = "flayer_cornered",
			canon = "book", src = "XI Mindflayers (feed on thinking; farm by limiting movement, increasing dependence)",
		},
		flayer_long = {
			speaker = "flayer",
			text = "Two of your generations.",
			replies = {
				{ text = "And before that?", go = "flayer_before" },
				{ text = "Something else.", go = "flayer_cornered" },
			},
			canon = "book", src = "DM notes Mindflayers (over two generations)",
		},
		flayer_before = {
			speaker = "flayer",
			-- The owner approved this hint (Dec 22). It never says whom it held to, and no other line may name her.
			text = "We held to one large enough for all of us. She changed. There was nothing left to hold.",
			next = "flayer_cornered",
			canon = "new",
		},
		flayer_me = {
			speaker = "flayer",
			text = "Your mind knows itself very loudly. The ring makes it louder. One season of you would equal the whole "
				.. "field for a year.",
			next = "flayer_cornered_2",
			canon = "derived", src = "XI Mindflayers; X Ringbearers (the ring marks its bearer)",
		},
		flayer_cornered_2 = {
			speaker = "flayer",
			text = "You may ask.",
			replies = {
				{ text = "If you die, do they wake?", go = "flayer_wake" },
				{ text = "Are there more of you?", go = "flayer_more" },
				{ text = "Why don't you go south, into the Valley?", go = "flayer_valley" },
				{ text = "Enough. It ends here.", tag = "starts a fight", go = nil, effects = { { setFlag = "flayer_fight" } } },
			},
			canon = "book", src = "DM notes Mindflayers",
		},
		flayer_wake = {
			speaker = "flayer",
			text = "Slowly. They will not know how to want anything for some years. Some will never learn.",
			next = "flayer_cornered_2",
			canon = "derived", src = "XI Mindflayers (learned helplessness)",
		},
		flayer_more = {
			speaker = "flayer",
			text = "Yes.",
			-- It answers only what is asked. The player must ask where, how many, to learn more (later quests).
			next = "flayer_cornered_2",
			canon = "book", src = "DM notes Mindflayers (nothing you did not ask for); XI (a large population under the southern Orchard)",
		},
		flayer_valley = {
			speaker = "flayer",
			text = "We do not go there now.",
			-- OPEN CANON: never say why. Asking "why" again gets the same answer.
			next = "flayer_cornered_2",
			canon = "book", src = "XI Mindflayers (the Valley they avoid; open canon)",
		},

		nell_after = {
			speaker = "nell",
			text = "Mam asked me what I wanted for supper. She's never asked me what I wanted. She cried after, and "
				.. "she didn't know why. Is that good? I think it's good.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { reward = "quiet_village_complete" } },
			canon = "new",
		},
		reeve_after = {
			speaker = "reeve",
			text = "The bread didn't come up. I don't know how to make bread. I'm seventy-one and I don't know how to make "
				.. "bread. What do we do now?",
			canon = "derived", src = "XI Mindflayers (dependence kept up for generations)",
		},
	},

	documents = {
		university_note = {
			id = "university_note",
			head = "A Naturalist Society survey card, found in the tunnels",
			body = {
				"Sedgecombe. Population steady for sixty years; no births recorded at Auramvale; no market visits. "
					.. "Recommend a visit. Recommend the visitor go armed, and ask the villagers nothing, and listen.",
			},
			foot = "Auramvale Naturalist Society, field series; the surveyor's name is torn away",
			canon = "new", src = "IX Auramvale (the Naturalist Society)",
		},
	},
}

return quest
end
node("Q_QuietVillage", F6, "Data/orchard/Q_QuietVillage.lua")
MODS["Data/orchard/Q_RoadRemembers.lua"] = function(script)
--!strict
-- Purpose: questline "The road remembers" (the Gilded Path, from the Vessina road north toward Auramvale, levels 2-5): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: II The Warden of the Way; X The Viatics; VII The Orchard and the Gilded Path;
-- VI Corruption; DM notes for the Warden, the Viatics and the Orchard.
-- Game hook for systems: the seven-steps rule is the in-world reason the Gilded Path is a no-PvP road.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "road_remembers"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The road remembers",
	region = "orchard.gilded_path_south",
	levels = { 2, 5 },
	summary = "The road out of Hearthholm runs north to Vessina, where the first coins lie, and on to the crossroads of the "
		.. "Gilded Path. There the player learns "
		.. "how the Path works: an offering is weighed by what it cost the giver, the Viatics shelter anyone, and whoever attacks a traveller loses the road within "
		.. "seven steps. A worn stretch has let bandits in, and a Viatic has stopped writing letters. Finding him ends "
		.. "with the Order's offer: walk the road as a novice.",
	next = { "viatic_novice" },

	stages = {
		{ id = "offering", title = "What it cost you", objective = "Take the road north, and press a coin into the golden road.",
			canon = "book", src = "II The Warden of the Way (the offering); DM notes (a last coin)" },
		{ id = "waystation", title = "Shelter, a meal, a blessing", objective = "Rest at the waystation, a little way north on the golden road.",
			canon = "book", src = "X The Viatics (the waystations)" },
		{ id = "worn_stretch", title = "The worn stretch", objective = "Find where the coins can no longer be felt.",
			canon = "book", src = "VII The Orchard and the Gilded Path (its upkeep); DM notes" },
		{ id = "seven_steps", title = "Seven steps", objective = "Stop the ambush on the worn stretch.",
			canon = "book", src = "II The Warden of the Way; DM notes (count the steps)" },
		{ id = "relay", title = "Mend the road", objective = "Help the road crew press the stretch anew.",
			canon = "derived", src = "VII The Orchard and the Gilded Path (Viatic crews keep it smooth)" },
		{ id = "letters", title = "The letters stopped", objective = "Find Brother Tobin Reeve.",
			canon = "book", src = "X The Viatics (the one sent to find the Viatic who stopped writing)" },
		{ id = "off_road", title = "Off the road", objective = "Follow Tobin's trail into the wood.",
			canon = "derived", src = "VII The Orchard (danger: the wild country off the road)" },
		{ id = "report", title = "What you report", objective = "Report to Aldith at the waystation.",
			canon = "book", src = "X The Viatics (joining: what you report decides what you become)" },
	},

	npcs = {
		{ id = "ancel", name = "Brother Ancel Marsh", role = "Road priest of the Viaticum", people = "Human",
			place = "gilded_path.vessina_road", greeting = "ancel_hello", canon = "new",
			src = "X The Viatics", notes = "Name and the 'Brother' address are proposals; the book gives no Viatic forms of address. "
				.. "Walks the Path without stopping. Never judges an offering. Treats pride as a small infection." },
		{ id = "aldith", name = "Aldith Crane", role = "Keeps the Fallowmere waystation", people = "Half-elf",
			place = "gilded_path.waystation_fallowmere", greeting = "aldith_hello", canon = "new",
			src = "X The Viatics (the waystations); DM notes (a keeper who remembers everyone)",
			notes = "Remembers every traveller she has sheltered, including people being hunted. Sells nothing, refuses no one. "
				.. "Waystation name Fallowmere is new." },
		{ id = "tobin", name = "Brother Tobin Reeve", role = "Road priest, missing", people = "Human",
			place = "orchard.wood_east_of_path", greeting = "tobin_found", canon = "new",
			src = "X The Viatics", notes = "Left the road to walk a corrupted traveller toward help. Stayed with him." },
		{ id = "harl", name = "Harl", role = "Leads the ambush", people = "Human",
			place = "gilded_path.worn_stretch", greeting = "harl_ambush", canon = "new",
			src = "II The Warden of the Way (those who attack travellers)", notes = "Bandit who thinks the worn stretch makes "
				.. "him safe. He is wrong about the next stretch. His fate is shown once, from a distance; never described up close." },
		{ id = "crew_lead", name = "Mags Oakley", role = "Viatic road crew", people = "Dwarf",
			place = "gilded_path.worn_stretch", greeting = "crew_hello", canon = "new",
			src = "VII The Orchard and the Gilded Path (its upkeep)" },
		-- The other waystations and the road works (owner, Dec 22): short talks, no part of the quest
		{ id = "hild", name = "Hild Stannard", role = "Keeps the Astorre waystation", people = "Dwarf",
			place = "gilded_path.waystation_astorre", greeting = "hild_hello", canon = "new",
			src = "IX Astorre City (the waystation in the south square)", notes = "Counts priests out toward Beleth and back in again." },
		{ id = "perrin", name = "Perrin Locke", role = "Keeps the Halfway waystation", people = "Human",
			place = "gilded_path.waystation_halfway", greeting = "perrin_hello", canon = "new",
			src = "X The Viatics (the waystations); IX Brewham (the road fund)", notes = "Where the Brewham road meets the Path. The station name is new." },
		{ id = "berit", name = "Berit Sand", role = "Keeps the Last Lantern", people = "Aesir",
			place = "gilded_path.waystation_last_lantern", greeting = "berit_hello", canon = "new",
			src = "X The Viatics (the waystations); VII (every cleric and paladin on the way to the Wall)", notes = "The last bed before Lumengard. The station name is new." },
		{ id = "dorrin", name = "Dorrin Pike", role = "Foreman of the Viatic road crew", people = "Orc",
			place = "gilded_path.works_sirens_end", greeting = "dorrin_hello", canon = "new",
			src = "VII The Orchard and the Gilded Path (its upkeep)", notes = "Builds the unfinished end of the road toward Siren's End." },
		{ id = "sefa", name = "Sefa Reddick", role = "Foreman of the Viatic road crew", people = "Human",
			place = "gilded_path.works_wall_road", greeting = "sefa_hello", canon = "new",
			src = "VII The Orchard and the Gilded Path (its upkeep)", notes = "Mends the trade road to the Wall, which the supply wagons wear down." },
	},

	dialogue = {
		-- Brother Ancel: the offering ------------------------------------------------------------------
		ancel_hello = {
			speaker = "ancel",
			text = "Up from the coast? Then you felt the coins begin at Vessina. This is the Gilded Path proper. It will carry you, "
				.. "if you ask it. Press a coin into it. Any coin. The road doesn't count what it's worth.",
			variants = { -- until the new road stands
				{ when = { notMarked = "gilded_path.vessina_road" }, text = "Heading north? The road will carry you, if you ask it. Press a coin into "
					.. "it. Any coin. The road doesn't count what it's worth." },
			},
			replies = {
				{ text = "What does it count, then?", go = "ancel_weight" },
				{ text = "Press a coin into the road.", tag = "costs coin", go = "ancel_pressed",
					effects = { { setFlag = "pressed_coin" }, { reward = "road_blessing_by_cost" } } },
				{ text = "Who do the coins go to?", go = "ancel_who" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "II The Warden of the Way",
		},
		ancel_weight = {
			speaker = "ancel",
			text = "What it cost you. A rich man's spare gold buys him less than he thinks. A frightened mother's last "
				.. "copper buys the Warden's whole attention on that stretch.",
			next = "ancel_hello",
			canon = "book", src = "II The Warden of the Way (the offering); VII The Orchard (its protection)",
		},
		ancel_who = {
			speaker = "ancel",
			text = "To the road. They stay where you press them, with the prayer in them. We only keep the surface smooth "
				.. "so the next traveller can feel them underfoot.",
			next = "ancel_feet",
			canon = "derived", src = "X The Viatics (the road-coin); VII (its upkeep)",
		},
		ancel_feet = {
			speaker = "ancel",
			text = "So it shines where people walk. Astorre to Auramvale to Lumengard, that's the road that feeds the Wall, "
				.. "and it's bright as a hearth. Down toward your coast you'll find a coin here and there.",
			variants = { -- until the new road stands
				{ when = { notMarked = "gilded_path.vessina_road" }, text = "So it shines where people walk. Astorre to Auramvale to Lumengard, that's the "
					.. "road that feeds the Wall, and it's bright as a hearth." },
			},
			next = "ancel_hello",
			canon = "derived", src = "Owner, Dec 22 (as golden as the travellers are many; the trade road that supplies the Wall)",
		},
		ancel_pressed = {
			speaker = "ancel",
			text = "There. Did you feel it take hold? There's a bed at Fallowmere, a little way north. Stay on the road after "
				.. "dark. The Warden's word stops at the edge of the stones.",
			variants = {
				{ when = { flag = "last_coin" }, text = "That was the last one in your purse. I saw. So did he. "
					.. "There's a bed at Fallowmere, a little way north. Whatever waits in the wood won't touch you here." },
			},
			effects = { { setStage = { quest = Q, stage = "waystation" } } },
			canon = "derived", src = "VII The Orchard (step off the road...); DM notes Warden (the road takes it seriously)",
		},

		-- Aldith Crane: the waystation -----------------------------------------------------------------
		aldith_hello = {
			speaker = "aldith",
			text = "Come in out of the weather. There's a bed, there's stew, and there's a blessing for the road. "
				.. "None of it costs anything and none of it's refused. Sit.",
			replies = {
				{ text = "Why give it all away?", go = "aldith_why" },
				{ text = "Have you seen trouble on the road?", go = "aldith_trouble" },
				{ text = "Do you remember everyone who stops here?", go = "aldith_remember" },
				{ text = "I'll rest.", go = "aldith_rest" },
			},
			canon = "book", src = "X The Viatics (every waystation offers shelter, a meal, a blessing)",
		},
		aldith_why = {
			speaker = "aldith",
			text = "A road that's safe for only some travellers has a gate on it. A gate isn't a road. I've fed a king on "
				.. "an unmarked horse and a man with a price on his head, at the same table.",
			next = "aldith_hello",
			canon = "book", src = "X The Viatics (neutrality; the waystations)",
		},
		aldith_remember = {
			speaker = "aldith",
			text = "Every face. It's the only thing I'm proud of, and Brother Ancel says I should watch that. "
				.. "If you're hunting someone, don't ask me. I won't say no. I'll only remember you asked.",
			next = "aldith_hello",
			canon = "derived", src = "DM notes Viatics (a keeper who remembers everyone, including someone being hunted)",
		},
		aldith_trouble = {
			speaker = "aldith",
			text = "North of here the stretch is worn so smooth you can't feel the coins. Two carters were robbed on it "
				.. "this month. And Brother Tobin's letters stopped. Ten days now. He never misses.",
			effects = { { setStage = { quest = Q, stage = "worn_stretch" } } },
			canon = "derived", src = "VII (where the coins can no longer be felt, the protection has thinned); X The Viatics",
		},
		aldith_rest = {
			speaker = "aldith",
			text = "Road ahead of you, roof above you, and the Warden at your back. Sleep.",
			effects = { { setFlag = "rested_fallowmere" } },
			canon = "derived", src = "X The Viatics (a blessing for the road ahead)",
		},

		-- The worn stretch and the seventh step --------------------------------------------------------
		worn_feel = {
			speaker = "self",
			text = "Underfoot, the stones are polished smooth. You can see the coins, dull rounds in the mortar, but you can't "
				.. "feel them. The road feels like any road.",
			canon = "book", src = "VII (its upkeep); DM notes Orchard (worn smooth enough that the coins can't be felt)",
		},
		harl_ambush = {
			speaker = "harl",
			text = "Purse on the stones, Ringbearer. Nobody's watching this stretch. Ask the carters.",
			replies = {
				{ text = "You're standing on the Warden's road.", go = "harl_laugh" },
				{ text = "Here. Take it.", tag = "costs coin", go = nil, effects = { { setFlag = "paid_harl" } } },
				{ text = "Draw your blade.", tag = "starts a fight", go = nil, effects = { { setFlag = "harl_fight" } } },
			},
			canon = "derived", src = "II The Warden of the Way; DM notes Orchard",
		},
		harl_laugh = {
			speaker = "harl",
			text = "Worn road, worn god. Nothing's happened to us here yet.",
			next = "harl_ambush",
			canon = "derived", src = "DM notes Orchard (travellers on it are not as safe as they think)",
		},
		harl_flees = {
			-- Shown when Harl breaks and runs north onto the next, sound stretch. The player is told to watch, not follow.
			speaker = "crew_lead",
			text = "Don't chase him. Count. He's on good stones now. Three. Four. Five. Six.",
			next = "harl_seventh",
			canon = "book", src = "DM notes Warden (count the attackers' steps; on the seventh the road forgets them)",
		},
		harl_seventh = {
			speaker = "self",
			text = "On the seventh step the road forgets him. Something comes out of the trees. You look away before it's "
				.. "finished, and the wood goes quiet again.",
			effects = { { setStage = { quest = Q, stage = "relay" } }, { setFlag = "saw_seventh_step" } },
			canon = "book", src = "II The Warden of the Way; DM notes Orchard (the players should see it once, from a distance)",
		},
		crew_hello = {
			speaker = "crew_lead",
			text = "Mags Oakley, road crew. We walk it and we never stop. This stretch got ahead of us. Grab a trowel. "
				.. "Mortar, stone, coin. Press it in like you mean it.",
			replies = {
				{ text = "Show me how.", tag = "starts a task", go = nil, effects = { { setFlag = "crew_task" } } },
				{ text = "What happened to that man?", go = "crew_seventh", when = { flag = "saw_seventh_step" } },
			},
			canon = "derived", src = "VII (Viatic crews who walk it without stopping)",
		},
		crew_seventh = {
			speaker = "crew_lead",
			text = "The road forgot him, and the wood remembered. We don't describe it. We press a coin where it happened "
				.. "and walk on.",
			effects = { { setFlag = "coin_for_harl" } },
			canon = "book", src = "II The Warden of the Way (they press a coin into the dirt where the road forgot)",
		},
		crew_done = {
			speaker = "crew_lead",
			text = "Feel that? Coins underfoot again. Good work. Aldith's worried about Tobin. If you're going north, "
				.. "his last letter came from the mile-post by the old orchard wall.",
			effects = { { setStage = { quest = Q, stage = "letters" } } },
			canon = "new",
		},

		-- Brother Tobin ---------------------------------------------------------------------------------
		tobin_trail = {
			speaker = "self",
			text = "At the mile-post, a road-coin pressed into the dirt beside the stones, off the road. Then another, "
				.. "farther in. Someone left the Path and marked the way.",
			effects = { { setStage = { quest = Q, stage = "off_road" } } },
			canon = "new",
		},
		tobin_found = {
			speaker = "tobin",
			text = "Quietly, please. He's sleeping. He came to Aldith's sick, and she took him in, as she should. "
				.. "I said I'd walk him to the Wall. He couldn't bear the road any more.",
			replies = {
				{ text = "What's wrong with him?", go = "tobin_sick" },
				{ text = "Aldith sent me. You stopped writing.", go = "tobin_letters" },
				{ text = "Look at his hands.", go = "tobin_hands" },
			},
			canon = "derived", src = "X The Viatics (keepers have sheltered corrupted travellers who had not yet understood)",
		},
		tobin_sick = {
			speaker = "tobin",
			text = "He's warm all the time. He says he dreams of being held. He wants to go south, not to the Wall. "
				.. "Past it. I told him we'd go to the Wall first.",
			next = "tobin_found",
			canon = "derived", src = "VI Corruption; IX Hearthholm (visions of an angel's embrace)",
		},
		tobin_letters = {
			speaker = "tobin",
			text = "I couldn't write that I'd left the road. A Viatic doesn't leave the road. But he couldn't walk on "
				.. "the stones any more. They burned his feet.",
			next = "tobin_found",
			canon = "new",
		},
		tobin_hands = {
			speaker = "self",
			text = "The sleeping man's fingers have run together at the tips, smooth and pale, and there is a faint light "
				.. "under the skin, like morning through a shutter.",
			replies = {
				{ text = "Tobin, he's past the Wall's help.", go = "tobin_choice" },
			},
			canon = "derived", src = "VI Corruption; VI Angels of Amaria (the signs)",
		},
		tobin_choice = {
			speaker = "tobin",
			text = "I know. I've known for days. I kept walking because the Order doesn't refuse anyone. "
				.. "Will you do it, so I don't have to? And then help me burn him.",
			replies = {
				{ text = "I'll do it.", go = "tobin_after", effects = { { setFlag = "ended_traveller" } } },
				{ text = "You should do it. He's yours to carry.", go = "tobin_after_self", effects = { { setFlag = "tobin_ended_him" } } },
			},
			canon = "derived", src = "VI Corruption (after death: confirm the burn)",
		},
		tobin_after = {
			speaker = "tobin",
			text = "Thank you. Confirm the burn, they say at the Wall. I'll press a coin here when it's done, and then I'll "
				.. "go back to the road. Tell Aldith I'm sorry about the letters.",
			effects = { { setStage = { quest = Q, stage = "report" } } },
			canon = "derived", src = "VI Corruption; II The Warden of the Way (a coin pressed where it happened)",
		},
		tobin_after_self = {
			speaker = "tobin",
			text = "You're right. He came to me, not to you. Stay while I do it. Then help me with the fire, and tell "
				.. "Aldith I'm sorry about the letters.",
			effects = { { setStage = { quest = Q, stage = "report" } } },
			canon = "derived", src = "VI Corruption",
		},

		-- The report and the Order's offer --------------------------------------------------------------
		aldith_report = {
			speaker = "aldith",
			text = "He's alive, then. And he left the road for a stranger, and stayed with him to the end. "
				.. "Tell me all of it. How you tell it matters to the Order more than you know.",
			replies = {
				{ text = "Tell it plainly, as it happened.", go = "aldith_offer", effects = { { setFlag = "report_plain" } } },
				{ text = "Leave out that he left the road.", go = "aldith_offer", effects = { { setFlag = "report_shielded" } } },
			},
			canon = "book", src = "X The Viatics (what they report at the end, and how, decides what they become)",
		},
		aldith_offer = {
			speaker = "aldith",
			text = "The Order takes anyone who can walk the road six months without complaint. A purse of road-coins, "
				.. "a map of two hundred broken miles, and six months. Interested?",
			replies = {
				{ text = "I'll walk it.", tag = "starts a quest", go = nil, effects = {
					{ startQuest = "viatic_novice" }, { reward = "road_remembers_complete" },
				} },
				{ text = "My road goes south first.", go = nil, effects = { { reward = "road_remembers_complete" } } },
			},
			canon = "book", src = "X The Viatics (joining); DM notes Viatics (a player can be a Viatic novice)",
		},

		-- The other waystations ------------------------------------------------------------------------
		hild_hello = {
			speaker = "hild",
			text = "Bed, stew and a blessing, and the throne helps pay for the roof. If you're walking on into Beleth, draw "
				.. "your stores here. North of the gate the road thins, and his protection thins with it.",
			replies = {
				{ text = "How far north does the road go?", go = "hild_north" },
				{ text = "I'll rest.", go = "hild_rest" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "IX Astorre City (the waystation); VII The Orchard and the Gilded Path",
		},
		hild_north = {
			speaker = "hild",
			text = "Until it's a goat track. The priests who go on sign my book on the way out. I like it best when they "
				.. "sign it again on the way back.",
			next = "hild_hello",
			canon = "derived", src = "IX Astorre City (a supply house for the priests who walk on into Beleth)",
		},
		hild_rest = {
			speaker = "hild",
			text = "Boots by the door, bowl by the fire. Nobody will ask you where you're going.",
			canon = "derived", src = "X The Viatics (the waystations: shelter, a meal, a blessing)",
		},
		perrin_hello = {
			speaker = "perrin",
			text = "Halfway, whichever end you started from. Sit. It's barley soup again. Brewham sends the sacks.",
			replies = {
				{ text = "Who pays for all this?", go = "perrin_pays" },
				{ text = "I'll rest.", go = "perrin_rest" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "X The Viatics (the waystations: shelter, a meal, a blessing)",
		},
		perrin_pays = {
			speaker = "perrin",
			text = "Brewham's tavern-keepers have a fund for their stretch, and the throne in Astorre pays toward the north."
				.. " You pay nothing. If you want to give something, give it to the road.",
			next = "perrin_hello",
			canon = "book", src = "VII The Orchard and the Gilded Path (its upkeep)",
		},
		perrin_rest = {
			speaker = "perrin",
			text = "Take the bed by the wall. Shelter, a meal, a blessing. That's all three, and you don't owe me for any of"
				.. " them.",
			canon = "book", src = "X The Viatics (the waystations: shelter, a meal, a blessing)",
		},
		berit_hello = {
			speaker = "berit",
			text = "Last bed before the Wall. The paladins sleep here going out and coming home. They get the same stew both"
				.. " ways, and the same blessing.",
			replies = {
				{ text = "Are they different when they come home?", go = "berit_home" },
				{ text = "I'll take the blessing.", go = "berit_blessing" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "X The Viatics (the waystations); VII (every cleric and paladin travels the Path)",
		},
		berit_home = {
			speaker = "berit",
			text = "Quieter. I don't ask. I fill the bowl and leave the lamp lit.",
			next = "berit_hello",
			canon = "new", src = "Owner, Dec 22 (waystations and works along the road)",
		},
		berit_blessing = {
			speaker = "berit",
			text = "May you leave well and arrive well. That's the whole of it. The hours between are his.",
			canon = "derived", src = "II The Warden of the Way (god of leaving, of arriving, and of the long hours between)",
		},
		-- The road works ------------------------------------------------------------------------------
		dorrin_hello = {
			speaker = "dorrin",
			text = "Mind the string, the mortar's wet. This is as far as the Path goes. Past my last stone it's dirt, and "
				.. "nobody can promise you anything on dirt.",
			replies = {
				{ text = "Why isn't it finished?", go = "dorrin_why" },
				{ text = "Are you the only crew?", go = "dorrin_crews" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "VII The Orchard and the Gilded Path (its upkeep, its protection); Owner, Dec 22 (waystations and works along the road)",
		},
		dorrin_why = {
			speaker = "dorrin",
			text = "A road gets built by the people who walk it, and not many walk to Siren's End. We can lay the stone. We "
				.. "can't press their coins for them.",
			next = "dorrin_hello",
			canon = "derived", src = "Owner, Dec 22 (as golden as the travellers are many)",
		},
		dorrin_crews = {
			speaker = "dorrin",
			text = "Mags Oakley has the worn stretch south of Auramvale. Sefa Reddick has the wagons and the shouting. I've "
				.. "got the quiet end, and I'm not complaining. That's the rule.",
			next = "dorrin_hello",
			canon = "new", src = "X The Viatics (joining: six months on the road without complaint)",
		},
		sefa_hello = {
			speaker = "sefa",
			text = "Keep to the left, the right's still setting. Supply wagons for the Wall, day and night. They wear the "
				.. "coins flat faster than we can press new ones.",
			replies = {
				{ text = "What happens if they wear away?", go = "sefa_worn" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "VII The Orchard and the Gilded Path (its upkeep); Owner, Dec 22 (the trade road that supplies the Wall)",
		},
		sefa_worn = {
			speaker = "sefa",
			text = "Then you can't feel the coins underfoot, and he can't feel you. So we walk it, and we don't stop.",
			next = "sefa_hello",
			canon = "book", src = "VII The Orchard and the Gilded Path (its upkeep)",
		},
	},

	documents = {
		works_notice = {
			id = "works_notice",
			head = "A board where the paving stops",
			body = {
				"The Path ends here for now. Past this board you walk without it. A gate is not a road, so nobody will stop "
					.. "you. Every coin pressed here brings the next stone sooner.",
			},
			foot = "The Viaticum",
			canon = "derived", src = "X The Viatics (a gate is not a road); VII (its protection)",
		},
		tavern_song = {
			id = "tavern_song",
			head = "A Brewham tavern song, chalked on the waystation wall",
			body = {
				"Step you light upon the gilded road, / step you light, the toll is owed. / Drop you copper, drop you gold, / "
					.. "the road remembers what is told.",
				"Step you sure where coins lie deep, / where the road's own watchers keep. / Step you not into the wood: / "
					.. "what waits there hungered long, and would.",
			},
			foot = "Sung throughout the central Orchard, especially after the second pour",
			canon = "book", src = "VII The Orchard and the Gilded Path (quoted whole)",
		},
		first_lesson = {
			id = "first_lesson",
			head = "The Viatic's first lesson, nailed inside the waystation door",
			body = {
				"You will be tempted to judge those who cannot afford much. Do not. You are not the god. You are the priest "
					.. "who keeps the surface of the god's working. The god accepts all coin honestly offered. So do you. "
					.. "So does the road.",
			},
			foot = "Taught to every novice",
			canon = "book", src = "II The Warden of the Way (quoted, first paragraph)",
		},
		tobin_letter = {
			id = "tobin_letter",
			head = "Brother Tobin's last letter to Fallowmere",
			body = {
				"Aldith. Walking north with the man you sheltered. He is slow, and warm to the touch, and he will not eat. "
					.. "I will see him to someone who can help him. Press one for us at the mile-post if you pass. T.",
			},
			canon = "new",
		},
	},
}

return quest
end
node("Q_RoadRemembers", F6, "Data/orchard/Q_RoadRemembers.lua")
MODS["Data/orchard/Q_SealedKeep.lua"] = function(script)
--!strict
-- Purpose: the first questline, "The Sealed Keep" (Hearthholm, the Orchard, levels 1-3): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Hearthholm, X Ringbearers and the Carriage, VI Angels of Amaria,
-- VI Corruption, II The Warden of the Way, II Aranyi, VII The Orchard and the Gilded Path, DM notes for each.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "sealed_keep"
-- While the map has no rooms (it marks no way down into the crypt), the search happens outside: the lord lies in the
-- graveyard, the household comes out at the keep's side door, and Isolde meets the player before the gate.
local ROOMS = "hearthholm.crypt_door"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The sealed keep",
	region = "orchard.hearthholm",
	levels = { 1, 3 },
	summary = "The Carriage of Appointment sets the player down at Hearthholm three days after Joe posted his notice. "
		.. "The lord is dead, his wife has sealed the keep with the elders, children and wounded inside, "
		.. "and a nascent Angel of Amaria is forming in the throne room. Joe will lead anyone who is willing. "
		.. "The aim is to get out everyone who is still themselves before they join it.",
	next = { "long_road_south" },

	stages = {
		{ id = "carriage", title = "The Carriage", objective = "Take the ring from the black box.",
			canon = "book", src = "X Ringbearers and the Carriage" },
		{ id = "notice", title = "A notice on the door", objective = "Read the notice on the tavern door.",
			canon = "book", src = "IX Hearthholm" },
		{ id = "first_cup", title = "The first cup", objective = "Speak to Joe at the tavern.",
			canon = "book", src = "IX Hearthholm" },
		{ id = "prepare", title = "Before the door", objective = "See the smith and the keeper of Aranyi's shrine.",
			canon = "derived", src = "IX Hearthholm (the people)" },
		{ id = "hold_green", title = "Hold the green", objective = "Hold the green with Joe. Burn the fallen.",
			canon = "derived", src = "IX Hearthholm; VI Corruption (after death)" },
		{ id = "mansion", title = "The lord's manor", objective = "Search the lord's manor and its grounds for the way down to the crypt.",
			variants = { { when = { notMarked = ROOMS }, title = "The lord's key", objective = "Find the lord in the graveyard behind his manor." } },
			canon = "new", src = "Owner's ruling, Dec 15: the way in runs through the lord's house and the crypt; owner's battlemap, Dec 22" },
		{ id = "crypt", title = "The crypt", objective = "Cross the crypt under the rise. Burn what you find there.",
			variants = { { when = { notMarked = ROOMS }, title = "The unlit pyre", objective = "Lay the lord to rest and light his pyre." } },
			canon = "new", src = "Owner's ruling, Dec 15; VI Corruption (after death)" },
		{ id = "household", title = "The household", objective = "Find everyone in the keep who is still themselves.",
			variants = { { when = { notMarked = ROOMS }, objective = "Unlock the side door of the keep. Lead out everyone who is still themselves." } },
			canon = "derived", src = "VI Angels of Amaria (the signs); IX Hearthholm" },
		{ id = "throne_room", title = "The throne room", objective = "Stop Lady Isolde.",
			variants = { { when = { notMarked = ROOMS }, title = "Before the gate", objective = "Stop Lady Isolde at the gate of the keep." } },
			canon = "derived", src = "IX Hearthholm; DM notes Hearthholm" },
		{ id = "aftermath", title = "Confirm the burn", objective = "Speak to Joe on the green.",
			canon = "derived", src = "X The Inquisition; VI Corruption" },
	},

	npcs = {
		{ id = "joe", name = "Joe", role = "Keeps the tavern", people = "Human", place = "hearthholm.tavern",
			greeting = "joe_hello", canon = "book", src = "IX Hearthholm (the tavern)",
			notes = "Was a paladin at the Wall and stopped. Never says so. Rarely drinks. Will not talk about Lumengard. "
				.. "Gives advice freely, orders nobody. Who he is and why he left are OPEN CANON: hint, never state." },
		{ id = "lady", name = "Isolde Varrow", role = "Lady of Hearthholm", people = "Human", place = "hearthholm.keep.throne",
			greeting = "lady_hello", canon = "book", src = "IX Hearthholm (what has happened)",
			notes = "Unnamed in the book; name proposed Dec 15, pending owner OK. Estranged, came back already in Amaria's service, prepared for twenty years. "
				.. "Speaks with kindness: corruption is love at scale, not evil. People: assumed human (book does not say)." },
		{ id = "shrinekeeper", name = "Mother Wenna", role = "Keeps Aranyi's shrine", people = "Human",
			place = "hearthholm.shrine_aranyi", greeting = "shrine_hello", canon = "book", src = "IX Hearthholm (the people)",
			notes = "An old woman whose knowledge of the forest goes well beyond her training. Unnamed in the book; name proposed Dec 15, pending owner OK." },
		{ id = "smith", name = "Haldor Brannock", role = "Third of the Brannocks at the forge", people = "Dwarf",
			place = "hearthholm.smithy", greeting = "smith_hello", canon = "book", src = "IX Hearthholm (the people)",
			notes = "One dwarven family has run the smithy for three generations. Unnamed in the book; name proposed Dec 15, pending owner OK. Written as 'he' "
				.. "for now, change freely. Trainer and vendor hook for the crafting system." },
		{ id = "lord", name = "Edmund Varrow", role = "Lord of Hearthholm, dead", people = "Human", place = "hearthholm.crypt",
			greeting = "lord_body", canon = "new", src = "IX Hearthholm (what has happened); X Ringbearers",
			notes = "Ringbearer of Auramvale stock, sent south twenty years ago. Competent, handy with a sword, did not love the "
				.. "place. Unnamed in the book; name proposed Dec 15. Speaks only through his ledger. His wife laid him in the "
				.. "crypt unburned, so his flesh is still Amaria's (VI Corruption): he is the crypt's guardian fight." },
		{ id = "carriage", name = "The Carriage of Appointment", role = "", people = "None", place = "hearthholm.carriage",
			greeting = "carriage_ask", canon = "book", src = "X Ringbearers and the Carriage",
			notes = "The driver is invisible and never speaks or answers. Horse count differs every time it is counted." },
	},

	dialogue = {
		-- The Carriage --------------------------------------------------------------------------------
		carriage_wake = {
			speaker = "self",
			text = "The last thing you remember is the moment before you died. Then this: a carriage, already moving, "
				.. "and a black box at its centre.",
			variants = {
				{ when = { people = { "Orc" } }, text = "The moment before you died, and under it, older moments: other lives, "
					.. "other deaths, all of them yours. Then this: a carriage, already moving, and a black box at its centre." },
			},
			next = "carriage_box",
			canon = "book", src = "X Ringbearers and the Carriage",
		},
		carriage_box = {
			speaker = "self",
			text = "In the box lies a ring. It is warm, and it is yours, the way your own hand is yours.",
			replies = {
				{ text = "Take the ring.", go = nil, effects = {
					{ giveItem = "ring_of_potential" },
					{ setStage = { quest = Q, stage = "notice" } },
				} },
			},
			canon = "derived", src = "X Ringbearers and the Carriage (the ring)",
		},
		carriage_ask = {
			speaker = "self",
			text = "Nobody answers. You count the horses ahead, and lose the count, and count again.",
			effects = { { setFlag = "counted_horses" } },
			canon = "book", src = "X Ringbearers and the Carriage; DM notes (count the horses)",
		},

		-- The notice on the tavern door (opened by the notice board in NpcWorld) ---------------------------------
		notice_door = {
			speaker = "self",
			text = "A notice is nailed to the tavern door. The ink is three days old and the hand is steady.",
			effects = {
				{ openDocument = "joes_notice" },
				{ setFlag = "read_joes_notice" },
				{ setStage = { quest = Q, stage = "first_cup" } },
			},
			canon = "derived", src = "IX Hearthholm (the notice)",
		},

		-- Joe -----------------------------------------------------------------------------------------
		joe_hello = {
			speaker = "joe",
			text = "You came in off the Carriage. Sit down. The first cup is paid for. I wrote that, and I meant it.",
			replies = {
				{ text = "I read your notice.", go = "joe_notice", when = { flag = "read_joes_notice" } },
				{ text = "Where am I?", go = "joe_where" },
				{ text = "What is this ring?", go = "joe_ring" },
				{ text = "Not now.", go = nil },
			},
			canon = "book", src = "IX Hearthholm (the notice)",
		},
		joe_where = {
			speaker = "joe",
			text = "Hearthholm. End of the coast road, with the sea below us and a broken pass behind. Most who come off that "
				.. "Carriage ask me the way home next. I can't help with that one.",
			variants = { -- until the village stands on the coast
				{ when = { notMarked = "hearthholm.graveyard" }, text = "Hearthholm. A broken pass on one side, the long road on the other. "
					.. "Most who come off that Carriage ask me the way home next. I can't help with that one." },
			},
			next = "joe_hello",
			canon = "derived", src = "IX Hearthholm; X Ringbearers (nobody can reach the Gardens); owner, Dec 22 (the village lies on the south-west coast, off the Gilded Path)",
		},
		joe_ring = {
			speaker = "joe",
			text = "It's yours. Nobody can wear it but you, and nobody can take it to any use. It also means everything "
				.. "that watches this world can see you. Get used to that.",
			next = "joe_hello",
			canon = "derived", src = "X Ringbearers and the Carriage (the ring)",
		},
		joe_notice = {
			speaker = "joe",
			text = "Then you know most of it. The lord is dead. His wife sealed the doors with our elders and children "
				.. "inside, and something is forming in the throne room.",
			replies = {
				{ text = "What is forming in there?", go = "joe_angel" },
				{ text = "Why not send for the Inquisition?", go = "joe_inquisition" },
				{ text = "I'll go in with you.", tag = "starts a quest", go = "joe_accept" },
				{ text = "Why should I?", go = "joe_why" },
			},
			canon = "book", src = "IX Hearthholm",
		},
		joe_angel = {
			speaker = "joe",
			text = "An Angel of Amaria. When enough of the corrupted want to belong at once, they run together into one "
				.. "thing. The Inquisition watches for twelve. There are more than twelve in that keep.",
			next = "joe_notice",
			canon = "derived", src = "VI Angels of Amaria; DM notes Hearthholm",
		},
		joe_inquisition = {
			speaker = "joe",
			text = "The pass was half a day's ride to the Wall. Sixty years ago the bridge went into the ravine with half "
				.. "the cliff. The long road runs through Vessina Sangrata. Nobody would be left to save.",
			next = "joe_notice",
			canon = "derived", src = "IX Hearthholm (the broken pass)",
		},
		joe_why = {
			speaker = "joe",
			text = "I won't give you a reason. I don't order anyone through that door. If you come, come because you chose to.",
			next = "joe_notice",
			canon = "derived", src = "IX Hearthholm (the notice); DM notes (he will not order anyone)",
		},
		joe_accept = {
			speaker = "joe",
			text = "Good. Get your kit seen to at the smithy. Then go to the old woman at Aranyi's shrine. "
				.. "She knows the signs better than I do. They come up from the wharf at dusk.",
			variants = {
				{ when = { people = { "Aesir" } }, text = "You were watching how I hold the sword. Most here don't notice. "
					.. "Get your kit seen to at the smithy, then go to the old woman at Aranyi's shrine. They come up from the wharf at dusk." },
			},
			effects = { { setStage = { quest = Q, stage = "prepare" } } },
			canon = "derived", src = "IX Hearthholm (the tavern; what has happened)",
		},
		joe_lumengard = {
			-- Shown if the player asks about the Wall or Lumengard at any point after first_cup.
			speaker = "joe",
			text = "I don't talk about Lumengard.",
			canon = "book", src = "IX Hearthholm (the tavern)",
		},

		-- The shrine-keeper ---------------------------------------------------------------------------
		shrine_hello = {
			speaker = "shrinekeeper",
			text = "Joe sent you. Sit, then. You'll want to know what you're walking into, and nobody at the Wall ever "
				.. "tells it straight.",
			variants = {
				{ when = { people = { "Werewolf" } }, text = "Ah. She marked your line, long ago, and the rage went out of it "
					.. "when the debt was paid. She still remembers her wolves. Sit. Joe sent you." },
				{ when = { people = { "Tiefling" } }, text = "Don't mind the looks the village gives you. Your mark is a scar "
					.. "from a devil's feeding, generations back. It has nothing to do with the Valley. Sit. Joe sent you." },
				{ when = { people = { "Vanir" } }, text = "You hear the green, don't you. Most who come off that Carriage "
					.. "can't. Sit. Joe sent you." },
			},
			replies = {
				{ text = "What is the corruption?", go = "shrine_corruption" },
				{ text = "How do I know it's close?", go = "shrine_signs" },
				{ text = "What do I do with the dead?", go = "shrine_dead" },
				{ text = "I'm ready.", go = "shrine_done" },
			},
			canon = "derived", src = "IX Hearthholm; II Aranyi (the wolves); VIII Tieflings and Aasimar",
		},
		shrine_corruption = {
			speaker = "shrinekeeper",
			text = "It isn't cruel. That's the trouble. It finds what a person wants most, makes it bigger, and gives it "
				.. "all at once. It never asks what that costs them.",
			next = "shrine_corruption_2",
			canon = "derived", src = "VI Corruption",
		},
		shrine_corruption_2 = {
			speaker = "shrinekeeper",
			text = "Those who lived honest come through it strange but whole. Those who buried what they were come out "
				.. "as something nobody would know. Remember that when you see faces you knew.",
			next = "shrine_hello",
			canon = "derived", src = "VI Corruption (the honest and the suppressed)",
		},
		shrine_signs = {
			speaker = "shrinekeeper",
			text = "Warmth in a shut room. Light through the shutters like morning, whatever the hour. Beasts that won't "
				.. "settle by the walls. And people who say they only want to belong.",
			next = "shrine_hello",
			canon = "book", src = "VI Angels of Amaria (the signs)",
		},
		shrine_dead = {
			speaker = "shrinekeeper",
			text = "Burn them. Their flesh stays hers after the heart stops, and it sours the ground it lies in. "
				.. "The Inquisition ends every fight with three words. Confirm the burn.",
			next = "shrine_hello",
			canon = "book", src = "VI Corruption (after death)",
		},
		shrine_done = {
			speaker = "shrinekeeper",
			text = "Then go with the green's blessing. When you come to the golden road, press a coin into it, "
				.. "if you have one to spare. Better if you don't.",
			effects = { { setFlag = "saw_shrinekeeper" } },
			canon = "derived", src = "II The Warden of the Way (the offering)",
		},

		-- The smith -----------------------------------------------------------------------------------
		smith_hello = {
			speaker = "smith",
			text = "Three generations my family has kept this forge, and the keep's iron with it. Joe says you're going in. "
				.. "Let's see what you're carrying.",
			variants = {
				{ when = { people = { "Dwarf" } }, text = "Well. Colum blood, and off the Carriage, of all roads. Sit by the fire, kin; you're among family here. "
					.. "Now, Joe says you're going in. Let's see what you're carrying." },
			},
			replies = {
				{ text = "Look over my gear.", tag = "opens the forge", go = nil, effects = { { setFlag = "saw_smith" } } },
				{ text = "Can the keep doors be opened?", go = "smith_doors" },
				{ text = "It's good to see another dwarf.", when = { people = { "Dwarf" } }, go = "smith_kin" },
				{ text = "Later.", go = nil },
			},
			canon = "new", src = "IX Hearthholm (the people: the dwarven smithy)",
		},
		smith_kin = {
			speaker = "smith",
			text = "Where you came from, I'd guess there weren't many of us. Here there are plenty, and the Colum is a "
				.. "long walk north. When this is done, you'll eat at my table.",
			next = "smith_hello",
			canon = "derived", src = "Owner's ruling, Dec 15: non-humans are common on Aster Eve, rare on the Gardens",
		},
		smith_doors = {
			speaker = "smith",
			text = "My grandfather hung those doors, and she's barred them from inside. No iron of mine moves them from out here. "
				.. "But the old crypt runs under the rise, and its stair comes up in the keep's undercroft.",
			variants = {
				{ when = { notMarked = ROOMS }, text = "My grandfather hung those doors, and she's barred them from inside. No iron of mine "
					.. "moves them. But there's a small door in the keep's side, and that one only has a lock." },
			},
			next = "smith_crypt",
			canon = "new", src = "Owner's ruling, Dec 15 (the way in)",
		},
		smith_crypt = {
			speaker = "smith",
			text = "The way down is in the graveyard behind the lord's manor. The grate under the grave house is our work. "
				.. "The lord kept the key, so look in his house.",
			variants = {
				{ when = { notMarked = ROOMS }, text = "The lord wore the key. They carried him out to the graveyard behind his manor and built "
					.. "him a pyre, and nobody has had the heart to light it. Find him. Do that much for him, and take the key." },
			},
			effects = { { setFlag = "saw_smith" } },
			canon = "new", src = "Owner's ruling, Dec 15 (the way in); owner's battlemap, Dec 22 (graveyard behind the manor)",
		},

		-- The lord's manor ----------------------------------------------------------------------------
		mansion_enter = {
			speaker = "self",
			text = "The house has been shut for days, and it is warm. Light lies across the floor through the shutters, "
				.. "the colour of early morning. It is past midnight.",
			variants = {
				{ when = { notMarked = ROOMS }, text = "The lord's house is locked and dark, and its walls are warm to the hand. Behind it a path "
					.. "runs down to the graveyard." },
			},
			effects = { { setStage = { quest = Q, stage = "mansion" } } },
			canon = "derived", src = "VI Angels of Amaria (the signs: warmth in closed rooms, a morning light through shutters)",
		},
		mansion_box = {
			speaker = "self",
			text = "On the lord's desk, a small box lined with cloth, shaped to hold something the size of a hen's egg. "
				.. "It is empty. The cloth is still warm. Beside it lies an iron key with the Brannock mark.",
			variants = {
				{ when = { flag = "found_crypt_key" }, text = "On the lord's desk, a small box lined with cloth, shaped to hold "
					.. "something the size of a hen's egg. It is empty. The cloth is still warm." },
			},
			replies = {
				{ text = "Take the key.", when = { notFlag = "found_crypt_key" }, go = nil, effects = {
					{ setFlag = "found_crypt_key" }, { giveItem = "key_crypt_grate" }, { openDocument = "lords_ledger" },
				} },
				{ text = "Read the papers.", when = { flag = "found_crypt_key" }, go = nil, effects = { { openDocument = "lords_ledger" } } },
				{ text = "Leave it.", go = nil },
			},
			canon = "derived", src = "IX Hearthholm (the cursed crystal he found on the shore)",
		},
		grave_house = {
			speaker = "self",
			text = "Among the graves stands a small stone house. Inside, a stair goes down into the rock, and at its foot is an "
				.. "iron grate with the Brannock mark.",
			replies = {
				{ text = "Unlock the grate.", when = { flag = "found_crypt_key" }, go = nil, effects = {
					{ setStage = { quest = Q, stage = "crypt" } },
				} },
				{ text = "Leave it for now.", go = nil },
			},
			canon = "new", src = "Owner's ruling, Dec 15 (the way in); owner's battlemap, Dec 22 (graveyard behind the manor)",
		},

		-- The crypt -----------------------------------------------------------------------------------
		crypt_enter = {
			speaker = "self",
			text = "Old lords of the keep lie in niches along the walls, bones and dust. The newer dead were laid out on the "
				.. "floor, whole and unburned. The ground around them is soft and dark.",
			canon = "derived", src = "VI Corruption (after death: unburned flesh sours the ground it lies in)",
		},
		lord_body = {
			speaker = "self",
			text = "Lord Edmund Varrow, laid out in his best coat, unburned. His ring is still on his hand. It will not come "
				.. "off, and you understand it would be no use to you if it did.",
			next = "crypt_burned", -- played after the guardian falls (QuestFlow foe lord_guardian)
			canon = "derived", src = "X Ringbearers (the ring cannot be passed on or stolen to any use); IX Hearthholm",
		},
		crypt_burned = {
			speaker = "self",
			text = "The fire takes. The soft ground hisses and goes still. The undercroft stair is ahead.",
			effects = { { setFlag = "crypt_burned" }, { setStage = { quest = Q, stage = "household" } } },
			canon = "derived", src = "VI Corruption (confirm the burn)",
		},

		-- Outside, while the map has no rooms ---------------------------------------------------------
		lord_bier = {
			speaker = "self",
			text = "Lord Edmund Varrow lies under a white sheet, on a pyre nobody has lit. The ground around it is soft and warm. "
				.. "Under the sheet, he sits up.",
			replies = {
				{ text = "Draw your blade.", tag = "starts a fight", go = nil, effects = { { setStage = { quest = Q, stage = "crypt" } } } },
				{ text = "Step back.", go = nil },
			},
			canon = "derived", src = "VI Corruption (after death: the flesh stays hers after the heart stops)",
		},
		lord_pyre = {
			speaker = "self",
			text = "You light the pyre, and it burns tall and clean. The ground goes still. On a post beside it hang his coat, a small "
				.. "iron key, and some loose leaves from a ledger.",
			effects = { { setFlag = "crypt_burned" }, { openDocument = "lords_ledger" }, { setStage = { quest = Q, stage = "household" } } },
			canon = "derived", src = "VI Corruption (confirm the burn)",
		},
		side_door = {
			speaker = "self",
			text = "The key turns. Warm air comes out, and a light like early morning. Three people stand just inside, holding on to "
				.. "one another. Behind them, nobody else answers.",
			effects = { { setFlag = "side_door_open" } },
			canon = "derived", src = "VI Angels of Amaria (the signs)",
		},
		lady_comes_out = {
			speaker = "self",
			text = "The great gate opens by itself. Morning light falls across the steps. Lady Isolde walks out alone, smiling, and "
				.. "the gate shuts behind her.",
			canon = "derived", src = "VI Angels of Amaria (the signs); IX Hearthholm",
		},

		-- Lady Isolde -----------------------------------------------------------------------------
		lady_hello = {
			speaker = "lady",
			text = "You came alone, didn't you. Everyone off that Carriage comes alone. Nobody in this room will ever be "
				.. "alone again.",
			variants = {
				{ when = { notMarked = ROOMS }, text = "You came alone, didn't you. Everyone off that Carriage comes alone. Nobody behind this "
					.. "gate will ever be alone again." },
			},
			replies = {
				{ text = "Let them go.", go = "lady_go" },
				{ text = "Your husband is dead.", go = "lady_husband" },
				{ text = "Draw your blade.", tag = "starts a fight", go = nil, effects = { { setFlag = "lady_fight" } } },
			},
			canon = "derived", src = "IX Hearthholm; VI Angels of Amaria",
		},
		lady_go = {
			speaker = "lady",
			text = "Go where? Back to the green, to wait for help that can't come down the old road? They wanted something "
				.. "strong enough to keep them safe. I gave it to them.",
			next = "lady_hello",
			canon = "derived", src = "IX Hearthholm (what has happened)",
		},
		lady_husband = {
			speaker = "lady",
			text = "Edmund found her gift on the shore, and even with it in his hands he held himself apart. Twenty years "
				.. "he lived here and never loved it. I loved it enough for both of us.",
			next = "lady_hello",
			canon = "derived", src = "IX Hearthholm (what has happened)",
		},

		-- Aftermath -----------------------------------------------------------------------------------
		joe_after = {
			speaker = "joe",
			text = "Confirm the burn, they'd say at the Wall. We've done that. What's in the throne room isn't something "
				.. "we can burn, and it won't grow now. Nobody's left in there to join it.",
			next = "joe_after_2",
			canon = "derived", src = "VI Angels of Amaria (unmaking); X The Inquisition",
		},
		joe_after_2 = {
			speaker = "joe",
			text = "The Inquisition has to unmake it. That means the long road. North to Vessina Sangrata, then the golden road "
				.. "down to the Wall. I can't leave the village. You can.",
			replies = {
				{ text = "I'll carry word to the Wall.", tag = "starts a quest", go = nil, effects = {
					{ setStage = { quest = Q, stage = "aftermath" } },
					{ startQuest = "long_road_south" },
					{ reward = "sealed_keep_complete" },
				} },
				{ text = "Not yet.", go = nil },
			},
			canon = "derived", src = "IX Hearthholm (the broken pass); owner, Dec 22 (the course of the roads)",
		},
	},

	documents = {
		joes_notice = {
			id = "joes_notice",
			head = "A notice posted outside Joe's tavern",
			body = {
				"To any traveller reading this who is willing and able: the keep doors are sealed. The lord is dead. "
					.. "The lord's wife is responsible. There is, by every account I trust, an Angel of Amaria in the "
					.. "throne room, and the people we love are inside with it.",
				"I have held this village for as long as I am able. I cannot enter the keep alone. I will not order "
					.. "anyone here to follow me. If you are willing, find me at the tavern. The first cup is paid for.",
			},
			foot = "Joe. Posted three days before the carriage arrived",
			canon = "book", src = "IX Hearthholm (quoted whole)",
		},
		lords_ledger = {
			id = "lords_ledger",
			head = "Loose leaves in the lord's tax ledger",
			body = {
				"Taxes in. The Orchard council asks for the same figures as last year, in a different order.",
				"Found a crystal on the shore below the wharf. Clear as water and warm in the hand. Kept it.",
				"The dream again. Wings, and arms around me, and nobody asking anything of me ever again.",
				"She has come back. Twenty years, and she walks in as if she had stepped out for an hour. "
					.. "The household likes her better than they ever liked me.",
			},
			canon = "derived", src = "IX Hearthholm (what has happened): crystal on the shore, visions of an angel's embrace, estranged wife",
		},
	},
}

return quest
end
node("Q_SealedKeep", F6, "Data/orchard/Q_SealedKeep.lua")
MODS["Data/orchard/Q_SeamNotMined.lua"] = function(script)
--!strict
-- Purpose: questline "The seam not mined" (Astorre City at the foot of the Colum, levels 14-22): stages, NPCs,
--   dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Astorre City (the two thrones, the lift, beneath the city, the northern
-- terminus, the dragons); VIII The Dwarves of the Colum (the exiles' line, the songs); XI The dwarven agreement;
-- DM notes Astorre and the Dwarves of the Colum (a new mining guild does not know why a seam is left alone; the songs
-- below a certain depth; what lies behind the doors).
-- Canon guards: what became of the sealed dwarves is a DM truth and is NEVER said, hinted in words, or translated.
-- The player only hears a song nobody will translate and sees a silence played straight. The agreement's terms stay
-- unknown; only its effects are spoken. No dragon appears; the mountain only notices.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "seam_not_mined"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The seam not mined",
	region = "orchard.astorre",
	levels = { 14, 22 },
	summary = "A new mining guild in Astorre has found a rich seam the dwarves have never touched, and hires a "
		.. "Ringbearer to survey it because no dwarf will. The dwarves will not say why. The answer is an agreement with "
		.. "the elder dragons older than the comet, whose terms only the throne keeps; under it lies a silence nobody in "
		.. "the city will break. The player decides whether the guild breaks ground.",
	next = nil,

	stages = {
		{ id = "guild", title = "A rich seam", objective = "Hear out the mining guild in the human quarter.", canon = "book",
			src = "DM notes Astorre (a new mining guild does not know why the dwarves leave a seam alone)" },
		{ id = "survey", title = "The survey", objective = "Look at the seam above the dwarven terraces.", canon = "new" },
		{ id = "smith", title = "Ask a dwarf", objective = "Ask a dwarven smith why the seam is left alone.", canon = "derived",
			src = "VIII The Dwarves of the Colum (practical until someone asks about the doors)" },
		{ id = "library", title = "The royal library", objective = "Find someone who reads for the throne.", canon = "book",
			src = "IX Astorre City (the throne pays scholars who read from outside the seals)" },
		{ id = "choice", title = "Break ground or not", objective = "Tell the guild what you found.", canon = "new" },
		{ id = "after", title = "The lift at night", objective = "Astorre goes on. Listen to the lift.", canon = "book",
			src = "IX Astorre City (the lift's soft, regular sound at night)" },
	},

	npcs = {
		{ id = "tolliver", name = "Bram Tolliver", role = "Founded the Copper Plain mining guild", people = "Human",
			place = "astorre.lower_square", greeting = "tolliver_hello", canon = "new",
			src = "DM notes Astorre (a new mining guild)",
			notes = "Human, from the plain below. Honest, ambitious, a little proud of not being a dwarf. Not a villain." },
		{ id = "gunnhild", name = "Gunnhild Ashdelve", role = "Smith of the upper terraces", people = "Dwarf",
			place = "astorre.terraces", greeting = "gunnhild_hello", canon = "new",
			src = "IX Astorre City (forges not cold in a generation); VIII The Dwarves of the Colum",
			notes = "Practical, funny, generous with work. Goes silent at the doors. Never explains the silence." },
		{ id = "orrin", name = "Orrin Vael", role = "Reads for the throne", people = "Dwarf", place = "astorre.library",
			greeting = "orrin_hello", canon = "new", src = "IX Astorre City (the throne's scholars, mostly dwarves)",
			notes = "Has read the records behind the hidden wing. The look on his face is the only answer he gives." },
		{ id = "haggler", name = "An Aesir trader", role = "Down from the Fringe", people = "Aesir", place = "astorre.lower_square",
			greeting = "haggler_hello", canon = "derived", src = "IX Astorre City (the Aesir trade)",
			notes = "Haggling over the price of a new shoulder. Comic relief; respects anyone who has won a fight." },
	},

	dialogue = {
		tolliver_hello = {
			speaker = "tolliver",
			text = "A Ringbearer, good. There's a seam above the terraces richer than anything on the plain, and not one "
				.. "dwarf in this city will set a pick to it, or say why. I'll pay you to look at it.",
			replies = {
				{ text = "I'll look at it.", tag = "starts a quest", go = "tolliver_go",
					effects = { { startQuest = Q }, { setStage = { quest = Q, stage = "survey" } } } },
				{ text = "Why not a dwarf?", go = "tolliver_why" },
			},
			canon = "derived", src = "DM notes Astorre (the new mining guild does not know why)",
		},
		tolliver_why = {
			speaker = "tolliver",
			text = "Ask one. They're the most practical people on the continent, and they'll talk metal with you all night. "
				.. "Ask about that seam and they find something else to do.",
			next = "tolliver_hello",
			canon = "derived", src = "VIII The Dwarves of the Colum (practical until someone asks about the doors)",
		},
		tolliver_go = {
			speaker = "tolliver",
			text = "Take the lift up. Everyone does; it's half the city's income. The seam's past the last terrace, where "
				.. "the vents stop. You'll see the colour in the rock.",
			canon = "derived", src = "IX Astorre City (the lift, one of the few safe ways up the Colum)",
		},
		seam_look = {
			speaker = "self",
			text = "The ore runs bright through the rock, barely hidden. Old pick marks stop a hand's width short of it, "
				.. "all along the face, as if every miner here once agreed on the same line.",
			effects = { { setStage = { quest = Q, stage = "smith" } } },
			canon = "derived", src = "XI The dwarven agreement (the dwarves do not mine certain seams)",
		},
		gunnhild_hello = {
			speaker = "gunnhild",
			text = "Looking for work? I've always got work. Hold this. No, by the haft. There. What brings a Ringbearer "
				.. "up to the terraces?",
			variants = {
				{ when = { people = { "Dwarf" } }, text = "Kin of the Colum, welcome home. Looking for work? I've always got "
					.. "work. Hold this. No, by the haft. There. What brings you up to the terraces?" },
			},
			replies = {
				{ text = "The seam past the last terrace.", go = "gunnhild_seam", when = { stageAtLeast = { quest = Q, stage = "smith" } } },
				{ text = "Just looking at the forges.", go = "gunnhild_forges" },
			},
			canon = "derived", src = "IX Astorre City (dwarven smithing); owner's ruling (kin welcome kin)",
		},
		gunnhild_forges = {
			speaker = "gunnhild",
			text = "Not gone cold in a generation. The system's older than us, mind. Read the maker's marks closely and "
				.. "you'll see we inherited more than we invented. Don't tell the tourists.",
			canon = "book", src = "IX Astorre City (forge vents); VIII The Dwarves of the Colum (they inherited the mechanical system)",
		},
		gunnhild_seam = {
			speaker = "gunnhild",
			text = "That seam's not ours. There's an agreement with the ones up the mountain, older than the comet. We "
				.. "don't dig there, they don't close the passes. That's all a smith knows.",
			replies = {
				{ text = "Who made the agreement?", go = "gunnhild_who" },
				{ text = "And the doors under the city?", go = "gunnhild_doors" },
			},
			canon = "book", src = "XI The dwarven agreement (seams, passes, zones; terms not public)",
		},
		gunnhild_who = {
			speaker = "gunnhild",
			text = "The first of us, before the sky cracked. What they gave for it, nobody knows. The throne keeps the "
				.. "records. Try the library; ask for a reader, not a librarian.",
			effects = { { setStage = { quest = Q, stage = "library" } } },
			canon = "book", src = "XI The dwarven agreement (what the first dwarves gave, nobody knows; records in the sealed library)",
		},
		gunnhild_doors = {
			speaker = "gunnhild",
			text = "...",
			next = "gunnhild_doors_after",
			canon = "derived", src = "DM notes The Dwarves of the Colum (ask about the doors and the practicality ends; play the silence straight)",
		},
		gunnhild_doors_after = {
			speaker = "self",
			text = "She looks at the forge for a long moment, then goes back to work as if you had not spoken. You do not "
				.. "ask again.",
			effects = { { setFlag = "asked_about_doors" }, { setStage = { quest = Q, stage = "library" } } },
			canon = "derived", src = "DM notes The Dwarves of the Colum (the closest thing the city has to a wound)",
		},
		deep_song = {
			speaker = "self",
			effects = { { setFlag = "heard_deep_song" }, { openDocument = "song_fragment" } },
			text = "From a cellar that should not go this deep, a dwarf is singing, low, in a language older than the "
				.. "city. When you come closer, the song stops, and nobody is there.",
			canon = "book", src = "DM notes The Dwarves of the Colum (an old song only sung below a certain depth, overheard)",
		},
		orrin_hello = {
			speaker = "orrin",
			text = "A reader, you asked for. Yes. The throne pays a few of us to read what can be read from outside the "
				.. "seals: marker stones, inscriptions, the odd piece of metalwork. We list. We never publish.",
			replies = {
				{ text = "What does the agreement give the dragons?", go = "orrin_terms" },
				{ text = "What did you read about the halls?", go = "orrin_halls" },
			},
			canon = "book", src = "IX Astorre City (the throne's scholars; findings listed, never published)",
		},
		orrin_terms = {
			speaker = "orrin",
			text = "Its terms aren't public, and I won't make them so. Its effects are: seams, passes, zones. Break the "
				.. "first and you test the second. Tell your guildmaster that, in those words.",
			effects = { { setStage = { quest = Q, stage = "choice" } } },
			canon = "book", src = "XI The dwarven agreement (effects public, terms in the sealed library)",
		},
		orrin_halls = {
			speaker = "orrin",
			text = "...",
			next = "orrin_halls_after",
			canon = "book", src = "DM notes Astorre (the look that settles on the scholars' faces is what reading those records does)",
		},
		orrin_halls_after = {
			speaker = "self",
			text = "Whatever he has read, it has settled into his face and stayed there. He turns a page you cannot see "
				.. "and says, very gently, that you should ask about the agreement instead.",
			next = "orrin_hello",
			canon = "derived", src = "DM notes Astorre (the throne knows; its scholars wear what they read)",
			-- Canon guard: never say what is behind the doors. This is as close as the game goes.
		},
		tolliver_report = {
			speaker = "tolliver",
			text = "Well? Is it as rich as it looks?",
			replies = {
				{ text = "It's under an agreement with the dragons. Leave it.", go = "tolliver_leave",
					effects = { { setFlag = "seam_left" } } },
				{ text = "It's rich. Dig.", go = "tolliver_dig", effects = { { setFlag = "seam_dug" } } },
			},
			canon = "new",
		},
		tolliver_leave = {
			speaker = "tolliver",
			text = "Dragons. Right. I came up from the plain thinking dwarves were just stubborn. I'll draw the line where "
				.. "their pick marks stop. Here's your fee, and thank you for not letting me find out.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { reward = "seam_not_mined_complete" } },
			canon = "new",
		},
		tolliver_dig = {
			speaker = "tolliver",
			text = "Then we dig. Here's your fee. If the dwarves won't, the plain will.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { reward = "seam_not_mined_complete" } },
			next = "mountain_turns",
			canon = "new",
		},
		mountain_turns = {
			speaker = "self",
			text = "That night the lift runs late and nobody sleeps through it. High above the snowline, something very large "
				.. "has turned its head toward the city, and every dwarf in Astorre knows it.",
			canon = "derived", src = "XI The dwarven agreement (dragons do not refuse passage while the seams are left)",
			-- Consequence stays atmospheric until a dragon system exists; standing changes come from the reward.
		},
		tolliver_after = {
			speaker = "tolliver",
			text = "The guild's doing well enough on the plain. I keep a copy of your report on my desk.",
			variants = {
				{ when = { flag = "seam_dug" }, text = "The seam's paying. The dwarves won't drink with my crews, and the lift "
					.. "runs late most nights. I tell myself that's a coincidence." },
			},
			canon = "new",
		},
		haggler_hello = {
			speaker = "haggler",
			text = "Four ingots for a shoulder? I tore the last one off a frost troll myself. Look at the grain on that. "
				.. "You've fought something, Ringbearer. Tell this dwarf what a good shoulder is worth.",
			variants = {
				{ when = { people = { "Aesir" } }, text = "Kin! Down from the Fringe too? Tell this dwarf what a good shoulder "
					.. "is worth. Four ingots, he says. I tore the last one off a frost troll myself." },
			},
			canon = "derived", src = "IX Astorre City (the Aesir trade: haggling over the price of a new shoulder)",
		},
	},

	documents = {
		song_fragment = {
			id = "song_fragment",
			head = "Words you remember from a song in a cellar, in a language you do not speak",
			body = {
				"The tune went down, and down again, the way a stair does.",
				"One word came back many times. Nobody in Astorre will tell you what it means.",
			},
			canon = "derived", src = "VIII The Dwarves of the Colum (songs sung only below a certain depth, never translated)",
		},
	},
}

return quest
end
node("Q_SeamNotMined", F6, "Data/orchard/Q_SeamNotMined.lua")
MODS["Data/orchard/Q_SecondPour.lua"] = function(script)
--!strict
-- Purpose: questline "The second pour" (Brewham, the Orchard, levels 3-5): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Brewham; VII The Orchard and the Gilded Path (its upkeep; the tavern song);
-- IX Vessina Sangrata (humans in long debt to the houses; House Montefalcor); X The Viatics.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "second_pour"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The second pour",
	region = "orchard.brewham",
	levels = { 3, 5 },
	summary = "Brewham mistrusts strangers on principle and defends its neighbours at any cost. The night the player "
		.. "arrives, the tavern-keepers' road fund, which pays the Viatics to keep Brewham's stretch of the Path, is stolen, "
		.. "and the stranger is the first suspect. The thief is a neighbour in long debt to House Montefalcor. "
		.. "How the player handles it decides whether Brewham ever pours them a second glass.",
	next = { "thirty_names" },

	stages = {
		{ id = "first_pour", title = "The first pour", objective = "Take a drink at the Barley Mow.", canon = "derived",
			src = "IX Brewham (strangers mistrusted on principle)" },
		{ id = "fund_gone", title = "The fund", objective = "Answer Rosamund Hale.", canon = "derived",
			src = "IX Brewham (the tavern-keepers keep the road fund)" },
		{ id = "trail", title = "Wet barley", objective = "Find where the fund chest went.", canon = "new" },
		{ id = "debt", title = "In debt to the river", objective = "Speak to Wat Fenner.", canon = "derived",
			src = "IX Vessina Sangrata (humans employed by the houses, married into them, or in long debt to them)" },
		{ id = "factor", title = "The factor", objective = "Deal with House Montefalcor's factor.", canon = "derived",
			src = "IX Vessina Sangrata (House Montefalcor uses the people's affection ruthlessly)" },
		{ id = "choice", title = "Neighbours", objective = "Bring the fund back to the Barley Mow.", canon = "derived",
			src = "IX Brewham (neighbours defended at any cost)" },
		{ id = "second_pour", title = "The second pour", objective = "Drink with Brewham.", canon = "new" },
	},

	npcs = {
		{ id = "rosamund", name = "Rosamund Hale", role = "Keeps the Barley Mow; holds the road fund", people = "Human",
			place = "brewham.barley_mow", greeting = "rosa_hello", canon = "new", src = "IX Brewham (its tavern-keepers)",
			notes = "Among the richest commoners in the Orchard and does not look it. Mistrusts strangers on principle, "
				.. "not out of malice. Would burn the town down for a neighbour." },
		{ id = "wat", name = "Wat Fenner", role = "Brewer, third of his name", people = "Human", place = "brewham.fenner_maltings",
			greeting = "wat_hello", canon = "new", src = "IX Brewham; IX Vessina Sangrata (long debt to the houses)",
			notes = "His father borrowed from House Montefalcor's factor to rebuild after a bad harvest. The debt has grown "
				.. "every year since. Stole the fund to pay one instalment, meaning to put it back." },
		{ id = "corrado", name = "Corrado Vell", role = "Factor of House Montefalcor", people = "Human",
			place = "brewham.river_road_inn", greeting = "corrado_hello", canon = "new",
			src = "IX Vessina Sangrata (House Montefalcor: stewards of mortal labourers, best liked, ruthless with it)",
			notes = "A mortal employee of the house, polite, warm and exact. Never threatens. Never forgives a figure." },
		{ id = "ancel", name = "Brother Ancel Marsh", role = "Road priest of the Viaticum", people = "Human",
			place = "brewham.barley_mow", greeting = "ancel_brewham", canon = "new", src = "X The Viatics",
			notes = "Same NPC as in The road remembers. Never refuses a Brewham ale; nobody has ever written down why." },
	},

	dialogue = {
		rosa_hello = {
			speaker = "rosamund",
			text = "One cup. Strangers get one cup in Brewham, and they pay for it. Don't take it to heart. "
				.. "Nobody here trusts anyone they didn't grow up next to.",
			variants = {
				{ when = { flag = "brewham_friend" }, text = "Sit down, neighbour. You know where the second cask is." },
			},
			replies = {
				{ text = "Pay for the cup.", tag = "costs coin", go = "rosa_cup", effects = { { setStage = { quest = Q, stage = "fund_gone" } } } },
				{ text = "Why the mistrust?", go = "rosa_why" },
				{ text = "What's the second pour?", go = "rosa_second" },
			},
			canon = "derived", src = "IX Brewham (strangers mistrusted on principle)",
		},
		rosa_why = {
			speaker = "rosamund",
			text = "Because a stranger leaves. A neighbour stays and has to look you in the eye for forty years. "
				.. "We'll fight to the last for the ones who stay.",
			next = "rosa_hello",
			canon = "derived", src = "IX Brewham (famously bad-tempered and famously loyal)",
		},
		rosa_second = {
			speaker = "rosamund",
			text = "The second pour's for friends. You'll hear the song after it, if you ever hear it. Most strangers don't.",
			next = "rosa_hello",
			canon = "new", src = "VII (the Brewham tavern song, sung especially after the second pour)",
		},
		rosa_cup = {
			speaker = "rosamund",
			text = "Wait. The chest. The road fund chest was under this bar an hour ago. Every tavern in town paid into it. "
				.. "And you're the only face in here I don't know.",
			replies = {
				{ text = "I didn't take it. Let me find it.", go = "rosa_find" },
				{ text = "Search me if you like.", go = "rosa_search" },
			},
			canon = "derived", src = "IX Brewham (the tavern-keepers keep the fund that pays the Viatics)",
		},
		rosa_search = {
			speaker = "rosamund",
			text = "Hm. Nothing. That doesn't make you innocent, it makes you careful. Go on, then. Find it.",
			next = "rosa_find",
			canon = "new",
		},
		rosa_find = {
			speaker = "rosamund",
			text = "That fund keeps our stretch of the Path smooth. Miss a season and the coins wear dull, and then the road "
				.. "stops looking after us. Bring it back by morning.",
			effects = { { setStage = { quest = Q, stage = "trail" } } },
			canon = "derived", src = "VII (where the coins can no longer be felt, the protection has thinned)",
		},
		trail_barley = {
			speaker = "self",
			text = "Behind the Barley Mow, the mud holds a cart's track and a scatter of wet malted barley. "
				.. "It leads toward the maltings on the river road.",
			effects = { { setStage = { quest = Q, stage = "debt" } } },
			canon = "new",
		},

		wat_hello = {
			speaker = "wat",
			text = "You're the stranger from the Mow. I know why you're here. It's under the malt. All of it. "
				.. "I was going to put it back before anyone counted.",
			replies = {
				{ text = "Why take it?", go = "wat_why" },
				{ text = "Who do you owe?", go = "wat_who" },
				{ text = "Give it to me.", go = "wat_give" },
			},
			canon = "new",
		},
		wat_why = {
			speaker = "wat",
			text = "My father borrowed from the river after a black harvest. Twenty years I've paid, and it's bigger than "
				.. "when he signed. One payment's due at dawn. Miss it and they take the maltings.",
			next = "wat_hello",
			canon = "derived", src = "IX Vessina Sangrata (long debt; in Sangratan accounting the three are not exclusive)",
		},
		wat_who = {
			speaker = "wat",
			text = "House Montefalcor. They're the kind ones. Everyone says so. Their factor's at the river road inn, "
				.. "waiting for me.",
			next = "wat_hello",
			canon = "derived", src = "IX Vessina Sangrata (House Montefalcor, best liked by the human population)",
		},
		wat_give = {
			speaker = "wat",
			text = "Take it. Rosamund will have me out of Brewham. Unless... they'd never do that to a neighbour. "
				.. "Would they? I don't know any more.",
			effects = { { giveItem = "brewham_road_fund" }, { setStage = { quest = Q, stage = "factor" } } },
			canon = "new",
		},

		corrado_hello = {
			speaker = "corrado",
			text = "You're not Master Fenner. A friend of his? How good of you. The house is fond of Brewham. "
				.. "It's fond of everyone who owes it.",
			replies = {
				{ text = "How much does he owe?", go = "corrado_figure" },
				{ text = "Pay his instalment myself.", tag = "costs coin", go = "corrado_paid", effects = { { setFlag = "paid_wat_debt" } } },
				{ text = "Give him another season.", go = "corrado_season" },
			},
			canon = "derived", src = "IX Vessina Sangrata (House Montefalcor uses that affection ruthlessly)",
		},
		corrado_figure = {
			speaker = "corrado",
			text = "Less than his father borrowed, if you count in kindness. More, if you count in coin. "
				.. "The house counts in coin. It's how it stays kind.",
			next = "corrado_hello",
			canon = "new",
		},
		corrado_season = {
			speaker = "corrado",
			text = "A season can be arranged. Seasons are always arranged. The house will remember the favour, and so "
				.. "will Master Fenner, for a long time.",
			effects = { { setFlag = "wat_season" } },
			canon = "derived", src = "IX Vessina Sangrata (credit on terms that give long-term leverage)",
		},
		corrado_paid = {
			speaker = "corrado",
			text = "Settled, for this year. You'll find the house writes your name down beside his now. "
				.. "We keep good books.",
			canon = "new",
		},

		rosa_return = {
			speaker = "rosamund",
			text = "That's the chest. Every coin? Then who had it? Tell me, and Brewham deals with it.",
			replies = {
				{ text = "Wat Fenner took it. He owes House Montefalcor.", go = "rosa_named", effects = { { setFlag = "named_wat" } } },
				{ text = "I found it. Who took it doesn't matter now.", go = "rosa_unnamed", effects = { { setFlag = "shielded_wat" } } },
			},
			canon = "new",
		},
		rosa_named = {
			speaker = "rosamund",
			text = "Wat. Of course it's Wat. Fool. Why didn't he come to us? We'd have paid the river ourselves. "
				.. "Nobody takes a Brewham neighbour's maltings. Nobody.",
			next = "rosa_second_pour",
			canon = "derived", src = "IX Brewham (neighbours defended at any cost)",
		},
		rosa_unnamed = {
			speaker = "rosamund",
			text = "You know, and you won't say. Somebody's neighbour, then. That's the most Brewham thing a stranger's "
				.. "ever done in this room.",
			next = "rosa_second_pour",
			canon = "new",
		},
		rosa_second_pour = {
			speaker = "rosamund",
			text = "Sit down. No, not there. Here, by the cask. That's the second pour. Don't spill it; they'll sing.",
			effects = { { setFlag = "brewham_friend" }, { setStage = { quest = Q, stage = "second_pour" } }, { reward = "second_pour_complete" } },
			canon = "new",
		},

		ancel_brewham = {
			speaker = "ancel",
			text = "Brother Ancel, again. Yes, I'm drinking. The Order never refuses a Brewham ale. Nobody has written "
				.. "down why, and I'd thank you not to be the first.",
			canon = "book", src = "IX Brewham (by long arrangement the Viatics never refuse a Brewham ale; it is not written down)",
		},
	},

	documents = {
		fund_ledger = {
			id = "fund_ledger",
			head = "The road fund ledger, inside the chest lid",
			body = {
				"Barley Mow, two crowns. The Cooper's Rest, two crowns. Old Hob's, one crown and a cask. "
					.. "The Fennerhouse, one crown, owing.",
				"Paid to the Viaticum for the Brewham stretch, spring and autumn. Received with thanks, A. M.",
			},
			canon = "new", src = "IX Brewham (the fund that pays the Viatics to maintain their stretch)",
		},
		tavern_song = {
			id = "tavern_song",
			head = "The Brewham song, sung after the second pour",
			body = {
				"Step you light upon the gilded road, / step you light, the toll is owed. / Drop you copper, drop you gold, / "
					.. "the road remembers what is told.",
			},
			canon = "book", src = "VII The Orchard and the Gilded Path (a Brewham tavern song)",
		},
	},
}

return quest
end
node("Q_SecondPour", F6, "Data/orchard/Q_SecondPour.lua")
MODS["Data/orchard/Q_ThirtyNames.lua"] = function(script)
--!strict
-- Purpose: questline "Thirty names" (Auramvale, the Orchard, levels 5-10): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Auramvale (the two powers, the woman of thirty faces, the Arena, the Fey
-- Marketplace, the learned city); VIII The Changelings of Auramvale; VIII Tieflings and Aasimar; DM notes Auramvale.
-- Canon guard: the game never states that the three Mafia faces are one woman. Players may notice; NPCs never confirm.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "thirty_names"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "Thirty names",
	region = "orchard.auramvale",
	levels = { 5, 10 },
	summary = "Auramvale runs on two powers: the Merchant's Guild, led by a tiefling Ringbearer who treats her office as "
		.. "a divine appointment, and the Mafia, which does not exist on paper. The Guild Mistress asks a fellow Ringbearer "
		.. "to expose a smuggler; the player befriends a laundress, crosses a fence and is hunted by a scrivener, never "
		.. "told they are one woman. A quarrel over the river warehouses goes to the Arena, where the result was agreed "
		.. "the night before, and the only way to learn the truth of it is sold in the Fey Marketplace.",
	next = { "long_road_south" },

	stages = {
		{ id = "licence", title = "A licence", objective = "Answer the Guild Mistress's summons.", canon = "derived", src = "IX Auramvale (the two powers)" },
		{ id = "faces", title = "Three faces", objective = "Find who moves the smuggled cargo.", canon = "derived",
			src = "IX Auramvale (the woman of thirty faces); DM notes (befriend one, cross another, be hunted by a third)" },
		{ id = "market", title = "Signs in the cellar", objective = "Find the Fey Marketplace.", canon = "book", src = "IX Auramvale (the Fey Marketplace)" },
		{ id = "arena", title = "Agreed last night", objective = "Fight in the Arena for the river warehouses.", canon = "book",
			src = "IX Auramvale (the Arena); DM notes (a bout is a contract being signed)" },
		{ id = "hunted", title = "The scrivener", objective = "Survive Sister Ottilie's hunters.", canon = "derived", src = "DM notes Auramvale" },
		{ id = "settled", title = "Two-tiered governance", objective = "Report to the Guild Mistress.", canon = "derived", src = "IX Auramvale" },
	},

	npcs = {
		{ id = "mistress", name = "Marisol Vey, the Guild Mistress", role = "Head of the Merchant's Guild; Ringbearer",
			people = "Tiefling", place = "auramvale.guildhall", greeting = "vey_hello", canon = "derived",
			src = "IX Auramvale (a tiefling Ringbearer of considerable power, who treats the office as a divine appointment)",
			notes = "Name is new. Another Ringbearer: she came off the Carriage once too and rose high. Sees the player as "
				.. "a fellow appointee and expects them to see it the same way. Her mark was taken for corruption by "
				.. "the clergy in her first year; the Naturalist Society took her side." },
		{ id = "bettine", name = "Nonna Bettine", role = "Laundress of the Copper Steps", people = "Human",
			place = "auramvale.copper_steps", greeting = "bettine_hello", canon = "derived",
			src = "IX Auramvale (each identity with its own name, trade, friends and family)",
			notes = "SECRET: a Changeling, one of the thirty. The face the player befriends. Warm, nosy, feeds everyone." },
		{ id = "lucan", name = "Lucan Dray", role = "Fence on the river wharves", people = "Human",
			place = "auramvale.river_wharves", greeting = "lucan_hello", canon = "derived", src = "IX Auramvale; DM notes",
			notes = "SECRET: a Changeling, one of the thirty. The face the player crosses for the Guild. Shares one turn of phrase with Bettine "
				.. "('mind the step, love'); that is the only tell." },
		{ id = "ottilie", name = "Sister Ottilie", role = "Copyist at the Scriveners' Hall", people = "Human",
			place = "auramvale.scriveners_hall", greeting = "ottilie_hello", canon = "derived", src = "IX Auramvale; DM notes",
			notes = "SECRET: a Changeling, one of the thirty. The face that hunts the player after Lucan is exposed. Same turn of phrase." },
		{ id = "champion", name = "Brannagh the Wall", role = "Mafia champion in the Arena", people = "Orc",
			place = "auramvale.arena", greeting = "brannagh_hello", canon = "new", src = "IX Auramvale (the Mafia may field champions)",
			notes = "An orc of the Middle Cast with flashes of other lives in other arenas. Fights honestly inside an "
				.. "agreed result." },
		{ id = "stallkeeper", name = "The woman with the birds", role = "Keeps a stall in the Fey Marketplace", people = "Unknown",
			place = "auramvale.fey_market", greeting = "fey_hello", canon = "derived",
			src = "IX Auramvale (birds that speak in borrowed voices; the price is not always money)" },
	},

	dialogue = {
		vey_hello = {
			speaker = "mistress",
			effects = { { openDocument = "licence" } },
			text = "Another one off the Carriage. Sit. We were both appointed, you and I, and the god of the road does not "
				.. "appoint idly. I have work worthy of that.",
			variants = {
				{ when = { people = { "Tiefling" } }, text = "Another one off the Carriage, and marked like me. Sit. "
					.. "They'll tell you your mark is the Valley's. It isn't. I have the Society's papers to prove it. Now, to work." },
			},
			replies = {
				{ text = "What work?", go = "vey_work" },
				{ text = "Who runs this city?", go = "vey_city" },
				{ text = "Appointed? It felt like dying.", go = "vey_dying" },
			},
			canon = "derived", src = "IX Auramvale; X Ringbearers; VIII Tieflings and Aasimar",
		},
		vey_city = {
			speaker = "mistress",
			text = "The Guild, on paper. Licences, standards, the watch. There is also a Mafia, which does not exist. "
				.. "The generous call it two-tiered governance.",
			next = "vey_hello",
			canon = "book", src = "IX Auramvale (the two powers)",
		},
		vey_dying = {
			speaker = "mistress",
			text = "It was. And then it wasn't, and here we are, with rings. Most of us understand within the hour that "
				.. "we can't go home. The useful ones decide within the week what to do instead.",
			next = "vey_hello",
			canon = "derived", src = "X Ringbearers and the Carriage",
		},
		vey_work = {
			speaker = "mistress",
			text = "Unlicensed cargo leaves the river wharves every third night. Find who moves it. Bring me a name I can "
				.. "take to the Arena, not one I have to bury.",
			replies = {
				{ text = "I'll find them.", tag = "starts a quest", go = nil, effects = { { setStage = { quest = Q, stage = "faces" } } } },
			},
			canon = "derived", src = "IX Auramvale (serious quarrels are settled in the Arena)",
		},

		bettine_hello = {
			speaker = "bettine",
			text = "You look half starved, love. Sit on the step, mind the step, and eat. Nobody asks questions on an "
				.. "empty stomach in my yard.",
			replies = {
				{ text = "Thank you. Do you know the wharves?", go = "bettine_wharves" },
				{ text = "Who are you?", go = "bettine_who" },
			},
			canon = "derived", src = "IX Auramvale (identities with their own trades, friends and family)",
		},
		bettine_who = {
			speaker = "bettine",
			text = "Bettine. Forty years on the Copper Steps. Washed half this street's shirts and buried a husband. "
				.. "Or two. You lose count.",
			next = "bettine_hello",
			canon = "new",
		},
		bettine_wharves = {
			speaker = "bettine",
			text = "Everyone knows the wharves. Ask for Lucan Dray if you want something moved. Don't tell him Bettine "
				.. "sent you. Don't tell anyone anything, love. It's a habit worth having.",
			effects = { { setFlag = "met_bettine" } },
			canon = "new",
		},
		lucan_hello = {
			speaker = "lucan",
			text = "Mind the step, love. Wharf boards are rotten. You're the Guild's new Ringbearer. "
				.. "Funny. You don't look like a licence.",
			replies = {
				{ text = "I'm looking for whoever moves cargo at night.", go = "lucan_cargo" },
				{ text = "Have we met?", go = "lucan_met" },
			},
			canon = "new",
		},
		lucan_met = {
			speaker = "lucan",
			text = "Everyone's met everyone in Auramvale. Three million people and one street, really.",
			next = "lucan_hello",
			canon = "new",
		},
		lucan_cargo = {
			speaker = "lucan",
			text = "Then you've found him, and now you have a choice. Walk away and we're friends. Walk to the Guild and "
				.. "we'll meet again, in front of a crowd.",
			replies = {
				{ text = "Walk away.", go = nil, effects = { { setFlag = "spared_lucan" } } },
				{ text = "Take his name to the Guild.", go = nil, effects = { { setFlag = "named_lucan" }, { setStage = { quest = Q, stage = "market" } } } },
			},
			canon = "derived", src = "IX Auramvale (the Arena settles Guild and Mafia quarrels)",
		},

		fey_signs = {
			speaker = "self",
			text = "Chalk on a bathhouse door: a bird with a key in its beak. Below it, steps you're sure weren't there "
				.. "yesterday, going down into warm, lamplit noise.",
			canon = "derived", src = "IX Auramvale (only those who can read the signs find it; certain bathhouse cellars)",
		},
		fey_hello = {
			speaker = "stallkeeper",
			text = "You want to know what tomorrow's bout will say. My bird heard it agreed last night. It will tell you, "
				.. "in his voice. The price isn't coin.",
			replies = {
				{ text = "What is the price?", go = "fey_price" },
				{ text = "Let the bird speak.", go = "fey_bird", effects = { { setFlag = "fey_paid_memory" } } },
				{ text = "No thank you.", go = nil },
			},
			canon = "derived", src = "IX Auramvale (birds that speak in borrowed voices; buyers who leave without realising they paid)",
		},
		fey_price = {
			speaker = "stallkeeper",
			text = "You'll hardly notice it. Most don't.",
			next = "fey_hello",
			canon = "derived", src = "IX Auramvale (some buyers leave without realising they have paid)",
		},
		fey_bird = {
			speaker = "self",
			text = "The bird speaks in Lucan Dray's voice: 'The Guild's Ringbearer goes down in the third.' "
				.. "Walking out, you try to recall the laundress's name, and can't.",
			-- Server: hides Bettine's name in the player's UI (shows "the laundress") until restored by a later quest.
			canon = "derived", src = "IX Auramvale (the Fey Marketplace takes prices that are not money)",
		},

		brannagh_hello = {
			speaker = "champion",
			text = "Third round, you go down. That's the contract. I'll make it look honest, and I'll not hurt you more than "
				.. "the crowd needs. I've done this in other lives. I think.",
			replies = {
				{ text = "Agreed. Third round.", go = nil, effects = { { setFlag = "arena_throw" } } },
				{ text = "I fight to win.", tag = "starts a fight", go = nil, effects = { { setFlag = "arena_win" } } },
			},
			canon = "derived", src = "IX Auramvale (outcomes agreed the night before); X The Orcs (flashes of past lives)",
		},
		arena_after_throw = {
			speaker = "mistress",
			text = "You lost exactly when you were meant to. The warehouses go to them for a season, and the Guild owes "
				.. "you. A contract signed in blood is still a contract.",
			effects = { { setStage = { quest = Q, stage = "hunted" } } },
			canon = "derived", src = "IX Auramvale (both sides honour the result; its decisions hold)",
		},
		arena_after_win = {
			speaker = "mistress",
			text = "You won. The crowd loved it. Both sides will honour it, because they must, and neither will forgive "
				.. "it. You'll be watched now, by people who don't exist.",
			effects = { { setStage = { quest = Q, stage = "hunted" } } },
			canon = "derived", src = "IX Auramvale (both sides honour the result of every bout)",
		},
		ottilie_hello = {
			speaker = "ottilie",
			text = "Mind the step. Scriveners' Hall floors are polished for a reason. I've copied your name into three "
				.. "ledgers this week. Two of them you'd rather not be in.",
			replies = {
				{ text = "Who sent you?", go = "ottilie_sent" },
				{ text = "Strike my name out.", tag = "costs coin", go = "ottilie_strike", effects = { { setFlag = "ottilie_paid" } } },
			},
			canon = "new",
		},
		ottilie_sent = {
			speaker = "ottilie",
			text = "Nobody sends me. I'm a copyist. I copy what's true. Lucan was a friend of a friend. "
				.. "Watch the alleys after dark, Ringbearer.",
			effects = { { setFlag = "ottilie_hunt" } },
			canon = "new",
		},
		ottilie_strike = {
			speaker = "ottilie",
			text = "Struck. Ink is cheap; remembering costs more. Somebody always remembers.",
			canon = "new",
		},
		vey_done = {
			speaker = "mistress",
			text = "Two-tiered governance. You've seen the whole of it now, or as much as anyone sees. Go south if you must. "
				.. "Auramvale will remember which tier you stood in.",
			effects = { { setStage = { quest = Q, stage = "settled" } }, { reward = "thirty_names_complete" } },
			canon = "derived", src = "IX Auramvale",
		},
	},

	documents = {
		licence = {
			id = "licence",
			head = "A Guild licence, made out in the copyists' standard form",
			body = {
				"The bearer is licensed by the Merchant's Guild of Auramvale to buy, sell and carry goods within the city "
					.. "and on the four roads, under the Guild's standards and the Guild's protection.",
			},
			foot = "Sealed at the Guildhall; copied at the Scriveners' Hall",
			canon = "derived", src = "IX Auramvale (the Guild issues licences; the Scriveners' Hall sets the standard forms)",
		},
	},
}

return quest
end
node("Q_ThirtyNames", F6, "Data/orchard/Q_ThirtyNames.lua")
local F7 = node("systems", F1, nil)
MODS["Data/systems/SecondLife.lua"] = function(script)
--!strict
-- Purpose: lore data for undeath through the Contract of Second Life: how a raising goes, the term of service by people,
-- what undeath gives and takes. Names and wording only; every number (term lengths, odds, bonuses) lives in the future
-- SecondLifeService config, never here.
-- Dependencies: none (pure data). Read by a future SecondLifeService on the server.
-- Public API: returns { contract, grades, termByPeople, boons, costs, lines }.
-- Source: Elysium, The First Sourcebook: X The Contract of Second Life; IX The City of Kairos; IX Siren's End;
-- II Kairos; DM notes for each. canon: "book" | "derived" (book facts, game wording) | "new" (needs owner OK).

type Canon = "book" | "derived" | "new"

local contract = {
	name = "The Contract of Second Life",
	byname = "the Kairos contract",
	offeredAt = "kairos.outer_ring",       -- every visitor is offered it before nightfall (needs the fog to part)
	alsoBy = { "bloc:sirens_end" },        -- Titan-house members dying at sea or on duty are covered by their house's contract
	voidable = false,                      -- there is no clause for voiding; the Alabaster Arbiter saw to that
	canon = "book",
	src = "X The Contract of Second Life; IX The City of Kairos (the manners); IX Siren's End (the Kairos contract)",
}

-- How complete a raising is. The service rolls one when the network collects a body; the body's state
-- (limbs lost, burned, long unrecovered) weights the roll. Odds live in config.
local grades = {
	{ id = "style", name = "A matter of style", canon = "book",
		text = "You are wholly yourself. The difference between living and undead, you find, is a matter of style.",
		src = "X The Contract (the most complete raisings)" },
	{ id = "slow", name = "Slow to feel", canon = "book",
		text = "You are plainly yourself. Months later you notice that one feeling comes slowly now.",
		src = "X The Contract (certain feelings come slowly)" },
	{ id = "gone", name = "A feeling gone", canon = "book",
		text = "You are plainly yourself, except that one feeling no longer comes at all.",
		src = "X The Contract (or not at all); DM notes (a certain feeling no longer comes)" },
	{ id = "botched", name = "Botched", canon = "derived",
		text = "The raising went wrong. Kairos's physicians put in what was missing. Your family would not know you.",
		src = "IX The City of Kairos (the Heartless Commander, left by a botched raising with a mechanical heart)" },
}

-- The term of service "scaled to how hard the raising was and to how their people feel the passing of time".
-- The book gives only human, elven and Aesir as differing; the other weights are proposals (canon = "new").
-- weight 1 = the human term. A long-lived people counts a decade as less, so owes more of them.
local termByPeople = {
	Human = { weight = 1, canon = "book" },
	HighElf = { weight = 3, canon = "derived", note = "An elven decade is counted differently (book); size is a proposal" },
	SwampbornElf = { weight = 3, canon = "derived", note = "As the High Elves" },
	Aesir = { weight = 2, canon = "derived", note = "An Aesir decade is counted differently again (book); size is a proposal" },
	Vanir = { weight = 2, canon = "new", note = "Made people like the Aesir" },
	Dwarf = { weight = 2, canon = "new" },
	Werewolf = { weight = 1, canon = "new" },
	Tiefling = { weight = 1, canon = "new" },
	Orc = { weight = 1, canon = "new", note = "Owner, Dec 15: raising stops the orc's rebirth cycle until the undeath wears off; "
		.. "then the soul goes on to its next rebirth" },
	Vampire = { weight = 2, canon = "new", note = "Owner, Dec 15: vampirism is a cursed undeath. Proposal: a vampire's raising "
		.. "is easier (the curse has done half the work), so better grades are likelier and the term is not lengthened by difficulty" },
}

-- What undeath gives. Each one grows from a book fact; the game effect is a proposal.
local boons = {
	{ id = "kept", name = "Kept", canon = "derived", effect = "The character survives what would have ended it",
		src = "X The Contract (raising gives back awareness, memory and personality)" },
	{ id = "citizen", name = "Citizen of Kairos", canon = "book", effect = "Once the term is served: full freedom and citizenship; Spire standing never falls below Citizen",
		src = "X The Contract (ends in full freedom and citizenship)" },
	{ id = "grafts", name = "Third Ring grafts", canon = "derived", effect = "Undead bodies take Third Ring enhancements and prosthetics the living cannot",
		src = "IX The City of Kairos (shops of bodily enhancement, prosthetic ateliers)" },
	{ id = "dulled", name = "Dulled wanting", canon = "derived", effect = "Slow or lost feelings make Amaria's corruption and Deimos's fear grip less",
		src = "VI Corruption (it grows a person's desire); X The Three Cults of Deimos; X The Contract (feelings come slowly)" },
	{ id = "continuous", name = "The continuous dead", canon = "book", effect = "Siren's End treats the raised as ordinary; Titan houses will take an undead captain",
		src = "IX Siren's End (the continuous dead)" },
	{ id = "extension", name = "Extension", canon = "book", effect = "Undeath wears off in time; further extensions, bought at great cost, "
		.. "hold it and can buy back a second death",
		src = "IX The City of Kairos (money pays for further extensions)" },
}

-- What it costs.
local costs = {
	{ id = "wears_off", name = "It wears off", canon = "derived", effect = "Undeath lasts a span (config); unextended, it ends and so does the character. "
		.. "An orc's soul then returns to its rebirth cycle (owner, Dec 15)",
		src = "IX The City of Kairos (money pays for further extensions); owner's ruling on orcs" },
	{ id = "term", name = "The term", canon = "book", effect = "Service to the Spire before freedom: contracts the Spire assigns",
		src = "X The Contract (a term of service)" },
	{ id = "no_void", name = "No clause for voiding", canon = "book", effect = "Signing is permanent; the flag never clears",
		src = "X The Contract (the missing clause)" },
	{ id = "hounds", name = "The Hounds", canon = "derived", effect = "Fleeing the term flags the player for Houndmaster contracts (PvP faction mission)",
		src = "IX The City of Kairos (Hounds built for tracking)" },
	{ id = "hollow", name = "What does not come back", canon = "book", effect = "Grades below 'A matter of style' remove or slow one feeling: fewer feeling-driven boons and patrons",
		src = "X The Contract; XI The Devils and Angels (patrons feed on feeling)" },
	{ id = "manners", name = "The manners", canon = "book", effect = "Breaking the three manners as a citizen costs far more than as a visitor",
		src = "IX The City of Kairos (the manners)" },
	{ id = "stares", name = "A fairy tale walking", canon = "derived", effect = "Outside Kairos and Siren's End most people think the city a fairy tale; some NPCs react to the raised",
		src = "IX The City of Kairos (most of the world thinks it a fairy tale)" },
}

-- Dialogue and documents in the world's voice.
local lines = {
	welcome = { speaker = "clerk", canon = "book", src = "II Kairos (the citizen's welcome)",
		text = "You have come a long way. The fog parts for those the Lord wishes to receive, and the fog has parted for you. Welcome." },
	offer = { speaker = "clerk", canon = "derived", src = "X The Contract; IX The City of Kairos",
		text = "Before nightfall you are offered the Contract of Second Life. Accept or decline; neither answer changes how we receive you." },
	offer_reply_ask_void = { speaker = "clerk", canon = "derived", src = "X The Contract (the missing clause)",
		text = "Voiding? There is no clause for it. The Arbiter judged the first draft himself. He has never said why." },
	wake = { speaker = "self", canon = "derived", src = "X The Contract; IX The City of Kairos (the Second Ring)",
		text = "You wake in a narrow room in the Second Ring, cold to your own touch, with a term of service written in a hand you do not know." },
	sirens_plate = { speaker = "document", canon = "book", src = "IX Siren's End (Captain Veranth Levithar's letter)",
		text = "Either way, I will be at the next family dinner. Set my plate. Pour me a glass." },
}

return { contract = contract, grades = grades, termByPeople = termByPeople, boons = boons, costs = costs, lines = lines }
end
node("SecondLife", F7, "Data/systems/SecondLife.lua")
MODS["LoreConditions.lua"] = function(script)
--!strict
-- Purpose: checks lore conditions (quest stages, flags, people, standing) against one character's lore state.
-- Dependencies: none at run time; the caller passes a context (state, people, stage order, standing tier).
-- Public API: LoreConditions.eval(cond, ctx) -> boolean; LoreConditions.stageIndex(ctx, quest, stage) -> number?;
--   LoreConditions.peopleOf(raceId) -> lore people name. Used by the server (truth) and the client (barks only).

local M = {}

type QuestState = { s: string, d: boolean? }
type State = { q: { [string]: QuestState }, f: { [string]: boolean }, r: { [string]: number }? }
type Context = {
	state: State,
	people: string?,                                   -- lore people name of the character (Human, SwampbornElf ...)
	order: { [string]: { [string]: number } },         -- quest id -> stage id -> index
	tier: ((faction: string) -> number)?,              -- standing tier 1..6 of a faction
	marked: { [string]: boolean }?,                    -- place ids the map marks itself (what the world holds by now)
}

-- RaceData ids that the lore spells differently
local LORE_PEOPLE: { [string]: string } = { WoodElf = "SwampbornElf" }

function M.peopleOf(raceId: string?): string?
	if raceId == nil then
		return nil
	end
	return LORE_PEOPLE[raceId] or raceId
end

function M.stageIndex(ctx: Context, quest: string, stage: string): number?
	local order = ctx.order[quest]
	return order and order[stage]
end

-- index of the character's current stage in a quest, or nil when it has not started
local function current(ctx: Context, quest: string): number?
	local q = ctx.state.q[quest]
	if not q then
		return nil
	end
	return M.stageIndex(ctx, quest, q.s)
end

local function stageCheck(ctx: Context, spec: any, kind: string): boolean
	if type(spec) ~= "table" or type(spec.quest) ~= "string" or type(spec.stage) ~= "string" then
		return false
	end
	local want = M.stageIndex(ctx, spec.quest, spec.stage)
	if want == nil then
		return false
	end
	local now = current(ctx, spec.quest)
	if kind == "is" then
		return now == want
	elseif kind == "atLeast" then
		return now ~= nil and now >= want
	end
	return now == nil or now < want -- "before"
end

function M.eval(cond: any, ctx: Context): boolean
	if cond == nil then
		return true
	end
	if type(cond) ~= "table" then
		return false
	end
	local flags = ctx.state.f
	if cond.flag ~= nil and not flags[cond.flag] then
		return false
	end
	if cond.notFlag ~= nil and flags[cond.notFlag] then
		return false
	end
	if cond.flags then
		for _, f in ipairs(cond.flags) do
			if not flags[f] then
				return false
			end
		end
	end
	if cond.anyFlag then
		local found = false
		for _, f in ipairs(cond.anyFlag) do
			if flags[f] then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	if cond.stageIs ~= nil and not stageCheck(ctx, cond.stageIs, "is") then
		return false
	end
	if cond.stageAtLeast ~= nil and not stageCheck(ctx, cond.stageAtLeast, "atLeast") then
		return false
	end
	if cond.stageBefore ~= nil and not stageCheck(ctx, cond.stageBefore, "before") then
		return false
	end
	-- a place id the map has a marker for, so text and routes change over together with the map
	if cond.marked ~= nil and not (ctx.marked and ctx.marked[cond.marked]) then
		return false
	end
	if cond.notMarked ~= nil and ctx.marked and ctx.marked[cond.notMarked] then
		return false
	end
	if cond.questDone ~= nil then
		local q = ctx.state.q[cond.questDone]
		if not (q and q.d) then
			return false
		end
	end
	if cond.people ~= nil then
		local found = false
		for _, p in ipairs(cond.people) do
			if p == ctx.people then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	if cond.repAtLeast ~= nil then
		local spec = cond.repAtLeast
		if not (ctx.tier and type(spec) == "table" and ctx.tier(spec.faction) >= (spec.tier or 99)) then
			return false
		end
	end
	if cond.any ~= nil then
		local found = false
		for _, sub in ipairs(cond.any) do
			if M.eval(sub, ctx) then
				found = true
				break
			end
		end
		if not found then
			return false
		end
	end
	return true
end

return M
end
node("LoreConditions", ROOT, "LoreConditions.lua")
MODS["LoreConfig.lua"] = function(script)
--!strict
-- Purpose: the server's numbers and switches of the lore systems: NPCs, talking, quests, standing (reputation), rewards.
-- Dependencies: none. Lives in ServerStorage.Lore (rewards name story turns). What the screen needs is in LoreUiConfig.
-- Public API: returns the config table. Systems read it; nothing writes it at run time.

local C = {}

-- Talking to NPCs ------------------------------------------------------------------------------------------
C.Talk = {
	PromptRange = 9, -- studs: ProximityPrompt MaxActivationDistance on an NPC or object
	Range = 14, -- studs: the server ends a talk once the player walks further than this from the speaker
	RequestGap = 0.2, -- seconds between two requests from one player (rate limit)
	TurnToFace = true, -- the NPC turns to the player who is talking to it
	Key = Enum.KeyCode.E, -- ProximityPrompt key (gamepad: ButtonX)
	MaxReplies = 4, -- design system: four replies at most
	NothingToSay = "%s has nothing to say to you now.", -- interface voice, when no node applies
}

-- NPCs in the world ------------------------------------------------------------------------------------------
C.Npc = {
	Folder = "LoreNpcs", -- Workspace folder of spawned NPCs (ModelStreamingMode Atomic per model)
	SpawnPerTick = 2, -- NPC rigs built per tick at start-up (each costs a description load)
	TickSeconds = 0.4,
	GroundRayUp = 12, -- studs above the planned spot the ground ray starts (low: the Hearthholm marker sits under the Rise's overhang)
	ExactRayUp = 2, -- the same for a place the map marks itself: under a ceiling the ray must not start above it
	GroundRayDown = 120,
	PostTag = "NpcPost", -- CollectionService tag on a hand-placed Part; attribute NpcId names the NPC it places
	RetryAnchorSeconds = 20, -- the map streams and loads late: missing anchors are tried again this often
	RetryAnchorTimes = 6,
}

-- Scenes, objects and quest foes ------------------------------------------------------------------------------
C.World = {
	CheckHz = 1, -- server checks scenes and foe triggers this often (one throttled Heartbeat; no Scheduler exists)
	SceneRadius = 18, -- default studs round a scene's place
	FoeTriggerRange = 40, -- a quest foe appears when an eligible player comes this close to its place
	FoeCreditRange = 60, -- eligible players this close when it falls share the win
	FoeDespawnSeconds = 180, -- a quest foe with no eligible player in range goes away after this long
	FoeStuckSeconds = 6, -- a foe walking in from afar that has stood still this long, nobody near, is set down at its place
	FoeStuckClear = 40, -- "nobody near": no player within this many studs of it
	FoeArrived = 8, -- this close to its place it has arrived
	CreatureLinger = 9, -- seconds a beaten creature stays, to let its sleeper go; NpcService then removes it
	-- body a blade can hit, in studs around the root (CombatServer SpawnDummy `hit`): a guess until the model is measured
	CreatureHit = {
		FieldKeeper = { radius = 1.8, below = 2.7, above = 5.2, back = 0.8 },
	},
	FoeMode = "bandit", -- CombatServer SpawnDummy mode for quest foes (attacks players who come near)
	FoeWeapon = "Sword",
}

-- Quests ------------------------------------------------------------------------------------------------------
C.Quest = {
	-- what a new character starts with: the Carriage, then Hearthholm
	Start = { { quest = "sealed_keep", stage = "carriage", play = "carriage_wake" } },
	-- startQuest ids that name a thread, not a questline: they start the listed questline (or only set the flag)
	Aliases = {
		long_road_south = { quest = "road_remembers" }, -- the main thread south runs through arcs 2, 4, 6 and 7
		viatic_novice = { flag = "viatic_novice" }, -- the novice questline is not written yet
	},
	-- giveItem ids in the quest data -> ItemData ids (LoreItems); false = the game already gives it
	ItemAliases = {
		ring_of_potential = false, -- the Ringbearer Ring is worn from creation (EquipmentData Ring1)
		key_crypt_grate = "CryptGrateKey",
		brewham_road_fund = "RoadFundChest",
		reserve_store_chit = "ReserveStoreChit",
		reservoir_component = "ReservoirComponent",
	},
	MaxFlags = 600, -- cap per character (saves stay small); oldest auto flags (talked_, scene_) go first
	TalkedFlagPrefix = "talked_", -- set when a talk with an NPC starts, for rules and greetings
	SceneFlagPrefix = "scene_", -- set when a scene has played for this character
	RuleFlagPrefix = "rule_", -- set when a one-time rule has fired
}

-- Standing (reputation) ----------------------------------------------------------------------------------------
-- Points per faction. Tier i holds from Thresholds[i]; the ladders in Factions.lua name the six tiers
-- (index 3 is neutral). A faction's start offset moves a new character to the middle of that tier.
C.Rep = {
	Thresholds = { -math.huge, -1000, -200, 300, 1200, 3000 },
	TierStart = { -1500, -600, 0, 600, 1800, 3500 },
	Min = -3000,
	Max = 5000,
	-- standing gained or lost with one faction moves its relations by these shares (one step, no chains)
	Ripple = { ally = 0.25, rival = -0.15, enemy = -0.3, owes = 0.1 },
	-- swearing to a faction (one per bloc): needed for faction missions, PvP missions included
	SwearTier = 4,
	SwearCooldownHours = 72, -- before a character may swear to another faction of the same bloc
	UnswearPenalty = 400, -- points lost with the faction one leaves
	ShowHiddenAt = 1, -- a hidden faction is listed once its points differ from the start by at least this
}

-- Face items (FaceItems ids) a faction gives once a character stands this high with it: tier = index in the faction's ladder.
C.FaceRewards = {
	brewham = { tier = 4, item = "HopSprig" },
	beleth_tribes = { tier = 4, item = "TrophyTooth" },
	babili = { tier = 4, item = "TabletBand" },
	astorre = { tier = 4, item = "ForgeGoggles" },
	ashenfell = { tier = 4, item = "BreathCloth" },
	university = { tier = 4, item = "Loupe" },
	h_levithar = { tier = 4, item = "TideChain" }, -- the house whose long routes pass Thalassys
	guild = { tier = 5, item = "MendedMask" },
	third_ring = { tier = 5, item = "PhysicianMask" },
	paladins = { tier = 5, item = "WallGuard" },
	h_sangiovessa = { tier = 5, item = "DuskVeil" },
} :: { [string]: { tier: number, item: string } }

-- Feuds: faction PvP missions between sworn rivals (Data/factions/Feuds.lua; rules LoreFeuds, credit FeudService).
-- A mark is a player sworn to an `against` faction, downed by the feud's holder off the Gilded Path.
C.Feud = {
	SameVictimMinutes = 30, -- one victim counts once in this window for the same holder (no farming a friend)
	MarksPerHour = 6, -- most marks one holder can take in an hour (per server; not saved)
	CooldownMinutes = 45, -- after a feud is finished or dropped, before the next one can be taken
	MarkStanding = 40, -- each mark also adds this much standing with the feud's faction
	BriefMax = 300, -- characters: three lines of the Dialogue panel
	Rewards = { -- on the last mark: gold, and standing with the faction that gave the feud (ripples apply)
		feud_house = { gold = 220, standing = 450 },
		feud_common = { gold = 160, standing = 400 },
		feud_inquisition = { gold = 200, standing = 450 },
		feud_cult = { gold = 140, standing = 500 },
		feud_spire = { gold = 240, standing = 420 },
		feud_auramvale = { gold = 200, standing = 420 },
	},
}

-- Rewards. Effects name a key; the sizes live here (never in the quest data).
--   gold        CraftService purse
--   items       { { id, count } } through ServerStorage.GiveItem
--   take        { { id, count } } removed if carried (a coin pressed into the road); never fails the reward
--   rep         { { faction | "bloc:<id>", amount } }
--   repIf       { { flag | notFlag, faction, amount } }: only when the flag condition holds
--   xp          { { skill, amount } } through SkillService.addXP (skills: Strength, Dexterity, Magic, Hunting)
--   completes   questline id marked done (journal)
C.Rewards = {
	sealed_keep_complete = {
		gold = 150,
		rep = { { "hearthholm", 900 }, { "inquisition", 150 } },
		xp = { { "Strength", 120 } },
		completes = "sealed_keep",
	},
	road_blessing_by_cost = {
		take = { { "PathCoin", 1 } },
		rep = { { "viaticum", 120 } },
	},
	road_remembers_complete = {
		gold = 120,
		rep = { { "viaticum", 800 } },
		repIf = { { flag = "report_shielded", faction = "viaticum", amount = 150 } },
		completes = "road_remembers",
	},
	second_pour_complete = {
		gold = 60,
		rep = { { "brewham", 900 } },
		repIf = {
			{ flag = "paid_wat_debt", faction = "h_montefalcor", amount = 200 },
			{ flag = "wat_season", faction = "h_montefalcor", amount = -150 },
		},
		completes = "second_pour",
	},
	thirty_names_complete = {
		gold = 300,
		rep = { { "guild", 600 } },
		repIf = {
			{ flag = "spared_lucan", faction = "mafia", amount = 500 },
			{ flag = "named_lucan", faction = "mafia", amount = -600 },
			{ flag = "arena_throw", faction = "mafia", amount = 300 },
			{ flag = "arena_won", faction = "guild", amount = 300 },
		},
		completes = "thirty_names",
	},
	quiet_village_complete = {
		gold = 200,
		rep = { { "university", 400 } },
		completes = "quiet_village",
	},
	host_drinks_last_complete = {
		gold = 250,
		rep = { { "h_sangiovessa", 500 } },
		repIf = {
			{ flag = "new_wave_barge", faction = "new_wave", amount = 700 },
			{ flag = "burned_still", faction = "h_aglionero", amount = 500 },
			{ flag = "lied_to_aglionero", faction = "h_aglionero", amount = -500 },
			{ flag = "opened_chamber", faction = "h_nebbiarno", amount = -700 },
			{ flag = "opened_chamber", faction = "inquisition", amount = 300 },
			{ flag = "left_chamber_shut", faction = "h_nebbiarno", amount = 300 },
		},
		completes = "host_drinks_last",
	},
	eleventh_day_complete = {
		gold = 400,
		rep = { { "inquisition", 900 }, { "paladins", 600 }, { "asthopholean", 300 }, { "hearthholm", 500 } },
		repIf = { { flag = "reported_venn", faction = "paladins", amount = -300 } },
		xp = { { "Magic", 150 } },
		completes = "eleventh_day",
	},
	seam_not_mined_complete = {
		gold = 200,
		rep = { { "astorre", 300 } },
		repIf = {
			{ flag = "seam_left", faction = "astorre", amount = 500 },
			{ flag = "seam_dug", faction = "astorre", amount = -700 },
		},
		completes = "seam_not_mined",
	},
	fog_parts_complete = {
		gold = 350,
		rep = { { "spire", 400 } },
		repIf = {
			{ flag = "reported_courier", faction = "spire", amount = 300 },
			{ flag = "warned_courier", faction = "rebellion", amount = 600 },
			{ flag = "warned_courier", faction = "spire", amount = -200 },
		},
		completes = "fog_parts",
	},
	-- smaller steps (QuestFlow rules and foes)
	kairos_ferry = { take = { { "PathCoin", 1 } } }, -- one obol, the common coin of the road
	kairos_exiled = { rep = { { "spire", -600 } } },
	refused_first_glass = { rep = { { "bloc:sangrata", -400 } } },
	green_held = { rep = { { "hearthholm", 300 } } },
	crypt_burned = { rep = { { "hearthholm", 200 }, { "inquisition", 100 } } },
	household_saved = { rep = { { "hearthholm", 100 } } },
	harl_driven_off = { rep = { { "viaticum", 150 } } },
	brannagh_beaten = { gold = 80, rep = { { "guild", 150 } } },
	convoy_held = { rep = { { "paladins", 200 } } },
	flayer_killed = { rep = { { "university", 150 } } },
}

return C
end
node("LoreConfig", ROOT, "LoreConfig.lua")
MODS["LoreCore.lua"] = function(script)
--!strict
-- Purpose: the rules of the lore systems as pure functions over one character's lore state: quest stages, flags,
--   effects, one-time rules, standing (reputation) with ripples and swearing, greetings, dialogue views, journal.
-- Dependencies: LoreConditions (pure). No Roblox services: the server wraps it (QuestService, DialogueService) and
--   offline tests run it under plain Luau.
-- Public API: newState, normalize, context, setStage, setFlag, addRep, points, tier, swear, applyEffects, runRules,
--   greetingFor, view, choose, journal, hidden. Side effects the server must carry out come back in an `out` list.

local Conditions = require(script.Parent:WaitForChild("LoreConditions"))
local LoreRegistry = require(script.Parent:WaitForChild("LoreRegistry")) :: any

local M = {}

type State = {
	v: number,
	q: { [string]: { s: string, d: boolean? } },
	f: { [string]: boolean },
	r: { [string]: number },
	sw: { [string]: { f: string, t: number } },
	pm: { id: string?, n: number, t: number, c: number }, -- the feud (faction PvP mission) held: id, marks, taken, cooldown until
	nf: number, -- flag count (kept so the cap check is O(1))
}

-- Side effects for the server (I/O): give/take items, gold, xp, documents, nodes to play, notices.
type Out = { any }

M.VERSION = 1

local function flagCount(f: { [string]: boolean }): number
	local n = 0
	for _ in pairs(f) do
		n += 1
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------------------------------------------------
function M.newState(): State
	return { v = M.VERSION, q = {}, f = {}, r = {}, sw = {}, pm = { n = 0, t = 0, c = 0 }, nf = 0 }
end

-- A saved table (or nil) made safe: unknown quests and stages dropped, numbers clamped, types fixed.
function M.normalize(reg: any, raw: any): State
	local st = M.newState()
	if type(raw) ~= "table" then
		return st
	end
	if type(raw.q) == "table" then
		for qid, q in pairs(raw.q) do
			if type(q) == "table" and reg.order[qid] and type(q.s) == "string" and reg.order[qid][q.s] then
				st.q[qid] = { s = q.s, d = q.d == true or nil }
			end
		end
	end
	if type(raw.f) == "table" then
		for k, v in pairs(raw.f) do
			if type(k) == "string" and v == true then
				st.f[k] = true
			end
		end
	end
	if type(raw.r) == "table" then
		for k, v in pairs(raw.r) do
			if reg.factions[k] and type(v) == "number" and v == v then
				st.r[k] = math.clamp(math.floor(v), reg.config.Rep.Min, reg.config.Rep.Max)
			end
		end
	end
	if type(raw.sw) == "table" then
		for bloc, s in pairs(raw.sw) do
			if reg.blocs[bloc] and type(s) == "table" and reg.factions[s.f] and reg.factions[s.f].bloc == bloc then
				st.sw[bloc] = { f = s.f, t = tonumber(s.t) or 0 }
			end
		end
	end
	if type(raw.pm) == "table" then
		local pm = raw.pm
		local feud = type(pm.id) == "string" and reg.feuds and reg.feuds[pm.id]
		st.pm = {
			id = feud and pm.id or nil,
			n = feud and math.clamp(math.floor(tonumber(pm.n) or 0), 0, feud.marks - 1) or 0,
			t = tonumber(pm.t) or 0,
			c = tonumber(pm.c) or 0,
		}
	end
	st.nf = flagCount(st.f)
	return st
end

-- What is saved: the state without the derived count.
function M.pack(st: State): any
	return { v = st.v, q = st.q, f = st.f, r = st.r, sw = st.sw, pm = st.pm }
end

function M.context(reg: any, st: State, raceId: string?): Conditions.Context
	return {
		state = st :: any,
		people = Conditions.peopleOf(raceId),
		order = reg.order,
		marked = reg.marked,
		tier = function(faction: string): number
			return M.tier(reg, st, faction, raceId)
		end,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- Flags and stages
---------------------------------------------------------------------------------------------------------------------
function M.setFlag(reg: any, st: State, flag: string): boolean
	if st.f[flag] then
		return false
	end
	if st.nf >= reg.config.Quest.MaxFlags then
		return false
	end
	st.f[flag] = true
	st.nf += 1
	return true
end

function M.clearFlag(st: State, flag: string)
	if st.f[flag] then
		st.f[flag] = nil
		st.nf -= 1
	end
end

-- Moves a quest forward to `stage` (starting it if needed). Never moves back unless forced (admin tools).
function M.setStage(reg: any, st: State, quest: string, stage: string, force: boolean?, out: Out?): boolean
	local order = reg.order[quest]
	local want = order and order[stage]
	if not want then
		return false
	end
	local q = st.q[quest]
	if q and not force then
		local now = order[q.s] or 0
		if want <= now then
			return false
		end
	end
	local started = q == nil
	st.q[quest] = { s = stage, d = q and q.d or nil }
	if out then
		table.insert(out, { kind = "stage", quest = quest, stage = stage, started = started })
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Standing
---------------------------------------------------------------------------------------------------------------------
local function startPoints(reg: any, faction: string, raceId: string?): number
	local f = reg.factions[faction]
	local off = 0
	if f and f.start then
		off += f.start.Ringbearer or 0
		local people = Conditions.peopleOf(raceId)
		if people then
			off += f.start[people] or 0
		end
	end
	local t = math.clamp(3 + off, 1, 6)
	return reg.config.Rep.TierStart[t]
end

function M.points(reg: any, st: State, faction: string, raceId: string?): number
	return st.r[faction] or startPoints(reg, faction, raceId)
end

function M.tierOfPoints(reg: any, pts: number): number
	local th = reg.config.Rep.Thresholds
	local t = 1
	for i = 1, #th do
		if pts >= th[i] then
			t = i
		end
	end
	return t
end

function M.tier(reg: any, st: State, faction: string, raceId: string?): number
	return M.tierOfPoints(reg, M.points(reg, st, faction, raceId))
end

local function change(reg: any, st: State, faction: string, amount: number, raceId: string?, out: Out?)
	local cfg = reg.config.Rep
	local before = M.points(reg, st, faction, raceId)
	local after = math.clamp(math.floor(before + amount + 0.5), cfg.Min, cfg.Max)
	if after == before then
		return
	end
	st.r[faction] = after
	if out then
		local t0, t1 = M.tierOfPoints(reg, before), M.tierOfPoints(reg, after)
		table.insert(out, { kind = "rep", faction = faction, delta = after - before, tier = t1, tierChanged = t0 ~= t1 })
	end
end

-- Adds standing with a faction (or every faction of "bloc:<id>"), then ripples once to its relations.
function M.addRep(reg: any, st: State, key: string, amount: number, raceId: string?, out: Out?)
	local direct = LoreRegistry.factionsOf(reg, key)
	local isDirect: { [string]: boolean } = {}
	for _, f in ipairs(direct) do
		isDirect[f] = true
		change(reg, st, f, amount, raceId, out)
	end
	local ripple: { [string]: number } = {}
	for _, rel in ipairs(reg.relations) do
		local share = reg.config.Rep.Ripple[rel.kind] or 0
		local as, bs = LoreRegistry.factionsOf(reg, rel.a), LoreRegistry.factionsOf(reg, rel.b)
		for _, a in ipairs(as) do
			for _, b in ipairs(bs) do
				-- "owes" runs one way (a owes b): b's gain makes a's standing rise a little; ally/rival/enemy both ways
				if isDirect[a] and not isDirect[b] and rel.kind ~= "owes" then
					ripple[b] = (ripple[b] or 0) + amount * share
				end
				if isDirect[b] and not isDirect[a] then
					ripple[a] = (ripple[a] or 0) + amount * share
				end
			end
		end
	end
	for f, d in pairs(ripple) do
		if math.abs(d) >= 1 then
			change(reg, st, f, d, raceId, out)
		end
	end
end

-- Sworn to one faction per bloc (needed for faction missions, PvP among them). now = os.time().
function M.swear(reg: any, st: State, faction: string, raceId: string?, now: number, out: Out?): (boolean, string)
	local f = reg.factions[faction]
	if not f then
		return false, "There is no such faction."
	end
	local cfg = reg.config.Rep
	if M.tier(reg, st, faction, raceId) < cfg.SwearTier then
		local ladder = reg.tiers[f.tiers]
		return false, string.format("%s will take your oath once you are %s.", f.name, ladder and ladder[cfg.SwearTier] or "trusted")
	end
	local cur = st.sw[f.bloc]
	if cur and cur.f == faction then
		return false, "You are already sworn to " .. f.name .. "."
	end
	if cur then
		local wait = cur.t + cfg.SwearCooldownHours * 3600 - now
		if wait > 0 then
			return false, string.format("Your oath to %s still holds for %d hours.", reg.factions[cur.f].name, math.ceil(wait / 3600))
		end
		change(reg, st, cur.f, -cfg.UnswearPenalty, raceId, out)
	end
	st.sw[f.bloc] = { f = faction, t = now }
	if out then
		table.insert(out, { kind = "sworn", faction = faction, bloc = f.bloc })
	end
	return true, "You are sworn to " .. f.name .. "."
end

---------------------------------------------------------------------------------------------------------------------
-- Effects and rules
---------------------------------------------------------------------------------------------------------------------
local function giveReward(reg: any, st: State, key: string, raceId: string?, out: Out)
	local r = reg.config.Rewards[key]
	if not r then
		return
	end
	if r.gold and r.gold ~= 0 then
		table.insert(out, { kind = "gold", amount = r.gold })
	end
	for _, e in ipairs(r.items or {}) do
		table.insert(out, { kind = "give", item = e[1], count = e[2] or 1 })
	end
	for _, e in ipairs(r.take or {}) do
		table.insert(out, { kind = "take", item = e[1], count = e[2] or 1 })
	end
	for _, e in ipairs(r.xp or {}) do
		table.insert(out, { kind = "xp", skill = e[1], amount = e[2] })
	end
	for _, e in ipairs(r.rep or {}) do
		M.addRep(reg, st, e[1], e[2], raceId, out)
	end
	local ctx = M.context(reg, st, raceId)
	for _, e in ipairs(r.repIf or {}) do
		if Conditions.eval({ flag = e.flag, notFlag = e.notFlag }, ctx) then
			M.addRep(reg, st, e.faction, e.amount, raceId, out)
		end
	end
	if r.completes and st.q[r.completes] and not st.q[r.completes].d then
		st.q[r.completes].d = true
		table.insert(out, { kind = "done", quest = r.completes })
	end
end

-- Applies a list of LoreTypes effects. quest = the questline they belong to (documents and plays resolve in it).
function M.applyEffects(reg: any, st: State, effects: any, quest: string, raceId: string?, out: Out)
	if type(effects) ~= "table" then
		return
	end
	local cfg = reg.config.Quest
	for _, e in ipairs(effects) do
		if (e.marked and not reg.marked[e.marked]) or (e.notMarked and reg.marked[e.notMarked]) then
			continue -- belongs to the other state of the map
		end
		if e.setFlag then
			M.setFlag(reg, st, e.setFlag)
		end
		if e.clearFlag then
			M.clearFlag(st, e.clearFlag)
		end
		if e.startQuest then
			local alias = cfg.Aliases[e.startQuest]
			if alias then
				if alias.flag then
					M.setFlag(reg, st, alias.flag)
				end
				if alias.quest and not st.q[alias.quest] then
					local first = reg.quests[alias.quest].stages[1].id
					M.setStage(reg, st, alias.quest, first, false, out)
				end
			elseif reg.quests[e.startQuest] and not st.q[e.startQuest] then
				M.setStage(reg, st, e.startQuest, reg.quests[e.startQuest].stages[1].id, false, out)
			end
		end
		if e.setStage then
			M.setStage(reg, st, e.setStage.quest, e.setStage.stage, false, out)
		end
		if e.giveItem then
			local alias = cfg.ItemAliases[e.giveItem]
			local id = if alias == nil then e.giveItem else alias
			if id then
				table.insert(out, { kind = "give", item = id, count = 1 })
			end
		end
		if e.openDocument then
			table.insert(out, { kind = "doc", quest = quest, doc = e.openDocument })
		end
		if e.reward then
			giveReward(reg, st, e.reward, raceId, out)
		end
		if e.play then
			local pq = type(e.play) == "table" and e.play.quest or quest
			local pn = type(e.play) == "table" and e.play.node or e.play
			table.insert(out, { kind = "play", quest = pq, node = pn })
		end
		if e.swear then
			M.swear(reg, st, e.swear, raceId, os.time(), out)
		end
		if e.toast then
			table.insert(out, { kind = "toast", text = e.toast })
		end
	end
end

-- Fires every one-time rule whose condition holds; repeats while rules keep changing the state (capped).
function M.runRules(reg: any, st: State, raceId: string?, out: Out)
	local prefix = reg.config.Quest.RuleFlagPrefix
	for _ = 1, 8 do
		local fired = false
		local ctx = M.context(reg, st, raceId)
		for _, rule in ipairs(reg.rules) do
			local flag = prefix .. rule.id
			if not st.f[flag] and Conditions.eval(rule.when, ctx) then
				M.setFlag(reg, st, flag)
				M.applyEffects(reg, st, rule.effects, rule.quest or "", raceId, out)
				fired = true
				ctx = M.context(reg, st, raceId)
			end
		end
		if not fired then
			return
		end
	end
end

-- Starts a new character's story (the Carriage).
function M.begin(reg: any, st: State, out: Out)
	for _, s in ipairs(reg.config.Quest.Start) do
		if not st.q[s.quest] then
			M.setStage(reg, st, s.quest, s.stage, false, out)
			if s.play then
				table.insert(out, { kind = "play", quest = s.quest, node = s.play })
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Talking
---------------------------------------------------------------------------------------------------------------------
-- Which node a world spawn opens with for this character: (quest, node) or nil.
function M.greetingFor(reg: any, st: State, raceId: string?, spawnId: string): (string?, string?)
	local spawn = reg.spawns[spawnId]
	if not spawn then
		return nil, nil
	end
	local ctx = M.context(reg, st, raceId)
	local list = reg.greetings[spawnId]
	if list then
		for _, g in ipairs(list) do
			if Conditions.eval(g.when, ctx) then
				return g.quest, g.node
			end
		end
		if list.fallback == false then
			return nil, nil
		end
	end
	if spawn.quest and spawn.greeting then
		return spawn.quest, spawn.greeting
	end
	return nil, nil
end

type View = {
	who: string, role: string, self: boolean, text: string,
	replies: { { text: string, tag: string? } },
	map: { number },     -- shown reply i -> index in node.replies
	continue: boolean,   -- one "Continue" (node.next) or "Leave" choice when there are no replies
	last: boolean,       -- no replies and no next: the talk ends after this
}

-- Who speaks a node: the NPC's name and role (quest-specific entry first).
local function speaker(reg: any, quest: string, id: string): (string, string)
	local q = reg.quests[quest]
	if q then
		for _, n in ipairs(q.npcs) do
			if n.id == id then
				return n.name, n.role
			end
		end
	end
	local e = reg.npcs[id]
	if e then
		return e.def.name, e.def.role
	end
	return id, ""
end

function M.view(reg: any, st: State, raceId: string?, quest: string, nodeId: string): View?
	local q = reg.quests[quest]
	local node = q and q.dialogue[nodeId]
	if not node then
		return nil
	end
	local ctx = M.context(reg, st, raceId)
	local text = node.text
	for _, v in ipairs(node.variants or {}) do
		if Conditions.eval(v.when, ctx) then
			text = v.text
			break
		end
	end
	local isSelf = node.speaker == "self"
	local who, role = "", ""
	if not isSelf then
		who, role = speaker(reg, quest, node.speaker)
	end
	local replies, map = {}, {}
	for i, r in ipairs(node.replies or {}) do
		if #replies < reg.config.Talk.MaxReplies and Conditions.eval(r.when, ctx) then
			table.insert(replies, { text = r.text, tag = r.tag })
			table.insert(map, i)
		end
	end
	return {
		who = who, role = role, self = isSelf, text = text, replies = replies, map = map,
		continue = #replies == 0, last = #replies == 0 and node.next == nil,
	}
end

-- Shows a node: applies its own effects (once per showing), then builds the view.
function M.enter(reg: any, st: State, raceId: string?, quest: string, nodeId: string, out: Out): View?
	local q = reg.quests[quest]
	local node = q and q.dialogue[nodeId]
	if not node then
		return nil
	end
	M.applyEffects(reg, st, node.effects, quest, raceId, out)
	return M.view(reg, st, raceId, quest, nodeId)
end

-- The player picks shown reply `pick` (1-based) of the view, or 0 for Continue. Returns the next node id (nil = the
-- talk ends) after applying the reply's effects.
function M.choose(reg: any, st: State, raceId: string?, quest: string, nodeId: string, view: View, pick: number, out: Out): string?
	local node = reg.quests[quest].dialogue[nodeId]
	if pick == 0 then
		return node.next
	end
	local idx = view.map[pick]
	local r = idx and node.replies[idx]
	if not r then
		return nil
	end
	M.applyEffects(reg, st, r.effects, quest, raceId, out)
	return r.go
end

---------------------------------------------------------------------------------------------------------------------
-- What the client is told (the journal, and what to hide)
---------------------------------------------------------------------------------------------------------------------
-- A stage's title and objective, as they read in this state of the map and of the character.
function M.stageText(reg: any, st: State, raceId: string?, stage: any): (string, string)
	if stage.variants then
		local ctx = M.context(reg, st, raceId)
		for _, v in ipairs(stage.variants) do
			if Conditions.eval(v.when, ctx) then
				return v.title or stage.title, v.objective or stage.objective
			end
		end
	end
	return stage.title, stage.objective
end

function M.journal(reg: any, st: State, raceId: string?): any
	local quests = {}
	for _, qid in ipairs(reg.questOrder) do
		local q = reg.quests[qid]
		local s = st.q[qid]
		if s then
			local idx = reg.order[qid][s.s]
			local stage = q.stages[idx]
			local log = {}
			for i = 1, idx - 1 do
				table.insert(log, (M.stageText(reg, st, raceId, q.stages[i])))
			end
			local heading, objective = M.stageText(reg, st, raceId, stage)
			table.insert(quests, {
				id = qid, title = q.title, region = q.region, done = s.d == true,
				stage = stage.id, heading = heading, objective = objective, log = log,
			})
		end
	end
	local standing = {}
	local showAt = reg.config.Rep.ShowHiddenAt
	for _, fid in ipairs(reg.factionOrder) do
		local f = reg.factions[fid]
		local pts = M.points(reg, st, fid, raceId)
		local start = startPoints(reg, fid, raceId)
		if not f.hidden or math.abs(pts - start) >= showAt then
			local t = M.tierOfPoints(reg, pts)
			local ladder = reg.tiers[f.tiers] or {}
			local th = reg.config.Rep.Thresholds
			local lo = th[t] == -math.huge and reg.config.Rep.Min or th[t]
			local hi = th[t + 1] or reg.config.Rep.Max
			table.insert(standing, {
				id = fid, name = f.name, bloc = f.bloc, tier = t, tierName = ladder[t] or "",
				progress = math.clamp((pts - lo) / math.max(1, hi - lo), 0, 1),
				sworn = st.sw[f.bloc] ~= nil and st.sw[f.bloc].f == fid,
				canSwear = t >= reg.config.Rep.SwearTier,
			})
		end
	end
	local blocs = {}
	for _, bid in ipairs(reg.blocOrder) do
		table.insert(blocs, { id = bid, name = reg.blocs[bid].name })
	end
	return { quests = quests, standing = standing, blocs = blocs }
end

-- Ids of the map gates that stand open for this character.
function M.gates(reg: any, st: State, raceId: string?): { string }
	local ctx = M.context(reg, st, raceId)
	local out = {}
	for id, when in pairs(reg.gates) do
		if Conditions.eval(when, ctx) then
			table.insert(out, id)
		end
	end
	return out
end

type BarkLine = { text: string, time: string?, weather: string? }

-- The walk-past lines this character may hear now, by place, and a key that changes when the set does. Story
-- conditions are settled here, so the client never learns of a line, flag or stage before its time.
function M.barks(reg: any, st: State, raceId: string?): ({ [string]: { BarkLine } }, string)
	local ctx = M.context(reg, st, raceId)
	local places, parts = {}, {}
	for place, list in pairs(reg.barks) do
		local lines = {}
		for i, b in ipairs(list) do
			if Conditions.eval(b.when, ctx) then
				table.insert(lines, { text = b.text, time = b.when and b.when.time, weather = b.when and b.when.weather })
				table.insert(parts, place .. i)
			end
		end
		places[place] = lines
	end
	table.sort(parts)
	return places, table.concat(parts, ",")
end

-- World spawns and objects this character must not see (onlyWhen / when / once fail).
function M.hidden(reg: any, st: State, raceId: string?): { string }
	local ctx = M.context(reg, st, raceId)
	local out = {}
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		if s.onlyWhen and not Conditions.eval(s.onlyWhen, ctx) then
			table.insert(out, id)
		end
	end
	for _, e in ipairs(reg.extras) do
		if e.onlyWhen and not Conditions.eval(e.onlyWhen, ctx) then
			table.insert(out, e.id)
		end
	end
	for _, e in ipairs(reg.scenery) do
		if Conditions.eval(e.goneWhen, ctx) then
			table.insert(out, e.id)
		end
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		if (o.when and not Conditions.eval(o.when, ctx)) or (o.once and st.f["used_" .. id]) then
			table.insert(out, id)
		end
	end
	return out
end

return M
end
node("LoreCore", ROOT, "LoreCore.lua")
MODS["LoreFeuds.lua"] = function(script)
--!strict
-- Purpose: the rules of feuds (faction PvP missions between sworn rivals) as pure functions over one character's lore
--   state: which feuds a character may take, taking and dropping one, counting a mark, the reward, the journal rows.
-- Dependencies: LoreCore (standing, tiers), LoreRegistry (hostile pairs). No Roblox services: FeudService wraps it
--   (who downed whom, positions, per-server caps) and the offline tests run it under plain Luau.
-- Public API: offered(reg, st) -> { feudId }, take(reg, st, feudId, now) -> (ok, msg), drop(reg, st, now) -> (ok, msg),
--   counts(reg, st, victimSworn) -> boolean, mark(reg, st, now, raceId, out) -> (done, feud), journal(reg, st, now).

local Core = require(script.Parent:WaitForChild("LoreCore")) :: any

local M = {}

-- The faction a character is sworn to in the feud's bloc is the feud's own faction.
local function swornTo(reg: any, st: any, faction: string): boolean
	local f = reg.factions[faction]
	local s = f and st.sw[f.bloc]
	return s ~= nil and s.f == faction
end

-- Feuds this character may hold: those of factions it is sworn to.
function M.offered(reg: any, st: any): { string }
	local out = {}
	for _, id in ipairs(reg.feudOrder) do
		if swornTo(reg, st, reg.feuds[id].faction) then
			table.insert(out, id)
		end
	end
	return out
end

function M.take(reg: any, st: any, feudId: string, now: number): (boolean, string)
	local feud = reg.feuds[feudId]
	if not feud then
		return false, "There is no such feud."
	end
	local fname = reg.factions[feud.faction].name
	if not swornTo(reg, st, feud.faction) then
		return false, "Only those sworn to " .. fname .. " are given its feuds."
	end
	if st.pm.id == feudId then
		return false, "You already carry this feud."
	end
	if st.pm.id then
		return false, "Finish or drop the feud you carry first."
	end
	if now < st.pm.c then
		return false, string.format("%s has no work for you for another %d minutes.", fname, math.ceil((st.pm.c - now) / 60))
	end
	st.pm = { id = feudId, n = 0, t = now, c = 0 }
	return true, "Feud taken: " .. feud.title .. "."
end

function M.drop(reg: any, st: any, now: number): (boolean, string)
	local feud = st.pm.id and reg.feuds[st.pm.id]
	if not feud then
		return false, "You carry no feud."
	end
	st.pm = { n = 0, t = 0, c = now + reg.config.Feud.CooldownMinutes * 60 }
	return true, "Feud dropped: " .. feud.title .. "."
end

-- Does a player sworn to these factions ({ [factionId] = true }) count as a mark for this holder's feud?
-- Never an unsworn player: an empty set never counts.
function M.counts(reg: any, st: any, victimSworn: { [string]: boolean }): boolean
	local feud = st.pm.id and reg.feuds[st.pm.id]
	if not feud or not swornTo(reg, st, feud.faction) then
		return false
	end
	for _, a in ipairs(feud.against) do
		if victimSworn[a] then
			return true
		end
	end
	return false
end

-- Counts one mark (FeudService has checked counts, place and caps). On the last mark: reward, cooldown.
-- Returns (done, feud). Side effects for the server go into out (gold, rep, toast).
function M.mark(reg: any, st: any, now: number, raceId: string?, out: { any }): (boolean, any)
	local feud = st.pm.id and reg.feuds[st.pm.id]
	if not feud then
		return false, nil
	end
	local cfg = reg.config.Feud
	st.pm.n += 1
	Core.addRep(reg, st, feud.faction, cfg.MarkStanding, raceId, out)
	if st.pm.n < feud.marks then
		table.insert(out, { kind = "toast", text = string.format("%s: mark %d of %d.", feud.title, st.pm.n, feud.marks) })
		return false, feud
	end
	local r = cfg.Rewards[feud.reward]
	st.pm = { n = 0, t = 0, c = now + cfg.CooldownMinutes * 60 }
	if r.gold and r.gold > 0 then
		table.insert(out, { kind = "gold", amount = r.gold })
	end
	if r.standing and r.standing ~= 0 then
		Core.addRep(reg, st, feud.faction, r.standing, raceId, out)
	end
	table.insert(out, { kind = "toast", text = "Feud settled: " .. feud.title .. "." })
	return true, feud
end

-- Journal rows: the feud carried (with progress) and the ones on offer, with names already resolved.
function M.journal(reg: any, st: any, now: number): any
	local rows = {}
	local function names(list: { string }): string
		local out = {}
		for _, id in ipairs(list) do
			table.insert(out, reg.factions[id].name)
		end
		return table.concat(out, ", ")
	end
	local wait = math.max(0, st.pm.c - now)
	local list = M.offered(reg, st)
	-- a feud carried from an oath since broken stays listed, so it can be dropped
	if st.pm.id and not table.find(list, st.pm.id) then
		table.insert(list, 1, st.pm.id)
	end
	for _, id in ipairs(list) do
		local f = reg.feuds[id]
		table.insert(rows, {
			id = id, title = f.title, brief = f.brief, giver = reg.factions[f.faction].name, against = names(f.against),
			marks = f.marks, n = st.pm.id == id and st.pm.n or 0, active = st.pm.id == id,
			canTake = st.pm.id == nil and wait == 0, waitMinutes = math.ceil(wait / 60),
		})
	end
	return rows
end

return M
end
node("LoreFeuds", ROOT, "LoreFeuds.lua")
MODS["LoreRegistry.lua"] = function(script)
--!strict
-- Purpose: loads every lore data module once and indexes it (questlines, stage order, NPCs, world spawns, objects,
--   scenes, foes, rules, factions, feuds, barks) and checks the data for broken references.
-- Dependencies: the data modules beside it in ServerStorage.Lore (Data folder, NpcWorld, NpcOutfits, LoreConfig). Server only.
-- Public API: LoreRegistry.get(items) -> registry (loads on first call; items = the LoreItems table); LoreRegistry.build(data) -> registry (pure, for
--   tests); registry fields below; LoreRegistry.validate(reg, itemExists?) -> { string } problems.

local M = {}

type Registry = {
	config: any,
	quests: { [string]: any },
	questOrder: { string },
	order: { [string]: { [string]: number } },
	npcs: { [string]: { def: any, quest: string } },
	spawns: { [string]: any },
	spawnOrder: { string },
	extras: { any },
	scenery: { any },
	objects: { [string]: any },
	objectOrder: { string },
	places: { [string]: any },
	outfits: { [string]: { [string]: string } },
	greetings: { [string]: any },
	marked: { [string]: boolean },
	scenes: { any },
	gates: { [string]: any }, -- gate id -> condition
	foes: { [string]: any },
	foeOrder: { string },
	rules: { any },
	factions: { [string]: any },
	factionOrder: { string },
	blocs: { [string]: any },
	blocOrder: { string },
	tiers: { [string]: { string } },
	relations: { any },
	feuds: { [string]: any },
	feudOrder: { string },
	barks: { [string]: { any } },
	items: { [string]: any },
	peoples: { [string]: string },
}

local function copy(t: { number }?): { number }
	return t and { t[1] or 0, t[2] or 0, t[3] or 0 } or { 0, 0, 0 }
end

function M.build(data: any): Registry
	local reg: Registry = {
		config = data.config,
		quests = {}, questOrder = {}, order = {}, npcs = {},
		spawns = {}, spawnOrder = {}, extras = data.world.extras or {}, scenery = data.world.scenery or {},
		objects = {}, objectOrder = {}, places = data.world.places or {},
		outfits = data.outfits.outfits or {},
		greetings = data.flow.greetings or {}, scenes = data.flow.scenes or {}, gates = data.flow.gates or {},
		marked = {}, -- place ids the map marks itself; NpcService fills it
		foes = {}, foeOrder = {}, rules = data.flow.rules or {},
		factions = {}, factionOrder = {}, blocs = {}, blocOrder = {},
		tiers = data.factions.tiers or {}, relations = data.factions.relations or {},
		feuds = {}, feudOrder = {},
		barks = (data.barks and data.barks.places) or {},
		items = data.items or {},
		peoples = data.world.peoples or {},
	}

	for _, q in ipairs(data.quests) do
		reg.quests[q.id] = q
		table.insert(reg.questOrder, q.id)
		local order = {}
		for i, st in ipairs(q.stages) do
			order[st.id] = i
		end
		reg.order[q.id] = order
		for _, n in ipairs(q.npcs) do
			if not reg.npcs[n.id] then
				reg.npcs[n.id] = { def = n, quest = q.id }
			end
		end
	end

	for _, s in ipairs(data.world.spawns) do
		local npcId = s.npc or s.id
		local entry = reg.npcs[npcId]
		local quest = s.quest or (entry and entry.quest)
		local def = entry and entry.def
		if quest and reg.quests[quest] then
			for _, n in ipairs(reg.quests[quest].npcs) do
				if n.id == npcId then
					def = n
				end
			end
		end
		local resolved = {
			id = s.id, npc = npcId, quest = quest, def = def,
			name = def and def.name or s.id, role = def and def.role or "",
			people = def and def.people or "Human",
			race = s.race or reg.peoples[def and def.people or "Human"] or "Human",
			place = s.place or (def and def.place), offset = copy(s.offset),
			outfit = s.outfit, creature = s.creature, creatureGreeting = s.creatureGreeting, look = s.look, barks = s.barks, onlyWhen = s.onlyWhen,
			faction = s.faction, face = s.face, greeting = def and def.greeting, post = s.post,
			talks = true,
		}
		reg.spawns[s.id] = resolved
		table.insert(reg.spawnOrder, s.id)
	end

	for _, o in ipairs(data.world.objects) do
		reg.objects[o.id] = o
		table.insert(reg.objectOrder, o.id)
	end
	for _, f in ipairs(data.flow.foes) do
		reg.foes[f.id] = f
		table.insert(reg.foeOrder, f.id)
	end

	for _, b in ipairs(data.factions.blocs) do
		reg.blocs[b.id] = b
		table.insert(reg.blocOrder, b.id)
	end
	for _, f in ipairs(data.factions.factions) do
		reg.factions[f.id] = f
		table.insert(reg.factionOrder, f.id)
	end
	for _, f in ipairs((data.feuds and data.feuds.feuds) or {}) do
		reg.feuds[f.id] = f
		table.insert(reg.feudOrder, f.id)
	end
	return reg
end

-- True when two plain faction ids stand as rivals or enemies in the relations (either order, blocs expanded).
function M.hostilePair(reg: Registry, a: string, b: string): boolean
	for _, rel in ipairs(reg.relations) do
		if rel.kind == "rival" or rel.kind == "enemy" then
			local xs, ys = M.factionsOf(reg, rel.a), M.factionsOf(reg, rel.b)
			if (table.find(xs, a) and table.find(ys, b)) or (table.find(xs, b) and table.find(ys, a)) then
				return true
			end
		end
	end
	return false
end

-- The node a dialogue id names in a quest, or nil.
function M.node(reg: Registry, quest: string, nodeId: string): any
	local q = reg.quests[quest]
	return q and q.dialogue[nodeId]
end

function M.document(reg: Registry, quest: string, docId: string): any
	local q = reg.quests[quest]
	return q and q.documents and q.documents[docId]
end

-- Factions a "bloc:<id>" or plain id names.
function M.factionsOf(reg: Registry, key: string): { string }
	local bloc = string.match(key, "^bloc:(.+)$")
	if not bloc then
		return reg.factions[key] and { key } or {}
	end
	local out = {}
	for _, id in ipairs(reg.factionOrder) do
		if reg.factions[id].bloc == bloc then
			table.insert(out, id)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Validation: every reference must resolve. Returns a list of problems (empty = clean).
---------------------------------------------------------------------------------------------------------------------
function M.validate(reg: Registry, itemExists: ((string) -> boolean)?): { string }
	local problems: { string } = {}
	local function bad(fmt: string, ...: any)
		table.insert(problems, string.format(fmt, ...))
	end
	local cfg = reg.config

	local function checkCond(where: string, cond: any)
		if type(cond) ~= "table" then
			return
		end
		for _, key in ipairs({ "stageIs", "stageAtLeast", "stageBefore" }) do
			local s = cond[key]
			if s and not (reg.order[s.quest] and reg.order[s.quest][s.stage]) then
				bad("%s: %s names unknown stage %s/%s", where, key, tostring(s.quest), tostring(s.stage))
			end
		end
		for _, key in ipairs({ "marked", "notMarked" }) do
			if cond[key] and not reg.places[cond[key]] then
				bad("%s: %s names unknown place %s", where, key, tostring(cond[key]))
			end
		end
		if cond.questDone and not reg.quests[cond.questDone] then
			bad("%s: questDone names unknown quest %s", where, cond.questDone)
		end
		if cond.repAtLeast and not reg.factions[cond.repAtLeast.faction] then
			bad("%s: repAtLeast names unknown faction %s", where, tostring(cond.repAtLeast.faction))
		end
		if cond.any then
			for i, sub in ipairs(cond.any) do
				checkCond(where .. ".any[" .. i .. "]", sub)
			end
		end
	end

	local function checkEffects(where: string, quest: string, effects: any)
		if type(effects) ~= "table" then
			return
		end
		for _, e in ipairs(effects) do
			checkCond(where .. " effect", { marked = e.marked, notMarked = e.notMarked })
			if e.setStage and not (reg.order[e.setStage.quest] and reg.order[e.setStage.quest][e.setStage.stage]) then
				bad("%s: setStage to unknown %s/%s", where, tostring(e.setStage.quest), tostring(e.setStage.stage))
			end
			if e.startQuest and not reg.quests[e.startQuest] and not cfg.Quest.Aliases[e.startQuest] then
				bad("%s: startQuest names unknown quest %s", where, e.startQuest)
			end
			if e.openDocument and not M.document(reg, quest, e.openDocument) then
				bad("%s: openDocument %s is not in %s", where, e.openDocument, quest)
			end
			if e.reward and not cfg.Rewards[e.reward] then
				bad("%s: reward key %s has no entry in LoreConfig.Rewards", where, e.reward)
			end
			if e.giveItem then
				local alias = cfg.Quest.ItemAliases[e.giveItem]
				local id = alias == nil and e.giveItem or alias
				if id ~= false and not (reg.items[id] or (itemExists and itemExists(id))) then
					bad("%s: giveItem %s is not an item", where, tostring(e.giveItem))
				end
			end
			if e.play then
				local pq = type(e.play) == "table" and e.play.quest or quest
				local pn = type(e.play) == "table" and e.play.node or e.play
				if not M.node(reg, pq, pn) then
					bad("%s: play names unknown node %s/%s", where, tostring(pq), tostring(pn))
				end
			end
			if e.swear and not reg.factions[e.swear] then
				bad("%s: swear names unknown faction %s", where, tostring(e.swear))
			end
		end
	end

	-- questlines
	for _, qid in ipairs(reg.questOrder) do
		local q = reg.quests[qid]
		for _, stage in ipairs(q.stages) do
			for _, v in ipairs(stage.variants or {}) do
				checkCond(qid .. "." .. stage.id .. ".variant", v.when)
			end
		end
		for nodeId, node in pairs(q.dialogue) do
			local where = qid .. "." .. nodeId
			if node.speaker ~= "self" and not reg.npcs[node.speaker] then
				bad("%s: speaker %s is no NPC", where, tostring(node.speaker))
			end
			if node.next and not q.dialogue[node.next] then
				bad("%s: next %s missing", where, node.next)
			end
			if node.replies and #node.replies > cfg.Talk.MaxReplies then
				bad("%s: %d replies (max %d)", where, #node.replies, cfg.Talk.MaxReplies)
			end
			for _, v in ipairs(node.variants or {}) do
				checkCond(where .. ".variant", v.when)
			end
			checkEffects(where, qid, node.effects)
			for i, r in ipairs(node.replies or {}) do
				if r.go and not q.dialogue[r.go] then
					bad("%s.reply[%d]: go %s missing", where, i, r.go)
				end
				checkCond(where .. ".reply[" .. i .. "]", r.when)
				checkEffects(where .. ".reply[" .. i .. "]", qid, r.effects)
			end
		end
		for _, n in ipairs(q.npcs) do
			if n.greeting and not q.dialogue[n.greeting] then
				bad("%s: NPC %s greeting %s missing", qid, n.id, n.greeting)
			end
		end
	end

	local function checkPlace(where: string, place: string?)
		if not place or not reg.places[place] then
			bad("%s: place %s is not in NpcWorld.places", where, tostring(place))
		end
	end
	local function checkOutfit(where: string, outfit: string?)
		if not outfit or not reg.outfits[outfit] then
			bad("%s: outfit %s is not in NpcOutfits", where, tostring(outfit))
		end
	end

	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		local where = "spawn " .. id
		if not s.def then
			bad("%s: no lore NPC %s", where, s.npc)
		end
		checkPlace(where, s.place)
		checkOutfit(where, s.outfit)
		checkCond(where .. ".onlyWhen", s.onlyWhen)
		if s.barks and not reg.barks[s.barks] then
			bad("%s: barks %s is not a Barks place", where, s.barks)
		end
		if s.faction and not reg.factions[s.faction] then
			bad("%s: faction %s unknown", where, s.faction)
		end
	end
	for _, e in ipairs(reg.extras) do
		checkPlace("extra " .. e.id, e.place)
		checkOutfit("extra " .. e.id, e.outfit)
		checkCond("extra " .. e.id .. ".onlyWhen", e.onlyWhen)
		if e.barks and not reg.barks[e.barks] then
			bad("extra %s: barks %s unknown", e.id, e.barks)
		end
	end
	for _, e in ipairs(reg.scenery) do
		checkCond("scenery " .. e.id .. ".goneWhen", e.goneWhen)
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		local where = "object " .. id
		checkPlace(where, o.place)
		if not reg.quests[o.quest] then
			bad("%s: quest %s unknown", where, tostring(o.quest))
		else
			if o.node and not M.node(reg, o.quest, o.node) then
				bad("%s: node %s missing", where, o.node)
			end
			if o.doc and not M.document(reg, o.quest, o.doc) then
				bad("%s: document %s missing", where, o.doc)
			end
			checkEffects(where, o.quest, o.effects)
		end
		if o.rig then
			checkOutfit(where, o.rig.outfit)
		end
		checkCond(where .. ".when", o.when)
	end
	for spawnId, list in pairs(reg.greetings) do
		if not reg.spawns[spawnId] then
			bad("greetings: %s is not a world spawn", spawnId)
		end
		for i, g in ipairs(list) do
			if not M.node(reg, g.quest, g.node) then
				bad("greetings.%s[%d]: node %s/%s missing", spawnId, i, tostring(g.quest), tostring(g.node))
			end
			checkCond("greetings." .. spawnId, g.when)
		end
	end
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		if s.creatureGreeting and not M.node(reg, s.quest, s.creatureGreeting) then
			bad("spawn %s: creatureGreeting %s missing", id, s.creatureGreeting)
		end
	end
	for _, sc in ipairs(reg.scenes) do
		checkPlace("scene " .. sc.id, sc.place)
		if not M.node(reg, sc.quest, sc.node) then
			bad("scene %s: node %s missing", sc.id, sc.node)
		end
		checkCond("scene " .. sc.id, sc.when)
	end
	for id, when in pairs(reg.gates) do
		checkCond("gate " .. id, when)
	end
	for _, id in ipairs(reg.foeOrder) do
		local f = reg.foes[id]
		checkPlace("foe " .. id, f.place)
		if f.from then
			checkPlace("foe " .. id .. ".from", f.from)
		end
		checkOutfit("foe " .. id, f.outfit)
		checkCond("foe " .. id, f.when)
		checkEffects("foe " .. id, f.quest, f.onDefeat)
		if f.play and not M.node(reg, f.quest, f.play) then
			bad("foe %s: play node %s missing", id, f.play)
		end
		if f.hides and not reg.spawns[f.hides] then
			bad("foe %s: hides %s is not a spawn", id, f.hides)
		end
	end
	local ruleIds: { [string]: boolean } = {}
	for _, r in ipairs(reg.rules) do
		if ruleIds[r.id] then
			bad("rule %s: duplicate id", r.id)
		end
		ruleIds[r.id] = true
		checkCond("rule " .. r.id, r.when)
		checkEffects("rule " .. r.id, "", r.effects)
	end

	-- factions and rewards
	for _, id in ipairs(reg.factionOrder) do
		local f = reg.factions[id]
		if not reg.blocs[f.bloc] then
			bad("faction %s: bloc %s unknown", id, tostring(f.bloc))
		end
		if not reg.tiers[f.tiers] then
			bad("faction %s: tier ladder %s unknown", id, tostring(f.tiers))
		end
	end
	for _, rel in ipairs(reg.relations) do
		for _, side in ipairs({ rel.a, rel.b }) do
			if #M.factionsOf(reg, side) == 0 then
				bad("relation %s-%s: %s names no faction", rel.a, rel.b, side)
			end
		end
		if not cfg.Rep.Ripple[rel.kind] then
			bad("relation %s-%s: kind %s has no ripple", rel.a, rel.b, rel.kind)
		end
	end
	for key, r in pairs(cfg.Rewards) do
		for _, e in ipairs(r.rep or {}) do
			if #M.factionsOf(reg, e[1]) == 0 then
				bad("reward %s: faction %s unknown", key, e[1])
			end
		end
		for _, e in ipairs(r.repIf or {}) do
			if not reg.factions[e.faction] then
				bad("reward %s: repIf faction %s unknown", key, tostring(e.faction))
			end
		end
		if r.completes and not reg.quests[r.completes] then
			bad("reward %s: completes unknown quest %s", key, r.completes)
		end
		for _, list in ipairs({ r.items or {}, r.take or {} }) do
			for _, e in ipairs(list) do
				if not (reg.items[e[1]] or (itemExists and itemExists(e[1]))) then
					bad("reward %s: item %s unknown", key, tostring(e[1]))
				end
			end
		end
	end
	for _, id in ipairs(reg.feudOrder) do
		local f = reg.feuds[id]
		if not reg.factions[f.faction] then
			bad("feud %s: faction %s unknown", id, tostring(f.faction))
		end
		if type(f.against) ~= "table" or #f.against == 0 then
			bad("feud %s: no against list", id)
		end
		for _, a in ipairs(f.against or {}) do
			if not reg.factions[a] then
				bad("feud %s: against faction %s unknown", id, tostring(a))
			elseif reg.factions[f.faction] and not M.hostilePair(reg, f.faction, a) then
				bad("feud %s: %s and %s are not rivals or enemies", id, f.faction, a)
			end
		end
		if not (cfg.Feud and cfg.Feud.Rewards[f.reward]) then
			bad("feud %s: reward %s not in LoreConfig.Feud.Rewards", id, tostring(f.reward))
		end
		if type(f.marks) ~= "number" or f.marks < 1 then
			bad("feud %s: marks must be a whole number of at least 1", id)
		end
		if #f.brief > cfg.Feud.BriefMax then
			bad("feud %s: brief is %d characters (Dialogue panel: at most %d)", id, #f.brief, cfg.Feud.BriefMax)
		end
	end
	for _, s in ipairs(cfg.Quest.Start) do
		if not (reg.order[s.quest] and reg.order[s.quest][s.stage]) then
			bad("Quest.Start: %s/%s unknown", s.quest, s.stage)
		end
		if s.play and not M.node(reg, s.quest, s.play) then
			bad("Quest.Start: play %s missing", s.play)
		end
	end
	table.sort(problems)
	return problems
end

---------------------------------------------------------------------------------------------------------------------
-- Loading from the place (ServerStorage.Lore)
---------------------------------------------------------------------------------------------------------------------
local cached: Registry? = nil

local function requireAll(folder: Instance, out: { any })
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("ModuleScript") and string.sub(child.Name, 1, 2) == "Q_" then
			table.insert(out, (require :: any)(child))
		elseif child:IsA("Folder") then
			requireAll(child, out)
		end
	end
end

function M.get(items: { [string]: any }): Registry
	if cached then
		return cached
	end
	local root = script.Parent
	local dataFolder = root:WaitForChild("Data")
	local quests = {}
	requireAll(dataFolder, quests)
	table.sort(quests, function(a, b)
		return (a.levels[1] or 0) < (b.levels[1] or 0)
	end)
	local req = require :: any
	local reg = M.build({
		config = req(root:WaitForChild("LoreConfig")),
		quests = quests,
		world = req(root:WaitForChild("NpcWorld")),
		outfits = req(root:WaitForChild("NpcOutfits")),
		items = items,
		flow = req(dataFolder:WaitForChild("flow"):WaitForChild("QuestFlow")),
		factions = req(dataFolder:WaitForChild("factions"):WaitForChild("Factions")),
		feuds = req(dataFolder:WaitForChild("factions"):WaitForChild("Feuds")),
		barks = req(dataFolder:WaitForChild("ambient"):WaitForChild("Barks")),
	})
	cached = reg
	return reg
end

return M
end
node("LoreRegistry", ROOT, "LoreRegistry.lua")
MODS["NpcHair.lua"] = function(script)
--!strict
-- Purpose: which modelled hairstyles lore NPCs and townsfolk of each people draw from when their look names none.
-- Dependencies: none (pure data). The style ids are HairData's; NpcService.buildRig picks one by a hash of the spawn id,
--   so the same NPC always wears the same hair, dyed like its brows.
-- Public API: returns { pools = { [race | "default"] = { style id } } }. An empty pool means bald.
--
-- A spawn can name its own: look.hair = "<style id>", or look.hair = false for bald; look.hairDye = a HairData.Dyes index.

-- Everyday cuts for townsfolk; the showy ones (mohawks, spikes, loose war hair) are left to fighters and players.
local pools: { [string]: { string } } = {
	default = {
		"Buzz", "Crew", "Caesar", "Tonsure", "Balding", "SidePart", "SlickBack", "Tousled", "BowlCut", "Curtains", "Shag",
		"Lob", "ChinBob", "Waves", "Tucked", "LongStraight", "LongWaves", "LowTail", "NapeTail", "HalfUp", "LowBun", "MessyBun",
		"Chignon", "SingleBraid", "TwinBraids", "SideBraid", "CrownBraid", "ShortAfro", "Afro", "Cornrows", "BoxBraids",
		"CurlyCrop", "CurlyBob", "LongLocs",
	},
	Dwarf = { "Balding", "Crew", "SlickBack", "NapeTail", "WarBraids", "Raider", "SingleBraid", "TwinBraids", "BeadedElder", "DutchBraids" },
	Orc = { "Mohawk", "WarHawk", "Topknot", "Raider", "WarBraids", "LocTail", "DreadHawk", "HighTail", "Buzz" },
	HighElf = { "ElvenHalf", "SlickLong", "LongStraight", "WaistLength", "HalfUp", "Hime", "CrownBraid", "LowTied" },
	WoodElf = { "DruidMane", "Shieldmaiden", "LooseMane", "LongLocs", "SideBraid", "ElvenHalf", "LowTail" },
	Vampire = { "SlickBack", "SlickLong", "LongStraight", "LowTied", "Chignon", "Pompadour", "Ringlets" },
	Tiefling = { "Layered", "SweptUndercut", "LongWaves", "HalfShaved", "WolfCut", "HighTail" },
	Aesir = { "Raider", "Shieldmaiden", "WarBraids", "SlickLong", "SingleBraid", "BunUndercut", "HighBraid" },
	Vanir = { "CrownBraid", "ElvenHalf", "LongWaves", "SideBraid", "LooseMane", "TwinBraids" },
	Werewolf = { "WolfCut", "Shaggy", "LooseMane", "Mullet", "Bedhead" },
}

return { pools = pools }
end
node("NpcHair", ROOT, "NpcHair.lua")
MODS["NpcOutfits.lua"] = function(script)
--!strict
-- Purpose: what every kind of NPC wears, as equipment tables of real EquipmentData item ids (slot -> item id).
-- Dependencies: none (pure data). NpcService dresses rigs with ArmorVisuals.apply, exactly like players, so the
-- drawn underarmour (BodyCloth), the armour meshes (ItemModels) and the cloth drapes (ClothWear) all apply.
-- Public API: returns { outfits = { [outfitId] = { [slotId] = itemId } }, notes = { [outfitId] = string } }.
--
-- Owner's rule (Dec 17): every NPC wears underarmour, or real armour where it suits them. Townsfolk get drawn
-- underarmour and legwear only (no triangles); named fighters and officials wear full sets. Slots: Helmet, Chest,
-- Underarmor, Belt, Gloves, Pants, Boots. A set's Greaves take the Pants slot. Helmets are left off NPCs the
-- player talks to (faces matter); guards and foes may wear them. Ids that the place does not have yet are
-- skipped by NpcService (the rest of the outfit still applies). Lore and hide set ids follow the armour thread:
-- <Set>Helm, <Set>Chest, <Set>Gloves, <Set>Greaves, <Set>Boots.

local outfits: { [string]: { [string]: string } } = {
	-- townsfolk and village people: drawn clothing only -------------------------------------------------------
	villager = { Underarmor = "WoolTunic", Pants = "PaddedHose" },
	villager_b = { Underarmor = "LinenShirt", Pants = "LeatherBreeches", Belt = "LeatherBelt" },
	villager_c = { Underarmor = "PilgrimWrap", Pants = "PaddedHose" },
	labourer = { Underarmor = "LeatherJack", Pants = "LeatherBreeches", Belt = "LeatherBelt" },
	child = { Underarmor = "LinenShirt", Pants = "PaddedHose" },
	keeper = { Underarmor = "WoolTunic", Pants = "LeatherBreeches", Belt = "LeatherBelt" },
	shrine = { Underarmor = "PilgrimWrap", Pants = "PaddedHose" },
	sister = { Underarmor = "Shroud", Pants = "PaddedHose" },
	noble = { Underarmor = "Brocade", Pants = "VessinaHose" },
	wharf = { Underarmor = "DeckhandStripes", Pants = "DeckSlops" },
	scholar = { Underarmor = "NaturalistCoat", Pants = "PaddedHose" },

	-- trades -------------------------------------------------------------------------------------------------
	smith = { Underarmor = "LeatherJack", Pants = "LeatherBreeches", Belt = "LeatherBelt", Gloves = "BoarGloves" },
	road_crew = { Underarmor = "LeatherJack", Pants = "LeatherBreeches", Gloves = "DeerGloves", Boots = "DeerBoots" },
	waystation = { Underarmor = "ViaticCoat", Pants = "ViaticBreeches" },

	-- orders and houses ----------------------------------------------------------------------------------------
	viatic = { Underarmor = "ViaticCoat", Pants = "ViaticBreeches", Chest = "ViaticChest", Gloves = "ViaticGloves", Boots = "ViaticBoots" },
	inquisitor = { Underarmor = "InquisitorCassock", Pants = "InquisitorHose", Chest = "InquisitorChest", Gloves = "InquisitorGloves", Boots = "InquisitorBoots" },
	inquisition_agent = { Underarmor = "InquisitorCassock", Pants = "InquisitorHose", Boots = "InquisitorBoots" },
	wall_paladin = { Underarmor = "ArmingDoublet", Chest = "WallPaladinChest", Gloves = "WallPaladinGloves", Pants = "WallPaladinGreaves", Boots = "WallPaladinBoots" },
	wall_guard = { Underarmor = "ArmingDoublet", Helmet = "WallPaladinHelm", Chest = "WallPaladinChest", Gloves = "WallPaladinGloves", Pants = "WallPaladinGreaves", Boots = "WallPaladinBoots" },
	flame_priest = { Underarmor = "Emberwrap", Pants = "PaddedHose" },
	asthopholean = { Underarmor = "VigilShirt", Pants = "PaddedHose", Belt = "LeatherBelt" },
	guild = { Underarmor = "GuildLivery", Pants = "VessinaHose" },
	montefalcor = { Underarmor = "MontefalcorTunic", Pants = "VessinaHose" },
	sangiovessa = { Underarmor = "SangiovessaDoublet", Pants = "VessinaHose", Chest = "VessinaChest", Gloves = "VessinaGloves", Boots = "VessinaBoots" },
	aglionero = { Underarmor = "AglioneroDoublet", Pants = "VessinaHose", Boots = "VessinaBoots" },
	baroleris = { Underarmor = "BarolerisCoat", Pants = "VessinaHose" },
	vessina_servant = { Underarmor = "LinenShirt", Pants = "VessinaHose" },
	vessina_guard = { Underarmor = "ArmingDoublet", Helmet = "VessinaHelm", Chest = "VessinaChest", Gloves = "VessinaGloves", Pants = "VessinaGreaves", Boots = "VessinaBoots" },
	new_wave = { Underarmor = "SyrahvorraJack", Pants = "LeatherBreeches" },
	fey = { Underarmor = "Brocade", Pants = "PaddedHose" },
	gladiator = { Underarmor = "FighterWraps", Chest = "GladiatorChest", Gloves = "GladiatorGloves", Pants = "GladiatorGreaves", Boots = "GladiatorBoots" },
	gladiator_bout = { Underarmor = "FighterWraps", Helmet = "GladiatorHelm", Chest = "GladiatorChest", Gloves = "GladiatorGloves", Pants = "GladiatorGreaves", Boots = "GladiatorBoots" },
	hired_blade = { Underarmor = "MailShirt", Pants = "MailChausses", Gloves = "WolfGloves", Boots = "WolfBoots" },

	-- the dead lord and the corrupted ----------------------------------------------------------------------------
	lord_varrow = { Underarmor = "ArmingDoublet", Helmet = "WardenCoif", Chest = "WardenHauberk", Gloves = "WardenGauntlets", Pants = "WardenChausses", Boots = "WardenSabatons", Belt = "WardenBelt" },
	lady_varrow = { Underarmor = "Brocade", Pants = "VessinaHose" },
	corrupted = { Underarmor = "Shroud", Pants = "PaddedHose" },
	mindflayer = { Underarmor = "Shroud", Pants = "AshLegBindings" },

	-- the City of Kairos: the living dress plainly, the continued in the old court's cloth; the watch wears the Fell Legion
	kairos_clerk = { Underarmor = "Brocade", Pants = "VessinaHose" },
	kairos_notary = { Underarmor = "Shroud", Pants = "VessinaHose" },
	kairos_lich = { Underarmor = "Brocade", Pants = "VessinaHose" },
	houndmaster = { Underarmor = "MailShirt", Chest = "FellLegionChest", Gloves = "FellLegionGloves", Pants = "MailChausses", Boots = "FellLegionBoots" },
	thinking_machine = { Underarmor = "LeatherJack", Pants = "LeatherBreeches" },
	-- foes on the road ---------------------------------------------------------------------------------------------
	bandit = { Underarmor = "LeatherJack", Chest = "WolfChest", Gloves = "WolfGloves", Pants = "LeatherBreeches", Boots = "WolfBoots" },
	raider = { Underarmor = "MailShirt", Helmet = "BoarHelm", Chest = "BoarChest", Pants = "LeatherBreeches", Boots = "BoarBoots" },
}

local notes: { [string]: string } = {
	mindflayer = "Stand-in until the FieldKeeper creature is in the place (NpcWorld spawn `flayer`, QuestFlow foe `flayer_fight`).",
	thinking_machine = "Stand-in: a Thinking Machine is grafted flesh built for one task. It stands on a grey human body "
		.. "until the models thread builds a construct.",
	lord_varrow = "Warden set: a lord handy with a sword, buried in his best, unburned (IX Hearthholm).",
}

return { outfits = outfits, notes = notes }
end
node("NpcOutfits", ROOT, "NpcOutfits.lua")
MODS["NpcWorld.lua"] = function(script)
--!strict
-- Purpose: where the lore NPCs stand, what they wear, which barks they speak; townsfolk extras; quest objects.
-- Dependencies: none (pure data). Read by NpcService (server) and LoreClient (barks, visibility).
-- Public API: returns { places, spawns, extras, objects, peoples }.
--
-- Placement: each place names marker(s) under Workspace.ElysiumMap.Locations (tried in order, the first found
-- wins) and an offset in studs from it. A Part tagged NpcPost with attribute NpcId = <spawn id> overrides the data
-- (the map thread hand-places those). All offsets here are proposals until the posts exist.

type Place = { anchors: { string }, offset: { number } }
type Spawn = {
	id: string,             -- unique in the world; also the NpcPost NpcId
	npc: string?,           -- lore NPC id (defaults to id)
	quest: string?,         -- questline whose NPC entry and greeting this spawn uses (defaults to the first that lists it)
	place: string?,         -- key of places (defaults to the lore NPC's place)
	offset: { number }?,    -- added to the place's offset
	outfit: string,         -- NpcOutfits key
	creature: string?,      -- a creature body (CreatureVisuals) worn instead of the outfit, once the place has it
	creatureGreeting: string?, -- the greeting node when it wears its creature body (a scene the stand-in would not show)
	race: string?,          -- RaceData id, when the lore people is not a playable people
	look: { [string]: any }?, -- RaceBodies look fields (skin, body, hideHair, beard, wears: FaceItems ids)
	barks: string?,         -- Barks.places key
	onlyWhen: { [string]: any }?, -- Condition: shown to (and talkable by) players for whom it holds
	faction: string?,       -- Factions id, shown in the journal
	face: number?,          -- yaw in degrees
	post: boolean?,         -- false: never stood at an NpcPost (a quest room, not the map's marker)
}

-- RaceData ids for lore peoples
local peoples: { [string]: string } = {
	Human = "Human", Dwarf = "Dwarf", Vampire = "Vampire", Werewolf = "Werewolf", HighElf = "HighElf",
	SwampbornElf = "WoodElf", Tiefling = "Tiefling", Orc = "Orc", Aesir = "Aesir", Vanir = "Vanir",
	Mindflayer = "Human", Unknown = "Human", None = "Human",
}

local function at(anchors: { string }, x: number, z: number, y: number?): Place
	return { anchors = anchors, offset = { x, y or 0, z } }
end

local HH = { "Hearthholm" }
local BREW = { "Brewham" }
local VES = { "Vessina Sangrata" }
local LUM = { "Lumengard" }
local KAI = { "The City of Kairos" }
local AST = { "Astorre City" }

local places: { [string]: Place } = {
	["hearthholm.green"] = at(HH, 0, 10),
	["hearthholm.wharf_path"] = at({}, 0, 0), -- only where the map has a marker of that name: the last stretch from the wharf
	["hearthholm.tavern"] = at(HH, 16, 6),
	["hearthholm.shrine_aranyi"] = at(HH, -22, 14),
	["hearthholm.smithy"] = at(HH, 20, -18),
	["hearthholm.mansion"] = at(HH, -8, -44),
	["hearthholm.mansion.desk"] = at(HH, -12, -50),
	["hearthholm.graveyard"] = at(HH, -20, -58), -- behind the manor; marked once the village stands on the coast
	["hearthholm.crypt_door"] = at(HH, -4, -54), -- the grate under the grave house
	["hearthholm.crypt"] = at(HH, -6, -64),
	["hearthholm.keep"] = at(HH, 6, -80),
	["hearthholm.keep_gate"] = at(HH, 6, -70), -- outside, before the great gate
	["hearthholm.keep_side_door"] = at(HH, 22, -72), -- outside, at the small door
	["hearthholm.keep.throne"] = at(HH, 6, -92),
	["hearthholm.carriage"] = at(HH, 44, 4), -- on the village's own road; the Gilded Path does not come here
	-- The crossroads where the coin road to Vessina leaves the Gilded Path. It needs a marker of this name once Hearthholm stands on the
	-- coast: the fallback is the old village edge, right only while the Path still passes the village.
	["gilded_path.vessina_road"] = at(HH, 40, -6),
	["gilded_path.waystation_fallowmere"] = at({ "Fallowmere", "Brewham Road", "Brewham" }, -30, 20),
	["gilded_path.worn_stretch"] = at({ "Brewham Road", "Brewham" }, 60, 0),
	-- the other waystations and the road works: only where the map has a marker of that name
	["gilded_path.waystation_astorre"] = at({}, 0, 0),
	["gilded_path.waystation_halfway"] = at({}, 0, 0),
	["gilded_path.waystation_last_lantern"] = at({}, 0, 0),
	["gilded_path.works_sirens_end"] = at({}, 0, 0),
	["gilded_path.works_wall_road"] = at({}, 0, 0),
	["orchard.wood_east_of_path"] = at({ "East Orchard Hamlet", "Brewham" }, 90, 30),
	["brewham.barley_mow"] = at(BREW, 10, 8),
	["brewham.behind_barley_mow"] = at(BREW, 14, 22),
	["brewham.fenner_maltings"] = at(BREW, -24, -12),
	["brewham.river_road_inn"] = at({ "Riverside Road", "Brewham" }, 30, -30),
	["auramvale.guildhall"] = at({ "Merchant's Guild Hall", "Auramvale" }, 0, 8),
	["auramvale.copper_steps"] = at({ "Lower Town Market", "Auramvale" }, -10, 0),
	["auramvale.river_wharves"] = at({ "Vintners' Quay", "Auramvale" }, 12, 0),
	["auramvale.scriveners_hall"] = at({ "Sundial Court", "Auramvale" }, 0, -10),
	["auramvale.arena"] = at({ "The Auramvale Arena", "Auramvale" }, 0, 14),
	["auramvale.fey_market"] = at({ "The Fey Stair", "Auramvale" }, 0, 6),
	["sedgecombe.green"] = at({ "Sedgecombe", "Riverside Hamlet" }, 0, 6),
	["sedgecombe.well"] = at({ "Sedgecombe", "Riverside Hamlet" }, 8, -4),
	["sedgecombe.tunnels.deep"] = at({ "Sedgecombe", "Riverside Hamlet" }, 10, -10, -14),
	["vessina.wine_gate"] = at({ "The Gilded Gate", "Vessina Sangrata" }, 0, 10),
	["vessina.aglionero_court"] = at(VES, -30, 10),
	["vessina.outside_walls.still"] = at({ "Vessina South Road", "Vessina Sangrata" }, 40, 60),
	["vessina.baroleris_salon"] = at({ "Palazzo Quarter", "Vessina Sangrata" }, 10, -6),
	["vessina.river_inn"] = at({ "Vintners' Row", "Vessina Sangrata" }, 0, 8),
	["vessina.river_scales"] = at({ "The Tariff House", "Vessina Sangrata" }, 0, 6),
	["vessina.nebbiarno_cellar"] = at({ "House Nebbiarno", "Vessina Sangrata" }, 0, 8),
	["vessina.sangiovessa_house"] = at({ "Palazzo Sangiovessa", "Palazzo Sanguinius", "Vessina Sangrata" }, 0, 10),
	["vessina.long_road"] = at({ "Wine Road", "Vessina Sangrata" }, 0, 40),
	["lumengard.gate"] = at(LUM, 0, 30),
	["lumengard.inquisition_hall"] = at({ "The Inquisition Citadel", "Lumengard" }, 0, 10),
	["lumengard.wall.third_reservoir"] = at({ "The Watch Corridor", "Lumengard" }, 0, -20),
	["lumengard.first_flame"] = at({ "Temple Quarter", "Lumengard" }, 0, 8),
	["lumengard.convoy"] = at({ "The Drill Yard", "Lumengard" }, 0, 12),
	-- Astorre City: the human plain below, the dwarven terraces above (offsets are guesses until NpcPosts)
	["astorre.lower_square"] = at(AST, 0, 30),
	["astorre.terraces"] = at(AST, -20, -40),
	["astorre.library"] = at(AST, 25, 10),
	["astorre.seam"] = at(AST, -40, -90),
	["astorre.deep_cellar"] = at(AST, 10, -20),
	-- Kairos: the four rings around the spire (offsets are guesses until the map places NpcPosts)
	["kairos.outer_ring"] = at(KAI, 0, 120),
	["kairos.second_ring"] = at(KAI, 70, 60),
	["kairos.third_ring"] = at(KAI, -60, 40),
	["kairos.atelier"] = at(KAI, -80, 10),
	["kairos.mortuary"] = at(KAI, -50, -20),
	["kairos.archive"] = at(KAI, 30, -30),
	["kairos.high_court"] = at(KAI, 0, -50),
}

local spawns: { Spawn } = {
	-- Hearthholm (The sealed keep) -------------------------------------------------------------------------------
	{ id = "joe", outfit = "keeper", barks = "hearthholm", faction = "hearthholm", look = { skin = 3, beard = "Walrus" } },
	{ id = "shrinekeeper", outfit = "shrine", barks = "hearthholm", faction = "hearthholm", look = { body = "Female", skin = 2 } },
	{ id = "smith", outfit = "smith", barks = "hearthholm", faction = "hearthholm", look = { beard = "Smith", wears = { "ForgeGoggles" } } },
	-- post = false: she is met in the throne room, never at an NpcPost by the keep's gate
	{ id = "lady", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep.throne", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, notFlag = "lady_defeated", marked = "hearthholm.crypt_door" } },
	{ id = "lady_gate", npc = "lady", quest = "sealed_keep", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep_gate", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, flag = "scene_lady_comes_out", notFlag = "lady_defeated", notMarked = "hearthholm.crypt_door" } },
	-- Brother Ancel walks the road and turns up in Brewham later
	{ id = "ancel", quest = "road_remembers", outfit = "viatic", faction = "viaticum", look = { beard = "Boxed", wears = { "RoadCoin" } } },
	{ id = "ancel_brewham", npc = "ancel", quest = "second_pour", place = "brewham.barley_mow", offset = { 4, 0, 3 },
		outfit = "viatic", faction = "viaticum", look = { beard = "Boxed", wears = { "RoadCoin" } } },
	-- The road (The road remembers) --------------------------------------------------------------------------------
	{ id = "aldith", outfit = "waystation", barks = "gilded_path", faction = "viaticum", look = { body = "Female", wears = { "GrownBand" } } },
	{ id = "crew_lead", outfit = "road_crew", barks = "gilded_path", faction = "viaticum", look = { wears = { "RoadCoin" } } },
	{ id = "hild", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { body = "Female", face = "Keen", skin = 1, brow = 4, marks = false, hair = "DutchBraids", hairDye = 8, wears = { "RoadCoin" } } },
	{ id = "perrin", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { face = "Gentle", skin = 2, brow = 3, hair = "Tousled", hairDye = 5, beard = "Chops", beardDye = 5 } },
	{ id = "berit", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { body = "Female", part = 2, face = "Hooded", skin = 2, brow = 1, hair = "SideBraid", hairDye = 12 } },
	{ id = "dorrin", outfit = "road_crew", barks = "road_works", faction = "viaticum",
		look = { face = "Stern", skin = 2, brow = 1, hair = "Topknot", hairDye = 2, beard = "Horseshoe", beardDye = 2 } },
	{ id = "sefa", outfit = "road_crew", barks = "road_works", faction = "viaticum",
		look = { body = "Female", face = "Keen", skin = 4, brow = 2, hair = "SlickBack", hairDye = 2, wears = { "RoadCoin" } } },
	{ id = "harl", outfit = "bandit", look = { beard = "Stubble" }, onlyWhen = { stageIs = { quest = "road_remembers", stage = "worn_stretch" }, notFlag = "harl_fight" } },
	{ id = "tobin", outfit = "viatic", faction = "viaticum",
		onlyWhen = { stageAtLeast = { quest = "road_remembers", stage = "off_road" } } },
	-- Brewham (The second pour) -------------------------------------------------------------------------------------
	{ id = "rosamund", outfit = "keeper", barks = "brewham", faction = "brewham", look = { body = "Female", wears = { "HopSprig" } } },
	{ id = "wat", outfit = "labourer", barks = "brewham", faction = "brewham", look = { beard = "Chops", wears = { "HopSprig" } } },
	{ id = "corrado", outfit = "montefalcor", faction = "h_montefalcor", look = { beard = "Court" } },
	-- Auramvale (Thirty names) -----------------------------------------------------------------------------------------
	{ id = "mistress", outfit = "guild", look = { body = "Female" }, barks = "auramvale", faction = "guild" },
	{ id = "bettine", outfit = "villager_c", barks = "auramvale", faction = "mafia", look = { body = "Female", skin = 2 } },
	{ id = "lucan", outfit = "wharf", barks = "auramvale", faction = "mafia" },
	{ id = "ottilie", outfit = "sister", look = { body = "Female" }, barks = "auramvale", faction = "mafia" },
	{ id = "champion", outfit = "gladiator", barks = "auramvale", faction = "mafia", race = "Orc" },
	{ id = "stallkeeper", outfit = "fey", race = "HighElf" },
	-- Sedgecombe (The quiet village) ------------------------------------------------------------------------------------
	{ id = "nell", outfit = "child" },
	{ id = "reeve", outfit = "villager", look = { skin = 1, beard = "Full", beardDye = 11, hairDye = 11 } },
	{ id = "flayer", outfit = "mindflayer", creature = "FieldKeeper", creatureGreeting = "flayer_meet", race = "Human", look = { skin = 6, hideHair = true },
		onlyWhen = { stageAtLeast = { quest = "quiet_village", stage = "tunnels" }, notFlag = "flayer_fight" } },
	-- Vessina Sangrata (The host drinks last) ----------------------------------------------------------------------------
	{ id = "ilaria", outfit = "vessina_servant", barks = "vessina", faction = "h_sangiovessa" },
	{ id = "cassio", outfit = "aglionero", barks = "vessina", faction = "h_aglionero" },
	{ id = "teo", outfit = "new_wave", faction = "new_wave", look = { beard = "Stubble" } },
	{ id = "livia", outfit = "baroleris", barks = "vessina", faction = "h_baroleris" },
	{ id = "saule", outfit = "inquisition_agent", faction = "inquisition", look = { beard = "Handlebar" } },
	{ id = "sanguinius", outfit = "sangiovessa", faction = "h_sangiovessa" },
	-- Lumengard and the Wall (The eleventh day) ------------------------------------------------------------------------------
	{ id = "holt", outfit = "inquisitor", barks = "lumengard", faction = "inquisition" },
	{ id = "holt_hearthholm", npc = "holt", quest = "eleventh_day", place = "hearthholm.keep_gate", offset = { 7, 0, 5 },
		outfit = "inquisitor", faction = "inquisition",
		onlyWhen = { stageAtLeast = { quest = "eleventh_day", stage = "convoy" } } },
	{ id = "venn", outfit = "wall_paladin", barks = "lumengard", faction = "paladins", look = { beard = "Boxed" } },
	{ id = "pell", outfit = "flame_priest", barks = "lumengard", faction = "asthopholean" },
	{ id = "corwen", place = "lumengard.convoy", offset = { 5, 0, 0 }, outfit = "hired_blade",
		onlyWhen = { notFlag = "met_thirteenth" } },
	{ id = "cleric", outfit = "asthopholean", faction = "asthopholean", look = { beard = "Strap" } },
	-- Astorre City (The seam not mined) ---------------------------------------------------------------------------------
	{ id = "tolliver", outfit = "labourer", barks = "astorre", faction = "astorre", look = { beard = "Full" } },
	{ id = "gunnhild", outfit = "smith", barks = "astorre", faction = "astorre", look = { body = "Female", wears = { "ForgeGoggles" } } },
	{ id = "orrin", outfit = "scholar", faction = "astorre", look = { beard = "OnePlait", beardDye = 11, hairDye = 11 } },
	{ id = "haggler", outfit = "hired_blade", barks = "astorre", look = { wears = { "TrophyTooth" } } },
	-- The City of Kairos (The fog parts) ---------------------------------------------------------------------------------
	{ id = "hesper", outfit = "kairos_clerk", barks = "kairos", faction = "spire" },
	{ id = "corvin", outfit = "kairos_notary", barks = "kairos", faction = "spire", look = { skin = 6, beard = "Pencil" } },
	{ id = "ysolde", outfit = "houndmaster", barks = "kairos", faction = "spire" },
	{ id = "nim", outfit = "labourer", faction = "rebellion", onlyWhen = { stageAtLeast = { quest = "fog_parts", stage = "courier" } } },
	{ id = "soulful", outfit = "kairos_notary", faction = "rebellion", look = { skin = 6 }, onlyWhen = { flag = "warned_courier" } },
	{ id = "sorter", outfit = "thinking_machine", look = { skin = 6 } },
	{ id = "luprecal", outfit = "kairos_lich", faction = "spire", look = { skin = 6 } },
}

-- Townsfolk: no talk, only walk-past barks. Plain underarmour (owner's rule) and a few in armour where it suits.
type Extra = { id: string, name: string, role: string, place: string, onlyWhen: any?, offset: { number }, outfit: string,
	race: string?, look: { [string]: any }?, barks: string?, face: number?, needs: string?, act: string?, hush: boolean? }
-- The book: Hearthholm's children, elders and wounded are shut in the keep when the story begins. So the village is quiet
-- and only grown people are about until this player has brought them out; then the rest come back to the green.
local FREED = { stageAtLeast = { quest = "sealed_keep", stage = "aftermath" } }

local extras: { Extra } = {
	{ id = "hh_villager_1", name = "Milkmaid", role = "Hearthholm", place = "hearthholm.green", offset = { -6, 0, 2 }, outfit = "villager", barks = "hearthholm",
		look = { body = "Female", face = "Bright", skin = 2, brow = 3, hair = "SlickBack", hairDye = 5 } },
	{ id = "hh_villager_2", name = "Villager", role = "Hearthholm", place = "hearthholm.green", offset = { 7, 0, -3 }, outfit = "villager_b", barks = "hearthholm",
		look = { face = "Sly", skin = 4, brow = 2, hair = "LowBun", hairDye = 2 } },
	{ id = "hh_stall", name = "Stallkeeper", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "hearthholm",
		look = { body = "Female", face = "Bright", skin = 3, brow = 1, hair = "CrownBraid", hairDye = 11 } },
	{ id = "hh_farmhand", name = "Farmhand", role = "Hearthholm", place = "hearthholm.green", offset = { 2, 0, 9 }, outfit = "labourer", race = "Dwarf", barks = "hearthholm",
		look = { face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Wild", beardDye = 6 } },
	-- the rest of the village: LifeData gives them their day, so they need the new village
	{ id = "hh_talker_1", name = "Villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager", barks = "hearthholm",
		look = { face = "Bright", skin = 3, brow = 1, hair = "Balding", hairDye = 3, beard = "Chops", beardDye = 3 } },
	{ id = "hh_talker_2", name = "Villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager_b", barks = "hearthholm",
		look = { body = "Female", face = "Sly", skin = 2, brow = 3, hair = "CrownBraid", hairDye = 6 } },
	{ id = "hh_oldman", name = "Old villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager_c", barks = "hearthholm",
		look = { face = "Gentle", skin = 2, brow = 5, hair = "LowTied", hairDye = 12, beard = "Full", beardDye = 12 } },
	{ id = "hh_child_1", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { face = "Bright", skin = 4, brow = 1, hair = "Tousled", hairDye = 3 } },
	{ id = "hh_child_2", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { face = "Bright", skin = 1, brow = 3, hair = "TwinBraids", hairDye = 8 } },
	{ id = "hh_carrier", name = "Carrier", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "labourer", barks = "hearthholm",
		look = { face = "Steady", skin = 6, brow = 2, hair = "Crew", hairDye = 2 } },
	{ id = "hh_waller", name = "Waller", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "hearthholm",
		look = { face = "Stern", skin = 2, brow = 1, hair = "SlickBack", hairDye = 10, beard = "Smith", beardDye = 10 } },
	-- by the water, so only once the map has the wharf
	{ id = "hh_fisher", name = "Fisher", onlyWhen = FREED, role = "Hearthholm", place = "hearthholm.wharf_path", offset = { 7, 0, 3 }, outfit = "wharf", barks = "hearthholm",
		look = { face = "Weary", skin = 5, brow = 2, hair = "Crew", hairDye = 10, beard = "Boxed", beardDye = 10 } },
	{ id = "gp_pilgrim", name = "Pilgrim", role = "On the Gilded Path", place = "gilded_path.vessina_road", offset = { 8, 0, 6 }, outfit = "villager_c", barks = "gilded_path",
		look = { face = "Gentle", skin = 2, brow = 5, hair = "SlickBack", hairDye = 12 } },
	{ id = "gp_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.waystation_fallowmere", offset = { 6, 0, -4 }, outfit = "labourer", race = "Orc", barks = "gilded_path", look = { beard = "Circle" } },
	{ id = "ws_priest", name = "Road priest", role = "Between two walks", place = "gilded_path.waystation_astorre", offset = { 6, 0, 3 }, outfit = "viatic", barks = "gilded_path",
		look = { face = "Gentle", skin = 3, brow = 1, hair = "LowTied", hairDye = 10, beard = "Full", beardDye = 10, wears = { "RoadCoin" } } },
	{ id = "ws_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.waystation_halfway", offset = { 6, 0, 3 }, outfit = "labourer", race = "Dwarf", barks = "gilded_path",
		look = { face = "Sly", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Wild", beardDye = 6 } },
	{ id = "ws_paladin", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.waystation_last_lantern", offset = { 6, 0, 3 }, outfit = "wall_paladin", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 1, hair = "Crew", hairDye = 3, beard = "Stubble", beardDye = 3 } },
	{ id = "rw_mason", name = "Mason", role = "Viatic road crew", place = "gilded_path.works_sirens_end", offset = { -5, 0, 3 }, outfit = "road_crew", race = "Dwarf", barks = "road_works",
		look = { face = "Keen", skin = 2, brow = 3, hair = "Balding", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "rw_novice", name = "Novice", role = "Six months on the road", place = "gilded_path.works_sirens_end", offset = { 5, 0, 4 }, outfit = "waystation", race = "Tiefling", barks = "road_works",
		look = { face = "Bright", skin = 1, brow = 1, hair = "Pixie", hairDye = 5, wears = { "RoadCoin" } } },
	{ id = "rw_paver", name = "Paver", role = "Viatic road crew", place = "gilded_path.works_wall_road", offset = { -5, 0, 3 }, outfit = "road_crew", race = "Orc", barks = "road_works",
		look = { face = "Weary", skin = 1, brow = 2, hair = "SweptUndercut", hairDye = 3, beard = "Stubble", beardDye = 3 } },
	{ id = "rw_coinlayer", name = "Coin layer", role = "Viatic road crew", place = "gilded_path.works_wall_road", offset = { 5, 0, 4 }, outfit = "road_crew", barks = "road_works",
		look = { face = "Steady", skin = 6, brow = 2, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	-- travellers: LifeData walks them along the road; they exist only once the map marks the new crossroads
	{ id = "tr_priest", name = "Road priest", role = "Walking the road", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "viatic", race = "Aesir", barks = "gilded_path",
		look = { face = "Steady", skin = 1, brow = 2, hair = "LowBun", hairDye = 9, wears = { "RoadCoin" } } },
	{ id = "tr_pilgrim", name = "Pilgrim", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager_c", race = "Dwarf", barks = "gilded_path",
		look = { face = "Bright", skin = 3, brow = 1, hair = "Tousled", hairDye = 6 } },
	{ id = "tr_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 2, brow = 2, hair = "SweptUndercut", hairDye = 2, beard = "Circle", beardDye = 2 } },
	{ id = "tr_trader", name = "Trader", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "gilded_path",
		look = { face = "Sly", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "wine_drover", name = "Drover", role = "With the wine from Vessina", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "gilded_path",
		look = { face = "Steady", skin = 2, brow = 1, hair = "Balding", hairDye = 6, beard = "Full", beardDye = 6 } },
	{ id = "goods_drover", name = "Drover", role = "With goods from Astorre", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", barks = "gilded_path",
		look = { face = "Steady", skin = 4, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "hay_drover", name = "Drover", role = "With hay for Brewham", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", barks = "gilded_path",
		look = { body = "Female", face = "Bright", skin = 2, brow = 3, hair = "SideBraid", hairDye = 5 } },
	{ id = "tr_singer", name = "Traveller", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager", race = "Tiefling", barks = "gilded_path",
		look = { face = "Bright", skin = 2, brow = 1, hair = "Pixie", hairDye = 5 } },
	{ id = "tr_elf", name = "Traveller", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "scholar", race = "WoodElf", barks = "gilded_path",
		look = { face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 3 } },
	{ id = "tr_paladin_out", name = "Paladin of the Wall", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "HighElf", barks = "gilded_path",
		look = { face = "Stern", skin = 2, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "tr_paladin_home", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 2, hair = "Crew", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "tr_cleric", name = "Cleric", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "asthopholean", barks = "gilded_path",
		look = { face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2 } },
	{ id = "br_drinker", name = "Drinker", role = "Brewham", place = "brewham.barley_mow", offset = { -5, 0, 2 }, outfit = "villager_b", barks = "brewham" },
	{ id = "br_maltster", name = "Maltster", role = "Brewham", place = "brewham.fenner_maltings", offset = { 5, 0, 3 }, outfit = "labourer", barks = "brewham", look = { wears = { "HopSprig" } } },
	{ id = "au_porter", name = "Porter", role = "Auramvale", place = "auramvale.river_wharves", offset = { -6, 0, 2 }, outfit = "wharf", race = "Orc", barks = "auramvale", look = { beard = "Horseshoe" } },
	{ id = "au_clerk", name = "Guild clerk", role = "Auramvale", place = "auramvale.guildhall", offset = { 6, 0, 2 }, outfit = "guild", race = "Tiefling", barks = "auramvale", look = { wears = { "RoseGlasses" } } },
	{ id = "au_watch", name = "Guild watch", role = "Auramvale", place = "auramvale.guildhall", offset = { -6, 0, 5 }, outfit = "hired_blade", barks = "auramvale" },
	-- Sedgecombe: they stand together and talk, fall silent while a player is near, and carry on afterwards. No lines of their own.
	{ id = "sc_villager", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 6, 0, 2 }, face = -117, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 2, brow = 4, hair = "LowBun", hairDye = 9 } },
	{ id = "sc_villager_2", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 10, 0, 2 }, face = 117, outfit = "villager_b", act = "talk", hush = true,
		look = { face = "Gentle", skin = 5, brow = 4, hair = "Pixie", hairDye = 3 } },
	{ id = "sc_villager_3", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 8, 0, 5.5 }, face = 0, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 3, brow = 4, hair = "Crew", hairDye = 6, beard = "Full", beardDye = 6 } },
	{ id = "as_market", name = "Market woman", role = "Astorre", place = "astorre.lower_square", offset = { 7, 0, 3 }, outfit = "villager_b", barks = "astorre",
		look = { face = "Proud", skin = 3, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "as_terrace", name = "Householder", role = "Astorre, the terraces", place = "astorre.lower_square", offset = { -7, 0, 5 }, outfit = "labourer", race = "Dwarf", barks = "astorre",
		look = { face = "Stern", skin = 2, brow = 3, hair = "SlickBack", hairDye = 2, beard = "OnePlait", beardDye = 2 } },
	{ id = "as_student", name = "Student", role = "Astorre", place = "astorre.library", offset = { 6, 0, 3 }, outfit = "scholar", race = "Tiefling", barks = "astorre",
		look = { face = "Keen", skin = 1, brow = 1, hair = "Tousled", hairDye = 2 } },
	{ id = "ve_guard", name = "House guard", role = "Vessina Sangrata", place = "vessina.wine_gate", offset = { 6, 0, 0 }, outfit = "vessina_guard", race = "Vampire", barks = "vessina" },
	{ id = "ve_servant", name = "Servant", role = "Vessina Sangrata", place = "vessina.wine_gate", offset = { -6, 0, 2 }, outfit = "vessina_servant", barks = "vessina", look = { wears = { "DuskVeil" } } },
	{ id = "lu_guard", name = "Paladin of the Wall", role = "Lumengard", place = "lumengard.gate", offset = { 6, 0, 0 }, outfit = "wall_guard", barks = "lumengard", look = { wears = { "WallGuard" } } },
	{ id = "lu_guard_2", name = "Paladin of the Wall", role = "Lumengard", place = "lumengard.gate", offset = { -6, 0, 0 }, outfit = "wall_guard", race = "Aesir", barks = "lumengard", look = { beard = "Forked" } },
	{ id = "lu_cleric", name = "Cleric", role = "Lumengard", place = "lumengard.first_flame", offset = { 6, 0, 3 }, outfit = "asthopholean", barks = "lumengard" },
}

-- Quest objects: an invisible anchor with a prompt (the map draws the thing itself), or a rig (people to lead out).
--   node: a dialogue node in quest; doc: a document in quest, opened directly; effects: applied on use;
--   toast: an interface line shown on use; when: Condition to show it to a player; once: hidden after use.
type Object = { id: string, name: string, prompt: string, quest: string, place: string, offset: { number }?,
	node: string?, doc: string?, effects: { any }?, toast: string?, when: { [string]: any }?, once: boolean?,
	rig: { outfit: string, race: string?, look: { [string]: any }? }? }
local objects: { Object } = {
	{ id = "joes_notice", name = "Notice", prompt = "Read", quest = "sealed_keep", place = "hearthholm.tavern",
		offset = { -3, 2, 0 }, node = "notice_door" },
	{ id = "lords_desk", name = "The lord's desk", prompt = "Search", quest = "sealed_keep", place = "hearthholm.mansion.desk",
		node = "mansion_box", when = { stageAtLeast = { quest = "sealed_keep", stage = "mansion" }, marked = "hearthholm.crypt_door" } },
	{ id = "crypt_door", name = "The grave house", prompt = "Look", quest = "sealed_keep", place = "hearthholm.crypt_door",
		node = "grave_house", when = { stageIs = { quest = "sealed_keep", stage = "mansion" }, marked = "hearthholm.crypt_door" } },
	{ id = "lord_bier", name = "The lord's pyre", prompt = "Look", quest = "sealed_keep", place = "hearthholm.graveyard",
		node = "lord_bier", when = { stageIs = { quest = "sealed_keep", stage = "mansion" }, notMarked = "hearthholm.crypt_door" } },
	{ id = "side_door", name = "The side door", prompt = "Unlock", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 0, 2, 0 },
		node = "side_door", when = { stageIs = { quest = "sealed_keep", stage = "household" }, notFlag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_1", name = "Old Marta", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { -7, 0, 0 },
		rig = { outfit = "villager_c", look = { skin = 2 } }, effects = { { setFlag = "household_1" } }, once = true,
		toast = "Marta knows her own name. You walk her to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	{ id = "survivor_2", name = "A boy", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { 0, 0, 6 },
		rig = { outfit = "child" }, effects = { { setFlag = "household_2" } }, once = true,
		toast = "He asks for his mother. That is a good sign. You walk him to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	{ id = "survivor_3", name = "A wounded guard", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { 6.5, 0, -2 },
		rig = { outfit = "hired_blade" }, effects = { { setFlag = "household_3" } }, once = true,
		toast = "He is cold, and he complains about it. You help him to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	-- the same three, when they come out at the side door
	{ id = "survivor_1_out", name = "Old Marta", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { -4, 0, 4 },
		rig = { outfit = "villager_c", look = { skin = 2 } }, effects = { { setFlag = "household_1" } }, once = true,
		toast = "Marta knows her own name. You send her across the green to Joe.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_2_out", name = "A boy", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 0, 0, 5 },
		rig = { outfit = "child" }, effects = { { setFlag = "household_2" } }, once = true,
		toast = "He asks for his mother. That is a good sign. You send him across the green to Joe.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_3_out", name = "A wounded guard", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 4, 0, 4 },
		rig = { outfit = "hired_blade" }, effects = { { setFlag = "household_3" } }, once = true,
		toast = "He is cold, and he complains about it. You help him to the nearest bench.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "waystation_song", name = "Chalked song", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { 4, 2, -2 }, doc = "tavern_song" },
	{ id = "waystation_lesson", name = "The first lesson", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { -4, 2, -2 }, doc = "first_lesson" },
	{ id = "works_notice", name = "Notice board", prompt = "Read", quest = "road_remembers", place = "gilded_path.works_sirens_end",
		offset = { 0, 2, -5 }, doc = "works_notice" },
	{ id = "tobin_letter", name = "Brother Tobin's letter", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { 0, 2, -4 }, doc = "tobin_letter", when = { stageAtLeast = { quest = "road_remembers", stage = "letters" } } },
	{ id = "barley_mow_tracks", name = "Cart tracks", prompt = "Look", quest = "second_pour", place = "brewham.behind_barley_mow",
		node = "trail_barley", when = { stageIs = { quest = "second_pour", stage = "trail" } } },
	{ id = "brewham_song", name = "The Brewham song", prompt = "Read", quest = "second_pour", place = "brewham.barley_mow",
		offset = { -2, 2, -3 }, doc = "tavern_song", when = { flag = "brewham_friend" } },
	{ id = "fund_ledger", name = "Road fund ledger", prompt = "Read", quest = "second_pour", place = "brewham.barley_mow",
		offset = { 2, 1, -3 }, doc = "fund_ledger", when = { stageAtLeast = { quest = "second_pour", stage = "factor" } } },
	{ id = "fey_chalk", name = "Chalk on a door", prompt = "Look", quest = "thirty_names", place = "auramvale.fey_market",
		offset = { -6, 2, 0 }, node = "fey_signs", when = { stageAtLeast = { quest = "thirty_names", stage = "market" } } },
	{ id = "survey_card", name = "Survey card", prompt = "Read", quest = "quiet_village", place = "sedgecombe.tunnels.deep",
		offset = { -6, 0, 0 }, doc = "university_note", when = { stageAtLeast = { quest = "quiet_village", stage = "tunnels" } } },
	{ id = "toll_slip", name = "Toll slip", prompt = "Read", quest = "host_drinks_last", place = "vessina.river_scales",
		doc = "toll_slip", when = { stageAtLeast = { quest = "host_drinks_last", stage = "still" } } },
	{ id = "astorre_seam", name = "The seam", prompt = "Look", quest = "seam_not_mined", place = "astorre.seam",
		node = "seam_look", when = { stageIs = { quest = "seam_not_mined", stage = "survey" } } },
	{ id = "kairos_berth", name = "An empty berth", prompt = "Look", quest = "fog_parts", place = "auramvale.river_wharves",
		offset = { 10, 0, 6 }, node = "ferryman_berth", effects = { { startQuest = "fog_parts" } },
		when = { questDone = "eleventh_day", stageBefore = { quest = "fog_parts", stage = "fog" } } },
	{ id = "nebbiarno_door", name = "A black iron door", prompt = "Look", quest = "host_drinks_last", place = "vessina.nebbiarno_cellar",
		node = "nebbiarno_door", when = { stageIs = { quest = "host_drinks_last", stage = "chamber" } } },
}

-- Things the map puts in the world for as long as a part of the story lasts: the tag on them is their id, goneWhen = a
-- Condition; the player for whom it holds no longer sees them.
local scenery: { { id: string, goneWhen: { [string]: any } } } = {
	{ id = "HearthholmBedroll", goneWhen = FREED }, -- nobody sleeps on the green once the keep is open
}

return { places = places, spawns = spawns, extras = extras, scenery = scenery, objects = objects, peoples = peoples }
end
node("NpcWorld", ROOT, "NpcWorld.lua")
MODS["shared/LifeActs.lua"] = function(script)
--!strict
-- Purpose: how townsfolk look while they do something: a resting pose per act plus small swings, laid over the movement
--   layer (Locomotion) that already breathes, walks and looks about.
-- Dependencies: none (pure data). Joint keys and signs are WeaponAnims.Joints: +x lifts an arm or a thigh forward.
-- tool = the LifeProps entry in their hand, set = one in front of them; burst = sparks or straw once per swing: kind (LoreUiConfig.Life.Bursts), every = swings
--   per second, phase = when in the swing, at = studs from the body's middle (x right, y up, z back).
-- Public API: LifeActs[act] = { pose = { [joint] = { x, y, z } }, swing = { [joint] = { x, y, z, perSecond, phase } }?, sit = true?, kneel = true?, ground = true?, tool?, set?, burst? }.

type Act = { pose: { [string]: { number } }, swing: { [string]: { number } }?, sit: boolean?, kneel: boolean?, ground: boolean?, tool: string?, set: string?, burst: Burst? }
type Burst = { kind: string, every: number, phase: number, at: { number } }

local SIT = { RH = { 88, 0, 5 }, LH = { 86, 0, -6 }, RK = { -86, 0, 0 }, LK = { -80, 0, 0 } }

local function sitting(arms: { [string]: { number } }): { [string]: { number } }
	local out = table.clone(SIT)
	for joint, a in pairs(arms) do
		out[joint] = a
	end
	return out
end

local acts: { [string]: Act } = {
	stand = { pose = {} },
	play = { pose = {} }, -- children: LifePath runs them about, the movement layer does the rest
	-- hands low in front, a word now and then with one hand
	talk = { pose = { RS = { 24, -14, 0 }, RE = { 62, 0, 0 }, LS = { 10, 0, -4 }, LE = { 16, 0, 0 } },
		swing = { RS = { 9, 0, 0, 0.45, 0 }, RE = { 14, 0, 0, 0.7, 0.3 }, N = { 4, 6, 0, 0.31, 0.6 } } },
	-- long pulls through the rows
	rake = { pose = { RS = { 46, -10, 0 }, RE = { 40, 0, 0 }, LS = { 62, 12, 0 }, LE = { 24, 0, 0 }, W = { -14, 0, 0 }, N = { -8, 0, 0 } },
		swing = { RS = { 16, 0, 0, 0.42, 0 }, LS = { 18, 0, 0, 0.42, 0 }, W = { 7, 5, 0, 0.42, 0.25 } },
		tool = "rake", burst = { kind = "straw", every = 0.42, phase = 0.75, at = { -1.4, -2.8, -3.6 } } },
	-- low beside the animal, hands in turn
	milk = { pose = sitting({ RS = { 58, 0, 0 }, RE = { 26, 0, 0 }, LS = { 58, 0, 0 }, LE = { 26, 0, 0 }, W = { -16, 0, 0 }, N = { -10, 0, 0 } }),
		swing = { RE = { 13, 0, 0, 1.1, 0 }, LE = { 13, 0, 0, 1.1, 0.5 } }, sit = true },
	-- hand over hand on the well rope
	draw = { pose = { RS = { 74, -16, 0 }, RE = { 44, 0, 0 }, LS = { 74, 16, 0 }, LE = { 44, 0, 0 }, W = { -8, 0, 0 }, N = { -12, 0, 0 } },
		swing = { RS = { 26, 0, 0, 0.55, 0 }, LS = { 26, 0, 0, 0.55, 0.5 }, W = { 5, 0, 0, 1.1, 0 } } },
	-- one hand offers, the other counts
	trade = { pose = { RS = { 58, 8, 0 }, RE = { 28, 0, 0 }, LS = { 30, 14, 0 }, LE = { 62, 0, 0 } },
		swing = { RS = { 10, 6, 0, 0.23, 0 }, LE = { 8, 0, 0, 0.6, 0.2 }, N = { 0, 10, 0, 0.17, 0 } } },
	-- net or cloth in the lap, small quick hands
	mend = { pose = sitting({ RS = { 40, -16, 0 }, RE = { 64, 0, 0 }, LS = { 40, 16, 0 }, LE = { 64, 0, 0 }, W = { -8, 0, 0 }, N = { -20, 0, 0 } }),
		swing = { RE = { 10, 0, 0, 0.8, 0 }, RS = { 6, 0, 0, 0.8, 0.25 } }, sit = true },
	-- hammer up, then down hard: two swings of different speed never look like a clock
	hammer = { pose = { RS = { 78, 0, 0 }, RE = { 62, 0, 0 }, LS = { 40, 8, 0 }, LE = { 34, 0, 0 }, W = { -10, 0, 0 }, N = { -14, 0, 0 } },
		swing = { RS = { 34, 0, 0, 0.75, 0 }, RE = { 26, 0, 0, 0.75, 0.08 }, W = { 6, 0, 0, 0.75, 0.5 } },
		tool = "hammer", set = "iron", burst = { kind = "sparks", every = 0.75, phase = 0.72, at = { 0, 0.8, -2.9 } } },
	sweep = { pose = { RS = { 44, -12, 0 }, RE = { 48, 0, 0 }, LS = { 36, 14, 0 }, LE = { 30, 0, 0 }, W = { -10, 0, 0 } },
		swing = { W = { 0, 12, 0, 0.5, 0 }, RS = { 6, 8, 0, 0.5, 0 }, LS = { 6, 8, 0, 0.5, 0 } } },
	-- on one knee, a coin pushed into the road with the thumb, and a moment more
	press = { pose = { LH = { 90, 0, 8 }, LK = { -90, 0, 0 }, RH = { 2, 0, 0 }, RK = { -88, 0, 0 }, W = { -22, 0, 0 }, N = { -14, 0, 0 },
		RS = { 48, -12, 0 }, RE = { 30, 0, 0 }, LS = { 26, 6, 0 }, LE = { 34, 0, 0 } }, swing = { RS = { 7, 0, 0, 0.3, 0 }, W = { 4, 0, 0, 0.3, 0.1 } }, kneel = true, tool = "coin" },
	-- on one knee at a wall: mortar on, stroke, and look at it
	lay = { pose = { LH = { 90, 0, 8 }, LK = { -90, 0, 0 }, RH = { 2, 0, 0 }, RK = { -88, 0, 0 }, W = { -8, 0, 0 }, N = { -10, 0, 0 },
		RS = { 66, -8, 0 }, RE = { 26, 0, 0 }, LS = { 40, 8, 0 }, LE = { 30, 0, 0 } },
		swing = { RS = { 6, 16, 0, 0.36, 0 }, W = { 3, 6, 0, 0.36, 0.1 }, N = { 3, 5, 0, 0.09, 0 } }, kneel = true, tool = "trowel" },
	pray = { pose = { RS = { 44, -30, 0 }, RE = { 68, 0, 0 }, LS = { 44, 30, 0 }, LE = { 68, 0, 0 }, N = { -22, 0, 0 } },
		swing = { N = { 3, 0, 0, 0.12, 0 } } },
	sit = { pose = sitting({ RS = { 28, -6, 0 }, RE = { 26, 0, 0 }, LS = { 28, 6, 0 }, LE = { 26, 0, 0 } }), swing = { N = { 2, 12, 0, 0.09, 0 } }, sit = true },
	-- down on the verge, arms on the knees
	sit_ground = { pose = { RH = { 112, 0, 8 }, LH = { 104, 0, -8 }, RK = { -78, 0, 0 }, LK = { -66, 0, 0 }, W = { -12, 0, 0 }, N = { -14, 0, 0 },
		RS = { 62, -6, 0 }, RE = { 22, 0, 0 }, LS = { 58, 6, 0 }, LE = { 24, 0, 0 } }, swing = { N = { 3, 7, 0, 0.06, 0 } }, ground = true },
	-- a cup to the mouth, slowly, and down again
	drink = { pose = sitting({ RS = { 42, -10, 0 }, RE = { 66, 0, 0 }, LS = { 26, 6, 0 }, LE = { 30, 0, 0 } }),
		swing = { RS = { 22, 0, 0, 0.07, 0 }, RE = { 34, 0, 0, 0.07, 0 }, N = { 6, 5, 0, 0.07, 0 } }, sit = true, tool = "bowl" },
	-- in front of the fire: both palms to the warmth, rubbed together now and then, weight from foot to foot
	warm = { pose = { RS = { 58, -8, 0 }, RE = { 30, 0, 0 }, LS = { 56, 8, 0 }, LE = { 32, 0, 0 }, W = { -5, 0, 0 }, N = { -8, 0, 0 } },
		swing = { RS = { 3, 7, 0, 0.16, 0 }, LS = { 3, -7, 0, 0.16, 0 }, W = { 0, 0, 2.5, 0.05, 0 }, N = { 3, 9, 0, 0.07, 0.4 } } },
	-- on a bench by the fire, telling somebody about the day
	sit_talk = { pose = sitting({ RS = { 34, -10, 0 }, RE = { 56, 0, 0 }, LS = { 26, 6, 0 }, LE = { 28, 0, 0 }, W = { -6, 0, 0 } }),
		swing = { RS = { 10, 4, 0, 0.4, 0 }, RE = { 16, 0, 0, 0.63, 0.3 }, N = { 4, 14, 0, 0.13, 0 } }, sit = true },
}

-- What the arms do on the way with something in them (LifeProps); the legs go on walking.
acts.carry_pail = { pose = { LS = { 6, 0, -9 }, LE = { 8, 0, 0 }, W = { 0, 0, 4 } }, tool = "pail" }
acts.carry_basket = { pose = { RS = { 40, -14, 0 }, RE = { 58, 0, 0 }, LS = { 40, 14, 0 }, LE = { 58, 0, 0 }, W = { 4, 0, 0 } }, tool = "basket" }
acts.carry_catch = { pose = { RS = { 40, -14, 0 }, RE = { 56, 0, 0 }, LS = { 40, 14, 0 }, LE = { 56, 0, 0 }, W = { 4, 0, 0 } }, tool = "catch" }

-- A passer-by greeted: the right hand goes up once (LoreClient fades it in and out over whatever else is going on).
acts.greet = { pose = { RS = { 128, 0, 16 }, RE = { 34, 0, 0 } }, swing = { RE = { 14, 0, 8, 1.6, 0 } } }

return acts
end
node("LifeActs", ROOT, "shared/LifeActs.lua")
MODS["shared/LifeData.lua"] = function(script)
--!strict
-- Purpose: the day plans of townsfolk, animals and wagons: who is where at which hour, and what they do there.
-- Dependencies: none (pure data). Spots and lanes come from LifeMaps, acts from LifeActs, the sums from LifePath.
-- Public API: returns { towns = { [town] = Town } }.
--
-- A plan is a list of { hour they set off, spot (or a list to pick one from each day), what they do there, what they carry there? }; "home" means
-- indoors and out of sight. days = { plan, plan } alternates between days (a traveller goes up one day, back the next).
-- Dogs, oxen and wagons use the same rows: with = the one they follow, behind = studs, gait = true walks on legs. Sheep, cows
-- and hens that wander are in LifeMaps (graze). The model
-- they move carries the tag LifeMover and the attribute LifeId.
-- side = studs to the right of the lane's middle, so people who meet pass each other.
-- behind, without with = seconds after the other child in a game of "play".
-- cover = the door they run to when it rains; without one they stay out in it.
-- People who belong to a quest never leave the place the quest names: they only change what they do there.

type Person = { speed: number?, day: { { any } }?, days: { { { any } } }?, with: string?, behind: number?, side: number?, gait: boolean?, cover: string? }
type Town = { needs: string, people: { [string]: Person } } -- needs: a place the map must mark before the plan runs

local WALK = 5 -- studs per second: a stroll (a player runs at 16)

local towns: { [string]: Town } = {
	hearthholm = {
		needs = "hearthholm.graveyard",
		people = {
			joe = { speed = WALK, day = {
				{ 6, "tavern_door", "sweep" }, { 9, "tavern_door", "stand" }, { 16, "tavern_door", "talk" }, { 22, "tavern_door", "stand" },
			} },
			shrinekeeper = { speed = WALK, day = { { 5.5, "shrine", "pray" }, { 8, "shrine", "stand" }, { 14, "shrine", "talk" }, { 18, "shrine", "pray" } } },
			smith = { speed = WALK, day = { { 7, "forge", "hammer" }, { 12, "forge", "stand" }, { 13.5, "forge", "hammer" }, { 19, "forge", "talk" }, { 22, "forge", "stand" } } },
			-- the milk goes to the tavern while it is warm, morning and evening
			hh_villager_1 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 5.5, "dairy", "milk" }, { 8, "tavern_in", "talk", "pail" }, { 9.2, "stall", "trade" }, { 11, "gather_1", "sit" }, { 12.5, "well", "draw" },
				{ 14, "dairy", "milk" }, { 16.8, "tavern_in", "talk", "pail" }, { 18.3, "fire_3", "warm" }, { 19.5, "gather_2", "sit_talk" }, { 21, "door_1", "home" },
			} },
			hh_villager_2 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 7, "well", "draw" }, { 9, "bench_2", "sit" }, { 11.5, "gather_3", "sit" }, { 13.5, "stall", "trade" },
				{ 16, "well", "draw" }, { 17.2, "table_1", "drink" }, { 19, "gather_1", "sit_talk" }, { 21.5, "door_2", "home" },
			} },
			-- behind the counter from morning till the lamps are lit
			hh_stall = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6.8, "stall_keeper", "trade" }, { 12.2, "stall_keeper", "stand" }, { 13.2, "stall_keeper", "trade" },
				{ 18.6, "gather_5", "sit" }, { 21.4, "door_3", "home" },
			} },
			hh_farmhand = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6, "field_1", "rake" }, { 12, "table_2", "drink" }, { 13.5, { "field_2", "field_1" }, "rake" }, { 17.6, "table_2", "drink" }, { 19.3, "gather_4", "sit" }, { 22, "door_3", "home" },
			} },
			hh_fisher = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 4.5, "nets", "mend" }, { 9.5, "road_in", "trade", "catch" }, { 12, "nets", "mend" }, { 17, "table_3", "drink" },
				{ 19.6, "fire_1", "warm" }, { 20.8, "gather_11", "sit" }, { 23, "door_4", "home" },
			} },
			-- two who always have something to tell each other
			hh_talker_1 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 8, "chat_1", "talk" }, { 10.5, "chat_3", "stand" }, { 12.7, "chat_3", "talk" }, { 14.7, "bench_1", "sit" }, { 15.8, "chat_1", "talk" },
				{ 17.8, "lawn_bench_1", "sit" }, { 19.1, "gather_9", "sit_talk" }, { 21.8, "door_2", "home" },
			} },
			hh_talker_2 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 8.2, "chat_2", "talk" }, { 11.2, "stall", "trade" }, { 12.8, "chat_4", "talk" }, { 14.4, "well", "draw" }, { 15.7, "chat_2", "talk" },
				{ 17.9, "bench_1", "sit" }, { 19.2, "gather_10", "sit_talk" }, { 22, "door_1", "home" },
			} },
			hh_oldman = { speed = 3.4, side = 1, cover = "door_5", day = {
				{ 7.5, "lawn_bench_2", "sit" }, { 12, "gather_7", "sit" }, { 14.5, "lawn_bench_2", "sit" }, { 17.7, "gather_7", "sit_talk" }, { 21.6, "door_5", "home" },
			} },
			hh_child_1 = { speed = 7, side = 1, cover = "door_5", day = {
				{ 8.5, "play_1", "play" }, { 12, "door_5", "home" }, { 13, "play_1", "play" }, { 18.2, "gather_8", "sit" }, { 20.2, "door_5", "home" },
			} },
			hh_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_4", day = {
				{ 8.6, "play_2", "play" }, { 12.1, "door_4", "home" }, { 13.1, "play_2", "play" }, { 18.3, "gather_6", "sit" }, { 20, "door_4", "home" },
			} },
			-- baskets from the cart to the stall and back, the whole morning and again after noon
			hh_carrier = { speed = WALK, side = 1.5, cover = "door_4", day = {
				{ 7, "load_1", "stand" }, { 7.8, "load_2", "stand", "basket" }, { 8.4, "load_1", "stand" }, { 9, "load_2", "stand", "basket" }, { 9.6, "load_1", "stand" },
				{ 10.2, "load_2", "stand", "basket" }, { 10.8, "load_1", "stand" }, { 11.4, "load_2", "stand", "basket" }, { 12, "bench_1", "sit" }, { 14, "load_1", "stand" },
				{ 14.6, "load_2", "stand", "basket" }, { 15.2, "load_1", "stand" }, { 15.8, "load_2", "stand", "basket" }, { 16.4, "load_1", "stand" }, { 17, "load_2", "stand", "basket" },
				{ 17.8, "fire_2", "warm" }, { 19.4, "gather_12", "sit" }, { 21.4, "door_4", "home" },
			} },
			hh_waller = { speed = WALK, side = 1, cover = "door_5", day = {
				{ 7, "wall_work", "lay" }, { 11.8, "lawn_bench_1", "sit" }, { 13, "wall_work", "lay" }, { 17.8, "bench_2", "sit" }, { 19, "gather_3", "sit" }, { 21.9, "door_5", "home" },
			} },
			hearthholm_dog = { with = "hh_villager_1", behind = 5, side = 2.5, gait = true },
		},
	},
	-- The golden road between the cities. It takes a walker about four hours of the game's day from Astorre to Auramvale.
	-- They come out of one gate in the morning and are gone behind the other by dusk; the next day they walk back.
	gilded_path = {
		needs = "gilded_path.vessina_road",
		people = {
			tr_priest = { speed = WALK, side = 6, days = {
				{ { 6.5, "astorre_1", "press" }, { 8, "astorre_2", "press" }, { 9.5, "astorre_3", "press" }, { 11, "astorre_4", "press" }, { 13, "auramvale_north", "home" } },
				{ { 7, "astorre_4", "press" }, { 9, "astorre_3", "press" }, { 10.5, "astorre_2", "pray" }, { 12, "astorre_1", "press" }, { 13.5, "astorre_gate", "home" } },
			} },
			tr_pilgrim = { speed = 4.6, side = 7, days = {
				{ { 8.5, "astorre_3", "press" }, { 11.5, "auramvale_north", "home" } }, { { 11.5, "astorre_3", "press" }, { 14, "astorre_gate", "home" } },
			} },
			tr_carter = { speed = 7, side = 5, days = {
				{ { 8, "auramvale_north", "home" } }, { { 8.5, "astorre_gate", "home" } },
			} },
			tr_trader = { speed = 5.4, side = 6, days = {
				{ { 11.5, "astorre_gate", "home" } }, { { 11, "astorre_2", "stand" }, { 13.5, "auramvale_north", "home" } },
			} },
			tr_singer = { speed = WALK, side = 7, days = {
				{ { 6.5, "vessina_1", "press" }, { 8.5, "auramvale_south", "home" }, { 15, "vessina_1", "stand" }, { 17.5, "vessina_gate", "home" } },
			} },
			-- to the Wall and home again: eleven days on, twenty-eight off, and nobody hurries
			tr_paladin_out = { speed = 5.6, side = 6, days = {
				{ { 7, "wall_2", "pray" }, { 11, "lumengard_gate", "home" } }, { { 7.5, "auramvale_south", "home" } },
			} },
			tr_paladin_home = { speed = 4, side = 6, days = {
				{ { 6.5, "wall_3", "sit_ground" }, { 9, "wall_1", "sit_ground" }, { 14, "auramvale_south", "home" } }, { { 8, "lumengard_gate", "home" } },
			} },
			tr_cleric = { speed = 5.6, side = 7.5, days = {
				{ { 7, "wall_1", "press" }, { 10, "lumengard_gate", "home" } }, { { 9, "auramvale_south", "home" } },
			} },
			meadow_dog = { with = "tr_pilgrim", behind = 4, side = 4, gait = true },
			-- three ox wagons: the drover walks beside his animals, out after breakfast and home in the afternoon
			wine_drover = { speed = WALK, side = 4.5, day = { { 7, "wine_b", "home" }, { 14, "wine_a", "home" } } },
			wine_oxen = { with = "wine_drover", behind = 1, side = 0, gait = true },
			wine_wagon = { with = "wine_drover", behind = 13.2, side = 0 },
			goods_drover = { speed = WALK, side = 4.5, day = { { 7, "goods_b", "home" }, { 14, "goods_a", "home" } } },
			goods_oxen = { with = "goods_drover", behind = 1, side = 0, gait = true },
			goods_wagon = { with = "goods_drover", behind = 13.2, side = 0 },
			hay_drover = { speed = WALK, side = 4.5, day = { { 8, "hay_b", "home" }, { 14, "hay_a", "home" } } },
			hay_oxen = { with = "hay_drover", behind = 1, side = 0, gait = true },
			hay_wagon = { with = "hay_drover", behind = 13.2, side = 0 },
			tr_elf = { speed = 5.2, side = 6, days = {
				{ { 9, "vessina_gate", "home" } }, { { 8, "vessina_1", "press" }, { 10, "auramvale_south", "home" } },
			} },
		},
	},
}

return { towns = towns, walk = WALK }
end
node("LifeData", ROOT, "shared/LifeData.lua")
MODS["shared/LifeFx.lua"] = function(script)
--!strict
-- Purpose: the small things around daily life on this client: tools in hands, sparks and straw, smoke from the chimneys and
--   the flicker of the hearth. All of it near the camera only and thinner on the lower quality levels.
-- Dependencies: LifeProps, LifeMaps, LoreUiConfig beside it; QualityService; ReplicatedStorage.LifePropModels (models, optional).
-- Public API: hold(model, tool?, set?): what somebody has in hand and in front of them; burst(kind, cf): sparks or straw once;
--   town(id): a town whose life has begun; freed(on): the chimneys of the people who are back; step(dt, eye, hourNow).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Props = require(script.Parent:WaitForChild("LifeProps")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local M = {}

type Held = { tool: string?, set: string?, made: { BasePart } }
local held: { [Model]: Held } = setmetatable({}, { __mode = "k" }) :: any

local function make(name: string, model: Model): BasePart?
	local def = Props[name]
	local on = model:FindFirstChild(def.part) :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	local source = def.model and folder and folder:FindFirstChild(def.model)
	if not on or not (source or def.box) then
		return nil
	end
	local p: BasePart
	if source then
		p = source:Clone() :: BasePart
	else
		p = Instance.new("Part")
		p.Size = Vector3.new(table.unpack(def.box.size))
		p.Color = Color3.fromHex(def.box.color)
		p.Material = def.box.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
	p.Name = "LifeProp"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = on, p
	weld.C0 = CFrame.new(table.unpack(def.at)) * CFrame.Angles(math.rad(def.turn[1]), math.rad(def.turn[2]), math.rad(def.turn[3]))
	weld.Parent = p
	p.Parent = model
	return p
end

function M.hold(model: Model, tool: string?, set: string?)
	local h = held[model]
	if h and h.tool == tool and h.set == set or not h and not tool and not set then
		return
	end
	if h then
		for _, p in ipairs(h.made) do
			p:Destroy()
		end
	end
	local made = {}
	for _, name in ipairs({ tool or "", set or "" }) do
		local p = name ~= "" and make(name, model)
		if p then
			table.insert(made, p)
		end
	end
	held[model] = if tool or set then { tool = tool, set = set, made = made } else nil :: any
end

---------------------------------------------------------------------------------------------------------------------
-- Emitters: one per kind for bursts, a few for the chimneys nearest the camera. They sit on an invisible anchored part.
---------------------------------------------------------------------------------------------------------------------
local anchor: Part? = nil
local function attach(name: string): Attachment
	local a = anchor
	if not a then
		a = Instance.new("Part")
		a.Name, a.Anchored, a.Transparency, a.Size = "LifeFx", true, 1, Vector3.one
		a.CanCollide, a.CanTouch, a.CanQuery, a.CastShadow = false, false, false, false
		a.CFrame = CFrame.identity
		a.Parent = workspace
		anchor = a
	end
	local at = Instance.new("Attachment")
	at.Name = name
	at.Parent = a
	return at
end

local function emitter(def: any, parent: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = def.Texture
	e.Color = ColorSequence.new(def.Color, def.ColorEnd or def.Color)
	e.Size = NumberSequence.new(def.Size, def.SizeEnd)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, def.Clear), NumberSequenceKeypoint.new(0.6, def.Clear + (1 - def.Clear) * 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(def.Life[1], def.Life[2])
	e.Speed = NumberRange.new(def.Speed[1], def.Speed[2])
	e.SpreadAngle = Vector2.new(def.Spread, def.Spread)
	e.Acceleration = def.Pull
	e.LightEmission, e.LightInfluence = def.Light, 1 - def.Light
	e.Rotation = NumberRange.new(0, 360)
	e.Rate, e.Enabled = 0, false
	e.Parent = parent
	return e
end

local bursts: { [string]: { at: Attachment, e: ParticleEmitter } } = {}
function M.burst(kind: string, cf: CFrame)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - cf.Position).Magnitude > CFG.BurstRange then
		return
	end
	local b = bursts[kind]
	if not b then
		local at = attach(kind)
		b = { at = at, e = emitter(CFG.Bursts[kind], at) }
		bursts[kind] = b
	end
	b.at.WorldCFrame = cf
	b.e:Emit(CFG.Bursts[kind].Count[Quality.GetLevel() + 1])
end

type Chimney = { at: Vector3, size: number, freed: boolean, hours: { number } }
local chimneys: { Chimney } = {}
local fires: { any } = {}
type Plume = { at: Attachment, e: ParticleEmitter, of: Chimney? }
local plumes: { Plume } = {}
local light: { at: Attachment, l: PointLight, of: any }? = nil
local isFreed = false
local lookAt, flickerAt, clock = 0, 0, 0
local rng = Random.new()

function M.town(id: string)
	local map = Maps[id]
	for _, c in ipairs(map.smoke) do
		table.insert(chimneys, { at = Vector3.new(c.x, c.y, c.z), size = c.size, freed = c.freed, hours = c.hours })
	end
	if map.fire then
		table.insert(fires, map.fire)
	end
	lookAt = 0
end

function M.freed(on: boolean)
	isFreed = on
	lookAt = 0
end

local function burning(c: Chimney, hour: number): boolean
	if c.freed and not isFreed then
		return false
	end
	for i = 1, #c.hours, 2 do
		if hour >= c.hours[i] and hour < c.hours[i + 1] then
			return true
		end
	end
	return false
end

-- Which chimneys smoke: the nearest that burn. One that is already smoking keeps its plume, so none jumps to another roof.
local function smoke(eye: Vector3, hour: number)
	local near: { { c: Chimney, d: number } } = {}
	for _, c in ipairs(chimneys) do
		local d = (c.at - eye).Magnitude
		if d < CFG.SmokeRange and burning(c, hour) then
			table.insert(near, { c = c, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local level = Quality.GetLevel() + 1
	local want: { [Chimney]: boolean } = {}
	for i = 1, math.min(#near, CFG.SmokeMax[level]) do
		want[near[i].c] = true
	end
	for _, p in ipairs(plumes) do
		if p.of and want[p.of] then
			want[p.of] = nil
			p.e.Rate = CFG.Smoke.Rate[level] * p.of.size
		elseif p.of then
			p.of, p.e.Enabled = nil, false
		end
	end
	for c in pairs(want) do
		local free: Plume? = nil
		for _, p in ipairs(plumes) do
			free = free or (not p.of and p or nil)
		end
		if not free then
			local at = attach("Smoke")
			local made: Plume = { at = at, e = emitter(CFG.Smoke, at), of = nil }
			table.insert(plumes, made)
			free = made
		end
		free.of = c
		free.at.WorldCFrame = CFrame.new(c.at)
		free.e.Rate, free.e.Enabled = CFG.Smoke.Rate[level] * c.size, true
	end
end

local function hearth(eye: Vector3)
	for _, f in ipairs(fires) do
		local p = Vector3.new(f.x, f.y, f.z)
		if (p - eye).Magnitude < CFG.SmokeRange then
			local l = light
			if not l then
				local at = attach("Hearth")
				local made = Instance.new("PointLight")
				made.Shadows = false
				made.Parent = at
				l = { at = at, l = made, of = nil }
				light = l
			end
			if l and l.of ~= f then
				l.of = f
				l.at.WorldCFrame = CFrame.new(p)
				l.l.Color, l.l.Range = Color3.fromHex(f.color), f.range
			end
			return
		end
	end
	if light then
		light.at:Destroy()
		light = nil
	end
end

function M.step(dt: number, eye: Vector3, hourNow: () -> number)
	if #chimneys == 0 and #fires == 0 then
		return
	end
	clock += dt
	if clock >= lookAt then
		lookAt = clock + CFG.SmokeSeconds
		smoke(eye, hourNow())
		hearth(eye)
	end
	if light and clock >= flickerAt then
		local f = light.of
		flickerAt = clock + rng:NextNumber(f.flicker[1], f.flicker[2])
		light.l.Brightness = rng:NextNumber(f.brightness[1], f.brightness[2])
	end
end

return M
end
node("LifeFx", ROOT, "shared/LifeFx.lua")
MODS["shared/LifeMaps.lua"] = function(script)
--!strict
-- Purpose: the spots and lanes of each town that has a daily life. Made by tools/build_life_map.py from the map's own
--   <town>-life.json: never edit by hand.
-- Dependencies: none (pure data). Public API: returns { [town] = { spots, lanes, graze, smoke, fire } }:
--   graze = animals that wander between a few places, smoke = chimneys, fire = the hearth's flickering light.
return {
	gilded_path = {
		spots = {
			{ id = "astorre_gate", x = -5230.1, y = 389.1, z = -6253, yaw = -90 },
			{ id = "auramvale_north", x = -3959.1, y = 179.8, z = -2092, yaw = -90 },
			{ id = "astorre_1", x = -4886, y = 110.5, z = -5667.4, yaw = -52 },
			{ id = "astorre_2", x = -4469.2, y = 144.6, z = -4819.6, yaw = 108 },
			{ id = "astorre_3", x = -4217.1, y = 143.5, z = -3800.7, yaw = -79 },
			{ id = "astorre_4", x = -4032.4, y = 130.3, z = -2868.8, yaw = 99 },
			{ id = "auramvale_south", x = -3943.1, y = 179.8, z = -509, yaw = -90 },
			{ id = "wall_1", x = -3585.5, y = 182.8, z = 1549.4, yaw = -71 },
			{ id = "wall_2", x = -3127.5, y = 192.4, z = 2658.4, yaw = 113 },
			{ id = "wall_3", x = -2774.3, y = 238, z = 3593.4, yaw = -72 },
			{ id = "lumengard_gate", x = -2634.1, y = 207.8, z = 4332, yaw = -90 },
			{ id = "vessina_1", x = -4344.8, y = 160.2, z = 698.4, yaw = -162 },
			{ id = "vessina_gate", x = -5561.2, y = 93.8, z = 1273.2, yaw = -150 },
			{ id = "wine_a", x = -3841.4, y = 154.1, z = 568.1, yaw = 0 },
			{ id = "wine_b", x = -5564.6, y = 93.9, z = 1275.3, yaw = 0 },
			{ id = "goods_a", x = -4928.7, y = 127.4, z = -5730, yaw = 0 },
			{ id = "goods_b", x = -3959, y = 179.8, z = -2086, yaw = 0 },
			{ id = "hay_a", x = -6131, y = 146.2, z = -2775, yaw = 0 },
			{ id = "hay_b", x = -4259.1, y = 149.7, z = -4023.4, yaw = 0 },
		},
		lanes = {
			{ { -5230, 389.1, -6255 }, { -5229.1, 389.2, -6225 }, { -5224.7, 389.2, -6183.2 }, { -5214.3, 380.6, -6130.2 }, { -5209.6, 377.7, -6112.9 }, { -5206.1, 375.4, -6101.4 }, { -5191.9, 358.1, -6061.8 }, { -5187.2, 352.7, -6050.8 }, { -5168.8, 332, -6013 }, { -5144, 303.4, -5971.9 }, { -5108.2, 268.8, -5923.8 }, { -5076.7, 239.6, -5887.5 }, { -5043.9, 212.6, -5852.4 }, { -5010.4, 184.4, -5817.9 }, { -4977.2, 159.5, -5783.3 }, { -4936.6, 131.7, -5739 }, { -4928.7, 127.4, -5730 }, { -4905.4, 116.9, -5702.6 }, { -4897.7, 114.2, -5693.3 }, { -4882.7, 110.8, -5674.6 }, { -4875.3, 109.8, -5665.1 }, { -4860.8, 109.3, -5646 }, { -4822.5, 110.8, -5592.2 }, { -4786.6, 113.5, -5536.8 }, { -4755.8, 117.3, -5485.3 }, { -4726.6, 121.4, -5432.8 }, { -4696.2, 125, -5374.2 }, { -4669.9, 128, -5320.2 }, { -4644.8, 130.4, -5265.7 }, { -4620.8, 132.4, -5210.7 }, { -4597.7, 133.1, -5155.3 }, { -4575.5, 133.7, -5099.5 }, { -4554.1, 134.3, -5043.4 }, { -4531.3, 136.4, -4981.4 }, { -4509.4, 139.7, -4919.1 }, { -4488.2, 143.2, -4856.6 }, { -4469.5, 145.2, -4799.5 }, { -4449.6, 146.4, -4736.6 }, { -4432, 147.3, -4679.2 }, { -4414.8, 147.8, -4621.7 }, { -4398, 147.4, -4564 }, { -4380.1, 147.2, -4500.5 }, { -4364.2, 147, -4442.6 }, { -4348.6, 146.7, -4384.6 }, { -4331.8, 147.9, -4320.8 }, { -4317, 149.1, -4262.6 }, { -4302.4, 150.4, -4204.4 }, { -4288.1, 151.1, -4146.1 }, { -4274.1, 150.6, -4087.7 }, { -4260.4, 149.8, -4029.2 }, { -4247, 148.4, -3970.7 }, { -4232.5, 146.4, -3906.3 }, { -4219.6, 144.5, -3847.7 }, { -4207, 143.2, -3789 }, { -4194.5, 142.3, -3730.2 }, { -4181.2, 141.3, -3665.6 }, { -4169.2, 140.4, -3606.7 }, { -4156.4, 139.7, -3542 }, { -4144.9, 140.2, -3483 }, { -4132.6, 140.6, -3418.2 }, { -4121.6, 139.8, -3359.2 }, { -4110.9, 138.4, -3300.1 }, { -4100.3, 135.9, -3241 }, { -4089, 133, -3175.9 }, { -4077.9, 131.6, -3110.8 }, { -4068.1, 130.2, -3051.6 }, { -4058.6, 131.1, -2992.3 }, { -4049.3, 131.3, -2933 }, { -4039.3, 130.3, -2867.8 }, { -4037.5, 129.9, -2855.9 }, { -4028.8, 125.2, -2796.5 }, { -4020.4, 122.7, -2737 }, { -4016.3, 123, -2707.3 }, { -4008.3, 127.6, -2647.8 }, { -4002.9, 131.3, -2606.1 }, { -3995.5, 140.2, -2546.6 }, { -3988.6, 151.5, -2486.9 }, { -3981.4, 163.4, -2421.3 }, { -3975.4, 173, -2361.6 }, { -3974.3, 174.4, -2349.6 }, { -3969, 178.1, -2289.8 }, { -3966.7, 179.6, -2259.9 }, { -3962.7, 179.8, -2200 }, { -3960, 179.8, -2140 }, { -3959, 179.8, -2086 } },
			{ { -3943, 179.8, -511 }, { -3942.7, 179.8, -451 }, { -3941.6, 179.9, -385.1 }, { -3940, 179.9, -325.1 }, { -3938, 178.7, -271.2 }, { -3934.9, 174.4, -205.3 }, { -3932.5, 171.4, -163.4 }, { -3928.6, 165.2, -103.5 }, { -3923.5, 158.6, -37.8 }, { -3918.3, 152.9, 22 }, { -3913, 148.1, 75.7 }, { -3905.9, 145.4, 141.3 }, { -3898.1, 143.4, 206.8 }, { -3890.3, 143.8, 266.3 }, { -3881.1, 144.2, 331.6 }, { -3871.1, 145.2, 396.8 }, { -3865.4, 145.6, 432.3 }, { -3854.3, 148.8, 497.3 }, { -3843.6, 152.9, 556.4 }, { -3831.2, 159.4, 621.1 }, { -3818.1, 165.9, 685.8 }, { -3811.9, 168.8, 715.1 }, { -3797.9, 173.2, 779.6 }, { -3783.1, 176.7, 843.9 }, { -3767.7, 179.3, 908 }, { -3751.7, 182.8, 972 }, { -3736.6, 186.9, 1030.1 }, { -3719.3, 191.1, 1093.7 }, { -3703.2, 193.3, 1151.5 }, { -3684.8, 192.7, 1214.9 }, { -3665.9, 191.4, 1278.1 }, { -3646.5, 188.3, 1341.1 }, { -3628.3, 186.3, 1398.3 }, { -3607.9, 184.7, 1461 }, { -3586.9, 183.3, 1523.5 }, { -3565.5, 181.9, 1585.9 }, { -3543.6, 181, 1648.1 }, { -3523.3, 181.4, 1704.6 }, { -3500.5, 182.3, 1766.5 }, { -3477.4, 183.3, 1828.3 }, { -3453.9, 184, 1889.9 }, { -3430, 185.8, 1951.4 }, { -3405.8, 188.4, 2012.8 }, { -3381.3, 190.2, 2074 }, { -3356.5, 191.6, 2135.2 }, { -3331.4, 192.4, 2196.2 }, { -3310.8, 191.2, 2246 }, { -3287.6, 187.5, 2301.4 }, { -3262, 184.9, 2362.1 }, { -3236.2, 182.1, 2422.9 }, { -3210.3, 180.4, 2483.5 }, { -3184.3, 180.2, 2544.2 }, { -3163, 180.5, 2593.7 }, { -3158.2, 181.1, 2604.8 }, { -3153.5, 182.6, 2615.8 }, { -3127.4, 195.9, 2676.4 }, { -3115.5, 201.2, 2703.9 }, { -3101.3, 205.6, 2737 }, { -3080, 210.6, 2786.6 }, { -3072.9, 213.2, 2803.1 }, { -3047, 226.3, 2863.8 }, { -3040, 229.4, 2880.3 }, { -3035.3, 231.1, 2891.4 }, { -3026, 233.3, 2913.5 }, { -3000.4, 235.8, 2974.3 }, { -2975, 241.1, 3035.2 }, { -2956.7, 244.2, 3079.5 }, { -2934.1, 246.3, 3135.1 }, { -2909.6, 251.9, 3196.3 }, { -2898.6, 253.1, 3224.2 }, { -2889.9, 252.6, 3246.6 }, { -2868.4, 247.9, 3302.6 }, { -2845.3, 246.7, 3364.3 }, { -2830.9, 246.1, 3403.8 }, { -2808.9, 243.2, 3466 }, { -2787.6, 240.6, 3528.4 }, { -2767.2, 238, 3591.1 }, { -2761.8, 237.7, 3608.3 }, { -2742.7, 238.3, 3671.4 }, { -2732.7, 238.2, 3706 }, { -2727.9, 237.3, 3723.3 }, { -2712.3, 230.9, 3781.3 }, { -2709.3, 229.6, 3792.9 }, { -2703.5, 228.4, 3816.1 }, { -2700.7, 227.1, 3827.8 }, { -2697.9, 226.5, 3839.5 }, { -2687.2, 226.1, 3886.2 }, { -2676.1, 221.6, 3939.1 }, { -2664.1, 214.2, 4003.9 }, { -2656.4, 212.5, 4051.3 }, { -2651.4, 208.5, 4086.9 }, { -2648.3, 207.5, 4110.7 }, { -2641.4, 206.9, 4176.3 }, { -2636.6, 205.6, 4242.1 }, { -2635, 206.2, 4278 }, { -2634.7, 207.5, 4290 }, { -2634, 207.8, 4338 } },
			{ { -3841.4, 154.1, 568.1 }, { -3906.1, 155.3, 581.1 }, { -3970.4, 157.8, 595.8 }, { -4034.4, 160.8, 611.8 }, { -4092.4, 162.7, 627.3 }, { -4155.9, 164.1, 645.4 }, { -4219.1, 163.8, 664.4 }, { -4236.3, 163.8, 669.7 }, { -4299.1, 161.6, 689.7 }, { -4356.1, 159.8, 708.5 }, { -4418.5, 158.2, 729.9 }, { -4480.7, 157.4, 752 }, { -4542.6, 155.9, 774.8 }, { -4604.3, 154.1, 798.2 }, { -4660.2, 151.9, 820 }, { -4721.5, 151.3, 844.6 }, { -4782.4, 151.2, 869.8 }, { -4843.1, 152.4, 895.7 }, { -4903.5, 154.8, 922.3 }, { -4952.7, 157.1, 944.6 }, { -5012.5, 157.2, 972.4 }, { -5039.6, 157.7, 985.3 }, { -5050.4, 158.9, 990.6 }, { -5082.7, 158.6, 1006.4 }, { -5093.5, 157.4, 1011.7 }, { -5147, 156.3, 1038.8 }, { -5178.9, 154.2, 1055.4 }, { -5189.6, 151.6, 1061 }, { -5242.3, 136.3, 1089.5 }, { -5299.8, 123.1, 1121.9 }, { -5356.9, 111.8, 1155 }, { -5398.4, 104.3, 1179.1 }, { -5450.3, 97.8, 1209.1 }, { -5502.3, 94.2, 1239.2 }, { -5559.4, 93.8, 1272.3 }, { -5564.6, 93.9, 1275.3 } },
			{ { -6131, 146.2, -2775 }, { -6121, 146.2, -2768.4 }, { -6069.8, 138.8, -2737.2 }, { -6011, 134.7, -2707.5 }, { -5949.8, 130.7, -2683 }, { -5892.4, 128.1, -2665.9 }, { -5839.6, 125.3, -2655 }, { -5786.1, 122.4, -2648.7 }, { -5738.2, 120.4, -2646.9 }, { -5678.3, 118, -2649.7 }, { -5613.1, 114.5, -2659 }, { -5549, 112.4, -2674.3 }, { -5486.4, 110, -2695.1 }, { -5425.7, 108, -2720.6 }, { -5382.7, 108.3, -2741.8 }, { -5325.2, 112.4, -2774.1 }, { -5269.7, 116.7, -2809.6 }, { -5216.1, 120.8, -2847.9 }, { -5164.2, 122.2, -2888.6 }, { -5114.1, 125.2, -2931.4 }, { -5065.5, 129.6, -2976 }, { -5018.4, 136.3, -3022.2 }, { -4972.8, 141.4, -3069.7 }, { -4928.4, 146.1, -3118.4 }, { -4885.2, 149.6, -3168.2 }, { -4843.1, 152.3, -3219 }, { -4802.1, 153.4, -3270.6 }, { -4762, 154.3, -3322.9 }, { -4722.8, 152.9, -3375.9 }, { -4684.4, 151.3, -3429.5 }, { -4646.6, 149.7, -3483.5 }, { -4609.4, 147.6, -3537.9 }, { -4572.6, 146.2, -3592.6 }, { -4536.1, 143.8, -3647.5 }, { -4499.7, 141.8, -3702.4 }, { -4463, 141.1, -3757.2 }, { -4425.8, 141.1, -3811.6 }, { -4387.5, 143.4, -3865.3 }, { -4347.8, 146.2, -3917.9 }, { -4306.3, 148.1, -3969.1 }, { -4263.1, 149.7, -4018.9 }, { -4259.1, 149.7, -4023.4 } },
		},
		graze = {
			meadow_cow_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4221.9, 140.7, -3673.7, 253 }, { -4224.8, 140.5, -3655, 321 }, { -4238.7, 141, -3681.4, 65 } } },
			farm_hen_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4304.1, 141.3, -3702, 302 }, { -4303.1, 141.3, -3709.5, 273 }, { -4299.2, 141.3, -3701.9, 201 } } },
			farm_hen_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4298.6, 141.3, -3706, 238 }, { -4292.4, 141.3, -3704.6, 342 }, { -4295.7, 141.3, -3707.4, 239 } } },
			farm_hen_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4294.4, 141.2, -3697.5, 326 }, { -4287.1, 141.3, -3701.8, 130 }, { -4287.3, 141.2, -3694.9, 251 } } },
			farm_hen_4 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4297.3, 141.3, -3701.5, 136 }, { -4292.6, 141.2, -3698.6, 140 }, { -4300.7, 141.2, -3697.9, 4 } } },
			farm_hen_5 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4295.9, 141.2, -3697.4, 97 }, { -4290.4, 141.2, -3695.5, 49 }, { -4302, 141.2, -3700.4, 42 } } },
			farm_hen_6 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4300.5, 141.3, -3702.2, 125 }, { -4301.9, 141.3, -3706.8, 140 }, { -4305.1, 141.2, -3700.3, 70 } } },
			farm_hen_7 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4296, 141.2, -3699.2, 323 }, { -4301, 141.3, -3704.1, 31 }, { -4287.6, 141.2, -3697.6, 39 } } },
			meadow_sheep_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4133.7, 140.8, -3729.4, 221 }, { -4136, 141.1, -3743.5, 88 }, { -4127.2, 140.8, -3732, 59 } } },
			meadow_sheep_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4098.5, 140.1, -3685.2, 326 }, { -4105.3, 139.8, -3677.7, 55 }, { -4096.5, 140, -3678.9, 183 } } },
			meadow_sheep_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4134.3, 140.5, -3712.7, 129 }, { -4126.3, 140.4, -3714.2, 46 }, { -4147.8, 140.7, -3714, 329 } } },
			meadow_sheep_4 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4092.1, 140.2, -3688.6, 290 }, { -4098.8, 140.4, -3701.7, 53 }, { -4078.8, 140.5, -3694, 138 } } },
			meadow_sheep_5 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4136.7, 140.6, -3716.2, 190 }, { -4130.2, 140.4, -3707.3, 306 }, { -4143.6, 140.9, -3730.5, 193 } } },
			meadow_sheep_6 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4097.1, 140.3, -3698.2, 213 }, { -4086.7, 140.5, -3698, 144 }, { -4098.4, 140.6, -3714.2, 276 } } },
			meadow_sheep_7 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4139, 140.6, -3712.6, 115 }, { -4147.1, 140.5, -3703, 67 }, { -4132.2, 140.3, -3702.6, 190 } } },
			meadow_sheep_8 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4101.3, 140.5, -3707.2, 159 }, { -4099.6, 140.7, -3720, 300 }, { -4108.6, 140.6, -3720.3, 139 } } },
			meadow_sheep_9 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4147.3, 141, -3729.4, 147 }, { -4138.4, 140.9, -3735.3, 29 }, { -4152, 140.9, -3724.7, 36 } } },
			meadow_sheep_10 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4104.5, 140.4, -3705.4, 338 }, { -4091.6, 140.5, -3702.9, 2 }, { -4108.3, 140.5, -3713.1, 15 } } },
			meadow_sheep_11 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4151.5, 141.2, -3738.4, 48 }, { -4139.5, 141.2, -3748.8, 185 }, { -4163.8, 141.2, -3736.3, 213 } } },
			meadow_sheep_12 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4109.5, 139.7, -3675, 160 }, { -4111, 139.9, -3685.2, 352 }, { -4095.8, 139.9, -3671.4, 73 } } },
			meadow_sheep_13 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4127.2, 140.6, -3725.2, 83 }, { -4118.4, 140.6, -3724.7, 148 }, { -4133.4, 140.9, -3737.1, 305 } } },
			meadow_sheep_14 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4114.3, 140.3, -3709.2, 69 }, { -4119, 140.2, -3701.9, 104 }, { -4119, 140.4, -3714.8, 238 } } },
			meadow_sheep_15 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4134.1, 140.4, -3707.2, 41 }, { -4134.5, 140.2, -3693.7, 150 }, { -4141.4, 140.3, -3697.2, 346 } } },
			meadow_sheep_16 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4097.3, 140, -3681.2, 42 }, { -4104.8, 139.9, -3683, 86 }, { -4091, 140, -3675.7, 18 } } },
			meadow_sheep_17 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4153.1, 141, -3731.7, 208 }, { -4140.9, 140.8, -3726, 278 }, { -4163.1, 141.1, -3728.4, 237 } } },
			meadow_cow_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4058, 140.1, -3650.4, 230 }, { -4049.4, 140.5, -3653.1, 303 }, { -4043.4, 140.4, -3634.2, 222 } } },
			meadow_cow_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4055.5, 139.8, -3630.1, 130 }, { -4043.2, 140.1, -3619.6, 233 }, { -4074.4, 139.3, -3623.6, 95 } } },
		},
		smoke = {
		},
	},
	hearthholm = {
		spots = {
			{ id = "door_1", x = -6768.4, y = 124.1, z = 4843.3, yaw = 120 },
			{ id = "door_2", x = -6813.5, y = 124, z = 4766.4, yaw = 138 },
			{ id = "door_3", x = -6940.2, y = 124, z = 4728.6, yaw = 160 },
			{ id = "door_4", x = -6987.9, y = 123.8, z = 4897.1, yaw = 302 },
			{ id = "door_5", x = -6917.8, y = 123.9, z = 4950.6, yaw = 323 },
			{ id = "field_1", x = -6642.4, y = 124.2, z = 4751, yaw = 230 },
			{ id = "field_2", x = -6701.1, y = 123.9, z = 4721.3, yaw = 50 },
			{ id = "dairy", x = -6677.2, y = 123.9, z = 4745.8, yaw = 140 },
			{ id = "well", x = -6835.2, y = 124, z = 4825.7, yaw = 230 },
			{ id = "stall", x = -6878.8, y = 124, z = 4763.1, yaw = 104 },
			{ id = "bench_1", x = -6945, y = 124, z = 4775.9, yaw = 230, seat = 2.3 },
			{ id = "bench_2", x = -6952.7, y = 124, z = 4785.1, yaw = 230, seat = 2.3 },
			{ id = "hearth_1", x = -6888.6, y = 124.5, z = 4825, yaw = 177 },
			{ id = "hearth_2", x = -6871.1, y = 124.5, z = 4833.6, yaw = 131 },
			{ id = "hearth_3", x = -6911.7, y = 124.5, z = 4862.5, yaw = 300 },
			{ id = "gather_1", x = -6864, y = 124.5, z = 4847.6, yaw = 100, seat = 2.3 },
			{ id = "gather_2", x = -6864.8, y = 124.5, z = 4843.4, yaw = 100, seat = 2.3 },
			{ id = "gather_3", x = -6865.4, y = 124.5, z = 4858.8, yaw = 75, seat = 2.3 },
			{ id = "gather_4", x = -6864.3, y = 124.5, z = 4854.7, yaw = 75, seat = 2.3 },
			{ id = "gather_5", x = -6871.4, y = 124.5, z = 4868.3, yaw = 50, seat = 2.3 },
			{ id = "gather_6", x = -6868.7, y = 124.5, z = 4865.1, yaw = 50, seat = 2.3 },
			{ id = "gather_7", x = -6880.9, y = 124.5, z = 4874.5, yaw = 25, seat = 2.3 },
			{ id = "gather_8", x = -6877.1, y = 124.5, z = 4872.7, yaw = 25, seat = 2.3 },
			{ id = "gather_9", x = -6892.1, y = 124.5, z = 4876, yaw = 0, seat = 2.3 },
			{ id = "gather_10", x = -6887.9, y = 124.5, z = 4876, yaw = 0, seat = 2.3 },
			{ id = "gather_11", x = -6902.9, y = 124.5, z = 4872.7, yaw = 335, seat = 2.3 },
			{ id = "gather_12", x = -6899.1, y = 124.5, z = 4874.5, yaw = 335, seat = 2.3 },
			{ id = "table_1", x = -6938.5, y = 124, z = 4744.8, yaw = 50, seat = 1.7 },
			{ id = "table_2", x = -6944.7, y = 124, z = 4739.7, yaw = 230, seat = 1.7 },
			{ id = "table_3", x = -6949, y = 124, z = 4738.6, yaw = 50, seat = 1.7 },
			{ id = "table_4", x = -6955.1, y = 124, z = 4733.5, yaw = 230, seat = 1.7 },
			{ id = "tavern_door", x = -6959.6, y = 124, z = 4787.8, yaw = 230 },
			{ id = "forge", x = -7036.5, y = 124.6, z = 4922.1, yaw = -25 },
			{ id = "shrine", x = -6740.4, y = 118.8, z = 4982.3, yaw = 50 },
			{ id = "nets", x = -6683.4, y = 2.9, z = 5207.6, yaw = 309 },
			{ id = "road_in", x = -6849.2, y = 123.9, z = 4535.8, yaw = 104 },
			{ id = "lawn_bench_1", x = -6867.5, y = 124.2, z = 4794.8, yaw = 135, seat = 2.1 },
			{ id = "lawn_bench_2", x = -6865.5, y = 124.2, z = 4797.2, yaw = 135, seat = 2.1 },
			{ id = "chat_1", x = -6849, y = 124.2, z = 4790, yaw = 180 },
			{ id = "chat_2", x = -6849, y = 124.2, z = 4794.6, yaw = 0 },
			{ id = "chat_3", x = -6893, y = 124, z = 4747, yaw = -90 },
			{ id = "chat_4", x = -6888.4, y = 124, z = 4747, yaw = 90 },
			{ id = "play_1", x = -6884, y = 124.2, z = 4803, yaw = 0 },
			{ id = "play_2", x = -6884, y = 124.2, z = 4805.5, yaw = 0 },
			{ id = "load_1", x = -6916, y = 124.3, z = 4937, yaw = 90 },
			{ id = "load_2", x = -6874, y = 124, z = 4768, yaw = 90 },
			{ id = "wall_work", x = -6931, y = 124.1, z = 4924.4, yaw = 180 },
			{ id = "tavern_in", x = -6956.1, y = 124, z = 4790.7, yaw = 50 },
			{ id = "stall_keeper", x = -6888, y = 124, z = 4761.5, yaw = -76 },
			{ id = "fire_1", x = -6905.9, y = 124.2, z = 4840.8, yaw = -120 },
			{ id = "fire_2", x = -6897.8, y = 124.2, z = 4833.3, yaw = -155 },
			{ id = "fire_3", x = -6885.2, y = 124.2, z = 4832.2, yaw = 165 },
			{ id = "fire_4", x = -6875.9, y = 124.2, z = 4838.2, yaw = 130 },
		},
		lanes = {
			{ { -6683.4, 2.9, 5207.6 }, { -6702.4, 4.5, 5217.6 }, { -6707.3, 6.2, 5201.7 }, { -6706.9, 8.6, 5190.3 }, { -6704.3, 11.4, 5179.4 }, { -6710.2, 13.4, 5184.9 }, { -6735.1, 18.7, 5208.4 }, { -6765, 22.8, 5240.8 }, { -6774.5, 24.6, 5253.7 }, { -6787.4, 29.5, 5284.7 }, { -6795, 33.2, 5303.1 }, { -6800.3, 34.9, 5307.8 }, { -6801.9, 39.3, 5289.5 }, { -6806.3, 40.5, 5287 }, { -6847.4, 47.8, 5304.8 }, { -6865.4, 51.9, 5309.2 }, { -6867.9, 53, 5305.9 }, { -6866.7, 55.3, 5295.1 }, { -6849.4, 60.6, 5257.4 }, { -6833.8, 64.8, 5232.6 }, { -6825.8, 69, 5218.5 }, { -6827.6, 70.1, 5214.4 }, { -6834.1, 71.9, 5212.8 }, { -6836.2, 73.9, 5205.9 }, { -6845, 76.3, 5202.4 }, { -6840, 78.7, 5194.8 }, { -6823.8, 82.8, 5177.1 }, { -6797.7, 87.2, 5150.7 }, { -6796, 88.4, 5145.6 }, { -6808.7, 90.8, 5146.7 }, { -6852.1, 97.2, 5161.1 }, { -6855.1, 98, 5160 }, { -6853, 100.2, 5151.3 }, { -6816.5, 109.6, 5089.2 }, { -6814.7, 111.7, 5077.7 }, { -6818, 113.1, 5072.3 }, { -6822.3, 113.8, 5072.6 }, { -6829.5, 114.7, 5062.6 }, { -6835.3, 118.7, 5053.9 }, { -6857.8, 122, 5015.4 }, { -6874.1, 124.1, 4983.5 }, { -6889.1, 123.9, 4950 }, { -6891.2, 123.9, 4949.5 }, { -6896.4, 123.9, 4938.6 }, { -6900.4, 123.9, 4934 }, { -6902.7, 124, 4924.2 }, { -6900.3, 124, 4918.3 }, { -6900.7, 124, 4914.1 }, { -6886.5, 124, 4898.7 }, { -6879.7, 124, 4895.2 }, { -6863.9, 124, 4881.1 }, { -6851, 124, 4865.8 }, { -6839.6, 124, 4850.6 }, { -6840.6, 124, 4830.1 }, { -6837.4, 124, 4826.2 }, { -6835.4, 124, 4825.3 } },
			{ { -6849.4, 123.9, 4535.5 }, { -6848.2, 123.9, 4540.4 }, { -6842, 124, 4547 }, { -6842.6, 124, 4564.8 }, { -6850.3, 124, 4574 }, { -6848.6, 124, 4601.5 }, { -6853.8, 124, 4606.2 }, { -6857.9, 124, 4608 }, { -6860.4, 124, 4612.5 }, { -6863.9, 124, 4653.9 }, { -6863.5, 124, 4658.2 }, { -6867.7, 124, 4691.2 }, { -6868.3, 124, 4709 }, { -6872.6, 124, 4715.7 }, { -6871.4, 124, 4722 }, { -6865.4, 124, 4725.8 }, { -6864.1, 124, 4739.8 }, { -6862.3, 124, 4761 }, { -6860.5, 124, 4772.9 }, { -6852.8, 124, 4780.7 }, { -6849.7, 124, 4816 }, { -6837.4, 124, 4826.2 } },
			{ { -6959.3, 124, 4787.9 }, { -6955.5, 124, 4791.1 }, { -6954.7, 124, 4791.8 }, { -6949.8, 124, 4790.6 }, { -6948.6, 124, 4789.1 }, { -6940.8, 124, 4779.9 }, { -6918.2, 124, 4754.5 }, { -6916.9, 124, 4753 }, { -6905, 124, 4751.2 }, { -6896.7, 124, 4741.3 }, { -6878.2, 124, 4741.1 }, { -6864.1, 124, 4739.8 } },
			{ { -6878.4, 124, 4763.1 }, { -6862.3, 124, 4761 } },
			{ { -6768.5, 124.1, 4843.6 }, { -6774.5, 124.1, 4847.7 }, { -6788.1, 124.1, 4846.8 }, { -6797.1, 124.1, 4840.5 }, { -6811.1, 124, 4835.3 }, { -6829.2, 124, 4822.7 }, { -6834.1, 124, 4823.8 }, { -6835.4, 124, 4825.3 } },
			{ { -6888.6, 124, 4825 }, { -6873.3, 124, 4822.3 }, { -6868, 124, 4817.6 }, { -6849.7, 124, 4816 } },
			{ { -6870.9, 124, 4833.4 }, { -6873.3, 124, 4822.3 } },
			{ { -6911.7, 124, 4861.8 }, { -6914.1, 124, 4850.7 }, { -6909.1, 124, 4843.1 }, { -6909, 124, 4835.3 }, { -6901.3, 124, 4826.1 }, { -6888.6, 124, 4825 } },
			{ { -6945.4, 124, 4776.1 }, { -6940.8, 124, 4779.9 } },
			{ { -6953.2, 124, 4785.3 }, { -6948.6, 124, 4789.1 } },
			{ { -6939.7, 124, 4728.7 }, { -6937.4, 124, 4730.6 }, { -6931.2, 124, 4735.8 }, { -6917.4, 124, 4747.3 }, { -6916.9, 124, 4753 } },
			{ { -6988.1, 123.8, 4896.9 }, { -6987.5, 123.8, 4896.1 }, { -6979.8, 123.9, 4887 }, { -6955, 123.9, 4885.5 }, { -6949, 123.9, 4881.4 }, { -6942.5, 123.9, 4875.2 }, { -6936.2, 124, 4873.9 }, { -6929, 124, 4866.9 }, { -6922.3, 124, 4862.1 }, { -6911.7, 124, 4861.8 } },
			{ { -6918.1, 123.9, 4950.4 }, { -6904.6, 123.9, 4934.3 }, { -6900.4, 123.9, 4934 } },
			{ { -7036.3, 124.6, 4921.7 }, { -7036.2, 124.6, 4915.3 }, { -7026.7, 124.4, 4910.2 }, { -7023.6, 124.4, 4905 }, { -7027.8, 124, 4857.1 }, { -7026.8, 124, 4852.7 }, { -7022.7, 123.9, 4851 }, { -7003.6, 123.9, 4850 }, { -6998.8, 123.9, 4855.3 }, { -6994.4, 123.9, 4890.4 }, { -6987.5, 123.8, 4896.1 } },
			{ { -6740, 118.7, 4982.4 }, { -6745.6, 119, 4982.9 }, { -6747, 119, 4983 }, { -6755.4, 119.2, 4985.2 }, { -6766.3, 118.7, 4998.2 }, { -6803.7, 121.7, 5000.7 }, { -6809.7, 122, 4997 }, { -6825.8, 122.1, 4999.1 }, { -6831.8, 121.9, 5004.6 }, { -6850.7, 122, 5007 }, { -6857.8, 122, 5015.4 } },
			{ { -6813.5, 124, 4766.7 }, { -6824.6, 124, 4778.3 }, { -6852.8, 124, 4780.7 } },
			{ { -6642.4, 124.2, 4751 }, { -6641.3, 124.3, 4763.7 }, { -6632.1, 124.4, 4771.4 }, { -6633.7, 124.4, 4777.9 }, { -6654.1, 124.1, 4803.8 }, { -6654.6, 124.1, 4806 }, { -6674.9, 123.9, 4809.9 }, { -6678.3, 123.9, 4810.9 }, { -6701.7, 123.9, 4835.7 }, { -6710.5, 124, 4841.4 }, { -6738, 124.1, 4850.9 }, { -6757.1, 124.1, 4851.9 }, { -6764.4, 124.1, 4849.7 }, { -6768.3, 124.1, 4845 }, { -6768.5, 124.1, 4843.6 } },
			{ { -6677, 123.9, 4745.5 }, { -6667.1, 123.9, 4744.6 }, { -6651.1, 124.1, 4756.7 }, { -6642.7, 124.3, 4763.8 }, { -6641.3, 124.3, 4763.7 } },
			{ { -6701.1, 123.9, 4721.3 }, { -6702.9, 123.9, 4717.2 }, { -6703, 123.9, 4715.8 }, { -6703.1, 123.9, 4714.4 }, { -6728.5, 124, 4691.8 }, { -6754.6, 124, 4669.9 }, { -6769.9, 124, 4657.1 }, { -6776.4, 124, 4655.5 }, { -6784.7, 124, 4649.9 }, { -6803, 124, 4651.5 }, { -6807.1, 124, 4653.2 }, { -6855, 124, 4657.4 }, { -6863.5, 124, 4658.2 } },
			{ { -6938.9, 124, 4745 }, { -6931.2, 124, 4735.8 } },
			{ { -6945.1, 124, 4739.8 }, { -6940.6, 124, 4734.5 }, { -6937.4, 124, 4730.6 } },
			{ { -6949.4, 124, 4738.8 }, { -6945.1, 124, 4739.8 } },
			{ { -6955.5, 124, 4733.6 }, { -6946.4, 124, 4732.1 }, { -6940.6, 124, 4734.5 } },
			{ { -6864, 124, 4847 }, { -6866.3, 124, 4845.1 }, { -6870.1, 124, 4841.9 }, { -6870.9, 124, 4833.4 } },
			{ { -6865, 124, 4843.6 }, { -6866.3, 124, 4845.1 } },
			{ { -6865.8, 124, 4858.5 }, { -6859.3, 124, 4860.1 }, { -6851, 124, 4865.8 } },
			{ { -6864, 124, 4854.8 }, { -6865.8, 124, 4858.5 } },
			{ { -6871.4, 124, 4868.2 }, { -6868.6, 124, 4868 }, { -6865.7, 124, 4867.8 }, { -6861.8, 124, 4864.6 }, { -6859.3, 124, 4860.1 } },
			{ { -6868.8, 124, 4865.2 }, { -6868.6, 124, 4868 } },
			{ { -6880.7, 124, 4874.7 }, { -6877.9, 124, 4874.5 }, { -6874.2, 124, 4876.3 }, { -6870.1, 124, 4874.5 }, { -6865.7, 124, 4867.8 } },
			{ { -6877.4, 124, 4872.3 }, { -6877.9, 124, 4874.5 } },
			{ { -6892, 124, 4875.7 }, { -6889.7, 124, 4877.7 }, { -6885.9, 124, 4880.9 }, { -6875.5, 124, 4877.8 }, { -6874.2, 124, 4876.3 } },
			{ { -6888.4, 124, 4876.1 }, { -6889.7, 124, 4877.7 } },
			{ { -6902.9, 124, 4873.1 }, { -6911.4, 124, 4864.7 }, { -6911.7, 124, 4861.8 } },
			{ { -6899.2, 124, 4874.9 }, { -6902.9, 124, 4873.1 } },
			{ { -6850.8, 124.2, 4804 }, { -6884, 124.2, 4804 } },
			{ { -6888, 124, 4761.5 }, { -6893, 124, 4775 }, { -6884, 124.2, 4804 } },
		},
		graze = {
			hearthholm_sheep_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6671.1, 123.9, 4775.1, 73 }, { -6673.5, 123.9, 4784.5, 118 }, { -6672.9, 123.9, 4761.3, 270 } } },
			hearthholm_sheep_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6669.6, 123.9, 4783.6, 327 }, { -6669.2, 123.9, 4769.5, 293 }, { -6675.7, 123.8, 4769.6, 87 } } },
			hearthholm_sheep_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6660.4, 124.1, 4771.1, 265 }, { -6662.9, 124, 4763.8, 185 }, { -6670.1, 123.9, 4754.8, 59 } } },
			hearthholm_sheep_4 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6660.7, 124, 4773.2, 232 }, { -6654.9, 124.1, 4768.6, 237 }, { -6663.3, 124, 4783, 154 } } },
			hearthholm_sheep_5 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6681.6, 123.9, 4774.6, 213 }, { -6675.5, 123.9, 4778.3, 183 }, { -6670.7, 123.9, 4790.2, 44 } } },
			hearthholm_sheep_6 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6656.8, 124.1, 4770, 278 }, { -6667.9, 123.9, 4759.7, 143 }, { -6665.6, 124, 4777.4, 45 } } },
			hearthholm_sheep_7 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6725.2, 124, 4651.7, 147 }, { -6720.9, 124, 4658.1, 33 }, { -6737, 124, 4653.5, 228 } } },
			hearthholm_sheep_8 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6700.4, 124, 4660, 206 }, { -6711, 124, 4667.3, 271 }, { -6711.7, 124, 4650.9, 282 } } },
			hearthholm_sheep_9 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6706, 124, 4647.6, 158 }, { -6717.8, 124, 4636, 307 }, { -6697.2, 123.9, 4654.3, 323 } } },
			hearthholm_sheep_10 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6713.7, 124, 4646.3, 136 }, { -6712.7, 124, 4660.2, 110 }, { -6730.6, 124, 4636.8, 10 } } },
			hearthholm_sheep_11 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6730, 124, 4643.2, 315 }, { -6736.8, 124, 4646, 267 }, { -6719.1, 124, 4641.6, 337 } } },
			hearthholm_sheep_12 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6721, 124, 4634.9, 90 }, { -6711.5, 124, 4640.5, 181 }, { -6734.9, 124, 4641.2, 195 } } },
			hearthholm_hen_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6999.2, 123.9, 4883.3, 203 }, { -6999.8, 123.9, 4879.5, 306 }, { -7001.7, 124, 4885.9, 78 } } },
			hearthholm_hen_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6973.8, 123.8, 4907.2, 278 }, { -6967.1, 123.9, 4907.2, 7 }, { -6976.8, 123.8, 4909.4, 81 } } },
			hearthholm_hen_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6978.7, 123.8, 4903.6, 221 }, { -6980.2, 123.8, 4911.2, 300 }, { -6976.5, 123.8, 4907, 147 } } },
			hearthholm_hen_4 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6976.2, 123.9, 4896, 14 }, { -6974, 123.9, 4891.5, 319 }, { -6978.3, 123.9, 4892, 262 } } },
			hearthholm_hen_5 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6967.9, 123.9, 4891.9, 266 }, { -6965.7, 123.9, 4889.4, 36 }, { -6963.2, 123.9, 4894, 16 } } },
		},
		smoke = {
			{ x = -6757.2, y = 145.1, z = 4827.8, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6768.2, y = 141.5, z = 4805.4, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6780.7, y = 142.3, z = 4785.6, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6793.6, y = 143.7, z = 4766.6, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6810, y = 144.6, z = 4749.4, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6859.1, y = 144.7, z = 4710.1, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6899.4, y = 145.6, z = 4713.7, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6920.6, y = 140.1, z = 4715.3, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6941.4, y = 145.7, z = 4710.5, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6934.7, y = 143.8, z = 4689.3, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6941.4, y = 146.2, z = 4635.8, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6952.6, y = 144.5, z = 4661.5, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6860.9, y = 144.9, z = 4590.5, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -7008.9, y = 143.2, z = 4816.2, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -7017.2, y = 145.2, z = 4868.2, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6995.7, y = 143.7, z = 4912.9, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6978.8, y = 146, z = 4933.1, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6961.2, y = 142.8, z = 4947, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6944.2, y = 141.7, z = 4960.5, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6922.6, y = 149.5, z = 4974, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6821.6, y = 142.5, z = 5010.3, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6798.3, y = 137.3, z = 5022.1, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6887.3, y = 144.9, z = 5042.8, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6878.1, y = 142.5, z = 5062.9, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6868.7, y = 141.4, z = 5087, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6888.9, y = 139.4, z = 5093.7, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6911.1, y = 140.3, z = 5112.9, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6972.7, y = 157.8, z = 4735.7, size = 1.5, freed = false, hours = { 8, 24 } },
		},
		fire = { x = -6890, y = 128.9, z = 4850, color = "ff9440", range = 60, brightness = { 1.6, 2.4 }, flicker = { 0.08, 0.25 } },
	},
}
end
node("LifeMaps", ROOT, "shared/LifeMaps.lua")
MODS["shared/LifePath.lua"] = function(script)
--!strict
-- Purpose: where a townsperson, wagon or animal is at a moment of the world clock. Server and clients run the same sums
--   on the same data, so nobody's position has to be sent: a day plan (LifeData) walked over a town's lanes (LifeMaps).
-- Dependencies: none (pure; positions are {x, y, z}), so it runs in the offline tests.
-- Public API: LifePath.graph(map) -> Graph; LifePath.compile(graph, people, clock, graze?) -> { [id]: Mover } (clock = { cycle = seconds
--   per day, posFromClock = game hour -> seconds since 06:00 }; graze = the animals of LifeMaps that wander); LifePath.at(mover, cycle, pos) -> Where;
--   LifePath.held(t, holdFrom, holdTo) -> the time to ask `at` for after somebody was stopped for a talk;
--   LifePath.now(mover, t, clockAt, rain) -> Where: `at` for server time t, or the run for cover while it rains;
--   LifePath.problems(movers) -> { string }.

local M = {}

type Point = { number }
type Spot = { id: string, x: number, y: number, z: number, yaw: number?, seat: number? }
type Map = { spots: { Spot }, lanes: { { Point } } }
type Path = { points: { Point }, at: { number }, length: number }
type Graph = { spots: { [string]: Spot }, nodes: { Point }, links: { { [number]: number } }, spotNode: { [string]: number }, paths: { [string]: Path | false } }
type Stop = { t: number, hour: number, spots: { string }, act: string, key: string, carry: string? }
type Leg = { from: { number }, to: { number }, length: number, start: number, walk: number } -- walk first, then wait at `to`
type Graze = { legs: { Leg }, loop: number, from: number, to: number, speed: number }
type Mover = { id: string, graph: Graph, speed: number, days: { { Stop } }, cycle: number, leader: Mover?, behind: number, cover: string?, side: number, graze: Graze?, gait: boolean }
type Where = { x: number, y: number, z: number, dx: number, dz: number, moving: boolean, inside: boolean, from: string, act: string, spot: string, seat: number, speed: number, carry: string? }

local JOIN = 0.75 -- studs: lane points this close are one crossing
local EASE = 10 -- studs: over this stretch somebody leaves the spot for their side of the lane
local JITTER = 45 -- seconds: how much later than the plan somebody may set off, different every day
local TURN = 1.6 -- studs before and after a bend over which the walk turns
local RUN = 13 -- studs per second to get out of the rain
local PLAY = { speed = 8, x = 9, z = 4.5, ease = 4 } -- children at "play": an eight around the spot, studs; seconds to run into it
local GRAZE_ROUNDS = 4 -- times round its places before an animal's pauses repeat
local CATCH_UP = 1.5 -- after a talk they walk this much faster until they are back on the clock

local function dist(a: Point, b: Point): number
	local x, y, z = a[1] - b[1], a[2] - b[2], a[3] - b[3]
	return math.sqrt(x * x + y * y + z * z)
end

local function hash(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483647
	end
	-- neighbouring days must not give neighbouring numbers
	return (h * 48271) % 2147483647
end

---------------------------------------------------------------------------------------------------------------------
-- Lanes: a graph with a node at every bend, crossing and spot
---------------------------------------------------------------------------------------------------------------------
local function nearestOnLink(p: Point, a: Point, b: Point): (Point, number)
	local vx, vy, vz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local len2 = vx * vx + vy * vy + vz * vz
	local t = len2 > 0 and math.clamp(((p[1] - a[1]) * vx + (p[2] - a[2]) * vy + (p[3] - a[3]) * vz) / len2, 0, 1) or 0
	local q = { a[1] + vx * t, a[2] + vy * t, a[3] + vz * t }
	return q, dist(p, q)
end

function M.graph(map: Map): Graph
	local g: Graph = { spots = {}, nodes = {}, links = {}, spotNode = {}, paths = {} }
	local function link(a: number, b: number)
		if a ~= b then
			local d = dist(g.nodes[a], g.nodes[b])
			g.links[a][b], g.links[b][a] = d, d
		end
	end
	local function add(p: Point): number
		table.insert(g.nodes, p)
		table.insert(g.links, {})
		return #g.nodes
	end
	-- the node at p: an existing one, a new one that splits the link p lies on, or a loose one
	local function nodeAt(p: Point, reach: number): (number, number)
		local best, bestD, a0, b0 = nil :: Point?, math.huge, 0, 0
		for i, n in ipairs(g.nodes) do
			local d = dist(p, n)
			if d <= JOIN then
				return i, d
			end
		end
		for a, to in ipairs(g.links) do
			for b in pairs(to) do
				if a < b then
					local q, d = nearestOnLink(p, g.nodes[a], g.nodes[b])
					if d < bestD then
						best, bestD, a0, b0 = q, d, a, b
					end
				end
			end
		end
		if best and bestD <= reach then
			for _, i in ipairs({ a0, b0 }) do
				if dist(best, g.nodes[i]) <= JOIN then
					return i, bestD
				end
			end
			local n = add(best)
			g.links[a0][b0], g.links[b0][a0] = nil :: any, nil :: any
			link(a0, n)
			link(n, b0)
			return n, bestD
		end
		return 0, math.huge
	end
	for _, lane in ipairs(map.lanes) do
		local prev = 0
		for _, p in ipairs(lane) do
			local n = nodeAt(p, JOIN)
			if n == 0 then
				n = add({ p[1], p[2], p[3] })
			end
			if prev > 0 then
				link(prev, n)
			end
			prev = n
		end
	end
	-- lanes that end against the middle of a later lane
	for i = 1, #g.nodes do
		for a = 1, #g.links do
			for b in pairs(table.clone(g.links[a])) do
				if a < b and i ~= a and i ~= b then
					local _, d = nearestOnLink(g.nodes[i], g.nodes[a], g.nodes[b])
					if d <= JOIN then
						g.links[a][b], g.links[b][a] = nil :: any, nil :: any
						link(a, i)
						link(i, b)
					end
				end
			end
		end
	end
	for _, s in ipairs(map.spots) do
		g.spots[s.id] = s
		local p = { s.x, s.y, s.z }
		local n = nodeAt(p, math.huge)
		if n == 0 or dist(p, g.nodes[n]) > JOIN then
			local own = add(p)
			if n > 0 then
				link(own, n)
			end
			n = own
		end
		g.spotNode[s.id] = n
	end
	return g
end

-- The shortest way over the lanes, nil when the spots are not joined.
function M.path(g: Graph, from: string, to: string): Path?
	local key = from .. ">" .. to
	local known = g.paths[key]
	if known ~= nil then
		return known or nil
	end
	local a, b = g.spotNode[from], g.spotNode[to]
	local best: { [number]: number }, back: { [number]: number }, open: { [number]: boolean } = { [a] = 0 }, {}, { [a] = true }
	while true do
		local n, d = nil :: number?, math.huge
		for i in pairs(open) do
			if best[i] < d then
				n, d = i, best[i]
			end
		end
		if not n or n == b then
			break
		end
		open[n] = nil
		for m, len in pairs(g.links[n]) do
			if d + len < (best[m] or math.huge) then
				best[m], back[m], open[m] = d + len, n, true
			end
		end
	end
	if not best[b] then
		g.paths[key] = false
		return nil
	end
	local points: { Point } = {}
	local n: number? = b
	while n do
		table.insert(points, 1, g.nodes[n])
		n = back[n]
	end
	-- a spot within JOIN of a lane point shares its node: start and end on the spots themselves
	local s, e = g.spots[from], g.spots[to]
	points[1] = { s.x, s.y, s.z }
	if #points == 1 then
		points[2] = points[1]
	end
	points[#points] = { e.x, e.y, e.z }
	local at, sum = { 0 }, 0
	for i = 2, #points do
		sum += dist(points[i - 1], points[i])
		at[i] = sum
	end
	local path: Path = { points = points, at = at, length = sum }
	g.paths[key] = path
	return path
end

local function along(p: Path, d: number): (number, number, number)
	d = math.clamp(d, 0, p.length)
	for i = 2, #p.points do
		if d <= p.at[i] or i == #p.points then
			local a, b = p.points[i - 1], p.points[i]
			local len = p.at[i] - p.at[i - 1]
			local t = len > 0 and (d - p.at[i - 1]) / len or 1
			return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
		end
	end
	return p.points[1][1], p.points[1][2], p.points[1][3]
end

---------------------------------------------------------------------------------------------------------------------
-- Day plans
---------------------------------------------------------------------------------------------------------------------
-- An animal wanders between its places in a fixed round that fits a whole number of times into its hours, so it ends every
-- day where the next one starts.
local function wander(id: string, a: any, posFromClock: (number) -> number): Graze
	local legs: { Leg }, waits: { number }, walks, waited = {}, {}, 0, 0
	local n = #a.places * GRAZE_ROUNDS
	for i = 1, n do
		local from, to = a.places[(i - 1) % #a.places + 1], a.places[i % #a.places + 1]
		local length = dist(from, to)
		waits[i] = a.wait[1] + (a.wait[2] - a.wait[1]) * (hash(id .. i) % 1000 / 1000)
		legs[i] = { from = from, to = to, length = length, start = 0, walk = length / a.speed }
		walks += legs[i].walk
		waited += waits[i]
	end
	local first, last = posFromClock(a.hours[1]), posFromClock(a.hours[2])
	local loop = (last - first) / math.max(1, math.floor((last - first) / (walks + waited)))
	local stretch = math.max(0, (loop - walks) / waited)
	local at = 0
	for i, leg in ipairs(legs) do
		leg.start = at
		at += leg.walk + waits[i] * stretch
	end
	return { legs = legs, loop = loop, from = first, to = last, speed = a.speed }
end

local function grazing(gr: Graze, pos: number): Where
	local u = if pos > gr.from and pos < gr.to then (pos - gr.from) % gr.loop else 0
	local leg = gr.legs[1]
	for _, l in ipairs(gr.legs) do
		if u >= l.start then
			leg = l
		end
	end
	local k = leg.walk > 0 and math.clamp((u - leg.start) / leg.walk, 0, 1) or 1
	local a, b = leg.from, leg.to
	local moving = k > 0 and k < 1
	local yaw = math.rad((if k <= 0 then a else b)[4] or 0)
	local dx, dz = -math.sin(yaw), -math.cos(yaw)
	if moving then
		dx, dz = (b[1] - a[1]) / leg.length, (b[3] - a[3]) / leg.length
	end
	return { x = a[1] + (b[1] - a[1]) * k, y = a[2] + (b[2] - a[2]) * k, z = a[3] + (b[3] - a[3]) * k, dx = dx, dz = dz, moving = moving,
		inside = false, from = "", act = "graze", spot = "", seat = 0, speed = moving and gr.speed or 0 }
end

-- people: { [id] = { speed, day = { { hour, spot or { spots }, act } } or days = { day, day }, with = id, behind = studs } }; the fourth
-- thing in a row = what they carry on the way there
function M.compile(g: Graph, people: { [string]: any }, clock: { cycle: number, posFromClock: (number) -> number }, graze: { [string]: any }?): { [string]: Mover }
	local out: { [string]: Mover } = {}
	for id, p in pairs(people) do
		if not p.with then
			local days: { { Stop } } = {}
			for d, plan in ipairs(p.days or { p.day }) do
				local stops: { Stop } = {}
				for i, e in ipairs(plan) do
					local spots = type(e[2]) == "table" and e[2] or { e[2] }
					table.insert(stops, { t = clock.posFromClock(e[1]), hour = e[1], spots = spots, act = e[3], key = id .. d .. "/" .. i, carry = e[4] })
				end
				table.sort(stops, function(a: Stop, b: Stop)
					return a.t < b.t
				end)
				table.insert(days, stops)
			end
			out[id] = { id = id, graph = g, speed = p.speed, days = days, cycle = clock.cycle, leader = nil, behind = p.behind or 0, cover = p.cover, side = p.side or 0, graze = nil, gait = false }
		end
	end
	for id, p in pairs(people) do
		local lead = p.with and out[p.with]
		if lead then
			out[id] = { id = id, graph = g, speed = lead.speed, days = lead.days, cycle = clock.cycle, leader = lead, behind = p.behind or 6, cover = nil, side = p.side or lead.side, graze = nil, gait = p.gait == true }
		end
	end
	for id, a in pairs(graze or {}) do
		out[id] = { id = id, graph = g, speed = a.speed, days = {}, cycle = clock.cycle, leader = nil, behind = 0, cover = nil, side = 0,
			graze = wander(id, a, clock.posFromClock), gait = true }
	end
	return out
end

-- Stop number i of a day, counting on into the days before (0 = the last stop of the day before).
local function stopAt(m: Mover, cycle: number, i: number): (Stop, number)
	local day = m.days[cycle % #m.days + 1]
	while i < 1 do
		cycle -= 1
		day = m.days[cycle % #m.days + 1]
		i += #day
	end
	return day[i], cycle
end

local function spotOf(s: Stop, cycle: number): string
	return #s.spots == 1 and s.spots[1] or s.spots[hash(s.key .. ":" .. cycle) % #s.spots + 1]
end

local function late(s: Stop, cycle: number): number
	return hash(s.key .. "-" .. cycle) % 1000 / 1000 * JITTER
end

local function still(m: Mover, spot: string, act: string): Where
	local s = m.graph.spots[spot]
	local yaw = math.rad(s.yaw or 0)
	return { x = s.x, y = s.y, z = s.z, dx = -math.sin(yaw), dz = -math.cos(yaw), moving = false, inside = act == "home", from = spot,
		act = act, spot = spot, seat = s.seat or 0, speed = 0 }
end

-- Children never stand still: they run an eight around the spot, out of it when they come and back to it before they go.
-- since, left = seconds since they arrived and until they set off again; behind = seconds one chases the other.
local function playing(w: Where, since: number, left: number, phase: number): Where
	local function spotAt(s: number): (number, number)
		local a = (s + phase) * PLAY.speed / PLAY.x
		local wide = math.clamp(math.min(s, since + left - s) / PLAY.ease, 0, 1)
		wide = wide * wide * (3 - 2 * wide)
		return math.sin(a) * PLAY.x * wide, math.sin(2 * a) * PLAY.z * wide
	end
	local x, z = spotAt(since)
	local nx, nz = spotAt(since + 0.1)
	local dx, dz = nx - x, nz - z
	local len = math.sqrt(dx * dx + dz * dz)
	w.x, w.z = w.x + x, w.z + z
	if len > 0.02 then
		w.dx, w.dz, w.moving, w.speed = dx / len, dz / len, true, len / 0.1
	end
	return w
end

function M.at(m: Mover, cycle: number, pos: number): Where
	if m.graze then
		return grazing(m.graze, pos)
	end
	local day = m.days[cycle % #m.days + 1]
	local i = 0
	for n, s in ipairs(day) do
		if pos >= s.t + late(s, cycle) then
			i = n
		end
	end
	local s, c = stopAt(m, cycle, i)
	local gone = (cycle - c) * m.cycle + pos - s.t - late(s, c)
	local b, bc = stopAt(m, cycle, i - 1)
	local to, from = spotOf(s, c), spotOf(b, bc)
	local path = M.path(m.graph, from, to)
	if not path then
		return still(m, to, s.act)
	end
	local walked = gone * m.speed
	if not m.leader and (walked >= path.length or path.length < 0.1) then
		local w = still(m, to, s.act)
		if s.act == "play" then
			local n, nc = day[i + 1], cycle
			local ahead = 0
			if not n then
				nc, ahead = cycle + 1, m.cycle
				n = m.days[nc % #m.days + 1][1]
			end
			w = playing(w, gone - path.length / m.speed, ahead + n.t + late(n, nc) - pos, m.behind)
		end
		return w
	end
	local d = math.min(walked, path.length) - m.behind
	if d < 0 then -- a wagon behind its horse is still on the last stretch of the way before
		local a, ac = stopAt(m, cycle, i - 2)
		local before = M.path(m.graph, spotOf(a, ac), from)
		if before then
			path, d = before, before.length + d
		end
		d = math.max(d, 0)
	end
	local x, y, z = along(path, d)
	local turn = TURN + m.side * 1.5 -- further out they take a bend wider
	local ax, _, az = along(path, d - turn)
	local bx, _, bz = along(path, d + turn)
	local dx, dz = bx - ax, bz - az
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-3 then
		dx, dz, len = 0, -1, 1
	end
	local moving = walked < (M.path(m.graph, from, to) :: Path).length
	local side = m.side * math.clamp(math.min(d, path.length - d) / EASE, 0, 1)
	-- to their right, so two who meet pass each other; in the middle of a sharp bend (a short dx, dz) nearer the lane
	x, z = x - dz / (2 * turn) * side, z + dx / (2 * turn) * side
	return { x = x, y = y, z = z, dx = dx / len, dz = dz / len, moving = moving, inside = not moving and s.act == "home", from = from,
		act = moving and "walk" or s.act, spot = to, seat = 0, speed = moving and m.speed or 0,
		carry = moving and s.carry or nil }
end

-- The moment somebody is living in, once a talk has kept them: time stands still while held, then runs faster until they
-- have caught up. All in server seconds.
function M.held(t: number, from: number?, to: number?): number
	if not from or t < from then
		return t
	end
	if not to or to < from then
		return from
	end
	return if t <= to then from else math.min(t, from + (t - to) * CATCH_UP)
end

type Rain = { from: number, to: number? } -- server seconds; to = nil while it still falls

local function onWay(path: Path, d: number, spot: string, from: string, speed: number, act: string): Where?
	if d >= path.length then
		return nil
	end
	local x, y, z = along(path, d)
	local ax, _, az = along(path, d - TURN)
	local bx, _, bz = along(path, d + TURN)
	local dx, dz = bx - ax, bz - az
	local len = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
	return { x = x, y = y, z = z, dx = dx / len, dz = dz / len, moving = true, inside = false, from = from, act = act, spot = spot, seat = 0, speed = speed }
end

-- The way to cover from wherever the rain met them: along the lane to the nearer end of the stretch they were on, then on.
local function wayToCover(m: Mover, w: Where, cover: string): Path?
	local out = M.path(m.graph, w.spot, cover)
	if not w.moving then
		return out
	end
	local back = M.path(m.graph, w.from, cover)
	local stretch = M.path(m.graph, w.from, w.spot)
	if not (out and back and stretch) then
		return nil
	end
	-- how far along the stretch they are
	local here: Point, done, best = { w.x, w.y, w.z }, 0, math.huge
	for i = 2, #stretch.points do
		local q, d = nearestOnLink(here, stretch.points[i - 1], stretch.points[i])
		if d < best then
			best, done = d, stretch.at[i - 1] + dist(stretch.points[i - 1], q)
		end
	end
	local onward = stretch.length - done + out.length < done + back.length
	local points: { Point } = { here }
	if onward then
		for i, p in ipairs(stretch.points) do
			if stretch.at[i] > done then
				table.insert(points, p)
			end
		end
	else
		for i = #stretch.points, 1, -1 do
			if stretch.at[i] < done then
				table.insert(points, stretch.points[i])
			end
		end
	end
	for _, p in ipairs((if onward then out else back).points) do
		table.insert(points, p)
	end
	local at, sum = { 0 }, 0
	for i = 2, #points do
		sum += dist(points[i - 1], points[i])
		at[i] = sum
	end
	return { points = points, at = at, length = sum }
end

-- clockAt(server seconds) -> cycle, seconds since 06:00
function M.now(m: Mover, t: number, clockAt: (number) -> (number, number), rain: Rain?): Where
	if not (rain and m.cover) or t < rain.from then
		return M.at(m, clockAt(t))
	end
	local cover = m.cover :: string
	if not rain.to or t < rain.to then
		local w = M.at(m, clockAt(rain.from))
		if w.inside then
			return w
		end
		local path = wayToCover(m, w, cover)
		return path and onWay(path, (t - rain.from) * RUN, cover, w.from, RUN, "run") or still(m, cover, "home")
	end
	-- it has stopped: back out, to where the plan wants them by then
	local w = M.at(m, clockAt(rain.to))
	for _ = 1, 2 do
		local path = M.path(m.graph, cover, w.spot)
		w = M.at(m, clockAt(rain.to + (path and path.length or 0) / m.speed))
	end
	local path = M.path(m.graph, cover, w.spot)
	return path and onWay(path, (t - rain.to) * m.speed, w.spot, cover, m.speed, "walk") or M.at(m, clockAt(t))
end

---------------------------------------------------------------------------------------------------------------------
-- Checks (offline tests, and a warning at start-up)
---------------------------------------------------------------------------------------------------------------------
function M.problems(movers: { [string]: Mover }): { string }
	local out: { string } = {}
	for id, m in pairs(movers) do
		for c = 0, #m.days - 1 do
			for i, s in ipairs(m.days[c + 1]) do
				local b, bc = stopAt(m, c + #m.days, i - 1)
				local nextT = m.days[c + 1][i + 1]
				local after = nextT and nextT.t or m.cycle + m.days[(c + 1) % #m.days + 1][1].t
				for _, to in ipairs(s.spots) do
					if not m.graph.spots[to] then
						table.insert(out, string.format("%s: no spot %s", id, to))
						continue
					end
					for _, from in ipairs(b.spots) do
						local p = m.graph.spots[from] and M.path(m.graph, from, to)
						if not p then
							table.insert(out, string.format("%s: no way from %s to %s", id, from, to))
						elseif p.length / m.speed + JITTER > after - s.t then
							table.insert(out, string.format("%s: %s to %s takes %.0f s, only %.0f s in the plan (day %d)", id, from, to, p.length / m.speed + JITTER, after - s.t, bc))
						end
					end
				end
			end
		end
	end
	for id, m in pairs(movers) do
		if m.cover and not m.graph.spots[m.cover] then
			table.insert(out, string.format("%s: no cover %s", id, m.cover))
		end
	end
	table.sort(out)
	return out
end

return M
end
node("LifePath", ROOT, "shared/LifePath.lua")
MODS["shared/LifeProps.lua"] = function(script)
--!strict
-- Purpose: the things townsfolk hold while they work, eat or carry: which model, on which body part, and how it sits there.
-- Dependencies: none (pure data). The models are MeshParts in ReplicatedStorage.LifePropModels, named as `model`; one that is not
--   in the place leaves the hand empty. Their middle hangs `at` studs (x right, y up, z back) from the middle of the body part.
-- Public API: LifeProps[name] = { model? | box = { size = { x, y, z }, color, glow }, part, at, turn (degrees x, y, z) }.

type Prop = { model: string?, box: { size: { number }, color: string, glow: boolean }?, part: string, at: { number }, turn: { number } }

local props: { [string]: Prop } = {
	rake = { model = "PropRake", part = "LeftHand", at = { 0, -0.1, 0.06 }, turn = { 148, 0, 0 } }, -- modelled standing on its handle: head down
	hammer = { model = "PropSetter", part = "RightHand", at = { 0, -0.32, 0 }, turn = { 0, 0, 0 } },
	-- the bar on the anvil: it lies in front of the smith, so it hangs on his middle and not on the arm that strikes it
	iron = { box = { size = { 0.9, 0.14, 0.2 }, color = "ff8a2e", glow = true }, part = "HumanoidRootPart", at = { 0.1, 0.78, -2.9 }, turn = { 0, 12, 0 } },
	bowl = { model = "PropBowl", part = "RightHand", at = { 0, -0.3, -0.25 }, turn = { -100, 0, 0 } },
	trowel = { model = "PropTrowel", part = "RightHand", at = { 0, -0.25, -0.05 }, turn = { 50, 0, 0 } },
	coin = { model = "PropCoin", part = "RightHand", at = { 0, -0.24, 0 }, turn = { 0, 0, 0 } },
	pail = { model = "PropPail", part = "LeftHand", at = { 0, -0.72, 0 }, turn = { 0, 0, 0 } },
	-- two hands hold these: on the chest, so they stay level while the arms move
	basket = { model = "PropShopping", part = "UpperTorso", at = { 0, -0.15, -1.45 }, turn = { 0, 0, 0 } },
	catch = { model = "PropCatch", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 0, 0 } },
}

return props
end
node("LifeProps", ROOT, "shared/LifeProps.lua")
MODS["shared/LifeShow.lua"] = function(script)
--!strict
-- Purpose: draws the daily life of towns on this client: people walk their lanes, work, sit, look at you and greet you,
--   step out of a rider's way, run from the rain and go indoors. Wagons and animals (tag LifeMover) use the same path.
--   Only what is near is moved; the server knows the same spots from the same clock (LifeService).
--   They nod to each other and to you in passing and look up from their work; tools, sparks and smoke are LifeFx's.
-- Dependencies: LifePath, LifeData, LifeMaps, LifeActs, LifeFx, LoreUiConfig beside it; WorldTime; attributes set by LifeService.
-- Public API: start(shown): shown(model, visible) hides or shows somebody going indoors; inside(model) -> boolean;
--   body(model) -> what the movement layer reads (CFrame, AssemblyLinearVelocity)?; pose(model, pose, drop, dt) -> drop
--   (adds the act, the look and the greeting to Locomotion's pose); greet(model): one wave; freed(on): the keep is open.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Path = require(script.Parent:WaitForChild("LifePath")) :: any
local Data = require(script.Parent:WaitForChild("LifeData")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local Acts = require(script.Parent:WaitForChild("LifeActs")) :: any
local Fx = require(script.Parent:WaitForChild("LifeFx")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime")) :: any

local M = {}

type Body = { model: Model, id: string, root: BasePart, lift: number, where: any, cf: CFrame, vel: Vector3, y: number, side: number,
	sideWant: number, fresh: boolean, near: boolean, rest: boolean, inside: boolean, rayAt: number, gait: number, proxy: { CFrame: CFrame, AssemblyLinearVelocity: Vector3 } }

type Acting = { act: string, w: number, look: number, wave: number, hushed: boolean, carry: string?, c: number, phase: number,
	nodAt: number, nodTo: Vector3?, upAt: number, up: number }

local movers: { [string]: any } = {}
local bodies: { [Model]: Body } = {}
local acting: { [Model]: Acting } = setmetatable({}, { __mode = "k" }) :: any
local show: (Model, boolean) -> () = function() end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function clockAt(t: number): (number, number)
	local s = WorldTime.state(t)
	return s.cycle, s.pos
end

local function hourNow(): number
	return WorldTime.state().clock
end

local function rain(): any
	local from = ReplicatedStorage:GetAttribute("LifeRainFrom")
	local to = ReplicatedStorage:GetAttribute("LifeRainTo")
	return from and { from = from, to = if to and to >= from then to else nil } or nil
end

local function openTown(town: string)
	if ReplicatedStorage:GetAttribute("Life_" .. town) and Maps[town] then
		local compiled = Path.compile(Path.graph(Maps[town]), Data.towns[town].people,
			{ cycle = WorldTime.CycleSeconds, posFromClock = WorldTime.posFromClock }, Maps[town].graze)
		for id, m in pairs(compiled) do
			movers[id] = m
		end
		Fx.town(town)
	end
end

local function add(inst: Instance)
	local id = inst:GetAttribute("LifeId")
	if not (inst:IsA("Model") and type(id) == "string") or bodies[inst] then
		return
	end
	local root = inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local hum = inst:FindFirstChildOfClass("Humanoid")
	local cf = inst:GetPivot()
	bodies[inst] = { model = inst, id = id, root = root, lift = hum and hum.HipHeight + root.Size.Y / 2 or 0, where = nil, cf = cf, vel = Vector3.zero,
		y = cf.Y, side = 0, sideWant = 0, fresh = true, near = false, rest = false, inside = false, rayAt = 0, gait = 0,
		proxy = { CFrame = cf, AssemblyLinearVelocity = Vector3.zero } }
end

local function watch(inst: Instance)
	add(inst)
	inst:GetAttributeChangedSignal("LifeId"):Connect(function()
		add(inst)
	end)
end

-- Riders and runners close by: the walkers ahead of them step off the middle of the lane.
local fast: { { pos: Vector3, dir: Vector3 } } = {}
local function readFast(eye: Vector3)
	table.clear(fast)
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - eye).Magnitude < CFG.Range then
			local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			if v.Magnitude > CFG.StepAsideSpeed then
				table.insert(fast, { pos = root.Position, dir = v.Unit })
			end
		end
	end
end

local function stepAside(b: Body)
	b.sideWant = 0
	for _, f in ipairs(fast) do
		local to = (b.cf.Position - f.pos) * Vector3.new(1, 0, 1)
		local ahead = to:Dot(f.dir)
		local off = to - f.dir * ahead
		if ahead > -3 and ahead < CFG.StepAsideRange and off.Magnitude < CFG.StepAsideWidth then
			-- away from the rider's line, on the side they are already on
			local right = b.cf.RightVector
			b.sideWant = (off.Magnitude > 0.2 and off:Dot(right) < 0) and -CFG.StepAside or CFG.StepAside
		end
	end
end

local function ground(b: Body, now: number)
	if now < b.rayAt then
		return
	end
	b.rayAt = now + CFG.GroundSeconds
	rayParams.FilterDescendantsInstances = { b.model.Parent :: Instance, Players.LocalPlayer.Character :: any }
	local p = Vector3.new(b.where.x, b.where.y, b.where.z) + b.cf.RightVector * b.side
	local hit = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), rayParams)
	b.y = hit and hit.Position.Y or b.where.y
end

local function actingOf(model: Model): Acting
	local a = acting[model]
	if not a then
		a = { act = "stand", w = 0, look = 0, wave = -10, hushed = false, carry = nil, c = 0, phase = 0, nodAt = -100, nodTo = nil, upAt = -100, up = 0 }
		acting[model] = a
	end
	return a
end

-- Two who pass each other nod; so does somebody walking by a friend who stands or sits. Only among the few near people.
local function nods(now: number)
	for model, b in pairs(bodies) do
		if not (b.near and b.where and b.where.moving and b.where.act ~= "run") or model:HasTag("LifeMover") then
			continue
		end
		local a = actingOf(model)
		if now - a.nodAt < CFG.NodAgain then
			continue
		end
		for other, o in pairs(bodies) do
			if other ~= model and o.near and not other:HasTag("LifeMover") then
				local to = o.cf.Position - b.cf.Position
				local facing = o.cf.LookVector:Dot(to) < 0 -- they can see the one who comes
				if to.Magnitude < CFG.NodRange and b.cf.LookVector:Dot(to) > to.Magnitude * 0.45 and facing then
					local back = actingOf(other)
					a.nodAt, a.nodTo = now, o.cf.Position
					if now - back.nodAt > CFG.NodAgain then
						back.nodAt, back.nodTo = now + 0.35, b.cf.Position -- the answer comes a moment later
					end
					break
				end
			end
		end
	end
end

local farAt = 0
local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or next(movers) == nil then
		return
	end
	local eye, now = cam.CFrame.Position, WorldTime.serverNow()
	Fx.step(dt, eye, hourNow)
	local shower = rain()
	farAt += dt
	local doFar = farAt >= CFG.FarSeconds
	if doFar then
		farAt = 0
		readFast(eye)
		nods(os.clock())
	end
	for model, b in pairs(bodies) do
		local mover = movers[b.id]
		if not (model.Parent and mover) then
			continue
		end
		if not (b.near and not b.rest or doFar) then -- somebody who stands still is looked at a few times a second only
			continue
		end
		local from, to = model:GetAttribute("LifeHoldFrom"), model:GetAttribute("LifeHoldTo")
		local w = Path.now(mover, Path.held(now, from, to), clockAt, shower)
		b.where = w
		if w.inside ~= b.inside then
			b.inside = w.inside
			show(model, not w.inside)
		end
		local flat = Vector3.new(w.x, w.y, w.z)
		local d = (flat - eye).Magnitude
		b.near = d < CFG.Range and not w.inside
		if d > CFG.FarRange then
			continue
		end
		if from ~= nil and to == nil then -- in a talk: the server has turned them
			b.proxy.AssemblyLinearVelocity = Vector3.zero
			b.cf = model:GetPivot()
			b.proxy.CFrame = b.cf
			continue
		end
		local step = b.near and not b.rest and dt or CFG.FarSeconds
		if b.near and w.moving then
			stepAside(b)
			ground(b, now)
		else
			b.sideWant = 0
			b.y = w.y
		end
		local ease = b.fresh and 1 or 1 - math.exp(-6 * step)
		b.side += (b.sideWant - b.side) * (b.fresh and 1 or 1 - math.exp(-4 * step))
		local want = CFrame.lookAt(Vector3.zero, Vector3.new(w.dx, 0, w.dz))
		local turned = b.cf.Rotation:Lerp(want, ease)
		local y = b.fresh and b.y or (b.cf.Y - b.lift) + (b.y - (b.cf.Y - b.lift)) * (1 - math.exp(-14 * step))
		b.cf = turned + Vector3.new(w.x, y + b.lift, w.z) + want.RightVector * b.side
		b.vel = Vector3.new(w.dx, 0, w.dz) * w.speed
		b.fresh = false
		b.proxy.CFrame, b.proxy.AssemblyLinearVelocity = b.cf, b.vel
		if mover.gait and w.moving and b.near then -- animals are one piece: they rock from leg to leg as they go
			b.gait += dt * math.min(3, 1.2 + w.speed * 0.3) * 2 * math.pi
			b.cf *= CFrame.Angles(math.sin(b.gait * 2) * 0.012, 0, math.sin(b.gait) * 0.03) + Vector3.new(0, math.abs(math.sin(b.gait)) * 0.05, 0)
		end
		local is = model:GetPivot()
		local settled = (is.Position - b.cf.Position).Magnitude < 0.01 and is.LookVector:Dot(b.cf.LookVector) > 0.99999
		b.rest = settled and not w.moving
		if not settled then
			model:PivotTo(b.cf)
		end
	end
end

function M.inside(model: Instance): boolean
	local b = bodies[model :: Model]
	return b ~= nil and b.inside
end

function M.body(model: Model): any
	local b = bodies[model]
	return b and movers[b.id] and b.proxy or nil
end

function M.greet(model: Model)
	local a = acting[model]
	if a then
		a.wave = os.clock()
	end
end

local function lay(pose: any, act: any, w: number, t: number, keep: number, still: number?)
	for joint, p in pairs(act.pose) do
		local a = pose[joint] or { 0, 0, 0 }
		pose[joint] = { a[1] * (1 - w * keep) + p[1] * w, a[2] * (1 - w * keep) + p[2] * w, a[3] * (1 - w * keep) + p[3] * w }
	end
	for joint, s in pairs(act.swing or {}) do
		local a = pose[joint] or { 0, 0, 0 }
		local k = math.sin((t * s[4] + s[5]) * 2 * math.pi) * w * (1 - (still or 0))
		pose[joint] = { a[1] + s[1] * k, a[2] + s[2] * k, a[3] + s[3] * k }
	end
end

-- Lays the act, the look at the player and a greeting over Locomotion's pose. Returns the new root drop.
function M.pose(model: Model, pose: any, drop: number?, dt: number): number
	local b = bodies[model]
	local a = actingOf(model)
	local now = os.clock()
	local talking = b and model:GetAttribute("LifeHoldFrom") ~= nil and model:GetAttribute("LifeHoldTo") == nil
	local w = b and movers[b.id] and b.where
	local doing = if w then not w.moving and w.act else model:GetAttribute("Act")
	local want = doing and not talking and Acts[doing] and doing or "stand"
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cf = b and b.cf or (model.PrimaryPart and model.PrimaryPart.CFrame) or CFrame.identity
	if want == "talk" and model:GetAttribute("Hush") and root then
		-- they stop talking when somebody comes near, and carry on once they have passed
		local range = if a.hushed then CFG.HushEnd else CFG.HushRange
		a.hushed = (root.Position - cf.Position).Magnitude < range
		want = a.hushed and "stand" or want
	end
	-- one act fades out before the next comes in
	local goal = if a.act == want then 1 else 0
	a.w += math.clamp(goal - a.w, -dt * CFG.ActFade, dt * CFG.ActFade)
	if a.w <= 0 and a.act ~= want then
		a.act = want
	end
	local act = Acts[a.act]
	local ease = a.w * a.w * (3 - 2 * a.w)
	-- on the way with something in their arms
	local load = w and w.moving and w.carry and "carry_" .. w.carry or nil
	a.c += math.clamp((load and a.carry == load and 1 or 0) - a.c, -dt * CFG.ActFade, dt * CFG.ActFade)
	if a.c <= 0 then
		a.carry = load
	end
	if a.carry and a.c > 0 then
		lay(pose, Acts[a.carry], a.c, 0, 1)
	end
	local busy = ease > 0.3 and act or a.carry and Acts[a.carry] or nil
	Fx.hold(model, busy and busy.tool, busy and busy.set)
	if ease > 0 then
		local t = now + #model.Name * 1.7
		lay(pose, act, ease, t, 1, a.up)
		if act.burst then
			local u = (t * act.burst.every - act.burst.phase) % 1
			if u < a.phase and ease > 0.95 and a.up < 0.3 then
				Fx.burst(act.burst.kind, cf * CFrame.new(act.burst.at[1], act.burst.at[2], act.burst.at[3]))
			end
			a.phase = u
		end
		if act.sit or act.kneel or act.ground then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local hip = hum and hum.HipHeight or 2
			local seat = w and w.seat > 0 and w.seat or CFG.SeatHeight
			local down = if act.kneel then hip * 0.5 elseif act.ground then hip - CFG.ThighHalf else hip - seat - CFG.ThighHalf
			drop = (drop or 0) * (1 - ease) + down * ease
		end
	end
	-- the eyes follow whoever comes close, and one hand goes up when they greet
	local look = 0
	if root then
		local to = cf:PointToObjectSpace(root.Position)
		if to.Magnitude < CFG.LookRange then
			local yaw = math.deg(math.atan2(-to.X, -to.Z))
			look = math.abs(yaw) < CFG.LookDegrees * 1.8 and math.clamp(yaw, -CFG.LookDegrees, CFG.LookDegrees) or 0
		end
	end
	local bent = act.pose.N and act.pose.N[1] < -6 and ease > 0.5
	if look ~= 0 and now - a.upAt > CFG.LookUpAgain then
		a.upAt = now
		if not bent and now - a.nodAt > CFG.NodAgain then -- somebody who is not busy nods to a player who comes by
			a.nodAt, a.nodTo = now + 0.3, nil
		end
	elseif look ~= 0 and now - a.upAt > CFG.LookUpSeconds then
		a.upAt = math.max(a.upAt, now - CFG.LookUpAgain + 1) -- still there: carry on working, no second look until they have gone and come back
	end
	local up = bent and look ~= 0 and now - a.upAt < CFG.LookUpSeconds
	a.up += ((up and 1 or 0) - a.up) * (1 - math.exp(-5 * dt))
	if bent and not up then
		look = 0 -- the eyes stay on the work
	end
	local nod = now - a.nodAt
	if a.nodTo and nod > 0 and nod < CFG.NodTurn then
		local to = cf:PointToObjectSpace(a.nodTo)
		look = math.clamp(math.deg(math.atan2(-to.X, -to.Z)), -CFG.LookDegrees, CFG.LookDegrees)
	end
	a.look += (look - a.look) * (1 - math.exp(-4 * dt))
	local n = pose.N or { 0, 0, 0 }
	local dip = nod > 0.2 and nod < 0.2 + CFG.NodSeconds and math.sin((nod - 0.2) / CFG.NodSeconds * math.pi) * CFG.NodDegrees or 0
	pose.N = { n[1] * (1 - a.up) + a.up * 4 - dip, n[2] + a.look, n[3] }
	local since = now - a.wave
	if since < CFG.GreetSeconds then
		local u = since / CFG.GreetSeconds
		lay(pose, Acts.greet, math.clamp(math.min(u, 1 - u) * 4, 0, 1), since, 1)
	end
	return drop or 0
end

-- Whether the people from the keep are home again in this player's story: then their chimneys smoke too.
function M.freed(on: boolean)
	Fx.freed(on)
end

function M.start(shown: (Model, boolean) -> ())
	show = shown
	for town in pairs(Data.towns) do
		openTown(town)
		ReplicatedStorage:GetAttributeChangedSignal("Life_" .. town):Connect(function()
			openTown(town)
		end)
	end
	for _, tag in ipairs({ "LoreNpc", "LifeMover" }) do
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(m)
			bodies[m :: Model] = nil
		end)
		for _, m in ipairs(CollectionService:GetTagged(tag)) do
			watch(m)
		end
	end
	-- after replication and before drawing, so the server's own coarse steps are never seen
	RunService.PreRender:Connect(step)
end

return M
end
node("LifeShow", ROOT, "shared/LifeShow.lua")
MODS["shared/LoreItems.lua"] = function(script)
--!strict
-- Purpose: quest items the questlines hand out (keys, chits, the road fund chest), in ItemData's item shape.
-- Dependencies: none. ItemData merges this table into ItemData.Items (patch marker [ElysiumLore]), so the
-- inventory, the F2 admin menu and GiveItem all see them like any other item.
-- Public API: returns { [itemId] = itemDef }.

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

return {
	CryptGrateKey = {
		name = "Crypt Grate Key", kind = "quest", rarity = "uncommon", stack = 1, weight = 0.2,
		icon = "charm", iconColor = hex("#8C7A5B"), caption = "Quest",
		desc = "Brannock iron, three generations old. It opens the grate above the crypt of Hearthholm.",
		quest = "sealed_keep",
	},
	RoadFundChest = {
		name = "Brewham Road Fund", kind = "quest", rarity = "uncommon", stack = 1, weight = 3,
		icon = "bag", iconColor = hex("#7A5A3A"), caption = "Quest",
		desc = "A small iron-bound chest, heavier than it looks. Every coin in it is owed to the road.",
		quest = "second_pour",
	},
	ReserveStoreChit = {
		name = "Reserve Store Chit", kind = "quest", rarity = "rare", stack = 1, weight = 0.05,
		icon = "roll", iconColor = hex("#B9B2A6"), caption = "Quest",
		desc = "Stamped by a Senior Inquisitor. Shown at the third reservoir, it opens the reserve stores.",
		quest = "eleventh_day",
	},
	ReservoirComponent = {
		name = "Reservoir Component", kind = "quest", rarity = "rare", stack = 1, weight = 4,
		icon = "flask", iconColor = hex("#C2A059"), caption = "Quest",
		desc = "A part of the Wall's reservoirs, warm to the touch. The protocol cannot be carried out without it.",
		quest = "eleventh_day",
	},
}
end
node("LoreItems", ROOT, "shared/LoreItems.lua")
MODS["shared/LoreUiConfig.lua"] = function(script)
--!strict
-- Purpose: the numbers LoreClient needs: dialogue buttons, nameplates, walk-past barks, idles, journal.
-- Dependencies: none. Copied to every player: nothing here (or in this folder) may tell a story secret.
-- Public API: returns the config table. LoreClient reads it; nothing writes it at run time.

local C = {}

C.Talk = {
	ContinueText = "Continue",
	LeaveText = "Leave",
}

C.Npc = {
	NameplateRange = 28, -- studs: name and role shown above the head within this distance
}

-- Walk-past barks (client) ----------------------------------------------------------------------------------------
C.Idle = {
	-- NPC idles reuse the movement layer (ReplicatedStorage.Locomotion: breathing, weight shifts, a wandering look)
	Range = 90, -- studs from the camera: no NPC is posed beyond this
	Max = 16, -- at most this many NPCs posed at once (the nearest)
	RefreshSeconds = 0.5, -- how often the nearest set is picked again (a throttled Heartbeat; no Scheduler exists)
}

-- Daily life of towns (LifeShow on the client, LifeService on the server)
C.Life = {
	Range = 130, -- studs from the camera: people in here move every frame and stand on the real ground
	FarRange = 420, -- up to here they move in coarse steps, beyond it not at all
	FarSeconds = 0.2,
	ServerRange = 450, -- the server moves a walking rig along only while a player is this close
	GroundSeconds = 0.2, -- how often a near walker looks for the ground under it
	ActFade = 2.2, -- per second: how fast one act turns into the next
	SeatHeight = 1.4, -- studs, for a spot that names no seat of its own
	ThighHalf = 0.5,
	LookRange = 12, LookDegrees = 50, -- they look at a player this close, turning the head this far
	HushRange = 18, HushEnd = 26, -- people marked Hush stop talking inside the first, and start again outside the second
	GreetSeconds = 2.4,
	StepAside = 2.6, StepAsideSpeed = 18, StepAsideRange = 26, StepAsideWidth = 5, -- faster than a running player: riders
	NodSeconds = 0.9, NodDegrees = 15, -- a nod in passing: the head dips once
	NodRange = 9, NodAgain = 25, -- studs between two who pass, and seconds before the same one nods again
	NodTurn = 1.7, -- seconds the head stays turned to the one they nodded at
	LookUpSeconds = 3.2, LookUpAgain = 14, -- bent over their work they look up when a player comes near, then carry on
	StoryTags = { "HearthholmBedroll" }, -- things of the map that go when this player's story says so (NpcWorld scenery)
	FreedTag = "HearthholmBedroll", -- once this one is gone, the people of the keep are home and their chimneys smoke
	BurstRange = 70, -- studs from the camera for sparks and straw
	Bursts = { -- Count and Rate go by quality level 0 to 3
		sparks = { Count = { 2, 5, 9, 14 }, Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = Color3.fromRGB(255, 226, 150), ColorEnd = Color3.fromRGB(255, 120, 40),
			Size = 0.16, SizeEnd = 0.02, Clear = 0, Life = { 0.25, 0.6 }, Speed = { 7, 14 }, Spread = 65, Pull = Vector3.new(0, -38, 0), Light = 1 },
		straw = { Count = { 1, 2, 4, 6 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(214, 190, 116),
			Size = 0.22, SizeEnd = 0.12, Clear = 0.1, Life = { 0.4, 0.8 }, Speed = { 3, 6 }, Spread = 45, Pull = Vector3.new(0, -16, 0), Light = 0 },
	},
	SmokeRange = 380, SmokeSeconds = 1.5, SmokeMax = { 3, 5, 8, 10 },
	Smoke = { Rate = { 1, 1.5, 2.2, 3 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(226, 224, 220),
		Size = 1.2, SizeEnd = 5.5, Clear = 0.62, Life = { 5, 8 }, Speed = { 2.4, 3.6 }, Spread = 7, Pull = Vector3.new(0.35, 0.1, 0.2), Light = 0 },
}

C.Barks = {
	Range = 11, -- studs: the nearest NPC this close to the local player may speak
	CheckHz = 2, -- client check rate (a throttled Heartbeat; no Scheduler exists)
	ShowSeconds = 4.5,
	PerNpcGap = 40, -- seconds before the same NPC speaks to this player again
	GlobalGap = 9, -- seconds between any two barks on this client
	MaxLength = 70,
	DawnHours = { 5, 8 },
	DuskHours = { 18, 21 },
	NightFrom = 21, -- night runs from here past midnight to DawnHours[1]
}

-- Journal (client) ------------------------------------------------------------------------------------------------
C.Journal = {
	Letter = "O", -- by its printed letter (UI.keyIs; the owner types on AZERTY). J, K, L, M, P, B, I are taken
	GamepadKey = nil, -- every pad button is taken (ControlsData): pads open it from the pause menu (Menu, then Journal)
	Width = 560,
	Height = 600,
}

-- Quest gates (client): how a gate of the map swings open for the player who may pass
C.Gate = {
	SwingDegrees = 88,
	SwingSeconds = 1.1,
}

-- Foes that walk in from afar (client): they come out of the haze instead of popping into sight
C.WalkIn = {
	FadeSeconds = 1.8,
}

return C
end
node("LoreUiConfig", ROOT, "shared/LoreUiConfig.lua")
-- Offline playthrough of The sealed keep through LoreCore, the way the server drives it.
local LoreRegistry = require(ROOT:WaitForChild("LoreRegistry"))
local Core = require(ROOT:WaitForChild("LoreCore"))
local reg = LoreRegistry.get(require(ROOT:WaitForChild("LoreItems")))
local RACE = "Dwarf"
local st = Core.newState()
local fails = 0
local function check(ok, what)
	if not ok then fails += 1; print("FAIL", what) end
end
local played, docs, gifts = {}, {}, {}
local function drain(out)
	for _, o in ipairs(out) do
		if o.kind == "doc" then table.insert(docs, o.doc)
		elseif o.kind == "give" then table.insert(gifts, o.item)
		elseif o.kind == "play" then table.insert(played, o) end
	end
end
-- runs a talk from (quest, node), picking replies whose text contains the next pick
local function run(quest, node, picks)
	local i = 1
	while node do
		local out = {}
		local view = Core.enter(reg, st, RACE, quest, node, out)
		check(view ~= nil, "node " .. tostring(node))
		if not view then return end
		local pick = 0
		if #view.replies > 0 then
			local want = picks[i]; i += 1
			for k, r in ipairs(view.replies) do
				if want and string.find(r.text, want, 1, true) then pick = k end
			end
			check(pick > 0, ("no reply %q at %s"):format(tostring(want), node))
			if pick == 0 then return end
		end
		node = Core.choose(reg, st, RACE, quest, node, view, pick, out)
		Core.runRules(reg, st, RACE, out)
		drain(out)
	end
end
local function talk(spawnId, picks)
	local q, n = Core.greetingFor(reg, st, RACE, spawnId)
	check(n ~= nil, "greeting for " .. spawnId)
	if n then run(q, n, picks or {}) end
end
local function playQueued()
	while #played > 0 do
		local p = table.remove(played, 1)
		run(p.quest, p.node, {})
	end
end
local function stage(q) return st.q[q] and st.q[q].s end
local function event(effects, quest)
	local out = {}
	Core.applyEffects(reg, st, effects, quest, RACE, out)
	Core.runRules(reg, st, RACE, out)
	drain(out)
end
local function object(id, picks)
	local o = reg.objects[id]
	if o.node then run(o.quest, o.node, picks or {}) end
	if o.effects then event(o.effects, o.quest) end
	if o.once then st.f["used_" .. id] = true end
end
local function scene(id)
	for _, s in ipairs(reg.scenes) do
		if s.id == id then
			st.f["scene_" .. id] = true
			run(s.quest, s.node, {})
		end
	end
end
local function foe(id)
	local f = reg.foes[id]
	local ctx = Core.context(reg, st, RACE)
	check(require(ROOT:WaitForChild("LoreConditions")).eval(f.when, ctx), "foe " .. id .. " eligible")
	event(f.onDefeat, f.quest)
	if f.play then run(f.quest, f.play, {}) end
end

reg.marked["hearthholm.crypt_door"] = true -- the new village stands; the old one is tested at the end
local out = {}
Core.begin(reg, st, out); drain(out); played = {}
run("sealed_keep", "carriage_wake", { "Take the ring" })
check(stage("sealed_keep") == "notice", "after the Carriage: notice, got " .. tostring(stage("sealed_keep")))
object("joes_notice")
check(stage("sealed_keep") == "first_cup", "notice read")
check(docs[1] == "joes_notice", "notice document opened")
talk("joe", { "I read your notice", "I'll go in with you" })
check(stage("sealed_keep") == "prepare", "prepare, got " .. tostring(stage("sealed_keep")))
talk("smith", { "Can the keep doors be opened?" })
talk("shrinekeeper", { "I'm ready" })
print("after smith+shrine:", stage("sealed_keep"), st.f.saw_smith, st.f.saw_shrinekeeper)
check(stage("sealed_keep") == "hold_green", "hold the green")
foe("green_fallen")
scene("mansion_enter")
check(stage("sealed_keep") == "mansion", "mansion")
check(not st.f.found_crypt_key and table.find(gifts, "CryptGrateKey") == nil, "the smith gives no key")
object("crypt_door", { "Leave it for now" })
check(stage("sealed_keep") == "mansion", "the grate stays shut without the key")
object("lords_desk", { "Take the key" })
object("lords_desk", { "Read the papers" })
object("crypt_door", { "Unlock the grate" })
print("grave house:", stage("sealed_keep"))
check(stage("sealed_keep") == "crypt", "crypt, got " .. tostring(stage("sealed_keep")))
do
	local keys = 0
	for _, id in ipairs(gifts) do keys += id == "CryptGrateKey" and 1 or 0 end
	check(keys == 1, "one grate key, from the lord's desk")
end
scene("crypt_enter")
foe("lord_guardian")
check(stage("sealed_keep") == "household", "household, got " .. tostring(stage("sealed_keep")))
object("survivor_1"); object("survivor_2"); object("survivor_3")
check(stage("sealed_keep") == "throne_room", "throne room, got " .. tostring(stage("sealed_keep")))
local hidden = Core.hidden(reg, st, RACE)
check(table.find(hidden, "lady") == nil, "lady visible in the throne room")
check(table.find(hidden, "survivor_1") ~= nil, "survivor gone after leading out")
talk("lady", { "Draw your blade" })
foe("lady_isolde")
check(table.find(Core.hidden(reg, st, RACE), "lady") ~= nil, "lady hidden after the fight")
local before = Core.points(reg, st, "hearthholm", RACE)
talk("joe", { "carry word" })
check(stage("sealed_keep") == "aftermath", "aftermath")
check(st.q.sealed_keep.d == true, "sealed keep done")
check(stage("road_remembers") == "offering", "long road south starts arc 2, got " .. tostring(stage("road_remembers")))
print("hearthholm standing", before, "->", Core.points(reg, st, "hearthholm", RACE), "tier", Core.tier(reg, st, "hearthholm", RACE))
check(Core.tier(reg, st, "hearthholm", RACE) >= 4, "hearthholm tier rises")
-- swearing
local ok, msg = Core.swear(reg, st, "hearthholm", RACE, 1000, {})
print("swear:", ok, msg)
check(ok, "swear to hearthholm")
local ok2 = Core.swear(reg, st, "brewham", RACE, 2000, {})
check(not ok2, "second oath in a bloc refused (tier or cooldown)")
-- save round trip
local packed = Core.pack(st)
local st2 = Core.normalize(reg, packed)
check(st2.q.sealed_keep.s == "aftermath" and st2.f.lady_defeated and st2.sw.orchard.f == "hearthholm", "save round trip")
local j = Core.journal(reg, st, RACE)
print("journal quests", #j.quests, "standing rows", #j.standing)
-- Tiefling gets the Inquisition at a lower start
print("inquisition start tier, tiefling:", Core.tier(reg, Core.newState(), "inquisition", "Tiefling"), "human:", Core.tier(reg, Core.newState(), "inquisition", "Human"))
-- The seam not mined (Astorre): both endings
for _, ending in ipairs({ "Leave it", "Dig" }) do
	st = Core.newState()
	talk("tolliver", { "look at it" })
	check(stage("seam_not_mined") == "survey", "seam quest started")
	object("astorre_seam")
	check(stage("seam_not_mined") == "smith", "seam surveyed")
	scene("astorre_deep_song")
	talk("gunnhild", { "seam past", "doors" })
	check(st.f.asked_about_doors and stage("seam_not_mined") == "library", "silence at the doors")
	talk("orrin", { "agreement give" })
	check(stage("seam_not_mined") == "choice", "terms heard")
	talk("tolliver", { ending })
	check(st.q.seam_not_mined.d and stage("seam_not_mined") == "after", "seam quest done (" .. ending .. ")")
end
-- The fog parts (Kairos): both branches of the courier choice reach the court and complete
for _, branch in ipairs({ "Nothing", "Your face" }) do
	st = Core.newState()
	st.q.eleventh_day = { s = "after", d = true }
	local ctx = Core.context(reg, st, RACE)
	check(require(ROOT:WaitForChild("LoreConditions")).eval(reg.objects.kairos_berth.when, ctx), "berth shown after the long road")
	object("kairos_berth", { "obol" })
	check(stage("fog_parts") == "fog", "paid the ferryman")
	scene("kairos_fog")
	talk("hesper", { "Tell me", "keep them" })
	check(stage("fog_parts") == "nightfall", "manners heard")
	talk("corvin", { "Not tonight" })
	check(st.f.second_life_postponed and stage("fog_parts") == "outsider", "contract postponed")
	talk("ysolde", { "carry it" })
	talk("nim", { branch })
	check(stage("fog_parts") == "dead_file", "courier choice " .. branch)
	if branch == "Nothing" then
		talk("soulful", { "How do" })
		talk("sorter", { "pages that go quiet" })
	else
		talk("sorter", { "Houndmaster's report" })
	end
	check(st.f.knows_dead_file and stage("fog_parts") == "court", "dead file found")
	talk("luprecal", { "dead files" })
	check(stage("fog_parts") == "after" and st.q.fog_parts.d, "fog parts complete (" .. branch .. ")")
end
-- feuds: faction PvP missions between sworn rivals
local Feuds = require(ROOT:WaitForChild("LoreFeuds"))
local a, b = Core.newState(), Core.newState()
check(#Feuds.offered(reg, a) == 0, "no feuds offered unsworn")
check(not Feuds.take(reg, a, "feud_broken_contracts", 100), "unsworn cannot take a feud")
Core.addRep(reg, a, "guild", 5000, "Human", {})
Core.addRep(reg, b, "mafia", 5000, "Human", {})
check(Core.swear(reg, a, "guild", "Human", 100, {}), "a swears to the Guild")
check(Feuds.take(reg, a, "feud_broken_contracts", 100), "a takes the Guild feud")
check(not Feuds.counts(reg, a, {}), "an unsworn victim never counts")
check(not Feuds.counts(reg, a, { guild = true }), "a fellow Guild sworn does not count")
check(Feuds.counts(reg, a, { mafia = true }), "a Mafia sworn counts")
local fo = {}
local goldBefore = 0
for i = 1, 3 do
	local done = Feuds.mark(reg, a, 200 + i, "Human", fo)
	check(done == (i == 3), "mark " .. i .. " done=" .. tostring(i == 3))
end
for _, o in ipairs(fo) do if o.kind == "gold" then goldBefore += o.amount end end
check(goldBefore == reg.config.Feud.Rewards.feud_auramvale.gold, "feud reward gold")
check(a.pm.id == nil and a.pm.c > 203, "cooldown after the feud")
check(not Feuds.take(reg, a, "feud_broken_contracts", 210), "cooldown refuses a new feud")
check(Feuds.take(reg, a, "feud_broken_contracts", 210 + reg.config.Feud.CooldownMinutes * 60), "feud again after cooldown")
Feuds.mark(reg, a, 9999, "Human", {})
local a2 = Core.normalize(reg, Core.pack(a))
check(a2.pm.id == "feud_broken_contracts" and a2.pm.n == 1, "feud survives the save round trip")
check(#Feuds.journal(reg, a2, 10000) >= 1, "journal lists the feud")
check(Feuds.drop(reg, a2, 10000), "drop a feud")
-- Barks: the server only hands out lines whose story conditions hold
do
	local function has(places, place, text)
		for _, b in ipairs(places[place]) do if string.find(b.text, text, 1, true) then return true end end
		return false
	end
	local fresh = Core.normalize(reg, nil)
	local before, key1 = Core.barks(reg, fresh, "Human")
	check(has(before, "hearthholm", "Warm your hands"), "plain bark sent")
	check(has(before, "hearthholm", "in the keep"), "bark before a stage sent")
	check(not has(before, "hearthholm", "You brought my boy out"), "later bark held back")
	check(not has(before, "sedgecombe", "She cried"), "quest-end bark held back")
	Core.setFlag(reg, fresh, "brewham_friend")
	local after, key2 = Core.barks(reg, fresh, "Human")
	check(key1 ~= key2 and has(after, "brewham", "Evening, neighbour"), "flag adds a bark and changes the key")
	for _, list in pairs(after) do for _, b in ipairs(list) do for k in pairs(b) do
		check(k == "text" or k == "time" or k == "weather", "bark payload carries only text, time, weather: " .. k)
	end end end
end
-- His true name goes unsaid inside Sangrata: no text a player reads there may use it
do
	local q = reg.quests.host_drinks_last
	local seen = {}
	for _, n in ipairs(q.npcs) do table.insert(seen, n.name) table.insert(seen, n.role) end
	for _, s in ipairs(q.stages) do table.insert(seen, s.title) table.insert(seen, s.objective) end
	for _, n in pairs(q.dialogue) do
		table.insert(seen, n.text)
		for _, v in ipairs(n.variants or {}) do table.insert(seen, v.text) end
		for _, r in ipairs(n.replies or {}) do table.insert(seen, r.text) end
	end
	for _, d in pairs(q.documents) do table.insert(seen, d.head) for _, b in ipairs(d.body) do table.insert(seen, b) end table.insert(seen, d.foot or "") end
	for _, b in ipairs(reg.barks.vessina) do table.insert(seen, b.text) end
	for _, t in ipairs(seen) do check(not string.find(t, "Sanguinius", 1, true), "true name shown in Vessina: " .. t) end
	check(reg.spawns.sanguinius.name == "The Patriarch of House Sangiovessa" and reg.spawns.champion.name == "Brannagh the Wall"
		and reg.spawns.cassio.name == "Cassio of Aglionero", "name tags")
end
-- The mindflayer hints at its lost host and never names her
do
	local q = reg.quests.quiet_village
	check(q.dialogue.flayer_long.replies[1].go == "flayer_before", "the hint can be asked for")
	for id, n in pairs(q.dialogue) do
		check(not string.find(n.text, "Amaria", 1, true) and not string.find(string.lower(n.text), "void", 1, true), "secret named in " .. id)
	end
end
-- While the map has no rooms the first quest is played outside, from the green to Joe, and sends nobody indoors
do
	local ROOMS = "hearthholm.crypt_door"
	reg.marked[ROOMS] = nil
	local Conditions = require(ROOT:WaitForChild("LoreConditions"))
	local indoors = { lords_desk = true, crypt_door = true, survivor_1 = true, survivor_2 = true, survivor_3 = true, lady = true }
	local s3 = Core.normalize(reg, nil)
	local function ctx() return Core.context(reg, s3, "Human") end
	local function at(want) check(s3.q.sealed_keep.s == want, "outside: " .. want .. ", got " .. tostring(s3.q.sealed_keep.s)) end
	local function apply(effects)
		local o = {}
		Core.applyEffects(reg, s3, effects or {}, "sealed_keep", "Human", o)
		Core.runRules(reg, s3, "Human", o)
	end
	local function look()
		local h = {}
		for _, id in ipairs(Core.hidden(reg, s3, "Human")) do h[id] = true end
		for id in pairs(indoors) do check(h[id], "outside: " .. id .. " must stay hidden at " .. s3.q.sealed_keep.s) end
		return h
	end
	local function useObject(id, pick)
		check(not look()[id], "outside: " .. id .. " can be used at " .. s3.q.sealed_keep.s)
		local o = reg.objects[id]
		if o.node then
			local node = reg.quests.sealed_keep.dialogue[o.node]
			apply(node.effects)
			if pick then apply(node.replies[pick].effects) end
		end
		apply(o.effects)
		if o.once then s3.f["used_" .. id] = true end
	end
	local function win(id, twin)
		check(Conditions.eval(reg.foes[id].when, ctx()), "outside: foe " .. id .. " comes")
		check(not twin or not Conditions.eval(reg.foes[twin].when, ctx()), "outside: foe " .. tostring(twin) .. " stays away")
		apply(reg.foes[id].onDefeat)
		if reg.foes[id].play then apply(reg.quests.sealed_keep.dialogue[reg.foes[id].play].effects) end
	end
	Core.setStage(reg, s3, "sealed_keep", "hold_green", true, {})
	win("green_fallen")
	apply(reg.quests.sealed_keep.dialogue.mansion_enter.effects); at("mansion")
	check(string.find(Core.view(reg, s3, "Human", "sealed_keep", "smith_crypt").text, "pyre", 1, true) ~= nil, "outside: the smith names the pyre")
	useObject("lord_bier", 1); at("crypt")
	win("lord_pyre", "lord_guardian"); at("household")
	check(look().survivor_1_out, "outside: nobody waits before the side door is open")
	useObject("side_door")
	for i = 1, 3 do useObject("survivor_" .. i .. "_out") end
	at("throne_room")
	check(look().lady_gate, "outside: Isolde comes only once the gate has opened")
	s3.f.scene_lady_comes_out = true
	check(not look().lady_gate, "outside: Isolde stands before the gate")
	apply({ { setFlag = "lady_fight" } })
	win("lady_isolde_gate", "lady_isolde")
	check(look().lady_gate, "outside: Isolde is gone after the fight")
	for _, stage in ipairs(reg.quests.sealed_keep.stages) do
		local title, objective = Core.stageText(reg, s3, "Human", stage)
		local said = string.lower(title .. " " .. objective)
		check(not string.find(said, "crypt", 1, true) and not string.find(said, "throne", 1, true), "outside: " .. stage.id .. " sends nobody indoors")
	end
	check(#Core.gates(reg, s3, "Human") <= 1, "outside: no other gate opens")
	reg.marked[ROOMS] = true
end
-- The crypt grate opens with the key and stays open for the later quest
do
	local st = Core.normalize(reg, nil)
	check(#Core.gates(reg, st, "Human") == 0, "grate shut for a new character")
	local away = Core.hidden(reg, st, "Human") -- the book: they are shut in the keep
	check(table.find(away, "hh_child_1") ~= nil and table.find(away, "hh_oldman") ~= nil, "children and elders not on the green yet")
	check(table.find(away, "HearthholmBedroll") == nil, "bedrolls lie on the green until the keep is open")
	check(table.find(away, "hh_farmhand") == nil, "the farmhand is there from the start")
	Core.setStage(reg, st, "sealed_keep", "mansion", true, {})
	check(#Core.gates(reg, st, "Human") == 0, "grate shut before it is unlocked")
	Core.setStage(reg, st, "sealed_keep", "crypt", true, {})
	check(Core.gates(reg, st, "Human")[1] == "hearthholm.crypt", "grate open once unlocked")
	Core.setStage(reg, st, "sealed_keep", "aftermath", true, {})
	check(Core.gates(reg, st, "Human")[1] == "hearthholm.crypt", "grate still open afterwards")
	check(table.find(Core.hidden(reg, st, "Human"), "hh_child_1") == nil, "children back on the green")
	check(table.find(Core.hidden(reg, st, "Human"), "HearthholmBedroll") ~= nil, "bedrolls gone once they are home")
end
print(fails == 0 and "CORE OK" or ("CORE FAILS: " .. fails))
