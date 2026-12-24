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
	{ id = "harl_band", quest = "road_remembers", name = "Harl", place = "gilded_path.worn_stretch", outfit = "highwayman",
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
