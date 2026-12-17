-- Elysium skills installer: Strength, Dexterity, Magic Attunement, Hunting. Run in Studio (Edit mode),
-- after the combat, UI, equipment, fighting and craft installers (and the admin one, if used).
-- Writes:
--   ReplicatedStorage.Skills: SkillConfig, SkillData, CreatureModels (ModuleScripts)
--   ServerScriptService: SkillService, HuntingService, SpellService, SkillTests (ModuleScripts), SkillServer (Script)
--   StarterPlayerScripts: SkillsClient (LocalScript)
-- Patches (each once, marked [ElysiumSkills]; all-or-nothing per script):
--   CombatServer     damage hooks (STR/DEX/MAG scaling, shields, XP ledger), DEX attack and run
--                    speed, Strength poise, creature fighters and spell damage (ServerStorage.CombatNPC)
--   GameServer       skill XP in the character save, Strength carry bonus
--   EquipmentService skill gates on armour and body implants
--   ItemData         hunting materials (and the Trade Ledger hookup)
--   EquipmentClient  a Skills button in the character menu
--   ElysiumUI        icons for hides, meat, bones, horns, fangs, feathers, sinew, cores, knives
--   CraftConfig      the Skinning Knife smithing type (only if the craft install predates it)
--   CraftData        tool icon / model from the smithing type
-- Safe to rerun: modules are rewritten, patches are skipped when present.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local report = {}

