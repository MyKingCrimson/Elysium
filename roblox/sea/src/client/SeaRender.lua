--!strict
--!optimize 2
--!native
-- Purpose: puts SeaSurface's numbers on the screen: clear water round the camera, four closed meshes further out, foam lace, flat far sea.
-- One water at a time: the one the camera has to do with (Sea.at). On the way down or up the same meshes go over to the other sea.
-- Dependencies: SeaSurface, SeaFar, SeaLight, SeaClear, SeaField, SeaConfig, SeaClock, SeaPaint, SeaFixed, ElysiumTheme.Sea, QualityService, AssetService's editable meshes.
-- Public: start(), stop(), step(dt), stats(), useShips(client), raise(fn?), shine(fn?), at(x, z), below(owner, spots), hearts(owner, list), lanterns(owner, list). One step a frame; every ring is worked out in slices.

local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaClock = require(shared:WaitForChild("SeaClock"))
local SeaSurface = require(shared:WaitForChild("SeaSurface"))
local SeaChurn = require(shared:WaitForChild("SeaChurn"))
local SeaFar = require(shared:WaitForChild("SeaFar"))
local Field = require(shared:WaitForChild("SeaField"))
local SeaLight = require(shared:WaitForChild("SeaLight"))
local SeaClear = require(shared:WaitForChild("SeaClear"))
local QualityService = require(shared:WaitForChild("QualityService"))
local Theme = require(shared:WaitForChild("ElysiumTheme")) :: any
local SeaPaint = require((script.Parent :: any):WaitForChild("SeaPaint"))
local SeaFixed = require((script.Parent :: any):WaitForChild("SeaFixed"))
local SeaCollar = require((script.Parent :: any):WaitForChild("SeaCollar"))
local SeaSpray = require((script.Parent :: any):WaitForChild("SeaSpray"))
local SeaGlint = require((script.Parent :: any):WaitForChild("SeaGlint"))
local SeaPools = require((script.Parent :: any):WaitForChild("SeaPools"))
local SeaCoast = require((script.Parent :: any):WaitForChild("SeaCoast"))
local SeaHeart = require((script.Parent :: any):WaitForChild("SeaHeart"))
local SeaVault = require((script.Parent :: any):WaitForChild("SeaVault"))
local SkySystem = shared:FindFirstChild("SkySystem") and require(shared:WaitForChild("SkySystem")) :: any
local AshRoof = shared:FindFirstChild("AshRoof") and require(shared:WaitForChild("AshRoof")) :: any
local WeatherData = shared:FindFirstChild("WeatherData") and require(shared:WaitForChild("WeatherData")) :: any

local SeaRender = {}
local LOOK, CLEAR = Config.Look, Config.Clear
local REACH = LOOK.Reach
local DARK, FIRE = Config.Dark, Config.Fire
local SUNLESS = Field.Index.sunless
local BOX = 300 -- half the height of a mesh's box; keeps its middle on the part's middle

type Sheet = { mesh: EditableMesh, part: MeshPart, map: { number }, verts: { number }, normals: { number }, colors: { number }, uvs: { number }, uvAt: { Vector2 }, sizes: { number }, ox: number, oz: number, lift: number, tile: number, drop: number, rows: { [number]: Row }, soon: any }
-- the corners of a sheet that belong to one part of the grid (by its number in surface.parts), with room for their values; blank = no foam on any of them, and the mesh knows it
type Row = { map: { number }, verts: { number }, nIds: { number }, cIds: { number }, at: { Vector3 }, nVals: { Vector3 }, cVals: { Color3 }, aVals: { number }, blank: boolean }
-- shown = its corners stand in the meshes where they were last worked out for, dead = all of it lies under the land, stale = its colours are still those from before the grid moved
type Slice = { ring: number, sector: number, a: number, b: number, n: number, shown: boolean, dead: boolean, stale: boolean }
-- t0..t1 = the picture on the screen, aim = the moment the next one is worked out for, work = how many of its pieces are done, w0 = when that began
type Ring = { a: number, b: number, period: number, t0: number, t1: number, aim: number, w0: number, work: number, turn: number, parts: { Slice }, skip: { [number]: boolean }, due: number, slept: boolean }

local folder: Folder?
local surface: any
local sheets: { Sheet } = {}
local foam: Sheet?
local missing: { () -> boolean } = {} -- the sheets the device had no room for, and when they are tried again
local missingAt, AGAIN = 0, 5 -- seconds between two tries
local SHEETS = 5 -- the clear water and the four quarters round it
local rings: { Ring } = {}
type Flat = { part: Part, tile: SeaFar.Tile }
local flats: { Flat } = {} -- the far sea, fixed in the world
local skirt: { { part: Part, x: number, z: number } } = {} -- the flat pieces that travel with the waves
local flatAt = 0 -- how far the tide has got in the list
local tones: any = nil
local darker: { [string]: any } = {} -- the same with the foam and sand of a sea under the ground, by water
local swellLook: Content? = nil
local hours: { any } = {}
local from: { Vector3 }, to: { Vector3 } = {}, {}
local shown: { Vector3 } = {}
local upFrom: { number }, upTo: { number } = {}, {} -- the part of from and to that raise added
local putting: { Slice } = {} -- the parts whose corners move in this frame
local glide = { 1, 1 } -- how far the two finest rings are on their way from the one picture to the next
local pressed: { [number]: Vector3 } = {} -- where a corner under a hull would stand without the hull
local connections: { RBXScriptConnection } = {}
local images: { any } = {}
local lastCost = 0
local ships: any = nil
local wave: ((number, number) -> number)? = nil -- what raise and shine were given; a change of quality builds a new surface
local firelight: ((number, number, number, number, number, number) -> (number, number))? = nil
local neon = false -- true while the sea shines by itself, in the pitch black
local lives: { [any]: { any } } = {} -- who swims below, by owner
local floor: { { part: Part, x: number, z: number } } = {} -- the dark behind the clear water
local burning: { [any]: { any } } = {} -- lanterns over the water, by owner
local shining: { [any]: { any } } = {} -- what has a bright heart below, by owner
local collars: any, spray: any, glints: any, hearts: any, pools: any, coast: any = nil, nil, nil, nil, nil, nil
local vault: any, asked = nil, -math.huge -- the roof's lights in the sea below; made when somebody goes there, asked = not again before

local function rgb(c: Color3): { number }
	return { c.R, c.G, c.B }
end

local function palette(): any
	local out: any = { foam = rgb(Theme.Sea.foam), sand = rgb(Theme.Sea.sand), light = rgb(Theme.Sea.light), coral = rgb(Theme.Sea.coral), living = { rgb(Theme.Sea.Glow[1]), rgb(Theme.Sea.Glow[2]) } }
	for _, region in Config.Regions do
		local tone = Theme.Sea[region.id] or Theme.Sea.sunless
		out[region.id] = { deep = rgb(tone.deep), mid = rgb(tone.mid), shallow = rgb(tone.shallow), glow = rgb(tone.glow) }
	end
	-- the River of Wine keeps its colour where it runs out into the sea
	local rivers = ReplicatedStorage:FindFirstChild("WaterSystem")
	if rivers then
		local own = (require :: any)(rivers).config()
		out.river = { deep = rgb(own.WineDeep), edge = rgb(own.WineEdge), foam = rgb(own.WineFoam) }
	end
	return out
end

