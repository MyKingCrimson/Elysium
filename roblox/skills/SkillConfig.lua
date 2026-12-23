-- Elysium: Ringbearers — combat and gathering skills: every number (shared)
-- Put this ModuleScript in ReplicatedStorage.Skills, named "SkillConfig".
--
-- Strength, Dexterity, Magic Attunement (combat) and Hunting (gathering).
-- Levels 1-99 on the same XP curve as Mining and Smithing (CraftConfig.Skills.Curve).
-- Values marked (proposed) are first-build defaults: change them here, nothing
-- else. Gaps are listed under OPEN QUESTIONS in skills\SKILLS-REPORT.md.

local K = {}

---------------------------------------------------------------------------
-- SKILLS
---------------------------------------------------------------------------
K.Skills = {
	Order = { "Strength", "Dexterity", "Magic", "Hunting" },
	-- [ElysiumMastery] weapon classes level like skills, but stay out of Order (and so out of the HUD list)
	Weapons = { "Light", "Medium", "Heavy" },
	Names = { Light = "Light Weapons", Medium = "Medium Weapons", Heavy = "Heavy Weapons", Strength = "Strength", Dexterity = "Dexterity", Magic = "Magic Attunement", Hunting = "Hunting" },
	-- Shown in the Skills window too, read from their player attributes when present
	Others = { "Mining", "Smithing", "Crafting" },
	MaxLevel = 99,
	-- fallback when ReplicatedStorage.Craft.CraftConfig is missing; normally read from there
	Curve = { A = 300, B = 7, D = 4 },
	-- curve speed: XP needed for a level is divided by this (proposed: Hunting levels early and naturally)
	Speed = { Weapon = 2, Hunting = 1.3 },
	-- tag letters used by scaling tags -> skill
	TagSkill = { STR = "Strength", DEX = "Dexterity", MAG = "Magic" },
}

---------------------------------------------------------------------------
-- STAT CURVES (proposed)
-- bonus(level) = Max * ((level - 1) / 98) ^ Exp     (0 at level 1, Max at 99)
---------------------------------------------------------------------------
K.Curves = {
	Strength = {
		Damage = { Max = 0.60, Exp = 1 }, -- STR-scaled damage, melee and ranged
		Carry = { Max = 0.25, Exp = 1 }, -- carry limit
		Poise = { Max = 0.25, Exp = 1 }, -- effective poise: poise damage and knockback taken / (1 + bonus)
	},
	Dexterity = {
		Damage = { Max = 0.60, Exp = 1 }, -- DEX-scaled damage, melee and ranged
		AttackSpeed = { Max = 0.10, Exp = 1 }, -- DEX weapons: wind-up and recovery / (1 + bonus x DEX share)
		RunSpeed = { Max = 0.08, Exp = 1 }, -- on foot only (mounts use their own speed)
		Stamina = { Max = 0.25, Exp = 1 }, -- Resolve regeneration
	},
	Magic = {
		Damage = { Max = 0.60, Exp = 1 }, -- spell damage
		Cost = { Max = 0.30, Exp = 1 }, -- mana cost reduction
		Effect = { Max = 0.30, Exp = 1 }, -- heals, shields, buffs and durations
	},
	Hunting = {
		Yield = { Max = 1.0, Exp = 1 }, -- extra part rolls on a skin (adds up to +1 roll at 99)
		Rare = { Max = 1.5, Exp = 1 }, -- rare part chance x (1 + bonus)
	},
}
---------------------------------------------------------------------------
-- [ElysiumMastery] WEAPON LEVELS
-- Every weapon has its own level, from hitting with it (curve: Speed.Weapon), and trains the class it belongs to.
-- A fighter's level with a weapon = Own x that weapon's level + (1 - Own) x its class level. It picks the look of
-- the attacks (AnimConfig.Mastery: adept, master) and nothing else: no damage, frames or reach.
---------------------------------------------------------------------------
K.Mastery = {
	Own = 0.5, -- (proposed)
	Class = { -- (proposed)
		Dagger = "Light", Karambit = "Light", Rapier = "Light", Kali = "Light", TwinBlades = "Light", Fists = "Light",
		Sword = "Medium", Katana = "Medium", Sabre = "Medium", Longsword = "Medium", Gladius = "Medium", Spear = "Medium",
		Qiang = "Medium", Hoplite = "Medium", Bo = "Medium", VikingAxe = "Medium", Mace = "Medium", Moonglaive = "Medium",
		Greatsword = "Heavy", Greataxe = "Heavy", Battleaxe = "Heavy", Twinsun = "Heavy",
	},
}
-- In PvP the damage bonuses apply at this share (1 = full) (proposed)
K.PvPDamageScale = 1

