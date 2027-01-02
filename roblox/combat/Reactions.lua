-- Elysium: Ringbearers — whole-body reaction clips (shared)
-- ModuleScript in ReplicatedStorage, named "Reactions".
--
-- The small flinches (by body region), the parried recoil and the guard
-- break stay in HitReactions and are laid on top of whatever the body does
-- (ConditionClient). The reactions here take the whole body, so they are
-- keyframed clips like attacks: heavy stagger, knockdown, get-up, downed and
-- death. Nothing is a ragdoll: the body follows the keys, the root stays
-- upright and the body rests on the ground through the clip's sink.
--
-- Each reaction is a short list of key poses. The baker below gives them weight:
-- the hips go first and the chest, head, arms and hands drag behind; feet named in a
-- key stand on their spot; and a body that has gone down lies on whatever part of it
-- is lowest, so it never floats or sinks into the floor. Baked once per stance.
--
--   Reactions.clip(name, seconds, stance) -> clip (len, sink, hold, alive), rate (how fast it is to be played)
--   Reactions.prepare(stance): makes them all ahead of time, spread over many frames
--   lengths come from AnimConfig.React; the poses are stretched to fit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local Clips = require(ReplicatedStorage:WaitForChild("Clips"))
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics"))

local R = {}

local RIG = KIN.stockRig(1)
local FLOOR = -CFG.Keying.FloorDepth
local ANKLE = FLOOR + KIN.Leg.Ankle
-- half sizes of a stock body's parts: what it lies on
local HALF = { R = { 1, 0.2, 0.5 }, W = { 1, 0.8, 0.5 }, N = { 0.6, 0.6, 0.6 }, RS = { 0.5, 0.58, 0.5 }, RE = { 0.5, 0.52, 0.5 }, RW = { 0.5, 0.15, 0.5 },
	LS = { 0.5, 0.58, 0.5 }, LE = { 0.5, 0.52, 0.5 }, LW = { 0.5, 0.15, 0.5 }, RH = { 0.5, 0.61, 0.5 }, RK = { 0.5, 0.6, 0.5 }, RA = { 0.5, 0.15, 0.5 },
	LH = { 0.5, 0.61, 0.5 }, LK = { 0.5, 0.6, 0.5 }, LA = { 0.5, 0.15, 0.5 } }
-- the head and the hands give a little, so the body lies on its back and not on an elbow
local SOFT = { N = 0.12, RS = 0.1, RE = 0.14, RW = 0.14, LS = 0.1, LE = 0.14, LW = 0.14, RA = 0.08, LA = 0.08 }
-- frames each part trails the hips
local LAG = { R = 0, W = 1, N = 2.6, RS = 1.8, RE = 3.2, RW = 4.2, LS = 2.2, LE = 3.6, LW = 4.6, RH = 0.4, RK = 1.2, RA = 2, LH = 0.8, LK = 1.6, LA = 2.4 }
local STEP = 2 -- frames between knots

local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end

-- value of a list of { frame, value } at f: a smooth curve that never passes its keys
local function curve(list, f)
	local n = #list
	if f <= list[1][1] then return list[1][2] end
	if f >= list[n][1] then return list[n][2] end
	local i = 1
	while f > list[i + 1][1] do i += 1 end
	local a, b = list[i], list[i + 1]
	local h, d = b[1] - a[1], (b[2] - a[2]) / (b[1] - a[1])
	local function slope(k)
		if k <= 1 or k >= n then return 0 end
		local d0 = (list[k][2] - list[k - 1][2]) / (list[k][1] - list[k - 1][1])
		local d1 = (list[k + 1][2] - list[k][2]) / (list[k + 1][1] - list[k][1])
		if d0 * d1 <= 0 then return 0 end
		return 2 * d0 * d1 / (d0 + d1)
	end
	local u = (f - a[1]) / h
	local u2, u3 = u * u, u * u * u
	return a[2] + d * h * (3 * u2 - 2 * u3) + slope(i) * h * (u3 - 2 * u2 + u) + slope(i + 1) * h * (u3 - u2)
