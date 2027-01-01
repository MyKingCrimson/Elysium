--!strict
-- Purpose: the things townsfolk hold while they work, eat or carry: which model, on which body part, and how it sits there.
-- Dependencies: none (pure data). The models are MeshParts in ReplicatedStorage.LifePropModels, named as `model`; one that is not
--   in the place leaves the hand empty. Their middle hangs `at` studs (x right, y up, z back) from the middle of the body part.
-- partner = its middle hangs `middle` studs from `at`, and it lies in line with the same place on the one who carries it with them.
-- sway = it hangs there: degrees it swings forward and back with every step, and sideways with every second one.
-- roll = a round thing on the ground in front of them, its axis from left to right: the radius; it turns with their steps.
-- stands = it stands on the ground under them: half its height.
-- clear = how see-through it is.
-- across = held between two hands: `part` is the lower one, this the upper, and it stands `middle[2]` studs further along the line through both.
-- Public API: LifeProps[name] = { model? | box = { size = { x, y, z }, color, glow or wood }, part, at, turn (degrees x, y, z), partner?, middle?, sway?, roll?, stands? }.

export type Prop = { model: string?, box: { size: { number }, color: string, glow: boolean?, wood: boolean? }?, part: string, at: { number }, turn: { number }, partner: boolean?, middle: { number }?, sway: { number }?, roll: number?, stands: number?, clear: number?, across: string? }

