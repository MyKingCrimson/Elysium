-- Elysium: Ringbearers — limb damage data and rules (shared)
-- Put this ModuleScript in ReplicatedStorage, named "LimbData".
--
-- Every character has a health pool per body region (the same regions as the
-- Body / X-ray menu in BodyData: Head, Eyes, Torso, Core, both arms, both legs).
-- Nobody aims at a region: chance picks it, from the swing's height and the side
-- the attacker stands on. (The user, 31 December 2026: "chance based", "Earned roll".)
--   bruise  any clean blow marks the skin. It does nothing else
--   wound   only the end of a string, a heavy or a critical may wound, by chance.
--           At most CFG.Wound.Most in one fight, never the same region twice,
--           never through a block or a parry; every miss raises the next chance
--   broken  only the DamageLimb hook does this (traps, falls, the F2 menu)
-- What a wounded region costs:
--   right arm  less damage             left arm    a dearer guard
--   legs       sprint and dash         torso, core  posture comes back slower
--   head, eyes muffled and dim for a few seconds, then it has passed
-- A wound never changes how fast a swing, a flinch or a parry is.
-- It closes once the fight has been over for a while; bandages close it at once.
--
-- The server (ServerScriptService.LimbService) owns the numbers and writes
-- them to the character as attributes, so every client can read them:
--   Limb_<Region>  0..100       LimbBroken_<Region>  true/nil
--   HurtDamageMul  GuardCostMul  SprintMul  DashMul  PoiseRegenMul  Hearing
--   Vision  MoveMul  JumpMul  NoSprint  Concussed (the last four: broken only)
-- Everything here is shared so the client can show the same numbers the
-- server uses (the X-ray menu reads LimbData.describe).

local L = {}

