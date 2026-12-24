--!strict
-- Purpose: where the lore NPCs stand, what they wear, which barks they speak; townsfolk extras; quest objects.
-- Dependencies: none (pure data). Read by NpcService (server) and LoreClient (barks, visibility).
-- Public API: returns { places, spawns, extras, objects, peoples }.
--
-- Placement: each place names marker(s) under Workspace.ElysiumMap.Locations (tried in order, the first found
-- wins) and an offset in studs from it. A Part tagged NpcPost with attribute NpcId = <spawn id> overrides the data
-- (the map thread hand-places those). All offsets here are proposals until the posts exist.

export type Place = { anchors: { string }, offset: { number } }
export type Spawn = {
	id: string,             -- unique in the world; also the NpcPost NpcId
	npc: string?,           -- lore NPC id (defaults to id)
	quest: string?,         -- questline whose NPC entry and greeting this spawn uses (defaults to the first that lists it)
	place: string?,         -- key of places (defaults to the lore NPC's place)
	offset: { number }?,    -- added to the place's offset
	outfit: string,         -- NpcOutfits key
	creature: string?,      -- a creature body (CreatureVisuals) worn instead of the outfit, once the place has it
	creatureGreeting: string?, -- the greeting node when it wears its creature body (a scene the stand-in would not show)
	race: string?,          -- RaceData id, when the lore people is not a playable people
	look: { [string]: any }?, -- RaceBodies look fields (skin, body, hideHair, beard, wears: FaceItems ids; size: { height, width, depth, head } against their people's, for a child or a stout cook); NpcOutfits.people wins for named people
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
	-- where daily life begins once the map marks it (LifeData): never guessed
	["brewham.market"] = at({}, 0, 0),
	["vessina.vineyard"] = at({}, 0, 0),
	["vessina.street"] = at({}, 0, 0),
	["sirens_end.quay"] = at({}, 0, 0),
	["fishing_bay.beach"] = at({}, 0, 0),
	["auramvale.coin_road"] = at({}, 0, 0),
	["timber_river.camp"] = at({}, 0, 0),
	["golden_road.wood_six"] = at({}, 0, 0),
	["brewham.war_wood"] = at({}, 0, 0),
	["golden_road.fields"] = at({}, 0, 0),
	["golden_road.working_wood"] = at({}, 0, 0),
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
	["astorre.square"] = at({}, 0, 0), -- only the map's own marker counts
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
	{ id = "joe", outfit = "tavern", barks = "hearthholm", faction = "hearthholm", look = { skin = 3, beard = "Walrus" } },
	{ id = "shrinekeeper", outfit = "shrine", barks = "hearthholm", faction = "hearthholm", look = { body = "Female", skin = 2 } },
	{ id = "smith", outfit = "brannock", barks = "hearthholm", faction = "hearthholm", look = { beard = "Smith", wears = { "ForgeGoggles" } } },
	-- post = false: she is met in the throne room, never at an NpcPost by the keep's gate
	{ id = "lady", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep.throne", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, notFlag = "lady_defeated", marked = "hearthholm.crypt_door" } },
	{ id = "lady_gate", npc = "lady", quest = "sealed_keep", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep_gate", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, flag = "scene_lady_comes_out", notFlag = "lady_defeated", notMarked = "hearthholm.crypt_door" } },
	-- Brother Ancel walks the road and turns up in Brewham later
	{ id = "ancel", quest = "road_remembers", outfit = "waystation", faction = "viaticum", look = { wears = { "RoadCoin" } } },
	{ id = "ancel_brewham", npc = "ancel", quest = "second_pour", place = "brewham.barley_mow", offset = { 4, 0, 3 },
		outfit = "waystation", faction = "viaticum", look = { wears = { "RoadCoin" } } },
	-- The road (The road remembers) --------------------------------------------------------------------------------
	{ id = "aldith", outfit = "innkeeper", barks = "gilded_path", faction = "viaticum", look = { body = "Female" } },
	{ id = "crew_lead", outfit = "paver", barks = "gilded_path", faction = "viaticum", look = { wears = { "RoadCoin" } } },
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
	{ id = "harl", outfit = "highwayman", look = { beard = "Stubble" }, onlyWhen = { stageIs = { quest = "road_remembers", stage = "worn_stretch" }, notFlag = "harl_fight" } },
	{ id = "tobin", outfit = "waystation", faction = "viaticum",
		onlyWhen = { stageAtLeast = { quest = "road_remembers", stage = "off_road" } } },
	-- Brewham (The second pour) -------------------------------------------------------------------------------------
	{ id = "rosamund", outfit = "innkeeper", barks = "brewham", faction = "brewham", look = { body = "Female", wears = { "HopSprig" } } },
	{ id = "wat", outfit = "brewer", barks = "brewham", faction = "brewham", look = { beard = "Chops", wears = { "HopSprig" } } },
	{ id = "corrado", outfit = "montefalcor", faction = "h_montefalcor", look = { beard = "Court" } },
	-- Auramvale (Thirty names) -----------------------------------------------------------------------------------------
	{ id = "mistress", outfit = "guild", look = { body = "Female" }, barks = "auramvale", faction = "guild" },
	{ id = "bettine", outfit = "villager", barks = "auramvale", faction = "mafia", look = { body = "Female", skin = 2 } },
	{ id = "lucan", outfit = "wharf", barks = "auramvale", faction = "mafia" },
	{ id = "ottilie", outfit = "innkeeper", look = { body = "Female" }, barks = "auramvale", faction = "mafia" },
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
	{ id = "saule", outfit = "quilted", faction = "inquisition" },
	{ id = "sanguinius", outfit = "sangiovessa", faction = "h_sangiovessa" },
	-- Lumengard and the Wall (The eleventh day) ------------------------------------------------------------------------------
	{ id = "holt", outfit = "inquisition_agent", barks = "lumengard", faction = "inquisition" },
	{ id = "holt_hearthholm", npc = "holt", quest = "eleventh_day", place = "hearthholm.keep_gate", offset = { 7, 0, 5 },
		outfit = "inquisition_agent", faction = "inquisition",
		onlyWhen = { stageAtLeast = { quest = "eleventh_day", stage = "convoy" } } },
	{ id = "venn", outfit = "wall_paladin", barks = "lumengard", faction = "paladins", look = { beard = "Boxed" } },
	{ id = "pell", outfit = "flame_priest", barks = "lumengard", faction = "asthopholean" },
	{ id = "corwen", place = "lumengard.convoy", offset = { 5, 0, 0 }, outfit = "road_blade",
		onlyWhen = { notFlag = "met_thirteenth" } },
	{ id = "cleric", outfit = "asthopholean", faction = "asthopholean" },
	-- Astorre City (The seam not mined) ---------------------------------------------------------------------------------
	{ id = "tolliver", outfit = "quilted", barks = "astorre", faction = "astorre", look = { beard = "Full" } },
	{ id = "gunnhild", outfit = "wayfarer", barks = "astorre", faction = "astorre", look = { body = "Female", wears = { "ForgeGoggles" } } },
	{ id = "orrin", outfit = "scholar", faction = "astorre", look = { beard = "OnePlait", beardDye = 11, hairDye = 11 } },
	{ id = "haggler", outfit = "aesir_trader", barks = "astorre", look = { wears = { "TrophyTooth" } } },
	-- The City of Kairos (The fog parts) ---------------------------------------------------------------------------------
	{ id = "hesper", outfit = "kairos_clerk", barks = "kairos", faction = "spire" },
	{ id = "corvin", outfit = "kairos_notary", barks = "kairos", faction = "spire" },
	{ id = "ysolde", outfit = "road_blade", barks = "kairos", faction = "spire" },
	{ id = "nim", outfit = "innkeeper", faction = "rebellion", onlyWhen = { stageAtLeast = { quest = "fog_parts", stage = "courier" } } },
	{ id = "soulful", outfit = "quilted", faction = "rebellion", onlyWhen = { flag = "warned_courier" } },
	{ id = "sorter", outfit = "thinking_machine", look = { hideHair = true } },
	{ id = "luprecal", outfit = "kairos_lich", faction = "spire" },
}

-- Townsfolk: no talk, only walk-past barks. Plain underarmour (owner's rule) and a few in armour where it suits.
-- needs = the marker of a town with a day plan (LifeData). While daily life is switched off they stand at rest = "town/spot" of
-- LifeMaps; those without one do not come at all, or they would all stand on the marker.
-- city = the walkable copy of a city they live in (a child of Workspace.LiveCities): they are there only while the copy is.
export type Extra = { id: string, name: string, role: string, place: string, onlyWhen: any?, offset: { number }, outfit: string,
	race: string?, look: { [string]: any }?, barks: string?, face: number?, needs: string?, rest: string?, act: string?, hush: boolean?, city: string? }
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
		look = { size = { 0.7, 0.74, 0.76, 0.9 }, face = "Bright", skin = 4, brow = 1, hair = "Tousled", hairDye = 3 } },
	{ id = "hh_child_2", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { size = { 0.64, 0.7, 0.72, 0.88 }, face = "Bright", skin = 1, brow = 3, hair = "TwinBraids", hairDye = 8 } },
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
		look = { iris = Color3.fromHex("e0a63c"), face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 3 } },
	{ id = "tr_paladin_out", name = "Paladin of the Wall", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "HighElf", barks = "gilded_path",
		look = { face = "Stern", skin = 2, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "tr_paladin_home", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 2, hair = "Crew", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "tr_cleric", name = "Cleric", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "asthopholean", barks = "gilded_path",
		look = { face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2 } },
	-- Brewham, Vessina and Siren's End at work: LifeData gives them their day, so each waits for its town's marker
	{ id = "br_hopper_1", name = "Hop picker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", race = "WoodElf", barks = "brewham",
		look = { iris = Color3.fromHex("c4b23a"), body = "Female", face = "Gentle", skin = 1, brow = 1, hair = "SideBraid", hairDye = 8 } },
	{ id = "br_hopper_2", name = "Hop picker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "labourer", race = "Tiefling", barks = "brewham",
		look = { face = "Steady", skin = 2, brow = 2, hair = "Tousled", hairDye = 2 } },
	{ id = "br_cooper", name = "Cooper", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "brewham",
		look = { face = "Stern", skin = 2, brow = 2, hair = "Balding", hairDye = 6, beard = "Chops", beardDye = 6 } },
	{ id = "br_market", name = "Market woman", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "brewham",
		look = { body = "Female", face = "Proud", skin = 3, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "br_buyer", name = "Householder", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", barks = "brewham",
		look = { body = "Female", face = "Sly", skin = 5, brow = 2, hair = "CrownBraid", hairDye = 2 } },
	{ id = "br_child_1", name = "Child", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "child", barks = "brewham",
		look = { size = { 0.7, 0.74, 0.76, 0.9 }, face = "Bright", skin = 2, brow = 1, hair = "Tousled", hairDye = 6 } },
	{ id = "br_child_2", name = "Child", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "child", barks = "brewham",
		look = { size = { 0.64, 0.7, 0.72, 0.88 }, face = "Bright", skin = 5, brow = 1, hair = "TwinBraids", hairDye = 2 } },
	{ id = "ve_picker_1", name = "Vine worker", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", barks = "vessina",
		look = { body = "Female", face = "Bright", skin = 4, brow = 1, hair = "Pixie", hairDye = 2 } },
	{ id = "ve_picker_2", name = "Vine worker", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "vessina",
		look = { face = "Gentle", skin = 1, brow = 2, hair = "Crew", hairDye = 2 } },
	{ id = "ve_cooper", name = "Cooper", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", barks = "vessina",
		look = { face = "Steady", skin = 3, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "ve_yard_guard", name = "Yard guard", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "hired_blade", barks = "vessina",
		look = { face = "Stern", skin = 6, brow = 2, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "ve_seller", name = "Street seller", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "vessina",
		look = { body = "Female", face = "Sly", skin = 2, brow = 3, hair = "LowBun", hairDye = 5 } },
	{ id = "ve_dusk_1", name = "Gentleman", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "noble", race = "Vampire", barks = "vessina",
		look = { face = "Proud", skin = 1, brow = 2, hair = "LowTied", hairDye = 2 } },
	{ id = "ve_dusk_2", name = "Lady", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "noble", race = "Vampire", barks = "vessina",
		look = { body = "Female", face = "Proud", skin = 2, brow = 1, hair = "CrownBraid", hairDye = 2 } },
	{ id = "se_hauler", name = "Dockhand", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/crane", offset = { 0, 0, 0 }, outfit = "wharf", race = "Aesir", barks = "sirens_end",
		look = { face = "Steady", skin = 1, brow = 2, hair = "LowTied", hairDye = 8, beard = "Full", beardDye = 8 } },
	{ id = "se_fishwife", name = "Fish seller", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_keeper", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { body = "Female", face = "Bright", skin = 6, brow = 1, hair = "SlickBack", hairDye = 2 } },
	{ id = "se_mender", name = "Net mender", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_front", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { face = "Weary", skin = 3, brow = 5, hair = "Balding", hairDye = 12, beard = "Full", beardDye = 12 } },
	{ id = "se_shipwright", name = "Shipwright", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/slip_door", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "sirens_end",
		look = { face = "Keen", skin = 1, brow = 2, hair = "SlickBack", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "se_caller", name = "Old sailor", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/pier_end", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "sirens_end",
		look = { body = "Female", face = "Stern", skin = 4, brow = 5, hair = "LowBun", hairDye = 12 } },
	{ id = "se_child_1", name = "Child", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/play_1", offset = { 0, 0, 0 }, outfit = "child", barks = "sirens_end",
		look = { size = { 0.7, 0.74, 0.76, 0.9 }, face = "Bright", skin = 6, brow = 1, hair = "Crew", hairDye = 2 } },
	{ id = "se_child_2", name = "Child", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/play_2", offset = { 0, 0, 0 }, outfit = "child", barks = "sirens_end",
		look = { size = { 0.64, 0.7, 0.72, 0.88 }, face = "Bright", skin = 3, brow = 1, hair = "TwinBraids", hairDye = 8 } },
	{ id = "se_bearer_1", name = "Fish carrier", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_unload", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { face = "Weary", skin = 6, brow = 5, hair = "Crew", hairDye = 12, beard = "Boxed", beardDye = 12 } },
	{ id = "se_bearer_2", name = "Fish carrier", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { body = "Female", face = "Steady", skin = 5, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "se_docker_1", name = "Docker", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/barrel_stack_1", offset = { 0, 0, 0 }, outfit = "labourer", barks = "sirens_end",
		look = { face = "Steady", skin = 4, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "se_docker_2", name = "Docker", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/barrel_stack_2", offset = { 0, 0, 0 }, outfit = "labourer", race = "Vanir", barks = "sirens_end",
		look = { face = "Keen", skin = 2, brow = 2, hair = "LowTied", hairDye = 5 } },
	-- The fishing bay below the golden road: one family, an orange net float on a neck cord is their mark. Nobody of a quest.
	{ id = "bay_woman", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/rack_1", offset = { 0, 0, 0 }, outfit = "wayfarer", barks = "fishing_bay",
		look = { body = "Female", face = "Keen", skin = 6, brow = 1, hair = "CornrowTails", hairDye = 2 } },
	{ id = "bay_fisher", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/boat_2_side", offset = { 0, 0, 0 }, outfit = "wharf", barks = "fishing_bay",
		look = { face = "Steady", skin = 5, brow = 1, hair = "ShortLocs", hairDye = 2, beard = "Full", beardDye = 2 } },
	{ id = "bay_youth", name = "Fisher's child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/shore_look", offset = { 0, 0, 0 }, outfit = "villager", barks = "fishing_bay",
		look = { size = { 0.92, 0.92, 0.92, 0.96 }, face = "Hooded", skin = 5, brow = 2, hair = "CurlyCrop", hairDye = 3 } },
	{ id = "bay_orc", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/boat_tarring", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "fishing_bay",
		look = { face = "Gentle", hair = "NapeTail", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "bay_mender", name = "Net mender", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/net_mender", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "fishing_bay",
		look = { body = "Female", face = "Gentle", skin = 2, brow = 4, hair = "SingleBraid", hairDye = 6 } },
	{ id = "bay_elder", name = "Elder", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/door_3", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "fishing_bay",
		look = { body = "Female", face = "Weary", skin = 6, brow = 5, hair = "BeadedElder", hairDye = 12 } },
	{ id = "bay_child_1", name = "Child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/crab_1", offset = { 0, 0, 0 }, outfit = "child", barks = "fishing_bay",
		look = { size = { 0.66, 0.72, 0.74, 0.88 }, face = "Bright", skin = 5, brow = 4, hair = "AfroPuffs", hairDye = 6 } },
	{ id = "bay_child_2", name = "Child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/crab_2", offset = { 0, 0, 0 }, outfit = "child", race = "Orc", barks = "fishing_bay",
		look = { size = { 0.62, 0.74, 0.76, 0.88 }, face = "Bright", hair = "Tousled", hairDye = 2 } },
	-- The logging crew on the river west of Astorre: the pine in a ring burnt into every log is also on their neck cords. Nobody of a quest.
	{ id = "ti_sawyer_1", name = "Sawyer", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/saw_1", offset = { 0, 0, 0 }, outfit = "brannock", race = "Aesir", barks = "timber_river",
		look = { face = "Steady", skin = 2, brow = 2, hair = "LowTied", hairDye = 5, beard = "Full", beardDye = 5 } },
	{ id = "ti_sawyer_2", name = "Sawyer", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/saw_2", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "timber_river",
		look = { size = { 1, 1.1, 1.1, 1 }, body = "Female", face = "Keen", skin = 6, brow = 1, hair = "CurlyTail", hairDye = 2 } },
	{ id = "ti_barker", name = "Barker", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/peel", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "timber_river",
		look = { face = "Weary", brow = 4, hair = "LowTied", hairDye = 8, beard = "Wild", beardDye = 8 } },
	{ id = "ti_roller", name = "Log roller", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/roll_from", offset = { 0, 0, 0 }, outfit = "villager_c", race = "Orc", barks = "timber_river",
		look = { body = "Female", face = "Keen", hair = "SweptUndercut", hairDye = 2 } },
	{ id = "ti_raftsman", name = "Raftsman", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/landing", offset = { 0, 0, 0 }, outfit = "wharf", race = "WoodElf", barks = "timber_river",
		look = { iris = Color3.fromHex("d8a83a"), face = "Bright", hair = "NapeTail", hairDye = 6 } },
	{ id = "ti_cook", name = "Camp cook", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/cook_fire", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "timber_river",
		look = { size = { 1, 1.16, 1.24, 1.02 }, face = "Gentle", skin = 4, brow = 2, hair = "Balding", hairDye = 12, beard = "Walrus", beardDye = 12 } },
	{ id = "ti_forewoman", name = "Forewoman", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/mark", offset = { 0, 0, 0 }, outfit = "villager", barks = "timber_river",
		look = { body = "Female", face = "Weary", skin = 4, brow = 5, hair = "SingleBraid", hairDye = 12 } },
	-- Woods and fields along the golden road. Nobody of a quest. Each group comes only where the map has marked its place; their work: LifeData.standing.
	{ id = "wo_warner", name = "Old woman", role = "The golden road", place = "golden_road.wood_six", needs = "golden_road.wood_six", rest = "wood_six/old_woman", offset = { 0, 0, 0 }, outfit = "shrine", barks = "wood_six",
		look = { size = { 0.92, 1, 1.02, 1 }, body = "Female", face = "Weary", skin = 2, brow = 5, hair = "SingleBraid", hairDye = 12 } },
	-- the wood north of the wine river where the old war ended: her way there and back is a day plan (LifeData)
	{ id = "ow_flowers", name = "Woman with flowers", role = "Brewham", place = "brewham.war_wood", needs = "brewham.war_wood", rest = "war_wood/road_end", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "war_wood",
		look = { size = { 0.98, 1, 1, 1 }, body = "Female", face = "Gentle", brows = "Steady", calm = "Steady", eye = 4, extras = { { id = "Freckles", color = 1 } }, skin = 2, brow = 3, hair = "CrownBraid", hairDye = 5 } },
	{ id = "fi_shepherd", name = "Shepherd", role = "The fields", place = "golden_road.fields", needs = "golden_road.fields", rest = "fields/shepherd", offset = { 0, 0, 0 }, outfit = "villager", barks = "fields",
		look = { face = "Steady", skin = 3, brow = 1, beard = "Full", beardDye = 3 } },
	{ id = "fi_binder", name = "Sheaf binder", role = "The fields", place = "golden_road.fields", needs = "golden_road.fields", rest = "fields/harvest_binder", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "fields",
		look = { size = { 1, 1.03, 1.03, 1 }, body = "Female", face = "Bright", extras = { { id = "Freckles", color = 3 } }, tone = Color3.fromHex("d08e66"), skin = 3, brow = 3, hair = "SingleBraid", hairDye = 6 } },
	{ id = "fi_loader", name = "Sheaf loader", role = "The fields", place = "golden_road.fields", needs = "golden_road.fields", rest = "fields/harvest_loader", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "fields",
		look = { size = { 1.07, 1.12, 1.1, 1.02 }, face = "Gentle", skin = 5, brow = 2, hair = "Cornrows", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "ww_stacker", name = "Charcoal burner", role = "The working wood", place = "golden_road.working_wood", needs = "golden_road.working_wood", rest = "working_wood/burner_stack", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "working_wood",
		look = { face = "Steady", skin = 2, hair = "LowTied", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "ww_watcher", name = "Charcoal burner", role = "The working wood", place = "golden_road.working_wood", needs = "golden_road.working_wood", rest = "working_wood/burner_watch", offset = { 0, 0, 0 }, outfit = "villager", race = "Tiefling", barks = "working_wood",
		look = { body = "Female", face = "Keen", hair = "SlickBack", hairDye = 2 } },
	{ id = "ww_raker", name = "Charcoal burner", role = "The working wood", place = "golden_road.working_wood", needs = "golden_road.working_wood", rest = "working_wood/burner_rake", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "working_wood",
		look = { face = "Stern", skin = 2, hair = "Crew", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "ww_beekeeper", name = "Beekeeper", role = "The working wood", place = "golden_road.working_wood", needs = "golden_road.working_wood", rest = "working_wood/beekeeper", offset = { 0, 0, 0 }, outfit = "innkeeper", race = "WoodElf", barks = "working_wood",
		look = { iris = Color3.fromHex("e08a2a"), body = "Female", face = "Bright", hair = "SingleBraid", hairDye = 5 } },
	{ id = "br_drinker", name = "Drinker", role = "Brewham", place = "brewham.barley_mow", offset = { -5, 0, 2 }, outfit = "villager_b", barks = "brewham" },
	{ id = "br_maltster", name = "Maltster", role = "Brewham", place = "brewham.fenner_maltings", offset = { 5, 0, 3 }, outfit = "labourer", barks = "brewham", look = { wears = { "HopSprig" } } },
	{ id = "au_porter", name = "Porter", role = "Auramvale", place = "auramvale.river_wharves", offset = { -6, 0, 2 }, outfit = "wharf", race = "Orc", barks = "auramvale", look = { beard = "Horseshoe" } },
	{ id = "au_clerk", name = "Guild clerk", role = "Auramvale", place = "auramvale.guildhall", offset = { 6, 0, 2 }, outfit = "guild", race = "Tiefling", barks = "auramvale", look = { wears = { "RoseGlasses" } } },
	-- The coin road, in the walkable city: whoever trades there wears the Guild's band. Nobody of a quest.
	{ id = "au_bookmaker", name = "Bookmaker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_bets", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", race = "Dwarf", barks = "auramvale",
		look = { face = "Sly", skin = 1, brow = 5, hair = "LowTied", hairDye = 6, beard = "Handlebar", beardDye = 6 } },
	{ id = "au_baker", name = "Baker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_baker", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "auramvale",
		look = { size = { 1, 1.1, 1.1, 1 }, body = "Female", face = "Bright", skin = 5, brow = 1, hair = "LowBun", hairDye = 2 } },
	{ id = "au_mapmaker", name = "Mapmaker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_mapmaker", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "scholar", race = "HighElf", barks = "auramvale",
		look = { face = "Gentle", skin = 6, brow = 2, hair = "LowTied", hairDye = 10, wears = { "Loupe" } } },
	{ id = "au_sweeper", name = "Sweeper", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/sweep", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "auramvale",
		look = { face = "Gentle", skin = 1, hair = "NapeTail", hairDye = 10 } },
	{ id = "au_cask_1", name = "Carrier", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_jars_south", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "brannock", barks = "auramvale",
		look = { size = { 1, 1.12, 1.1, 1 }, body = "Female", face = "Steady", skin = 2, brow = 5, hair = "SingleBraid", hairDye = 6 } },
	{ id = "au_cask_2", name = "Carrier", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_copper_south", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "brannock", barks = "auramvale",
		look = { size = { 1, 1.08, 1.08, 1 }, face = "Keen", skin = 6, brow = 1, hair = "ShortLocs", hairDye = 2, beard = "Circle", beardDye = 2 } },
	{ id = "au_trader", name = "Trader", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/bazaar_back", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "villager_c", race = "WoodElf", barks = "auramvale",
		look = { iris = Color3.fromHex("c9742e"), face = "Hooded", skin = 5, hair = "Pixie", hairDye = 11 } },
	{ id = "au_watch_1", name = "City watch", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/road_west", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", barks = "auramvale",
		look = { body = "Female", face = "Steady", skin = 2, brow = 4, hair = "SingleBraid", hairDye = 8 } },
	{ id = "au_watch_2", name = "City watch", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/fountain", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", barks = "auramvale",
		look = { size = { 1, 1.14, 1.14, 1.02 }, face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "au_watch", name = "Guild watch", role = "Auramvale", place = "auramvale.guildhall", offset = { -6, 0, 5 }, outfit = "hired_blade", barks = "auramvale" },
	-- Sedgecombe: they stand together and talk, fall silent while a player is near, and carry on afterwards. No lines of their own.
	{ id = "sc_villager", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 6, 0, 2 }, face = -117, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 2, brow = 4, hair = "LowBun", hairDye = 9 } },
	{ id = "sc_villager_2", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 10, 0, 2 }, face = 117, outfit = "villager_b", act = "talk", hush = true,
		look = { face = "Gentle", skin = 5, brow = 4, hair = "Pixie", hairDye = 3 } },
	{ id = "sc_villager_3", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 8, 0, 5.5 }, face = 0, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 3, brow = 4, hair = "Crew", hairDye = 6, beard = "Full", beardDye = 6 } },
	-- The south square of Astorre, in the walkable city: two crowns and one market. Nobody of a quest; nobody hints at what lies below.
	{ id = "as_weigher", name = "Weigher", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/scales_weigher", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "astorre",
		look = { body = "Female", face = "Keen", skin = 5, brow = 5, hair = "Chignon", hairDye = 12 } },
	{ id = "as_fitter", name = "Armour fitter", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/fitter", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "astorre",
		look = { body = "Female", face = "Bright", skin = 2, brow = 4, hair = "BubbleTail", hairDye = 6 } },
	{ id = "as_aesir", name = "Customer", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/aesir_fit", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "aesir_trader", race = "Aesir", barks = "astorre",
		look = { face = "Steady", skin = 1, brow = 3, hair = "SingleBraid", hairDye = 9, beard = "Full", beardDye = 9 } },
	{ id = "as_liftman", name = "Lift ticket seller", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/lift_desk", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager", barks = "astorre",
		look = { size = { 1, 0.94, 0.94, 0.99 }, face = "Gentle", skin = 2, brow = 1, hair = "SidePart", hairDye = 3, beard = "Walrus", beardDye = 3 } },
	{ id = "as_washer", name = "Street washer", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/wash_1", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "innkeeper", race = "Tiefling", barks = "astorre",
		look = { body = "Female", face = "Sly", skin = 1, brow = 1, hair = "Topknot", hairDye = 2 } },
	{ id = "as_bellringer", name = "Bell-ringer", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/bell_porch", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "waystation", barks = "astorre",
		look = { size = { 1, 1.1, 1.12, 1.02 }, face = "Gentle", skin = 6, brow = 5, hair = "Buzz", hairDye = 11, beard = "Full", beardDye = 11 } },
	{ id = "as_clothseller", name = "Cloth seller", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/keeper_cloth", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "innkeeper", race = "HighElf", barks = "astorre",
		look = { body = "Female", face = "Proud", skin = 6, brow = 1, hair = "SingleBraid", hairDye = 12 } },
	{ id = "as_buyer", name = "Customer", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/stall_bread", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager", barks = "astorre",
		look = { body = "Female", face = "Bright", skin = 3, brow = 2, hair = "LowTied", hairDye = 4 } },
	{ id = "as_warden", name = "Warden of the square", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/warden_post", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "astorre",
		look = { face = "Stern", skin = 3, brow = 5, hair = "LowTied", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "as_market", name = "Market woman", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/keeper_fruit", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "astorre",
		look = { face = "Proud", skin = 3, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "as_terrace", name = "Householder", role = "Astorre, the terraces", place = "astorre.square", needs = "astorre.square", rest = "astorre/stall_fruit", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "astorre",
		look = { face = "Stern", skin = 2, brow = 3, hair = "SlickBack", hairDye = 2, beard = "OnePlait", beardDye = 2 } },
	{ id = "as_student", name = "Student", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/tree_seat_1", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "scholar", race = "Tiefling", barks = "astorre",
		look = { face = "Keen", skin = 1, brow = 1, hair = "Tousled", hairDye = 2 } },
	{ id = "as_baker", name = "Baker", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/keeper_bread", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "astorre",
		look = { body = "Female", face = "Gentle", skin = 5, brow = 3, hair = "LowBun", hairDye = 2 } },
	{ id = "as_porter", name = "Porter", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/carry_to", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "astorre",
		look = { face = "Steady", skin = 2, brow = 4, hair = "Crew", hairDye = 2 } },
	{ id = "as_apprentice", name = "Apprentice", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/aesir", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager", barks = "astorre",
		look = { size = { 0.95, 0.94, 0.94, 0.99 }, face = "Bright", skin = 6, brow = 2, hair = "Tousled", hairDye = 3 } },
	{ id = "as_neighbour", name = "Householder", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/stall_cheese", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "astorre",
		look = { face = "Weary", skin = 3, brow = 5, hair = "SidePart", hairDye = 11, beard = "Chops", beardDye = 11 } },
	{ id = "ve_guard", name = "House guard", role = "Vessina Sangrata", place = "vessina.wine_gate", offset = { 6, 0, 0 }, outfit = "vessina_guard", race = "Vampire", barks = "vessina" },
	{ id = "ve_servant", name = "Servant", role = "Vessina Sangrata", place = "vessina.wine_gate", offset = { -6, 0, 2 }, outfit = "vessina_servant", barks = "vessina", look = { wears = { "DuskVeil" } } },
	{ id = "lu_guard", name = "Paladin of the Wall", role = "Lumengard", place = "lumengard.gate", offset = { 6, 0, 0 }, outfit = "wall_guard", barks = "lumengard", look = { wears = { "WallGuard" } } },
	{ id = "lu_guard_2", name = "Paladin of the Wall", role = "Lumengard", place = "lumengard.gate", offset = { -6, 0, 0 }, outfit = "wall_guard", race = "Aesir", barks = "lumengard", look = { beard = "Forked" } },
	{ id = "lu_cleric", name = "Cleric", role = "Lumengard", place = "lumengard.first_flame", offset = { 6, 0, 3 }, outfit = "asthopholean", barks = "lumengard" },
}

-- Quest objects: an invisible anchor with a prompt (the map draws the thing itself), or a rig (people to lead out).
--   node: a dialogue node in quest; doc: a document in quest, opened directly; effects: applied on use;
--   toast: an interface line shown on use; when: Condition to show it to a player; once: hidden after use.
export type Object = { id: string, name: string, prompt: string, quest: string, place: string, offset: { number }?,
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
		rig = { outfit = "child", look = { size = { 0.7, 0.74, 0.76, 0.9 } } }, effects = { { setFlag = "household_2" } }, once = true,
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
		rig = { outfit = "child", look = { size = { 0.7, 0.74, 0.76, 0.9 } } }, effects = { { setFlag = "household_2" } }, once = true,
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
	-- the lord's pyre burns from the moment this player has lit it until the village has its people back
	{ id = "HearthholmPyreFire", goneWhen = { any = { { stageBefore = { quest = "sealed_keep", stage = "household" } }, FREED } } },
}

return { places = places, spawns = spawns, extras = extras, scenery = scenery, objects = objects, peoples = peoples }
