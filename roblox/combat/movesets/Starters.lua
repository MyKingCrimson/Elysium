-- Elysium: Ringbearers — movesets of the first eight weapons
-- Child of ReplicatedStorage.Movesets. The light chains, finishers and heavies
-- are the swings that already existed (WeaponAnims.Swings), now with frame
-- data, a block, a parry, a sprint attack and a jump attack each.
-- The four former "rare styles" are now the fixed movesets of their own
-- weapons: Karambit (reverse grip), Rapier, Qiang and Battleaxe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims"))
local T = require(ReplicatedStorage:WaitForChild("Tech"))

local function L(name, type_, f, extra)
	return T.legacy(ANIM.Swings[name], name, type_, f, extra)
end
local LAND = { RH = { 38, 0, 0 }, RK = { -58, 0, 0 }, LH = { 26, 0, 0 }, LK = { -52, 0, 0 } }

local sets = {}

---------------------------------------------------------------------- DAGGER
table.insert(sets, {
	id = "KnifeFighting", name = "Knife Fighting", origin = "Fiore's dagger plays and street knife work",
	desc = "Low crouch, a live left hand that checks, short thrusts and slashes, a push kick to break away.",
	Guard = ANIM.Guard.Dagger, Idle = ANIM.Idle.Dagger,
	-- blade upright before the face, the left hand stacked behind it
	Block = { RS = { 68, 0, -16 }, RE = { 104, 0, 0 }, RW = { -62, 0, 0 }, LS = { 62, 0, 12 }, LE = { 102, 0, 0 },
		W = { -8, 6, 0 }, RH = { 12, 0, 0 }, LH = { 18, 0, 0 }, RK = { -22, 0, 0 }, LK = { -24, 0, 0 } },
	-- the left hand slaps the blow aside while the knife flicks out
	Parry = T.parry(
		{ RS = { 60, 0, 28 }, RE = { 70, 0, 0 }, RW = { -50, 0, 0 }, LS = { 80, 0, 38 }, LE = { 55, 0, 0 }, W = { -6, -22, 0 }, RK = { -22, 0, 0 }, LK = { -24, 0, 0 } },
		{ RS = { 30, 0, 20 }, RE = { 80, 0, 0 }, RW = { -60, 0, 0 }, LS = { 55, 0, 10 }, LE = { 70, 0, 0 }, W = { -8, -6, 0 }, RK = { -20, 0, 0 }, LK = { -22, 0, 0 } }),
	Light = {
		L("Dagger1", "thrust", { 10, 3, 12 }, { zone = "mid" }),
		L("Dagger2", "slash", { 10, 3, 12 }, { zone = "mid" }),
		L("Dagger3", "slash", { 10, 4, 13 }),
		L("Dagger4", "slash", { 11, 3, 14 }), -- fendente: a descending cut that ends on the point
		L("DaggerKick", "strike", { 15, 4, 30 }, { src = "RFoot", knockback = { 38, 16 } }),
	},
	Heavy = L("DaggerHeavy", "thrust", { 22, 4, 24 }, { zone = "mid", armor = true }),
	-- a running slash that carries past the target
	Sprint = T.move("DaggerSprint", "sprint", "slash", { 12, 4, 18 },
		T.cut(95, 80, 80, -45, { e0 = 70, tw = 36, lean = 20, step = "deep", off = "low" }), { lunge = 5, zone = "mid" }),
	-- a plunging ice-pick stab, both knees landing bent
	Air = T.move("DaggerAir", "air", "thrust", { 10, 6, 18 },
		T.airborne(T.thrust(165, 75, { e0 = 55, aim0 = -70, aim = -70, lean = 24, step = "none", off = "check" }), LAND), { zone = "high" }),
})

