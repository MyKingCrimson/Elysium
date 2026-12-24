--!strict
--!native
-- Purpose: puts SeaSurface's numbers on the screen: four water meshes around the camera, foam lace, flat far sea.
-- Dependencies: SeaSurface, SeaFar, SeaLight, SeaConfig, SeaClock, SeaPaint, SeaRelief, ElysiumTheme.Sea, QualityService, AssetService's editable meshes.
-- Public: start() -> boolean, stop(), step(dt), stats(), useShips(client). One step a frame; every ring is worked out in slices.

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared.SeaConfig)
local Sea = require(shared.Sea)
local SeaClock = require(shared.SeaClock)
local SeaSurface = require(shared.SeaSurface)
local SeaFar = require(shared.SeaFar)
local SeaLight = require(shared.SeaLight)
local QualityService = require(shared.QualityService)
local Theme = require(shared.ElysiumTheme) :: any
local SeaPaint = require((script.Parent :: any).SeaPaint)
local SeaCollar = require((script.Parent :: any).SeaCollar)
local SeaSpray = require((script.Parent :: any).SeaSpray)
local SeaGlint = require((script.Parent :: any).SeaGlint)
local SeaRelief = require((script.Parent :: any).SeaRelief)
local SkySystem = shared:FindFirstChild("SkySystem") and require(shared.SkySystem) :: any

local SeaRender = {}
local LOOK = Config.Look
local REACH = LOOK.Reach
local BOX = 300 -- half the height of a mesh's box; keeps its middle on the part's middle

type Sheet = { mesh: EditableMesh, part: MeshPart, map: { number }, verts: { number }, normals: { number }, colors: { number }, uvs: { number }, uvAt: { Vector2 }, sizes: { number }, ox: number, oz: number, coarse: number, lift: number, tile: number }
type Ring = { a: number, b: number, period: number, t0: number, t1: number, cursor: number }

local folder: Folder?
local surface: any
local sheets: { Sheet } = {}
local foam: Sheet?
local rings: { Ring } = {}
type Flat = { part: Part, tile: SeaFar.Tile }
local flats: { Flat } = {} -- the far sea, fixed in the world
local skirt: { { part: Part, x: number, z: number } } = {} -- the flat pieces that travel with the waves
local flatAt = 0 -- how far the tide has got in the list
local tones: any = nil
local swellLook: Content? = nil
local hours: { any } = {}
local from: { Vector3 }, to: { Vector3 } = {}, {}
local shown: { Vector3 } = {}
local connections: { RBXScriptConnection } = {}
local images: { any } = {}
local lastCost = 0
local ships: any = nil
local collars: any, spray: any, glints: any, relief: any = nil, nil, nil, nil

local function rgb(c: Color3): { number }
	return { c.R, c.G, c.B }
end

local function palette(): any
	local out: any = { foam = rgb(Theme.Sea.foam), sand = rgb(Theme.Sea.sand), light = rgb(Theme.Sea.light), coral = rgb(Theme.Sea.coral) }
	for _, region in Config.Regions do
		local tone = Theme.Sea[region.id]
		out[region.id] = { deep = rgb(tone.deep), mid = rgb(tone.mid), shallow = rgb(tone.shallow), glow = rgb(tone.glow) }
	end
	return out
end

---------------------------------------------------------------- building
local function picture(pixels: buffer): EditableImage?
	local size = Vector2.new(LOOK.Texture, LOOK.Texture)
	local image = AssetService:CreateEditableImage({ Size = size })
	if image then
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		table.insert(images, image)
	end
	return image
end

