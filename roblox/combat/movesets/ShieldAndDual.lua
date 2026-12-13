-- Elysium: Ringbearers — axe-and-shield, mace and dual-wield movesets
-- Child of ReplicatedStorage.Movesets.
--   VikingAxe   bearded axe and round shield: chops, a hook that drags the guard, the shield rim
--   Mace        flanged mace: short brutal arcs that break guards
--   Kali        Filipino Kali / Escrima double stick: both hands weave without a pause
--   TwinBlades  flowing wuxia double sword: turns, glides and circling cuts

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local T = require(ReplicatedStorage:WaitForChild("Tech"))

local LAND = { RH = { 38, 0, 0 }, RK = { -58, 0, 0 }, LH = { 26, 0, 0 }, LK = { -52, 0, 0 } }
local sets = {}

local function with(poses, joints)
	for _, p in pairs(poses) do
		for k, v in pairs(joints) do p[k] = p[k] or v end
	end
	return poses
end

------------------------------------------------------------------ VIKING AXE
do
	local legs = { RH = { -8, 0, 0 }, LH = { 20, 0, 0 }, RK = { -20, 0, 0 }, LK = { -24, 0, 0 } }
	local SIDE = { R = { 0, -18, 0 } }
	local function vk(o)
		o.off, o.legs = "shield", o.legs or legs
		return o
	end
	local function rim(id, f, reach, extra)
		local m = { id = id, type = "strike", src = "Shield", f = f,
			wind = { RS = { 72, 0, 30 }, RE = { 112, 0, 0 }, RW = { -40, 0, 0 }, LS = { 34, 0, -20 }, LE = { 110, 0, 0 }, W = { -2, 24, 0 }, R = { 0, -18, 0 }, RH = { -8, 0, 0 }, LH = { 20, 0, 0 }, RK = { -26, 0, 0 }, LK = { -30, 0, 0 } },
			hit = { RS = { 60, 0, 34 }, RE = { 112, 0, 0 }, RW = { -40, 0, 0 }, LS = { 84 + reach, 0, 36 }, LE = { 30, 0, 0 }, W = { -12, -26, 0 }, R = { 0, -18, 0 }, RH = { -24, 0, 0 }, LH = { 40, 0, 0 }, RK = { -8, 0, 0 }, LK = { -36, 0, 0 } },
			follow = { RS = { 58, 0, 34 }, RE = { 112, 0, 0 }, RW = { -40, 0, 0 }, LS = { 88 + reach, 0, 46 }, LE = { 24, 0, 0 }, W = { -14, -32, 0 }, R = { 0, -18, 0 }, RH = { -24, 0, 0 }, LH = { 40, 0, 0 }, RK = { -8, 0, 0 }, LK = { -36, 0, 0 } },
		}
		for k, v in pairs(extra or {}) do m[k] = v end
		return m
	end
	table.insert(sets, {
		id = "VikingAxe", name = "Bearded Axe and Shield", origin = "Viking-age axe and round shield",
		desc = "The shield leads and hides the axe cocked at the shoulder. Chops over the rim, a backhand, a hook with the beard that drags the guard down, and the shield rim itself.",
		Guard = { RS = { 70, 0, 30 }, RE = { 110, 0, 0 }, RW = { -40, 0, 0 }, LS = { 44, 0, 12 }, LE = { 94, 0, 0 }, W = { -4, 8, 0 }, R = { 0, -18, 0 },
			RH = { -8, 0, 0 }, LH = { 20, 0, 0 }, RK = { -20, 0, 0 }, LK = { -24, 0, 0 } },
		Idle = { RS = { -4, 0, 10 }, RE = { 18, 0, 0 }, RW = { -96, 0, 0 }, LS = { 12, 0, -6 }, LE = { 58, 0, 0 }, W = { 3, -3, 0 } },
		Block = { RS = { 60, 0, 34 }, RE = { 114, 0, 0 }, RW = { -40, 0, 0 }, LS = { 64, 0, 20 }, LE = { 98, 0, 0 }, W = { -10, 6, 0 }, R = { 0, -18, 0 },
			RH = { -6, 0, 0 }, LH = { 24, 0, 0 }, RK = { -30, 0, 0 }, LK = { -34, 0, 0 }, N = { 8, 0, 0 } },
		Parry = T.parry(
			{ RS = { 64, 0, 32 }, RE = { 112, 0, 0 }, RW = { -40, 0, 0 }, LS = { 80, 0, 44 }, LE = { 56, 0, 0 }, W = { -6, -18, 0 }, R = { 0, -18, 0 }, RH = { -8, 0, 0 }, LH = { 22, 0, 0 }, RK = { -24, 0, 0 }, LK = { -28, 0, 0 } },
			{ RS = { 70, 0, 30 }, RE = { 110, 0, 0 }, RW = { -40, 0, 0 }, LS = { 52, 0, 18 }, LE = { 88, 0, 0 }, W = { -4, 2, 0 }, R = { 0, -18, 0 }, RH = { -8, 0, 0 }, LH = { 20, 0, 0 }, RK = { -20, 0, 0 }, LK = { -24, 0, 0 } }),
		Light = {
			-- an overhand chop over the rim
			T.move("Viking1", "light", "slash", { 12, 4, 15 }, with(T.cut(152, 24, 64, -20, vk({ e0 = 70, tw = 18, lean = 14, step = "L" })), SIDE), { lunge = 2, zone = "high" }),
			-- backhand across the face
			T.move("Viking2", "light", "slash", { 12, 4, 15 }, with(T.cut(84, -52, 86, 46, vk({ e0 = 60, aim = 5, tw = 30, step = "L" })), SIDE), { lunge = 1.5, zone = "head" }),
			-- the beard hooks the shield or the leg and rips it back
			T.move("Viking3", "light", "slash", { 13, 4, 16 }, with(T.cut(62, 72, 50, -42, vk({ e0 = 50, aim = -22, tw = 30, lean = 16, step = "low" })), SIDE), { lunge = 1.5, retreat = 1.5, zone = "low" }),
			-- flourish: the rim smashes up under the chin and the axe follows from on high
			T.move("VikingSplit", "finisher", "slash", { 17, 5, 36 }, with(T.cut(172, 12, 50, -12, vk({ e0 = 60, aim = -8, tw = 12, lean0 = 12, lean = 26, step = "deepL" })), SIDE), {
				lunge = 3, zone = "head", knockback = { 38, 12 },
				pre = { { at = 0.5, pose = { RS = { 80, 0, 36 }, RE = { 112, 0, 0 }, RW = { -40, 0, 0 }, LS = { 96, 0, 40 }, LE = { 24, 0, 0 }, W = { -8, -24, 0 }, R = { 0, -18, 0 }, LH = { 34, 0, 0 }, LK = { -34, 0, 0 }, RK = { -12, 0, 0 } } } } }),
		},
		-- a leaping two-footed chop
		Heavy = T.move("VikingLeap", "heavy", "slash", { 26, 6, 30 },
			with(T.cut(176, 16, 46, -16, vk({ e0 = 66, aim = -12, tw = 16, lean0 = 14, lean = 30, step = "deepL",
				wind = { RH = { 46, 0, 0 }, RK = { -80, 0, 0 }, LH = { 24, 0, 0 }, LK = { -60, 0, 0 } } })), SIDE),
			{ lunge = 4, zone = "head", armor = true, knockdown = true, charge = { max = 36, bonus = 0.4 } }),
		Sprint = rim("VikingSprint", { 13, 5, 22 }, 4, { lunge = 6, zone = "mid", armor = true }),
		Air = T.move("VikingAir", "air", "slash", { 12, 8, 22 },
			T.airborne(T.cut(170, 14, 52, -12, vk({ e0 = 64, aim = -14, tw = 10, lean = 28, step = "none", legs = T.Tuck })), LAND), { zone = "head" }),
	})
