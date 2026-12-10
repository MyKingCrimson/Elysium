-- Elysium: Ringbearers — starter weapon data (shared by server and client)
-- Put this ModuleScript in ReplicatedStorage, named "WeaponData".
-- Models live in ReplicatedStorage.Weapons.<Name>; each has a "Grip" PrimaryPart
-- at the hand position with the blade/head pointing along the Grip's +Y.
--
-- Per attack: Windup and Recovery in seconds, Range in studs,
-- Cone = minimum facing dot product (1 = straight ahead only, 0 = 180 degree arc),
-- Anim = which pose set the client plays (see CombatClient).

return {
	Order = { "Dagger", "Sword", "Spear", "Greataxe" },

	Dagger = {
		WalkSpeed = 18, Chain = 5, TwoHanded = false,
		Light = { Windup = 0.2, Recovery = 0.15, Damage = 5, Poise = 7, Range = 5, Cone = 0.45, Cost = 0, HyperArmor = false, Anim = { "DaggerSlashA", "DaggerSlashB" } },
		Heavy = { Windup = 0.5, Recovery = 0.35, Damage = 13, Poise = 25, Range = 5.5, Cone = 0.6, Cost = 12, HyperArmor = true, Anim = { "DaggerStab" } },
	},

	Sword = {
		WalkSpeed = 16, Chain = 4, TwoHanded = false,
		Light = { Windup = 0.35, Recovery = 0.25, Damage = 8, Poise = 12, Range = 7, Cone = 0.35, Cost = 0, HyperArmor = false, Anim = { "SlashDown", "SlashAcross" } },
		Heavy = { Windup = 0.75, Recovery = 0.55, Damage = 18, Poise = 40, Range = 8, Cone = 0.35, Cost = 15, HyperArmor = true, Anim = { "Overhead" } },
	},

	Spear = {
		WalkSpeed = 16, Chain = 3, TwoHanded = true,
		Light = { Windup = 0.38, Recovery = 0.3, Damage = 8, Poise = 10, Range = 10.5, Cone = 0.85, Cost = 0, HyperArmor = false, Anim = { "Thrust" } },
		Heavy = { Windup = 0.8, Recovery = 0.6, Damage = 18, Poise = 35, Range = 12, Cone = 0.85, Cost = 15, HyperArmor = true, Anim = { "LungeThrust" } },
	},

	Greataxe = {
		WalkSpeed = 13, Chain = 3, TwoHanded = true,
		Light = { Windup = 0.6, Recovery = 0.5, Damage = 13, Poise = 25, Range = 8, Cone = 0.0, Cost = 0, HyperArmor = true, Anim = { "AxeSweepA", "AxeSweepB" } },
		Heavy = { Windup = 1.05, Recovery = 0.8, Damage = 28, Poise = 65, Range = 8.5, Cone = 0.2, Cost = 20, HyperArmor = true, Anim = { "AxeOverhead" } },
	},
}