table.insert(sets, {
	id = "Silat", name = "Reverse Grip", origin = "Pencak silat and kerambit reverse-grip fighting",
	desc = "The claw rides along the forearm, point down. Hooking slashes, hammer-fist stabs, an elbow that cuts and a side kick.",
	Guard = { RS = { 35, 0, 12 }, RE = { 95, 0, 0 }, RW = { -185, 0, 0 }, LS = { 60, 0, 10 }, LE = { 80, 0, 0 },
		W = { -10, 20, 0 }, R = { 0, -25, 0 }, RH = { 10, 0, 0 }, LH = { 22, 0, 0 }, RK = { -30, 0, 0 }, LK = { -28, 0, 0 }, N = { 6, -10, 0 } },
	Idle = { RS = { 4, 0, 8 }, RE = { 30, 0, 0 }, RW = { -175, 0, 0 }, LS = { 4, 0, -6 }, LE = { 15, 0, 0 }, W = { 2, 4, 0 } },
	-- forearms crossed high, the blade lying along the outer arm
	Block = { RS = { 75, 0, -28 }, RE = { 110, 0, 0 }, RW = { -185, 0, 0 }, LS = { 70, 0, 26 }, LE = { 112, 0, 0 },
		W = { -8, 10, 0 }, R = { 0, -15, 0 }, RK = { -30, 0, 0 }, LK = { -28, 0, 0 } },
	Parry = T.parry(
		{ RS = { 85, 0, 30 }, RE = { 95, 0, 0 }, RW = { -185, 0, 0 }, LS = { 60, 0, 30 }, LE = { 70, 0, 0 }, W = { -6, -26, 0 }, R = { 0, -20, 0 }, RK = { -30, 0, 0 }, LK = { -28, 0, 0 } },
		{ RS = { 50, 0, 18 }, RE = { 95, 0, 0 }, RW = { -185, 0, 0 }, LS = { 60, 0, 12 }, LE = { 78, 0, 0 }, W = { -8, 0, 0 }, R = { 0, -22, 0 }, RK = { -30, 0, 0 }, LK = { -28, 0, 0 } }),
	Light = {
		L("Silat1", "thrust", { 10, 3, 12 }),
		L("Silat2", "slash", { 10, 3, 12 }),
		L("Silat3", "slash", { 10, 3, 13 }),
		L("Silat4", "strike", { 11, 3, 14 }, { src = "RElbow" }),
		L("SilatKick", "strike", { 15, 4, 31 }, { src = "RFoot", knockback = { 40, 12 }, plant = { at = 0.6 },
			post = { { at = 0.17, pose = ANIM.Swings.SilatKick.follow }, { at = 0.36, pose = ANIM.Swings.SilatKick.wind } } }),
	},
	Heavy = L("SilatHeavy", "thrust", { 22, 5, 25 }, { armor = true }),
	-- a low running rip across the thigh
	Sprint = T.move("SilatSprint", "sprint", "slash", { 12, 4, 18 },
		T.cut(70, 85, 55, -50, { e0 = 60, e1 = 25, tw = 38, lean = 26, step = "low", off = "check",
			wind = { RW = { -185, 0, 0 } }, hit = { RW = { -185, 0, 0 } }, follow = { RW = { -185, 0, 0 } } }), { lunge = 5, zone = "low" }),
	Air = T.move("SilatAir", "air", "thrust", { 10, 6, 18 },
		T.airborne(T.cut(160, 15, 60, -5, { e0 = 45, e1 = 12, tw = 10, lean = 26, step = "none", off = "check",
			wind = { RW = { -185, 0, 0 } }, hit = { RW = { -185, 0, 0 } }, follow = { RW = { -185, 0, 0 } } }), LAND), { zone = "high" }),
})