end

------------------------------------------------------------------------ MACE
do
	local legs = { RH = { 12, 0, 0 }, LH = { -8, 0, 0 }, RK = { -16, 0, 0 }, LK = { -16, 0, 0 } }
	table.insert(sets, {
		id = "Mace", name = "Flanged Mace", origin = "The knightly mace: made to break what swords cannot cut",
		desc = "No finesse. Short heavy arcs from the shoulder, a rising hook under the jaw, and a two-step smash that folds a guard in half.",
		Guard = { RS = { 62, 0, 24 }, RE = { 100, 0, 0 }, RW = { -30, 0, 0 }, LS = { 34, 0, -14 }, LE = { 70, 0, 0 }, W = { -4, -10, 0 }, R = { 0, 12, 0 },
			RH = { 12, 0, 0 }, LH = { -8, 0, 0 }, RK = { -16, 0, 0 }, LK = { -16, 0, 0 } },
		Idle = { RS = { -6, 0, 10 }, RE = { 16, 0, 0 }, RW = { -98, 0, 0 }, LS = { 2, 0, -6 }, LE = { 18, 0, 0 }, W = { 3, 0, 0 } },
		-- haft upright, the free forearm braced across it
		Block = { RS = { 52, 0, -20 }, RE = { 70, 0, 0 }, RW = { -26, 0, 0 }, LS = { 58, 0, 22 }, LE = { 96, 0, 0 }, W = { -4, 2, 0 }, R = { 0, 10, 0 },
			RH = { 14, 0, 0 }, LH = { -8, 0, 0 }, RK = { -22, 0, 0 }, LK = { -22, 0, 0 } },
		Parry = T.parry(
			{ RS = { 76, 0, 30 }, RE = { 60, 0, 0 }, RW = { -36, 0, 0 }, LS = { 30, 0, -18 }, LE = { 60, 0, 0 }, W = { -2, -24, 0 }, R = { 0, 12, 0 }, RH = { 14, 0, 0 }, LH = { -8, 0, 0 }, RK = { -20, 0, 0 }, LK = { -20, 0, 0 } },
			{ RS = { 56, 0, 20 }, RE = { 90, 0, 0 }, RW = { -30, 0, 0 }, LS = { 32, 0, -14 }, LE = { 66, 0, 0 }, W = { -4, -14, 0 }, R = { 0, 12, 0 }, RH = { 12, 0, 0 }, LH = { -8, 0, 0 }, RK = { -16, 0, 0 }, LK = { -16, 0, 0 } }),
		ParryBonus = -1,
		Light = {
			T.move("Mace1", "light", "blunt", { 13, 4, 16 }, T.cut(158, 30, 66, -28, { legs = legs, e0 = 80, tw = 26, lean = 16 }), { lunge = 2, zone = "head", poise = 1.3 }),
			T.move("Mace2", "light", "blunt", { 13, 4, 16 }, T.cut(96, -58, 84, 44, { legs = legs, e0 = 70, aim = 8, tw = 32, step = "L" }), { lunge = 1.5, zone = "high", poise = 1.3 }),
			-- a hook that comes up under the jaw
			T.move("Mace3", "light", "blunt", { 14, 4, 17 }, T.cut(-10, 40, 118, -16, { legs = legs, e0 = 60, aim = 40, tw = 26, lean0 = -8, lean = -4 }), { lunge = 1.5, zone = "head", poise = 1.3 }),
			-- flourish: a skipping step, the mace wound right round, then everything down on the crown
			T.move("MaceCrown", "finisher", "blunt", { 19, 6, 40 }, T.cut(176, 22, 52, -22, { legs = legs, e0 = 84, aim = -10, tw = 30, lean0 = 14, lean = 30, step = "deep" }), {
				lunge = 3.5, zone = "head", knockback = { 30, 6 }, knockdown = true, poise = 1.6,
				pre = { { at = 0.5, pose = { RS = { 70, 0, 80 }, RE = { 50, 0, 0 }, RW = { -150, 0, 0 }, LS = { 40, 0, -20 }, LE = { 50, 0, 0 }, W = { 4, -34, 0 }, RK = { -24, 0, 0 }, LK = { -24, 0, 0 } } } } }),
		},
		-- wound up behind the back, both feet set, the crush
		Heavy = T.move("MaceCrush", "heavy", "blunt", { 28, 6, 32 },
			T.cut(168, 60, 44, -40, { legs = legs, e0 = 90, aim = -6, tw = 46, lean0 = 12, lean = 28, step = "deep" }),
			{ lunge = 3, zone = "high", armor = true, poise = 1.6, charge = { max = 40, bonus = 0.5 }, knockdown = true }),
		Sprint = T.move("MaceSprint", "sprint", "blunt", { 14, 5, 23 },
			T.cut(110, 96, 82, -44, { e0 = 70, tw = 44, lean = 20, step = "deep" }), { lunge = 5.5, zone = "mid", armor = true }),
		Air = T.move("MaceAir", "air", "blunt", { 12, 8, 22 },
			T.airborne(T.cut(174, 10, 50, -10, { e0 = 80, aim = -18, tw = 8, lean = 30, step = "none" }), LAND), { zone = "head", knockdown = true }),
	})