---------------------------------------------------------------------------
-- SCALING TAGS
-- Every weapon, attack and spell has a tag: one skill, or a split that sums to 100.
---------------------------------------------------------------------------
K.Tags = {
	-- WeaponData weapons (combat uses these names)
	Weapons = {
		Dagger = { DEX = 100 },
		Sword = { STR = 50, DEX = 50 }, -- arming sword: balanced (proposed)
		Spear = { DEX = 100 },
		Greataxe = { STR = 100 },
		Fists = { STR = 60, DEX = 40 }, -- (proposed)
		-- animation overhaul weapons (same split as WeaponData.<weapon>.Tag)
		Karambit = { DEX = 100 }, Rapier = { DEX = 100 }, Katana = { DEX = 100 }, Sabre = { DEX = 100 },
		Longsword = { STR = 50, DEX = 50 }, Gladius = { STR = 50, DEX = 50 }, Greatsword = { STR = 100 },
		Qiang = { DEX = 100 }, Hoplite = { DEX = 100 }, Bo = { DEX = 100 },
		Battleaxe = { STR = 100 }, VikingAxe = { STR = 100 }, Mace = { STR = 100 },
		Kali = { DEX = 100 }, TwinBlades = { DEX = 100 },
		Twinsun = { STR = 70, MAG = 30 }, Moonglaive = { DEX = 60, MAG = 40 }, -- iconic placeholders (proposed)
	},
	-- Weapon classes for gear that does not fight yet (ranged, foci, more melee)
	Classes = {
		Greatsword = { STR = 100 }, Mace = { STR = 100 }, Axe = { STR = 100 }, Battleaxe = { STR = 100 }, Hammer = { STR = 100 },
		HeavyCrossbow = { STR = 100 }, Greatbow = { STR = 100 }, ThrowingAxe = { STR = 100 }, Javelin = { STR = 100 },
		Dagger = { DEX = 100 }, Rapier = { DEX = 100 }, Scimitar = { DEX = 100 }, Spear = { DEX = 100 },
		Bow = { DEX = 100 }, LightCrossbow = { DEX = 100 }, ThrowingKnife = { DEX = 100 },
		Staff = { MAG = 100 }, Wand = { MAG = 100 }, Focus = { MAG = 100 },
	},
	-- Forged weapons made of a metal with MagicAffinity >= MinAffinity (silver, gold,
	-- electrum, platinum, mithral) move this share of the tag to MAG:
	--   MAG share = MagicAffinity / 100 x AffinityShare   (silver 90 -> 45 % MAG) (proposed)
	MagicMetal = { MinAffinity = 50, AffinityShare = 0.5 },
}

---------------------------------------------------------------------------
-- COMBAT XP (Phase 1)
--   XP = effective damage x XPPerDamage x target XP multiplier x level penalty,
--   split by the attack's tag. Effective = HP actually removed.
---------------------------------------------------------------------------
K.CombatXP = {
	XPPerDamage = 0.4, -- (proposed)
	-- what a target is worth: creature = Creatures[id].xpMult; hostile NPC (bandits) below
	HostileNpcMult = 1.5, HostileNpcLevel = 12, -- (proposed)
	-- training dummies, punching bags and wanderers: this share of XP while the skill is
	-- below UntilLevel, then nothing. Set Mult = 0 for none at all. (proposed)
	Dummy = { Mult = 0.25, UntilLevel = 10, Level = 1 },
	-- PvP gives nothing. Players never count as XP targets.
	-- level penalty: targets far below the skill's level give less (proposed)
	--   below by <= From: full; linear to (1 - Max) at From + Span below; floor (1 - Max)
	LevelPenalty = { From = 10, Span = 10, Max = 0.5 },
	-- XP popups are batched per skill and sent this often (s)
	PopupEvery = 0.6,
}

