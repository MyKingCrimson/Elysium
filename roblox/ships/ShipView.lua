--!strict
-- Purpose: draws one ship: the hull's meshes or a plain stand-in, sails that fill and furl, bolts in the air, the aiming line, spray.
-- Dependencies: ReplicatedStorage.ShipMeshes (one Model per hull, see roblox/ships/README.md), ShipConfig, ShipSim, ShipGunnery, ShipDeck, ObjectPool, ElysiumTheme.
-- Public: ShipView.new(id, hullId) -> view; view:pose(pose, sim, dt), view:destroy(); ShipView.volley(shots), .frame(now), .aim(points, n), .hideAim(), .burst(kind, position), .setQuality(level).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships.ShipConfig) :: any
local ShipSim = require(Ships.ShipSim) :: any
local ShipGunnery = require(Ships.ShipGunnery) :: any
local ShipDeck = require(Ships.ShipDeck) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any

local CFG = {
	BoltRange = 1500, -- studs from the camera within which bolts are drawn
	BoltLife = 5, -- seconds
	AimDots = { [0] = 8, 12, 18, 24 }, -- by quality; level 0 still shows where the volley falls
	Burst = { [0] = 4, 10, 18, 28 }, -- particles per splash or hit
	SailSwing = 0.09, -- how much a full sail breathes
}

local ShipView = {}
ShipView.__index = ShipView

local folder = Instance.new("Folder")
folder.Name = "ClientShips"
local quality = 2
local flying: { { shot: any, part: BasePart } } = {}
local dots: { BasePart } = {}

local function plain(size: Vector3, color: Color3, name: string): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, color
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

local boltPool = ObjectPool.new(function(): Instance
	local p = plain(Vector3.new(0.35, 0.35, 7), Theme.Color.Ink, "Bolt")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.25, 2.5), Vector3.new(0, -0.25, 2.5)
	a0.Parent, a1.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.LightInfluence = a0, a1, 0.3, 1
	trail.Transparency = NumberSequence.new(0.5, 1)
	trail.Parent = p
	return p
end, 48)

