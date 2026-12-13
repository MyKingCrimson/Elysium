-- Elysium: Ringbearers — fighting styles (shared)
-- Put this ModuleScript in ReplicatedStorage, named "FightingStyles".
--
-- A fighting style is a different way to fight with the same weapon: its own
-- guard and relaxed stance, its own combo and heavy, and small timing
-- differences. Every weapon has a base style (the moves from WeaponAnims)
-- and can have more. Styles are learned like proficiencies ("Style:<id>",
-- see StyleService) and picked per weapon in the Fighting Styles menu (K).
-- Fist styles also need the Fist proficiency, like bare hands always do.
--
-- Data format (angles as in WeaponAnims: degrees, parent space):
--   id, weapon, name, origin (what it is modelled on), desc, rarity
--   base = true          uses the weapon's own WeaponAnims moves
--   Guard, Idle          stance poses
--   Chain                light combo length (the last hit is the finisher)
--   Light/Heavy/Finisher partial overrides of the WeaponData attack tables:
--                        Anim lists, Windup, Recovery, Range, Cone ...
--   Swings               new swings, registered into WeaponAnims.Swings.
--                        Each: wind/hit/follow poses, lunge, finisher,
--                        zone ("head"|"high"|"mid"|"low", where it lands: LimbData)
--
-- resolve(weapon, styleId) returns a WeaponData-shaped table with the style's
-- overrides merged in; the server swings with it and the client animates it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims"))

local F = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
F.CFG = {
	ProficiencyPrefix = "Style:", -- c.proficiencies["Style:Destreza"] = true
	StudioUnlocksAll = true, -- in Studio every style can be picked, for testing
	Attribute = "FightStyle", -- character attribute: style of the held weapon
}

