-- Elysium: Ringbearers — draws worn equipment on a character (shared)
-- Put this ModuleScript in ReplicatedStorage, named "ArmorVisuals".
--
-- The server calls apply() on the real character (so everyone sees your
-- gear); the equipment menu calls it on its preview clone so a change shows
-- the moment you click, before the server answers.
--
-- Every piece is a plain low-poly Part welded to an R15 body part and sized
-- as a fraction of that part, so the same armor fits a Dwarf, a Human and a
-- Werewolf without per-race models. Pieces are massless and take no
-- collision, touch or query, so combat and movement ignore them.

local EQ = require(script.Parent:WaitForChild("EquipmentData"))

local ArmorVisuals = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
ArmorVisuals.CFG = {
	ModelName = "ElysiumArmor",
	-- layering: how much bigger than the body part each layer is
	Under = 1.04, Pants = 1.07, Chest = 1.12, Boots = 1.13, Gloves = 1.14, Belt = 1.2,
	Materials = {
		cloth = Enum.Material.Fabric,
		leather = Enum.Material.Leather,
		mail = Enum.Material.DiamondPlate,
		plate = Enum.Material.Metal,
	},
	TrimMaterial = Enum.Material.Metal,
	RingLight = { Range = 4, Brightness = 0.8 },
	-- which hand each ring slot sits on, and its knuckle (-1..1 across the hand)
	RingPlaces = {
		Ring1 = { hand = "RightHand", x = -0.25 },
		Ring2 = { hand = "LeftHand", x = 0.25 },
		Ring3 = { hand = "LeftHand", x = -0.15 },
		Ring4 = { hand = "RightHand", x = 0.15 },
		Ring5 = { hand = "LeftHand", x = 0.45 },
	},
}
local CFG = ArmorVisuals.CFG

local function materialOf(style)
	return CFG.Materials[style or "cloth"] or Enum.Material.Fabric
end