local burstPool = ObjectPool.new(function(): Instance
	local p = plain(Vector3.one, Theme.Color.Ink, "Burst")
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.Drag, e.LightInfluence = false, 1.2, 1
	e.Acceleration = Vector3.new(0, -46, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = p
	return p
end, 12)

-- What stands in for a hull whose meshes are not in the place: decks and sides one can really stand on.
local function standIn(hullId: string): Model
	local hull = ShipConfig.hull(hullId)
	local m = Instance.new("Model")
	for _, f in ShipDeck.floors(hullId) do
		local p = plain(Vector3.new(f.x1 - f.x0, 0.8, f.z1 - f.z0), Theme.Color.Surface2, "Deck")
		p.CFrame = CFrame.new((f.x0 + f.x1) / 2, f.y - 0.4, (f.z0 + f.z1) / 2)
		p.CanCollide, p.CanQuery = true, true
		p.Parent = m
	end
	for _, s in hull.sections do
		local a, b = s.min, s.max
		for side = -1, 1, 2 do
			local p = plain(Vector3.new(0.8, b.y - a.y, b.z - a.z), Theme.Color.Surface, "Side")
			p.CFrame = CFrame.new(side * b.x, (a.y + b.y) / 2, (a.z + b.z) / 2)
			p.CanCollide = true
			p.Parent = m
		end
	end
	return m
end

function ShipView.new(id: number, hullId: string): any
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(hullId)
	local model = source and (source :: Model):Clone() or standIn(hullId)
	model.Name = "Ship" .. id
	local parts, rel, sails = {}, {}, {}
	-- the mesh model is stored in ship space: a part's CFrame is its place on the ship
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			local opens = p:GetAttribute("OpensFrom")
			if opens then
				table.insert(sails, { part = p, rel = p.CFrame, size = p.Size, from = opens, to = p:GetAttribute("OpensTo") or 1, furled = model:FindFirstChild("Furled" .. string.sub(p.Name, 5), true) })
			else
				table.insert(parts, p)
				table.insert(rel, p.CFrame)
			end
		end
	end
	folder.Parent = workspace
	model.Parent = folder
	return setmetatable({ id = id, hull = hullId, model = model, parts = parts, rel = rel, frames = table.create(#parts), sails = sails, sprayAt = 0 }, ShipView)
end

function ShipView.cframe(p: any): CFrame
	return CFrame.new(p.x, p.y, p.z) * CFrame.fromEulerAnglesYXZ(p.pitch, p.yaw, p.roll)
end

-- Every part of a ship moves in one BulkMoveTo call; sails also change size.
function ShipView.pose(self: any, pose: any, sim: any, now: number): CFrame
	local cf = ShipView.cframe(pose)
	local frames = self.frames
	for i, r in self.rel do
		frames[i] = cf * r
	end
	workspace:BulkMoveTo(self.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	local set = ShipSim.stage(sim.sail, "set")
	for _, s in self.sails do
		local k = math.clamp((set - s.from) / (s.to - s.from), 0, 1)
		k = k * k * (3 - 2 * k)
		local shown = k > 0.03
		s.part.Transparency = shown and 0 or 1
		if shown then
			local breath = 1 + CFG.SailSwing * math.sin(now * 2.3 + s.rel.Z)
			s.part.Size = Vector3.new(s.size.X * (0.97 + 0.03 * k), s.size.Y * k, s.size.Z * k * breath)
			-- it hangs from its yard: the top edge stays, the foot rises
			s.part.CFrame = cf * s.rel * CFrame.new(0, s.size.Y * (1 - k) / 2, 0)
		end
		if s.furled then
			s.furled.Transparency = k < 0.35 and 0 or 1
		end
	end
	if sim.slam > 0.3 and now > self.sprayAt then
		self.sprayAt = now + 0.8
		local hull = ShipConfig.hull(self.hull)
		for side = -1, 1, 2 do
			ShipView.burst("spray", cf * Vector3.new(side * hull.beam * 0.25, 1, -hull.length * 0.42))
		end
	end
	return cf
end

function ShipView.destroy(self: any)
	self.model:Destroy()
end

function ShipView.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

function ShipView.volley(shots: { any })
	local cam = workspace.CurrentCamera
	for _, shot in shots do
		if cam and (cam.CFrame.Position - Vector3.new(shot.x, shot.y, shot.z)).Magnitude < CFG.BoltRange then
			local part = boltPool:take() :: BasePart
			local oil = ShipConfig.weapon(shot.weapon).burn ~= nil
			part.Color = oil and Theme.Color.Alarm or Theme.Color.Ink
			local trail = part:FindFirstChildOfClass("Trail") :: Trail
			trail.Color = ColorSequence.new(part.Color)
			trail:Clear()
			table.insert(flying, { shot = shot, part = part })
		end
	end
end

-- A bolt the server says has struck: it stops being drawn.
function ShipView.stopBolt(born: number)
	for i, f in flying do
		if math.abs(f.shot.born - born) < 1e-3 then
			boltPool:give(f.part)
			table.remove(flying, i)
			return
		end
	end
end

function ShipView.frame(now: number)
	for i = #flying, 1, -1 do
		local f = flying[i]
		local s = f.shot
		if now >= s.born then
			local x, y, z = ShipGunnery.at(s, now)
			local at = Vector3.new(x, y, z)
			if y < Sea.height(x, z, now) or now - s.born > CFG.BoltLife then
				if now - s.born <= CFG.BoltLife then
					ShipView.burst("splash", at)
				end
				boltPool:give(f.part)
				table.remove(flying, i)
			else
				local k = now - s.born
				f.part.CFrame = CFrame.lookAlong(at, Vector3.new(s.vx, s.vy - s.g * k, s.vz))
				if not f.part.Parent then
					f.part.Parent = folder
				end
			end
		end
	end
end

local LOOK: { [string]: { color: string, size: number, speed: number, life: number } } = {
	splash = { color = "Ink", size = 5, speed = 46, life = 1.5 },
	spray = { color = "Ink", size = 7, speed = 34, life = 1.7 },
	wood = { color = "Surface2", size = 1.6, speed = 30, life = 1.2 },
	oil = { color = "Alarm", size = 5, speed = 18, life = 1.0 },
}
function ShipView.burst(kind: string, at: Vector3)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - at).Magnitude > CFG.BoltRange then
		return
	end
	local look = LOOK[kind] or LOOK.splash
	local part = burstPool:take() :: BasePart
	part.Position = at
	part.Parent = folder
	local e = part:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	e.Color = ColorSequence.new(Theme.Color[look.color])
	e.Size = NumberSequence.new(look.size * 0.4, look.size)
	e.Transparency = NumberSequence.new(0.35, 1)
	e.Speed = NumberRange.new(look.speed * 0.4, look.speed)
	e.SpreadAngle = Vector2.new(35, 35)
	e.Lifetime = NumberRange.new(look.life * 0.6, look.life)
	e:Emit(CFG.Burst[quality])
	task.delay(look.life + 0.1, function()
		burstPool:give(part)
	end)
end

-- The line the volley will take: dots that lie on its path, brighter towards where it falls.
function ShipView.aim(points: { Vector3 }, n: number, ready: boolean)
	local count = CFG.AimDots[quality]
	for i = 1, count do
		local dot = dots[i]
		if not dot then
			dot = plain(Vector3.new(0.6, 0.6, 0.6), Theme.Color.Ink, "Aim")
			dot.Shape = Enum.PartType.Ball
			dots[i] = dot
		end
		local k = math.max(1, math.round(n * i / count))
		dot.Position = points[k]
		dot.Size = Vector3.one * (0.5 + 1.1 * i / count)
		dot.Color = ready and Theme.Color.Ink or Theme.Color.InkSoft
		dot.Transparency = ready and 0.75 - 0.55 * i / count or 0.85
		dot.Parent = folder
	end
end

function ShipView.hideAim()
	for _, dot in dots do
		dot.Parent = nil
	end
end

return ShipView
