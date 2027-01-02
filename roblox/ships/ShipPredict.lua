--!strict
-- Purpose: the helm's own copy of the ship: moves at once, takes the server's word, never jumps for the eye.
-- Dependencies: ShipConfig, ShipSim, ShipWhirl.
-- Public: ShipPredict.new(state, sea, wind), :steer(input), :frame(now, dt) -> pose, :server(packed, mods, inputLag, steering?), :fall(at).
--
-- The server's state is older than ours by half a round trip. We remember where we had
-- her at that moment. The same: nothing to do. A little off: the difference is added to
-- what we have now. Far off, or my own hand is on the wheel: we start again from the
-- server's state and replay our inputs up to now. What the eye sees of it fades over EaseSeconds.

local ShipConfig = require("./ShipConfig")
local ShipSim = require("./ShipSim")
local ShipWhirl = require("./ShipWhirl")

local exp, abs, min, sqrt, sin = math.exp, math.abs, math.min, math.sqrt, math.sin
local DT = ShipConfig.Sim.Step
local Net = ShipConfig.Net
local KEEP = 60 -- inputs and places remembered: two seconds
-- In the order of ShipSim.pack, after the time: how far apart two runs may be and still be the same one (studs, radians, studs/s, radians/s, sail, rudder)
local STATE = { "x", "y", "z", "yaw", "pitch", "roll", "u", "w", "vy", "r", "vp", "vr", "sail", "rudder" }
local SAME = { 0.05, 0.04, 0.05, 0.0008, 0.0008, 0.0008, 0.05, 0.05, 0.06, 0.002, 0.003, 0.003, 0.01, 0.01 }
local ADDS = { studs = 5, turn = 0.15 } -- up to here the difference is added; beyond it she is worked out again

export type Pose = { x: number, y: number, z: number, yaw: number, pitch: number, roll: number }
export type Predict = any

local ShipPredict = {}
ShipPredict.__index = ShipPredict

local FIELDS = { "x", "y", "z", "yaw", "pitch", "roll" }

function ShipPredict.new(state: ShipSim.State, sea: ShipSim.Sea, wind: () -> ShipSim.Wind): Predict
	local last = {}
	for _, k in FIELDS do
		last[k] = (state :: any)[k]
	end
	return setmetatable({
		sim = state, sea = sea, wind = wind, input = { sail = 0, rudder = 0, brace = false }, log = {},
		off = { x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0 }, before = last, pose = table.clone(last), jumps = 0,
		kept = {} :: { any }, replays = 0, added = 0,
	}, ShipPredict)
end

function ShipPredict.steer(self: Predict, sail: number, rudder: number, brace: boolean)
	local i = self.input
	i.sail, i.rudder, i.brace = sail, rudder, brace
end

