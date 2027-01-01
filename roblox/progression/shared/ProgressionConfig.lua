--!strict
-- Purpose: every number of Combat Rating, stats, cards, abilities, jobs and respec. Change balance here, nowhere else.
-- Dependencies: none.
-- Public API: a plain table (see the sections below).

local C = {}

---------------------------------------------------------------------------
-- SAVES
-- The main game and older copies save in "ElysiumProfiles_v1" and cannot read a version 2 save. This file never opens that
-- store. The day the system goes into the main game: set Store to "ElysiumProfiles_v1" THERE. Every save is then converted
-- when it is loaded, and the old one is kept once under the player's key + "_v1".
---------------------------------------------------------------------------
C.Save = { Store = "ElysiumProfiles_Playtest_v2" }

---------------------------------------------------------------------------
-- STATS
---------------------------------------------------------------------------
C.Stats = {
	Order = { "Light", "Medium", "Heavy", "Ranged", "Strength", "Dexterity", "Endurance", "Vigor", "Attunement", "Intelligence", "Willpower" },
	Groups = {
		{ name = "Weapons", stats = { "Light", "Medium", "Heavy", "Ranged" } },
		{ name = "Body", stats = { "Strength", "Dexterity", "Endurance", "Vigor" } },
		{ name = "Mind", stats = { "Attunement", "Intelligence", "Willpower" } },
	},
	-- names other scripts used before this system: they keep working
	Alias = { Magic = "Attunement" },
	Text = {
		Light = "Light weapons deal more damage.",
		Medium = "Medium weapons deal more damage.",
		Heavy = "Heavy weapons deal more damage.",
		Ranged = "Bows deal more damage.",
		Strength = "Heavy and medium weapons hit harder, and you carry more.",
		Dexterity = "Light and medium weapons hit harder, and you run a little faster.",
		Endurance = "More stamina, and you hold your ground.",
		Vigor = "More health, and you carry a little more.",
		Attunement = "Your spells are stronger.",
		Intelligence = "More mana, and it returns faster.",
		Willpower = "It does not say.",
	},
	Soft = 75, -- points above this cost 2 each
	Cap = 100, -- one stat, and only one, may go past this (devotion); points above it cost 3
	Devoted = 150,
	DevotionLimit = 50, -- once devoted, cards asking for more than this in another stat fall asleep
	Marks = { 25, 50, 75, 100, 125 }, -- passing one puts its new cards in the next hand
	-- per point: percent, or units for Health / Stamina / Mana (the bases are 100)
	Per = {
		Class = 0.3, Main = 0.3, Half = 0.15, -- weapon class, its stat, and the two halves of a medium weapon
		FistStrength = 0.36, FistDexterity = 0.24,
		Spell = 0.9, SpellMetal = 0.6, SpellEffect = 0.45, -- spell damage; the magic share of a silver blade; heals and shields
		Health = 0.4, Stamina = 0.5, Mana = 1, ManaReturn = 0.5,
		Carry = 0.25, Run = 0.04, Resist = 0.3,
	},
	Base = { Health = 100, Stamina = 100, Mana = 100 },
	PvPDamage = 0.5, -- damage from stats and cards counts this much against players
	-- who fights with what: weapon class -> the stats that carry its second half
	Support = { Light = { Dexterity = 0.3 }, Medium = { Strength = 0.15, Dexterity = 0.15 }, Heavy = { Strength = 0.3 }, Ranged = { Dexterity = 0.3 } },
}

---------------------------------------------------------------------------
-- COMBAT RATING
-- Time to a rating (design): hours = Linear * (CR - 1) + Square * (CR - 1)^2, so 4.4 h to 50 and 25 h to 150.
-- XP a rating needs = those hours x what a fighter of that rating earns in an hour (XPPerHour, a model:
-- 12 damage per second for 40 % of the hour at 0.4 XP per damage, on creatures worth more as they get harder).
---------------------------------------------------------------------------
C.Rating = {
	Max = 150,
	Hours = { Linear = 0.0517, Square = 0.000783 },
	XPPerHour = { Base = 7000, PerLevel = 200, Max = 19000 },
	StartPoints = 15,
	FreePoints = 1, UsePoints = 2, -- a level gives one point to place and two to what you fought with
	HeldMost = 2, -- waits when everything you used is locked
	CreatureScale = 2 / 3, -- creature levels run to about 100, Combat Rating to 150
	Echo = { From = 75, Bonus = 0.25, Most = 4 }, -- a lost character of this rating speeds up the next ones
}

