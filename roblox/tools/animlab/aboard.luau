-- Somebody on a moving deck, the way CombatClient, ShipClient.carry and DeckLegs put them there. Used by scenes run with water.py.
local LEGS, SIM, DECKS, ANIMS = require({ __mod = "DeckLegs" }), require({ __mod = "ShipSim" }), require({ __mod = "ShipDeck" }), require({ __mod = "WeaponAnims" })
Aboard = {}
Aboard.__index = Aboard
local STAND = 3
function Aboard.new(hull, x, z, yaw, weapon)
	local a = setmetatable({}, Aboard)
	a.body, a.legs, a.hull = Body.new(weapon), LEGS.new(), hull
	a.body:setStance("Idle")
	a.floor = DECKS.floors(hull)[1]
	a.x, a.z, a.yaw, a.up, a.vy, a.vx, a.vz = x, z, yaw, 0, 0, 0, 0
	a.legs.holds = {}
	a.body.frame = { CFrame = CFrame.new(x, STAND, z), AssemblyLinearVelocity = Vector3.zero }
	a.body.opts.deck, a.body.opts.ground = a.legs, LEGS.ground(a.legs, STAND)
	return a
end
-- pose: the ship now. ask: { x, z = speed over the planks the player wants, yaw = where to look, brace, jump }
function Aboard:step(dt, pose, felt, ask, free)
	local b, s = self.body, self.legs
	-- a Humanoid's quick answer to the stick
	local k = 1 - math.exp(-11 * dt)
	self.vx += (ask.x - self.vx) * k
	self.vz += (ask.z - self.vz) * k
	local turn = (ask.yaw - self.yaw + math.pi) % (2 * math.pi) - math.pi
	self.yaw += turn * (1 - math.exp(-11 * dt))
	local ox, oy, oz = SIM.toWorld(pose, self.x, self.floor.y, self.z)
	local function up(dx, dz) local _, y = SIM.toWorld(pose, self.x + dx, self.floor.y, self.z + dz) return y - oy end
	local upX, upZ = up(1, 0), up(0, 1)
	local feltX = -math.sin(felt)
	if ask.jump and self.up <= 0 then self.vy = ask.jump end
	if self.vy ~= 0 or self.up > 0 then
		self.up += self.vy * dt
		self.vy -= 196.2 * dt
		if self.up <= 0 and not ask.over then self.up, self.vy = 0, 0 end
	end
	local onDeck = self.up <= 0 and not ask.over
	local wx, wz = self.vx, self.vz
	local dx, dz = LEGS.slide(s, feltX, upZ, wx, wz, free ~= false and onDeck, self.x, self.z, self.floor, dt)
	self.x += wx * dt + dx
	self.z += wz * dt + dz
	if onDeck then
		self.z = math.clamp(self.z, self.floor.z0 + LEGS.CFG.SlideEdge, self.floor.z1 - LEGS.CFG.SlideEdge)
		self.x = math.clamp(self.x, self.floor.x0 + LEGS.CFG.SlideEdge, self.floor.x1 - LEGS.CFG.SlideEdge)
	end
	ox, oy, oz = SIM.toWorld(pose, self.x, self.floor.y, self.z)
	local c, n = math.cos(pose.yaw), math.sin(pose.yaw)
	local last = self.last or { ox, oy, oz }
	local lx, ly, lz = (ox - last[1]) / dt, (oy - last[2]) / dt, (oz - last[3]) / dt
	-- (their own way over the planks is no push of the deck)
	local vx, vz = lx * c - lz * n - wx - dx / dt, lx * n + lz * c - wz - dz / dt
	if not self.last then vx, ly, vz = 0, 0, 0 end
	self.last = { ox, oy, oz }
	if (self.seen or 0) < 2 then self.seen = (self.seen or 0) + 1 s.seen = false end
	LEGS.step(s, dt, { x = self.x, z = self.z, yaw = self.yaw, upX = upX, upZ = upZ, feltX = feltX, feltZ = upZ, vx = wx, vz = wz,
		liftX = vx, liftY = ly - (wx * upX + wz * upZ) - (dx * upX + dz * upZ) / dt, liftZ = vz, brace = ask.brace == true, grounded = onDeck })
	b.frame.CFrame = CFrame.new(self.x - s.slidX, STAND + self.up, self.z - s.slidZ) * CFrame.Angles(0, self.yaw, 0)
	b.frame.AssemblyLinearVelocity = Vector3.new(wx, self.vy, wz)
	b.grounded = onDeck
	b:step(dt, Vector3.zero)
	b.root.CFrame = CFrame.new(ox, oy + STAND + self.up, oz) * CFrame.Angles(0, pose.yaw + self.yaw, 0)
	b:solve()
	-- hands
	local chest = b.parts.W.CFrame
	for _, right in { true, false } do
		local sg = right and 1 or -1
		local function ship(v) local x, y, z = SIM.toShip(pose, v.X, v.Y, v.Z) return Vector3.new(x, y, z) end
		local shoulder = ship((chest * CFrame.new(sg, 0.56, 0)).Position)
		local rest = ship((chest * CFrame.new(sg * 1.25, -0.1, -1.1)).Position)
		local at, w = LEGS.grab(s, right, shoulder, rest, self.holds or {}, math.sqrt(wx * wx + wz * wz), dt)
		at, w = LEGS.plank(s, right, shoulder, self.floor.y, at, w)
		if at and w > 0.01 then
			local x, y, z = SIM.toWorld(pose, at.X, at.Y, at.Z)
			local sh, el = ANIMS.armTo(b.char, right, Vector3.new(x, y, z), chest)
			if sh then
				local S, E = b.joints[right and "RS" or "LS"], b.joints[right and "RE" or "LE"]
				S.Transform, E.Transform = S.Transform:Lerp(sh, w), E.Transform:Lerp(el, w)
			end
		end
	end
	b:solve()
	return self
end
-- the fifteen parts in ship space, x y z and a quaternion each, for a film in which the figure is a child of the ship
function Aboard:record(pose)
	local x0, y0, z0 = SIM.toWorld(pose, 0, 0, 0)
	local function axis(x, y, z) local a, b, c = SIM.toWorld(pose, x, y, z) return Vector3.new(a - x0, b - y0, c - z0) end
	local inv = CFrame.fromMatrix(Vector3.new(x0, y0, z0), axis(1, 0, 0), axis(0, 1, 0), axis(0, 0, 1)):Inverse()
	local out = {}
	for _, key in self.body.ORDER do
		local cf = inv * self.body.parts[key].CFrame
		local w, x, y, z = QuatOf(cf)
		for _, n in { cf.X, cf.Y, cf.Z, w, x, y, z } do table.insert(out, string.format("%.4f", n)) end
	end
	return "[" .. table.concat(out, ",") .. "]"
end