local function put(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= class then s:Destroy() s = nil end
	if not s then
		s = Instance.new(class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = source
	table.insert(report, "wrote " .. s:GetFullName() .. " (" .. #source .. ")")
end

local folder = RS:FindFirstChild("Skills")
if folder and not folder:IsA("Folder") then folder:Destroy() folder = nil end
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Skills"
	folder.Parent = RS
end
put(folder, "ModuleScript", "SkillConfig", [==========[-- Elysium: Ringbearers — combat and gathering skills: every number (shared)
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
	Names = { Strength = "Strength", Dexterity = "Dexterity", Magic = "Magic Attunement", Hunting = "Hunting" },
	-- Shown in the Skills window too, read from their player attributes when present
	Others = { "Mining", "Smithing", "Crafting" },
	MaxLevel = 99,
	-- fallback when ReplicatedStorage.Craft.CraftConfig is missing; normally read from there
	Curve = { A = 300, B = 7, D = 4 },
	-- curve speed: XP needed for a level is divided by this (proposed: Hunting levels early and naturally)
	Speed = { Hunting = 1.3 },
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
	-- forged armour by metal: the level needed in the cut's skill (Strength for plate, Dexterity for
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
]==========])
put(folder, "ModuleScript", "SkillData", [==========[-- Elysium: Ringbearers — skill formulas and hunting items (shared)
-- Put this ModuleScript in ReplicatedStorage.Skills, named "SkillData".
--
-- Formulas the server decides with and the client previews with: levels per
-- skill (same curve as Mining/Smithing, with a per-skill speed), stat
-- bonuses, scaling tags, the combat-XP level penalty and equipment gates.
--
-- SkillData.install(Items) is called by ItemData ([ElysiumSkills] patch). It
-- adds the hunting materials and registers them with the Trade Ledger
-- (CraftConfig.ByProducts, which the market treats as materials), and adds
-- the skill-gated body implants to BodyData.

local Skills = script.Parent
local K = require(Skills:WaitForChild("SkillConfig"))

local D = { K = K }

local function hex(s) return Color3.fromHex(s) end

---------------------------------------------------------------------------
-- XP curve (CraftData's, read from CraftConfig so the two never drift)
---------------------------------------------------------------------------
local curve = K.Skills.Curve
do
	local craft = Skills.Parent:FindFirstChild("Craft")
	local cfg = craft and craft:FindFirstChild("CraftConfig")
	if cfg then
		local ok, C = pcall(require, cfg)
		if ok and C and C.Skills and C.Skills.Curve then curve = C.Skills.Curve end
	end
end
local XP = { [1] = 0 }
do
	local pts = 0
	for l = 1, K.Skills.MaxLevel - 1 do
		pts += math.floor(l + curve.A * 2 ^ (l / curve.B))
		XP[l + 1] = math.floor(pts / curve.D)
	end
end
D.XPTable = XP

local function speed(skill) return K.Skills.Speed[skill] or 1 end

-- XP needed to reach level l in this skill
function D.xpForLevel(skill, l)
	l = math.clamp(l, 1, K.Skills.MaxLevel)
	return math.ceil(XP[l] / speed(skill))
end

function D.levelForXp(skill, xp)
	local v = (xp or 0) * speed(skill)
	local lo, hi = 1, K.Skills.MaxLevel
	while lo < hi do
		local mid = math.ceil((lo + hi) / 2)
		if XP[mid] <= v then lo = mid else hi = mid - 1 end
	end
	return lo
end

-- 0..1 progress through the current level
function D.progress(skill, xp)
	local l = D.levelForXp(skill, xp)
	if l >= K.Skills.MaxLevel then return 1, l end
	local a, z = D.xpForLevel(skill, l), D.xpForLevel(skill, l + 1)
	return math.clamp((xp - a) / math.max(1, z - a), 0, 1), l
end

---------------------------------------------------------------------------
-- Stat bonuses
---------------------------------------------------------------------------
function D.bonus(skill, stat, level)
	local c = K.Curves[skill] and K.Curves[skill][stat]
	if not c then return 0 end
	local t = math.clamp(((level or 1) - 1) / (K.Skills.MaxLevel - 1), 0, 1)
	return c.Max * t ^ (c.Exp or 1)
end

-- every bonus of a skill at a level, for menus: { {stat, value, text} }
local STAT_TEXT = {
	Strength = {
		{ "Damage", "STR-scaled damage +%d%%" }, { "Carry", "Carry limit +%d%%" }, { "Poise", "Poise (stagger, knockback) +%d%%" },
	},
	Dexterity = {
		{ "Damage", "DEX-scaled damage +%d%%" }, { "AttackSpeed", "DEX weapon attack speed +%.1f%%" },
		{ "RunSpeed", "Run speed on foot +%.1f%%" }, { "Stamina", "Resolve recovery +%d%%" },
	},
	Magic = {
		{ "Damage", "Spell damage +%d%%" }, { "Cost", "Spell mana cost -%d%%" }, { "Effect", "Heals, shields, durations +%d%%" },
	},
	Hunting = {
		{ "Yield", "Extra parts per skin +%.2f" }, { "Rare", "Rare part chance +%d%%" },
	},
}
function D.bonusLines(skill, level)
	local out = {}
	for _, e in ipairs(STAT_TEXT[skill] or {}) do
		local v = D.bonus(skill, e[1], level)
		local shown = e[1] == "Yield" and v or v * 100
		if e[2]:find("%%d") then shown = math.floor(shown + 0.5) end -- %d needs a whole number
		table.insert(out, { stat = e[1], value = v, text = e[2]:format(shown) })
	end
	return out
end

---------------------------------------------------------------------------
-- Scaling tags
---------------------------------------------------------------------------
-- normalises { STR = 60, DEX = 40 } to shares { Strength = 0.6, Dexterity = 0.4 }
function D.shares(tag)
	if type(tag) ~= "table" then return nil end
	local total, out = 0, {}
	for k, v in pairs(tag) do
		if K.Skills.TagSkill[k] and type(v) == "number" and v > 0 then total += v end
	end
	if total <= 0 then return nil end
	for k, v in pairs(tag) do
		local skill = K.Skills.TagSkill[k]
		if skill and type(v) == "number" and v > 0 then out[skill] = (out[skill] or 0) + v / total end
	end
	return out
end

-- tag of a combat weapon, shifted toward MAG for magic metals (forged item def optional)
function D.weaponTag(weaponName, itemDef)
	local base = K.Tags.Weapons[weaponName] or K.Tags.Classes[weaponName]
	if not base then return nil end
	local tag = table.clone(base)
	local mat = itemDef and itemDef.craft and itemDef.craft.mat
	if mat then
		local craft = Skills.Parent:FindFirstChild("Craft")
		local cfg = craft and craft:FindFirstChild("CraftConfig")
		local ok, C = false, nil
		if cfg then ok, C = pcall(require, cfg) end
		local m = ok and C and C.Materials and C.Materials[mat]
		local aff = m and m.props and m.props[5] or 0
		local MM = K.Tags.MagicMetal
		if aff >= MM.MinAffinity then
			local magShare = aff / 100 * MM.AffinityShare -- of the whole tag
			local total = 0
			for _, v in pairs(tag) do total += v end
			for k, v in pairs(tag) do tag[k] = v * (1 - magShare) end
			tag.MAG = (tag.MAG or 0) + total * magShare
		end
	end
	return tag
end

-- damage multiplier for an attack with these shares and skill levels
function D.damageMul(shares, levels, pvp)
	if not shares then return 1 end
	local m = 0
	for skill, share in pairs(shares) do
		m += share * (1 + D.bonus(skill, "Damage", levels[skill] or 1))
	end
	if pvp then m = 1 + (m - 1) * K.PvPDamageScale end
	return m
end

---------------------------------------------------------------------------
-- Combat XP level penalty
---------------------------------------------------------------------------
function D.levelPenalty(skillLevel, targetLevel)
	local P = K.CombatXP.LevelPenalty
	local below = (skillLevel or 1) - (targetLevel or 1)
	if below <= P.From then return 1 end
	local t = math.clamp((below - P.From) / math.max(1, P.Span), 0, 1)
	return 1 - P.Max * t
end

---------------------------------------------------------------------------
-- Equipment gates: returns { [skill] = level } or nil
---------------------------------------------------------------------------
-- forged armour type -> the skill that gates it: Strength cut, Dexterity cut, Arcane cut
local ARMOUR_TYPES = {
	Helm = "Strength", Cuirass = "Strength", Gauntlets = "Strength", Greaves = "Strength", Sabatons = "Strength",
	DexHelm = "Dexterity", DexCuirass = "Dexterity", DexBracers = "Dexterity", DexGreaves = "Dexterity", DexBoots = "Dexterity",
	ArcaneCrown = "Magic", ArcaneRobe = "Magic", ArcaneCuffs = "Magic", ArcaneLeggings = "Magic", ArcaneShoes = "Magic",
}
function D.gateFor(id, def)
	if not def then return nil end
	if K.Gates.Items[id] then return K.Gates.Items[id] end
	if def.skillGate then return def.skillGate end
	local craft = def.craft
	if craft and craft.type and ARMOUR_TYPES[craft.type] then
		local lvl = K.Gates.ForgedArmour[craft.mat]
		if lvl and lvl > 1 then return { [ARMOUR_TYPES[craft.type]] = lvl } end
		return nil
	end
	local style = def.look and def.look.style
	local g = style and K.Gates.Style[style]
	if g and (def.kind == "armor") and g.lvl > 1 then return { [g.skill] = g.lvl } end
	return nil
end

-- ok, reason for a player whose levels are given
function D.meetsGate(gate, levels)
	if not gate then return true end
	for skill, lvl in pairs(gate) do
		if (levels[skill] or 1) < lvl then
			return false, ("Needs %s level %d."):format(K.Skills.Names[skill] or skill, lvl)
		end
	end
	return true
end

---------------------------------------------------------------------------
-- Knives
---------------------------------------------------------------------------
-- knife stats of an item def, or nil
function D.knifeOf(def)
	local craft = def and def.craft
	if not (craft and craft.type == "SkinningKnife") then return nil end
	local k = K.Knives[craft.mat]
	if not k then return nil end
	return { tier = k.tier, yield = k.yield, rare = k.rare, mat = craft.mat }
end

function D.skinSeconds(tier)
	local S = K.Hunting.SkinSeconds
	return math.clamp(S.Base / (1 + S.PerTier * ((tier or 1) - 1)), S.Min, S.Max)
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
local Items = {}
D.Items = Items
local USES_CREATURE = {}
for cid, c in pairs(K.Creatures) do
	for _, l in ipairs(c.loot or {}) do USES_CREATURE[l[1]] = USES_CREATURE[l[1]] or c.name end
	for _, r in ipairs(c.rare or {}) do USES_CREATURE[r[1]] = USES_CREATURE[r[1]] or c.name end
end
local LVL = {}
for _, c in pairs(K.Creatures) do
	for _, l in ipairs(c.loot or {}) do LVL[l[1]] = math.min(LVL[l[1]] or 99, c.huntLvl) end
	for _, r in ipairs(c.rare or {}) do LVL[r[1]] = math.min(LVL[r[1]] or 99, c.huntLvl) end
end

for id, m in pairs(K.Materials) do
	local from = USES_CREATURE[id]
	Items[id] = {
		name = m.name, kind = "material", rarity = m.rarity or "common", stack = 50, weight = m.weight or 0.5,
		icon = m.icon, iconColor = hex(m.color),
		caption = "Hunting · " .. (m.use or "Material"),
		desc = m.desc or ((from and ("Taken from a " .. from:lower() .. ". ") or "") .. "Used in " .. (m.use or "crafting") .. "."),
		craft = { cat = "hunting", lvl = LVL[id] or 1 }, -- listed in the admin menu's Crafting tab
		hunting = true,
	}
end

local installed = false
function D.install(itemTable)
	for id, def in pairs(Items) do rawset(itemTable, id, def) end
	if installed then return end
	installed = true
	-- the Trade Ledger: CraftData treats ByProducts as tradeable materials with a guide value
	local craft = Skills.Parent:FindFirstChild("Craft")
	local data = craft and craft:FindFirstChild("CraftData")
	if data then
		local ok, CD = pcall(require, data)
		if ok and CD and CD.C and CD.C.ByProducts and CD.Items then
			for id, m in pairs(K.Materials) do
				CD.C.ByProducts[id] = CD.C.ByProducts[id] or { name = m.name, value = m.value, color = m.color, desc = m.desc, hunting = true }
				CD.Items[id] = CD.Items[id] or Items[id]
			end
		end
	end
	-- skill-gated implants in the Body menu (listed, not installable until upgrades exist)
	local body = Skills.Parent:FindFirstChild("BodyData")
	if body then
		local ok, B = pcall(require, body)
		if ok and B and B.Upgrades then
			for id, u in pairs(K.Gates.Implants) do
				if not B.Upgrades[id] then
					local copy = table.clone(u)
					copy.id = id
					copy.tint = hex(u.tint)
					local req = {}
					for skill, lvl in pairs(u.skill or {}) do table.insert(req, ("%s %d"):format(K.Skills.Names[skill] or skill, lvl)) end
					copy.desc = u.desc .. (#req > 0 and (" Requires " .. table.concat(req, ", ") .. ".") or "")
					B.Upgrades[id] = copy
				end
			end
		end
	end
end

return D
]==========])
put(folder, "ModuleScript", "CreatureModels", [==========[-- Elysium: Ringbearers — placeholder creature models (shared)
-- Put this ModuleScript in ReplicatedStorage.Skills, named "CreatureModels".
--
-- Builds blocky stand-in bodies from parts (no uploaded meshes): small
-- (hares), bird (grouse) and quad (deer, boar, wolf, bear). The server builds
-- them; legs, head and tail hang on Motor6Ds named Leg<FL|FR|BL|BR>, Neck and
-- Tail so clients can animate them (CreatureModels.animate). Replace a look
-- with a real model later by keeping those joint names.

local M = {}

local function hex(s) return Color3.fromHex(s) end

local function part(model, name, size, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	p.Parent = model
	return p
end

-- joins child to parent at the joint point (in parent space); child hangs from it
local function motor(name, parent, child, jointInParent, childOffset)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = parent
	m.Part1 = child
	m.C0 = jointInParent
	m.C1 = childOffset
	m.Parent = parent
	return m
end

local function weld(parent, child, offset)
	local w = Instance.new("Weld")
	w.Part0 = parent
	w.Part1 = child
	w.C0 = offset
	w.Parent = parent
	return w
end

-- returns the Model (not parented). def = SkillConfig.Creatures[id]
function M.build(id, def)
	local look = def.look or {}
	local s = look.size or 1
	local col = hex(look.color or "#7a6a58")
	local belly = hex(look.belly or look.color or "#9a8a78")
	local model = Instance.new("Model")
	model.Name = def.name or id

	local bodyLen, bodyH, bodyW, legLen
	if look.kind == "small" then
		bodyLen, bodyH, bodyW, legLen = 2.2, 1.3, 1.2, 0.6
	elseif look.kind == "bird" then
		bodyLen, bodyH, bodyW, legLen = 1.6, 1.2, 1.1, 0.7
	else
		bodyLen, bodyH, bodyW, legLen = 4.2, 1.9, 1.7, 2.3
		if look.stocky then bodyH, bodyW, legLen = 2.3, 2.1, 1.7 end
	end
	bodyLen, bodyH, bodyW, legLen = bodyLen * s, bodyH * s, bodyW * s, legLen * s

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(bodyW, bodyH, bodyLen)
	root.Transparency = 1
	root.CanCollide = true
	root.CanTouch = false
	root.TopSurface = Enum.SurfaceType.Smooth
	root.BottomSurface = Enum.SurfaceType.Smooth
	root.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.1)
	root.Parent = model
	model.PrimaryPart = root

	local body = part(model, "Body", Vector3.new(bodyW, bodyH, bodyLen), col)
	body.CanQuery = true
	weld(root, body, CFrame.new())
	local underside = part(model, "Belly", Vector3.new(bodyW * 0.86, bodyH * 0.35, bodyLen * 0.8), belly)
	weld(body, underside, CFrame.new(0, -bodyH * 0.38, 0))

	-- head on a neck joint at the front-top of the body (-Z is forward)
	local headSize
	if look.kind == "bird" then
		headSize = Vector3.new(0.6, 0.6, 0.7) * s
	elseif look.kind == "small" then
		headSize = Vector3.new(0.8, 0.8, 0.9) * s
	else
		headSize = Vector3.new(bodyW * 0.62, bodyH * 0.62, bodyLen * 0.3)
	end
	local head = part(model, "Head", headSize, col)
	local neckPt = CFrame.new(0, bodyH * 0.32, -bodyLen * 0.5)
	motor("Neck", body, head, neckPt, CFrame.new(0, -headSize.Y * 0.2, headSize.Z * 0.35))
	local snout = part(model, "Snout", Vector3.new(headSize.X * 0.55, headSize.Y * 0.5, headSize.Z * (look.kind == "bird" and 0.55 or 0.6)),
		look.kind == "bird" and hex("#c9a14a") or belly)
	weld(head, snout, CFrame.new(0, -headSize.Y * 0.15, -headSize.Z * 0.65))
	for _, x in ipairs({ -1, 1 }) do
		local eye = part(model, "Eye", Vector3.new(0.12, 0.12, 0.12) * math.max(s, 0.6), look.glow and hex(look.glow) or Color3.new(0.05, 0.04, 0.03), look.glow and Enum.Material.Neon or nil)
		weld(head, eye, CFrame.new(x * headSize.X * 0.45, headSize.Y * 0.15, -headSize.Z * 0.3))
	end

	-- ears, antlers, tusks
	if look.ears == "long" then
		for _, x in ipairs({ -1, 1 }) do
			local e = part(model, "Ear", Vector3.new(0.18, 0.9, 0.3) * s, col)
			weld(head, e, CFrame.new(x * headSize.X * 0.25, headSize.Y * 0.85, headSize.Z * 0.15) * CFrame.Angles(0.25, 0, x * 0.15))
		end
	elseif look.ears == "pointed" or look.ears == "round" then
		for _, x in ipairs({ -1, 1 }) do
			local sz = look.ears == "pointed" and Vector3.new(0.3, 0.5, 0.2) or Vector3.new(0.35, 0.3, 0.2)
			local e = part(model, "Ear", sz * s, col)
			weld(head, e, CFrame.new(x * headSize.X * 0.32, headSize.Y * 0.6, headSize.Z * 0.2))
		end
	end
	if look.antlers then
		for _, x in ipairs({ -1, 1 }) do
			local a = part(model, "Antler", Vector3.new(0.15, 1.4, 0.15) * s, hex("#cbb08a"))
			weld(head, a, CFrame.new(x * headSize.X * 0.3, headSize.Y * 1.0, headSize.Z * 0.1) * CFrame.Angles(-0.2, 0, x * 0.45))
			local b = part(model, "Antler", Vector3.new(0.12, 0.7, 0.12) * s, hex("#cbb08a"))
			weld(a, b, CFrame.new(0, 0.35 * s, -0.25 * s) * CFrame.Angles(-0.9, 0, 0))
		end
	end
	if look.tusks then
		for _, x in ipairs({ -1, 1 }) do
			local t = part(model, "Tusk", Vector3.new(0.12, 0.45, 0.12) * s, hex("#efe4cc"))
			weld(snout, t, CFrame.new(x * headSize.X * 0.3, 0.15 * s, -headSize.Z * 0.2) * CFrame.Angles(-0.4, 0, x * 0.3))
		end
	end

	-- legs (quads and hares) or two legs (birds)
	local legW = (look.kind == "quad") and math.max(0.35, bodyW * 0.24) or 0.22 * s
	local legSpots = look.kind == "bird"
		and { { "LegBL", -0.25, 0.1 }, { "LegBR", 0.25, 0.1 } }
		or { { "LegFL", -0.32, -0.38 }, { "LegFR", 0.32, -0.38 }, { "LegBL", -0.32, 0.38 }, { "LegBR", 0.32, 0.38 } }
	for _, spot in ipairs(legSpots) do
		local leg = part(model, spot[1], Vector3.new(legW, legLen, legW), look.kind == "bird" and hex("#c9a14a") or col)
		local hip = CFrame.new(spot[2] * bodyW, -bodyH * 0.35, spot[3] * bodyLen)
		motor(spot[1], body, leg, hip, CFrame.new(0, legLen * 0.5, 0))
	end

	-- tail
	local tailSize = look.tail == "bushy" and Vector3.new(0.45, 0.45, 1.6) * s
		or (look.kind == "bird" and Vector3.new(0.7, 0.15, 0.8) * s or Vector3.new(0.25, 0.25, 0.5) * s)
	local tail = part(model, "Tail", tailSize, look.kind == "small" and hex("#efe6d6") or col)
	motor("Tail", body, tail, CFrame.new(0, bodyH * 0.3, bodyLen * 0.5), CFrame.new(0, 0, -tailSize.Z * 0.45) * CFrame.Angles(look.kind == "bird" and -0.3 or 0.5, 0, 0))

	if look.glow then
		local light = Instance.new("PointLight")
		light.Color = hex(look.glow)
		light.Range = 14
		light.Brightness = 1.4
		light.Parent = body
	end

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = def.hp
	hum.Health = def.hp
	hum.WalkSpeed = def.speed
	hum.HipHeight = math.max(0.2, legLen - bodyH * 0.15) -- root bottom to the feet
	hum.DisplayName = def.name
	hum.HealthDisplayDistance = 40
	hum.NameDisplayDistance = 40
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.AutoJumpEnabled = true
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Swimming, true)
	hum.Parent = model

	model:SetAttribute("CreatureId", id)
	model:SetAttribute("Level", def.level)
	return model
end

-- Client: swings legs, bobs the neck and wags the tail from the root's speed.
-- state = { phase = number } per model, owned by the caller.
local LEG_PHASE = { LegFL = 0, LegBR = 0, LegFR = math.pi, LegBL = math.pi }
function M.animate(model, state, dt)
	local root = model.PrimaryPart
	local body = model:FindFirstChild("Body")
	if not (root and body) then return end
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local dead = model:GetAttribute("Corpse")
	state.phase = (state.phase or 0) + dt * (2 + speed * 0.55)
	local amp = dead and 0 or math.clamp(speed / 14, 0, 1) * 0.75
	for _, m in ipairs(body:GetChildren()) do
		if m:IsA("Motor6D") then
			local ph = LEG_PHASE[m.Name]
			if ph then
				m.Transform = CFrame.Angles(math.sin(state.phase + ph) * amp, 0, 0)
			elseif m.Name == "Neck" then
				m.Transform = CFrame.Angles(dead and 0.6 or math.sin(state.phase * 2) * 0.06 * (0.3 + amp), 0, 0)
			elseif m.Name == "Tail" then
				m.Transform = CFrame.Angles(0, math.sin(state.phase * 1.7) * (dead and 0 or 0.25), 0)
			end
		end
	end
end

return M
]==========])
put(SSS, "ModuleScript", "SkillService", [==========[-- Elysium: Ringbearers — combat and gathering skills: XP, bonuses, gates, damage attribution (server)
-- Put this ModuleScript in ServerScriptService, named "SkillService".
--
-- GameServer owns the profile and calls in here ([ElysiumSkills] patches):
--   SKILLS.init(api)                 api = { current, sync, notify }
--   SKILLS.pack(c) / SKILLS.unpackInto(slot, raw)   the "skills" part of a character save
--   SKILLS.onPlay(player, c)         a character slot starts
--   SKILLS.carryMul(c)               carry limit multiplier (Strength)
-- The save is GameServer's session-locked profile, so skill XP is written with
-- the rest of the character (and the craft data) in one UpdateAsync.
--
-- CombatServer calls the damage hooks ([ElysiumSkills] patch) with its fighter
-- tables (f.char, f.player, f.weapon, f.creature, f.hum ...):
--   SKILLS.scaleAttack(f, atk) -> atk     DEX attack speed
--   SKILLS.outgoing(attacker, target, amount, atk) -> amount   STR / DEX / MAG damage
--   SKILLS.absorb(target, amount, attacker) -> amount          Aegis shields
--   SKILLS.damaged(target, attacker, before, after, requested, atk)   XP and kill credit
--   SKILLS.poiseMul(char)                 poise damage and knockback taken
-- Per character (c.skills): xp = { Strength =, Dexterity =, Magic =, Hunting = }
--
-- Phase 1 rules (the damage ledger):
--   * XP comes only from HP that was actually removed (before - after).
--     Overkill, damage a shield took, damage to invulnerable or dead targets: 0.
--   * Per target, XP-eligible damage is capped at its max HP for its whole life,
--     so healing a creature (or a dummy getting back up) never makes more XP.
--   * Only creatures and hostile NPCs give full XP. Players give 0. Dummies give
--     CombatXP.Dummy.Mult while the skill is below Dummy.UntilLevel.
--   * Targets far below the skill's level give less (CombatXP.LevelPenalty).
--   * Hybrid attacks split the XP by their tag.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local K = D.K
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local S = { D = D, K = K }
local api = {}

---------------------------------------------------------------------------
-- Profile glue
---------------------------------------------------------------------------
local function defaults(raw)
	raw = type(raw) == "table" and raw or {}
	local xp = type(raw.xp) == "table" and raw.xp or {}
	local out = { xp = {} }
	for _, skill in ipairs(K.Skills.Order) do
		local v = tonumber(xp[skill]) or 0
		out.xp[skill] = (v == v and v >= 0) and v or 0 -- drop NaN / negatives
	end
	return out
end

function S.init(a) api = a end
function S.pack(c)
	local k = c.skills or defaults(nil)
	return { xp = k.xp }
end
function S.unpackInto(slot, raw)
	slot.skills = defaults(raw and raw.skills)
end

function S.current(player)
	return api.current and api.current(player) or nil
end
function S.data(player)
	local c = S.current(player)
	if not c then return nil end
	c.skills = c.skills or defaults(nil)
	return c.skills, c
end
function S.notify(player, text)
	if api.notify then api.notify(player, text) end
end

local event -- RemoteEvent (SkillServer sets it)
function S.setEvent(ev) event = ev end
function S.fire(player, ...)
	if event and player and player.Parent then event:FireClient(player, ...) end
end

---------------------------------------------------------------------------
-- Levels, XP, published attributes
---------------------------------------------------------------------------
function S.level(player, skill)
	local k = S.data(player)
	return k and D.levelForXp(skill, k.xp[skill] or 0) or 1
end

function S.levels(player)
	local out = {}
	local k = S.data(player)
	for _, skill in ipairs(K.Skills.Order) do
		out[skill] = k and D.levelForXp(skill, k.xp[skill] or 0) or 1
	end
	return out
end

-- the multipliers the combat code reads from the character (attributes replicate,
-- so the client shows the same numbers)
local function applyBonuses(player)
	local char = player.Character
	if not char then return end
	local L = S.levels(player)
	local function set(name, v)
		v = math.floor(v * 10000 + 0.5) / 10000
		if char:GetAttribute(name) ~= v then char:SetAttribute(name, v) end
	end
	set("SkillRunMul", 1 + D.bonus("Dexterity", "RunSpeed", L.Dexterity))
	set("SkillResolveMul", 1 + D.bonus("Dexterity", "Stamina", L.Dexterity))
	set("SkillPoiseMul", 1 / (1 + D.bonus("Strength", "Poise", L.Strength)))
	set("SkillSpellCost", 1 - D.bonus("Magic", "Cost", L.Magic))
	set("SkillSpellEffect", 1 + D.bonus("Magic", "Effect", L.Magic))
end
S.applyBonuses = applyBonuses

function S.publish(player)
	local k = S.data(player)
	if not k then return end
	for _, skill in ipairs(K.Skills.Order) do
		local xp = k.xp[skill] or 0
		player:SetAttribute(skill .. "XP", math.floor(xp))
		player:SetAttribute(skill .. "Level", D.levelForXp(skill, xp))
	end
	applyBonuses(player)
end

local pending = {} -- [player] = { [skill] = xp } for batched popups
local carryDirty = {}
function S.addXP(player, skill, amount, why)
	local k = S.data(player)
	if not (k and type(amount) == "number" and amount > 0 and amount == amount and k.xp[skill]) then return 0 end
	local before = D.levelForXp(skill, k.xp[skill])
	local cap = D.xpForLevel(skill, K.Skills.MaxLevel) + 200000000
	k.xp[skill] = math.min(k.xp[skill] + amount, cap)
	local after = D.levelForXp(skill, k.xp[skill])
	local p = pending[player] or {}
	pending[player] = p
	p[skill] = (p[skill] or 0) + amount
	player:SetAttribute(skill .. "XP", math.floor(k.xp[skill]))
	if after ~= before then
		player:SetAttribute(skill .. "Level", after)
		applyBonuses(player)
		S.notify(player, ("%s level %d."):format(K.Skills.Names[skill] or skill, after))
		S.fire(player, "LevelUp", skill, after)
		if skill == "Strength" and api.sync then carryDirty[player] = true end
	end
	return amount
end

-- set XP directly (admin / tests)
function S.setXP(player, skill, xp)
	local k = S.data(player)
	if not (k and k.xp[skill] and type(xp) == "number") then return false end
	k.xp[skill] = math.max(0, xp)
	S.publish(player)
	if api.sync then api.sync(player) end
	return true
end

task.spawn(function()
	while true do
		task.wait(K.CombatXP.PopupEvery)
		for player, p in pairs(pending) do
			pending[player] = nil
			if player.Parent then
				for skill, amount in pairs(p) do S.fire(player, "XP", skill, amount) end
			end
		end
		for player in pairs(carryDirty) do
			carryDirty[player] = nil
			if player.Parent and api.sync then pcall(api.sync, player) end
		end
	end
end)

function S.onPlay(player, c)
	c.skills = c.skills or defaults(nil)
	S.publish(player)
end

-- the Strength carry bonus (GameServer's carry limit x this)
function S.carryMul(c)
	local k = c and c.skills
	if not k then return 1 end
	return 1 + D.bonus("Strength", "Carry", D.levelForXp("Strength", k.xp.Strength or 0))
end

---------------------------------------------------------------------------
-- Gates
---------------------------------------------------------------------------
function S.canWear(player, id, def)
	local gate = D.gateFor(id, def or DEF[id])
	if not gate then return true end
	return D.meetsGate(gate, S.levels(player))
end
function S.canInstallImplant(player, upgradeId)
	local u = K.Gates.Implants[upgradeId]
	if not (u and u.skill) then return true end
	return D.meetsGate(u.skill, S.levels(player))
end

---------------------------------------------------------------------------
-- Combat hooks
---------------------------------------------------------------------------
-- the item def in the active hotbar slot (forged weapons carry their metal)
function S.heldDef(player)
	local c = S.current(player)
	local inv = c and c.inv
	local s = inv and inv.active and inv.active > 0 and inv.bar[inv.active]
	return s and DEF[s.id] or nil, s and s.id
end

-- scaling tag of an attack: atk.Tag (spells), or the fighter's weapon
function S.tagOf(f, atk)
	if atk and atk.Tag then return atk.Tag end
	if not f or f.creature then return nil end
	local def = f.player and S.heldDef(f.player) or nil
	return D.weaponTag(f.weapon, def)
end

local function isPlayerFighter(f) return f and f.player ~= nil end

-- what kind of target f is for XP: creature | hostile | dummy | player | neutral
function S.classify(f)
	if not f then return "neutral" end
	if f.player then return "player" end
	if f.creature then return "creature" end
	local char = f.char
	local mode = char and char:GetAttribute("NpcMode")
	if char and (char:GetAttribute("Hostile") == true or mode == "bandit") then return "hostile" end
	if f.provoked or mode == "training" or mode == "passive" or mode == "wanderer"
		or (char and char.Name == "Training Dummy") then
		return "dummy"
	end
	return "neutral"
end
local function hostileSource(f)
	local k = S.classify(f)
	return k == "creature" or k == "hostile"
end
S.hostileSource = hostileSource

function S.scaleAttack(f, atk)
	if not (f and f.player and atk) then return atk end
	local shares = D.shares(S.tagOf(f, atk))
	local dex = shares and shares.Dexterity
	if not dex then return atk end
	local mul = 1 + dex * D.bonus("Dexterity", "AttackSpeed", S.level(f.player, "Dexterity"))
	if mul <= 1.0001 then return atk end
	local out = table.clone(atk)
	out.Windup = atk.Windup / mul
	out.Recovery = atk.Recovery / mul
	return out
end

function S.outgoing(attacker, target, amount, atk)
	if not (attacker and attacker.player and type(amount) == "number") then return amount end
	local shares = D.shares(S.tagOf(attacker, atk))
	if not shares then return amount end
	local pvp = target and target.player ~= nil
	return amount * D.damageMul(shares, S.levels(attacker.player), pvp)
end

function S.poiseMul(char)
	return char and char:GetAttribute("SkillPoiseMul") or 1
end

---------------------------------------------------------------------------
-- Shields (Aegis) and wound pools (heal XP)
---------------------------------------------------------------------------
local shields = setmetatable({}, { __mode = "k" }) -- [char] = { hp, untilT, caster }
local wounds = setmetatable({}, { __mode = "k" }) -- [char] = hostile damage not yet healed for XP

function S.setShield(char, hp, duration, caster)
	shields[char] = { hp = hp, untilT = os.clock() + duration, caster = caster }
	char:SetAttribute("Shield", math.floor(hp))
	task.delay(duration, function()
		local s = shields[char]
		if s and os.clock() >= s.untilT - 0.01 then
			shields[char] = nil
			if char.Parent then char:SetAttribute("Shield", nil) end
		end
	end)
end

function S.absorb(target, amount, attacker)
	local char = target and target.char
	local s = char and shields[char]
	if not s or os.clock() > s.untilT or amount <= 0 then return amount, 0 end
	local took = math.min(s.hp, amount)
	s.hp -= took
	if s.hp <= 0.001 then
		shields[char] = nil
		char:SetAttribute("Shield", nil)
	else
		char:SetAttribute("Shield", math.floor(s.hp))
	end
	-- the caster learns from shield points that stopped hostile damage
	if took > 0 and s.caster and s.caster.Parent and hostileSource(attacker) then
		S.addXP(s.caster, "Magic", took * K.SpellXP.ShieldXPPerPoint, "shield")
	end
	return amount - took, took
end

-- heal a character; XP for the healer from hostile wounds only. Returns healed, xp
function S.heal(healer, char, amount)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (hum and hum.Health > 0 and amount > 0) then return 0, 0 end
	if char:GetAttribute("CombatState") == "downed" then return 0, 0 end
	local before = hum.Health
	hum.Health = math.min(hum.MaxHealth, before + amount)
	local healed = hum.Health - before
	local pool = wounds[char] or 0
	local eligible = math.min(healed, pool)
	wounds[char] = pool - eligible
	local xp = 0
	if eligible > 0 and healer then
		xp = S.addXP(healer, "Magic", eligible * K.SpellXP.HealXPPerPoint, "heal")
	end
	return healed, xp
end
function S.wounds(char) return wounds[char] or 0 end

---------------------------------------------------------------------------
-- The damage ledger
---------------------------------------------------------------------------
local ledgers = setmetatable({}, { __mode = "k" }) -- [target char] = ledger
-- ledger = { maxHp, credited (XP-eligible total), dealt = { [player] = effective }, last = {fire, overkill, player} }
local function ledgerOf(f)
	local l = ledgers[f.char]
	if not l then
		l = { maxHp = f.hum.MaxHealth, credited = 0, dealt = {}, last = nil }
		ledgers[f.char] = l
	end
	return l
end
function S.ledger(char) return ledgers[char] end

local function targetInfo(f)
	local kind = S.classify(f)
	if kind == "creature" then
		local c = K.Creatures[f.creature]
		return kind, c and c.xpMult or 1, c and c.level or 1
	elseif kind == "hostile" then
		return kind, K.CombatXP.HostileNpcMult, (f.char:GetAttribute("Level") or K.CombatXP.HostileNpcLevel)
	elseif kind == "dummy" then
		return kind, K.CombatXP.Dummy.Mult, K.CombatXP.Dummy.Level
	end
	return kind, 0, 1
end
S.targetInfo = targetInfo

local creatureListeners = {}
function S.onCreatureDamaged(fn) table.insert(creatureListeners, fn) end

function S.damaged(target, attacker, before, after, requested, atk)
	if not (target and target.hum) then return end
	local eff = math.max(0, (before or 0) - math.max(after or 0, 0))
	if before <= 0 then eff = 0 end -- already dead
	-- players hurt by hostile NPCs and creatures build a wound pool (heal XP)
	if target.player and eff > 0 and hostileSource(attacker) then
		wounds[target.char] = (wounds[target.char] or 0) + eff
	end
	if not (attacker and attacker.player) then return end
	local l = ledgerOf(target)
	l.dealt[attacker.player] = (l.dealt[attacker.player] or 0) + eff
	l.last = { player = attacker.player, fire = atk and atk.Fire == true, overkill = math.max(0, (requested or 0) - (before or 0)), killed = (after or 1) <= 0 }
	if target.creature then
		for _, fn in ipairs(creatureListeners) do task.spawn(fn, target, attacker, eff, l) end
	end
	-- XP
	local kind, mult, tLevel = targetInfo(target)
	if mult <= 0 or eff <= 0 then return end
	local eligible = math.min(eff, math.max(0, l.maxHp - l.credited))
	if eligible <= 0 then return end
	l.credited += eligible
	local shares = D.shares(S.tagOf(attacker, atk))
	if not shares then return end
	local player = attacker.player
	for skill, share in pairs(shares) do
		local lvl = S.level(player, skill)
		local m = mult
		if kind == "dummy" and lvl >= K.CombatXP.Dummy.UntilLevel then m = 0 end
		local xp = eligible * share * K.CombatXP.XPPerDamage * m * D.levelPenalty(lvl, tLevel)
		if xp > 0 then S.addXP(player, skill, xp, "combat") end
	end
end

Players.PlayerRemoving:Connect(function(p)
	pending[p] = nil
	carryDirty[p] = nil
end)

return S
]==========])
put(SSS, "ModuleScript", "HuntingService", [==========[-- Elysium: Ringbearers — Hunting: creatures, kill credit, corpses and skinning (server)
-- Put this ModuleScript in ServerScriptService, named "HuntingService".
--
-- Creatures spawn in zones around map markers (SkillConfig.Zones) while a
-- player is near, by day, by night or only on a full moon (WorldTime). They
-- are CombatServer fighters (registered through ServerStorage.CombatNPC), so
-- every weapon and spell hits them and the damage ledger in SkillService
-- records who did what.
--
-- Kill: everyone who dealt >= KillShare of the creature's max HP gets the
-- creature's Hunting XP and their own skin of the corpse.
-- Corpse: lasts CorpseSeconds. Owners skin it alone for OwnerSeconds, then
-- PublicSkins more skins are open to anyone who has not skinned it.
-- Skinning: needs a skinning knife (Smithing) and the creature's hunting
-- level; 2-4 s, interrupted by moving, being hit or attacking. Gives Hunting
-- XP (kill XP x SkinXPShare) and a loot roll from SkillConfig.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Lighting = game:GetService("Lighting")

local Skills = ReplicatedStorage:WaitForChild("Skills")
local MODELS = require(Skills:WaitForChild("CreatureModels"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local DEF = ITEMS.Items

local H = {}
local S -- SkillService
local D, K, HK
local rng = Random.new()

local folder -- workspace.Creatures
local creatures = {} -- [model] = { id, def, zone, home, f-state, target, ... }
local corpses = {} -- [model] = corpse state
local zones = {} -- resolved zones
local sessions = {} -- [player] = skinning session

---------------------------------------------------------------------------
-- World queries
---------------------------------------------------------------------------
local map = workspace:FindFirstChild("ElysiumMap")
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
do
	local list = {}
	if map then
		for _, n in ipairs({ "Ground", "Terrain", "Roads", "Landmarks", "Fields" }) do
			local f = map:FindFirstChild(n)
			if f then table.insert(list, f) end
		end
	end
	table.insert(list, workspace.Terrain)
	local base = workspace:FindFirstChild("Baseplate")
	if base then table.insert(list, base) end
	ground.FilterDescendantsInstances = list
end

local function anchorPos(name)
	local loc = map and map:FindFirstChild("Locations")
	local m = loc and loc:FindFirstChild(name)
	if not m then return nil end
	return m:IsA("BasePart") and m.Position or m:GetPivot().Position
end

local function dropTo(x, z)
	local hit = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -6000, 0), ground)
	if not hit then return nil end
	if hit.Material == Enum.Material.Water then return nil end
	local water = map and map:FindFirstChild("Water")
	if water and hit.Instance:IsDescendantOf(water) then return nil end
	if hit.Normal.Y < 0.75 then return nil end -- too steep
	return hit.Position
end

local function worldState()
	local wt = ReplicatedStorage:FindFirstChild("WorldTime")
	if wt then
		local ok, WT = pcall(require, wt)
		if ok and WT and WT.state then
			local ok2, st = pcall(WT.state)
			if ok2 and st then return st.isDay, st.fullMoon and not st.isDay end
		end
	end
	local t = Lighting.ClockTime
	return t >= 6 and t < 18, false
end

local function activeNow(rule, isDay, fullMoonNight)
	if rule == "day" then return isDay end
	if rule == "night" then return not isDay end
	if rule == "fullmoon" then return fullMoonNight end
	return true
end

local function playerRoots()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 then table.insert(out, { player = p, root = root, char = char }) end
	end
	return out
end

---------------------------------------------------------------------------
-- Combat link
---------------------------------------------------------------------------
local npcHook
local function combat(...)
	npcHook = npcHook or ServerStorage:FindFirstChild("CombatNPC")
	if not npcHook then return nil end
	local ok, res = pcall(npcHook.Invoke, npcHook, ...)
	if not ok then warn("HuntingService: CombatNPC " .. tostring((...)) .. " failed: " .. tostring(res)) return nil end
	return res
end

local function creatureWeapon(def)
	local a = def.attack
	if not a then
		-- passive animals still need a weapon table; they never swing it
		a = { Damage = 0, Windup = 1, Recovery = 1, Range = 0, Cone = 1, Poise = 0, Knockback = 0, Lift = 0, Stun = 0 }
	end
	return {
		Chain = 3, Creature = true,
		Light = { Windup = a.Windup, Recovery = a.Recovery, Damage = a.Damage, Poise = a.Poise, Range = a.Range, Cone = a.Cone, Cost = 0,
			HyperArmor = (def.level or 1) >= 30, Anim = {} },
		Finisher = { Windup = a.Windup * 1.2, Recovery = a.Recovery * 1.3, Knockback = a.Knockback or 20, Lift = a.Lift or 6, Stun = a.Stun or 0.4, Poise = (a.Poise or 10) * 1.4 },
	}
end

---------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------
local function pickCreature(zone, isDay, fullMoon)
	local total, list = 0, {}
	for id, w in pairs(zone.weights) do
		local def = K.Creatures[id]
		if def and activeNow(def.active, isDay, fullMoon) then
			total += w
			table.insert(list, { id, w })
		end
	end
	if total <= 0 then return nil end
	local r = rng:NextNumber() * total
	for _, e in ipairs(list) do
		r -= e[2]
		if r <= 0 then return e[1] end
	end
	return list[#list][1]
end

function H.spawn(id, position, zone)
	local def = K.Creatures[id]
	if not def then return nil end
	local model = MODELS.build(id, def)
	model:PivotTo(CFrame.new(position + Vector3.new(0, 4, 0)) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0))
	model.Parent = folder
	pcall(function() model.PrimaryPart:SetNetworkOwner(nil) end)
	local ok = combat("register", model, { creature = id, weapon = creatureWeapon(def), walkSpeed = def.speed })
	if not ok then
		warn("HuntingService: CombatNPC is missing; " .. id .. " spawned without combat")
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local st = { id = id, def = def, zone = zone, home = position, model = model, hum = hum, root = model.PrimaryPart,
		nextWander = 0, fleeUntil = 0, target = nil, lastHurtBy = nil, born = os.clock() }
	creatures[model] = st
	if zone then zone.alive += 1 end
	hum.Died:Connect(function() H.onDeath(st) end)
	model.AncestryChanged:Connect(function(_, parent)
		if not parent then
			if creatures[model] then
				creatures[model] = nil
				if zone then zone.alive -= 1 end
			end
		end
	end)
	return model
end

local function despawn(st)
	if creatures[st.model] then
		creatures[st.model] = nil
		if st.zone then st.zone.alive -= 1 end
	end
	st.model:Destroy()
end

local function tickZones()
	local isDay, fullMoon = worldState()
	local roots = playerRoots()
	local t = os.clock()
	for _, z in ipairs(zones) do
		local near = false
		for _, r in ipairs(roots) do
			local d = r.root.Position - z.center
			if Vector2.new(d.X, d.Z).Magnitude < z.ring[2] + HK.ActiveRadius then near = true break end
		end
		if near then
			z.lastNear = t
			if z.alive < z.cap and t >= z.nextSpawn then
				local id = pickCreature(z, isDay, fullMoon)
				if id then
					for _ = 1, 8 do
						local a = rng:NextNumber() * math.pi * 2
						local rad = z.ring[1] + rng:NextNumber() * (z.ring[2] - z.ring[1])
						local pos = dropTo(z.center.X + math.cos(a) * rad, z.center.Z + math.sin(a) * rad)
						if pos then
							H.spawn(id, pos, z)
							break
						end
					end
				end
				z.nextSpawn = t + rng:NextNumber(HK.RespawnSeconds[1], HK.RespawnSeconds[2]) / math.max(1, z.cap - z.alive)
			end
		elseif z.lastNear and t - z.lastNear > HK.DespawnIdle then
			z.lastNear = nil
			for _, st in pairs(creatures) do
				if st.zone == z then despawn(st) end
			end
		end
	end
	-- creatures out of their hours slip away when nobody is close
	for _, st in pairs(creatures) do
		if st.zone and not activeNow(st.def.active, isDay, fullMoon) and st.hum.Health > 0 then
			local close = false
			for _, r in ipairs(roots) do
				if (r.root.Position - st.root.Position).Magnitude < 120 then close = true break end
			end
			if not close then despawn(st) end
		end
	end
end

---------------------------------------------------------------------------
-- Behaviour
---------------------------------------------------------------------------
local function nearestPlayer(pos, radius)
	local best, bd
	for _, r in ipairs(playerRoots()) do
		local d = (r.root.Position - pos).Magnitude
		if d < radius and (not bd or d < bd) then best, bd = r, d end
	end
	return best, bd
end

local function stepCreature(st, t)
	local hum, root, def = st.hum, st.root, st.def
	if not (hum and root and root.Parent) or hum.Health <= 0 then return end
	local cstate = st.model:GetAttribute("CombatState")
	if cstate == "stunned" or cstate == "downed" or cstate == "windup" or cstate == "recovery" then return end
	local pos = root.Position
	local fromHome = (pos - st.home) * Vector3.new(1, 0, 1)

	if def.behaviour == "flee" then
		local near, d = nearestPlayer(pos, 20)
		if near or t < st.fleeUntil then
			local from = (near and near.root.Position) or st.fleeFrom or pos
			if near then st.fleeFrom = near.root.Position end
			if near and d < 20 then st.fleeUntil = math.max(st.fleeUntil, t + 3) end
			local away = (pos - from) * Vector3.new(1, 0, 1)
			if away.Magnitude < 0.1 then away = Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) end
			hum.WalkSpeed = def.speed
			hum:MoveTo(pos + away.Unit * 24)
			return
		end
	else
		-- defend: only the last attacker; hostile: anyone in aggro range
		local target = st.target
		if target and not (target.root.Parent and target.char.Parent) then target = nil end
		if def.behaviour == "hostile" and not target then
			local near = nearestPlayer(pos, def.aggro or 40)
			if near then target = near end
		end
		if target then
			local dist = (target.root.Position - pos).Magnitude
			if dist > HK.Aggro.Leash or fromHome.Magnitude > HK.Aggro.Leash * 1.6 then
				st.target = nil
				hum:MoveTo(st.home)
				return
			end
			st.target = target
			hum.WalkSpeed = def.speed
			local reach = math.max(3, (def.attack and def.attack.Range or 4) - 1)
			if dist > reach then
				hum:MoveTo(target.root.Position)
			else
				hum:MoveTo(pos)
				local look = Vector3.new(target.root.Position.X, pos.Y, target.root.Position.Z)
				if (look - pos).Magnitude > 0.1 then root.CFrame = CFrame.lookAt(pos, look) end
				if def.attack and cstate == "idle" and t >= (st.nextAttack or 0) then
					st.nextAttack = t + (def.attack.Windup + def.attack.Recovery) + rng:NextNumber(0.3, 0.9)
					task.spawn(combat, "attack", st.model, "Light")
				end
			end
			return
		end
	end
	-- wander near home
	if t >= st.nextWander then
		st.nextWander = t + rng:NextNumber(5, 11)
		hum.WalkSpeed = def.speed * 0.35
		local a = rng:NextNumber() * math.pi * 2
		local goal = st.home + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(6, 28)
		hum:MoveTo(goal)
	end
end

-- a creature hurt by a player: prey bolts, defenders turn on the attacker
local function onHurt(target, attacker)
	local st = creatures[target.char]
	if not st then return end
	local r = attacker.char and attacker.char:FindFirstChild("HumanoidRootPart")
	if st.def.behaviour == "flee" then
		st.fleeUntil = os.clock() + 5
		st.fleeFrom = r and r.Position
	elseif r then
		st.target = { player = attacker.player, root = r, char = attacker.char }
	end
end

---------------------------------------------------------------------------
-- Death, corpses, kill credit
---------------------------------------------------------------------------
local function ownersOf(model, def)
	local l = S.ledger(model)
	local owners = {}
	if not l then return owners, l end
	for player, dealt in pairs(l.dealt) do
		if player.Parent and dealt >= HK.KillShare * l.maxHp - 1e-6 then owners[player] = true end
	end
	return owners, l
end
H.ownersOf = ownersOf

function H.onDeath(st)
	local model, def = st.model, st.def
	if corpses[model] then return end
	local owners, l = ownersOf(model, def)
	local scorched = false
	if HK.Scorch.Enabled and l and l.last and l.last.fire and l.last.killed and l.last.overkill >= HK.Scorch.OverkillShare * l.maxHp then
		scorched = true
	end
	for player in pairs(owners) do
		S.addXP(player, "Hunting", def.xp, "kill")
		S.fire(player, "Kill", def.name, def.xp)
	end
	-- the corpse: still, on its side, with a skinning prompt
	creatures[model] = nil
	if st.zone then st.zone.alive -= 1 end
	local root = model.PrimaryPart
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
		end
	end
	if root then
		local hit = workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -30, 0), ground)
		local y = hit and hit.Position.Y or root.Position.Y
		local cf = CFrame.new(root.Position.X, y + root.Size.X * 0.5, root.Position.Z) * (root.CFrame - root.Position) * CFrame.Angles(0, 0, math.pi / 2)
		model:PivotTo(cf)
	end
	model:SetAttribute("Corpse", true)
	model:SetAttribute("Scorched", scorched or nil)
	local c = { model = model, def = def, id = st.id, owners = owners, skinned = {}, publicLeft = HK.PublicSkins, t0 = os.clock(), scorched = scorched }
	if next(owners) == nil then c.t0 = os.clock() - HK.OwnerSeconds end -- nobody earned it: open at once
	corpses[model] = c
	local list = {}
	for p in pairs(owners) do table.insert(list, p.Name) end
	model:SetAttribute("Owners", table.concat(list, ","))
	model:SetAttribute("OpenAt", workspace:GetServerTimeNow() + math.max(0, HK.OwnerSeconds - (os.clock() - c.t0)))
	if root then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "SkinPrompt"
		prompt.ActionText = "Skin"
		prompt.ObjectText = def.name .. (scorched and " (scorched)" or "")
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = HK.SkinRange
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.Parent = root
		prompt.Triggered:Connect(function(player) H.startSkin(player, model) end)
	end
	task.delay(HK.CorpseSeconds, function()
		corpses[model] = nil
		if model.Parent then model:Destroy() end
	end)
end

---------------------------------------------------------------------------
-- Skinning
---------------------------------------------------------------------------
local function bestKnife(player)
	local c = S.current(player)
	if not (c and c.inv) then return nil end
	local best
	for _, list in ipairs({ c.inv.bar, c.inv.bag }) do
		for _, s in ipairs(list) do
			local def = s and DEF[s.id]
			local k = def and D.knifeOf(def)
			if k and (not best or k.tier > best.tier) then best = k end
		end
	end
	return best
end
H.bestKnife = bestKnife

-- the loot of one skin: { [itemId] = n }
function H.roll(creatureId, huntLevel, knife, scorched, r)
	r = r or rng
	local def = K.Creatures[creatureId]
	local out = {}
	local function add(id, n)
		if n > 0 then out[id] = (out[id] or 0) + n end
	end
	local extraPool, extraW = {}, 0
	for _, e in ipairs(def.loot or {}) do
		local id, lo, hi, chance = e[1], e[2], e[3], e[4]
		if r:NextNumber() < chance then add(id, r:NextInteger(math.max(lo, 1), math.max(hi, 1))) end
		if not (def.hide and def.hide[id]) then
			table.insert(extraPool, { id, chance })
			extraW += chance
		end
	end
	-- extra parts from Hunting level and the knife
	local yb = D.bonus("Hunting", "Yield", huntLevel)
	local extra = (knife and knife.yield or 0) + math.floor(yb + r:NextNumber())
	for _ = 1, extra do
		if extraW <= 0 then break end
		local x = r:NextNumber() * extraW
		for _, e in ipairs(extraPool) do
			x -= e[2]
			if x <= 0 then add(e[1], 1) break end
		end
	end
	-- rare parts
	local rb = D.bonus("Hunting", "Rare", huntLevel)
	for _, e in ipairs(def.rare or {}) do
		if r:NextNumber() < e[2] * (1 + rb) * (knife and knife.rare or 1) then add(e[1], 1) end
	end
	-- a scorched hide
	if scorched and def.hide then
		for id in pairs(def.hide) do
			if out[id] then
				add("ScorchedHide", out[id])
				out[id] = nil
			end
		end
	end
	return out
end

local function fits(player, adds)
	local c = S.current(player)
	if not (c and c.inv) then return false end
	local free = 0
	for _, s in ipairs(c.inv.bag) do if not s then free += 1 end end
	for id, n in pairs(adds) do
		local def = DEF[id]
		if not def then return false end
		local room = 0
		for _, list in ipairs({ c.inv.bar, c.inv.bag }) do
			for _, s in ipairs(list) do
				if s and s.id == id then room += math.max(0, (def.stack or 1) - s.count) end
			end
		end
		free -= math.ceil(math.max(0, n - room) / (def.stack or 1))
	end
	return free >= 0
end

local function give(player, id, n)
	local hook = ServerStorage:FindFirstChild("GiveItem")
	if not hook then return n end
	local ok, left = pcall(hook.Invoke, hook, player, id, n)
	return ok and (left or 0) or n
end

local function endSession(player, why)
	local s = sessions[player]
	if not s then return end
	sessions[player] = nil
	local char = player.Character
	if char then char:SetAttribute("Skinning", nil) end
	if why then S.fire(player, "SkinEnd", why) end
end

-- ok, reason
function H.canSkin(player, model)
	local c = corpses[model]
	if not c then return false, "There is nothing left to skin." end
	if c.skinned[player] then return false, "You have already skinned this." end
	local open = os.clock() - c.t0 >= HK.OwnerSeconds
	if not c.owners[player] then
		if not open then
			return false, ("Another hunter's kill. Open to all in %d s."):format(math.ceil(HK.OwnerSeconds - (os.clock() - c.t0)))
		end
		if c.publicLeft <= 0 then return false, "Someone else has already taken what was left." end
	end
	local lvl = S.level(player, "Hunting")
	if lvl < c.def.huntLvl then return false, ("Needs Hunting level %d to skin a %s."):format(c.def.huntLvl, c.def.name:lower()) end
	local knife = bestKnife(player)
	if not knife then return false, "You need a skinning knife (forged at an anvil)." end
	return true, nil, knife, not c.owners[player]
end

function H.startSkin(player, model)
	if sessions[player] then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum and hum.Health > 0 and model.PrimaryPart) then return false end
	if (root.Position - model.PrimaryPart.Position).Magnitude > HK.SkinRange + 2 then return false end
	if char:GetAttribute("CombatState") and char:GetAttribute("CombatState") ~= "idle" then
		S.notify(player, "You can't skin in the middle of a fight.")
		return false
	end
	local ok, why, knife, public = H.canSkin(player, model)
	if not ok then
		S.notify(player, why)
		return false
	end
	local c = corpses[model]
	local lvl = S.level(player, "Hunting")
	local loot = H.roll(c.id, lvl, knife, c.scorched)
	if not fits(player, loot) then
		S.notify(player, "Your pack is too full to skin this.")
		return false
	end
	local dur = D.skinSeconds(knife.tier)
	local s = { model = model, start = root.Position, hp = hum.Health, t0 = os.clock(), dur = dur, loot = loot, public = public }
	sessions[player] = s
	char:SetAttribute("Skinning", workspace:GetServerTimeNow() + dur)
	S.fire(player, "SkinStart", dur, c.def.name)
	task.spawn(function()
		while sessions[player] == s do
			task.wait(0.1)
			if sessions[player] ~= s then return end
			local cc = corpses[model]
			local alive = char.Parent and hum.Health > 0
			if not (cc and model.Parent and alive) then return endSession(player, "cancel") end
			if (root.Position - s.start).Magnitude > HK.SkinMove then return endSession(player, "moved") end
			if hum.Health < s.hp - 0.01 then return endSession(player, "hit") end
			s.hp = math.max(s.hp, hum.Health)
			local cs = char:GetAttribute("CombatState")
			if cs and cs ~= "idle" then return endSession(player, "cancel") end
			if os.clock() - s.t0 >= s.dur then
				-- done: rights may have changed while skinning (another public skin)
				if cc.skinned[player] or (s.public and cc.publicLeft <= 0) then return endSession(player, "taken") end
				cc.skinned[player] = true
				if s.public then cc.publicLeft -= 1 end
				local got = {}
				for id, n in pairs(s.loot) do
					local left = give(player, id, n)
					if n - left > 0 then table.insert(got, { id = id, n = n - left }) end
				end
				S.addXP(player, "Hunting", cc.def.xp * HK.SkinXPShare, "skin")
				endSession(player, nil)
				S.fire(player, "SkinDone", got, cc.def.xp * HK.SkinXPShare)
				return
			end
		end
	end)
	return true
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------
function H.zones() return zones end
function H.creatures() return creatures end
function H.corpses() return corpses end

function H.init(service)
	S = service
	D, K = S.D, S.K
	HK = K.Hunting
	folder = workspace:FindFirstChild("Creatures") or Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = workspace
	local report = {}
	for _, z in ipairs(K.Zones) do
		local p = anchorPos(z.anchor)
		if p then
			table.insert(zones, { id = z.id, anchor = z.anchor, center = p, ring = z.ring, cap = z.cap, weights = z.weights,
				biome = z.biome, alive = 0, nextSpawn = 0 })
		else
			table.insert(report, "zone " .. z.id .. ": marker '" .. z.anchor .. "' not found, skipped")
		end
	end
	if #zones == 0 then
		-- no map markers (a bare test place): one mixed zone around the spawn
		local sp = workspace:FindFirstChild("HearthholmSpawn", true) or workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		local c = sp and sp.Position or Vector3.zero
		table.insert(zones, { id = "TestMeadow", anchor = "spawn", center = c, ring = { 60, 160 }, cap = 6,
			weights = { Hare = 3, Grouse = 2, Deer = 2, Boar = 1, Wolf = 1 }, biome = "test", alive = 0, nextSpawn = 0 })
		table.insert(report, "no zone markers found: made TestMeadow around the spawn")
	end
	S.onCreatureDamaged(function(target, attacker) onHurt(target, attacker) end)
	task.spawn(function()
		while true do
			local ok, err = pcall(tickZones)
			if not ok then warn("HuntingService: zone tick failed: " .. tostring(err)) end
			task.wait(HK.TickSeconds)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(HK.Aggro.Check)
			local t = os.clock()
			for _, st in pairs(creatures) do
				local ok, err = pcall(stepCreature, st, t)
				if not ok then warn("HuntingService: creature step failed: " .. tostring(err)) end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) sessions[p] = nil end)
	return report
end

return H
]==========])
put(SSS, "ModuleScript", "SpellService", [==========[-- Elysium: Ringbearers — placeholder spells, mana and Magic Attunement XP (server)
-- Put this ModuleScript in ServerScriptService, named "SpellService".
--
-- There is no spell system yet, so three placeholder spells stand in for one
-- (SkillConfig.Spells): Ember Bolt (damage, fire), Mend (heal) and Aegis
-- (shield). They exist so Magic Attunement can be levelled and tested:
--   * spell damage goes through CombatServer (ServerStorage.CombatNPC "damage"),
--     so it is scaled, shielded and recorded by the same damage ledger as weapons
--   * mana cost x SkillSpellCost, heals / shields / durations x SkillSpellEffect
--   * every successful cast gives CastShare x base cost as flat XP, at most once
--     per CastCooldown per spell
--   * heals give XP only for wounds hostile NPCs or creatures dealt (SkillService.heal)
--   * shields give XP only for hostile damage they absorb (SkillService.absorb)
-- The client sends only "cast <spellId> <aim direction>"; the server picks the target.
-- Spells with via = "Magic" (Mend) are not run here: MagicService runs them (cast time, effect, limbs)
-- and asks this module for the mana and the XP (magicCheck, magicLanded, allyAhead).

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local SP = {}
local S, K, D
local state = {} -- [player] = { cd = { [spell] = t }, xpAt = { [spell] = t }, lastCast = t }

local function now() return os.clock() end

local function combat(...)
	local hook = ServerStorage:FindFirstChild("CombatNPC")
	if not hook then return nil end
	local ok, res = pcall(hook.Invoke, hook, ...)
	if not ok then warn("SpellService: CombatNPC failed: " .. tostring(res)) return nil end
	return res
end

local function stOf(player)
	local s = state[player]
	if not s then
		s = { cd = {}, xpAt = {}, lastCast = -math.huge }
		state[player] = s
	end
	return s
end

function SP.initCharacter(player, char)
	char:SetAttribute("MaxMana", K.Mana.Max)
	char:SetAttribute("Mana", K.Mana.Max)
end

-- every Humanoid model a bolt could hit: characters, dummies, NPCs, creatures
local function candidates()
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(out, p.Character) end
	end
	for _, m in ipairs(workspace:GetChildren()) do
		if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") and not Players:GetPlayerFromCharacter(m) then table.insert(out, m) end
	end
	local cf = workspace:FindFirstChild("Creatures")
	if cf then
		for _, m in ipairs(cf:GetChildren()) do
			if m:IsA("Model") and not m:GetAttribute("Corpse") then table.insert(out, m) end
		end
	end
	return out
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

-- nearest live model in front within range and cone, with line of sight
local function pickTarget(char, dir, range, cone, wantPlayer)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local best, bd
	for _, m in ipairs(candidates()) do
		if m ~= char then
			local hum = m:FindFirstChildOfClass("Humanoid")
			local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
			local isPlayer = Players:GetPlayerFromCharacter(m) ~= nil
			if hum and r and hum.Health > 0 and (wantPlayer == nil or wantPlayer == isPlayer) then
				local off = r.Position - origin
				local d = off.Magnitude
				if d <= range and d > 0.1 and off.Unit:Dot(dir) >= cone then
					losParams.FilterDescendantsInstances = { char, m }
					local hit = workspace:Raycast(origin, off, losParams)
					if not hit or (hit.Instance and not hit.Instance.CanCollide) then
						if not bd or d < bd then best, bd = m, d end
					end
				end
			end
		end
	end
	return best
end

local function magicService()
	local module = game:GetService("ServerScriptService"):FindFirstChild("MagicService")
	local ok, result = pcall(function() return module and require(module) end)
	return ok and result or nil
end

-- MagicService: may this player start the spell? (mana; its own cooldown and rules are MagicService's)
function SP.magicCheck(player, spellId)
	local spell = K.Spells[spellId]
	if not (spell and spell.via == "Magic") then return true end
	local char = player.Character
	if not char then return false end
	local cost = spell.cost * (char:GetAttribute("SkillSpellCost") or 1)
	if (char:GetAttribute("Mana") or 0) < cost then return false, "Not enough mana." end
	return true
end

-- MagicService: the spell landed. Pays the mana, heals through the skill (bonus and XP), gives the cast XP.
function SP.magicLanded(player, spellId, target, heal)
	local spell = K.Spells[spellId]
	local char = player.Character
	if not (spell and char) then return 0 end
	local cost = spell.cost * (char:GetAttribute("SkillSpellCost") or 1)
	char:SetAttribute("Mana", math.max(0, (char:GetAttribute("Mana") or 0) - cost))
	local healed = 0
	if heal and heal > 0 and target then
		healed = S.heal(player, target, heal * (char:GetAttribute("SkillSpellEffect") or 1))
	end
	local st = stOf(player)
	local t = now()
	st.lastCast = t
	if t - (st.xpAt[spellId] or -math.huge) >= K.SpellXP.CastCooldown then
		st.xpAt[spellId] = t
		S.addXP(player, "Magic", spell.cost * K.SpellXP.CastShare, "cast")
	end
	return healed
end

-- MagicService: the ally player in front of the caster within the spell's range, or nil (the caster then).
function SP.allyAhead(player, spellId, dir)
	local spell = K.Spells[spellId]
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (spell and root) then return nil end
	return pickTarget(char, dir or root.CFrame.LookVector, spell.range or 28, 0.8, true)
end

-- returns ok, reason
function SP.cast(player, spellId, aim)
	local spell = K.Spells[spellId]
	if not spell then return false, "No such spell." end
	if spell.via == "Magic" then
		local magic = magicService()
		local char = player.Character
		if not (magic and char) then return false, "Not ready." end
		local dir = typeof(aim) == "Vector3" and aim.Magnitude > 0.5 and aim.Magnitude < 2 and aim == aim and aim.Unit or nil
		return magic.cast(char, spellId, SP.allyAhead(player, spellId, dir))
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root and hum.Health > 0) then return false end
	local cs = char:GetAttribute("CombatState")
	if cs and cs ~= "idle" then return false, "Busy." end
	if char:GetAttribute("Skinning") then return false end
	local st = stOf(player)
	local t = now()
	if t < (st.cd[spellId] or 0) then return false, "Not ready." end
	local cost = spell.cost * (char:GetAttribute("SkillSpellCost") or 1)
	local mana = char:GetAttribute("Mana") or 0
	if mana < cost then return false, "Not enough mana." end
	local effect = char:GetAttribute("SkillSpellEffect") or 1

	-- aim: the client's camera direction, flattened a little toward the character's facing
	local dir = root.CFrame.LookVector
	if typeof(aim) == "Vector3" and aim.Magnitude > 0.5 and aim.Magnitude < 2 and aim == aim then
		dir = aim.Unit
	end

	local result = { spell = spellId }
	if spell.kind == "damage" then
		local target = pickTarget(char, dir, spell.range, spell.cone, nil)
		result.from = root.Position + Vector3.new(0, 1.5, 0)
		if target then
			local r = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
			result.to = r and r.Position or (result.from + dir * spell.range)
			result.target = target
			local atk = { Tag = spell.tag, Fire = spell.fire == true, Poise = spell.poise or 0, Damage = spell.damage, Spell = spellId }
			result.dealt = combat("damage", char, target, spell.damage, atk) or 0
		else
			result.to = result.from + dir * spell.range
		end
	elseif spell.kind == "heal" then
		local target = pickTarget(char, dir, spell.range, 0.8, true) or char
		local healed, xp = S.heal(player, target, spell.heal * effect)
		result.target, result.healed, result.xp = target, healed, xp
	elseif spell.kind == "shield" then
		S.setShield(char, spell.shield * effect, spell.duration * effect, player)
		result.target = char
	end

	char:SetAttribute("Mana", math.max(0, mana - cost))
	st.cd[spellId] = t + spell.cooldown
	st.lastCast = t
	-- flat cast XP, rate limited per spell
	if t - (st.xpAt[spellId] or -math.huge) >= K.SpellXP.CastCooldown then
		st.xpAt[spellId] = t
		S.addXP(player, "Magic", spell.cost * K.SpellXP.CastShare, "cast")
	end
	return true, result
end

function SP.state(player) return stOf(player) end
-- tests: forget cooldowns and refill mana
function SP.reset(player)
	state[player] = nil
	local char = player.Character
	if char then char:SetAttribute("Mana", char:GetAttribute("MaxMana") or K.Mana.Max) end
end

function SP.init(service)
	S = service
	K, D = S.K, S.D
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then return end
		local step = acc
		acc = 0
		local t = now()
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			if char and char:GetAttribute("MaxMana") then
				local st = state[p]
				if not st or t - st.lastCast >= K.Mana.RegenDelay then
					local m, mx = char:GetAttribute("Mana") or 0, char:GetAttribute("MaxMana")
					if m < mx then char:SetAttribute("Mana", math.min(mx, m + K.Mana.Regen * step)) end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) state[p] = nil end)
end

return SP
]==========])
put(SSS, "ModuleScript", "SkillTests", [==========[-- Elysium: Ringbearers — skill rule and exploit tests, XP/hour model (server)
-- Put this ModuleScript in ServerScriptService, named "SkillTests".
-- Run in Play with a character slot playing:
--   ServerStorage.SkillDebug:Invoke("selftest")  -> report text (XP is restored afterwards)
--   ServerStorage.SkillDebug:Invoke("rates")     -> XP/hour table

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local T = {}

local function fakeModel(name, hp, attrs)
	local m = Instance.new("Model")
	m.Name = name
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.Position = Vector3.new(0, -400, 0)
	root.Parent = m
	m.PrimaryPart = root
	local hum = Instance.new("Humanoid")
	hum.MaxHealth = hp
	hum.Health = hp
	hum.Parent = m
	for k, v in pairs(attrs or {}) do m:SetAttribute(k, v) end
	m.Parent = workspace
	return m, hum
end

local function near(a, b, eps) return math.abs(a - b) <= (eps or 0.01) end

function T.run(S, HUNT, SPELL, player)
	local D, K = S.D, S.K
	local out, pass, fail = {}, 0, 0
	local function check(name, ok, detail)
		if ok then pass += 1 else fail += 1 end
		table.insert(out, (ok and "PASS " or "FAIL ") .. name .. (detail and ("  (" .. detail .. ")") or ""))
	end
	if not player then return "no player" end
	local k, c = S.data(player)
	if not k then return "no character slot playing: press Play on a slot first" end
	local saved = table.clone(k.xp)
	local made = {}
	local function xpOf(skill) return k.xp[skill] end
	local function setLevel(skill, l) k.xp[skill] = D.xpForLevel(skill, l) end
	local function hit(target, weapon, before, after, requested, atk)
		S.damaged(target, { player = player, weapon = weapon, char = player.Character }, before, after, requested or (before - after), atk)
	end
	local rate = K.CombatXP.XPPerDamage

	local ok, err = pcall(function()
		for _, s in ipairs(K.Skills.Order) do setLevel(s, 1) end

		-- 1. dummy farming
		local dm, dh = fakeModel("Training Dummy", 100, { NpcMode = "training" })
		table.insert(made, dm)
		local dummy = { char = dm, hum = dh, provoked = {} }
		local x0 = xpOf("Strength")
		hit(dummy, "Greataxe", 100, 60)
		local got = xpOf("Strength") - x0
		check("dummy below level 10 gives reduced XP", near(got, 40 * rate * K.CombatXP.Dummy.Mult), ("%.2f xp"):format(got))
		setLevel("Strength", 10)
		x0 = xpOf("Strength")
		hit(dummy, "Greataxe", 60, 20)
		check("dummy at level 10+ gives 0 XP", xpOf("Strength") == x0)
		setLevel("Strength", 1)

		-- 2. healing loop: a creature healed back to full gives nothing more
		local cm, ch = fakeModel("Deer", 100, {})
		table.insert(made, cm)
		local deer = { char = cm, hum = ch, creature = "Deer" }
		x0 = xpOf("Strength")
		hit(deer, "Greataxe", 100, 1)
		local first = xpOf("Strength") - x0
		ch.Health = 100 -- healed
		x0 = xpOf("Strength")
		hit(deer, "Greataxe", 100, 1)
		hit(deer, "Greataxe", 100, 1)
		local second = xpOf("Strength") - x0
		check("damage XP capped at max HP per creature (heal loop)", near(first, 99 * rate) and second <= 1 * rate + 0.01,
			("first %.1f, after heals %.2f"):format(first, second))

		-- 3. PvP boosting
		local pm, ph = fakeModel("OtherPlayer", 100, {})
		table.insert(made, pm)
		x0 = xpOf("Strength")
		hit({ char = pm, hum = ph, player = { Name = "Other", Parent = Players } }, "Greataxe", 100, 0)
		check("PvP damage gives 0 XP", xpOf("Strength") == x0)

		-- 4. overkill and dead targets
		local om, oh = fakeModel("Boar", 140, {})
		table.insert(made, om)
		local boar = { char = om, hum = oh, creature = "Boar" }
		x0 = xpOf("Strength")
		hit(boar, "Greataxe", 10, 0, 50)
		got = xpOf("Strength") - x0
		check("overkill: only HP actually removed counts", near(got, 10 * rate * K.Creatures.Boar.xpMult), ("%.2f xp from a 50 hit on 10 HP"):format(got))
		x0 = xpOf("Strength")
		hit(boar, "Greataxe", 0, 0, 30)
		check("damage to a dead target gives 0 XP", xpOf("Strength") == x0)

		-- 5. hybrid split
		local sm, sh = fakeModel("Deer", 100, {})
		table.insert(made, sm)
		local s0, d0 = xpOf("Strength"), xpOf("Dexterity")
		hit({ char = sm, hum = sh, creature = "Deer" }, "Sword", 100, 60)
		local gs, gd = xpOf("Strength") - s0, xpOf("Dexterity") - d0
		check("hybrid Sword splits XP 50/50", near(gs, 20 * rate) and near(gd, 20 * rate), ("STR %.2f DEX %.2f"):format(gs, gd))

		-- 6. level penalty
		setLevel("Strength", 40)
		local lm, lh = fakeModel("Deer", 100, {})
		table.insert(made, lm)
		x0 = xpOf("Strength")
		hit({ char = lm, hum = lh, creature = "Deer" }, "Greataxe", 100, 60)
		got = xpOf("Strength") - x0
		check("creature 35 levels below: -50% XP", near(got, 40 * rate * 0.5), ("%.2f xp"):format(got))
		setLevel("Strength", 1)

		-- 7. shields: PvP absorption gives no XP, hostile absorption does
		local char = player.Character
		if char then
			S.setShield(char, 30, 5, player)
			x0 = xpOf("Magic")
			S.absorb({ char = char }, 20, { player = { Name = "Other" }, char = pm })
			check("shield absorbing PvP damage gives 0 XP", xpOf("Magic") == x0)
			local wm, wh = fakeModel("Wolf", 120, {})
			table.insert(made, wm)
			x0 = xpOf("Magic")
			local left = S.absorb({ char = char }, 20, { creature = "Wolf", char = wm, hum = wh })
			got = xpOf("Magic") - x0
			check("shield absorbing creature damage gives XP for points absorbed", near(got, 10 * K.SpellXP.ShieldXPPerPoint) and near(left, 10),
				("%.2f xp, %.0f passed through"):format(got, left))
		end

		-- 8. healing loops: only hostile wounds count
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			local pmPlayer = { player = { Name = "Other" }, char = pm }
			hum.Health = hum.MaxHealth
			S.damaged({ char = char, hum = hum, player = player }, pmPlayer, hum.MaxHealth, hum.MaxHealth - 40, 40)
			hum.Health = hum.MaxHealth - 40
			x0 = xpOf("Magic")
			local healed = S.heal(player, char, 40)
			check("healing PvP wounds gives 0 XP", xpOf("Magic") == x0 and healed > 0, ("healed %.0f"):format(healed))
			local wm2, wh2 = fakeModel("Wolf", 120, {})
			table.insert(made, wm2)
			S.damaged({ char = char, hum = hum, player = player }, { creature = "Wolf", char = wm2, hum = wh2 }, hum.MaxHealth, hum.MaxHealth - 30, 30)
			hum.Health = hum.MaxHealth - 30
			x0 = xpOf("Magic")
			S.heal(player, char, 25)
			S.heal(player, char, 25) -- second heal: only 5 wound points left
			got = xpOf("Magic") - x0
			check("healing hostile wounds: XP for wound points only", near(got, 30 * K.SpellXP.HealXPPerPoint), ("%.2f xp for 30 wound points"):format(got))
			hum.Health = hum.MaxHealth
		end

		-- 9. cast spam: flat cast XP once per cooldown per spell
		if char and SPELL then
			SPELL.reset(player)
			x0 = xpOf("Magic")
			local casts = 0
			for _ = 1, 5 do
				SPELL.state(player).cd.EmberBolt = 0
				char:SetAttribute("Mana", 100)
				if SPELL.cast(player, "EmberBolt", Vector3.new(0, 1, 0)) then casts += 1 end
			end
			got = xpOf("Magic") - x0
			check("cast spam: 5 casts, flat XP once", casts == 5 and near(got, K.Spells.EmberBolt.cost * K.SpellXP.CastShare),
				("%d casts, %.2f xp"):format(casts, got))
			SPELL.reset(player)
		end

		-- 10. kill credit: 15 % threshold
		local km, kh = fakeModel("Wolf", 100, {})
		table.insert(made, km)
		local wolf = { char = km, hum = kh, creature = "Wolf" }
		local a = { player = { Name = "A", Parent = Players }, weapon = "Dagger" }
		local b = { player = { Name = "B", Parent = Players }, weapon = "Dagger" }
		S.damaged(wolf, a, 100, 90, 10) -- 10 %
		S.damaged(wolf, b, 90, 0, 90) -- 90 %
		local owners = HUNT.ownersOf(km)
		check("kill credit needs >= 15 % of max HP", owners[b.player] == true and owners[a.player] == nil)

		-- 11. skinning yield, knife tiers, rare parts, scorch
		local r = Random.new(7)
		local function avg(level, knife, n)
			local parts, rares = 0, 0
			for _ = 1, n do
				for id, cnt in pairs(HUNT.roll("Wolf", level, knife, false, r)) do
					parts += cnt
					if id == "AlphaWolfPelt" then rares += cnt end
				end
			end
			return parts / n, rares / n
		end
		local p1, r1 = avg(25, { tier = 1, yield = 0, rare = 1 }, 3000)
		local p2, r2 = avg(99, { tier = 7, yield = 2, rare = 2 }, 3000)
		check("hunting level + knife tier raise parts and rare chance", p2 > p1 + 1.5 and r2 > r1 * 2.5,
			("L25 copper %.2f parts %.3f rare; L99 adamantine %.2f parts %.3f rare"):format(p1, r1, p2, r2))
		local sc = HUNT.roll("Wolf", 50, { tier = 3, yield = 1, rare = 1.2 }, true, r)
		check("fire overkill scorches the hide", sc.WolfPelt == nil and (sc.ScorchedHide or 0) >= 1)

		-- 12. gates and carry
		setLevel("Strength", 1)
		local okW = S.canWear(player, "Cuirass_Steel@Common")
		setLevel("Strength", 20)
		local okW2 = S.canWear(player, "Cuirass_Steel@Common")
		check("steel cuirass needs Strength 20", okW == false and okW2 == true)
		setLevel("Strength", 99)
		check("Strength 99: carry limit x1.25", near(S.carryMul(c), 1.25))
		setLevel("Strength", 1)
		check("Hunting levels faster (curve x1.3)", D.levelForXp("Hunting", D.XPTable[30] / 1.3 + 1) == 30 and D.levelForXp("Strength", D.XPTable[30] / 1.3 + 1) < 30)

		-- 13. end to end: a hare killed through CombatServer, kill XP, corpse, knife check
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and ServerStorage:FindFirstChild("CombatNPC") then
			local hare = HUNT.spawn("Hare", root.Position + root.CFrame.LookVector * 6)
			if hare then
				table.insert(made, hare)
				task.wait(0.3)
				local h0 = xpOf("Hunting")
				ServerStorage.CombatNPC:Invoke("damage", char, hare, 50, { Tag = { STR = 100 } })
				task.wait(0.3)
				check("killing a hare through combat gives kill XP", near(xpOf("Hunting") - h0, K.Creatures.Hare.xp),
					("%.1f hunting xp"):format(xpOf("Hunting") - h0))
				check("the hare leaves a corpse with a skin prompt", hare:GetAttribute("Corpse") == true and hare:FindFirstChild("SkinPrompt", true) ~= nil)
				local hasKnife = HUNT.bestKnife(player) ~= nil
				local can, why = HUNT.canSkin(player, hare)
				check("skinning checks the knife", can == hasKnife, why)
			else
				check("spawn a hare", false)
			end
		end
	end)
	if not ok then check("tests ran without error", false, tostring(err)) end

	-- restore
	for skill, v in pairs(saved) do k.xp[skill] = v end
	S.publish(player)
	for _, m in ipairs(made) do if m.Parent then m:Destroy() end end
	table.insert(out, 1, ("%d passed, %d failed"):format(pass, fail))
	return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- XP/hour model (assumptions in SKILLS-REPORT.md)
---------------------------------------------------------------------------
T.Model = {
	MeleeDPS = 12, -- raw damage per second while swinging (starter weapons average)
	MeleeUptime = 0.4, -- share of the hour spent landing hits (finding, chasing, dodging, skinning)
	SpellUptime = 0.6, -- ranged: more of the time casting
	FightAbove = 5, -- a player fights creatures up to this many levels above their own
	Cycle = { Hare = 20, Grouse = 20, Deer = 35, Boar = 50, Wolf = 55, Bear = 90, MoonmarkedWolf = 150 }, -- s per find-kill-skin
}

function T.rates(S)
	local D, K = S.D, S.K
	local M = T.Model
	local lines = { "| Skill | Level | Target | XP/hour |", "|---|---|---|---|" }
	local function bestTarget(level, allowMoon)
		local best, bv
		for _, id in ipairs(K.CreatureOrder) do
			local c = K.Creatures[id]
			if (allowMoon or c.active ~= "fullmoon") and c.level <= level + M.FightAbove then
				local v = c.xpMult * D.levelPenalty(level, c.level)
				if not bv or v > bv then best, bv = id, v end
			end
		end
		return best, bv
	end
	for _, lvl in ipairs({ 1, 30, 60, 90 }) do
		for _, moon in ipairs({ false, true }) do
			local id, mult = bestTarget(lvl, moon)
			if not id or (moon and K.Creatures[id].active ~= "fullmoon") then break end
			local tag = moon and " (full moon)" or ""
			-- Strength (greataxe) / Dexterity (dagger, with attack speed)
			local strDmg = M.MeleeDPS * M.MeleeUptime * 3600 * (1 + D.bonus("Strength", "Damage", lvl))
			local dexDmg = M.MeleeDPS * M.MeleeUptime * 3600 * (1 + D.bonus("Dexterity", "Damage", lvl)) * (1 + D.bonus("Dexterity", "AttackSpeed", lvl))
			table.insert(lines, ("| Strength | %d | %s%s | %s |"):format(lvl, id, tag, math.floor(strDmg * K.CombatXP.XPPerDamage * mult)))
			table.insert(lines, ("| Dexterity | %d | %s%s | %s |"):format(lvl, id, tag, math.floor(dexDmg * K.CombatXP.XPPerDamage * mult)))
			-- Magic: Ember Bolt, mana-limited
			local sp = K.Spells.EmberBolt
			local cost = sp.cost * (1 - D.bonus("Magic", "Cost", lvl))
			local castsPerSec = math.min(1 / sp.cooldown, K.Mana.Regen / cost)
			local magDmg = castsPerSec * sp.damage * (1 + D.bonus("Magic", "Damage", lvl)) * M.SpellUptime * 3600
			local magXP = magDmg * K.CombatXP.XPPerDamage * mult + 3600 / K.SpellXP.CastCooldown * sp.cost * K.SpellXP.CastShare
			table.insert(lines, ("| Magic | %d | %s%s | %s |"):format(lvl, id, tag, math.floor(magXP)))
		end
		-- Hunting: best creature the level can skin
		local best, bxp
		for _, id in ipairs(K.CreatureOrder) do
			local c = K.Creatures[id]
			if c.active ~= "fullmoon" and c.level <= lvl + M.FightAbove then
				local skin = lvl >= c.huntLvl and K.Hunting.SkinXPShare or 0
				local v = 3600 / M.Cycle[id] * c.xp * (1 + skin)
				if not bxp or v > bxp then best, bxp = id, v end
			end
		end
		table.insert(lines, ("| Hunting | %d | %s | %s |"):format(lvl, best, math.floor(bxp)))
	end
	return table.concat(lines, "\n")
end

return T
]==========])
put(SSS, "Script", "SkillServer", [==========[-- Elysium: Ringbearers — skills wiring (server)
-- Put this Script in ServerScriptService, named "SkillServer".
--
-- Starts Hunting and the placeholder spells, and answers the clients:
--   ReplicatedStorage.SkillRemote (RemoteFunction)  "snapshot" (levels, bonuses, gates), "cast"
--   ReplicatedStorage.SkillEvent  (RemoteEvent)     server pushes: XP, LevelUp, Kill, Skin*, Cast FX
-- Every request is checked on the server; the client never decides XP, damage or loot.
--
-- Studio/test hook: ServerStorage.SkillDebug:Invoke(cmd, ...)
--   "selftest" [player]        exploit and rule tests (SkillTests); restores XP after
--   "rates"                    XP/hour estimates per skill at levels 1/30/60/90
--   "setxp", player, skill, xp | "setlevel", player, skill, level
--   "levels", player           -> { Strength = n, ... }
--   "spawn", id, position      a creature (no zone)
--   "zones"                    zone report     | "give", player, id, n

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")

local S = require(SSS:WaitForChild("SkillService"))
local HUNT = require(SSS:WaitForChild("HuntingService"))
local SPELL = require(SSS:WaitForChild("SpellService"))
local D, K = S.D, S.K

local function remote(class, name)
	local r = ReplicatedStorage:FindFirstChild(name)
	if r and r.ClassName ~= class then r:Destroy() r = nil end
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = ReplicatedStorage
	end
	return r
end
local skillRemote = remote("RemoteFunction", "SkillRemote")
local skillEvent = remote("RemoteEvent", "SkillEvent")
S.setEvent(skillEvent)

SPELL.init(S)
local report = HUNT.init(S)
for _, line in ipairs(report) do print("[Hunting] " .. line) end

---------------------------------------------------------------------------
-- Characters
---------------------------------------------------------------------------
local function onCharacter(player, char)
	SPELL.initCharacter(player, char)
	task.defer(function() S.applyBonuses(player) end)
end
local function onPlayer(player)
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then onCharacter(player, player.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do onPlayer(p) end

---------------------------------------------------------------------------
-- Requests
---------------------------------------------------------------------------
local buckets = {}
local function allow(player)
	local b = buckets[player]
	local t = os.clock()
	if not b then b = { tokens = 10, t = t } buckets[player] = b end
	b.tokens = math.min(10, b.tokens + (t - b.t) * 6)
	b.t = t
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end
Players.PlayerRemoving:Connect(function(p) buckets[p] = nil end)

local function snapshot(player)
	local k = S.data(player)
	if not k then return nil end
	local out = { skills = {}, spells = {} }
	for _, skill in ipairs(K.Skills.Order) do
		local xp = k.xp[skill] or 0
		local lvl = D.levelForXp(skill, xp)
		table.insert(out.skills, {
			id = skill, name = K.Skills.Names[skill], xp = math.floor(xp), level = lvl,
			from = D.xpForLevel(skill, lvl), to = lvl < K.Skills.MaxLevel and D.xpForLevel(skill, lvl + 1) or nil,
			bonuses = D.bonusLines(skill, lvl),
		})
	end
	for _, id in ipairs(K.Spells.Order) do
		local sp = K.Spells[id]
		table.insert(out.spells, { id = id, name = sp.name, key = sp.key, cost = sp.cost, cooldown = sp.cooldown, desc = sp.desc })
	end
	local knife = HUNT.bestKnife(player)
	out.knife = knife and { tier = knife.tier, mat = knife.mat } or nil
	return out
end

skillRemote.OnServerInvoke = function(player, action, a, b)
	if not allow(player) then return nil end
	if action == "snapshot" then
		return snapshot(player)
	elseif action == "cast" then
		if type(a) ~= "string" then return false end
		local ok, res = SPELL.cast(player, a, b)
		if ok and type(res) == "table" then
			-- everyone nearby sees the spell
			skillEvent:FireAllClients("CastFX", player.Character, res.spell, res.from, res.to, res.target)
			return true, { healed = res.healed, dealt = res.dealt }
		end
		return false, res
	end
	return nil
end

---------------------------------------------------------------------------
-- Debug hook (Studio, tests, admin)
---------------------------------------------------------------------------
local hook = ServerStorage:FindFirstChild("SkillDebug") or Instance.new("BindableFunction")
hook.Name = "SkillDebug"
hook.OnInvoke = function(cmd, a, b, c)
	if cmd == "selftest" then
		local TESTS = require(SSS:WaitForChild("SkillTests"))
		return TESTS.run(S, HUNT, SPELL, a or Players:GetPlayers()[1])
	elseif cmd == "rates" then
		local TESTS = require(SSS:WaitForChild("SkillTests"))
		return TESTS.rates(S)
	elseif cmd == "setxp" then
		return S.setXP(a, b, c)
	elseif cmd == "setlevel" then
		return S.setXP(a, b, D.xpForLevel(b, c))
	elseif cmd == "levels" then
		return S.levels(a)
	elseif cmd == "spawn" then
		local m = HUNT.spawn(a, b)
		return m and m:GetFullName() or nil
	elseif cmd == "zones" then
		local out = {}
		for _, z in ipairs(HUNT.zones()) do
			table.insert(out, ("%s @ %s (%.0f, %.0f, %.0f) alive %d/%d"):format(z.id, z.anchor, z.center.X, z.center.Y, z.center.Z, z.alive, z.cap))
		end
		return table.concat(out, "\n")
	elseif cmd == "give" then
		local g = ServerStorage:FindFirstChild("GiveItem")
		return g and g:Invoke(a, b, c or 1)
	end
	return nil
end
hook.Parent = ServerStorage

ReplicatedStorage:SetAttribute("SkillsReady", true)
]==========])
put(SPS, "LocalScript", "SkillsClient", [==========[-- Elysium: Ringbearers — skills window, mana, spells, skinning and creature animation (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "SkillsClient".
--
--   J (printed letter) or the Skills button in the character menu (C): the Skills
--     window. Every skill's level, XP bar and current bonuses (Strength, Dexterity,
--     Magic Attunement, Hunting, plus Mining / Smithing / Crafting when present),
--     the skinning knife carried and the placeholder spells.
--   Z / X / V: Ember Bolt / Mend / Aegis (placeholder spells). The server picks
--     the target from where the camera looks.
--   XP popups, the mana bar, the skinning progress bar and spell effects.
--   Creature legs, necks and tails swing from their speed (CreatureModels.animate).
-- The server decides everything; this script draws it and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local MODELS = require(Skills:WaitForChild("CreatureModels"))
local K = D.K
local skillRemote = ReplicatedStorage:WaitForChild("SkillRemote", 60)
local skillEvent = ReplicatedStorage:WaitForChild("SkillEvent", 60)
local Col = UI.Color

local CFG = {
	OpenKey = "J",
	PanelSize = Vector2.new(980, 700),
	ManaColor = Col.Mana,
	-- a skill is told by its name, not a colour of its own: lines fill in ink-soft
	SkillColor = { Strength = Col.InkSoft, Dexterity = Col.InkSoft, Magic = Col.InkSoft, Hunting = Col.InkSoft },
	AnimRadius = 260,
}

local toggleHook = Instance.new("BindableEvent")
toggleHook.Name = "ToggleSkills"
toggleHook.Parent = script

local function playing() return player:GetAttribute("CharacterName") ~= nil end

---------------------------------------------------------------------------
-- HUD: mana, shield, spell keys, XP popups, skinning bar
---------------------------------------------------------------------------
local hudRoot = UI.screen("SkillsHUD", 5)
local hud = UI.new("Frame", {
	Name = "Magic", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -118),
	Size = UDim2.fromOffset(300, 46), BackgroundTransparency = 1, Visible = false, Parent = hudRoot,
})
local manaBar = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = hud })
UI.stroke(manaBar, Col.Line)
local manaFill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CFG.ManaColor, BorderSizePixel = 0, Parent = manaBar })
local shieldLabel = UI.text("Caption", "", { Position = UDim2.fromOffset(0, -18), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.Tide, Parent = hud })
local spellRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = hud })
UI.list(spellRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
local spellTiles = {}
for i, id in ipairs(K.Spells.Order) do
	local sp = K.Spells[id]
	local tile = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(92, 28), BackgroundColor3 = Col.Panel2, BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = spellRow })
	UI.stroke(tile, Col.Line)
	UI.text("Caption", sp.key .. "  " .. sp.name, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = tile })
	local cd = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.Black, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = tile })
	spellTiles[id] = { tile = tile, cd = cd, readyAt = 0, dur = sp.cooldown or 1 }
	if sp.via == "Magic" then
		-- run by MagicService (its key is bound by MagicClient): the tile follows the cooldown it publishes
		local name = "CD_" .. id
		local function follow()
			local at = player:GetAttribute(name)
			if typeof(at) ~= "number" then return end
			local left = at - workspace:GetServerTimeNow()
			spellTiles[id].readyAt = os.clock() + left
			spellTiles[id].dur = math.max(left, 0.1)
		end
		player:GetAttributeChangedSignal(name):Connect(follow)
		follow()
	end
