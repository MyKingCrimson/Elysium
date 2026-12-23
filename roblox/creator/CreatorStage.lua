--!strict
-- Purpose: the room the character creator is shown in: a dark waiting room at dusk, the Carriage outside its door, and light on the figure.
-- Dependencies: none. Client only; built when the creator opens, gone when it closes.
-- Public API: CreatorStage.new(quality) -> stage { world, camera, origin, setFocus(distance), destroy() }.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Stage = {}
Stage.__index = Stage

Stage.CFG = {
	Height = 4000, -- studs above the map: nothing else is there, and the room is closed on every side
	Wall = Color3.fromRGB(34, 29, 25),
	Floor = Color3.fromRGB(58, 48, 39),
	Beam = Color3.fromRGB(44, 36, 30),
	Dais = Color3.fromRGB(47, 40, 34),
	Leather = Color3.fromRGB(92, 66, 46),
	Cloth = Color3.fromRGB(58, 72, 62),
	Brass = Color3.fromRGB(140, 112, 66),
	Coach = Color3.fromRGB(94, 40, 38),
	Window = Color3.fromRGB(150, 98, 50), -- a neon part draws far brighter than its colour
	Dusk = { Color3.fromRGB(185, 138, 102), Color3.fromRGB(143, 108, 105), Color3.fromRGB(91, 86, 103), Color3.fromRGB(60, 64, 84) },
	SkyBands = 24,
	-- the figure faces the camera (+Z); key from its upper left as the design system asks, cool light on the far edge
	Key = { at = Vector3.new(-7, 9, 11), color = Color3.fromRGB(255, 226, 194), brightness = 1.1, range = 26, angle = 46, shadows = true },
	Fill = { at = Vector3.new(9, 4, 12), color = Color3.fromRGB(206, 200, 196), brightness = 0.5, range = 26, angle = 60, shadows = false },
	Rim = { at = Vector3.new(6, 8, -7), color = Color3.fromRGB(158, 178, 214), brightness = 1.2, range = 20, angle = 55, shadows = false },
	Lantern = { color = Color3.fromRGB(255, 178, 96), brightness = 0.7, range = 9 },
	Blur = { FarIntensity = 0.28, NearIntensity = 0, InFocusRadius = 5 },
	BlurFromQuality = 2, -- depth of field only on the higher graphics levels
}
local CFG = Stage.CFG

export type Stage = { world: Model, camera: Camera, origin: CFrame, setFocus: (Stage, number) -> (), destroy: (Stage) -> () }