end

------------------------------------------------------------------------ KALI
do
	local legs = { RH = { 10, 0, 0 }, LH = { 14, 0, 0 }, RK = { -24, 0, 0 }, LK = { -26, 0, 0 } }
	local function R(x0, z0, x1, z1, o)
		o = o or {}
		o.off, o.legs = "stick", legs
		o.e0, o.tw = o.e0 or 70, o.tw or 24
		return T.cut(x0, z0, x1, z1, o)
	end
	local function Lh(x0, z0, x1, z1, o)
		o = o or {}
		o.hand = "L"
		return R(x0, z0, x1, z1, o)
	end
	-- both sticks strike together: the right is built, the left mirrors it
	local function both(x0, z0, x1, z1, o)
		local p = R(x0, z0, x1, z1, o)
		for _, pose in pairs(p) do
			pose.LS = { pose.RS[1], -pose.RS[2], -pose.RS[3] }
			pose.LE = { pose.RE[1], 0, 0 }
			pose.LW = { pose.RW[1], -pose.RW[2], 0 }
			pose.W = { pose.W[1], 0, 0 }
		end
		return p
	end
	table.insert(sets, {
		id = "Kali", name = "Double Stick", origin = "Filipino Kali / Escrima: sinawali, the weave",
		desc = "Two rattan sticks that never stop. Right and left alternate high and low in a weave, the finisher is a redonda that turns the whole body.",
		Guard = { RS = { 70, 0, 20 }, RE = { 110, 0, 0 }, RW = { -30, 0, 0 }, LS = { 60, 0, -10 }, LE = { 96, 0, 0 }, LW = { -30, 0, 0 }, W = { -4, 10, 0 }, R = { 0, -12, 0 },
			RH = { 10, 0, 0 }, LH = { 14, 0, 0 }, RK = { -24, 0, 0 }, LK = { -26, 0, 0 } },
		Idle = { RS = { 2, 0, 8 }, RE = { 20, 0, 0 }, RW = { -100, 0, 0 }, LS = { 2, 0, -8 }, LE = { 20, 0, 0 }, LW = { -100, 0, 0 }, W = { 2, 0, 0 } },
		-- the roof: both sticks crossed overhead
		Block = { RS = { 96, 0, -30 }, RE = { 70, 0, 0 }, RW = { -110, 0, 0 }, LS = { 96, 0, 30 }, LE = { 70, 0, 0 }, LW = { -110, 0, 0 }, W = { -4, 0, 0 },
			RH = { 14, 0, 0 }, LH = { 16, 0, 0 }, RK = { -28, 0, 0 }, LK = { -30, 0, 0 } },
		-- one stick beats the blow down while the other checks the hand
		Parry = T.parry(
			{ RS = { 84, 0, 34 }, RE = { 50, 0, 0 }, RW = { -60, 0, 0 }, LS = { 70, 0, 20 }, LE = { 70, 0, 0 }, LW = { -40, 0, 0 }, W = { -4, -20, 0 }, RH = { 10, 0, 0 }, LH = { 14, 0, 0 }, RK = { -24, 0, 0 }, LK = { -26, 0, 0 } },
			{ RS = { 66, 0, 24 }, RE = { 96, 0, 0 }, RW = { -34, 0, 0 }, LS = { 60, 0, -4 }, LE = { 92, 0, 0 }, LW = { -30, 0, 0 }, W = { -4, 0, 0 }, RH = { 10, 0, 0 }, LH = { 14, 0, 0 }, RK = { -24, 0, 0 }, LK = { -26, 0, 0 } }),
		ParryBonus = 2,
		Light = {
			T.move("Kali1", "light", "blunt", { 10, 3, 12 }, R(142, 40, 76, -36), { lunge = 1.5, zone = "head" }),
			T.move("Kali2", "light", "blunt", { 10, 3, 12 }, Lh(142, 40, 76, -36), { src = "L", lunge = 1.5, zone = "head" }),
			T.move("Kali3", "light", "blunt", { 10, 3, 12 }, R(58, -56, 70, 42, { aim = -12, step = "low" }), { lunge = 1, zone = "low" }),
			T.move("Kali4", "light", "blunt", { 10, 3, 13 }, Lh(58, -56, 70, 42, { aim = -12, step = "low" }), { src = "L", lunge = 1, zone = "low" }),
			-- flourish: redonda. Both sticks wheel as the body turns, the last one lands.
			T.move("KaliRedonda", "finisher", "blunt", { 15, 5, 32 }, both(150, 50, 70, -30, { step = "wide", lean = 14 }),
				{ lunge = 2.5, zone = "head", spin = 360, knockback = { 30, 8 } }),
		},
		-- both sticks cross down through the collarbones
		Heavy = T.move("KaliCross", "heavy", "blunt", { 22, 5, 25 }, both(160, 46, 62, -34, { e0 = 60, lean0 = 10, lean = 24, step = "deep" }),
			{ lunge = 3, zone = "high", poise = 1.2 }),
		Sprint = T.move("KaliSprint", "sprint", "blunt", { 12, 5, 19 }, both(96, 70, 84, -30, { aim = 0, lean = 20, step = "deep" }), { lunge = 6, zone = "mid" }),
		Air = T.move("KaliAir", "air", "blunt", { 10, 7, 19 }, T.airborne(both(172, 20, 60, -14, { aim = -14, lean = 26, step = "none" }), LAND), { zone = "head" }),
	})
