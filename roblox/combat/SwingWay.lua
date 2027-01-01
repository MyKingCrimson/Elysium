--!strict
-- SwingWay: where a move's blade goes between two frames on screen, read from the animation itself. A fast blade turns
-- half a circle and more in one frame at 60 fps, so what the screen shows is too little to draw its cut from.
-- Needs AnimConfig, Clips, Kinematics. API: note(char, clip, move, wdef, frame) by CombatClient; frame(char), at(char, frame), clip(char) by StrikeFX.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig")) :: any
local Clips = require(ReplicatedStorage:WaitForChild("Clips")) :: any
local K = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any

local GRID = 6 -- positions kept per animation frame (360 a second); each is worked out once per clip, when first needed
local LEAD = CFG.Keying.TrailLead or 2 -- frames before HitStart in which the trail comes on (CombatClient)
local STRIKES = 2 -- and from so many frames before HitStart on its fastest moment is the blow, not the wind-up
local AHEAD = 10 -- spots worked out per call while the blade is still being drawn back, so that the cut finds them ready
local STOCK = K.stockRig(1)

export type Spot = { base: Vector3, tip: Vector3 }
type Swing = { clip: any, move: any, wdef: any, frame: number, scale: number, ready: number }

local SwingWay = {}

local swings: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local ways: { [any]: { [number]: Spot } } = setmetatable({}, { __mode = "k" }) :: any -- by clip: goes when the clip goes
local scratch = {}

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
		local pose, roll, yaw, lunge, drop = Clips.sample(s.clip, index / GRID, scratch)
		pose.yaw = yaw
		local base, tip = K.striker(STOCK, pose, s.wdef, s.move.src, roll)
		pose.yaw = nil
		if not base then return nil end
		-- a weapon's own blow also steps aside and sinks (WeaponStyles)
		local forward = if s.clip.settle then Vector3.new(Clips.track(s.clip.side, index / GRID), -drop, -lunge) else Vector3.new(0, 0, -(lunge or 0))
		local width = (CFG.Trail[s.move.kind] or CFG.Trail.light).width -- the trail covers this much of the blade, from the tip
		spot = { base = tip + (base - tip) * width + forward, tip = tip + forward }
		way[index] = spot :: Spot
	end
	return spot
end

-- The frame of the move this character shows now; called through the whole attack.
function SwingWay.note(char: Model, clip: any, move: any, wdef: any, frame: number)
	local s = swings[char]
	if not s or s.clip ~= clip then
		local ok, scale = pcall(char.GetScale, char)
		s = { clip = clip, move = move, wdef = wdef, frame = frame, scale = if ok then scale else 1, ready = 0 }
		swings[char] = s
	end
	s.frame = frame
	local from, to = math.max(0, clip.marks.HitStart - LEAD) * GRID, (clip.marks.HitEnd + CFG.Keying.FollowFrames) * GRID
	for index = from + s.ready, math.min(from + s.ready + AHEAD - 1, to) do spotOf(s, index) end
	s.ready = math.min(s.ready + AHEAD, to - from + 1)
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

-- The clip shown, the frames its trail is on for (together they say where the whole cut will go) and the frame from which its fastest moment is the blow.
function SwingWay.clip(char: Model): (any, number, number, number)
	local s = swings[char]
	if not s then return nil, 0, 0, 0 end
	return s.clip, math.max(0, s.clip.marks.HitStart - LEAD), s.clip.marks.HitEnd + CFG.Keying.FollowFrames, s.clip.marks.HitStart - STRIKES
end

return SwingWay