end

local skinBack = UI.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.62, 0), Size = UDim2.fromOffset(260, 34),
	BackgroundColor3 = Col.Panel, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, Parent = hudRoot,
})
UI.stroke(skinBack, Col.Line)
local skinText = UI.text("Caption", "Skinning", { Position = UDim2.fromOffset(10, 2), Size = UDim2.new(1, -20, 0, 16), Parent = skinBack })
local skinTrack = UI.new("Frame", { Position = UDim2.fromOffset(10, 21), Size = UDim2.new(1, -20, 0, 5), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = skinBack })
local skinFill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.InkSoft, BorderSizePixel = 0, Parent = skinTrack })
local skinning = nil -- { t0, dur }

local popY = 0
local function popup(text, color)
	popY = (popY + 1) % 4
	local t = UI.text("Number", text, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 500 + popY * 20), Size = UDim2.fromOffset(300, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or Col.Ink, Parent = hudRoot,
	})
	UI.halo(t)
	UI.tween(t, 1.8, { TextTransparency = 1 })
	Debris:AddItem(t, 1.9)
end

local function refreshHUD()
	local char = player.Character
	local mx = char and char:GetAttribute("MaxMana")
	hud.Visible = playing() and mx ~= nil and not UI.anyOverlay("SkillsHUD")
	if mx then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / mx, 0, 1), 1)
		local sh = char:GetAttribute("Shield")
		shieldLabel.Text = sh and ("Aegis  %d"):format(sh) or ""
	end
