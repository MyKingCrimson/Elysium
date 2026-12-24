--!strict
-- Purpose: draws one ship: the hull's meshes or a plain stand-in, sails that fill, tear and furl, the mast that breaks, bolts in the air, the aiming line, spray.
-- Dependencies: ReplicatedStorage.ShipMeshes (one Model per hull, <hull>Fits with the parts one can fit, a SurfaceAppearance "Pale" for dyed cloth; see roblox/ships/README.md), ShipConfig, ShipSim, ShipGunnery, ShipDeck, ObjectPool, ElysiumTheme.
-- Public: ShipView.new(id, hullId) -> view; view:pose(pose, sim, now), view:creak(at?), view:mastDown(side, at), view:mastUp(), view:cutLoose(at), view:tear(share), view:fit(ids), view:lantern(lit), view:planks(planks, holes), view:destroy(); ShipView.volley(shots), .frame(now), .aim(points, n), .hideAim(), .burst(kind, position), .setQuality(level).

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
	Lamp = { [0] = 0, 1.2, 1.8, 2.4 }, -- brightness of the lantern's light by quality; level 0 keeps only the glowing glass
	LampRange = 60,
	SailSwing = 0.09, -- how much a full sail breathes
	MastFlat = 1.86, -- radians the broken mast has turned when its top lies in the water
	MastGone = 5, -- seconds a mast that was cut loose is still seen going down
	MastDrop = 1.6, -- studs/s2 it sinks with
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
	-- the main mast with one plain sail, so that the breaking is seen on it too
	local at = hull.mast
	local mast = plain(Vector3.new(1.4, at.top - at.foot, 1.4), Theme.Color.Surface2, "Mast")
	mast.CFrame = CFrame.new(0, (at.foot + at.top) / 2, at.z)
	mast:SetAttribute("Falls", true)
	mast.Parent = m
	local stump = plain(Vector3.new(1.6, at.foot - hull.deck, 1.6), Theme.Color.Surface2, "Stump")
	stump.CFrame = CFrame.new(0, (at.foot + hull.deck) / 2, at.z)
	stump.Parent = m
	local sail = plain(Vector3.new(hull.beam * 1.15, (at.top - at.foot) * 0.7, 0.3), Theme.Color.InkSoft, "SailMain")
	sail.CFrame = CFrame.new(0, at.top - (at.top - at.foot) * 0.4, at.z - 1.6)
	sail:SetAttribute("OpensFrom", 0)
	sail:SetAttribute("OpensTo", 1)
	sail:SetAttribute("Falls", true)
	sail.Parent = m
	return m
end

-- How far a mast has turned `age` seconds after the crack: it hangs, tips, then comes down in a rush.
local function fallen(age: number): number
	return math.min(CFG.MastFlat, 0.05 * (math.exp(1.62 * math.max(age, 0)) - 1))
end

