--!strict
-- Purpose: water the wind tears off the crests: a few pooled emitters that jump to the whitest crests near the camera, and the water a ship's bow throws.
-- Dependencies: SeaConfig.Spray and Bow, ElysiumTheme.Sea.foam, SeaSurface's own foam values, workspace.GlobalWind. Client only.
-- Public: new(folder, level) -> spray; spray:step(dt, surface, eye, now) (surface.ships = the sailing client's Wakes: slam and dig, 0..1 each; splash = true leaves her bow to her), spray:destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Theme = require(shared:WaitForChild("ElysiumTheme")) :: any
local SPRAY, BOW, WAKE = Config.Spray, Config.Bow, Config.Wake
local Sea = require(shared:WaitForChild("Sea"))

local SeaSpray = {}
SeaSpray.__index = SeaSpray

local function emitter(at: Attachment): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPRAY.Texture
	e.Color = ColorSequence.new(Theme.Sea.foam)
	e.Rotation = NumberRange.new(0, 360)
	e.LightInfluence = 1
	e.Parent = at
	return e
end

local function anchor(): Part
	local p = Instance.new("Part")
	p.Name = "Spray"
	p.Size = Vector3.one
	p.Transparency = 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	return p
end

function SeaSpray.new(folder: Instance, level: number)
	local holder, prow = anchor(), anchor() -- one follows the eye, one stays: moving a part would shift the other's jets
	local pool = {}
	for i = 1, SPRAY.Count[level + 1] do
		local at = Instance.new("Attachment")
		at.Parent = holder
		local e = emitter(at)
		e.Enabled = false
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
		e.Lifetime = NumberRange.new(0.8, 1.6)
		e.Speed = NumberRange.new(3, 8)
		e.SpreadAngle = Vector2.new(35, 35)
		pool[i] = { at = at, emitter = e }
	end
	-- each bow has a sheet of water on both cheeks
	local bows = {}
	for i = 1, BOW.Ships[level + 1] do
		local pair = {}
		for side = 1, 2 do
			local at = Instance.new("Attachment")
			at.Parent = prow
			local e = emitter(at)
			e.Rate = 0
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, BOW.Size[1]), NumberSequenceKeypoint.new(1, BOW.Size[2]) })
			e.Lifetime = NumberRange.new(BOW.Life[1], BOW.Life[2])
			e.SpreadAngle = Vector2.new(14, 26)
			e.Acceleration = Vector3.new(0, -workspace.Gravity * 0.16, 0)
			e.EmissionDirection = Enum.NormalId.Front
			pair[side] = { at = at, emitter = e }
		end
		bows[i] = pair
	end
	holder.Parent, prow.Parent = folder, folder
	return setmetatable({ holder = holder, prow = prow, pool = pool, bows = bows, rate = BOW.Rate[level + 1], wait = 0, bowWait = 0, turn = 1, rng = Random.new() }, SeaSpray)
end

-- The nearest ships push water off both cheeks of the bow: a little at full sail, sheets of it when she drops off a crest.
local function throwBows(self: any, ships: { any }, eye: Vector3, now: number, water: any)
	local near = {}
	for _, ship in ships do
		local d = (Vector3.new(ship.x, eye.Y, ship.z) - eye).Magnitude
		local force = math.max(ship.slam or 0, ship.dig or 0, math.min(ship.speed / WAKE.Full, 1.4) * BOW.Cruise)
		if d < BOW.Range and force > BOW.From and not ship.splash then -- splash: the ship throws her own
			table.insert(near, { ship = ship, d = d, force = math.min(force, 1) })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for i, pair in self.bows do
		local one = near[i]
		for side, jet in pair do
			if one then
				local ship, turn = one.ship, if side == 1 then -1 else 1
				local ahead, across = ship.length * 0.45, ship.beam * 0.2 * turn
				local s, c = math.sin(ship.yaw), math.cos(ship.yaw) -- the bow looks along -Z
				local x, z = ship.x - s * ahead + c * across, ship.z - c * ahead - s * across
				local out = Vector3.new(c * turn - s * 0.5, 0.75 + one.force * 0.6, -s * turn - c * 0.5)
				local from = Vector3.new(x, water.height(x, z, now) + 0.5, z)
				jet.at.WorldCFrame = CFrame.lookAt(from, from + out)
				local up = BOW.Up[1] + (BOW.Up[2] - BOW.Up[1]) * one.force
				jet.emitter.Speed = NumberRange.new(up * 0.6, up)
				jet.emitter.Rate = self.rate * one.force * one.force
			else
				jet.emitter.Rate = 0
			end
		end
	end
end

-- Each step moves one crest emitter, so the cost is one look-up however many there are.
function SeaSpray.step(self: any, dt: number, surface: any, eye: Vector3, now: number)
	self.bowWait += dt
	if self.bowWait >= BOW.Every then
		self.bowWait = 0
		throwBows(self, surface.ships or {}, eye, now, surface.water)
	end
	self.wait += dt
	local every = SPRAY.Every / #self.pool
	if self.wait < every then
		return
	end
	self.wait = 0
	local last = surface.first[math.min(3, surface.levels)] - 1
	for _ = 1, SPRAY.Tries do
		local i = self.rng:NextInteger(1, last)
		if surface.foam[i] > SPRAY.Foam and surface.y[i] > surface.water.base + SPRAY.Above then
			local p = Vector3.new(surface.x[i], surface.y[i] + 1, surface.z[i])
			if (p - eye).Magnitude < SPRAY.Range then
				local wind = workspace.GlobalWind
				local one = self.pool[self.turn]
				self.turn = self.turn % #self.pool + 1
				self.holder.Position = eye
				for _, other in self.pool do
					other.at.WorldPosition = other.spot or p
				end
				one.spot = p
				one.at.WorldPosition = p
				one.emitter.Acceleration = Vector3.new(wind.X, -4, wind.Z) * SPRAY.Wind
				one.emitter:Emit(math.ceil(SPRAY.Burst * math.clamp(wind.Magnitude / SPRAY.FullWind, 0.2, 1)))
				return
			end
		end
	end
end

function SeaSpray.destroy(self: any)
	self.holder:Destroy()
	self.prow:Destroy()
end

return SeaSpray