end

---------------------------------------------------------------------------
-- Skills window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumSkills", 33)
gui.Enabled = false
local dim = UI.new("TextButton", {
	AutoButtonColor = false, Text = "", Modal = true, BackgroundColor3 = Col.Bg, BackgroundTransparency = 1,
	BorderSizePixel = 0, Selectable = false, Size = UDim2.fromScale(1, 1), Parent = root,
})
local panel = UI.panel({
	Name = "Skills", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(CFG.PanelSize.X, CFG.PanelSize.Y), Parent = root,
})
local scale = UI.new("UIScale", { Parent = panel })
local function fit()
	local s = root.AbsoluteSize
	local ui = root:FindFirstChildOfClass("UIScale")
	local k = ui and ui.Scale or 1
	scale.Scale = math.min(1, (s.X / k - 24) / CFG.PanelSize.X, (s.Y / k - 24) / CFG.PanelSize.Y)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
UI.text("Title", "Skills", { Position = UDim2.fromOffset(32, 22), Size = UDim2.fromOffset(300, 46), Parent = panel })
local sub = UI.text("Caption", "Levels 1-99 · bonuses grow with every level", { Position = UDim2.fromOffset(34, 68), Size = UDim2.fromOffset(600, 16), Parent = panel })
local closeBtn = UI.button("X", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 26), Size = UDim2.fromOffset(44, 44), Parent = panel }, "ghost")
local body = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(32, 96), Size = UDim2.new(1, -64, 1, -120), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Line, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = panel,
})
UI.list(body, 10, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

local cards = {}
local function card(order, title, color)
	local c = UI.new("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = body })
	UI.stroke(c, Col.Line)
	UI.padding(c, 12, 16)
	local name = UI.text("Subheading", title, { Size = UDim2.new(0.6, 0, 0, 24), Parent = c })
	local lvl = UI.text("Heading", "1", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Col.Ink, Parent = c })
	local track = UI.new("Frame", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Col.Bg, BorderSizePixel = 0, Parent = c })
	local fill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.InkSoft, BorderSizePixel = 0, Parent = track })
	local xp = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 16), Parent = c })
	local lines = UI.text("Small", "", { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Col.Muted, Parent = c })
	return { frame = c, lvl = lvl, fill = fill, xp = xp, lines = lines }
