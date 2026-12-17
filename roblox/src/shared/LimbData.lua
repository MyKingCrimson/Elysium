-- Elysium: Ringbearers — limb damage data and rules (shared)
-- Put this ModuleScript in ReplicatedStorage, named "LimbData".
--
-- Every character has a health pool per body region (the same regions as the
-- Body / X-ray menu in BodyData: Head, Eyes, Torso, Core, both arms, both legs).
-- Hits land on a region picked from the swing's height and the side the
-- attacker stands on. A hurt region slows what it does:
--   arms   weapon swings (wind-up and recovery). The weapon arm counts fully;
--          the off arm counts fully for two-handed weapons, partly otherwise
--   legs   walking and running speed and jump height; a broken leg stops sprinting
--   head   hearing (sounds muffle, you hear enemies behind you later) and,
--          when broken, a concussion (the view sways)
--   eyes   vision (the edges darken and blur)
--   torso  resolve regeneration (breathing)
--   core   poise regeneration and how long a hit staggers you (balance)
-- A region at 0 is broken. It heals slowly out of combat, and bandages treat
-- the worst-hurt regions first.
--
-- The server (ServerScriptService.LimbService) owns the numbers and writes
-- them to the character as attributes, so every client can read them:
--   Limb_<Region>  0..100       LimbBroken_<Region>  true/nil
--   SwingMul  MoveMul  JumpMul  Hearing  Vision  ResolveRegenMul
--   PoiseRegenMul  StunMul  NoSprint  Concussed
-- Everything here is shared so the client can show the same numbers the
-- server uses (the X-ray menu reads LimbData.describe).

local L = {}

---------------------------------------------------------------------------
-- CONFIG (tune here)
---------------------------------------------------------------------------
L.CFG = {
	MaxHP = 100, -- per region
	DamageScale = 2.5, -- region damage per point of weapon damage
	HeavyScale = 1.4, -- heavies and finishers hit regions harder
	FinisherScale = 1.25,
	BlockScale = 0.35, -- a blocked hit still jars the guarding arm(s)
	SideBias = 1.7, -- regions on the side facing the attacker are this much likelier
	RegenDelay = 10, -- seconds without being hit before regions heal
	RegenRate = 2.5, -- HP per second out of combat
	BrokenRegenRate = 0.6, -- HP per second while broken
	BrokenUntil = 45, -- a broken region stays broken until it heals back to this
	TreatRatio = 1.2, -- bandage: region HP restored per point of health healed
	OffArmWeight = 0.35, -- how much the off arm matters for one-handed weapons
	Thresholds = { -- condition words, from best to worst (HP at or above)
		{ min = 76, id = "healthy", word = "Healthy", color = Color3.fromHex("#7FB09A") },
		{ min = 41, id = "bruised", word = "Bruised", color = Color3.fromHex("#A79F94") },
		{ min = 1, id = "wounded", word = "Wounded", color = Color3.fromHex("#D9934A") },
		{ min = 0, id = "broken", word = "Broken", color = Color3.fromHex("#C4605A") },
	},
	-- Per region effects: at 0 HP the effect is `full`; broken adds `broken`.
	Effects = {
		RightArm = { swing = 0.28, swingBroken = 0.17 },
		LeftArm = { swing = 0.28, swingBroken = 0.17 },
		LeftLeg = { move = 0.14, moveBroken = 0.14, jump = 0.3, jumpBroken = 0.3 },
		RightLeg = { move = 0.14, moveBroken = 0.14, jump = 0.3, jumpBroken = 0.3 },
		Head = { hearing = 0.55, hearingBroken = 0.25 },
		Eyes = { vision = 0.55, visionBroken = 0.3 },
		Torso = { resolve = 0.4, resolveBroken = 0.2 },
		Core = { poise = 0.4, poiseBroken = 0.2, stun = 0.3, stunBroken = 0.2 },
	},
	MinMove = 0.5, -- floors, so a battered body can still limp away
	MinJump = 0.35,
	MinSense = 0.15,
	WoundKinds = { dagger = "pierce", spear = "pierce", mace = "blunt", staff = "blunt", fists = "blunt" }, -- [ElysiumMagic] by weapon class; anything else cuts
}

