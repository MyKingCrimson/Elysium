-- Elysium: Ringbearers — weapon data (shared by server and client)
-- Put this ModuleScript in ReplicatedStorage, named "WeaponData".
--
-- One entry per weapon. A weapon has ONE fixed moveset (ReplicatedStorage.
-- Movesets): how it attacks, blocks and parries, with frame data per move.
-- Two weapons of the same class can fight completely differently (Spear /
-- Qiang / Hoplite, Sword / Rapier / Katana / Sabre ...).
--
--   Class      carry and size class: dagger | sword | greatsword | spear | axe | greataxe | staff | mace | dual | fists
--   Carry      which carry pose set the movement layer uses (Locomotion.Carry)
--   Moveset    id in Movesets
--   Model      ReplicatedStorage.Weapons.<Model>: a "Grip" PrimaryPart at the hand, blade or head along its +Y
--   TwoHanded, LeftHand = { min, max }   where the left hand may hold the shaft, studs from the right hand
--   OffHand    { Model, Kind = "shield" | "weapon" | "sheath" }   carried on the left arm / hand / hip
--   Reach, Butt  studs from the grip to the tip and to the other end
--   EdgeMode   "double" | "single" | "blunt" | "point"; Edge = edge direction in grip space
--   GripRoll   degrees the weapon is turned in the fist so the true edge faces down the knuckles
--   ParryBonus frames added to the parry window (quick weapons +, heavy ones -)
--   Damage, Poise ...   base numbers (not tuned in the animation pass)
--   Tag        skill scaling split (SkillConfig)
--
-- Movesets.fill() adds the old-style Light / Heavy / Finisher / ParryWindow /
-- Chain fields from the moveset's frame data, so older scripts keep working.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MOVESETS = require(ReplicatedStorage:WaitForChild("Movesets"))

local X = Vector3.new(1, 0, 0) -- imported meshes: edges along the grip's X, turned 90 in the fist
local Z = Vector3.new(0, 0, -1) -- part-built models: true edge along the grip's -Z