---------------------------------------------------------------------------
-- EQUIPMENT GATES (proposed)
---------------------------------------------------------------------------
K.Gates = {
	-- forged armour by metal: the level needed in the cut's skill (Strength for plate and medium, Dexterity for
	-- the Duelist cut, Magic for the Spellward cut)
	ForgedArmour = { Copper = 1, Iron = 10, Silver = 15, Steel = 20, ColdIron = 30, Gold = 35, Obsidian = 40, CrimsonSteel = 45, Platinum = 50, Mithral = 55, Adamantine = 70 },
	-- hand-made armour by look style
	Style = {
		plate = { skill = "Strength", lvl = 20 }, -- heavy
		mail = { skill = "Strength", lvl = 10 }, -- medium
		leather = { skill = "Dexterity", lvl = 1 }, -- light (tier 1 is ungated; leatherworking tiers raise it)
		robe = { skill = "Magic", lvl = 10 }, -- robes (none exist yet)
	},
	-- exact item overrides: [itemId] = { Skill = level }
	Items = {},
	-- body implants (Body / X-ray menu). Upgrades come later, so these are listed but not installable yet.
	Implants = {
		IronsinewGraft = {
			name = "Ironsinew Graft", rarity = "rare", kind = "Graft", regions = { "LeftArm", "RightArm" },
			desc = "Braided iron cord set along the arm bones. Heavy blows land heavier.",
			stats = { Poise = 3 }, maxRank = 2, tint = "#8a7d6e", enabled = false, skill = { Strength = 40 },
		},
		QuickwireTendons = {
			name = "Quickwire Tendons", rarity = "rare", kind = "Graft", regions = { "LeftLeg", "RightLeg" },
			desc = "Fey-spun tendons that snap back faster than flesh.",
			stats = { Resolve = 3 }, maxRank = 2, tint = "#7c9c84", enabled = false, skill = { Dexterity = 40 },
		},
		AetherLattice = {
			name = "Aether Lattice", rarity = "legendary", kind = "Core", regions = { "Core" },
			desc = "A silver lattice under the sternum that hums when mana moves.",
			stats = { Ward = 4 }, maxRank = 1, tint = "#8e7cc6", enabled = false, skill = { Magic = 45 },
		},
	},
}

---------------------------------------------------------------------------
-- SPELLS (placeholders until a spell system exists)
---------------------------------------------------------------------------
K.Mana = { Max = 100, Regen = 8, RegenDelay = 1.0 } -- mana per second, after the last cast (proposed)
K.Spells = {
	Order = { "EmberBolt", "Mend", "Aegis" },
	EmberBolt = {
		name = "Ember Bolt", key = "Z", kind = "damage", tag = { MAG = 100 }, fire = true,
		cost = 20, cooldown = 1.2, damage = 18, range = 60, cone = 0.85, poise = 8, -- (proposed)
		desc = "A spitting coal thrown from the palm. Fire: an overkill can scorch a hide.",
	},
	-- Mend is ONE spell: ReplicatedStorage.SpellData.Spells.Mend, run by MagicService (cast time, the pulse,
	-- closing wounds and setting broken limbs). Its key is SpellData.Input.Mend. Here: only its mana cost and
	-- the Magic skill's share (heal x SkillSpellEffect, XP for healing hostile wounds, flat cast XP).
	Mend = {
		name = "Mend", key = "X", kind = "heal", via = "Magic", tag = { MAG = 100 },
		cost = 25, range = 28, -- range: the ally you face within it is mended, else yourself (proposed)
		desc = "Closes wounds and sets broken limbs, with a pulse of light. Mends you, or the ally in front of you.",
	},
	Aegis = {
		name = "Aegis", key = "V", kind = "shield", tag = { MAG = 100 },
		cost = 30, cooldown = 12, shield = 30, duration = 8, -- shield points; lasts duration s (proposed)
		desc = "A pane of hard air that takes blows meant for you.",
	},
}
-- spells run by MagicService take their cooldown (shown on the HUD and in the Skills window) from its data
for id, sp in pairs(K.Spells) do
	if type(sp) == "table" and sp.via == "Magic" then
		local ok, data = pcall(function()
			return require(game:GetService("ReplicatedStorage"):WaitForChild("SpellData", 5))
		end)
		local magic = ok and data and data.Spells and data.Spells[id]
		sp.cooldown = magic and magic.Cooldown or 12
	end