end

-- how far a posed body has to sink for its lowest part to touch the floor
local function rest(pose)
	local low = math.huge
	for key, h in pairs(HALF) do
		local cf = KIN.part(RIG, pose, key)
		local y = cf.Position.Y - math.abs(cf.RightVector.Y) * h[1] - math.abs(cf.UpVector.Y) * h[2] - math.abs(cf.LookVector.Y) * h[3]
		low = math.min(low, y + (SOFT[key] or 0))
	end
	return low - FLOOR
end

local ahead: thread? = nil -- the one thread that makes clips before they are needed

--[[ keys: { f = frame, pose = {...}, sink = studs (standing), down = 0..1 (1: lies on its lowest
     part), lift = studs off that rest, feet = { R = { x, z, up?, heel? }, L = ... } (planted) }.
     A key without a pose keeps the one before. ]]
local function bake(id, len, keys, opts)
	local lists = {}
	local pose = {}
	for _, k in ipairs(keys) do
		pose = k.pose or pose
		for _, key in ipairs(Clips.JointOrder) do
			local v = pose[key]
			for c = 1, 3 do
				local name = key .. c
				lists[name] = lists[name] or {}
				table.insert(lists[name], { k.f, v and v[c] or 0 })
			end
		end
	end
	local function track(field, default)
		local list, last = {}, default
		for _, k in ipairs(keys) do
			if k[field] ~= nil then last = k[field] end
			table.insert(list, { k.f, last })
		end
		return list
	end
	local sink, down, lift = track("sink", 0), track("down", 0), track("lift", 0)
	local feet = {}
	for _, s in ipairs({ "R", "L" }) do
		local x, z, up, heel, on = {}, {}, {}, {}, {}
		local last
		for _, k in ipairs(keys) do
			local p = k.feet and k.feet[s]
			if p then
				if not last then for _, w in ipairs(on) do w[2] = 0 end end
				last = p
			end
			table.insert(on, { k.f, p and 1 or 0 })
			if p then
				table.insert(x, { k.f, p[1] }) table.insert(z, { k.f, p[2] })
				table.insert(up, { k.f, p[3] or 0 }) table.insert(heel, { k.f, p[4] or 0 })
			end
		end
		if last then feet[s] = { x = x, z = z, up = up, heel = heel, on = on } end
	end

	local knots, frames, drops = {}, {}, {}
	local f = 0
	while true do
		local p = {}
		for _, key in ipairs(Clips.JointOrder) do
			-- the drag dies out at the end, so the last pose is reached on time
			local at = f - LAG[key] * smooth(f / 4) * (1 - smooth((f - len + 8) / 8))
			p[key] = { curve(lists[key .. 1], at), curve(lists[key .. 2], at), curve(lists[key .. 3], at) }
		end
		local d = curve(sink, f)
		local g = curve(down, f)
		if g > 0.001 then d += (rest(p) - curve(lift, f) - d) * g end
		p.drop = d
		local pelvis = KIN.part(RIG, p, "R")
		for s, t in pairs(feet) do
			local w = smooth(curve(t.on, f))
			if w > 0.001 then
				local l = pelvis:PointToObjectSpace(Vector3.new(curve(t.x, f), ANKLE + curve(t.up, f), curve(t.z, f)))
				local hx, hz, k, ax, az = KIN.legIK(s == "R" and 1 or -1, l.X, l.Y, l.Z, pelvis, curve(t.heel, f))
				local h, kn, an = p[s .. "H"], p[s .. "K"], p[s .. "A"]
				h[1], h[2], h[3] = h[1] + (hx - h[1]) * w, h[2] * (1 - w), h[3] + (hz - h[3]) * w
				kn[1], kn[2], kn[3] = kn[1] + (k - kn[1]) * w, kn[2] * (1 - w), kn[3] * (1 - w)
				an[1], an[2], an[3] = an[1] + (ax - an[1]) * w, an[2] * (1 - w), an[3] + (az - an[3]) * w
			end
		end
		-- whatever the legs did, nothing goes through the floor
		if g > 0.001 then p.drop = nil d = math.min(d, rest(p)) end
		p.drop = nil
		table.insert(knots, f) table.insert(frames, p) table.insert(drops, d)
		if f >= len then break end
		if coroutine.running() == ahead and #knots % 3 == 0 then task.wait() end -- made ahead of time: a few knots a frame
		f = (f + STEP > len - 1) and len or f + STEP
	end
	local clip = Clips.fromFrames("React:" .. id, knots, frames, drops)
	clip.kind, clip.full = "react", true -- owns the whole body: the movement layer steps aside
	clip.hold, clip.alive = opts and opts.hold or false, opts and opts.alive
	return clip