end
for i, skill in ipairs(K.Skills.Order) do cards[skill] = card(i, K.Skills.Names[skill], CFG.SkillColor[skill]) end
for i, skill in ipairs(K.Skills.Others) do cards[skill] = card(10 + i, skill) end
local extra = card(30, "Hunting kit and spells", Col.Ink)
extra.lvl.Text = ""
extra.fill.Parent.Visible = false

local snap -- last snapshot from the server

local function fmt(n) return tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end

local function refreshWindow()
	if not gui.Enabled then return end
	for _, skill in ipairs(K.Skills.Order) do
		local cdata = cards[skill]
		local xp = player:GetAttribute(skill .. "XP") or 0
		local p, l = D.progress(skill, xp)
		cdata.lvl.Text = tostring(l)
		cdata.fill.Size = UDim2.fromScale(p, 1)
		local nextXp = l < K.Skills.MaxLevel and D.xpForLevel(skill, l + 1) or nil
		cdata.xp.Text = nextXp and ("%s / %s XP  ·  %s to level %d"):format(fmt(xp), fmt(nextXp), fmt(nextXp - xp), l + 1) or (fmt(xp) .. " XP  ·  max level")
		local txt = {}
		for _, b in ipairs(D.bonusLines(skill, l)) do table.insert(txt, b.text) end
		if skill == "Hunting" then table.insert(txt, ("Levels %.1fx faster than combat skills"):format(K.Skills.Speed.Hunting or 1)) end
		cdata.lines.Text = table.concat(txt, "   ·   ")
	end
	for _, skill in ipairs(K.Skills.Others) do
		local cdata = cards[skill]
		local xp = player:GetAttribute(skill .. "XP")
		cdata.frame.Visible = xp ~= nil
		if xp then
			local p, l = D.progress(skill, xp)
			cdata.lvl.Text = tostring(l)
			cdata.fill.Size = UDim2.fromScale(p, 1)
			cdata.xp.Text = ("%s XP"):format(fmt(xp))
			cdata.lines.Text = ""
		end
	end
	local t = {}
	if snap and snap.knife then
		table.insert(t, ("Skinning knife: %s (tier %d), %.1f s per skin"):format(snap.knife.mat, snap.knife.tier, D.skinSeconds(snap.knife.tier)))
	else
		table.insert(t, "No skinning knife: forge one at an anvil (Smithing) to skin what you hunt.")
	end
	local char = player.Character
	local cost = char and char:GetAttribute("SkillSpellCost") or 1
	for _, id in ipairs(K.Spells.Order) do
		local sp = K.Spells[id]
		table.insert(t, ("[%s] %s: %d mana, %.1f s. %s"):format(sp.key, sp.name, math.floor(sp.cost * cost + 0.5), sp.cooldown, sp.desc))
	end
	extra.xp.Text = ""
	extra.lines.Text = table.concat(t, "\n")