----------------------------------------------------------------------- SWORD
table.insert(sets, {
	id = "Liechtenauer", name = "Kunst des Fechtens", origin = "The German school of Liechtenauer, with the one-handed arming sword",
	desc = "Vom Tag over the shoulder, Oberhau, Unterhau and Mittelhau, a pommel strike and the wrath cut.",
	Guard = ANIM.Guard.Sword, Idle = ANIM.Idle.Sword,
	-- the blade upright in front of the body, the off hand braced behind the flat
	Block = { RS = { 42, 0, -26 }, RE = { 62, 0, 0 }, RW = { -14, 0, 0 }, LS = { 48, 0, 16 }, LE = { 72, 0, 0 },
		W = { 2, 8, 0 }, R = { 0, 10, 0 }, RH = { 14, 0, 0 }, LH = { -8, 0, 0 }, RK = { -14, 0, 0 }, LK = { -16, 0, 0 } },
	-- a hard beat out to the right with the strong of the blade
	Parry = T.parry(
		{ RS = { 72, 0, 32 }, RE = { 48, 0, 0 }, RW = { -30, 0, 0 }, LS = { 20, 0, -22 }, LE = { 45, 0, 0 }, W = { 2, -20, 0 }, R = { 0, 12, 0 }, RH = { 14, 0, 0 }, RK = { -14, 0, 0 }, LK = { -16, 0, 0 } },
		{ RS = { 50, 0, 20 }, RE = { 70, 0, 0 }, RW = { -20, 0, 0 }, LS = { 20, 0, -18 }, LE = { 40, 0, 0 }, W = { 0, -6, 0 }, R = { 0, 14, 0 }, RK = { -12, 0, 0 }, LK = { -14, 0, 0 } }),
	Light = {
		L("Sword1", "slash", { 12, 4, 15 }, { zone = "high" }),
		L("Sword2", "slash", { 12, 4, 15 }, { zone = "mid" }),
		L("Sword3", "slash", { 13, 4, 16 }, { zone = "mid" }),
		L("SwordShove", "strike", { 16, 5, 34 }, { src = "RFist", zone = "head", knockback = { 42, 18 } }),
	},
	Heavy = L("SwordHeavy", "slash", { 26, 5, 28 }, { zone = "high", armor = true, charge = { max = 40, bonus = 0.4 } }),
	-- a running thrust, the whole arm behind the point
	Sprint = T.move("SwordSprint", "sprint", "thrust", { 13, 5, 20 },
		T.thrust(20, 88, { e0 = 95, tw = 26, lean = 22, step = "deep", off = "back" }), { lunge = 6, zone = "mid" }),
	-- both hands on the hilt, a falling cut straight down
	Air = T.move("SwordAir", "air", "slash", { 11, 7, 20 },
		T.airborne(T.cut(170, 10, 55, -5, { e0 = 60, tw = 8, lean = 26, step = "none", off = "guard", aim = -10 }), LAND), { zone = "head" }),
})