end

---------------------------------------------------------------------------
-- Key poses (degrees, WeaponAnims convention)
---------------------------------------------------------------------------
-- struck: the chest caves round the blow, the head and arms are left behind
local STRUCK = { R = { 10, -8, 0 }, W = { -26, -10, 0 }, N = { -18, 0, 6 }, RS = { 46, 0, 22 }, RE = { 34, 0, 0 }, LS = { 58, 0, -20 }, LE = { 26, 0, 0 } }
-- the blow carries through: chest open, head thrown back, arms trailing forward
local REEL = { R = { 34, -12, 4 }, W = { 14, -8, 0 }, N = { 16, 0, -6 }, RS = { 78, 0, 34 }, RE = { 18, 0, 0 }, LS = { 88, 0, -30 }, LE = { 14, 0, 0 },
	RH = { 26, 0, 6 }, RK = { -34, 0, 0 }, RA = { -14, 0, 0 }, LH = { 52, 0, -8 }, LK = { -58, 0, 0 }, LA = { -18, 0, 0 } }
-- on the back, one knee up, the arms where the fall left them
local ON_BACK = { R = { 90, 0, 0 }, W = { 0, 2, 0 }, N = { -15, 24, 0 }, RS = { 7, 0, 60 }, RE = { 14, 0, 0 }, RW = { -84, 0, 0 }, LS = { 4, 0, -40 }, LE = { 44, 0, 0 }, LW = { -70, 0, 0 },
	RH = { 2, 0, 12 }, RK = { -4, 0, 0 }, RA = { -22, 0, 0 }, LH = { 44, 0, -10 }, LK = { -82, 0, 0 }, LA = { 6, 0, 0 } }
-- the moment the shoulders hit: head whipped back, legs still flying, arms slapping out
local SLAM = { R = { 92, -3, 0 }, W = { -10, 3, 0 }, N = { -4, 10, 0 }, RS = { 30, 0, 74 }, RE = { 30, 0, 0 }, RW = { -84, 0, 0 }, LW = { -70, 0, 0 }, LS = { 46, 0, -66 }, LE = { 30, 0, 0 },
	RH = { 44, 0, 8 }, RK = { -30, 0, 0 }, LH = { 62, 0, -8 }, LK = { -52, 0, 0 }, RA = { -10, 0, 0 }, LA = { -10, 0, 0 } }
-- up on the left elbow, chin tucked, the right arm swung across for the turn
local ELBOW = { R = { 62, 26, -16 }, W = { -36, 10, 6 }, N = { -22, -14, 0 }, RS = { 52, 0, -16 }, RE = { 36, 0, 0 }, LS = { -38, 0, -30 }, LE = { 62, 0, 0 }, LW = { -20, 0, 0 },
	RH = { 54, 0, 10 }, RK = { -80, 0, 0 }, RA = { -6, 0, 0 }, LH = { 38, 0, -6 }, LK = { -40, 0, 0 }, LA = { -8, 0, 0 } }
