-- Somebody at the edge of the water: swimming (DiveMove, SwimPose), hauling out, standing up out of the crawl, wading, running, diving in flat (WaterEdge, Locomotion).
local EDGE, MOVE, POSE, RULES, ANIMS = require({ __mod = "WaterEdge" }), require({ __mod = "DiveMove" }), require({ __mod = "SwimPose" }), require({ __mod = "DiveRules" }), require({ __mod = "WeaponAnims" })
local ENTER, LEAVE, G = 4.2, 3.4, 196.2
Swimmer = {}
Swimmer.__index = Swimmer
function Swimmer.new(pos, yaw)
	local w = setmetatable({}, Swimmer)
	w.body, w.pos, w.yaw, w.vel = Body.new(nil), pos, yaw, Vector3.zero
	w.body:setStance("Idle")
	w.move, w.pose = MOVE.new(), POSE.new()
	w.pose.seed = 3
	w.move.yaw, w.move.pitch = yaw, 1.5
	w.how, w.since, w.turn, w.dry, w.steps = "swim", 0, 0, false, {}
	w.body.opts.onFoot = function(side, x, z, y, kind, k) table.insert(w.steps, { w.time, x, y - 3, z, k or 1 }) end
	w.time = 0
	return w
end
-- what was shown a moment ago fades out under what comes next
function Swimmer:keep(seconds)
	self.old, self.oldRoot, self.oldT, self.oldFor = {}, self.body.root.CFrame, 0, seconds
	for _, key in self.body.ORDER do self.old[key] = self.body.joints[key].Transform end
end
function Swimmer:mix(dt)
	if not self.old then return end
	self.oldT += dt
	local k = self.oldT / self.oldFor
	if k >= 1 then self.old = nil return end
	k = k * k * (3 - 2 * k)
	for _, key in self.body.ORDER do local j = self.body.joints[key] j.Transform = self.old[key]:Lerp(j.Transform, k) end
end
function Swimmer:show(p, root)
	local b = self.body
	b.root.CFrame = root
	for _, key in b.ORDER do b.joints[key].Transform = ANIMS.toJoint(b.joints[key], p[key] or { 0, 0, 0 }) end
