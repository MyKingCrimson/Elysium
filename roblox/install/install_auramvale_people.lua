-- Purpose: the people of the coin road in Auramvale (and the fishing bay's and Siren's End's) (made by roblox/tools/build_install_people.py; do not edit).
--   Studio, EDIT mode, once, BEFORE the marker auramvale.coin_road is set; safe to run again. Daily life stays as it is: off or on.
--   Looks first, then writes: if one script is not the one it expects, nothing at all is changed.
-- Dependencies: the lore system of Dec 23 2026. Report: ServerStorage.AuramvalePeopleReport.
local WHERE = {
	shared = game:GetService("ReplicatedStorage"):FindFirstChild("Lore"),
	story = game:GetService("ServerStorage"):FindFirstChild("Lore"),
	server = game:GetService("ServerScriptService"),
	ambient = game:GetService("ServerStorage"):FindFirstChild("Lore") and game:GetService("ServerStorage").Lore:FindFirstChild("Data"):FindFirstChild("ambient"),
	client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"),
}
local SCRIPTS = {
	{ where = "shared", name = "LifeActs", known = { 25904825, 94010113, 242991897, 331870461, 574596423, 835812184, 904715353, 1081367836, 1097222594, 1870370095 }, awake = [=[
return acts]=], asleep = [=[
return { stand = acts.stand, greet = { pose = {} } }]=],
		text = [=[
--!strict
-- Purpose: how townsfolk look while they do something: a resting pose per act plus small swings, laid over the movement
--   layer (Locomotion) that already breathes, walks and looks about.
-- Dependencies: none (pure data). Joint keys and signs are WeaponAnims.Joints: +x lifts an arm or a thigh forward, +y turns to
--   their left (so RS +y and LS -y bring the hands together), +z swings a limb to their right.
-- tool = the LifeProps entry in their hand, set = one in front of them; burst = sparks or straw once per swing: kind (LoreUiConfig.Life.Bursts), every = swings
--   per second, phase = when in the swing, at = studs from the body's middle (x right, y up, z back).
-- together = everybody at it moves on the shared clock, both hands on one rope and the eyes on the work; planted = the hips sink until the feet
--   are on the ground; front = the hand nearer to the net.
-- keys = poses on a timeline instead of swings, for work with a beginning and an end: every key names all joints it shares with `pose`; flow = passes
--   through without stopping. every = seconds until it begins again, on the shared clock; once = it is done one time from the moment they arrive, then
--   they just stand. walks = { from, to, { studs forward, one per round } }: a step between two seconds of the round (with once: the one step). lid = how far the shutter they
--   push stands open, in degrees (LifeFx.shutters).
-- Public API: LifeActs[act] = { pose = { [joint] = { x, y, z } }, swing = { [joint] = { x, y, z, perSecond, phase } }?, sit = true?, kneel = true?, ground = true?, tool?, set?, burst? }.

export type Act = { pose: { [string]: { number } }, swing: { [string]: { number } }?, sit: boolean?, kneel: boolean?, ground: boolean?, tool: string?, set: string?, burst: Burst?, together: boolean?, planted: boolean?, front: string?,
	keys: { Key }?, every: number?, once: number?, walks: { from: number, to: number, studs: { number } }? }
export type Key = { at: number, pose: { [string]: { number } }, flow: boolean?, lid: number? }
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
-- hinge, 8.08 studs up, leaf 3.6: the fork stays on its edge, the pole runs along the right side). In the evening the same the other way round.
local PUSH: { Key } = {
	{ at = 0, lid = 6.9, pose = { LS = { 79.5, -36.9, 0 }, LE = { 0.4, 0, 0 }, RS = { 10.5, 41.5, 0 }, RE = { 88.2, 0, 0 }, N = { 15.4, 34.9, 4.6 }, RH = { 21.8, 0, 3 }, RK = { -53.5, 0, 0 }, LH = { 40.5, 0, -3 }, LK = { -53.5, 0, 0 }, RA = { 31.6, 0, 0 }, LA = { 13, 0, 0 }, W = { -12.4, -46.5, -7.7 } } },
	{ at = 0.5, lid = 6.9, flow = true, pose = { LS = { 79.5, -36.9, 0 }, LE = { 0.4, 0, 0 }, RS = { 10.5, 41.5, 0 }, RE = { 88.2, 0, 0 }, N = { 15.4, 34.9, 4.6 }, RH = { 21.8, 0, 3 }, RK = { -53.5, 0, 0 }, LH = { 40.5, 0, -3 }, LK = { -53.5, 0, 0 }, RA = { 31.6, 0, 0 }, LA = { 13, 0, 0 }, W = { -12.4, -46.5, -7.7 } } },
	{ at = 0.62, lid = 8.6, flow = true, pose = { LS = { 77.9, -38.6, 0 }, LE = { 0, 0, 0 }, RS = { 8.2, 40.6, 0 }, RE = { 87.5, 0, 0 }, N = { 16.3, 35.7, 4.6 }, RH = { 22.3, 0, 3 }, RK = { -54.3, 0, 0 }, LH = { 40.5, 0, -3 }, LK = { -53.5, 0, 0 }, RA = { 32, 0, 0 }, LA = { 13, 0, 0 }, W = { -12.4, -47.6, -7.7 } } },
	{ at = 0.75, lid = 12.3, flow = true, pose = { LS = { 76.4, -43.3, 0 }, LE = { 0, 0, 0 }, RS = { 1.9, 40.1, 0 }, RE = { 91.8, 0, 0 }, N = { 17.1, 35.7, 4.7 }, RH = { 28.6, 0, 3 }, RK = { -69.8, 0, 0 }, LH = { 40.9, 0, -3 }, LK = { -53, 0, 0 }, RA = { 41.2, 0, 0 }, LA = { 12.1, 0, 0 }, W = { -12.1, -47.7, -7.9 } } },
	{ at = 0.88, lid = 16, flow = true, pose = { LS = { 75.1, -45.6, 0 }, LE = { 0, 0, 0 }, RS = { -0.6, 38.3, 0 }, RE = { 91.8, 0, 0 }, N = { 17.9, 37.4, 5 }, RH = { 25.4, 0, 3 }, RK = { -73.4, 0, 0 }, LH = { 41.7, 0, -3 }, LK = { -51.8, 0, 0 }, RA = { 48, 0, 0 }, LA = { 10.1, 0, 0 }, W = { -12, -49.9, -8.3 } } },
	{ at = 1, lid = 17.7, flow = true, pose = { LS = { 75.2, -45.6, 0 }, LE = { 0, 0, 0 }, RS = { -0.7, 38.4, 0 }, RE = { 91.5, 0, 0 }, N = { 18.8, 37.2, 5 }, RH = { 16.5, 0, 3 }, RK = { -65, 0, 0 }, LH = { 42.6, 0, -3 }, LK = { -49.6, 0, 0 }, RA = { 48.5, 0, 0 }, LA = { 7, 0, 0 }, W = { -12, -49.6, -8.3 } } },
	{ at = 1.12, lid = 18.3, flow = true, pose = { LS = { 75.5, -44.2, 0 }, LE = { 0.3, 0, 0 }, RS = { 0.3, 39.5, 0 }, RE = { 90.5, 0, 0 }, N = { 19.7, 36.1, 4.8 }, RH = { 6.4, 0, 3 }, RK = { -47.5, 0, 0 }, LH = { 43.2, 0, -3 }, LK = { -46.1, 0, 0 }, RA = { 41.1, 0, 0 }, LA = { 2.9, 0, 0 }, W = { -12.1, -48.1, -8 } } },
	{ at = 1.25, lid = 21.6, flow = true, pose = { LS = { 75.3, -44.8, 0 }, LE = { 0.2, 0, 0 }, RS = { -0, 39.2, 0 }, RE = { 90.2, 0, 0 }, N = { 20.4, 36.3, 4.9 }, RH = { 6.9, 0, 3 }, RK = { -42.9, 0, 0 }, LH = { 49, 0, -3 }, LK = { -50.9, 0, 0 }, RA = { 36, 0, 0 }, LA = { 1.9, 0, 0 }, W = { -11.7, -48.4, -8.2 } } },
	{ at = 1.38, lid = 26.8, flow = true, pose = { LS = { 74.5, -46.5, 0 }, LE = { 0, 0, 0 }, RS = { -1.3, 38.3, 0 }, RE = { 89.1, 0, 0 }, N = { 21.1, 37.3, 5.1 }, RH = { 12.4, 0, 3 }, RK = { -46.6, 0, 0 }, LH = { 57.7, 0, -3 }, LK = { -68.4, 0, 0 }, RA = { 34.2, 0, 0 }, LA = { 10.7, 0, 0 }, W = { -11.3, -49.8, -8.5 } } },
	{ at = 1.5, lid = 33.1, flow = true, pose = { LS = { 73.5, -48.4, 0 }, LE = { 0, 0, 0 }, RS = { -3.2, 37.5, 0 }, RE = { 86.8, 0, 0 }, N = { 21.8, 38.4, 5.2 }, RH = { 17.2, 0, 3 }, RK = { -48.9, 0, 0 }, LH = { 55.6, 0, -3 }, LK = { -75.8, 0, 0 }, RA = { 31.6, 0, 0 }, LA = { 20.2, 0, 0 }, W = { -11.1, -51.2, -8.7 } } },
	{ at = 1.62, lid = 39.3, flow = true, pose = { LS = { 73.4, -49.8, 0 }, LE = { 0, 0, 0 }, RS = { -3.5, 37.3, 0 }, RE = { 83.5, 0, 0 }, N = { 22.8, 38.5, 5.2 }, RH = { 21.3, 0, 3 }, RK = { -49.9, 0, 0 }, LH = { 45, 0, -3 }, LK = { -69.4, 0, 0 }, RA = { 28.6, 0, 0 }, LA = { 24.4, 0, 0 }, W = { -11.2, -51.4, -8.7 } } },
	{ at = 1.75, lid = 44.6, flow = true, pose = { LS = { 74.2, -50.3, 0 }, LE = { 0.2, 0, 0 }, RS = { -3.4, 37.2, 0 }, RE = { 83, 0, 0 }, N = { 23.5, 37.9, 5.2 }, RH = { 24.5, 0, 3 }, RK = { -49.7, 0, 0 }, LH = { 32.3, 0, -3 }, LK = { -50.1, 0, 0 }, RA = { 25.2, 0, 0 }, LA = { 17.9, 0, 0 }, W = { -10.8, -50.5, -8.6 } } },
	{ at = 1.88, lid = 47.9, flow = true, pose = { LS = { 75.2, -49.9, 0 }, LE = { 0.7, 0, 0 }, RS = { -3, 37.2, 0 }, RE = { 82.8, 0, 0 }, N = { 24.3, 37, 5 }, RH = { 33.7, 0, 3 }, RK = { -61.8, 0, 0 }, LH = { 33.4, 0, -3 }, LK = { -47.2, 0, 0 }, RA = { 28.1, 0, 0 }, LA = { 13.8, 0, 0 }, W = { -10.7, -49.4, -8.3 } } },
	{ at = 2, lid = 48.5, flow = true, pose = { LS = { 76, -48.9, 0 }, LE = { 1.2, 0, 0 }, RS = { -2, 37.6, 0 }, RE = { 83, 0, 0 }, N = { 25.4, 36, 4.8 }, RH = { 38.6, 0, 3 }, RK = { -72.5, 0, 0 }, LH = { 33.6, 0, -3 }, LK = { -43.8, 0, 0 }, RA = { 33.9, 0, 0 }, LA = { 10.2, 0, 0 }, W = { -11, -48.1, -8.1 } } },
	{ at = 2.12, lid = 48.6, flow = true, pose = { LS = { 76.7, -48.4, 0 }, LE = { 1.3, 0, 0 }, RS = { -0.1, 38.6, 0 }, RE = { 83.3, 0, 0 }, N = { 26.7, 35, 5 }, RH = { 33.2, 0, 3 }, RK = { -68.7, 0, 0 }, LH = { 33.1, 0, -3 }, LK = { -40.2, 0, 0 }, RA = { 35.6, 0, 0 }, LA = { 7.1, 0, 0 }, W = { -11.6, -46.6, -8.3 } } },
	{ at = 2.25, lid = 51.1, flow = true, pose = { LS = { 77.2, -48.7, 0 }, LE = { 1.4, 0, 0 }, RS = { 0.6, 38.4, 0 }, RE = { 81.8, 0, 0 }, N = { 27.8, 34.7, 5.1 }, RH = { 20.2, 0, 3 }, RK = { -50, 0, 0 }, LH = { 32, 0, -3 }, LK = { -37.1, 0, 0 }, RA = { 29.8, 0, 0 }, LA = { 5.1, 0, 0 }, W = { -12, -46.3, -8.4 } } },
	{ at = 2.38, lid = 56.4, flow = true, pose = { LS = { 77.5, -49.2, 0 }, LE = { 0.4, 0, 0 }, RS = { 4.3, 40, 0 }, RE = { 73.3, 0, 0 }, N = { 28.8, 33.4, 5 }, RH = { 12.4, 0, 3 }, RK = { -36.6, 0, 0 }, LH = { 30.6, 0, -3 }, LK = { -34.7, 0, 0 }, RA = { 24.1, 0, 0 }, LA = { 4.1, 0, 0 }, W = { -12.2, -44.5, -8.3 } } },
	{ at = 2.5, lid = 63.3, flow = true, pose = { LS = { 80.2, -49.9, 0 }, LE = { 1.8, 0, 0 }, RS = { 3.2, 39.3, 0 }, RE = { 79.2, 0, 0 }, N = { 28.2, 32.3, 5 }, RH = { 11.2, 0, 3 }, RK = { -34.5, 0, 0 }, LH = { 29.3, 0, -3 }, LK = { -32.5, 0, 0 }, RA = { 23.2, 0, 0 }, LA = { 3.2, 0, 0 }, W = { -9.6, -43.1, -8.3 } } },
	{ at = 2.62, lid = 70.6, flow = true, pose = { LS = { 84.4, -49.8, 0 }, LE = { 4.7, 0, 0 }, RS = { 4.6, 39, 0 }, RE = { 81.8, 0, 0 }, N = { 28.9, 30.7, 4.8 }, RH = { 10.2, 0, 3 }, RK = { -32.6, 0, 0 }, LH = { 28.1, 0, -3 }, LK = { -30.5, 0, 0 }, RA = { 22.4, 0, 0 }, LA = { 2.5, 0, 0 }, W = { -9.3, -41, -8 } } },
	{ at = 2.75, lid = 77.2, flow = true, pose = { LS = { 90.1, -49, 0 }, LE = { 7.4, 0, 0 }, RS = { 6.2, 39.5, 0 }, RE = { 78.6, 0, 0 }, N = { 30.7, 29.5, 4.4 }, RH = { 9.3, 0, 3 }, RK = { -31.1, 0, 0 }, LH = { 27.1, 0, -3 }, LK = { -28.9, 0, 0 }, RA = { 21.7, 0, 0 }, LA = { 1.8, 0, 0 }, W = { -10.9, -39.3, -7.4 } } },
	{ at = 2.88, lid = 82, flow = true, pose = { LS = { 94.9, -47.3, 0 }, LE = { 9.3, 0, 0 }, RS = { 8.6, 41.3, 0 }, RE = { 77.8, 0, 0 }, N = { 31.4, 29, 4.3 }, RH = { 8.8, 0, 3 }, RK = { -30.1, 0, 0 }, LH = { 26.4, 0, -3 }, LK = { -27.8, 0, 0 }, RA = { 21.3, 0, 0 }, LA = { 1.4, 0, 0 }, W = { -10.4, -38.7, -7.2 } } },
	{ at = 3, lid = 83.9, pose = { LS = { 97.1, -46.2, 0 }, LE = { 9.6, 0, 0 }, RS = { 10, 42.1, 0 }, RE = { 77.6, 0, 0 }, N = { 32, 29.1, 4.4 }, RH = { 8.6, 0, 3 }, RK = { -29.7, 0, 0 }, LH = { 26.2, 0, -3 }, LK = { -27.4, 0, 0 }, RA = { 21.1, 0, 0 }, LA = { 1.2, 0, 0 }, W = { -10.1, -38.7, -7.3 } } },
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
acts.odds = { pose = { LS = { 61, -33, 0 }, LE = { 4.5, 0, 0 }, RS = { 44, 8, 0 }, RE = { 84, 0, 0 }, W = { 2, 0, 0 }, N = { 3, 0, 0 } },
	swing = { RS = { 16, 10, 0, 0.55, 0 }, RE = { 14, 0, 0, 1.1, 0.2 }, W = { 0, 6, 0, 0.11, 0 }, N = { 4, 18, 0, 0.13, 0.3 } }, tool = "slate", set = "chalk" }
-- The city watch: a plain staff beside them, its foot on the ground.
acts.guard = { pose = { RS = { 25.4, -2.3, 0 }, RE = { 44, 0, 0 }, LS = { 4, 0, -5 }, LE = { 8, 0, 0 } }, swing = { N = { 0, 22, 0, 0.05, 0 } }, tool = "watch_staff" }
acts.carry_staff = { pose = { RS = { 25.4, -2.3, 0 }, RE = { 44, 0, 0 } }, tool = "watch_staff" }
-- The folded stall in both arms.
acts.carry_roll = { pose = { RS = { 34.4, 26.4, 0 }, RE = { 32.1, 0, 0 }, LS = { 34.4, -26.4, 0 }, LE = { 32.1, 0, 0 }, W = { -4, 0, 0 }, N = { -6, 0, 0 } }, tool = "roll" }
-- A cask in two slings under the pole. Walked 5.6 studs apart, the fist closed round the pole in front of the shoulder.
acts.carry_cask = { pose = { RS = { 53.1, 4.7, 0 }, RE = { 83, 0, 0 }, W = { -2, 0, 0 } }, tool = "cask_pole", set = "cask" }
acts.carry_cask_rear = { pose = { RS = { 53.1, 2.4, 0 }, RE = { 83.2, 0, 0 }, W = { -2, 0, 0 } } }
acts.carry_cask_bare = { pose = acts.carry_cask.pose, tool = "cask_pole" }
acts.carry_cask_bare_rear = acts.carry_cask_rear

-- A passer-by greeted: the right hand goes up once (LoreClient fades it in and out over whatever else is going on).
acts.greet = { pose = { RS = { 128, 0, 16 }, RE = { 34, 0, 0 } }, swing = { RE = { 14, 0, 8, 1.6, 0 } } }

-- the same, where the place has nothing to sit on: they bring a stool
for _, name in ipairs({ "mend", "sit", "sit_talk" }) do
	local own = table.clone(acts[name])
	own.set = "stool"
	acts[name .. "_stool"] = own
end

return acts
]=] },
	{ where = "shared", name = "LifeData", known = { 5651449, 247436796, 534702336, 537958795, 705674070, 1150113289, 1232565242, 1689866140, 1690677912, 1986865402 }, awake = [=[
return { towns = towns, standing = standing, walk = WALK }]=], asleep = [=[
return { towns = {}, standing = {}, walk = WALK }]=],
		text = [=[
--!strict
-- Purpose: the day plans of townsfolk, animals and wagons: who is where at which hour, and what they do there.
-- Dependencies: none (pure data). Spots and lanes come from LifeMaps, acts from LifeActs, the sums from LifePath.
-- Public API: returns { towns = { [town] = Town }, standing = { [spawn id] = { { hour, act } } }, walk = studs per second }.
--
-- A plan is a list of { hour they set off, spot (or a list to pick one from each day), what they do there, what they carry there? }; "home" means
-- indoors and out of sight. days = { plan, plan } alternates between days (a traveller goes up one day, back the next).
-- Dogs, oxen and wagons use the same rows: with = the one they follow, behind = studs, gait = true walks on legs. Sheep, cows
-- and hens that wander are in LifeMaps (graze). The model
-- they move carries the tag LifeMover and the attribute LifeId.
-- side = studs to the right of the lane's middle, so people who meet pass each other.
-- behind, without with = seconds after the other child in a game of "play".
-- cover = the door they run to when it rains; without one they stay out in it.
-- People who belong to a quest never leave the place the quest names: they only change what they do there.

export type Person = { speed: number?, day: { { any } }?, days: { { { any } } }?, with: string?, behind: number?, side: number?, gait: boolean?, cover: string? }
-- haul = a net on a rope: its people from the net backwards, hours = { they begin, it lies on the beach, it is gone }, the last place of its knot (on
-- the ground), yaw = towards the sea, slope = studs up per stud inland, out = studs it starts further out; along the rope, studs behind the knot:
-- coil = the loose end, post = what it is made fast to; beat = pulls per second (as in LifeActs), knot = its height, leaps = where fish jump.
export type Haul = { people: { string }, hours: { { number } }, x: number, y: number, z: number, yaw: number, slope: number, out: number, coil: number, post: number, beat: number, knot: number, leaps: { { number } } }
export type Town = { needs: string, people: { [string]: Person }, haul: Haul? } -- needs: a place the map must mark before the plan runs

-- A day of the same few stops over and over: { from, to?, every?, stops with their hour counted from the start of the round }.
-- Coming from indoors nobody carries a load for two, so the first way of a run is empty-handed.
local function rounds(...: { [any]: any }): { { any } }
	local day = {}
	for _, run in ipairs({ ... }) do
		for hour = run.from, run.to or run.from, run.every or 1 do
			for i, s in ipairs(run) do
				table.insert(day, { hour + s[1], s[2], s[3], if hour == run.from and i == 1 then nil else s[4] })
			end
		end
	end
	return day
end

local WALK = 5 -- studs per second: a stroll (a player runs at 16)

local towns: { [string]: Town } = {
	hearthholm = {
		needs = "hearthholm.graveyard",
		people = {
			joe = { speed = WALK, day = {
				{ 6, "tavern_door", "sweep" }, { 9, "tavern_door", "stand" }, { 16, "tavern_door", "talk" }, { 22, "tavern_door", "stand" },
			} },
			shrinekeeper = { speed = WALK, day = { { 5.5, "shrine", "pray" }, { 8, "shrine", "stand" }, { 14, "shrine", "talk" }, { 18, "shrine", "pray" } } },
			smith = { speed = WALK, day = { { 7, "forge", "hammer" }, { 12, "forge", "stand" }, { 13.5, "forge", "hammer" }, { 19, "forge", "talk" }, { 22, "forge", "stand" } } },
			-- the milk goes to the tavern while it is warm, morning and evening
			hh_villager_1 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 5.5, "dairy", "milk" }, { 8, "tavern_in", "talk", "pail" }, { 9.2, "stall", "trade" }, { 11, "gather_1", "sit" }, { 12.5, "well", "draw" },
				{ 14, "dairy", "milk" }, { 16.8, "tavern_in", "talk", "pail" }, { 18.3, "fire_3", "warm" }, { 19.5, "gather_2", "sit_talk" }, { 21, "door_1", "home" },
			} },
			hh_villager_2 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 7, "well", "draw" }, { 9, "bench_2", "sit" }, { 11.5, "gather_3", "sit" }, { 13.5, "stall", "trade" },
				{ 16, "well", "draw" }, { 17.2, "table_1", "drink" }, { 19, "gather_1", "sit_talk" }, { 21.5, "door_2", "home" },
			} },
			-- behind the counter from morning till the lamps are lit
			hh_stall = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6.8, "stall_keeper", "trade" }, { 12.2, "stall_keeper", "stand" }, { 13.2, "stall_keeper", "trade" },
				{ 18.6, "gather_5", "sit" }, { 21.4, "door_3", "home" },
			} },
			hh_farmhand = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6, "field_1", "rake" }, { 12, "table_2", "drink" }, { 13.5, { "field_2", "field_1" }, "rake" }, { 17.6, "table_2", "drink" }, { 19.3, "gather_4", "sit" }, { 22, "door_3", "home" },
			} },
			hh_fisher = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 4.5, "nets", "mend" }, { 9.5, "road_in", "trade", "catch" }, { 12, "nets", "mend" }, { 17, "table_3", "drink" },
				{ 19.6, "fire_1", "warm" }, { 20.8, "gather_11", "sit" }, { 23, "door_4", "home" },
			} },
			-- two who always have something to tell each other
			hh_talker_1 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 8, "chat_1", "talk" }, { 10.5, "chat_3", "stand" }, { 12.7, "chat_3", "talk" }, { 14.7, "bench_1", "sit" }, { 15.8, "chat_1", "talk" },
				{ 17.8, "lawn_bench_1", "sit" }, { 19.1, "gather_9", "sit_talk" }, { 21.8, "door_2", "home" },
			} },
			hh_talker_2 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 8.2, "chat_2", "talk" }, { 11.2, "stall", "trade" }, { 12.8, "chat_4", "talk" }, { 14.4, "well", "draw" }, { 15.7, "chat_2", "talk" },
				{ 17.9, "bench_1", "sit" }, { 19.2, "gather_10", "sit_talk" }, { 22, "door_1", "home" },
			} },
			hh_oldman = { speed = 3.4, side = 1, cover = "door_5", day = {
				{ 7.5, "lawn_bench_2", "sit" }, { 12, "gather_7", "sit" }, { 14.5, "lawn_bench_2", "sit" }, { 17.7, "gather_7", "sit_talk" }, { 21.6, "door_5", "home" },
			} },
			hh_child_1 = { speed = 7, side = 1, cover = "door_5", day = {
				{ 8.5, "play_1", "play" }, { 12, "door_5", "home" }, { 13, "play_1", "play" }, { 18.2, "gather_8", "sit" }, { 20.2, "door_5", "home" },
			} },
			hh_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_4", day = {
				{ 8.6, "play_2", "play" }, { 12.1, "door_4", "home" }, { 13.1, "play_2", "play" }, { 18.3, "gather_6", "sit" }, { 20, "door_4", "home" },
			} },
			-- baskets from the cart to the stall and back, the whole morning and again after noon
			hh_carrier = { speed = WALK, side = 1.5, cover = "door_4", day = {
				{ 7, "load_1", "stand" }, { 7.8, "load_2", "stand", "basket" }, { 8.4, "load_1", "stand" }, { 9, "load_2", "stand", "basket" }, { 9.6, "load_1", "stand" },
				{ 10.2, "load_2", "stand", "basket" }, { 10.8, "load_1", "stand" }, { 11.4, "load_2", "stand", "basket" }, { 12, "bench_1", "sit" }, { 14, "load_1", "stand" },
				{ 14.6, "load_2", "stand", "basket" }, { 15.2, "load_1", "stand" }, { 15.8, "load_2", "stand", "basket" }, { 16.4, "load_1", "stand" }, { 17, "load_2", "stand", "basket" },
				{ 17.8, "fire_2", "warm" }, { 19.4, "gather_12", "sit" }, { 21.4, "door_4", "home" },
			} },
			hh_waller = { speed = WALK, side = 1, cover = "door_5", day = {
				{ 7, "wall_work", "lay" }, { 11.8, "lawn_bench_1", "sit" }, { 13, "wall_work", "lay" }, { 17.8, "bench_2", "sit" }, { 19, "gather_3", "sit" }, { 21.9, "door_5", "home" },
			} },
			hearthholm_dog = { with = "hh_villager_1", behind = 5, side = 2.5, gait = true },
		},
	},
	-- The next three wait for their map file (spots and lanes) and the marker named in `needs`. Which spots: tools/life/spots-next-towns.md.
	brewham = {
		needs = "brewham.market",
		people = {
			-- the hop garden: pick until the basket is full, empty it at the bin, back to the rows
			br_hopper_1 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 6.5, "hop_1", "pick" }, { 8.8, "hop_bin", "stand", "basket" }, { 9.3, "hop_2", "pick" }, { 11.6, "hop_bin", "stand", "basket" }, { 12.2, "bench_1", "sit" },
				{ 13.3, "hop_1", "pick" }, { 16, "hop_bin", "stand", "basket" }, { 17.4, "table_1", "drink" }, { 20.6, "door_1", "home" },
			} },
			br_hopper_2 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 6.8, "hop_3", "pick" }, { 10, "hop_floor", "rake" }, { 12, "bench_2", "sit" }, { 13.2, "hop_3", "pick" }, { 15.2, "hop_floor", "rake" },
				{ 17.8, "table_2", "drink" }, { 21, "door_2", "home" },
			} },
			br_maltster = { speed = WALK, side = 1, cover = "malt_door", day = {
				{ 5.5, "malt_floor", "rake" }, { 9, "malt_door", "fold" }, { 10.5, "malt_floor", "rake" }, { 12.4, "table_3", "drink" }, { 13.8, "malt_floor", "rake" },
				{ 18, "table_3", "drink" }, { 22, "malt_door", "home" },
			} },
			br_cooper = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 7, "cooperage", "knock" }, { 11.8, "bench_3", "sit" }, { 13, "cooperage", "knock" }, { 17.2, "yard", "talk" }, { 18.6, "table_4", "drink" }, { 21.6, "door_3", "home" },
			} },
			br_market = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 6.5, "stall_keeper", "trade" }, { 12, "stall_keeper", "stand" }, { 13, "stall_keeper", "trade" }, { 18.4, "well", "draw" }, { 19.3, "door_4", "home" },
			} },
			br_buyer = { speed = WALK, side = 1, cover = "door_5", day = {
				{ 8, "stall_front", "trade" }, { 9.6, "door_5", "home", "basket" }, { 11, "well", "draw" }, { 12.3, "door_5", "home", "pail" }, { 14.2, "gate_talk_1", "talk" },
				{ 16.2, "stall_front", "trade" }, { 17.5, "door_5", "home", "basket" },
			} },
			br_drinker = { speed = 4.2, side = 1, cover = "tavern_in", day = {
				{ 9.5, "gate_talk_2", "fold" }, { 11.3, "table_5", "drink" }, { 14.1, "gate_talk_2", "talk" }, { 16.4, "table_5", "drink" }, { 22.5, "tavern_in", "home" },
			} },
			br_child_1 = { speed = 7, side = 1, cover = "door_4", day = { { 8.5, "play_1", "play" }, { 12, "door_4", "home" }, { 13.2, "play_1", "play" }, { 18.6, "door_4", "home" } } },
			br_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_5", day = { { 8.6, "play_2", "play" }, { 12.1, "door_5", "home" }, { 13.3, "play_2", "play" }, { 18.4, "door_5", "home" } } },
			brewham_dog = { with = "br_buyer", behind = 5, side = 2.5, gait = true },
		},
	},
	-- By day the humans work the vines and the press in front of the wine gate.
	vessina = {
		needs = "vessina.vineyard",
		people = {
			ve_picker_1 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 6, "vine_1", "pick" }, { 8.6, "press_in", "stand", "grapes" }, { 9.1, "vine_2", "pick" }, { 11.7, "press_in", "stand", "grapes" }, { 12.2, "bench_1", "sit" },
				{ 13.4, "vine_1", "pick" }, { 16.2, "press_in", "stand", "grapes" }, { 17, "bench_1", "sit_talk" }, { 19.4, "door_1", "home" },
			} },
			ve_picker_2 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 6.4, "vine_3", "pick" }, { 9.6, "press_in", "stand", "grapes" }, { 10.2, "vat", "tread" }, { 12.3, "bench_2", "sit" }, { 13.6, "vat", "tread" },
				{ 16.8, "bench_2", "sit_talk" }, { 19.7, "door_2", "home" },
			} },
			ve_cooper = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 7, "casks", "knock" }, { 12.1, "yard", "talk" }, { 13.5, "casks", "knock" }, { 17.6, "yard", "fold" }, { 19, "door_1", "home" },
			} },
			ve_yard_guard = { speed = 4.4, side = 1, day = {
				{ 5.5, "house_mark", "fold" }, { 10, "yard_gate", "stand" }, { 13, "house_mark", "fold" }, { 15, "gate_steps", "stand" }, { 17, "yard_gate", "fold" }, { 21, "house_mark", "stand" },
			} },
		},
	},
	-- The street behind the gate is a place of its own: players are moved there, so nobody can walk from the yard into it.
	-- The vampires come out for the dusk, as the travellers do, and stay late.
	vessina_city = {
		needs = "vessina.street",
		people = {
			ve_servant = { speed = WALK, side = 1, cover = "gate_door", day = {
				{ 6.2, "palace_door", "sweep" }, { 8.4, "street_stall", "trade" }, { 9.8, "gate_door", "home", "basket" }, { 12, "fountain_draw", "draw" }, { 13, "gate_door", "home", "pail" },
				{ 15.2, "palace_door", "sweep" }, { 17.4, "street_stall", "trade" }, { 18.6, "gate_door", "home", "basket" },
			} },
			ve_seller = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 7.5, "street_keeper", "trade" }, { 12, "street_keeper", "stand" }, { 14.5, "street_keeper", "trade" }, { 21, "door_3", "home" },
			} },
			ve_dusk_1 = { speed = 4.2, side = 1, cover = "palace_door", day = {
				{ 17, "river_rail_1", "stand" }, { 19.6, "fountain_1", "sit_talk" }, { 22.5, "river_rail_1", "talk" }, { 2, "palace_door", "home" },
			} },
			ve_dusk_2 = { speed = 4.2, side = 2, cover = "palace_door", day = {
				{ 17.2, "river_rail_2", "stand" }, { 19.7, "fountain_2", "sit_talk" }, { 22.6, "river_rail_2", "stand" }, { 2.2, "palace_door", "home" },
			} },
		},
	},
	-- The city that survives by being heard: somebody is always at the end of the pier, shouting to the dead.
	sirens_end = {
		needs = "sirens_end.quay",
		people = {
			se_hauler = { speed = WALK, side = 1, cover = "store_door", day = {
				{ 6, "mooring", "haul" }, { 8.6, "crane", "haul" }, { 11.9, "bollard_1", "sit" }, { 13, "mooring", "haul" }, { 15.4, "crane", "haul" },
				{ 18, "table_1", "drink" }, { 22.4, "store_door", "home" },
			} },
			se_fishwife = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 5, "pier_boat", "stand" }, { 6.2, "fish_keeper", "trade", "catch" }, { 9.4, "pier_boat", "stand" }, { 10.2, "fish_keeper", "trade", "catch" },
				{ 13, "fish_keeper", "trade" }, { 17, "nets_2", "mend" }, { 19.8, "door_1", "home" },
			} },
			se_mender = { speed = 4, side = 1, cover = "door_2", day = {
				{ 6.5, "nets_1", "mend" }, { 12, "bollard_2", "sit" }, { 13.2, "nets_1", "mend" }, { 18.2, "table_2", "drink" }, { 21.8, "door_2", "home" },
			} },
			se_shipwright = { speed = WALK, side = 1, cover = "slip_door", day = {
				{ 6.6, "slip_1", "knock" }, { 9.5, "slip_2", "knock" }, { 12.1, "slip_door", "fold" }, { 13.1, "slip_1", "knock" }, { 15.8, "slip_2", "knock" },
				{ 18.4, "table_3", "drink" }, { 22, "slip_door", "home" },
			} },
			-- calls down to somebody on the seabed, morning and evening, and goes home hoarse
			se_caller = { speed = 3.6, side = 1, cover = "door_3", day = {
				{ 7.2, "pier_end", "shout" }, { 9, "pier_seat", "sit" }, { 11, "fish_front", "trade" }, { 12.4, "door_3", "home", "catch" },
				{ 17.4, "pier_end", "shout" }, { 19.2, "pier_seat", "sit" }, { 20.4, "door_3", "home" },
			} },
			se_child_1 = { speed = 7, side = 1, cover = "door_1", day = { { 8.4, "play_1", "play" }, { 12, "door_1", "home" }, { 13.4, "play_1", "play" }, { 18.2, "door_1", "home" } } },
			se_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_2", day = { { 8.5, "play_2", "play" }, { 12.1, "door_2", "home" }, { 13.5, "play_2", "play" }, { 18, "door_2", "home" } } },
			-- the catch goes from the boat to the stall on a pole between two, all day, with a rest at noon
			se_bearer_1 = { speed = 3.6, side = 1.4, pair = 6.4, day = rounds(
				{ from = 6.2, to = 11.6, every = 1.1, { 0, "fish_load", "stand", "pole_bare" }, { 0.5, "fish_unload", "stand", "pole" } },
				{ from = 12.2, { 0, "door_1", "home" } },
				{ from = 13.2, to = 17, every = 1.1, { 0, "fish_load", "stand", "pole_bare" }, { 0.5, "fish_unload", "stand", "pole" } },
				{ from = 17.8, { 0, "door_1", "home" } }) },
			se_bearer_2 = { with = "se_bearer_1", pair = 6.4 },
			-- barrels into the cellar. The second stack lies behind the first: the second docker passes only while the first is below.
			se_docker_1 = { speed = 3, side = 1, day = rounds({ from = 7, to = 16.6, every = 1.2, { 0, "barrel_stack_1", "stand" }, { 0.3, "stair_door", "home", "barrel" } }) },
			se_docker_2 = { speed = 3, side = 1, day = rounds({ from = 6.7, to = 16.3, every = 1.2, { 0, "barrel_stack_2", "stand" }, { 0.9, "stair_door", "home", "barrel" } }) },
			sirens_end_dog = { with = "se_hauler", behind = 5, side = 2.5, gait = true },
		},
	},
	-- One poor family in a bay below the golden road: the tide decides when they pull, and then everybody pulls.
	fishing_bay = {
		needs = "fishing_bay.beach",
		haul = { people = { "bay_woman", "bay_fisher", "bay_youth", "bay_orc" }, hours = { { 7.4, 8.8, 13.5 }, { 15.9, 17.2, 20.5 } },
			x = 380.2, y = 1.3, z = -2619.3, yaw = 41.5, slope = 0.085, out = 26, coil = 18.1, post = 20.6, beat = 0.3, knot = 1.9,
			leaps = { { 0.5, 0.95, -3.3 }, { -0.7, 0.8, -4.3 }, { 0.2, 1.05, -3.9 }, { 1, 0.6, -4.4 } } },
		people = {
			bay_woman = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 5.6, "boat_1_bow", "stand" }, { 7, "haul_1", "haul_net" }, { 9, "rack_1", "pick", "catch" }, { 12, "door_1", "home" }, { 13.4, "rack_2", "pick" },
				{ 15.5, "haul_1", "haul_net" }, { 17.4, "rack_1", "pick", "catch" }, { 19, "fire_2", "sit_talk" }, { 21.6, "door_1", "home" },
			} },
			bay_fisher = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 5.4, "jetty_end", "stand" }, { 7, "haul_2", "haul_net_left" }, { 9.1, "boat_2_side", "knock" }, { 12.1, "door_2", "home" }, { 13.2, "nets_ribs", "pick" },
				{ 15.4, "haul_2", "haul_net_left" }, { 17.5, "jetty_middle", "stand" }, { 19.1, "fire_3", "sit_stool" }, { 22, "door_2", "home" },
			} },
			bay_youth = { speed = 5.4, side = 1, cover = "door_1", day = {
				{ 6.4, "shore_look", "stand" }, { 7, "haul_3", "haul_net" }, { 9.2, "rack_3", "pick" }, { 11.8, "door_1", "home" }, { 13, "shore_look", "stand" },
				{ 15.5, "haul_3", "haul_net" }, { 17.4, "path_view", "sit_ground" }, { 20.6, "door_1", "home" },
			} },
			bay_orc = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 6, "boat_tarring", "knock" }, { 7, "haul_4", "haul_net_left" }, { 9.1, "boat_tarring", "knock" }, { 12.2, "door_3", "home" }, { 13.4, "boat_2_side", "knock" },
				{ 15.4, "haul_4", "haul_net_left" }, { 17.6, "boat_1_bow", "fold" }, { 20, "door_3", "home" },
			} },
			bay_mender = { speed = 4, side = 1, cover = "door_2", day = {
				{ 7.2, "net_mender", "mend_stool" }, { 12, "door_2", "home" }, { 13.4, "net_mender", "mend_stool" }, { 18, "nets_ribs", "pick" }, { 19.4, "door_2", "home" },
			} },
			-- worked the boats once: down to the water in the morning, by the fire until the last of them is in
			bay_elder = { speed = 3, side = 1, cover = "door_3", day = {
				{ 8.4, "fire_1", "sit_stool" }, { 11.6, "door_3", "home" }, { 16.4, "fire_1", "sit_talk_stool" }, { 21.8, "door_3", "home" },
			} },
			bay_child_1 = { speed = 6, side = 1, cover = "door_1", day = { { 8.6, "crab_1", "crab" }, { 11.7, "door_1", "home" }, { 13.6, "crab_1", "crab" }, { 18.4, "door_1", "home" } } },
			bay_child_2 = { speed = 6, side = 1, cover = "door_3", day = { { 8.7, "crab_2", "crab" }, { 11.9, "door_3", "home" }, { 13.7, "crab_2", "crab" }, { 18.2, "door_3", "home" } } },
		},
	},
	-- The coin road from Auramvale's western gate to the Arena. At sunrise every shutter in the street goes up at once (LifeFx.shutters); whoever
	-- trades here works for the Guild and wears its band.
	auramvale = {
		needs = "auramvale.coin_road",
		people = {
			-- the first batch goes round while it is warm: to the board, where they have stood since before it was light, then to the bazaar
			au_baker = { speed = 3.6, side = 1.4, cover = "door_baker", day = {
				{ 6.2, "board_3", "offer", "tray" }, { 8.4, "door_baker", "home", "tray" }, { 9.6, "bazaar_in", "offer", "tray" }, { 12, "door_baker", "home", "tray" },
				{ 14, "fountain", "offer", "tray" }, { 17, "door_baker", "home", "tray" },
			} },
			-- her shutter is the one that sticks: she pushes it up herself, and down again at night (LoreUiConfig.Life.KeeperHours follows these hours)
			au_mapmaker = { speed = WALK, side = 1, cover = "door_mapmaker", day = {
				{ 6, "shutter", "shutter_up" }, { 6.5, "door_mapmaker", "read" }, { 11.6, "shop_bookseller", "trade" }, { 13, "door_mapmaker", "read" },
				{ 16.4, "road_mid", "stand" }, { 17.4, "door_mapmaker", "fold" }, { 19.4, "shutter_evening", "shutter_down" }, { 20.1, "door_mapmaker", "home" },
			} },
			au_sweeper = { speed = 4, side = 1.4, cover = "door_cloth_south", day = {
				{ 5.4, "sweep", "sweep_street" }, { 9, "bench_1", "sit" }, { 10, "sweep", "sweep_street" }, { 12.2, "door_cloth_south", "home" },
				{ 15.5, "bench_2", "sit" }, { 17.3, "sweep", "sweep_street" }, { 20, "door_cloth_south", "home" },
			} },
			-- casks from the cart to the house across the road, until the cart is empty
			au_cask_1 = { speed = 3, side = 0, pair = 5.6, day = rounds(
				{ from = 6.3, to = 11.3, every = 1, { 0, "cask_from", "stand", "cask_bare" }, { 0.5, "cask_to", "stand", "cask" } },
				{ from = 12.2, { 0, "door_jars_south", "home" } },
				{ from = 13.4, to = 16.4, every = 1, { 0, "cask_from", "stand", "cask_bare" }, { 0.5, "cask_to", "stand", "cask" } },
				{ from = 17.4, { 0, "door_jars_south", "home" } }) },
			au_cask_2 = { with = "au_cask_1", pair = 5.6 },
			-- in front of the painted board: the bouts are at noon and after dark
			au_bookmaker = { speed = 3.8, side = 1, cover = "door_bets", day = {
				{ 5.6, "board_2", "odds" }, { 12.3, "door_bets", "home" }, { 13.6, "board_2", "odds" }, { 21.5, "door_bets", "home" },
			} },
			-- gone before the first shutter moves
			au_trader = { speed = 3.8, side = 1, cover = "bazaar_back", day = {
				{ 21.8, "alley", "trade", "roll" }, { 5.2, "bazaar_back", "home", "roll" },
			} },
			au_watch_1 = { speed = 4.2, side = 1.4, day = {
				{ 5, "road_west", "guard", "staff" }, { 8, "road_mid", "guard", "staff" }, { 10.5, "fountain", "guard", "staff" }, { 13.5, "road_west", "guard", "staff" },
				{ 17.8, "road_mid", "guard", "staff" }, { 23, "bazaar_in", "guard", "staff" },
			} },
			au_watch_2 = { speed = 4.2, side = 1.4, day = {
				{ 5.6, "board_1", "guard", "staff" }, { 9.5, "road_arena", "guard", "staff" }, { 12.6, "board_1", "guard", "staff" }, { 16, "bazaar_in", "guard", "staff" },
				{ 19, "road_arena", "guard", "staff" },
			} },
		},
	},
	-- The golden road between the cities. It takes a walker about four hours of the game's day from Astorre to Auramvale.
	-- They come out of one gate in the morning and are gone behind the other by dusk; the next day they walk back.
	gilded_path = {
		needs = "gilded_path.vessina_road",
		people = {
			tr_priest = { speed = WALK, side = 6, days = {
				{ { 6.5, "astorre_1", "press" }, { 8, "astorre_2", "press" }, { 9.5, "astorre_3", "press" }, { 11, "astorre_4", "press" }, { 13, "auramvale_north", "home" } },
				{ { 7, "astorre_4", "press" }, { 9, "astorre_3", "press" }, { 10.5, "astorre_2", "pray" }, { 12, "astorre_1", "press" }, { 13.5, "astorre_gate", "home" } },
			} },
			tr_pilgrim = { speed = 4.6, side = 7, days = {
				{ { 8.5, "astorre_3", "press" }, { 11.5, "auramvale_north", "home" } }, { { 11.5, "astorre_3", "press" }, { 14, "astorre_gate", "home" } },
			} },
			tr_carter = { speed = 7, side = 5, days = {
				{ { 8, "auramvale_north", "home" } }, { { 8.5, "astorre_gate", "home" } },
			} },
			tr_trader = { speed = 5.4, side = 6, days = {
				{ { 11.5, "astorre_gate", "home" } }, { { 11, "astorre_2", "stand" }, { 13.5, "auramvale_north", "home" } },
			} },
			tr_singer = { speed = WALK, side = 7, days = {
				{ { 6.5, "vessina_1", "press" }, { 8.5, "auramvale_south", "home" }, { 15, "vessina_1", "stand" }, { 17.5, "vessina_gate", "home" } },
			} },
			-- to the Wall and home again: eleven days on, twenty-eight off, and nobody hurries
			tr_paladin_out = { speed = 5.6, side = 6, days = {
				{ { 7, "wall_2", "pray" }, { 11, "lumengard_gate", "home" } }, { { 7.5, "auramvale_south", "home" } },
			} },
			tr_paladin_home = { speed = 4, side = 6, days = {
				{ { 6.5, "wall_3", "sit_ground" }, { 9, "wall_1", "sit_ground" }, { 14, "auramvale_south", "home" } }, { { 8, "lumengard_gate", "home" } },
			} },
			tr_cleric = { speed = 5.6, side = 7.5, days = {
				{ { 7, "wall_1", "press" }, { 10, "lumengard_gate", "home" } }, { { 9, "auramvale_south", "home" } },
			} },
			meadow_dog = { with = "tr_pilgrim", behind = 4, side = 4, gait = true },
			-- three ox wagons: the drover walks beside his animals, out after breakfast and home in the afternoon
			wine_drover = { speed = WALK, side = 4.5, day = { { 7, "wine_b", "home" }, { 14, "wine_a", "home" } } },
			wine_oxen = { with = "wine_drover", behind = 1, side = 0, gait = true },
			wine_wagon = { with = "wine_drover", behind = 13.2, side = 0 },
			goods_drover = { speed = WALK, side = 4.5, day = { { 7, "goods_b", "home" }, { 14, "goods_a", "home" } } },
			goods_oxen = { with = "goods_drover", behind = 1, side = 0, gait = true },
			goods_wagon = { with = "goods_drover", behind = 13.2, side = 0 },
			hay_drover = { speed = WALK, side = 4.5, day = { { 8, "hay_b", "home" }, { 14, "hay_a", "home" } } },
			hay_oxen = { with = "hay_drover", behind = 1, side = 0, gait = true },
			hay_wagon = { with = "hay_drover", behind = 13.2, side = 0 },
			tr_elf = { speed = 5.2, side = 6, days = {
				{ { 9, "vessina_gate", "home" } }, { { 8, "vessina_1", "press" }, { 10, "auramvale_south", "home" } },
			} },
		},
	},
}

-- People whose town has no day plan yet (or not in this place): they stay where they stand and change what they do there by
-- the hour. Only acts that need nothing around them: no seat, no anvil, no partner. A day plan above wins as soon as it runs.
local KEEPER = { { 6, "sweep" }, { 8.5, "stand" }, { 13, "read" }, { 15, "stand" }, { 18, "sweep" }, { 19, "stand" } }
local GUARD = { { 0, "stand" }, { 7, "fold" }, { 11, "stand" }, { 14, "fold" }, { 20, "stand" } }
local PRIEST = { { 5.5, "pray" }, { 8, "stand" }, { 12, "pray" }, { 13, "read" }, { 16, "stand" }, { 18, "pray" }, { 20.5, "stand" } }
local TRADER = { { 0, "stand" }, { 7, "trade" }, { 12, "stand" }, { 13.5, "trade" }, { 19, "stand" } }
local SCHOLAR = { { 0, "stand" }, { 8, "read" }, { 12, "stand" }, { 13, "read" }, { 20, "stand" } }
local SWEEPER = { { 0, "stand" }, { 6, "sweep" }, { 9, "stand" }, { 17.5, "sweep" }, { 19, "stand" } }
local ROADHAND = { { 0, "stand" }, { 7, "press" }, { 11.8, "stand" }, { 13, "press" }, { 17.5, "stand" } }
local FOREMAN = { { 0, "stand" }, { 7, "fold" }, { 9.5, "read" }, { 11, "fold" }, { 18, "stand" } }

local standing: { [string]: { { any } } } = {
	joe = SWEEPER, shrinekeeper = PRIEST, hh_villager_2 = SWEEPER,
	aldith = KEEPER, hild = KEEPER, perrin = KEEPER, berit = KEEPER,
	crew_lead = FOREMAN, dorrin = FOREMAN, sefa = FOREMAN, rw_mason = ROADHAND, rw_coinlayer = ROADHAND, rw_novice = SCHOLAR,
	ws_priest = PRIEST, ws_paladin = GUARD, gp_pilgrim = ROADHAND,
	rosamund = SWEEPER, br_maltster = { { 0, "stand" }, { 6, "rake" }, { 11.5, "stand" }, { 13, "rake" }, { 17.5, "stand" } },
	stallkeeper = TRADER, au_clerk = SCHOLAR, au_watch = GUARD,
	as_market = TRADER, as_student = SCHOLAR, as_terrace = SWEEPER, orrin = SCHOLAR,
	ve_guard = GUARD, ve_servant = SWEEPER,
	lu_guard = GUARD, lu_guard_2 = { { 0, "fold" }, { 6, "stand" }, { 10, "fold" }, { 13, "stand" }, { 18, "fold" } }, lu_cleric = PRIEST, pell = PRIEST,
	hesper = SCHOLAR,
}

return { towns = towns, standing = standing, walk = WALK }
]=] },
	{ where = "shared", name = "LifeFx", known = { 501487888, 1047928461, 1280340790, 1717477536 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: the small things around daily life on this client: tools in hands, sparks and straw, smoke from the chimneys and
--   the flicker of the hearth. All of it near the camera only and thinner on the lower quality levels.
-- Dependencies: LifeProps, LifeActs, LifeMaps, LoreUiConfig beside it; QualityService; ReplicatedStorage.LifePropModels (models, optional).
-- Public API: haul(net, hands, hour, t, eye): a full net on a rope between many hands (LifeData haul), its way up the sand by the hour;
--   hold(model, tool?, set?): what somebody has in hand and in front of them;
--   along(model, other?, walked, stride): a load shared with somebody in line with them, a tub that sways, a barrel turned by the studs walked; burst(kind, cf): sparks or straw once;
--   across(model): a pole between two hands; shutters(hour, now, eye, whereIs): the shop shutters of a street (tag LifeShutter), open by day;
--   town(id): a town whose life has begun; freed(on): the chimneys of the people who are back; step(dt, eye, hourNow).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Props = require(script.Parent:WaitForChild("LifeProps")) :: any
local Acts = require(script.Parent:WaitForChild("LifeActs")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local M = {}

type Held = { tool: string?, set: string?, made: { BasePart } }
local held: { [Model]: Held } = setmetatable({}, { __mode = "k" }) :: any

local function make(name: string, model: Model): BasePart?
	local def = Props[name]
	local on = model:FindFirstChild(def.part) :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	local source = def.model and folder and folder:FindFirstChild(def.model)
	if not on or not (source or def.box) then
		return nil
	end
	local p: BasePart
	if source then
		p = source:Clone() :: BasePart
	else
		p = Instance.new("Part")
		p.Size = Vector3.new(table.unpack(def.box.size))
		p.Color = Color3.fromHex(def.box.color)
		p.Material = def.box.glow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
	p.Name = "LifeProp"
	p:SetAttribute("Prop", name)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = on, p
	weld.C0 = CFrame.new(table.unpack(def.at)) * CFrame.Angles(math.rad(def.turn[1]), math.rad(def.turn[2]), math.rad(def.turn[3]))
	if def.stands then
		local hum = model:FindFirstChildOfClass("Humanoid")
		weld.C0 += Vector3.new(0, def.stands - on.Size.Y / 2 - (hum and hum.HipHeight or 2), 0)
	end
	weld.Parent = p
	p.Parent = model
	return p
end

function M.hold(model: Model, tool: string?, set: string?)
	local h = held[model]
	if h and h.tool == tool and h.set == set or not h and not tool and not set then
		return
	end
	if h then
		for _, p in ipairs(h.made) do
			p:Destroy()
		end
	end
	local made = {}
	for _, name in ipairs({ tool or "", set or "" }) do
		local p = name ~= "" and make(name, model)
		if p then
			table.insert(made, p)
		end
	end
	held[model] = if tool or set then { tool = tool, set = set, made = made } else nil :: any
end

-- Every frame near the camera, for the loads that do not sit still on the body. walked = studs since they first carried
-- something, stride = where the walk is in its two steps, in radians.
function M.along(model: Model, other: Model?, walked: number, stride: number)
	local h = held[model]
	for _, one in ipairs(h and h.made or {}) do
		local def = Props[one:GetAttribute("Prop")]
		local weld = (def.partner or def.roll) and one:FindFirstChildOfClass("Weld")
		if not weld then
			continue
		end
		local on = weld.Part0 :: BasePart
		if def.roll then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local floor = -on.Size.Y / 2 - (hum and hum.HipHeight or 2)
			weld.C0 = CFrame.new(def.at[1], floor + def.roll, def.at[3]) * CFrame.Angles(-walked / def.roll, 0, 0)
			continue
		end
		local rear = other and other:FindFirstChild(def.part) :: BasePart?
		if rear then
			local at, middle = Vector3.new(table.unpack(def.at)), def.middle
			local a, b = on.CFrame:PointToWorldSpace(at), rear.CFrame:PointToWorldSpace(at)
			local line = CFrame.lookAt(a, a * 2 - b) * CFrame.new(0, 0, middle[3])
			if def.sway then
				line *= CFrame.Angles(math.rad(def.sway[1]) * math.sin(stride * 2), 0, math.rad(def.sway[2]) * math.sin(stride))
			end
			weld.C0 = on.CFrame:ToObjectSpace(line * CFrame.new(middle[1], middle[2], 0))
		end
	end
end

-- Every frame near the camera: a pole in both hands lies on the line through them.
function M.across(model: Model)
	local h = held[model]
	for _, one in ipairs(h and h.made or {}) do
		local def = Props[one:GetAttribute("Prop")]
		local weld = def.across and one:FindFirstChildOfClass("Weld")
		local upper = weld and model:FindFirstChild(def.across) :: BasePart?
		local lower = weld and weld.Part0 :: BasePart
		local root = model.PrimaryPart
		if upper and lower and root and (upper.Position - lower.Position).Magnitude > 0.1 then
			local up = (upper.Position - lower.Position).Unit
			local right = root.CFrame.RightVector
			right = (right - up * right:Dot(up)).Unit
			weld.C0 = lower.CFrame:ToObjectSpace(CFrame.fromMatrix(upper.Position + up * def.middle[2], right, up))
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The shutters of a street. The map builds them open and tags them LifeShutter: a part or a model whose pivot lies in the hinge, X along it and -Z out
-- of the wall. Attributes: Open = degrees from closed to open (more than 0 = the lower edge goes out and up, less = the upper edge goes out and
-- down), Opens and Closes = hours (not with a keeper), Keeper = the LifeId of
-- somebody who does it by hand (LifeActs keys with a lid).
---------------------------------------------------------------------------------------------------------------------
type Shutter = { inst: PVInstance, open: CFrame, now: number, late: number }
local shutters: { [Instance]: Shutter } = {}

local function addShutter(inst: Instance)
	if inst:IsA("PVInstance") and not shutters[inst] then
		local cf = inst:GetPivot()
		shutters[inst] = { inst = inst, open = cf, now = inst:GetAttribute("Open") or 0, late = math.noise(cf.X * 0.37, cf.Z * 0.37, 0.5) + 0.5 }
	end
end

-- How far the one pushed by hand stands open, 0 to 1; nil = nobody is at it.
local function byHand(w: any): number?
	local act = w and not w.moving and Acts[w.act]
	local keys = act and act.once and act.keys
	if not keys or not keys[1].lid then
		return nil
	end
	local since, low = w.since or 0, math.min(keys[1].lid, keys[#keys].lid)
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if since < b.at then
			local lid = a.lid + (b.lid - a.lid) * math.clamp((since - a.at) / (b.at - a.at), 0, 1)
			return (lid - low) / math.abs(keys[#keys].lid - keys[1].lid)
		end
	end
	return if keys[#keys].lid > low then 1 else 0
end

-- dt since the last call; whereIs(id) = where a townsman is just now (LifePath), nil without a plan.
function M.shutters(dt: number, hour: number, eye: Vector3, whereIs: (string) -> any)
	for inst, s in pairs(shutters) do
		if (s.open.Position - eye).Magnitude > CFG.FarRange then
			continue
		end
		local full = inst:GetAttribute("Open") or 0
		local w = inst:GetAttribute("Keeper") and whereIs(inst:GetAttribute("Keeper"))
		local hand = byHand(w)
		-- the plan's hours for a keeper lie after the latest they can have come to it
		local hours = if w then CFG.KeeperHours else CFG.ShopHours
		local want = if hand then hand * full elseif hour >= (inst:GetAttribute("Opens") or hours[1]) and hour < (inst:GetAttribute("Closes") or hours[2]) then full else 0
		-- all the street at once, and still every hand a little earlier or later than the next
		local pace = math.abs(full) / CFG.ShutterSeconds * (0.7 + 0.6 * s.late)
		local now = if hand then want else s.now + math.clamp(want - s.now, -pace * dt, pace * dt)
		if math.abs(now - s.now) > 0.01 or now == want and s.now ~= want then
			s.now = now
			inst:PivotTo(s.open * CFrame.Angles(math.rad(now - full), 0, 0))
		end
	end
end

for _, inst in ipairs(CollectionService:GetTagged("LifeShutter")) do
	addShutter(inst)
end
CollectionService:GetInstanceAddedSignal("LifeShutter"):Connect(addShutter)
CollectionService:GetInstanceRemovedSignal("LifeShutter"):Connect(function(inst)
	shutters[inst] = nil
end)

---------------------------------------------------------------------------------------------------------------------
-- A net hauled up the beach: it comes out of the sea while they pull, lies there full for a while and is gone when nobody looks.
-- The rope runs from its knot through every pair of hands to loose loops on the sand; with nobody at it, to a post behind them.
---------------------------------------------------------------------------------------------------------------------
type Haul = { run: number?, pull: number, net: BasePart, rest: Vector3, post: Vector3, track: { BasePart }, ropes: { BasePart }, fish: { BasePart }, slack: boolean, at: number, lookAt: number, floor: number }
local hauled: { [any]: Haul } = {}
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.IgnoreWater = true

local function loose(name: string, parent: Instance): BasePart?
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	local source = folder and folder:FindFirstChild(Props[name].model)
	if not source then
		return nil
	end
	local p = source:Clone() :: BasePart
	p.Name = "LifeHaul"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, name == "haul_net"
	p.Transparency = Props[name].clear or 0
	p.Parent = parent
	return p
end

-- The ground at so many studs from the knot's last place along the rope (minus = out to sea): what is really there, unless that is far
-- from the beach's own slope (a boat, somebody's head, the bottom of the sea).
local function sand(net: any, along: number, ignore: { Instance }): number
	local back = CFrame.Angles(0, math.rad(net.yaw), 0).LookVector * -along
	local guess = net.y + net.slope * along
	ray.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(net.x + back.X, guess + 4, net.z + back.Z), Vector3.new(0, -8, 0), ray)
	return if hit and math.abs(hit.Position.Y - guess) < 0.7 then hit.Position.Y else guess
end

-- One of the models with its own zero (not its middle) at `at`.
local function put(p: BasePart, name: string, at: CFrame)
	local def = Props[name]
	p.CFrame = at * CFrame.new(table.unpack(def.at)) * CFrame.Angles(math.rad(def.turn[1]), math.rad(def.turn[2]), math.rad(def.turn[3]))
end

local function stretch(p: BasePart, a: Vector3, b: Vector3)
	p.Size = Vector3.new(p.Size.X, p.Size.Y, math.max((b - a).Magnitude, 0.05))
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
end

local function drop(net: any)
	local h = hauled[net]
	if h then
		h.net.Parent:Destroy()
		hauled[net] = nil
	end
end

local function seen(at: Vector3): boolean
	local cam = workspace.CurrentCamera
	local _, on = cam:WorldToViewportPoint(at)
	return on
end

function M.haul(net: any, hands: { BasePart }, hour: number, t: number, eye: Vector3)
	local d = (Vector3.new(net.x, net.y, net.z) - eye).Magnitude
	if d > CFG.HaulRange then
		drop(net)
		return
	end
	local want: number?, done = nil, 1
	for i, run in ipairs(net.hours) do
		if hour >= run[1] and hour < run[3] then
			want, done = i, math.min((hour - run[1]) / (run[2] - run[1]), 1)
		end
	end
	local frame = CFrame.Angles(0, math.rad(net.yaw), 0)
	local h = hauled[net]
	if not h then
		local folder = Instance.new("Folder")
		folder.Name = "LifeHaul"
		local bag, coil, post = loose("haul_net", folder), loose("haul_coil", folder), loose("haul_post", folder)
		local track, ropes, fish = {}, {}, {}
		for i = 1, CFG.HaulTrack do
			table.insert(track, loose("haul_track", folder) :: BasePart)
		end
		for i = 1, 5 + #net.people * 2 + math.ceil(net.out / 4) do
			table.insert(ropes, loose("haul_rope", folder) :: BasePart)
		end
		for i = 1, CFG.HaulFish[Quality.GetLevel() + 1] do
			table.insert(fish, loose("haul_fish", folder) :: BasePart)
		end
		if not (bag and coil and post and #track == CFG.HaulTrack and #ropes > 0) then
			folder:Destroy() -- the models are not in the place (yet)
			return
		end
		folder.Parent = workspace
		h = { run = want, pull = 0, net = bag, rest = Vector3.zero, post = Vector3.zero, track = track, ropes = ropes, fish = fish, slack = false, at = t, lookAt = 0, floor = net.y }
		hauled[net] = h
		for i, p in ipairs(track) do -- under the net's tail, then out to sea
			local along = -5.6 - 4 * i + 2
			put(p, "haul_track", CFrame.new(net.x, sand(net, along, {}), net.z) * frame * CFrame.new(0, 0, along) * CFrame.Angles(-math.atan(net.slope), 0, 0))
		end
		local coilAt = CFrame.new(net.x, sand(net, net.coil, {}), net.z) * frame * CFrame.new(0.4, 0, net.coil)
		local postAt = CFrame.new(net.x, sand(net, net.post, {}), net.z) * frame * CFrame.new(0, 0, net.post)
		put(coil, "haul_coil", coilAt)
		put(post, "haul_post", postAt)
		h.rest, h.post = coilAt.Position + Vector3.new(0, 0.07, 0), postAt.Position + Vector3.new(0, 2.05, 0)
	end
	local st = h :: Haul
	if want ~= st.run and (st.run == nil or not seen(st.net.Position)) then
		st.run = want
	end
	if st.run ~= want then
		done = 1 -- yesterday's net is still there: it lies where it came to rest
	end
	local far = d > CFG.Range
	local pulling = #hands > 0
	if far and st.slack == not pulling and t < st.lookAt then
		return
	end
	st.pull += ((if pulling then 1 else 0) - st.pull) * (1 - math.exp(-3 * math.clamp(t - st.at, 0, 1)))
	st.at = t
	local out = -net.out * (1 - done) + CFG.HaulStroke * st.pull * math.sin(t * net.beat * 2 * math.pi)
	if t >= st.lookAt then
		st.lookAt = t + CFG.GroundSeconds
		st.floor = sand(net, out - 3, if pulling then { hands[1].Parent :: Instance } else {}) + net.slope * 3
	end
	local ground = CFrame.new(net.x, st.floor, net.z) * frame * CFrame.new(0, 0, out) * CFrame.Angles(-math.atan(net.slope), 0, 0)
	local knot = ground * CFrame.new(0, net.knot, 0)
	local shown = st.run ~= nil
	st.net.Transparency = if shown then 0 else 1
	put(st.net, "haul_net", knot)
	for i, p in ipairs(st.track) do
		p.Transparency = if shown and out > -4 * i then Props.haul_track.clear else 1
	end
	for i, p in ipairs(st.fish) do -- now and then one leaps
		p.Transparency = if shown and d < CFG.BurstRange and done < 1 then 0 else 1
		if p.Transparency == 0 then
			local at, u = net.leaps[i], (t * 0.55 + i * 0.9) % 2.4
			local up = if u < 0.55 then math.abs(math.sin(u / 0.55 * 3 * math.pi)) else 0
			put(p, "haul_fish", ground * CFrame.new(at[1], at[2] + 0.16 * up, at[3]) * CFrame.Angles(0, i * 2, 0) * CFrame.Angles(math.pi / 2 + 0.5 * up, 0, 0.55 * up))
		end
	end
	-- the rope, piece by piece from the net backwards
	local points: { Vector3 } = {}
	if shown then
		table.insert(points, knot.Position)
	end
	for _, hand in ipairs(hands) do
		table.insert(points, hand.Position)
	end
	if pulling then
		local last = points[#points]
		local sag = math.max(last.Y - st.rest.Y, 0)
		table.insert(points, last:Lerp(st.rest, 0.3) - Vector3.new(0, sag * 0.27, 0))
		table.insert(points, last:Lerp(st.rest, 0.68) - Vector3.new(0, sag * 0.24, 0))
		table.insert(points, st.rest)
	elseif shown then -- made fast to the post
		table.insert(points, st.post)
	end
	st.slack = not pulling
	local used = 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local pieces = math.max(1, math.ceil((b - a).Magnitude / 4.5))
		for k = 1, pieces do
			local p = st.ropes[used + 1]
			if p then
				used += 1
				p.Transparency = 0
				stretch(p, a:Lerp(b, (k - 1) / pieces), a:Lerp(b, k / pieces))
			end
		end
	end
	for i = used + 1, #st.ropes do
		st.ropes[i].Transparency = 1
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Emitters: one per kind for bursts, a few for the chimneys nearest the camera. They sit on an invisible anchored part.
---------------------------------------------------------------------------------------------------------------------
local anchor: Part? = nil
local function attach(name: string): Attachment
	local a = anchor
	if not a then
		a = Instance.new("Part")
		a.Name, a.Anchored, a.Transparency, a.Size = "LifeFx", true, 1, Vector3.one
		a.CanCollide, a.CanTouch, a.CanQuery, a.CastShadow = false, false, false, false
		a.CFrame = CFrame.identity
		a.Parent = workspace
		anchor = a
	end
	local at = Instance.new("Attachment")
	at.Name = name
	at.Parent = a
	return at
end

local function emitter(def: any, parent: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = def.Texture
	e.Color = ColorSequence.new(def.Color, def.ColorEnd or def.Color)
	e.Size = NumberSequence.new(def.Size, def.SizeEnd)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, def.Clear), NumberSequenceKeypoint.new(0.6, def.Clear + (1 - def.Clear) * 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(def.Life[1], def.Life[2])
	e.Speed = NumberRange.new(def.Speed[1], def.Speed[2])
	e.SpreadAngle = Vector2.new(def.Spread, def.Spread)
	e.Acceleration = def.Pull
	e.LightEmission, e.LightInfluence = def.Light, 1 - def.Light
	e.Rotation = NumberRange.new(0, 360)
	e.Rate, e.Enabled = 0, false
	e.Parent = parent
	return e
end

local bursts: { [string]: { at: Attachment, e: ParticleEmitter } } = {}
function M.burst(kind: string, cf: CFrame)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - cf.Position).Magnitude > CFG.BurstRange then
		return
	end
	local b = bursts[kind]
	if not b then
		local at = attach(kind)
		b = { at = at, e = emitter(CFG.Bursts[kind], at) }
		bursts[kind] = b
	end
	b.at.WorldCFrame = cf
	b.e:Emit(CFG.Bursts[kind].Count[Quality.GetLevel() + 1])
end

type Chimney = { at: Vector3, size: number, freed: boolean, hours: { number } }
local chimneys: { Chimney } = {}
local fires: { any } = {}
type Plume = { at: Attachment, e: ParticleEmitter, of: Chimney? }
local plumes: { Plume } = {}
local light: { at: Attachment, l: PointLight, of: any }? = nil
local isFreed = false
local lookAt, flickerAt, clock = 0, 0, 0
local rng = Random.new()

function M.town(id: string)
	local map = Maps[id]
	for _, c in ipairs(map.smoke) do
		table.insert(chimneys, { at = Vector3.new(c.x, c.y, c.z), size = c.size, freed = c.freed, hours = c.hours })
	end
	if map.fire then
		table.insert(fires, map.fire)
	end
	lookAt = 0
end

function M.freed(on: boolean)
	isFreed = on
	lookAt = 0
end

local function burning(c: Chimney, hour: number): boolean
	if c.freed and not isFreed then
		return false
	end
	for i = 1, #c.hours, 2 do
		if hour >= c.hours[i] and hour < c.hours[i + 1] then
			return true
		end
	end
	return false
end

-- Which chimneys smoke: the nearest that burn. One that is already smoking keeps its plume, so none jumps to another roof.
local function smoke(eye: Vector3, hour: number)
	local near: { { c: Chimney, d: number } } = {}
	for _, c in ipairs(chimneys) do
		local d = (c.at - eye).Magnitude
		if d < CFG.SmokeRange and burning(c, hour) then
			table.insert(near, { c = c, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local level = Quality.GetLevel() + 1
	local want: { [Chimney]: boolean } = {}
	for i = 1, math.min(#near, CFG.SmokeMax[level]) do
		want[near[i].c] = true
	end
	for _, p in ipairs(plumes) do
		if p.of and want[p.of] then
			want[p.of] = nil
			p.e.Rate = CFG.Smoke.Rate[level] * p.of.size
		elseif p.of then
			p.of, p.e.Enabled = nil, false
		end
	end
	for c in pairs(want) do
		local free: Plume? = nil
		for _, p in ipairs(plumes) do
			free = free or (not p.of and p or nil)
		end
		if not free then
			local at = attach("Smoke")
			local made: Plume = { at = at, e = emitter(CFG.Smoke, at), of = nil }
			table.insert(plumes, made)
			free = made
		end
		free.of = c
		free.at.WorldCFrame = CFrame.new(c.at)
		free.e.Rate, free.e.Enabled = CFG.Smoke.Rate[level] * c.size, true
	end
end

local function hearth(eye: Vector3)
	for _, f in ipairs(fires) do
		local p = Vector3.new(f.x, f.y, f.z)
		if (p - eye).Magnitude < CFG.SmokeRange then
			local l = light
			if not l then
				local at = attach("Hearth")
				local made = Instance.new("PointLight")
				made.Shadows = false
				made.Parent = at
				l = { at = at, l = made, of = nil }
				light = l
			end
			if l and l.of ~= f then
				l.of = f
				l.at.WorldCFrame = CFrame.new(p)
				l.l.Color, l.l.Range = Color3.fromHex(f.color), f.range
			end
			return
		end
	end
	if light then
		light.at:Destroy()
		light = nil
	end
end

function M.step(dt: number, eye: Vector3, hourNow: () -> number)
	if #chimneys == 0 and #fires == 0 then
		return
	end
	clock += dt
	if clock >= lookAt then
		lookAt = clock + CFG.SmokeSeconds
		smoke(eye, hourNow())
		hearth(eye)
	end
	if light and clock >= flickerAt then
		local f = light.of
		flickerAt = clock + rng:NextNumber(f.flicker[1], f.flicker[2])
		light.l.Brightness = rng:NextNumber(f.brightness[1], f.brightness[2])
	end
end

return M
]=] },
	{ where = "shared", name = "LifeMaps", known = { 160388788, 503342340, 1297645337, 1878764404, 2046164965, 2136119855 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: the spots and lanes of each town that has a daily life. Made by tools/build_life_map.py from the map's own
--   <town>-life.json: never edit by hand.
-- Dependencies: none (pure data). Public API: returns { [town] = { spots, lanes, graze, smoke, fire } }:
--   graze = animals that wander between a few places, smoke = chimneys, fire = the hearth's flickering light.
return {
	auramvale = {
		spots = {
			{ id = "shop_potter", x = -17717.3, y = 41, z = 23200.8, yaw = 359 },
			{ id = "keeper_potter", x = -17715.8, y = 41.1, z = 23194.8, yaw = 179 },
			{ id = "door_potter", x = -17708.3, y = 41, z = 23198.2, yaw = 179 },
			{ id = "shop_draper_north", x = -17700.3, y = 41, z = 23201.1, yaw = 359 },
			{ id = "keeper_draper_north", x = -17698.8, y = 41.1, z = 23195.2, yaw = 179 },
			{ id = "door_draper_north", x = -17691.3, y = 41, z = 23198.5, yaw = 179 },
			{ id = "shop_fruit", x = -17683.5, y = 41, z = 23201.5, yaw = 359 },
			{ id = "keeper_fruit", x = -17682, y = 41.1, z = 23195.6, yaw = 179 },
			{ id = "door_fruit", x = -17674.7, y = 41, z = 23198.9, yaw = 179 },
			{ id = "shop_baker", x = -17666.9, y = 41, z = 23201.8, yaw = 359 },
			{ id = "keeper_baker", x = -17665.4, y = 41.1, z = 23195.9, yaw = 179 },
			{ id = "door_baker", x = -17658.1, y = 41, z = 23199.2, yaw = 179 },
			{ id = "door_mapmaker", x = -17651.5, y = 41, z = 23199.3, yaw = 179 },
			{ id = "shop_bookseller", x = -17621.9, y = 41, z = 23202.8, yaw = 359 },
			{ id = "keeper_bookseller", x = -17620.4, y = 41.1, z = 23196.8, yaw = 179 },
			{ id = "door_bookseller", x = -17612.5, y = 41, z = 23200.2, yaw = 179 },
			{ id = "door_coppersmith", x = -17595.5, y = 41, z = 23200.5, yaw = 179 },
			{ id = "shop_copper_south", x = -17716.7, y = 41, z = 23245.6, yaw = 179 },
			{ id = "keeper_copper_south", x = -17718.2, y = 41.1, z = 23251.5, yaw = 359 },
			{ id = "door_copper_south", x = -17709.3, y = 41, z = 23248.5, yaw = 359 },
			{ id = "shop_bread_south", x = -17693.7, y = 41, z = 23246.1, yaw = 179 },
			{ id = "keeper_bread_south", x = -17695.2, y = 41.1, z = 23252, yaw = 359 },
			{ id = "door_bread_south", x = -17702.7, y = 41, z = 23248.7, yaw = 359 },
			{ id = "door_jars_south", x = -17675.7, y = 41, z = 23249.2, yaw = 359 },
			{ id = "shop_cloth_south", x = -17660.3, y = 41, z = 23246.8, yaw = 179 },
			{ id = "keeper_cloth_south", x = -17661.8, y = 41.1, z = 23252.7, yaw = 359 },
			{ id = "door_cloth_south", x = -17669.1, y = 41, z = 23249.4, yaw = 359 },
			{ id = "door_early_fruit", x = -17652.5, y = 41, z = 23249.7, yaw = 359 },
			{ id = "shop_bets", x = -17603.7, y = 41, z = 23248, yaw = 179 },
			{ id = "keeper_bets", x = -17605.2, y = 41.1, z = 23253.9, yaw = 359 },
			{ id = "door_bets", x = -17594.8, y = 41, z = 23250.9, yaw = 359 },
			{ id = "shutter", x = -17643.6, y = 41, z = 23202.3, yaw = 359 },
			{ id = "sweep", x = -17641.7, y = 41, z = 23248, yaw = 103 },
			{ id = "cart_driver", x = -17679.4, y = 40.7, z = 23216.2, yaw = 60 },
			{ id = "cask_from", x = -17659.9, y = 40.7, z = 23217.6, yaw = 353 },
			{ id = "cask_to", x = -17651, y = 40.7, z = 23242.6, yaw = 216 },
			{ id = "road_mid", x = -17655.1, y = 40.7, z = 23228.5, yaw = 269 },
			{ id = "board_1", x = -17591.7, y = 40.7, z = 23241.6, yaw = 224 },
			{ id = "board_2", x = -17589.4, y = 41, z = 23246.5, yaw = 239 },
			{ id = "board_3", x = -17594.8, y = 40.7, z = 23244.3, yaw = 244 },
			{ id = "board_4", x = -17588.1, y = 40.7, z = 23240.5, yaw = 200 },
			{ id = "fountain", x = -17545.8, y = 40.7, z = 23224.2, yaw = 260 },
			{ id = "bench_1", x = -17568.5, y = 40.7, z = 23250.3, yaw = 300, seat = 2.1 },
			{ id = "bench_2", x = -17566.9, y = 40.7, z = 23201.4, yaw = 238, seat = 2.1 },
			{ id = "bazaar_in", x = -17626.2, y = 40.8, z = 23265.1, yaw = 167 },
			{ id = "bazaar_back", x = -17625.6, y = 40.8, z = 23281.1, yaw = 359 },
			{ id = "alley", x = -17633.7, y = 40.8, z = 23193.5, yaw = 342 },
			{ id = "road_west", x = -17718, y = 40.7, z = 23223.2, yaw = 269 },
			{ id = "road_arena", x = -17500.3, y = 40.7, z = 23241.7, yaw = 269 },
			{ id = "shutter_evening", x = -17643.6, y = 41, z = 23203.7, yaw = 359 },
		},
		lanes = {
			{ { -17718, 40.7, 23223 }, { -17717, 40.7, 23224 }, { -17694, 40.7, 23224 }, { -17679, 40.7, 23224 }, { -17657, 40.7, 23224 }, { -17654, 40.7, 23227 }, { -17647, 40.7, 23234 }, { -17625, 40.7, 23235 } },
			{ { -17500, 40.7, 23242 }, { -17509, 40.7, 23245 }, { -17515, 40.7, 23246 }, { -17524, 40.7, 23250 }, { -17550, 40.7, 23249 }, { -17561, 40.7, 23248 }, { -17564, 40.7, 23245 }, { -17578, 40.7, 23235 }, { -17592, 40.7, 23235 }, { -17604, 40.7, 23235 }, { -17625, 40.7, 23235 } },
			{ { -17626, 40.8, 23281 }, { -17625, 40.8, 23265 }, { -17625, 40.7, 23235 } },
			{ { -17546, 40.7, 23224 }, { -17550, 40.7, 23228 }, { -17550, 40.7, 23249 } },
			{ { -17717, 41, 23201 }, { -17718, 41, 23202 }, { -17718, 40.7, 23223 } },
			{ { -17708, 41, 23198 }, { -17714, 41, 23202 }, { -17718, 41, 23202 } },
			{ { -17700, 41, 23201 }, { -17706, 40.7, 23205 }, { -17709, 40.7, 23204 }, { -17713, 41, 23202 }, { -17714, 41, 23202 } },
			{ { -17691, 41, 23199 }, { -17697, 41, 23202 }, { -17701, 41, 23203 }, { -17703, 40.7, 23205 }, { -17706, 40.7, 23205 } },
			{ { -17684, 41, 23201 }, { -17690, 40.7, 23205 }, { -17693, 40.7, 23205 }, { -17697, 41, 23202 } },
			{ { -17675, 41, 23199 }, { -17669, 41, 23203 }, { -17667, 41, 23203 }, { -17659, 41, 23203 }, { -17657, 40.7, 23209 }, { -17657, 40.7, 23218 }, { -17657, 40.7, 23224 } },
			{ { -17667, 41, 23202 }, { -17667, 41, 23203 } },
			{ { -17658, 41, 23199 }, { -17658, 41, 23202 }, { -17659, 41, 23203 } },
			{ { -17651, 41, 23199 }, { -17654, 41, 23202 }, { -17658, 41, 23202 } },
			{ { -17622, 41, 23203 }, { -17623, 41, 23204 }, { -17632, 41, 23204 }, { -17642, 41, 23204 }, { -17653, 41, 23203 }, { -17654, 41, 23202 } },
			{ { -17612, 41, 23200 }, { -17613, 41, 23201 }, { -17617, 41, 23203 }, { -17618, 41, 23204 }, { -17623, 41, 23204 } },
			{ { -17595, 41, 23201 }, { -17599, 41, 23204 }, { -17608, 40.7, 23207 }, { -17611, 40.7, 23207 }, { -17613, 41, 23205 }, { -17613, 41, 23201 } },
			{ { -17717, 41, 23246 }, { -17717, 41, 23244 }, { -17717, 40.7, 23224 } },
			{ { -17709, 41, 23249 }, { -17714, 41, 23245 }, { -17715, 41, 23244 }, { -17717, 41, 23244 } },
			{ { -17694, 41, 23246 }, { -17694, 41, 23245 }, { -17694, 40.7, 23241 }, { -17694, 40.7, 23224 } },
			{ { -17703, 41, 23249 }, { -17697, 41, 23245 }, { -17694, 41, 23245 } },
			{ { -17676, 41, 23249 }, { -17677, 41, 23248 }, { -17681, 41, 23247 }, { -17688, 40.7, 23241 }, { -17694, 40.7, 23241 } },
			{ { -17660, 41, 23247 }, { -17669, 41, 23246 }, { -17676, 41, 23247 }, { -17677, 41, 23248 } },
			{ { -17669, 41, 23249 }, { -17669, 41, 23246 } },
			{ { -17653, 41, 23250 }, { -17650, 41, 23245 }, { -17649, 40.7, 23243 }, { -17648, 40.7, 23235 }, { -17647, 40.7, 23234 } },
			{ { -17604, 41, 23248 }, { -17604, 41, 23247 }, { -17604, 40.7, 23235 } },
			{ { -17595, 41, 23251 }, { -17601, 41, 23247 }, { -17604, 41, 23247 } },
			{ { -17642, 41, 23202 }, { -17642, 41, 23204 } },
			{ { -17642, 41, 23248 }, { -17650, 41, 23245 } },
			{ { -17679, 40.7, 23216 }, { -17679, 40.7, 23224 } },
			{ { -17660, 40.7, 23218 }, { -17657, 40.7, 23218 } },
			{ { -17651, 40.7, 23243 }, { -17649, 40.7, 23243 } },
			{ { -17655, 40.7, 23228 }, { -17654, 40.7, 23227 } },
			{ { -17592, 40.7, 23242 }, { -17592, 40.7, 23240 }, { -17592, 40.7, 23235 } },
			{ { -17589, 40.7, 23246 }, { -17592, 40.7, 23243 }, { -17592, 40.7, 23242 } },
			{ { -17595, 40.7, 23244 }, { -17592, 40.7, 23243 } },
			{ { -17588, 40.7, 23240 }, { -17592, 40.7, 23240 } },
			{ { -17569, 40.7, 23250 }, { -17564, 40.7, 23245 } },
			{ { -17567, 40.7, 23201 }, { -17562, 40.7, 23207 }, { -17561, 40.7, 23217 }, { -17550, 40.7, 23228 } },
			{ { -17626, 40.8, 23265 }, { -17625, 40.8, 23265 } },
			{ { -17634, 40.8, 23194 }, { -17632, 41, 23204 } },
		},
		graze = {
		},
		smoke = {
		},
	},
	brewham = {
		spots = {
			{ id = "bench_1", x = -6783.9, y = 158.8, z = -2855.6, yaw = 326, seat = 2 },
			{ id = "bench_2", x = -6780.8, y = 158.8, z = -2853.5, yaw = 326, seat = 2 },
			{ id = "bench_3", x = -6575, y = 159, z = -2944.1, yaw = 56, seat = 2 },
			{ id = "cooperage", x = -6566.2, y = 159, z = -2963.5, yaw = 236 },
			{ id = "door_1", x = -6490.5, y = 159.2, z = -2996.1, yaw = 146 },
			{ id = "door_2", x = -6576.2, y = 159.2, z = -3094, yaw = 326 },
			{ id = "door_3", x = -6546.3, y = 159.2, z = -3075.3, yaw = 326 },
			{ id = "door_4", x = -6627, y = 159.2, z = -3131.7, yaw = 326 },
			{ id = "door_5", x = -6471.9, y = 159.2, z = -3026.2, yaw = 326 },
			{ id = "gate_talk_1", x = -6607.9, y = 159.6, z = -2986.7, yaw = 236 },
			{ id = "gate_talk_2", x = -6604.2, y = 159.5, z = -2984.2, yaw = 56 },
			{ id = "hop_1", x = -6789, y = 158.6, z = -2832.5, yaw = 56 },
			{ id = "hop_2", x = -6781.3, y = 158.5, z = -2822.5, yaw = 56 },
			{ id = "hop_3", x = -6781.3, y = 158.3, z = -2814.1, yaw = 236 },
			{ id = "hop_bin", x = -6772.6, y = 158.8, z = -2852.8, yaw = 146 },
			{ id = "hop_floor", x = -6617.4, y = 159.5, z = -2879.2, yaw = 146 },
			{ id = "malt_door", x = -6674.2, y = 159.2, z = -2905.9, yaw = 326 },
			{ id = "malt_floor", x = -6666.1, y = 159.6, z = -2884.8, yaw = 236 },
			{ id = "play_1", x = -6643.3, y = 159.6, z = -3012.9, yaw = 236 },
			{ id = "play_2", x = -6641.2, y = 159.6, z = -3011.5, yaw = 56 },
			{ id = "stall_front", x = -6586.9, y = 159.7, z = -2992.8, yaw = 326 },
			{ id = "stall_keeper", x = -6581.5, y = 159.5, z = -3000.8, yaw = 146 },
			{ id = "table_1", x = -6507.3, y = 159.4, z = -3045.5, yaw = 326, seat = 2 },
			{ id = "table_2", x = -6510, y = 159.4, z = -3047.3, yaw = 326, seat = 2 },
			{ id = "table_3", x = -6512.6, y = 159.4, z = -3049.1, yaw = 326, seat = 2 },
			{ id = "table_4", x = -6504.6, y = 159.4, z = -3050.9, yaw = 146, seat = 2 },
			{ id = "table_5", x = -6507.8, y = 159.4, z = -3053, yaw = 146, seat = 2 },
			{ id = "tavern_in", x = -6498.7, y = 159.4, z = -3058.7, yaw = 326 },
			{ id = "well", x = -6664.1, y = 159, z = -3026.9, yaw = 56 },
			{ id = "yard", x = -6688.9, y = 159, z = -2977.3, yaw = 146 },
		},
		lanes = {
			{ { -6491, 159.2, -2995.7 }, { -6491, 159.2, -2999.7 }, { -6503, 159.2, -3007.7 }, { -6512, 159, -3007.7 }, { -6527, 159, -2993.7 }, { -6567, 159.6, -2993.7 }, { -6571, 159.6, -2993.7 }, { -6579, 159.6, -2986.7 }, { -6585, 159.7, -2987.7 }, { -6587, 159.7, -2988.7 }, { -6604, 159.6, -2993.7 }, { -6608, 159.6, -2993.7 }, { -6615, 159.7, -2993.7 } },
			{ { -6499, 159.4, -3058.7 }, { -6513, 159.4, -3058.7 }, { -6517, 159.4, -3054.7 }, { -6521, 159.4, -3053.7 }, { -6542, 159.5, -3032.7 }, { -6540, 159.6, -3028.7 }, { -6529, 159, -3022.7 }, { -6514, 159, -3010.7 }, { -6512, 159, -3007.7 } },
			{ { -6664, 159, -3026.7 }, { -6661, 159, -3023.7 }, { -6650, 159.7, -3016.7 }, { -6644, 159.7, -3014.7 }, { -6643, 159.6, -3013.7 }, { -6641, 159.6, -3013.7 }, { -6636, 159.6, -3012.7 }, { -6615, 159.7, -2993.7 } },
			{ { -6689, 159, -2977.7 }, { -6688, 159, -2984.7 }, { -6687, 159, -2988.7 }, { -6685, 159, -3000.7 }, { -6661, 159, -3023.7 } },
			{ { -6674, 159.2, -2905.7 }, { -6684, 159.2, -2906.7 }, { -6687, 159.2, -2908.7 }, { -6693, 159.2, -2910.7 }, { -6701, 159.2, -2918.7 }, { -6717, 159.2, -2934.7 }, { -6719, 159.2, -2942.7 }, { -6718, 159, -2979.7 }, { -6708, 159, -2988.7 }, { -6687, 159, -2988.7 } },
			{ { -6773, 158.8, -2852.7 }, { -6771, 158.8, -2854.7 }, { -6763, 158.8, -2855.7 }, { -6724, 159, -2895.7 }, { -6701, 159.2, -2918.7 } },
			{ { -6784, 158.8, -2855.7 }, { -6782, 158.8, -2855.7 }, { -6778, 158.8, -2857.7 }, { -6773, 158.8, -2856.7 }, { -6771, 158.8, -2854.7 } },
			{ { -6781, 158.8, -2853.7 }, { -6781, 158.8, -2854.7 }, { -6782, 158.8, -2855.7 } },
			{ { -6575, 159, -2943.7 }, { -6575, 159, -2949.7 }, { -6575, 159, -2950.7 }, { -6575, 159, -2963.7 }, { -6576, 159.6, -2972.7 }, { -6578, 159.6, -2976.7 }, { -6579, 159.6, -2986.7 } },
			{ { -6566, 159, -2963.7 }, { -6575, 159, -2963.7 } },
			{ { -6576, 159.2, -3093.7 }, { -6576, 159.2, -3090.7 }, { -6565, 159.3, -3082.7 }, { -6562, 159.2, -3082.7 }, { -6548, 159.2, -3072.7 }, { -6530, 159.3, -3061.7 }, { -6521, 159.4, -3053.7 } },
			{ { -6546, 159.2, -3075.7 }, { -6548, 159.2, -3072.7 } },
			{ { -6627, 159.2, -3131.7 }, { -6628, 159.2, -3128.7 }, { -6596, 159.3, -3107.7 }, { -6578, 159.2, -3090.7 }, { -6576, 159.2, -3090.7 } },
			{ { -6472, 159.2, -3026.7 }, { -6475, 160, -3017.7 }, { -6476, 160, -3009.7 }, { -6485, 160, -3001.7 }, { -6491, 159.2, -2999.7 } },
			{ { -6608, 159.6, -2986.7 }, { -6608, 159.6, -2993.7 } },
			{ { -6604, 159.6, -2983.7 }, { -6608, 159.6, -2986.7 } },
			{ { -6789, 158.6, -2832.7 }, { -6783, 158.7, -2838.7 }, { -6784, 158.8, -2851.7 }, { -6781, 158.8, -2854.7 } },
			{ { -6781, 158.5, -2822.7 }, { -6778, 158.6, -2823.7 }, { -6775, 158.6, -2827.7 }, { -6775, 158.7, -2834.7 }, { -6778, 158.7, -2837.7 }, { -6783, 158.7, -2838.7 } },
			{ { -6781, 158.3, -2813.7 }, { -6779, 158.6, -2822.7 }, { -6778, 158.6, -2823.7 } },
			{ { -6617, 159.5, -2879.7 }, { -6627, 159.2, -2878.7 }, { -6631, 159.2, -2876.7 }, { -6642, 159.2, -2877.7 }, { -6654, 159.2, -2884.7 }, { -6663, 159.2, -2890.7 }, { -6672, 159.2, -2900.7 }, { -6674, 159.2, -2905.7 } },
			{ { -6666, 159.6, -2884.7 }, { -6663, 159.2, -2890.7 } },
			{ { -6643, 159.6, -3012.7 }, { -6643, 159.6, -3013.7 } },
			{ { -6641, 159.6, -3011.7 }, { -6641, 159.6, -3013.7 } },
			{ { -6587, 159.7, -2992.7 }, { -6587, 159.7, -2988.7 } },
			{ { -6582, 159.7, -3000.7 }, { -6577, 159.6, -2998.7 }, { -6576, 159.6, -2998.7 }, { -6575, 159.6, -2997.7 }, { -6571, 159.6, -2993.7 } },
			{ { -6507, 159.4, -3045.7 }, { -6510, 159.4, -3046.7 }, { -6512, 159.4, -3047.7 }, { -6513, 159.4, -3048.7 }, { -6517, 159.4, -3052.7 }, { -6517, 159.4, -3054.7 } },
			{ { -6510, 159.4, -3047.7 }, { -6510, 159.4, -3046.7 } },
			{ { -6513, 159.4, -3048.7 } },
			{ { -6505, 159.4, -3050.7 }, { -6503, 159.4, -3047.7 }, { -6507, 159.4, -3045.7 } },
			{ { -6508, 159.4, -3052.7 }, { -6505, 159.4, -3050.7 } },
		},
		graze = {
		},
		smoke = {
			{ x = -6562.7, y = 236, z = -2906.9, size = 1.5, freed = false, hours = { 7, 19 } },
			{ x = -6664.5, y = 201, z = -2966.9, size = 0.7, freed = false, hours = { 6, 18 } },
			{ x = -6585.6, y = 239, z = -2872.9, size = 1.5, freed = false, hours = { 7, 19 } },
			{ x = -6642.9, y = 201, z = -2952.4, size = 0.7, freed = false, hours = { 6, 18 } },
			{ x = -6608.4, y = 241.8, z = -2838.8, size = 1.5, freed = false, hours = { 7, 19 } },
			{ x = -6621.4, y = 201, z = -2937.9, size = 0.7, freed = false, hours = { 6, 18 } },
		},
	},
	fishing_bay = {
		spots = {
			{ id = "net_mender", x = 338.5, y = 3.5, z = -2552.5, yaw = 61 },
			{ id = "rack_1", x = 350.5, y = 3.2, z = -2562.5, yaw = 209 },
			{ id = "rack_2", x = 360, y = 5.7, z = -2553, yaw = 217 },
			{ id = "rack_3", x = 396.4, y = 5.6, z = -2590, yaw = 232 },
			{ id = "boat_1_bow", x = 366.3, y = 1.4, z = -2602.5, yaw = 277 },
			{ id = "boat_2_side", x = 446.6, y = 5.3, z = -2701.4, yaw = 128 },
			{ id = "haul_1", x = 383.8, y = 1.7, z = -2616.6, yaw = 107.5 },
			{ id = "haul_2", x = 385, y = 2.2, z = -2612.4, yaw = -24.5 },
			{ id = "haul_3", x = 389, y = 2.4, z = -2610.8, yaw = 107.5 },
			{ id = "haul_4", x = 390.1, y = 2.6, z = -2606.6, yaw = -24.5 },
			{ id = "boat_tarring", x = 417.6, y = 2, z = -2633.5, yaw = 295 },
			{ id = "crab_1", x = 305.7, y = 1.8, z = -2542.7, yaw = 34 },
			{ id = "crab_2", x = 301.4, y = 1.2, z = -2543.7, yaw = 297 },
			{ id = "jetty_middle", x = 291.3, y = 3.1, z = -2587, yaw = 308 },
			{ id = "jetty_end", x = 281, y = 3.1, z = -2599.9, yaw = 39 },
			{ id = "fire_1", x = 373.1, y = 3.2, z = -2583, yaw = 73 },
			{ id = "fire_2", x = 361.1, y = 2.9, z = -2581, yaw = 307 },
			{ id = "fire_3", x = 365.1, y = 2.3, z = -2591.5, yaw = 192 },
			{ id = "door_1", x = 341.9, y = 5, z = -2540.9, yaw = 229 },
			{ id = "door_2", x = 377.4, y = 3.9, z = -2577.7, yaw = 240 },
			{ id = "door_3", x = 397.2, y = 2.5, z = -2615, yaw = 252 },
			{ id = "nets_ribs", x = 331, y = 3.6, z = -2546, yaw = 45 },
			{ id = "shore_look", x = 412.9, y = 1, z = -2639.7, yaw = 62 },
			{ id = "path_view", x = 228, y = 59.3, z = -2398.7, yaw = 5 },
			{ id = "path_top", x = 255.8, y = 111.5, z = -2238.6, yaw = 198 },
		},
		lanes = {
			{ { 228, 59.2, -2399 }, { 228, 46.6, -2439 }, { 231, 33.9, -2471 }, { 240, 29.8, -2478 }, { 252, 24.7, -2482 }, { 269, 17.7, -2487 }, { 293, 11.1, -2506 }, { 298, 9.6, -2508 }, { 303, 5.9, -2516 }, { 304, 2.1, -2524 }, { 306, 2.3, -2526 }, { 307, 2.4, -2527 }, { 326, 4.1, -2533 }, { 331, 4, -2539 }, { 333, 3.8, -2545 }, { 334, 3.7, -2546 }, { 339, 3.6, -2551 }, { 344, 3.7, -2551 }, { 354, 4.7, -2551 }, { 359, 4.7, -2555 }, { 366, 4.8, -2562 } },
			{ { 256, 111.4, -2239 }, { 253, 107.1, -2252 }, { 252, 103.9, -2261 }, { 248, 101.8, -2269 }, { 236, 89.5, -2308 }, { 228, 86.8, -2319 }, { 228, 72.6, -2359 }, { 228, 59.2, -2399 } },
			{ { 366, 1.5, -2602 }, { 367, 2, -2597 }, { 369, 2.4, -2594 }, { 373, 2.8, -2589 }, { 373, 3.2, -2583 }, { 372, 3.3, -2581 }, { 366, 3.3, -2577 }, { 364, 3.4, -2573 }, { 365, 4, -2565 }, { 366, 4.8, -2562 } },
			{ { 339, 3.5, -2552 }, { 339, 3.6, -2551 } },
			{ { 351, 3.3, -2562 }, { 344, 3.5, -2555 }, { 344, 3.7, -2551 } },
			{ { 360, 5.7, -2553 }, { 359, 4.7, -2555 } },
			{ { 396, 5.4, -2590 }, { 390, 4, -2589 }, { 373, 2.8, -2589 } },
			{ { 447, 5.5, -2701 }, { 453, 8.3, -2692 }, { 448, 8.7, -2663 }, { 446, 8.2, -2659 }, { 444, 8.7, -2642 }, { 440, 7.9, -2632 }, { 430, 6, -2623 }, { 422, 3.4, -2625 }, { 415, 2.2, -2630 }, { 412, 1.9, -2630 }, { 397, 1.4, -2627 }, { 395, 1.7, -2623 }, { 394, 2.2, -2617 }, { 393, 2.3, -2616 }, { 393, 2.3, -2615 }, { 391, 2.5, -2611 }, { 391, 2.7, -2608 }, { 390, 4, -2589 } },
			{ { 384, 1.7, -2617 }, { 385, 1.8, -2617 }, { 393, 2.3, -2616 } },
			{ { 385, 2.2, -2613 }, { 385, 1.8, -2617 } },
			{ { 388, 2.4, -2611 }, { 391, 2.5, -2611 } },
			{ { 389, 2.6, -2608 }, { 391, 2.7, -2608 } },
			{ { 418, 2.1, -2633 }, { 415, 2.2, -2630 } },
			{ { 306, 1.8, -2543 }, { 305, 1.8, -2542 }, { 304, 2.1, -2529 }, { 306, 2.3, -2526 } },
			{ { 301, 1, -2544 }, { 303, 1.4, -2544 }, { 305, 1.8, -2542 } },
			{ { 291, 3.1, -2587 }, { 294, 3.1, -2583 }, { 295, 3.1, -2582 }, { 296, 3.1, -2581 }, { 296, 3.1, -2580 }, { 297, 3.1, -2579 }, { 297, 3.1, -2578 }, { 298, 3.1, -2577 }, { 299, 3.1, -2576 }, { 300, 3.1, -2575 }, { 301, 3.1, -2574 }, { 302, 3.1, -2573 }, { 303, 3.1, -2572 }, { 304, 3.1, -2571 }, { 305, 3.1, -2570 }, { 306, 3.1, -2569 }, { 306, 3.1, -2568 }, { 307, 2.9, -2567 }, { 307, 2.8, -2566 }, { 307, 2.8, -2565 }, { 308, 2.6, -2564 }, { 308, 2.5, -2563 }, { 309, 2.4, -2562 }, { 310, 2.2, -2561 }, { 311, 2, -2560 }, { 311, 1.9, -2559 }, { 312, 1.8, -2558 }, { 312, 1.7, -2557 }, { 312, 1, -2556 }, { 311, 1.1, -2555 }, { 310, 1.1, -2554 }, { 310, 1.3, -2553 }, { 310, 1.4, -2552 }, { 309, 1.4, -2551 }, { 303, 1.4, -2544 } },
			{ { 281, 3.1, -2600 }, { 283, 3.1, -2596 }, { 284, 3.1, -2595 }, { 285, 3.1, -2594 }, { 285, 3.1, -2593 }, { 286, 3.1, -2592 }, { 287, 3.1, -2591 }, { 288, 3.1, -2590 }, { 289, 3.1, -2589 }, { 290, 3.1, -2588 }, { 291, 3.1, -2587 } },
			{ { 373, 3.2, -2583 } },
			{ { 361, 2.9, -2581 }, { 366, 3.3, -2577 } },
			{ { 365, 2.4, -2591 }, { 369, 2.4, -2594 } },
			{ { 342, 5, -2541 }, { 337, 4, -2544 }, { 336, 3.9, -2545 }, { 334, 3.7, -2546 } },
			{ { 377, 3.8, -2578 }, { 373, 3.4, -2580 }, { 372, 3.3, -2581 } },
			{ { 397, 2.5, -2615 }, { 393, 2.3, -2615 } },
			{ { 331, 3.6, -2546 }, { 333, 3.8, -2545 } },
			{ { 413, 0.9, -2640 }, { 412, 1.9, -2630 } },
		},
		graze = {
		},
		smoke = {
		},
	},
	gilded_path = {
		spots = {
			{ id = "astorre_gate", x = -5230.1, y = 389.1, z = -6253, yaw = -90 },
			{ id = "auramvale_north", x = -3959.1, y = 179.8, z = -2092, yaw = -90 },
			{ id = "astorre_1", x = -4886, y = 110.5, z = -5667.4, yaw = -52 },
			{ id = "astorre_2", x = -4469.2, y = 144.6, z = -4819.6, yaw = 108 },
			{ id = "astorre_3", x = -4217.1, y = 143.5, z = -3800.7, yaw = -79 },
			{ id = "astorre_4", x = -4032.4, y = 130.3, z = -2868.8, yaw = 99 },
			{ id = "auramvale_south", x = -3943.1, y = 179.8, z = -509, yaw = -90 },
			{ id = "wall_1", x = -3585.5, y = 182.8, z = 1549.4, yaw = -71 },
			{ id = "wall_2", x = -3127.5, y = 192.4, z = 2658.4, yaw = 113 },
			{ id = "wall_3", x = -2774.3, y = 238, z = 3593.4, yaw = -72 },
			{ id = "lumengard_gate", x = -2634.1, y = 207.8, z = 4332, yaw = -90 },
			{ id = "vessina_1", x = -4344.8, y = 160.2, z = 698.4, yaw = -162 },
			{ id = "vessina_gate", x = -5561.2, y = 93.8, z = 1273.2, yaw = -150 },
			{ id = "wine_a", x = -3841.4, y = 154.1, z = 568.1, yaw = 0 },
			{ id = "wine_b", x = -5564.6, y = 93.9, z = 1275.3, yaw = 0 },
			{ id = "goods_a", x = -4928.7, y = 127.4, z = -5730, yaw = 0 },
			{ id = "goods_b", x = -3959, y = 179.8, z = -2086, yaw = 0 },
			{ id = "hay_a", x = -6131, y = 146.2, z = -2775, yaw = 0 },
			{ id = "hay_b", x = -4259.1, y = 149.7, z = -4023.4, yaw = 0 },
		},
		lanes = {
			{ { -5230, 389.1, -6255 }, { -5229.1, 389.2, -6225 }, { -5224.7, 389.2, -6183.2 }, { -5214.3, 380.6, -6130.2 }, { -5209.6, 377.7, -6112.9 }, { -5206.1, 375.4, -6101.4 }, { -5191.9, 358.1, -6061.8 }, { -5187.2, 352.7, -6050.8 }, { -5168.8, 332, -6013 }, { -5144, 303.4, -5971.9 }, { -5108.2, 268.8, -5923.8 }, { -5076.7, 239.6, -5887.5 }, { -5043.9, 212.6, -5852.4 }, { -5010.4, 184.4, -5817.9 }, { -4977.2, 159.5, -5783.3 }, { -4936.6, 131.7, -5739 }, { -4928.7, 127.4, -5730 }, { -4905.4, 116.9, -5702.6 }, { -4897.7, 114.2, -5693.3 }, { -4882.7, 110.8, -5674.6 }, { -4875.3, 109.8, -5665.1 }, { -4860.8, 109.3, -5646 }, { -4822.5, 110.8, -5592.2 }, { -4786.6, 113.5, -5536.8 }, { -4755.8, 117.3, -5485.3 }, { -4726.6, 121.4, -5432.8 }, { -4696.2, 125, -5374.2 }, { -4669.9, 128, -5320.2 }, { -4644.8, 130.4, -5265.7 }, { -4620.8, 132.4, -5210.7 }, { -4597.7, 133.1, -5155.3 }, { -4575.5, 133.7, -5099.5 }, { -4554.1, 134.3, -5043.4 }, { -4531.3, 136.4, -4981.4 }, { -4509.4, 139.7, -4919.1 }, { -4488.2, 143.2, -4856.6 }, { -4469.5, 145.2, -4799.5 }, { -4449.6, 146.4, -4736.6 }, { -4432, 147.3, -4679.2 }, { -4414.8, 147.8, -4621.7 }, { -4398, 147.4, -4564 }, { -4380.1, 147.2, -4500.5 }, { -4364.2, 147, -4442.6 }, { -4348.6, 146.7, -4384.6 }, { -4331.8, 147.9, -4320.8 }, { -4317, 149.1, -4262.6 }, { -4302.4, 150.4, -4204.4 }, { -4288.1, 151.1, -4146.1 }, { -4274.1, 150.6, -4087.7 }, { -4260.4, 149.8, -4029.2 }, { -4247, 148.4, -3970.7 }, { -4232.5, 146.4, -3906.3 }, { -4219.6, 144.5, -3847.7 }, { -4207, 143.2, -3789 }, { -4194.5, 142.3, -3730.2 }, { -4181.2, 141.3, -3665.6 }, { -4169.2, 140.4, -3606.7 }, { -4156.4, 139.7, -3542 }, { -4144.9, 140.2, -3483 }, { -4132.6, 140.6, -3418.2 }, { -4121.6, 139.8, -3359.2 }, { -4110.9, 138.4, -3300.1 }, { -4100.3, 135.9, -3241 }, { -4089, 133, -3175.9 }, { -4077.9, 131.6, -3110.8 }, { -4068.1, 130.2, -3051.6 }, { -4058.6, 131.1, -2992.3 }, { -4049.3, 131.3, -2933 }, { -4039.3, 130.3, -2867.8 }, { -4037.5, 129.9, -2855.9 }, { -4028.8, 125.2, -2796.5 }, { -4020.4, 122.7, -2737 }, { -4016.3, 123, -2707.3 }, { -4008.3, 127.6, -2647.8 }, { -4002.9, 131.3, -2606.1 }, { -3995.5, 140.2, -2546.6 }, { -3988.6, 151.5, -2486.9 }, { -3981.4, 163.4, -2421.3 }, { -3975.4, 173, -2361.6 }, { -3974.3, 174.4, -2349.6 }, { -3969, 178.1, -2289.8 }, { -3966.7, 179.6, -2259.9 }, { -3962.7, 179.8, -2200 }, { -3960, 179.8, -2140 }, { -3959, 179.8, -2086 } },
			{ { -3943, 179.8, -511 }, { -3942.7, 179.8, -451 }, { -3941.6, 179.9, -385.1 }, { -3940, 179.9, -325.1 }, { -3938, 178.7, -271.2 }, { -3934.9, 174.4, -205.3 }, { -3932.5, 171.4, -163.4 }, { -3928.6, 165.2, -103.5 }, { -3923.5, 158.6, -37.8 }, { -3918.3, 152.9, 22 }, { -3913, 148.1, 75.7 }, { -3905.9, 145.4, 141.3 }, { -3898.1, 143.4, 206.8 }, { -3890.3, 143.8, 266.3 }, { -3881.1, 144.2, 331.6 }, { -3871.1, 145.2, 396.8 }, { -3865.4, 145.6, 432.3 }, { -3854.3, 148.8, 497.3 }, { -3843.6, 152.9, 556.4 }, { -3831.2, 159.4, 621.1 }, { -3818.1, 165.9, 685.8 }, { -3811.9, 168.8, 715.1 }, { -3797.9, 173.2, 779.6 }, { -3783.1, 176.7, 843.9 }, { -3767.7, 179.3, 908 }, { -3751.7, 182.8, 972 }, { -3736.6, 186.9, 1030.1 }, { -3719.3, 191.1, 1093.7 }, { -3703.2, 193.3, 1151.5 }, { -3684.8, 192.7, 1214.9 }, { -3665.9, 191.4, 1278.1 }, { -3646.5, 188.3, 1341.1 }, { -3628.3, 186.3, 1398.3 }, { -3607.9, 184.7, 1461 }, { -3586.9, 183.3, 1523.5 }, { -3565.5, 181.9, 1585.9 }, { -3543.6, 181, 1648.1 }, { -3523.3, 181.4, 1704.6 }, { -3500.5, 182.3, 1766.5 }, { -3477.4, 183.3, 1828.3 }, { -3453.9, 184, 1889.9 }, { -3430, 185.8, 1951.4 }, { -3405.8, 188.4, 2012.8 }, { -3381.3, 190.2, 2074 }, { -3356.5, 191.6, 2135.2 }, { -3331.4, 192.4, 2196.2 }, { -3310.8, 191.2, 2246 }, { -3287.6, 187.5, 2301.4 }, { -3262, 184.9, 2362.1 }, { -3236.2, 182.1, 2422.9 }, { -3210.3, 180.4, 2483.5 }, { -3184.3, 180.2, 2544.2 }, { -3163, 180.5, 2593.7 }, { -3158.2, 181.1, 2604.8 }, { -3153.5, 182.6, 2615.8 }, { -3127.4, 195.9, 2676.4 }, { -3115.5, 201.2, 2703.9 }, { -3101.3, 205.6, 2737 }, { -3080, 210.6, 2786.6 }, { -3072.9, 213.2, 2803.1 }, { -3047, 226.3, 2863.8 }, { -3040, 229.4, 2880.3 }, { -3035.3, 231.1, 2891.4 }, { -3026, 233.3, 2913.5 }, { -3000.4, 235.8, 2974.3 }, { -2975, 241.1, 3035.2 }, { -2956.7, 244.2, 3079.5 }, { -2934.1, 246.3, 3135.1 }, { -2909.6, 251.9, 3196.3 }, { -2898.6, 253.1, 3224.2 }, { -2889.9, 252.6, 3246.6 }, { -2868.4, 247.9, 3302.6 }, { -2845.3, 246.7, 3364.3 }, { -2830.9, 246.1, 3403.8 }, { -2808.9, 243.2, 3466 }, { -2787.6, 240.6, 3528.4 }, { -2767.2, 238, 3591.1 }, { -2761.8, 237.7, 3608.3 }, { -2742.7, 238.3, 3671.4 }, { -2732.7, 238.2, 3706 }, { -2727.9, 237.3, 3723.3 }, { -2712.3, 230.9, 3781.3 }, { -2709.3, 229.6, 3792.9 }, { -2703.5, 228.4, 3816.1 }, { -2700.7, 227.1, 3827.8 }, { -2697.9, 226.5, 3839.5 }, { -2687.2, 226.1, 3886.2 }, { -2676.1, 221.6, 3939.1 }, { -2664.1, 214.2, 4003.9 }, { -2656.4, 212.5, 4051.3 }, { -2651.4, 208.5, 4086.9 }, { -2648.3, 207.5, 4110.7 }, { -2641.4, 206.9, 4176.3 }, { -2636.6, 205.6, 4242.1 }, { -2635, 206.2, 4278 }, { -2634.7, 207.5, 4290 }, { -2634, 207.8, 4338 } },
			{ { -3841.4, 154.1, 568.1 }, { -3906.1, 155.3, 581.1 }, { -3970.4, 157.8, 595.8 }, { -4034.4, 160.8, 611.8 }, { -4092.4, 162.7, 627.3 }, { -4155.9, 164.1, 645.4 }, { -4219.1, 163.8, 664.4 }, { -4236.3, 163.8, 669.7 }, { -4299.1, 161.6, 689.7 }, { -4356.1, 159.8, 708.5 }, { -4418.5, 158.2, 729.9 }, { -4480.7, 157.4, 752 }, { -4542.6, 155.9, 774.8 }, { -4604.3, 154.1, 798.2 }, { -4660.2, 151.9, 820 }, { -4721.5, 151.3, 844.6 }, { -4782.4, 151.2, 869.8 }, { -4843.1, 152.4, 895.7 }, { -4903.5, 154.8, 922.3 }, { -4952.7, 157.1, 944.6 }, { -5012.5, 157.2, 972.4 }, { -5039.6, 157.7, 985.3 }, { -5050.4, 158.9, 990.6 }, { -5082.7, 158.6, 1006.4 }, { -5093.5, 157.4, 1011.7 }, { -5147, 156.3, 1038.8 }, { -5178.9, 154.2, 1055.4 }, { -5189.6, 151.6, 1061 }, { -5242.3, 136.3, 1089.5 }, { -5299.8, 123.1, 1121.9 }, { -5356.9, 111.8, 1155 }, { -5398.4, 104.3, 1179.1 }, { -5450.3, 97.8, 1209.1 }, { -5502.3, 94.2, 1239.2 }, { -5559.4, 93.8, 1272.3 }, { -5564.6, 93.9, 1275.3 } },
			{ { -6131, 146.2, -2775 }, { -6121, 146.2, -2768.4 }, { -6069.8, 138.8, -2737.2 }, { -6011, 134.7, -2707.5 }, { -5949.8, 130.7, -2683 }, { -5892.4, 128.1, -2665.9 }, { -5839.6, 125.3, -2655 }, { -5786.1, 122.4, -2648.7 }, { -5738.2, 120.4, -2646.9 }, { -5678.3, 118, -2649.7 }, { -5613.1, 114.5, -2659 }, { -5549, 112.4, -2674.3 }, { -5486.4, 110, -2695.1 }, { -5425.7, 108, -2720.6 }, { -5382.7, 108.3, -2741.8 }, { -5325.2, 112.4, -2774.1 }, { -5269.7, 116.7, -2809.6 }, { -5216.1, 120.8, -2847.9 }, { -5164.2, 122.2, -2888.6 }, { -5114.1, 125.2, -2931.4 }, { -5065.5, 129.6, -2976 }, { -5018.4, 136.3, -3022.2 }, { -4972.8, 141.4, -3069.7 }, { -4928.4, 146.1, -3118.4 }, { -4885.2, 149.6, -3168.2 }, { -4843.1, 152.3, -3219 }, { -4802.1, 153.4, -3270.6 }, { -4762, 154.3, -3322.9 }, { -4722.8, 152.9, -3375.9 }, { -4684.4, 151.3, -3429.5 }, { -4646.6, 149.7, -3483.5 }, { -4609.4, 147.6, -3537.9 }, { -4572.6, 146.2, -3592.6 }, { -4536.1, 143.8, -3647.5 }, { -4499.7, 141.8, -3702.4 }, { -4463, 141.1, -3757.2 }, { -4425.8, 141.1, -3811.6 }, { -4387.5, 143.4, -3865.3 }, { -4347.8, 146.2, -3917.9 }, { -4306.3, 148.1, -3969.1 }, { -4263.1, 149.7, -4018.9 }, { -4259.1, 149.7, -4023.4 } },
		},
		graze = {
			meadow_cow_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4221.9, 140.7, -3673.7, 253 }, { -4224.8, 140.5, -3655, 321 }, { -4238.7, 141, -3681.4, 65 } } },
			farm_hen_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4304.1, 141.3, -3702, 302 }, { -4303.1, 141.3, -3709.5, 273 }, { -4299.2, 141.3, -3701.9, 201 } } },
			farm_hen_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4298.6, 141.3, -3706, 238 }, { -4292.4, 141.3, -3704.6, 342 }, { -4295.7, 141.3, -3707.4, 239 } } },
			farm_hen_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4294.4, 141.2, -3697.5, 326 }, { -4287.1, 141.3, -3701.8, 130 }, { -4287.3, 141.2, -3694.9, 251 } } },
			farm_hen_4 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4297.3, 141.3, -3701.5, 136 }, { -4292.6, 141.2, -3698.6, 140 }, { -4300.7, 141.2, -3697.9, 4 } } },
			farm_hen_5 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4295.9, 141.2, -3697.4, 97 }, { -4290.4, 141.2, -3695.5, 49 }, { -4302, 141.2, -3700.4, 42 } } },
			farm_hen_6 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4300.5, 141.3, -3702.2, 125 }, { -4301.9, 141.3, -3706.8, 140 }, { -4305.1, 141.2, -3700.3, 70 } } },
			farm_hen_7 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -4296, 141.2, -3699.2, 323 }, { -4301, 141.3, -3704.1, 31 }, { -4287.6, 141.2, -3697.6, 39 } } },
			meadow_sheep_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4133.7, 140.8, -3729.4, 221 }, { -4136, 141.1, -3743.5, 88 }, { -4127.2, 140.8, -3732, 59 } } },
			meadow_sheep_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4098.5, 140.1, -3685.2, 326 }, { -4105.3, 139.8, -3677.7, 55 }, { -4096.5, 140, -3678.9, 183 } } },
			meadow_sheep_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4134.3, 140.5, -3712.7, 129 }, { -4126.3, 140.4, -3714.2, 46 }, { -4147.8, 140.7, -3714, 329 } } },
			meadow_sheep_4 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4092.1, 140.2, -3688.6, 290 }, { -4098.8, 140.4, -3701.7, 53 }, { -4078.8, 140.5, -3694, 138 } } },
			meadow_sheep_5 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4136.7, 140.6, -3716.2, 190 }, { -4130.2, 140.4, -3707.3, 306 }, { -4143.6, 140.9, -3730.5, 193 } } },
			meadow_sheep_6 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4097.1, 140.3, -3698.2, 213 }, { -4086.7, 140.5, -3698, 144 }, { -4098.4, 140.6, -3714.2, 276 } } },
			meadow_sheep_7 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4139, 140.6, -3712.6, 115 }, { -4147.1, 140.5, -3703, 67 }, { -4132.2, 140.3, -3702.6, 190 } } },
			meadow_sheep_8 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4101.3, 140.5, -3707.2, 159 }, { -4099.6, 140.7, -3720, 300 }, { -4108.6, 140.6, -3720.3, 139 } } },
			meadow_sheep_9 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4147.3, 141, -3729.4, 147 }, { -4138.4, 140.9, -3735.3, 29 }, { -4152, 140.9, -3724.7, 36 } } },
			meadow_sheep_10 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4104.5, 140.4, -3705.4, 338 }, { -4091.6, 140.5, -3702.9, 2 }, { -4108.3, 140.5, -3713.1, 15 } } },
			meadow_sheep_11 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4151.5, 141.2, -3738.4, 48 }, { -4139.5, 141.2, -3748.8, 185 }, { -4163.8, 141.2, -3736.3, 213 } } },
			meadow_sheep_12 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4109.5, 139.7, -3675, 160 }, { -4111, 139.9, -3685.2, 352 }, { -4095.8, 139.9, -3671.4, 73 } } },
			meadow_sheep_13 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4127.2, 140.6, -3725.2, 83 }, { -4118.4, 140.6, -3724.7, 148 }, { -4133.4, 140.9, -3737.1, 305 } } },
			meadow_sheep_14 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4114.3, 140.3, -3709.2, 69 }, { -4119, 140.2, -3701.9, 104 }, { -4119, 140.4, -3714.8, 238 } } },
			meadow_sheep_15 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4134.1, 140.4, -3707.2, 41 }, { -4134.5, 140.2, -3693.7, 150 }, { -4141.4, 140.3, -3697.2, 346 } } },
			meadow_sheep_16 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4097.3, 140, -3681.2, 42 }, { -4104.8, 139.9, -3683, 86 }, { -4091, 140, -3675.7, 18 } } },
			meadow_sheep_17 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4153.1, 141, -3731.7, 208 }, { -4140.9, 140.8, -3726, 278 }, { -4163.1, 141.1, -3728.4, 237 } } },
			meadow_cow_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4058, 140.1, -3650.4, 230 }, { -4049.4, 140.5, -3653.1, 303 }, { -4043.4, 140.4, -3634.2, 222 } } },
			meadow_cow_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -4055.5, 139.8, -3630.1, 130 }, { -4043.2, 140.1, -3619.6, 233 }, { -4074.4, 139.3, -3623.6, 95 } } },
		},
		smoke = {
		},
	},
	hearthholm = {
		spots = {
			{ id = "door_1", x = -6768.4, y = 124.1, z = 4843.3, yaw = 120 },
			{ id = "door_2", x = -6813.5, y = 124, z = 4766.4, yaw = 138 },
			{ id = "door_3", x = -6940.2, y = 124, z = 4728.6, yaw = 160 },
			{ id = "door_4", x = -6987.9, y = 123.8, z = 4897.1, yaw = 302 },
			{ id = "door_5", x = -6917.8, y = 123.9, z = 4950.6, yaw = 323 },
			{ id = "field_1", x = -6642.4, y = 124.2, z = 4751, yaw = 230 },
			{ id = "field_2", x = -6701.1, y = 123.9, z = 4721.3, yaw = 50 },
			{ id = "dairy", x = -6677.2, y = 123.9, z = 4745.8, yaw = 140 },
			{ id = "well", x = -6835.2, y = 124, z = 4825.7, yaw = 230 },
			{ id = "stall", x = -6878.8, y = 124, z = 4763.1, yaw = 104 },
			{ id = "bench_1", x = -6945, y = 124, z = 4775.9, yaw = 230, seat = 2.3 },
			{ id = "bench_2", x = -6952.7, y = 124, z = 4785.1, yaw = 230, seat = 2.3 },
			{ id = "hearth_1", x = -6888.6, y = 124.5, z = 4825, yaw = 177 },
			{ id = "hearth_2", x = -6871.1, y = 124.5, z = 4833.6, yaw = 131 },
			{ id = "hearth_3", x = -6911.7, y = 124.5, z = 4862.5, yaw = 300 },
			{ id = "gather_1", x = -6864, y = 124.5, z = 4847.6, yaw = 100, seat = 2.3 },
			{ id = "gather_2", x = -6864.8, y = 124.5, z = 4843.4, yaw = 100, seat = 2.3 },
			{ id = "gather_3", x = -6865.4, y = 124.5, z = 4858.8, yaw = 75, seat = 2.3 },
			{ id = "gather_4", x = -6864.3, y = 124.5, z = 4854.7, yaw = 75, seat = 2.3 },
			{ id = "gather_5", x = -6871.4, y = 124.5, z = 4868.3, yaw = 50, seat = 2.3 },
			{ id = "gather_6", x = -6868.7, y = 124.5, z = 4865.1, yaw = 50, seat = 2.3 },
			{ id = "gather_7", x = -6880.9, y = 124.5, z = 4874.5, yaw = 25, seat = 2.3 },
			{ id = "gather_8", x = -6877.1, y = 124.5, z = 4872.7, yaw = 25, seat = 2.3 },
			{ id = "gather_9", x = -6892.1, y = 124.5, z = 4876, yaw = 0, seat = 2.3 },
			{ id = "gather_10", x = -6887.9, y = 124.5, z = 4876, yaw = 0, seat = 2.3 },
			{ id = "gather_11", x = -6902.9, y = 124.5, z = 4872.7, yaw = 335, seat = 2.3 },
			{ id = "gather_12", x = -6899.1, y = 124.5, z = 4874.5, yaw = 335, seat = 2.3 },
			{ id = "table_1", x = -6938.5, y = 124, z = 4744.8, yaw = 50, seat = 1.7 },
			{ id = "table_2", x = -6944.7, y = 124, z = 4739.7, yaw = 230, seat = 1.7 },
			{ id = "table_3", x = -6949, y = 124, z = 4738.6, yaw = 50, seat = 1.7 },
			{ id = "table_4", x = -6955.1, y = 124, z = 4733.5, yaw = 230, seat = 1.7 },
			{ id = "tavern_door", x = -6959.6, y = 124, z = 4787.8, yaw = 230 },
			{ id = "forge", x = -7036.1, y = 124.6, z = 4921.3, yaw = -25 },
			{ id = "shrine", x = -6740.4, y = 118.8, z = 4982.3, yaw = 50 },
			{ id = "nets", x = -6683.4, y = 2.9, z = 5207.6, yaw = 309 },
			{ id = "road_in", x = -6849.2, y = 123.9, z = 4535.8, yaw = 104 },
			{ id = "lawn_bench_1", x = -6867.5, y = 124.2, z = 4794.8, yaw = 135, seat = 2.1 },
			{ id = "lawn_bench_2", x = -6865.5, y = 124.2, z = 4797.2, yaw = 135, seat = 2.1 },
			{ id = "chat_1", x = -6849, y = 124.2, z = 4790, yaw = 180 },
			{ id = "chat_2", x = -6849, y = 124.2, z = 4794.6, yaw = 0 },
			{ id = "chat_3", x = -6893, y = 124, z = 4747, yaw = -90 },
			{ id = "chat_4", x = -6888.4, y = 124, z = 4747, yaw = 90 },
			{ id = "play_1", x = -6884, y = 124.2, z = 4803, yaw = 0 },
			{ id = "play_2", x = -6884, y = 124.2, z = 4805.5, yaw = 0 },
			{ id = "load_1", x = -6916, y = 124.3, z = 4937, yaw = 90 },
			{ id = "load_2", x = -6874, y = 124, z = 4768, yaw = 90 },
			{ id = "wall_work", x = -6931, y = 124.1, z = 4924.4, yaw = 180 },
			{ id = "tavern_in", x = -6956.1, y = 124, z = 4790.7, yaw = 50 },
			{ id = "stall_keeper", x = -6888, y = 124, z = 4761.5, yaw = -76 },
			{ id = "fire_1", x = -6905.9, y = 124.2, z = 4840.8, yaw = -120 },
			{ id = "fire_2", x = -6897.8, y = 124.2, z = 4833.3, yaw = -155 },
			{ id = "fire_3", x = -6885.2, y = 124.2, z = 4832.2, yaw = 165 },
			{ id = "fire_4", x = -6875.9, y = 124.2, z = 4838.2, yaw = 130 },
		},
		lanes = {
			{ { -6683.4, 2.9, 5207.6 }, { -6702.4, 4.5, 5217.6 }, { -6707.3, 6.2, 5201.7 }, { -6706.9, 8.6, 5190.3 }, { -6704.3, 11.4, 5179.4 }, { -6710.2, 13.4, 5184.9 }, { -6735.1, 18.7, 5208.4 }, { -6765, 22.8, 5240.8 }, { -6774.5, 24.6, 5253.7 }, { -6787.4, 29.5, 5284.7 }, { -6795, 33.2, 5303.1 }, { -6800.3, 34.9, 5307.8 }, { -6801.9, 39.3, 5289.5 }, { -6806.3, 40.5, 5287 }, { -6847.4, 47.8, 5304.8 }, { -6865.4, 51.9, 5309.2 }, { -6867.9, 53, 5305.9 }, { -6866.7, 55.3, 5295.1 }, { -6849.4, 60.6, 5257.4 }, { -6833.8, 64.8, 5232.6 }, { -6825.8, 69, 5218.5 }, { -6827.6, 70.1, 5214.4 }, { -6834.1, 71.9, 5212.8 }, { -6836.2, 73.9, 5205.9 }, { -6845, 76.3, 5202.4 }, { -6840, 78.7, 5194.8 }, { -6823.8, 82.8, 5177.1 }, { -6797.7, 87.2, 5150.7 }, { -6796, 88.4, 5145.6 }, { -6808.7, 90.8, 5146.7 }, { -6852.1, 97.2, 5161.1 }, { -6855.1, 98, 5160 }, { -6853, 100.2, 5151.3 }, { -6816.5, 109.6, 5089.2 }, { -6814.7, 111.7, 5077.7 }, { -6818, 113.1, 5072.3 }, { -6822.3, 113.8, 5072.6 }, { -6829.5, 114.7, 5062.6 }, { -6835.3, 118.7, 5053.9 }, { -6857.8, 122, 5015.4 }, { -6874.1, 124.1, 4983.5 }, { -6889.1, 123.9, 4950 }, { -6891.2, 123.9, 4949.5 }, { -6896.4, 123.9, 4938.6 }, { -6900.4, 123.9, 4934 }, { -6902.7, 124, 4924.2 }, { -6900.3, 124, 4918.3 }, { -6900.7, 124, 4914.1 }, { -6886.5, 124, 4898.7 }, { -6879.7, 124, 4895.2 }, { -6863.9, 124, 4881.1 }, { -6851, 124, 4865.8 }, { -6839.6, 124, 4850.6 }, { -6840.6, 124, 4830.1 }, { -6837.4, 124, 4826.2 }, { -6835.4, 124, 4825.3 } },
			{ { -6849.4, 123.9, 4535.5 }, { -6848.2, 123.9, 4540.4 }, { -6842, 124, 4547 }, { -6842.6, 124, 4564.8 }, { -6850.3, 124, 4574 }, { -6848.6, 124, 4601.5 }, { -6853.8, 124, 4606.2 }, { -6857.9, 124, 4608 }, { -6860.4, 124, 4612.5 }, { -6863.9, 124, 4653.9 }, { -6863.5, 124, 4658.2 }, { -6867.7, 124, 4691.2 }, { -6868.3, 124, 4709 }, { -6872.6, 124, 4715.7 }, { -6871.4, 124, 4722 }, { -6865.4, 124, 4725.8 }, { -6864.1, 124, 4739.8 }, { -6862.3, 124, 4761 }, { -6860.5, 124, 4772.9 }, { -6852.8, 124, 4780.7 }, { -6849.7, 124, 4816 }, { -6837.4, 124, 4826.2 } },
			{ { -6959.3, 124, 4787.9 }, { -6955.5, 124, 4791.1 }, { -6954.7, 124, 4791.8 }, { -6949.8, 124, 4790.6 }, { -6948.6, 124, 4789.1 }, { -6940.8, 124, 4779.9 }, { -6918.2, 124, 4754.5 }, { -6916.9, 124, 4753 }, { -6905, 124, 4751.2 }, { -6896.7, 124, 4741.3 }, { -6878.2, 124, 4741.1 }, { -6864.1, 124, 4739.8 } },
			{ { -6878.4, 124, 4763.1 }, { -6862.3, 124, 4761 } },
			{ { -6768.5, 124.1, 4843.6 }, { -6774.5, 124.1, 4847.7 }, { -6788.1, 124.1, 4846.8 }, { -6797.1, 124.1, 4840.5 }, { -6811.1, 124, 4835.3 }, { -6829.2, 124, 4822.7 }, { -6834.1, 124, 4823.8 }, { -6835.4, 124, 4825.3 } },
			{ { -6888.6, 124, 4825 }, { -6873.3, 124, 4822.3 }, { -6868, 124, 4817.6 }, { -6849.7, 124, 4816 } },
			{ { -6870.9, 124, 4833.4 }, { -6873.3, 124, 4822.3 } },
			{ { -6911.7, 124, 4861.8 }, { -6914.1, 124, 4850.7 }, { -6909.1, 124, 4843.1 }, { -6909, 124, 4835.3 }, { -6901.3, 124, 4826.1 }, { -6888.6, 124, 4825 } },
			{ { -6945.4, 124, 4776.1 }, { -6940.8, 124, 4779.9 } },
			{ { -6953.2, 124, 4785.3 }, { -6948.6, 124, 4789.1 } },
			{ { -6939.7, 124, 4728.7 }, { -6937.4, 124, 4730.6 }, { -6931.2, 124, 4735.8 }, { -6917.4, 124, 4747.3 }, { -6916.9, 124, 4753 } },
			{ { -6988.1, 123.8, 4896.9 }, { -6987.5, 123.8, 4896.1 }, { -6979.8, 123.9, 4887 }, { -6955, 123.9, 4885.5 }, { -6949, 123.9, 4881.4 }, { -6942.5, 123.9, 4875.2 }, { -6936.2, 124, 4873.9 }, { -6929, 124, 4866.9 }, { -6922.3, 124, 4862.1 }, { -6911.7, 124, 4861.8 } },
			{ { -6918.1, 123.9, 4950.4 }, { -6904.6, 123.9, 4934.3 }, { -6900.4, 123.9, 4934 } },
			{ { -7036.3, 124.6, 4921.7 }, { -7036.2, 124.6, 4915.3 }, { -7026.7, 124.4, 4910.2 }, { -7023.6, 124.4, 4905 }, { -7027.8, 124, 4857.1 }, { -7026.8, 124, 4852.7 }, { -7022.7, 123.9, 4851 }, { -7003.6, 123.9, 4850 }, { -6998.8, 123.9, 4855.3 }, { -6994.4, 123.9, 4890.4 }, { -6987.5, 123.8, 4896.1 } },
			{ { -6740, 118.7, 4982.4 }, { -6745.6, 119, 4982.9 }, { -6747, 119, 4983 }, { -6755.4, 119.2, 4985.2 }, { -6766.3, 118.7, 4998.2 }, { -6803.7, 121.7, 5000.7 }, { -6809.7, 122, 4997 }, { -6825.8, 122.1, 4999.1 }, { -6831.8, 121.9, 5004.6 }, { -6850.7, 122, 5007 }, { -6857.8, 122, 5015.4 } },
			{ { -6813.5, 124, 4766.7 }, { -6824.6, 124, 4778.3 }, { -6852.8, 124, 4780.7 } },
			{ { -6642.4, 124.2, 4751 }, { -6641.3, 124.3, 4763.7 }, { -6632.1, 124.4, 4771.4 }, { -6633.7, 124.4, 4777.9 }, { -6654.1, 124.1, 4803.8 }, { -6654.6, 124.1, 4806 }, { -6674.9, 123.9, 4809.9 }, { -6678.3, 123.9, 4810.9 }, { -6701.7, 123.9, 4835.7 }, { -6710.5, 124, 4841.4 }, { -6738, 124.1, 4850.9 }, { -6757.1, 124.1, 4851.9 }, { -6764.4, 124.1, 4849.7 }, { -6768.3, 124.1, 4845 }, { -6768.5, 124.1, 4843.6 } },
			{ { -6677, 123.9, 4745.5 }, { -6667.1, 123.9, 4744.6 }, { -6651.1, 124.1, 4756.7 }, { -6642.7, 124.3, 4763.8 }, { -6641.3, 124.3, 4763.7 } },
			{ { -6701.1, 123.9, 4721.3 }, { -6702.9, 123.9, 4717.2 }, { -6703, 123.9, 4715.8 }, { -6703.1, 123.9, 4714.4 }, { -6728.5, 124, 4691.8 }, { -6754.6, 124, 4669.9 }, { -6769.9, 124, 4657.1 }, { -6776.4, 124, 4655.5 }, { -6784.7, 124, 4649.9 }, { -6803, 124, 4651.5 }, { -6807.1, 124, 4653.2 }, { -6855, 124, 4657.4 }, { -6863.5, 124, 4658.2 } },
			{ { -6938.9, 124, 4745 }, { -6931.2, 124, 4735.8 } },
			{ { -6945.1, 124, 4739.8 }, { -6940.6, 124, 4734.5 }, { -6937.4, 124, 4730.6 } },
			{ { -6949.4, 124, 4738.8 }, { -6945.1, 124, 4739.8 } },
			{ { -6955.5, 124, 4733.6 }, { -6946.4, 124, 4732.1 }, { -6940.6, 124, 4734.5 } },
			{ { -6864, 124, 4847 }, { -6866.3, 124, 4845.1 }, { -6870.1, 124, 4841.9 }, { -6870.9, 124, 4833.4 } },
			{ { -6865, 124, 4843.6 }, { -6866.3, 124, 4845.1 } },
			{ { -6865.8, 124, 4858.5 }, { -6858.5, 124, 4860.7 }, { -6851, 124, 4865.8 } },
			{ { -6864, 124, 4854.8 }, { -6865.8, 124, 4858.5 } },
			{ { -6871.4, 124, 4868.2 }, { -6868.6, 124, 4868 }, { -6865.7, 124, 4867.8 }, { -6858.5, 124, 4860.7 } },
			{ { -6868.8, 124, 4865.2 }, { -6868.6, 124, 4868 } },
			{ { -6880.7, 124, 4874.7 }, { -6877.9, 124, 4874.5 }, { -6874.2, 124, 4876.3 }, { -6870.1, 124, 4874.5 }, { -6865.7, 124, 4867.8 } },
			{ { -6877.4, 124, 4872.3 }, { -6877.9, 124, 4874.5 } },
			{ { -6892, 124, 4875.7 }, { -6889.7, 124, 4877.7 }, { -6885.9, 124, 4880.9 }, { -6875.5, 124, 4877.8 }, { -6874.2, 124, 4876.3 } },
			{ { -6888.4, 124, 4876.1 }, { -6889.7, 124, 4877.7 } },
			{ { -6902.9, 124, 4873.1 }, { -6911.4, 124, 4864.7 }, { -6911.7, 124, 4861.8 } },
			{ { -6899.2, 124, 4874.9 }, { -6902.9, 124, 4873.1 } },
			{ { -6850.8, 124.2, 4804 }, { -6884, 124.2, 4804 } },
			{ { -6888, 124, 4761.5 }, { -6893, 124, 4775 }, { -6884, 124.2, 4804 } },
		},
		graze = {
			hearthholm_sheep_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6671.1, 123.9, 4775.1, 73 }, { -6673.5, 123.9, 4784.5, 118 }, { -6672.9, 123.9, 4761.3, 270 } } },
			hearthholm_sheep_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6669.6, 123.9, 4783.6, 327 }, { -6669.2, 123.9, 4769.5, 293 }, { -6675.7, 123.8, 4769.6, 87 } } },
			hearthholm_sheep_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6660.4, 124.1, 4771.1, 265 }, { -6662.9, 124, 4763.8, 185 }, { -6670.1, 123.9, 4754.8, 59 } } },
			hearthholm_sheep_4 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6660.7, 124, 4773.2, 232 }, { -6654.9, 124.1, 4768.6, 237 }, { -6663.3, 124, 4783, 154 } } },
			hearthholm_sheep_5 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6681.6, 123.9, 4774.6, 213 }, { -6675.5, 123.9, 4778.3, 183 }, { -6670.7, 123.9, 4790.2, 44 } } },
			hearthholm_sheep_6 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6656.8, 124.1, 4770, 278 }, { -6667.9, 123.9, 4759.7, 143 }, { -6665.6, 124, 4777.4, 45 } } },
			hearthholm_sheep_7 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6725.2, 124, 4651.7, 147 }, { -6720.9, 124, 4658.1, 33 }, { -6737, 124, 4653.5, 228 } } },
			hearthholm_sheep_8 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6700.4, 124, 4660, 206 }, { -6711, 124, 4667.3, 271 }, { -6711.7, 124, 4650.9, 282 } } },
			hearthholm_sheep_9 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6706, 124, 4647.6, 158 }, { -6717.8, 124, 4636, 307 }, { -6697.2, 123.9, 4654.3, 323 } } },
			hearthholm_sheep_10 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6713.7, 124, 4646.3, 136 }, { -6712.7, 124, 4660.2, 110 }, { -6730.6, 124, 4636.8, 10 } } },
			hearthholm_sheep_11 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6730, 124, 4643.2, 315 }, { -6736.8, 124, 4646, 267 }, { -6719.1, 124, 4641.6, 337 } } },
			hearthholm_sheep_12 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 20 }, places = { { -6721, 124, 4634.9, 90 }, { -6711.5, 124, 4640.5, 181 }, { -6734.9, 124, 4641.2, 195 } } },
			hearthholm_hen_1 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6999.2, 123.9, 4883.3, 203 }, { -6999.8, 123.9, 4879.5, 306 }, { -7001.7, 124, 4885.9, 78 } } },
			hearthholm_hen_2 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6973.8, 123.8, 4907.2, 278 }, { -6967.1, 123.9, 4907.2, 7 }, { -6976.8, 123.8, 4909.4, 81 } } },
			hearthholm_hen_3 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6978.7, 123.8, 4903.6, 221 }, { -6980.2, 123.8, 4911.2, 300 }, { -6976.5, 123.8, 4907, 147 } } },
			hearthholm_hen_4 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6976.2, 123.9, 4896, 14 }, { -6974, 123.9, 4891.5, 319 }, { -6978.3, 123.9, 4892, 262 } } },
			hearthholm_hen_5 = { speed = 1.6, wait = { 20, 70 }, hours = { 6, 19 }, places = { { -6967.9, 123.9, 4891.9, 266 }, { -6965.7, 123.9, 4889.4, 36 }, { -6963.2, 123.9, 4894, 16 } } },
		},
		smoke = {
			{ x = -6757.2, y = 145.1, z = 4827.8, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6768.2, y = 141.5, z = 4805.4, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6780.7, y = 142.3, z = 4785.6, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6793.6, y = 143.7, z = 4766.6, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6810, y = 144.6, z = 4749.4, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6859.1, y = 144.7, z = 4710.1, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6899.4, y = 145.6, z = 4713.7, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6920.6, y = 140.1, z = 4715.3, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6941.4, y = 145.7, z = 4710.5, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6934.7, y = 143.8, z = 4689.3, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6941.4, y = 146.2, z = 4635.8, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6952.6, y = 144.5, z = 4661.5, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6860.9, y = 144.9, z = 4590.5, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -7008.9, y = 143.2, z = 4816.2, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -7017.2, y = 145.2, z = 4868.2, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6995.7, y = 143.7, z = 4912.9, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6978.8, y = 146, z = 4933.1, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6961.2, y = 142.8, z = 4947, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6944.2, y = 141.7, z = 4960.5, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6922.6, y = 149.5, z = 4974, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
			{ x = -6821.6, y = 142.5, z = 5010.3, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6798.3, y = 137.3, z = 5022.1, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6887.3, y = 144.9, z = 5042.8, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6878.1, y = 142.5, z = 5062.9, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6868.7, y = 141.4, z = 5087, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6888.9, y = 139.4, z = 5093.7, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6911.1, y = 140.3, z = 5112.9, size = 1, freed = true, hours = { 5, 9, 16, 22 } },
			{ x = -6972.7, y = 157.8, z = 4735.7, size = 1.5, freed = false, hours = { 8, 24 } },
		},
		fire = { x = -6890, y = 128.9, z = 4850, color = "ff9440", range = 60, brightness = { 1.6, 2.4 }, flicker = { 0.08, 0.25 } },
	},
	sirens_end = {
		spots = {
			{ id = "table_1", x = 4674, y = 8, z = -3330.2, yaw = 180, seat = 2 },
			{ id = "table_2", x = 4674, y = 8, z = -3323.8, yaw = 0, seat = 2 },
			{ id = "table_3", x = 4674, y = 8, z = -3306.2, yaw = 180, seat = 2 },
			{ id = "nets_1", x = 4653.6, y = 8, z = -3608.2, yaw = 11, seat = 2 },
			{ id = "nets_2", x = 4649.6, y = 8, z = -3607.4, yaw = 11, seat = 2 },
			{ id = "bollard_1", x = 4675.2, y = 8, z = -3552, yaw = 261, seat = 3.2 },
			{ id = "bollard_2", x = 4679.2, y = 8, z = -3528, yaw = 279, seat = 3.2 },
			{ id = "crane", x = 4664.3, y = 8, z = -3548.3, yaw = 0 },
			{ id = "mooring", x = 4803, y = 8, z = -3284.4, yaw = 349 },
			{ id = "pier_boat", x = 4771, y = 8, z = -3505.4, yaw = 6 },
			{ id = "pier_end", x = 5021.5, y = 8, z = -3500, yaw = 270 },
			{ id = "pier_seat", x = 4902, y = 8, z = -3493.6, yaw = 180, seat = 2 },
			{ id = "play_1", x = 4661, y = 8, z = -3436, yaw = 270 },
			{ id = "play_2", x = 4663.6, y = 8, z = -3436, yaw = 90 },
			{ id = "fish_keeper", x = 4638.4, y = 8, z = -3530, yaw = 270 },
			{ id = "fish_front", x = 4646, y = 8, z = -3530, yaw = 90 },
			{ id = "slip_1", x = 4640, y = 8.4, z = -3154.6, yaw = 0 },
			{ id = "slip_2", x = 4654, y = 8.4, z = -3165.6, yaw = 180 },
			{ id = "door_1", x = 4629.7, y = 8, z = -3590.6, yaw = 90 },
			{ id = "door_2", x = 4650.6, y = 8, z = -3378.4, yaw = 90 },
			{ id = "door_3", x = 4661, y = 8, z = -3300.1, yaw = 90 },
			{ id = "store_door", x = 4633.9, y = 8, z = -3572, yaw = 90 },
			{ id = "slip_door", x = 4651.4, y = 8, z = -3243.4, yaw = 90 },
			{ id = "fish_load", x = 4722, y = 8, z = -3503, yaw = 270 },
			{ id = "fish_unload", x = 4661.5, y = 8, z = -3522, yaw = 90 },
			{ id = "barrel_stack_1", x = 4641.5, y = 8, z = -3465, yaw = 0 },
			{ id = "barrel_stack_2", x = 4647.5, y = 8, z = -3465, yaw = 0 },
			{ id = "stair_door", x = 4633.2, y = 8, z = -3450, yaw = 270 },
		},
		lanes = {
			{ { 4661, 8, -3436 }, { 4662, 8, -3437 }, { 4667, 8, -3442 }, { 4667, 8, -3451 }, { 4667, 8, -3491 }, { 4667, 8, -3497 }, { 4664, 8, -3500 } },
			{ { 4651, 8, -3243 }, { 4657, 8, -3244 }, { 4658, 8, -3245 }, { 4665, 8, -3280 }, { 4665, 8, -3281 }, { 4661, 8, -3285 }, { 4662, 8, -3298 }, { 4669, 8, -3306 }, { 4670, 8, -3312 }, { 4678, 8, -3320 }, { 4682, 8, -3325 }, { 4686, 8, -3330 }, { 4686, 8, -3370 }, { 4686, 8, -3380 }, { 4685, 8, -3407 }, { 4679, 8, -3414 }, { 4678, 8, -3431 }, { 4667, 8, -3442 } },
			{ { 5022, 8, -3500 }, { 4982, 8, -3500 }, { 4942, 8, -3499 }, { 4902, 8, -3500 }, { 4862, 8, -3500 }, { 4822, 8, -3499 }, { 4782, 8, -3499 }, { 4774, 8, -3501 }, { 4772, 8, -3501 }, { 4768, 8, -3498 }, { 4728, 8, -3498 }, { 4711, 8, -3498 }, { 4671, 8, -3498 }, { 4667, 8, -3497 } },
			{ { 4654, 8, -3608 }, { 4652, 8, -3605 }, { 4649, 8, -3601 }, { 4648, 8, -3591 }, { 4647, 8, -3590 }, { 4640, 8, -3583 }, { 4637, 8, -3580 }, { 4637, 8, -3572 }, { 4639, 8, -3549 }, { 4643, 8, -3545 }, { 4653, 8, -3538 }, { 4654, 8, -3532 }, { 4655, 8, -3528 }, { 4659, 8, -3505 }, { 4664, 8, -3500 } },
			{ { 4803, 8, -3284 }, { 4799, 8, -3282 }, { 4759, 8, -3282 }, { 4719, 8, -3282 }, { 4679, 8, -3281 }, { 4665, 8, -3281 } },
			{ { 4633, 8, -3450 }, { 4642, 8, -3450 }, { 4667, 8, -3451 } },
			{ { 4674, 8, -3330 }, { 4678, 8, -3329 }, { 4682, 8, -3325 } },
			{ { 4674, 8, -3324 }, { 4678, 8, -3320 } },
			{ { 4674, 8, -3306 }, { 4669, 8, -3306 } },
			{ { 4650, 8, -3607 }, { 4652, 8, -3605 } },
			{ { 4675, 8, -3552 }, { 4669, 8, -3558 }, { 4668, 8, -3564 }, { 4663, 8, -3570 }, { 4662, 8, -3576 }, { 4653, 8, -3585 }, { 4647, 8, -3590 } },
			{ { 4679, 8, -3528 }, { 4671, 8, -3528 }, { 4655, 8, -3528 } },
			{ { 4664, 8, -3548 }, { 4653, 8, -3538 } },
			{ { 4771, 8, -3505 }, { 4772, 8, -3501 } },
			{ { 4902, 8, -3494 }, { 4902, 8, -3500 } },
			{ { 4664, 8, -3436 }, { 4662, 8, -3437 } },
			{ { 4638, 8, -3530 }, { 4637, 8, -3539 }, { 4643, 8, -3545 } },
			{ { 4646, 8, -3530 }, { 4654, 8, -3532 } },
			{ { 4640, 8.4, -3155 }, { 4644, 8.4, -3152 }, { 4661, 7.6, -3151 }, { 4665, 6.9, -3152 }, { 4670, 6, -3157 }, { 4670, 6, -3164 }, { 4663, 7.2, -3168 }, { 4659, 7.9, -3170 }, { 4658, 8.1, -3171 }, { 4656, 8.4, -3175 }, { 4657, 8, -3198 }, { 4668, 8, -3210 }, { 4667, 8, -3222 }, { 4664, 8, -3226 }, { 4663, 8, -3240 }, { 4658, 8, -3245 } },
			{ { 4654, 8.4, -3166 }, { 4658, 8.1, -3171 } },
			{ { 4630, 8, -3591 }, { 4634, 8, -3589 }, { 4640, 8, -3583 } },
			{ { 4651, 8, -3378 }, { 4661, 8, -3380 }, { 4686, 8, -3380 } },
			{ { 4661, 8, -3300 }, { 4662, 8, -3298 } },
			{ { 4634, 8, -3572 }, { 4637, 8, -3572 } },
			{ { 4722, 8, -3503 }, { 4711, 8, -3503 }, { 4711, 8, -3498 } },
			{ { 4661.5, 8, -3522 }, { 4673, 8, -3522 }, { 4671, 8, -3528 } },
			{ { 4642, 8, -3465 }, { 4642, 8, -3450 } },
			{ { 4648, 8, -3465 }, { 4642, 8, -3465 } },
		},
		graze = {
		},
		smoke = {
		},
	},
	vessina = {
		spots = {
			{ id = "bench_1", x = -5608.8, y = 93.1, z = 1219.6, yaw = 184, seat = 2 },
			{ id = "bench_2", x = -5620.4, y = 93.2, z = 1229.5, yaw = 237, seat = 2 },
			{ id = "casks", x = -5609.6, y = 93.2, z = 1243.4, yaw = 125 },
			{ id = "door_1", x = -5623.1, y = 93.3, z = 1222.4, yaw = 35 },
			{ id = "door_2", x = -5611.6, y = 93.3, z = 1214.3, yaw = 35 },
			{ id = "press_in", x = -5601.4, y = 93.2, z = 1235.9, yaw = 57 },
			{ id = "vat", x = -5605.8, y = 93.2, z = 1233, yaw = 204 },
			{ id = "vine_1", x = -5585, y = 93, z = 1215.9, yaw = 305 },
			{ id = "vine_2", x = -5594.1, y = 93, z = 1202.8, yaw = 305 },
			{ id = "vine_3", x = -5579.8, y = 93, z = 1223.3, yaw = 305 },
			{ id = "yard", x = -5601.6, y = 93.2, z = 1243.4, yaw = 215 },
			{ id = "yard_gate", x = -5590.7, y = 93.2, z = 1259, yaw = 215 },
			{ id = "house_mark", x = -5596.7, y = 93.2, z = 1262.3, yaw = 226 },
			{ id = "gate_steps", x = -5582, y = 94, z = 1286, yaw = 300 },
		},
		lanes = {
			{ { -5591, 93.2, 1259 }, { -5592, 93.2, 1257 }, { -5601, 93.2, 1245 }, { -5601, 93.2, 1244 } },
			{ { -5582, 94, 1286 }, { -5584, 93, 1268 }, { -5589, 93.1, 1262 }, { -5589, 93.1, 1261 }, { -5591, 93.2, 1259 } },
			{ { -5609, 93.1, 1220 }, { -5605, 93.1, 1216 }, { -5604, 93.1, 1216 }, { -5603, 93.1, 1215 }, { -5595, 93.1, 1214 }, { -5589, 93.1, 1215 }, { -5587, 93, 1217 }, { -5582, 93.1, 1225 }, { -5572, 93.1, 1243 }, { -5573, 93.1, 1249 }, { -5589, 93.1, 1261 } },
			{ { -5620, 93.2, 1230 }, { -5612, 93.2, 1240 }, { -5611, 93.1, 1241 }, { -5610, 93.1, 1241 }, { -5607, 93.2, 1242 }, { -5602, 93.2, 1244 }, { -5601, 93.2, 1244 } },
			{ { -5610, 93.2, 1243 }, { -5610, 93.1, 1241 } },
			{ { -5623, 93.2, 1222 }, { -5613, 93.1, 1220 }, { -5610, 93.1, 1216 }, { -5609, 93.3, 1215 }, { -5603, 93.1, 1215 } },
			{ { -5612, 93.3, 1214 }, { -5610, 93.1, 1216 } },
			{ { -5601, 93.2, 1236 }, { -5601, 93.2, 1244 } },
			{ { -5606, 93.2, 1233 }, { -5602, 93.2, 1236 }, { -5601, 93.2, 1236 } },
			{ { -5585, 93, 1216 }, { -5587, 93, 1217 } },
			{ { -5594, 93, 1203 }, { -5595, 93.1, 1214 } },
			{ { -5580, 93, 1223 }, { -5582, 93.1, 1225 } },
			{ { -5602, 93.2, 1243 }, { -5602, 93.2, 1244 } },
			{ { -5597, 93.2, 1262 }, { -5592, 93.2, 1257 } },
		},
		graze = {
		},
		smoke = {
			{ x = -5629.3, y = 111, z = 1215.2, size = 1, freed = false, hours = { 5, 9, 16, 22 } },
		},
	},
	vessina_city = {
		spots = {
			{ id = "door_3", x = -11980.3, y = 41.5, z = 23241.8, yaw = 219 },
			{ id = "fountain_1", x = -12029.3, y = 41, z = 23282.8, yaw = 13, seat = 2 },
			{ id = "fountain_2", x = -12031.9, y = 41, z = 23284.9, yaw = 64, seat = 2 },
			{ id = "fountain_draw", x = -12024.7, y = 41, z = 23281.7, yaw = 143 },
			{ id = "gate_door", x = -11937.2, y = 39.9, z = 23153.1, yaw = 300 },
			{ id = "street_keeper", x = -11969.2, y = 41.5, z = 23233.3, yaw = 39 },
			{ id = "street_stall", x = -11974.4, y = 41.5, z = 23228.1, yaw = 219 },
			{ id = "palace_door", x = -12028.9, y = 41.5, z = 23246.6, yaw = 39 },
			{ id = "river_rail_1", x = -12074.1, y = 41.5, z = 23301, yaw = 90 },
			{ id = "river_rail_2", x = -12074.6, y = 42.1, z = 23304.6, yaw = 90 },
		},
		lanes = {
			{ { -11974, 41.5, 23228 }, { -11977, 42.1, 23228 }, { -11984, 42.1, 23228 } },
			{ { -12025, 41, 23282 }, { -12029, 41, 23282 }, { -12031, 41, 23282 }, { -12032, 41, 23283 }, { -12037, 41, 23283 }, { -12039, 41, 23281 }, { -12039, 42.1, 23278 }, { -12039, 42.1, 23276 }, { -12019, 42.1, 23257 }, { -12013, 42.1, 23253 }, { -12008, 42.1, 23252 }, { -11989, 42.1, 23233 }, { -11984, 42.1, 23228 } },
			{ { -12074, 41.5, 23301 }, { -12067, 42.1, 23294 }, { -12063, 42.1, 23289 }, { -12050, 42.1, 23278 }, { -12039, 42.1, 23278 } },
			{ { -11980, 41.5, 23242 }, { -11989, 42.1, 23233 } },
			{ { -12029, 41, 23283 }, { -12029, 41, 23282 } },
			{ { -12032, 41, 23285 }, { -12032, 41, 23283 } },
			{ { -11937, 39.9, 23153 }, { -11938, 40.5, 23169 }, { -11938, 42.1, 23178 }, { -11939, 42.1, 23185 }, { -11951, 42.1, 23199 }, { -11977, 42.1, 23227 }, { -11977, 42.1, 23228 } },
			{ { -11969, 41.5, 23233 }, { -11974, 41.5, 23236 }, { -11975, 41.5, 23235 }, { -11976, 41.5, 23234 }, { -11977, 41.5, 23233 }, { -11977, 41.5, 23232 }, { -11977, 41.5, 23231 }, { -11977, 41.5, 23230 }, { -11977, 42.1, 23229 }, { -11977, 42.1, 23228 } },
			{ { -12029, 41.5, 23247 }, { -12019, 42.1, 23257 } },
			{ { -12075, 41.5, 23305 }, { -12074, 41.5, 23301 } },
		},
		graze = {
		},
		smoke = {
		},
	},
}
]=] },
	{ where = "shared", name = "LifePath", known = { 340885809, 394998323, 1442703380 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: where a townsperson, wagon or animal is at a moment of the world clock. Server and clients run the same sums
--   on the same data, so nobody's position has to be sent: a day plan (LifeData) walked over a town's lanes (LifeMaps).
-- Dependencies: none (pure; positions are {x, y, z}), so it runs in the offline tests.
-- Public API: LifePath.graph(map) -> Graph; LifePath.compile(graph, people, clock, graze?) -> { [id]: Mover } (clock = { cycle = seconds
--   per day, posFromClock = game hour -> seconds since 06:00 }; graze = the animals of LifeMaps that wander); LifePath.at(mover, cycle, pos) -> Where;
--   LifePath.held(t, holdFrom, holdTo) -> the time to ask `at` for after somebody was stopped for a talk;
--   LifePath.now(mover, t, clockAt, rain) -> Where: `at` for server time t, or the run for cover while it rains;
--   LifePath.problems(movers) -> { string }.

local M = {}

export type Point = { number }
export type Spot = { id: string, x: number, y: number, z: number, yaw: number?, seat: number? }
export type Map = { spots: { Spot }, lanes: { { Point } } }
export type Path = { points: { Point }, at: { number }, length: number }
export type Graph = { spots: { [string]: Spot }, nodes: { Point }, links: { { [number]: number } }, spotNode: { [string]: number }, paths: { [string]: Path | false } }
export type Stop = { t: number, hour: number, spots: { string }, act: string, key: string, carry: string? }
export type Leg = { from: { number }, to: { number }, length: number, start: number, walk: number } -- walk first, then wait at `to`
export type Graze = { legs: { Leg }, loop: number, from: number, to: number, speed: number }
export type Mover = { id: string, graph: Graph, speed: number, days: { { Stop } }, cycle: number, leader: Mover?, behind: number, pair: number, second: boolean, partner: string?, cover: string?, side: number, graze: Graze?, gait: boolean }
export type Where = { x: number, y: number, z: number, dx: number, dz: number, moving: boolean, inside: boolean, from: string, act: string, spot: string, seat: number, speed: number, carry: string?, partner: string?, since: number? } -- since = seconds they have been there

local JOIN = 0.75 -- studs: lane points this close are one crossing
local EASE = 10 -- studs: over this stretch somebody leaves the spot for their side of the lane
local JITTER = 45 -- seconds: how much later than the plan somebody may set off, different every day
local TURN = 1.6 -- studs before and after a bend over which the walk turns
local RUN = 13 -- studs per second to get out of the rain
local PLAY = { speed = 8, x = 9, z = 4.5, ease = 4 } -- children at "play": an eight around the spot, studs; seconds to run into it
local GRAZE_ROUNDS = 4 -- times round its places before an animal's pauses repeat
local CATCH_UP = 1.5 -- after a talk they walk this much faster until they are back on the clock

local function dist(a: Point, b: Point): number
	local x, y, z = a[1] - b[1], a[2] - b[2], a[3] - b[3]
	return math.sqrt(x * x + y * y + z * z)
end

local function hash(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483647
	end
	-- neighbouring days must not give neighbouring numbers
	return (h * 48271) % 2147483647
end

---------------------------------------------------------------------------------------------------------------------
-- Lanes: a graph with a node at every bend, crossing and spot
---------------------------------------------------------------------------------------------------------------------
local function nearestOnLink(p: Point, a: Point, b: Point): (Point, number)
	local vx, vy, vz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
	local len2 = vx * vx + vy * vy + vz * vz
	local t = len2 > 0 and math.clamp(((p[1] - a[1]) * vx + (p[2] - a[2]) * vy + (p[3] - a[3]) * vz) / len2, 0, 1) or 0
	local q = { a[1] + vx * t, a[2] + vy * t, a[3] + vz * t }
	return q, dist(p, q)
end

function M.graph(map: Map): Graph
	local g: Graph = { spots = {}, nodes = {}, links = {}, spotNode = {}, paths = {} }
	local function link(a: number, b: number)
		if a ~= b then
			local d = dist(g.nodes[a], g.nodes[b])
			g.links[a][b], g.links[b][a] = d, d
		end
	end
	local function add(p: Point): number
		table.insert(g.nodes, p)
		table.insert(g.links, {})
		return #g.nodes
	end
	-- the node at p: an existing one, a new one that splits the link p lies on, or a loose one
	local function nodeAt(p: Point, reach: number): (number, number)
		local best, bestD, a0, b0 = nil :: Point?, math.huge, 0, 0
		for i, n in ipairs(g.nodes) do
			local d = dist(p, n)
			if d <= JOIN then
				return i, d
			end
		end
		for a, to in ipairs(g.links) do
			for b in pairs(to) do
				if a < b then
					local q, d = nearestOnLink(p, g.nodes[a], g.nodes[b])
					if d < bestD then
						best, bestD, a0, b0 = q, d, a, b
					end
				end
			end
		end
		if best and bestD <= reach then
			for _, i in ipairs({ a0, b0 }) do
				if dist(best, g.nodes[i]) <= JOIN then
					return i, bestD
				end
			end
			local n = add(best)
			g.links[a0][b0], g.links[b0][a0] = nil :: any, nil :: any
			link(a0, n)
			link(n, b0)
			return n, bestD
		end
		return 0, math.huge
	end
	for _, lane in ipairs(map.lanes) do
		local prev = 0
		for _, p in ipairs(lane) do
			local n = nodeAt(p, JOIN)
			if n == 0 then
				n = add({ p[1], p[2], p[3] })
			end
			if prev > 0 then
				link(prev, n)
			end
			prev = n
		end
	end
	-- lanes that end against the middle of a later lane
	for i = 1, #g.nodes do
		for a = 1, #g.links do
			for b in pairs(table.clone(g.links[a])) do
				if a < b and i ~= a and i ~= b then
					local _, d = nearestOnLink(g.nodes[i], g.nodes[a], g.nodes[b])
					if d <= JOIN then
						g.links[a][b], g.links[b][a] = nil :: any, nil :: any
						link(a, i)
						link(i, b)
					end
				end
			end
		end
	end
	for _, s in ipairs(map.spots) do
		g.spots[s.id] = s
		local p = { s.x, s.y, s.z }
		local n = nodeAt(p, math.huge)
		if n == 0 or dist(p, g.nodes[n]) > JOIN then
			local own = add(p)
			if n > 0 then
				link(own, n)
			end
			n = own
		end
		g.spotNode[s.id] = n
	end
	return g
end

-- The shortest way over the lanes, nil when the spots are not joined.
function M.path(g: Graph, from: string, to: string): Path?
	local key = from .. ">" .. to
	local known = g.paths[key]
	if known ~= nil then
		return known or nil
	end
	local a, b = g.spotNode[from], g.spotNode[to]
	local best: { [number]: number }, back: { [number]: number }, open: { [number]: boolean } = { [a] = 0 }, {}, { [a] = true }
	while true do
		local n, d = nil :: number?, math.huge
		for i in pairs(open) do
			if best[i] < d then
				n, d = i, best[i]
			end
		end
		if not n or n == b then
			break
		end
		open[n] = nil
		for m, len in pairs(g.links[n]) do
			if d + len < (best[m] or math.huge) then
				best[m], back[m], open[m] = d + len, n, true
			end
		end
	end
	if not best[b] then
		g.paths[key] = false
		return nil
	end
	local points: { Point } = {}
	local n: number? = b
	while n do
		table.insert(points, 1, g.nodes[n])
		n = back[n]
	end
	-- a spot within JOIN of a lane point shares its node: start and end on the spots themselves
	local s, e = g.spots[from], g.spots[to]
	points[1] = { s.x, s.y, s.z }
	if #points == 1 then
		points[2] = points[1]
	end
	points[#points] = { e.x, e.y, e.z }
	local at, sum = { 0 }, 0
	for i = 2, #points do
		sum += dist(points[i - 1], points[i])
		at[i] = sum
	end
	local path: Path = { points = points, at = at, length = sum }
	g.paths[key] = path
	return path
end

local function along(p: Path, d: number): (number, number, number)
	d = math.clamp(d, 0, p.length)
	for i = 2, #p.points do
		if d <= p.at[i] or i == #p.points then
			local a, b = p.points[i - 1], p.points[i]
			local len = p.at[i] - p.at[i - 1]
			local t = len > 0 and (d - p.at[i - 1]) / len or 1
			return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
		end
	end
	return p.points[1][1], p.points[1][2], p.points[1][3]
end

---------------------------------------------------------------------------------------------------------------------
-- Day plans
---------------------------------------------------------------------------------------------------------------------
-- An animal wanders between its places in a fixed round that fits a whole number of times into its hours, so it ends every
-- day where the next one starts.
local function wander(id: string, a: any, posFromClock: (number) -> number): Graze
	local legs: { Leg }, waits: { number }, walks, waited = {}, {}, 0, 0
	local n = #a.places * GRAZE_ROUNDS
	for i = 1, n do
		local from, to = a.places[(i - 1) % #a.places + 1], a.places[i % #a.places + 1]
		local length = dist(from, to)
		waits[i] = a.wait[1] + (a.wait[2] - a.wait[1]) * (hash(id .. i) % 1000 / 1000)
		legs[i] = { from = from, to = to, length = length, start = 0, walk = length / a.speed }
		walks += legs[i].walk
		waited += waits[i]
	end
	local first, last = posFromClock(a.hours[1]), posFromClock(a.hours[2])
	local loop = (last - first) / math.max(1, math.floor((last - first) / (walks + waited)))
	local stretch = math.max(0, (loop - walks) / waited)
	local at = 0
	for i, leg in ipairs(legs) do
		leg.start = at
		at += leg.walk + waits[i] * stretch
	end
	return { legs = legs, loop = loop, from = first, to = last, speed = a.speed }
end

local function grazing(gr: Graze, pos: number): Where
	local u = if pos > gr.from and pos < gr.to then (pos - gr.from) % gr.loop else 0
	local leg = gr.legs[1]
	for _, l in ipairs(gr.legs) do
		if u >= l.start then
			leg = l
		end
	end
	local k = leg.walk > 0 and math.clamp((u - leg.start) / leg.walk, 0, 1) or 1
	local a, b = leg.from, leg.to
	local moving = k > 0 and k < 1
	local yaw = math.rad((if k <= 0 then a else b)[4] or 0)
	local dx, dz = -math.sin(yaw), -math.cos(yaw)
	if moving then
		dx, dz = (b[1] - a[1]) / leg.length, (b[3] - a[3]) / leg.length
	end
	return { x = a[1] + (b[1] - a[1]) * k, y = a[2] + (b[2] - a[2]) * k, z = a[3] + (b[3] - a[3]) * k, dx = dx, dz = dz, moving = moving,
		inside = false, from = "", act = "graze", spot = "", seat = 0, speed = moving and gr.speed or 0 }
end

-- people: { [id] = { speed, day = { { hour, spot or { spots }, act } } or days = { day, day }, with = id, behind = studs } }; the fourth
-- thing in a row = what they carry on the way there. Two with one load between them: the first has the day and pair = studs between
-- them, the second { with = first, pair = the same }. They turn round on the spot, so whoever came last goes first on the way back.
-- They come out of a door and go in one after the other, so a load for two is never carried straight out of or into one.
function M.compile(g: Graph, people: { [string]: any }, clock: { cycle: number, posFromClock: (number) -> number }, graze: { [string]: any }?): { [string]: Mover }
	local out: { [string]: Mover } = {}
	for id, p in pairs(people) do
		if not p.with then
			local days: { { Stop } } = {}
			for d, plan in ipairs(p.days or { p.day }) do
				local stops: { Stop } = {}
				for i, e in ipairs(plan) do
					local spots = type(e[2]) == "table" and e[2] or { e[2] }
					table.insert(stops, { t = clock.posFromClock(e[1]), hour = e[1], spots = spots, act = e[3], key = id .. d .. "/" .. i, carry = e[4] })
				end
				table.sort(stops, function(a: Stop, b: Stop)
					return a.t < b.t
				end)
				table.insert(days, stops)
			end
			out[id] = { id = id, graph = g, speed = p.speed, days = days, cycle = clock.cycle, leader = nil, behind = p.behind or 0, pair = p.pair or 0, second = false, partner = nil, cover = p.cover, side = p.side or 0, graze = nil, gait = false }
		end
	end
	for id, p in pairs(people) do
		local lead = p.with and out[p.with]
		if lead and p.pair then
			out[id] = { id = id, graph = g, speed = lead.speed, days = lead.days, cycle = clock.cycle, leader = nil, behind = 0, pair = p.pair, second = true, partner = p.with, cover = nil, side = lead.side, graze = nil, gait = false }
			lead.partner = id
		elseif lead then
			out[id] = { id = id, graph = g, speed = lead.speed, days = lead.days, cycle = clock.cycle, leader = lead, behind = p.behind or 6, pair = 0, second = false, partner = nil, cover = nil, side = p.side or lead.side, graze = nil, gait = p.gait == true }
		end
	end
	for id, a in pairs(graze or {}) do
		out[id] = { id = id, graph = g, speed = a.speed, days = {}, cycle = clock.cycle, leader = nil, behind = 0, pair = 0, second = false, partner = nil, cover = nil, side = 0,
			graze = wander(id, a, clock.posFromClock), gait = true }
	end
	return out
end

-- Stop number i of a day, counting on into the days before (0 = the last stop of the day before).
local function stopAt(m: Mover, cycle: number, i: number): (Stop, number)
	local day = m.days[cycle % #m.days + 1]
	while i < 1 do
		cycle -= 1
		day = m.days[cycle % #m.days + 1]
		i += #day
	end
	return day[i], cycle
end

local function spotOf(s: Stop, cycle: number): string
	return #s.spots == 1 and s.spots[1] or s.spots[hash(s.key .. ":" .. cycle) % #s.spots + 1]
end

local function late(s: Stop, cycle: number): number
	return hash(s.key .. "-" .. cycle) % 1000 / 1000 * JITTER
end

local function still(m: Mover, spot: string, act: string): Where
	local s = m.graph.spots[spot]
	local yaw = math.rad(s.yaw or 0)
	return { x = s.x, y = s.y, z = s.z, dx = -math.sin(yaw), dz = -math.cos(yaw), moving = false, inside = act == "home", from = spot,
		act = act, spot = spot, seat = s.seat or 0, speed = 0 }
end

-- Children never stand still: they run an eight around the spot, out of it when they come and back to it before they go.
-- since, left = seconds since they arrived and until they set off again; behind = seconds one chases the other.
local function playing(w: Where, since: number, left: number, phase: number): Where
	local function spotAt(s: number): (number, number)
		local a = (s + phase) * PLAY.speed / PLAY.x
		local wide = math.clamp(math.min(s, since + left - s) / PLAY.ease, 0, 1)
		wide = wide * wide * (3 - 2 * wide)
		return math.sin(a) * PLAY.x * wide, math.sin(2 * a) * PLAY.z * wide
	end
	local x, z = spotAt(since)
	local nx, nz = spotAt(since + 0.1)
	local dx, dz = nx - x, nz - z
	local len = math.sqrt(dx * dx + dz * dz)
	w.x, w.z = w.x + x, w.z + z
	if len > 0.02 then
		w.dx, w.dz, w.moving, w.speed = dx / len, dz / len, true, len / 0.1
	end
	return w
end

-- Of two who carry together: does this one go first on the way to stop number i?
local function leads(m: Mover, cycle: number, i: number): boolean
	local n = (i - 1) % #m.days[cycle % #m.days + 1] + 1
	return (n % 2 == 1) ~= m.second
end

function M.at(m: Mover, cycle: number, pos: number): Where
	if m.graze then
		return grazing(m.graze, pos)
	end
	local day = m.days[cycle % #m.days + 1]
	local i = 0
	for n, s in ipairs(day) do
		if pos >= s.t + late(s, cycle) then
			i = n
		end
	end
	local s, c = stopAt(m, cycle, i)
	local gone = (cycle - c) * m.cycle + pos - s.t - late(s, c)
	local b, bc = stopAt(m, cycle, i - 1)
	local to, from = spotOf(s, c), spotOf(b, bc)
	local path = M.path(m.graph, from, to)
	if not path then
		local w = still(m, to, s.act)
		w.since = gone
		return w
	end
	local walked = gone * m.speed
	if m.pair == 0 and not m.leader and (walked >= path.length or path.length < 0.1) then
		local w = still(m, to, s.act)
		w.since = gone - path.length / m.speed
		if s.act == "play" then
			local n, nc = day[i + 1], cycle
			local ahead = 0
			if not n then
				nc, ahead = cycle + 1, m.cycle
				n = m.days[nc % #m.days + 1][1]
			end
			w = playing(w, gone - path.length / m.speed, ahead + n.t + late(n, nc) - pos, m.behind)
		end
		return w
	end
	local moving, inside = walked < path.length, false
	local d, carry = math.min(walked, path.length) - m.behind, s.carry
	if m.pair > 0 then
		-- out of a door and into one they go one by one, elsewhere they stand as far apart as they walk
		local first = leads(m, c, i)
		local ahead = walked + (b.act == "home" and 0 or m.pair)
		local stop = (first or s.act == "home") and path.length or path.length - m.pair
		d = first and ahead or ahead - m.pair
		inside = d < 0 or d >= stop and s.act == "home"
		moving = d < stop and not inside
		d = math.clamp(d, 0, stop)
		carry = carry and not first and carry .. "_rear" or carry
	end
	if d < 0 then -- a wagon behind its horse is still on the last stretch of the way before
		local a, ac = stopAt(m, cycle, i - 2)
		local before = M.path(m.graph, spotOf(a, ac), from)
		if before then
			path, d = before, before.length + d
		end
		d = math.max(d, 0)
	end
	local x, y, z = along(path, d)
	local turn = TURN + m.side * 1.5 -- further out they take a bend wider
	local ax, _, az = along(path, d - turn)
	local bx, _, bz = along(path, d + turn)
	local dx, dz = bx - ax, bz - az
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 1e-3 then
		dx, dz, len = 0, -1, 1
	end
	local side = m.side * math.clamp(math.min(d, path.length - d) / EASE, 0, 1)
	-- to their right, so two who meet pass each other; in the middle of a sharp bend (a short dx, dz) nearer the lane
	x, z = x - dz / (2 * turn) * side, z + dx / (2 * turn) * side
	return { x = x, y = y, z = z, dx = dx / len, dz = dz / len, moving = moving, inside = inside or not moving and s.act == "home", from = from,
		act = moving and "walk" or s.act, spot = to, seat = 0, speed = moving and m.speed or 0,
		carry = moving and carry or nil, partner = m.partner }
end

-- The moment somebody is living in, once a talk has kept them: time stands still while held, then runs faster until they
-- have caught up. All in server seconds.
function M.held(t: number, from: number?, to: number?): number
	if not from or t < from then
		return t
	end
	if not to or to < from then
		return from
	end
	return if t <= to then from else math.min(t, from + (t - to) * CATCH_UP)
end

export type Rain = { from: number, to: number? } -- server seconds; to = nil while it still falls

local function onWay(path: Path, d: number, spot: string, from: string, speed: number, act: string): Where?
	if d >= path.length then
		return nil
	end
	local x, y, z = along(path, d)
	local ax, _, az = along(path, d - TURN)
	local bx, _, bz = along(path, d + TURN)
	local dx, dz = bx - ax, bz - az
	local len = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
	return { x = x, y = y, z = z, dx = dx / len, dz = dz / len, moving = true, inside = false, from = from, act = act, spot = spot, seat = 0, speed = speed }
end

-- The way to cover from wherever the rain met them: along the lane to the nearer end of the stretch they were on, then on.
local function wayToCover(m: Mover, w: Where, cover: string): Path?
	local out = M.path(m.graph, w.spot, cover)
	if not w.moving then
		return out
	end
	local back = M.path(m.graph, w.from, cover)
	local stretch = M.path(m.graph, w.from, w.spot)
	if not (out and back and stretch) then
		return nil
	end
	-- how far along the stretch they are
	local here: Point, done, best = { w.x, w.y, w.z }, 0, math.huge
	for i = 2, #stretch.points do
		local q, d = nearestOnLink(here, stretch.points[i - 1], stretch.points[i])
		if d < best then
			best, done = d, stretch.at[i - 1] + dist(stretch.points[i - 1], q)
		end
	end
	local onward = stretch.length - done + out.length < done + back.length
	local points: { Point } = { here }
	if onward then
		for i, p in ipairs(stretch.points) do
			if stretch.at[i] > done then
				table.insert(points, p)
			end
		end
	else
		for i = #stretch.points, 1, -1 do
			if stretch.at[i] < done then
				table.insert(points, stretch.points[i])
			end
		end
	end
	for _, p in ipairs((if onward then out else back).points) do
		table.insert(points, p)
	end
	local at, sum = { 0 }, 0
	for i = 2, #points do
		sum += dist(points[i - 1], points[i])
		at[i] = sum
	end
	return { points = points, at = at, length = sum }
end

-- clockAt(server seconds) -> cycle, seconds since 06:00
function M.now(m: Mover, t: number, clockAt: (number) -> (number, number), rain: Rain?): Where
	if not (rain and m.cover) or t < rain.from then
		return M.at(m, clockAt(t))
	end
	local cover = m.cover :: string
	if not rain.to or t < rain.to then
		local w = M.at(m, clockAt(rain.from))
		if w.inside then
			return w
		end
		local path = wayToCover(m, w, cover)
		return path and onWay(path, (t - rain.from) * RUN, cover, w.from, RUN, "run") or still(m, cover, "home")
	end
	-- it has stopped: back out, to where the plan wants them by then
	local w = M.at(m, clockAt(rain.to))
	for _ = 1, 2 do
		local path = M.path(m.graph, cover, w.spot)
		w = M.at(m, clockAt(rain.to + (path and path.length or 0) / m.speed))
	end
	local path = M.path(m.graph, cover, w.spot)
	return path and onWay(path, (t - rain.to) * m.speed, w.spot, cover, m.speed, "walk") or M.at(m, clockAt(t))
end

---------------------------------------------------------------------------------------------------------------------
-- Checks (offline tests, and a warning at start-up)
---------------------------------------------------------------------------------------------------------------------
function M.problems(movers: { [string]: Mover }): { string }
	local out: { string } = {}
	for id, m in pairs(movers) do
		for c = 0, #m.days - 1 do
			for i, s in ipairs(m.days[c + 1]) do
				local b, bc = stopAt(m, c + #m.days, i - 1)
				local nextT = m.days[c + 1][i + 1]
				local after = nextT and nextT.t or m.cycle + m.days[(c + 1) % #m.days + 1][1].t
				for _, to in ipairs(s.spots) do
					if not m.graph.spots[to] then
						table.insert(out, string.format("%s: no spot %s", id, to))
						continue
					end
					for _, from in ipairs(b.spots) do
						local p = m.graph.spots[from] and M.path(m.graph, from, to)
						if not p then
							table.insert(out, string.format("%s: no way from %s to %s", id, from, to))
						elseif p.length / m.speed + JITTER > after - s.t then
							table.insert(out, string.format("%s: %s to %s takes %.0f s, only %.0f s in the plan (day %d)", id, from, to, p.length / m.speed + JITTER, after - s.t, bc))
						end
					end
				end
			end
		end
	end
	for id, m in pairs(movers) do
		for c = 0, (m.pair > 0 and not m.second) and #m.days - 1 or -1 do
			local day = m.days[c + 1]
			if #day % 2 == 1 and day[#day].act ~= "home" then -- behind a door they may change places
				table.insert(out, string.format("%s: two who carry together need an even number of stops a day, or to end it indoors (day %d)", id, c))
			end
			for i, s in ipairs(day) do
				local b = stopAt(m, c + #m.days, i - 1)
				local a = stopAt(m, c + #m.days, i - 2)
				local way = M.path(m.graph, b.spots[1], s.spots[1])
				local before = M.path(m.graph, a.spots[1], b.spots[1])
				if not way or not before then
					continue
				end
				if s.carry and (s.act == "home" or b.act == "home") then
					table.insert(out, string.format("%s: a load for two can't go through the door between %s and %s", id, b.spots[1], s.spots[1]))
				end
				if way.length < 2 * m.pair then
					table.insert(out, string.format("%s: %s to %s is too short for two with a load", id, b.spots[1], s.spots[1]))
				end
				-- they turn round on the spot, so the new way begins as the old one ended
				local x, _, z = along(way, m.pair)
				local bx, _, bz = along(before, before.length - m.pair)
				if b.act ~= "home" and (x - bx) ^ 2 + (z - bz) ^ 2 > 1 then
					table.insert(out, string.format("%s: at %s the way on is not the way they came", id, b.spots[1]))
				end
			end
		end
		if m.cover and not m.graph.spots[m.cover] then
			table.insert(out, string.format("%s: no cover %s", id, m.cover))
		end
	end
	table.sort(out)
	return out
end

return M
]=] },
	{ where = "shared", name = "LifeProps", known = { 40572146, 510942321, 967859961, 1324046632, 1335946545 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: the things townsfolk hold while they work, eat or carry: which model, on which body part, and how it sits there.
-- Dependencies: none (pure data). The models are MeshParts in ReplicatedStorage.LifePropModels, named as `model`; one that is not
--   in the place leaves the hand empty. Their middle hangs `at` studs (x right, y up, z back) from the middle of the body part.
-- partner = its middle hangs `middle` studs from `at`, and it lies in line with the same place on the one who carries it with them.
-- sway = it hangs there: degrees it swings forward and back with every step, and sideways with every second one.
-- roll = a round thing on the ground in front of them, its axis from left to right: the radius; it turns with their steps.
-- stands = it stands on the ground under them: half its height.
-- clear = how see-through it is.
-- across = held between two hands: `part` is the lower one, this the upper, and it stands `middle[2]` studs further along the line through both.
-- Public API: LifeProps[name] = { model? | box = { size = { x, y, z }, color, glow }, part, at, turn (degrees x, y, z), partner?, middle?, sway?, roll?, stands? }.

export type Prop = { model: string?, box: { size: { number }, color: string, glow: boolean }?, part: string, at: { number }, turn: { number }, partner: boolean?, middle: { number }?, sway: { number }?, roll: number?, stands: number?, clear: number?, across: string? }

local props: { [string]: Prop } = {
	rake = { model = "PropRake", part = "LeftHand", at = { 0, -0.1, 0.06 }, turn = { 148, 0, 0 } }, -- modelled standing on its handle: head down
	broom = { model = "PropBroom", part = "RightHand", at = { 0, -0.45, 0.58 }, turn = { -57, 0, 0 } },
	book = { model = "PropReading", part = "UpperTorso", at = { 0, -0.1, -1.4 }, turn = { 24, 0, 0 } },
	hammer = { model = "PropHammer", part = "RightHand", at = { 0, -0.6, -0.29 }, turn = { 30, 0, 0 } },
	mallet = { model = "PropMallet", part = "RightHand", at = { 0, 0.1, -0.36 }, turn = { 90, 0, 0 } }, -- through the fist: the head stands up when the forearm lies level
	-- the bar on the anvil (its top 2.5 studs up, its middle 2 studs from the smith's spot): it lies in front of the smith, so it hangs on his middle and not on the arm that strikes it
	iron = { box = { size = { 0.9, 0.14, 0.2 }, color = "ff8a2e", glow = true }, part = "HumanoidRootPart", at = { 0.25, 0.16, -1.85 }, turn = { 0, 12, 0 } },
	bowl = { model = "PropBowl", part = "RightHand", at = { 0, -0.3, -0.25 }, turn = { -100, 0, 0 } },
	trowel = { model = "PropTrowel", part = "RightHand", at = { 0, -0.25, -0.05 }, turn = { 50, 0, 0 } },
	coin = { model = "PropCoin", part = "RightHand", at = { 0, -0.24, 0 }, turn = { 0, 0, 0 } },
	pail = { model = "PropPail", part = "LeftHand", at = { 0, -0.72, 0 }, turn = { 0, 0, 0 } },
	-- two hands hold these: on the chest, so they stay level while the arms move
	basket = { model = "PropShopping", part = "UpperTorso", at = { 0, -0.15, -1.45 }, turn = { 0, 0, 0 } },
	grapes = { model = "PropGrapes", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 0, 0 } },
	catch = { model = "PropCatch", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 0, 0 } },
	pole = { model = "PropPole", part = "UpperTorso", at = { 0.98, 0.9, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, 0, 2.33 } }, -- on the right shoulder
	tub = { model = "PropTub", part = "UpperTorso", at = { 0.98, 0.9, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, -1.3, 3.2 }, sway = { 5, 3 } }, -- the fish, hung in the middle of the pole
	barrel = { model = "PropBarrel", part = "HumanoidRootPart", at = { 0, 0, -2.3 }, turn = { 0, 0, 0 }, roll = 0.98 },
	-- The coin road in Auramvale. `at` is the middle of the mesh, `turn` holds the half turn that undoes how Studio lands these files
	street_broom = { model = "PropStreetBroom", part = "UpperTorso", at = { -1.506, -1.317, -1.526 }, turn = { -169, 0.3, -129.5 } },
	tray = { model = "PropTray", part = "UpperTorso", at = { 0, -0.398, -1.328 }, turn = { 177, 0, 180 } },
	roll = { model = "PropClothRoll", part = "UpperTorso", at = { 0, -0.525, -1.454 }, turn = { -176, 0, 180 } },
	slate = { model = "PropSlate", part = "UpperTorso", at = { -0.6, 0.36, -1.24 }, turn = { 166, 0, 180 } },
	chalk = { model = "PropChalk", part = "RightHand", at = { 0, -0.42, -0.1 }, turn = { 0, 0, 0 } },
	watch_staff = { model = "PropWatchStaff", part = "UpperTorso", at = { 1.55, -0.79, -1.25 }, turn = { 0, 180, 0 } }, -- its foot a hair off the paving
	shutter_pole = { model = "PropShutterPole", part = "RightHand", at = { 0, 0, 0 }, turn = { 0, 0, 0 }, across = "LeftHand", middle = { 0, 0.575, 0 } },
	cask_pole = { model = "PropPole", part = "UpperTorso", at = { 1.46, 1.08, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, 0, 2.2 } },
	cask = { model = "PropSlungCask", part = "UpperTorso", at = { 1.46, 1.08, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, -1.102, 2.8 }, sway = { 2, 3 } },
	stool = { model = "PropStool", part = "HumanoidRootPart", at = { 0, 0, 0.05 }, turn = { 0, 180, 0 }, stands = 0.7 }, -- as high as LoreUiConfig.Life.SeatHeight
	-- A net on a rope (LifeFx.haul) is in nobody's hand: `at` = from its own zero (the net's knot, the ground under the others) to its middle, `turn` undoes
	-- how Studio lands these files (back to front, as with the hair)
	haul_net = { model = "PropHaulNet", part = "", at = { -0.03, -0.924, -3.03 }, turn = { 0, 180, 0 } },
	haul_rope = { model = "PropHaulRope", part = "", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	haul_coil = { model = "PropHaulCoil", part = "", at = { -0.087, 0.109, 1.015 }, turn = { 0, 180, 0 } },
	haul_post = { model = "PropHaulPost", part = "", at = { 0, 0.95, 0 }, turn = { 0, 180, 0 } },
	haul_track = { model = "PropHaulTrail", part = "", at = { -0.015, 0.028, 0 }, turn = { 0, 180, 0 }, clear = 0.5 },
	haul_fish = { model = "PropHaulFish", part = "", at = { -0.064, 0, 0 }, turn = { 0, 180, 0 } },
}

return props
]=] },
	{ where = "shared", name = "LifeShow", known = { 37157267, 375772358, 768096538, 916495787, 1269933524 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: draws the daily life of towns on this client: people walk their lanes, work, sit, look at you and greet you,
--   step out of a rider's way, run from the rain and go indoors. Wagons and animals (tag LifeMover) use the same path.
--   Only what is near is moved; the server knows the same spots from the same clock (LifeService).
--   They nod to each other and to you in passing and look up from their work; tools, sparks and smoke are LifeFx's.
-- Dependencies: LifePath, LifeData, LifeMaps, LifeActs, LifeFx, LoreUiConfig beside it; WorldTime; attributes set by LifeService.
-- Public API: start(shown): shown(model, visible) hides or shows somebody going indoors; inside(model) -> boolean;
--   body(model) -> what the movement layer reads (CFrame, AssemblyLinearVelocity)?; pose(model, pose, drop, dt) -> drop
--   (adds the act, the look and the greeting to Locomotion's pose); greet(model): one wave; freed(on): the keep is open;
--   low(model) -> boolean: sitting, kneeling or on a rope with others, so it must stay posed as far as it can be seen.
--   ReplicatedStorage attribute LifePaused (set on this client by tools/life/measure.lua): nothing moves, for measuring.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Path = require(script.Parent:WaitForChild("LifePath")) :: any
local Data = require(script.Parent:WaitForChild("LifeData")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local Acts = require(script.Parent:WaitForChild("LifeActs")) :: any
local Fx = require(script.Parent:WaitForChild("LifeFx")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime")) :: any

local M = {}

type Body = { model: Model, id: string, root: BasePart, lift: number, where: any, cf: CFrame, vel: Vector3, y: number, side: number,
	sideWant: number, fresh: boolean, near: boolean, rest: boolean, inside: boolean, rayAt: number, gait: number, ahead: number, proxy: { CFrame: CFrame, AssemblyLinearVelocity: Vector3 } }

type Acting = { act: string, w: number, look: number, wave: number, hushed: boolean, carry: string?, c: number, phase: number,
	nodAt: number, nodTo: Vector3?, upAt: number, up: number, rolled: number, sunk: number? }
type Key = { at: number, pose: { [string]: { number } }, flow: boolean? }

local movers: { [string]: any } = {}
local bodies: { [Model]: Body } = {}
local modelOf: { [string]: Model } = {} -- by LifeId: who carries the other end
local hauls: { any } = {} -- the nets of the towns that are open (LifeData haul)
local acting: { [Model]: Acting } = setmetatable({}, { __mode = "k" }) :: any
local show: (Model, boolean) -> () = function() end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function clockAt(t: number): (number, number)
	local s = WorldTime.state(t)
	return s.cycle, s.pos
end

local function hourNow(): number
	return WorldTime.state().clock
end

local function rain(): any
	local from = ReplicatedStorage:GetAttribute("LifeRainFrom")
	local to = ReplicatedStorage:GetAttribute("LifeRainTo")
	return from and { from = from, to = if to and to >= from then to else nil } or nil
end

local function openTown(town: string)
	if ReplicatedStorage:GetAttribute("Life_" .. town) and Maps[town] then
		local compiled = Path.compile(Path.graph(Maps[town]), Data.towns[town].people,
			{ cycle = WorldTime.CycleSeconds, posFromClock = WorldTime.posFromClock }, Maps[town].graze)
		for id, m in pairs(compiled) do
			movers[id] = m
		end
		Fx.town(town)
		if Data.towns[town].haul then
			table.insert(hauls, Data.towns[town].haul)
		end
	end
end

local function add(inst: Instance)
	local id = inst:GetAttribute("LifeId")
	if not (inst:IsA("Model") and type(id) == "string") or bodies[inst] then
		return
	end
	local root = inst.PrimaryPart or inst:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local hum = inst:FindFirstChildOfClass("Humanoid")
	local cf = inst:GetPivot()
	modelOf[id] = inst
	bodies[inst] = { model = inst, id = id, root = root, lift = hum and hum.HipHeight + root.Size.Y / 2 or 0, where = nil, cf = cf, vel = Vector3.zero,
		y = cf.Y, side = 0, sideWant = 0, fresh = true, near = false, rest = false, inside = false, rayAt = 0, gait = 0, ahead = 0,
		proxy = { CFrame = cf, AssemblyLinearVelocity = Vector3.zero } }
end

local function watch(inst: Instance)
	add(inst)
	inst:GetAttributeChangedSignal("LifeId"):Connect(function()
		add(inst)
	end)
end

-- Riders and runners close by: the walkers ahead of them step off the middle of the lane.
local fast: { { pos: Vector3, dir: Vector3 } } = {}
local function readFast(eye: Vector3)
	table.clear(fast)
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - eye).Magnitude < CFG.Range then
			local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			if v.Magnitude > CFG.StepAsideSpeed then
				table.insert(fast, { pos = root.Position, dir = v.Unit })
			end
		end
	end
end

local function stepAside(b: Body)
	b.sideWant = 0
	for _, f in ipairs(fast) do
		local to = (b.cf.Position - f.pos) * Vector3.new(1, 0, 1)
		local ahead = to:Dot(f.dir)
		local off = to - f.dir * ahead
		if ahead > -3 and ahead < CFG.StepAsideRange and off.Magnitude < CFG.StepAsideWidth then
			-- away from the rider's line, on the side they are already on
			local right = b.cf.RightVector
			b.sideWant = (off.Magnitude > 0.2 and off:Dot(right) < 0) and -CFG.StepAside or CFG.StepAside
		end
	end
end

local function ground(b: Body, now: number)
	if now < b.rayAt then
		return
	end
	b.rayAt = now + CFG.GroundSeconds
	rayParams.FilterDescendantsInstances = { b.model.Parent :: Instance, Players.LocalPlayer.Character :: any }
	local p = Vector3.new(b.where.x, b.where.y, b.where.z) + b.cf.RightVector * b.side
	local hit = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), rayParams)
	b.y = hit and hit.Position.Y or b.where.y
end

local function actingOf(model: Model): Acting
	local a = acting[model]
	if not a then
		a = { act = "stand", w = 0, look = 0, wave = -10, hushed = false, carry = nil, c = 0, phase = 0, nodAt = -100, nodTo = nil, upAt = -100, up = 0, rolled = 0 }
		acting[model] = a
	end
	return a
end

-- Two who pass each other nod; so does somebody walking by a friend who stands or sits. Only among the few near people.
local function nods(now: number)
	for model, b in pairs(bodies) do
		if not (b.near and b.where and b.where.moving and b.where.act ~= "run") or model:HasTag("LifeMover") then
			continue
		end
		local a = actingOf(model)
		if now - a.nodAt < CFG.NodAgain then
			continue
		end
		for other, o in pairs(bodies) do
			if other ~= model and o.near and not other:HasTag("LifeMover") then
				local to = o.cf.Position - b.cf.Position
				local facing = o.cf.LookVector:Dot(to) < 0 -- they can see the one who comes
				if to.Magnitude < CFG.NodRange and b.cf.LookVector:Dot(to) > to.Magnitude * 0.45 and facing then
					local back = actingOf(other)
					a.nodAt, a.nodTo = now, o.cf.Position
					if now - back.nodAt > CFG.NodAgain then
						back.nodAt, back.nodTo = now + 0.35, b.cf.Position -- the answer comes a moment later
					end
					break
				end
			end
		end
	end
end

-- What somebody without a day plan does where they stand, by the hour.
local standHour, standAt = 0, -1
local function standingAct(model: Model): string?
	local plan = Data.standing[model:GetAttribute("SpawnId") or ""]
	if not plan then
		return nil
	end
	local now = os.clock()
	if now - standAt > 1 then
		standAt, standHour = now, hourNow()
	end
	local act = plan[#plan][2] -- before the first row it is still last night
	for _, row in ipairs(plan) do
		if standHour >= row[1] then
			act = row[2]
		end
	end
	return act
end

-- Whose hands are on the rope of a net, from the net backwards: in each pair the front hand first.
local function handsOn(haul: any): { BasePart }
	local out = {}
	for _, id in ipairs(haul.people) do
		local model = modelOf[id]
		local a = model and acting[model]
		local act = a and Acts[a.act]
		if a and act and act.front and a.w > 0.5 and not a.carry then
			local front = model:FindFirstChild(act.front .. "Hand") :: BasePart?
			local rear = model:FindFirstChild((if act.front == "Right" then "Left" else "Right") .. "Hand") :: BasePart?
			if front and rear then
				table.insert(out, front)
				table.insert(out, rear)
			end
		end
	end
	return out
end

-- Studs in front of their spot after so many steps of their work (LifeActs walks).
local function ahead(w: any, now: number): number
	local act = not w.moving and Acts[w.act]
	local walks = act and act.walks
	if not walks then
		return 0
	end
	if act.once then -- since they came; afterwards they stay where the step ended
		local u = math.clamp(((w.since or act.once) - walks.from) / (walks.to - walks.from), 0, 1)
		return walks.studs[1] * u * u * (3 - 2 * u)
	end
	local round = math.floor(now / act.every)
	local u = math.clamp((now - round * act.every - walks.from) / (walks.to - walks.from), 0, 1)
	local n, studs = round % #walks.studs, 0
	for i = 1, n do
		studs += walks.studs[i]
	end
	return studs + walks.studs[n + 1] * u * u * (3 - 2 * u)
end

local function whereIs(id: string): any
	local mover = movers[id]
	return mover and Path.now(mover, WorldTime.serverNow(), clockAt, rain())
end

local farAt = 0
local function step(dt: number)
	local cam = workspace.CurrentCamera
	if not cam or next(movers) == nil or ReplicatedStorage:GetAttribute("LifePaused") then
		return
	end
	local eye, now = cam.CFrame.Position, WorldTime.serverNow()
	Fx.step(dt, eye, hourNow)
	local shower = rain()
	farAt += dt
	local doFar = farAt >= CFG.FarSeconds
	if doFar then
		farAt = 0
		readFast(eye)
		nods(os.clock())
	end
	for model, b in pairs(bodies) do
		local mover = movers[b.id]
		if not (model.Parent and mover) then
			continue
		end
		if not (b.near and not b.rest or doFar) then -- somebody who stands still is looked at a few times a second only
			continue
		end
		local from, to = model:GetAttribute("LifeHoldFrom"), model:GetAttribute("LifeHoldTo")
		local w = Path.now(mover, Path.held(now, from, to), clockAt, shower)
		b.where = w
		if w.inside ~= b.inside then
			b.inside = w.inside
			show(model, not w.inside)
		end
		local flat = Vector3.new(w.x, w.y, w.z)
		local d = (flat - eye).Magnitude
		b.near = d < CFG.Range and not w.inside
		if d > CFG.FarRange then
			continue
		end
		if from ~= nil and to == nil then -- in a talk: the server has turned them
			b.proxy.AssemblyLinearVelocity = Vector3.zero
			b.cf = model:GetPivot()
			b.proxy.CFrame = b.cf
			continue
		end
		local step = b.near and not b.rest and dt or CFG.FarSeconds
		if b.near and w.moving then
			stepAside(b)
			ground(b, now)
		else
			b.sideWant = 0
			b.y = w.y
		end
		local ease = b.fresh and 1 or 1 - math.exp(-6 * step)
		b.side += (b.sideWant - b.side) * (b.fresh and 1 or 1 - math.exp(-4 * step))
		local want = CFrame.lookAt(Vector3.zero, Vector3.new(w.dx, 0, w.dz))
		local turned = b.cf.Rotation:Lerp(want, ease)
		local y = b.fresh and b.y or (b.cf.Y - b.lift) + (b.y - (b.cf.Y - b.lift)) * (1 - math.exp(-14 * step))
		local on = ahead(w, now)
		b.ahead += (on - b.ahead) * (b.fresh and 1 or 1 - math.exp(-9 * step))
		b.cf = turned + Vector3.new(w.x, y + b.lift, w.z) + want.RightVector * b.side + want.LookVector * b.ahead
		b.vel = Vector3.new(w.dx, 0, w.dz) * w.speed
		b.fresh = false
		b.proxy.CFrame, b.proxy.AssemblyLinearVelocity = b.cf, b.vel
		if mover.gait and w.moving and b.near then -- animals are one piece: they rock from leg to leg as they go
			b.gait += dt * math.min(3, 1.2 + w.speed * 0.3) * 2 * math.pi
			b.cf *= CFrame.Angles(math.sin(b.gait * 2) * 0.012, 0, math.sin(b.gait) * 0.03) + Vector3.new(0, math.abs(math.sin(b.gait)) * 0.05, 0)
		end
		local is = model:GetPivot()
		local settled = (is.Position - b.cf.Position).Magnitude < 0.01 and is.LookVector:Dot(b.cf.LookVector) > 0.99999
		b.rest = settled and not w.moving and not (Acts[w.act] and Acts[w.act].walks)
		if not settled then
			model:PivotTo(b.cf)
		end
	end
	Fx.shutters(dt, hourNow(), eye, whereIs)
	for _, haul in ipairs(hauls) do
		Fx.haul(haul, handsOn(haul), hourNow(), now, eye)
	end
end

function M.low(model: Model): boolean
	local a = acting[model]
	local b = bodies[model]
	local w = b and movers[b.id] and b.where
	local act = w and not w.moving and Acts[w.act] or not w and a and Acts[a.act] or nil
	return act ~= nil and (act.sit or act.kneel or act.ground or act.together) == true
end

function M.inside(model: Instance): boolean
	local b = bodies[model :: Model]
	return b ~= nil and b.inside
end

function M.body(model: Model): any
	local b = bodies[model]
	return b and movers[b.id] and b.proxy or nil
end

function M.greet(model: Model)
	local a = acting[model]
	if a then
		a.wave = os.clock()
	end
end

-- The pose of a timeline at t seconds. One table for everybody: it is laid on at once.
local keyed: { [string]: { number } } = {}
local function poseAt(act: any, t: number): { [string]: { number } }
	local keys: { Key } = act.keys
	t = if act.every then t % act.every else math.clamp(t, 0, keys[#keys].at)
	local i = 1
	while i < #keys - 1 and t >= keys[i + 1].at do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local u = math.clamp((t - a.at) / (b.at - a.at), 0, 1)
	u = if a.flow and b.flow then u elseif a.flow then u * (2 - u) elseif b.flow then u * u else u * u * (3 - 2 * u)
	table.clear(keyed)
	for joint, p in pairs(a.pose) do
		local q = b.pose[joint]
		keyed[joint] = { p[1] + (q[1] - p[1]) * u, p[2] + (q[2] - p[2]) * u, p[3] + (q[3] - p[3]) * u }
	end
	return keyed
end

local function lay(pose: any, act: any, w: number, t: number, keep: number, still: number?)
	for joint, p in pairs(if act.keys then poseAt(act, t) else act.pose) do
		local a = pose[joint] or { 0, 0, 0 }
		pose[joint] = { a[1] * (1 - w * keep) + p[1] * w, a[2] * (1 - w * keep) + p[2] * w, a[3] * (1 - w * keep) + p[3] * w }
	end
	for joint, s in pairs(act.swing or {}) do
		local a = pose[joint] or { 0, 0, 0 }
		local k = math.sin((t * s[4] + s[5]) * 2 * math.pi) * w * (1 - (still or 0))
		pose[joint] = { a[1] + s[1] * k, a[2] + s[2] * k, a[3] + s[3] * k }
	end
end

-- How far the hips sink so that the lower foot stands on the ground: measured on the body as it was drawn last, so it fits every build.
local function planted(model: Model, a: Acting, floor: number, hip: number, settled: boolean, dt: number): number
	local sunk = a.sunk or hip * 0.16
	local left, right = model:FindFirstChild("LeftFoot") :: BasePart?, model:FindFirstChild("RightFoot") :: BasePart?
	if settled and left and right then
		local lowest = math.min(left.Position.Y - left.Size.Y / 2, right.Position.Y - right.Size.Y / 2)
		sunk = math.clamp(sunk + (lowest - floor) * (1 - math.exp(-10 * dt)), 0, hip * 0.45)
	end
	a.sunk = sunk
	return sunk
end

-- Lays the act, the look at the player and a greeting over Locomotion's pose. stride = where its walk is in its two steps, in radians.
-- Returns the new root drop.
function M.pose(model: Model, pose: any, drop: number?, dt: number, stride: number?): number
	local b = bodies[model]
	local a = actingOf(model)
	local now = os.clock()
	local talking = model:GetAttribute("LifeHoldFrom") ~= nil and model:GetAttribute("LifeHoldTo") == nil
	local w = b and movers[b.id] and b.where
	local doing = if w then not w.moving and w.act else model:GetAttribute("Act") or standingAct(model)
	local want = doing and not talking and Acts[doing] and doing or "stand"
	if Acts[want].once and not (w and w.since and w.since < Acts[want].once) then
		want = "stand" -- done, or nobody knows since when: only once, not for ever
	end
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cf = b and b.cf or (model.PrimaryPart and model.PrimaryPart.CFrame) or CFrame.identity
	if want == "talk" and model:GetAttribute("Hush") and root then
		-- they stop talking when somebody comes near, and carry on once they have passed
		local range = if a.hushed then CFG.HushEnd else CFG.HushRange
		a.hushed = (root.Position - cf.Position).Magnitude < range
		want = a.hushed and "stand" or want
	end
	-- one act fades out before the next comes in
	local goal = if a.act == want then 1 else 0
	a.w += math.clamp(goal - a.w, -dt * CFG.ActFade, dt * CFG.ActFade)
	if a.w <= 0 and a.act ~= want then
		a.act = want
	end
	local act = Acts[a.act]
	local ease = a.w * a.w * (3 - 2 * a.w)
	-- on the way with something in their arms
	local load = w and w.moving and w.carry and "carry_" .. w.carry or nil
	a.c += math.clamp((load and a.carry == load and 1 or 0) - a.c, -dt * CFG.ActFade, dt * CFG.ActFade)
	if a.c <= 0 then
		a.carry = load
	end
	if a.carry and a.c > 0 then
		lay(pose, Acts[a.carry], a.c, (stride or 0) / (2 * math.pi), 1)
	end
	-- on the way the act is "stand", which has nothing in hand: what they carry comes first
	local busy = a.carry and Acts[a.carry] or ease > 0.3 and act or nil
	Fx.hold(model, busy and busy.tool, busy and busy.set)
	if a.carry and w then
		a.rolled += w.speed * dt
		Fx.along(model, w.partner and modelOf[w.partner], a.rolled, stride or 0)
	end
	Fx.across(model)
	if ease > 0 then
		local t = if act.once then w and w.since or act.once elseif act.together or act.every then WorldTime.serverNow() else now + #model.Name * 1.7 -- on one rope they pull as one
		lay(pose, act, ease, t, 1, a.up)
		if act.burst then
			local u = (t * act.burst.every - act.burst.phase) % 1
			if u < a.phase and ease > 0.95 and a.up < 0.3 then
				Fx.burst(act.burst.kind, cf * CFrame.new(act.burst.at[1], act.burst.at[2], act.burst.at[3]))
			end
			a.phase = u
		end
		if act.planted then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local floor = if b then b.cf.Y - b.lift else cf.Y - 3
			drop = (drop or 0) * (1 - ease) + planted(model, a, floor, hum and hum.HipHeight or 2, ease > 0.9, dt) * ease
		end
		if act.sit or act.kneel or act.ground then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local hip = hum and hum.HipHeight or 2
			local seat = w and w.seat > 0 and w.seat or CFG.SeatHeight
			local down = if act.kneel then hip * 0.5 elseif act.ground then hip - CFG.ThighHalf else hip - seat - CFG.ThighHalf
			drop = (drop or 0) * (1 - ease) + down * ease
		end
	end
	-- the eyes follow whoever comes close, and one hand goes up when they greet
	local look = 0
	if root then
		local to = cf:PointToObjectSpace(root.Position)
		if to.Magnitude < CFG.LookRange then
			local yaw = math.deg(math.atan2(-to.X, -to.Z))
			look = math.abs(yaw) < CFG.LookDegrees * 1.8 and math.clamp(yaw, -CFG.LookDegrees, CFG.LookDegrees) or 0
		end
	end
	local bent = act.pose.N and act.pose.N[1] < -6 and ease > 0.5
	if look ~= 0 and now - a.upAt > CFG.LookUpAgain then
		a.upAt = now
		if not bent and now - a.nodAt > CFG.NodAgain then -- somebody who is not busy nods to a player who comes by
			a.nodAt, a.nodTo = now + 0.3, nil
		end
	elseif look ~= 0 and now - a.upAt > CFG.LookUpSeconds then
		a.upAt = math.max(a.upAt, now - CFG.LookUpAgain + 1) -- still there: carry on working, no second look until they have gone and come back
	end
	local up = bent and look ~= 0 and now - a.upAt < CFG.LookUpSeconds
	a.up += ((up and 1 or 0) - a.up) * (1 - math.exp(-5 * dt))
	if bent and not up then
		look = 0 -- the eyes stay on the work
	end
	local nod = now - a.nodAt
	if a.nodTo and nod > 0 and nod < CFG.NodTurn then
		local to = cf:PointToObjectSpace(a.nodTo)
		look = math.clamp(math.deg(math.atan2(-to.X, -to.Z)), -CFG.LookDegrees, CFG.LookDegrees)
	end
	local bound = (act.together or act.once) and ease > 0.3 -- both hands and the eyes belong to the rope or the pole
	if bound then
		look = 0
	end
	a.look += (look - a.look) * (1 - math.exp(-4 * dt))
	local n = pose.N or { 0, 0, 0 }
	local dip = nod > 0.2 and nod < 0.2 + CFG.NodSeconds and math.sin((nod - 0.2) / CFG.NodSeconds * math.pi) * CFG.NodDegrees or 0
	pose.N = { n[1] * (1 - a.up) + a.up * 4 - dip, n[2] + a.look, n[3] }
	local since = now - a.wave
	if since < CFG.GreetSeconds and not bound and not act.keys then
		local u = since / CFG.GreetSeconds
		lay(pose, Acts.greet, math.clamp(math.min(u, 1 - u) * 4, 0, 1), since, 1)
	end
	return drop or 0
end

-- Whether the people from the keep are home again in this player's story: then their chimneys smoke too.
function M.freed(on: boolean)
	Fx.freed(on)
end

function M.start(shown: (Model, boolean) -> ())
	show = shown
	for town in pairs(Data.towns) do
		openTown(town)
		ReplicatedStorage:GetAttributeChangedSignal("Life_" .. town):Connect(function()
			openTown(town)
		end)
	end
	for _, tag in ipairs({ "LoreNpc", "LifeMover" }) do
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(m)
			local b = bodies[m :: Model]
			if b and modelOf[b.id] == m then
				modelOf[b.id] = nil
			end
			bodies[m :: Model] = nil
		end)
		for _, m in ipairs(CollectionService:GetTagged(tag)) do
			watch(m)
		end
	end
	-- after replication and before drawing, so the server's own coarse steps are never seen
	RunService.PreRender:Connect(function(dt)
		debug.profilebegin("LifeShow")
		step(dt)
		debug.profileend()
	end)
end

return M
]=] },
	{ where = "story", name = "NpcWorld", known = { 518286646, 625955078, 648901156, 894310004, 2089369313 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: where the lore NPCs stand, what they wear, which barks they speak; townsfolk extras; quest objects.
-- Dependencies: none (pure data). Read by NpcService (server) and LoreClient (barks, visibility).
-- Public API: returns { places, spawns, extras, objects, peoples }.
--
-- Placement: each place names marker(s) under Workspace.ElysiumMap.Locations (tried in order, the first found
-- wins) and an offset in studs from it. A Part tagged NpcPost with attribute NpcId = <spawn id> overrides the data
-- (the map thread hand-places those). All offsets here are proposals until the posts exist.

export type Place = { anchors: { string }, offset: { number } }
export type Spawn = {
	id: string,             -- unique in the world; also the NpcPost NpcId
	npc: string?,           -- lore NPC id (defaults to id)
	quest: string?,         -- questline whose NPC entry and greeting this spawn uses (defaults to the first that lists it)
	place: string?,         -- key of places (defaults to the lore NPC's place)
	offset: { number }?,    -- added to the place's offset
	outfit: string,         -- NpcOutfits key
	creature: string?,      -- a creature body (CreatureVisuals) worn instead of the outfit, once the place has it
	creatureGreeting: string?, -- the greeting node when it wears its creature body (a scene the stand-in would not show)
	race: string?,          -- RaceData id, when the lore people is not a playable people
	look: { [string]: any }?, -- RaceBodies look fields (skin, body, hideHair, beard, wears: FaceItems ids)
	barks: string?,         -- Barks.places key
	onlyWhen: { [string]: any }?, -- Condition: shown to (and talkable by) players for whom it holds
	faction: string?,       -- Factions id, shown in the journal
	face: number?,          -- yaw in degrees
	post: boolean?,         -- false: never stood at an NpcPost (a quest room, not the map's marker)
}

-- RaceData ids for lore peoples
local peoples: { [string]: string } = {
	Human = "Human", Dwarf = "Dwarf", Vampire = "Vampire", Werewolf = "Werewolf", HighElf = "HighElf",
	SwampbornElf = "WoodElf", Tiefling = "Tiefling", Orc = "Orc", Aesir = "Aesir", Vanir = "Vanir",
	Mindflayer = "Human", Unknown = "Human", None = "Human",
}

local function at(anchors: { string }, x: number, z: number, y: number?): Place
	return { anchors = anchors, offset = { x, y or 0, z } }
end

local HH = { "Hearthholm" }
local BREW = { "Brewham" }
local VES = { "Vessina Sangrata" }
local LUM = { "Lumengard" }
local KAI = { "The City of Kairos" }
local AST = { "Astorre City" }

local places: { [string]: Place } = {
	["hearthholm.green"] = at(HH, 0, 10),
	["hearthholm.wharf_path"] = at({}, 0, 0), -- only where the map has a marker of that name: the last stretch from the wharf
	["hearthholm.tavern"] = at(HH, 16, 6),
	["hearthholm.shrine_aranyi"] = at(HH, -22, 14),
	["hearthholm.smithy"] = at(HH, 20, -18),
	["hearthholm.mansion"] = at(HH, -8, -44),
	["hearthholm.mansion.desk"] = at(HH, -12, -50),
	["hearthholm.graveyard"] = at(HH, -20, -58), -- behind the manor; marked once the village stands on the coast
	["hearthholm.crypt_door"] = at(HH, -4, -54), -- the grate under the grave house
	["hearthholm.crypt"] = at(HH, -6, -64),
	["hearthholm.keep"] = at(HH, 6, -80),
	["hearthholm.keep_gate"] = at(HH, 6, -70), -- outside, before the great gate
	["hearthholm.keep_side_door"] = at(HH, 22, -72), -- outside, at the small door
	["hearthholm.keep.throne"] = at(HH, 6, -92),
	["hearthholm.carriage"] = at(HH, 44, 4), -- on the village's own road; the Gilded Path does not come here
	-- The crossroads where the coin road to Vessina leaves the Gilded Path. It needs a marker of this name once Hearthholm stands on the
	-- coast: the fallback is the old village edge, right only while the Path still passes the village.
	["gilded_path.vessina_road"] = at(HH, 40, -6),
	["gilded_path.waystation_fallowmere"] = at({ "Fallowmere", "Brewham Road", "Brewham" }, -30, 20),
	["gilded_path.worn_stretch"] = at({ "Brewham Road", "Brewham" }, 60, 0),
	-- the other waystations and the road works: only where the map has a marker of that name
	["gilded_path.waystation_astorre"] = at({}, 0, 0),
	["gilded_path.waystation_halfway"] = at({}, 0, 0),
	["gilded_path.waystation_last_lantern"] = at({}, 0, 0),
	["gilded_path.works_sirens_end"] = at({}, 0, 0),
	["gilded_path.works_wall_road"] = at({}, 0, 0),
	["orchard.wood_east_of_path"] = at({ "East Orchard Hamlet", "Brewham" }, 90, 30),
	["brewham.barley_mow"] = at(BREW, 10, 8),
	["brewham.behind_barley_mow"] = at(BREW, 14, 22),
	-- where daily life begins once the map marks it (LifeData): never guessed
	["brewham.market"] = at({}, 0, 0),
	["vessina.vineyard"] = at({}, 0, 0),
	["vessina.street"] = at({}, 0, 0),
	["sirens_end.quay"] = at({}, 0, 0),
	["fishing_bay.beach"] = at({}, 0, 0),
	["auramvale.coin_road"] = at({}, 0, 0),
	["brewham.fenner_maltings"] = at(BREW, -24, -12),
	["brewham.river_road_inn"] = at({ "Riverside Road", "Brewham" }, 30, -30),
	["auramvale.guildhall"] = at({ "Merchant's Guild Hall", "Auramvale" }, 0, 8),
	["auramvale.copper_steps"] = at({ "Lower Town Market", "Auramvale" }, -10, 0),
	["auramvale.river_wharves"] = at({ "Vintners' Quay", "Auramvale" }, 12, 0),
	["auramvale.scriveners_hall"] = at({ "Sundial Court", "Auramvale" }, 0, -10),
	["auramvale.arena"] = at({ "The Auramvale Arena", "Auramvale" }, 0, 14),
	["auramvale.fey_market"] = at({ "The Fey Stair", "Auramvale" }, 0, 6),
	["sedgecombe.green"] = at({ "Sedgecombe", "Riverside Hamlet" }, 0, 6),
	["sedgecombe.well"] = at({ "Sedgecombe", "Riverside Hamlet" }, 8, -4),
	["sedgecombe.tunnels.deep"] = at({ "Sedgecombe", "Riverside Hamlet" }, 10, -10, -14),
	["vessina.wine_gate"] = at({ "The Gilded Gate", "Vessina Sangrata" }, 0, 10),
	["vessina.aglionero_court"] = at(VES, -30, 10),
	["vessina.outside_walls.still"] = at({ "Vessina South Road", "Vessina Sangrata" }, 40, 60),
	["vessina.baroleris_salon"] = at({ "Palazzo Quarter", "Vessina Sangrata" }, 10, -6),
	["vessina.river_inn"] = at({ "Vintners' Row", "Vessina Sangrata" }, 0, 8),
	["vessina.river_scales"] = at({ "The Tariff House", "Vessina Sangrata" }, 0, 6),
	["vessina.nebbiarno_cellar"] = at({ "House Nebbiarno", "Vessina Sangrata" }, 0, 8),
	["vessina.sangiovessa_house"] = at({ "Palazzo Sangiovessa", "Palazzo Sanguinius", "Vessina Sangrata" }, 0, 10),
	["vessina.long_road"] = at({ "Wine Road", "Vessina Sangrata" }, 0, 40),
	["lumengard.gate"] = at(LUM, 0, 30),
	["lumengard.inquisition_hall"] = at({ "The Inquisition Citadel", "Lumengard" }, 0, 10),
	["lumengard.wall.third_reservoir"] = at({ "The Watch Corridor", "Lumengard" }, 0, -20),
	["lumengard.first_flame"] = at({ "Temple Quarter", "Lumengard" }, 0, 8),
	["lumengard.convoy"] = at({ "The Drill Yard", "Lumengard" }, 0, 12),
	-- Astorre City: the human plain below, the dwarven terraces above (offsets are guesses until NpcPosts)
	["astorre.lower_square"] = at(AST, 0, 30),
	["astorre.terraces"] = at(AST, -20, -40),
	["astorre.library"] = at(AST, 25, 10),
	["astorre.seam"] = at(AST, -40, -90),
	["astorre.deep_cellar"] = at(AST, 10, -20),
	-- Kairos: the four rings around the spire (offsets are guesses until the map places NpcPosts)
	["kairos.outer_ring"] = at(KAI, 0, 120),
	["kairos.second_ring"] = at(KAI, 70, 60),
	["kairos.third_ring"] = at(KAI, -60, 40),
	["kairos.atelier"] = at(KAI, -80, 10),
	["kairos.mortuary"] = at(KAI, -50, -20),
	["kairos.archive"] = at(KAI, 30, -30),
	["kairos.high_court"] = at(KAI, 0, -50),
}

local spawns: { Spawn } = {
	-- Hearthholm (The sealed keep) -------------------------------------------------------------------------------
	{ id = "joe", outfit = "keeper", barks = "hearthholm", faction = "hearthholm", look = { skin = 3, beard = "Walrus" } },
	{ id = "shrinekeeper", outfit = "shrine", barks = "hearthholm", faction = "hearthholm", look = { body = "Female", skin = 2 } },
	{ id = "smith", outfit = "smith", barks = "hearthholm", faction = "hearthholm", look = { beard = "Smith", wears = { "ForgeGoggles" } } },
	-- post = false: she is met in the throne room, never at an NpcPost by the keep's gate
	{ id = "lady", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep.throne", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, notFlag = "lady_defeated", marked = "hearthholm.crypt_door" } },
	{ id = "lady_gate", npc = "lady", quest = "sealed_keep", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep_gate", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, flag = "scene_lady_comes_out", notFlag = "lady_defeated", notMarked = "hearthholm.crypt_door" } },
	-- Brother Ancel walks the road and turns up in Brewham later
	{ id = "ancel", quest = "road_remembers", outfit = "viatic", faction = "viaticum", look = { beard = "Boxed", wears = { "RoadCoin" } } },
	{ id = "ancel_brewham", npc = "ancel", quest = "second_pour", place = "brewham.barley_mow", offset = { 4, 0, 3 },
		outfit = "viatic", faction = "viaticum", look = { beard = "Boxed", wears = { "RoadCoin" } } },
	-- The road (The road remembers) --------------------------------------------------------------------------------
	{ id = "aldith", outfit = "waystation", barks = "gilded_path", faction = "viaticum", look = { body = "Female", wears = { "GrownBand" } } },
	{ id = "crew_lead", outfit = "road_crew", barks = "gilded_path", faction = "viaticum", look = { wears = { "RoadCoin" } } },
	{ id = "hild", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { body = "Female", face = "Keen", skin = 1, brow = 4, marks = false, hair = "DutchBraids", hairDye = 8, wears = { "RoadCoin" } } },
	{ id = "perrin", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { face = "Gentle", skin = 2, brow = 3, hair = "Tousled", hairDye = 5, beard = "Chops", beardDye = 5 } },
	{ id = "berit", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { body = "Female", part = 2, face = "Hooded", skin = 2, brow = 1, hair = "SideBraid", hairDye = 12 } },
	{ id = "dorrin", outfit = "road_crew", barks = "road_works", faction = "viaticum",
		look = { face = "Stern", skin = 2, brow = 1, hair = "Topknot", hairDye = 2, beard = "Horseshoe", beardDye = 2 } },
	{ id = "sefa", outfit = "road_crew", barks = "road_works", faction = "viaticum",
		look = { body = "Female", face = "Keen", skin = 4, brow = 2, hair = "SlickBack", hairDye = 2, wears = { "RoadCoin" } } },
	{ id = "harl", outfit = "bandit", look = { beard = "Stubble" }, onlyWhen = { stageIs = { quest = "road_remembers", stage = "worn_stretch" }, notFlag = "harl_fight" } },
	{ id = "tobin", outfit = "viatic", faction = "viaticum",
		onlyWhen = { stageAtLeast = { quest = "road_remembers", stage = "off_road" } } },
	-- Brewham (The second pour) -------------------------------------------------------------------------------------
	{ id = "rosamund", outfit = "keeper", barks = "brewham", faction = "brewham", look = { body = "Female", wears = { "HopSprig" } } },
	{ id = "wat", outfit = "labourer", barks = "brewham", faction = "brewham", look = { beard = "Chops", wears = { "HopSprig" } } },
	{ id = "corrado", outfit = "montefalcor", faction = "h_montefalcor", look = { beard = "Court" } },
	-- Auramvale (Thirty names) -----------------------------------------------------------------------------------------
	{ id = "mistress", outfit = "guild", look = { body = "Female" }, barks = "auramvale", faction = "guild" },
	{ id = "bettine", outfit = "villager_c", barks = "auramvale", faction = "mafia", look = { body = "Female", skin = 2 } },
	{ id = "lucan", outfit = "wharf", barks = "auramvale", faction = "mafia" },
	{ id = "ottilie", outfit = "sister", look = { body = "Female" }, barks = "auramvale", faction = "mafia" },
	{ id = "champion", outfit = "gladiator", barks = "auramvale", faction = "mafia", race = "Orc" },
	{ id = "stallkeeper", outfit = "fey", race = "HighElf" },
	-- Sedgecombe (The quiet village) ------------------------------------------------------------------------------------
	{ id = "nell", outfit = "child" },
	{ id = "reeve", outfit = "villager", look = { skin = 1, beard = "Full", beardDye = 11, hairDye = 11 } },
	{ id = "flayer", outfit = "mindflayer", creature = "FieldKeeper", creatureGreeting = "flayer_meet", race = "Human", look = { skin = 6, hideHair = true },
		onlyWhen = { stageAtLeast = { quest = "quiet_village", stage = "tunnels" }, notFlag = "flayer_fight" } },
	-- Vessina Sangrata (The host drinks last) ----------------------------------------------------------------------------
	{ id = "ilaria", outfit = "vessina_servant", barks = "vessina", faction = "h_sangiovessa" },
	{ id = "cassio", outfit = "aglionero", barks = "vessina", faction = "h_aglionero" },
	{ id = "teo", outfit = "new_wave", faction = "new_wave", look = { beard = "Stubble" } },
	{ id = "livia", outfit = "baroleris", barks = "vessina", faction = "h_baroleris" },
	{ id = "saule", outfit = "inquisition_agent", faction = "inquisition", look = { beard = "Handlebar" } },
	{ id = "sanguinius", outfit = "sangiovessa", faction = "h_sangiovessa" },
	-- Lumengard and the Wall (The eleventh day) ------------------------------------------------------------------------------
	{ id = "holt", outfit = "inquisitor", barks = "lumengard", faction = "inquisition" },
	{ id = "holt_hearthholm", npc = "holt", quest = "eleventh_day", place = "hearthholm.keep_gate", offset = { 7, 0, 5 },
		outfit = "inquisitor", faction = "inquisition",
		onlyWhen = { stageAtLeast = { quest = "eleventh_day", stage = "convoy" } } },
	{ id = "venn", outfit = "wall_paladin", barks = "lumengard", faction = "paladins", look = { beard = "Boxed" } },
	{ id = "pell", outfit = "flame_priest", barks = "lumengard", faction = "asthopholean" },
	{ id = "corwen", place = "lumengard.convoy", offset = { 5, 0, 0 }, outfit = "hired_blade",
		onlyWhen = { notFlag = "met_thirteenth" } },
	{ id = "cleric", outfit = "asthopholean", faction = "asthopholean", look = { beard = "Strap" } },
	-- Astorre City (The seam not mined) ---------------------------------------------------------------------------------
	{ id = "tolliver", outfit = "labourer", barks = "astorre", faction = "astorre", look = { beard = "Full" } },
	{ id = "gunnhild", outfit = "smith", barks = "astorre", faction = "astorre", look = { body = "Female", wears = { "ForgeGoggles" } } },
	{ id = "orrin", outfit = "scholar", faction = "astorre", look = { beard = "OnePlait", beardDye = 11, hairDye = 11 } },
	{ id = "haggler", outfit = "hired_blade", barks = "astorre", look = { wears = { "TrophyTooth" } } },
	-- The City of Kairos (The fog parts) ---------------------------------------------------------------------------------
	{ id = "hesper", outfit = "kairos_clerk", barks = "kairos", faction = "spire" },
	{ id = "corvin", outfit = "kairos_notary", barks = "kairos", faction = "spire", look = { skin = 6, beard = "Pencil" } },
	{ id = "ysolde", outfit = "houndmaster", barks = "kairos", faction = "spire" },
	{ id = "nim", outfit = "labourer", faction = "rebellion", onlyWhen = { stageAtLeast = { quest = "fog_parts", stage = "courier" } } },
	{ id = "soulful", outfit = "kairos_notary", faction = "rebellion", look = { skin = 6 }, onlyWhen = { flag = "warned_courier" } },
	{ id = "sorter", outfit = "thinking_machine", look = { skin = 6 } },
	{ id = "luprecal", outfit = "kairos_lich", faction = "spire", look = { skin = 6 } },
}

-- Townsfolk: no talk, only walk-past barks. Plain underarmour (owner's rule) and a few in armour where it suits.
-- needs = the marker of a town with a day plan (LifeData). While daily life is switched off they stand at rest = "town/spot" of
-- LifeMaps; those without one do not come at all, or they would all stand on the marker.
-- city = the walkable copy of a city they live in (a child of Workspace.LiveCities): they are there only while the copy is.
export type Extra = { id: string, name: string, role: string, place: string, onlyWhen: any?, offset: { number }, outfit: string,
	race: string?, look: { [string]: any }?, barks: string?, face: number?, needs: string?, rest: string?, act: string?, hush: boolean?, city: string? }
-- The book: Hearthholm's children, elders and wounded are shut in the keep when the story begins. So the village is quiet
-- and only grown people are about until this player has brought them out; then the rest come back to the green.
local FREED = { stageAtLeast = { quest = "sealed_keep", stage = "aftermath" } }

local extras: { Extra } = {
	{ id = "hh_villager_1", name = "Milkmaid", role = "Hearthholm", place = "hearthholm.green", offset = { -6, 0, 2 }, outfit = "villager", barks = "hearthholm",
		look = { body = "Female", face = "Bright", skin = 2, brow = 3, hair = "SlickBack", hairDye = 5 } },
	{ id = "hh_villager_2", name = "Villager", role = "Hearthholm", place = "hearthholm.green", offset = { 7, 0, -3 }, outfit = "villager_b", barks = "hearthholm",
		look = { face = "Sly", skin = 4, brow = 2, hair = "LowBun", hairDye = 2 } },
	{ id = "hh_stall", name = "Stallkeeper", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "hearthholm",
		look = { body = "Female", face = "Bright", skin = 3, brow = 1, hair = "CrownBraid", hairDye = 11 } },
	{ id = "hh_farmhand", name = "Farmhand", role = "Hearthholm", place = "hearthholm.green", offset = { 2, 0, 9 }, outfit = "labourer", race = "Dwarf", barks = "hearthholm",
		look = { face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Wild", beardDye = 6 } },
	-- the rest of the village: LifeData gives them their day, so they need the new village
	{ id = "hh_talker_1", name = "Villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager", barks = "hearthholm",
		look = { face = "Bright", skin = 3, brow = 1, hair = "Balding", hairDye = 3, beard = "Chops", beardDye = 3 } },
	{ id = "hh_talker_2", name = "Villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager_b", barks = "hearthholm",
		look = { body = "Female", face = "Sly", skin = 2, brow = 3, hair = "CrownBraid", hairDye = 6 } },
	{ id = "hh_oldman", name = "Old villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager_c", barks = "hearthholm",
		look = { face = "Gentle", skin = 2, brow = 5, hair = "LowTied", hairDye = 12, beard = "Full", beardDye = 12 } },
	{ id = "hh_child_1", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { face = "Bright", skin = 4, brow = 1, hair = "Tousled", hairDye = 3 } },
	{ id = "hh_child_2", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { face = "Bright", skin = 1, brow = 3, hair = "TwinBraids", hairDye = 8 } },
	{ id = "hh_carrier", name = "Carrier", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "labourer", barks = "hearthholm",
		look = { face = "Steady", skin = 6, brow = 2, hair = "Crew", hairDye = 2 } },
	{ id = "hh_waller", name = "Waller", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "hearthholm",
		look = { face = "Stern", skin = 2, brow = 1, hair = "SlickBack", hairDye = 10, beard = "Smith", beardDye = 10 } },
	-- by the water, so only once the map has the wharf
	{ id = "hh_fisher", name = "Fisher", onlyWhen = FREED, role = "Hearthholm", place = "hearthholm.wharf_path", offset = { 7, 0, 3 }, outfit = "wharf", barks = "hearthholm",
		look = { face = "Weary", skin = 5, brow = 2, hair = "Crew", hairDye = 10, beard = "Boxed", beardDye = 10 } },
	{ id = "gp_pilgrim", name = "Pilgrim", role = "On the Gilded Path", place = "gilded_path.vessina_road", offset = { 8, 0, 6 }, outfit = "villager_c", barks = "gilded_path",
		look = { face = "Gentle", skin = 2, brow = 5, hair = "SlickBack", hairDye = 12 } },
	{ id = "gp_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.waystation_fallowmere", offset = { 6, 0, -4 }, outfit = "labourer", race = "Orc", barks = "gilded_path", look = { beard = "Circle" } },
	{ id = "ws_priest", name = "Road priest", role = "Between two walks", place = "gilded_path.waystation_astorre", offset = { 6, 0, 3 }, outfit = "viatic", barks = "gilded_path",
		look = { face = "Gentle", skin = 3, brow = 1, hair = "LowTied", hairDye = 10, beard = "Full", beardDye = 10, wears = { "RoadCoin" } } },
	{ id = "ws_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.waystation_halfway", offset = { 6, 0, 3 }, outfit = "labourer", race = "Dwarf", barks = "gilded_path",
		look = { face = "Sly", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Wild", beardDye = 6 } },
	{ id = "ws_paladin", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.waystation_last_lantern", offset = { 6, 0, 3 }, outfit = "wall_paladin", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 1, hair = "Crew", hairDye = 3, beard = "Stubble", beardDye = 3 } },
	{ id = "rw_mason", name = "Mason", role = "Viatic road crew", place = "gilded_path.works_sirens_end", offset = { -5, 0, 3 }, outfit = "road_crew", race = "Dwarf", barks = "road_works",
		look = { face = "Keen", skin = 2, brow = 3, hair = "Balding", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "rw_novice", name = "Novice", role = "Six months on the road", place = "gilded_path.works_sirens_end", offset = { 5, 0, 4 }, outfit = "waystation", race = "Tiefling", barks = "road_works",
		look = { face = "Bright", skin = 1, brow = 1, hair = "Pixie", hairDye = 5, wears = { "RoadCoin" } } },
	{ id = "rw_paver", name = "Paver", role = "Viatic road crew", place = "gilded_path.works_wall_road", offset = { -5, 0, 3 }, outfit = "road_crew", race = "Orc", barks = "road_works",
		look = { face = "Weary", skin = 1, brow = 2, hair = "SweptUndercut", hairDye = 3, beard = "Stubble", beardDye = 3 } },
	{ id = "rw_coinlayer", name = "Coin layer", role = "Viatic road crew", place = "gilded_path.works_wall_road", offset = { 5, 0, 4 }, outfit = "road_crew", barks = "road_works",
		look = { face = "Steady", skin = 6, brow = 2, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	-- travellers: LifeData walks them along the road; they exist only once the map marks the new crossroads
	{ id = "tr_priest", name = "Road priest", role = "Walking the road", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "viatic", race = "Aesir", barks = "gilded_path",
		look = { face = "Steady", skin = 1, brow = 2, hair = "LowBun", hairDye = 9, wears = { "RoadCoin" } } },
	{ id = "tr_pilgrim", name = "Pilgrim", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager_c", race = "Dwarf", barks = "gilded_path",
		look = { face = "Bright", skin = 3, brow = 1, hair = "Tousled", hairDye = 6 } },
	{ id = "tr_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 2, brow = 2, hair = "SweptUndercut", hairDye = 2, beard = "Circle", beardDye = 2 } },
	{ id = "tr_trader", name = "Trader", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "gilded_path",
		look = { face = "Sly", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "wine_drover", name = "Drover", role = "With the wine from Vessina", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "gilded_path",
		look = { face = "Steady", skin = 2, brow = 1, hair = "Balding", hairDye = 6, beard = "Full", beardDye = 6 } },
	{ id = "goods_drover", name = "Drover", role = "With goods from Astorre", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", barks = "gilded_path",
		look = { face = "Steady", skin = 4, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "hay_drover", name = "Drover", role = "With hay for Brewham", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "labourer", barks = "gilded_path",
		look = { body = "Female", face = "Bright", skin = 2, brow = 3, hair = "SideBraid", hairDye = 5 } },
	{ id = "tr_singer", name = "Traveller", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager", race = "Tiefling", barks = "gilded_path",
		look = { face = "Bright", skin = 2, brow = 1, hair = "Pixie", hairDye = 5 } },
	{ id = "tr_elf", name = "Traveller", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "scholar", race = "WoodElf", barks = "gilded_path",
		look = { face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 3 } },
	{ id = "tr_paladin_out", name = "Paladin of the Wall", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "HighElf", barks = "gilded_path",
		look = { face = "Stern", skin = 2, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "tr_paladin_home", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 2, hair = "Crew", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "tr_cleric", name = "Cleric", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "asthopholean", barks = "gilded_path",
		look = { face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2 } },
	-- Brewham, Vessina and Siren's End at work: LifeData gives them their day, so each waits for its town's marker
	{ id = "br_hopper_1", name = "Hop picker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", race = "WoodElf", barks = "brewham",
		look = { body = "Female", face = "Gentle", skin = 1, brow = 1, hair = "SideBraid", hairDye = 8 } },
	{ id = "br_hopper_2", name = "Hop picker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "labourer", race = "Tiefling", barks = "brewham",
		look = { face = "Steady", skin = 2, brow = 2, hair = "Tousled", hairDye = 2 } },
	{ id = "br_cooper", name = "Cooper", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "brewham",
		look = { face = "Stern", skin = 2, brow = 2, hair = "Balding", hairDye = 6, beard = "Chops", beardDye = 6 } },
	{ id = "br_market", name = "Market woman", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "brewham",
		look = { body = "Female", face = "Proud", skin = 3, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "br_buyer", name = "Householder", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", barks = "brewham",
		look = { body = "Female", face = "Sly", skin = 5, brow = 2, hair = "CrownBraid", hairDye = 2 } },
	{ id = "br_child_1", name = "Child", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "child", barks = "brewham",
		look = { face = "Bright", skin = 2, brow = 1, hair = "Tousled", hairDye = 6 } },
	{ id = "br_child_2", name = "Child", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "child", barks = "brewham",
		look = { face = "Bright", skin = 5, brow = 1, hair = "TwinBraids", hairDye = 2 } },
	{ id = "ve_picker_1", name = "Vine worker", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", barks = "vessina",
		look = { body = "Female", face = "Bright", skin = 4, brow = 1, hair = "Pixie", hairDye = 2 } },
	{ id = "ve_picker_2", name = "Vine worker", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "vessina",
		look = { face = "Gentle", skin = 1, brow = 2, hair = "Crew", hairDye = 2 } },
	{ id = "ve_cooper", name = "Cooper", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "labourer", barks = "vessina",
		look = { face = "Steady", skin = 3, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "ve_yard_guard", name = "Yard guard", role = "Vessina Sangrata", place = "vessina.vineyard", needs = "vessina.vineyard", offset = { 0, 0, 0 }, outfit = "hired_blade", barks = "vessina",
		look = { face = "Stern", skin = 6, brow = 2, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "ve_seller", name = "Street seller", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "vessina",
		look = { body = "Female", face = "Sly", skin = 2, brow = 3, hair = "LowBun", hairDye = 5 } },
	{ id = "ve_dusk_1", name = "Gentleman", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "noble", race = "Vampire", barks = "vessina",
		look = { face = "Proud", skin = 1, brow = 2, hair = "LowTied", hairDye = 2 } },
	{ id = "ve_dusk_2", name = "Lady", role = "Vessina Sangrata", place = "vessina.street", needs = "vessina.street", offset = { 0, 0, 0 }, outfit = "noble", race = "Vampire", barks = "vessina",
		look = { body = "Female", face = "Proud", skin = 2, brow = 1, hair = "CrownBraid", hairDye = 2 } },
	{ id = "se_hauler", name = "Dockhand", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/crane", offset = { 0, 0, 0 }, outfit = "wharf", race = "Aesir", barks = "sirens_end",
		look = { face = "Steady", skin = 1, brow = 2, hair = "LowTied", hairDye = 8, beard = "Full", beardDye = 8 } },
	{ id = "se_fishwife", name = "Fish seller", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_keeper", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { body = "Female", face = "Bright", skin = 6, brow = 1, hair = "SlickBack", hairDye = 2 } },
	{ id = "se_mender", name = "Net mender", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_front", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { face = "Weary", skin = 3, brow = 5, hair = "Balding", hairDye = 12, beard = "Full", beardDye = 12 } },
	{ id = "se_shipwright", name = "Shipwright", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/slip_door", offset = { 0, 0, 0 }, outfit = "labourer", race = "Dwarf", barks = "sirens_end",
		look = { face = "Keen", skin = 1, brow = 2, hair = "SlickBack", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "se_caller", name = "Old sailor", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/pier_end", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "sirens_end",
		look = { body = "Female", face = "Stern", skin = 4, brow = 5, hair = "LowBun", hairDye = 12 } },
	{ id = "se_child_1", name = "Child", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/play_1", offset = { 0, 0, 0 }, outfit = "child", barks = "sirens_end",
		look = { face = "Bright", skin = 6, brow = 1, hair = "Crew", hairDye = 2 } },
	{ id = "se_child_2", name = "Child", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/play_2", offset = { 0, 0, 0 }, outfit = "child", barks = "sirens_end",
		look = { face = "Bright", skin = 3, brow = 1, hair = "TwinBraids", hairDye = 8 } },
	{ id = "se_bearer_1", name = "Fish carrier", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_unload", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { face = "Weary", skin = 6, brow = 5, hair = "Crew", hairDye = 12, beard = "Boxed", beardDye = 12 } },
	{ id = "se_bearer_2", name = "Fish carrier", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { body = "Female", face = "Steady", skin = 5, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "se_docker_1", name = "Docker", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/barrel_stack_1", offset = { 0, 0, 0 }, outfit = "labourer", barks = "sirens_end",
		look = { face = "Steady", skin = 4, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "se_docker_2", name = "Docker", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/barrel_stack_2", offset = { 0, 0, 0 }, outfit = "labourer", race = "Vanir", barks = "sirens_end",
		look = { face = "Keen", skin = 2, brow = 2, hair = "LowTied", hairDye = 5 } },
	-- The fishing bay below the golden road: one family, an orange net float on a neck cord is their mark. Nobody of a quest.
	{ id = "bay_woman", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/rack_1", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "fishing_bay",
		look = { body = "Female", face = "Keen", skin = 6, brow = 1, hair = "CornrowTails", hairDye = 2 } },
	{ id = "bay_fisher", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/boat_2_side", offset = { 0, 0, 0 }, outfit = "wharf", barks = "fishing_bay",
		look = { face = "Steady", skin = 5, brow = 1, hair = "ShortLocs", hairDye = 2, beard = "Full", beardDye = 2 } },
	{ id = "bay_youth", name = "Fisher's child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/shore_look", offset = { 0, 0, 0 }, outfit = "villager", barks = "fishing_bay",
		look = { face = "Hooded", skin = 5, brow = 2, hair = "CurlyCrop", hairDye = 3 } },
	{ id = "bay_orc", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/boat_tarring", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "fishing_bay",
		look = { face = "Gentle", hair = "NapeTail", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "bay_mender", name = "Net mender", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/net_mender", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "fishing_bay",
		look = { body = "Female", face = "Gentle", skin = 2, brow = 4, hair = "SingleBraid", hairDye = 6 } },
	{ id = "bay_elder", name = "Elder", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/door_3", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "fishing_bay",
		look = { body = "Female", face = "Weary", skin = 6, brow = 5, hair = "BeadedElder", hairDye = 12 } },
	{ id = "bay_child_1", name = "Child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/crab_1", offset = { 0, 0, 0 }, outfit = "child", barks = "fishing_bay",
		look = { face = "Bright", skin = 5, brow = 4, hair = "AfroPuffs", hairDye = 6 } },
	{ id = "bay_child_2", name = "Child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/crab_2", offset = { 0, 0, 0 }, outfit = "child", race = "Orc", barks = "fishing_bay",
		look = { face = "Bright", hair = "Tousled", hairDye = 2 } },
	{ id = "br_drinker", name = "Drinker", role = "Brewham", place = "brewham.barley_mow", offset = { -5, 0, 2 }, outfit = "villager_b", barks = "brewham" },
	{ id = "br_maltster", name = "Maltster", role = "Brewham", place = "brewham.fenner_maltings", offset = { 5, 0, 3 }, outfit = "labourer", barks = "brewham", look = { wears = { "HopSprig" } } },
	{ id = "au_porter", name = "Porter", role = "Auramvale", place = "auramvale.river_wharves", offset = { -6, 0, 2 }, outfit = "wharf", race = "Orc", barks = "auramvale", look = { beard = "Horseshoe" } },
	{ id = "au_clerk", name = "Guild clerk", role = "Auramvale", place = "auramvale.guildhall", offset = { 6, 0, 2 }, outfit = "guild", race = "Tiefling", barks = "auramvale", look = { wears = { "RoseGlasses" } } },
	-- The coin road, in the walkable city: whoever trades there wears the Guild's band. Nobody of a quest.
	{ id = "au_bookmaker", name = "Bookmaker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_bets", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", race = "Dwarf", barks = "auramvale",
		look = { face = "Sly", skin = 1, brow = 5, hair = "LowTied", hairDye = 6, beard = "Handlebar", beardDye = 6 } },
	{ id = "au_baker", name = "Baker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_baker", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "auramvale",
		look = { body = "Female", face = "Bright", skin = 5, brow = 1, hair = "LowBun", hairDye = 2 } },
	{ id = "au_mapmaker", name = "Mapmaker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_mapmaker", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "scholar", race = "HighElf", barks = "auramvale",
		look = { face = "Gentle", skin = 6, brow = 2, hair = "LowTied", hairDye = 10, wears = { "Loupe" } } },
	{ id = "au_sweeper", name = "Sweeper", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/sweep", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "auramvale",
		look = { face = "Gentle", skin = 1, hair = "NapeTail", hairDye = 10 } },
	{ id = "au_cask_1", name = "Carrier", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_jars_south", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "labourer", barks = "auramvale",
		look = { body = "Female", face = "Steady", skin = 2, brow = 5, hair = "SingleBraid", hairDye = 6 } },
	{ id = "au_cask_2", name = "Carrier", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_copper_south", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "labourer", barks = "auramvale",
		look = { face = "Keen", skin = 6, brow = 1, hair = "ShortLocs", hairDye = 2, beard = "Circle", beardDye = 2 } },
	{ id = "au_trader", name = "Trader", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/bazaar_back", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "villager_c", race = "WoodElf", barks = "auramvale",
		look = { face = "Hooded", skin = 5, hair = "Pixie", hairDye = 11 } },
	{ id = "au_watch_1", name = "City watch", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/road_west", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", barks = "auramvale",
		look = { body = "Female", face = "Steady", skin = 2, brow = 4, hair = "SingleBraid", hairDye = 8 } },
	{ id = "au_watch_2", name = "City watch", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/fountain", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", barks = "auramvale",
		look = { face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "au_watch", name = "Guild watch", role = "Auramvale", place = "auramvale.guildhall", offset = { -6, 0, 5 }, outfit = "hired_blade", barks = "auramvale" },
	-- Sedgecombe: they stand together and talk, fall silent while a player is near, and carry on afterwards. No lines of their own.
	{ id = "sc_villager", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 6, 0, 2 }, face = -117, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 2, brow = 4, hair = "LowBun", hairDye = 9 } },
	{ id = "sc_villager_2", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 10, 0, 2 }, face = 117, outfit = "villager_b", act = "talk", hush = true,
		look = { face = "Gentle", skin = 5, brow = 4, hair = "Pixie", hairDye = 3 } },
	{ id = "sc_villager_3", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 8, 0, 5.5 }, face = 0, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 3, brow = 4, hair = "Crew", hairDye = 6, beard = "Full", beardDye = 6 } },
	{ id = "as_market", name = "Market woman", role = "Astorre", place = "astorre.lower_square", offset = { 7, 0, 3 }, outfit = "villager_b", barks = "astorre",
		look = { face = "Proud", skin = 3, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "as_terrace", name = "Householder", role = "Astorre, the terraces", place = "astorre.lower_square", offset = { -7, 0, 5 }, outfit = "labourer", race = "Dwarf", barks = "astorre",
		look = { face = "Stern", skin = 2, brow = 3, hair = "SlickBack", hairDye = 2, beard = "OnePlait", beardDye = 2 } },
	{ id = "as_student", name = "Student", role = "Astorre", place = "astorre.library", offset = { 6, 0, 3 }, outfit = "scholar", race = "Tiefling", barks = "astorre",
		look = { face = "Keen", skin = 1, brow = 1, hair = "Tousled", hairDye = 2 } },
	{ id = "ve_guard", name = "House guard", role = "Vessina Sangrata", place = "vessina.wine_gate", offset = { 6, 0, 0 }, outfit = "vessina_guard", race = "Vampire", barks = "vessina" },
	{ id = "ve_servant", name = "Servant", role = "Vessina Sangrata", place = "vessina.wine_gate", offset = { -6, 0, 2 }, outfit = "vessina_servant", barks = "vessina", look = { wears = { "DuskVeil" } } },
	{ id = "lu_guard", name = "Paladin of the Wall", role = "Lumengard", place = "lumengard.gate", offset = { 6, 0, 0 }, outfit = "wall_guard", barks = "lumengard", look = { wears = { "WallGuard" } } },
	{ id = "lu_guard_2", name = "Paladin of the Wall", role = "Lumengard", place = "lumengard.gate", offset = { -6, 0, 0 }, outfit = "wall_guard", race = "Aesir", barks = "lumengard", look = { beard = "Forked" } },
	{ id = "lu_cleric", name = "Cleric", role = "Lumengard", place = "lumengard.first_flame", offset = { 6, 0, 3 }, outfit = "asthopholean", barks = "lumengard" },
}

-- Quest objects: an invisible anchor with a prompt (the map draws the thing itself), or a rig (people to lead out).
--   node: a dialogue node in quest; doc: a document in quest, opened directly; effects: applied on use;
--   toast: an interface line shown on use; when: Condition to show it to a player; once: hidden after use.
export type Object = { id: string, name: string, prompt: string, quest: string, place: string, offset: { number }?,
	node: string?, doc: string?, effects: { any }?, toast: string?, when: { [string]: any }?, once: boolean?,
	rig: { outfit: string, race: string?, look: { [string]: any }? }? }
local objects: { Object } = {
	{ id = "joes_notice", name = "Notice", prompt = "Read", quest = "sealed_keep", place = "hearthholm.tavern",
		offset = { -3, 2, 0 }, node = "notice_door" },
	{ id = "lords_desk", name = "The lord's desk", prompt = "Search", quest = "sealed_keep", place = "hearthholm.mansion.desk",
		node = "mansion_box", when = { stageAtLeast = { quest = "sealed_keep", stage = "mansion" }, marked = "hearthholm.crypt_door" } },
	{ id = "crypt_door", name = "The grave house", prompt = "Look", quest = "sealed_keep", place = "hearthholm.crypt_door",
		node = "grave_house", when = { stageIs = { quest = "sealed_keep", stage = "mansion" }, marked = "hearthholm.crypt_door" } },
	{ id = "lord_bier", name = "The lord's pyre", prompt = "Look", quest = "sealed_keep", place = "hearthholm.graveyard",
		node = "lord_bier", when = { stageIs = { quest = "sealed_keep", stage = "mansion" }, notMarked = "hearthholm.crypt_door" } },
	{ id = "side_door", name = "The side door", prompt = "Unlock", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 0, 2, 0 },
		node = "side_door", when = { stageIs = { quest = "sealed_keep", stage = "household" }, notFlag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_1", name = "Old Marta", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { -7, 0, 0 },
		rig = { outfit = "villager_c", look = { skin = 2 } }, effects = { { setFlag = "household_1" } }, once = true,
		toast = "Marta knows her own name. You walk her to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	{ id = "survivor_2", name = "A boy", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { 0, 0, 6 },
		rig = { outfit = "child" }, effects = { { setFlag = "household_2" } }, once = true,
		toast = "He asks for his mother. That is a good sign. You walk him to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	{ id = "survivor_3", name = "A wounded guard", prompt = "Lead out", quest = "sealed_keep", place = "hearthholm.keep", offset = { 6.5, 0, -2 },
		rig = { outfit = "hired_blade" }, effects = { { setFlag = "household_3" } }, once = true,
		toast = "He is cold, and he complains about it. You help him to the door.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, marked = "hearthholm.crypt_door" } },
	-- the same three, when they come out at the side door
	{ id = "survivor_1_out", name = "Old Marta", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { -4, 0, 4 },
		rig = { outfit = "villager_c", look = { skin = 2 } }, effects = { { setFlag = "household_1" } }, once = true,
		toast = "Marta knows her own name. You send her across the green to Joe.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_2_out", name = "A boy", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 0, 0, 5 },
		rig = { outfit = "child" }, effects = { { setFlag = "household_2" } }, once = true,
		toast = "He asks for his mother. That is a good sign. You send him across the green to Joe.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "survivor_3_out", name = "A wounded guard", prompt = "Lead away", quest = "sealed_keep", place = "hearthholm.keep_side_door", offset = { 4, 0, 4 },
		rig = { outfit = "hired_blade" }, effects = { { setFlag = "household_3" } }, once = true,
		toast = "He is cold, and he complains about it. You help him to the nearest bench.",
		when = { stageIs = { quest = "sealed_keep", stage = "household" }, flag = "side_door_open", notMarked = "hearthholm.crypt_door" } },
	{ id = "waystation_song", name = "Chalked song", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { 4, 2, -2 }, doc = "tavern_song" },
	{ id = "waystation_lesson", name = "The first lesson", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { -4, 2, -2 }, doc = "first_lesson" },
	{ id = "works_notice", name = "Notice board", prompt = "Read", quest = "road_remembers", place = "gilded_path.works_sirens_end",
		offset = { 0, 2, -5 }, doc = "works_notice" },
	{ id = "tobin_letter", name = "Brother Tobin's letter", prompt = "Read", quest = "road_remembers", place = "gilded_path.waystation_fallowmere",
		offset = { 0, 2, -4 }, doc = "tobin_letter", when = { stageAtLeast = { quest = "road_remembers", stage = "letters" } } },
	{ id = "barley_mow_tracks", name = "Cart tracks", prompt = "Look", quest = "second_pour", place = "brewham.behind_barley_mow",
		node = "trail_barley", when = { stageIs = { quest = "second_pour", stage = "trail" } } },
	{ id = "brewham_song", name = "The Brewham song", prompt = "Read", quest = "second_pour", place = "brewham.barley_mow",
		offset = { -2, 2, -3 }, doc = "tavern_song", when = { flag = "brewham_friend" } },
	{ id = "fund_ledger", name = "Road fund ledger", prompt = "Read", quest = "second_pour", place = "brewham.barley_mow",
		offset = { 2, 1, -3 }, doc = "fund_ledger", when = { stageAtLeast = { quest = "second_pour", stage = "factor" } } },
	{ id = "fey_chalk", name = "Chalk on a door", prompt = "Look", quest = "thirty_names", place = "auramvale.fey_market",
		offset = { -6, 2, 0 }, node = "fey_signs", when = { stageAtLeast = { quest = "thirty_names", stage = "market" } } },
	{ id = "survey_card", name = "Survey card", prompt = "Read", quest = "quiet_village", place = "sedgecombe.tunnels.deep",
		offset = { -6, 0, 0 }, doc = "university_note", when = { stageAtLeast = { quest = "quiet_village", stage = "tunnels" } } },
	{ id = "toll_slip", name = "Toll slip", prompt = "Read", quest = "host_drinks_last", place = "vessina.river_scales",
		doc = "toll_slip", when = { stageAtLeast = { quest = "host_drinks_last", stage = "still" } } },
	{ id = "astorre_seam", name = "The seam", prompt = "Look", quest = "seam_not_mined", place = "astorre.seam",
		node = "seam_look", when = { stageIs = { quest = "seam_not_mined", stage = "survey" } } },
	{ id = "kairos_berth", name = "An empty berth", prompt = "Look", quest = "fog_parts", place = "auramvale.river_wharves",
		offset = { 10, 0, 6 }, node = "ferryman_berth", effects = { { startQuest = "fog_parts" } },
		when = { questDone = "eleventh_day", stageBefore = { quest = "fog_parts", stage = "fog" } } },
	{ id = "nebbiarno_door", name = "A black iron door", prompt = "Look", quest = "host_drinks_last", place = "vessina.nebbiarno_cellar",
		node = "nebbiarno_door", when = { stageIs = { quest = "host_drinks_last", stage = "chamber" } } },
}

-- Things the map puts in the world for as long as a part of the story lasts: the tag on them is their id, goneWhen = a
-- Condition; the player for whom it holds no longer sees them.
local scenery: { { id: string, goneWhen: { [string]: any } } } = {
	{ id = "HearthholmBedroll", goneWhen = FREED }, -- nobody sleeps on the green once the keep is open
	-- the lord's pyre burns from the moment this player has lit it until the village has its people back
	{ id = "HearthholmPyreFire", goneWhen = { any = { { stageBefore = { quest = "sealed_keep", stage = "household" } }, FREED } } },
}

return { places = places, spawns = spawns, extras = extras, scenery = scenery, objects = objects, peoples = peoples }
]=] },
	{ where = "server", name = "NpcService", known = { 83303167, 1691089434, 1841975605 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: puts the lore NPCs, townsfolk, quest objects and quest fights into the world. NPCs stand on their
--   people's body (RaceBodies) and are dressed like players (ArmorVisuals: drawn underarmour, armour, cloth).
--   Also runs the scene and foe checks, and the F2 admin hook ServerStorage.LoreAdmin.
-- Dependencies: LoreRegistry, LoreConditions, LoreCore, LoreConfig; RaceBodies, ArmorVisuals, EquipmentData;
--   QuestService, DialogueService; CombatServer's ServerStorage.SpawnDummy (quest foes); Workspace.ElysiumMap.Locations.
-- Public API: start(), spawnAt(id, position) -> Model? (admin), placePosition(placeId) -> Vector3?, activeFoes().
--   Tags: LoreNpc (attributes SpawnId, NpcName, NpcRole, Barks, Talks), LoreObject (ObjectId), LoreFoe (FoeId; WalksIn when it comes from afar).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Lore = game:GetService("ServerStorage"):WaitForChild("Lore")
local Config = require(Lore:WaitForChild("LoreConfig")) :: any
local Conditions = require(Lore:WaitForChild("LoreConditions")) :: any
local Core = require(Lore:WaitForChild("LoreCore")) :: any
local RaceBodies = require(ReplicatedStorage:WaitForChild("RaceBodies")) :: any
local ArmorVisuals = require(ReplicatedStorage:WaitForChild("ArmorVisuals")) :: any
local EquipmentData = require(ReplicatedStorage:WaitForChild("EquipmentData")) :: any
local Quests = require(ServerScriptService:WaitForChild("QuestService")) :: any
local Dialogue = require(ServerScriptService:WaitForChild("DialogueService")) :: any
local Life = require(ServerScriptService:WaitForChild("LifeService")) :: any
local Hair = require(Lore:WaitForChild("NpcHair")) :: any
local HairData = require(ReplicatedStorage:WaitForChild("HairData")) :: any

local N = {}
local CFG = Config.Npc
local WCFG = Config.World

local reg: any = nil
local folder: Folder
local placeCache: { [string]: Vector3 } = {}
local exactPlace: { [string]: boolean } = {} -- places the map marks itself, by place id
local posts: { [string]: CFrame } = {}
local built: { [string]: Model | BasePart } = {}

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

---------------------------------------------------------------------------------------------------------------------
-- Where things stand
---------------------------------------------------------------------------------------------------------------------
local function groundAt(pos: Vector3, exact: boolean?, rayUp: number?): Vector3
	local ignore: { Instance } = { folder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, rayUp or (exact and CFG.ExactRayUp) or CFG.GroundRayUp, 0), Vector3.new(0, -CFG.GroundRayDown, 0), groundParams)
	return hit and hit.Position or pos
end

local function anchorPosition(name: string): Vector3?
	local map = workspace:FindFirstChild("ElysiumMap")
	local loc = map and map:FindFirstChild("Locations")
	local m = loc and loc:FindFirstChild(name)
	if not m then
		return nil
	end
	if m:IsA("BasePart") then
		return m.Position
	end
	if m:IsA("Model") then
		return m:GetPivot().Position
	end
	return nil
end

-- Is the village still the one with the hill over its marker (Config.Npc.Interim)?
local function oldVillage(): boolean
	local map = workspace:FindFirstChild("ElysiumMap")
	local villages = map and map:FindFirstChild("RemakeVillages")
	local village = villages and villages:FindFirstChild(CFG.Interim.Village)
	return village ~= nil and village:FindFirstChild(CFG.Interim.Part) ~= nil
end

-- Which places the map marks itself: conditions `marked` / `notMarked` read it.
local function readMarks()
	local new = false
	for id in pairs(reg.places) do
		if not reg.marked[id] and anchorPosition(id) then
			reg.marked[id], new = true, true
		end
	end
	if new then
		for _, player in ipairs(Players:GetPlayers()) do
			Quests.push(player) -- what they see may change over with it
		end
	end
end

-- A place's position, cached once found: the marker named like the place id itself ("hearthholm.crypt") when the map
-- has one, else a town marker + offset. nil while the map has neither.
function N.placePosition(placeId: string): Vector3?
	if placeCache[placeId] then
		return placeCache[placeId]
	end
	local place = reg.places[placeId]
	if not place then
		return nil
	end
	local spot = anchorPosition(placeId)
	if spot then
		placeCache[placeId], exactPlace[placeId] = spot, true
		return spot
	end
	local spare = oldVillage() and CFG.Interim.Places[placeId]
	if spare then
		local pos = Vector3.new(spare[1], spare[2], spare[3])
		placeCache[placeId], exactPlace[placeId] = pos, true
		return pos
	end
	for _, name in ipairs(place.anchors) do
		local p = anchorPosition(name)
		if p then
			local o = place.offset
			local pos = p + Vector3.new(o[1], o[2], o[3])
			placeCache[placeId] = pos
			return pos
		end
	end
	return nil
end

-- A post stands an NPC on the bottom face of its part, facing the part's front. NpcId may be the spawn id ("smith")
-- or one word of the NPC's name ("brannock"), any case: the map names people, the data names roles.
local function addPost(part: Instance)
	local id = part:GetAttribute("NpcId")
	if type(id) == "string" and part:IsA("BasePart") then
		posts[string.lower(id)] = part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)
	end
end

local function readPosts()
	for _, part in ipairs(CollectionService:GetTagged(CFG.PostTag)) do
		addPost(part)
	end
end

local function postFor(id: string): CFrame?
	local s = reg and reg.spawns[id]
	if s and s.post == false then
		return nil
	end
	local direct = posts[string.lower(id)]
	if direct then
		return direct
	end
	for word in string.gmatch(string.lower(s and s.name or ""), "%a+") do
		if posts[word] then
			return posts[word]
		end
	end
	return nil
end

-- The CFrame an entry stands at: its NpcPost if the map has one, else place + offset on the ground.
local function standAt(id: string, placeId: string, offset: { number }, yaw: number?): CFrame?
	local post = postFor(id)
	if post then
		local nudge = oldVillage() and CFG.Interim.Nudge[id]
		local at = post.Position + (if nudge then Vector3.new(nudge[1], nudge[2], nudge[3]) else Vector3.zero)
		return post.Rotation + groundAt(at, true, CFG.PostRayUp)
	end
	local base = N.placePosition(placeId)
	if not base then
		return nil
	end
	local pos = groundAt(base + Vector3.new(offset[1], 0, offset[3]), exactPlace[placeId])
	return CFrame.new(pos + Vector3.new(0, offset[2], 0)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

-- Where townsfolk stand while daily life is switched off.
local function restAt(name: string): CFrame?
	local cf = Life.spot(name)
	return cf and cf.Rotation + groundAt(cf.Position, true) or nil
end

---------------------------------------------------------------------------------------------------------------------
-- Building a dressed rig
---------------------------------------------------------------------------------------------------------------------
local function hashOf(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483647
	end
	return h
end

local function equipmentFor(outfitId: string): any
	local eq = EquipmentData.newEquipment()
	for slotId in pairs(eq) do
		if slotId ~= "Ring1" then
			eq[slotId] = false
		end
	end
	local outfit = reg.outfits[outfitId] or {}
	for slot, itemId in pairs(outfit) do
		local def = EquipmentData.Items[itemId]
		if def and eq[slot] ~= nil then
			eq[slot] = { id = itemId }
		elseif not def then
			warn(string.format("NpcService: outfit %s names %s, which is not in EquipmentData (slot left empty)", outfitId, itemId))
		end
	end
	return eq
end

-- Dresses a body like a player, without the Ringbearer's ring: only players wear one, and ArmorVisuals always adds it.
local function dress(rig: Model, eq: any, look: any)
	ArmorVisuals.apply(rig, eq, look)
	local worn = rig:FindFirstChild(ArmorVisuals.CFG.ModelName)
	for _, name in ipairs({ "Ring1", "Ring1Gem" }) do
		local p = worn and worn:FindFirstChild(name)
		if p then
			p:Destroy()
		end
	end
end

local function quiet(hum: Humanoid)
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	pcall(function()
		(hum :: any).EvaluateStateMachine = false
	end)
end

-- The hair of an NPC: its own look.hair (a HairData style, false = bald), else one from its people's pool by its id.
local function hairStyleFor(id: string, race: string, look: any): string
	local named = look and look.hair
	if type(named) == "string" and HairData.isStyle(named) then
		return named
	end
	local pool = Hair.pools[race] or Hair.pools.default
	if named == false or #pool == 0 then
		return HairData.BALD
	end
	return pool[hashOf(id .. ":hair") % #pool + 1]
end

-- An NPC owns every face item its data names (players earn theirs).
local function npcLook(race: string, look: any): any
	local raw = table.clone(look or {})
	raw.earned = raw.wears
	return RaceBodies.cleanLook(race, raw, true)
end

local function rigFrom(desc: HumanoidDescription): (boolean, any)
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		ok, rig = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
	end
	return ok and rig ~= nil, rig
end

-- A creature's body on a rig: ReplicatedStorage.CreatureVisuals.attach(rig, id) hangs ReplicatedStorage.Creatures[id] on
-- it and shows the attribute KeeperState ("still" | "speaking" | "fighting" | "letting_go"). false while the place does
-- not have both: the caller then dresses the rig as before.
local function hasCreature(id: string?): boolean
	local creatures = ReplicatedStorage:FindFirstChild("Creatures")
	return id ~= nil and creatures ~= nil and creatures:FindFirstChild(id) ~= nil and ReplicatedStorage:FindFirstChild("CreatureVisuals") ~= nil
end

local function wearCreature(rig: Model, id: string?, state: string): boolean
	if not hasCreature(id) then
		return false
	end
	rig:SetAttribute("KeeperState", state)
	local ok, err = pcall(function()
		(require(ReplicatedStorage:FindFirstChild("CreatureVisuals") :: any) :: any).attach(rig, id)
	end)
	if not ok then
		rig:SetAttribute("KeeperState", nil)
		warn("NpcService: creature " .. tostring(id) .. " failed: " .. tostring(err))
	end
	return ok
end

-- Builds and dresses a standing rig. Yields (the body description loads). nil on failure.
local function buildRig(id: string, race: string, look: any, outfitId: string, creature: string?): Model?
	local clean = npcLook(race, look)
	if not (look and look.face) then
		clean.face = RaceBodies.rollFace(Random.new(hashOf(id)))
	end
	clean.hair = hairStyleFor(id, race, look)
	if not (look and look.brow) then
		-- hair follows the brows (HairData.MATCH_BROWS), so a varied brow colour varies the hair with it
		clean.brow = hashOf(id .. ":brow") % #RaceBodies.get(race).brows + 1
	end
	local ok, rig = rigFrom(RaceBodies.describe(race, clean, nil))
	if not ok then
		warn("NpcService: could not build " .. id .. ": " .. tostring(rig))
		return nil
	end
	rig:SetAttribute("NpcHair", clean.hair)
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		quiet(hum)
	end
	if not wearCreature(rig, creature, "still") then
		RaceBodies.decorate(rig, race, clean)
		local okDress, err = pcall(dress, rig, equipmentFor(outfitId), clean)
		if not okDress then
			warn("NpcService: dressing " .. id .. " failed: " .. tostring(err))
		end
	end
	rig.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return rig
end

local function placeRig(rig: Model, cf: CFrame)
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if root then
		root.Anchored = true
		rig.PrimaryPart = root
		local lift = (hum and hum.HipHeight or 2) + root.Size.Y / 2
		rig:PivotTo(cf + Vector3.new(0, lift, 0))
	else
		rig:PivotTo(cf)
	end
end

local function addPrompt(parent: Instance, action: string, objectText: string): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = objectText
	p.MaxActivationDistance = Config.Talk.PromptRange
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Config.Talk.Key
	p.Style = Enum.ProximityPromptStyle.Custom
	p.HoldDuration = 0
	p.Parent = parent
	return p
end

local function tagNpc(rig: Model, id: string, name: string, role: string, barks: string?, talks: boolean)
	rig.Name = name
	rig:SetAttribute("SpawnId", id)
	rig:SetAttribute("NpcName", name)
	rig:SetAttribute("NpcRole", role)
	rig:SetAttribute("Barks", barks)
	rig:SetAttribute("Talks", talks)
	CollectionService:AddTag(rig, "LoreNpc")
end

-- A talking lore NPC (a world spawn) at cf.
local function makeSpawn(id: string, cf: CFrame): Model?
	local s = reg.spawns[id]
	if not s then
		return nil
	end
	local rig = buildRig(id, s.race, s.look, s.outfit, s.creature)
	if not rig then
		return nil
	end
	tagNpc(rig, id, s.name, s.role, s.barks, true)
	placeRig(rig, cf)
	local root = rig.PrimaryPart
	if root then
		local prompt = addPrompt(root, "Talk", s.name)
		prompt.Triggered:Connect(function(player)
			Dialogue.talk(player, id, rig)
		end)
	end
	rig.Parent = folder
	return rig
end

local function makeExtra(e: any, cf: CFrame): Model?
	local rig = buildRig(e.id, e.race or "Human", e.look, e.outfit)
	if not rig then
		return nil
	end
	tagNpc(rig, e.id, e.name, e.role, e.barks, false)
	rig:SetAttribute("Act", e.act) -- what they do where they stand; a day plan (LifeData) wins
	rig:SetAttribute("Hush", e.hush)
	placeRig(rig, cf)
	rig.Parent = folder
	return rig
end

local function makeObject(o: any, cf: CFrame): Instance?
	local anchor: BasePart
	local holder: Instance
	if o.rig then
		local rig = buildRig(o.id, o.rig.race or "Human", o.rig.look, o.rig.outfit)
		if not rig then
			return nil
		end
		tagNpc(rig, o.id, o.name, "", nil, false)
		placeRig(rig, cf)
		anchor = rig.PrimaryPart :: BasePart
		holder = rig
	else
		local part = Instance.new("Part")
		part.Name = o.id
		part.Size = Vector3.new(1, 1, 1)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.CFrame = cf + Vector3.new(0, 1, 0)
		anchor = part
		holder = part
	end
	holder:SetAttribute("ObjectId", o.id)
	CollectionService:AddTag(holder, "LoreObject")
	local prompt = addPrompt(anchor, o.prompt, o.name)
	prompt.Triggered:Connect(function(player)
		Dialogue.useObject(player, o.id, anchor)
	end)
	holder.Parent = folder
	return holder
end

---------------------------------------------------------------------------------------------------------------------
-- Start-up queue: a few rigs per tick, retried while the map's markers stream in
---------------------------------------------------------------------------------------------------------------------
type Job = { id: string, tries: number, run: (CFrame) -> Instance?, place: string, offset: { number }, yaw: number?, needs: string?, rest: string?, city: string? }

local function jobs(): { Job }
	local list: { Job } = {}
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		table.insert(list, { id = id, tries = 0, place = s.place, offset = s.offset, yaw = s.face, run = function(cf)
			return makeSpawn(id, cf)
		end })
	end
	for _, e in ipairs(reg.extras) do
		local own = e.needs == nil or e.offset[1] ~= 0 or e.offset[3] ~= 0 or Life.planned(e.id)
		if not own and not e.rest then
			continue -- daily life is switched off: only its plan knows where they are
		end
		table.insert(list, { id = e.id, tries = 0, place = e.place, offset = e.offset, yaw = e.face, needs = e.needs, rest = not own and e.rest or nil, city = e.city, run = function(cf)
			return makeExtra(e, cf)
		end })
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		table.insert(list, { id = id, tries = 0, place = o.place, offset = o.offset or { 0, 0, 0 }, run = function(cf)
			return makeObject(o, cf)
		end })
	end
	return list
end

-- People of a walkable city come and go with its copy: without it they would stand in the empty sky, and nobody could see them.
local cityPeople: { [Instance]: string } = {}
local function withTheirCity()
	local live = workspace:FindFirstChild("LiveCities")
	for inst, city in pairs(cityPeople) do
		local there = live == nil or live:FindFirstChild(city) ~= nil
		if there ~= (inst.Parent ~= nil) then
			inst.Parent = there and folder or nil
		end
	end
end

local function runQueue(list: { Job })
	local waiting: { Job } = {}
	local made = 0
	for _, job in ipairs(list) do
		local ready = job.needs == nil or reg.marked[job.needs]
		local cf: CFrame? = nil
		if ready then
			cf = if job.rest then restAt(job.rest) else standAt(job.id, job.place, job.offset, job.yaw)
		end
		if cf then
			local inst = job.run(cf)
			if inst then
				built[job.id] = inst :: any
				if job.city then
					cityPeople[inst] = job.city
				end
			end
			made += 1
			if made % CFG.SpawnPerTick == 0 then
				task.wait(CFG.TickSeconds)
			end
		else
			job.tries += 1
			if job.tries <= CFG.RetryAnchorTimes then
				table.insert(waiting, job)
			elseif ready and #reg.places[job.place].anchors > 0 then -- places without a fallback simply wait for a later map
				warn(string.format("NpcService: no map marker for %s (place %s); placed by F2 only", job.id, job.place))
			end
		end
	end
	if #waiting > 0 then
		task.delay(CFG.RetryAnchorSeconds, runQueue, waiting)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Quest fights
---------------------------------------------------------------------------------------------------------------------
type Group = { def: any, models: { Model }, alive: number, lastSeen: number, eligible: { [Player]: boolean }, from: Vector3?, walkers: { [Model]: Walker } }
type Walker = { home: Vector3, last: Vector3, still: number } -- a foe on its way to its place
local groups: { [string]: Group } = {}

local function ctxFor(player: Player): any
	local st = Quests.state(player)
	return st and Core.context(Quests.registry(), st, Quests.race(player))
end

local function playerPos(player: Player): Vector3?
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return r and r.Position
end

local function credit(group: Group)
	local def = group.def
	local at = N.placePosition(def.place)
	for _, player in ipairs(Players:GetPlayers()) do
		local ctx = ctxFor(player)
		local pos = playerPos(player)
		local near = pos and (at and (pos - at).Magnitude <= WCFG.FoeCreditRange or group.from and (pos - group.from).Magnitude <= WCFG.FoeCreditRange)
		if ctx and near and Conditions.eval(def.when, ctx) then
			if def.onDefeat then
				Quests.apply(player, def.onDefeat, def.quest)
			end
			if def.play then
				Dialogue.play(player, def.quest, def.play)
			end
		end
	end
end

local function endGroup(id: string, won: boolean)
	local group = groups[id]
	if not group then
		return
	end
	groups[id] = nil
	if won then
		credit(group)
	else
		for _, m in ipairs(group.models) do
			if m.Parent then
				m:Destroy()
			end
		end
	end
	for player in pairs(group.eligible) do
		if player.Parent then
			Quests.push(player)
		end
	end
end

local function spawnGroup(id: string, at: Vector3, eligible: { [Player]: boolean }): boolean
	local def = reg.foes[id]
	local hook = ServerStorage:FindFirstChild("SpawnDummy") :: BindableFunction?
	if not hook then
		warn("NpcService: CombatServer has no SpawnDummy hook; quest foe " .. id .. " cannot fight")
		return false
	end
	local group: Group = { def = def, models = {}, alive = 0, lastSeen = os.clock(), eligible = eligible, from = def.from and N.placePosition(def.from), walkers = {} }
	groups[id] = group
	local count = def.count or 1
	-- SpawnDummy gives an unknown weapon a random one, so a creature's own weapon is asked for only once it exists
	local asCreature = hasCreature(def.creature)
	local weapon = def.weapon or WCFG.FoeWeapon
	if asCreature and def.creatureWeapon and (require(ReplicatedStorage:WaitForChild("WeaponData")) :: any)[def.creatureWeapon] then
		weapon = def.creatureWeapon
	end
	for i = 1, count do
		local a = (i - 1) / count * math.pi * 2
		local ring = Vector3.new(math.cos(a), 0, math.sin(a)) * (count > 1 and 4 or 0)
		local spot = groundAt(at + ring, exactPlace[def.place])
		local ok, model = pcall(function()
			return hook:Invoke(spot + Vector3.new(0, 3, 0), { mode = WCFG.FoeMode, weapon = weapon, respawn = false,
				knockdown = not asCreature, yields = asCreature or nil, hit = asCreature and WCFG.CreatureHit[def.creature] or nil })
		end)
		if ok and model then
			local m = model :: Model
			if group.from then
				-- CombatServer walks a fighter with no opponent back to the spot it was made for: made at its place and
				-- set down here, it comes walking in
				m:PivotTo(m:GetPivot().Rotation + groundAt(group.from + ring) + Vector3.new(0, 3, 0))
				m:SetAttribute("WalksIn", true) -- the clients let it come out of the haze (LoreClient)
				group.walkers[m] = { home = spot + Vector3.new(0, 3, 0), last = m:GetPivot().Position, still = 0 }
			end
			local look = npcLook(def.race or "Human", def.look)
			local creature = wearCreature(m, def.creature, "fighting")
			if not creature then
				pcall(RaceBodies.decorate, m, def.race or "Human", look)
				pcall(dress, m, equipmentFor(def.outfit), look)
			end
			m.Name = def.name
			m:SetAttribute("FoeId", id)
			CollectionService:AddTag(m, "LoreFoe")
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.DisplayName = def.name
				group.alive += 1
				local beaten = false
				local function fall()
					if beaten then
						return
					end
					beaten = true
					if creature then
						m:SetAttribute("KeeperState", "letting_go")
						task.delay(WCFG.CreatureLinger, m.Destroy, m)
					end
					group.alive -= 1
					if group.alive <= 0 and groups[id] == group then
						endGroup(id, true)
					end
				end
				hum.Died:Connect(fall)
				if asCreature then
					-- a creature is not killed: CombatServer takes it out of the fight at 1 health and marks it so
					m:GetAttributeChangedSignal("Yielded"):Connect(function()
						if m:GetAttribute("Yielded") then
							fall()
						end
					end)
				end
			end
			table.insert(group.models, m)
		end
	end
	if group.alive == 0 then
		groups[id] = nil
		return false
	end
	for player in pairs(eligible) do
		Quests.push(player) -- hides the peaceful twin (def.hides) for them
	end
	return true
end

-- Foes walking in go straight and can hang on a tree or a wall. One that stands still with nobody near is set down at
-- its place, so the fight can always be finished. Called at CheckHz.
local function helpWalkers(group: Group)
	for m, w in pairs(group.walkers) do
		local pos = m.Parent and m:GetPivot().Position
		if not pos or (pos - w.home).Magnitude <= WCFG.FoeArrived then
			group.walkers[m] = nil
			continue
		end
		local near = false
		for _, player in ipairs(Players:GetPlayers()) do
			local p = playerPos(player)
			near = near or p ~= nil and (p - pos).Magnitude <= WCFG.FoeStuckClear
		end
		w.still = if near or (pos - w.last).Magnitude > 2 then 0 else w.still + 1 / WCFG.CheckHz
		w.last = pos
		if w.still >= WCFG.FoeStuckSeconds then
			m:PivotTo(m:GetPivot().Rotation + w.home)
			group.walkers[m] = nil
		end
	end
end

-- Spawn ids the player must not see because a fight of theirs is on.
local function hiddenByFights(player: Player): { string }
	local out = {}
	for _, g in pairs(groups) do
		if g.def.hides and g.eligible[player] then
			table.insert(out, g.def.hides)
		end
	end
	return out
end

function N.activeFoes(): { string }
	local out = {}
	for id in pairs(groups) do
		table.insert(out, id)
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- The world check: scenes and foe triggers (CheckHz, one throttled Heartbeat; no shared Scheduler exists yet)
---------------------------------------------------------------------------------------------------------------------
local function check()
	readMarks()
	withTheirCity()
	Life.tick()
	local quest = Config.Quest
	local now = os.clock()
	local wanted: { [string]: { [Player]: boolean } } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local pos = playerPos(player)
		local st = Quests.state(player)
		if pos and st then
			local ctx = Core.context(Quests.registry(), st, Quests.race(player))
			if not Dialogue.busy(player) then
				for _, sc in ipairs(reg.scenes) do
					local flag = quest.SceneFlagPrefix .. sc.id
					local at = not st.f[flag] and N.placePosition(sc.place)
					if at and (pos - at).Magnitude <= (sc.radius or WCFG.SceneRadius) and Conditions.eval(sc.when, ctx) then
						Quests.setFlag(player, flag)
						Dialogue.play(player, sc.quest, sc.node)
						break
					end
				end
			end
			for _, id in ipairs(reg.foeOrder) do
				local def = reg.foes[id]
				local at = N.placePosition(def.place)
				if at and (pos - at).Magnitude <= WCFG.FoeTriggerRange and Conditions.eval(def.when, ctx) then
					wanted[id] = wanted[id] or {}
					wanted[id][player] = true
				end
			end
		end
	end
	for id, eligible in pairs(wanted) do
		local g = groups[id]
		if g then
			g.lastSeen = now
			for p in pairs(eligible) do
				if not g.eligible[p] then
					g.eligible[p] = true
					Quests.push(p)
				end
			end
		else
			local at = N.placePosition(reg.foes[id].place)
			if at then
				spawnGroup(id, at, eligible)
			end
		end
	end
	for id, g in pairs(groups) do
		helpWalkers(g)
		if not wanted[id] and now - g.lastSeen > WCFG.FoeDespawnSeconds then
			endGroup(id, false)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- F2 admin hook: ServerStorage.LoreAdmin:Invoke(op, player, args) -> { ok, msg }
---------------------------------------------------------------------------------------------------------------------
local function front(player: Player, dist: number): CFrame?
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not r then
		return nil
	end
	local look = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	local pos = groundAt(r.Position + look.Unit * dist)
	return CFrame.lookAt(pos, Vector3.new(r.Position.X, pos.Y, r.Position.Z))
end

local function markAdmin(inst: Instance, player: Player)
	CollectionService:AddTag(inst, "AdminSpawned")
	inst:SetAttribute("SpawnedBy", player.UserId)
end

function N.spawnAt(id: string, player: Player): (boolean, string)
	local cf = front(player, 8)
	if not cf then
		return false, "You have no character."
	end
	local inst: Instance? = nil
	if reg.spawns[id] then
		inst = makeSpawn(id, cf)
	elseif reg.objects[id] then
		inst = makeObject(reg.objects[id], cf)
	else
		for _, e in ipairs(reg.extras) do
			if e.id == id then
				inst = makeExtra(e, cf)
			end
		end
	end
	if not inst then
		return false, "Could not spawn " .. id .. " (see the output)."
	end
	markAdmin(inst, player)
	return true, "Spawned " .. ((inst :: any):GetAttribute("NpcName") or id) .. "."
end

local function adminFoe(player: Player, id: string): (boolean, string)
	if not reg.foes[id] then
		return false, "Unknown quest foe."
	end
	if groups[id] then
		endGroup(id, false)
	end
	local cf = front(player, 14)
	if not cf then
		return false, "You have no character."
	end
	local ok = spawnGroup(id, cf.Position, { [player] = true })
	if ok then
		for _, m in ipairs(groups[id].models) do
			markAdmin(m, player)
		end
	end
	return ok, ok and ("Spawned " .. reg.foes[id].name .. ". Beat it to test the reward (only counts if your quest is at that point).") or "Could not spawn it."
end

local function adminStage(player: Player, quest: string, how: string): (boolean, string)
	local q = reg.quests[quest]
	if not q then
		return false, "Unknown quest."
	end
	local msg = ""
	Quests.mutate(player, function(st, out)
		local cur = st.q[quest]
		local idx = cur and reg.order[quest][cur.s] or 0
		if how == "reset" then
			st.q[quest] = nil
			msg = q.title .. ": reset."
			return
		end
		if how == "done" then
			Core.setStage(reg, st, quest, q.stages[#q.stages].id, true, out)
			st.q[quest].d = true
			msg = q.title .. ": marked done."
			return
		end
		local to = math.clamp(idx + (how == "back" and -1 or 1), 1, #q.stages)
		Core.setStage(reg, st, quest, q.stages[to].id, true, out)
		msg = q.title .. ": " .. q.stages[to].title .. "."
	end)
	Quests.push(player)
	return true, msg
end

local function catalog(): any
	local quests, factions, foes, npcs = {}, {}, {}, {}
	for _, id in ipairs(reg.questOrder) do
		table.insert(quests, { id = id, title = reg.quests[id].title, region = reg.quests[id].region })
	end
	for _, id in ipairs(reg.factionOrder) do
		table.insert(factions, { id = id, name = reg.factions[id].name, bloc = reg.factions[id].bloc })
	end
	for _, id in ipairs(reg.foeOrder) do
		table.insert(foes, { id = id, name = reg.foes[id].name, quest = reg.foes[id].quest })
	end
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		table.insert(npcs, { id = id, name = s.name, desc = (s.role ~= "" and s.role or "Lore NPC") .. " · " .. tostring(s.quest) })
	end
	for _, e in ipairs(reg.extras) do
		table.insert(npcs, { id = e.id, name = e.name, desc = e.role .. " · townsfolk (barks only)" })
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		table.insert(npcs, { id = id, name = o.name, desc = "Quest object · " .. o.prompt .. " · " .. o.quest })
	end
	local feuds = {}
	for _, id in ipairs(reg.feudOrder) do
		local f = reg.feuds[id]
		table.insert(feuds, { id = id, title = f.title, faction = reg.factions[f.faction].name, marks = f.marks })
	end
	return { quests = quests, factions = factions, foes = foes, npcs = npcs, feuds = feuds }
end

local function admin(op: string, player: Player, args: any): any
	if op == "catalog" then
		return catalog()
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return { ok = false, msg = "No player." }
	end
	args = type(args) == "table" and args or {}
	if op == "spawn" then
		local ok, msg = N.spawnAt(tostring(args.id), player)
		return { ok = ok, msg = msg }
	elseif op == "foe" then
		local ok, msg = adminFoe(player, tostring(args.id))
		return { ok = ok, msg = msg }
	end
	if not Quests.state(player) then
		return { ok = false, msg = "Play a character first." }
	end
	if op == "stage" then
		local ok, msg = adminStage(player, tostring(args.quest), tostring(args.how))
		return { ok = ok, msg = msg }
	elseif op == "rep" then
		local f = reg.factions[tostring(args.faction)]
		local amount = math.clamp(math.floor(tonumber(args.amount) or 0), -10000, 10000)
		if not f or amount == 0 then
			return { ok = false, msg = "Pick a faction and an amount." }
		end
		Quests.mutate(player, function(st, out, race)
			Core.addRep(reg, st, f.id, amount, race, out)
		end)
		local race = Quests.race(player)
		local st = Quests.state(player)
		local t = Core.tier(reg, st, f.id, race)
		return { ok = true, msg = string.format("%s: %d (%s).", f.name, Core.points(reg, st, f.id, race), (reg.tiers[f.tiers] or {})[t] or "") }
	elseif op == "swear" then
		local ok, msg = false, ""
		Quests.mutate(player, function(st, out, race)
			ok, msg = Core.swear(reg, st, tostring(args.faction), race, os.time() + 10 ^ 7, out) -- admin: no cooldown
		end)
		return { ok = ok, msg = msg }
	elseif op == "feud" then
		local Feuds = require(ServerScriptService:WaitForChild("FeudService")) :: any
		return Feuds.admin(player, args)
	elseif op == "resetAll" then
		Quests.mutate(player, function(st)
			st.q, st.f, st.r, st.sw, st.pm, st.nf = {}, {}, {}, {}, { n = 0, t = 0, c = 0 }, 0
		end)
		Quests.push(player)
		return { ok = true, msg = "Your character's quests, flags and standing are cleared. Respawn to meet the Carriage again." }
	end
	return { ok = false, msg = "Unknown lore tool." }
end

---------------------------------------------------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------------------------------------------------
function N.start()
	reg = Quests.registry()
	folder = workspace:FindFirstChild(CFG.Folder) :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = CFG.Folder
		folder.Parent = workspace
	end
	readMarks()
	readPosts()
	CollectionService:GetInstanceAddedSignal(CFG.PostTag):Connect(addPost)
	Quests.extraHidden(hiddenByFights)

	local hook = ServerStorage:FindFirstChild("LoreAdmin") :: BindableFunction?
	if not hook then
		hook = Instance.new("BindableFunction")
		hook.Name = "LoreAdmin"
		hook.Parent = ServerStorage
	end
	(hook :: BindableFunction).OnInvoke = admin

	task.spawn(runQueue, jobs())
	Life.start({
		marked = function(id)
			return reg.marked[id] == true
		end,
		rig = function(id)
			local rig = built[id]
			return rig and rig:IsA("Model") and rig or nil
		end,
	})

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 1 / WCFG.CheckHz then
			acc = 0
			check()
		end
	end)
end

return N
]=] },
	{ where = "server", name = "LifeService", known = { 305208721, 386591393 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: the daily life of towns, server side: which town's plan runs, when people run from the rain, and where their
--   rigs stand (for talk prompts, streaming and players who arrive). Every client works out the same spot by itself
--   from the shared clock (ReplicatedStorage.Lore.LifePath) and draws the walking (LifeShow); no positions are sent for that.
-- Dependencies: ReplicatedStorage.Lore (LifePath, LifeData, LifeMaps, LoreUiConfig), WorldTime, WeatherData. NpcService builds the people.
-- Public API: start(hooks), tick() (NpcService calls it once a second): hooks = { marked = fn(placeId) -> boolean, rig = fn(npcId) -> Model? }; hold(model, on): a talk
--   keeps somebody where they are; planned(id): has a day plan; spot("town/spot") -> CFrame?. Tag LifeMover + attribute LifeId: a wagon or animal of the map that follows a plan.
--   Attributes it sets: rig LifeId, LifeHoldFrom, LifeHoldTo; ReplicatedStorage Life_<town>, LifeRainFrom, LifeRainTo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Lore")
local Path = require(Shared:WaitForChild("LifePath")) :: any
local Data = require(Shared:WaitForChild("LifeData")) :: any
local Maps = require(Shared:WaitForChild("LifeMaps")) :: any
local CFG = (require(Shared:WaitForChild("LoreUiConfig")) :: any).Life
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime")) :: any
local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData")) :: any

local S = {}

type Hooks = { marked: (string) -> boolean, rig: (string) -> Model? }
local hooks: Hooks? = nil
local movers: { [string]: any } = {}
local waitingTowns: { [string]: any } = {}
local placed: { [Model]: string } = {} -- where a rig was last put: spot and act, so a standing one is not touched again

local function clockAt(t: number): (number, number)
	local s = WorldTime.state(t)
	return s.cycle, s.pos
end

local function wet(name: any): boolean
	local w = WeatherData.States[name]
	return w ~= nil and w.Rain > 0
end

-- Rain is one stretch from the first shower to the last, also when it grows into a storm in between.
local function readRain()
	local to, start, len = ReplicatedStorage:GetAttribute("W_To"), ReplicatedStorage:GetAttribute("W_Start"), ReplicatedStorage:GetAttribute("W_Len")
	local from, stop = ReplicatedStorage:GetAttribute("LifeRainFrom"), ReplicatedStorage:GetAttribute("LifeRainTo")
	local falling = from ~= nil and stop == nil
	local at = (tonumber(start) or WorldTime.serverNow()) + (tonumber(len) or 0) * 0.5
	if wet(to) and not falling then
		ReplicatedStorage:SetAttribute("LifeRainFrom", at) -- first: an end before the start does not count
		ReplicatedStorage:SetAttribute("LifeRainTo", nil)
	elseif falling and not wet(to) then
		ReplicatedStorage:SetAttribute("LifeRainTo", at)
	end
end

local function rain(): any
	local from = ReplicatedStorage:GetAttribute("LifeRainFrom")
	local to = ReplicatedStorage:GetAttribute("LifeRainTo")
	return from and { from = from, to = if to and to >= from then to else nil } or nil
end

local function openTowns()
	for town, def in pairs(waitingTowns) do
		if (hooks :: Hooks).marked(def.needs) then
			waitingTowns[town] = nil
			local compiled = Path.compile(Path.graph(Maps[town]), def.people, { cycle = WorldTime.CycleSeconds, posFromClock = WorldTime.posFromClock }, Maps[town].graze)
			local problems = Path.problems(compiled)
			for _, msg in ipairs(problems) do
				warn("LifeService: " .. town .. ": " .. msg)
			end
			if #problems == 0 then -- a broken plan leaves everybody standing at their old place
				for id, m in pairs(compiled) do
					movers[id] = m
				end
				ReplicatedStorage:SetAttribute("Life_" .. town, true)
			end
		end
	end
end

local function near(p: Vector3): boolean
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character.PrimaryPart
		if root and (root.Position - p).Magnitude < CFG.ServerRange then
			return true
		end
	end
	return false
end

-- Height of a rig's pivot above its soles; wagons and animals have their pivot on the ground.
local function lift(model: Model): number
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hum and root and hum.HipHeight + root.Size.Y / 2 or 0
end

local function put(id: string, model: Model, now: number)
	local t = Path.held(now, model:GetAttribute("LifeHoldFrom"), model:GetAttribute("LifeHoldTo"))
	local w = Path.now(movers[id], t, clockAt, rain())
	local pos = Vector3.new(w.x, w.y, w.z)
	local key = w.spot .. "/" .. w.act
	if placed[model] == key and (not w.moving or not near(pos)) then
		return
	end
	placed[model] = key
	local talking = model:GetAttribute("LifeHoldFrom") ~= nil and model:GetAttribute("LifeHoldTo") == nil
	if talking then
		return -- DialogueService has turned them to the player
	end
	pos += Vector3.new(0, lift(model), 0)
	model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(w.dx, 0, w.dz)))
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("ProximityPrompt") then
			p.Enabled = not w.inside
		end
	end
end

function S.tick()
	if not hooks then
		return
	end
	debug.profilebegin("LifeService")
	openTowns()
	local now = WorldTime.serverNow()
	for id in pairs(movers) do
		local rig = (hooks :: Hooks).rig(id)
		if rig and rig.Parent then
			if not rig:GetAttribute("LifeId") then
				rig:SetAttribute("LifeId", id)
			end
			put(id, rig, now)
		end
	end
	for _, m in ipairs(CollectionService:GetTagged("LifeMover")) do
		local id = m:GetAttribute("LifeId")
		if id and movers[id] and m:IsA("Model") then
			put(id, m, now)
		end
	end
	debug.profileend()
end

function S.hold(model: Model, on: boolean)
	if not model:GetAttribute("LifeId") and not Data.standing[model:GetAttribute("SpawnId") or ""] then
		return
	end
	local now = WorldTime.serverNow()
	local from, to = model:GetAttribute("LifeHoldFrom"), model:GetAttribute("LifeHoldTo")
	if on and (from == nil or to ~= nil) then
		local at = Path.held(now, from, to)
		model:SetAttribute("LifeHoldTo", nil)
		model:SetAttribute("LifeHoldFrom", at)
	elseif not on and from ~= nil and to == nil then
		model:SetAttribute("LifeHoldTo", now)
		placed[model] = nil
	end
end

-- Does somebody have a day to walk (LifeData), in a town that is awake or still waits for its marker?
function S.planned(id: string): boolean
	for _, def in pairs(Data.towns) do
		if def.people[id] then
			return true
		end
	end
	return false
end

-- A spot of LifeMaps by "town/spot", on its floor and turned as the map says.
function S.spot(name: string): CFrame?
	local town, id = string.match(name, "^([%w_]+)/([%w_]+)$")
	for _, s in ipairs(town and Maps[town] and Maps[town].spots or {}) do
		if s.id == id then
			return CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, math.rad(s.yaw or 0), 0)
		end
	end
	return nil
end

function S.start(h: Hooks)
	for town, def in pairs(Data.towns) do
		if Maps[town] then
			waitingTowns[town] = def
		end
	end
	if next(waitingTowns) == nil then
		return
	end
	hooks = h
	readRain()
	ReplicatedStorage:GetAttributeChangedSignal("W_Start"):Connect(function()
		task.defer(readRain) -- the weather service writes its attributes one after the other
	end)
	CollectionService:GetInstanceRemovedSignal("LoreNpc"):Connect(function(m)
		placed[m :: Model] = nil
	end)
	CollectionService:GetInstanceRemovedSignal("LifeMover"):Connect(function(m)
		placed[m :: Model] = nil
	end)
end

return S
]=] },
	{ where = "client", name = "LoreClient", known = { 1085541293, 1913784745 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
-- Purpose: everything the player sees of the lore systems: the Dialogue panel, in-world documents, the journal
--   (quests and standing), notices, talk prompts, NPC nameplates, walk-past barks, and hiding NPCs and objects that
--   are not part of this player's story yet. It only shows; the server decides everything (LoreRemote).
-- Dependencies: ElysiumUI / ElysiumTheme (design system), ReplicatedStorage.Lore.LoreUiConfig, the server's
--   LoreRemote payloads (all story text comes from there), WorldTime (bark time of day), ReplicatedStorage W_To attribute (weather), Locomotion + WeaponAnims (NPC idles).
-- Public API: none (StarterPlayerScripts LocalScript). Test hook: _G.LoreUI = { journal = fn(open) }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Lore = ReplicatedStorage:WaitForChild("Lore")
local Config = require(Lore:WaitForChild("LoreUiConfig"))
local Life = require(Lore:WaitForChild("LifeShow"))
local remote = ReplicatedStorage:WaitForChild("LoreRemote")

local player = Players.LocalPlayer
local C = UI.Color
local S = UI.Space

local state = nil -- last "State" payload: { journal, hidden, gates }
local hiddenSet = {}

---------------------------------------------------------------------------------------------------------------------
-- Screens
---------------------------------------------------------------------------------------------------------------------
local hudRoot = UI.screen("LoreHUD", 20)
local menuRoot, menuGui = UI.screen("LoreMenus", 30)
menuGui.Enabled = false

---------------------------------------------------------------------------------------------------------------------
-- Dialogue panel: bottom centre, at most 620 wide, hud-plate, 1px rule, 2px wine top rule (design system Dialogue)
---------------------------------------------------------------------------------------------------------------------
local dialog = UI.panel({
	Name = "Dialogue", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -110),
	Size = UDim2.fromOffset(620, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = hudRoot,
}, { plate = true })
UI.topRule(dialog)
UI.padding(dialog, 14, 18)
UI.list(dialog, 0)
local who = UI.text("CardTitle", "", { LayoutOrder = 1, Parent = dialog })
local role = UI.text("Eyebrow", "", { LayoutOrder = 2, Parent = dialog })
local said = UI.text("Prose", "", {
	LayoutOrder = 3, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0),
	TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.25, Parent = dialog,
})
local replyBox = UI.new("Frame", {
	BackgroundTransparency = 1, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = dialog,
})
UI.padding(replyBox, 0)
UI.new("UIPadding", { PaddingTop = UDim.new(0, S.m), Parent = replyBox })
UI.list(replyBox, S.xs)

local replyButtons = {}
local current = nil -- the view on screen

local function choose(n)
	if not current then return end
	remote:FireServer("Pick", n)
end

local function clearReplies()
	for _, b in ipairs(replyButtons) do b:Destroy() end
	table.clear(replyButtons)
end

-- one reply row: its number, the line, and the tag after a spaced middle dot
local function replyRow(n, text, tag, onPick)
	local b = UI.new("TextButton", {
		AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
		Size = UDim2.new(1, 0, 0, 30), LayoutOrder = n, Parent = replyBox,
	})
	UI.keycap(tostring(n), { Position = UDim2.fromOffset(0, 5), Parent = b })
	local line = text
	if tag then line = text .. '  <font color="#' .. C.InkSoft:ToHex() .. '">· ' .. tag .. "</font>" end
	local label = UI.text("Prose", line, { Position = UDim2.fromOffset(30, 0), Size = UDim2.new(1, -30, 1, 0), Parent = b })
	local function hover(on) label.TextColor3 = on and C.Wine or C.Ink end
	b.MouseEnter:Connect(function() hover(true) end)
	b.MouseLeave:Connect(function() hover(false) end)
	b.SelectionGained:Connect(function() hover(true) end)
	b.SelectionLost:Connect(function() hover(false) end)
	b.Activated:Connect(onPick)
	UI.selectable(b)
	table.insert(replyButtons, b)
	return b
end

local function showView(v)
	current = v
	clearReplies()
	who.Text = v.self and "" or UI.styleText("CardTitle", v.who)
	who.Visible = not v.self
	role.Text = UI.styleText("Eyebrow", v.role or "")
	role.Visible = not v.self and v.role ~= nil and v.role ~= ""
	said.FontFace = v.self and UI.Font.BodyItalic or UI.Font.Body
	said.TextColor3 = v.self and C.InkSoft or C.Ink
	said.Text = v.text
	if v.continue then
		replyRow(1, v.last and Config.Talk.LeaveText or Config.Talk.ContinueText, nil, function() choose(0) end)
	else
		for i, r in ipairs(v.replies) do
			replyRow(i, r.text, r.tag, function() choose(i) end)
		end
	end
	if not dialog.Visible then
		dialog.Visible = true
		UI.setOverlay("Dialogue", true)
	end
	if UI.isGamepad() and replyButtons[1] then UI.select(replyButtons[1]) end
end

local function endView()
	current = nil
	clearReplies()
	dialog.Visible = false
	UI.setOverlay("Dialogue", false)
	if UI.isGamepad() then UI.clearSelection() end
end

---------------------------------------------------------------------------------------------------------------------
-- Documents: a Vellum sheet in the hand face (the world's voice)
---------------------------------------------------------------------------------------------------------------------
local V = UI.Vellum
local docSheet = UI.new("Frame", {
	Name = "Document", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47),
	Size = UDim2.fromOffset(520, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = V.Surface,
	BorderSizePixel = 0, Visible = false, Parent = hudRoot,
})
UI.stroke(docSheet, V.Rule)
UI.padding(docSheet, 26, 30)
UI.list(docSheet, S.m)
local docHead = UI.text("Eyebrow", "", { LayoutOrder = 1, TextColor3 = V.InkFaint, Parent = docSheet })
local docBody = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = docSheet })
UI.list(docBody, S.s)
local docFoot = UI.text("Signature", "", { LayoutOrder = 3, TextColor3 = V.InkSoft, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = docSheet })
local docClose = UI.button("Put it down", function() end, { LayoutOrder = 4, Size = UDim2.fromOffset(160, 34), Parent = docSheet })
local docQueue = {}

local function closeDoc()
	docSheet.Visible = false
	UI.setOverlay("LoreDocument", false)
	if #docQueue > 0 then
		local d = table.remove(docQueue, 1)
		task.defer(function() _G.__loreShowDoc(d) end)
	end
end
docClose.Activated:Connect(closeDoc)

local function showDoc(d)
	if docSheet.Visible then
		table.insert(docQueue, d)
		return
	end
	docHead.Text = UI.styleText("Eyebrow", d.head)
	for _, c in ipairs(docBody:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() end end
	for i, para in ipairs(d.body or {}) do
		UI.text("Document", para, {
			LayoutOrder = i, TextColor3 = V.Ink, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, 0), TextYAlignment = Enum.TextYAlignment.Top, Parent = docBody,
		})
	end
	docFoot.Text = d.foot or ""
	docFoot.Visible = d.foot ~= nil
	docSheet.Visible = true
	UI.setOverlay("LoreDocument", true)
	if UI.isGamepad() then UI.select(docClose) end
end
_G.__loreShowDoc = showDoc

---------------------------------------------------------------------------------------------------------------------
-- Notices (the one toast service)
---------------------------------------------------------------------------------------------------------------------
local function notice(n)
	local k = n.kind
	if k == "questStarted" then
		UI.toast("Quest", "New quest: " .. n.title, n.objective, "hope", 6)
	elseif k == "stage" then
		UI.toast("Quest", n.title .. ": " .. n.heading, n.objective, nil, 6)
	elseif k == "questDone" then
		UI.toast("Quest", "Quest complete", n.title, "hope", 6)
	elseif k == "rep" then
		local sign = n.delta > 0 and "+" or ""
		local detail = n.tierChanged and ("You are now " .. n.tierName .. ".") or (sign .. n.delta .. " standing")
		UI.toast("Standing", n.name, detail, n.delta < 0 and "warn" or nil, 4)
	elseif k == "sworn" then
		UI.toast("Oath", "Oath sworn", n.name, "hope", 5)
	elseif k == "gold" then
		UI.toast("Purse", (n.amount > 0 and "+" or "") .. n.amount .. " gold", nil, nil, 3)
	elseif k == "packFull" then
		UI.toast("Pack", "Your pack is full", tostring(n.count) .. " left behind: make room and ask again.", "warn", 5)
	elseif k == "text" then
		UI.toast("Notice", n.text, nil, n.ok == false and "warn" or nil, 4)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Journal: quests and standing (docked panel)
---------------------------------------------------------------------------------------------------------------------
local journal = UI.panel({ Name = "Journal", Size = UDim2.fromOffset(Config.Journal.Width, Config.Journal.Height), Parent = menuRoot })
local jDock = UI.dock(journal, "right", Config.Journal.Width, Config.Journal.Height)
journal.Visible = false
UI.padding(journal, 18, 22)
UI.text("WindowTitle", "Journal", { Size = UDim2.new(1, -40, 0, 28), Parent = journal })
local jClose = UI.button("Close", function() end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(80, 28), Parent = journal })
local tabRow = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 30), Parent = journal })
UI.list(tabRow, S.s, Enum.FillDirection.Horizontal)
local pages = {}
local function page(name)
	local p = UI.new("ScrollingFrame", {
		Name = name, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 80),
		Size = UDim2.new(1, 0, 1, -80), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.Rule, Visible = false, Parent = journal,
	})
	UI.list(p, S.s)
	pages[name] = p
	return p
end
local questsPage, standingPage, feudsPage = page("Quests"), page("Standing"), page("Feuds")
local tabButtons = {}
local function showPage(name)
	for n, p in pairs(pages) do p.Visible = n == name end
	for n, b in pairs(tabButtons) do
		b.BackgroundTransparency = n == name and 0 or 1
		b.Label.TextColor3 = n == name and C.OnWine or C.InkSoft
	end
end
for i, name in ipairs({ "Quests", "Standing", "Feuds" }) do
	local b = UI.button(name, function() showPage(name) end, { LayoutOrder = i, Size = UDim2.fromOffset(120, 28), Parent = tabRow })
	tabButtons[name] = b
end

local function clear(frame)
	for _, c in ipairs(frame:GetChildren()) do
		if not c:IsA("UIListLayout") then c:Destroy() end
	end
end

local function fillQuests(j)
	clear(questsPage)
	if #j.quests == 0 then
		UI.text("Lede", "Nothing yet. The road will find you.", { Parent = questsPage })
		return
	end
	local order = 0
	for pass = 1, 2 do -- open quests first, then the finished ones
		for _, q in ipairs(j.quests) do
			if (pass == 1) == (not q.done) then
				order += 1
				local card = UI.panel({ LayoutOrder = order, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = questsPage }, { raised = true })
				UI.padding(card, 12, 14)
				UI.list(card, 2)
				UI.text("Eyebrow", q.done and "Done" or "Open", { LayoutOrder = 1, Parent = card, TextColor3 = q.done and C.InkFaint or C.Gold })
				UI.text("CardTitle", q.title, { LayoutOrder = 2, Parent = card })
				if not q.done then
					UI.text("Prose", q.heading, { LayoutOrder = 3, Parent = card })
					UI.text("Small", q.objective, { LayoutOrder = 4, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
				end
				if #q.log > 0 then
					UI.text("Small", table.concat(q.log, "  ·  "), { LayoutOrder = 5, TextColor3 = C.InkFaint, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Parent = card })
				end
			end
		end
	end
end

local function fillStanding(j)
	clear(standingPage)
	local byBloc = {}
	for _, s in ipairs(j.standing) do
		byBloc[s.bloc] = byBloc[s.bloc] or {}
		table.insert(byBloc[s.bloc], s)
	end
	local order = 0
	for _, b in ipairs(j.blocs) do
		local rows = byBloc[b.id]
		if rows then
			order += 1
			UI.text("Eyebrow", b.name, { LayoutOrder = order, Parent = standingPage })
			for _, s in ipairs(rows) do
				order += 1
				local row = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = order, Size = UDim2.new(1, -6, 0, 46), Parent = standingPage })
				UI.text("Prose", s.name, { Size = UDim2.new(1, -120, 0, 22), Parent = row })
				UI.text("Small", s.tierName .. (s.sworn and "  ·  sworn" or ""), { Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -120, 0, 18), TextColor3 = s.sworn and C.Gold or C.InkSoft, Parent = row })
				local track = UI.new("Frame", { BackgroundColor3 = C.Surface2, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, -120, 0, 3), Parent = row })
				UI.new("Frame", { BackgroundColor3 = s.tier >= 4 and C.Verdigris or (s.tier <= 2 and C.Alarm or C.InkSoft), BorderSizePixel = 0, Size = UDim2.fromScale(s.progress, 1), Parent = track })
				if s.canSwear and not s.sworn then
					UI.button("Swear", function() remote:FireServer("Swear", s.id) end, {
						AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(100, 30), Parent = row,
					})
				end
			end
		end
	end
end

-- Feuds: faction PvP missions of the factions this character is sworn to (the server checks every mark)
local function fillFeuds(j)
	clear(feudsPage)
	local list = j.feuds or {}
	if #list == 0 then
		UI.text("Lede", "No feuds. Swear an oath to a faction (Standing) and its quarrels become yours.", { TextWrapped = true, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = feudsPage })
		return
	end
	UI.text("Small", "A mark is a player sworn to a rival faction, brought down by you. Never on the Gilded Path, never an unsworn traveller.",
		{ LayoutOrder = 0, TextColor3 = C.InkFaint, TextWrapped = true, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = feudsPage })
	for i, f in ipairs(list) do
		local card = UI.panel({ LayoutOrder = i, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = feudsPage }, { raised = true })
		UI.padding(card, 12, 14)
		UI.list(card, 2)
		UI.text("Eyebrow", f.giver .. "  ·  against " .. f.against, { LayoutOrder = 1, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), TextColor3 = f.active and C.Gold or C.InkSoft, Parent = card })
		UI.text("CardTitle", f.title, { LayoutOrder = 2, Parent = card })
		UI.text("Small", f.brief, { LayoutOrder = 3, TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), Parent = card })
		local status = f.active and string.format("Marks %d of %d", f.n, f.marks)
			or (f.waitMinutes > 0 and string.format("%d marks  ·  no work for %d minutes", f.marks, f.waitMinutes) or string.format("%d marks", f.marks))
		local foot = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 32), Parent = card })
		UI.text("HudValue", status, { Size = UDim2.new(1, -110, 1, 0), Parent = foot })
		if f.active then
			UI.button("Drop", function() remote:FireServer("DropFeud") end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(100, 30), Parent = foot })
		elseif f.canTake then
			UI.button("Take", function() remote:FireServer("Feud", f.id) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(100, 30), Parent = foot })
		end
	end
end

local journalOpen = false
local function setJournal(on)
	journalOpen = on
	UI.setOverlay("Journal", on)
	if on then
		menuGui.Enabled = true
		jDock.show()
	else
		jDock.hide()
		task.delay(UI.dur(UI.Motion.Panel), function()
			if not journalOpen then menuGui.Enabled = false end
		end)
	end
	if on and state then
		fillQuests(state.journal)
		fillStanding(state.journal)
		fillFeuds(state.journal)
		if not (pages.Quests.Visible or pages.Standing.Visible or pages.Feuds.Visible) then showPage("Quests") end
		if UI.isGamepad() then UI.select(tabButtons.Quests) end
	end
end
jClose.Activated:Connect(function() setJournal(false) end)
_G.LoreUI = { journal = setJournal }

-- touch (and gamepad pointer) entry: a small Journal button on the right edge
local jButton = UI.button("Journal", function() setJournal(not journalOpen) end, {
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -UI.Size.HudMargin, 0.42, 0), Size = UDim2.fromOffset(96, 32),
	Visible = UI.isTouch(), Parent = hudRoot,
})
UI.InputModeChanged:Connect(function() jButton.Visible = UI.isTouch() end)

---------------------------------------------------------------------------------------------------------------------
-- Hiding what is not part of this player's story yet
---------------------------------------------------------------------------------------------------------------------
local wasOn = setmetatable({}, { __mode = "k" }) -- fires and lights that were on when they were hidden
local function setShown(inst, shown)
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Fire") or d:IsA("Smoke") then
			if not shown and d.Enabled then
				wasOn[d], d.Enabled = true, false
			elseif shown and wasOn[d] then
				wasOn[d], d.Enabled = nil, true
			end
		elseif d:IsA("BasePart") then
			d.LocalTransparencyModifier = shown and 0 or 1
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = shown
		elseif d:IsA("BillboardGui") then
			d.Enabled = shown
		elseif d:IsA("Decal") then
			-- decals have no Enabled; the face shell's decals follow the local modifier
			d.LocalTransparencyModifier = shown and 0 or 1
		end
	end
	if inst:IsA("BasePart") then
		inst.LocalTransparencyModifier = shown and 0 or 1
		for _, p in ipairs(inst:GetChildren()) do
			if p:IsA("ProximityPrompt") then p.Enabled = shown end
		end
	end
end

local function idOf(inst)
	return inst:GetAttribute("SpawnId") or inst:GetAttribute("ObjectId")
end

local function refreshHidden()
	for _, tag in ipairs({ "LoreNpc", "LoreObject" }) do
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do
			local id = idOf(inst)
			if id then setShown(inst, not hiddenSet[id] and not Life.inside(inst)) end
		end
	end
	for _, tag in ipairs(Config.Life.StoryTags) do
		for _, inst in ipairs(CollectionService:GetTagged(tag)) do setShown(inst, not hiddenSet[tag]) end
	end
	Life.freed(hiddenSet[Config.Life.FreedTag] == true)
end

---------------------------------------------------------------------------------------------------------------------
-- Quest gates: the server says which of the map's gates (tag QuestGate, attribute GateId) this player may pass. The gate
-- swings open and stops blocking on this client only; for everybody else it stays shut.
---------------------------------------------------------------------------------------------------------------------
local openGates = {} -- [gate id] = true
local gateState = {} -- [instance] = { open, closed = CFrame, hinge = CFrame, angle = NumberValue, solid = { parts } }

local function gateParts(inst)
	local parts = {}
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("BasePart") then table.insert(parts, d) end
	end
	if inst:IsA("BasePart") then table.insert(parts, inst) end
	return parts
end

local function gateRecord(inst)
	local g = gateState[inst]
	if g then return g end
	local cf, size
	if inst:IsA("Model") then cf, size = inst:GetBoundingBox() else cf, size = inst.CFrame, inst.Size end
	-- the hinge stands at one end of the gate's wider side
	local out = size.X >= size.Z and Vector3.new(-size.X / 2, 0, 0) or Vector3.new(0, 0, -size.Z / 2)
	g = { open = false, closed = inst:GetPivot(), hinge = cf * CFrame.new(out), angle = Instance.new("NumberValue"), solid = {} }
	g.angle.Changed:Connect(function(degrees)
		inst:PivotTo(g.hinge * CFrame.Angles(0, math.rad(degrees), 0) * g.hinge:Inverse() * g.closed)
	end)
	gateState[inst] = g
	return g
end

local function setGate(inst, open, atOnce)
	local g = gateRecord(inst)
	if g.open == open then return end
	g.open = open
	if open then
		for _, p in ipairs(gateParts(inst)) do
			if p.CanCollide then
				table.insert(g.solid, p)
				p.CanCollide = false
			end
		end
	else
		for _, p in ipairs(g.solid) do p.CanCollide = true end
		g.solid = {}
	end
	local degrees = open and Config.Gate.SwingDegrees or 0
	if atOnce then g.angle.Value = degrees else UI.tween(g.angle, Config.Gate.SwingSeconds, { Value = degrees }) end
end

local function refreshGates()
	for _, inst in ipairs(CollectionService:GetTagged("QuestGate")) do
		setGate(inst, openGates[inst:GetAttribute("GateId") or ""] == true)
	end
end
CollectionService:GetInstanceAddedSignal("QuestGate"):Connect(function(inst)
	if openGates[inst:GetAttribute("GateId") or ""] then
		task.defer(setGate, inst, true, true) -- it streamed in after it was unlocked
	end
end)
CollectionService:GetInstanceRemovedSignal("QuestGate"):Connect(function(inst)
	local g = gateState[inst]
	if g then
		-- shut it again first: the same instance can stream back in, and its closed pose is read then
		setGate(inst, false, true)
		inst:PivotTo(g.closed)
		g.angle:Destroy()
		gateState[inst] = nil
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Foes that walk in from afar (attribute WalksIn) come into sight gradually: their start can be seen from their goal.
---------------------------------------------------------------------------------------------------------------------
local function fadeIn(model)
	if not model:GetAttribute("WalksIn") then return end
	local shown = Instance.new("NumberValue")
	local parts = {}
	local function add(d)
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(parts, d)
			d.LocalTransparencyModifier = 1 - shown.Value
		end
	end
	for _, d in ipairs(model:GetDescendants()) do add(d) end
	local late = model.DescendantAdded:Connect(add) -- armour and hair can arrive after the body
	shown.Changed:Connect(function(v)
		for _, p in ipairs(parts) do p.LocalTransparencyModifier = 1 - v end
	end)
	UI.tween(shown, Config.WalkIn.FadeSeconds, { Value = 1 })
	task.delay(Config.WalkIn.FadeSeconds + 0.2, function()
		late:Disconnect()
		for _, p in ipairs(parts) do p.LocalTransparencyModifier = 0 end
		shown:Destroy()
	end)
end
CollectionService:GetInstanceAddedSignal("LoreFoe"):Connect(fadeIn)

---------------------------------------------------------------------------------------------------------------------
-- Nameplates and talk prompts (world labels; the engine culls them by MaxDistance)
---------------------------------------------------------------------------------------------------------------------
local function nameplate(model)
	local head = model:FindFirstChild("ElysiumHeadShell") or model:FindFirstChild("Head")
	if not head or model:FindFirstChild("LoreNameplate", true) then return end
	local bb = UI.new("BillboardGui", {
		Name = "LoreNameplate", Adornee = head, Size = UDim2.fromOffset(220, 40), StudsOffsetWorldSpace = Vector3.new(0, 2.1, 0),
		MaxDistance = Config.Npc.NameplateRange, AlwaysOnTop = false, LightInfluence = 0, Parent = head,
	})
	local n = UI.text("CardTitle", model:GetAttribute("NpcName") or model.Name, { Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Center, Parent = bb })
	UI.worldLabel(n, "CardTitle")
	local r = model:GetAttribute("NpcRole")
	if r and r ~= "" then
		local rl = UI.text("Flag", r, { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, Parent = bb })
		UI.worldLabel(rl, "Flag")
	end
	if hiddenSet[idOf(model) or ""] then bb.Enabled = false end
end

local function onNpc(model)
	if model:GetAttribute("Talks") then nameplate(model) end
	local id = idOf(model)
	if id and hiddenSet[id] or Life.inside(model) then setShown(model, false) end
end
-- somebody going indoors or coming out fades over a moment
Life.start(function(model, visible)
	if hiddenSet[idOf(model) or ""] then return end
	local shown = Instance.new("NumberValue")
	setShown(model, true)
	local parts = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then table.insert(parts, d) end
	end
	shown.Value = visible and 0 or 1
	local function paint(v) for _, p in ipairs(parts) do p.LocalTransparencyModifier = 1 - v end end
	paint(shown.Value)
	shown.Changed:Connect(paint)
	UI.tween(shown, Config.WalkIn.FadeSeconds, { Value = visible and 1 or 0 })
	task.delay(Config.WalkIn.FadeSeconds + 0.1, function()
		shown:Destroy()
		if model.Parent then setShown(model, not Life.inside(model) and not hiddenSet[idOf(model) or ""]) end
	end)
end)
CollectionService:GetInstanceAddedSignal("LoreNpc"):Connect(function(m) task.defer(onNpc, m) end)
for _, m in ipairs(CollectionService:GetTagged("LoreNpc")) do task.defer(onNpc, m) end
CollectionService:GetInstanceAddedSignal("LoreObject"):Connect(function(o)
	local id = idOf(o)
	if id and hiddenSet[id] then task.defer(setShown, o, false) end
end)

for _, tag in ipairs(Config.Life.StoryTags) do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(o)
		if hiddenSet[tag] then task.defer(setShown, o, false) end
	end)
end

-- custom ProximityPrompt look: key cap + action · object, in the interface voice
local promptGuis = {}
ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom or not prompt.Parent then return end
	local bb = UI.new("BillboardGui", {
		Name = "LorePrompt", Adornee = prompt.Parent, AlwaysOnTop = true, Size = UDim2.fromOffset(240, 34),
		StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0), LightInfluence = 0, Parent = player:WaitForChild("PlayerGui"),
	})
	local plate = UI.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Parent = bb }, { plate = true })
	UI.padding(plate, 0, 8)
	UI.list(plate, 6, Enum.FillDirection.Horizontal, nil, Enum.VerticalAlignment.Center)
	local key = inputType == Enum.ProximityPromptInputType.Gamepad and "X" or (inputType == Enum.ProximityPromptInputType.Touch and "Tap" or "E")
	UI.keycap(key, { LayoutOrder = 1, Parent = plate })
	UI.text("HudValue", prompt.ActionText .. "  ·  " .. prompt.ObjectText, { LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), Parent = plate })
	if inputType == Enum.ProximityPromptInputType.Touch then
		local tap = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), Parent = bb })
		bb.Active = true
		tap.Activated:Connect(function()
			prompt:InputHoldBegin()
			prompt:InputHoldEnd()
		end)
	end
	promptGuis[prompt] = bb
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	local bb = promptGuis[prompt]
	if bb then
		bb:Destroy()
		promptGuis[prompt] = nil
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Walk-past barks: the nearest talking-or-not NPC with a bark place says one line now and then (client only)
---------------------------------------------------------------------------------------------------------------------
local BC = Config.Barks
local spokenAt = {} -- [model] = os.clock()
local barkLines = {} -- [place] = { { text, time?, weather? } }: "Barks" payload, only lines this character may hear now
local usedLines = {} -- [text] = true (no repeats in a session; reset when a place runs out)
local lastBark = 0

local function timeOfDay()
	local ok, WorldTime = pcall(function() return require(ReplicatedStorage:FindFirstChild("WorldTime")) end)
	if not ok or not WorldTime then return nil end
	local h = WorldTime.clock()
	if h >= BC.DawnHours[1] and h < BC.DawnHours[2] then return "dawn" end
	if h >= BC.DuskHours[1] and h < BC.DuskHours[2] then return "dusk" end
	if h >= BC.NightFrom or h < BC.DawnHours[1] then return "night" end
	return "day"
end

local function weatherIs(word)
	local w = string.lower(tostring(ReplicatedStorage:GetAttribute("W_To") or ""))
	return string.find(w, word, 1, true) ~= nil
end

local function pickLine(place)
	local list = barkLines[place]
	if not list then return nil end
	local tod = timeOfDay()
	local options = {}
	for _, b in ipairs(list) do
		local ok = not usedLines[b.text] and (b.time == nil or b.time == tod) and (b.weather == nil or weatherIs(b.weather))
		if ok then table.insert(options, b.text) end
	end
	if #options == 0 then
		for _, b in ipairs(list) do usedLines[b.text] = nil end -- the place has run out: cycle again
		return nil
	end
	return options[math.random(1, #options)]
end

local function bubble(model, text)
	local head = model:FindFirstChild("ElysiumHeadShell") or model:FindFirstChild("Head")
	if not head then return end
	local bb = UI.new("BillboardGui", {
		Name = "LoreBark", Adornee = head, Size = UDim2.fromOffset(300, 30), StudsOffsetWorldSpace = Vector3.new(0, 3.3, 0),
		MaxDistance = BC.Range * 3, LightInfluence = 0, Parent = head,
	})
	local l = UI.text("Lede", text, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Parent = bb })
	UI.worldLabel(l, "Lede")
	l.TextTransparency = 1
	UI.tween(l, UI.Motion.Panel, { TextTransparency = 0 })
	task.delay(BC.ShowSeconds, function()
		if bb.Parent then
			UI.tween(l, UI.Motion.Panel, { TextTransparency = 1 })
			task.delay(UI.Motion.Panel, function() bb:Destroy() end)
		end
	end)
end

local function barkTick()
	if current or not state then return end
	local now = os.clock()
	if now - lastBark < BC.GlobalGap then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local best, bestD = nil, BC.Range
	for _, m in ipairs(CollectionService:GetTagged("LoreNpc")) do
		local place = m:GetAttribute("Barks")
		local pp = place and m.PrimaryPart or (place and m:FindFirstChild("HumanoidRootPart"))
		if pp and not hiddenSet[idOf(m) or ""] and not Life.inside(m) and now - (spokenAt[m] or -1e9) > BC.PerNpcGap then
			local d = (pp.Position - root.Position).Magnitude
			if d < bestD then best, bestD = m, d end
		end
	end
	if not best then return end
	local text = pickLine(best:GetAttribute("Barks"))
	if not text then return end
	usedLines[text] = true
	spokenAt[best] = now
	lastBark = now
	bubble(best, text)
	Life.greet(best)
end
CollectionService:GetInstanceRemovedSignal("LoreNpc"):Connect(function(m) spokenAt[m] = nil end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc >= 1 / BC.CheckHz then
		acc = 0
		barkTick()
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Idles: the nearest NPCs breathe, shift their weight and look about (the same movement layer that players stand in;
-- CombatClient only poses fighters and players, so lore NPCs were statues). Pose is local to this client.
---------------------------------------------------------------------------------------------------------------------
local IC = Config.Idle
local okLoco, LOCO = pcall(function() return require(ReplicatedStorage:WaitForChild("Locomotion", 10)) end)
local okAnim, ANIM = pcall(function() return require(ReplicatedStorage:WaitForChild("WeaponAnims", 10)) end)
local idleOn = okLoco and okAnim and LOCO ~= nil and ANIM ~= nil
local idleRigs = {} -- [model] = { joints, loco, root, opts } for the posed set only
local idleRefresh = 0

local function stopIdle(m)
	local r = idleRigs[m]
	if not r then return end
	idleRigs[m] = nil
	for _, joint in pairs(r.joints) do
		if joint.Parent then joint.Transform = CFrame.identity end
	end
end

local function startIdle(m, root)
	local r = { joints = {}, loco = LOCO.new(), root = root, opts = { armed = "none" } }
	for key, j in pairs(ANIM.Joints) do
		local part = m:FindFirstChild(j[1])
		local joint = part and part:FindFirstChild(j[2])
		if joint and joint:IsA("Motor6D") then r.joints[key] = joint end
	end
	-- each NPC starts at its own point of the breathing and look cycles, so a crowd never moves in step
	r.loco.time = (#(m:GetAttribute("SpawnId") or m.Name) * 7.31 + root.Position.X * 0.37) % 60
	idleRigs[m] = r
end

local function refreshIdle()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye = cam.CFrame.Position
	local near = {}
	for _, m in ipairs(CollectionService:GetTagged("LoreNpc")) do
		local root = m:FindFirstChild("HumanoidRootPart")
		-- fighters (a Weapon attribute) belong to CombatClient
		if root and m.Parent and not hiddenSet[idOf(m) or ""] and not Life.inside(m) and m:GetAttribute("Weapon") == nil then
			local d = (root.Position - eye).Magnitude
			if d < (Life.low(m) and IC.LowRange or IC.Range) then table.insert(near, { m = m, root = root, d = d }) end
		end
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	local keep = {}
	for i = 1, math.min(#near, IC.Max) do
		local e = near[i]
		keep[e.m] = true
		if not idleRigs[e.m] then startIdle(e.m, e.root) end
	end
	for m in pairs(idleRigs) do
		if not keep[m] then stopIdle(m) end
	end
end

if idleOn then
	CollectionService:GetInstanceRemovedSignal("LoreNpc"):Connect(function(m) idleRigs[m] = nil end)
	RunService.Heartbeat:Connect(function(dt)
		idleRefresh += dt
		if idleRefresh >= IC.RefreshSeconds then
			idleRefresh = 0
			refreshIdle()
		end
	end)
	RunService.PreSimulation:Connect(function(dt)
		for m, r in pairs(idleRigs) do
			if not r.root.Parent then
				idleRigs[m] = nil
				continue
			end
			local pose, drop = LOCO.update(r.loco, dt, Life.body(m) or r.root, true, r.opts)
			drop = Life.pose(m, pose, drop, dt, r.loco.phase)
			for key, joint in pairs(r.joints) do
				local a = pose[key]
				local cf = a and ANIM.toJoint(joint, a) or CFrame.identity
				if key == "R" and drop and drop ~= 0 then cf = ANIM.offset(joint, Vector3.new(0, -drop, 0)) * cf end
				joint.Transform = cf
			end
		end
	end)
else
	warn("LoreClient: Locomotion or WeaponAnims missing; NPCs stand without idles")
end

---------------------------------------------------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------------------------------------------------
local NUMBER_KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 }
UserInputService.InputBegan:Connect(function(input, processed)
	if docSheet.Visible and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
		closeDoc()
		return
	end
	if current then
		local n = NUMBER_KEYS[input.KeyCode]
		if n then
			if current.continue then
				if n == 1 then choose(0) end
			elseif current.replies[n] then
				choose(n)
			end
			return
		end
		if current.continue and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return) then
			choose(0)
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			remote:FireServer("Close")
			return
		end
	end
	if UserInputService:GetFocusedTextBox() then return end
	-- the journal key is checked before `processed`: the default camera claims O (zoom out), which marks it processed
	if UI.keyIs(input, Config.Journal.Letter) or (Config.Journal.GamepadKey and input.KeyCode == Config.Journal.GamepadKey) then
		setJournal(not journalOpen)
		return
	end
	-- B closes the journal on a pad (it is opened from the pause menu: Menu, then Journal)
	if journalOpen and input.KeyCode == Enum.KeyCode.ButtonB then
		setJournal(false)
		return
	end
	if processed then return end
	if journalOpen and input.KeyCode == Enum.KeyCode.Escape then
		setJournal(false)
	end
end)

---------------------------------------------------------------------------------------------------------------------
-- Server messages
---------------------------------------------------------------------------------------------------------------------
remote.OnClientEvent:Connect(function(kind, data)
	if kind == "Show" then
		showView(data)
	elseif kind == "End" then
		endView()
	elseif kind == "Doc" then
		showDoc(data)
	elseif kind == "Notice" then
		notice(data)
	elseif kind == "Barks" then
		barkLines = data
	elseif kind == "State" then
		state = data
		hiddenSet = {}
		for _, id in ipairs(data.hidden or {}) do hiddenSet[id] = true end
		refreshHidden()
		openGates = {}
		for _, id in ipairs(data.gates or {}) do openGates[id] = true end
		refreshGates()
		if journalOpen then
			fillQuests(data.journal)
			fillStanding(data.journal)
			fillFeuds(data.journal)
		end
	end
end)
remote:FireServer("Hello")
]=] },
	{ where = "shared", name = "LoreUiConfig", known = { 388919452, 930061355, 1349937439, 1561296236, 1648418978, 2142289613 }, awake = [=[
LookRange = 12, LookDegrees]=], asleep = [=[
LookRange = 0, LookDegrees]=],
		text = [=[
--!strict
-- Purpose: the numbers LoreClient needs: dialogue buttons, nameplates, walk-past barks, idles, journal.
-- Dependencies: none. Copied to every player: nothing here (or in this folder) may tell a story secret.
-- Public API: returns the config table. LoreClient reads it; nothing writes it at run time.

local C = {}

C.Talk = {
	ContinueText = "Continue",
	LeaveText = "Leave",
}

C.Npc = {
	NameplateRange = 28, -- studs: name and role shown above the head within this distance
}

-- Walk-past barks (client) ----------------------------------------------------------------------------------------
C.Idle = {
	-- NPC idles reuse the movement layer (ReplicatedStorage.Locomotion: breathing, weight shifts, a wandering look)
	Range = 90, -- studs from the camera: no NPC is posed beyond this
	LowRange = 180, -- but one that sits or kneels keeps its pose this far, or it would stand in its bench
	Max = 16, -- at most this many NPCs posed at once (the nearest)
	RefreshSeconds = 0.5, -- how often the nearest set is picked again (a throttled Heartbeat; no Scheduler exists)
}

-- Daily life of towns (LifeShow on the client, LifeService on the server)
C.Life = {
	Range = 130, -- studs from the camera: people in here move every frame and stand on the real ground
	FarRange = 420, -- up to here they move in coarse steps, beyond it not at all
	FarSeconds = 0.2,
	ServerRange = 450, -- the server moves a walking rig along only while a player is this close
	GroundSeconds = 0.2, -- how often a near walker looks for the ground under it
	ActFade = 2.2, -- per second: how fast one act turns into the next
	SeatHeight = 1.4, -- studs, for a spot that names no seat of its own
	ThighHalf = 0.5,
	LookRange = 12, LookDegrees = 50, -- they look at a player this close, turning the head this far
	HushRange = 18, HushEnd = 26, -- people marked Hush stop talking inside the first, and start again outside the second
	GreetSeconds = 2.4,
	StepAside = 2.6, StepAsideSpeed = 18, StepAsideRange = 26, StepAsideWidth = 5, -- faster than a running player: riders
	NodSeconds = 0.9, NodDegrees = 15, -- a nod in passing: the head dips once
	NodRange = 9, NodAgain = 25, -- studs between two who pass, and seconds before the same one nods again
	NodTurn = 1.7, -- seconds the head stays turned to the one they nodded at
	LookUpSeconds = 3.2, LookUpAgain = 14, -- bent over their work they look up when a player comes near, then carry on
	StoryTags = { "HearthholmBedroll", "HearthholmPyreFire" }, -- things of the map that go when this player's story says so (NpcWorld scenery)
	FreedTag = "HearthholmBedroll", -- once this one is gone, the people of the keep are home and their chimneys smoke
	BurstRange = 70, -- studs from the camera for sparks and straw
	HaulRange = 230, -- studs from the camera for a net on its rope (LifeData haul); inside Range it moves every frame
	HaulStroke = 0.28, HaulTrack = 5, HaulFish = { 0, 2, 3, 4 }, -- studs the net gives and comes with every pull; pieces of wet track; fish that leap, by quality level
	ShopHours = { 6, 19.5 }, KeeperHours = { 6.3, 19.8 }, ShutterSeconds = 5, -- shutters of a street (LifeFx.shutters): the sun opens them all
	Bursts = { -- Count and Rate go by quality level 0 to 3
		sparks = { Count = { 2, 5, 9, 14 }, Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = Color3.fromRGB(255, 226, 150), ColorEnd = Color3.fromRGB(255, 120, 40),
			Size = 0.16, SizeEnd = 0.02, Clear = 0, Life = { 0.25, 0.6 }, Speed = { 7, 14 }, Spread = 65, Pull = Vector3.new(0, -38, 0), Light = 1 },
		straw = { Count = { 1, 2, 4, 6 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(214, 190, 116),
			Size = 0.22, SizeEnd = 0.12, Clear = 0.1, Life = { 0.4, 0.8 }, Speed = { 3, 6 }, Spread = 45, Pull = Vector3.new(0, -16, 0), Light = 0 },
	},
	SmokeRange = 380, SmokeSeconds = 1.5, SmokeMax = { 3, 5, 8, 10 },
	Smoke = { Rate = { 1, 1.5, 2.2, 3 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(226, 224, 220),
		Size = 1.2, SizeEnd = 5.5, Clear = 0.62, Life = { 5, 8 }, Speed = { 2.4, 3.6 }, Spread = 7, Pull = Vector3.new(0.35, 0.1, 0.2), Light = 0 },
}

C.Barks = {
	Range = 11, -- studs: the nearest NPC this close to the local player may speak
	CheckHz = 2, -- client check rate (a throttled Heartbeat; no Scheduler exists)
	ShowSeconds = 4.5,
	PerNpcGap = 40, -- seconds before the same NPC speaks to this player again
	GlobalGap = 9, -- seconds between any two barks on this client
	MaxLength = 70,
	DawnHours = { 5, 8 },
	DuskHours = { 18, 21 },
	NightFrom = 21, -- night runs from here past midnight to DawnHours[1]
}

-- Journal (client) ------------------------------------------------------------------------------------------------
C.Journal = {
	Letter = "O", -- by its printed letter (UI.keyIs; the owner types on AZERTY). J, K, L, M, P, B, I are taken
	GamepadKey = nil, -- every pad button is taken (ControlsData): pads open it from the pause menu (Menu, then Journal)
	Width = 560,
	Height = 600,
}

-- Quest gates (client): how a gate of the map swings open for the player who may pass
C.Gate = {
	SwingDegrees = 88,
	SwingSeconds = 1.1,
}

-- Foes that walk in from afar (client): they come out of the haze instead of popping into sight
C.WalkIn = {
	FadeSeconds = 1.8,
}

return C
]=] },
	{ where = "ambient", name = "Barks", known = { 224146086, 1153380278 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: ambient one-liners ("barks") that townsfolk say when a player walks past, by place, with optional
-- conditions (time of day, weather, quest stage, the player's people, flags). Pure flavour: no effects.
-- Dependencies: none (pure data). Server only: LoreCore.barks sends a player the lines they may hear.
-- Public API: returns { rules, places: { [placeId]: { Bark } } }.
-- Source: Elysium, The First Sourcebook, Books VII to X; each line's src names the fact it rests on.

export type Canon = "book" | "derived" | "new"
export type When = {
	time: ("dawn" | "day" | "dusk" | "night")?,
	weather: ("rain" | "storm" | "fog")?,
	stageBefore: { quest: string, stage: string }?,  -- only before the player reaches this stage
	stageAtLeast: { quest: string, stage: string }?,
	people: { string }?,                             -- the passing player's people
	flag: string?,
}
export type Bark = { text: string, when: When?, src: string?, canon: Canon }

-- How barks play (numbers are proposals for the client config, here only as guidance for writers).
local rules = {
	length = "One line, 70 characters at most. Overhead bubble in prose face, fades after a few seconds.",
	voice = "The world's voice: what this person would actually mutter. Never interface words, never quest hints by name.",
	repeat_ = "An NPC never repeats a line to the same player within a session; a place cycles its lines before reusing.",
	range = "Said only to the nearest passing player, within a few studs, and only in the player's own client.",
}

local places: { [string]: { Bark } } = {
	-- Hearthholm --------------------------------------------------------------------------------------------
	hearthholm = {
		{ text = "Warm your hands at the hearth. It's free. It's always been free.", canon = "book", src = "IX Hearthholm (the hearth on the green)" },
		{ text = "Four times they've relaid that hearth. Never once let it go out.", canon = "book", src = "IX Hearthholm" },
		{ text = "Don't look at the keep. Just... don't.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "My mother's in there. My mother's in the keep.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Joe hasn't slept in three days. Somebody make him sit.", when = { stageBefore = { quest = "sealed_keep", stage = "hold_green" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Shutters closed and the light's coming in like morning. At midnight.", when = { time = "night", stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "book", src = "VI Angels of Amaria (the signs)" },
		{ text = "The cows won't go near the keep wall. Won't, and I don't blame them.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "book", src = "VI Angels of Amaria (livestock behaving strangely)" },
		{ text = "You brought them out. You brought my boy out.", when = { stageAtLeast = { quest = "sealed_keep", stage = "aftermath" } }, canon = "new" },
		{ text = "You look like you haven't slept. None of us have, since the Inquisition came.", when = { flag = "restless_month" }, canon = "book", src = "VI Angels of Amaria (everyone present sleeps badly for a month)" },
		{ text = "Sixty years since the bridge went. Sixty years of the long way round.", canon = "book", src = "IX Hearthholm (the broken pass)" },
		{ text = "One road out now. North, to Vessina. Mind the second glass.", when = { marked = "hearthholm.graveyard" }, canon = "derived", src = "Owner, Dec 22 (the course of the roads); IX Vessina Sangrata (the hospitality tradition)" },
		{ text = "Joe's a tavern-keeper. That's all. Don't ask him about the Wall.", canon = "book", src = "IX Hearthholm (the tavern)" },
		{ text = "Off the Carriage? Thought so. You've got that look.", canon = "derived", src = "X Ringbearers (most understand within the hour)" },
		{ text = "Mind the Brannocks' anvil. That forge hasn't gone cold since my granddad.", canon = "derived", src = "IX Hearthholm (the dwarven smithy, three generations)" },
		{ text = "Another dwarf on the green! Haldor'll be pleased, see if he isn't.", when = { people = { "Dwarf" } }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},

	-- The Gilded Path ------------------------------------------------------------------------------------
	gilded_path = {
		{ text = "Look at it glow. Hour before dawn, every day. Never gets old.", when = { time = "dawn" }, canon = "book", src = "VII (in the hour before dawn it glows very faintly)" },
		{ text = "Stay on the stones after dark, friend.", when = { time = "dusk" }, canon = "book", src = "VII (step off the road and you step out of his protection)" },
		{ text = "Drop you copper, drop you gold, the road remembers what is told...", canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "One for the road. It was my mother's, and she'd have wanted it here.", canon = "derived", src = "II The Warden of the Way (the offering)" },
		{ text = "Step you light upon the gilded road, step you light, the toll is owed...", canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "Horse coming. Mind your side.", canon = "new" },
		{ text = "Astorre to Auramvale to the Wall. No road shines like it.", canon = "derived", src = "Owner, Dec 22 (the trade road that supplies the Wall)" },
		{ text = "Pressed my last copper at the Vessina crossroads. Never felt safer.", when = { marked = "gilded_path.vessina_road" }, canon = "book", src = "II The Warden of the Way (the offering)" },
		{ text = "Loaded at Vessina, bound for the Wall. They weighed every crate.", canon = "book", src = "IX Lumengard (the vampire houses bill the Inquisition by weight)" },
		{ text = "Shelter, a meal and a blessing, they say. Never once turned anyone away.", canon = "book", src = "X The Viatics (the waystations)" },
		{ text = "Paladin coming home. Twenty-eight days off. Look at his eyes.", canon = "book", src = "X The Inquisition (eleven days on, twenty-eight off)" },
		{ text = "This stretch is worn smooth. Can't feel the coins. Walk faster.", when = { flag = "worn_stretch_open" }, canon = "book", src = "VII (its upkeep)" },
	},

	-- Where a Viatic crew works on the Path -------------------------------------------------------------
	road_works = {
		{ text = "Mortar, stone, coin. Mortar, stone, coin.", canon = "book", src = "VII (its upkeep: mortar, stone and embedded coin)" },
		{ text = "Not there. That one's still setting.", canon = "new" },
		{ text = "Five months in, and not one complaint. My knees don't count.", canon = "derived", src = "X The Viatics (joining)" },
		{ text = "Somebody's last copper, this one. Set it where it shows.", canon = "derived", src = "X The Viatics (the road-coin)" },
		{ text = "Feel that underfoot? That's how it should be.", canon = "derived", src = "VII (its upkeep)" },
	},

	-- Brewham ---------------------------------------------------------------------------------------------
	brewham = {
		{ text = "Don't know you.", canon = "book", src = "IX Brewham (strangers mistrusted on principle)" },
		{ text = "Stranger. Keep your hands where Rosamund can see them.", canon = "derived", src = "IX Brewham" },
		{ text = "Our ale goes up to Astorre and down to the Wall. Yours doesn't.", canon = "book", src = "IX Brewham (its ales travel the Path)" },
		{ text = "A Viatic never says no to a Brewham ale. Don't ask why. Nobody wrote it down.", canon = "book", src = "IX Brewham" },
		{ text = "Barley's good this year. Tell the river houses we're not selling.", canon = "new" },
		{ text = "Evening, neighbour.", when = { flag = "brewham_friend" }, canon = "derived", src = "IX Brewham (neighbours defended at any cost)" },
		{ text = "That's the one who brought back the fund. Pour them one.", when = { flag = "brewham_friend" }, canon = "new" },
	},

	-- Auramvale ---------------------------------------------------------------------------------------------
	auramvale = {
		{ text = "Hear that? Three hundred shutters. The city remembering it's alive.", when = { time = "dawn" }, canon = "book", src = "IX Auramvale (at sunrise three hundred shopfronts open together)" },
		{ text = "Ten on the Guild's man. No, wait, what did you hear last night?", canon = "book", src = "IX Auramvale (betting; outcomes agreed the night before)" },
		{ text = "Licence? I've got a licence. I've got two. One from each.", canon = "book", src = "IX Auramvale (two-tiered governance)" },
		{ text = "There's no such thing as the Mafia. My cousin says so. He's in it.", canon = "derived", src = "IX Auramvale (the Mafia does not exist, on paper)" },
		{ text = "A bird spoke to me in my father's voice. I paid for it. I think.", canon = "book", src = "IX Auramvale (the Fey Marketplace)" },
		{ text = "Mind the step, love.", canon = "new", src = "Thirty names (the shared turn of phrase)" },
		{ text = "The University wants rocks from the Colum. Good money. Go on.", canon = "derived", src = "IX Auramvale (the learned city)" },
		{ text = "Scholars and smugglers, same tavern, same table. That's Auramvale.", canon = "book", src = "IX Auramvale" },
		{ text = "The Guild Mistress came off a Carriage too, you know. Look at her now.", canon = "book", src = "X Ringbearers (the head of the Guild is a Ringbearer)" },
		{ text = "Don't let a priest tell you your mark's the Valley's. It isn't.", when = { people = { "Tiefling" } }, canon = "book", src = "VIII Tieflings and Aasimar" },
	},

	-- Sedgecombe (quiet village) -------------------------------------------------------------------------
	sedgecombe = {
		{ text = "Bread comes up at dusk.", canon = "derived", src = "XI Mindflayers (dependence)" },
		{ text = "Afternoon.", canon = "derived", src = "DM notes Mindflayers (incurious)" },
		{ text = "No need to go past the hedge.", canon = "derived", src = "XI Mindflayers (limiting movement)" },
		{ text = "Did you say something? No? I thought... no.", canon = "new" },
		{ text = "I asked my wife what she wanted for supper. She cried.", when = { stageAtLeast = { quest = "quiet_village", stage = "after" } }, canon = "new" },
	},

	-- Vessina Sangrata ---------------------------------------------------------------------------------------
	vessina = {
		{ text = "Drink the first glass. The first sip belongs to the city.", canon = "book", src = "IX Vessina Sangrata (the hospitality tradition)" },
		{ text = "The host drinks last. Always. Remember it.", canon = "book", src = "IX Vessina Sangrata" },
		{ text = "Look at the river. Red for miles tonight.", when = { time = "dusk" }, canon = "book", src = "VII (the River of Wine runs red at certain sunsets)" },
		{ text = "Collectors come round tomorrow. Needle or gold, your choice.", canon = "book", src = "IX Vessina Sangrata (the Blood Tax)" },
		{ text = "My family's served Montefalcor since the house came to the river.", canon = "book", src = "IX Vessina Sangrata (donors from families that have served one house)" },
		{ text = "Have you tasted the new wave's stuff? Don't tell anyone I asked.", canon = "book", src = "IX Vessina Sangrata (the new wave)" },
		{ text = "Aglionero's men again. Step aside and let them pass.", canon = "derived", src = "IX Vessina Sangrata (House Aglionero, arrogant and dominant)" },
		{ text = "A Syrahvorra duel at the fountain. Someone insulted a vintage.", canon = "derived", src = "IX Vessina Sangrata (House Syrahvorra's duellists)" },
		{ text = "That's the one who refused the glass. Don't pour for them.", when = { flag = "refused_first_glass" }, canon = "book", src = "DM notes Vessina (refusing the first glass insults the city)" },
		{ text = "Sangiovessa's shutters stayed closed all day. Something's happened up there.", when = { flag = "saw_sanguinius_letter" }, canon = "new" },
		{ text = "Welcome home, cousin of the blood.", when = { people = { "Vampire" } }, canon = "derived", src = "VIII The Blooded Nations (home: Vessina Sangrata)" },
	},

	-- Lumengard -------------------------------------------------------------------------------------------------
	lumengard = {
		{ text = "Look. The Wall's gold against the dusk. Every evening.", when = { time = "dusk" }, canon = "book", src = "IX Lumengard (from the high towers the Wall glows gold)" },
		{ text = "Seven to a team, four hours to a shift. The bed's still warm when you lie down.", canon = "book", src = "IX Lumengard (the reservoirs)" },
		{ text = "Day nine. Two more and I'm off the line.", canon = "book", src = "IX Lumengard (eleven days on, twenty-eight off)" },
		{ text = "Confirm the burn.", canon = "book", src = "X The Inquisition (every report ends)" },
		{ text = "Don't stare at the statue. The one with no face. The paladins notice.", canon = "book", src = "IX Lumengard; VI The Four Horsemen (two paladins at his statue)" },
		{ text = "What does it say under the banner? Nobody reads it aloud any more.", canon = "book", src = "IX Lumengard (the inscription under the banner)" },
		{ text = "A ring. They'll have written you down already, Ringbearer.", canon = "book", src = "X Ringbearers (the Inquisition notices)" },
		{ text = "They watch for twelve. Twelve's nothing. Twelve fits in a barn.", canon = "book", src = "X The Inquisition (the daily war: arithmetic)" },
	},

	-- Siren's End ---------------------------------------------------------------------------------------------
	sirens_end = {
		{ text = "LOUDER! He can't hear you from the seabed if you whisper!", canon = "book", src = "IX Siren's End (the city survives by being heard)" },
		{ text = "Wind's from the east. Noon'll be dim today.", canon = "book", src = "IX Siren's End (daylight depends on the wind)" },
		{ text = "Great-grandmother's marrying my cousin off on Sunday. She's been dead forty years.", canon = "book", src = "IX Siren's End (the continuous dead)" },
		{ text = "Ferry came for the crew again. Sealed. They never come back.", canon = "book", src = "IX Siren's End (the common crew go to Kairos)" },
		{ text = "A man killed a leviathan with his bare hands, they say. Ha!", canon = "book", src = "IX Siren's End (the story the hunters dismiss)" },
		{ text = "Fifteen years on a Jaeger before they'll look at you for a Titan.", canon = "book", src = "IX Siren's End (the fleet)" },
		{ text = "Feel the hull? It's beating. Faint, but it's beating.", canon = "book", src = "IX Siren's End (a Titan's hull pulses)" },
	},

	-- The fishing bay below the golden road (invented place: lines about their own day only) ---------------------
	fishing_bay = {
		{ text = "Lean back! The sea leans harder.", canon = "new", src = "fishing bay (map thread's idea, liked by the user Dec 23)" },
		{ text = "Full net. We eat, and the road eats.", canon = "new", src = "fishing bay" },
		{ text = "Everyone here wears a float. If you fall in, we know whose you are.", canon = "new", src = "fishing bay (the orange float on their cords)" },
		{ text = "Mind the rope. It's older than I am.", canon = "new", src = "fishing bay" },
		{ text = "They dry in two days when the wind's off the hill. Four when it isn't.", canon = "new", src = "fishing bay (the fish racks)" },
		{ text = "The bones were here before us. They hold a net well.", canon = "new", src = "fishing bay (the whale's ribs)" },
	},

	-- The City of Kairos ------------------------------------------------------------------------------------
	kairos = {
		{ text = "The Third Ring keeps no hours. Neither do the doctors.", canon = "book", src = "IX The City of Kairos (the Third Ring)" },
		{ text = "Is it evening? It's always this green. You stop asking.", canon = "book", src = "IX The City of Kairos (permanent green twilight)" },
		{ text = "A Hound went by. Don't look at the Houndmaster, look at the Hound.", canon = "derived", src = "IX The City of Kairos (Hounds and Houndmasters)" },
		{ text = "His Lordship is very generous. Very. Say so.", canon = "book", src = "IX The City of Kairos (do not speak of his Lordship with indifference)" },
		{ text = "Don't look at the jellyfish too long. People talk.", canon = "book", src = "IX The City of Kairos (do not study the jellyfish)" },
		{ text = "They'll offer you the Contract before nightfall. Everyone gets offered.", when = { time = "dusk" }, canon = "book", src = "X The Contract of Second Life" },
		{ text = "Treatment's free. You only pay later. Or after.", canon = "derived", src = "IX The City of Kairos (costs nothing at the point of treatment)" },
		{ text = "Sixty-four statues and I still can't tell which face is the real one.", canon = "book", src = "IX The City of Kairos (sixty-four identities)" },
		{ text = "Mind the Hound. It isn't being rude. It's listening.", canon = "derived", src = "IX The City of Kairos (Hounds built for interrogation or watching)" },
		{ text = "Welcome back, citizen.", when = { flag = "kairos_citizen" }, canon = "derived", src = "X The Contract (citizenship)" },
	},

	-- Astorre City ----------------------------------------------------------------------------------------
	astorre = {
		{ text = "Hear the lift? Soft as a heartbeat. Can't sleep without it now.", when = { time = "night" }, canon = "book", src = "IX Astorre City (the lift)" },
		{ text = "Two thrones, one family. Second cousins, this lot.", canon = "book", src = "IX Astorre City (the two thrones)" },
		{ text = "Aesir in the square again, trading. Mind your elbows.", canon = "book", src = "IX Astorre City (the Aesir trade)" },
		{ text = "The deeper doors? Nobody goes to the deeper doors.", canon = "book", src = "IX Astorre City (beneath the city)" },
		{ text = "Forge hasn't gone cold in a generation up there. Listen to it.", canon = "book", src = "IX Astorre City (forge vents)" },
		{ text = "Welcome home, kin of the Colum!", when = { people = { "Dwarf" } }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},
}

return { rules = rules, places = places }
]=] },
}

local function number(text)
	local h = 7
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 2147483647
	end
	return h
end

local report, plan, wrong = {}, {}, 0
for _, s in ipairs(SCRIPTS) do
	local found = WHERE[s.where] and WHERE[s.where]:FindFirstChild(s.name)
	if not found or not table.find(s.known, number(found.Source)) then
		wrong += 1
		table.insert(report, "STOPPED: " .. s.name .. (found and " was changed by somebody else" or " is missing"))
	else
		local text = s.text
		if s.asleep ~= "" and string.find(found.Source, s.asleep, 1, true) then
			local a, b = string.find(text, s.awake, 1, true)
			text = string.sub(text, 1, a - 1) .. s.asleep .. string.sub(text, b + 1)
		end
		table.insert(plan, { found, text })
	end
end
if wrong == 0 then
	for _, p in ipairs(plan) do
		local same = p[1].Source == p[2]
		if not same then
			p[1].Source = p[2]
		end
		table.insert(report, p[1].Name .. (same and " already in" or " written"))
	end
	local asleep = string.find(WHERE.shared.LifeData.Source, "return { towns = {}, standing = {}", 1, true)
	table.insert(report, "daily life is " .. (asleep and "off" or "on"))
else
	table.insert(report, "nothing was changed")
end
local out = game:GetService("ServerStorage"):FindFirstChild("AuramvalePeopleReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "AuramvalePeopleReport", table.concat(report, "\n"), game:GetService("ServerStorage")
print("[ElysiumLore] Auramvale's people:\n" .. out.Value)