---------------------------------------------------------------------------
-- Piece builder
---------------------------------------------------------------------------
-- piece(ctx, partName, size (fraction of the part), offset (fraction of
-- the part's size), color, material, rot (CFrame), name)
local function piece(ctx, partName, size, offset, color, material, rot, name)
	local body = ctx.char:FindFirstChild(partName)
	if not (body and body:IsA("BasePart")) then return nil end
	local s = body.Size
	local p = Instance.new("Part")
	p.Name = name or (ctx.slot .. "_" .. partName)
	p.Size = Vector3.new(math.max(0.05, s.X * size.X), math.max(0.05, s.Y * size.Y), math.max(0.05, s.Z * size.Z))
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = ctx.shadows
	p:SetAttribute("ArmorSlot", ctx.slot)
	p:SetAttribute("ArmorStyle", ctx.style)
	p:SetAttribute("BodyPart", partName)
	p.CFrame = body.CFrame * CFrame.new(s.X * offset.X, s.Y * offset.Y, s.Z * offset.Z) * (rot or CFrame.identity)
	local w = Instance.new("WeldConstraint")
	w.Part0 = body
	w.Part1 = p
	w.Parent = p
	p.Parent = ctx.folder
	return p
end

local V = Vector3.new
local function sides(fn)
	fn("Left", -1)
	fn("Right", 1)
end

---------------------------------------------------------------------------
-- One builder per slot type. look = the item's look table.
---------------------------------------------------------------------------
local build = {}

function build.Helmet(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	if look.visor then
		-- closed plate helm: shell, brow band, visor slit, crest
		piece(ctx, "Head", V(1.22, 1.18, 1.22), V(0, 0.05, 0), c, m)
		piece(ctx, "Head", V(1.25, 0.09, 1.25), V(0, 0.22, 0), t, CFG.TrimMaterial)
		piece(ctx, "Head", V(0.75, 0.06, 0.05), V(0, 0.08, -0.62), Color3.fromHex("#0b0908"), Enum.Material.SmoothPlastic)
		piece(ctx, "Head", V(0.08, 0.5, 0.05), V(0, -0.2, -0.62), t, CFG.TrimMaterial)
		if look.crest then
			piece(ctx, "Head", V(0.14, 0.35, 1.0), V(0, 0.75, 0.05), look.crest, Enum.Material.Fabric)
		end
		return
	end
	-- open hood / coif: cap, back and cheeks, face left clear
	piece(ctx, "Head", V(1.2, 0.34, 1.22), V(0, 0.44, 0.02), c, m)
	piece(ctx, "Head", V(1.2, 1.08, 0.4), V(0, 0.02, 0.42), c, m)
	sides(function(_, x)
		piece(ctx, "Head", V(0.16, 0.95, 0.95), V(x * 0.54, 0.02, 0.05), c, m)
	end)
	if look.hood then
		-- a soft point at the back and a trimmed edge round the face
		piece(ctx, "Head", V(0.5, 0.4, 0.4), V(0, 0.42, 0.6), c, m, CFrame.Angles(math.rad(35), 0, 0))
		piece(ctx, "Head", V(1.24, 0.06, 0.08), V(0, 0.28, -0.58), t, materialOf("leather"))
	end
	if look.coif then
		-- mail falls to the shoulders; an arming-cap band at the brow
		piece(ctx, "Head", V(1.45, 0.3, 1.45), V(0, -0.58, 0.05), c, m)
		piece(ctx, "Head", V(1.24, 0.08, 1.24), V(0, 0.26, 0), t, Enum.Material.Fabric)
	end
end

function build.Chest(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Chest
	piece(ctx, "UpperTorso", V(k, 1.05, k + 0.06), V(0, 0, 0), c, m)
	piece(ctx, "LowerTorso", V(k, 1.0, k + 0.06), V(0, 0, 0), c, m)
	-- trim along the hem and up the front
	piece(ctx, "LowerTorso", V(k + 0.02, 0.18, k + 0.08), V(0, -0.45, 0), t, CFG.TrimMaterial)
	if look.style == "plate" then
		piece(ctx, "UpperTorso", V(0.08, 0.95, 0.06), V(0, 0, -0.6), t, CFG.TrimMaterial)
		piece(ctx, "UpperTorso", V(k + 0.03, 0.08, k + 0.09), V(0, 0.48, 0), t, CFG.TrimMaterial)
	elseif look.style == "leather" then
		-- side lacing
		sides(function(_, x)
			piece(ctx, "UpperTorso", V(0.04, 0.8, 0.5), V(x * 0.56, -0.05, 0), t, materialOf("leather"))
		end)
	end
	if look.style == "mail" or look.style == "plate" then
		-- skirt over the thighs
		sides(function(side)
			piece(ctx, side .. "UpperLeg", V(1.18, 0.42, 1.22), V(0, 0.3, 0), c, m)
		end)
	end
	if look.surcoat then
		piece(ctx, "UpperTorso", V(0.7, 1.0, 0.04), V(0, -0.02, -0.6), look.surcoat, Enum.Material.Fabric)
		piece(ctx, "UpperTorso", V(0.7, 1.0, 0.04), V(0, -0.02, 0.6), look.surcoat, Enum.Material.Fabric)
		piece(ctx, "LowerTorso", V(0.7, 1.4, 0.04), V(0, -0.5, -0.6), look.surcoat, Enum.Material.Fabric)
	end
	if look.pauldrons then
		sides(function(side, x)
			piece(ctx, side .. "UpperArm", V(1.5, 0.42, 1.45), V(x * 0.08, 0.36, 0), c, m, CFrame.Angles(0, 0, math.rad(x * -12)))
			piece(ctx, side .. "UpperArm", V(1.55, 0.08, 1.5), V(x * 0.1, 0.16, 0), t, CFG.TrimMaterial, CFrame.Angles(0, 0, math.rad(x * -12)))
		end)
	end
end

function build.Underarmor(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Under
	piece(ctx, "UpperTorso", V(k, 1.02, k + 0.02), V(0, 0, 0), c, m)
	piece(ctx, "LowerTorso", V(k, 1.0, k + 0.02), V(0, 0, 0), c, m)
	sides(function(side)
		piece(ctx, side .. "UpperArm", V(k + 0.03, 1.0, k + 0.03), V(0, 0, 0), c, m)
		piece(ctx, side .. "LowerArm", V(k + 0.02, 0.85, k + 0.02), V(0, 0.07, 0), c, m)
	end)
	if look.quilted then
		for i = -1, 1 do
			piece(ctx, "UpperTorso", V(k + 0.01, 0.04, k + 0.03), V(0, i * 0.28, 0), t, m)
		end
	end
end

function build.Belt(ctx, look)
	local c, t = look.color, look.trim or look.color
	local k = CFG.Belt
	piece(ctx, "LowerTorso", V(k, 0.4, k + 0.06), V(0, 0.15, 0), c, materialOf("leather"))
	piece(ctx, "LowerTorso", V(0.2, 0.5, 0.06), V(0, 0.15, -0.64), t, CFG.TrimMaterial)
	if look.tassel then
		piece(ctx, "LowerTorso", V(0.08, 1.2, 0.06), V(-0.35, -0.5, -0.62), look.tassel, Enum.Material.Fabric)
	end
end

function build.Gloves(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Gloves
	sides(function(side)
		piece(ctx, side .. "Hand", V(k, k, k), V(0, 0, 0), c, m)
		piece(ctx, side .. "LowerArm", V(k + 0.04, 0.42, k + 0.04), V(0, -0.3, 0), c, m)
		piece(ctx, side .. "LowerArm", V(k + 0.07, 0.08, k + 0.07), V(0, -0.1, 0), t, CFG.TrimMaterial)
		if look.style == "plate" then
			piece(ctx, side .. "Hand", V(k + 0.04, 0.3, 0.3), V(0, -0.15, -0.45), t, CFG.TrimMaterial)
		end
	end)
end

function build.Pants(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Pants
	piece(ctx, "LowerTorso", V(k, 1.02, k + 0.02), V(0, 0, 0), c, m)
	sides(function(side)
		piece(ctx, side .. "UpperLeg", V(k, 1.02, k + 0.02), V(0, 0, 0), c, m)
		piece(ctx, side .. "LowerLeg", V(k - 0.01, 1.0, k), V(0, 0, 0), c, m)
		-- knee: leather patch, or a plate poleyn
		local knee = look.style == "plate" and V(0.75, 0.3, 0.3) or V(0.6, 0.25, 0.1)
		piece(ctx, side .. "LowerLeg", knee, V(0, 0.42, -0.55), t, look.style == "plate" and CFG.TrimMaterial or materialOf("leather"))
	end)
end

function build.Boots(ctx, look)
	local m, c, t = materialOf(look.style), look.color, look.trim or look.color
	local k = CFG.Boots
	sides(function(side)
		piece(ctx, side .. "Foot", V(k, k + 0.05, k - 0.02), V(0, 0.02, 0), c, m)
		piece(ctx, side .. "LowerLeg", V(k, 0.55, k), V(0, -0.23, 0), c, m)
		piece(ctx, side .. "LowerLeg", V(k + 0.03, 0.07, k + 0.03), V(0, 0.04, 0), t, look.style == "plate" and CFG.TrimMaterial or m)
		if look.greaves or look.style == "plate" then
			piece(ctx, side .. "LowerLeg", V(0.6, 0.7, 0.12), V(0, -0.05, -0.6), t, CFG.TrimMaterial)
		end
	end)
end

local function buildRing(ctx, slotId, def)
	local place = CFG.RingPlaces[slotId]
	if not place then return end
	local look = def.look or {}
	local band = piece(ctx, place.hand, V(0.3, 0.12, 1.12), V(place.x, -0.28, 0), look.color or Color3.new(0.6, 0.6, 0.6), CFG.TrimMaterial, nil, slotId)
	if look.gem then
		local gem = piece(ctx, place.hand, V(0.22, 0.14, 0.22), V(place.x, -0.28, -0.6), look.gem,
			look.glow and Enum.Material.Neon or Enum.Material.Glass, nil, slotId .. "Gem")
		if gem and look.glow then
			local light = Instance.new("PointLight")
			light.Color = look.color or look.gem
			light.Range = CFG.RingLight.Range
			light.Brightness = CFG.RingLight.Brightness
			light.Shadows = false
			light.Parent = gem
		end
	end
	if band and def.locked then band:SetAttribute("Locked", true) end
end

local function buildAccessory(ctx, def)
	local look = def.look or {}
	local c, t = look.color, look.trim or look.color
	if look.kind == "cloak" then
		local torso = ctx.char:FindFirstChild("UpperTorso")
		local lower = ctx.char:FindFirstChild("LowerTorso")
		local leg = ctx.char:FindFirstChild("LeftUpperLeg")
		if not (torso and lower and leg) then return end
		-- a rigid fall from the shoulders to the knees, flaring a little
		local drop = (torso.Size.Y + lower.Size.Y + leg.Size.Y * 0.95) / torso.Size.Y
		piece(ctx, "UpperTorso", V(1.25, drop, 0.1), V(0, 0.5 - drop / 2, 0.62), c, Enum.Material.Fabric, CFrame.Angles(math.rad(-5), 0, 0))
		piece(ctx, "UpperTorso", V(1.3, 0.22, 0.5), V(0, 0.45, 0.4), c, Enum.Material.Fabric) -- folded collar
		sides(function(_, x)
			piece(ctx, "UpperTorso", V(0.12, 0.12, 0.08), V(x * 0.45, 0.38, -0.58), t, CFG.TrimMaterial)
		end)
	elseif look.kind == "pendant" then
		piece(ctx, "UpperTorso", V(0.5, 0.04, 0.05), V(0, 0.32, -0.6), t, CFG.TrimMaterial, CFrame.Angles(0, 0, 0))
		piece(ctx, "UpperTorso", V(0.11, 0.17, 0.08), V(0, 0.12, -0.62), c, Enum.Material.Glass)
	elseif look.kind == "charm" then
		piece(ctx, "LowerTorso", V(0.04, 0.9, 0.05), V(0.5, -0.3, -0.5), t, materialOf("leather"))
		piece(ctx, "LowerTorso", V(0.07, 0.45, 0.1), V(0.5, -0.85, -0.5), c, Enum.Material.SmoothPlastic)
	end
end

---------------------------------------------------------------------------
-- Hair under a helmet
---------------------------------------------------------------------------
local function isHair(acc)
	local ok, t = pcall(function() return acc.AccessoryType end)
	return not ok or t == Enum.AccessoryType.Hair or t == Enum.AccessoryType.Unknown
end

function ArmorVisuals.setHairHidden(char, hidden)
	for _, acc in ipairs(char:GetChildren()) do
		if acc:IsA("Accessory") and isHair(acc) then
			for _, p in ipairs(acc:GetDescendants()) do
				if p:IsA("BasePart") then
					if p:GetAttribute("BaseTransparency") == nil then p:SetAttribute("BaseTransparency", p.Transparency) end
					p.Transparency = hidden and 1 or p:GetAttribute("BaseTransparency")
				end
			end
		end
	end
end

local function optional(name)
	local m = script.Parent:FindFirstChild(name)
	return m and m:IsA("ModuleScript") and require(m) or nil
end

-- Open headgear of the female cuts, measured on the helms. "all" = a diadem or crown, every hair shows; "cap" = a real cap,
-- only the hair below its brow band shows; "deep" = a cap down to the nape, long hair is tied under its edge. The hair
-- system trims by the character's attribute HAIR_CAP (add-on install_haircaps.lua, after the armour roster).
-- OPEN_EARS: those that also leave long ears and horns in sight ("ears": the ears only, Iron's raised visor stands where
-- the horns grow); a helmet item can say openCap = true for the same.
local HAIR_CAP = "ElysiumHairCap"
local OPEN_CAP = { MithralLady = "all", CrimsonSteelLady = "all", GoldLady = "all", SteelLady = "cap", IronLady = "cap", PlatinumLady = "cap",
	ColdIronLady = "cap", ObsidianLady = "cap", AdamantineLady = "deep", SilverLady = "deep", CopperLady = "deep", WayfarerLady = "cap",
	WardenLady = "deep", VanguardLady = "cap", WarlordLady = "deep", DeerLady = "cap", MoonmarkedLady = "cap",
	BoarLady = "deep", BearLady = "deep", WolfLady = "deep", AlphaWolfLady = "deep", UrukLady = "all", ThaneLady = "deep",
	TideLady = "all", FirstFlameLady = "all", BornBetweenLady = "all", NoctyrLady = "all", NailwardenLady = "all", UnnamedKingLady = "all",
	InquisitorLady = "all", ViaticLady = "cap", LeviathanLady = "deep", AstorreLady = "all", FellLegionLady = "all", VessinaLady = "all",
	ArrendellLady = "all", AesirLady = "deep", GladiatorLady = "deep",
	CopperMedLady = "deep", CopperDexLady = "all", CopperArcaneLady = "all", IronMedLady = "cap", IronDexLady = "cap", SteelMedLady = "cap",
	SteelDexLady = "all", SteelArcaneLady = "all", ColdIronMedLady = "cap", ColdIronDexLady = "all", CrimsonSteelMedLady = "all", CrimsonSteelDexLady = "all",
	MithralMedLady = "all", MithralDexLady = "all", MithralArcaneLady = "all", AdamantineMedLady = "deep", AdamantineDexLady = "all", AdamantineArcaneLady = "all",
	SilverMedLady = "deep", SilverDexLady = "all", SilverArcaneLady = "all", GoldMedLady = "all", GoldDexLady = "all", GoldArcaneLady = "all",
	PlatinumMedLady = "cap", PlatinumDexLady = "cap", PlatinumArcaneLady = "all", ObsidianMedLady = "cap", ObsidianDexLady = "all", ObsidianArcaneLady = "all" }
local OPEN_EARS = { MithralLady = true, GoldLady = true, PlatinumLady = true, CrimsonSteelLady = true, IronLady = "ears", WayfarerLady = true,
	DeerLady = "ears", MoonmarkedLady = "ears",
	UrukLady = "ears", TideLady = "ears", FirstFlameLady = "ears", BornBetweenLady = "ears", NoctyrLady = "ears", UnnamedKingLady = "ears",
	InquisitorLady = "ears", AstorreLady = "ears", FellLegionLady = "ears", VessinaLady = "ears", ArrendellLady = "ears",
	CopperDexLady = "ears", CopperArcaneLady = "ears", IronMedLady = "ears", IronDexLady = "ears", SteelDexLady = "ears", SteelArcaneLady = "ears",
	CrimsonSteelMedLady = "ears", CrimsonSteelDexLady = "ears", MithralMedLady = "ears", MithralDexLady = "ears", MithralArcaneLady = "ears", AdamantineDexLady = "ears",
	AdamantineArcaneLady = "ears", SilverDexLady = "ears", SilverArcaneLady = "ears", GoldMedLady = "ears", GoldDexLady = "ears", GoldArcaneLady = "ears",
	PlatinumMedLady = "ears", PlatinumDexLady = "ears", PlatinumArcaneLady = "ears", ObsidianDexLady = "ears", ObsidianArcaneLady = "ears" }

-- Under these the lower end of the Aesir antler's brace would hang out like a loose strap: it hides, the antler stays.
local OVER_BRACE = { PlatinumLady = true, WayfarerLady = true, CrimsonSteelLady = true }

-- The set name this character wears the helmet in ("SteelLady" on a female body), or nil for a helmet without a set.
-- A female cut whose own helm is not in the game yet wears the set's helm, so it hides hair like that one.
local function helmCut(char, helm)
	local set, models = helm.look and helm.look.set, optional("ItemModels")
	return set and models and (models.ladyHelm(char, set) and models.cutOf(char, set) or set)
end

-- Should hair show? The player's choice wins; otherwise the helmet's default. char (optional): a female cut may be
-- an open cap although the same helmet closes over a male head.
function ArmorVisuals.hairHidden(equipment, look, char)
	local helm = EQ.itemAt(equipment, "Helmet")
	if not helm then return false end
	if look and type(look.hideHair) == "boolean" then return look.hideHair end
	return helm.hidesHair == true and not (char and OPEN_CAP[helmCut(char, helm) or ""])
end

-- "all", "cap", "deep" or nil: how much hair the worn headgear leaves in sight on this body.
local function hairCap(equipment, char)
	local helm = EQ.itemAt(equipment, "Helmet")
	return helm and OPEN_CAP[helmCut(char, helm) or ""] or nil
end

---------------------------------------------------------------------------
-- What the armour covers, for the race parts under it (bristles, tusks, ruffs, tails)
---------------------------------------------------------------------------
local OVER_TAIL = { FoldedCape = true, TornCape = true, ArmingSkirtCoins = true, Cape = true, ArmingSkirt = true, ArmingSkirtLong = true, CoatSkirt = true, BackTabard = true,
	ArmingSkirtVine = true, ArmingSkirtStep = true, ArmingSkirtLace = true, ArmingSkirtPleat = true, LadyGown = true,
	SplitSkirt = true, SplitSkirtKnee = true, SplitSkirtLong = true,
	LeafPetals = true, CaravanTunic = true, SmithApron = true, SentinelCoat = true, DuellistCoat = true, NightCoat = true, TemplePleats = true,
	CourtTails = true, GlassWrap = true, ScarfCape = true, RidingSkirt = true, PathSurcoat = true, CrestCoat = true, BannerCoat = true,
	HareCoat = true, DeerCoat = true, BoarCoat = true, BearCoat = true, MoonCoat = true,
	RiderTails = true, FawnTunic = true, BeaterJacket = true, ClawCoat = true, BearPelt = true, CrescentCoat = true,
	PackCoat = true, ScarCoat = true, TuftedSkirt = true, MendedSkirt = true, CinderRobe = true, RuledRobe = true, WovenCape = true,
	LeafCape = true, RuledCape = true, FinRobe = true, EmberRobe = true, ClaimedSkirt = true, ArcadeRobe = true, NailedHide = true,
	PorcelainSkirt = true, BoxCoat = true, TwigRobe = true, ShedSkirt = true, FinCape = true, FlameCape = true, ClaimedCape = true,
	WindowCape = true, StrapCape = true, TrainCape = true, SpineCape = true,
	SunSurcoat = true, OathCoat = true, CoinCoat = true, RibCoat = true, TileSkirt = true, RuneApron = true, BoneCoat = true,
	LaceCoat = true, LeafSkirt = true, BronzeCoat = true, TonguedKilt = true, SunCape = true, OathCape = true, StormCape = true,
	BoneCape = true, RuneCape = true, LaurelCape = true,
	WolfCoat = true, WolfPelt = true, AlphaCoat = true, AlphaPelt = true, FleeceSkirt = true, GrudgeSkirt = true, MendedCloak = true,
	AshRobe = true, LeafCloak = true, HourCoat = true, FinSkirt = true, FlameRobe = true, WaveSkirt = true, ButtressSkirt = true,
	GiantCoat = true, UnitTails = true, DrivingCoat = true, KingRobe = true, LeafTrain = true, WyrmCoat = true, WyrmTail = true,
	WallSurcoat = true, SealCoat = true, SealCape = true, DiscSkirt = true, OilSkirt = true, TileBell = true, RuneKilt = true,
	ParadeCoat = true, PinnedSkirt = true, LivingSkirt = true, ScaleCoat = true, FurMantle = true, PlatedKilt = true,
	CopperDexSkirt = true, CopperArcaneSkirt = true, CrimsonSteelDexSkirt = true, CrimsonSteelArcaneSkirt = true, PlatinumDexSkirt = true, PlatinumArcaneSkirt = true,
	SteelDexSkirt = true, IronDexSkirt = true, IronArcaneSkirt = true, ColdIronDexSkirt = true, ColdIronArcaneSkirt = true, AdamantineDexSkirt = true, AdamantineArcaneSkirt = true, SilverDexSkirt = true, SilverArcaneSkirt = true, GoldDexSkirt = true, GoldArcaneSkirt = true, ObsidianDexSkirt = true, ObsidianArcaneSkirt = true, MithralDexSkirt = true, MithralArcaneSkirt = true, TornScarf = true, LeafMantle = true,
	CopperMedLadySkirt = true, CopperDexLadySkirt = true, CopperArcaneLadySkirt = true, IronMedLadySkirt = true, IronDexLadySkirt = true, IronArcaneLadySkirt = true,
	SteelMedLadySkirt = true, SteelDexLadySkirt = true, SteelArcaneLadySkirt = true, ColdIronMedLadySkirt = true, ColdIronDexLadySkirt = true, ColdIronArcaneLadySkirt = true,
	CrimsonSteelMedLadySkirt = true, CrimsonSteelDexLadySkirt = true, CrimsonSteelArcaneLadySkirt = true, MithralMedLadySkirt = true, MithralDexLadySkirt = true, MithralArcaneLadySkirt = true,
	AdamantineMedLadySkirt = true, AdamantineDexLadySkirt = true, AdamantineArcaneLadySkirt = true, SilverMedLadySkirt = true, SilverDexLadySkirt = true, SilverArcaneLadySkirt = true,
	GoldMedLadySkirt = true, GoldDexLadySkirt = true, GoldArcaneLadySkirt = true, PlatinumMedLadySkirt = true, PlatinumDexLadySkirt = true, PlatinumArcaneLadySkirt = true,
	ObsidianMedLadySkirt = true, ObsidianDexLadySkirt = true, ObsidianArcaneLadySkirt = true } -- cloth kinds that hang behind the hips

local FIXED_MASK = { CopperHelm = true, CoachmanHelm = true } -- closed over the mouth with no visor to lift

local function tellRace(char, equipment)
	local Races = optional("RaceBodies")
	if not (Races and Races.setCovered) then return end -- an older race module: nothing hides, as before
	local chest, helm = EQ.itemAt(equipment, "Chest"), EQ.itemAt(equipment, "Helmet")
	local models, cloth = optional("ItemModelData") or {}, optional("ClothWear")
	local cut = helm and helmCut(char, helm)
	-- A closed helm hides ears and horns, also when the player lets the hair show; an open one never does.
	local open = helm and (helm.openCap or OPEN_EARS[cut or ""])
	if helm and helm.hidesHair == true and open ~= true then char:SetAttribute(Races.CFG.HeadCoveredAttr, true) end
	local helmName = helm and helm.look and (if cut ~= helm.look.set then cut .. "Helm" else helm.look.helm)
	local helmModel = helmName and models[helmName]
	local tail = false
	for _, drape in ipairs(chest and cloth and cloth.drapesFor(chest, char) or {}) do
		tail = tail or OVER_TAIL[drape.kind] == true
	end
	-- every key in one call: a key left out counts as open. A visor hinge marks a closed helm.
	Races.setCovered(char, { Torso = chest ~= nil, LeftLowerArm = chest ~= nil, RightLowerArm = chest ~= nil, Ruff = chest ~= nil,
		Tusks = helmModel ~= nil and (helmModel.hinge ~= nil or FIXED_MASK[helmName] == true), Tail = tail,
		OpenCap = open == true or open == "ears", OpenCrown = open == true, Graft = OVER_BRACE[cut or ""] == true })
end

---------------------------------------------------------------------------
-- Draw everything worn. equipment = { [slotId] = { id = } | false }.
-- opts.shadows: cast shadows (off in the preview's viewport)
---------------------------------------------------------------------------
function ArmorVisuals.apply(char, equipment, look, opts)
	opts = opts or {}
	local old = char:FindFirstChild(CFG.ModelName)
	if old then old:Destroy() end
	if not char:FindFirstChild("UpperTorso") then
		warn("ArmorVisuals: " .. char.Name .. " is not an R15 body; armor not drawn")
		return nil
	end
	local model = Instance.new("Model")
	model.Name = CFG.ModelName
	local ctx = { char = char, folder = model, slot = "", shadows = opts.shadows ~= false }
	for _, s in ipairs(EQ.Slots) do
		local def = EQ.itemAt(equipment, s.id)
		if def then
			ctx.slot = s.id
			ctx.style = def.look and def.look.style
			if s.type == "Ring" then
				buildRing(ctx, s.id, def)
			elseif s.type == "Accessory" then
				buildAccessory(ctx, def)
			elseif build[s.type] and def.look then
				build[s.type](ctx, def.look)
			end
		end
	end
	model.Parent = char
	char:SetAttribute(HAIR_CAP, hairCap(equipment, char))
	ArmorVisuals.setHairHidden(char, ArmorVisuals.hairHidden(equipment, look, char))
	tellRace(char, equipment)
	return model
end

return ArmorVisuals