-- What a deed is worth to the stat behind it. It only decides where the two points go, never how fast you level.
C.Use = {
	Class = 1, Heavy = 0.6, Light = 0.5, -- per XP of a hit: the weapon class, then Strength (heavy blows) or Dexterity (light ones)
	Spell = 1, Taken = 0.4, Stamina = 0.14, Mana = 0.2, -- per XP of a spell; per health lost, stamina and mana spent
	Dodge = 3, GuardBreak = 6, LastQuarter = 0.4, -- a dodge, a guard broken, per health of a foe beaten while under a quarter health
	InFight = 12, -- seconds after trading blows with an enemy of the world that count as a fight
}

---------------------------------------------------------------------------
-- PERK CARDS
---------------------------------------------------------------------------
C.Perks = {
	-- a hand every 5 ratings to 50, then every 10
	Every = 5, Until = 50, Then = 10,
	Hand = 3, FourthAt = 30, FifthAt = 75, -- Willpower
	Weight = { Common = 10, Rare = 7, Legendary = 2 },
	Legendaries = 2,
	FreezeFrom = 20,
	BurnFrom = 40, Burns = 3, MoreBurns = 3, -- the second three come with the fifth card
	Pick = { 75, 150 }, -- at these ratings one hand may be answered with any card you qualify for
	MarkWithin = 3, -- a marked card comes within this many hands once you qualify
	JobMarks = { 25, 50, 75, 93 },
	-- small stat bonuses: how much of each one point buys, and the most points of one kind
	Point = { Health = 1, Stamina = 2, Mana = 4, Poise = 2, Carry = 2, Light = 1, Medium = 1, Heavy = 1, Ranged = 1, Spell = 1, Resist = 2, Healing = 2, StaminaReturn = 2, ManaReturn = 2 },
	PointsMost = 15,
	-- cards whose main effect works in a fight already (their small bonus always does)
	ManaSooner = 0.3, -- Clear Mind, seconds
	WalkItOff = 0.5, TravellersPack = 1.1, DeepLungs = 1.5, IronMantle = 1, BareChest = 15, -- wounds close in half the time, load before you slow down, breath, poise for each piece of plate and without a chestpiece
	Weathered = 0.5, PreyMost = 10,
	Sight = { fill = 0.86, tag = 60, most = 12, step = 0.35, steps = 48, stepSize = 0.7, tone = "rbxasset://sounds/electronicpingshort.wav", volume = 0.18, speed = 0.5, hearEvery = 2.5, hearFar = 40 }, -- what CardClient draws: outlines, names, footprints; the tone of Canary
	OnClient = { "KeepTheSpeed", "SecondHandhold", "TwiceInTheAir", "CloakOnTheWind", "LookTwice", "FalseSeal", "SwimInIron", "SmithsEye", "NightEyes", "LongerLight", "LoyalHorse" }, -- published as Card<id>: the player's own movement asks for them
	Move = { keep = 3, reach = 2, dashes = 1, cloak = 3 }, -- seconds a speed is kept, studs a ledge may be missed by, dashes more, seconds a cloak carries
	LightPurse = { under = 100, more = 1.1, less = 0.95 }, -- combat XP by the gold carried
	-- cards you use yourself, with the card key (CardKeyClient, CardDeeds). wait: seconds until the next time
	Key = "Tab", Pad = "ButtonY", PadNext = "DPadRight", -- by place on the keyboard; on a pad together with the left trigger
	Keyed = {
		PepperInTheEyes = { wait = 30 },
		ComeBackHere = { wait = 0 }, PocketFullOfKnives = { wait = 0.5 }, ShieldThrow = { wait = 12 }, LivingShield = { wait = 25 }, HookAndBlade = { wait = 20 }, RopeAndRider = { wait = 20 },
		LeaveItHanging = { wait = 0 }, BorrowedSpell = { wait = 40 }, TwoHandsOneSeal = { wait = 0 }, SayItAloud = { wait = 120 }, CleanSlate = { wait = 30 }, OldFriend = { wait = 0 },
		SmokeFlower = { wait = 40 }, FireWater = { wait = 30 }, GoodSnare = { wait = 0 }, TheLongHunt = { wait = 180 }, TheCloakStays = { wait = 45 }, TheKindestTheft = { wait = 0 },
		TheCalm = { wait = 90 }, RingOfRoots = { wait = 60 }, HarvestHome = { wait = 180 }, MoonOnAHook = { wait = 60 }, Counterweight = { wait = 45 },
		SafetyLine = { wait = 120 },
		CampHammer = { wait = 5 }, BorrowedEdge = { wait = 10 }, TrophyOnTheWall = { wait = 2 }, Hothouse = { wait = 2 }, Banner = { wait = 120 }, TheTableIsSet = { wait = 5 },
		BattleCry = { wait = 45 }, PointThemOut = { wait = 60 }, UpYouGo = { wait = 8 }, Patchwork = { wait = 30 },
	} :: { [string]: { wait: number } },
	Working = {
		QuickHands = true, QuickerStill = true, ComeBackHere = true, PocketFullOfKnives = true, PommelStrike = true, PastTheLimit = true, DragTheIron = true, LeaveItHanging = true,
		BeltGrab = true, SendThemBack = true, LivingShield = true, HookAndBlade = true, SoftFeet = true, FalseSeal = true, CleanSlate = true, TurnThePage = true, BiteTheTongue = true,
		SayItAloud = true, LookTwice = true, UnderTheGuard = true, TheKnifeSaysIt = true, FallingStar = true, FullLoad = true, RopeAndRider = true, BorrowedSpell = true,
		ShieldThrow = true, LanceArm = true, TurnWithIt = true, OldFriend = true, LateMedicine = true, SmokeFlower = true, FireWater = true, GoodSnare = true,
		TheLongHunt = true, TheCloakStays = true, TheKindestTheft = true, TwoHandsOneSeal = true, TheCalm = true, RingOfRoots = true, HarvestHome = true, MoonOnAHook = true, Counterweight = true,
		NeverAlone = true, BadCompany = true, LastOneUp = true, LoneWolf = true, BattleCry = true, PointThemOut = true, TradingPlaces = true, BehindYou = true, SharedBurden = true, InOneVoice = true, UpYouGo = true,
		CutToFit = true, TwiceFolded = true, FreshFromTheFire = true, RingingSteel = true, SmithsEye = true, LooseRivet = true, BackToTheFire = true, Patchwork = true, HiddenPocket = true, HammerAndAnvil = true, -- GearService, GearCards
		Braced = true, QuietCasting = true, ShortRest = true, WarmCompany = true, Crawl = true, SameWind = true, LieLow = true, QuietPlate = true, QuietRoom = true, -- StanceService, CardEffects
		NoNameForIt = true, HardStareBack = true, SteadyCompany = true, EyesFront = true, NightEyes = true, -- FearService
		LongRoad = true, RunnersHeart = true, TheRoadRemembers = true, ClimbersArms = true, TuckAndRoll = true, ArrowHabit = true, -- StaminaService
		BroadBack = true, WhereTheyFell = true, ReadTheBeast = true, Lecture = true, MinersArm = true, LongerLight = true,
		LoyalHorse = true, Needlework = true, WindUp = true, LetThemFlinch = true, TowerAndGate = true, FollowTheWeight = true, HalfSword = true, DustCloud = true, SlipAway = true, Gone = true, -- FootworkCards
		WarmHands = true, CampHammer = true, BorrowedEdge = true, TrophyOnTheWall = true, Hothouse = true, Banner = true, TheTableIsSet = true, -- CampService
		SmallAppetite = true, IronStomach = true, MeatEater = true, SecondHelping = true, CompanyTable = true, WellSalted = true, GoodMorning = true, BoneBroth = true, -- CookService
		PetalsInThePot = true, PackedLunch = true, TasteItFirst = true, PepperInTheEyes = true, LongTable = true, YouAreWhatYouAte = true,
		SafetyLine = true, FirstAboard = true, SingThemOn = true, UsedToTheDeep = true, SwimInIron = true, WhereItSank = true,
		ToughStart = true, Finisher = true, Grudge = true, LastCrack = true, KnuckleTap = true, Hamstring = true, DrawnIsStruck = true, BleedingEdge = true,
		CloseQuarters = true, OffBalance = true, SevenSmallWounds = true, HeldBack = true, NowhereToRun = true, WideBerth = true, ChangeOfMind = true, SteelRhythm = true,
		TheBind = true, SameAgain = true, OldAcquaintance = true, Riposte = true, AnswerInKind = true, ChangeOfStance = true, LeanOnIt = true, TreeFeller = true,
		Momentum = true, Shieldbreaker = true, SplitTheShield = true, Grip = true, HeavyHitter = true, CrushingWeight = true, ShoulderFirst = true, Untouched = true,
		FreeStep = true, Rooted = true, ThreeStepsBack = true, SecondWind = true, ThirdWind = true, QuickRecovery = true, EmptyLungs = true, NotYet = true,
		MovingWall = true, BloodUp = true, PaidBack = true, SecondBreath = true, Clotting = true, LongGoodbye = true, ClearMind = true, HoldFast = true,
		Unmoved = true, StillUnmoved = true, Again = true, OnlyPushed = true, Spellblade = true, WeightOfTheSwing = true, Duellist = true, WardensStance = true,
		DancingGuard = true, BaitTaken = true, GlassEdge = true, LightPurse = true, NoGuard = true, AllIn = true, SlowToAnger = true, ColdShoulder = true,
		BackOnYourFeet = true, KipUp = true, WrongBeat = true, LastWord = true, WaitForIt = true, NeverRushed = true, ThreeGoodCuts = true, BellRinger = true,
		SlowBlood = true, WhatTheTideOwes = true, HeartOfTheMountain = true, ItSaidNo = true, FractureLine = true, TearFree = true, IronMantle = true, BareChest = true,
		SteadyLight = true, CleanLight = true, Kindling = true, Undertow = true, OffYourFeet = true, SpreadingFire = true, StruckTwice = true, FireWithFire = true,
		BorrowTheRain = true, GlassShield = true, UnfinishedSign = true, SecondSignature = true, RingOfSigns = true, RunningOver = true, TrainOfThought = true, WalkingWord = true,
		PayInRed = true, Overdraw = true, OneSong = true, BurningLow = true, ShorterBreath = true, CutTheWord = true, LightningInTheHeel = true, BurnItShut = true,
		WalkItOff = true, TravellersPack = true, DeepLungs = true,
		FieldDressing = true, SteadyHands = true, BeneathYou = true, ThickSkin = true, ScarTissue = true, StubbornBones = true, Weathered = true, LoudHeart = true,
		StareItDown = true, FieldButcher = true, KnowYourPrey = true, WarmShapes = true, OffTheWall = true, EmptySaddle = true, KeepTheSpeed = true, SecondHandhold = true,
		TwiceInTheAir = true, CloakOnTheWind = true, TheMeasure = true, QuickSwap = true, LetItFall = true, Aftershock = true, RedIron = true, StoneSense = true,
		StrikeTheSeam = true, Canary = true, BattleReader = true, LongGame = true, MarginNotes = true, ToldYouSo = true, RedThread = true, FollowTheRed = true,
	} :: { [string]: boolean },
}