table.insert(sets, {
	id = "Rapier", name = "Rapier Fencing", origin = "Italian rapier (Capo Ferro's lunge) with the wrist cuts of the Spanish Destreza",
	desc = "Upright, arm long, the point always on the face. Snapping thrusts and wrist cuts, a long finishing thrust, and the deep lunge.",
	Guard = { RS = { 88, 0, 4 }, RE = { 0, 0, 0 }, RW = { -84, 0, 0 }, LS = { -10, 0, -25 }, LE = { 70, 0, 0 },
		W = { 4, 15, 0 }, R = { 0, -25, 0 }, RH = { 8, 0, 0 }, LH = { -6, 0, 0 }, RK = { -4, 0, 0 }, LK = { -6, 0, 0 }, N = { -4, 10, 0 } },
	Idle = { RS = { 6, 0, 10 }, RE = { 10, 0, 0 }, RW = { -95, 0, 0 }, LS = { -15, 0, -20 }, LE = { 75, 0, 0 }, W = { 3, 0, 0 } },
	-- terza: hilt low and forward, the point high, body side-on behind it
	Block = { RS = { 58, 0, -10 }, RE = { 35, 0, 0 }, RW = { -40, 0, 0 }, LS = { -12, 0, -28 }, LE = { 72, 0, 0 },
		W = { 4, 18, 0 }, R = { 0, -32, 0 }, RH = { 10, 0, 0 }, LH = { -8, 0, 0 }, RK = { -10, 0, 0 }, LK = { -12, 0, 0 } },
	-- a small circular parry: the hilt rolls out, the point barely leaves the line
	Parry = T.parry(
		{ RS = { 76, 0, 24 }, RE = { 18, 0, 0 }, RW = { -58, 12, 0 }, LS = { -12, 0, -28 }, LE = { 72, 0, 0 }, W = { 4, 4, 0 }, R = { 0, -28, 0 }, RK = { -8, 0, 0 }, LK = { -10, 0, 0 } },
		{ RS = { 82, 0, 10 }, RE = { 8, 0, 0 }, RW = { -78, 0, 0 }, LS = { -10, 0, -25 }, LE = { 70, 0, 0 }, W = { 4, 12, 0 }, R = { 0, -26, 0 }, RK = { -6, 0, 0 }, LK = { -8, 0, 0 } }),
	ParryBonus = 2,
	Light = {
		L("Destreza1", "thrust", { 10, 3, 13 }),
		L("Destreza2", "slash", { 10, 3, 12 }),
		L("Destreza3", "slash", { 11, 4, 14 }),
		-- stoccata: the hand is drawn up beside the ear, then the whole body goes in behind the point
		T.move("DestrezaStoccata", "finisher", "thrust", { 18, 4, 36 },
			T.thrust(122, 92, { e0 = 76, aim0 = -8, aim = 0, z0 = 14, z = 0, tw = 26, lean0 = 8, lean = 18, step = "deep", off = "back",
				wind = { LS = { 70, 0, 4 }, LE = { 20, 0, 0 } } }), {
				lunge = 4, zone = "high", knockback = { 40, 14 },
				pre = { { at = 0.45, pose = { RS = { 74, 0, 18 }, RE = { 56, 0, 0 }, RW = { -128, 0, 0 }, W = { 6, -8, 0 }, R = { 0, -25, 0 }, LS = { 30, 0, -10 }, LE = { 50, 0, 0 } } } } }),
	},
	Heavy = L("DestrezaHeavy", "thrust", { 24, 5, 30 }, { armor = false, charge = { max = 30, bonus = 0.3 } }),
	-- the fleche: a running attack that throws the whole body down the line
	Sprint = T.move("RapierSprint", "sprint", "thrust", { 12, 5, 22 },
		T.thrust(40, 94, { e0 = 70, tw = 18, lean = 26, step = "deep", off = "back" }), { lunge = 7, zone = "high" }),
	Air = T.move("RapierAir", "air", "thrust", { 11, 6, 19 },
		T.airborne(T.thrust(120, 70, { e0 = 60, aim0 = -50, aim = -55, lean = 20, step = "none", off = "back" }), LAND), { zone = "high" }),
})

