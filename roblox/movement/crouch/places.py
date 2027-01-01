"""The legs of the crouch walk: lines in Locomotion and one row in AnimConfig, on top of movement/climbing. They sleep until somebody passes opts.low."""
ROW = '\tCrouch = { stride = 0.9, side = 0.85, lift = 0.16, toe = 0.6, bob = 0.3, roll = 0.3, sway = 0.5, open = 72, wide = 0.12, round = 0.3, TurnRate = 14, Knee = 0.5, Ankle = 45 }, -- walking with the hips at knee height: multipliers on the gait; lift, wide (feet apart) and round (how far a foot swings out past the knee) in studs, open in degrees\n'
PLACES = {"ReplicatedStorage.AnimConfig": [("	ArmBack = 22,", ROW + "	ArmBack = 22,")]}
NEW = [] # LowStances itself and the lines in CombatClient that pass opts.low come with the stances (PR 81, PR 85)
SHARED = {"ReplicatedStorage.Locomotion": "src/shared/Locomotion.lua"}
KEEP = ("[ElysiumDiving]",)
LIMBS = None
TEXT = [
("-- Elysium: installer of climbing a ship's shrouds, keeping a lookout, going over to a ship lashed alongside, legs on a rolling deck and wading.", "-- Elysium: installer of the crouch walk's legs (Locomotion, opts.low). Goes in after install_climbing.lua."),
("movement/rigging/build.py: do not edit", "movement/rigging/build.py --set movement/crouch: do not edit"),
("RiggingInstallBackup", "CrouchInstallBackup"), ("[Rigging] ", "[Crouch] "),
]