end
K.SpellXP = {
	CastShare = 0.05, -- every successful cast: 5 % of the spell's base cost as flat XP (proposed)
	CastCooldown = 10, -- s per spell: flat cast XP is given at most this often (proposed)
	-- heals and shields give XP like damage: per point healed or absorbed x XPPerDamage.
	-- Only healing of wounds that hostile NPCs or creatures dealt counts (a "wound pool" per
	-- target; PvP, falls and self-inflicted damage never fill it), and only shield points
	-- that absorb hostile NPC or creature damage count.
	HealXPPerPoint = 0.4, ShieldXPPerPoint = 0.4,
}

---------------------------------------------------------------------------
-- HUNTING (Phase 5)
---------------------------------------------------------------------------
K.Hunting = {
	KillShare = 0.15, -- share of max HP a player must deal to get kill XP and their own skin
	CorpseSeconds = 120, -- (proposed)
	OwnerSeconds = 60, -- owners' exclusive window (proposed)
	PublicSkins = 1, -- skins open to anyone after the window, in all (proposed)
	SkinXPShare = 1.0, -- skin XP = kill XP x this (proposed)
	SkinSeconds = { Base = 3.6, PerTier = 0.15, Min = 2, Max = 4 }, -- time = Base / (1 + PerTier x (tier - 1)), clamped
	SkinRange = 9, -- studs; moving further than SkinMove from the start interrupts
	SkinMove = 3.5,
	-- yield: rolls = Rolls[1..2] + knife.yield + floor(Hunting yield bonus + rng); each roll picks from the table
	-- rare chance = rare.chance x (1 + Hunting rare bonus) x knife.rare
	Scorch = { Enabled = true, OverkillShare = 0.25 }, -- a fire killing blow with overkill >= 25 % of max HP scorches hides (proposed)
	-- spawning
	ActiveRadius = 700, -- a zone spawns while a player is within its radius + this
	TickSeconds = 4,
	RespawnSeconds = { 25, 45 },
	DespawnIdle = 90, -- s with no player near: the zone's creatures are removed
	Aggro = { Check = 0.4, Leash = 70 },
}

-- Skinning knives: a Smithing product (CraftConfig.Smithing.Types.SkinningKnife).
-- Tier by metal. yield = extra rolls, rare = rare-chance multiplier, speed via SkinSeconds.PerTier.
K.Knives = {
	Copper = { tier = 1, yield = 0, rare = 1.0 },
	Iron = { tier = 2, yield = 0, rare = 1.1 },
	Steel = { tier = 3, yield = 1, rare = 1.2 },
	ColdIron = { tier = 4, yield = 1, rare = 1.35 },
	Obsidian = { tier = 5, yield = 1, rare = 1.5 },
	Mithral = { tier = 6, yield = 2, rare = 1.7 },
	Adamantine = { tier = 7, yield = 2, rare = 2.0 },
}

