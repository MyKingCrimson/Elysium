--!strict
-- Purpose: every faction a player can hold standing with: names, blocs, tier names, starting standing, relations.
-- Dependencies: none (pure data). Read by a future ReputationService on the server; numbers (tier thresholds,
-- ripple strength, decay) live in that service's config, never here.
-- Public API: returns { blocs: {Bloc}, factions: {Faction}, tiers: {[string]: {string}}, relations: {Relation} }.
-- Source: Elysium, The First Sourcebook, Books IX (The Cities) and X (Orders and Bargains) unless noted.

export type Canon = "book" | "derived" | "new"

export type Faction = {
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
export type Relation = { a: string, b: string, kind: "ally" | "rival" | "enemy" | "owes" }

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