end

local function setOpen(on)
	if on and not playing() then return end
	gui.Enabled = on
	UI.setOverlay("ElysiumSkills", on)
	if on then
		task.spawn(function()
			local ok, s = pcall(skillRemote.InvokeServer, skillRemote, "snapshot")
			if ok and s then snap = s end
			refreshWindow()
		end)
		refreshWindow()
	end
	refreshHUD()
end
closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)
dim.MouseButton1Click:Connect(function() setOpen(false) end)
-- opened from the character menu (C): drawn on top of it; closing returns there
toggleHook.Event:Connect(function() setOpen(not gui.Enabled) end)

for _, skill in ipairs(K.Skills.Order) do
	player:GetAttributeChangedSignal(skill .. "XP"):Connect(refreshWindow)
end
for _, skill in ipairs(K.Skills.Others) do
	player:GetAttributeChangedSignal(skill .. "XP"):Connect(refreshWindow)
end
player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	if not playing() then setOpen(false) end
	refreshHUD()
end)
UI.OverlayChanged:Connect(refreshHUD)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local camera = workspace.CurrentCamera
local function cast(id)
	local tile = spellTiles[id]
	if not tile or os.clock() < tile.readyAt then return end
	-- a spell run by MagicService (Mend): MagicClient has its key, pad button and touch button
	if K.Spells[id].via then return end
	local look = (workspace.CurrentCamera or camera).CFrame.LookVector
	task.spawn(function()
		local ok, done = pcall(skillRemote.InvokeServer, skillRemote, "cast", id, look)
		if ok and done then
			tile.readyAt = os.clock() + K.Spells[id].cooldown
		end
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then return end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if UI.keyIs(input, CFG.OpenKey) then
		setOpen(not gui.Enabled)
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape and gui.Enabled then
		setOpen(false)
		return
	end
	if not playing() or UI.anyOverlay() then return end
	for _, id in ipairs(K.Spells.Order) do
		if UI.keyIs(input, K.Spells[id].key) then cast(id) return end
	end
end)

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "SkillFX"
fxFolder.Parent = workspace