function ShipView.new(id: number, hullId: string): any
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(hullId)
	local model = source and (source :: Model):Clone() or standIn(hullId)
	model.Name = "Ship" .. id
	local parts, rel, sails, spars = {}, {}, {}, {}
	-- the mesh model is stored in ship space: a part's CFrame is its place on the ship
	local cloth, marks = {}, {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			if string.find(p.Name, "^Sail") or string.find(p.Name, "^Furled") or p.Name == "Pennant" then
				table.insert(cloth, p)
			elseif string.find(p.Name, "^Mark") then -- the house mark, painted on the sail of the same name: it goes where that goes
				marks[string.sub(p.Name, 5)] = { part = p, rel = p.CFrame, size = p.Size }
				p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
				continue
			end
			local opens = p:GetAttribute("OpensFrom")
			if opens then
				table.insert(sails, { part = p, falls = p:GetAttribute("Falls") == true, torn = false, rel = p.CFrame, size = p.Size, from = opens, to = p:GetAttribute("OpensTo") or 1, furled = model:FindFirstChild("Furled" .. string.sub(p.Name, 5), true) })
			else
				table.insert(parts, p)
				table.insert(rel, p.CFrame)
				if p:GetAttribute("Falls") then
					p.CanCollide = false -- nobody is pushed about by a falling mast
					table.insert(spars, { index = #parts, part = p, clear = p.Transparency })
				end
			end
		end
	end
	-- which sail is shot away first: the high ones, and those of the main mast last, because they go with it
	table.sort(sails, function(a, b)
		if a.falls ~= b.falls then
			return b.falls
		end
		return (a.rel :: CFrame).Y > (b.rel :: CFrame).Y
	end)
	local loose = 0
	for _, s in sails do
		s.mark = marks[string.sub(s.part.Name, 5)]
		loose += s.falls and 0 or 1
	end
	folder.Parent = workspace
	model.Parent = folder
	return setmetatable({
		id = id, hull = hullId, model = model, parts = parts, rel = rel, frames = table.create(#parts), sails = sails, sprayAt = 0,
		spars = spars, loose = loose, mast = nil :: any, bare = #parts, glass = {}, lit = false, dyed = {}, cloth = cloth, planked = 0, holed = 0,
	}, ShipView)
end

-- Dyed cloth or other bow wood: the pale picture in the wanted colour over the part's own.
local function dye(self: any, part: BasePart, color: string)
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local pale = meshes and meshes:FindFirstChild("Pale")
	if pale then
		local coat = pale:Clone() :: SurfaceAppearance
		coat.Color = Color3.fromHex(color)
		coat.Parent = part
		table.insert(self.dyed, coat)
	else
		part.Color = Color3.fromHex(color)
	end
end

-- The parts her owner has had fitted: meshes of their own that travel with the hull, dyed sails, another lantern.
function ShipView.fit(self: any, ids: { string })
	local planked, holed = self.planked, self.holed
	self.planked, self.holed = 0, 0
	for i = #self.parts, self.bare + 1, -1 do
		self.parts[i]:Destroy()
		self.parts[i], self.rel[i], self.frames[i] = nil, nil, nil
	end
	for _, coat in self.dyed do
		coat:Destroy()
	end
	table.clear(self.dyed)
	table.clear(self.glass)
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(self.hull .. "Fits")
	local color, at = "Alarm", "stern"
	local wear = ShipConfig.Cloth
	for _, id in ids do
		for _, tail in { "", "Dark", "Light", "Edge" } do
			local mesh = source and source:FindFirstChild("Fit_" .. id .. tail) :: BasePart?
			if mesh then
				local p = mesh:Clone()
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
				table.insert(self.parts, p)
				table.insert(self.rel, p.CFrame)
				if tail == "Light" then
					table.insert(self.glass, p)
				end
				p.Parent = self.model
			end
		end
		local look = ShipConfig.Looks[id]
		if look then
			if look.light then
				color, at = look.light, "prow"
			end
			wear = look.sails or wear
			for i = 1, self.bare do
				if look.bows and self.parts[i].Name == "RibBow" then
					dye(self, self.parts[i], look.bows)
				end
			end
		end
	end
	for _, p in self.cloth do
		dye(self, p, p.Name == "Pennant" and ShipConfig.Cloth or wear)
	end
	local hull = self.model:FindFirstChild("Lamp", true) or self.parts[1]
	if self.lamp then
		self.lamp.Parent:Destroy()
		self.lamp = nil
	end
	if hull then
		local spot = ShipConfig.Lamps[self.hull][at]
		local holder = Instance.new("Attachment")
		holder.Name = "Lantern"
		holder.Position = self.rel[table.find(self.parts, hull) or 1]:PointToObjectSpace(Vector3.new(spot.x, spot.y, spot.z))
		local light = Instance.new("PointLight")
		light.Shadows, light.Range, light.Color = false, CFG.LampRange, color == "Alarm" and Color3.fromHex(ShipConfig.LampCast) or Theme.Color[color]
		light.Parent, holder.Parent = holder, hull
		self.lamp = light
		if hull.Name == "Lamp" then
			table.insert(self.glass, hull)
		end
	end
	ShipView.planks(self, planked, holed)
	ShipView.lantern(self, self.lit)
end

local NEW, NAIL = Color3.fromHex(ShipConfig.NewWood), Color3.fromHex(ShipConfig.Nails)
local function sideBoard(self: any, size: Vector3, color: Color3, at: CFrame)
	local p = plain(size, color, "SideBoard")
	p.Material = Enum.Material.Wood
	table.insert(self.parts, p)
	table.insert(self.rel, at)
	p.Parent = self.model
end

-- Her sides, at the places in ShipConfig.Planks: first the new planks from repairs at sea (three thick boards each, nailed on crooked), then holes where
-- three boards are stove in. They ride with her other parts.
function ShipView.planks(self: any, planks: number, holes: number)
	local spots = ShipConfig.Planks[self.hull] or {}
	planks = math.min(planks, #spots)
	holes = math.min(holes, #spots - planks)
	if planks == self.planked and holes == self.holed then
		return
	end
	for i = #self.parts, self.bare + 1, -1 do
		if self.parts[i].Name == "SideBoard" then
			self.parts[i]:Destroy()
			table.remove(self.parts, i)
			table.remove(self.rel, i)
			self.frames[#self.parts + 1] = nil
		end
	end
	self.planked, self.holed = planks, holes
	for i = 1, planks + holes do
		local s, new = spots[i], i <= planks
		local at, side = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.turn, 0), math.sign(s.x)
		for row, b in ShipConfig.Boards[i % 2 + 1] do
			if new then
				local board = at * CFrame.new(side * (0.1 + b[5]), b[1], b[2]) * CFrame.Angles(math.rad(b[4]), 0, 0)
				sideBoard(self, Vector3.new(0.62, 1.15, b[3]), NEW, board)
				if quality > 0 then -- an iron nail head near each end
					sideBoard(self, Vector3.new(0.74, 0.26, 0.26), NAIL, board * CFrame.new(0, 0.2, b[3] / 2 - 0.55))
					sideBoard(self, Vector3.new(0.74, 0.26, 0.26), NAIL, board * CFrame.new(0, -0.15, 0.6 - b[3] / 2))
				end
			else
				sideBoard(self, Vector3.new(0.2, 1.05, 2.2 + (row + i) % 2 * 1.9), Theme.Color.Bg, at * CFrame.new(0, b[1], b[2]))
			end
		end
	end
end

function ShipView.lantern(self: any, lit: boolean)
	self.lit = lit
	if self.lamp then
		self.lamp.Enabled = lit and quality > 0
		self.lamp.Brightness = CFG.Lamp[quality]
	end
	for _, p in self.glass do
		p.Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
end

local function showSpars(self: any, shown: boolean)
	for _, s in self.spars do
		s.part.Transparency = shown and s.clear or 1
	end
end

-- The mast groans and sways before it gives way (at = nil: it held after all).
function ShipView.creak(self: any, at: number?)
	self.creakAt = at
end

-- side: 1 starboard, -1 port. at: when it cracked, on the server's clock; long ago for somebody who comes by later.
function ShipView.mastDown(self: any, side: number, at: number)
	if not self.mast then
		self.mast = { side = side, at = at, landed = workspace:GetServerTimeNow() - at > ShipConfig.Combat.MastFall + 1, cutAt = nil, gone = false }
	end
end

function ShipView.mastUp(self: any)
	if self.mast then
		self.mast = nil
		showSpars(self, true)
	end
end

function ShipView.cutLoose(self: any, at: number)
	if self.mast and not self.mast.cutAt then
		self.mast.cutAt = at
	end
end

-- share: what is left of her sails. They go one by one; the main mast's stay until it breaks.
function ShipView.tear(self: any, share: number)
	local last = ShipConfig.Combat.MastSails
	local gone = math.floor((1 - math.clamp((share - last) / (1 - last), 0, 1)) * (self.loose + 0.99))
	for i, s in self.sails do
		s.torn = not s.falls and i <= gone
	end
end

-- The frame that carries everything on the broken mast, or nil while it stands.
local function mastFrame(self: any, cf: CFrame, now: number): CFrame?
	local m = self.mast
	local at = ShipConfig.hull(self.hull).mast
	if not m then
		if not self.creakAt then
			return nil
		end
		local grow = math.clamp((now - self.creakAt) / ShipConfig.Combat.MastCreak, 0, 1)
		local sway = 0.045 * grow * math.sin((now - self.creakAt) * 9)
		return cf * CFrame.new(0, at.foot, at.z) * CFrame.Angles(0, 0, sway) * CFrame.new(0, -at.foot, -at.z)
	end
	local turn = fallen(now - m.at)
	if turn >= CFG.MastFlat then
		turn += 0.03 * math.sin(now * 1.3) -- the water lifts its top
	end
	local down = CFrame.new(0, at.foot, at.z) * CFrame.Angles(0, 0, -m.side * turn)
	if not m.landed and turn >= CFG.MastFlat then
		m.landed = true
		for _, k in { 0.45, 0.72, 1 } do
			ShipView.burst("splash", cf * down * Vector3.new(0, (at.top - at.foot) * k, 0))
		end
	elseif not m.cracked and now - m.at < 1 then
		m.cracked = true
		ShipView.burst("wood", cf * Vector3.new(0, at.foot, at.z))
	end
	if m.cutAt then
		local since = now - m.cutAt
		if since > CFG.MastGone and not m.gone then
			m.gone = true
			showSpars(self, false)
		end
		down = CFrame.new(m.side * since * 1.5, -CFG.MastDrop * since * since, since * since * 3) * down
	end
	return cf * down * CFrame.new(0, -at.foot, -at.z)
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
	local broken = mastFrame(self, cf, now)
	if broken then
		for _, s in self.spars do
			frames[s.index] = broken * self.rel[s.index]
		end
	end
	workspace:BulkMoveTo(self.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	local set = ShipSim.stage(sim.sail, "set")
	for _, s in self.sails do
		local k = math.clamp((set - s.from) / (s.to - s.from), 0, 1)
		k = k * k * (3 - 2 * k)
		local over = s.falls and self.mast ~= nil
		if s.torn or over then
			-- shot away; on the broken mast it hangs in a heap until the sea has it
			k = s.torn and 0 or self.mast.gone and 0 or math.max(k * 0.4, 0.15)
		end
		local base = s.falls and broken or cf
		local shown = k > 0.03
		s.part.Transparency = shown and 0 or 1
		if shown then
			local breath = 1 + CFG.SailSwing * math.sin(now * 2.3 + s.rel.Z)
			s.part.Size = Vector3.new(s.size.X * (0.97 + 0.03 * k), s.size.Y * k, s.size.Z * k * breath)
			-- it hangs from its yard: the top edge stays, the foot rises
			s.part.CFrame = base * s.rel * CFrame.new(0, s.size.Y * (1 - k) / 2, 0)
		end
		if s.mark then
			local m = s.mark
			m.part.Transparency = s.part.Transparency
			if shown then
				m.part.Size = m.size * (s.part.Size / s.size)
				m.part.CFrame = base * m.rel * CFrame.new(0, m.size.Y * (1 - k) / 2, 0)
			end
		end
		if s.furled then
			s.furled.Transparency = (k < 0.35 and not s.torn and not over) and 0 or 1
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

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local LOOK: { [string]: { color: string, picture: string?, size: number, speed: number, life: number } } = {
	splash = { color = "Ink", picture = SMOKE, size = 5, speed = 46, life = 1.5 },
	spray = { color = "Ink", picture = SMOKE, size = 7, speed = 34, life = 1.7 },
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
	e.Texture = look.picture or "rbxasset://textures/particles/sparkles_main.dds"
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