-- Hunting materials: stackable, weight, guide value (gold). Cooking and Leatherworking
-- come later; these exist now as items and trade on the Trade Ledger.
--   icon: hide | meat | bone | horn | fang | feather | sinew | core
K.Materials = {
	-- hides and pelts (leatherworking)
	HarePelt = { name = "Hare Pelt", icon = "hide", color = "#b39b7a", value = 4, weight = 0.3, use = "Leatherworking" },
	DeerHide = { name = "Deer Hide", icon = "hide", color = "#9c6b45", value = 10, weight = 1.5, use = "Leatherworking" },
	BoarHide = { name = "Boar Hide", icon = "hide", color = "#5c4434", value = 18, weight = 2, use = "Leatherworking" },
	WolfPelt = { name = "Wolf Pelt", icon = "hide", color = "#7a7670", value = 26, weight = 1.5, use = "Leatherworking" },
	BearPelt = { name = "Bear Pelt", icon = "hide", color = "#4a3527", value = 55, weight = 4, use = "Leatherworking" },
	ScorchedHide = { name = "Scorched Hide", icon = "hide", color = "#3a2a20", value = 2, weight = 1, use = "Leatherworking (poor)",
		desc = "Burnt through in places. A clean kill would have kept it whole." },
	-- raw meat (cooking)
	RawHare = { name = "Raw Hare", icon = "meat", color = "#c26a5a", value = 3, weight = 0.4, use = "Cooking" },
	RawGrouse = { name = "Raw Grouse", icon = "meat", color = "#d98a74", value = 3, weight = 0.3, use = "Cooking" },
	RawVenison = { name = "Raw Venison", icon = "meat", color = "#a8463a", value = 7, weight = 0.8, use = "Cooking" },
	RawBoar = { name = "Raw Boar", icon = "meat", color = "#b8564b", value = 9, weight = 1, use = "Cooking" },
	RawWolf = { name = "Raw Wolf Meat", icon = "meat", color = "#8e3a33", value = 6, weight = 0.8, use = "Cooking" },
	RawBear = { name = "Raw Bear Meat", icon = "meat", color = "#7e2f2a", value = 14, weight = 1.2, use = "Cooking" },
	-- bones, horns, teeth, feathers, sinew
	Bone = { name = "Bone", icon = "bone", color = "#e6dcc6", value = 2, weight = 0.4, use = "Crafting" },
	Antler = { name = "Antler", icon = "horn", color = "#cbb08a", value = 9, weight = 0.6, use = "Crafting" },
	BoarTusk = { name = "Boar Tusk", icon = "horn", color = "#efe4cc", value = 12, weight = 0.3, use = "Crafting" },
	WolfFang = { name = "Wolf Fang", icon = "fang", color = "#f1ead8", value = 8, weight = 0.05, use = "Crafting" },
	BearClaw = { name = "Bear Claw", icon = "fang", color = "#2e2622", value = 16, weight = 0.1, use = "Crafting" },
	Feather = { name = "Grouse Feather", icon = "feather", color = "#8a7458", value = 1, weight = 0.01, use = "Fletching" },
	Sinew = { name = "Sinew", icon = "sinew", color = "#c9a98a", value = 5, weight = 0.1, use = "Fletching, bowstrings" },
	-- rare parts
	SilverHarePelt = { name = "Silver Hare Pelt", icon = "hide", color = "#d9dde2", value = 60, weight = 0.3, rarity = "rare", use = "Leatherworking" },
	WhiteStagAntler = { name = "White Stag Antler", icon = "horn", color = "#f5f1e6", value = 140, weight = 0.6, rarity = "rare", use = "Crafting" },
	AlphaWolfPelt = { name = "Alpha Wolf Pelt", icon = "hide", color = "#4f4b47", value = 180, weight = 1.8, rarity = "rare", use = "Leatherworking" },
	GreatBearHeart = { name = "Great Bear Heart", icon = "core", color = "#8a1f22", value = 260, weight = 1, rarity = "legendary", use = "Alchemy (not built)" },
	MoonmarkedPelt = { name = "Moonmarked Pelt", icon = "hide", color = "#c8cfe0", value = 420, weight = 1.8, rarity = "legendary", use = "Leatherworking",
		desc = "Silver-white where Aranyi's mark ran through the fur. Taken only under a full moon." },
	MoonCore = { name = "Moon Core", icon = "core", color = "#b8c4ff", value = 900, weight = 0.5, rarity = "unique", use = "Enchanting (not built)",
		desc = "A cold, faintly glowing knot found in the chest of a moonmarked wolf." },
}