---------------------------------------------------------------------------
-- ABILITIES
---------------------------------------------------------------------------
C.Abilities = {
	First = 2, Every = 12, Last = 144, -- draws at Combat Rating 2, then 12, 24 ... 144
	Hand = 3, FirstAsks = 5, -- the first hand ignores requirements up to this
	SecondSchool = 60, -- Attunement
	LevelEvery = 20, Levels = 5,
	Schools = { Fire = true, Storm = true, Sea = true, Holy = true, Blood = true, Nature = true, Death = true, Force = true, Ash = true },
	Open = { Mend = true }, -- taught to every school
	Slots = { "CU", "CU", "CU", "M", "S", "CUMS" },
	SlotNames = { "Combat", "Combat", "Combat", "Movement", "Support", "Any" },
	KindNames = { C = "Combat", M = "Movement", S = "Support", U = "Special" },
	Castable = {} :: { [string]: boolean }, -- abilities that can already be used (filled below)
	Cast = { -- seconds and studs unless it says otherwise
		Least = 0.3, Full = 0.9, HoldFor = 2, Perfect = 0.12, PerfectSaves = 0.25, -- a spell: earliest release, fully charged, how long it can be kept, releasing on the ring
		SetBack = 0.3, DropCost = 10, -- a light hit; the stamina it costs to give up a charge
		ChargeWalk = 0.7, SignWalk = 0.5, BlowWalk = 0.4, -- shares of walk speed
		WaitSpell = 1.2, WaitBlow = 0.35, -- how long a key pressed during a swing or a dodge is kept
		ParryFrames = 10, ParryFramesNext = 8, -- agreed with the combat thread: 0.17 s, and 0.13 s for the later blows of one ability
		Near = 12, ReachSpeed = 20, LongerMost = 0.5, BackAfter = 0.6, -- a parried caster this near is held until the parrier can reach them; from further away a thrown spell flies back
		Stay = 0.25, MissedGrab = 0.8, GrabAgain = 8, StaggerPoise = 22,
		Aim = 0.7, Body = 1.5, Tall = 8, Follow = 1.25, -- how straight you must look (dot), a body's radius, height of what hits around a point, how far past its range a thrown thing still arrives (factor)
		FriendAfter = 30, Remember = 12, PerLevel = 0.08, GodlessTakes = 0.8,
		Shields = { Gladius = true, Hoplite = true, VikingAxe = true }, -- weapons whose guard is a shield
		Cards = { -- what perk cards do to spells
			OffYourFeet = 0.5, Undertow = 6, UnfinishedSign = { within = 4, less = 0.3 }, SecondSignature = 0.15, BorrowTheRain = 0.15, RingOfSigns = { most = 5, each = 0.04 },
			GlassShield = { damage = 10, studs = 8 }, RunningOver = 10, TrainOfThought = 20, PayInRed = { below = 0.4, health = 5 }, Overdraw = 2, -- mana for one health
			OneSong = { cost = 0.4, cooldown = 0.3 }, BurningLow = { more = 0.15, less = 0.05 }, ShorterBreath = 1, CutTheWord = 3,
			LightningInTheHeel = { within = 3, damage = 8, studs = 3 }, BurnItShut = 5,
		},
		ShowRange = 160, MostZones = 40, Slowly = 0.1, Requests = 12, RequestsPerSecond = 8,
	},
	Keys = { "Z", "V", "G", "LeftAlt", "X", "U" }, -- by place on the keyboard (C slides, Y throws the hook). X stays Mend while the support slot is empty
	Pads = { "ButtonX", "ButtonB", "ButtonR1", "ButtonA", "ButtonR3", "ButtonL1" }, -- together with the left trigger; R3 alone
	PadNames = { "LT X", "LT B", "LT RB", "LT A", "R3", "LT LB" },
}

