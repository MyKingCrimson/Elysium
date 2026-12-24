--!strict
--!native
-- Purpose: the sun's light on the sea as painted strokes: pointed leaves that lie on the water in a line from the eye to the sun, open, and close again.
-- Dependencies: SeaConfig.Glint and Light.Path, Sea.height, SeaLight.path and under, SeaSurface's air, editable meshes. Client only.
-- Public: new(folder, level) -> glint; glint:step(dt, surface, eye, now), glint:destroy(). One mesh, two triangles a stroke.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared.SeaConfig)
local Sea = require(shared.Sea)
local SeaLight = require(shared.SeaLight)
local GLINT, WIDE = Config.Glint, Config.Light.Path.Wide
local AWAY = Vector3.new(0, -250, 0) -- where a closed stroke waits, under the sea floor
local BOX = 1020 -- half the mesh's box: the engine's parts end at 2048 studs

local SeaGlint = {}
SeaGlint.__index = SeaGlint

type Stroke = { near: number, far: number, born: number, life: number, a: Vector3, b: Vector3, along: Vector3, wide: number, rise: number, fall: number }

function SeaGlint.new(folder: Instance, level: number): any
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil -- the device's memory for editable meshes is spent; the painted glow does alone
	end
	local count = GLINT.Count[level + 1]
	local ratio = GLINT.To / GLINT.From
	local strokes: { Stroke }, verts, normal, color = {}, {}, mesh:AddNormal(Vector3.yAxis), mesh:AddColor(Color3.new(1, 1, 1), 1)
	for i = 1, count do
		strokes[i] = {
			near = GLINT.From * ratio ^ ((i - 1) / count), far = GLINT.From * ratio ^ (i / count),
			born = -math.huge, life = 0, a = AWAY, b = AWAY, along = Vector3.zero, wide = 0, rise = 0, fall = 0,
		}
		local v = {}
		for k = 1, 4 do
			v[k] = mesh:AddVertex(AWAY)
			table.insert(verts, v[k])
		end
		for _, t in { { v[1], v[2], v[3] }, { v[1], v[4], v[2] } } do
			local id = mesh:AddTriangle(t[1], t[2], t[3])
			mesh:SetFaceNormals(id, { normal, normal, normal })
			mesh:SetFaceColors(id, { color, color, color })
		end
	end
	-- two specks far apart hold the mesh's box, so that its middle stays the part's middle
	for _, side in { -1, 1 } do
		local v = {}
		for k = 0, 2 do
			v[k + 1] = mesh:AddVertex(Vector3.new(side * BOX, side * BOX / 4, side * BOX) + Vector3.new(k % 2, 0, k // 2) * 0.01)
		end
		mesh:AddTriangle(v[1], v[2], v[3])
	end
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("SeaGlint: no strokes of light:", part)
		mesh:Destroy()
		return nil
	end
	part.Name = "SunStrokes"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.Neon -- light, not something that is lit
	part.Parent = folder
	return setmetatable({ mesh = mesh, part = part, verts = verts, strokes = strokes, spots = table.create(#verts, AWAY), due = 0, turn = 0, shown = true, red = -1, rng = Random.new() }, SeaGlint)
end

-- A new place for one stroke. Its two points ride the wave from where they are to where they will be when it closes.
local function open(self: any, s: Stroke, surface: any, eye: Vector3, now: number)
	local air = surface.air
	local away = self.rng:NextNumber(s.near, s.far)
	local aside = (self.rng:NextNumber() + self.rng:NextNumber() - 1) * WIDE * GLINT.Aside
	local x, z = SeaLight.under(air, eye.X, eye.Z, away, aside)
	local y = Sea.height(x, z, now)
	local to = eye - Vector3.new(x, y, z)
	local m = to.Magnitude
	if to.Y <= 0 then
		return
	end
	local ring = math.max(math.ceil(math.log(away / surface.cell / 20, 2)), 0)
	local path = SeaLight.path(air, to.X / m, to.Y / m, to.Z / m, m, x, z, now, surface.cell * 2 ^ ring)
	if self.rng:NextNumber() > (GLINT.Low + (1 - GLINT.Low) * path) * math.min(path * 4, 1) * math.min(air.road, 1) * (GLINT.High + (1 - GLINT.High) * air.low) then
		return
	end
	-- long strokes in the middle, short ones at the sides
	local half = away * GLINT.Long * self.rng:NextNumber(0.35, 1) * (1 - 0.5 * math.abs(aside) / (WIDE * GLINT.Aside)) / 2
	local across = Vector3.new(-air.fz, 0, air.fx) * half
	local a, b = Vector3.new(x, 0, z) - across, Vector3.new(x, 0, z) + across
	s.life = self.rng:NextNumber(GLINT.Life[1], GLINT.Life[2])
	s.born = now
	local ya, yb = Sea.height(a.X, a.Z, now), Sea.height(b.X, b.Z, now)
	s.rise, s.fall = (Sea.height(a.X, a.Z, now + s.life) - ya) / s.life, (Sea.height(b.X, b.Z, now + s.life) - yb) / s.life
	s.a, s.b = a + Vector3.yAxis * (ya + GLINT.Lift), b + Vector3.yAxis * (yb + GLINT.Lift)
	s.along, s.wide = Vector3.new(air.fx, 0, air.fz), half * GLINT.Wide
end

function SeaGlint.step(self: any, dt: number, surface: any, eye: Vector3, now: number)
	local air = surface.air
	if not air or air.road < GLINT.Road then
		if self.shown then
			self.part.Transparency, self.shown = 1, false
		end
		return
	end
	if not self.shown then
		self.part.Transparency, self.shown = 0, true
	end
	local strokes, spots = self.strokes, self.spots
	self.due = math.min(self.due + dt * #strokes / GLINT.Every, #strokes)
	while self.due >= 1 do
		self.due -= 1
		self.turn = self.turn % #strokes + 1
		open(self, strokes[self.turn], surface, eye, now)
	end
	if math.abs(self.red - air.sun[2]) > 0.01 then
		self.red = air.sun[2]
		self.part.Color = Color3.new(air.sun[1], air.sun[2], air.sun[3])
	end
	local home = Vector3.new(eye.X, 0, eye.Z)
	for i, s in strokes do
		local k = (now - s.born) / s.life
		local n = i * 4 - 3
		if k >= 0 and k < 1 then
			local age = now - s.born
			local a, b = s.a + Vector3.yAxis * (s.rise * age) - home, s.b + Vector3.yAxis * (s.fall * age) - home
			local middle = (a + b) / 2
			local wide = 4 * k * (1 - k)
			local full, thick = math.sqrt(wide), s.along * (s.wide * wide) -- it opens from a line and closes to one
			spots[n], spots[n + 1] = middle:Lerp(a, full), middle:Lerp(b, full)
			spots[n + 2], spots[n + 3] = middle + thick, middle - thick
		else
			spots[n], spots[n + 1], spots[n + 2], spots[n + 3] = AWAY, AWAY, AWAY, AWAY
		end
	end
	self.part.CFrame = CFrame.new(home)
	self.mesh:BatchSetValues(self.verts, spots)
end

function SeaGlint.destroy(self: any)
	self.part:Destroy()
	self.mesh:Destroy()
	table.clear(self.strokes)
end

return SeaGlint
