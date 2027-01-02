-- Elysium: Ringbearers — keyframed clips (shared)
-- ModuleScript in ReplicatedStorage, named "Clips".
--
-- A clip is a list of keyframes (poses at frame numbers, 60 fps), tracks for
-- the weapon's roll in the fist, a body spin and the distance the body
-- travels, and markers. Server and clients sample the same clip, so what the
-- server sweeps for hits is what players see.
--
--   clip.keys   = { { f = frame, pose = { RS = {x,y,z}, ... }, ease = "out" }, ... }
--   clip.roll   = { { f, degrees } }   weapon turned about its own axis: the edge leads the cut
--   clip.yaw    = { { f, degrees } }   whole-body spin (+ = to the character's left)
--   clip.move   = { { f, studs } }     distance travelled forward so far (lunge; negative = retreat)
--   clip.side   = { { f, studs } }     the same to the right: a blow with its own way of the body (ReplicatedStorage.WeaponStyles)
--   clip.slip, clip.sheath   how the weapon leaves its place in the fist, and the scabbard its place at the belt (Clips.carried)
--   clip.settle = frames in which the body finds its guard again when nothing follows the blow
--   clip.marks  = { HitStart, HitEnd, Cancel, ChargeAt, Glint }
--   clip.len, clip.startup, clip.active, clip.recovery
--
-- Clips.bake(move, set, wdef) builds an attack clip from a move of a moveset:
-- anticipation (wind-up reached early and held: the telegraph), the strike
-- through the active frames, follow-through and recovery back to the guard.
-- No attack can skip the anticipation: startup frames are part of the format.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics"))

local Clips = {}

local ZERO = { 0, 0, 0 }

local EASE = {
	lin = function(t) return t end,
	["in"] = function(t) return t * t * t end,
	out = function(t) local u = 1 - t return 1 - u * u * u end,
	inout = function(t) return t * t * (3 - 2 * t) end,
	back = function(t) local u = t - 1 return 1 + 2.2 * u * u * u + 1.2 * u * u end,
	hold = function(t) return t >= 1 and 1 or 0 end,
}
Clips.Ease = EASE

local function round(x) return math.floor(x + 0.5) end

-- a + (b - a) * t for poses (missing joints count as zero)
function Clips.lerpPose(a, b, t, out)
	out = out or {}
	for key, v in pairs(b) do
		local u = a[key] or ZERO
		local o = out[key]
		if not o then o = { 0, 0, 0 } out[key] = o end
		o[1], o[2], o[3] = u[1] + (v[1] - u[1]) * t, u[2] + (v[2] - u[2]) * t, u[3] + (v[3] - u[3]) * t
	end
	for key, u in pairs(a) do
		if not b[key] then
			local o = out[key]
			if not o then o = { 0, 0, 0 } out[key] = o end
			o[1], o[2], o[3] = u[1] * (1 - t), u[2] * (1 - t), u[3] * (1 - t)
		end
	end
	return out
end

-- Copies `base` and lays `over` on top (whole joints). For moveset files:
-- P(stance, { RS = {...} }) keeps the stance's legs under a new arm pose.
function Clips.mix(base, over)
	local out = {}
	for k, v in pairs(base or {}) do out[k] = v end
	for k, v in pairs(over or {}) do out[k] = v end
	return out
end

-- Mirrors a pose left/right (for off-hand strikes authored on the right).
local SWAP = { RS = "LS", LS = "RS", RE = "LE", LE = "RE", RW = "LW", LW = "RW", RH = "LH", LH = "RH", RK = "LK", LK = "RK", RA = "LA", LA = "RA" }
function Clips.mirror(pose)
	local out = {}
	for k, v in pairs(pose) do
		out[SWAP[k] or k] = { v[1], -v[2], -v[3] }
	end
	return out
end

local function track(list, f)
	if not list or #list == 0 then return 0 end
	if f <= list[1][1] then return list[1][2] end
	for i = 2, #list do
		local b = list[i]
		if f <= b[1] then
			local a = list[i - 1]
			local span = b[1] - a[1]
			local t = span > 0 and (f - a[1]) / span or 1
			return a[2] + (b[2] - a[2]) * EASE[b[3] or "inout"](t)
		end
	end
	return list[#list][2]
end
Clips.track = track

---------------------------------------------------------------------------
-- FINISHED CLIPS (ReplicatedStorage.ClipBank). The motion of every move is made
-- offline by tools/animlab (animate.luau): joints that lead and follow each
-- other, planted feet, solved thrust lines and edges. Here it is only read back:
-- knots (frame numbers) and one value per knot and channel, joined by a smooth
-- cubic. `sig` is the fingerprint of the move the motion was made from; when the
-- moveset has changed since, the move is baked from its key poses instead.
---------------------------------------------------------------------------
Clips.Alphabet = "!#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{|}~"
Clips.PackHalf = 4200

local digit
local function unpackChannel(src, scale)
	if type(src) == "number" then return src ~= 0 and src * scale or nil end
	if not digit then
		digit = {}
		for i = 1, #Clips.Alphabet do digit[string.byte(Clips.Alphabet, i)] = i - 1 end
	end
	local n, base = #src / 2, #Clips.Alphabet
	local list = table.create(n)
	for i = 1, n do
		local a, b = string.byte(src, i * 2 - 1, i * 2)
		list[i] = (digit[a] * base + digit[b] - Clips.PackHalf) * scale
	end
	return list
end

-- Everything of a move the finished motion depends on, as a short number.
function Clips.signature(move, guard, wdef)
	local h = 7
	local function eat(v) h = (h * 31 + math.floor((v or 0) * 20 + 0.5)) % 2147483647 end
	local function eatPose(pose)
		for _, key in ipairs(Clips.JointOrder) do
			local v = pose and pose[key]
			if v then eat(v[1]) eat(v[2]) eat(v[3]) else eat(0.35) end
		end
	end
	for i = 1, 3 do eat(move.f[i]) end
	if move.pause then eat(move.pause) eat(move.rest) end
	eatPose(guard) eatPose(move.wind) eatPose(move.hit) eatPose(move.follow)
	for _, list in ipairs({ move.pre or {}, move.post or {} }) do
		for _, p in ipairs(list) do eat(p.at) eatPose(p.pose) end
	end
	eat(move.lunge) eat(move.lungeFrom) eat(move.retreat) eat(move.spin) eat(move.spinFrom)
	if wdef then
		eat(wdef.Reach) eat(wdef.GripRoll) eat(wdef.StrikeFrom) eat(wdef.StrikeSide and wdef.StrikeSide[1]) eat(wdef.StrikeSide and wdef.StrikeSide[2])
		if wdef.Edge then eat(wdef.Edge.X) eat(wdef.Edge.Z) end
	end
	return tostring(h)
end
Clips.JointOrder = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }
local SHOWN = table.clone(Clips.JointOrder) -- what is blended on screen: also the twist of the upper arms (Kinematics.Twist)
table.insert(SHOWN, "RT")
table.insert(SHOWN, "LT")

local function listTrack(knots, values)
	if values == nil then return nil end
	local out = table.create(#knots)
	for i, f in ipairs(knots) do out[i] = { f, type(values) == "table" and values[i] or values, "lin" } end
	return out
end

-- which knot a whole frame falls after: no search while playing
local function firstKnots(knots, len)
	local first, i = table.create(len + 1), 1
	for f = 0, len do
		while i < #knots - 1 and knots[i + 1] <= f do i += 1 end
		first[f + 1] = i
	end
	return first
end

-- Turns a bank entry into a clip. Timing, marks and lunge come from the move itself.
function Clips.fromBank(entry, move)
	local su, ac, re = move.f[1], move.f[2], move.f[3]
	local knots = entry.knots
	local clip = Clips.frameData(move)
	clip.knots, clip.tracks = knots, {}
	clip.free = entry.free -- the left hand is animated with the rest: the clients must not put it on the hilt
	for key, ch in pairs(entry.pose) do
		clip.tracks[key] = { unpackChannel(ch[1], 0.1) or 0, unpackChannel(ch[2], 0.1) or 0, unpackChannel(ch[3], 0.1) or 0 }
	end
	clip.rollK, clip.yawK = unpackChannel(entry.roll, 0.1) or 0, unpackChannel(entry.yaw, 0.2) or 0
	clip.dropK = unpackChannel(entry.drop, 0.001) or 0
	clip.drop = listTrack(knots, clip.dropK)
	clip.yaw = listTrack(knots, clip.yawK)
	clip.roll = listTrack(knots, clip.rollK)
	clip.first = firstKnots(knots, clip.len)
	if entry.settle then -- a blow of WeaponStyles carries its own way of the body
		clip.settle, clip.cut = entry.settle, entry.cut and table.find(knots, entry.cut)
		clip.move, clip.side = listTrack(knots, unpackChannel(entry.ahead, 0.005)), listTrack(knots, unpackChannel(entry.side, 0.005))
	end
	for _, name in ipairs({ "slip", "sheath" }) do
		if entry[name] then
			local tracks = table.create(6)
			for c, text in ipairs(entry[name]) do tracks[c] = listTrack(knots, unpackChannel(text, c < 4 and 0.01 or 0.1)) end
			clip[name] = tracks
		end
	end
	-- the path the server sweeps for hits: eighths of a frame through the active window
	if entry.hit then
		local path = { knots = table.create(ac * 8 + 1), tracks = {}, len = su + ac, move = clip.move, dropK = 0 }
		for q = 0, ac * 8 do path.knots[q + 1] = su + q / 8 end
		for key, ch in pairs(entry.hit.pose) do
			path.tracks[key] = { unpackChannel(ch[1], 0.1) or 0, unpackChannel(ch[2], 0.1) or 0, unpackChannel(ch[3], 0.1) or 0 }
		end
		path.rollK, path.yawK = unpackChannel(entry.hit.roll, 0.1) or 0, unpackChannel(entry.hit.yaw, 0.2) or 0
		path.first = firstKnots(path.knots, path.len)
		clip.hit = path
	end
	return clip
end

-- A clip from finished poses at the given frames (Reactions bakes its own).
function Clips.fromFrames(id, knots, poses, drops)
	local clip = { id = id, len = knots[#knots], marks = {}, knots = knots, tracks = {}, rollK = 0, yawK = 0, dropK = drops, drop = listTrack(knots, drops) }
	for _, key in ipairs(Clips.JointOrder) do
		local tr = {}
		for c = 1, 3 do
			local list, live = table.create(#knots), false
			for i, p in ipairs(poses) do
				list[i] = p[key] and p[key][c] or 0
				if list[i] ~= 0 then live = true end
			end
			tr[c] = live and list or 0
		end
		clip.tracks[key] = tr
	end
	clip.first = firstKnots(knots, clip.len)
	return clip
end

-- The breath of a body that is held on its last frame, on top of a sampled pose.
function Clips.breathe(clip, pose, over)
	local k = clip.alive and clip.alive * math.min(1, over / 40) or 0
	if k == 0 then return end
	local s = math.sin(over * 0.055) * k
	local w, n = pose.W, pose.N
	if w then w[1] += s end
	if n then n[1] -= s * 0.7 end
end

local function sampleBank(clip, f, out)
	local knots = clip.knots
	local n = #knots
	f = math.clamp(f, knots[1], clip.len)
	local i = clip.first[math.floor(f) + 1]
	while i < n - 1 and knots[i + 1] <= f do i += 1 end
	-- cubic through the four knots around f; the weights serve every channel
	local a, b = knots[i], knots[i + 1]
	local h = b - a
	local u = (f - a) / h
	local u2, u3 = u * u, u * u * u
	local h00, h10, h01, h11 = 2 * u3 - 3 * u2 + 1, u3 - 2 * u2 + u, 3 * u2 - 2 * u3, u3 - u2
	local i0, i3 = math.max(i - 1, 1), math.min(i + 2, n)
	if clip.cut then -- an arm's angles change their way of telling here while the arm stands still: nothing is joined across it
		if i == clip.cut then u2, u3, h00, h10, h01, h11 = 0, 0, 1, 0, 0, 0 end
		if i == clip.cut + 1 then i0 = i elseif i + 1 == clip.cut then i3 = i + 1 end
	end
	local s0 = i > 1 and h / (b - knots[i0]) or 0 -- ends start and stop at rest
	local s1 = i + 1 < n and h / (knots[i3] - a) or 0
	local w0, w1, w2, w3 = -h10 * s0, h00 - h11 * s1, h01 + h10 * s0, h11 * s1
	local i2 = i + 1
	for key in pairs(out) do
		if not clip.tracks[key] then out[key] = nil end
	end
	for key, tr in pairs(clip.tracks) do
		local o = out[key]
		if not o then o = { 0, 0, 0 } out[key] = o end
		for c = 1, 3 do
			local v = tr[c]
			o[c] = type(v) == "table" and v[i0] * w0 + v[i] * w1 + v[i2] * w2 + v[i3] * w3 or v
		end
	end
	local function one(v) return type(v) == "table" and v[i0] * w0 + v[i] * w1 + v[i2] * w2 + v[i3] * w3 or v end
	return out, one(clip.rollK), one(clip.yawK), track(clip.move, f), one(clip.dropK)
end

-- Fills `out` with the pose at frame f (fractions allowed).
-- Returns out, weapon roll (degrees), body yaw (degrees), distance moved (studs), sink (studs).
function Clips.sample(clip, f, out)
	out = out or {}
	if clip.tracks then return sampleBank(clip, f, out) end
	local keys = clip.keys
	local n = #keys
	f = math.clamp(f, 0, clip.len)
	local a, b = keys[1], keys[1]
	for i = 2, n do
		if f <= keys[i].f then
			a, b = keys[i - 1], keys[i]
			break
		end
		a, b = keys[i], keys[i]
	end
	local t = 1
	if b ~= a then
		local span = b.f - a.f
		t = span > 0 and (f - a.f) / span or 1
		t = EASE[b.ease or "inout"](math.clamp(t, 0, 1))
	end
	for key in pairs(out) do
		if not a.pose[key] and not b.pose[key] then out[key] = nil end
	end
	Clips.lerpPose(a.pose, b.pose, t, out)
	return out, track(clip.roll, f), track(clip.yaw, f), track(clip.move, f), track(clip.drop, f)
end

-- A plain clip from a key list: { { f, pose, ease }, ... }. opts: marks, yaw, move, roll, loop.
function Clips.make(id, keyList, opts)
	opts = opts or {}
	local keys = {}
	for _, k in ipairs(keyList) do
		table.insert(keys, { f = k.f or k[1], pose = k.pose or k[2] or {}, ease = k.ease or k[3] })
	end
	table.sort(keys, function(x, y) return x.f < y.f end)
	return {
		id = id, keys = keys, len = opts.len or keys[#keys].f, marks = opts.marks or {},
		yaw = opts.yaw, move = opts.move, roll = opts.roll, loop = opts.loop, kind = opts.kind,
	}
end

-- old swings were authored small and exaggerated at play time; keep that look
local LEGACY_EXAG = { light = { 1.3, 2.2 }, heavy = { 1.4, 2.6 }, finisher = { 1.5, 2.8 }, skill = { 1.4, 2.6 } }

local function scaleFrom(from, pose, factor)
	if factor == 1 then return pose end
	local out = {}
	for key, v in pairs(pose) do
		local b = from[key] or ZERO
		out[key] = {
			math.clamp(b[1] + (v[1] - b[1]) * factor, -200, 200),
			math.clamp(b[2] + (v[2] - b[2]) * factor, -150, 150),
			math.clamp(b[3] + (v[3] - b[3]) * factor, -150, 150),
		}
	end
	return out
end

-- pose for kinematics: joint angles plus the body yaw of the clip at that frame
local function fkPose(clip, f, scratch)
	local pose, roll, yaw = Clips.sample(clip, f, scratch)
	pose.yaw = yaw
	return pose, roll
end

local function strikerAt(clip, f, rig, wdef, src, scratch)
	local pose, roll = fkPose(clip, f, scratch)
	local base, tip, blade = KIN.striker(rig, pose, wdef, src, roll)
	pose.yaw = nil
	-- the lunge of the clip carries the whole body forward (root space: -Z)
	local d = track(clip.move, f)
	-- and the body sinks as far as its legs fold (clip.drop)
	local sink = track(clip.drop, f)
	if (d ~= 0 or sink ~= 0) and base then
		local off = Vector3.new(0, -sink, -d)
		base, tip = base + off, tip + off
	end
	return base, tip, blade
end

-- How far the lower foot hangs above where it stands with straight legs (studs):
-- a pose with folded legs must sink this far or it would hover.
local function footLift(rig, pose)
	local low = math.huge
	local was = pose.yaw
	pose.yaw = nil
	for _, key in ipairs({ "RA", "LA" }) do
		local cf = KIN.part(rig, pose, key)
		-- the sole under the toes and under the heel
		local s = rig.scale or 1
		for _, z in ipairs({ -0.45, 0.45 }) do
			low = math.min(low, (cf * Vector3.new(0, -0.15 * s, z * s)).Y)
		end
	end
	pose.yaw = was
	return low
end

-- Measures how well the weapon is presented through the active frames.
-- Returns { edge = worst edge error, thrust = worst point error, reach, height } (degrees, studs).
function Clips.measure(clip, wdef, rig)
	rig = rig or KIN.stockRig(1)
	local src = clip.src
	local res = { edge = 0, thrust = 0, reach = 0, height = 0, samples = 0 }
	if clip.type == "strike" or not clip.marks.HitStart then return res end
	local scratch = {}
	local s, e = clip.marks.HitStart, clip.marks.HitEnd
	local steps = math.max(3, (e - s) * 2)
	local list, peak = {}, 0
	for i = 0, steps do
		local f = s + (e - s) * i / steps
		local _, tip0 = strikerAt(clip, f - 0.25, rig, wdef, src, scratch)
		local _, tip1 = strikerAt(clip, f + 0.25, rig, wdef, src, scratch)
		local _, _, blade = strikerAt(clip, f, rig, wdef, src, scratch) -- the blade as it is at f, its motion around f
		if not blade then return res end
		local vel = tip1 - tip0
		local speed, err, kind = 0, 0, nil
		if clip.type == "thrust" then
			local axis = src == "Butt" and -blade.axis or blade.axis
			speed, err, kind = vel.Magnitude, KIN.angle(axis, vel), "thrust"
		elseif wdef and wdef.EdgeMode ~= "blunt" and wdef.EdgeMode ~= "point" and src ~= "Butt" then
			local across = vel - blade.axis * vel:Dot(blade.axis)
			speed, kind = across.Magnitude, "edge"
			err = math.abs((KIN.edgeRoll(blade.axis, blade.edge, vel, wdef.EdgeMode == "double")))
		else
			speed = vel.Magnitude
		end
		peak = math.max(peak, speed)
		table.insert(list, { speed, err, kind })
		local reach = math.sqrt(tip1.X * tip1.X + tip1.Z * tip1.Z)
		if reach > res.reach then res.reach, res.height = reach, tip1.Y end
	end
	-- only the frames in which the weapon really travels count: where it
	-- slows to a stop at the end of the stroke its direction means nothing
	local sum, weight = 0, 0
	for _, it in ipairs(list) do
		if it[1] > 0.02 and it[1] >= peak * 0.35 then
			res.samples += 1
			if it[3] == "edge" then res.edge = math.max(res.edge, it[2]) end
		end
		if it[3] == "thrust" then
			sum += it[2] * it[1]
			weight += it[1]
		end
	end
	-- a thrust is judged over the whole stroke: how far, on average and weighted
	-- by speed, the point's travel is off the weapon's own line
	if weight > 1e-4 then res.thrust = sum / weight end
	return res
end

-- The lowest the weapon's point gets from the strike to the end of the clip
-- (studs, root space: the ground is at -Keying.FloorDepth).
function Clips.lowest(clip, wdef, rig)
	rig = rig or KIN.stockRig(1)
	if not clip.marks.HitStart then return 0 end
	local scratch, low = {}, 0
	for f = clip.marks.HitStart, clip.len - 1 do
		local _, tip = strikerAt(clip, f, rig, wdef, clip.src, scratch)
		if tip and tip.Y < low then low = tip.Y end
	end
	return low
end

-- Turns the weapon about its own axis so the cutting edge leads through the
-- active frames (writes clip.roll).
local function solveEdge(clip, wdef, rig)
	local s, e = clip.marks.HitStart, clip.marks.HitEnd
	local double = wdef.EdgeMode == "double"
	local scratch = {}
	local samples, peak = {}, 0
	local n = math.max(3, (e - s) * 2)
	for i = 0, n do
		local f = s + (e - s) * i / n
		local _, tip0 = strikerAt(clip, f - 0.25, rig, wdef, clip.src, scratch)
		local _, tip1 = strikerAt(clip, f + 0.25, rig, wdef, clip.src, scratch)
		local _, _, blade = strikerAt(clip, f, rig, wdef, clip.src, scratch) -- the blade as it is at f, its motion around f
		local vel = tip1 - tip0
		local across = (vel - blade.axis * vel:Dot(blade.axis)).Magnitude
		peak = math.max(peak, across)
		table.insert(samples, { f, (KIN.edgeRoll(blade.axis, blade.edge, vel, double)), across })
	end
	local keys = {}
	local last
	local step = double and 180 or 360
	for _, sm in ipairs(samples) do
		local ang = sm[2]
		if sm[3] < peak * 0.2 then
			ang = last -- too slow to tell: hold the roll
		elseif last then
			-- stay on the same side as the previous key (no flips mid-cut)
			while ang - last > step / 2 do ang -= step end
			while ang - last < -step / 2 do ang += step end
		end
		if ang then
			if not last then
				for _, k in ipairs(keys) do k[2] = ang end
			end
			last = ang
		end
		table.insert(keys, { sm[1], ang or 0, "lin" })
	end
	local windAt = clip.windAt
	local roll = { { 0, 0 }, { math.max(1, windAt - 2), 0 }, { math.max(windAt, s - 1), keys[1][2], "inout" } }
	for _, k in ipairs(keys) do table.insert(roll, k) end
	table.insert(roll, { e + CFG.Keying.FollowFrames, keys[#keys][2], "lin" })
	table.insert(roll, { clip.len, 0, "inout" })
	clip.roll = roll
	local worst = 0
	for _, k in ipairs(keys) do worst = math.max(worst, math.abs(k[2])) end
	return worst
end

-- Thrusts: the point must travel along the weapon's own axis. The line of
-- the thrust is the line the hand travels (body lunge included) from the
-- chamber to the strike. On every key from the wind-up to the follow-through
-- the wrist is bent (two axes) until the weapon lies along that line, so the
-- weapon is aimed in the chamber and then driven straight down its own
-- length instead of swinging through the stroke.
-- Returns the error before and after (degrees, speed-weighted mean).
local function solveThrustOnce(clip, wdef, rig, hitKey, followKey, straighten)
	local left = clip.src == "L"
	local wristKey = left and "LW" or "RW"
	local scratch = {}
	local s, e = clip.marks.HitStart, clip.marks.HitEnd
	local function err()
		local sum, weight = 0, 0
		-- back-to-back half-frame steps: the whole path counts, nothing can hide between samples
		for i = 0, (e - s) * 2 - 1 do
			local f = s + 0.25 + i * 0.5
			local _, tip0 = strikerAt(clip, f - 0.25, rig, wdef, clip.src, scratch)
			local _, tip1 = strikerAt(clip, f + 0.25, rig, wdef, clip.src, scratch)
			local _, _, blade = strikerAt(clip, f, rig, wdef, clip.src, scratch)
			local vel = tip1 - tip0
			local axis = clip.src == "Butt" and -blade.axis or blade.axis
			local sp = vel.Magnitude
			sum += KIN.angle(axis, vel) * sp
			weight += sp
		end
		return weight > 1e-4 and sum / weight or 0
	end
	local first = err()
	-- extra keys through the stroke (same motion, sampled), so the weapon can be
	-- held on its line all the way instead of only at the ends
	do
		local add = {}
		local function want(f)
			f = round(f * 2) / 2
			for _, k in ipairs(clip.keys) do
				if k.f == f then return end
			end
			for _, k in ipairs(add) do
				if k.f == f then return end
			end
			local pose = {}
			for k, v in pairs((Clips.sample(clip, f, {}))) do pose[k] = { v[1], v[2], v[3] } end
			table.insert(add, { f = f, pose = pose, ease = "lin" })
		end
		for f = s, followKey.f - 1 do want(f) end
		-- the blow itself crosses most of its path inside one frame: half frames there too
		if straighten == 2 then
			for f = s - 0.5, hitKey.f - 0.5 do want(f) end
		end
		if #add > 0 then
			for _, k in ipairs(add) do table.insert(clip.keys, k) end
			table.sort(clip.keys, function(x, y) return x.f < y.f end)
			hitKey.ease, followKey.ease = "lin", "lin"
		end
	end
	local limit = (wdef and wdef.Class == "dagger") and 180 or 110 -- a knife turns over in the fist
	-- where the hand is at a frame, in root space, with the lunge
	local function handAt(f)
		local pose, _, yaw = Clips.sample(clip, f, scratch)
		pose.yaw = yaw
		local cf = KIN.part(rig, pose, wristKey)
		pose.yaw = nil
		return cf.Position + Vector3.new(0, -track(clip.drop, f), -track(clip.move, f))
	end
	local line = handAt(hitKey.f) - handAt(s - 1)
	if line.Magnitude < 0.15 then return first, first end
	line = line.Unit
	-- and the point should arrive in front of the body, not beside the target:
	-- the line is turned inward (at most 12 degrees) until the point lands on the centre line
	local longReach = (wdef and wdef.Reach or 3) >= 3 -- a short blade is used close, where it lands anyway
	if false and clip.src ~= "Butt" and longReach then
		local reach = (wdef and wdef.Reach or 3) * (rig.scale or 1)
		local hx = handAt(hitKey.f).X
		local centred = (line * reach + Vector3.new(-hx, 0, 0)).Unit
		local turn = KIN.angle(line, centred)
		if turn > 0.5 then line = line:Lerp(centred, math.min(1, 12 / turn)).Unit end
	end
	-- The hand itself is driven down the line. Between the chamber and the hit the
	-- blend of the two poses carries the arm round in an arc (the hand swings out and
	-- hooks back in), so on every frame of the stroke the shoulder and the elbow are
	-- eased until the hand sits on the line, as far along it as it had come.
	if straighten then
		local from = handAt(s - 1)
		local armS, armE = left and "LS" or "RS", left and "LE" or "RE"
		for _, key in ipairs(clip.keys) do
			if key.f >= s and key.f < hitKey.f then
				local pose = {}
				for k, v in pairs(key.pose) do pose[k] = { v[1], v[2], v[3] } end
				pose[armS] = pose[armS] or { 0, 0, 0 }
				pose[armE] = pose[armE] or { 0, 0, 0 }
				pose.yaw = track(clip.yaw, key.f)
				local shift = Vector3.new(0, -track(clip.drop, key.f), -track(clip.move, key.f))
				local function hand() return KIN.part(rig, pose, wristKey).Position + shift end
				local target = from + line * math.max(0, (hand() - from):Dot(line))
				local best = (hand() - target).Magnitude
				local vars = { { pose[armS], 1 }, { pose[armS], 2 }, { pose[armS], 3 }, { pose[armE], 1 } }
				local turned = { 0, 0, 0, 0 } -- an easing of the arm, never a new pose: 45 degrees a joint at most
				local step = 8
				for _ = 1, 40 do
					if best < 0.03 then break end
					local improved = false
					for vi, v in ipairs(vars) do
						for _, dir in ipairs({ 1, -1 }) do
							local d = dir * step
							local now = v[1][v[2]] + d
							if math.abs(turned[vi] + d) <= 45 and (vi < 4 or (now >= 0 and now <= 150)) then
								v[1][v[2]] = now
								local e2 = (hand() - target).Magnitude
								if e2 < best - 0.002 then
									best, improved = e2, true
									turned[vi] += d
								else
									v[1][v[2]] = now - d
								end
							end
						end
					end
					if not improved then step /= 2 end
					if step < 0.25 then break end
				end
				pose.yaw = nil
				key.pose = pose
			end
		end
	end
	local windAt = clip.windAt
	local carry -- the bend found on the previous key: neighbours stay on the same side
	for _, key in ipairs(clip.keys) do
		if key.f >= windAt and key.f <= followKey.f then
			local w = key.pose[wristKey]
			w = w and { w[1], w[2], w[3] } or { 0, 0, 0 }
			local pose = {}
			for k, v in pairs(key.pose) do pose[k] = v end
			pose[wristKey] = w
			pose.yaw = track(clip.yaw, key.f)
			local function off()
				local blade = KIN.blade(rig, pose, wdef, left and "L" or "R", 0)
				return KIN.angle(clip.src == "Butt" and -blade.axis or blade.axis, line)
			end
			local total = { 0, 0 }
			local step = 24
			if carry then
				w[1] += carry[1]
				w[2] += carry[2]
				total = { carry[1], carry[2] }
				step = 6
			else
				-- first key: try the big turns too, the descent only finds the nearest dip
				local b0, pick = off(), nil
				for _, c in ipairs({ { 90, 0 }, { -90, 0 }, { 180, 0 }, { 0, 90 }, { 0, -90 }, { 90, 90 }, { 90, -90 }, { -90, 90 }, { -90, -90 } }) do
					if math.abs(c[1]) <= limit then
						w[1] += c[1]
						w[2] += c[2]
						local e2 = off()
						if e2 < b0 - 20 then b0, pick = e2, c end
						w[1] -= c[1]
						w[2] -= c[2]
					end
				end
				if pick then
					w[1] += pick[1]
					w[2] += pick[2]
					total = { pick[1], pick[2] }
				end
			end
			local best = off()
			for _ = 1, 40 do
				local improved = false
				for axis = 1, 2 do
					for _, dir in ipairs({ 1, -1 }) do
						local d = dir * step
						if math.abs(total[axis] + d) <= limit then
							w[axis] += d
							local e2 = off()
							if e2 < best - 0.01 then
								best, improved = e2, true
								total[axis] += d
							else
								w[axis] -= d
							end
						end
					end
				end
				if best < 0.5 then break end
				if not improved then step /= 2 end
				if step < 0.25 then break end
			end
			pose.yaw = nil
			key.pose = pose
			carry = total
		end
	end
	-- refine against the measured path of the point itself
	local vars = {}
	for _, key in ipairs(clip.keys) do
		if key.f >= s - 1 and key.f <= followKey.f then table.insert(vars, key.pose[wristKey]) end
	end
	local best = err()
	local total = {}
	local step = 8
	for _ = 1, 28 do
		-- (with the hand already on the line every key is aimed: nothing left to search for)
		if best < 4 or straighten then break end
		local improved = false
		for vi, w in ipairs(vars) do
			for axis = 1, 2 do
				local id = vi * 2 + axis
				for _, dir in ipairs({ 1, -1 }) do
					local d = dir * step
					if math.abs((total[id] or 0) + d) <= 45 then
						w[axis] += d
						local e2 = err()
						if e2 < best - 0.05 then
							best, improved = e2, true
							total[id] = (total[id] or 0) + d
						else
							w[axis] -= d
						end
					end
				end
			end
		end
		if not improved then step /= 2 end
		if step < 1 then break end
	end
	return first, best
end

-- The stroke is solved with the hand eased onto the line; where that does not come
-- out clean (an arm that cannot follow the line), it is solved again as keyed and the
-- better of the two is kept.
local function solveThrust(clip, wdef, rig, hitKey, followKey)
	local function snapshot()
		local list = {}
		for i, k in ipairs(clip.keys) do list[i] = { key = k, pose = k.pose, ease = k.ease } end
		return list
	end
	local function restore(list)
		local keys = {}
		for i, it in ipairs(list) do
			it.key.pose, it.key.ease = it.pose, it.ease
			keys[i] = it.key
		end
		clip.keys = keys
	end
	local before = snapshot()
	local first, best, kept
	-- 2: hand on the line, with half-frame keys; 1: hand on the line; false: as keyed, the wrists searched
	for _, mode in ipairs({ 2, 1, false }) do
		restore(before)
		local f0 = solveThrustOnce(clip, wdef, rig, hitKey, followKey, mode)
		first = first or f0
		local got = Clips.measure(clip, wdef, rig).thrust -- judged the way the audit judges it
		if not best or got < best then best, kept = got, snapshot() end
		if best <= 12 then break end
	end
	restore(kept)
	return first, best
end

-- Keeps the weapon out of the ground. From the strike onward, wherever the
-- point sinks below the floor the arm is eased up (wrist, then elbow, then
-- shoulder), a few degrees at a time, until the point rests on the floor. Where
-- the dip falls between two keys a key is added there first. Returns how many
-- keys were lifted.
local function solveFloor(clip, wdef, rig)
	local K = CFG.Keying
	local floorY = -K.FloorDepth * (rig.scale or 1) + K.FloorClear
	local left = clip.src == "L"
	local joints = { left and "LW" or "RW", left and "LE" or "RE", left and "LS" or "RS" }
	local scratch = {}
	local lifted = 0
	local function tipY(f)
		local _, tip = strikerAt(clip, f, rig, wdef, clip.src, scratch)
		return tip and tip.Y or 0
	end
	local function lift(key)
		-- the key gets its own pose table, so a pose shared with another clip is not changed
		local pose = {}
		for k, v in pairs(key.pose) do pose[k] = { v[1], v[2], v[3] } end
		key.pose = pose
		local used = {}
		for _ = 1, K.FloorSteps do
			local y = tipY(key.f)
			if y >= floorY then break end
			local bestGain, bestJoint, bestAxis, bestDir = 0.01, nil, nil, nil
			for _, joint in ipairs(joints) do
				local v = pose[joint]
				if not v then v = { 0, 0, 0 } pose[joint] = v end
				for axis = 1, 3 do
					for _, dir in ipairs({ 1, -1 }) do
						local id = joint .. axis
						if math.abs((used[id] or 0) + dir * K.FloorStep) <= K.FloorMax then
							v[axis] += dir * K.FloorStep
							local gain = tipY(key.f) - y
							v[axis] -= dir * K.FloorStep
							if gain > bestGain then bestGain, bestJoint, bestAxis, bestDir = gain, joint, axis, dir end
						end
					end
				end
			end
			if not bestJoint then break end
			pose[bestJoint][bestAxis] += bestDir * K.FloorStep
			local id = bestJoint .. bestAxis
			used[id] = (used[id] or 0) + bestDir * K.FloorStep
		end
		lifted += 1
	end
	for _ = 1, K.FloorPasses do
		for i, key in ipairs(clip.keys) do
			if key.f >= clip.marks.HitStart and i < #clip.keys and tipY(key.f) < floorY then lift(key) end
		end
		-- the deepest point left between the keys gets a key of its own
		local worstF, worstY = nil, floorY - 0.05
		for f = clip.marks.HitStart, clip.len - 1 do
			local y = tipY(f)
			if y < worstY then worstF, worstY = f, y end
		end
		if not worstF then break end
		local exists = false
		for _, key in ipairs(clip.keys) do
			if key.f == worstF then exists = true end
		end
		if exists then break end -- already at its limit
		local pose = {}
		for k, v in pairs((Clips.sample(clip, worstF, {}))) do pose[k] = { v[1], v[2], v[3] } end
		table.insert(clip.keys, { f = worstF, pose = pose, ease = "lin" })
		table.sort(clip.keys, function(x, y) return x.f < y.f end)
	end
	return lifted
end

-- The part of a clip that is pure frame data: length, marks and the lunge in studs.
-- The frame in which the wind-up pose is reached; it is then held until the blow. move.pause
-- names that hold in frames, a move without it keeps the share every move had before.
function Clips.windAt(move)
	local su = move.f[1]
	return math.max(2, move.pause and su - move.pause or round(su * CFG.Keying.WindAt))
end

-- How far a carried thing ("slip": the weapon, "sheath": the scabbard) is from where the server hung it; nil when the clip leaves it there.
function Clips.carried(clip, f, name)
	local tracks = clip[name]
	if not tracks then return nil end
	local v = table.create(6)
	for c = 1, 6 do v[c] = track(tracks[c], f) end
	return CFrame.new(v[1], v[2], v[3]) * CFrame.Angles(math.rad(v[4]), math.rad(v[5]), math.rad(v[6]))
end

-- Does the clip wound at this frame? slack: frames more on both sides.
function Clips.wounds(clip, f, slack)
	local near = slack or 0
	for _, w in ipairs(clip.windows or {}) do
		if f >= w[1] - near and f <= w[2] + near then return true end
	end
	return clip.windows == nil and f >= clip.marks.HitStart - near and f <= clip.marks.HitEnd + near
end

function Clips.frameData(move)
	local K = CFG.Keying
	local su, ac, re = move.f[1], move.f[2], move.f[3]
	local len = su + ac + re
	local clip = {
		id = move.id, kind = move.kind, type = move.type or "slash", src = move.src,
		len = len, startup = su, active = ac, recovery = re, windAt = Clips.windAt(move),
		marks = {
			HitStart = su, HitEnd = su + ac,
			Cancel = su + ac + round(re * ((CFG.Input.DashCancelFromKind or {})[move.kind] or CFG.Input.DashCancelFrom)),
			ChargeAt = move.charge and (su - 2) or nil,
			Glint = (move.kind == "heavy" or move.kind == "skill") and 2 or nil,
		},
		charge = move.charge,
	}
	if move.windows then -- several blows in one: the frames in which each of them wounds
		clip.windows = {}
		for i, w in ipairs(move.windows) do clip.windows[i] = { su + w[1], su + w[2] } end
	end
	-- root motion: the lunge comes from the clip, in studs
	local lunge = move.lunge or 0
	local retreat = move.retreat or 0
	if lunge ~= 0 or retreat ~= 0 then
		local from = move.pause and su - 2 or round(su * (move.lungeFrom or 0.6))
		clip.move = { { 0, 0 }, { from, 0 }, { su + ac, lunge, "inout" } }
		if retreat ~= 0 then
			table.insert(clip.move, { su + ac + K.FollowFrames, lunge })
			table.insert(clip.move, { su + ac + round(re * 0.6), lunge - retreat, "out" })
		end
		table.insert(clip.move, { len, lunge - retreat })
	end
	return clip
end

-- Builds the clip of one attack.
--   move: { id, kind, type, src, f = { startup, active, recovery }, wind, hit, follow,
--           pre = { { at, pose } }, post = { { at, pose } }, lunge, lungeFrom, retreat,
--           spin, exag = { wind, follow }, charge = { max, bonus } }
--   guard: the stance the clip starts from and returns to
--   wdef: the weapon (for the edge and thrust solvers); nil skips them
function Clips.bake(move, guard, wdef)
	local K = CFG.Keying
	local su, ac, re = move.f[1], move.f[2], move.f[3]
	local len = su + ac + re
	guard = guard or {}
	local exag = move.exag or (move.legacy and (LEGACY_EXAG[move.kind] or LEGACY_EXAG.light)) or { 1, 1 }
	local wind = scaleFrom(guard, move.wind, exag[1])
	local follow = scaleFrom(move.hit, move.follow or move.hit, exag[2])
	local windAt = Clips.windAt(move)
	local hitAt = su + math.max(1, round(ac * K.HitAt))
	local followAt = su + ac + K.FollowFrames
	local settleAt = su + ac + math.max(K.FollowFrames + 2, round(re * K.SettleAt))

	local keys = { { f = 0, pose = guard } }
	for _, p in ipairs(move.pre or {}) do
		table.insert(keys, { f = math.max(1, round(windAt * p.at)), pose = p.pose, ease = p.ease or "inout" })
	end
	table.insert(keys, { f = windAt, pose = wind, ease = "out" })
	-- held anticipation: the coil keeps creeping, so the pose never freezes dead
	table.insert(keys, { f = su - 1, pose = scaleFrom(guard, wind, 1 + K.WindDrift), ease = "lin" })
	local hitKey = { f = hitAt, pose = Clips.mix(move.hit), ease = "in" }
	local followKey = { f = followAt, pose = Clips.mix(follow), ease = "out" }
	table.insert(keys, hitKey)
	table.insert(keys, followKey)
	local lastPost = followAt
	for _, p in ipairs(move.post or {}) do
		local f = su + ac + math.max(K.FollowFrames + 1, round(re * p.at))
		if f > lastPost and f < len - 2 then
			table.insert(keys, { f = f, pose = p.pose, ease = p.ease or "inout" })
			lastPost = f
		end
	end
	if settleAt > lastPost and settleAt < len - 2 then
		table.insert(keys, { f = settleAt, pose = Clips.lerpPose(followKey.pose, guard, 0.3), ease = "inout" })
	end
	table.insert(keys, { f = len, pose = guard, ease = "inout" })
	table.sort(keys, function(a, b) return a.f < b.f end)

	local clip = Clips.frameData(move)
	clip.keys = keys

	-- The legs fold in a lunge or a crouch: the body sinks so the feet stay on the
	-- ground (the root would otherwise hold its height and the feet would hang in the
	-- air). Measured against the guard the clip starts from, so nothing moves at rest.
	if move.kind ~= "air" then
		local rig = KIN.stockRig(1)
		local rest = footLift(rig, guard)
		local drop, any = {}, false
		for _, key in ipairs(keys) do
			local d = math.max(0, footLift(rig, key.pose) - rest)
			if d > 0.02 then any = true end
			table.insert(drop, { key.f, d, key.ease or "inout" })
		end
		if any then clip.drop = drop end
	end

	-- body spin
	if move.spin and move.spin ~= 0 then
		local from = move.spinFrom and round(su * move.spinFrom) or (su - 2)
		clip.yaw = { { 0, 0 }, { from, 0 }, { followAt, move.spin, "inout" } }
		if move.spin % 360 == 0 then
			table.insert(clip.yaw, { len, move.spin })
			clip.yawWrap = true -- a full turn: the end is the start
		else
			table.insert(clip.yaw, { len, 0, "inout" })
		end
	end

	-- Aim: a blow thrown from the shoulder travels beside the centre line and
	-- would pass a target standing straight ahead. The body turns the weapon
	-- shoulder in behind the blow (as a fencer or a boxer does) until the point
	-- of furthest reach lies on the centre line. Keyed, eased in through the
	-- wind-up and out through the recovery.
	clip.fix = { roll = 0, aimBefore = 0, aimAfter = 0, aim = 0 }
	if wdef and not clip.yaw then
		local rig, scratch = KIN.stockRig(1), {}
		-- a thrust is aimed by its hand (the blade lies along the lunge), other blows by their point
		local thrust = clip.type == "thrust"
		local far, left, right = nil, false, false
		for f = su, su + ac, 0.5 do
			local pose = Clips.sample(clip, f, scratch)
			local base, tip = KIN.striker(rig, pose, wdef, clip.src, 0)
			if tip then
				local aimAt = thrust and base or tip
				if not far or tip.Z < far.Z then far = Vector3.new(aimAt.X, 0, math.min(aimAt.Z, -1.6)) end
				-- a cut that already sweeps across the centre line needs no help
				for i = 0, 4 do
					local p = base:Lerp(tip, i / 4)
					if p.Z < -1.5 then
						if p.X < 0.3 then left = true end
						if p.X > -0.3 then right = true end
					end
				end
			end
		end
		if far and not (left and right) then
			local turn = math.clamp(math.deg(math.atan2(far.X, -far.Z)), -K.AimMax, K.AimMax)
			if math.abs(turn) >= K.AimMin then
				clip.fix.aim = turn
				clip.yaw = { { 0, 0 }, { round(su * 0.35), 0 }, { su, turn, "inout" }, { math.min(len - 1, su + ac + K.FollowFrames), turn }, { len, 0, "inout" } }
			end
		end
	end

	-- present the weapon correctly (Phase 0): edge leads, point follows its path
	if wdef and clip.type ~= "strike" and (clip.src == nil or clip.src == "R" or clip.src == "L" or clip.src == "Butt") then
		local rig = KIN.stockRig(1)
		local w = (clip.src == "L" and wdef.OffHand and wdef.OffHand.Weapon) or wdef
		-- nothing is driven into the ground: a thrust is lifted after its line is
		-- set, a cut before its edge is turned (the roll is solved on the final path)
		local floored = clip.kind ~= "air" and clip.src ~= "Butt"
		if clip.type == "thrust" then
			clip.fix.aimBefore, clip.fix.aimAfter = solveThrust(clip, w, rig, hitKey, followKey)
			if floored then clip.fix.floor = solveFloor(clip, w, rig) end
		else
			if floored then clip.fix.floor = solveFloor(clip, w, rig) end
			if w.EdgeMode ~= "blunt" and w.EdgeMode ~= "point" and clip.src ~= "Butt" then
				clip.fix.roll = solveEdge(clip, w, rig)
			end
		end
	end
	return clip
end

-- A looping or one-shot pose clip from a few poses at given frames (parry,
-- reactions, transitions).
function Clips.poseClip(id, frames, poses, opts)
	local keys = {}
	for i, f in ipairs(frames) do
		table.insert(keys, { f = f, pose = poses[i], ease = opts and opts.ease and opts.ease[i] or "inout" })
	end
	return Clips.make(id, keys, opts)
end

---------------------------------------------------------------------------
-- CROSSFADES. The new motion plays at once and in full; what is left of the old one
-- (how far off the body still is, and how fast it was moving) dies away on top of it.
-- Nothing freezes and nothing pops, and one motion runs into the next.
--   Clips.blendStart(r, frames, t)   something new drives the body from now on
--   Clips.blendApply(r, src, roll, yaw, drop, t)  -> pose, roll, yaw, drop to show
-- r: any table that belongs to the character; its state lives in r.blend.
---------------------------------------------------------------------------
local NOTHING = { 0, 0, 0 }
local function wrap180(a) return (a + 180) % 360 - 180 end
function Clips.blendStart(r, frames, t)
	local b = r.blend
	if not b then return end -- nothing has been shown yet
	b.fresh, b.t0, b.dur = true, t, math.max(1, frames) / CFG.FPS
end

function Clips.blendApply(r, src, roll, yaw, drop, t)
	local b = r.blend
	if not b then
		b = { out = {}, last = {}, off = {}, vel = {}, ex = { 0, 0, 0 }, exLast = { 0, 0, 0 }, exOff = { 0, 0, 0 }, exVel = { 0, 0, 0 }, t = t }
		r.blend = b
	end
	local out, last, ex, exLast = b.out, b.last, b.ex, b.exLast
	if b.fresh then
		b.fresh = nil
		local span = b.dur / math.max(b.gap or 1 / 60, 1 / 240)
		for _, key in ipairs(SHOWN) do
			local o, l, n = out[key] or NOTHING, last[key] or NOTHING, src[key] or NOTHING
			local off, vel = b.off[key], b.vel[key]
			if not off then off, vel = { 0, 0, 0 }, { 0, 0, 0 } b.off[key], b.vel[key] = off, vel end
			for c = 1, 3 do
				off[c] = o[c] - n[c]
				if math.abs(off[c]) > 270 and not (c == 3 and (key == "RS" or key == "LS")) then off[c] = wrap180(off[c]) end -- a full turn is no way to go
				vel[c] = math.clamp((o[c] - l[c]) * span, -100, 100)
			end
		end
		b.exOff[1], b.exOff[2], b.exOff[3] = wrap180(ex[1] - roll), wrap180(ex[2] - yaw), ex[3] - drop
		b.exVel[1], b.exVel[2], b.exVel[3] = math.clamp(wrap180(ex[1] - exLast[1]) * span, -100, 100), math.clamp(wrap180(ex[2] - exLast[2]) * span, -100, 100), (ex[3] - exLast[3]) * span
		b.live = true
	end
	local k0, k1 = 0, 0
	if b.live then
		local u = (t - b.t0) / b.dur
		if u >= 1 then b.live = nil else k0, k1 = (1 - u) ^ 2 * (1 + 2 * u), (1 - u) ^ 2 * u end
	end
	b.gap, b.t = t - b.t, t
	for _, key in ipairs(SHOWN) do
		local n = src[key]
		local o, l = out[key], last[key]
		if not o then o, l = { 0, 0, 0 }, { 0, 0, 0 } out[key], last[key] = o, l end
		l[1], l[2], l[3] = o[1], o[2], o[3]
		n = n or NOTHING
		if b.live then
			local off, vel = b.off[key], b.vel[key]
			for c = 1, 3 do o[c] = n[c] + off[c] * k0 + vel[c] * k1 end
		else
			o[1], o[2], o[3] = n[1], n[2], n[3]
		end
	end
	exLast[1], exLast[2], exLast[3] = ex[1], ex[2], ex[3]
	ex[1], ex[2], ex[3] = roll, yaw, drop
	if b.live then for c = 1, 3 do ex[c] += b.exOff[c] * k0 + b.exVel[c] * k1 end end
	return out, ex[1], ex[2], ex[3]
end

return Clips
