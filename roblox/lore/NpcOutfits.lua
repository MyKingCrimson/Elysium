--!strict
-- Purpose: what every kind of NPC wears, as equipment tables of real EquipmentData item ids (slot -> item id).
-- Dependencies: none (pure data). NpcService dresses rigs with ArmorVisuals.apply, exactly like players, so the
-- drawn underarmour (BodyCloth), the armour meshes (ItemModels) and the cloth drapes (ClothWear) all apply.
-- Public API: returns { outfits = { [outfitId] = { [slotId] = itemId } }, notes = { [outfitId] = string },
--   gear = { [spawn or foe id] = { { model = ItemModels name, part = rig part, skirt? } } },
--   drawn = { [extra id] = { shirt, shirtDye?, legs, legsDye? } }, people = { [spawn or foe id] = { face, shirt?, parts? } },
--   plain = { outfits = { [outfitId] = true }, legs = { { legs, legsDye? } } } }.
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
	-- people whose own pieces (gear, below) bring the belt, the gloves or the cloak
	brannock = { Underarmor = "LeatherJack", Pants = "LeatherBreeches" },
	tavern = { Underarmor = "WoolTunic", Pants = "PaddedHose" },
	innkeeper = { Underarmor = "LinenShirt", Pants = "PaddedHose" },
	brewer = { Underarmor = "WoolTunic", Pants = "LeatherBreeches" },
	highwayman = { Underarmor = "LeatherJack", Pants = "LeatherBreeches" },
	paver = { Underarmor = "Gambeson", Pants = "LeatherBreeches" },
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
	wayfarer = { Underarmor = "LinenShirt", Pants = "LeatherBreeches" },
	aesir_trader = { Underarmor = "AesirWeave", Pants = "LeatherBreeches" },
	road_blade = { Underarmor = "MailShirt", Pants = "LeatherBreeches" },
	quilted = { Underarmor = "Gambeson", Pants = "PaddedHose" },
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
	kairos_clerk = { Underarmor = "LinenShirt", Pants = "PaddedHose" },
	kairos_notary = { Underarmor = "LinenShirt", Pants = "VessinaHose" },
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

-- What one named person alone wears over their outfit, so they are known from afar: ItemModels meshes sized to a body
-- part (roblox/models/items/npc_gear.py, npc_road.py, npc_brewham.py, npc_auramvale.py). Looks only; players cannot get them. A mesh the place lacks is skipped.
type Piece = { model: string, part: string, skirt: boolean?, apron: boolean?, cuts: { string }?, tint: Color3? }
-- skirt: long cloth, see Locomotion.skirt; apron: stiff cloth over the thighs, only shortens the steps; cuts: the same cloth
-- for bent legs, meshes <model>_Sit, <model>_Work and <model>_Kneel (models/items/drape_cuts.py); tint: a factor for the mesh's own colours (Roblox cuts it at 1: it can only darken)

local BENT = { "Sit", "Work" }

local function both(model: string, part: string): { Piece }
	return { { model = model, part = "Left" .. part }, { model = model, part = "Right" .. part } }
end

