--!strict
-- Purpose: how a body crouches, sits on the ground, lies, crawls, carries and is carried: a drop of the hips and turns of the joints over whatever CombatClient shows. Plain stand-ins until the drawn clips come.
-- Dependencies: BodyConfig, WeaponAnims (toJoint); character attribute Stance (StanceService).
-- Public API: sink(char, dt, pace) -> studs the hips go down; apply(char, key, joint, result) -> CFrame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local N = (require(script.Parent:WaitForChild("BodyConfig")) :: any).Stance
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any

type Angles = { [string]: { number } }
type Body = { stance: string, w: number, sunk: number, stride: number, goes: number }

local P = {}
local bodies: { [Model]: Body } = setmetatable({}, { __mode = "k" }) :: any

-- degrees; the same axes as the clips. Hips 0.42 over the ground, knees up, feet flat, the arms round the knees
local SIT: Angles = {
	R = { 0, 0, 0 }, W = { -14, 0, 0 }, N = { 10, 0, 0 },
	RH = { 135, 0, 7 }, LH = { 135, 0, -7 }, RK = { -99, 0, 0 }, LK = { -99, 0, 0 }, RA = { -36, 0, 0 }, LA = { -36, 0, 0 },
	RS = { 62, 0, -6 }, LS = { 62, 0, 6 }, RE = { 34, 0, 0 }, LE = { 34, 0, 0 },
}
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
		b = { stance = stance, w = 0, sunk = 0, stride = 0, goes = 0 }
		bodies[char] = b
	end
	if stance and stance ~= b.stance then b.stance = stance end
	b.goes = b.stance == "crawl" and math.clamp(pace / N.Crawl.speed, 0, 1.3) or 0
	b.stride = (b.stride + dt * 5 * b.goes) % (2 * math.pi)
	local ease = 1 - math.exp(-dt * 3 / N.Ease)
	b.w += ((stance and 1 or 0) - b.w) * ease
	-- somebody down already kneels: the clip has let the hips down
	local goal = stance == "crouch" and N.Crouch.sink or stance == "sit" and N.Sit.sink or stance == "lie" and N.Lie.sink or 0
	b.sunk += (goal - b.sunk) * ease
	if not stance and b.w < 0.01 then
		bodies[char] = nil
		return 0
	end
	return b.sunk
end

local turn = { 0, 0, 0 }
function P.apply(char: Model, key: string, joint: any, result: CFrame): CFrame
	local b = bodies[char]
	if not b then return result end
	local w = b.w * b.w * (3 - 2 * b.w)
	if b.stance == "crouch" then
		local a = BENT[key]
		if not a then return result end
		turn[1] = a[1] * w
		return ANIM.toJoint(joint, turn) * result
	end
	local a = (b.stance == "sit" and SIT or b.stance == "lie" and LIE or b.stance == "carried" and CARRIED or b.stance == "carry" and CARRY or crawling(b.stride))[key]
	if not a then return result end
	local goal = ANIM.toJoint(joint, a)
	if key == "R" and b.stance ~= "carried" then return CFrame.new(result.Position) * result.Rotation:Lerp(goal, w) end -- the hips keep their height
	return result:Lerp(goal, w)
end

return P
