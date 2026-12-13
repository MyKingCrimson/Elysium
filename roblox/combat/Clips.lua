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

-- Fills `out` with the pose at frame f (fractions allowed).
-- Returns out, weapon roll (degrees), body yaw (degrees), distance moved (studs).
function Clips.sample(clip, f, out)
	out = out or {}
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
	return out, track(clip.roll, f), track(clip.yaw, f), track(clip.move, f)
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
	return base, tip, blade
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
	for i = 0, steps do
		local f = s + (e - s) * i / steps
		local _, tip0 = strikerAt(clip, f - 0.25, rig, wdef, src, scratch)
		local _, tip1, blade = strikerAt(clip, f + 0.25, rig, wdef, src, scratch)
		if not blade then return res end
		local vel = tip1 - tip0
		if vel.Magnitude > 0.02 then
			res.samples += 1
			if clip.type == "thrust" then
				local axis = src == "Butt" and -blade.axis or blade.axis
				res.thrust = math.max(res.thrust, KIN.angle(axis, vel))
			elseif wdef and wdef.EdgeMode ~= "blunt" and wdef.EdgeMode ~= "point" then
				local ang = KIN.edgeRoll(blade.axis, blade.edge, vel, wdef.EdgeMode == "double")
				res.edge = math.max(res.edge, math.abs(ang))
			end
		end
		local reach = math.sqrt(tip1.X * tip1.X + tip1.Z * tip1.Z)
		if reach > res.reach then res.reach, res.height = reach, tip1.Y end
	end
	return res
end

-- Turns the weapon about its own axis so the cutting edge leads through the
-- active frames (writes clip.roll).
local function solveEdge(clip, wdef, rig)
	local s, e = clip.marks.HitStart, clip.marks.HitEnd
	local double = wdef.EdgeMode == "double"
	local scratch = {}
	local keys = {}
	local last = 0
	for i = 0, 3 do
		local f = s + (e - s) * i / 3
		local _, tip0 = strikerAt(clip, f - 0.25, rig, wdef, clip.src, scratch)
		local _, tip1, blade = strikerAt(clip, f + 0.25, rig, wdef, clip.src, scratch)
		local ang = KIN.edgeRoll(blade.axis, blade.edge, tip1 - tip0, double)
		-- stay on the same side as the previous key (no flips mid-cut)
		local step = double and 180 or 360
		while ang - last > step / 2 do ang -= step end
		while ang - last < -step / 2 do ang += step end
		last = ang
		table.insert(keys, { f, ang, "lin" })
	end
	local windAt = round(clip.startup * CFG.Keying.WindAt)
	local roll = { { 0, 0 }, { math.max(1, windAt - 2), 0 }, { math.max(windAt, s - 1), keys[1][2], "inout" } }
	for _, k in ipairs(keys) do table.insert(roll, k) end
	table.insert(roll, { e + CFG.Keying.FollowFrames, keys[#keys][2], "lin" })
	table.insert(roll, { clip.len, 0, "inout" })
	clip.roll = roll
	local worst = 0
	for _, k in ipairs(keys) do worst = math.max(worst, math.abs(k[2])) end
	return worst
end

-- Bends the wrist of the hit and follow keys so the point travels along its
-- own axis on a thrust. Returns the degrees of correction applied.
local function solveThrust(clip, wdef, rig, hitKey, followKey)
	local wristKey = clip.src == "L" and "LW" or "RW"
	local scratch = {}
	local f = (clip.marks.HitStart + clip.marks.HitEnd) / 2
	local function err()
		local _, tip0 = strikerAt(clip, f - 0.5, rig, wdef, clip.src, scratch)
		local _, tip1, blade = strikerAt(clip, f + 0.5, rig, wdef, clip.src, scratch)
		local axis = clip.src == "Butt" and -blade.axis or blade.axis
		return KIN.angle(axis, tip1 - tip0)
	end
	local function wrist(key)
		local w = key.pose[wristKey]
		if not w then w = { 0, 0, 0 } key.pose[wristKey] = w else w = { w[1], w[2], w[3] } key.pose[wristKey] = w end
		return w
	end
	local wh, wf = wrist(hitKey), wrist(followKey)
	local best = err()
	local first = best
	local total = { 0, 0 }
	local step = 8
	for _ = 1, 14 do
		local improved = false
		for axis = 1, 2 do
			for _, dir in ipairs({ 1, -1 }) do
				local d = dir * step
				if math.abs(total[axis] + d) <= 40 then
					wh[axis] += d
					wf[axis] += d
					local e2 = err()
					if e2 < best - 0.05 then
						best = e2
						total[axis] += d
						improved = true
					else
						wh[axis] -= d
						wf[axis] -= d
					end
				end
			end
		end
		if not improved then step /= 2 end
		if step < 0.5 then break end
	end
	return first, best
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
	local windAt = math.max(2, round(su * K.WindAt))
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

	local clip = {
		id = move.id, kind = move.kind, type = move.type or "slash", src = move.src,
		keys = keys, len = len, startup = su, active = ac, recovery = re,
		marks = {
			HitStart = su, HitEnd = su + ac,
			Cancel = su + ac + round(re * CFG.Input.DashCancelFrom),
			ChargeAt = move.charge and (su - 2) or nil,
			Glint = (move.kind == "heavy" or move.kind == "skill") and 2 or nil,
		},
		charge = move.charge,
	}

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

	-- root motion: the lunge comes from the clip, in studs
	local lunge = move.lunge or 0
	local retreat = move.retreat or 0
	if lunge ~= 0 or retreat ~= 0 then
		local from = round(su * (move.lungeFrom or 0.6))
		clip.move = { { 0, 0 }, { from, 0 }, { su + ac, lunge, "inout" } }
		if retreat ~= 0 then
			table.insert(clip.move, { su + ac + K.FollowFrames, lunge })
			table.insert(clip.move, { su + ac + round(re * 0.6), lunge - retreat, "out" })
		end
		table.insert(clip.move, { len, lunge - retreat })
	end

	-- present the weapon correctly (Phase 0): edge leads, point follows its path
	clip.fix = { roll = 0, aimBefore = 0, aimAfter = 0 }
	if wdef and clip.type ~= "strike" and (clip.src == nil or clip.src == "R" or clip.src == "L" or clip.src == "Butt") then
		local rig = KIN.stockRig(1)
		local w = (clip.src == "L" and wdef.OffHand and wdef.OffHand.Weapon) or wdef
		if clip.type == "thrust" then
			clip.fix.aimBefore, clip.fix.aimAfter = solveThrust(clip, w, rig, hitKey, followKey)
		elseif w.EdgeMode ~= "blunt" and w.EdgeMode ~= "point" and clip.src ~= "Butt" then
			clip.fix.roll = solveEdge(clip, w, rig)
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

return Clips