local function bolt(from, to)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.8, 0.8, 0.8)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#ff8a3a")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CFrame = CFrame.new(from)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 4
	fire.Parent = p
	local light = Instance.new("PointLight")
	light.Color = p.Color
	light.Range = 12
	light.Parent = p
	p.Parent = fxFolder
	local dist = (to - from).Magnitude
	local tw = game:GetService("TweenService"):Create(p, TweenInfo.new(math.clamp(dist / 120, 0.08, 0.5), Enum.EasingStyle.Linear), { CFrame = CFrame.new(to) })
	tw:Play()
	tw.Completed:Connect(function()
		fire.Enabled = false
		p.Transparency = 1
		Debris:AddItem(p, 1)
	end)
end

local function sparkle(model, color)
	local r = model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
	if not r then return end
	local a = Instance.new("Attachment")
	a.Parent = r
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.35, 0)
	pe.Lifetime = NumberRange.new(0.6, 1)
	pe.Speed = NumberRange.new(2, 4)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	pe.Parent = a
	pe:Emit(30)
	Debris:AddItem(a, 1.5)
end

skillEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e)
	if kind == "XP" then
		-- a = skill, b = amount (SkillService batches them)
		local n = tonumber(b) or 0
		popup(("+%s %s"):format(n >= 10 and tostring(math.floor(n)) or ("%.1f"):format(n), K.Skills.Names[a] or tostring(a)), Col.InkSoft)
	elseif kind == "LevelUp" then
		-- a level gained is announced, not cheered: the one gold thing on the HUD
		UI.toast("Level gained", ("%s %d"):format(K.Skills.Names[a] or a, b), nil, "hope")
	elseif kind == "Kill" then
		popup(("%s hunted"):format(a), Col.Ink)
	elseif kind == "SkinStart" then
		skinning = { t0 = os.clock(), dur = a }
		skinText.Text = "Skinning " .. tostring(b or "")
		skinBack.Visible = true
	elseif kind == "SkinEnd" then
		skinning = nil
		skinBack.Visible = false
		local why = ({ moved = "You moved: skinning stopped.", hit = "You were struck: skinning stopped.", taken = "Someone else took it first." })[a]
		if why then UI.toast("Skinning", why, nil, "warn") end
	elseif kind == "SkinDone" then
		skinning = nil
		skinBack.Visible = false
		for _, g in ipairs(a or {}) do
			local def = require(ReplicatedStorage:WaitForChild("ItemData")).Items[g.id]
			popup(("%d x %s"):format(g.n, def and def.name or g.id), Col.Ink)
		end
	elseif kind == "CastFX" then
		-- a = caster, b = spell, c = from, d = to, e = target
		if b == "EmberBolt" and typeof(c) == "Vector3" and typeof(d) == "Vector3" then
			bolt(c, d)
		elseif b == "Mend" then
			sparkle(e or a, Color3.fromHex("#9fe0a0"))
		elseif b == "Aegis" then
			sparkle(e or a, Color3.fromHex("#9fb4ff"))
		end
	end
end)

---------------------------------------------------------------------------
-- Per frame: HUD bars, spell cooldowns, shields, creatures
---------------------------------------------------------------------------
local animState = setmetatable({}, { __mode = "k" })
local bubbles = {} -- [char] = sphere
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for _, tile in pairs(spellTiles) do
		local left = tile.readyAt - t
		tile.cd.Size = UDim2.fromScale(left > 0 and math.clamp(left / tile.dur, 0, 1) or 0, 1)
	end
	if skinning then
		skinFill.Size = UDim2.fromScale(math.clamp((t - skinning.t0) / skinning.dur, 0, 1), 1)
	end
	local char = player.Character
	if char and char:GetAttribute("MaxMana") then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / char:GetAttribute("MaxMana"), 0, 1), 1)
	end
	-- Aegis bubbles on every shielded character in view
	for _, p in ipairs(Players:GetPlayers()) do
		local ch = p.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		local sh = ch and ch:GetAttribute("Shield")
		local b = ch and bubbles[ch]
		if sh and r then
			if not b then
				b = Instance.new("Part")
				b.Shape = Enum.PartType.Ball
				b.Size = Vector3.new(7, 7, 7)
				b.Material = Enum.Material.ForceField
				b.Color = Color3.fromHex("#9fb4ff")
				b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
				b.Parent = fxFolder
				bubbles[ch] = b
			end
			b.CFrame = r.CFrame
		elseif b then
			b:Destroy()
			bubbles[ch] = nil
		end
	end
	for ch, b in pairs(bubbles) do
		if not ch.Parent then b:Destroy() bubbles[ch] = nil end
	end
	-- creatures
	local cf = workspace:FindFirstChild("Creatures")
	local cam = workspace.CurrentCamera
	if cf and cam then
		local cp = cam.CFrame.Position
		for _, m in ipairs(cf:GetChildren()) do
			local r = m.PrimaryPart
			if r and (r.Position - cp).Magnitude < CFG.AnimRadius then
				local st = animState[m]
				if not st then st = {} animState[m] = st end
				MODELS.animate(m, st, dt)
			end
		end
	end
end)

local function watchChar(char)
	char:GetAttributeChangedSignal("Mana"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("Shield"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("MaxMana"):Connect(refreshHUD)
	refreshHUD()
end
player.CharacterAdded:Connect(watchChar)
if player.Character then watchChar(player.Character) end
refreshHUD()
]==========])

---------------------------------------------------------------------------
-- Patches
---------------------------------------------------------------------------
local MARK = "[ElysiumSkills]"

