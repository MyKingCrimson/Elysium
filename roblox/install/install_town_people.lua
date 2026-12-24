-- Purpose: the crew of the timber river and the people of Astorre's square (made by roblox/tools/build_install_people.py; do not edit).
--   Studio, EDIT mode, once, BEFORE the marker timber_river.camp, astorre.square one of golden_road.* or brewham.war_wood is set; safe to run again. Daily life stays as it is: off or on.
--   Looks first, then writes: if one script is not the one it expects, nothing at all is changed.
-- Dependencies: the lore system of Dec 23 2026. Report: ServerStorage.TownPeopleReport.
local WHERE = {
	shared = game:GetService("ReplicatedStorage"):FindFirstChild("Lore"),
	story = game:GetService("ServerStorage"):FindFirstChild("Lore"),
	server = game:GetService("ServerScriptService"),
	ambient = game:GetService("ServerStorage"):FindFirstChild("Lore") and game:GetService("ServerStorage").Lore:FindFirstChild("Data"):FindFirstChild("ambient"),
	client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"),
}
local SCRIPTS = {
	{ where = "shared", name = "LifeActs", known = { 42840828, 94010113, 135277870, 154396516, 447747688, 640581345, 1088820908, 1169361351, 1172537012, 1218409159, 1321490594, 1562419801, 1870370095, 2103390537 }, awake = [=[
return acts]=], asleep = [=[
return { stand = acts.stand, greet = { pose = {} } }]=],
		text = [=[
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

return acts
]=] },
	{ where = "shared", name = "LifeData", known = { 308162531, 411137301, 530519891, 534702336, 537958795, 672856830, 796931988, 827155504, 962456645, 1093506898, 1492444223, 1693019559, 1693863950, 1824928492 }, awake = [=[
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
-- work = who moves which thing (LifeWork): by = the person, act = while they do this, model = the LifeId of the map's model.
-- cover = the door they run to when it rains; without one they stay out in it.
-- People who belong to a quest never leave the place the quest names: they only change what they do there.

export type Person = { speed: number?, day: { { any } }?, days: { { { any } } }?, with: string?, behind: number?, side: number?, gait: boolean?, cover: string? }
-- haul = a net on a rope: its people from the net backwards, hours = { they begin, it lies on the beach, it is gone }, the last place of its knot (on
-- the ground), yaw = towards the sea, slope = studs up per stud inland, out = studs it starts further out; along the rope, studs behind the knot:
-- coil = the loose end, post = what it is made fast to; beat = pulls per second (as in LifeActs), knot = its height, leaps = where fish jump.
export type Haul = { people: { string }, hours: { { number } }, x: number, y: number, z: number, yaw: number, slope: number, out: number, coil: number, post: number, beat: number, knot: number, leaps: { { number } } }
export type Town = { needs: string, people: { [string]: Person }, haul: Haul?, work: { [string]: { by: string, act: string, model: string? } }? } -- needs: a place the map must mark before the plan runs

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
	-- Today's street and market. The names of the spots are those of the redrawn town (life-maps/later), so the people move over with it.
	brewham = {
		needs = "brewham.market",
		people = {
			-- the hop garden: pick until the basket is full, carry it to the drying kiln, back to the rows
			br_hopper_1 = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 6.5, "hop_1", "pick" }, { 8.8, "kiln_door", "stand", "basket" }, { 9.4, "hop_2", "pick" }, { 11.6, "kiln_door", "stand", "basket" }, { 12.2, "bench_1", "sit" },
				{ 13.3, "hop_1", "pick" }, { 16, "kiln_door", "stand", "basket" }, { 17.4, "table_1", "drink" }, { 20.6, "door_1", "home" },
			} },
			br_hopper_2 = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 6.8, "hop_3", "pick" }, { 10.2, "kiln_door", "stand", "basket" }, { 10.8, "hop_3", "pick" }, { 12.3, "bench_2", "sit" }, { 13.4, "hop_3", "pick" },
				{ 17.2, "kiln_door", "stand", "basket" }, { 17.9, "table_2", "drink" }, { 21, "door_2", "home" },
			} },
			-- the maltster turns the malt in front of the middle kettle, the brewer has the open vats of the other two
			br_maltster = { speed = WALK, side = 1, cover = "malt_door", day = {
				{ 5.5, "malt_floor", "shovel_malt" }, { 9, "malt_door", "fold" }, { 10.5, "malt_floor", "shovel_malt" }, { 12.4, "table_3", "drink" }, { 13.8, "malt_floor", "shovel_malt" },
				{ 18, "table_3", "drink" }, { 22, "malt_door", "home" },
			} },
			br_brewer = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 5.2, "kettle_1", "stir_vat" }, { 8.3, "kettle_3", "stir_vat" }, { 11.9, "yard", "fold" }, { 13.1, "kettle_1", "stir_vat" }, { 15.8, "kettle_3", "stir_vat" }, { 18.4, "door_4", "home" },
			} },
			br_cooper = { speed = WALK, side = 1, cover = "door_3", day = {
				{ 7, "cooperage", "knock" }, { 11.8, "bench_3", "sit" }, { 13, "cooperage", "knock" }, { 17.2, "yard", "talk" }, { 18.6, "table_4", "drink" }, { 21.6, "door_3", "home" },
			} },
			-- full casks from the stack: one after the other to the wagon for Astorre and the Wall, and by the pole to the Barley Mow; the empty one comes back
			br_roller = { speed = 3, side = 1, cover = "door_7", day = rounds(
				{ from = 6.6, to = 10.2, every = 1.8, { 0, "barrels", "stand" }, { 0.9, "dray", "stand", "barrel" } },
				{ from = 12, { 0, "door_7", "home" } },
				{ from = 13.2, to = 15, every = 1.8, { 0, "barrels", "stand" }, { 0.9, "dray", "stand", "barrel" } },
				{ from = 17.4, { 0, "table_5", "drink" }, { 3.4, "door_7", "home" } }) },
			br_cask_1 = { speed = 3, side = 0, pair = 6.1, day = rounds(
				{ from = 6.3, to = 11, every = 1.3, { 0, "cask_from", "stand", "cask" }, { 0.65, "cask_to", "stand", "cask" } },
				{ from = 12.2, { 0, "door_12", "home" } },
				{ from = 13.4, to = 16.1, every = 1.3, { 0, "cask_from", "stand", "cask" }, { 0.65, "cask_to", "stand", "cask" } },
				{ from = 17.4, { 0, "door_12", "home" } }) },
			br_cask_2 = { with = "br_cask_1", pair = 6.1 },
			-- it is their wagon: with the oxen in the morning, then everything has to be counted
			br_carter = { speed = 4.4, side = 1, cover = "door_8", day = {
				{ 6, "oxen", "talk" }, { 8.6, "stall_3_front", "trade" }, { 9.6, "oxen", "fold" }, { 12.6, "door_8", "home" }, { 13.8, "oxen", "talk" }, { 16.6, "door_8", "home" }, { 22.4, "table_3", "drink" }, { 26.8, "door_8", "home" },
			} },
			br_market = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 6.5, "stall_keeper", "trade" }, { 12, "stall_keeper", "stand" }, { 13, "stall_keeper", "trade" }, { 18.4, "talk_3", "talk" }, { 19.8, "door_4", "home" },
			} },
			br_seller_1 = { speed = WALK, side = 1, cover = "door_9", day = {
				{ 6.2, "stall_2", "offer", "tray" }, { 8, "stall_2", "trade" }, { 9.4, "stall_2", "offer" }, { 11.4, "stall_2", "fold" }, { 12.4, "stall_2", "offer" }, { 15.5, "stall_2", "trade" }, { 18.5, "talk_4", "talk" }, { 19.9, "door_9", "home" },
			} },
			br_seller_2 = { speed = WALK, side = 1, cover = "door_10", day = {
				{ 6.8, "stall_3", "offer_basket", "basket" }, { 8.6, "stall_3", "trade" }, { 10, "stall_3", "offer_basket" }, { 12.2, "stall_3", "stand" }, { 13.4, "stall_3", "offer_basket" }, { 15.4, "stall_3", "trade" }, { 17.6, "door_10", "home" },
			} },
			br_buyer = { speed = WALK, side = 1, cover = "door_6", day = {
				{ 8, "stall_front", "trade" }, { 9.6, "door_6", "home", "basket" }, { 12.4, "stall_2_front", "trade" }, { 13.2, "door_6", "home", "basket" }, { 14.2, "gate_talk_1", "talk" },
				{ 16.2, "stall_front", "trade" }, { 17.5, "door_6", "home", "basket" },
			} },
			br_shopper = { speed = 4.6, side = 1, cover = "door_11", day = {
				{ 7.4, "stall_2_front", "trade" }, { 9, "stall_4_front", "trade" }, { 10, "door_11", "home", "basket" }, { 14.6, "stall_2_front", "trade" }, { 15.6, "stall_3_front", "trade" },
				{ 16.8, "door_11", "home", "basket" },
			} },
			-- when the street sleeps: the drinker, the carter and a neighbour by the lantern of the Barley Mow, till the last cup
			br_drinker = { speed = 4.2, side = 1, cover = "tavern_in", day = {
				{ 9.5, "gate_talk_2", "fold" }, { 11.3, "table_4", "drink" }, { 14.1, "gate_talk_2", "talk" }, { 16.4, "table_4", "drink" }, { 18.4, "tavern_in", "home" }, { 21.3, "table_2", "drink" }, { 26.6, "tavern_in", "home" },
			} },
			-- the street in front of the houses, before and after the market
			br_sweeper = { speed = 4, side = 1, cover = "door_12", day = {
				{ 6.1, "sweep", "sweep_street" }, { 9.2, "bench_3", "sit" }, { 10.2, "sweep", "sweep_street" }, { 12, "door_12", "home" }, { 16.8, "sweep", "sweep_street" }, { 19, "door_12", "home" },
			} },
			-- two on their bench with a view of the oxen
			br_elder_1 = { speed = 3, side = 1, cover = "door_8", day = {
				{ 7.6, "bench_4", "sit_talk" }, { 12.1, "door_8", "home" }, { 14, "bench_4", "sit" }, { 15, "bench_4", "sit_talk" }, { 19.4, "door_8", "home" },
			} },
			br_elder_2 = { speed = 3, side = 1, cover = "door_6", day = {
				{ 8.2, "bench_5", "sit" }, { 9, "bench_5", "sit_talk" }, { 11.8, "door_6", "home" }, { 14.4, "bench_5", "sit_talk" }, { 18.6, "door_6", "home" },
			} },
			br_talker_1 = { speed = WALK, side = 1, cover = "door_11", day = {
				{ 7.2, "talk_1", "talk" }, { 10.4, "stall_front", "trade" }, { 11.6, "talk_1", "talk" }, { 13, "door_11", "home" }, { 15.2, "talk_1", "talk" }, { 18, "door_11", "home" },
			} },
			br_talker_2 = { speed = WALK, side = 1, cover = "door_9", day = {
				{ 7, "talk_2", "talk" }, { 10.2, "talk_2", "fold" }, { 11.4, "talk_2", "talk" }, { 12.8, "door_9", "home" }, { 15, "talk_2", "talk" }, { 18.2, "door_9", "home" }, { 21, "night_1", "talk" }, { 25, "door_9", "home" },
			} },
			br_child_1 = { speed = 7, side = 1, cover = "door_4", day = { { 8.5, "play_1", "play" }, { 12, "door_4", "home" }, { 13.2, "play_1", "play" }, { 18.2, "door_4", "home" } } },
			br_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_6", day = { { 8.6, "play_2", "play" }, { 12.1, "door_6", "home" }, { 13.3, "play_2", "play" }, { 18, "door_6", "home" } } },
			brewham_dog = { with = "br_buyer", behind = 5, side = 2.5, gait = true },
		},
	},
	-- The foresters' town: the yard south of the hall, the fire behind it, one gate. Who works the timber eats at the fire at noon.
	axholm = {
		needs = "axholm.yard",
		people = {
			ax_splitter = { speed = WALK, side = 1, cover = "hall_in", day = {
				{ 6.5, "split", "knock" }, { 9.8, "chips", "fold" }, { 10.3, "split", "knock" }, { 12, "fire_1", "warm" }, { 13, "split", "knock" }, { 16, "chips", "talk" }, { 16.5, "split", "knock" }, { 18, "hall_in", "home" }, { 22, "door_5", "home" },
			} },
			ax_oarmaker = { speed = WALK, side = 1, cover = "door_1", day = {
				{ 7, "oars", "shave_oar" }, { 12.2, "oars", "talk" }, { 13, "oars", "shave_oar" }, { 17.5, "door_1", "home" },
			} },
			-- upwind of the kettle, all day; the paddle stays with it
			ax_tar = { speed = 4.2, side = 1, day = {
				{ 6.2, "tar", "stir_tar" }, { 12.6, "tar", "fold" }, { 13.2, "tar", "stir_tar" }, { 18.4, "tar_water", "fold" }, { 19, "door_7", "home" },
			} },
			ax_buyer = { speed = WALK, side = 1, cover = "hall_in", day = {
				{ 8, "masts_1", "sound_log" }, { 10.2, "masts_2", "sound_log" }, { 12.2, "oars_talk", "talk" }, { 13, "fire_2", "warm" }, { 14, "masts_2", "sound_log" }, { 15.6, "masts_1", "sound_log" }, { 17, "hall_in", "home" },
			} },
			-- planks from the yard to the wagons outside the gate, four times
			ax_hauler = { speed = 4.4, side = 1, cover = "door_3", day = rounds(
				{ from = 6.6, to = 10.8, every = 1.4, { 0, "load_yard", "stand" }, { 0.5, "load_gate", "stand", "plank" } },
				{ from = 12.2, { 0, "fire_3", "warm" } },
				{ from = 13.4, to = 14.8, every = 1.4, { 0, "load_yard", "stand" }, { 0.5, "load_gate", "stand", "plank" } },
				{ from = 16.6, { 0, "load_gate", "fold" }, { 1.6, "door_3", "home" } }) },
			ax_cook = { speed = WALK, side = 1, cover = "hall_in", day = {
				{ 6, "pot", "stir_pot" }, { 8.6, "hall_in", "home" }, { 11, "pot", "stir_pot" }, { 13.4, "hall_in", "home" }, { 17, "pot", "stir_pot" }, { 20.5, "door_6", "home" },
			} },
			-- a round along the inside of the houses at one, and once more before midnight
			ax_guard = { speed = 4, side = 1, day = {
				{ 6.5, "gate_1", "guard_gate", "ash_staff" }, { 13, "row_1", "guard_gate", "ash_staff" }, { 14.4, "gate_1", "guard_gate", "ash_staff" }, { 20, "fire_4", "guard_gate", "ash_staff" }, { 23, "gate_1", "guard_gate", "ash_staff" }, { 25.5, "door_14", "home" },
			} },
			ax_clerk = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 8, "gate_2", "read" }, { 10.4, "gate_2", "stand" }, { 11, "gate_2", "read" }, { 12.5, "hall_in", "home" }, { 13.5, "gate_2", "read" }, { 17.5, "hall_in", "home" }, { 20.4, "door_4", "home" },
			} },
			ax_furs = { speed = WALK, side = 1, cover = "door_8", day = {
				{ 8, "furs", "show_pelt", "pelt" }, { 9.6, "furs", "trade" }, { 10.8, "furs", "show_pelt" }, { 12, "fire_5", "warm" }, { 13, "furs", "show_pelt" }, { 15, "furs", "trade" }, { 16.4, "furs", "show_pelt" }, { 18, "door_8", "home", "pelt" },
			} },
			ax_sail = { speed = WALK, side = 1, cover = "door_10", day = {
				{ 7.5, "sail", "sew_sail" }, { 12.1, "sail", "sit" }, { 13, "sail", "sew_sail" }, { 17.4, "door_10", "home" },
			} },
			-- the bench at the fire: her needles, his little boats
			ax_knitter = { speed = 3.4, side = 1, cover = "door_9", day = {
				{ 9, "bench_1a", "knit" }, { 12, "bench_1a", "drink" }, { 13, "bench_1a", "sit_talk" }, { 14, "bench_1a", "knit" }, { 19, "door_9", "home" },
			} },
			ax_raftsman = { speed = 3, side = 1, cover = "hall_in", day = {
				{ 8.5, "bench_1b", "carve" }, { 12, "bench_1b", "drink" }, { 13.3, "bench_1b", "sit_talk" }, { 15, "bench_1b", "carve" }, { 18.5, "bench_1b", "sit_talk" }, { 21, "hall_in", "home" },
			} },
			-- a young pine out of the bed, into the row, all day long
			ax_planter = { speed = WALK, side = 1, cover = "door_13", day = rounds(
				{ from = 6.4, to = 14.4, every = 2, { 0, "nursery_1", "crab" }, { 0.4, "row_1", "plant_pine", "seedling" }, { 1, "nursery_1", "crab" }, { 1.4, "row_2", "plant_pine", "seedling" } },
				{ from = 16.6, { 0, "nursery_1", "fold" }, { 1.4, "door_13", "home" } }) },
			ax_gardener_1 = { speed = WALK, side = 1, cover = "door_12", day = {
				{ 7, "bed_1", "pick_low" }, { 10, "hall_in", "talk", "basket" }, { 10.7, "bed_1", "pick_low" }, { 12.2, "door_12", "home" }, { 13, "bed_1", "pick_low" }, { 17, "door_12", "home", "basket" },
			} },
			ax_gardener_2 = { speed = 4.2, side = 1, cover = "door_11", day = {
				{ 6.5, "bed_2", "rake_low" }, { 12, "door_11", "home" }, { 13, "bed_2", "rake_low" }, { 17.6, "bed_2", "fold" }, { 18.5, "hall_in", "home" }, { 21.5, "door_11", "home" },
			} },
			-- two pails at a time: the cook's, the tar boiler's, the hall's; the way to the hall leads past the sill
			ax_water = { speed = 4.4, side = 1, cover = "door_1", day = rounds(
				{ from = 6.1, to = 10.1, every = 2, { 0, "well", "draw" }, { 0.5, "pot_water", "stand", "pails" }, { 0.8, "well", "draw" }, { 1.3, "tar_water", "stand", "pails" } },
				{ from = 12.1, { 0, "well", "draw" }, { 0.4, "hall_in", "home", "pails" } },
				{ from = 14, { 0, "well", "draw" }, { 0.4, "pot_water", "stand", "pails" }, { 0.8, "well", "draw" }, { 1.2, "step_front", "stand", "pails" }, { 3.6, "door_1", "home" } }) },
			ax_stacker = { speed = WALK, side = 1, cover = "door_2", day = {
				{ 7, "wood_3", "stack_wood_tall" }, { 8.7, "wood_4", "stack_wood_tall" }, { 10.4, "wood_5", "stack_wood_tall" }, { 12, "hall_in", "home" }, { 13, "wood_1", "stack_wood_tall" }, { 14.6, "wood_2", "stack_wood_tall" }, { 16.1, "wood_6", "stack_wood_tall" }, { 17.6, "hall_in", "home" }, { 21, "door_2", "home" },
			} },
			ax_tinker = { speed = 4.4, side = 1, day = {
				{ 8, "wagon", "mend_pot" }, { 11.8, "wagon", "sit_stool" }, { 12.8, "wagon", "mend_pot" }, { 18.6, "wagon", "sit_stool" }, { 21.5, "wagon_step", "home" },
			} },
			ax_chalk = { speed = 6.4, side = 1, behind = 3, day = {
				{ 8.5, "board", "draw_board" }, { 11, "play_1", "play" }, { 13.4, "board", "stand" }, { 15, "board", "draw_board" }, { 19.5, "wagon_step", "home" },
			} },
			ax_child_1 = { speed = 7, side = 1, cover = "door_5", day = {
				{ 8.5, "play_1", "play" }, { 12, "door_5", "home" }, { 13, "boat", "stand" }, { 13.6, "play_2", "sail_boat", "boat" }, { 15, "play_1", "play" }, { 18, "door_5", "home" },
			} },
			ax_child_2 = { speed = 7, side = 1, behind = 1.6, cover = "door_9", day = {
				{ 8.7, "play_1", "play" }, { 12, "door_9", "home" }, { 13.5, "wool", "stand" }, { 15.1, "play_1", "play" }, { 18.1, "door_9", "home" },
			} },
			ax_priest = { speed = 4.4, side = 1, day = { { 10, "gate_talk", "talk" }, { 11, "bench_2a", "sit_talk" }, { 12, "bench_2a", "drink" }, { 14, "gate_in", "home" } } },
			-- comes out, sits on the hall's sill, looks at whoever passes. Who passes nods, and that is all (LifeShow)
			ax_stranger = { speed = 4, side = 1, day = { { 6.5, "hall_step", "sit_watch" }, { 21, "hall_in", "home" } } },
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
			au_cask_1 = { speed = 3, side = 0, pair = 6.1, day = rounds(
				{ from = 6.3, to = 11.3, every = 1, { 0, "cask_from", "stand", "cask_bare" }, { 0.5, "cask_to", "stand", "cask" } },
				{ from = 12.2, { 0, "door_jars_south", "home" } },
				{ from = 13.4, to = 16.4, every = 1, { 0, "cask_from", "stand", "cask_bare" }, { 0.5, "cask_to", "stand", "cask" } },
				{ from = 17.4, { 0, "door_jars_south", "home" } }) },
			au_cask_2 = { with = "au_cask_1", pair = 6.1 },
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
	-- The logging camp on the river west of Astorre: the trunks go down the river to Auramvale. They work in any weather.
	timber_river = {
		needs = "timber_river.camp",
		work = { trunk = { by = "ti_roller", act = "roll_log", model = "timber.log" }, peel = { by = "ti_barker", act = "peel_bark", model = "timber.peel_log" },
			raft = { by = "ti_raftsman", act = "pole_raft", model = "timber.raft" }, mark = { by = "ti_forewoman", act = "stamp_log" },
			saw = { by = "ti_sawyer_1", act = "saw_near" }, steam = { by = "ti_cook", act = "stir_pot", at = "cook_fire" } },
		people = {
			-- the second one is there first: nobody pulls a two-handed saw alone
			ti_sawyer_1 = { speed = WALK, side = 1, day = {
				{ 6.6, "saw_1", "saw_near" }, { 11.6, "bench_1", "drink" }, { 13.2, "saw_1", "saw_near" }, { 17.6, "bench_1", "sit_talk" }, { 21, "door_1", "home" },
			} },
			ti_sawyer_2 = { speed = WALK, side = 1, day = {
				{ 6.2, "saw_2", "saw_far" }, { 11.7, "bench_2", "drink" }, { 12.9, "saw_2", "saw_far" }, { 17.7, "bench_2", "drink" }, { 21.2, "door_1", "home" },
			} },
			ti_barker = { speed = 4.2, side = 1, day = {
				{ 6.4, "peel", "peel_bark" }, { 11.8, "bench_3", "drink" }, { 12.8, "peel", "peel_bark" }, { 18, "door_2", "home" },
			} },
			ti_roller = { speed = WALK, side = 1, day = {
				{ 6.7, "roll_from", "roll_log" }, { 13.5, "bench_1", "drink" }, { 14.4, "roll_from", "roll_log" }, { 18, "bench_3", "drink" }, { 21.4, "door_2", "home" },
			} },
			-- twice down the river and back, and twice again after noon
			ti_raftsman = { speed = WALK, side = 1, day = {
				{ 6.5, "landing_plank", "pole_raft" }, { 11.5, "look", "fold" }, { 13.1, "bench_2", "drink" }, { 14, "landing_plank", "pole_raft" }, { 19, "look", "sit_ground" }, { 21, "door_2", "home" },
			} },
			-- the first one up, and the pot is on again before the others are hungry
			ti_cook = { speed = 4, side = 1, day = {
				{ 5.4, "cook_fire", "stir_pot" }, { 14.9, "bench_1", "sit" }, { 15.8, "cook_fire", "stir_pot" }, { 20.4, "door_1", "home" },
			} },
			-- from one row of ends to the next with the hammer, and a look at everybody in between
			ti_forewoman = { speed = WALK, side = 1, day = {
				{ 6.8, "mark", "stamp_log" }, { 7.4, "mark_4", "stamp_log" }, { 8.2, "mark_2", "stamp_log" }, { 9.1, "camp_way", "fold" }, { 10.1, "mark_4", "stamp_log" },
				{ 10.9, "landing", "fold" }, { 12.6, "mark_3", "stamp_log" }, { 13.2, "bench_3", "drink" }, { 14, "mark_3", "stamp_log" }, { 15.4, "look", "fold" },
				{ 16.6, "mark", "stamp_log" }, { 17.6, "landing", "fold" }, { 19.4, "door_1", "home" },
			} },
		},
	},
	-- The wood where the old war ended. Every morning one woman walks over from Brewham with flowers for the statue, as her grandmother did: a new
	-- ribbon for the spear at the road's end, then half an hour's way under the trees, and home to her own door before the shadows are long.
	war_wood = {
		needs = "brewham.war_wood",
		people = {
			ow_flowers = { speed = WALK, side = 0.8, day = {
				{ 6.3, "spear", "tie_ribbon", "flowers" }, { 7.1, "statue", "lay_flowers", "flowers" }, { 12.2, "door_5", "home", "flowers_bare" },
			} },
		},
	},
	-- The south square of Astorre, in the walkable city: who serves somebody is there before them and stays longer, or the other way round where
	-- the work needs the customer (nobody fits armour to the air).
	astorre = {
		needs = "astorre.square",
		work = { stay = { by = "as_warden", act = "turn_glass", at = "warden_post" } },
		people = {
			as_weigher = { speed = 4.2, side = 1, cover = "door_2", day = {
				{ 7.2, "scales_weigher", "weigh_iron" }, { 11.8, "table_1", "drink" }, { 13, "scales_weigher", "weigh_iron" }, { 17.4, "table_2", "sit_talk" }, { 20.8, "door_2", "home" },
			} },
			as_aesir = { speed = WALK, side = 1, cover = "door_4", day = {
				{ 7.8, "aesir_fit", "be_fitted" }, { 11.6, "trophies", "fold" }, { 13, "aesir_fit", "be_fitted" }, { 16.4, "table_5", "drink" }, { 21, "door_4", "home" },
			} },
			as_fitter = { speed = 4, side = 1, cover = "door_5", day = {
				{ 6.6, "anvil", "hammer" }, { 8.6, "fitter", "fit_shoulder" }, { 11, "table_3", "drink" }, { 13.8, "fitter", "fit_shoulder" }, { 15.8, "anvil", "hammer" },
				{ 17.8, "table_3", "sit_talk" }, { 21.2, "door_5", "home" },
			} },
			as_clothseller = { speed = WALK, side = 1, cover = "door_10", day = {
				{ 7, "keeper_cloth", "trade" }, { 9, "cloth_show", "show_cloth" }, { 11.9, "keeper_cloth", "stand" }, { 13, "cloth_show", "show_cloth" }, { 16.6, "keeper_cloth", "trade" },
				{ 19, "table_6", "sit_talk" }, { 21.4, "door_10", "home" },
			} },
			as_buyer = { speed = WALK, side = 1, cover = "door_7", day = {
				{ 8.2, "stall_bread", "trade" }, { 9.8, "cloth_buyer", "feel_cloth" }, { 11.3, "stall_fruit", "trade" }, { 12.3, "table_7", "drink" }, { 13.8, "cloth_buyer", "feel_cloth" },
				{ 15.8, "stall_cheese", "trade" }, { 17, "door_7", "home" },
			} },
			as_liftman = { speed = 4.2, side = 1, cover = "door_4", day = {
				{ 5.3, "lift_desk", "sell_lift" }, { 12, "table_4", "sit" }, { 13.2, "lift_desk", "sell_lift" }, { 19.2, "table_4", "drink" }, { 22, "door_4", "home" },
			} },
			-- up the golden street with brush and pail while it is quiet; the coins stay where they are
			as_washer = { speed = 4, side = 1, cover = "door_9", day = {
				{ 5.2, "wash_1", "wash_gold", "pail" }, { 7.6, "wash_2", "wash_gold", "pail" }, { 9.6, "wash_3", "wash_gold", "pail" }, { 11.6, "door_9", "home", "pail" },
				{ 14.4, "wash_2", "wash_gold", "pail" }, { 16.4, "wash_1", "wash_gold", "pail" }, { 18, "table_8", "drink", "pail" }, { 20.6, "door_9", "home", "pail" },
			} },
			-- the hours for the whole square, and a look at the road in between
			as_bellringer = { speed = 3.8, side = 1, day = {
				{ 5.3, "bell_porch", "ring_bell" }, { 9, "bell_porch", "ring_bell" }, { 12, "bell_porch", "ring_bell" }, { 13, "lane_street", "stand" }, { 14.8, "bell_porch", "ring_bell" },
				{ 18, "bell_porch", "ring_bell" }, { 21, "bell_porch", "ring_bell" }, { 21.8, "door_4", "home" },
			} },
			as_warden = { speed = 3.8, side = 1, day = {
				{ 6.4, "warden_post", "turn_glass", "ward_staff" }, { 8, "trophies", "guard_square", "ward_staff" }, { 9.4, "warden_post", "turn_glass", "ward_staff" },
				{ 11, "fire", "guard_square", "ward_staff" }, { 12.4, "warden_post", "turn_glass", "ward_staff" }, { 14, "lane_square", "guard_square", "ward_staff" },
				{ 15.4, "warden_post", "turn_glass", "ward_staff" }, { 17, "fire", "guard_square", "ward_staff" }, { 18.4, "warden_post", "turn_glass", "ward_staff" }, { 21.4, "door_8", "home", "ward_staff" },
			} },
			-- who passes through: stalls with somebody behind them, and errands that cross the square instead of ending at its edge
			as_baker = { speed = 4.2, side = 1, cover = "door_10", day = { -- the round loaf the buyer comes for at eight
				{ 5.2, "keeper_bread", "trade", "tray" }, { 10.6, "trophies", "offer", "tray" }, { 11.2, "keeper_bread", "trade", "tray" }, { 16.2, "door_10", "home", "tray" },
			} },
			as_market = { speed = 4.2, side = 1, cover = "door_7", day = {
				{ 6.2, "keeper_fruit", "trade", "basket" }, { 12, "tree_seat_1", "stand" }, { 13, "keeper_fruit", "trade" }, { 17.8, "door_7", "home", "basket" },
			} },
			as_porter = { speed = 4.4, side = 1, cover = "door_4", day = { -- barrels from the wagon to the inn's tables, back with empty hands
				{ 6.6, "carry_from", "fold" }, { 7.8, "fire", "fold", "barrel" }, { 8.8, "carry_from", "fold" }, { 10, "carry_to", "fold", "barrel" }, { 11.6, "table_8", "drink" },
				{ 13.2, "carry_from", "fold" }, { 14.4, "fire", "fold", "barrel" }, { 15.4, "carry_from", "fold" }, { 16.4, "carry_to", "fold", "barrel" }, { 18.6, "table_7", "sit_talk" },
				{ 21.6, "door_4", "home" },
			} },
			as_apprentice = { speed = 4.6, side = 1, cover = "door_5", day = { -- the fitter's: water for the forge, a word at the tool stall, lunch across from her
				{ 6.9, "trough", "stand", "pail" }, { 7.6, "aesir", "fold", "pail" }, { 9, "stall_tools", "trade" }, { 10.2, "iron", "fold" }, { 11.4, "table_1", "sit" },
				{ 11.75, "trough", "stand", "pail" }, { 12.6, "aesir", "fold", "pail" }, { 14.8, "stall_lamps", "trade" }, { 16.8, "stall_bread", "trade" }, { 18, "table_4", "sit_talk" }, { 19, "door_5", "home" },
			} },
			as_terrace = { speed = 4, side = 1, cover = "door_1", day = { -- down from the terraces with the basket
				{ 8.6, "stall_fruit", "trade", "basket" }, { 9.8, "stall_cheese", "trade", "basket" }, { 11, "scales_owner", "fold", "basket" }, { 12.4, "door_1", "home", "basket" },
				{ 15, "stall_tools", "trade" }, { 16.2, "table_2", "drink" }, { 17.3, "door_1", "home" },
			} },
			as_neighbour = { speed = 3.8, side = 1, cover = "door_3", day = {
				{ 7.4, "stall_cheese", "trade", "basket" }, { 8.6, "tree_seat_1", "stand", "basket" }, { 10.2, "stall_bread", "trade", "basket" }, { 11.4, "door_3", "home", "basket" },
				{ 14.2, "stall_fruit", "trade", "basket" }, { 15.4, "lane_street", "stand", "basket" }, { 17, "door_3", "home", "basket" },
			} },
			as_student = { speed = 4.6, side = 1, cover = "door_6", day = {
				{ 7.8, "stall_lamps", "read" }, { 10.6, "tree_seat_1", "read" }, { 11.7, "stall_cheese", "trade" }, { 12.6, "table_6", "sit" }, { 14.2, "tree_seat_1", "read" }, { 16.6, "trophies", "read" },
				{ 18.4, "stall_lamps", "read" }, { 20.4, "door_6", "home" },
			} },
		},
	},
	-- The golden road between the cities. It takes a walker about four hours of the game's day from Astorre to Auramvale.
	-- They come out of one gate in the morning and are gone behind the other by dusk; the next day they walk back.
	-- Harvesters and shepherd live at Orchard Watchfort, five minutes along the hedges.
	fields = {
		needs = "golden_road.fields",
		people = {
			fi_shepherd = { speed = WALK, side = 1, day = { { 6.05, "shepherd", "lean_crook" }, { 18.6, "door", "home" } } },
			fi_binder = { speed = WALK, side = 1, day = { { 6.2, "harvest_binder", "bind_sheaf" }, { 12, "harvest_binder", "fold" }, { 13, "harvest_binder", "bind_sheaf" }, { 17.6, "door", "home" } } },
			fi_loader = { speed = WALK, side = 1, day = { { 6.3, "harvest_loader", "load_sheaf" }, { 12, "harvest_loader", "fold" }, { 13.2, "harvest_loader", "load_sheaf" }, { 17.7, "door", "home" } } },
		},
	},
	-- A burning mound is never alone: the watcher has the night, the raker the middle of the day while the watcher sleeps in the tent.
	working_wood = {
		needs = "golden_road.working_wood",
		people = {
			ww_watcher = { speed = WALK, side = 1, day = {
				{ 8, "burner_watch", "lay_turf" }, { 9.5, "tent", "home" }, { 14.5, "burner_watch", "lay_turf" }, { 17, "burner_watch", "fold" },
				{ 22, "burner_watch", "lay_turf" }, { 23, "burner_watch", "fold" }, { 27, "burner_watch", "lay_turf" }, { 28, "burner_watch", "fold" },
			} },
			ww_raker = { speed = WALK, side = 1, day = { { 7, "burner_rake", "rake_coal" }, { 12, "burner_rake", "fold" }, { 13.3, "burner_rake", "rake_coal" }, { 17.5, "tent", "home" } } },
			ww_stacker = { speed = WALK, side = 1, day = { { 6.1, "burner_stack", "stack_wood" }, { 11.5, "burner_stack", "fold" }, { 13, "burner_stack", "stack_wood" }, { 18, "tent", "home" } } },
			ww_beekeeper = { speed = WALK, side = 1, day = {
				{ 7.5, "beekeeper", "tend_hives" }, { 11.5, "hive_house", "home" }, { 14, "beekeeper", "tend_hives" }, { 17.5, "hive_house", "home" },
			} },
		},
	},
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
	orrin = SCHOLAR,
	ve_guard = GUARD, ve_servant = SWEEPER,
	lu_guard = GUARD, lu_guard_2 = { { 0, "fold" }, { 6, "stand" }, { 10, "fold" }, { 13, "stand" }, { 18, "fold" } }, lu_cleric = PRIEST, pell = PRIEST,
	hesper = SCHOLAR,
	-- Woods and fields: the old woman has no lane, the others have a day plan above and do this only until it runs. She is there at every hour, and a burning mound is watched day and night.
	wo_warner = { { 0, "warn_off" } },
	fi_shepherd = { { 0, "stand" }, { 5.5, "lean_crook" }, { 20.5, "stand" } },
	fi_binder = { { 0, "stand" }, { 6, "bind_sheaf" }, { 12, "fold" }, { 13, "bind_sheaf" }, { 18.5, "stand" } },
	fi_loader = { { 0, "stand" }, { 6.4, "load_sheaf" }, { 12, "fold" }, { 13.2, "load_sheaf" }, { 19, "stand" } },
	ww_stacker = { { 0, "stand" }, { 6, "stack_wood" }, { 11.5, "fold" }, { 13, "stack_wood" }, { 18, "stand" } },
	ww_watcher = { { 0, "fold" }, { 3, "lay_turf" }, { 4, "fold" }, { 8, "lay_turf" }, { 12, "fold" }, { 14, "lay_turf" }, { 17, "fold" }, { 22, "lay_turf" }, { 23, "fold" } },
	ww_raker = { { 0, "stand" }, { 7, "rake_coal" }, { 12, "fold" }, { 13.3, "rake_coal" }, { 17.5, "stand" } },
	ww_beekeeper = { { 0, "stand" }, { 7.5, "tend_hives" }, { 11.5, "stand" }, { 14, "tend_hives" }, { 17.5, "stand" } },
}

return { towns = towns, standing = standing, walk = WALK }
]=] },
	{ where = "shared", name = "LifeFx", known = { 987463273, 1047928461, 1436634715, 1687600317 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: the small things around daily life on this client: tools in hands, sparks and straw, smoke from the chimneys and
--   the flicker of the hearth. All of it near the camera only and thinner on the lower quality levels.
-- Dependencies: LifeProps, LifeActs, LifeMaps, LoreUiConfig beside it; QualityService; ReplicatedStorage.LifePropModels (models, optional).
-- Public API: haul(net, hands, hour, t, eye): a full net on a rope between many hands (LifeData haul), its way up the sand by the hour;
--   hold(model, tool?, set?, more?): what somebody has in hand and in front of them, more = a list of further things (attribute Slot = which one it is);
--   along(model, other?, walked, stride): a load shared with somebody in line with them, a tub that sways, a barrel turned by the studs walked; burst(kind, cf): sparks or straw once;
--   loose(name), plain(name, size, color), seat(name, scale), sizeOf(name): things LifeWork moves; inHand(model): what M.hold gave them;
--   fetch(model, days): a tiny copy of everything somebody has in hand on those days, hidden in their chest: the engine loads a picture only
--     once it is drawn, so without it a tool is grey for its first second (PreloadAsync does not help, tried Dec 24);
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

type Held = { tool: string?, set: string?, more: { string }?, made: { BasePart } }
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
		p.Material = def.box.glow and Enum.Material.Neon or def.box.wood and Enum.Material.WoodPlanks or Enum.Material.SmoothPlastic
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

function M.hold(model: Model, tool: string?, set: string?, more: { string }?)
	local h = held[model]
	if h and h.tool == tool and h.set == set and h.more == more or not h and not tool and not set then
		return
	end
	if h then
		for _, p in ipairs(h.made) do
			p:Destroy()
		end
	end
	local made = {}
	local names = { tool or "", set or "" }
	for _, name in ipairs(more or {}) do
		table.insert(names, name)
	end
	for i, name in ipairs(names) do
		local p = name ~= "" and make(name, model)
		if p then
			p:SetAttribute("Slot", i)
			table.insert(made, p)
		end
	end
	held[model] = if tool or set then { tool = tool, set = set, more = more, made = made } else nil :: any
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

local NEAR = 0.05 -- size of the hidden copies
local asked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function M.fetch(model: Model, days: { any })
	local chest = model:FindFirstChild("UpperTorso") :: BasePart?
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	if asked[model] or not chest or not folder then
		return
	end
	asked[model] = true
	local has: { [string]: boolean } = {}
	local function want(name: string?)
		local def = name and Props[name]
		local source = def and def.model and not has[def.model] and folder:FindFirstChild(def.model)
		if not source then
			return
		end
		has[def.model] = true
		local p = source:Clone() :: BasePart
		p.Name, p.Size = "LifePropSoon", source.Size * NEAR
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = chest, p
		weld.Parent = p
		p.LocalTransparencyModifier = chest.LocalTransparencyModifier -- somebody indoors stays unseen
		p.Parent = model
	end
	local function act(name: string?)
		local a = name and Acts[name]
		if a then
			want(a.tool)
			want(a.set)
			for _, more in ipairs(a.more or {}) do
				want(more)
			end
		end
	end
	for _, day in ipairs(days) do
		for _, stop in ipairs(day) do
			act(stop.act)
			act(Acts[stop.act] and Acts[stop.act].after)
			act(stop.carry and "carry_" .. stop.carry)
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

-- The same for things other modules move (LifeWork): one of its own in the world, how it sits round its own zero, and its true size.
function M.loose(name: string): BasePart?
	local p = loose(name, workspace)
	if p then
		p.Name = name
	end
	return p
end

function M.seat(name: string, scale: number): CFrame
	local def = Props[name]
	return CFrame.new(def.at[1] * scale, def.at[2] * scale, def.at[3] * scale) * CFrame.Angles(math.rad(def.turn[1]), math.rad(def.turn[2]), math.rad(def.turn[3]))
end

function M.sizeOf(name: string): Vector3
	local folder = ReplicatedStorage:FindFirstChild("LifePropModels")
	local source = folder and folder:FindFirstChild(Props[name].model) :: BasePart?
	return if source then source.Size else Vector3.one
end

function M.plain(name: string, size: Vector3, color: Color3): BasePart
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, color, Enum.Material.Wood
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency = true, false, false, false, false, 1
	p.Parent = workspace
	return p
end

-- What somebody holds, for work that says where it goes (LifeActs hands): attribute Slot = 1 tool, 2 set, then more.
function M.inHand(model: Model): { BasePart }
	local h = held[model]
	return h and h.made or {}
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
	{ where = "shared", name = "LifeMaps", known = { 164012398, 572014126, 1395685067, 1492929146, 1516425149, 1914299157, 2136119855 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: the spots and lanes of each town that has a daily life. Made by tools/build_life_map.py from the map's own
--   <town>-life.json: never edit by hand.
-- Dependencies: none (pure data). Public API: returns { [town] = { spots, lanes, graze, smoke, fire, work } }:
--   graze = animals that wander between a few places, smoke = chimneys, fire = the hearth's flickering light,
--   work = the ways of things people move (LifeWork): roll = the middle of the trunk from the skids into the water, feed = where the next one comes from, raft = its middle.
return {
	astorre = {
		spots = {
			{ id = "keeper_bread", x = -2416.6, y = 41.7, z = 23813.3, yaw = 201 },
			{ id = "stall_bread", x = -2412.6, y = 40.4, z = 23821.4, yaw = 21 },
			{ id = "keeper_cloth", x = -2403.5, y = 41.7, z = 23808.3, yaw = 201 },
			{ id = "stall_cloth", x = -2399.6, y = 40.4, z = 23816.4, yaw = 21 },
			{ id = "keeper_fruit", x = -2377.4, y = 41.7, z = 23798.3, yaw = 201 },
			{ id = "stall_fruit", x = -2373.4, y = 40.4, z = 23806.4, yaw = 21 },
			{ id = "keeper_cheese", x = -2364.3, y = 40.4, z = 23793.3, yaw = 201 },
			{ id = "stall_cheese", x = -2360.3, y = 40.4, z = 23801.4, yaw = 21 },
			{ id = "keeper_tools", x = -2336.5, y = 40.4, z = 23871.7, yaw = 21 },
			{ id = "stall_tools", x = -2338.9, y = 40.4, z = 23863, yaw = 201 },
			{ id = "keeper_lamps", x = -2323.4, y = 40.4, z = 23866.7, yaw = 21 },
			{ id = "stall_lamps", x = -2325.9, y = 40.4, z = 23858, yaw = 201 },
			{ id = "aesir", x = -2400.8, y = 40.4, z = 23858.2, yaw = 277 },
			{ id = "fitter", x = -2392.8, y = 41.5, z = 23858.1, yaw = 254 },
			{ id = "carry_from", x = -2337.6, y = 40.4, z = 23824, yaw = 297 },
			{ id = "carry_to", x = -2353.6, y = 40.4, z = 23836.3, yaw = 111 },
			{ id = "lane_square", x = -2408.8, y = 40, z = 23906.4, yaw = 291 },
			{ id = "lane_street", x = -2459, y = 40.5, z = 23920.9, yaw = 106 },
			{ id = "trophies", x = -2403.4, y = 40.4, z = 23839.4, yaw = 38 },
			{ id = "anvil", x = -2397.2, y = 40.4, z = 23864.7, yaw = 128 },
			{ id = "scales_weigher", x = -2369.4, y = 41.5, z = 23832.7, yaw = 232 },
			{ id = "scales_owner", x = -2379.4, y = 41.5, z = 23836.7, yaw = 207 },
			{ id = "wagon", x = -2334.1, y = 40.5, z = 23824.8, yaw = 308 },
			{ id = "oxen", x = -2338.3, y = 40.4, z = 23834.5, yaw = 317 },
			{ id = "iron", x = -2349.4, y = 40.4, z = 23817.8, yaw = 280 },
			{ id = "trough", x = -2361.3, y = 40.4, z = 23880.1, yaw = 195 },
			{ id = "table_1", x = -2399.4, y = 40.4, z = 23883.5, yaw = 201, seat = 2 },
			{ id = "table_2", x = -2395.7, y = 40.4, z = 23882, yaw = 201, seat = 2 },
			{ id = "table_3", x = -2397.3, y = 40.4, z = 23888.9, yaw = 21, seat = 2 },
			{ id = "table_4", x = -2393.6, y = 40.4, z = 23887.5, yaw = 21, seat = 2 },
			{ id = "table_5", x = -2395.1, y = 40.4, z = 23894.7, yaw = 201, seat = 2 },
			{ id = "table_6", x = -2391.4, y = 40.4, z = 23893.2, yaw = 201, seat = 2 },
			{ id = "table_7", x = -2393.1, y = 40.4, z = 23900.1, yaw = 21, seat = 2 },
			{ id = "table_8", x = -2389.3, y = 40.4, z = 23898.7, yaw = 21, seat = 2 },
			{ id = "fire", x = -2383.1, y = 40.4, z = 23884.6, yaw = 133 },
			{ id = "tree_seat_1", x = -2345.8, y = 40.4, z = 23785.1, yaw = 156 },
			{ id = "door_1", x = -2291.1, y = 40, z = 23846.4, yaw = 217 },
			{ id = "door_2", x = -2329.1, y = 40.4, z = 23790.3, yaw = 304 },
			{ id = "door_3", x = -2429.6, y = 40, z = 23870.9, yaw = 100 },
			{ id = "door_4", x = -2416.8, y = 40.5, z = 23915, yaw = 190 },
			{ id = "door_5", x = -2399.3, y = 40.4, z = 23901, yaw = 195 },
			{ id = "door_6", x = -2301.7, y = 40.4, z = 23864.8, yaw = 211 },
			{ id = "door_7", x = -2358.2, y = 40.6, z = 23775.4, yaw = 301 },
			{ id = "door_8", x = -2335, y = 40.4, z = 23775.3, yaw = 302 },
			{ id = "door_9", x = -2417.8, y = 40, z = 23894, yaw = 90 },
			{ id = "door_10", x = -2423, y = 40, z = 23789.9, yaw = 0 },
			{ id = "aesir_fit", x = -2388.9, y = 40.4, z = 23856.7, yaw = 197 },
			{ id = "bell_porch", x = -2530, y = 41.1, z = 23960, yaw = 307 },
			{ id = "lift_desk", x = -2457, y = 40.5, z = 23925, yaw = 106 },
			{ id = "warden_post", x = -2341.1, y = 40.4, z = 23804.5, yaw = 135 },
			{ id = "wash_1", x = -2489, y = 40.9, z = 23888, yaw = 90 },
			{ id = "wash_2", x = -2489, y = 40.9, z = 23894, yaw = 90 },
			{ id = "wash_3", x = -2489, y = 40.9, z = 23900, yaw = 90 },
			{ id = "cloth_show", x = -2399.6, y = 40.4, z = 23816.4, yaw = 201 },
			{ id = "cloth_buyer", x = -2402.3, y = 40.4, z = 23819.3, yaw = 291 },
		},
		lanes = {
			{ { -2373, 40.4, 23806 }, { -2373, 40.4, 23808 }, { -2376, 40.4, 23813 }, { -2376, 40.4, 23816 }, { -2389, 40.4, 23829 }, { -2391, 40.4, 23833 }, { -2390, 40.4, 23846 }, { -2389, 40.4, 23847 } },
			{ { -2334, 40.5, 23825 }, { -2338, 40.4, 23824 }, { -2341, 40.4, 23823 }, { -2349, 40.4, 23823 }, { -2354, 40.4, 23823 }, { -2358, 40.4, 23822 }, { -2362, 40.4, 23819 }, { -2372, 40.4, 23819 }, { -2376, 40.4, 23816 } },
			{ { -2361, 40.4, 23880 }, { -2363, 40.4, 23877 }, { -2381, 40.4, 23859 }, { -2384, 40.4, 23855 }, { -2387, 40.4, 23849 }, { -2389, 40.4, 23847 } },
			{ { -2399, 40.4, 23883 }, { -2399, 40.4, 23882 }, { -2399, 40.4, 23878 }, { -2391, 40.4, 23872 }, { -2390, 40.4, 23872 }, { -2389, 40.4, 23871 }, { -2387, 40.4, 23865 }, { -2381, 40.4, 23859 } },
			{ { -2417, 40.4, 23813 }, { -2416, 40.4, 23809 }, { -2413, 40.4, 23806 }, { -2405, 40.4, 23805 }, { -2398, 40.4, 23802 }, { -2391, 40.4, 23802 }, { -2381, 40.4, 23810 }, { -2377, 40.4, 23812 }, { -2376, 40.4, 23813 } },
			{ { -2413, 40.4, 23821 }, { -2400, 40.4, 23820 }, { -2396, 40.4, 23821 }, { -2389, 40.4, 23829 } },
			{ { -2404, 40.4, 23808 }, { -2405, 40.4, 23805 } },
			{ { -2400, 40.4, 23816 }, { -2400, 40.4, 23820 } },
			{ { -2377, 40.4, 23798 }, { -2380, 40.4, 23795 }, { -2387, 40.4, 23796 }, { -2391, 40.4, 23802 } },
			{ { -2364, 40.4, 23793 }, { -2379, 40.4, 23794 }, { -2380, 40.4, 23795 } },
			{ { -2360, 40.4, 23801 }, { -2360, 40.4, 23802 }, { -2364, 40.4, 23805 }, { -2373, 40.4, 23808 } },
			{ { -2336, 40.4, 23872 }, { -2340, 40.4, 23876 }, { -2341, 40.4, 23877 }, { -2351, 40.4, 23877 }, { -2362, 40.4, 23876 }, { -2363, 40.4, 23877 } },
			{ { -2339, 40.4, 23863 }, { -2343, 40.5, 23862 }, { -2351, 40.4, 23868 }, { -2351, 40.4, 23877 } },
			{ { -2323, 40.4, 23867 }, { -2333, 40.4, 23875 }, { -2340, 40.4, 23877 }, { -2341, 40.4, 23877 } },
			{ { -2326, 40.4, 23858 }, { -2331, 40.4, 23857 }, { -2338, 40.4, 23862 }, { -2339, 40.4, 23863 } },
			{ { -2401, 40.4, 23858 }, { -2403, 40.4, 23854 }, { -2402, 40.4, 23850 }, { -2400, 40.4, 23848 }, { -2390, 40.4, 23846 } },
			{ { -2393, 40.4, 23857 }, { -2385, 40.4, 23856 }, { -2384, 40.4, 23855 } },
			{ { -2338, 40.4, 23824 } },
			{ { -2354, 40.4, 23836 }, { -2354, 40.4, 23835 }, { -2354, 40.4, 23823 } },
			{ { -2409, 40, 23906 }, { -2409, 40.5, 23905 }, { -2409, 40.5, 23902 }, { -2410, 40.6, 23894 }, { -2411, 40.6, 23893 }, { -2413, 40.4, 23883 }, { -2410, 40.4, 23878 }, { -2400, 40.4, 23877 }, { -2399, 40.4, 23878 } },
			{ { -2459, 40.5, 23921 }, { -2444, 40.5, 23918 }, { -2440, 40.5, 23915 }, { -2422, 40.6, 23913 }, { -2419, 40.5, 23913 }, { -2409, 40.5, 23905 } },
			{ { -2403, 40.4, 23839 }, { -2400, 40.4, 23848 } },
			{ { -2397, 40.4, 23865 }, { -2401, 40.4, 23859 }, { -2401, 40.4, 23858 } },
			{ { -2369, 41.5, 23833 }, { -2371, 41.5, 23830 }, { -2372, 40.4, 23820 }, { -2372, 40.4, 23819 } },
			{ { -2379, 41.5, 23837 }, { -2371, 41.5, 23830 } },
			{ { -2338, 40.4, 23835 }, { -2354, 40.4, 23835 } },
			{ { -2349, 40.4, 23818 }, { -2349, 40.4, 23823 } },
			{ { -2396, 40.4, 23882 }, { -2399, 40.4, 23882 } },
			{ { -2397, 40.4, 23889 }, { -2398, 40.4, 23892 }, { -2402, 40.4, 23898 }, { -2408, 40.5, 23902 }, { -2409, 40.5, 23902 } },
			{ { -2394, 40.4, 23887 }, { -2397, 40.4, 23889 } },
			{ { -2395, 40.4, 23895 }, { -2398, 40.4, 23892 } },
			{ { -2391, 40.4, 23893 }, { -2395, 40.4, 23895 } },
			{ { -2393, 40.4, 23900 }, { -2396, 40.4, 23901 }, { -2399, 40.4, 23900 }, { -2400, 40.4, 23900 }, { -2402, 40.4, 23898 } },
			{ { -2389, 40.4, 23899 }, { -2393, 40.4, 23900 } },
			{ { -2383, 40.4, 23885 }, { -2385, 40.4, 23875 }, { -2389, 40.4, 23871 } },
			{ { -2346, 40.4, 23785 }, { -2349, 40.4, 23788 }, { -2349, 40.4, 23789 }, { -2351, 40.4, 23793 }, { -2352, 40.4, 23798 }, { -2357, 40.4, 23802 }, { -2360, 40.4, 23802 } },
			{ { -2291, 40, 23846 }, { -2301, 40, 23848 }, { -2308, 40.4, 23855 }, { -2324, 40.4, 23856 }, { -2326, 40.4, 23858 } },
			{ { -2329, 40.6, 23790 }, { -2336, 40.4, 23791 }, { -2349, 40.4, 23789 } },
			{ { -2430, 40, 23871 }, { -2416, 40.4, 23872 }, { -2410, 40.4, 23878 } },
			{ { -2417, 40.5, 23915 }, { -2419, 40.5, 23913 } },
			{ { -2399, 40.4, 23901 }, { -2399, 40.4, 23900 } },
			{ { -2302, 40.4, 23865 }, { -2308, 40.4, 23859 }, { -2308, 40.4, 23855 } },
			{ { -2358, 40.6, 23775 }, { -2357, 40.4, 23780 }, { -2349, 40.4, 23788 } },
			{ { -2335, 40.4, 23775 }, { -2336, 40.4, 23791 } },
			{ { -2418, 40, 23894 }, { -2411, 40.6, 23893 } },
			{ { -2423, 40, 23790 }, { -2413, 40.4, 23806 } },
			{ { -2457, 40.5, 23925 }, { -2459, 40.5, 23921 } },
			{ { -2489, 40.9, 23900 }, { -2484, 40.9, 23904 }, { -2470, 40.9, 23918 }, { -2459, 40.5, 23921 } },
			{ { -2489, 40.9, 23894 }, { -2484, 40.9, 23897 }, { -2484, 40.9, 23904 } },
			{ { -2489, 40.9, 23888 }, { -2484, 40.9, 23891 }, { -2484, 40.9, 23897 } },
			{ { -2530, 41.1, 23960 }, { -2520, 41.1, 23955 }, { -2480, 40.9, 23932 }, { -2470, 40.9, 23918 } },
			{ { -2341, 40.4, 23805 }, { -2352, 40.4, 23798 } },
			{ { -2390, 40.4, 23857 }, { -2385, 40.4, 23856 } },
			{ { -2402.3, 40.4, 23819.3 }, { -2400, 40.4, 23820 } },
		},
		graze = {
		},
		smoke = {
		},
	},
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
	axholm = {
		spots = {
			{ id = "split", x = -12120, y = 104, z = -3862, yaw = 0 },
			{ id = "oars", x = -12104, y = 104, z = -3857, yaw = 0 },
			{ id = "tar", x = -12084.1, y = 104, z = -3856.5, yaw = 51 },
			{ id = "masts_1", x = -12139.7, y = 104, z = -3859, yaw = 83 },
			{ id = "masts_2", x = -12138.4, y = 104, z = -3869, yaw = 83 },
			{ id = "oars_talk", x = -12109.5, y = 104, z = -3859.5, yaw = 246 },
			{ id = "load_yard", x = -12138, y = 104, z = -3888, yaw = 186 },
			{ id = "load_gate", x = -12181, y = 104.7, z = -4096, yaw = 270 },
			{ id = "chips", x = -12112, y = 104, z = -3872, yaw = 127 },
			{ id = "pot", x = -12094.6, y = 104, z = -3913.4, yaw = 260 },
			{ id = "bench_1a", x = -12080, y = 104, z = -3903.9, yaw = 20, seat = 1.2 },
			{ id = "bench_1b", x = -12083, y = 104, z = -3902.9, yaw = 20, seat = 1.2 },
			{ id = "bench_2a", x = -12092.6, y = 104, z = -3904.5, yaw = 303, seat = 1.2 },
			{ id = "bench_2b", x = -12094.4, y = 104, z = -3907.1, yaw = 303, seat = 1.2 },
			{ id = "fire_1", x = -12087.1, y = 104, z = -3903.5, yaw = 342 },
			{ id = "fire_2", x = -12077.1, y = 104, z = -3907.3, yaw = 60 },
			{ id = "fire_3", x = -12076, y = 104, z = -3911.6, yaw = 90 },
			{ id = "fire_4", x = -12077.1, y = 105, z = -3915.8, yaw = 120 },
			{ id = "fire_5", x = -12080.2, y = 105, z = -3919, yaw = 150 },
			{ id = "hall_step", x = -12129.3, y = 104, z = -3902.3, yaw = 145, seat = 1.1 },
			{ id = "hall_in", x = -12124.1, y = 105.6, z = -3901.9, yaw = 325 },
			{ id = "step_front", x = -12131.6, y = 104.4, z = -3894.7, yaw = 334 },
			{ id = "well", x = -12072, y = 104, z = -3933, yaw = 0 },
			{ id = "pot_water", x = -12095.4, y = 104, z = -3917.6, yaw = 241 },
			{ id = "tar_water", x = -12080, y = 104, z = -3858.5, yaw = 95 },
			{ id = "gate_1", x = -12186, y = 104.9, z = -4113.5, yaw = 23 },
			{ id = "gate_2", x = -12203.5, y = 104, z = -4106.5, yaw = 266 },
			{ id = "gate_in", x = -12200, y = 104.9, z = -4118.5, yaw = 202 },
			{ id = "gate_talk", x = -12197.5, y = 104.9, z = -4106.2, yaw = 87 },
			{ id = "furs", x = -12062.5, y = 104, z = -3907, yaw = 0 },
			{ id = "furs_front", x = -12057, y = 104.9, z = -3911.8, yaw = 180 },
			{ id = "sail", x = -12036, y = 104, z = -3906.3, yaw = 0, seat = 1.2 },
			{ id = "wagon", x = -12199, y = 105, z = -4036, yaw = 236 },
			{ id = "wagon_step", x = -12191.5, y = 104, z = -4036.2, yaw = 23 },
			{ id = "board", x = -12198.4, y = 105, z = -4039.8, yaw = 298 },
			{ id = "bed_1", x = -12200.2, y = 104, z = -3945.4, yaw = 90 },
			{ id = "bed_2", x = -12200.2, y = 104, z = -3941.4, yaw = 90 },
			{ id = "nursery_1", x = -12206, y = 104, z = -3785, yaw = 68 },
			{ id = "row_1", x = -12200, y = 104, z = -3782.4, yaw = 172 },
			{ id = "row_2", x = -12210, y = 104, z = -3781.4, yaw = 172 },
			{ id = "play_1", x = -12166, y = 104, z = -3930, yaw = 0 },
			{ id = "play_2", x = -12163, y = 104, z = -3920, yaw = 0 },
			{ id = "boat", x = -12084.7, y = 104, z = -3905.5, yaw = 213 },
			{ id = "wool", x = -12080.4, y = 104, z = -3906.9, yaw = 187 },
			{ id = "wood_1", x = -12093.5, y = 104, z = -3964.2, yaw = 23 },
			{ id = "wood_2", x = -12167.3, y = 104, z = -3976.5, yaw = 203 },
			{ id = "wood_3", x = -12056.6, y = 104, z = -3950.3, yaw = 267 },
			{ id = "wood_4", x = -12033, y = 104, z = -3949.8, yaw = 267 },
			{ id = "wood_5", x = -12059.5, y = 104, z = -3888.4, yaw = 273 },
			{ id = "wood_6", x = -12228, y = 104, z = -3911, yaw = 0 },
			{ id = "door_1", x = -12046.5, y = 104.4, z = -3931.1, yaw = 357 },
			{ id = "door_2", x = -12133.1, y = 104.4, z = -4003.6, yaw = 293 },
			{ id = "door_3", x = -12142.4, y = 104.4, z = -4025, yaw = 293 },
			{ id = "door_4", x = -12164.6, y = 104.4, z = -4015.4, yaw = 113 },
			{ id = "door_5", x = -12146.5, y = 104.4, z = -3973.6, yaw = 113 },
			{ id = "door_6", x = -12116.8, y = 104.4, z = -3965.9, yaw = 293 },
			{ id = "door_7", x = -12023, y = 104.4, z = -3930, yaw = 357 },
			{ id = "door_8", x = -12024.1, y = 104.4, z = -3905.8, yaw = 177 },
			{ id = "door_9", x = -12001, y = 104.4, z = -3928.9, yaw = 357 },
			{ id = "door_10", x = -12002.1, y = 104.4, z = -3904.8, yaw = 177 },
			{ id = "door_11", x = -12247.6, y = 104.4, z = -3943.4, yaw = 270 },
			{ id = "door_12", x = -12247.6, y = 104.4, z = -3921.4, yaw = 270 },
			{ id = "door_13", x = -12247.6, y = 104.4, z = -3900.9, yaw = 270 },
			{ id = "door_14", x = -12150.7, y = 104.4, z = -4044.2, yaw = 293 },
		},
		lanes = {
			{ { -12194, 104.8, -4114 }, { -12134, 104.9, -3975 } },
			{ { -12134, 104.9, -3975 }, { -12125, 105, -3957 } },
			{ { -12125, 105, -3957 }, { -12116.7, 105, -3954.9 }, { -12116.5, 104, -3954.9 }, { -12089, 104, -3948 }, { -12092, 104, -3938 } },
			{ { -12091.2, 104, -3940.5 }, { -12081, 104, -3934 }, { -12075.7, 104, -3928.7 }, { -12075.5, 105, -3928.5 }, { -12068, 105, -3921 } },
			{ { -12068, 105, -3921 }, { -11965, 105, -3917 } },
			{ { -12068, 105, -3921 }, { -12070.2, 105, -3912.5 }, { -12070.3, 104, -3912.3 }, { -12074, 104, -3898 } },
			{ { -12074, 104, -3898 }, { -12095, 104, -3880 } },
			{ { -12095, 104, -3880 }, { -12130, 104, -3886 } },
			{ { -12130, 104, -3886 }, { -12150, 104, -3940 } },
			{ { -12150, 104, -3940 }, { -12132.6, 104, -3952.3 }, { -12132.4, 105, -3952.4 }, { -12125.2, 105, -3957.4 } },
			{ { -12130, 104, -3886 }, { -12165, 104, -3884 } },
			{ { -12165, 104, -3884 }, { -12229, 104, -3860 }, { -12237.4, 104, -3866.5 }, { -12237.6, 104.4, -3866.6 }, { -12241.4, 104.4, -3869.5 }, { -12241.6, 105.1, -3869.7 }, { -12242, 105.1, -3870 }, { -12242.2, 105.1, -3870.5 }, { -12242.3, 104, -3870.7 }, { -12242.4, 104, -3870.9 }, { -12242.5, 105.1, -3871.2 }, { -12243, 105.1, -3872.3 }, { -12243.1, 104, -3872.5 }, { -12243.4, 104, -3873.2 }, { -12243.5, 105.1, -3873.5 }, { -12243.9, 105.1, -3874.4 }, { -12244.1, 104, -3874.6 }, { -12244.5, 104, -3875.5 }, { -12244.6, 105, -3875.8 }, { -12244.9, 105, -3876.5 }, { -12245, 104, -3876.7 }, { -12245.5, 104, -3877.8 }, { -12245.6, 105, -3878.1 }, { -12246.2, 105, -3879.5 }, { -12246.3, 104, -3879.7 }, { -12246.4, 104, -3879.9 }, { -12246.5, 105, -3880.2 }, { -12247, 104.9, -3881.3 }, { -12247.1, 104, -3881.5 }, { -12247.4, 104, -3882.2 }, { -12247.5, 104.9, -3882.5 }, { -12247.9, 104.9, -3883.4 }, { -12248.1, 104, -3883.6 }, { -12248.5, 104, -3884.5 }, { -12248.6, 104.9, -3884.8 }, { -12248.9, 104.9, -3885.5 }, { -12249, 104, -3885.7 }, { -12249.5, 104, -3886.8 }, { -12249.6, 104.9, -3887.1 }, { -12250, 104.9, -3888 } },
			{ { -12250, 104.9, -3888 }, { -12250, 104.9, -3888.5 }, { -12250.1, 104, -3888.7 }, { -12251, 104, -3898.5 }, { -12251, 104.4, -3898.7 }, { -12251.5, 104.4, -3903.4 }, { -12251.5, 105, -3903.7 }, { -12256, 104.9, -3950 } },
			{ { -12256, 104.9, -3950 }, { -12232.6, 104.9, -3995.7 }, { -12232.5, 104.4, -3995.9 }, { -12232.2, 104.4, -3996.4 }, { -12232.1, 104.9, -3996.6 }, { -12231.6, 104.9, -3997.7 }, { -12231.4, 104.4, -3997.9 }, { -12231.2, 104.4, -3998.4 }, { -12231.1, 104.9, -3998.6 }, { -12230.5, 104.9, -3999.7 }, { -12230.4, 104, -3999.9 }, { -12230.2, 104, -4000.4 }, { -12230.1, 104.9, -4000.6 }, { -12229.5, 104.9, -4001.7 }, { -12229.4, 104, -4001.9 }, { -12229.2, 104, -4002.4 }, { -12229, 104.9, -4002.6 }, { -12228.6, 104.9, -4003.5 }, { -12228.5, 104, -4003.7 }, { -12227.1, 104, -4006.4 }, { -12227, 105, -4006.6 }, { -12215, 104.9, -4030 } },
			{ { -12215, 104.9, -4030 }, { -12204.7, 105, -4042.4 }, { -12204.5, 104, -4042.6 }, { -12204.4, 105, -4042.8 }, { -12203.9, 105, -4043.4 }, { -12203.7, 104, -4043.5 }, { -12203.5, 104, -4043.7 }, { -12203.4, 105, -4043.9 }, { -12203.1, 105, -4044.3 }, { -12202.9, 104, -4044.5 }, { -12202.6, 104, -4044.9 }, { -12202.4, 105, -4045.1 }, { -12202.1, 105, -4045.5 }, { -12201.9, 104, -4045.7 }, { -12201.6, 104, -4046.1 }, { -12201.5, 105, -4046.3 }, { -12201.3, 105, -4046.5 }, { -12201.1, 104, -4046.6 }, { -12200.6, 104, -4047.2 }, { -12200.5, 104.9, -4047.4 }, { -12200.3, 104, -4047.6 }, { -12200, 104, -4048 }, { -12199.5, 104, -4048.1 }, { -12199.3, 104.9, -4048.2 }, { -12169.6, 104.9, -4057.4 } },
			{ { -11965, 105, -3917 }, { -11967.5, 104.9, -3924.1 }, { -11967.5, 104, -3924.3 }, { -11968.3, 104, -3926.5 }, { -11968.4, 104.9, -3926.7 }, { -11968.4, 104.9, -3926.9 }, { -11968.5, 104, -3927.2 }, { -11993.2, 104, -3998.4 }, { -11993.3, 105, -3998.6 }, { -11993.4, 105, -3999.1 }, { -11993.5, 104, -3999.3 }, { -11993.9, 104, -4000.5 }, { -11994, 105, -4000.7 }, { -12000, 104.9, -4018 } },
			{ { -12000, 104.9, -4018 }, { -12011.4, 105, -4024.3 }, { -12011.6, 104, -4024.4 }, { -12042.5, 104, -4041.5 }, { -12042.7, 104.4, -4041.6 }, { -12047.3, 104.4, -4044.1 }, { -12047.5, 104, -4044.3 }, { -12074.5, 104, -4059.2 }, { -12074.7, 104.4, -4059.3 }, { -12074.9, 104.4, -4059.4 }, { -12075.1, 104.9, -4059.5 }, { -12076, 104.9, -4060 }, { -12090, 105, -4066 } },
			{ { -12090, 105, -4066 }, { -12111, 104.9, -4075 }, { -12168.4, 104.9, -4054.6 } },
			{ { -12128.2, 104.4, -3894.8 }, { -12131.3, 104.4, -3893.2 }, { -12131.6, 104, -3893.1 }, { -12132.4, 104, -3892.6 } },
			{ { -12128.2, 104.4, -3894.8 }, { -12125.5, 104.5, -3899.5 }, { -12125.4, 105.1, -3899.7 }, { -12124.6, 105.1, -3901 }, { -12124.5, 105.6, -3901.2 }, { -12124.1, 105.6, -3901.9 } },
			{ { -12131.2, 104.4, -3897.5 }, { -12131.5, 104.4, -3897.1 }, { -12131.7, 104, -3896.9 }, { -12133.3, 104, -3894.9 } },
			{ { -12131.2, 104.4, -3897.5 }, { -12131.1, 104, -3897.7 }, { -12130.4, 104, -3899.4 }, { -12130.3, 104.5, -3899.6 }, { -12129.7, 104.5, -3901.3 }, { -12129.6, 104, -3901.6 }, { -12129.5, 105.1, -3901.8 }, { -12129.3, 105.1, -3902.3 } },
			{ { -12120, 104, -3862 }, { -12114, 104, -3864 }, { -12113.7, 104, -3883.2 } },
			{ { -12104, 104, -3857 }, { -12114, 104, -3864 } },
			{ { -12084.1, 104, -3856.5 }, { -12093, 104, -3854 }, { -12104, 104, -3857 } },
			{ { -12139.7, 104, -3859 }, { -12120, 104, -3862 } },
			{ { -12138.4, 104, -3869 }, { -12136.2, 104, -3859.5 } },
			{ { -12138, 104, -3888 }, { -12138, 104, -3885.5 } },
			{ { -12181, 104.7, -4096 }, { -12185.5, 104.7, -4094.2 } },
			{ { -12112, 104, -3872 }, { -12113.9, 104, -3871.6 } },
			{ { -12094.6, 104, -3913.4 }, { -12081.6, 104, -3924.7 }, { -12081.5, 105, -3924.8 }, { -12077.3, 105, -3928.5 }, { -12077.1, 104, -3928.6 }, { -12076.3, 104, -3929.3 } },
			{ { -12080, 104, -3903.9 }, { -12072.6, 104, -3903.4 } },
			{ { -12083, 104, -3902.9 }, { -12076.7, 104, -3895.7 } },
			{ { -12092.6, 104, -3904.5 }, { -12083, 104, -3900 }, { -12081.7, 104, -3901.4 } },
			{ { -12094.4, 104, -3907.1 }, { -12094.6, 104, -3913.4 } },
			{ { -12087.1, 104, -3903.5 }, { -12088.5, 104, -3902.6 } },
			{ { -12077.1, 104, -3907.3 }, { -12076.3, 104, -3903.6 } },
			{ { -12076, 104, -3911.6 }, { -12072.8, 104, -3912.5 }, { -12072.5, 105, -3912.5 }, { -12070, 105, -3913.2 } },
			{ { -12077.1, 105, -3915.8 }, { -12076.3, 105, -3912.6 }, { -12076.2, 104, -3912.3 }, { -12076, 104, -3911.6 } },
			{ { -12080.2, 105, -3919 }, { -12077.1, 105, -3915.8 } },
			{ { -12131.6, 104.4, -3894.7 }, { -12132.5, 104.4, -3894.8 }, { -12132.7, 104, -3894.8 }, { -12133.3, 104, -3894.9 } },
			{ { -12072, 104, -3933 }, { -12076.3, 104, -3929.3 } },
			{ { -12095.4, 104, -3917.6 }, { -12093.1, 104, -3914.7 } },
			{ { -12080, 104, -3858.5 }, { -12084.1, 104, -3856.5 } },
			{ { -12186, 104.9, -4113.5 }, { -12193.4, 104.9, -4112.6 } },
			{ { -12203.5, 104, -4106.5 }, { -12200.6, 104, -4108.5 }, { -12200.3, 104.9, -4108.6 }, { -12193.6, 104.9, -4113.1 } },
			{ { -12200, 104.9, -4118.5 }, { -12195.8, 104.9, -4111.6 } },
			{ { -12197.5, 104.9, -4106.2 }, { -12199.2, 104.9, -4109.4 } },
			{ { -12062.5, 104, -3907 }, { -12071.3, 104, -3908.3 } },
			{ { -12057, 104.9, -3911.8 }, { -12055, 104.9, -3920.5 } },
			{ { -12036, 104, -3906.3 }, { -12033.9, 104, -3910.3 }, { -12033.7, 105, -3910.5 }, { -12029, 104.9, -3919.5 } },
			{ { -12199, 105, -4036 }, { -12206.2, 105, -4040.6 } },
			{ { -12191.5, 104, -4036.2 }, { -12196.4, 104, -4033.8 }, { -12196.6, 105, -4033.7 }, { -12196.8, 105, -4033.6 }, { -12197.1, 104, -4033.5 }, { -12198, 104, -4033 }, { -12198.3, 104, -4033.4 }, { -12198.4, 105, -4033.6 }, { -12200.7, 105, -4037.1 } },
			{ { -12198.4, 105, -4039.8 }, { -12201.5, 105, -4037.6 } },
			{ { -12200.2, 104, -3945.4 }, { -12190, 104, -3943 }, { -12149.8, 104, -3939.5 } },
			{ { -12200.2, 104, -3941.4 }, { -12196.1, 104, -3944.4 } },
			{ { -12206, 104, -3785 }, { -12210.8, 104, -3806.5 }, { -12210.9, 106.5, -3806.7 }, { -12215, 106.3, -3825 }, { -12215.9, 106.2, -3827.3 }, { -12216, 104, -3827.6 }, { -12228.5, 104, -3860.2 } },
			{ { -12200, 104, -3782.4 }, { -12206, 104, -3785 } },
			{ { -12210, 104, -3781.4 }, { -12204.6, 104, -3784.4 } },
			{ { -12166, 104, -3930 }, { -12166.4, 104, -3941 } },
			{ { -12163, 104, -3920 }, { -12166, 104, -3930 } },
			{ { -12084.7, 104, -3905.5 }, { -12087.1, 104, -3903.5 } },
			{ { -12080.4, 104, -3906.9 }, { -12077.1, 104, -3907.3 } },
			{ { -12093.5, 104, -3964.2 }, { -12095.3, 104, -3949.6 } },
			{ { -12167.3, 104, -3976.5 }, { -12148.6, 104, -3988.1 }, { -12148.4, 105, -3988.3 }, { -12141.5, 105, -3992.5 } },
			{ { -12056.6, 104, -3950.3 }, { -12057.7, 104, -3927.7 }, { -12057.7, 104.9, -3927.4 }, { -12058, 104.9, -3920.6 } },
			{ { -12033, 104, -3949.8 }, { -12035, 104, -3934 }, { -12035.3, 104, -3926.7 }, { -12035.3, 105, -3926.5 }, { -12035.5, 105, -3919.7 } },
			{ { -12059.5, 104, -3888.4 }, { -12073.4, 104, -3900.4 } },
			{ { -12228, 104, -3911 }, { -12251.5, 104, -3911 }, { -12251.7, 104.9, -3911 }, { -12252.2, 104.9, -3911 } },
			{ { -12046.5, 104.4, -3931.1 }, { -12046.9, 104.4, -3926.5 }, { -12046.9, 105, -3926.3 }, { -12047.5, 105, -3920.2 } },
			{ { -12133.1, 104.4, -4003.6 }, { -12136.4, 104.4, -4001.3 }, { -12136.7, 104.9, -4001.2 }, { -12143.3, 105, -3996.6 } },
			{ { -12142.4, 104.4, -4025 }, { -12145.5, 104.4, -4022.8 }, { -12145.7, 105, -4022.7 }, { -12152.5, 105, -4017.8 } },
			{ { -12164.6, 104.4, -4015.4 }, { -12161.7, 104.4, -4017.8 }, { -12161.5, 105, -4017.9 }, { -12154.9, 105, -4023.3 } },
			{ { -12146.5, 104.4, -3973.6 }, { -12143.5, 104.4, -3976 }, { -12143.3, 105, -3976.2 }, { -12136.8, 105, -3981.4 } },
			{ { -12116.8, 104.4, -3965.9 }, { -12120.4, 104.4, -3963.6 }, { -12120.6, 105, -3963.4 }, { -12126.4, 105, -3959.7 } },
			{ { -12023, 104.4, -3930 }, { -12023.2, 104.4, -3925.7 }, { -12023.2, 104.9, -3925.4 }, { -12023.5, 104.9, -3919.3 } },
			{ { -12024.1, 104.4, -3905.8 }, { -12026.4, 104.4, -3907.8 }, { -12026.5, 104, -3908 }, { -12029.4, 104, -3910.5 }, { -12029.6, 105, -3910.6 }, { -12032.4, 105, -3913.1 } },
			{ { -12001, 104.4, -3928.9 }, { -12001.2, 104.4, -3924.6 }, { -12001.2, 105, -3924.3 }, { -12001.5, 105, -3918.4 } },
			{ { -12002.1, 104.4, -3904.8 }, { -12002.1, 104.4, -3908.3 }, { -12002.1, 105, -3908.6 }, { -12002, 105, -3918.4 } },
			{ { -12247.6, 104.4, -3943.4 }, { -12251.5, 104.4, -3943.2 }, { -12251.7, 104.9, -3943.2 }, { -12255.3, 104.9, -3943 } },
			{ { -12247.6, 104.4, -3921.4 }, { -12251.4, 104.4, -3921.1 }, { -12251.7, 105, -3921.1 }, { -12253.2, 105, -3921 } },
			{ { -12247.6, 104.4, -3900.9 }, { -12251.3, 104.4, -3901 } },
			{ { -12150.7, 104.4, -4044.2 }, { -12154.5, 104.4, -4042.2 }, { -12154.7, 105, -4042.1 }, { -12161.4, 105, -4038.5 } },
		},
		graze = {
		},
		smoke = {
		},
	},
	brewham = {
		spots = {
			{ id = "door_1", x = -6507, y = 159, z = -3007.7, yaw = 326 },
			{ id = "door_2", x = -6565.2, y = 159, z = -3086.2, yaw = 146 },
			{ id = "door_3", x = -6515.3, y = 159, z = -3052.8, yaw = 146 },
			{ id = "door_4", x = -6621.6, y = 159, z = -3124.1, yaw = 146 },
			{ id = "door_5", x = -6462.2, y = 159, z = -3017.1, yaw = 146 },
			{ id = "door_6", x = -6644.9, y = 159, z = -3139.7, yaw = 146 },
			{ id = "door_7", x = -6674.8, y = 159, z = -3159.7, yaw = 146 },
			{ id = "door_8", x = -6663.2, y = 159, z = -3112.4, yaw = 326 },
			{ id = "door_9", x = -6435.6, y = 159, z = -2999.3, yaw = 146 },
			{ id = "door_10", x = -6485.4, y = 159, z = -3032.7, yaw = 146 },
			{ id = "door_11", x = -6480.5, y = 159, z = -2989.9, yaw = 326 },
			{ id = "door_12", x = -6595.1, y = 159, z = -3106.2, yaw = 146 },
			{ id = "tavern_in", x = -6541.9, y = 159, z = -3070.6, yaw = 146 },
			{ id = "stall_keeper", x = -6581.8, y = 159.4, z = -3000.5, yaw = 146 },
			{ id = "stall_front", x = -6586.6, y = 159.4, z = -2993.4, yaw = 326 },
			{ id = "stall_2", x = -6621.7, y = 159.9, z = -3027.3, yaw = 146 },
			{ id = "stall_2_front", x = -6626.5, y = 159.4, z = -3020.1, yaw = 326 },
			{ id = "stall_4_front", x = -6568.5, y = 159.4, z = -2980.8, yaw = 326 },
			{ id = "stall_3", x = -6628.6, y = 159.4, z = -2973.9, yaw = 326 },
			{ id = "stall_3_front", x = -6623.7, y = 159.4, z = -2981.2, yaw = 146 },
			{ id = "gate_talk_1", x = -6607.8, y = 159.4, z = -2986.7, yaw = 236 },
			{ id = "gate_talk_2", x = -6604.3, y = 159.4, z = -2984.3, yaw = 56 },
			{ id = "play_1", x = -6657.6, y = 159.4, z = -3023.7, yaw = 236 },
			{ id = "play_2", x = -6655.6, y = 159.4, z = -3022.3, yaw = 56 },
			{ id = "cooperage", x = -6577.9, y = 159.4, z = -2953.4, yaw = 236 },
			{ id = "yard", x = -6578.8, y = 159.4, z = -2967.2, yaw = 236 },
			{ id = "barrels", x = -6574.2, y = 159.4, z = -2960.5, yaw = 236 },
			{ id = "cask_from", x = -6567, y = 159.4, z = -2971.3, yaw = 236 },
			{ id = "kettle_1", x = -6656.3, y = 159.9, z = -2979, yaw = 146 },
			{ id = "kettle_3", x = -6613.1, y = 159.9, z = -2950, yaw = 146 },
			{ id = "malt_door", x = -6647.4, y = 159, z = -2939.2, yaw = 326 },
			{ id = "malt_floor", x = -6634.6, y = 159.4, z = -2964.7, yaw = 146 },
			{ id = "kiln_door", x = -6589.3, y = 159.4, z = -2923.7, yaw = 236 },
			{ id = "dray", x = -6677.2, y = 159.9, z = -3137.3, yaw = 326 },
			{ id = "oxen", x = -6643.3, y = 159.9, z = -3125.5, yaw = 56 },
			{ id = "cask_to", x = -6543.3, y = 159, z = -3068.6, yaw = 146 },
			{ id = "talk_1", x = -6468.4, y = 159.9, z = -2996.1, yaw = 236 },
			{ id = "talk_2", x = -6465.4, y = 159.9, z = -2994.1, yaw = 56 },
			{ id = "talk_3", x = -6667.6, y = 159.4, z = -3026.8, yaw = 236 },
			{ id = "talk_4", x = -6664.5, y = 159.4, z = -3024.7, yaw = 56 },
			{ id = "sweep", x = -6596.4, y = 159.9, z = -3097, yaw = 56 },
			{ id = "table_1", x = -6554.6, y = 159, z = -3079.8, yaw = 146, seat = 2.1 },
			{ id = "table_2", x = -6532.1, y = 159, z = -3064.7, yaw = 146, seat = 2.1 },
			{ id = "table_3", x = -6529.7, y = 159, z = -3063.1, yaw = 146, seat = 2.1 },
			{ id = "table_4", x = -6503.9, y = 159, z = -3045.8, yaw = 146, seat = 2.1 },
			{ id = "table_5", x = -6501.5, y = 159, z = -3044.2, yaw = 146, seat = 2.1 },
			{ id = "bench_1", x = -6494.2, y = 159, z = -2998.4, yaw = 326, seat = 2.1 },
			{ id = "bench_2", x = -6491.8, y = 159, z = -2996.8, yaw = 326, seat = 2.1 },
			{ id = "bench_3", x = -6607, y = 159, z = -3115, yaw = 146, seat = 2.1 },
			{ id = "bench_4", x = -6655.8, y = 159, z = -3106.7, yaw = 326, seat = 2.1 },
			{ id = "bench_5", x = -6653.3, y = 159, z = -3105.1, yaw = 326, seat = 2.1 },
			{ id = "hop_1", x = -6789, y = 158.6, z = -2832.5, yaw = 56 },
			{ id = "hop_2", x = -6781.3, y = 158.5, z = -2822.5, yaw = 56 },
			{ id = "hop_3", x = -6781.3, y = 158.3, z = -2814.1, yaw = 236 },
			{ id = "night_1", x = -6536.9, y = 159, z = -3062.6, yaw = 250 },
		},
		lanes = {
			{ { -6749, 159.9, -3180.1 }, { -6620.3, 159.9, -3093.8 }, { -6600.6, 159.9, -3096.2 }, { -6434.5, 159.9, -2984.8 } },
			{ { -6565.2, 159, -3086.2 }, { -6567.4, 159, -3082.9 }, { -6567.9, 160, -3082.2 }, { -6571.5, 159.9, -3076.7 } },
			{ { -6515.3, 159, -3052.8 }, { -6517.5, 159, -3049.6 }, { -6518, 159.9, -3048.8 }, { -6521.7, 159.9, -3043.3 } },
			{ { -6621.6, 159, -3124.1 }, { -6623.8, 159, -3120.8 }, { -6624.3, 159.9, -3120.1 }, { -6635.2, 159.9, -3103.8 } },
			{ { -6462.2, 159, -3017.1 }, { -6464.4, 159, -3013.8 }, { -6464.9, 159.9, -3013.1 }, { -6468.5, 159.9, -3007.7 } },
			{ { -6674.8, 159, -3159.7 }, { -6677, 159, -3156.4 }, { -6677.5, 159.9, -3155.7 }, { -6688.4, 159.9, -3139.5 } },
			{ { -6435.6, 159, -2999.3 }, { -6437.9, 159, -2995.8 }, { -6438.4, 159.9, -2995.1 }, { -6442, 159.9, -2989.8 } },
			{ { -6485.4, 159, -3032.7 }, { -6487.6, 159, -3029.5 }, { -6488.1, 160, -3028.7 }, { -6491.8, 159.9, -3023.3 } },
			{ { -6541.9, 159, -3070.6 }, { -6544.1, 159, -3067.3 }, { -6544.6, 159.9, -3066.6 }, { -6548.3, 159.9, -3061.1 } },
			{ { -6607, 159, -3115 }, { -6609.5, 159, -3111.3 }, { -6610, 160, -3110.6 }, { -6621, 159.9, -3094.2 } },
			{ { -6543.3, 159, -3068.6 }, { -6544.1, 159, -3067.4 }, { -6544.6, 159.9, -3066.7 }, { -6548.3, 159.9, -3061.1 } },
			{ { -6644.9, 159, -3139.7 }, { -6646.2, 159, -3137.7 }, { -6636.3, 159, -3131 }, { -6637.1, 159, -3129.8 }, { -6637.6, 160, -3129.1 }, { -6648.5, 159.9, -3112.7 } },
			{ { -6595.1, 159, -3106.2 }, { -6596.6, 159, -3103.9 }, { -6597.2, 159, -3102.9 }, { -6597.8, 159.9, -3102.2 }, { -6601.9, 159.9, -3096 } },
			{ { -6596.4, 159.9, -3097 }, { -6600.6, 159.9, -3096.2 } },
			{ { -6554.6, 159, -3079.8 }, { -6557.1, 159, -3076.1 }, { -6557.6, 160, -3075.4 }, { -6561.3, 159.9, -3069.9 } },
			{ { -6503.9, 159, -3045.8 }, { -6506.5, 159, -3041.9 }, { -6507, 160, -3041.2 }, { -6510.6, 159.9, -3035.8 } },
			{ { -6501.5, 159, -3044.2 }, { -6504.1, 159, -3040.3 }, { -6504.6, 160, -3039.6 }, { -6508.2, 159.9, -3034.2 } },
			{ { -6532.1, 159, -3064.7 }, { -6533.8, 159, -3062.3 }, { -6530, 159, -3059.7 }, { -6530.9, 159, -3058.3 }, { -6531.4, 160, -3057.6 }, { -6535, 159.9, -3052.2 } },
			{ { -6529.7, 159, -3063.1 }, { -6531.4, 159, -3060.6 } },
			{ { -6507, 159, -3007.7 }, { -6504.8, 159, -3011 }, { -6504.3, 159.9, -3011.7 }, { -6495.1, 159.9, -3025.5 } },
			{ { -6480.5, 159, -2989.9 }, { -6478.3, 159, -2993.2 }, { -6477.8, 159.9, -2993.9 }, { -6468.5, 159.9, -3007.7 } },
			{ { -6663.2, 159, -3112.4 }, { -6660.9, 159, -3115.8 }, { -6660.4, 160, -3116.6 }, { -6658.5, 159.9, -3119.4 } },
			{ { -6655.8, 159, -3106.7 }, { -6653.2, 159, -3110.6 }, { -6652.7, 160, -3111.3 }, { -6650.8, 159.9, -3114.2 } },
			{ { -6653.3, 159, -3105.1 }, { -6650.7, 159, -3109 }, { -6650.2, 160, -3109.7 }, { -6648.3, 159.9, -3112.5 } },
			{ { -6643.3, 159.9, -3125.5 }, { -6650.8, 159.9, -3114.3 } },
			{ { -6677.2, 159.9, -3137.3 }, { -6679.7, 159.9, -3133.6 } },
			{ { -6468.4, 159.9, -2996.1 }, { -6463.1, 159.9, -3004 } },
			{ { -6465.4, 159.9, -2994.1 }, { -6460.1, 159.9, -3002 } },
			{ { -6494.2, 159, -2998.4 }, { -6491.7, 159, -3002.1 }, { -6491.2, 160, -3002.8 }, { -6482, 159.9, -3016.7 } },
			{ { -6491.8, 159, -2996.8 }, { -6489.3, 159, -3000.5 }, { -6488.9, 160, -3001.2 }, { -6479.6, 159.9, -3015.1 } },
			{ { -6573.3, 159.9, -3077.9 }, { -6582.4, 159.9, -3064.2 }, { -6582.9, 159, -3063.5 }, { -6584.1, 159, -3061.8 }, { -6584.6, 159.4, -3061 }, { -6598.3, 159.4, -3040.5 }, { -6625.1, 159.4, -3000.7 }, { -6642, 159.4, -2975.3 } },
			{ { -6669.8, 159.4, -3030.7 }, { -6657, 159, -3022.1 }, { -6656.2, 159.4, -3021.6 }, { -6585.1, 159.4, -2973.9 }, { -6572.7, 159.4, -2965.5 } },
			{ { -6663.5, 159.4, -2989.7 }, { -6602.1, 159.4, -2948.5 }, { -6609.6, 159.4, -2937.3 } },
			{ { -6569.5, 159.4, -2997.1 }, { -6585.1, 159.4, -2973.9 }, { -6602.1, 159.4, -2948.5 } },
			{ { -6609.5, 159.4, -3023.9 }, { -6569.5, 159.4, -2997.1 } },
			{ { -6609.5, 159.4, -3023.9 }, { -6631, 159.4, -3038.3 } },
			{ { -6621.2, 159.4, -2961.4 }, { -6639.6, 159, -2933.9 }, { -6647.4, 159, -2939.2 } },
			{ { -6669.8, 159.4, -3030.7 }, { -6735.8, 159, -2934.1 }, { -6798.2, 159, -2841.1 }, { -6787.9, 159, -2834.1 }, { -6775, 159, -2825.5 }, { -6778.3, 159, -2820.5 }, { -6782.2, 159, -2814.7 } },
			{ { -6581.8, 159.4, -3000.5 }, { -6579.6, 159.4, -3003.9 } },
			{ { -6621.7, 159.9, -3027.3 }, { -6621.1, 159.9, -3028.1 }, { -6620.8, 159.4, -3028.6 }, { -6619.4, 159.4, -3030.6 } },
			{ { -6628.6, 159.4, -2973.9 }, { -6632, 159.4, -2968.6 } },
			{ { -6568.5, 159.4, -2980.8 }, { -6576.8, 159.4, -2968.3 } },
			{ { -6586.6, 159.4, -2993.4 }, { -6595.2, 159.4, -2980.6 } },
			{ { -6626.5, 159.4, -3020.1 }, { -6635, 159.4, -3007.3 } },
			{ { -6623.7, 159.4, -2981.2 }, { -6615.1, 159.4, -2994 } },
			{ { -6607.8, 159.4, -2986.7 }, { -6606.7, 159.4, -2988.3 } },
			{ { -6604.3, 159.4, -2984.3 }, { -6603.1, 159.4, -2986 } },
			{ { -6657.6, 159.4, -3023.7 }, { -6658.2, 159.4, -3022.9 } },
			{ { -6655.6, 159.4, -3022.3 }, { -6656.1, 159.4, -3021.5 } },
			{ { -6667.6, 159.4, -3026.8 }, { -6666.5, 159.4, -3028.5 } },
			{ { -6664.5, 159.4, -3024.7 }, { -6663.4, 159.4, -3026.4 } },
			{ { -6577.9, 159.4, -2953.4 }, { -6579.9, 159.4, -2954.7 }, { -6572.7, 159.4, -2965.5 } },
			{ { -6578.8, 159.4, -2967.2 }, { -6577.6, 159.4, -2968.9 } },
			{ { -6574.2, 159.4, -2960.5 }, { -6575.4, 159.4, -2961.4 }, { -6572.7, 159.4, -2965.5 } },
			{ { -6567, 159.4, -2971.3 }, { -6568.2, 159.4, -2972.2 }, { -6572.7, 159.4, -2965.5 } },
			{ { -6656.3, 159.9, -2979 }, { -6655.8, 159.9, -2979.8 }, { -6655.5, 159.4, -2980.3 }, { -6653.6, 159.4, -2983.1 } },
			{ { -6613.1, 159.9, -2950 }, { -6612.6, 159.9, -2950.8 }, { -6612.3, 159.4, -2951.3 }, { -6610.4, 159.4, -2954.1 } },
			{ { -6634.6, 159.4, -2964.7 }, { -6632, 159.4, -2968.6 } },
			{ { -6589.3, 159.4, -2923.7 }, { -6597.8, 159, -2929.4 }, { -6598.5, 159.4, -2929.9 }, { -6609.6, 159.4, -2937.3 } },
			{ { -6789, 159, -2832.5 }, { -6787.9, 159, -2834.1 } },
			{ { -6781.3, 159, -2822.5 }, { -6778.3, 159, -2820.5 } },
			{ { -6781.3, 159, -2814.1 }, { -6782.2, 159, -2814.7 } },
			{ { -6536.9, 159, -3062.6 }, { -6537.5, 160, -3061.7 }, { -6541.1, 159.9, -3056.3 } },
		},
		graze = {
		},
		smoke = {
		},
	},
	fields = {
		spots = {
			{ id = "shepherd", x = -3251.2, y = 189.7, z = 1340.5, yaw = -86 },
			{ id = "harvest_binder", x = -3470, y = 183.9, z = 1570.2, yaw = -137 },
			{ id = "harvest_loader", x = -3468, y = 183.8, z = 1577.2, yaw = -136 },
			{ id = "door", x = -2301.8, y = 191.2, z = 1168.3, yaw = 0 },
		},
		lanes = {
			{ { -3470, 183.9, 1570 }, { -3452.5, 184.9, 1562.5 }, { -3427.5, 186, 1562.5 }, { -3395, 188, 1552.5 }, { -3355, 190.2, 1512.5 }, { -3315, 190.9, 1500 }, { -3275, 191.7, 1500 }, { -3240, 192.4, 1497.5 }, { -3200, 191.9, 1475 }, { -3160, 191.5, 1450 }, { -3145, 190.5, 1395 }, { -3130, 190, 1340 } },
			{ { -3250, 189.7, 1340 }, { -3210, 189.8, 1340 }, { -3170, 189.9, 1340 }, { -3130, 190, 1340 }, { -3090, 190.4, 1337.5 }, { -3050, 190.3, 1320 }, { -3010, 189.9, 1320 }, { -2970, 189.5, 1320 }, { -2930, 188.8, 1297.5 }, { -2897.5, 188.3, 1277.5 }, { -2857.5, 187.3, 1245 }, { -2817.5, 185.9, 1237.5 }, { -2777.5, 184.5, 1237.5 }, { -2737.5, 183.4, 1232.5 }, { -2697.5, 182.8, 1210 }, { -2657.5, 183.7, 1210 }, { -2617.5, 184.7, 1210 }, { -2577.5, 185.8, 1210 }, { -2537.5, 187.5, 1210 }, { -2497.5, 188.7, 1210 }, { -2457.5, 189.8, 1210 }, { -2417.5, 190.8, 1210 }, { -2402.5, 191, 1210 }, { -2362.5, 191.1, 1200 }, { -2350, 191.1, 1200 }, { -2330, 191, 1162.5 }, { -2319.4, 191, 1162.5 }, { -2318.5, 191.9, 1162.5 }, { -2307.5, 191.9, 1162.5 }, { -2305.2, 192, 1164.8 }, { -2304.6, 191, 1165.4 }, { -2302.5, 191, 1167.5 } },
			{ { -3251.2, 189.7, 1340.5 }, { -3250, 189.7, 1340 } },
			{ { -3470, 183.9, 1570.2 }, { -3470, 183.9, 1570 } },
			{ { -3468, 183.8, 1577.2 }, { -3465.5, 184.1, 1573 }, { -3460, 184.5, 1565.7 } },
			{ { -2301.8, 191.2, 1168.3 }, { -2302.5, 191, 1167.5 } },
		},
		graze = {
		},
		smoke = {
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
	timber_river = {
		spots = {
			{ id = "saw_1", x = -7857, y = 102.1, z = -4326.7, yaw = 225 },
			{ id = "saw_2", x = -7851, y = 102.1, z = -4320.7, yaw = 45 },
			{ id = "peel", x = -7887, y = 103, z = -4307.5, yaw = 225 },
			{ id = "peel_end", x = -7892, y = 103, z = -4302.6, yaw = 225 },
			{ id = "roll_from", x = -7843.4, y = 95.9, z = -4364.9, yaw = 45 },
			{ id = "roll_to", x = -7856.4, y = 92, z = -4379.5, yaw = 45 },
			{ id = "landing", x = -7877.2, y = 93.7, z = -4363.5, yaw = 45 },
			{ id = "landing_plank", x = -7884.3, y = 92, z = -4370.6, yaw = 45 },
			{ id = "cook_fire", x = -7762.2, y = 106.3, z = -4339, yaw = 315 },
			{ id = "bench_1", x = -7751.8, y = 107.9, z = -4336.8, yaw = 67, seat = 2 },
			{ id = "bench_2", x = -7764.7, y = 106.3, z = -4332.7, yaw = 329, seat = 2 },
			{ id = "bench_3", x = -7766.5, y = 105.1, z = -4346.7, yaw = 226, seat = 2 },
			{ id = "mark", x = -7821.6, y = 100.7, z = -4346.6, yaw = 322 },
			{ id = "mark_2", x = -7797.5, y = 98, z = -4375.5, yaw = 142 },
			{ id = "mark_3", x = -7790.5, y = 100.1, z = -4369.8, yaw = 142 },
			{ id = "mark_4", x = -7816, y = 101.6, z = -4342.1, yaw = 322 },
			{ id = "door_1", x = -7702.3, y = 111.6, z = -4390.2, yaw = 187 },
			{ id = "door_2", x = -7701.7, y = 111.7, z = -4335.4, yaw = 125 },
			{ id = "camp_way", x = -7910.5, y = 100.2, z = -4300.8, yaw = 112 },
			{ id = "look", x = -7899.3, y = 97.1, z = -4337.6, yaw = 22 },
		},
		lanes = {
			{ { -7910, 100.3, -4301 }, { -7895, 101.2, -4316 }, { -7886, 101.7, -4325 }, { -7867, 101, -4334 }, { -7864, 100.8, -4336 }, { -7852, 98.7, -4348 }, { -7851, 98.4, -4349 } },
			{ { -7702, 111.7, -4335 }, { -7707, 112, -4344 }, { -7711, 112, -4346 }, { -7716, 111.9, -4346 }, { -7727, 111.1, -4337 }, { -7731, 110.8, -4335 }, { -7749, 109.4, -4318 }, { -7750, 109.4, -4318 }, { -7762, 108.3, -4309 }, { -7802, 105.6, -4309 }, { -7830, 103.6, -4310 }, { -7833, 103.1, -4314 }, { -7835, 101.9, -4326 }, { -7838, 101.5, -4329 }, { -7838, 101, -4335 }, { -7851, 99, -4347 }, { -7852, 98.7, -4348 } },
			{ { -7702, 111.7, -4390 }, { -7717, 109.7, -4389 }, { -7720, 109.5, -4385 }, { -7719, 112, -4349 }, { -7716, 111.9, -4346 } },
			{ { -7762, 106.3, -4339 }, { -7761, 106.5, -4337 }, { -7758, 107.2, -4334 }, { -7756, 108, -4326 }, { -7751, 109.2, -4319 }, { -7750, 109.4, -4318 } },
			{ { -7857, 102.1, -4327 }, { -7862, 100.9, -4334 }, { -7864, 100.8, -4336 } },
			{ { -7851, 102.1, -4321 }, { -7845, 101.6, -4322 }, { -7838, 101.5, -4329 } },
			{ { -7887, 103, -4308 }, { -7888, 103, -4309 }, { -7890, 101.7, -4311 }, { -7895, 101.2, -4316 } },
			{ { -7892, 103, -4303 }, { -7889, 103, -4308 }, { -7888, 103, -4309 } },
			{ { -7843, 95.9, -4365 }, { -7850, 97.5, -4354 }, { -7851, 98.4, -4349 } },
			{ { -7856, 91.8, -4380 }, { -7856, 92.3, -4379 }, { -7843, 95.7, -4366 }, { -7843, 95.9, -4365 } },
			{ { -7877, 93.6, -4364 }, { -7870, 93.1, -4369 }, { -7865, 93.3, -4370 }, { -7856, 92.3, -4379 } },
			{ { -7884, 91.5, -4371 }, { -7877, 93.6, -4364 } },
			{ { -7752, 107.9, -4337 }, { -7758, 107.2, -4334 } },
			{ { -7765, 106.2, -4333 }, { -7763, 106.4, -4335 }, { -7761, 106.5, -4337 } },
			{ { -7767, 105, -4347 }, { -7766, 105.8, -4338 }, { -7763, 106.4, -4335 } },
			{ { -7822, 100.6, -4347 }, { -7825, 100.9, -4344 }, { -7831, 100.9, -4342 }, { -7838, 101, -4335 } },
			{ { -7797, 98.1, -4376 }, { -7802, 96.2, -4383 }, { -7808, 95.3, -4384 }, { -7821, 95.9, -4373 }, { -7837, 95.3, -4371 }, { -7843, 95.7, -4366 } },
			{ { -7790, 100.1, -4370 }, { -7767, 105, -4347 } },
			{ { -7816, 101.6, -4342 }, { -7824, 101.1, -4343 }, { -7825, 100.9, -4344 } },
			{ { -7899, 97, -4338 }, { -7886, 101.7, -4325 } },
		},
		graze = {
		},
		smoke = {
		},
		work = {
			roll = { { -7845.8, 98, -4369 }, { -7850.7, 96.6, -4373.9 }, { -7855, 95.4, -4378.1 }, { -7858.5, 94, -4381.6 }, { -7861.4, 92.7, -4384.5 }, { -7864.9, 89.9, -4388 } },
			feed = { -7830.3, 98, -4384.6 },
			raft = { { -7891.8, 89, -4377.9 }, { -7936.6, 89, -4360.5 }, { -7959.7, 89, -4353.6 }, { -7984.8, 88.9, -4353.6 }, { -8009.9, 88.9, -4353.8 }, { -8033.6, 88.9, -4349.4 }, { -8057, 88.8, -4342.3 }, { -8081, 88.8, -4337.3 }, { -8105.7, 88.8, -4333.4 }, { -8129.3, 88.7, -4324.4 }, { -8150.7, 88.7, -4307.5 }, { -8172.4, 88.7, -4289.5 } },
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
	war_wood = {
		spots = {
			{ id = "statue", x = -7741.6, y = 83, z = -1419.3, yaw = 99 },
			{ id = "spear", x = -6157.1, y = 145.5, z = -2758.2, yaw = 41 },
			{ id = "road_end", x = -6131, y = 145.1, z = -2775 },
			{ id = "door_5", x = -6462.2, y = 159, z = -3017.1, yaw = 146 },
		},
		lanes = {
			{ { -6131, 145.1, -2775 }, { -6166.9, 144.8, -2742.8 }, { -6202.7, 144.6, -2711.1 }, { -6238.4, 143, -2679 }, { -6273.8, 141.3, -2646.7 }, { -6309.8, 139.5, -2614.9 }, { -6347.1, 137.8, -2584.7 }, { -6386, 136.4, -2556.6 }, { -6426.1, 134.9, -2530.2 }, { -6466.5, 133.1, -2504.4 }, { -6506.5, 131.8, -2477.7 }, { -6545.1, 130.2, -2449.3 }, { -6581.7, 128.8, -2418.3 }, { -6616.3, 127.8, -2385 }, { -6649.3, 127.1, -2350.2 }, { -6681.6, 125.5, -2314.7 }, { -6713.9, 123.6, -2279.2 }, { -6746.7, 120.2, -2244.2 }, { -6780.7, 120, -2210.2 }, { -6815.9, 119.2, -2177.6 }, { -6852, 118.5, -2146 }, { -6888.4, 117.5, -2114.7 }, { -6924.3, 116.3, -2082.9 }, { -6959.7, 115.1, -2050.4 }, { -6995.4, 113.8, -2018.3 }, { -7032.1, 112.4, -1987.4 }, { -7069.8, 111.5, -1957.7 }, { -7107.8, 111, -1928.4 }, { -7144.7, 110.8, -1897.8 }, { -7180.2, 109.7, -1865.4 }, { -7214.6, 108.1, -1831.9 }, { -7249.1, 107.4, -1798.6 }, { -7285.4, 105.3, -1767.3 }, { -7325.4, 101.9, -1741 }, { -7368.9, 98.6, -1720.7 }, { -7413.1, 95.7, -1702.2 }, { -7455.4, 93, -1679.5 }, { -7492.6, 90.5, -1649.2 }, { -7525.1, 88.2, -1614 }, { -7540, 87.1, -1596 }, { -7572.3, 86.4, -1578.5 }, { -7592.3, 85.1, -1546.3 }, { -7619.5, 84.1, -1522.7 }, { -7650.9, 83.9, -1504.2 }, { -7683.9, 83.5, -1487.5 }, { -7706.8, 83.1, -1458.8 }, { -7733.1, 83.1, -1434.1 }, { -7741.6, 83, -1419.3 } },
			{ { -6462.2, 159, -3017.1 }, { -6466.3, 159.9, -3011 }, { -6462, 159.4, -3004 }, { -6439, 159.4, -2989 }, { -6393, 159.4, -2957 }, { -6346, 158.8, -2926 }, { -6300, 158.9, -2895 }, { -6254, 157.2, -2863 }, { -6208, 154.5, -2832 }, { -6161, 149.4, -2801 }, { -6131, 145.1, -2775 } },
		},
		graze = {
		},
		smoke = {
		},
	},
	wood_six = {
		spots = {
			{ id = "old_woman", x = -2935.2, y = 245.9, z = 3182.9, yaw = -108 },
		},
		lanes = {
		},
		graze = {
		},
		smoke = {
		},
	},
	working_wood = {
		spots = {
			{ id = "burner_stack", x = -2586.8, y = 211.1, z = -1502.3, yaw = 85 },
			{ id = "burner_watch", x = -2611.9, y = 206.7, z = -1554.7, yaw = 175 },
			{ id = "burner_rake", x = -2617.9, y = 205.9, z = -1564.2, yaw = -8 },
			{ id = "beekeeper", x = -2587.9, y = 210.8, z = -1472.8, yaw = 171 },
			{ id = "tent", x = -2592, y = 208.8, z = -1564, yaw = 90 },
			{ id = "hive_house", x = -2570, y = 213.3, z = -1480, yaw = -90 },
		},
		lanes = {
			{ { -2612, 206.7, -1558 }, { -2592, 208.8, -1564 } },
			{ { -2594, 207.9, -1604 }, { -2590, 208.6, -1594 }, { -2580, 209.9, -1580 }, { -2584, 209.7, -1564 }, { -2590, 209.1, -1564 } },
			{ { -2588, 210.8, -1474 }, { -2570, 213.3, -1480 } },
			{ { -2611.9, 206.7, -1554.7 }, { -2612, 206.7, -1558 } },
			{ { -2617.9, 205.9, -1564.2 }, { -2612, 206.7, -1558 } },
			{ { -2587.9, 210.8, -1472.8 }, { -2588, 210.8, -1474 } },
			{ { -2586.8, 211.1, -1502.3 }, { -2586, 211.2, -1502 }, { -2596, 209.8, -1488 }, { -2610, 207.9, -1490 }, { -2622, 206.3, -1504 }, { -2618, 206.8, -1514 }, { -2594, 209.9, -1534 }, { -2590, 209.2, -1554 }, { -2592, 209, -1556 }, { -2592, 208.8, -1564 } },
		},
		graze = {
		},
		smoke = {
		},
	},
}
]=] },
	{ where = "shared", name = "LifePath", known = { 394998323, 506462180 }, awake = [=[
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
export type Where = { x: number, y: number, z: number, dx: number, dz: number, moving: boolean, inside: boolean, from: string, act: string, spot: string, seat: number, speed: number, carry: string?, partner: string?, since: number?, left: number? } -- since = seconds they have been there, left = until they set off again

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
		local n, nc = day[i + 1], cycle
		local ahead = 0
		if not n then
			nc, ahead = cycle + 1, m.cycle
			n = m.days[nc % #m.days + 1][1]
		end
		w.left = ahead + n.t + late(n, nc) - pos
		if s.act == "play" then
			w = playing(w, gone - path.length / m.speed, w.left, m.behind)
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
	{ where = "shared", name = "LifeProps", known = { 134729066, 510942321, 763594324, 978849858, 1388183724, 1473714336 }, awake = [=[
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
-- Public API: LifeProps[name] = { model? | box = { size = { x, y, z }, color, glow or wood }, part, at, turn (degrees x, y, z), partner?, middle?, sway?, roll?, stands? }.

export type Prop = { model: string?, box: { size: { number }, color: string, glow: boolean?, wood: boolean? }?, part: string, at: { number }, turn: { number }, partner: boolean?, middle: { number }?, sway: { number }?, roll: number?, stands: number?, clear: number?, across: string? }

local props: { [string]: Prop } = {
	-- LifeCraft says where these are, as with the timber crew's below
	rake = { model = "PropRake", part = "HumanoidRootPart", at = { 0, -0.47, -0.086 }, turn = { 0, 180, 0 } },
	broom = { model = "PropBroom", part = "HumanoidRootPart", at = { 0.05, -0.396, 0 }, turn = { 0, 180, 0 } },
	book = { model = "PropReading", part = "UpperTorso", at = { 0, -0.1, -1.4 }, turn = { 24, 180, 0 } },
	hammer = { model = "PropHammer", part = "HumanoidRootPart", at = { 0, -0.58, 0.09 }, turn = { 0, 180, 0 } },
	mallet = { model = "PropMallet", part = "HumanoidRootPart", at = { 0, -0.36, 0 }, turn = { 0, 180, 0 } },
	iron = { box = { size = { 0.9, 0.14, 0.2 }, color = "ff8a2e", glow = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } }, -- the bar on the anvil: LifeCraft says where
	-- the brewers' paddle and shovel, plain boards: LifeCraft says where the middle of each piece is
	paddle_shaft = { box = { size = { 0.16, 4.3, 0.16 }, color = "8a6a44", wood = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	paddle_blade = { box = { size = { 0.62, 1, 0.12 }, color = "8a6a44", wood = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	shovel_shaft = { box = { size = { 0.16, 3.6, 0.16 }, color = "9a774c", wood = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	shovel_blade = { box = { size = { 0.95, 1.05, 0.12 }, color = "9a774c", wood = true }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } },
	grain = { box = { size = { 0.8, 0.8, 0.22 }, color = "c9a257" }, part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 0, 0 } }, -- under the ground while the shovel is empty
	bowl = { model = "PropBowl", part = "RightHand", at = { -0.15, -0.31, -0.38 }, turn = { -84, -37, 12 } },
	trowel = { model = "PropTrowel", part = "HumanoidRootPart", at = { 0, -0.385, -0.045 }, turn = { 0, 180, 0 } },
	coin = { model = "PropCoin", part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	pail = { model = "PropPail", part = "LeftHand", at = { 0, -0.72, 0 }, turn = { 0, 180, 0 } },
	-- two hands hold these: on the chest, so they stay level while the arms move
	basket = { model = "PropShopping", part = "UpperTorso", at = { 0, -0.15, -1.45 }, turn = { 0, 180, 0 } },
	grapes = { model = "PropGrapes", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 180, 0 } },
	catch = { model = "PropCatch", part = "UpperTorso", at = { 0, -0.2, -1.45 }, turn = { 0, 180, 0 } },
	pole = { model = "PropPole", part = "UpperTorso", at = { 0.98, 0.9, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, 0, 2.33 } }, -- on the right shoulder
	tub = { model = "PropTub", part = "UpperTorso", at = { 0.98, 0.9, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, -1.3, 3.2 }, sway = { 5, 3 } }, -- the fish, hung in the middle of the pole
	barrel = { model = "PropBarrel", part = "HumanoidRootPart", at = { 0, 0, -2.3 }, turn = { 0, 0, 0 }, roll = 0.98 },
	-- The coin road in Auramvale. `at` is the middle of the mesh, `turn` holds the half turn that undoes how Studio lands these files
	street_broom = { model = "PropStreetBroom", part = "UpperTorso", at = { -0.734, -0.693, -1.405 }, turn = { -169, 0.3, -129.5 } },
	tray = { model = "PropTray", part = "UpperTorso", at = { 0, -0.13, -1.128 }, turn = { 177, 0, 180 } },
	roll = { model = "PropClothRoll", part = "UpperTorso", at = { 0, -0.525, -1.454 }, turn = { -176, 0, 180 } },
	slate = { model = "PropSlate", part = "UpperTorso", at = { -0.67, 0.6, -1.27 }, turn = { 166, 0, 180 } },
	chalk = { model = "PropChalk", part = "RightHand", at = { 0, -0.42, -0.1 }, turn = { 0, 0, 0 } },
	watch_staff = { model = "PropWatchStaff", part = "UpperTorso", at = { 1.55, -0.13, -1.25 }, turn = { 0, 180, 0 } }, -- its foot a hair off the paving
	shutter_pole = { model = "PropShutterPole", part = "RightHand", at = { 0, 0, 0 }, turn = { 0, 0, 0 }, across = "LeftHand", middle = { 0, 0.575, 0 } },
	cask_pole = { model = "PropPole", part = "UpperTorso", at = { 1.35, 0.86, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, 0, 2.45 } },
	cask = { model = "PropSlungCask", part = "UpperTorso", at = { 1.35, 0.86, 0 }, turn = { 0, 0, 0 }, partner = true, middle = { 0, -1.102, 3.05 }, sway = { 2, 3 } },
	stool = { model = "PropStool", part = "HumanoidRootPart", at = { 0, 0, 0.05 }, turn = { 0, 180, 0 }, stands = 0.7 }, -- as high as LoreUiConfig.Life.SeatHeight
	-- A net on a rope (LifeFx.haul) is in nobody's hand: `at` = from its own zero (the net's knot, the ground under the others) to its middle, `turn` undoes
	-- how Studio lands these files (back to front, as with the hair)
	haul_net = { model = "PropHaulNet", part = "", at = { -0.03, -0.924, -3.03 }, turn = { 0, 180, 0 } },
	haul_rope = { model = "PropHaulRope", part = "", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	haul_coil = { model = "PropHaulCoil", part = "", at = { -0.087, 0.109, 1.015 }, turn = { 0, 180, 0 } },
	haul_post = { model = "PropHaulPost", part = "", at = { 0, 0.95, 0 }, turn = { 0, 180, 0 } },
	haul_track = { model = "PropHaulTrail", part = "", at = { -0.015, 0.028, 0 }, turn = { 0, 180, 0 }, clear = 0.5 },
	haul_fish = { model = "PropHaulFish", part = "", at = { -0.064, 0, 0 }, turn = { 0, 180, 0 } },
	-- The timber crew's tools: LifeActs says where they are (hands), `at` = from their own zero to their middle, `turn` as with the net
	cross_saw = { model = "PropCrossSaw", part = "HumanoidRootPart", at = { 0, 0.1, 0 }, turn = { 0, 180, 0 } },
	bark_iron = { model = "PropBarkIron", part = "HumanoidRootPart", at = { 0, 0.035, 0 }, turn = { 0, 180, 0 } },
	hook_pole = { model = "PropHookPole", part = "HumanoidRootPart", at = { 0, -0.209, -0.482 }, turn = { 0, 180, 0 } },
	raft_pole = { model = "PropRaftPole", part = "HumanoidRootPart", at = { -0.005, -0.499, 0.094 }, turn = { 0, 180, 0 } },
	mark_hammer = { model = "PropMarkHammer", part = "HumanoidRootPart", at = { 0.005, 0.249, 0.04 }, turn = { 0, 180, 0 } },
	camp_ladle = { model = "PropCampLadle", part = "HumanoidRootPart", at = { 0.007, -0.325, -0.25 }, turn = { 0, 180, 0 } },
	camp_bowl = { model = "PropCampBowl", part = "HumanoidRootPart", at = { 0.009, -0.02, 0 }, turn = { 0, 180, 0 } },
	bark_strip = { model = "PropBarkStrip", part = "", at = { 0.42, 0.534, 0 }, turn = { 0, 180, 0 } },
	cook_pot = { model = "PropCookPot", part = "", at = { 0, -0.839, 0 }, turn = { 0, 180, 0 } }, -- its zero: the middle of the soup
	log_mark = { model = "PropLogMark", part = "", at = { 0, 0.016, 0 }, turn = { 0, 180, 0 } },
	-- Astorre's square: the same way as the timber crew's
	scale_grip = { model = "PropScaleGrip", part = "HumanoidRootPart", at = { 0, -0.3, 0 }, turn = { 0, 180, 0 } },
	scale_beam = { model = "PropScaleBeam", part = "HumanoidRootPart", at = { 0, -0.15, -0.01 }, turn = { 0, 180, 0 } },
	scale_pan_w = { model = "PropScalePanW", part = "HumanoidRootPart", at = { 0, -0.53, 0 }, turn = { 0, 180, 0 } },
	scale_pan_o = { model = "PropScalePanO", part = "HumanoidRootPart", at = { 0, -0.55, 0 }, turn = { 0, 180, 0 } },
	scale_weight = { model = "PropScaleWeight", part = "HumanoidRootPart", at = { -0.2, -0.79, -0.08 }, turn = { 0, 180, 0 } },
	shoulder_plate = { model = "PropShoulderPlate", part = "HumanoidRootPart", at = { -0.05, 0.03, -0.02 }, turn = { 0, 180, 0 } },
	measure_ribbon = { model = "PropMeasureRibbon", part = "HumanoidRootPart", at = { 0, -0.5, 0.01 }, turn = { 0, 180, 0 } },
	ticket_board = { model = "PropTicketBoard", part = "HumanoidRootPart", at = { 0, 0.72, -0.02 }, turn = { 0, 180, 0 } },
	lift_ticket = { model = "PropLiftTicket", part = "HumanoidRootPart", at = { 0, 0.18, 0 }, turn = { 0, 180, 0 } },
	scrub_brush = { model = "PropScrubBrush", part = "HumanoidRootPart", at = { -0.02, -0.63, 0 }, turn = { 0, 180, 0 } },
	suds_pail = { model = "PropSudsPail", part = "HumanoidRootPart", at = { 0, 0.61, 0 }, turn = { 0, 180, 0 } },
	hand_bell = { model = "PropHandBell", part = "HumanoidRootPart", at = { 0, -0.41, 0 }, turn = { 0, 180, 0 } },
	cloth_rod = { model = "PropClothRod", part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	cloth_piece = { model = "PropClothPiece", part = "HumanoidRootPart", at = { 0, -0.22, 0 }, turn = { 0, 180, 0 } },
	cloth_bolt = { model = "PropClothRoll", part = "HumanoidRootPart", at = { 0, 0, -0.01 }, turn = { 0, 180, 0 } },
	ring_staff = { model = "PropRingStaff", part = "HumanoidRootPart", at = { 0, -0.09, 0 }, turn = { 0, 180, 0 } },
	square_glass = { model = "PropSquareGlass", part = "HumanoidRootPart", at = { 0, 0, 0 }, turn = { 0, 180, 0 } },
	glass_post = { model = "PropGlassPost", part = "HumanoidRootPart", at = { 0, 1.32, 0 }, turn = { 0, 180, 0 } },
	ward_staff = { model = "PropRingStaff", part = "HumanoidRootPart", at = { 1.87, 0, -0.92 }, turn = { 0, 180, 0 }, stands = 3.13 }, -- upright in a dwarf's fist, its foot on the ground
	-- The woods and fields: the same way as the timber crew's; their FBX files come in the other way round (turn 0 instead of 180)
	wood_stick = { model = "PropWoodStick", part = "HumanoidRootPart", at = { -0.099, -1.211, 0 }, turn = { 0, 0, 0 } },
	wood_rags_a = { model = "PropWoodRagsA", part = "HumanoidRootPart", at = { 0.23, -0.738, -0.104 }, turn = { 0, 0, 0 } },
	wood_rags_b = { model = "PropWoodRagsB", part = "HumanoidRootPart", at = { 0.406, -0.912, -0.097 }, turn = { 0, 0, 0 } },
	crook = { model = "PropCrook", part = "HumanoidRootPart", at = { -0.287, -0.181, 0 }, turn = { 0, 0, 0 } },
	sheaf = { model = "PropSheaf", part = "HumanoidRootPart", at = { -0.002, 0.385, 0.003 }, turn = { 0, 0, 0 } },
	billets = { model = "PropBillets", part = "HumanoidRootPart", at = { 0.019, 0.321, -0.016 }, turn = { 0, 0, 0 } },
	turf = { model = "PropTurf", part = "HumanoidRootPart", at = { 0.008, 0.22, -0.003 }, turn = { 0, 0, 0 } },
	coal_rake = { model = "PropCoalRake", part = "HumanoidRootPart", at = { 0, -0.558, -0.135 }, turn = { 0, 0, 0 } },
	-- The woman with the flowers: `at` = from the middle of the basket's handle, of the bunch's stems, of the shaft
	flower_basket = { model = "PropFlowerBasket", part = "HumanoidRootPart", at = { 0.019, -0.728, -0.09 }, turn = { 0, 0, 0 } },
	empty_basket = { model = "PropEmptyBasket", part = "HumanoidRootPart", at = { 0, -0.728, 0 }, turn = { 0, 0, 0 } },
	posy = { model = "PropPosy", part = "HumanoidRootPart", at = { -0.024, 0.171, 0.011 }, turn = { 0, 0, 0 } },
	spear_ribbon = { model = "PropSpearRibbon", part = "HumanoidRootPart", at = { -0.001, -0.375, -0.042 }, turn = { 0, 0, 0 } },
	flowers = { model = "PropFlowerBasket", part = "LeftHand", at = { 0.09, -0.868, 0.019 }, turn = { 0, -90, 0 } }, -- on the way, along the leg
	flowers_bare = { model = "PropEmptyBasket", part = "LeftHand", at = { 0, -0.868, 0 }, turn = { 0, -90, 0 } },
	smoke_pot = { model = "PropSmokePot", part = "HumanoidRootPart", at = { 0, 0.09, -0.297 }, turn = { 0, 0, 0 } },
	-- Axholm: the drawknife, the paddle and the pine go where LifeCraft says; the others lie between two hands on the chest
	drawknife = { model = "PropDrawknife", part = "HumanoidRootPart", at = { 0, 0, 0.032 }, turn = { 0, 0, 0 } },
	tar_paddle = { model = "PropTarPaddle", part = "HumanoidRootPart", at = { 0, -0.3, 0 }, turn = { 0, 0, 0 } },
	seedling = { model = "PropSeedling", part = "HumanoidRootPart", at = { 0, 0.5, 0 }, turn = { 0, 0, 0 } },
	seedling_held = { model = "PropSeedling", part = "UpperTorso", at = { 0, 0.2, -1.5 }, turn = { 0, 0, 0 } },
	knitting = { model = "PropKnitting", part = "UpperTorso", at = { 0, 0.009, -1.687 }, turn = { 0, 0, 0 } },
	toy_boat = { model = "PropToyBoat", part = "UpperTorso", at = { 0, 0.055, -1.398 }, turn = { 0, 0, 0 } },
	sail_cloth = { model = "PropSailCloth", part = "UpperTorso", at = { 0, -1.595, -1.996 }, turn = { 0, 0, 0 } }, -- from the lap down to the ground, from a seat 1.2 high
	pelt = { model = "PropPelt", part = "UpperTorso", at = { -0.182, -0.235, -1.5 }, turn = { 0, 0, 0 } },
	boat_up = { model = "PropToyBoat", part = "RightHand", at = { 0, -0.605, 0 }, turn = { 180, 0, 0 } }, -- the hull in the raised hand
	ash_staff = { model = "PropAshStaff", part = "UpperTorso", at = { 1.55, -0.57, -1.25 }, turn = { 0, 0, 0 } },
	small_hammer = { model = "PropHammer", part = "RightHand", at = { 0, -0.15, -0.5 }, turn = { -90, 180, 0 } }, -- held near the end, the head away from the thumb
	lap_pail = { model = "PropPail", part = "UpperTorso", at = { -0.3, -0.42, -1.55 }, turn = { 0, 0, 78 } }, -- on its side over the knees
	pail_right = { model = "PropPail", part = "RightHand", at = { 0, -0.72, 0 }, turn = { 0, 180, 0 } },
	plank = { box = { size = { 0.6, 0.14, 6.4 }, color = "c9a26c", wood = true }, part = "UpperTorso", at = { 1.05, 0.88, 0 }, turn = { 0, 0, 0 } },
}

return props
]=] },
	{ where = "shared", name = "LifeShow", known = { 386178312, 896087169, 929811643, 978355325, 1202669131, 1269933524 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: draws the daily life of towns on this client: people walk their lanes, work, sit, look at you and greet you,
--   step out of a rider's way, run from the rain and go indoors. Wagons and animals (tag LifeMover) use the same path.
--   Only what is near is moved; the server knows the same spots from the same clock (LifeService).
--   They nod to each other and to you in passing and look up from their work; tools, sparks and smoke are LifeFx's.
-- Dependencies: LifePath, LifeData, LifeMaps, LifeActs, LifeFx, LifeHands, LifeWork, LoreUiConfig beside it; WorldTime; attributes set by LifeService.
-- Public API: start(shown): shown(model, visible) hides or shows somebody going indoors; inside(model) -> boolean;
--   body(model) -> what the movement layer reads (CFrame, AssemblyLinearVelocity)?; pose(model, pose, drop, dt) -> drop
--   (adds the act, the look and the greeting to Locomotion's pose); greet(model): one wave; freed(on): the keep is open;
--   loose(model) -> boolean: wears a cut of their long cloth that fits bent legs (NpcOutfits, cuts);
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
local Hands = require(script.Parent:WaitForChild("LifeHands")) :: any
local Work = require(script.Parent:WaitForChild("LifeWork")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime")) :: any

local M = {}

type Body = { model: Model, id: string, root: BasePart, lift: number, where: any, cf: CFrame, vel: Vector3, y: number, side: number,
	sideWant: number, fresh: boolean, near: boolean, rest: boolean, inside: boolean, rayAt: number, gait: number, ahead: number, go: Vector3, spot: CFrame, proxy: { CFrame: CFrame, AssemblyLinearVelocity: Vector3 } }

type Acting = { act: string, w: number, look: number, wave: number, hushed: boolean, carry: string?, c: number, phase: number,
	nodAt: number, nodTo: Vector3?, upAt: number, up: number, rolled: number, sunk: number?,
	gear: { Instance }?, cut: string?, loose: boolean?, calm: number? }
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
		Work.town(town)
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
		y = cf.Y, side = 0, sideWant = 0, fresh = true, near = false, rest = false, inside = false, rayAt = 0, gait = 0, ahead = 0, go = Vector3.zero, spot = cf,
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

-- Seconds into the round of somebody whose hands follow a tool, and whether they are at it.
local function workClock(act: any, w: any, now: number): (number, boolean)
	if act.together then
		return now % act.every, true
	end
	local t, _, busy = Hands.clock(act, w and w.since or 0, w and w.left)
	return t, busy
end

-- Those with a post and no walk of their own (LifeData routines) work on without a plan: each in their own time.
local atPost = { since = 0 }
local function planOf(model: Model, a: any, b: any, w: any): any
	if not b then
		atPost.since = WorldTime.serverNow() + #model.Name * 1.7
		return atPost
	end
	return if w and w.act == a.act then w else nil
end

local STEP = 6 -- studs per second: as fast as the work ever moves a body; one who is called away in the middle is not thrown back
local function goes(b: Body, w: any, now: number, dt: number)
	local act = not w.moving and Acts[w.act]
	local want = if act and act.hands then Hands.at(act, (workClock(act, w, now))).go else Vector3.zero
	local to = want - b.go
	b.go = if b.fresh or to.Magnitude <= STEP * dt then want else b.go + to.Unit * STEP * dt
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
		if not w.moving and Acts[w.act] and Acts[w.act].rides then
			w = Work.ride(b.id, w)
		end
		b.where = w
		if w.inside ~= b.inside then
			b.inside = w.inside
			show(model, not w.inside)
		end
		local flat = Vector3.new(w.x, w.y, w.z)
		local d = (flat - eye).Magnitude
		b.near = d < CFG.Range and not w.inside
		if d < CFG.FetchRange then
			Fx.fetch(model, mover.days)
		end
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
		goes(b, w, now, step)
		local on = ahead(w, now)
		b.ahead += (on - b.ahead) * (b.fresh and 1 or 1 - math.exp(-9 * step))
		b.cf = turned + Vector3.new(w.x, y + b.lift, w.z) + want.RightVector * b.side + want.LookVector * b.ahead + want:VectorToWorldSpace(b.go)
		b.spot = want + Vector3.new(w.x, y, w.z)
		b.vel = Vector3.new(w.dx, 0, w.dz) * w.speed
		b.fresh = false
		b.proxy.CFrame, b.proxy.AssemblyLinearVelocity = b.cf, b.vel
		if mover.gait and w.moving and b.near then -- animals are one piece: they rock from leg to leg as they go
			b.gait += dt * math.min(3, 1.2 + w.speed * 0.3) * 2 * math.pi
			b.cf *= CFrame.Angles(math.sin(b.gait * 2) * 0.012, 0, math.sin(b.gait) * 0.03) + Vector3.new(0, math.abs(math.sin(b.gait)) * 0.05, 0)
		end
		local is = model:GetPivot()
		local settled = (is.Position - b.cf.Position).Magnitude < 0.01 and is.LookVector:Dot(b.cf.LookVector) > 0.99999
		b.rest = settled and not w.moving and not (Acts[w.act] and (Acts[w.act].walks or Acts[w.act].hands))
		if not settled then
			model:PivotTo(b.cf)
		end
	end
	Fx.shutters(dt, hourNow(), eye, whereIs)
	Work.step(dt, eye, now, whereIs)
	for _, haul in ipairs(hauls) do
		Fx.haul(haul, handsOn(haul), hourNow(), now, eye)
	end
end

function M.low(model: Model): boolean
	local a = acting[model]
	local b = bodies[model]
	local w = b and movers[b.id] and b.where
	local act = w and not w.moving and Acts[w.act] or not w and a and Acts[a.act] or nil
	return act ~= nil and (act.sit or act.kneel or act.ground or act.together or act.hands) == true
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

-- How high the middle of a standing body is.
local function standing(model: Model): number
	local hum, root = model:FindFirstChildOfClass("Humanoid"), model.PrimaryPart
	return (hum and hum.HipHeight or 2) + (root and root.Size.Y / 2 or 1)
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

-- Stiff cloth cannot bend with the legs: who sits or works wears another cut of it (NpcOutfits, cuts). cut "" = the straight one.
local function recut(model: Model, a: Acting, cut: string, ease: number)
	if a.gear == nil or #a.gear > 0 and a.gear[1].Parent == nil then
		local list = {}
		for _, d in ipairs(model:GetChildren()) do
			if d:GetAttribute("Cut") then table.insert(list, d) end
		end
		a.gear = list
	end
	local has = false
	for _, d in ipairs(a.gear :: { Instance }) do
		has = has or d:GetAttribute("Cut") == cut
	end
	a.loose = has and cut ~= "" and ease > 0
	local want = if a.loose and ease > 0.35 then cut else ""
	if a.cut == want then
		return
	end
	a.cut = want
	for _, d in ipairs(a.gear :: { Instance }) do
		for _, part in ipairs(d:GetDescendants()) do
			if part:IsA("BasePart") then part.Transparency = if d:GetAttribute("Cut") == want then 0 else 1 end
		end
	end
end

-- The smile goes while they do something solemn: the server gave the face a second mouth (NpcService, look.calm).
local function calm(model: Model, a: Acting, goal: number, dt: number)
	local was = a.calm or 0
	if was == goal then
		return
	end
	local new = was + math.clamp(goal - was, -dt / CFG.CalmSeconds, dt / CFG.CalmSeconds)
	a.calm = new
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Decal") and d:GetAttribute("Calm") ~= nil then
			d.Transparency = if d:GetAttribute("Calm") then 1 - new else new
		end
	end
end

-- True while somebody wears a cut that fits bent legs: their steps are not held short then (Locomotion.skirt).
function M.loose(model: Model): boolean
	return acting[model] ~= nil and acting[model].loose == true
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
	if Acts[want].after and not select(2, workClock(Acts[want], w, 0)) then
		want = Acts[want].after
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
	Fx.hold(model, busy and busy.tool, busy and busy.set, busy and busy.more)
	if a.carry and w then
		a.rolled += w.speed * dt
		Fx.along(model, w.partner and modelOf[w.partner], a.rolled, stride or 0)
	end
	Fx.across(model)
	recut(model, a, if act.sit then "Sit" elseif act.kneel then "Kneel" elseif act.planted then "Work" else "", ease)
	if model:GetAttribute("CalmMouth") then
		calm(model, a, if act.solemn and ease > 0.5 then 1 else 0, dt)
	end
	if ease > 0 then
		local t = if act.hands then (workClock(act, planOf(model, a, b, w), WorldTime.serverNow())) elseif act.once then w and w.since or act.once elseif act.together or act.every then WorldTime.serverNow() else now + #model.Name * 1.7 -- on one rope they pull as one
		lay(pose, act, ease, t, 1, a.up)
		if act.burst then
			local u = (t * act.burst.every - act.burst.phase) % 1
			if u < a.phase and ease > 0.95 and a.up < 0.3 and t < (act.burst.till or math.huge) then
				Fx.burst(act.burst.kind, cf * CFrame.new(act.burst.at[1], act.burst.at[2], act.burst.at[3]))
			end
			a.phase = u
		end
		if act.planted then
			local hum = model:FindFirstChildOfClass("Humanoid")
			local floor = if b then b.cf.Y - b.lift else cf.Y - standing(model)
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
	if act.hands and ease > 0.3 then
		local moment = Hands.at(act, (workClock(act, planOf(model, a, b, w), WorldTime.serverNow())))
		local spot = if b then b.spot else cf * CFrame.new(0, -standing(model), 0)
		Hands.reach(model, pose, drop or 0, cf, spot, moment, ease)
		if busy == act then
			for _, part in ipairs(Fx.inHand(model)) do
				Hands.place(part, spot, moment.tools[part:GetAttribute("Slot")] * Fx.seat(part:GetAttribute("Prop"), 1))
			end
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
	local bound = (act.together or act.once or act.hands) and ease > 0.3 -- both hands and the eyes belong to the rope or the pole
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
	{ where = "story", name = "NpcWorld", known = { 762764124, 1110427338, 1115376694, 1528192880, 1572844387, 1755456306, 1794191899, 1816153377 }, awake = [=[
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
	look: { [string]: any }?, -- RaceBodies look fields (skin, body, hideHair, beard, wears: FaceItems ids; size: { height, width, depth, head } against their people's, for a child or a stout cook); NpcOutfits.people wins for named people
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
	["timber_river.camp"] = at({}, 0, 0),
	["golden_road.wood_six"] = at({}, 0, 0),
	["brewham.war_wood"] = at({}, 0, 0),
	["golden_road.fields"] = at({}, 0, 0),
	["golden_road.working_wood"] = at({}, 0, 0),
	["axholm.yard"] = at({}, 0, 0),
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
	["astorre.square"] = at({}, 0, 0), -- only the map's own marker counts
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
	{ id = "joe", outfit = "tavern", barks = "hearthholm", faction = "hearthholm", look = { skin = 3, beard = "Walrus" } },
	{ id = "shrinekeeper", outfit = "shrine", barks = "hearthholm", faction = "hearthholm", look = { body = "Female", skin = 2 } },
	{ id = "smith", outfit = "brannock", barks = "hearthholm", faction = "hearthholm", look = { beard = "Smith", wears = { "ForgeGoggles" } } },
	-- post = false: she is met in the throne room, never at an NpcPost by the keep's gate
	{ id = "lady", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep.throne", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, notFlag = "lady_defeated", marked = "hearthholm.crypt_door" } },
	{ id = "lady_gate", npc = "lady", quest = "sealed_keep", outfit = "lady_varrow", look = { body = "Female" }, place = "hearthholm.keep_gate", faction = "hearthholm", post = false,
		onlyWhen = { stageIs = { quest = "sealed_keep", stage = "throne_room" }, flag = "scene_lady_comes_out", notFlag = "lady_defeated", notMarked = "hearthholm.crypt_door" } },
	-- Brother Ancel walks the road and turns up in Brewham later
	{ id = "ancel", quest = "road_remembers", outfit = "waystation", faction = "viaticum", look = { wears = { "RoadCoin" } } },
	{ id = "ancel_brewham", npc = "ancel", quest = "second_pour", place = "brewham.barley_mow", offset = { 4, 0, 3 },
		outfit = "waystation", faction = "viaticum", look = { wears = { "RoadCoin" } } },
	-- The road (The road remembers) --------------------------------------------------------------------------------
	{ id = "aldith", outfit = "innkeeper", barks = "gilded_path", faction = "viaticum", look = { body = "Female" } },
	{ id = "crew_lead", outfit = "paver", barks = "gilded_path", faction = "viaticum", look = { wears = { "RoadCoin" } } },
	{ id = "hild", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { body = "Female", face = "Keen", skin = 1, brow = 4, marks = false, hair = "DutchBraids", hairDye = 8, wears = { "RoadCoin" } } },
	{ id = "perrin", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { face = "Gentle", skin = 2, brow = 3, hair = "Tousled", hairDye = 5, beard = "Chops", beardDye = 5 } },
	{ id = "berit", outfit = "waystation", barks = "gilded_path", faction = "viaticum",
		look = { body = "Female", part = 2, face = "Hooded", skin = 2, brow = 1, hair = "SideBraid", hairDye = 12 } },
	{ id = "dorrin", outfit = "paver", barks = "road_works", faction = "viaticum",
		look = { face = "Stern", skin = 2, brow = 1, hair = "Topknot", hairDye = 2, beard = "Horseshoe", beardDye = 2 } },
	{ id = "sefa", outfit = "paver", barks = "road_works", faction = "viaticum",
		look = { body = "Female", face = "Keen", skin = 4, brow = 2, hair = "SlickBack", hairDye = 2, wears = { "RoadCoin" } } },
	{ id = "harl", outfit = "highwayman", look = { beard = "Stubble" }, onlyWhen = { stageIs = { quest = "road_remembers", stage = "worn_stretch" }, notFlag = "harl_fight" } },
	{ id = "tobin", outfit = "waystation", faction = "viaticum",
		onlyWhen = { stageAtLeast = { quest = "road_remembers", stage = "off_road" } } },
	-- Brewham (The second pour) -------------------------------------------------------------------------------------
	{ id = "rosamund", outfit = "innkeeper", barks = "brewham", faction = "brewham", look = { body = "Female", wears = { "HopSprig" } } },
	{ id = "wat", outfit = "brewer", barks = "brewham", faction = "brewham", look = { beard = "Chops", wears = { "HopSprig" } } },
	{ id = "corrado", outfit = "montefalcor", faction = "h_montefalcor", look = { beard = "Court" } },
	-- Auramvale (Thirty names) -----------------------------------------------------------------------------------------
	{ id = "mistress", outfit = "guild", look = { body = "Female" }, barks = "auramvale", faction = "guild" },
	{ id = "bettine", outfit = "villager", barks = "auramvale", faction = "mafia", look = { body = "Female", skin = 2 } },
	{ id = "lucan", outfit = "wharf", barks = "auramvale", faction = "mafia" },
	{ id = "ottilie", outfit = "innkeeper", look = { body = "Female" }, barks = "auramvale", faction = "mafia" },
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
	{ id = "saule", outfit = "quilted", faction = "inquisition" },
	{ id = "sanguinius", outfit = "sangiovessa", faction = "h_sangiovessa" },
	-- Lumengard and the Wall (The eleventh day) ------------------------------------------------------------------------------
	{ id = "holt", outfit = "inquisition_agent", barks = "lumengard", faction = "inquisition" },
	{ id = "holt_hearthholm", npc = "holt", quest = "eleventh_day", place = "hearthholm.keep_gate", offset = { 7, 0, 5 },
		outfit = "inquisition_agent", faction = "inquisition",
		onlyWhen = { stageAtLeast = { quest = "eleventh_day", stage = "convoy" } } },
	{ id = "venn", outfit = "wall_paladin", barks = "lumengard", faction = "paladins", look = { beard = "Boxed" } },
	{ id = "pell", outfit = "flame_priest", barks = "lumengard", faction = "asthopholean" },
	{ id = "corwen", place = "lumengard.convoy", offset = { 5, 0, 0 }, outfit = "road_blade",
		onlyWhen = { notFlag = "met_thirteenth" } },
	{ id = "cleric", outfit = "asthopholean", faction = "asthopholean" },
	-- Astorre City (The seam not mined) ---------------------------------------------------------------------------------
	{ id = "tolliver", outfit = "quilted", barks = "astorre", faction = "astorre", look = { beard = "Full" } },
	{ id = "gunnhild", outfit = "wayfarer", barks = "astorre", faction = "astorre", look = { body = "Female", wears = { "ForgeGoggles" } } },
	{ id = "orrin", outfit = "scholar", faction = "astorre", look = { beard = "OnePlait", beardDye = 11, hairDye = 11 } },
	{ id = "haggler", outfit = "aesir_trader", barks = "astorre", look = { wears = { "TrophyTooth" } } },
	-- The City of Kairos (The fog parts) ---------------------------------------------------------------------------------
	{ id = "hesper", outfit = "kairos_clerk", barks = "kairos", faction = "spire" },
	{ id = "corvin", outfit = "kairos_notary", barks = "kairos", faction = "spire" },
	{ id = "ysolde", outfit = "road_blade", barks = "kairos", faction = "spire" },
	{ id = "nim", outfit = "innkeeper", faction = "rebellion", onlyWhen = { stageAtLeast = { quest = "fog_parts", stage = "courier" } } },
	{ id = "soulful", outfit = "quilted", faction = "rebellion", onlyWhen = { flag = "warned_courier" } },
	{ id = "sorter", outfit = "thinking_machine", look = { hideHair = true } },
	{ id = "luprecal", outfit = "kairos_lich", faction = "spire" },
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
	{ id = "hh_villager_2", name = "Villager", role = "Hearthholm", place = "hearthholm.green", offset = { 7, 0, -3 }, outfit = "innkeeper", barks = "hearthholm",
		look = { face = "Sly", skin = 4, brow = 2, hair = "LowBun", hairDye = 2 } },
	{ id = "hh_stall", name = "Stallkeeper", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "hearthholm",
		look = { body = "Female", face = "Bright", skin = 3, brow = 1, hair = "CrownBraid", hairDye = 11 } },
	{ id = "hh_farmhand", name = "Farmhand", role = "Hearthholm", place = "hearthholm.green", offset = { 2, 0, 9 }, outfit = "brannock", race = "Dwarf", barks = "hearthholm",
		look = { face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Wild", beardDye = 6 } },
	-- the rest of the village: LifeData gives them their day, so they need the new village
	{ id = "hh_talker_1", name = "Villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager", barks = "hearthholm",
		look = { face = "Bright", skin = 3, brow = 1, hair = "Balding", hairDye = 3, beard = "Chops", beardDye = 3 } },
	{ id = "hh_talker_2", name = "Villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "hearthholm",
		look = { body = "Female", face = "Sly", skin = 2, brow = 3, hair = "CrownBraid", hairDye = 6 } },
	{ id = "hh_oldman", name = "Old villager", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "villager_c", barks = "hearthholm",
		look = { face = "Gentle", skin = 2, brow = 5, hair = "LowTied", hairDye = 12, beard = "Full", beardDye = 12 } },
	{ id = "hh_child_1", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { size = { 0.7, 0.74, 0.76, 0.9 }, face = "Bright", skin = 4, brow = 1, hair = "Tousled", hairDye = 3 } },
	{ id = "hh_child_2", name = "Child", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "child", barks = "hearthholm",
		look = { size = { 0.64, 0.7, 0.72, 0.88 }, face = "Bright", skin = 1, brow = 3, hair = "TwinBraids", hairDye = 8 } },
	{ id = "hh_carrier", name = "Carrier", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", onlyWhen = FREED, offset = { 0, 0, 0 }, outfit = "brannock", barks = "hearthholm",
		look = { face = "Steady", skin = 6, brow = 2, hair = "Crew", hairDye = 2 } },
	{ id = "hh_waller", name = "Waller", role = "Hearthholm", place = "hearthholm.green", needs = "hearthholm.graveyard", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "hearthholm",
		look = { face = "Stern", skin = 2, brow = 1, hair = "SlickBack", hairDye = 10, beard = "Smith", beardDye = 10 } },
	-- by the water, so only once the map has the wharf
	{ id = "hh_fisher", name = "Fisher", onlyWhen = FREED, role = "Hearthholm", place = "hearthholm.wharf_path", offset = { 7, 0, 3 }, outfit = "wharf", barks = "hearthholm",
		look = { face = "Weary", skin = 5, brow = 2, hair = "Crew", hairDye = 10, beard = "Boxed", beardDye = 10 } },
	{ id = "gp_pilgrim", name = "Pilgrim", role = "On the Gilded Path", place = "gilded_path.vessina_road", offset = { 8, 0, 6 }, outfit = "villager_c", barks = "gilded_path",
		look = { face = "Gentle", skin = 2, brow = 5, hair = "SlickBack", hairDye = 12 } },
	{ id = "gp_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.waystation_fallowmere", offset = { 6, 0, -4 }, outfit = "brannock", race = "Orc", barks = "gilded_path", look = { beard = "Circle" } },
	{ id = "ws_priest", name = "Road priest", role = "Between two walks", place = "gilded_path.waystation_astorre", offset = { 6, 0, 3 }, outfit = "waystation", barks = "gilded_path",
		look = { face = "Gentle", skin = 3, brow = 1, hair = "LowTied", hairDye = 10, beard = "Full", beardDye = 10, wears = { "RoadCoin" } } },
	{ id = "ws_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.waystation_halfway", offset = { 6, 0, 3 }, outfit = "brannock", race = "Dwarf", barks = "gilded_path",
		look = { face = "Sly", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Wild", beardDye = 6 } },
	{ id = "ws_paladin", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.waystation_last_lantern", offset = { 6, 0, 3 }, outfit = "wall_paladin", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 1, hair = "Crew", hairDye = 3, beard = "Stubble", beardDye = 3 } },
	{ id = "rw_mason", name = "Mason", role = "Viatic road crew", place = "gilded_path.works_sirens_end", offset = { -5, 0, 3 }, outfit = "paver", race = "Dwarf", barks = "road_works",
		look = { face = "Keen", skin = 2, brow = 3, hair = "Balding", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "rw_novice", name = "Novice", role = "Six months on the road", place = "gilded_path.works_sirens_end", offset = { 5, 0, 4 }, outfit = "waystation", race = "Tiefling", barks = "road_works",
		look = { face = "Bright", skin = 1, brow = 1, hair = "Pixie", hairDye = 5, wears = { "RoadCoin" } } },
	{ id = "rw_paver", name = "Paver", role = "Viatic road crew", place = "gilded_path.works_wall_road", offset = { -5, 0, 3 }, outfit = "paver", race = "Orc", barks = "road_works",
		look = { face = "Weary", skin = 1, brow = 2, hair = "SweptUndercut", hairDye = 3, beard = "Stubble", beardDye = 3 } },
	{ id = "rw_coinlayer", name = "Coin layer", role = "Viatic road crew", place = "gilded_path.works_wall_road", offset = { 5, 0, 4 }, outfit = "paver", barks = "road_works",
		look = { face = "Steady", skin = 6, brow = 2, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	-- travellers: LifeData walks them along the road; they exist only once the map marks the new crossroads
	{ id = "tr_priest", name = "Road priest", role = "Walking the road", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "waystation", race = "Aesir", barks = "gilded_path",
		look = { face = "Steady", skin = 1, brow = 2, hair = "LowBun", hairDye = 9, wears = { "RoadCoin" } } },
	{ id = "tr_pilgrim", name = "Pilgrim", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager_c", race = "Dwarf", barks = "gilded_path",
		look = { face = "Bright", skin = 3, brow = 1, hair = "Tousled", hairDye = 6 } },
	{ id = "tr_carter", name = "Carter", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 2, brow = 2, hair = "SweptUndercut", hairDye = 2, beard = "Circle", beardDye = 2 } },
	{ id = "tr_trader", name = "Trader", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "gilded_path",
		look = { face = "Sly", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "wine_drover", name = "Drover", role = "With the wine from Vessina", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "gilded_path",
		look = { face = "Steady", skin = 2, brow = 1, hair = "Balding", hairDye = 6, beard = "Full", beardDye = 6 } },
	{ id = "goods_drover", name = "Drover", role = "With goods from Astorre", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "brannock", barks = "gilded_path",
		look = { face = "Steady", skin = 4, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "hay_drover", name = "Drover", role = "With hay for Brewham", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "brannock", barks = "gilded_path",
		look = { body = "Female", face = "Bright", skin = 2, brow = 3, hair = "SideBraid", hairDye = 5 } },
	{ id = "tr_singer", name = "Traveller", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "villager", race = "Tiefling", barks = "gilded_path",
		look = { face = "Bright", skin = 2, brow = 1, hair = "Pixie", hairDye = 5 } },
	{ id = "tr_elf", name = "Traveller", role = "On the Gilded Path", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "scholar", race = "WoodElf", barks = "gilded_path",
		look = { iris = Color3.fromHex("e0a63c"), face = "Gentle", skin = 1, brow = 1, hair = "LowTied", hairDye = 3 } },
	{ id = "tr_paladin_out", name = "Paladin of the Wall", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "HighElf", barks = "gilded_path",
		look = { face = "Stern", skin = 2, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "tr_paladin_home", name = "Paladin of the Wall", role = "On the way home", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "wall_paladin", race = "Orc", barks = "gilded_path",
		look = { face = "Weary", skin = 3, brow = 2, hair = "Crew", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "tr_cleric", name = "Cleric", role = "Going up to the Wall", place = "gilded_path.vessina_road", needs = "gilded_path.vessina_road", offset = { 0, 0, 0 }, outfit = "asthopholean", barks = "gilded_path",
		look = { face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2 } },
	-- Brewham, Vessina and Siren's End at work: LifeData gives them their day, so each waits for its town's marker
	{ id = "br_hopper_1", name = "Hop picker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", race = "WoodElf", barks = "brewham",
		look = { iris = Color3.fromHex("c4b23a"), body = "Female", face = "Gentle", skin = 1, brow = 1, hair = "SideBraid", hairDye = 8 } },
	{ id = "br_hopper_2", name = "Hop picker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "brannock", race = "Tiefling", barks = "brewham",
		look = { face = "Steady", skin = 2, brow = 2, hair = "Tousled", hairDye = 2 } },
	{ id = "br_cooper", name = "Cooper", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "brewham",
		look = { face = "Stern", skin = 2, brow = 2, hair = "Balding", hairDye = 6, beard = "Chops", beardDye = 6 } },
	{ id = "br_market", name = "Market woman", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "brewham",
		look = { body = "Female", face = "Proud", skin = 3, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "br_buyer", name = "Householder", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", barks = "brewham",
		look = { body = "Female", face = "Sly", skin = 5, brow = 2, hair = "CrownBraid", hairDye = 2 } },
	{ id = "br_child_1", name = "Child", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "child", barks = "brewham",
		look = { size = { 0.7, 0.74, 0.76, 0.9 }, face = "Bright", skin = 2, brow = 1, hair = "Tousled", hairDye = 6 } },
	{ id = "br_child_2", name = "Child", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "child", barks = "brewham",
		look = { size = { 0.64, 0.7, 0.72, 0.88 }, face = "Bright", skin = 5, brow = 1, hair = "TwinBraids", hairDye = 2 } },
	{ id = "br_brewer", name = "Brewer", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "brewham",
		look = { body = "Female", face = "Keen", skin = 2, brow = 2, hair = "LowBun", hairDye = 5 } },
	{ id = "br_roller", name = "Cask roller", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "brewham",
		look = { face = "Steady", skin = 2, brow = 2, hair = "Topknot", hairDye = 2, beard = "OnePlait", beardDye = 2 } },
	{ id = "br_cask_1", name = "Cask carrier", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "brannock", barks = "brewham",
		look = { face = "Weary", skin = 4, brow = 2, hair = "Crew", hairDye = 3, beard = "Full", beardDye = 3 } },
	{ id = "br_cask_2", name = "Cask carrier", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "brannock", race = "Tiefling", barks = "brewham",
		look = { body = "Female", face = "Bright", skin = 1, brow = 1, hair = "SideBraid", hairDye = 2 } },
	{ id = "br_carter", name = "Carter", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "brannock", race = "WoodElf", barks = "brewham",
		look = { iris = Color3.fromHex("c4b23a"), face = "Sly", skin = 1, brow = 1, hair = "LowTied", hairDye = 8 } },
	{ id = "br_seller_1", name = "Baker", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "brewham",
		look = { body = "Female", face = "Bright", skin = 6, brow = 1, hair = "LowBun", hairDye = 2 } },
	{ id = "br_seller_2", name = "Greengrocer", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", race = "Dwarf", barks = "brewham",
		look = { face = "Proud", skin = 3, brow = 2, hair = "Balding", hairDye = 5, beard = "Walrus", beardDye = 5 } },
	{ id = "br_shopper", name = "Householder", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", barks = "brewham",
		look = { body = "Female", face = "Gentle", skin = 2, brow = 3, hair = "SingleBraid", hairDye = 5 } },
	{ id = "br_sweeper", name = "Street sweeper", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "brewham",
		look = { face = "Weary", skin = 5, brow = 2, hair = "Crew", hairDye = 9, beard = "Boxed", beardDye = 9 } },
	{ id = "br_elder_1", name = "Old neighbour", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager_c", race = "Dwarf", barks = "brewham",
		look = { face = "Gentle", skin = 2, brow = 2, hair = "Balding", hairDye = 9, beard = "Full", beardDye = 9 } },
	{ id = "br_elder_2", name = "Old neighbour", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager", barks = "brewham",
		look = { body = "Female", face = "Sly", skin = 4, brow = 2, hair = "CrownBraid", hairDye = 9 } },
	{ id = "br_talker_1", name = "Neighbour", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "innkeeper", race = "Aesir", barks = "brewham",
		look = { body = "Female", face = "Proud", skin = 1, brow = 2, hair = "DutchBraids", hairDye = 6 } },
	{ id = "br_talker_2", name = "Neighbour", role = "Brewham", place = "brewham.market", needs = "brewham.market", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "brewham",
		look = { face = "Bright", skin = 5, brow = 1, hair = "SidePart", hairDye = 2 } },
	-- Axholm, the foresters' town: pines come in by the gate, planks, oars and masts go out. The stranger on the hall's sill says nothing, and nobody explains them.
	{ id = "ax_splitter", name = "Plank splitter", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "brannock", barks = "axholm",
		look = { size = { 1.05, 1.12, 1.1, 1 }, iris = Color3.fromHex("5a7f9a"), face = "Proud", skin = 2, brow = 4, hair = "SweptUndercut", hairDye = 8, beard = "OnePlait", beardDye = 8 } },
	{ id = "ax_oarmaker", name = "Oar maker", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "axholm",
		look = { size = { 1.02, 1.06, 1.04, 1 }, iris = Color3.fromHex("5a3a20"), body = "Female", face = "Keen", skin = 5, brow = 2, hair = "CornrowTails", hairDye = 2 } },
	{ id = "ax_tar", name = "Tar boiler", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "axholm",
		look = { iris = Color3.fromHex("5a3a20"), face = "Stern", skin = 2, brow = 2, hair = "Balding", hairDye = 2, beard = "Full", beardDye = 2 } },
	{ id = "ax_buyer", name = "Timber buyer", role = "From Dalbry", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "villager", barks = "axholm",
		look = { size = { 1.02, 1.04, 1.04, 1 }, iris = Color3.fromHex("4a7a86"), face = "Steady", skin = 3, brow = 5, hair = "Crew", hairDye = 10, beard = "Boxed", beardDye = 10 } },
	{ id = "ax_hauler", name = "Timber hauler", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "brannock", barks = "axholm",
		look = { size = { 1.05, 1.12, 1.1, 1 }, iris = Color3.fromHex("5a8a5a"), body = "Female", face = "Bright", skin = 2, brow = 3, hair = "SideBraid", hairDye = 5 } },
	{ id = "ax_cook", name = "Hall cook", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "axholm",
		look = { size = { 1, 1.14, 1.18, 1.02 }, iris = Color3.fromHex("6a5a3a"), body = "Female", face = "Proud", skin = 3, brow = 5, hair = "CrownBraid", hairDye = 10 } },
	{ id = "ax_guard", name = "Guard for hire", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "quilted", barks = "axholm",
		look = { size = { 1.08, 1.12, 1.1, 1.01 }, iris = Color3.fromHex("5a3a20"), face = "Weary", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "ax_clerk", name = "Toll clerk", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "villager", race = "HighElf", barks = "axholm",
		look = { size = { 0.98, 1.02, 1.02, 1.02 }, iris = Color3.fromHex("4f9a86"), face = "Sly", skin = 9, brow = 4, hair = "LowTied", hairDye = 2 } },
	{ id = "ax_furs", name = "Fur seller", role = "Down from Houlgate", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "innkeeper", race = "Aesir", barks = "axholm",
		look = { size = { 0.96, 0.99, 1.04, 1 }, iris = Color3.fromHex("c9a24a"), body = "Female", face = "Keen", skin = 6, brow = 2, hair = "SingleBraid", hairDye = 3 } },
	{ id = "ax_sail", name = "Sail mender", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "axholm",
		look = { size = { 1.03, 1, 1, 1 }, iris = Color3.fromHex("5a7f9a"), body = "Female", face = "Gentle", skin = 2, brow = 4, hair = "TwinBraids", hairDye = 8 } },
	{ id = "ax_knitter", name = "Knitter", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "axholm",
		look = { size = { 0.93, 1.02, 1.03, 1 }, iris = Color3.fromHex("6a8aa0"), body = "Female", face = "Bright", skin = 2, brow = 5, hair = "Chignon", hairDye = 12 } },
	{ id = "ax_raftsman", name = "Old raftsman", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "villager", barks = "axholm",
		look = { size = { 0.96, 1.04, 1.06, 1 }, iris = Color3.fromHex("5a6a7a"), face = "Gentle", skin = 3, brow = 5, hair = "LowTied", hairDye = 12, beard = "Boxed", beardDye = 12 } },
	{ id = "ax_planter", name = "Tree planter", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "villager", race = "WoodElf", barks = "axholm",
		look = { size = { 1.03, 1.03, 1.03, 1 }, iris = Color3.fromHex("c4b23a"), face = "Gentle", skin = 1, brow = 3, hair = "NapeTail", hairDye = 19 } },
	{ id = "ax_gardener_1", name = "Gardener", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "axholm",
		look = { size = { 1, 1.03, 1.03, 1 }, iris = Color3.fromHex("5a3a20"), body = "Female", face = "Steady", skin = 5, brow = 2, hair = "LowBun", hairDye = 2 } },
	{ id = "ax_gardener_2", name = "Gardener", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "villager", race = "Dwarf", barks = "axholm",
		look = { iris = Color3.fromHex("5a6a7a"), face = "Bright", skin = 1, brow = 1, hair = "LowTied", hairDye = 6, beard = "Handlebar", beardDye = 6 } },
	{ id = "ax_water", name = "Water carrier", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "brannock", race = "Tiefling", barks = "axholm",
		look = { size = { 1.03, 1.08, 1.06, 1 }, iris = Color3.fromHex("e0a63c"), face = "Weary", skin = 2, brow = 1, hair = "Tousled", hairDye = 2 } },
	{ id = "ax_stacker", name = "Wood stacker", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "axholm",
		look = { size = { 0.99, 0.95, 0.97, 0.98 }, iris = Color3.fromHex("a8701e"), body = "Female", face = "Steady", skin = 1, brow = 1, hair = "Topknot", hairDye = 2 } },
	{ id = "ax_tinker", name = "Pedlar", role = "The wagon by the gate", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "axholm",
		look = { size = { 0.98, 0.95, 0.96, 0.98 }, iris = Color3.fromHex("a8701e"), face = "Gentle", skin = 2, brow = 1, hair = "NapeTail", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "ax_chalk", name = "Child", role = "The wagon by the gate", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "child", race = "Orc", barks = "axholm",
		look = { size = { 0.59, 0.63, 0.68, 0.84 }, iris = Color3.fromHex("a8701e"), face = "Bright", skin = 1, brow = 1, hair = "Pixie", hairDye = 2, tusks = 0.52 } },
	{ id = "ax_child_1", name = "Child", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "child", barks = "axholm",
		look = { size = { 0.7, 0.74, 0.76, 0.9 }, iris = Color3.fromHex("5a6a7a"), face = "Bright", skin = 2, brow = 4, hair = "Tousled", hairDye = 8 } },
	{ id = "ax_child_2", name = "Child", role = "Axholm", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "child", race = "Tiefling", barks = "axholm",
		look = { size = { 0.66, 0.73, 0.76, 0.88 }, iris = Color3.fromHex("e0a63c"), body = "Female", face = "Keen", skin = 1, brow = 1, hair = "TwinBraids", hairDye = 2 } },
	{ id = "ax_stranger", name = "Stranger", role = "At the hall", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "brannock",
		look = { size = { 1.05, 1, 1.02, 0.99 }, iris = Color3.fromHex("6f8f98"), face = "Weary", skin = 3, brow = 5, hair = "LowTied", hairDye = 10, beard = "Stubble", beardDye = 10 } },
	{ id = "ax_priest", name = "Road priest", role = "On the way to Beleth", place = "axholm.yard", needs = "axholm.yard", offset = { 0, 0, 0 }, outfit = "waystation", barks = "axholm",
		look = { iris = Color3.fromHex("5a3a20"), face = "Gentle", skin = 6, brow = 5, hair = "Buzz", hairDye = 10, beard = "Full", beardDye = 10, wears = { "RoadCoin" } } },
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
		look = { size = { 0.7, 0.74, 0.76, 0.9 }, face = "Bright", skin = 6, brow = 1, hair = "Crew", hairDye = 2 } },
	{ id = "se_child_2", name = "Child", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/play_2", offset = { 0, 0, 0 }, outfit = "child", barks = "sirens_end",
		look = { size = { 0.64, 0.7, 0.72, 0.88 }, face = "Bright", skin = 3, brow = 1, hair = "TwinBraids", hairDye = 8 } },
	{ id = "se_bearer_1", name = "Fish carrier", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/fish_unload", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { face = "Weary", skin = 6, brow = 5, hair = "Crew", hairDye = 12, beard = "Boxed", beardDye = 12 } },
	{ id = "se_bearer_2", name = "Fish carrier", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", offset = { 0, 0, 0 }, outfit = "wharf", barks = "sirens_end",
		look = { body = "Female", face = "Steady", skin = 5, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "se_docker_1", name = "Docker", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/barrel_stack_1", offset = { 0, 0, 0 }, outfit = "labourer", barks = "sirens_end",
		look = { face = "Steady", skin = 4, brow = 2, hair = "SidePart", hairDye = 3, beard = "Boxed", beardDye = 3 } },
	{ id = "se_docker_2", name = "Docker", role = "Siren's End", place = "sirens_end.quay", needs = "sirens_end.quay", rest = "sirens_end/barrel_stack_2", offset = { 0, 0, 0 }, outfit = "labourer", race = "Vanir", barks = "sirens_end",
		look = { face = "Keen", skin = 2, brow = 2, hair = "LowTied", hairDye = 5 } },
	-- The fishing bay below the golden road: one family, an orange net float on a neck cord is their mark. Nobody of a quest.
	{ id = "bay_woman", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/rack_1", offset = { 0, 0, 0 }, outfit = "wayfarer", barks = "fishing_bay",
		look = { body = "Female", face = "Keen", skin = 6, brow = 1, hair = "CornrowTails", hairDye = 2 } },
	{ id = "bay_fisher", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/boat_2_side", offset = { 0, 0, 0 }, outfit = "wharf", barks = "fishing_bay",
		look = { face = "Steady", skin = 5, brow = 1, hair = "ShortLocs", hairDye = 2, beard = "Full", beardDye = 2 } },
	{ id = "bay_youth", name = "Fisher's child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/shore_look", offset = { 0, 0, 0 }, outfit = "villager", barks = "fishing_bay",
		look = { size = { 0.92, 0.92, 0.92, 0.96 }, face = "Hooded", skin = 5, brow = 2, hair = "CurlyCrop", hairDye = 3 } },
	{ id = "bay_orc", name = "Fisher", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/boat_tarring", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "fishing_bay",
		look = { face = "Gentle", hair = "NapeTail", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "bay_mender", name = "Net mender", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/net_mender", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "fishing_bay",
		look = { body = "Female", face = "Gentle", skin = 2, brow = 4, hair = "SingleBraid", hairDye = 6 } },
	{ id = "bay_elder", name = "Elder", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/door_3", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "fishing_bay",
		look = { body = "Female", face = "Weary", skin = 6, brow = 5, hair = "BeadedElder", hairDye = 12 } },
	{ id = "bay_child_1", name = "Child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/crab_1", offset = { 0, 0, 0 }, outfit = "child", barks = "fishing_bay",
		look = { size = { 0.66, 0.72, 0.74, 0.88 }, face = "Bright", skin = 5, brow = 4, hair = "AfroPuffs", hairDye = 6 } },
	{ id = "bay_child_2", name = "Child", role = "The fishing bay", place = "fishing_bay.beach", needs = "fishing_bay.beach", rest = "fishing_bay/crab_2", offset = { 0, 0, 0 }, outfit = "child", race = "Orc", barks = "fishing_bay",
		look = { size = { 0.62, 0.74, 0.76, 0.88 }, face = "Bright", hair = "Tousled", hairDye = 2 } },
	-- The logging crew on the river west of Astorre: the pine in a ring burnt into every log is also on their neck cords. Nobody of a quest.
	{ id = "ti_sawyer_1", name = "Sawyer", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/saw_1", offset = { 0, 0, 0 }, outfit = "brannock", race = "Aesir", barks = "timber_river",
		look = { face = "Steady", skin = 2, brow = 2, hair = "LowTied", hairDye = 5, beard = "Full", beardDye = 5 } },
	{ id = "ti_sawyer_2", name = "Sawyer", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/saw_2", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "timber_river",
		look = { size = { 1, 1.1, 1.1, 1 }, body = "Female", face = "Keen", skin = 6, brow = 1, hair = "CurlyTail", hairDye = 2 } },
	{ id = "ti_barker", name = "Barker", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/peel", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "timber_river",
		look = { face = "Weary", brow = 4, hair = "LowTied", hairDye = 8, beard = "Wild", beardDye = 8 } },
	{ id = "ti_roller", name = "Log roller", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/roll_from", offset = { 0, 0, 0 }, outfit = "villager_c", race = "Orc", barks = "timber_river",
		look = { body = "Female", face = "Keen", hair = "SweptUndercut", hairDye = 2 } },
	{ id = "ti_raftsman", name = "Raftsman", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/landing", offset = { 0, 0, 0 }, outfit = "wharf", race = "WoodElf", barks = "timber_river",
		look = { iris = Color3.fromHex("d8a83a"), face = "Bright", hair = "NapeTail", hairDye = 6 } },
	{ id = "ti_cook", name = "Camp cook", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/cook_fire", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "timber_river",
		look = { size = { 1, 1.16, 1.24, 1.02 }, face = "Gentle", skin = 4, brow = 2, hair = "Balding", hairDye = 12, beard = "Walrus", beardDye = 12 } },
	{ id = "ti_forewoman", name = "Forewoman", role = "The timber river", place = "timber_river.camp", needs = "timber_river.camp", rest = "timber_river/mark", offset = { 0, 0, 0 }, outfit = "villager", barks = "timber_river",
		look = { body = "Female", face = "Weary", skin = 4, brow = 5, hair = "SingleBraid", hairDye = 12 } },
	-- Woods and fields along the golden road. Nobody of a quest. Each group comes only where the map has marked its place; their work: LifeData.standing.
	{ id = "wo_warner", name = "Old woman", role = "The golden road", place = "golden_road.wood_six", needs = "golden_road.wood_six", rest = "wood_six/old_woman", offset = { 0, 0, 0 }, outfit = "shrine", barks = "wood_six",
		look = { size = { 0.92, 1, 1.02, 1 }, body = "Female", face = "Weary", skin = 2, brow = 5, hair = "SingleBraid", hairDye = 12 } },
	-- the wood north of the wine river where the old war ended: her way there and back is a day plan (LifeData)
	{ id = "ow_flowers", name = "Woman with flowers", role = "Brewham", place = "brewham.war_wood", needs = "brewham.war_wood", rest = "war_wood/door_5", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "war_wood",
		look = { size = { 0.98, 1, 1, 1 }, body = "Female", face = "Gentle", brows = "Steady", calm = "Steady", eye = 4, extras = { { id = "Freckles", color = 1 } }, skin = 2, brow = 3, hair = "CrownBraid", hairDye = 5 } },
	{ id = "fi_shepherd", name = "Shepherd", role = "The fields", place = "golden_road.fields", needs = "golden_road.fields", rest = "fields/shepherd", offset = { 0, 0, 0 }, outfit = "villager", barks = "fields",
		look = { face = "Steady", skin = 3, brow = 1, beard = "Full", beardDye = 3 } },
	{ id = "fi_binder", name = "Sheaf binder", role = "The fields", place = "golden_road.fields", needs = "golden_road.fields", rest = "fields/harvest_binder", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "fields",
		look = { size = { 1, 1.03, 1.03, 1 }, body = "Female", face = "Bright", extras = { { id = "Freckles", color = 3 } }, tone = Color3.fromHex("d08e66"), skin = 3, brow = 3, hair = "SingleBraid", hairDye = 6 } },
	{ id = "fi_loader", name = "Sheaf loader", role = "The fields", place = "golden_road.fields", needs = "golden_road.fields", rest = "fields/harvest_loader", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "fields",
		look = { size = { 1.07, 1.12, 1.1, 1.02 }, face = "Gentle", skin = 5, brow = 2, hair = "Cornrows", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "ww_stacker", name = "Charcoal burner", role = "The working wood", place = "golden_road.working_wood", needs = "golden_road.working_wood", rest = "working_wood/burner_stack", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "working_wood",
		look = { face = "Steady", skin = 2, hair = "LowTied", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "ww_watcher", name = "Charcoal burner", role = "The working wood", place = "golden_road.working_wood", needs = "golden_road.working_wood", rest = "working_wood/burner_watch", offset = { 0, 0, 0 }, outfit = "villager", race = "Tiefling", barks = "working_wood",
		look = { body = "Female", face = "Keen", hair = "SlickBack", hairDye = 2 } },
	{ id = "ww_raker", name = "Charcoal burner", role = "The working wood", place = "golden_road.working_wood", needs = "golden_road.working_wood", rest = "working_wood/burner_rake", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "working_wood",
		look = { face = "Stern", skin = 2, hair = "Crew", hairDye = 2, beard = "Stubble", beardDye = 2 } },
	{ id = "ww_beekeeper", name = "Beekeeper", role = "The working wood", place = "golden_road.working_wood", needs = "golden_road.working_wood", rest = "working_wood/beekeeper", offset = { 0, 0, 0 }, outfit = "innkeeper", race = "WoodElf", barks = "working_wood",
		look = { iris = Color3.fromHex("e08a2a"), body = "Female", face = "Bright", hair = "SingleBraid", hairDye = 5 } },
	{ id = "br_drinker", name = "Drinker", role = "Brewham", place = "brewham.barley_mow", offset = { -5, 0, 2 }, outfit = "innkeeper", barks = "brewham" },
	{ id = "br_maltster", name = "Maltster", role = "Brewham", place = "brewham.fenner_maltings", offset = { 5, 0, 3 }, outfit = "brannock", barks = "brewham", look = { wears = { "HopSprig" } } },
	{ id = "au_porter", name = "Porter", role = "Auramvale", place = "auramvale.river_wharves", offset = { -6, 0, 2 }, outfit = "wharf", race = "Orc", barks = "auramvale", look = { beard = "Horseshoe" } },
	{ id = "au_clerk", name = "Guild clerk", role = "Auramvale", place = "auramvale.guildhall", offset = { 6, 0, 2 }, outfit = "guild", race = "Tiefling", barks = "auramvale", look = { wears = { "RoseGlasses" } } },
	-- The coin road, in the walkable city: whoever trades there wears the Guild's band. Nobody of a quest.
	{ id = "au_bookmaker", name = "Bookmaker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_bets", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", race = "Dwarf", barks = "auramvale",
		look = { face = "Sly", skin = 1, brow = 5, hair = "LowTied", hairDye = 6, beard = "Handlebar", beardDye = 6 } },
	{ id = "au_baker", name = "Baker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_baker", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "auramvale",
		look = { size = { 1, 1.1, 1.1, 1 }, body = "Female", face = "Bright", skin = 5, brow = 1, hair = "LowBun", hairDye = 2 } },
	{ id = "au_mapmaker", name = "Mapmaker", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_mapmaker", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "scholar", race = "HighElf", barks = "auramvale",
		look = { face = "Gentle", skin = 6, brow = 2, hair = "LowTied", hairDye = 10, wears = { "Loupe" } } },
	{ id = "au_sweeper", name = "Sweeper", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/sweep", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "brannock", race = "Orc", barks = "auramvale",
		look = { face = "Gentle", skin = 1, hair = "NapeTail", hairDye = 10 } },
	{ id = "au_cask_1", name = "Carrier", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_jars_south", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "brannock", barks = "auramvale",
		look = { size = { 1, 1.12, 1.1, 1 }, body = "Female", face = "Steady", skin = 2, brow = 5, hair = "SingleBraid", hairDye = 6 } },
	{ id = "au_cask_2", name = "Carrier", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/door_copper_south", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "brannock", barks = "auramvale",
		look = { size = { 1, 1.08, 1.08, 1 }, face = "Keen", skin = 6, brow = 1, hair = "ShortLocs", hairDye = 2, beard = "Circle", beardDye = 2 } },
	{ id = "au_trader", name = "Trader", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/bazaar_back", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "villager_c", race = "WoodElf", barks = "auramvale",
		look = { iris = Color3.fromHex("c9742e"), face = "Hooded", skin = 5, hair = "Pixie", hairDye = 11 } },
	{ id = "au_watch_1", name = "City watch", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/road_west", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", barks = "auramvale",
		look = { body = "Female", face = "Steady", skin = 2, brow = 4, hair = "SingleBraid", hairDye = 8 } },
	{ id = "au_watch_2", name = "City watch", role = "Auramvale", place = "auramvale.coin_road", needs = "auramvale.coin_road", rest = "auramvale/fountain", city = "Auramvale", offset = { 0, 0, 0 }, outfit = "guild", barks = "auramvale",
		look = { size = { 1, 1.14, 1.14, 1.02 }, face = "Gentle", skin = 5, brow = 1, hair = "Crew", hairDye = 2, beard = "Boxed", beardDye = 2 } },
	{ id = "au_watch", name = "Guild watch", role = "Auramvale", place = "auramvale.guildhall", offset = { -6, 0, 5 }, outfit = "hired_blade", barks = "auramvale" },
	-- Sedgecombe: they stand together and talk, fall silent while a player is near, and carry on afterwards. No lines of their own.
	{ id = "sc_villager", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 6, 0, 2 }, face = -117, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 2, brow = 4, hair = "LowBun", hairDye = 9 } },
	{ id = "sc_villager_2", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 10, 0, 2 }, face = 117, outfit = "villager_b", act = "talk", hush = true,
		look = { face = "Gentle", skin = 5, brow = 4, hair = "Pixie", hairDye = 3 } },
	{ id = "sc_villager_3", name = "Villager", role = "Sedgecombe", place = "sedgecombe.green", offset = { 8, 0, 5.5 }, face = 0, outfit = "villager", act = "talk", hush = true,
		look = { face = "Gentle", skin = 3, brow = 4, hair = "Crew", hairDye = 6, beard = "Full", beardDye = 6 } },
	-- The south square of Astorre, in the walkable city: two crowns and one market. Nobody of a quest; nobody hints at what lies below.
	{ id = "as_weigher", name = "Weigher", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/scales_weigher", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager_c", barks = "astorre",
		look = { body = "Female", face = "Keen", skin = 5, brow = 5, hair = "Chignon", hairDye = 12 } },
	{ id = "as_fitter", name = "Armour fitter", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/fitter", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "astorre",
		look = { body = "Female", face = "Bright", skin = 2, brow = 4, hair = "BubbleTail", hairDye = 6 } },
	{ id = "as_aesir", name = "Customer", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/aesir_fit", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "aesir_trader", race = "Aesir", barks = "astorre",
		look = { face = "Steady", skin = 1, brow = 3, hair = "SingleBraid", hairDye = 9, beard = "Full", beardDye = 9 } },
	{ id = "as_liftman", name = "Lift ticket seller", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/lift_desk", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager", barks = "astorre",
		look = { size = { 1, 0.94, 0.94, 0.99 }, face = "Gentle", skin = 2, brow = 1, hair = "SidePart", hairDye = 3, beard = "Walrus", beardDye = 3 } },
	{ id = "as_washer", name = "Street washer", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/wash_1", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "innkeeper", race = "Tiefling", barks = "astorre",
		look = { body = "Female", face = "Sly", skin = 1, brow = 1, hair = "Topknot", hairDye = 2 } },
	{ id = "as_bellringer", name = "Bell-ringer", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/bell_porch", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "waystation", barks = "astorre",
		look = { size = { 1, 1.1, 1.12, 1.02 }, face = "Gentle", skin = 6, brow = 5, hair = "Buzz", hairDye = 11, beard = "Full", beardDye = 11 } },
	{ id = "as_clothseller", name = "Cloth seller", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/keeper_cloth", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "innkeeper", race = "HighElf", barks = "astorre",
		look = { body = "Female", face = "Proud", skin = 6, brow = 1, hair = "SingleBraid", hairDye = 12 } },
	{ id = "as_buyer", name = "Customer", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/stall_bread", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager", barks = "astorre",
		look = { body = "Female", face = "Bright", skin = 3, brow = 2, hair = "LowTied", hairDye = 4 } },
	{ id = "as_warden", name = "Warden of the square", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/warden_post", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "astorre",
		look = { face = "Stern", skin = 3, brow = 5, hair = "LowTied", hairDye = 10, beard = "OnePlait", beardDye = 10 } },
	{ id = "as_market", name = "Market woman", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/keeper_fruit", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "astorre",
		look = { face = "Proud", skin = 3, brow = 2, hair = "SlickBack", hairDye = 2 } },
	{ id = "as_terrace", name = "Householder", role = "Astorre, the terraces", place = "astorre.square", needs = "astorre.square", rest = "astorre/stall_fruit", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "brannock", race = "Dwarf", barks = "astorre",
		look = { face = "Stern", skin = 2, brow = 3, hair = "SlickBack", hairDye = 2, beard = "OnePlait", beardDye = 2 } },
	{ id = "as_student", name = "Student", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/tree_seat_1", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "scholar", race = "Tiefling", barks = "astorre",
		look = { face = "Keen", skin = 1, brow = 1, hair = "Tousled", hairDye = 2 } },
	{ id = "as_baker", name = "Baker", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/keeper_bread", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "innkeeper", barks = "astorre",
		look = { body = "Female", face = "Gentle", skin = 5, brow = 3, hair = "LowBun", hairDye = 2 } },
	{ id = "as_porter", name = "Porter", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/carry_to", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "labourer", race = "Orc", barks = "astorre",
		look = { face = "Steady", skin = 2, brow = 4, hair = "Crew", hairDye = 2 } },
	{ id = "as_apprentice", name = "Apprentice", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/aesir", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager", barks = "astorre",
		look = { size = { 0.95, 0.94, 0.94, 0.99 }, face = "Bright", skin = 6, brow = 2, hair = "Tousled", hairDye = 3 } },
	{ id = "as_neighbour", name = "Householder", role = "Astorre", place = "astorre.square", needs = "astorre.square", rest = "astorre/stall_cheese", city = "Astorre City", offset = { 0, 0, 0 }, outfit = "villager_b", barks = "astorre",
		look = { face = "Weary", skin = 3, brow = 5, hair = "SidePart", hairDye = 11, beard = "Chops", beardDye = 11 } },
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
		rig = { outfit = "child", look = { size = { 0.7, 0.74, 0.76, 0.9 } } }, effects = { { setFlag = "household_2" } }, once = true,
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
		rig = { outfit = "child", look = { size = { 0.7, 0.74, 0.76, 0.9 } } }, effects = { { setFlag = "household_2" } }, once = true,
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
	{ where = "server", name = "NpcService", known = { 67784522, 459179261, 467487847, 1045040003, 1128358676, 1273454699, 1512964526 }, awake = [=[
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
local RaceAssetIds = require(ReplicatedStorage:WaitForChild("RaceAssetIds")) :: any
local ArmorVisuals = require(ReplicatedStorage:WaitForChild("ArmorVisuals")) :: any
local ItemModels = require(ReplicatedStorage:WaitForChild("ItemModels")) :: any
local EquipmentData = require(ReplicatedStorage:WaitForChild("EquipmentData")) :: any
local BodyCloth = require(ReplicatedStorage:WaitForChild("BodyCloth")) :: any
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
local DRAWN_LEG = 6.5 -- a leg of the figure long cloth is drawn for, in heights of its lower torso (models/items/mannequin.py)
local SLIM = Vector3.new(0.88, 1, 0.86) -- how much of the standard waist the female body has, across and from front to back (RaceTorsoData, the lower torso's top row)
local SLIM_BACK = 0.02 -- and how far its middle lies behind the standard one, in depths of the lower torso
local HEM_AIR = 0.12 -- how far a hem stays above the ground, in the same measure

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

-- Puts every limb where its joints hold it. Outside the world no joint moves a limb, so a tall or short body still has
-- its feet at an average person's height: what is fastened there would slip as soon as the body enters the world.
local function assemble(rig: Model)
	local joints: { [BasePart]: { { part: BasePart, rel: CFrame } } } = {}
	local function join(a: Instance?, b: Instance?, rel: CFrame)
		if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
			joints[a] = joints[a] or {}
			table.insert(joints[a], { part = b, rel = rel })
			joints[b] = joints[b] or {}
			table.insert(joints[b], { part = a, rel = rel:Inverse() })
		end
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Motor6D") then
			join(d.Part0, d.Part1, d.C0 * d.C1:Inverse())
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			join(d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment0.CFrame * d.Attachment1.CFrame:Inverse())
		end
	end
	local root = rig:FindFirstChild("HumanoidRootPart")
	local open: { BasePart } = if root and root:IsA("BasePart") then { root } else {}
	local done: { [BasePart]: boolean } = {}
	for _, first in ipairs(open) do
		done[first] = true
	end
	while #open > 0 do
		local part = table.remove(open) :: BasePart
		for _, j in ipairs(joints[part] or {}) do
			if not done[j.part] then
				done[j.part] = true
				j.part.CFrame = part.CFrame * j.rel
				table.insert(open, j.part)
			end
		end
	end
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
	if ok and rig then
		assemble(rig)
	end
	return ok and rig ~= nil, rig
end

-- A long skirt hangs on a Weld the client may turn (Locomotion.skirt), and its wearer takes shorter steps.
local function loosenSkirt(rig: Model, model: Model, part: BasePart)
	model.Name = "NpcSkirt"
	for _, mesh in ipairs(model:GetChildren()) do
		if mesh:IsA("BasePart") then
			local rest = part.CFrame:ToObjectSpace(mesh.CFrame)
			for _, fixed in ipairs(mesh:GetChildren()) do
				if fixed:IsA("JointInstance") or fixed:IsA("WeldConstraint") then
					fixed:Destroy()
				end
			end
			local weld = Instance.new("Weld")
			weld.Name, weld.Part0, weld.Part1, weld.C0 = "SkirtWeld", part, mesh, rest
			weld:SetAttribute("Rest", rest)
			weld.Parent = mesh
		end
	end
	rig:SetAttribute("LongSkirt", true)
end

-- Skirts and aprons are drawn for a figure with longer legs than a character has: shortened from the top, so the hem
-- keeps its place on the leg and never sinks into the ground.
local function hem(rig: Model, model: Model, part: BasePart)
	local foot = rig:FindFirstChild("LeftFoot") :: BasePart?
	if part.Name ~= "LowerTorso" or not foot then
		return
	end
	local function height(p: BasePart): number
		return part.CFrame:PointToObjectSpace(p.Position).Y
	end
	local ground = height(foot) - foot.Size.Y / 2
	local share = math.min((-part.Size.Y / 2 - ground) / (part.Size.Y * DRAWN_LEG), 1)
	for _, mesh in ipairs(model:GetChildren()) do
		if mesh:IsA("BasePart") then
			local top = height(mesh) + mesh.Size.Y / 2
			local long = math.min(mesh.Size.Y * share, top - ground - part.Size.Y * HEM_AIR)
			mesh.CFrame += part.CFrame.UpVector * ((mesh.Size.Y - long) / 2)
			mesh.Size = Vector3.new(mesh.Size.X, long, mesh.Size.Z)
		end
	end
end

-- Belts and aprons are cut for the standard torso; round the slimmer waist of the female body (RaceTorsoData) they are drawn in, or they stand off it like a hoop.
local function snug(rig: Model, piece: any, model: Model, part: BasePart)
	if piece.skirt or part.Name ~= "LowerTorso" or not rig:GetAttribute(RaceBodies.CFG.TorsoAttr) then
		return
	end
	for _, mesh in ipairs(model:GetChildren()) do
		if mesh:IsA("BasePart") then
			-- a mesh lies square to the body, at most half a turn round: its x stays x and its z stays z
			local own = part.CFrame:ToObjectSpace(mesh.CFrame)
			mesh.Size *= SLIM
			mesh.CFrame = part.CFrame * (CFrame.new(own.Position * SLIM + Vector3.new(0, 0, part.Size.Z * SLIM_BACK)) * own.Rotation)
		end
	end
end

-- Cloth in another shade than it was painted: the factor of the piece on its own colours.
local function shade(piece: any, model: Model)
	for _, d in ipairs(if piece.tint then model:GetDescendants() else {}) do
		if d:IsA("SurfaceAppearance") then
			d.Color = piece.tint
		end
	end
end

-- The same cloth cut for legs that sit or work: unseen until LifeShow takes one instead of the straight one.
local function hangCuts(rig: Model, piece: any, part: BasePart)
	for _, cut in ipairs(piece.cuts or {}) do
		local name = piece.model .. "_" .. cut
		local model = ItemModels.available(name) and ItemModels.wear(name, part) or nil
		if model then
			snug(rig, piece, model, part)
			shade(piece, model)
			model.Name = "NpcGear"
			model:SetAttribute("Cut", cut)
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") then d.Transparency = 1 end
			end
			model.Parent = rig
		end
	end
end

-- Hangs somebody's own pieces (NpcOutfits.gear) on their body, over what they wear.
local function hangGear(rig: Model, id: string)
	for _, piece in ipairs(reg.gear[id] or {}) do
		local part = rig:FindFirstChild(piece.part)
		local ok, model = pcall(function()
			return part and ItemModels.available(piece.model) and ItemModels.wear(piece.model, part) or nil
		end)
		if ok and model then
			model.Name = "NpcGear"
			if piece.part == "Head" then -- a hat's shadow would paint the face and the hands two skins
				for _, d in ipairs(model:GetDescendants()) do
					if d:IsA("BasePart") then d.CastShadow = false end
				end
			end
			if piece.skirt or piece.apron then
				hem(rig, model, part)
			end
			snug(rig, piece, model, part)
			shade(piece, model)
			if piece.cuts then
				model:SetAttribute("Cut", "") -- the straight cut
				hangCuts(rig, piece, part)
			end
			model.Parent = rig
			if piece.skirt then
				loosenSkirt(rig, model, part)
			elseif piece.apron then
				rig:SetAttribute("LongSkirt", true)
			end
		elseif not ok then
			warn("NpcService: gear " .. piece.model .. " failed on " .. id .. ": " .. tostring(model))
		end
	end
end

-- A named person's look: what NpcOutfits.people fixes wins over the spawn's own look.
local function personLook(id: string, worldLook: any): (any, any)
	local person = reg.people[id] or {}
	local look = table.clone(worldLook or {})
	for key, value in pairs(person) do
		look[key] = value
	end
	if reg.gear[id] and reg.people[id] then
		look.body = nil -- the named people's pieces are cut for the standard torso; on the slimmer one straps and cords would float
	end
	return person, look
end

-- Draws a townsperson's own shirt and trousers (NpcOutfits.drawn) in place of the outfit's, as far as the pictures are uploaded.
-- Without trousers of their own, ordinary people get plain cloth (NpcOutfits.plain) instead of the quilted hose of the outfit;
-- a shirt that is not uploaded yet is stood in for by one of the game's own (NpcOutfits.spare).
local function drawOwn(rig: Model, id: string, outfitId: string)
	local own = reg.drawn[id] or {}
	local sheets = ReplicatedStorage:FindFirstChild("OutfitSheets") -- [sheet name] = asset id
	local ids = if sheets and sheets:IsA("ModuleScript") then require(sheets) :: any else {}
	local function sheetOf(name: string?): number?
		return if name then BodyCloth.CFG.Sheets[name] or ids[name] else nil
	end
	local lower = own
	local plain = reg.plain
	if plain.legs and not sheetOf(own.legs) then
		local ordinary = plain.outfits[outfitId] and hashOf(id .. ":legs") % plain.common + 1
		lower = plain.legs[plain.who[id] or ordinary or 0] or own
	end
	local shirt, shirtDye = own.shirt, own.shirtDye
	local spare = if shirt and not sheetOf(shirt) then reg.spare[shirt] else nil
	if spare then
		shirt, shirtDye = spare.sheet, shirtDye or spare.dye
	end
	for _, layer in ipairs({ { "Shirt", "ShirtTemplate", shirt, shirtDye }, { "Pants", "PantsTemplate", lower.legs, lower.legsDye } }) do
		local sheet = sheetOf(layer[3])
		local cloth = rig:FindFirstChildOfClass(layer[1]) :: any
		if cloth and sheet and sheet ~= 0 then
			cloth[layer[2]] = BodyCloth.CFG.AssetPrefix .. sheet
			cloth.Color3 = layer[4] or BodyCloth.CFG.NoTint
		end
	end
end

-- look.size = { height, width, depth, head } against their own people's: a child, a stout cook.
local function resize(desc: HumanoidDescription, size: { number }?)
	if size then
		desc.HeightScale *= size[1]
		desc.WidthScale *= size[2]
		desc.DepthScale *= size[3]
		desc.HeadScale *= size[4]
	end
end

-- Paints a skin tone no people has over a body.
local function paintSkin(rig: Model, tone: Color3?)
	local colors = tone and rig:FindFirstChildOfClass("BodyColors")
	if tone and colors then
		for _, part in ipairs({ "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }) do
			(colors :: any)[part .. "Color3"] = tone
		end
	end
	for _, part in ipairs(tone and rig:GetChildren() or {}) do
		if tone and part:IsA("BasePart") then
			part.Color = tone
		end
	end
end

-- Pushes the forge goggles up onto the brow: they turn about the middle of the head.
local function liftGoggles(rig: Model, degrees: number?)
	for _, weld in ipairs(degrees and rig:GetDescendants() or {}) do
		if degrees and weld:IsA("Weld") and weld.Name == "FaceItemWeld" and weld.Part1
			and string.match(weld.Part1.Name, "^Wear_ForgeGoggles") then
			weld.C0 = CFrame.Angles(math.rad(degrees), 0, 0) * weld.C0
		end
	end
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

-- look.iris = a colour of eyes the people's palette lacks (a wood elf's default reads as blind white); look.brows = the brows of another face; look.calm = the face whose mouth they get while they do something solemn (LifeShow fades it in).
local function ownFace(rig: Model, look: any)
	local function image(face: string, layer: string): string?
		local id = RaceAssetIds.Faces["Face_" .. face .. "_" .. layer]
		return if id then "rbxassetid://" .. id else nil
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if not d:IsA("Decal") then
			continue
		end
		if look.iris and d.Name == RaceBodies.CFG.FacePrefix .. "Iris" then
			d.Color3 = look.iris
		elseif look.brows and d.Name == RaceBodies.CFG.FacePrefix .. "Brows" then
			d.Texture = image(look.brows, "Brows") or d.Texture
		elseif look.calm and d.Name == RaceBodies.CFG.FacePrefix .. "Mouth" and image(look.calm, "Mouth") then
			local second = d:Clone()
			second.Texture, second.Transparency = image(look.calm, "Mouth") :: string, 1
			d:SetAttribute("Calm", false)
			second:SetAttribute("Calm", true)
			second.Parent = d.Parent
			rig:SetAttribute("CalmMouth", true)
		end
	end
end

-- look.tusks = how long an orc child's tusks are against a grown one's: they shrink toward their root in the lip.
local function youngTusks(rig: Model, share: number?)
	for _, p in ipairs(share and rig:GetDescendants() or {}) do
		local held = share and p:IsA("BasePart") and string.find(p.Name, "Tusks", 1, true) and p:FindFirstChildOfClass("Weld")
		if share and held then
			local was = p.Size
			p.Size = was * Vector3.new(1, share, share)
			held.C0 *= CFrame.new(0, (share - 1) * was.Y / 2, (1 - share) * was.Z / 2)
		end
	end
end

-- Builds and dresses a standing rig. Yields (the body description loads). nil on failure.
local function buildRig(id: string, race: string, worldLook: any, outfitId: string, creature: string?): Model?
	local person, look = personLook(id, worldLook)
	local clean = npcLook(race, look)
	if not (look and look.face) then
		clean.face = RaceBodies.rollFace(Random.new(hashOf(id)))
	end
	clean.hair = hairStyleFor(id, race, look)
	if not (look and look.brow) then
		-- hair follows the brows (HairData.MATCH_BROWS), so a varied brow colour varies the hair with it
		clean.brow = hashOf(id .. ":brow") % #RaceBodies.get(race).brows + 1
	end
	local desc = RaceBodies.describe(race, clean, nil)
	resize(desc, look.size)
	local ok, rig = rigFrom(desc)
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
		paintSkin(rig, look and look.tone)
		local okDress, err = pcall(dress, rig, equipmentFor(outfitId), clean)
		if not okDress then
			warn("NpcService: dressing " .. id .. " failed: " .. tostring(err))
		end
	end
	liftGoggles(rig, person.goggles)
	local shirt = rig:FindFirstChildOfClass("Shirt")
	if shirt and person.shirt then
		shirt.Color3 = person.shirt
	end
	youngTusks(rig, look and look.tusks)
	if look and (look.brows or look.calm or look.iris) then
		ownFace(rig, look)
	end
	drawOwn(rig, id, outfitId)
	hangGear(rig, id)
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

-- Whoever belongs to a state of the map that is not here yet (the rooms under the keep) waits for its marker, or they stand twice.
local function jobs(): { Job }
	local list: { Job } = {}
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		table.insert(list, { id = id, tries = 0, place = s.place, offset = s.offset, yaw = s.face, needs = s.onlyWhen and s.onlyWhen.marked, run = function(cf)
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
		table.insert(list, { id = id, tries = 0, place = o.place, offset = o.offset or { 0, 0, 0 }, needs = o.when and o.when.marked, run = function(cf)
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
			local person, own = personLook(id, def.look)
			local look = npcLook(def.race or "Human", own)
			local creature = wearCreature(m, def.creature, "fighting")
			if not creature then
				pcall(RaceBodies.decorate, m, def.race or "Human", look)
				paintSkin(m, person.tone)
				pcall(dress, m, equipmentFor(def.outfit), look)
				hangGear(m, id)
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
	{ where = "client", name = "LoreClient", known = { 400734309, 874351706 }, awake = [=[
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
local docClose = UI.button("Put it down", function() end, { LayoutOrder = 4, Size = UDim2.fromOffset(160, 34), Parent = docSheet }, "primary") -- wine fill: the ghost button's light ink cannot be read on Vellum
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
local barkLines = {} -- [place] = { { text, time?, weather?, by?, never? } }: "Barks" payload, only lines this character may hear now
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

-- What this person may say: their own lines, and those that fit anybody of the place.
local function linesOf(place, id)
	local list = {}
	for _, b in ipairs(barkLines[place] or {}) do
		if (b.by == nil or table.find(b.by, id)) and not (b.never and table.find(b.never, id)) then table.insert(list, b) end
	end
	return list
end

local function pickLine(place, id)
	local list = linesOf(place, id)
	local tod = timeOfDay()
	local options = {}
	for _, b in ipairs(list) do
		local ok = not usedLines[b.text] and (b.time == nil or b.time == tod) and (b.weather == nil or weatherIs(b.weather))
		if ok then table.insert(options, b.text) end
	end
	if #options == 0 then
		for _, b in ipairs(list) do usedLines[b.text] = nil end -- they have run out: cycle again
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
	local text = pickLine(best:GetAttribute("Barks"), idOf(best))
	if not text then -- a while of silence, and whoever is next to them gets a word in
		spokenAt[best] = now + BC.RunOutGap - BC.PerNpcGap
		return
	end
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
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then r.joints[key] = joint end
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
			if LOCO.skirt and not Life.loose(m) then LOCO.skirt(m, r.joints, dt) end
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
	{ where = "shared", name = "LoreUiConfig", known = { 149411078, 534535359, 748628329, 777272636, 891553483, 930061355, 1349937439, 1379838275, 1649076711, 1701770372 }, awake = [=[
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
	FetchRange = 200, -- the pictures of the tools somebody works with are fetched from here on (about 1 second)
	FarRange = 420, -- up to here they move in coarse steps, beyond it not at all
	FarSeconds = 0.2,
	ServerRange = 450, -- the server moves a walking rig along only while a player is this close
	GroundSeconds = 0.2, -- how often a near walker looks for the ground under it
	ActFade = 2.2, -- per second: how fast one act turns into the next
	SeatHeight = 1.4, -- studs, for a spot that names no seat of its own
	CalmSeconds = 1.6, -- a smile fades, and comes back, over so long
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
		dust = { Count = { 1, 3, 5, 8 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(240, 216, 164),
			Size = 0.14, SizeEnd = 0.08, Clear = 0.05, Life = { 0.4, 0.7 }, Speed = { 1, 3 }, Spread = 60, Pull = Vector3.new(0, -14, 0), Light = 0 },
		steam = { Count = { 0, 1, 1, 1 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(240, 238, 232),
			Size = 0.5, SizeEnd = 1.5, Clear = 0.6, Life = { 1.4, 2.2 }, Speed = { 1, 1.4 }, Spread = 8, Pull = Vector3.new(0.1, 0, 0.05), Light = 0 },
		soot = { Count = { 1, 2, 3, 5 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(84, 78, 74),
			Size = 0.35, SizeEnd = 0.9, Clear = 0.45, Life = { 0.6, 1.1 }, Speed = { 0.8, 2 }, Spread = 50, Pull = Vector3.new(0, 0.6, 0), Light = 0 },
		suds = { Count = { 1, 3, 5, 8 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(240, 244, 244),
			Size = 0.16, SizeEnd = 0.1, Clear = 0.1, Life = { 0.5, 1 }, Speed = { 0.6, 1.8 }, Spread = 70, Pull = Vector3.new(0, -5, 0), Light = 0 },
		splash = { Count = { 4, 9, 16, 24 }, Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(226, 240, 238),
			Size = 0.9, SizeEnd = 0.4, Clear = 0.25, Life = { 0.5, 1 }, Speed = { 8, 15 }, Spread = 50, Pull = Vector3.new(0, -32, 0), Light = 0 },
	},
	-- What moves because somebody works on it (LifeWork). The numbers of Peel, Trunk.Radius, Mark and Pot are the solver's own (tools/build_life_craft.py): change them there
	Work = {
		Range = 700, -- studs from the camera: the raft is seen from far
		PaleWood = Color3.fromRGB(222, 184, 128),
		Trunk = { Radius = 1.4, Free = 9.9, Pull = 2, Arrives = 5.6, Drifts = 9 }, -- seconds into the round it leaves the pole, studs/s2 down the skids, seconds before the round the next one comes, seconds it is seen in the river
		Peel = { Log = { 0, 1.2, -3.1 }, Radius = 1.3, Edge = -1.9, Reach = 1.1, Step = -1.1, Push = 1.6, Bench = 5.8, Angles = { 22, 41, 60 }, Turn = 120 },
		Raft = { Speed = 1.5, Rest = 9, Walk = 4, Bend = 9, Stand = { 6.9, 2, 11 } }, -- the raftsman's place: studs right of the raft's middle, up, back
		Mark = { Hit = 1.5, At = { -0.25, 3.45, -2.1 } },
		Saw = { Stroke = 0.85, Stops = 8.4, At = { 2.1, 4.25 } }, -- seconds, height of the cut, half the way between the two
		Pot = { 0.55, 1.9, -2.45 }, SteamSeconds = 0.55,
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
	RunOutGap = 240, -- seconds of silence once somebody has said every line they have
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
	{ where = "ambient", name = "Barks", known = { 13801417, 85621574, 259257044, 1153380278, 2018357344 }, awake = [=[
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
-- by = only these people say it (NpcWorld ids), never = everybody of the place but these; without either anybody there does.
export type Bark = { text: string, when: When?, by: { string }?, never: { string }?, src: string?, canon: Canon }

-- How barks play (numbers are proposals for the client config, here only as guidance for writers).
local rules = {
	length = "One line, 70 characters at most. Overhead bubble in prose face, fades after a few seconds.",
	speaker = "A line that only fits one trade or one life names who says it (by); one about a person is never said by them (never).",
	voice = "The world's voice: what this person would actually mutter. Never interface words, never quest hints by name.",
	repeat_ = "An NPC never repeats a line to the same player within a session; a place cycles its lines before reusing.",
	range = "Said only to the nearest passing player, within a few studs, and only in the player's own client.",
}

local places: { [string]: { Bark } } = {
	-- Hearthholm --------------------------------------------------------------------------------------------
	hearthholm = {
		{ text = "Warm your hands at the hearth. It's free. It's always been free.", canon = "book", src = "IX Hearthholm (the hearth on the green)" },
		{ text = "Four times they've relaid that hearth. Never once let it go out.", never = { "hh_child_1", "hh_child_2" }, canon = "book", src = "IX Hearthholm" },
		{ text = "Don't look at the keep. Just... don't.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "My mother's in there. My mother's in the keep.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, by = { "hh_villager_1", "hh_villager_2", "hh_farmhand", "hh_child_1", "hh_child_2" }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Joe hasn't slept in three days. Somebody make him sit.", when = { stageBefore = { quest = "sealed_keep", stage = "hold_green" } }, never = { "joe" }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Shutters closed and the light's coming in like morning. At midnight.", when = { time = "night", stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "book", src = "VI Angels of Amaria (the signs)" },
		{ text = "The cows won't go near the keep wall. Won't, and I don't blame them.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, by = { "hh_villager_1", "hh_farmhand", "hh_oldman", "hh_carrier" }, canon = "book", src = "VI Angels of Amaria (livestock behaving strangely)" },
		{ text = "You brought them out. You brought my boy out.", when = { stageAtLeast = { quest = "sealed_keep", stage = "aftermath" } }, by = { "hh_villager_1", "hh_villager_2", "hh_talker_1", "hh_talker_2", "hh_waller", "hh_oldman" }, canon = "new" },
		{ text = "You look like you haven't slept. None of us have, since the Inquisition came.", when = { flag = "restless_month" }, canon = "book", src = "VI Angels of Amaria (everyone present sleeps badly for a month)" },
		{ text = "Sixty years since the bridge went. Sixty years of the long way round.", never = { "hh_child_1", "hh_child_2" }, canon = "book", src = "IX Hearthholm (the broken pass)" },
		{ text = "One road out now. North, to Vessina. Mind the second glass.", when = { marked = "hearthholm.graveyard" }, canon = "derived", src = "Owner, Dec 22 (the course of the roads); IX Vessina Sangrata (the hospitality tradition)" },
		{ text = "Joe's a tavern-keeper. That's all. Don't ask him about the Wall.", never = { "joe", "hh_child_1", "hh_child_2" }, canon = "book", src = "IX Hearthholm (the tavern)" },
		{ text = "Off the Carriage? Thought so. You've got that look.", canon = "derived", src = "X Ringbearers (most understand within the hour)" },
		{ text = "Mind the Brannocks' anvil. That forge hasn't gone cold since my granddad.", never = { "smith" }, canon = "derived", src = "IX Hearthholm (the dwarven smithy, three generations)" },
		{ text = "Another dwarf on the green! Haldor'll be pleased, see if he isn't.", when = { people = { "Dwarf" } }, never = { "smith" }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},

	-- The Gilded Path ------------------------------------------------------------------------------------
	gilded_path = {
		{ text = "Look at it glow. Hour before dawn, every day. Never gets old.", when = { time = "dawn" }, canon = "book", src = "VII (in the hour before dawn it glows very faintly)" },
		{ text = "Stay on the stones after dark, friend.", when = { time = "dusk" }, canon = "book", src = "VII (step off the road and you step out of his protection)" },
		{ text = "Drop you copper, drop you gold, the road remembers what is told...", by = { "tr_singer", "tr_elf", "gp_pilgrim", "tr_pilgrim", "gp_carter" }, canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "One for the road. It was my mother's, and she'd have wanted it here.", by = { "gp_pilgrim", "tr_pilgrim", "tr_singer", "tr_elf", "tr_trader" }, canon = "derived", src = "II The Warden of the Way (the offering)" },
		{ text = "Step you light upon the gilded road, step you light, the toll is owed...", by = { "tr_singer", "tr_elf", "gp_pilgrim", "tr_pilgrim", "gp_carter" }, canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "Horse coming. Mind your side.", canon = "new" },
		{ text = "Astorre to Auramvale to the Wall. No road shines like it.", canon = "derived", src = "Owner, Dec 22 (the trade road that supplies the Wall)" },
		{ text = "Pressed my last copper at the Vessina crossroads. Never felt safer.", when = { marked = "gilded_path.vessina_road" }, by = { "gp_pilgrim", "tr_pilgrim", "tr_singer", "tr_elf" }, canon = "book", src = "II The Warden of the Way (the offering)" },
		{ text = "Loaded at Vessina, bound for the Wall. They weighed every crate.", by = { "wine_drover", "goods_drover", "tr_carter", "gp_carter", "ws_carter", "tr_trader" }, canon = "book", src = "IX Lumengard (the vampire houses bill the Inquisition by weight)" },
		{ text = "Shelter, a meal and a blessing, they say. Never once turned anyone away.", never = { "ws_priest", "tr_priest", "aldith", "hild", "perrin", "berit" }, canon = "book", src = "X The Viatics (the waystations)" },
		{ text = "Paladin coming home. Twenty-eight days off. Look at his eyes.", never = { "ws_paladin", "tr_paladin_out", "tr_paladin_home" }, canon = "book", src = "X The Inquisition (eleven days on, twenty-eight off)" },
		{ text = "This stretch is worn smooth. Can't feel the coins. Walk faster.", when = { flag = "worn_stretch_open" }, canon = "book", src = "VII (its upkeep)" },
	},

	-- Where a Viatic crew works on the Path -------------------------------------------------------------
	road_works = {
		{ text = "Mortar, stone, coin. Mortar, stone, coin.", canon = "book", src = "VII (its upkeep: mortar, stone and embedded coin)" },
		{ text = "Not there. That one's still setting.", canon = "new" },
		{ text = "Five months in, and not one complaint. My knees don't count.", by = { "rw_novice" }, canon = "derived", src = "X The Viatics (joining)" },
		{ text = "Somebody's last copper, this one. Set it where it shows.", by = { "rw_coinlayer", "rw_novice", "dorrin" }, canon = "derived", src = "X The Viatics (the road-coin)" },
		{ text = "Feel that underfoot? That's how it should be.", canon = "derived", src = "VII (its upkeep)" },
	},

	-- Brewham ---------------------------------------------------------------------------------------------
	brewham = {
		{ text = "Don't know you.", canon = "book", src = "IX Brewham (strangers mistrusted on principle)" },
		{ text = "Stranger. Keep your hands where Rosamund can see them.", never = { "rosamund" }, canon = "derived", src = "IX Brewham" },
		{ text = "Our ale goes up to Astorre and down to the Wall. Yours doesn't.", canon = "book", src = "IX Brewham (its ales travel the Path)" },
		{ text = "A Viatic never says no to a Brewham ale. Don't ask why. Nobody wrote it down.", canon = "book", src = "IX Brewham" },
		{ text = "Barley's good this year. Tell the river houses we're not selling.", by = { "br_maltster", "br_cooper", "br_drinker", "wat", "br_buyer" }, canon = "new" },
		{ text = "Evening, neighbour.", when = { flag = "brewham_friend" }, canon = "derived", src = "IX Brewham (neighbours defended at any cost)" },
		{ text = "That's the one who brought back the fund. Pour them one.", when = { flag = "brewham_friend" }, never = { "rosamund", "br_child_1", "br_child_2" }, canon = "new" },
	},

	-- Axholm ------------------------------------------------------------------------------------------------
	-- Nobody says what the ships are for; whoever asks the sail mender gets stitches. The stranger at the hall never speaks.
	axholm = {
		{ text = "Cold hands? The fire's behind the hall. It's always lit.", never = { "ax_child_1", "ax_child_2", "ax_chalk" }, canon = "derived", src = "IX Axholm (the northern frontier)" },
		{ text = "Cloven bends. Sawn breaks. Ask any plank.", by = { "ax_splitter" }, canon = "derived", src = "IX Axholm (pines felled for Dalbry's shipyards)" },
		{ text = "Every oar I make has a partner. I never see them again.", by = { "ax_oarmaker" }, canon = "new" },
		{ text = "Stand upwind, friend. You'll want to wear that again.", by = { "ax_tar" }, canon = "new" },
		{ text = "Hear that? That one rings. That one goes to Dalbry.", by = { "ax_buyer" }, canon = "derived", src = "IX Axholm (pines felled for Dalbry's shipyards)" },
		{ text = "Pines in by the gate, planks out by the gate. That's my day.", by = { "ax_hauler" }, canon = "new" },
		{ text = "Work the timber, eat at the hall. Nobody asks for your name first.", by = { "ax_cook" }, canon = "new" },
		{ text = "I'm paid by the month. This month I like the town.", by = { "ax_guard" }, canon = "derived", src = "IX The northern frontier (its lords hire strangers)" },
		{ text = "Three seals or it stays here. Houlgate's, Dalbry's and ours.", by = { "ax_clerk" }, canon = "derived", src = "IX The northern frontier" },
		{ text = "Fox, marten, beaver, hare. Don't ask me for wolf.", by = { "ax_furs" }, canon = "derived", src = "IX The northern frontier (wolves are holy)" },
		{ text = "Two hundred and six. Don't talk to me. Two hundred and seven.", by = { "ax_sail" }, canon = "new" },
		{ text = "If it has pines on the hem, it came off these needles.", by = { "ax_knitter" }, canon = "new" },
		{ text = "Forty years on the river. My boats are smaller now.", by = { "ax_raftsman" }, canon = "new" },
		{ text = "One out by the gate, one in the ground. I'm still behind.", by = { "ax_planter" }, canon = "new" },
		{ text = "Everything we eat has to fit inside the palisade.", by = { "ax_gardener_1" }, canon = "new" },
		{ text = "If you see a hen in here, you didn't.", by = { "ax_gardener_2" }, canon = "new" },
		{ text = "Fire, tar and dry wood. Somebody has to carry the water.", by = { "ax_water" }, canon = "new" },
		{ text = "Thirty stacks. Winter always finds the thirty-first.", by = { "ax_stacker" }, canon = "new" },
		{ text = "Holes in pots I can mend. Bring me the pot, not the story.", by = { "ax_tinker" }, canon = "derived", src = "VIII Orcs (the Dum'Un)" },
		{ text = "Stay there. I'm drawing you. Smaller.", by = { "ax_chalk" }, canon = "new" },
		{ text = "My uncle's on the river. This one's going all the way to the sea!", by = { "ax_child_1" }, canon = "new" },
		{ text = "You can't catch me. Nobody can. Try.", by = { "ax_child_2" }, canon = "new" },
		{ text = "The road wears out faster from here on. So I walk it slowly.", by = { "ax_priest" }, canon = "derived", src = "IX The Gilded Path (the Viatic look after the road)" },
	},

	-- Auramvale ---------------------------------------------------------------------------------------------
	auramvale = {
		{ text = "Hear that? Three hundred shutters. The city remembering it's alive.", when = { time = "dawn" }, canon = "book", src = "IX Auramvale (at sunrise three hundred shopfronts open together)" },
		{ text = "Ten on the Guild's man. No, wait, what did you hear last night?", by = { "au_porter", "au_sweeper", "au_cask_1", "au_cask_2", "au_baker" }, canon = "book", src = "IX Auramvale (betting; outcomes agreed the night before)" },
		{ text = "Licence? I've got a licence. I've got two. One from each.", by = { "au_baker", "au_bookmaker" }, canon = "book", src = "IX Auramvale (two-tiered governance)" },
		{ text = "There's no such thing as the Mafia. My cousin says so. He's in it.", never = { "au_watch", "au_watch_1", "au_watch_2", "mistress" }, canon = "derived", src = "IX Auramvale (the Mafia does not exist, on paper)" },
		{ text = "A bird spoke to me in my father's voice. I paid for it. I think.", never = { "mistress", "au_watch", "au_watch_1", "au_watch_2", "au_trader" }, canon = "book", src = "IX Auramvale (the Fey Marketplace)" },
		{ text = "Mind the step, love.", canon = "new", src = "Thirty names (the shared turn of phrase)" },
		{ text = "The University wants rocks from the Colum. Good money. Go on.", by = { "au_clerk", "au_mapmaker" }, canon = "derived", src = "IX Auramvale (the learned city)" },
		{ text = "Scholars and smugglers, same tavern, same table. That's Auramvale.", canon = "book", src = "IX Auramvale" },
		{ text = "The Guild Mistress came off a Carriage too, you know. Look at her now.", never = { "mistress" }, canon = "book", src = "X Ringbearers (the head of the Guild is a Ringbearer)" },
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
		{ text = "My family's served Montefalcor since the house came to the river.", by = { "ve_servant", "ve_guard", "ve_picker_1", "ve_picker_2" }, canon = "book", src = "IX Vessina Sangrata (donors from families that have served one house)" },
		{ text = "Have you tasted the new wave's stuff? Don't tell anyone I asked.", by = { "ve_dusk_1", "ve_dusk_2", "ve_seller" }, canon = "book", src = "IX Vessina Sangrata (the new wave)" },
		{ text = "Aglionero's men again. Step aside and let them pass.", never = { "ve_guard" }, canon = "derived", src = "IX Vessina Sangrata (House Aglionero, arrogant and dominant)" },
		{ text = "A Syrahvorra duel at the fountain. Someone insulted a vintage.", canon = "derived", src = "IX Vessina Sangrata (House Syrahvorra's duellists)" },
		{ text = "That's the one who refused the glass. Don't pour for them.", when = { flag = "refused_first_glass" }, canon = "book", src = "DM notes Vessina (refusing the first glass insults the city)" },
		{ text = "Sangiovessa's shutters stayed closed all day. Something's happened up there.", when = { flag = "saw_sanguinius_letter" }, canon = "new" },
		{ text = "Welcome home, cousin of the blood.", when = { people = { "Vampire" } }, canon = "derived", src = "VIII The Blooded Nations (home: Vessina Sangrata)" },
	},

	-- Lumengard -------------------------------------------------------------------------------------------------
	lumengard = {
		{ text = "Look. The Wall's gold against the dusk. Every evening.", when = { time = "dusk" }, canon = "book", src = "IX Lumengard (from the high towers the Wall glows gold)" },
		{ text = "Seven to a team, four hours to a shift. The bed's still warm when you lie down.", by = { "lu_guard", "lu_guard_2" }, canon = "book", src = "IX Lumengard (the reservoirs)" },
		{ text = "Day nine. Two more and I'm off the line.", by = { "lu_guard" }, canon = "book", src = "IX Lumengard (eleven days on, twenty-eight off)" },
		{ text = "Confirm the burn.", by = { "lu_guard", "lu_guard_2", "venn" }, canon = "book", src = "X The Inquisition (every report ends)" },
		{ text = "Don't stare at the statue. The one with no face. The paladins notice.", never = { "lu_guard", "lu_guard_2" }, canon = "book", src = "IX Lumengard; VI The Four Horsemen (two paladins at his statue)" },
		{ text = "What does it say under the banner? Nobody reads it aloud any more.", canon = "book", src = "IX Lumengard (the inscription under the banner)" },
		{ text = "A ring. They'll have written you down already, Ringbearer.", canon = "book", src = "X Ringbearers (the Inquisition notices)" },
		{ text = "They watch for twelve. Twelve's nothing. Twelve fits in a barn.", by = { "lu_guard", "lu_guard_2", "venn" }, canon = "book", src = "X The Inquisition (the daily war: arithmetic)" },
	},

	-- Siren's End ---------------------------------------------------------------------------------------------
	sirens_end = {
		{ text = "LOUDER! He can't hear you from the seabed if you whisper!", by = { "se_caller", "se_hauler", "se_docker_1", "se_docker_2", "se_fishwife" }, canon = "book", src = "IX Siren's End (the city survives by being heard)" },
		{ text = "Wind's from the east. Noon'll be dim today.", canon = "book", src = "IX Siren's End (daylight depends on the wind)" },
		{ text = "Great-grandmother's marrying my cousin off on Sunday. She's been dead forty years.", by = { "se_fishwife", "se_mender", "se_hauler", "se_docker_1", "se_docker_2" }, canon = "book", src = "IX Siren's End (the continuous dead)" },
		{ text = "Ferry came for the crew again. Sealed. They never come back.", never = { "se_child_1", "se_child_2" }, canon = "book", src = "IX Siren's End (the common crew go to Kairos)" },
		{ text = "A man killed a leviathan with his bare hands, they say. Ha!", canon = "book", src = "IX Siren's End (the story the hunters dismiss)" },
		{ text = "Fifteen years on a Jaeger before they'll look at you for a Titan.", never = { "se_child_1", "se_child_2" }, canon = "book", src = "IX Siren's End (the fleet)" },
		{ text = "Feel the hull? It's beating. Faint, but it's beating.", by = { "se_shipwright" }, canon = "book", src = "IX Siren's End (a Titan's hull pulses)" },
	},

	-- The fishing bay below the golden road (invented place: lines about their own day only) ---------------------
	fishing_bay = {
		{ text = "Lean back! The sea leans harder.", by = { "bay_woman", "bay_fisher", "bay_youth", "bay_orc" }, canon = "new", src = "fishing bay (map thread's idea, liked by the user Dec 23)" },
		{ text = "Full net. We eat, and the road eats.", by = { "bay_woman", "bay_fisher", "bay_youth", "bay_orc" }, canon = "new", src = "fishing bay" },
		{ text = "Everyone here wears a float. If you fall in, we know whose you are.", by = { "bay_elder", "bay_mender", "bay_woman", "bay_fisher" }, canon = "new", src = "fishing bay (the orange float on their cords)" },
		{ text = "Mind the rope. It's older than I am.", by = { "bay_woman", "bay_fisher", "bay_youth", "bay_orc", "bay_child_1", "bay_child_2" }, canon = "new", src = "fishing bay" },
		{ text = "They dry in two days when the wind's off the hill. Four when it isn't.", by = { "bay_elder", "bay_woman" }, canon = "new", src = "fishing bay (the fish racks)" },
		{ text = "The bones were here before us. They hold a net well.", by = { "bay_mender" }, canon = "new", src = "fishing bay (the whale's ribs)" },
	},

	timber_river = {
		{ text = "Three pines and a wave. If it's on the log, it's ours.", by = { "ti_forewoman" }, canon = "new", src = "the timber river's crew (their mark)" },
		{ text = "Pull. Don't push. The saw knows the difference.", by = { "ti_sawyer_1", "ti_sawyer_2" }, canon = "new", src = "the timber river's crew (the two-handed saw)" },
		{ text = "It's all going down to Auramvale. Shops, stairs, the lot.", by = { "ti_barker" }, canon = "derived", src = "IX (the western river ports send timber to Auramvale)" },
		{ text = "Never stand below a log. Never. Not even for a song.", by = { "ti_roller" }, canon = "new", src = "the timber river's crew" },
		{ text = "The river does the walking. I only argue with it.", by = { "ti_raftsman" }, canon = "new", src = "the timber river's crew (the raft)" },
		{ text = "Stew's on. It was on yesterday, too.", by = { "ti_cook" }, canon = "new", src = "the timber river's crew (the camp pot)" },
	},

	-- Woods and fields along the golden road -----------------------------------------------------------------
	wood_six = {
		{ text = "Step you not into the wood: what waits there hungered long, and would.", by = { "wo_warner" }, canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "No further, love. The stones end here, and so does he.", by = { "wo_warner" }, canon = "derived", src = "VII (step off the road and you step out of his protection)" },
		{ text = "A rag for every one who turned back. Let me tie yours.", by = { "wo_warner" }, canon = "new", src = "Owner, Dec 23 (the old woman's story)" },
		{ text = "We were two on this road once. Go home.", by = { "wo_warner" }, canon = "new", src = "Owner, Dec 23 (the old woman's story)" },
	},

	war_wood = {
		{ text = "My grandmother brought them first. Now it's my walk.", by = { "ow_flowers" }, canon = "new", src = "Owner, Dec 23 (the woman with the flowers)" },
		{ text = "One flower on the shawl for every year. There's room yet.", by = { "ow_flowers" }, canon = "new", src = "Owner, Dec 23 (her grandmother's shawl)" },
		{ text = "Nobody kept her name. So we bring her flowers.", by = { "ow_flowers" }, canon = "derived", src = "VI (the mother without a name; the end of the war)" },
		{ text = "Rain takes the ribbon off the spear. I bring a new one.", by = { "ow_flowers" }, canon = "new", src = "the old war's wood (the spear at the road's end)" },
	},

	fields = {
		{ text = "They won't pass the last hedge. Sheep know more than most.", by = { "fi_shepherd" }, canon = "new", src = "the fields (the flock keeps away from the wood)" },
		{ text = "This fleece goes to Astorre. Best stall on the square.", by = { "fi_shepherd" }, canon = "new", src = "the fields (the cloth seller of Astorre)" },
		{ text = "One more row. It's always one more row.", by = { "fi_binder" }, canon = "new", src = "the fields (the harvest)" },
		{ text = "He's a sheaf behind. He's been a sheaf behind since spring.", by = { "fi_binder" }, canon = "new", src = "the fields (the loader)" },
		{ text = "Auramvale's baker wants it dry. So we load it dry.", by = { "fi_loader" }, canon = "new", src = "the fields (grain for the coin road's baker)" },
	},

	working_wood = {
		{ text = "A knot for every layer. Lose count, lose the lot.", by = { "ww_stacker" }, canon = "new", src = "the working wood (his knotted string)" },
		{ text = "Cut it low and the stump sprouts. My gran cut this same tree.", by = { "ww_stacker" }, canon = "new", src = "the working wood (they cut their own trees and the stumps sprout again)" },
		{ text = "White smoke's good. Blue smoke, you run.", by = { "ww_watcher" }, canon = "new", src = "the working wood (the burning mound)" },
		{ text = "One hole, and three weeks go up in a night.", by = { "ww_watcher" }, canon = "new", src = "the working wood (turf for every hole)" },
		{ text = "Astorre's forges eat it faster than I can rake it.", by = { "ww_raker" }, canon = "derived", src = "IX Astorre (the forges)" },
		{ text = "Slowly. They don't mind you if you don't hurry.", by = { "ww_beekeeper" }, canon = "new", src = "the working wood (the hives)" },
		{ text = "The waystations' candles start here. Wax first, prayers after.", by = { "ww_beekeeper" }, canon = "new", src = "the working wood (wax for the waystations)" },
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
		{ text = "Aesir in the square again, trading. Mind your elbows.", never = { "haggler", "as_aesir" }, canon = "book", src = "IX Astorre City (the Aesir trade)" },
		{ text = "The deeper doors? Nobody goes to the deeper doors.", canon = "book", src = "IX Astorre City (beneath the city)" },
		{ text = "Forge hasn't gone cold in a generation up there. Listen to it.", canon = "book", src = "IX Astorre City (forge vents)" },
		{ text = "Dwarf stone, human stone: the scales don't care. Neither do I.", by = { "as_weigher" }, canon = "new", src = "Astorre's square (the weigher)" },
		{ text = "Hold still. A shoulder that pinches here bites you on the road.", by = { "as_fitter" }, canon = "new", src = "Astorre's square (the armour fitter)" },
		{ text = "Going up? Ticket first. The lift is patient. I'm not.", by = { "as_liftman" }, canon = "new", src = "Astorre's square (the great lift's ticket seller)" },
		{ text = "The coins stay. People gave them to the road. I keep them bright.", by = { "as_washer" }, canon = "new", src = "Astorre's square (the washer; the coins are offerings, IX the Golden Road)" },
		{ text = "There. Now they know the hour up on the terraces, too.", by = { "as_bellringer" }, canon = "new", src = "Astorre's square (the bell-ringer of the waystation)" },
		{ text = "Feel the edge. Go on. Cheap cloth goes soft there first.", by = { "as_clothseller" }, canon = "new", src = "Astorre's square (the cloth seller)" },
		{ text = "Mind your toes! It rolls where it likes on these stones.", by = { "as_porter" }, canon = "new", src = "Astorre's square (the porter's barrels)" },
		{ text = "Water, iron, water again. One day I hold the hammer.", by = { "as_apprentice" }, canon = "new", src = "Astorre's square (the armour fitter's apprentice)" },
		{ text = "Still warm. The end piece goes to whoever asks nicely.", by = { "as_baker" }, canon = "new", src = "Astorre's square (the bread stall)" },
		{ text = "I turn the glass and I shut the gates. In between I look stern.", by = { "as_warden" }, canon = "new", src = "Astorre's square (the warden: the square's gates, never doors below)" },
		{ text = "Welcome home, kin of the Colum!", when = { people = { "Dwarf" } }, never = { "haggler", "as_aesir", "as_student", "as_washer", "as_clothseller", "as_market", "as_buyer", "as_weigher", "as_bellringer", "as_liftman", "as_baker", "as_porter", "as_apprentice", "as_neighbour" }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},
}

return { rules = rules, places = places }
]=] },
	{ where = "story", name = "NpcOutfits", known = { 149616048, 610001169, 908993735, 937281174, 1272775172, 1374487949, 1484653613, 1931766191, 2003445088 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: what every kind of NPC wears, as equipment tables of real EquipmentData item ids (slot -> item id).
-- Dependencies: none (pure data). NpcService dresses rigs with ArmorVisuals.apply, exactly like players, so the
-- drawn underarmour (BodyCloth), the armour meshes (ItemModels) and the cloth drapes (ClothWear) all apply.
-- Public API: returns { outfits = { [outfitId] = { [slotId] = itemId } }, notes = { [outfitId] = string },
--   gear = { [spawn or foe id] = { { model = ItemModels name, part = rig part, skirt? } } },
--   drawn = { [extra id] = { shirt, shirtDye?, legs, legsDye? } }, people = { [spawn or foe id] = { face, shirt?, parts? } },
--   plain = { outfits = { [outfitId] = true }, legs = { { legs, legsDye? } } } }.
--
-- Owner's rule (Dec 17): every NPC wears underarmour, or real armour where it suits them. Townsfolk get drawn
-- underarmour and legwear only (no triangles); named fighters and officials wear full sets. Slots: Helmet, Chest,
-- Underarmor, Belt, Gloves, Pants, Boots. A set's Greaves take the Pants slot. Helmets are left off NPCs the
-- player talks to (faces matter); guards and foes may wear them. Ids that the place does not have yet are
-- skipped by NpcService (the rest of the outfit still applies). Lore and hide set ids follow the armour thread:
-- <Set>Helm, <Set>Chest, <Set>Gloves, <Set>Greaves, <Set>Boots.

local outfits: { [string]: { [string]: string } } = {
	-- townsfolk and village people: drawn clothing only -------------------------------------------------------
	villager = { Underarmor = "WoolTunic", Pants = "PaddedHose" },
	villager_b = { Underarmor = "LinenShirt", Pants = "LeatherBreeches", Belt = "LeatherBelt" },
	villager_c = { Underarmor = "PilgrimWrap", Pants = "PaddedHose" },
	labourer = { Underarmor = "LeatherJack", Pants = "LeatherBreeches", Belt = "LeatherBelt" },
	child = { Underarmor = "LinenShirt", Pants = "PaddedHose" },
	keeper = { Underarmor = "WoolTunic", Pants = "LeatherBreeches", Belt = "LeatherBelt" },
	shrine = { Underarmor = "PilgrimWrap", Pants = "PaddedHose" },
	sister = { Underarmor = "Shroud", Pants = "PaddedHose" },
	noble = { Underarmor = "Brocade", Pants = "VessinaHose" },
	wharf = { Underarmor = "DeckhandStripes", Pants = "DeckSlops" },
	scholar = { Underarmor = "NaturalistCoat", Pants = "PaddedHose" },

	-- trades -------------------------------------------------------------------------------------------------
	smith = { Underarmor = "LeatherJack", Pants = "LeatherBreeches", Belt = "LeatherBelt", Gloves = "BoarGloves" },
	-- people whose own pieces (gear, below) bring the belt, the gloves or the cloak
	brannock = { Underarmor = "LeatherJack", Pants = "LeatherBreeches" },
	tavern = { Underarmor = "WoolTunic", Pants = "PaddedHose" },
	innkeeper = { Underarmor = "LinenShirt", Pants = "PaddedHose" },
	brewer = { Underarmor = "WoolTunic", Pants = "LeatherBreeches" },
	highwayman = { Underarmor = "LeatherJack", Pants = "LeatherBreeches" },
	paver = { Underarmor = "Gambeson", Pants = "LeatherBreeches" },
	road_crew = { Underarmor = "LeatherJack", Pants = "LeatherBreeches", Gloves = "DeerGloves", Boots = "DeerBoots" },
	waystation = { Underarmor = "ViaticCoat", Pants = "ViaticBreeches" },

	-- orders and houses ----------------------------------------------------------------------------------------
	viatic = { Underarmor = "ViaticCoat", Pants = "ViaticBreeches", Chest = "ViaticChest", Gloves = "ViaticGloves", Boots = "ViaticBoots" },
	inquisitor = { Underarmor = "InquisitorCassock", Pants = "InquisitorHose", Chest = "InquisitorChest", Gloves = "InquisitorGloves", Boots = "InquisitorBoots" },
	inquisition_agent = { Underarmor = "InquisitorCassock", Pants = "InquisitorHose", Boots = "InquisitorBoots" },
	wall_paladin = { Underarmor = "ArmingDoublet", Chest = "WallPaladinChest", Gloves = "WallPaladinGloves", Pants = "WallPaladinGreaves", Boots = "WallPaladinBoots" },
	wall_guard = { Underarmor = "ArmingDoublet", Helmet = "WallPaladinHelm", Chest = "WallPaladinChest", Gloves = "WallPaladinGloves", Pants = "WallPaladinGreaves", Boots = "WallPaladinBoots" },
	flame_priest = { Underarmor = "Emberwrap", Pants = "PaddedHose" },
	asthopholean = { Underarmor = "VigilShirt", Pants = "PaddedHose", Belt = "LeatherBelt" },
	guild = { Underarmor = "GuildLivery", Pants = "VessinaHose" },
	montefalcor = { Underarmor = "MontefalcorTunic", Pants = "VessinaHose" },
	sangiovessa = { Underarmor = "SangiovessaDoublet", Pants = "VessinaHose", Chest = "VessinaChest", Gloves = "VessinaGloves", Boots = "VessinaBoots" },
	aglionero = { Underarmor = "AglioneroDoublet", Pants = "VessinaHose", Boots = "VessinaBoots" },
	wayfarer = { Underarmor = "LinenShirt", Pants = "LeatherBreeches" },
	aesir_trader = { Underarmor = "AesirWeave", Pants = "LeatherBreeches" },
	road_blade = { Underarmor = "MailShirt", Pants = "LeatherBreeches" },
	quilted = { Underarmor = "Gambeson", Pants = "PaddedHose" },
	baroleris = { Underarmor = "BarolerisCoat", Pants = "VessinaHose" },
	vessina_servant = { Underarmor = "LinenShirt", Pants = "VessinaHose" },
	vessina_guard = { Underarmor = "ArmingDoublet", Helmet = "VessinaHelm", Chest = "VessinaChest", Gloves = "VessinaGloves", Pants = "VessinaGreaves", Boots = "VessinaBoots" },
	new_wave = { Underarmor = "SyrahvorraJack", Pants = "LeatherBreeches" },
	fey = { Underarmor = "Brocade", Pants = "PaddedHose" },
	gladiator = { Underarmor = "FighterWraps", Chest = "GladiatorChest", Gloves = "GladiatorGloves", Pants = "GladiatorGreaves", Boots = "GladiatorBoots" },
	gladiator_bout = { Underarmor = "FighterWraps", Helmet = "GladiatorHelm", Chest = "GladiatorChest", Gloves = "GladiatorGloves", Pants = "GladiatorGreaves", Boots = "GladiatorBoots" },
	hired_blade = { Underarmor = "MailShirt", Pants = "MailChausses", Gloves = "WolfGloves", Boots = "WolfBoots" },

	-- the dead lord and the corrupted ----------------------------------------------------------------------------
	lord_varrow = { Underarmor = "ArmingDoublet", Helmet = "WardenCoif", Chest = "WardenHauberk", Gloves = "WardenGauntlets", Pants = "WardenChausses", Boots = "WardenSabatons", Belt = "WardenBelt" },
	lady_varrow = { Underarmor = "Brocade", Pants = "VessinaHose" },
	corrupted = { Underarmor = "Shroud", Pants = "PaddedHose" },
	mindflayer = { Underarmor = "Shroud", Pants = "AshLegBindings" },

	-- the City of Kairos: the living dress plainly, the continued in the old court's cloth; the watch wears the Fell Legion
	kairos_clerk = { Underarmor = "LinenShirt", Pants = "PaddedHose" },
	kairos_notary = { Underarmor = "LinenShirt", Pants = "VessinaHose" },
	kairos_lich = { Underarmor = "Brocade", Pants = "VessinaHose" },
	houndmaster = { Underarmor = "MailShirt", Chest = "FellLegionChest", Gloves = "FellLegionGloves", Pants = "MailChausses", Boots = "FellLegionBoots" },
	thinking_machine = { Underarmor = "LeatherJack", Pants = "LeatherBreeches" },
	-- foes on the road ---------------------------------------------------------------------------------------------
	bandit = { Underarmor = "LeatherJack", Chest = "WolfChest", Gloves = "WolfGloves", Pants = "LeatherBreeches", Boots = "WolfBoots" },
	raider = { Underarmor = "MailShirt", Helmet = "BoarHelm", Chest = "BoarChest", Pants = "LeatherBreeches", Boots = "BoarBoots" },
}

local notes: { [string]: string } = {
	mindflayer = "Stand-in until the FieldKeeper creature is in the place (NpcWorld spawn `flayer`, QuestFlow foe `flayer_fight`).",
	thinking_machine = "Stand-in: a Thinking Machine is grafted flesh built for one task. It stands on a grey human body "
		.. "until the models thread builds a construct.",
	lord_varrow = "Warden set: a lord handy with a sword, buried in his best, unburned (IX Hearthholm).",
}

-- What one named person alone wears over their outfit, so they are known from afar: ItemModels meshes sized to a body
-- part (roblox/models/items/npc_gear.py, npc_road.py, npc_brewham.py, npc_auramvale.py). Looks only; players cannot get them. A mesh the place lacks is skipped.
type Piece = { model: string, part: string, skirt: boolean?, apron: boolean?, cuts: { string }?, tint: Color3? }
-- skirt: long cloth, see Locomotion.skirt; apron: stiff cloth over the thighs, only shortens the steps; cuts: the same cloth
-- for bent legs, meshes <model>_Sit, <model>_Work and <model>_Kneel (models/items/drape_cuts.py); tint: a factor for the mesh's own colours (Roblox cuts it at 1: it can only darken)

local BENT = { "Sit", "Work" }

local function both(model: string, part: string): { Piece }
	return { { model = model, part = "Left" .. part }, { model = model, part = "Right" .. part } }
end

local function worn(...: { Piece }): { Piece }
	local all = {}
	for _, pieces in ipairs({ ... }) do
		table.move(pieces, 1, #pieces, #all + 1, all)
	end
	return all
end

local isolde = worn({ { model = "NpcIsolde", part = "UpperTorso" }, { model = "NpcIsoldeGown", part = "LowerTorso", skirt = true } }, both("NpcIsoldeSleeve", "LowerArm"))

-- wide hat with a road coin, ochre cloak, coin mallet and purse
local ancel = worn({ { model = "NpcAncelHat", part = "Head" }, { model = "NpcAncelCloak", part = "UpperTorso" }, { model = "NpcAncelBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot"))

local harl = worn({ { model = "NpcHarlHood", part = "Head" }, { model = "NpcHarlMantle", part = "UpperTorso" }, { model = "NpcHarlBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot"))

local brannagh = worn({ { model = "NpcBrannagh", part = "UpperTorso" }, { model = "NpcBrannaghWall", part = "LeftUpperArm" }, { model = "NpcBrannaghBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot"))

local holt = { { model = "NpcHolt", part = "UpperTorso" }, { model = "NpcHoltSkirt", part = "LowerTorso", skirt = true } }

-- pieces a whole place shares
local shoes = both("NpcShoe", "Foot")
local calks = both("NpcTiCalk", "Foot") -- the river crew's nailed soles
local bayCord = { { model = "NpcBayCord", part = "UpperTorso" } } -- a shell on a cord, the bay family's sign
local timberCord = { { model = "NpcTi", part = "UpperTorso" } }
local thrones = { { model = "NpcAs", part = "UpperTorso" } } -- an iron and a copper ring, linked: Astorre's two thrones
local armBand = { { model = "NpcAuPad", part = "LeftUpperArm" } } -- Auramvale's licence to trade
local auWatch = worn({ { model = "NpcAuWatchHat", part = "Head" }, { model = "NpcAuWatch", part = "UpperTorso" }, { model = "NpcAuWatchBelt", part = "LowerTorso", apron = true } }, shoes)
local carrier = worn({ { model = "NpcAuYoke", part = "UpperTorso" }, { model = "NpcAuCarryBelt", part = "LowerTorso", apron = true } }, armBand, shoes)

local gear: { [string]: { Piece } } = {
	-- apron, wooden tankard, a sword belt with nothing in it (he never says why); towel; rolled sleeves
	joe = worn({ { model = "NpcJoe", part = "LowerTorso", apron = true }, { model = "NpcJoeTowel", part = "UpperTorso" } }, both("NpcJoeCuff", "UpperArm"), both("NpcShoe", "Foot")),
	-- shawl, prayer tablets; long skirt with a bundle of forest herbs
	shrinekeeper = { { model = "NpcWenna", part = "UpperTorso" }, { model = "NpcWennaSkirt", part = "LowerTorso", skirt = true } },
	-- sooty apron, tongs; guard on the hammer arm; forge gloves
	smith = worn({ { model = "NpcHaldor", part = "UpperTorso", apron = true }, { model = "NpcHaldorPad", part = "RightUpperArm" } }, both("NpcHaldorGlove", "Hand"), both("NpcShoe", "Foot")),
	ancel = ancel,
	ancel_brewham = ancel,
	-- short rain cape, two bedrolls and two cups, a coin cord with one coin left
	tobin = worn({ { model = "NpcTobin", part = "UpperTorso" }, { model = "NpcTobinBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- kerchief, a cord with a token for every guest, long skirt with apron and ladle
	aldith = { { model = "NpcAldithScarf", part = "Head" }, { model = "NpcAldithCord", part = "UpperTorso" }, { model = "NpcAldithSkirt", part = "LowerTorso", skirt = true } },
	-- basket of paving stones, trowel and coin bag, knee pads
	crew_lead = worn({ { model = "NpcMagsHod", part = "UpperTorso" }, { model = "NpcMagsBelt", part = "LowerTorso" } }, both("NpcMagsKnee", "LowerLeg"), both("NpcShoe", "Foot")),
	-- torn hood and mantle, coins pried out of the road, pry bar and sack
	harl = harl,
	harl_band = harl, -- the same person as a foe
	-- barley shawl, plain skirt over a silk one, two big keys and a cask tap
	rosamund = { { model = "NpcRosamund", part = "UpperTorso" }, { model = "NpcRosamundSkirt", part = "LowerTorso", skirt = true } },
	-- brewer's apron with three hop cones, mash paddle, a folded paper in the pocket
	wat = worn({ { model = "NpcWat", part = "UpperTorso" }, { model = "NpcWatApron", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
	-- soft cap with vine leaves, half cape, chained ledger, counting frame
	corrado = worn({ { model = "NpcCorradoCap", part = "Head" }, { model = "NpcCorradoCape", part = "UpperTorso" }, { model = "NpcCorradoBelt", part = "LowerTorso" } }, both("NpcCorradoCuff", "UpperArm"), both("NpcCorradoSleeve", "LowerArm"), both("NpcShoe", "Foot")),
	-- teal cope with a standing collar, chain with scales, ivory gown, the Guild's great seal
	mistress = { { model = "NpcMarisol", part = "UpperTorso" }, { model = "NpcMarisolGown", part = "LowerTorso", skirt = true } },
	-- kerchief tied on top, rolled sleeves, clean sheets over her shoulders, pinned-up skirt, a loaf
	bettine = worn({ { model = "NpcBettineScarf", part = "Head" }, { model = "NpcBettine", part = "UpperTorso" }, { model = "NpcBettineSkirt", part = "LowerTorso", skirt = true } }, both("NpcBettineSleeve", "UpperArm")),
	-- flat cap, long slate coat, coil of rope, cargo hook
	lucan = worn({ { model = "NpcLucanCap", part = "Head" }, { model = "NpcLucan", part = "UpperTorso" }, { model = "NpcLucanTails", part = "LowerTorso", skirt = true } }, both("NpcShoe", "Foot")),
	-- folded linen coif, scapular and writing board, ink-spattered habit with its own sleeves
	ottilie = worn({ { model = "NpcOttilieCoif", part = "Head" }, { model = "NpcOttilie", part = "UpperTorso" }, { model = "NpcOttilieSkirt", part = "LowerTorso", skirt = true } }, both("NpcOttilieArm", "UpperArm"), both("NpcOttilieSleeve", "LowerArm")),
	-- the Arena's champion: brick-laid shoulder, champion's belt with a gate in a wall, tokens from other arenas
	champion = brannagh,
	brannagh_bout = brannagh, -- the same fighter in the bout
	-- cape of cloth feathers, a perch with three birds, name tags with nothing written on them
	stallkeeper = { { model = "NpcStallkeeper", part = "UpperTorso" }, { model = "NpcStallkeeperSkirt", part = "LowerTorso", skirt = true } },
	-- pinafore and a scarf that is far too long; a paper boat in the pocket
	nell = worn({ { model = "NpcNell", part = "UpperTorso" }, { model = "NpcNellSkirt", part = "LowerTorso", skirt = true } }, both("NpcShoe", "Foot")),
	-- straw hat, reeve's chain with an empty plate, a basket of loaves that are all alike
	reeve = worn({ { model = "NpcReeveHat", part = "Head" }, { model = "NpcReeve", part = "UpperTorso" }, { model = "NpcReeveBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- laced bodice, a tray of welcome glasses on a strap; skirt with vine leaves, serving cloth
	ilaria = { { model = "NpcIlaria", part = "UpperTorso" }, { model = "NpcIlariaSkirt", part = "LowerTorso", skirt = true } },
	-- flame-lined cape, silver eagle wings, the black eagle of his house; a folded duelling glove, a signet ring
	cassio = worn({ { model = "NpcCassio", part = "UpperTorso" }, { model = "NpcCassioBelt", part = "LowerTorso" }, { model = "NpcCassioRing", part = "RightHand" } }, both("NpcShoe", "Foot")),
	-- patched vest, a row of new-wave bottles, the copper worm of a still on the back; funnel and rag
	teo = worn({ { model = "NpcTeo", part = "UpperTorso" }, { model = "NpcTeoBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- half plum, half sage; lace ruff; two flasks held level by one bar
	livia = { { model = "NpcLivia", part = "UpperTorso" }, { model = "NpcLiviaGown", part = "LowerTorso", skirt = true } },
	-- a wine buyer's soft hat, merchant's coat, tasting cup and sample case: dressed as what he says he is
	saule = worn({ { model = "NpcSauleHat", part = "Head" }, { model = "NpcSaule", part = "UpperTorso" }, { model = "NpcSauleBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- wide mantle worked with vines, a vine-wood clasp; long robe, a tasting glass
	sanguinius = { { model = "NpcSanguinius", part = "UpperTorso" }, { model = "NpcSanguiniusRobe", part = "LowerTorso", skirt = true } },
	-- shoulder cape and high collar, a clasp with a hairline crack; long cassock, twelve iron beads, the register
	holt = holt,
	holt_hearthholm = holt,
	-- over the armour of the Wall: a white cape, and a day cord with eleven knots
	venn = { { model = "NpcVennCape", part = "UpperTorso" }, { model = "NpcVennCord", part = "LowerTorso" } },
	-- a stole made for somebody taller, pinned up; firewood; a skirt that has caught fire more than once
	pell = { { model = "NpcPell", part = "UpperTorso" }, { model = "NpcPellSkirt", part = "LowerTorso", skirt = true } },
	-- road cloak, rolled blanket, waterskin and map case, an archer's glove
	corwen = worn({ { model = "NpcCorwen", part = "UpperTorso" }, { model = "NpcCorwenBelt", part = "LowerTorso" }, { model = "NpcCorwenGlove", part = "LeftLowerArm" }, { model = "NpcCorwenHand", part = "LeftHand" }, { model = "NpcCorwenForearm", part = "RightLowerArm" } }, both("NpcCorwenSleeve", "UpperArm"), both("NpcShoe", "Foot")),
	-- tall cap, white cope with the noon sun, prayer book, a candle with nine rings
	cleric = { { model = "NpcAnselmHat", part = "Head" }, { model = "NpcAnselm", part = "UpperTorso" }, { model = "NpcAnselmRobe", part = "LowerTorso", skirt = true } },
	-- the last survey but one: a broad hat, drawing tube, plumb line and measuring chain
	tolliver = worn({ { model = "NpcTolliverHat", part = "Head" }, { model = "NpcTolliver", part = "UpperTorso" }, { model = "NpcTolliverBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	gunnhild = worn({ { model = "NpcGunnhild", part = "UpperTorso" }, { model = "NpcGunnhildApron", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
	orrin = worn({ { model = "NpcOrrinLoupe", part = "Head" }, { model = "NpcOrrin", part = "UpperTorso" }, { model = "NpcOrrinSkirt", part = "LowerTorso", skirt = true } }, both("NpcShoe", "Foot")),
	haggler = worn({ { model = "NpcHaggler", part = "UpperTorso" }, { model = "NpcHagglerPad", part = "RightUpperArm" }, { model = "NpcHagglerKilt", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
	-- the Aesir whose shoulder is fitted: the same winter fur, without the empty bracket (that story is the haggler's)
	as_aesir = worn({ { model = "NpcHaggler", part = "UpperTorso" }, { model = "NpcHagglerKilt", part = "LowerTorso", apron = true, cuts = BENT } }, both("NpcShoe", "Foot")),
	-- cape with the city's jellyfish, three buttons, guest bell and a posy
	hesper = { { model = "NpcHesper", part = "UpperTorso" }, { model = "NpcHesperSkirt", part = "LowerTorso", skirt = true } },
	-- stovepipe hat, the Contract over one shoulder, pens and a stopped watch
	corvin = worn({ { model = "NpcCorvinHat", part = "Head" }, { model = "NpcCorvin", part = "UpperTorso" }, { model = "NpcCorvinBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- handler's coat, padded lead arm, the long lead and an empty collar
	ysolde = worn({ { model = "NpcYsolde", part = "UpperTorso" }, { model = "NpcYsoldeArm", part = "RightUpperArm" }, { model = "NpcYsoldeBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- plain neckerchief, apron with a half-made wooden hand in the pocket, tool roll and a parcel
	nim = worn({ { model = "NpcNim", part = "UpperTorso" }, { model = "NpcNimApron", part = "LowerTorso", apron = true } }, both("NpcShoe", "Foot")),
	-- a coat made of its own mends, two scarves, a wooden horse, letters
	soulful = worn({ { model = "NpcSoulful", part = "UpperTorso" }, { model = "NpcSoulfulBelt", part = "LowerTorso" } }, both("NpcShoe", "Foot")),
	-- porcelain mask, cabinet of drawers on the back, a ring of index cards
	sorter = { { model = "NpcSorterMask", part = "Head" }, { model = "NpcSorter", part = "UpperTorso" }, { model = "NpcSorterSkirt", part = "LowerTorso", skirt = true } },
	-- court cope with the jellyfish, a ruff, the obsidian spire on a chain; a robe of small flames
	luprecal = { { model = "NpcLuprecal", part = "UpperTorso" }, { model = "NpcLuprecalRobe", part = "LowerTorso", skirt = true } },
	lady_gate = isolde, -- she comes out to the keep's gate
	lady = isolde, -- fan collar and keys, gown, long sleeves
	lady_isolde = isolde, -- the same person as a foe

	-- townsfolk (roblox/models/items/npc_villagers.py): as drawn on the sheets the owner saw ---------------------------
	-- net shawl, patched skirt
	bay_elder = worn({ { model = "NpcBay", part = "UpperTorso" }, { model = "NpcBaySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, bayCord, shoes),
	-- headscarf, patched skirt
	bay_mender = worn({ { model = "NpcBayScarf", part = "Head" }, { model = "NpcBaySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, bayCord, shoes),
	-- a rope for a belt, a float and a net needle on it
	bay_fisher = worn({ { model = "NpcBayBelt", part = "LowerTorso" } }, bayCord, shoes),
	bay_woman = worn({ { model = "NpcBayBelt", part = "LowerTorso" } }, bayCord, shoes),
	bay_orc = worn({ { model = "NpcBayBelt", part = "LowerTorso" } }, bayCord, shoes),
	bay_youth = worn(bayCord, shoes),
	bay_child_1 = bayCord,
	bay_child_2 = bayCord,
	-- cap knitted with pines, vest, wedges and a maul
	ti_sawyer_1 = worn({ { model = "NpcTiSaw", part = "UpperTorso" }, { model = "NpcTiSawBelt", part = "LowerTorso" }, { model = "NpcTiSawCap", part = "Head" } }, timberCord, shoes),
	-- head band, vest, whetstone and wedges
	ti_sawyer_2 = worn({ { model = "NpcTiSawTwo", part = "UpperTorso" }, { model = "NpcTiSawBeltTwo", part = "LowerTorso" }, { model = "NpcTiBandCap", part = "Head" } }, timberCord, shoes),
	-- broad hat, bark-stained apron
	ti_barker = worn({ { model = "NpcTiPeel", part = "UpperTorso" }, { model = "NpcTiPeelApron", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcTiPeelHat", part = "Head" } }, timberCord, shoes),
	-- fleece on one shoulder, braces
	ti_roller = worn({ { model = "NpcTiRoll", part = "UpperTorso" }, { model = "NpcTiRollBelt", part = "LowerTorso" } }, timberCord, shoes, calks),
	-- reed hat and cape, sash
	ti_raftsman = worn({ { model = "NpcTiRaft", part = "UpperTorso" }, { model = "NpcTiRaftBelt", part = "LowerTorso" }, { model = "NpcTiRaftHat", part = "Head" } }, timberCord, shoes, calks),
	-- cap with the big spoon, flour sack apron
	ti_cook = worn({ { model = "NpcTiCook", part = "UpperTorso" }, { model = "NpcTiCookApron", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcTiCookCap", part = "Head" } }, timberCord, shoes),
	-- hat and shoulder cape, wrap skirt with a tally stick for every raft
	ti_forewoman = worn({ { model = "NpcTiFore", part = "UpperTorso" }, { model = "NpcTiForeBelt", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcTiForeHat", part = "Head" } }, timberCord, shoes),
	-- hat with slips, checked waistcoat, a token for each fighter
	au_bookmaker = worn({ { model = "NpcAuBookHat", part = "Head" }, { model = "NpcAuBook", part = "UpperTorso" }, { model = "NpcAuBookBelt", part = "LowerTorso" } }, armBand, shoes),
	-- cap, skirt with a floury apron
	au_baker = worn({ { model = "NpcAuBakerCap", part = "Head" }, { model = "NpcAuBakerSkirt", part = "LowerTorso", skirt = true } }, armBand, shoes),
	-- shop collar with a tube of maps, inky apron
	au_mapmaker = worn({ { model = "NpcAuShop", part = "UpperTorso" }, { model = "NpcAuShopBelt", part = "LowerTorso", apron = true, cuts = { "Work" } } }, armBand, shoes),
	-- cap, neckerchief, patches, apron with the string of found coins
	au_sweeper = worn({ { model = "NpcAuSweepCap", part = "Head" }, { model = "NpcAuSweep", part = "UpperTorso" }, { model = "NpcAuSweepBelt", part = "LowerTorso", apron = true, cuts = BENT } }, armBand, shoes),
	-- padded collar for the pole, wine-stained apron
	au_cask_1 = carrier,
	au_cask_2 = carrier,
	-- hood, a case of drawers on the back, sash; the licence inside out
	au_trader = worn({ { model = "NpcAuTraderCap", part = "Head" }, { model = "NpcAuTrader", part = "UpperTorso" }, { model = "NpcAuTraderBelt", part = "LowerTorso" }, { model = "NpcAuTurnedPad", part = "LeftUpperArm" } }, shoes),
	-- helmet, tabard with the half sun, keys of the street
	au_watch_1 = auWatch,
	au_watch_2 = auWatch,
	-- headscarf, shawl with a white stone of the road on a cord, a long patched skirt
	wo_warner = worn({ { model = "NpcFoWomanScarf", part = "Head" }, { model = "NpcFoWoman", part = "UpperTorso" }, { model = "NpcFoWomanSkirt", part = "LowerTorso", skirt = true } }, shoes),
	-- flowers over the ear, her grandmother's shawl with a stitched flower for every year, a skirt green at the knees
	ow_flowers = worn({ { model = "NpcFoFlowerHair", part = "Head" }, { model = "NpcFoFlowerShawl", part = "UpperTorso" }, { model = "NpcFoFlowerSkirt", part = "LowerTorso", skirt = true, cuts = { "Kneel" } } }, shoes),
	-- a whole sheepskin, felt hood, bell and flute
	fi_shepherd = worn({ { model = "NpcShepherdScarf", part = "Head" }, { model = "NpcShepherd", part = "UpperTorso" }, { model = "NpcShepherdBelt", part = "LowerTorso" } }, shoes),
	-- straw hat with the first ears, skirt tucked up out of the stubble; the linen under it came out tan and read as bare legs at sunrise, hence the cool tint
	fi_binder = worn({ { model = "NpcFoBindHat", part = "Head" }, { model = "NpcFoBind", part = "UpperTorso" }, { model = "NpcFoBindSkirt", part = "LowerTorso", skirt = true, cuts = { "Work" }, tint = Color3.new(0.72, 0.9, 1) } }, shoes),
	-- hat, a folded sack where the sheaves press, a gourd
	fi_loader = worn({ { model = "NpcFoLoadHat", part = "Head" }, { model = "NpcFoLoad", part = "UpperTorso" }, { model = "NpcFoLoadBelt", part = "LowerTorso" } }, shoes),
	-- the burners' sign: a lump of charcoal on a cord; hide on the shoulders, a string with a knot for each layer
	ww_stacker = worn({ { model = "NpcFoStackCap", part = "Head" }, { model = "NpcFoCoal", part = "UpperTorso" }, { model = "NpcFoStack", part = "UpperTorso" }, { model = "NpcFoStackBelt", part = "LowerTorso" } }, shoes),
	-- wet sacking against the heat, skirt with a burnt apron
	ww_watcher = worn({ { model = "NpcFoWatchScarf", part = "Head" }, { model = "NpcFoWatch", part = "UpperTorso" }, { model = "NpcFoCoalUp", part = "UpperTorso" }, { model = "NpcFoWatchSkirt", part = "LowerTorso", skirt = true, cuts = { "Work" } } }, shoes),
	-- cap and sleeves black with soot, empty sacks over the belt behind
	ww_raker = worn({ { model = "NpcFoRakeCap", part = "Head" }, { model = "NpcFoCoal", part = "UpperTorso" }, { model = "NpcFoRake", part = "UpperTorso" }, { model = "NpcFoRakeBelt", part = "LowerTorso" } }, both("NpcFoRakeCuff", "LowerArm"), shoes),
	-- a hat wound like a hive, honey, a goose wing
	ww_beekeeper = worn({ { model = "NpcFoKeepHat", part = "Head" }, { model = "NpcFoKeep", part = "UpperTorso" }, { model = "NpcFoKeepBelt", part = "LowerTorso" } }, shoes),
	-- cap in the copper roofs' green, slate cape, skirt with her weights
	as_weigher = worn({ { model = "NpcAsWeigh", part = "UpperTorso" }, { model = "NpcAsWeighSkirt", part = "LowerTorso", skirt = true, cuts = BENT }, { model = "NpcAsWeighCap", part = "Head" } }, thrones, shoes),
	-- cap, measuring ribbon, apron with metal samples
	as_fitter = worn({ { model = "NpcAsFit", part = "UpperTorso" }, { model = "NpcAsFitApron", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcAsFitCap", part = "Head" } }, thrones, shoes),
	-- cap wound like the cable spools, waistcoat, ticket box
	as_liftman = worn({ { model = "NpcAsLift", part = "UpperTorso" }, { model = "NpcAsLiftBelt", part = "LowerTorso" }, { model = "NpcAsLiftHat", part = "Head" } }, thrones, shoes),
	-- bib apron with a brush and a sponge
	as_washer = worn({ { model = "NpcAsWash", part = "UpperTorso" }, { model = "NpcAsWashApron", part = "LowerTorso", apron = true, cuts = BENT } }, thrones, shoes),
	-- fleece cap, scapular with the sun, rope belt
	as_bellringer = worn({ { model = "NpcAsBell", part = "UpperTorso" }, { model = "NpcAsBellBelt", part = "LowerTorso", apron = true, cuts = { "Work" } }, { model = "NpcAsBellCap", part = "Head" } }, thrones, shoes),
	-- hat with ribbons, a sash of swatches, layered skirts
	as_clothseller = worn({ { model = "NpcAsCloth", part = "UpperTorso" }, { model = "NpcAsClothBelt", part = "LowerTorso", apron = true, cuts = BENT }, { model = "NpcAsClothHat", part = "Head" } }, thrones, shoes),
	-- stepped slate hat, iron and copper tabard, the square's gate keys, an hourglass
	as_warden = worn({ { model = "NpcAsWard", part = "UpperTorso" }, { model = "NpcAsWardBelt", part = "LowerTorso", apron = true, cuts = { "Work" } }, { model = "NpcAsWardHat", part = "Head" } }, shoes),
	-- kerchief, skirt
	as_market = { { model = "NpcMarketScarf", part = "Head" }, { model = "NpcMarketSkirt", part = "LowerTorso", skirt = true } },
	-- terrace vest and belt
	as_terrace = worn({ { model = "NpcTerrace", part = "UpperTorso" }, { model = "NpcTerraceBelt", part = "LowerTorso" } }, shoes),
	-- a skirt with a floury apron
	as_baker = worn({ { model = "NpcAuBakerSkirt", part = "LowerTorso", skirt = true } }, thrones, shoes),
	as_porter = worn({ { model = "NpcTerraceBelt", part = "LowerTorso" } }, thrones, shoes),
	as_apprentice = worn(thrones, shoes),
	as_neighbour = worn(thrones, shoes),
	-- scarf and satchel
	as_student = worn({ { model = "NpcStudent", part = "UpperTorso" }, { model = "NpcStudentBelt", part = "LowerTorso" } }, shoes),
	-- Hearthholm -------------------------------------------------------------------------------------------------------
	-- bonnet, a cloth at the hip for the udder
	hh_villager_1 = { { model = "NpcDairyScarf", part = "Head" }, { model = "NpcDairySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	-- a warm scarf, apron over the skirt
	hh_villager_2 = { { model = "NpcNeighbour", part = "UpperTorso" }, { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
	-- a skirt with the little scales on it
	hh_stall = { { model = "NpcMarketSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	-- straw hat, a bag of seed at the belt
	hh_farmhand = worn({ { model = "NpcFarmhandHat", part = "Head" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	-- a checked neckcloth each, his mustard, hers madder; hide sewn over his worn elbows
	hh_talker_1 = worn({ { model = "NpcVillage", part = "UpperTorso" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, both("NpcVillageCuff", "LowerArm"), shoes),
	hh_talker_2 = { { model = "NpcVillageTwo", part = "UpperTorso" }, { model = "NpcBuyerSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	hh_oldman = worn({ { model = "NpcFarmhandHat", part = "Head" } }, shoes),
	-- somebody's red scarf over the hair
	hh_child_1 = worn({ { model = "NpcSefaScarf", part = "Head" } }, shoes),
	hh_child_2 = worn({ { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } }, shoes),
	-- a sash to spare the back
	hh_carrier = worn({ { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	-- a mason's leather apron with the pegs, cap
	hh_waller = worn({ { model = "NpcMasonCap", part = "Head" }, { model = "NpcMason", part = "UpperTorso" } }, shoes),
	-- knitted cap, oiled apron with cork floats
	hh_fisher = worn({ { model = "NpcFisherCap", part = "Head" }, { model = "NpcFisherBelt", part = "LowerTorso", apron = true, cuts = { "Sit" } } }, shoes),
	-- Brewham ----------------------------------------------------------------------------------------------------------
	br_hopper_1 = { { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
	br_hopper_2 = worn({ { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	-- hazel hoops on a strap, small ones at the belt, leather apron
	br_cooper = worn({ { model = "NpcCooper", part = "UpperTorso" }, { model = "NpcCooperApron", part = "LowerTorso", apron = true, cuts = BENT } }, shoes),
	-- straw hat with a hop vine round it, apron over the skirt
	br_market = { { model = "NpcHopHat", part = "Head" }, { model = "NpcHopSkirt", part = "LowerTorso", skirt = true } },
	-- a good skirt with the house keys
	br_buyer = { { model = "NpcBuyerSkirt", part = "LowerTorso", skirt = true } },
	-- sacking cap white with malt dust, half a malt sack for an apron
	br_maltster = worn({ { model = "NpcMaltCap", part = "Head" }, { model = "NpcMaltApron", part = "LowerTorso", apron = true, cuts = BENT } }, shoes),
	-- waistcoat, a tally stick in the hatband: that is how the tavern keeps count
	br_drinker = worn({ { model = "NpcDrinkerHat", part = "Head" }, { model = "NpcDrinker", part = "UpperTorso" } }, shoes),
	br_child_1 = worn(shoes),
	-- a summer skirt
	br_child_2 = worn({ { model = "NpcSummerSkirt", part = "LowerTorso", skirt = true } }, shoes),
	-- wound scarf, a brush and a sponge at the apron: a kettle is scoured before it is filled
	br_brewer = worn({ { model = "NpcCoinlayerScarf", part = "Head" }, { model = "NpcAsWashApron", part = "LowerTorso", apron = true, cuts = BENT } }, shoes),
	br_roller = worn({ { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	br_cask_1 = worn({ { model = "NpcVillage", part = "UpperTorso" } }, both("NpcVillageCuff", "LowerArm"), shoes),
	br_cask_2 = worn({ { model = "NpcTerraceBelt", part = "LowerTorso" } }, shoes),
	-- hat with a feather and the belt with the bell
	br_carter = worn({ { model = "NpcCarterHat", part = "Head" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, shoes),
	-- kerchief, skirt with a floury apron
	br_seller_1 = worn({ { model = "NpcMarketScarf", part = "Head" }, { model = "NpcAuBakerSkirt", part = "LowerTorso", skirt = true } }, shoes),
	br_seller_2 = worn({ { model = "NpcMasonCap", part = "Head" }, { model = "NpcVillageTwo", part = "UpperTorso" } }, shoes),
	br_shopper = { { model = "NpcVillageTwo", part = "UpperTorso" }, { model = "NpcDairySkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	br_sweeper = worn({ { model = "NpcFarmhandHat", part = "Head" } }, shoes),
	-- a knitted cap
	br_elder_1 = worn({ { model = "NpcFisherCap", part = "Head" } }, shoes),
	-- a warm scarf, apron over the skirt
	br_elder_2 = { { model = "NpcNeighbour", part = "UpperTorso" }, { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
	br_talker_1 = { { model = "NpcMarketSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	br_talker_2 = worn({ { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	-- Axholm, the foresters' town: a felling wedge on a cord for whoever works the timber, pines woven into every hem
	ax_splitter = worn({ { model = "NpcAx", part = "UpperTorso" }, { model = "NpcTiSawBelt", part = "LowerTorso" } }, shoes),
	ax_oarmaker = worn({ { model = "NpcAx", part = "UpperTorso" }, { model = "NpcTiPeelApron", part = "LowerTorso", apron = true, cuts = BENT } }, shoes),
	ax_tar = worn({ { model = "NpcFoStackCap", part = "Head" }, { model = "NpcAx", part = "UpperTorso" }, { model = "NpcAxTarApron", part = "LowerTorso", apron = true, cuts = { "Work" } } }, both("NpcFoRakeCuff", "LowerArm"), shoes),
	ax_buyer = worn({ { model = "NpcMenderCap", part = "Head" }, { model = "NpcMenderBelt", part = "LowerTorso" } }, shoes),
	ax_hauler = worn({ { model = "NpcAx", part = "UpperTorso" }, { model = "NpcTiRoll", part = "UpperTorso" }, { model = "NpcTiRollBelt", part = "LowerTorso" } }, shoes),
	ax_cook = { { model = "NpcAxStrapTwo", part = "UpperTorso" }, { model = "NpcAxSkirtTwo", part = "LowerTorso", skirt = true, cuts = { "Work" } } },
	ax_guard = worn({ { model = "NpcAxCap", part = "Head" }, { model = "NpcAxFur", part = "UpperTorso" }, { model = "NpcTerraceBelt", part = "LowerTorso" } }, shoes),
	-- the red sash of the toll: three lead seals, for Houlgate, Dalbry and Axholm
	ax_clerk = worn({ { model = "NpcAuBookHat", part = "Head" }, { model = "NpcAxToll", part = "UpperTorso" }, { model = "NpcStudentBelt", part = "LowerTorso" } }, shoes),
	ax_furs = { { model = "NpcAxCap", part = "Head" }, { model = "NpcAxFur", part = "UpperTorso" }, { model = "NpcNeighbourSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
	ax_sail = { { model = "NpcAxStrap", part = "UpperTorso" }, { model = "NpcAxSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	ax_knitter = { { model = "NpcAxKnitSkirt", part = "LowerTorso", skirt = true, cuts = { "Sit" } } },
	-- still the river crew's red neckcloth
	ax_raftsman = worn({ { model = "NpcTiSawCap", part = "Head" }, { model = "NpcTi", part = "UpperTorso" }, { model = "NpcAxHem", part = "LowerTorso", apron = true, cuts = { "Sit" } } }, shoes),
	ax_planter = worn({ { model = "NpcAx", part = "UpperTorso" }, { model = "NpcAxSeedBelt", part = "LowerTorso" } }, shoes),
	ax_gardener_1 = { { model = "NpcAxFeltCap", part = "Head" }, { model = "NpcAxShawl", part = "UpperTorso" }, { model = "NpcAxGardenSkirt", part = "LowerTorso", skirt = true, cuts = { "Work" } } },
	ax_gardener_2 = worn({ { model = "NpcAxFlapCap", part = "Head" }, { model = "NpcAxHemTwo", part = "LowerTorso", apron = true, cuts = { "Work" } } }, shoes),
	ax_water = worn({ { model = "NpcVillage", part = "UpperTorso" }, { model = "NpcAxHem", part = "LowerTorso", apron = true, cuts = { "Sit" } } }, both("NpcVillageCuff", "LowerArm"), shoes),
	ax_stacker = worn({ { model = "NpcFoStack", part = "UpperTorso" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	ax_tinker = worn({ { model = "NpcCarter", part = "UpperTorso" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	ax_chalk = worn({ { model = "NpcSefaScarf", part = "Head" } }, shoes),
	ax_child_1 = worn({ { model = "NpcAxKidCap", part = "Head" } }, shoes),
	ax_child_2 = worn({ { model = "NpcSummerSkirt", part = "LowerTorso", skirt = true } }, shoes),
	-- the sea has dried on the cloak and the boots; nobody here says a word about it
	ax_stranger = worn({ { model = "NpcAxSeaCloak", part = "UpperTorso" } }, both("NpcAxSeaBoot", "LowerLeg"), shoes),
	ax_priest = worn({ { model = "NpcPriest", part = "UpperTorso" }, { model = "NpcPriestRobe", part = "LowerTorso", skirt = true, cuts = { "Sit" } } }, shoes),
	-- the golden road: waystations, crew, travellers -----------------------------------------------------------------------
	-- red collar, the guest book with a ribbon for every priest not back yet
	hild = worn({ { model = "NpcHild", part = "UpperTorso" }, { model = "NpcHildRobe", part = "LowerTorso", skirt = true } }, shoes),
	-- cap with an ear of barley, green waistcoat, apron
	perrin = worn({ { model = "NpcPerrinCap", part = "Head" }, { model = "NpcPerrin", part = "UpperTorso" }, { model = "NpcPerrinApron", part = "LowerTorso", apron = true, cuts = { "Work" } } }, shoes),
	-- slate mantle, wick and oil for the lamp, day cords the paladins left
	berit = worn({ { model = "NpcBerit", part = "UpperTorso" }, { model = "NpcBeritRobe", part = "LowerTorso", skirt = true } }, shoes),
	-- line, pegs and level; one sea-green coin from Siren's End
	dorrin = worn({ { model = "NpcDorrin", part = "UpperTorso" }, { model = "NpcDorrinBelt", part = "LowerTorso" } }, shoes),
	-- red scarf, a horn for the wagons, a coin worn blank
	sefa = worn({ { model = "NpcSefaScarf", part = "Head" }, { model = "NpcSefa", part = "UpperTorso" }, { model = "NpcSefaBelt", part = "LowerTorso" } }, shoes),
	-- leather apron with the pegs, knee pads, his mark on a chip of his first stone
	rw_mason = worn({ { model = "NpcMasonCap", part = "Head" }, { model = "NpcMason", part = "UpperTorso" } }, both("NpcMagsKnee", "LowerLeg"), shoes),
	-- a robe taken up to fit, the map, a very small purse
	rw_novice = worn({ { model = "NpcNovice", part = "UpperTorso" }, { model = "NpcNoviceRobe", part = "LowerTorso", apron = true } }, shoes),
	-- a daisy chain round the hat, towel, sash
	rw_paver = worn({ { model = "NpcPaverHat", part = "Head" }, { model = "NpcPaver", part = "UpperTorso" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	-- wound scarf, a tray of copper, silver and a little gold, knee pads
	rw_coinlayer = worn({ { model = "NpcCoinlayerScarf", part = "Head" }, { model = "NpcCoinlayer", part = "UpperTorso" }, { model = "NpcCoinlayerTray", part = "LowerTorso" } }, both("NpcMagsKnee", "LowerLeg"), shoes),
	-- a stole with the road and the sun worked in, bedroll, robe
	ws_priest = worn({ { model = "NpcPriest", part = "UpperTorso" }, { model = "NpcPriestRobe", part = "LowerTorso", skirt = true } }, shoes),
	tr_priest = worn({ { model = "NpcPriest", part = "UpperTorso" }, { model = "NpcPriestRobe", part = "LowerTorso", skirt = true, cuts = { "Kneel" } } }, shoes),
	-- hood, two bowls, a board with room for one more coin
	gp_pilgrim = worn({ { model = "NpcPilgrimHood", part = "Head" }, { model = "NpcPilgrim", part = "UpperTorso" }, { model = "NpcPilgrimSkirt", part = "LowerTorso", skirt = true, cuts = { "Kneel" } } }, shoes),
	tr_pilgrim = worn({ { model = "NpcPilgrimHood", part = "Head" }, { model = "NpcPilgrim", part = "UpperTorso" }, { model = "NpcPilgrimSkirt", part = "LowerTorso", skirt = true, cuts = { "Kneel" } } }, shoes),
	-- hat with a teal feather, sheepskin, a bell off the lead horse
	ws_carter = worn({ { model = "NpcCarterHat", part = "Head" }, { model = "NpcCarter", part = "UpperTorso" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, shoes),
	gp_carter = worn({ { model = "NpcCarter", part = "UpperTorso" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, shoes),
	tr_carter = worn({ { model = "NpcCarter", part = "UpperTorso" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	tr_trader = worn({ { model = "NpcTerraceBelt", part = "LowerTorso" } }, shoes),
	tr_singer = worn({ { model = "NpcSefaBelt", part = "LowerTorso" } }, shoes),
	tr_elf = worn({ { model = "NpcStudent", part = "UpperTorso" }, { model = "NpcStudentBelt", part = "LowerTorso" } }, shoes),
	wine_drover = worn({ { model = "NpcCarterHat", part = "Head" }, { model = "NpcCarterBelt", part = "LowerTorso" } }, shoes),
	goods_drover = worn({ { model = "NpcFisherCap", part = "Head" }, { model = "NpcPaverBelt", part = "LowerTorso" } }, shoes),
	hay_drover = worn({ { model = "NpcFarmhandHat", part = "Head" }, { model = "NpcFarmhandBelt", part = "LowerTorso" } }, shoes),
	-- a town skirt with the house keys
	as_buyer = { { model = "NpcBuyerSkirt", part = "LowerTorso", skirt = true, cuts = BENT } },
}

-- What a townsperson has drawn on the body (a Shirt and a Pants sheet, the names of BodyCloth and OutfitSheets) instead of
-- the outfit's own; dye = the colour it is multiplied with. A sheet that is not uploaded leaves the outfit's drawing.
export type Drawn = { shirt: string?, shirtDye: Color3?, legs: string?, legsDye: Color3? }

local drawn: { [string]: Drawn } = {
	bay_elder = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("a89a84"), legs = "LowwardLegs" },
	bay_mender = { shirt = "SmockShirt", legs = "SmockLegs" },
	bay_fisher = { shirt = "LowwardShirt", legs = "LowwardLegs" },
	bay_woman = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b8664a"), legs = "ClothTrousers", legsDye = Color3.fromHex("8a7c64") },
	bay_orc = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c9b993"), legs = "SmockLegs", legsDye = Color3.fromHex("d8ccb4") },
	bay_youth = { shirt = "HandmeShirt", legs = "HandmeLegs" },
	bay_child_1 = { shirt = "LowwardShirt", legs = "HandmeLegs", legsDye = Color3.fromHex("c8bca8") },
	bay_child_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b8664a"), legs = "HandmeLegs" },
	ti_sawyer_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a9a78"), legs = "LeatherBreeches", legsDye = Color3.fromHex("6e5238") },
	ti_sawyer_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("c8b48c"), legs = "ClothTrousers", legsDye = Color3.fromHex("4e5a48") },
	ti_barker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("7f95a0"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5a4634") },
	ti_roller = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d8c8a0"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5e4a38") },
	ti_raftsman = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("a9c8d8"), legs = "StiltLegs" },
	ti_cook = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("a8607a"), legs = "ClothTrousers", legsDye = Color3.fromHex("5a5246") },
	ti_forewoman = { shirt = "WalkerShirt", legs = "WalkerLegs" },
	au_bookmaker = { shirt = "SundayShirt", legs = "SundayLegs" },
	au_baker = { shirt = "BakerShirt", legs = "BakerLegs" },
	au_mapmaker = { shirt = "ScribeShirt", legs = "ScribeLegs" },
	au_sweeper = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d8cba8"), legs = "CoinroadLegs" },
	au_cask_1 = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	au_cask_2 = { shirt = "CopperroofShirt", legs = "CopperroofLegs" },
	au_trader = { shirt = "UnderroofShirt", legs = "UnderroofLegs" },
	au_watch_1 = { shirt = "QuiltedShirt", shirtDye = Color3.fromHex("c8b48c"), legs = "PaddedHose", legsDye = Color3.fromHex("5a4e42") },
	au_watch_2 = { shirt = "QuiltedShirt", shirtDye = Color3.fromHex("c8b48c"), legs = "PaddedHose", legsDye = Color3.fromHex("5a4e42") },
	as_weigher = { shirt = "CopperroofShirt", legs = "CopperroofLegs" },
	as_fitter = { shirt = "TerraceShirt", legs = "TerraceLegs" },
	as_liftman = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e2d6b8"), legs = "ClothTrousers", legsDye = Color3.fromHex("4a5662") },
	as_washer = { shirt = "BakerShirt", legs = "MuleteerLegs" },
	as_bellringer = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a6248"), legs = "ViaticBreeches" },
	as_clothseller = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("ead9bc"), legs = "ClothTrousers", legsDye = Color3.fromHex("4a3e58") },
	as_warden = { shirt = "QuiltedShirt", shirtDye = Color3.fromHex("a8b0b8"), legs = "LeatherBreeches", legsDye = Color3.fromHex("4e4640") },
	as_baker = { shirt = "LinenShirt", shirtDye = Color3.fromHex("e6d3ae"), legs = "ClothTrousers", legsDye = Color3.fromHex("7a6248") },
	as_porter = { shirt = "LinenShirt", shirtDye = Color3.fromHex("a97b52"), legs = "BelethLegwraps" },
	as_apprentice = { shirt = "LinenShirt", shirtDye = Color3.fromHex("9fb0b8"), legs = "ClothTrousers", legsDye = Color3.fromHex("5c6874") },
	as_neighbour = { shirt = "WoolTunic", shirtDye = Color3.fromHex("8f7f9a"), legs = "ClothTrousers", legsDye = Color3.fromHex("a08c6a") },
	as_market = { shirt = "BlouseShirt", legs = "BlouseLegs" },
	as_terrace = { shirt = "TerraceShirt", legs = "TerraceLegs" },
	as_student = { shirt = "StudentShirt", legs = "StudentLegs" },
	wo_warner = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7a7468"), legs = "HedgelaneLegs" },
	ow_flowers = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("efe6d2"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	fi_shepherd = { shirt = "WoolTunic", shirtDye = Color3.fromHex("8f9a7a"), legs = "ShepherdLegs" },
	fi_binder = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("f2ead6"), legs = "ClothTrousers", legsDye = Color3.fromHex("5a5246") },
	fi_loader = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e6d8b4"), legs = "LeatherBreeches", legsDye = Color3.fromHex("8a6a48") },
	ww_stacker = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a7a62"), legs = "LeatherBreeches", legsDye = Color3.fromHex("4e4034") },
	ww_watcher = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a6e60"), legs = "ClothTrousers", legsDye = Color3.fromHex("4a403a") },
	ww_raker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("b8aa8a"), legs = "LeatherBreeches", legsDye = Color3.fromHex("4e4034") },
	ww_beekeeper = { shirt = "BeekeeperShirt", legs = "BeekeeperLegs" },
	hh_villager_1 = { shirt = "DairyShirt", legs = "DairyLegs" },
	hh_villager_2 = { shirt = "HedgelaneShirt", legs = "HedgelaneLegs" },
	hh_stall = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7a4a52") },
	hh_farmhand = { shirt = "DungareesShirt", legs = "DungareesLegs" },
	hh_talker_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8c5a48"), legs = "ClothTrousers", legsDye = Color3.fromHex("5a5246") },
	hh_talker_2 = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c9d2b8") },
	hh_oldman = { shirt = "WalkerShirt", legs = "WalkerLegs" },
	hh_child_1 = { shirt = "JumperShirt", shirtDye = Color3.fromHex("d8b46a"), legs = "ClothTrousers", legsDye = Color3.fromHex("5a6470") },
	hh_child_2 = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("a8c0b4"), legs = "PlaindayLegs" },
	hh_carrier = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b89a5c") },
	hh_waller = { shirt = "MasonShirt", legs = "MasonLegs" },
	hh_fisher = { shirt = "JumperShirt", legs = "JumperLegs" },
	br_hopper_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b8864a"), legs = "HedgelaneLegs" },
	br_hopper_2 = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("a8b07c") },
	br_cooper = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c9b48a"), legs = "LeatherBreeches", legsDye = Color3.fromHex("6a5440") },
	br_market = { shirt = "RiverbankShirt", legs = "RiverbankLegs" },
	br_buyer = { shirt = "ShawlShirt", legs = "ShawlLegs" },
	br_maltster = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("9fb0a6") },
	br_drinker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e6dcc4") },
	br_child_1 = { shirt = "HandmeShirt", legs = "HandmeLegs" },
	br_child_2 = { shirt = "SummerShirt", legs = "PlainLinen", legsDye = Color3.fromHex("66704e") },
	br_brewer = { shirt = "BakerShirt", legs = "PlainCord", legsDye = Color3.fromHex("6e5a44") },
	br_roller = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("b98a5a"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5e4a38") },
	br_cask_1 = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	br_cask_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7f9070"), legs = "PlainCanvas", legsDye = Color3.fromHex("5c6874") },
	br_carter = { shirt = "DungareesShirt", legs = "DungareesLegs" },
	br_seller_1 = { shirt = "BlouseShirt", legs = "BlouseLegs" },
	br_seller_2 = { shirt = "HedgelaneShirt", legs = "HedgelaneLegs" },
	br_shopper = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d2b8a8"), legs = "PlaindayLegs" },
	br_sweeper = { shirt = "JumperShirt", legs = "JumperLegs" },
	br_elder_1 = { shirt = "WalkerShirt", legs = "WalkerLegs" },
	br_elder_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7a6a80"), legs = "PlaindayLegs" },
	br_talker_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("a85c4a"), legs = "PlaindayLegs" },
	br_talker_2 = { shirt = "SundayShirt", legs = "SundayLegs" },
	ax_splitter = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("9aa58c"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5e4a38") },
	ax_oarmaker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e6d8b4"), legs = "PlainWool", legsDye = Color3.fromHex("5c6874") },
	ax_tar = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a7f70"), legs = "LeatherBreeches", legsDye = Color3.fromHex("40362e") },
	ax_buyer = { shirt = "JumperShirt", legs = "JumperLegs" },
	ax_hauler = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7f8f98"), legs = "PlainCord", legsDye = Color3.fromHex("7a5a40") },
	ax_cook = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("efe6d2"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	ax_guard = { shirt = "QuiltedShirt", shirtDye = Color3.fromHex("9c9484"), legs = "PaddedHose", legsDye = Color3.fromHex("4e4a42") },
	ax_clerk = { shirt = "SundayShirt", legs = "SundayLegs" },
	ax_furs = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8c5a48"), legs = "PaddedHose", legsDye = Color3.fromHex("4a403a") },
	ax_sail = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("e8dcc0"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	ax_knitter = { shirt = "ShawlShirt", shirtDye = Color3.fromHex("c68a78"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	ax_raftsman = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b7b09c"), legs = "PlainCord", legsDye = Color3.fromHex("7a5a40") },
	ax_planter = { shirt = "HedgelaneShirt", legs = "HedgelaneLegs" },
	ax_gardener_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("a88a5c"), legs = "PaddedHose", legsDye = Color3.fromHex("5a5246") },
	ax_gardener_2 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8a6c50"), legs = "PlainCord", legsDye = Color3.fromHex("6a5a48") },
	ax_water = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("b7b09c"), legs = "LeatherBreeches", legsDye = Color3.fromHex("5a4a3c") },
	ax_stacker = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("a85c44"), legs = "PlainCanvas", legsDye = Color3.fromHex("6a6450") },
	ax_tinker = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c08a5c"), legs = "MuleteerLegs" },
	ax_chalk = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d8b070"), legs = "HandmeLegs" },
	ax_child_1 = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("c0a060"), legs = "HandmeLegs" },
	ax_child_2 = { shirt = "JumperShirt", legs = "PaddedHose", legsDye = Color3.fromHex("6a5e4c") },
	ax_stranger = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8e8674"), legs = "PlainWool", legsDye = Color3.fromHex("6a6e70") },
	ax_priest = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	hild = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	perrin = { shirt = "LinenShirt", shirtDye = Color3.fromHex("e2d8c2"), legs = "LeatherBreeches", legsDye = Color3.fromHex("6e5a44") },
	berit = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	dorrin = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	sefa = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	rw_mason = { shirt = "MasonShirt", legs = "MasonLegs" },
	rw_novice = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	rw_paver = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	rw_coinlayer = { shirt = "RoadcrewShirt", legs = "RoadcrewLegs" },
	ws_priest = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	tr_priest = { shirt = "RoadpriestShirt", legs = "ViaticBreeches" },
	gp_pilgrim = { shirt = "WalkerShirt", legs = "WalkerLegs" },
	tr_pilgrim = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("8f8a9c"), legs = "WalkerLegs" },
	ws_carter = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	gp_carter = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("c4b08a") },
	tr_carter = { shirt = "TownWoolShirt", shirtDye = Color3.fromHex("7d8f7a") },
	tr_trader = { shirt = "SundayShirt", legs = "CoinroadLegs" },
	tr_singer = { shirt = "UnderroofShirt", legs = "UnderroofLegs" },
	tr_elf = { shirt = "StudentShirt", legs = "StudentLegs" },
	wine_drover = { shirt = "MuleteerShirt", legs = "MuleteerLegs" },
	goods_drover = { shirt = "CopperroofShirt", legs = "CopperroofLegs" },
	hay_drover = { shirt = "TownLinenShirt", shirtDye = Color3.fromHex("d9c78e") },
	as_buyer = { shirt = "BlouseShirt", legs = "BlouseLegs" },
}

-- Until a drawn shirt is uploaded, the nearest one the game already has stands in for it, in the dye of its wearer or in its own.
local spare: { [string]: { sheet: string, dye: Color3? } } = {
	TownWoolShirt = { sheet = "WoolTunic" },
	TownLinenShirt = { sheet = "LinenShirt" },
	DairyShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("a9c4dc") },
	HedgelaneShirt = { sheet = "TownWoolShirt", dye = Color3.fromHex("3f8a55") },
	DungareesShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("e2ddb8") },
	JumperShirt = { sheet = "TownWoolShirt", dye = Color3.fromHex("4a6a8c") },
	MasonShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("d9d4c6") },
	RiverbankShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("c98f4a") },
	ShawlShirt = { sheet = "TownWoolShirt", dye = Color3.fromHex("b9879c") },
	SummerShirt = { sheet = "TownLinenShirt", dye = Color3.fromHex("e8cf7e") },
	RoadcrewShirt = { sheet = "TownWoolShirt", dye = Color3.fromHex("cf9a4a") },
	BeekeeperShirt = { sheet = "LinenShirt", dye = Color3.fromHex("e8dfc4") },
}

-- How one named person looks beyond the outfit: a face (RaceBodies face style, over the one the server would roll),
-- shirt = the dye of the drawn shirt, so nobody stands in the player's own starter linen; parts = people parts (0 = without),
-- marks = false: without their people's markings. Who has pieces of their own (gear) always gets the standard torso.
-- skin, brow, hairDye, beardDye = indices of RaceLookData skins and brows, and HairData.Dyes; hair = a HairData style, false = bald.
-- goggles = degrees the forge goggles are pushed up, onto the brow.
-- size = { height, width, depth, head } against their people's (Nell is a child).
-- tone = a skin no people has (the dead of Kairos), painted over the body; skin is then only the nearest one.
export type Person = {
	face: string, shirt: Color3?, parts: { number }?, marks: boolean?, skin: number?, brow: number?, tone: Color3?,
	hair: any, hairDye: number?, beard: string?, beardDye: number?, goggles: number?, size: { number }?,
}
local people: { [string]: Person } = {
	joe = { face = "Weary", skin = 3, brow = 5, hair = "SidePart", hairDye = 10, beard = "Walrus", beardDye = 10 },
	shrinekeeper = { face = "Gentle", skin = 2, brow = 5, hair = "LowBun", hairDye = 11 },
	lady = { face = "Proud", skin = 1, brow = 2, hair = "CrownBraid", hairDye = 2 },
	lady_gate = { face = "Proud", skin = 1, brow = 2, hair = "CrownBraid", hairDye = 2 },
	lady_isolde = { face = "Proud", skin = 1, brow = 2, hair = "CrownBraid", hairDye = 2 },
	smith = { face = "Stern", skin = 2, brow = 1, hair = "Balding", hairDye = 5, beard = "Smith", beardDye = 5, goggles = 34 },
	ancel = { face = "Gentle", skin = 4, brow = 5, hair = "Tonsure", hairDye = 10, beard = "Full", beardDye = 10 },
	ancel_brewham = { face = "Gentle", skin = 4, brow = 5, hair = "Tonsure", hairDye = 10, beard = "Full", beardDye = 10 },
	tobin = { face = "Weary", skin = 2, brow = 3, hair = "SidePart", hairDye = 5, beard = "Stubble", beardDye = 5 },
	aldith = { face = "Bright", skin = 5, brow = 2, hair = "SlickBack", hairDye = 2 },
	crew_lead = { face = "Keen", marks = false, skin = 1, brow = 4, hair = "TwinBraids", hairDye = 8 },
	harl = { face = "Grim", skin = 2, brow = 1, hair = "Caesar", hairDye = 3, beard = "Boxed", beardDye = 3 },
	harl_band = { face = "Grim", skin = 2, brow = 1, hair = "Caesar", hairDye = 3, beard = "Boxed", beardDye = 3 },
	rosamund = { face = "Keen", skin = 2, brow = 3, hair = "MessyBun", hairDye = 5 },
	wat = { face = "Gentle", skin = 3, brow = 1, hair = "Balding", hairDye = 3, beard = "Chops", beardDye = 3 },
	corrado = { face = "Sly", skin = 3, brow = 2, hair = "SlickBack", hairDye = 2, beard = "Court", beardDye = 2 },
	mistress = { face = "Keen", skin = 1, brow = 1, hair = "CrownBraid", hairDye = 2 },
	bettine = { face = "Gentle", skin = 2, brow = 5, hair = "SlickBack", hairDye = 11 },
	lucan = { face = "Sly", skin = 3, brow = 2, hair = "SidePart", hairDye = 13, beard = "Stubble", beardDye = 13 },
	ottilie = { face = "Steady", skin = 1, brow = 3, hair = "Crew", hairDye = 4 },
	ilaria = { face = "Bright", skin = 2, brow = 3, hair = "HalfUp", hairDye = 4 },
	cassio = { face = "Proud", skin = 1, brow = 1, hair = "SlickLong", hairDye = 2, beard = "Pencil", beardDye = 2 },
	teo = { face = "Sly", skin = 1, brow = 4, hair = "Tousled", hairDye = 5, beard = "Stubble", beardDye = 5 },
	livia = { face = "Hooded", skin = 1, brow = 2, hair = "Chignon", hairDye = 13 },
	saule = { face = "Weary", skin = 2, brow = 1, hair = "SidePart", hairDye = 10 },
	sanguinius = { face = "Steady", skin = 1, brow = 3, hair = "LongStraight", hairDye = 11 },
	champion = { face = "Steady", skin = 2, brow = 1, hair = "Cornrows", hairDye = 2 },
	brannagh_bout = { face = "Steady", skin = 2, brow = 1, hair = "Cornrows", hairDye = 2 },
	stallkeeper = { face = "Mismatched", skin = 4, brow = 1, hair = "Hime", hairDye = 12 },
	nell = { face = "Bright", size = { 0.72, 0.72, 0.74, 0.92 }, skin = 1, brow = 4, hair = "LowTwins", hairDye = 6 },
	reeve = { face = "Gentle", skin = 2, brow = 5, hair = "Balding", hairDye = 11, beard = "Full", beardDye = 11 },
	holt = { face = "Stern", skin = 1, brow = 5, hair = "Chignon", hairDye = 10 },
	holt_hearthholm = { face = "Stern", skin = 1, brow = 5, hair = "Chignon", hairDye = 10 },
	venn = { face = "Sleepless", skin = 3, brow = 3, hair = "Crew", hairDye = 8, beard = "Boxed", beardDye = 8 },
	pell = { face = "Wary", skin = 1, brow = 3, hair = "Pixie", hairDye = 5 },
	corwen = { face = "Steady", skin = 2, brow = 3, hair = "LowTied", hairDye = 8, beard = "Stubble", beardDye = 8 },
	cleric = { face = "Weary", shirt = Color3.fromRGB(150, 180, 214), skin = 4, brow = 5, hair = "Balding", hairDye = 11, beard = "Full", beardDye = 11 },
	tolliver = { face = "Gentle", skin = 2, brow = 5, hair = "Balding", hairDye = 10, beard = "Chops", beardDye = 10 },
	gunnhild = { face = "Gentle", marks = false, shirt = Color3.fromRGB(176, 124, 82), skin = 1, brow = 1, hair = "CrownBraid", hairDye = 5, goggles = 34 },
	orrin = { face = "Steady", skin = 2, brow = 2, hair = "Balding", hairDye = 3, beard = "Full", beardDye = 3 },
	haggler = { face = "Bright", parts = { 1, 0 }, skin = 2, brow = 4, hair = "LowTied", hairDye = 8, beard = "Boxed", beardDye = 8 },
	hesper = { face = "Bright", shirt = Color3.fromRGB(150, 178, 164), skin = 3, brow = 3, hair = "Chignon", hairDye = 5 },
	corvin = { face = "Hooded", shirt = Color3.fromRGB(112, 116, 134), skin = 1, brow = 5, hair = "SlickBack", hairDye = 11, tone = Color3.fromRGB(169, 184, 168) },
	ysolde = { face = "Keen", skin = 4, brow = 2, hair = "LowTied", hairDye = 2 },
	nim = { face = "Wary", shirt = Color3.fromRGB(164, 138, 166), skin = 1, brow = 1, hair = "Tousled", hairDye = 3 },
	soulful = { face = "Gentle", skin = 1, brow = 5, hair = "SidePart", hairDye = 10, beard = "Stubble", beardDye = 10, tone = Color3.fromRGB(163, 176, 154) },
	sorter = { face = "Steady", skin = 1, brow = 5, hair = false, hairDye = 10, tone = Color3.fromRGB(154, 163, 156) },
	luprecal = { face = "Eclipse", skin = 1, brow = 5, hair = "LongStraight", hairDye = 11, tone = Color3.fromRGB(180, 194, 178) },
}

-- Trousers of ordinary people. The outfit brings the quilted hose, whose stitched squares made half the world look dressed by one tailor:
-- everybody in one of these outfits without trousers of their own gets plain cloth instead, always the same for the same person: one of the first
-- `common` of the list. who = chosen by hand (a number of the list), in any outfit, so that people who stand side by side differ.
local plain = {
	common = 8,
	outfits = { villager = true, villager_c = true, child = true, shrine = true, sister = true, scholar = true, tavern = true, innkeeper = true, kairos_clerk = true, asthopholean = true },
	legs = {
		{ legs = "PlainWool", legsDye = Color3.fromHex("7a6248") }, -- walnut
		{ legs = "PlainCanvas", legsDye = Color3.fromHex("5c6874") }, -- slate
		{ legs = "BelethLegwraps" }, -- brown wool
		{ legs = "PlainLinen", legsDye = Color3.fromHex("a08c6a") }, -- oat
		{ legs = "PlainCord", legsDye = Color3.fromHex("66704e") }, -- moss
		{ legs = "ViaticBreeches", legsDye = Color3.fromHex("e8dcc8") }, -- ochre
		{ legs = "PlainWool", legsDye = Color3.fromHex("7c5650") }, -- faded madder
		{ legs = "AshLegBindings" }, -- grey, bound
		{ legs = "LeatherBreeches", legsDye = Color3.fromHex("6e5238") }, -- tanned hide
		{ legs = "LeatherBreeches", legsDye = Color3.fromHex("8a4e38") }, -- red hide
	},
	who = {
		au_sweeper = 3, au_cask_1 = 9, au_cask_2 = 4, au_baker = 5, au_mapmaker = 7, au_trader = 8,
		as_weigher = 7, as_fitter = 10, as_buyer = 4, as_washer = 5, as_market = 2, as_terrace = 3, as_student = 8,
		bay_elder = 1, bay_mender = 5, bay_youth = 6, bay_child_1 = 4, bay_child_2 = 7,
		hh_villager_1 = 3, hh_villager_2 = 1, hh_stall = 9, hh_farmhand = 5, hh_talker_1 = 7, hh_talker_2 = 2, hh_child_2 = 6, hh_carrier = 10, hh_waller = 8,
		gp_carter = 1, rw_mason = 8, rw_coinlayer = 2, tr_carter = 10, tr_trader = 3, tr_singer = 4, goods_drover = 9, hay_drover = 5,
		br_hopper_2 = 5, br_market = 7, br_drinker = 8, br_maltster = 4, ve_picker_2 = 4, ve_cooper = 9, ve_seller = 7, se_docker_2 = 8,
		wo_warner = 1, fi_shepherd = 4, ww_beekeeper = 5,
	},
}

return { outfits = outfits, notes = notes, gear = gear, people = people, drawn = drawn, spare = spare, plain = plain }
]=] },
	{ where = "story", name = "LoreCore", known = { 276984524, 810672746 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: the rules of the lore systems as pure functions over one character's lore state: quest stages, flags,
--   effects, one-time rules, standing (reputation) with ripples and swearing, greetings, dialogue views, journal.
-- Dependencies: LoreConditions (pure). No Roblox services: the server wraps it (QuestService, DialogueService) and
--   offline tests run it under plain Luau.
-- Public API: newState, normalize, context, setStage, setFlag, addRep, points, tier, swear, applyEffects, runRules,
--   greetingFor, view, choose, journal, hidden. Side effects the server must carry out come back in an `out` list.

local Conditions = require(script.Parent:WaitForChild("LoreConditions"))
local LoreRegistry = require(script.Parent:WaitForChild("LoreRegistry")) :: any

local M = {}

export type State = {
	v: number,
	q: { [string]: { s: string, d: boolean? } },
	f: { [string]: boolean },
	r: { [string]: number },
	sw: { [string]: { f: string, t: number } },
	pm: { id: string?, n: number, t: number, c: number }, -- the feud (faction PvP mission) held: id, marks, taken, cooldown until
	nf: number, -- flag count (kept so the cap check is O(1))
}

-- Side effects for the server (I/O): give/take items, gold, xp, documents, nodes to play, notices.
export type Out = { any }

M.VERSION = 1

local function flagCount(f: { [string]: boolean }): number
	local n = 0
	for _ in pairs(f) do
		n += 1
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------------------------------------------------
function M.newState(): State
	return { v = M.VERSION, q = {}, f = {}, r = {}, sw = {}, pm = { n = 0, t = 0, c = 0 }, nf = 0 }
end

-- A saved table (or nil) made safe: unknown quests and stages dropped, numbers clamped, types fixed.
function M.normalize(reg: any, raw: any): State
	local st = M.newState()
	if type(raw) ~= "table" then
		return st
	end
	if type(raw.q) == "table" then
		for qid, q in pairs(raw.q) do
			if type(q) == "table" and reg.order[qid] and type(q.s) == "string" and reg.order[qid][q.s] then
				st.q[qid] = { s = q.s, d = q.d == true or nil }
			end
		end
	end
	if type(raw.f) == "table" then
		for k, v in pairs(raw.f) do
			if type(k) == "string" and v == true then
				st.f[k] = true
			end
		end
	end
	if type(raw.r) == "table" then
		for k, v in pairs(raw.r) do
			if reg.factions[k] and type(v) == "number" and v == v then
				st.r[k] = math.clamp(math.floor(v), reg.config.Rep.Min, reg.config.Rep.Max)
			end
		end
	end
	if type(raw.sw) == "table" then
		for bloc, s in pairs(raw.sw) do
			if reg.blocs[bloc] and type(s) == "table" and reg.factions[s.f] and reg.factions[s.f].bloc == bloc then
				st.sw[bloc] = { f = s.f, t = tonumber(s.t) or 0 }
			end
		end
	end
	if type(raw.pm) == "table" then
		local pm = raw.pm
		local feud = type(pm.id) == "string" and reg.feuds and reg.feuds[pm.id]
		st.pm = {
			id = feud and pm.id or nil,
			n = feud and math.clamp(math.floor(tonumber(pm.n) or 0), 0, feud.marks - 1) or 0,
			t = tonumber(pm.t) or 0,
			c = tonumber(pm.c) or 0,
		}
	end
	st.nf = flagCount(st.f)
	return st
end

-- What is saved: the state without the derived count.
function M.pack(st: State): any
	return { v = st.v, q = st.q, f = st.f, r = st.r, sw = st.sw, pm = st.pm }
end

function M.context(reg: any, st: State, raceId: string?): Conditions.Context
	return {
		state = st :: any,
		people = Conditions.peopleOf(raceId),
		order = reg.order,
		marked = reg.marked,
		tier = function(faction: string): number
			return M.tier(reg, st, faction, raceId)
		end,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- Flags and stages
---------------------------------------------------------------------------------------------------------------------
function M.setFlag(reg: any, st: State, flag: string): boolean
	if st.f[flag] then
		return false
	end
	if st.nf >= reg.config.Quest.MaxFlags then
		return false
	end
	st.f[flag] = true
	st.nf += 1
	return true
end

function M.clearFlag(st: State, flag: string)
	if st.f[flag] then
		st.f[flag] = nil
		st.nf -= 1
	end
end

-- Moves a quest forward to `stage` (starting it if needed). Never moves back unless forced (admin tools).
function M.setStage(reg: any, st: State, quest: string, stage: string, force: boolean?, out: Out?): boolean
	local order = reg.order[quest]
	local want = order and order[stage]
	if not want then
		return false
	end
	local q = st.q[quest]
	if q and not force then
		local now = order[q.s] or 0
		if want <= now then
			return false
		end
	end
	local started = q == nil
	st.q[quest] = { s = stage, d = q and q.d or nil }
	if out then
		table.insert(out, { kind = "stage", quest = quest, stage = stage, started = started })
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Standing
---------------------------------------------------------------------------------------------------------------------
local function startPoints(reg: any, faction: string, raceId: string?): number
	local f = reg.factions[faction]
	local off = 0
	if f and f.start then
		off += f.start.Ringbearer or 0
		local people = Conditions.peopleOf(raceId)
		if people then
			off += f.start[people] or 0
		end
	end
	local t = math.clamp(3 + off, 1, 6)
	return reg.config.Rep.TierStart[t]
end

function M.points(reg: any, st: State, faction: string, raceId: string?): number
	return st.r[faction] or startPoints(reg, faction, raceId)
end

function M.tierOfPoints(reg: any, pts: number): number
	local th = reg.config.Rep.Thresholds
	local t = 1
	for i = 1, #th do
		if pts >= th[i] then
			t = i
		end
	end
	return t
end

function M.tier(reg: any, st: State, faction: string, raceId: string?): number
	return M.tierOfPoints(reg, M.points(reg, st, faction, raceId))
end

local function change(reg: any, st: State, faction: string, amount: number, raceId: string?, out: Out?)
	local cfg = reg.config.Rep
	local before = M.points(reg, st, faction, raceId)
	local after = math.clamp(math.floor(before + amount + 0.5), cfg.Min, cfg.Max)
	if after == before then
		return
	end
	st.r[faction] = after
	if out then
		local t0, t1 = M.tierOfPoints(reg, before), M.tierOfPoints(reg, after)
		table.insert(out, { kind = "rep", faction = faction, delta = after - before, tier = t1, tierChanged = t0 ~= t1 })
	end
end

-- Adds standing with a faction (or every faction of "bloc:<id>"), then ripples once to its relations.
function M.addRep(reg: any, st: State, key: string, amount: number, raceId: string?, out: Out?)
	local direct = LoreRegistry.factionsOf(reg, key)
	local isDirect: { [string]: boolean } = {}
	for _, f in ipairs(direct) do
		isDirect[f] = true
		change(reg, st, f, amount, raceId, out)
	end
	local ripple: { [string]: number } = {}
	for _, rel in ipairs(reg.relations) do
		local share = reg.config.Rep.Ripple[rel.kind] or 0
		local as, bs = LoreRegistry.factionsOf(reg, rel.a), LoreRegistry.factionsOf(reg, rel.b)
		for _, a in ipairs(as) do
			for _, b in ipairs(bs) do
				-- "owes" runs one way (a owes b): b's gain makes a's standing rise a little; ally/rival/enemy both ways
				if isDirect[a] and not isDirect[b] and rel.kind ~= "owes" then
					ripple[b] = (ripple[b] or 0) + amount * share
				end
				if isDirect[b] and not isDirect[a] then
					ripple[a] = (ripple[a] or 0) + amount * share
				end
			end
		end
	end
	for f, d in pairs(ripple) do
		if math.abs(d) >= 1 then
			change(reg, st, f, d, raceId, out)
		end
	end
end

-- Sworn to one faction per bloc (needed for faction missions, PvP among them). now = os.time().
function M.swear(reg: any, st: State, faction: string, raceId: string?, now: number, out: Out?): (boolean, string)
	local f = reg.factions[faction]
	if not f then
		return false, "There is no such faction."
	end
	local cfg = reg.config.Rep
	if M.tier(reg, st, faction, raceId) < cfg.SwearTier then
		local ladder = reg.tiers[f.tiers]
		return false, string.format("%s will take your oath once you are %s.", f.name, ladder and ladder[cfg.SwearTier] or "trusted")
	end
	local cur = st.sw[f.bloc]
	if cur and cur.f == faction then
		return false, "You are already sworn to " .. f.name .. "."
	end
	if cur then
		local wait = cur.t + cfg.SwearCooldownHours * 3600 - now
		if wait > 0 then
			return false, string.format("Your oath to %s still holds for %d hours.", reg.factions[cur.f].name, math.ceil(wait / 3600))
		end
		change(reg, st, cur.f, -cfg.UnswearPenalty, raceId, out)
	end
	st.sw[f.bloc] = { f = faction, t = now }
	if out then
		table.insert(out, { kind = "sworn", faction = faction, bloc = f.bloc })
	end
	return true, "You are sworn to " .. f.name .. "."
end

---------------------------------------------------------------------------------------------------------------------
-- Effects and rules
---------------------------------------------------------------------------------------------------------------------
local function giveReward(reg: any, st: State, key: string, raceId: string?, out: Out)
	local r = reg.config.Rewards[key]
	if not r then
		return
	end
	if r.gold and r.gold ~= 0 then
		table.insert(out, { kind = "gold", amount = r.gold })
	end
	for _, e in ipairs(r.items or {}) do
		table.insert(out, { kind = "give", item = e[1], count = e[2] or 1 })
	end
	for _, e in ipairs(r.take or {}) do
		table.insert(out, { kind = "take", item = e[1], count = e[2] or 1 })
	end
	for _, e in ipairs(r.xp or {}) do
		table.insert(out, { kind = "xp", skill = e[1], amount = e[2] })
	end
	for _, e in ipairs(r.rep or {}) do
		M.addRep(reg, st, e[1], e[2], raceId, out)
	end
	local ctx = M.context(reg, st, raceId)
	for _, e in ipairs(r.repIf or {}) do
		if Conditions.eval({ flag = e.flag, notFlag = e.notFlag }, ctx) then
			M.addRep(reg, st, e.faction, e.amount, raceId, out)
		end
	end
	if r.completes and st.q[r.completes] and not st.q[r.completes].d then
		st.q[r.completes].d = true
		table.insert(out, { kind = "done", quest = r.completes })
	end
end

-- Applies a list of LoreTypes effects. quest = the questline they belong to (documents and plays resolve in it).
function M.applyEffects(reg: any, st: State, effects: any, quest: string, raceId: string?, out: Out)
	if type(effects) ~= "table" then
		return
	end
	local cfg = reg.config.Quest
	for _, e in ipairs(effects) do
		if (e.marked and not reg.marked[e.marked]) or (e.notMarked and reg.marked[e.notMarked]) then
			continue -- belongs to the other state of the map
		end
		if e.setFlag then
			M.setFlag(reg, st, e.setFlag)
		end
		if e.clearFlag then
			M.clearFlag(st, e.clearFlag)
		end
		if e.startQuest then
			local alias = cfg.Aliases[e.startQuest]
			if alias then
				if alias.flag then
					M.setFlag(reg, st, alias.flag)
				end
				if alias.quest and not st.q[alias.quest] then
					local first = reg.quests[alias.quest].stages[1].id
					M.setStage(reg, st, alias.quest, first, false, out)
				end
			elseif reg.quests[e.startQuest] and not st.q[e.startQuest] then
				M.setStage(reg, st, e.startQuest, reg.quests[e.startQuest].stages[1].id, false, out)
			end
		end
		if e.setStage then
			M.setStage(reg, st, e.setStage.quest, e.setStage.stage, false, out)
		end
		if e.giveItem then
			local alias = cfg.ItemAliases[e.giveItem]
			local id = if alias == nil then e.giveItem else alias
			if id then
				table.insert(out, { kind = "give", item = id, count = 1 })
			end
		end
		if e.openDocument then
			table.insert(out, { kind = "doc", quest = quest, doc = e.openDocument })
		end
		if e.reward then
			giveReward(reg, st, e.reward, raceId, out)
		end
		if e.play then
			local pq = type(e.play) == "table" and e.play.quest or quest
			local pn = type(e.play) == "table" and e.play.node or e.play
			table.insert(out, { kind = "play", quest = pq, node = pn })
		end
		if e.swear then
			M.swear(reg, st, e.swear, raceId, os.time(), out)
		end
		if e.toast then
			table.insert(out, { kind = "toast", text = e.toast })
		end
	end
end

-- Fires every one-time rule whose condition holds; repeats while rules keep changing the state (capped).
function M.runRules(reg: any, st: State, raceId: string?, out: Out)
	local prefix = reg.config.Quest.RuleFlagPrefix
	for _ = 1, 8 do
		local fired = false
		local ctx = M.context(reg, st, raceId)
		for _, rule in ipairs(reg.rules) do
			local flag = prefix .. rule.id
			if not st.f[flag] and Conditions.eval(rule.when, ctx) then
				M.setFlag(reg, st, flag)
				M.applyEffects(reg, st, rule.effects, rule.quest or "", raceId, out)
				fired = true
				ctx = M.context(reg, st, raceId)
			end
		end
		if not fired then
			return
		end
	end
end

-- Starts a new character's story (the Carriage).
function M.begin(reg: any, st: State, out: Out)
	for _, s in ipairs(reg.config.Quest.Start) do
		if not st.q[s.quest] then
			M.setStage(reg, st, s.quest, s.stage, false, out)
			if s.play then
				table.insert(out, { kind = "play", quest = s.quest, node = s.play })
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Talking
---------------------------------------------------------------------------------------------------------------------
-- Which node a world spawn opens with for this character: (quest, node) or nil.
function M.greetingFor(reg: any, st: State, raceId: string?, spawnId: string): (string?, string?)
	local spawn = reg.spawns[spawnId]
	if not spawn then
		return nil, nil
	end
	local ctx = M.context(reg, st, raceId)
	local list = reg.greetings[spawnId]
	if list then
		for _, g in ipairs(list) do
			if Conditions.eval(g.when, ctx) then
				return g.quest, g.node
			end
		end
		if list.fallback == false then
			return nil, nil
		end
	end
	if spawn.quest and spawn.greeting then
		return spawn.quest, spawn.greeting
	end
	return nil, nil
end

export type View = {
	who: string, role: string, self: boolean, text: string,
	replies: { { text: string, tag: string? } },
	map: { number },     -- shown reply i -> index in node.replies
	continue: boolean,   -- one "Continue" (node.next) or "Leave" choice when there are no replies
	last: boolean,       -- no replies and no next: the talk ends after this
}

-- Who speaks a node: the NPC's name and role (quest-specific entry first).
local function speaker(reg: any, quest: string, id: string): (string, string)
	local q = reg.quests[quest]
	if q then
		for _, n in ipairs(q.npcs) do
			if n.id == id then
				return n.name, n.role
			end
		end
	end
	local e = reg.npcs[id]
	if e then
		return e.def.name, e.def.role
	end
	return id, ""
end

function M.view(reg: any, st: State, raceId: string?, quest: string, nodeId: string): View?
	local q = reg.quests[quest]
	local node = q and q.dialogue[nodeId]
	if not node then
		return nil
	end
	local ctx = M.context(reg, st, raceId)
	local text = node.text
	for _, v in ipairs(node.variants or {}) do
		if Conditions.eval(v.when, ctx) then
			text = v.text
			break
		end
	end
	local isSelf = node.speaker == "self"
	local who, role = "", ""
	if not isSelf then
		who, role = speaker(reg, quest, node.speaker)
	end
	local replies, map = {}, {}
	for i, r in ipairs(node.replies or {}) do
		if #replies < reg.config.Talk.MaxReplies and Conditions.eval(r.when, ctx) then
			table.insert(replies, { text = r.text, tag = r.tag })
			table.insert(map, i)
		end
	end
	return {
		who = who, role = role, self = isSelf, text = text, replies = replies, map = map,
		continue = #replies == 0, last = #replies == 0 and node.next == nil,
	}
end

-- Shows a node: applies its own effects (once per showing), then builds the view.
function M.enter(reg: any, st: State, raceId: string?, quest: string, nodeId: string, out: Out): View?
	local q = reg.quests[quest]
	local node = q and q.dialogue[nodeId]
	if not node then
		return nil
	end
	M.applyEffects(reg, st, node.effects, quest, raceId, out)
	return M.view(reg, st, raceId, quest, nodeId)
end

-- The player picks shown reply `pick` (1-based) of the view, or 0 for Continue. Returns the next node id (nil = the
-- talk ends) after applying the reply's effects.
function M.choose(reg: any, st: State, raceId: string?, quest: string, nodeId: string, view: View, pick: number, out: Out): string?
	local node = reg.quests[quest].dialogue[nodeId]
	if pick == 0 then
		return node.next
	end
	local idx = view.map[pick]
	local r = idx and node.replies[idx]
	if not r then
		return nil
	end
	M.applyEffects(reg, st, r.effects, quest, raceId, out)
	return r.go
end

---------------------------------------------------------------------------------------------------------------------
-- What the client is told (the journal, and what to hide)
---------------------------------------------------------------------------------------------------------------------
-- A stage's title and objective, as they read in this state of the map and of the character.
function M.stageText(reg: any, st: State, raceId: string?, stage: any): (string, string)
	if stage.variants then
		local ctx = M.context(reg, st, raceId)
		for _, v in ipairs(stage.variants) do
			if Conditions.eval(v.when, ctx) then
				return v.title or stage.title, v.objective or stage.objective
			end
		end
	end
	return stage.title, stage.objective
end

function M.journal(reg: any, st: State, raceId: string?): any
	local quests = {}
	for _, qid in ipairs(reg.questOrder) do
		local q = reg.quests[qid]
		local s = st.q[qid]
		if s then
			local idx = reg.order[qid][s.s]
			local stage = q.stages[idx]
			local log = {}
			for i = 1, idx - 1 do
				table.insert(log, (M.stageText(reg, st, raceId, q.stages[i])))
			end
			local heading, objective = M.stageText(reg, st, raceId, stage)
			table.insert(quests, {
				id = qid, title = q.title, region = q.region, done = s.d == true,
				stage = stage.id, heading = heading, objective = objective, log = log,
			})
		end
	end
	local standing = {}
	local showAt = reg.config.Rep.ShowHiddenAt
	for _, fid in ipairs(reg.factionOrder) do
		local f = reg.factions[fid]
		local pts = M.points(reg, st, fid, raceId)
		local start = startPoints(reg, fid, raceId)
		if not f.hidden or math.abs(pts - start) >= showAt then
			local t = M.tierOfPoints(reg, pts)
			local ladder = reg.tiers[f.tiers] or {}
			local th = reg.config.Rep.Thresholds
			local lo = th[t] == -math.huge and reg.config.Rep.Min or th[t]
			local hi = th[t + 1] or reg.config.Rep.Max
			table.insert(standing, {
				id = fid, name = f.name, bloc = f.bloc, tier = t, tierName = ladder[t] or "",
				progress = math.clamp((pts - lo) / math.max(1, hi - lo), 0, 1),
				sworn = st.sw[f.bloc] ~= nil and st.sw[f.bloc].f == fid,
				canSwear = t >= reg.config.Rep.SwearTier,
			})
		end
	end
	local blocs = {}
	for _, bid in ipairs(reg.blocOrder) do
		table.insert(blocs, { id = bid, name = reg.blocs[bid].name })
	end
	return { quests = quests, standing = standing, blocs = blocs }
end

-- Ids of the map gates that stand open for this character.
function M.gates(reg: any, st: State, raceId: string?): { string }
	local ctx = M.context(reg, st, raceId)
	local out = {}
	for id, when in pairs(reg.gates) do
		if Conditions.eval(when, ctx) then
			table.insert(out, id)
		end
	end
	return out
end

export type BarkLine = { text: string, time: string?, weather: string?, by: { string }?, never: { string }? }

-- The walk-past lines this character may hear now, by place, and a key that changes when the set does. Story
-- conditions are settled here, so the client never learns of a line, flag or stage before its time.
function M.barks(reg: any, st: State, raceId: string?): ({ [string]: { BarkLine } }, string)
	local ctx = M.context(reg, st, raceId)
	local places, parts = {}, {}
	for place, list in pairs(reg.barks) do
		local lines = {}
		for i, b in ipairs(list) do
			if Conditions.eval(b.when, ctx) then
				table.insert(lines, { text = b.text, time = b.when and b.when.time, weather = b.when and b.when.weather, by = b.by, never = b.never })
				table.insert(parts, place .. i)
			end
		end
		places[place] = lines
	end
	table.sort(parts)
	return places, table.concat(parts, ",")
end

-- World spawns and objects this character must not see (onlyWhen / when / once fail).
function M.hidden(reg: any, st: State, raceId: string?): { string }
	local ctx = M.context(reg, st, raceId)
	local out = {}
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		if s.onlyWhen and not Conditions.eval(s.onlyWhen, ctx) then
			table.insert(out, id)
		end
	end
	for _, e in ipairs(reg.extras) do
		if e.onlyWhen and not Conditions.eval(e.onlyWhen, ctx) then
			table.insert(out, e.id)
		end
	end
	for _, e in ipairs(reg.scenery) do
		if Conditions.eval(e.goneWhen, ctx) then
			table.insert(out, e.id)
		end
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		if (o.when and not Conditions.eval(o.when, ctx)) or (o.once and st.f["used_" .. id]) then
			table.insert(out, id)
		end
	end
	return out
end

return M
]=] },
	{ where = "story", name = "LoreRegistry", known = { 284504501, 804551909, 1355388678 }, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: loads every lore data module once and indexes it (questlines, stage order, NPCs, world spawns, objects,
--   scenes, foes, rules, factions, feuds, barks) and checks the data for broken references.
-- Dependencies: the data modules beside it in ServerStorage.Lore (Data folder, NpcWorld, NpcOutfits, LoreConfig). Server only.
-- Public API: LoreRegistry.get(items) -> registry (loads on first call; items = the LoreItems table); LoreRegistry.build(data) -> registry (pure, for
--   tests); registry fields below; LoreRegistry.validate(reg, itemExists?) -> { string } problems.

local M = {}

export type Registry = {
	config: any,
	quests: { [string]: any },
	questOrder: { string },
	order: { [string]: { [string]: number } },
	npcs: { [string]: { def: any, quest: string } },
	spawns: { [string]: any },
	spawnOrder: { string },
	extras: { any },
	scenery: { any },
	objects: { [string]: any },
	objectOrder: { string },
	places: { [string]: any },
	outfits: { [string]: { [string]: string } },
	gear: { [string]: { { model: string, part: string, skirt: boolean? } } },
	people: { [string]: any }, -- NpcOutfits.Person
	drawn: { [string]: any }, -- NpcOutfits.Drawn
	plain: any, -- NpcOutfits: plain trousers for ordinary outfits
	spare: any, -- NpcOutfits: shirts that stand in for drawn ones not uploaded yet
	greetings: { [string]: any },
	marked: { [string]: boolean },
	scenes: { any },
	gates: { [string]: any }, -- gate id -> condition
	foes: { [string]: any },
	foeOrder: { string },
	rules: { any },
	factions: { [string]: any },
	factionOrder: { string },
	blocs: { [string]: any },
	blocOrder: { string },
	tiers: { [string]: { string } },
	relations: { any },
	feuds: { [string]: any },
	feudOrder: { string },
	barks: { [string]: { any } },
	items: { [string]: any },
	peoples: { [string]: string },
}

local function copy(t: { number }?): { number }
	return t and { t[1] or 0, t[2] or 0, t[3] or 0 } or { 0, 0, 0 }
end

function M.build(data: any): Registry
	local reg: Registry = {
		config = data.config,
		quests = {}, questOrder = {}, order = {}, npcs = {},
		spawns = {}, spawnOrder = {}, extras = data.world.extras or {}, scenery = data.world.scenery or {},
		objects = {}, objectOrder = {}, places = data.world.places or {},
		outfits = data.outfits.outfits or {}, gear = data.outfits.gear or {}, people = data.outfits.people or {}, drawn = data.outfits.drawn or {}, plain = data.outfits.plain or {}, spare = data.outfits.spare or {},
		greetings = data.flow.greetings or {}, scenes = data.flow.scenes or {}, gates = data.flow.gates or {},
		marked = {}, -- place ids the map marks itself; NpcService fills it
		foes = {}, foeOrder = {}, rules = data.flow.rules or {},
		factions = {}, factionOrder = {}, blocs = {}, blocOrder = {},
		tiers = data.factions.tiers or {}, relations = data.factions.relations or {},
		feuds = {}, feudOrder = {},
		barks = (data.barks and data.barks.places) or {},
		items = data.items or {},
		peoples = data.world.peoples or {},
	}

	for _, q in ipairs(data.quests) do
		reg.quests[q.id] = q
		table.insert(reg.questOrder, q.id)
		local order = {}
		for i, st in ipairs(q.stages) do
			order[st.id] = i
		end
		reg.order[q.id] = order
		for _, n in ipairs(q.npcs) do
			if not reg.npcs[n.id] then
				reg.npcs[n.id] = { def = n, quest = q.id }
			end
		end
	end

	for _, s in ipairs(data.world.spawns) do
		local npcId = s.npc or s.id
		local entry = reg.npcs[npcId]
		local quest = s.quest or (entry and entry.quest)
		local def = entry and entry.def
		if quest and reg.quests[quest] then
			for _, n in ipairs(reg.quests[quest].npcs) do
				if n.id == npcId then
					def = n
				end
			end
		end
		local resolved = {
			id = s.id, npc = npcId, quest = quest, def = def,
			name = def and def.name or s.id, role = def and def.role or "",
			people = def and def.people or "Human",
			race = s.race or reg.peoples[def and def.people or "Human"] or "Human",
			place = s.place or (def and def.place), offset = copy(s.offset),
			outfit = s.outfit, creature = s.creature, creatureGreeting = s.creatureGreeting, look = s.look, barks = s.barks, onlyWhen = s.onlyWhen,
			faction = s.faction, face = s.face, greeting = def and def.greeting, post = s.post,
			talks = true,
		}
		reg.spawns[s.id] = resolved
		table.insert(reg.spawnOrder, s.id)
	end

	for _, o in ipairs(data.world.objects) do
		reg.objects[o.id] = o
		table.insert(reg.objectOrder, o.id)
	end
	for _, f in ipairs(data.flow.foes) do
		reg.foes[f.id] = f
		table.insert(reg.foeOrder, f.id)
	end

	for _, b in ipairs(data.factions.blocs) do
		reg.blocs[b.id] = b
		table.insert(reg.blocOrder, b.id)
	end
	for _, f in ipairs(data.factions.factions) do
		reg.factions[f.id] = f
		table.insert(reg.factionOrder, f.id)
	end
	for _, f in ipairs((data.feuds and data.feuds.feuds) or {}) do
		reg.feuds[f.id] = f
		table.insert(reg.feudOrder, f.id)
	end
	return reg
end

-- True when two plain faction ids stand as rivals or enemies in the relations (either order, blocs expanded).
function M.hostilePair(reg: Registry, a: string, b: string): boolean
	for _, rel in ipairs(reg.relations) do
		if rel.kind == "rival" or rel.kind == "enemy" then
			local xs, ys = M.factionsOf(reg, rel.a), M.factionsOf(reg, rel.b)
			if (table.find(xs, a) and table.find(ys, b)) or (table.find(xs, b) and table.find(ys, a)) then
				return true
			end
		end
	end
	return false
end

-- The node a dialogue id names in a quest, or nil.
function M.node(reg: Registry, quest: string, nodeId: string): any
	local q = reg.quests[quest]
	return q and q.dialogue[nodeId]
end

function M.document(reg: Registry, quest: string, docId: string): any
	local q = reg.quests[quest]
	return q and q.documents and q.documents[docId]
end

-- Factions a "bloc:<id>" or plain id names.
function M.factionsOf(reg: Registry, key: string): { string }
	local bloc = string.match(key, "^bloc:(.+)$")
	if not bloc then
		return reg.factions[key] and { key } or {}
	end
	local out = {}
	for _, id in ipairs(reg.factionOrder) do
		if reg.factions[id].bloc == bloc then
			table.insert(out, id)
		end
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- Validation: every reference must resolve. Returns a list of problems (empty = clean).
---------------------------------------------------------------------------------------------------------------------
function M.validate(reg: Registry, itemExists: ((string) -> boolean)?): { string }
	local problems: { string } = {}
	local function bad(fmt: string, ...: any)
		table.insert(problems, string.format(fmt, ...))
	end
	local cfg = reg.config

	local function checkCond(where: string, cond: any)
		if type(cond) ~= "table" then
			return
		end
		for _, key in ipairs({ "stageIs", "stageAtLeast", "stageBefore" }) do
			local s = cond[key]
			if s and not (reg.order[s.quest] and reg.order[s.quest][s.stage]) then
				bad("%s: %s names unknown stage %s/%s", where, key, tostring(s.quest), tostring(s.stage))
			end
		end
		for _, key in ipairs({ "marked", "notMarked" }) do
			if cond[key] and not reg.places[cond[key]] then
				bad("%s: %s names unknown place %s", where, key, tostring(cond[key]))
			end
		end
		if cond.questDone and not reg.quests[cond.questDone] then
			bad("%s: questDone names unknown quest %s", where, cond.questDone)
		end
		if cond.repAtLeast and not reg.factions[cond.repAtLeast.faction] then
			bad("%s: repAtLeast names unknown faction %s", where, tostring(cond.repAtLeast.faction))
		end
		if cond.any then
			for i, sub in ipairs(cond.any) do
				checkCond(where .. ".any[" .. i .. "]", sub)
			end
		end
	end

	local function checkEffects(where: string, quest: string, effects: any)
		if type(effects) ~= "table" then
			return
		end
		for _, e in ipairs(effects) do
			checkCond(where .. " effect", { marked = e.marked, notMarked = e.notMarked })
			if e.setStage and not (reg.order[e.setStage.quest] and reg.order[e.setStage.quest][e.setStage.stage]) then
				bad("%s: setStage to unknown %s/%s", where, tostring(e.setStage.quest), tostring(e.setStage.stage))
			end
			if e.startQuest and not reg.quests[e.startQuest] and not cfg.Quest.Aliases[e.startQuest] then
				bad("%s: startQuest names unknown quest %s", where, e.startQuest)
			end
			if e.openDocument and not M.document(reg, quest, e.openDocument) then
				bad("%s: openDocument %s is not in %s", where, e.openDocument, quest)
			end
			if e.reward and not cfg.Rewards[e.reward] then
				bad("%s: reward key %s has no entry in LoreConfig.Rewards", where, e.reward)
			end
			if e.giveItem then
				local alias = cfg.Quest.ItemAliases[e.giveItem]
				local id = alias == nil and e.giveItem or alias
				if id ~= false and not (reg.items[id] or (itemExists and itemExists(id))) then
					bad("%s: giveItem %s is not an item", where, tostring(e.giveItem))
				end
			end
			if e.play then
				local pq = type(e.play) == "table" and e.play.quest or quest
				local pn = type(e.play) == "table" and e.play.node or e.play
				if not M.node(reg, pq, pn) then
					bad("%s: play names unknown node %s/%s", where, tostring(pq), tostring(pn))
				end
			end
			if e.swear and not reg.factions[e.swear] then
				bad("%s: swear names unknown faction %s", where, tostring(e.swear))
			end
		end
	end

	-- questlines
	for _, qid in ipairs(reg.questOrder) do
		local q = reg.quests[qid]
		for _, stage in ipairs(q.stages) do
			for _, v in ipairs(stage.variants or {}) do
				checkCond(qid .. "." .. stage.id .. ".variant", v.when)
			end
		end
		for nodeId, node in pairs(q.dialogue) do
			local where = qid .. "." .. nodeId
			if node.speaker ~= "self" and not reg.npcs[node.speaker] then
				bad("%s: speaker %s is no NPC", where, tostring(node.speaker))
			end
			if node.next and not q.dialogue[node.next] then
				bad("%s: next %s missing", where, node.next)
			end
			if node.replies and #node.replies > cfg.Talk.MaxReplies then
				bad("%s: %d replies (max %d)", where, #node.replies, cfg.Talk.MaxReplies)
			end
			for _, v in ipairs(node.variants or {}) do
				checkCond(where .. ".variant", v.when)
			end
			checkEffects(where, qid, node.effects)
			for i, r in ipairs(node.replies or {}) do
				if r.go and not q.dialogue[r.go] then
					bad("%s.reply[%d]: go %s missing", where, i, r.go)
				end
				checkCond(where .. ".reply[" .. i .. "]", r.when)
				checkEffects(where .. ".reply[" .. i .. "]", qid, r.effects)
			end
		end
		for _, n in ipairs(q.npcs) do
			if n.greeting and not q.dialogue[n.greeting] then
				bad("%s: NPC %s greeting %s missing", qid, n.id, n.greeting)
			end
		end
	end

	local function checkPlace(where: string, place: string?)
		if not place or not reg.places[place] then
			bad("%s: place %s is not in NpcWorld.places", where, tostring(place))
		end
	end
	local function checkOutfit(where: string, outfit: string?)
		if not outfit or not reg.outfits[outfit] then
			bad("%s: outfit %s is not in NpcOutfits", where, tostring(outfit))
		end
	end

	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		local where = "spawn " .. id
		if not s.def then
			bad("%s: no lore NPC %s", where, s.npc)
		end
		checkPlace(where, s.place)
		checkOutfit(where, s.outfit)
		checkCond(where .. ".onlyWhen", s.onlyWhen)
		if s.barks and not reg.barks[s.barks] then
			bad("%s: barks %s is not a Barks place", where, s.barks)
		end
		if s.faction and not reg.factions[s.faction] then
			bad("%s: faction %s unknown", where, s.faction)
		end
	end
	for _, e in ipairs(reg.extras) do
		checkPlace("extra " .. e.id, e.place)
		checkOutfit("extra " .. e.id, e.outfit)
		checkCond("extra " .. e.id .. ".onlyWhen", e.onlyWhen)
		if e.barks and not reg.barks[e.barks] then
			bad("extra %s: barks %s unknown", e.id, e.barks)
		end
	end
	for _, e in ipairs(reg.scenery) do
		checkCond("scenery " .. e.id .. ".goneWhen", e.goneWhen)
	end
	for _, id in ipairs(reg.objectOrder) do
		local o = reg.objects[id]
		local where = "object " .. id
		checkPlace(where, o.place)
		if not reg.quests[o.quest] then
			bad("%s: quest %s unknown", where, tostring(o.quest))
		else
			if o.node and not M.node(reg, o.quest, o.node) then
				bad("%s: node %s missing", where, o.node)
			end
			if o.doc and not M.document(reg, o.quest, o.doc) then
				bad("%s: document %s missing", where, o.doc)
			end
			checkEffects(where, o.quest, o.effects)
		end
		if o.rig then
			checkOutfit(where, o.rig.outfit)
		end
		checkCond(where .. ".when", o.when)
	end
	for spawnId, list in pairs(reg.greetings) do
		if not reg.spawns[spawnId] then
			bad("greetings: %s is not a world spawn", spawnId)
		end
		for i, g in ipairs(list) do
			if not M.node(reg, g.quest, g.node) then
				bad("greetings.%s[%d]: node %s/%s missing", spawnId, i, tostring(g.quest), tostring(g.node))
			end
			checkCond("greetings." .. spawnId, g.when)
		end
	end
	for _, id in ipairs(reg.spawnOrder) do
		local s = reg.spawns[id]
		if s.creatureGreeting and not M.node(reg, s.quest, s.creatureGreeting) then
			bad("spawn %s: creatureGreeting %s missing", id, s.creatureGreeting)
		end
	end
	for _, sc in ipairs(reg.scenes) do
		checkPlace("scene " .. sc.id, sc.place)
		if not M.node(reg, sc.quest, sc.node) then
			bad("scene %s: node %s missing", sc.id, sc.node)
		end
		checkCond("scene " .. sc.id, sc.when)
	end
	for id, when in pairs(reg.gates) do
		checkCond("gate " .. id, when)
	end
	for _, id in ipairs(reg.foeOrder) do
		local f = reg.foes[id]
		checkPlace("foe " .. id, f.place)
		if f.from then
			checkPlace("foe " .. id .. ".from", f.from)
		end
		checkOutfit("foe " .. id, f.outfit)
		checkCond("foe " .. id, f.when)
		checkEffects("foe " .. id, f.quest, f.onDefeat)
		if f.play and not M.node(reg, f.quest, f.play) then
			bad("foe %s: play node %s missing", id, f.play)
		end
		if f.hides and not reg.spawns[f.hides] then
			bad("foe %s: hides %s is not a spawn", id, f.hides)
		end
	end
	local ruleIds: { [string]: boolean } = {}
	for _, r in ipairs(reg.rules) do
		if ruleIds[r.id] then
			bad("rule %s: duplicate id", r.id)
		end
		ruleIds[r.id] = true
		checkCond("rule " .. r.id, r.when)
		checkEffects("rule " .. r.id, "", r.effects)
	end

	-- factions and rewards
	for _, id in ipairs(reg.factionOrder) do
		local f = reg.factions[id]
		if not reg.blocs[f.bloc] then
			bad("faction %s: bloc %s unknown", id, tostring(f.bloc))
		end
		if not reg.tiers[f.tiers] then
			bad("faction %s: tier ladder %s unknown", id, tostring(f.tiers))
		end
	end
	for _, rel in ipairs(reg.relations) do
		for _, side in ipairs({ rel.a, rel.b }) do
			if #M.factionsOf(reg, side) == 0 then
				bad("relation %s-%s: %s names no faction", rel.a, rel.b, side)
			end
		end
		if not cfg.Rep.Ripple[rel.kind] then
			bad("relation %s-%s: kind %s has no ripple", rel.a, rel.b, rel.kind)
		end
	end
	for key, r in pairs(cfg.Rewards) do
		for _, e in ipairs(r.rep or {}) do
			if #M.factionsOf(reg, e[1]) == 0 then
				bad("reward %s: faction %s unknown", key, e[1])
			end
		end
		for _, e in ipairs(r.repIf or {}) do
			if not reg.factions[e.faction] then
				bad("reward %s: repIf faction %s unknown", key, tostring(e.faction))
			end
		end
		if r.completes and not reg.quests[r.completes] then
			bad("reward %s: completes unknown quest %s", key, r.completes)
		end
		for _, list in ipairs({ r.items or {}, r.take or {} }) do
			for _, e in ipairs(list) do
				if not (reg.items[e[1]] or (itemExists and itemExists(e[1]))) then
					bad("reward %s: item %s unknown", key, tostring(e[1]))
				end
			end
		end
	end
	for _, id in ipairs(reg.feudOrder) do
		local f = reg.feuds[id]
		if not reg.factions[f.faction] then
			bad("feud %s: faction %s unknown", id, tostring(f.faction))
		end
		if type(f.against) ~= "table" or #f.against == 0 then
			bad("feud %s: no against list", id)
		end
		for _, a in ipairs(f.against or {}) do
			if not reg.factions[a] then
				bad("feud %s: against faction %s unknown", id, tostring(a))
			elseif reg.factions[f.faction] and not M.hostilePair(reg, f.faction, a) then
				bad("feud %s: %s and %s are not rivals or enemies", id, f.faction, a)
			end
		end
		if not (cfg.Feud and cfg.Feud.Rewards[f.reward]) then
			bad("feud %s: reward %s not in LoreConfig.Feud.Rewards", id, tostring(f.reward))
		end
		if type(f.marks) ~= "number" or f.marks < 1 then
			bad("feud %s: marks must be a whole number of at least 1", id)
		end
		if #f.brief > cfg.Feud.BriefMax then
			bad("feud %s: brief is %d characters (Dialogue panel: at most %d)", id, #f.brief, cfg.Feud.BriefMax)
		end
	end
	for _, s in ipairs(cfg.Quest.Start) do
		if not (reg.order[s.quest] and reg.order[s.quest][s.stage]) then
			bad("Quest.Start: %s/%s unknown", s.quest, s.stage)
		end
		if s.play and not M.node(reg, s.quest, s.play) then
			bad("Quest.Start: play %s missing", s.play)
		end
	end
	table.sort(problems)
	return problems
end

---------------------------------------------------------------------------------------------------------------------
-- Loading from the place (ServerStorage.Lore)
---------------------------------------------------------------------------------------------------------------------
local cached: Registry? = nil

local function requireAll(folder: Instance, out: { any })
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("ModuleScript") and string.sub(child.Name, 1, 2) == "Q_" then
			table.insert(out, (require :: any)(child))
		elseif child:IsA("Folder") then
			requireAll(child, out)
		end
	end
end

function M.get(items: { [string]: any }): Registry
	if cached then
		return cached
	end
	local root = script.Parent
	local dataFolder = root:WaitForChild("Data")
	local quests = {}
	requireAll(dataFolder, quests)
	table.sort(quests, function(a, b)
		return (a.levels[1] or 0) < (b.levels[1] or 0)
	end)
	local req = require :: any
	local reg = M.build({
		config = req(root:WaitForChild("LoreConfig")),
		quests = quests,
		world = req(root:WaitForChild("NpcWorld")),
		outfits = req(root:WaitForChild("NpcOutfits")),
		items = items,
		flow = req(dataFolder:WaitForChild("flow"):WaitForChild("QuestFlow")),
		factions = req(dataFolder:WaitForChild("factions"):WaitForChild("Factions")),
		feuds = req(dataFolder:WaitForChild("factions"):WaitForChild("Feuds")),
		barks = req(dataFolder:WaitForChild("ambient"):WaitForChild("Barks")),
	})
	cached = reg
	return reg
end

return M
]=] },
	{ where = "shared", name = "LifeCraftTwo", known = { 1090435815, 1631090054, 1735691835 }, fresh = true, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: work with tools as it was solved (Astorre's square): where the body, the hands and the tool are at every moment. Made by
--   tools/build_life_craft.py: never edit by hand. In four modules, because Roblox refuses a script of 200,000 characters or more.
-- Dependencies: none (pure data); read it through LifeCraft. LifeActs unfolds it into keys. Studs and degrees, x right, y up from the ground, z back, from the spot they stand on.
-- Public API: LifeCraftTwo[act] = { every, tools, free = hands that hold nothing (R, L)?, keys = { { at, W 3, N 3, RS 2, RE, LS 2, LE, RH 3, RK, RA, LH 3, LK, LA,
--   go x z, right hand 3, left hand 3, per tool: middle 3, its x 3, its y 3, trunk turned? } } }.
return {
	weigh = { every = 10.4, tools = { "scale_beam", "scale_grip", "scale_pan_o", "scale_pan_w", "scale_weight" }, keys = {
		{ 0, -6, 4, 0, -12, 16, 0, 35.9, 37.1, 74.8, 0, -34.1, 58.9, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.3, -1.45, -1.05, 2.45, -0.85, 0.55, 2.68, -1.45, 0.98, 0.18, 0, -0.18, 0.98, 0, 0.55, 3.3, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.91, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.45, -1.45, 1, 0, 0, 0, 1, 0, -0.85, 2.81, -0.89, 1, 0, 0, 0, 1, 0 },
		{ 0.8, -6, 4, 0, -12, 12.4, 0, 36.4, 37.1, 75.7, 0.5, -32.5, 59.9, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.33, -1.45, -1.07, 2.47, -0.87, 0.55, 2.7, -1.45, 0.98, 0.2, 0, -0.2, 0.98, 0, 0.55, 3.32, -1.45, 1, 0, 0, 0, 1, 0, 1.8, 2.96, -1.45, 1, 0, 0, 0, 1, 0, -0.7, 2.45, -1.45, 1, 0, 0, 0, 1, 0, -0.87, 2.83, -0.91, 1, 0, 0, 0, 1, 0 },
		{ 1.3, -6, 3, 0, -12, 16, 0, 37.9, 37.7, 73.9, 21, -8.5, 63.1, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.33, -1.45, -1.39, 2.83, -1.19, 0.55, 2.71, -1.45, 0.98, 0.19, 0, -0.19, 0.98, 0, 0.55, 3.33, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.95, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.47, -1.45, 1, 0, 0, 0, 1, 0, -1.19, 3.19, -1.23, 1, 0, 0, 0, 1, 0 },
		{ 1.5, -6, -2, 0, -12, 16, 0, 44.9, 40.3, 62.7, 19.8, -0.5, 69.6, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.33, -1.45, -1.45, 2.9, -1.25, 0.55, 2.71, -1.45, 0.98, 0.19, 0, -0.19, 0.98, 0, 0.55, 3.33, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.95, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.47, -1.45, 1, 0, 0, 0, 1, 0, -1.25, 3.26, -1.29, 1, 0, 0, 0, 1, 0 },
		{ 1.7, -6.1, -5.9, 0, -12, 16, 0, 50.8, 42.3, 53, 15.1, -0.5, 68.5, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.33, -1.45, -1.37, 2.79, -1.27, 0.55, 2.71, -1.45, 0.98, 0.19, 0, -0.19, 0.98, 0, 0.55, 3.33, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.95, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.46, -1.45, 1, 0, 0, 0, 1, 0, -1.17, 3.15, -1.31, 1, 0, 0, 0, 1, 0 },
		{ 2, -6.9, -8, 0.5, -12, 16, 0, 52.6, 43.5, 50.7, 33.1, -11.1, 18.7, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.32, -1.45, -1.11, 2.39, -1.35, 0.55, 2.7, -1.45, 0.98, 0.19, 0, -0.19, 0.98, 0, 0.55, 3.32, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.95, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.45, -1.45, 1, 0, 0, 0, 1, 0, -0.91, 2.75, -1.39, 1, 0, 0, 0, 1, 0 },
		{ 2.2, -10.5, -15.2, 2.6, -12, 16, 0, 56.4, 47.7, 48.8, 39.2, -11.7, 0.6, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.31, -1.45, -0.95, 2.15, -1.4, 0.55, 2.69, -1.45, 0.98, 0.19, 0, -0.19, 0.98, 0, 0.55, 3.31, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.94, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.45, -1.45, 1, 0, 0, 0, 1, 0, -0.75, 2.51, -1.44, 1, 0, 0, 0, 1, 0 },
		{ 2.4, -11.8, -17.8, 3.3, -12, 16, 0, 57.3, 49.2, 48.7, 38.5, -11.1, 0.1, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.31, -1.45, -0.91, 2.08, -1.41, 0.55, 2.69, -1.45, 0.98, 0.19, 0, -0.19, 0.98, 0, 0.55, 3.31, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.93, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.44, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.44, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 2.7, -11.9, -18.1, 3.4, -12, 16, 0, 57.3, 49.3, 48.1, 38.4, -10.8, 0.1, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.3, -1.45, -0.91, 2.07, -1.41, 0.55, 2.68, -1.45, 0.98, 0.19, 0, -0.19, 0.98, 0, 0.55, 3.3, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.92, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.43, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.43, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 2.9, -10, -13.6, 2.2, -11.7, 14.5, 0, 54.9, 46.8, 48.9, 39.9, -13.3, 0.2, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.29, -1.45, -0.95, 2.19, -1.38, 0.55, 2.67, -1.45, 0.99, 0.1, 0, -0.1, 0.99, 0, 0.55, 3.29, -1.45, 1, 0, 0, 0, 1, 0, 1.82, 2.8, -1.45, 1, 0, 0, 0, 1, 0, -0.72, 2.54, -1.45, 1, 0, 0, 0, 1, 0, -0.72, 2.54, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 3.2, -5.6, 3.4, -0.2, -14, 3.5, 0, 36.9, 37.3, 71.4, 40.4, -15.4, 2.4, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.28, -1.45, -1.26, 2.42, -1.1, 0.55, 2.66, -1.45, 1, -0.07, 0, 0.07, 1, 0, 0.55, 3.28, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.57, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.75, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.75, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 3.5, -5.9, 4.3, -0.1, -15.8, 2, 0, 35.1, 36.9, 74.2, 15.5, 0.4, 40.8, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.27, -1.45, -1.57, 2.45, -0.83, 0.55, 2.65, -1.45, 1, -0.09, 0, 0.09, 1, 0, 0.55, 3.27, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.54, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.76, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.76, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 4, -6, 4, 0, -8.8, 2, 0, 35.3, 37, 73.6, 14.3, 2.6, 42.5, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.27, -1.45, -1.6, 2.45, -0.8, 0.55, 2.65, -1.45, 1, 0.04, 0, -0.04, 1, 0, 0.55, 3.27, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.71, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.59, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.59, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 4.5, -6, 4, 0, -11.8, 2, 0, 35.5, 37, 73.9, 14.3, 2.6, 42.5, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.28, -1.45, -1.6, 2.45, -0.8, 0.55, 2.66, -1.45, 1, 0, 0, 0, 1, 0, 0.55, 3.28, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.66, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.66, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.66, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 5, -6, 4, 0, -15.4, 2, 0, 35.8, 37.1, 74.5, 14.3, 2.6, 42.5, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.29, -1.45, -1.6, 2.45, -0.8, 0.55, 2.67, -1.45, 1, -0.02, 0, 0.02, 1, 0, 0.55, 3.29, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.65, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.7, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.7, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 5.6, -6, 4, 0, -8, 2, 0, 36.2, 37.1, 75.3, 14.3, 2.6, 42.5, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.31, -1.45, -1.6, 2.45, -0.8, 0.55, 2.69, -1.45, 1, 0.01, 0, -0.01, 1, 0, 0.55, 3.31, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.71, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.68, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.68, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 6.4, -6, 4, 0, -15.8, 2, 0, 36.6, 37.2, 75.8, 14.7, 1.2, 42, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.33, -1.45, -1.58, 2.45, -0.82, 0.55, 2.71, -1.45, 1, -0.01, 0, 0.01, 1, 0, 0.55, 3.33, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.7, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.72, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.72, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 6.7, -6.2, 2.8, 0.1, -11.9, 6.9, 0, 38, 37.8, 73.8, 24.5, -11.3, 28.2, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.33, -1.45, -1.34, 2.41, -1.03, 0.55, 2.71, -1.45, 1, 0, 0, 0, 1, 0, 0.55, 3.33, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.71, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.71, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.71, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 7, -7.2, -5.4, 0.6, -12, 16, 0, 48.2, 42.3, 58.6, 39.9, -16.9, 4.8, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.33, -1.45, -1.04, 2.36, -1.31, 0.55, 2.7, -1.45, 1, 0, 0, 0, 1, 0, 0.55, 3.32, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.71, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.7, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.7, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 7.2, -8.3, -9.1, 1.1, -12, 16, 0, 51.8, 44.5, 54.1, 43.9, -17.4, 0.7, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.32, -1.45, -0.94, 2.34, -1.41, 0.55, 2.7, -1.45, 1, 0, 0, 0, 1, 0, 0.55, 3.32, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.7, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.7, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.7, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 7.6, -8.5, -9.6, 1.2, -12, 16, 0, 52, 44.7, 53, 44, -17.2, 0.2, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.31, -1.45, -0.93, 2.33, -1.41, 0.55, 2.69, -1.45, 1, 0, 0, 0, 1, 0, 0.55, 3.31, -1.45, 1, 0, 0, 0, 1, 0, 1.83, 2.69, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.69, -1.45, 1, 0, 0, 0, 1, 0, -0.73, 2.69, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 7.8, -9.4, -10.7, 1.8, -12, 16, 0, 51.9, 45.3, 53.9, 42.6, -14.8, 0.1, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.3, -1.45, -0.97, 2.26, -1.4, 0.55, 2.68, -1.45, 1, 0.09, 0, -0.09, 1, 0, 0.55, 3.3, -1.45, 1, 0, 0, 0, 1, 0, 1.82, 2.79, -1.45, 1, 0, 0, 0, 1, 0, -0.72, 2.57, -1.45, 1, 0, 0, 0, 1, 0, -0.77, 2.62, -1.44, 1, 0, 0, 0, 1, 0 },
		{ 8, -8.4, -4.9, 1.3, -12, 16, 0, 45, 42.1, 63.2, 45, -13.9, 0.4, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.29, -1.45, -1.1, 2.36, -1.35, 0.55, 2.67, -1.45, 0.98, 0.21, 0, -0.21, 0.98, 0, 0.55, 3.29, -1.45, 1, 0, 0, 0, 1, 0, 1.8, 2.94, -1.45, 1, 0, 0, 0, 1, 0, -0.7, 2.4, -1.45, 1, 0, 0, 0, 1, 0, -0.9, 2.72, -1.39, 1, 0, 0, 0, 1, 0 },
		{ 8.2, -5.6, 4.6, -0.2, -12, 16, 0, 35.2, 36.6, 74.3, 49.2, -13.7, 6.5, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.29, -1.45, -1.29, 2.63, -1.3, 0.55, 2.67, -1.45, 0.96, 0.28, 0, -0.28, 0.96, 0, 0.55, 3.29, -1.45, 1, 0, 0, 0, 1, 0, 1.78, 3.03, -1.45, 1, 0, 0, 0, 1, 0, -0.68, 2.31, -1.45, 1, 0, 0, 0, 1, 0, -1.09, 2.99, -1.34, 1, 0, 0, 0, 1, 0 },
		{ 8.4, -5.8, 4.7, -0.1, -12, 16, 0, 34.8, 36.6, 74.8, 31.4, -7.7, 51.1, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.28, -1.45, -1.43, 2.86, -1.26, 0.55, 2.66, -1.45, 0.96, 0.27, 0, -0.27, 0.96, 0, 0.55, 3.28, -1.45, 1, 0, 0, 0, 1, 0, 1.78, 3.01, -1.45, 1, 0, 0, 0, 1, 0, -0.68, 2.31, -1.45, 1, 0, 0, 0, 1, 0, -1.23, 3.22, -1.3, 1, 0, 0, 0, 1, 0 },
		{ 8.6, -6, 4.1, 0, -12, 16, 0, 35.3, 37, 73.9, 27.9, -6.9, 57.5, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.27, -1.45, -1.44, 2.88, -1.24, 0.55, 2.66, -1.45, 0.98, 0.22, 0, -0.22, 0.98, 0, 0.55, 3.28, -1.45, 1, 0, 0, 0, 1, 0, 1.8, 2.93, -1.45, 1, 0, 0, 0, 1, 0, -0.7, 2.38, -1.45, 1, 0, 0, 0, 1, 0, -1.24, 3.24, -1.28, 1, 0, 0, 0, 1, 0 },
		{ 9, -6, 4.1, 0, -12, 16, 0, 35.2, 36.9, 73.7, 8.5, -20, 64.3, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.27, -1.45, -1.22, 2.64, -1.02, 0.55, 2.65, -1.45, 0.99, 0.14, 0, -0.14, 0.99, 0, 0.55, 3.27, -1.45, 1, 0, 0, 0, 1, 0, 1.82, 2.83, -1.45, 1, 0, 0, 0, 1, 0, -0.72, 2.47, -1.45, 1, 0, 0, 0, 1, 0, -1.02, 3, -1.06, 1, 0, 0, 0, 1, 0 },
		{ 9.3, -6, 4, 0, -12, 16, 0, 35.3, 37, 73.6, 0.4, -32.8, 59.8, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.27, -1.45, -1.06, 2.46, -0.86, 0.55, 2.65, -1.45, 0.98, 0.17, 0, -0.17, 0.98, 0, 0.55, 3.27, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.87, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.43, -1.45, 1, 0, 0, 0, 1, 0, -0.86, 2.83, -0.9, 1, 0, 0, 0, 1, 0 },
		{ 9.9, -6, 4, 0, -12, 16, 0, 35.6, 37, 74.1, 0, -34.1, 58.9, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.28, -1.45, -1.05, 2.45, -0.85, 0.55, 2.66, -1.45, 0.98, 0.21, 0, -0.21, 0.98, 0, 0.55, 3.28, -1.45, 1, 0, 0, 0, 1, 0, 1.8, 2.93, -1.45, 1, 0, 0, 0, 1, 0, -0.7, 2.4, -1.45, 1, 0, 0, 0, 1, 0, -0.85, 2.81, -0.89, 1, 0, 0, 0, 1, 0 },
		{ 10.4, -6, 4, 0, -12, 16, 0, 35.9, 37.1, 74.8, 0, -34.1, 58.9, 9.2, 0, 4, -23.7, 14.5, 15.9, 0, -4, -23.7, 7.8, 0, 0, 0.55, 3.3, -1.45, -1.05, 2.45, -0.85, 0.55, 2.68, -1.45, 0.98, 0.18, 0, -0.18, 0.98, 0, 0.55, 3.3, -1.45, 1, 0, 0, 0, 1, 0, 1.81, 2.91, -1.45, 1, 0, 0, 0, 1, 0, -0.71, 2.45, -1.45, 1, 0, 0, 0, 1, 0, -0.85, 2.81, -0.89, 1, 0, 0, 0, 1, 0 },
	} },
	fit = { every = 12, tools = { "measure_ribbon", "shoulder_plate" }, keys = {
		{ 0, -4.1, -7.3, -0.2, -2, 0, 0, -19.6, 32.5, 36.1, -27.9, -36.2, 79.1, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, 0, 1.8, 1.72, -0.1, -1.5, 1.95, -0.8, -2.21, 2.47, -0.44, 0.66, 0.62, 0.43, -0.75, 0.54, 0.38, -1.4, 2.3, -1.1, -0.63, 0, 0.78, 0, 1, 0 },
		{ 0.4, -4.1, -7.4, -0.2, -1.9, 0.2, 0, -19.8, 32.7, 36.5, -27.4, -34.6, 81.1, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, 0, 1.8, 1.72, -0.1, -1.5, 1.97, -0.82, -2.22, 2.47, -0.45, 0.66, 0.61, 0.45, -0.75, 0.53, 0.39, -1.4, 2.32, -1.12, -0.63, 0, 0.78, 0, 1, 0 },
		{ 0.6, -4.6, -8.1, -0.1, -0.9, 1.3, 0, -20.5, 33.6, 38.6, -23.2, -26.9, 92.9, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.02, 1.79, 1.73, -0.12, -1.5, 2.11, -0.93, -2.22, 2.5, -0.46, 0.65, 0.49, 0.58, -0.76, 0.42, 0.5, -1.4, 2.46, -1.23, -0.63, 0, 0.78, 0, 1, 0 },
		{ 0.8, -5.4, -9.8, -0.1, 0.5, 3, 0, -17, 28.9, 40.8, -13.8, -19.4, 105.5, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.05, 1.78, 1.75, -0.14, -1.5, 2.32, -1.11, -2.21, 2.54, -0.51, 0.67, 0.26, 0.7, -0.74, 0.23, 0.63, -1.4, 2.67, -1.41, -0.63, 0, 0.78, 0, 1, 0 },
		{ 1.1, -6.6, -17.8, -0.4, 2.5, 5.4, 0, 3, 23.1, 30.4, -2.9, -7.5, 123.6, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.09, 1.77, 1.76, -0.17, -1.5, 2.61, -1.36, -2.13, 2.6, -0.65, 0.75, -0.01, 0.67, -0.67, -0.01, 0.75, -1.4, 2.96, -1.66, -0.63, 0, 0.78, 0, 1, 0 },
		{ 1.3, -7, -20.3, -0.4, 3, 6, 0, 11.2, 23.3, 21.3, 2.8, -4, 127, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 1.9, -7, -21.1, -0.2, 3, 6, 4.5, 17.4, 23.4, 11.6, -2.9, -3.3, 126.2, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.62, -1.42, -2.11, 2.61, -0.69, 0.77, -0.01, 0.64, -0.64, -0.01, 0.77, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 2.4, -7, -21.3, -0.1, 3, 6, 0, 19, 23.4, 8.9, 0.9, -3.6, 129.7, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 2.5, -7, -21.3, -0.1, 3, 9.9, 0, 19.3, 23.4, 8.6, 0.9, -3.6, 129.8, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 2.6, -7, -21.3, -0.1, 3, 20.7, 0, 19.4, 23.4, 8.3, 0.9, -3.6, 129.8, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 2.7, -7, -21.3, -0.1, 3, 17.8, 0, 19.6, 23.4, 8, 0.8, -3.6, 129.8, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 2.9, -7, -21.3, -0.1, 3, -11.3, 0, 19.9, 23.4, 7.5, 0.8, -3.6, 129.9, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 3, -7, -21.3, -0.1, 3, -13, 0, 20, 23.4, 7.4, 0.8, -3.6, 129.9, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 3.1, -7, -21.3, -0.1, 3, -2.1, 0, 20.1, 23.4, 7.2, 0.8, -3.6, 129.9, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 3.2, -7, -21.3, -0.1, 3, 14.1, 0, 20.2, 23.4, 7, 0.8, -3.6, 129.9, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 3.3, -7, -21.3, -0.1, 3, 25, 0, 20.2, 23.4, 6.9, 0.7, -3.6, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 3.4, -7, -21.4, -0.1, 3, 23.3, 0, 20.3, 23.4, 6.8, 0.7, -3.5, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 3.6, -7, -21.4, -0.1, 3, -5.8, 0, 20.4, 23.4, 6.6, 0.7, -3.5, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 3.7, -7, -21.4, -0.1, 3, -13.9, 0, 20.5, 23.4, 6.5, 0.7, -3.5, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 3.9, -7, -21.4, -0.1, 3, 6, 0, 20.6, 23.4, 6.3, 0.7, -3.5, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 4.3, -6.9, -21.2, 0, 3, 6, 0, 20.4, 23.4, 6.3, -3.2, -3.8, 131.1, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.51, 2.67, -1.4, -2.12, 2.62, -0.68, 0.76, -0.04, 0.65, -0.65, -0.05, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 4.6, -7.2, -22.2, -0.6, 0.2, 7.3, 0, 15.9, 23.4, 17.5, -45.5, -3, 135.1, 11.2, 0, 5, -32.4, 21.2, 23.2, 0, -5, -32.4, 9.2, 0, -0.1, 1.77, 1.77, -0.18, -1.59, 2.42, -1.18, -2.25, 2.57, -0.51, 0.72, 0.14, 0.68, -0.69, 0.15, 0.71, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 4.8, -8.1, -23.1, -1.4, -3.2, 8.7, 0, 11.8, 23.4, 28.2, -60.2, -1.7, 126.3, 13.3, 0, 5, -36.5, 23.2, 25.4, 0, -5, -36.5, 11.1, 0, -0.1, 1.77, 1.77, -0.18, -1.64, 2.27, -1.04, -2.31, 2.56, -0.43, 0.71, 0.3, 0.64, -0.7, 0.3, 0.64, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 5, -9, -25.9, -2.8, -5.6, 9.8, 0, 15.3, 24, 29.8, -60.3, 7.1, 121.9, 14.7, 0, 5, -39.2, 24.5, 26.9, 0, -5, -39.2, 12.3, 0, -0.1, 1.77, 1.77, -0.18, -1.65, 2.25, -1.02, -2.29, 2.57, -0.43, 0.71, 0.33, 0.62, -0.7, 0.35, 0.62, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 5.2, -9.6, -28.3, -3.1, -6, 10, 0, 25.4, 24.7, 16.4, -60.3, 13.9, 120.7, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.65, 2.23, -1.02, -2.11, 2.63, -0.52, 0.76, 0.4, 0.52, -0.65, 0.49, 0.58, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 5.3, -9.8, -28.5, -2.9, -6, 10, 0, 28.3, 24.8, 11.3, -60.2, 12.2, 117.3, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.65, 2.19, -1.02, -1.97, 2.65, -0.59, 0.81, 0.48, 0.34, -0.59, 0.62, 0.52, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 5.4, -9.9, -28.4, -2.7, -6, 10, 0, 30, 24.7, 7.8, -60.1, 7.5, 111.9, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.64, 2.12, -1.02, -1.81, 2.66, -0.67, 0.82, 0.57, -0.04, -0.5, 0.75, 0.44, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 5.5, -10, -28, -2.3, -6, 10, 0, 30.5, 24.6, 5.6, -58.9, 1, 104.4, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.64, 2.04, -1.01, -1.64, 2.65, -0.75, 0.63, 0.51, -0.59, -0.38, 0.86, 0.33, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 5.6, -9.6, -25.1, -0.7, -6, 10, 0, 24.2, 23.8, 9.8, -55.5, -9.1, 99.1, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.63, 1.95, -1.01, -1.47, 2.61, -0.83, 0.28, 0.31, -0.91, -0.27, 0.93, 0.23, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 5.7, -10.4, -23.7, 0, -6, 10, 0, 20.1, 23.6, 13.7, -51, -14.6, 91.3, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.62, 1.85, -1.01, -1.32, 2.55, -0.9, 0.03, 0.15, -0.99, -0.17, 0.97, 0.15, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 5.8, -11, -24, 0, -6, 10, 0, 20.9, 23.7, 12.9, -44.5, -16, 79.4, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.62, 1.75, -1.01, -1.18, 2.48, -0.95, -0.12, 0.07, -0.99, -0.1, 0.99, 0.08, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 6, -11.5, -25.1, -0.3, -6, 10, 0, 25.9, 23.9, 6.4, -28.7, -17.5, 50.1, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.61, 1.57, -1, -1.01, 2.32, -1.01, -0.24, 0.01, -0.97, -0.01, 1, 0.01, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 6.3, -12, -25, -0.2, -6, 10, 0, 28.5, 24, 1.3, -11.4, -27.3, 12, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.6, 1.45, -1, -0.98, 2.2, -1.02, -0.26, 0, -0.97, 0, 1, 0, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 6.9, -11.8, -25.2, -0.3, -6, 10, -6, 29.2, 24, 0.6, -4.9, -25.8, 1.1, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.6, 1.45, -1, -0.98, 2.2, -1.02, -0.26, 0, -0.97, 0, 1, 0, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 7.4, -11.8, -25.2, -0.3, -6, 10, 0, 29.2, 24, 0.6, -4.4, -25.7, 0.3, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.6, 1.45, -1, -0.98, 2.2, -1.02, -0.26, 0, -0.97, 0, 1, 0, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 7.5, -9.9, -25.8, -0.9, -6, 10, 0, 29, 24, 2.7, -14.6, -14.8, 25.7, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.6, 1.53, -1, -0.99, 2.28, -1.02, -0.26, 0, -0.97, 0, 1, 0, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 7.6, -9.7, -25.2, -0.7, -6, 10, 0, 25.5, 23.8, 7.6, -38.3, -11.2, 70.3, 14.9, 0, 5, -39.6, 24.7, 27.2, 0, -5, -39.6, 12.5, 0, -0.1, 1.77, 1.77, -0.18, -1.62, 1.73, -1.01, -1.12, 2.47, -0.98, -0.17, 0.04, -0.98, -0.06, 1, 0.05, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 7.7, -9.2, -25.6, -1.4, -5.6, 9.8, 0, 21.7, 23.9, 15.9, -54.5, -7.4, 97.5, 14.7, 0, 5, -39.2, 24.5, 26.9, 0, -5, -39.2, 12.3, 0, -0.1, 1.77, 1.77, -0.18, -1.63, 1.97, -1.01, -1.45, 2.63, -0.84, 0.21, 0.28, -0.94, -0.26, 0.94, 0.22, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 7.8, -8.7, -26.5, -2.3, -4.6, 9.4, 0, 21.9, 24.1, 18.2, -60.2, 3.4, 114.7, 14.1, 0, 5, -38.1, 24, 26.3, 0, -5, -38.1, 11.8, 0, -0.1, 1.77, 1.77, -0.18, -1.65, 2.17, -1.02, -1.85, 2.67, -0.65, 0.83, 0.55, 0.09, -0.52, 0.71, 0.46, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 7.9, -8, -25.7, -2.3, -3.2, 8.7, 0, 19.6, 23.9, 20.5, -60.2, 5.4, 121.2, 13.3, 0, 5, -36.5, 23.2, 25.4, 0, -5, -36.5, 11.1, 0, -0.1, 1.77, 1.77, -0.18, -1.65, 2.25, -1.02, -2.19, 2.61, -0.49, 0.74, 0.36, 0.57, -0.67, 0.43, 0.6, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 8, -7.8, -23.3, -1.3, -1.5, 8, 0, 15.1, 23.5, 22.6, -60.1, -1.8, 126.3, 12.3, 0, 5, -34.5, 22.2, 24.3, 0, -5, -34.5, 10.2, 0, -0.1, 1.77, 1.77, -0.18, -1.64, 2.28, -1.05, -2.31, 2.56, -0.43, 0.71, 0.29, 0.64, -0.7, 0.29, 0.65, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 8.3, -7.1, -21.8, -0.5, 2.6, 6.2, 0, 17.2, 23.4, 13.8, -21, -2.9, 135, 9.5, 0, 5, -29, 19.6, 21.3, 0, -5, -29, 7.7, 0, -0.1, 1.77, 1.77, -0.18, -1.54, 2.58, -1.32, -2.17, 2.59, -0.61, 0.75, 0.02, 0.67, -0.67, 0.02, 0.75, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 8.5, -7, -21.5, -0.3, 3, 6, 0, 18.9, 23.4, 9.8, 0.2, -3.2, 130.2, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 9.1, -6.9, -21.3, -0.1, 3, 6, 0, 19.8, 23.4, 7.7, -2.4, -3.3, 127.7, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.64, -1.42, -2.11, 2.61, -0.69, 0.77, -0.02, 0.64, -0.64, -0.03, 0.77, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 9.3, -6.9, -21.4, -0.2, 3, 6, 0, 20.1, 23.4, 7.3, 0.6, -3.5, 129.9, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 9.5, -7, -21.3, -0.1, 9.1, 6, 0, 20.2, 23.4, 7, 0.7, -3.6, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 9.7, -7, -21.4, -0.1, -3.1, 6, 0, 20.3, 23.4, 6.7, 0.7, -3.5, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 9.8, -7, -21.4, -0.1, -3.1, 6, 0, 20.4, 23.4, 6.6, 0.7, -3.5, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 10, -7, -21.4, -0.1, 9.1, 6, 0, 20.5, 23.4, 6.4, 0.7, -3.5, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 10.2, -7, -21.4, -0.1, 3, 6, 0, 20.6, 23.4, 6.3, 0.7, -3.5, 130, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.69, -1.42, -2.11, 2.63, -0.69, 0.77, -0.05, 0.64, -0.64, -0.06, 0.76, -1.4, 3.04, -1.72, -0.63, 0, 0.78, 0, 1, 0 },
		{ 10.7, -6.9, -21, 0, 2.9, 5.9, 0, 20.2, 23.3, 6.2, -1.3, -4.3, 130.2, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.1, 1.77, 1.77, -0.18, -1.5, 2.67, -1.41, -2.12, 2.62, -0.68, 0.76, -0.04, 0.65, -0.65, -0.05, 0.76, -1.4, 3.02, -1.71, -0.63, 0, 0.78, 0, 1, 0 },
		{ 11, -6, -16.9, 0.7, 1.5, 4.2, 0, 11.1, 22.6, 13.1, -20.4, -13.6, 126.1, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.07, 1.78, 1.75, -0.16, -1.5, 2.47, -1.23, -2.17, 2.57, -0.57, 0.7, 0.11, 0.7, -0.71, 0.1, 0.7, -1.4, 2.82, -1.53, -0.63, 0, 0.78, 0, 1, 0 },
		{ 11.3, -5, -9.4, 0.6, -0.5, 1.8, 0, -11.6, 26.9, 32, -24.8, -25, 101.6, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, -0.03, 1.79, 1.74, -0.12, -1.5, 2.17, -0.99, -2.22, 2.52, -0.47, 0.65, 0.42, 0.63, -0.76, 0.36, 0.54, -1.4, 2.52, -1.29, -0.63, 0, 0.78, 0, 1, 0 },
		{ 11.6, -4.2, -7.4, -0.1, -1.9, 0.1, 0, -19.2, 32.6, 35.5, -27.8, -35, 81.4, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, 0, 1.8, 1.72, -0.1, -1.5, 1.97, -0.81, -2.22, 2.47, -0.45, 0.66, 0.61, 0.45, -0.75, 0.53, 0.39, -1.4, 2.32, -1.11, -0.63, 0, 0.78, 0, 1, 0 },
		{ 12, -4.1, -7.3, -0.2, -2, 0, 0, -19.6, 32.5, 36.1, -27.9, -36.2, 79.1, 9.2, 0, 5, -28.5, 19.3, 21, 0, -5, -28.5, 7.4, 0, 0, 1.8, 1.72, -0.1, -1.5, 1.95, -0.8, -2.21, 2.47, -0.44, 0.66, 0.62, 0.43, -0.75, 0.54, 0.38, -1.4, 2.3, -1.1, -0.63, 0, 0.78, 0, 1, 0 },
	} },
	aesir = { every = 12, tools = {  }, keys = {
		{ 0, -1.1, 0.1, -0.8, 0, 0, 0, 8.7, -14.3, 0.1, 14.8, -45.9, 59.7, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 0.6, -1.1, 0.7, -0.8, 0, 0, 0, 8.5, -15.5, 0.1, 15.7, -46.1, 58.6, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 0.8, -1.1, 0.9, -0.8, -4.9, -9.3, -1, 8.4, -15.9, 0.1, 16, -46.2, 58.3, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 1.1, -1.1, 1.2, -0.8, -17.6, -33.3, -3.7, 8.4, -16.4, 0.1, 16.4, -46.3, 57.7, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 1.4, -1.1, 1.4, -0.8, -19, -36, -4, 8.3, -17, 0.1, 16.8, -46.4, 57.3, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 3.9, -1.1, 1.8, -0.7, -19, -36, -4, 8.2, -18, 0.1, 17.5, -46.5, 56.4, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 4, -1, 1.8, -0.7, -19, -31.1, -4, 8.2, -17.8, 0.1, 17.4, -46.5, 56.5, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 4.1, -1, 1.7, -0.7, -19, -22, -4, 8.2, -17.7, 0.1, 17.4, -46.5, 56.6, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 4.2, -1, 1.7, -0.8, -19, -26.1, -4, 8.3, -17.6, 0.1, 17.3, -46.5, 56.7, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 4.4, -1, 1.6, -0.8, -19, -45.9, -4, 8.3, -17.3, 0.1, 17.1, -46.4, 57, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 4.5, -1, 1.5, -0.8, -19, -50, -4, 8.3, -17.2, 0.1, 17, -46.4, 57.1, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 4.6, -1, 1.4, -0.8, -19, -45.9, -4, 8.3, -17, 0.1, 16.8, -46.4, 57.3, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 4.8, -1, 1.3, -0.8, -19, -26.1, -4, 8.3, -16.6, 0.1, 16.6, -46.3, 57.6, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 4.9, -1, 1.2, -0.8, -19, -22, -4, 8.4, -16.5, 0.1, 16.5, -46.3, 57.7, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 5, -1, 1.1, -0.8, -19, -31.1, -4, 8.4, -16.3, 0.1, 16.3, -46.3, 57.9, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 5.1, -1, 1, -0.8, -19, -36, -4, 8.4, -16.1, 0.1, 16.2, -46.2, 58.1, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 9.4, -1.1, -1.8, -0.9, -18.5, -36, -4, 9.3, -10.8, 0.1, 11.9, -45.3, 63.1, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 9.5, -1.1, -1.7, -0.9, -12, -36, -4, 9.3, -10.9, 0.1, 11.9, -45.3, 63.1, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 9.6, -1.1, -1.7, -0.9, -10.7, -36, -4, 9.3, -10.9, 0.1, 12, -45.3, 63, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 9.9, -1.1, -1.6, -0.9, -27.3, -36, -4, 9.3, -11.1, 0.1, 12.1, -45.4, 62.8, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 10, -1.1, -1.6, -0.9, -26, -36, -4, 9.2, -11.2, 0.1, 12.2, -45.4, 62.7, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 10.1, -1.1, -1.5, -0.9, -19.5, -36, -4, 9.2, -11.3, 0.1, 12.3, -45.4, 62.7, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 11, -1.1, -0.9, -0.8, -19, -36, -4, 9, -12.4, 0.1, 13.3, -45.6, 61.5, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 11.2, -1.1, -0.7, -0.8, -14.1, -26.7, -3, 8.9, -12.8, 0.1, 13.6, -45.7, 61.2, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 11.5, -1.1, -0.4, -0.8, -1.4, -2.7, -0.3, 8.8, -13.3, 0.1, 14, -45.8, 60.7, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 11.8, -1.1, -0.1, -0.8, 0, 0, 0, 8.7, -13.9, 0.1, 14.5, -45.9, 60.1, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
		{ 12, -1.1, 0.1, -0.8, 0, 0, 0, 8.7, -14.3, 0.1, 14.8, -45.9, 59.7, 7.3, 0, 4, -19.7, 12.4, 13.6, 0, -4, -19.7, 6.1, 0, 0, 1.62, 2.24, -0.12, -0.62, 2.95, -1.15 },
	} },
	lift = { every = 7.2, tools = { "lift_ticket", "ticket_board" }, keys = {
		{ 0, -3, 0, 0, 0, 0, 0, 11.3, 12.4, 64.9, 28.3, -23.5, 28.8, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.2, 2.75, -1.1, -0.95, 2.55, -1.2, 1.2, 2.57, -1.1, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 0.3, -3, -0.1, 0, 0, 0, 0, 11.3, 12.4, 64.8, 28.3, -23.5, 28.8, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.2, 2.75, -1.1, -0.95, 2.55, -1.2, 1.2, 2.57, -1.1, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 0.4, -3, -0.1, 0, 0, 0, 0, 11, 15.1, 66.4, 28.3, -23.5, 28.8, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.15, 2.77, -1.11, -0.95, 2.55, -1.2, 1.15, 2.59, -1.11, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 0.5, -2.9, -0.1, 0, 0, 0, 0, 11.4, 22.1, 69.4, 28.4, -23.5, 28.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.01, 2.82, -1.14, -0.95, 2.55, -1.2, 1.01, 2.64, -1.14, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 0.7, -4, 5.1, 0.4, -1.4, 7.7, 0, 15.5, 37.3, 76.4, 40.6, -27, 11.9, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 0.57, 2.98, -1.25, -0.95, 2.55, -1.2, 0.57, 2.8, -1.25, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 0.9, -6.9, 10.3, 1.1, -3.6, 19.7, 0, 35.6, 47.6, 65.4, 50.1, -30.7, 1.1, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 0.07, 3.16, -1.36, -0.95, 2.55, -1.2, 0.07, 2.98, -1.36, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 1, -7.6, 11.4, 1.3, -4, 22, 0, 50, 50.4, 49.3, 51.3, -31.5, 0.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, -0.13, 3.23, -1.41, -0.95, 2.55, -1.2, -0.13, 3.05, -1.41, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 1.1, -8, 12, 1.4, -4, 22, 0, 63.9, 51.9, 29.9, 51.8, -32, 0.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, -0.27, 3.28, -1.44, -0.95, 2.55, -1.2, -0.27, 3.1, -1.44, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 1.3, -7.9, 11.8, 1.4, -4, 22, 0, 75.3, 52.4, 11.1, 51.7, -31.9, 0.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, -0.32, 3.3, -1.45, -0.95, 2.55, -1.2, -0.32, 3.12, -1.45, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 1.4, -7.8, 11.7, 1.3, -4, 22, 0, 77.1, 52.4, 7.8, 51.6, -31.8, 0.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, -0.32, 3.3, -1.45, -0.95, 2.55, -1.2, -0.42, 3.48, -1.95, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 1.6, -7.7, 11.5, 1.4, -3.6, 19.7, 0, 79.3, 52.4, 3.6, 51.5, -31.6, 0.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, -0.32, 3.3, -1.45, -0.95, 2.55, -1.2, -0.42, 3.48, -1.95, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 1.7, -7.1, 10.5, 1.3, -2.6, 14.3, 0, 79.4, 51.8, 1.9, 50.8, -30.9, 0.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, -0.28, 3.29, -1.46, -0.95, 2.55, -1.2, -0.38, 3.47, -1.96, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 1.9, -4.1, 5.6, 0.3, -0.4, 2.3, 0, 76, 47, 0.5, 47.3, -27.3, 0, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, -0.02, 3.25, -1.49, -0.95, 2.55, -1.2, -0.12, 3.43, -1.99, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 2.3, -2.3, -1, -0.2, -0.2, -0.6, 0, 66.1, 27.5, 7.6, 28.3, -22.8, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 0.7, 3.12, -1.58, -0.95, 2.55, -1.2, 0.6, 3.31, -2.08, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 2.4, -3.6, -2, -0.1, -0.7, -2.1, 0, 63.2, 24.5, 13.9, 22.8, -22.3, 37.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 0.81, 3.11, -1.59, -0.95, 2.55, -1.2, 0.71, 3.29, -2.09, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 2.7, -6.8, -4.1, 0, -2, -6, 0, 57.9, 25.2, 28.2, 14, -21.3, 53.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 0.85, 3.1, -1.6, -0.95, 2.55, -1.2, 0.75, 3.28, -2.1, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 3.9, -5.8, -2.7, 0, -1.3, -3.9, 0, 57, 23.9, 27.7, 17.8, -22.1, 47.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 0.85, 3.1, -1.6, -0.95, 2.55, -1.2, 0.75, 3.28, -2.1, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 4, -4.7, -1.6, 0.1, -0.7, -2.1, 0, 57.3, 22.9, 25.4, 21.5, -22.7, 41.1, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 0.85, 3.1, -1.6, -0.95, 2.55, -1.2, 0.75, 3.28, -2.1, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 4.1, -3.4, -1.4, 0.1, -0.2, -0.6, 0, 55.1, 21.7, 30.6, 24.2, -22.7, 35.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 0.88, 3.16, -1.58, -0.95, 2.55, -1.2, 0.88, 2.98, -1.58, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 4.3, -2.7, -1.2, 0, 0, 0, 0, 46.2, 16.1, 68.5, 26.2, -22.7, 31.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.07, 3.53, -1.44, -0.95, 2.55, -1.2, 1.07, 3.35, -1.44, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 4.5, -3, -0.3, 0, 7, -5.6, 0, 57.6, 6.8, 85, 27.8, -23.4, 29.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.29, 3.98, -1.28, -0.95, 2.55, -1.2, 1.29, 3.8, -1.28, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 4.6, -3, 0, 0, 13, -10.4, 0, 65.7, 2.9, 84.3, 28.3, -23.5, 29, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.37, 4.14, -1.22, -0.95, 2.55, -1.2, 1.37, 3.96, -1.22, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 4.7, -3, 0, 0, 17.9, -14.3, 0, 69.3, 1.3, 83, 28.4, -23.6, 28.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.4, 4.2, -1.2, -0.95, 2.55, -1.2, 1.4, 4.02, -1.2, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 5.6, -3, 0, 0, 20, -16, 0, 69.4, 1.3, 82.9, 28.4, -23.5, 28.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.4, 4.2, -1.2, -0.95, 2.55, -1.2, 1.4, 4.02, -1.2, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 5.8, -3, 0, 0, 13, -10.4, 0, 69.4, 1.3, 82.9, 28.4, -23.5, 28.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.4, 4.2, -1.2, -0.95, 2.55, -1.2, 1.4, 4.02, -1.2, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 5.9, -3, -0.1, 0, 7, -5.6, 0, 66.5, 1.7, 84.8, 28.3, -23.5, 28.8, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.39, 4.16, -1.2, -0.95, 2.55, -1.2, 1.39, 3.98, -1.2, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 6.1, -2.9, -0.3, 0, 0, 0, 0, 47.8, 4, 94.7, 27.9, -23.3, 29.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.36, 3.89, -1.18, -0.95, 2.55, -1.2, 1.36, 3.71, -1.18, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 6.5, -3.1, 0, 0, 0, 0, 0, 10.9, 9.9, 85.9, 28.4, -23.6, 28.8, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.24, 3.06, -1.12, -0.95, 2.55, -1.2, 1.24, 2.88, -1.12, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 6.7, -3.1, 0.2, 0, 0, 0, 0, 10.1, 11.9, 69.1, 28.8, -23.7, 28.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.21, 2.79, -1.1, -0.95, 2.55, -1.2, 1.21, 2.61, -1.1, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 7, -3, 0, 0, 0, 0, 0, 11.2, 12.4, 64.9, 28.4, -23.5, 28.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.2, 2.75, -1.1, -0.95, 2.55, -1.2, 1.2, 2.57, -1.1, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
		{ 7.2, -3, 0, 0, 0, 0, 0, 11.3, 12.4, 64.9, 28.4, -23.5, 28.8, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.2, 2.75, -1.1, -0.95, 2.55, -1.2, 1.2, 2.57, -1.1, 1, 0, 0, 0, 1, 0, -0.95, 2.57, -1.32, 0.99, 0, 0.14, 0.02, 0.99, -0.14 },
	} },
	wash = { every = 6.75, tools = { "scrub_brush", "suds_pail" }, keys = {
		{ 0, -8.6, -6.3, 4.9, -14, 16, 0, 38.3, 86.9, 59.2, 37.8, -31.4, 0.1, 4.2, 0, 6, -37.5, 33.4, 35.7, 0, -5, -37.5, 1.8, 0, 0, -0.34, 3.03, -0.7, -0.76, 2.07, -1.19, -0.54, 2.57, -0.93, 0.93, -0.33, -0.17, 0.37, 0.83, 0.42, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 0.1, -11.4, -7, 5, -12.8, 16, 0, 40.2, 87.2, 56.3, 40.7, -28.3, 0.3, 2.6, 0, 6, -36.7, 34, 36, 0, -5, -40, 4, 0, -0.03, -0.35, 2.98, -0.77, -0.77, 2.04, -1.29, -0.55, 2.53, -1.02, 0.93, -0.32, -0.17, 0.36, 0.82, 0.45, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 0.2, -17.6, -8.2, 5.1, -10.1, 16, 0, 45.9, 87.1, 47.8, 47.6, -22.5, 0.5, -0.9, 0, 6, -34.3, 35.2, 36.3, 0, -5, -44.6, 8.3, 0, -0.1, -0.4, 2.88, -0.93, -0.8, 1.97, -1.52, -0.59, 2.45, -1.21, 0.94, -0.29, -0.19, 0.35, 0.79, 0.51, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 0.3, -17.1, -8.2, 5, -10.3, 16, 0, 45.7, 87.2, 47.9, 47.1, -22.8, 0.1, -0.6, 0, 6, -34.5, 35.1, 36.3, 0, -5, -44.3, 8, 0, -0.09, -0.4, 2.89, -0.92, -0.8, 1.98, -1.5, -0.59, 2.45, -1.2, 0.94, -0.29, -0.19, 0.35, 0.79, 0.5, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 0.6, -2.5, -4.6, 4.1, -16.9, 16, 0, 35.4, 85.5, 64.1, 31.7, -39.8, 0, 7.6, 0, 6, -39.1, 31.5, 34.2, 0, -5, -30.3, -3.8, 0, 0.07, -0.29, 3.12, -0.56, -0.73, 2.14, -0.95, -0.5, 2.65, -0.75, 0.93, -0.35, -0.14, 0.38, 0.86, 0.34, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 0.7, -0.5, -3.9, 3.8, -18, 16, 0, 34.8, 84.8, 65.3, 29.9, -43.1, 0, 8.7, 0, 6, -39.5, 30.8, 33.3, 0, -5, -27.2, -6.1, 0, 0.1, -0.28, 3.15, -0.51, -0.72, 2.16, -0.88, -0.49, 2.68, -0.69, 0.92, -0.36, -0.13, 0.38, 0.87, 0.32, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 0.8, -1.7, -4.3, 4, -17.3, 16, 0, 35.1, 85.3, 64.8, 30.9, -41.1, 0.2, 8, 0, 6, -39.3, 31.3, 33.9, 0, -5, -29.2, -4.7, 0, 0.08, -0.29, 3.14, -0.54, -0.72, 2.14, -0.92, -0.5, 2.66, -0.72, 0.92, -0.36, -0.14, 0.38, 0.86, 0.33, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 1.1, -16.4, -8, 5.1, -10.7, 16, 0, 44.6, 87.2, 49.6, 46.2, -23.6, 0.4, -0.2, 0, 6, -34.8, 35, 36.3, 0, -5, -43.8, 7.5, 0, -0.08, -0.39, 2.9, -0.9, -0.79, 1.99, -1.47, -0.58, 2.46, -1.17, 0.94, -0.3, -0.19, 0.35, 0.79, 0.5, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 1.2, -17.9, -8.3, 5, -10, 16, 0, 46.5, 87.1, 46.8, 48, -22.2, 0.2, -1.1, 0, 6, -34.2, 35.3, 36.3, 0, -5, -44.8, 8.5, 0, -0.1, -0.4, 2.88, -0.94, -0.8, 1.97, -1.53, -0.59, 2.44, -1.22, 0.94, -0.29, -0.19, 0.35, 0.79, 0.51, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 1.3, -15.4, -7.9, 5, -11.1, 16, 0, 44, 87.3, 50.4, 45.1, -24.3, 0, 0.4, 0, 6, -35.2, 34.8, 36.3, 0, -5, -43.1, 6.8, 0, -0.07, -0.38, 2.92, -0.87, -0.79, 2, -1.43, -0.58, 2.48, -1.14, 0.94, -0.3, -0.18, 0.35, 0.8, 0.49, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 1.5, -4.6, -5.3, 4.4, -15.9, 16, 0, 36.3, 86.2, 62.7, 33.7, -36.7, 0, 6.4, 0, 6, -38.6, 32.2, 34.9, 0, -5, -33.1, -1.7, 0, 0.05, -0.31, 3.09, -0.61, -0.74, 2.11, -1.03, -0.51, 2.62, -0.81, 0.93, -0.34, -0.15, 0.37, 0.85, 0.37, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 1.6, -1.1, -4.1, 3.9, -17.7, 16, 0, 35, 85.1, 65, 30.4, -42, 0, 8.3, 0, 6, -39.4, 31, 33.6, 0, -5, -28.2, -5.4, 0, 0.09, -0.28, 3.15, -0.53, -0.72, 2.15, -0.9, -0.49, 2.67, -0.71, 0.92, -0.36, -0.13, 0.38, 0.87, 0.32, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 1.7, -0.7, -4, 3.8, -17.9, 16, 0, 34.8, 84.9, 65.2, 30, -42.7, 0.1, 8.6, 0, 6, -39.4, 30.9, 33.4, 0, -5, -27.5, -5.9, 0, 0.1, -0.28, 3.15, -0.52, -0.72, 2.15, -0.89, -0.49, 2.68, -0.69, 0.92, -0.36, -0.13, 0.38, 0.87, 0.32, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 1.8, -3.5, -4.9, 4.4, -16.5, 16, 0, 35.6, 85.8, 63.8, 32.5, -38.4, 0.3, 7, 0, 6, -38.9, 31.9, 34.5, 0, -5, -31.7, -2.8, 0, 0.06, -0.3, 3.11, -0.58, -0.73, 2.13, -0.99, -0.51, 2.64, -0.78, 0.93, -0.35, -0.15, 0.38, 0.85, 0.36, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 2, -14.3, -7.5, 5.1, -11.5, 16, 0, 42.5, 87.3, 52.8, 43.7, -25.5, 0.5, 1, 0, 6, -35.7, 34.6, 36.2, 0, -5, -42.3, 6, 0, -0.06, -0.38, 2.94, -0.84, -0.78, 2.01, -1.39, -0.57, 2.49, -1.11, 0.93, -0.31, -0.18, 0.35, 0.8, 0.48, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 2.1, -17.6, -8.2, 5.1, -10.1, 16, 0, 46.1, 87.1, 47.5, 47.7, -22.4, 0.4, -0.9, 0, 6, -34.3, 35.2, 36.3, 0, -5, -44.6, 8.3, 0, -0.1, -0.4, 2.88, -0.93, -0.8, 1.97, -1.52, -0.59, 2.45, -1.21, 0.94, -0.29, -0.19, 0.35, 0.79, 0.51, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 2.2, -17.1, -8.2, 5, -10.3, 16, 0, 45.7, 87.2, 47.9, 47.1, -22.8, 0.1, -0.6, 0, 6, -34.5, 35.1, 36.3, 0, -5, -44.3, 8, 0, -0.09, -0.4, 2.89, -0.92, -0.8, 1.98, -1.5, -0.59, 2.45, -1.2, 0.94, -0.29, -0.19, 0.35, 0.79, 0.5, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 2.5, -2.5, -4.6, 4.1, -16.9, 16, 0, 35.4, 85.5, 64.1, 31.7, -39.8, 0, 7.6, 0, 6, -39.1, 31.5, 34.2, 0, -5, -30.3, -3.8, 0, 0.07, -0.29, 3.12, -0.56, -0.73, 2.14, -0.95, -0.5, 2.65, -0.75, 0.93, -0.35, -0.14, 0.38, 0.86, 0.34, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 2.6, -0.5, -3.9, 3.8, -18, 16, 0, 34.8, 84.8, 65.3, 29.9, -43.1, 0, 8.7, 0, 6, -39.5, 30.8, 33.3, 0, -5, -27.2, -6.1, 0, 0.1, -0.28, 3.15, -0.51, -0.72, 2.16, -0.88, -0.49, 2.68, -0.69, 0.92, -0.36, -0.13, 0.38, 0.87, 0.32, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 2.7, -1.7, -4.3, 4, -17.3, 16, 0, 35.1, 85.3, 64.8, 30.9, -41.1, 0.2, 8, 0, 6, -39.3, 31.3, 33.9, 0, -5, -29.2, -4.7, 0, 0.08, -0.29, 3.14, -0.54, -0.72, 2.14, -0.92, -0.5, 2.66, -0.72, 0.92, -0.36, -0.14, 0.38, 0.86, 0.33, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 3, -16.4, -8, 5.1, -10.7, 16, 0, 44.6, 87.2, 49.6, 46.2, -23.6, 0.4, -0.2, 0, 6, -34.8, 35, 36.3, 0, -5, -43.8, 7.5, 0, -0.08, -0.39, 2.9, -0.9, -0.79, 1.99, -1.47, -0.58, 2.46, -1.17, 0.94, -0.3, -0.19, 0.35, 0.79, 0.5, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 3.1, -17.9, -8.3, 5, -10, 16, 0, 46.5, 87.1, 46.8, 48, -22.2, 0.2, -1.1, 0, 6, -34.2, 35.3, 36.3, 0, -5, -44.8, 8.5, 0, -0.1, -0.4, 2.88, -0.94, -0.8, 1.97, -1.53, -0.59, 2.44, -1.22, 0.94, -0.29, -0.19, 0.35, 0.79, 0.51, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 3.2, -15.4, -7.9, 5, -11.1, 16, 0, 44, 87.3, 50.4, 45.1, -24.3, 0, 0.4, 0, 6, -35.2, 34.8, 36.3, 0, -5, -43.1, 6.8, 0, -0.07, -0.38, 2.92, -0.87, -0.79, 2, -1.43, -0.58, 2.48, -1.14, 0.94, -0.3, -0.18, 0.35, 0.8, 0.49, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 3.4, -4.6, -5.3, 4.4, -15.9, 16, 0, 36.3, 86.2, 62.7, 33.7, -36.7, 0, 6.4, 0, 6, -38.6, 32.2, 34.9, 0, -5, -33.1, -1.7, 0, 0.05, -0.31, 3.09, -0.61, -0.74, 2.11, -1.03, -0.51, 2.62, -0.81, 0.93, -0.34, -0.15, 0.37, 0.85, 0.37, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 3.5, -1.1, -4.1, 3.9, -17.7, 16, 0, 35, 85.1, 65, 30.4, -42, 0, 8.3, 0, 6, -39.4, 31, 33.6, 0, -5, -28.2, -5.4, 0, 0.09, -0.28, 3.15, -0.53, -0.72, 2.15, -0.9, -0.49, 2.67, -0.71, 0.92, -0.36, -0.13, 0.38, 0.87, 0.32, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 3.6, -0.7, -4, 3.8, -17.9, 16, 0, 34.8, 84.9, 65.2, 30, -42.7, 0.1, 8.6, 0, 6, -39.4, 30.9, 33.4, 0, -5, -27.5, -5.9, 0, 0.1, -0.28, 3.15, -0.52, -0.72, 2.15, -0.89, -0.49, 2.68, -0.69, 0.92, -0.36, -0.13, 0.38, 0.87, 0.32, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 3.7, -3.5, -4.9, 4.4, -16.5, 16, 0, 35.6, 85.8, 63.8, 32.5, -38.4, 0.3, 7, 0, 6, -38.9, 31.9, 34.5, 0, -5, -31.7, -2.8, 0, 0.06, -0.3, 3.11, -0.58, -0.73, 2.13, -0.99, -0.51, 2.64, -0.78, 0.93, -0.35, -0.15, 0.38, 0.85, 0.36, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 3.9, -14.3, -7.5, 5.1, -11.5, 16, 0, 42.5, 87.3, 52.8, 43.7, -25.5, 0.5, 1, 0, 6, -35.7, 34.6, 36.2, 0, -5, -42.3, 6, 0, -0.06, -0.38, 2.94, -0.84, -0.78, 2.01, -1.39, -0.57, 2.49, -1.11, 0.93, -0.31, -0.18, 0.35, 0.8, 0.48, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 4, -17.6, -8.2, 5.1, -10.1, 16, 0, 46.1, 87.1, 47.5, 47.7, -22.4, 0.4, -0.9, 0, 6, -34.3, 35.2, 36.3, 0, -5, -44.6, 8.3, 0, -0.1, -0.4, 2.88, -0.93, -0.8, 1.97, -1.52, -0.59, 2.45, -1.21, 0.94, -0.29, -0.19, 0.35, 0.79, 0.51, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 4.1, -17.1, -8.2, 5, -10.3, 16, 0, 45.7, 87.2, 47.9, 47.1, -22.8, 0.1, -0.6, 0, 6, -34.5, 35.1, 36.3, 0, -5, -44.3, 8, 0, -0.09, -0.4, 2.89, -0.92, -0.8, 1.98, -1.5, -0.59, 2.45, -1.2, 0.94, -0.29, -0.19, 0.35, 0.79, 0.5, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 4.4, -2.5, -4.6, 4.1, -16.9, 16, 0, 35.4, 85.5, 64.1, 31.7, -39.8, 0, 7.6, 0, 6, -39.1, 31.5, 34.2, 0, -5, -30.3, -3.8, 0, 0.07, -0.29, 3.12, -0.56, -0.73, 2.14, -0.95, -0.5, 2.65, -0.75, 0.93, -0.35, -0.14, 0.38, 0.86, 0.34, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 4.5, -0.5, -3.9, 3.8, -18, 16, 0, 34.8, 84.8, 65.3, 29.9, -43.1, 0, 8.7, 0, 6, -39.5, 30.8, 33.3, 0, -5, -27.2, -6.1, 0, 0.1, -0.28, 3.15, -0.51, -0.72, 2.16, -0.88, -0.49, 2.68, -0.69, 0.92, -0.36, -0.13, 0.38, 0.87, 0.32, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 4.6, -3.4, -4.8, 4.3, -16.5, 16, 0, 35.6, 85.8, 63.9, 32.4, -38.5, 0.3, 7.1, 0, 6, -38.9, 31.8, 34.5, 0, -5, -31.5, -2.9, 0, 0.06, -0.3, 3.11, -0.58, -0.73, 2.13, -0.99, -0.51, 2.64, -0.77, 0.93, -0.35, -0.14, 0.38, 0.86, 0.36, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 4.7, -7.9, -6.1, 4.9, -14.3, 16, 0, 37.7, 86.8, 60.2, 36.9, -32.3, 0.4, 4.6, 0, 6, -37.8, 33.2, 35.6, 0, -5, -36.8, 1.3, 0, 0.01, -0.33, 3.04, -0.69, -0.75, 2.08, -1.16, -0.53, 2.58, -0.91, 0.93, -0.33, -0.16, 0.37, 0.83, 0.41, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 5.1, -7.4, -7.3, 5.3, -18, 19.9, 0, 40.5, 86.1, 56.1, 37.3, -30.4, 0.1, 4.2, 0, 6, -37.5, 33.4, 35.7, 0, -5, -37.5, 1.8, 0, 0, -0.35, 3.04, -0.71, -0.76, 2.08, -1.19, -0.55, 2.58, -0.94, 0.93, -0.33, -0.16, 0.36, 0.83, 0.42, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 5.3, -6.1, -8.2, 5.7, -21.8, 22.5, 0, 42.9, 85.4, 52.5, 36.7, -29.3, 0.1, 4.2, 0, 6, -37.5, 33.4, 35.7, 0, -5, -37.5, 1.8, 0, 0, -0.36, 3.05, -0.73, -0.77, 2.08, -1.2, -0.55, 2.59, -0.95, 0.93, -0.32, -0.16, 0.36, 0.84, 0.41, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 5.9, -6, -8.3, 5.7, -22, 8.2, 0, 43.1, 85.4, 52.2, 36.6, -29.2, 0.1, 4.2, 0, 6, -37.5, 33.4, 35.7, 0, -5, -37.5, 1.8, 0, 0, -0.36, 3.05, -0.73, -0.77, 2.08, -1.2, -0.56, 2.59, -0.95, 0.93, -0.32, -0.16, 0.36, 0.84, 0.41, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 6.2, -6.1, -8.2, 5.7, -21.8, 11.7, 0, 43, 85.4, 52.4, 36.7, -29.3, 0.1, 4.2, 0, 6, -37.5, 33.4, 35.7, 0, -5, -37.5, 1.8, 0, 0, -0.36, 3.05, -0.73, -0.77, 2.08, -1.2, -0.55, 2.59, -0.95, 0.93, -0.32, -0.16, 0.36, 0.84, 0.41, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 6.5, -8.1, -6.8, 5, -15.7, 17, 0, 39.3, 86.6, 57.7, 37.5, -31, 0.1, 4.2, 0, 6, -37.5, 33.4, 35.7, 0, -5, -37.5, 1.8, 0, 0, -0.34, 3.03, -0.71, -0.76, 2.07, -1.19, -0.54, 2.57, -0.94, 0.93, -0.33, -0.16, 0.37, 0.83, 0.42, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
		{ 6.8, -8.6, -6.4, 4.9, -14, 16, 0, 38.3, 86.9, 59.2, 37.8, -31.4, 0.1, 4.2, 0, 6, -37.5, 33.4, 35.7, 0, -5, -37.5, 1.8, 0, 0, -0.34, 3.03, -0.7, -0.76, 2.07, -1.19, -0.54, 2.57, -0.93, 0.93, -0.33, -0.17, 0.37, 0.83, 0.42, 1.75, 0, -0.5, 1, 0, 0, 0, 1, 0 },
	} },
	bell = { every = 9, tools = { "hand_bell" }, keys = {
		{ 0, -2, -0.1, 0.1, 0, -4, 0, 18.9, -7.2, 43.2, 6.9, 3.2, 19.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -1.6, 2.2, -0.45, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
		{ 0.2, -1.9, -0.3, 0, 0.2, -3.6, 0, 17.7, -6.5, 47.9, 6.9, 3.4, 19.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.69, 2.64, -0.96, -1.6, 2.2, -0.45, 1.69, 2.64, -0.96, 1, 0, 0, 0, 1, 0.01 },
		{ 0.4, -1.9, -2, 0, 1.3, -0.8, 0, 16.6, -2.2, 67.8, 4.3, 5.4, 22.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.65, 2.92, -1.03, -1.6, 2.2, -0.45, 1.65, 2.92, -1.03, 1, 0, 0, 0, 1, 0.07 },
		{ 0.7, -2, -4.9, 0, 3.4, 4.4, 0, 33.7, 4.9, 80.1, 0.7, 9.2, 26, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.57, 3.44, -1.16, -1.6, 2.2, -0.45, 1.57, 3.44, -1.16, 1, 0, 0, 0, 0.98, 0.18 },
		{ 0.8, -2, -5.6, 0, 3.8, 5.6, 0, 39.9, 6.3, 78.8, -0.1, 10.2, 26.9, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.56, 3.56, -1.19, -1.6, 2.2, -0.45, 1.56, 3.56, -1.19, 1, 0, 0, 0, 0.98, 0.2 },
		{ 0.9, -2, -5.9, 0, 4, 6, 0, 42.5, 6.8, 77.7, -0.5, 10.7, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.55, 3.6, -1.2, -1.6, 2.2, -0.45, 1.55, 3.6, -1.2, 1, 0, 0, 0, 0.98, 0.21 },
		{ 1, -2, -6, 0, 4, 6, 0, 43.8, 5.6, 76.4, -0.6, 10.7, 27.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.58, 3.61, -1.2, -1.6, 2.2, -0.45, 1.58, 3.61, -1.2, 1, 0.1, 0, -0.1, 0.97, 0.21 },
		{ 1.1, -2, -5.9, 0, 4, 6, 0, 48.6, 1, 71.6, -0.5, 10.6, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.68, 3.65, -1.2, -1.6, 2.2, -0.45, 1.68, 3.65, -1.2, 0.9, 0.44, 0, -0.43, 0.88, 0.21 },
		{ 1.2, -2, -5.9, 0, 4, 6, 0, 51.2, -1.1, 68.5, -0.5, 10.6, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.73, 3.67, -1.2, -1.6, 2.2, -0.45, 1.73, 3.67, -1.2, 0.81, 0.59, 0, -0.57, 0.79, 0.21 },
		{ 1.3, -1.9, -6.1, 0, 4, 6, 0, 46.3, 3.6, 73.6, -0.8, 11, 27.6, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.62, 3.63, -1.2, -1.6, 2.2, -0.45, 1.63, 3.63, -1.2, 0.97, 0.26, 0, -0.25, 0.94, 0.21 },
		{ 1.4, -1.9, -6.1, 0, 4, 6, 0, 42.1, 10.4, 80.5, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.48, 3.63, -1.2, -1.6, 2.2, -0.45, 1.47, 3.63, -1.2, 0.97, -0.26, 0, 0.25, 0.94, 0.21 },
		{ 1.5, -1.9, -6.1, 0, 4, 6, 0, 41.7, 15.8, 84.9, -0.8, 10.9, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.36, 3.68, -1.2, -1.6, 2.2, -0.45, 1.36, 3.68, -1.2, 0.79, -0.62, 0, 0.6, 0.77, 0.21 },
		{ 1.6, -2, -6, 0, 4, 6, 0, 41.7, 17, 85.9, -0.7, 10.8, 27.6, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.33, 3.69, -1.2, -1.6, 2.2, -0.45, 1.33, 3.69, -1.2, 0.73, -0.69, 0, 0.67, 0.71, 0.21 },
		{ 1.7, -2, -6, 0, 4, 6, 0, 41.6, 13.5, 83.7, -0.6, 10.8, 27.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.41, 3.66, -1.2, -1.6, 2.2, -0.45, 1.41, 3.66, -1.2, 0.88, -0.47, 0, 0.46, 0.86, 0.21 },
		{ 1.8, -2, -5.9, 0, 4, 6, 0, 42.5, 6.9, 77.8, -0.5, 10.7, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.55, 3.6, -1.2, -1.6, 2.2, -0.45, 1.55, 3.6, -1.2, 1, 0, 0, 0, 0.98, 0.21 },
		{ 1.9, -2.1, -5.8, -0.1, 4, 6, 0, 49.1, 0.5, 71.2, -0.4, 10.5, 27.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.69, 3.66, -1.2, -1.6, 2.2, -0.45, 1.69, 3.66, -1.2, 0.88, 0.47, 0, -0.46, 0.86, 0.21 },
		{ 2, -2, -5.9, 0, 4, 6, 0, 53.2, -2.7, 66.3, -0.5, 10.6, 27.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.77, 3.69, -1.2, -1.6, 2.2, -0.45, 1.77, 3.69, -1.2, 0.73, 0.69, 0, -0.67, 0.71, 0.21 },
		{ 2.1, -2, -6, 0, 4, 6, 0, 52, -1.5, 67.4, -0.7, 10.8, 27.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.74, 3.68, -1.2, -1.6, 2.2, -0.45, 1.74, 3.68, -1.2, 0.79, 0.62, 0, -0.6, 0.77, 0.21 },
		{ 2.2, -1.9, -6.1, 0, 4, 6, 0, 46.3, 3.6, 73.5, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.62, 3.63, -1.2, -1.6, 2.2, -0.45, 1.63, 3.63, -1.2, 0.97, 0.26, 0, -0.25, 0.94, 0.21 },
		{ 2.3, -1.9, -6.1, 0, 4, 6, 0, 42.1, 10.4, 80.4, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.48, 3.63, -1.2, -1.6, 2.2, -0.45, 1.47, 3.63, -1.2, 0.97, -0.26, 0, 0.25, 0.94, 0.21 },
		{ 2.4, -1.9, -6.1, 0, 4, 6, 0, 41.7, 15.8, 84.9, -0.8, 10.9, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.36, 3.68, -1.2, -1.6, 2.2, -0.45, 1.36, 3.68, -1.2, 0.79, -0.62, 0, 0.6, 0.77, 0.21 },
		{ 2.5, -2, -6, 0, 4, 6, 0, 41.7, 17, 85.9, -0.7, 10.8, 27.6, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.33, 3.69, -1.2, -1.6, 2.2, -0.45, 1.33, 3.69, -1.2, 0.73, -0.69, 0, 0.67, 0.71, 0.21 },
		{ 2.6, -2, -6, 0, 4, 6, 0, 41.6, 13.5, 83.7, -0.6, 10.8, 27.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.41, 3.66, -1.2, -1.6, 2.2, -0.45, 1.41, 3.66, -1.2, 0.88, -0.47, 0, 0.46, 0.86, 0.21 },
		{ 2.7, -2, -5.9, 0, 4, 6, 0, 42.5, 6.9, 77.8, -0.5, 10.7, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.55, 3.6, -1.2, -1.6, 2.2, -0.45, 1.55, 3.6, -1.2, 1, 0, 0, 0, 0.98, 0.21 },
		{ 2.8, -2.1, -5.8, -0.1, 4, 6, 0, 49.1, 0.5, 71.2, -0.4, 10.5, 27.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.69, 3.66, -1.2, -1.6, 2.2, -0.45, 1.69, 3.66, -1.2, 0.88, 0.47, 0, -0.46, 0.86, 0.21 },
		{ 2.9, -2, -5.9, 0, 4, 6, 0, 53.2, -2.7, 66.3, -0.5, 10.6, 27.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.77, 3.69, -1.2, -1.6, 2.2, -0.45, 1.77, 3.69, -1.2, 0.73, 0.69, 0, -0.67, 0.71, 0.21 },
		{ 3, -2, -6, 0, 4, 6, 0, 52, -1.5, 67.4, -0.7, 10.8, 27.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.74, 3.68, -1.2, -1.6, 2.2, -0.45, 1.74, 3.68, -1.2, 0.79, 0.62, 0, -0.6, 0.77, 0.21 },
		{ 3.1, -1.9, -6.1, 0, 4, 6, 0, 46.3, 3.6, 73.5, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.62, 3.63, -1.2, -1.6, 2.2, -0.45, 1.63, 3.63, -1.2, 0.97, 0.26, 0, -0.25, 0.94, 0.21 },
		{ 3.2, -1.9, -6.1, 0, 4, 6, 0, 42.1, 10.4, 80.4, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.48, 3.63, -1.2, -1.6, 2.2, -0.45, 1.47, 3.63, -1.2, 0.97, -0.26, 0, 0.25, 0.94, 0.21 },
		{ 3.3, -1.9, -6.1, 0, 4, 6, 0, 41.7, 15.8, 84.9, -0.8, 10.9, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.36, 3.68, -1.2, -1.6, 2.2, -0.45, 1.36, 3.68, -1.2, 0.79, -0.62, 0, 0.6, 0.77, 0.21 },
		{ 3.4, -2, -6, 0, 4, 6, 0, 41.7, 17, 85.9, -0.7, 10.8, 27.6, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.33, 3.69, -1.2, -1.6, 2.2, -0.45, 1.33, 3.69, -1.2, 0.73, -0.69, 0, 0.67, 0.71, 0.21 },
		{ 3.5, -2, -6, 0, 4, 6, 0, 41.6, 13.5, 83.7, -0.6, 10.8, 27.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.41, 3.66, -1.2, -1.6, 2.2, -0.45, 1.41, 3.66, -1.2, 0.88, -0.47, 0, 0.46, 0.86, 0.21 },
		{ 3.6, -2, -5.9, 0, 4, 6, 0, 42.5, 6.9, 77.8, -0.5, 10.7, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.55, 3.6, -1.2, -1.6, 2.2, -0.45, 1.55, 3.6, -1.2, 1, 0, 0, 0, 0.98, 0.21 },
		{ 3.7, -2.1, -5.8, -0.1, 4, 6, 0, 49.1, 0.5, 71.2, -0.4, 10.5, 27.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.69, 3.66, -1.2, -1.6, 2.2, -0.45, 1.69, 3.66, -1.2, 0.88, 0.47, 0, -0.46, 0.86, 0.21 },
		{ 3.8, -2, -5.9, 0, 4, 6, 0, 53.2, -2.7, 66.3, -0.5, 10.6, 27.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.77, 3.69, -1.2, -1.6, 2.2, -0.45, 1.77, 3.69, -1.2, 0.73, 0.69, 0, -0.67, 0.71, 0.21 },
		{ 3.9, -2, -6, 0, 4, 6, 0, 52, -1.5, 67.4, -0.7, 10.8, 27.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.74, 3.68, -1.2, -1.6, 2.2, -0.45, 1.74, 3.68, -1.2, 0.79, 0.62, 0, -0.6, 0.77, 0.21 },
		{ 4, -1.9, -6.1, 0, 4, 6, 0, 46.3, 3.6, 73.5, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.62, 3.63, -1.2, -1.6, 2.2, -0.45, 1.63, 3.63, -1.2, 0.97, 0.26, 0, -0.25, 0.94, 0.21 },
		{ 4.1, -1.9, -6.1, 0, 4, 6, 0, 42.1, 10.4, 80.4, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.48, 3.63, -1.2, -1.6, 2.2, -0.45, 1.47, 3.63, -1.2, 0.97, -0.26, 0, 0.25, 0.94, 0.21 },
		{ 4.2, -1.9, -6.1, 0, 4, 6, 0, 41.7, 15.8, 84.9, -0.8, 10.9, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.36, 3.68, -1.2, -1.6, 2.2, -0.45, 1.36, 3.68, -1.2, 0.79, -0.62, 0, 0.6, 0.77, 0.21 },
		{ 4.3, -2, -6, 0, 4, 6, 0, 41.7, 17, 85.9, -0.7, 10.8, 27.6, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.33, 3.69, -1.2, -1.6, 2.2, -0.45, 1.33, 3.69, -1.2, 0.73, -0.69, 0, 0.67, 0.71, 0.21 },
		{ 4.4, -2, -6, 0, 4, 6, 0, 41.6, 13.5, 83.7, -0.6, 10.8, 27.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.41, 3.66, -1.2, -1.6, 2.2, -0.45, 1.41, 3.66, -1.2, 0.88, -0.47, 0, 0.46, 0.86, 0.21 },
		{ 4.5, -2, -5.9, 0, 4, 6, 0, 42.5, 6.9, 77.8, -0.5, 10.7, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.55, 3.6, -1.2, -1.6, 2.2, -0.45, 1.55, 3.6, -1.2, 1, 0, 0, 0, 0.98, 0.21 },
		{ 4.6, -2.1, -5.8, -0.1, 4, 6, 0, 49.1, 0.5, 71.2, -0.4, 10.5, 27.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.69, 3.66, -1.2, -1.6, 2.2, -0.45, 1.69, 3.66, -1.2, 0.88, 0.47, 0, -0.46, 0.86, 0.21 },
		{ 4.7, -2, -5.9, 0, 4, 6, 0, 53.2, -2.7, 66.3, -0.5, 10.6, 27.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.77, 3.69, -1.2, -1.6, 2.2, -0.45, 1.77, 3.69, -1.2, 0.73, 0.69, 0, -0.67, 0.71, 0.21 },
		{ 4.8, -2, -6, 0, 4, 6, 0, 52, -1.5, 67.4, -0.7, 10.8, 27.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.74, 3.68, -1.2, -1.6, 2.2, -0.45, 1.74, 3.68, -1.2, 0.79, 0.62, 0, -0.6, 0.77, 0.21 },
		{ 4.9, -1.9, -6.1, 0, 4, 6, 0, 46.3, 3.6, 73.5, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.62, 3.63, -1.2, -1.6, 2.2, -0.45, 1.63, 3.63, -1.2, 0.97, 0.26, 0, -0.25, 0.94, 0.21 },
		{ 5, -1.9, -6.1, 0, 4, 6, 0, 42.1, 10.4, 80.4, -0.8, 11, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.48, 3.63, -1.2, -1.6, 2.2, -0.45, 1.47, 3.63, -1.2, 0.97, -0.26, 0, 0.25, 0.94, 0.21 },
		{ 5.1, -1.9, -6.1, 0, 4, 6, 0, 41.7, 15.3, 84.6, -0.8, 10.9, 27.7, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.37, 3.67, -1.2, -1.6, 2.2, -0.45, 1.37, 3.67, -1.2, 0.81, -0.59, 0, 0.57, 0.79, 0.21 },
		{ 5.2, -2, -6, 0, 4, 6, 0, 41.6, 13, 83.3, -0.7, 10.8, 27.5, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.42, 3.65, -1.2, -1.6, 2.2, -0.45, 1.42, 3.65, -1.2, 0.9, -0.44, 0, 0.43, 0.88, 0.21 },
		{ 5.3, -2, -6, 0, 4, 6, 0, 42.2, 8.2, 79.1, -0.6, 10.7, 27.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.52, 3.61, -1.2, -1.6, 2.2, -0.45, 1.52, 3.61, -1.2, 1, -0.1, 0, 0.1, 0.97, 0.21 },
		{ 5.4, -2, -6, 0, 4, 6, 0, 42.6, 6.9, 77.6, -0.6, 10.7, 27.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.55, 3.6, -1.2, -1.6, 2.2, -0.45, 1.55, 3.6, -1.2, 1, 0, 0, 0, 0.98, 0.21 },
		{ 5.6, -2, -5.4, 0, 3.5, 4.7, 0, 35.7, 5.4, 79.2, 0, 9.9, 26.9, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.57, 3.47, -1.17, -1.6, 2.2, -0.45, 1.57, 3.47, -1.17, 1, 0, 0, 0, 0.98, 0.18 },
		{ 5.7, -2.1, -4.5, -0.3, 2.2, 3.4, 0, 28.9, 3.9, 80.6, -8.7, -1.2, 40.1, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.59, 3.34, -1.14, -1.53, 2.25, -0.48, 1.59, 3.34, -1.14, 1, 0, 0, 0, 0.99, 0.15 },
		{ 5.8, -2.8, -3, -0.4, -0.4, 1.8, 0, 21.1, 1.3, 81.4, -24.7, -27.4, 64.8, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.61, 3.18, -1.1, -1.37, 2.38, -0.55, 1.61, 3.18, -1.1, 1, 0, 0, 0, 0.99, 0.12 },
		{ 6.1, -6, -0.8, -0.1, -10.7, -2.7, 0, 12, -5.3, 65.6, -15.4, -63.4, 103.8, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.68, 2.73, -0.98, -0.65, 2.92, -0.85, 1.68, 2.73, -0.98, 1, 0, 0, 0, 1, 0.03 },
		{ 6.2, -6.8, -0.3, -0.1, -13.1, -3.7, 0, 12.4, -6.8, 59.6, -1.5, -65.4, 101.1, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.63, -0.96, -0.48, 3.05, -0.92, 1.69, 2.63, -0.96, 1, 0, 0, 0, 1, 0.01 },
		{ 6.3, -7, -0.1, 0, -14, -4, 0, 12.9, -7.4, 56.8, 4.6, -66.1, 98.6, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -0.42, 3.1, -0.95, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
		{ 8.2, -7, 0, 0, -14, -4, 0, 13, -7.5, 56.5, 4.8, -66.1, 98.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -0.42, 3.1, -0.95, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
		{ 8.3, -6.7, 0.1, 0, -13.2, -4, 0, 13.1, -7.6, 56, -0.6, -65.3, 100.2, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -0.48, 3.05, -0.92, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
		{ 8.4, -5.9, 0.3, 0, -11.2, -4, 0, 13.6, -7.8, 54.6, -13.4, -63, 102.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -0.65, 2.92, -0.85, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
		{ 8.7, -3.1, -0.3, 0.2, -2.8, -4, 0, 18, -7.1, 45.5, -21.5, -26.4, 65, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -1.37, 2.38, -0.55, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
		{ 8.8, -2.5, -0.2, 0.5, -0.8, -4, 0, 19.3, -7.2, 42.4, -6, -4.9, 41.1, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -1.53, 2.25, -0.48, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
		{ 8.9, -2.2, -0.3, 0.6, 0, -4, 0, 19.9, -7.2, 41, 3.8, 3.4, 25.4, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -1.6, 2.2, -0.45, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
		{ 9, -2, -0.2, 0.2, 0, -4, 0, 19.3, -7.2, 42.5, 6, 3.3, 21.3, 7.4, 0, 4, -20.2, 12.8, 14.1, 0, -4, -20.2, 6.2, 0, 0, 1.7, 2.6, -0.95, -1.6, 2.2, -0.45, 1.7, 2.6, -0.95, 1, 0, 0, 0, 1, 0 },
	} },
	cloth = { every = 9, tools = { "cloth_piece", "cloth_piece", "cloth_piece", "cloth_piece", "cloth_piece", "cloth_rod", "cloth_bolt" }, keys = {
		{ 0, -4, -7.9, 0, -4, 0, 0, 50.4, 54.5, 11, 22, -28.7, 26.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.15, 2.99, -1.23, -0.65, 2.59, -1.21, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.95, -1.65, 1, 0, 0, 0, 1, 0, 0.1, 2.75, -1.77, 1, 0, 0, 0, 1, 0 },
		{ 0.75, -2.8, -7.2, 0.1, -4, 0, 0, 52.7, 53.7, 6.1, 25.4, -29.2, 20.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.15, 3, -1.23, -0.65, 2.6, -1.21, 0.1, 2.98, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.98, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.98, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.98, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.98, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.96, -1.65, 1, 0, 0, 0, 1, 0, 0.1, 2.76, -1.77, 1, 0, 0, 0, 1, 0 },
		{ 0.95, 1.1, -8.7, -0.1, -4, 0, 0, 43.4, 51.2, 30.9, 14.9, -31.6, 45.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.24, 3.23, -1.23, -0.56, 2.83, -1.21, 0.19, 3.21, -1.77, 1, 0, 0, 0, 1, 0, 0.19, 3.21, -1.77, 1, 0, 0, 0, 1, 0, 0.19, 3.21, -1.77, 1, 0, 0, 0, 1, 0, 0.19, 3.21, -1.77, 1, 0, 0, 0, 1, 0, 0.19, 3.21, -1.77, 1, 0, 0, 0, 1, 0, 0.19, 3.19, -1.65, 1, 0, 0, 0, 1, 0, 0.19, 2.99, -1.77, 1, 0, 0, 0, 1, 0 },
		{ 1.15, 0.9, -8.1, 0, -4, 0, 0, 35.6, 48, 59, 10.6, -35.7, 68.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.33, 3.49, -1.23, -0.47, 3.09, -1.21, 0.28, 3.47, -1.77, 1, 0, 0, 0, 1, 0, 0.28, 3.47, -1.77, 1, 0, 0, 0, 1, 0, 0.28, 3.47, -1.77, 1, 0, 0, 0, 1, 0, 0.28, 3.47, -1.77, 1, 0, 0, 0, 1, 0, 0.28, 3.47, -1.77, 1, 0, 0, 0, 1, 0, 0.28, 3.45, -1.65, 1, 0, 0, 0, 1, 0, 0.28, 3.25, -1.77, 1, 0, 0, 0, 1, 0 },
		{ 1.3, -1.4, -8.5, 0, -3.7, -0.4, 0, 32.9, 46.8, 69.1, 10, -38.5, 74.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.4, 3.54, -1.24, -0.4, 3.14, -1.22, 0.35, 3.52, -1.78, 1, 0, 0, 0, 1, 0, 0.35, 3.52, -1.78, 1, 0, 0, 0, 1, 0, 0.35, 3.52, -1.78, 1, 0, 0, 0, 1, 0, 0.35, 3.52, -1.78, 1, 0, 0, 0, 1, 0, 0.35, 3.52, -1.78, 1, 0, 0, 0, 1, 0, 0.35, 3.5, -1.66, 1, 0, 0, 0, 1, 0, 0.35, 3.3, -1.78, 1, 0, 0, 0, 1, 0 },
		{ 1.4, -3.8, -10.6, 0, -2, -3.1, 0, 32, 37.1, 74.9, 13.7, -41.1, 72.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.7, 3.56, -1.29, -0.27, 3.13, -1.26, 0.65, 3.54, -1.83, 1, 0, 0, 0, 1, 0, 0.65, 3.54, -1.83, 1, 0, 0, 0, 1, 0, 0.65, 3.54, -1.83, 1, 0, 0, 0, 1, 0, 0.65, 3.54, -1.83, 1, 0, 0, 0, 1, 0, 0.65, 3.54, -1.83, 1, 0, 0, 0, 1, 0, 0.65, 3.52, -1.71, 1, 0, 0, 0, 1, 0, 0.65, 3.32, -1.83, 1, 0, 0, 0, 1, 0 },
		{ 1.45, -5.7, -11.5, 0, -1, -4.9, 0, 33, 30.5, 76.9, 10.7, -39.6, 77.2, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.88, 3.57, -1.33, -0.31, 3.1, -1.28, 0.83, 3.9, -1.81, 1, 0, 0, 0, 1, 0.02, 0.83, 3.52, -1.87, 1, 0, 0, 0, 1, 0, 0.83, 3.52, -1.87, 1, 0, 0, 0, 1, 0, 0.83, 3.52, -1.87, 1, 0, 0, 0, 1, 0, 0.83, 3.52, -1.87, 1, 0, 0, 0, 1, 0, 0.83, 3.53, -1.75, 1, 0, 0, 0, 1, 0, 0.83, 3.3, -1.87, 1, 0, 0, 0, 0.99, -0.14 },
		{ 1.5, -7.3, -12.2, 0, 0, -6.4, 0, 35.4, 24.6, 76.4, 3.8, -34.8, 84.6, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.03, 3.58, -1.36, -0.45, 3.06, -1.28, 0.98, 3.8, -1.81, 1, 0, 0, 0, 0.99, 0.12, 0.98, 3.43, -1.91, 1, 0, 0, 0, 1, 0, 0.98, 3.43, -1.91, 1, 0, 0, 0, 1, 0, 0.98, 3.43, -1.91, 1, 0, 0, 0, 1, 0, 0.98, 3.43, -1.91, 1, 0, 0, 0, 1, 0, 0.98, 3.54, -1.78, 1, 0, 0, 0, 1, 0, 0.98, 3.21, -1.91, 1, 0, 0, 0, 0.85, -0.52 },
		{ 1.55, -8, -12.9, 0, 0.7, -7.6, 0, 38.1, 20.9, 73.7, -3.7, -25, 90.2, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.13, 3.59, -1.38, -0.68, 3.02, -1.26, 1.08, 3.64, -1.84, 1, 0, 0, 0, 0.98, 0.21, 1.08, 3.27, -1.98, 1, 0, 0, 0, 1, 0, 1.08, 3.27, -1.98, 1, 0, 0, 0, 1, 0, 1.08, 3.27, -1.98, 1, 0, 0, 0, 1, 0, 1.08, 3.27, -1.98, 1, 0, 0, 0, 1, 0, 1.08, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.08, 3.05, -1.98, 1, 0, 0, 0, 0.33, -0.94 },
		{ 1.6, -8, -13.4, 0, 1, -8, 0, 39.2, 20.5, 72.1, -6.9, -10.2, 90.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -0.95, 2.98, -1.24, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.96, 0.29, 1.1, 3.41, -1.92, 1, 0, 0, 0, 0.97, 0.23, 1.1, 3.04, -2.07, 1, 0, 0, 0, 1, 0, 1.1, 3.04, -2.07, 1, 0, 0, 0, 1, 0, 1.1, 3.04, -2.07, 1, 0, 0, 0, 1, 0, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 2.82, -2.07, 1, 0, 0, 0, -0.59, -0.81 },
		{ 1.65, -8, -13.7, 0.1, 1, -8, 0, 39.5, 20.7, 71.7, -4.5, 4.5, 85.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.18, 2.94, -1.22, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.93, 0.36, 1.1, 3.12, -2.02, 1, 0, 0, 0, 0.95, 0.3, 1.1, 2.76, -2.21, 1, 0, 0, 0, 1, 0, 1.1, 2.76, -2.21, 1, 0, 0, 0, 1, 0, 1.1, 2.76, -2.21, 1, 0, 0, 0, 1, 0, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 2.54, -2.21, 1, 0, 0, 0, -0.96, 0.29 },
		{ 1.7, -8, -13.9, 0.1, 1, -8, 0, 39.6, 20.8, 71.4, -0.3, 14.8, 80, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.34, 2.91, -1.21, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.91, 0.41, 1.1, 3.11, -2.05, 1, 0, 0, 0, 0.93, 0.37, 1.1, 2.78, -2.19, 1, 0, 0, 0, 0.95, 0.32, 1.1, 2.42, -2.38, 1, 0, 0, 0, 1, 0, 1.1, 2.42, -2.38, 1, 0, 0, 0, 1, 0, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 2.2, -2.38, 1, 0, 0, 0, 0.24, 0.97 },
		{ 1.75, -7.4, -13.9, 0, 1, -8, 0, 40.3, 20.8, 69.5, 2.4, 18.5, 75.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.4, 2.9, -1.2, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.89, 0.45, 1.1, 3.12, -2.07, 1, 0, 0, 0, 0.91, 0.42, 1.1, 2.72, -2.25, 1, 0, 0, 0, 0.92, 0.38, 1.1, 2.38, -2.4, 1, 0, 0, 0, 0.94, 0.33, 1.1, 2.03, -2.59, 1, 0, 0, 0, 1, 0, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.81, -2.59, 1, 0, 0, 0, 0.9, -0.44 },
		{ 1.8, -6.1, -13.8, 0, 1, -8, 0, 41.7, 20.6, 65.6, 3.4, 18.5, 72.6, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.4, 2.89, -1.19, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.88, 0.47, 1.1, 3.12, -2.08, 1, 0, 0, 0, 0.89, 0.46, 1.1, 2.73, -2.28, 1, 0, 0, 0, 0.9, 0.43, 1.1, 2.33, -2.47, 1, 0, 0, 0, 0.92, 0.39, 1.1, 1.93, -2.64, 1, 0, 0, 0, 0.94, 0.35, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.36, -2.85, 1, 0, 0, 0, -0.81, -0.58 },
		{ 1.85, -4.7, -13.8, 0, 1, -8, 0, 43.8, 20.5, 62.6, 3.8, 18.7, 69.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.63, -1.38, -1.4, 2.87, -1.17, 1.1, 3.55, -1.87, 1, 0, 0, 0, 0.88, 0.48, 1.1, 3.16, -2.08, 1, 0, 0, 0, 0.88, 0.48, 1.1, 2.77, -2.29, 1, 0, 0, 0, 0.89, 0.46, 1.1, 2.38, -2.49, 1, 0, 0, 0, 0.9, 0.44, 1.1, 2.06, -2.65, 1, 0, 0, 0, 0.91, 0.4, 1.1, 3.59, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.5, -2.88, 1, 0, 0, 0, -0.58, -0.82 },
		{ 1.9, -4, -13.9, 0, 1, -8, 0, 44.9, 20.5, 61.1, 3.1, 19.1, 66.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.65, -1.38, -1.41, 2.84, -1.13, 1.1, 3.57, -1.87, 1, 0, 0, 0, 0.89, 0.45, 1.1, 3.18, -2.07, 1, 0, 0, 0, 0.88, 0.47, 1.1, 2.79, -2.28, 1, 0, 0, 0, 0.88, 0.48, 1.1, 2.4, -2.49, 1, 0, 0, 0, 0.88, 0.47, 1.1, 2.11, -2.64, 1, 0, 0, 0, 0.9, 0.45, 1.1, 3.61, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.56, -2.89, 1, 0, 0, 0, -0.48, -0.88 },
		{ 1.95, -4, -13.9, 0, 1, -8, 0, 45.1, 20.6, 61, 1.6, 19.8, 65.5, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.65, -1.38, -1.41, 2.8, -1.09, 1.1, 3.57, -1.87, 1, 0, 0, 0, 0.91, 0.41, 1.1, 3.17, -2.05, 1, 0, 0, 0, 0.9, 0.45, 1.1, 2.78, -2.25, 1, 0, 0, 0, 0.88, 0.47, 1.1, 2.39, -2.45, 1, 0, 0, 0, 0.88, 0.48, 1.1, 2.09, -2.62, 1, 0, 0, 0, 0.88, 0.47, 1.1, 3.61, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.55, -2.87, 1, 0, 0, 0, -0.51, -0.86 },
		{ 2.1, -4, -14, 0, 1, -8, 0, 44.4, 20.6, 59.4, -2, 23, 57.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.61, -1.38, -1.44, 2.64, -0.91, 1.1, 3.53, -1.87, 1, 0, 0, 0, 0.97, 0.24, 1.1, 3.1, -1.98, 1, 0, 0, 0, 0.96, 0.29, 1.1, 2.68, -2.1, 1, 0, 0, 0, 0.94, 0.34, 1.1, 2.27, -2.25, 1, 0, 0, 0, 0.92, 0.39, 1.1, 1.87, -2.42, 1, 0, 0, 0, 0.91, 0.42, 1.1, 3.57, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.31, -2.66, 1, 0, 0, 0, -0.79, -0.61 },
		{ 2.25, -4.1, -14, 0.1, 1, -8, 0, 43.9, 20.5, 57.8, 0.4, 28.5, 39.3, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.57, -1.38, -1.46, 2.46, -0.69, 1.1, 3.49, -1.87, 1, 0, 0, 0, 1, 0.03, 1.1, 3.05, -1.88, 1, 0, 0, 0, 1, 0.08, 1.1, 2.61, -1.92, 1, 0, 0, 0, 0.99, 0.14, 1.1, 2.18, -1.98, 1, 0, 0, 0, 0.98, 0.2, 1.1, 1.77, -2.06, 1, 0, 0, 0, 0.97, 0.25, 1.1, 3.53, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.18, -2.22, 1, 0, 0, 0, -0.75, -0.66 },
		{ 2.45, -4.7, -14.6, 2.5, 1, -8, 0, 43.2, 19.4, 58.9, 16, 40.5, 2.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.58, -1.38, -1.49, 2.26, -0.47, 1.1, 3.5, -1.87, 1, 0, 0, 0, 0.99, -0.16, 1.1, 3.07, -1.8, 1, 0, 0, 0, 0.99, -0.14, 1.1, 2.63, -1.74, 1, 0, 0, 0, 0.99, -0.11, 1.1, 2.2, -1.69, 1, 0, 0, 0, 1, -0.07, 1.1, 1.76, -1.66, 1, 0, 0, 0, 1, -0.02, 1.1, 3.54, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.16, -1.7, 1, 0, 0, 0, -0.81, -0.59 },
		{ 2.6, -5.2, -14.5, 4.5, 1, -8, 0, 42, 17.9, 60.3, 16.9, 45, 0.2, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.6, -1.38, -1.5, 2.2, -0.4, 1.1, 3.52, -1.87, 1, 0, 0, 0, 0.98, -0.2, 1.1, 3.09, -1.78, 1, 0, 0, 0, 0.98, -0.2, 1.1, 2.65, -1.7, 1, 0, 0, 0, 0.98, -0.19, 1.1, 2.22, -1.61, 1, 0, 0, 0, 0.98, -0.18, 1.1, 1.79, -1.53, 1, 0, 0, 0, 0.99, -0.16, 1.1, 3.56, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.2, -1.51, 1, 0, 0, 0, -0.8, -0.6 },
		{ 2.75, -5.2, -14.5, 4.5, 1, -8, 0, 42, 17.9, 60.1, 16.9, 45, 0.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.5, 2.2, -0.4, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.99, -0.14, 1.1, 3.08, -1.81, 1, 0, 0, 0, 0.99, -0.16, 1.1, 2.64, -1.74, 1, 0, 0, 0, 0.98, -0.18, 1.1, 2.21, -1.66, 1, 0, 0, 0, 0.98, -0.19, 1.1, 1.78, -1.58, 1, 0, 0, 0, 0.98, -0.2, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.19, -1.54, 1, 0, 0, 0, -0.81, -0.59 },
		{ 2.95, -5.2, -14.5, 4.5, 1, -8, 0, 41.9, 17.9, 59.8, 16.9, 45, 0.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.5, 2.2, -0.4, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.02, 1.1, 3.07, -1.88, 1, 0, 0, 0, 1, -0.02, 1.1, 2.63, -1.87, 1, 0, 0, 0, 1, -0.05, 1.1, 2.19, -1.85, 1, 0, 0, 0, 1, -0.08, 1.1, 1.75, -1.81, 1, 0, 0, 0, 0.99, -0.11, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -1.81, 1, 0, 0, 0, -0.81, -0.59 },
		{ 3.2, -5.2, -14.5, 4.5, 1, -8, 2.9, 41.9, 17.9, 59.9, 16.9, 45, 0.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.5, 2.2, -0.4, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.98, 0.18, 1.1, 3.08, -1.95, 1, 0, 0, 0, 0.99, 0.16, 1.1, 2.64, -2.02, 1, 0, 0, 0, 0.99, 0.14, 1.1, 2.21, -2.08, 1, 0, 0, 0, 0.99, 0.12, 1.1, 1.77, -2.14, 1, 0, 0, 0, 1, 0.09, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.17, -2.22, 1, 0, 0, 0, -0.81, -0.59 },
		{ 3.4, -5.2, -14.5, 4.5, 1, -8, 8.1, 42, 17.9, 60, 16.9, 45, 0.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.5, 2.2, -0.4, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.98, 0.21, 1.1, 3.08, -1.96, 1, 0, 0, 0, 0.98, 0.21, 1.1, 2.65, -2.05, 1, 0, 0, 0, 0.98, 0.21, 1.1, 2.22, -2.14, 1, 0, 0, 0, 0.98, 0.2, 1.1, 1.79, -2.23, 1, 0, 0, 0, 0.98, 0.19, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.2, -2.37, 1, 0, 0, 0, -0.81, -0.58 },
		{ 3.6, -5.2, -14.5, 4.5, 1, -8, 11, 41.9, 17.9, 59.9, 16.9, 45, 0.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.5, 2.2, -0.4, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.99, 0.14, 1.1, 3.07, -1.93, 1, 0, 0, 0, 0.99, 0.16, 1.1, 2.64, -2, 1, 0, 0, 0, 0.98, 0.18, 1.1, 2.21, -2.08, 1, 0, 0, 0, 0.98, 0.19, 1.1, 1.77, -2.17, 1, 0, 0, 0, 0.98, 0.2, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.18, -2.3, 1, 0, 0, 0, -0.81, -0.58 },
		{ 4.05, -5.2, -14.5, 4.5, 1, -8, 11, 41.9, 17.9, 59.9, 16.9, 45, 0.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.5, 2.2, -0.4, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, -0.02, 1.1, 3.07, -1.86, 1, 0, 0, 0, 1, -0.02, 1.1, 2.63, -1.85, 1, 0, 0, 0, 1, -0.01, 1.1, 2.19, -1.85, 1, 0, 0, 0, 1, 0, 1.1, 1.75, -1.85, 1, 0, 0, 0, 1, 0.01, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -1.9, 1, 0, 0, 0, -0.81, -0.58 },
		{ 4.25, -5.1, -12.8, 4.2, 1, -6.7, 11, 40, 16.7, 62.8, 17.5, 42.5, 0.2, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.51, 2.21, -0.4, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, -0.02, 1.1, 3.07, -1.86, 1, 0, 0, 0, 1, -0.02, 1.1, 2.63, -1.85, 1, 0, 0, 0, 1, -0.03, 1.1, 2.19, -1.84, 1, 0, 0, 0, 1, -0.03, 1.1, 1.75, -1.83, 1, 0, 0, 0, 1, -0.03, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -1.87, 1, 0, 0, 0, -0.81, -0.58 },
		{ 4.4, -4.2, -7, 1.1, 1, 7, 11, 34.8, 14.1, 72.2, 25, 44.2, 1.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.71, 2.4, -0.43, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.02, 1.1, 3.07, -1.88, 1, 0, 0, 0, 1, 0.01, 1.1, 2.63, -1.88, 1, 0, 0, 0, 1, 0, 1.1, 2.19, -1.88, 1, 0, 0, 0, 1, -0.01, 1.1, 1.75, -1.87, 1, 0, 0, 0, 1, -0.02, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -1.92, 1, 0, 0, 0, -0.81, -0.58 },
		{ 4.55, -3.9, -0.5, -0.2, 1, 20.7, 11, 28, 9.6, 83.2, 32.9, 46.7, 14.3, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.02, 2.7, -0.47, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.06, 1.1, 3.07, -1.9, 1, 0, 0, 0, 1, 0.05, 1.1, 2.63, -1.92, 1, 0, 0, 0, 1, 0.04, 1.1, 2.19, -1.93, 1, 0, 0, 0, 1, 0.03, 1.1, 1.75, -1.95, 1, 0, 0, 0, 1, 0.01, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -2, 1, 0, 0, 0, -0.81, -0.58 },
		{ 4.75, -4.4, 0.2, 1.6, 1, 22, 11, 26.4, 7.4, 83.9, 58.4, 55.2, 4.6, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.43, 3.08, -0.53, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.99, 0.1, 1.1, 3.07, -1.91, 1, 0, 0, 0, 1, 0.1, 1.1, 2.63, -1.96, 1, 0, 0, 0, 1, 0.09, 1.1, 2.2, -1.99, 1, 0, 0, 0, 1, 0.08, 1.1, 1.76, -2.03, 1, 0, 0, 0, 1, 0.07, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.16, -2.11, 1, 0, 0, 0, -0.81, -0.58 },
		{ 4.9, -4.7, -1.3, 3, 1, 22, 11, 27.5, 7.6, 81, 67.4, 59.3, 0.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.55, 3.2, -0.55, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.99, 0.11, 1.1, 3.07, -1.92, 1, 0, 0, 0, 0.99, 0.11, 1.1, 2.64, -1.97, 1, 0, 0, 0, 0.99, 0.11, 1.1, 2.2, -2.01, 1, 0, 0, 0, 0.99, 0.1, 1.1, 1.76, -2.06, 1, 0, 0, 0, 0.99, 0.1, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.16, -2.15, 1, 0, 0, 0, -0.81, -0.58 },
		{ 5.05, -4.7, -1.4, 3, 0.9, 20.7, 11, 27.5, 7.6, 80.9, 67.6, 59.4, 0.5, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.55, 3.2, -0.55, 1.1, 3.51, -1.87, 1, 0, 0, 0, 0.99, 0.1, 1.1, 3.07, -1.91, 1, 0, 0, 0, 0.99, 0.11, 1.1, 2.63, -1.96, 1, 0, 0, 0, 0.99, 0.11, 1.1, 2.2, -2.01, 1, 0, 0, 0, 0.99, 0.11, 1.1, 1.76, -2.06, 1, 0, 0, 0, 0.99, 0.11, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.16, -2.16, 1, 0, 0, 0, -0.81, -0.58 },
		{ 5.35, -4.7, -1.4, 3, -1.2, -7.2, 11, 27.5, 7.6, 80.9, 67.6, 59.4, 0.5, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.55, 3.2, -0.55, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.06, 1.1, 3.07, -1.89, 1, 0, 0, 0, 1, 0.06, 1.1, 2.63, -1.92, 1, 0, 0, 0, 1, 0.07, 1.1, 2.19, -1.95, 1, 0, 0, 0, 1, 0.08, 1.1, 1.75, -1.99, 1, 0, 0, 0, 1, 0.08, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.16, -2.07, 1, 0, 0, 0, -0.81, -0.58 },
		{ 5.7, -4.7, -1.4, 3, 3.7, -20, 11, 27.5, 7.6, 80.9, 67.6, 59.4, 0.5, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.55, 3.2, -0.55, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.03, 1.1, 3.07, -1.88, 1, 0, 0, 0, 1, 0.03, 1.1, 2.63, -1.9, 1, 0, 0, 0, 1, 0.03, 1.1, 2.19, -1.91, 1, 0, 0, 0, 1, 0.03, 1.1, 1.75, -1.92, 1, 0, 0, 0, 1, 0.03, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -1.99, 1, 0, 0, 0, -0.81, -0.58 },
		{ 6.35, -4.7, -1.4, 3, -1, -20, 11, 27.5, 7.6, 80.9, 67.6, 59.4, 0.5, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.55, 3.2, -0.55, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.08, 1.1, 3.07, -1.9, 1, 0, 0, 0, 1, 0.07, 1.1, 2.63, -1.94, 1, 0, 0, 0, 1, 0.07, 1.1, 2.19, -1.97, 1, 0, 0, 0, 1, 0.07, 1.1, 1.75, -2, 1, 0, 0, 0, 1, 0.07, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.16, -2.08, 1, 0, 0, 0, -0.81, -0.58 },
		{ 6.6, -4.5, -3.7, 2.2, 1, -20, 11, 30.5, 10.4, 77.6, 65.1, 62.5, 0.3, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.51, 3.17, -0.55, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.07, 1.1, 3.07, -1.9, 1, 0, 0, 0, 1, 0.08, 1.1, 2.63, -1.94, 1, 0, 0, 0, 1, 0.08, 1.1, 2.19, -1.97, 1, 0, 0, 0, 1, 0.08, 1.1, 1.76, -2, 1, 0, 0, 0, 1, 0.08, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.16, -2.09, 1, 0, 0, 0, -0.81, -0.58 },
		{ 6.85, -3.8, -10.9, -1.1, 1, -19.5, 9.3, 40.8, 18.9, 64.8, 47.3, 68.3, 0, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -2.2, 2.86, -0.5, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.06, 1.1, 3.07, -1.9, 1, 0, 0, 0, 1, 0.06, 1.1, 2.63, -1.93, 1, 0, 0, 0, 1, 0.07, 1.1, 2.19, -1.95, 1, 0, 0, 0, 1, 0.07, 1.1, 1.75, -1.98, 1, 0, 0, 0, 1, 0.07, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -2.06, 1, 0, 0, 0, -0.81, -0.58 },
		{ 7.2, -4.5, -14.3, 1.9, 1, -8, 0.8, 43.4, 19.5, 59, 22.1, 54.1, 0, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.63, 2.33, -0.42, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.05, 1.1, 3.07, -1.89, 1, 0, 0, 0, 1, 0.05, 1.1, 2.63, -1.91, 1, 0, 0, 0, 1, 0.05, 1.1, 2.19, -1.94, 1, 0, 0, 0, 1, 0.05, 1.1, 1.75, -1.96, 1, 0, 0, 0, 1, 0.05, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -2.03, 1, 0, 0, 0, -0.81, -0.58 },
		{ 7.35, -5.1, -14.6, 4.3, 1, -8, 0, 42.2, 18.1, 59.7, 17.3, 46, 0, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.51, 2.21, -0.4, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.05, 1.1, 3.07, -1.89, 1, 0, 0, 0, 1, 0.05, 1.1, 2.63, -1.91, 1, 0, 0, 0, 1, 0.05, 1.1, 2.19, -1.94, 1, 0, 0, 0, 1, 0.05, 1.1, 1.75, -1.96, 1, 0, 0, 0, 1, 0.05, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.15, -2.03, 1, 0, 0, 0, -0.81, -0.58 },
		{ 7.45, -5.2, -14.6, 4.2, 1, -8, 0, 42.2, 18.2, 59.7, 16.5, 43.9, 0.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.49, 2.21, -0.41, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.05, 1.1, 3.07, -1.89, 1, 0, 0, 0, 1, 0.05, 1.1, 2.63, -1.91, 1, 0, 0, 0, 1, 0.05, 1.1, 2.19, -1.93, 1, 0, 0, 0, 1, 0.05, 1.1, 1.76, -1.96, 1, 0, 0, 0, 1, 0.05, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.16, -2.03, 1, 0, 0, 0, -0.78, -0.62 },
		{ 7.5, -5, -14.7, 3.4, 1, -8, 0, 42.8, 18.8, 59.2, 15.4, 40.5, 0.1, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.15, 3.59, -1.38, -1.46, 2.22, -0.42, 1.1, 3.51, -1.87, 1, 0, 0, 0, 1, 0.05, 1.1, 3.07, -1.89, 1, 0, 0, 0, 1, 0.05, 1.1, 2.63, -1.91, 1, 0, 0, 0, 1, 0.05, 1.1, 2.19, -1.93, 1, 0, 0, 0, 1, 0.05, 1.1, 1.8, -1.95, 1, 0, 0, 0, 1, 0.05, 1.1, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.1, 1.2, -2.02, 1, 0, 0, 0, -0.69, -0.73 },
		{ 7.55, -4.7, -14.8, 2.2, 1, -8, 0, 43.5, 20, 58.6, 13.5, 34, 0, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.14, 3.59, -1.38, -1.42, 2.24, -0.44, 1.09, 3.51, -1.87, 1, 0, 0, 0, 1, 0.04, 1.09, 3.07, -1.89, 1, 0, 0, 0, 1, 0.05, 1.09, 2.63, -1.91, 1, 0, 0, 0, 1, 0.05, 1.09, 2.19, -1.93, 1, 0, 0, 0, 1, 0.05, 1.09, 1.85, -1.95, 1, 0, 0, 0, 1, 0.05, 1.09, 3.55, -1.8, 1, 0, 0, 0, 1, 0, 1.09, 1.25, -2.02, 1, 0, 0, 0, -0.51, -0.86 },
		{ 7.6, -4.2, -14.6, 0.6, 0.9, -7.8, 0, 43.8, 21.6, 58.2, 11.2, 23.5, 0, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.13, 3.58, -1.38, -1.36, 2.27, -0.47, 1.08, 3.5, -1.87, 1, 0, 0, 0, 1, 0.04, 1.08, 3.06, -1.88, 1, 0, 0, 0, 1, 0.04, 1.08, 2.62, -1.9, 1, 0, 0, 0, 1, 0.05, 1.08, 2.18, -1.92, 1, 0, 0, 0, 1, 0.05, 1.08, 1.91, -1.94, 1, 0, 0, 0, 1, 0.05, 1.08, 3.54, -1.8, 1, 0, 0, 0, 1, 0, 1.08, 1.31, -2.01, 1, 0, 0, 0, -0.24, -0.97 },
		{ 7.65, -3.6, -13.7, -1.1, 0.7, -7.6, 0, 43.1, 23, 58.8, 8.7, 7.9, 0, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.1, 3.56, -1.37, -1.3, 2.31, -0.51, 1.05, 3.48, -1.86, 1, 0, 0, 0, 1, 0.04, 1.05, 3.04, -1.88, 1, 0, 0, 0, 1, 0.04, 1.05, 2.6, -1.9, 1, 0, 0, 0, 1, 0.04, 1.05, 2.16, -1.92, 1, 0, 0, 0, 1, 0.04, 1.05, 1.99, -1.92, 1, 0, 0, 0, 1, 0.05, 1.05, 3.52, -1.79, 1, 0, 0, 0, 1, 0, 1.05, 1.39, -1.99, 1, 0, 0, 0, 0.12, -0.99 },
		{ 7.7, -3.7, -12.9, -0.7, 0.6, -7.3, 0, 40.6, 23.6, 61.2, -8.9, -7.6, 29.6, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.06, 3.54, -1.37, -1.23, 2.35, -0.55, 1.01, 3.46, -1.86, 1, 0, 0, 0, 1, 0.03, 1.01, 3.02, -1.87, 1, 0, 0, 0, 1, 0.04, 1.01, 2.58, -1.89, 1, 0, 0, 0, 1, 0.04, 1.01, 2.14, -1.91, 1, 0, 0, 0, 1, 0.04, 1.01, 2.07, -1.91, 1, 0, 0, 0, 1, 0.04, 1.01, 3.5, -1.79, 1, 0, 0, 0, 1, 0, 1.01, 1.47, -1.98, 1, 0, 0, 0, 0.51, -0.86 },
		{ 7.75, -3.9, -12.6, -0.2, 0.3, -6.9, 0, 38.5, 24.8, 62.7, -16.9, -21.1, 42.9, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 1.02, 3.51, -1.36, -1.15, 2.39, -0.59, 0.97, 3.43, -1.85, 1, 0, 0, 0, 1, 0.03, 0.97, 2.99, -1.86, 1, 0, 0, 0, 1, 0.03, 0.97, 2.55, -1.88, 1, 0, 0, 0, 1, 0.04, 0.97, 2.16, -1.89, 1, 0, 0, 0, 1, 0.04, 0.97, 1.78, -1.96, 1, 0, 0, 0, 1, 0, 0.97, 3.47, -1.78, 1, 0, 0, 0, 1, 0, 0.97, 1.56, -1.96, 1, 0, 0, 0, 0.84, -0.54 },
		{ 7.8, -3.9, -12.3, -0.1, 0.1, -6.5, 0, 36.8, 26.7, 63.3, -20.4, -30.6, 50.5, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.97, 3.48, -1.35, -1.07, 2.43, -0.64, 0.92, 3.4, -1.84, 1, 0, 0, 0, 1, 0.03, 0.92, 2.96, -1.85, 1, 0, 0, 0, 1, 0.03, 0.92, 2.52, -1.87, 1, 0, 0, 0, 1, 0.03, 0.92, 2.25, -1.88, 1, 0, 0, 0, 1, 0.04, 0.92, 1.87, -1.94, 1, 0, 0, 0, 1, 0, 0.92, 3.44, -1.77, 1, 0, 0, 0, 1, 0, 0.92, 1.65, -1.94, 1, 0, 0, 0, 1, -0.06 },
		{ 7.85, -3.9, -12.2, -0.1, -0.2, -6.1, 0, 35.5, 28.9, 63.2, -21.2, -35.6, 55.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.91, 3.45, -1.34, -0.99, 2.47, -0.69, 0.86, 3.37, -1.83, 1, 0, 0, 0, 1, 0.02, 0.86, 2.93, -1.84, 1, 0, 0, 0, 1, 0.03, 0.86, 2.49, -1.85, 1, 0, 0, 0, 1, 0.03, 0.86, 2.35, -1.86, 1, 0, 0, 0, 1, 0.03, 0.86, 1.97, -1.92, 1, 0, 0, 0, 1, 0, 0.86, 3.41, -1.76, 1, 0, 0, 0, 1, 0, 0.86, 1.75, -1.92, 1, 0, 0, 0, 0.89, 0.45 },
		{ 7.9, -4, -12.1, 0, -0.5, -5.6, 0, 34.2, 31.2, 62.8, -20.2, -37.7, 59.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.85, 3.41, -1.33, -0.92, 2.5, -0.74, 0.8, 3.33, -1.82, 1, 0, 0, 0, 1, 0.02, 0.8, 2.89, -1.83, 1, 0, 0, 0, 1, 0.02, 0.8, 2.46, -1.84, 1, 0, 0, 0, 1, 0.02, 0.8, 2.08, -1.9, 1, 0, 0, 0, 1, 0, 0.8, 2.08, -1.9, 1, 0, 0, 0, 1, 0, 0.8, 3.37, -1.75, 1, 0, 0, 0, 1, 0, 0.8, 1.86, -1.9, 1, 0, 0, 0, 0.52, 0.86 },
		{ 7.95, -4, -11.8, 0, -0.8, -5.1, 0, 33.1, 33.6, 62, -17.9, -38.3, 61.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.79, 3.37, -1.32, -0.85, 2.54, -0.8, 0.73, 3.29, -1.82, 1, 0, 0, 0, 1, 0.01, 0.73, 2.85, -1.82, 1, 0, 0, 0, 1, 0.02, 0.73, 2.56, -1.83, 1, 0, 0, 0, 1, 0.02, 0.73, 2.18, -1.88, 1, 0, 0, 0, 1, 0, 0.73, 2.18, -1.88, 1, 0, 0, 0, 1, 0, 0.73, 3.33, -1.75, 1, 0, 0, 0, 1, 0, 0.73, 1.96, -1.88, 1, 0, 0, 0, -0.03, 1 },
		{ 8, -4, -11.4, 0, -1.2, -4.5, 0, 32.3, 36.1, 60.8, -14.8, -38.3, 62, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.72, 3.33, -1.31, -0.79, 2.56, -0.85, 0.67, 3.25, -1.81, 1, 0, 0, 0, 1, 0.01, 0.67, 2.81, -1.81, 1, 0, 0, 0, 1, 0.01, 0.67, 2.66, -1.81, 1, 0, 0, 0, 1, 0.02, 0.67, 2.28, -1.87, 1, 0, 0, 0, 1, 0, 0.67, 2.28, -1.87, 1, 0, 0, 0, 1, 0, 0.67, 3.29, -1.74, 1, 0, 0, 0, 1, 0, 0.67, 2.06, -1.87, 1, 0, 0, 0, -0.56, 0.83 },
		{ 8.05, -4, -11, 0, -1.5, -4, 0, 31.8, 38.5, 59, -11.2, -37.9, 61.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.65, 3.29, -1.3, -0.74, 2.59, -0.9, 0.6, 3.21, -1.79, 1, 0, 0, 0, 1, 0.01, 0.6, 2.77, -1.8, 1, 0, 0, 0, 1, 0.01, 0.6, 2.38, -1.85, 1, 0, 0, 0, 1, 0, 0.6, 2.38, -1.85, 1, 0, 0, 0, 1, 0, 0.6, 2.38, -1.85, 1, 0, 0, 0, 1, 0, 0.6, 3.25, -1.73, 1, 0, 0, 0, 1, 0, 0.6, 2.16, -1.85, 1, 0, 0, 0, -0.92, 0.39 },
		{ 8.1, -4, -10.6, 0, -1.8, -3.5, 0, 31.7, 40.9, 56.7, -7.4, -37.2, 59.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.58, 3.25, -1.29, -0.7, 2.6, -0.95, 0.53, 3.17, -1.78, 1, 0, 0, 0, 1, 0, 0.53, 2.86, -1.79, 1, 0, 0, 0, 1, 0.01, 0.53, 2.48, -1.84, 1, 0, 0, 0, 1, 0, 0.53, 2.48, -1.84, 1, 0, 0, 0, 1, 0, 0.53, 2.48, -1.84, 1, 0, 0, 0, 1, 0, 0.53, 3.21, -1.71, 1, 0, 0, 0, 1, 0, 0.53, 2.26, -1.84, 1, 0, 0, 0, -0.99, -0.15 },
		{ 8.15, -4.1, -10.2, 0, -2.2, -2.9, 0, 32.1, 43.2, 53.7, -3.5, -36.3, 57.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.52, 3.21, -1.28, -0.67, 2.62, -0.99, 0.47, 3.13, -1.77, 1, 0, 0, 0, 1, 0, 0.47, 2.96, -1.77, 1, 0, 0, 0, 1, 0, 0.47, 2.58, -1.83, 1, 0, 0, 0, 1, 0, 0.47, 2.58, -1.83, 1, 0, 0, 0, 1, 0, 0.47, 2.58, -1.83, 1, 0, 0, 0, 1, 0, 0.47, 3.17, -1.7, 1, 0, 0, 0, 1, 0, 0.47, 2.36, -1.83, 1, 0, 0, 0, -0.77, -0.64 },
		{ 8.2, -4.1, -9.8, 0, -2.5, -2.4, 0, 33, 45.4, 50.1, 0.4, -35.3, 54.4, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.45, 3.17, -1.27, -0.65, 2.62, -1.03, 0.4, 3.09, -1.77, 1, 0, 0, 0, 1, 0, 0.4, 3.04, -1.76, 1, 0, 0, 0, 1, 0, 0.4, 2.66, -1.82, 1, 0, 0, 0, 1, 0, 0.4, 2.66, -1.82, 1, 0, 0, 0, 1, 0, 0.4, 2.66, -1.82, 1, 0, 0, 0, 1, 0, 0.4, 3.13, -1.7, 1, 0, 0, 0, 1, 0, 0.4, 2.44, -1.82, 1, 0, 0, 0, -0.37, -0.93 },
		{ 8.25, -4.1, -9.4, 0, -2.8, -1.9, 0, 34.3, 47.4, 45.9, 4.1, -34.2, 50.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.39, 3.13, -1.27, -0.64, 2.62, -1.07, 0.34, 3.12, -1.76, 1, 0, 0, 0, 1, 0, 0.34, 2.74, -1.81, 1, 0, 0, 0, 1, 0, 0.34, 2.74, -1.81, 1, 0, 0, 0, 1, 0, 0.34, 2.74, -1.81, 1, 0, 0, 0, 1, 0, 0.34, 2.74, -1.81, 1, 0, 0, 0, 1, 0, 0.34, 3.09, -1.69, 1, 0, 0, 0, 1, 0, 0.34, 2.52, -1.81, 1, 0, 0, 0, 0.09, -1 },
		{ 8.3, -4.1, -9, 0.1, -3.1, -1.5, 0, 36, 49.2, 41.3, 7.7, -33.1, 46.9, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.33, 3.1, -1.26, -0.63, 2.62, -1.11, 0.28, 3.19, -1.75, 1, 0, 0, 0, 1, 0, 0.28, 2.81, -1.8, 1, 0, 0, 0, 1, 0, 0.28, 2.81, -1.8, 1, 0, 0, 0, 1, 0, 0.28, 2.81, -1.8, 1, 0, 0, 0, 1, 0, 0.28, 2.81, -1.8, 1, 0, 0, 0, 1, 0, 0.28, 3.06, -1.68, 1, 0, 0, 0, 1, 0, 0.28, 2.59, -1.8, 1, 0, 0, 0, 0.48, -0.88 },
		{ 8.35, -4.1, -8.7, 0.1, -3.3, -1.1, 0, 38.1, 50.7, 36.3, 11.1, -32, 42.7, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.28, 3.07, -1.25, -0.63, 2.62, -1.14, 0.23, 3.25, -1.74, 1, 0, 0, 0, 1, 0, 0.23, 2.87, -1.79, 1, 0, 0, 0, 1, 0, 0.23, 2.87, -1.79, 1, 0, 0, 0, 1, 0, 0.23, 2.87, -1.79, 1, 0, 0, 0, 1, 0, 0.23, 2.87, -1.79, 1, 0, 0, 0, 1, 0, 0.23, 3.03, -1.67, 1, 0, 0, 0, 1, 0, 0.23, 2.65, -1.79, 1, 0, 0, 0, 0.76, -0.65 },
		{ 8.4, -4.2, -8.3, 0.1, -3.6, -0.7, 0, 40.4, 52, 31, 14.3, -31, 38.5, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.24, 3.04, -1.24, -0.63, 2.61, -1.16, 0.19, 3.3, -1.73, 1, 0, 0, 0, 1, 0, 0.19, 2.92, -1.78, 1, 0, 0, 0, 1, 0, 0.19, 2.92, -1.78, 1, 0, 0, 0, 1, 0, 0.19, 2.92, -1.78, 1, 0, 0, 0, 1, 0, 0.19, 2.92, -1.78, 1, 0, 0, 0, 1, 0, 0.19, 3, -1.66, 1, 0, 0, 0, 1, 0, 0.19, 2.7, -1.78, 1, 0, 0, 0, 0.92, -0.4 },
		{ 8.45, -4.2, -8, 0.1, -3.7, -0.4, 0, 42.9, 53, 25.8, 17.2, -30.1, 34.5, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.2, 3.02, -1.24, -0.64, 2.6, -1.18, 0.15, 3.33, -1.73, 1, 0, 0, 0, 1, 0, 0.15, 2.95, -1.78, 1, 0, 0, 0, 1, 0, 0.15, 2.95, -1.78, 1, 0, 0, 0, 1, 0, 0.15, 2.95, -1.78, 1, 0, 0, 0, 1, 0, 0.15, 2.95, -1.78, 1, 0, 0, 0, 1, 0, 0.15, 2.98, -1.66, 1, 0, 0, 0, 1, 0, 0.15, 2.73, -1.78, 1, 0, 0, 0, 0.98, -0.19 },
		{ 8.5, -4.2, -7.8, 0.1, -3.9, -0.2, 0, 45.2, 53.8, 21, 19.6, -29.5, 30.9, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.17, 3, -1.23, -0.64, 2.6, -1.2, 0.12, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.12, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.12, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.12, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.12, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.12, 2.96, -1.65, 1, 0, 0, 0, 1, 0, 0.12, 2.75, -1.77, 1, 0, 0, 0, 1, -0.05 },
		{ 8.6, -4.2, -7.6, 0.1, -4, 0, 0, 48.4, 54.4, 14.5, 22.2, -28.9, 26.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.15, 2.99, -1.23, -0.65, 2.59, -1.21, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.95, -1.65, 1, 0, 0, 0, 1, 0, 0.1, 2.75, -1.77, 1, 0, 0, 0, 1, 0 },
		{ 9, -4, -7.8, 0, -4, 0, 0, 50.4, 54.5, 11, 22, -28.7, 26.8, 7.3, 0, 4, -19.6, 12.3, 13.4, 0, -4, -19.6, 6.1, 0, 0, 0.15, 2.99, -1.23, -0.65, 2.59, -1.21, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.97, -1.77, 1, 0, 0, 0, 1, 0, 0.1, 2.95, -1.65, 1, 0, 0, 0, 1, 0, 0.1, 2.75, -1.77, 1, 0, 0, 0, 1, 0 },
	} },
	cust = { every = 9, tools = {  }, keys = {
		{ 0, -3, 0.1, 0.1, -3, 0, 0, -20.9, 47.3, 14.8, 11.3, 24.3, 2.4, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
		{ 0.3, -3, 0.1, 0.1, -3, 1.5, 0, -20.9, 47.3, 14.8, 11.2, 24.3, 2.4, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
		{ 0.7, -3, 0.1, 0.1, -3, 14, 0, -20.9, 47.3, 14.8, 11.2, 24.3, 2.5, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
		{ 2.2, -3, 0.1, 0.1, -3, 12.5, 0, -20.9, 47.3, 14.8, 11.2, 24.3, 2.5, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
		{ 2.6, -3, 0.1, 0.1, -3, 0, 0, -20.9, 47.3, 14.8, 11.2, 24.3, 2.5, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
		{ 2.8, -3, 0.4, 0.2, -3, 0, 0, -27.1, 45.2, 30.5, 10.4, 23.8, 4.1, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.55, 2.21, -0.16, -1.6, 2.16, -0.1 },
		{ 3, -3.8, -2.1, 0.1, -3.9, -0.6, 0, -35.2, 56.2, 69.5, 8.9, 29.2, 6.1, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.23, 2.39, -0.41, -1.6, 2.16, -0.1 },
		{ 3.3, -5.6, 9.3, 0.9, -11.1, -5.4, 0, -18.6, 57.6, 93.4, 15, 8.5, 2.7, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.6, 2.75, -0.91, -1.6, 2.16, -0.1 },
		{ 3.4, -6, 10.4, 1, -12, -6, 0, -7.6, 55.1, 90.6, 16.2, 7.1, 1.6, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.47, 2.82, -1.01, -1.6, 2.16, -0.1 },
		{ 3.6, -6.1, 10.6, 1, -12, -6, 0, -1, 52.7, 86.8, 16.9, 6.9, 0.6, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.85, -1.07, -1.6, 2.16, -0.1 },
		{ 3.9, -6, 10.3, 1, -12, -6, 0, -4.4, 56.2, 87.3, 16.8, 7.2, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.81, -1.01, -1.6, 2.16, -0.1 },
		{ 4.2, -6.1, 10.5, 1, -12, -6, 0, -3.4, 54.5, 92.2, 17, 6.9, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.9, -1.05, -1.6, 2.16, -0.1 },
		{ 4.5, -6.1, 10.5, 1, -12, -6, 0, 0.4, 51.9, 83.1, 17, 6.9, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.81, -1.08, -1.6, 2.16, -0.1 },
		{ 4.8, -6, 10.3, 1, -6.2, -2.1, 0, -6, 57.4, 91, 16.8, 7.2, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.85, -1, -1.6, 2.16, -0.1 },
		{ 5.1, -6.1, 10.6, 1.1, -3, 1.7, 0, -0.7, 52.3, 88.9, 17, 6.8, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.88, -1.08, -1.6, 2.16, -0.1 },
		{ 5.4, -6, 10.4, 1, -3, 14.3, 0, -1.7, 53.9, 84, 16.9, 7.1, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.8, -1.05, -1.6, 2.16, -0.1 },
		{ 5.6, -6, 10.3, 1, -3, 16, 0, -6, 57.4, 91, 16.8, 7.2, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.85, -1, -1.6, 2.16, -0.1 },
		{ 5.9, -6.1, 10.5, 1, -1.1, 16, 0, -2.4, 53.9, 88.4, 17, 6.9, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.86, -1.06, -1.6, 2.16, -0.1 },
		{ 6.1, -6.1, 10.4, 1, -8.8, 16, 0, -2.6, 54.2, 88.2, 16.9, 7, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.42, 2.85, -1.05, -1.6, 2.16, -0.1 },
		{ 6.2, -5.9, 9.9, 0.9, -7.7, 16, 0, -6.8, 55, 89.7, 16.7, 7.7, 0.3, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.47, 2.82, -1.01, -1.6, 2.16, -0.1 },
		{ 6.4, -5, 6.8, 0.6, 1.7, 16, 0, -30.7, 62, 92.2, 15.1, 12, 0.1, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 0.79, 2.64, -0.76, -1.6, 2.16, -0.1 },
		{ 6.5, -4.4, 3.3, 0.2, 2.8, 16, 0, -41.2, 70.6, 84.9, 13.6, 17.7, 0, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.01, 2.52, -0.58, -1.6, 2.16, -0.1 },
		{ 6.6, -4, -1.8, 0, -0.4, 16, 0, -39.6, 65.9, 70.4, 12.3, 28.1, 0, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.23, 2.39, -0.41, -1.6, 2.16, -0.1 },
		{ 6.8, -3.3, 0.1, 0.1, -7.3, 16, 0, -28.1, 46.2, 32, 12.3, 24.1, 0.4, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.55, 2.21, -0.16, -1.6, 2.16, -0.1 },
		{ 7, -3, 0.2, 0.1, -3, 16, 0, -21.2, 47.2, 15.2, 12.3, 24.2, 0.6, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
		{ 7.2, -3, 0.1, 0.1, -3, 14.3, 0, -21, 47.3, 15, 12, 24.2, 1, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
		{ 7.6, -3, 0.1, 0.1, -3, 0, 0, -21, 47.3, 14.9, 11.7, 24.2, 1.6, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
		{ 9, -3, 0.1, 0.1, -3, 0, 0, -20.9, 47.3, 14.8, 11.3, 24.3, 2.4, 5.2, 0, 4, -16.1, 10.9, 11.8, 0, -4, -16.1, 4.2, 0, 0, 1.6, 2.18, -0.12, -1.6, 2.16, -0.1 },
	} },
	ward = { every = 9.6, tools = { "ring_staff", "glass_post", "square_glass" }, keys = {
		{ 0, -4, 0, 0, -4, 0, 0, 20.4, 1.7, 85.2, -10.6, -4.3, 46.4, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 0.1, -3.9, 0.3, -0.3, -4, 0, 0, 19.7, 1.5, 86.6, -14.5, -7.5, 56.6, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.83, 1.86, -0.4, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 0.2, -3.8, 0.8, -0.4, -4, 0, 0, 18.7, 1.1, 88.2, -20, -13.3, 78.1, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.77, 2.03, -0.52, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 0.5, -4.4, -2.7, -0.1, -6.1, 9.1, 0, 25.7, 4.2, 79, 21.6, -21.1, 106.7, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.51, 2.79, -1.09, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 0.6, -5.2, -4.8, -0.2, -7.9, 12.5, 0, 29.9, 6.2, 74.3, 46.7, -21.1, 95.3, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.43, 3.02, -1.26, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 0.7, -6.1, -6.4, -0.2, -9.4, 14, 0, 32.7, 7.5, 71.2, 65.3, -21.1, 82, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.37, 3.19, -1.38, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 0.8, -6.7, -6.8, -0.1, -10, 14, 0, 32.9, 7.7, 71.6, 73.2, -21.6, 75.3, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 3.25, -1.43, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 1, -6.9, -5.9, 0, -10, 14, 0, 30.8, 7, 74.7, 72.5, -23.1, 77.7, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 3.25, -1.4, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0.05 },
		{ 1.1, -6.9, -5.4, 0.1, -10, 14, 0, 29.6, 6.5, 76.1, 67.1, -25.9, 88.6, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 3.24, -1.32, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 0.98, 0.17 },
		{ 1.2, -6.8, -5, 0.1, -10, 14, 0, 28.7, 6.1, 77.3, 57.8, -30.8, 105.7, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 3.2, -1.2, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 0.93, 0.36 },
		{ 1.3, -6.8, -4.5, 0.2, -10, 14, 0, 27.6, 5.6, 78.6, 42.9, -38.3, 126.4, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 3.12, -1.06, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 0.81, 0.58 },
		{ 1.4, -6.1, -0.9, 0.3, -10, 14, 0, 20.5, 2.2, 87.1, 21.2, -43.9, 135.1, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 2.98, -0.93, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 0.61, 0.79 },
		{ 1.5, -5.7, 2.1, 0, -10, 14, 0, 14.7, -0.4, 94.7, -3.7, -46.5, 135.2, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 2.78, -0.83, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 0.33, 0.94 },
		{ 1.6, -6.4, 0, -0.2, -10, 14, 0, 18.5, 1.9, 91.3, -32.9, -50.8, 135, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 2.55, -0.8, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 0, 1 },
		{ 1.7, -7.1, -4, 0, -10, 14, 0, 26.3, 5.4, 81.3, -42.4, -51.5, 122.5, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 2.32, -0.83, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -0.33, 0.94 },
		{ 1.8, -7.4, -7.1, 0.2, -10, 14, 0, 32.9, 7.8, 71.7, -27.8, -41.7, 100.6, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 2.12, -0.93, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -0.61, 0.79 },
		{ 1.9, -7.4, -8.2, 0.4, -10, 14, 0, 35.7, 8.6, 67.2, -5.5, -30.5, 73.7, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 1.98, -1.06, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -0.81, 0.58 },
		{ 2, -7.6, -9.2, 0.6, -10, 14, 0, 37.8, 9.2, 63.8, 15, -23.2, 46.7, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 1.9, -1.2, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -0.93, 0.36 },
		{ 2.1, -8, -10.7, 0.9, -10, 14, 0, 41.2, 10.2, 58.2, 31.3, -18.3, 24, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 1.86, -1.32, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -0.98, 0.17 },
		{ 2.2, -8.2, -12.3, 1.4, -9.4, 14, 0, 45.5, 11.2, 50.7, 41.3, -15, 10.1, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.35, 1.85, -1.4, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0.05 },
		{ 2.4, -7.1, -13, 2.1, -6.1, 9.1, 0, 49.7, 11.3, 41, 46.2, -13.9, 1.3, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.36, 1.85, -1.42, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 2.5, -5.8, -10.8, 2, -4.6, 4.9, 0, 45.1, 9.7, 47.1, 43.6, -15.3, 0.2, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.4, 1.84, -1.32, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 2.8, -3.5, 1.6, -0.8, -4, 0, 0, 17.4, 0.7, 90.5, 28.6, -18.1, 0, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.67, 1.82, -0.73, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3, -3.5, 3.9, -2.2, -4, 2.5, 0, 13, -0.2, 100, 19.4, -9.9, 0, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.83, 1.8, -0.4, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3.2, -3.8, 2.7, -1.5, -4, 17, 0, 15, 0.3, 95.8, 2.5, -6.3, 27.3, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3.3, -3.9, 1.3, -0.5, -4, 25.2, 0, 17.6, 0.8, 90.1, -5.7, -5.2, 40, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3.4, -3.6, 0.4, -0.1, -4, 31.5, 0, 25.3, 1.4, 93.8, -9, -4.6, 44.4, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.73, -0.95, -1.85, 1.8, -0.35, 1.85, 3.35, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3.5, -3.4, 0.2, 0, -4, 34, 0, 31, 1.5, 95.3, -9.8, -4.4, 45.3, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.83, -0.95, -1.85, 1.8, -0.35, 1.85, 3.46, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3.6, -3.4, 0, 0, -4, 34, 0, 31.3, 1.6, 95, -10.1, -4.3, 45.5, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.83, -0.95, -1.85, 1.8, -0.35, 1.85, 3.46, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3.7, -3.6, -0.1, -0.1, -4, 34, 0, 26.2, 1.7, 92.5, -10.3, -4.3, 45.7, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.73, -0.95, -1.85, 1.8, -0.35, 1.85, 3.35, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3.8, -4, 0.1, -0.1, -4, 34, 0, 20.1, 1.6, 85.8, -10.2, -4.4, 45.8, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 3.9, -4, 0, 0, -4, 34, 0, 20.3, 1.6, 85.4, -10.4, -4.3, 46.2, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 4.1, -3.5, -0.1, 0, -4, 34, 0, 29.2, 1.7, 93.8, -10.5, -4.3, 46.2, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.79, -0.95, -1.85, 1.8, -0.35, 1.85, 3.41, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 4.2, -3.4, 0, 0, -4, 34, 0, 32.1, 1.6, 95, -10.3, -4.3, 45.8, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.85, -0.95, -1.85, 1.8, -0.35, 1.85, 3.47, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 4.3, -3.5, -0.1, 0, -4, 34, 0, 29.2, 1.7, 94, -10.3, -4.3, 45.7, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.79, -0.95, -1.85, 1.8, -0.35, 1.85, 3.41, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 4.5, -4, 0.1, -0.1, -4, 34, 0, 20.2, 1.6, 85.7, -10.2, -4.4, 46, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 4.7, -3.9, 0.1, -0.1, -4, 34, 0, 20, 1.6, 86, -10.2, -1.3, 52.2, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.87, 1.85, -0.38, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 4.9, -3.9, 1.8, -0.1, -3.4, 34, 0, 16.5, -0.1, 90.2, 0.4, 7.5, 74.1, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.98, 2.16, -0.56, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 5.2, -4.3, 5.1, 0.3, -1.6, 34, 0, 9.7, -3.9, 97.8, 57.3, 11.6, 48.2, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -2.19, 2.77, -0.9, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 5.3, -4.5, 5.1, 0.4, -1.2, 34, 0, 9.6, -4, 97.9, 75.1, 12.8, 28.7, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -2.23, 2.9, -0.97, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 5.5, -4.6, 5.3, 0.5, -1, 34, 0, 9.2, -4.3, 98.3, 88.4, 12.9, 9, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -2.25, 2.95, -1, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 7.6, -4.5, 5.4, 0.4, -1.2, 34, 0, 9, -4.4, 98.5, 92.4, 12.8, 1.5, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -2.25, 2.95, -1, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 7.8, -3.6, 8.1, -0.2, -2.2, 34, 0, 4.5, -6.9, 104.1, 85.6, 9, 0.6, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -2.21, 2.83, -0.93, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 8.1, -2.4, 13.6, -2.4, -3.8, 31.5, 0, -4.9, -11.7, 118.6, 59.8, -0.7, 0, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -2.05, 2.38, -0.68, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 8.4, -3.3, 7.8, -3.2, -4, 8.8, 0, 5.5, -3.3, 111.3, 28.7, -4.8, 0, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.89, 1.92, -0.42, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 8.6, -3.6, 3.9, -2.3, -4, 0, 0, 13, -0.1, 100.5, 18.3, -7.2, 0, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 8.9, -4, 0.5, -0.2, -4, 0, 0, 19.2, 1.3, 87.2, -8.8, -4.7, 44.2, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 9.5, -4, 0, 0, -4, 0, 0, 20.4, 1.7, 85.2, -10.6, -4.3, 46.4, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, -1, 0 },
		{ 9.6, -4, 0, 0, -4, 0, 0, 20.4, 1.7, 85.2, -10.6, -4.3, 46.4, 8.5, 0, 5, -25.6, 17.1, 18.6, 0, -5, -25.6, 7, 0, 0, 1.85, 2.55, -0.95, -1.85, 1.8, -0.35, 1.85, 3.17, -0.95, 1, 0, 0, 0, 1, 0, -1.35, 0, -1.55, 1, 0, 0, 0, 1, 0, -1.35, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
	} },
}
]=] },
	{ where = "shared", name = "LifeCraftThree", known = { 161049567, 277383155, 1467466314 }, fresh = true, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: work with tools as it was solved (hammer, mallet, broom, rake, coin and trowel, in every town; the brewers' vat and grain; Axholm's yard and garden): where the body, the hands and the tool are at every moment. Made by
--   tools/build_life_craft.py: never edit by hand. In four modules, because Roblox refuses a script of 200,000 characters or more.
-- Dependencies: none (pure data); read it through LifeCraft. LifeActs unfolds it into keys. Studs and degrees, x right, y up from the ground, z back, from the spot they stand on.
-- Public API: LifeCraftThree[act] = { every, tools, free = hands that hold nothing (R, L)?, keys = { { at, W 3, N 3, RS 2, RE, LS 2, LE, RH 3, RK, RA, LH 3, LK, LA,
--   go x z, right hand 3, left hand 3, per tool: middle 3, its x 3, its y 3, trunk turned? } } }.
return {
	hammer = { every = 4.2, tools = { "hammer", "iron" }, keys = {
		{ 0, 1.1, -5.7, 1.4, -16, -4, 0, 36.6, 79, 114.7, 35.8, -51.7, 62.1, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.15, -0.64, -0.72, 2.6, -1.2, 0.73, 3.15, -0.64, -0.9, 0, 0.43, 0.42, 0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.1, 1.1, -5.7, 1.4, -16, -4, 0, 36.6, 79, 114.8, 35.9, -51.7, 62, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.15, -0.64, -0.72, 2.6, -1.2, 0.73, 3.15, -0.64, -0.9, 0, 0.43, 0.42, 0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.15, 1.1, -5.8, 1.3, -16.1, -4, 0, 36.6, 78.7, 116.1, 35.4, -51.7, 62.8, 9.1, 0, 6, -25.8, 16.7, 18.3, 0, -5, -25.8, 7.5, 0, 0, 0.75, 3.16, -0.63, -0.72, 2.6, -1.2, 0.75, 3.16, -0.63, -0.9, -0.03, 0.43, 0.42, 0.15, 0.89, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.2, 0.9, -6.3, 1.3, -16.4, -4, 0, 36.8, 78.1, 119.8, 34, -51.7, 64.9, 8.9, 0, 6, -25.4, 16.6, 18.1, 0, -5, -25.4, 7.3, 0, 0, 0.81, 3.18, -0.62, -0.72, 2.6, -1.2, 0.81, 3.18, -0.62, -0.9, -0.09, 0.42, 0.42, 0, 0.91, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.25, 0.6, -6.7, 1.1, -16.9, -4, 0, 37.7, 77.3, 124.8, 32.4, -51.8, 67.5, 8.6, 0, 6, -24.9, 16.3, 17.8, 0, -5, -24.9, 7.1, 0, 0, 0.88, 3.21, -0.61, -0.72, 2.6, -1.2, 0.88, 3.21, -0.61, -0.9, -0.19, 0.39, 0.42, -0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.35, -0.2, -7, 0.6, -17.9, -4, 0, 44.7, 75.9, 135, 30.5, -52.1, 70.8, 7.8, 0, 6, -23.5, 15.6, 17.1, 0, -5, -23.5, 6.4, 0, 0, 1.06, 3.28, -0.58, -0.72, 2.6, -1.2, 1.06, 3.28, -0.58, -0.9, -0.36, 0.24, 0.42, -0.63, 0.66, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.4, -0.6, -7.4, -0.5, -18.4, -4, 0, 52.7, 75.2, 135.2, 28.2, -51.9, 73.2, 7.5, 0, 6, -22.8, 15.3, 16.7, 0, -5, -22.8, 6.1, 0, 0, 1.15, 3.31, -0.57, -0.72, 2.6, -1.2, 1.15, 3.31, -0.57, -0.9, -0.41, 0.14, 0.42, -0.77, 0.48, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.45, -0.7, -7.5, -0.9, -18.8, -4, 0, 58, 73.5, 135.2, 27.6, -51.8, 73.7, 7.2, 0, 6, -22.3, 15.1, 16.4, 0, -5, -22.3, 5.9, 0, 0, 1.21, 3.33, -0.56, -0.72, 2.6, -1.2, 1.21, 3.34, -0.56, -0.9, -0.43, 0.06, 0.42, -0.84, 0.33, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.5, -0.6, -7.5, -0.7, -19, -4, 0, 59.6, 71.1, 135.2, 27.8, -51.7, 73.2, 7.1, 0, 6, -22, 14.9, 16.3, 0, -5, -22, 5.8, 0, 0, 1.25, 3.35, -0.55, -0.72, 2.6, -1.2, 1.25, 3.35, -0.55, -0.9, -0.43, 0.02, 0.42, -0.87, 0.24, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.55, -0.7, -7.5, -0.8, -18.8, -4, 0, 58.6, 72.8, 135.2, 27.6, -51.8, 73.6, 7.2, 0, 6, -22.2, 15, 16.4, 0, -5, -22.2, 5.8, 0, 0, 1.22, 3.34, -0.56, -0.72, 2.6, -1.2, 1.22, 3.34, -0.55, -0.9, -0.43, 0.05, 0.42, -0.85, 0.3, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.6, -0.3, -7.2, 0.6, -17.9, -4, 0, 44.3, 76, 134.4, 30, -52.2, 71.6, 7.9, 0, 6, -23.6, 15.7, 17.1, 0, -5, -23.6, 6.5, 0, 0, 1.05, 3.27, -0.58, -0.72, 2.6, -1.2, 1.05, 3.28, -0.58, -0.9, -0.35, 0.25, 0.42, -0.61, 0.68, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 0.65, 1, -5.9, 1.5, -16, -4, 0, 36.7, 79.1, 114.8, 35.1, -51.8, 63.7, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.15, -0.64, -0.72, 2.6, -1.2, 0.73, 3.15, -0.64, -0.9, 0, 0.43, 0.42, 0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.2, 1.1, -5.7, 1.4, -16, -4, 0, 36.6, 79, 114.8, 35.9, -51.7, 61.9, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.15, -0.64, -0.72, 2.6, -1.2, 0.73, 3.15, -0.64, -0.9, 0, 0.43, 0.42, 0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.25, 1.1, -5.8, 1.3, -16.1, -4, 0, 36.6, 78.7, 116.1, 35.4, -51.7, 62.8, 9.1, 0, 6, -25.8, 16.7, 18.3, 0, -5, -25.8, 7.5, 0, 0, 0.75, 3.16, -0.63, -0.72, 2.6, -1.2, 0.75, 3.16, -0.63, -0.9, -0.03, 0.43, 0.42, 0.15, 0.89, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.3, 0.9, -6.3, 1.3, -16.4, -4, 0, 36.8, 78.1, 119.8, 34, -51.7, 64.9, 8.9, 0, 6, -25.4, 16.6, 18.1, 0, -5, -25.4, 7.3, 0, 0, 0.81, 3.18, -0.62, -0.72, 2.6, -1.2, 0.81, 3.18, -0.62, -0.9, -0.09, 0.42, 0.42, 0, 0.91, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.35, 0.6, -6.7, 1.1, -16.9, -4, 0, 37.7, 77.3, 124.8, 32.4, -51.8, 67.5, 8.6, 0, 6, -24.9, 16.3, 17.8, 0, -5, -24.9, 7.1, 0, 0, 0.88, 3.21, -0.61, -0.72, 2.6, -1.2, 0.88, 3.21, -0.61, -0.9, -0.19, 0.39, 0.42, -0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.45, -0.2, -7, 0.6, -17.9, -4, 0, 44.7, 75.9, 135, 30.5, -52.1, 70.8, 7.8, 0, 6, -23.5, 15.6, 17.1, 0, -5, -23.5, 6.4, 0, 0, 1.06, 3.28, -0.58, -0.72, 2.6, -1.2, 1.06, 3.28, -0.58, -0.9, -0.36, 0.24, 0.42, -0.63, 0.66, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.5, -0.6, -7.4, -0.5, -18.4, -4, 0, 52.7, 75.2, 135.2, 28.2, -51.9, 73.2, 7.5, 0, 6, -22.8, 15.3, 16.7, 0, -5, -22.8, 6.1, 0, 0, 1.15, 3.31, -0.57, -0.72, 2.6, -1.2, 1.15, 3.31, -0.57, -0.9, -0.41, 0.14, 0.42, -0.77, 0.48, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.55, -0.7, -7.5, -0.9, -18.8, -4, 0, 58, 73.5, 135.2, 27.6, -51.8, 73.7, 7.2, 0, 6, -22.3, 15.1, 16.4, 0, -5, -22.3, 5.9, 0, 0, 1.21, 3.33, -0.56, -0.72, 2.6, -1.2, 1.21, 3.34, -0.56, -0.9, -0.43, 0.06, 0.42, -0.84, 0.33, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.6, -0.6, -7.5, -0.7, -19, -4, 0, 59.6, 71.1, 135.2, 27.8, -51.7, 73.2, 7.1, 0, 6, -22, 14.9, 16.3, 0, -5, -22, 5.8, 0, 0, 1.25, 3.35, -0.55, -0.72, 2.6, -1.2, 1.25, 3.35, -0.55, -0.9, -0.43, 0.02, 0.42, -0.87, 0.24, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.65, -0.7, -7.5, -0.8, -18.8, -4, 0, 58.6, 72.8, 135.2, 27.6, -51.8, 73.6, 7.2, 0, 6, -22.2, 15, 16.4, 0, -5, -22.2, 5.8, 0, 0, 1.22, 3.34, -0.56, -0.72, 2.6, -1.2, 1.22, 3.34, -0.55, -0.9, -0.43, 0.05, 0.42, -0.85, 0.3, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.7, -0.3, -7.2, 0.6, -17.9, -4, 0, 44.3, 76, 134.4, 30, -52.2, 71.6, 7.9, 0, 6, -23.6, 15.7, 17.1, 0, -5, -23.6, 6.5, 0, 0, 1.05, 3.27, -0.58, -0.72, 2.6, -1.2, 1.05, 3.28, -0.58, -0.9, -0.35, 0.25, 0.42, -0.61, 0.68, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 1.75, 1, -5.9, 1.5, -16, -4, 0, 36.7, 79.1, 114.8, 35.1, -51.8, 63.7, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.15, -0.64, -0.72, 2.6, -1.2, 0.73, 3.15, -0.64, -0.9, 0, 0.43, 0.42, 0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.3, 1.1, -5.7, 1.4, -16, -4, 0, 36.6, 79, 114.8, 35.9, -51.7, 61.9, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.15, -0.64, -0.72, 2.6, -1.2, 0.73, 3.15, -0.64, -0.9, 0, 0.43, 0.42, 0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.35, 1.1, -5.8, 1.3, -16.1, -4, 0, 36.6, 78.7, 116.1, 35.4, -51.7, 62.8, 9.1, 0, 6, -25.8, 16.7, 18.3, 0, -5, -25.8, 7.5, 0, 0, 0.75, 3.16, -0.63, -0.72, 2.6, -1.2, 0.75, 3.16, -0.63, -0.9, -0.03, 0.43, 0.42, 0.15, 0.89, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.4, 0.9, -6.3, 1.3, -16.4, -4, 0, 36.8, 78.1, 119.8, 34, -51.7, 64.9, 8.9, 0, 6, -25.4, 16.6, 18.1, 0, -5, -25.4, 7.3, 0, 0, 0.81, 3.18, -0.62, -0.72, 2.6, -1.2, 0.81, 3.18, -0.62, -0.9, -0.09, 0.42, 0.42, 0, 0.91, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.45, 0.6, -6.7, 1.1, -16.9, -4, 0, 37.7, 77.3, 124.8, 32.4, -51.8, 67.5, 8.6, 0, 6, -24.9, 16.3, 17.8, 0, -5, -24.9, 7.1, 0, 0, 0.88, 3.21, -0.61, -0.72, 2.6, -1.2, 0.88, 3.21, -0.61, -0.9, -0.19, 0.39, 0.42, -0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.55, -0.2, -7, 0.6, -17.9, -4, 0, 44.7, 75.9, 135, 30.5, -52.1, 70.8, 7.8, 0, 6, -23.5, 15.6, 17.1, 0, -5, -23.5, 6.4, 0, 0, 1.06, 3.28, -0.58, -0.72, 2.6, -1.2, 1.06, 3.28, -0.58, -0.9, -0.36, 0.24, 0.42, -0.63, 0.66, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.6, -0.6, -7.4, -0.5, -18.4, -4, 0, 52.7, 75.2, 135.2, 28.2, -51.9, 73.2, 7.5, 0, 6, -22.8, 15.3, 16.7, 0, -5, -22.8, 6.1, 0, 0, 1.15, 3.31, -0.57, -0.72, 2.6, -1.2, 1.15, 3.31, -0.57, -0.9, -0.41, 0.14, 0.42, -0.77, 0.48, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.65, -0.7, -7.5, -0.9, -18.8, -4, 0, 58, 73.5, 135.2, 27.6, -51.8, 73.7, 7.2, 0, 6, -22.3, 15.1, 16.4, 0, -5, -22.3, 5.9, 0, 0, 1.21, 3.33, -0.56, -0.72, 2.6, -1.2, 1.21, 3.34, -0.56, -0.9, -0.43, 0.06, 0.42, -0.84, 0.33, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.7, -0.6, -7.5, -0.7, -19, -4, 0, 59.6, 71.1, 135.2, 27.8, -51.7, 73.2, 7.1, 0, 6, -22, 14.9, 16.3, 0, -5, -22, 5.8, 0, 0, 1.25, 3.35, -0.55, -0.72, 2.6, -1.2, 1.25, 3.35, -0.55, -0.9, -0.43, 0.02, 0.42, -0.87, 0.24, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.75, -0.7, -7.5, -0.8, -18.8, -4, 0, 58.6, 72.8, 135.2, 27.6, -51.8, 73.6, 7.2, 0, 6, -22.2, 15, 16.4, 0, -5, -22.2, 5.8, 0, 0, 1.22, 3.34, -0.56, -0.72, 2.6, -1.2, 1.22, 3.34, -0.55, -0.9, -0.43, 0.05, 0.42, -0.85, 0.3, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.8, -0.3, -7.2, 0.6, -17.9, -4, 0, 44.3, 76, 134.4, 30, -52.2, 71.6, 7.9, 0, 6, -23.6, 15.7, 17.1, 0, -5, -23.6, 6.5, 0, 0, 1.05, 3.27, -0.58, -0.72, 2.6, -1.2, 1.05, 3.28, -0.58, -0.9, -0.35, 0.25, 0.42, -0.61, 0.68, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 2.85, 1, -5.9, 1.5, -16, -4, 0, 36.7, 79.1, 114.8, 35.1, -51.8, 63.7, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.15, -0.64, -0.72, 2.6, -1.2, 0.73, 3.15, -0.64, -0.9, 0, 0.43, 0.42, 0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 3.1, 1.8, -6.1, 1.4, -16, -2.4, 0, 37.7, 79.2, 114.5, 34.8, -51.7, 63.9, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.17, -0.61, -0.72, 2.62, -1.19, 0.73, 3.17, -0.61, -0.9, -0.01, 0.43, 0.42, 0.17, 0.89, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 3.35, 4.4, -8, 1.7, -16, 4, 0, 43.1, 80.1, 112.7, 29.8, -52.1, 72.3, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.25, -0.52, -0.72, 2.68, -1.15, 0.73, 3.25, -0.52, -0.9, -0.07, 0.42, 0.42, 0.04, 0.91, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 4, 3.7, -7.7, 1.6, -16, 2.4, 0, 41.8, 79.9, 113, 30.6, -52, 71, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.23, -0.54, -0.72, 2.66, -1.16, 0.73, 3.23, -0.54, -0.9, -0.06, 0.43, 0.42, 0.08, 0.9, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
		{ 4.2, 1.1, -5.8, 1.3, -16, -4, 0, 36.8, 79, 114.5, 35.5, -51.7, 62.7, 9.1, 0, 6, -25.9, 16.8, 18.4, 0, -5, -25.9, 7.6, 0, 0, 0.73, 3.15, -0.64, -0.72, 2.6, -1.2, 0.73, 3.15, -0.64, -0.9, 0, 0.43, 0.42, 0.2, 0.88, 0.25, 2.56, -1.85, 0.98, 0, -0.21, 0, 1, 0 },
	} },
	knock = { every = 4.6, tools = { "mallet" }, keys = {
		{ 0, -7, 6, 0, -8, -8, 0, -18.3, 48.6, 104, 32.9, -43.1, 56.5, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
		{ 0.1, -6.6, 5.6, 0, -8.1, -8, 0, -19.4, 48.2, 106.7, 32.7, -42.8, 56.4, 8.7, 0, 6, -23.4, 14.7, 16.1, 0, -5, -23.4, 7.3, 0, 0, 0.77, 2.89, -0.95, -0.62, 2.95, -1.3, 0.77, 2.89, -0.95, -0.94, -0.19, 0.29, 0.34, -0.46, 0.82 },
		{ 0.2, -4.8, 3.4, 0, -8.9, -8, 0, -24.5, 44.1, 122.4, 31.5, -41.2, 55.4, 8.3, 0, 6, -22.5, 14.3, 15.6, 0, -5, -22.5, 6.9, 0, 0, 0.91, 3.12, -0.88, -0.62, 2.95, -1.3, 0.91, 3.12, -0.88, -0.94, -0.27, 0.21, 0.34, -0.69, 0.63 },
		{ 0.3, -2.1, 0.2, 0.1, -9.9, -8, 0, -16.6, 33, 135.1, 29.7, -38.7, 53.9, 7.6, 0, 6, -21.3, 13.7, 15, 0, -5, -21.3, 6.3, 0, 0, 1.1, 3.43, -0.79, -0.62, 2.95, -1.3, 1.1, 3.43, -0.79, -0.94, -0.33, 0.08, 0.34, -0.9, 0.28 },
		{ 0.4, 0, -2.3, 0.2, -10.8, -8, 0, 4.4, 21.5, 135.1, 28.2, -36.8, 52.7, 7.1, 0, 6, -20.3, 13.2, 14.4, 0, -5, -20.3, 5.9, 0, 0, 1.26, 3.68, -0.72, -0.62, 2.95, -1.3, 1.26, 3.68, -0.72, -0.94, -0.34, -0.04, 0.34, -0.94, -0.05 },
		{ 0.45, 0.2, -2.4, 0.1, -11, -8, 0, 9.8, 18.9, 135, 28.3, -36.7, 52.2, 7, 0, 6, -20, 13.1, 14.3, 0, -5, -20, 5.8, 0, 0, 1.3, 3.74, -0.7, -0.62, 2.95, -1.3, 1.3, 3.74, -0.7, -0.94, -0.33, -0.07, 0.34, -0.93, -0.13 },
		{ 0.5, 0.1, -2.4, 0.1, -10.8, -8, 0, 6.2, 20.8, 135.1, 28.2, -36.8, 52.5, 7, 0, 6, -20.2, 13.2, 14.4, 0, -5, -20.2, 5.8, 0, 0, 1.27, 3.7, -0.71, -0.62, 2.95, -1.3, 1.27, 3.7, -0.71, -0.94, -0.34, -0.05, 0.34, -0.94, -0.08 },
		{ 0.55, -2.3, 0.3, 0, -9.9, -8, 0, -17.4, 34, 134.8, 29.6, -38.8, 54.2, 7.7, 0, 6, -21.4, 13.7, 15, 0, -5, -21.4, 6.4, 0, 0, 1.09, 3.41, -0.8, -0.62, 2.95, -1.3, 1.09, 3.41, -0.8, -0.94, -0.33, 0.09, 0.34, -0.89, 0.3 },
		{ 0.6, -7.1, 6.2, -0.1, -8, -8, 0, -19, 48.8, 104.8, 33.1, -43.3, 56.4, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
		{ 0.85, -7, 6, 0, -8, -8, 0, -18.2, 48.6, 104, 32.9, -43.1, 56.5, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
		{ 0.9, -6.6, 5.6, 0, -8.1, -8, 0, -19.4, 48.2, 106.7, 32.7, -42.8, 56.4, 8.7, 0, 6, -23.4, 14.7, 16.1, 0, -5, -23.4, 7.3, 0, 0, 0.77, 2.89, -0.95, -0.62, 2.95, -1.3, 0.77, 2.89, -0.95, -0.94, -0.19, 0.29, 0.34, -0.46, 0.82 },
		{ 1, -4.8, 3.4, 0, -8.9, -8, 0, -24.5, 44.1, 122.4, 31.5, -41.2, 55.4, 8.3, 0, 6, -22.5, 14.3, 15.6, 0, -5, -22.5, 6.9, 0, 0, 0.91, 3.12, -0.88, -0.62, 2.95, -1.3, 0.91, 3.12, -0.88, -0.94, -0.27, 0.21, 0.34, -0.69, 0.63 },
		{ 1.1, -2.1, 0.2, 0.1, -9.9, -8, 0, -16.6, 33, 135.1, 29.7, -38.7, 53.9, 7.6, 0, 6, -21.3, 13.7, 15, 0, -5, -21.3, 6.3, 0, 0, 1.1, 3.43, -0.79, -0.62, 2.95, -1.3, 1.1, 3.43, -0.79, -0.94, -0.33, 0.08, 0.34, -0.9, 0.28 },
		{ 1.2, 0, -2.3, 0.2, -10.8, -8, 0, 4.4, 21.5, 135.1, 28.2, -36.8, 52.7, 7.1, 0, 6, -20.3, 13.2, 14.4, 0, -5, -20.3, 5.9, 0, 0, 1.26, 3.68, -0.72, -0.62, 2.95, -1.3, 1.26, 3.68, -0.72, -0.94, -0.34, -0.04, 0.34, -0.94, -0.05 },
		{ 1.25, 0.2, -2.4, 0.1, -11, -8, 0, 9.8, 18.9, 135, 28.3, -36.7, 52.2, 7, 0, 6, -20, 13.1, 14.3, 0, -5, -20, 5.8, 0, 0, 1.3, 3.74, -0.7, -0.62, 2.95, -1.3, 1.3, 3.74, -0.7, -0.94, -0.33, -0.07, 0.34, -0.93, -0.13 },
		{ 1.3, 0.1, -2.4, 0.1, -10.8, -8, 0, 6.2, 20.8, 135.1, 28.2, -36.8, 52.5, 7, 0, 6, -20.2, 13.2, 14.4, 0, -5, -20.2, 5.8, 0, 0, 1.27, 3.7, -0.71, -0.62, 2.95, -1.3, 1.27, 3.7, -0.71, -0.94, -0.34, -0.05, 0.34, -0.94, -0.08 },
		{ 1.35, -2.3, 0.3, 0, -9.9, -8, 0, -17.4, 34, 134.8, 29.6, -38.8, 54.2, 7.7, 0, 6, -21.4, 13.7, 15, 0, -5, -21.4, 6.4, 0, 0, 1.09, 3.41, -0.8, -0.62, 2.95, -1.3, 1.09, 3.41, -0.8, -0.94, -0.33, 0.09, 0.34, -0.89, 0.3 },
		{ 1.4, -7.1, 6.2, -0.1, -8, -8, 0, -19, 48.8, 104.8, 33.1, -43.3, 56.4, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
		{ 1.65, -7, 6, 0, -8, -8, 0, -18.2, 48.6, 104, 32.9, -43.1, 56.5, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
		{ 1.7, -6.6, 5.6, 0, -8.1, -8, 0, -19.4, 48.2, 106.7, 32.7, -42.8, 56.4, 8.7, 0, 6, -23.4, 14.7, 16.1, 0, -5, -23.4, 7.3, 0, 0, 0.77, 2.89, -0.95, -0.62, 2.95, -1.3, 0.77, 2.89, -0.95, -0.94, -0.19, 0.29, 0.34, -0.46, 0.82 },
		{ 1.8, -4.8, 3.4, 0, -8.9, -8, 0, -24.5, 44.1, 122.4, 31.5, -41.2, 55.4, 8.3, 0, 6, -22.5, 14.3, 15.6, 0, -5, -22.5, 6.9, 0, 0, 0.91, 3.12, -0.88, -0.62, 2.95, -1.3, 0.91, 3.12, -0.88, -0.94, -0.27, 0.21, 0.34, -0.69, 0.63 },
		{ 1.9, -2.1, 0.2, 0.1, -9.9, -8, 0, -16.6, 33, 135.1, 29.7, -38.7, 53.9, 7.6, 0, 6, -21.3, 13.7, 15, 0, -5, -21.3, 6.3, 0, 0, 1.1, 3.43, -0.79, -0.62, 2.95, -1.3, 1.1, 3.43, -0.79, -0.94, -0.33, 0.08, 0.34, -0.9, 0.28 },
		{ 2, 0, -2.3, 0.2, -10.8, -8, 0, 4.4, 21.5, 135.1, 28.2, -36.8, 52.7, 7.1, 0, 6, -20.3, 13.2, 14.4, 0, -5, -20.3, 5.9, 0, 0, 1.26, 3.68, -0.72, -0.62, 2.95, -1.3, 1.26, 3.68, -0.72, -0.94, -0.34, -0.04, 0.34, -0.94, -0.05 },
		{ 2.05, 0.2, -2.4, 0.1, -11, -8, 0, 9.8, 18.9, 135, 28.3, -36.7, 52.2, 7, 0, 6, -20, 13.1, 14.3, 0, -5, -20, 5.8, 0, 0, 1.3, 3.74, -0.7, -0.62, 2.95, -1.3, 1.3, 3.74, -0.7, -0.94, -0.33, -0.07, 0.34, -0.93, -0.13 },
		{ 2.1, 0.1, -2.4, 0.1, -10.8, -8, 0, 6.2, 20.8, 135.1, 28.2, -36.8, 52.5, 7, 0, 6, -20.2, 13.2, 14.4, 0, -5, -20.2, 5.8, 0, 0, 1.27, 3.7, -0.71, -0.62, 2.95, -1.3, 1.27, 3.7, -0.71, -0.94, -0.34, -0.05, 0.34, -0.94, -0.08 },
		{ 2.15, -2.3, 0.3, 0, -9.9, -8, 0, -17.4, 34, 134.8, 29.6, -38.8, 54.2, 7.7, 0, 6, -21.4, 13.7, 15, 0, -5, -21.4, 6.4, 0, 0, 1.09, 3.41, -0.8, -0.62, 2.95, -1.3, 1.09, 3.41, -0.8, -0.94, -0.33, 0.09, 0.34, -0.89, 0.3 },
		{ 2.2, -7.1, 6.2, -0.1, -8, -8, 0, -19, 48.8, 104.8, 33.1, -43.3, 56.4, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
		{ 2.45, -7, 6, 0, -8, -8, 0, -18.2, 48.6, 104, 32.9, -43.1, 56.5, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
		{ 2.5, -6.6, 5.6, 0, -8.1, -8, 0, -19.4, 48.2, 106.7, 32.7, -42.8, 56.4, 8.7, 0, 6, -23.4, 14.7, 16.1, 0, -5, -23.4, 7.3, 0, 0, 0.77, 2.89, -0.95, -0.62, 2.95, -1.3, 0.77, 2.89, -0.95, -0.94, -0.19, 0.29, 0.34, -0.46, 0.82 },
		{ 2.6, -4.8, 3.4, 0, -8.9, -8, 0, -24.5, 44.1, 122.4, 31.5, -41.2, 55.4, 8.3, 0, 6, -22.5, 14.3, 15.6, 0, -5, -22.5, 6.9, 0, 0, 0.91, 3.12, -0.88, -0.62, 2.95, -1.3, 0.91, 3.12, -0.88, -0.94, -0.27, 0.21, 0.34, -0.69, 0.63 },
		{ 2.7, -2.1, 0.2, 0.1, -9.9, -8, 0, -16.6, 33, 135.1, 29.7, -38.7, 53.9, 7.6, 0, 6, -21.3, 13.7, 15, 0, -5, -21.3, 6.3, 0, 0, 1.1, 3.43, -0.79, -0.62, 2.95, -1.3, 1.1, 3.43, -0.79, -0.94, -0.33, 0.08, 0.34, -0.9, 0.28 },
		{ 2.8, 0, -2.3, 0.2, -10.8, -8, 0, 4.4, 21.5, 135.1, 28.2, -36.8, 52.7, 7.1, 0, 6, -20.3, 13.2, 14.4, 0, -5, -20.3, 5.9, 0, 0, 1.26, 3.68, -0.72, -0.62, 2.95, -1.3, 1.26, 3.68, -0.72, -0.94, -0.34, -0.04, 0.34, -0.94, -0.05 },
		{ 2.85, 0.2, -2.4, 0.1, -11, -8, 0, 9.8, 18.9, 135, 28.3, -36.7, 52.2, 7, 0, 6, -20, 13.1, 14.3, 0, -5, -20, 5.8, 0, 0, 1.3, 3.74, -0.7, -0.62, 2.95, -1.3, 1.3, 3.74, -0.7, -0.94, -0.33, -0.07, 0.34, -0.93, -0.13 },
		{ 2.9, 0.1, -2.4, 0.1, -10.8, -8, 0, 6.2, 20.8, 135.1, 28.2, -36.8, 52.5, 7, 0, 6, -20.2, 13.2, 14.4, 0, -5, -20.2, 5.8, 0, 0, 1.27, 3.7, -0.71, -0.62, 2.95, -1.3, 1.27, 3.7, -0.71, -0.94, -0.34, -0.05, 0.34, -0.94, -0.08 },
		{ 2.95, -2.3, 0.3, 0, -9.9, -8, 0, -17.4, 34, 134.8, 29.6, -38.8, 54.2, 7.7, 0, 6, -21.4, 13.7, 15, 0, -5, -21.4, 6.4, 0, 0, 1.09, 3.41, -0.8, -0.62, 2.95, -1.3, 1.09, 3.41, -0.8, -0.94, -0.33, 0.09, 0.34, -0.89, 0.3 },
		{ 3, -7.1, 6.2, -0.1, -8, -8, 0, -19, 48.8, 104.8, 33.1, -43.3, 56.4, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
		{ 3.2, -6.9, 5.9, 0, -8, -7.6, 0, -18.9, 49.1, 104.8, 33, -43.7, 56.8, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.86, -0.95, -0.61, 2.96, -1.3, 0.75, 2.86, -0.95, -0.94, -0.18, 0.29, 0.34, -0.43, 0.84 },
		{ 3.5, -6.9, 5.9, 0, -8, 0, 0, -32.5, 59.9, 118.7, 36.3, -53.1, 58.9, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.95, -0.84, -0.37, 3.07, -1.25, 0.75, 2.95, -0.84, -0.94, -0.22, 0.26, 0.34, -0.56, 0.76 },
		{ 4.35, -7, 6, 0, -8, -0.4, 0, -31.9, 59.2, 118.1, 36, -52.7, 58.9, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.95, -0.84, -0.38, 3.06, -1.25, 0.75, 2.95, -0.84, -0.94, -0.22, 0.26, 0.34, -0.55, 0.76 },
		{ 4.6, -7, 6, 0, -8, -8, 0, -18.5, 48.6, 104.3, 33, -43.2, 56.5, 8.8, 0, 6, -23.5, 14.7, 16.1, 0, -5, -23.5, 7.4, 0, 0, 0.75, 2.85, -0.96, -0.62, 2.95, -1.3, 0.75, 2.85, -0.96, -0.94, -0.17, 0.29, 0.34, -0.42, 0.84 },
	} },
	sweep = { every = 1.9, tools = { "broom" }, keys = {
		{ 0, -12.2, -4, 9.2, -14, -17, 0, 85.2, 86.8, 0.1, 52, -44.9, 0.1, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.74, 3.32, -0.85, -0.41, 2.36, -1.33, -0.45, 2.47, -1.27, 0.95, 0.32, 0, -0.29, 0.86, 0.43 },
		{ 0.2, -10.8, -4.7, 7.7, -14, -14.5, 0, 83.6, 87.5, 0.1, 50.4, -42.9, 0, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.7, 3.32, -0.81, -0.45, 2.36, -1.33, -0.48, 2.47, -1.27, 0.97, 0.25, 0, -0.22, 0.86, 0.47 },
		{ 0.5, -8.2, -9.9, 4, -14, -4.8, 0, 77.6, 88.5, 0.6, 44.6, -32.8, 0, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.54, 3.25, -0.75, -0.59, 2.31, -1.37, -0.59, 2.42, -1.29, 1, -0.06, 0, 0.05, 0.84, 0.55 },
		{ 0.8, -9.4, -8.1, 4.1, -14, 5.4, 0, 56.6, 83.7, 35.7, 44.8, -26.2, 0.1, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.41, 3.2, -0.86, -0.77, 2.27, -1.38, -0.73, 2.38, -1.32, 0.93, -0.37, 0, 0.33, 0.82, 0.47 },
		{ 1, -10.7, -7.6, 4, -14, 8.9, 0, 57.5, 81.4, 33.5, 45.2, -23.2, 0.1, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.38, 3.16, -0.93, -0.85, 2.25, -1.39, -0.79, 2.35, -1.33, 0.89, -0.46, 0, 0.42, 0.81, 0.41 },
		{ 1.2, -7.1, -3.4, 2.5, -14, 6.7, 0, 49.2, 82.1, 52.2, 46.7, -30.6, 0.2, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.34, 3.31, -0.82, -0.77, 2.41, -1.34, -0.72, 2.52, -1.28, 0.91, -0.42, 0, 0.38, 0.8, 0.46 },
		{ 1.4, -3.1, -0.5, 2.2, -14, -0.7, 0, 52.5, 86, 51.8, 48.3, -38.7, 0.2, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.44, 3.45, -0.64, -0.63, 2.55, -1.28, -0.61, 2.66, -1.21, 0.98, -0.21, 0, 0.17, 0.8, 0.57 },
		{ 1.6, -3.9, 1.5, 2.6, -14, -9.6, 0, 75.1, 87, 17.2, 50.4, -44.2, 0.2, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.63, 3.5, -0.63, -0.53, 2.58, -1.25, -0.54, 2.69, -1.18, 0.99, 0.11, 0, -0.09, 0.82, 0.56 },
		{ 1.8, -9.8, -0.2, 7.8, -14, -16, 0, 86.2, 86.1, 0.5, 52.9, -46.6, 0.1, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.75, 3.41, -0.79, -0.45, 2.46, -1.3, -0.48, 2.57, -1.24, 0.95, 0.3, 0, -0.27, 0.85, 0.46 },
		{ 1.9, -12.2, -4, 9.2, -14, -17, 0, 85.2, 86.8, 0.1, 52, -44.9, 0, 7.9, 0, 7, -23, 15.2, 16.6, 0, -6, -23, 6.5, 0, 0, -0.74, 3.32, -0.85, -0.41, 2.36, -1.33, -0.45, 2.47, -1.27, 0.95, 0.32, 0, -0.29, 0.86, 0.43 },
	} },
	rake = { every = 2.5, tools = { "rake" }, keys = {
		{ 0, -14.7, -10.7, 3.9, -10, 12, 0, 55.1, 87.9, 32, 53.1, -24.5, 0.1, 7.1, 0, 7, -24.8, 17.7, 19.2, 0, -5, -24.8, 5.6, 0, 0, -0.41, 3.03, -0.82, -0.67, 2.27, -1.57, -0.82, 1.83, -2.02, 0.95, 0, -0.32, -0.23, -0.69, -0.69 },
		{ 0.3, -11.5, -9.6, 3.7, -10.4, 12, 0, 51.9, 88, 38.9, 50.7, -27.2, 0, 7.1, 0, 7, -24.8, 17.7, 19.2, 0, -5, -24.8, 5.6, 0, 0, -0.4, 3.11, -0.77, -0.66, 2.33, -1.5, -0.81, 1.87, -1.94, 0.94, 0, -0.33, -0.23, -0.71, -0.67 },
		{ 1.1, 5.5, 3.3, 1.3, -13.4, 12, 0, 48.1, 81.7, 62.9, 45.3, -45.5, 1, 7.1, 0, 7, -24.8, 17.7, 19.2, 0, -5, -24.8, 5.6, 0, 0, -0.35, 3.6, -0.55, -0.6, 2.69, -1.11, -0.74, 2.15, -1.44, 0.91, 0, -0.4, -0.23, -0.83, -0.51 },
		{ 1.5, 7.6, 4.2, 1.2, -14, 12, 0, 50.2, 80.8, 67, 27.3, -48.4, 35.7, 7.1, 0, 7, -24.8, 17.7, 19.2, 0, -5, -24.8, 5.6, 0, 0, -0.33, 3.73, -0.5, -0.58, 2.79, -1.03, -0.73, 2.25, -1.34, 0.9, 0, -0.43, -0.23, -0.84, -0.48 },
		{ 1.7, 10, 3.4, 1.4, -13.4, 12, 0, 47.6, 82.2, 74.1, 24.5, -49.3, 43.4, 7.1, 0, 7, -24.8, 17.7, 19.2, 0, -5, -24.8, 5.6, 0, 0, -0.28, 3.77, -0.4, -0.55, 2.89, -1, -0.71, 2.37, -1.36, 0.91, 0, -0.41, -0.24, -0.8, -0.55 },
		{ 1.9, 9.8, 2.5, 1.3, -12.4, 12, 0, 41.9, 84.2, 75.1, 32.3, -47.1, 28, 7.1, 0, 7, -24.8, 17.7, 19.2, 0, -5, -24.8, 5.6, 0, 0, -0.28, 3.65, -0.38, -0.55, 2.84, -1.06, -0.71, 2.35, -1.47, 0.93, 0, -0.37, -0.25, -0.74, -0.62 },
		{ 2.2, -1.4, -4.6, 2.3, -10.8, 12, 0, 41.6, 88.4, 59.6, 47.5, -36, 0.8, 7.1, 0, 7, -24.8, 17.7, 19.2, 0, -5, -24.8, 5.6, 0, 0, -0.34, 3.31, -0.56, -0.61, 2.57, -1.33, -0.77, 2.13, -1.78, 0.94, 0, -0.33, -0.25, -0.68, -0.69 },
		{ 2.5, -14.8, -10.5, 4, -10, 12, 0, 54.4, 87.9, 33.4, 53.3, -24.7, 0.2, 7.1, 0, 7, -24.8, 17.7, 19.2, 0, -5, -24.8, 5.6, 0, 0, -0.41, 3.03, -0.82, -0.67, 2.27, -1.57, -0.82, 1.83, -2.02, 0.95, 0, -0.32, -0.23, -0.69, -0.69 },
	} },
	press = { every = 6.4, tools = { "coin" }, keys = {
		{ 0, -19.8, 1.4, 0.2, -6, 0, 0, -48.7, 28.1, 89.1, -6.8, -36.7, 92, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.42, 1.5, -0.35, -0.95, 1.62, -1.05, 1.42, 1.3, -0.35, 1, 0, 0, 0, 1, 0 },
		{ 0.3, -20.3, 1.4, 0.2, -6.1, -0.1, 0, -48.9, 28.4, 89.3, -7.2, -36.8, 92.8, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.42, 1.5, -0.35, -0.95, 1.62, -1.05, 1.42, 1.3, -0.35, 1, 0, 0, 0, 1, 0 },
		{ 0.4, -21.8, 1.3, 0.3, -6.3, -0.3, 0, -49.3, 29.4, 89.8, -8.1, -37.2, 95, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.42, 1.5, -0.36, -0.95, 1.61, -1.06, 1.32, 1.08, -0.46, 1, 0, 0, 0, 1, 0 },
		{ 0.6, -27.5, 4.1, 0, -6.9, -0.9, 0, -43, 28, 93.4, -7.5, -39.3, 99.1, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.32, 1.41, -0.56, -0.95, 1.59, -1.07, 1.22, 0.99, -0.66, 1, 0, 0, 0, 1, 0 },
		{ 1, -42.7, 8.1, -0.1, -8.7, -2.7, 0, 5.7, 21, 86.3, -11.9, -45.9, 115.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.96, 1.06, -1.35, -0.95, 1.54, -1.12, 0.86, 0.64, -1.45, 1, 0, 0, 0, 1, 0 },
		{ 1.1, -46.3, 9, 0, -9.1, -3.1, 0, 18.7, 20.7, 80.9, -13.4, -47.8, 119.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.88, 0.98, -1.54, -0.95, 1.53, -1.13, 0.77, 0.56, -1.64, 1, 0, 0, 0, 0.99, 0.12 },
		{ 1.2, -49.4, 9.7, 0, -9.5, -3.5, 0, 29.7, 20.6, 75.6, -15, -49.7, 123.3, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.81, 0.91, -1.69, -0.95, 1.52, -1.14, 0.7, 0.49, -1.79, 1, 0, 0, 0, 0.92, 0.4 },
		{ 1.3, -51.7, 10.2, 0, -9.7, -3.7, 0, 37.3, 20.7, 72, -16.5, -51.3, 126.3, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.76, 0.87, -1.79, -0.95, 1.51, -1.14, 0.66, 0.45, -1.89, 1, 0, 0, 0, 0.71, 0.71 },
		{ 1.4, -53.2, 10.2, 0, -9.9, -3.9, 0, 39.9, 21.2, 72, -17.9, -52.3, 128.5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.74, 0.85, -1.83, -0.95, 1.5, -1.15, 0.64, 0.43, -1.93, 1, 0, 0, 0, 0.4, 0.92 },
		{ 1.5, -53.9, 10.4, 0, -10, -4, 0, 41.3, 20.6, 69.2, -18.6, -52.9, 129.5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.74, 0.8, -1.83, -0.95, 1.5, -1.15, 0.64, 0.38, -1.93, 1, 0, 0, 0, 0.12, 0.99 },
		{ 1.6, -54.4, 10.8, -0.1, -10, -4, 0, 45.9, 18.6, 58.7, -18.4, -53.2, 129.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.74, 0.7, -1.83, -0.95, 1.5, -1.15, 0.64, 0.28, -1.93, 1, 0, 0, 0, 0, 1 },
		{ 1.8, -54.7, 11.3, -0.1, -10, -4, 0, 56.8, 16.1, 35.8, -18.1, -53.3, 129.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.74, 0.55, -1.83, -0.95, 1.5, -1.15, 0.62, 0.05, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 2.4, -56.7, 10.4, 0, -10, -4, 0, 62.3, 16.4, 27.8, -23.9, -56.3, 135, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.74, 0.48, -1.83, -0.95, 1.5, -1.15, 0.62, 0.04, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 2.8, -54, 10.2, 0, -10, -4, 0, 61.7, 16.7, 25.9, -18.9, -53, 129.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.74, 0.55, -1.83, -0.95, 1.5, -1.15, 0.62, 0.03, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 3.3, -56.7, 10.3, 0, -10, -4, 0, 62.5, 16.5, 27.4, -24, -56.3, 135, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.74, 0.48, -1.83, -0.95, 1.5, -1.15, 0.62, 0.02, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 3.7, -53.6, 9.8, 0, -10, -4, 0, 59.3, 16.7, 29, -19.2, -52.8, 129.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.76, 0.57, -1.81, -0.95, 1.5, -1.15, 0.62, 0.02, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 4.2, -53.6, 9.6, 0.1, -6, -4, 0, 17.4, 11.4, 90.1, -19.4, -52.8, 129.9, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.07, 0.88, -1.55, -0.95, 1.5, -1.15, 0.62, 0.02, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 4.5, -53, 9.7, 0, -6.9, -3.9, 0, 9.5, 11, 96.4, -18.8, -52.4, 128.9, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.11, 0.93, -1.47, -0.95, 1.5, -1.15, 0.62, 0.02, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 4.8, -43.9, 7.4, 0, -8.8, -2.8, 0, -4, 12, 90.8, -14.2, -46.6, 118.4, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.19, 1.07, -1.19, -0.95, 1.54, -1.12, 0.62, 0.02, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 4.9, -39.4, 6.3, 0, -8.3, -2.3, 0, -8.6, 12.6, 87.5, -12.4, -44.3, 113.4, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.22, 1.14, -1.07, -0.95, 1.55, -1.11, 0.62, -0.45, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 5, -34.8, 5.2, 0.1, -7.7, -1.7, 0, -13.3, 13.4, 84.6, -10.8, -42.2, 108.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.25, 1.2, -0.94, -0.95, 1.57, -1.09, 0.62, -0.45, -1.95, 1, 0, 0, 0, 0, 1 },
		{ 5.1, -30.3, 4.2, 0.1, -7.2, -1.2, 0, -18.3, 14.3, 82.8, -9.3, -40.4, 103.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.29, 1.26, -0.81, -0.95, 1.58, -1.08, 0.62, -0.45, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 5.2, -26.2, 3.2, 0.1, -6.7, -0.7, 0, -23.6, 15.4, 82.3, -8.2, -38.9, 98.8, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.32, 1.32, -0.69, -0.95, 1.6, -1.07, 0.62, -0.45, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 5.3, -22.9, 2.4, 0.2, -6.3, -0.3, 0, -29.1, 16.5, 83, -7.3, -37.8, 95.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.35, 1.38, -0.58, -0.95, 1.61, -1.06, 1.42, -0.5, -0.35, 1, 0, 0, 0, 1, 0 },
		{ 5.5, -19.9, 1.6, 0.2, -6, 0, 0, -40.5, 20, 86.8, -6.5, -36.8, 91.8, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.4, 1.47, -0.41, -0.95, 1.62, -1.05, 1.42, -0.5, -0.35, 1, 0, 0, 0, 1, 0 },
		{ 5.6, -19.8, 1.4, 0.3, -6, 0, 0, -45, 23.1, 88.2, -6.8, -36.8, 92.1, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.42, 1.49, -0.37, -0.95, 1.62, -1.05, 1.42, 1.3, -0.35, 1, 0, 0, 0, 1, 0 },
		{ 6.4, -19.8, 1.4, 0.2, -6, 0, 0, -48.6, 28.1, 89.1, -6.8, -36.7, 92, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.42, 1.5, -0.35, -0.95, 1.62, -1.05, 1.42, 1.3, -0.35, 1, 0, 0, 0, 1, 0 },
	} },
	lay = { every = 5.2, tools = { "trowel" }, keys = {
		{ 0, -13, 4, 0, -12, 4, 0, 11.4, 22.3, 104.5, 16.3, -38.3, 80.4, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.03, 2.15, -1.34, -0.8, 1.9, -1.25, 1.03, 2.16, -1.34, -0.84, -0.24, 0.49, 0.46, 0.2, 0.87 },
		{ 0.2, -12.9, 3.4, 0, -12, 3.1, 0, 12.7, 27, 102.9, 15.4, -38.1, 81.5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.94, 2.15, -1.34, -0.8, 1.9, -1.25, 0.94, 2.15, -1.34, -0.83, -0.24, 0.5, 0.46, 0.19, 0.86 },
		{ 0.6, -13, -0.1, 0, -12, -1.7, 0, 28.1, 47.3, 82.8, 10.1, -36.7, 87.9, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.48, 2.15, -1.36, -0.8, 1.9, -1.25, 0.48, 2.15, -1.36, -0.81, -0.24, 0.54, 0.5, 0.19, 0.84 },
		{ 0.9, -13.1, -2.7, 0.1, -12, -5.1, 0, 47.2, 57.2, 53.9, 6, -35.7, 92.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.15, 2.15, -1.38, -0.8, 1.9, -1.25, 0.15, 2.15, -1.38, -0.79, -0.24, 0.56, 0.53, 0.19, 0.83 },
		{ 1.1, -13.1, -3.7, 0, -12, -6, 0, 54.7, 59.3, 41.5, 4.7, -35.3, 94, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.06, 2.15, -1.39, -0.8, 1.9, -1.25, 0.06, 2.14, -1.38, -0.79, -0.24, 0.57, 0.54, 0.19, 0.82 },
		{ 1.2, -12.9, -3.8, 0, -12, -5.8, 0, 53.6, 58.9, 43.3, 4.5, -35.1, 93.9, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.09, 2.15, -1.38, -0.8, 1.9, -1.25, 0.09, 2.14, -1.38, -0.84, 0.24, 0.49, 0.53, 0.19, 0.82 },
		{ 1.5, -12.8, -2.1, -0.1, -12, -3, 0, 36.1, 51.7, 70.9, 7.3, -35.7, 90.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.35, 2.15, -1.37, -0.8, 1.9, -1.25, 0.35, 2.15, -1.37, -0.85, 0.24, 0.47, 0.51, 0.19, 0.84 },
		{ 1.9, -12.9, 2.2, 0, -12, 2.2, 0, 15.5, 32, 99.5, 13.6, -37.6, 83.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.85, 2.15, -1.35, -0.8, 1.9, -1.25, 0.85, 2.15, -1.35, -0.87, 0.24, 0.43, 0.47, 0.19, 0.86 },
		{ 2.1, -13, 3.7, 0, -12, 3.8, 0, 12, 23.7, 103.8, 15.7, -38.2, 81.1, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.01, 2.15, -1.34, -0.8, 1.9, -1.25, 1.01, 2.15, -1.34, -0.88, 0.24, 0.41, 0.46, 0.2, 0.87 },
		{ 2.2, -13, 3.9, 0, -12, 4, 0, 11.6, 22.4, 104.3, 16.1, -38.3, 80.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.03, 2.15, -1.34, -0.8, 1.9, -1.25, 1.03, 2.16, -1.34, -0.84, -0.24, 0.49, 0.46, 0.2, 0.87 },
		{ 2.4, -12.9, 3.4, 0, -12, 3.1, 0, 12.7, 27, 102.9, 15.4, -38.1, 81.5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.94, 2.15, -1.34, -0.8, 1.9, -1.25, 0.94, 2.15, -1.34, -0.83, -0.24, 0.5, 0.46, 0.19, 0.86 },
		{ 2.8, -13, -0.1, 0, -12, -1.7, 0, 28.1, 47.3, 82.8, 10.1, -36.7, 87.9, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.48, 2.15, -1.36, -0.8, 1.9, -1.25, 0.48, 2.15, -1.36, -0.81, -0.24, 0.54, 0.5, 0.19, 0.84 },
		{ 3.1, -13.1, -2.7, 0.1, -12, -5.1, 0, 47.2, 57.2, 53.9, 6, -35.7, 92.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.15, 2.15, -1.38, -0.8, 1.9, -1.25, 0.15, 2.15, -1.38, -0.79, -0.24, 0.56, 0.53, 0.19, 0.83 },
		{ 3.3, -13.1, -3.7, 0, -12, -6, 0, 54.7, 59.3, 41.5, 4.7, -35.3, 94, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.06, 2.15, -1.39, -0.8, 1.9, -1.25, 0.06, 2.14, -1.38, -0.79, -0.24, 0.57, 0.54, 0.19, 0.82 },
		{ 3.4, -12.9, -4.1, 0, -12, -6, 0, 55.3, 60.1, 46.1, 4.2, -35, 94.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.06, 2.24, -1.39, -0.8, 1.9, -1.25, 0.06, 2.24, -1.38, -0.79, -0.24, 0.57, 0.54, 0.19, 0.82 },
		{ 3.5, -13, -3.9, 0, -12, -6, 0, 54.9, 59.8, 44.9, 4.3, -35.1, 94.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.06, 2.21, -1.39, -0.8, 1.9, -1.25, 0.06, 2.2, -1.38, -0.79, -0.24, 0.57, 0.54, 0.19, 0.82 },
		{ 3.6, -12.9, -4, 0, -12, -6, 0, 55.3, 60.2, 47.6, 4.2, -35, 94.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.06, 2.26, -1.39, -0.8, 1.9, -1.25, 0.06, 2.26, -1.38, -0.79, -0.24, 0.57, 0.54, 0.19, 0.82 },
		{ 3.7, -13.1, -3.8, 0, -12, -6, 0, 54.7, 59.5, 42.8, 4.5, -35.2, 94.1, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.06, 2.17, -1.39, -0.8, 1.9, -1.25, 0.06, 2.17, -1.38, -0.79, -0.24, 0.57, 0.54, 0.19, 0.82 },
		{ 3.9, -12.4, -3.7, -0.1, -11.4, -5, 0, 46.2, 57.4, 55.8, 5.2, -34.9, 92.5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.17, 2.17, -1.36, -0.8, 1.9, -1.25, 0.17, 2.17, -1.36, -0.8, -0.21, 0.56, 0.53, 0.19, 0.83 },
		{ 4.3, -9.9, 0.6, -0.1, -6, 0.5, 0, 9.7, 42.4, 115.5, 14.2, -35.6, 79, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.79, 2.37, -1.15, -0.8, 1.9, -1.25, 0.79, 2.37, -1.15, -0.87, 0, 0.49, 0.49, 0.19, 0.85 },
		{ 4.5, -10, 2.9, 0, -6, 3, 0, 3.3, 28.7, 122.8, 17.5, -36.7, 75, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.03, 2.37, -1.14, -0.8, 1.9, -1.25, 1.03, 2.37, -1.14, -0.88, 0, 0.47, 0.46, 0.19, 0.86 },
		{ 4.7, -10, 3.9, 0, -6, 4, 0, 2.1, 21.7, 124, 19.1, -37.2, 73.1, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.13, 2.38, -1.14, -0.8, 1.9, -1.25, 1.13, 2.38, -1.14, -0.89, 0, 0.46, 0.46, 0.2, 0.87 },
		{ 4.9, -10.3, 4, 0, -6.6, 4, 0, 2.7, 21.7, 122.4, 19, -37.3, 73.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.12, 2.35, -1.16, -0.8, 1.9, -1.25, 1.12, 2.35, -1.16, -0.88, -0.02, 0.47, 0.46, 0.2, 0.87 },
		{ 5.2, -13, 4.3, 0, -12, 4, 0, 11, 22.2, 105.1, 16.7, -38.5, 80, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 1.03, 2.15, -1.34, -0.8, 1.9, -1.25, 1.03, 2.16, -1.34, -0.84, -0.24, 0.49, 0.46, 0.2, 0.87 },
	} },
	vat = { every = 5, tools = { "paddle_blade", "paddle_shaft" }, keys = {
		{ 0, -3, -3, 0, -7, 6, 0, 26.8, 57, 93.8, 27.4, -25.6, 42.8, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.91, 2.75, -1, -1.35, 2.14, -1.2, 0.9, 0.83, -2.64, 1, -0.01, 0, 0, 0.76, 0.65, 0.91, 2.54, -1.18, 1, -0.01, 0, 0, 0.76, 0.65 },
		{ 0.4, -2.3, -2.6, 0, -8, 5.3, 0, 20.4, 61, 101.2, 30.2, -25.6, 37.4, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.89, 2.75, -0.93, -1.35, 2.14, -1.2, 0.8, 0.83, -2.28, 1, -0.04, 0, 0.04, 0.82, 0.57, 0.89, 2.67, -0.99, 1, -0.04, 0, 0.04, 0.82, 0.57 },
		{ 0.9, -1.6, -1.3, 0, -8.8, 2.6, 0, 15, 67.3, 107.1, 37.9, -26.1, 24.7, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.82, 2.75, -0.87, -1.35, 2.14, -1.2, 0.46, 0.84, -1.97, 0.98, -0.19, 0, 0.16, 0.86, 0.49, 0.82, 2.76, -0.87, 0.98, -0.19, 0, 0.16, 0.86, 0.49 },
		{ 1.3, -1.5, 0.1, 0, -9, -0.4, 0, 15.1, 71, 106.8, 48.5, -26.8, 7, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.74, 2.75, -0.86, -1.35, 2.14, -1.2, 0.08, 0.83, -1.91, 0.95, -0.33, 0, 0.29, 0.84, 0.46, 0.73, 2.72, -0.87, 0.95, -0.33, 0, 0.29, 0.84, 0.46 },
		{ 1.7, -1.9, 1, 0, -8.7, -3.2, 0, 19.6, 72.2, 101.6, 53, -27.4, 0.3, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.66, 2.75, -0.88, -1.35, 2.14, -1.2, -0.29, 0.83, -2.02, 0.9, -0.44, 0, 0.39, 0.79, 0.47, 0.59, 2.61, -0.97, 0.9, -0.44, 0, 0.39, 0.79, 0.47 },
		{ 2.2, -2.7, 1.9, 0.1, -7.7, -5.6, 0, 27.2, 70.3, 92.5, 54.1, -28, 0.1, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.6, 2.75, -0.95, -1.35, 2.14, -1.2, -0.6, 0.82, -2.37, 0.85, -0.53, 0, 0.45, 0.72, 0.53, 0.41, 2.44, -1.18, 0.85, -0.53, 0, 0.45, 0.72, 0.53 },
		{ 2.6, -3.4, 2.3, 0, -6.7, -6, 0, 32.7, 67.2, 85.9, 54.7, -28.2, 0.2, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.59, 2.75, -1.02, -1.35, 2.14, -1.2, -0.65, 0.82, -2.73, 0.84, -0.54, 0, 0.43, 0.67, 0.6, 0.32, 2.33, -1.39, 0.84, -0.54, 0, 0.43, 0.67, 0.6 },
		{ 3, -3.9, 2.3, 0, -5.8, -4.9, 0, 36.5, 63.4, 81.3, 54.9, -28.1, 0.6, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.62, 2.75, -1.08, -1.35, 2.14, -1.2, -0.51, 0.81, -3.07, 0.86, -0.5, 0, 0.38, 0.65, 0.66, 0.34, 2.27, -1.58, 0.86, -0.5, 0, 0.38, 0.65, 0.66 },
		{ 3.5, -4.4, 1, 0, -5.1, -1.9, 0, 39.3, 58.9, 78.1, 40.4, -27.5, 25.8, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.7, 2.75, -1.13, -1.35, 2.14, -1.2, -0.12, 0.81, -3.34, 0.92, -0.39, 0, 0.27, 0.64, 0.72, 0.49, 2.24, -1.71, 0.92, -0.39, 0, 0.27, 0.64, 0.72 },
		{ 3.9, -4.5, -0.6, 0, -5, 1.1, 0, 39.2, 56.2, 78.3, 33.4, -26.9, 36.6, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.78, 2.75, -1.14, -1.35, 2.14, -1.2, 0.27, 0.81, -3.36, 0.97, -0.26, 0, 0.17, 0.65, 0.74, 0.65, 2.27, -1.69, 0.97, -0.26, 0, 0.17, 0.65, 0.74 },
		{ 4.3, -4.2, -1.9, 0, -5.5, 3.8, 0, 36.5, 54.9, 81.8, 29, -26.3, 42.5, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.85, 2.75, -1.11, -1.35, 2.14, -1.2, 0.62, 0.82, -3.2, 0.99, -0.12, 0, 0.08, 0.68, 0.73, 0.8, 2.34, -1.56, 0.99, -0.12, 0, 0.08, 0.68, 0.73 },
		{ 4.7, -3.5, -2.8, 0, -6.3, 5.6, 0, 31.5, 55.3, 88, 27, -25.8, 44.2, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.9, 2.75, -1.05, -1.35, 2.14, -1.2, 0.85, 0.82, -2.91, 1, -0.03, 0, 0.02, 0.72, 0.69, 0.89, 2.44, -1.35, 1, -0.03, 0, 0.02, 0.72, 0.69 },
		{ 5, -3, -3, 0, -7, 6, 0, 26.8, 57, 93.8, 27.3, -25.6, 42.8, 5.3, 0, 7, -25.8, 20.6, 22.5, 0, -6, -23.3, 0.9, 0, 0, 0.91, 2.75, -1, -1.35, 2.14, -1.2, 0.9, 0.83, -2.64, 1, -0.01, 0, 0, 0.76, 0.65, 0.91, 2.54, -1.18, 1, -0.01, 0, 0, 0.76, 0.65 },
	} },
	shovel = { every = 4.4, tools = { "grain", "shovel_blade", "shovel_shaft" }, keys = {
		{ 0, -30.1, -3.6, 13, -8, 2, 0, 64.1, 96.9, 0, 57.3, -47.2, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.64, 2.61, -0.54, -0.35, 2, -1.35, 0.11, -0.6, -2.63, -0.94, 0, -0.34, -0.27, 0.58, 0.77, 0.11, 1.04, -2.63, -0.94, 0, -0.34, -0.27, 0.58, 0.77, -0.48, 2.28, -0.98, -0.94, 0, -0.34, -0.27, 0.58, 0.77 },
		{ 0.2, -34.4, -5, 12.3, -8.3, 2, 0, 64.2, 95.3, 0.1, 60.8, -45, 0.1, 4.5, 0, 8, -27.7, 23.2, 25.1, 0, -6, -25.6, 0.5, 0, 0, -0.61, 2.53, -0.62, -0.34, 1.93, -1.43, 0.1, -0.6, -2.75, -0.95, 0, -0.32, -0.26, 0.58, 0.77, 0.1, 0.93, -2.75, -0.95, 0, -0.32, -0.26, 0.58, 0.77, -0.45, 2.18, -1.09, -0.95, 0, -0.32, -0.26, 0.58, 0.77 },
		{ 0.6, -47.6, -8.3, 7.3, -11.7, 2, 0, 67.9, 88.8, 0.1, 74.6, -38.5, 0.2, 13.4, 0, 8, -45.3, 32, 35.5, 0, -6, -44, 8.5, 0, 0, -0.51, 2.26, -0.91, -0.3, 1.64, -1.73, 0.07, -0.6, -3.2, -0.97, 0, -0.25, -0.2, 0.59, 0.78, 0.07, 0.54, -3.2, -0.97, 0, -0.25, -0.2, 0.59, 0.78, -0.36, 1.8, -1.51, -0.97, 0, -0.25, -0.2, 0.59, 0.78 },
		{ 0.9, -49.5, -8.2, 7.1, -12, 2, 0, 68.2, 88.1, 0.1, 76.4, -38.5, 0.1, 14, 0, 8, -46.6, 32.6, 36.2, 0, -6, -45.2, 9, 0, 0, -0.51, 2.21, -0.92, -0.3, 1.6, -1.75, 0.07, -0.6, -3.23, -0.97, 0, -0.24, -0.2, 0.58, 0.79, 0.07, 0.51, -3.23, -0.97, 0, -0.24, -0.2, 0.58, 0.79, -0.35, 1.76, -1.54, -0.97, 0, -0.24, -0.2, 0.58, 0.79 },
		{ 1, -49.4, -8.1, 7.1, -12, 2, 0, 68.1, 88.2, 0.1, 76.3, -38.7, 0.1, 14, 0, 8, -46.6, 32.6, 36.2, 0, -6, -45.2, 9, 0, 0, -0.51, 2.21, -0.92, -0.3, 1.61, -1.75, 0.09, 0.62, -3.29, -0.97, 0, -0.24, -0.2, 0.58, 0.79, 0.07, 0.52, -3.23, -0.97, 0, -0.24, -0.2, 0.58, 0.79, -0.36, 1.77, -1.53, -0.97, 0, -0.24, -0.2, 0.58, 0.79 },
		{ 1.1, -48.1, -7.3, 7.2, -11.7, 2, 0, 67.3, 88.7, 0.1, 75.3, -39.4, 0.1, 13.4, 0, 8, -45.3, 32, 35.5, 0, -6, -44, 8.5, 0, 0, -0.51, 2.25, -0.89, -0.3, 1.65, -1.73, 0.08, 0.71, -3.26, -0.97, 0, -0.24, -0.2, 0.57, 0.8, 0.06, 0.61, -3.19, -0.97, 0, -0.24, -0.2, 0.57, 0.8, -0.37, 1.83, -1.48, -0.97, 0, -0.24, -0.2, 0.57, 0.8 },
		{ 1.3, -42.9, -5.1, 8.5, -10, 2, 0, 64.7, 90.7, 0, 71.5, -42.3, 0, 9.5, 0, 8, -37.5, 28, 30.9, 0, -6, -35.9, 5.1, 0, 0, -0.54, 2.36, -0.77, -0.32, 1.82, -1.65, 0.04, 1.06, -3.12, -0.97, 0, -0.24, -0.21, 0.51, 0.83, 0.03, 0.96, -3.06, -0.97, 0, -0.24, -0.21, 0.51, 0.83, -0.41, 2.06, -1.27, -0.97, 0, -0.24, -0.21, 0.51, 0.83 },
		{ 1.5, -36.7, -2.1, 10.1, -8.3, 2, 0, 62.3, 93.1, 0, 67.9, -46, 0, 4.5, 0, 8, -27.7, 23.2, 25.1, 0, -6, -25.6, 0.5, 0, 0, -0.56, 2.48, -0.64, -0.34, 2.02, -1.56, 0, 1.46, -2.96, -0.97, 0, -0.24, -0.21, 0.43, 0.88, -0.01, 1.35, -2.91, -0.97, 0, -0.24, -0.21, 0.43, 0.88, -0.47, 2.28, -1.03, -0.97, 0, -0.24, -0.21, 0.43, 0.88 },
		{ 1.6, -34.3, -0.4, 10.4, -8, 2, 0, 61.6, 94, 0, 66.9, -47.7, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.57, 2.52, -0.59, -0.34, 2.1, -1.52, -0.01, 1.62, -2.9, -0.97, 0, -0.24, -0.22, 0.4, 0.89, -0.02, 1.51, -2.85, -0.97, 0, -0.24, -0.22, 0.4, 0.89, -0.49, 2.36, -0.94, -0.97, 0, -0.24, -0.22, 0.4, 0.89 },
		{ 1.7, -33, 0.8, 10.3, -8, 2, 0, 61.3, 94.4, 0, 66.4, -48.8, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.58, 2.54, -0.56, -0.35, 2.14, -1.5, -0.02, 1.7, -2.86, -0.97, 0, -0.23, -0.22, 0.38, 0.9, -0.03, 1.59, -2.82, -0.97, 0, -0.23, -0.22, 0.38, 0.9, -0.5, 2.4, -0.88, -0.97, 0, -0.23, -0.22, 0.38, 0.9 },
		{ 1.8, -32.6, 1.1, 10.3, -8, 2, 0, 61.2, 94.6, 0, 66.2, -48.9, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.58, 2.54, -0.55, -0.36, 2.15, -1.5, -0.04, 1.72, -2.85, -0.97, 0, -0.23, -0.21, 0.37, 0.9, -0.05, 1.61, -2.81, -0.97, 0, -0.23, -0.21, 0.37, 0.9, -0.5, 2.41, -0.87, -0.97, 0, -0.23, -0.21, 0.37, 0.9 },
		{ 1.9, -31.3, 1.9, 10.4, -8, 2.9, 0, 60.8, 95, 0, 64.9, -48.1, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.58, 2.56, -0.52, -0.4, 2.15, -1.48, -0.14, 1.71, -2.83, -0.98, 0, -0.18, -0.17, 0.38, 0.91, -0.15, 1.6, -2.79, -0.98, 0, -0.18, -0.17, 0.38, 0.91, -0.52, 2.43, -0.83, -0.98, 0, -0.18, -0.17, 0.38, 0.91 },
		{ 2.1, -26.5, 5.1, 10.2, -8, 9, 0, 59.5, 96.2, 0, 60.1, -44.9, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.57, 2.61, -0.43, -0.57, 2.17, -1.39, -0.57, 1.68, -2.73, -1, 0, 0, 0, 0.42, 0.91, -0.57, 1.58, -2.68, -1, 0, 0, 0, 0.42, 0.91, -0.57, 2.47, -0.73, -1, 0, 0, 0, 0.42, 0.91 },
		{ 2.4, -20.6, 10.8, 9.9, -8, 20.6, 0, 58.6, 96.2, 0.1, 54.4, -38.9, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.57, 2.66, -0.35, -0.87, 2.19, -1.24, -1.31, 1.64, -2.57, -0.95, 0, 0.32, 0.28, 0.44, 0.85, -1.29, 1.53, -2.52, -0.95, 0, 0.32, 0.28, 0.44, 0.85, -0.68, 2.48, -0.69, -0.95, 0, 0.32, 0.28, 0.44, 0.85 },
		{ 2.5, -19.9, 12.2, 10.1, -8, 23.1, 0, 58.6, 95.9, 0.1, 53.8, -37.7, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.58, 2.66, -0.34, -0.93, 2.2, -1.21, -1.46, 1.63, -2.54, -0.93, 0, 0.37, 0.33, 0.44, 0.83, -1.44, 1.52, -2.49, -0.93, 0, 0.37, 0.33, 0.44, 0.83, -0.72, 2.47, -0.7, -0.93, 0, 0.37, 0.33, 0.44, 0.83 },
		{ 2.6, -19.6, 12.8, 10.2, -8, 24, 0, 58.6, 95.8, 0.1, 53.6, -37.2, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.58, 2.66, -0.33, -0.95, 2.2, -1.2, -1.53, 1.62, -2.52, -0.9, -0.07, 0.42, 0.35, 0.44, 0.82, -1.5, 1.52, -2.48, -0.9, -0.07, 0.42, 0.35, 0.44, 0.82, -0.74, 2.47, -0.7, -0.92, 0, 0.39, 0.35, 0.44, 0.82 },
		{ 2.7, -18.7, 11.6, 9.5, -8, 24, 0, 58.8, 95.6, 0.1, 52.6, -36.2, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.57, 2.68, -0.35, -0.95, 2.2, -1.2, -1.6, 1.56, -2.5, -0.68, -0.47, 0.57, 0.36, 0.46, 0.81, -1.53, 1.47, -2.49, -0.68, -0.47, 0.57, 0.36, 0.46, 0.81, -0.75, 2.46, -0.74, -0.91, 0, 0.41, 0.36, 0.46, 0.81 },
		{ 2.8, -17, 9.3, 8.2, -8, 24, 0, 59.3, 95.2, 0.2, 50.5, -34.1, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.56, 2.7, -0.38, -0.96, 2.19, -1.2, -1.7, 1.41, -2.48, -0.13, -0.81, 0.57, 0.38, 0.49, 0.78, -1.59, 1.37, -2.51, -0.13, -0.81, 0.57, 0.38, 0.49, 0.78, -0.77, 2.43, -0.82, -0.9, 0, 0.44, 0.38, 0.49, 0.78 },
		{ 2.9, -15.7, 7.3, 7.6, -8, 24, 0, 59.8, 94.7, 0.2, 48.7, -32.4, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.54, 2.72, -0.4, -0.96, 2.18, -1.2, -1.66, -0.6, -2.53, 0.33, -0.85, 0.41, 0.4, 0.52, 0.76, -1.66, 1.27, -2.53, 0.33, -0.85, 0.41, 0.4, 0.52, 0.76, -0.8, 2.39, -0.9, -0.89, 0, 0.46, 0.4, 0.52, 0.76 },
		{ 3, -15.7, 6.9, 7.7, -8, 24, 0, 59.9, 94.5, 0.2, 48.4, -31.8, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.54, 2.72, -0.41, -0.97, 2.17, -1.2, -1.69, -0.6, -2.54, 0.4, -0.84, 0.37, 0.4, 0.53, 0.75, -1.69, 1.23, -2.54, 0.4, -0.84, 0.37, 0.4, 0.53, 0.75, -0.82, 2.36, -0.93, -0.88, 0, 0.47, 0.4, 0.53, 0.75 },
		{ 3.3, -19.8, 11.2, 11.3, -8, 24, 0, 60.4, 94.9, 0.1, 52.8, -34.9, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.61, 2.68, -0.37, -0.98, 2.15, -1.2, -1.55, -0.6, -2.48, 0.36, -0.85, 0.39, 0.35, 0.51, 0.79, -1.55, 1.33, -2.48, 0.36, -0.85, 0.39, 0.35, 0.51, 0.79, -0.8, 2.42, -0.79, -0.91, 0, 0.4, 0.35, 0.51, 0.79 },
		{ 3.4, -20, 10.9, 11.3, -8, 24, 0, 60.5, 95.1, 0.1, 52.8, -35.3, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.61, 2.68, -0.37, -0.96, 2.15, -1.2, -1.51, -0.6, -2.48, 0.29, -0.86, 0.43, 0.34, 0.51, 0.79, -1.51, 1.32, -2.48, 0.29, -0.86, 0.43, 0.34, 0.51, 0.79, -0.79, 2.42, -0.78, -0.92, 0, 0.39, 0.34, 0.51, 0.79 },
		{ 3.5, -20.4, 10.2, 11.1, -8, 24, 0, 60.6, 95.5, 0.1, 52.7, -36.3, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.61, 2.68, -0.37, -0.93, 2.14, -1.21, -1.4, -0.6, -2.49, 0.09, -0.85, 0.52, 0.3, 0.52, 0.8, -1.4, 1.3, -2.49, 0.09, -0.85, 0.52, 0.3, 0.52, 0.8, -0.76, 2.42, -0.77, -0.94, 0, 0.35, 0.3, 0.52, 0.8 },
		{ 3.6, -21.4, 9.2, 11, -8, 24, 0, 60.9, 96, 0.1, 52.8, -37.9, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.61, 2.69, -0.38, -0.86, 2.12, -1.23, -1.24, -0.6, -2.51, -0.21, -0.78, 0.58, 0.24, 0.54, 0.81, -1.24, 1.28, -2.51, -0.21, -0.78, 0.58, 0.24, 0.54, 0.81, -0.73, 2.43, -0.77, -0.96, 0, 0.28, 0.24, 0.54, 0.81 },
		{ 3.7, -22.8, 8, 11, -8, 24, 0, 61.3, 96.5, 0.1, 53.3, -39.9, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.62, 2.68, -0.39, -0.79, 2.1, -1.25, -1.05, -0.6, -2.52, -0.55, -0.64, 0.54, 0.17, 0.55, 0.82, -1.05, 1.24, -2.52, -0.55, -0.64, 0.54, 0.17, 0.55, 0.82, -0.69, 2.43, -0.77, -0.98, 0, 0.2, 0.17, 0.55, 0.82 },
		{ 3.8, -24.6, 6.9, 11.1, -8, 24, 0, 61.8, 96.8, 0.1, 54.2, -42.1, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.62, 2.68, -0.4, -0.71, 2.08, -1.26, -0.83, -0.6, -2.54, -0.82, -0.43, 0.38, 0.08, 0.57, 0.82, -0.83, 1.21, -2.54, -0.82, -0.43, 0.38, 0.08, 0.57, 0.82, -0.66, 2.42, -0.78, -1, 0, 0.1, 0.08, 0.57, 0.82 },
		{ 3.9, -26.9, 5.7, 11.2, -8, 24, 0, 62.4, 97, 0.1, 55.4, -44.4, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.63, 2.67, -0.43, -0.62, 2.06, -1.28, -0.61, -0.6, -2.56, -0.96, -0.22, 0.14, -0.01, 0.58, 0.82, -0.61, 1.17, -2.56, -0.96, -0.22, 0.14, -0.01, 0.58, 0.82, -0.63, 2.4, -0.8, -1, 0, -0.01, -0.01, 0.58, 0.82 },
		{ 4, -29.3, 4.5, 11.2, -8, 24, 0, 62.9, 97, 0.1, 56.9, -46.5, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.64, 2.65, -0.46, -0.54, 2.04, -1.3, -0.39, -0.6, -2.58, -1, -0.06, -0.07, -0.09, 0.58, 0.81, -0.39, 1.13, -2.58, -1, -0.06, -0.07, -0.09, 0.58, 0.81, -0.59, 2.38, -0.84, -0.99, 0, -0.12, -0.09, 0.58, 0.81 },
		{ 4.1, -31.6, 3.4, 11, -8, 24, 0, 63.4, 96.9, 0.1, 58.3, -48.2, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.64, 2.64, -0.49, -0.47, 2.03, -1.32, -0.19, -0.6, -2.6, -0.98, 0, -0.21, -0.17, 0.58, 0.8, -0.19, 1.09, -2.6, -0.98, 0, -0.21, -0.17, 0.58, 0.8, -0.56, 2.34, -0.89, -0.98, 0, -0.21, -0.17, 0.58, 0.8 },
		{ 4.3, -34.8, 1.9, 10.5, -8, 24, 0, 63.9, 96.5, 0.1, 60.3, -50.4, 0.1, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.64, 2.61, -0.54, -0.36, 2, -1.35, 0.07, -0.6, -2.63, -0.95, 0, -0.32, -0.26, 0.58, 0.77, 0.07, 1.04, -2.63, -0.95, 0, -0.32, -0.26, 0.58, 0.77, -0.49, 2.29, -0.97, -0.95, 0, -0.32, -0.26, 0.58, 0.77 },
		{ 4.4, -30.2, -3.5, 13, -8, 2, 0, 64.1, 96.9, 0.1, 57.4, -47.3, 0, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, -0.64, 2.61, -0.54, -0.35, 2, -1.35, 0.11, -0.6, -2.63, -0.94, 0, -0.34, -0.27, 0.58, 0.77, 0.11, 1.04, -2.63, -0.94, 0, -0.34, -0.27, 0.58, 0.77, -0.48, 2.28, -0.98, -0.94, 0, -0.34, -0.27, 0.58, 0.77 },
	} },
	shave = { every = 8.8, tools = { "drawknife" }, keys = {
		{ 0, -20.5, 0, 0, -10, 0, 0, 87.8, 33, 6.6, 87.9, -33, 6.3, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.61, 3.12, -2.06, -0.61, 3.12, -2.06, 0, 3.1, -2.2, 1, 0, 0, 0, 0.98, -0.17 },
		{ 0.2, -16.6, 0, 0, -10.4, 0, 0, 84.7, 33, 2.7, 84.8, -33, 2.6, 0.8, 0, 8, -23.9, 23.2, 24.6, 0, -6, -25.2, 0.6, 0, 0, 0.61, 3.12, -1.96, -0.61, 3.12, -1.96, 0, 3.1, -2.1, 1, 0, 0, 0, 0.98, -0.17 },
		{ 0.4, -8.3, 0, 0, -11.3, 0, 0, 67.2, 34.2, 15.4, 67.3, -34.2, 15.2, -0.7, 0, 8, -21.1, 21.8, 23.1, 0, -6, -22.5, -0.6, 0, 0, 0.61, 3.12, -1.73, -0.61, 3.12, -1.73, 0, 3.1, -1.87, 1, 0, 0, 0, 0.98, -0.17 },
		{ 0.7, -5.1, 0, 0, -12.6, 0, 0, 29.5, 42, 67.1, 29.5, -42, 67.1, -3.4, 0, 8, -15.7, 19.2, 20.4, 0, -6, -17.5, -2.9, 0, 0, 0.61, 3.12, -1.36, -0.61, 3.12, -1.36, 0, 3.1, -1.5, 1, 0, 0, 0, 0.98, -0.17 },
		{ 0.9, -3.8, 0, 0, -13, 0, 0, 22.3, 44.6, 74.5, 22.3, -44.6, 74.5, -4.4, 0, 8, -13.9, 18.3, 19.5, 0, -6, -15.8, -3.7, 0, 0, 0.61, 3.12, -1.26, -0.61, 3.12, -1.26, 0, 3.1, -1.4, 1, 0, 0, 0, 0.98, -0.17 },
		{ 1, -4.9, 0, 0, -12.8, 0, 0, 26.7, 43.4, 75.6, 26.7, -43.4, 75.6, -3.8, 0, 8, -15, 18.8, 20, 0, -6, -16.8, -3.2, 0, 0, 0.61, 3.2, -1.32, -0.61, 3.2, -1.32, 0, 3.18, -1.46, 1, 0, 0, 0, 0.98, -0.17 },
		{ 1.2, -11.3, 0, 0, -11.5, 0, 0, 50.4, 37.6, 58.4, 50.4, -37.6, 58.4, -1.1, 0, 8, -20.3, 21.4, 22.7, 0, -6, -21.7, -1, 0, 0, 0.61, 3.28, -1.66, -0.61, 3.28, -1.66, 0, 3.26, -1.8, 1, 0, 0, 0, 0.98, -0.17 },
		{ 1.4, -18.6, 0, 0, -10.2, 0, 0, 77.6, 33.7, 25.1, 77.6, -33.7, 25.1, 1, 0, 8, -24.4, 23.4, 24.9, 0, -6, -25.6, 0.8, 0, 0, 0.61, 3.2, -2, -0.61, 3.2, -2, 0, 3.18, -2.14, 1, 0, 0, 0, 0.98, -0.17 },
		{ 1.5, -20.8, 0, 0, -10, 0, 0, 84.7, 33.1, 12.6, 84.7, -33.1, 12.6, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.61, 3.12, -2.06, -0.61, 3.12, -2.06, 0, 3.1, -2.2, 1, 0, 0, 0, 0.98, -0.17 },
		{ 1.7, -16.6, 0, 0, -10.4, 0, 0, 83.5, 33, 5, 83.5, -33, 5, 0.8, 0, 8, -23.9, 23.2, 24.6, 0, -6, -25.2, 0.6, 0, 0, 0.61, 3.12, -1.96, -0.61, 3.12, -1.96, 0, 3.1, -2.1, 1, 0, 0, 0, 0.98, -0.17 },
		{ 2, -7.6, 0, 0, -11.7, 0, 0, 48.6, 36.8, 44.1, 48.6, -36.8, 44.1, -1.6, 0, 8, -19.3, 20.9, 22.2, 0, -6, -20.8, -1.4, 0, 0, 0.61, 3.12, -1.6, -0.61, 3.12, -1.6, 0, 3.1, -1.73, 1, 0, 0, 0, 0.98, -0.17 },
		{ 2.3, -4.1, 0, 0, -12.9, 0, 0, 24.3, 43.8, 72.4, 24.3, -43.8, 72.4, -4.1, 0, 8, -14.4, 18.5, 19.8, 0, -6, -16.3, -3.4, 0, 0, 0.61, 3.12, -1.29, -0.61, 3.12, -1.29, 0, 3.1, -1.43, 1, 0, 0, 0, 0.98, -0.17 },
		{ 2.4, -3.8, 0, 0, -13, 0, 0, 22.3, 44.6, 74.5, 22.3, -44.6, 74.5, -4.4, 0, 8, -13.9, 18.3, 19.5, 0, -6, -15.8, -3.7, 0, 0, 0.61, 3.12, -1.26, -0.61, 3.12, -1.26, 0, 3.1, -1.4, 1, 0, 0, 0, 0.98, -0.17 },
		{ 2.5, -4.9, 0, 0, -12.8, 0, 0, 26.7, 43.4, 75.6, 26.7, -43.4, 75.6, -3.8, 0, 8, -15, 18.8, 20, 0, -6, -16.8, -3.2, 0, 0, 0.61, 3.2, -1.32, -0.61, 3.2, -1.32, 0, 3.18, -1.46, 1, 0, 0, 0, 0.98, -0.17 },
		{ 2.7, -11.3, 0, 0, -11.5, 0, 0, 50.4, 37.6, 58.4, 50.4, -37.6, 58.4, -1.1, 0, 8, -20.3, 21.4, 22.7, 0, -6, -21.7, -1, 0, 0, 0.61, 3.28, -1.66, -0.61, 3.28, -1.66, 0, 3.26, -1.8, 1, 0, 0, 0, 0.98, -0.17 },
		{ 2.9, -18.6, 0, 0, -10.2, 0, 0, 77.6, 33.7, 25.1, 77.6, -33.7, 25.1, 1, 0, 8, -24.4, 23.4, 24.9, 0, -6, -25.6, 0.8, 0, 0, 0.61, 3.2, -2, -0.61, 3.2, -2, 0, 3.18, -2.14, 1, 0, 0, 0, 0.98, -0.17 },
		{ 3, -20.8, 0, 0, -10, 0, 0, 84.7, 33.1, 12.6, 84.7, -33.1, 12.6, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.61, 3.12, -2.06, -0.61, 3.12, -2.06, 0, 3.1, -2.2, 1, 0, 0, 0, 0.98, -0.17 },
		{ 3.2, -16.6, 0, 0, -10.4, 0, 0, 83.5, 33, 5, 83.5, -33, 5, 0.8, 0, 8, -23.9, 23.2, 24.6, 0, -6, -25.2, 0.6, 0, 0, 0.61, 3.12, -1.96, -0.61, 3.12, -1.96, 0, 3.1, -2.1, 1, 0, 0, 0, 0.98, -0.17 },
		{ 3.5, -7.6, 0, 0, -11.7, 0, 0, 48.6, 36.8, 44.1, 48.6, -36.8, 44.1, -1.6, 0, 8, -19.3, 20.9, 22.2, 0, -6, -20.8, -1.4, 0, 0, 0.61, 3.12, -1.6, -0.61, 3.12, -1.6, 0, 3.1, -1.73, 1, 0, 0, 0, 0.98, -0.17 },
		{ 3.8, -4.1, 0, 0, -12.9, 0, 0, 24.3, 43.8, 72.4, 24.3, -43.8, 72.4, -4.1, 0, 8, -14.4, 18.5, 19.8, 0, -6, -16.3, -3.4, 0, 0, 0.61, 3.12, -1.29, -0.61, 3.12, -1.29, 0, 3.1, -1.43, 1, 0, 0, 0, 0.98, -0.17 },
		{ 3.9, -3.8, 0, 0, -13, 0, 0, 22.3, 44.6, 74.5, 22.3, -44.6, 74.5, -4.4, 0, 8, -13.9, 18.3, 19.5, 0, -6, -15.8, -3.7, 0, 0, 0.61, 3.12, -1.26, -0.61, 3.12, -1.26, 0, 3.1, -1.4, 1, 0, 0, 0, 0.98, -0.17 },
		{ 4, -4.9, 0, 0, -12.8, 0, 0, 26.7, 43.4, 75.6, 26.7, -43.4, 75.6, -3.8, 0, 8, -15, 18.8, 20, 0, -6, -16.8, -3.2, 0, 0, 0.61, 3.2, -1.32, -0.61, 3.2, -1.32, 0, 3.18, -1.46, 1, 0, 0, 0, 0.98, -0.17 },
		{ 4.2, -11.3, 0, 0, -11.5, 0, 0, 50.4, 37.6, 58.4, 50.4, -37.6, 58.4, -1.1, 0, 8, -20.3, 21.4, 22.7, 0, -6, -21.7, -1, 0, 0, 0.61, 3.28, -1.66, -0.61, 3.28, -1.66, 0, 3.26, -1.8, 1, 0, 0, 0, 0.98, -0.17 },
		{ 4.4, -18.6, 0, 0, -10.2, 0, 0, 77.6, 33.7, 25.1, 77.6, -33.7, 25.1, 1, 0, 8, -24.4, 23.4, 24.9, 0, -6, -25.6, 0.8, 0, 0, 0.61, 3.2, -2, -0.61, 3.2, -2, 0, 3.18, -2.14, 1, 0, 0, 0, 0.98, -0.17 },
		{ 4.5, -20.8, 0, 0, -10, 0, 0, 84.7, 33.1, 12.6, 84.7, -33.1, 12.6, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.61, 3.12, -2.06, -0.61, 3.12, -2.06, 0, 3.1, -2.2, 1, 0, 0, 0, 0.98, -0.17 },
		{ 4.7, -16.6, 0, 0, -10.4, 0, 0, 83.5, 33, 5, 83.5, -33, 5, 0.8, 0, 8, -23.9, 23.2, 24.6, 0, -6, -25.2, 0.6, 0, 0, 0.61, 3.12, -1.96, -0.61, 3.12, -1.96, 0, 3.1, -2.1, 1, 0, 0, 0, 0.98, -0.17 },
		{ 5, -7.6, 0, 0, -11.7, 0, 0, 48.6, 36.8, 44.1, 48.6, -36.8, 44.1, -1.6, 0, 8, -19.3, 20.9, 22.2, 0, -6, -20.8, -1.4, 0, 0, 0.61, 3.12, -1.6, -0.61, 3.12, -1.6, 0, 3.1, -1.73, 1, 0, 0, 0, 0.98, -0.17 },
		{ 5.3, -4.1, 0, 0, -12.9, 0, 0, 24.3, 43.8, 72.4, 24.3, -43.8, 72.4, -4.1, 0, 8, -14.4, 18.5, 19.8, 0, -6, -16.3, -3.4, 0, 0, 0.61, 3.12, -1.29, -0.61, 3.12, -1.29, 0, 3.1, -1.43, 1, 0, 0, 0, 0.98, -0.17 },
		{ 5.4, -3.8, 0, 0, -13, 0, 0, 22.3, 44.6, 74.5, 22.3, -44.6, 74.5, -4.4, 0, 8, -13.9, 18.3, 19.5, 0, -6, -15.8, -3.7, 0, 0, 0.61, 3.12, -1.26, -0.61, 3.12, -1.26, 0, 3.1, -1.4, 1, 0, 0, 0, 0.98, -0.17 },
		{ 5.5, -4.9, 0, 0, -12.8, 0, 0, 26.7, 43.4, 75.6, 26.7, -43.4, 75.6, -3.8, 0, 8, -15, 18.8, 20, 0, -6, -16.8, -3.2, 0, 0, 0.61, 3.2, -1.32, -0.61, 3.2, -1.32, 0, 3.18, -1.46, 1, 0, 0, 0, 0.98, -0.17 },
		{ 5.7, -11.3, 0, 0, -11.5, 0, 0, 50.4, 37.6, 58.4, 50.4, -37.6, 58.4, -1.1, 0, 8, -20.3, 21.4, 22.7, 0, -6, -21.7, -1, 0, 0, 0.61, 3.28, -1.66, -0.61, 3.28, -1.66, 0, 3.26, -1.8, 1, 0, 0, 0, 0.98, -0.17 },
		{ 5.9, -18.6, 0, 0, -10.2, 0, 0, 77.6, 33.7, 25.1, 77.6, -33.7, 25.1, 1, 0, 8, -24.4, 23.4, 24.9, 0, -6, -25.6, 0.8, 0, 0, 0.61, 3.2, -2, -0.61, 3.2, -2, 0, 3.18, -2.14, 1, 0, 0, 0, 0.98, -0.17 },
		{ 6, -20.8, 0, 0, -10, 0, 0, 84.7, 33.1, 12.6, 84.7, -33.1, 12.6, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.61, 3.12, -2.06, -0.61, 3.12, -2.06, 0, 3.1, -2.2, 1, 0, 0, 0, 0.98, -0.17 },
		{ 6.1, -18, -0.1, 0, -9.8, 0.1, 0, 83.4, 32.9, 8.1, 83.6, -33.1, 7.8, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.61, 3.12, -1.99, -0.6, 3.12, -1.99, 0.01, 3.1, -2.13, 1, 0, 0, 0, 0.99, -0.12 },
		{ 6.3, -8.6, 0, 0, -8.7, 2.6, 0, 51.1, 35.1, 40.9, 53.8, -37.1, 36.6, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.64, 3.09, -1.64, -0.58, 3.09, -1.64, 0.03, 3.11, -1.78, 1, 0, 0, 0, 0.98, 0.19 },
		{ 6.4, -7.7, 0, 0, -8.2, 4.4, 0, 36.2, 38, 60.6, 38.9, -41, 56.5, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.66, 3.07, -1.49, -0.56, 3.07, -1.49, 0.04, 3.12, -1.62, 1, 0, 0, 0, 0.95, 0.32 },
		{ 6.5, -7.6, 0, 0, -8, 5.6, 0, 30.4, 39.6, 67.8, 33.4, -42.9, 63.6, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.66, 3.07, -1.42, -0.56, 3.07, -1.42, 0.05, 3.12, -1.55, 1, 0, 0, 0, 0.93, 0.37 },
		{ 7.2, -8, 0, 0, -8, 1.4, 0, 30, 39.8, 69, 32.9, -43.1, 64.9, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.66, 3.07, -1.42, -0.56, 3.07, -1.42, 0.05, 3.12, -1.55, 1, 0, 0, 0, 0.93, 0.37 },
		{ 8, -8, 0, 0, -8, -6, 0, 30, 39.8, 69, 32.9, -43.1, 64.9, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.66, 3.07, -1.42, -0.56, 3.07, -1.42, 0.05, 3.12, -1.55, 1, 0, 0, 0, 0.93, 0.37 },
		{ 8.3, -8, 0, 0, -8, -4, 0, 30, 39.8, 69, 32.9, -43.1, 64.9, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.66, 3.07, -1.42, -0.56, 3.07, -1.42, 0.05, 3.12, -1.55, 1, 0, 0, 0, 0.93, 0.37 },
		{ 8.4, -9.1, 0, 0, -8.2, -2.5, 0, 34.5, 38.7, 65.2, 37.1, -41.6, 61.4, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.66, 3.07, -1.49, -0.56, 3.07, -1.49, 0.04, 3.12, -1.62, 1, 0, 0, 0, 0.95, 0.32 },
		{ 8.7, -19, 0, 0, -9.8, 0.1, 0, 76.4, 33.4, 22.7, 77.1, -33.7, 21.5, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.61, 3.12, -1.99, -0.6, 3.12, -1.99, 0.01, 3.1, -2.13, 1, 0, 0, 0, 0.99, -0.12 },
		{ 8.8, -20.7, 0, 0, -10, 0, 0, 85, 33.1, 12, 85.3, -33.1, 11.5, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.61, 3.12, -2.06, -0.61, 3.12, -2.06, 0, 3.1, -2.2, 1, 0, 0, 0, 0.98, -0.17 },
	} },
	tar = { every = 7.2, tools = { "tar_paddle" }, free = "L", keys = {
		{ 0, -6, -1.2, 0, -8, 8, 0, 36.6, 43, 64.3, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 1.02, 2.49, -1.24, 0, 0, 0, 1.13, 2.84, -0.98, 0.96, -0.29, 0, 0.24, 0.78, 0.58 },
		{ 0.6, -4.7, -2.6, 0, -8, 4, 0, 22.7, 52, 86.2, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.97, 2.56, -1.06, 0, 0, 0, 1.12, 2.92, -0.84, 0.93, -0.36, 0, 0.32, 0.81, 0.49 },
		{ 1.1, -4.6, -4.7, 0, -8, -2.7, 0, 35, 56, 63.8, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.83, 2.5, -1.09, 0, 0, 0, 1.02, 2.85, -0.88, 0.88, -0.47, 0, 0.42, 0.78, 0.46 },
		{ 1.6, -6, -2.3, 0, -8, -7.5, 0, 67.2, 54.2, 5.8, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.68, 2.39, -1.26, 0, 0, 0, 0.89, 2.72, -1.03, 0.85, -0.53, 0, 0.46, 0.73, 0.5 },
		{ 2.1, -8.3, 6.3, 0, -8, -6.9, 0, 70.7, 46.5, 0.2, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.65, 2.32, -1.46, 0, 0, 0, 0.84, 2.63, -1.21, 0.85, -0.53, 0, 0.43, 0.7, 0.57 },
		{ 2.6, -8.9, 7.4, -0.1, -8, -1.4, 0, 72.1, 39.6, 0.3, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.77, 2.32, -1.55, 0, 0, 0, 0.92, 2.63, -1.27, 0.89, -0.45, 0, 0.35, 0.7, 0.62 },
		{ 3.1, -7.5, 1.1, 0, -6.8, 5.7, 0, 72.6, 39.1, 0.7, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.93, 2.39, -1.45, 0, 0, 0, 1.05, 2.72, -1.17, 0.94, -0.34, 0, 0.27, 0.73, 0.63 },
		{ 3.4, -6.2, -3.5, 0, 5.3, 12.7, 0, 59.5, 41.5, 25.2, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 1, 2.45, -1.33, 0, 0, 0, 1.11, 2.79, -1.06, 0.95, -0.3, 0, 0.24, 0.76, 0.6 },
		{ 3.7, -5.7, -1.5, 0, 14, 16, 0, 32.9, 44.4, 70.6, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 1.02, 2.51, -1.2, 0, 0, 0, 1.13, 2.87, -0.95, 0.96, -0.29, 0, 0.24, 0.79, 0.56 },
		{ 4.3, -4.6, -3, 0, 14, 16, 0, 23.4, 53.2, 84.7, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.95, 2.55, -1.05, 0, 0, 0, 1.1, 2.92, -0.84, 0.92, -0.38, 0, 0.34, 0.81, 0.48 },
		{ 4.9, -4.9, -5.2, 0, 14, 16, 0, 46.7, 56, 43.1, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.76, 2.45, -1.14, 0, 0, 0, 0.96, 2.8, -0.93, 0.86, -0.5, 0, 0.44, 0.76, 0.47 },
		{ 5.2, -6, -2.3, 0, 5.3, 6.7, 0, 67.2, 54.2, 5.8, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.68, 2.39, -1.26, 0, 0, 0, 0.89, 2.72, -1.03, 0.85, -0.53, 0, 0.46, 0.73, 0.5 },
		{ 5.5, -7.5, 3.6, 0, -6.8, -6.6, 0, 70.2, 49.9, 0.3, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.64, 2.34, -1.39, 0, 0, 0, 0.84, 2.66, -1.14, 0.84, -0.54, 0, 0.45, 0.71, 0.54 },
		{ 6.1, -9, 7.8, -0.1, -8, -2.7, 0, 71.9, 40.6, 0.2, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.73, 2.31, -1.55, 0, 0, 0, 0.9, 2.62, -1.27, 0.88, -0.47, 0, 0.37, 0.7, 0.62 },
		{ 6.6, -7.9, 2.8, 0, -8, 4, 0, 72.6, 38.6, 0.5, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.9, 2.37, -1.49, 0, 0, 0, 1.03, 2.69, -1.2, 0.93, -0.36, 0, 0.28, 0.72, 0.63 },
		{ 6.9, -6.6, -2.7, 0, -8, 6.9, 0, 71, 40.7, 4.2, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 0.98, 2.43, -1.37, 0, 0, 0, 1.09, 2.77, -1.1, 0.95, -0.31, 0, 0.25, 0.75, 0.61 },
		{ 7.2, -5.9, -1.8, 0, -8, 8, 0, 38.3, 43, 61.6, -12, -22, 48, 5.6, 0, 8, -28.2, 22.6, 24.5, 0, -7, -27.1, 2.5, 0, 0, 1.02, 2.49, -1.24, 0, 0, 0, 1.13, 2.84, -0.98, 0.96, -0.29, 0, 0.24, 0.78, 0.58 },
	} },
	plant = { every = 9.2, tools = { "seedling" }, keys = {
		{ 0, -31.4, -1.4, 3.3, -12, -6, 0, 63.2, 75.4, 0.2, -4.6, 4.6, 98.3, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.39, 1.57, -1.05, -1.51, 1.57, -1.05, -0.95, 1.55, -1.15, 1, 0, 0, 0, 1, 0 },
		{ 0.2, -26.9, -4, 2.4, -12, -6, 0, 64, 75.4, 0.3, -7.8, 5.3, 101.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.35, 1.67, -1.07, -1.47, 1.67, -1.07, -0.91, 1.65, -1.17, 1, 0, 0, 0, 1, 0 },
		{ 0.6, -14.5, -13.3, 0.1, -12, -6, 0, 68.7, 73.8, 2.6, -15.4, 7, 115.5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.2, 2.04, -1.14, -1.32, 2.04, -1.14, -0.76, 2.02, -1.24, 1, 0, 0, 0, 1, 0 },
		{ 0.8, -13.3, -14.2, -0.1, -12, -6, 0, 67.7, 72.5, 4.9, -15.8, 5, 116, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.16, 2.07, -1.16, -1.28, 2.07, -1.16, -0.72, 2.05, -1.26, 1, 0, 0, 0, 1, 0 },
		{ 1.1, -11.5, -12.9, -0.3, -12, -6, 0, 48.2, 59.8, 36.2, -8.2, -17.2, 107.5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.18, 2.04, -1.27, -0.94, 2.04, -1.27, -0.38, 2.02, -1.38, 1, 0, 0, 0, 1, 0 },
		{ 1.4, -13.8, -7, -0.1, -12, -6, 0, 32.9, 44.2, 62.9, 12.5, -34.9, 89.8, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.53, 2.02, -1.39, -0.59, 2.02, -1.39, -0.03, 2, -1.49, 1, 0, 0, 0, 1, 0 },
		{ 2.7, -13.8, -5.6, 0, -12, -6, 0, 31, 42, 65.6, 16.2, -36.5, 85.3, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.56, 2.02, -1.4, -0.56, 2.02, -1.4, 0, 2, -1.5, 1, 0, 0, 0, 1, 0 },
		{ 2.8, -14.2, -5.5, 0, -12, -6, 0, 31.7, 41.6, 63.2, 16.8, -36.2, 83.1, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.56, 1.99, -1.41, -0.56, 1.99, -1.41, 0, 1.97, -1.51, 1, 0, 0, 0, 1, 0 },
		{ 3, -19.7, -5, 0, -11.8, -5.4, 0, 35.1, 39.6, 52.5, 21.3, -35.3, 71.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.58, 1.75, -1.47, -0.54, 1.75, -1.47, 0.02, 1.73, -1.57, 1, 0, 0, 0, 1, 0 },
		{ 3.4, -47.9, -2.1, 0, -10.7, -2.1, 0, 56.7, 31.1, 26.2, 51, -32.3, 35.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.62, 0.92, -1.68, -0.5, 0.92, -1.68, 0.06, 0.9, -1.78, 1, 0, 0, 0, 1, 0 },
		{ 3.6, -62.8, -1.3, -0.1, -10.2, -0.6, 0, 72.8, 28, 15.6, 71.7, -31.2, 17.5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.64, 0.54, -1.78, -0.48, 0.54, -1.78, 0.08, 0.52, -1.88, 1, 0, 0, 0, 1, 0 },
		{ 3.8, -72.4, -1.3, -0.2, -10, 0, 0, 85.5, 27.1, 8, 86.1, -31, 6.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.66, 0.29, -1.84, -0.46, 0.29, -1.84, 0.1, 0.27, -1.94, 1, 0, 0, 0, 1, 0 },
		{ 4.3, -73.7, -1.3, -0.2, -10, 0, 0, 90.2, 27.1, 1.8, 90.4, -30.9, 1.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.66, 0.26, -1.85, -0.46, 0.26, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 4.4, -66, -1.4, -0.1, -10, 0, 0, 85.5, 27.1, 0.5, 85.6, -31.1, 0.1, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.66, 0.46, -1.85, -0.46, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 4.6, -66, -1.4, -0.1, -10, 0, 0, 84.7, 27.1, 1.9, 85, -31.1, 1.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.66, 0.46, -1.85, -0.46, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 4.7, -65.5, -1.1, -0.1, -10, 0, 0, 84, 24.9, 2.2, 84.4, -29.3, 1.4, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.72, 0.46, -1.85, -0.52, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 4.9, -64.3, -0.4, 0, -10, 0, 0, 82.6, 16.7, 2.6, 82.9, -22.5, 1.9, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.94, 0.46, -1.85, -0.74, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 5.2, -59.4, -0.3, 0, -10, 0, 0, 78.4, 16.1, 4.5, 79.1, -22.2, 3.4, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.96, 0.59, -1.85, -0.76, 0.59, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 5.5, -64.4, -0.3, 0, -10, 0, 0, 80.5, 16, 6.3, 81.2, -22.1, 5, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.96, 0.46, -1.85, -0.76, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 5.7, -64.4, -0.3, 0, -10, 0, 0, 81.1, 16, 5.3, 81.7, -22.1, 4.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.96, 0.46, -1.85, -0.76, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 6, -59.4, -0.3, 0, -10, 0, 0, 77.1, 16.1, 7.1, 78.1, -22.3, 5.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.96, 0.59, -1.85, -0.76, 0.59, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 6.3, -64.4, -0.3, 0, -10, 0, 0, 79.7, 16, 7.9, 80.7, -22.1, 6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.96, 0.46, -1.85, -0.76, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 6.5, -64.4, -0.3, 0, -10, 0, 0, 80.6, 16, 6.2, 81.4, -22.1, 4.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.96, 0.46, -1.85, -0.76, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 6.8, -59.4, -0.3, 0, -10, 0, 0, 76.7, 16.1, 7.9, 77.9, -22.3, 5.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.96, 0.59, -1.85, -0.76, 0.59, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 7.1, -64.5, -0.3, 0, -10, 0, 0, 79.5, 16.6, 8.5, 80.6, -22.6, 6.2, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.94, 0.46, -1.85, -0.74, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 7.3, -65.6, -1.1, -0.1, -10, 0, 0, 81.5, 24.9, 6.9, 82.8, -29.3, 4.4, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.72, 0.46, -1.85, -0.52, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 7.4, -66.1, -1.3, -0.1, -10, 0, 0, 82.3, 27.1, 6.3, 83.8, -31.1, 3.6, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.66, 0.46, -1.85, -0.46, 0.46, -1.85, 0.1, 0.24, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 7.5, -64.8, -1.1, -0.1, -10.1, -0.2, 0, 81.8, 27.4, 5.1, 83, -30.9, 2.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.65, 0.49, -1.84, -0.47, 0.49, -1.84, 0.1, 0.17, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 7.6, -61.3, -0.7, 0, -10.2, -0.6, 0, 79.4, 28.3, 3.4, 80.4, -30.3, 1.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.61, 0.57, -1.81, -0.51, 0.57, -1.81, 0.1, 0, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 7.8, -49.2, 1.2, 0.1, -10.7, -2.1, 0, 71.4, 32.3, 0.3, 71.6, -28.7, 0, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.48, 0.84, -1.71, -0.64, 0.84, -1.71, 0.1, -0.55, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 8, -34.3, 4.1, -0.1, -11.3, -3.9, 0, 62.3, 38.9, 0, 62.1, -26.4, 0, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.29, 1.16, -1.57, -0.83, 1.16, -1.57, 0.1, -1.17, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 8.1, -27.7, 5.9, -0.4, -11.6, -4.7, 0, 59, 42.9, 0, 58.6, -24.8, 0, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.19, 1.3, -1.49, -0.93, 1.3, -1.49, 0.1, -1.42, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 8.2, -22.5, 7.8, -0.6, -11.8, -5.4, 0, 56.8, 46.9, 0, 56.1, -22.8, 0, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, 0.08, 1.42, -1.41, -1.04, 1.42, -1.41, 0.1, -1.59, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 8.3, -24.1, 2.6, 0.2, -11.9, -5.8, 0, 59.3, 55.5, 0.5, 21.4, -16, 59.7, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.02, 1.49, -1.33, -1.14, 1.49, -1.33, 0.1, -1.66, -1.95, 1, 0, 0, 0, 1, 0 },
		{ 8.4, -26.6, -2.4, 1.2, -12, -6, 0, 61.8, 63.2, 0.6, 5.4, -8.8, 84, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.12, 1.54, -1.26, -1.24, 1.54, -1.26, -0.95, -1.6, -1.15, 1, 0, 0, 0, 1, 0 },
		{ 8.7, -31, -3.5, 2.7, -12, -6, 0, 63.5, 74.4, 0.2, -6.5, 3.8, 100.1, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.34, 1.57, -1.09, -1.46, 1.57, -1.09, -0.95, -1.6, -1.15, 1, 0, 0, 0, 1, 0 },
		{ 8.9, -31.4, -1.4, 3.3, -12, -6, 0, 63.2, 75.5, 0.2, -4.6, 4.6, 98.4, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.39, 1.57, -1.05, -1.51, 1.57, -1.05, -0.95, -1.6, -1.15, 1, 0, 0, 0, 1, 0 },
		{ 9, -31.4, -1.4, 3.3, -12, -6, 0, 63.2, 75.5, 0.2, -4.6, 4.6, 98.3, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.39, 1.57, -1.05, -1.51, 1.57, -1.05, -0.95, 1.55, -1.15, 1, 0, 0, 0, 1, 0 },
		{ 9.2, -31.4, -1.4, 3.3, -12, -6, 0, 63.2, 75.4, 0.2, -4.6, 4.6, 98.3, 2, 0, 6, -88, -20, 90, 0, -8, -90, 0, 0, 0, -0.39, 1.57, -1.05, -1.51, 1.57, -1.05, -0.95, 1.55, -1.15, 1, 0, 0, 0, 1, 0 },
	} },
	sound = { every = 8.4, tools = {  }, keys = {
		{ 0, -13.4, -0.3, 0, -6, -6, 0, 9.9, 44.8, 98.3, 58.9, -31.6, 4.1, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.04, -1.25, -0.72, 2.6, -1.6 },
		{ 0.9, -13.4, -0.3, 0, -6, -6, 0, 10.7, 44.5, 96.9, 58.9, -31.6, 4.1, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.03, -1.26, -0.72, 2.6, -1.6 },
		{ 1, -15.8, 2.8, -0.1, -6, -6, 0, 41.8, 34.3, 38.3, 59.7, -34, 6.9, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.62, 2.62, -1.6, -0.72, 2.6, -1.6 },
		{ 1.3, -13.9, 0.3, 0, -6, -6, 0, 55.5, 35.2, 12.6, 58.1, -32.1, 6.5, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.62, 2.62, -1.6, -0.72, 2.6, -1.6 },
		{ 1.5, -12.6, -1.4, 0, -6, -6, 0, 17.6, 42.5, 84.3, 57.9, -30.8, 4.4, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.7, 2.97, -1.31, -0.72, 2.6, -1.6 },
		{ 1.6, -13.1, -0.7, 0, -6, -6, 0, 11.5, 44.4, 95.7, 58.5, -31.3, 4.4, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.03, -1.26, -0.72, 2.6, -1.6 },
		{ 1.7, -15.8, 2.7, -0.1, -6, -6, 0, 42, 34.3, 38, 59.5, -34, 7.3, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.62, 2.62, -1.6, -0.72, 2.6, -1.6 },
		{ 2, -13.9, 0.3, 0, -6, -6, 0, 55.5, 35.3, 12.6, 57.9, -32.1, 6.7, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.62, 2.62, -1.6, -0.72, 2.6, -1.6 },
		{ 2.2, -12.6, -1.4, 0, -6, -6, 0, 17.6, 42.5, 84.3, 57.8, -30.8, 4.5, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.7, 2.97, -1.31, -0.72, 2.6, -1.6 },
		{ 2.3, -13.1, -0.7, 0, -6, -6, 0, 11.5, 44.4, 95.7, 58.4, -31.3, 4.5, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.03, -1.26, -0.72, 2.6, -1.6 },
		{ 2.4, -15.8, 2.7, -0.1, -6, -6, 0, 42, 34.3, 38, 59.4, -34, 7.4, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.62, 2.62, -1.6, -0.72, 2.6, -1.6 },
		{ 2.6, -13.5, -0.2, 0, -6, -6, 0, 50.5, 35.8, 21.7, 57.8, -31.7, 6.3, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.63, 2.65, -1.57, -0.72, 2.6, -1.6 },
		{ 2.9, -13, -0.9, 0, -6, -6, 0, 19.1, 41.7, 81.2, 58.3, -31.2, 4.4, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.69, 2.93, -1.34, -0.72, 2.6, -1.6 },
		{ 3, -13.4, -0.4, -0.5, -6.2, -4.5, -1.2, 12.1, 43.5, 92.7, 57.8, -31.4, 5.8, 1.9, 0, 8, -26.1, 24.2, 25.8, 0, -6, -27.3, 1.5, 0, 0, 0.72, 2.97, -1.27, -0.72, 2.6, -1.6 },
		{ 3.2, -18.2, -0.7, -3.6, -7.5, 4, -8, 7.2, 44.3, 95.5, 38.7, -31.2, 44, 4.6, 0, 8, -31.5, 26.9, 28.7, 0, -6, -32.5, 3.8, 0, 0, 0.8, 2.78, -1.25, -0.72, 2.6, -1.6 },
		{ 3.4, -24.6, -2.5, -6.5, -8.8, 12.5, -14.8, 8.1, 44, 92.6, 24.9, -30.4, 72, 6.9, 0, 8, -36.1, 29.2, 31.2, 0, -6, -37, 5.8, 0, 0, 0.86, 2.56, -1.25, -0.72, 2.6, -1.6 },
		{ 3.8, -25.9, -3, -7, -9, 14, -16, 8.7, 44, 91.9, 22.4, -30.2, 76.9, 7.3, 0, 8, -36.9, 29.6, 31.6, 0, -6, -37.7, 6.1, 0, 0, 0.87, 2.52, -1.25, -0.72, 2.6, -1.6 },
		{ 5, -25.9, -3, -7, -9, 14, -16, 8.7, 44, 91.9, 22.4, -30.2, 76.9, 7.3, 0, 8, -36.9, 29.6, 31.6, 0, -6, -37.7, 6.1, 0, 0, 0.87, 2.52, -1.25, -0.72, 2.6, -1.6 },
		{ 5.2, -22.8, -2.5, -5.2, -8.2, 8.8, -11.9, 7.8, 45.1, 94.7, 27.8, -30.6, 66.1, 6, 0, 8, -34.2, 28.3, 30.2, 0, -6, -35.1, 4.9, 0, 0, 0.83, 2.65, -1.25, -0.72, 2.6, -1.6 },
		{ 5.5, -14.9, -1, -0.5, -6.2, -4.5, -1.2, 9.5, 45.6, 98.9, 46.4, -31.4, 27.9, 1.9, 0, 8, -26.1, 24.2, 25.8, 0, -6, -27.3, 1.5, 0, 0, 0.73, 3, -1.25, -0.72, 2.6, -1.6 },
		{ 5.9, -13.5, -0.5, 0, -6, -6, 0, 10, 44.9, 98.5, 55.8, -31.6, 9.8, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.04, -1.25, -0.72, 2.6, -1.6 },
		{ 6.2, -13.4, -0.4, 0, -6, -6, 0, 10, 44.9, 98.4, 57.4, -31.6, 6.8, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.04, -1.25, -0.72, 2.6, -1.6 },
		{ 6.5, -13.4, -0.4, 0, 2, -6, 0, 10, 44.8, 98.4, 58.2, -31.6, 5.4, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.04, -1.25, -0.72, 2.6, -1.6 },
		{ 7.1, -13.4, -0.3, 0, -13.8, -6, 0, 9.9, 44.8, 98.3, 58.7, -31.6, 4.4, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.04, -1.25, -0.72, 2.6, -1.6 },
		{ 7.4, -13.4, -0.3, 0, -9.5, -6, 0, 9.9, 44.8, 98.3, 58.8, -31.6, 4.2, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.04, -1.25, -0.72, 2.6, -1.6 },
		{ 7.6, -13.4, -0.3, 0, -6, -6, 0, 9.9, 44.8, 98.3, 58.8, -31.6, 4.2, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.04, -1.25, -0.72, 2.6, -1.6 },
		{ 8.4, -13.4, -0.3, 0, -6, -6, 0, 9.9, 44.8, 98.3, 58.9, -31.6, 4.1, 1.4, 0, 8, -25.1, 23.7, 25.2, 0, -6, -26.2, 1, 0, 0, 0.72, 3.04, -1.25, -0.72, 2.6, -1.6 },
	} },
	rake_low = { every = 2.5, tools = { "rake" }, keys = {
		{ 0, -18.1, -6.5, 23.2, -8, 12, 0, 80.7, 99.8, 0, 71.7, -56.9, 0.1, 6.6, 0, 7, -26.8, 20.2, 21.8, 0, -5, -26.8, 5, 0, 0, -0.45, 2.44, -0.63, -0.63, 1.86, -1.35, -0.7, 1.66, -1.6, 0.97, 0, -0.25, -0.2, -0.62, -0.76 },
		{ 0.4, -10, -4.6, 21, -8.7, 12, 0, 81.1, 99.6, 0.1, 64.1, -59.3, 0, 6.6, 0, 7, -26.8, 20.2, 21.8, 0, -5, -26.8, 5, 0, 0, -0.43, 2.56, -0.53, -0.62, 1.94, -1.23, -0.68, 1.73, -1.46, 0.97, 0, -0.26, -0.2, -0.65, -0.73 },
		{ 1, 9.4, 1.6, 14.4, -11.1, 12, 0, 88.7, 94.8, 0.2, 54.1, -69.7, 0.1, 6.6, 0, 7, -26.8, 20.2, 21.8, 0, -5, -26.8, 5, 0, 0, -0.39, 2.94, -0.3, -0.57, 2.22, -0.9, -0.63, 1.98, -1.1, 0.96, 0, -0.29, -0.19, -0.76, -0.63 },
		{ 1.5, 14.8, 5, 12, -12, 12, 0, 94, 91.6, 0.2, 56.3, -72.8, 0.2, 6.6, 0, 7, -26.8, 20.2, 21.8, 0, -5, -26.8, 5, 0, 0, -0.36, 3.11, -0.23, -0.55, 2.36, -0.78, -0.61, 2.11, -0.97, 0.95, 0, -0.31, -0.19, -0.79, -0.58 },
		{ 1.7, 17.4, 4.3, 10.6, -11.4, 12, 0, 93.8, 92.8, 0.1, 56.4, -72.7, 0.1, 6.6, 0, 7, -26.8, 20.2, 21.8, 0, -5, -26.8, 5, 0, 0, -0.34, 3.11, -0.15, -0.53, 2.41, -0.76, -0.6, 2.18, -0.97, 0.95, 0, -0.3, -0.2, -0.74, -0.65 },
		{ 1.9, 14.8, 1.6, 11.3, -10.4, 12, 0, 89, 96.3, 0, 54.5, -70.8, 0.1, 6.6, 0, 7, -26.8, 20.2, 21.8, 0, -5, -26.8, 5, 0, 0, -0.34, 2.97, -0.16, -0.54, 2.34, -0.84, -0.61, 2.12, -1.07, 0.96, 0, -0.28, -0.21, -0.67, -0.71 },
		{ 2.3, -8, -4.2, 19.7, -8.4, 12, 0, 80.4, 100.5, 0, 64, -59.9, 0.3, 6.6, 0, 7, -26.8, 20.2, 21.8, 0, -5, -26.8, 5, 0, 0, -0.41, 2.57, -0.48, -0.61, 2.01, -1.22, -0.67, 1.82, -1.47, 0.97, 0, -0.25, -0.2, -0.6, -0.78 },
		{ 2.5, -18.1, -6.5, 23.2, -8, 12, 0, 80.7, 99.8, 0.1, 71.6, -56.9, 0.3, 6.6, 0, 7, -26.8, 20.2, 21.8, 0, -5, -26.8, 5, 0, 0, -0.45, 2.44, -0.63, -0.63, 1.86, -1.35, -0.7, 1.66, -1.6, 0.97, 0, -0.25, -0.2, -0.62, -0.76 },
	} },
	stack_tall = { every = 11.6, tools = { "billets" }, keys = {
		{ 0, -101.6, -10.5, -25.4, -16, -21, 0, 92.1, 10.8, 0.3, 122.4, -56.4, 0.1, 22, 0, 8, -61.5, 39.5, 44.4, 0, -6, -60.5, 16.1, 0, 0, 2.2, 0.72, -0.48, 1.04, 0.72, -1.99, 1.7, 0.8, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 0.4, -100.8, -10.8, -24.8, -16, -20.9, 0, 90.9, 10.6, 0.2, 121.5, -56.1, 0.1, 22, 0, 8, -61.5, 39.5, 44.4, 0, -6, -60.5, 16.1, 0, 0, 2.19, 0.74, -0.49, 1.02, 0.74, -1.99, 1.68, 0.82, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 0.5, -95.2, -12.5, -20.3, -16, -19.8, 0, 83, 9.8, 0, 114.5, -54.1, 0, 22, 0, 8, -61.5, 39.5, 44.4, 0, -6, -60.5, 16.1, 0, 0, 2.1, 0.85, -0.55, 0.87, 0.85, -1.99, 1.56, 0.93, -1.34, 0.65, 0, 0.76, 0, 1, 0 },
		{ 0.6, -84.3, -13.4, -13.9, -15.5, -17.6, 0, 71.4, 9.7, 0, 103.1, -50.1, 0, 21.3, 0, 8, -60.1, 38.7, 43.5, 0, -6, -59.1, 15.6, 0, 0, 1.96, 1.05, -0.66, 0.59, 1.05, -1.98, 1.35, 1.13, -1.39, 0.72, 0, 0.69, 0, 1, 0 },
		{ 0.8, -53.9, -11.8, -3.9, -12.3, -10.7, 0, 55, 17.2, 0, 75.8, -38.5, 0, 17, 0, 8, -51.1, 34.2, 38.2, 0, -6, -50, 11.9, 0, 0, 1.58, 1.59, -1.03, -0.12, 1.59, -1.88, 0.78, 1.67, -1.54, 0.89, 0, 0.45, 0, 1, 0 },
		{ 0.9, -40.1, -9.2, -1.3, -10.7, -6.7, 0, 53.4, 22.6, 0, 65.3, -33.9, 0, 14.4, 0, 8, -46, 31.6, 35.1, 0, -6, -44.8, 9.7, 0, 0, 1.37, 1.86, -1.25, -0.45, 1.86, -1.8, 0.49, 1.94, -1.62, 0.96, 0, 0.29, 0, 1, 0 },
		{ 1, -30.6, -5.2, -0.3, -9.4, -3.2, 0, 54.5, 26.2, 0.6, 59.8, -30.8, 0, 12, 0, 8, -41.1, 29.1, 32.3, 0, -6, -39.8, 7.5, 0, 0, 1.17, 2.1, -1.46, -0.72, 2.1, -1.72, 0.24, 2.18, -1.69, 0.99, 0, 0.14, 0, 1, 0 },
		{ 1.1, -25.4, -1.5, 0, -8.4, -0.9, 0, 56.5, 27.8, 1, 58.2, -28.9, 0.1, 10.1, 0, 8, -37.3, 27.2, 30.1, 0, -6, -35.9, 5.8, 0, 0, 1.01, 2.26, -1.6, -0.89, 2.26, -1.67, 0.07, 2.34, -1.73, 1, 0, 0.04, 0, 1, 0 },
		{ 1.2, -23.8, 0, 0, -8.1, 0, 0, 57.6, 28.2, 1, 57.9, -28.2, 0.4, 9.3, 0, 8, -35.8, 26.5, 29.2, 0, -6, -34.3, 5.1, 0, 0, 0.95, 2.32, -1.65, -0.95, 2.32, -1.65, 0, 2.4, -1.75, 1, 0, 0, 0, 1, 0 },
		{ 2.3, -24.6, 0, 0, -8.1, 0, 0, 58.4, 28, 0.8, 58.4, -28, 0.8, 9.4, 0, 8, -36.1, 26.6, 29.4, 0, -6, -34.6, 5.3, 0, 0, 0.95, 2.31, -1.66, -0.95, 2.31, -1.66, 0, 2.39, -1.76, 1, 0, 0, 0, 1, 0 },
		{ 2.7, -36.9, 0, 0, -9.3, 0, 0, 70.1, 25.6, 1.3, 70.1, -25.6, 1.3, 11.9, 0, 8, -40.9, 29, 32.2, 0, -6, -39.6, 7.4, 0, 0, 0.95, 2.1, -1.91, -0.95, 2.1, -1.91, 0, 2.18, -2.01, 1, 0, 0, 0, 1, 0 },
		{ 3.1, -50.4, 0, 0, -10.7, 0, 0, 86.1, 24.3, 0.9, 86.1, -24.3, 0.9, 14.4, 0, 8, -46, 31.6, 35.1, 0, -6, -44.8, 9.7, 0, 0, 0.95, 1.86, -2.2, -0.95, 1.86, -2.2, 0, 1.94, -2.3, 1, 0, 0, 0, 1, 0 },
		{ 3.5, -52.8, 0, 0, -11, 0, 0, 89.5, 24.3, 0.4, 89.5, -24.3, 0.4, 14.8, 0, 8, -46.8, 32, 35.6, 0, -6, -45.7, 10, 0, 0, 0.95, 1.82, -2.25, -0.95, 1.82, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 3.9, -52.8, 0, 0, -11, 0, 0, 89.5, 24.3, 0.4, 89.5, -24.3, 0.4, 14.8, 0, 8, -46.8, 32, 35.6, 0, -6, -45.7, 10, 0, 0, 0.95, 1.82, -2.25, -0.95, 1.82, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 4, -49.1, 0, 0, -9.3, 0, 0, 90.8, 38.1, 0.5, 90.8, -38.1, 0.5, 11.9, 0, 8, -40.9, 29, 32.2, 0, -6, -39.6, 7.4, 0, 0, 0.52, 2.1, -2.25, -0.52, 2.1, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 4.1, -46, 0, 0, -8.6, 0, 0, 90.3, 38.1, 0.3, 90.3, -38.1, 0.4, 10.4, 0, 8, -38, 27.6, 30.5, 0, -6, -36.7, 6.2, 0, 0, 0.52, 2.23, -2.25, -0.52, 2.23, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 4.2, -44.8, 0, 0, -8.3, 0, 0, 90.1, 38.1, 0.4, 90.1, -38.1, 0.4, 9.8, 0, 8, -36.8, 27, 29.8, 0, -6, -35.4, 5.6, 0, 0, 0.52, 2.28, -2.25, -0.52, 2.28, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 4.3, -45.6, 0, 0, -8.5, 0, 0, 90.2, 38.1, 0.4, 90.2, -38.1, 0.4, 10.2, 0, 8, -37.6, 27.4, 30.3, 0, -6, -36.2, 6, 0, 0, 0.52, 2.25, -2.25, -0.52, 2.25, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 4.5, -52.5, 0, 0, -10.1, 0, 0, 91.8, 38.1, 0.5, 91.8, -38.1, 0.5, 13.3, 0, 8, -43.7, 30.4, 33.8, 0, -6, -42.5, 8.7, 0, 0, 0.52, 1.97, -2.25, -0.52, 1.97, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 4.7, -46.5, 0, 0, -8.7, 0, 0, 90.4, 38.1, 0.3, 90.4, -38.1, 0.3, 10.7, 0, 8, -38.5, 27.8, 30.8, 0, -6, -37.1, 6.4, 0, 0, 0.52, 2.21, -2.25, -0.52, 2.21, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 4.8, -44.9, 0, 0, -8.3, 0, 0, 90.1, 38.1, 0.3, 90.1, -38.1, 0.3, 9.8, 0, 8, -36.9, 27, 29.8, 0, -6, -35.5, 5.6, 0, 0, 0.52, 2.28, -2.25, -0.52, 2.28, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 4.9, -45.3, 0, 0, -8.4, 0, 0, 90.1, 38.1, 0.4, 90.1, -38.1, 0.4, 10.1, 0, 8, -37.3, 27.2, 30.1, 0, -6, -35.9, 5.8, 0, 0, 0.52, 2.26, -2.25, -0.52, 2.26, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 5.1, -51.6, 0, 0, -9.9, 0, 0, 91.5, 38.1, 0.5, 91.5, -38.1, 0.5, 12.9, 0, 8, -43, 30.1, 33.4, 0, -6, -41.7, 8.4, 0, 0, 0.52, 2.01, -2.25, -0.52, 2.01, -2.25, 0, 1.9, -2.35, 1, 0, 0, 0, 1, 0 },
		{ 5.2, -53.1, 0, 0, -10.3, 0, 0, 91.8, 38, 0.4, 91.8, -38, 0.4, 13.6, 0, 8, -44.3, 30.8, 34.2, 0, -6, -43.1, 8.9, 0, 0, 0.53, 1.94, -2.25, -0.53, 1.94, -2.25, 0, 1.88, -2.38, 1, 0, 0, 0, 1, 0 },
		{ 5.3, -51.6, 0, 0, -10, 0, 0, 90.1, 37.1, 0.2, 90.1, -37.1, 0.2, 13.3, 0, 8, -43.7, 30.5, 33.8, 0, -6, -42.5, 8.7, 0, 0, 0.55, 1.97, -2.22, -0.55, 1.97, -2.22, 0, 1.77, -2.56, 1, 0, 0, 0, 1, 0 },
		{ 5.5, -45.6, 0, 0, -7.2, 0, 0, 83.2, 34.1, 0, 83.2, -34.1, 0, 11.4, 0, 8, -39.9, 28.6, 31.6, 0, -6, -38.6, 7, 0, 0, 0.65, 2.06, -2.12, -0.65, 2.06, -2.12, 0, 1.38, -3.16, 1, 0, 0, 0, 1, 0 },
		{ 5.7, -37.1, 0, 0, -2.8, 0, 0, 73.8, 30.2, 0, 73.8, -30.2, 0, 8.5, 0, 8, -34.3, 25.7, 28.3, 0, -6, -32.7, 4.4, 0, 0, 0.8, 2.2, -1.96, -0.8, 2.2, -1.96, 0, 1, -3.74, 1, 0, 0, 0, 1, 0 },
		{ 5.8, -32.3, 0, 0, -0.5, 0, 0, 68.9, 28.2, 0, 68.9, -28.2, 0, 7.1, 0, 8, -31.5, 24.4, 26.6, 0, -6, -29.8, 3.2, 0, 0, 0.88, 2.28, -1.88, -0.88, 2.28, -1.88, 0, 0.91, -3.89, 1, 0, 0, 0, 1, 0 },
		{ 5.9, -27.3, 0, 0, 1.8, 0, 0, 64.2, 26.2, 0, 64.2, -26.2, 0, 5.9, 0, 8, -29, 23.2, 25.2, 0, -6, -27.2, 2, 0, 0, 0.96, 2.35, -1.79, -0.96, 2.35, -1.79, 0.07, 0.82, -3.8, 1, 0, 0, 0, 1, 0 },
		{ 6, -22.3, 0, 0, 3.7, 0, 0, 60, 24.3, 0, 60, -24.3, 0, 4.9, 0, 8, -27.2, 22.3, 24.1, 0, -6, -25.3, 1.1, 0, 0, 1.04, 2.43, -1.71, -1.04, 2.43, -1.71, 0.41, 0.42, -3.27, 1, 0, 0, 0, 1, 0 },
		{ 6.1, -17.6, 0, 0, 5.3, 0, 0, 56.3, 22.3, 0, 56.3, -22.3, 0, 4.3, 0, 8, -26, 21.7, 23.5, 0, -6, -24, 0.6, 0, 0, 1.12, 2.5, -1.63, -1.12, 2.5, -1.63, 0.9, -0.16, -2.52, 1, 0, 0, 0, 1, 0 },
		{ 6.2, -13.4, -3, 0.7, 6.4, 3.2, 0, 52, 24.4, 0, 54.8, -17.7, 0.1, 4, 0, 8, -25.5, 21.4, 23.1, 0, -6, -23.4, 0.3, 0, 0, 1.17, 2.57, -1.47, -1.18, 2.57, -1.65, 1.37, -0.72, -1.8, 0.79, 0, 0.61, 0, 1, 0 },
		{ 6.3, -9.8, -1.9, 0.7, 6.9, 8.7, 0, 50.1, 21.6, 0, 52.2, -17.4, 0, 3.9, 0, 8, -25.3, 21.3, 23, 0, -6, -23.2, 0.2, 0, 0, 1.23, 2.62, -1.44, -1.23, 2.62, -1.56, 1.67, -1.06, -1.35, 0.63, 0, 0.78, 0, 1, 0 },
		{ 6.5, -5.9, 0.6, 0.7, 7, 17.8, 0, 48, 16.5, 0.3, 49.5, -17.7, 0.2, 3.9, 0, 8, -25.3, 21.3, 23, 0, -6, -23.2, 0.2, 0, 0, 1.3, 2.67, -1.44, -1.3, 2.67, -1.44, 1.7, -1.1, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 6.8, -5.8, 0.9, 0.9, 7, 24, 0, 47.4, 16.1, 0.9, 49.5, -18, 0.5, 3.9, 0, 8, -25.3, 21.3, 23, 0, -6, -23.2, 0.2, 0, 0, 1.3, 2.67, -1.44, -1.3, 2.67, -1.44, 1.7, -1.1, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 7.1, -5.8, 0.7, 0.7, 7, 18.9, 0, 47.5, 16.3, 1.1, 49.3, -17.8, 0.5, 3.9, 0, 8, -25.3, 21.3, 23, 0, -6, -23.2, 0.2, 0, 0, 1.3, 2.67, -1.44, -1.3, 2.67, -1.44, 1.7, -1.1, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 7.8, -5.8, -0.6, -0.6, 6.9, -15.7, 0, 49.1, 17.6, 0.6, 47.8, -16.4, 0.8, 3.9, 0, 8, -25.3, 21.3, 23, 0, -6, -23.2, 0.2, 0, 0, 1.3, 2.67, -1.44, -1.3, 2.67, -1.44, 1.7, -1.1, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 8, -5.8, -0.8, -0.8, 5.2, -19.1, 0, 49.3, 17.8, 0.6, 47.5, -16.3, 1, 3.9, 0, 8, -25.3, 21.3, 23, 0, -6, -23.2, 0.2, 0, 0, 1.3, 2.67, -1.44, -1.3, 2.67, -1.44, 1.7, -1.1, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 8.7, -6.6, -0.2, 0, -5.5, -0.5, 0, 48.1, 16.9, 2.2, 47.4, -17.4, 3.4, 4.1, 0, 8, -25.6, 21.5, 23.2, 0, -6, -23.6, 0.4, 0, 0, 1.31, 2.66, -1.44, -1.29, 2.66, -1.45, 1.7, -1.1, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 9.1, -13.6, -2.3, -0.1, -6.7, -1.9, 0, 51.8, 15.4, 2.6, 52.6, -21.4, 3, 5.9, 0, 8, -29.2, 23.2, 25.3, 0, -6, -27.4, 2.1, 0, 0, 1.38, 2.56, -1.49, -1.1, 2.56, -1.62, 1.7, -1.1, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 9.6, -29.8, -7.6, -1, -8.3, -5.8, 0, 61.7, 13.5, 1.1, 67.7, -27.6, 1.4, 9.7, 0, 8, -36.6, 26.9, 29.7, 0, -6, -35.2, 5.5, 0, 0, 1.55, 2.29, -1.55, -0.66, 2.29, -1.97, 1.7, -1.1, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 9.9, -41.8, -11.5, -2.3, -9.6, -8.8, 0, 67.1, 13, 0.7, 78.6, -31.7, 0.9, 12.4, 0, 8, -42, 29.6, 32.8, 0, -6, -40.8, 7.9, 0, 0, 1.68, 2.05, -1.52, -0.33, 2.05, -2.15, 1.7, -1.06, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 10.2, -55, -15, -4.6, -11.3, -11.9, 0, 70.8, 12.5, 0.5, 89.1, -36.7, 0.6, 15.3, 0, 8, -47.8, 32.5, 36.2, 0, -6, -46.7, 10.4, 0, 0, 1.81, 1.77, -1.39, 0.02, 1.77, -2.24, 1.7, -0.78, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 10.7, -78.7, -16.9, -12.2, -14.3, -16.6, 0, 77, 11.4, 0.4, 104.8, -46.7, 0.3, 19.8, 0, 8, -57, 37.1, 41.7, 0, -6, -56, 14.3, 0, 0, 2.01, 1.25, -0.99, 0.55, 1.25, -2.18, 1.7, -0.02, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 11.1, -94, -14, -20.2, -16, -19.5, 0, 84.9, 10.7, 0.5, 115.5, -53.2, 0.2, 22, 0, 8, -61.5, 39.5, 44.4, 0, -6, -60.5, 16.1, 0, 0, 2.13, 0.9, -0.66, 0.88, 0.9, -2.06, 1.7, 0.55, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 11.4, -100.3, -11.2, -24.5, -16, -20.8, 0, 90.6, 10.8, 0.5, 121.2, -55.8, 0.2, 22, 0, 8, -61.5, 39.5, 44.4, 0, -6, -60.5, 16.1, 0, 0, 2.19, 0.75, -0.52, 1.01, 0.75, -2.01, 1.7, 0.78, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
		{ 11.6, -101.6, -10.5, -25.4, -16, -21, 0, 92, 10.8, 0.4, 122.4, -56.4, 0.1, 22, 0, 8, -61.5, 39.5, 44.4, 0, -6, -60.5, 16.1, 0, 0, 2.2, 0.72, -0.48, 1.04, 0.72, -1.99, 1.7, 0.8, -1.3, 0.61, 0, 0.79, 0, 1, 0 },
	} },
}
]=] },
	{ where = "shared", name = "LifeCraftFour", known = { 800798105, 1949758843, 2004100207 }, fresh = true, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: work with tools as it was solved (the people of the woods and fields): where the body, the hands and the tool are at every moment. Made by
--   tools/build_life_craft.py: never edit by hand. In four modules, because Roblox refuses a script of 200,000 characters or more.
-- Dependencies: none (pure data); read it through LifeCraft. LifeActs unfolds it into keys. Studs and degrees, x right, y up from the ground, z back, from the spot they stand on.
-- Public API: LifeCraftFour[act] = { every, tools, free = hands that hold nothing (R, L)?, keys = { { at, W 3, N 3, RS 2, RE, LS 2, LE, RH 3, RK, RA, LH 3, LK, LA,
--   go x z, right hand 3, left hand 3, per tool: middle 3, its x 3, its y 3, trunk turned? } } }.
return {
	warn = { every = 12, tools = { "wood_rags_a", "wood_rags_b", "wood_stick" }, keys = {
		{ 0, -2, 0, 0, -6, -4, 0, 29.4, 15.5, 33.7, 51.6, -20.9, 22.2, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.2, 2.42, -1.16, -1, 2.72, -1.42, -1, 2.72, -1.42, 1, 0, 0, 0, 1, 0, -1, 2.72, -1.42, 1, 0, -0.02, 0, 1, -0.03, -1, 2.72, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 0.5, -2.1, 1, 1.1, -5.9, -3.9, 0, 30.3, 13.7, 32.2, 53.5, -23.2, 21.6, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.21, 2.44, -1.18, -0.97, 2.73, -1.42, -0.97, 2.73, -1.42, 1, -0.01, -0.09, 0, 0.99, -0.1, -0.97, 2.73, -1.42, 1, 0, 0.01, 0, 1, 0.01, -0.97, 2.73, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 0.8, -3.4, 2, 1.3, -4.6, -3.3, 0, 56.1, 6, 12, 52.5, -24.8, 26.3, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.3, 2.68, -1.44, -0.96, 2.74, -1.42, -0.96, 2.74, -1.42, 0.99, -0.02, -0.1, 0, 0.99, -0.12, -0.96, 2.74, -1.42, 1, 0, 0.02, 0, 1, 0.02, -0.96, 2.74, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 1.1, -7.7, 5.6, 0.6, -2.4, -2.2, 0, 79.2, -0.8, 11.9, 51.6, -28.1, 34.5, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.37, 3.09, -1.77, -0.95, 2.75, -1.42, -0.95, 2.75, -1.42, 1, -0.01, -0.09, 0, 0.99, -0.1, -0.95, 2.75, -1.42, 1, 0, 0.03, 0, 1, 0.04, -0.95, 2.75, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 1.4, -10, 6.7, 1.7, -0.1, -1, 0, 98, 1.3, 11.9, 49.7, -30.1, 42.5, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.25, 3.52, -1.9, -0.95, 2.75, -1.42, -0.95, 2.75, -1.42, 1, -0.01, -0.05, 0, 1, -0.06, -0.95, 2.75, -1.42, 1, 0, 0.05, -0.01, 1, 0.06, -0.95, 2.75, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 1.7, -10.7, 6.1, 2.8, 1.6, -0.2, 0, 110.3, 8, 11.9, 47.9, -30.5, 47.5, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.07, 3.84, -1.87, -0.95, 2.75, -1.42, -0.95, 2.75, -1.42, 1, 0, 0, 0, 1, 0, -0.95, 2.75, -1.42, 1, 0, 0.06, -0.01, 1, 0.08, -0.95, 2.75, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 2, -11, 6, 2.8, 2, 0, 0, 113.3, 10.2, 11.9, 47.1, -30.3, 49.1, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.9, -1.86, -0.96, 2.75, -1.42, -0.96, 2.75, -1.42, 1, 0, 0.03, 0, 1, 0.03, -0.96, 2.75, -1.42, 1, 0, 0.07, -0.01, 1, 0.09, -0.96, 2.75, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 2.9, -11.3, 5, 1.5, 2, 0, 0, 113.3, 13.2, 11.9, 44.2, -27.3, 51.5, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.87, -1.86, -0.99, 2.72, -1.42, -0.99, 2.72, -1.42, 1, 0, 0.04, -0.01, 1, 0.05, -0.99, 2.72, -1.42, 1, 0, -0.03, 0, 1, -0.04, -0.99, 2.72, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 3.1, -11.4, 4.8, 1.1, 2, 1.1, 0, 113.3, 14, 11.9, 43.5, -26.5, 51.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.85, -1.86, -1, 2.72, -1.42, -1.01, 2.72, -1.42, 1, 0, 0.04, -0.01, 1, 0.05, -1.01, 2.72, -1.42, 1, -0.01, -0.07, 0, 1, -0.08, -1.01, 2.72, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 3.3, -11.5, 4.5, 0.7, 2, 10.8, 0, 113.3, 14.8, 11.9, 42.8, -25.7, 52.3, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.85, -1.86, -1.01, 2.71, -1.42, -1.02, 2.71, -1.42, 1, 0, 0.05, -0.01, 1, 0.05, -1.02, 2.71, -1.42, 1, -0.02, -0.1, 0, 0.99, -0.11, -1.02, 2.71, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 3.4, -11.5, 4.4, 0.6, 2, 9.3, 0, 113.3, 15.2, 11.9, 42.6, -25.4, 52.4, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.84, -1.86, -1.02, 2.71, -1.42, -1.02, 2.71, -1.42, 1, 0, 0.05, -0.01, 1, 0.06, -1.02, 2.71, -1.42, 0.99, -0.02, -0.1, 0, 0.99, -0.13, -1.02, 2.71, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 3.7, -11.6, 4.1, 0.1, 2, -10.7, 0, 113.2, 16.1, 11.9, 41.8, -24.3, 52.7, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.83, -1.86, -1.03, 2.7, -1.42, -1.03, 2.7, -1.42, 1, 0, 0.04, -0.01, 1, 0.05, -1.03, 2.7, -1.42, 0.99, -0.02, -0.11, 0, 0.99, -0.13, -1.03, 2.7, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 3.8, -11.7, 4, 0, 2, -13, 0, 113.2, 16.4, 11.9, 41.6, -24, 52.8, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.82, -1.86, -1.04, 2.7, -1.42, -1.04, 2.7, -1.42, 1, 0, 0.04, -0.01, 1, 0.05, -1.04, 2.7, -1.42, 0.99, -0.02, -0.1, 0, 0.99, -0.12, -1.04, 2.7, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 4, -11.7, 3.9, -0.2, 2, -5.2, 0, 113.2, 16.8, 11.9, 41.3, -23.6, 52.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.82, -1.86, -1.04, 2.69, -1.42, -1.04, 2.69, -1.42, 1, 0, 0.03, 0, 1, 0.03, -1.04, 2.69, -1.42, 1, -0.01, -0.08, 0, 1, -0.09, -1.04, 2.69, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 4.2, -11.8, 3.8, -0.4, 2, 9, 0, 113.2, 17.1, 11.9, 41.1, -23.2, 52.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.81, -1.86, -1.05, 2.69, -1.42, -1.05, 2.69, -1.42, 1, 0, 0.01, 0, 1, 0.01, -1.05, 2.69, -1.42, 1, -0.01, -0.04, 0, 1, -0.05, -1.05, 2.69, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 4.3, -11.8, 3.8, -0.4, 2, 12.7, 0, 113.2, 17.2, 11.9, 41, -23.1, 52.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.81, -1.86, -1.05, 2.69, -1.42, -1.05, 2.69, -1.42, 1, 0, 0, 0, 1, 0, -1.05, 2.69, -1.42, 1, 0, -0.02, 0, 1, -0.02, -1.05, 2.69, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 4.4, -11.8, 3.7, -0.4, 2, 12.1, 0, 113.2, 17.3, 11.9, 41, -23.1, 52.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.81, -1.86, -1.05, 2.69, -1.42, -1.05, 2.69, -1.42, 1, 0, -0.02, 0, 1, -0.02, -1.05, 2.69, -1.42, 1, 0, 0, 0, 1, 0, -1.05, 2.69, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 4.8, -11.8, 3.8, -0.4, 2, -11.8, 0, 113.2, 17.1, 11.9, 41.1, -23.2, 52.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.81, -1.86, -1.05, 2.69, -1.42, -1.05, 2.69, -1.42, 1, -0.01, -0.07, 0, 1, -0.09, -1.05, 2.69, -1.42, 1, 0, 0.07, -0.01, 1, 0.08, -1.05, 2.69, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 4.9, -11.7, 3.8, -0.3, 2, -12.8, 0, 113.2, 17, 11.9, 41.2, -23.4, 52.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.81, -1.86, -1.05, 2.69, -1.42, -1.05, 2.69, -1.42, 1, -0.01, -0.09, 0, 0.99, -0.1, -1.05, 2.69, -1.42, 1, 0, 0.08, -0.01, 1, 0.09, -1.05, 2.69, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 5.1, -11.7, 3.9, -0.1, 2, -3, 0, 113.2, 16.6, 11.9, 41.4, -23.8, 52.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.82, -1.86, -1.04, 2.7, -1.42, -1.04, 2.7, -1.42, 0.99, -0.02, -0.1, 0, 0.99, -0.12, -1.04, 2.7, -1.42, 1, 0, 0.09, -0.01, 0.99, 0.1, -1.04, 2.7, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 5.3, -11.6, 4.1, 0.1, 2, 10.5, 0, 113.2, 16.1, 11.9, 41.8, -24.3, 52.7, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.83, -1.86, -1.03, 2.7, -1.42, -1.03, 2.7, -1.42, 0.99, -0.02, -0.1, 0, 0.99, -0.12, -1.03, 2.7, -1.42, 1, 0, 0.08, -0.01, 0.99, 0.1, -1.03, 2.7, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 5.4, -11.6, 4.2, 0.3, 2, 13, 0, 113.2, 15.8, 11.9, 42, -24.6, 52.7, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.83, -1.86, -1.03, 2.7, -1.42, -1.03, 2.7, -1.42, 1, -0.02, -0.1, 0, 0.99, -0.12, -1.03, 2.7, -1.42, 1, 0, 0.08, -0.01, 1, 0.09, -1.03, 2.7, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 5.6, -11.5, 4.4, 0.6, 2, 5.5, 0, 113.3, 15.2, 11.9, 42.5, -25.4, 52.4, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.84, -1.86, -1.02, 2.71, -1.42, -1.02, 2.71, -1.42, 1, -0.01, -0.07, 0, 1, -0.09, -1.02, 2.71, -1.42, 1, 0, 0.06, -0.01, 1, 0.07, -1.02, 2.71, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 5.8, -11.4, 4.6, 0.9, 2, -8.7, 0, 113.3, 14.4, 11.9, 43.1, -26.1, 52.1, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.85, -1.86, -1.01, 2.71, -1.42, -1.01, 2.71, -1.42, 1, -0.01, -0.04, 0, 1, -0.05, -1.01, 2.71, -1.42, 1, 0, 0.04, -0.01, 1, 0.05, -1.01, 2.71, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 5.9, -11.4, 4.8, 1.1, 2, -10.6, 0, 113.3, 14, 11.9, 43.5, -26.5, 51.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.85, -1.86, -1, 2.72, -1.42, -1.01, 2.72, -1.42, 1, 0, -0.02, 0, 1, -0.03, -1.01, 2.72, -1.42, 1, 0, 0.03, 0, 1, 0.04, -1.01, 2.72, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 6.1, -11.3, 5, 1.5, 2, -1.2, 0, 113.3, 13.3, 11.9, 44.2, -27.3, 51.5, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.87, -1.86, -0.99, 2.72, -1.42, -0.99, 2.72, -1.42, 1, 0, 0.02, 0, 1, 0.02, -0.99, 2.72, -1.42, 1, 0, 0.02, 0, 1, 0.02, -0.99, 2.72, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 6.8, -11, 5.8, 2.6, 2, 0, 0, 113.4, 10.7, 11.9, 46.6, -29.8, 49.6, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.02, 3.9, -1.86, -0.96, 2.74, -1.42, -0.96, 2.74, -1.42, 0.99, 0, 0.1, -0.02, 0.99, 0.12, -0.96, 2.74, -1.42, 1, 0, -0.02, 0, 1, -0.02, -0.96, 2.74, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 8, -10.9, 6, 2.8, 1.9, -0.1, 0, 112.5, 9.8, 11.9, 47.2, -30.2, 48.8, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.03, 3.88, -1.86, -0.96, 2.75, -1.42, -0.96, 2.75, -1.42, 1, 0, -0.03, 0, 1, -0.03, -0.96, 2.75, -1.42, 1, -0.01, -0.07, 0, 1, -0.09, -0.96, 2.75, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 8.3, -10.4, 6, 1.5, 0.6, -0.7, 0, 103, 4.8, 11.9, 47.6, -29, 45.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.18, 3.63, -1.89, -0.97, 2.74, -1.42, -0.97, 2.74, -1.42, 1, -0.01, -0.04, 0, 1, -0.05, -0.97, 2.74, -1.42, 1, -0.01, -0.06, 0, 1, -0.07, -0.97, 2.74, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 8.6, -9, 5.6, -0.3, -1.6, -1.8, 0, 87, 0.6, 11.9, 48.9, -26.9, 39.2, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.35, 3.22, -1.84, -0.98, 2.73, -1.42, -0.98, 2.73, -1.42, 1, -0.01, -0.05, 0, 1, -0.06, -0.98, 2.73, -1.42, 1, 0, -0.02, 0, 1, -0.02, -0.98, 2.73, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 8.9, -4.9, 2, -0.6, -3.9, -3, 0, 65, 5, 12, 49.3, -22.8, 30.7, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.33, 2.79, -1.56, -0.99, 2.72, -1.42, -0.99, 2.72, -1.42, 1, -0.01, -0.04, 0, 1, -0.05, -0.99, 2.72, -1.42, 1, 0, 0.03, 0, 1, 0.04, -0.99, 2.72, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 9.2, -2.2, -0.6, -0.4, -5.6, -3.8, 0, 38.3, 13.6, 26.8, 49.7, -20, 24.7, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.23, 2.49, -1.24, -1.01, 2.71, -1.42, -1.01, 2.71, -1.42, 1, -0.01, -0.05, 0, 1, -0.05, -1.01, 2.71, -1.42, 1, 0, 0.08, -0.01, 0.99, 0.1, -1.01, 2.71, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 9.4, -2, -0.8, -0.9, -6, -4, 0, 30.3, 16.4, 33.9, 50.3, -19.1, 22.3, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.2, 2.42, -1.16, -1.02, 2.71, -1.42, -1.02, 2.71, -1.42, 1, -0.01, -0.05, 0, 1, -0.06, -1.02, 2.71, -1.42, 0.99, 0, 0.11, -0.02, 0.99, 0.12, -1.02, 2.71, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 10.1, -2, -1.8, -2, -6, -4, 0, 31.3, 17.4, 34.2, 49.5, -16.8, 20.9, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.2, 2.42, -1.16, -1.05, 2.69, -1.42, -1.05, 2.69, -1.42, 1, 0, -0.02, 0, 1, -0.02, -1.05, 2.69, -1.42, 1, 0, 0.06, -0.01, 1, 0.07, -1.05, 2.69, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 11.1, -2, -1.6, -1.8, -6, -4, 0, 31, 17.2, 34.2, 49.7, -17.3, 21.2, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.2, 2.42, -1.16, -1.04, 2.7, -1.42, -1.04, 2.7, -1.42, 0.99, 0, 0.1, -0.02, 0.99, 0.12, -1.04, 2.7, -1.42, 1, -0.01, -0.09, 0, 0.99, -0.1, -1.04, 2.7, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 11.8, -2, -0.4, -0.5, -6, -4, 0, 29.8, 15.9, 33.9, 50.9, -20, 22.3, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.2, 2.42, -1.16, -1.01, 2.71, -1.42, -1.01, 2.71, -1.42, 1, 0, 0.04, -0.01, 1, 0.05, -1.01, 2.71, -1.42, 1, -0.01, -0.04, 0, 1, -0.05, -1.01, 2.71, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
		{ 12, -2, 0, 0, -6, -4, 0, 29.4, 15.5, 33.7, 51.6, -20.9, 22.2, 3.3, 0, 6, -22.8, 19.5, 20.8, 0, -5, -22.8, 2, 0, 0, 1.2, 2.42, -1.16, -1, 2.72, -1.42, -1, 2.72, -1.42, 1, 0, 0, 0, 1, 0, -1, 2.72, -1.42, 1, 0, -0.02, 0, 1, -0.03, -1, 2.72, -1.42, 0.64, 0.77, 0, -0.76, 0.64, -0.07 },
	} },
	lean = { every = 14, tools = { "crook" }, keys = {
		{ 0, -21.5, -44.2, -0.3, 8, 32.2, 0, 71.3, 58.3, 12, 48.7, -48.8, 11.8, 13.5, 0, 7, -31.9, 18.4, 22.8, 0, -6, -16.6, -6.3, 0, 0, 0.82, 2.93, -1.26, 0.67, 2.31, -1.21, 0.9, 3.22, -1.28, 0.97, -0.24, 0, 0.24, 0.97, -0.07 },
		{ 1.6, -21.3, -44.2, 0.3, 8, 44.6, 0, 71.2, 58.1, 12, 48.7, -48.9, 11.8, 13.5, 0, 7, -31.9, 18.4, 22.8, 0, -6, -16.6, -6.3, 0, 0, 0.82, 2.93, -1.26, 0.67, 2.31, -1.21, 0.9, 3.22, -1.28, 0.97, -0.24, 0, 0.24, 0.97, -0.07 },
		{ 3, -21.2, -44.2, 0.5, 8, 39.9, 0, 71.1, 58, 12, 48.7, -48.9, 11.8, 13.5, 0, 7, -31.9, 18.4, 22.8, 0, -6, -16.6, -6.3, 0, 0, 0.82, 2.93, -1.26, 0.67, 2.31, -1.21, 0.9, 3.22, -1.28, 0.97, -0.24, 0, 0.24, 0.97, -0.07 },
		{ 5.6, -21.4, -44.2, 0.2, 8, 17.3, 0, 71.2, 58.1, 12, 48.7, -48.9, 11.8, 13.5, 0, 7, -31.9, 18.4, 22.8, 0, -6, -16.6, -6.3, 0, 0, 0.82, 2.93, -1.26, 0.67, 2.31, -1.21, 0.9, 3.22, -1.28, 0.97, -0.24, 0, 0.24, 0.97, -0.07 },
		{ 8.9, -21.3, -44.2, -0.4, 10.1, 17, 0, 71.2, 58.3, 12, 48.6, -48.8, 11.8, 13.5, 0, 7, -31.9, 18.4, 22.8, 0, -6, -16.6, -6.3, 0, 0, 0.82, 2.93, -1.26, 0.67, 2.31, -1.21, 0.9, 3.22, -1.28, 0.97, -0.24, 0, 0.24, 0.97, -0.07 },
		{ 10.9, -21.6, -44.1, -0.8, 8.9, 11.9, 0, 71.3, 58.5, 12, 48.7, -48.8, 11.8, 13.5, 0, 7, -31.9, 18.4, 22.8, 0, -6, -16.6, -6.3, 0, 0, 0.82, 2.93, -1.26, 0.67, 2.31, -1.21, 0.9, 3.22, -1.28, 0.97, -0.24, 0, 0.24, 0.97, -0.07 },
		{ 12.5, -21.7, -44.1, -0.8, 8, 16.5, 0, 71.4, 58.5, 12, 48.7, -48.8, 11.8, 13.5, 0, 7, -31.9, 18.4, 22.8, 0, -6, -16.6, -6.3, 0, 0, 0.82, 2.93, -1.26, 0.67, 2.31, -1.21, 0.9, 3.22, -1.28, 0.97, -0.24, 0, 0.24, 0.97, -0.07 },
		{ 14, -21.5, -44.2, -0.3, 8, 32.2, 0, 71.3, 58.3, 12, 48.7, -48.8, 11.8, 13.5, 0, 7, -31.9, 18.4, 22.8, 0, -6, -16.6, -6.3, 0, 0, 0.82, 2.93, -1.26, 0.67, 2.31, -1.21, 0.9, 3.22, -1.28, 0.97, -0.24, 0, 0.24, 0.97, -0.07 },
	} },
	bind = { every = 10.4, tools = { "sheaf" }, keys = {
		{ 0, -38, -17.5, 5, -12, 10, 0, 65.4, 71.5, 11.9, 50.7, -28.8, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.08, 2.34, -1.34, -0.33, 1.62, -1.55, -0.62, 2.12, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 1.2, -39.6, -14.1, 4.9, -12, 10, 0, 69, 69.1, 11.8, 53.1, -32, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.12, 2.34, -1.45, -0.33, 1.65, -1.55, -0.62, 2.15, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 1.8, -47.7, -5.3, 6.7, -12, 10, 0, 77.9, 65.5, 11.7, 61.2, -40.5, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.33, 2.22, -1.67, -0.33, 1.65, -1.55, -0.62, 2.14, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 2.2, -52, -1.7, 8.6, -12, 10, 0, 81.7, 65.1, 11.6, 65.1, -44.7, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.48, 2.15, -1.73, -0.33, 1.64, -1.55, -0.62, 2.13, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 2.9, -52.7, -2.2, 8.9, -12, 10, 0, 81.7, 65.2, 11.6, 65.3, -44.3, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.48, 2.12, -1.73, -0.33, 1.61, -1.55, -0.62, 2.11, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 3.3, -47.9, -7.3, 6.8, -12, 10, 0, 76.8, 65.9, 11.7, 60.5, -38.4, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.3, 2.2, -1.64, -0.33, 1.6, -1.55, -0.62, 2.1, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 3.6, -41.9, -14.1, 5.8, -12, 10, 0, 71.3, 68.5, 11.8, 54.4, -31.8, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.14, 2.3, -1.5, -0.33, 1.59, -1.55, -0.62, 2.09, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 3.8, -40.8, -15.5, 5.7, -12, 10, 0, 70.6, 69.1, 11.8, 53.2, -30.5, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.12, 2.33, -1.48, -0.33, 1.59, -1.55, -0.62, 2.09, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 4, -36.8, -20.3, 5.3, -12, 10, 0, 71.4, 68.9, 11.9, 48.9, -26.2, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.01, 2.46, -1.49, -0.33, 1.59, -1.55, -0.62, 2.09, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 4.2, -37.4, -19.5, 5.3, -12, 10, 0, 71.2, 69, 11.9, 49.6, -26.9, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.03, 2.44, -1.49, -0.33, 1.59, -1.55, -0.62, 2.09, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 4.4, -40.6, -15.5, 5.6, -12, 10, 0, 70.6, 69.1, 11.8, 53.1, -30.6, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.12, 2.33, -1.48, -0.33, 1.6, -1.55, -0.62, 2.1, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 4.6, -36.5, -20.2, 5.2, -12, 10, 0, 71.5, 68.9, 11.9, 48.7, -26.3, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.01, 2.47, -1.49, -0.33, 1.6, -1.55, -0.62, 2.1, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 4.8, -37, -19.3, 5.2, -12, 10, 0, 71.3, 69, 11.9, 49.4, -27.1, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.03, 2.45, -1.49, -0.33, 1.61, -1.55, -0.62, 2.11, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 5, -40, -15.4, 5.5, -12, 10, 0, 70.7, 69.2, 11.8, 52.8, -30.7, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.12, 2.35, -1.48, -0.33, 1.62, -1.55, -0.62, 2.11, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 5.3, -35.8, -19.6, 6.2, -8.5, 8.6, 0, 73.1, 72.1, 11.9, 49.1, -27.2, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.13, 2.53, -1.48, -0.33, 1.63, -1.55, -0.62, 2.12, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 5.6, -30.9, -24.6, 7.1, -2, 6, 0, 76.9, 75.2, 11.9, 44.5, -22.9, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.15, 2.75, -1.49, -0.33, 1.64, -1.55, -0.62, 2.13, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 5.8, -30, -25.3, 7, -2, 6, 0, 78, 75.8, 11.9, 43.7, -22.4, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.16, 2.8, -1.49, -0.33, 1.64, -1.55, -0.62, 2.14, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 5.9, -29.2, -26, 7.2, -2, 6, 0, 80.4, 77, 11.9, 42.9, -21.8, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.19, 2.88, -1.5, -0.33, 1.65, -1.55, -0.62, 2.14, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 6, -29.1, -26, 7.2, -2, 6, 0, 80.4, 77, 11.9, 42.9, -21.8, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.19, 2.89, -1.5, -0.33, 1.65, -1.55, -0.62, 2.14, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 6.1, -29.9, -25.2, 7, -2, 6, 0, 78.1, 75.8, 11.9, 43.7, -22.5, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.16, 2.81, -1.49, -0.33, 1.65, -1.55, -0.62, 2.15, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 6.3, -28.8, -26.1, 7.2, -2, 6, 0, 81.1, 77.3, 11.9, 42.8, -21.8, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.2, 2.91, -1.5, -0.33, 1.65, -1.55, -0.62, 2.15, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 6.5, -29.6, -25.3, 7, -2, 6, 0, 78.7, 76.1, 11.9, 43.5, -22.4, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.17, 2.83, -1.49, -0.33, 1.65, -1.55, -0.62, 2.15, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 6.7, -27.8, -24.5, 6.1, -4.8, 7, 0, 81.2, 77.1, 11.9, 42.3, -24, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.2, 2.96, -1.49, -0.34, 1.71, -1.53, -0.62, 2.21, -1.1, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 6.8, -24.6, -20.8, 4.2, -5.9, 7, 0, 79.4, 75.4, 12, 41.3, -28.9, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.17, 3.02, -1.43, -0.35, 1.86, -1.49, -0.63, 2.36, -1.06, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 7, -12.6, -12.9, 2.3, 2.8, 2.6, 0, 80.1, 71.4, 12, 40, -38.5, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.18, 3.33, -1.3, -0.37, 2.24, -1.38, -0.66, 2.74, -0.96, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 7.1, -8, -9.7, 1.7, 6.5, 5.7, 0, 79.6, 69.3, 12, 40.7, -41.3, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.18, 3.42, -1.24, -0.38, 2.39, -1.34, -0.67, 2.88, -0.92, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 7.2, -6.1, -8.6, 1.4, 8, 10.4, 0, 77.4, 68.7, 12.4, 40.9, -42.2, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.17, 3.41, -1.2, -0.38, 2.44, -1.33, -0.67, 2.94, -0.9, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 7.6, -7.4, -7.2, 1.4, 8, 23.4, 0, 57, 69.9, 32.8, 41.9, -43.1, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.13, 3.16, -1.12, -0.38, 2.43, -1.33, -0.67, 2.93, -0.9, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 7.9, -7.5, -7.6, 1.5, 8, 21.6, 0, 57.1, 70.1, 31.1, 41.5, -42.8, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.13, 3.13, -1.12, -0.38, 2.42, -1.33, -0.67, 2.92, -0.9, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 8.3, -6.4, -10, 1.7, 8, 5.3, 0, 65.3, 70.5, 15.1, 39.7, -41.5, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.13, 3.12, -1.12, -0.38, 2.41, -1.33, -0.67, 2.9, -0.9, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 8.8, -6.2, -11.3, 2.2, 8, -18.8, 0, 66.7, 70.8, 12, 39, -40.8, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.13, 3.11, -1.12, -0.38, 2.4, -1.33, -0.67, 2.89, -0.9, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 9.1, -6.2, -11.5, 2.3, 8, -24, 0, 66.6, 70.9, 12, 38.9, -40.7, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.13, 3.11, -1.12, -0.38, 2.39, -1.33, -0.67, 2.89, -0.9, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 9.4, -6.2, -11.3, 2.2, 8, -18.8, 0, 66.7, 70.8, 12, 39, -40.8, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.13, 3.11, -1.12, -0.38, 2.4, -1.33, -0.67, 2.89, -0.9, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 9.6, -8.4, -11.8, 2.3, 6.5, -8.9, 0, 66.2, 71.3, 12, 39.2, -40.2, 11.9, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.13, 3.05, -1.13, -0.38, 2.34, -1.34, -0.67, 2.84, -0.92, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 9.8, -21.7, -15.3, 3.7, -2, 5, 0, 64.1, 72.7, 11.9, 42, -34.9, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.1, 2.72, -1.23, -0.36, 2, -1.44, -0.65, 2.5, -1.01, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 10, -35.9, -17.4, 5, -10.5, 9.3, 0, 64.9, 71.8, 11.9, 49.2, -29.4, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.08, 2.38, -1.32, -0.34, 1.67, -1.53, -0.62, 2.17, -1.1, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 10.1, -38.3, -17.6, 5.1, -12, 10, 0, 65.4, 71.5, 11.8, 50.8, -28.6, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.08, 2.33, -1.34, -0.33, 1.61, -1.55, -0.62, 2.11, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
		{ 10.4, -38, -17.5, 5, -12, 10, 0, 65.4, 71.5, 11.9, 50.7, -28.8, 11.8, 4.9, 0, 7, -25.1, 20.2, 22, 0, -6, -22.5, 0.5, 0, 0, -0.08, 2.34, -1.34, -0.33, 1.62, -1.55, -0.62, 2.12, -1.12, 0.94, 0.34, 0, -0.34, 0.93, -0.14 },
	} },
	load = { every = 9.6, tools = { "sheaf" }, keys = {
		{ 0, -107.1, 0, 0, -12, 0, 0, 110.5, 38.5, 12, 110.5, -38.5, 12, 23.9, 0, 7, -70.5, 46.6, 52.7, 0, -6, -68.7, 15.9, 0, 0, 0.5, 0.05, -1.58, -0.5, 0.05, -1.58, 0, 0.1, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 0.1, -103.8, 0, 0, -12, 0, 0, 106.4, 37.3, 12, 106.4, -37.3, 12, 23.9, 0, 7, -70.5, 46.6, 52.7, 0, -6, -68.7, 15.9, 0, 0, 0.5, 0.12, -1.58, -0.5, 0.12, -1.58, 0, 0.17, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 0.2, -95.8, 0, 0, -12, 0, 0, 97.2, 35.5, 12, 97.2, -35.5, 12, 23.8, 0, 7, -70.3, 46.5, 52.6, 0, -6, -68.5, 15.9, 0, 0, 0.5, 0.31, -1.58, -0.5, 0.31, -1.58, 0, 0.36, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 0.4, -79.4, 0, 0, -9.5, 0, 0, 81.4, 34.6, 12, 81.4, -34.6, 12, 18.8, 0, 7, -59.5, 40.7, 45.8, 0, -6, -57.5, 11.8, 0, 0, 0.5, 0.79, -1.58, -0.5, 0.79, -1.58, 0, 0.84, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 0.5, -73.1, 0, 0, -8.6, 0, 0, 76.4, 34.8, 12, 76.4, -34.8, 12, 16.5, 0, 7, -54.8, 38.3, 42.9, 0, -6, -52.8, 9.9, 0, 0, 0.5, 0.98, -1.58, -0.5, 0.98, -1.58, 0, 1.03, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 0.6, -70.7, 0, 0, -8.3, 0, 0, 74.6, 34.8, 12, 74.6, -34.8, 12, 15.6, 0, 7, -53, 37.3, 41.7, 0, -6, -50.8, 9.1, 0, 0, 0.5, 1.05, -1.58, -0.5, 1.05, -1.58, 0, 1.1, -1.7, 1, -0.05, 0, 0.05, 1, 0 },
		{ 0.8, -66.6, 0, 0, -7.7, 0, 0, 70.6, 34.3, 12, 70.6, -34.3, 12, 14.2, 0, 7, -50.1, 35.8, 39.9, 0, -6, -47.9, 7.9, 0, 0, 0.53, 1.15, -1.55, -0.53, 1.15, -1.55, 0, 1.23, -1.68, 0.92, -0.4, 0, 0.4, 0.92, 0 },
		{ 1, -56.5, 0, 0, -6.4, 0, 0, 62.3, 34.2, 12, 62.3, -34.2, 12, 10.3, 0, 7, -42, 31.7, 35, 0, -6, -39.5, 4.4, 0, 0, 0.57, 1.41, -1.49, -0.57, 1.41, -1.49, 0, 1.53, -1.64, 0.61, -0.79, 0, 0.79, 0.61, 0 },
		{ 1.1, -50.5, 0, 0, -5.7, 0, 0, 58.1, 34.5, 12, 58.1, -34.5, 12, 7.6, 0, 7, -36.6, 29, 31.7, 0, -6, -33.7, 2, 0, 0, 0.59, 1.56, -1.46, -0.59, 1.56, -1.46, 0, 1.69, -1.61, 0.4, -0.92, 0, 0.92, 0.4, 0 },
		{ 1.3, -39.3, 0, 0, -4.3, 0, 0, 51.5, 35.5, 12, 51.5, -35.5, 12, 1.3, 0, 7, -24, 22.7, 23.7, 0, -6, -19.5, -4.3, 0, 0, 0.62, 1.83, -1.41, -0.62, 1.83, -1.41, 0, 1.99, -1.57, 0.05, -1, 0, 1, 0.05, 0 },
		{ 1.4, -35.4, 0, 0, -4, 0, 0, 49.7, 36, 12, 49.7, -36, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 1.93, -1.4, -0.62, 1.93, -1.4, 0, 2.08, -1.56, 0, -1, 0, 1, 0, 0 },
		{ 1.5, -33.7, 0, 0, -4, 0, 0, 49.1, 36.2, 12, 49.1, -36.2, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 1.96, -1.39, -0.62, 1.96, -1.39, 0, 2.12, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 1.7, -40, -0.1, -0.1, -3.1, 1.6, 0, 56.3, 31.6, 12, 56.2, -31.4, 12, 0.4, 0, 7, -22.3, 21.9, 22.6, 0, -6, -17.4, -5.2, 0, 0, 0.68, 1.86, -1.54, -0.68, 1.86, -1.54, 0, 2.1, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 1.9, -45.9, -0.1, -0.2, -2, 7.7, 0, 64, 27.9, 12, 63.8, -27.5, 12, 3.4, 0, 7, -28.2, 24.8, 26.5, 0, -6, -24.4, -2.1, 0, 0, 0.74, 1.76, -1.69, -0.74, 1.76, -1.69, 0, 2.08, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 2.5, -44.1, 0, 0.1, -1.4, 14, 0, 63.2, 27.7, 12, 63.3, -27.8, 12, 1.9, 0, 7, -25.2, 23.4, 24.6, 0, -6, -21, -3.6, 0, 0, 0.74, 1.81, -1.69, -0.74, 1.81, -1.69, 0, 2.13, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 3.2, -43.1, 0.1, 0.2, -1.3, 4.5, 0, 62.8, 27.6, 12, 63, -28, 12, 1, 0, 7, -23.5, 22.5, 23.4, 0, -6, -18.9, -4.5, 0, 0, 0.74, 1.84, -1.69, -0.74, 1.84, -1.69, 0, 2.16, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 4.1, -46.1, -0.1, -0.2, -1.7, -12.8, 0, 64.1, 27.9, 12, 63.9, -27.4, 12, 3.5, 0, 7, -28.4, 24.9, 26.6, 0, -6, -24.7, -1.9, 0, 0, 0.74, 1.75, -1.69, -0.74, 1.75, -1.69, 0, 2.07, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 4.7, -44.9, 0, -0.1, -1.6, -11.7, 0, 63.6, 27.8, 12, 63.5, -27.7, 12, 2.6, 0, 7, -26.6, 24, 25.5, 0, -6, -22.6, -2.9, 0, 0, 0.74, 1.79, -1.69, -0.74, 1.79, -1.69, 0, 2.11, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 4.9, -44.1, 0, 0.1, -1.8, -7.7, 0, 63.2, 27.7, 12, 63.3, -27.8, 12, 1.9, 0, 7, -25.3, 23.4, 24.6, 0, -6, -21.1, -3.6, 0, 0, 0.74, 1.81, -1.69, -0.74, 1.81, -1.69, 0, 2.13, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 5.1, -38.9, 0.1, 0.1, -3, -1.6, 0, 55.9, 31.5, 12, 56, -31.6, 12, -0.6, 0, 7, -20.4, 21, 21.2, 0, -6, -14.9, -6.4, 0, 0, 0.68, 1.89, -1.54, -0.68, 1.89, -1.54, 0, 2.13, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 5.3, -33.7, 0, 0, -4, 0, 0, 49.1, 36.2, 12, 49.1, -36.2, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 1.96, -1.39, -0.62, 1.96, -1.39, 0, 2.12, -1.55, 0, -1, 0, 1, 0, 0 },
		{ 5.4, -27.1, 0, 0, -4, 0, 0, 47.9, 36.7, 12, 47.9, -36.7, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 2.11, -1.4, -0.62, 2.11, -1.4, 0, 2.27, -1.56, 0, -1, 0, 1, 0, 0 },
		{ 5.6, -2.5, 0, 0, -4, 0, 0, 48.3, 35.2, 20.2, 48.3, -35.2, 20.2, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 2.83, -1.43, -0.62, 2.83, -1.43, 0, 2.99, -1.59, 0, -1, 0, 1, 0, 0 },
		{ 5.7, 0, 0, 0, -2.4, 0, 0, 45.8, 34.4, 38.1, 45.8, -34.4, 38.1, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 3.1, -1.44, -0.62, 3.1, -1.44, 0, 3.26, -1.6, 0, -1, 0, 1, 0, 0 },
		{ 5.8, -1.1, 0, 0, -1, 0, 0, 41.4, 35.3, 52.5, 41.4, -35.3, 52.5, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 3.19, -1.42, -0.62, 3.19, -1.42, 0, 3.35, -1.58, 0, -1, 0, 1, 0, 0 },
		{ 5.9, 1.3, 0, 0, 4.1, 0, 0, 38.9, 37.7, 74.4, 38.9, -37.7, 74.4, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 3.52, -1.28, -0.62, 3.52, -1.28, 0, 3.68, -1.44, 0, -1, 0, 1, 0, 0 },
		{ 6.1, 3.7, 0, 0, 18, 0, 0, 74.5, 46.6, 86.2, 74.5, -46.6, 86.2, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.41, -0.92, -0.62, 4.41, -0.92, 0, 4.57, -1.08, 0, -1, 0, 1, 0, 0 },
		{ 6.2, 3.4, 0, 0, 18, 0, 0, 87.5, 50, 80.2, 87.5, -50, 80.2, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.59, -0.84, -0.62, 4.59, -0.84, 0, 4.75, -1, 0, -1, 0, 1, 0, 0 },
		{ 6.4, 3, 0, 0, 18, 0, 0, 88.6, 49.8, 78.8, 88.6, -49.8, 78.8, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.6, -0.86, -0.62, 4.6, -0.86, 0, 4.76, -1.02, 0, -1, 0, 1, 0, 0 },
		{ 6.5, 1.5, 0, 0, 18, 0, 0, 96.2, 47, 66.6, 96.2, -47, 66.6, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.65, -0.98, -0.62, 4.65, -0.98, 0, 4.81, -1.14, 0, -1, 0, 1, 0, 0 },
		{ 6.6, -1.5, 0, 0, 18, 0, 0, 111.3, 44.4, 43.7, 111.3, -44.4, 43.7, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.74, -1.16, -0.62, 4.74, -1.16, 0, 4.9, -1.32, 0, -1, 0, 1, 0, 0 },
		{ 6.8, -18.8, 0, 0, 18, 0, 0, 155.1, 76.1, 11.9, 155.1, -76.1, 11.9, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.91, -1.52, -0.62, 4.91, -1.52, 0, 5.07, -1.68, 0, -1, 0, 1, 0, 0 },
		{ 6.9, -19.4, 0, 0, 18, 0, 0, 156.9, 78.4, 11.6, 156.9, -78.4, 11.6, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.98, -1.57, -0.62, 4.98, -1.57, 0, 5.1, -1.75, 0, -1, 0, 1, 0, 0 },
		{ 7, -19.6, 0, 0, 18, 0, 0, 156.6, 77.9, 11.7, 156.6, -77.9, 11.7, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.95, -1.58, -0.62, 4.95, -1.58, 0, 5.09, -1.93, 0, -1, 0, 1, 0, 0 },
		{ 7.1, -20.4, 0, 0, 18, 0, 0, 155.4, 76.4, 11.8, 155.4, -76.4, 11.8, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.87, -1.6, -0.62, 4.87, -1.6, 0, 5.05, -2.39, 0, -1, 0, 1, 0, 0 },
		{ 7.3, -13.3, 0, 0, 18, 0, 0, 132.2, 44.2, 12, 132.2, -44.2, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.59, -1.67, -0.62, 4.59, -1.67, 0, 4.95, -3.56, 0, -1, 0, 1, 0, 0 },
		{ 7.4, -10.1, 0, 0, 17.8, 0, 0, 119.9, 37.1, 12, 119.9, -37.1, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.39, -1.72, -0.62, 4.39, -1.72, 0, 4.91, -4.02, 0, -1, 0, 1, 0, 0 },
		{ 7.5, -8.3, 0, 0, 14.3, 0, 0, 109.1, 33.4, 12, 109.1, -33.4, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 4.16, -1.76, -0.62, 4.16, -1.76, 0, 4.9, -4.2, 0, -1, 0, 1, 0, 0 },
		{ 7.6, -7.8, 0, 0, 10.4, 0, 0, 99.4, 31.5, 12, 99.4, -31.5, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 3.92, -1.81, -0.62, 3.92, -1.81, 0, 3.79, -4.2, 0, -1, 0, 1, 0, 0 },
		{ 7.8, -10.6, 0, 0, 1.9, 0, 0, 83.2, 30.4, 12, 83.2, -30.4, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 3.37, -1.86, -0.62, 3.37, -1.86, 0, -1.09, -4.2, 0, -1, 0, 1, 0, 0 },
		{ 7.9, -13.8, 0, 0, -2.6, 0, 0, 76.6, 30.6, 12, 76.6, -30.6, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 3.09, -1.86, -0.62, 3.09, -1.86, 0, -2.2, -4.2, 1, 0, 0, 0, 1, 0 },
		{ 8, -18.3, 0, 0, -4, 0, 0, 71.1, 31, 12, 71.1, -31, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 2.81, -1.84, -0.62, 2.81, -1.84, 0, -2.2, -4.06, 1, 0, 0, 0, 1, 0 },
		{ 8.1, -23.9, 0, 0, -4, 0, 0, 66.8, 31.6, 12, 66.8, -31.6, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 2.53, -1.8, -0.62, 2.53, -1.8, 0, -2.2, -3.7, 1, 0, 0, 0, 1, 0 },
		{ 8.3, -37.9, 0, 0, -4, 0, 0, 62.4, 32.4, 12, 62.4, -32.4, 12, -0.9, 0, 7, -19.9, 20.7, 20.8, 0, -6, -14.1, -6.7, 0, 0, 0.62, 2.02, -1.7, -0.62, 2.02, -1.7, 0, -2.2, -2.68, 1, 0, 0, 0, 1, 0 },
		{ 8.4, -44.7, 0, 0, -4.5, 0, 0, 62, 32.4, 12, 62, -32.4, 12, 2.5, 0, 7, -26.5, 23.9, 25.4, 0, -6, -22.4, -3, 0, 0, 0.62, 1.79, -1.63, -0.62, 1.79, -1.63, 0, -2.2, -2.2, 1, 0, 0, 0, 1, 0 },
		{ 8.5, -50.5, 0, 0, -5.5, 0, 0, 62.1, 32.4, 12, 62.1, -32.4, 12, 7, 0, 7, -35.4, 28.4, 31, 0, -6, -32.4, 1.4, 0, 0, 0.62, 1.59, -1.57, -0.62, 1.59, -1.57, 0, -2.2, -1.84, 1, 0, 0, 0, 1, 0 },
		{ 8.6, -55.6, 0, 0, -6.4, 0, 0, 62.6, 32.3, 12, 62.6, -32.3, 12, 10, 0, 7, -41.4, 31.4, 34.6, 0, -6, -38.8, 4.2, 0, 0, 0.62, 1.43, -1.52, -0.62, 1.43, -1.52, 0, -2.2, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 8.7, -59.6, 0, 0, -7, 0, 0, 63.4, 32.1, 12, 63.4, -32.1, 12, 12, 0, 7, -45.4, 33.5, 37.1, 0, -6, -43, 5.9, 0, 0, 0.62, 1.31, -1.48, -0.62, 1.31, -1.48, 0, -2.14, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 8.8, -62.2, 0, 0, -7.4, 0, 0, 64.1, 32, 12, 64.1, -32, 12, 13.1, 0, 7, -47.8, 34.7, 38.6, 0, -6, -45.5, 7, 0, 0, 0.62, 1.23, -1.46, -0.62, 1.23, -1.46, 0, -1.96, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 9, -63.1, 0, 0, -7.5, 0, 0, 64.3, 32, 12, 64.3, -32, 12, 13.5, 0, 7, -48.6, 35.1, 39.1, 0, -6, -46.4, 7.3, 0, 0, 0.62, 1.2, -1.45, -0.62, 1.2, -1.45, 0, -1.39, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 9.1, -69.3, 0, 0, -8.4, 0, 0, 68.9, 31.6, 12, 68.9, -31.6, 12, 15.8, 0, 7, -53.4, 37.6, 42, 0, -6, -51.3, 9.3, 0, 0, 0.61, 1.03, -1.46, -0.61, 1.03, -1.46, 0, -1.05, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 9.3, -92.4, 0, 0, -11.6, 0, 0, 91.3, 32.7, 12, 91.3, -32.7, 12, 23.1, 0, 7, -68.9, 45.7, 51.7, 0, -6, -67.1, 15.4, 0, 0, 0.56, 0.38, -1.51, -0.56, 0.38, -1.51, 0, -0.4, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 9.4, -101.1, 0, 0, -12, 0, 0, 102, 35.2, 12, 102, -35.2, 12, 23.9, 0, 7, -70.5, 46.6, 52.7, 0, -6, -68.7, 15.9, 0, 0, 0.53, 0.17, -1.55, -0.53, 0.17, -1.55, 0, -0.14, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 9.5, -105.8, 0, 0, -12, 0, 0, 108.5, 37.5, 12, 108.5, -37.5, 12, 23.9, 0, 7, -70.5, 46.6, 52.7, 0, -6, -68.7, 15.9, 0, 0, 0.51, 0.08, -1.57, -0.51, 0.08, -1.57, 0, 0.04, -1.7, 1, 0, 0, 0, 1, 0 },
		{ 9.6, -107.1, 0, 0, -12, 0, 0, 110.5, 38.5, 12, 110.5, -38.5, 12, 23.9, 0, 7, -70.5, 46.6, 52.7, 0, -6, -68.7, 15.9, 0, 0, 0.5, 0.05, -1.58, -0.5, 0.05, -1.58, 0, 0.1, -1.7, 1, 0, 0, 0, 1, 0 },
	} },
	stack = { every = 11.6, tools = { "billets" }, keys = {
		{ 0, -97.4, -15.1, -35.2, -16, -22.4, 0, 88.8, 30.1, 12, 121.7, -69.3, 11.9, 22.2, 0, 8, -69, 46.9, 52.6, 0, -6, -67.5, 14.9, 0, 0, 2, 0.67, -0.21, 0.93, 0.67, -1.78, 1.55, 0.75, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 0.4, -96.7, -15.6, -34.5, -16, -22.2, 0, 87.5, 29.9, 12, 120.7, -68.9, 11.9, 22.2, 0, 8, -69, 46.9, 52.6, 0, -6, -67.5, 14.9, 0, 0, 1.99, 0.68, -0.21, 0.91, 0.68, -1.78, 1.53, 0.76, -1.05, 0.57, 0, 0.82, 0, 1, 0 },
		{ 0.5, -91.6, -18.1, -29.2, -15.8, -21, 0, 79, 29.2, 12, 114.1, -66.3, 11.9, 21.9, 0, 8, -68.5, 46.6, 52.2, 0, -6, -67, 14.7, 0, 0, 1.92, 0.76, -0.28, 0.77, 0.76, -1.78, 1.42, 0.84, -1.09, 0.61, 0, 0.79, 0, 1, 0 },
		{ 0.6, -81.7, -20.2, -20.5, -14.8, -18.7, 0, 67.2, 29.5, 12, 103.5, -62.1, 11.9, 20.4, 0, 8, -65.2, 44.8, 50.1, 0, -6, -63.6, 13.5, 0, 0, 1.8, 0.9, -0.39, 0.5, 0.9, -1.78, 1.23, 0.98, -1.15, 0.69, 0, 0.73, 0, 1, 0 },
		{ 0.8, -51.4, -16.8, -4.7, -12, -11.3, 0, 50.4, 35.9, 12, 76.2, -51, 12, 15.9, 0, 8, -55.6, 39.7, 44.1, 0, -6, -53.9, 9.8, 0, 0, 1.5, 1.27, -0.79, -0.18, 1.27, -1.68, 0.71, 1.35, -1.32, 0.88, 0, 0.47, 0, 1, 0 },
		{ 0.9, -38.8, -11.9, -1.5, -10.5, -7, 0, 50.7, 39.4, 12, 65.5, -46.9, 12, 13.3, 0, 8, -50.1, 36.8, 40.7, 0, -6, -48.2, 7.5, 0, 0, 1.32, 1.46, -1.03, -0.49, 1.46, -1.6, 0.44, 1.54, -1.41, 0.95, 0, 0.3, 0, 1, 0 },
		{ 1, -31.3, -6.3, -0.4, -9.3, -3.3, 0, 54.2, 41.2, 12, 60.5, -44.3, 12, 10.8, 0, 8, -44.9, 34.1, 37.5, 0, -6, -42.9, 5.3, 0, 0, 1.14, 1.62, -1.24, -0.74, 1.62, -1.52, 0.22, 1.7, -1.48, 0.99, 0, 0.15, 0, 1, 0 },
		{ 1.1, -28, -1.8, -0.1, -8.5, -0.9, 0, 58.1, 41.8, 12, 59.6, -42.6, 12, 8.8, 0, 8, -40.9, 32.1, 35.1, 0, -6, -38.7, 3.6, 0, 0, 1, 1.73, -1.39, -0.89, 1.73, -1.47, 0.06, 1.81, -1.53, 1, 0, 0.04, 0, 1, 0 },
		{ 1.3, -27.1, 0, 0, -8.1, 0, 0, 59.8, 41.9, 12, 59.8, -41.9, 12, 8, 0, 8, -39.3, 31.3, 34.1, 0, -6, -37, 2.9, 0, 0, 0.95, 1.77, -1.45, -0.95, 1.77, -1.45, 0, 1.85, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 2.3, -27.8, 0, 0, -8.2, 0, 0, 60.7, 41.7, 12, 60.7, -41.7, 12, 8.1, 0, 8, -39.5, 31.4, 34.3, 0, -6, -37.2, 3, 0, 0, 0.95, 1.76, -1.46, -0.95, 1.76, -1.46, 0, 1.84, -1.56, 1, 0, 0, 0, 1, 0 },
		{ 2.7, -39.8, 0, 0, -9, 0, 0, 76.7, 39.2, 12, 76.7, -39.2, 12, 10, 0, 8, -43.3, 33.3, 36.6, 0, -6, -41.2, 4.6, 0, 0, 0.95, 1.66, -1.71, -0.95, 1.66, -1.71, 0, 1.74, -1.81, 1, 0, 0, 0, 1, 0 },
		{ 3.1, -54, 0, 0, -9.9, 0, 0, 98.3, 40.1, 12, 98.3, -40.1, 12, 12, 0, 8, -47.4, 35.4, 39, 0, -6, -45.4, 6.4, 0, 0, 0.95, 1.54, -2, -0.95, 1.54, -2, 0, 1.62, -2.1, 1, 0, 0, 0, 1, 0 },
		{ 3.5, -56.8, 0, 0, -10, 0, 0, 102.8, 40.9, 12, 102.8, -40.9, 12, 12.3, 0, 8, -48.1, 35.8, 39.5, 0, -6, -46.2, 6.7, 0, 0, 0.95, 1.52, -2.05, -0.95, 1.52, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 3.9, -56.8, 0, 0, -10, 0, 0, 102.8, 40.9, 12, 102.8, -40.9, 12, 12.3, 0, 8, -48.1, 35.8, 39.5, 0, -6, -46.2, 6.7, 0, 0, 0.95, 1.52, -2.05, -0.95, 1.52, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 4, -58.6, 0, 0, -7.9, 0, 0, 110.5, 62.9, 12, 110.5, -62.9, 12, 7.3, 0, 8, -37.9, 30.6, 33.3, 0, -6, -35.5, 2.2, 0, 0, 0.52, 1.8, -2.05, -0.52, 1.8, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 4.1, -55.7, 0, 0, -6.9, 0, 0, 110.6, 62.9, 12, 110.6, -62.9, 12, 4.7, 0, 8, -32.6, 27.9, 30, 0, -6, -29.8, -0.2, 0, 0, 0.52, 1.93, -2.05, -0.52, 1.93, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 4.2, -54.6, 0, 0, -6.5, 0, 0, 110.7, 63, 12, 110.7, -63, 12, 3.4, 0, 8, -30.1, 26.6, 28.5, 0, -6, -27.1, -1.4, 0, 0, 0.52, 1.98, -2.05, -0.52, 1.98, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 4.3, -55.4, 0, 0, -6.8, 0, 0, 110.6, 62.9, 12, 110.6, -62.9, 12, 4.3, 0, 8, -31.8, 27.5, 29.5, 0, -6, -28.9, -0.6, 0, 0, 0.52, 1.95, -2.05, -0.52, 1.95, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 4.5, -61.9, 0, 0, -8.9, 0, 0, 111.1, 63.2, 12, 111.1, -63.2, 12, 9.8, 0, 8, -42.9, 33.1, 36.3, 0, -6, -40.7, 4.4, 0, 0, 0.52, 1.67, -2.05, -0.52, 1.67, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 4.7, -56.2, 0, 0, -7.1, 0, 0, 110.5, 62.9, 12, 110.5, -62.9, 12, 5.1, 0, 8, -33.5, 28.3, 30.6, 0, -6, -30.8, 0.2, 0, 0, 0.52, 1.91, -2.05, -0.52, 1.91, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 4.8, -54.7, 0, 0, -6.6, 0, 0, 110.7, 63, 12, 110.7, -63, 12, 3.5, 0, 8, -30.3, 26.7, 28.6, 0, -6, -27.3, -1.3, 0, 0, 0.52, 1.98, -2.05, -0.52, 1.98, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 4.9, -55.1, 0, 0, -6.7, 0, 0, 110.6, 63, 12, 110.6, -63, 12, 4, 0, 8, -31.1, 27.2, 29.1, 0, -6, -28.2, -0.9, 0, 0, 0.52, 1.96, -2.05, -0.52, 1.96, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 5.1, -61, 0, 0, -8.6, 0, 0, 110.9, 63.1, 12, 110.9, -63.1, 12, 9.2, 0, 8, -41.6, 32.5, 35.5, 0, -6, -39.4, 3.9, 0, 0, 0.52, 1.71, -2.05, -0.52, 1.71, -2.05, 0, 1.6, -2.15, 1, 0, 0, 0, 1, 0 },
		{ 5.2, -62.4, 0, 0, -9.1, 0, 0, 110.7, 62.9, 12, 110.7, -62.9, 12, 10.3, 0, 8, -44, 33.7, 37, 0, -6, -41.9, 4.9, 0, 0, 0.53, 1.64, -2.04, -0.53, 1.64, -2.04, 0, 1.58, -2.18, 1, 0, 0, 0, 1, 0 },
		{ 5.3, -60.3, 0, 0, -8.9, 0, 0, 107.7, 60.8, 12, 107.7, -60.8, 12, 10.1, 0, 8, -43.5, 33.4, 36.6, 0, -6, -41.3, 4.7, 0, 0, 0.54, 1.66, -2.02, -0.54, 1.66, -2.02, 0, 1.48, -2.34, 1, 0, 0, 0, 1, 0 },
		{ 5.6, -46.9, 0, 0, -4.5, 0, 0, 88.9, 51.8, 12, 88.9, -51.8, 12, 7, 0, 8, -37.3, 30.2, 32.9, 0, -6, -34.8, 2, 0, 0, 0.64, 1.74, -1.81, -0.64, 1.74, -1.81, 0, 0.94, -3.21, 1, 0, 0, 0, 1, 0 },
		{ 5.7, -41.3, 0, 0, -2.3, 0, 0, 81.2, 49.6, 12, 81.2, -49.6, 12, 5.7, 0, 8, -34.5, 28.9, 31.2, 0, -6, -31.9, 0.7, 0, 0, 0.69, 1.78, -1.72, -0.69, 1.78, -1.72, 0, 0.79, -3.45, 1, 0, 0, 0, 1, 0 },
		{ 5.8, -35.3, 0, 0, -0.1, 0, 0, 73.6, 48.1, 12, 73.6, -48.1, 12, 4.4, 0, 8, -31.9, 27.6, 29.6, 0, -6, -29.1, -0.5, 0, 0, 0.74, 1.83, -1.62, -0.74, 1.83, -1.62, 0, 0.71, -3.59, 1, 0, 0, 0, 1, 0 },
		{ 5.9, -29.3, 0, 0, 1.9, 0, 0, 66.2, 47.2, 12, 66.2, -47.2, 12, 3.2, 0, 8, -29.7, 26.4, 28.2, 0, -6, -26.7, -1.6, 0, 0, 0.79, 1.87, -1.51, -0.79, 1.87, -1.51, 0.06, 0.63, -3.5, 1, 0, 0, 0, 1, 0 },
		{ 6, -23.2, 0, 0, 3.8, 0, 0, 59.2, 46.8, 12, 59.2, -46.8, 12, 2.4, 0, 8, -28, 25.6, 27.2, 0, -6, -24.8, -2.4, 0, 0, 0.84, 1.91, -1.42, -0.84, 1.91, -1.42, 0.37, 0.25, -2.98, 1, 0, 0, 0, 1, 0 },
		{ 6.1, -17.3, 0, 0, 5.3, 0, 0, 52.9, 46.9, 12, 52.9, -46.9, 12, 1.9, 0, 8, -26.9, 25.1, 26.5, 0, -6, -23.6, -2.9, 0, 0, 0.89, 1.95, -1.32, -0.89, 1.95, -1.32, 0.82, -0.28, -2.25, 1, 0, 0, 0, 1, 0 },
		{ 6.2, -12.2, -3.1, 0.4, 6.4, 3.2, 0, 46.7, 51.8, 12, 49.3, -44, 12, 1.6, 0, 8, -26.4, 24.8, 26.2, 0, -6, -23, -3.2, 0, 0, 0.91, 1.99, -1.16, -0.92, 1.99, -1.33, 1.25, -0.8, -1.54, 0.78, 0, 0.63, 0, 1, 0 },
		{ 6.3, -7.6, -2.1, 0.5, 6.9, 8.7, 0, 42.8, 51.2, 12, 44.5, -45.8, 12, 1.5, 0, 8, -26.3, 24.8, 26.1, 0, -6, -22.8, -3.3, 0, 0, 0.94, 2.02, -1.12, -0.95, 2.02, -1.24, 1.52, -1.12, -1.1, 0.58, 0, 0.81, 0, 1, 0 },
		{ 6.5, -2, 0.3, 0.5, 7, 17.8, 0, 38, 48.9, 12, 39.2, -48.9, 12, 1.5, 0, 8, -26.3, 24.8, 26.1, 0, -6, -22.8, -3.3, 0, 0, 1, 2.05, -1.1, -1, 2.05, -1.1, 1.55, -1.15, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 6.8, -1.8, 0.5, 0.7, 7, 24, 0, 37.6, 48.8, 12, 39.2, -49, 12, 1.5, 0, 8, -26.3, 24.8, 26.1, 0, -6, -22.8, -3.3, 0, 0, 1, 2.05, -1.1, -1, 2.05, -1.1, 1.55, -1.15, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 7.1, -1.8, 0.4, 0.6, 7, 18.9, 0, 37.8, 48.8, 12, 39, -49, 12, 1.5, 0, 8, -26.3, 24.8, 26.1, 0, -6, -22.8, -3.3, 0, 0, 1, 2.05, -1.1, -1, 2.05, -1.1, 1.55, -1.15, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 7.8, -1.8, -0.3, -0.5, 6.9, -15.7, 0, 38.9, 48.9, 12, 37.9, -48.8, 12, 1.5, 0, 8, -26.3, 24.8, 26.1, 0, -6, -22.8, -3.3, 0, 0, 1, 2.05, -1.1, -1, 2.05, -1.1, 1.55, -1.15, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 8, -1.8, -0.4, -0.6, 5.2, -19.1, 0, 39.1, 49, 12, 37.8, -48.8, 12, 1.5, 0, 8, -26.3, 24.8, 26.1, 0, -6, -22.8, -3.3, 0, 0, 1, 2.05, -1.1, -1, 2.05, -1.1, 1.55, -1.15, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 8.7, -4.5, -0.9, 0.1, -5.5, -0.5, 0, 34.7, 48.7, 22.4, 29.2, -49.1, 31, 1.7, 0, 8, -26.6, 24.9, 26.3, 0, -6, -23.2, -3.1, 0, 0, 1.01, 2.04, -1.1, -0.98, 2.04, -1.12, 1.55, -1.15, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 9.1, -11.4, -4.1, 0.1, -6.5, -2, 0, 43.5, 44.6, 16.7, 46, -48, 15.1, 3.4, 0, 8, -29.9, 26.6, 28.4, 0, -6, -26.9, -1.5, 0, 0, 1.09, 1.98, -1.16, -0.83, 1.98, -1.3, 1.55, -1.15, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 9.7, -33.8, -14.3, -1.5, -8.1, -7.2, 0, 62.7, 39.1, 12, 73.3, -47.5, 12, 7.9, 0, 8, -39.1, 31.2, 34, 0, -6, -36.8, 2.8, 0, 0, 1.32, 1.77, -1.24, -0.38, 1.77, -1.74, 1.55, -1.15, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 9.9, -42.6, -18, -3.1, -8.9, -9.3, 0, 67.4, 38.3, 12, 82.8, -48.9, 12, 9.9, 0, 8, -43.1, 33.2, 36.4, 0, -6, -41, 4.6, 0, 0, 1.42, 1.67, -1.21, -0.19, 1.67, -1.87, 1.55, -1.11, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 10.2, -56.2, -22.9, -7.5, -10.4, -12.6, 0, 72, 37.7, 12, 95, -52.7, 12, 13.1, 0, 8, -49.7, 36.6, 40.5, 0, -6, -47.8, 7.4, 0, 0, 1.56, 1.47, -1.09, 0.09, 1.47, -1.97, 1.55, -0.83, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 10.7, -77.9, -24, -20.2, -13.4, -17.7, 0, 76.9, 35.2, 12, 108.1, -60, 11.9, 18.3, 0, 8, -60.7, 42.4, 47.3, 0, -6, -59.1, 11.8, 0, 0, 1.79, 1.08, -0.7, 0.53, 1.08, -1.94, 1.55, -0.07, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 11.1, -90.8, -19.4, -29.9, -15.4, -20.8, 0, 82.9, 31.9, 12, 116, -65.5, 11.9, 21.4, 0, 8, -67.3, 45.9, 51.5, 0, -6, -65.7, 14.3, 0, 0, 1.93, 0.81, -0.38, 0.8, 0.81, -1.84, 1.55, 0.5, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 11.4, -96.2, -16, -34.3, -16, -22.1, 0, 87.5, 30.4, 12, 120.6, -68.6, 11.9, 22.2, 0, 8, -69, 46.9, 52.6, 0, -6, -67.5, 14.9, 0, 0, 1.99, 0.69, -0.24, 0.91, 0.69, -1.79, 1.55, 0.73, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
		{ 11.6, -97.4, -15.1, -35.2, -16, -22.4, 0, 88.8, 30.1, 12, 121.7, -69.3, 11.9, 22.2, 0, 8, -69, 46.9, 52.6, 0, -6, -67.5, 14.9, 0, 0, 2, 0.67, -0.21, 0.93, 0.67, -1.78, 1.55, 0.75, -1.05, 0.56, 0, 0.83, 0, 1, 0 },
	} },
	turf = { every = 7.8, tools = { "turf" }, keys = {
		{ 0, -92.6, -17.1, -21.8, -14.9, -23.2, 0, 64.5, 6.7, 12, 100.1, -57.9, 11.9, 20.7, 0, 8, -60.4, 39.7, 44.5, 0, -6, -59.3, 14.8, 0, 0, 1.93, 1.07, -0.24, 1.06, 1.07, -1.63, 1.6, 0.95, -1, 0.53, 0, 0.85, 0, 1, 0 },
		{ 0.4, -91.7, -17.2, -21.3, -14.8, -23, 0, 63.5, 6.6, 12, 99.2, -57.6, 11.9, 20.6, 0, 8, -60.1, 39.5, 44.4, 0, -6, -59, 14.7, 0, 0, 1.92, 1.09, -0.25, 1.04, 1.09, -1.63, 1.58, 0.97, -1.01, 0.54, 0, 0.84, 0, 1, 0 },
		{ 0.5, -84.6, -17.7, -17.4, -14.1, -21.8, 0, 56.9, 6.7, 12, 92.9, -55.5, 11.9, 19.6, 0, 8, -58.1, 38.5, 43.1, 0, -6, -56.9, 13.8, 0, 0, 1.85, 1.2, -0.31, 0.9, 1.2, -1.64, 1.47, 1.08, -1.05, 0.58, 0, 0.81, 0, 1, 0 },
		{ 0.6, -71, -18.1, -11.5, -12.9, -19.5, 0, 47.3, 8.5, 12, 82, -51.1, 12, 17.8, 0, 8, -54.3, 36.5, 40.8, 0, -6, -53.1, 12.3, 0, 0, 1.72, 1.4, -0.42, 0.63, 1.4, -1.65, 1.27, 1.28, -1.11, 0.66, 0, 0.75, 0, 1, 0 },
		{ 0.8, -33.4, -17.5, -1.2, -9.5, -11.7, 0, 36.9, 21.2, 12, 55.4, -38.6, 12, 12, 0, 8, -42.6, 30.6, 33.9, 0, -6, -41.2, 7.3, 0, 0, 1.39, 1.94, -0.79, -0.04, 1.94, -1.6, 0.73, 1.82, -1.3, 0.87, 0, 0.49, 0, 1, 0 },
		{ 0.9, -18.4, -13.6, 0.4, -7.8, -7.3, 0, 38.7, 26.6, 12.6, 47.2, -33.9, 12, 8.4, 0, 8, -35.4, 27, 29.6, 0, -6, -33.7, 4.1, 0, 0, 1.2, 2.21, -1.02, -0.36, 2.21, -1.53, 0.46, 2.09, -1.39, 0.95, 0, 0.31, 0, 1, 0 },
		{ 1, -9.9, -7.3, 0.3, -6.3, -3.5, 0, 41.4, 28.4, 15, 45.7, -30.8, 12, 4.5, 0, 8, -27.7, 23.2, 25.1, 0, -6, -25.6, 0.5, 0, 0, 1.02, 2.45, -1.23, -0.6, 2.45, -1.48, 0.22, 2.33, -1.47, 0.99, 0, 0.15, 0, 1, 0 },
		{ 1.1, -5.9, -1.8, 0.1, -6, -0.9, 0, 43.7, 28.2, 18.1, 47.3, -29, 12.8, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, 0.88, 2.61, -1.38, -0.76, 2.61, -1.44, 0.06, 2.49, -1.53, 1, 0, 0.04, 0, 1, 0 },
		{ 1.2, -5, 0.3, 0, -6, 0, 0, 44.2, 28, 20.7, 47, -28.4, 16, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, 0.82, 2.67, -1.43, -0.82, 2.67, -1.43, 0, 2.55, -1.55, 1, 0, 0, 0, 1, 0 },
		{ 2.3, -6.8, 0, 0, -6, 0, 0, 43, 28.2, 24.2, 43.1, -28.2, 24, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, 0.82, 2.65, -1.44, -0.82, 2.65, -1.44, 0, 2.53, -1.56, 1, 0, 0, 0, 1, 0 },
		{ 2.5, -12.8, 0, 0, -6, 0, 0, 51.6, 27.2, 12, 51.6, -27.2, 12, 3.5, 0, 8, -25.6, 22.2, 23.8, 0, -6, -23.3, -0.5, 0, 0, 0.82, 2.52, -1.52, -0.82, 2.52, -1.52, 0, 2.39, -1.64, 1, 0, 0, 0, 1, 0 },
		{ 3.1, -42.1, 0, 0, -9.8, 0, 0, 70.5, 24, 12, 70.5, -24, 12, 12.6, 0, 8, -43.7, 31.2, 34.5, 0, -6, -42.3, 7.8, 0, 0, 0.82, 1.89, -1.89, -0.82, 1.89, -1.89, 0, 1.77, -2.01, 1, 0, 0, 0, 1, 0 },
		{ 3.4, -45.4, 0, 0, -10.2, 0, 0, 73.4, 23.8, 12, 73.4, -23.8, 12, 13.4, 0, 8, -45.5, 32, 35.5, 0, -6, -44.1, 8.6, 0, 0, 0.82, 1.82, -1.93, -0.82, 1.82, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 3.9, -45.4, 0, 0, -10.2, 0, 0, 73.4, 23.8, 12, 73.4, -23.8, 12, 13.4, 0, 8, -45.5, 32, 35.5, 0, -6, -44.1, 8.6, 0, 0, 0.82, 1.82, -1.93, -0.82, 1.82, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 4, -40.7, 0, 0, -8.5, 0, 0, 75, 36.7, 12, 75, -36.7, 12, 9.9, 0, 8, -38.4, 28.5, 31.4, 0, -6, -36.8, 5.4, 0, 0, 0.45, 2.1, -1.93, -0.45, 2.1, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 4.1, -37.3, 0, 0, -7.7, 0, 0, 74.7, 36.7, 12, 74.7, -36.7, 12, 8.2, 0, 8, -34.9, 26.7, 29.3, 0, -6, -33.2, 3.9, 0, 0, 0.45, 2.23, -1.93, -0.45, 2.23, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 4.2, -36, 0, 0, -7.4, 0, 0, 74.6, 36.7, 12, 74.6, -36.7, 12, 7.4, 0, 8, -33.3, 26, 28.4, 0, -6, -31.5, 3.2, 0, 0, 0.45, 2.28, -1.93, -0.45, 2.28, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 4.3, -36.9, 0, 0, -7.6, 0, 0, 74.7, 36.7, 12, 74.7, -36.7, 12, 7.9, 0, 8, -34.4, 26.5, 29, 0, -6, -32.6, 3.6, 0, 0, 0.45, 2.25, -1.93, -0.45, 2.25, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 4.5, -44.4, 0, 0, -9.3, 0, 0, 75.7, 36.6, 12, 75.7, -36.6, 12, 11.6, 0, 8, -41.8, 30.2, 33.4, 0, -6, -40.3, 7, 0, 0, 0.45, 1.97, -1.93, -0.45, 1.97, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 4.7, -37.8, 0, 0, -7.8, 0, 0, 74.7, 36.7, 12, 74.7, -36.7, 12, 8.4, 0, 8, -35.5, 27, 29.7, 0, -6, -33.8, 4.1, 0, 0, 0.45, 2.21, -1.93, -0.45, 2.21, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 4.8, -36.1, 0, 0, -7.4, 0, 0, 74.6, 36.7, 12, 74.6, -36.7, 12, 7.4, 0, 8, -33.5, 26, 28.5, 0, -6, -31.7, 3.2, 0, 0, 0.45, 2.28, -1.93, -0.45, 2.28, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 4.9, -36.5, 0, 0, -7.5, 0, 0, 74.7, 36.7, 12, 74.7, -36.7, 12, 7.7, 0, 8, -34, 26.3, 28.8, 0, -6, -32.2, 3.4, 0, 0, 0.45, 2.26, -1.93, -0.45, 2.26, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 5.1, -43.4, 0, 0, -9.1, 0, 0, 75.5, 36.7, 12, 75.5, -36.7, 12, 11.2, 0, 8, -40.9, 29.7, 32.9, 0, -6, -39.4, 6.6, 0, 0, 0.45, 2.01, -1.93, -0.45, 2.01, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 5.2, -42.4, 0, 0, -8.9, 0, 0, 75.3, 36.7, 12, 75.3, -36.7, 12, 10.8, 0, 8, -40.1, 29.3, 32.4, 0, -6, -38.5, 6.2, 0, 0, 0.45, 2.04, -1.93, -0.45, 2.04, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 5.3, -38.4, 0, 0, -8, 0, 0, 74.8, 36.7, 12, 74.8, -36.7, 12, 8.8, 0, 8, -36.1, 27.3, 30, 0, -6, -34.5, 4.4, 0, 0, 0.45, 2.19, -1.93, -0.45, 2.19, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 5.4, -36.2, 0, 0, -7.4, 0, 0, 74.7, 36.7, 12, 74.7, -36.7, 12, 7.5, 0, 8, -33.7, 26.1, 28.6, 0, -6, -31.9, 3.3, 0, 0, 0.45, 2.27, -1.93, -0.45, 2.27, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 5.5, -36.2, 0, 0, -7.4, 0, 0, 74.6, 36.7, 12, 74.6, -36.7, 12, 7.5, 0, 8, -33.7, 26.1, 28.6, 0, -6, -31.9, 3.3, 0, 0, 0.45, 2.27, -1.93, -0.45, 2.27, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 5.6, -38.4, 0, 0, -8, 0, 0, 74.8, 36.7, 12, 74.8, -36.7, 12, 8.8, 0, 8, -36.1, 27.3, 30, 0, -6, -34.5, 4.4, 0, 0, 0.45, 2.19, -1.93, -0.45, 2.19, -1.93, 0, 1.7, -2.05, 1, 0, 0, 0, 1, 0 },
		{ 5.8, -45.2, -0.1, 0, -9.5, 0, 0, 75.8, 36.6, 12, 75.8, -36.6, 12, 12, 0, 8, -42.6, 30.6, 33.8, 0, -6, -41.1, 7.3, 0, 0, 0.45, 1.94, -1.93, -0.45, 1.94, -1.93, 0, 1.69, -2.06, 1, 0, 0, 0, 1, 0 },
		{ 5.9, -44.1, -0.7, 0, -9.4, -0.3, 0, 74.2, 36.8, 12, 74.6, -36.7, 12, 11.8, 0, 8, -42.1, 30.4, 33.6, 0, -6, -40.7, 7.1, 0, 0, 0.47, 1.96, -1.89, -0.43, 1.96, -1.91, 0, 1.6, -2.21, 1, 0, 0, 0, 1, 0 },
		{ 6.1, -38.4, -4, -0.2, -8.8, -1.7, 0, 66.7, 37.8, 12, 68.9, -37.4, 12, 10.7, 0, 8, -39.9, 29.2, 32.2, 0, -6, -38.4, 6.1, 0, 0, 0.56, 2.05, -1.72, -0.34, 2.05, -1.83, 0, 1.22, -2.79, 1, 0, 0, 0, 1, 0 },
		{ 6.3, -29.9, -10, -0.2, -8, -4, 0, 56.4, 39.9, 12, 61, -39, 12, 8.9, 0, 8, -36.4, 27.5, 30.2, 0, -6, -34.7, 4.5, 0, 0, 0.71, 2.18, -1.46, -0.19, 2.18, -1.7, 0, 0.83, -3.39, 1, 0, 0, 0, 1, 0 },
		{ 6.4, -25.5, -13.9, -0.1, -7.6, -5.4, 0, 51.4, 41, 12, 57, -40.1, 12, 8, 0, 8, -34.6, 26.6, 29.1, 0, -6, -32.8, 3.7, 0, 0, 0.8, 2.24, -1.3, -0.1, 2.24, -1.63, 0, 0.72, -3.57, 1, 0, 0, 0, 1, 0 },
		{ 6.5, -21.7, -18.4, 0, -7.3, -6.9, 0, 46.9, 41.9, 12, 53.6, -41.3, 12, 7.3, 0, 8, -33.2, 25.9, 28.3, 0, -6, -31.4, 3.1, 0, 0, 0.89, 2.29, -1.14, 0, 2.29, -1.56, 0.03, 0.67, -3.55, 1, 0, 0, 0, 1, 0 },
		{ 6.6, -19.5, -23.1, 0.3, -7.2, -8.6, 0, 42.7, 41.9, 13, 51.2, -42.4, 12, 6.9, 0, 8, -32.5, 25.6, 27.9, 0, -6, -30.7, 2.8, 0, 0, 1, 2.31, -0.99, 0.11, 2.31, -1.5, 0.31, 0.38, -3.1, 1, 0, 0, 0, 1, 0 },
		{ 6.7, -19.8, -27, 0.3, -7.3, -10.2, 0, 37.2, 40.5, 17.6, 50.4, -43.9, 12, 7.2, 0, 8, -32.9, 25.8, 28.1, 0, -6, -31.1, 3, 0, 0, 1.1, 2.29, -0.84, 0.22, 2.29, -1.45, 0.75, -0.08, -2.38, 1, 0, 0, 0, 1, 0 },
		{ 6.8, -24.1, -35.2, 0.7, -7.6, -11.9, 0, 22.6, 44.5, 28.9, 56.9, -34.5, 12, 8, 0, 8, -34.5, 26.5, 29.1, 0, -6, -32.8, 3.7, 0, 0, 1.15, 2.24, -0.48, 0.35, 2.24, -1.68, 1.21, -0.55, -1.63, 0.8, 0, 0.6, 0, 1, 0 },
		{ 6.9, -31.2, -37.7, -0.6, -8.2, -13.6, 0, 27.1, 41.9, 16.6, 61.8, -34.9, 12, 9.3, 0, 8, -37.1, 27.9, 30.6, 0, -6, -35.5, 4.9, 0, 0, 1.22, 2.15, -0.35, 0.49, 2.15, -1.71, 1.54, -0.88, -1.1, 0.58, 0, 0.81, 0, 1, 0 },
		{ 7, -41.2, -35.2, -4.1, -9, -15.3, 0, 30.2, 34.3, 12, 66.8, -39.8, 12, 11, 0, 8, -40.5, 29.5, 32.6, 0, -6, -39, 6.4, 0, 0, 1.34, 2.02, -0.29, 0.6, 2.02, -1.68, 1.6, -0.93, -1, 0.53, 0, 0.85, 0, 1, 0 },
		{ 7.1, -51.9, -31.3, -8.2, -9.9, -16.9, 0, 33.1, 26, 12, 72.2, -44.7, 12, 12.8, 0, 8, -44.2, 31.4, 34.8, 0, -6, -42.8, 8, 0, 0, 1.46, 1.87, -0.26, 0.69, 1.87, -1.65, 1.6, -0.77, -1, 0.53, 0, 0.85, 0, 1, 0 },
		{ 7.2, -62.1, -27.5, -11.9, -10.9, -18.4, 0, 37.8, 19, 12, 77.9, -48.7, 11.9, 14.7, 0, 8, -48, 33.3, 37, 0, -6, -46.7, 9.6, 0, 0, 1.57, 1.71, -0.25, 0.78, 1.71, -1.64, 1.6, -0.48, -1, 0.53, 0, 0.85, 0, 1, 0 },
		{ 7.5, -84.6, -19.7, -19.2, -13.8, -21.8, 0, 55.5, 8.6, 12, 93.3, -55.7, 11.9, 19.1, 0, 8, -57, 37.9, 42.5, 0, -6, -55.9, 13.4, 0, 0, 1.83, 1.26, -0.24, 0.98, 1.26, -1.63, 1.6, 0.61, -1, 0.53, 0, 0.85, 0, 1, 0 },
		{ 7.6, -89, -18.3, -20.6, -14.4, -22.6, 0, 60.3, 7.4, 12, 96.9, -56.9, 11.9, 20, 0, 8, -58.9, 38.9, 43.6, 0, -6, -57.7, 14.2, 0, 0, 1.89, 1.16, -0.24, 1.03, 1.16, -1.63, 1.6, 0.86, -1, 0.53, 0, 0.85, 0, 1, 0 },
		{ 7.7, -91.7, -17.4, -21.5, -14.8, -23, 0, 63.4, 6.9, 12, 99.3, -57.6, 11.9, 20.6, 0, 8, -60, 39.5, 44.3, 0, -6, -58.9, 14.6, 0, 0, 1.92, 1.09, -0.24, 1.05, 1.09, -1.63, 1.6, 0.95, -1, 0.53, 0, 0.85, 0, 1, 0 },
		{ 7.8, -92.6, -17.1, -21.9, -14.9, -23.2, 0, 64.5, 6.7, 12, 100.1, -57.9, 11.9, 20.7, 0, 8, -60.4, 39.7, 44.5, 0, -6, -59.3, 14.8, 0, 0, 1.93, 1.07, -0.24, 1.06, 1.07, -1.63, 1.6, 0.95, -1, 0.53, 0, 0.85, 0, 1, 0 },
	} },
	coal = { every = 2.9, tools = { "coal_rake" }, keys = {
		{ 0, -7.9, -17.6, 2.6, -10, 8, 0, 40.7, 95, 49.7, 37.1, -45.9, 11.9, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.23, 3.24, -0.63, -0.32, 2.43, -1.44, -0.31, 2.5, -1.37, -0.99, 0, 0.11, 0.08, 0.7, 0.7 },
		{ 0.4, -3.8, -16.5, 2.5, -10.5, 8, 0, 39.9, 94.8, 54, 35.1, -49.7, 11.9, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.22, 3.34, -0.57, -0.31, 2.5, -1.36, -0.31, 2.57, -1.29, -0.99, 0, 0.11, 0.08, 0.73, 0.68 },
		{ 1.3, 10.6, -2.9, 1.5, -13.4, 8, 0, 46.2, 86.4, 66.2, 37.4, -64.4, 12, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.23, 3.84, -0.42, -0.3, 2.86, -1.02, -0.29, 2.94, -0.96, -0.99, 0, 0.11, 0.06, 0.86, 0.52 },
		{ 1.7, 11.9, 1.5, 1.4, -14, 8, 0, 48, 83.8, 68.9, 39.9, -66.2, 12, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.24, 3.94, -0.42, -0.3, 2.93, -0.96, -0.29, 3.02, -0.92, -0.99, 0, 0.11, 0.05, 0.88, 0.47 },
		{ 2, 16.7, 4.3, 1.4, -13.5, 8, 0, 46.6, 84.2, 76.8, 38.6, -67.6, 20, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.21, 4.04, -0.25, -0.28, 3.08, -0.88, -0.28, 3.17, -0.82, -0.99, 0, 0.11, 0.06, 0.83, 0.55 },
		{ 2.2, 18.2, 1.3, 0.8, -12.6, 8, 0, 42.7, 87.4, 76.1, 40.3, -66.7, 12, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.2, 3.93, -0.17, -0.28, 3.04, -0.9, -0.27, 3.12, -0.83, -0.99, 0, 0.11, 0.07, 0.77, 0.63 },
		{ 2.4, 14.4, -6.4, 0.2, -11.6, 8, 0, 39.4, 92.4, 69.5, 35.6, -63.3, 12, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.19, 3.72, -0.21, -0.28, 2.9, -1.01, -0.28, 2.97, -0.94, -0.99, 0, 0.11, 0.08, 0.72, 0.69 },
		{ 2.8, -4.3, -16.4, 2.1, -10.1, 8, 0, 38.7, 95.7, 54, 36, -48.8, 11.9, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.22, 3.3, -0.55, -0.31, 2.51, -1.38, -0.3, 2.58, -1.31, -0.99, 0, 0.11, 0.08, 0.69, 0.72 },
		{ 2.9, -7.9, -17.5, 2.7, -10, 8, 0, 40.6, 95, 49.9, 37.2, -45.9, 11.9, 3.1, 0, 8, -33.6, 30.5, 32.6, 0, -6, -33.6, 1, 0, 0, -0.23, 3.24, -0.63, -0.32, 2.43, -1.44, -0.31, 2.5, -1.37, -0.99, 0, 0.11, 0.08, 0.7, 0.7 },
	} },
	bees = { every = 13, tools = { "smoke_pot" }, keys = {
		{ 0, -17.8, 4.4, -0.3, -8, -6, 0, 60.2, 27.9, 12, 66, -28, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.55, 2.55, -1.72, -0.75, 2.72, -1.72, 0.55, 2.55, -1.72, 1, 0, 0, 0, 1, 0 },
		{ 1.8, -15.4, 0.9, -0.4, -8, 1.6, 0, 61.4, 19.4, 12, 63.6, -24.9, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.87, 2.65, -1.72, -0.75, 2.72, -1.72, 0.87, 2.65, -1.72, 1, 0, 0, 0, 1, 0.09 },
		{ 3.4, -16.8, 2.9, -0.9, -8, 4, 0, 59.2, 14.2, 12, 64.8, -26.4, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.97, 2.54, -1.72, -0.75, 2.72, -1.72, 0.97, 2.54, -1.72, 1, 0, 0, 0, 1, -0.01 },
		{ 5, -18.2, 4.9, -1, -8, 0.6, 0, 57.5, 17.7, 12, 66.1, -28, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.83, 2.45, -1.72, -0.75, 2.72, -1.72, 0.83, 2.45, -1.72, 1, 0, 0, 0, 1, -0.09 },
		{ 7.7, -17.6, 4.2, 0.2, -7.9, -10.9, 0.3, 62.7, 35.2, 12, 66.1, -28.1, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.34, 2.63, -1.7, -0.75, 2.72, -1.72, 0.34, 2.63, -1.7, 1, 0, 0, 0, 1, 0.08 },
		{ 7.9, -15.1, 0.6, 0.1, -7.6, -7.9, 1.9, 56.7, 35.5, 12, 63.5, -24.9, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.47, 2.58, -1.56, -0.75, 2.72, -1.72, 0.47, 2.58, -1.56, 1, 0, 0, 0, 1, 0.09 },
		{ 8.3, -10.6, -5.6, 0.8, -6.4, 3.3, 7.1, 29.9, 27.5, 28.9, 59.2, -19.5, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.95, 2.41, -1.16, -0.75, 2.72, -1.72, 0.95, 2.41, -1.16, 1, 0, 0, 0, 1, 0.09 },
		{ 8.5, -10.6, -5.5, 0.8, -6.1, 7.4, 8.7, 21.6, 20.8, 34.5, 59.2, -19.5, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 1.12, 2.36, -1.02, -0.75, 2.72, -1.72, 1.12, 2.36, -1.02, 1, 0, 0, 0, 1, 0.08 },
		{ 10.7, -10.8, -5.3, 0.7, -6.1, 7.4, 8.7, 21.1, 20.6, 35.1, 59.4, -19.8, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 1.12, 2.35, -1.02, -0.75, 2.72, -1.72, 1.12, 2.35, -1.02, 1, 0, 0, 0, 1, -0.07 },
		{ 11, -12.2, -3.4, 0.4, -6.7, 0.2, 5.8, 36.9, 30.4, 20.8, 60.7, -21.4, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.82, 2.39, -1.25, -0.75, 2.72, -1.72, 0.82, 2.39, -1.25, 1, 0, 0, 0, 1, -0.08 },
		{ 11.3, -17.8, 4.5, -0.3, -7.6, -8.7, 1.9, 53.7, 34, 12, 66.1, -28.1, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.44, 2.43, -1.56, -0.75, 2.72, -1.72, 0.44, 2.43, -1.56, 1, 0, 0, 0, 1, -0.09 },
		{ 11.5, -20.7, 8.7, -0.3, -7.9, -12.1, 0.3, 59.3, 33.4, 12, 68.9, -31.7, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.3, 2.45, -1.7, -0.75, 2.72, -1.72, 0.3, 2.45, -1.7, 1, 0, 0, 0, 1, -0.09 },
		{ 13, -17.8, 4.4, -0.3, -8, -6, 0, 60.2, 27.9, 12, 66, -28, 12, 5.4, 0, 6, -25.5, 20.1, 21.6, 0, -5, -25.5, 3.9, 0, 0, 0.55, 2.55, -1.72, -0.75, 2.72, -1.72, 0.55, 2.55, -1.72, 1, 0, 0, 0, 1, 0 },
	} },
	flower = { every = 9, tools = { "flower_basket", "posy" }, keys = {
		{ 0, -62.1, 65.9, 3.6, -16.1, 16, 0, 62.8, 42.7, 11.9, 76.6, -48.6, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -1.2, 1, -1.08, -1.35, 1.52, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.88, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 0.4, -61.7, 65.6, 3.6, -15.7, 15.2, 0, 62.8, 43.2, 11.9, 76.5, -48.5, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -1.2, 1.01, -1.08, -1.35, 1.52, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.89, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 0.5, -60.1, 62.4, 5.7, -15.6, 14.8, 0, 63.4, 46.4, 11.9, 76.3, -48.2, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -1.17, 1.1, -1.08, -1.35, 1.52, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.27, 0.98, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 0.7, -47.9, 46.3, 12.6, -15.2, 14, 0, 66.9, 57.9, 11.9, 73.9, -44.6, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -1.07, 1.43, -1.06, -1.35, 1.52, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.17, 1.31, -1.18, 1, 0, 0, 0, 1, 0 },
		{ 1, -25.1, 26.6, 9.1, -14.8, 13, 0, 74.8, 69.7, 12, 62.4, -30.1, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -0.9, 2.01, -1.04, -1.35, 1.52, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1, 1.89, -1.16, 1, 0, 0, 0, 1, 0 },
		{ 1.1, -21.9, 23.5, 7.7, -14.7, 12.9, 0, 77.1, 71.3, 12, 59.9, -27.1, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -0.86, 2.12, -1.03, -1.35, 1.52, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -0.96, 2.01, -1.15, 1, 0, 0, 0, 1, 0 },
		{ 1.3, -20.2, 21.9, 6.7, -14.7, 12.5, 0, 77.3, 71.6, 12, 58.2, -26.3, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -0.83, 2.16, -1.04, -1.33, 1.52, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -0.93, 2.04, -1.16, 1, 0, 0, 0, 1, 0 },
		{ 1.6, -13.9, 14.1, 2.4, -14.6, 9, 0, 69.5, 67.6, 12, 50.4, -30.3, 13.1, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -0.55, 2.05, -1.12, -1.04, 1.52, -1.25, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -0.65, 1.93, -1.24, 1, 0, 0, 0, 1, 0 },
		{ 2, -12.1, 2.2, 0.5, -14.4, 2.3, 0, 49.7, 58.4, 31.9, 44, -41.8, 20.9, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -0.03, 1.84, -1.27, -0.52, 1.53, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -0.13, 1.72, -1.4, 1, 0, 0, 0, 1, 0 },
		{ 2.2, -13, -0.9, 0.1, -14.3, 0.3, 0, 48.2, 54.6, 32, 48.4, -45, 15.2, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.13, 1.78, -1.32, -0.35, 1.53, -1.35, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.03, 1.66, -1.44, 1, 0, 0, 0, 1, 0 },
		{ 2.7, -12.4, -2.1, 0.1, -14.1, 0, 0, 51.6, 54, 25.2, 49.8, -44.9, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.15, 1.77, -1.33, -0.33, 1.53, -1.35, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.05, 1.65, -1.45, 1, 0, 0, 0, 1, -0.01 },
		{ 3, -12.2, -2.4, 0.1, -14, 0, 0, 53.1, 54, 22.4, 49.6, -44.7, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.15, 1.77, -1.33, -0.33, 1.53, -1.35, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.05, 1.65, -1.45, 1, 0, 0, 0, 0.98, -0.18 },
		{ 3.2, -15.8, -2.3, 0.1, -14.4, 0, 0, 56.3, 53.1, 17.9, 51.2, -44.4, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.15, 1.69, -1.38, -0.32, 1.48, -1.39, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.05, 1.57, -1.5, 1, 0, 0, 0, 0.94, -0.35 },
		{ 3.5, -31.6, -0.6, 0.2, -16, 0, 0, 65.2, 48.3, 12, 60.4, -44.3, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.17, 1.36, -1.59, -0.28, 1.24, -1.55, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.07, 1.24, -1.71, 1, 0, 0, 0, 0.78, -0.63 },
		{ 3.9, -56.6, 3.1, 0.1, -18.6, 0, 0, 83.3, 41, 12, 80, -47.2, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 0.82, -1.95, -0.21, 0.86, -1.81, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.1, 0.7, -2.07, 1, 0, 0, 0, 0.47, -0.88 },
		{ 4.2, -68.1, 5.1, 0.1, -19.9, 0, 0, 95.6, 39.3, 12, 91.1, -50.6, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.22, 0.56, -2.12, -0.18, 0.68, -1.94, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.44, -2.24, 1, 0, 0, 0, 0.32, -0.95 },
		{ 4.3, -62.6, -3.5, -0.4, -20, 0, 0, 87.3, 43, 12, 86.1, -41.4, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.34, 0.72, -1.95, -0.18, 0.66, -1.95, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.42, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 4.8, -62, -4.2, -0.3, -19.8, 0, 0, 87.2, 43.6, 12, 85.6, -40.6, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.34, 0.75, -1.95, -0.18, 0.66, -1.95, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.42, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 5, -60.7, -6, -0.3, -19.7, 0, 0, 87.2, 45.3, 12, 84.3, -38.7, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.34, 0.82, -1.95, -0.18, 0.66, -1.95, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.42, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 5.3, -62, -4.2, -0.3, -19.5, 0, 0, 87.2, 43.6, 12, 85.6, -40.6, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.34, 0.75, -1.95, -0.18, 0.66, -1.95, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.42, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 5.6, -60.8, -5.8, -0.3, -19.4, 0, 0, 87.2, 45.1, 12, 84.5, -38.9, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.34, 0.81, -1.95, -0.18, 0.66, -1.95, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.42, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 5.7, -62.5, -3.5, -0.3, -19.3, 0, 0, 87.2, 42.9, 12, 86.1, -41.4, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.34, 0.72, -1.95, -0.18, 0.66, -1.95, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.42, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 5.9, -58.4, -3.3, -0.3, -18.6, 0, 0, 83, 43, 12, 81.8, -41.6, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.33, 0.8, -1.89, -0.18, 0.74, -1.89, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.42, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 6.2, -41.9, -2.5, -0.1, -16.7, 0, 0, 68.7, 45.2, 12, 67.3, -44.5, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.28, 1.11, -1.67, -0.18, 1.07, -1.66, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.42, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 6.3, -35, -2, -0.1, -16, 0, 0, 64, 46.6, 12, 62.6, -46.2, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.26, 1.24, -1.58, -0.18, 1.2, -1.57, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.38, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 6.5, -21.7, -1.2, 0, -14.8, 0, 0, 56.9, 49.6, 12, 55.7, -49.8, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.23, 1.47, -1.42, -0.18, 1.44, -1.4, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, 0.12, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 6.7, -12.8, -0.5, 0, -14.1, 0, 0, 53.5, 51.5, 12, 52.5, -52.1, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.62, -1.31, -0.18, 1.6, -1.3, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, -0.18, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 6.8, -11.5, -0.4, 0, -14, 0, 0, 53.1, 51.7, 12, 52.1, -52.4, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.64, -1.3, -0.18, 1.62, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, -0.29, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 6.9, -11.6, -0.4, 0, -14, 0, 0, 53.1, 51.7, 12, 52.1, -52.4, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.64, -1.3, -0.18, 1.62, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.12, -0.33, -2.25, 1, 0, 0, 0, 0.31, -0.95 },
		{ 7, -11.6, -0.4, 0, -14, 0, 0, 53.1, 51.7, 12, 52.1, -52.4, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.64, -1.3, -0.18, 1.62, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.01, -0.31, -2.17, 1, 0, 0, 0, 0.43, -0.9 },
		{ 7.1, -11.7, -0.4, 0, -14, 0, 0, 53, 51.7, 12, 52, -52.5, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.64, -1.3, -0.18, 1.61, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -0.25, -0.25, -1.98, 1, 0, 0, 0, 0.69, -0.73 },
		{ 7.2, -11.8, -0.4, 0, -14, 0, 0, 53, 51.8, 12, 52, -52.5, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.63, -1.3, -0.18, 1.61, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -0.59, -0.17, -1.73, 1, 0, 0, 0, 0.9, -0.43 },
		{ 7.3, -11.9, -0.4, 0, -14, 0, 0, 53, 51.8, 12, 52, -52.5, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.63, -1.3, -0.18, 1.61, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -0.93, -0.1, -1.47, 1, 0, 0, 0, 0.99, -0.13 },
		{ 7.4, -12.1, -0.4, 0, -14, 0, 0, 53, 51.8, 12, 51.9, -52.5, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.62, -1.3, -0.18, 1.6, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.19, -0.04, -1.28, 1, 0, 0, 0, 1, 0 },
		{ 7.5, -12.2, -0.4, 0, -14, 0, 0, 52.9, 51.8, 12, 51.9, -52.5, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.2, 1.62, -1.3, -0.18, 1.6, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, -0.02, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 7.8, -12.2, 0.3, 0, -14, 0, 0, 52.9, 52.3, 12, 51.8, -52.3, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.18, 1.62, -1.3, -0.2, 1.6, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.07, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 8, -10.4, 4.4, 0.2, -14, 0, 0, 54.6, 55.2, 12, 47, -50.4, 21.3, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, 0.01, 1.71, -1.27, -0.34, 1.66, -1.27, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.21, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 8.2, -13.5, 8.9, 1.2, -14.2, 1.7, 0, 60.1, 61.2, 12, 32.9, -47.1, 52.7, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -0.26, 1.79, -1.23, -0.57, 1.73, -1.25, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.39, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 8.4, -22.8, 20.7, 4, -14.7, 5.6, 0, 63.5, 63.6, 12, 34.7, -46.6, 63.2, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -0.58, 1.71, -1.18, -0.83, 1.74, -1.24, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.56, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 8.7, -45.4, 53.3, 6, -15.6, 12.5, 0, 60.6, 50.1, 11.9, 72.5, -50.7, 13.3, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -1.01, 1.27, -1.11, -1.19, 1.61, -1.21, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.79, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 8.9, -60, 64.4, 4, -16, 15.6, 0, 62.4, 43.7, 11.9, 76.3, -49, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -1.18, 1.03, -1.08, -1.33, 1.53, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.87, -1.2, 1, 0, 0, 0, 1, 0 },
		{ 9, -62.1, 65.9, 3.6, -16.1, 16, 0, 62.8, 42.7, 11.9, 76.6, -48.6, 12, 46, 0, 2, -136, -30, 46, 0, -2, -136, -30, 0, 0, -1.2, 1, -1.08, -1.35, 1.52, -1.2, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, -1.3, 0.88, -1.2, 1, 0, 0, 0, 1, 0 },
	} },
	mourn = { every = 12, tools = { "empty_basket" }, keys = {
		{ 0, -13.3, -0.3, 0.3, -20, 2.9, 0, 44.9, 58.2, 11.9, 41.9, -58.1, 11.9, 7, 0, 5, -17.1, 10.1, 11.1, 0, -4, -17.1, 6, 0, 0, 0.16, 2.42, -1.12, -0.2, 2.36, -1.08, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0 },
		{ 6.6, -12.8, -0.3, -0.1, -19.3, -3, 0, 45.1, 58.3, 11.9, 41.9, -58.1, 11.9, 7, 0, 5, -17.1, 10.1, 11.1, 0, -4, -17.1, 6, 0, 0, 0.16, 2.43, -1.12, -0.2, 2.37, -1.08, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0 },
		{ 7.1, -12.6, -0.3, -0.4, -3, -2.9, 0, 45.2, 58.3, 11.9, 41.9, -58, 11.9, 7, 0, 5, -17.1, 10.1, 11.1, 0, -4, -17.1, 6, 0, 0, 0.16, 2.44, -1.12, -0.2, 2.38, -1.08, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0 },
		{ 7.6, -12.5, -0.3, -0.6, 13.3, -2.6, 0, 45.2, 58.3, 11.9, 41.8, -58, 11.9, 7, 0, 5, -17.1, 10.1, 11.1, 0, -4, -17.1, 6, 0, 0, 0.16, 2.44, -1.12, -0.2, 2.38, -1.08, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0 },
		{ 8.7, -13.1, -0.4, -0.9, 13.3, -1.4, 0, 45.2, 58.4, 11.9, 41.7, -57.9, 11.9, 7, 0, 5, -17.1, 10.1, 11.1, 0, -4, -17.1, 6, 0, 0, 0.16, 2.43, -1.12, -0.2, 2.37, -1.08, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0 },
		{ 9.2, -13.5, -0.4, -0.8, -3, -0.6, 0, 45.1, 58.5, 11.9, 41.6, -57.9, 11.9, 7, 0, 5, -17.1, 10.1, 11.1, 0, -4, -17.1, 6, 0, 0, 0.16, 2.42, -1.12, -0.2, 2.36, -1.08, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0 },
		{ 9.7, -13.8, -0.4, -0.8, -19.3, 0.2, 0, 45, 58.5, 11.9, 41.6, -57.9, 11.9, 7, 0, 5, -17.1, 10.1, 11.1, 0, -4, -17.1, 6, 0, 0, 0.16, 2.41, -1.12, -0.2, 2.35, -1.08, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0 },
		{ 12, -13.3, -0.3, 0.3, -20, 2.9, 0, 44.9, 58.2, 11.9, 41.9, -58.1, 11.9, 7, 0, 5, -17.1, 10.1, 11.1, 0, -4, -17.1, 6, 0, 0, 0.16, 2.42, -1.12, -0.2, 2.36, -1.08, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0 },
	} },
	ribbon = { every = 8, tools = { "flower_basket", "spear_ribbon" }, keys = {
		{ 0, -5, 0, 0, -2, 0, 0, 5.4, 29.9, 60, 17.8, -42.2, 60.2, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.95, 2.5, -1, -0.6, 2.7, -1.15, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.9, 2.6, -1.1, 1, 0, 0, 0, 1, 0 },
		{ 0.3, -4.9, 0.3, 0, -2, 0.5, 0, 4.3, 32.8, 69.4, 19.1, -43, 64.6, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.88, 2.62, -1.04, -0.57, 2.79, -1.17, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.79, 2.7, -1.16, 1, 0, 0, 0, 1, 0 },
		{ 1.1, -5, 1.2, 0, -2, 1.5, 0, 35.9, 45.8, 80.3, 42.2, -47.6, 72.3, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.41, 3.35, -1.28, -0.37, 3.38, -1.3, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.11, 3.35, -1.56, 1, 0, 0, 0, 1, 0 },
		{ 1.4, -5, 1.3, 0, -2, 1.8, 0, 44.7, 47, 75, 47.9, -48.2, 69.7, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.34, 3.47, -1.32, -0.34, 3.47, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 1.8, -5, 1.4, 0, -2, 2, 0, 43, 48.8, 77.6, 51.3, -47.8, 64.1, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.32, 3.47, -1.29, -0.32, 3.47, -1.35, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 2, -5.1, 1.3, 0, -2, 2, 0, 44.3, 53.6, 75.4, 59.6, -49.5, 50.2, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.21, 3.47, -1.24, -0.21, 3.47, -1.4, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 2.3, -7.4, -0.9, -0.9, -2, 1.9, 0, 67.6, 64.9, 37.8, 82.9, -57.6, 12, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, -0.15, 3.47, -1.23, 0.15, 3.47, -1.41, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 2.5, -12.8, 0.1, -0.7, -2, 1.8, 0, 85.9, 69.2, 12, 86.5, -67.4, 12, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, -0.33, 3.47, -1.3, 0.33, 3.47, -1.34, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 2.6, -12.8, 1.6, -0.2, -2, 1.8, 0, 86.3, 66.9, 12, 86, -69.7, 12, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, -0.33, 3.47, -1.34, 0.33, 3.47, -1.3, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 2.8, -5.9, 3.3, 0.8, -2, 1.6, 0, 81.7, 55.3, 12, 75.2, -64.7, 22.1, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, -0.15, 3.47, -1.41, 0.15, 3.47, -1.23, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 3.1, -4.7, 0.8, 0, -2, 1.3, 0, 57.2, 48.3, 53.7, 46.8, -54, 70.5, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.21, 3.47, -1.4, -0.21, 3.47, -1.24, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 3.4, -5, 0.6, 0, -2, 0.9, 0, 47, 46.9, 71.3, 46, -48.5, 72.7, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.34, 3.47, -1.34, -0.34, 3.47, -1.3, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 3.8, -5, 0.2, 0, -2, 0.3, 0, 46, 47.5, 72.8, 46.6, -47.7, 71.8, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.34, 3.47, -1.32, -0.34, 3.47, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 4.1, -4.9, -0.1, 0, -2, -0.2, 0, 37.3, 38.6, 83, 37, -38.5, 83.4, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.6, 3.42, -1.32, -0.6, 3.42, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 4.3, -5, -0.3, 0, -2, -0.5, 0, 36.6, 37.4, 83.7, 35.7, -37.1, 85, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.64, 3.41, -1.32, -0.64, 3.41, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 4.6, -5, -0.7, 0, -2, -0.9, 0, 43, 44.7, 76.4, 41.4, -44.1, 79, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.44, 3.45, -1.32, -0.44, 3.45, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 4.7, -5.1, -0.8, 0, -2, -1, 0, 47.1, 48, 71.1, 45.3, -47.4, 74.1, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.34, 3.47, -1.32, -0.34, 3.47, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 5, -4.9, -1.1, 0, -2, -1.4, 0, 38.4, 39.1, 81.2, 35.9, -38.1, 85.2, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.6, 3.42, -1.32, -0.6, 3.42, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 5.2, -5, -1.2, 0, -2, -1.6, 0, 37.6, 37.8, 82, 34.7, -36.6, 86.6, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.64, 3.41, -1.32, -0.64, 3.41, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 5.5, -5, -1.4, 0, -2, -1.8, 0, 43.8, 45, 75, 40.6, -43.7, 80.3, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.44, 3.45, -1.32, -0.44, 3.45, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 5.6, -5, -1.5, 0, -2, -1.9, 0, 46.5, 49, 72, 44.5, -47, 75.4, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.34, 3.47, -1.3, -0.34, 3.47, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 5.9, -5, -1.5, 0, -7.2, -2, 0, 44.6, 49.3, 68.5, 44.2, -46.9, 75.4, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.32, 3.38, -1.3, -0.34, 3.46, -1.32, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 6.4, -5.1, -1.2, 0, -10, -1.9, 0, 44.6, 50.7, 43.9, 33.3, -46, 78.2, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.23, 3.02, -1.3, -0.41, 3.27, -1.28, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 6.8, -6.3, 0.7, 0.2, -10, -1.6, 0, 54.7, 51.1, 12, 23.9, -45.7, 75.9, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.17, 2.76, -1.3, -0.49, 3.02, -1.22, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 7.1, -6.6, 1.3, 0.2, -7.2, -1.3, 0, 53, 50.7, 12, 19.8, -44.6, 69.8, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.18, 2.71, -1.29, -0.55, 2.85, -1.18, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 7.4, -4.7, -1.2, 0, -2, -0.9, 0, 34.2, 46.7, 33.4, 16.4, -41.8, 63.4, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.44, 2.64, -1.19, -0.59, 2.73, -1.16, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 3.45, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 7.5, -4.8, -0.9, 0, -2, -0.8, 0, 24.5, 43.9, 45, 16.6, -41.8, 62, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.56, 2.61, -1.15, -0.6, 2.71, -1.15, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 2.88, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 7.6, -4.9, -0.7, 0, -2, -0.6, 0, 17.1, 40.6, 52.2, 16.9, -41.9, 61.3, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.67, 2.58, -1.11, -0.6, 2.7, -1.15, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 1.82, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 7.7, -4.9, -0.5, 0, -2, -0.5, 0, 11.8, 37, 56.4, 17.1, -41.9, 61, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.78, 2.55, -1.06, -0.6, 2.7, -1.15, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0, 1.25, -1.62, 1, 0, 0, 0, 1, 0 },
		{ 7.8, -4.9, -0.3, 0, -2, -0.3, 0, 8.2, 33.6, 58.6, 17.3, -42, 60.8, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.87, 2.52, -1.03, -0.6, 2.7, -1.15, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.23, 1.6, -1.49, 1, 0, 0, 0, 1, 0 },
		{ 7.9, -5, -0.2, 0, -2, -0.2, 0, 6.2, 31, 59.5, 17.6, -42.1, 60.5, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.93, 2.51, -1.01, -0.6, 2.7, -1.15, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.67, 2.25, -1.23, 1, 0, 0, 0, 1, 0 },
		{ 8, -5, 0, 0, -2, 0, 0, 5.4, 29.9, 59.9, 17.8, -42.1, 60.3, -0.6, 0, 6, -14.1, 14.8, 15.6, 0, -5, -14.1, -1.5, 0, 0, 0.95, 2.5, -1, -0.6, 2.7, -1.15, -1.4, 1.5, -1.2, 0.94, 0, -0.34, 0, 1, 0, 0.9, 2.6, -1.1, 1, 0, 0, 0, 1, 0 },
	} },
}
]=] },
	{ where = "shared", name = "LifeCraft", known = { 286308850, 1102089949, 2041667180 }, fresh = true, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: work with tools as it was solved (the timber river; Astorre's square comes from LifeCraftTwo, everyday tools from LifeCraftThree, woods and fields from LifeCraftFour): where the body, the hands and the tool are at every moment. Made by
--   tools/build_life_craft.py: never edit by hand. In four modules, because Roblox refuses a script of 200,000 characters or more.
-- Dependencies: LifeCraftTwo, LifeCraftThree, LifeCraftFour (pure data, as this is). LifeActs unfolds it into keys. Studs and degrees, x right, y up from the ground, z back, from the spot they stand on.
-- Public API: LifeCraft[act] = { every, tools, free = hands that hold nothing (R, L)?, keys = { { at, W 3, N 3, RS 2, RE, LS 2, LE, RH 3, RK, RA, LH 3, LK, LA,
--   go x z, right hand 3, left hand 3, per tool: middle 3, its x 3, its y 3, trunk turned? } } }.
local craft: { [string]: any } = {
	saw_a = { every = 11.6, tools = { "cross_saw" }, keys = {
		{ 0, -12.9, 0.1, 0, -2, 0, 0, 48.3, 60.8, 84.1, 41, -54.1, 40.9, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 0.1, -14.3, -0.1, 0, -1.5, 0, 0, 50.4, 60.6, 83, 43.1, -53.1, 40, -1.8, 0, 6, -41.9, 43.7, 46.2, 0, -3, -51.4, 5.2, 0, -0.04, 0.2, 3.82, -1.59, -0.2, 2.9, -1.59, 0, 3, -4.34, 0, 0, -1, 0, 1, 0 },
		{ 0.2, -18.1, -0.2, 0, -0.1, 0, 0, 56.2, 59.9, 79.6, 49.4, -50.8, 36.5, -10.8, 0, 6, -30, 40.8, 43.6, 0, -3, -53, 9.4, 0, -0.15, 0.2, 3.82, -1.83, -0.2, 2.9, -1.83, 0, 3, -4.58, 0, 0, -1, 0, 1, 0 },
		{ 0.3, -21.4, -0.3, 0, 1.2, 0, 0, 61.8, 59.4, 76, 55.7, -49, 32.4, -23.9, 0, 6, -9.5, 33.4, 40.9, 0, -3, -53.8, 12.9, 0, -0.24, 0.2, 3.82, -2.06, -0.2, 2.9, -2.06, 0, 3, -4.8, 0, 0, -1, 0, 1, 0 },
		{ 0.4, -22.2, -0.2, 0, 1.6, 0, 0, 63.4, 59, 74.7, 58.2, -48.5, 29.8, -29, 0, 6, -1.2, 30.1, 40, 0, -3, -53.8, 13.8, 0, -0.27, 0.2, 3.82, -2.12, -0.2, 2.9, -2.12, 0, 3, -4.87, 0, 0, -1, 0, 1, 0 },
		{ 0.5, -21.7, -0.1, 0, 1.5, 0, 0, 62.8, 58.8, 74.8, 58.3, -48.6, 28.8, -28.8, 0, 6, -1.2, 29.9, 40.3, 0, -3, -53.8, 13.5, 0, -0.26, 0.2, 3.82, -2.1, -0.2, 2.9, -2.1, 0, 3, -4.85, 0, 0, -1, 0, 1, 0 },
		{ 0.6, -20, 0, 0, 0.9, 0, 0, 60.1, 58.8, 76.3, 55.8, -49.4, 29.6, -19, 0, 6, -17.7, 36.7, 41.7, 0, -3, -53.6, 12, 0, -0.21, 0.2, 3.82, -2, -0.2, 2.9, -2, 0, 3, -4.75, 0, 0, -1, 0, 1, 0 },
		{ 0.8, -14.3, 0.2, 0, -1.3, 0, 0, 50.9, 60, 82.1, 45, -52.8, 36.9, -2.6, 0, 6, -40.9, 43.5, 46, 0, -3, -51.6, 5.6, 0, -0.05, 0.2, 3.82, -1.61, -0.2, 2.9, -1.61, 0, 3, -4.36, 0, 0, -1, 0, 1, 0 },
		{ 1, -8, 0, 0, -3.9, 0, 0, 39.7, 62.4, 87.7, 33.9, -57.8, 41.9, 7.5, 0, 6, -49.1, 41.6, 44.5, 0, -3, -38.7, -5.7, 0, 0.14, 0.2, 3.82, -1.17, -0.2, 2.9, -1.17, 0, 3, -3.92, 0, 0, -1, 0, 1, 0 },
		{ 1.1, -5.6, 0, 0, -4.9, 0, 0, 35.4, 63.6, 89.7, 30.1, -60.2, 42.9, 10.5, 0, 6, -50.3, 39.8, 41.8, 0, -3, -30.3, -11.5, 0, 0.21, 0.2, 3.82, -1, -0.2, 2.9, -1, 0, 3, -3.75, 0, 0, -1, 0, 1, 0 },
		{ 1.2, -4.2, 0, 0, -5.5, 0, 0, 32.9, 64.4, 90.9, 27.9, -61.8, 43.6, 12.2, 0, 6, -50.8, 38.6, 39.4, 0, -3, -23.7, -15.7, 0, 0.26, 0.2, 3.82, -0.9, -0.2, 2.9, -0.9, 0, 3, -3.65, 0, 0, -1, 0, 1, 0 },
		{ 1.3, -4, 0, 0, -5.6, 0, 0, 32.4, 64.6, 91.2, 27.4, -62.1, 43.9, 12.6, 0, 6, -50.9, 38.4, 38.7, 0, -3, -22, -16.7, 0, 0.27, 0.2, 3.82, -0.88, -0.2, 2.9, -0.88, 0, 3, -3.63, 0, 0, -1, 0, 1, 0 },
		{ 1.4, -4.9, 0, 0, -5.2, 0, 0, 33.8, 64.2, 90.7, 28.6, -61.1, 43.8, 11.5, 0, 6, -50.6, 39.1, 40.5, 0, -3, -26.6, -13.9, 0, 0.24, 0.2, 3.82, -0.94, -0.2, 2.9, -0.94, 0, 3, -3.69, 0, 0, -1, 0, 1, 0 },
		{ 1.6, -9.8, 0, 0, -3.3, 0, 0, 42.2, 62.1, 87.2, 35.6, -56.6, 42.7, 5.6, 0, 6, -48.1, 42.5, 45.5, 0, -3, -42.9, -2.6, 0, 0.1, 0.2, 3.82, -1.28, -0.2, 2.9, -1.28, 0, 3, -4.03, 0, 0, -1, 0, 1, 0 },
		{ 1.7, -13.1, 0, 0, -2, 0, 0, 48.3, 61.1, 84.5, 40.5, -54.1, 42, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 1.9, -19.4, -0.2, 0, 0.4, 0, 0, 58.3, 59.6, 78.2, 51.8, -50.1, 34.9, -14.6, 0, 6, -24.4, 39.1, 42.6, 0, -3, -53.4, 10.7, 0, -0.18, 0.2, 3.82, -1.92, -0.2, 2.9, -1.92, 0, 3, -4.67, 0, 0, -1, 0, 1, 0 },
		{ 2, -21.3, -0.3, 0, 1.2, 0, 0, 61.8, 59.2, 75.9, 56, -49, 31.7, -23.9, 0, 6, -9.5, 33.4, 40.9, 0, -3, -53.8, 12.9, 0, -0.24, 0.2, 3.82, -2.06, -0.2, 2.9, -2.06, 0, 3, -4.8, 0, 0, -1, 0, 1, 0 },
		{ 2.1, -22.1, -0.2, 0, 1.6, 0, 0, 63.4, 59, 74.6, 58.4, -48.5, 29.5, -29, 0, 6, -1.2, 30.1, 40, 0, -3, -53.8, 13.8, 0, -0.27, 0.2, 3.82, -2.12, -0.2, 2.9, -2.12, 0, 3, -4.87, 0, 0, -1, 0, 1, 0 },
		{ 2.2, -21.7, -0.1, 0, 1.5, 0, 0, 62.8, 58.8, 74.8, 58.3, -48.6, 28.7, -28.8, 0, 6, -1.2, 29.9, 40.3, 0, -3, -53.8, 13.5, 0, -0.26, 0.2, 3.82, -2.1, -0.2, 2.9, -2.1, 0, 3, -4.85, 0, 0, -1, 0, 1, 0 },
		{ 2.3, -20, 0, 0, 0.9, 0, 0, 60.1, 58.8, 76.3, 55.8, -49.4, 29.6, -19, 0, 6, -17.7, 36.7, 41.7, 0, -3, -53.6, 12, 0, -0.21, 0.2, 3.82, -2, -0.2, 2.9, -2, 0, 3, -4.75, 0, 0, -1, 0, 1, 0 },
		{ 2.5, -14.3, 0.2, 0, -1.3, 0, 0, 50.9, 60, 82.1, 45, -52.8, 36.9, -2.6, 0, 6, -40.9, 43.5, 46, 0, -3, -51.6, 5.6, 0, -0.05, 0.2, 3.82, -1.61, -0.2, 2.9, -1.61, 0, 3, -4.36, 0, 0, -1, 0, 1, 0 },
		{ 2.7, -8, 0, 0, -3.9, 0, 0, 39.7, 62.4, 87.7, 33.9, -57.8, 41.9, 7.5, 0, 6, -49.1, 41.6, 44.5, 0, -3, -38.7, -5.7, 0, 0.14, 0.2, 3.82, -1.17, -0.2, 2.9, -1.17, 0, 3, -3.92, 0, 0, -1, 0, 1, 0 },
		{ 2.8, -5.6, 0, 0, -4.9, 0, 0, 35.4, 63.6, 89.7, 30.1, -60.2, 42.9, 10.5, 0, 6, -50.3, 39.8, 41.8, 0, -3, -30.3, -11.5, 0, 0.21, 0.2, 3.82, -1, -0.2, 2.9, -1, 0, 3, -3.75, 0, 0, -1, 0, 1, 0 },
		{ 2.9, -4.2, 0, 0, -5.5, 0, 0, 32.9, 64.4, 90.9, 27.9, -61.8, 43.6, 12.2, 0, 6, -50.8, 38.6, 39.4, 0, -3, -23.7, -15.7, 0, 0.26, 0.2, 3.82, -0.9, -0.2, 2.9, -0.9, 0, 3, -3.65, 0, 0, -1, 0, 1, 0 },
		{ 3, -4, 0, 0, -5.6, 0, 0, 32.4, 64.6, 91.2, 27.4, -62.1, 43.9, 12.6, 0, 6, -50.9, 38.4, 38.7, 0, -3, -22, -16.7, 0, 0.27, 0.2, 3.82, -0.88, -0.2, 2.9, -0.88, 0, 3, -3.63, 0, 0, -1, 0, 1, 0 },
		{ 3.1, -4.9, 0, 0, -5.2, 0, 0, 33.8, 64.2, 90.7, 28.6, -61.1, 43.8, 11.5, 0, 6, -50.6, 39.1, 40.5, 0, -3, -26.6, -13.9, 0, 0.24, 0.2, 3.82, -0.94, -0.2, 2.9, -0.94, 0, 3, -3.69, 0, 0, -1, 0, 1, 0 },
		{ 3.3, -9.8, 0, 0, -3.3, 0, 0, 42.2, 62.1, 87.2, 35.6, -56.6, 42.7, 5.6, 0, 6, -48.1, 42.5, 45.5, 0, -3, -42.9, -2.6, 0, 0.1, 0.2, 3.82, -1.28, -0.2, 2.9, -1.28, 0, 3, -4.03, 0, 0, -1, 0, 1, 0 },
		{ 3.4, -13.1, 0, 0, -2, 0, 0, 48.3, 61.1, 84.5, 40.5, -54.1, 42, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 3.6, -19.4, -0.2, 0, 0.4, 0, 0, 58.3, 59.6, 78.2, 51.8, -50.1, 34.9, -14.6, 0, 6, -24.4, 39.1, 42.6, 0, -3, -53.4, 10.7, 0, -0.18, 0.2, 3.82, -1.92, -0.2, 2.9, -1.92, 0, 3, -4.67, 0, 0, -1, 0, 1, 0 },
		{ 3.7, -21.3, -0.3, 0, 1.2, 0, 0, 61.8, 59.2, 75.9, 56, -49, 31.7, -23.9, 0, 6, -9.5, 33.4, 40.9, 0, -3, -53.8, 12.9, 0, -0.24, 0.2, 3.82, -2.06, -0.2, 2.9, -2.06, 0, 3, -4.8, 0, 0, -1, 0, 1, 0 },
		{ 3.8, -22.1, -0.2, 0, 1.6, 0, 0, 63.4, 59, 74.6, 58.4, -48.5, 29.5, -29, 0, 6, -1.2, 30.1, 40, 0, -3, -53.8, 13.8, 0, -0.27, 0.2, 3.82, -2.12, -0.2, 2.9, -2.12, 0, 3, -4.87, 0, 0, -1, 0, 1, 0 },
		{ 3.9, -21.7, -0.1, 0, 1.5, 0, 0, 62.8, 58.8, 74.8, 58.3, -48.6, 28.7, -28.8, 0, 6, -1.2, 29.9, 40.3, 0, -3, -53.8, 13.5, 0, -0.26, 0.2, 3.82, -2.1, -0.2, 2.9, -2.1, 0, 3, -4.85, 0, 0, -1, 0, 1, 0 },
		{ 4, -20, 0, 0, 0.9, 0, 0, 60.1, 58.8, 76.3, 55.8, -49.4, 29.6, -19, 0, 6, -17.7, 36.7, 41.7, 0, -3, -53.6, 12, 0, -0.21, 0.2, 3.82, -2, -0.2, 2.9, -2, 0, 3, -4.75, 0, 0, -1, 0, 1, 0 },
		{ 4.2, -14.3, 0.2, 0, -1.3, 0, 0, 50.9, 60, 82.1, 45, -52.8, 36.9, -2.6, 0, 6, -40.9, 43.5, 46, 0, -3, -51.6, 5.6, 0, -0.05, 0.2, 3.82, -1.61, -0.2, 2.9, -1.61, 0, 3, -4.36, 0, 0, -1, 0, 1, 0 },
		{ 4.4, -8, 0, 0, -3.9, 0, 0, 39.7, 62.4, 87.7, 33.9, -57.8, 41.9, 7.5, 0, 6, -49.1, 41.6, 44.5, 0, -3, -38.7, -5.7, 0, 0.14, 0.2, 3.82, -1.17, -0.2, 2.9, -1.17, 0, 3, -3.92, 0, 0, -1, 0, 1, 0 },
		{ 4.5, -5.6, 0, 0, -4.9, 0, 0, 35.4, 63.6, 89.7, 30.1, -60.2, 42.9, 10.5, 0, 6, -50.3, 39.8, 41.8, 0, -3, -30.3, -11.5, 0, 0.21, 0.2, 3.82, -1, -0.2, 2.9, -1, 0, 3, -3.75, 0, 0, -1, 0, 1, 0 },
		{ 4.6, -4.2, 0, 0, -5.5, 0, 0, 32.9, 64.4, 90.9, 27.9, -61.8, 43.6, 12.2, 0, 6, -50.8, 38.6, 39.4, 0, -3, -23.7, -15.7, 0, 0.26, 0.2, 3.82, -0.9, -0.2, 2.9, -0.9, 0, 3, -3.65, 0, 0, -1, 0, 1, 0 },
		{ 4.7, -4, 0, 0, -5.6, 0, 0, 32.4, 64.6, 91.2, 27.4, -62.1, 43.9, 12.6, 0, 6, -50.9, 38.4, 38.7, 0, -3, -22, -16.7, 0, 0.27, 0.2, 3.82, -0.88, -0.2, 2.9, -0.88, 0, 3, -3.63, 0, 0, -1, 0, 1, 0 },
		{ 4.8, -4.9, 0, 0, -5.2, 0, 0, 33.8, 64.2, 90.7, 28.6, -61.1, 43.8, 11.5, 0, 6, -50.6, 39.1, 40.5, 0, -3, -26.6, -13.9, 0, 0.24, 0.2, 3.82, -0.94, -0.2, 2.9, -0.94, 0, 3, -3.69, 0, 0, -1, 0, 1, 0 },
		{ 5, -9.8, 0, 0, -3.3, 0, 0, 42.2, 62.1, 87.2, 35.6, -56.6, 42.7, 5.6, 0, 6, -48.1, 42.5, 45.5, 0, -3, -42.9, -2.6, 0, 0.1, 0.2, 3.82, -1.28, -0.2, 2.9, -1.28, 0, 3, -4.03, 0, 0, -1, 0, 1, 0 },
		{ 5.1, -13.1, 0, 0, -2, 0, 0, 48.3, 61.1, 84.5, 40.5, -54.1, 42, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 5.3, -19.4, -0.2, 0, 0.4, 0, 0, 58.3, 59.6, 78.2, 51.8, -50.1, 34.9, -14.6, 0, 6, -24.4, 39.1, 42.6, 0, -3, -53.4, 10.7, 0, -0.18, 0.2, 3.82, -1.92, -0.2, 2.9, -1.92, 0, 3, -4.67, 0, 0, -1, 0, 1, 0 },
		{ 5.4, -21.3, -0.3, 0, 1.2, 0, 0, 61.8, 59.2, 75.9, 56, -49, 31.7, -23.9, 0, 6, -9.5, 33.4, 40.9, 0, -3, -53.8, 12.9, 0, -0.24, 0.2, 3.82, -2.06, -0.2, 2.9, -2.06, 0, 3, -4.8, 0, 0, -1, 0, 1, 0 },
		{ 5.5, -22.1, -0.2, 0, 1.6, 0, 0, 63.4, 59, 74.6, 58.4, -48.5, 29.5, -29, 0, 6, -1.2, 30.1, 40, 0, -3, -53.8, 13.8, 0, -0.27, 0.2, 3.82, -2.12, -0.2, 2.9, -2.12, 0, 3, -4.87, 0, 0, -1, 0, 1, 0 },
		{ 5.6, -21.7, -0.1, 0, 1.5, 0, 0, 62.8, 58.8, 74.8, 58.3, -48.6, 28.7, -28.8, 0, 6, -1.2, 29.9, 40.3, 0, -3, -53.8, 13.5, 0, -0.26, 0.2, 3.82, -2.1, -0.2, 2.9, -2.1, 0, 3, -4.85, 0, 0, -1, 0, 1, 0 },
		{ 5.7, -20, 0, 0, 0.9, 0, 0, 60.1, 58.8, 76.3, 55.8, -49.4, 29.6, -19, 0, 6, -17.7, 36.7, 41.7, 0, -3, -53.6, 12, 0, -0.21, 0.2, 3.82, -2, -0.2, 2.9, -2, 0, 3, -4.75, 0, 0, -1, 0, 1, 0 },
		{ 5.9, -14.3, 0.2, 0, -1.3, 0, 0, 50.9, 60, 82.1, 45, -52.8, 36.9, -2.6, 0, 6, -40.9, 43.5, 46, 0, -3, -51.6, 5.6, 0, -0.05, 0.2, 3.82, -1.61, -0.2, 2.9, -1.61, 0, 3, -4.36, 0, 0, -1, 0, 1, 0 },
		{ 6.1, -8, 0, 0, -3.9, 0, 0, 39.7, 62.4, 87.7, 33.9, -57.8, 41.9, 7.5, 0, 6, -49.1, 41.6, 44.5, 0, -3, -38.7, -5.7, 0, 0.14, 0.2, 3.82, -1.17, -0.2, 2.9, -1.17, 0, 3, -3.92, 0, 0, -1, 0, 1, 0 },
		{ 6.2, -5.6, 0, 0, -4.9, 0, 0, 35.4, 63.6, 89.7, 30.1, -60.2, 42.9, 10.5, 0, 6, -50.3, 39.8, 41.8, 0, -3, -30.3, -11.5, 0, 0.21, 0.2, 3.82, -1, -0.2, 2.9, -1, 0, 3, -3.75, 0, 0, -1, 0, 1, 0 },
		{ 6.3, -4.2, 0, 0, -5.5, 0, 0, 32.9, 64.4, 90.9, 27.9, -61.8, 43.6, 12.2, 0, 6, -50.8, 38.6, 39.4, 0, -3, -23.7, -15.7, 0, 0.26, 0.2, 3.82, -0.9, -0.2, 2.9, -0.9, 0, 3, -3.65, 0, 0, -1, 0, 1, 0 },
		{ 6.4, -4, 0, 0, -5.6, 0, 0, 32.4, 64.6, 91.2, 27.4, -62.1, 43.9, 12.6, 0, 6, -50.9, 38.4, 38.7, 0, -3, -22, -16.7, 0, 0.27, 0.2, 3.82, -0.88, -0.2, 2.9, -0.88, 0, 3, -3.63, 0, 0, -1, 0, 1, 0 },
		{ 6.5, -4.9, 0, 0, -5.2, 0, 0, 33.8, 64.2, 90.7, 28.6, -61.1, 43.8, 11.5, 0, 6, -50.6, 39.1, 40.5, 0, -3, -26.6, -13.9, 0, 0.24, 0.2, 3.82, -0.94, -0.2, 2.9, -0.94, 0, 3, -3.69, 0, 0, -1, 0, 1, 0 },
		{ 6.7, -9.8, 0, 0, -3.3, 0, 0, 42.2, 62.1, 87.2, 35.6, -56.6, 42.7, 5.6, 0, 6, -48.1, 42.5, 45.5, 0, -3, -42.9, -2.6, 0, 0.1, 0.2, 3.82, -1.28, -0.2, 2.9, -1.28, 0, 3, -4.03, 0, 0, -1, 0, 1, 0 },
		{ 6.8, -13.1, 0, 0, -2, 0, 0, 48.3, 61.1, 84.5, 40.5, -54.1, 42, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 7, -19.4, -0.2, 0, 0.4, 0, 0, 58.3, 59.6, 78.2, 51.8, -50.1, 34.9, -14.6, 0, 6, -24.4, 39.1, 42.6, 0, -3, -53.4, 10.7, 0, -0.18, 0.2, 3.82, -1.92, -0.2, 2.9, -1.92, 0, 3, -4.67, 0, 0, -1, 0, 1, 0 },
		{ 7.1, -21.3, -0.3, 0, 1.2, 0, 0, 61.8, 59.2, 75.9, 56, -49, 31.7, -23.9, 0, 6, -9.5, 33.4, 40.9, 0, -3, -53.8, 12.9, 0, -0.24, 0.2, 3.82, -2.06, -0.2, 2.9, -2.06, 0, 3, -4.8, 0, 0, -1, 0, 1, 0 },
		{ 7.2, -22.1, -0.2, 0, 1.6, 0, 0, 63.4, 59, 74.6, 58.4, -48.5, 29.5, -29, 0, 6, -1.2, 30.1, 40, 0, -3, -53.8, 13.8, 0, -0.27, 0.2, 3.82, -2.12, -0.2, 2.9, -2.12, 0, 3, -4.87, 0, 0, -1, 0, 1, 0 },
		{ 7.3, -21.7, -0.1, 0, 1.5, 0, 0, 62.8, 58.8, 74.8, 58.3, -48.6, 28.7, -28.8, 0, 6, -1.2, 29.9, 40.3, 0, -3, -53.8, 13.5, 0, -0.26, 0.2, 3.82, -2.1, -0.2, 2.9, -2.1, 0, 3, -4.85, 0, 0, -1, 0, 1, 0 },
		{ 7.4, -20, 0, 0, 0.9, 0, 0, 60.1, 58.8, 76.3, 55.8, -49.4, 29.6, -19, 0, 6, -17.7, 36.7, 41.7, 0, -3, -53.6, 12, 0, -0.21, 0.2, 3.82, -2, -0.2, 2.9, -2, 0, 3, -4.75, 0, 0, -1, 0, 1, 0 },
		{ 7.6, -14.3, 0.2, 0, -1.3, 0, 0, 50.9, 60, 82.1, 45, -52.8, 36.9, -2.6, 0, 6, -40.9, 43.5, 46, 0, -3, -51.6, 5.6, 0, -0.05, 0.2, 3.82, -1.61, -0.2, 2.9, -1.61, 0, 3, -4.36, 0, 0, -1, 0, 1, 0 },
		{ 7.8, -8, 0, 0, -3.9, 0, 0, 39.7, 62.4, 87.7, 33.9, -57.8, 41.9, 7.5, 0, 6, -49.1, 41.6, 44.5, 0, -3, -38.7, -5.7, 0, 0.14, 0.2, 3.82, -1.17, -0.2, 2.9, -1.17, 0, 3, -3.92, 0, 0, -1, 0, 1, 0 },
		{ 7.9, -5.6, 0, 0, -4.9, 0, 0, 35.4, 63.6, 89.7, 30.1, -60.2, 42.9, 10.5, 0, 6, -50.3, 39.8, 41.8, 0, -3, -30.3, -11.5, 0, 0.21, 0.2, 3.82, -1, -0.2, 2.9, -1, 0, 3, -3.75, 0, 0, -1, 0, 1, 0 },
		{ 8, -4.2, 0, 0, -5.5, 0, 0, 32.9, 64.4, 90.9, 27.9, -61.8, 43.6, 12.2, 0, 6, -50.8, 38.6, 39.4, 0, -3, -23.7, -15.7, 0, 0.26, 0.2, 3.82, -0.9, -0.2, 2.9, -0.9, 0, 3, -3.65, 0, 0, -1, 0, 1, 0 },
		{ 8.1, -4, 0, 0, -5.6, 0, 0, 32.4, 64.6, 91.2, 27.4, -62.1, 43.9, 12.6, 0, 6, -50.9, 38.4, 38.7, 0, -3, -22, -16.7, 0, 0.27, 0.2, 3.82, -0.88, -0.2, 2.9, -0.88, 0, 3, -3.63, 0, 0, -1, 0, 1, 0 },
		{ 8.2, -4.9, 0, 0, -5.2, 0, 0, 33.8, 64.2, 90.7, 28.6, -61.1, 43.8, 11.5, 0, 6, -50.6, 39.1, 40.5, 0, -3, -26.6, -13.9, 0, 0.24, 0.2, 3.82, -0.94, -0.2, 2.9, -0.94, 0, 3, -3.69, 0, 0, -1, 0, 1, 0 },
		{ 8.4, -11.8, 0, 0, -2.5, 0, 0, 45.8, 61.5, 85.7, 38.5, -55.1, 42.4, 2.9, 0, 6, -46.5, 43.6, 46.5, 0, -3, -47.7, 1.2, 0, 0.04, 0.2, 3.82, -1.41, -0.2, 2.9, -1.41, 0, 3, -4.16, 0, 0, -1, 0, 1, 0 },
		{ 8.5, -13, 0, 0, -2, 0, 0, 48.4, 61, 84.3, 40.6, -54.1, 41.8, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 8.7, -12.5, -0.1, 0, -1.7, -0.4, 0, 48.6, 60.5, 83.1, 41.3, -53.9, 40, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 8.8, -11.5, -0.1, 0, -1, -1.6, 0, 54.6, 57.9, 79, 43.1, -53.5, 35.8, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.23, 3.92, -1.55, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 8.9, -10.2, 0, 0.2, 0, -3, 0, 70.3, 52.8, 68, 46.1, -53.1, 29.3, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.3, 4.2, -1.66, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 9, -9.1, 0.2, 0.4, 1, -4.4, 0, 91.9, 49.6, 50.1, 49.8, -52.8, 21.7, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.36, 4.57, -1.73, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 9.1, -8.3, 0.1, 0.7, 1.7, -5.6, 0, 114.4, 52.9, 32.3, 53.4, -52.6, 14.4, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.37, 4.97, -1.62, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 9.2, -8.2, 0.3, 1.7, 2, -6, 0, 137, 65.8, 16.2, 56.5, -52.9, 9.1, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.32, 5.35, -1.36, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 9.3, -6.9, -2, 6.1, 2, -6, 0, 154.6, 75.6, 4.1, 59.6, -52.6, 2.8, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.23, 5.62, -1.11, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 9.4, -5.5, -4.1, 9.6, 2, -6, 0, 160.5, 76, 1, 60.2, -52.1, 0.7, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.16, 5.72, -1, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 9.5, -5.5, -4.1, 9.9, 2, -6, 0, 160.7, 76.1, 0.4, 60.5, -52.1, 0.3, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.14, 5.72, -1, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 9.7, -5.7, -3.5, 7.6, 2, -6, 0, 161.4, 75.8, 0.4, 60.3, -51.9, 0.3, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.29, 5.72, -1, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 10, -6.3, -2.1, 3.2, 2, -6, 0, 164.8, 75.2, 1, 59.9, -51.5, 0.5, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.65, 5.72, -1, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 10.1, -6.3, -1.9, 2.7, 2, -6, 0, 165.5, 75.2, 1.1, 59.8, -51.5, 0.6, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.7, 5.72, -1, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 10.3, -6.2, -2.3, 3.6, 2, -6, 0, 164.4, 75.3, 0.7, 59.9, -51.6, 0.6, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.61, 5.72, -1, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 10.6, -5.6, -3.8, 8.5, 2, -6, 0, 161.2, 75.9, 0.3, 60.3, -52, 0.3, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.23, 5.72, -1, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 10.7, -5.9, -3.6, 9, 2, -6, 0, 159.7, 76, 0.2, 60.6, -52.3, 0.3, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.16, 5.7, -1.03, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 10.8, -8.4, 0, 5, 2, -6, 0, 152.1, 75.4, 0, 61.8, -53.7, 0.7, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.15, 5.5, -1.22, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 10.9, -8.6, 1.2, 1.5, 2, -6, 0, 137.9, 62.1, 0, 61.3, -53.4, 1.1, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.19, 5.17, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 11, -7.1, -0.5, 0, 2, -6, 0, 121.9, 52, 0, 59.9, -51.7, 1, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.24, 4.77, -1.7, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 11.1, -4.8, -3.5, -1.2, 1.7, -5.6, 0, 106.6, 50.2, 0, 57.7, -49.4, 0.6, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.26, 4.38, -1.71, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 11.2, -2.6, -6.6, -2.4, 1, -4.4, 0, 94, 53, 0, 55.5, -47, 0.3, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.24, 4.04, -1.6, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 11.3, -1.6, -8.2, -3.1, 0, -3, 0, 86.8, 55.9, 0, 54, -45.9, 0.7, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.21, 3.85, -1.51, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 11.4, -7.8, -0.9, -0.8, -1, -1.6, 0, 52.7, 56.7, 68.7, 50.5, -51.5, 18.2, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
		{ 11.6, -12.6, 0.3, 0, -2, 0, 0, 48.3, 60.5, 83.9, 41.9, -54, 39.3, 1, 0, 6, -45.3, 44.3, 47, 0, -3, -50.5, 3.5, 0, 0, 0.2, 3.82, -1.5, -0.2, 2.9, -1.5, 0, 3, -4.25, 0, 0, -1, 0, 1, 0 },
	} },
	saw_b = { every = 11.6, tools = {  }, keys = {
		{ 0, -12.5, 0.5, 0.1, 6, 0, 0, 64.9, 54.8, 66.9, 64.6, -49.2, 8.6, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 0.1, -11.1, 0.5, 0, 5.5, 0, 0, 61.8, 55, 68.9, 60.8, -50, 11.7, -0.4, 0, 6, -46.5, 46.9, 49.9, 0, -3, -48, -1.9, 0, 0.04, 0.2, 3.45, -1.41, -0.2, 2.58, -1.41 },
		{ 0.2, -7.2, 0.7, 0, 4.1, 0, 0, 53.8, 56, 74.1, 51.8, -52.8, 18.4, 5.5, 0, 6, -50.3, 44.8, 46.6, 0, -3, -36.2, -10.4, 0, 0.15, 0.2, 3.45, -1.17, -0.2, 2.58, -1.17 },
		{ 0.3, -4.1, 0.6, 0, 2.8, 0, 0, 47, 57.8, 79.1, 42.3, -55.9, 27.5, 10.2, 0, 6, -52.6, 42.4, 40.2, 0, -3, -19.2, -21, 0, 0.24, 0.2, 3.45, -0.94, -0.2, 2.58, -0.94 },
		{ 0.4, -3.7, 0.3, 0, 2.4, 0, 0, 45.2, 58.8, 80.9, 38.3, -56.9, 32.6, 11.5, 0, 6, -53.1, 41.6, 35.9, 0, -3, -9.8, -26.1, 0, 0.27, 0.2, 3.45, -0.88, -0.2, 2.58, -0.88 },
		{ 0.5, -4.2, 0.1, 0, 2.5, 0, 0, 45.9, 59, 80.8, 38.1, -56.6, 34, 11.1, 0, 6, -53, 41.9, 37.7, 0, -3, -13.7, -24, 0, 0.26, 0.2, 3.45, -0.9, -0.2, 2.58, -0.9 },
		{ 0.6, -5.9, -0.1, 0, 3.1, 0, 0, 49, 58.4, 78.9, 40.7, -55, 33.1, 9, 0, 6, -52.1, 43.1, 42.6, 0, -3, -25.1, -17.5, 0, 0.21, 0.2, 3.45, -1, -0.2, 2.58, -1 },
		{ 0.8, -11.8, -0.3, 0, 5.3, 0, 0, 61.3, 56.5, 70.8, 52.3, -50.3, 27.2, 0.2, 0, 6, -46.9, 46.7, 49.7, 0, -3, -47, -2.7, 0, 0.05, 0.2, 3.45, -1.39, -0.2, 2.58, -1.39 },
		{ 0.9, -15.5, -0.6, 0, 6.7, 0, 0, 68.7, 56, 65, 60, -48, 21.7, -7.1, 0, 6, -39, 46.1, 49.6, 0, -3, -53, 3.4, 0, -0.05, 0.2, 3.45, -1.61, -0.2, 2.58, -1.61 },
		{ 1, -19.1, -1.2, -0.1, 7.9, 0, 0, 75.5, 55.9, 59, 67.8, -46, 15.1, -17.3, 0, 6, -24.6, 41.9, 47.3, 0, -3, -55.2, 7.9, 0, -0.14, 0.2, 3.45, -1.83, -0.2, 2.58, -1.83 },
		{ 1.1, -22, -1.7, -0.2, 8.9, 0, 0, 81.6, 56.2, 53.4, 74.3, -44.5, 9.7, -31.5, 0, 6, -1.2, 32.7, 45.2, 0, -3, -56.3, 11.1, 0, -0.21, 0.2, 3.45, -2, -0.2, 2.58, -2 },
		{ 1.2, -23.7, -2, -0.3, 9.5, 0, 0, 85.6, 56.5, 49.2, 78.5, -43.7, 6.1, -32.6, 0, 6, -1.2, 33.8, 43.8, 0, -3, -56.7, 13, 0, -0.26, 0.2, 3.45, -2.1, -0.2, 2.58, -2.1 },
		{ 1.3, -24, -2.2, -0.4, 9.6, 0, 0, 86.7, 56.5, 47.6, 80.1, -43.4, 3.8, -32.8, 0, 6, -1.2, 34, 43.4, 0, -3, -56.8, 13.4, 0, -0.27, 0.2, 3.45, -2.12, -0.2, 2.58, -2.12 },
		{ 1.4, -22.7, -2, -0.4, 9.2, 0, 0, 84.6, 56.1, 49.1, 79.3, -43.7, 2.3, -32.1, 0, 6, -1.2, 33.4, 44.3, 0, -3, -56.6, 12.2, 0, -0.24, 0.2, 3.45, -2.06, -0.2, 2.58, -2.06 },
		{ 1.5, -20.1, -1.6, -0.3, 8.4, 0, 0, 79.5, 55.6, 53.4, 76.8, -44.8, 1.3, -23.8, 0, 6, -14.2, 38, 46.2, 0, -3, -55.9, 9.7, 0, -0.18, 0.2, 3.45, -1.92, -0.2, 2.58, -1.92 },
		{ 1.6, -16.4, -0.7, -0.2, 7.3, 0, 0, 72.7, 55, 59.3, 73.1, -46.5, 0.5, -11.9, 0, 6, -32.5, 44.4, 48.5, 0, -3, -54.3, 5.8, 0, -0.1, 0.2, 3.45, -1.72, -0.2, 2.58, -1.72 },
		{ 1.7, -12.2, 0.4, 0, 6, 0, 0, 65.3, 54.5, 65.6, 69.1, -49, 0, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 1.9, -5.1, 1.7, 0.1, 3.6, 0, 0, 50.4, 55.4, 75.9, 60, -54, 0, 7.3, 0, 6, -51.3, 44, 44.9, 0, -3, -31, -13.9, 0, 0.18, 0.2, 3.45, -1.08, -0.2, 2.58, -1.08 },
		{ 2, -2.8, 2.2, 0.1, 2.8, 0, 0, 45.8, 55.9, 79, 57.3, -56.1, 0, 10.2, 0, 6, -52.6, 42.4, 40.2, 0, -3, -19.2, -21, 0, 0.24, 0.2, 3.45, -0.94, -0.2, 2.58, -0.94 },
		{ 2.1, -2.3, 1.9, 0.1, 2.4, 0, 0, 44, 56.9, 80.8, 46.7, -57, 17.2, 11.5, 0, 6, -53.1, 41.6, 35.9, 0, -3, -9.8, -26.1, 0, 0.27, 0.2, 3.45, -0.88, -0.2, 2.58, -0.88 },
		{ 2.2, -3.6, 0.8, 0.1, 2.5, 0, 0, 45.3, 58.1, 80.8, 41.1, -56.6, 28.5, 11.1, 0, 6, -53, 41.9, 37.7, 0, -3, -13.7, -24, 0, 0.26, 0.2, 3.45, -0.9, -0.2, 2.58, -0.9 },
		{ 2.3, -5.7, 0.2, 0, 3.1, 0, 0, 48.8, 58.1, 79, 41.7, -55.1, 31.2, 9, 0, 6, -52.1, 43.1, 42.6, 0, -3, -25.1, -17.5, 0, 0.21, 0.2, 3.45, -1, -0.2, 2.58, -1 },
		{ 2.5, -11.8, -0.2, 0, 5.3, 0, 0, 61.3, 56.5, 70.8, 52.4, -50.3, 26.9, 0.2, 0, 6, -46.9, 46.7, 49.7, 0, -3, -47, -2.7, 0, 0.05, 0.2, 3.45, -1.39, -0.2, 2.58, -1.39 },
		{ 2.6, -15.5, -0.6, 0, 6.7, 0, 0, 68.6, 56, 65, 60.1, -48, 21.6, -7.1, 0, 6, -39, 46.1, 49.6, 0, -3, -53, 3.4, 0, -0.05, 0.2, 3.45, -1.61, -0.2, 2.58, -1.61 },
		{ 2.7, -19.1, -1.1, -0.1, 7.9, 0, 0, 75.5, 55.9, 59, 67.8, -46, 15.1, -17.3, 0, 6, -24.6, 41.9, 47.3, 0, -3, -55.2, 7.9, 0, -0.14, 0.2, 3.45, -1.83, -0.2, 2.58, -1.83 },
		{ 2.8, -22, -1.7, -0.2, 8.9, 0, 0, 81.6, 56.2, 53.4, 74.3, -44.5, 9.7, -31.5, 0, 6, -1.2, 32.7, 45.2, 0, -3, -56.3, 11.1, 0, -0.21, 0.2, 3.45, -2, -0.2, 2.58, -2 },
		{ 2.9, -23.7, -2, -0.3, 9.5, 0, 0, 85.6, 56.5, 49.2, 78.5, -43.7, 6, -32.6, 0, 6, -1.2, 33.8, 43.8, 0, -3, -56.7, 13, 0, -0.26, 0.2, 3.45, -2.1, -0.2, 2.58, -2.1 },
		{ 3, -24, -2.2, -0.4, 9.6, 0, 0, 86.7, 56.5, 47.6, 80.1, -43.4, 3.8, -32.8, 0, 6, -1.2, 34, 43.4, 0, -3, -56.8, 13.4, 0, -0.27, 0.2, 3.45, -2.12, -0.2, 2.58, -2.12 },
		{ 3.1, -22.7, -2, -0.4, 9.2, 0, 0, 84.6, 56.1, 49.1, 79.3, -43.7, 2.3, -32.1, 0, 6, -1.2, 33.4, 44.3, 0, -3, -56.6, 12.2, 0, -0.24, 0.2, 3.45, -2.06, -0.2, 2.58, -2.06 },
		{ 3.2, -20.1, -1.6, -0.3, 8.4, 0, 0, 79.5, 55.6, 53.4, 76.8, -44.8, 1.3, -23.8, 0, 6, -14.2, 38, 46.2, 0, -3, -55.9, 9.7, 0, -0.18, 0.2, 3.45, -1.92, -0.2, 2.58, -1.92 },
		{ 3.3, -16.4, -0.7, -0.2, 7.3, 0, 0, 72.7, 55, 59.3, 73.1, -46.5, 0.5, -11.9, 0, 6, -32.5, 44.4, 48.5, 0, -3, -54.3, 5.8, 0, -0.1, 0.2, 3.45, -1.72, -0.2, 2.58, -1.72 },
		{ 3.4, -12.2, 0.4, 0, 6, 0, 0, 65.3, 54.5, 65.6, 69.1, -49, 0, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 3.6, -5.1, 1.7, 0.1, 3.6, 0, 0, 50.4, 55.4, 75.9, 60, -54, 0, 7.3, 0, 6, -51.3, 44, 44.9, 0, -3, -31, -13.9, 0, 0.18, 0.2, 3.45, -1.08, -0.2, 2.58, -1.08 },
		{ 3.7, -2.8, 2.2, 0.1, 2.8, 0, 0, 45.8, 55.9, 79, 57.3, -56.1, 0, 10.2, 0, 6, -52.6, 42.4, 40.2, 0, -3, -19.2, -21, 0, 0.24, 0.2, 3.45, -0.94, -0.2, 2.58, -0.94 },
		{ 3.8, -2.3, 1.9, 0.1, 2.4, 0, 0, 44, 56.9, 80.8, 46.7, -57, 17.2, 11.5, 0, 6, -53.1, 41.6, 35.9, 0, -3, -9.8, -26.1, 0, 0.27, 0.2, 3.45, -0.88, -0.2, 2.58, -0.88 },
		{ 3.9, -3.6, 0.8, 0.1, 2.5, 0, 0, 45.3, 58.1, 80.8, 41.1, -56.6, 28.5, 11.1, 0, 6, -53, 41.9, 37.7, 0, -3, -13.7, -24, 0, 0.26, 0.2, 3.45, -0.9, -0.2, 2.58, -0.9 },
		{ 4, -5.7, 0.2, 0, 3.1, 0, 0, 48.8, 58.1, 79, 41.7, -55.1, 31.2, 9, 0, 6, -52.1, 43.1, 42.6, 0, -3, -25.1, -17.5, 0, 0.21, 0.2, 3.45, -1, -0.2, 2.58, -1 },
		{ 4.2, -11.8, -0.2, 0, 5.3, 0, 0, 61.3, 56.5, 70.8, 52.4, -50.3, 26.9, 0.2, 0, 6, -46.9, 46.7, 49.7, 0, -3, -47, -2.7, 0, 0.05, 0.2, 3.45, -1.39, -0.2, 2.58, -1.39 },
		{ 4.3, -15.5, -0.6, 0, 6.7, 0, 0, 68.6, 56, 65, 60.1, -48, 21.6, -7.1, 0, 6, -39, 46.1, 49.6, 0, -3, -53, 3.4, 0, -0.05, 0.2, 3.45, -1.61, -0.2, 2.58, -1.61 },
		{ 4.4, -19.1, -1.1, -0.1, 7.9, 0, 0, 75.5, 55.9, 59, 67.8, -46, 15.1, -17.3, 0, 6, -24.6, 41.9, 47.3, 0, -3, -55.2, 7.9, 0, -0.14, 0.2, 3.45, -1.83, -0.2, 2.58, -1.83 },
		{ 4.5, -22, -1.7, -0.2, 8.9, 0, 0, 81.6, 56.2, 53.4, 74.3, -44.5, 9.7, -31.5, 0, 6, -1.2, 32.7, 45.2, 0, -3, -56.3, 11.1, 0, -0.21, 0.2, 3.45, -2, -0.2, 2.58, -2 },
		{ 4.6, -23.7, -2, -0.3, 9.5, 0, 0, 85.6, 56.5, 49.2, 78.5, -43.7, 6, -32.6, 0, 6, -1.2, 33.8, 43.8, 0, -3, -56.7, 13, 0, -0.26, 0.2, 3.45, -2.1, -0.2, 2.58, -2.1 },
		{ 4.7, -24, -2.2, -0.4, 9.6, 0, 0, 86.7, 56.5, 47.6, 80.1, -43.4, 3.8, -32.8, 0, 6, -1.2, 34, 43.4, 0, -3, -56.8, 13.4, 0, -0.27, 0.2, 3.45, -2.12, -0.2, 2.58, -2.12 },
		{ 4.8, -22.7, -2, -0.4, 9.2, 0, 0, 84.6, 56.1, 49.1, 79.3, -43.7, 2.3, -32.1, 0, 6, -1.2, 33.4, 44.3, 0, -3, -56.6, 12.2, 0, -0.24, 0.2, 3.45, -2.06, -0.2, 2.58, -2.06 },
		{ 4.9, -20.1, -1.6, -0.3, 8.4, 0, 0, 79.5, 55.6, 53.4, 76.8, -44.8, 1.3, -23.8, 0, 6, -14.2, 38, 46.2, 0, -3, -55.9, 9.7, 0, -0.18, 0.2, 3.45, -1.92, -0.2, 2.58, -1.92 },
		{ 5, -16.4, -0.7, -0.2, 7.3, 0, 0, 72.7, 55, 59.3, 73.1, -46.5, 0.5, -11.9, 0, 6, -32.5, 44.4, 48.5, 0, -3, -54.3, 5.8, 0, -0.1, 0.2, 3.45, -1.72, -0.2, 2.58, -1.72 },
		{ 5.1, -12.2, 0.4, 0, 6, 0, 0, 65.3, 54.5, 65.6, 69.1, -49, 0, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 5.3, -5.1, 1.7, 0.1, 3.6, 0, 0, 50.4, 55.4, 75.9, 60, -54, 0, 7.3, 0, 6, -51.3, 44, 44.9, 0, -3, -31, -13.9, 0, 0.18, 0.2, 3.45, -1.08, -0.2, 2.58, -1.08 },
		{ 5.4, -2.8, 2.2, 0.1, 2.8, 0, 0, 45.8, 55.9, 79, 57.3, -56.1, 0, 10.2, 0, 6, -52.6, 42.4, 40.2, 0, -3, -19.2, -21, 0, 0.24, 0.2, 3.45, -0.94, -0.2, 2.58, -0.94 },
		{ 5.5, -2.3, 1.9, 0.1, 2.4, 0, 0, 44, 56.9, 80.8, 46.7, -57, 17.2, 11.5, 0, 6, -53.1, 41.6, 35.9, 0, -3, -9.8, -26.1, 0, 0.27, 0.2, 3.45, -0.88, -0.2, 2.58, -0.88 },
		{ 5.6, -3.6, 0.8, 0.1, 2.5, 0, 0, 45.3, 58.1, 80.8, 41.1, -56.6, 28.5, 11.1, 0, 6, -53, 41.9, 37.7, 0, -3, -13.7, -24, 0, 0.26, 0.2, 3.45, -0.9, -0.2, 2.58, -0.9 },
		{ 5.7, -5.7, 0.2, 0, 3.1, 0, 0, 48.8, 58.1, 79, 41.7, -55.1, 31.2, 9, 0, 6, -52.1, 43.1, 42.6, 0, -3, -25.1, -17.5, 0, 0.21, 0.2, 3.45, -1, -0.2, 2.58, -1 },
		{ 5.9, -11.8, -0.2, 0, 5.3, 0, 0, 61.3, 56.5, 70.8, 52.4, -50.3, 26.9, 0.2, 0, 6, -46.9, 46.7, 49.7, 0, -3, -47, -2.7, 0, 0.05, 0.2, 3.45, -1.39, -0.2, 2.58, -1.39 },
		{ 6, -15.5, -0.6, 0, 6.7, 0, 0, 68.6, 56, 65, 60.1, -48, 21.6, -7.1, 0, 6, -39, 46.1, 49.6, 0, -3, -53, 3.4, 0, -0.05, 0.2, 3.45, -1.61, -0.2, 2.58, -1.61 },
		{ 6.1, -19.1, -1.1, -0.1, 7.9, 0, 0, 75.5, 55.9, 59, 67.8, -46, 15.1, -17.3, 0, 6, -24.6, 41.9, 47.3, 0, -3, -55.2, 7.9, 0, -0.14, 0.2, 3.45, -1.83, -0.2, 2.58, -1.83 },
		{ 6.2, -22, -1.7, -0.2, 8.9, 0, 0, 81.6, 56.2, 53.4, 74.3, -44.5, 9.7, -31.5, 0, 6, -1.2, 32.7, 45.2, 0, -3, -56.3, 11.1, 0, -0.21, 0.2, 3.45, -2, -0.2, 2.58, -2 },
		{ 6.3, -23.7, -2, -0.3, 9.5, 0, 0, 85.6, 56.5, 49.2, 78.5, -43.7, 6, -32.6, 0, 6, -1.2, 33.8, 43.8, 0, -3, -56.7, 13, 0, -0.26, 0.2, 3.45, -2.1, -0.2, 2.58, -2.1 },
		{ 6.4, -24, -2.2, -0.4, 9.6, 0, 0, 86.7, 56.5, 47.6, 80.1, -43.4, 3.8, -32.8, 0, 6, -1.2, 34, 43.4, 0, -3, -56.8, 13.4, 0, -0.27, 0.2, 3.45, -2.12, -0.2, 2.58, -2.12 },
		{ 6.5, -22.7, -2, -0.4, 9.2, 0, 0, 84.6, 56.1, 49.1, 79.3, -43.7, 2.3, -32.1, 0, 6, -1.2, 33.4, 44.3, 0, -3, -56.6, 12.2, 0, -0.24, 0.2, 3.45, -2.06, -0.2, 2.58, -2.06 },
		{ 6.6, -20.1, -1.6, -0.3, 8.4, 0, 0, 79.5, 55.6, 53.4, 76.8, -44.8, 1.3, -23.8, 0, 6, -14.2, 38, 46.2, 0, -3, -55.9, 9.7, 0, -0.18, 0.2, 3.45, -1.92, -0.2, 2.58, -1.92 },
		{ 6.7, -16.4, -0.7, -0.2, 7.3, 0, 0, 72.7, 55, 59.3, 73.1, -46.5, 0.5, -11.9, 0, 6, -32.5, 44.4, 48.5, 0, -3, -54.3, 5.8, 0, -0.1, 0.2, 3.45, -1.72, -0.2, 2.58, -1.72 },
		{ 6.8, -12.2, 0.4, 0, 6, 0, 0, 65.3, 54.5, 65.6, 69.1, -49, 0, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 7, -5.1, 1.7, 0.1, 3.6, 0, 0, 50.4, 55.4, 75.9, 60, -54, 0, 7.3, 0, 6, -51.3, 44, 44.9, 0, -3, -31, -13.9, 0, 0.18, 0.2, 3.45, -1.08, -0.2, 2.58, -1.08 },
		{ 7.1, -2.8, 2.2, 0.1, 2.8, 0, 0, 45.8, 55.9, 79, 57.3, -56.1, 0, 10.2, 0, 6, -52.6, 42.4, 40.2, 0, -3, -19.2, -21, 0, 0.24, 0.2, 3.45, -0.94, -0.2, 2.58, -0.94 },
		{ 7.2, -2.3, 1.9, 0.1, 2.4, 0, 0, 44, 56.9, 80.8, 46.7, -57, 17.2, 11.5, 0, 6, -53.1, 41.6, 35.9, 0, -3, -9.8, -26.1, 0, 0.27, 0.2, 3.45, -0.88, -0.2, 2.58, -0.88 },
		{ 7.3, -3.6, 0.8, 0.1, 2.5, 0, 0, 45.3, 58.1, 80.8, 41.1, -56.6, 28.5, 11.1, 0, 6, -53, 41.9, 37.7, 0, -3, -13.7, -24, 0, 0.26, 0.2, 3.45, -0.9, -0.2, 2.58, -0.9 },
		{ 7.4, -5.7, 0.2, 0, 3.1, 0, 0, 48.8, 58.1, 79, 41.7, -55.1, 31.2, 9, 0, 6, -52.1, 43.1, 42.6, 0, -3, -25.1, -17.5, 0, 0.21, 0.2, 3.45, -1, -0.2, 2.58, -1 },
		{ 7.6, -11.8, -0.2, 0, 5.3, 0, 0, 61.3, 56.5, 70.8, 52.4, -50.3, 26.9, 0.2, 0, 6, -46.9, 46.7, 49.7, 0, -3, -47, -2.7, 0, 0.05, 0.2, 3.45, -1.39, -0.2, 2.58, -1.39 },
		{ 7.7, -15.5, -0.6, 0, 6.7, 0, 0, 68.6, 56, 65, 60.1, -48, 21.6, -7.1, 0, 6, -39, 46.1, 49.6, 0, -3, -53, 3.4, 0, -0.05, 0.2, 3.45, -1.61, -0.2, 2.58, -1.61 },
		{ 7.8, -19.1, -1.1, -0.1, 7.9, 0, 0, 75.5, 55.9, 59, 67.8, -46, 15.1, -17.3, 0, 6, -24.6, 41.9, 47.3, 0, -3, -55.2, 7.9, 0, -0.14, 0.2, 3.45, -1.83, -0.2, 2.58, -1.83 },
		{ 7.9, -22, -1.7, -0.2, 8.9, 0, 0, 81.6, 56.2, 53.4, 74.3, -44.5, 9.7, -31.5, 0, 6, -1.2, 32.7, 45.2, 0, -3, -56.3, 11.1, 0, -0.21, 0.2, 3.45, -2, -0.2, 2.58, -2 },
		{ 8, -23.7, -2, -0.3, 9.5, 0, 0, 85.6, 56.5, 49.2, 78.5, -43.7, 6, -32.6, 0, 6, -1.2, 33.8, 43.8, 0, -3, -56.7, 13, 0, -0.26, 0.2, 3.45, -2.1, -0.2, 2.58, -2.1 },
		{ 8.1, -24, -2.2, -0.4, 9.6, 0, 0, 86.7, 56.5, 47.6, 80.1, -43.4, 3.8, -32.8, 0, 6, -1.2, 34, 43.4, 0, -3, -56.8, 13.4, 0, -0.27, 0.2, 3.45, -2.12, -0.2, 2.58, -2.12 },
		{ 8.2, -22.7, -2, -0.4, 9.2, 0, 0, 84.6, 56.1, 49.1, 79.3, -43.7, 2.3, -32.1, 0, 6, -1.2, 33.4, 44.3, 0, -3, -56.6, 12.2, 0, -0.24, 0.2, 3.45, -2.06, -0.2, 2.58, -2.06 },
		{ 8.3, -18.5, -1.3, -0.3, 7.9, 0, 0, 76.7, 55.3, 55.6, 75.2, -45.4, 0.9, -17.7, 0, 6, -23.9, 41.6, 47.2, 0, -3, -55.3, 8, 0, -0.15, 0.2, 3.45, -1.83, -0.2, 2.58, -1.83 },
		{ 8.4, -13.9, -0.1, -0.1, 6.5, 0, 0, 68.3, 54.7, 62.9, 70.7, -47.9, 0, -6.1, 0, 6, -40.3, 46.5, 49.8, 0, -3, -52.7, 2.9, 0, -0.04, 0.2, 3.45, -1.59, -0.2, 2.58, -1.59 },
		{ 8.5, -12.3, 0.5, 0, 6, 0, 0, 65, 54.6, 66.3, 68.9, -49.1, 0.4, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 8.6, -12.4, 0.6, 0.1, 6, 0, 0, 64.8, 54.6, 66.8, 68.2, -49.2, 1.8, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 8.7, -12.2, 0.3, 0.1, 1.9, 0.6, 0, 65.2, 54.5, 65.8, 67.4, -49, 3, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 9, -10.1, -2.3, -0.2, 19.3, 14.1, 0, 69.8, 53.8, 53.3, 66.4, -46.8, 1.3, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 9.2, -9.2, -3.5, -0.3, 26, 23, 0, 72.5, 53.5, 46.6, 65.9, -45.9, 0.6, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 9.6, -9.1, -3.6, -0.3, 26, 21.8, 0, 72.8, 53.5, 45.7, 65.8, -45.8, 0.6, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 10.2, -9.1, -3.6, -0.3, 26, 1, 0, 72.8, 53.5, 45.7, 65.8, -45.7, 0.6, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 10.8, -9.1, -3.6, -0.3, 26, -20.9, 0, 72.8, 53.5, 45.7, 65.8, -45.7, 0.6, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 11.1, -9.3, -3.3, -0.3, 24.1, -22.2, 0, 72.3, 53.6, 47.1, 66, -45.9, 0.6, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 11.5, -12.1, 0.1, 0, 1.9, -1.3, 0, 65.5, 54.5, 64.8, 66.9, -48.8, 3.6, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
		{ 11.6, -12.4, 0.5, 0, 6, 0, 0, 64.9, 54.7, 66.6, 65.9, -49.1, 6, -2.7, 0, 6, -44.7, 47.4, 50.6, 0, -3, -51.5, 0.9, 0, 0, 0.2, 3.45, -1.5, -0.2, 2.58, -1.5 },
	} },
	peel = { every = 16.7, tools = { "bark_iron" }, keys = {
		{ 0, -18.1, -11.5, -4.4, 24, 36, 0, 112.3, 75.6, 40.1, 112.2, -37.6, 0.2, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, 0.08, 0, 0.95, 3.35, -1.22, -0.52, 2.87, -1.93, 0.26, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 0.1, -17.8, -11.3, -4.1, 24, 35.8, 0, 112.5, 75.7, 38.3, 112.1, -36.8, 0.2, 8.9, 0, 8, -46.5, 37.6, 39.7, 0, -8, -49.1, 9.4, 0.07, 0, 0.91, 3.35, -1.22, -0.56, 2.87, -1.93, 0.22, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 0.3, -16.2, -10.7, -1.8, 24, 34.4, 0, 118, 77.1, 20.4, 112.2, -31.6, 0.3, 10, 0, 8, -48.8, 38.8, 41, 0, -8, -51.3, 10.3, 0.02, 0, 0.65, 3.35, -1.22, -0.82, 2.87, -1.93, -0.04, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 0.7, -16, -12.4, 10.2, 24, 30.7, 0, 127.3, 83.9, 0.2, 128.6, -27.1, 0.3, 12.6, 0, 8, -54.4, 41.8, 44.3, 0, -8, -56.8, 12.4, -0.13, 0, -0.04, 3.35, -1.22, -1.5, 2.87, -1.93, -0.72, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 0.8, -16.1, -13.3, 12.2, 24, 30.1, 0, 127.8, 85.2, 0.1, 132.5, -27.5, 0.2, 13, 0, 8, -55.2, 42.2, 44.8, 0, -8, -57.5, 12.7, -0.15, 0, -0.13, 3.35, -1.22, -1.59, 2.87, -1.93, -0.82, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1, -16, -13.6, 12.8, 24, 30, 0, 128.3, 85.6, 0.1, 134, -28, 0.1, 13.1, 0, 8, -55.4, 42.3, 44.9, 0, -8, -57.7, 12.8, -0.16, 0, -0.15, 3.36, -1.21, -1.62, 2.88, -1.93, -0.84, 3.14, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1.1, -13.1, -11.8, 11.1, 24, 30.5, 0, 129.9, 84.7, 0.2, 130.3, -28.9, 0, 12.7, 0, 8, -54.7, 41.9, 44.5, 0, -8, -57, 12.5, -0.14, 0, -0.06, 3.46, -1.13, -1.53, 2.98, -1.84, -0.75, 3.24, -1.46, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1.2, -8.9, -7.3, 5.3, 24, 31.6, 0, 128.1, 82.4, 0.2, 116.7, -27.9, 0, 12, 0, 8, -53, 41, 43.5, 0, -8, -55.4, 11.9, -0.09, 0, 0.14, 3.5, -1, -1.32, 3.03, -1.72, -0.55, 3.28, -1.34, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1.3, -4.5, -4.2, -0.8, 24, 33.1, 0, 107.1, 80.4, 33.2, 102.2, -30.3, 0, 11, 0, 8, -50.9, 39.9, 42.2, 0, -8, -53.3, 11.1, -0.03, 0, 0.41, 3.47, -0.88, -1.06, 2.99, -1.6, -0.28, 3.25, -1.22, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1.4, -3.2, -3.8, 0.2, 24, 34.5, 0, 80, 79, 83, 96.3, -39.6, 0, 9.9, 0, 8, -48.6, 38.7, 41, 0, -8, -51.1, 10.2, 0.02, 0, 0.67, 3.37, -0.8, -0.8, 2.9, -1.51, -0.02, 3.15, -1.14, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1.5, -4.5, -4.9, 0.6, 24, 35.6, 0, 64.1, 77.9, 106.9, 91.9, -45.3, 0, 9.1, 0, 8, -46.9, 37.8, 39.9, 0, -8, -49.4, 9.5, 0.07, 0, 0.87, 3.24, -0.79, -0.6, 2.77, -1.5, 0.18, 3.02, -1.12, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1.6, -8, -6.1, 0.2, 24, 36, 0, 56.3, 77.2, 113.6, 90.2, -46.2, 0.1, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, 0.08, 0, 0.95, 3.12, -0.84, -0.52, 2.65, -1.56, 0.26, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1.7, -7.6, -5.8, 0.5, 24, 35.8, 0, 56, 77.4, 112.4, 89.9, -45.4, 0.4, 8.9, 0, 8, -46.5, 37.6, 39.7, 0, -8, -49.1, 9.4, 0.07, 0, 0.91, 3.12, -0.84, -0.56, 2.65, -1.56, 0.22, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 1.9, -5.7, -4.1, 1.4, 24, 34.4, 0, 58.3, 79.1, 99.3, 89, -39.5, 0.4, 10, 0, 8, -48.8, 38.8, 41, 0, -8, -51.3, 10.3, 0.02, 0, 0.65, 3.12, -0.84, -0.82, 2.65, -1.56, -0.04, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 2.3, -5.4, -1, 2.7, 24, 30.7, 0, 87.4, 84.6, 38.1, 91.8, -22.1, 0.4, 12.6, 0, 8, -54.4, 41.8, 44.3, 0, -8, -56.8, 12.4, -0.13, 0, -0.04, 3.12, -0.84, -1.5, 2.65, -1.56, -0.72, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 2.4, -5.8, -0.8, 3.2, 24, 30.1, 0, 96.4, 85.5, 21.4, 93.2, -19.9, 0.3, 13, 0, 8, -55.2, 42.2, 44.8, 0, -8, -57.5, 12.7, -0.15, 0, -0.13, 3.12, -0.84, -1.59, 2.65, -1.56, -0.82, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 2.6, -5.7, -0.7, 3.1, 24, 30, 0, 104, 85.7, 7.8, 93.4, -19.1, 0.2, 13.1, 0, 8, -55.4, 42.3, 44.9, 0, -8, -57.7, 12.8, -0.16, 0, -0.15, 3.13, -0.84, -1.62, 2.65, -1.55, -0.84, 2.91, -1.17, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 2.7, -1.4, 1, 0.9, 24, 30.5, 0, 94.9, 85.8, 25.9, 88.8, -21.9, 0, 12.7, 0, 8, -54.7, 41.9, 44.5, 0, -8, -57, 12.5, -0.14, 0, -0.06, 3.2, -0.72, -1.53, 2.72, -1.44, -0.75, 2.98, -1.06, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 2.8, 3.8, 2.5, 0.8, 24, 31.6, 0, 70.9, 85.3, 67.7, 82.7, -29.7, 0, 12, 0, 8, -53, 41, 43.5, 0, -8, -55.4, 11.9, -0.09, 0, 0.14, 3.2, -0.59, -1.32, 2.72, -1.31, -0.55, 2.97, -0.93, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 2.9, 8.5, 2, 1.4, 24, 33.1, 0, 47.9, 84.4, 99.1, 74.7, -38.6, 0, 11, 0, 8, -50.9, 39.9, 42.2, 0, -8, -53.3, 11.1, -0.03, 0, 0.41, 3.13, -0.49, -1.06, 2.65, -1.2, -0.28, 2.9, -0.82, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 3, 10.3, -0.9, 1.6, 24, 34.5, 0, 25.8, 83, 118.9, 67, -46.3, 0, 9.9, 0, 8, -48.6, 38.7, 41, 0, -8, -51.1, 10.2, 0.02, 0, 0.67, 3.01, -0.44, -0.8, 2.53, -1.16, -0.02, 2.78, -0.78, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 3.1, 7.4, -4.6, 1.7, 24, 35.6, 0, 8.2, 81.3, 128.7, 63.3, -51, 0, 9.1, 0, 8, -46.9, 37.8, 39.9, 0, -8, -49.4, 9.5, 0.07, 0, 0.87, 2.88, -0.47, -0.6, 2.4, -1.19, 0.18, 2.66, -0.81, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 3.2, 1.4, -6.7, 2, 24, 36, 0, 1.8, 79.8, 130.4, 61.9, -51.2, 5.4, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, 0.08, 0, 0.95, 2.79, -0.57, -0.52, 2.31, -1.28, 0.26, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 3.3, 1.7, -6.6, 2.2, 24, 35.8, 0, 3.7, 80.3, 128.2, 56, -50.4, 15.7, 8.9, 0, 8, -46.5, 37.6, 39.7, 0, -8, -49.1, 9.4, 0.07, 0, 0.91, 2.79, -0.57, -0.56, 2.31, -1.28, 0.22, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 3.5, 3.2, -5, 2, 24, 34.4, 0, 17.1, 83.2, 112.6, 47, -43.9, 29.1, 10, 0, 8, -48.8, 38.8, 41, 0, -8, -51.3, 10.3, 0.02, 0, 0.65, 2.79, -0.57, -0.82, 2.31, -1.28, -0.04, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 3.9, 1.4, 2.6, 2.1, 24, 30.7, 0, 51.8, 90.1, 65.2, 67.4, -25.9, 1.5, 12.6, 0, 8, -54.4, 41.8, 44.3, 0, -8, -56.8, 12.4, -0.13, 0, -0.04, 2.79, -0.57, -1.5, 2.31, -1.28, -0.72, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4, 0.4, 3.3, 2.3, 24, 30.1, 0, 58.3, 90.8, 55.4, 69.4, -23.4, 0.7, 13, 0, 8, -55.2, 42.2, 44.8, 0, -8, -57.5, 12.7, -0.15, 0, -0.13, 2.79, -0.57, -1.59, 2.31, -1.28, -0.82, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4.2, 0.5, 3.6, 2, 24, 30, 0, 60.7, 91.2, 51.6, 69.7, -22.7, 0.2, 13.1, 0, 8, -55.4, 42.3, 44.9, 0, -8, -57.7, 12.8, -0.16, 0, -0.15, 2.79, -0.56, -1.62, 2.31, -1.27, -0.84, 2.57, -0.89, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4.3, 4.7, 4.7, 0.9, 24, 30.5, 0, 59.5, 90.5, 61.9, 70, -26.2, 0.4, 12.7, 0, 8, -54.7, 41.9, 44.5, 0, -8, -57, 12.5, -0.14, 0, -0.06, 2.92, -0.49, -1.53, 2.45, -1.21, -0.75, 2.7, -0.83, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4.4, 5.9, 3.5, 1.3, 24, 31.6, 0, 61.1, 86.5, 77, 76.9, -31.3, 2, 12, 0, 8, -53, 41, 43.5, 0, -8, -55.4, 11.9, -0.09, 0, 0.14, 3.13, -0.53, -1.32, 2.65, -1.25, -0.55, 2.9, -0.87, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4.5, 1.3, -0.4, 1.9, 24, 33.1, 0, 72.7, 81.8, 82.1, 89.4, -35.9, 3, 11, 0, 8, -50.9, 39.9, 42.2, 0, -8, -53.3, 11.1, -0.03, 0, 0.41, 3.33, -0.68, -1.06, 2.85, -1.4, -0.28, 3.1, -1.02, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4.6, -6.6, -5.7, 0.4, 24, 34.5, 0, 91.9, 78.6, 69.8, 102.6, -38.6, 2.2, 9.9, 0, 8, -48.6, 38.7, 41, 0, -8, -51.1, 10.2, 0.02, 0, 0.67, 3.44, -0.9, -0.8, 2.96, -1.62, -0.02, 3.22, -1.24, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4.7, -14, -10, -2.4, 24, 35.6, 0, 108.2, 76.7, 49.7, 111.2, -39.1, 1.1, 9.1, 0, 8, -46.9, 37.8, 39.9, 0, -8, -49.4, 9.5, 0.07, 0, 0.87, 3.44, -1.1, -0.6, 2.96, -1.82, 0.18, 3.22, -1.44, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4.8, -18.2, -11.5, -4.2, 24, 36, 0, 111.6, 75.6, 41.8, 112.3, -37.9, 0.4, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, 0.08, 0, 0.95, 3.35, -1.22, -0.52, 2.87, -1.93, 0.26, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 4.9, -17.6, -11.5, -4.3, 24, 36, 0, 114, 75.7, 38.4, 112.8, -38, 0.3, 8.7, 0, 8, -46.2, 37.4, 42.6, 0, -8, -53.9, 11.3, 0.05, 0, 0.92, 3.38, -1.2, -0.55, 2.9, -1.92, 0.23, 3.15, -1.54, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 5.1, -15, -11.9, -3.4, 24, 36, 0, 128.8, 76.5, 19.7, 117.2, -40, 0.4, 8.7, 0, 8, -46.2, 37.4, 54.7, 0, -8, -73.3, 18.6, -0.15, 0, 0.71, 3.55, -1.14, -0.76, 3.07, -1.85, 0.02, 3.32, -1.47, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 5.2, -14.2, -12.6, -2.3, 24, 36, 0, 137.7, 76.9, 8.4, 120.6, -41.9, 0.4, 8.7, 0, 8, -46.2, 37.4, 52.2, 0, -8, -69.5, 17.3, -0.3, 0, 0.56, 3.63, -1.1, -0.91, 3.15, -1.82, -0.13, 3.41, -1.44, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 5.3, -13.9, -13, -1.8, 24, 36, 0, 141.8, 77.1, 3.3, 122.3, -43, 0.3, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, -0.47, 0, 0.4, 3.67, -1.09, -1.07, 3.19, -1.8, -0.29, 3.44, -1.43, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 5.4, -14.1, -12.5, -2.5, 24, 36, 0, 141.2, 76.9, 1.8, 120.6, -41.8, 0.2, 18.5, 0, 8, -67.4, 48.9, 39.5, 0, -8, -48.7, 9.2, -0.63, 0, 0.23, 3.63, -1.1, -1.23, 3.15, -1.82, -0.46, 3.41, -1.44, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 5.5, -14.8, -11.8, -4, 24, 36, 0, 137.9, 76.4, 1.9, 116.7, -39.1, 0, 20.2, 0, 8, -71.3, 51.1, 39.5, 0, -8, -48.7, 9.2, -0.78, 0, 0.08, 3.55, -1.14, -1.38, 3.07, -1.85, -0.61, 3.32, -1.47, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 5.7, -17.3, -11.4, -5.1, 24, 36, 0, 117.6, 75.5, 30.3, 111.8, -36.8, 0.1, 11.3, 0, 8, -51.5, 40.2, 39.5, 0, -8, -48.7, 9.2, -0.98, 0, -0.12, 3.38, -1.2, -1.59, 2.9, -1.92, -0.81, 3.15, -1.54, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 5.8, -18, -11.4, -4.7, 24, 36, 0, 113.2, 75.5, 37.9, 111.8, -37.3, 0.2, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, -1.02, 0, -0.15, 3.35, -1.22, -1.62, 2.87, -1.93, -0.84, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 5.9, -17.8, -11.3, -4.1, 24, 35.8, 0, 112.7, 75.7, 37.9, 112, -36.7, 0.3, 8.9, 0, 8, -46.5, 37.6, 39.7, 0, -8, -49.1, 9.4, -1.02, 0, -0.19, 3.35, -1.22, -1.66, 2.87, -1.93, -0.88, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 6.1, -16.2, -10.7, -1.8, 24, 34.4, 0, 118, 77.1, 20.3, 112.2, -31.5, 0.3, 10, 0, 8, -48.8, 38.8, 41, 0, -8, -51.3, 10.3, -1.08, 0, -0.45, 3.35, -1.22, -1.92, 2.87, -1.93, -1.14, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 6.5, -16, -12.4, 10.2, 24, 30.7, 0, 127.3, 83.9, 0.2, 128.6, -27.1, 0.3, 12.6, 0, 8, -54.4, 41.8, 44.3, 0, -8, -56.8, 12.4, -1.23, 0, -1.14, 3.35, -1.22, -2.6, 2.87, -1.93, -1.82, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 6.6, -16.1, -13.3, 12.2, 24, 30.1, 0, 127.8, 85.2, 0.1, 132.5, -27.5, 0.2, 13, 0, 8, -55.2, 42.2, 44.8, 0, -8, -57.5, 12.7, -1.25, 0, -1.23, 3.35, -1.22, -2.69, 2.87, -1.93, -1.92, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 6.8, -16, -13.6, 12.8, 24, 30, 0, 128.3, 85.6, 0.1, 134, -28, 0.1, 13.1, 0, 8, -55.4, 42.3, 44.9, 0, -8, -57.7, 12.8, -1.26, 0, -1.25, 3.36, -1.21, -2.72, 2.88, -1.93, -1.94, 3.14, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 6.9, -13.1, -11.8, 11.1, 24, 30.5, 0, 129.9, 84.7, 0.2, 130.3, -28.9, 0, 12.7, 0, 8, -54.7, 41.9, 44.5, 0, -8, -57, 12.5, -1.24, 0, -1.16, 3.46, -1.13, -2.63, 2.98, -1.84, -1.85, 3.24, -1.46, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 7, -8.9, -7.3, 5.3, 24, 31.6, 0, 128.1, 82.4, 0.2, 116.7, -27.9, 0, 12, 0, 8, -53, 41, 43.5, 0, -8, -55.4, 11.9, -1.19, 0, -0.96, 3.5, -1, -2.42, 3.03, -1.72, -1.65, 3.28, -1.34, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 7.1, -4.5, -4.2, -0.8, 24, 33.1, 0, 107.1, 80.4, 33.2, 102.2, -30.3, 0, 11, 0, 8, -50.9, 39.9, 42.2, 0, -8, -53.3, 11.1, -1.13, 0, -0.69, 3.47, -0.88, -2.16, 2.99, -1.6, -1.38, 3.25, -1.22, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 7.2, -3.2, -3.8, 0.2, 24, 34.5, 0, 80, 79, 83, 96.3, -39.6, 0, 9.9, 0, 8, -48.6, 38.7, 41, 0, -8, -51.1, 10.2, -1.08, 0, -0.43, 3.37, -0.8, -1.9, 2.9, -1.51, -1.12, 3.15, -1.14, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 7.3, -4.5, -4.9, 0.6, 24, 35.6, 0, 64.1, 77.9, 106.9, 91.9, -45.3, 0, 9.1, 0, 8, -46.9, 37.8, 39.9, 0, -8, -49.4, 9.5, -1.03, 0, -0.23, 3.24, -0.79, -1.7, 2.77, -1.5, -0.92, 3.02, -1.12, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 7.4, -8, -6.1, 0.2, 24, 36, 0, 56.3, 77.2, 113.6, 90.2, -46.2, 0.1, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, -1.02, 0, -0.15, 3.12, -0.84, -1.62, 2.65, -1.56, -0.84, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 7.5, -7.6, -5.8, 0.5, 24, 35.8, 0, 56, 77.4, 112.4, 89.9, -45.4, 0.4, 8.9, 0, 8, -46.5, 37.6, 39.7, 0, -8, -49.1, 9.4, -1.02, 0, -0.19, 3.12, -0.84, -1.66, 2.65, -1.56, -0.88, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 7.7, -5.7, -4.1, 1.4, 24, 34.4, 0, 58.3, 79.1, 99.3, 89, -39.5, 0.4, 10, 0, 8, -48.8, 38.8, 41, 0, -8, -51.3, 10.3, -1.08, 0, -0.45, 3.12, -0.84, -1.92, 2.65, -1.56, -1.14, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 8.1, -5.4, -1, 2.7, 24, 30.7, 0, 87.4, 84.6, 38.1, 91.8, -22.1, 0.4, 12.6, 0, 8, -54.4, 41.8, 44.3, 0, -8, -56.8, 12.4, -1.23, 0, -1.14, 3.12, -0.84, -2.6, 2.65, -1.56, -1.82, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 8.2, -5.8, -0.8, 3.2, 24, 30.1, 0, 96.4, 85.5, 21.4, 93.2, -19.9, 0.3, 13, 0, 8, -55.2, 42.2, 44.8, 0, -8, -57.5, 12.7, -1.25, 0, -1.23, 3.12, -0.84, -2.69, 2.65, -1.56, -1.92, 2.9, -1.18, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 8.4, -5.7, -0.7, 3.1, 24, 30, 0, 104, 85.7, 7.8, 93.4, -19.1, 0.2, 13.1, 0, 8, -55.4, 42.3, 44.9, 0, -8, -57.7, 12.8, -1.26, 0, -1.25, 3.13, -0.84, -2.72, 2.65, -1.55, -1.94, 2.91, -1.17, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 8.5, -1.4, 1, 0.9, 24, 30.5, 0, 94.9, 85.8, 25.9, 88.8, -21.9, 0, 12.7, 0, 8, -54.7, 41.9, 44.5, 0, -8, -57, 12.5, -1.24, 0, -1.16, 3.2, -0.72, -2.63, 2.72, -1.44, -1.85, 2.98, -1.06, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 8.6, 3.8, 2.5, 0.8, 24, 31.6, 0, 70.9, 85.3, 67.7, 82.7, -29.7, 0, 12, 0, 8, -53, 41, 43.5, 0, -8, -55.4, 11.9, -1.19, 0, -0.96, 3.2, -0.59, -2.42, 2.72, -1.31, -1.65, 2.97, -0.93, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 8.7, 8.5, 2, 1.4, 24, 33.1, 0, 47.9, 84.4, 99.1, 74.7, -38.6, 0, 11, 0, 8, -50.9, 39.9, 42.2, 0, -8, -53.3, 11.1, -1.13, 0, -0.69, 3.13, -0.49, -2.16, 2.65, -1.2, -1.38, 2.9, -0.82, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 8.8, 10.3, -0.9, 1.6, 24, 34.5, 0, 25.8, 83, 118.9, 67, -46.3, 0, 9.9, 0, 8, -48.6, 38.7, 41, 0, -8, -51.1, 10.2, -1.08, 0, -0.43, 3.01, -0.44, -1.9, 2.53, -1.16, -1.12, 2.78, -0.78, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 8.9, 7.4, -4.6, 1.7, 24, 35.6, 0, 8.2, 81.3, 128.7, 63.3, -51, 0, 9.1, 0, 8, -46.9, 37.8, 39.9, 0, -8, -49.4, 9.5, -1.03, 0, -0.23, 2.88, -0.47, -1.7, 2.4, -1.19, -0.92, 2.66, -0.81, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 9, 1.4, -6.7, 2, 24, 36, 0, 1.8, 79.8, 130.4, 61.9, -51.2, 5.4, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, -1.02, 0, -0.15, 2.79, -0.57, -1.62, 2.31, -1.28, -0.84, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 9.1, 1.7, -6.6, 2.2, 24, 35.8, 0, 3.7, 80.3, 128.2, 56, -50.4, 15.7, 8.9, 0, 8, -46.5, 37.6, 39.7, 0, -8, -49.1, 9.4, -1.02, 0, -0.19, 2.79, -0.57, -1.66, 2.31, -1.28, -0.88, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 9.3, 3.2, -5, 2, 24, 34.4, 0, 17.1, 83.2, 112.6, 47, -43.9, 29.1, 10, 0, 8, -48.8, 38.8, 41, 0, -8, -51.3, 10.3, -1.08, 0, -0.45, 2.79, -0.57, -1.92, 2.31, -1.28, -1.14, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 9.7, 1.4, 2.6, 2.1, 24, 30.7, 0, 51.8, 90.1, 65.2, 67.4, -25.9, 1.5, 12.6, 0, 8, -54.4, 41.8, 44.3, 0, -8, -56.8, 12.4, -1.23, 0, -1.14, 2.79, -0.57, -2.6, 2.31, -1.28, -1.82, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 9.8, 0.4, 3.3, 2.3, 24, 30.1, 0, 58.3, 90.8, 55.4, 69.4, -23.4, 0.7, 13, 0, 8, -55.2, 42.2, 44.8, 0, -8, -57.5, 12.7, -1.25, 0, -1.23, 2.79, -0.57, -2.69, 2.31, -1.28, -1.92, 2.56, -0.9, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10, 0.5, 3.6, 2, 24, 30, 0, 60.7, 91.2, 51.6, 69.7, -22.7, 0.2, 13.1, 0, 8, -55.4, 42.3, 44.9, 0, -8, -57.7, 12.8, -1.26, 0, -1.25, 2.79, -0.56, -2.72, 2.31, -1.27, -1.94, 2.57, -0.89, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10.1, 4.7, 4.7, 0.9, 24, 30.5, 0, 59.5, 90.5, 61.9, 70, -26.2, 0.4, 12.7, 0, 8, -54.7, 41.9, 44.5, 0, -8, -57, 12.5, -1.24, 0, -1.16, 2.92, -0.49, -2.63, 2.45, -1.21, -1.85, 2.7, -0.83, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10.2, 5.9, 3.5, 1.3, 24, 31.6, 0, 61.1, 86.5, 77, 76.9, -31.3, 2, 12, 0, 8, -53, 41, 43.5, 0, -8, -55.4, 11.9, -1.19, 0, -0.96, 3.13, -0.53, -2.42, 2.65, -1.25, -1.65, 2.9, -0.87, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10.3, 1.3, -0.4, 1.9, 24, 33.1, 0, 72.7, 81.8, 82.1, 89.4, -35.9, 3, 11, 0, 8, -50.9, 39.9, 42.2, 0, -8, -53.3, 11.1, -1.13, 0, -0.69, 3.33, -0.68, -2.16, 2.85, -1.4, -1.38, 3.1, -1.02, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10.4, -6.6, -5.7, 0.4, 24, 34.5, 0, 91.9, 78.6, 69.8, 102.6, -38.6, 2.2, 9.9, 0, 8, -48.6, 38.7, 41, 0, -8, -51.1, 10.2, -1.08, 0, -0.43, 3.44, -0.9, -1.9, 2.96, -1.62, -1.12, 3.22, -1.24, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10.5, -14, -10, -2.4, 24, 35.6, 0, 108.2, 76.7, 49.7, 111.2, -39.1, 1.1, 9.1, 0, 8, -46.9, 37.8, 39.9, 0, -8, -49.4, 9.5, -1.03, 0, -0.23, 3.44, -1.1, -1.7, 2.96, -1.82, -0.92, 3.22, -1.44, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10.6, -18.2, -11.5, -4.2, 24, 36, 0, 111.6, 75.6, 41.8, 112.3, -37.9, 0.4, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, -1.02, 0, -0.15, 3.35, -1.22, -1.62, 2.87, -1.93, -0.84, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10.7, -17.6, -11.5, -4.3, 24, 36, 0, 114, 75.7, 38.4, 112.8, -38, 0.3, 8.7, 0, 8, -46.2, 37.4, 42.6, 0, -8, -53.9, 11.3, -0.98, 0, -0.12, 3.38, -1.2, -1.59, 2.9, -1.92, -0.81, 3.15, -1.54, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 10.9, -15, -11.9, -3.4, 24, 36, 0, 128.8, 76.5, 19.7, 117.2, -40, 0.4, 8.7, 0, 8, -46.2, 37.4, 54.7, 0, -8, -73.3, 18.6, -0.78, 0, 0.08, 3.55, -1.14, -1.38, 3.07, -1.85, -0.61, 3.32, -1.47, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11, -14.2, -12.6, -2.3, 24, 36, 0, 137.7, 76.9, 8.4, 120.6, -41.9, 0.4, 8.7, 0, 8, -46.2, 37.4, 52.2, 0, -8, -69.5, 17.3, -0.63, 0, 0.23, 3.63, -1.1, -1.23, 3.15, -1.82, -0.46, 3.41, -1.44, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11.1, -13.9, -13, -1.8, 24, 36, 0, 141.8, 77.1, 3.3, 122.3, -43, 0.3, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, -0.47, 0, 0.4, 3.67, -1.09, -1.07, 3.19, -1.8, -0.29, 3.44, -1.43, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11.2, -14.1, -12.5, -2.5, 24, 36, 0, 141.3, 76.9, 1.8, 120.6, -41.8, 0.2, 18.5, 0, 8, -67.4, 48.9, 39.5, 0, -8, -48.7, 9.2, -0.3, 0, 0.56, 3.63, -1.1, -0.91, 3.15, -1.82, -0.13, 3.41, -1.44, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11.3, -14.8, -11.8, -4, 24, 36, 0, 137.9, 76.4, 1.9, 116.7, -39.1, 0, 20.2, 0, 8, -71.3, 51.1, 39.5, 0, -8, -48.7, 9.2, -0.15, 0, 0.71, 3.55, -1.14, -0.76, 3.07, -1.85, 0.02, 3.32, -1.47, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11.5, -17.3, -11.4, -5.1, 24, 36, 0, 117.6, 75.5, 30.3, 111.8, -36.8, 0.1, 11.3, 0, 8, -51.5, 40.2, 39.5, 0, -8, -48.7, 9.2, 0.05, 0, 0.92, 3.38, -1.2, -0.55, 2.9, -1.92, 0.23, 3.15, -1.54, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11.6, -18, -11.4, -4.7, 24, 36, 0, 113.2, 75.5, 37.9, 111.8, -37.3, 0.2, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, 0.08, 0, 0.95, 3.35, -1.22, -0.52, 2.87, -1.93, 0.26, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11.7, -18.9, -12.1, -6.2, 23.4, 32.4, 0, 119.2, 76, 41.8, 115.3, -43.8, 0.4, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.04, 3.41, -1.18, -0.42, 2.93, -1.9, 0.36, 3.18, -1.52, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11.8, -20.3, -13.6, -8.1, 21.9, 29, 0, 127.6, 75.8, 40.2, 118.2, -50.4, 0.4, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.25, 3.46, -1.14, -0.22, 2.98, -1.85, 0.56, 3.23, -1.48, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 11.9, -23.6, -14.8, -10.6, 20.1, 24.8, 0, 131.3, 75.6, 40.8, 119, -54.4, 0.2, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.42, 3.4, -1.15, -0.05, 2.92, -1.86, 0.73, 3.17, -1.48, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 12, -25.5, -14.8, -11.1, 18.6, 21.4, 0, 128.1, 75.5, 47.1, 118.6, -54.8, 0.2, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.33, -1.17, -0.02, 2.86, -1.89, 0.76, 3.11, -1.51, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
		{ 12.1, -25.5, -14.9, -10.8, 17.9, 19.9, 0, 126.6, 75.6, 50.5, 118.6, -55.3, 0.2, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.33, -1.17, -0.02, 2.85, -1.88, 0.76, 3.1, -1.5, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0.3 },
		{ 12.2, -24, -14.1, -9.9, 17.4, 19.9, 0, 117.9, 75.6, 67.4, 115.1, -56.7, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.3, -1.1, -0.02, 2.82, -1.82, 0.76, 3.07, -1.44, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 3.4 },
		{ 12.3, -21.5, -13.1, -8.1, 16.5, 19.9, 0, 104.9, 75.5, 92.4, 108.6, -59.1, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.23, -0.99, -0.02, 2.75, -1.7, 0.76, 3.01, -1.32, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 9.3 },
		{ 12.5, -14.2, -11.7, -6.9, 13.7, 19.9, 0, 68.3, 75.1, 135.5, 87.8, -62.5, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.98, -0.7, -0.02, 2.5, -1.42, 0.76, 2.75, -1.04, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 26 },
		{ 12.6, -9.8, -16.2, -4.2, 12.1, 19.9, 0, 25.5, 56.7, 135.7, 75.5, -63.6, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.8, -0.57, -0.02, 2.32, -1.29, 0.76, 2.58, -0.91, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 35.3 },
		{ 12.7, -9.8, -18.9, -0.8, 10.6, 19.9, 0, -6.1, 52.3, 135.6, 67.5, -67, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.62, -0.48, -0.02, 2.14, -1.2, 0.76, 2.39, -0.82, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 44.1 },
		{ 12.8, -13.1, -19.9, 0.1, 9.4, 19.9, 0, -28.4, 55.5, 135.4, 62.5, -69.8, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.45, -0.43, -0.02, 1.98, -1.15, 0.76, 2.23, -0.77, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 51.7 },
		{ 12.9, -17.1, -20.1, -0.8, 8.5, 19.9, 0, -41.8, 61, 135.1, 59.8, -71.1, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.33, -0.41, -0.02, 1.85, -1.12, 0.76, 2.1, -0.74, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 57.2 },
		{ 13, -18.7, -20.8, -0.8, 8, 19.9, 0, -39.9, 60.3, 129.8, 58.3, -71.3, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.27, -0.4, -0.02, 1.79, -1.11, 0.76, 2.04, -0.73, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 59.9 },
		{ 13.1, -18, -20.8, -0.5, 8, 19.9, 0, -46.8, 63.2, 131.3, 57.1, -72.8, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.27, -0.36, -0.02, 1.79, -1.08, 0.76, 2.04, -0.7, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 13.2, -9.4, -22.9, 1.1, 8.3, 19.9, 0, -60.4, 69.1, 132.9, 51.2, -80.3, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.34, -0.18, -0.02, 1.86, -0.89, 0.76, 2.11, -0.51, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 13.3, 1.9, -21.7, 7.3, 9.4, 19.9, 0, -60.6, 59.8, 135.7, 54.2, -83.9, 0.6, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.55, -0.05, -0.02, 2.07, -0.77, 0.76, 2.32, -0.39, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 13.4, 3.3, -19.1, 11.8, 11, 19.9, 0, -33.1, 39.2, 136.7, 66, -79.2, 3.3, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.82, -0.14, -0.02, 2.34, -0.85, 0.76, 2.6, -0.47, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 13.5, -0.4, -16.1, -4.4, 12.8, 19.9, 0, 59.1, 67.5, 136.1, 51.9, -70.9, 49.8, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.11, -0.3, -0.02, 2.63, -1.02, 0.76, 2.89, -0.64, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 13.6, -7.8, -13.2, -0.9, 14.7, 19.9, 0, 99, 75.3, 123.4, 91.4, -69.3, 14.8, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.37, -0.52, -0.02, 2.89, -1.24, 0.76, 3.15, -0.86, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 13.7, -13.6, -14.6, -4.7, 16.4, 19.9, 0, 119.9, 75.8, 81.1, 111.9, -65.1, 3.4, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.56, -0.75, -0.02, 3.08, -1.47, 0.76, 3.33, -1.09, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 13.8, -18.2, -16.9, -7.6, 17.6, 19.9, 0, 144, 76.2, 31.5, 123.7, -62.2, 1, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.66, -0.94, -0.02, 3.19, -1.65, 0.76, 3.44, -1.27, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 13.9, -21.4, -19.4, -7, 18, 19.9, 0, 159.5, 76.5, 5.3, 130.3, -64.8, 0.4, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.7, -1.01, -0.02, 3.22, -1.73, 0.76, 3.47, -1.35, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 14, -21.3, -17.9, -8.2, 18, 19.9, 0, 159.3, 76.3, 1.7, 127.5, -61.5, 0.1, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.64, -1.03, -0.02, 3.17, -1.75, 0.76, 3.42, -1.37, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 14.2, -24, -15, -11.1, 18, 19.9, 0, 133.9, 75.7, 37.6, 119.5, -55, 0.1, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.4, -1.14, -0.02, 2.92, -1.86, 0.76, 3.18, -1.48, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 14.3, -25.6, -14.9, -11, 18, 19.9, 0, 128, 75.6, 47.7, 118.8, -55, 0.1, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.33, -1.17, -0.02, 2.86, -1.89, 0.76, 3.11, -1.51, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60 },
		{ 14.4, -25.5, -14.9, -10.8, 17.9, 19.9, 0, 126.6, 75.6, 50.5, 118.6, -55.3, 0.2, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.33, -1.17, -0.02, 2.85, -1.88, 0.76, 3.1, -1.5, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 60.3 },
		{ 14.5, -24, -14.1, -9.9, 17.4, 19.9, 0, 117.9, 75.6, 67.4, 115.1, -56.7, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.3, -1.1, -0.02, 2.82, -1.82, 0.76, 3.07, -1.44, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 63.4 },
		{ 14.6, -21.5, -13.1, -8.1, 16.5, 19.9, 0, 104.9, 75.5, 92.4, 108.6, -59.1, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.23, -0.99, -0.02, 2.75, -1.7, 0.76, 3.01, -1.32, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 69.3 },
		{ 14.8, -14.2, -11.7, -6.9, 13.7, 19.9, 0, 68.3, 75.1, 135.5, 87.8, -62.5, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.98, -0.7, -0.02, 2.5, -1.42, 0.76, 2.75, -1.04, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 86 },
		{ 14.9, -9.8, -16.2, -4.2, 12.1, 19.9, 0, 25.5, 56.7, 135.7, 75.5, -63.6, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.8, -0.57, -0.02, 2.32, -1.29, 0.76, 2.58, -0.91, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 95.3 },
		{ 15.1, -13.1, -19.9, 0.1, 9.4, 19.9, 0, -28.4, 55.5, 135.4, 62.5, -69.8, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.45, -0.43, -0.02, 1.98, -1.15, 0.76, 2.23, -0.77, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 111.7 },
		{ 15.2, -17.1, -20.1, -0.8, 8.5, 19.9, 0, -41.8, 61, 135.1, 59.8, -71.1, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.33, -0.41, -0.02, 1.85, -1.12, 0.76, 2.1, -0.74, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 117.2 },
		{ 15.3, -18.7, -20.8, -0.8, 8, 19.9, 0, -39.9, 60.3, 129.8, 58.3, -71.3, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.27, -0.4, -0.02, 1.79, -1.11, 0.76, 2.04, -0.73, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 119.9 },
		{ 15.4, -18, -20.8, -0.5, 8, 19.9, 0, -46.8, 63.2, 131.3, 57.1, -72.8, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.27, -0.36, -0.02, 1.79, -1.08, 0.76, 2.04, -0.7, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 15.5, -9.4, -22.9, 1.1, 8.3, 19.9, 0, -60.4, 69.1, 132.9, 51.2, -80.3, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.34, -0.18, -0.02, 1.86, -0.89, 0.76, 2.11, -0.51, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 15.6, 1.9, -21.7, 7.3, 9.4, 19.9, 0, -60.6, 59.8, 135.7, 54.2, -83.9, 0.6, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.55, -0.05, -0.02, 2.07, -0.77, 0.76, 2.32, -0.39, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 15.7, 3.3, -19.1, 11.8, 11, 19.9, 0, -33.1, 39.2, 136.7, 66, -79.2, 3.3, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 2.82, -0.14, -0.02, 2.34, -0.85, 0.76, 2.6, -0.47, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 15.8, -0.4, -16.1, -4.4, 12.8, 19.9, 0, 59.1, 67.5, 136.1, 51.9, -70.9, 49.8, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.11, -0.3, -0.02, 2.63, -1.02, 0.76, 2.89, -0.64, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 15.9, -7.8, -13.2, -0.9, 14.7, 19.9, 0, 99, 75.3, 123.4, 91.4, -69.3, 14.8, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.37, -0.52, -0.02, 2.89, -1.24, 0.76, 3.15, -0.86, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 16, -13.6, -14.6, -4.7, 16.4, 19.9, 0, 119.9, 75.8, 81.1, 111.9, -65.1, 3.4, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.56, -0.75, -0.02, 3.08, -1.47, 0.76, 3.33, -1.09, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 16.1, -18.2, -16.9, -7.6, 17.6, 19.9, 0, 144, 76.2, 31.5, 123.7, -62.2, 1, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.66, -0.94, -0.02, 3.19, -1.65, 0.76, 3.44, -1.27, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 16.2, -21.4, -19.4, -7, 18, 19.9, 0, 159.5, 76.5, 5.3, 130.3, -64.8, 0.4, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 1.45, 3.7, -1.01, -0.02, 3.22, -1.73, 0.76, 3.47, -1.35, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 16.3, -18.4, -11, -8.2, 18.6, 21.4, 0, 135.4, 76.1, 0, 110.8, -36.8, 0, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 0.95, 3.35, -1.22, -0.52, 2.87, -1.93, 0.26, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 16.4, -19.3, -11.5, -5.8, 20.1, 24.8, 0, 115.9, 76.4, 40, 113.5, -40.1, 0.4, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 0.95, 3.35, -1.22, -0.52, 2.87, -1.93, 0.26, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 16.6, -19.2, -11.7, -5.2, 23.4, 32.4, 0, 114.2, 76, 43.4, 114, -40.6, 0.2, 10.4, 0, 8, -49.6, 39.2, 41.5, 0, -8, -52, 10.5, 0, 0, 0.95, 3.35, -1.22, -0.52, 2.87, -1.93, 0.26, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 120 },
		{ 16.7, -18.1, -11.5, -4.4, 24, 36, 0, 112.1, 75.6, 40.6, 112.3, -37.7, 0.1, 8.7, 0, 8, -46.2, 37.4, 39.5, 0, -8, -48.7, 9.2, 0.08, 0, 0.95, 3.35, -1.22, -0.52, 2.87, -1.93, 0.26, 3.13, -1.55, -0.4, -0.13, 0.91, 0.86, 0.28, 0.42, 0 },
	} },
	roll = { every = 17.2, tools = { "hook_pole" }, keys = {
		{ 0, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, 0, 1.25, 2.64, 0.42, 1.25, 2.6, -0.78, 1.25, 2.63, -0.03, -1, 0, 0, 0, 0.03, 1, 0 },
		{ 0.1, -26.4, -66.9, -6.6, 8, 30, 0, -14.6, 50.2, 87.5, 68, -60.3, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, 0, 1.25, 2.64, 0.41, 1.25, 2.6, -0.79, 1.25, 2.63, -0.04, -1, 0, 0, 0, 0.03, 1, 0 },
		{ 0.4, -28.9, -60.8, -5.3, 8, 30, 0, -11.3, 56, 89.7, 73.3, -55.7, 0.1, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, 0, 1.25, 2.63, 0.09, 1.25, 2.59, -1.11, 1.25, 2.61, -0.36, -1, 0, 0, 0, 0.03, 1, 0 },
		{ 0.6, -28.6, -60.4, -5.4, 8.1, 29.9, 0, -12.8, 56.2, 92.9, 73.9, -55.8, 0.1, 11.5, 0, 6, -70.1, 58.6, 63.7, 0, -5, -67.9, 4.2, 0, -0.03, 1.25, 2.66, 0.06, 1.25, 2.61, -1.14, 1.25, 2.64, -0.38, -1, 0, 0, 0, 0.04, 1, 0.4 },
		{ 0.7, -27.4, -58.8, -6, 8.4, 29.3, 0, -20.1, 57.6, 107.1, 76.3, -56.9, 0.1, 3, 0, 6, -61.9, 58.9, 61.7, 0, -5, -72.7, 11, 0, -0.16, 1.25, 2.81, -0.08, 1.25, 2.72, -1.28, 1.25, 2.78, -0.45, -1, 0, 0, 0, 0.08, 1, 2.3 },
		{ 0.8, -25.7, -56.3, -6.7, 8.9, 28.5, 0, -28.9, 61.1, 125.7, 79.9, -58.2, 0.1, 22.1, 0, 6, -83.3, 61.1, 56.7, 0, -5, -77.4, 20.7, 0, -0.36, 1.25, 3.02, -0.29, 1.25, 2.87, -1.49, 1.25, 2.99, -0.56, -1, 0, 0, 0, 0.13, 0.99, 5.2 },
		{ 0.9, -21.7, -56.5, -5.2, 9.5, 27.4, 0, -22.2, 60.5, 135.5, 82.9, -57.3, 0.2, 72.4, 0, 6, -83.5, 11.1, 47.7, 0, -5, -79.5, 31.8, 0, -0.62, 1.25, 3.28, -0.58, 1.25, 3.05, -1.76, 1.25, 3.25, -0.72, -1, 0, 0, 0, 0.19, 0.98, 8.9 },
		{ 1, -16.3, -56, -4.9, 10.2, 26.1, 0, 2.4, 61, 135.9, 85.4, -54.2, 0.2, 56.9, 0, 6, -1.2, -55.7, 34, 0, -5, -76.2, 42.2, 0, -0.93, 1.25, 3.55, -0.95, 1.25, 3.23, -2.1, 1.25, 3.56, -0.92, -1, 0, 0, 0, 0.27, 0.96, 13.4 },
		{ 1.1, -15.9, -52.7, -7.1, 11.1, 24.6, 0, 27.8, 66.9, 135.6, 90.1, -54, 0.3, 60.6, 0, 6, -1.2, -59.5, 15, 0, -5, -64.2, 49.2, 0, -1.28, 1.25, 3.83, -1.38, 1.25, 3.41, -2.51, 1.25, 3.9, -1.19, -1, 0, 0, 0, 0.35, 0.94, 18.4 },
		{ 1.2, -19.1, -49.8, -8.7, 12, 23, 0, 52.5, 75.3, 133.4, 96.1, -56.2, 0.2, 55.5, 0, 6, -1.2, -54.4, 8.6, 0, -5, -65.4, 56.8, 0, -1.67, 1.25, 4.08, -1.89, 1.25, 3.55, -2.96, 1.25, 4.26, -1.53, -1, 0, 0, 0, 0.44, 0.9, 24.1 },
		{ 1.3, -19, -48.7, -9.7, 13, 21.2, 0, 70.4, 75.3, 115.3, 98.7, -54.3, 0.1, 48.8, 0, 6, -1.2, -47.6, 22.4, 0, -5, -77.6, 55.3, 0, -2.1, 1.25, 4.3, -2.46, 1.25, 3.65, -3.47, 1.25, 4.63, -1.93, -1, 0, 0, 0, 0.53, 0.85, 30.3 },
		{ 1.4, -19.7, -47.5, -10.8, 14.2, 19.2, 0, 82.1, 75, 98.1, 99.8, -52.5, 0.1, 39.4, 0, 6, -1.2, -38.2, 29.6, 0, -5, -73.9, 44.3, 0, -2.56, 1.25, 4.46, -3.08, 1.25, 3.7, -4.01, 1.25, 5, -2.41, -1, 0, 0, 0, 0.63, 0.78, 37 },
		{ 1.5, -19.8, -48.3, -10.7, 15.4, 17.1, 0, 88.6, 70.7, 80.4, 98, -49.7, 0, 34.5, 0, 6, -16.6, -18, 9.8, 0, -5, -45.9, 36.1, 0, -3.06, 1.25, 4.55, -3.75, 1.25, 3.68, -4.58, 1.25, 5.35, -2.98, -1, 0, 0, 0, 0.72, 0.69, 44.2 },
		{ 1.6, -19.5, -48.7, -10.5, 16, 16, 0, 91.6, 69.1, 71.9, 96.5, -48.8, 0, 37.1, 0, 6, -36.1, -1.1, -8.9, 0, -5, -24.9, 33.8, 0, -3.32, 1.25, 4.58, -4.07, 1.25, 3.66, -4.84, 1.25, 5.54, -3.27, -1, 0, 0, 0, 0.77, 0.64, 51.8 },
		{ 1.7, -18.1, -45.7, -11.9, 15.7, 16.5, 0, 95.3, 74.9, 77.4, 98.9, -53.2, 0.1, 38.2, 0, 6, -35.7, -2.5, -4.9, 0, -5, -30.7, 35.6, 0, -3.28, 1.25, 4.67, -3.89, 1.25, 3.77, -4.68, 1.25, 5.56, -3.09, -1, 0, 0, 0, 0.75, 0.66, 58.8 },
		{ 1.8, -13.1, -46.7, -10.8, 15.2, 17.5, 0, 97.9, 75.9, 81, 99.8, -56.4, 0.1, 46.7, 0, 6, -50.6, 3.9, 1.6, 0, -5, -39.7, 38.1, 0, -3.21, 1.25, 4.75, -3.55, 1.25, 3.9, -4.4, 1.25, 5.51, -2.79, -1, 0, 0, 0, 0.71, 0.71, 65.3 },
		{ 1.9, -8.8, -48.9, -9.3, 14.4, 18.9, 0, 97.4, 76.5, 89.8, 100, -59.5, 0.1, 47.1, 0, 6, -77.2, 30.1, 9.3, 0, -5, -49.3, 40, 0, -3.12, 1.25, 4.75, -3.16, 1.25, 3.98, -4.07, 1.25, 5.33, -2.47, -1, 0, 0, 0, 0.65, 0.76, 71.1 },
		{ 2, -6.9, -52.1, -7.8, 13.4, 20.6, 0, 91.2, 76.6, 107.6, 98.5, -62.6, 0, 21.2, 0, 6, -75.8, 54.6, 17.4, 0, -5, -58.2, 40.9, 0, -3.01, 1.25, 4.61, -2.78, 1.25, 3.93, -3.77, 1.25, 5, -2.21, -1, 0, 0, 0, 0.56, 0.83, 76.3 },
		{ 2.1, -7.3, -56.1, -6.8, 12.3, 22.4, 0, 81.6, 76.1, 130.5, 95.3, -66.1, 0, -14.9, 0, 6, -40, 54.9, 25.6, 0, -5, -66.1, 40.5, 0, -2.89, 1.25, 4.37, -2.42, 1.25, 3.81, -3.48, 1.25, 4.59, -2, -1, 0, 0, 0, 0.47, 0.88, 81 },
		{ 2.2, 1, -54.9, -8.4, 11.2, 24.3, 0, 61.7, 75.2, 136.9, 87.9, -64.1, 0, -38, 0, 6, -1.2, 39.2, 33.6, 0, -5, -72.5, 39, 0, -2.76, 1.25, 4.04, -2.09, 1.25, 3.6, -3.21, 1.25, 4.13, -1.87, -1, 0, 0, 0, 0.37, 0.93, 84.9 },
		{ 2.3, -12.7, -72.2, -4.5, 10.2, 26.1, 0, -0.5, 31.7, 136.6, 82.2, -67.5, 0, -21.3, 0, 6, -28.3, 49.6, 45.5, 0, -5, -84.5, 39, 0, -2.63, 1.25, 3.66, -1.83, 1.25, 3.35, -2.99, 1.25, 3.67, -1.81, -1, 0, 0, 0, 0.26, 0.96, 88.3 },
		{ 2.4, -14.6, -70.1, -9.2, 9.3, 27.7, 0, -25, 37.2, 135.7, 75.2, -67.8, 0, -8.6, 0, 6, -47.2, 55.8, 61.2, 0, -5, -95.4, 34.2, 0, -2.51, 1.25, 3.27, -1.66, 1.25, 3.07, -2.84, 1.25, 3.24, -1.83, -1, 0, 0, 0, 0.17, 0.99, 91.1 },
		{ 2.5, -17.3, -69.5, -12.9, 8.6, 29, 0, -30, 42, 122.7, 69, -66.6, 0, 0.1, 0, 6, -58.6, 58.5, 70, 0, -5, -92.8, 22.8, 0, -2.4, 1.25, 2.93, -1.58, 1.25, 2.82, -2.77, 1.25, 2.9, -1.91, -1, 0, 0, 0, 0.09, 1, 93.2 },
		{ 2.6, -21, -74.6, -8.8, 8.1, 29.8, 0, -11.8, 40.6, 88.9, 64.2, -63.1, 0, 6.5, 0, 6, -65.8, 59.3, 67.8, 0, -5, -79, 11.2, 0, -2.31, 1.25, 2.71, -1.59, 1.25, 2.65, -2.79, 1.25, 2.69, -2.01, -1, 0, 0, 0, 0.05, 1, 94.8 },
		{ 2.7, -24.4, -71.5, -7.2, 8, 30, 0, -11.3, 45.4, 83.2, 65.3, -61.5, 0, 10.7, 0, 6, -69.7, 59, 63.8, 0, -5, -68.9, 5.1, 0, -2.24, 1.25, 2.64, -1.68, 1.25, 2.6, -2.88, 1.25, 2.63, -2.13, -1, 0, 0, 0, 0.03, 1, 95.7 },
		{ 2.9, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -2.2, 1.25, 2.64, -1.78, 1.25, 2.6, -2.98, 1.25, 2.63, -2.23, -1, 0, 0, 0, 0.03, 1, 95.6 },
		{ 3.1, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -2.2, 1.25, 2.64, -1.78, 1.25, 2.6, -2.98, 1.25, 2.63, -2.23, -1, 0, 0, 0, 0.03, 1, 93 },
		{ 3.2, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -2.2, 1.25, 2.64, -1.78, 1.25, 2.6, -2.98, 1.25, 2.63, -2.23, -1, 0, 0, 0, 0.03, 1, 90 },
		{ 3.3, -26.4, -66.9, -6.6, 8, 30, 0, -14.6, 50.2, 87.5, 68, -60.3, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -2.2, 1.25, 2.64, -1.79, 1.25, 2.6, -2.99, 1.25, 2.63, -2.24, -1, 0, 0, 0, 0.03, 1, 90 },
		{ 3.6, -28.9, -60.8, -5.3, 8, 30, 0, -11.3, 56, 89.7, 73.3, -55.7, 0.1, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -2.2, 1.25, 2.63, -2.11, 1.25, 2.59, -3.31, 1.25, 2.61, -2.56, -1, 0, 0, 0, 0.03, 1, 90 },
		{ 3.8, -28.6, -60.4, -5.4, 8.1, 29.9, 0, -12.8, 56.2, 92.9, 73.9, -55.8, 0.1, 11.5, 0, 6, -70.1, 58.6, 63.7, 0, -5, -67.9, 4.2, 0, -2.23, 1.25, 2.66, -2.14, 1.25, 2.61, -3.34, 1.25, 2.64, -2.58, -1, 0, 0, 0, 0.04, 1, 90.4 },
		{ 3.9, -27.4, -58.8, -6, 8.4, 29.3, 0, -20.1, 57.6, 107.1, 76.3, -56.9, 0.1, 3, 0, 6, -61.9, 58.9, 61.7, 0, -5, -72.7, 11, 0, -2.36, 1.25, 2.81, -2.28, 1.25, 2.72, -3.48, 1.25, 2.78, -2.65, -1, 0, 0, 0, 0.08, 1, 92.3 },
		{ 4, -25.7, -56.3, -6.7, 8.9, 28.5, 0, -28.9, 61.1, 125.7, 79.9, -58.2, 0.1, 22.1, 0, 6, -83.3, 61.1, 56.7, 0, -5, -77.4, 20.7, 0, -2.56, 1.25, 3.02, -2.49, 1.25, 2.87, -3.69, 1.25, 2.99, -2.76, -1, 0, 0, 0, 0.13, 0.99, 95.2 },
		{ 4.1, -21.7, -56.5, -5.2, 9.5, 27.4, 0, -22.2, 60.5, 135.5, 82.9, -57.3, 0.2, 72.4, 0, 6, -83.5, 11.1, 47.7, 0, -5, -79.5, 31.8, 0, -2.82, 1.25, 3.28, -2.78, 1.25, 3.05, -3.96, 1.25, 3.25, -2.91, -1, 0, 0, 0, 0.19, 0.98, 99 },
		{ 4.2, -16.3, -56, -4.9, 10.2, 26.1, 0, 2.4, 61, 135.9, 85.4, -54.2, 0.2, 56.9, 0, 6, -1.2, -55.7, 34, 0, -5, -76.2, 42.2, 0, -3.12, 1.25, 3.55, -3.15, 1.25, 3.23, -4.3, 1.25, 3.56, -3.12, -1, 0, 0, 0, 0.27, 0.96, 103.4 },
		{ 4.3, -15.9, -52.7, -7.1, 11.1, 24.6, 0, 27.8, 66.9, 135.6, 90.1, -54, 0.3, 60.6, 0, 6, -1.2, -59.5, 15, 0, -5, -64.2, 49.2, 0, -3.48, 1.25, 3.83, -3.58, 1.25, 3.41, -4.71, 1.25, 3.9, -3.39, -1, 0, 0, 0, 0.35, 0.94, 108.4 },
		{ 4.4, -19.1, -49.8, -8.7, 12, 23, 0, 52.5, 75.3, 133.4, 96.1, -56.2, 0.2, 55.5, 0, 6, -1.2, -54.4, 8.6, 0, -5, -65.4, 56.8, 0, -3.87, 1.25, 4.08, -4.09, 1.25, 3.55, -5.16, 1.25, 4.26, -3.72, -1, 0, 0, 0, 0.44, 0.9, 114.1 },
		{ 4.5, -19, -48.7, -9.7, 13, 21.2, 0, 70.4, 75.3, 115.3, 98.7, -54.3, 0.1, 48.8, 0, 6, -1.2, -47.6, 22.4, 0, -5, -77.6, 55.3, 0, -4.3, 1.25, 4.3, -4.66, 1.25, 3.65, -5.67, 1.25, 4.63, -4.13, -1, 0, 0, 0, 0.53, 0.85, 120.3 },
		{ 4.6, -19.7, -47.5, -10.8, 14.2, 19.2, 0, 82.1, 75, 98.1, 99.8, -52.5, 0.1, 39.4, 0, 6, -1.2, -38.2, 29.6, 0, -5, -73.9, 44.3, 0, -4.76, 1.25, 4.46, -5.28, 1.25, 3.7, -6.21, 1.25, 5, -4.61, -1, 0, 0, 0, 0.63, 0.78, 127 },
		{ 4.7, -19.8, -48.3, -10.7, 15.4, 17.1, 0, 88.6, 70.7, 80.4, 98, -49.7, 0, 34.5, 0, 6, -16.6, -18, 9.8, 0, -5, -45.9, 36.1, 0, -5.26, 1.25, 4.55, -5.95, 1.25, 3.68, -6.78, 1.25, 5.35, -5.18, -1, 0, 0, 0, 0.72, 0.69, 134.2 },
		{ 4.8, -19.5, -48.7, -10.5, 16, 16, 0, 91.6, 69.1, 71.9, 96.5, -48.8, 0, 37.1, 0, 6, -36.1, -1.1, -8.9, 0, -5, -24.9, 33.8, 0, -5.52, 1.25, 4.58, -6.27, 1.25, 3.66, -7.04, 1.25, 5.54, -5.47, -1, 0, 0, 0, 0.77, 0.64, 141.8 },
		{ 4.9, -18.1, -45.7, -11.9, 15.7, 16.5, 0, 95.3, 74.9, 77.4, 98.9, -53.2, 0.1, 38.2, 0, 6, -35.7, -2.5, -4.9, 0, -5, -30.7, 35.6, 0, -5.48, 1.25, 4.67, -6.08, 1.25, 3.77, -6.88, 1.25, 5.56, -5.29, -1, 0, 0, 0, 0.75, 0.66, 148.8 },
		{ 5, -13.1, -46.7, -10.8, 15.2, 17.5, 0, 97.9, 75.9, 81, 99.8, -56.4, 0.1, 46.7, 0, 6, -50.6, 3.9, 1.6, 0, -5, -39.7, 38.1, 0, -5.41, 1.25, 4.75, -5.75, 1.25, 3.9, -6.6, 1.25, 5.51, -4.99, -1, 0, 0, 0, 0.71, 0.71, 155.3 },
		{ 5.1, -8.8, -48.9, -9.3, 14.4, 18.9, 0, 97.4, 76.5, 89.8, 100, -59.5, 0.1, 47.1, 0, 6, -77.2, 30.1, 9.3, 0, -5, -49.3, 40, 0, -5.32, 1.25, 4.75, -5.36, 1.25, 3.98, -6.27, 1.25, 5.33, -4.67, -1, 0, 0, 0, 0.65, 0.76, 161.1 },
		{ 5.2, -6.9, -52.1, -7.8, 13.4, 20.6, 0, 91.2, 76.6, 107.6, 98.5, -62.6, 0, 21.2, 0, 6, -75.8, 54.6, 17.4, 0, -5, -58.2, 40.9, 0, -5.21, 1.25, 4.61, -4.98, 1.25, 3.93, -5.97, 1.25, 5, -4.41, -1, 0, 0, 0, 0.56, 0.83, 166.3 },
		{ 5.3, -7.3, -56.1, -6.8, 12.3, 22.4, 0, 81.6, 76.1, 130.5, 95.3, -66.1, 0, -14.9, 0, 6, -40, 54.9, 25.6, 0, -5, -66.1, 40.5, 0, -5.09, 1.25, 4.37, -4.62, 1.25, 3.81, -5.68, 1.25, 4.59, -4.2, -1, 0, 0, 0, 0.47, 0.88, 170.9 },
		{ 5.4, 1, -54.9, -8.4, 11.2, 24.3, 0, 61.7, 75.2, 136.9, 87.9, -64.1, 0, -38, 0, 6, -1.2, 39.2, 33.6, 0, -5, -72.5, 39, 0, -4.96, 1.25, 4.04, -4.29, 1.25, 3.6, -5.41, 1.25, 4.13, -4.07, -1, 0, 0, 0, 0.37, 0.93, 174.9 },
		{ 5.5, -12.7, -72.2, -4.5, 10.2, 26.1, 0, -0.5, 31.7, 136.6, 82.2, -67.5, 0, -21.3, 0, 6, -28.3, 49.6, 45.5, 0, -5, -84.5, 39, 0, -4.83, 1.25, 3.66, -4.03, 1.25, 3.35, -5.19, 1.25, 3.67, -4.01, -1, 0, 0, 0, 0.26, 0.96, 178.3 },
		{ 5.6, -14.6, -70.1, -9.2, 9.3, 27.7, 0, -25, 37.2, 135.7, 75.2, -67.8, 0, -8.6, 0, 6, -47.2, 55.8, 61.2, 0, -5, -95.4, 34.2, 0, -4.71, 1.25, 3.27, -3.86, 1.25, 3.07, -5.04, 1.25, 3.24, -4.03, -1, 0, 0, 0, 0.17, 0.99, 181.1 },
		{ 5.7, -17.3, -69.5, -12.9, 8.6, 29, 0, -30, 42, 122.7, 69, -66.6, 0, 0.1, 0, 6, -58.6, 58.5, 70, 0, -5, -92.8, 22.8, 0, -4.6, 1.25, 2.93, -3.78, 1.25, 2.82, -4.97, 1.25, 2.9, -4.11, -1, 0, 0, 0, 0.09, 1, 183.2 },
		{ 5.8, -21, -74.6, -8.8, 8.1, 29.8, 0, -11.8, 40.6, 88.9, 64.2, -63.1, 0, 6.5, 0, 6, -65.8, 59.3, 67.8, 0, -5, -79, 11.2, 0, -4.51, 1.25, 2.71, -3.79, 1.25, 2.65, -4.99, 1.25, 2.69, -4.21, -1, 0, 0, 0, 0.05, 1, 184.8 },
		{ 5.9, -24.4, -71.5, -7.2, 8, 30, 0, -11.3, 45.4, 83.2, 65.3, -61.5, 0, 10.7, 0, 6, -69.7, 59, 63.8, 0, -5, -68.9, 5.1, 0, -4.44, 1.25, 2.64, -3.88, 1.25, 2.6, -5.08, 1.25, 2.63, -4.33, -1, 0, 0, 0, 0.03, 1, 185.7 },
		{ 6.1, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -4.4, 1.25, 2.64, -3.98, 1.25, 2.6, -5.17, 1.25, 2.63, -4.42, -1, 0, 0, 0, 0.03, 1, 185.6 },
		{ 6.3, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -4.4, 1.25, 2.64, -3.98, 1.25, 2.6, -5.17, 1.25, 2.63, -4.42, -1, 0, 0, 0, 0.03, 1, 183 },
		{ 6.4, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -4.4, 1.25, 2.64, -3.98, 1.25, 2.6, -5.17, 1.25, 2.63, -4.42, -1, 0, 0, 0, 0.03, 1, 180 },
		{ 6.5, -26.4, -66.9, -6.6, 8, 30, 0, -14.6, 50.2, 87.5, 68, -60.3, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -4.4, 1.25, 2.64, -3.99, 1.25, 2.6, -5.19, 1.25, 2.63, -4.44, -1, 0, 0, 0, 0.03, 1, 180 },
		{ 6.8, -28.9, -60.8, -5.3, 8, 30, 0, -11.3, 56, 89.7, 73.3, -55.7, 0.1, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -4.4, 1.25, 2.63, -4.31, 1.25, 2.59, -5.51, 1.25, 2.61, -4.76, -1, 0, 0, 0, 0.03, 1, 180 },
		{ 7, -28.6, -60.4, -5.4, 8.1, 29.9, 0, -12.8, 56.2, 92.9, 73.9, -55.8, 0.1, 11.5, 0, 6, -70.1, 58.6, 63.7, 0, -5, -67.9, 4.2, 0, -4.43, 1.25, 2.66, -4.34, 1.25, 2.61, -5.54, 1.25, 2.64, -4.78, -1, 0, 0, 0, 0.04, 1, 180.4 },
		{ 7.1, -27.4, -58.8, -6, 8.4, 29.3, 0, -20.1, 57.6, 107.1, 76.3, -56.9, 0.1, 3, 0, 6, -61.9, 58.9, 61.7, 0, -5, -72.7, 11, 0, -4.56, 1.25, 2.81, -4.48, 1.25, 2.72, -5.67, 1.25, 2.78, -4.85, -1, 0, 0, 0, 0.08, 1, 182.3 },
		{ 7.2, -25.7, -56.3, -6.7, 8.9, 28.5, 0, -28.9, 61.1, 125.7, 79.9, -58.2, 0.2, 22.1, 0, 6, -83.3, 61.1, 56.7, 0, -5, -77.4, 20.7, 0, -4.76, 1.25, 3.02, -4.69, 1.25, 2.87, -5.88, 1.25, 2.99, -4.96, -1, 0, 0, 0, 0.13, 0.99, 185.2 },
		{ 7.3, -21.7, -56.5, -5.2, 9.5, 27.4, 0, -22.2, 60.5, 135.5, 82.9, -57.3, 0.2, 72.4, 0, 6, -83.5, 11.1, 47.7, 0, -5, -79.5, 31.8, 0, -5.02, 1.25, 3.28, -4.98, 1.25, 3.05, -6.16, 1.25, 3.25, -5.11, -1, 0, 0, 0, 0.19, 0.98, 188.9 },
		{ 7.4, -16.3, -56, -4.9, 10.2, 26.1, 0, 2.4, 61, 135.9, 85.4, -54.2, 0.2, 56.9, 0, 6, -1.2, -55.7, 34, 0, -5, -76.2, 42.2, 0, -5.32, 1.25, 3.55, -5.35, 1.25, 3.23, -6.5, 1.25, 3.56, -5.32, -1, 0, 0, 0, 0.27, 0.96, 193.4 },
		{ 7.5, -15.9, -52.7, -7.1, 11.1, 24.6, 0, 27.8, 66.9, 135.6, 90.1, -54, 0.3, 60.6, 0, 6, -1.2, -59.5, 15, 0, -5, -64.2, 49.2, 0, -5.67, 1.25, 3.83, -5.78, 1.25, 3.41, -6.9, 1.25, 3.9, -5.59, -1, 0, 0, 0, 0.35, 0.94, 198.4 },
		{ 7.6, -19.1, -49.8, -8.7, 12, 23, 0, 52.5, 75.3, 133.4, 96.1, -56.2, 0.2, 55.5, 0, 6, -1.2, -54.4, 8.6, 0, -5, -65.4, 56.8, 0, -6.07, 1.25, 4.08, -6.29, 1.25, 3.55, -7.36, 1.25, 4.26, -5.92, -1, 0, 0, 0, 0.44, 0.9, 204.1 },
		{ 7.7, -19, -48.7, -9.7, 13, 21.2, 0, 70.4, 75.3, 115.3, 98.7, -54.3, 0.1, 48.8, 0, 6, -1.2, -47.6, 22.4, 0, -5, -77.6, 55.3, 0, -6.5, 1.25, 4.3, -6.86, 1.25, 3.65, -7.87, 1.25, 4.63, -6.33, -1, 0, 0, 0, 0.53, 0.85, 210.3 },
		{ 7.8, -19.7, -47.5, -10.8, 14.2, 19.2, 0, 82.1, 75, 98.1, 99.8, -52.5, 0.1, 39.4, 0, 6, -1.2, -38.2, 29.6, 0, -5, -73.9, 44.3, 0, -6.96, 1.25, 4.46, -7.48, 1.25, 3.7, -8.41, 1.25, 5, -6.81, -1, 0, 0, 0, 0.63, 0.78, 217 },
		{ 7.9, -19.8, -48.3, -10.7, 15.4, 17.1, 0, 88.6, 70.7, 80.4, 98, -49.7, 0, 34.5, 0, 6, -16.6, -18, 9.8, 0, -5, -45.9, 36.1, 0, -7.46, 1.25, 4.55, -8.15, 1.25, 3.68, -8.98, 1.25, 5.35, -7.38, -1, 0, 0, 0, 0.72, 0.69, 224.2 },
		{ 8, -19.5, -48.7, -10.5, 16, 16, 0, 91.6, 69.1, 71.9, 96.5, -48.8, 0, 37.1, 0, 6, -36.1, -1.1, -8.9, 0, -5, -24.9, 33.8, 0, -7.72, 1.25, 4.58, -8.47, 1.25, 3.66, -9.24, 1.25, 5.54, -7.67, -1, 0, 0, 0, 0.77, 0.64, 231.8 },
		{ 8.1, -18.1, -45.7, -11.9, 15.7, 16.5, 0, 95.3, 74.9, 77.4, 98.9, -53.2, 0.1, 38.2, 0, 6, -35.7, -2.5, -4.9, 0, -5, -30.7, 35.6, 0, -7.68, 1.25, 4.67, -8.28, 1.25, 3.77, -9.08, 1.25, 5.56, -7.49, -1, 0, 0, 0, 0.75, 0.66, 238.8 },
		{ 8.2, -13.1, -46.7, -10.8, 15.2, 17.5, 0, 97.9, 75.9, 81, 99.8, -56.4, 0.1, 46.7, 0, 6, -50.6, 3.9, 1.6, 0, -5, -39.7, 38.1, 0, -7.61, 1.25, 4.75, -7.95, 1.25, 3.9, -8.8, 1.25, 5.51, -7.19, -1, 0, 0, 0, 0.71, 0.71, 245.3 },
		{ 8.3, -8.8, -48.9, -9.3, 14.4, 18.9, 0, 97.4, 76.5, 89.8, 100, -59.5, 0.1, 47.1, 0, 6, -77.2, 30.1, 9.3, 0, -5, -49.3, 40, 0, -7.52, 1.25, 4.75, -7.55, 1.25, 3.98, -8.47, 1.25, 5.33, -6.87, -1, 0, 0, 0, 0.65, 0.76, 251.1 },
		{ 8.4, -6.9, -52.1, -7.8, 13.4, 20.6, 0, 91.2, 76.6, 107.6, 98.5, -62.6, 0, 21.2, 0, 6, -75.8, 54.6, 17.4, 0, -5, -58.2, 40.9, 0, -7.41, 1.25, 4.61, -7.18, 1.25, 3.93, -8.17, 1.25, 5, -6.61, -1, 0, 0, 0, 0.56, 0.83, 256.3 },
		{ 8.5, -7.3, -56.1, -6.8, 12.3, 22.4, 0, 81.6, 76.1, 130.5, 95.3, -66.1, 0, -14.9, 0, 6, -40, 54.9, 25.6, 0, -5, -66.1, 40.5, 0, -7.29, 1.25, 4.37, -6.82, 1.25, 3.81, -7.88, 1.25, 4.59, -6.4, -1, 0, 0, 0, 0.47, 0.88, 260.9 },
		{ 8.6, 1, -54.9, -8.4, 11.2, 24.3, 0, 61.7, 75.2, 136.9, 87.9, -64.1, 0, -38, 0, 6, -1.2, 39.2, 33.6, 0, -5, -72.5, 39, 0, -7.16, 1.25, 4.04, -6.49, 1.25, 3.6, -7.61, 1.25, 4.13, -6.27, -1, 0, 0, 0, 0.37, 0.93, 264.9 },
		{ 8.7, -12.7, -72.2, -4.5, 10.2, 26.1, 0, -0.5, 31.7, 136.6, 82.2, -67.5, 0, -21.3, 0, 6, -28.3, 49.6, 45.5, 0, -5, -84.5, 39, 0, -7.03, 1.25, 3.66, -6.23, 1.25, 3.35, -7.38, 1.25, 3.67, -6.21, -1, 0, 0, 0, 0.26, 0.96, 268.3 },
		{ 8.8, -14.6, -70.1, -9.2, 9.3, 27.7, 0, -25, 37.2, 135.7, 75.2, -67.8, 0, -8.6, 0, 6, -47.2, 55.8, 61.2, 0, -5, -95.4, 34.2, 0, -6.91, 1.25, 3.27, -6.06, 1.25, 3.07, -7.24, 1.25, 3.24, -6.23, -1, 0, 0, 0, 0.17, 0.99, 271.1 },
		{ 8.9, -17.3, -69.5, -12.9, 8.6, 29, 0, -30, 42, 122.7, 69, -66.6, 0, 0.1, 0, 6, -58.6, 58.5, 70, 0, -5, -92.8, 22.8, 0, -6.8, 1.25, 2.93, -5.98, 1.25, 2.82, -7.17, 1.25, 2.9, -6.3, -1, 0, 0, 0, 0.09, 1, 273.2 },
		{ 9, -21, -74.6, -8.8, 8.1, 29.8, 0, -11.8, 40.6, 88.9, 64.2, -63.1, 0, 6.5, 0, 6, -65.8, 59.3, 67.8, 0, -5, -79, 11.2, 0, -6.71, 1.25, 2.71, -5.99, 1.25, 2.65, -7.19, 1.25, 2.69, -6.41, -1, 0, 0, 0, 0.05, 1, 274.8 },
		{ 9.1, -24.4, -71.5, -7.2, 8, 30, 0, -11.3, 45.4, 83.2, 65.3, -61.5, 0, 10.7, 0, 6, -69.7, 59, 63.8, 0, -5, -68.9, 5.1, 0, -6.64, 1.25, 2.64, -6.08, 1.25, 2.6, -7.28, 1.25, 2.63, -6.53, -1, 0, 0, 0, 0.03, 1, 275.7 },
		{ 9.3, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -6.6, 1.25, 2.64, -6.17, 1.25, 2.6, -7.37, 1.25, 2.63, -6.62, -1, 0, 0, 0, 0.03, 1, 275.6 },
		{ 9.5, -26.3, -67.3, -6.7, 8, 30, 0, -14.4, 49.8, 87.2, 67.7, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -6.6, 1.25, 2.64, -6.17, 1.25, 2.6, -7.37, 1.25, 2.63, -6.62, -1, 0, 0, 0, 0.03, 1, 273 },
		{ 9.6, -28.9, -60.8, -5.2, 8, 30, 0, -11, 56, 89.6, 73.3, -55.6, 0.2, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, -6.6, 1.25, 2.63, -6.51, 1.25, 2.59, -7.71, 1.25, 2.61, -6.96, -1, 0, 0, 0, 0.03, 1, 270 },
		{ 9.8, -27.7, -61.8, -5.7, 8.8, 29, 0, -18.4, 55.9, 94.4, 70.2, -58.6, 0, 12.6, 0, 6, -70.2, 57.6, 63, 0, -5, -65.3, 2.3, 0, -6.6, 1.24, 2.68, -6.37, 1.22, 2.58, -7.57, 1.23, 2.64, -6.82, -1, 0, 0.01, 0.01, 0.08, 1, 270 },
		{ 9.9, -26.6, -59.3, -5.2, 10.8, 26.3, 0, -29.4, 61, 106, 67.1, -60.5, 0, 11.2, 0, 6, -66.4, 55.3, 60.2, 0, -5, -61.4, 1.2, 0, -6.6, 1.2, 2.79, -6.37, 1.15, 2.55, -7.54, 1.18, 2.7, -6.81, -1, 0.01, 0.04, 0.04, 0.2, 0.98, 270 },
		{ 10, -25.9, -54.8, -3.8, 13.2, 22.4, 0, -37.7, 70.2, 119.8, 63.8, -60.2, 0, 8.8, 0, 6, -60.6, 51.8, 56.1, 0, -5, -55.3, -0.8, 0, -6.6, 1.15, 2.96, -6.53, 1.04, 2.48, -7.62, 1.11, 2.78, -6.94, -1, 0.04, 0.09, 0.1, 0.41, 0.91, 270 },
		{ 10.1, -25.5, -50.6, -2.2, 15.2, 18, 0, -26.4, 72.6, 126.9, 59.9, -58.1, 0, 5.7, 0, 6, -53.3, 47.6, 50.9, 0, -5, -47.4, -3.5, 0, -6.6, 1.1, 3.16, -6.84, 0.91, 2.38, -7.73, 1.02, 2.87, -7.17, -0.99, 0.1, 0.12, 0.16, 0.65, 0.74, 270 },
		{ 10.2, -24.6, -47.6, -0.8, 16, 13.6, 0, 2.4, 69.4, 118.2, 56.8, -55.9, 0, 2, 0, 6, -44.8, 42.9, 45, 0, -5, -38, -7, 0, -6.6, 1.04, 3.33, -7.2, 0.79, 2.33, -7.81, 0.94, 2.95, -7.43, -0.98, 0.18, 0.11, 0.21, 0.83, 0.51, 270 },
		{ 10.3, -23.1, -45.2, 0.1, 16, 9.8, 0, 28.2, 66, 98.1, 55.3, -53.6, 0, -2.2, 0, 6, -35.9, 38, 38.6, 0, -5, -27.2, -11.3, 0, -6.6, 0.98, 3.44, -7.53, 0.69, 2.33, -7.89, 0.87, 3.03, -7.67, -0.97, 0.22, 0.07, 0.23, 0.93, 0.3, 270 },
		{ 10.4, -21.7, -43.6, 0.6, 16, 7, 0, 45.1, 63.8, 78.2, 55, -51.5, 0, 4.1, 0, 6, -38.3, 34.1, 43.5, 0, -5, -32.2, -11.3, 0, -6.45, 0.93, 3.51, -7.61, 0.64, 2.36, -7.81, 0.82, 3.08, -7.68, -0.97, 0.24, 0.04, 0.24, 0.96, 0.17, 270 },
		{ 10.5, -21, -43.2, 0.8, 16, 6, 0, 52.2, 63, 68, 54.9, -50.4, 0, 11.1, 0, 6, -42.2, 31.1, 50.1, 0, -5, -48.2, -1.9, 0, -6.29, 0.91, 3.53, -7.54, 0.62, 2.38, -7.68, 0.8, 3.1, -7.59, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 10.6, -20.8, -43.5, 0.8, 16, 6, 0, 52.9, 63, 66.7, 54.6, -50.2, 0, 18.1, 0, 6, -46, 27.9, 52.1, 0, -5, -61.6, 9.5, 0, -6.14, 0.91, 3.53, -7.38, 0.62, 2.38, -7.53, 0.8, 3.1, -7.44, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 10.7, -20.7, -43.5, 0.8, 16, 6, 0, 52.9, 63, 66.5, 54.6, -50.2, 0, 24, 0, 6, -47.5, 23.6, 48.2, 0, -5, -67.6, 19.5, 0, -5.99, 0.91, 3.53, -7.23, 0.62, 2.38, -7.38, 0.8, 3.1, -7.29, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 10.8, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 28.8, 0, 6, -47, 18.3, 40.8, 0, -5, -65.8, 25, 0, -5.83, 0.91, 3.53, -7.08, 0.62, 2.38, -7.23, 0.8, 3.1, -7.13, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 10.9, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 32.4, 0, 6, -44.4, 12.1, 33.7, 0, -5, -57.7, 24, 0, -5.68, 0.91, 3.53, -6.93, 0.62, 2.38, -7.07, 0.8, 3.1, -6.98, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 34.5, 0, 6, -39.4, 4.8, 30.2, 0, -5, -46.3, 16.1, 0, -5.53, 0.91, 3.53, -6.77, 0.62, 2.38, -6.92, 0.8, 3.1, -6.83, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11.1, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 41.6, 0, 6, -48.7, 7, 33.3, 0, -5, -42.9, 9.5, 0, -5.38, 0.91, 3.53, -6.62, 0.62, 2.38, -6.77, 0.8, 3.1, -6.68, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11.2, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 43.3, 0, 6, -64.1, 20.8, 34.9, 0, -5, -36.7, 1.9, 0, -5.22, 0.91, 3.53, -6.47, 0.62, 2.38, -6.62, 0.8, 3.1, -6.52, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11.3, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 33, 0, 6, -70.7, 37.7, 33.9, 0, -5, -26.3, -7.6, 0, -5.07, 0.91, 3.53, -6.31, 0.62, 2.38, -6.46, 0.8, 3.1, -6.37, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11.4, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 11.5, 0, 6, -60.2, 48.6, 24.9, 0, -5, -1.2, -23.8, 0, -4.92, 0.91, 3.53, -6.16, 0.62, 2.38, -6.31, 0.8, 3.1, -6.22, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11.5, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -19.3, 0, 6, -23.9, 43.2, 29, 0, -5, -1.2, -27.8, 0, -4.76, 0.91, 3.53, -6.01, 0.62, 2.38, -6.16, 0.8, 3.1, -6.06, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11.6, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -36.6, 0, 6, -1.2, 37.8, 32.8, 0, -5, -1.2, -31.6, 0, -4.61, 0.91, 3.53, -5.86, 0.62, 2.38, -6, 0.8, 3.1, -5.91, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11.8, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -32, 0, 6, -1.2, 33.2, 39.4, 0, -5, -1.2, -38.2, 0, -4.31, 0.91, 3.53, -5.55, 0.62, 2.38, -5.7, 0.8, 3.1, -5.61, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 11.9, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -28.3, 0, 6, -1.2, 29.5, 38.5, 0, -5, -1.2, -37.3, 0, -4.15, 0.91, 3.53, -5.4, 0.62, 2.38, -5.55, 0.8, 3.1, -5.45, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -24.3, 0, 6, -1.2, 25.5, 47.7, 0, -5, -28.6, -19.2, 0, -4, 0.91, 3.53, -5.25, 0.62, 2.38, -5.39, 0.8, 3.1, -5.3, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.1, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -7.8, 0, 6, -24.2, 32, 53.4, 0, -5, -56.2, 2.8, 0, -3.85, 0.91, 3.53, -5.09, 0.62, 2.38, -5.24, 0.8, 3.1, -5.15, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.2, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 2.8, 0, 6, -35.6, 32.7, 47.4, 0, -5, -64.6, 17.3, 0, -3.7, 0.91, 3.53, -4.94, 0.62, 2.38, -5.09, 0.8, 3.1, -5, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.3, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 11.1, 0, 6, -42.2, 31.1, 37.7, 0, -5, -61.1, 23.4, 0, -3.54, 0.91, 3.53, -4.79, 0.62, 2.38, -4.93, 0.8, 3.1, -4.84, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.4, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 18.1, 0, 6, -46, 27.9, 30.6, 0, -5, -50.3, 19.6, 0, -3.39, 0.91, 3.53, -4.63, 0.62, 2.38, -4.78, 0.8, 3.1, -4.69, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.5, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 26, 0, 6, -52.7, 26.7, 32.3, 0, -5, -44.5, 12.3, 0, -3.24, 0.91, 3.53, -4.48, 0.62, 2.38, -4.63, 0.8, 3.1, -4.54, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.6, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 29, 0, 6, -62.8, 33.7, 34.5, 0, -5, -39.6, 5.1, 0, -3.08, 0.91, 3.53, -4.33, 0.62, 2.38, -4.48, 0.8, 3.1, -4.38, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.7, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 22, 0, 6, -65.4, 43.5, 34.7, 0, -5, -31.2, -3.5, 0, -2.93, 0.91, 3.53, -4.18, 0.62, 2.38, -4.32, 0.8, 3.1, -4.23, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.8, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 6, 0, 6, -55.9, 49.8, 30.6, 0, -5, -15, -15.5, 0, -2.78, 0.91, 3.53, -4.02, 0.62, 2.38, -4.17, 0.8, 3.1, -4.08, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 12.9, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -18.2, 0, 6, -27, 45.2, 27.4, 0, -5, -1.2, -26.2, 0, -2.63, 0.91, 3.53, -3.87, 0.62, 2.38, -4.02, 0.8, 3.1, -3.93, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -36.7, 0, 6, -1.2, 37.9, 31.3, 0, -5, -1.2, -30.1, 0, -2.47, 0.91, 3.53, -3.72, 0.62, 2.38, -3.87, 0.8, 3.1, -3.77, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13.2, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -33.5, 0, 6, -1.2, 34.6, 38.4, 0, -5, -1.2, -37.2, 0, -2.17, 0.91, 3.53, -3.41, 0.62, 2.38, -3.56, 0.8, 3.1, -3.47, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13.3, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -29.8, 0, 6, -1.2, 31, 39.4, 0, -5, -1.2, -38.2, 0, -2.02, 0.91, 3.53, -3.26, 0.62, 2.38, -3.41, 0.8, 3.1, -3.32, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13.4, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -25.9, 0, 6, -1.2, 27.1, 35.8, 0, -5, -1.2, -34.7, 0, -1.86, 0.91, 3.53, -3.11, 0.62, 2.38, -3.25, 0.8, 3.1, -3.16, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13.5, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -13.6, 0, 6, -16.5, 30.1, 53.2, 0, -5, -48.3, -4.8, 0, -1.71, 0.91, 3.53, -2.96, 0.62, 2.38, -3.1, 0.8, 3.1, -3.01, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13.6, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -1, 0, 6, -31.8, 32.8, 50.6, 0, -5, -62.9, 12.4, 0, -1.56, 0.91, 3.53, -2.8, 0.62, 2.38, -2.95, 0.8, 3.1, -2.86, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13.7, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 8, 0, 6, -39.9, 31.9, 41.6, 0, -5, -63.6, 22.1, 0, -1.4, 0.91, 3.53, -2.65, 0.62, 2.38, -2.8, 0.8, 3.1, -2.71, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13.8, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 15.4, 0, 6, -44.7, 29.3, 32.9, 0, -5, -55.3, 22.4, 0, -1.25, 0.91, 3.53, -2.5, 0.62, 2.38, -2.64, 0.8, 3.1, -2.55, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 13.9, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 21.8, 0, 6, -47.2, 25.4, 31, 0, -5, -45.8, 14.9, 0, -1.1, 0.91, 3.53, -2.34, 0.62, 2.38, -2.49, 0.8, 3.1, -2.4, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 30.2, 0, 6, -59.5, 29.3, 33.8, 0, -5, -41.9, 8.1, 0, -0.95, 0.91, 3.53, -2.19, 0.62, 2.38, -2.34, 0.8, 3.1, -2.25, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14.1, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 30.9, 0, 6, -67.1, 36.2, 34.9, 0, -5, -35.1, 0.2, 0, -0.79, 0.91, 3.53, -2.04, 0.62, 2.38, -2.19, 0.8, 3.1, -2.09, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14.2, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 24.8, 0, 6, -68.3, 43.5, 33.2, 0, -5, -23.3, -9.9, 0, -0.64, 0.91, 3.53, -1.89, 0.62, 2.38, -2.03, 0.8, 3.1, -1.94, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14.3, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 14.1, 0, 6, -61.8, 47.6, 25.8, 0, -5, -1.2, -24.6, 0, -0.49, 0.91, 3.53, -1.73, 0.62, 2.38, -1.88, 0.8, 3.1, -1.79, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14.4, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, 2, 0, 6, -48.3, 46.3, 29.8, 0, -5, -1.2, -28.6, 0, -0.34, 0.91, 3.53, -1.58, 0.62, 2.38, -1.73, 0.8, 3.1, -1.64, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14.5, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -8.6, 0, 6, -30.7, 39.2, 33.5, 0, -5, -1.2, -32.3, 0, -0.18, 0.91, 3.53, -1.43, 0.62, 2.38, -1.58, 0.8, 3.1, -1.48, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14.6, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -10.5, 0, 6, -20.8, 31.3, 36.9, 0, -5, -1.2, -35.7, 0, -0.03, 0.91, 3.53, -1.27, 0.62, 2.38, -1.42, 0.8, 3.1, -1.33, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14.8, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -7.8, 0, 6, -24.2, 32, 37.5, 0, -5, -1.2, -36.3, 0, 0, 0.91, 3.53, -1.25, 0.62, 2.38, -1.39, 0.8, 3.1, -1.3, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 14.9, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -7.8, 0, 6, -24.2, 32, 46.9, 0, -5, -24.1, -22.8, 0, 0, 0.91, 3.53, -1.25, 0.62, 2.38, -1.39, 0.8, 3.1, -1.3, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 15, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -7.8, 0, 6, -24.2, 32, 49.4, 0, -5, -36.5, -12.9, 0, 0, 0.91, 3.53, -1.25, 0.62, 2.38, -1.39, 0.8, 3.1, -1.3, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 15.1, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -7.8, 0, 6, -24.2, 32, 43.5, 0, -5, -33.1, -10.4, 0, 0, 0.91, 3.53, -1.25, 0.62, 2.38, -1.39, 0.8, 3.1, -1.3, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 15.2, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -7.8, 0, 6, -24.2, 32, 27.5, 0, -5, -7.7, -19.8, 0, 0, 0.91, 3.53, -1.25, 0.62, 2.38, -1.39, 0.8, 3.1, -1.3, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 16.1, -20.7, -43.5, 0.8, 16, 6, 0, 53, 63, 66.5, 54.6, -50.2, 0, -7.8, 0, 6, -24.2, 32, 27.5, 0, -5, -7.7, -19.8, 0, 0, 0.91, 3.53, -1.25, 0.62, 2.38, -1.39, 0.8, 3.1, -1.3, -0.97, 0.24, 0.03, 0.25, 0.96, 0.12, 270 },
		{ 16.2, -20.9, -44, 0.7, 16, 6.7, 0, 49, 63.4, 71.9, 54.4, -50.7, 0, -6.6, 0, 6, -26.7, 33.2, 30.7, 0, -5, -13.5, -17.2, 0, 0, 0.92, 3.52, -1.19, 0.63, 2.37, -1.37, 0.81, 3.09, -1.26, -0.97, 0.24, 0.04, 0.24, 0.96, 0.15, 270 },
		{ 16.3, -21.6, -45.2, 0.3, 16, 8.5, 0, 38, 64.7, 85.8, 54.3, -52.1, 0, -3.8, 0, 6, -32.4, 36.2, 35.9, 0, -5, -22.7, -13.3, 0, 0, 0.95, 3.48, -1.04, 0.67, 2.35, -1.32, 0.85, 3.05, -1.15, -0.97, 0.23, 0.06, 0.24, 0.94, 0.24, 270 },
		{ 16.5, -24, -48.8, -0.9, 16, 14.4, 0, 0.2, 69.1, 117.6, 56.8, -55.3, 0.1, 2.8, 0, 6, -46.6, 43.8, 46.2, 0, -5, -40, -6.2, 0, 0, 1.05, 3.3, -0.55, 0.81, 2.33, -1.21, 0.96, 2.94, -0.8, -0.98, 0.17, 0.11, 0.2, 0.81, 0.56, 270 },
		{ 16.7, -26, -53.1, -3.4, 16, 21.6, 0, -34.2, 70.9, 121.5, 63.8, -58.5, 0.1, 8.3, 0, 6, -59.3, 51, 55.1, 0, -5, -53.9, -1.2, 0, 0, 1.14, 3, -0.04, 1.01, 2.45, -1.1, 1.09, 2.79, -0.44, -0.99, 0.05, 0.1, 0.11, 0.45, 0.88, 270 },
		{ 16.8, -26.9, -56.2, -4.7, 15.2, 24.8, 0, -32.6, 65.7, 112.3, 67.1, -59.5, 0.1, 10.3, 0, 6, -64.3, 54, 58.7, 0, -5, -59.2, 0.5, 0, 0, 1.18, 2.85, 0.12, 1.11, 2.52, -1.04, 1.15, 2.73, -0.32, -1, 0.02, 0.06, 0.06, 0.27, 0.96, 270 },
		{ 16.9, -27.6, -59.2, -5.5, 13.2, 27.5, 0, -24.1, 59.5, 101.8, 69.5, -58.9, 0.1, 11.9, 0, 6, -68.2, 56.3, 61.5, 0, -5, -63.2, 1.7, 0, 0, 1.22, 2.73, 0.18, 1.18, 2.57, -1.01, 1.2, 2.67, -0.27, -1, 0, 0.03, 0.03, 0.14, 0.99, 270 },
		{ 17.1, -28.8, -61.2, -5.4, 8.8, 30, 0, -12.1, 55.8, 90, 72.8, -56.2, 0.1, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, 0, 1.25, 2.63, 0.12, 1.25, 2.59, -1.08, 1.25, 2.62, -0.33, -1, 0, 0, 0, 0.03, 1, 270 },
		{ 17.2, -26.3, -67.3, -6.8, 8, 30, 0, -14.5, 49.8, 87.3, 67.8, -60.4, 0, 13.2, 0, 6, -71.6, 58.4, 64, 0, -5, -66.8, 2.8, 0, 0, 1.25, 2.64, 0.42, 1.25, 2.6, -0.78, 1.25, 2.63, -0.03, -1, 0, 0, 0, 0.03, 1, 0 },
	} },
	raft = { every = 4.4, tools = { "raft_pole" }, keys = {
		{ 0, -5.9, 3.9, 0, -2, 0, 0, 9.8, 43.4, 54.9, 61.7, -68.8, 41.5, -12.8, 0, 6, -14, 26.8, 29.9, 0, -5, -21.2, -8.7, 0, 0, 0.55, 2.44, -1.05, 0.25, 3.39, -1.11, 0.6, 2.27, -1.04, 0.95, 0.3, -0.02, -0.3, 0.95, -0.06 },
		{ 0.1, -6, 3.9, 0, -2, 1.4, 0, 10.1, 43.4, 54.2, 61.6, -68.8, 41.3, -12.8, 0, 6, -14, 26.8, 29.9, 0, -5, -21.2, -8.7, 0, 0, 0.55, 2.43, -1.05, 0.25, 3.38, -1.11, 0.61, 2.24, -1.04, 0.95, 0.3, -0.02, -0.3, 0.95, -0.06 },
		{ 0.2, -6.2, 4.1, -0.1, -2, 2.8, 0, 11.9, 43.2, 49.3, 61.4, -69.1, 39.3, -12.8, 0, 6, -14, 26.8, 29.9, 0, -5, -21.2, -8.7, 0, 0, 0.55, 2.39, -1.05, 0.26, 3.34, -1.11, 0.65, 2.06, -1.03, 0.96, 0.29, -0.02, -0.29, 0.95, -0.06 },
		{ 0.4, -6.6, 4.7, -0.4, -2, 5.4, 0, 19.5, 42.4, 31.3, 62.2, -69.6, 31.2, -12.8, 0, 6, -14, 26.8, 29.9, 0, -5, -21.2, -8.7, 0, 0, 0.55, 2.27, -1.05, 0.28, 3.23, -1.11, 0.76, 1.53, -1.01, 0.96, 0.27, -0.02, -0.27, 0.96, -0.06 },
		{ 0.5, -6.6, 4.7, -0.4, -2, 6.5, 0, 22.8, 42.3, 24.4, 63, -69.6, 28.2, -12.8, 0, 6, -14, 26.8, 29.9, 0, -5, -21.2, -8.7, 0, 0, 0.55, 2.25, -1.05, 0.28, 3.21, -1.1, 0.78, 1.43, -1, 0.96, 0.27, -0.02, -0.27, 0.96, -0.06 },
		{ 0.8, -8.1, 3, -0.7, -0.7, 9.1, 0, 27.6, 42.1, 18.9, 70.1, -66.1, 16.9, -7.6, 0, 6, -25.2, 32.8, 35.5, 0, -5, -31.5, -3.9, 0, -0.01, 0.55, 2.2, -1.08, 0.28, 3.15, -1.22, 0.78, 1.39, -0.96, 0.96, 0.26, -0.04, -0.27, 0.95, -0.14 },
		{ 1.3, -16, 1.4, -2.2, 5.3, 9.6, 0, 27.9, 40.3, 29.3, 81, -61.4, 5.4, 2.6, 0, 6, -51, 48.4, 50.6, 0, -5, -59.4, 8.7, 0, -0.06, 0.55, 1.99, -1.21, 0.28, 2.9, -1.51, 0.78, 1.21, -0.95, 0.96, 0.25, -0.08, -0.27, 0.91, -0.3 },
		{ 1.8, -27.6, 0, -5.4, 11.8, 5.4, 0, 43.6, 38.1, 12.5, 86.3, -56.2, 1, 7.4, 0, 6, -68.2, 60.8, 62.1, 0, -5, -79.7, 17.6, 0, -0.1, 0.55, 1.59, -1.35, 0.28, 2.44, -1.82, 0.78, 0.88, -0.95, 0.96, 0.23, -0.13, -0.27, 0.84, -0.47 },
		{ 2.2, -41.5, 4.3, -11.4, 14, 0, 0, 55.3, 33, 0.8, 89.1, -54.1, 0.3, 8.2, 0, 6, -73, 64.8, 65.7, 0, -5, -85.8, 20.1, 0, -0.12, 0.55, 1.17, -1.4, 0.28, 1.93, -1.99, 0.78, 0.52, -0.9, 0.96, 0.21, -0.16, -0.27, 0.76, -0.59 },
		{ 2.5, -38, 3.4, -10.1, 12.9, -4.2, 0, 53.6, 34.3, 0.2, 87.9, -54.7, 0.2, 7.9, 0, 6, -70.8, 62.9, 64, 0, -5, -83, 19, 0, -0.11, 0.55, 1.28, -1.38, 0.28, 2.06, -1.94, 0.77, 0.63, -0.91, 0.96, 0.22, -0.16, -0.27, 0.78, -0.56 },
		{ 2.7, -32.6, 1.7, -8.1, 11.3, -6.5, 0, 51, 36.4, 0.1, 86.3, -55, 0.2, 7.1, 0, 6, -67.1, 60, 61.4, 0, -5, -78.4, 17, 0, -0.1, 0.55, 1.46, -1.34, 0.28, 2.26, -1.87, 0.74, 0.88, -0.96, 0.96, 0.23, -0.15, -0.27, 0.8, -0.53 },
		{ 3.1, -18.3, -3.4, -3, 6.7, -9.6, 0, 46.5, 42.1, 1.5, 83.7, -54.1, 0.7, 4, 0, 6, -55.2, 51.3, 53.4, 0, -5, -64.3, 10.9, 0, -0.07, 0.55, 1.92, -1.24, 0.25, 2.77, -1.68, 0.62, 1.71, -1.13, 0.95, 0.27, -0.14, -0.3, 0.85, -0.44 },
		{ 3.2, -15.1, -3.7, -2, 5.5, -9.9, 0, 39.1, 42.8, 13.7, 83.4, -54.6, 1, 2.8, 0, 6, -51.5, 48.7, 51, 0, -5, -59.9, 9, 0, -0.06, 0.55, 2.03, -1.21, 0.25, 2.89, -1.61, 0.6, 1.87, -1.14, 0.95, 0.28, -0.13, -0.3, 0.86, -0.4 },
		{ 3.6, -9.3, 3.9, -0.4, 0.8, -9.1, 0, 12.4, 42.1, 52.8, 82.7, -63.6, 4.5, -3.9, 0, 6, -33.7, 37.6, 40.2, 0, -5, -40.4, 0.1, 0, -0.02, 0.55, 2.31, -1.11, 0.25, 3.23, -1.35, 0.6, 2.15, -1.07, 0.95, 0.29, -0.08, -0.3, 0.92, -0.24 },
		{ 4, -5.7, 5.1, 0.5, -1.8, -5.4, 0, 9.6, 42.7, 53.3, 69.7, -67.5, 26, -12, 0, 6, -15.8, 27.7, 30.7, 0, -5, -22.7, -8, 0, 0, 0.55, 2.42, -1.05, 0.25, 3.37, -1.16, 0.6, 2.25, -1.03, 0.95, 0.3, -0.04, -0.3, 0.95, -0.11 },
		{ 4.4, -5.9, 4, 0.1, -2, 0, 0, 9.8, 43.4, 54.8, 61.9, -68.8, 41.1, -12.8, 0, 6, -14, 26.8, 29.9, 0, -5, -21.2, -8.7, 0, 0, 0.55, 2.44, -1.05, 0.25, 3.39, -1.11, 0.6, 2.27, -1.04, 0.95, 0.3, -0.02, -0.3, 0.95, -0.06 },
	} },
	cook = { every = 9.6, tools = { "camp_bowl", "camp_ladle" }, keys = {
		{ 0, -11.3, -2.1, 1.9, -14, -8, 0, 29.3, 30.5, 85, 46.9, -13.6, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.85, 3.2, -1.42, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.88, 2.69, -1.77, 1, 0.04, 0.03, -0.05, 0.83, 0.56 },
		{ 0.2, -12.1, -1.8, 1.3, -14, -8, 0, 21.7, 35.4, 96.2, 47.1, -13.8, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.81, 3.2, -1.33, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.81, 2.75, -1.58, 1, 0.01, 0, -0.01, 0.88, 0.48 },
		{ 0.4, -11.9, -2.5, 0.9, -14, -8, 0, 22.1, 41.4, 95.6, 46.4, -13.1, 0.5, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.71, 3.2, -1.3, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.65, 2.76, -1.52, 0.99, -0.1, -0.05, 0.12, 0.89, 0.45 },
		{ 0.6, -10.8, -4.1, 0.9, -14, -8, 0, 31, 43.4, 82.3, 45.1, -11.7, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.61, 3.2, -1.35, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.49, 2.71, -1.63, 0.98, -0.19, -0.11, 0.22, 0.85, 0.49 },
		{ 0.8, -9.3, -5.5, 1.4, -14, -8, 0, 42.3, 41.2, 64, 44.1, -10.5, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.59, 3.2, -1.45, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.43, 2.65, -1.84, 0.97, -0.18, -0.13, 0.23, 0.79, 0.57 },
		{ 1, -8.5, -5.7, 2, -14, -8, 0, 49.3, 36.7, 51.7, 44, -10.4, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.66, 3.2, -1.52, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.54, 2.61, -2.01, 0.99, -0.12, -0.1, 0.15, 0.76, 0.63 },
		{ 1.2, -8.8, -4.9, 2.4, -14, -8, 0, 46.7, 32.1, 55.9, 44.6, -11.2, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.76, 3.2, -1.53, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.73, 2.61, -2.03, 1, -0.03, -0.03, 0.04, 0.76, 0.64 },
		{ 1.3, -9.3, -4.2, 2.3, -12.1, -4.5, 0, 41.8, 30.6, 64.1, 45.2, -11.8, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.81, 3.2, -1.51, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.81, 2.63, -1.97, 1, 0, 0, -0.01, 0.78, 0.63 },
		{ 1.5, -10.9, -2.5, 1.9, -2.3, 14, 0, 30.1, 30.6, 83.4, 46.5, -13.2, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.85, 3.2, -1.42, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.88, 2.69, -1.77, 1, 0.04, 0.03, -0.05, 0.83, 0.56 },
		{ 1.6, -11.6, -2, 1.6, 2.1, 22.5, 0, 25.1, 32.5, 91.2, 46.9, -13.6, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.84, 3.2, -1.37, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.86, 2.72, -1.66, 1, 0.04, 0.02, -0.04, 0.85, 0.52 },
		{ 1.8, -12.2, -2, 1.1, 4, 26, 0, 20.6, 38.7, 97.7, 46.9, -13.6, 0.5, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.76, 3.2, -1.31, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.74, 2.76, -1.53, 1, -0.04, -0.02, 0.05, 0.89, 0.46 },
		{ 2, -11.4, -3.3, 0.8, 4, 26, 0, 25.8, 43, 90.1, 45.8, -12.4, 0.5, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.66, 3.2, -1.32, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.56, 2.74, -1.56, 0.98, -0.15, -0.08, 0.17, 0.87, 0.46 },
		{ 2.2, -10, -4.9, 1.1, 4, 26, 0, 36.7, 42.8, 73.1, 44.5, -11, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.59, 3.2, -1.4, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.44, 2.68, -1.73, 0.97, -0.2, -0.13, 0.23, 0.82, 0.53 },
		{ 2.4, -8.8, -5.7, 1.7, 4, 26, 0, 46.7, 39.1, 56.3, 43.9, -10.3, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.61, 3.2, -1.49, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.47, 2.62, -1.94, 0.98, -0.16, -0.12, 0.2, 0.77, 0.6 },
		{ 2.6, -8.5, -5.5, 2.2, 4, 26, 0, 49.4, 34.3, 51.4, 44.2, -10.7, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.71, 3.2, -1.54, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.63, 2.61, -2.04, 1, -0.08, -0.06, 0.1, 0.76, 0.64 },
		{ 2.8, -9.3, -4.2, 2.3, 4, 26, 0, 41.8, 30.6, 64.1, 45.2, -11.8, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.81, 3.2, -1.51, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.81, 2.63, -1.97, 1, 0, 0, -0.01, 0.78, 0.63 },
		{ 3, -10.9, -2.5, 1.9, 2.1, 22.5, 0, 30.1, 30.6, 83.4, 46.5, -13.2, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.85, 3.2, -1.42, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.88, 2.69, -1.77, 1, 0.04, 0.03, -0.05, 0.83, 0.56 },
		{ 3.2, -12.1, -1.8, 1.3, -7.7, 4, 0, 21.7, 35.4, 96.2, 47, -13.8, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.81, 3.2, -1.33, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.81, 2.75, -1.58, 1, 0.01, 0, -0.01, 0.88, 0.48 },
		{ 3.3, -12.2, -2, 1.1, -12.1, -4.5, 0, 20.6, 38.7, 97.7, 46.9, -13.6, 0.5, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.76, 3.2, -1.31, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.74, 2.76, -1.53, 1, -0.04, -0.02, 0.05, 0.89, 0.46 },
		{ 3.5, -11.4, -3.3, 0.8, -14, -8, 0, 25.8, 43, 90.1, 45.8, -12.4, 0.5, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.66, 3.2, -1.32, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.56, 2.74, -1.56, 0.98, -0.15, -0.08, 0.17, 0.87, 0.46 },
		{ 3.7, -10, -4.9, 1.1, -14, -8, 0, 36.7, 42.8, 73.1, 44.5, -11, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.59, 3.2, -1.4, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.44, 2.68, -1.73, 0.97, -0.2, -0.13, 0.23, 0.82, 0.53 },
		{ 3.9, -8.8, -5.7, 1.7, -14, -8, 0, 46.7, 39.1, 56.3, 43.9, -10.3, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.61, 3.2, -1.49, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.47, 2.62, -1.94, 0.98, -0.16, -0.12, 0.2, 0.77, 0.6 },
		{ 4.1, -8.5, -5.5, 2.2, -14, -8, 0, 49.4, 34.3, 51.5, 44.2, -10.7, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.71, 3.2, -1.54, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.63, 2.61, -2.04, 1, -0.08, -0.06, 0.1, 0.76, 0.64 },
		{ 4.3, -9.3, -4.2, 2.3, -14, -8, 0, 41.8, 30.6, 64.1, 45.2, -11.8, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.81, 3.2, -1.51, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.81, 2.63, -1.97, 1, 0, 0, -0.01, 0.78, 0.63 },
		{ 4.5, -10.9, -2.5, 1.9, -14, -8, 0, 30.1, 30.6, 83.4, 46.5, -13.2, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.85, 3.2, -1.42, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.88, 2.69, -1.77, 1, 0.04, 0.03, -0.05, 0.83, 0.56 },
		{ 4.7, -12.1, -1.8, 1.3, -14, -8, 0, 21.7, 35.4, 96.2, 47, -13.8, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.81, 3.2, -1.33, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.81, 2.75, -1.58, 1, 0.01, 0, -0.01, 0.88, 0.48 },
		{ 4.9, -11.9, -2.5, 0.9, -14, -8, 0, 22.1, 41.4, 95.6, 46.4, -13.1, 0.5, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.71, 3.2, -1.3, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.65, 2.76, -1.52, 0.99, -0.1, -0.05, 0.12, 0.89, 0.45 },
		{ 5.1, -10.8, -4.1, 0.9, -14, -8, 0, 31, 43.4, 82.3, 45.1, -11.7, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.61, 3.2, -1.35, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.49, 2.71, -1.63, 0.98, -0.19, -0.11, 0.22, 0.85, 0.49 },
		{ 5.3, -9.3, -5.5, 1.4, -14, -8, 0, 42.3, 41.2, 64, 44.1, -10.5, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.59, 3.2, -1.45, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.43, 2.65, -1.84, 0.97, -0.18, -0.13, 0.23, 0.79, 0.57 },
		{ 5.5, -8.5, -5.7, 2, -14, -8, 0, 49.3, 36.7, 51.7, 44, -10.4, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.66, 3.2, -1.52, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.54, 2.61, -2.01, 0.99, -0.12, -0.1, 0.15, 0.76, 0.63 },
		{ 5.7, -8.8, -4.9, 2.4, -14, -8, 0, 46.7, 32.1, 55.9, 44.6, -11.2, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.76, 3.2, -1.53, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.73, 2.61, -2.03, 1, -0.03, -0.03, 0.04, 0.76, 0.64 },
		{ 5.9, -10.1, -3.3, 2.2, -14, -8, 0, 36, 29.9, 73.9, 45.9, -12.6, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.84, 3.2, -1.47, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.87, 2.66, -1.87, 1, 0.03, 0.02, -0.04, 0.8, 0.6 },
		{ 6, -10.9, -2.5, 1.9, -14, -8, 0, 30.1, 30.6, 83.4, 46.5, -13.2, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.85, 3.2, -1.42, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.88, 2.69, -1.77, 1, 0.04, 0.03, -0.05, 0.83, 0.56 },
		{ 6.1, -11.6, -1.9, 1.7, -13.4, -5.8, 0, 25.8, 33.1, 90.6, 47, -13.7, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.82, 3.21, -1.38, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.84, 2.72, -1.68, 1, 0.02, 0.02, -0.03, 0.85, 0.53 },
		{ 6.2, -11.8, -1.7, 1.7, -12, -1, 0, 25.8, 36.2, 95, 47.2, -13.9, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.77, 3.27, -1.36, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.75, 2.81, -1.65, 1, -0.02, -0.01, 0.03, 0.84, 0.54 },
		{ 6.4, -11.5, -1.7, 2.1, -10, 6, 0, 35, 39.2, 104.9, 47.3, -14, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.74, 3.57, -1.33, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.7, 3.22, -1.63, 1, -0.08, -0.06, 0.1, 0.76, 0.64 },
		{ 6.5, -11.2, -1.3, 1.9, -10, 6, 0, 38.3, 40.1, 108, 47.5, -14.3, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.75, 3.66, -1.31, -1.17, 2.31, -1.33, -1.05, 2.63, -1.75, 1, 0, 0, 0, 1, 0, 0.7, 3.35, -1.59, 0.99, -0.09, -0.08, 0.12, 0.74, 0.67 },
		{ 6.7, -9.9, 0.4, 1.2, -10, 6, 0, 40.3, 41.2, 108.1, 48.7, -15.6, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.72, 3.71, -1.29, -1.17, 2.39, -1.33, -1.05, 2.71, -1.75, 1, 0, 0, 0, 1, 0, 0.66, 3.46, -1.53, 0.98, -0.13, -0.12, 0.17, 0.72, 0.67 },
		{ 6.9, -9, 1.5, 0.9, -10, 6, 0, 46, 49.4, 105, 49.6, -16.4, 0.7, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.55, 3.8, -1.26, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.48, 3.71, -1.34, 0.86, -0.37, -0.34, 0.5, 0.63, 0.59 },
		{ 7, -9.1, 1.5, 0.9, -10, 6, 0, 50, 54.1, 102, 49.6, -16.4, 0.7, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.45, 3.85, -1.24, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.37, 3.79, -1.3, 0.73, -0.51, -0.47, 0.69, 0.53, 0.49 },
		{ 7.1, -9.1, 1.5, 0.9, -10, 6, 0, 53.3, 57.4, 99, 49.7, -16.4, 0.7, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.38, 3.88, -1.23, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.26, 3.82, -1.28, 0.59, -0.6, -0.54, 0.81, 0.44, 0.4 },
		{ 7.2, -9.1, 1.5, 0.8, -10, 6, 0, 54.8, 58.7, 97.5, 49.6, -16.4, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.35, 3.9, -1.22, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.21, 3.83, -1.28, 0.53, -0.69, -0.49, 0.84, 0.4, 0.36 },
		{ 7.3, -9, 1.5, 0.8, -10, 6, 0, 54.8, 58.7, 97.4, 49.6, -16.4, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.35, 3.9, -1.22, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.21, 3.83, -1.28, 0.43, -0.9, 0, 0.84, 0.4, 0.36 },
		{ 7.4, -9, 1.5, 0.8, -10, 6, 0, 54.8, 58.7, 97.4, 49.6, -16.4, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.35, 3.9, -1.22, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.21, 3.83, -1.28, 0.19, -0.85, 0.5, 0.84, 0.4, 0.36 },
		{ 7.5, -9, 1.5, 0.8, -10, 6, 0, 54.8, 58.7, 97.4, 49.6, -16.4, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.35, 3.9, -1.22, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.21, 3.83, -1.28, 0.14, -0.8, 0.58, 0.84, 0.4, 0.36 },
		{ 7.7, -9, 1.5, 0.8, -10, 6, 0, 54.8, 58.7, 97.4, 49.6, -16.4, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.35, 3.9, -1.22, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.2, 3.83, -1.28, 0.14, -0.8, 0.59, 0.84, 0.41, 0.36 },
		{ 7.8, -9, 1.5, 0.8, -10, 6, 0, 54.8, 58.7, 97.4, 49.6, -16.4, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.35, 3.9, -1.22, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.2, 3.83, -1.28, 0.31, -0.9, 0.31, 0.84, 0.41, 0.36 },
		{ 7.9, -9, 1.5, 0.8, -10, 6, 0, 54.8, 58.7, 97.4, 49.6, -16.4, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.35, 3.9, -1.22, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.2, 3.83, -1.28, 0.52, -0.81, -0.26, 0.84, 0.41, 0.36 },
		{ 8, -9, 1.4, 0.8, -10, 6, 0, 53.8, 57.5, 98.6, 49.6, -16.3, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.38, 3.89, -1.23, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.26, 3.82, -1.29, 0.6, -0.6, -0.53, 0.8, 0.45, 0.4 },
		{ 8.1, -9, 1.4, 0.7, -10, 6, 0, 51.1, 54.3, 101.4, 49.5, -16.3, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.45, 3.86, -1.24, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.37, 3.79, -1.3, 0.73, -0.51, -0.46, 0.68, 0.54, 0.49 },
		{ 8.3, -9, 1.4, 0.7, -10, 6, 0, 44.9, 44.8, 106.2, 49.5, -16.3, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.65, 3.79, -1.28, -1.17, 2.44, -1.33, -1.05, 2.76, -1.75, 1, 0, 0, 0, 1, 0, 0.57, 3.63, -1.43, 0.95, -0.23, -0.21, 0.31, 0.69, 0.65 },
		{ 8.4, -9.3, 1.1, 0.9, -10, 6, 0, 43, 41, 107.3, 49.3, -16.1, 0.6, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.72, 3.76, -1.29, -1.17, 2.42, -1.33, -1.05, 2.75, -1.75, 1, 0, 0, 0, 1, 0, 0.66, 3.52, -1.52, 0.98, -0.13, -0.12, 0.17, 0.71, 0.68 },
		{ 8.6, -10.7, -0.5, 1.6, -10, 6, 0, 40.8, 39.9, 107.8, 48.1, -14.9, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.75, 3.71, -1.31, -1.17, 2.35, -1.33, -1.05, 2.67, -1.75, 1, 0, 0, 0, 1, 0, 0.7, 3.42, -1.57, 0.99, -0.08, -0.08, 0.11, 0.73, 0.67 },
		{ 8.8, -11.6, -1.5, 2, -10, 6, 0, 32.6, 37.7, 101, 47.4, -14.1, 0.2, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.74, 3.48, -1.36, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.72, 3.12, -1.63, 1, -0.05, -0.03, 0.06, 0.79, 0.61 },
		{ 9, -11.7, -1.4, 2, -10, 6, 0, 29.3, 35.3, 88.7, 47.4, -14.2, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.74, 3.24, -1.41, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.74, 2.79, -1.7, 1, 0, 0, 0, 0.84, 0.54 },
		{ 9.1, -11.6, -1.5, 2, -10.3, 5, 0, 29, 34.7, 86.1, 47.4, -14.1, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.75, 3.2, -1.42, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.75, 2.74, -1.7, 1, 0.01, 0, -0.01, 0.85, 0.53 },
		{ 9.3, -11.8, -1.8, 1.6, -12, -1, 0, 25.2, 36.7, 91.4, 47.1, -13.7, 0.3, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.75, 3.2, -1.36, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.74, 2.75, -1.62, 1, -0.02, -0.01, 0.02, 0.87, 0.49 },
		{ 9.5, -11.4, -3.2, 0.9, -13.7, -7, 0, 26.2, 42.4, 89.6, 45.9, -12.5, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.66, 3.2, -1.32, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.58, 2.74, -1.57, 0.99, -0.14, -0.08, 0.16, 0.87, 0.47 },
		{ 9.6, -11.4, -2.1, 1.9, -14, -8, 0, 29.2, 30.6, 85.5, 46.8, -13.6, 0.4, 7.6, 0, 3, -27, 19.4, 21.4, 0, -3, -26.3, 4.9, 0, 0, 0.85, 3.2, -1.42, -1.17, 2.3, -1.33, -1.05, 2.62, -1.75, 1, 0, 0, 0, 1, 0, 0.88, 2.69, -1.77, 1, 0.04, 0.03, -0.05, 0.83, 0.56 },
	} },
	stamp = { every = 6.4, tools = { "mark_hammer" }, free = "L", keys = {
		{ 0, -1, 22.3, 0.1, 2, 0, 0, -36.4, 76.7, 13.1, -20, 0, 28, -3.9, 0, 4, -14.7, 18.6, 18.6, 0, -4, -1.2, -17.4, 0, 0, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 0.1, -0.9, 22, 0.5, 2, 0, 0, -40.6, 76.7, 20.6, -20, 0, 28, -3.7, 0, 4, -14.9, 18.6, 18.7, 0, -4, -1.2, -17.4, 0, 0, 1.62, 2.33, -0.99, 0, 0, 0, 1.62, 2.33, -0.99, 0.99, -0.11, 0, 0.11, 0.94, -0.31 },
		{ 0.2, -0.7, 21.2, 0.6, 2, 0, 0, -51.7, 76.8, 39.6, -20, 0, 28, -3.1, 0, 4, -15.5, 18.7, 18.9, 0, -4, -1.2, -17.6, 0, 0.01, 1.61, 2.4, -0.96, 0, 0, 0, 1.61, 2.4, -0.96, 0.99, -0.13, 0, 0.13, 0.97, -0.21 },
		{ 0.4, 0.2, 19.1, 4.7, 2, 0, 0, -61.6, 76.9, 56.5, -20, 0, 28, -1.6, 0, 4, -17.2, 18.9, 19.4, 0, -4, -1.2, -18.2, 0, 0.03, 1.59, 2.64, -0.87, 0, 0, 0, 1.59, 2.64, -0.87, 0.98, -0.19, 0, 0.19, 0.97, 0.15 },
		{ 0.6, 1.2, 17.3, 11.2, 2, 0, 0, -63.9, 77.1, 59.7, -20, 0, 28, -0.2, 0, 4, -18.7, 18.9, 20, 0, -4, -1.2, -18.8, 0, 0.05, 1.56, 2.89, -0.78, 0, 0, 0, 1.56, 2.89, -0.78, 0.96, -0.26, 0, 0.22, 0.82, 0.53 },
		{ 0.8, 1.8, 16.5, 15.1, 2, 0, 0, -65.2, 77.2, 60.2, -20, 0, 28, 0.7, 0, 4, -19.6, 18.9, 20.4, 0, -4, -1.2, -19.2, 0, 0.06, 1.55, 3.04, -0.72, 0, 0, 0, 1.55, 3.04, -0.72, 0.95, -0.31, 0, 0.23, 0.69, 0.68 },
		{ 1.1, 1.9, 14.9, 16.5, 2, 0, 0, -65.8, 77.1, 61.3, -20, 0, 28, 0.7, 0, 4, -19.6, 18.9, 20.4, 0, -4, -1.2, -19.2, 0, 0.06, 1.55, 3.09, -0.67, 0, 0, 0, 1.55, 3.09, -0.67, 0.94, -0.34, 0, 0.22, 0.62, 0.75 },
		{ 1.2, 1.2, 15.6, 17.2, 2.5, -3.1, 0, -66.8, 76.3, 69.6, -20, 0, 28, -1.1, 0, 4, -19.7, 20.9, 18.8, 0, -4, -1.2, -17.6, 0, 0, 1.44, 3.08, -0.74, 0, 0, 0, 1.44, 3.08, -0.74, 0.95, -0.31, 0, 0.21, 0.66, 0.72 },
		{ 1.3, -1.5, 4.4, 0.1, 3.5, -10, 0, -29.1, 30.7, 119.3, -20, 0, 28, -6.6, 0, 4, -17.3, 23.9, 25.8, 0, -4, -21.4, -4.4, 0, -0.12, 1.1, 3.03, -0.94, 0, 0, 0, 1.1, 3.03, -0.94, 0.97, -0.23, 0, 0.18, 0.77, 0.61 },
		{ 1.4, -3.2, 16.6, 0, 4.5, -16.9, 0, -18.5, 51.5, 106.5, -20, 0, 28, -15.4, 0, 4, -8.5, 23.9, 29.2, 0, -4, -35, 5.8, 0, -0.24, 0.54, 2.88, -1.27, 0, 0, 0, 0.54, 2.88, -1.27, 0.99, -0.12, 0, 0.11, 0.92, 0.37 },
		{ 1.5, -4.5, 37, -1, 5, -20, 0, 39.7, 37.5, 19.4, -20, 0, 28, -21.1, 0, 4, -1.2, 22.3, 29.5, 0, -4, -39.2, 9.7, 0, -0.3, -0.25, 2.5, -1.74, 0, 0, 0, -0.25, 2.5, -1.74, 1, 0, 0, 0, 1, 0 },
		{ 1.8, -4.5, 35.6, -0.9, 5, -20, 0, 50.8, 38.2, 0.3, -20, 0, 28, -21.1, 0, 4, -1.2, 22.3, 29.5, 0, -4, -39.2, 9.7, 0, -0.3, -0.25, 2.5, -1.74, 0, 0, 0, -0.25, 2.5, -1.74, 1, 0, 0, 0, 1, 0 },
		{ 1.9, -4.4, 33.5, -0.7, 5, -20, 0, 50.3, 41, 0.2, -20, 0, 28, -21.1, 0, 4, -1.2, 22.3, 29.5, 0, -4, -39.2, 9.7, 0, -0.3, -0.23, 2.5, -1.69, 0, 0, 0, -0.23, 2.5, -1.69, 1, 0, 0, 0, 1, 0.01 },
		{ 2.1, -3.9, 20.5, 0, 5, -20, 0, 47.2, 57.2, 0.4, -20, 0, 28, -21.1, 0, 4, -1.2, 22.3, 29.5, 0, -4, -39.2, 9.7, 0, -0.3, -0.12, 2.48, -1.41, 0, 0, 0, -0.12, 2.48, -1.41, 1, 0, 0, 0, 1, 0.05 },
		{ 2.3, -4.1, 20.6, 0.1, 4.3, -19.6, 0, 7.3, 75.8, 55, -20, 0, 28, -22, 0, 4, -1.2, 23.2, 29, 0, -4, -40, 11, 0, -0.33, 0.01, 2.46, -1.09, 0, 0, 0, 0.01, 2.46, -1.09, 1, 0, 0, 0, 0.99, 0.1 },
		{ 2.4, -4.3, 14.3, 0.2, 2.5, -18.6, 0, 6.9, 84.1, 54.4, -20, 0, 28, -24, 0, 4, -1.2, 25.3, 27.4, 0, -4, -41.5, 14.1, 0, -0.4, 0.04, 2.45, -1, 0, 0, 0, 0.04, 2.45, -1, 1, 0, 0, 0, 0.99, 0.12 },
		{ 2.5, -4.8, 8.8, 0.1, 0.5, -17.4, 0, 6.7, 88.9, 54.2, -20, 0, 28, -26.4, 0, 4, -1.2, 27.6, 25, 0, -4, -42.5, 17.5, 0, -0.48, 0.08, 2.45, -0.99, 0, 0, 0, 0.08, 2.45, -0.99, 1, 0, 0, 0, 0.99, 0.11 },
		{ 2.6, -5.2, -4.5, 0, -1.3, -16.4, 0, 0.4, 90.3, 59.3, -20, 0, 28, -28.3, 0, 4, -1.2, 29.5, 22.7, 0, -4, -42.8, 20.1, 0, -0.55, 0.26, 2.43, -0.99, 0, 0, 0, 0.26, 2.43, -0.99, 1, -0.01, 0, 0.01, 1, 0.06 },
		{ 2.7, -5.6, -13.4, 0.3, -2, -16, 0, -11.4, 84, 67.7, -20, 0, 28, -29.1, 0, 4, -1.2, 30.3, 21.6, 0, -4, -42.7, 21.1, 0, -0.58, 0.57, 2.4, -0.99, 0, 0, 0, 0.57, 2.4, -0.99, 1, -0.03, 0, 0.03, 1, -0.03 },
		{ 2.9, -5.9, 0, 0.3, -11.5, -16, 0, -42.9, 58.2, 76.2, -20, 0, 28, -29.1, 0, 4, -1.2, 30.3, 21.6, 0, -4, -42.7, 21.1, 0, -0.58, 1.27, 2.33, -1, 0, 0, 0, 1.27, 2.33, -1, 1, -0.08, 0, 0.08, 0.97, -0.24 },
		{ 3, -6, 19.8, 0.1, -12.8, -16, 0, -52, 18.8, 69.7, -20, 0, 28, -29.1, 0, 4, -1.2, 30.3, 21.6, 0, -4, -42.7, 21.1, 0, -0.58, 1.52, 2.31, -1, 0, 0, 0, 1.52, 2.31, -1, 1, -0.1, 0, 0.09, 0.94, -0.32 },
		{ 3.1, -6, 22.1, 0, -9.1, -16, 0, -54.8, 25, 62.1, -20, 0, 28, -29.1, 0, 4, -1.2, 30.3, 21.6, 0, -4, -42.7, 21.1, 0, -0.58, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 3.2, -6, 22, 0, -2, -16, 0, -54.6, 25.3, 61.8, -20, 0, 28, -29.1, 0, 4, -1.2, 30.3, 21.6, 0, -4, -42.7, 21.1, 0, -0.58, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 3.3, -6, 22, 0, -2, -16, 0, -54.5, 25.3, 61.8, -20, 0, 28, -29.1, 0, 4, -1.2, 30.3, 21.6, 0, -4, -42.7, 21.1, 0, -0.58, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 3.5, -6, 22, 0, -8.6, -16, 0, -54.5, 25.3, 61.8, -20, 0, 28, -29.1, 0, 4, -1.2, 30.3, 21.6, 0, -4, -42.7, 21.1, 0, -0.58, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 3.6, -5.7, 21.3, 0, -6.1, -15.6, 0, -54.4, 30.5, 61.6, -20, 0, 28, -27.9, 0, 4, -1.2, 29.1, 22.9, 0, -4, -42.2, 19.4, 0, -0.54, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 3.7, -4.8, 19.4, 0, 0, -14.3, 0, -54.3, 45.1, 59.5, -20, 0, 28, -24.9, 0, 4, -1.2, 26.2, 25.3, 0, -4, -40, 14.7, 0, -0.43, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 3.8, -3.8, 16.3, -0.1, 1.6, -12.3, 0, -53.6, 65.8, 52.9, -20, 0, 28, -21, 0, 4, -1.2, 22.2, 26.9, 0, -4, -34.8, 7.8, 0, -0.3, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 4, -2, 19.6, -0.2, 2.9, -6.3, 0, -47.9, 75.9, 35.5, -20, 0, 28, -7.1, 0, 4, -14.6, 21.7, 22.2, 0, -4, -13.2, -9, 0, -0.1, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 4.1, -1.5, 21, -0.2, 2.5, -3.1, 0, -44.5, 76.3, 28.3, -20, 0, 28, -5.3, 0, 4, -15, 20.3, 17.3, 0, -4, -1.2, -16, 0, -0.05, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 4.4, -1, 22.3, -0.1, 2, 3.1, 0, -38, 76.7, 15.7, -20, 0, 28, -3.9, 0, 4, -14.7, 18.6, 18.6, 0, -4, -1.2, -17.4, 0, 0, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 4.7, -1, 22.3, 0, 2, 26.9, 0, -36.8, 76.7, 13.7, -20, 0, 28, -3.9, 0, 4, -14.7, 18.6, 18.6, 0, -4, -1.2, -17.4, 0, 0, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 4.9, -1, 22.3, 0.1, 2, 30, 0, -36.6, 76.7, 13.3, -20, 0, 28, -3.9, 0, 4, -14.7, 18.6, 18.6, 0, -4, -1.2, -17.4, 0, 0, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 5.8, -1, 22.3, 0.1, 2, 27.8, 0, -36.4, 76.7, 13.1, -20, 0, 28, -3.9, 0, 4, -14.7, 18.6, 18.6, 0, -4, -1.2, -17.4, 0, 0, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 6.2, -1, 22.3, 0.1, 2, 2.2, 0, -36.4, 76.7, 13.1, -20, 0, 28, -3.9, 0, 4, -14.7, 18.6, 18.6, 0, -4, -1.2, -17.4, 0, 0, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
		{ 6.4, -1, 22.3, 0.1, 2, 0, 0, -36.4, 76.7, 13.1, -20, 0, 28, -3.9, 0, 4, -14.7, 18.6, 18.6, 0, -4, -1.2, -17.4, 0, 0, 1.62, 2.3, -1, 0, 0, 0, 1.62, 2.3, -1, 0.99, -0.1, 0, 0.1, 0.93, -0.34 },
	} },
}
for _, name in ipairs({ "LifeCraftTwo", "LifeCraftThree", "LifeCraftFour" }) do
	for act, work in pairs((require :: any)(script.Parent:WaitForChild(name))) do
		craft[act] = work
	end
end
return craft
]=] },
	{ where = "shared", name = "LifeHands", known = { 115868936, 545910971 }, fresh = true, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: work whose tool has its own path (LifeCraft): the tool goes where the work needs it, and both arms are closed round it on a
--   body of any size, so no hand ever slips off a saw or a pole.
-- Dependencies: ReplicatedStorage.WeaponAnims (joints and their signs).
-- Public API: clock(act, since, left?) -> seconds in the round, which round, whether at work: only whole rounds, so nobody walks off in the middle of one;
--   an act with waits = { at, long = { seconds, .. } } stays at that moment a little longer, another time each round;
--   at(act, t) -> Moment (shared table: read it at once); reach(model, pose, drop, root, spot, moment, w): turns the arms of the pose
--   to the grips; place(part, model, spot, at): a prop where the work has it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any

local M = {}

export type Moment = { go: Vector3, R: Vector3?, L: Vector3?, tools: { CFrame }, turned: number }

local function uneven(act: any, since: number, left: number?): (number, number, boolean)
	local waits = act.waits.long
	local span = #waits * act.every
	for _, wait in ipairs(waits) do
		span += wait
	end
	local n = math.floor(since / span) * #waits
	local rest = since % span
	for i, wait in ipairs(waits) do
		local long = act.every + wait
		if rest < long or i == #waits then
			if left and long - rest > left then
				return 0, n, false
			end
			return if rest > act.waits.at then math.max(act.waits.at, rest - wait) else rest, n, true
		end
		rest -= long
		n += 1
	end
	return 0, n, false
end

function M.clock(act: any, since: number, left: number?): (number, number, boolean)
	if act.waits then
		return uneven(act, since, left)
	end
	local rounds = math.min(if left then math.floor((since + left) / act.every) else math.huge, act.rounds or math.huge)
	local n = math.floor(since / act.every)
	if n >= rounds then
		return 0, rounds, false -- the time that is left is too short for another one: they stand ready
	end
	return since - n * act.every, n, true
end

local moment: Moment = { go = Vector3.zero, R = nil, L = nil, tools = {}, turned = 0 }
function M.at(act: any, t: number): Moment
	local keys = act.keys
	local lo, hi = 1, #keys - 1
	while lo < hi do -- the last key that is not after t
		local mid = math.ceil((lo + hi) / 2)
		if keys[mid].at <= t then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a, b = keys[lo], keys[lo + 1]
	local u = math.clamp((t - a.at) / (b.at - a.at), 0, 1)
	moment.go = a.go:Lerp(b.go, u)
	moment.R = a.R and a.R:Lerp(b.R, u)
	moment.L = a.L and a.L:Lerp(b.L, u)
	for i, cf in ipairs(a.tools) do
		moment.tools[i] = cf:Lerp(b.tools[i], u)
	end
	moment.turned = a.turned + (b.turned - a.turned) * u
	return moment
end

type Pivots = { inParent: CFrame, inPart: CFrame }
local function pivots(model: Model, key: string): (Pivots?, Instance?)
	local name = Anims.Joints[key]
	local part = model:FindFirstChild(name[1])
	local joint = part and part:FindFirstChild(name[2]) :: any
	if not joint then
		return nil, nil
	end
	if joint:IsA("Motor6D") then
		return { inParent = joint.C0, inPart = joint.C1 }, joint
	elseif joint.Attachment0 and joint.Attachment1 then
		return { inParent = joint.Attachment0.CFrame, inPart = joint.Attachment1.CFrame }, joint
	end
	return nil, nil
end

local function angle(y: number, z: number): number -- in the arm's own plane: 0 hangs down, positive reaches forward
	return math.atan2(-z, -y)
end

local function arm(model: Model, pose: any, side: string, torso: CFrame, target: Vector3, w: number)
	local shoulder, elbow, wrist = pivots(model, side .. "S"), pivots(model, side .. "E"), pivots(model, side .. "W")
	if not (shoulder and elbow and wrist) then
		return
	end
	local upper = elbow.inParent.Position - shoulder.inPart.Position
	local lower = wrist.inParent.Position - wrist.inPart.Position - elbow.inPart.Position -- to the middle of the hand
	local to = torso:PointToObjectSpace(target) - shoulder.inParent.Position
	local out = upper.X + lower.X
	local base = pose[side .. "S"] or { 0, 0, 0 }
	local depth = math.sqrt(math.max(to.X * to.X + to.Z * to.Z - out * out, 0))
	if base[1] >= -5 then
		depth = -depth -- in front of the shoulder, unless the work swings the arm back
	end
	local l1, l2 = math.sqrt(upper.Y * upper.Y + upper.Z * upper.Z), math.sqrt(lower.Y * lower.Y + lower.Z * lower.Z)
	local d = math.clamp(math.sqrt(to.Y * to.Y + depth * depth), math.abs(l1 - l2) + 0.05, l1 + l2 - 0.01)
	local along = angle(to.Y, depth)
	local first = along - math.acos(math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1))
	local second = along + math.acos(math.clamp((l2 * l2 + d * d - l1 * l1) / (2 * l2 * d), -1, 1))
	local lift = first - angle(upper.Y, upper.Z)
	local bend = second - angle(lower.Y, lower.Z) - lift
	local turn = math.deg(math.atan2(to.X, to.Z) - math.atan2(out, depth))
	turn = (turn + 180) % 360 - 180
	local e = pose[side .. "E"] or { 0, 0, 0 }
	pose[side .. "S"] = { base[1] + (math.deg(lift) - base[1]) * w, base[2] + (turn - base[2]) * w, base[3] * (1 - w) }
	pose[side .. "E"] = { e[1] + (math.deg(bend) - e[1]) * w, e[2] * (1 - w), e[3] * (1 - w) }
end

local function moved(pivot: Pivots, joint: Instance, angles: { number }?): CFrame
	return pivot.inParent * (if angles then Anims.toJoint(joint, angles) else CFrame.identity) * pivot.inPart:Inverse()
end

function M.reach(model: Model, pose: any, drop: number, root: CFrame, spot: CFrame, now: Moment, w: number)
	local hips, hipsJoint = pivots(model, "R")
	local waist, waistJoint = pivots(model, "W")
	if not (hips and waist and hipsJoint and waistJoint) then
		return
	end
	local torso = root * CFrame.new(0, -drop, 0) * moved(hips, hipsJoint, pose.R) * moved(waist, waistJoint, pose.W)
	if now.R then
		arm(model, pose, "R", torso, spot * now.R, w)
	end
	if now.L then
		arm(model, pose, "L", torso, spot * now.L, w)
	end
end

function M.place(part: BasePart, spot: CFrame, at: CFrame)
	local weld = part:FindFirstChildOfClass("Weld")
	local on = weld and weld.Part0
	if weld and on then
		weld.C0 = on.CFrame:ToObjectSpace(spot * at)
	end
end

return M
]=] },
	{ where = "shared", name = "LifeWork", known = { 320834738 }, fresh = true, awake = [=[
]=], asleep = [=[
]=],
		text = [=[
--!strict
-- Purpose: the things that move because somebody works on them, on this client: a trunk rolled to the river and the next one that slides in, a
--   log that loses its bark, a raft poled down the river and back, the mark struck into a log's end, saw dust, steam. All of it follows from
--   the clock of the one who does it (LifePath), so every player sees the same.
-- Dependencies: LifeActs, LifeHands, LifeFx, LifeProps, LifeData (towns.<town>.work = who does what), LifeMaps (towns.<town>.work = where), LoreUiConfig beside it.
--   The map tags its movable models LifeWork, attribute LifeId; without them only the people move.
--   stay = { act, by, at }: things of that act which stand at the spot `at` all day and move only while somebody is at them (LifeActs stays).
-- Public API: town(id): a town whose life has begun; ride(id, w) -> w: where somebody is who works on the raft; step(dt, eye, now, whereIs).

local CollectionService = game:GetService("CollectionService")

local Acts = require(script.Parent:WaitForChild("LifeActs")) :: any
local Data = require(script.Parent:WaitForChild("LifeData")) :: any
local Hands = require(script.Parent:WaitForChild("LifeHands")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local Fx = require(script.Parent:WaitForChild("LifeFx")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local WORK = CFG.Work

local M = {}

type Way = { points: { Vector3 }, at: { number }, length: number }
type Piece = { model: Model, home: CFrame, parts: { BasePart }, shown: boolean, twin: Piece? }
type Site = { work: any, roll: Way?, feed: Vector3?, raft: Way?, middle: Vector3, trunk: { [number]: number }, marks: { [string]: BasePart }, bare: { BasePart }, strips: { BasePart }, dust: number, steam: number, stay: { BasePart }, stand: CFrame? }
local sites: { Site } = {}
local pieces: { [string]: Piece } = {}

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function way(points: { { number } }?): Way?
	if not points or #points < 2 then
		return nil
	end
	local out: Way = { points = {}, at = { 0 }, length = 0 }
	for i, p in ipairs(points) do
		table.insert(out.points, Vector3.new(p[1], p[2], p[3]))
		if i > 1 then
			out.length += (out.points[i] - out.points[i - 1]).Magnitude
			out.at[i] = out.length
		end
	end
	return out
end

local function along(w: Way, d: number): Vector3
	d = math.clamp(d, 0, w.length)
	for i = 2, #w.points do
		if d <= w.at[i] then
			return w.points[i - 1]:Lerp(w.points[i], (d - w.at[i - 1]) / math.max(w.at[i] - w.at[i - 1], 1e-3))
		end
	end
	return w.points[#w.points]
end

local function frameOf(w: any): CFrame
	local p = Vector3.new(w.x, w.y, w.z)
	return CFrame.lookAt(p, p + Vector3.new(w.dx, 0, w.dz))
end

---------------------------------------------------------------------------------------------------------------------
-- The map's models
---------------------------------------------------------------------------------------------------------------------
local function pieceOf(model: Model): Piece
	local parts = {}
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			table.insert(parts, p)
		end
	end
	return { model = model, home = model:GetPivot(), parts = parts, shown = true, twin = nil }
end

local function add(inst: Instance)
	local id = inst:GetAttribute("LifeId")
	if inst:IsA("Model") and type(id) == "string" and not inst:GetAttribute("Twin") then
		pieces[id] = pieceOf(inst)
	end
end

local function drop(inst: Instance)
	local id = inst:GetAttribute("LifeId")
	local p = type(id) == "string" and pieces[id]
	if p and p.model == inst then
		if p.twin then
			p.twin.model:Destroy()
		end
		pieces[id :: string] = nil
	end
end

local function show(p: Piece, on: boolean, clear: number?)
	if on ~= p.shown or clear then
		p.shown = on
		for _, part in ipairs(p.parts) do
			part.LocalTransparencyModifier = if on then clear or 0 else 1
		end
	end
end

-- Two trunks take turns: while one rolls into the river the next one is on its way.
local function twinOf(p: Piece): Piece
	local twin = p.twin
	if not twin then
		local copy = p.model:Clone()
		copy:SetAttribute("Twin", true)
		copy.Parent = p.model.Parent
		twin = pieceOf(copy)
		twin.home = p.home
		p.twin = twin
	end
	return twin
end

-- A small thing of our own, not in anybody's hand: it moves by CFrame (loose props of LifeFx).
local function lay(part: BasePart, on: boolean, cf: CFrame?, clear: number?)
	part.Transparency = if on then clear or 0 else 1
	if on and cf then
		part.CFrame = cf
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The trunk: three heaves with the hook pole, then its own weight takes it down the skids into the water.
---------------------------------------------------------------------------------------------------------------------
local function trunkAt(site: Site, p: Piece, act: any, tau: number): (CFrame?, number)
	local road, feed, c = site.roll :: Way, site.feed :: Vector3, WORK.Trunk
	if tau < -c.Arrives then
		return nil, 0
	end
	if tau < 0 then
		return p.home.Rotation + feed:Lerp(road.points[1], ease((tau + c.Arrives) / (c.Arrives - 0.6))), 0
	end
	local free = tau - c.Free
	local s = math.rad(Hands.at(act, math.min(tau, act.every)).turned) * c.Radius
	s += if free > 0 then 0.5 * c.Pull * free * free else 0
	local ahead = (road.points[2] - road.points[1]) * Vector3.new(1, 0, 1)
	local axis = Vector3.yAxis:Cross(ahead.Unit)
	local rotation = CFrame.fromAxisAngle(axis, math.min(s, road.length) / c.Radius) * p.home.Rotation
	if s < road.length then
		return rotation + along(road, s), 0
	end
	-- in the water: it dips, comes up and goes with the river
	local wet = tau - c.Free - math.sqrt(2 * (road.length - (s - 0.5 * c.Pull * free * free)) / c.Pull)
	if wet > c.Drifts then
		return nil, 0
	end
	local river = site.raft and (site.raft.points[2] - site.raft.points[1]).Unit or ahead.Unit
	local dip = -0.5 * ease(wet / 0.4) - 0.5 * math.exp(-wet * 1.5) * math.sin(wet * 5)
	return rotation + road.points[#road.points] + Vector3.new(0, dip, 0) + (ahead.Unit * 3 + river * WORK.Raft.Speed * wet) * ease(wet / 2), math.clamp(wet - c.Drifts + 2, 0, 2) / 2
end

local function trunk(site: Site, w: any)
	local p = pieces[site.work.trunk.model]
	if not (p and site.roll and site.feed) then
		return
	end
	local act = Acts[site.work.trunk.act]
	local n, t = 0, 0
	if w and not w.moving and w.act == site.work.trunk.act then
		t, n = Hands.clock(act, w.since or 0, w.left)
	end
	for i, body in ipairs({ p, twinOf(p) }) do
		local tau: number
		if n % 2 == i - 1 then
			tau = t
		elseif t - act.every > -WORK.Trunk.Arrives then
			tau = t - act.every
		else
			tau = if n > 0 then t + act.every else -math.huge
		end
		local cf, clear = trunkAt(site, p, act, tau)
		if cf then
			body.model:PivotTo(cf)
			show(body, true, clear)
			local last = site.trunk[i] or tau
			local low = cf.Position.Y < (site.roll :: Way).points[#site.roll.points].Y + 0.05
			if low and last < 0 then
				Fx.burst("splash", CFrame.new(cf.Position) * CFrame.new(0, 0.8, 0))
			end
			site.trunk[i] = if low then 1 else -1
		else
			show(body, false)
			site.trunk[i] = -1
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The log that is peeled: bare wood grows by what every push lifts; after six strips the barker turns the log towards himself.
---------------------------------------------------------------------------------------------------------------------
local function peel(site: Site, w: any)
	local c = WORK.Peel
	local at = w and not w.moving and w.act == site.work.peel.act
	if not at then
		for _, list in ipairs({ site.bare, site.strips }) do
			for _, part in ipairs(list) do
				part.Transparency = 1
			end
		end
		return
	end
	local act = Acts[w.act]
	local t, n, busy = Hands.clock(act, w.since or 0, w.left)
	local turned = Hands.at(act, t).turned
	local middle = frameOf(w) * CFrame.new(c.Log[1], c.Log[2], c.Log[3])
	local p = pieces[site.work.peel.model]
	if p then
		local axis = frameOf(w).RightVector
		p.model:PivotTo(CFrame.fromAxisAngle(axis, math.rad(turned + n * c.Turn)) * p.home.Rotation + p.home.Position)
	end
	if #site.bare == 0 then
		for _ = 1, 12 do
			table.insert(site.bare, Fx.plain("PeeledWood", Vector3.new(1, 0.05, c.Radius * 0.36), WORK.PaleWood))
		end
		for _ = 1, 2 do
			local strip = Fx.loose("bark_strip")
			if strip then
				table.insert(site.strips, strip)
			end
		end
	end
	for g = 0, 1 do -- this round's strips, and those of the round before, on their way under the log
		for k = 0, 5 do
			local second = k > 2
			local u = (t - (if second then c.Bench else 0) - k % 3 * c.Push) / c.Push
			local long = if g == 1 then c.Reach elseif busy then c.Reach * ease(u / 0.55) else 0
			local angle = c.Angles[k % 3 + 1] + turned + g * c.Turn
			local on = long > 0.02 and angle < 178 and (g == 0 or n > 0)
			local x = c.Edge + (if second then c.Step else 0) + 0.05 - long
			local part = site.bare[g * 6 + k + 1]
			if on then
				part.Size = Vector3.new(long, part.Size.Y, part.Size.Z)
			end
			lay(part, on, middle * CFrame.Angles(math.rad(angle), 0, 0) * CFrame.new(x + long / 2, c.Radius, 0))
			local strip = g == 0 and u > 0 and u < 1.95 and site.strips[k % 2 + 1]
			if strip and on then
				local fall = math.max(0, u - 0.6) * c.Push
				local size = long / c.Reach
				local down = middle * CFrame.Angles(math.rad(angle), 0, 0) * CFrame.new(x, c.Radius + 0.02, 0)
				local floor = middle.Position.Y - c.Log[2] + 0.3
				local y = math.max(down.Position.Y - 11 * fall * fall, math.min(floor, down.Position.Y))
				down = down.Rotation * CFrame.Angles(0, 0, -math.min(fall * 1.5, 1.2)) + Vector3.new(down.Position.X, y, down.Position.Z) - middle.LookVector * math.min(fall * 1.6, 1.2)
				strip.Size = Fx.sizeOf("bark_strip") * size
				lay(strip, true, down * Fx.seat("bark_strip", size), math.clamp((u - 1.7) * 4, 0, 1))
			end
		end
	end
	for i, strip in ipairs(site.strips) do -- done with it, and the next push has not begun
		local live = false
		for k = i - 1, 5, 2 do
			local u = (t - (if k > 2 then c.Bench else 0) - k % 3 * c.Push) / c.Push
			live = live or busy and u > 0 and u < 1.95
		end
		if not live then
			strip.Transparency = 1
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The raft: down the river and back along the same way, as often as the time allows; its raftsman walks to the other end in between.
---------------------------------------------------------------------------------------------------------------------
local function raftFrame(road: Way, d: number): CFrame -- on its way, looking down the river
	local c = WORK.Raft
	local from, to = along(road, math.max(d - c.Bend, 0)), along(road, math.min(d + c.Bend, road.length))
	local p = along(road, d)
	return CFrame.lookAt(p, p + (to - from) * Vector3.new(1, 0, 1))
end

type Trip = { d: number, side: number, walk: number?, poles: number?, left: number, aboard: number, ashore: boolean? }
-- since and left = seconds since he came to the landing and until he goes; reach = studs from there to his place on the raft.
local function trip(road: Way, since: number, left: number, reach: number): Trip
	local c = WORK.Raft
	local board, leg, rest = reach / c.Walk, road.length / c.Speed, c.Rest
	local round = 2 * (leg + rest)
	local rounds = math.floor((since + left - 2 * board) / round)
	local t = since - board
	if t < 0 or rounds < 1 then
		return { d = 0, side = 1, left = 0, aboard = if rounds < 1 then 0 else since / board }
	end
	if t >= rounds * round then
		return { d = 0, side = 1, left = 0, aboard = math.clamp(1 - (t - rounds * round) / board, 0, 1), ashore = true }
	end
	t %= round
	if t < leg then
		return { d = t * c.Speed, side = 1, poles = t, left = leg - t, aboard = 1 }
	elseif t < leg + rest then
		return { d = road.length, side = 1, walk = (t - leg) / rest, left = 0, aboard = 1 }
	elseif t < 2 * leg + rest then
		local b = t - leg - rest
		return { d = road.length - b * c.Speed, side = -1, poles = b, left = leg - b, aboard = 1 }
	end
	return { d = 0, side = -1, walk = (t - 2 * leg - rest) / rest, left = 0, aboard = 1 }
end

local function place(road: Way, d: number, side: number): Vector3
	local c = WORK.Raft
	return (raftFrame(road, d) * CFrame.new(c.Stand[1] * side, c.Stand[2], c.Stand[3] * side)).Position
end

local function tripOf(site: Site, w: any): Trip
	local road = site.raft :: Way
	local reach = (place(road, 0, 1) - Vector3.new(w.x, w.y, w.z)).Magnitude
	return trip(road, w.since or 0, w.left or 0, reach)
end

function M.ride(id: string, w: any): any
	for _, site in ipairs(sites) do
		local def = site.work.raft
		if def and def.by == id and not w.moving and w.act == def.act then
			if not (site.raft and pieces[def.model]) then
				w.act = "fold" -- no raft: he waits for it
				return w
			end
			local road, one = site.raft :: Way, tripOf(site, w)
			local base = raftFrame(road, one.d)
			local at, dir = place(road, one.d, one.side), base.LookVector * one.side
			local act, moving = if one.poles then w.act else "fold", false
			if one.aboard < 1 then
				local shore = Vector3.new(w.x, w.y, w.z)
				moving = one.aboard > 0
				dir = if moving then ((at - shore) * Vector3.new(1, 0, 1)).Unit * (if one.ashore then -1 else 1) else Vector3.new(w.dx, 0, w.dz)
				at = shore:Lerp(at, one.aboard)
			elseif one.walk then
				local other = place(road, one.d, -one.side)
				local across = (other - at) * Vector3.new(1, 0, 1)
				local u = math.clamp(one.walk * WORK.Raft.Rest * WORK.Raft.Walk / across.Magnitude, 0, 1)
				moving = u < 1
				dir = if moving then across.Unit else base.LookVector * -one.side
				at = at:Lerp(other, u)
			end
			w.x, w.y, w.z, w.dx, w.dz = at.X, at.Y, at.Z, dir.X, dir.Z
			w.moving, w.speed, w.act = moving, if moving then WORK.Raft.Walk else 0, if moving then "walk" else act
			w.since, w.left = one.poles or 0, one.left
			return w
		end
	end
	return w
end

local function raft(site: Site, w: any, now: number)
	local p = pieces[site.work.raft.model]
	local road = site.raft
	if not (p and road and w) then
		return
	end
	local d = if not w.moving and w.act == site.work.raft.act then tripOf(site, w).d else 0
	local start = raftFrame(road, 0)
	local rock = CFrame.Angles(0.004 * math.sin(now * 0.9), 0, 0.006 * math.sin(now * 1.3))
	p.model:PivotTo(raftFrame(road, d) * rock * start:ToObjectSpace(p.home).Rotation + Vector3.new(0, p.home.Y - road.points[1].Y, 0))
end

---------------------------------------------------------------------------------------------------------------------
-- Small signs of work
---------------------------------------------------------------------------------------------------------------------
local function mark(site: Site, w: any)
	local c = WORK.Mark
	if w and not w.moving and w.act == site.work.mark.act and (w.since or 0) >= c.Hit and not site.marks[w.spot] then
		local at = frameOf(w) * CFrame.new(c.At[1], c.At[2], c.At[3] + 0.02) * CFrame.Angles(0, math.pi, 0)
		local part = Fx.loose("log_mark")
		if part then
			part.CFrame = at * Fx.seat("log_mark", 1)
			site.marks[w.spot] = part
			if w.since < c.Hit + 0.5 then
				Fx.burst("dust", at)
			end
		end
	end
end

local function saw(site: Site, w: any, now: number)
	local act = w and not w.moving and w.act == site.work.saw.act and Acts[w.act]
	if act then
		local t = now % act.every
		local stroke = math.floor(t / WORK.Saw.Stroke)
		if stroke ~= site.dust and t < WORK.Saw.Stops then
			Fx.burst("dust", frameOf(w) * CFrame.new(0, WORK.Saw.At[1], -WORK.Saw.At[2] + (if stroke % 2 == 0 then 1.3 else -1.3)))
		end
		site.dust = stroke
	end
end

-- The pot hangs over its fire all day, whether somebody stirs it or not.
local function hangPot(at: any)
	local pot = Fx.loose("cook_pot")
	if pot then
		local p = WORK.Pot
		pot.CFrame = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, math.rad(at.yaw or 0), 0) * CFrame.new(p[1], p[2], p[3]) * Fx.seat("cook_pot", 1)
	end
end

local function steam(site: Site, w: any, now: number)
	if w and not w.moving and w.act == site.work.steam.act and now >= site.steam then
		site.steam = now + WORK.SteamSeconds
		local p = WORK.Pot
		Fx.burst("steam", frameOf(w) * CFrame.new(p[1], p[2] + 0.3, p[3]) * CFrame.Angles(math.pi / 2, 0, 0))
	end
end

-- What belongs to somebody's work and still never leaves its place: the hourglass in its post.
local function stay(site: Site, w: any)
	local def, stand = site.work.stay, site.stand
	if not stand then
		return
	end
	local act = Acts[def.act]
	local first = #act.keys[1].tools - act.stays
	if #site.stay == 0 then
		for i = 1, act.stays do
			local part = Fx.loose(act.stood[i])
			if part then
				part:SetAttribute("Slot", first + i)
				table.insert(site.stay, part)
			end
		end
	end
	local t = if w and not w.moving and w.act == def.act then (Hands.clock(act, w.since or 0, w.left)) else 0
	local tools = Hands.at(act, t).tools
	for _, part in ipairs(site.stay) do
		part.CFrame = stand * tools[part:GetAttribute("Slot")] * Fx.seat(part.Name, 1)
	end
end

function M.town(id: string)
	local work, map = Data.towns[id].work, Maps[id].work
	if not work then
		return
	end
	if #sites == 0 then
		for _, inst in ipairs(CollectionService:GetTagged("LifeWork")) do
			add(inst)
		end
		CollectionService:GetInstanceAddedSignal("LifeWork"):Connect(add)
		CollectionService:GetInstanceRemovedSignal("LifeWork"):Connect(drop)
	end
	local one, stand = Maps[id].spots[1], nil :: CFrame?
	for _, spot in ipairs(Maps[id].spots) do
		if work.steam and spot.id == work.steam.at then
			hangPot(spot)
		elseif work.stay and spot.id == work.stay.at then
			stand = CFrame.new(spot.x, spot.y, spot.z) * CFrame.Angles(0, math.rad(spot.yaw or 0), 0)
		end
	end
	local feed = map and map.feed
	table.insert(sites, { work = work, roll = map and way(map.roll), feed = feed and Vector3.new(feed[1], feed[2], feed[3]), raft = map and way(map.raft),
		middle = Vector3.new(one.x, one.y, one.z), trunk = {}, marks = {}, bare = {}, strips = {}, dust = -1, steam = 0, stay = {}, stand = stand })
end

local KINDS: { [string]: (Site, any, number) -> () } = { trunk = trunk, peel = peel, raft = raft, mark = mark, saw = saw, steam = steam, stay = stay }
local coarse = 0
function M.step(dt: number, eye: Vector3, now: number, whereIs: (string) -> any)
	coarse += dt
	local often = coarse >= CFG.FarSeconds
	if often then
		coarse = 0
	end
	for _, site in ipairs(sites) do
		local d = (site.middle - eye).Magnitude
		if d > WORK.Range or d > CFG.Range * 1.5 and not often then
			continue
		end
		local work = site.work
		for kind, does in pairs(KINDS) do
			if work[kind] then
				does(site, whereIs(work[kind].by), now)
			end
		end
	end
end

return M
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
	if not found and s.fresh and WHERE[s.where] then
		table.insert(plan, { s, s.text })
	elseif not found or not table.find(s.known, number(found.Source)) then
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
		if typeof(p[1]) == "table" then -- a module this place has never had
			local new = Instance.new("ModuleScript")
			new.Name, new.Parent = p[1].name, WHERE[p[1].where]
			p[1] = new
		end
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
local out = game:GetService("ServerStorage"):FindFirstChild("TownPeopleReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "TownPeopleReport", table.concat(report, "\n"), game:GetService("ServerStorage")
print("[ElysiumLore] the timber crew and Astorre's square:\n" .. out.Value)