-- one knee and one hand on the floor, the head coming up
local PUSH = { R = { -34, 12, 0 }, W = { -34, 6, 4 }, N = { 34, -10, 0 }, RS = { 44, 0, -4 }, RE = { 52, 0, 0 }, LS = { 74, 0, -12 }, LE = { 8, 0, 0 }, LW = { 30, 0, 0 },
	RH = { 98, 0, 6 }, RK = { -112, 0, 0 }, RA = { 14, 0, 0 }, LH = { 20, 0, -4 }, LK = { -112, 0, 0 }, LA = { 44, 0, 0 } }
local RISE = { R = { -24, 6, 0 }, W = { -20, 6, 0 }, N = { 26, -6, 0 }, RS = { 34, 0, 6 }, RE = { 66, 0, 0 }, LS = { 26, 0, -10 }, LE = { 50, 0, 0 } }
-- both knees down, sat back on the heels, the chest hanging over a hand on the thigh
local KNEEL = { R = { -8, 6, 0 }, W = { -30, 6, 3 }, N = { -12, 8, 0 }, RS = { 22, 0, 6 }, RE = { 36, 0, 0 }, RW = { -10, 0, 0 }, LS = { 34, 0, -4 }, LE = { 44, 0, 0 },
	RH = { 22, 0, 9 }, RK = { -118, 0, 0 }, RA = { -34, 0, 0 }, LH = { 14, 0, -9 }, LK = { -112, 0, 0 }, LA = { -34, 0, 0 } }
local BUCKLE = { R = { 8, 4, 3 }, W = { -28, 4, 0 }, N = { 4, 0, -4 }, RS = { 18, 0, 20 }, RE = { 20, 0, 0 }, LS = { 30, 0, -16 }, LE = { 20, 0, 0 } }
-- the last breath: chest lifts, eyes up, arms open
local LAST = { R = { 6, 8, 4 }, W = { 6, 8, 0 }, N = { 20, 8, 8 }, RS = { -8, 0, 20 }, RE = { 14, 0, 0 }, LS = { -4, 0, -18 }, LE = { 12, 0, 0 },
	RH = { 4, 0, 9 }, RK = { -96, 0, 0 }, RA = { -34, 0, 0 }, LH = { 2, 0, -9 }, LK = { -94, 0, 0 }, LA = { -34, 0, 0 } }
-- face down and a little on the right side, one arm under, one reaching
local ON_FACE = { R = { -90, 4, 0 }, W = { 0, 4, 0 }, N = { 6, 74, 0 }, RS = { -6, 0, 34 }, RE = { 3, 0, 0 }, RW = { -88, 0, 0 }, LS = { 174, 0, 28 }, LE = { 8, 0, 0 }, LW = { -88, 0, 0 },
	RH = { -2, 0, 8 }, RK = { -6, 0, 0 }, RA = { -58, 0, 0 }, LH = { 14, 0, -16 }, LK = { -30, 0, 0 }, LA = { -52, 0, 0 } }

local function fr(seconds) return math.max(2, math.floor(seconds * CFG.FPS + 0.5)) end
-- the stance as a key: its feet stand where the ankles are, its hips as low as the legs ask
local function standing(f, stance, extra)
	local feet, low = {}, math.huge
	for _, s in ipairs({ "R", "L" }) do
		local p = KIN.part(RIG, stance, s .. "A") * Vector3.new(0, 0.1, 0)
		feet[s] = { p.X, p.Z }
		low = math.min(low, p.Y)
	end
	local key = { f = f, pose = stance, sink = math.max(0, low - ANKLE), down = 0, feet = feet }
	for k, v in pairs(extra or {}) do key[k] = v end
	return key