local function patch(script, label, edits, append)
	if not script then
		table.insert(report, label .. " missing: NOT patched")
		return false
	end
	if script.Source:find(MARK, 1, true) then
		table.insert(report, label .. " already patched")
		return true
	end
	local src = script.Source:gsub("\r\n", "\n")
	for i, e in ipairs(edits) do
		if e.alt then -- several known versions of the script: use the first that matches
			for _, v in ipairs(e.alt) do
				if src:find(v[1], 1, true) then e = v break end
			end
			if e.alt then e = e.alt[1] end
		end
		local s, f = src:find(e[1], 1, true)
		if not s then
			table.insert(report, label .. " patch " .. i .. " did not match: NOT patched")
			return false
		end
		if src:find(e[1], f + 1, true) then
			table.insert(report, label .. " patch " .. i .. " matched twice: NOT patched")
			return false
		end
		src = src:sub(1, s - 1) .. e[2] .. src:sub(f + 1)
	end
	if append then src ..= append end
	script.Source = src
	table.insert(report, "patched " .. label .. " (" .. #src .. ")")
	return true
end

-- CombatServer ------------------------------------------------------------
patch(SSS:FindFirstChild("CombatServer"), "CombatServer", {
	{
		'require(game:GetService("ServerScriptService"):WaitForChild("StyleService"))\n',
		'require(game:GetService("ServerScriptService"):WaitForChild("StyleService"))\n'
			.. '-- [ElysiumSkills] Strength / Dexterity / Magic scaling, shields and the combat XP ledger\n'
			.. 'local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))\n'
			.. 'local function skillsCall(fn, fallback, ...)\n'
			.. '\tlocal ok, res = pcall(fn, ...)\n'
			.. '\tif not ok then warn("[ElysiumSkills] " .. tostring(res)) return fallback end\n'
			.. '\treturn res\n'
			.. 'end\n',
	},
	{
		"local function styledWeapon(f)\n\treturn STYLES.resolve(",
		"local function styledWeapon(f)\n\tif f.customWeapon then return f.customWeapon end -- [ElysiumSkills] creatures\n\treturn STYLES.resolve(",
	},
	{
		'(w and w.WalkSpeed or CFG.WalkSpeed) * (f.char:GetAttribute("MoveMul") or 1)',
		'(f.walkSpeed or (w and w.WalkSpeed) or CFG.WalkSpeed) * (f.char:GetAttribute("MoveMul") or 1) * (f.char:GetAttribute("SkillRunMul") or 1)',
	},
	{
		'char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)\n',
		'char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)\n'
			.. '\tchar:GetAttributeChangedSignal("SkillRunMul"):Connect(function() updateSpeed(f) end) -- [ElysiumSkills] Dexterity run speed\n',
	},
	{
		[[local function applyDamage(target, amount)
	if target.hum.Health - amount <= 0 then
		down(target)
	else
		target.hum:TakeDamage(amount)
	end
end]],
		[[-- [ElysiumSkills] attacker and attack go along for skill scaling, shields and XP.
-- Creatures die at 0 instead of being downed.
local function applyDamage(target, amount, attacker, atk)
	amount = skillsCall(SKILLS.outgoing, amount, attacker, target, amount, atk)
	amount = skillsCall(SKILLS.absorb, amount, target, amount, attacker)
	local before = target.hum.Health
	if amount > 0 then
		if before - amount <= 0 then
			if target.creature then target.hum.Health = 0 else down(target) end
		else
			target.hum:TakeDamage(amount)
		end
	end
	skillsCall(SKILLS.damaged, nil, target, attacker, before, target.hum.Health, amount, atk)
end]],
	},
	{
		"applyDamage(target, atk.Damage * CFG.BlockChip)",
		"applyDamage(target, atk.Damage * CFG.BlockChip, attacker, atk)",
	},
	{
		"applyDamage(target, dmg)",
		"applyDamage(target, dmg, attacker, atk)",
	},
	{
		"f.poise = math.max(0, f.poise - amount)",
		"f.poise = math.max(0, f.poise - amount * SKILLS.poiseMul(f.char)) -- [ElysiumSkills] Strength poise",
	},
	{
		"local vel = dir * atk.Knockback + Vector3.new(0, atk.Lift, 0)",
		"local vel = (dir * atk.Knockback + Vector3.new(0, atk.Lift, 0)) * SKILLS.poiseMul(target.char) -- [ElysiumSkills]",
	},
	{
		"local atk = LIMBS.scaleAttack(f.char, getAttack(weapon, kind, finisher))",
		"local atk = skillsCall(SKILLS.scaleAttack, nil, f, LIMBS.scaleAttack(f.char, getAttack(weapon, kind, finisher))) or LIMBS.scaleAttack(f.char, getAttack(weapon, kind, finisher)) -- [ElysiumSkills] DEX attack speed",
	},
	{
		'(char:GetAttribute("ResolveRegenMul") or 1)',
		'(char:GetAttribute("ResolveRegenMul") or 1) * (char:GetAttribute("SkillResolveMul") or 1)',
	},
}, [[

---------------------------------------------------------------------------
-- [ElysiumSkills] creatures and spells fight through the same fighters:
--   ServerStorage.CombatNPC:Invoke("register", model, { creature = id, weapon = {...}, walkSpeed = n }) -> true
--   ServerStorage.CombatNPC:Invoke("attack", model, "Light")
--   ServerStorage.CombatNPC:Invoke("state", model) -> combat state
--   ServerStorage.CombatNPC:Invoke("damage", attackerChar, targetChar, amount, atk) -> HP removed
--     (spells: atk = { Tag = { MAG = 100 }, Fire = true, Poise = n }; respects dodges,
--     blocks (chip), the Gilded Path's NoPvP and dummies' provocation)
---------------------------------------------------------------------------
do
	local npcHook = game:GetService("ServerStorage"):FindFirstChild("CombatNPC") or Instance.new("BindableFunction")
	npcHook.Name = "CombatNPC"
	npcHook.OnInvoke = function(action, a, b, c, d)
		if action == "register" then
			if not (typeof(a) == "Instance" and a:FindFirstChildOfClass("Humanoid") and a:FindFirstChild("HumanoidRootPart")) then return false end
			local f = fighters[a] or register(a, nil)
			local opts = b or {}
			f.creature = opts.creature
			f.customWeapon = opts.weapon
			f.walkSpeed = opts.walkSpeed
			f.weapon = opts.creature and "Creature" or f.weapon
			a:SetAttribute("Weapon", nil)
			updateSpeed(f)
			return true
		elseif action == "attack" then
			local f = fighters[a]
			if f and f.state == "idle" then attack(f, b or "Light") end
			return f and f.state or nil
		elseif action == "state" then
			local f = fighters[a]
			return f and f.state or nil
		elseif action == "damage" then
			local att, t = fighters[a], fighters[b]
			if not t or t.state == "dead" or t.state == "downed" or type(c) ~= "number" or c <= 0 then return 0 end
			if att and att.player and t.player and (inNoPvP(t.root.Position) or inNoPvP(att.root.Position)) then return 0 end
			local tn = now()
			if tn < t.iframesUntil then return 0 end
			if t.provoked and att and att.player then t.provoked[att] = tn + CFG.DummyEngageTime end
			local atk = type(d) == "table" and d or {}
			local before = t.hum.Health
			if t.blocking then
				applyDamage(t, c * CFG.BlockChip, att, atk)
				remote:FireAllClients("Blocked", t.char, (att and att.char) or t.char)
			else
				applyDamage(t, c, att, atk)
				if t.state ~= "downed" and t.state ~= "dead" then
					if (atk.Poise or 0) > 0 and damagePoise(t, atk.Poise) then
						t.guardBrokenUntil = tn + CFG.GuardBreakStun
						t.poise = CFG.MaxPoise
						stun(t, CFG.GuardBreakStun)
					end
				end
				remote:FireAllClients("Hit", t.char, (att and att.char) or t.char, nil, "Light", false)
			end
			return math.max(0, before - t.hum.Health)
		end
		return nil
	end
	npcHook.Parent = game:GetService("ServerStorage")
end
]])

-- GameServer --------------------------------------------------------------
patch(SSS:FindFirstChild("GameServer"), "GameServer", {
	{
		'local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))\n',
		'local EQUIP = require(game:GetService("ServerScriptService"):WaitForChild("EquipmentService"))\n'
			.. '-- [ElysiumSkills] Strength, Dexterity, Magic Attunement, Hunting\n'
			.. 'local SKILLS = require(game:GetService("ServerScriptService"):WaitForChild("SkillService"))\n',
	},
	{
		"styles = c.styles, -- [ElysiumFight]\n",
		"styles = c.styles, -- [ElysiumFight]\n\t\t\t\tskills = SKILLS.pack(c), -- [ElysiumSkills]\n",
	},
	{
		"EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]\n",
		"EQUIP.unpackInto(profile.slots[i], c) -- [ElysiumEquip]\n\t\t\tSKILLS.unpackInto(profile.slots[i], c) -- [ElysiumSkills]\n",
	},
	{
		"\tentry.slot = slot\n",
		"\tentry.slot = slot\n\tSKILLS.onPlay(player, c) -- [ElysiumSkills] skill levels and bonuses\n",
	},
	{
		"local capacity = ITEMS.Carry.Base + (a.Strength or 0) * ITEMS.Carry.PerStrength\n",
		"local capacity = ITEMS.Carry.Base -- [ElysiumSkills] old Strength stat retired; the Strength skill sets carry now\n",
	},
	{
		"+ (a.Vigor or 0) * ITEMS.Carry.PerVigor + bagBonus\n",
		"+ (a.Vigor or 0) * ITEMS.Carry.PerVigor + bagBonus\n\tcapacity *= SKILLS.carryMul(c) -- [ElysiumSkills] Strength skill\n",
	},
}, [[

-- [ElysiumSkills] hand the skills service the profile functions
SKILLS.init({ current = current, sync = sync, notify = notify })
]])

-- EquipmentService ----------------------------------------------------------
patch(SSS:FindFirstChild("EquipmentService"), "EquipmentService", {
	{
		"\tif not EQ.isEquipment(def) then return false end\n",
		[[	if not EQ.isEquipment(def) then return false end
	do -- [ElysiumSkills] skill gates (heavy armour, robes, implants)
		local mod = game:GetService("ServerScriptService"):FindFirstChild("SkillService")
		local okS, SK = false, nil
		if mod then okS, SK = pcall(require, mod) end
		if okS and SK then
			local ok, why = SK.canWear(player, s.id, def)
			if not ok then
				api.notify(player, why)
				return false
			end
		end
	end
]],
	},
	{
		"\t\tif not ok then return false, why end\n\t\tlocal u = BODY.Upgrades[upgradeId]\n",
		[[		if not ok then return false, why end
		do -- [ElysiumSkills] implants that need skill levels
			local mod = game:GetService("ServerScriptService"):FindFirstChild("SkillService")
			local okS, SK = false, nil
			if mod then okS, SK = pcall(require, mod) end
			if okS and SK then
				local ok2, why2 = SK.canInstallImplant(player, upgradeId)
				if not ok2 then return false, why2 end
			end
		end
		local u = BODY.Upgrades[upgradeId]
]],
	},
})

-- ItemData ----------------------------------------------------------------
patch(RS:FindFirstChild("ItemData"), "ItemData", {
	{ "\nreturn {\n\tItems = Items,", [[

-- [ElysiumSkills] hunting materials (hides, meat, bones, horns, fangs, feathers, sinew, rare parts)
do
	local skills = script.Parent:FindFirstChild("Skills")
	local data = skills and skills:FindFirstChild("SkillData")
	if data then require(data).install(Items) end
end

return {
	Items = Items,]] },
})

-- EquipmentClient -----------------------------------------------------------
patch(SPS:FindFirstChild("EquipmentClient"), "EquipmentClient", {
	{
		'end, { LayoutOrder = 10, Size = UDim2.fromOffset(180, 38), Parent = tabRow }, "ghost")\n',
		'end, { LayoutOrder = 10, Size = UDim2.fromOffset(180, 38), Parent = tabRow }, "ghost")\n'
			.. '-- [ElysiumSkills] opens the Skills window (SkillsClient)\n'
			.. 'UI.button("Skills", function()\n'
			.. '\tlocal sc = player.PlayerScripts:FindFirstChild("SkillsClient")\n'
			.. '\tlocal hook = sc and sc:FindFirstChild("ToggleSkills")\n'
			.. '\tif hook then hook:Fire() end\n'
			.. 'end, { LayoutOrder = 11, Size = UDim2.fromOffset(120, 38), Parent = tabRow }, "ghost")\n',
	},
})

-- ElysiumUI icons -----------------------------------------------------------
patch(RS:FindFirstChild("ElysiumUI"), "ElysiumUI", {
	{
		'\telseif shape == "loaf" then\n',
		[[	elseif shape == "hide" then -- [ElysiumSkills] hunting icons
		local h = part(Vector2.new(0.5, 0.52), Vector2.new(0.56, 0.5), c, 8, 10)
		part(Vector2.new(0.26, 0.3), Vector2.new(0.14, 0.14), c, 30, 4)
		part(Vector2.new(0.74, 0.3), Vector2.new(0.14, 0.14), c, -30, 4)
		part(Vector2.new(0.28, 0.74), Vector2.new(0.14, 0.14), c, -20, 4)
		part(Vector2.new(0.72, 0.74), Vector2.new(0.14, 0.14), c, 20, 4)
		UI.stroke(h, c:Lerp(Color3.new(0, 0, 0), 0.35), 1)
	elseif shape == "meat" then
		local m = part(Vector2.new(0.55, 0.45), Vector2.new(0.42, 0.34), c, -25, 99)
		UI.stroke(m, c:Lerp(Color3.new(1, 1, 1), 0.35), 1)
		part(Vector2.new(0.33, 0.66), Vector2.new(0.08, 0.26), Color3.fromHex("#efe6d6"), -45, 3)
	elseif shape == "bone" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.09, 0.5), c, 45, 3)
		for _, p in ipairs({ { 0.3, 0.3 }, { 0.36, 0.24 }, { 0.7, 0.7 }, { 0.64, 0.76 } }) do
			local k = part(Vector2.new(p[1], p[2]), Vector2.new(0.12, 0.12), c, 0, 99)
			UI.new("UIAspectRatioConstraint", { Parent = k })
		end
	elseif shape == "horn" then
		part(Vector2.new(0.45, 0.6), Vector2.new(0.12, 0.4), c, 20, 4)
		part(Vector2.new(0.56, 0.36), Vector2.new(0.09, 0.3), c, 45, 4)
		part(Vector2.new(0.38, 0.34), Vector2.new(0.07, 0.22), c, -25, 4)
	elseif shape == "fang" then
		for i = 0, 2 do
			part(Vector2.new(0.32 + i * 0.18, 0.52), Vector2.new(0.1, 0.34), c, (i - 1) * 12, 6)
		end
	elseif shape == "feather" then
		part(Vector2.new(0.5, 0.5), Vector2.new(0.04, 0.66), UI.Color.Muted, 35, 2)
		part(Vector2.new(0.55, 0.44), Vector2.new(0.2, 0.46), c, 35, 99)
	elseif shape == "sinew" then
		for i = 0, 2 do
			part(Vector2.new(0.5, 0.36 + i * 0.14), Vector2.new(0.6, 0.05), c, -10 + i * 10, 3)
		end
	elseif shape == "core" then
		local o = part(Vector2.new(0.5, 0.52), Vector2.new(0.4, 0.4), c, 45, 6)
		UI.new("UIAspectRatioConstraint", { Parent = o })
		UI.stroke(o, c:Lerp(Color3.new(1, 1, 1), 0.5), 2)
	elseif shape == "knife" then
		part(Vector2.new(0.36, 0.66), Vector2.new(0.08, 0.3), UI.Color.Muted, 40, 2)
		part(Vector2.new(0.6, 0.4), Vector2.new(0.12, 0.42), c, 40, 6)
	elseif shape == "loaf" then
]],
	},
})

-- CraftConfig: the Skinning Knife smithing type ------------------------------
local craftFolder = RS:FindFirstChild("Craft")
local craftConfig = craftFolder and craftFolder:FindFirstChild("CraftConfig")
if craftConfig and craftConfig.Source:find("SkinningKnife", 1, true) then
	table.insert(report, "CraftConfig already has SkinningKnife")
else
	patch(craftConfig, "CraftConfig", {
		{
			'\t\tGem = { name = "Cut", station = "Jeweller"',
			[[		-- [ElysiumSkills] Hunting's tool: better metal, more parts, faster skinning, more rare parts (SkillConfig.Knives)
		SkinningKnife = { name = "Skinning Knife", station = "Anvil", bars = 1, comps = { LeatherStrap = 1 }, lvl = 1, hits = 4, kind = "tool", tool = "SkinningKnife",
			icon = "knife", metals = { "Copper", "Iron", "Steel", "ColdIron", "Obsidian", "Mithral", "Adamantine" }, base = { Weight = 0.6 },
			note = "Skins game for Hunting: better metal gives more parts, faster skinning and more rare parts." },
		Gem = { name = "Cut", station = "Jeweller"]],
		},
		{
			"C.SupplierTools = { [\"Pickaxe_Copper@Common\"] = 30 }",
			"C.SupplierTools = { [\"Pickaxe_Copper@Common\"] = 30, [\"SkinningKnife_Copper@Common\"] = 20 } -- a starter knife so anyone can hunt (proposed)",
		},
	})
end

-- CraftData: tool icon from the type ----------------------------------------
local craftData = craftFolder and craftFolder:FindFirstChild("CraftData")
patch(craftData, "CraftData", {
	{
		'def.icon = T.tool == "Pickaxe" and "pick" or (T.tool == "Hammer" and "hammer" or "hatchet")',
		'def.icon = T.icon or (T.tool == "Pickaxe" and "pick" or (T.tool == "Hammer" and "hammer" or "hatchet")) -- [ElysiumSkills] T.icon',
	},
})

-- CraftClient: the top-right skills panel lists the new skills too ---------
patch(SPS:FindFirstChild("CraftClient"), "CraftClient", {
	{
		'local hudRoot = UI.screen("CraftHUD", 4)\n',
		[[-- [ElysiumSkills] combat and hunting skills join the gathering skills in this panel
local SKILL_CFG, SKILL_DATA
do
	local f = game:GetService("ReplicatedStorage"):FindFirstChild("Skills")
	local okC, rc = pcall(function() return require(f.SkillConfig) end)
	local okD, rd = pcall(function() return require(f.SkillData) end)
	if okC and okD then SKILL_CFG, SKILL_DATA = rc, rd end
end
local HUD_SKILLS = table.clone(C.Skills.Order)
if SKILL_CFG then for _, s in ipairs(SKILL_CFG.Skills.Order) do table.insert(HUD_SKILLS, s) end end
local HUD_EXTRA = 34 * (#HUD_SKILLS - #C.Skills.Order)
local function isNewSkill(s) return SKILL_CFG ~= nil and table.find(SKILL_CFG.Skills.Order, s) ~= nil end
local hudRoot = UI.screen("CraftHUD", 4)
]],
	},
	{ alt = {
		{ "Size = UDim2.fromOffset(230, 104), Visible = false, Parent = hudRoot,",
			"Size = UDim2.fromOffset(230, 104 + HUD_EXTRA), Visible = false, Parent = hudRoot," },
		{ "Size = UDim2.fromOffset(230, 36 + 34 * #C.Skills.Order), Visible = false, Parent = hudRoot,",
			"Size = UDim2.fromOffset(230, 36 + 34 * #HUD_SKILLS), Visible = false, Parent = hudRoot," },
	} },
	{
		"for i, skill in ipairs(C.Skills.Order) do\n\tlocal y = 24 + (i - 1) * 34\n\tlocal name = UI.text(\"Label\", skill, {",
		"for i, skill in ipairs(HUD_SKILLS) do\n\tlocal y = 24 + (i - 1) * 34\n\tlocal name = UI.text(\"Label\", (isNewSkill(skill) and SKILL_CFG.Skills.Names[skill]) or skill, {",
	},
	{
		"\t\tlocal l = D.levelForXp(xp)\n\t\tb.lvl.Text = tostring(l)\n\t\tlocal a, z = D.xpForLevel(l), D.xpForLevel(l + 1)\n\t\tb.fill.Size = UDim2.fromScale(l >= 99 and 1 or math.clamp((xp - a) / math.max(1, z - a), 0, 1), 1)\n",
		[[		local l, frac
		if isNewSkill(skill) then
			frac, l = SKILL_DATA.progress(skill, xp) -- [ElysiumSkills] own curve (Hunting is 1.3x)
		else
			l = D.levelForXp(xp)
			local a, z = D.xpForLevel(l), D.xpForLevel(l + 1)
			frac = l >= 99 and 1 or math.clamp((xp - a) / math.max(1, z - a), 0, 1)
		end
		b.lvl.Text = tostring(l)
		b.fill.Size = UDim2.fromScale(frac, 1)
]],
	},
	{ alt = {
		{ 'for _, a in ipairs({ "Gold", "MiningXP", "SmithingXP", "CharacterName" }) do\n',
			'local HUD_WATCH = { "Gold", "MiningXP", "SmithingXP", "CharacterName" }\nfor _, s in ipairs(HUD_SKILLS) do table.insert(HUD_WATCH, s .. "XP") end -- [ElysiumSkills]\nfor _, a in ipairs(HUD_WATCH) do\n' },
		{ 'for _, skill in ipairs(C.Skills.Order) do table.insert(watched, skill .. "XP") end\n',
			'for _, skill in ipairs(HUD_SKILLS) do table.insert(watched, skill .. "XP") end -- [ElysiumSkills]\n' },
	} },
	{ alt = {
		{ "Position = UDim2.new(1, -24, 0, 280), Size = UDim2.fromOffset(260, 20),",
			"Position = UDim2.new(1, -24, 0, 280 + HUD_EXTRA), Size = UDim2.fromOffset(260, 20)," },
		{ "Position = UDim2.new(1, -24, 0, 214 + 34 * #C.Skills.Order), Size",
			"Position = UDim2.new(1, -24, 0, 214 + 34 * #HUD_SKILLS), Size" },
	} },
	{ alt = {
		{ "{ Position = UDim2.new(1, -24, 0, 236), TextTransparency = 1 }",
			"{ Position = UDim2.new(1, -24, 0, 236 + HUD_EXTRA), TextTransparency = 1 }" },
		{ "{ Position = UDim2.new(1, -24, 0, 170 + 34 * #C.Skills.Order), TextTransparency = 1 }",
			"{ Position = UDim2.new(1, -24, 0, 170 + 34 * #HUD_SKILLS), TextTransparency = 1 }" },
	} },
})

return table.concat(report, "\n")