---------------------------------------------------------------------------
-- Regions (ids match BodyData.Regions)
---------------------------------------------------------------------------
L.Regions = { "Head", "Eyes", "Torso", "Core", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
L.Names = {
	Head = "Head", Eyes = "Eyes", Torso = "Torso", Core = "Core",
	LeftArm = "Left arm", RightArm = "Right arm", LeftLeg = "Left leg", RightLeg = "Right leg",
}
-- Which side of the body a region sits on (+1 right, -1 left, 0 centre).
L.Side = { LeftArm = -1, LeftLeg = -1, RightArm = 1, RightLeg = 1 }
-- Part names of each region (for hit reactions and the X-ray view).
L.Parts = {
	Head = { "Head" }, Eyes = { "Head" }, Torso = { "UpperTorso" }, Core = { "LowerTorso" },
	LeftArm = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	RightArm = { "RightUpperArm", "RightLowerArm", "RightHand" },
	LeftLeg = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	RightLeg = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
}

-- Where a swing tends to land, by height. Weights, not percentages.
L.Zones = {
	head = { Head = 60, Eyes = 15, Torso = 25 },
	high = { Head = 28, Eyes = 4, Torso = 26, LeftArm = 16, RightArm = 16, Core = 10 },
	mid = { Torso = 32, Core = 24, LeftArm = 13, RightArm = 13, Head = 6, LeftLeg = 6, RightLeg = 6 },
	low = { LeftLeg = 34, RightLeg = 34, Core = 20, Torso = 12 },
}

-- Height of the base weapon swings (WeaponAnims names). Fighting styles set
-- `zone` on their own swings (FightingStyles). Anything unlisted is "mid".
L.SwingZones = {
	Dagger3 = "high", Dagger4 = "high", DaggerKick = "mid",
	Sword1 = "high", Sword2 = "mid", Sword3 = "mid", SwordShove = "head", SwordHeavy = "high",
	Spear2 = "high", SpearShove = "mid", SpearHeavy = "mid",
	Axe1 = "high", Axe2 = "mid", Axe3 = "low", AxeShove = "head", AxeHeavy = "high",
	Fist1 = "head", Fist2 = "head", Fist3 = "head", FistShove = "mid", FistHeavy = "head",
}

---------------------------------------------------------------------------
-- Rules
---------------------------------------------------------------------------
function L.newLimbs()
	local t = {}
	for _, id in ipairs(L.Regions) do t[id] = { hp = L.CFG.MaxHP, broken = false } end
	return t
end

function L.condition(hp, broken)
	if broken then return L.CFG.Thresholds[#L.CFG.Thresholds] end
	for _, th in ipairs(L.CFG.Thresholds) do
		if hp >= th.min and th.id ~= "broken" then return th end
	end
	return L.CFG.Thresholds[#L.CFG.Thresholds]
end

-- Picks the region a hit lands on.
--   zone       "head" | "high" | "mid" | "low"
--   sideSign   +1 when the attacker is on the target's right, -1 left, 0 ahead
--   rand       optional function() -> 0..1
function L.pickRegion(zone, sideSign, rand)
	rand = rand or math.random
	local weights = L.Zones[zone] or L.Zones.mid
	local total, list = 0, {}
	for _, id in ipairs(L.Regions) do
		local w = weights[id]
		if w then
			local side = L.Side[id] or 0
			if side ~= 0 and sideSign ~= 0 then
				w *= (side == sideSign) and L.CFG.SideBias or (1 / L.CFG.SideBias)
			end
			total += w
			table.insert(list, { id, total })
		end
	end
	local r = rand() * total
	for _, e in ipairs(list) do
		if r <= e[2] then return e[1] end
	end
	return list[#list][1]
end

-- How much region HP a hit takes. atk: a WeaponData attack table.
function L.hitDamage(atk, kind, blocked)
	local d = (atk.Damage or 0) * L.CFG.DamageScale
	if atk.Finisher then d *= L.CFG.FinisherScale elseif kind == "Heavy" then d *= L.CFG.HeavyScale end
	if blocked then d *= L.CFG.BlockScale end
	return d
end

local function sev(limbs, id)
	local l = limbs[id]
	if not l then return 0, false end
	return 1 - math.clamp(l.hp / L.CFG.MaxHP, 0, 1), l.broken
end

-- All effects of a limbs table. twoHanded: the held weapon uses both hands.
-- Returns a table of multipliers (1 = unhurt) and flags.
function L.effects(limbs, twoHanded)
	local E = L.CFG.Effects
	local out = {}
	local function part(id, key)
		local s, b = sev(limbs, id)
		local e = E[id]
		return (e[key] or 0) * s + (b and (e[key .. "Broken"] or 0) or 0), b
	end
	local r = part("RightArm", "swing")
	local l = part("LeftArm", "swing")
	out.SwingMul = 1 + r + l * (twoHanded and 1 or L.CFG.OffArmWeight)
	local ml, bl = part("LeftLeg", "move")
	local mr, br = part("RightLeg", "move")
	out.MoveMul = math.max(L.CFG.MinMove, 1 - ml - mr)
	out.NoSprint = (bl or br) or nil
	out.JumpMul = math.max(L.CFG.MinJump, 1 - math.max(part("LeftLeg", "jump"), (part("RightLeg", "jump"))))
	local h, hb = part("Head", "hearing")
	out.Hearing = math.max(L.CFG.MinSense, 1 - h)
	out.Concussed = hb or nil
	out.Vision = math.max(L.CFG.MinSense, 1 - (part("Eyes", "vision")))
	out.ResolveRegenMul = math.max(0.2, 1 - (part("Torso", "resolve")))
	out.PoiseRegenMul = math.max(0.2, 1 - (part("Core", "poise")))
	out.StunMul = 1 + (part("Core", "stun"))
	return out
end

-- Effects as short lines for the X-ray menu, for one region.
function L.effectLines(regionId, hp, broken, twoHanded)
	local limbs = L.newLimbs()
	limbs[regionId] = { hp = hp, broken = broken }
	local e = L.effects(limbs, twoHanded)
	local lines = {}
	local function pct(x) return math.floor(x * 100 + 0.5) end
	if e.SwingMul > 1.005 then table.insert(lines, ("Weapon swings %d%% slower"):format(pct(e.SwingMul - 1))) end
	if e.MoveMul < 0.995 then table.insert(lines, ("Moves %d%% slower"):format(pct(1 - e.MoveMul))) end
	if e.JumpMul < 0.995 then table.insert(lines, ("Jumps %d%% lower"):format(pct(1 - e.JumpMul))) end
	if e.NoSprint then table.insert(lines, "Cannot sprint") end
	if e.Hearing < 0.995 then table.insert(lines, ("Hearing at %d%%"):format(pct(e.Hearing))) end
	if e.Concussed then table.insert(lines, "Concussed: the world sways") end
	if e.Vision < 0.995 then table.insert(lines, ("Vision at %d%%"):format(pct(e.Vision))) end
	if e.ResolveRegenMul < 0.995 then table.insert(lines, ("Resolve recovers %d%% slower"):format(pct(1 - e.ResolveRegenMul))) end
	if e.PoiseRegenMul < 0.995 then table.insert(lines, ("Poise recovers %d%% slower"):format(pct(1 - e.PoiseRegenMul))) end
	if e.StunMul > 1.005 then table.insert(lines, ("Staggered %d%% longer"):format(pct(e.StunMul - 1))) end
	return lines
end

-- Reads one region from a character's attributes (client or server).
-- Returns { hp, broken, cond, lines } or nil when the character has no limb data.
function L.describe(char, regionId, twoHanded)
	if not char then return nil end
	local hp = char:GetAttribute("Limb_" .. regionId)
	if hp == nil then return nil end
	local broken = char:GetAttribute("LimbBroken_" .. regionId) == true
	return {
		hp = hp, broken = broken, cond = L.condition(hp, broken),
		lines = L.effectLines(regionId, hp, broken, twoHanded),
	}
end

-- The worst-hurt region of a character (for the low-health pose: where to clutch).
function L.worst(char)
	local best, bestHp = nil, L.CFG.MaxHP
	for _, id in ipairs(L.Regions) do
		local hp = char:GetAttribute("Limb_" .. id)
		if hp and hp < bestHp then best, bestHp = id, hp end
	end
	return best, bestHp
end

return L
