-- Elysium: Ringbearers - mane, tail and forelock springs (client)
-- Every lock of hair is a chain of Motor6Ds named Hair_<link> (HorseLook builds
-- them). Each link is a damped spring that leans with the air the horse runs
-- through (its own speed plus Workspace.GlobalWind), its acceleration and
-- turning, and the bounce of the gait. Children follow their parent a beat
-- late, so a tail streams and settles instead of swinging as one stick.
-- Joint frames are aligned with the horse, so a rotation about X is fore and
-- aft (negative = back) and about Z is side to side.
local G = {}

G.Config = {
	range = 80,        -- no simulation further than this from the camera
	-- per kind of lock: stiffness, damping, how far air leans it (deg per stud/s),
	-- how far acceleration throws it (deg per stud/s^2), bounce (deg per stud of body bob),
	-- rest angles and limits (deg)
	-- The air leans hair back toward "stream", easing in (airRef = studs/s for about
	-- two thirds of it), so a gallop streams the tail out behind instead of flipping
	-- it up. Only the first link takes the full lean; links further down add
	-- "childAir" of it, so the chain stays a gentle curve rather than adding up.
	kinds = {
		tail   = { k = 30, c = 7.5, stream = 38, airRef = 30, side = 0.5, childAir = 0.18, accel = 0.5, bounce = 55, rest = { 0, 0 }, limitX = { -58, 22 }, limitZ = 35, follow = 0.6 },
		mane   = { k = 55, c = 8, stream = 34, airRef = 28, side = 0.45, childAir = 0.25, accel = 0.4, bounce = 80, rest = { 0, 0 }, limitX = { -50, 20 }, limitZ = 35, follow = 0.5 },
		stiff  = { k = 120, c = 14, stream = 8, airRef = 30, side = 0.12, childAir = 0.3, accel = 0.15, bounce = 25, rest = { 0, 0 }, limitX = { -14, 8 }, limitZ = 10, follow = 0.3 },  -- braids, roached and wild manes
		lock   = { k = 70, c = 9, stream = 22, airRef = 25, side = 0.3, childAir = 0.3, accel = 0.35, bounce = 60, rest = { 0, 0 }, limitX = { -35, 25 }, limitZ = 25, follow = 0.4 },  -- forelock
	},
}
local Cf = G.Config

local function kindOf(name)
	if name:match("^Hair_T[FK]") then return "tail" end
	if name:match("^Hair_TB") then return "stiff" end
	if name:match("^Hair_MF") then return "mane" end
	if name == "Hair_FK" then return "lock" end
	return "stiff"
end

local state = {}
function G.forget(h) state[h] = nil end

local function setup(horse)
	local st = { links = {}, lastV = Vector3.zero, lastBob = 0 }
	local byPart = {}
	for _, m in ipairs(horse:GetDescendants()) do
		if m:IsA("Motor6D") and m.Name:sub(1, 5) == "Hair_" then
			local L = { m = m, kind = Cf.kinds[kindOf(m.Name)], a = { 0, 0 }, v = { 0, 0 } }
			table.insert(st.links, L)
			byPart[m.Part1] = L
		end
	end
	-- parents first, so a child can read its parent's swing this frame
	for _, L in ipairs(st.links) do L.parent = byPart[L.m.Part0] end
	local function depth(L) local d = 0 while L.parent do d += 1 L = L.parent end return d end
	table.sort(st.links, function(a, b) return depth(a) < depth(b) end)
	state[horse] = st
	return st
end

function G.step(horse, dt, dist)
	if dist > Cf.range then return end
	local root = horse:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local st = state[horse] or setup(horse)
	if #st.links == 0 then return end
	dt = math.min(dt, 1 / 30)

	local cf = root.CFrame
	local vel = root.AssemblyLinearVelocity
	local acc = (vel - st.lastV) / math.max(dt, 1e-3)
	st.lastV = vel
	local air = cf:VectorToObjectSpace(workspace.GlobalWind - vel)   -- the air going past, in horse space
	local la = cf:VectorToObjectSpace(acc)
	local yawRate = root.AssemblyAngularVelocity.Y
	local body = horse:FindFirstChild("Body")
	local bob = body and (body.Position.Y - root.Position.Y) or 0
	local bobV = (bob - st.lastBob) / math.max(dt, 1e-3)
	st.lastBob = bob
	local t = os.clock()

	for _, L in ipairs(st.links) do
		local K = L.kind
		-- air from ahead (+Z in horse space) blows the hair back (negative X angle),
		-- easing toward its stream angle; links below the first add only a little
		local share = L.parent and K.childAir or 1
		local stream = K.stream * (1 - math.exp(-math.max(0, air.Z) / K.airRef))
		local sideAir = math.clamp(air.X, -K.airRef, K.airRef) * K.side
		local tx = K.rest[1] - stream * share + math.clamp(la.Z, -40, 40) * K.accel * 0.4 * share - bobV * K.bounce * 0.01
		local tz = K.rest[2] + (sideAir - math.clamp(la.X, -40, 40) * K.accel * 0.5 + math.clamp(yawRate, -3, 3) * 6) * share
		-- a little life when still: the wind's flutter
		tx += math.sin(t * 2.1 + #L.m.Name) * 1.5
		tz += math.sin(t * 1.7 + #L.m.Name * 0.7) * 1.5
		if not L.parent and K == Cf.kinds.tail or (not L.parent and L.m.Name:match("^Hair_T")) then
			-- the dock: carried by the gait (lift at speed, swish when standing)
			tx -= (horse:GetAttribute("TailLift") or 0)
			tz += (horse:GetAttribute("TailSway") or 0)
		end
		if L.parent then
			-- lag behind the parent link: when it swings, this one is left behind
			tx -= L.parent.v[1] * K.follow * 0.06
			tz -= L.parent.v[2] * K.follow * 0.06
		end
		for i, target in ipairs({ tx, tz }) do
			local f = (target - L.a[i]) * K.k - L.v[i] * K.c
			L.v[i] += f * dt
			L.a[i] += L.v[i] * dt
		end
		L.a[1] = math.clamp(L.a[1], K.limitX[1], K.limitX[2])
		L.a[2] = math.clamp(L.a[2], -K.limitZ, K.limitZ)
		L.m.Transform = CFrame.Angles(math.rad(L.a[1]), 0, math.rad(L.a[2]))
	end
end

return G
