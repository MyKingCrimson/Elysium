--!strict
-- Purpose: the things a diver sees: the sea floor, the sites' models, weed, lamps, bubbles, eels, fish and jellyfish (through DiveEel and DiveLife), lift bladders, splashes.
-- Dependencies: DiveSites, DiveEel, DiveLife, DiveConfig, ElysiumTheme.Dive, QualityService, Sea; ReplicatedStorage.DiveModels (one Model per site.model, pivot on the floor in its middle; <model>_Low is the light one), ShipClient.Wakes. Client only.
-- Public: start(), step(dt, now, under), splash(position, strength), shipNear(position) -> boolean, kit(kit) (shortens holds with a diver's hook).

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Sites = require(here:WaitForChild("DiveSites")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Eel = require(here:WaitForChild("DiveEel")) :: any
local Life = require(here:WaitForChild("DiveLife")) :: any
local Beasts = require(here:WaitForChild("DiveBeasts")) :: any
local Place = require(here:WaitForChild("DivePlace")) :: any
local LOOK, EEL, LIFT = Config.Look, Config.Eel, Config.Lift

local Scene = {}
local FLOOR = { Cells = { [0] = 20, 28, 36, 44 }, Cell = 16, Snap = 64, Rows = 6, Under = 0.8, Ashore = 3 } -- Rows = rows of corners set a frame; it lies Under studs below ground that was really built; Ashore = seen from the air only where less water than this stands
local WEED = { Max = { [0] = 0, 20, 45, 80 }, Cell = 22, Range = 110, Deepest = -95 }

local folder: Folder
local pry = 1

local function dark(size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.Color, p.Material = size, color, material or Enum.Material.Slate
	return p
end

local function bed(x: number, z: number): number
	return Sites.floor(x, z, Sea.bed(x, z))
end

---------------------------------------------------------------------- the floor: one mesh is shown while its twin is laid ahead of the diver

type Sheet = { mesh: EditableMesh, part: MeshPart, verts: { number }, normals: { number }, colors: { number }, x: number, z: number }
local sheets: { Sheet } = {}
local front, row, busy = 1, 0, false
local cells = 0

local function sheet(n: number): Sheet?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local s: Sheet = { mesh = mesh, part = nil :: any, verts = {}, normals = {}, colors = {}, x = 1e9, z = 1e9 }
	local half = n * FLOOR.Cell / 2
	for j = 0, n do
		for i = 0, n do
			table.insert(s.verts, mesh:AddVertex(Vector3.new(i * FLOOR.Cell - half, 0, j * FLOOR.Cell - half)))
			table.insert(s.normals, mesh:AddNormal(Vector3.yAxis))
			table.insert(s.colors, mesh:AddColor(Color3.new(1, 1, 1), 1))
		end
	end
	local function face(a: number, b: number, c: number)
		local id = mesh:AddTriangle(s.verts[a], s.verts[b], s.verts[c])
		mesh:SetFaceNormals(id, { s.normals[a], s.normals[b], s.normals[c] })
		mesh:SetFaceColors(id, { s.colors[a], s.colors[b], s.colors[c] })
	end
	for j = 0, n - 1 do
		for i = 1, n do
			local a = j * (n + 1) + i
			face(a, a + n + 1, a + 1)
			face(a + 1, a + n + 1, a + n + 2)
		end
	end
	for _, y in { -400, 100 } do -- two specks hold the box around every depth
		mesh:AddTriangle(mesh:AddVertex(Vector3.new(0, y, 0)), mesh:AddVertex(Vector3.new(0.01, y, 0)), mesh:AddVertex(Vector3.new(0, y, 0.01)))
	end
	-- a finished mesh of fixed size only costs the memory it uses; a growing one reserves the largest size, and others go without
	local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(mesh), { FixedSize = true })
	if slimmed and slim then
		mesh:Destroy()
		mesh = slim
		s.mesh = mesh
	end
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("DiveScene: no sea floor:", part)
		mesh:Destroy()
		return nil
	end
	local p = part :: MeshPart
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "DiveFloor", true, false, false, false, false
	p.Material = Enum.Material.Sand
	s.part = p
	return s
end

local function buildFloor(level: number)
	for _, s in sheets do
		s.part:Destroy()
		s.mesh:Destroy()
	end
	table.clear(sheets)
	cells, busy, front = FLOOR.Cells[level], false, 1
	for _ = 1, 2 do
		local s = sheet(cells)
		if s then
			table.insert(sheets, s)
		end
	end
end

local function layRow(s: Sheet, j: number)
	local n, half = cells, cells * FLOOR.Cell / 2
	for i = 0, n do
		local k = j * (n + 1) + i + 1
		local x, z = s.x + i * FLOOR.Cell - half, s.z + j * FLOOR.Cell - half
		local y = bed(x, z)
		local dx, dz = bed(x + 6, z) - y, bed(x, z + 6) - y
		s.mesh:SetPosition(s.verts[k], Vector3.new(x - s.x, y - FLOOR.Under, z - s.z))
		s.mesh:SetNormal(s.normals[k], Vector3.new(-dx, 6, -dz).Unit)
		local tone = Theme.Dive.Floor[Sea.region(x, z)] or Theme.Dive.Floor.orchard
		-- a few broad strokes of light, as if a brush had laid them: never a fine net
		local stroke = math.clamp((math.noise(x * 0.011 + z * 0.004, z * 0.026 - x * 0.006, 9) - 0.12) * 6, 0, 1) * 0.24 * math.exp(y / 120)
		local grain = stroke + 0.86 + 0.14 * math.noise(x * 0.031, z * 0.031, 4) - math.min(0.35, math.sqrt(dx * dx + dz * dz) * 0.06)
		s.mesh:SetColor(s.colors[k], Color3.new(tone.R * grain, tone.G * grain, tone.B * grain))
	end
end

-- From a ship the sand would shine brown through the sea. It is drawn for divers, and for whoever walks where the tide has gone out.
local function stepFloor(eye: Vector3, under: boolean, now: number)
	if #sheets < 2 then
		return
	end
	local shownNow, next_ = sheets[front], sheets[3 - front]
	local seen = if under or Sea.level(eye.X, eye.Z, now) - bed(eye.X, eye.Z) < FLOOR.Ashore then 0 else 1
	for _, s in sheets do
		if s.part.Transparency ~= seen then
			s.part.Transparency = seen
		end
	end
	if busy then
		for _ = 1, FLOOR.Rows do
			if row > cells then
				busy = false
				next_.part.CFrame = CFrame.new(next_.x, -150, next_.z)
				next_.part.Parent, shownNow.part.Parent = folder, nil
				front = 3 - front
				return
			end
			layRow(next_, row)
			row += 1
		end
		return
	end
	local x, z = math.round(eye.X / FLOOR.Snap) * FLOOR.Snap, math.round(eye.Z / FLOOR.Snap) * FLOOR.Snap
	if x ~= shownNow.x or z ~= shownNow.z then
		next_.x, next_.z, row, busy = x, z, 0, true
	end
end

---------------------------------------------------------------------- weed: the same plants in the same places for everybody

type Plant = { parts: { Part }, x: number, y: number, z: number, tall: number, seed: number }
local plants: { [string]: Plant } = {}
local spare: { { Part } } = {}
local planted = 0

local function hash(i: number, j: number): number
	return (math.sin(i * 127.1 + j * 311.7) * 43758.5453) % 1
end

local function plant(i: number, j: number): Plant?
	local h = hash(i, j)
	if h < 0.55 then
		return nil
	end
	local x, z = (i + hash(j, i)) * WEED.Cell, (j + hash(i + 7, j)) * WEED.Cell
	local y = bed(x, z)
	if y > -9 or y < WEED.Deepest or Sites.kept(x, z, 0) then
		return nil
	end
	local parts = table.remove(spare)
	if not parts then
		parts = {}
		for _ = 1, 3 do
			local p = Instance.new("WedgePart")
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Material = true, false, false, false, false, Enum.Material.Fabric
			table.insert(parts :: any, p)
		end
	end
	local made: Plant = { parts = parts :: any, x = x, y = y, z = z, tall = math.min(6 + h * 16, -y - 5), seed = h * 40 }
	for k, p in made.parts do
		p.Color = Theme.Dive.Weed[k]
		p.Size = Vector3.new(0.16, made.tall * (0.6 + 0.2 * k), 1.1)
		p.Parent = folder
	end
	return made
end

local function drop(key: string, p: Plant)
	plants[key] = nil
	planted -= 1
	for _, part in p.parts do
		part.Parent = nil
	end
	table.insert(spare, p.parts)
end

local function stepWeed(eye: Vector3, now: number)
	local most = WEED.Max[Quality.GetLevel()]
	for key, p in plants do
		if (p.x - eye.X) ^ 2 + (p.z - eye.Z) ^ 2 > (WEED.Range + 30) ^ 2 or planted > most then
			drop(key, p)
		end
	end
	-- a few squares looked at each time, round and round
	local reach = math.floor(WEED.Range / WEED.Cell)
	local ci, cj = math.floor(eye.X / WEED.Cell), math.floor(eye.Z / WEED.Cell)
	for n = 1, 6 do
		if planted >= most then
			break
		end
		local i, j = ci + math.random(-reach, reach), cj + math.random(-reach, reach)
		local key = i .. ":" .. j
		if not plants[key] then
			local made = plant(i, j)
			if made then
				plants[key] = made
				planted += 1
			end
		end
	end
	for _, p in plants do
		for k, part in p.parts do
			local a = p.seed + k * 2.1
			local bend = 0.16 + 0.1 * math.sin(now * 0.8 + a)
			part.CFrame = CFrame.new(p.x + math.cos(a) * 0.8, p.y - 0.4, p.z + math.sin(a) * 0.8) * CFrame.Angles(bend, a, 0.08 * math.sin(now * 0.6 + a)) * CFrame.new(0, part.Size.Y / 2, 0)
		end
	end
end

---------------------------------------------------------------------- the sites' models

local standing: { [string]: Model } = {}

-- From above a place is only hinted at: its colours are drawn towards the water's own (Roblox puts no fog inside the sea).
-- What lies there to be taken doesn't show at all: that is what the dive is for.
type Shade = { set: (Color3) -> (), own: Color3, glows: boolean, y: number }
local shades: { [Model]: { list: { Shade }, last: Color3? } } = {}

local function shadesOf(model: Model): { Shade }
	local list: { Shade } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local p: BasePart = d
			table.insert(list, { set = function(c)
				p.Color = c
			end, own = p.Color, glows = p.Material == Enum.Material.Neon, y = p.Position.Y })
		elseif d:IsA("SurfaceAppearance") then
			local s = d :: any
			table.insert(list, { set = function(c)
				s.Color = c
			end, own = s.Color, glows = false, y = (d.Parent :: BasePart).Position.Y })
		end
	end
	return list
end

local function shadeSites(under: boolean, now: number)
	for model in shades do
		if not model.Parent then
			shades[model] = nil
		end
	end
	local function shade(model: Model, site: any) -- site: x, floor, z
		local s = shades[model]
		if not s then
			s = { list = shadesOf(model), last = nil }
			shades[model] = s
		end
		local probe = Life.fromAbove(Color3.new(1, 1, 1), false, site.x, site.floor + 6, site.z, under, now)
		local last = s.last
		if not last or math.abs(probe.R - last.R) + math.abs(probe.G - last.G) + math.abs(probe.B - last.B) > 0.01 then -- tide, hour or eye have changed it
			s.last = probe
			for _, one in s.list do
				one.set(Life.fromAbove(one.own, one.glows, site.x, one.y, site.z, under, now))
			end
		end
	end
	for _, site in Sites.Sites do
		local model = standing[site.id]
		if model then
			shade(model, site)
		end
	end
	for _, l in Place.all() do
		shade(l.model, l.spot)
	end
end

local covered = false
local function cover(child: Instance)
	if child:IsA("Model") and child:GetAttribute("DiveFind") then
		for _, p in child:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = if covered then 1 else 0
			end
		end
	end
end

-- another quality level may want the other version of a place: put all away, the next look brings the right one
local function changeSites()
	for id, model in standing do
		standing[id] = nil
		shades[model] = nil
		model:Destroy()
	end
end

local function stepSites(eye: Vector3)
	local models = ReplicatedStorage:FindFirstChild("DiveModels")
	if not models then
		return
	end
	for _, site in Sites.Sites do
		local near = eye.Y > LOOK.Lowest and not Sites.kept(site.x, site.z, 0) and (site.x - eye.X) ^ 2 + (site.z - eye.Z) ^ 2 < (site.radius + LOOK.Range) ^ 2
		local model = standing[site.id]
		if near and not model then
			local light = Quality.GetLevel() <= LOOK.LightUpTo and models:FindFirstChild(site.model .. "_Low")
			local source = light or models:FindFirstChild(site.model)
			if source and source:IsA("Model") then
				local copy = source:Clone()
				copy.Name = site.model
				copy:PivotTo(CFrame.new(site.x, site.floor, site.z) * CFrame.Angles(0, site.yaw, 0))
				copy.Parent = folder
				standing[site.id] = copy
			end
		elseif model and not near then
			standing[site.id] = nil
			shades[model] = nil
			model:Destroy()
		end
	end
end

---------------------------------------------------------------------- lamps and bubbles on swimmers

type Dress = { bubbles: ParticleEmitter, mouth: Attachment, lamp: Part?, light: PointLight? }
local dressed: { [Model]: Dress } = {}

local function undress(char: Model)
	local d = dressed[char]
	dressed[char] = nil
	if d then
		d.mouth:Destroy()
		if d.lamp then
			d.lamp:Destroy()
		end
	end
end

local function dress(char: Model): Dress?
	local head = char:FindFirstChild("Head")
	if not head then
		return nil
	end
	local mouth = Instance.new("Attachment")
	mouth.Name, mouth.Position = "DiveMouth", Vector3.new(0, -0.3, -0.6)
	mouth.Parent = head
	local e = Instance.new("ParticleEmitter")
	e.Color, e.LightEmission = ColorSequence.new(Theme.Dive.Bubble), 0.3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 0.3) })
	e.Transparency = NumberSequence.new(0.35, 0.8)
	e.Lifetime, e.Speed, e.Acceleration, e.SpreadAngle = NumberRange.new(1.6, 2.8), NumberRange.new(1, 2.5), Vector3.new(0, 7, 0), Vector2.new(24, 24)
	e.Enabled = false
	e.Parent = mouth
	local d: Dress = { bubbles = e, mouth = mouth }
	dressed[char] = d
	return d
