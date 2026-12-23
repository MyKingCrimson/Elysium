--!strict
-- Purpose: what every kind of NPC wears, as equipment tables of real EquipmentData item ids (slot -> item id).
-- Dependencies: none (pure data). NpcService dresses rigs with ArmorVisuals.apply, exactly like players, so the
-- drawn underarmour (BodyCloth), the armour meshes (ItemModels) and the cloth drapes (ClothWear) all apply.
-- Public API: returns { outfits = { [outfitId] = { [slotId] = itemId } }, notes = { [outfitId] = string },
--   gear = { [spawn or foe id] = { { model = ItemModels name, part = rig part, skirt? } } },
--   people = { [spawn or foe id] = { face, shirt?, parts? } } }.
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
type Piece = { model: string, part: string, skirt: boolean?, apron: boolean? } -- skirt: long cloth, see Locomotion.skirt; apron: stiff cloth over the thighs, only shortens the steps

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
	as_aesir = worn({ { model = "NpcHaggler", part = "UpperTorso" }, { model = "NpcHagglerKilt", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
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
}

-- How one named person looks beyond the outfit: a face (RaceBodies face style, over the one the server would roll),
-- shirt = the dye of the drawn shirt, so nobody stands in the player's own starter linen; parts = people parts (0 = without),
-- marks = false: without their people's markings. Who has pieces of their own (gear) always gets the standard torso.
-- skin, brow, hairDye, beardDye = indices of RaceLookData skins and brows, and HairData.Dyes; hair = a HairData style, false = bald.
-- goggles = degrees the forge goggles are pushed up, onto the brow.
-- tone = a skin no people has (the dead of Kairos), painted over the body; skin is then only the nearest one.
export type Person = {
	face: string, shirt: Color3?, parts: { number }?, marks: boolean?, skin: number?, brow: number?, tone: Color3?,
	hair: any, hairDye: number?, beard: string?, beardDye: number?, goggles: number?,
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
	nell = { face = "Bright", skin = 1, brow = 4, hair = "LowTwins", hairDye = 6 },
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

return { outfits = outfits, notes = notes, gear = gear, people = people }