end
-- the stance's feet, moved: { rx, rz, lx, lz, rUp, lUp }
local function stood(home, m)
	return { R = { home.R[1] + m[1], home.R[2] + m[2], m[5], (m[5] or 0) * 90 }, L = { home.L[1] + m[3], home.L[2] + m[4], m[6], (m[6] or 0) * 90 } }
end

local BUILD = {}
-- heavy hit: folded round the blow, driven back over a stumbling step, then the stance is found again
BUILD.stagger = function(seconds, stance)
	local n = fr(seconds)
	local home = standing(0, stance)
	local function at(u) return math.max(1, math.floor(n * u)) end
	return bake("stagger", n, {
		home,
		{ f = at(0.12), pose = STRUCK, sink = home.sink + 0.16, feet = stood(home.feet, { 0, 0, 0, 0 }) },
		{ f = at(0.28), pose = { R = { 20, -10, 5 }, W = { 6, -8, -4 }, N = { 4, 6, -4 }, RS = { 40, 0, 46 }, RE = { 26, 0, 0 }, LS = { 48, 0, -44 }, LE = { 22, 0, 0 } }, sink = home.sink + 0.24,
			feet = stood(home.feet, { 0.05, 0.45, 0, 0, 0.3, 0 }) },
		{ f = at(0.42), pose = { R = { 10, 6, -4 }, W = { -22, 8, 4 }, N = { 16, -4, 2 }, RS = { 6, 0, 34 }, RE = { 44, 0, 0 }, LS = { 14, 0, -30 }, LE = { 50, 0, 0 } }, sink = home.sink + 0.46,
			feet = stood(home.feet, { 0.1, 0.85, 0, 0 }) },
		{ f = at(0.7), pose = Clips.lerpPose({ R = { -6, 2, 0 }, W = { -14, 4, 0 }, N = { 16, 0, 0 }, RS = { 24, 0, 14 }, RE = { 60, 0, 0 }, LS = { 26, 0, -14 }, LE = { 64, 0, 0 } }, stance, 0.55), sink = home.sink + 0.2,
			feet = stood(home.feet, { 0.06, 0.4, 0, 0, 0.18, 0 }) },
		standing(n, stance),
	})
end
-- knockdown: folded, lifted off the feet, the shoulders slam, one bounce, the limbs land after the body
BUILD.knockdown = function(seconds, stance)
	local n = fr(seconds)
	local fall = fr(CFG.React.Knockdown.fall)
	local home = standing(0, stance)
	return bake("knockdown", math.max(n, fall + 14), {
		home,
		{ f = math.floor(fall * 0.14), pose = STRUCK, sink = home.sink + 0.1, feet = home.feet },
		{ f = math.floor(fall * 0.5), pose = REEL, sink = 0.35, down = 0 },
		{ f = fall, pose = SLAM, down = 1, lift = 0 },
		{ f = fall + 5, pose = Clips.lerpPose(SLAM, ON_BACK, 0.45), lift = 0.2 },
		{ f = fall + 10, pose = Clips.lerpPose(SLAM, ON_BACK, 0.94), lift = 0 },
		{ f = math.max(n, fall + 14), pose = ON_BACK },
	}, { hold = true, alive = 1.6 })
end
-- get-up: onto the elbow, over to a hand and a knee, up through the front leg into the stance
BUILD.getup = function(seconds, stance)
	local n = fr(seconds)
	local home = standing(n, stance)
	local function at(u) return math.floor(n * u) end
	return bake("getup", n, {
		{ f = 0, pose = ON_BACK, down = 1 },
		{ f = at(0.28), pose = ELBOW, down = 1 },
		{ f = at(0.54), pose = PUSH, down = 1 },
		{ f = at(0.76), pose = RISE, down = 0, sink = 0.62, feet = { R = { home.feet.R[1], home.feet.R[2] - 0.1 }, L = { home.feet.L[1], home.feet.L[2] + 0.5, 0.2, 34 } } },
		{ f = at(0.92), pose = Clips.lerpPose(RISE, stance, 0.8), sink = home.sink + 0.1, feet = home.feet },
		home,
	})