F.Styles = {
	---------------------------------------------------------------- DAGGER
	{ id = "KnifeFighting", weapon = "Dagger", base = true, rarity = "common",
		name = "Knife Fighting", origin = "Fiore's dagger plays and street knife work",
		desc = "Low crouch, a live left hand that checks, short thrusts and a push kick to break away." },
	{ id = "Silat", weapon = "Dagger", rarity = "rare",
		name = "Reverse Grip", origin = "Pencak silat and kerambit reverse-grip fighting",
		desc = "The blade rides along the forearm, point down. Hooking slashes, hammer-fist stabs, elbows that cut, and a side kick to finish.",
		Chain = 5,
		Guard = { RS = { 35, 0, 12 }, RE = { 95, 0, 0 }, RW = { -185, 0, 0 }, LS = { 60, 0, 10 }, LE = { 80, 0, 0 },
			W = { -10, 20, 0 }, R = { 0, -25, 0 }, RH = { 10, 0, 0 }, LH = { 22, 0, 0 }, RK = { -30, 0, 0 }, LK = { -28, 0, 0 }, N = { 6, -10, 0 } },
		Idle = { RS = { 4, 0, 8 }, RE = { 30, 0, 0 }, RW = { -175, 0, 0 }, LS = { 4, 0, -6 }, LE = { 15, 0, 0 }, W = { 2, 4, 0 } },
		Light = { Windup = 0.19, Recovery = 0.15, Range = 4.8, Cone = 0.4, Anim = { "Silat1", "Silat2", "Silat3", "Silat4", "SilatKick" } },
		Finisher = { Windup = 0.32, Range = 5.5, Knockback = 40, Lift = 12 },
		Heavy = { Windup = 0.48, Anim = { "SilatHeavy" } },
		Swings = {
			-- 1 hammer-fist stab: the fist comes down, the point drives into the collarbone
			Silat1 = { lunge = 7, zone = "high",
				wind = { RS = { 150, 0, 20 }, RE = { 40, 0, 0 }, RW = { -185, 0, 0 }, LS = { 70, 0, 10 }, LE = { 40, 0, 0 }, W = { 6, -15, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
				hit = { RS = { 70, 0, -5 }, RE = { 15, 0, 0 }, RW = { -185, 0, 0 }, LS = { 35, 0, -10 }, LE = { 95, 0, 0 }, W = { -18, 12, 0 }, RH = { 25, 0, 0 }, RK = { -32, 0, 0 } },
				follow = { RS = { 55, 0, -10 }, RE = { 15, 0, 0 }, RW = { -185, 0, 0 }, LS = { 35, 0, -10 }, LE = { 95, 0, 0 }, W = { -22, 14, 0 }, RH = { 25, 0, 0 }, RK = { -32, 0, 0 } } },
			-- 2 hooking slash: the blade rakes across the body from right to left
			Silat2 = { lunge = 6, zone = "mid",
				wind = { RS = { 80, 0, 75 }, RE = { 55, 0, 0 }, RW = { -185, 0, 0 }, LS = { 55, 0, 15 }, LE = { 75, 0, 0 }, W = { -6, -30, 0 }, RK = { -28, 0, 0 } },
				hit = { RS = { 85, 0, -45 }, RE = { 25, 0, 0 }, RW = { -185, 0, 0 }, LS = { 40, 0, -15 }, LE = { 90, 0, 0 }, W = { -10, 32, 0 } },
				follow = { RS = { 80, 0, -70 }, RE = { 30, 0, 0 }, RW = { -185, 0, 0 }, LS = { 40, 0, -15 }, LE = { 90, 0, 0 }, W = { -12, 40, 0 } } },
			-- 3 the return: a backhand rip along the same line
			Silat3 = { lunge = 6, zone = "mid",
				wind = { RS = { 85, 0, -65 }, RE = { 35, 0, 0 }, RW = { -185, 0, 0 }, LS = { 50, 0, 10 }, LE = { 80, 0, 0 }, W = { -8, 38, 0 } },
				hit = { RS = { 80, 0, 60 }, RE = { 20, 0, 0 }, RW = { -185, 0, 0 }, LS = { 45, 0, -10 }, LE = { 85, 0, 0 }, W = { -10, -30, 0 }, LH = { 20, 0, 0 }, LK = { -25, 0, 0 } },
				follow = { RS = { 75, 0, 80 }, RE = { 25, 0, 0 }, RW = { -185, 0, 0 }, LS = { 45, 0, -10 }, LE = { 85, 0, 0 }, W = { -10, -38, 0 }, LH = { 20, 0, 0 }, LK = { -25, 0, 0 } } },
			-- 4 elbow strike, the reversed blade trailing behind it
			Silat4 = { lunge = 8, zone = "head",
				wind = { RS = { 60, 0, 60 }, RE = { 140, 0, 0 }, RW = { -185, 0, 0 }, LS = { 60, 0, 10 }, LE = { 70, 0, 0 }, W = { -4, -35, 0 }, RK = { -30, 0, 0 } },
				hit = { RS = { 95, 0, -35 }, RE = { 145, 0, 0 }, RW = { -185, 0, 0 }, LS = { 30, 0, -20 }, LE = { 100, 0, 0 }, W = { -12, 38, 0 }, RH = { 22, 0, 0 } },
				follow = { RS = { 95, 0, -50 }, RE = { 145, 0, 0 }, RW = { -185, 0, 0 }, LS = { 30, 0, -20 }, LE = { 100, 0, 0 }, W = { -14, 45, 0 }, RH = { 22, 0, 0 } } },
			-- 5 FINISHER: chambered side kick (tendangan samping) to the ribs
			SilatKick = { lunge = 4, finisher = true, zone = "mid",
				wind = { R = { 0, -60, 0 }, RH = { 75, 0, 20 }, RK = { -120, 0, 0 }, LK = { -20, 0, 0 }, W = { 10, 20, 0 }, RS = { 40, 0, 20 }, RE = { 100, 0, 0 }, RW = { -185, 0, 0 }, LS = { 60, 0, 10 }, LE = { 80, 0, 0 } },
				hit = { R = { 0, -75, 8 }, RH = { 80, 0, 55 }, RK = { -5, 0, 0 }, LK = { -12, 0, 0 }, W = { 18, 25, -10 }, RS = { 30, 0, 30 }, RE = { 95, 0, 0 }, RW = { -185, 0, 0 }, LS = { 40, 0, -25 }, LE = { 70, 0, 0 } },
				follow = { R = { 0, -72, 8 }, RH = { 75, 0, 50 }, RK = { -15, 0, 0 }, LK = { -12, 0, 0 }, W = { 16, 25, -8 }, RS = { 30, 0, 30 }, RE = { 95, 0, 0 }, RW = { -185, 0, 0 }, LS = { 40, 0, -25 }, LE = { 70, 0, 0 } } },
			-- HEAVY: the left hand traps the arm, then a dropping two-step stab
			SilatHeavy = { lunge = 16, zone = "high",
				wind = { RS = { 165, 0, 10 }, RE = { 50, 0, 0 }, RW = { -185, 0, 0 }, LS = { 90, 0, 5 }, LE = { 5, 0, 0 }, W = { 12, -25, 0 }, RK = { -15, 0, 0 } },
				hit = { RS = { 55, 0, 0 }, RE = { 10, 0, 0 }, RW = { -185, 0, 0 }, LS = { 30, 0, -10 }, LE = { 110, 0, 0 }, W = { -28, 18, 0 }, R = { -10, 0, 0 }, RH = { 45, 0, 0 }, RK = { -50, 0, 0 }, LH = { -25, 0, 0 }, LK = { -30, 0, 0 } },
				follow = { RS = { 40, 0, 0 }, RE = { 10, 0, 0 }, RW = { -185, 0, 0 }, LS = { 25, 0, -10 }, LE = { 115, 0, 0 }, W = { -32, 20, 0 }, R = { -10, 0, 0 }, RH = { 45, 0, 0 }, RK = { -50, 0, 0 }, LH = { -25, 0, 0 }, LK = { -30, 0, 0 } } },
		} },

	----------------------------------------------------------------- SWORD
	{ id = "Liechtenauer", weapon = "Sword", base = true, rarity = "common",
		name = "Kunst des Fechtens", origin = "The German school of Liechtenauer",
		desc = "Vom Tag over the shoulder, the four master cuts, a pommel strike and the wrath cut." },
	{ id = "Destreza", weapon = "Sword", rarity = "rare",
		name = "Destreza", origin = "La Verdadera Destreza, the Spanish true art",
		desc = "Upright, arm straight, the point always on the face. Quick wrist cuts and thrusts from a long line, a shove with the off hand, and a deep lunge.",
		Guard = { RS = { 88, 0, 4 }, RE = { 0, 0, 0 }, RW = { -84, 0, 0 }, LS = { -10, 0, -25 }, LE = { 70, 0, 0 },
			W = { 4, 15, 0 }, R = { 0, -25, 0 }, RH = { 8, 0, 0 }, LH = { -6, 0, 0 }, RK = { -4, 0, 0 }, LK = { -6, 0, 0 }, N = { -4, 10, 0 } },
		Idle = { RS = { 6, 0, 10 }, RE = { 10, 0, 0 }, RW = { -95, 0, 0 }, LS = { -15, 0, -20 }, LE = { 75, 0, 0 }, W = { 3, 0, 0 } },
		Light = { Windup = 0.31, Recovery = 0.24, Range = 8, Cone = 0.6, Anim = { "Destreza1", "Destreza2", "Destreza3", "DestrezaShove" } },
		Finisher = { Windup = 0.4, Range = 5.5, Cone = 0.4 },
		Heavy = { Windup = 0.7, Range = 10, Cone = 0.7, Anim = { "DestrezaHeavy" } },
		Swings = {
			-- 1 estocada: a straight thrust off the extended arm
			Destreza1 = { lunge = 11, zone = "high",
				wind = { RS = { 80, 0, 10 }, RE = { 35, 0, 0 }, RW = { -110, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { 6, 20, 0 }, R = { 0, -25, 0 } },
				hit = { RS = { 92, 0, 0 }, RE = { 0, 0, 0 }, RW = { -90, 0, 0 }, LS = { -30, 0, -30 }, LE = { 40, 0, 0 }, W = { -8, 25, 0 }, R = { 0, -30, 0 }, RH = { 30, 0, 0 }, RK = { -25, 0, 0 }, LH = { -15, 0, 0 } },
				follow = { RS = { 94, 0, 0 }, RE = { 0, 0, 0 }, RW = { -92, 0, 0 }, LS = { -32, 0, -30 }, LE = { 40, 0, 0 }, W = { -10, 26, 0 }, R = { 0, -30, 0 }, RH = { 30, 0, 0 }, RK = { -25, 0, 0 }, LH = { -15, 0, 0 } } },
			-- 2 tajo: a short cut from the wrist, down and across
			Destreza2 = { lunge = 7, zone = "high",
				wind = { RS = { 115, 0, 20 }, RE = { 10, 0, 0 }, RW = { -40, 0, 0 }, LS = { -10, 0, -25 }, LE = { 70, 0, 0 }, W = { 6, 10, 0 }, R = { 0, -20, 0 } },
				hit = { RS = { 80, 0, -20 }, RE = { 0, 0, 0 }, RW = { -95, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { -4, 25, 0 }, R = { 0, -25, 0 }, RH = { 15, 0, 0 } },
				follow = { RS = { 75, 0, -30 }, RE = { 0, 0, 0 }, RW = { -100, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { -6, 30, 0 }, R = { 0, -25, 0 }, RH = { 15, 0, 0 } } },
			-- 3 revés: the rising back cut, stepping round on the circle
			Destreza3 = { lunge = 7, zone = "mid",
				wind = { RS = { 70, 0, -45 }, RE = { 15, 0, 0 }, RW = { -110, 0, 0 }, LS = { -10, 0, -25 }, LE = { 70, 0, 0 }, W = { 0, 35, 0 }, R = { 0, -10, 0 }, LK = { -15, 0, 0 } },
				hit = { RS = { 100, 0, 35 }, RE = { 0, 0, 0 }, RW = { -70, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { 0, -10, 0 }, R = { 0, -40, 0 } },
				follow = { RS = { 110, 0, 45 }, RE = { 5, 0, 0 }, RW = { -65, 0, 0 }, LS = { -15, 0, -25 }, LE = { 70, 0, 0 }, W = { 2, -16, 0 }, R = { 0, -42, 0 } } },
			-- 4 FINISHER: the sword draws back and the off hand shoves the chest
			DestrezaShove = { lunge = 15, finisher = true, zone = "mid",
				wind = { RS = { 40, 0, 20 }, RE = { 100, 0, 0 }, RW = { -70, 0, 0 }, LS = { 40, 0, 10 }, LE = { 110, 0, 0 }, W = { 0, -20, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
				hit = { RS = { 30, 0, 25 }, RE = { 110, 0, 0 }, RW = { -60, 0, 0 }, LS = { 90, 0, 0 }, LE = { 5, 0, 0 }, W = { -12, -30, 0 }, R = { -6, 0, 0 }, LH = { 30, 0, 0 }, LK = { -25, 0, 0 } },
				follow = { RS = { 30, 0, 25 }, RE = { 110, 0, 0 }, RW = { -60, 0, 0 }, LS = { 94, 0, 0 }, LE = { 0, 0, 0 }, W = { -14, -34, 0 }, R = { -6, 0, 0 }, LH = { 30, 0, 0 }, LK = { -25, 0, 0 } } },
			-- HEAVY: estocada de puño, the deep lunge with the back leg straight
			DestrezaHeavy = { lunge = 24, zone = "mid",
				wind = { RS = { 70, 0, 15 }, RE = { 70, 0, 0 }, RW = { -130, 0, 0 }, LS = { 20, 0, -30 }, LE = { 60, 0, 0 }, W = { 10, 25, 0 }, R = { 0, -20, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
				hit = { RS = { 95, 0, 0 }, RE = { 0, 0, 0 }, RW = { -95, 0, 0 }, LS = { -40, 0, -35 }, LE = { 5, 0, 0 }, W = { -22, 25, 0 }, R = { -12, -30, 0 }, RH = { 55, 0, 0 }, RK = { -60, 0, 0 }, LH = { -40, 0, 0 } },
				follow = { RS = { 96, 0, 0 }, RE = { 0, 0, 0 }, RW = { -96, 0, 0 }, LS = { -42, 0, -35 }, LE = { 5, 0, 0 }, W = { -25, 26, 0 }, R = { -12, -30, 0 }, RH = { 55, 0, 0 }, RK = { -60, 0, 0 }, LH = { -40, 0, 0 } } },
		} },

	----------------------------------------------------------------- SPEAR
	{ id = "InfantrySpear", weapon = "Spear", base = true, rarity = "common",
		name = "Infantry Spear", origin = "Shield-wall and pike drill",
		desc = "Bladed stance, rear hand at the hip, jabs that slide through the front hand, a shaft beat and a long lunge." },
	{ id = "SpinningStaff", weapon = "Spear", rarity = "rare",
		name = "Spinning Staff", origin = "Chinese spear (qiang) and staff forms",
		desc = "The point circles to open a line, the butt comes round as often as the blade, overhead smashes and a spinning sweep at the legs.",
		Guard = { RS = { 25, 10, -20 }, RE = { 50, 0, 0 }, RW = { -45, 25, 0 },
			W = { -4, 10, 0 }, R = { 0, -30, 0 }, LH = { 25, 0, 0 }, RH = { -15, 0, 0 }, LK = { -30, 0, 0 }, RK = { -25, 0, 0 } },
		Light = { Windup = 0.36, Recovery = 0.28, Range = 9.5, Cone = 0.55, Anim = { "Staff1", "Staff2", "Staff3", "StaffSweep" } },
		Finisher = { Windup = 0.5, Range = 8, Cone = 0.1, Knockback = 40, Lift = 22 },
		Heavy = { Windup = 0.85, Range = 10, Cone = 0.5, Anim = { "StaffHeavy" } },
		Swings = {
			-- 1 lan-na-zha: the point circles the opponent's weapon, then thrusts
			Staff1 = { lunge = 10, zone = "mid",
				wind = { RS = { 10, 10, -25 }, RE = { 60, 0, 0 }, RW = { -30, 45, 0 }, W = { 0, -5, 0 }, R = { 0, -30, 0 }, LH = { 22, 0, 0 }, LK = { -30, 0, 0 }, RK = { -25, 0, 0 } },
				hit = { RS = { 50, 15, -20 }, RE = { 0, 0, 0 }, RW = { -50, 10, 0 }, W = { -12, 18, 0 }, R = { 0, -30, 0 }, LH = { 35, 0, 0 }, LK = { -30, 0, 0 }, RH = { -15, 0, 0 } },
				follow = { RS = { 55, 15, -20 }, RE = { 0, 0, 0 }, RW = { -55, 10, 0 }, W = { -14, 20, 0 }, R = { 0, -30, 0 }, LH = { 35, 0, 0 }, LK = { -30, 0, 0 }, RH = { -15, 0, 0 } } },
			-- 2 the butt end swings up from below into the jaw
			Staff2 = { lunge = 8, zone = "head",
				wind = { RS = { -25, 0, 10 }, RE = { 80, 0, 0 }, RW = { 40, 0, 0 }, W = { -6, -40, 0 }, R = { 0, -10, 0 }, LK = { -30, 0, 0 }, RK = { -30, 0, 0 } },
				hit = { RS = { 40, 0, -40 }, RE = { 70, 0, 0 }, RW = { 70, 0, 0 }, W = { 4, 35, 0 }, R = { 0, 10, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } },
				follow = { RS = { 50, 0, -50 }, RE = { 65, 0, 0 }, RW = { 75, 0, 0 }, W = { 6, 42, 0 }, R = { 0, 12, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } } },
			-- 3 pi: the shaft whips overhead and smashes down
			Staff3 = { lunge = 9, zone = "high",
				wind = { RS = { 160, 0, 15 }, RE = { 30, 0, 0 }, RW = { 10, 0, 0 }, W = { 12, -10, 0 }, R = { 0, -15, 0 }, LK = { -10, 0, 0 } },
				hit = { RS = { 75, 0, -5 }, RE = { 5, 0, 0 }, RW = { -65, 0, 0 }, W = { -22, 10, 0 }, R = { -6, -25, 0 }, LH = { 35, 0, 0 }, LK = { -40, 0, 0 }, RK = { -30, 0, 0 } },
				follow = { RS = { 65, 0, -5 }, RE = { 5, 0, 0 }, RW = { -70, 0, 0 }, W = { -26, 12, 0 }, R = { -6, -25, 0 }, LH = { 35, 0, 0 }, LK = { -40, 0, 0 }, RK = { -30, 0, 0 } } },
			-- 4 FINISHER: sao, a low spinning sweep through the legs
			StaffSweep = { lunge = 5, finisher = true, zone = "low",
				wind = { RS = { 30, 0, 80 }, RE = { 20, 0, 0 }, RW = { -70, 0, 0 }, W = { -10, -45, 0 }, R = { 0, 110, 0 }, RH = { 30, 0, 0 }, LH = { 30, 0, 0 }, RK = { -50, 0, 0 }, LK = { -55, 0, 0 } },
				hit = { RS = { 40, 0, -50 }, RE = { 0, 0, 0 }, RW = { -95, 0, 0 }, W = { -18, 40, 0 }, R = { -4, -40, 0 }, RH = { 40, 0, 0 }, LH = { 20, 0, 0 }, RK = { -65, 0, 0 }, LK = { -45, 0, 0 } },
				follow = { RS = { 35, 0, -70 }, RE = { 0, 0, 0 }, RW = { -95, 0, 0 }, W = { -18, 50, 0 }, R = { -4, -60, 0 }, RH = { 40, 0, 0 }, LH = { 20, 0, 0 }, RK = { -65, 0, 0 }, LK = { -45, 0, 0 } } },
			-- HEAVY: a leaping overhead slam, both feet leaving the ground
			StaffHeavy = { lunge = 18, zone = "high",
				wind = { RS = { 170, 0, 5 }, RE = { 20, 0, 0 }, RW = { 25, 0, 0 }, W = { 18, 0, 0 }, R = { 6, -10, 0 }, RH = { 50, 0, 0 }, RK = { -90, 0, 0 }, LH = { 20, 0, 0 }, LK = { -60, 0, 0 } },
				hit = { RS = { 70, 0, 0 }, RE = { 0, 0, 0 }, RW = { -75, 0, 0 }, W = { -30, 5, 0 }, R = { -10, -20, 0 }, RH = { 55, 0, 0 }, RK = { -70, 0, 0 }, LH = { -20, 0, 0 }, LK = { -30, 0, 0 } },
				follow = { RS = { 62, 0, 0 }, RE = { 0, 0, 0 }, RW = { -80, 0, 0 }, W = { -34, 5, 0 }, R = { -10, -20, 0 }, RH = { 55, 0, 0 }, RK = { -70, 0, 0 }, LH = { -20, 0, 0 }, LK = { -30, 0, 0 } } },
		} },

	-------------------------------------------------------------- GREATAXE
	{ id = "DaneAxe", weapon = "Greataxe", base = true, rarity = "common",
		name = "Dane Axe", origin = "Viking-age two-handed axe",
		desc = "Carried on the shoulder, figure-eight diagonal cuts, a horizontal sweep, a haft jab and an overhead split." },
	{ id = "Berserker", weapon = "Greataxe", rarity = "rare",
		name = "Berserker", origin = "The ulfhednar, wolf-coated frenzy fighters of the sagas",
		desc = "Hunched and wild, the axe low in both hands. Rising cuts, a spinning sweep, an overhead chop and a shoulder charge that bowls the enemy over.",
		Guard = { RS = { 10, 0, -10 }, RE = { 60, 0, 0 }, RW = { -50, -20, 0 },
			W = { -18, -15, 0 }, R = { -4, 10, 0 }, RH = { 25, 0, 0 }, LH = { 15, 0, 0 }, RK = { -35, 0, 0 }, LK = { -30, 0, 0 }, N = { 12, 0, 0 } },
		Idle = { RS = { -5, 0, 12 }, RE = { 15, 0, 0 }, RW = { -95, 0, 0 }, LS = { 0, 0, -10 }, LE = { 25, 0, 0 }, W = { -6, -4, 0 }, N = { 6, 0, 0 } },
		Light = { Windup = 0.55, Recovery = 0.55, Anim = { "Berserk1", "Berserk2", "Berserk3", "BerserkCharge" } },
		Finisher = { Windup = 0.55, Range = 6, Cone = 0.4, Knockback = 55, Lift = 16 },
		Heavy = { Windup = 1.0, Recovery = 0.9, Cone = 0.0, Anim = { "BerserkHeavy" } },
		Swings = {
			-- 1 a rising diagonal from the low left
			Berserk1 = { lunge = 9, zone = "mid",
				wind = { RS = { -20, 0, -30 }, RE = { 40, 0, 0 }, RW = { -60, 0, 0 }, W = { -20, 40, 0 }, R = { 0, 15, 0 }, RK = { -40, 0, 0 }, LK = { -35, 0, 0 } },
				hit = { RS = { 120, 0, 40 }, RE = { 10, 0, 0 }, RW = { -30, 0, 0 }, W = { 5, -35, 0 }, R = { 0, -15, 0 }, RH = { 15, 0, 0 } },
				follow = { RS = { 145, 0, 50 }, RE = { 15, 0, 0 }, RW = { -20, 0, 0 }, W = { 10, -45, 0 }, R = { 0, -20, 0 }, RH = { 15, 0, 0 } } },
			-- 2 the whole body spins and the axe follows, flat
			Berserk2 = { lunge = 7, zone = "mid",
				wind = { RS = { 85, 0, 95 }, RE = { 30, 0, 0 }, RW = { -70, 0, 0 }, W = { -10, -50, 0 }, R = { 0, -70, 0 }, RK = { -30, 0, 0 }, LK = { -30, 0, 0 } },
				hit = { RS = { 85, 0, -40 }, RE = { 0, 0, 0 }, RW = { -85, 0, 0 }, W = { -10, 45, 0 }, R = { 0, 40, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } },
				follow = { RS = { 80, 0, -65 }, RE = { 0, 0, 0 }, RW = { -85, 0, 0 }, W = { -12, 55, 0 }, R = { 0, 55, 0 }, RK = { -25, 0, 0 }, LK = { -25, 0, 0 } } },
			-- 3 an overhead chop with a roar, bending at the hips
			Berserk3 = { lunge = 8, zone = "high",
				wind = { RS = { 175, 0, 10 }, RE = { 50, 0, 0 }, RW = { 20, 0, 0 }, W = { 18, -5, 0 }, N = { -15, 0, 0 } },
				hit = { RS = { 70, 0, -10 }, RE = { 0, 0, 0 }, RW = { -55, 0, 0 }, W = { -35, 8, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -15, 0, 0 }, N = { 10, 0, 0 } },
				follow = { RS = { 55, 0, -10 }, RE = { 0, 0, 0 }, RW = { -60, 0, 0 }, W = { -40, 10, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -15, 0, 0 }, N = { 12, 0, 0 } } },
			-- 4 FINISHER: shoulder charge, the haft held across the body like a bar
			BerserkCharge = { lunge = 22, finisher = true, zone = "mid",
				wind = { RS = { 20, 0, -45 }, RE = { 100, 0, 0 }, RW = { -20, -40, 0 }, W = { -10, -45, 0 }, R = { 0, -20, 0 }, RK = { -40, 0, 0 }, LK = { -40, 0, 0 } },
				hit = { RS = { 35, 0, -50 }, RE = { 95, 0, 0 }, RW = { -20, -40, 0 }, W = { -30, -55, 0 }, R = { -12, 10, 0 }, RH = { 45, 0, 0 }, RK = { -40, 0, 0 }, LH = { -25, 0, 0 } },
				follow = { RS = { 35, 0, -50 }, RE = { 95, 0, 0 }, RW = { -20, -40, 0 }, W = { -32, -58, 0 }, R = { -12, 10, 0 }, RH = { 45, 0, 0 }, RK = { -40, 0, 0 }, LH = { -25, 0, 0 } } },
			-- HEAVY: a wind-up that coils all the way round, then a full turning cleave
			BerserkHeavy = { lunge = 14, zone = "high",
				wind = { RS = { 120, 0, 110 }, RE = { 40, 0, 0 }, RW = { -20, 0, 0 }, W = { 10, -60, 0 }, R = { 0, -110, 0 }, RK = { -30, 0, 0 }, LK = { -20, 0, 0 } },
				hit = { RS = { 60, 0, -50 }, RE = { 0, 0, 0 }, RW = { -70, 0, 0 }, W = { -25, 50, 0 }, R = { -6, 60, 0 }, RH = { 35, 0, 0 }, RK = { -40, 0, 0 }, LH = { -20, 0, 0 } },
				follow = { RS = { 45, 0, -70 }, RE = { 0, 0, 0 }, RW = { -75, 0, 0 }, W = { -28, 60, 0 }, R = { -6, 75, 0 }, RH = { 35, 0, 0 }, RK = { -40, 0, 0 }, LH = { -20, 0, 0 } } },
		} },

	----------------------------------------------------------------- FISTS
	{ id = "Pugilism", weapon = "Fists", base = true, rarity = "common",
		name = "Pugilism", origin = "Bare-knuckle prize fighting",
		desc = "A high guard with the fists by the chin: jab, cross, lead hook, a two-hand shove and a crouching uppercut." },
	{ id = "Brawler", weapon = "Fists", rarity = "uncommon",
		name = "Tavern Brawler", origin = "Harbour taverns and back-alley scraps",
		desc = "Hands low and loose. Wild haymakers, a hook to the gut, a headbutt, an overhand to finish and a bull-rush tackle.",
		Guard = { RS = { 30, 0, 10 }, RE = { 80, 0, 0 }, RW = { 0, 0, 0 }, LS = { 35, 0, -8 }, LE = { 75, 0, 0 },
			W = { -10, 10, 0 }, R = { 0, -10, 0 }, RH = { 10, 0, 0 }, LH = { 15, 0, 0 }, RK = { -18, 0, 0 }, LK = { -18, 0, 0 }, N = { 8, 0, 0 } },
		Light = { Windup = 0.22, Recovery = 0.18, Anim = { "Brawl1", "Brawl2", "Brawl3", "BrawlOverhand" } },
		Finisher = { Windup = 0.32, Knockback = 42, Lift = 18 },
		Heavy = { Windup = 0.5, Range = 6, Anim = { "BrawlTackle" } },
		Swings = {
			-- 1 right haymaker, swung wide from the shoulder
			Brawl1 = { lunge = 7, zone = "head",
				wind = { RS = { 70, 0, 85 }, RE = { 70, 0, 0 }, LS = { 40, 0, -8 }, LE = { 90, 0, 0 }, W = { -4, -38, 0 }, RK = { -20, 0, 0 } },
				hit = { RS = { 85, 0, -25 }, RE = { 55, 0, 0 }, LS = { 30, 0, -10 }, LE = { 90, 0, 0 }, W = { -12, 35, 0 }, RH = { 20, 0, 0 } },
				follow = { RS = { 80, 0, -50 }, RE = { 50, 0, 0 }, LS = { 30, 0, -10 }, LE = { 90, 0, 0 }, W = { -14, 45, 0 }, RH = { 20, 0, 0 } } },
			-- 2 left hook dug into the gut
			Brawl2 = { lunge = 6, zone = "mid",
				wind = { RS = { 35, 0, 10 }, RE = { 90, 0, 0 }, LS = { 30, 0, -55 }, LE = { 95, 0, 0 }, W = { -10, 32, 0 }, LK = { -25, 0, 0 }, RK = { -25, 0, 0 } },
				hit = { RS = { 40, 0, 10 }, RE = { 95, 0, 0 }, LS = { 60, 0, 25 }, LE = { 95, 0, 0 }, W = { -18, -30, 0 }, LK = { -28, 0, 0 }, RK = { -28, 0, 0 } },
				follow = { RS = { 40, 0, 10 }, RE = { 95, 0, 0 }, LS = { 62, 0, 35 }, LE = { 95, 0, 0 }, W = { -20, -38, 0 }, LK = { -28, 0, 0 }, RK = { -28, 0, 0 } } },
			-- 3 grab the collar with both hands and drive the forehead in
			Brawl3 = { lunge = 8, zone = "head",
				wind = { RS = { 75, 0, -10 }, RE = { 60, 0, 0 }, LS = { 75, 0, 10 }, LE = { 60, 0, 0 }, W = { 14, 0, 0 }, N = { -25, 0, 0 } },
				hit = { RS = { 70, 0, -15 }, RE = { 85, 0, 0 }, LS = { 70, 0, 15 }, LE = { 85, 0, 0 }, W = { -28, 0, 0 }, N = { 25, 0, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } },
				follow = { RS = { 68, 0, -15 }, RE = { 88, 0, 0 }, LS = { 68, 0, 15 }, LE = { 88, 0, 0 }, W = { -30, 0, 0 }, N = { 28, 0, 0 }, RH = { 20, 0, 0 }, RK = { -20, 0, 0 } } },
			-- 4 FINISHER: a looping overhand right, all the weight behind it
			BrawlOverhand = { lunge = 14, finisher = true, zone = "head",
				wind = { RS = { 150, 0, 60 }, RE = { 80, 0, 0 }, LS = { 50, 0, -10 }, LE = { 80, 0, 0 }, W = { 12, -35, 0 }, R = { 0, 10, 0 }, RK = { -15, 0, 0 } },
				hit = { RS = { 80, 0, -20 }, RE = { 20, 0, 0 }, LS = { 20, 0, -20 }, LE = { 60, 0, 0 }, W = { -25, 35, 0 }, R = { -8, -10, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -15, 0, 0 } },
				follow = { RS = { 65, 0, -35 }, RE = { 20, 0, 0 }, LS = { 20, 0, -20 }, LE = { 60, 0, 0 }, W = { -30, 42, 0 }, R = { -8, -10, 0 }, RH = { 35, 0, 0 }, RK = { -35, 0, 0 }, LH = { -15, 0, 0 } } },
			-- HEAVY: the bull rush, head down, arms wrapping the waist
			BrawlTackle = { lunge = 24, zone = "mid",
				wind = { RS = { 20, 0, 30 }, RE = { 60, 0, 0 }, LS = { 20, 0, -30 }, LE = { 60, 0, 0 }, W = { -15, 0, 0 }, R = { 0, 0, 0 }, RK = { -50, 0, 0 }, LK = { -50, 0, 0 }, RH = { 35, 0, 0 }, LH = { 35, 0, 0 } },
				hit = { RS = { 80, 0, -40 }, RE = { 70, 0, 0 }, LS = { 80, 0, 40 }, LE = { 70, 0, 0 }, W = { -40, 0, 0 }, R = { -18, 0, 0 }, RH = { 50, 0, 0 }, RK = { -40, 0, 0 }, LH = { -30, 0, 0 }, N = { -20, 0, 0 } },
				follow = { RS = { 82, 0, -45 }, RE = { 75, 0, 0 }, LS = { 82, 0, 45 }, LE = { 75, 0, 0 }, W = { -42, 0, 0 }, R = { -18, 0, 0 }, RH = { 50, 0, 0 }, RK = { -40, 0, 0 }, LH = { -30, 0, 0 }, N = { -20, 0, 0 } } },
		} },
	{ id = "EightLimbs", weapon = "Fists", rarity = "rare",
		name = "Eight Limbs", origin = "Muay Thai: fists, elbows, knees and shins",
		desc = "A tall stance with long open hands. Elbows, a clinch knee, a low kick to the legs, a spinning back elbow and a teep to finish; the heavy is a flying knee.",
		Chain = 5,
		Guard = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, RW = { 10, 0, 0 }, LS = { 70, 0, 5 }, LE = { 80, 0, 0 },
			W = { 4, 10, 0 }, R = { 0, -15, 0 }, LH = { 8, 0, 0 }, RH = { -5, 0, 0 }, LK = { -6, 0, 0 }, RK = { -10, 0, 0 }, N = { -4, 0, 0 } },
		Light = { Windup = 0.2, Recovery = 0.16, Range = 4.8, Anim = { "Muay1", "Muay2", "Muay3", "Muay4", "MuayTeep" } },
		Finisher = { Windup = 0.3, Range = 5.8, Knockback = 44, Lift = 12 },
		Heavy = { Windup = 0.5, Range = 6, Anim = { "MuayFlyingKnee" } },
		Swings = {
			-- 1 lead horizontal elbow
			Muay1 = { lunge = 6, zone = "head",
				wind = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, LS = { 90, 0, -60 }, LE = { 145, 0, 0 }, W = { 0, 30, 0 } },
				hit = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, LS = { 95, 0, 35 }, LE = { 150, 0, 0 }, W = { -6, -30, 0 }, LH = { 15, 0, 0 } },
				follow = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, LS = { 95, 0, 45 }, LE = { 150, 0, 0 }, W = { -8, -38, 0 }, LH = { 15, 0, 0 } } },
			-- 2 hands clinch the neck, the rear knee drives up
			Muay2 = { lunge = 6, zone = "mid",
				wind = { RS = { 100, 0, -10 }, RE = { 70, 0, 0 }, LS = { 100, 0, 10 }, LE = { 70, 0, 0 }, W = { 10, 0, 0 }, RH = { -25, 0, 0 }, RK = { -40, 0, 0 } },
				hit = { RS = { 90, 0, -15 }, RE = { 95, 0, 0 }, LS = { 90, 0, 15 }, LE = { 95, 0, 0 }, W = { 14, 0, 0 }, R = { 8, 0, 0 }, RH = { 105, 0, 0 }, RK = { -130, 0, 0 }, LK = { -5, 0, 0 } },
				follow = { RS = { 88, 0, -15 }, RE = { 98, 0, 0 }, LS = { 88, 0, 15 }, LE = { 98, 0, 0 }, W = { 15, 0, 0 }, R = { 8, 0, 0 }, RH = { 100, 0, 0 }, RK = { -130, 0, 0 }, LK = { -5, 0, 0 } } },
			-- 3 rear low kick: the shin turns over into the thigh
			Muay3 = { lunge = 4, zone = "low",
				wind = { RS = { -20, 0, 20 }, RE = { 30, 0, 0 }, LS = { 75, 0, 5 }, LE = { 85, 0, 0 }, W = { 0, -25, 0 }, R = { 0, 20, 0 }, RH = { -20, 0, 10 }, RK = { -30, 0, 0 } },
				hit = { RS = { -40, 0, 35 }, RE = { 20, 0, 0 }, LS = { 75, 0, 5 }, LE = { 85, 0, 0 }, W = { 8, 15, 0 }, R = { 0, -70, 6 }, RH = { 40, 0, 60 }, RK = { -5, 0, 0 }, LK = { -10, 0, 0 } },
				follow = { RS = { -45, 0, 40 }, RE = { 20, 0, 0 }, LS = { 75, 0, 5 }, LE = { 85, 0, 0 }, W = { 8, 18, 0 }, R = { 0, -85, 6 }, RH = { 35, 0, 55 }, RK = { -10, 0, 0 }, LK = { -10, 0, 0 } } },
			-- 4 spinning back elbow
			Muay4 = { lunge = 8, zone = "head",
				wind = { RS = { 90, 0, -60 }, RE = { 140, 0, 0 }, LS = { 70, 0, 5 }, LE = { 80, 0, 0 }, W = { 0, -30, 0 }, R = { 0, 120, 0 } },
				hit = { RS = { 95, 0, 50 }, RE = { 150, 0, 0 }, LS = { 60, 0, 10 }, LE = { 90, 0, 0 }, W = { -6, -20, 0 }, R = { 0, -20, 0 }, RH = { 15, 0, 0 } },
				follow = { RS = { 95, 0, 65 }, RE = { 150, 0, 0 }, LS = { 60, 0, 10 }, LE = { 90, 0, 0 }, W = { -8, -26, 0 }, R = { 0, -30, 0 }, RH = { 15, 0, 0 } } },
			-- 5 FINISHER: teep, the push kick to the belly
			MuayTeep = { lunge = 3, finisher = true, zone = "mid",
				wind = { RS = { 60, 0, -5 }, RE = { 100, 0, 0 }, LS = { 70, 0, 5 }, LE = { 80, 0, 0 }, W = { 10, 0, 0 }, RH = { 85, 0, 0 }, RK = { -120, 0, 0 }, LK = { -15, 0, 0 } },
				hit = { RS = { 20, 0, 20 }, RE = { 60, 0, 0 }, LS = { 75, 0, 5 }, LE = { 80, 0, 0 }, W = { 22, 0, 0 }, R = { 10, 0, 0 }, RH = { 92, 0, 0 }, RK = { -4, 0, 0 }, LK = { -10, 0, 0 } },
				follow = { RS = { 20, 0, 20 }, RE = { 60, 0, 0 }, LS = { 75, 0, 5 }, LE = { 80, 0, 0 }, W = { 20, 0, 0 }, R = { 9, 0, 0 }, RH = { 85, 0, 0 }, RK = { -15, 0, 0 }, LK = { -10, 0, 0 } } },
			-- HEAVY: khao loi, the flying knee
			MuayFlyingKnee = { lunge = 20, zone = "head",
				wind = { RS = { 30, 0, 20 }, RE = { 60, 0, 0 }, LS = { 30, 0, -20 }, LE = { 60, 0, 0 }, W = { -10, 0, 0 }, RH = { 20, 0, 0 }, LH = { 20, 0, 0 }, RK = { -50, 0, 0 }, LK = { -50, 0, 0 } },
				hit = { RS = { 150, 0, -10 }, RE = { 60, 0, 0 }, LS = { 150, 0, 10 }, LE = { 60, 0, 0 }, W = { 18, 0, 0 }, R = { 6, 0, 0 }, RH = { 115, 0, 0 }, RK = { -140, 0, 0 }, LH = { -20, 0, 0 }, LK = { -40, 0, 0 } },
				follow = { RS = { 140, 0, -10 }, RE = { 70, 0, 0 }, LS = { 140, 0, 10 }, LE = { 70, 0, 0 }, W = { 16, 0, 0 }, R = { 5, 0, 0 }, RH = { 105, 0, 0 }, RK = { -135, 0, 0 }, LH = { -20, 0, 0 }, LK = { -40, 0, 0 } } },
		} },
}

---------------------------------------------------------------------------
-- Index and registration
---------------------------------------------------------------------------
F.ById = {}
F.ByWeapon = {} -- [weapon] = { styles in menu order }
F.BaseOf = {} -- [weapon] = base style id
local zones = {}
for _, s in ipairs(F.Styles) do
	F.ById[s.id] = s
	F.ByWeapon[s.weapon] = F.ByWeapon[s.weapon] or {}
	table.insert(F.ByWeapon[s.weapon], s)
	if s.base then F.BaseOf[s.weapon] = s.id end
	for name, swing in pairs(s.Swings or {}) do
		ANIM.Swings[name] = ANIM.Swings[name] or swing
		if swing.zone then zones[name] = swing.zone end
	end
end
F.WeaponOrder = { "Dagger", "Sword", "Spear", "Greataxe", "Fists" }

-- Height zone of a swing name (LimbData uses it to pick the region hit).
function F.zoneOf(swingName)
	return zones[swingName]
end

local cache = {}
-- A WeaponData-shaped table for this weapon in this style.
function F.resolve(weaponName, styleId)
	local base = WEAPONS[weaponName]
	local s = styleId and F.ById[styleId]
	if not base or not s or s.base or s.weapon ~= weaponName then return base end
	local key = weaponName .. "@" .. s.id
	if cache[key] then return cache[key] end
	local out = table.clone(base)
	out.Chain = s.Chain or base.Chain
	out.Style = s.id
	for _, kind in ipairs({ "Light", "Heavy", "Finisher" }) do
		if base[kind] then
			local t = table.clone(base[kind])
			for k, v in pairs(s[kind] or {}) do t[k] = v end
			out[kind] = t
		end
	end
	cache[key] = out
	return out
end

-- The style a character is fighting in with this weapon (nil = base).
function F.styleOf(char, weaponName)
	local id = char and char:GetAttribute(F.CFG.Attribute)
	local s = id and F.ById[id]
	if s and s.weapon == weaponName then return s end
	return nil
end

-- Guard or Idle pose for a character's weapon, honouring its style.
function F.pose(kind, weaponName, char)
	local s = F.styleOf(char, weaponName)
	if s and s[kind] then return s[kind] end
	return ANIM[kind] and ANIM[kind][weaponName]
end

-- Can this proficiency list use the style? (StyleService checks on the server)
function F.knows(proficiencies, styleId, isStudio)
	local s = F.ById[styleId]
	if not s then return false end
	if s.weapon == "Fists" and not (proficiencies and proficiencies.Fist) then return false end
	if s.base then return true end
	if isStudio and F.CFG.StudioUnlocksAll then return true end
	return proficiencies ~= nil and proficiencies[F.CFG.ProficiencyPrefix .. styleId] == true
end

return F
