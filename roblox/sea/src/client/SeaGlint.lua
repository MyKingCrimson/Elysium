--!strict
-- Purpose: single glints on the path of light under the sun. They glow by themselves, because the water can't get brighter than the evening's light.
-- Dependencies: SeaConfig.Glint and Light.Path, Sea.height, SeaLight.path, ElysiumTheme.Sea.Sky through SeaSurface's air. Client only.
-- Public: new(folder, level) -> glint; glint:step(dt, surface, eye, now), glint:destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared.SeaConfig)
local Sea = require(shared.Sea)
local SeaLight = require(shared.SeaLight)
local GLINT, WIDE = Config.Glint, Config.Light.Path.Wide

local SeaGlint = {}
SeaGlint.__index = SeaGlint

-- Every emitter keeps to its own stretch of distance, so its glints have one size: small near the eye, large far out.
function SeaGlint.new(folder: Instance, level: number)
	local holder = Instance.new("Part")
	holder.Name = "Glints"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
	local count = GLINT.Count[level + 1]
	local pool = {}
	local ratio = GLINT.To / GLINT.From
	for i = 1, count do
		local near, far = GLINT.From * ratio ^ ((i - 1) / count), GLINT.From * ratio ^ (i / count)
		local at = Instance.new("Attachment")
		at.Parent = holder
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Texture = GLINT.Texture
		e.LightInfluence, e.LightEmission, e.Brightness = 0, 1, GLINT.Brightness
		e.Size = NumberSequence.new((near + far) / 2 * GLINT.Size)
		e.Squash = NumberSequence.new(GLINT.Flat) -- wide and low, as a ripple shows its lit side
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, GLINT.Clear), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(GLINT.Life[1], GLINT.Life[2])
		e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Top, Vector2.zero
		e.Speed = NumberRange.new(0)
		e.Parent = at
		pool[i] = { at = at, emitter = e, near = near, far = far, red = -1 }
	end
	holder.Parent = folder
	return setmetatable({ holder = holder, pool = pool, due = 0, turn = 0, rng = Random.new() }, SeaGlint)
end

function SeaGlint.step(self: any, dt: number, surface: any, eye: Vector3, now: number)
	local air = surface.air
	if not air or air.road < GLINT.Road then
		return
	end
	-- each emitter gets a new place Every seconds, one after the other
	self.due = math.min(self.due + dt * #self.pool / GLINT.Every, #self.pool)
	while self.due >= 1 do
		self.due -= 1
		self.turn = self.turn % #self.pool + 1
		local one = self.pool[self.turn]
		local away = self.rng:NextNumber(one.near, one.far)
		local aside = (self.rng:NextNumber() + self.rng:NextNumber() - 1) * WIDE * GLINT.Aside
		local x, z = SeaLight.under(air, eye.X, eye.Z, away, aside)
		local y = Sea.height(x, z, now)
		local dx, dy, dz = eye.X - x, eye.Y - y, eye.Z - z
		local m = math.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
		local ring = math.max(math.ceil(math.log(away / surface.cell / 20, 2)), 0)
		local path = SeaLight.path(air, dx / m, dy / m, dz / m, m, x, z, now, surface.cell * 2 ^ ring)
		if dy > 0 and self.rng:NextNumber() < path * math.min(air.road, 1) * (GLINT.High + (1 - GLINT.High) * air.low) then
			local sun = air.sun
			if math.abs(one.red - sun[2]) > 0.01 then
				one.red = sun[2]
				one.emitter.Color = ColorSequence.new(Color3.new(sun[1], sun[2], sun[3]):Lerp(Color3.new(1, 1, 1), GLINT.Pale))
			end
			one.at.WorldPosition = Vector3.new(x, y + 0.4, z)
			-- it rides the wave for as long as it lives, instead of hanging in the air
			one.emitter.Speed = NumberRange.new((Sea.height(x, z, now + GLINT.Life[2]) - y) / GLINT.Life[2])
			one.emitter:Emit(1)
		end
	end
end

function SeaGlint.destroy(self: any)
	self.holder:Destroy()
	table.clear(self.pool)
end

return SeaGlint