end

----------------------------------------------------------------- TWIN BLADES
do
	local legs = { RH = { 16, 0, 6 }, LH = { -12, 0, -6 }, RK = { -20, 0, 0 }, LK = { -18, 0, 0 } }
	local function R(x0, z0, x1, z1, o)
		o = o or {}
		o.off, o.legs = o.off or "rear", legs
		o.e0, o.tw = o.e0 or 40, o.tw or 34
		return T.cut(x0, z0, x1, z1, o)
	end
	local function Lh(x0, z0, x1, z1, o)
		o = o or {}
		o.hand = "L"
		return R(x0, z0, x1, z1, o)
	end
	table.insert(sets, {
		id = "TwinBlades", name = "Twin Willow Blades", origin = "Chinese double sword (shuang jian) as the wuxia stage dreams it",
		desc = "One blade points at the enemy, the other floats behind the head. Each cut turns into a step, each step into a turn; nothing is ever straight.",
		Guard = { RS = { 150, 0, 30 }, RE = { 60, 0, 0 }, RW = { -160, 0, 0 }, LS = { 86, 0, -5 }, LE = { 10, 0, 0 }, LW = { -82, 0, 0 }, W = { 2, -20, 0 }, R = { 0, 24, 0 },
			RH = { 16, 0, 6 }, LH = { -12, 0, -6 }, RK = { -20, 0, 0 }, LK = { -18, 0, 0 } },
		Idle = { RS = { -12, 0, 10 }, RE = { 20, 0, 0 }, RW = { -150, 0, 0 }, LS = { -12, 0, -10 }, LE = { 20, 0, 0 }, LW = { -150, 0, 0 }, W = { 2, 0, 0 } },
		-- crossed blades held out in an X
		Block = { RS = { 78, 0, -26 }, RE = { 40, 0, 0 }, RW = { -50, 0, 0 }, LS = { 78, 0, 26 }, LE = { 40, 0, 0 }, LW = { -50, 0, 0 }, W = { 0, 0, 0 },
			RH = { 16, 0, 6 }, LH = { -10, 0, -6 }, RK = { -24, 0, 0 }, LK = { -22, 0, 0 } },
		-- the lead blade rolls the blow away in a small circle
		Parry = T.parry(
			{ RS = { 140, 0, 30 }, RE = { 60, 0, 0 }, RW = { -160, 0, 0 }, LS = { 80, 0, -40 }, LE = { 24, 0, 0 }, LW = { -60, 0, 0 }, W = { 2, 16, 0 }, R = { 0, 24, 0 }, RH = { 16, 0, 6 }, LH = { -12, 0, -6 }, RK = { -20, 0, 0 }, LK = { -18, 0, 0 } },
			{ RS = { 146, 0, 30 }, RE = { 60, 0, 0 }, RW = { -160, 0, 0 }, LS = { 84, 0, -14 }, LE = { 14, 0, 0 }, LW = { -78, 0, 0 }, W = { 2, -10, 0 }, R = { 0, 24, 0 }, RH = { 16, 0, 6 }, LH = { -12, 0, -6 }, RK = { -20, 0, 0 }, LK = { -18, 0, 0 } }),
		ParryBonus = 1,
		Light = {
			-- the lead blade glides in
			T.move("Twin1", "light", "thrust", { 10, 3, 12 }, T.thrust(40, 92, { hand = "L", off = "rear", legs = legs, e0 = 70, tw = 16 }), { src = "L", lunge = 2, zone = "high" }),
			-- the rear blade sweeps over the top
			T.move("Twin2", "light", "slash", { 10, 4, 13 }, R(152, 40, 72, -44, { off = "fore" }), { lunge = 2, zone = "high" }),
			-- a full turn, both blades level
			T.move("Twin3", "light", "slash", { 11, 5, 14 }, R(92, 92, 86, -48, { off = "fore", aim = 0, step = "wide" }), { lunge = 2, zone = "mid", spin = 360 }),
			-- the off blade rises out of the turn
			T.move("Twin4", "light", "slash", { 11, 4, 14 }, Lh(26, -56, 112, 36), { src = "L", lunge = 1.5, zone = "mid" }),
			-- flourish: the swallow turns: another spin, a descending cut, then both blades flick wide
			T.move("TwinSwallow", "finisher", "slash", { 16, 6, 34 }, R(168, 34, 56, -40, { off = "fore", aim = -6, lean = 22, step = "deep" }), {
				lunge = 3, zone = "high", spin = 360, spinFrom = 0.3, knockback = { 30, 10 },
				post = { { at = 0.35, ease = "out", pose = { RS = { 60, 0, 70 }, RE = { 10, 0, 0 }, RW = { -70, 0, 0 }, LS = { 60, 0, -70 }, LE = { 10, 0, 0 }, LW = { -70, 0, 0 }, W = { -8, 0, 0 }, RH = { 34, 0, 0 }, RK = { -36, 0, 0 }, LH = { -22, 0, 0 } } } } }),
		},
		-- twin crescents: crossed at the chest, then both blades open outward at once
		Heavy = T.move("TwinCrescent", "heavy", "slash", { 23, 6, 26 }, {
			wind = { RS = { 80, 0, -60 }, RE = { 70, 0, 0 }, RW = { -60, 0, 0 }, LS = { 80, 0, 60 }, LE = { 70, 0, 0 }, LW = { -60, 0, 0 }, W = { 8, 0, 0 }, RH = { 20, 0, 0 }, LH = { 20, 0, 0 }, RK = { -40, 0, 0 }, LK = { -40, 0, 0 } },
			hit = { RS = { 88, 0, 30 }, RE = { 4, 0, 0 }, RW = { -80, 0, 0 }, LS = { 88, 0, -30 }, LE = { 4, 0, 0 }, LW = { -80, 0, 0 }, W = { -16, 0, 0 }, RH = { 44, 0, 0 }, RK = { -44, 0, 0 }, LH = { -28, 0, 0 }, LK = { -6, 0, 0 } },
			follow = { RS = { 86, 0, 70 }, RE = { 6, 0, 0 }, RW = { -80, 0, 0 }, LS = { 86, 0, -70 }, LE = { 6, 0, 0 }, LW = { -80, 0, 0 }, W = { -18, 0, 0 }, RH = { 44, 0, 0 }, RK = { -44, 0, 0 }, LH = { -28, 0, 0 }, LK = { -6, 0, 0 } },
		}, { lunge = 4, zone = "mid", charge = { max = 30, bonus = 0.3 } }),
		-- a long glide behind both points
		Sprint = T.move("TwinSprint", "sprint", "thrust", { 12, 5, 20 }, (function()
			local p = T.thrust(30, 92, { off = "rear", e0 = 80, tw = 4, lean = 24, step = "deep" })
			for _, pose in pairs(p) do
				pose.LS, pose.LE, pose.LW = { pose.RS[1], 0, -pose.RS[3] }, { pose.RE[1], 0, 0 }, { pose.RW[1], 0, 0 }
			end
			return p
		end)(), { lunge = 7, zone = "mid" }),
		-- a spinning descent
		Air = T.move("TwinAir", "air", "slash", { 11, 8, 20 }, T.airborne(R(120, 96, 64, -50, { off = "fore", lean = 22, step = "none" }), LAND), { zone = "high", spin = 360 }),
		-- the dance: two turns, the blades hitting again each time they come round
		Skill = T.move("TwinDance", "skill", "slash", { 20, 14, 30 }, R(94, 98, 88, -56, { off = "fore", aim = 0, e0 = 20, step = "wide", lean = 6 }),
			{ lunge = 5, zone = "mid", spin = 720, rehit = 6, dmg = 0.6, cost = 28 }),
	})
end

return sets