-- keep(x, z) chooses the triangles by their middle, given in studs from the grid's middle.
local function sheet(ox: number, oz: number, tile: number, coarse: number, lift: number, dress: (MeshPart) -> (), keep: (number, number) -> boolean): Sheet?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil -- the device's memory for editable meshes is spent
	end
	local s = surface
	local mine: { [number]: number } = {}
	local out: Sheet = { mesh = mesh, part = nil :: any, map = {}, verts = {}, normals = {}, colors = {}, uvs = {}, uvAt = {}, sizes = {}, ox = ox, oz = oz, lift = lift, tile = tile, coarse = coarse }
	local function corner(i: number): number
		local n = mine[i]
		if not n then
			n = #out.map + 1
			mine[i] = n
			out.map[n] = i
			out.verts[n] = mesh:AddVertex(Vector3.new(s.gx[i] - ox, 0, s.gz[i] - oz))
			out.normals[n] = mesh:AddNormal(Vector3.yAxis)
			out.colors[n] = mesh:AddColor(Color3.new(1, 1, 1), 1)
		end
		return n
	end
	-- a corner between two rings has a place in the picture for each of them
	local spots: { [number]: number } = {}
	local function uv(i: number, size: number): number
		local key = i * 16 + size
		local n = spots[key]
		if not n then
			n = #out.uvs + 1
			spots[key] = n
			out.uvAt[n] = Vector2.new(s.gx[i], s.gz[i]) / (tile * 2 ^ size)
			out.sizes[n] = tile * 2 ^ size
			out.uvs[n] = mesh:AddUV(out.uvAt[n])
		end
		return out.uvs[n]
	end
	local function face(a: number, b: number, c: number): number
		local id = mesh:AddTriangle(out.verts[a], out.verts[b], out.verts[c])
		mesh:SetFaceNormals(id, { out.normals[a], out.normals[b], out.normals[c] })
		mesh:SetFaceColors(id, { out.colors[a], out.colors[b], out.colors[c] })
		return id
	end
	for k = 1, #s.tris, 3 do
		local a, b, c = s.tris[k], s.tris[k + 1], s.tris[k + 2]
		if keep((s.gx[a] + s.gx[b] + s.gx[c]) / 3, (s.gz[a] + s.gz[b] + s.gz[c]) / 3) then
			local id = face(corner(a), corner(b), corner(c))
			-- the finest corner tells which ring the triangle belongs to
			local size = math.max(math.min(s.level[a], s.level[b], s.level[c]) - coarse + 1, 0)
			mesh:SetFaceUVs(id, { uv(a, size), uv(b, size), uv(c, size) })
		end
	end
	if #out.map == 0 then
		mesh:Destroy()
		return nil
	end
	-- two specks far above and below hold the box around the waves
	for _, y in { -BOX, BOX } do
		local v = { mesh:AddVertex(Vector3.new(0, y, 0)), mesh:AddVertex(Vector3.new(0.01, y, 0)), mesh:AddVertex(Vector3.new(0, y, 0.01)) }
		mesh:AddTriangle(v[1], v[2], v[3])
	end
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("SeaRender: no water mesh:", part)
		mesh:Destroy()
		return nil
	end
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.DoubleSided = true
	part.Material = Enum.Material.SmoothPlastic
	dress(part)
	part.Parent = folder
	out.part = part
	return out
end

local function flat(): Part
	local p = Instance.new("Part")
	p.Name = "Far"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = LOOK.Shine
	p.Size = Vector3.new(LOOK.Tile, LOOK.FarDeep, LOOK.Tile)
	return p
end

-- Long swell and cloud shade on a flat piece, so that the sea goes on moving away to the horizon.
local function flatWithSwell(): Part
	local p = flat()
	if swellLook then
		local texture = Instance.new("Texture")
		texture.Face = Enum.NormalId.Top
		texture.StudsPerTileU, texture.StudsPerTileV = LOOK.SwellTile, LOOK.SwellTile
		texture.ColorMapContent = swellLook
		texture.Parent = p
	end
	return p
end

local function lay(p: Part, tile: SeaFar.Tile, y: number)
	p.CFrame = CFrame.new(tile.x, y - LOOK.FarDeep / 2, tile.z)
end

