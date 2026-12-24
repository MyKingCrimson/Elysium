--!strict
-- SwingWay: where a move's blade goes between two frames on screen, read from the animation itself. A fast blade turns
-- half a circle and more in one frame at 60 fps, so what the screen shows is too little to draw its cut from.
-- Needs AnimConfig, Clips, Kinematics. API: note(char, clip, move, wdef, frame) by CombatClient; frame(char), at(char, frame), peak(char) by StrikeFX.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig")) :: any
local Clips = require(ReplicatedStorage:WaitForChild("Clips")) :: any
local K = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any

local GRID = 6 -- positions kept per animation frame (360 a second); each is worked out once per clip, when first needed
local STOCK = K.stockRig(1)

export type Spot = { base: Vector3, tip: Vector3 }
type Swing = { clip: any, move: any, wdef: any, frame: number, scale: number }

local SwingWay = {}

local swings: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local ways: { [any]: { [number]: Spot } } = setmetatable({}, { __mode = "k" }) :: any -- by clip: goes when the clip goes
local peaks: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
local scratch = {}

-- The frame of the move this character shows now.
function SwingWay.note(char: Model, clip: any, move: any, wdef: any, frame: number)
	local s = swings[char]
	if s and s.clip == clip then
		s.frame = frame
		return
	end
	local ok, scale = pcall(char.GetScale, char)
	swings[char] = { clip = clip, move = move, wdef = wdef, frame = frame, scale = if ok then scale else 1 }
end

function SwingWay.frame(char: Model): number?
	local s = swings[char]
	return if s then s.frame else nil
end

local function spotOf(s: Swing, index: number): Spot?
	local way = ways[s.clip]
	if not way then
		way = {}
		ways[s.clip] = way
	end
	local spot = way[index]
	if not spot then
		local pose, roll, yaw, lunge = Clips.sample(s.clip, index / GRID, scratch)
		pose.yaw = yaw
		local base, tip = K.striker(STOCK, pose, s.wdef, s.move.src, roll)
		pose.yaw = nil
		if not base then return nil end
		local forward = Vector3.new(0, 0, -(lunge or 0))
		local width = (CFG.Trail[s.move.kind] or CFG.Trail.light).width -- the trail covers this much of the blade, from the tip
		spot = { base = tip + (base - tip) * width + forward, tip = tip + forward }
		way[index] = spot :: Spot
	end
	return spot
end

-- The blade's base and tip at a frame of the move, seen from the character's root.
function SwingWay.at(char: Model, frame: number): (Vector3?, Vector3?)
	local s = swings[char]
	if not s then return nil, nil end
	local x = math.clamp(frame, 0, s.clip.len) * GRID
	local a, b = spotOf(s, math.floor(x)), spotOf(s, math.ceil(x))
	if not a or not b then return nil, nil end
	return a.base:Lerp(b.base, x % 1) * s.scale, a.tip:Lerp(b.tip, x % 1) * s.scale
end

-- How far the tip goes in the fastest frame of the move: what is much slower than that is not its cut.
function SwingWay.peak(char: Model): number
	local s = swings[char]
	if not s then return 0 end
	local peak = peaks[s.clip]
	if not peak then
		peak = 0
		local marks = s.clip.marks
		for index = (marks.HitStart - 2) * GRID, marks.HitEnd * GRID, GRID / 2 do -- every half frame is close enough
			local a, b = spotOf(s, index), spotOf(s, index + GRID / 2)
			if a and b then peak = math.max(peak, (b.tip - a.tip).Magnitude * 2) end
		end
		peaks[s.clip] = peak
	end
	return peak * s.scale
end

return SwingWay