----------------------------------------------------------------------- SPEAR
table.insert(sets, {
	id = "InfantrySpear", name = "Infantry Spear", origin = "Shield-wall and pike drill",
	desc = "Bladed stance, rear hand at the hip, jabs that slide through the front hand, a shaft beat, a butt strike and a long lunge.",
	Guard = ANIM.Guard.Spear, Idle = ANIM.Idle.Spear,
	-- the shaft lifted across the body, point high
	Block = { RS = { 46, 20, -30 }, RE = { 66, 0, 0 }, RW = { -46, 40, 0 }, W = { 2, 8, 0 }, R = { 0, -35, 0 },
		LH = { 20, 0, 0 }, RH = { -12, 0, 0 }, LK = { -20, 0, 0 }, RK = { -14, 0, 0 } },
	-- the shaft beats across to the left
	Parry = T.parry(
		{ RS = { 52, 20, -48 }, RE = { 40, 0, 0 }, RW = { -42, 30, 0 }, W = { 0, 26, 0 }, R = { 0, -35, 0 }, LH = { 20, 0, 0 }, RH = { -12, 0, 0 }, LK = { -20, 0, 0 }, RK = { -14, 0, 0 } },
		{ RS = { 24, 20, -34 }, RE = { 45, 0, 0 }, RW = { -36, 18, 0 }, W = { 0, 10, 0 }, R = { 0, -35, 0 }, LH = { 20, 0, 0 }, RH = { -12, 0, 0 }, LK = { -18, 0, 0 }, RK = { -12, 0, 0 } }),
	Light = {
		L("Spear1", "thrust", { 12, 4, 15 }, { zone = "mid" }),
		L("Spear2", "thrust", { 13, 4, 16 }),
		L("Spear3", "blunt", { 13, 5, 16 }, { zone = "mid" }),
		L("SpearShove", "strike", { 17, 5, 36 }, { src = "Butt", knockback = { 45, 18 } }),
	},
	Heavy = L("SpearHeavy", "thrust", { 28, 6, 32 }, { armor = true, charge = { max = 40, bonus = 0.4 } }),
	-- the couched charge: spear locked under the arm, the run does the work
	Sprint = T.move("SpearSprint", "sprint", "thrust", { 14, 6, 22 },
		T.pole({ 0, 70, -62 }, { 30, 40, -66 }, { step = "deep", lean = 18, tw = 10 }), { lunge = 7, zone = "mid" }),
	-- a plunging thrust, point first
	Air = T.move("SpearAir", "air", "thrust", { 12, 8, 22 },
		T.airborne(T.pole({ 130, 50, -220 }, { 82, 10, -142 }, { step = "none", lean = 20 }), LAND), { zone = "high" }),
})

table.insert(sets, {
	id = "Qiang", name = "Qiang", origin = "Chinese spear (qiang): lan, na, zha and the flower spin",
	desc = "The point circles to open a line, the butt comes round as often as the blade; overhead smashes and a spinning sweep at the legs.",
	Guard = { RS = { 25, 10, -20 }, RE = { 50, 0, 0 }, RW = { -45, 25, 0 },
		W = { -4, 10, 0 }, R = { 0, -30, 0 }, LH = { 25, 0, 0 }, RH = { -15, 0, 0 }, LK = { -30, 0, 0 }, RK = { -25, 0, 0 } },
	Idle = ANIM.Idle.Spear,
	Block = { RS = { 58, 10, -24 }, RE = { 70, 0, 0 }, RW = { -52, 45, 0 }, W = { -2, 12, 0 }, R = { 0, -30, 0 },
		LH = { 25, 0, 0 }, RH = { -15, 0, 0 }, LK = { -32, 0, 0 }, RK = { -26, 0, 0 } },
	-- lan: the point draws a tight outward circle that carries the blow away
	Parry = T.parry(
		{ RS = { 40, 10, 6 }, RE = { 55, 0, 0 }, RW = { -30, 55, 0 }, W = { -4, -14, 0 }, R = { 0, -30, 0 }, LH = { 25, 0, 0 }, RH = { -15, 0, 0 }, LK = { -30, 0, 0 }, RK = { -25, 0, 0 } },
		{ RS = { 20, 10, -26 }, RE = { 55, 0, 0 }, RW = { -45, 15, 0 }, W = { -4, 12, 0 }, R = { 0, -30, 0 }, LH = { 25, 0, 0 }, RH = { -15, 0, 0 }, LK = { -30, 0, 0 }, RK = { -25, 0, 0 } }),
	ParryBonus = 1,
	Light = {
		L("Staff1", "thrust", { 11, 3, 14 }, {
			-- lan-na: the point circles the opposing weapon before it goes in
			pre = { { at = 0.45, pose = { RS = { 30, 10, -5 }, RE = { 55, 0, 0 }, RW = { -30, 50, 0 }, W = { -2, -8, 0 }, R = { 0, -30, 0 }, LH = { 22, 0, 0 }, LK = { -30, 0, 0 }, RK = { -25, 0, 0 } } } } }),
		L("Staff2", "blunt", { 12, 4, 15 }, { src = "Butt" }),
		L("Staff3", "blunt", { 13, 4, 16 }),
		L("StaffSweep", "blunt", { 18, 6, 38 }, { knockback = { 40, 22 }, knockdown = true }),
	},
	Heavy = L("StaffHeavy", "blunt", { 28, 6, 32 }, { armor = true }),
	Sprint = T.move("QiangSprint", "sprint", "thrust", { 13, 5, 20 },
		T.pole({ -15, 60, -42 }, { 55, 0, -52 }, { sy = 10, wy = 25, step = "deep", lean = 20, ry = -30 }), { lunge = 6.5, zone = "mid" }),
	Air = T.move("QiangAir", "air", "blunt", { 12, 8, 22 },
		T.airborne(T.pole({ 168, 20, 20 }, { 68, 0, -72 }, { sy = 0, wy = 0, z0 = 5, z = -5, step = "none", lean = 26, ry = -15 }), LAND), { zone = "head" }),
	-- wuhua, the flower: the spear wheels round the whole body, striking everything in reach
	Skill = T.move("QiangFlower", "skill", "blunt", { 20, 12, 30 },
		T.pole({ 60, 30, -60 }, { 70, 5, -78 }, { sy = 0, wy = 0, z0 = 70, z = -40, step = "wide", lean = 8, ry = 0, tw = 30 }),
		{ spin = 360, lunge = 1.5, zone = "mid", knockback = { 34, 12 }, cost = 25 }),
})

