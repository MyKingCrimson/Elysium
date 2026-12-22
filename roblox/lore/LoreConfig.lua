--!strict
-- Purpose: every number and switch of the lore systems: NPCs, talking, quests, standing (reputation), rewards, barks.
-- Dependencies: none. Lives in ReplicatedStorage.Lore; the server and the client read the same table.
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
	ContinueText = "Continue",
	LeaveText = "Leave",
	NothingToSay = "%s has nothing to say to you now.", -- interface voice, when no node applies
}

-- NPCs in the world ------------------------------------------------------------------------------------------
C.Npc = {
	Folder = "LoreNpcs", -- Workspace folder of spawned NPCs (ModelStreamingMode Atomic per model)
	SpawnPerTick = 2, -- NPC rigs built per tick at start-up (each costs a description load)
	TickSeconds = 0.4,
	GroundRayUp = 12, -- studs above the planned spot the ground ray starts (low: the Hearthholm marker sits under the Rise's overhang)
	GroundRayDown = 120,
	NameplateRange = 28, -- studs: name and role shown above the head within this distance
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

-- Walk-past barks (client) ----------------------------------------------------------------------------------------
C.Idle = {
	-- NPC idles reuse the movement layer (ReplicatedStorage.Locomotion: breathing, weight shifts, a wandering look)
	Range = 70, -- studs from the camera: no NPC is posed beyond this
	Max = 12, -- at most this many NPCs posed at once (the nearest)
	RefreshSeconds = 0.5, -- how often the nearest set is picked again (a throttled Heartbeat; no Scheduler exists)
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

return C
