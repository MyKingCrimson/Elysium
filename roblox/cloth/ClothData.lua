--!strict
-- ClothData: every number and name of the flowing cloth (capes, coat skirts). Static data, no logic.
-- Dependencies: none. Read by ClothWear (attaching) and ClothSim (simulating).
-- Public API: the table itself.

local ClothData = {
	Folder = "ClothMeshes", -- ReplicatedStorage folder of skinned MeshParts, one per Kinds[..].Mesh
	Tag = "ElysiumCloth", -- CollectionService tag on every worn cloth part
	KindAttribute = "ClothKind",
	BonePattern = "^C(%d+)_(%d+)$", -- bone C<column>_<row>; row 1 is pinned to the body
	HumanTorsoHeight = 1.6, -- the meshes are built for this UpperTorso height; other races scale from it

	-- A kind of cloth: its mesh, the body part it hangs from, and which parts push it away.
	-- Outward: the side of the body the cloth must stay on. "Back" = behind the anchor part; "Front" = in front of it; "Ring" = each column outside its own hip point.
	Kinds = {
		-- Hold: it hangs over the legs in straight falls, widest at the hem (Solver.drape); how hard it is drawn to that (studs/s^2 a stud).
		-- Blocks: body parts the cloth may never be inside or in front of, taken as solid boxes with their armour.
		-- Bare: blocks that ignore the armour on them and grow by this many studs (a cloth that hangs from under a shoulder cap).
		-- Grow: blocks that keep their armour and stand off by this many studs before and behind instead of BlockMargin (the sides stay close).
		-- Open: its front is open and parts for a knee.
		-- Lean: it hangs on an arm and follows it at most this many degrees away from the body's own down.
		-- Over: a cloth kind worn under this one on the same body; this one is kept outside it.
		Cape = { Mesh = "Cape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CoatSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- A knight's cape: the same 5x7 points as Cape, with its folds modelled into the mesh and a rounded hem.
		FoldedCape = { Mesh = "FoldedCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ArmingSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- The same cape grown long and torn into strips (the Mourner of the Wastes).
		TornCape = { Mesh = "TornCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ArmingSkirtLong",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CoatSkirt = { Mesh = "CoatSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		-- Arming coats under the ore armours: folds in the mesh, open over the shins, one riding vent at the back.
		ArmingSkirt = { Mesh = "ArmingSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		ArmingSkirtLong = { Mesh = "ArmingSkirtLong", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		-- The quilted arming skirt with an embroidered hem (Steel).
		ArmingSkirtVine = { Mesh = "ArmingSkirtVine", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		-- The same with other hems: the dwarves' stepped band (Adamantine), pointed windows (Platinum), pleats over half suns (Gold).
		ArmingSkirtStep = { Mesh = "ArmingSkirtStep", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		ArmingSkirtLace = { Mesh = "ArmingSkirtLace", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		ArmingSkirtPleat = { Mesh = "ArmingSkirtPleat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		-- A lady's open gown, two layers sewn into one cloth with their own dyes (worn untinted). It is wide, so its points lie far apart:
		-- the lower legs stand off further, or the trailing heel comes through between them in a sprint.
		LadyGown = { Mesh = "LadyGown", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		-- The ladies' own hems (petal_cloths.py, panel_cloths.py), one per set, worn untinted. The first group is open in front and parts for a knee;
		-- the temple pleats, the glass wrap, the path surcoat and the banner coat lie across the front as one piece, so they do not part.
		-- No Grow: with the arming skirts' room the coat tails snapped nearly twice as hard in a sprint and lay in the legs just as deep.
		LeafPetals = { Mesh = "LeafPetals", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CaravanTunic = { Mesh = "CaravanTunic", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SmithApron = { Mesh = "SmithApron", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SentinelCoat = { Mesh = "SentinelCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		DuellistCoat = { Mesh = "DuellistCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		NightCoat = { Mesh = "NightCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CourtTails = { Mesh = "CourtTails", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		RidingSkirt = { Mesh = "RidingSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CrestCoat = { Mesh = "CrestCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		TemplePleats = { Mesh = "TemplePleats", Hold = 90, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		GlassWrap = { Mesh = "GlassWrap", Hold = 90, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PathSurcoat = { Mesh = "PathSurcoat", Hold = 90, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BannerCoat = { Mesh = "BannerCoat", Hold = 90, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- Copper's scarf: one tail down the back from the left shoulder.
		ScarfCape = { Mesh = "ScarfCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CaravanTunic",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- Skirts short in front and long behind, open over the shins.
		GownSkirt = { Mesh = "GownSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		SweptSkirt = { Mesh = "SweptSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		FinTrain = { Mesh = "FinTrain", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		-- The long arming skirt with the road's coins along its hem (the Viatic Pilgrim); its map has its own colours, so it is worn untinted.
		ArmingSkirtCoins = { Mesh = "ArmingSkirtCoins", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		-- Hunters' coat skirts (hide sets): one thick hide, open in front, one tail lapped over the other behind; knee, mid-calf and ankle length.
		SplitSkirtKnee = { Mesh = "SplitSkirtKnee", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		SplitSkirt = { Mesh = "SplitSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		SplitSkirtLong = { Mesh = "SplitSkirtLong", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.55, RightFoot = 0.55 } },
		-- His hunting coats (Dec 23): two pleated tails, the left lapped over the right behind.
		HareCoat = { Mesh = "HareCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		DeerCoat = { Mesh = "DeerCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BoarCoat = { Mesh = "BoarCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BearCoat = { Mesh = "BearCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		MoonCoat = { Mesh = "MoonCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- Her hunting coats (Dec 23). The fawn tunic lies across the front as one piece, so it does not part for a knee.
		RiderTails = { Mesh = "RiderTails", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FawnTunic = { Mesh = "FawnTunic", Hold = 90, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BeaterJacket = { Mesh = "BeaterJacket", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ClawCoat = { Mesh = "ClawCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CrescentCoat = { Mesh = "CrescentCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- The bear's back, from her shoulders down to the knee, over the green coat.
		BearPelt = { Mesh = "BearPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ClawCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- His wolf coats and the skirts of his newer lore sets (Dec 23).
		PackCoat = { Mesh = "PackCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ScarCoat = { Mesh = "ScarCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		TuftedSkirt = { Mesh = "TuftedSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		MendedSkirt = { Mesh = "MendedSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CinderRobe = { Mesh = "CinderRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		RuledRobe = { Mesh = "RuledRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		WovenCape = { Mesh = "WovenCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "TuftedSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		LeafCape = { Mesh = "LeafCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CinderRobe",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		RuledCape = { Mesh = "RuledCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "RuledRobe",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FinRobe = { Mesh = "FinRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		EmberRobe = { Mesh = "EmberRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ClaimedSkirt = { Mesh = "ClaimedSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ArcadeRobe = { Mesh = "ArcadeRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		NailedHide = { Mesh = "NailedHide", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PorcelainSkirt = { Mesh = "PorcelainSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BoxCoat = { Mesh = "BoxCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		TwigRobe = { Mesh = "TwigRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ShedSkirt = { Mesh = "ShedSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FinCape = { Mesh = "FinCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "FinRobe",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FlameCape = { Mesh = "FlameCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "EmberRobe",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ClaimedCape = { Mesh = "ClaimedCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ClaimedSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		WindowCape = { Mesh = "WindowCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ArcadeRobe",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		StrapCape = { Mesh = "StrapCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "PorcelainSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		TrainCape = { Mesh = "TrainCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "TwigRobe",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SpineCape = { Mesh = "SpineCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ShedSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SunSurcoat = { Mesh = "SunSurcoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		OathCoat = { Mesh = "OathCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CoinCoat = { Mesh = "CoinCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		RibCoat = { Mesh = "RibCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		TileSkirt = { Mesh = "TileSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		RuneApron = { Mesh = "RuneApron", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BoneCoat = { Mesh = "BoneCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		LaceCoat = { Mesh = "LaceCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		LeafSkirt = { Mesh = "LeafSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BronzeCoat = { Mesh = "BronzeCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		TonguedKilt = { Mesh = "TonguedKilt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SunCape = { Mesh = "SunCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "SunSurcoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		OathCape = { Mesh = "OathCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "OathCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		StormCape = { Mesh = "StormCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "TileSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BoneCape = { Mesh = "BoneCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "BoneCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		RuneCape = { Mesh = "RuneCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "BronzeCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		LaurelCape = { Mesh = "LaurelCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "TonguedKilt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- Her wolves' and lore sets' cloths.
		WolfCoat = { Mesh = "WolfCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		WolfPelt = { Mesh = "WolfPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "WolfCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		AlphaCoat = { Mesh = "AlphaCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		AlphaPelt = { Mesh = "AlphaPelt", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "AlphaCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FleeceSkirt = { Mesh = "FleeceSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		GrudgeSkirt = { Mesh = "GrudgeSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		MendedCloak = { Mesh = "MendedCloak", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "GrudgeSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		AshRobe = { Mesh = "AshRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		LeafCloak = { Mesh = "LeafCloak", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "AshRobe",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		HourCoat = { Mesh = "HourCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FinSkirt = { Mesh = "FinSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CopperDexSkirt = { Mesh = "CopperDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CopperArcaneSkirt = { Mesh = "CopperArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CrimsonSteelDexSkirt = { Mesh = "CrimsonSteelDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CrimsonSteelArcaneSkirt = { Mesh = "CrimsonSteelArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PlatinumDexSkirt = { Mesh = "PlatinumDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PlatinumArcaneSkirt = { Mesh = "PlatinumArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CopperMedLadySkirt = { Mesh = "CopperMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CopperDexLadySkirt = { Mesh = "CopperDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CopperArcaneLadySkirt = { Mesh = "CopperArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		IronMedLadySkirt = { Mesh = "IronMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		IronDexLadySkirt = { Mesh = "IronDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		IronArcaneLadySkirt = { Mesh = "IronArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SteelMedLadySkirt = { Mesh = "SteelMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SteelDexLadySkirt = { Mesh = "SteelDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SteelArcaneLadySkirt = { Mesh = "SteelArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ColdIronMedLadySkirt = { Mesh = "ColdIronMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ColdIronDexLadySkirt = { Mesh = "ColdIronDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ColdIronArcaneLadySkirt = { Mesh = "ColdIronArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CrimsonSteelMedLadySkirt = { Mesh = "CrimsonSteelMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CrimsonSteelDexLadySkirt = { Mesh = "CrimsonSteelDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CrimsonSteelArcaneLadySkirt = { Mesh = "CrimsonSteelArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		MithralMedLadySkirt = { Mesh = "MithralMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		MithralDexLadySkirt = { Mesh = "MithralDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		MithralArcaneLadySkirt = { Mesh = "MithralArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		AdamantineMedLadySkirt = { Mesh = "AdamantineMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		AdamantineDexLadySkirt = { Mesh = "AdamantineDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		AdamantineArcaneLadySkirt = { Mesh = "AdamantineArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SilverMedLadySkirt = { Mesh = "SilverMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SilverDexLadySkirt = { Mesh = "SilverDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SilverArcaneLadySkirt = { Mesh = "SilverArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		GoldMedLadySkirt = { Mesh = "GoldMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		GoldDexLadySkirt = { Mesh = "GoldDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		GoldArcaneLadySkirt = { Mesh = "GoldArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PlatinumMedLadySkirt = { Mesh = "PlatinumMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PlatinumDexLadySkirt = { Mesh = "PlatinumDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PlatinumArcaneLadySkirt = { Mesh = "PlatinumArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ObsidianMedLadySkirt = { Mesh = "ObsidianMedLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ObsidianDexLadySkirt = { Mesh = "ObsidianDexLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ObsidianArcaneLadySkirt = { Mesh = "ObsidianArcaneLadySkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FlameRobe = { Mesh = "FlameRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		WaveSkirt = { Mesh = "WaveSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ButtressSkirt = { Mesh = "ButtressSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		GiantCoat = { Mesh = "GiantCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		UnitTails = { Mesh = "UnitTails", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		DrivingCoat = { Mesh = "DrivingCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		KingRobe = { Mesh = "KingRobe", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		LeafTrain = { Mesh = "LeafTrain", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "KingRobe",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		WyrmCoat = { Mesh = "WyrmCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		WyrmTail = { Mesh = "WyrmTail", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "WyrmCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		WallSurcoat = { Mesh = "WallSurcoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SealCoat = { Mesh = "SealCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SealCape = { Mesh = "SealCape", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "SealCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		DiscSkirt = { Mesh = "DiscSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		OilSkirt = { Mesh = "OilSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		TileBell = { Mesh = "TileBell", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		RuneKilt = { Mesh = "RuneKilt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ParadeCoat = { Mesh = "ParadeCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PinnedSkirt = { Mesh = "PinnedSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		LivingSkirt = { Mesh = "LivingSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ScaleCoat = { Mesh = "ScaleCoat", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FurMantle = { Mesh = "FurMantle", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ScaleCoat",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		PlatedKilt = { Mesh = "PlatedKilt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- Cloaks over the left arm that hang straight: the forearm pushes them out less than it does the wide ones.
		ArmCloakMended = { Mesh = "ArmCloakMended", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.14 }, Grow = { LeftLowerArm = 0.06, LeftHand = 0.06 } },
		ArmCloakAsh = { Mesh = "ArmCloakAsh", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.14 }, Grow = { LeftLowerArm = 0.06, LeftHand = 0.06 } },
		ArmCloakWing = { Mesh = "ArmCloakWing", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.14 }, Grow = { LeftLowerArm = 0.06, LeftHand = 0.06 } },
		ArmCloakRoad = { Mesh = "ArmCloakRoad", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.14 }, Grow = { LeftLowerArm = 0.06, LeftHand = 0.06 } },
		ArmCloakRib = { Mesh = "ArmCloakRib", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.14 }, Grow = { LeftLowerArm = 0.06, LeftHand = 0.06 } },
		ArmCloakLace = { Mesh = "ArmCloakLace", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.14 }, Grow = { LeftLowerArm = 0.06, LeftHand = 0.06 } },
		ArmCloakLeaf = { Mesh = "ArmCloakLeaf", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.14 }, Grow = { LeftLowerArm = 0.06, LeftHand = 0.06 } },
		-- Armour drapes (look.drapes on an armour item): a panel pinned along the belt, in front of or behind the legs.
		Tabard = { Mesh = "Tabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front", Thin = true,
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BackTabard = { Mesh = "BackTabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Back", Thin = true,
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		FoldedTabard = { Mesh = "FoldedTabard", Hold = 20, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front", Thin = true,
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- The cloak over the left arm: pinned under the shoulder cap, so it falls back over the shoulder when the arm goes up.
		ArmCloak = { Mesh = "ArmCloak", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.26 }, Grow = { LeftLowerArm = 0.38, LeftHand = 0.38 } },
		ArmCloakTorn = { Mesh = "ArmCloakTorn", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.26 }, Grow = { LeftLowerArm = 0.38, LeftHand = 0.38 } },
		ArmCloakGilt = { Mesh = "ArmCloakGilt", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm", "LeftHand" }, Bare = { LeftUpperArm = 0.26 }, Grow = { LeftLowerArm = 0.38, LeftHand = 0.38 } },
		-- Hung on anything by ClothWear.attachTo (saddles, banners): no Anchor name, the caller gives the part, the place and
		-- the parts that push the cloth away. Outward "Side" = the cloth stays on the outer side of where it hangs.
		SaddleDrape = { Mesh = "SaddleDrape", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "Side" },
		Pennant = { Mesh = "Pennant", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "None", Thin = true },
	} :: { [string]: { Mesh: string, Anchor: string, Torso: boolean, Legs: boolean, Arms: boolean, Outward: string, Blocks: { string }?, Bare: { [string]: number }?, Grow: { [string]: number }?, Over: string?, Thin: boolean?, Hold: number?, Lean: number?, Open: boolean? } },
	OutwardAttribute = "ClothOutward", -- Vector3 on a hung cloth: the outer side, in its anchor part's space
	AnchorName = "ClothAnchor", -- ObjectValue under a hung cloth: the part it hangs from
	ColliderName = "ClothCollider", -- ObjectValues under a hung cloth: parts that push it away (as capsules along their longest side)
	MaxColliders = 4,
	RacePartsModel = "ElysiumRaceParts", -- RaceBodies' model of race parts under a character
	RaceSlotAttribute = "RaceSlot", -- set by RaceBodies on every race part
	TailSlot = "Tail", -- race parts in this slot push cloth away

	Solver = {
		-- Thick wool and leather (user, Dec 22: the cloaks were too flowy). Lift in a run is Drag x speed / Gravity: about 9 degrees.
		Gravity = 100,
		Damping = 7, -- against the body it hangs from, so it settles at once and is not held back by the air
		Drag = 1.1,
		Iterations = 3,
		Stretch = 1,
		Bend = 0.85, -- stiff: it hangs in broad folds and does not crumple
		Fold = 0.93, -- share of its flat length two links in a row keep at least
		Step = 1 / 60,
		MaxSteps = 3,
		Teleport = 12,
		MaxStretch = 1.08,
	},
	-- Skirts with an open front (Kinds[..].Open): they swing less, or the parted front beats at every stride. Only what differs.
	Skirt = { Damping = 14 } :: { [string]: number },
	-- Thinner stuff (Kinds[..].Thin): banners and the narrow panels on armour. Only what differs.
	Thin = { Gravity = 95, Damping = 4, Drag = 1.2 } :: { [string]: number },
	-- How much of the body's own movement the cloth shares: nothing below the first number, CarryMost from the second.
	CarrySpin = { 4, 11 }, -- radians a second (a turn on the spot is about 3, a roll 12)
	CarrySpeed = { 34, 70 }, -- studs a second (a gallop is 33, a dash 70 to 126)
	CarryMost = 0.95,
	CarryCalm = 12, -- share of its own swing it loses a second meanwhile
	CarryTurn = 0.25, -- how much a turn on the feet counts beside tipping over
	CarryRise = 0.15, -- seconds in which it takes hold
	CarryFade = 0.12, -- seconds the last of it takes to go when the body is still again
	CarryDown = 0.4, -- and while it does, the cloth falls along the body (this share of gravity, all of it when upright)...
	CarryCling = 1.2, -- ...and against it
	LateMost = 0.4, -- studs a skirt may be drawn further in than it falls over the limbs now
	Follow = 40, -- how fast the drawn sheet closes in on the simulated one, per second: lower is calmer, higher shows every knock of a knee
	FollowTurn = 0, -- how much of a turn on the feet the drawn sheet makes at once
	WindScale = 0.8, -- share of WindField's speed the cloth feels
	Flutter = 0.12, -- unevenness of the air across the cloth (ripples)
	InwardSlack = 0.08, -- studs a point may cross to the body's side of its pin (see Outward)
	BodyMargin = 1.12, -- body capsules are this much wider than the limb, so cloth rides just off it
	BlockMargin = 0.15, -- studs a block is larger than its limb all round
	LimbFade = 0.45, -- studs beside a limb over which its push on a cloth with Hold fades
	LiftTime = 0.03, -- seconds in which a limb lifts it
	LimbFollow = 10, -- how fast such a cloak follows its arm, per second
	SinkStill = 0.1, SinkSpeed = 10, -- ...and when the wearer stands; the full SinkTime from this speed on (studs/s)
	SinkTime = 0.8, -- seconds in which such a cloth sinks back most of the way after a limb has lifted it (a stride takes about 0.5, so in a run it stays out)
	CornerLeast = 0.2, CornerTime = 0.05, -- studs a corner of a skirt always counts as pushed each way; seconds it takes to turn after the legs
	PartFrom = 0.35, PartOver = 0.4, -- an open front begins to part when a knee is this many studs before it, and is fully open this much later
	PartTime = 0.15, CloseTime = 1.5, -- seconds it takes to part, and to close again
	CornerSharp = 6, -- how close to a corner of the body a column must hang to look out over it
	ArmorModel = "ElysiumArmor", -- ArmorVisuals' model of worn pieces under a character
	ArmorPartAttribute = "BodyPart", -- on each worn piece: the limb it sits on
	ArmorGap = 0.08, -- studs a skirt or cape keeps from worn armour that sticks out further than its own room round the limb
	MaxArmorMargin = 0.6, -- studs of armour thickness counted at most (a pauldron's crest is not a wall)
	OverRadius = 0.24, -- studs an outer cloth keeps from each point of the cloth under it

	-- Pay only for what can be seen: distances from the camera, in studs.
	FullRange = 45, -- simulated every frame
	SlowRange = 100, -- simulated at SlowRate
	SlowRate = 1 / 20,
	SortEvery = 0.5, -- seconds between re-ranking cloths by distance
	-- Most cloths simulated at once, by the player's Quality attribute (0..3). At 0 cloth hangs still.
	MaxSimulated = { [0] = 0, [1] = 4, [2] = 8, [3] = 14 } :: { [number]: number },
	DefaultQuality = 2,
	QualityAttribute = "Quality",
}

return ClothData