local function stepOnce(self: Predict, input: any)
	local s = self.sim
	local b = self.before
	b.x, b.y, b.z, b.yaw, b.pitch, b.roll = s.x, s.y, s.z, s.yaw, s.pitch, s.roll
	ShipSim.step(s, input, self.sea, self.wind(), DT)
	local k = math.round(s.t / DT) -- key(s.t)
	local was = self.kept[k % KEEP]
	if not was then
		was = table.create(#STATE, 0)
		self.kept[k % KEEP] = was
	end
	was.k = k
	for n, f in STATE do
		was[n] = s[f]
	end
end

local function key(t: number): number
	return math.round(t / DT)
end

-- The server's word beside what we had at the same moment. True when that settles it.
local function settled(self: Predict, packed: { number }, steering: boolean?): boolean
	local s = self.sim
	local from, till = key(packed[1]), key(s.t)
	local was = self.kept[from % KEEP]
	if not was or was.k ~= from or till - from >= KEEP then
		return false
	end
	local same = true
	for n, near in SAME do
		if abs(packed[n + 1] - was[n]) > near then
			same = false
			break
		end
	end
	if same then
		return true
	elseif steering -- her input reaches the server later than it reaches us: only a run with that lag in it can tell
		or abs(packed[2] - was[1]) + abs(packed[3] - was[2]) + abs(packed[4] - was[3]) > ADDS.studs or abs(packed[5] - was[4]) > ADDS.turn then
		return false
	end
	self.added += 1
	local before, off = self.before, self.off
	for n, f in STATE do
		local d = packed[n + 1] - was[n]
		s[f] += d
		if off[f] then
			before[f] += d
			off[f] -= d -- the eye sees none of it at once
		end
		-- what we remember since then moves along, or the next word would bring the same difference again
		for k = from, till do
			local then_ = self.kept[k % KEEP]
			if then_ and then_.k == k then
				then_[n] += d
			end
		end
	end
	s.sail, s.rudder = math.clamp(s.sail, 0, ShipConfig.MostSail), math.clamp(s.rudder, -1, 1)
	return true
end

-- Once per drawn frame. The pose lies between two steps, so 144 Hz screens see smooth motion from a 30 Hz sim.
function ShipPredict.frame(self: Predict, now: number, dt: number): Pose
	local s = self.sim
	if self.gone then -- over the brim of a whirlpool: she falls, nothing carries her
		local k = math.max(now - self.gone, 0)
		local p = self.pose
		p.x, p.y, p.z, p.yaw, p.pitch, p.roll = ShipWhirl.falling(self.plunge, k)
		return p
	end
	local n = 0
	while s.t < now and n < ShipConfig.Sim.MaxSteps do
		local k = key(s.t)
		self.log[k % KEEP] = { k = k, sail = self.input.sail, rudder = self.input.rudder, brace = self.input.brace }
		stepOnce(self, self.input)
		n += 1
	end
	local a = math.clamp(1 - (s.t - now) / DT, 0, 1)
	local fade = exp(-dt * 3 / Net.EaseSeconds)
	local pose, off, before = self.pose, self.off, self.before
	for _, f in FIELDS do
		off[f] *= fade
		pose[f] = before[f] + (s[f] - before[f]) * a + off[f]
	end
	if self.sea.whirl then
		local r, foam, sx, sz = self.sea.whirl(pose.x, pose.z, now)
		if r then -- her timbers shake; for the eye alone
			local k = ShipWhirl.shudder(r, foam, sx, sz, ShipSim.forward(pose.yaw))
			pose.y += 0.16 * k * sin(now * 41) * (0.6 + 0.4 * sin(now * 5.3))
			pose.pitch += 0.0035 * k * sin(now * 37 + 1)
			pose.roll += 0.007 * k * sin(now * 46 + 2)
		end
	end
	return pose
end

function ShipPredict.fall(self: Predict, at: number)
	local p, s = self.pose, self.sim
	-- as she is seen now, so that nothing jumps
	self.gone, self.plunge = at, ShipWhirl.plunge(self.sea, { x = p.x, y = p.y, z = p.z, yaw = p.yaw, pitch = p.pitch, roll = p.roll, u = s.u, t = s.t })
end

-- The server's word. `lag`: seconds its input was behind ours when it wrote this state.
function ShipPredict.server(self: Predict, packed: { number }, mods: any?, lag: number?, steering: boolean?)
	if self.gone then
		return
	end
	local s = self.sim
	local now = s.t
	if mods then
		s.mods = mods
	end
	if settled(self, packed, steering) then
		return
	end
	self.replays += 1
	local old = { x = s.x, y = s.y, z = s.z, yaw = s.yaw, pitch = s.pitch, roll = s.roll }
	ShipSim.unpack(s, packed)
	local late = math.round((lag or 0) / DT)
	local steps = min(math.round((now - s.t) / DT), KEEP - 1)
	for _ = 1, steps do
		local k = key(s.t) - late
		local i = self.log[k % KEEP]
		stepOnce(self, i and i.k == k and i or self.input)
	end
	local dx, dz = old.x - s.x, old.z - s.z
	local off = self.off
	if sqrt(dx * dx + dz * dz) > Net.SnapStuds then
		self.jumps += 1
		for _, f in FIELDS do
			off[f] = 0
		end
		return
	end
	for _, f in FIELDS do
		local d = old[f] - (s :: any)[f]
		off[f] += d
	end
	-- `before` belongs to the new run already; only the offset carries the old picture over
	self.worst = math.max(self.worst or 0, abs(dx) + abs(dz))
end

return ShipPredict
