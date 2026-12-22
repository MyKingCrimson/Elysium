--!strict
-- Purpose: what every kind of NPC wears, as equipment tables of real EquipmentData item ids (slot -> item id).
-- Dependencies: none (pure data). NpcService dresses rigs with ArmorVisuals.apply, exactly like players, so the
-- drawn underarmour (BodyCloth), the armour meshes (ItemModels) and the cloth drapes (ClothWear) all apply.
-- Public API: returns { outfits = { [outfitId] = { [slotId] = itemId } }, notes = { [outfitId] = string },
--   gear = { [spawn or foe id] = { { model = ItemModels name, part = rig part } } } }.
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
	mindflayer = "Stand-in: the mindflayer has no creature model yet. It stands on a human body under a shroud until "
		.. "the models thread builds one (it should not be a human shape).",
	thinking_machine = "Stand-in: a Thinking Machine is grafted flesh built for one task. It stands on a grey human body "
		.. "until the models thread builds a construct.",
	lord_varrow = "Warden set: a lord handy with a sword, buried in his best, unburned (IX Hearthholm).",
}

-- What one named person alone wears over their outfit, so they are known from afar: ItemModels meshes sized to a body
-- part (roblox/models/items/npc_gear.py). Looks only; players cannot get them. A mesh the place lacks is skipped.
local gear: { [string]: { { model: string, part: string } } } = {
	joe = { { model = "NpcJoe", part = "LowerTorso" } }, -- apron, tankard
	shrinekeeper = { { model = "NpcWenna", part = "UpperTorso" } }, -- shawl, prayer tablets
	smith = { { model = "NpcHaldor", part = "UpperTorso" }, { model = "NpcHaldorPad", part = "RightUpperArm" } }, -- apron, tongs, arm guard
	lady = { { model = "NpcIsolde", part = "UpperTorso" } }, -- fan collar, keys
	lady_isolde = { { model = "NpcIsolde", part = "UpperTorso" } }, -- the same person as a foe
}

return { outfits = outfits, notes = notes, gear = gear }
