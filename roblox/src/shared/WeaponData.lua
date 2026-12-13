-- Elysium: Ringbearers — starter weapon data (shared by server and client)
-- Put this ModuleScript in ReplicatedStorage, named "WeaponData".
-- Models live in ReplicatedStorage.Weapons.<Name>; each has a "Grip" PrimaryPart
-- at the hand position with the blade/head pointing along the Grip's +Y.
--
-- Per attack: Windup and Recovery in seconds, Range in studs,
-- Cone = minimum facing dot product (1 = straight ahead only, 0 = 180 degree arc),
-- Anim = swing names from WeaponAnims, one per hit of the chain.
--
-- Chain = hits in the light combo. The last hit is the Finisher: a pushback
-- move that knocks the target away and ends the combo. Finisher values
-- override the Light ones for that hit. Knockback and Lift are studs/s.
-- LeftHand = {min, max}: where the left hand may hold a two-handed weapon, in
-- studs along the shaft from the right hand (+ towards the head).
-- ParryWindow = seconds after pressing block in which a hit is parried. Light,
-- quick weapons get a slightly wider window than heavy ones.
-- TrailColor (optional Color3) tints swing trails and smears; base weapons
-- leave it out and get greyish white.

return {
	Order = { "Dagger", "Sword", "Spear", "Greataxe" },

	Dagger = {
		WalkSpeed = 18, Chain = 5, TwoHanded = false, ParryWindow = 0.24,
		Light = { Windup = 0.2, Recovery = 0.15, Damage = 5, Poise = 7, Range = 5, Cone = 0.45, Cost = 0, HyperArmor = false,
			Anim = { "Dagger1", "Dagger2", "Dagger3", "Dagger4", "DaggerKick" } },
		Finisher = { Windup = 0.3, Recovery = 0.6, Range = 5.5, Poise = 15, Knockback = 38, Lift = 16, Stun = 0.6 },
		Heavy = { Windup = 0.5, Recovery = 0.35, Damage = 13, Poise = 25, Range = 5.5, Cone = 0.6, Cost = 12, HyperArmor = true, Anim = { "DaggerHeavy" } },
	},

	Sword = {
		WalkSpeed = 16, Chain = 4, TwoHanded = false, ParryWindow = 0.21,
		Light = { Windup = 0.35, Recovery = 0.25, Damage = 8, Poise = 12, Range = 7, Cone = 0.35, Cost = 0, HyperArmor = false,
			Anim = { "Sword1", "Sword2", "Sword3", "SwordShove" } },
		Finisher = { Windup = 0.45, Recovery = 0.7, Range = 6, Poise = 20, Knockback = 42, Lift = 18, Stun = 0.65 },
		Heavy = { Windup = 0.75, Recovery = 0.55, Damage = 18, Poise = 40, Range = 8, Cone = 0.35, Cost = 15, HyperArmor = true, Anim = { "SwordHeavy" } },
	},

	Spear = {
		WalkSpeed = 16, Chain = 4, TwoHanded = true, LeftHand = { 0.6, 2.6 }, ParryWindow = 0.2,
		Light = { Windup = 0.38, Recovery = 0.3, Damage = 8, Poise = 10, Range = 10.5, Cone = 0.85, Cost = 0, HyperArmor = false,
			Anim = { "Spear1", "Spear2", "Spear3", "SpearShove" } },
		Finisher = { Windup = 0.48, Recovery = 0.7, Range = 7, Cone = 0.5, Poise = 20, Knockback = 45, Lift = 18, Stun = 0.65 },
		Heavy = { Windup = 0.8, Recovery = 0.6, Damage = 18, Poise = 35, Range = 12, Cone = 0.85, Cost = 15, HyperArmor = true, Anim = { "SpearHeavy" } },
	},

	Greataxe = {
		WalkSpeed = 13, Chain = 4, TwoHanded = true, LeftHand = { -1.5, -0.6 }, ParryWindow = 0.17,
		Light = { Windup = 0.6, Recovery = 0.5, Damage = 13, Poise = 25, Range = 8, Cone = 0.0, Cost = 0, HyperArmor = true,
			Anim = { "Axe1", "Axe2", "Axe3", "AxeShove" } },
		Finisher = { Windup = 0.65, Recovery = 0.8, Range = 6.5, Cone = 0.3, Poise = 35, Knockback = 50, Lift = 20, Stun = 0.75 },
		Heavy = { Windup = 1.05, Recovery = 0.8, Damage = 28, Poise = 65, Range = 8.5, Cone = 0.2, Cost = 20, HyperArmor = true, Anim = { "AxeHeavy" } },
	},

	-- Bare hands. Only characters proficient in the fist style can holster
	-- their weapon and fight with these (GameServer checks the proficiency).
	-- Not in Order, so the number keys and the training dummy skip it.
	Fists = {
		WalkSpeed = 17, Chain = 4, TwoHanded = false, NoModel = true, ParryWindow = 0.25,
		Light = { Windup = 0.18, Recovery = 0.14, Damage = 4, Poise = 8, Range = 4.5, Cone = 0.5, Cost = 0, HyperArmor = false,
			Anim = { "Fist1", "Fist2", "Fist3", "FistShove" } },
		Finisher = { Windup = 0.28, Recovery = 0.55, Range = 5, Poise = 14, Knockback = 36, Lift = 14, Stun = 0.55 },
		Heavy = { Windup = 0.45, Recovery = 0.35, Damage = 11, Poise = 22, Range = 5, Cone = 0.6, Cost = 10, HyperArmor = true, Anim = { "FistHeavy" } },
	},
}
