-- Elysium: Ringbearers — skeleton maths (shared)
-- ModuleScript in ReplicatedStorage, named "Kinematics".
--
-- Forward kinematics for the pose tables of WeaponAnims / Clips: given a pose
-- ({ RS = {x, y, z}, ... } in degrees, parent space) it works out where the
-- hands and the held weapon are, without touching the character. Used by
--   * the server, to sweep the blade through the active frames of an attack
--     (hitboxes come from the animation, never from parts touching),
--   * Clips.bake, to turn the weapon so its cutting edge leads every slash,
--   * the orientation audit and the debug visualiser (edge and tip path).
--
-- All results are in the space of the HumanoidRootPart (x right, y up,
-- -z forward); multiply by the root CFrame for world space.

local K = {}

-- pose key -> { child part, joint name, parent key (nil = root part) }
K.Chain = {
	R = { "LowerTorso", "Root", nil },
	W = { "UpperTorso", "Waist", "R" },
	N = { "Head", "Neck", "W" },
	RS = { "RightUpperArm", "RightShoulder", "W" },
	RE = { "RightLowerArm", "RightElbow", "RS" },
	RW = { "RightHand", "RightWrist", "RE" },
	LS = { "LeftUpperArm", "LeftShoulder", "W" },
	LE = { "LeftLowerArm", "LeftElbow", "LS" },
	LW = { "LeftHand", "LeftWrist", "LE" },
	RH = { "RightUpperLeg", "RightHip", "R" },
	RK = { "RightLowerLeg", "RightKnee", "RH" },
	RA = { "RightFoot", "RightAnkle", "RK" },
	LH = { "LeftUpperLeg", "LeftHip", "R" },
	LK = { "LeftLowerLeg", "LeftKnee", "LH" },
	LA = { "LeftFoot", "LeftAnkle", "LK" },
}

-- Joint positions of a stock R15 body at scale 1: { in the parent, in the child }.
local STOCK = {
	R = { Vector3.new(0, -1, 0), Vector3.new(0, -0.2, 0) },
	W = { Vector3.new(0, 0.2, 0), Vector3.new(0, -0.8, 0) },
	N = { Vector3.new(0, 0.8, 0), Vector3.new(0, -0.5, 0) },
	RS = { Vector3.new(1, 0.56, 0), Vector3.new(-0.5, 0.39, 0) },
	RE = { Vector3.new(0, -0.33, 0), Vector3.new(0, 0.26, 0) },
	RW = { Vector3.new(0, -0.5, 0), Vector3.new(0, 0.125, 0) },
	LS = { Vector3.new(-1, 0.56, 0), Vector3.new(0.5, 0.39, 0) },
	LE = { Vector3.new(0, -0.33, 0), Vector3.new(0, 0.26, 0) },
	LW = { Vector3.new(0, -0.5, 0), Vector3.new(0, 0.125, 0) },
	RH = { Vector3.new(0.5, -0.2, 0), Vector3.new(0, 0.42, 0) },
	RK = { Vector3.new(0, -0.4, 0), Vector3.new(0, 0.38, 0) },
	RA = { Vector3.new(0, -0.55, 0), Vector3.new(0, 0.1, 0) },
	LH = { Vector3.new(-0.5, -0.2, 0), Vector3.new(0, 0.42, 0) },
	LK = { Vector3.new(0, -0.4, 0), Vector3.new(0, 0.38, 0) },
	LA = { Vector3.new(0, -0.55, 0), Vector3.new(0, 0.1, 0) },
}