end
-- downed (out of health, waiting for the execution or to get back up): on the knees, breathing hard
BUILD.downed = function(_, stance)
	local home = standing(0, stance)
	return bake("downed", 40, {
		home,
		{ f = 9, pose = BUCKLE, sink = 0.75, feet = home.feet },
		{ f = 20, pose = Clips.lerpPose(LAST, KNEEL, 0.55), down = 1 },
		{ f = 25, lift = 0.05 },
		{ f = 30, pose = KNEEL, lift = 0 },
		{ f = 40, pose = KNEEL },
	}, { hold = true, alive = 4 })
end
-- death: the legs give, the knees hit, one last breath, and the body tips forward and stays down
BUILD.death = function(seconds, stance)
	local n = fr(seconds)
	local tipping = Clips.lerpPose(LAST, ON_FACE, 0.22)
	tipping.RW, tipping.LW = ON_FACE.RW, ON_FACE.LW -- the grip goes slack first: the blade lies down instead of standing in the floor
	local home = standing(0, stance)
	local function at(u) return math.floor(n * u) end
	return bake("death", n, {
		home,
		{ f = at(0.12), pose = BUCKLE, sink = 0.7, feet = home.feet },
		{ f = at(0.27), pose = KNEEL, down = 1 },
		{ f = at(0.5), pose = LAST, down = 1 },
		{ f = at(0.62), pose = tipping, down = 1 },
		{ f = at(0.8), pose = ON_FACE, down = 1 },
		{ f = at(0.86), lift = 0.1 },
		{ f = at(0.93), pose = ON_FACE, lift = 0 },
		{ f = n, pose = ON_FACE },
	}, { hold = true })
end

R.Names = { "stagger", "knockdown", "getup", "downed", "death" }

-- one baked clip per reaction, length and stance (stances belong to movesets: few and long-lived)
local cache = setmetatable({}, { __mode = "k" })
local NO_STANCE = {}

-- Returns a clip with clip.drop (track of studs), clip.hold (stay on the last frame) and
-- clip.alive (degrees of breath while held).
function R.clip(name, seconds, stance)
	local build = BUILD[name]
	if not build then return nil end
	stance = stance and next(stance) and stance or NO_STANCE
	local mine = cache[stance]
	if not mine then mine = {} cache[stance] = mine end
	local rate = 1
	if name == "stagger" then -- one clip for every length: played faster or slower
		rate = CFG.React.Stagger / math.clamp(seconds or CFG.React.Stagger, CFG.React.Stagger * 0.6, CFG.React.Stagger * 1.7)
		seconds = CFG.React.Stagger
	elseif name == "downed" then -- its length is its own
		seconds = nil
	end
	local id = name .. fr(seconds or 0.5)
	if not mine[id] then mine[id] = build(seconds or 0.5, stance) end
	return mine[id], rate
end

-- Makes the clips of a stance ahead of time, a few knots a frame, so that the first fall of a fight costs no frame.
local wanted, asked = {}, setmetatable({}, { __mode = "k" })
function R.prepare(stance)
	stance = stance and next(stance) and stance or NO_STANCE
	if asked[stance] then return end
	asked[stance] = true
	table.insert(wanted, stance)
	if ahead then return end
	ahead = task.spawn(function()
		task.wait() -- `ahead` is known from here
		local lengths = { stagger = CFG.React.Stagger, knockdown = CFG.React.Knockdown.fall + CFG.React.Knockdown.lie, getup = CFG.React.Knockdown.getUp, death = CFG.React.Death }
		while #wanted > 0 do
			local stanceNow = table.remove(wanted, 1)
			for _, name in ipairs(R.Names) do
				R.clip(name, lengths[name], stanceNow)
				task.wait()
			end
		end
		ahead = nil
	end)
end

return R