-- The colours this water is painted with. Under the ground nothing is white and no sand is pale.
local function paletteOf(water: any): any
	if water == Sea then
		return tones
	end
	local own = darker[water.id]
	if not own then
		local look = Theme.Sea.Below[water.id]
		own = table.clone(tones)
		own.foam, own.sand = rgb(look.foam), rgb(look.sand)
		own.air = { toward = rgb(look.toward), away = rgb(look.away), high = rgb(look.high), sun = { 0, 0, 0 }, road = 0, x = 0, y = 1, z = 0, fx = 1, fz = 0, low = 0, grey = 0, wet = 0 }
		darker[water.id] = own
	end
	return own
end

---------------------------------------------------------------- building
local function picture(pixels: buffer): EditableImage?
	local side = math.floor(math.sqrt(buffer.len(pixels) / 4) + 0.5) -- each picture has its own size
	local size = Vector2.new(side, side)
	local ok, image = pcall(AssetService.CreateEditableImage, AssetService, { Size = size })
	if ok and image then
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		table.insert(images, image)
		return image
	end
	return nil
end

-- keep(x, z) chooses the triangles by their middle, given in studs from the grid's middle.
-- drop > 0 is for the clear water. The engine draws see-through parts by the distance of their middles, so this one's middle hangs far below:
-- foam, spray and collars come after it. Inside one mesh it keeps our order: far triangles first, so that a near wave covers a far one.
local function sheet(ox: number, oz: number, tile: number, lift: number, drop: number, dress: (MeshPart) -> (), keep: (number, number) -> boolean): Sheet?
	local mesh = SeaFixed.new(true)
	if not mesh then
		return nil -- the device's memory for editable meshes is spent
	end
	local s = surface
	local mine: { [number]: number } = {}
	local out: Sheet = { mesh = mesh, part = nil :: any, map = {}, verts = {}, normals = {}, colors = {}, uvs = {}, uvAt = {}, sizes = {}, ox = ox, oz = oz, lift = lift, tile = tile, drop = drop, rows = {}, soon = nil }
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
	local chosen: { { k: number, away: number } } = {}
	for k = 1, #s.tris, 3 do
		local a, b, c = s.tris[k], s.tris[k + 1], s.tris[k + 2]
		local x, z = (s.gx[a] + s.gx[b] + s.gx[c]) / 3, (s.gz[a] + s.gz[b] + s.gz[c]) / 3
		if keep(x, z) then
			table.insert(chosen, { k = k, away = x * x + z * z })
		end
	end
	if drop > 0 then
		table.sort(chosen, function(p, q)
			return if p.away == q.away then p.k < q.k else p.away > q.away
		end)
	end
	for _, one in chosen do
		local a, b, c = s.tris[one.k], s.tris[one.k + 1], s.tris[one.k + 2]
		local id = face(corner(a), corner(b), corner(c))
		-- the finest corner tells which ring the triangle belongs to
		local size = math.max(math.min(s.level[a], s.level[b], s.level[c]) - LOOK.CoarseFrom + 1, 0)
		mesh:SetFaceUVs(id, { uv(a, size), uv(b, size), uv(c, size) })
	end
	if #out.map == 0 then
		mesh:Destroy()
		return nil
	end
	-- two specks far above and below hold the box around the waves
	for _, y in { -BOX - drop, BOX + drop } do
		local v = { mesh:AddVertex(Vector3.new(0, y, 0)), mesh:AddVertex(Vector3.new(0.01, y, 0)), mesh:AddVertex(Vector3.new(0, y, 0.01)) }
		mesh:AddTriangle(v[1], v[2], v[3])
	end
	local fixed, part = SeaFixed.finish(mesh, out)
	if not fixed or not part then
		return nil
	end
	out.mesh = fixed
	for n, i in out.map do
		local key = s.partOf[i]
		local row = out.rows[key]
		if not row then
			row = { map = {}, verts = {}, nIds = {}, cIds = {}, at = {}, nVals = {}, cVals = {}, aVals = {}, blank = false }
			out.rows[key] = row
		end
		table.insert(row.map, i)
		table.insert(row.verts, out.verts[n])
		table.insert(row.nIds, out.normals[n])
		table.insert(row.cIds, out.colors[n])
	end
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

-- Under the coming ash the sea loses its own colour (surface.ash), the same share here as SeaSurface takes from the corners.
local function ashen(r: number, g: number, b: number): Color3
	local mean, k = (r + g + b) / 3, surface.ash
	return Color3.new(r + (mean - r) * k, g + (mean - g) * k, b + (mean - b) * k)
end

-- A flat piece's colour, black where the sea is.
local function farColour(tile: SeaFar.Tile, y: number): Color3
	local r, g, b = SeaFar.colour(tile, y, surface.air, surface.eye)
	local left = surface.left
	return ashen(r * left[1], g * left[2], b * left[3])
end

