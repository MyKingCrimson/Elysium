--!strict
-- Purpose: how townsfolk look while they do something: a resting pose per act plus small swings, laid over the movement
--   layer (Locomotion) that already breathes, walks and looks about.
-- Dependencies: LifeCraft (pure data as this is). Joint keys and signs are WeaponAnims.Joints: +x lifts an arm or a thigh forward, +y turns to
--   their left (so RS +y and LS -y bring the hands together), +z swings a limb to their right.
-- tool = the LifeProps entry in their hand, set = one in front of them, more = a list of further ones (only with hands), stays = how many of the last tools of LifeCraft
--   stand there by themselves, also when nobody is at it (LifeWork stay); burst = sparks, straw or soot once per swing: kind (LoreUiConfig.Life.Bursts), every = swings
--   per second, phase = when in the swing, at = studs from the body's middle (x right, y up, z back).
-- together = everybody at it moves on the shared clock, both hands on one rope and the eyes on the work; planted = the hips sink until the feet
--   are on the ground; front = the hand nearer to the net.
-- keys = poses on a timeline instead of swings, for work with a beginning and an end: every key names all joints it shares with `pose`; flow = passes
--   through without stopping. every = seconds until it begins again, on the shared clock; once = it is done one time from the moment they arrive, then
--   they just stand. walks = { from, to, { studs forward, one per round } }: a step between two seconds of the round (with once: the one step). lid = how far the shutter they
--   push stands open, in degrees (LifeFx.shutters).
-- hands = both arms are closed round a tool that has its own path (LifeHands), in rounds from the moment they arrive (with together: on the shared clock);
--   waits = they stay at one moment longer, another time each round (LifeHands);
--   rounds = at most so many, after = what they do then; rides = it is done on a raft that moves (LifeWork). Their keys also hold go, R, L, tools, turned.
-- solemn = whoever has a second, calm mouth (NpcWorld look.calm) stops smiling while they do it.
-- Public API: LifeActs[act] = { pose = { [joint] = { x, y, z } }, swing = { [joint] = { x, y, z, perSecond, phase } }?, sit = true?, kneel = true?, ground = true?, tool?, set?, burst? }.

export type Act = { pose: { [string]: { number } }, swing: { [string]: { number } }?, sit: boolean?, kneel: boolean?, ground: boolean?, tool: string?, set: string?, more: { string }?, stays: number?, stood: { string }?, burst: Burst?, together: boolean?, planted: boolean?, front: string?,
	keys: { Key }?, every: number?, once: number?, hands: boolean?, rounds: number?, after: string?, rides: boolean?, upright: boolean?, solemn: boolean?, walks: { from: number, to: number, studs: { number } }? }
export type Key = { at: number, pose: { [string]: { number } }, flow: boolean?, lid: number?, go: Vector3?, R: Vector3?, L: Vector3?, tools: { CFrame }?, turned: number? }
export type Burst = { kind: string, every: number, phase: number, till: number?, at: { number } }

