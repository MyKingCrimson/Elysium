-- Elysium: Ringbearers — hit reactions and hurt poses (shared data)
-- Put this ModuleScript in ReplicatedStorage, named "HitReactions".
-- ConditionClient plays these through CharacterLayers. Angles use the
-- WeaponAnims convention (degrees, parent space): x pitch (arms forward +,
-- waist/root lean back +), y twist (+ to the character's left), z roll
-- (+ toward the character's right). They are ADDED on top of whatever the
-- body is doing, so a flinch works mid-swing, mid-run or in any guard.
--
-- A reaction: pose (peak offsets), attack (s to reach the peak), hold (s),
-- decay (s back to nothing), drop (studs the body sinks at the peak),
-- mirror = true: authored for a hit from the right; flipped for the left.

local H = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
H.CFG = {
	HeavyScale = 1.45, -- heavies and finishers throw the body further
	ArmoredScale = 0.35, -- hits taken through hyper armor barely move you
	Overshoot = 0.14, -- the body springs a little past neutral on the way back
	LowHealth = 0.3, -- below this share of health the hurt idle sets in
	CriticalHealth = 0.15, -- below this it gets worse (stagger steps, deep breaths)
	BreathRate = 0.45, -- breaths per second when healthy...
	HurtBreathRate = 0.95, -- ...and when badly hurt
	LimpFrom = 0.6, -- a leg below this share of its HP starts to limp
}

---------------------------------------------------------------------------
-- Flinches by region hit. Authored for a hit coming from the target's right.
---------------------------------------------------------------------------
H.Region = {
	Head = { attack = 0.05, hold = 0.04, decay = 0.38, mirror = true,
		pose = { N = { 28, 18, -12 }, W = { 12, 10, -4 }, RS = { 10, 0, 8 }, LS = { 10, 0, -8 } } },
	Eyes = { attack = 0.05, hold = 0.12, decay = 0.5, mirror = true,
		pose = { N = { 22, 10, 0 }, W = { 8, 6, 0 }, LS = { 70, 0, 25 }, LE = { 100, 0, 0 }, RS = { 25, 0, -10 } } },
	Torso = { attack = 0.05, hold = 0.03, decay = 0.36, mirror = true,
		pose = { W = { -20, 14, -6 }, N = { -8, 0, 0 }, RS = { -12, 0, 10 }, LS = { -12, 0, -10 }, R = { 6, 6, 0 } } },
	Core = { attack = 0.06, hold = 0.06, decay = 0.42, drop = 0.18, mirror = true,
		pose = { W = { -30, 6, 0 }, N = { -10, 0, 0 }, RK = { -14, 0, 0 }, LK = { -14, 0, 0 }, RH = { 10, 0, 0 }, LH = { 10, 0, 0 },
			LS = { 30, 0, 18 }, LE = { 40, 0, 0 } } },
	RightArm = { attack = 0.04, hold = 0.03, decay = 0.32,
		pose = { RS = { -25, 0, 25 }, RE = { -15, 0, 0 }, W = { 0, -16, 4 }, N = { 6, -8, 0 } } },
	LeftArm = { attack = 0.04, hold = 0.03, decay = 0.32,
		pose = { LS = { -25, 0, -25 }, LE = { -15, 0, 0 }, W = { 0, 16, -4 }, N = { 6, 8, 0 } } },
	RightLeg = { attack = 0.05, hold = 0.05, decay = 0.4, drop = 0.3,
		pose = { RK = { -30, 0, 0 }, RH = { 18, 0, 0 }, R = { -4, 0, -8 }, W = { -8, 0, 6 }, LS = { 0, 0, -18 } } },
	LeftLeg = { attack = 0.05, hold = 0.05, decay = 0.4, drop = 0.3,
		pose = { LK = { -30, 0, 0 }, LH = { 18, 0, 0 }, R = { -4, 0, 8 }, W = { -8, 0, -6 }, RS = { 0, 0, 18 } } },
}

-- Other combat events.
H.Event = {
	-- your blocked hit lands on their guard: the arms give a little
	Blocked = { attack = 0.04, hold = 0.02, decay = 0.25, drop = 0.06,
		pose = { RS = { -8, 0, 0 }, LS = { -8, 0, 0 }, RE = { 12, 0, 0 }, LE = { 12, 0, 0 }, W = { 8, 0, 0 }, N = { 4, 0, 0 } } },
	-- you got parried: the weapon arm is flung up and back, the body rocks back
	Parried = { attack = 0.06, hold = 0.18, decay = 0.45,
		pose = { RS = { 45, 0, 35 }, RE = { -25, 0, 0 }, RW = { 25, 0, 0 }, LS = { 20, 0, -30 }, W = { 22, -14, 0 }, N = { 14, 0, 0 },
			R = { 6, 0, 0 }, RH = { -8, 0, 0 }, LH = { 14, 0, 0 } } },
	-- your parry: a short, sharp push of the blade, the shoulder behind it
	Parry = { attack = 0.05, hold = 0.06, decay = 0.3,
		pose = { RS = { 34, 0, 10 }, RE = { -38, 0, 0 }, W = { -7, 18, 0 }, N = { 3, -8, 0 }, R = { -4, 6, 0 }, LS = { -8, 0, -10 } } },
	-- guard broken: arms thrown wide, staggering back on bent knees
	GuardBreak = { attack = 0.07, hold = 0.55, decay = 0.6, drop = 0.35,
		pose = { RS = { 25, 0, 55 }, LS = { 25, 0, -55 }, RE = { -20, 0, 0 }, LE = { -20, 0, 0 }, W = { 25, 0, 0 }, N = { 18, 0, 0 },
			R = { 6, 0, 0 }, RK = { -25, 0, 0 }, LK = { -18, 0, 0 }, RH = { 14, 0, 0 } } },
	-- thrown back by a finisher: folded at the waist, arms trailing forward
	Pushed = { attack = 0.05, hold = 0.25, decay = 0.55, drop = 0.2,
		pose = { W = { -28, 0, 0 }, N = { -14, 0, 0 }, RS = { 55, 0, 18 }, LS = { 55, 0, -18 }, RE = { 20, 0, 0 }, LE = { 20, 0, 0 },
			RH = { 30, 0, 0 }, LH = { -10, 0, 0 }, RK = { -30, 0, 0 } } },
	-- a limb just broke: a sharp jolt through the whole body
	Broke = { attack = 0.04, hold = 0.2, decay = 0.6, drop = 0.25,
		pose = { W = { -18, 0, 0 }, N = { 18, 0, 0 }, RS = { 14, 0, 20 }, LS = { 14, 0, -20 }, RK = { -16, 0, 0 }, LK = { -16, 0, 0 } } },
}

---------------------------------------------------------------------------
-- Hurt poses (held while the condition lasts, blended by weight)
---------------------------------------------------------------------------
-- Low health idle: hunched over, head low, knees soft. Added on top.
H.LowHealthAdd = { W = { -16, 0, 0 }, N = { 16, 0, 0 }, R = { -4, 0, 0 }, RK = { -12, 0, 0 }, LK = { -16, 0, 0 },
	RH = { 6, 0, 0 }, LH = { 10, 0, 0 } }
-- ...plus the free hand clutching the worst wound (override on the left arm,
-- used when the left hand is free: one-handed weapons and bare hands).
H.Clutch = {
	Torso = { LS = { 35, 0, 32 }, LE = { 95, 0, 0 } }, -- hand flat on the ribs
	Core = { LS = { 20, 0, 28 }, LE = { 80, 0, 0 } }, -- hand pressed on the gut
	Head = { LS = { 110, 0, 25 }, LE = { 120, 0, 0 } }, -- hand to the temple
	Eyes = { LS = { 100, 0, 22 }, LE = { 125, 0, 0 } }, -- hand over the eyes
	RightArm = { LS = { 45, 0, 40 }, LE = { 70, 0, 0 } }, -- holding the hurt arm
	LeftArm = { LS = { 5, 0, -6 }, LE = { 20, 0, 0 } }, -- hangs, it is the hurt one
	LeftLeg = { LS = { 10, 0, 6 }, LE = { 25, 0, 0 } }, -- hand on the thigh
	RightLeg = { LS = { 10, 0, 20 }, LE = { 40, 0, 0 } },
}
-- Breathing: big shoulder heaves added on top, scaled by how hurt you are.
H.Breath = { W = { 4, 0, 0 }, N = { -3, 0, 0 }, RS = { 0, 0, 3 }, LS = { 0, 0, -3 } }

-- A broken arm hangs (override weight), the left one only when it is free.
H.BrokenArm = {
	LeftArm = { LS = { 4, 0, -4 }, LE = { 8, 0, 0 } },
	RightArm = { RS = { 6, 0, 4 }, RE = { 10, 0, 0 } },
}
H.BrokenArmWeight = 0.75
H.BrokenWeaponArmWeight = 0.35 -- the weapon arm still fights, it just droops

-- Limp: per step on the hurt leg the hips drop and roll toward it, the
-- other leg hurries. Peak values for a broken leg; scaled by how hurt it is.
H.Limp = { drop = 0.28, roll = 9, lean = 6, hurtKnee = 18, stride = 1.6 }

-- Concussion: slow drunken sway of head and body.
H.Concussion = { N = { 6, 8, 7 }, W = { 3, 4, 4 }, rate = 0.35 }

return H
