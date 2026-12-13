-- Elysium: Ringbearers — six more riding styles (shared data)
-- Put this ModuleScript in ReplicatedStorage, named "RidingStylesExtra".
--
-- The stable's riding system (rider poses per gait, rolling styles at the
-- stable) lives in the playtest place, not in this repository, so this file
-- carries the new styles as plain data in the same spirit as the eleven
-- styles there, ready to be merged into that roster:
--   RidingStylesExtra.mergeInto(roster, convert)
-- where `roster` is the stable's style list and `convert(style)` turns one
-- entry below into that roster's own entry format (if they already match,
-- leave convert out).
--
-- Per style:
--   id, name, rarity ("common" | "uncommon" | "rare" | "legendary" | "iconic"),
--   origin (who or what it is modelled on), desc
--   gaits = { Stand, Walk, Trot, Canter, Gallop }: rider poses, angles in the
--           WeaponAnims convention (degrees, parent space). Keys: R (root),
--           W (waist), N (neck), RS/RE/RW, LS/LE (arms), RH/LH, RK/LK (legs:
--           only pitch and knee; the stable fits the thigh spread to the horse)
--   motion = procedural extras on top of the pose, each
--           { joint, axis (1..3), amp (deg), rate (cycles per gait stride or
--             per second when perSecond = true), gaits = { ... } }
--   sway   = 0..1 how much of the horse's rocking the upper body takes
--   legsLocked = true: the legs stay wrapped and still, only the body moves

local R = {}