local Craft = require(script.Parent:WaitForChild("LifeCraft")) :: any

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
	-- a book open in both hands, and now and then a look up from the page
	read = { pose = { RS = { 44, 31, 0 }, RE = { 30, 0, 0 }, LS = { 44, -31, 0 }, LE = { 30, 0, 0 }, N = { -16, 0, 0 } },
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
	-- both hands round the mouth, out over the water
	shout = { pose = { RS = { 46, 24, 0 }, RE = { 104, 0, 0 }, LS = { 46, -24, 0 }, LE = { 104, 0, 0 }, N = { 10, 0, 0 }, W = { 3, 0, 0 } },
		swing = { W = { 5, 0, 0, 0.22, 0 }, N = { 4, 12, 0, 0.09, 0 } } },
	pray = { pose = { RS = { 44, 30, 0 }, RE = { 68, 0, 0 }, LS = { 44, -30, 0 }, LE = { 68, 0, 0 }, N = { -22, 0, 0 } },
		swing = { N = { 3, 0, 0, 0.12, 0 } } },
	sit = { pose = sitting({ RS = { 28, 6, 0 }, RE = { 26, 0, 0 }, LS = { 28, -6, 0 }, LE = { 26, 0, 0 } }), swing = { N = { 2, 12, 0, 0.09, 0 } }, sit = true },
	-- down on the verge, arms on the knees
	sit_ground = { pose = { RH = { 112, 0, 8 }, LH = { 104, 0, -8 }, RK = { -78, 0, 0 }, LK = { -66, 0, 0 }, W = { -12, 0, 0 }, N = { -14, 0, 0 },
		RS = { 62, 6, 0 }, RE = { 22, 0, 0 }, LS = { 58, -6, 0 }, LE = { 24, 0, 0 } }, swing = { N = { 3, 7, 0, 0.06, 0 } }, ground = true },
	-- a cup to the mouth, slowly, and down again
	drink = { pose = sitting({ RS = { 28, 41.2, 0 }, RE = { 71.7, 0, 0 }, LS = { 26, -6, 0 }, LE = { 30, 0, 0 } }),
		swing = { RS = { 11.2, 13.4, 0, 0.07, 0 }, RE = { 6, 0, 0, 0.07, 0 }, N = { 6, 5, 0, 0.07, 0 } }, sit = true, tool = "bowl" },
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
acts.carry_basket = { pose = { RS = { 44, 29, 0 }, RE = { 24, 0, 0 }, LS = { 44, -29, 0 }, LE = { 24, 0, 0 }, W = { 4, 0, 0 } }, tool = "basket" }
acts.carry_grapes = { pose = acts.carry_basket.pose, tool = "grapes" }
acts.carry_catch = { pose = { RS = { 44, 24, 0 }, RE = { 24, 0, 0 }, LS = { 44, -24, 0 }, LE = { 24, 0, 0 }, W = { 4, 0, 0 } }, tool = "catch" }
-- A pole on the right shoulders of two: the right hand holds it in front at the height of the shoulder, the left arm swings with the
-- walk. The first of the two has the pole (LifeProps lays it in line with the other), the one behind only holds on.
acts.carry_pole = { pose = { RS = { 78, 15, 0 }, RE = { 34, 0, 0 }, W = { -3, 0, 0 }, N = { 0, 8, 0 } }, tool = "pole", set = "tub" }
acts.carry_pole_rear = { pose = acts.carry_pole.pose }
acts.carry_pole_bare = { pose = acts.carry_pole.pose, tool = "pole" } -- on the way back for the next tub
acts.carry_pole_bare_rear = acts.carry_pole_rear
-- Bent over a barrel that rolls ahead: palms flat on the side toward them, pushing one after the other
acts.carry_barrel = { pose = { RS = { 50, 20, 0 }, RE = { 28, 0, 0 }, LS = { 50, -20, 0 }, LE = { 28, 0, 0 }, W = { -44, 0, 0 }, N = { 26, 0, 0 } },
	swing = { RS = { 6, 0, 0, 1, 0.5 }, LS = { 6, 0, 0, 1, 0 }, W = { 0, 4, 0, 1, 0.5 } }, tool = "barrel" }

-- Sweeping the paving with the long broom: three sweeps, each pushed out, held, and drawn back with the broom lifted, then a step on. The broom is
-- fast to the chest and the arms stay closed round it, so it is the back that sweeps; the lean keeps the brush on the ground through the turn.
do
	local base = { RS = { 72.8, 52.5, 0 }, RE = { 23.6, 0, 0 }, LS = { 40.5, -25.6, 0 }, LE = { 23.3, 0, 0 }, W = { -4.5, -42, 5 }, N = { -8, 24, 0 },
		LH = { 22, 0, -5 }, LK = { -21.6, 0, 0 }, LA = { 0, 0, 0 }, RH = { -2, 0, 5 }, RK = { -21.6, 0, 0 }, RA = { 23.6, 0, 0 } }
	local SWEEP, STEP = 2.2, 0.95
	local keys: { Key } = {}
	local function key(at: number, changed: { [string]: { number } }, flow: boolean?)
		local pose = table.clone(base)
		for joint, a in pairs(changed) do
			pose[joint] = a
		end
		table.insert(keys, { at = at, pose = pose, flow = flow })
	end
	for i = 0, 2 do
		local t = i * SWEEP
		key(t, {})
		key(t + 0.4, { W = { -5.6, -23, 5 } }, true)
		key(t + 0.8, { W = { -9.2, -4, 5 } })
		key(t + 1.1, { W = { -9.2, -4, 5 } })
		key(t + 1.5, { W = { -4.1, -23, -1 } }, true) -- the upper elbow drops, and the brush comes back clear of the ground
		key(t + 1.9, {})
	end
	local step = 3 * SWEEP
	key(step, {})
	key(step + STEP * 0.25, { LH = { 28, 0, -5 }, LK = { -51.6, 0, 0 } }, true)
	key(step + STEP * 0.5, {})
	key(step + STEP * 0.75, { RH = { 8, 0, 5 }, RK = { -51.6, 0, 0 } }, true)
	key(step + STEP, {})
	acts.sweep_street = { pose = base, keys = keys, every = step + STEP, planted = true, tool = "street_broom",
		walks = { from = step, to = step + STEP, studs = { 0.85, 0.85, -0.85, -0.85 } } }
end

-- A shop's shutter pushed up with a forked pole over the counter in three pushes, two steps back while it swings out (solved on the mapmaker's own
-- hinge, 8.08 studs up, leaf 3.6, and on the game's own body: the fork stays on its edge, the pole runs along the right side). In the evening the same the other way round.
local PUSH: { Key } = {
	{ at = 0, lid = 6.9, pose = { LS = { 91.1, -42.2, 0 }, LE = { 0, 0, 0 }, RS = { 8.4, 49, 0 }, RE = { 112.1, 0, 0 }, N = { 19.4, 33.5, 4.6 }, RH = { 21.8, 0, 3 }, RK = { -53.5, 0, 0 }, LH = { 40.5, 0, -3 }, LK = { -53.5, 0, 0 }, RA = { 31.6, 0, 0 }, LA = { 13, 0, 0 }, W = { -9.5, -46.6, -6.8 } } },
	{ at = 0.5, lid = 6.9, flow = true, pose = { LS = { 91.1, -42.2, 0 }, LE = { 0, 0, 0 }, RS = { 8.4, 49, 0 }, RE = { 112.1, 0, 0 }, N = { 19.4, 33.5, 4.6 }, RH = { 21.8, 0, 3 }, RK = { -53.5, 0, 0 }, LH = { 40.5, 0, -3 }, LK = { -53.5, 0, 0 }, RA = { 31.6, 0, 0 }, LA = { 13, 0, 0 }, W = { -9.5, -46.6, -6.8 } } },
	{ at = 0.62, lid = 8.6, flow = true, pose = { LS = { 90.1, -42.8, 0 }, LE = { -0, 0, 0 }, RS = { 8, 46, 0 }, RE = { 112.2, 0, 0 }, N = { 20.3, 35.1, 4.6 }, RH = { 22.3, 0, 3 }, RK = { -54.3, 0, 0 }, LH = { 40.5, 0, -3 }, LK = { -53.5, 0, 0 }, RA = { 32, 0, 0 }, LA = { 13, 0, 0 }, W = { -7.9, -48.8, -6.8 } } },
	{ at = 0.75, lid = 12.3, flow = true, pose = { LS = { 89.9, -44.7, 0 }, LE = { -0, 0, 0 }, RS = { 9.2, 39.3, 0 }, RE = { 112.4, 0, 0 }, N = { 21.1, 38.3, 4.7 }, RH = { 28.6, 0, 3 }, RK = { -69.8, 0, 0 }, LH = { 40.9, 0, -3 }, LK = { -53, 0, 0 }, RA = { 41.2, 0, 0 }, LA = { 12.1, 0, 0 }, W = { -6.1, -53.2, -6.8 } } },
	{ at = 0.88, lid = 16, flow = true, pose = { LS = { 90.4, -47, 0 }, LE = { 0.2, 0, 0 }, RS = { 10.2, 33.6, 0 }, RE = { 112.5, 0, 0 }, N = { 21.9, 40.7, 5 }, RH = { 25.4, 0, 3 }, RK = { -73.4, 0, 0 }, LH = { 41.7, 0, -3 }, LK = { -51.8, 0, 0 }, RA = { 48, 0, 0 }, LA = { 10.1, 0, 0 }, W = { -6.1, -56.6, -6.9 } } },
	{ at = 1, lid = 17.7, flow = true, pose = { LS = { 90.8, -47.4, 0 }, LE = { 0.4, 0, 0 }, RS = { 9.8, 33.3, 0 }, RE = { 112.4, 0, 0 }, N = { 22.8, 40.7, 5 }, RH = { 16.5, 0, 3 }, RK = { -65, 0, 0 }, LH = { 42.6, 0, -3 }, LK = { -49.6, 0, 0 }, RA = { 48.5, 0, 0 }, LA = { 7, 0, 0 }, W = { -6.9, -56.6, -6.9 } } },
	{ at = 1.12, lid = 18.3, flow = true, pose = { LS = { 90.8, -46.4, 0 }, LE = { 0.3, 0, 0 }, RS = { 8.6, 36.3, 0 }, RE = { 112.3, 0, 0 }, N = { 23.7, 39.3, 4.8 }, RH = { 6.4, 0, 3 }, RK = { -47.5, 0, 0 }, LH = { 43.2, 0, -3 }, LK = { -46.1, 0, 0 }, RA = { 41.1, 0, 0 }, LA = { 2.9, 0, 0 }, W = { -7.6, -54.6, -6.9 } } },
	{ at = 1.25, lid = 21.6, flow = true, pose = { LS = { 90.3, -47.2, 0 }, LE = { 0, 0, 0 }, RS = { 6.9, 35.4, 0 }, RE = { 112.4, 0, 0 }, N = { 24.4, 39.6, 4.9 }, RH = { 6.9, 0, 3 }, RK = { -42.9, 0, 0 }, LH = { 49, 0, -3 }, LK = { -50.9, 0, 0 }, RA = { 36, 0, 0 }, LA = { 1.9, 0, 0 }, W = { -7.2, -55, -6.9 } } },
	{ at = 1.38, lid = 26.8, flow = true, pose = { LS = { 91.4, -48.8, 0 }, LE = { 0.5, 0, 0 }, RS = { 8.9, 31.4, 0 }, RE = { 112.5, 0, 0 }, N = { 25.1, 41.5, 5.1 }, RH = { 12.4, 0, 3 }, RK = { -46.6, 0, 0 }, LH = { 57.7, 0, -3 }, LK = { -68.4, 0, 0 }, RA = { 34.2, 0, 0 }, LA = { 10.7, 0, 0 }, W = { -6.6, -57.6, -6.9 } } },
	{ at = 1.5, lid = 33.1, flow = true, pose = { LS = { 92.7, -50.9, 0 }, LE = { 1, 0, 0 }, RS = { 10, 27.6, 0 }, RE = { 112.5, 0, 0 }, N = { 25.8, 43.3, 5.2 }, RH = { 17.2, 0, 3 }, RK = { -48.9, 0, 0 }, LH = { 55.6, 0, -3 }, LK = { -75.8, 0, 0 }, RA = { 31.6, 0, 0 }, LA = { 20.2, 0, 0 }, W = { -6.3, -60.1, -7.1 } } },
	{ at = 1.62, lid = 39.3, flow = true, pose = { LS = { 92.5, -53.1, 0 }, LE = { 0.7, 0, 0 }, RS = { 5.2, 26.6, 0 }, RE = { 112.4, 0, 0 }, N = { 26.8, 43.3, 5.2 }, RH = { 21.3, 0, 3 }, RK = { -49.9, 0, 0 }, LH = { 45, 0, -3 }, LK = { -69.4, 0, 0 }, RA = { 28.6, 0, 0 }, LA = { 24.4, 0, 0 }, W = { -6.7, -60.1, -7.2 } } },
	{ at = 1.75, lid = 44.6, flow = true, pose = { LS = { 91.1, -55.2, 0 }, LE = { -0, 0, 0 }, RS = { -4.9, 29.9, 0 }, RE = { 112.2, 0, 0 }, N = { 27.5, 40.4, 5.2 }, RH = { 24.5, 0, 3 }, RK = { -49.7, 0, 0 }, LH = { 32.3, 0, -3 }, LK = { -50.1, 0, 0 }, RA = { 25.2, 0, 0 }, LA = { 17.9, 0, 0 }, W = { -7.7, -56.2, -7.1 } } },
	{ at = 1.88, lid = 47.9, flow = true, pose = { LS = { 90.5, -56.4, 0 }, LE = { -0, 0, 0 }, RS = { -11.4, 35.6, 0 }, RE = { 112.1, 0, 0 }, N = { 28.3, 36.7, 5 }, RH = { 33.7, 0, 3 }, RK = { -61.8, 0, 0 }, LH = { 33.4, 0, -3 }, LK = { -47.2, 0, 0 }, RA = { 28.1, 0, 0 }, LA = { 13.8, 0, 0 }, W = { -8.8, -51, -6.8 } } },
	{ at = 2, lid = 48.5, flow = true, pose = { LS = { 90.4, -56.2, 0 }, LE = { -0, 0, 0 }, RS = { -13.6, 40.2, 0 }, RE = { 112.1, 0, 0 }, N = { 29.4, 34, 4.8 }, RH = { 38.6, 0, 3 }, RK = { -72.5, 0, 0 }, LH = { 33.6, 0, -3 }, LK = { -43.8, 0, 0 }, RA = { 33.9, 0, 0 }, LA = { 10.2, 0, 0 }, W = { -9.4, -47.2, -6.6 } } },
	{ at = 2.12, lid = 48.6, flow = true, pose = { LS = { 90.6, -55.5, 0 }, LE = { 0.1, 0, 0 }, RS = { -13.4, 42.6, 0 }, RE = { 112.1, 0, 0 }, N = { 30.7, 32.7, 5 }, RH = { 33.2, 0, 3 }, RK = { -68.7, 0, 0 }, LH = { 33.1, 0, -3 }, LK = { -40.2, 0, 0 }, RA = { 35.6, 0, 0 }, LA = { 7.1, 0, 0 }, W = { -9.6, -45.4, -6.5 } } },
	{ at = 2.25, lid = 51.1, flow = true, pose = { LS = { 91.3, -55.7, 0 }, LE = { 0.4, 0, 0 }, RS = { -12.7, 42.8, 0 }, RE = { 112.1, 0, 0 }, N = { 31.8, 32.6, 5.1 }, RH = { 20.2, 0, 3 }, RK = { -50, 0, 0 }, LH = { 32, 0, -3 }, LK = { -37.1, 0, 0 }, RA = { 29.8, 0, 0 }, LA = { 5.1, 0, 0 }, W = { -9.3, -45.2, -6.4 } } },
	{ at = 2.38, lid = 56.4, flow = true, pose = { LS = { 92.3, -57.6, 0 }, LE = { 0.9, 0, 0 }, RS = { -13.7, 43.6, 0 }, RE = { 112.1, 0, 0 }, N = { 32.8, 31.6, 5 }, RH = { 12.4, 0, 3 }, RK = { -36.6, 0, 0 }, LH = { 30.6, 0, -3 }, LK = { -34.7, 0, 0 }, RA = { 24.1, 0, 0 }, LA = { 4.1, 0, 0 }, W = { -9.4, -43.9, -6.5 } } },
	{ at = 2.5, lid = 63.3, flow = true, pose = { LS = { 95.8, -57.9, 0 }, LE = { 2.6, 0, 0 }, RS = { -8.4, 44.6, 0 }, RE = { 112.1, 0, 0 }, N = { 32.2, 31.3, 5 }, RH = { 11.2, 0, 3 }, RK = { -34.5, 0, 0 }, LH = { 29.3, 0, -3 }, LK = { -32.5, 0, 0 }, RA = { 23.2, 0, 0 }, LA = { 3.2, 0, 0 }, W = { -9.3, -43.5, -6.3 } } },
	{ at = 2.62, lid = 70.6, flow = true, pose = { LS = { 101.8, -56.9, 0 }, LE = { 5.2, 0, 0 }, RS = { 2.8, 47.7, 0 }, RE = { 112.2, 0, 0 }, N = { 32.9, 30.9, 4.8 }, RH = { 10.2, 0, 3 }, RK = { -32.6, 0, 0 }, LH = { 28.1, 0, -3 }, LK = { -30.5, 0, 0 }, RA = { 22.4, 0, 0 }, LA = { 2.5, 0, 0 }, W = { -9.4, -42.9, -6.4 } } },
	{ at = 2.75, lid = 77.2, flow = true, pose = { LS = { 110.1, -56.3, 0 }, LE = { 7.8, 0, 0 }, RS = { 17.3, 54, 0 }, RE = { 112.1, 0, 0 }, N = { 34.7, 30.3, 4.4 }, RH = { 9.3, 0, 3 }, RK = { -31.1, 0, 0 }, LH = { 27.1, 0, -3 }, LK = { -28.9, 0, 0 }, RA = { 21.7, 0, 0 }, LA = { 1.8, 0, 0 }, W = { -10.2, -42, -6.9 } } },
	{ at = 2.88, lid = 82, flow = true, pose = { LS = { 118.5, -55.7, 0 }, LE = { 8.9, 0, 0 }, RS = { 32.5, 60.9, 0 }, RE = { 108.3, 0, 0 }, N = { 35.4, 30.5, 4.3 }, RH = { 8.8, 0, 3 }, RK = { -30.1, 0, 0 }, LH = { 26.4, 0, -3 }, LK = { -27.8, 0, 0 }, RA = { 21.3, 0, 0 }, LA = { 1.4, 0, 0 }, W = { -11, -42.3, -7.7 } } },
	{ at = 3, lid = 83.9, pose = { LS = { 122.8, -54.3, 0 }, LE = { 7.9, 0, 0 }, RS = { 40.3, 63.4, 0 }, RE = { 102.9, 0, 0 }, N = { 36, 31.1, 4.4 }, RH = { 8.6, 0, 3 }, RK = { -29.7, 0, 0 }, LH = { 26.2, 0, -3 }, LK = { -27.4, 0, 0 }, RA = { 21.1, 0, 0 }, LA = { 1.2, 0, 0 }, W = { -11.3, -43.2, -8.2 } } },
}
local function shutter(keys: { Key }, from: number, to: number, studs: number): Act
	return { pose = keys[1].pose, keys = keys, once = 4.4, planted = true, tool = "shutter_pole", walks = { from = from, to = to, studs = { studs } } }
end
local LOWER: { Key } = {}
for i = #PUSH, 1, -1 do
	local k = table.clone(PUSH[i])
	k.at = PUSH[#PUSH].at - k.at
	table.insert(LOWER, k)
end
acts.shutter_up, acts.shutter_down = shutter(PUSH, 0.6, 2.3, -1.4), shutter(LOWER, 0.7, 2.4, 1.4) -- lowered from a spot 1.4 further out

-- A tray of loaves held by its two ends: to customers, and on the way to them.
acts.offer = { pose = { RS = { 21, 0, 0 }, RE = { 53.8, 0, 0 }, LS = { 21, 0, 0 }, LE = { 53.8, 0, 0 }, W = { 3, 0, 0 }, N = { 2, 0, 0 } },
	swing = { W = { 0, 5, 0, 0.09, 0 }, N = { 3, 16, 0, 0.13, 0.2 } }, tool = "tray" }
acts.carry_tray = { pose = acts.offer.pose, swing = { W = { 0, 3, 0, 1, 0 }, N = { 0, -3, 0, 1, 0 } }, tool = "tray" }
-- The odds called out: the slate up in the left hand, the chalk in the right one counts along.
acts.odds = { pose = { LS = { 61, -33, 0 }, LE = { 4.5, 0, 0 }, RS = { 62.1, 10.8, 0 }, RE = { 62.6, 0, 0 }, W = { 2, 0, 0 }, N = { 3, 0, 0 } },
	swing = { RS = { 16, 10, 0, 0.55, 0 }, RE = { 14, 0, 0, 1.1, 0.2 }, W = { 0, 6, 0, 0.11, 0 }, N = { 4, 18, 0, 0.13, 0.3 } }, tool = "slate", set = "chalk" }
-- The city watch: a plain staff beside them, its foot on the ground.
acts.guard = { pose = { RS = { 25.4, -2.3, 0 }, RE = { 44, 0, 0 }, LS = { 4, 0, -5 }, LE = { 8, 0, 0 } }, swing = { N = { 0, 22, 0, 0.05, 0 } }, tool = "watch_staff" }
acts.carry_staff = { pose = { RS = { 25.4, -2.3, 0 }, RE = { 44, 0, 0 } }, tool = "watch_staff" }
-- The folded stall in both arms.
acts.carry_roll = { pose = { RS = { 34.4, 26.4, 0 }, RE = { 32.1, 0, 0 }, LS = { 34.4, -26.4, 0 }, LE = { 32.1, 0, 0 }, W = { -4, 0, 0 }, N = { -6, 0, 0 } }, tool = "roll" }
-- A cask in two slings under the pole, which lies out on the shoulder, clear of the face. Walked 6.1 studs apart, that shoulder dipped, the fist closed round the pole close in front.
acts.carry_cask = { pose = { RS = { 30.3, 12.1, 0 }, RE = { 130.4, 0, 0 }, W = { -2, 0, -4 }, N = { 0, 0, 4 } }, tool = "cask_pole", set = "cask" }
acts.carry_cask_rear = { pose = acts.carry_cask.pose }
acts.carry_cask_bare = { pose = acts.carry_cask.pose, tool = "cask_pole" }
acts.carry_cask_bare_rear = acts.carry_cask_rear

-- Astorre's warden between two turns of the glass: the staff upright on the ground beside them
acts.guard_square = { pose = acts.guard.pose, swing = acts.guard.swing, tool = "ward_staff" }
acts.carry_ward_staff = { pose = acts.carry_staff.pose, tool = "ward_staff" }
-- A passer-by greeted: the right hand goes up once (LoreClient fades it in and out over whatever else is going on).
acts.greet = { pose = { RS = { 128, 0, 16 }, RE = { 34, 0, 0 } }, swing = { RE = { 14, 0, 8, 1.6, 0 } } }

-- the same, where the place has nothing to sit on: they bring a stool
for _, name in ipairs({ "mend", "sit", "sit_talk" }) do
	local own = table.clone(acts[name])
	own.set = "stool"
	acts[name .. "_stool"] = own
end

-- The timber crew and Astorre's square: every act as it was solved, unfolded into keys.
local WIDTH = { { "W", 3 }, { "N", 3 }, { "RS", 2 }, { "RE", 1 }, { "LS", 2 }, { "LE", 1 }, { "RH", 3 }, { "RK", 1 }, { "RA", 1 }, { "LH", 3 }, { "LK", 1 }, { "LA", 1 } }
local function crafted(name: string, more: { [string]: any }): Act
	local solved = Craft[name]
	local keys: { Key } = {}
	for _, row in ipairs(solved.keys) do
		local i = 1
		local function three(): Vector3
			i += 3
			return Vector3.new(row[i - 2], row[i - 1], row[i])
		end
		local pose = {}
		for _, joint in ipairs(WIDTH) do
			local a = { 0, 0, 0 }
			for n = 1, joint[2] do
				a[n] = row[i + n]
			end
			i += joint[2]
			pose[joint[1]] = a
		end
		local key: Key = { at = row[1], pose = pose, flow = true, go = Vector3.new(row[i + 1], 0, row[i + 2]), tools = {}, turned = 0 }
		i += 2
		local right, left = three(), three()
		key.R = if solved.free ~= "R" then right else nil
		key.L = if solved.free ~= "L" then left else nil
		for _ = 1, #solved.tools do
			local at, x, y = three(), three().Unit, three()
			y = (y - x * y:Dot(x)).Unit
			table.insert(key.tools :: { CFrame }, CFrame.fromMatrix(at, x, y))
		end
		key.turned = row[i + 1] or 0
		table.insert(keys, key)
	end
	local act: any = { pose = keys[1].pose, keys = keys, every = solved.every, planted = true, hands = true }
	for k, v in pairs(more) do
		act[k] = v
	end
	local held = #solved.tools - (act.stays or 0)
	act.tool = if held > 0 then solved.tools[1] else nil
	act.set = if held > 1 then solved.tools[2] else nil
	act.more = if held > 2 then table.move(solved.tools, 3, held, 1, {}) else nil
	act.stood = table.move(solved.tools, held + 1, #solved.tools, 1, {})
	return act
end
acts.saw_near = crafted("saw_a", { together = true }) -- the one who has the saw; the other only holds on
acts.saw_far = crafted("saw_b", { together = true })
acts.peel_bark = crafted("peel", {})
acts.roll_log = crafted("roll", {})
acts.pole_raft = crafted("raft", { rides = true })
acts.stir_pot = crafted("cook", {})
acts.stamp_log = crafted("stamp", { rounds = 1, after = "fold" })
-- Astorre's square. The customers' acts run on the same clock as the ones who serve them.
acts.weigh_iron = crafted("weigh", {})
acts.fit_shoulder = crafted("fit", { together = true })
acts.be_fitted = crafted("aesir", { together = true })
acts.sell_lift = crafted("lift", {})
acts.wash_gold = crafted("wash", { burst = { kind = "suds", every = 1 / 0.95, phase = 0.5, at = { -1.2, -2.7, -2.3 } } })
acts.ring_bell = crafted("bell", { rounds = 2, after = "fold" })
acts.show_cloth = crafted("cloth", { together = true })
acts.feel_cloth = crafted("cust", { together = true })
acts.turn_glass = crafted("ward", { stays = 2, rounds = 1, after = "guard_square" })

-- Everyday tools, in every town: with one hand on it or two, the tool is where the work is. upright = the legs stay straight enough for a long skirt.
acts.hammer = crafted("hammer", { upright = true, burst = { kind = "sparks", every = 1 / 1.1, phase = 0.65 / 1.1, till = 3, at = { 0.25, 0.25, -1.85 } } }) -- three blows, then a look at the bar
acts.knock = crafted("knock", { upright = true })
acts.sweep = crafted("sweep", { upright = true })
acts.rake = crafted("rake", { upright = true, burst = { kind = "straw", every = 1 / 2.5, phase = 0.3, at = { -1.3, -2.9, -3 } } })
-- Brewham: the paddle slowly round an open vat, and the malt turned with a wide shovel. The map sets the vat and the heap in front of them (BREWHAM-PROPS.md).
acts.stir_vat = crafted("vat", { upright = true, burst = { kind = "steam", every = 1 / 1.6, phase = 0.3, at = { 0, -0.7, -2.7 } } })
acts.shovel_malt = crafted("shovel", { burst = { kind = "straw", every = 1 / 4.4, phase = 0.68, at = { -1.7, -1.9, -2.7 } } })
-- The baker's tray and the greengrocer's basket, held out over the counter (acts.offer).
acts.offer_basket = { pose = acts.carry_basket.pose, swing = acts.offer.swing, tool = "basket" }
-- on one knee: a coin set in the mortar of the road and pushed down twice; mortar drawn along a wall
acts.press = crafted("press", { planted = false, kneel = true })
acts.lay = crafted("lay", { planted = false, kneel = true })

-- The woods and fields along the golden road. What they pick up comes out of a heap and goes onto another: the map puts both there.
acts.warn_off = crafted("warn", { upright = true }) -- a flat palm against whoever comes, the stick across the way in
acts.lean_crook = crafted("lean", {})
-- waits: how much longer they look round, sheaf by sheaf, so nobody works like a clock
acts.bind_sheaf = crafted("bind", { waits = { at = 9.1, long = { 0.4, 2.6, 0, 1.5, 3.4 } }, burst = { kind = "straw", every = 1 / 10.4, phase = 0.585, at = { 0.1, -0.6, -1.5 } } })
acts.load_sheaf = crafted("load", { burst = { kind = "straw", every = 1 / 6.6, phase = 0.63, at = { 0, 1.9, -3.8 } } }) -- it lands on the wagon
acts.stack_wood = crafted("stack", { waits = { at = 6.8, long = { 1.9, 0, 3.1, 0.7 } } })
acts.lay_turf = crafted("turf", {})
acts.rake_coal = crafted("coal", { burst = { kind = "soot", every = 1 / 2.9, phase = 0.5, at = { -0.6, -2.7, -2.8 } } })
acts.tend_hives = crafted("bees", { burst = { kind = "steam", every = 1 / 1.3, phase = 0.3, at = { 0.7, 0.2, -2.1 } } }) -- the smoke pot's thin smoke

-- The woman of Brewham in the old war's wood: a bunch out of the basket and down at the statue's feet, on both knees; then on her feet, hands folded.
acts.lay_flowers = crafted("flower", { planted = false, kneel = true, solemn = true, rounds = 5, after = "mourn" })
acts.mourn = crafted("mourn", { upright = true, solemn = true })
acts.tie_ribbon = crafted("ribbon", { upright = true, rounds = 2, after = "stand" }) -- round the shaft of the spear, 1.6 studs in front of her
acts.carry_flowers = { pose = { LS = { 8, 0, -11 }, LE = { 14, 0, 0 }, W = { 0, 0, 3 } }, tool = "flowers" }
acts.carry_flowers_bare = { pose = acts.carry_flowers.pose, tool = "flowers_bare" }

-- Axholm, the foresters' town. The split trunk, the oar, the kettle and the heaps they work at stand in the place (tools/life/place_axholm_props.lua).
acts.shave_oar = crafted("shave", { upright = true, burst = { kind = "straw", every = 1 / 1.5, phase = 0.4, till = 6, at = { 0, 0, -1.7 } } }) -- a curl of pine at every pull
acts.stir_tar = crafted("tar", { burst = { kind = "soot", every = 1 / 3.6, phase = 0.3, at = { 0.1, 0.4, -2.45 } } })
acts.plant_pine = crafted("plant", { planted = false, kneel = true })
acts.sound_log = crafted("sound", { upright = true, waits = { at = 5.4, long = { 0, 1.8, 0.6, 2.4 } } }) -- three knocks, the ear to it; a sound trunk rings
acts.rake_low = crafted("rake_low", { upright = true, burst = { kind = "straw", every = 1 / 2.5, phase = 0.3, at = { -1.1, -2.2, -2.8 } } })
acts.stack_wood_tall = crafted("stack_tall", { waits = { at = 6.8, long = { 0, 2.6, 0.9, 1.8 } } })
-- sitting, something small between both hands; the eyes come up from it now and then
local function handwork(arms: { [string]: { number } }, swing: { [string]: { number } }, tool: string, set: string?): Act
	return { pose = sitting(arms), swing = swing, sit = true, tool = tool, set = set }
end
acts.knit = handwork({ RS = { 36, 34, 0 }, RE = { 70, 0, 0 }, LS = { 36, -34, 0 }, LE = { 70, 0, 0 }, W = { -4, 0, 0 }, N = { -14, 0, 0 } },
	{ RE = { 5, 0, 0, 1.3, 0 }, LE = { 5, 0, 0, 1.3, 0.5 }, RS = { 0, 3, 0, 1.3, 0.25 }, N = { 6, 8, 0, 0.07, 0 } }, "knitting")
acts.carve = handwork({ RS = { 24, 32, 0 }, RE = { 56, 0, 0 }, LS = { 24, -32, 0 }, LE = { 56, 0, 0 }, W = { -6, 0, 0 }, N = { -16, 0, 0 } },
	{ RS = { 3, 7, 0, 0.55, 0 }, RE = { 7, 0, 0, 0.55, 0.2 }, N = { 8, 10, 0, 0.05, 0 } }, "toy_boat")
acts.sew_sail = handwork({ RS = { 24, 24, 0 }, RE = { 62, 0, 0 }, LS = { 24, -24, 0 }, LE = { 62, 0, 0 }, W = { -7, 0, 0 }, N = { -18, 0, 0 } },
	{ RS = { 9, -5, 0, 0.42, 0 }, RE = { 14, 0, 0, 0.42, 0.1 }, N = { 4, 5, 0, 0.42, 0.2 } }, "sail_cloth")
acts.mend_pot = handwork({ RS = { 34, 14, 0 }, RE = { 64, 0, 0 }, LS = { 30, -22, 0 }, LE = { 48, 0, 0 }, W = { -9, 0, 0 }, N = { -18, 0, 0 } },
	{ RE = { 13, 0, 0, 1.2, 0 }, N = { 3, 8, 0, 0.08, 0 } }, "small_hammer", "lap_pail")
acts.mend_pot.more = { "stool" }
-- on the hall's sill, forearms on the knees, hands empty: only the head follows whoever passes
acts.sit_watch = { pose = sitting({ RS = { 40, 14, 0 }, RE = { 24, 0, 0 }, LS = { 40, -14, 0 }, LE = { 24, 0, 0 }, W = { -9, 0, 0 }, N = { 4, 0, 0 } }), swing = { N = { 2, 16, 0, 0.035, 0 }, W = { 1, 0, 0, 0.12, 0 } }, sit = true }
-- a fox laid over both arms, turned to whoever stops
acts.show_pelt = { pose = { RS = { 40, 26, 0 }, RE = { 42, 0, 0 }, LS = { 40, -26, 0 }, LE = { 42, 0, 0 }, W = { 2, 0, 0 } }, swing = { W = { 0, 6, 0, 0.08, 0 }, N = { 4, 14, 0, 0.11, 0.2 } }, tool = "pelt" }
acts.carry_pelt = { pose = acts.show_pelt.pose, tool = "pelt" }
-- the gate: a plain ash staff, its foot on the ground
acts.guard_gate = { pose = acts.guard.pose, swing = acts.guard.swing, tool = "ash_staff" }
acts.carry_ash_staff = { pose = acts.carry_staff.pose, tool = "ash_staff" }
-- chalk on the wagon's board: small quick strokes, a step back with the head to see what it has become
acts.draw_board = { pose = { RS = { 66, 6, 0 }, RE = { 22, 0, 0 }, LS = { 6, 0, -6 }, LE = { 18, 0, 0 }, N = { 4, 0, 0 } },
	swing = { RS = { 8, 12, 0, 0.37, 0 }, RE = { 9, 0, 0, 0.83, 0.2 }, N = { 3, 7, 6, 0.09, 0 } }, tool = "chalk" }
-- the new boat, high over the head, through every wave there is
acts.sail_boat = { pose = { RS = { 150, 0, 8 }, RE = { 14, 0, 0 }, LS = { 14, 0, -14 }, LE = { 20, 0, 0 }, N = { 14, -10, 0 } },
	swing = { RS = { 12, 16, 0, 0.45, 0 }, W = { 0, 14, 4, 0.22, 0 }, N = { 0, 12, 0, 0.22, 0.05 } }, tool = "boat_up" }
acts.carry_boat = { pose = acts.sail_boat.pose, tool = "boat_up" }
-- low in the beds: one hand between the leaves, the other parts them
acts.pick_low = { pose = { W = { -40, 0, 0 }, N = { 12, 0, 0 }, RS = { 60, 10, 0 }, RE = { 14, 0, 0 }, LS = { 52, -14, 0 }, LE = { 26, 0, 0 }, LH = { 30, 0, -5 }, LK = { -34, 0, 0 }, RH = { 16, 0, 5 }, RK = { -34, 0, 0 } },
	swing = { RS = { 14, 6, 0, 0.36, 0 }, RE = { 16, 0, 0, 0.36, 0.3 }, LS = { 5, 5, 0, 0.18, 0 }, W = { 3, 5, 0, 0.09, 0 }, N = { 3, 8, 0, 0.09, 0.3 } }, planted = true }
-- on the way: two full pails; a plank on the right shoulder; a young pine with its ball of earth
acts.carry_pails = { pose = { LS = { 6, 0, -9 }, LE = { 8, 0, 0 }, RS = { 6, 0, 9 }, RE = { 8, 0, 0 } }, tool = "pail", set = "pail_right" }
acts.carry_plank = { pose = acts.carry_pole.pose, tool = "plank" }
acts.carry_seedling = { pose = { RS = { 42, 36, 0 }, RE = { 28, 0, 0 }, LS = { 42, -36, 0 }, LE = { 28, 0, 0 } }, tool = "seedling_held" }

-- Lumengard: seven faiths and the grey keep supply one Wall. The block, the slabs, the lime, the vessel and the bell's rope stand in the place (tools/life/place_lumengard_props.lua).
acts.cut_block = crafted("block", { burst = { kind = "dust", every = 1 / 2.9, phase = 2 / 2.9, till = 8, at = { 0, -1, -3.1 } } }) -- a row along the dressed edge, then the dust blown off
acts.cut_name = crafted("name", { upright = true, waits = { at = 8.3, long = { 0.6, 2.2, 0, 1.4 } } }) -- three light blows to a stroke, then it is read over
acts.paint_name = crafted("paint", { upright = true, waits = { at = 8.7, long = { 0, 1.2, 0.5 } } })
acts.mix_lime = crafted("mix", {})
acts.rake_ash = crafted("ash", { burst = { kind = "soot", every = 1 / 7, phase = 2.8 / 7, at = { -0.6, -2.5, -3 } } }) -- and a look whether it still smokes
acts.true_wheel = crafted("wheel", { stays = 1 }) -- rolled a hand's breadth left and right, the eye along the rim; it goes on standing there without her
acts.ring_shift = crafted("bellrope", { rounds = 12, after = "fold" })
acts.grind = crafted("grind", { upright = true })
acts.fill_vessel = crafted("vessel", { upright = true, solemn = true }) -- both palms on its shoulders
-- things held between both hands while they stand, and the same on the way
local function held(name: string, tool: string, arms: { number }, swing: { [string]: { number } }?)
	local pose = { RS = { arms[1], arms[2], 0 }, RE = { arms[3], 0, 0 }, LS = { arms[1], -arms[2], 0 }, LE = { arms[3], 0, 0 }, W = { 2, 0, 0 } }
	acts["carry_" .. name] = { pose = pose, tool = tool }
	acts["hold_" .. name] = { pose = pose, swing = swing or { N = { 3, 14, 0, 0.09, 0 }, W = { 0, 4, 0, 0.06, 0.3 } }, tool = tool }
end
held("plan", "plan", { 27.2, 29.5, 55.2 }, { N = { 5, 9, 0, 0.07, 0 }, W = { 0, 5, 0, 0.04, 0 } })
acts.hold_plan.pose = table.clone(acts.hold_plan.pose)
acts.hold_plan.pose.N = { -12, 0, 0 }
held("bricks", "bricks", { 16, 31.5, 49.8 })
held("blankets", "blankets", { 23.1, 39.5, 40.5 })
held("reports", "reports", { 27, 45.2, 52.3 })
held("petition", "petition", { 23.7, 39.5, 50.1 })
held("hay", "hay", { 19.5, 37.4, 48.8 })
held("fish", "fish_pole", { 23.3, 11.8, 67.1 })
acts.carry_sack = { pose = { RS = { 63.5, 8, 0 }, RE = { 59.5, 0, 0 }, W = { 0, 0, -3 }, N = { 0, 0, 6 } }, tool = "sack" } -- on the right shoulder, held by its neck
acts.carry_ember = { pose = { RS = { 10, 4, 12 }, RE = { 12, 0, 0 }, W = { 0, 0, -3 } }, tool = "ember_pot" }
acts.hold_ember = { pose = acts.carry_ember.pose, swing = { N = { 4, 12, 0, 0.07, 0 } }, tool = "ember_pot" }
acts.carry_straps = { pose = { RS = { 7.4, 45, 0 }, RE = { 130, 0, 0 }, LS = { 7.4, -45, 0 }, LE = { 130, 0, 0 }, W = { -10, 0, 0 }, N = { 6, 0, 0 } } } -- thumbs under the straps of the basket on the back
acts.carry_hook = { pose = acts.carry_staff.pose, tool = "ash_hook_up" }
acts.hold_hook = { pose = acts.guard.pose, swing = acts.guard.swing, tool = "ash_hook_up" }
-- the sand runs, somebody prays; the other hand keeps count
acts.time_prayer = { pose = { RS = { 24.4, 34.4, 0 }, RE = { 55.9, 0, 0 }, LS = { 8, 0, -5 }, LE = { 22, 0, 0 }, N = { -6, 0, 0 } },
	swing = { N = { 6, 9, 0, 0.05, 0 }, LE = { 6, 0, 0, 0.5, 0 } }, tool = "hourglass" }
-- the Inquisition: hands shut before the coat, or one on the register at the hip, and only the eyes at work
acts.wait_shut = { pose = { RS = { 20.6, 62, 0 }, RE = { 43.8, 0, 0 }, LS = { 19, -62, 0 }, LE = { 47, 0, 0 } }, swing = { N = { 0, 18, 0, 0.045, 0 } } }
acts.keep_register = { pose = { RS = { 18.8, 56, 0 }, RE = { 59.9, 0, 0 }, LS = { 4, 0, -6 }, LE = { 12, 0, 0 } }, swing = { N = { 1, 24, 0, 0.055, 0 }, W = { 0, 4, 0, 0.055, 0.1 } } }
-- a seat at the council's table: shut hands in the lap and a long look round, or the names of the dead read from a sheet
acts.sit_council = { pose = sitting({ RS = { 30, 24, 0 }, RE = { 44, 0, 0 }, LS = { 30, -24, 0 }, LE = { 44, 0, 0 }, W = { -2, 0, 0 } }), swing = { N = { 2, 24, 0, 0.05, 0 }, W = { 1, 3, 0, 0.04, 0 } }, sit = true }
acts.sit_names = { pose = sitting({ RS = { 38, 31, 0 }, RE = { 42, 0, 0 }, LS = { 38, -31, 0 }, LE = { 42, 0, 0 }, W = { -3, 0, 0 }, N = { -14, 0, 0 } }), swing = { N = { 5, 6, 0, 0.08, 0 } }, sit = true, tool = "reports_lap" }

return acts
