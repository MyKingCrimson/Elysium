--!strict
-- Purpose: how a body crouches, sits on the ground, lies, crawls, carries and is carried: a drop of the hips and turns of the joints over whatever CombatClient shows. Plain stand-ins, each until the drawn pose of that stance is there (Drawn).
-- Dependencies: BodyConfig, WeaponAnims (toJoint); character attributes Stance (StanceService) and Hands ("ladle", "bowl": CookService).
-- Public API: sink(char, dt, pace) -> studs the hips go down; apply(char, key, joint, result) -> CFrame; stir(char) (one round of the ladle), stirred(char) -> radians, 0 to 1.
--   Drawn[stance] = true: whoever draws that stance (CombatClient with LowStances) says so once, and this module leaves the body alone in it, except for the arms at the pot; low(char) -> 0 to 1: how far the crouch is there, for opts.low of Locomotion and LowStances.crouch.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local N = (require(script.Parent:WaitForChild("BodyConfig")) :: any).Stance
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any

type Angles = { [string]: { number } }
type Body = { stance: string, w: number, low: number, sunk: number, stride: number, goes: number, hands: string?, h: number, holds: string }

local P = {}
P.Drawn = {} :: { [string]: boolean }
local bodies: { [Model]: Body } = setmetatable({}, { __mode = "k" }) :: any

-- degrees; the same axes as the clips. Hips 0.42 over the ground, knees up, feet flat, the arms round the knees
local SIT: Angles = {
	R = { 0, 0, 0 }, W = { -14, 0, 0 }, N = { 10, 0, 0 },
	RH = { 135, 0, 7 }, LH = { 135, 0, -7 }, RK = { -99, 0, 0 }, LK = { -99, 0, 0 }, RA = { -36, 0, 0 }, LA = { -36, 0, 0 },
	RS = { 62, 0, -6 }, LS = { 62, 0, 6 }, RE = { 34, 0, 0 }, LE = { 34, 0, 0 },
}
-- at the pot: the right hand leads a ladle round (Mid, and how far it goes with the cosine and the sine of the round); in both hands a bowl before the chest
local AT_FIRE: { [string]: Angles } = {
	ladle = { W = { -20, 0, 0 }, N = { 4, 0, 0 }, RS = { 100, 39, -29 }, RE = { 73, 0, 0 } },
	bowl = { W = { -10, 0, 0 }, N = { -6, 0, 0 }, RS = { 25, 47, -21 }, RE = { 116, 0, 0 }, LS = { 25, -47, 21 }, LE = { 116, 0, 0 } },
}
local ROUND: { [string]: { { number } } } = { RS = { { -1.4, -2.5, 2.6 }, { -7.4, 6.3, -6 } }, RE = { { 9.5, 0, 0 }, { 18, 0, 0 } } }
local STIR, HANDS = 1.1, 0.35 -- seconds for one round; seconds until the hands are there
local stirs: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
-- flat on the front, the chin up, the arms folded under it
local LIE: Angles = {
	R = { -86, 0, 0 }, W = { 4, 0, 0 }, N = { 52, 0, 0 },
	RH = { -4, 0, 8 }, LH = { -4, 0, -8 }, RK = { -6, 0, 0 }, LK = { -6, 0, 0 }, RA = { -50, 0, 0 }, LA = { -50, 0, 0 },
	RS = { 128, 0, -16 }, LS = { 128, 0, 16 }, RE = { 70, 0, 0 }, LE = { 70, 0, 0 },
}
-- over somebody's shoulders, face down: bent in the middle, arms and legs hang
local CARRIED: Angles = {
	R = { 0, 0, 0 }, W = { -34, 0, 0 }, N = { -24, 0, 0 },
	RH = { 52, 0, 4 }, LH = { 46, 0, -4 }, RK = { -22, 0, 0 }, LK = { -14, 0, 0 }, RA = { -24, 0, 0 }, LA = { -24, 0, 0 },
	RS = { 104, 0, -6 }, LS = { 96, 0, 6 }, RE = { 12, 0, 0 }, LE = { 18, 0, 0 },
}
-- the one who carries: both hands up at the load, a little bent; the legs walk
local CARRY: Angles = { W = { -8, 0, 0 }, N = { -6, 0, 0 }, RS = { 118, 0, 34 }, LS = { 118, 0, -34 }, RE = { 78, 0, 0 }, LE = { 78, 0, 0 } }
local BENT: Angles = { W = { -20, 0, 0 }, N = { 16, 0, 0 } } -- added to the crouch; the feet are found by the movement layer
-- on hands and knees; side: the limb's own half of the stride
local crawl: Angles = {}
local function crawling(stride: number): Angles
	local function set(key: string, x: number, z: number)
		local a = crawl[key]
		if not a then
			a = { 0, 0, 0 }
			crawl[key] = a
		end
		a[1], a[3] = x, z
	end
	local s = math.sin(stride)
	set("R", -72, 0) set("W", -6, 3 * s) set("N", 46, 0)
	set("RH", 72 + 20 * s, 4) set("LH", 72 - 20 * s, -4)
	set("RK", -88 - 8 * s, 0) set("LK", -88 + 8 * s, 0)
	set("RA", -24, 0) set("LA", -24, 0)
	set("RS", 82 - 22 * s, 6) set("LS", 82 + 22 * s, -6)
	set("RE", 16, 0) set("LE", 16, 0)
	return crawl
