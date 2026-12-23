--!strict
-- Purpose: how townsfolk look while they do something: a resting pose per act plus small swings, laid over the movement
--   layer (Locomotion) that already breathes, walks and looks about.
-- Dependencies: none (pure data). Joint keys and signs are WeaponAnims.Joints: +x lifts an arm or a thigh forward, +y turns to
--   their left (so RS +y and LS -y bring the hands together), +z swings a limb to their right.
-- tool = the LifeProps entry in their hand, set = one in front of them; burst = sparks or straw once per swing: kind (LoreUiConfig.Life.Bursts), every = swings
--   per second, phase = when in the swing, at = studs from the body's middle (x right, y up, z back).
-- together = everybody at it moves on the shared clock, both hands on one rope and the eyes on the work; planted = the hips sink until the feet
--   are on the ground; front = the hand nearer to the net.
-- Public API: LifeActs[act] = { pose = { [joint] = { x, y, z } }, swing = { [joint] = { x, y, z, perSecond, phase } }?, sit = true?, kneel = true?, ground = true?, tool?, set?, burst? }.

export type Act = { pose: { [string]: { number } }, swing: { [string]: { number } }?, sit: boolean?, kneel: boolean?, ground: boolean?, tool: string?, set: string?, burst: Burst?, together: boolean?, planted: boolean?, front: string? }
export type Burst = { kind: string, every: number, phase: number, at: { number } }

local SIT = { RH = { 88, 0, 5 }, LH = { 86, 0, -6 }, RK = { -86, 0, 0 }, LK = { -80, 0, 0 } }

local function sitting(arms: { [string]: { number } }): { [string]: { number } }
	local out = table.clone(SIT)
	for joint, a in pairs(arms) do
		out[joint] = a
	end
	return out
end