-------------------------------------------------------------------- GREATAXE
table.insert(sets, {
	id = "DaneAxe", name = "Dane Axe", origin = "Viking-age two-handed axe",
	desc = "Carried on the shoulder: figure-eight diagonal cuts, a horizontal sweep, a haft jab and an overhead split.",
	Guard = ANIM.Guard.Greataxe, Idle = ANIM.Idle.Greataxe,
	-- the haft held as a bar across the chest
	Block = { RS = { 36, 0, -34 }, RE = { 96, 0, 0 }, RW = { -40, -30, 0 }, W = { 2, -12, 0 },
		RH = { 10, 0, 0 }, LH = { 10, 0, 0 }, RK = { -18, 0, 0 }, LK = { -18, 0, 0 } },
	-- the haft punches up and out to knock the blow over the shoulder
	Parry = T.parry(
		{ RS = { 78, 0, -10 }, RE = { 84, 0, 0 }, RW = { -30, -20, 0 }, W = { 8, -6, 0 }, RH = { 10, 0, 0 }, LH = { 10, 0, 0 }, RK = { -18, 0, 0 }, LK = { -18, 0, 0 } },
		{ RS = { 40, 0, -30 }, RE = { 100, 0, 0 }, RW = { -25, -30, 0 }, W = { 2, -18, 0 }, RH = { 8, 0, 0 }, LH = { 8, 0, 0 }, RK = { -16, 0, 0 }, LK = { -16, 0, 0 } }),
	ParryBonus = -2,
	Light = {
		L("Axe1", "slash", { 14, 5, 17 }, { zone = "high", armor = true }),
		L("Axe2", "slash", { 14, 5, 17 }, { zone = "mid", armor = true }),
		L("Axe3", "slash", { 14, 6, 18 }, { zone = "low", armor = true }),
		L("AxeShove", "strike", { 19, 6, 40 }, { zone = "head", knockback = { 50, 20 } }),
	},
	Heavy = L("AxeHeavy", "slash", { 32, 7, 36 }, { zone = "high", armor = true, charge = { max = 45, bonus = 0.5 }, knockdown = true }),
	-- the run ends in a planted foot and a full-body sweep
	Sprint = T.move("AxeSprint", "sprint", "slash", { 16, 7, 26 },
		T.cut(80, 95, 82, -45, { e0 = 70, tw = 55, lean = 16, step = "deep", off = "two" }), { lunge = 5, zone = "mid", armor = true }),
	Air = T.move("AxeAir", "air", "slash", { 14, 9, 24 },
		T.airborne(T.cut(172, -10, 50, -12, { e0 = 70, tw = 6, lean0 = 20, lean = 36, step = "none", off = "two", aim = -15 }), LAND),
		{ zone = "head", armor = true, knockdown = true }),
})