local function part(parent: Instance, base: CFrame, size: Vector3, at: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame, p.Color, p.Material = size, base * at, color, material
	p.Parent = parent
	return p
end

local function spot(parent: Instance, base: CFrame, l: any, target: Vector3)
	local from = base * l.at
	local holder = part(parent, CFrame.identity, Vector3.one * 0.2, CFrame.lookAt(from, base * target), Color3.new(), Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	local s = Instance.new("SpotLight")
	s.Face = Enum.NormalId.Front
	s.Color, s.Brightness, s.Range, s.Angle, s.Shadows = l.color, l.brightness, l.range, l.angle, l.shadows
	s.Parent = holder
end

local V, CF = Vector3.new, CFrame.new
local WOOD, FABRIC, METAL, NEON, SMOOTH = Enum.Material.Wood, Enum.Material.Fabric, Enum.Material.Metal, Enum.Material.Neon, Enum.Material.SmoothPlastic
local ON_SIDE = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder standing up
local FACING = CFrame.Angles(0, math.rad(90), 0) -- a wheel or band turned to the camera

local function room(m: Instance, o: CFrame)
	-- closed on every side and casting shadows, so nothing of the map's sky or sun comes in at any hour
	local function shell(size: Vector3, at: CFrame, color: Color3, material: Enum.Material)
		part(m, o, size, at, color, material).CastShadow = true
	end
	shell(V(60, 1, 60), CF(0, -0.75, 0), CFG.Floor:Lerp(Color3.new(), 0.35), WOOD)
	for i = -7, 7 do
		part(m, o, V(1.9, 0.25, 30), CF(i * 2, -0.125, 0), CFG.Floor:Lerp(Color3.new(), (i % 3) * 0.07), WOOD)
	end
	shell(V(60, 1, 60), CF(0, 22, 0), CFG.Wall, SMOOTH)
	shell(V(1, 24, 60), CF(-24, 10, 0), CFG.Wall, SMOOTH)
	shell(V(1, 24, 60), CF(24, 10, 0), CFG.Wall, SMOOTH)
	shell(V(60, 24, 1), CF(0, 10, 29), CFG.Wall, SMOOTH)
	shell(V(60, 24, 1), CF(0, 10, -29), CFG.Wall, SMOOTH)
	-- the back wall, with the open door on the right
	part(m, o, V(26, 24, 0.6), CF(-10.6, 10, -8), CFG.Wall, WOOD)
	part(m, o, V(14, 24, 0.6), CF(17, 10, -8), CFG.Wall, WOOD)
	part(m, o, V(8, 12, 0.6), CF(6.2, 17.5, -8), CFG.Wall, WOOD)
	for _, x in ipairs({ -9, -4.6, 2.1, 10.3 }) do
		part(m, o, V(0.7, 24, 0.5), CF(x, 10, -7.6), CFG.Beam, WOOD)
	end
	part(m, o, V(9, 0.7, 0.5), CF(6.2, 11.6, -7.6), CFG.Beam, WOOD)
	-- a low round platform, the same for every people: a dwarf stands on the same floor as an Aesir
	part(m, o, V(0.3, 6.4, 6.4), CF(0, -0.15, 0) * ON_SIDE, CFG.Dais, WOOD, Enum.PartType.Cylinder)
	-- the travel bag, a blanket on top
	part(m, o, V(2.4, 1.3, 1.1), CF(-4, 0.65, -2.6) * CFrame.Angles(0, 0.25, 0), CFG.Leather, Enum.Material.Leather)
	for _, x in ipairs({ -0.7, 0.7 }) do
		part(m, o, V(0.2, 1.34, 1.14), CF(-4, 0.66, -2.6) * CFrame.Angles(0, 0.25, 0) * CF(x, 0, 0), CFG.Leather:Lerp(Color3.new(), 0.4), Enum.Material.Leather)
	end
	part(m, o, V(2.2, 0.5, 0.9), CF(-4, 1.55, -2.6) * CFrame.Angles(0, 0.3, 0), CFG.Cloth, FABRIC)
	-- the lantern
	part(m, o, V(0.06, 14, 0.06), CF(-3.4, 14.6, -6.4), CFG.Beam, METAL)
	part(m, o, V(0.7, 0.14, 0.7), CF(-3.4, 7.6, -6.4), CFG.Brass, METAL)
	part(m, o, V(0.7, 0.14, 0.7), CF(-3.4, 6.5, -6.4), CFG.Brass, METAL)
	local flame = part(m, o, V(0.42, 0.95, 0.42), CF(-3.4, 7.05, -6.4), CFG.Window, NEON)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Brightness, glow.Range, glow.Shadows = CFG.Lantern.color, CFG.Lantern.brightness, CFG.Lantern.range, false
	glow.Parent = flame
end

local function outside(m: Instance, o: CFrame)
	-- dusk, in bands that are too narrow to read as stripes
	local n, stops = CFG.SkyBands, CFG.Dusk
	for i = 0, n - 1 do
		local t = i / (n - 1) * (#stops - 1)
		local k = math.min(math.floor(t), #stops - 2)
		local band = part(m, o, V(46, 1.05, 0.2), CF(6, -1 + i, -27), stops[k + 1]:Lerp(stops[k + 2], t - k):Lerp(Color3.new(), 0.35), NEON)
		band.Name = "Dusk"
	end
	part(m, o, V(46, 1, 20), CF(6, -0.9, -18), Color3.fromRGB(52, 46, 44), Enum.Material.Ground)
	-- the Carriage, waiting
	local c = o * CF(6.4, 0, -15) * CFrame.Angles(0, -0.12, 0)
	part(m, c, V(9, 4.2, 4), CF(0, 4, 0), CFG.Coach, WOOD)
	part(m, c, V(9.6, 0.4, 4.6), CF(0, 6.3, 0), CFG.Beam, WOOD)
	part(m, c, V(7, 0.4, 3.6), CF(0, 6.65, 0), CFG.Beam, WOOD)
	part(m, c, V(9.05, 0.16, 4.06), CF(0, 3.1, 0), CFG.Brass, METAL)
	for _, x in ipairs({ -3, 0, 3 }) do
		part(m, c, V(1.7, 1.7, 0.1), CF(x, 4.6, 2.02), CFG.Window:Lerp(Color3.new(), 0.25), NEON)
	end
	for _, x in ipairs({ -3, 3 }) do
		part(m, c, V(0.25, 3.4, 3.4), CF(x, 1.7, 2.3) * FACING, CFG.Beam, WOOD, Enum.PartType.Cylinder)
		part(m, c, V(0.27, 2.8, 2.8), CF(x, 1.7, 2.3) * FACING, CFG.Wall, WOOD, Enum.PartType.Cylinder)
		part(m, c, V(0.32, 0.7, 0.7), CF(x, 1.7, 2.3) * FACING, CFG.Brass, METAL, Enum.PartType.Cylinder)
		for a = 0, 2 do
			part(m, c, V(0.18, 3, 0.18), CF(x, 1.7, 2.45) * CFrame.Angles(0, 0, a * math.pi / 3), CFG.Beam, WOOD)
		end
	end
end

function Stage.new(quality: number?): Stage
	local origin = CF(0, CFG.Height, 0)
	local world = Instance.new("Model")
	world.Name = "CreatorStage"
	room(world, origin)
	outside(world, origin)
	for _, l in ipairs({ CFG.Key, CFG.Fill, CFG.Rim }) do spot(world, origin, l, V(0, 3, 0)) end
	world.Parent = Workspace

	local self = setmetatable({}, Stage) :: any
	self.world = world
	self.origin = origin
	self.camera = Workspace.CurrentCamera
	local cam = self.camera
	self.before = { CameraType = cam.CameraType, FieldOfView = cam.FieldOfView, CFrame = cam.CFrame }
	if (quality or 3) >= CFG.BlurFromQuality then
		local blur = Instance.new("DepthOfFieldEffect")
		blur.Name = "CreatorBlur"
		for prop, value in pairs(CFG.Blur) do (blur :: any)[prop] = value end
		blur.Parent = Lighting
		self.blur = blur
	end
	return self
end

-- Keeps the figure sharp and the Carriage soft while the camera moves in and out.
function Stage.setFocus(self: any, distance: number)
	if self.blur then self.blur.FocusDistance = distance end
end

function Stage.destroy(self: any)
	if self.blur then self.blur:Destroy() end
	self.world:Destroy()
	for prop, value in pairs(self.before) do self.camera[prop] = value end
end

return Stage