local acts: { [string]: Act } = {
	stand = { pose = {} },
	play = { pose = {} }, -- children: LifePath runs them about, the movement layer does the rest
	-- hands low in front, a word now and then with one hand
	talk = { pose = { RS = { 24, 14, 0 }, RE = { 62, 0, 0 }, LS = { 10, 0, -4 }, LE = { 16, 0, 0 } },
		swing = { RS = { 9, 0, 0, 0.45, 0 }, RE = { 14, 0, 0, 0.7, 0.3 }, N = { 4, 6, 0, 0.31, 0.6 } } },
	-- long pulls through the rows
	rake = { pose = { RS = { 46, 10, 0 }, RE = { 40, 0, 0 }, LS = { 62, -12, 0 }, LE = { 24, 0, 0 }, W = { -14, 0, 0 }, N = { -8, 0, 0 } },
		swing = { RS = { 16, 0, 0, 0.42, 0 }, LS = { 18, 0, 0, 0.42, 0 }, W = { 7, 5, 0, 0.42, 0.25 } },
		tool = "rake", burst = { kind = "straw", every = 0.42, phase = 0.75, at = { -1.8, -2.9, -2.6 } } },
	-- low beside the animal, hands in turn
	milk = { pose = sitting({ RS = { 58, 0, 0 }, RE = { 26, 0, 0 }, LS = { 58, 0, 0 }, LE = { 26, 0, 0 }, W = { -16, 0, 0 }, N = { -10, 0, 0 } }),
		swing = { RE = { 13, 0, 0, 1.1, 0 }, LE = { 13, 0, 0, 1.1, 0.5 } }, sit = true },
	-- hand over hand on the well rope
	draw = { pose = { RS = { 74, 16, 0 }, RE = { 44, 0, 0 }, LS = { 74, -16, 0 }, LE = { 44, 0, 0 }, W = { -8, 0, 0 }, N = { -12, 0, 0 } },
		swing = { RS = { 26, 0, 0, 0.55, 0 }, LS = { 26, 0, 0, 0.55, 0.5 }, W = { 5, 0, 0, 1.1, 0 } } },
	-- one hand offers, the other counts
	trade = { pose = { RS = { 58, 8, 0 }, RE = { 28, 0, 0 }, LS = { 30, -14, 0 }, LE = { 62, 0, 0 } },
		swing = { RS = { 10, 6, 0, 0.23, 0 }, LE = { 8, 0, 0, 0.6, 0.2 }, N = { 0, 10, 0, 0.17, 0 } } },
	-- net or cloth in the lap, small quick hands
	mend = { pose = sitting({ RS = { 40, 16, 0 }, RE = { 64, 0, 0 }, LS = { 40, -16, 0 }, LE = { 64, 0, 0 }, W = { -8, 0, 0 }, N = { -20, 0, 0 } }),
		swing = { RE = { 10, 0, 0, 0.8, 0 }, RS = { 6, 0, 0, 0.8, 0.25 } }, sit = true },
	-- hammer up, then down hard: two swings of different speed never look like a clock
	hammer = { pose = { RS = { 76, 44, 0 }, RE = { 60, 0, 0 }, LS = { 40, -8, 0 }, LE = { 34, 0, 0 }, W = { -10, 0, 0 }, N = { -14, 0, 0 } },
		swing = { RS = { 32, 0, 0, 0.75, 0 }, RE = { 30, 0, 0, 0.75, 0.08 }, W = { 6, 0, 0, 0.75, 0.5 } },
		tool = "hammer", set = "iron", burst = { kind = "sparks", every = 0.75, phase = 0.72, at = { 0.25, 0.25, -1.85 } } },
	sweep = { pose = { RS = { 44, 12, 0 }, RE = { 48, 0, 0 }, LS = { 36, -14, 0 }, LE = { 30, 0, 0 }, W = { -10, 0, 0 } },
		swing = { W = { 0, 12, 0, 0.5, 0 }, RS = { 3, 8, 0, 0.5, 0 }, LS = { 3, 8, 0, 0.5, 0 } }, tool = "broom" },
	-- a book open in both hands, and now and then a look up from the page
	read = { pose = { RS = { 44, 18, 0 }, RE = { 50, 0, 0 }, LS = { 44, -18, 0 }, LE = { 50, 0, 0 }, N = { -16, 0, 0 } },
		swing = { N = { 4, 5, 0, 0.08, 0 }, RE = { 3, 0, 0, 0.11, 0.4 } }, tool = "book" },
	-- arms folded, weight on one foot: watching a gate or a gang at work
	fold = { pose = { RS = { 34, 34, 0 }, RE = { 74, 0, 0 }, LS = { 34, -34, 0 }, LE = { 74, 0, 0 }, N = { 2, 0, 0 } },
		swing = { N = { 0, 16, 0, 0.06, 0 }, W = { 0, 3, 1.5, 0.05, 0.3 } } },
	-- up into the bines or the vines with one hand, down to the basket on the other arm
	pick = { pose = { RS = { 112, 4, 0 }, RE = { 26, 0, 0 }, LS = { 34, -14, 0 }, LE = { 58, 0, 0 }, W = { 2, 0, 0 }, N = { 8, 0, 0 } },
		swing = { RS = { 34, -4, 0, 0.34, 0 }, RE = { 18, 0, 0, 0.34, 0.5 }, N = { 14, 5, 0, 0.34, 0.05 }, W = { 0, 6, 0, 0.11, 0 } } },
	-- a rope hand over hand, leaning back against it
	haul = { pose = { RS = { 66, 14, 0 }, RE = { 42, 0, 0 }, LS = { 66, -14, 0 }, LE = { 42, 0, 0 }, W = { 9, 0, 0 }, N = { -4, 0, 0 } },
		swing = { RS = { 16, 0, 0, 0.5, 0 }, RE = { 28, 0, 0, 0.5, 0.5 }, LS = { 16, 0, 0, 0.5, 0.5 }, LE = { 28, 0, 0, 0.5, 0 }, W = { 5, 5, 0, 0.5, 0.25 } } },
	-- grapes under the feet: one knee up, then the other, arms out for balance
	tread = { pose = { LH = { 20, 0, 0 }, LK = { -34, 0, 0 }, RH = { 20, 0, 0 }, RK = { -34, 0, 0 }, RS = { 20, 0, 30 }, RE = { 30, 0, 0 }, LS = { 20, 0, -30 }, LE = { 30, 0, 0 }, N = { -14, 0, 0 } },
		swing = { LH = { 20, 0, 0, 0.7, 0 }, LK = { 34, 0, 0, 0.7, 0.5 }, RH = { 20, 0, 0, 0.7, 0.5 }, RK = { 34, 0, 0, 0.7, 0 }, W = { 0, 6, 0, 0.7, 0.25 } } },
	-- a wooden mallet on wood or bone at the height of the chest: barrel hoops, ribs of a hull
	knock = { pose = { RS = { 62, 20, 0 }, RE = { 56, 0, 0 }, LS = { 58, -8, 0 }, LE = { 20, 0, 0 }, W = { -4, 0, 0 }, N = { -6, 0, 0 } },
		swing = { RS = { 12, 0, 0, 1.1, 0 }, RE = { 26, 0, 0, 1.1, 0.08 }, N = { 3, 6, 0, 0.13, 0 } }, tool = "mallet" },
	-- both hands round the mouth, out over the water
	shout = { pose = { RS = { 46, 24, 0 }, RE = { 104, 0, 0 }, LS = { 46, -24, 0 }, LE = { 104, 0, 0 }, N = { 10, 0, 0 }, W = { 3, 0, 0 } },
		swing = { W = { 5, 0, 0, 0.22, 0 }, N = { 4, 12, 0, 0.09, 0 } } },
	-- on one knee, a coin pushed into the road with the thumb, and a moment more
	press = { pose = { LH = { 90, 0, 8 }, LK = { -90, 0, 0 }, RH = { 2, 0, 0 }, RK = { -88, 0, 0 }, W = { -22, 0, 0 }, N = { -14, 0, 0 },
		RS = { 48, 12, 0 }, RE = { 30, 0, 0 }, LS = { 26, -6, 0 }, LE = { 34, 0, 0 } }, swing = { RS = { 7, 0, 0, 0.3, 0 }, W = { 4, 0, 0, 0.3, 0.1 } }, kneel = true, tool = "coin" },
	-- on one knee at a wall: mortar on, stroke, and look at it
	lay = { pose = { LH = { 90, 0, 8 }, LK = { -90, 0, 0 }, RH = { 2, 0, 0 }, RK = { -88, 0, 0 }, W = { -8, 0, 0 }, N = { -10, 0, 0 },
		RS = { 66, 8, 0 }, RE = { 26, 0, 0 }, LS = { 40, -8, 0 }, LE = { 30, 0, 0 } },
		swing = { RS = { 6, 16, 0, 0.36, 0 }, W = { 3, 6, 0, 0.36, 0.1 }, N = { 3, 5, 0, 0.09, 0 } }, kneel = true, tool = "trowel" },
	pray = { pose = { RS = { 44, 30, 0 }, RE = { 68, 0, 0 }, LS = { 44, -30, 0 }, LE = { 68, 0, 0 }, N = { -22, 0, 0 } },
		swing = { N = { 3, 0, 0, 0.12, 0 } } },
	sit = { pose = sitting({ RS = { 28, 6, 0 }, RE = { 26, 0, 0 }, LS = { 28, -6, 0 }, LE = { 26, 0, 0 } }), swing = { N = { 2, 12, 0, 0.09, 0 } }, sit = true },
	-- down on the verge, arms on the knees
	sit_ground = { pose = { RH = { 112, 0, 8 }, LH = { 104, 0, -8 }, RK = { -78, 0, 0 }, LK = { -66, 0, 0 }, W = { -12, 0, 0 }, N = { -14, 0, 0 },
		RS = { 62, 6, 0 }, RE = { 22, 0, 0 }, LS = { 58, -6, 0 }, LE = { 24, 0, 0 } }, swing = { N = { 3, 7, 0, 0.06, 0 } }, ground = true },
	-- a cup to the mouth, slowly, and down again
	drink = { pose = sitting({ RS = { 42, 10, 0 }, RE = { 66, 0, 0 }, LS = { 26, -6, 0 }, LE = { 30, 0, 0 } }),
		swing = { RS = { 22, 0, 0, 0.07, 0 }, RE = { 34, 0, 0, 0.07, 0 }, N = { 6, 5, 0, 0.07, 0 } }, sit = true, tool = "bowl" },
	-- in front of the fire: both palms to the warmth, rubbed together now and then, weight from foot to foot
	warm = { pose = { RS = { 58, 8, 0 }, RE = { 30, 0, 0 }, LS = { 56, -8, 0 }, LE = { 32, 0, 0 }, W = { -5, 0, 0 }, N = { -8, 0, 0 } },
		swing = { RS = { 3, 7, 0, 0.16, 0 }, LS = { 3, -7, 0, 0.16, 0 }, W = { 0, 0, 2.5, 0.05, 0 }, N = { 3, 9, 0, 0.07, 0.4 } } },
	-- on a bench by the fire, telling somebody about the day
	sit_talk = { pose = sitting({ RS = { 34, 10, 0 }, RE = { 56, 0, 0 }, LS = { 26, -6, 0 }, LE = { 28, 0, 0 }, W = { -6, 0, 0 } }),
		swing = { RS = { 10, 4, 0, 0.4, 0 }, RE = { 16, 0, 0, 0.63, 0.3 }, N = { 4, 14, 0, 0.13, 0 } }, sit = true },
}