table.insert(sets, {
	id = "Berserker", name = "Berserker", origin = "The ulfhednar, wolf-coated frenzy fighters of the sagas",
	desc = "Hunched and wild, the axe low in both hands. Rising cuts, a spinning sweep, an overhead chop and a shoulder charge.",
	Guard = { RS = { 10, 0, -10 }, RE = { 60, 0, 0 }, RW = { -50, -20, 0 },
		W = { -18, -15, 0 }, R = { -4, 10, 0 }, RH = { 25, 0, 0 }, LH = { 15, 0, 0 }, RK = { -35, 0, 0 }, LK = { -30, 0, 0 }, N = { 12, 0, 0 } },
	Idle = { RS = { -5, 0, 12 }, RE = { 15, 0, 0 }, RW = { -95, 0, 0 }, LS = { 0, 0, -10 }, LE = { 25, 0, 0 }, W = { -6, -4, 0 }, N = { 6, 0, 0 } },
	Block = { RS = { 30, 0, -30 }, RE = { 90, 0, 0 }, RW = { -30, -40, 0 }, W = { -14, -10, 0 }, R = { -4, 6, 0 },
		RH = { 25, 0, 0 }, LH = { 15, 0, 0 }, RK = { -36, 0, 0 }, LK = { -32, 0, 0 }, N = { 10, 0, 0 } },
	Parry = T.parry(
		{ RS = { 60, 0, 20 }, RE = { 70, 0, 0 }, RW = { -40, -10, 0 }, W = { -10, -30, 0 }, R = { -4, 0, 0 }, RH = { 25, 0, 0 }, LH = { 15, 0, 0 }, RK = { -36, 0, 0 }, LK = { -32, 0, 0 } },
		{ RS = { 25, 0, 0 }, RE = { 70, 0, 0 }, RW = { -50, -20, 0 }, W = { -16, -20, 0 }, R = { -4, 8, 0 }, RH = { 25, 0, 0 }, LH = { 15, 0, 0 }, RK = { -35, 0, 0 }, LK = { -30, 0, 0 } }),
	ParryBonus = -2,
	Light = {
		L("Berserk1", "slash", { 13, 5, 17 }, { armor = true }),
		L("Berserk2", "slash", { 14, 6, 18 }, { armor = true }),
		L("Berserk3", "slash", { 14, 5, 18 }, { armor = true }),
		L("BerserkCharge", "strike", { 18, 7, 38 }, { src = "Shoulder", knockback = { 55, 16 }, knockdown = true }),
	},
	Heavy = L("BerserkHeavy", "slash", { 31, 8, 36 }, { armor = true, charge = { max = 45, bonus = 0.5 }, knockdown = true }),
	-- a leaping two-handed chop out of the run
	Sprint = T.move("BerserkSprint", "sprint", "slash", { 16, 6, 27 },
		T.cut(175, 5, 58, -8, { e0 = 55, tw = 8, lean0 = 16, lean = 34, step = "deep", off = "two", aim = -5 }), { lunge = 6, zone = "high", armor = true }),
	Air = T.move("BerserkAir", "air", "slash", { 13, 9, 25 },
		T.airborne(T.cut(120, 105, 60, -50, { e0 = 50, tw = 60, lean = 30, step = "none", off = "two" }), LAND),
		{ zone = "high", armor = true, spin = 360 }),
})

return sets