R.Styles = {
	{ id = "PilgrimsAmble", name = "Pilgrim's Amble", rarity = "common",
		origin = "Travellers on the Gilded Path",
		desc = "Reins loose in one hand, the other resting on the thigh, looking about at the road as it goes by.",
		sway = 0.9,
		gaits = {
			Stand = { W = { 4, 0, 0 }, N = { 0, 15, 0 }, RS = { 25, 0, 5 }, RE = { 55, 0, 0 }, LS = { 5, 0, -5 }, LE = { 35, 0, 0 }, RK = { -70, 0, 0 }, LK = { -70, 0, 0 } },
			Walk = { W = { 6, 0, 0 }, N = { 2, 0, 0 }, RS = { 25, 0, 5 }, RE = { 55, 0, 0 }, LS = { 5, 0, -5 }, LE = { 35, 0, 0 }, RK = { -70, 0, 0 }, LK = { -70, 0, 0 } },
			Trot = { W = { 0, 0, 0 }, RS = { 30, 0, 5 }, RE = { 60, 0, 0 }, LS = { 10, 0, -5 }, LE = { 40, 0, 0 }, RK = { -75, 0, 0 }, LK = { -75, 0, 0 } },
			Canter = { W = { -6, 0, 0 }, RS = { 35, 0, 5 }, RE = { 65, 0, 0 }, LS = { 20, 0, -10 }, LE = { 50, 0, 0 }, RK = { -80, 0, 0 }, LK = { -80, 0, 0 } },
			Gallop = { W = { -14, 0, 0 }, N = { -8, 0, 0 }, RS = { 45, 0, 5 }, RE = { 70, 0, 0 }, LS = { 40, 0, -5 }, LE = { 70, 0, 0 }, RK = { -85, 0, 0 }, LK = { -85, 0, 0 } },
		},
		motion = {
			{ joint = "N", axis = 2, amp = 25, rate = 0.08, perSecond = true, gaits = { "Stand", "Walk" } }, -- looking around
		} },

	{ id = "SideSaddle", name = "Courtly Side-Saddle", rarity = "uncommon",
		origin = "Noble riders of Auramvale, after the medieval side-saddle",
		desc = "Both legs to the left, back straight, hands together low on the reins. Graceful at a walk, determined at the gallop.",
		sway = 0.5, legsLocked = true,
		gaits = {
			Stand = { R = { 0, 35, 0 }, W = { 2, -30, 0 }, N = { 0, -5, 0 }, RS = { 20, 0, -15 }, RE = { 50, 0, 0 }, LS = { 20, 0, 15 }, LE = { 50, 0, 0 }, RH = { 80, 0, 0 }, LH = { 70, 0, 0 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 } },
			Walk = { R = { 0, 35, 0 }, W = { 2, -30, 0 }, RS = { 20, 0, -15 }, RE = { 50, 0, 0 }, LS = { 20, 0, 15 }, LE = { 50, 0, 0 }, RH = { 80, 0, 0 }, LH = { 70, 0, 0 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 } },
			Trot = { R = { 0, 35, 0 }, W = { 0, -32, 0 }, RS = { 25, 0, -15 }, RE = { 55, 0, 0 }, LS = { 25, 0, 15 }, LE = { 55, 0, 0 }, RH = { 80, 0, 0 }, LH = { 70, 0, 0 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 } },
			Canter = { R = { 0, 35, 0 }, W = { -6, -32, 0 }, RS = { 30, 0, -12 }, RE = { 60, 0, 0 }, LS = { 30, 0, 12 }, LE = { 60, 0, 0 }, RH = { 80, 0, 0 }, LH = { 70, 0, 0 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 } },
			Gallop = { R = { 0, 30, 0 }, W = { -14, -30, 0 }, N = { -6, 5, 0 }, RS = { 40, 0, -10 }, RE = { 65, 0, 0 }, LS = { 40, 0, 10 }, LE = { 65, 0, 0 }, RH = { 80, 0, 0 }, LH = { 70, 0, 0 }, RK = { -80, 0, 0 }, LK = { -85, 0, 0 } },
		},
		motion = {} },

	{ id = "HussarLean", name = "Hussar's Lean", rarity = "rare",
		origin = "Winged hussars and light cavalry sabre drill",
		desc = "Upright and proud at the walk; at speed the rider leans far out to the right, sword arm low, as if cutting at a man on foot.",
		sway = 0.7,
		gaits = {
			Stand = { W = { 4, 0, 0 }, N = { -4, 0, 0 }, RS = { 10, 0, 15 }, RE = { 20, 0, 0 }, LS = { 25, 0, -5 }, LE = { 60, 0, 0 }, RK = { -60, 0, 0 }, LK = { -60, 0, 0 } },
			Walk = { W = { 4, 0, 0 }, RS = { 10, 0, 15 }, RE = { 20, 0, 0 }, LS = { 25, 0, -5 }, LE = { 60, 0, 0 }, RK = { -60, 0, 0 }, LK = { -60, 0, 0 } },
			Trot = { W = { 0, 0, 0 }, RS = { 15, 0, 20 }, RE = { 25, 0, 0 }, LS = { 30, 0, -5 }, LE = { 65, 0, 0 }, RK = { -65, 0, 0 }, LK = { -65, 0, 0 } },
			Canter = { R = { 0, 0, 10 }, W = { -10, -10, 14 }, N = { 0, 0, -10 }, RS = { 20, 0, 45 }, RE = { 10, 0, 0 }, LS = { 35, 0, -5 }, LE = { 70, 0, 0 }, RK = { -70, 0, 0 }, LK = { -60, 0, 0 } },
			Gallop = { R = { 0, 0, 18 }, W = { -22, -14, 24 }, N = { 4, 0, -18 }, RS = { 30, 0, 60 }, RE = { 5, 0, 0 }, RW = { -20, 0, 0 }, LS = { 45, 0, -5 }, LE = { 75, 0, 0 }, RK = { -75, 0, 0 }, LK = { -55, 0, 0 } },
		},
		motion = {
			{ joint = "RS", axis = 3, amp = 12, rate = 1, gaits = { "Gallop" } }, -- the sabre swings with the stride
		} },

	{ id = "HauteEcole", name = "Haute École", rarity = "rare",
		origin = "Classical dressage, the high school of riding",
		desc = "Tall, still and exact: heels down, elbows in, hands quiet above the withers. The horse moves; the rider seems not to.",
		sway = 0.25, legsLocked = true,
		gaits = {
			Stand = { W = { 6, 0, 0 }, N = { -6, 0, 0 }, RS = { 15, 0, -5 }, RE = { 75, 0, 0 }, LS = { 15, 0, 5 }, LE = { 75, 0, 0 }, RK = { -45, 0, 0 }, LK = { -45, 0, 0 } },
			Walk = { W = { 6, 0, 0 }, N = { -6, 0, 0 }, RS = { 15, 0, -5 }, RE = { 75, 0, 0 }, LS = { 15, 0, 5 }, LE = { 75, 0, 0 }, RK = { -45, 0, 0 }, LK = { -45, 0, 0 } },
			Trot = { W = { 6, 0, 0 }, N = { -6, 0, 0 }, RS = { 15, 0, -5 }, RE = { 78, 0, 0 }, LS = { 15, 0, 5 }, LE = { 78, 0, 0 }, RK = { -45, 0, 0 }, LK = { -45, 0, 0 } },
			Canter = { W = { 4, 0, 0 }, N = { -6, 0, 0 }, RS = { 18, 0, -5 }, RE = { 80, 0, 0 }, LS = { 18, 0, 5 }, LE = { 80, 0, 0 }, RK = { -48, 0, 0 }, LK = { -48, 0, 0 } },
			Gallop = { W = { -6, 0, 0 }, N = { -4, 0, 0 }, RS = { 25, 0, -5 }, RE = { 80, 0, 0 }, LS = { 25, 0, 5 }, LE = { 80, 0, 0 }, RK = { -55, 0, 0 }, LK = { -55, 0, 0 } },
		},
		motion = {} },

	{ id = "ParthianTurn", name = "Parthian Turn", rarity = "legendary",
		origin = "The Parthian shot of the steppe archers",
		desc = "Low over the saddle at the gallop, the rider twists all the way round to face what is chasing them, bow arm out, and looses behind.",
		sway = 0.6,
		gaits = {
			Stand = { W = { 2, 0, 0 }, RS = { 20, 0, 5 }, RE = { 50, 0, 0 }, LS = { 20, 0, -5 }, LE = { 50, 0, 0 }, RK = { -75, 0, 0 }, LK = { -75, 0, 0 } },
			Walk = { W = { 2, 0, 0 }, RS = { 20, 0, 5 }, RE = { 50, 0, 0 }, LS = { 20, 0, -5 }, LE = { 50, 0, 0 }, RK = { -75, 0, 0 }, LK = { -75, 0, 0 } },
			Trot = { W = { -4, 0, 0 }, RS = { 25, 0, 5 }, RE = { 55, 0, 0 }, LS = { 25, 0, -5 }, LE = { 55, 0, 0 }, RK = { -80, 0, 0 }, LK = { -80, 0, 0 } },
			Canter = { W = { -10, 30, 0 }, N = { 0, 25, 0 }, RS = { 40, 0, 10 }, RE = { 60, 0, 0 }, LS = { 50, 0, -10 }, LE = { 30, 0, 0 }, RK = { -85, 0, 0 }, LK = { -85, 0, 0 } },
			Gallop = { R = { -6, 20, 0 }, W = { -4, 75, 0 }, N = { 0, 60, 0 }, RS = { 90, 0, 45 }, RE = { 120, 0, 0 }, LS = { 90, 0, 60 }, LE = { 5, 0, 0 }, RK = { -95, 0, 0 }, LK = { -95, 0, 0 } },
		},
		motion = {
			-- draw and loose every second stride at the gallop
			{ joint = "RE", axis = 1, amp = 30, rate = 0.5, gaits = { "Gallop" } },
		} },

	{ id = "AshenSovereign", name = "Ashen Sovereign", rarity = "iconic",
		origin = "The Aspect of Ash, as the Seers glimpse it riding the Wastes",
		desc = "Utterly still while the horse surges under them, reins held high in one fist, the free arm thrown back like a banner at the charge. The head turns slowly, surveying.",
		sway = 0.15, legsLocked = true,
		gaits = {
			Stand = { W = { 8, 0, 0 }, N = { -8, 0, 0 }, RS = { 70, 0, -10 }, RE = { 70, 0, 0 }, LS = { 0, 0, -12 }, LE = { 10, 0, 0 }, RK = { -55, 0, 0 }, LK = { -55, 0, 0 } },
			Walk = { W = { 8, 0, 0 }, N = { -8, 0, 0 }, RS = { 70, 0, -10 }, RE = { 70, 0, 0 }, LS = { 0, 0, -12 }, LE = { 10, 0, 0 }, RK = { -55, 0, 0 }, LK = { -55, 0, 0 } },
			Trot = { W = { 8, 0, 0 }, N = { -8, 0, 0 }, RS = { 72, 0, -10 }, RE = { 70, 0, 0 }, LS = { 0, 0, -14 }, LE = { 10, 0, 0 }, RK = { -55, 0, 0 }, LK = { -55, 0, 0 } },
			Canter = { W = { 0, 0, 0 }, N = { -6, 0, 0 }, RS = { 80, 0, -10 }, RE = { 60, 0, 0 }, LS = { -30, 0, -20 }, LE = { 5, 0, 0 }, RK = { -60, 0, 0 }, LK = { -60, 0, 0 } },
			Gallop = { W = { -16, 0, 0 }, N = { -14, 0, 0 }, RS = { 95, 0, -10 }, RE = { 45, 0, 0 }, LS = { -70, 0, -25 }, LE = { 0, 0, 0 }, RK = { -65, 0, 0 }, LK = { -65, 0, 0 } },
		},
		motion = {
			{ joint = "N", axis = 2, amp = 35, rate = 0.05, perSecond = true, gaits = { "Stand", "Walk", "Trot" } }, -- surveying
			{ joint = "LS", axis = 3, amp = 6, rate = 1, gaits = { "Gallop" } }, -- the banner arm streams
		} },
}

R.ById = {}
for _, s in ipairs(R.Styles) do R.ById[s.id] = s end

-- Adds these styles to the stable's roster (skips ids it already has).
function R.mergeInto(roster, convert)
	local have = {}
	for _, e in ipairs(roster) do
		if type(e) == "table" and e.id then have[e.id] = true end
	end
	for _, s in ipairs(R.Styles) do
		if not have[s.id] then table.insert(roster, convert and convert(s) or s) end
	end
	return roster
end

return R