-- The tide in the fixed pieces, a few of them at a time.
local function sinkFar(now: number, share: number)
	for _ = 1, math.min(math.ceil(#flats * share), #flats) do
		flatAt = flatAt % #flats + 1
		local f = flats[flatAt]
		local y = SeaFar.level(f.tile, now) - LOOK.FarStep
		lay(f.part, f.tile, y)
		f.part.Color = farColour(f.tile, y)
	end
end

-- The pieces that travel, by where they lie; lookAhead fills in those of the next stand. They are few and change place at every jump, so the list is thrown away now and then.
local laid: { [Vector3]: any } = {}
local laidCount, LAID = 0, 200
local function skirtTile(x: number, z: number, water: any): any
	local key = Vector3.new(x, water.base, z)
	local tile = laid[key]
	if tile == nil then
		if laidCount >= LAID then
			laid, laidCount = {}, 0
		end
		tile = SeaFar.tile(x, z, tones, water) or false
		laid[key] = tile
		laidCount += 1
	end
	return tile or nil
end

-- After the waves moved: which fixed pieces make room, and where the travelling ones lie.
local function placeFar(now: number)
	local cx, cz = surface.cx, surface.cz
	local water = surface.water
	for _, f in flats do
		local parent = if water == Sea and SeaFar.under(f.tile, cx, cz) then nil else folder
		if f.part.Parent ~= parent then
			f.part.Parent = parent
		end
	end
	for _, s in skirt do
		local tile = skirtTile(cx + s.x, cz + s.z, water)
		if tile then
			local y = SeaFar.level(tile, now)
			s.part.Color = farColour(tile, y)
			lay(s.part, tile, y)
		end
		s.part.Parent = if tile then folder else nil
	end
end

---------------------------------------------------------------- moving
-- Hands the surface the light of this moment and the place of the eye.
local function lightUp()
	local eye = workspace.CurrentCamera.CFrame.Position
	surface.eye = { eye.X, eye.Y, eye.Z }
	local water = Sea.at(eye.Y)
	if water ~= Sea then -- no sky down there: the water mirrors the dark, and lamps light it like any other thing
		surface.air, surface.dark, surface.night = paletteOf(water).air, 0, 1
		surface.left[1], surface.left[2], surface.left[3] = 1, 1, 1
		surface.ash = 0
		surface.still = water.level(eye.X, eye.Z, SeaClock.now())
		return
	end
	local sun = Lighting:GetSunDirection()
	if sun.Y < -0.08 then
		sun = Lighting:GetMoonDirection()
	end
	-- a storm that hangs over one place only (the whirlpool) greys the water as well as the weather of all does
	local here = if WeatherData and WeatherData.regionShare then WeatherData.regionShare(eye.X, eye.Z) else 0
	local grey = math.max(math.clamp((Sea.rough(SeaClock.now()) - 1) / 0.5, 0, 1), here) * Config.Light.Grey
	local ash = if AshRoof then AshRoof.grey() else 0
	surface.ash, grey = DARK.Pale * ash, math.max(grey, ash)
	surface.air = SeaLight.air(hours, Lighting.ClockTime, sun.X, sun.Y, sun.Z, grey)
	surface.air.wet = if WeatherData then math.clamp(WeatherData.current().Rain or 0, 0, 1) else 0
	-- under the roof of ash no light falls: the sea is painted black, and only fire and lanterns (shine) show it
	if DARK.On then
		local share = math.clamp((Sea.place(eye.X, eye.Z).weights[SUNLESS] - DARK.From) / (DARK.Full - DARK.From), 0, 1)
		local dark = share * share * (3 - 2 * share)
		surface.dark = dark
		for c = 1, 3 do
			surface.left[c] = 1 + (DARK.Left[c] - 1) * dark
		end
		surface.air.road *= 1 - dark
	end
	if AshRoof then
		surface.air.road *= AshRoof.left() -- the ash hides the sun before the water turns black
	end
	local side: Vector3? = if SkySystem and SkySystem.rainSide then SkySystem.rainSide() else nil
	if side then
		surface.air.rain, surface.air.rainTone = { side.X, side.Z }, rgb(Theme.Sea.rain)
	end
	surface.night, surface.still = SeaClear.night(Lighting.ClockTime), Sea.level(eye.X, eye.Z, SeaClock.now())
end

local function vectors(into: { Vector3 }, a: number, b: number)
	local X, Y, Z = surface.x, surface.y, surface.z
	for i = a, b do
		into[i] = Vector3.new(X[i], Y[i], Z[i])
	end
	table.move(surface.up, a, b, a, if into == from then upFrom else upTo)
end

-- The dark behind the clear water, in the deep colour of this sea. Under water the divers' own fog takes over.
local function placeFloor(eye: Vector3)
	local dry = eye.Y > surface.still - 2
	local under, left = surface.under, surface.left
	local y = if #sheets < SHEETS then surface.still - 0.5 else surface.water.base + CLEAR.Floor -- without the moving sea the dark behind it is the sea
	for _, f in floor do
		f.part.CFrame = CFrame.new(surface.cx + f.x, y, surface.cz + f.z)
		f.part.Transparency = if dry then 0 else 1
		f.part.Color = ashen(under[1] * left[1] * LOOK.StrokeTone, under[2] * left[2] * LOOK.StrokeTone, under[3] * left[3] * LOOK.StrokeTone)
	end
end

-- A painted colour is multiplied by the engine's own light, which is almost nothing in the pitch black. There the sea is Neon: shown exactly as painted.
-- It changes over where the paint is black already; two shares, so that a ship on the border does not switch it to and fro.
local function shineItself()
	local now = surface.dark > (if neon then DARK.Neon[1] else DARK.Neon[2])
	if now == neon then
		return
	end
	neon = now
	local material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	for _, target in sheets do
		target.part.Material = material
	end
	if foam then
		foam.part.Material = material
	end
end

local function paint(target: Sheet, row: Row, lace: boolean)
	local s = surface
	local nIds, nVals, cIds, cVals, aVals = row.nIds, row.nVals, row.cIds, row.cVals, row.aVals
	local NX, NY, NZ, R, G, B, A = s.nx, s.ny, s.nz, s.r, s.g, s.b, s.alpha
	local left, L, flare, K, gleam = s.left, FIRE.Light, s.flare, Config.Lantern.Light, s.gleam
	local lit = s.shine ~= nil or s.dark > 0
	local white, pale = s.palette.foam, s.palette.light
	local foamTone, lightTone = Color3.new(white[1], white[2], white[3]), Color3.new(pale[1], pale[2], pale[3])
	local river, stain = s.palette.river, s.stain
	local wineTone = if river then Color3.new(river.foam[1], river.foam[2], river.foam[3]) else foamTone
	local gain = LOOK.FoamGain * (1 + Config.Light.FoamLift * (if s.air then s.air.grey else 0))
	if lace then
		local white = false
		for k, i in row.map do
			local a = math.clamp((s.foam[i] - LOOK.FoamFrom) * gain, 0, 0.95)
			aVals[k] = a
			white = white or a > 0
		end
		if not white and row.blank then
			return
		end
		row.blank = not white
	end
	for k, i in row.map do
		nVals[k] = Vector3.new(NX[i], NY[i], NZ[i])
		if lace then
			local m = s.light[i]
			local c = if m > 0 then foamTone:Lerp(lightTone, m) elseif stain[i] > 0 then foamTone:Lerp(wineTone, stain[i]) else foamTone
			if lit then
				local f, h = flare[i], gleam[i]
				c = Color3.new(math.min(c.R * (left[1] + L[1] * f + K[1] * h), 1), math.min(c.G * (left[2] + L[2] * f + K[2] * h), 1), math.min(c.B * (left[3] + L[3] * f + K[3] * h), 1))
			end
			cVals[k] = c
		else
			cVals[k], aVals[k] = Color3.new(R[i], G[i], B[i]), A[i]
		end
	end
	target.mesh:BatchSetValues(nIds, nVals)
	target.mesh:BatchSetValues(cIds, cVals)
	if lace or target.drop > 0 then
		target.mesh:BatchSetValues(cIds, aVals)
	end
end

local function paintAll(part: Slice)
	part.stale = false
	for _, target in sheets do
		local row = target.rows[part.n]
		if row then
			paint(target, row, false)
		end
	end
	local row = foam and foam.rows[part.n]
	if foam and row then
		paint(foam, row, true)
	end
end

-- Puts the corners of one part where the waves are.
local function putRow(target: Sheet, row: Row)
	local values = row.at -- the same list every time
	local shift = Vector3.new(surface.cx + target.ox, surface.water.base - target.lift - target.drop, surface.cz + target.oz)
	for k, i in row.map do
		values[k] = shown[i] - shift
	end
	target.mesh:BatchSetValues(row.verts, values)
end
local function put(part: Slice)
	for _, target in sheets do
		local row = target.rows[part.n]
		if row then
			putRow(target, row)
		end
	end
	local row = foam and foam.rows[part.n]
	if foam and row then
		putRow(foam, row)
	end
end

-- After the grid moved: every part has to be put anew, and those that now lie wholly under the land go down there and rest.
local function settle()
	local places, X, Y, Z = surface.places, surface.x, surface.y, surface.z
	for _, ring in rings do
		for _, part in ring.parts do
			part.shown, part.dead = false, true
			for i = part.a, part.b do
				if places[i].shore >= -Config.Shore.LandSink then
					part.dead = false
					break
				end
			end
			if part.dead then
				for i = part.a, part.b do
					X[i], Y[i], Z[i] = surface.cx + surface.gx[i], surface.water.sunk, surface.cz + surface.gz[i]
				end
				vectors(from, part.a, part.b)
				vectors(to, part.a, part.b)
				table.move(to, part.a, part.b, part.a, shown)
			end
		end
	end
end

-- The pictures lie on the sea, not on the grid: when the grid jumps, their corners move on by as much. lookAhead has the new ones ready in time; rest may yield.
local function slid(target: Sheet, cx: number, cz: number, rest: (() -> ())?): { cx: number, cz: number, values: { Vector2 } }
	local wrap = target.tile * 2 ^ math.max(LOOK.Rings - LOOK.CoarseFrom + 1, 0) -- the largest repeat, a multiple of all others
	local x, z = cx % wrap, cz % wrap
	local values, by = table.create(#target.uvs), {}
	local sizes = target.sizes
	for n, at in target.uvAt do
		local size = sizes[n]
		local more = by[size]
		if not more then
			more = Vector2.new(x, z) / size
			by[size] = more
		end
		values[n] = at + more
		if rest and n % 64 == 0 then
			rest()
		end
	end
	return { cx = cx, cz = cz, values = values }
end
local function slidePicture(target: Sheet)
	local now = target.soon
	target.soon = nil
	if not now or now.cx ~= surface.cx or now.cz ~= surface.cz then
		now = slid(target, surface.cx, surface.cz)
	end
	target.mesh:BatchSetValues(target.uvs, now.values)
end

local function placeParts(now: number)
	for _, target in sheets do
		target.part.CFrame = CFrame.new(surface.cx + target.ox, surface.water.base - target.drop, surface.cz + target.oz)
		slidePicture(target)
	end
	if foam then
		foam.part.CFrame = CFrame.new(surface.cx + foam.ox, surface.water.base, surface.cz + foam.oz)
		slidePicture(foam)
	end
	placeFar(now)
end

-- PACE: the sea's work is spread evenly. Sway = studs a corner may be pushed aside by the waves. A slow frame never brings more of it; the waves are then worked out less often and glide further.
local PACE = { Most = 0.003, Least = 0.002, Slow = 1 / 53, Fast = 1 / 58, Up = 0.6, Down = 0.04, Top = 2.4, Early = 1.2, Glide = 1.2, Rest = 4, Calm = 1.8, Sway = 10 } -- Calm: the seas under the ground move so little that they are worked out this much less often
local pace, frameTime = 1, 1 / 60
local function begin(ring: Ring, now: number)
	ring.t0, ring.t1 = now, now + ring.period * pace
	ring.aim, ring.w0, ring.work = ring.t1 + ring.period * pace, now, 0
	ring.turn += 1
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
		for _, part in ring.parts do
			paintAll(part)
		end
		begin(ring, now)
	end
	settle()
end

-- The same after a jump (a gate, a way between two places, waking up), a little every frame (sea_jump). The old water stays where it was until then.
local JUMP, SLICE = 100, 0.003 -- studs at once that count as a jump; seconds of work a frame
local catching: thread? = nil
local function catchUp()
	local began = os.clock()
	local water = Sea.at(workspace.CurrentCamera.CFrame.Y)
	if water ~= surface.water then
		surface.palette = paletteOf(water)
		surface:enter(water)
	end
	local function rest()
		if os.clock() - began > SLICE then
			coroutine.yield()
			began = os.clock()
		end
	end
	surface:follow(workspace.CurrentCamera.CFrame.X, workspace.CurrentCamera.CFrame.Z, rest)
	for _, ring in rings do
		for a = ring.a, ring.b, 48 do
			surface:move(SeaClock.now(), a, math.min(a + 47, ring.b))
			rest()
		end
		surface:slope(ring.a, ring.b)
		rest()
		vectors(from, ring.a, ring.b)
		vectors(to, ring.a, ring.b)
		for _, part in ring.parts do
			paintAll(part)
			rest()
		end
	end
	settle()
	-- nobody sees the old water any more, so its pieces may move one by one
	for _, target in if foam then { foam, table.unpack(sheets) } else sheets do
		target.part.CFrame = CFrame.new(surface.cx + target.ox, surface.water.base - target.drop, surface.cz + target.oz)
		slidePicture(target)
		rest()
	end
	placeFar(SeaClock.now())
	coroutine.yield()
	local now = SeaClock.now()
	for _, ring in rings do
		begin(ring, now)
	end
end

-- true while the water is still being worked out
local function behind(now: number): boolean
	local at = workspace.CurrentCamera.CFrame.Position
	if not catching then
		local jumped = math.max(math.abs(at.X - surface.cx), math.abs(at.Z - surface.cz)) > JUMP or Sea.at(at.Y) ~= surface.water
		if not jumped and folder and folder.Parent == workspace then
			return false
		end
		catching = coroutine.create(catchUp)
	end
	local ok, why = coroutine.resume(catching :: thread)
	if not ok then
		warn("SeaRender: catching up failed:", why)
		whole(now)
	elseif coroutine.status(catching :: thread) ~= "dead" then
		return true
	end
	catching = nil
	if folder then
		folder.Parent = workspace
	end
	return false
end

local PAINTED = { "r", "g", "b", "alpha", "foam", "light", "nx", "ny", "nz", "flare", "up" } -- what a corner shows, carried along when the grid jumps
local function recentre(now: number): boolean
	local cx, cz = surface.cx, surface.cz
	if not surface:follow(workspace.CurrentCamera.CFrame.X, workspace.CurrentCamera.CFrame.Z) then
		return false
	end
	-- corners that stand on the same spot of the sea keep their motion, new ones start between the old corners round them; only where there are none the sea is worked out at once
	local shift = surface:shift(surface.cx - cx, surface.cz - cz)
	local a, b, ua, ub = table.clone(from), table.clone(to), table.clone(upFrom), table.clone(upTo)
	local mixed, new = {}, {}
	local X, Y, Z = surface.x, surface.y, surface.z
	for i, j in shift.same do
		if j > 0 then
			from[i], to[i], upFrom[i], upTo[i] = a[j], b[j], ua[j], ub[j]
		end
	end
	local low = surface.water.sunk + 5
	for _, spot in shift.mixed do
		local i, found = spot[1], false
		for k = 2, #spot, 6 do
			local p, q, r, t, u, v = table.unpack(spot, k, k + 5)
			if math.min(a[p].Y, a[q].Y, a[r].Y, a[t].Y, b[p].Y, b[q].Y, b[r].Y, b[t].Y) > low then
				from[i], to[i] = a[p]:Lerp(a[q], u):Lerp(a[r]:Lerp(a[t], u), v), b[p]:Lerp(b[q], u):Lerp(b[r]:Lerp(b[t], u), v)
				local w1, w2, w3, w4 = (1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v
				upFrom[i], upTo[i] = ua[p] * w1 + ua[q] * w2 + ua[r] * w3 + ua[t] * w4, ub[p] * w1 + ub[q] * w2 + ub[r] * w3 + ub[t] * w4
				table.insert(mixed, { i, p, q, r, t, w1, w2, w3, w4 })
				found = true
				break
			end
		end
		if not found then
			table.insert(new, i)
		end
	end
	for _, name in PAINTED do
		local list = surface[name]
		local was_ = table.clone(list)
		for i, j in shift.same do
			if j > 0 then
				list[i] = was_[j]
			end
		end
		for _, m in mixed do
			list[m[1]] = was_[m[2]] * m[6] + was_[m[3]] * m[7] + was_[m[4]] * m[8] + was_[m[5]] * m[9]
		end
	end
	-- the slopes at the edge of a ring also read the corners of its neighbour, which may be worked out later
	for i, at in to do
		X[i], Y[i], Z[i] = at.X, at.Y, at.Z
	end
	for _, i in new do
		surface:move(now, i, i)
		local v = Vector3.new(X[i], Y[i], Z[i])
		from[i], to[i] = v, v
		surface:shade(i, i)
	end
	for _, ring in rings do
		for _, part in ring.parts do
			part.stale = true -- painted anew when it is seen
		end
		ring.work, ring.w0, ring.turn = 0, now, -1 -- the next picture looks after every corner
	end
	settle()
	placeParts(now)
	return true
end

-- A diver sees only as far as the water lets them: DiveLook sets the attribute Diver on workspace.ClientSea to that many studs while the eye is under the open sea.
-- The rings beyond lie still. Wake = studs under the surface at which they get up again, one a frame, so that the sea is whole when the eye comes out; Slack = studs a wave may stand lower.
local turnabout, eased = false, nil :: number? -- while he dives the rings move in turns, every other frame, and the waves are worked out less often; eased = the pace from before
local DIVER = { Wake = 16, Slack = 20 }
-- How many rings are needed, from the middle; 0 when none of the sea can be seen.
local function awake(): number
	local reach = (folder :: Instance):GetAttribute("Diver")
	local eye = workspace.CurrentCamera.CFrame.Position
	local depth = surface.still - eye.Y
	if type(reach) ~= "number" or surface.water ~= Sea or depth < DIVER.Wake then
		return #rings
	elseif depth - DIVER.Slack > reach then
		return 0
	end
	local wide = math.sqrt(math.max(reach ^ 2 - math.max(depth - DIVER.Slack, 0) ^ 2, 0)) + math.max(math.abs(eye.X - surface.cx), math.abs(eye.Z - surface.cz)) + PACE.Sway
	for l = 2, #rings do
		if surface.n / 4 * surface.cell * 2 ^ (l - 1) > wide then -- where this ring begins
			return l - 1
		end
	end
	return #rings
end

-- A ring that lay still stands where the waves are now.
local function rouse(ring: Ring, now: number)
	surface:move(now, ring.a, ring.b)
	vectors(from, ring.a, ring.b)
	vectors(to, ring.a, ring.b)
	surface:slope(ring.a, ring.b)
	for _, part in ring.parts do
		part.shown, part.stale = false, true
	end
	begin(ring, now)
	ring.turn, ring.slept = -1, false
end

local function hidden(): boolean
	local player = game:GetService("Players").LocalPlayer
	local at = workspace.CurrentCamera.CFrame
	return at.Z > LOOK.HideZ or (player and player:GetAttribute("InCave") == true and Sea.at(at.Y) == Sea) -- a cave, and no sea of its own in it
end

-- The sailing thread's client hands over its list: { x, z, yaw, speed, length, beam, slam, dig, leanX, leanZ } per ship.
-- press(x, z, y) -> y, if she has one, puts the drawn corners near her where her own water needs them, instead of the plain oval under her deck.
-- lean = how much her deck rises per stud towards +X and +Z; without it she counts as level.
function SeaRender.useShips(client: any)
	ships = client
end

-- How much higher the drawn water stands at a rest place close to the camera (the wave a bow pushes up); nil = nobody pushes. Called for some thousand corners a frame: keep it cheap.
function SeaRender.raise(fn: ((number, number) -> number)?)
	wave = fn
	if surface then
		surface.raise = fn
	end
end

-- Firelight on the water: fn(x, y, z, nx, ny, nz) -> water, foam, the strength of a red light (SeaConfig.Fire.Light) on a corner, 0 to about 2.6; nil = no fire anywhere, and nothing is asked.
-- Asked once for every corner whenever its ring is painted (12 times a second at the camera, twice at the rim), so let the strength change slowly.
function SeaRender.shine(fn: ((number, number, number, number, number, number) -> (number, number))?)
	firelight = fn
	if surface then
		surface.shine = fn
		if not fn then
			for i = 1, surface.count do
				surface.flare[i] = 0
			end
		end
	end
end

-- The drawn triangle over a place: its corners, the shares of the first two, the height without hulls and raise, the rest place from the grid's middle.
local function drawn(x: number, z: number): (number?, number, number, number, number, number, number, number)
	local s = surface
	if not s or not shown[1] or catching then
		return nil, 0, 0, 0, 0, 0, 0, 0
	end
	local cx, cz = s.cx, s.cz
	local rx, rz = x - cx, z - cz
	local a: number?, b: number, d: number, wa: number, wb: number = nil, 0, 0, 0, 0
	local y = 0
	for _ = 1, 8 do -- the waves push corners aside: look for the rest place that is drawn here
		a, b, d, wa, wb = s:find(rx, rz)
		if not a then
			return nil, 0, 0, 0, 0, 0, 0, 0
		end
		local p, q, r, wd = pressed[a] or shown[a], pressed[b] or shown[b], pressed[d] or shown[d], 1 - wa - wb
		y = p.Y * wa + q.Y * wb + r.Y * wd
		local ex, ez = x - (p.X * wa + q.X * wb + r.X * wd), z - (p.Z * wa + q.Z * wb + r.Z * wd)
		if ex * ex + ez * ez < 1e-4 then
			break
		end
		rx += ex
		rz += ez
	end
	local i = a :: number
	local wd = 1 - wa - wb
	local ka, kb, kd = glide[s.level[i]], glide[s.level[b]], glide[s.level[d]]
	y -= (upFrom[i] + (upTo[i] - upFrom[i]) * ka) * wa + (upFrom[b] + (upTo[b] - upFrom[b]) * kb) * wb + (upFrom[d] + (upTo[d] - upFrom[d]) * kd) * wd
	return i, b, d, wa, wb, y, rx, rz
end
-- Its height alone, for what lies on the sea near by; nil where at() gives nil.
local function drawnHeight(x: number, z: number): number?
	local i, _, _, _, _, y = drawn(x, z)
	return if i then y else nil
end

-- The water as it is drawn this frame over a place, straight between its corners: height (as if no hull pressed it down and nobody raised it), rest place, colour with the dark behind the clear water mixed in.
-- nil outside the two finest rings and while the sea catches up after a jump. The colour still wants the water's own picture over it (its mean tone is LOOK.StrokeTone). Makes no tables: a thousand calls a frame are fine.
function SeaRender.at(x: number, z: number): (number?, number, number, number, number, number)
	local i, b, d, wa, wb, y, rx, rz = drawn(x, z)
	if not i then
		return nil, 0, 0, 0, 0, 0
	end
	local s, wd = surface, 1 - wa - wb
	local R, G, B, A, under, left = s.r, s.g, s.b, s.alpha, s.under, s.left
	local clear = 1 - (A[i] * wa + A[b] * wb + A[d] * wd)
	local deep = ashen(under[1] * left[1], under[2] * left[2], under[3] * left[3])
	return y, rx + s.cx, rz + s.cz,
		R[i] * A[i] * wa + R[b] * A[b] * wb + R[d] * A[d] * wd + deep.R * clear,
		G[i] * A[i] * wa + G[b] * A[b] * wb + G[d] * A[d] * wd + deep.G * clear,
		B[i] * A[i] * wa + B[b] * A[b] * wb + B[d] * A[d] * wd + deep.B * clear
end

-- What swims or glows below, seen from afar: { x, y, z, radius, colour, strength, light } each, colour as Color3 or "#RRGGBB".
-- to = { x, z, radius } makes it long, from the one point to the other: a few of these draw the outline of a whole animal.
-- light = true adds its shine to the water; without it the water takes on the colour, for a dark body.
-- Near the camera the water is clear and shows the thing itself. nil takes the owner's list away.
function SeaRender.below(owner: any, spots: { any }?)
	if not spots or #spots == 0 then
		lives[owner] = nil
		return
	end
	local list = table.create(#spots)
	for i, s in spots do
		local colour = if type(s.colour) == "string" then Color3.fromHex(s.colour) else s.colour
		list[i] = { x = s.x, y = s.y, z = s.z, radius = s.radius, colour = rgb(colour), strength = s.strength, light = s.light == true, to = s.to }
	end
	lives[owner] = list
end

-- The bright hearts of small things that shine below (jellyfish, the foot of a coral): { x, y, z, radius, colour: Color3, strength, core } each, core = true for a pale middle.
-- The list stays the owner's: change its numbers as they move, no need to hand it over again. nil takes it away. Nearest first: only SeaConfig.Heart.Count are shown.
function SeaRender.hearts(owner: any, list: { any }?)
	shining[owner] = list
end

-- Lanterns over the water: { x, y, z } each, burning ones only. Where the sea is black and shines by itself no lamp of the engine's reaches it, so their warm light is painted on.
-- The list stays the owner's, like that of hearts. nil takes it away.
function SeaRender.lanterns(owner: any, list: { any }?)
	burning[owner] = list
end

-- The nearest few, and only where it is dark: elsewhere the engine's own light does it.
local function gatherLanterns()
	local near, eye = surface.lanterns, surface.eye
	table.clear(near)
	if surface.dark == 0 or not eye then
		return
	end
	local LAMP = Config.Lantern
	for _, list in burning do
		for _, l in list do
			if (l.x - eye[1]) ^ 2 + (l.z - eye[3]) ^ 2 < LAMP.Near ^ 2 then
				table.insert(near, l)
			end
		end
	end
	if #near > LAMP.Count then
		table.sort(near, function(a, b)
			return (a.x - eye[1]) ^ 2 + (a.z - eye[3]) ^ 2 < (b.x - eye[1]) ^ 2 + (b.z - eye[3]) ^ 2
		end)
		for i = #near, LAMP.Count + 1, -1 do
			near[i] = nil
		end
	end
end

local function gather()
	local all = surface.below
	table.clear(all)
	for _, spots in lives do
		for _, s in spots do
			if #all < CLEAR.Spots then
				table.insert(all, s)
			end
		end
	end
end

-- The corners of the two finest rings within reach of a spot given from the grid's middle.
local under: { number } = {}
local function hullCorners(x: number, z: number, reach: number)
	table.clear(under)
	local n, half = surface.n, surface.n / 2
	for l, list in surface.grid do
		local c = surface.cell * 2 ^ (l - 1)
		for iz = math.max(math.ceil((z - reach) / c), -half), math.min(math.floor((z + reach) / c), half) do
			for ix = math.max(math.ceil((x - reach) / c), -half), math.min(math.floor((x + reach) / c), half) do
				local i = list[(iz + half) * (n + 1) + ix + half + 1]
				if surface.level[i] == l then
					table.insert(under, i)
				end
			end
		end
	end
end

-- No wave may stand on a deck: inside a ship the water stays under the boards. The hull hides the rest.
local function emptyHulls(now: number)
	table.clear(pressed)
	local wakes, water = surface.ships, surface.water
	if not wakes then
		return
	end
	for _, ship in wakes do
		local dx, dz = ship.x - surface.cx, ship.z - surface.cz
		if dx * dx + dz * dz < 160000 then
			local top = water.height(ship.x, ship.z, now) + ship.beam * LOOK.DeckShare
			local leanX, leanZ = ship.leanX or 0, ship.leanZ or 0
			local ax, az = -math.sin(ship.yaw), -math.cos(ship.yaw) -- the bow looks along -Z
			local long, wide = ship.length * 0.46, ship.beam * 0.5
			local press, near = ship.press, (ship.length * 0.5 + LOOK.PressFrom) ^ 2
			local reach = (if press then ship.length * 0.5 + LOOK.PressFrom else long + wide) + PACE.Sway
			hullCorners(dx, dz, reach)
			for _, i in under do
				local v = shown[i]
				if press then
					if (v.X - ship.x) ^ 2 + (v.Z - ship.z) ^ 2 < near then
						local y = press(v.X, v.Z, v.Y)
						if y ~= v.Y then
							pressed[i] = pressed[i] or v
							shown[i] = Vector3.new(v.X, y, v.Z)
						end
					end
					continue
				end
				local px, pz = v.X - ship.x, v.Z - ship.z
				local deck = top + px * leanX + pz * leanZ
				if v.Y > deck then
					local along = (px * ax + pz * az) / long
					local side = (px * az - pz * ax) / wide
					if along * along * along * along + side * side < 1 then
						pressed[i] = pressed[i] or v
						shown[i] = Vector3.new(v.X, deck, v.Z)
					end
				end
			end
		end
	end
end

-- The waves only move as often as they can be seen: every frame at the shore, 15 times a second further off, 30 times under the ground, not at all deep inland (sea_rest).
local REST = { Asleep = 1400, Far = 450, FarStep = 1 / 15, CalmStep = 1 / 30, Look = 0.5, Mouth = 60 } -- studs to the nearest sea, studs, seconds, seconds between looks
local nearest, looked, owed = 0, 0, 0
local seen: any = Sea -- the water of the last look
local function lookForSea()
	local at, best, cell = workspace.CurrentCamera.CFrame.Position, math.huge, REST.Asleep / 8
	local water = Sea.at(at.Y)
	if water == seen and os.clock() - looked < REST.Look then return end
	looked, seen = os.clock(), water
	if water ~= Sea then
		nearest = 0 -- down there is water everywhere
		return
	end
	for i = -8, 8 do
		for j = -8, 8 do
			if Field.shore(at.X + i * cell, at.Z + j * cell) > 0 then best = math.min(best, math.sqrt(i * i + j * j) * cell) end
		end
	end
	-- deep inside a mine the sea can only be a strip beyond a way out: the slower pace is enough
	local cave = game:GetService("Players").LocalPlayer:GetAttribute("InCave")
	local mines = cave and workspace:FindFirstChild("Mines")
	local mine = mines and mines:FindFirstChild(cave :: string)
	local mouth = mine and mine:GetAttribute("Origin")
	if typeof(mouth) == "CFrame" and (mouth.Position - at).Magnitude > REST.Mouth then best = math.max(best, REST.Far + 1) end
	nearest = best
end

-- The places under the grid's next stand, a little every frame before it gets there.
local AHEAD = { Seconds = 1.1, Slice = 0.0012 }
local was: Vector3? = nil
local going, aheadX, aheadZ, preparing = Vector3.zero, math.huge, math.huge, nil :: thread?
local function lookAhead(dt: number)
	local at = workspace.CurrentCamera.CFrame.Position
	if was and dt > 0 then
		local v = (at - was) / dt
		going = if v.Magnitude < 400 then going:Lerp(v, math.min(dt * 3, 1)) else Vector3.zero
	end
	was = at
	if preparing then
		local stop = os.clock() + AHEAD.Slice
		local ok, why = coroutine.resume(preparing :: thread, stop)
		if not ok then
			warn("SeaRender: looking ahead failed:", why)
		end
		if not ok or coroutine.status(preparing :: thread) == "dead" then
			preparing = nil
		end
		return
	end
	local next_ = at + going * AHEAD.Seconds
	local step = surface.step
	local nx, nz = math.floor(next_.X / step + 0.5) * step, math.floor(next_.Z / step + 0.5) * step
	if (nx ~= surface.cx or nz ~= surface.cz) and (nx ~= aheadX or nz ~= aheadZ) then
		aheadX, aheadZ = nx, nz
		local mine = surface
		preparing = coroutine.create(function(stop: number)
			local function rest()
				if os.clock() > stop then
					stop = coroutine.yield()
				end
			end
			for _, s in skirt do
				skirtTile(nx + s.x, nz + s.z, mine.water)
				rest()
			end
			mine:ahead(nx, nz, rest)
			for _, target in if foam then { foam, table.unpack(sheets) } else sheets do
				target.soon = slid(target, nx, nz, rest)
			end
		end)
	end
end

-- The ships on the water that is drawn. One that does not tell her height (y) sails the upper sea.
local function shipsHere(): { any }?
	local water, here = surface.water, nil
	for _, ship in if ships then ships.Wakes else {} do
		if (if ship.y then Sea.at(ship.y) else Sea) == water then
			here = here or {}
			table.insert(here :: { any }, ship)
		end
	end
	return here
end

-- The roof's lights in the water; the device may have no room for them now.
local function hang(into: Folder)
	local made = SeaVault.new(into, QualityService.GetLevel())
	if made and (vault or folder ~= into or asked < 0) then -- the sea was taken away or built anew meanwhile
		made:destroy()
	elseif made then
		vault = made
	end
end

-- Tries the first of the sheets there was no room for. The sea they belong to goes on meanwhile.
local function mend()
	missingAt = math.huge
	local try, own = missing[1], surface
	local done = try()
	if surface ~= own then
		return
	end
	missingAt = os.clock() + (if done then 0 else AGAIN)
	if done then
		table.remove(missing, 1)
		neon = false -- the new sheet takes the others' material in the next step
		placeParts(SeaClock.now())
		for _, ring in rings do
			for _, part in ring.parts do
				part.shown, part.stale = false, not part.dead
				if part.dead then
					paintAll(part)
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
		folder.Parent, catching = nil, nil
		return
	end
	local clock = os.clock()
	local now = SeaClock.now()
	frameTime += (math.min(dt, 0.1) - frameTime) * 0.06
	if frameTime > PACE.Slow then
		pace = math.min(pace + dt * PACE.Up, PACE.Top)
	elseif frameTime < PACE.Fast then
		pace = math.max(pace - dt * PACE.Down, 1)
	end
	if surface.water ~= Sea then
		pace = math.max(pace, PACE.Calm)
	end
	lookForSea()
	if coast then
		coast:step(dt, workspace.CurrentCamera.CFrame.Position) -- before the rests below: it has to clear away on land too
	end
	owed += dt
	if nearest > REST.Asleep or folder:GetAttribute("Unseen") then -- Unseen: set by MineView while it hides the sea
		if folder.Parent ~= workspace then folder.Parent = workspace end
		lightUp()
		sinkFar(now, dt / LOOK.FarTurn)
		return
	elseif nearest > REST.Far and owed < REST.FarStep and not catching then
		return
	elseif surface.water ~= Sea and owed < REST.CalmStep * 0.9 and not catching then -- a mirror moves too little for more
		return
	end
	local diving = folder:GetAttribute("Diver") ~= nil and surface.water == Sea and not catching
	dt, owed = math.min(owed, 0.1), 0
	lightUp()
	local needed = #rings
	if diving then
		needed = awake()
		if needed == 0 then
			sinkFar(now, dt / LOOK.FarTurn)
			for _, ring in rings do
				ring.slept = true
			end
			return
		end
	end
	if #missing > 0 and os.clock() > missingAt and not catching then
		task.spawn(mend)
	end
	gather()
	if behind(now) then
		return
	end
	shineItself()
	gatherLanterns()
	lookAhead(dt)
	local jumped = recentre(now)
	surface:look(LOOK.Looks)
	placeFloor(workspace.CurrentCamera.CFrame.Position)
	surface.ships = shipsHere()
	surface.churn.water = surface.water
	surface.churn:step(now, surface.ships)
	local look = workspace.CurrentCamera.CFrame.LookVector
	local SECTORS = LOOK.Sectors
	local heading = math.atan2(look.X, -look.Z) / (2 * math.pi) * SECTORS
	local port = workspace.CurrentCamera.ViewportSize
	local half = math.atan(math.tan(math.rad(workspace.CurrentCamera.FieldOfView / 2)) * port.X / math.max(port.Y, 1))
	local seat = workspace.CurrentCamera.CFrame.Position
	local off = math.sqrt((seat.X - surface.cx) ^ 2 + (seat.Z - surface.cz) ^ 2) + PACE.Sway
	local level = math.abs(look.Y) < 0.6 -- looking steeply down one sees the water all round
	local until_ = os.clock() + (if jumped then 0 elseif frameTime > PACE.Slow then PACE.Least else PACE.Most)
	if needed < #rings then -- from below the underside is a veiled, slow thing
		eased = eased or pace
		pace = math.max(pace, PACE.Calm)
		turnabout = not turnabout
	elseif eased then
		pace, eased = eased, nil
	end
	local roused = false
	for l, ring in rings do
		if l > needed then
			ring.slept = true
			continue
		elseif ring.slept then
			if diving and l > 2 and roused then -- one a frame, all at once when the eye is out already
				continue
			end
			rouse(ring, now)
			roused = true
		end
		local parts = ring.parts
		local units = #parts * 2
		-- how far to each side of the look this ring may be seen; the eye stands beside the grid's middle, which counts most close by
		local inner = surface.n / 4 * surface.cell * 2 ^ (l - 1)
		local wide = (half + math.asin(math.min(off / inner, 1))) / (2 * math.pi) * SECTORS + 0.5
		local function before(part: Slice): boolean
			return part.sector < 0 or not level or math.abs((part.sector - heading + SECTORS / 2) % SECTORS - SECTORS / 2) <= wide
		end
		local due = math.ceil(units * (now - ring.w0) / math.max(ring.t1 - ring.w0, ring.period * 0.6) * PACE.Early)
		while ring.work < math.min(due, units) and os.clock() < until_ do
			local n = ring.work
			ring.work += 1
			local part = parts[n % #parts + 1]
			if n < #parts then
				-- what lies behind the eye is only looked after now and then
				ring.skip[n + 1] = part.dead or ring.turn >= 0 and (ring.turn + part.sector) % PACE.Rest ~= 0 and not before(part)
				if not ring.skip[n + 1] then
					surface:move(ring.aim, part.a, part.b)
				end
			elseif not ring.skip[n % #parts + 1] then
				surface:slope(part.a, part.b)
				paintAll(part)
			end
		end
		if now >= ring.t1 and ring.work >= units then
			local k = math.clamp((now - ring.t0) / (ring.t1 - ring.t0), 0, PACE.Glide)
			for i = ring.a, ring.b do
				from[i] = from[i]:Lerp(to[i], k)
				upFrom[i] += (upTo[i] - upFrom[i]) * k
			end
			for n, part in parts do
				if not ring.skip[n] then
					vectors(to, part.a, part.b)
				end
			end
			local period = ring.period * pace
			ring.t0, ring.t1 = now, math.max(ring.aim, now + period * 0.6)
			ring.aim, ring.w0, ring.work = ring.t1 + period, now, 0
			ring.turn += 1
		end
		local k = math.clamp((now - ring.t0) / (ring.t1 - ring.t0), 0, PACE.Glide)
		glide[l] = k
		ring.due -= dt
		local due_ = ring.due <= 0 and (needed == #rings or (l % 2 == 0) == turnabout)
		if due_ then
			ring.due = math.max(ring.due + LOOK.Show[l], 0)
		end
		for _, part in parts do
			local seen_ = before(part)
			if seen_ and (due_ or not part.shown) and not (part.dead and part.shown) then
				table.insert(putting, part)
				if part.stale and not part.dead then
					paintAll(part)
				end
			end
			if not part.dead then
				part.shown = seen_ and part.shown
			end
			if not part.dead and (l <= 2 or putting[#putting] == part) then -- the two finest also answer for others (at)
				for i = part.a, part.b do
					shown[i] = from[i]:Lerp(to[i], k)
				end
			end
		end
	end
	emptyHulls(now)
	for _, part in putting do
		put(part)
		part.shown = true
	end
	table.clear(putting)
	local eye = workspace.CurrentCamera.CFrame.Position
	if collars then
		collars:step(now, dt, eye, surface.ships, surface.water, drawnHeight)
	end
	if spray and needed == #rings then
		spray:step(dt, surface, eye, now)
	end
	if glints and needed == #rings then
		glints:step(dt, surface, eye, now)
	end
	if hearts then
		hearts:step(surface, eye, shining, now)
	end
	if pools and needed == #rings and surface.water == Sea then
		pools:step(dt, surface, eye, now)
	end
	if surface.water == Sea then
		sinkFar(now, dt / LOOK.FarTurn)
	end
	if surface.water == Sea.under and eye.Y > surface.still then
		if os.clock() > asked and folder then
			asked = os.clock() + 30
			task.spawn(hang, folder)
		end
		if vault then
			surface.glows = vault.glows
			vault:step(dt, eye, workspace.CurrentCamera.CFrame.LookVector, surface.still, now)
		end
	elseif vault then
		vault:rest()
	end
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
	if hearts then
		hearts:destroy()
	end
	if pools then
		pools:destroy()
	end
	if coast then
		coast:destroy()
	end
	if vault then
		surface.glows = {}
		vault:destroy()
	end
	collars, spray, glints, hearts, pools, coast = nil, nil, nil, nil, nil, nil
	vault, asked = nil, -math.huge
	catching, preparing, aheadX, aheadZ = nil, nil, math.huge, math.huge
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
	for _, f in floor do
		f.part:Destroy()
	end
	table.clear(floor)
	table.clear(sheets)
	table.clear(missing)
	table.clear(flats)
	table.clear(skirt)
	flatAt = 0
	table.clear(rings)
	surface, neon = nil, false
end

local strokes: EditableImage?, laceLook: Content?, glowLook: Content?
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude

local function build(level: number)
	clear()
	local n = LOOK.Cells[level]
	tones = tones or palette()
	if #hours == 0 then
		for _, h in Theme.Sea.Sky do
			table.insert(hours, { hour = h.hour, toward = rgb(h.toward), away = rgb(h.away), high = rgb(h.high), sun = rgb(h.sun), road = h.road })
		end
	end
	surface = SeaSurface.new({ n = n, cell = REACH / 2 ^ (LOOK.Rings - 1) / (n / 2), levels = LOOK.Rings }, tones, Sea)
	surface.churn, surface.raise, surface.shine = SeaChurn.new(), wave, firelight
	surface.ground = function(x: number, z: number): number?
		local hit = workspace:Raycast(Vector3.new(x, surface.water.base + 30, z), Vector3.new(0, -90, 0), rays)
		return hit and hit.Position.Y
	end
	for i = 1, LOOK.Rings do
		rings[i] = { a = surface.first[i], b = surface.first[i + 1] - 1, period = 1 / LOOK.Rate[level][i], t0 = 0, t1 = 1, aim = 2, w0 = 0, work = 0, turn = i, parts = {}, skip = {}, due = i / 60, slept = false }
	end
	for n, part in surface.parts do
		part.n, part.shown, part.dead, part.stale = n, false, false, false
		table.insert(rings[part.ring].parts, part)
	end
	local window = REACH / 2 ^ (LOOK.Rings - CLEAR.Rings[level])
	surface.window = window
	local function water(part: MeshPart)
		part.Name = "Water"
		part.Reflectance = LOOK.Shine
		if strokes then
			part.TextureContent = Content.fromObject(strokes)
		end
	end
	local function inside(x: number, z: number): boolean
		return math.max(math.abs(x), math.abs(z)) < window
	end
	local own = surface
	-- Makes one sheet; what there is no room for waits and is tried again (mend).
	local function add(made: (Sheet) -> (), ...: any)
		local given = table.pack(...)
		local function try(): boolean
			local one = (sheet :: any)(table.unpack(given, 1, given.n))
			if one and surface ~= own then -- the sea was built anew meanwhile
				one.part:Destroy()
				one.mesh:Destroy()
			elseif one then
				made(one)
			end
			return one ~= nil
		end
		if not try() and surface == own then
			table.insert(missing, try)
			missingAt = os.clock() + AGAIN
		end
	end
	local function keep(made: Sheet)
		table.insert(sheets, made)
	end
	add(keep, 0, 0, LOOK.StrokeTile, 0, CLEAR.Drop, function(part: MeshPart)
		water(part)
		part.Name = "ClearWater"
		part.Transparency = LOOK.FoamClear
	end, inside)
	for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		add(keep, q[1] * REACH / 2, q[2] * REACH / 2, LOOK.StrokeTile, 0, 0, water, function(x: number, z: number)
			return x * q[1] > 0 and z * q[2] > 0 and not inside(x, z)
		end)
		local dark = flat()
		dark.Name, dark.Reflectance, dark.Size = "Deep", 0, Vector3.new(REACH, 1, REACH)
		dark.Parent = folder
		table.insert(floor, { part = dark, x = q[1] * REACH / 2, z = q[2] * REACH / 2 })
	end
	if laceLook then
		local half = REACH / 2 ^ (LOOK.Rings - LOOK.Foam[level])
		add(function(made)
			foam = made
		end, 0, 0, LOOK.LaceTile, 0.12, 0, function(part: MeshPart)
			part.Name = "Foam"
			part.TextureContent = laceLook
			part.Transparency = LOOK.FoamClear
		end, function(x: number, z: number)
			return math.max(math.abs(x), math.abs(z)) < half
		end)
	end
	if laceLook and folder then
		collars = SeaCollar.new(folder, laceLook, level)
	end
	if folder then
		spray = SeaSpray.new(folder, level)
		glints = SeaGlint.new(folder, level)
		hearts = glowLook and SeaHeart.new(folder, glowLook, level)
		pools = SeaPools.new(folder, tones, rays)
		coast = SeaCoast.new(folder, level)
	end
	lightUp()
	buildFar()
	sinkFar(SeaClock.now(), 1) -- a player who starts under the ground goes over to that water in the first steps
	whole(SeaClock.now())
end

function SeaRender.start()
	if folder then
		return
	end
	SeaClock.start()
	folder = Instance.new("Folder")
	folder.Name = "ClientSea"
	folder.Parent = workspace
	rays.FilterDescendantsInstances = { folder }
	strokes = picture(SeaPaint.ripples(LOOK.Texture, 11, LOOK.StrokeTone, LOOK.StrokeDepth))
	-- A SurfaceAppearance would ignore the corners' colour and alpha; a plain texture is multiplied by both.
	local lace = picture(SeaPaint.lace(LOOK.Texture, 23))
	laceLook = lace and Content.fromObject(lace)
	local swell = picture(SeaPaint.swell(LOOK.Swell, 37, LOOK.SwellDark))
	swellLook = swell and Content.fromObject(swell)
	local glow = picture(SeaPaint.glow(Config.Heart.Texture))
	glowLook = glow and Content.fromObject(glow)
	build(QualityService.GetLevel())
	table.insert(connections, QualityService.OnChanged(function(level)
		build(level)
	end))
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
	strokes, laceLook, swellLook, glowLook = nil, nil, nil, nil
end

function SeaRender.stats(): { [string]: number }
	return { ms = lastCost * 1000, corners = if surface then surface.count else 0, triangles = if surface then #surface.tris / 3 else 0, pace = pace, sheets = #sheets, tiles = #flats + #skirt }
end

return SeaRender