-- Creatures. level: used for the combat-XP level penalty and gates skinning (huntLvl).
--   hp, speed, xpMult (combat XP), xp (Hunting kill XP), behaviour: flee | defend | hostile
--   active: day | night | any | fullmoon      attack: creature's swing (CombatServer custom weapon)
--   loot: { item, min, max, chance }   rare: { item, chance }   hide: items a scorch turns into ScorchedHide
--   look: placeholder model (CreatureModels)
K.Creatures = {
	Hare = {
		name = "Hare", level = 1, huntLvl = 1, hp = 20, speed = 22, xpMult = 1, xp = 25, behaviour = "flee", active = "day",
		loot = { { "HarePelt", 1, 1, 1 }, { "RawHare", 1, 1, 1 }, { "Bone", 0, 1, 0.5 } }, hide = { HarePelt = true },
		rare = { { "SilverHarePelt", 0.02 } },
		look = { kind = "small", size = 0.55, color = "#a58a68", belly = "#d9c8a8", ears = "long" },
	},
	Grouse = {
		name = "Grouse", level = 1, huntLvl = 1, hp = 15, speed = 18, xpMult = 1, xp = 20, behaviour = "flee", active = "day",
		loot = { { "Feather", 3, 6, 1 }, { "RawGrouse", 1, 1, 1 }, { "Bone", 0, 1, 0.3 } },
		look = { kind = "bird", size = 0.5, color = "#7a6448", belly = "#b49c7c" },
	},
	Deer = {
		name = "Deer", level = 5, huntLvl = 5, hp = 60, speed = 24, xpMult = 1, xp = 50, behaviour = "flee", active = "day",
		loot = { { "DeerHide", 1, 1, 1 }, { "RawVenison", 1, 2, 1 }, { "Antler", 0, 2, 0.6 }, { "Bone", 1, 2, 0.8 }, { "Sinew", 0, 1, 0.5 } },
		hide = { DeerHide = true }, rare = { { "WhiteStagAntler", 0.015 } },
		look = { kind = "quad", size = 1.0, color = "#9c6b45", belly = "#d8bf9a", antlers = true },
	},
	Boar = {
		name = "Boar", level = 15, huntLvl = 15, hp = 140, speed = 18, xpMult = 1.6, xp = 110, behaviour = "defend", active = "any",
		attack = { Damage = 10, Windup = 0.55, Recovery = 0.6, Range = 6, Cone = 0.3, Poise = 18, Knockback = 30, Lift = 10, Stun = 0.5 },
		loot = { { "BoarHide", 1, 1, 1 }, { "RawBoar", 1, 2, 1 }, { "BoarTusk", 0, 2, 0.7 }, { "Bone", 1, 2, 0.8 }, { "Sinew", 0, 1, 0.5 } },
		hide = { BoarHide = true },
		look = { kind = "quad", size = 0.85, color = "#4a3a2e", belly = "#6e5a48", tusks = true, stocky = true },
	},
	Wolf = {
		name = "Wolf", level = 25, huntLvl = 25, hp = 120, speed = 24, xpMult = 2.2, xp = 160, behaviour = "hostile", active = "night", aggro = 45,
		attack = { Damage = 12, Windup = 0.45, Recovery = 0.5, Range = 6, Cone = 0.4, Poise = 15, Knockback = 20, Lift = 6, Stun = 0.4 },
		loot = { { "WolfPelt", 1, 1, 1 }, { "RawWolf", 1, 1, 1 }, { "WolfFang", 1, 3, 0.8 }, { "Bone", 1, 2, 0.8 }, { "Sinew", 0, 2, 0.6 } },
		hide = { WolfPelt = true }, rare = { { "AlphaWolfPelt", 0.03 } },
		look = { kind = "quad", size = 0.9, color = "#77736c", belly = "#a9a59c", ears = "pointed", tail = "bushy" },
	},
	Bear = {
		name = "Bear", level = 40, huntLvl = 40, hp = 320, speed = 20, xpMult = 3.0, xp = 350, behaviour = "hostile", active = "any", aggro = 30,
		attack = { Damage = 22, Windup = 0.8, Recovery = 0.8, Range = 7.5, Cone = 0.3, Poise = 40, Knockback = 45, Lift = 14, Stun = 0.7 },
		loot = { { "BearPelt", 1, 1, 1 }, { "RawBear", 2, 3, 1 }, { "BearClaw", 1, 4, 0.8 }, { "Bone", 2, 3, 1 }, { "Sinew", 1, 2, 0.7 } },
		hide = { BearPelt = true }, rare = { { "GreatBearHeart", 0.025 } },
		look = { kind = "quad", size = 1.5, color = "#4a3527", belly = "#5e4636", stocky = true, ears = "round" },
	},
	MoonmarkedWolf = {
		name = "Moonmarked Wolf", level = 55, huntLvl = 50, hp = 700, speed = 27, xpMult = 4.5, xp = 900, behaviour = "hostile", active = "fullmoon", aggro = 60,
		attack = { Damage = 26, Windup = 0.45, Recovery = 0.45, Range = 7, Cone = 0.35, Poise = 30, Knockback = 35, Lift = 10, Stun = 0.5 },
		loot = { { "MoonmarkedPelt", 1, 1, 1 }, { "WolfFang", 2, 4, 1 }, { "Bone", 2, 3, 1 }, { "Sinew", 1, 3, 1 } },
		hide = { MoonmarkedPelt = true }, rare = { { "MoonCore", 0.08 } },
		look = { kind = "quad", size = 1.25, color = "#c8cfe0", belly = "#e6ebf5", ears = "pointed", tail = "bushy", glow = "#9fb4ff" },
	},
}
K.CreatureOrder = { "Hare", "Grouse", "Deer", "Boar", "Wolf", "Bear", "MoonmarkedWolf" }

