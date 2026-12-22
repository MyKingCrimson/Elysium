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
		-- Blocks: body parts the cloth may never be inside or in front of, taken as solid boxes with their armour.
		-- Bare: blocks that ignore the armour on them and grow by this many studs (a cloth that hangs from under a shoulder cap).
		-- Grow: blocks that keep their armour and stand off by this many studs instead of BlockMargin.
		-- Over: a cloth kind worn under this one on the same body; this one is kept outside it.
		Cape = { Mesh = "Cape", Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CoatSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- A knight's cape: the same 5x7 points as Cape, with its folds modelled into the mesh and a rounded hem.
		FoldedCape = { Mesh = "FoldedCape", Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ArmingSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- The same cape grown long and torn into strips (the Mourner of the Wastes).
		TornCape = { Mesh = "TornCape", Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ArmingSkirtLong",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CoatSkirt = { Mesh = "CoatSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- Arming coats under the ore armours: folds in the mesh, open over the shins, one riding vent at the back.
		ArmingSkirt = { Mesh = "ArmingSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		ArmingSkirtLong = { Mesh = "ArmingSkirtLong", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- The quilted arming skirt with an embroidered hem (Steel).
		ArmingSkirtVine = { Mesh = "ArmingSkirtVine", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- A lady's open gown, two layers sewn into one cloth with their own dyes (worn untinted). It is wide, so its points lie far apart:
		-- the lower legs stand off further, or the trailing heel comes through between them in a sprint.
		LadyGown = { Mesh = "LadyGown", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
			Grow = { LeftLowerLeg = 0.38, RightLowerLeg = 0.38, LeftFoot = 0.38, RightFoot = 0.38 } },
		-- The long arming skirt with the road's coins along its hem (the Viatic Pilgrim); its map has its own colours, so it is worn untinted.
		ArmingSkirtCoins = { Mesh = "ArmingSkirtCoins", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- Hunters' coat skirts (hide sets): split at the back and both sides to clear a saddle; knee, mid-calf and ankle length.
		SplitSkirtKnee = { Mesh = "SplitSkirtKnee", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		SplitSkirt = { Mesh = "SplitSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		SplitSkirtLong = { Mesh = "SplitSkirtLong", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- Armour drapes (look.drapes on an armour item): a panel pinned along the belt, in front of or behind the legs.
		Tabard = { Mesh = "Tabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		BackTabard = { Mesh = "BackTabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Back",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		FoldedTabard = { Mesh = "FoldedTabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- The cloak over the left arm: pinned under the shoulder cap, so it falls back over the shoulder when the arm goes up.
		ArmCloak = { Mesh = "ArmCloak", Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm" }, Bare = { LeftUpperArm = 0.26 } },
		ArmCloakTorn = { Mesh = "ArmCloakTorn", Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm" }, Bare = { LeftUpperArm = 0.26 } },
		ArmCloakGilt = { Mesh = "ArmCloakGilt", Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperArm", "LeftLowerArm" }, Bare = { LeftUpperArm = 0.26 } },
		-- Hung on anything by ClothWear.attachTo (saddles, banners): no Anchor name, the caller gives the part, the place and
		-- the parts that push the cloth away. Outward "Side" = the cloth stays on the outer side of where it hangs.
		SaddleDrape = { Mesh = "SaddleDrape", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "Side" },
		Pennant = { Mesh = "Pennant", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "None" },
	} :: { [string]: { Mesh: string, Anchor: string, Torso: boolean, Legs: boolean, Arms: boolean, Outward: string, Blocks: { string }?, Bare: { [string]: number }?, Grow: { [string]: number }?, Over: string? } },
	OutwardAttribute = "ClothOutward", -- Vector3 on a hung cloth: the outer side, in its anchor part's space
	AnchorName = "ClothAnchor", -- ObjectValue under a hung cloth: the part it hangs from
	ColliderName = "ClothCollider", -- ObjectValues under a hung cloth: parts that push it away (as capsules along their longest side)
	MaxColliders = 4,
	RacePartsModel = "ElysiumRaceParts", -- RaceBodies' model of race parts under a character
	RaceSlotAttribute = "RaceSlot", -- set by RaceBodies on every race part
	TailSlot = "Tail", -- race parts in this slot push cloth away

	Solver = {
		Gravity = 70,
		Damping = 1.4,
		Drag = 1.7,
		Iterations = 3,
		Stretch = 1,
		Bend = 0.4,
		Step = 1 / 60,
		MaxSteps = 3,
		Teleport = 12,
		MaxStretch = 1.08,
	},
	-- How much of the body's own movement the cloth shares: nothing below the first number, CarryMost from the second.
	CarrySpin = { 4, 11 }, -- radians a second (a turn on the spot is about 3, a roll 12)
	CarrySpeed = { 40, 90 }, -- studs a second (a gallop is 33, a dash 70 to 126)
	CarryMost = 0.95,
	CarryCalm = 12, -- share of its own swing it loses a second meanwhile
	CarryFade = 0.25, -- seconds the last of it takes to go when the body is still again
	CarryDown = 0.6, -- and while it does, the cloth falls along the body (this share of gravity)...
	CarryCling = 2.6, -- ...and against it
	WindScale = 0.8, -- share of WindField's speed the cloth feels
	Flutter = 0.35, -- unevenness of the air across the cloth (ripples)
	InwardSlack = 0.08, -- studs a point may cross to the body's side of its pin (see Outward)
	BodyMargin = 1.12, -- body capsules are this much wider than the limb, so cloth rides just off it
	BlockMargin = 0.07, -- studs a block is larger than its limb all round
	ArmorModel = "ElysiumArmor", -- ArmorVisuals' model of worn pieces under a character
	ArmorPartAttribute = "BodyPart", -- on each worn piece: the limb it sits on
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