local props: { [string]: Prop } = {
	-- LifeCraft says where these are, as with the timber crew's below
	rake = { model = "PropRake", part = "HumanoidRootPart", at = { 0, -0.47, -0.086 }, turn = { 0, 180, 0 } },
	broom = { model = "PropBroom", part = "HumanoidRootPart", at = { 0.05, -0.396, 0 }, turn = { 0, 180, 0 } },
	book = { model = "PropReading", part = "UpperTorso", at = { 0, -0.1, -1.4 }, turn = { 24, 180, 0 } },
	hammer = { model = "PropHammer", part = "HumanoidRootPart", at = { 0, -0.58, 0.09 }, turn = { 0, 180, 0 } },
	mallet = { model = "PropMallet", part = "HumanoidRootPart", at = { 0, -0.36, 0 }, turn = { 0, 180, 0 } },
	iron = { box = { size = { 0.9, 0.14, 0.2 }, color = "ff8a2e", glow = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } }, -- the bar on the anvil: LifeCraft says where
	-- the brewers' paddle and shovel, plain boards: LifeCraft says where the middle of each piece is
	paddle_shaft = { box = { size = { 0.16, 4.3, 0.16 }, color = "8a6a44", wood = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	paddle_blade = { box = { size = { 0.62, 1, 0.12 }, color = "8a6a44", wood = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	shovel_shaft = { box = { size = { 0.16, 3.6, 0.16 }, color = "9a774c", wood = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	shovel_blade = { box = { size = { 0.95, 1.05, 0.12 }, color = "9a774c", wood = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	grain = { box = { size = { 0.8, 0.8, 0.22 }, color = "c9a257" }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } }, -- under the ground while the shovel is empty
	bowl = { model = "PropBowl", part = "RightHand", at = { -0.15, -0.31, -0.38 }, turn = { -84, -37, 12 } },
	trowel = { model = "PropTrowel", part = "HumanoidRootPart", at = { 0, -0.385, -0.045 }, turn = { 0, 180, 0 } },
	coin = { model = "PropCoin", part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	pail = { model = "PropPail", part = "LeftHand", at = { 0, -0.72, 0 }, turn = { 0, 180, 0 } },
	-- two hands hold these: on the chest, so they stay level while the arms move
	basket = { model = "PropShopping", part = "UpperTorso", at = { 0, -0.15, -1.45 }, turn = { 0, 180, 0 } },
	grapes = { model = "PropGrapes", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 180, 0 } },
	catch = { model = "PropCatch", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 180, 0 } },
	pole = { model = "PropPole", part = "UpperTorso", at = { 0.98, 0.9, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, 0, 2.33 } }, -- on the right shoulder
	tub = { model = "PropTub", part = "UpperTorso", at = { 0.98, 0.9, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, -1.3, 3.2 }, sway = { 5, 3 } }, -- the fish, hung in the middle of the pole
	barrel = { model = "PropBarrel", part = "HumanoidRootPart", at = { 0, 0, -2.3 }, turn = { 0, 0, 0 }, roll = 0.98 },
	-- The coin road in Auramvale. `at` is the middle of the mesh, `turn` holds the half turn that undoes how Studio lands these files
	street_broom = { model = "PropStreetBroom", part = "UpperTorso", at = { -0.734, -0.693, -1.405 }, turn = { -169, 0.3, -129.5 } },
	tray = { model = "PropTray", part = "UpperTorso", at = { 0, -0.13, -1.128 }, turn = { 177, 0, 180 } },
	roll = { model = "PropClothRoll", part = "UpperTorso", at = { 0, -0.525, -1.454 }, turn = { -176, 0, 180 } },
	slate = { model = "PropSlate", part = "UpperTorso", at = { -0.67, 0.6, -1.27 }, turn = { 166, 0, 180 } },
	chalk = { model = "PropChalk", part = "RightHand", at = { 0, -0.42, -0.1 }, turn = { 0, 0, 0 } },
	watch_staff = { model = "PropWatchStaff", part = "UpperTorso", at = { 1.55, -0.13, -1.25 }, turn = { 0, 180, 0 } }, -- its foot a hair off the paving
	shutter_pole = { model = "PropShutterPole", part = "RightHand", at = { 0, 0, 0 }, turn = { 0, 0, 0 }, across = "LeftHand", middle = { 0, 0.575, 0 } },
	cask_pole = { model = "PropPole", part = "UpperTorso", at = { 1.35, 0.86, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, 0, 2.45 } },
	cask = { model = "PropSlungCask", part = "UpperTorso", at = { 1.35, 0.86, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, -1.102, 3.05 }, sway = { 2, 3 } },
	stool = { model = "PropStool", part = "HumanoidRootPart", at = { 0, 0, 0.05 }, turn = { 0, 180, 0 }, stands = 0.7 }, -- as high as LoreUiConfig.Life.SeatHeight
	-- A net on a rope (LifeFx.haul) is in nobody's hand: `at` = from its own zero (the net's knot, the ground under the others) to its middle, `turn` undoes
	-- how Studio lands these files (back to front, as with the hair)
	haul_net = { model = "PropHaulNet", part = "", at = { -0.03, -0.924, -3.03 }, turn = { 0, 180, 0 } },
	haul_rope = { model = "PropHaulRope", part = "", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	haul_coil = { model = "PropHaulCoil", part = "", at = { -0.087, 0.109, 1.015 }, turn = { 0, 180, 0 } },
	haul_post = { model = "PropHaulPost", part = "", at = { 0, 0.95, 0 }, turn = { 0, 180, 0 } },
	haul_track = { model = "PropHaulTrail", part = "", at = { -0.015, 0.028, 0 }, turn = { 0, 180, 0 }, clear = 0.5 },
	haul_fish = { model = "PropHaulFish", part = "", at = { -0.064, 0, 0 }, turn = { 0, 180, 0 } },
	-- The timber crew's tools: LifeActs says where they are (hands), `at` = from their own zero to their middle, `turn` as with the net
	cross_saw = { model = "PropCrossSaw", part = "HumanoidRootPart", at = { 0, 0.1, 0 }, turn = { 0, 180, 0 } },
	bark_iron = { model = "PropBarkIron", part = "HumanoidRootPart", at = { 0, 0.035, 0 }, turn = { 0, 180, 0 } },
	hook_pole = { model = "PropHookPole", part = "HumanoidRootPart", at = { 0, -0.209, -0.482 }, turn = { 0, 180, 0 } },
	raft_pole = { model = "PropRaftPole", part = "HumanoidRootPart", at = { -0.005, -0.499, 0.094 }, turn = { 0, 180, 0 } },
	mark_hammer = { model = "PropMarkHammer", part = "HumanoidRootPart", at = { 0.005, 0.249, 0.04 }, turn = { 0, 180, 0 } },
	camp_ladle = { model = "PropCampLadle", part = "HumanoidRootPart", at = { 0.007, -0.325, -0.25 }, turn = { 0, 180, 0 } },
	camp_bowl = { model = "PropCampBowl", part = "HumanoidRootPart", at = { 0.009, -0.02, 0 }, turn = { 0, 180, 0 } },
	bark_strip = { model = "PropBarkStrip", part = "", at = { 0.42, 0.534, 0 }, turn = { 0, 180, 0 } },
	cook_pot = { model = "PropCookPot", part = "", at = { 0, -0.839, 0 }, turn = { 0, 180, 0 } }, -- its zero: the middle of the soup
	log_mark = { model = "PropLogMark", part = "", at = { 0, 0.016, 0 }, turn = { 0, 180, 0 } },
	-- Astorre's square: the same way as the timber crew's
	scale_grip = { model = "PropScaleGrip", part = "HumanoidRootPart", at = { 0, -0.3, 0 }, turn = { 0, 180, 0 } },
	scale_beam = { model = "PropScaleBeam", part = "HumanoidRootPart", at = { 0, -0.15, -0.01 }, turn = { 0, 180, 0 } },
	scale_pan_w = { model = "PropScalePanW", part = "HumanoidRootPart", at = { 0, -0.53, 0 }, turn = { 0, 180, 0 } },
	scale_pan_o = { model = "PropScalePanO", part = "HumanoidRootPart", at = { 0, -0.55, 0 }, turn = { 0, 180, 0 } },
	scale_weight = { model = "PropScaleWeight", part = "HumanoidRootPart", at = { -0.2, -0.79, -0.08 }, turn = { 0, 180, 0 } },
	shoulder_plate = { model = "PropShoulderPlate", part = "HumanoidRootPart", at = { -0.05, 0.03, -0.02 }, turn = { 0, 180, 0 } },
	measure_ribbon = { model = "PropMeasureRibbon", part = "HumanoidRootPart", at = { 0, -0.5, 0.01 }, turn = { 0, 180, 0 } },
	ticket_board = { model = "PropTicketBoard", part = "HumanoidRootPart", at = { 0, 0.72, -0.02 }, turn = { 0, 180, 0 } },
	lift_ticket = { model = "PropLiftTicket", part = "HumanoidRootPart", at = { 0, 0.18, 0 }, turn = { 0, 180, 0 } },
	scrub_brush = { model = "PropScrubBrush", part = "HumanoidRootPart", at = { -0.02, -0.63, 0 }, turn = { 0, 180, 0 } },
	suds_pail = { model = "PropSudsPail", part = "HumanoidRootPart", at = { 0, 0.61, 0 }, turn = { 0, 180, 0 } },
	hand_bell = { model = "PropHandBell", part = "HumanoidRootPart", at = { 0, -0.41, 0 }, turn = { 0, 180, 0 } },
	cloth_rod = { model = "PropClothRod", part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	cloth_piece = { model = "PropClothPiece", part = "HumanoidRootPart", at = { 0, -0.22, 0 }, turn = { 0, 180, 0 } },
	cloth_bolt = { model = "PropClothRoll", part = "HumanoidRootPart", at = { 0, 0, -0.01 }, turn = { 0, 180, 0 } },
	ring_staff = { model = "PropRingStaff", part = "HumanoidRootPart", at = { 0, -0.09, 0 }, turn = { 0, 180, 0 } },
	square_glass = { model = "PropSquareGlass", part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	glass_post = { model = "PropGlassPost", part = "HumanoidRootPart", at = { 0, 1.32, 0 }, turn = { 0, 180, 0 } },
	ward_staff = { model = "PropRingStaff", part = "HumanoidRootPart", at = { 1.87, 0, -0.92 }, turn = { 0, 180, 0 }, stands = 3.13 }, -- upright in a dwarf's fist, its foot on the ground
	-- The woods and fields: the same way as the timber crew's; their FBX files come in the other way round (turn 0 instead of 180)
	wood_stick = { model = "PropWoodStick", part = "HumanoidRootPart", at = { -0.099, -1.211, 0 }, turn = { 0, 0, 0 } },
	wood_rags_a = { model = "PropWoodRagsA", part = "HumanoidRootPart", at = { 0.23, -0.738, -0.104 }, turn = { 0, 0, 0 } },
	wood_rags_b = { model = "PropWoodRagsB", part = "HumanoidRootPart", at = { 0.406, -0.912, -0.097 }, turn = { 0, 0, 0 } },
	crook = { model = "PropCrook", part = "HumanoidRootPart", at = { -0.287, -0.181, 0 }, turn = { 0, 0, 0 } },
	sheaf = { model = "PropSheaf", part = "HumanoidRootPart", at = { -0.002, 0.385, 0.003 }, turn = { 0, 0, 0 } },
	billets = { model = "PropBillets", part = "HumanoidRootPart", at = { 0.019, 0.321, -0.016 }, turn = { 0, 0, 0 } },
	turf = { model = "PropTurf", part = "HumanoidRootPart", at = { 0.008, 0.22, -0.003 }, turn = { 0, 0, 0 } },
	coal_rake = { model = "PropCoalRake", part = "HumanoidRootPart", at = { 0, -0.558, -0.135 }, turn = { 0, 0, 0 } },
	-- The woman with the flowers: `at` = from the middle of the basket's handle, of the bunch's stems, of the shaft
	flower_basket = { model = "PropFlowerBasket", part = "HumanoidRootPart", at = { 0.019, -0.728, -0.09 }, turn = { 0, 0, 0 } },
	empty_basket = { model = "PropEmptyBasket", part = "HumanoidRootPart", at = { 0, -0.728, 0 }, turn = { 0, 0, 0 } },
	posy = { model = "PropPosy", part = "HumanoidRootPart", at = { -0.024, 0.171, 0.011 }, turn = { 0, 0, 0 } },
	spear_ribbon = { model = "PropSpearRibbon", part = "HumanoidRootPart", at = { -0.001, -0.375, -0.042 }, turn = { 0, 0, 0 } },
	flowers = { model = "PropFlowerBasket", part = "LeftHand", at = { 0.09, -0.868, 0.019 }, turn = { 0, -90, 0 } }, -- on the way, along the leg
	flowers_bare = { model = "PropEmptyBasket", part = "LeftHand", at = { 0, -0.868, 0 }, turn = { 0, -90, 0 } },
	smoke_pot = { model = "PropSmokePot", part = "HumanoidRootPart", at = { 0, 0.09, -0.297 }, turn = { 0, 0, 0 } },
	-- Axholm: the drawknife, the paddle and the pine go where LifeCraft says; the others lie between two hands on the chest
	drawknife = { model = "PropDrawknife", part = "HumanoidRootPart", at = { 0, 0, 0.032 }, turn = { 0, 0, 0 } },
	tar_paddle = { model = "PropTarPaddle", part = "HumanoidRootPart", at = { 0, -0.3, 0 }, turn = { 0, 0, 0 } },
	seedling = { model = "PropSeedling", part = "HumanoidRootPart", at = { 0, 0.5, 0 }, turn = { 0, 0, 0 } },
	seedling_held = { model = "PropSeedling", part = "UpperTorso", at = { 0, 0.2, -1.5 }, turn = { 0, 0, 0 } },
	knitting = { model = "PropKnitting", part = "UpperTorso", at = { 0, 0.009, -1.687 }, turn = { 0, 0, 0 } },
	toy_boat = { model = "PropToyBoat", part = "UpperTorso", at = { 0, 0.055, -1.398 }, turn = { 0, 0, 0 } },
	sail_cloth = { model = "PropSailCloth", part = "UpperTorso", at = { 0, -1.595, -1.996 }, turn = { 0, 0, 0 } }, -- from the lap down to the ground, from a seat 1.2 high
	pelt = { model = "PropPelt", part = "UpperTorso", at = { -0.182, -0.235, -1.5 }, turn = { 0, 0, 0 } },
	boat_up = { model = "PropToyBoat", part = "RightHand", at = { 0, -0.605, 0 }, turn = { 180, 0, 0 } }, -- the hull in the raised hand
	ash_staff = { model = "PropAshStaff", part = "UpperTorso", at = { 1.55, -0.57, -1.25 }, turn = { 0, 0, 0 } },
	small_hammer = { model = "PropHammer", part = "RightHand", at = { 0, -0.15, -0.5 }, turn = { -90, 180, 0 } }, -- held near the end, the head away from the thumb
	lap_pail = { model = "PropPail", part = "UpperTorso", at = { -0.3, -0.42, -1.55 }, turn = { 0, 0, 78 } }, -- on its side over the knees
	pail_right = { model = "PropPail", part = "RightHand", at = { 0, -0.72, 0 }, turn = { 0, 180, 0 } },
	plank = { box = { size = { 0.6, 0.14, 6.4 }, color = "c9a26c", wood = true }, part = "UpperTorso", at = { 1.05, 0.88, 0 }, turn = { 0, 0, 0 } },
	-- Lumengard: the tools LifeCraft moves, then what lies between two hands, on a shoulder or hangs from a fist
	long_chisel = { model = "PropLongChisel", part = "HumanoidRootPart", at = { 0, -0.2, 0 }, turn = { 0, 0, 0 } },
	stone_mallet = { model = "PropStoneMallet", part = "HumanoidRootPart", at = { 0, 0.36, 0 }, turn = { 0, 0, 0 } },
	long_brush = { model = "PropLongBrush", part = "HumanoidRootPart", at = { 0, -0.105, 0 }, turn = { 0, 0, 0 } },
	paint_cup = { model = "PropPaintCup", part = "HumanoidRootPart", at = { 0, -0.025, 0 }, turn = { 0, 0, 0 } },
	lime_hoe = { model = "PropLimeHoe", part = "HumanoidRootPart", at = { 0, 1.646, -0.061 }, turn = { 0, 0, 0 } },
	ash_hook = { model = "PropAshHook", part = "HumanoidRootPart", at = { 0, -0.01, -0.259 }, turn = { 0, 0, 0 } },
	cart_wheel = { model = "PropWheel", part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	bell_rope = { model = "PropBellRope", part = "HumanoidRootPart", at = { 0, 1.192, 0 }, turn = { 0, 0, 0 } },
	mortar = { model = "PropMortar", part = "HumanoidRootPart", at = { 0, -0.025, 0 }, turn = { 0, 0, 0 } },
	pestle = { model = "PropPestle", part = "HumanoidRootPart", at = { 0, -0.11, -0.005 }, turn = { 0, 0, 0 } },
	plan = { model = "PropPlan", part = "UpperTorso", at = { 0, 0.16, -1.438 }, turn = { -30, 0, 0 } },
	bricks = { model = "PropBricks", part = "UpperTorso", at = { 0, -0.273, -1.32 }, turn = { 0, 0, 0 } },
	blankets = { model = "PropBlankets", part = "UpperTorso", at = { 0, -0.008, -1.35 }, turn = { 0, 0, 0 } },
	reports = { model = "PropReports", part = "UpperTorso", at = { -0.004, 0.027, -1.389 }, turn = { 0, 0, 0 } },
	petition = { model = "PropPetition", part = "UpperTorso", at = { 0, -0.157, -1.4 }, turn = { 0, 0, 0 } },
	hay = { model = "PropHay", part = "UpperTorso", at = { -0.016, -0.177, -1.25 }, turn = { 0, 0, 0 } },
	fish_pole = { model = "PropFishPole", part = "UpperTorso", at = { 0, -0.673, -1.25 }, turn = { 0, 0, 0 } },
	hourglass = { model = "PropHourglass", part = "UpperTorso", at = { 0.55, 0.24, -1.55 }, turn = { 0, 0, 0 } },
	reports_lap = { model = "PropReports", part = "UpperTorso", at = { 0, -0.05, -1.5 }, turn = { -30, 0, 0 } },
	sack = { model = "PropSack", part = "UpperTorso", at = { 1.3, 1.13, -0.05 }, turn = { -8, 0, 0 } },
	ember_pot = { model = "PropEmberPot", part = "RightHand", at = { 0, -0.864, 0 }, turn = { 0, 0, 0 } },
	ash_hook_up = { model = "PropAshHook", part = "UpperTorso", at = { 1.55, -0.1, -1.4 }, turn = { 0, 0, 0 } }, -- upright, its foot on the ground
}

return props
