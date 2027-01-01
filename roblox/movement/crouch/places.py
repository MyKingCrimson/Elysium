"""The quieter, springier base movement (follow-through, momentum, softer landings, a living idle) and the legs of the crouch walk: lines in Locomotion and one row in AnimConfig, on top of movement/climbing. The crouch part sleeps until somebody passes opts.low."""
ROW = '\tCrouch = { stride = 0.9, side = 0.85, lift = 0.16, toe = 0.6, bob = 0.3, roll = 0.3, sway = 0.5, open = 72, wide = 0.12, round = 0.3, TurnRate = 14, Knee = 0.5, Ankle = 45 }, -- walking with the hips at knee height: multipliers on the gait; lift, wide (feet apart) and round (how far a foot swings out past the knee) in studs, open in degrees\n'
FOLLOW = "\t-- follow-through (Locomotion, carryOn): { the most speed a joint may gain in a second (degrees/s per s), its spring's rate, seconds it waits after a change }; Push: studs/s2 that count as one; Lively: how much more at a full run\n\tFollow = { Damp = 0.62, Most = 90, Lively = 2, Push = 90,\n\t\tR = { 7000, 26 }, W = { 3500, 20, 0.008 }, N = { 2500, 14, 0.042 }, RS = { 4000, 17, 0.025 }, LS = { 4000, 17, 0.025 }, RE = { 2600, 14, 0.042 }, LE = { 2600, 14, 0.042 }, RW = { 2600, 12, 0.05 }, LW = { 2600, 12, 0.05 } },\n\t-- momentum after a start, stop, turn or landing: spring rates of chest, arms, head; degrees of each per degree of lean it runs behind; Land: lean a landing counts as\n\tLate = { Rate = { 18, 17, 15 }, Damp = 0.5, Chest = 0.35, Arm = 1, Fore = 1.2, Head = 0.4, Armed = 0.55, Land = 14 },\n"
PLACES = {"ReplicatedStorage.AnimConfig": [("	ArmBack = 22,", ROW + FOLLOW + "	ArmBack = 22,"),
	("every = { 7, 13 } }", "every = { 7, 13 }, ring = { chest = 1.1, head = 0.9, arm = 1.6 } }"),
	("		DipRate = 16,", "		DipSoft = 45, DipRate = 16,"),
	("	CarryRate = 16,", "	CarryRate = 22,")]}
NEW = [] # LowStances itself and the lines in CombatClient that pass opts.low come with the stances (PR 81, PR 85)
SHARED = {"ReplicatedStorage.Footwork": "src/shared/Footwork.lua", "ReplicatedStorage.Locomotion": "src/shared/Locomotion.lua"}
KEEP = ("[ElysiumDiving]",)
LIMBS = None
TEXT = [
("-- Elysium: installer of climbing a ship's shrouds, keeping a lookout, going over to a ship lashed alongside, legs on a rolling deck and wading.", "-- Elysium: installer of the crouch walk's legs (Locomotion, opts.low). Goes in after install_climbing.lua."),
("movement/rigging/build.py: do not edit", "movement/rigging/build.py --set movement/crouch: do not edit"),
("RiggingInstallBackup", "CrouchInstallBackup"), ("[Rigging] ", "[Crouch] "),
]
