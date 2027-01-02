--!strict
-- Elysium: what a blade does when steel stops it (shared, ModuleScript "Recoil"). Shows only: the server has decided the block or the parry.
-- Needs AnimConfig (Recoil), Clips, Kinematics. The blade goes back the way it came, so it never passes through the one who stopped it.
-- API: Recoil.start(clip, frame, wdef, move, tip) -> bounce; Recoil.blocked(bounce, frame, guard, sink, out) and Recoil.parried(bounce, n, total, guard, sink, out) -> pose, roll, yaw, sink
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig")).Recoil
local Clips: any = require(ReplicatedStorage:WaitForChild("Clips"))
local KIN: any = require(ReplicatedStorage:WaitForChild("Kinematics"))

export type Pose = { [string]: { number } }
export type Bounce = { clip: any, at: number, from: number, back: number, home: number, live: boolean, throw: number }

local Recoil = {}
local RIG = KIN.stockRig(1)
local NONE = { 0, 0, 0 }
local ARMS = { RS = true, RE = true, LS = true, LE = true }
local was: Pose, goes: Pose = {}, {}

local function ease(u: number): number u = math.clamp(u, 0, 1) return u * u * (3 - 2 * u) end
-- lerpPose leaves joints alone that neither pose names: none of another clip may stay behind
local function tidy(out: Pose, a: Pose, b: Pose): Pose
	for key in pairs(out) do if not a[key] and not b[key] then out[key] = nil end end
	return out
end
local function turn(a: number, b: number, t: number): number return a + ((b - a + 180) % 360 - 180) * t end
local function sinkAt(clip: any, f: number): number return clip.drop and Clips.track(clip.drop, f) or 0 end

-- where the blade stopped (at the steel, a little short of the body that the server measures against), and the frame of its own way in at which its point was `tip` studs further back
function Recoil.start(clip: any, frame: number, wdef: any, move: any, tip: number): Bounce
	local function point(f: number): Vector3?
		local pose, roll, yaw = Clips.sample(clip, f, was)
		pose.yaw = yaw
		local _, t = KIN.striker(RIG, pose, wdef, move.src, roll)
		pose.yaw = nil
		return t
	end
	local at = math.min(frame, clip.marks.HitEnd)
	local touch, first = point(at), math.max(0, clip.marks.HitStart - CFG.Farthest)
	local from, back = at, at
	while touch and back > first do
		back = math.max(first, back - (from == at and 0.25 or 1)) -- finely to the guard, then a frame at a time: all of it is worked out in the one frame of the stop
		local now = point(back)
		if not now then break end
		local gone = (now - touch).Magnitude
		if from == at and gone >= CFG.Inset then from = back end
		if gone >= tip + CFG.Inset then break end
	end
	local home, live = clip.len, false
	for _, w in ipairs(clip.windows or {}) do
		if w[1] > at then home, live = w[1] - CFG.Block.Ready, true break end -- a second blow is still to come: back in time for it
	end
	return { clip = clip, at = at, from = from, back = back, home = home, live = live, throw = wdef.LeftHand and CFG.Parry.Both or 1 }
end

-- `add` on top of `out`, the arms by their own share (only as far as both hands stay on the haft)
local function lay(out: Pose, add: Pose, share: number, arms: number)
	for key, v in pairs(add) do
		local o, w = out[key] or NONE, share * (ARMS[key] and arms or 1)
		out[key] = { o[1] + v[1] * w, o[2] + v[2] * w, o[3] + v[3] * w }
	end
end

-- `frame`: the blow's own clock, which goes on as the server's does. After the stop the blade springs back, then the body finds its guard.
function Recoil.blocked(b: Bounce, frame: number, guard: Pose, sink: number, out: Pose): (Pose, number, number, number)
	local B = CFG.Block
	local n, clip = math.max(0, frame - b.at), b.clip
	local u = math.min(1, n / B.Out)
	local f = b.from + (b.back - b.from) * (1 - (1 - u) ^ 2)
	local _, roll, yaw = Clips.sample(clip, f, was)
	local k = ease((n - B.Out * 0.6) / math.max(1, math.min(b.home - b.at, B.Home) - B.Out * 0.6))
	if not b.live then
		Clips.lerpPose(was, guard, k, tidy(out, was, guard))
		lay(out, B.Lift, 4 * k * (1 - k), 1) -- over the top, not through the floor
		return out, turn(roll, 0, k), turn(yaw, 0, k), sinkAt(clip, f) * (1 - k) + sink * k
	end
	local to = math.min(frame, clip.len)
	local _, roll2, yaw2 = Clips.sample(clip, to, goes)
	return Clips.lerpPose(was, goes, k, tidy(out, was, goes)), turn(roll, roll2, k), turn(yaw, yaw2, k), sinkAt(clip, f) * (1 - k) + sinkAt(clip, to) * k
end

-- `n` of `total` frames since the parry: a beat of steel on steel, the blade flies back and takes the arm and the chest with it, he stands open, sags, finds his guard
function Recoil.parried(b: Bounce, n: number, total: number, guard: Pose, sink: number, out: Pose): (Pose, number, number, number)
	local P = CFG.Parry
	n = math.max(0, n - P.Stop)
	total = math.max(P.Out * 3, total - P.Stop)
	local u = math.min(1, n / P.Out)
	local f = b.from + (b.back - b.from) * (1 - (1 - u) ^ 2)
	local _, roll, yaw = Clips.sample(b.clip, f, was)
	local open, sag, home = ease(n / (P.Out * 1.5)), ease((n - P.Out * 1.5) / (total * P.Open)), ease((n - total * P.Home) / (total * (1 - P.Home)))
	local k = P.Toward * open + (P.Sagged - P.Toward) * sag
	k += (1 - k) * home
	Clips.lerpPose(was, guard, k, tidy(out, was, guard))
	lay(out, P.Thrown, open * (1 - sag), b.throw)
	lay(out, P.Sag, sag * (1 - home), 1)
	return out, turn(roll, 0, k), turn(yaw, 0, k), sinkAt(b.clip, f) * (1 - k) + sink * k + P.Sink * sag * (1 - home)
end

return Recoil