---------------------------------------------------------------------------
-- JOBS (shared by all characters of a player)
---------------------------------------------------------------------------
C.Jobs = {
	Live = { Mining = true, Smithing = true, Hunting = true, Crafting = true, Alchemy = true, Sailing = true, Cooking = true }, -- the jobs that give XP today; only their cards are in the deck
	Max = 100,
	Echoes = 4,
	-- the job perks that do something today (JobPerkService); the screens say "Comes later" on every other one
	Working = {
		["Good Basket"] = true, ["Follow the Vein"] = true, ["First Light"] = true,
		["Warm Hammer"] = true, ["Full Furnace"] = true, ["Coal Saver"] = true, ["Steady Grade"] = true,
		["Nothing Wasted"] = true, ["Light Bundle"] = true,
		["Many Hands"] = true, ["Never Empty"] = true,
		["Tool Maker"] = true, ["Signature"] = true, ["Nothing Lost"] = true, ["Straight Seam"] = true, ["Made to Measure"] = true, -- GearService
		["Gentle Fingers"] = true, ["Regrowth"] = true, ["Garden of One"] = true,
		["Trim Sails"] = true, ["Good Pay"] = true, ["Slow Breath"] = true, ["Sharp Glass"] = true, ["Lift Bag"] = true, ["Pearl Hand"] = true, ["Wreck Rights"] = true,
		["One Pot"] = true, ["Any Fire"] = true, ["Smoke House"] = true, ["Leftovers"] = true, ["Never Burnt"] = true, ["Home Fire"] = true, -- CookService, CampService
	},
	OnClient = { ["Sharp Glass"] = { "SharpGlass", "SharpGlass" }, ["Good Pay"] = { "GoodPay", "GoodPay" } }, -- published as a player attribute with a number of Sailing below: the player's own screen asks
	Sailing = { -- SailingJob. XP is meant to reach level 100 in about 80 hours
		Ships = { 1, 15, 35, 55, 75 }, Depths = { 1, 20, 45, 70 }, -- the levels from which a ship of that tier, or water that deep, teaches its full worth
		Voyage = { 0.12, 0.25, 0.55, 1.05, 2.4 }, -- XP for each stud between two piers, by the ship's tier
		VoyageFrom = 1500, Rough = 0.5, Serve = 30, -- studs; deep water and night add up to this share; seconds aboard before a hand has a part
		Sunk = { 400, 1500, 5000, 10000, 18000 }, Beast = { 1500, 4000, 9000, 16000, 25000 }, -- a ship sunk, a leviathan slain
		Again = 0.75, Least = 0.2, Rest = 7200, -- the same class pays this share less each time, never under Least, until Rest seconds without one
		Finds = { 120, 450, 1200, 2600 }, Page = 300, -- one find, by depth; a new harbour or a new sea
		TrimSails = 1.1, GoodPay = 0.8, SlowBreath = 1.15, SharpGlass = 1.25,
		LiftBag = { weight = 6, full = 0.9 }, -- finds this heavy go up by themselves, and everything that floats once the pack is this full
		PearlHand = { chance = 1 / 8, shells = { clam = "SeaPearl", dark_clam = "BlackPearl" } },
		SingThemOn = 0.6, FirstAboard = { time = 6, less = 0.1, every = 20 }, Rope = 60, UsedToTheDeep = 1.3, WhereItSank = 300,
		Look = 5, LookEvery = 5, -- seconds between two looks for wrecks (a swimmer), beats between two (a ship)
		Wrecks = { iron = true, oak = true, copper = true, cask = true, bell = true, chest = true }, -- a site with one of these is a wreck
		MarkFor = 1200, MarkNear = 60, -- seconds the mark of Wreck Rights stays, studs at which it goes
	},
	Day = 86400, -- seconds in "once a day"; a day starts at midnight UTC
	Perks = {
		OreWeight = 0.85, GameWeight = 0.75, MealWeight = 0.5, -- Good Basket; Light Bundle; the card Well Salted
		CritOre = 1, -- Double Strike: ore for each critical hit
		FurnaceTime = 0.7, Coal = 0.25, -- Full Furnace; Coal Saver: chance to get each piece of coal back
		BandagesAtOnce = 5, FreeKinds = { Bandages = true, Bags = true }, -- Many Hands; Never Empty: recipe categories
		PickTwice = 0.2, PickAgain = 2, Regrow = 0.7, -- Gentle Fingers: chance, seconds until it stands again; Regrowth
		SeamReach = 7, SeenVeins = 6, -- Strike the Seam (studs), Stone Sense (outlines at once)
		VeinShown = 90, VeinNear = 14, -- Follow the Vein: seconds the mark stays, studs at which it goes
	},
}

