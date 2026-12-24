--!strict
-- Purpose: water the wind tears off the crests: a few pooled emitters that jump to the whitest crests near the camera.
-- Dependencies: SeaConfig.Spray, ElysiumTheme.Sea.foam, SeaSurface's own foam values, workspace.GlobalWind. Client only.
-- Public: new(folder, level) -> spray; spray:step(dt, surface, eye), spray:destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared.SeaConfig)
local Theme = require(shared.ElysiumTheme) :: any
local SPRAY = Config.Spray

local SeaSpray = {}
SeaSpray.__index = SeaSpray

function SeaSpray.new(folder: Instance, level: number)
	local holder = Instance.new("Part")
	holder.Name = "Spray"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
	local pool = {}
	for i = 1, SPRAY.Count[level + 1] do
		local at = Instance.new("Attachment")
		at.Parent = holder
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Texture = SPRAY.Texture
		e.Color = ColorSequence.new(Theme.Sea.foam)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.55), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
		e.Lifetime = NumberRange.new(0.8, 1.6)
		e.Speed = NumberRange.new(3, 8)
		e.SpreadAngle = Vector2.new(35, 35)
		e.Rotation = NumberRange.new(0, 360)
		e.LightInfluence = 1
		e.Parent = at
		pool[i] = { at = at, emitter = e }
	end
	holder.Parent = folder
	return setmetatable({ holder = holder, pool = pool, wait = 0, turn = 1, rng = Random.new() }, SeaSpray)
end

-- Each step moves one emitter, so the cost is one look-up however many there are.
function SeaSpray.step(self: any, dt: number, surface: any, eye: Vector3)
	self.wait += dt
	local every = SPRAY.Every / #self.pool
	if self.wait < every then
		return
	end
	self.wait = 0
	local last = surface.first[math.min(3, surface.levels)] - 1
	for _ = 1, SPRAY.Tries do
		local i = self.rng:NextInteger(1, last)
		if surface.foam[i] > SPRAY.Foam and surface.y[i] > SPRAY.Above then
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
end

return SeaSpray