-- Spawn zones around ElysiumMap.Locations markers (proposed placements: move freely).
--   ring = { min, max } studs from the marker; cap = most alive at once; weights per creature
K.Zones = {
	{ id = "HearthholmMeadows", anchor = "Hearthholm", ring = { 220, 520 }, cap = 8, biome = "meadow",
		weights = { Hare = 5, Grouse = 3, Deer = 3 } },
	{ id = "OrchardWoods", anchor = "Orchard Watchfort", ring = { 160, 420 }, cap = 7, biome = "forest",
		weights = { Hare = 2, Deer = 4, Boar = 2, Wolf = 2 } },
	{ id = "LumengardForest", anchor = "Lumengard", ring = { 380, 750 }, cap = 7, biome = "forest",
		weights = { Deer = 3, Boar = 3, Wolf = 3 } },
	{ id = "ArrendellWilds", anchor = "Arrendell", ring = { 300, 700 }, cap = 7, biome = "forest",
		weights = { Deer = 4, Grouse = 2, Boar = 2, Wolf = 2 } },
	{ id = "AstorreHighlands", anchor = "Astorre City", ring = { 300, 650 }, cap = 6, biome = "mountain",
		weights = { Boar = 2, Wolf = 2, Bear = 3 } },
	{ id = "AxholmPines", anchor = "Axholm", ring = { 300, 700 }, cap = 7, biome = "taiga",
		weights = { Wolf = 4, Bear = 3, Deer = 2, MoonmarkedWolf = 1 } },
	{ id = "DalbryEdge", anchor = "Dalbry", ring = { 300, 700 }, cap = 6, biome = "taiga",
		weights = { Wolf = 3, Bear = 2, MoonmarkedWolf = 2 } },
}

return K
