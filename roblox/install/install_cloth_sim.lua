-- Elysium: flowing cloth (capes, coat skirts). Run once in Studio, edit mode. Safe to run again.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local lines = {}
local function note(text) table.insert(lines, text) end
local function script(class, parent, name, source)
	local s = parent:FindFirstChild(name)
	if s and not s:IsA(class) then s = nil end
	s = s or Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
	note(name .. ": written")
end

-- 1. The imported meshes: a skinned MeshPart named after a kind of ClothData (Cape, CoatSkirt, FoldedCape...) anywhere in the workspace goes to ReplicatedStorage.ClothMeshes.
local folder = RS:FindFirstChild("ClothMeshes") or Instance.new("Folder")
folder.Name = "ClothMeshes"
folder.Parent = RS
for _, name in ipairs({ "AdamantineArcaneLadySkirt", "AdamantineArcaneSkirt", "AdamantineDexLadySkirt", "AdamantineDexSkirt", "AdamantineMedLadySkirt", "AlphaCoat", "AlphaPelt", "ArcadeRobe", "ArmCloak", "ArmCloakAsh", "ArmCloakGilt", "ArmCloakLace", "ArmCloakLeaf", "ArmCloakMended", "ArmCloakNight", "ArmCloakRib", "ArmCloakRoad", "ArmCloakTorn", "ArmCloakWing", "ArmingSkirt", "ArmingSkirtCoins", "ArmingSkirtLace", "ArmingSkirtLong", "ArmingSkirtPleat", "ArmingSkirtStep", "ArmingSkirtVine", "AshRobe", "BackTabard", "BannerCoat", "BearCoat", "BearPelt", "BeaterJacket", "BoarCoat", "BoneCape", "BoneCoat", "BoxCoat", "BronzeCoat", "ButtressSkirt", "Cape", "CaravanTunic", "CinderRobe", "ClaimedCape", "ClaimedSkirt", "ClawCoat", "CoatSkirt", "CoinCoat", "ColdIronArcaneLadySkirt", "ColdIronArcaneSkirt", "ColdIronDexLadySkirt", "ColdIronDexSkirt", "ColdIronMedLadySkirt", "CopperArcaneLadySkirt", "CopperArcaneSkirt", "CopperDexLadySkirt", "CopperDexSkirt", "CopperMedLadySkirt", "CourtTails", "CrescentCoat", "CrestCoat", "CrimsonSteelArcaneLadySkirt", "CrimsonSteelArcaneSkirt", "CrimsonSteelDexLadySkirt", "CrimsonSteelDexSkirt", "CrimsonSteelMedLadySkirt", "DeerCoat", "DiscSkirt", "DrivingCoat", "DuellistCoat", "EmberRobe", "FawnTunic", "FinCape", "FinRobe", "FinSkirt", "FinTrain", "FlameCape", "FlameRobe", "FleeceSkirt", "FoldedCape", "FoldedTabard", "FurMantle", "GiantCoat", "GlassWrap", "GoldArcaneLadySkirt", "GoldArcaneSkirt", "GoldDexLadySkirt", "GoldDexSkirt", "GoldMedLadySkirt", "GownSkirt", "GrudgeSkirt", "HareCoat", "HourCoat", "IronArcaneLadySkirt", "IronArcaneSkirt", "IronDexLadySkirt", "IronDexSkirt", "IronMedLadySkirt", "KingRobe", "LaceCoat", "LadyGown", "LaurelCape", "LeafCape", "LeafCloak", "LeafMantle", "LeafPetals", "LeafSkirt", "LeafTrain", "LivingSkirt", "MendedCloak", "MendedSkirt", "MithralArcaneLadySkirt", "MithralArcaneSkirt", "MithralDexLadySkirt", "MithralDexSkirt", "MithralMedLadySkirt", "MoonCoat", "NailedHide", "NightCoat", "OathCape", "OathCoat", "ObsidianArcaneLadySkirt", "ObsidianArcaneSkirt", "ObsidianDexLadySkirt", "ObsidianDexSkirt", "ObsidianMedLadySkirt", "OilSkirt", "PackCoat", "ParadeCoat", "PathSurcoat", "Pennant", "PinnedSkirt", "PlatedKilt", "PlatinumArcaneLadySkirt", "PlatinumArcaneSkirt", "PlatinumDexLadySkirt", "PlatinumDexSkirt", "PlatinumMedLadySkirt", "PorcelainSkirt", "RibCoat", "RiderTails", "RidingSkirt", "RuledCape", "RuledRobe", "RuneApron", "RuneCape", "RuneKilt", "SaddleDrape", "ScaleCoat", "ScarCoat", "ScarfCape", "SealCape", "SealCoat", "SentinelCoat", "ShedSkirt", "SilverArcaneLadySkirt", "SilverArcaneSkirt", "SilverDexLadySkirt", "SilverDexSkirt", "SilverMedLadySkirt", "SmithApron", "SpineCape", "SplitSkirt", "SplitSkirtKnee", "SplitSkirtLong", "SteelArcaneLadySkirt", "SteelDexLadySkirt", "SteelDexSkirt", "SteelMedLadySkirt", "StormCape", "StrapCape", "SunCape", "SunSurcoat", "SweptSkirt", "Tabard", "TemplePleats", "TileBell", "TileSkirt", "TonguedKilt", "TornCape", "TornScarf", "TrainCape", "TuftedSkirt", "TwigRobe", "UnitTails", "WallSurcoat", "WaveSkirt", "WindowCape", "WolfCoat", "WolfPelt", "WovenCape", "WyrmCoat", "WyrmTail" }) do
	local found
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name == name and d:FindFirstChildWhichIsA("Bone", true) then found = d break end
	end
	if found then
		local old = folder:FindFirstChild(name)
		if old then old.Parent = nil end
		local top = found
		while top.Parent ~= workspace do top = top.Parent end
		found.Anchored = true
		found.Parent = folder
		if top ~= found then top.Parent = nil end
		note(name .. ": mesh filed (" .. #found:GetDescendants() .. " descendants)")
	elseif folder:FindFirstChild(name) then
		note(name .. ": mesh already filed")
	else
		note(name .. ": MESH NOT FOUND, import " .. name .. ".fbx first (cloth of this kind will not show)")
	end
	-- An imported mesh carries its colour map in TextureID, which Color does not tint; a SurfaceAppearance does.
	local filed = folder:FindFirstChild(name)
	if filed and filed.TextureID ~= "" and not filed:FindFirstChildOfClass("SurfaceAppearance") then
		local look = Instance.new("SurfaceAppearance")
		look.ColorMap = filed.TextureID
		look.Parent = filed
		filed.TextureID = ""
		note(name .. ": colour map moved to a SurfaceAppearance")
	end
end

local function patch(target, label, find, replace, marker)
	if not target then note(label .. ": SCRIPT MISSING") return end
	local source = target.Source
	if string.find(source, marker, 1, true) then note(label .. ": already patched") return end
	local a, b = string.find(source, find, 1, true)
	if not a then note(label .. ": ANCHOR NOT FOUND, left alone") return end
	target.Source = string.sub(source, 1, a - 1) .. replace .. string.sub(source, b + 1)
	note(label .. ": patched")
end

-- 2. Modules and the client bootstrap.
script("ModuleScript", RS, "ClothData", [==[--!strict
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
		SteelDexSkirt = { Mesh = "SteelDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		IronDexSkirt = { Mesh = "IronDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		IronArcaneSkirt = { Mesh = "IronArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ColdIronDexSkirt = { Mesh = "ColdIronDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ColdIronArcaneSkirt = { Mesh = "ColdIronArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		AdamantineDexSkirt = { Mesh = "AdamantineDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		AdamantineArcaneSkirt = { Mesh = "AdamantineArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SilverDexSkirt = { Mesh = "SilverDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		SilverArcaneSkirt = { Mesh = "SilverArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		GoldDexSkirt = { Mesh = "GoldDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		GoldArcaneSkirt = { Mesh = "GoldArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ObsidianDexSkirt = { Mesh = "ObsidianDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		ObsidianArcaneSkirt = { Mesh = "ObsidianArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		MithralDexSkirt = { Mesh = "MithralDexSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		MithralArcaneSkirt = { Mesh = "MithralArcaneSkirt", Hold = 90, Open = true, Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		TornScarf = { Mesh = "TornScarf", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "ObsidianDexSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		LeafMantle = { Mesh = "LeafMantle", Hold = 15, Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "MithralArcaneSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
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
		ArmCloakNight = { Mesh = "ArmCloakNight", Hold = 200, Lean = 20, Anchor = "LeftUpperArm", Torso = false, Legs = false, Arms = false, Outward = "Ring",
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
]==])
script("ModuleScript", RS, "ClothShapeData", [==[--!strict
-- ClothShapeData: where each cloth's pinned edge sits on its body part. GENERATED by roblox/models/cloth/cloth_meshes.py.
-- Dependencies: none. Read by ClothWear to place a mesh whatever axes the importer gave it.
-- Public API: [kind] = { PinMid = middle between the first pinned point and the farthest one (column Far), Across = unit vector to that one, Up = from the first column's second point to its pin } in the body part's space, in studs for a Human; Width and Length of the cloth at scale 1.

return {
	Cape = { PinMid = Vector3.new(0.0000, 0.7000, 0.6000), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99887, -0.04757), Far = 5, Columns = 5, Rows = 7, Width = 1.680, Length = 3.372 },
	FoldedCape = { PinMid = Vector3.new(0.0000, 0.7000, 0.5750), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99428, -0.10683), Far = 5, Columns = 5, Rows = 7, Width = 1.320, Length = 3.051 },
	CoatSkirt = { PinMid = Vector3.new(0.1809, 0.0500, -0.0345), Across = Vector3.new(0.78275, 0.00000, 0.62233), Up = Vector3.new(-0.02814, 0.99898, 0.03540), Far = 6, Columns = 9, Rows = 5, Width = 1.046, Length = 2.257 },
	Tabard = { PinMid = Vector3.new(0.0000, 0.1200, -0.5600), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99887, 0.04757), Far = 3, Columns = 3, Rows = 5, Width = 0.840, Length = 1.683 },
	BackTabard = { PinMid = Vector3.new(0.0000, 0.1200, 0.5600), Across = Vector3.new(1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99887, -0.04757), Far = 3, Columns = 3, Rows = 5, Width = 0.840, Length = 1.683 },
	SaddleDrape = { PinMid = Vector3.new(0.0000, -0.0000, 0.0000), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99964, -0.02666), Far = 4, Columns = 4, Rows = 4, Width = 1.800, Length = 1.502 },
	Pennant = { PinMid = Vector3.new(0.0000, -0.0000, 0.0000), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99983, -0.01818), Far = 3, Columns = 3, Rows = 5, Width = 0.700, Length = 2.200 },
	SplitSkirtKnee = { PinMid = Vector3.new(0.1921, 0.1300, -0.0404), Across = Vector3.new(0.79059, 0.00000, 0.61235), Up = Vector3.new(-0.10448, 0.98534, 0.13489), Far = 8, Columns = 11, Rows = 4, Width = 1.046, Length = 1.619 },
	SplitSkirt = { PinMid = Vector3.new(0.1921, 0.1300, -0.0404), Across = Vector3.new(0.79059, 0.00000, 0.61235), Up = Vector3.new(-0.07958, 0.99152, 0.10274), Far = 8, Columns = 11, Rows = 5, Width = 1.046, Length = 2.110 },
	SplitSkirtLong = { PinMid = Vector3.new(0.1921, 0.1300, -0.0404), Across = Vector3.new(0.79059, 0.00000, 0.61235), Up = Vector3.new(-0.07940, 0.99156, 0.10252), Far = 8, Columns = 11, Rows = 6, Width = 1.046, Length = 2.110 },
	FoldedTabard = { PinMid = Vector3.new(0.0000, 0.0500, -0.7100), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99535, 0.09632), Far = 3, Columns = 3, Rows = 5, Width = 0.800, Length = 1.249 },
	ArmingSkirt = { PinMid = Vector3.new(0.0440, 0.2200, -0.0279), Across = Vector3.new(0.87598, 0.00000, 0.48235), Up = Vector3.new(-0.01648, 0.99942, 0.02993), Far = 8, Columns = 11, Rows = 4, Width = 1.615, Length = 1.815 },
	ArmingSkirtVine = { PinMid = Vector3.new(0.0440, 0.2200, -0.0279), Across = Vector3.new(0.87598, 0.00000, 0.48235), Up = Vector3.new(-0.01648, 0.99942, 0.02993), Far = 8, Columns = 11, Rows = 4, Width = 1.615, Length = 1.815 },
	ArmingSkirtStep = { PinMid = Vector3.new(0.0440, 0.2200, -0.0279), Across = Vector3.new(0.87598, 0.00000, 0.48235), Up = Vector3.new(-0.01648, 0.99942, 0.02993), Far = 8, Columns = 11, Rows = 4, Width = 1.615, Length = 1.815 },
	ArmingSkirtLace = { PinMid = Vector3.new(0.0440, 0.2200, -0.0279), Across = Vector3.new(0.87598, 0.00000, 0.48235), Up = Vector3.new(-0.01648, 0.99942, 0.02993), Far = 8, Columns = 11, Rows = 4, Width = 1.615, Length = 1.815 },
	ArmingSkirtPleat = { PinMid = Vector3.new(0.0440, 0.2200, -0.0279), Across = Vector3.new(0.87598, 0.00000, 0.48235), Up = Vector3.new(-0.01648, 0.99942, 0.02993), Far = 8, Columns = 11, Rows = 4, Width = 1.615, Length = 1.815 },
	ArmingSkirtLong = { PinMid = Vector3.new(0.0440, 0.2200, -0.0279), Across = Vector3.new(0.87598, 0.00000, 0.48235), Up = Vector3.new(-0.01110, 0.99974, 0.02015), Far = 8, Columns = 11, Rows = 5, Width = 1.615, Length = 2.245 },
	ArmCloak = { PinMid = Vector3.new(-0.0399, 0.3400, -0.0279), Across = Vector3.new(-0.65216, 0.00000, 0.75808), Up = Vector3.new(0.03007, 0.99921, 0.02587), Far = 5, Columns = 7, Rows = 4, Width = 0.935, Length = 1.105 },
	ArmCloakTorn = { PinMid = Vector3.new(-0.0399, 0.3400, -0.0279), Across = Vector3.new(-0.65216, 0.00000, 0.75808), Up = Vector3.new(0.03007, 0.99921, 0.02587), Far = 5, Columns = 7, Rows = 4, Width = 0.935, Length = 1.105 },
	ArmCloakGilt = { PinMid = Vector3.new(-0.0399, 0.3400, -0.0279), Across = Vector3.new(-0.65216, 0.00000, 0.75808), Up = Vector3.new(0.03007, 0.99921, 0.02587), Far = 5, Columns = 7, Rows = 4, Width = 0.935, Length = 1.105 },
	GownSkirt = { PinMid = Vector3.new(0.3481, 0.0200, -0.1177), Across = Vector3.new(0.82189, 0.00000, 0.56964), Up = Vector3.new(-0.08198, 0.98959, 0.11828), Far = 8, Columns = 11, Rows = 5, Width = 0.622, Length = 2.031 },
	SweptSkirt = { PinMid = Vector3.new(0.3481, 0.0200, -0.1177), Across = Vector3.new(0.82189, 0.00000, 0.56964), Up = Vector3.new(-0.18747, 0.94430, 0.27048), Far = 8, Columns = 11, Rows = 5, Width = 0.622, Length = 1.084 },
	FinTrain = { PinMid = Vector3.new(0.3481, 0.0200, -0.1177), Across = Vector3.new(0.82189, 0.00000, 0.56964), Up = Vector3.new(-0.02690, 0.99888, 0.03882), Far = 8, Columns = 11, Rows = 6, Width = 0.622, Length = 1.974 },
	CoatTails = { PinMid = Vector3.new(0.0000, 0.0200, 0.2388), Across = Vector3.new(1.00000, 0.00000, -0.00000), Up = Vector3.new(0.00000, 0.99300, -0.11808), Far = 8, Columns = 8, Rows = 5, Width = 2.051, Length = 1.117 },
	LadyGown = { PinMid = Vector3.new(0.1745, 0.1300, -0.0546), Across = Vector3.new(0.82899, 0.00000, 0.55926), Up = Vector3.new(-0.11080, 0.98018, 0.16424), Far = 9, Columns = 13, Rows = 6, Width = 1.120, Length = 2.067 },
	TornCape = { PinMid = Vector3.new(0.0000, 0.7000, 0.5950), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99517, -0.09814), Far = 5, Columns = 5, Rows = 7, Width = 1.452, Length = 3.350 },
	ArmingSkirtCoins = { PinMid = Vector3.new(0.0440, 0.2200, -0.0279), Across = Vector3.new(0.87598, 0.00000, 0.48235), Up = Vector3.new(-0.01110, 0.99974, 0.02015), Far = 8, Columns = 11, Rows = 5, Width = 1.615, Length = 2.245 },
	LeafPetals = { PinMid = Vector3.new(0.3631, 0.0600, -0.0624), Across = Vector3.new(0.75475, 0.00000, 0.65602), Up = Vector3.new(-0.10348, 0.98748, 0.11905), Far = 11, Columns = 15, Rows = 5, Width = 0.419, Length = 1.982 },
	CaravanTunic = { PinMid = Vector3.new(0.3176, 0.3000, -0.0113), Across = Vector3.new(0.56848, 0.00000, 0.82270), Up = Vector3.new(-0.24347, 0.95521, 0.16824), Far = 8, Columns = 12, Rows = 4, Width = 0.053, Length = 1.164 },
	SmithApron = { PinMid = Vector3.new(0.3554, 0.3000, -0.0195), Across = Vector3.new(0.60586, 0.00000, 0.79557), Up = Vector3.new(-0.12069, 0.98843, 0.09191), Far = 8, Columns = 12, Rows = 5, Width = 0.036, Length = 2.046 },
	SentinelCoat = { PinMid = Vector3.new(0.2818, 0.3000, -0.1414), Across = Vector3.new(0.86206, 0.00000, 0.50681), Up = Vector3.new(-0.12969, 0.96671, 0.22059), Far = 10, Columns = 12, Rows = 6, Width = 0.686, Length = 2.176 },
	DuellistCoat = { PinMid = Vector3.new(0.2501, 0.3000, -0.0099), Across = Vector3.new(0.62131, 0.00000, 0.78356), Up = Vector3.new(-0.10630, 0.99076, 0.08429), Far = 8, Columns = 12, Rows = 4, Width = 0.292, Length = 1.032 },
	NightCoat = { PinMid = Vector3.new(0.2918, 0.3000, -0.0100), Across = Vector3.new(0.57855, 0.00000, 0.81565), Up = Vector3.new(-0.09028, 0.99386, 0.06404), Far = 8, Columns = 12, Rows = 6, Width = 0.125, Length = 2.096 },
	TemplePleats = { PinMid = Vector3.new(-0.0355, 0.3000, -0.0002), Across = Vector3.new(-0.50135, 0.00000, 0.86524), Up = Vector3.new(0.04584, 0.99860, 0.02656), Far = 6, Columns = 8, Rows = 6, Width = 1.021, Length = 2.217 },
	CourtTails = { PinMid = Vector3.new(0.0313, 0.3000, -0.0347), Across = Vector3.new(0.90475, 0.00000, 0.42594), Up = Vector3.new(-0.04563, 0.99425, 0.09692), Far = 10, Columns = 12, Rows = 6, Width = 1.623, Length = 0.782 },
	GlassWrap = { PinMid = Vector3.new(-0.0332, 0.3000, -0.0384), Across = Vector3.new(-0.90664, 0.00000, 0.42191), Up = Vector3.new(0.04204, 0.99502, 0.09034), Far = 7, Columns = 9, Rows = 5, Width = 1.130, Length = 0.865 },
	RidingSkirt = { PinMid = Vector3.new(0.2461, 0.3000, -0.0093), Across = Vector3.new(0.61703, 0.00000, 0.78694), Up = Vector3.new(-0.27300, 0.93790, 0.21406), Far = 8, Columns = 12, Rows = 5, Width = 0.292, Length = 1.385 },
	PathSurcoat = { PinMid = Vector3.new(-0.0000, 0.3000, -0.0797), Across = Vector3.new(-0.99985, 0.00000, 0.01754), Up = Vector3.new(-0.00119, 0.99770, -0.06773), Far = 6, Columns = 10, Rows = 7, Width = 0.064, Length = 2.053 },
	CrestCoat = { PinMid = Vector3.new(0.0000, 0.3000, -0.0797), Across = Vector3.new(-0.99984, 0.00000, -0.01764), Up = Vector3.new(0.00337, 0.98157, -0.19109), Far = 8, Columns = 13, Rows = 6, Width = 0.064, Length = 1.247 },
	BannerCoat = { PinMid = Vector3.new(-0.1872, 0.3000, -0.0124), Across = Vector3.new(-0.69571, 0.00000, 0.71832), Up = Vector3.new(0.07616, 0.99436, 0.07376), Far = 8, Columns = 16, Rows = 6, Width = 0.046, Length = 1.897 },
	RiderTails = { PinMid = Vector3.new(0.0828, 0.3000, -0.1988), Across = Vector3.new(0.95187, 0.00000, 0.30650), Up = Vector3.new(-0.13007, 0.90549, 0.40394), Far = 7, Columns = 8, Rows = 4, Width = 1.489, Length = 0.536 },
	FawnTunic = { PinMid = Vector3.new(-0.0000, 0.3000, -0.0477), Across = Vector3.new(-0.99985, 0.00000, 0.01748), Up = Vector3.new(-0.00223, 0.99181, -0.12769), Far = 6, Columns = 10, Rows = 6, Width = 0.064, Length = 1.506 },
	BeaterJacket = { PinMid = Vector3.new(0.2716, 0.3000, -0.0076), Across = Vector3.new(0.56438, 0.00000, 0.82552), Up = Vector3.new(-0.28906, 0.93669, 0.19762), Far = 8, Columns = 12, Rows = 4, Width = 0.143, Length = 0.760 },
	HareCoat = { PinMid = Vector3.new(0.1115, 0.2000, -0.2186), Across = Vector3.new(0.95371, 0.00000, 0.30074), Up = Vector3.new(-0.07649, 0.96711, 0.24257), Far = 7, Columns = 8, Rows = 4, Width = 1.234, Length = 1.659 },
	DeerCoat = { PinMid = Vector3.new(0.1377, 0.2000, -0.0163), Across = Vector3.new(0.76125, 0.00000, 0.64845), Up = Vector3.new(-0.15023, 0.97280, 0.17636), Far = 6, Columns = 8, Rows = 4, Width = 0.786, Length = 1.658 },
	BoarCoat = { PinMid = Vector3.new(0.1377, 0.2000, -0.0163), Across = Vector3.new(0.76125, 0.00000, 0.64845), Up = Vector3.new(-0.11931, 0.98293, 0.14006), Far = 6, Columns = 8, Rows = 5, Width = 0.786, Length = 2.093 },
	BearCoat = { PinMid = Vector3.new(0.1377, 0.2000, -0.0163), Across = Vector3.new(0.76125, 0.00000, 0.64845), Up = Vector3.new(-0.11931, 0.98293, 0.14006), Far = 6, Columns = 8, Rows = 5, Width = 0.786, Length = 2.093 },
	MoonCoat = { PinMid = Vector3.new(0.1377, 0.2000, -0.0163), Across = Vector3.new(0.76125, 0.00000, 0.64845), Up = Vector3.new(-0.11025, 0.98544, 0.12943), Far = 6, Columns = 8, Rows = 6, Width = 0.786, Length = 2.112 },
	PackCoat = { PinMid = Vector3.new(0.1377, 0.2000, -0.0163), Across = Vector3.new(0.76125, 0.00000, 0.64845), Up = Vector3.new(-0.11931, 0.98293, 0.14006), Far = 6, Columns = 8, Rows = 5, Width = 0.786, Length = 2.093 },
	ScarCoat = { PinMid = Vector3.new(0.1377, 0.2000, -0.0163), Across = Vector3.new(0.76125, 0.00000, 0.64845), Up = Vector3.new(-0.11025, 0.98544, 0.12943), Far = 6, Columns = 8, Rows = 6, Width = 0.786, Length = 2.112 },
	TuftedSkirt = { PinMid = Vector3.new(0.2793, 0.3000, -0.1182), Across = Vector3.new(0.84703, 0.00000, 0.53154), Up = Vector3.new(-0.14969, 0.95953, 0.23854), Far = 9, Columns = 12, Rows = 6, Width = 0.686, Length = 2.018 },
	MendedSkirt = { PinMid = Vector3.new(0.1718, 0.2000, -0.0196), Across = Vector3.new(0.75180, 0.00000, 0.65939), Up = Vector3.new(-0.18587, 0.95945, 0.21192), Far = 6, Columns = 8, Rows = 4, Width = 0.682, Length = 1.552 },
	CinderRobe = { PinMid = Vector3.new(0.2491, 0.2000, -0.1535), Across = Vector3.new(0.88167, 0.00000, 0.47188), Up = Vector3.new(-0.12502, 0.96427, 0.23359), Far = 8, Columns = 10, Rows = 6, Width = 0.682, Length = 2.070 },
	RuledRobe = { PinMid = Vector3.new(0.2491, 0.2000, -0.1535), Across = Vector3.new(0.88167, 0.00000, 0.47188), Up = Vector3.new(-0.11693, 0.96881, 0.21848), Far = 8, Columns = 10, Rows = 6, Width = 0.682, Length = 2.081 },
	FinRobe = { PinMid = Vector3.new(0.2491, 0.2000, -0.1535), Across = Vector3.new(0.88167, 0.00000, 0.47188), Up = Vector3.new(-0.12229, 0.96583, 0.22850), Far = 8, Columns = 10, Rows = 6, Width = 0.682, Length = 2.073 },
	EmberRobe = { PinMid = Vector3.new(0.2491, 0.2000, -0.1535), Across = Vector3.new(0.88167, 0.00000, 0.47188), Up = Vector3.new(-0.12502, 0.96427, 0.23359), Far = 8, Columns = 10, Rows = 6, Width = 0.682, Length = 2.070 },
	ClaimedSkirt = { PinMid = Vector3.new(0.1718, 0.2000, -0.0196), Across = Vector3.new(0.75180, 0.00000, 0.65939), Up = Vector3.new(-0.15295, 0.97272, 0.17439), Far = 6, Columns = 8, Rows = 4, Width = 0.682, Length = 1.589 },
	ArcadeRobe = { PinMid = Vector3.new(0.2491, 0.2000, -0.1535), Across = Vector3.new(0.88167, 0.00000, 0.47188), Up = Vector3.new(-0.11951, 0.96739, 0.22330), Far = 8, Columns = 10, Rows = 6, Width = 0.682, Length = 2.064 },
	NailedHide = { PinMid = Vector3.new(0.1877, 0.2000, -0.0211), Across = Vector3.new(0.74733, 0.00000, 0.66445), Up = Vector3.new(-0.15932, 0.97083, 0.17919), Far = 6, Columns = 8, Rows = 4, Width = 0.634, Length = 1.611 },
	PorcelainSkirt = { PinMid = Vector3.new(0.3300, 0.3000, -0.1574), Across = Vector3.new(0.85422, 0.00000, 0.51991), Up = Vector3.new(-0.13398, 0.96622, 0.22014), Far = 14, Columns = 18, Rows = 4, Width = 0.497, Length = 0.995 },
	BoxCoat = { PinMid = Vector3.new(0.1377, 0.2000, -0.0163), Across = Vector3.new(0.76125, 0.00000, 0.64845), Up = Vector3.new(-0.11025, 0.98544, 0.12943), Far = 6, Columns = 8, Rows = 6, Width = 0.786, Length = 2.112 },
	TwigRobe = { PinMid = Vector3.new(0.2491, 0.2000, -0.1535), Across = Vector3.new(0.88167, 0.00000, 0.47188), Up = Vector3.new(-0.12502, 0.96427, 0.23359), Far = 8, Columns = 10, Rows = 6, Width = 0.682, Length = 2.070 },
	ShedSkirt = { PinMid = Vector3.new(0.1718, 0.2000, -0.0196), Across = Vector3.new(0.75180, 0.00000, 0.65939), Up = Vector3.new(-0.15541, 0.97183, 0.17719), Far = 6, Columns = 8, Rows = 4, Width = 0.682, Length = 1.591 },
	SunSurcoat = { PinMid = Vector3.new(-0.1779, 0.2000, -0.0342), Across = Vector3.new(-0.70479, 0.00000, 0.70942), Up = Vector3.new(0.07098, 0.99498, 0.07052), Far = 8, Columns = 13, Rows = 6, Width = 0.162, Length = 1.827 },
	OathCoat = { PinMid = Vector3.new(0.1877, 0.2000, -0.0211), Across = Vector3.new(0.74733, 0.00000, 0.66445), Up = Vector3.new(-0.13206, 0.98005, 0.14853), Far = 6, Columns = 8, Rows = 6, Width = 0.634, Length = 2.116 },
	CoinCoat = { PinMid = Vector3.new(0.1718, 0.2000, -0.0196), Across = Vector3.new(0.75180, 0.00000, 0.65939), Up = Vector3.new(-0.16763, 0.96715, 0.19113), Far = 6, Columns = 8, Rows = 5, Width = 0.682, Length = 1.834 },
	RibCoat = { PinMid = Vector3.new(0.2613, 0.2000, -0.1597), Across = Vector3.new(0.88134, 0.00000, 0.47249), Up = Vector3.new(-0.13034, 0.96120, 0.24312), Far = 8, Columns = 10, Rows = 5, Width = 0.634, Length = 1.812 },
	TileSkirt = { PinMid = Vector3.new(0.1877, 0.2000, -0.0211), Across = Vector3.new(0.74733, 0.00000, 0.66445), Up = Vector3.new(-0.19180, 0.95743, 0.21573), Far = 6, Columns = 8, Rows = 4, Width = 0.634, Length = 1.509 },
	RuneApron = { PinMid = Vector3.new(-0.1751, 0.2000, -0.0367), Across = Vector3.new(-0.72218, 0.00000, 0.69171), Up = Vector3.new(0.07984, 0.99332, 0.08336), Far = 8, Columns = 13, Rows = 4, Width = 0.085, Length = 1.531 },
	BoneCoat = { PinMid = Vector3.new(0.2613, 0.2000, -0.1597), Across = Vector3.new(0.88134, 0.00000, 0.47249), Up = Vector3.new(-0.11891, 0.96782, 0.22180), Far = 8, Columns = 10, Rows = 6, Width = 0.634, Length = 2.100 },
	LaceCoat = { PinMid = Vector3.new(0.2491, 0.2000, -0.1535), Across = Vector3.new(0.88167, 0.00000, 0.47188), Up = Vector3.new(-0.13170, 0.96027, 0.24606), Far = 8, Columns = 10, Rows = 6, Width = 0.682, Length = 2.058 },
	LeafSkirt = { PinMid = Vector3.new(0.2613, 0.2000, -0.1597), Across = Vector3.new(0.88134, 0.00000, 0.47249), Up = Vector3.new(-0.14348, 0.95278, 0.26763), Far = 8, Columns = 10, Rows = 4, Width = 0.634, Length = 1.624 },
	BronzeCoat = { PinMid = Vector3.new(0.2613, 0.2000, -0.1597), Across = Vector3.new(0.88134, 0.00000, 0.47249), Up = Vector3.new(-0.13313, 0.95948, 0.24833), Far = 8, Columns = 10, Rows = 5, Width = 0.634, Length = 1.773 },
	TonguedKilt = { PinMid = Vector3.new(-0.2956, 0.2000, -0.1854), Across = Vector3.new(-0.85916, 0.00000, 0.51170), Up = Vector3.new(0.08440, 0.98630, 0.14171), Far = 8, Columns = 15, Rows = 4, Width = 0.060, Length = 1.687 },
	ClawCoat = { PinMid = Vector3.new(0.2885, 0.3000, -0.0087), Across = Vector3.new(0.56394, 0.00000, 0.82581), Up = Vector3.new(-0.08550, 0.99463, 0.05839), Far = 8, Columns = 12, Rows = 7, Width = 0.107, Length = 1.972 },
	CrescentCoat = { PinMid = Vector3.new(0.3621, 0.3000, -0.1827), Across = Vector3.new(0.85866, 0.00000, 0.51255), Up = Vector3.new(-0.24057, 0.88300, 0.40303), Far = 10, Columns = 12, Rows = 7, Width = 0.371, Length = 0.713 },
	WolfCoat = { PinMid = Vector3.new(0.2532, 0.3000, -0.0076), Across = Vector3.new(0.58443, 0.00000, 0.81145), Up = Vector3.new(-0.24639, 0.95279, 0.17746), Far = 8, Columns = 12, Rows = 4, Width = 0.217, Length = 0.915 },
	AlphaCoat = { PinMid = Vector3.new(0.2930, 0.3000, -0.0087), Across = Vector3.new(0.55887, 0.00000, 0.82926), Up = Vector3.new(-0.08266, 0.99502, 0.05571), Far = 8, Columns = 12, Rows = 7, Width = 0.089, Length = 1.951 },
	FleeceSkirt = { PinMid = Vector3.new(0.0000, 0.3000, -0.0159), Across = Vector3.new(-0.99985, 0.00000, 0.01746), Up = Vector3.new(-0.00266, 0.98834, -0.15223), Far = 6, Columns = 10, Rows = 6, Width = 0.064, Length = 1.744 },
	GrudgeSkirt = { PinMid = Vector3.new(0.2851, 0.3000, -0.0076), Across = Vector3.new(0.54894, 0.00000, 0.83586), Up = Vector3.new(-0.21935, 0.96495, 0.14406), Far = 8, Columns = 12, Rows = 4, Width = 0.089, Length = 1.159 },
	AshRobe = { PinMid = Vector3.new(0.3682, 0.3000, -0.0324), Across = Vector3.new(0.66223, 0.00000, 0.74930), Up = Vector3.new(-0.12215, 0.98662, 0.10796), Far = 10, Columns = 14, Rows = 7, Width = 0.107, Length = 2.046 },
	HourCoat = { PinMid = Vector3.new(0.3103, 0.3000, -0.0093), Across = Vector3.new(0.54841, 0.00000, 0.83621), Up = Vector3.new(-0.07168, 0.99632, 0.04701), Far = 8, Columns = 12, Rows = 7, Width = 0.036, Length = 2.148 },
	FinSkirt = { PinMid = Vector3.new(0.3267, 0.3000, -0.0230), Across = Vector3.new(0.65039, 0.00000, 0.75960), Up = Vector3.new(-0.27703, 0.93113, 0.23719), Far = 13, Columns = 18, Rows = 7, Width = 0.180, Length = 0.920 },
	FlameRobe = { PinMid = Vector3.new(-0.2174, 0.3000, -0.0073), Across = Vector3.new(-0.61615, 0.00000, 0.78763), Up = Vector3.new(0.13921, 0.98426, 0.10890), Far = 8, Columns = 14, Rows = 7, Width = 0.020, Length = 1.963 },
	WaveSkirt = { PinMid = Vector3.new(-0.4120, 0.3000, -0.0319), Across = Vector3.new(-0.61894, 0.00000, 0.78544), Up = Vector3.new(0.08570, 0.99403, 0.06754), Far = 6, Columns = 11, Rows = 7, Width = 1.140, Length = 1.091 },
	ButtressSkirt = { PinMid = Vector3.new(0.3499, 0.3000, -0.0222), Across = Vector3.new(0.62915, 0.00000, 0.77728), Up = Vector3.new(-0.24746, 0.94797, 0.20030), Far = 13, Columns = 18, Rows = 6, Width = 0.089, Length = 1.333 },
	GiantCoat = { PinMid = Vector3.new(-0.2420, 0.3000, -0.1896), Across = Vector3.new(-0.90302, 0.00000, 0.42961), Up = Vector3.new(0.09349, 0.97603, 0.19652), Far = 6, Columns = 14, Rows = 5, Width = 0.280, Length = 1.952 },
	UnitTails = { PinMid = Vector3.new(0.0000, 0.3000, 0.5073), Across = Vector3.new(1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.96029, -0.27902), Far = 8, Columns = 8, Rows = 6, Width = 0.851, Length = 1.579 },
	DrivingCoat = { PinMid = Vector3.new(0.3907, 0.3000, -0.0444), Across = Vector3.new(0.68318, 0.00000, 0.73025), Up = Vector3.new(-0.15640, 0.97680, 0.14631), Far = 11, Columns = 16, Rows = 7, Width = 0.089, Length = 2.152 },
	KingRobe = { PinMid = Vector3.new(0.3392, 0.3000, -0.1334), Across = Vector3.new(0.83294, 0.00000, 0.55336), Up = Vector3.new(-0.13433, 0.97009, 0.20220), Far = 10, Columns = 13, Rows = 7, Width = 0.454, Length = 2.100 },
	WyrmCoat = { PinMid = Vector3.new(0.3364, 0.3000, -0.0222), Across = Vector3.new(0.64192, 0.00000, 0.76678), Up = Vector3.new(-0.23824, 0.95051, 0.19945), Far = 13, Columns = 18, Rows = 6, Width = 0.143, Length = 0.902 },
	WallSurcoat = { PinMid = Vector3.new(-0.0001, 0.3000, -0.1442), Across = Vector3.new(-0.99984, 0.00000, 0.01779), Up = Vector3.new(-0.00067, 0.99930, -0.03753), Far = 6, Columns = 10, Rows = 7, Width = 0.065, Length = 2.151 },
	SealCoat = { PinMid = Vector3.new(0.4010, 0.3000, -0.0594), Across = Vector3.new(0.71054, 0.00000, 0.70366), Up = Vector3.new(-0.09098, 0.99161, 0.09187), Far = 11, Columns = 16, Rows = 7, Width = 0.107, Length = 2.156 },
	DiscSkirt = { PinMid = Vector3.new(0.0618, 0.3000, 0.0661), Across = Vector3.new(-0.90468, 0.00000, 0.42609), Up = Vector3.new(-0.06375, 0.98874, -0.13537), Far = 7, Columns = 10, Rows = 6, Width = 0.066, Length = 1.768 },
	OilSkirt = { PinMid = Vector3.new(0.3056, 0.3000, -0.1333), Across = Vector3.new(0.84727, 0.00000, 0.53117), Up = Vector3.new(-0.12658, 0.97119, 0.20190), Far = 13, Columns = 16, Rows = 7, Width = 0.588, Length = 1.853 },
	TileBell = { PinMid = Vector3.new(-0.0403, 0.3000, -0.0329), Across = Vector3.new(-0.89123, 0.00000, 0.45355), Up = Vector3.new(-0.02776, 0.99813, -0.05454), Far = 8, Columns = 15, Rows = 5, Width = 0.000, Length = 1.464 },
	RuneKilt = { PinMid = Vector3.new(-0.2790, 0.3000, -0.1166), Across = Vector3.new(-0.84596, 0.00000, 0.53325), Up = Vector3.new(0.18068, 0.94085, 0.28663), Far = 8, Columns = 16, Rows = 5, Width = 0.026, Length = 1.490 },
	ParadeCoat = { PinMid = Vector3.new(0.3771, 0.3000, -0.0444), Across = Vector3.new(0.69425, 0.00000, 0.71973), Up = Vector3.new(-0.12594, 0.98457, 0.12149), Far = 11, Columns = 16, Rows = 7, Width = 0.143, Length = 2.134 },
	PinnedSkirt = { PinMid = Vector3.new(-0.2284, 0.3000, -0.0283), Across = Vector3.new(-0.75078, 0.00000, 0.66055), Up = Vector3.new(-0.00990, 0.99989, -0.01126), Far = 8, Columns = 17, Rows = 7, Width = 0.025, Length = 1.027 },
	LivingSkirt = { PinMid = Vector3.new(-0.0429, 0.3000, -0.0366), Across = Vector3.new(-0.89342, 0.00000, 0.44922), Up = Vector3.new(0.02918, 0.99789, 0.05804), Far = 7, Columns = 13, Rows = 6, Width = 0.037, Length = 1.700 },
	ScaleCoat = { PinMid = Vector3.new(0.3940, 0.3000, -0.0515), Across = Vector3.new(0.69883, 0.00000, 0.71529), Up = Vector3.new(-0.19490, 0.96216, 0.19042), Far = 11, Columns = 16, Rows = 6, Width = 0.107, Length = 1.597 },
	PlatedKilt = { PinMid = Vector3.new(0.0000, 0.3000, -0.0000), Across = Vector3.new(-0.99939, 0.00000, 0.03490), Up = Vector3.new(-0.01034, 0.95513, -0.29602), Far = 14, Columns = 19, Rows = 6, Width = 0.064, Length = 1.358 },
	CopperDexSkirt = { PinMid = Vector3.new(-0.5033, 0.0600, -0.4798), Across = Vector3.new(-0.99430, 0.00000, 0.10666), Up = Vector3.new(0.06565, 0.78816, 0.61196), Far = 6, Columns = 6, Rows = 5, Width = 0.556, Length = 1.230 },
	CopperArcaneSkirt = { PinMid = Vector3.new(-0.0031, 0.0600, -0.0836), Across = Vector3.new(-0.98177, 0.00000, 0.19007), Up = Vector3.new(0.00812, 0.99909, 0.04194), Far = 8, Columns = 15, Rows = 6, Width = 0.000, Length = 1.267 },
	CrimsonSteelDexSkirt = { PinMid = Vector3.new(0.0322, 0.0600, 0.1534), Across = Vector3.new(-0.96204, 0.00000, 0.27292), Up = Vector3.new(-0.06965, 0.96689, -0.24550), Far = 9, Columns = 15, Rows = 5, Width = 0.032, Length = 0.704 },
	CrimsonSteelArcaneSkirt = { PinMid = Vector3.new(0.4439, 0.0600, -0.1048), Across = Vector3.new(0.74549, 0.00000, 0.66652), Up = Vector3.new(-0.17573, 0.96462, 0.19655), Far = 19, Columns = 26, Rows = 6, Width = 0.018, Length = 1.341 },
	PlatinumDexSkirt = { PinMid = Vector3.new(0.0000, 0.0600, 0.0293), Across = Vector3.new(1.00000, 0.00000, -0.00000), Up = Vector3.new(0.00000, 0.99998, -0.00566), Far = 8, Columns = 8, Rows = 6, Width = 1.680, Length = 0.961 },
	PlatinumArcaneSkirt = { PinMid = Vector3.new(-0.4080, 0.0600, -0.1048), Across = Vector3.new(-0.77009, 0.00000, 0.63793), Up = Vector3.new(0.12349, 0.98109, 0.14907), Far = 10, Columns = 22, Rows = 6, Width = 0.009, Length = 1.839 },
	SteelDexSkirt = { PinMid = Vector3.new(0.2687, 0.0600, -0.1412), Across = Vector3.new(0.86670, 0.00000, 0.49884), Up = Vector3.new(-0.11195, 0.97449, 0.19451), Far = 13, Columns = 16, Rows = 6, Width = 0.739, Length = 1.666 },
	IronDexSkirt = { PinMid = Vector3.new(0.0000, 0.0600, -0.2261), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.98493, 0.17295), Far = 6, Columns = 6, Rows = 6, Width = 1.814, Length = 1.675 },
	IronArcaneSkirt = { PinMid = Vector3.new(-0.0721, 0.0600, -0.0197), Across = Vector3.new(-0.82961, 0.00000, 0.55835), Up = Vector3.new(0.08757, 0.98762, 0.13012), Far = 8, Columns = 18, Rows = 6, Width = 0.075, Length = 1.913 },
	ColdIronDexSkirt = { PinMid = Vector3.new(-0.0197, 0.0600, -0.0121), Across = Vector3.new(-0.87695, 0.00000, 0.48058), Up = Vector3.new(0.06382, 0.99114, 0.11645), Far = 9, Columns = 17, Rows = 5, Width = 0.000, Length = 0.812 },
	ColdIronArcaneSkirt = { PinMid = Vector3.new(-0.2315, 0.0600, -0.0169), Across = Vector3.new(-0.69790, 0.00000, 0.71620), Up = Vector3.new(0.09046, 0.99199, 0.08815), Far = 11, Columns = 19, Rows = 6, Width = 0.083, Length = 1.837 },
	AdamantineDexSkirt = { PinMid = Vector3.new(0.3816, 0.0600, -0.0483), Across = Vector3.new(0.70084, 0.00000, 0.71331), Up = Vector3.new(-0.25662, 0.93305, 0.25213), Far = 15, Columns = 22, Rows = 4, Width = 0.143, Length = 0.718 },
	AdamantineArcaneSkirt = { PinMid = Vector3.new(-0.3268, 0.0600, -0.0502), Across = Vector3.new(-0.74446, 0.00000, 0.66766), Up = Vector3.new(0.10380, 0.98784, 0.11574), Far = 11, Columns = 22, Rows = 6, Width = 0.020, Length = 1.875 },
	SilverDexSkirt = { PinMid = Vector3.new(0.3494, 0.0600, -0.0444), Across = Vector3.new(0.71550, 0.00000, 0.69861), Up = Vector3.new(-0.14472, 0.97831, 0.14822), Far = 11, Columns = 16, Rows = 5, Width = 0.254, Length = 1.268 },
	SilverArcaneSkirt = { PinMid = Vector3.new(-0.0403, 0.0600, -0.0329), Across = Vector3.new(-0.89123, 0.00000, 0.45355), Up = Vector3.new(0.00328, 0.99997, 0.00644), Far = 8, Columns = 15, Rows = 6, Width = 0.000, Length = 1.960 },
	GoldDexSkirt = { PinMid = Vector3.new(0.0027, 0.0600, -0.1256), Across = Vector3.new(-0.99055, 0.00000, -0.13717), Up = Vector3.new(0.01202, 0.99616, -0.08677), Far = 11, Columns = 18, Rows = 5, Width = 0.000, Length = 1.113 },
	GoldArcaneSkirt = { PinMid = Vector3.new(-0.3581, 0.0600, -0.0640), Across = Vector3.new(-0.74934, 0.00000, 0.66218), Up = Vector3.new(0.22311, 0.94153, 0.25248), Far = 12, Columns = 23, Rows = 6, Width = 0.056, Length = 1.789 },
	ObsidianDexSkirt = { PinMid = Vector3.new(0.3361, 0.0600, -0.0774), Across = Vector3.new(0.78187, 0.00000, 0.62344), Up = Vector3.new(-0.18358, 0.95566, 0.23023), Far = 25, Columns = 32, Rows = 5, Width = 0.603, Length = 0.740 },
	ObsidianArcaneSkirt = { PinMid = Vector3.new(-0.3128, 0.0600, -0.1040), Across = Vector3.new(-0.82132, 0.00000, 0.57046), Up = Vector3.new(0.11685, 0.97880, 0.16824), Far = 12, Columns = 33, Rows = 6, Width = 0.065, Length = 1.511 },
	MithralDexSkirt = { PinMid = Vector3.new(-0.2934, 0.0600, -0.0606), Across = Vector3.new(-0.78266, 0.00000, 0.62245), Up = Vector3.new(0.19796, 0.94808, 0.24891), Far = 11, Columns = 27, Rows = 4, Width = 0.022, Length = 0.797 },
	MithralArcaneSkirt = { PinMid = Vector3.new(-0.0403, 0.0600, -0.0329), Across = Vector3.new(-0.89123, 0.00000, 0.45355), Up = Vector3.new(0.00038, 1.00000, 0.00074), Far = 8, Columns = 15, Rows = 6, Width = 0.000, Length = 1.911 },
	TornScarf = { PinMid = Vector3.new(-0.4000, 0.6000, 0.7200), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99552, -0.09457), Far = 3, Columns = 3, Rows = 7, Width = 0.540, Length = 2.011 },
	LeafMantle = { PinMid = Vector3.new(0.0000, 0.6400, 0.6000), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.98904, -0.14762), Far = 5, Columns = 5, Rows = 7, Width = 1.800, Length = 2.863 },
	ArmCloakNight = { PinMid = Vector3.new(0.0797, 0.3400, -0.0189), Across = Vector3.new(0.47402, 0.00000, 0.88051), Up = Vector3.new(-0.08028, 0.99584, 0.04322), Far = 7, Columns = 7, Rows = 4, Width = 1.127, Length = 1.147 },
	CopperMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	CopperDexLadySkirt = { PinMid = Vector3.new(0.1983, 0.0600, -0.0057), Across = Vector3.new(0.60586, 0.00000, 0.79557), Up = Vector3.new(-0.32085, 0.91507, 0.24434), Far = 11, Columns = 13, Rows = 5, Width = 1.000, Length = 1.209 },
	CopperArcaneLadySkirt = { PinMid = Vector3.new(0.0394, 0.0600, 0.0328), Across = Vector3.new(-0.89211, 0.00000, 0.45182), Up = Vector3.new(-0.00863, 0.99982, -0.01704), Far = 9, Columns = 16, Rows = 7, Width = 0.000, Length = 1.387 },
	IronMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	IronDexLadySkirt = { PinMid = Vector3.new(0.0000, 0.0600, -0.4502), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.97510, 0.22176), Far = 6, Columns = 6, Rows = 6, Width = 1.560, Length = 1.569 },
	IronArcaneLadySkirt = { PinMid = Vector3.new(-0.1324, 0.0600, -0.0542), Across = Vector3.new(-0.85328, 0.00000, 0.52146), Up = Vector3.new(0.08758, 0.98579, 0.14332), Far = 10, Columns = 24, Rows = 7, Width = 0.105, Length = 1.960 },
	SteelMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	SteelDexLadySkirt = { PinMid = Vector3.new(0.2515, 0.0600, -0.0234), Across = Vector3.new(0.71704, 0.00000, 0.69704), Up = Vector3.new(-0.21858, 0.94956, 0.22485), Far = 11, Columns = 16, Rows = 5, Width = 0.497, Length = 1.042 },
	SteelArcaneLadySkirt = { PinMid = Vector3.new(-0.2208, 0.0600, -0.0119), Across = Vector3.new(-0.66882, 0.00000, 0.74342), Up = Vector3.new(0.10565, 0.98985, 0.09505), Far = 10, Columns = 20, Rows = 7, Width = 0.000, Length = 1.763 },
	ColdIronMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	ColdIronDexLadySkirt = { PinMid = Vector3.new(-0.0051, 0.0600, -0.0214), Across = Vector3.new(-0.94735, 0.00000, 0.32020), Up = Vector3.new(-0.00728, 0.99974, -0.02155), Far = 8, Columns = 13, Rows = 4, Width = 0.000, Length = 0.720 },
	ColdIronArcaneLadySkirt = { PinMid = Vector3.new(0.3561, 0.0600, -0.0229), Across = Vector3.new(0.62700, 0.00000, 0.77902), Up = Vector3.new(-0.17094, 0.97563, 0.13758), Far = 9, Columns = 14, Rows = 7, Width = 0.071, Length = 1.912 },
	CrimsonSteelMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	CrimsonSteelDexLadySkirt = { PinMid = Vector3.new(0.0000, 0.0600, 0.5073), Across = Vector3.new(1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.94204, -0.33551), Far = 8, Columns = 8, Rows = 5, Width = 0.851, Length = 1.053 },
	CrimsonSteelArcaneLadySkirt = { PinMid = Vector3.new(0.4163, 0.0600, -0.0514), Across = Vector3.new(0.68024, 0.00000, 0.73299), Up = Vector3.new(-0.16533, 0.97423, 0.15343), Far = 17, Columns = 24, Rows = 7, Width = 0.018, Length = 1.249 },
	MithralMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	MithralDexLadySkirt = { PinMid = Vector3.new(-0.3341, 0.0600, -0.0737), Across = Vector3.new(-0.77819, 0.00000, 0.62803), Up = Vector3.new(0.24839, 0.91846, 0.30778), Far = 10, Columns = 24, Rows = 4, Width = 0.010, Length = 0.716 },
	MithralArcaneLadySkirt = { PinMid = Vector3.new(-0.1428, 0.0600, -0.0712), Across = Vector3.new(-0.86529, 0.00000, 0.50127), Up = Vector3.new(0.04149, 0.99657, 0.07161), Far = 12, Columns = 26, Rows = 7, Width = 0.105, Length = 1.927 },
	AdamantineMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	AdamantineDexLadySkirt = { PinMid = Vector3.new(0.1384, 0.0600, -0.1331), Across = Vector3.new(0.90593, 0.00000, 0.42343), Up = Vector3.new(-0.08600, 0.97916, 0.18400), Far = 12, Columns = 14, Rows = 4, Width = 1.260, Length = 0.912 },
	AdamantineArcaneLadySkirt = { PinMid = Vector3.new(-0.3919, 0.0600, -0.0656), Across = Vector3.new(-0.72882, 0.00000, 0.68470), Up = Vector3.new(0.11660, 0.98539, 0.12411), Far = 11, Columns = 27, Rows = 7, Width = 0.018, Length = 1.874 },
	SilverMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	SilverDexLadySkirt = { PinMid = Vector3.new(0.1050, 0.0600, -0.0220), Across = Vector3.new(0.80996, 0.00000, 0.58648), Up = Vector3.new(-0.13748, 0.97214, 0.18986), Far = 9, Columns = 10, Rows = 6, Width = 1.595, Length = 0.764 },
	SilverArcaneLadySkirt = { PinMid = Vector3.new(-0.0403, 0.0600, -0.0329), Across = Vector3.new(-0.89123, 0.00000, 0.45355), Up = Vector3.new(-0.00171, 0.99999, -0.00336), Far = 8, Columns = 15, Rows = 7, Width = 0.000, Length = 1.956 },
	GoldMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	GoldDexLadySkirt = { PinMid = Vector3.new(0.0048, 0.0600, -0.1410), Across = Vector3.new(-0.98808, 0.00000, -0.15393), Up = Vector3.new(-0.00669, 0.99906, 0.04292), Far = 13, Columns = 22, Rows = 6, Width = 0.000, Length = 1.010 },
	GoldArcaneLadySkirt = { PinMid = Vector3.new(-0.3393, 0.0600, -0.0736), Across = Vector3.new(-0.77520, 0.00000, 0.63172), Up = Vector3.new(0.18451, 0.95639, 0.22642), Far = 9, Columns = 19, Rows = 7, Width = 0.040, Length = 1.874 },
	PlatinumMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	PlatinumDexLadySkirt = { PinMid = Vector3.new(0.0000, 0.0600, 0.3548), Across = Vector3.new(1.00000, 0.00000, -0.00000), Up = Vector3.new(-0.00000, 0.95295, -0.30313), Far = 10, Columns = 10, Rows = 7, Width = 1.756, Length = 1.253 },
	PlatinumArcaneLadySkirt = { PinMid = Vector3.new(-0.1652, 0.0600, -0.0121), Across = Vector3.new(-0.71529, 0.00000, 0.69882), Up = Vector3.new(0.06321, 0.99590, 0.06470), Far = 12, Columns = 20, Rows = 7, Width = 0.137, Length = 1.915 },
	ObsidianMedLadySkirt = { PinMid = Vector3.new(0.3014, 0.0600, -0.0093), Across = Vector3.new(0.55870, 0.00000, 0.82937), Up = Vector3.new(-0.24276, 0.95620, 0.16354), Far = 8, Columns = 12, Rows = 4, Width = 0.071, Length = 1.015 },
	ObsidianDexLadySkirt = { PinMid = Vector3.new(0.2459, 0.0600, -0.0625), Across = Vector3.new(0.80970, 0.00000, 0.58684), Up = Vector3.new(-0.17130, 0.95645, 0.23635), Far = 27, Columns = 32, Rows = 5, Width = 1.077, Length = 0.679 },
	ObsidianArcaneLadySkirt = { PinMid = Vector3.new(-0.3128, 0.0600, -0.1040), Across = Vector3.new(-0.82132, 0.00000, 0.57046), Up = Vector3.new(0.11498, 0.97948, 0.16555), Far = 12, Columns = 33, Rows = 7, Width = 0.065, Length = 1.552 },
	ScarfCape = { PinMid = Vector3.new(-0.4200, 0.7200, 0.7000), Across = Vector3.new(-0.99990, 0.00000, 0.01411), Up = Vector3.new(-0.00060, 0.99910, -0.04251), Far = 3, Columns = 3, Rows = 6, Width = 0.600, Length = 2.352 },
	BearPelt = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99098, -0.13399), Far = 5, Columns = 5, Rows = 7, Width = 1.720, Length = 1.798 },
	WolfPelt = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.98161, -0.19091), Far = 5, Columns = 5, Rows = 7, Width = 1.480, Length = 1.263 },
	AlphaPelt = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.96742, -0.25316), Far = 5, Columns = 5, Rows = 7, Width = 1.560, Length = 1.671 },
	MendedCloak = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99005, -0.14075), Far = 5, Columns = 5, Rows = 7, Width = 1.680, Length = 2.712 },
	LeafCloak = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.96961, -0.24465), Far = 5, Columns = 5, Rows = 7, Width = 1.920, Length = 2.817 },
	LeafTrain = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.98361, -0.18031), Far = 5, Columns = 5, Rows = 7, Width = 1.600, Length = 3.247 },
	WyrmTail = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.96813, -0.25044), Far = 5, Columns = 5, Rows = 7, Width = 0.880, Length = 2.812 },
	SealCape = { PinMid = Vector3.new(-0.5200, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.98378, -0.17938), Far = 5, Columns = 5, Rows = 7, Width = 0.800, Length = 2.134 },
	FurMantle = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.96719, -0.25405), Far = 5, Columns = 5, Rows = 7, Width = 1.840, Length = 1.344 },
	WovenCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99203, -0.12597), Far = 5, Columns = 5, Rows = 7, Width = 1.040, Length = 2.550 },
	LeafCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99038, -0.13836), Far = 5, Columns = 5, Rows = 7, Width = 1.240, Length = 2.757 },
	RuledCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99376, -0.11158), Far = 5, Columns = 5, Rows = 7, Width = 1.080, Length = 2.878 },
	FinCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.97857, -0.20591), Far = 5, Columns = 5, Rows = 7, Width = 0.680, Length = 2.150 },
	FlameCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99385, -0.11072), Far = 5, Columns = 5, Rows = 7, Width = 1.040, Length = 2.717 },
	ClaimedCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99062, -0.13664), Far = 5, Columns = 5, Rows = 7, Width = 1.080, Length = 2.502 },
	WindowCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99104, -0.13355), Far = 7, Columns = 7, Rows = 7, Width = 1.040, Length = 2.643 },
	StrapCape = { PinMid = Vector3.new(0.1900, 0.4600, 0.7400), Across = Vector3.new(1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99837, -0.05705), Far = 6, Columns = 8, Rows = 7, Width = 0.340, Length = 2.454 },
	TrainCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.98583, -0.16777), Far = 5, Columns = 5, Rows = 7, Width = 1.240, Length = 3.010 },
	SpineCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.7200), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99084, -0.13504), Far = 5, Columns = 5, Rows = 7, Width = 0.720, Length = 2.602 },
	SunCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99296, -0.11846), Far = 5, Columns = 5, Rows = 7, Width = 1.080, Length = 2.882 },
	OathCape = { PinMid = Vector3.new(0.0000, 0.7600, 0.6800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99550, -0.09481), Far = 5, Columns = 5, Rows = 7, Width = 1.320, Length = 2.967 },
	StormCape = { PinMid = Vector3.new(0.0000, 0.6800, 0.7400), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99434, -0.10627), Far = 5, Columns = 5, Rows = 7, Width = 1.320, Length = 2.644 },
	BoneCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99238, -0.12320), Far = 7, Columns = 7, Rows = 7, Width = 1.040, Length = 2.721 },
	RuneCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99251, -0.12216), Far = 5, Columns = 5, Rows = 7, Width = 1.040, Length = 2.632 },
	LaurelCape = { PinMid = Vector3.new(0.0000, 0.6000, 0.5800), Across = Vector3.new(-1.00000, 0.00000, 0.00000), Up = Vector3.new(0.00000, 0.99203, -0.12597), Far = 5, Columns = 5, Rows = 7, Width = 1.040, Length = 2.552 },
	ArmCloakMended = { PinMid = Vector3.new(0.0797, 0.3400, -0.0189), Across = Vector3.new(0.47402, 0.00000, 0.88051), Up = Vector3.new(-0.08839, 0.99495, 0.04759), Far = 7, Columns = 7, Rows = 4, Width = 1.127, Length = 1.053 },
	ArmCloakAsh = { PinMid = Vector3.new(0.0797, 0.3400, -0.0189), Across = Vector3.new(0.47402, 0.00000, 0.88051), Up = Vector3.new(-0.08839, 0.99495, 0.04759), Far = 7, Columns = 7, Rows = 4, Width = 1.127, Length = 1.053 },
	ArmCloakWing = { PinMid = Vector3.new(0.0797, 0.3400, -0.0189), Across = Vector3.new(0.47402, 0.00000, 0.88051), Up = Vector3.new(-0.10136, 0.99335, 0.05457), Far = 7, Columns = 7, Rows = 4, Width = 1.127, Length = 1.139 },
	ArmCloakRoad = { PinMid = Vector3.new(0.0797, 0.3400, -0.0189), Across = Vector3.new(0.47402, 0.00000, 0.88051), Up = Vector3.new(-0.08839, 0.99495, 0.04759), Far = 7, Columns = 7, Rows = 4, Width = 1.127, Length = 1.053 },
	ArmCloakRib = { PinMid = Vector3.new(0.0797, 0.3400, -0.0189), Across = Vector3.new(0.47402, 0.00000, 0.88051), Up = Vector3.new(-0.10536, 0.99282, 0.05672), Far = 7, Columns = 7, Rows = 4, Width = 1.127, Length = 1.102 },
	ArmCloakLace = { PinMid = Vector3.new(0.1134, 0.6600, -0.0269), Across = Vector3.new(0.47402, 0.00000, 0.88051), Up = Vector3.new(-0.06889, 0.99693, 0.03709), Far = 7, Columns = 7, Rows = 4, Width = 1.604, Length = 1.319 },
	ArmCloakLeaf = { PinMid = Vector3.new(0.0797, 0.3400, -0.0189), Across = Vector3.new(0.47402, 0.00000, 0.88051), Up = Vector3.new(-0.08839, 0.99495, 0.04759), Far = 7, Columns = 7, Rows = 4, Width = 1.127, Length = 1.053 },
}
]==])
script("ModuleScript", RS, "ClothSetDrapes", [==[--!strict
-- ClothSetDrapes: the real cloth (ClothData kinds) each armour set's chest piece wears, by look.set.
-- Dependencies: none (data). Generated by roblox/tools/make_armour_items.py from DRAPES in the armour model files: do not edit by hand.
-- Public API: the table { [set] = { { kind = string, color = Color3 } } }, read by ClothWear.drapesFor.

local function hex(h: string): Color3 return Color3.fromHex(h) end

return {
	Adamantine = { { kind = "ArmingSkirtStep", color = hex("#CB9670") } },
	AdamantineArcane = { { kind = "AdamantineArcaneSkirt", color = hex("#FFFFFF") } },
	AdamantineArcaneLady = { { kind = "AdamantineArcaneLadySkirt", color = hex("#FFFFFF") } },
	AdamantineDex = { { kind = "AdamantineDexSkirt", color = hex("#FFFFFF") } },
	AdamantineDexLady = { { kind = "AdamantineDexLadySkirt", color = hex("#FFFFFF") } },
	AdamantineMed = { { kind = "ArmingSkirt", color = hex("#86634A") } },
	AdamantineMedLady = { { kind = "AdamantineMedLadySkirt", color = hex("#FFFFFF") } },
	Aesir = { { kind = "BronzeCoat", color = hex("#FFFFFF") }, { kind = "RuneCape", color = hex("#FFFFFF") } },
	AesirLady = { { kind = "ScaleCoat", color = hex("#FFFFFF") }, { kind = "FurMantle", color = hex("#FFFFFF") } },
	AlphaWolf = { { kind = "ScarCoat", color = hex("#FFFFFF") } },
	AlphaWolfLady = { { kind = "AlphaCoat", color = hex("#FFFFFF") }, { kind = "AlphaPelt", color = hex("#FFFFFF") } },
	Arrendell = { { kind = "LeafSkirt", color = hex("#FFFFFF") }, { kind = "ArmCloakLeaf", color = hex("#FFFFFF") } },
	ArrendellLady = { { kind = "LivingSkirt", color = hex("#FFFFFF") } },
	Astorre = { { kind = "RuneApron", color = hex("#FFFFFF") } },
	AstorreLady = { { kind = "RuneKilt", color = hex("#FFFFFF") } },
	Bear = { { kind = "BearCoat", color = hex("#FFFFFF") } },
	BearLady = { { kind = "ClawCoat", color = hex("#FFFFFF") }, { kind = "BearPelt", color = hex("#FFFFFF") } },
	Boar = { { kind = "BoarCoat", color = hex("#FFFFFF") } },
	BoarLady = { { kind = "BeaterJacket", color = hex("#FFFFFF") } },
	BornBetween = { { kind = "ClaimedSkirt", color = hex("#FFFFFF") }, { kind = "ClaimedCape", color = hex("#FFFFFF") } },
	BornBetweenLady = { { kind = "WaveSkirt", color = hex("#FFFFFF") } },
	Coachman = { { kind = "BoxCoat", color = hex("#FFFFFF") } },
	CoachmanLady = { { kind = "DrivingCoat", color = hex("#FFFFFF") } },
	ColdIron = { { kind = "ArmingSkirt", color = hex("#C4BAA6") } },
	ColdIronArcane = { { kind = "ColdIronArcaneSkirt", color = hex("#FFFFFF") } },
	ColdIronArcaneLady = { { kind = "ColdIronArcaneLadySkirt", color = hex("#FFFFFF") } },
	ColdIronDex = { { kind = "ColdIronDexSkirt", color = hex("#FFFFFF") } },
	ColdIronDexLady = { { kind = "ColdIronDexLadySkirt", color = hex("#FFFFFF") } },
	ColdIronLady = { { kind = "SentinelCoat", color = hex("#FFFFFF") } },
	ColdIronMed = { { kind = "ArmingSkirt", color = hex("#C4BAA6") } },
	ColdIronMedLady = { { kind = "ColdIronMedLadySkirt", color = hex("#FFFFFF") } },
	Copper = { { kind = "ArmingSkirt", color = hex("#C08E48") }, { kind = "ArmCloak", color = hex("#83C4AE") } },
	CopperArcane = { { kind = "CopperArcaneSkirt", color = hex("#FFFFFF") } },
	CopperArcaneLady = { { kind = "CopperArcaneLadySkirt", color = hex("#FFFFFF") } },
	CopperDex = { { kind = "CopperDexSkirt", color = hex("#FFFFFF") } },
	CopperDexLady = { { kind = "CopperDexLadySkirt", color = hex("#FFFFFF") } },
	CopperLady = { { kind = "CaravanTunic", color = hex("#FFFFFF") }, { kind = "ScarfCape", color = hex("#FFFFFF") } },
	CopperMed = { { kind = "ArmingSkirt", color = hex("#C08E48") } },
	CopperMedLady = { { kind = "CopperMedLadySkirt", color = hex("#FFFFFF") } },
	CrimsonSteel = { { kind = "ArmingSkirt", color = hex("#40363A") } },
	CrimsonSteelArcane = { { kind = "CrimsonSteelArcaneSkirt", color = hex("#FFFFFF") } },
	CrimsonSteelArcaneLady = { { kind = "CrimsonSteelArcaneLadySkirt", color = hex("#FFFFFF") } },
	CrimsonSteelDex = { { kind = "CrimsonSteelDexSkirt", color = hex("#FFFFFF") } },
	CrimsonSteelDexLady = { { kind = "CrimsonSteelDexLadySkirt", color = hex("#FFFFFF") } },
	CrimsonSteelLady = { { kind = "DuellistCoat", color = hex("#FFFFFF") } },
	CrimsonSteelMed = { { kind = "ArmingSkirt", color = hex("#40363A") } },
	CrimsonSteelMedLady = { { kind = "CrimsonSteelMedLadySkirt", color = hex("#FFFFFF") } },
	Deer = { { kind = "DeerCoat", color = hex("#FFFFFF") } },
	DeerLady = { { kind = "FawnTunic", color = hex("#FFFFFF") } },
	FellLegion = { { kind = "BoneCoat", color = hex("#FFFFFF") }, { kind = "BoneCape", color = hex("#FFFFFF") } },
	FellLegionLady = { { kind = "ParadeCoat", color = hex("#FFFFFF") } },
	FirstFlame = { { kind = "EmberRobe", color = hex("#FFFFFF") }, { kind = "FlameCape", color = hex("#FFFFFF") } },
	FirstFlameLady = { { kind = "FlameRobe", color = hex("#FFFFFF") } },
	Gladiator = { { kind = "TonguedKilt", color = hex("#FFFFFF") }, { kind = "LaurelCape", color = hex("#FFFFFF") } },
	GladiatorLady = { { kind = "PlatedKilt", color = hex("#FFFFFF") } },
	Gold = { { kind = "ArmingSkirtPleat", color = hex("#E4D8BA") } },
	GoldArcane = { { kind = "GoldArcaneSkirt", color = hex("#FFFFFF") } },
	GoldArcaneLady = { { kind = "GoldArcaneLadySkirt", color = hex("#FFFFFF") } },
	GoldDex = { { kind = "GoldDexSkirt", color = hex("#FFFFFF") } },
	GoldDexLady = { { kind = "GoldDexLadySkirt", color = hex("#FFFFFF") } },
	GoldLady = { { kind = "TemplePleats", color = hex("#FFFFFF") } },
	GoldMed = { { kind = "ArmingSkirt", color = hex("#E4D8BA") } },
	GoldMedLady = { { kind = "GoldMedLadySkirt", color = hex("#FFFFFF") } },
	Hare = { { kind = "HareCoat", color = hex("#FFFFFF") } },
	HareLady = { { kind = "RiderTails", color = hex("#FFFFFF") } },
	Inquisitor = { { kind = "OathCoat", color = hex("#FFFFFF") }, { kind = "OathCape", color = hex("#FFFFFF") } },
	InquisitorLady = { { kind = "SealCoat", color = hex("#FFFFFF") }, { kind = "SealCape", color = hex("#FFFFFF") } },
	Iron = { { kind = "ArmingSkirt", color = hex("#96483A") } },
	IronArcane = { { kind = "IronArcaneSkirt", color = hex("#FFFFFF") } },
	IronArcaneLady = { { kind = "IronArcaneLadySkirt", color = hex("#FFFFFF") } },
	IronDex = { { kind = "IronDexSkirt", color = hex("#FFFFFF") } },
	IronDexLady = { { kind = "IronDexLadySkirt", color = hex("#FFFFFF") } },
	IronLady = { { kind = "SmithApron", color = hex("#FFFFFF") } },
	IronMed = { { kind = "ArmingSkirt", color = hex("#96483A") } },
	IronMedLady = { { kind = "IronMedLadySkirt", color = hex("#FFFFFF") } },
	Ledger = { { kind = "RuledRobe", color = hex("#FFFFFF") }, { kind = "RuledCape", color = hex("#FFFFFF") } },
	LedgerLady = { { kind = "HourCoat", color = hex("#FFFFFF") } },
	Leviathan = { { kind = "RibCoat", color = hex("#FFFFFF") }, { kind = "ArmCloakRib", color = hex("#FFFFFF") } },
	LeviathanLady = { { kind = "OilSkirt", color = hex("#FFFFFF") } },
	Mithral = { { kind = "ArmingSkirtVine", color = hex("#B4C4A8") } },
	MithralArcane = { { kind = "MithralArcaneSkirt", color = hex("#FFFFFF") }, { kind = "LeafMantle", color = hex("#FFFFFF") } },
	MithralArcaneLady = { { kind = "MithralArcaneLadySkirt", color = hex("#FFFFFF") } },
	MithralDex = { { kind = "MithralDexSkirt", color = hex("#FFFFFF") } },
	MithralDexLady = { { kind = "MithralDexLadySkirt", color = hex("#FFFFFF") } },
	MithralLady = { { kind = "LeafPetals", color = hex("#FFFFFF") } },
	MithralMed = { { kind = "ArmingSkirt", color = hex("#B4C4A8") } },
	MithralMedLady = { { kind = "MithralMedLadySkirt", color = hex("#FFFFFF") } },
	Moonmarked = { { kind = "MoonCoat", color = hex("#FFFFFF") } },
	MoonmarkedLady = { { kind = "CrescentCoat", color = hex("#FFFFFF") } },
	Mourner = { { kind = "CinderRobe", color = hex("#FFFFFF") }, { kind = "LeafCape", color = hex("#FFFFFF") }, { kind = "ArmCloakAsh", color = hex("#FFFFFF") } },
	MournerLady = { { kind = "AshRobe", color = hex("#FFFFFF") }, { kind = "LeafCloak", color = hex("#FFFFFF") } },
	Nailwarden = { { kind = "NailedHide", color = hex("#FFFFFF") } },
	NailwardenLady = { { kind = "GiantCoat", color = hex("#FFFFFF") } },
	Noctyr = { { kind = "ArcadeRobe", color = hex("#FFFFFF") }, { kind = "WindowCape", color = hex("#FFFFFF") } },
	NoctyrLady = { { kind = "ButtressSkirt", color = hex("#FFFFFF") } },
	Obsidian = { { kind = "ArmingSkirtLong", color = hex("#6B696B") }, { kind = "ArmCloakTorn", color = hex("#6B696B") } },
	ObsidianArcane = { { kind = "ObsidianArcaneSkirt", color = hex("#FFFFFF") } },
	ObsidianArcaneLady = { { kind = "ObsidianArcaneLadySkirt", color = hex("#FFFFFF") } },
	ObsidianDex = { { kind = "ObsidianDexSkirt", color = hex("#FFFFFF") }, { kind = "TornScarf", color = hex("#FFFFFF") } },
	ObsidianDexLady = { { kind = "ObsidianDexLadySkirt", color = hex("#FFFFFF") } },
	ObsidianLady = { { kind = "GlassWrap", color = hex("#FFFFFF") } },
	ObsidianMed = { { kind = "ArmingSkirt", color = hex("#6B696B") } },
	ObsidianMedLady = { { kind = "ObsidianMedLadySkirt", color = hex("#FFFFFF") } },
	OdinUnit = { { kind = "PorcelainSkirt", color = hex("#FFFFFF") }, { kind = "StrapCape", color = hex("#FFFFFF") } },
	OdinUnitLady = { { kind = "UnitTails", color = hex("#FFFFFF") } },
	Platinum = { { kind = "ArmingSkirtLace", color = hex("#A871B2") }, { kind = "ArmCloak", color = hex("#8A5E92") } },
	PlatinumArcane = { { kind = "PlatinumArcaneSkirt", color = hex("#FFFFFF") } },
	PlatinumArcaneLady = { { kind = "PlatinumArcaneLadySkirt", color = hex("#FFFFFF") } },
	PlatinumDex = { { kind = "PlatinumDexSkirt", color = hex("#FFFFFF") } },
	PlatinumDexLady = { { kind = "PlatinumDexLadySkirt", color = hex("#FFFFFF") } },
	PlatinumLady = { { kind = "CourtTails", color = hex("#FFFFFF") } },
	PlatinumMed = { { kind = "ArmingSkirt", color = hex("#5E3E64") } },
	PlatinumMedLady = { { kind = "PlatinumMedLadySkirt", color = hex("#FFFFFF") } },
	Silver = { { kind = "ArmingSkirt", color = hex("#3A3A44") }, { kind = "ArmCloak", color = hex("#5A5C68") } },
	SilverArcane = { { kind = "SilverArcaneSkirt", color = hex("#FFFFFF") } },
	SilverArcaneLady = { { kind = "SilverArcaneLadySkirt", color = hex("#FFFFFF") } },
	SilverDex = { { kind = "SilverDexSkirt", color = hex("#FFFFFF") }, { kind = "ArmCloakNight", color = hex("#FFFFFF") } },
	SilverDexLady = { { kind = "SilverDexLadySkirt", color = hex("#FFFFFF") } },
	SilverLady = { { kind = "NightCoat", color = hex("#FFFFFF") } },
	SilverMed = { { kind = "ArmingSkirt", color = hex("#3A3A44") } },
	SilverMedLady = { { kind = "SilverMedLadySkirt", color = hex("#FFFFFF") } },
	Steel = { { kind = "FoldedCape", color = hex("#2A3C66") }, { kind = "ArmingSkirtVine", color = hex("#4E6CB8") }, { kind = "FoldedTabard", color = hex("#2A3C66") }, { kind = "ArmCloakGilt", color = hex("#FFFFFF") } },
	SteelArcane = { { kind = "ArmingSkirtLong", color = hex("#2A3C66") }, { kind = "FoldedCape", color = hex("#2A3C66") } },
	SteelArcaneLady = { { kind = "SteelArcaneLadySkirt", color = hex("#FFFFFF") } },
	SteelDex = { { kind = "SteelDexSkirt", color = hex("#FFFFFF") } },
	SteelDexLady = { { kind = "SteelDexLadySkirt", color = hex("#FFFFFF") } },
	SteelLady = { { kind = "LadyGown", color = hex("#FFFFFF") } },
	SteelMed = { { kind = "ArmingSkirt", color = hex("#3C528A") } },
	SteelMedLady = { { kind = "SteelMedLadySkirt", color = hex("#FFFFFF") } },
	Steelmaw = { { kind = "SplitSkirtLong", color = hex("#4A4644") } },
	StormWall = { { kind = "TileSkirt", color = hex("#FFFFFF") }, { kind = "StormCape", color = hex("#FFFFFF") } },
	StormWallLady = { { kind = "TileBell", color = hex("#FFFFFF") } },
	Thane = { { kind = "MendedSkirt", color = hex("#FFFFFF") }, { kind = "ArmCloakMended", color = hex("#FFFFFF") } },
	ThaneLady = { { kind = "GrudgeSkirt", color = hex("#FFFFFF") }, { kind = "MendedCloak", color = hex("#FFFFFF") } },
	Tide = { { kind = "FinRobe", color = hex("#FFFFFF") }, { kind = "FinCape", color = hex("#FFFFFF") } },
	TideLady = { { kind = "FinSkirt", color = hex("#FFFFFF") } },
	UnnamedKing = { { kind = "TwigRobe", color = hex("#FFFFFF") }, { kind = "TrainCape", color = hex("#FFFFFF") } },
	UnnamedKingLady = { { kind = "KingRobe", color = hex("#FFFFFF") }, { kind = "LeafTrain", color = hex("#FFFFFF") } },
	Uruk = { { kind = "TuftedSkirt", color = hex("#FFFFFF") }, { kind = "WovenCape", color = hex("#FFFFFF") } },
	UrukLady = { { kind = "FleeceSkirt", color = hex("#FFFFFF") } },
	Vanguard = { { kind = "ArmingSkirt", color = hex("#8E2636") }, { kind = "FoldedCape", color = hex("#8E2636") } },
	VanguardLady = { { kind = "CrestCoat", color = hex("#FFFFFF") } },
	Vessina = { { kind = "LaceCoat", color = hex("#FFFFFF") }, { kind = "ArmCloakLace", color = hex("#FFFFFF") } },
	VessinaLady = { { kind = "PinnedSkirt", color = hex("#FFFFFF") } },
	Viatic = { { kind = "CoinCoat", color = hex("#FFFFFF") }, { kind = "ArmCloakRoad", color = hex("#FFFFFF") } },
	ViaticLady = { { kind = "DiscSkirt", color = hex("#FFFFFF") } },
	WallPaladin = { { kind = "SunSurcoat", color = hex("#FFFFFF") }, { kind = "SunCape", color = hex("#FFFFFF") } },
	WallPaladinLady = { { kind = "WallSurcoat", color = hex("#FFFFFF") } },
	Warden = { { kind = "ArmingSkirt", color = hex("#74876A") }, { kind = "FoldedTabard", color = hex("#74876A") } },
	WardenLady = { { kind = "PathSurcoat", color = hex("#FFFFFF") } },
	Warlord = { { kind = "ArmingSkirtLong", color = hex("#54202E") }, { kind = "TornCape", color = hex("#5E2232") } },
	WarlordLady = { { kind = "BannerCoat", color = hex("#FFFFFF") } },
	Wayfarer = { { kind = "SplitSkirtKnee", color = hex("#8A6240") } },
	WayfarerLady = { { kind = "RidingSkirt", color = hex("#FFFFFF") } },
	Wolf = { { kind = "PackCoat", color = hex("#FFFFFF") } },
	WolfLady = { { kind = "WolfCoat", color = hex("#FFFFFF") }, { kind = "WolfPelt", color = hex("#FFFFFF") } },
	Wyrmscale = { { kind = "ShedSkirt", color = hex("#FFFFFF") }, { kind = "SpineCape", color = hex("#FFFFFF") }, { kind = "ArmCloakWing", color = hex("#FFFFFF") } },
	WyrmscaleLady = { { kind = "WyrmCoat", color = hex("#FFFFFF") }, { kind = "WyrmTail", color = hex("#FFFFFF") } },
} :: { [string]: { { kind: string, color: Color3 } } }
]==])
script("ModuleScript", RS, "ClothSolver", [==[--!strict
-- ClothSolver: the cloth mathematics, free of any instance: a grid of points hung from a pinned top row.
-- Dependencies: the Luau vector library only (so it also runs in the offline tests).
-- Public API: ClothSolver.new(rest, cols, rows, cfg) -> Cloth, ClothSolver.drape(...) -> Hang, ClothSolver.step(cloth, pins, dt, env), ClothSolver.hang(cloth, pins),
-- ClothSolver.tailBlocks(origin, x, y, z, lo, hi) -> { Box }

local ClothSolver = {}

export type Config = {
	Gravity: number, -- studs/s^2, downward
	Damping: number, -- share of its velocity against its own pin lost per second (its swing, not the body's walk)
	Drag: number, -- how hard the air drags the cloth along (per second)
	Iterations: number, -- constraint passes per substep
	Stretch: number, -- 0..1 how fully a link is pulled back to its length per pass
	Bend: number, -- 0..1 how strongly a point is kept from folding onto the one two rows up
	Fold: number?, -- 0..1 the length two links in a row keep at least, against folding (Bend)
	Step: number, -- about how long a substep is, seconds; every frame gets at least one
	MaxSteps: number, -- substeps per frame at most; the rest of the time is dropped
	Teleport: number, -- studs a pin may jump in one frame before the cloth is re-hung
	MaxStretch: number, -- a link is never left longer than this many times its length
}
export type Capsule = { a: vector, b: vector, radius: number }
-- outward: optional, one unit vector per column pointing away from the body; no point may go further than `inward` studs
-- to the body's side of its own pin. This is what stops a cape wrapping round to the chest in a hard sidestep.
-- boxes: optional solid blocks (limbs with their armour). A point whose outward line runs through a block is moved out
-- of its far face, so a sheet can never end up inside a leg or on the body's side of it. Needs `outward`.
-- late: capsules checked on the last pass only (many small ones, such as the points of a cloth worn underneath).
-- fall: optional, one vector per column: which way it falls and how hard (1 = Gravity), instead of straight down.
-- hang: optional, how each column falls from its pin over the limbs (ClothSolver.drape), instead of `boxes`. No point may lie
-- further in or lower than that, and `hold` draws the sheet to it.
-- Blocks are also a last-pass check: they have the final word, the capsules shape the drape on the way there.
export type Box = { centre: vector, x: vector, y: vector, z: vector, half: vector, room: number? } -- room: how much of `half` is air round the limb
export type Env = { wind: vector, capsules: { Capsule }, flutter: number, outward: { vector }?, inward: number?, boxes: { Box }?, late: { Capsule }?, fall: { vector }?, hang: Hang? }
-- Per column: `out` away from the body, `down` the way it falls, `along` across the two; per point how far along each it hangs.
export type Hang = { out: { vector }, down: vector, along: { vector }, far: { number }, bare: { number }, low: { number }, aside: { number }, hold: number }
export type Cloth = {
	cols: number,
	rows: number,
	pos: { vector },
	prev: { vector },
	down: { number }, -- rest length to the point above
	across: { number }, -- rest length to the point to the right
	offset: { vector }, -- rest position relative to its column's pin
	cfg: Config,
	last: number, -- how long the last substep was, seconds
	clock: number,
}

local UP = vector.create(0, 1, 0)

local function at(cloth: Cloth, col: number, row: number): number
	return (row - 1) * cloth.cols + col
end

-- rest: positions in any one frame, row by row (row 1 is the pinned edge).
function ClothSolver.new(rest: { vector }, cols: number, rows: number, cfg: Config): Cloth
	local cloth: Cloth = {
		cols = cols, rows = rows, pos = table.clone(rest), prev = table.clone(rest),
		down = {}, across = {}, offset = {}, cfg = cfg, last = cfg.Step, clock = 0,
	}
	for row = 1, rows do
		for col = 1, cols do
			local i = at(cloth, col, row)
			cloth.down[i] = row > 1 and vector.magnitude(rest[i] - rest[i - cols]) or 0
			-- a split (coat vent): two columns pinned at one point are never tied across, however far apart they hang
			local split = col < cols and vector.magnitude(rest[col + 1] - rest[col]) < 1e-4
			cloth.across[i] = (col < cols and not split) and vector.magnitude(rest[i + 1] - rest[i]) or 0
			cloth.offset[i] = rest[i] - rest[col]
		end
	end
	return cloth
end

-- Puts the cloth back in its rest shape under the pins, at rest (after a teleport or a respawn).
function ClothSolver.hang(cloth: Cloth, pins: { vector })
	for row = 1, cloth.rows do
		for col = 1, cloth.cols do
			local i = at(cloth, col, row)
			local p = pins[col] + cloth.offset[i]
			cloth.pos[i], cloth.prev[i] = p, p
		end
	end
end

local function link(pos: { vector }, i: number, j: number, length: number, share: number, iPinned: boolean)
	local delta = pos[j] - pos[i]
	local dist = vector.magnitude(delta)
	if dist < 1e-5 then return end
	local fix = delta * ((dist - length) / dist * share)
	if iPinned then
		pos[j] -= fix
	else
		pos[i] += fix * 0.5
		pos[j] -= fix * 0.5
	end
end

local function pushOut(p: vector, capsule: Capsule): vector
	local axis = capsule.b - capsule.a
	local len2 = vector.dot(axis, axis)
	local t = len2 > 0 and math.clamp(vector.dot(p - capsule.a, axis) / len2, 0, 1) or 0
	local nearest = capsule.a + axis * t
	local away = p - nearest
	local dist = vector.magnitude(away)
	if dist >= capsule.radius then return p end
	if dist < 1e-4 then return nearest + UP * capsule.radius end
	return nearest + away * (capsule.radius / dist)
end

-- How far along `dir` from `p` the far face of the box lies, or nil when the line misses the box or the box is wholly behind.
local function exitDistance(p: vector, dir: vector, box: Box): number?
	local rel = p - box.centre
	local beside = rel - dir * vector.dot(rel, dir)
	if vector.dot(beside, beside) > vector.dot(box.half, box.half) then return nil end -- the line passes well clear of it
	local near, far = -math.huge, math.huge
	local half = box.half
	for axis = 1, 3 do
		local unit = (axis == 1 and box.x) or (axis == 2 and box.y) or box.z
		local extent = (axis == 1 and half.x) or (axis == 2 and half.y) or half.z
		local offset, slope = vector.dot(rel, unit), vector.dot(dir, unit)
		if math.abs(slope) < 1e-5 then
			if math.abs(offset) > extent then return nil end
		else
			local t1, t2 = (-extent - offset) / slope, (extent - offset) / slope
			if t1 > t2 then t1, t2 = t2, t1 end
			near, far = math.max(near, t1), math.min(far, t2)
			if near > far then return nil end
		end
	end
	if far <= 0 or far == math.huge then return nil end
	return far
end

-- A tail as solid blocks, so cloth comes to rest over it instead of being pushed to whichever side is nearest.
-- lo, hi: its reach along x (right), y (up), z (away from the back) from `origin`. A tail leaves the hips at its top
-- and stands off within a hand's width, so a shallow block sits over the full one: the cloth slopes over it like a tent.
-- The sides get TAIL_SIDE studs extra, because only the points of the cloth are tested, not the cloth between them.
local TAIL_BLOCKS = { { height = 0.12, depth = 0.65 }, { height = 0.88, depth = 1 } }
local TAIL_SIDE, TAIL_BACK = 0.15, 0.08
function ClothSolver.tailBlocks(origin: vector, x: vector, y: vector, z: vector, lo: vector, hi: vector): { Box }
	local list: { Box } = {}
	local top = hi.y
	for _, share in ipairs(TAIL_BLOCKS) do
		local height, depth = (hi.y - lo.y) * share.height, (hi.z - lo.z) * share.depth + TAIL_BACK
		table.insert(list, {
			centre = origin + x * ((lo.x + hi.x) / 2) + y * (top - height / 2) + z * (lo.z + depth / 2),
			x = x, y = y, z = z, half = vector.create((hi.x - lo.x) / 2 + TAIL_SIDE, height / 2, depth / 2),
		})
		top -= height
	end
	return list
end

-- How a heavy cloth falls over the limbs: from the belt in a straight line to whatever sticks out furthest (a knee, a
-- heel), and from there straight down. So it is never inside a limb, nor drawn in under one.
-- rest: each point's place from its pin in the cut shape, as (away from the body, down, along). snug: per column, how far the
-- standing hip itself reaches past the pin (at the corners of the body). near: studs beside a limb
-- over which its push fades, so neighbouring columns follow one another. was, keep: the fall a frame ago and the share of it
-- that stays: cloth goes out with a knee at once but sinks back slowly, so in a run it rides on the stride and does not beat.
function ClothSolver.drape(cloth: Cloth, pins: { vector }, outward: { vector }, down: vector, boxes: { Box }, rest: { vector }, snug: { number }, near: number, hold: number, was: Hang?, keep: number, ease: number): Hang
	local cols, rows = cloth.cols, cloth.rows
	local hang: Hang = { out = table.create(cols), down = down, along = table.create(cols), far = table.create(cols * rows, 0), bare = table.create(cols * rows, 0), low = table.create(cols * rows, 0), aside = table.create(cols * rows, 0), hold = hold }
	local lows: { number }, outs: { number } = {}, {}
	for col = 1, cols do
		local out = vector.normalize(outward[col] - down * vector.dot(outward[col], down))
		local along = vector.cross(down, out)
		hang.out[col], hang.along[col] = out, along
		-- the corners it may have to pass, as (down, out) from its pin; its own flared hem is the first
		local hem = rest[(rows - 1) * cols + col]
		lows[1], outs[1] = hem.y, hem.x
		local count = 1
		if was then -- where it hung a frame ago, a little further in: it falls over that too, so it sinks back in one long line
			for row = 2, rows do
				local i = at(cloth, col, row)
				count += 1
				lows[count], outs[count] = was.low[i], rest[i].x + (was.bare[i] - rest[i].x) * keep
			end
		end
		for _, box in ipairs(boxes) do
			local to, half = box.centre - pins[col], box.half
			local x, y, z = box.x * half.x, box.y * half.y, box.z * half.z
			local reach = math.abs(vector.dot(x, along)) + math.abs(vector.dot(y, along)) + math.abs(vector.dot(z, along))
			local weight = math.clamp(1 - (math.abs(vector.dot(to, along)) - reach) / near, 0, 1)
			if weight > 0 then
				weight = weight * weight * (3 - 2 * weight)
				if vector.dot(x, out) < 0 then x = -x end
				for corner = 0, 3 do
					local at = to + x + (if corner < 2 then y else -y) + (if corner % 2 == 0 then z else -z)
					local low = vector.dot(at, down)
					-- at the belt the cloth lies on the hip itself; the room round the limb begins below it
					local far = vector.dot(at, out) * weight - snug[col] - (box.room or 0) * math.clamp(1 - low * 0.8, 0, 1)
					if far > 0 and low > -0.5 then
						count += 1
						lows[count], outs[count] = math.max(low, 0.1), far -- never up over the belt
					end
				end
			end
		end
		local low, far = 0, 0
		for row = 2, rows do
			local i = at(cloth, col, row)
			local left, lowWas, farWas, cut = cloth.down[i], low, far, 0
			for _ = 1, 3 do
				local steepest, best = 0, 0
				for k = 1, count do
					if outs[k] > far + 1e-3 then
						local angle = math.atan2(outs[k] - far, lows[k] - low)
						if angle > steepest then steepest, best = angle, k end
					end
				end
				local dl, df = if best > 0 then lows[best] - low else 0, if best > 0 then outs[best] - far else 0
				local dist = math.sqrt(dl * dl + df * df)
				if best == 0 or dist >= left then
					low += left * math.cos(steepest)
					far += left * math.sin(steepest)
					break
				end
				low, far = lows[best], outs[best]
				left -= dist
				-- the sheet cannot bend between two points: it stands off a little more, so it does not cut the corner
				cut = math.max(cut, math.min(dist, left) * math.sin(math.min(steepest, math.pi / 2)) * 0.5)
			end
			hang.low[i], hang.bare[i], hang.far[i], hang.aside[i] = low, far, far + cut, rest[i].z
			if was then -- a knee does not throw it out in one frame either
				hang.low[i] += (was.low[i] - low) * ease
				hang.far[i] += (was.far[i] - hang.far[i]) * ease
			end
		end
	end
	return hang
end

local function substep(cloth: Cloth, pins: { vector }, h: number, env: Env)
	local cfg, cols, rows, pos, prev = cloth.cfg, cloth.cols, cloth.rows, cloth.pos, cloth.prev
	local pace, calm = h / cloth.last, math.min(1, cfg.Damping * h)
	cloth.last = h
	local pull = cfg.Gravity * h * h
	local down, falls = vector.create(0, -pull, 0), env.fall
	cloth.clock += h
	local outward, slack = env.outward, env.inward or 0
	local boxes, hang = env.boxes, env.hang
	local hold = if hang then math.min(hang.hold * h * h, 0.5) else 0
	local with: { vector } = table.create(cols) -- how far each column's pin moves in this substep
	for col = 1, cols do
		with[col] = pins[col] - pos[col]
		pos[col], prev[col] = pins[col], pins[col]
	end
	for i = cols + 1, cols * rows do
		local p = pos[i]
		local velocity = (p - prev[i]) * pace
		velocity += (with[(i - 1) % cols + 1] - velocity) * calm
		-- the air: cloth is dragged toward the wind's own speed, a little unevenly so it ripples
		local ripple = 1 + env.flutter * math.sin(cloth.clock * 7.3 + i * 1.7)
		local air = (env.wind * ripple - velocity / h) * math.min(1, cfg.Drag * h)
		prev[i] = p
		pos[i] = p + velocity + (if falls then falls[(i - 1) % cols + 1] * pull else down) + air * h
		if hang then
			local col = (i - 1) % cols + 1
			pos[i] += (pins[col] + hang.out[col] * hang.far[i] + hang.down * hang.low[i] + hang.along[col] * hang.aside[i] - p) * hold
		end
	end
	local late = env.late
	for pass = 1, cfg.Iterations do
		local last = pass == cfg.Iterations
		for row = 2, rows do
			for col = 1, cols do
				local i = at(cloth, col, row)
				link(pos, i - cols, i, cloth.down[i], cfg.Stretch, row == 2)
				if col < cols and cloth.across[i] > 0 then link(pos, i, i + 1, cloth.across[i], cfg.Stretch, false) end -- 0 = a split (coat vents)
				if row > 2 and cfg.Bend > 0 then
					-- keep some distance to the point two rows up, so the cloth does not fold flat on itself
					local top = i - 2 * cols
					local delta = pos[i] - pos[top]
					local dist = vector.magnitude(delta)
					local least = (cloth.down[i] + cloth.down[i - cols]) * (cfg.Fold or 0.8)
					if dist > 1e-5 and dist < least then
						pos[i] += delta * ((least - dist) / dist * cfg.Bend)
					end
				end
			end
		end
		for i = cols + 1, cols * rows do
			local p = pos[i]
			for _, capsule in ipairs(env.capsules) do
				p = pushOut(p, capsule)
			end
			if outward then
				local col = (i - 1) % cols + 1
				local depth = vector.dot(p - pos[col], outward[col]) + slack
				if depth < 0 then p -= outward[col] * depth end
				if last and late then
					for _, capsule in ipairs(late) do
						p = pushOut(p, capsule)
					end
				end
				if last and boxes then
					for _, box in ipairs(boxes) do
						local out = exitDistance(p, outward[col], box)
						if out then p += outward[col] * out end
					end
				end
			end
			if hang then
				local col = (i - 1) % cols + 1
				local from = p - pins[col]
				local short, under = hang.far[i] - vector.dot(from, hang.out[col]), vector.dot(from, hang.down) - hang.low[i]
				if short > 0 or under > 0 then
					local push = hang.out[col] * math.max(short, 0) - hang.down * math.max(under, 0)
					p += push
					prev[i] += push * 0.9 -- a limb lifts the cloth, it does not throw it
				end
			end
			pos[i] = p
		end
		if last and boxes and outward then
			-- the sheet between the points: a knee or a boot smaller than a cell must not come through its middle either
			for row = 2, rows - 1 do
				for col = 1, cols - 1 do
					local i = at(cloth, col, row)
					if cloth.across[i] > 0 then
						local middle = (pos[i] + pos[i + 1] + pos[i + cols] + pos[i + cols + 1]) * 0.25
						local dir, most = vector.normalize(outward[col] + outward[col + 1]), 0
						for _, box in ipairs(boxes) do
							most = math.max(most, exitDistance(middle, dir, box) or 0)
						end
						if most > 0 then
							local out = dir * most
							pos[i] += out
							pos[i + 1] += out
							pos[i + cols] += out
							pos[i + cols + 1] += out
						end
					end
				end
			end
		end
	end
end

-- Advances the cloth by dt. pins: where the top row is now (one per column). Returns the substeps taken.
function ClothSolver.step(cloth: Cloth, pins: { vector }, dt: number, env: Env): number
	local cfg = cloth.cfg
	local jump = vector.magnitude(pins[1] - cloth.pos[1])
	if jump > cfg.Teleport then
		ClothSolver.hang(cloth, pins)
		return 0
	end
	if dt <= 0 then return 0 end
	-- a whole number of substeps in every frame: a frame without one leaves the sheet behind its own pinned edge, which
	-- shows as a tear and a tremble at 60 frames a second
	local from = table.clone(cloth.pos)
	local total = math.clamp(math.ceil(dt / cfg.Step - 0.25), 1, cfg.MaxSteps)
	local h = math.min(dt / total, cfg.Step * 1.25)
	for n = 1, total do
		-- pins glide from where they were to where they are, so a fast swing does not snap the top row
		local share = n / total
		local moving: { vector } = table.create(cloth.cols)
		for col = 1, cloth.cols do
			moving[col] = from[col] + (pins[col] - from[col]) * share
		end
		substep(cloth, moving, h, env)
	end
	-- last word, top down: no link may end a frame longer than it is, however hard the body moved
	local pos, cols = cloth.pos, cloth.cols
	for i = cols + 1, cols * cloth.rows do
		local delta = pos[i] - pos[i - cols]
		local dist, most = vector.magnitude(delta), cloth.down[i] * cfg.MaxStretch
		if dist > most then pos[i] = pos[i - cols] + delta * (most / dist) end
	end
	return total
end

return ClothSolver
]==])
script("ModuleScript", RS, "ClothWear", [==[--!strict
-- ClothWear: puts a flowing cloth (cape, coat skirt, armour tabard) on a character. It only attaches; ClothSim moves it.
-- Dependencies: ClothData, ClothSetDrapes (each armour set's cloth), ItemModels (which cut a body wears), EquipmentData (slots and item looks). Called by ArmorVisuals.apply (server and previews).
-- Public API: ClothWear.available(kind), ClothWear.kindsFor(def) -> { kind }, ClothWear.drapesFor(def, char?) -> { {kind, color} } (char: a female body gets its cut's cloth), ClothWear.attach(parent, char, kind, color, shadows), ClothWear.dress(parent, char, equipment, shadows),
-- ClothWear.attachTo(parent, anchor, kind, place) for cloth on anything else (saddle drapes, pennants), ClothWear.size(kind)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent:WaitForChild("ClothData"))
local Shapes = require(script.Parent:WaitForChild("ClothShapeData")) :: { [string]: { PinMid: Vector3, Across: Vector3, Up: Vector3, Far: number, Columns: number, Rows: number, Width: number, Length: number } }
local EQ = require(script.Parent:WaitForChild("EquipmentData")) :: any
local ItemModels = require(script.Parent:WaitForChild("ItemModels")) :: any
local SetDrapes = require(script.Parent:WaitForChild("ClothSetDrapes")) :: { [string]: { { kind: string, color: Color3 } } }

local ClothWear = {}

-- drapes: armour cloth that really flows, e.g. { { kind = "Tabard", color = Color3 }, { kind = "Cape", color = Color3 } }
type Drape = { kind: string, color: Color3? }
type Look = { kind: string?, set: string?, color: Color3?, clothColor: Color3?, coat: boolean?, cape: boolean?, drapes: { Drape }? }
type ItemDef = { slot: string?, look: Look? }

local function template(kind: string): MeshPart?
	local spec = Data.Kinds[kind]
	local folder = ReplicatedStorage:FindFirstChild(Data.Folder)
	local mesh = spec and folder and folder:FindFirstChild(spec.Mesh)
	return (mesh and mesh:IsA("MeshPart")) and mesh or nil
end

function ClothWear.available(kind: string): boolean
	return template(kind) ~= nil
end

-- Which cloths an item brings: cloaks and caped pieces a cape, coats a skirt.
function ClothWear.kindsFor(def: ItemDef?): { string }
	local look = def and def.look
	local kinds = {}
	if look then
		if look.kind == "cloak" or look.cape then table.insert(kinds, "Cape") end
		if look.coat then table.insert(kinds, "CoatSkirt") end
	end
	return kinds
end

-- Every cloth an item brings with its colour: its cape or coat skirt, then its armour drapes (tabards, capes):
-- the item's own look.drapes, else, on a chest piece, its armour set's cloth (forged chests come from smithing with only look.set).
function ClothWear.drapesFor(def: ItemDef?, char: Instance?): { Drape }
	local look = def and def.look
	local list: { Drape } = {}
	if not look then return list end
	for _, kind in ipairs(ClothWear.kindsFor(def)) do
		table.insert(list, { kind = kind, color = look.clothColor or look.color })
	end
	local cut = look.set and char and ItemModels.cutOf(char, look.set) or look.set -- a female cut hangs its own cloth
	local drapes = look.drapes or (def and def.slot == "Chest" and cut and SetDrapes[cut]) or {}
	for _, drape in ipairs(drapes) do
		if Data.Kinds[drape.kind] then table.insert(list, drape) end
	end
	return list
end

-- The frame of the mesh's pinned edge in the part's own space: origin between the first pinned bone and the farthest one, X from one to the
-- other, Y along the slope of the first column. ClothShapeData holds the same frame in the body part's space (PinMid, Across, Up).
local function pinFrame(cloth: MeshPart, shape: { Far: number }): CFrame?
	local first, last, below = cloth:FindFirstChild("C1_1", true), cloth:FindFirstChild("C" .. shape.Far .. "_1", true), cloth:FindFirstChild("C1_2", true)
	if not (first and last and below and first:IsA("Bone") and last:IsA("Bone") and below:IsA("Bone")) then return nil end
	local function inPart(bone: Bone): Vector3
		local point = cloth.CFrame:PointToObjectSpace(bone.WorldPosition)
		return point
	end
	local a, b = inPart(first), inPart(last)
	local across = (b - a).Unit
	local up = a - inPart(below)
	up = (up - across * up:Dot(across)).Unit
	return CFrame.fromMatrix((a + b) / 2, across, up)
end

-- Clones the cloth and welds it to `anchor` with its pinned edge at `edge` (anchor space: X along the edge, Y up from the cloth).
local function place(parent: Instance, anchor: BasePart, kind: string, edge: CFrame, scale: number, color: Color3?, shadows: boolean): MeshPart?
	local source, shape = template(kind), Shapes[kind]
	if not (source and shape) then return nil end
	local holder = Instance.new("Model")
	holder.Name = "Cloth" .. kind
	local cloth = source:Clone()
	cloth.Anchored, cloth.CanCollide, cloth.CanTouch, cloth.CanQuery, cloth.Massless = false, false, false, false, true
	cloth.CastShadow = shadows
	cloth.DoubleSided = true
	local surface = cloth:FindFirstChildOfClass("SurfaceAppearance")
	if color and surface then
		surface.Color = color
	elseif color then
		cloth.Color = color
	end
	cloth:SetAttribute(Data.KindAttribute, kind)
	cloth.Parent = holder
	holder.PrimaryPart = cloth
	holder:ScaleTo(scale) -- ScaleTo moves the bones with the mesh
	local seat = pinFrame(cloth, shape)
	if not seat then
		holder:Destroy()
		return nil
	end
	-- lay the mesh's pinned edge on its place, whatever axes the importer gave the mesh
	cloth.CFrame = anchor.CFrame * edge * seat:Inverse() -- not PivotTo: an imported mesh has its own pivot offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = anchor, cloth
	weld.Parent = cloth
	holder.Parent = parent
	return cloth
end

-- Puts a cape or coat skirt on a character, scaled to the wearer. Returns nil when the mesh or the body part is missing.
function ClothWear.attach(parent: Instance, char: Model, kind: string, color: Color3?, shadows: boolean): MeshPart?
	local spec, shape = Data.Kinds[kind], Shapes[kind]
	local anchor = spec and char:FindFirstChild(spec.Anchor)
	local torso = char:FindFirstChild("UpperTorso")
	if not (shape and anchor and anchor:IsA("BasePart") and torso and torso:IsA("BasePart")) then return nil end
	local scale = torso.Size.Y / Data.HumanTorsoHeight
	local cloth = place(parent, anchor, kind, CFrame.fromMatrix(shape.PinMid * scale, shape.Across, shape.Up), scale, color, shadows)
	if cloth then CollectionService:AddTag(cloth, Data.Tag) end
	return cloth
end

export type Place = {
	edge: CFrame, -- the pinned edge in the anchor part's space: position = its middle, X along it, Y up (the cloth hangs toward -Y)
	outward: Vector3?, -- anchor space: the side the cloth must stay on (for a saddle drape, away from the horse's flank)
	scale: number?, -- 1 = the size ClothWear.size(kind) reports
	color: Color3?,
	shadows: boolean?,
	colliders: { BasePart }?, -- parts that push the cloth away (a horse's barrel, its upper legs); at most ClothData.MaxColliders
}

-- Width and length in studs of a cloth kind at scale 1, so a caller can fit it to its saddle.
function ClothWear.size(kind: string): (number, number)
	local shape = Shapes[kind]
	if not shape then return 0, 0 end
	return shape.Width, shape.Length
end

-- Hangs a cloth on any part (a saddle, a banner pole). Returns nil when the mesh is not in the place.
function ClothWear.attachTo(parent: Instance, anchor: BasePart, kind: string, at: Place): MeshPart?
	if not Data.Kinds[kind] then return nil end
	local cloth = place(parent, anchor, kind, at.edge, at.scale or 1, at.color, at.shadows ~= false)
	if not cloth then return nil end
	local link = Instance.new("ObjectValue")
	link.Name, link.Value, link.Parent = Data.AnchorName, anchor, cloth
	if at.outward and at.outward.Magnitude > 1e-3 then
		cloth:SetAttribute(Data.OutwardAttribute, at.outward.Unit)
	end
	for index, part in ipairs(at.colliders or {}) do
		if index > Data.MaxColliders then break end
		local value = Instance.new("ObjectValue")
		value.Name, value.Value, value.Parent = Data.ColliderName, part, cloth
	end
	CollectionService:AddTag(cloth, Data.Tag)
	return cloth
end

-- Adds every cloth the worn equipment calls for.
function ClothWear.dress(parent: Instance, char: Model, equipment: any, shadows: boolean)
	local worn: { [string]: boolean } = {}
	for _, slot in ipairs(EQ.Slots) do
		local def = EQ.itemAt(equipment, slot.id) :: ItemDef?
		for _, drape in ipairs(ClothWear.drapesFor(def, char)) do
			if not worn[drape.kind] then -- one of each kind at most (one cape, one skirt, one tabard front and back)
				worn[drape.kind] = ClothWear.attach(parent, char, drape.kind, drape.color, shadows) ~= nil
			end
		end
	end
end

return ClothWear
]==])
script("ModuleScript", RS, "ClothSim", [==[--!strict
-- ClothSim: moves every worn cloth near the camera (client). One loop for all of them; far cloth is slowed, then left hanging.
-- Dependencies: ClothData, ClothSolver, WindField (the one source of wind). Started by the ClothClient bootstrap.
-- Public API: ClothSim.start(), ClothSim.stop(), ClothSim.count() -> tracked, simulated

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(script.Parent:WaitForChild("ClothData"))
local Solver = require(script.Parent:WaitForChild("ClothSolver"))

local ClothSim = {}
local THIN, SKIRT = table.clone(Data.Solver), table.clone(Data.Solver)
for key, value in pairs(Data.Thin) do (THIN :: any)[key] = value end
for key, value in pairs(Data.Skirt) do (SKIRT :: any)[key] = value end

type Reach = { left: number, right: number, front: number, back: number }
type Entry = {
	part: MeshPart,
	kind: string,
	char: Model?,
	cloth: Solver.Cloth,
	bones: { Bone },
	restLocal: { CFrame }, -- each bone's rest CFrame in the part's space
	shown: { vector }, -- where each point is drawn, from the middle of the part (see Data.Follow)
	offset: { CFrame }, -- from the frame the solver gives a point to the bone's own frame
	pins: { vector },
	outward: { vector },
	away: { Vector3 }, -- the same in the anchor's own axes
	shape: { vector }, -- each point's place from its pin in the cut shape: away from the body, down, along
	snug: { number }, -- how far the body reaches past each pin where it stands
	swung: CFrame?, -- a cloak on an arm: the way it hangs now, beside the body
	hang: Solver.Hang?, -- how it fell over the limbs a frame ago
	aim: { [number]: number }, -- which way each corner column goes now, as an angle from the side to the front or back
	gap: { [number]: number }, -- how far each column of an open front has parted, 0 to 1
	speed: number, -- studs/s the wearer moves, evened out
	down: Vector3, -- the body's own down while it rolls
	fall: { vector }, -- which way each column falls while the body rolls
	anchor: BasePart?, -- hung cloths only (ClothWear.attachTo): the part they hang from,
	side: Vector3?, -- their outer side in that part's space,
	colliders: { BasePart }, -- and the parts that push them away
	armor: { [string]: Reach }, -- studs worn armour stands off each limb, measured when cloths are re-ranked
	under: Entry?, -- the cloth worn under this one on the same body (a coat skirt under a cape)
	from: CFrame?, -- where the part was when this cloth was last stepped
	share: number, -- 0..1 how much of the body's movement it shares now
	distance: number,
	wait: number, -- seconds since this cloth was last stepped
	hanging: boolean, -- left in its rest shape (out of range or over the cap)
}

local entries: { [MeshPart]: Entry } = {}
local order: { Entry } = {}
local connections: { RBXScriptConnection } = {}
local sortClock = 0
local simulated = 0
local windField: any = nil

-- The frame of a cloth point: Y up along the cloth toward the pin, X across it. The axes must be made square and one long here:
-- CFrame.fromMatrix takes them as they are, and a bone with other axes shrinks and shears the mesh round it.
local function frameAt(pos: { vector }, cols: number, rows: number, col: number, row: number): CFrame
	local i = (row - 1) * cols + col
	local p = pos[i]
	local up = (row > 1) and (pos[i - cols] - p) or (p - pos[i + cols])
	local right = pos[(row - 1) * cols + math.min(cols, col + 1)] - pos[(row - 1) * cols + math.max(1, col - 1)]
	local y = (up :: any) :: Vector3
	local out = ((right :: any) :: Vector3):Cross(y)
	if out.Magnitude < 1e-4 then return CFrame.new(p :: any) end
	y, out = y.Unit, out.Unit
	return CFrame.fromMatrix(p :: any, y:Cross(out), y, out)
end

local function characterOf(part: Instance): Model?
	local node = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return node end
		node = node.Parent
	end
	return nil
end

local function bind(part: Instance)
	if not part:IsA("MeshPart") or entries[part] or not part:IsDescendantOf(workspace) then return end
	local kind = part:GetAttribute(Data.KindAttribute)
	if type(kind) ~= "string" or not Data.Kinds[kind] then return end
	local grid: { [number]: { [number]: Bone } } = {}
	local cols: number, rows: number = 0, 0
	for _, child in ipairs(part:GetDescendants()) do -- the importer may nest bones under a root bone
		if child:IsA("Bone") then
			local c, r = string.match(child.Name, Data.BonePattern)
			local col: number, row: number = tonumber(c) or 0, tonumber(r) or 0
			if col > 0 and row > 0 then
				grid[row] = grid[row] or {}
				grid[row][col] = child
				cols, rows = math.max(cols, col), math.max(rows, row)
			end
		end
	end
	if cols < 2 or rows < 2 then return end
	local bones: { Bone }, restLocal: { CFrame }, rest: { vector } = {}, {}, {}
	for row = 1, rows do
		for col = 1, cols do
			local bone = grid[row] and grid[row][col]
			if not bone then return end -- an incomplete grid cannot be simulated; it stays as imported
			local i = (row - 1) * cols + col
			bones[i], restLocal[i] = bone, part.CFrame:ToObjectSpace(bone.WorldCFrame)
			rest[i] = bone.WorldCFrame.Position :: any
		end
	end
	local cloth = Solver.new(rest, cols, rows, Data.Kinds[kind].Thin and THIN or (Data.Kinds[kind].Open or Data.Kinds[kind].Lean) and SKIRT or Data.Solver)
	local offset = {}
	for row = 1, rows do
		for col = 1, cols do
			local i = (row - 1) * cols + col
			offset[i] = frameAt(rest, cols, rows, col, row):ToObjectSpace(part.CFrame * restLocal[i])
		end
	end
	local anchorValue = part:FindFirstChild(Data.AnchorName)
	local anchor = anchorValue and anchorValue:IsA("ObjectValue") and anchorValue.Value
	local side = part:GetAttribute(Data.OutwardAttribute)
	local colliders: { BasePart } = {}
	for _, child in ipairs(part:GetChildren()) do
		local target = (child.Name == Data.ColliderName and child:IsA("ObjectValue")) and child.Value or nil
		if target and target:IsA("BasePart") then table.insert(colliders, target) end
	end
	local entry: Entry = {
		part = part, kind = kind, char = characterOf(part), cloth = cloth,
		anchor = (anchor and anchor:IsA("BasePart")) and anchor or nil, side = (typeof(side) == "Vector3") and side or nil, colliders = colliders, bones = bones, restLocal = restLocal,
		offset = offset, shown = {}, aim = {}, gap = {}, speed = 0, pins = table.create(cols), outward = table.create(cols), away = {}, shape = {}, snug = {}, down = -Vector3.yAxis, share = 0, fall = table.create(cols), distance = math.huge, wait = 0, hanging = true, armor = {},
	}
	entries[part] = entry
	table.insert(order, entry)
end

local function unbind(part: Instance)
	local entry = entries[part :: MeshPart]
	if not entry then return end
	entries[part :: MeshPart] = nil
	local at = table.find(order, entry)
	if at then table.remove(order, at) end
end

local NO_ARMOR: Reach = { left = 0, right = 0, front = 0, back = 0 }

-- How far armour on a limb stands off it toward the side this cloth hangs on. A deep breastplate must not push a cape off the back.
local function reachOf(entry: Entry, limb: string): number
	local reach = entry.armor[limb]
	if not reach then return 0 end
	local side = Data.Kinds[entry.kind].Outward
	if side == "Back" then return reach.back elseif side == "Front" then return reach.front end
	return math.min(reach.left, reach.right, reach.front, reach.back) -- a ring: the blocks know each side
end

local function capsule(part: Instance?, lower: Instance?, side: number, list: { Solver.Capsule }, entry: Entry)
	if not (part and part:IsA("BasePart")) then return end
	local bottom = (lower and lower:IsA("BasePart")) and lower or part
	local radius = math.min(part.Size.X, part.Size.Z) * 0.5 * Data.BodyMargin + math.max(reachOf(entry, part.Name), reachOf(entry, bottom.Name))
	local x = side * math.max(0, part.Size.X * 0.5 - math.min(part.Size.X, part.Size.Z) * 0.5)
	local a = part.CFrame * Vector3.new(x, part.Size.Y * 0.5 - radius * 0.6, 0)
	local b = bottom.CFrame * Vector3.new(side == 0 and 0 or x * (bottom.Size.X / part.Size.X), -bottom.Size.Y * 0.5, 0)
	table.insert(list, { a = a :: any, b = b :: any, radius = radius })
end

-- A capsule along a part's longest side: good enough for a horse's barrel or a leg.
local function capsuleAlong(part: BasePart, list: { Solver.Capsule })
	local size = part.Size
	local axis: Vector3, length: number, radius: number = Vector3.zAxis, size.Z, math.min(size.X, size.Y)
	if size.X >= size.Y and size.X >= size.Z then
		axis, length, radius = Vector3.xAxis, size.X, math.min(size.Y, size.Z)
	elseif size.Y >= size.X and size.Y >= size.Z then
		axis, length, radius = Vector3.yAxis, size.Y, math.min(size.X, size.Z)
	end
	radius *= 0.5 * Data.BodyMargin
	local half = math.max(0, length * 0.5 - radius * 0.6)
	table.insert(list, { a = (part.CFrame * (axis * half)) :: any, b = (part.CFrame * (axis * -half)) :: any, radius = radius })
end

-- The tail of a race that has one. It is several meshes of one shape (one per colour): the first is enough.
local function tailOf(char: Instance): BasePart?
	local raceParts = char:FindFirstChild(Data.RacePartsModel)
	for _, part in ipairs(raceParts and raceParts:GetChildren() or {}) do
		if part:IsA("BasePart") and part:GetAttribute(Data.RaceSlotAttribute) == Data.TailSlot then return part end
	end
	return nil
end

local function bodyOf(entry: Entry): { Solver.Capsule }
	local list: { Solver.Capsule } = {}
	local char, spec = entry.char, Data.Kinds[entry.kind]
	for _, part in ipairs(entry.colliders) do -- a hung cloth names its own colliders
		if part.Parent then capsuleAlong(part, list) end
	end
	if not char or spec.Anchor == "" then return list end
	if spec.Torso then -- a torso is a slab: two capsules side by side
		local upper, lower = char:FindFirstChild("UpperTorso"), char:FindFirstChild("LowerTorso")
		capsule(upper, lower, -1, list, entry)
		capsule(upper, lower, 1, list, entry)
	end
	if spec.Legs and not spec.Hold then -- a coat hangs over the legs themselves, see Solver.drape
		for _, side in ipairs({ "Left", "Right" }) do
			capsule(char:FindFirstChild(side .. "UpperLeg"), char:FindFirstChild(side .. "LowerLeg"), 0, list, entry)
		end
	end
	local tail = tailOf(char)
	if tail and not spec.Blocks then capsuleAlong(tail, list) end -- cloth with blocks gets the tail as blocks, see blocksOf
	if spec.Arms then -- so a cape blown sideways drapes over the arm, not through it
		for _, side in ipairs({ "Left", "Right" }) do
			capsule(char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), 0, list, entry)
		end
	end
	return list
end

-- The points of the cloth worn underneath that face this cloth's side, as small balls to stay outside of.
local function underOf(entry: Entry, outward: { vector }?): { Solver.Capsule }?
	local under = entry.under
	if not (under and outward and not under.hanging and under.part.Parent) then return nil end
	local inner, facing = under.cloth, under.outward
	local list: { Solver.Capsule } = {}
	for i = inner.cols + 1, inner.cols * inner.rows do
		local normal = facing[(i - 1) % inner.cols + 1]
		if normal and (normal :: any):Dot(outward[1]) > 0.3 then
			local at = inner.pos[i]
			table.insert(list, { a = at, b = at, radius = Data.OverRadius })
		end
	end
	return list
end

-- How far worn armour stands off each limb, in studs: so cloth rides over a greave or a backplate, not through it.
local function measureArmor(entry: Entry)
	table.clear(entry.armor)
	local char = entry.char
	local worn = char and char:FindFirstChild(Data.ArmorModel)
	if not (char and worn) then return end
	for _, piece in ipairs(worn:GetDescendants()) do
		local limbName = piece:IsA("BasePart") and piece:GetAttribute(Data.ArmorPartAttribute)
		local limb = (typeof(limbName) == "string") and char:FindFirstChild(limbName) or nil
		if piece:IsA("BasePart") and limb and limb:IsA("BasePart") then
			local rel = limb.CFrame:ToObjectSpace(piece.CFrame)
			local half = piece.Size * 0.5
			local right, up, look = rel.RightVector, rel.UpVector, rel.LookVector
			-- the piece's half extents along the limb's X and Z, then how far it stands off each side
			local spanX = math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z
			local spanZ = math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
			local reach = entry.armor[limb.Name]
			if not reach then
				reach = { left = 0, right = 0, front = 0, back = 0 }
				entry.armor[limb.Name] = reach
			end
			local function off(value: number, before: number, size: number): number
				return math.max(before, math.min(value - size * 0.5, Data.MaxArmorMargin))
			end
			reach.right, reach.left = off(rel.X + spanX, reach.right, limb.Size.X), off(spanX - rel.X, reach.left, limb.Size.X)
			reach.back, reach.front = off(rel.Z + spanZ, reach.back, limb.Size.Z), off(spanZ - rel.Z, reach.front, limb.Size.Z)
		end
	end
end

-- The solid blocks of this cloth's body: each named limb as a box, grown by its armour.
local function blocksOf(entry: Entry): { Solver.Box }?
	local spec, char = Data.Kinds[entry.kind], entry.char
	local names = spec.Blocks
	if not (names and char) then return nil end
	local list: { Solver.Box } = {}
	for _, name in ipairs(names) do
		local limb = char:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local bare = spec.Bare and spec.Bare[name]
			local frame, grow = limb.CFrame, bare or (spec.Grow and spec.Grow[name]) or Data.BlockMargin
			local side = (grow + (bare or Data.BlockMargin)) * 0.5
			local reach = (not bare and entry.armor[name]) or NO_ARMOR
			-- thin armour lies inside the room the cloth already keeps from the limb; only what sticks out of it pushes further
			local over = if bare then 0 else Data.ArmorGap
			local right, left = math.max(side, reach.right + over), math.max(side, reach.left + over)
			local back, front = grow + reach.back, grow + reach.front
			table.insert(list, {
				room = grow,
				centre = (frame * Vector3.new((right - left) * 0.5, 0, (back - front) * 0.5)) :: any, x = frame.RightVector :: any, y = frame.UpVector :: any, z = frame.LookVector :: any,
				-- a foot is thinner than two rows of the cloth lie apart, so it is made as tall as it is caught
				half = (limb.Size * 0.5 + Vector3.new((right + left) * 0.5, if limb.Size.Y < limb.Size.X * 0.5 then grow else 0, (back + front) * 0.5)) :: any,
			})
		end
	end
	local tail, hips = tailOf(char), char:FindFirstChild("LowerTorso")
	if tail and hips and hips:IsA("BasePart") and spec.Legs and spec.Outward ~= "Front" then
		local rel, half = hips.CFrame:ToObjectSpace(tail.CFrame), tail.Size * 0.5
		local right, up, look = rel.RightVector, rel.UpVector, rel.LookVector
		local span = Vector3.new(
			math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
			math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
			math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
		)
		local frame = hips.CFrame
		for _, box in ipairs(Solver.tailBlocks(frame.Position :: any, frame.RightVector :: any, frame.UpVector :: any, -frame.LookVector :: any, (rel.Position - span) :: any, (rel.Position + span) :: any)) do
			table.insert(list, box)
		end
	end
	return list
end

-- Once per cloth: which way is out for each column, and the cut of the cloth seen from there. Round a body the sheet lies flat
-- along the front, the back and the sides, and only the columns near a corner of the body look out over that corner.
local function cutOf(entry: Entry, anchor: BasePart, back: Vector3)
	local ring = Data.Kinds[entry.kind].Outward == "Ring"
	local place, wide, deep = anchor.CFrame:ToObjectSpace(entry.part.CFrame), 1e-3, 1e-3
	local pins: { Vector3 } = {}
	for col = 1, entry.cloth.cols do
		local at = place * entry.restLocal[col].Position
		pins[col], wide, deep = at, math.max(wide, math.abs(at.X)), math.max(deep, math.abs(at.Z))
	end
	for col, at in ipairs(pins) do
		local away = back
		if ring then
			local x, z = (math.abs(at.X) / wide) ^ Data.CornerSharp, (math.abs(at.Z) / deep) ^ Data.CornerSharp
			away = Vector3.new(math.sign(at.X) * x, 0, math.sign(at.Z) * z).Unit
		end
		entry.away[col] = away
		entry.snug[col] = math.max(0, math.abs(away.X) * anchor.Size.X * 0.5 + math.abs(away.Z) * anchor.Size.Z * 0.5 - at:Dot(away))
	end
	for i, rest in ipairs(entry.restLocal) do
		local col = (i - 1) % entry.cloth.cols + 1
		local from, away = place * rest.Position - pins[col], entry.away[col]
		entry.shape[i] = Vector3.new(from:Dot(away), -from.Y, from:Dot((-Vector3.yAxis):Cross(away))) :: any
	end
end

-- One unit vector per column pointing away from the body, or nil when the anchor part is not there (streamed out).
local function outwardOf(entry: Entry): { vector }?
	local spec = Data.Kinds[entry.kind]
	if spec.Outward == "None" then return nil end
	local anchor: Instance? = entry.anchor or (entry.char and entry.char:FindFirstChild(spec.Anchor))
	if not (anchor and anchor:IsA("BasePart") and anchor.Parent) then return nil end
	local frame = anchor.CFrame
	local list = entry.outward
	local back = -frame.LookVector
	if spec.Outward == "Side" then
		if not entry.side then return nil end
		back = frame:VectorToWorldSpace(entry.side)
	elseif spec.Outward == "Front" then
		back = frame.LookVector
	end
	if not entry.away[1] then cutOf(entry, anchor, frame:VectorToObjectSpace(back)) end
	for col, away in ipairs(entry.away) do
		list[col] = frame:VectorToWorldSpace(away) :: any
	end
	return list
end

-- At the corners of the body a skirt goes the way the legs push it: a knee swung forward takes it forward, not sideways as
-- well, or a runner's skirt blows up round. An open front parts: a knee comes out between the two edges, and they hang
-- beside the thighs until the legs are still.
local function aimCorners(entry: Entry, outward: { vector }, boxes: { Solver.Box }, frame: CFrame, dt: number)
	local follow, part, close = 1 - math.exp(-dt / Data.CornerTime), 1 - math.exp(-dt / Data.PartTime), math.exp(-dt / Data.CloseTime)
	local open = Data.Kinds[entry.kind].Open
	for col, away in ipairs(entry.away) do
		local parts = open and away.Z < -0.25
		if parts or math.min(math.abs(away.X), math.abs(away.Z)) > 0.25 then
			local x: vector, z: vector = (frame.RightVector * math.sign(entry.restLocal[col].X)) :: any, (frame.LookVector * -math.sign(away.Z)) :: any
			local side, front = Data.CornerLeast, Data.CornerLeast
			for _, box in ipairs(boxes) do
				local to = box.centre - entry.pins[col]
				local a, b, c = box.x * box.half.x, box.y * box.half.y, box.z * box.half.z
				local overX = vector.dot(to, x) + math.abs(vector.dot(a, x)) + math.abs(vector.dot(b, x)) + math.abs(vector.dot(c, x))
				local overZ = vector.dot(to, z) + math.abs(vector.dot(a, z)) + math.abs(vector.dot(b, z)) + math.abs(vector.dot(c, z))
				-- only the leg on its own side counts
				side = math.max(side, overX * math.clamp(1 + overZ / Data.LimbFade, 0, 1))
				front = math.max(front, overZ * math.clamp(1 + overX / Data.LimbFade, 0, 1))
			end
			local gap = 0
			if parts then
				gap = entry.gap[col] or 0
				local wide = math.clamp((front - Data.PartFrom) / Data.PartOver, 0, 1)
				gap = math.max(gap + (math.max(wide, gap) - gap) * part, wide + (gap - wide) * close)
				entry.gap[col] = gap
			end
			local angle = entry.aim[col] or math.atan2(math.abs(away.Z), math.abs(away.X))
			angle += ((if parts and math.abs(away.X) < 0.25 then math.pi / 2 else math.atan2(front, side)) * (1 - gap) - angle) * follow
			entry.aim[col] = angle
			outward[col] = x * math.cos(angle) + z * math.sin(angle)
		end
	end
end

-- While the body rolls, down is not the ground: the cloth falls along the body and against it, so it wraps round the tucked legs.
local function fallOf(entry: Entry, outward: { vector }?): { vector }?
	if entry.share <= 0 or not outward then return nil end
	local along = entry.part.CFrame * entry.restLocal[#entry.restLocal]
	local body = (entry.part.CFrame * entry.restLocal[1]).Position
	local down = along.Position - body
	if Data.Kinds[entry.kind].Anchor == "LowerTorso" and entry.char then -- a coat goes with the thighs, however far they are drawn up
		local left, right = entry.char:FindFirstChild("LeftLowerLeg"), entry.char:FindFirstChild("RightLowerLeg")
		if left and right and left:IsA("BasePart") and right:IsA("BasePart") then down = (left.Position + right.Position) / 2 - entry.part.Position end
	end
	down = down.Magnitude > 1e-3 and down.Unit or -Vector3.yAxis
	entry.down = down
	-- the more upright the body is, the more this is plain weight, so after a dash the cloth drops at once
	local weight = Data.CarryDown + (1 - Data.CarryDown) * math.max(0, -down.Y)
	for col = 1, entry.cloth.cols do
		local lean = down * weight - (outward[col] :: any) * Data.CarryCling
		entry.fall[col] = (Vector3.yAxis * -(1 - entry.share) + lean * entry.share) :: any
	end
	return entry.fall
end

-- A cloak on an arm goes with the arm only so far and only so fast: it hangs as it does at rest in a frame of its own, which leans after
-- the arm (at most `Lean` degrees from the body's down) and takes its time. So a strike does not throw it over the shoulder.
local function limbHang(entry: Entry, outward: { vector }, frame: CFrame, lean: number, hold: number, dt: number): Solver.Hang
	local body = entry.char and entry.char:FindFirstChild("UpperTorso")
	local down = if body and body:IsA("BasePart") then -body.CFrame.UpVector else -Vector3.yAxis
	local arm = -frame.UpVector
	local axis, angle = down:Cross(arm), math.acos(math.clamp(down:Dot(arm), -1, 1))
	local goal = frame.Rotation
	local over = angle - math.rad(lean)
	if over > 0 and axis.Magnitude > 1e-3 then goal = CFrame.fromAxisAngle(axis.Unit, -over) * goal end
	local shoulder = if body and body:IsA("BasePart") then body.CFrame.Rotation else CFrame.new()
	local want = shoulder:Inverse() * goal -- kept beside the body, so turning round costs it nothing
	local swung = (entry.swung or want):Lerp(want, 1 - math.exp(-Data.LimbFollow * dt))
	entry.swung = swung
	local at = shoulder * swung
	local cloth = entry.cloth
	local list: Solver.Hang = { out = {}, down = -at.UpVector :: any, along = {}, far = {}, bare = {}, low = {}, aside = {}, hold = hold }
	for col, away in ipairs(entry.away) do
		outward[col] = at:VectorToWorldSpace(away) :: any
		list.out[col] = outward[col]
		list.along[col] = vector.cross(list.down, outward[col])
	end
	for i = cloth.cols + 1, cloth.cols * cloth.rows do
		local rest = entry.shape[i]
		list.far[i], list.bare[i], list.low[i], list.aside[i] = rest.x, rest.x, rest.y, rest.z
	end
	return list
end

local function hang(entry: Entry)
	if entry.hanging then return end
	entry.hanging = true
	local partCFrame = entry.part.CFrame
	for i, bone in ipairs(entry.bones) do
		bone.WorldCFrame = partCFrame * entry.restLocal[i]
	end
end

-- In a roll, a flip or a dash the body turns and moves far faster than cloth can follow: left to itself it stands out in
-- spikes or flies over the head. So the faster the body goes, the more of its movement the cloth simply shares.
local function carry(entry: Entry, to: CFrame, dt: number)
	local from = entry.from
	entry.from = to
	if not from or dt <= 0 then return end
	local move = to * from:Inverse()
	local _, turned = move:ToAxisAngle()
	-- tipping over is what throws cloth about; turning on the feet only swings it round, which looks right
	local up = to.UpVector
	local tipped = math.acos(math.clamp(up:Dot(from.UpVector), -1, 1))
	local spin, speed = math.max(tipped, math.abs(turned) * Data.CarryTurn) / dt, (to.Position - from.Position).Magnitude / dt
	local share = math.max(
		math.clamp((spin - Data.CarrySpin[1]) / (Data.CarrySpin[2] - Data.CarrySpin[1]), 0, 1),
		math.clamp((speed - Data.CarrySpeed[1]) / (Data.CarrySpeed[2] - Data.CarrySpeed[1]), 0, 1)
	) * Data.CarryMost
	share = math.clamp(share, entry.share - dt / Data.CarryFade, entry.share + dt / Data.CarryRise) -- never at once: that shows as a jerk
	entry.share = math.max(share, 0)
	if share <= 0 then return end
	local cloth = entry.cloth
	local calm = math.min(1, share * Data.CarryCalm * dt)
	for i = cloth.cols + 1, cloth.cols * cloth.rows do
		local p, was = cloth.pos[i], cloth.prev[i]
		p += ((move * (p :: any)) - p) * share
		was += ((move * (was :: any)) - was) * share
		cloth.pos[i], cloth.prev[i] = p, was + (p - was) * calm
	end
end

local drawn: { vector } = {} -- this frame's points as they are drawn; shared, each cloth fills it anew
local function advance(entry: Entry, dt: number)
	local part, cloth = entry.part, entry.cloth
	local cols, rows = cloth.cols, cloth.rows
	local partCFrame = part.CFrame
	for col = 1, cols do
		entry.pins[col] = (partCFrame * entry.restLocal[col]).Position :: any
	end
	if entry.hanging then
		Solver.hang(cloth, entry.pins)
		entry.hanging, entry.from, entry.share, entry.hang, entry.swung = false, nil, 0, nil, nil
		table.clear(entry.shown)
	end
	local spun = entry.from and (partCFrame * entry.from:Inverse()).Rotation
	if entry.from and dt > 0 then entry.speed += ((partCFrame.Position - entry.from.Position).Magnitude / dt - entry.speed) * (1 - math.exp(-20 * dt)) end
	carry(entry, partCFrame, dt)
	local with = math.max(entry.share, Data.FollowTurn)
	local here = partCFrame.Position
	local wind = windField and (windField.vector(here.X, here.Z) * Data.WindScale) or Vector3.zero
	local outward = outwardOf(entry)
	local fall, hold, boxes = fallOf(entry, outward), Data.Kinds[entry.kind].Hold, blocksOf(entry)
	local hang = nil
	local spec = Data.Kinds[entry.kind]
	if outward and hold and spec.Lean then
		hang = limbHang(entry, outward, partCFrame, spec.Lean, hold, dt)
	elseif outward and boxes and hold then
		-- the way it falls: the ground's, or the body's own while it rolls
		local down = -Vector3.yAxis:Lerp(-entry.down, entry.share)
		down = if down.Magnitude > 0.05 then down.Unit else entry.down
		aimCorners(entry, outward, boxes, partCFrame, dt)
		-- standing still it sinks at once; in a run it stays out from stride to stride
		local sink = Data.SinkStill + (Data.SinkTime - Data.SinkStill) * math.clamp(entry.speed / Data.SinkSpeed, 0, 1)
		hang = Solver.drape(cloth, entry.pins, outward, down :: any, boxes, entry.shape, entry.snug, Data.LimbFade, hold, entry.hang, math.exp(-dt / sink), math.exp(-dt / Data.LiftTime))
		entry.hang = hang
	end
	Solver.step(cloth, entry.pins, dt, {
		wind = wind :: any, capsules = bodyOf(entry), flutter = Data.Flutter,
		outward = outward, inward = Data.InwardSlack, fall = fall, late = underOf(entry, outward),
		hang = hang, boxes = if hang and not spec.Lean then nil else boxes,
	})
	-- A knee or a heel that strikes the sheet moves a point a long way in one frame, which shows as a jerk. So the points are
	-- drawn a moment behind the simulated ones, seen from the body: the swing stays, the jerks go. In a roll they turn with the
	-- body, but not when it only turns on its feet: the hem would be flung round with it.
	local shown, follow, middle = entry.shown, 1 - math.exp(-Data.Follow * dt), here :: any
	for i, p in ipairs(cloth.pos) do
		local to = p - middle
		local was = i > cols and shown[i] or to
		if spun then was += ((spun * (was :: any)) - was) * with end
		shown[i] = was + (to - was) * follow
		drawn[i] = middle + shown[i]
		if outward and i > cols then -- late, but never through the back
			local col = (i - 1) % cols + 1
			local short = -Data.InwardSlack - vector.dot(drawn[i] - entry.pins[col], outward[col])
			if short > 0 then drawn[i] += outward[col] * short end
			if hang and Data.Kinds[entry.kind].Open then -- nor so late that a foot comes through
				local least = hang.bare[i] - Data.LateMost - vector.dot(drawn[i] - entry.pins[col], hang.out[col])
				if least > 0 then drawn[i] += hang.out[col] * least end
			end
		end
	end
	for row = 2, rows do
		for col = 1, cols do
			local i = (row - 1) * cols + col
			entry.bones[i].WorldCFrame = frameAt(drawn, cols, rows, col, row) * entry.offset[i]
		end
	end
end

local function quality(): number
	local player = Players.LocalPlayer
	local value = player and player:GetAttribute(Data.QualityAttribute)
	return (type(value) == "number") and math.clamp(math.floor(value), 0, 3) or Data.DefaultQuality
end

local function frame(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	sortClock += dt
	if sortClock >= Data.SortEvery then
		sortClock = 0
		for _, entry in ipairs(order) do
			entry.distance = (entry.part.Position - eye).Magnitude
		end
		table.sort(order, function(a: Entry, b: Entry) return a.distance < b.distance end)
		for _, entry in ipairs(order) do
			if entry.distance <= Data.SlowRange then measureArmor(entry) end
			local inner = Data.Kinds[entry.kind].Over
			entry.under = nil
			if inner and entry.char then
				for _, other in ipairs(order) do
					if other.kind == inner and other.char == entry.char then entry.under = other break end
				end
			end
		end
		-- a cloth is tagged before its character reaches the workspace (or streams in), so look again for unbound ones
		for _, part in ipairs(CollectionService:GetTagged(Data.Tag)) do
			bind(part)
		end
	end
	local budget = Data.MaxSimulated[quality()] or 0
	simulated = 0
	for rank, entry in ipairs(order) do
		if rank > budget or entry.distance > Data.SlowRange or not entry.part:IsDescendantOf(workspace) then
			hang(entry)
		else
			entry.wait += dt
			if entry.distance <= Data.FullRange or entry.wait >= Data.SlowRate then
				advance(entry, entry.wait)
				entry.wait = 0
			end
			simulated += 1
		end
	end
end

function ClothSim.count(): (number, number)
	return #order, simulated
end

function ClothSim.start()
	if #connections > 0 then return end
	local module = ReplicatedStorage:FindFirstChild("WindField")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		windField = ok and result or nil
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(Data.Tag):Connect(bind))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(Data.Tag):Connect(unbind))
	for _, part in ipairs(CollectionService:GetTagged(Data.Tag)) do
		bind(part)
	end
	-- after animation and physics, before the frame is drawn, so the cloth hangs from this frame's pose
	table.insert(connections, RunService.PreRender:Connect(frame))
end

function ClothSim.stop()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, entry in ipairs(order) do
		hang(entry)
	end
	table.clear(entries)
	table.clear(order)
end

return ClothSim
]==])
script("LocalScript", game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"), "ClothClient", [==[-- ClothClient: starts the cloth simulation on this player's machine. Logic lives in ReplicatedStorage.ClothSim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("ClothSim")).start()
]==])

-- 2b. Studio's importer drops bones that carry no fabric: the two spare columns between panels that stand apart (panel_cloths.py). Without them
-- the grid is incomplete, so the cloth hangs stiff or finds no seat. Each spare column is a copy of the panel edge beside it.
for name, cols, rows in string.gmatch(RS.ClothShapeData.Source, "\n\t(%w+) = {[^\n]-Columns = (%d+), Rows = (%d+)") do
	local mesh = folder:FindFirstChild(name)
	local bones, added = {}, 0
	for _, d in ipairs(mesh and mesh:GetDescendants() or {}) do
		if d:IsA("Bone") then bones[d.Name] = d end
	end
	for row = 1, mesh and tonumber(rows) or 0 do
		for col = 1, tonumber(cols) do
			local id = "C" .. col .. "_" .. row
			local beside = bones["C" .. (col - 1) .. "_" .. row] or bones["C" .. (col + 1) .. "_" .. row]
			if not bones[id] and beside then
				local spare = Instance.new("Bone")
				spare.Name, spare.CFrame, spare.Parent = id, beside.CFrame, beside.Parent
				added += 1
			elseif not bones[id] then
				note(name .. ": bone " .. id .. " MISSING, import the mesh again")
			end
		end
	end
	if added > 0 then note(name .. ": " .. added .. " spare bones added") end
end

-- 3. Coats, in front of the belts.
patch(RS:FindFirstChild("EquipmentData"), "EquipmentData coats", "\t-- Belts\n", [==[	-- [ClothWear] coats: a cloth body with a flowing skirt (look.coat). Stats are first proposals.
	RoadTrenchcoat = {
		name = "Road Trenchcoat", kind = "armor", slot = "Chest", rarity = "uncommon", stack = 1, weight = 4,
		caption = "Chestpiece · coat",
		desc = "Waxed against rain and dust, long enough to sleep in.",
		stats = { Armor = 4, Speed = 0.1 },
		look = { style = "leather", color = hex("#8a7052"), trim = hex("#4a3a2c"), coat = true, sheet = "LeatherJack" },
	},
	InquisitorGreatcoat = {
		name = "Inquisitor's Greatcoat", kind = "armor", slot = "Chest", rarity = "rare", stack = 1, weight = 5,
		caption = "Chestpiece · coat",
		desc = "Black to the shin. It is meant to be seen arriving.",
		stats = { Armor = 5, Ward = 4 },
		look = { style = "leather", color = hex("#ffffff"), clothColor = hex("#3a3438"), trim = hex("#96282a"), coat = true, sheet = "InquisitorCassock" },
	},
	CaptainsGreatcoat = {
		name = "Captain's Greatcoat", kind = "armor", slot = "Chest", rarity = "rare", stack = 1, weight = 5,
		caption = "Chestpiece · coat",
		desc = "StormWall navy, heavy with salt. It snaps in any wind worth the name.",
		stats = { Armor = 4, Resolve = 3 },
		look = { style = "leather", color = hex("#ffffff"), clothColor = hex("#3a4a6e"), trim = hex("#ceaa5c"), coat = true, sheet = "CaptainsCoat" },
	},
	SunlessDuster = {
		name = "Sunless Duster", kind = "armor", slot = "Chest", rarity = "rare", stack = 1, weight = 3,
		caption = "Chestpiece · coat",
		desc = "Ash grey, and it never comes clean.",
		stats = { Ward = 5, Speed = 0.2 },
		look = { style = "leather", color = hex("#9a9690"), trim = hex("#56524e"), coat = true, sheet = "Shroud" },
	},
]==] .. "\n\t-- Belts\n", "RoadTrenchcoat = {")

-- 4. ArmorVisuals: the rigid cloak gives way to the flowing cape, and coats get their skirt.
local AV = RS:FindFirstChild("ArmorVisuals")
patch(AV, "ArmorVisuals require",
	"local EQ = require(script.Parent:WaitForChild(\"EquipmentData\"))\n",
	"local EQ = require(script.Parent:WaitForChild(\"EquipmentData\"))\n"
	.. "-- [ClothWear] flowing capes and coat skirts\n"
	.. "local CLOTHWEAR_MODULE = script.Parent:FindFirstChild(\"ClothWear\")\n"
	.. "local CLOTHWEAR = CLOTHWEAR_MODULE and require(CLOTHWEAR_MODULE)\n",
	"local CLOTHWEAR = ")
patch(AV, "ArmorVisuals cloak",
	"\tif look.kind == \"cloak\" then\n",
	"\tif look.kind == \"cloak\" and CLOTHWEAR and CLOTHWEAR.available(\"Cape\") then\n"
	.. "\t\treturn -- [ClothWear] the flowing cape is added by CLOTHWEAR.dress\n"
	.. "\telseif look.kind == \"cloak\" then\n",
	"CLOTHWEAR.available(\"Cape\")")
patch(AV, "ArmorVisuals dress",
	"\tmodel.Parent = char\n\tArmorVisuals.setHairHidden",
	"\tif CLOTHWEAR then CLOTHWEAR.dress(model, char, equipment, ctx.shadows) end -- [ClothWear]\n"
	.. "\tlocal headCovered = ArmorVisuals.hairHidden(equipment, look) == true -- [ClothWear] horns, ears and antlers go under a hood or helm\n"
	.. "\tchar:SetAttribute(\"ElysiumHeadCovered\", headCovered) -- RaceBodies.decorate reads this when it rebuilds the parts\n"
	.. "\tlocal raceParts = char:FindFirstChild(\"ElysiumRaceParts\")\n"
	.. "\tfor _, racePart in ipairs(raceParts and raceParts:GetChildren() or {}) do\n"
	.. "\t\tif racePart:IsA(\"BasePart\") and racePart:GetAttribute(\"HideUnderHelm\") then racePart.Transparency = headCovered and 1 or 0 end\n"
	.. "\tend\n"
	.. "\tmodel.Parent = char\n\tArmorVisuals.setHairHidden",
	"CLOTHWEAR.dress(")

local report = SS:FindFirstChild("ClothInstallReport") or Instance.new("StringValue")
report.Name = "ClothInstallReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)