local function worn(...: { Piece }): { Piece }
	local all = {}
	for _, pieces in ipairs({ ... }) do
		table.move(pieces, 1, #pieces, #all + 1, all)
	end
	return all
end

local isolde = worn({ { model = "NpcIsolde", part = "UpperTorso" }, { model = "NpcIsoldeGown", part = "LowerTorso", skirt = true } }, both("NpcIsoldeSleeve", "LowerArm"))

-- wide hat with a road coin, ochre cloak, coin mallet and purse
local ancel = worn({ { model = "NpcAncelHat", part = "Head" }, { model = "NpcAncelCloak", part = "UpperTorso" }, { model = "NpcAncelBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot"))

local harl = worn({ { model = "NpcHarlHood", part = "Head" }, { model = "NpcHarlMantle", part = "UpperTorso" }, { model = "NpcHarlBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot"))

local brannagh = worn({ { model = "NpcBrannagh", part = "UpperTorso" }, { model = "NpcBrannaghWall", part = "LeftUpperArm" }, { model = "NpcBrannaghBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot"))

local holt = { { model = "NpcHolt", part = "UpperTorso" }, { model = "NpcHoltSkirt", part = "LowerTorso", skirt = true } }

-- pieces a whole place shares
local shoes = both("NpcShoe", "Foot")
local calks = both("NpcTiCalk", "Foot") -- the river crew's nailed soles
local campShoes, masonShoes = both("NpcLuShoe", "Foot"), both("NpcMaShoe", "Foot") -- Lumengard: wrapped against the mud, and white with lime
local ration = { { model = "NpcLuBand", part = "LeftUpperArm" } } -- a stroke for every meal at the shared kitchens; the council and the Inquisition eat elsewhere
local bayCord = { { model = "NpcBayCord", part = "UpperTorso" } } -- a shell on a cord, the bay family's sign
local timberCord = { { model = "NpcTi", part = "UpperTorso" } }
local thrones = { { model = "NpcAs", part = "UpperTorso" } } -- an iron and a copper ring, linked: Astorre's two thrones
local armBand = { { model = "NpcAuPad", part = "LeftUpperArm" } } -- Auramvale's licence to trade
local auWatch = worn({ { model = "NpcAuWatchHat", part = "Head" }, { model = "NpcAuWatch", part = "UpperTorso" }, { model = "NpcAuWatchBelt", part = "LowerTorso", apron = true } }, shoes)
local carrier = worn({ { model = "NpcAuYoke", part = "UpperTorso" }, { model = "NpcAuCarryBelt", part = "LowerTorso", apron = true } }, armBand, shoes)

local gear: { [string]: { Piece } } = {
	-- apron, wooden tankard, a sword belt with nothing in it (he never says why); towel; rolled sleeves
	joe = worn({ { model = "NpcJoe", part = "LowerTorso", apron = true }, { model = "NpcJoeTowel", part = "UpperTorso" } }, both("NpcJoeCuff", "UpperArm"), both("NpcShoe", "Foot")),
	-- shawl, prayer tablets; long skirt with a bundle of forest herbs
	shrinekeeper = { { model = "NpcWenna", part = "UpperTorso" }, { model = "NpcWennaSkirt", part = "LowerTorso", skirt = true } },
	-- sooty apron, tongs; guard on the hammer arm; forge gloves
	smith = worn({ { model = "NpcHaldor", part = "UpperTorso", apron = true }, { model = "NpcHaldorPad", part = "RightUpperArm" } }, both("NpcHaldorGlove", "Hand"), both("NpcShoe", "Foot")),
	ancel = ancel,
	ancel_brewham = ancel,
	-- short rain cape, two bedrolls and two cups, a coin cord with one coin left
	tobin = worn({ { model = "NpcTobin", part = "UpperTorso" }, { model = "NpcTobinBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- kerchief, a cord with a token for every guest, long skirt with apron and ladle
	aldith = { { model = "NpcAldithScarf", part = "Head" }, { model = "NpcAldithCord", part = "UpperTorso" }, { model = "NpcAldithSkirt", part = "LowerTorso", skirt = true } },
	-- basket of paving stones, trowel and coin bag, knee pads
	crew_lead = worn({ { model = "NpcMagsHod", part = "UpperTorso" }, { model = "NpcMagsBelt", part = "LowerTorso" } }, both("NpcMagsKnee", "LowerLeg"), both("NpcShoe", "Foot")),
	-- torn hood and mantle, coins pried out of the road, pry bar and sack
	harl = harl,
	harl_band = harl, -- the same person as a foe
	-- barley shawl, plain skirt over a silk one, two big keys and a cask tap
	rosamund = { { model = "NpcRosamund", part = "UpperTorso" }, { model = "NpcRosamundSkirt", part = "LowerTorso", skirt = true } },
	-- brewer's apron with three hop cones, mash paddle, a folded paper in the pocket
	wat = worn({ { model = "NpcWat", part = "UpperTorso" }, { model = "NpcWatApron", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
	-- soft cap with vine leaves, half cape, chained ledger, counting frame
	corrado = worn({ { model = "NpcCorradoCap", part = "Head" }, { model = "NpcCorradoCape", part = "UpperTorso" }, { model = "NpcCorradoBelt", part = "LowerTorso" } }, both("NpcCorradoCuff", "UpperArm"), both("NpcCorradoSleeve", "LowerArm"), both("NpcShoe", "Foot")),
	-- teal cope with a standing collar, chain with scales, ivory gown, the Guild's great seal
	mistress = { { model = "NpcMarisol", part = "UpperTorso" }, { model = "NpcMarisolGown", part = "LowerTorso", skirt = true } },
	-- kerchief tied on top, rolled sleeves, clean sheets over her shoulders, pinned-up skirt, a loaf
	bettine = worn({ { model = "NpcBettineScarf", part = "Head" }, { model = "NpcBettine", part = "UpperTorso" }, { model = "NpcBettineSkirt", part = "LowerTorso", skirt = true } }, both("NpcBettineSleeve", "UpperArm")),
	-- flat cap, long slate coat, coil of rope, cargo hook
	lucan = worn({ { model = "NpcLucanCap", part = "Head" }, { model = "NpcLucan", part = "UpperTorso" }, { model = "NpcLucanTails", part = "LowerTorso", skirt = true } }, both("NpcShoe", "Foot")),
	-- folded linen coif, scapular and writing board, ink-spattered habit with its own sleeves
	ottilie = worn({ { model = "NpcOttilieCoif", part = "Head" }, { model = "NpcOttilie", part = "UpperTorso" }, { model = "NpcOttilieSkirt", part = "LowerTorso", skirt = true } }, both("NpcOttilieArm", "UpperArm"), both("NpcOttilieSleeve", "LowerArm")),
	-- the Arena's champion: brick-laid shoulder, champion's belt with a gate in a wall, tokens from other arenas
	champion = brannagh,
	brannagh_bout = brannagh, -- the same fighter in the bout
	-- cape of cloth feathers, a perch with three birds, name tags with nothing written on them
	stallkeeper = { { model = "NpcStallkeeper", part = "UpperTorso" }, { model = "NpcStallkeeperSkirt", part = "LowerTorso", skirt = true } },
	-- pinafore and a scarf that is far too long; a paper boat in the pocket
	nell = worn({ { model = "NpcNell", part = "UpperTorso" }, { model = "NpcNellSkirt", part = "LowerTorso", skirt = true } }, both("NpcShoe", "Foot")),
	-- straw hat, reeve's chain with an empty plate, a basket of loaves that are all alike
	reeve = worn({ { model = "NpcReeveHat", part = "Head" }, { model = "NpcReeve", part = "UpperTorso" }, { model = "NpcReeveBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- laced bodice, a tray of welcome glasses on a strap; skirt with vine leaves, serving cloth
	ilaria = { { model = "NpcIlaria", part = "UpperTorso" }, { model = "NpcIlariaSkirt", part = "LowerTorso", skirt = true } },
	-- flame-lined cape, silver eagle wings, the black eagle of his house; a folded duelling glove, a signet ring
	cassio = worn({ { model = "NpcCassio", part = "UpperTorso" }, { model = "NpcCassioBelt", part = "LowerTorso" }, { model = "NpcCassioRing", part = "RightHand" } }, both("NpcShoe", "Foot")),
	-- patched vest, a row of new-wave bottles, the copper worm of a still on the back; funnel and rag
	teo = worn({ { model = "NpcTeo", part = "UpperTorso" }, { model = "NpcTeoBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- half plum, half sage; lace ruff; two flasks held level by one bar
	livia = { { model = "NpcLivia", part = "UpperTorso" }, { model = "NpcLiviaGown", part = "LowerTorso", skirt = true } },
	-- a wine buyer's soft hat, merchant's coat, tasting cup and sample case: dressed as what he says he is
	saule = worn({ { model = "NpcSauleHat", part = "Head" }, { model = "NpcSaule", part = "UpperTorso" }, { model = "NpcSauleBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- wide mantle worked with vines, a vine-wood clasp; long robe, a tasting glass
	sanguinius = { { model = "NpcSanguinius", part = "UpperTorso" }, { model = "NpcSanguiniusRobe", part = "LowerTorso", skirt = true } },
	-- shoulder cape and high collar, a clasp with a hairline crack; long cassock, twelve iron beads, the register
	holt = holt,
	holt_hearthholm = holt,
	-- over the armour of the Wall: a white cape, and a day cord with eleven knots
	venn = { { model = "NpcVennCape", part = "UpperTorso" }, { model = "NpcVennCord", part = "LowerTorso" } },
	-- a stole made for somebody taller, pinned up; firewood; a skirt that has caught fire more than once
	pell = { { model = "NpcPell", part = "UpperTorso" }, { model = "NpcPellSkirt", part = "LowerTorso", skirt = true } },
	-- road cloak, rolled blanket, waterskin and map case, an archer's glove
	corwen = worn({ { model = "NpcCorwen", part = "UpperTorso" }, { model = "NpcCorwenBelt", part = "LowerTorso" }, { model = "NpcCorwenGlove", part = "LeftLowerArm" }, { model = "NpcCorwenHand", part = "LeftHand" }, { model = "NpcCorwenForearm", part = "RightLowerArm" } }, both("NpcCorwenSleeve", "UpperArm"), both("NpcShoe", "Foot")),
	-- tall cap, white cope with the noon sun, prayer book, a candle with nine rings
	cleric = { { model = "NpcAnselmHat", part = "Head" }, { model = "NpcAnselm", part = "UpperTorso" }, { model = "NpcAnselmRobe", part = "LowerTorso", skirt = true } },
	-- the last survey but one: a broad hat, drawing tube, plumb line and measuring chain
	tolliver = worn({ { model = "NpcTolliverHat", part = "Head" }, { model = "NpcTolliver", part = "UpperTorso" }, { model = "NpcTolliverBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	gunnhild = worn({ { model = "NpcGunnhild", part = "UpperTorso" }, { model = "NpcGunnhildApron", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
	orrin = worn({ { model = "NpcOrrinLoupe", part = "Head" }, { model = "NpcOrrin", part = "UpperTorso" }, { model = "NpcOrrinSkirt", part = "LowerTorso", skirt = true } }, both("NpcShoe", "Foot")),
	haggler = worn({ { model = "NpcHaggler", part = "UpperTorso" }, { model = "NpcHagglerPad", part = "RightUpperArm" }, { model = "NpcHagglerKilt", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
	-- the Aesir whose shoulder is fitted: the same winter fur, without the empty bracket (that story is the haggler's)
	as_aesir = worn({ { model = "NpcHaggler", part = "UpperTorso" }, { model = "NpcHagglerKilt", part = "LowerTorso", apron = true, cuts = BENT } }, both("NpcShoe", "Foot")),
	-- cape with the city's jellyfish, three buttons, guest bell and a posy
	hesper = { { model = "NpcHesper", part = "UpperTorso" }, { model = "NpcHesperSkirt", part = "LowerTorso", skirt = true } },
	-- stovepipe hat, the Contract over one shoulder, pens and a stopped watch
	corvin = worn({ { model = "NpcCorvinHat", part = "Head" }, { model = "NpcCorvin", part = "UpperTorso" }, { model = "NpcCorvinBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- handler's coat, padded lead arm, the long lead and an empty collar
	ysolde = worn({ { model = "NpcYsolde", part = "UpperTorso" }, { model = "NpcYsoldeArm", part = "RightUpperArm" }, { model = "NpcYsoldeBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- plain neckerchief, apron with a half-made wooden hand in the pocket, tool roll and a parcel
	nim = worn({ { model = "NpcNim", part = "UpperTorso" }, { model = "NpcNimApron", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
	-- a coat made of its own mends, two scarves, a wooden horse, letters
	soulful = worn({ { model = "NpcSoulful", part = "UpperTorso" }, { model = "NpcSoulfulBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- porcelain mask, cabinet of drawers on the back, a ring of index cards
	sorter = { { model = "NpcSorterMask", part = "Head" }, { model = "NpcSorter", part = "UpperTorso" }, { model = "NpcSorterSkirt", part = "LowerTorso", skirt = true } },
	-- court cope with the jellyfish, a ruff, the obsidian spire on a chain; a robe of small flames
	luprecal = { { model = "NpcLuprecal", part = "UpperTorso" }, { model = "NpcLuprecalRobe", part = "LowerTorso", skirt = true } },
	lady_gate = isolde, -- she comes out to the keep's gate
	lady = isolde, -- fan collar and keys, gown, long sleeves
	lady_isolde = isolde, -- the same person as a foe

	-- townsfolk (roblox/models/items/npc_villagers.py): as drawn on the sheets the owner saw ---------------------------
	-- net shawl, patched skirt
	bay_elder = worn({ { model = "NpcBay", part = "UpperTorso" }, { model = "NpcBaySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, bayCord, shoes),
	-- headscarf, patched skirt
	bay_mender = worn({ { model = "NpcBayScarf", part = "Head" }, { model = "NpcBaySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, bayCord, shoes),
	-- a rope for a belt, a float and a net needle on it
	bay_fisher = worn({ { model = "NpcBayBelt", part = "LowerTorso" } }, bayCord, shoes),
	bay_woman = worn({ { model = "NpcBayBelt", part = "LowerTorso" } }, bayCord, shoes),
	bay_orc = worn({ { model = "NpcBayBelt", part = "LowerTorso" } }, bayCord, shoes),
	bay_youth = worn(bayCord, shoes),
	bay_child_1 = bayCord,
	bay_child_2 = bayCord,
	-- cap knitted with pines, vest, wedges and a maul
	ti_sawyer_1 = worn({ { model = "NpcTiSaw", part = "UpperTorso" }, { model = "NpcTiSawBelt", part = "LowerTorso" }, { model = "NpcTiSawCap", part = "Head" } }, timberCord, shoes),
	-- head band, vest, whetstone and wedges
	ti_sawyer_2 = worn({ { model = "NpcTiSawTwo", part = "UpperTorso" }, { model = "NpcTiSawBeltTwo", part = "LowerTorso" }, { model = "NpcTiBandCap", part = "Head" } }, timberCord, shoes),
	-- broad hat, bark-stained apron
	ti_barker = worn({ { model = "NpcTiPeel", part = "UpperTorso" }, { model = "NpcTiPeelApron", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcTiPeelHat", part = "Head" } }, timberCord, shoes),
	-- fleece on one shoulder, braces
	ti_roller = worn({ { model = "NpcTiRoll", part = "UpperTorso" }, { model = "NpcTiRollBelt", part = "LowerTorso" } }, timberCord, shoes, calks),
	-- reed hat and cape, sash
	ti_raftsman = worn({ { model = "NpcTiRaft", part = "UpperTorso" }, { model = "NpcTiRaftBelt", part = "LowerTorso" }, { model = "NpcTiRaftHat", part = "Head" } }, timberCord, shoes, calks),
	-- cap with the big spoon, flour sack apron
	ti_cook = worn({ { model = "NpcTiCook", part = "UpperTorso" }, { model = "NpcTiCookApron", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcTiCookCap", part = "Head" } }, timberCord, shoes),
	-- hat and shoulder cape, wrap skirt with a tally stick for every raft
	ti_forewoman = worn({ { model = "NpcTiFore", part = "UpperTorso" }, { model = "NpcTiForeBelt", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcTiForeHat", part = "Head" } }, timberCord, shoes),
	-- hat with slips, checked waistcoat, a token for each fighter
	au_bookmaker = worn({ { model = "NpcAuBookHat", part = "Head" }, { model = "NpcAuBook", part = "UpperTorso" }, { model = "NpcAuBookBelt", part = "LowerTorso" } }, armBand, shoes),
	-- cap, skirt with a floury apron
	au_baker = worn({ { model = "NpcAuBakerCap", part = "Head" }, { model = "NpcAuBakerSkirt", part = "LowerTorso", skirt = true } }, armBand, shoes),
	-- shop collar with a tube of maps, inky apron
	au_mapmaker = worn({ { model = "NpcAuShop", part = "UpperTorso" }, { model = "NpcAuShopBelt", part = "LowerTorso", apron = true, cuts = { "Work" } } }, armBand, shoes),
	-- cap, neckerchief, patches, apron with the string of found coins
	au_sweeper = worn({ { model = "NpcAuSweepCap", part = "Head" }, { model = "NpcAuSweep", part = "UpperTorso" }, { model = "NpcAuSweepBelt", part = "LowerTorso", apron = true, cuts = BENT } }, armBand, shoes),
	-- padded collar for the pole, wine-stained apron
	au_cask_1 = carrier,
	au_cask_2 = carrier,
	-- hood, a case of drawers on the back, sash; the licence inside out
	au_trader = worn({ { model = "NpcAuTraderCap", part = "Head" }, { model = "NpcAuTrader", part = "UpperTorso" }, { model = "NpcAuTraderBelt", part = "LowerTorso" }, { model = "NpcAuTurnedPad", part = "LeftUpperArm" } }, shoes),
	-- helmet, tabard with the half sun, keys of the street
	au_watch_1 = auWatch,
	au_watch_2 = auWatch,
	-- headscarf, shawl with a white stone of the road on a cord, a long patched skirt
	wo_warner = worn({ { model = "NpcFoWomanScarf", part = "Head" }, { model = "NpcFoWoman", part = "UpperTorso" }, { model = "NpcFoWomanSkirt", part = "LowerTorso", skirt = true } }, shoes),
	-- flowers over the ear, her grandmother's shawl with a stitched flower for every year, a skirt green at the knees
	ow_flowers = worn({ { model = "NpcFoFlowerHair", part = "Head" }, { model = "NpcFoFlowerShawl", part = "UpperTorso" }, { model = "NpcFoFlowerSkirt", part = "LowerTorso", skirt = true, cuts = { "Kneel" } } }, shoes),
	-- a whole sheepskin, felt hood, bell and flute
	fi_shepherd = worn({ { model = "NpcShepherdScarf", part = "Head" }, { model = "NpcShepherd", part = "UpperTorso" }, { model = "NpcShepherdBelt", part = "LowerTorso" } }, shoes),
	-- straw hat with the first ears, skirt tucked up out of the stubble; the linen under it came out tan and read as bare legs at sunrise, hence the cool tint
	fi_binder = worn({ { model = "NpcFoBindHat", part = "Head" }, { model = "NpcFoBind", part = "UpperTorso" }, { model = "NpcFoBindSkirt", part = "LowerTorso", skirt = true, cuts = { "Work" }, tint = Color3.new(0.72, 0.9, 1) } }, shoes),
	-- hat, a folded sack where the sheaves press, a gourd
	fi_loader = worn({ { model = "NpcFoLoadHat", part = "Head" }, { model = "NpcFoLoad", part = "UpperTorso" }, { model = "NpcFoLoadBelt", part = "LowerTorso" } }, shoes),
	-- the burners' sign: a lump of charcoal on a cord; hide on the shoulders, a string with a knot for each layer
	ww_stacker = worn({ { model = "NpcFoStackCap", part = "Head" }, { model = "NpcFoCoal", part = "UpperTorso" }, { model = "NpcFoStack", part = "UpperTorso" }, { model = "NpcFoStackBelt", part = "LowerTorso" } }, shoes),
	-- wet sacking against the heat, skirt with a burnt apron
	ww_watcher = worn({ { model = "NpcFoWatchScarf", part = "Head" }, { model = "NpcFoWatch", part = "UpperTorso" }, { model = "NpcFoCoalUp", part = "UpperTorso" }, { model = "NpcFoWatchSkirt", part = "LowerTorso", skirt = true, cuts = { "Work" } } }, shoes),
	-- cap and sleeves black with soot, empty sacks over the belt behind
	ww_raker = worn({ { model = "NpcFoRakeCap", part = "Head" }, { model = "NpcFoCoal", part = "UpperTorso" }, { model = "NpcFoRake", part = "UpperTorso" }, { model = "NpcFoRakeBelt", part = "LowerTorso" } }, both("NpcFoRakeCuff", "LowerArm"), shoes),
	-- a hat wound like a hive, honey, a goose wing
	ww_beekeeper = worn({ { model = "NpcFoKeepHat", part = "Head" }, { model = "NpcFoKeep", part = "UpperTorso" }, { model = "NpcFoKeepBelt", part = "LowerTorso" } }, shoes),
	-- cap in the copper roofs' green, slate cape, skirt with her weights
	as_weigher = worn({ { model = "NpcAsWeigh", part = "UpperTorso" }, { model = "NpcAsWeighSkirt", part = "LowerTorso", skirt = true, cuts = BENT }, { model = "NpcAsWeighCap", part = "Head" } }, thrones, shoes),
	-- cap, measuring ribbon, apron with metal samples
	as_fitter = worn({ { model = "NpcAsFit", part = "UpperTorso" }, { model = "NpcAsFitApron", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcAsFitCap", part = "Head" } }, thrones, shoes),
	-- cap wound like the cable spools, waistcoat, ticket box
	as_liftman = worn({ { model = "NpcAsLift", part = "UpperTorso" }, { model = "NpcAsLiftBelt", part = "LowerTorso" }, { model = "NpcAsLiftHat", part = "Head" } }, thrones, shoes),
	-- bib apron with a brush and a sponge
	as_washer = worn({ { model = "NpcAsWash", part = "UpperTorso" }, { model = "NpcAsWashApron", part = "LowerTorso", apron = true, cuts = BENT } }, thrones, shoes),
	-- fleece cap, scapular with the sun, rope belt
	as_bellringer = worn({ { model = "NpcAsBell", part = "UpperTorso" }, { model = "NpcAsBellBelt", part = "LowerTorso", apron = true, cuts = { "Work" } }, { model = "NpcAsBellCap", part = "Head" } }, thrones, shoes),
	-- hat with ribbons, a sash of swatches, layered skirts
	as_clothseller = worn({ { model = "NpcAsCloth", part = "UpperTorso" }, { model = "NpcAsClothBelt", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcAsClothHat", part = "Head" } }, thrones, shoes),
	-- stepped slate hat, iron and copper tabard, the square's gate keys, an hourglass
	as_warden = worn({ { model = "NpcAsWard", part = "UpperTorso" }, { model = "NpcAsWardBelt", part = "LowerTorso", apron = true, cuts = { "Work" } }, { model = "NpcAsWardHat", part = "Head" } }, shoes),
	-- kerchief, skirt
	as_market = { { model = "NpcMarketScarf", part = "Head" }, { model = "NpcMarketSkirt", part = "LowerTorso", skirt = true } },
	-- terrace vest and belt
	as_terrace = worn({ { model = "NpcTerrace", part = "UpperTorso" }, { model = "NpcTerraceBelt", part = "LowerTorso" } }, shoes),
	-- a skirt with a floury apron
	as_baker = worn({ { model = "NpcAuBakerSkirt", part = "LowerTorso", skirt = true } }, thrones, shoes),
	as_porter = worn({ { model = "NpcTerraceBelt", part = "LowerTorso" } }, thrones, shoes),
	as_apprentice = worn(thrones, shoes),
	as_neighbour = worn(thrones, shoes),
	-- scarf and satchel
	as_student = worn({ { model = "NpcStudent", part = "UpperTorso" }, { model = "NpcStudentBelt", part = "LowerTorso" } }, shoes),
	-- Hearthholm -------------------------------------------------------------------------------------------------------
	-- bonnet, a cloth at the hip for the udder
	hh_villager_1 = { { model = "NpcDairyScarf", part = "Head" }, { model = "NpcDairySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	-- a warm scarf, apron over the skirt
	hh_villager_2 = { { model = "NpcNeighbour", part = "UpperTorso" }, { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
	-- a skirt with the little scales on it
	hh_stall = { { model = "NpcMarketSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	-- straw hat, a bag of seed at the belt
	hh_farmhand = worn({ { model = "NpcFarmhandHat", part = "Head" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	-- a checked neckcloth each, his mustard, hers madder; hide sewn over his worn elbows
	hh_talker_1 = worn({ { model = "NpcVillage", part = "UpperTorso" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, both("NpcVillageCuff", "LowerArm"), shoes),
	hh_talker_2 = { { model = "NpcVillageTwo", part = "UpperTorso" }, { model = "NpcBuyerSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	hh_oldman = worn({ { model = "NpcFarmhandHat", part = "Head" } }, shoes),
	-- somebody's red scarf over the hair
	hh_child_1 = worn({ { model = "NpcSefaScarf", part = "Head" } }, shoes),
	hh_child_2 = worn({ { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } }, shoes),
	-- a sash to spare the back
	hh_carrier = worn({ { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	-- a mason's leather apron with the pegs, cap
	hh_waller = worn({ { model = "NpcMasonCap", part = "Head" }, { model = "NpcMason", part = "UpperTorso" } }, shoes),
	-- knitted cap, oiled apron with cork floats
	hh_fisher = worn({ { model = "NpcFisherCap", part = "Head" }, { model = "NpcFisherBelt", part = "LowerTorso", apron = true, cuts = { "Sit" } } }, shoes),
	-- Brewham ----------------------------------------------------------------------------------------------------------
	br_hopper_1 = { { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
	br_hopper_2 = worn({ { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	-- hazel hoops on a strap, small ones at the belt, leather apron
	br_cooper = worn({ { model = "NpcCooper", part = "UpperTorso" }, { model = "NpcCooperApron", part = "LowerTorso", apron = true, cuts = BENT } }, shoes),
	-- straw hat with a hop vine round it, apron over the skirt
	br_market = { { model = "NpcHopHat", part = "Head" }, { model = "NpcHopSkirt", part = "LowerTorso", skirt = true } },
	-- a good skirt with the house keys
	br_buyer = { { model = "NpcBuyerSkirt", part = "LowerTorso", skirt = true } },
	-- sacking cap white with malt dust, half a malt sack for an apron
	br_maltster = worn({ { model = "NpcMaltCap", part = "Head" }, { model = "NpcMaltApron", part = "LowerTorso", apron = true, cuts = BENT } }, shoes),
	-- waistcoat, a tally stick in the hatband: that is how the tavern keeps count
	br_drinker = worn({ { model = "NpcDrinkerHat", part = "Head" }, { model = "NpcDrinker", part = "UpperTorso" } }, shoes),
	br_child_1 = worn(shoes),
	-- a summer skirt
	br_child_2 = worn({ { model = "NpcSummerSkirt", part = "LowerTorso", skirt = true } }, shoes),
	-- wound scarf, a brush and a sponge at the apron: a kettle is scoured before it is filled
	br_brewer = worn({ { model = "NpcCoinlayerScarf", part = "Head" }, { model = "NpcAsWashApron", part = "LowerTorso", apron = true, cuts = BENT } }, shoes),
	br_roller = worn({ { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	br_cask_1 = worn({ { model = "NpcVillage", part = "UpperTorso" } }, both("NpcVillageCuff", "LowerArm"), shoes),
	br_cask_2 = worn({ { model = "NpcTerraceBelt", part = "LowerTorso" } }, shoes),
	-- hat with a feather and the belt with the bell
	br_carter = worn({ { model = "NpcCarterHat", part = "Head" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, shoes),
	-- kerchief, skirt with a floury apron
	br_seller_1 = worn({ { model = "NpcMarketScarf", part = "Head" }, { model = "NpcAuBakerSkirt", part = "LowerTorso", skirt = true } }, shoes),
	br_seller_2 = worn({ { model = "NpcMasonCap", part = "Head" }, { model = "NpcVillageTwo", part = "UpperTorso" } }, shoes),
	br_shopper = { { model = "NpcVillageTwo", part = "UpperTorso" }, { model = "NpcDairySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	br_sweeper = worn({ { model = "NpcFarmhandHat", part = "Head" } }, shoes),
	-- a knitted cap
	br_elder_1 = worn({ { model = "NpcFisherCap", part = "Head" } }, shoes),
	-- a warm scarf, apron over the skirt
	br_elder_2 = { { model = "NpcNeighbour", part = "UpperTorso" }, { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
	br_talker_1 = { { model = "NpcMarketSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	br_talker_2 = worn({ { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	-- Axholm, the foresters' town: a felling wedge on a cord for whoever works the timber, pines woven into every hem
	ax_splitter = worn({ { model = "NpcAx", part = "UpperTorso" }, { model = "NpcTiSawBelt", part = "LowerTorso" } }, shoes),
	ax_oarmaker = worn({ { model = "NpcAx", part = "UpperTorso" }, { model = "NpcTiPeelApron", part = "LowerTorso", apron = true, cuts = BENT } }, shoes),
	ax_tar = worn({ { model = "NpcFoStackCap", part = "Head" }, { model = "NpcAx", part = "UpperTorso" }, { model = "NpcAxTarApron", part = "LowerTorso", apron = true, cuts = { "Work" } } }, both("NpcFoRakeCuff", "LowerArm"), shoes),
	ax_buyer = worn({ { model = "NpcMenderCap", part = "Head" }, { model = "NpcMenderBelt", part = "LowerTorso" } }, shoes),
	ax_hauler = worn({ { model = "NpcAx", part = "UpperTorso" }, { model = "NpcTiRoll", part = "UpperTorso" }, { model = "NpcTiRollBelt", part = "LowerTorso" } }, shoes),
	ax_cook = { { model = "NpcAxStrapTwo", part = "UpperTorso" }, { model = "NpcAxSkirtTwo", part = "LowerTorso", skirt = true, cuts = { "Work" } } },
	ax_guard = worn({ { model = "NpcAxCap", part = "Head" }, { model = "NpcAxFur", part = "UpperTorso" }, { model = "NpcTerraceBelt", part = "LowerTorso" } }, shoes),
	-- the red sash of the toll: three lead seals, for Houlgate, Dalbry and Axholm
	ax_clerk = worn({ { model = "NpcAuBookHat", part = "Head" }, { model = "NpcAxToll", part = "UpperTorso" }, { model = "NpcStudentBelt", part = "LowerTorso" } }, shoes),
	ax_furs = { { model = "NpcAxCap", part = "Head" }, { model = "NpcAxFur", part = "UpperTorso" }, { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
	ax_sail = { { model = "NpcAxStrap", part = "UpperTorso" }, { model = "NpcAxSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	ax_knitter = { { model = "NpcAxKnitSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	-- still the river crew's red neckcloth
	ax_raftsman = worn({ { model = "NpcTiSawCap", part = "Head" }, { model = "NpcTi", part = "UpperTorso" }, { model = "NpcAxHem", part = "LowerTorso", apron = true, cuts = { "Sit" } } }, shoes),
	ax_planter = worn({ { model = "NpcAx", part = "UpperTorso" }, { model = "NpcAxSeedBelt", part = "LowerTorso" } }, shoes),
	ax_gardener_1 = { { model = "NpcAxFeltCap", part = "Head" }, { model = "NpcAxShawl", part = "UpperTorso" }, { model = "NpcAxGardenSkirt", part = "LowerTorso", skirt = true, cuts = { "Work" } } },
	ax_gardener_2 = worn({ { model = "NpcAxFlapCap", part = "Head" }, { model = "NpcAxHemTwo", part = "LowerTorso", apron = true, cuts = { "Work" } } }, shoes),
	ax_water = worn({ { model = "NpcVillage", part = "UpperTorso" }, { model = "NpcAxHem", part = "LowerTorso", apron = true, cuts = { "Sit" } } }, both("NpcVillageCuff", "LowerArm"), shoes),
	ax_stacker = worn({ { model = "NpcFoStack", part = "UpperTorso" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	ax_tinker = worn({ { model = "NpcCarter", part = "UpperTorso" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	ax_chalk = worn({ { model = "NpcSefaScarf", part = "Head" } }, shoes),
	ax_child_1 = worn({ { model = "NpcAxKidCap", part = "Head" } }, shoes),
	ax_child_2 = worn({ { model = "NpcSummerSkirt", part = "LowerTorso", skirt = true } }, shoes),
	-- the sea has dried on the cloak and the boots; nobody here says a word about it
	ax_stranger = worn({ { model = "NpcAxSeaCloak", part = "UpperTorso" } }, both("NpcAxSeaBoot", "LowerLeg"), shoes),
	ax_priest = worn({ { model = "NpcPriest", part = "UpperTorso" }, { model = "NpcPriestRobe", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, shoes),
	-- Lumengard: every faith in its own colour, no gold anywhere
	lu_noon = worn({ { model = "NpcLuNoon", part = "UpperTorso" }, { model = "NpcLuNoonSkirt", part = "LowerTorso", skirt = true }, { model = "NpcLuNoonCap", part = "Head" } }, both("NpcLuWrapCuff", "LowerArm"), ration, campShoes),
	lu_bell = worn({ { model = "NpcLuBell", part = "UpperTorso" }, { model = "NpcLuBellSkirt", part = "LowerTorso", skirt = true, cuts = { "Work" } }, { model = "NpcLuBellCap", part = "Head" } }, both("NpcLuPaleCuff", "LowerArm"), both("NpcLuMitten", "Hand"), both("NpcLuGaiterShin", "LowerLeg"), ration, campShoes),
	lu_beds = worn({ { model = "NpcLuBeds", part = "UpperTorso" }, { model = "NpcLuBedsApron", part = "LowerTorso", apron = true } }, both("NpcLuPaleCuff", "LowerArm"), ration, campShoes),
	lu_flame = worn({ { model = "NpcLuFlame", part = "UpperTorso" }, { model = "NpcLuFlameSkirt", part = "LowerTorso", skirt = true } }, ration, campShoes),
	lu_nail = worn({ { model = "NpcLuNailApron", part = "LowerTorso", apron = true }, { model = "NpcLuNailScarf", part = "Head" } }, ration, campShoes),
	lu_coal = worn({ { model = "NpcLuCoal", part = "UpperTorso" }, { model = "NpcLuCoalCap", part = "Head" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, both("NpcLuGaiterShin", "LowerLeg"), both("NpcLuMitten", "Hand"), ration, campShoes),
	lu_tally = worn({ { model = "NpcLuTally", part = "UpperTorso" }, { model = "NpcLuTallySkirt", part = "LowerTorso", skirt = true } }, both("NpcLuMitten", "Hand"), ration, campShoes),
	lu_wheel = worn({ { model = "NpcLuRoadCloak", part = "UpperTorso" }, { model = "NpcLuWheel", part = "UpperTorso" }, { model = "NpcLuWheelBelt", part = "LowerTorso" } }, both("NpcLuGaiterShin", "LowerLeg"), ration, campShoes),
	lu_kitchen = worn({ { model = "NpcLuKitchen", part = "UpperTorso" }, { model = "NpcLuKitchenApron", part = "LowerTorso", apron = true, cuts = { "Work" } } }, both("NpcLuGaiterShin", "LowerLeg"), ration, campShoes),
	lu_heal = worn({ { model = "NpcLuHeal", part = "UpperTorso" }, { model = "NpcLuHealSkirt", part = "LowerTorso", skirt = true } }, both("NpcLuGreenCuff", "LowerArm"), ration, campShoes),
	lu_groom = worn({ { model = "NpcLuGroom", part = "UpperTorso" }, { model = "NpcLuGroomBelt", part = "LowerTorso" } }, both("NpcLuShin", "LowerLeg"), ration, campShoes),
	lu_root = worn({ { model = "NpcLuRoot", part = "UpperTorso" }, { model = "NpcLuRootHat", part = "Head" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, both("NpcLuGreenCuff", "LowerArm"), both("NpcLuShin", "LowerLeg"), ration, campShoes),
	lu_cut = worn({ { model = "NpcLuCut", part = "UpperTorso" }, { model = "NpcLuCutApron", part = "LowerTorso", apron = true } }, ration, campShoes),
	lu_widow = worn({ { model = "NpcLuWidow", part = "UpperTorso" }, { model = "NpcLuWidowCap", part = "Head" }, { model = "NpcLuWidowSkirt", part = "LowerTorso", skirt = true } }, both("NpcLuMitten", "Hand"), both("NpcLuWidowCuff", "LowerArm"), ration, campShoes),
	lu_line = worn({ { model = "NpcLuLine", part = "UpperTorso" }, { model = "NpcLuLineSkirt", part = "LowerTorso", skirt = true } }, ration, campShoes),
	lu_net = worn({ { model = "NpcLuNet", part = "UpperTorso" }, { model = "NpcLuNetSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, both("NpcLuMitten", "Hand"), ration, campShoes),
	lu_cradle = worn({ { model = "NpcLuCradle", part = "UpperTorso" }, { model = "NpcLuCradleSkirt", part = "LowerTorso", skirt = true } }, ration, campShoes),
	lu_salt = worn({ { model = "NpcLuSeaCloak", part = "UpperTorso" }, { model = "NpcLuSalt", part = "UpperTorso" }, { model = "NpcLuSaltApron", part = "LowerTorso", apron = true, cuts = { "Work" } } }, both("NpcLuMitten", "Hand"), ration, campShoes),
	in_init = worn({ { model = "NpcInInit", part = "UpperTorso" }, { model = "NpcInInitSkirt", part = "LowerTorso", skirt = true } }, campShoes),
	in_agent = worn({ { model = "NpcInAgent", part = "UpperTorso" }, { model = "NpcInAgentBelt", part = "LowerTorso" } }, campShoes),
	in_coat = worn({ { model = "NpcInCoat", part = "UpperTorso" }, { model = "NpcInCoatSkirt", part = "LowerTorso", skirt = true } }, campShoes),
	in_burn = worn({ { model = "NpcInBurn", part = "UpperTorso" }, { model = "NpcInBurnApron", part = "LowerTorso", apron = true, cuts = { "Work" } } }, both("NpcInBurnCuff", "LowerArm"), campShoes),
	in_train = worn({ { model = "NpcInTrain", part = "UpperTorso" }, { model = "NpcInTrainSkirt", part = "LowerTorso", skirt = true } }, campShoes),
	co_noon = worn({ { model = "NpcCoNoon", part = "UpperTorso" }, { model = "NpcCoNoonSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, shoes),
	co_flame = worn({ { model = "NpcCoFlame", part = "UpperTorso" }, { model = "NpcCoFlameSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, shoes),
	co_way = worn({ { model = "NpcCoWay", part = "UpperTorso" }, { model = "NpcCoWayBelt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, campShoes),
	co_root = worn({ { model = "NpcCoRoot", part = "UpperTorso" }, { model = "NpcCoRootSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, shoes),
	co_door = worn({ { model = "NpcCoDoor", part = "UpperTorso" }, { model = "NpcCoDoorSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, shoes),
	co_tide = worn({ { model = "NpcCoTide", part = "UpperTorso" }, { model = "NpcCoTideSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, shoes),
	co_grey = worn({ { model = "NpcCoGrey", part = "UpperTorso" }, { model = "NpcCoGreySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, shoes),
	ma_master = worn({ { model = "NpcMaMaster", part = "UpperTorso" }, { model = "NpcMaMasterApron", part = "LowerTorso", apron = true, cuts = { "Work" } }, { model = "NpcMaCap", part = "Head" } }, both("NpcMaWoolCuff", "LowerArm"), ration, masonShoes),
	ma_cut = worn({ { model = "NpcMason", part = "UpperTorso" }, { model = "NpcMaMasterApron", part = "LowerTorso", apron = true, cuts = { "Work" } } }, both("NpcMaWrapCuff", "LowerArm"), both("NpcMagsKnee", "LowerLeg"), ration, masonShoes),
	ma_lime = worn({ { model = "NpcMaLime", part = "UpperTorso" }, { model = "NpcMaLimeApron", part = "LowerTorso", apron = true, cuts = { "Work" } }, { model = "NpcSefaScarf", part = "Head" } }, both("NpcMaWrapCuff", "LowerArm"), both("NpcMaShin", "LowerLeg"), ration, masonShoes),
	ma_hod = worn({ { model = "NpcMaCap", part = "Head" }, { model = "NpcMagsHod", part = "UpperTorso" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, both("NpcMaWoolCuff", "LowerArm"), both("NpcMaMitten", "Hand"), both("NpcMaShin", "LowerLeg"), ration, masonShoes),
	ca_driver = worn({ { model = "NpcCaDriver", part = "UpperTorso" }, { model = "NpcCaDriverHat", part = "Head" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, both("NpcLuMitten", "Hand"), ration, campShoes),
	ca_load = worn({ { model = "NpcCaLoad", part = "UpperTorso" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, both("NpcLuWoolCuff", "LowerArm"), both("NpcLuGaiterShin", "LowerLeg"), ration, campShoes),
	ca_run = worn({ { model = "NpcCaRun", part = "UpperTorso" }, { model = "NpcMenderCap", part = "Head" } }, both("NpcLuWoolCuff", "LowerArm"), both("NpcLuShin", "LowerLeg"), ration, campShoes),
	-- the golden road: waystations, crew, travellers -----------------------------------------------------------------------
	-- red collar, the guest book with a ribbon for every priest not back yet
	hild = worn({ { model = "NpcHild", part = "UpperTorso" }, { model = "NpcHildRobe", part = "LowerTorso", skirt = true } }, shoes),
	-- cap with an ear of barley, green waistcoat, apron
	perrin = worn({ { model = "NpcPerrinCap", part = "Head" }, { model = "NpcPerrin", part = "UpperTorso" }, { model = "NpcPerrinApron", part = "LowerTorso", apron = true, cuts = { "Work" } } }, shoes),
	-- slate mantle, wick and oil for the lamp, day cords the paladins left
	berit = worn({ { model = "NpcBerit", part = "UpperTorso" }, { model = "NpcBeritRobe", part = "LowerTorso", skirt = true } }, shoes),
	-- line, pegs and level; one sea-green coin from Siren's End
	dorrin = worn({ { model = "NpcDorrin", part = "UpperTorso" }, { model = "NpcDorrinBelt", part = "LowerTorso" } }, shoes),
	-- red scarf, a horn for the wagons, a coin worn blank
	sefa = worn({ { model = "NpcSefaScarf", part = "Head" }, { model = "NpcSefa", part = "UpperTorso" }, { model = "NpcSefaBelt", part = "LowerTorso" } }, shoes),
	-- leather apron with the pegs, knee pads, his mark on a chip of his first stone
	rw_mason = worn({ { model = "NpcMasonCap", part = "Head" }, { model = "NpcMason", part = "UpperTorso" } }, both("NpcMagsKnee", "LowerLeg"), shoes),
	-- a robe taken up to fit, the map, a very small purse
	rw_novice = worn({ { model = "NpcNovice", part = "UpperTorso" }, { model = "NpcNoviceRobe", part = "LowerTorso", apron = true } }, shoes),
	-- a daisy chain round the hat, towel, sash
	rw_paver = worn({ { model = "NpcPaverHat", part = "Head" }, { model = "NpcPaver", part = "UpperTorso" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	-- wound scarf, a tray of copper, silver and a little gold, knee pads
	rw_coinlayer = worn({ { model = "NpcCoinlayerScarf", part = "Head" }, { model = "NpcCoinlayer", part = "UpperTorso" }, { model = "NpcCoinlayerTray", part = "LowerTorso" } }, both("NpcMagsKnee", "LowerLeg"), shoes),
	-- a stole with the road and the sun worked in, bedroll, robe
	ws_priest = worn({ { model = "NpcPriest", part = "UpperTorso" }, { model = "NpcPriestRobe", part = "LowerTorso", skirt = true } }, shoes),
	tr_priest = worn({ { model = "NpcPriest", part = "UpperTorso" }, { model = "NpcPriestRobe", part = "LowerTorso", skirt = true, cuts = { "Kneel" } } }, shoes),
	-- hood, two bowls, a board with room for one more coin
	gp_pilgrim = worn({ { model = "NpcPilgrimHood", part = "Head" }, { model = "NpcPilgrim", part = "UpperTorso" }, { model = "NpcPilgrimSkirt", part = "LowerTorso", skirt = true, cuts = { "Kneel" } } }, shoes),
	tr_pilgrim = worn({ { model = "NpcPilgrimHood", part = "Head" }, { model = "NpcPilgrim", part = "UpperTorso" }, { model = "NpcPilgrimSkirt", part = "LowerTorso", skirt = true, cuts = { "Kneel" } } }, shoes),
	-- hat with a teal feather, sheepskin, a bell off the lead horse
	ws_carter = worn({ { model = "NpcCarterHat", part = "Head" }, { model = "NpcCarter", part = "UpperTorso" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, shoes),
	gp_carter = worn({ { model = "NpcCarter", part = "UpperTorso" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, shoes),
	tr_carter = worn({ { model = "NpcCarter", part = "UpperTorso" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	tr_trader = worn({ { model = "NpcTerraceBelt", part = "LowerTorso" } }, shoes),
	tr_singer = worn({ { model = "NpcSefaBelt", part = "LowerTorso" } }, shoes),
	tr_elf = worn({ { model = "NpcStudent", part = "UpperTorso" }, { model = "NpcStudentBelt", part = "LowerTorso" } }, shoes),
	wine_drover = worn({ { model = "NpcCarterHat", part = "Head" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, shoes),
	goods_drover = worn({ { model = "NpcFisherCap", part = "Head" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	hay_drover = worn({ { model = "NpcFarmhandHat", part = "Head" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	-- a town skirt with the house keys
	as_buyer = { { model = "NpcBuyerSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
}

-- What a townsperson has drawn on the body (a Shirt and a Pants sheet, the names of BodyCloth and OutfitSheets) instead of
-- the outfit's own; dye = the colour it is multiplied with. A sheet that is not uploaded leaves the outfit's drawing.
export type Drawn = { shirt: string?, shirtDye: Color3?, legs: string?, legsDye: Color3? }

local drawn: { [string]: Drawn } = {
	bay_elder = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("a89a84"), legs = "LowwardLegs" },
	bay_mender = { shirt = "SmockShirt", legs = "SmockLegs" },
	bay_fisher = { shirt = "LowwardShirt", legs = "LowwardLegs" },
	bay_woman = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b8664a"), legs = "ClothTrousers", legsDye = Color3.fromHex("8a7c64") },
	bay_orc = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c9b993"), legs = "SmockLegs", legsDye = Color3.fromHex("d8ccb4") },
	bay_youth = { shirt = "HandmeShirt", legs = "HandmeLegs" },
	bay_child_1 = { shirt = "LowwardShirt", legs = "HandmeLegs", legsDye = Color3.fromHex("c8bca8") },
	bay_child_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b8664a"), legs = "HandmeLegs" },
	ti_sawyer_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a9a78"), legs = "LeatherBreeches", legsDye = Color3.fromHex("6e5238") },
	ti_sawyer_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("c8b48c"), legs = "ClothTrousers", legsDye = Color3.fromHex("4e5a48") },
	ti_barker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("7f95a0"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5a4634") },
	ti_roller = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d8c8a0"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5e4a38") },
	ti_raftsman = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("a9c8d8"), legs = "StiltLegs" },
	ti_cook = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("a8607a"), legs = "ClothTrousers", legsDye = Color3.fromHex("5a5246") },
	ti_forewoman = { shirt = "WalkerShirt", legs = "WalkerLegs" },
	au_bookmaker = { shirt = "SundayShirt", legs = "SundayLegs" },
	au_baker = { shirt = "BakerShirt", legs = "BakerLegs" },
	au_mapmaker = { shirt = "ScribeShirt", legs = "ScribeLegs" },
	au_sweeper = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d8cba8"), legs = "CoinroadLegs" },
	au_cask_1 = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	au_cask_2 = { shirt = "CopperroofShirt", legs = "CopperroofLegs" },
	au_trader = { shirt = "UnderroofShirt", legs = "UnderroofLegs" },
	au_watch_1 = { shirt = "QuiltedShirt", shirtDye = Color3.fromHex("c8b48c"), legs = "PaddedHose", legsDye = Color3.fromHex("5a4e42") },
	au_watch_2 = { shirt = "QuiltedShirt", shirtDye = Color3.fromHex("c8b48c"), legs = "PaddedHose", legsDye = Color3.fromHex("5a4e42") },
	as_weigher = { shirt = "CopperroofShirt", legs = "CopperroofLegs" },
	as_fitter = { shirt = "TerraceShirt", legs = "TerraceLegs" },
	as_liftman = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e2d6b8"), legs = "ClothTrousers", legsDye = Color3.fromHex("4a5662") },
	as_washer = { shirt = "BakerShirt", legs = "MuleteerLegs" },
	as_bellringer = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a6248"), legs = "ViaticBreeches" },
	as_clothseller = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("ead9bc"), legs = "ClothTrousers", legsDye = Color3.fromHex("4a3e58") },
	as_warden = { shirt = "QuiltedShirt", shirtDye = Color3.fromHex("a8b0b8"), legs = "LeatherBreeches", legsDye = Color3.fromHex("4e4640") },
	as_baker = { shirt = "LinenShirt", shirtDye = Color3.fromHex("e6d3ae"), legs = "ClothTrousers", legsDye = Color3.fromHex("7a6248") },
	as_porter = { shirt = "LinenShirt", shirtDye = Color3.fromHex("a97b52"), legs = "BelethLegwraps" },
	as_apprentice = { shirt = "LinenShirt", shirtDye = Color3.fromHex("9fb0b8"), legs = "ClothTrousers", legsDye = Color3.fromHex("5c6874") },
	as_neighbour = { shirt = "WoolTunic", shirtDye = Color3.fromHex("8f7f9a"), legs = "ClothTrousers", legsDye = Color3.fromHex("a08c6a") },
	as_market = { shirt = "BlouseShirt", legs = "BlouseLegs" },
	as_terrace = { shirt = "TerraceShirt", legs = "TerraceLegs" },
	as_student = { shirt = "StudentShirt", legs = "StudentLegs" },
	wo_warner = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7a7468"), legs = "HedgelaneLegs" },
	ow_flowers = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("efe6d2"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	fi_shepherd = { shirt = "WoolTunic", shirtDye = Color3.fromHex("8f9a7a"), legs = "ShepherdLegs" },
	fi_binder = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("f2ead6"), legs = "ClothTrousers", legsDye = Color3.fromHex("5a5246") },
	fi_loader = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e6d8b4"), legs = "LeatherBreeches", legsDye = Color3.fromHex("8a6a48") },
	ww_stacker = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a7a62"), legs = "LeatherBreeches", legsDye = Color3.fromHex("4e4034") },
	ww_watcher = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a6e60"), legs = "ClothTrousers", legsDye = Color3.fromHex("4a403a") },
	ww_raker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("b8aa8a"), legs = "LeatherBreeches", legsDye = Color3.fromHex("4e4034") },
	ww_beekeeper = { shirt = "BeekeeperShirt", legs = "BeekeeperLegs" },
	hh_villager_1 = { shirt = "DairyShirt", legs = "DairyLegs" },
	hh_villager_2 = { shirt = "HedgelaneShirt", legs = "HedgelaneLegs" },
	hh_stall = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7a4a52") },
	hh_farmhand = { shirt = "DungareesShirt", legs = "DungareesLegs" },
	hh_talker_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8c5a48"), legs = "ClothTrousers", legsDye = Color3.fromHex("5a5246") },
	hh_talker_2 = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c9d2b8") },
	hh_oldman = { shirt = "WalkerShirt", legs = "WalkerLegs" },
	hh_child_1 = { shirt = "JumperShirt", shirtDye = Color3.fromHex("d8b46a"), legs = "ClothTrousers", legsDye = Color3.fromHex("5a6470") },
	hh_child_2 = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("a8c0b4"), legs = "PlaindayLegs" },
	hh_carrier = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b89a5c") },
	hh_waller = { shirt = "MasonShirt", legs = "MasonLegs" },
	hh_fisher = { shirt = "JumperShirt", legs = "JumperLegs" },
	br_hopper_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b8864a"), legs = "HedgelaneLegs" },
	br_hopper_2 = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("a8b07c") },
	br_cooper = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c9b48a"), legs = "LeatherBreeches", legsDye = Color3.fromHex("6a5440") },
	br_market = { shirt = "RiverbankShirt", legs = "RiverbankLegs" },
	br_buyer = { shirt = "ShawlShirt", legs = "ShawlLegs" },
	br_maltster = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("9fb0a6") },
	br_drinker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e6dcc4") },
	br_child_1 = { shirt = "HandmeShirt", legs = "HandmeLegs" },
	br_child_2 = { shirt = "SummerShirt", legs = "PlainLinen", legsDye = Color3.fromHex("66704e") },
	br_brewer = { shirt = "BakerShirt", legs = "PlainCord", legsDye = Color3.fromHex("6e5a44") },
	br_roller = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("b98a5a"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5e4a38") },
	br_cask_1 = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	br_cask_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7f9070"), legs = "PlainCanvas", legsDye = Color3.fromHex("5c6874") },
	br_carter = { shirt = "DungareesShirt", legs = "DungareesLegs" },
	br_seller_1 = { shirt = "BlouseShirt", legs = "BlouseLegs" },
	br_seller_2 = { shirt = "HedgelaneShirt", legs = "HedgelaneLegs" },
	br_shopper = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d2b8a8"), legs = "PlaindayLegs" },
	br_sweeper = { shirt = "JumperShirt", legs = "JumperLegs" },
	br_elder_1 = { shirt = "WalkerShirt", legs = "WalkerLegs" },
	br_elder_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7a6a80"), legs = "PlaindayLegs" },
	br_talker_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("a85c4a"), legs = "PlaindayLegs" },
	br_talker_2 = { shirt = "SundayShirt", legs = "SundayLegs" },
	ax_splitter = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("9aa58c"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5e4a38") },
	ax_oarmaker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e6d8b4"), legs = "PlainWool", legsDye = Color3.fromHex("5c6874") },
	ax_tar = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a7f70"), legs = "LeatherBreeches", legsDye = Color3.fromHex("40362e") },
	ax_buyer = { shirt = "JumperShirt", legs = "JumperLegs" },
	ax_hauler = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7f8f98"), legs = "PlainCord", legsDye = Color3.fromHex("7a5a40") },
	ax_cook = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("efe6d2"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	ax_guard = { shirt = "QuiltedShirt", shirtDye = Color3.fromHex("9c9484"), legs = "PaddedHose", legsDye = Color3.fromHex("4e4a42") },
	ax_clerk = { shirt = "SundayShirt", legs = "SundayLegs" },
	ax_furs = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8c5a48"), legs = "PaddedHose", legsDye = Color3.fromHex("4a403a") },
	ax_sail = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e8dcc0"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	ax_knitter = { shirt = "ShawlShirt", shirtDye = Color3.fromHex("c68a78"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	ax_raftsman = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b7b09c"), legs = "PlainCord", legsDye = Color3.fromHex("7a5a40") },
	ax_planter = { shirt = "HedgelaneShirt", legs = "HedgelaneLegs" },
	ax_gardener_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("a88a5c"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	ax_gardener_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a6c50"), legs = "PlainCord", legsDye = Color3.fromHex("6a5a48") },
	ax_water = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b7b09c"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5a4a3c") },
	ax_stacker = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("a85c44"), legs = "PlainCanvas", legsDye = Color3.fromHex("6a6450") },
	ax_tinker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c08a5c"), legs = "MuleteerLegs" },
	ax_chalk = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d8b070"), legs = "HandmeLegs" },
	ax_child_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("c0a060"), legs = "HandmeLegs" },
	ax_child_2 = { shirt = "JumperShirt", legs = "PaddedHose", legsDye = Color3.fromHex("6a5e4c") },
	ax_stranger = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8e8674"), legs = "PlainWool", legsDye = Color3.fromHex("6a6e70") },
	ax_priest = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	lu_noon = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("f6f2ea"), legs = "PaddedHose", legsDye = Color3.fromHex("cfc8ba") },
	lu_bell = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c9c2b2"), legs = "PaddedHose", legsDye = Color3.fromHex("6a665e") },
	lu_beds = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e2dccd"), legs = "PaddedHose", legsDye = Color3.fromHex("8a8478") },
	lu_flame = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("5c4e46"), legs = "KeephillLegs" },
	lu_nail = { shirt = "SmithbibShirt", legs = "SmithbibLegs" },
	lu_coal = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("6e5046"), legs = "LeatherBreeches", legsDye = Color3.fromHex("3e3632") },
	lu_tally = { shirt = "LastcoinShirt", legs = "LastcoinLegs" },
	lu_wheel = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c8cdd0"), legs = "PlainCanvas", legsDye = Color3.fromHex("4c5a6c") },
	lu_kitchen = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("dfe2e2"), legs = "ClothTrousers", legsDye = Color3.fromHex("48566a") },
	lu_heal = { shirt = "LeafsongShirt", legs = "LeafsongLegs" },
	lu_groom = { shirt = "BarkclothShirt", legs = "BarkclothLegs" },
	lu_root = { shirt = "StiltShirt", legs = "StiltLegs" },
	lu_cut = { shirt = "MourningShirt", legs = "MourningLegs" },
	lu_widow = { shirt = "MourningShirt", legs = "MourningLegs" },
	lu_line = { shirt = "AppointedShirt", legs = "AppointedLegs" },
	lu_net = { shirt = "DrowningShirt", legs = "DrowningLegs" },
	lu_cradle = { shirt = "DrowningShirt", legs = "DrowningLegs" },
	lu_salt = { shirt = "JumperShirt", shirtDye = Color3.fromHex("8fb2b0"), legs = "OilskinsLegs", legsDye = Color3.fromHex("8fb0b0") },
	in_init = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("9a9a9c"), legs = "PaddedHose", legsDye = Color3.fromHex("56565a") },
	in_agent = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7c7c80"), legs = "PaddedHose", legsDye = Color3.fromHex("4c4c50") },
	in_coat = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7c7c80"), legs = "PaddedHose", legsDye = Color3.fromHex("4c4c50") },
	in_burn = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("5c5c60"), legs = "PaddedHose", legsDye = Color3.fromHex("3e3e42") },
	in_train = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7c7c80"), legs = "PaddedHose", legsDye = Color3.fromHex("4c4c50") },
	co_noon = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("f6f2ea"), legs = "PaddedHose", legsDye = Color3.fromHex("cfc8ba") },
	co_flame = { shirt = "KeephillShirt", legs = "KeephillLegs" },
	co_way = { shirt = "CoinroadShirt", shirtDye = Color3.fromHex("8fa4b8"), legs = "CoinroadLegs" },
	co_root = { shirt = "LeafsongShirt", legs = "LeafsongLegs" },
	co_door = { shirt = "AppointedShirt", legs = "AppointedLegs" },
	co_tide = { shirt = "DrowningShirt", legs = "DrowningLegs" },
	co_grey = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7c7c80"), legs = "PaddedHose", legsDye = Color3.fromHex("4c4c50") },
	ma_master = { shirt = "MasonShirt", legs = "MasonLegs" },
	ma_cut = { shirt = "MasonShirt", legs = "MasonLegs" },
	ma_lime = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c9bfa6"), legs = "PlainCanvas", legsDye = Color3.fromHex("8a7e66") },
	ma_hod = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	ca_driver = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	ca_load = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("cfc2a0"), legs = "PlainCanvas", legsDye = Color3.fromHex("5a5448") },
	ca_run = { shirt = "HandmeShirt", legs = "HandmeLegs" },
	hild = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	perrin = { shirt = "LinenShirt", shirtDye = Color3.fromHex("e2d8c2"), legs = "LeatherBreeches", legsDye = Color3.fromHex("6e5a44") },
	berit = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	dorrin = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	sefa = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	rw_mason = { shirt = "MasonShirt", legs = "MasonLegs" },
	rw_novice = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	rw_paver = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	rw_coinlayer = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	ws_priest = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	tr_priest = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	gp_pilgrim = { shirt = "WalkerShirt", legs = "WalkerLegs" },
	tr_pilgrim = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8f8a9c"), legs = "WalkerLegs" },
	ws_carter = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	gp_carter = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c4b08a") },
	tr_carter = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7d8f7a") },
	tr_trader = { shirt = "SundayShirt", legs = "CoinroadLegs" },
	tr_singer = { shirt = "UnderroofShirt", legs = "UnderroofLegs" },
	tr_elf = { shirt = "StudentShirt", legs = "StudentLegs" },
	wine_drover = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	goods_drover = { shirt = "CopperroofShirt", legs = "CopperroofLegs" },
	hay_drover = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d9c78e") },
	as_buyer = { shirt = "BlouseShirt", legs = "BlouseLegs" },
}

-- Until a drawn shirt is uploaded, the nearest one the game already has stands in for it, in the dye of its wearer or in its own.
local spare: { [string]: { sheet: string, dye: Color3? } } = {
	TownWoolShirt = { sheet = "WoolTunic" },
	TownLinenShirt = { sheet = "LinenShirt" },
	DairyShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("a9c4dc") },
	HedgelaneShirt = { sheet = "TownWoolShirt", dye = Color3.fromHex("3f8a55") },
	DungareesShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("e2ddb8") },
	JumperShirt = { sheet = "TownWoolShirt", dye = Color3.fromHex("4a6a8c") },
	MasonShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("d9d4c6") },
	RiverbankShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("c98f4a") },
	ShawlShirt = { sheet = "TownWoolShirt", dye = Color3.fromHex("b9879c") },
	SummerShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("e8cf7e") },
	RoadcrewShirt = { sheet = "TownWoolShirt", dye = Color3.fromHex("cf9a4a") },
	BeekeeperShirt = { sheet = "LinenShirt", dye = Color3.fromHex("e8dfc4") },
}

-- How one named person looks beyond the outfit: a face (RaceBodies face style, over the one the server would roll),
-- shirt = the dye of the drawn shirt, so nobody stands in the player's own starter linen; parts = people parts (0 = without),
-- marks = false: without their people's markings. Who has pieces of their own (gear) always gets the standard torso.
-- skin, brow, hairDye, beardDye = indices of RaceLookData skins and brows, and HairData.Dyes; hair = a HairData style, false = bald.
-- goggles = degrees the forge goggles are pushed up, onto the brow.
-- size = { height, width, depth, head } against their people's (Nell is a child).
-- tone = a skin no people has (the dead of Kairos), painted over the body; skin is then only the nearest one.
export type Person = {
	face: string, shirt: Color3?, parts: { number }?, marks: boolean?, skin: number?, brow: number?, tone: Color3?,
	hair: any, hairDye: number?, beard: string?, beardDye: number?, goggles: number?, size: { number }?,
}
local people: { [string]: Person } = {
	joe = { face = "Weary", skin = 3, brow = 5, hair = "SidePart", hairDye = 10, beard = "Walrus", beardDye = 10 },
	shrinekeeper = { face = "Gentle", skin = 2, brow = 5, hair = "LowBun", hairDye = 11 },
	lady = { face = "Proud", skin = 1, brow = 2, hair = "CrownBraid", hairDye = 2 },
	lady_gate = { face = "Proud", skin = 1, brow = 2, hair = "CrownBraid", hairDye = 2 },
	lady_isolde = { face = "Proud", skin = 1, brow = 2, hair = "CrownBraid", hairDye = 2 },
	smith = { face = "Stern", skin = 2, brow = 1, hair = "Balding", hairDye = 5, beard = "Smith", beardDye = 5, goggles = 34 },
	ancel = { face = "Gentle", skin = 4, brow = 5, hair = "Tonsure", hairDye = 10, beard = "Full", beardDye = 10 },
	ancel_brewham = { face = "Gentle", skin = 4, brow = 5, hair = "Tonsure", hairDye = 10, beard = "Full", beardDye = 10 },
	tobin = { face = "Weary", skin = 2, brow = 3, hair = "SidePart", hairDye = 5, beard = "Stubble", beardDye = 5 },
	aldith = { face = "Bright", skin = 5, brow = 2, hair = "SlickBack", hairDye = 2 },
	crew_lead = { face = "Keen", marks = false, skin = 1, brow = 4, hair = "TwinBraids", hairDye = 8 },
	harl = { face = "Grim", skin = 2, brow = 1, hair = "Caesar", hairDye = 3, beard = "Boxed", beardDye = 3 },
	harl_band = { face = "Grim", skin = 2, brow = 1, hair = "Caesar", hairDye = 3, beard = "Boxed", beardDye = 3 },
	rosamund = { face = "Keen", skin = 2, brow = 3, hair = "MessyBun", hairDye = 5 },
	wat = { face = "Gentle", skin = 3, brow = 1, hair = "Balding", hairDye = 3, beard = "Chops", beardDye = 3 },
	corrado = { face = "Sly", skin = 3, brow = 2, hair = "SlickBack", hairDye = 2, beard = "Court", beardDye = 2 },
	mistress = { face = "Keen", skin = 1, brow = 1, hair = "CrownBraid", hairDye = 2 },
	bettine = { face = "Gentle", skin = 2, brow = 5, hair = "SlickBack", hairDye = 11 },
	lucan = { face = "Sly", skin = 3, brow = 2, hair = "SidePart", hairDye = 13, beard = "Stubble", beardDye = 13 },
	ottilie = { face = "Steady", skin = 1, brow = 3, hair = "Crew", hairDye = 4 },
	ilaria = { face = "Bright", skin = 2, brow = 3, hair = "HalfUp", hairDye = 4 },
	cassio = { face = "Proud", skin = 1, brow = 1, hair = "SlickLong", hairDye = 2, beard = "Pencil", beardDye = 2 },
	teo = { face = "Sly", skin = 1, brow = 4, hair = "Tousled", hairDye = 5, beard = "Stubble", beardDye = 5 },
	livia = { face = "Hooded", skin = 1, brow = 2, hair = "Chignon", hairDye = 13 },
	saule = { face = "Weary", skin = 2, brow = 1, hair = "SidePart", hairDye = 10 },
	sanguinius = { face = "Steady", skin = 1, brow = 3, hair = "LongStraight", hairDye = 11 },
	champion = { face = "Steady", skin = 2, brow = 1, hair = "Cornrows", hairDye = 2 },
	brannagh_bout = { face = "Steady", skin = 2, brow = 1, hair = "Cornrows", hairDye = 2 },
	stallkeeper = { face = "Mismatched", skin = 4, brow = 1, hair = "Hime", hairDye = 12 },
	nell = { face = "Bright", size = { 0.72, 0.72, 0.74, 0.92 }, skin = 1, brow = 4, hair = "LowTwins", hairDye = 6 },
	reeve = { face = "Gentle", skin = 2, brow = 5, hair = "Balding", hairDye = 11, beard = "Full", beardDye = 11 },
	holt = { face = "Stern", skin = 1, brow = 5, hair = "Chignon", hairDye = 10 },
	holt_hearthholm = { face = "Stern", skin = 1, brow = 5, hair = "Chignon", hairDye = 10 },
	venn = { face = "Sleepless", skin = 3, brow = 3, hair = "Crew", hairDye = 8, beard = "Boxed", beardDye = 8 },
	pell = { face = "Wary", skin = 1, brow = 3, hair = "Pixie", hairDye = 5 },
	corwen = { face = "Steady", skin = 2, brow = 3, hair = "LowTied", hairDye = 8, beard = "Stubble", beardDye = 8 },
	cleric = { face = "Weary", shirt = Color3.fromRGB(150, 180, 214), skin = 4, brow = 5, hair = "Balding", hairDye = 11, beard = "Full", beardDye = 11 },
	tolliver = { face = "Gentle", skin = 2, brow = 5, hair = "Balding", hairDye = 10, beard = "Chops", beardDye = 10 },
	gunnhild = { face = "Gentle", marks = false, shirt = Color3.fromRGB(176, 124, 82), skin = 1, brow = 1, hair = "CrownBraid", hairDye = 5, goggles = 34 },
	orrin = { face = "Steady", skin = 2, brow = 2, hair = "Balding", hairDye = 3, beard = "Full", beardDye = 3 },
	haggler = { face = "Bright", parts = { 1, 0 }, skin = 2, brow = 4, hair = "LowTied", hairDye = 8, beard = "Boxed", beardDye = 8 },
	hesper = { face = "Bright", shirt = Color3.fromRGB(150, 178, 164), skin = 3, brow = 3, hair = "Chignon", hairDye = 5 },
	corvin = { face = "Hooded", shirt = Color3.fromRGB(112, 116, 134), skin = 1, brow = 5, hair = "SlickBack", hairDye = 11, tone = Color3.fromRGB(169, 184, 168) },
	ysolde = { face = "Keen", skin = 4, brow = 2, hair = "LowTied", hairDye = 2 },
	nim = { face = "Wary", shirt = Color3.fromRGB(164, 138, 166), skin = 1, brow = 1, hair = "Tousled", hairDye = 3 },
	soulful = { face = "Gentle", skin = 1, brow = 5, hair = "SidePart", hairDye = 10, beard = "Stubble", beardDye = 10, tone = Color3.fromRGB(163, 176, 154) },
	sorter = { face = "Steady", skin = 1, brow = 5, hair = false, hairDye = 10, tone = Color3.fromRGB(154, 163, 156) },
	luprecal = { face = "Eclipse", skin = 1, brow = 5, hair = "LongStraight", hairDye = 11, tone = Color3.fromRGB(180, 194, 178) },
}

-- Trousers of ordinary people. The outfit brings the quilted hose, whose stitched squares made half the world look dressed by one tailor:
-- everybody in one of these outfits without trousers of their own gets plain cloth instead, always the same for the same person: one of the first
-- `common` of the list. who = chosen by hand (a number of the list), in any outfit, so that people who stand side by side differ.
local plain = {
	common = 8,
	outfits = { villager = true, villager_c = true, child = true, shrine = true, sister = true, scholar = true, tavern = true, innkeeper = true, kairos_clerk = true, asthopholean = true },
	legs = {
		{ legs = "PlainWool", legsDye = Color3.fromHex("7a6248") }, -- walnut
		{ legs = "PlainCanvas", legsDye = Color3.fromHex("5c6874") }, -- slate
		{ legs = "BelethLegwraps" }, -- brown wool
		{ legs = "PlainLinen", legsDye = Color3.fromHex("a08c6a") }, -- oat
		{ legs = "PlainCord", legsDye = Color3.fromHex("66704e") }, -- moss
		{ legs = "ViaticBreeches", legsDye = Color3.fromHex("e8dcc8") }, -- ochre
		{ legs = "PlainWool", legsDye = Color3.fromHex("7c5650") }, -- faded madder
		{ legs = "AshLegBindings" }, -- grey, bound
		{ legs = "LeatherBreeches", legsDye = Color3.fromHex("6e5238") }, -- tanned hide
		{ legs = "LeatherBreeches", legsDye = Color3.fromHex("8a4e38") }, -- red hide
	},
	who = {
		au_sweeper = 3, au_cask_1 = 9, au_cask_2 = 4, au_baker = 5, au_mapmaker = 7, au_trader = 8,
		as_weigher = 7, as_fitter = 10, as_buyer = 4, as_washer = 5, as_market = 2, as_terrace = 3, as_student = 8,
		bay_elder = 1, bay_mender = 5, bay_youth = 6, bay_child_1 = 4, bay_child_2 = 7,
		hh_villager_1 = 3, hh_villager_2 = 1, hh_stall = 9, hh_farmhand = 5, hh_talker_1 = 7, hh_talker_2 = 2, hh_child_2 = 6, hh_carrier = 10, hh_waller = 8,
		gp_carter = 1, rw_mason = 8, rw_coinlayer = 2, tr_carter = 10, tr_trader = 3, tr_singer = 4, goods_drover = 9, hay_drover = 5,
		br_hopper_2 = 5, br_market = 7, br_drinker = 8, br_maltster = 4, ve_picker_2 = 4, ve_cooper = 9, ve_seller = 7, se_docker_2 = 8,
		wo_warner = 1, fi_shepherd = 4, ww_beekeeper = 5,
	},
}

return { outfits = outfits, notes = notes, gear = gear, people = people, drawn = drawn, spare = spare, plain = plain }