-- Several on one long rope with a full net at its end (LifeData haul, drawn by LifeFx): beside the rope, turned 66 degrees to it, thrown back
-- with their whole weight. The arms were solved for hands closed round the rope at both ends of the pull.
acts.haul_net = { pose = { R = { 6, 0, 15 }, W = { 5, 22, 8 }, LS = { 37.6, -50.4, 0 }, LE = { 42.6, 0, 0 }, RS = { 37.5, 40.9, 0 }, RE = { 11.4, 0, 0 }, N = { -2, -50, -8 },
	RH = { 10, 0, 10 }, RK = { -4, 0, 0 }, LH = { 26, 0, -6 }, LK = { -76.2, 0, 0 }, RA = { -11.2, 4.3, -24.6 }, LA = { 44.5, -1.8, -10 } },
	swing = { R = { 1, 0, 3, 0.3, 0 }, W = { 2, 0, 2, 0.3, 0 }, LS = { -5.4, 1.9, 0, 0.3, 0 }, LE = { 13, 0, 0, 0.3, 0 }, RS = { 6.2, 4.1, 0, 0.3, 0 }, RE = { -10, 0, 0, 0.3, 0 }, N = { 0, 0, -3, 0.3, 0 },
		RH = { 0, 0, 3, 0.3, 0 }, LH = { 4, 0, -3, 0.3, 0 }, LK = { -12.2, 0, 0, 0.3, 0 }, RA = { -0.6, 1.5, -5.8, 0.3, 0 }, LA = { 7.4, -1.4, -0.7, 0.3, 0 } },
	together = true, planted = true, front = "Right" }

