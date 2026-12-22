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
		-- Over: a cloth kind worn under this one on the same body; this one is kept outside it.
		Cape = { Mesh = "Cape", Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CoatSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CoatSkirt = { Mesh = "CoatSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- Hunters' coat skirts (hide sets): split at the back and both sides to clear a saddle; knee, mid-calf and ankle length.
		SplitSkirtKnee = { Mesh = "SplitSkirtKnee", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SplitSkirt = { Mesh = "SplitSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SplitSkirtLong = { Mesh = "SplitSkirtLong", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- Armour drapes (look.drapes on an armour item): a panel pinned along the belt, in front of or behind the legs.
		Tabard = { Mesh = "Tabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front", Thin = true,
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BackTabard = { Mesh = "BackTabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Back", Thin = true,
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		-- Hung on anything by ClothWear.attachTo (saddles, banners): no Anchor name, the caller gives the part, the place and
		-- the parts that push the cloth away. Outward "Side" = the cloth stays on the outer side of where it hangs.
		SaddleDrape = { Mesh = "SaddleDrape", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "Side" },
		Pennant = { Mesh = "Pennant", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "None", Thin = true },
	} :: { [string]: { Mesh: string, Anchor: string, Torso: boolean, Legs: boolean, Arms: boolean, Outward: string, Blocks: { string }?, Over: string?, Thin: boolean? } },
	OutwardAttribute = "ClothOutward", -- Vector3 on a hung cloth: the outer side, in its anchor part's space
	AnchorName = "ClothAnchor", -- ObjectValue under a hung cloth: the part it hangs from
	ColliderName = "ClothCollider", -- ObjectValues under a hung cloth: parts that push it away (as capsules along their longest side)
	MaxColliders = 4,
	RacePartsModel = "ElysiumRaceParts", -- RaceBodies' model of race parts under a character
	RaceSlotAttribute = "RaceSlot", -- set by RaceBodies on every race part
	TailSlot = "Tail", -- race parts in this slot push cloth away

	Solver = {
		-- Thick wool and leather (user, Dec 22: the cloaks were too flowy). Lift in a run is Drag x speed / Gravity: about 9 degrees.
		Gravity = 125,
		Damping = 7, -- against the body it hangs from, so it settles at once and is not held back by the air
		Drag = 0.9,
		Iterations = 3,
		Stretch = 1,
		Bend = 0.85, -- stiff: it hangs in broad folds and does not crumple
		Fold = 0.93, -- share of its flat length two links in a row keep at least
		Step = 1 / 60,
		MaxSteps = 3,
		Teleport = 12,
		MaxStretch = 1.08,
	},
	-- Thinner stuff (Kinds[..].Thin): banners and the narrow panels on armour. Only what differs.
	Thin = { Gravity = 95, Damping = 4, Drag = 1.2 } :: { [string]: number },
	-- How much of the body's own movement the cloth shares: nothing below the first number, CarryMost from the second.
	CarrySpin = { 4, 11 }, -- radians a second (a turn on the spot is about 3, a roll 12)
	CarrySpeed = { 34, 70 }, -- studs a second (a gallop is 33, a dash 70 to 126)
	CarryMost = 0.95,
	CarryCalm = 12, -- share of its own swing it loses a second meanwhile
	CarryFade = 0.12, -- seconds the last of it takes to go when the body is still again
	CarryDown = 0.4, -- and while it does, the cloth falls along the body (this share of gravity, all of it when upright)...
	CarryCling = 1.2, -- ...and against it
	WindScale = 0.8, -- share of WindField's speed the cloth feels
	Flutter = 0.12, -- unevenness of the air across the cloth (ripples)
	InwardSlack = 0.08, -- studs a point may cross to the body's side of its pin (see Outward)
	BodyMargin = 1.12, -- body capsules are this much wider than the limb, so cloth rides just off it
	BlockMargin = 0.15, -- studs a block is larger than its limb all round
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