end

-- pace: studs a second over the ground
function P.sink(char: Model, dt: number, pace: number): number
	local b = bodies[char]
	local stance = char:GetAttribute("Stance") :: string?
	if not b then
		if not stance then return 0 end
		b = { stance = stance, w = 0, low = 0, sunk = 0, stride = 0, goes = 0, hands = nil, h = 0, holds = "bowl" }
		bodies[char] = b
	end
	local mine = if stance and P.Drawn[stance] then nil else stance -- the stance this module has to draw
	if mine then b.stance = mine end
	b.low += ((stance == "crouch" and 1 or 0) - b.low) * (1 - math.exp(-dt * N.Crouch.rate))
	b.goes = b.stance == "crawl" and math.clamp(pace / N.Crawl.speed, 0, 1.3) or 0
	b.stride = (b.stride + dt * 5 * b.goes) % (2 * math.pi)
	local ease = 1 - math.exp(-dt * 3 / N.Ease)
	b.hands = char:GetAttribute("Hands") :: string?
	if b.hands and b.h < 0.05 then b.holds = b.hands end
	b.h += ((b.hands == b.holds and stance == "sit" and 1 or 0) - b.h) * (1 - math.exp(-dt * 3 / HANDS)) -- from the ladle to the bowl by way of the knees
	b.w += ((mine and 1 or 0) - b.w) * ease
	-- somebody down already kneels: the clip has let the hips down
	local goal = mine == "crouch" and N.Crouch.sink or mine == "sit" and N.Sit.sink or mine == "lie" and N.Lie.sink or 0
	b.sunk += (goal - b.sunk) * ease
	if not stance and math.max(b.w, b.low, b.h) < 0.01 then
		bodies[char] = nil
		return 0
	end
	return b.sunk
end
function P.low(char: Model): number return bodies[char] and bodies[char].low or 0 end

-- the ladle goes round once; CookScene puts the ladle itself into the hand
function P.stir(char: Model) stirs[char] = os.clock() end
function P.stirred(char: Model): (number, number)
	local t = math.clamp((os.clock() - (stirs[char] or -math.huge)) / STIR, 0, 1)
	return t * t * (3 - 2 * t) * 2 * math.pi, t < 1 and math.sin(t * math.pi) or 0
end

local turn = { 0, 0, 0 }
local function smooth(x: number): number return x * x * (3 - 2 * x) end
-- rest: the seated pose the arms come from; nil: all the way at the pot
local function atFire(b: Body, char: Model, key: string, rest: { number }?): { number }?
	local at = AT_FIRE[b.holds] and AT_FIRE[b.holds][key]
	if b.h < 0.01 or not at then return rest end
	local w = smooth(b.h)
	local round = b.holds == "ladle" and ROUND[key]
	local a = round and P.stirred(char) or 0
	for i = 1, 3 do
		local there = at[i] + (round and round[1][i] * math.cos(a) + round[2][i] * math.sin(a) or 0)
		turn[i] = rest and rest[i] + (there - rest[i]) * w or there
	end
	return turn
end
function P.apply(char: Model, key: string, joint: any, result: CFrame): CFrame
	local b = bodies[char]
	if not b then return result end
	if P.Drawn.sit then -- the clip sits; only the arms at the pot are laid over it
		local arm = atFire(b, char, key, nil)
		if arm then result = result:Lerp(ANIM.toJoint(joint, arm), smooth(b.h)) end
	end
	if b.w < 0.001 then return result end
	local w = smooth(b.w)
	if b.stance == "crouch" then
		local a = BENT[key]
		if not a then return result end
		turn[1] = a[1] * w
		return ANIM.toJoint(joint, turn) * result
	end
	local a = b.stance == "sit" and atFire(b, char, key, SIT[key]) or (b.stance == "sit" and SIT or b.stance == "lie" and LIE or b.stance == "carried" and CARRIED or b.stance == "carry" and CARRY or crawling(b.stride))[key]
	if not a then return result end
	local goal = ANIM.toJoint(joint, a)
	if key == "R" and b.stance ~= "carried" then return CFrame.new(result.Position) * result.Rotation:Lerp(goal, w) end -- the hips keep their height
	return result:Lerp(goal, w)
end

return P