---------------------------------------------------------------------------
-- RESPEC
---------------------------------------------------------------------------
C.Respec = {
	Points = 10, -- given back at a time
	GoldBase = 20, GoldPerRating = 4,
	-- parts tagged with this are the shrines; while the world has none, it works anywhere out of a fight
	ShrineTag = "RespecShrine", Range = 14,
}

-- the same list as AbilityDeeds (tests compare them)
for id in string.gmatch([[
	EmberBolt TongueOfFire BurntPath HotEdge ItFollowsYou Backdraft SwallowFire Kiln NothingLeftToBurn HangingBolt StaticStep ThirdStrike GroundingPin Fork Clap
	EyeOfTheStorm LateVerdict BurstMain Breaker RideTheSwell SaltInTheWound DeepWater SeaWall Squeeze ThreeFathoms TheSeaStandsUp Mend FirstLink StandHere Hoist
	BoundTogether Smite VowOfPeace FourChains PulledApart RedLash CallItBack OpenVein Scab Leash RedMist SharedWound RedRain EveryDrop PetalCut Briar OnTheWind Pollen
	WaitingBud TurnOfTheSeason RingOfPetals ThousandSmallCuts TheWholeMeadow BlackSplinter ComeApart DeadGround NotQuiteHere Rust BorrowedTime Unravel OldWound TheLastBound
	Shove Aegis GatherStones LongStep Heavier Lift StonesThrow ReturnToSender Down MountainOnYourBack GreyTouch CloakOfAsh WhyGoOn Dull WeightOfYears LongSorrow Colourless
	Viper HeelCut CutTheBreath ReverseGrip RoundTheSide EmptySleeve ThroughAndOut RainOfPoints OneThinLine LongThrust WheelCut BeatAside PassingStep HighGuard Moulinet
	HiltAndEdge ChooseYourEnding EveningCut FellingBlow LowSweep NotMoving DragAndRun SplitTheGround GraveDigger GuardCrusher HammerFall WorldSplitter BodyBlow BullRush
	OneTwoBreak RollWithIt Headbutt Haymaker LiverShot ClinchAndKnee IronJaw FlyingKnee HundredFists LightsOut HipThrow AnklePick CatchTheWrist Suplex ChokeHold
	WallMeetsFace SwingRound FromTheTop Piledriver ThrowTheWorld LongChain ZeroDistance CutTheSpell LeaveItIn KickOffTheAir WhereItWillBe ReelIn JustStrength EveryStepCounts
	EverythingIHave Stomp NearestThing WarShout BreakLoose Overpower ShakeTheEarth SideStep CartwheelKick WallSpring SpinningHeel Flicker PlantYourFeet ShoulderCheck Outlast
	RollingStone Shell Unstoppable Grit ReturnTheFavour WalkThroughIt SecondHeart TooStubborn NameTheWeakness SnareSeal CalledShot MirrorLesson StartOver SteelGaze
	SteadyBreath Refuse GetUp HeavyPresence NotYours BladeAndWord ThrownSign FallingMountain Duel BattleMedic CounterTackle FeatherAndStone SmokeAndTeeth
]], "%a+") do C.Abilities.Castable[id] = true end

-- Paper Cuts asks the limbs for a better chance: only where the limb rules that know it are in the place
do
	local ok, limb = pcall(function(): any return (require :: any)((game:GetService("ReplicatedStorage") :: any).LimbData) end)
	if ok and type(limb) == "table" and limb.woundChance then C.Perks.Working.PaperCuts = true end
end

-- groups of players. Two choices of the game's owner: how many, and how much a blow between friends does
C.Groups = {
	Most = 8,
	Share = { two = 0.25, full = 1 }, -- of damage, poise and wounds: this much in a group of two, in even steps up to a group of Most
	Invite = { time = 30, every = 2, again = 20 }, -- seconds an invitation stands, between two invitations, before the same player can be asked again
	Near = 100, -- studs: players this close stand first in the list
}

return C