end
-- ask: { x, z = the way, strong, stop, climb, jump, speed }
function Swimmer:step(dt, ask)
	self.time += dt
	self.since += dt
	local b, m, p = self.body, self.move, self.pos
	local surface, ground = self.surface(p.X, p.Z, self.time), self.ground(p.X, p.Z)
	local go = ask.stop and 0 or 1
	if self.how == "swim" then
		if surface - ground < LEAVE and p.Y - ground < 4.4 then
			self:keep(EDGE.CFG.StandSeconds)
			self.how, self.since, self.yaw, self.vel = "stand", 0, m.yaw, Vector3.new(m.vx, 0, m.vz)
			b.loco.phase = 0
			return self:step(dt, ask)
		end
		if ask.climb then
			local ahead = Vector3.new(-math.sin(m.yaw), 0, -math.cos(m.yaw))
			local q = p
			for i = 1, 60 do q += ahead * 0.1 if self.ground(q.X, q.Z) > surface + 0.4 then break end end
			self:keep(0.2)
			self.how, self.since = "climb", 0
			self.climb = EDGE.climb(p, Vector3.new(q.X, self.ground(q.X, q.Z), q.Z), m.yaw, 3, m.pitch)
			return self:step(dt, ask)
		end
		local e = 6
		local sx, sz = (self.surface(p.X + e, p.Z, self.time) - self.surface(p.X - e, p.Z, self.time)) / 12, (self.surface(p.X, p.Z + e, self.time) - self.surface(p.X, p.Z - e, self.time)) / 12
		local env = { y = p.Y, surface = surface, level = surface, slope = math.sqrt(sx * sx + sz * sz), slopeX = 0, slopeZ = 0, cx = 0, cz = 0, hx = 0, hz = 0, floor = ground, load = 0, armour = 0, extra = 0, speed = 1, stone = false }
		local was = m.yaw
		local vx, vy, vz = MOVE.step(m, { x = ask.x * go, y = 0, z = ask.z * go, strong = ask.strong, kick = false, down = false }, env, dt)
		self.pos += Vector3.new(vx, vy, vz) * dt
		local rate = ((m.yaw - was + math.pi) % (2 * math.pi) - math.pi) / dt
		self.turn += (math.clamp(rate / 2.5, -1, 1) - self.turn) * (1 - math.exp(-5 * dt))
		local pose = POSE.update(self.pose, dt, { mode = m.mode, phase = m.phase, speed = math.sqrt(vx * vx + vy * vy + vz * vz), turn = self.turn, strain = 0 })
		self:show(pose, CFrame.new(self.pos) * CFrame.Angles(0, m.yaw, 0) * CFrame.Angles(-m.pitch, 0, 0) * CFrame.Angles(0, m.roll, 0))
		self:mix(dt)
		b:solve()
	elseif self.how == "climb" then
		local s = EDGE.step(self.climb, dt, go)
		-- the stride already runs underneath, so that the first step on the ground is a running one
		if s.speed > 0 then
			if not self.climb.primed then self.climb.primed = true b.loco.phase = tonumber(PHASE or 0) end
			local flat = CFrame.new(self.pos.X, self.climb.lip.Y + 3, self.pos.Z) * CFrame.Angles(0, self.climb.yaw, 0)
			b.frame, b.grounded = { CFrame = flat, AssemblyLinearVelocity = flat.LookVector * math.max(s.speed, 10 * go) }, true
			b.opts.ground, b.opts.wade = function(x, z, y0) return self.climb.lip.Y + 3 - y0, Vector3.yAxis end, nil
			local heard = b.opts.onFoot
			b.opts.onFoot = nil
			b:step(dt, Vector3.zero)
			b.opts.onFoot = heard
		end
		self:show(s.pose, s.root)
		self:mix(dt)
		b:solve()
		for i, right in { true, false } do
			local on = s.hands
			if on > 0.01 then
				local a, e = ANIMS.armTo(b.char, right, right and s.handR or s.handL, b.parts.W.CFrame)
				local S, E = b.joints[right and "RS" or "LS"], b.joints[right and "RE" or "LE"]
				S.Transform, E.Transform = S.Transform:Lerp(a, on), E.Transform:Lerp(e, on)
			end
		end
		if s.foot > 0.01 then
			local a, e = ANIMS.legTo(b.char, true, s.footR, b.parts.R.CFrame, 0.15)
			b.joints.RH.Transform, b.joints.RK.Transform = b.joints.RH.Transform:Lerp(a, s.foot), b.joints.RK.Transform:Lerp(e, s.foot)
		end
		b:solve()
		self.pos, self.yaw = s.root.Position, self.climb.yaw
		if s.done then
			self:keep(0.2)
			self.how, self.since, self.dry = "run", 0, true
			self.vel = Vector3.new(-math.sin(self.yaw), 0, -math.cos(self.yaw)) * s.speed
		end
	elseif self.how == "flat" then
		-- in the air towards the water, then through it: the body's own way, pitched along its fall
		local wet = p.Y < surface + 0.2
		local vy = self.vel.Y
		if not wet then vy -= G * dt else
			self.wet = (self.wet or 0) + dt
			vy += (10 - vy) * (1 - math.exp(-7.5 * dt))
			local k = math.exp(-0.9 * dt)
			self.vel = Vector3.new(self.vel.X * k, vy, self.vel.Z * k)
		end
		self.vel = Vector3.new(self.vel.X, vy, self.vel.Z)
		self.pos += self.vel * dt
		local over = math.sqrt(self.vel.X ^ 2 + self.vel.Z ^ 2)
		local far = self.pos.Y - 0.5 - surface
		local fall = -self.vel.Y
		local land = if far <= 0 then 0 else (-fall + math.sqrt(math.max(0, fall * fall + 2 * G * far))) / G
		local w, pitch = EDGE.flat(land, fall, over)
		self.lie = (self.lie or 0) + ((if self.wet then math.pi / 2 - math.atan2(vy, over) else pitch) - (self.lie or 0)) * (1 - math.exp(-16 * dt))
		self:show(EDGE.FLAT, CFrame.new(self.pos) * CFrame.Angles(0, self.yaw, 0) * CFrame.Angles(-self.lie, 0, 0))
		self:mix(dt)
		b:solve()
		if self.wet and (self.wet > 0.62 or self.pos.Y > surface - 0.7 and vy > 0) then
			self:keep(0.4)
			self.how, self.wet = "swim", nil
			m.yaw, m.pitch, m.vx, m.vy, m.vz, m.plunge, m.phase = self.yaw, self.lie, self.vel.X, vy, self.vel.Z, 0, 0.1
			m.was = nil
		end
	else
		local depth = math.max(0, surface - ground)
		local wade = EDGE.wade(depth)
		local want = Vector3.new(ask.x, 0, ask.z) * (ask.speed or 22) * go * wade.slow
		self.vel += (want - self.vel) * (1 - math.exp(-9 * dt))
		if want.Magnitude > 1 then
			local to = math.atan2(-want.X, -want.Z)
			self.yaw += ((to - self.yaw + math.pi) % (2 * math.pi) - math.pi) * (1 - math.exp(-11 * dt))
		end
		self.pos += self.vel * dt
		local under = self.ground(self.pos.X, self.pos.Z)
		if under < surface - ENTER and self.pos.Y > surface then
			self:keep(0.22)
			self.how, self.since, self.lie, self.vel = "flat", 0, 0, Vector3.new(self.vel.X, 30, self.vel.Z)
			return
		end
		local y = p.Y + (under + 3 - p.Y) * (1 - math.exp(-(self.how == "stand" and 7 or 30) * dt))
		self.pos = Vector3.new(self.pos.X, y, self.pos.Z)
		b.opts.wade = wade
		b.opts.ground = function(x, z, y0) return self.ground(x, z) + 3 - y0, Vector3.yAxis end
		b.frame = { CFrame = CFrame.new(self.pos) * CFrame.Angles(0, self.yaw, 0), AssemblyLinearVelocity = self.vel }
		b.grounded = true
		b:step(dt, Vector3.zero)
		local lying = 0
		if self.how == "stand" then
			lying = EDGE.stand(self.since)
			if self.since > EDGE.CFG.StandSeconds then self.how = "run" end
		end
		b.root.CFrame = b.frame.CFrame * CFrame.Angles(-1.5 * lying, 0, 0)
		self:mix(dt)
		b:solve()
	end
end
function Swimmer:record()
	local out = {}
	for _, key in self.body.ORDER do
		local cf = self.body.parts[key].CFrame
		local w, x, y, z = QuatOf(cf)
		for _, n in { cf.X, cf.Y, cf.Z, w, x, y, z } do table.insert(out, string.format("%.4f", n)) end
	end
	return ('{"b":[%s],"p":[%.3f,%.3f,%.3f,%.4f],"h":"%s"}'):format(table.concat(out, ","), self.pos.X, self.pos.Y, self.pos.Z, self.how == "swim" and self.move.yaw or self.yaw, self.how)
end