---------------------------------------------------------------------------
-- CONFIG (tune here)
---------------------------------------------------------------------------
L.CFG = {
	MaxHP = 100, -- per region
	DamageScale = 2.5, -- how far a blow bruises, per point of weapon damage
	SideBias = 1.7, -- regions on the side facing the attacker are this much likelier
	RegenDelay = 10, -- seconds without a blow, given or taken, until the fight is over and wounds close
	RegenRate = 2.5, -- HP per second out of combat
	BrokenRegenRate = 0.6, -- HP per second while broken
	BrokenUntil = 45, -- a broken region stays broken until it heals back to this
	TreatRatio = 1.2, -- bandage: region HP restored per point of health healed
	Wound = {
		Chance = { Ending = 0.15, Heavy = 0.25, Critical = 0.40 }, -- the end of a string, a heavy, a critical. Anything else never wounds
		MissBonus = 0.5, -- every roll that fails adds this share of the chance to the next one
		Most = 2, -- wounds in one fight
		At = 30, -- a wounded region stands here
		Closed = 45, -- and here when the wound has closed. Bruises go no lower than this either
		HeadTime = 8, -- seconds until a blow on the head or eyes has passed
	},
	Thresholds = { -- condition words, from best to worst (HP at or above)
		{ min = 76, id = "healthy", word = "Healthy", color = Color3.fromHex("#7FB09A") },
		{ min = 41, id = "bruised", word = "Bruised", color = Color3.fromHex("#A79F94") },
		{ min = 1, id = "wounded", word = "Wounded", color = Color3.fromHex("#D9934A") },
		{ min = 0, id = "broken", word = "Broken", color = Color3.fromHex("#C4605A") },
	},
	-- what a region costs while it is wounded, and what comes on top when it is broken
	Effects = {
		RightArm = { damage = 0.10 },
		LeftArm = { guard = 0.25 },
		LeftLeg = { sprint = 0.12, dash = 0.15, moveBroken = 0.14, jumpBroken = 0.3 },
		RightLeg = { sprint = 0.12, dash = 0.15, moveBroken = 0.14, jumpBroken = 0.3 },
		Head = { hearing = 0.55, vision = 0.25 },
		Eyes = { hearing = 0.25, vision = 0.55 },
		Torso = { poise = 0.25 },
		Core = { poise = 0.25 },
	},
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
--   taken      optional set of regions to leave out
function L.pickRegion(zone, sideSign, rand, taken)
	rand = rand or math.random
	local weights = L.Zones[zone] or L.Zones.mid
	local total, list = 0, {}
	for _, id in ipairs(L.Regions) do
		local w = weights[id]
		if w and not (taken and taken[id]) then
			local side = L.Side[id] or 0
			if side ~= 0 and sideSign ~= 0 then
				w *= (side == sideSign) and L.CFG.SideBias or (1 / L.CFG.SideBias)
			end
			total += w
			table.insert(list, { id, total })
		end
	end
	if #list == 0 then return nil end
	local r = rand() * total
	for _, e in ipairs(list) do
		if r <= e[2] then return e[1] end
	end
	return list[#list][1]
end

-- How far a clean blow bruises a region. atk: a WeaponData attack table.
function L.bruise(atk)
	return (atk.Damage or 0) * L.CFG.DamageScale
end

-- The chance that a blow wounds. blow: "Ending" | "Heavy" | "Critical" | nil;
-- wounds, misses: what this fight has already brought.
function L.woundChance(blow, wounds, misses)
	local W = L.CFG.Wound
	if not W.Chance[blow] or wounds >= W.Most then return 0 end
	return math.min(1, W.Chance[blow] * (1 + W.MissBonus * misses))
end

function L.wounded(limb)
	return limb.broken or L.condition(limb.hp, false).id == "wounded"
end

-- All effects of a limbs table: multipliers (1 = unhurt) and flags.
function L.effects(limbs)
	local sum = {}
	local broken = {}
	for id, costs in pairs(L.CFG.Effects) do
		local limb = limbs[id]
		if limb and L.wounded(limb) then
			broken[id] = limb.broken or nil
			for key, v in pairs(costs) do
				if limb.broken or not key:find("Broken") then sum[key] = (sum[key] or 0) + v end
			end
		end
	end
	local function left(key) return math.max(0.2, 1 - (sum[key] or 0)) end
	return {
		HurtDamageMul = left("damage"), GuardCostMul = 1 + (sum.guard or 0),
		SprintMul = left("sprint"), DashMul = left("dash"), PoiseRegenMul = left("poise"),
		Hearing = left("hearing"), Vision = left("vision"),
		MoveMul = left("moveBroken"), JumpMul = left("jumpBroken"),
		NoSprint = (broken.LeftLeg or broken.RightLeg) and true or nil,
		Concussed = broken.Head and true or nil,
	}
end

-- Effects as short lines for the X-ray menu, for one region.
function L.effectLines(regionId, hp, broken)
	local limbs = L.newLimbs()
	limbs[regionId] = { hp = hp, broken = broken }
	local e = L.effects(limbs)
	local lines = {}
	local function line(text, share)
		if share > 0.005 then table.insert(lines, text:format(math.floor(share * 100 + 0.5))) end
	end
	line("Blows do %d%% less damage", 1 - e.HurtDamageMul)
	line("Holding a block costs %d%% more posture", e.GuardCostMul - 1)
	line("Sprints %d%% slower", 1 - e.SprintMul)
	line("Dashes %d%% shorter", 1 - e.DashMul)
	line("Posture recovers %d%% slower", 1 - e.PoiseRegenMul)
	line("Hears %d%% less for a moment", 1 - e.Hearing)
	line("Sees %d%% less for a moment", 1 - e.Vision)
	line("Moves %d%% slower", 1 - e.MoveMul)
	line("Jumps %d%% lower", 1 - e.JumpMul)
	if e.NoSprint then table.insert(lines, "Cannot sprint") end
	if e.Concussed then table.insert(lines, "Concussed: the world sways") end
	return lines
end

-- Reads one region from a character's attributes (client or server).
-- Returns { hp, broken, cond, lines } or nil when the character has no limb data.
function L.describe(char, regionId)
	if not char then return nil end
	local hp = char:GetAttribute("Limb_" .. regionId)
	if hp == nil then return nil end
	local broken = char:GetAttribute("LimbBroken_" .. regionId) == true
	return {
		hp = hp, broken = broken, cond = L.condition(hp, broken),
		lines = L.effectLines(regionId, hp, broken),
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