end

local function stepSwimmers(eye: Vector3, now: number)
	local level = Quality.GetLevel()
	for char in dressed do
		if not char.Parent or char:GetAttribute("SeaSwim") ~= true and not char:GetAttribute("DiveLamp") then
			undress(char)
		end
	end
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char.PrimaryPart
		if char and root and (char:GetAttribute("SeaSwim") == true or char:GetAttribute("DiveLamp")) and (root.Position - eye).Magnitude < LOOK.Range then
			local d = dressed[char] or dress(char)
			if d then
				-- a breath let go every few seconds, more with a hard stroke
				local under = if player:GetAttribute("InCave") and player:GetAttribute("InCave") ~= "Below" then char:GetAttribute("Swim") == "under" else d.mouth.WorldPosition.Y < (if Sea.at then Sea.at(root.Position.Y) else Sea).height(root.Position.X, root.Position.Z, now) -- [ElysiumMines] in a mine the server's word
				local beat = (now * 0.35 + #player.Name * 0.31) % 1 < 0.22
				d.bubbles.Rate = LOOK.Bubbles[level]
				d.bubbles.Enabled = under and beat
				local lit = char:GetAttribute("DiveLamp")
				local hand = char:FindFirstChild("LeftHand")
				if type(lit) == "number" and lit > now and hand and hand:IsA("BasePart") then
					if not d.lamp then
						local lamp = dark(Vector3.new(0.42, 0.55, 0.42), Theme.Dive.Lamp, Enum.Material.Neon)
						lamp.Name, lamp.Anchored, lamp.Massless = "DiveLamp", false, true
						local light = Instance.new("PointLight")
						light.Color, light.Range, light.Brightness, light.Shadows = Theme.Dive.LampCast, Config.Lamp.Range, Config.Lamp.Brightness, false
						light.Parent = lamp
						local weld = Instance.new("Weld")
						weld.Part0, weld.Part1, weld.C0 = hand, lamp, CFrame.new(0, -0.9, 0)
						weld.Parent = lamp
						for _, up in { 0.34, -0.34 } do -- its iron cap and foot
							local iron, hold = dark(Vector3.new(0.6, 0.14, 0.6), Theme.Dive.Iron, Enum.Material.Metal), Instance.new("Weld")
							iron.Anchored, iron.Massless = false, true
							hold.Part0, hold.Part1, hold.C0 = lamp, iron, CFrame.new(0, up, 0)
							hold.Parent, iron.Parent = iron, lamp
						end
						lamp.Parent = folder
						d.lamp, d.light = lamp, light
					end
					local left = math.clamp((lit - now) / 12, 0, 1);
					(d.light :: PointLight).Brightness = Config.Lamp.Brightness * (0.35 + 0.65 * left) * (0.94 + 0.06 * math.sin(now * 5.3))
				elseif d.lamp then
					d.lamp:Destroy()
					d.lamp, d.light = nil, nil
				end
			end
		end
	end
end

---------------------------------------------------------------------- eels, lifts, finds: the server's parts, drawn here

local eels: { [Instance]: any } = {}

-- What an eel sees: the nearest swimmer, and whether a lamp shines on it.
local function stepEel(e: any, dt: number, now: number, eye: Vector3)
	local hole = (e.burrow :: BasePart).Position
	local nearest: Vector3?, best, lamp = nil, EEL.Sees * 1.6, false
	for char, d in dressed do
		local root = char.PrimaryPart
		local far = root and (root.Position - hole).Magnitude or math.huge
		if root and far < best then
			nearest, best = root.Position, far
		end
		if d.lamp and far < EEL.Sees then
			lamp = true
		end
	end
	Eel.step(e, dt, now, eye, nearest, lamp)
end

local function came(child: Instance)
	cover(child)
	if not child:IsA("BasePart") then
		if child:IsA("Model") and child:GetAttribute("DiveFind") then
			local prompt = child:FindFirstChildWhichIsA("ProximityPrompt", true)
			local kind = Sites.Kinds[child:GetAttribute("DiveFind")]
			if prompt and kind then
				prompt.HoldDuration = kind.hold * (if kind.sealed then pry else 1)
			end
		end
		return
	end
	if child.Name ~= "DiveEel" then
		return
	end
	eels[child] = Eel.new(child, folder)
end

local function went(child: Instance)
	local e = eels[child]
	if e then
		eels[child] = nil
		Eel.drop(e)
	end
end

local function stepLifts(finds: Instance, now: number)
	for _, part in finds:GetChildren() do
		if part.Name == "DiveLift" and part:IsA("BasePart") then
			local y0, t0 = part:GetAttribute("Y0"), part:GetAttribute("T0")
			if type(y0) == "number" and type(t0) == "number" then
				local p = part.Position
				part.CFrame = CFrame.new(p.X, math.min(Sea.height(p.X, p.Z, now), y0 + (now - t0) * LIFT.Rise), p.Z) * CFrame.Angles(0.1 * math.sin(now), now * 0.3, 0)
			end
		end
	end
end

function Scene.kit(kit: any)
	if kit.pry == pry then
		return
	end
	pry = kit.pry
	local finds = workspace:FindFirstChild("DiveFinds")
	if finds then
		for _, child in finds:GetChildren() do
			if child:IsA("Model") then
				came(child)
			end
		end
	end
end

---------------------------------------------------------------------- splashes, ships

local splashPart: Part, splashDrops: ParticleEmitter, splashRing: ParticleEmitter

function Scene.splash(at: Vector3, strength: number)
	splashPart.CFrame = CFrame.new(at)
	local level = Quality.GetLevel()
	splashDrops.Speed = NumberRange.new(8 + 14 * strength, 14 + 26 * strength)
	splashDrops:Emit(math.floor((6 + 34 * strength) * (0.4 + 0.2 * level)))
	splashRing:Emit(1)
end

local function buildSplash()
	splashPart = dark(Vector3.new(3, 0.2, 3), Theme.Sea.foam)
	splashPart.Name, splashPart.Transparency = "DiveSplash", 1
	splashPart.Parent = folder
	local function emitter(size: NumberSequence, life: NumberRange): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Color, e.Size, e.Lifetime, e.Rate = ColorSequence.new(Theme.Sea.foam), size, life, 0
		e.Transparency = NumberSequence.new(0.2, 1)
		e.EmissionDirection = Enum.NormalId.Top
		e.Parent = splashPart
		return e
	end
	splashDrops = emitter(NumberSequence.new(0.35, 0.12), NumberRange.new(0.5, 1.1))
	splashDrops.Acceleration, splashDrops.SpreadAngle = Vector3.new(0, -60, 0), Vector2.new(38, 38)
	splashRing = emitter(NumberSequence.new(2, 11), NumberRange.new(1.4, 1.4))
	splashRing.Orientation, splashRing.Speed = Enum.ParticleOrientation.VelocityPerpendicular, NumberRange.new(0.01)
end

local wakes: any
function Scene.shipNear(at: Vector3): boolean
	if not wakes then
		local ships = ReplicatedStorage:FindFirstChild("Ships")
		local client = ships and ships:FindFirstChild("ShipClient")
		wakes = client and (require :: any)(client).Wakes or false
	end
	for _, w in wakes or {} do
		local reach = w.length / 2 + Config.Climb.ShipReach
		if (w.x - at.X) ^ 2 + (w.z - at.Z) ^ 2 < reach * reach then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------- frame

local slow = 0
function Scene.step(dt: number, now: number, under: boolean)
	local eye = workspace.CurrentCamera.CFrame.Position
	local finds = workspace:FindFirstChild("DiveFinds")
	slow -= dt
	local often = slow <= 0
	if often then
		slow = 0.5
		stepSites(eye)
		shadeSites(under, now)
	end
	if finds and covered == under then
		covered = not under
		for _, child in finds:GetChildren() do
			cover(child)
		end
	end
	stepSwimmers(eye, now)
	if finds then
		stepLifts(finds, now)
	end
	Place.step(dt, now, eye, under) -- also on land: that is where a place is put away
	if Players.LocalPlayer:GetAttribute("InCave") or not Sea.covers(eye.X, eye.Z) or eye.Y > 60 or eye.Y < LOOK.Lowest then -- nobody sees the sea from inside a mine
		return
	end
	stepFloor(eye, under, now)
	Life.step(dt, now, under)
	Beasts.step(dt, now, under)
	if under then
		stepWeed(eye, now)
		for _, e in eels do
			stepEel(e, dt, now, eye)
		end
	end
end

function Scene.start()
	folder = Instance.new("Folder")
	folder.Name = "DiveScene"
	folder.Parent = workspace
	buildSplash()
	Place.start(folder)
	Quality.OnChanged(changeSites)
	task.spawn(function()
		buildFloor(Quality.GetLevel())
		Quality.OnChanged(buildFloor)
	end)
	task.spawn(function()
		local finds = workspace:WaitForChild("DiveFinds")
		finds.ChildAdded:Connect(function(child)
			task.defer(came, child)
		end)
		finds.ChildRemoved:Connect(went)
		for _, child in finds:GetChildren() do
			came(child)
		end
	end)
end

return Scene