local function buildFar()
	for _, tile in SeaFar.tiles(tones) do
		local p = flatWithSwell()
		p.Color = Color3.new(tile.r, tile.g, tile.b)
		table.insert(flats, { part = p, tile = tile })
	end
	for _, at in SeaFar.skirt() do
		table.insert(skirt, { part = flatWithSwell(), x = at[1], z = at[2] })
	end
end

-- The tide in the fixed pieces, a few of them at a time.
local function sinkFar(now: number, share: number)
	for _ = 1, math.min(math.ceil(#flats * share), #flats) do
		flatAt = flatAt % #flats + 1
		local f = flats[flatAt]
		local y = SeaFar.level(f.tile, now) - LOOK.FarStep
		lay(f.part, f.tile, y)
		f.part.Color = Color3.new(SeaFar.colour(f.tile, y, surface.air, surface.eye))
	end
end

-- After the waves moved: which fixed pieces make room, and where the travelling ones lie.
local function placeFar(now: number)
	local cx, cz = surface.cx, surface.cz
	for _, f in flats do
		local parent = if SeaFar.under(f.tile, cx, cz) then nil else folder
		if f.part.Parent ~= parent then
			f.part.Parent = parent
		end
	end
	for _, s in skirt do
		local tile = SeaFar.tile(cx + s.x, cz + s.z, tones)
		if tile then
			local y = SeaFar.level(tile, now)
			s.part.Color = Color3.new(SeaFar.colour(tile, y, surface.air, surface.eye))
			lay(s.part, tile, y)
		end
		s.part.Parent = if tile then folder else nil
	end
end

---------------------------------------------------------------- moving
-- Hands the surface the light of this moment and the place of the eye.
local function lightUp()
	local eye = workspace.CurrentCamera.CFrame.Position
	local sun = Lighting:GetSunDirection()
	if sun.Y < -0.08 then
		sun = Lighting:GetMoonDirection()
	end
	local grey = math.clamp((Sea.rough(SeaClock.now()) - 1) / 0.5, 0, 1) * Config.Light.Grey
	surface.air = SeaLight.air(hours, Lighting.ClockTime, sun.X, sun.Y, sun.Z, grey)
	surface.eye = { eye.X, eye.Y, eye.Z }
	local side: Vector3? = if SkySystem and SkySystem.rainSide then SkySystem.rainSide() else nil
	if side then
		surface.air.rain, surface.air.rainTone = { side.X, side.Z }, rgb(Theme.Sea.rain)
	end
end

local function vectors(into: { Vector3 }, a: number, b: number)
	local X, Y, Z = surface.x, surface.y, surface.z
	for i = a, b do
		into[i] = Vector3.new(X[i], Y[i], Z[i])
	end
end

local function paint(target: Sheet, a: number, b: number, lace: boolean)
	local s = surface
	local nIds, nVals, cIds, cVals, aVals = {}, {}, {}, {}, {}
	local storm = if s.air then s.air.grey else 0
	local k = 0
	for n, i in target.map do
		if i >= a and i <= b then
			k += 1
			nIds[k], nVals[k] = target.normals[n], Vector3.new(s.nx[i], s.ny[i], s.nz[i])
			cIds[k] = target.colors[n]
			if lace then
				local m = s.light[i]
				cVals[k] = Theme.Sea.foam:Lerp(Theme.Sea.light, m)
				aVals[k] = math.clamp(s.foam[i] * (1 + Config.Light.FoamLift * storm), 0, 0.95)
			else
				cVals[k] = Color3.new(s.r[i], s.g[i], s.b[i])
			end
		end
	end
	if k > 0 then
		target.mesh:BatchSetValues(nIds, nVals)
		target.mesh:BatchSetValues(cIds, cVals)
		if lace then
			target.mesh:BatchSetValues(cIds, aVals)
		end
	end
end

local function paintAll(a: number, b: number)
	for _, target in sheets do
		paint(target, a, b, false)
	end
	if foam then
		paint(foam, a, b, true)
	end
end

local function put(target: Sheet)
	local values = table.create(#target.map)
	local shift = Vector3.new(surface.cx + target.ox, -target.lift, surface.cz + target.oz)
	for n, i in target.map do
		values[n] = shown[i] - shift
	end
	target.mesh:BatchSetValues(target.verts, values)
end

-- The pictures lie on the sea, not on the grid: when the grid jumps, their corners move on by as much.
local function slidePicture(target: Sheet)
	local wrap = target.tile * 2 ^ math.max(LOOK.Rings - target.coarse + 1, 0) -- the largest repeat, a multiple of all others
	local x, z = surface.cx % wrap, surface.cz % wrap
	local values = table.create(#target.uvs)
	for n, at in target.uvAt do
		values[n] = at + Vector2.new(x, z) / target.sizes[n]
	end
	target.mesh:BatchSetValues(target.uvs, values)
end

local function placeParts(now: number)
	for _, target in sheets do
		target.part.CFrame = CFrame.new(surface.cx + target.ox, 0, surface.cz + target.oz)
		slidePicture(target)
	end
	if foam then
		foam.part.CFrame = CFrame.new(surface.cx + foam.ox, 0, surface.cz + foam.oz)
		slidePicture(foam)
	end
	placeFar(now)
end

-- Works out and shows every ring at once: at the start and after the sea was hidden.
local function whole(now: number)
	surface:follow(workspace.CurrentCamera.CFrame.X, workspace.CurrentCamera.CFrame.Z)
	placeParts(now)
	for _, ring in rings do
		surface:move(now, ring.a, ring.b)
		surface:slope(ring.a, ring.b)
		vectors(from, ring.a, ring.b)
		vectors(to, ring.a, ring.b)
		paintAll(ring.a, ring.b)
		ring.t0, ring.t1, ring.cursor = now, now + ring.period, ring.a
	end
end

local function recentre(now: number)
	local ids, old = table.clone(surface.ids), {}
	if not surface:follow(workspace.CurrentCamera.CFrame.X, workspace.CurrentCamera.CFrame.Z) then
		return
	end
	-- corners that stand on the same spot of the sea keep their motion; only new ones are worked out
	for i, id in ids do
		old[id] = i
	end
	local a, b = table.clone(from), table.clone(to)
	for _, ring in rings do
		for i = ring.a, ring.b do
			local j = old[surface.ids[i]]
			if j and surface.level[j] <= surface.level[i] and from[j] then
				from[i], to[i] = a[j], b[j]
			else
				surface:move(ring.t1, i, i)
				local v = Vector3.new(surface.x[i], surface.y[i], surface.z[i])
				from[i], to[i] = v, v
			end
		end
		ring.cursor = ring.a
	end
	placeParts(now)
end

local function hidden(): boolean
	local player = game:GetService("Players").LocalPlayer
	return workspace.CurrentCamera.CFrame.Z > LOOK.HideZ or (player and player:GetAttribute("InCave") == true)
end

-- The sailing thread's client hands over its list: { x, z, yaw, speed, length, beam, slam, dig, leanX, leanZ } per ship.
-- lean = how much her deck rises per stud towards +X and +Z; without it she counts as level.
function SeaRender.useShips(client: any)
	ships = client
end

-- No wave may stand on a deck: inside a ship the water stays under the boards. The hull hides the rest.
local function emptyHulls(now: number)
	local wakes = ships and ships.Wakes
	if not wakes then
		return
	end
	local last = rings[math.min(2, #rings)].b
	for _, ship in wakes do
		local dx, dz = ship.x - surface.cx, ship.z - surface.cz
		if dx * dx + dz * dz < 160000 then
			local top = Sea.height(ship.x, ship.z, now) + ship.beam * LOOK.DeckShare
			local leanX, leanZ = ship.leanX or 0, ship.leanZ or 0
			local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
			local long, wide = ship.length * 0.46, ship.beam * 0.5
			for i = 1, last do
				local v = shown[i]
				local px, pz = v.X - ship.x, v.Z - ship.z
				local deck = top + px * leanX + pz * leanZ
				if v.Y > deck then
					local along = (px * ax + pz * az) / long
					local side = (px * az - pz * ax) / wide
					if along * along * along * along + side * side < 1 then
						shown[i] = Vector3.new(v.X, deck, v.Z)
					end
				end
			end
		end
	end
end

function SeaRender.step(dt: number)
	if not surface or not folder then
		return
	end
	if hidden() then
		folder.Parent = nil
		return
	end
	local clock = os.clock()
	local now = SeaClock.now()
	if folder.Parent ~= workspace then
		folder.Parent = workspace
		whole(now)
	end
	lightUp()
	recentre(now)
	surface.ships = if ships then ships.Wakes else nil
	for _, ring in rings do
		-- a slice of the next picture of this ring, ready just before the last one is reached
		local aim = ring.t1 + ring.period
		if ring.cursor <= ring.b then
			local share = math.ceil((ring.b - ring.a + 1) * math.min(dt * 1.15 / ring.period, 1))
			local stop = math.min(ring.cursor + share, ring.b)
			surface:move(aim, ring.cursor, stop)
			ring.cursor = stop + 1
		end
		if now >= ring.t1 then
			if ring.cursor <= ring.b then
				surface:move(aim, ring.cursor, ring.b)
			end
			surface:slope(ring.a, ring.b)
			for i = ring.a, ring.b do
				from[i] = to[i]
			end
			vectors(to, ring.a, ring.b)
			paintAll(ring.a, ring.b)
			ring.t0, ring.t1 = ring.t1, aim
			if now > ring.t1 then -- a long frame: start again from here
				ring.t0, ring.t1 = now, now + ring.period
			end
			ring.cursor = ring.a
		end
		local k = math.clamp((now - ring.t0) / (ring.t1 - ring.t0), 0, 1)
		for i = ring.a, ring.b do
			shown[i] = from[i]:Lerp(to[i], k)
		end
	end
	emptyHulls(now)
	for _, target in sheets do
		put(target)
	end
	if foam then
		put(foam)
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	if collars then
		collars:step(now, dt, eye, surface.ships)
	end
	if spray then
		spray:step(dt, surface, eye, now)
	end
	if glints then
		glints:step(dt, surface, eye, now)
	end
	if relief then
		relief:step(now, surface.air.grey)
	end
	sinkFar(now, dt / LOOK.FarTurn)
	lastCost += (os.clock() - clock - lastCost) * 0.05
end

---------------------------------------------------------------- start and stop
local function clear()
	if collars then
		collars:destroy()
	end
	if spray then
		spray:destroy()
	end
	if glints then
		glints:destroy()
	end
	if relief then
		relief:destroy()
	end
	collars, spray, glints, relief = nil, nil, nil, nil
	for _, target in sheets do
		target.part:Destroy()
		target.mesh:Destroy()
	end
	if foam then
		foam.part:Destroy()
		foam.mesh:Destroy()
		foam = nil
	end
	for _, f in flats do
		f.part:Destroy()
	end
	for _, s in skirt do
		s.part:Destroy()
	end
	table.clear(sheets)
	table.clear(flats)
	table.clear(skirt)
	flatAt = 0
	table.clear(rings)
	surface = nil
end

local strokes: EditableImage?, laceLook: Content?
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

local function build(level: number): boolean
	clear()
	local n = LOOK.Cells[level]
	tones = tones or palette()
	if #hours == 0 then
		for _, h in Theme.Sea.Sky do
			table.insert(hours, { hour = h.hour, toward = rgb(h.toward), away = rgb(h.away), high = rgb(h.high), sun = rgb(h.sun), road = h.road })
		end
	end
	surface = SeaSurface.new({ n = n, cell = REACH / 2 ^ (LOOK.Rings - 1) / (n / 2), levels = LOOK.Rings }, tones)
	surface.ground = function(x: number, z: number): number?
		local hit = workspace:Raycast(Vector3.new(x, 30, z), Vector3.new(0, -90, 0), rays)
		return hit and hit.Position.Y
	end
	for i = 1, LOOK.Rings do
		rings[i] = { a = surface.first[i], b = surface.first[i + 1] - 1, period = 1 / LOOK.Rate[level][i], t0 = 0, t1 = 0, cursor = surface.first[i] }
	end
	relief = SeaRelief.new(level)
	-- four quarters, and with a relief the first ring for itself: right before the camera the water must sparkle less
	local inner = if relief then REACH / 2 ^ (LOOK.Rings - 1) else 0
	for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, if relief then { 0, 0 } else nil } do
		local close = q[1] == 0
		local made = sheet(q[1] * REACH / 2, q[2] * REACH / 2, LOOK.StrokeTile, LOOK.StrokeFrom, 0, function(part)
			part.Name = "Water"
			part.Reflectance = LOOK.Shine
			part.Color = Color3.new(1, 1, 1) -- under a relief the corners' colours are multiplied by it
			if not (relief and relief:dress(part, close)) and strokes then
				part.TextureContent = Content.fromObject(strokes)
			end
		end, function(x, z)
			local near = math.max(math.abs(x), math.abs(z)) < inner
			return if close then near else x * q[1] > 0 and z * q[2] > 0 and not near
		end)
		if not made then
			clear()
			return false
		end
		table.insert(sheets, made)
	end
	if laceLook then
		local half = REACH / 2 ^ (LOOK.Rings - LOOK.Foam[level])
		foam = sheet(0, 0, LOOK.LaceTile, LOOK.LaceFrom, 0.12, function(part)
			part.Name = "Foam"
			part.TextureContent = laceLook
			part.Transparency = LOOK.FoamClear
		end, function(x, z)
			return math.max(math.abs(x), math.abs(z)) < half
		end)
	end
	if laceLook and folder then
		collars = SeaCollar.new(folder, laceLook, level)
	end
	if folder then
		spray = SeaSpray.new(folder, level)
		glints = if relief then nil else SeaGlint.new(folder, level) -- a relief makes its own glints
	end
	lightUp()
	buildFar()
	sinkFar(SeaClock.now(), 1)
	whole(SeaClock.now())
	return true
end

function SeaRender.start(): boolean
	if folder then
		return true
	end
	SeaClock.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientSea"
	folder.Parent = workspace
	rays.FilterDescendantsInstances = { folder }
	strokes = picture(SeaPaint.ripples(LOOK.Texture, 11, LOOK.StrokeTone, LOOK.StrokeDepth))
	-- A SurfaceAppearance would ignore the foam corners' alpha; a plain texture is multiplied by it.
	local lace = picture(SeaPaint.lace(LOOK.Texture, 23))
	laceLook = lace and Content.fromObject(lace)
	local swell = picture(SeaPaint.swell(LOOK.Swell, 37, LOOK.SwellDark))
	swellLook = swell and Content.fromObject(swell)
	if not build(QualityService.GetLevel()) then
		SeaRender.stop()
		return false
	end
	table.insert(connections, QualityService.OnChanged(function(level)
		build(level)
	end))
	return true
end

function SeaRender.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	clear()
	for _, image in images do
		image:Destroy()
	end
	table.clear(images)
	if folder then
		folder:Destroy()
		folder = nil
	end
	strokes, laceLook, swellLook = nil, nil, nil
end

function SeaRender.stats(): { [string]: number }
	return { ms = lastCost * 1000, corners = if surface then surface.count else 0, triangles = if surface then #surface.tris / 3 else 0, sheets = #sheets, tiles = #flats + #skirt }
end

return SeaRender
