--!strict
-- Purpose: the eyes of a mindflayer: a small cluster that finds you one after another, and whose cold lights come on in the same order as a strike builds up. Maths only.
-- Dependencies: MotionMath.
-- Public: EyeCluster.new(parts, seed?, on?) -> state; EyeCluster.groups(parts, seed?) -> one state for each piece that carries eyes (its name: state.on);
--   EyeCluster.update(state, dt, pose, look?, wind?, lit?) writes the eyes and lights into pose.
--
-- What it needs is in the parts: `eye` (which eye a joint belongs to, 1 notices first), `most` (degrees it may turn), `looks` (where the eye looks at rest);
-- `light` (whose light it is) and `rise` (how far it slides until all of it shows). The first eye is the deepest, a chain of joints from its rim down to its floor.
-- look: whom it watches, in the axes of what the eyes sit on and from where the pivots count; nil: nobody. wind: 0 to 1, how near a strike is.
-- lit: 1, or less as they go out: the last to notice first, the deepest last.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any

export type Part = { parent: string?, pivot: Vector3, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3? }

local EyeCluster = {}

local CFG = {
	Later = 0.13, -- seconds from one eye noticing you to the next
	Step = 2.5, StepMore = 0.8, -- degrees you move before an eye turns after you, and more for each later eye: they never turn all at once
	Hold = 0.16, -- seconds it looks before it turns again
	Quick = 19, Slow = 0.62, -- how fast the floor of an eye turns, and each ring above it as a share of the one below
	Wander = { 1.3, 3.1 }, WanderWide = 0.7, -- alone: seconds from one look to the next, and how far, in shares of the most
	Calm = 0.16, CalmBreath = 0.07, Breath = 5.2, -- how much of its light the first eye, or the deepest of a group, shows with nobody near; the others are dark
	Seen = 0.42, -- how much of its light an eye shows once it has found you
	Light = 9, -- how fast a light comes and goes
}

type Joint = { name: string, most: number, x: { any } }
type Eye = { n: number, joints: { Joint }, pivot: Vector3, looks: Vector3, most: number, aim: Vector3, at: number, wait: number, glow: any, light: string?, rise: Vector3 }
export type State = { on: string?, last: number, eyes: { Eye }, t: number, seed: number, seen: boolean, since: number }

-- on: only the eyes that sit on this piece.
function EyeCluster.new(parts: { [string]: Part }, seed: number?, on: string?): State
	local found: { [number]: Eye } = {}
	local function eyeOf(n: number): Eye
		local known = found[n]
		if known then return known end
		local e: Eye = { n = n, joints = {}, pivot = Vector3.new(), looks = Vector3.new(0, 0, -1), most = 0, aim = Vector3.new(0, 0, -1), at = 0, wait = 0, glow = { x = 0, v = 0 }, light = nil, rise = Vector3.new() }
		found[n] = e
		return e
	end
	for name, part in parts do
		if part.eye and part.most and part.looks then
			local e = eyeOf(part.eye)
			table.insert(e.joints, { name = name, most = part.most, x = { { x = 0, v = 0 }, { x = 0, v = 0 }, { x = 0, v = 0 } } })
			e.most += part.most
			e.looks, e.aim = part.looks.Unit, part.looks.Unit
		elseif part.light and part.rise then
			local e = eyeOf(part.light)
			e.light, e.rise = name, part.rise
		end
	end
	local state: State = { on = on, last = 0, eyes = {}, t = 0, seed = seed or 1, seen = false, since = -10 }
	for _, e in found do
		table.sort(e.joints, function(a, b) return a.name < b.name end) -- from the rim to the floor
		local first = e.joints[1] and parts[e.joints[1].name]
		if first then
			e.pivot = first.pivot
			state.last = math.max(state.last, e.n)
			if not on or first.parent == on then table.insert(state.eyes, e) end
		end
	end
	table.sort(state.eyes, function(a, b) return a.n < b.n end)
	return state
end

function EyeCluster.groups(parts: { [string]: Part }, seed: number?): { State }
	local on: { string }, list: { State } = {}, {}
	for name, part in parts do
		local up = part.parent and parts[part.parent]
		if part.eye and part.parent and up and not up.eye and not table.find(on, part.parent) then table.insert(on, part.parent) end
	end
	table.sort(on)
	for _, name in on do table.insert(list, EyeCluster.new(parts, seed, name)) end
	return list
end

-- Where an eye with nobody to look at turns next.
local function somewhere(state: State, e: Eye): Vector3
	local n = state.seed * 7 + e.n * 13 + math.floor(state.t * 10)
	local side = e.looks:Cross(Vector3.new(0, 1, 0)).Unit
	local around = CFrame.fromAxisAngle(e.looks, 2 * math.pi * MM.chance(n)) * side
	return CFrame.fromAxisAngle(around, math.rad(e.most * CFG.WanderWide * MM.chance(n + 0.5))) * e.looks
end

function EyeCluster.update(state: State, dt: number, pose: { [string]: CFrame }, look: Vector3?, wind: number?, lit: number?)
	state.t += dt
	local t, count = state.t, state.last
	local sees = look ~= nil
	if sees ~= state.seen then state.seen, state.since = sees, t end
	for _, e in state.eyes do
		local i = e.n
		-- it has found you, or lost you, a moment after the eye before it
		local found = sees == (t - state.since >= CFG.Later * (i - 1))
		if found and look then
			local way = (look - e.pivot).Unit
			local off = math.deg(math.acos(math.clamp(way:Dot(e.aim), -1, 1)))
			if off > CFG.Step + CFG.StepMore * (i - 1) and t - e.at > CFG.Hold then e.aim, e.at, e.wait = way, t, 0 end
		elseif t - e.at > e.wait then
			e.aim, e.at = somewhere(state, e), t
			e.wait = CFG.Wander[1] + (CFG.Wander[2] - CFG.Wander[1]) * MM.chance(state.seed + e.n + t)
		end
		local axis = e.looks:Cross(e.aim)
		local size = axis.Magnitude
		local turn = if size > 1e-5 then axis / size * math.min(math.deg(math.atan2(size, e.looks:Dot(e.aim))) / e.most, 1) else Vector3.new()
		-- the floor of the eye turns first, ring after ring follows
		local quick = CFG.Quick
		for k = #e.joints, 1, -1 do
			local j = e.joints[k]
			local now = Vector3.new(MM.follow(j.x[1], turn.X, quick, dt), MM.follow(j.x[2], turn.Y, quick, dt), MM.follow(j.x[3], turn.Z, quick, dt))
			local far = now.Magnitude
			pose[j.name] = if far > 1e-5 then CFrame.fromAxisAngle(now / far, math.rad(j.most * far)) else CFrame.new()
			quick *= CFG.Slow
		end
		if e.light then
			local calm = if i == 1 or #e.joints > 1 then CFG.Calm + CFG.CalmBreath * math.sin(t * 2 * math.pi / CFG.Breath) else 0
			local glow = if found then CFG.Seen else calm
			glow += (1 - glow) * MM.smooth(((wind or 0) * (count + 1) - (i - 1)) / 2)
			glow *= math.clamp((lit or 1) * count - (i - 1), 0, 1)
			pose[e.light] = CFrame.new(e.rise * MM.follow(e.glow, glow, CFG.Light, dt))
		end
	end
end

return EyeCluster