-- The grip sits in the palm; the weapon's +Y (blade) points forward out of the fist.
-- A two-handed shaft lies under both palms (deeper it runs through the left forearm); a one-handed grip sits inside the fist.
K.GRIP = CFrame.new(0, -0.25, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
K.FIST = CFrame.new(0, -0.14, 0) * CFrame.Angles(-math.pi / 2, 0, 0)

-- Where a weapon (WeaponData entry) is held in the hand. Every weapon in a hand is placed with this, on the server and here.
function K.held(wdef)
	return if wdef and not wdef.LeftHand then K.FIST else K.GRIP
end

-- Where the model is shown: a one-handed grip runs through the middle of the fist, not along its palm, and a hilt with a guard is pushed out of the fist until the guard lies against its front, else a fist
-- (in a gauntlet even more) swallows it. Looks only: what wounds, and how far it reaches, is K.held. depth: the hand's size
-- from back to front.
K.GUARD = { Sword = 0.27, Sabre = 0.24, Rapier = 0.14, Gladius = 0.2, Dagger = 0.2, WillowBlade = 0.2 } -- by model: the guard's underside, studs above the grip
K.GLOVE = 0.08 -- (proposed) how far the thickest gauntlets stand out in front of the hand
K.SEAT = CFrame.new(0, 0.13, 0) -- from the palm, where K.FIST wounds from, up into the middle of the hand
function K.shown(wdef, depth)
	if not wdef or wdef.LeftHand then return K.held(wdef) end
	local guard = K.GUARD[wdef.Model]
	return K.SEAT * K.held(wdef) * CFrame.new(0, if guard then math.max(0, depth / 2 + K.GLOVE - guard) else 0, 0)
end

local ID = CFrame.identity
local ZERO = { 0, 0, 0 }

-- Same rule as WeaponAnims.rotation: shoulders turn their sideways sweep into
-- a horizontal swing as the arm rises.
function K.rotation(key, a)
	local x, y, z = math.rad(a[1]), math.rad(a[2]), math.rad(a[3])
	if key == "RS" or key == "LS" then
		local s = math.clamp(math.sin(x), 0, 1)
		return CFrame.Angles(0, y - z * s, 0) * CFrame.Angles(x, 0, 0) * CFrame.Angles(0, 0, z * (1 - s))
	end
	return CFrame.Angles(x, y, z)
end

-- The turn of a raised upper arm about its own length, as a joint of its own in a pose ({ degrees, 0, 0 }): three angles alone cannot hold every arm
-- that points ahead. A pose without it has none.
K.Twist = { RS = "RT", LS = "LT" }

local function jointFrames(joint)
	if joint:IsA("Motor6D") then return joint.C0, joint.C1 end
	if joint.Attachment0 and joint.Attachment1 then return joint.Attachment0.CFrame, joint.Attachment1.CFrame end
	return nil
end

local stock
-- The stock skeleton at a body scale (used for baking and when a body cannot be read).
function K.stockRig(scale)
	scale = scale or 1
	if scale == 1 and stock then return stock end
	local rig = { scale = scale, body = scale, joints = {} }
	for key, v in pairs(STOCK) do
		rig.joints[key] = { p0 = CFrame.new(v[1] * scale), fix = CFrame.new(-v[2] * scale) }
	end
	if scale == 1 then stock = rig end
	return rig
end

local rigs = setmetatable({}, { __mode = "k" })
-- Reads a character's own joints once (Motor6D or AnimationConstraint).
function K.rigOf(char)
	local rig = rigs[char]
	if rig then return rig end
	rig = { joints = {}, scale = 1 }
	local ok = true
	for key, def in pairs(K.Chain) do
		local part = char:FindFirstChild(def[1])
		local joint = part and part:FindFirstChild(def[2])
		local c0, c1
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then c0, c1 = jointFrames(joint) end
		if c0 then
			-- child = parent * T(c0.p) * r * c0.rot * c1^-1   (see WeaponAnims.toJoint)
			rig.joints[key] = { p0 = CFrame.new(c0.Position), fix = c0.Rotation * c1:Inverse() }
		else
			ok = false
		end
	end
	if not ok then
		local s = 1
		pcall(function() s = char:GetScale() end)
		local st = K.stockRig(s)
		for key, j in pairs(st.joints) do
			if not rig.joints[key] then rig.joints[key] = j end
		end
	end
	local leg = rig.joints.RK.p0.Position.Magnitude + rig.joints.RA.p0.Position.Magnitude
	rig.body = math.clamp(leg / (STOCK.RK[1].Magnitude + STOCK.RA[1].Magnitude), 0.6, 1.6) -- how big this body is against the stock one (`scale` stays 1: a weapon's reach is the same in every hand)
	rigs[char] = rig
	return rig
end

-- CFrame of the part driven by `key`, in root space. cache: table reused within one pose.
local function partCF(rig, pose, key, cache)
	local c = cache[key]
	if c then return c end
	local def = K.Chain[key]
	local parent = def[3] and partCF(rig, pose, def[3], cache) or ID
	local j = rig.joints[key]
	local r = K.rotation(key, pose[key] or ZERO)
	local twist = K.Twist[key] and pose[K.Twist[key]]
	if twist then r = r * CFrame.Angles(0, math.rad(twist[1]), 0) end
	if key == "R" and pose.yaw then r = CFrame.Angles(0, math.rad(pose.yaw), 0) * r end
	c = parent * j.p0 * r * j.fix
	if key == "R" and pose.drop then c = CFrame.new(0, -pose.drop, 0) * c end
	cache[key] = c
	return c
end

function K.part(rig, pose, key)
	return partCF(rig, pose, key, {})
end

-- The weapon's grip frame in root space. hand: "R" or "L".
-- wdef: WeaponData entry, optional; roll: degrees about the blade axis.
function K.grip(rig, pose, hand, wdef, roll, cache)
	local h = partCF(rig, pose, hand == "L" and "LW" or "RW", cache or {})
	local cf = h * K.held(wdef)
	if wdef and wdef.GripCF then cf = cf * wdef.GripCF end
	if roll and roll ~= 0 then cf = cf * CFrame.Angles(0, math.rad(roll), 0) end
	return cf
end

-- Everything the hit sweep and the audit need for one pose:
-- base and tip of the striking length, blade axis, edge direction.
-- wdef: WeaponData entry (Reach, Butt, Edge, GripCF); hand "R"/"L".
function K.blade(rig, pose, wdef, hand, roll)
	local g = K.grip(rig, pose, hand, wdef, (roll or 0) + (wdef and wdef.GripRoll or 0))
	local reach = (wdef and wdef.Reach or 3) * (rig.scale or 1)
	local from = (wdef and wdef.StrikeFrom or 0.2) * reach
	local up = g.UpVector
	local edge = g:VectorToWorldSpace(wdef and wdef.Edge or Vector3.new(0, 0, -1))
	local side = wdef and wdef.StrikeSide -- { base, tip }: how far the steel stands beside the line of the grip, in studs towards the edge (an axe head, a curved blade)
	local out = edge * (rig.scale or 1)
	return {
		grip = g, base = g.Position + up * from + out * (side and side[1] or 0), tip = g.Position + up * reach + out * (side and side[2] or 0), axis = up, edge = edge,
		butt = g.Position - up * ((wdef and wdef.Butt or 0.4) * (rig.scale or 1)),
	}
end

-- A limb end in root space (fists, feet, knees, elbows strike with these).
local LIMB_END = {
	RFist = { "RW", Vector3.new(0, -0.3, 0) }, LFist = { "LW", Vector3.new(0, -0.3, 0) },
	RFoot = { "RA", Vector3.new(0, -0.1, -0.4) }, LFoot = { "LA", Vector3.new(0, -0.1, -0.4) },
	RKnee = { "RK", Vector3.new(0, 0.38, -0.2) }, LKnee = { "LK", Vector3.new(0, 0.38, -0.2) },
	RElbow = { "RE", Vector3.new(0, 0.3, 0) }, LElbow = { "LE", Vector3.new(0, 0.3, 0) },
	Head = { "N", Vector3.new(0, 0.3, -0.5) }, Shoulder = { "RS", Vector3.new(0.3, 0.3, 0) },
	Body = { "W", Vector3.new(0, 0, -0.6) },
}
function K.limb(rig, pose, name)
	local def = LIMB_END[name]
	if not def then return nil end
	local cf = partCF(rig, pose, def[1], {})
	return cf:PointToWorldSpace(def[2] * (rig.scale or 1)), cf
end

-- The striking segment of a move at a pose: { base, tip } in root space.
-- src: "R" / "L" (weapon in that hand), "Butt" (other end of a shaft), "Both" (a staff that strikes with one end, then the other), or a limb name.
function K.striker(rig, pose, wdef, src, roll)
	if src == nil or src == "R" or src == "L" then
		local b = K.blade(rig, pose, wdef, src or "R", roll)
		return b.base, b.tip, b
	elseif src == "Butt" then
		local b = K.blade(rig, pose, wdef, "R", roll)
		return b.grip.Position, b.butt, b
	elseif src == "Both" then
		local b = K.blade(rig, pose, wdef, "R", roll)
		return b.butt, b.tip, b
	elseif src == "Shield" then
		local cf = partCF(rig, pose, "LE", {})
		local c = cf:PointToWorldSpace(Vector3.new(-0.35, -0.3, -0.2) * (rig.scale or 1))
		return c - cf.UpVector * 0.9, c + cf.UpVector * 0.9
	end
	local p, cf = K.limb(rig, pose, src)
	if not p then return nil end
	local parent = partCF(rig, pose, K.Chain[LIMB_END[src][1]][3] or "R", {})
	return parent.Position:Lerp(p, 0.5), p
end

-- Two-bone leg: the hip, knee and ankle angles (degrees, pose convention) that put
-- the ankle at a spot in the hips' (LowerTorso) space, with the foot flat to the
-- body's ground. side: 1 right, -1 left. (x, y, z): the ankle from the middle of the
-- hips; pelvis: the LowerTorso's rotation in root space (nil: upright);
-- toe: degrees the heel is lifted. Plain numbers and no tables: it runs per leg per frame.
-- Returns hipX, hipZ, kneeX, ankleX, ankleZ and how far out of reach the spot is (studs).
K.Leg = { HipX = 0.5, HipY = -0.2, Thigh = 0.82, Shin = 0.93, Ankle = 0.25 }
local LEG = K.Leg
function K.legIK(side, x, y, z, pelvis, toe)
	local dx, dy, dz = x - LEG.HipX * side, y - LEG.HipY, z
	local l1, l2 = LEG.Thigh, LEG.Shin
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	local far = l1 + l2 - 0.004
	local over = 0
	if d > far then
		over = d - far
		local s = far / d
		dx, dy, dz, d = dx * s, dy * s, dz * s, far
	elseif d < 0.6 then -- folded as far as a knee goes
		local s = 0.6 / math.max(d, 1e-3)
		dx, dy, dz, d = dx * s, dy * s, dz * s, 0.6
	end
	local k = -math.acos(math.clamp((d * d - l1 * l1 - l2 * l2) / (2 * l1 * l2), -1, 1))
	local along = l1 + l2 * math.cos(k) -- down the thigh's own axis
	local behind = -l2 * math.sin(k)
	local hz = math.asin(math.clamp(dx / math.max(along, 0.35), -0.8, 0.8))
	local hx = math.atan2(dz, dy) - math.atan2(behind, -math.cos(hz) * along)
	hx = (hx + math.pi) % (2 * math.pi) - math.pi
	-- the foot stays level: straight up, seen from the shin
	local ux, uy, uz = 0, 1, 0
	if pelvis then ux, uy, uz = pelvis.RightVector.Y, pelvis.UpVector.Y, -pelvis.LookVector.Y end
	local c, s = math.cos(hx), math.sin(hx)
	uy, uz = c * uy + s * uz, c * uz - s * uy
	c, s = math.cos(hz), math.sin(hz)
	ux, uy = c * ux + s * uy, c * uy - s * ux
	c, s = math.cos(k), math.sin(k)
	uy, uz = c * uy + s * uz, c * uz - s * uy
	return math.deg(hx), math.deg(hz), math.deg(k), math.deg(math.atan2(uz, uy)) - (toe or 0), -math.deg(math.asin(math.clamp(ux, -1, 1))), over
end

-- Signed angle (degrees) to turn `edge` about `axis` so it points along `vel`
-- (only the part of vel across the blade counts). double: either edge may lead.
function K.edgeRoll(axis, edge, vel, double)
	local v = vel - axis * vel:Dot(axis)
	local e = edge - axis * edge:Dot(axis)
	if v.Magnitude < 1e-4 or e.Magnitude < 1e-4 then return 0, 0 end
	v, e = v.Unit, e.Unit
	local ang = math.deg(math.atan2(axis:Dot(e:Cross(v)), e:Dot(v)))
	if double then
		if ang > 90 then ang -= 180 elseif ang < -90 then ang += 180 end
	end
	return ang, v.Magnitude
end

-- Angle (degrees) between two directions.
function K.angle(a, b)
	if a.Magnitude < 1e-5 or b.Magnitude < 1e-5 then return 0 end
	return math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

-- Closest distance between segment p0-p1 and the vertical segment q0-q1.
function K.segDist(p0, p1, q0, q1)
	local d1, d2, r = p1 - p0, q1 - q0, p0 - q0
	local a, e, f = d1:Dot(d1), d2:Dot(d2), d2:Dot(r)
	local s, t
	if a <= 1e-8 and e <= 1e-8 then return r.Magnitude end
	if a <= 1e-8 then
		s, t = 0, math.clamp(f / e, 0, 1)
	else
		local c = d1:Dot(r)
		if e <= 1e-8 then
			t, s = 0, math.clamp(-c / a, 0, 1)
		else
			local b = d1:Dot(d2)
			local den = a * e - b * b
			s = den > 1e-8 and math.clamp((b * f - c * e) / den, 0, 1) or 0
			t = (b * s + f) / e
			if t < 0 then
				t, s = 0, math.clamp(-c / a, 0, 1)
			elseif t > 1 then
				t, s = 1, math.clamp((b - c) / a, 0, 1)
			end
		end
	end
	return ((p0 + d1 * s) - (q0 + d2 * t)).Magnitude, s, t
end

-- A one-handed blade on its way past its own arm (from the guard to the carry and back, the elbow still bent) goes round
-- the outside: the wrist turns out as far as the blade needs to clear the upper arm, and back once the arm is down. Looks only.
K.CLEAR = {
	Pad = 0.1, -- (proposed) studs kept from the arm, half a blade's width with it
	Soft = 0.5, -- (proposed) studs before the arm in which the turn begins
	Most = 84, -- degrees at most
	In = 45, Out = 11, -- how quickly it goes and comes back (per second)
	Hold = 3, -- a dash takes over only once most of its pose is there: until then the arm still comes out of the carry
}
local CLEAR = K.CLEAR
local UPPER_ARM = Vector3.new(1, 1.17, 1)
-- elbow, wrist: the two joints; grip: the weapon's frame in the hand; side: 1 right, -1 left; size: the upper arm's.
-- state holds the turn between frames (state[key]); share: how much of the turn is wanted (0 lets it go). Sets the wrist's Transform.
function K.clearArm(elbow, wrist, grip, side, size, state, key, dt, share)
	local e0, e1 = jointFrames(elbow)
	local w0, w1 = jointFrames(wrist)
	if not (e0 and w0) then return end
	local fore = e0 * elbow.Transform * e1:Inverse() * w0 -- the wrist's joint in the upper arm's space
	local goal = 0
	share = math.min(share * CLEAR.Hold, 1)
	if share > 0 then
		local g = fore * wrist.Transform * w1:Inverse() * grip
		local half = (size or UPPER_ARM) / 2 + Vector3.one * CLEAR.Pad
		local p, b = g.Position, g.UpVector
		local flat = math.sqrt(b.Y * b.Y + b.Z * b.Z)
		if flat > 0.05 then
			-- where the blade, seen from the side, runs into the arm and out of it again
			local y, z = b.Y / flat, b.Z / flat
			local t0, t1 = 0, 3
			local function slab(at, way, h)
				if math.abs(way) < 1e-3 then
					if math.abs(at) > h then t1 = -1 end
					return
				end
				local a, c = (-h - at) / way, (h - at) / way
				t0, t1 = math.max(t0, math.min(a, c)), math.min(t1, math.max(a, c))
			end
			slab(p.Y, y, half.Y)
			slab(p.Z, z, half.Z)
			local through = t1 - t0
			if through > 0 then
				local out = math.max(0, half.X - p.X * side)
				local need = math.deg(math.atan2(out, math.max(t0, 0.02))) - math.deg(math.atan2(b.X * side, flat))
				local k = math.clamp(through / CLEAR.Soft, 0, 1)
				goal = math.clamp(need, 0, CLEAR.Most) * k * k * (3 - 2 * k) * share
			end
		end
	end
	local was = state[key] or 0
	local turn = was + (goal - was) * (1 - math.exp(-dt * (if goal > was then CLEAR.In else CLEAR.Out)))
	state[key] = turn
	if turn < 0.1 then return end
	local b = (fore * wrist.Transform * w1:Inverse() * grip).UpVector
	local axis = b:Cross(Vector3.xAxis * side)
	if axis.Magnitude < 1e-3 then return end
	local spin = fore.Rotation
	wrist.Transform = spin:Inverse() * CFrame.fromAxisAngle(axis.Unit, math.rad(turn)) * spin * wrist.Transform
end

-- The point (or the butt) of a carried weapon stays above the ground: where it would dig in, the wrist lifts it just far enough,
-- in the direction it already lies. Follows the pose exactly, so nothing lags or springs. Looks only.
K.FLOOR = {
	Gap = 0.12, -- (proposed) studs kept above the ground
	Soft = 0.3, -- (proposed) studs before that in which the lift begins
	Trail = 0.15, -- a blade that hangs straight down is lifted towards the back
	Ease = 9, -- how quickly it is let go and taken up when an attack takes the hand (per second)
}
local FLOOR = K.FLOOR
-- fore: the forearm's frame in the world; grip: the weapon's frame in the hand; tip, butt: how far it reaches either way;
-- ground: the height under the feet; back: the way behind the body. state[key] holds the share between frames.
function K.clearFloor(fore, wrist, grip, tip, butt, ground, back, state, key, dt, share, moving)
	local on = state[key] or 0
	on += (share - on) * (1 - math.exp(-dt * FLOOR.Ease))
	state[key] = on
	local w0, w1 = jointFrames(wrist)
	if on < 0.01 or not w0 then return end
	local pre = fore * w0
	local g = pre * wrist.Transform * w1:Inverse() * grip
	local b, long = g.UpVector, tip
	if b.Y > 0 then b, long = -b, butt end
	local short = ground + FLOOR.Gap - (g.Position.Y + b.Y * long) -- studs the end is too low
	if short <= -FLOOR.Soft or long < 0.1 then return end
	local lift = if short < FLOOR.Soft then (short + FLOOR.Soft) ^ 2 / (4 * FLOOR.Soft) else short
	if long ~= tip and not moving then lift *= math.clamp((0.9 + b.Y) / 0.3, 0, 1) end -- a shaft held upright stands on its butt
	local y = math.clamp(b.Y + lift * on / long, -1, 0.2)
	local flat = Vector3.new(b.X, 0, b.Z) + back * (if long == tip then FLOOR.Trail else -FLOOR.Trail)
	if y <= b.Y or flat.Magnitude < 1e-3 then return end
	local to = flat.Unit * math.sqrt(1 - y * y) + Vector3.yAxis * y
	local axis = b:Cross(to)
	if axis.Magnitude < 1e-3 then return end
	local spin = pre.Rotation
	wrist.Transform = spin:Inverse() * CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, b:Dot(to))) * spin * wrist.Transform