local W = {
	Order = { "Dagger", "Sword", "Spear", "Greataxe" },
	-- every weapon, for menus, the admin tools and the tests
	All = { "Dagger", "Karambit", "Sword", "Rapier", "Longsword", "Katana", "Sabre", "Gladius", "Greatsword",
		"Spear", "Qiang", "Hoplite", "Bo", "Greataxe", "Battleaxe", "VikingAxe", "Mace", "Kali", "TwinBlades",
		"Twinsun", "Moonglaive" },

	Dagger = { Name = "Dagger", Class = "dagger", Carry = "dagger", Moveset = "KnifeFighting", Model = "Dagger",
		Reach = 1.4, Butt = 0.62, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 18, ParryBonus = 2,
		Damage = 5, Poise = 7, HeavyDamage = 13, HeavyPoise = 25, HeavyCost = 12, FinisherPoise = 15, Stun = 0.6, Tag = { DEX = 100 } },
	Karambit = { Name = "Karambit", Class = "dagger", Carry = "dagger", Moveset = "Silat", Model = "Karambit",
		Reach = 1.0, Butt = 0.66, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 18, ParryBonus = 2,
		Damage = 5, Poise = 7, HeavyDamage = 13, HeavyPoise = 25, HeavyCost = 12, FinisherPoise = 15, Stun = 0.6, Tag = { DEX = 100 } },

	Sword = { Name = "Arming Sword", Class = "sword", Carry = "sword", Moveset = "Liechtenauer", Model = "Sword",
		Reach = 3.45, Butt = 1.01, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 16, ParryBonus = 0,
		Damage = 8, Poise = 12, HeavyDamage = 18, HeavyPoise = 40, HeavyCost = 15, FinisherPoise = 20, Stun = 0.65, Tag = { STR = 50, DEX = 50 } },
	Rapier = { Name = "Rapier", Class = "sword", Carry = "sword", Moveset = "Rapier", Model = "Rapier",
		Reach = 4.0, Butt = 0.55, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 17, ParryBonus = 2,
		Damage = 7, Poise = 9, HeavyDamage = 17, HeavyPoise = 30, HeavyCost = 14, FinisherPoise = 16, Stun = 0.6, Tag = { DEX = 100 } },
	Longsword = { Name = "Longsword", Class = "greatsword", Carry = "greatsword", Moveset = "Longsword", Model = "Longsword",
		TwoHanded = true, LeftHand = { -0.85, -0.4 },
		Reach = 4.2, Butt = 1.0, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 15, ParryBonus = 0,
		Damage = 10, Poise = 15, HeavyDamage = 22, HeavyPoise = 48, HeavyCost = 17, FinisherPoise = 24, Stun = 0.65, Tag = { STR = 50, DEX = 50 } },
	Katana = { Name = "Katana", Class = "sword", Carry = "sword", Moveset = "Katana", Model = "Katana",
		TwoHanded = true, LeftHand = { -0.7, -0.35 }, OffHand = { Model = "Saya", Kind = "sheath" },
		Reach = 3.6, Butt = 0.8, StrikeSide = { 0.03, -0.23 }, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 16.5, ParryBonus = 1,
		Damage = 9, Poise = 11, HeavyDamage = 20, HeavyPoise = 38, HeavyCost = 15, FinisherPoise = 18, Stun = 0.6, Tag = { DEX = 100 } },
	Sabre = { Name = "Cavalry Sabre", Class = "sword", Carry = "sword", Moveset = "Sabre", Model = "Sabre",
		Reach = 3.4, Butt = 0.5, StrikeSide = { 0.04, -0.42 }, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 16.5, ParryBonus = 1,
		Damage = 8, Poise = 11, HeavyDamage = 18, HeavyPoise = 36, HeavyCost = 15, FinisherPoise = 18, Stun = 0.6, Tag = { DEX = 100 } },
	Gladius = { Name = "Gladius and Scutum", Class = "sword", Carry = "shield", Moveset = "Gladius", Model = "Gladius",
		OffHand = { Model = "Scutum", Kind = "shield" },
		Reach = 2.4, Butt = 0.45, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 15, ParryBonus = 1,
		Damage = 7, Poise = 12, HeavyDamage = 16, HeavyPoise = 40, HeavyCost = 14, FinisherPoise = 20, Stun = 0.65, Tag = { STR = 50, DEX = 50 } },
	Greatsword = { Name = "Greatsword", Class = "greatsword", Carry = "greatsword", Moveset = "Greatsword", Model = "Greatsword",
		TwoHanded = true, LeftHand = { -1.15, -0.45 },
		Reach = 5.2, Butt = 1.4, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 12.5, ParryBonus = -2,
		Damage = 14, Poise = 26, HeavyDamage = 30, HeavyPoise = 68, HeavyCost = 20, FinisherPoise = 36, Stun = 0.75, Tag = { STR = 100 } },

	Spear = { Name = "Infantry Spear", Class = "spear", Carry = "spear", Moveset = "InfantrySpear", Model = "Spear",
		TwoHanded = true, LeftHand = { 0.6, 2.6 },
		Reach = 5.1, Butt = 3.5, StrikeFrom = 0.75, EdgeMode = "point", Edge = X, GripRoll = 90, WalkSpeed = 16, ParryBonus = -1,
		Damage = 8, Poise = 10, HeavyDamage = 18, HeavyPoise = 35, HeavyCost = 15, FinisherPoise = 20, Stun = 0.65, Tag = { DEX = 100 } },
	Qiang = { Name = "Qiang", Class = "spear", Carry = "spear", Moveset = "Qiang", Model = "Qiang",
		TwoHanded = true, LeftHand = { 0.6, 2.8 },
		Reach = 5.8, Butt = 3.0, StrikeFrom = 0.3, EdgeMode = "point", Edge = Z, WalkSpeed = 16, ParryBonus = 1,
		Damage = 8, Poise = 10, HeavyDamage = 18, HeavyPoise = 35, HeavyCost = 15, FinisherPoise = 20, Stun = 0.65, Tag = { DEX = 100 } },
	Hoplite = { Name = "Dory and Aspis", Class = "spear", Carry = "shield", Moveset = "Hoplite", Model = "Dory",
		OffHand = { Model = "Aspis", Kind = "shield" },
		Reach = 4.4, Butt = 2.8, StrikeFrom = 0.7, EdgeMode = "point", Edge = Z, WalkSpeed = 15, ParryBonus = 0,
		Damage = 8, Poise = 12, HeavyDamage = 18, HeavyPoise = 38, HeavyCost = 15, FinisherPoise = 22, Stun = 0.65, Tag = { DEX = 100 } },
	Bo = { Name = "Bo Staff", Class = "staff", Carry = "staff", Moveset = "Bo", Model = "Bo",
		TwoHanded = true, LeftHand = { 0.9, 2.4 },
		Reach = 3.2, Butt = 3.2, StrikeFrom = 0.3, EdgeMode = "blunt", Edge = Z, WalkSpeed = 16.5, ParryBonus = 1,
		Damage = 7, Poise = 12, HeavyDamage = 16, HeavyPoise = 36, HeavyCost = 14, FinisherPoise = 20, Stun = 0.65, Tag = { DEX = 100 } },

	Greataxe = { Name = "Dane Axe", Class = "greataxe", Carry = "greatsword", Moveset = "DaneAxe", Model = "Greataxe",
		TwoHanded = true, LeftHand = { -1.5, -0.6 },
		-- (the haft below the head strikes too: nobody is safe by standing nose to nose with the axe)
		Reach = 3.45, Butt = 2, StrikeFrom = 0.25, StrikeSide = { 0.6, 0.6 }, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 13, ParryBonus = -2,
		Damage = 13, Poise = 25, HeavyDamage = 28, HeavyPoise = 65, HeavyCost = 20, FinisherPoise = 35, Stun = 0.75, Tag = { STR = 100 } },
	Battleaxe = { Name = "Battleaxe", Class = "greataxe", Carry = "greatsword", Moveset = "Berserker", Model = "Greataxe",
		TwoHanded = true, LeftHand = { -1.5, -0.6 },
		Reach = 3.45, Butt = 2, StrikeFrom = 0.25, StrikeSide = { 0.1, 0.1 }, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 13, ParryBonus = -2,
		Damage = 13, Poise = 25, HeavyDamage = 28, HeavyPoise = 65, HeavyCost = 20, FinisherPoise = 35, Stun = 0.75, Tag = { STR = 100 } },
	VikingAxe = { Name = "Bearded Axe and Shield", Class = "axe", Carry = "shield", Moveset = "VikingAxe", Model = "BeardedAxe",
		OffHand = { Model = "RoundShield", Kind = "shield" },
		Reach = 2.0, Butt = 0.6, StrikeFrom = 0.6, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 15.5, ParryBonus = 0,
		Damage = 9, Poise = 15, HeavyDamage = 20, HeavyPoise = 45, HeavyCost = 16, FinisherPoise = 24, Stun = 0.65, Tag = { STR = 100 } },
	Mace = { Name = "Flanged Mace", Class = "mace", Carry = "sword", Moveset = "Mace", Model = "Mace",
		Reach = 2.4, Butt = 0.5, StrikeFrom = 0.7, EdgeMode = "blunt", Edge = Z, WalkSpeed = 15, ParryBonus = -1,
		Damage = 9, Poise = 18, HeavyDamage = 20, HeavyPoise = 55, HeavyCost = 16, FinisherPoise = 30, Stun = 0.7, Tag = { STR = 100 } },

	Kali = { Name = "Kali Sticks", Class = "dual", Carry = "dual", Moveset = "Kali", Model = "KaliStick",
		OffHand = { Model = "KaliStick", Kind = "weapon" },
		Reach = 2.0, Butt = 0.4, EdgeMode = "blunt", Edge = Z, WalkSpeed = 17.5, ParryBonus = 2,
		Damage = 5, Poise = 9, HeavyDamage = 13, HeavyPoise = 28, HeavyCost = 12, FinisherPoise = 16, Stun = 0.55, Tag = { DEX = 100 } },
	TwinBlades = { Name = "Twin Willow Blades", Class = "dual", Carry = "dual", Moveset = "TwinBlades", Model = "WillowBlade",
		OffHand = { Model = "WillowBlade", Kind = "weapon" },
		Reach = 2.7, Butt = 0.95, EdgeMode = "double", Edge = X, GripRoll = 90, WalkSpeed = 17.5, ParryBonus = 1,
		Damage = 6, Poise = 8, HeavyDamage = 15, HeavyPoise = 28, HeavyCost = 13, FinisherPoise = 16, Stun = 0.55, Tag = { DEX = 100 } },

	-- Iconic weapons (placeholders: names, lore and models are open questions)
	Twinsun = { Name = "Twinsun Cleaver", Class = "greatsword", Carry = "greatsword", Moveset = "Twinsun", Model = "Twinsun", Iconic = true,
		TwoHanded = true, LeftHand = { -1.15, -0.45 },
		Reach = 5.4, Butt = 1.4, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 12.5, ParryBonus = -1,
		TrailColor = Color3.fromRGB(255, 196, 96),
		Damage = 15, Poise = 28, HeavyDamage = 32, HeavyPoise = 70, HeavyCost = 20, FinisherPoise = 38, Stun = 0.75, Tag = { STR = 70, MAG = 30 } },
	Moonglaive = { Name = "Moonphase Glaive", Class = "spear", Carry = "spear", Moveset = "Moonglaive", Model = "Moonglaive", Iconic = true,
		TwoHanded = true, LeftHand = { 0.7, 2.4 },
		Reach = 5.6, Butt = 2.6, StrikeFrom = 0.3, EdgeMode = "single", Edge = X, GripRoll = 90, WalkSpeed = 15, ParryBonus = 0,
		TrailColor = Color3.fromRGB(176, 204, 255),
		Damage = 11, Poise = 16, HeavyDamage = 24, HeavyPoise = 50, HeavyCost = 18, FinisherPoise = 26, Stun = 0.65, Tag = { DEX = 60, MAG = 40 } },

	-- Bare hands. Only characters proficient in the fist style can holster
	-- their weapon and fight with these (GameServer checks the proficiency).
	-- Not in Order, so the number keys and the training dummy skip it. The
	-- moveset is the fist style the character picked (FightingStyles).
	Fists = { Name = "Fists", Class = "fists", Carry = "none", Moveset = "Pugilism", NoModel = true,
		Reach = 0.4, Butt = 0, EdgeMode = "blunt", Edge = Z, WalkSpeed = 17, ParryBonus = 2,
		Damage = 4, Poise = 8, HeavyDamage = 11, HeavyPoise = 22, HeavyCost = 10, FinisherPoise = 14, Stun = 0.55, Tag = { STR = 60, DEX = 40 } },

	-- [ElysiumKeeper] The long arms of the FieldKeeper. Creature: nobody can hold it, it is no item and in no list. No moveset:
	-- its motion is KeeperMotion, its hits KeeperAttacks. Numbers are a first proposal, not tuned in a fight.
	KeeperTendrils = { Name = "Long arms", Class = "creature", Carry = "none", NoModel = true, Creature = true, Id = "KeeperTendrils",
		Reach = 3.3, Butt = 0, EdgeMode = "blunt", Edge = Z, WalkSpeed = 8, ParryBonus = 0, Chain = 1, Tag = {},
		Damage = 11, Poise = 16, HeavyDamage = 20, HeavyPoise = 45, Stun = 0.65,
		Attacks = {
			Lash = { kind = "light", damage = 11, poise = 16, stun = 0.65 }, -- straight out
			Sweep = { kind = "light", damage = 9, poise = 20, stun = 0.65 }, -- round at hip height
			Embrace = { kind = "heavy", damage = 20, poise = 45, stun = 0.75, knockback = 30, armor = true }, -- both arms; light blows do not stop it
		} },
}

for name, def in pairs(W) do
	if type(def) == "table" and def.Moveset then
		def.Id = name
		def.TwoHanded = def.TwoHanded or false
		MOVESETS.fill(def)
	end
end

return W