-- The same on the other side of the rope.
local OTHER = { RS = "LS", RE = "LE", RH = "LH", RK = "LK", RA = "LA", LS = "RS", LE = "RE", LH = "RH", LK = "RK", LA = "RA" }
local function mirrored(joints: { [string]: { number } }): { [string]: { number } }
	local out = {}
	for joint, a in pairs(joints) do
		out[OTHER[joint] or joint] = { a[1], -a[2], -a[3], a[4], a[5] }
	end
	return out
end
acts.haul_net_left = { pose = mirrored(acts.haul_net.pose), swing = mirrored(acts.haul_net.swing :: any), together = true, planted = true, front = "Left" }

-- On one knee over something small in the sand, one finger out to it and quickly back.
acts.crab = { pose = { LH = { 90, 0, 8 }, LK = { -90, 0, 0 }, RH = { 2, 0, 0 }, RK = { -88, 0, 0 }, W = { -20, 0, 0 }, N = { -16, 0, 0 },
	RS = { 44, 8, 0 }, RE = { 16, 0, 0 }, LS = { 30, -8, 0 }, LE = { 40, 0, 0 } }, swing = { RS = { 11, 0, 0, 0.21, 0 }, RE = { 9, 0, 0, 0.21, 0.1 }, N = { 3, 8, 0, 0.09, 0 } }, kneel = true }

-- What the arms do on the way with something in them (LifeProps); the legs go on walking. A swing here counts per two steps
-- of the walk (Locomotion), not per second: at 0.25 the right leg is in front.
acts.carry_pail = { pose = { LS = { 6, 0, -9 }, LE = { 8, 0, 0 }, W = { 0, 0, 4 } }, tool = "pail" }
acts.carry_basket = { pose = { RS = { 40, 14, 0 }, RE = { 58, 0, 0 }, LS = { 40, -14, 0 }, LE = { 58, 0, 0 }, W = { 4, 0, 0 } }, tool = "basket" }
acts.carry_grapes = { pose = acts.carry_basket.pose, tool = "grapes" }
acts.carry_catch = { pose = { RS = { 40, 14, 0 }, RE = { 56, 0, 0 }, LS = { 40, -14, 0 }, LE = { 56, 0, 0 }, W = { 4, 0, 0 } }, tool = "catch" }
-- A pole on the right shoulders of two: the right hand holds it in front at the height of the shoulder, the left arm swings with the
-- walk. The first of the two has the pole (LifeProps lays it in line with the other), the one behind only holds on.
acts.carry_pole = { pose = { RS = { 78, 15, 0 }, RE = { 34, 0, 0 }, W = { -3, 0, 0 }, N = { 0, 8, 0 } }, tool = "pole", set = "tub" }
acts.carry_pole_rear = { pose = acts.carry_pole.pose }
acts.carry_pole_bare = { pose = acts.carry_pole.pose, tool = "pole" } -- on the way back for the next tub
acts.carry_pole_bare_rear = acts.carry_pole_rear
-- Bent over a barrel that rolls ahead: palms flat on the side toward them, pushing one after the other
acts.carry_barrel = { pose = { RS = { 50, 20, 0 }, RE = { 28, 0, 0 }, LS = { 50, -20, 0 }, LE = { 28, 0, 0 }, W = { -44, 0, 0 }, N = { 26, 0, 0 } },
	swing = { RS = { 6, 0, 0, 1, 0.5 }, LS = { 6, 0, 0, 1, 0 }, W = { 0, 4, 0, 1, 0.5 } }, tool = "barrel" }

-- A passer-by greeted: the right hand goes up once (LoreClient fades it in and out over whatever else is going on).
acts.greet = { pose = { RS = { 128, 0, 16 }, RE = { 34, 0, 0 } }, swing = { RE = { 14, 0, 8, 1.6, 0 } } }

-- the same, where the place has nothing to sit on: they bring a stool
for _, name in ipairs({ "mend", "sit", "sit_talk" }) do
	local own = table.clone(acts[name])
	own.set = "stool"
	acts[name .. "_stool"] = own
end

return acts