end

local LEFT_ARM, RIGHT_ARM = { "R", "W", "LS", "LE" }, { "R", "W", "RS", "RE" }
-- How much of the lift a weapon gets: long two-handed ones are led by the body in a dash. long: a vault or slide whose own
-- arm holds the weapon (Locomotion.LongArm); a shaft is kept off the ground there too, a great blade on the shoulder is left alone.
function K.floorShare(wdef, full, long)
	if not wdef.LeftHand then return 1 end
	return if long and wdef.Carry ~= "greatsword" then 1 else 1 - full
end

-- The forearm's frame in the world from this frame's joints (the parts still stand where the last frame left them).
function K.forearm(root, joints, left)
	local cf = root.CFrame
	for _, key in ipairs(if left then LEFT_ARM else RIGHT_ARM) do
		local j = joints[key]
		local c0, c1
		if j then c0, c1 = jointFrames(j) end
		if not c0 then return nil end
		cf = cf * c0 * j.Transform * c1:Inverse()
	end
	return cf
end

-- The right hand as the chest holds it in this very frame (the parts themselves still stand where the last one left them). joints: the rig's own, by key.
function K.handOnChest(joints)
	local cf = CFrame.identity
	for _, key in ipairs({ "RS", "RE", "RW" }) do
		local j, c0, c1 = joints[key], nil, nil
		if j then c0, c1 = jointFrames(j) end
		if not c0 then return nil end
		cf = cf * c0 * j.Transform * c1:Inverse()
	end
	return cf
end

return K
