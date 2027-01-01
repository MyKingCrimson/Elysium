-- Elysium: the water round the ships, made cheap, for the PLAYTEST file. Edit mode, command bar. Safe to run twice. No uploads.
-- After install_ship_crews.lua; before or after the ship parts. It wakes by itself once the new sea (SeaFixed) is in. MODE "check" changes nothing; "install" writes; "undo" puts every line back.
-- Built by roblox/ships/fits/build_install.py. Small patches only: lines of other installers stay. Either every piece fits or nothing is written.
local MODE = "check"

-- { script, { { old, new } ... } }
local PATCHES: { { any } } = {
	{ "ReplicatedStorage.Ships.ShipConfig", {
		{ [=[
	Drains = 1.7, Leans = 5, Clears = 5, -- seconds until most has run out, how much sooner when she leans, until its foam is gone
]=], [=[
	Drains = 1.7, Leans = 5, Clears = 5, -- seconds until most has run out, how much sooner when she leans, until its foam is gone
	Dries = 14, -- seconds until wet boards are dry again
]=] },
		{ [=[

-- What draws both in the game (ShipSpray).
]=], [=[

-- The same water as the game draws it every frame (HullWater): far fewer corners, the wave looked up in WaveShapes. By quality 0..3 of one hull.
ShipConfig.Flow = {
	Along = { [0] = 6, 8, 14, 20 }, Fan = { [0] = 1, 1, 2, 2 }, -- places along a side, steps round the stem and the stern
	Rows = { [0] = { -3, -0.4, 3, 11 }, { -3, -0.4, 3, 11 }, { -3, -0.4, 1.4, 4.5, 11, 24, 42 }, { -3, -0.4, 1.4, 4.5, 11, 24, 40, 64 } }, -- studs from her planks; the sea is asked at the second, at 11 and at all beyond
	Stations = { [0] = 8, 10, 20, 32 }, After = 1.9, -- slices of the wave on a side; how many times the stretch she throws along it lasts
	Deck = { [0] = 0, 0, 0, 1 }, Spills = { [0] = 4, 6, 8, 10 }, Drops = { [0] = 0, 10, 48, 110 }, -- DeckWash's own quality, places where water runs off her deck, patches of spray
	Strong = 1.4, Tamer = 0.007, Most = 52, -- thrown so much harder than ShipWash counts, or the few slices look tame; less so the harder it is; and never harder than this
	Rises = 0.8, Falls = 0.65, -- and played so much faster than it was recorded, going up and coming down
	Laps = { 6, 10 }, -- lying still: lighter than this nothing is thrown, and how much harder until all of it is
	Least = 2.2, Landed = 17, Tongues = 0.03, -- throws lighter than this are no wave; the picture of a wave in which it strikes the sea; how differently two neighbours fly
	Crumbles = 7, Crumbs = 2.2, Plume = 1.5, -- from which throw its lip breaks into spray, how many patches a second; how many for each patch there is, where a great bow digs in
	Heaves = 0.33, -- so much higher where a great bow plunges hard
	Breaks = { 0.5, 0.4, 0.9, 2, 40 }, Sheet = { 10, 26, 3, 4 }, Roofs = { Ironside = 12 }, Sheets = { [0] = 0, 6, 8, 9 }, -- the sea over her bow: from which plunge, seconds until it stands, until it falls, until it is gone, what it brings on deck; how high, how far aft, how far ahead, how far over her rails (studs for 100 of hull); places along it; how high a roof stands over that deck
	Pales = 0.2, Clears = 11, Foot = 0.5, -- height at which thrown water is white (by its throw), and a patch of spray (studs); how clear a patch is at its foot
	Milk = 0.75, Damp = 0.4, Dark = 0.2, Pours = 2.5, -- how white the water on deck is at most; wet boards: how strongly they darken, how dark; how much more of what is thrown stays on deck
	Glass = 11, -- corners across a slice, for the streaks in it
	Drawn = 1.9, Torn = 0.5, -- foam: drawn out so much along her way, torn so much far from her
	Lace = 84, Lasts = 8, Spread = 0.4, Froth = 0.045, Lands = 0.045, Rubs = 0.02, Mark = 16, -- foam: studs its picture covers, seconds, how it spreads outwards, what rubbing and landing water leave, how wide
}

-- What draws it in the game (ShipSpray).
]=] },
		{ [=[
	Ships = { [0] = 1, 1, 2, 3 }, Range = 620, Others = 1, -- how many hulls by quality, from how near; every hull but the nearest gets at most this quality
	Every = 1 / 30, Slices = 4, Wave = { [0] = 2, 2, 3, 4 }, -- how often the water is worked out; the foam's picture is painted in so many parts, one a frame; dots of the wave's picture between two corners
	Dot = 16, Spray = 48, -- dots across a drop's picture, and a patch of spray's
	Tone = 0.86, Lighter = 1.35, -- the sea's bare colour under its painted strokes; thrown water lets light through
]=], [=[
	Ships = { [0] = 1, 1, 2, 3 }, Range = 620, Others = 1, -- how many hulls by quality, from how near; every hull but the nearest gets at most this quality
	Every = 1 / 30, Still = 1 / 15, Aside = 1 / 20, Afar = 1 / 10, Far = 220, -- how often the water is worked out: round the nearest ship, when she lies still, round the others, and round those farther than so many studs
	Again = 45, -- seconds until a hull whose meshes found no room is tried again
	Builds = 200, -- corners or faces a frame while a hull's meshes are made
	Rests = 2, -- studs a second: slower than this, and throwing nothing, she lies still
	Paints = 0.0012, -- seconds a frame for the pictures, until they are done (once a session)
	Tone = 0.86, Lighter = 1.35, Changes = 0.025, -- the sea's bare colour under its painted strokes; thrown water lets light through; how far the sea's colour may drift before thrown water takes it over
	Wave = { [0] = 2, 2, 3, 4 }, Slices = 4, -- only for films (ShipWash): dots of the wave's picture between two corners, parts in which the foam's picture is painted
]=] },
	} },
	{ "ReplicatedStorage.Ships.DeckWash", {
		{ [=[
-- Dependencies: ShipConfig (Deck), ShipSim, ShipDeck (floors), BowWave (its picture is painted the same way, so whoever draws those waves draws this one too).
-- Public: DeckWash.new(hullId, level, rail) -> wash, or nil for a hull too small; :step(state, sea, dt) with sea(x, z) -> height; :pour(z, much) = thrown water lands there; :lay() and the fields of a BowWave to draw it; .full 0..1 = how much of her deck is awash.
]=], [=[
-- Dependencies: ShipConfig (Deck), ShipSim, ShipDeck (floors), BowWave (its picture is painted the same way, so whoever draws those waves draws this one too).
-- Public: DeckWash.new(hullId, level, rail) -> wash, or nil for a hull too small; :step(state, sea, dt) with sea(x, z, row) -> height; :pour(z, much) = thrown water lands there; :lay() and the fields of a BowWave to draw it; .full 0..1 = how much of her deck is awash.
]=] },
		{ [=[
	return setmetatable({
]=], [=[
	return setmetatable({
		damp = zeros(rows), thin = zeros(many), wet = 0, -- how wet each row still is, where a thin sheet lies, the wettest
]=] },
		{ [=[

function DeckWash.step(self: any, s: any, sea: (number, number) -> number, dt: number)
]=], [=[

function DeckWash.step(self: any, s: any, sea: (number, number, number) -> number, dt: number)
]=] },
		{ [=[
	local most, sum = C.Most * self.size, 0
]=], [=[
	local most, sum = C.Most * self.size, 0
	local D, wet = self.damp, 0
]=] },
		{ [=[
		local x, y, z = ShipSim.toWorld(s, 0, self.floor[r] + self.rail, self.at[r])
		local over = sea(x, z) - y
]=], [=[
		local x, y, z = ShipSim.toWorld(s, 0, self.floor[r] + self.rail, self.at[r])
		local over = sea(x, z, r) - y
]=] },
		{ [=[
		sum += min(H[r] / C.Awash, 1)
]=], [=[
		sum += min(H[r] / C.Awash, 1)
		D[r] = H[r] > 0.05 and min(D[r] + dt * 3, 1) or max(D[r] - dt / C.Dries, 0)
		wet = max(wet, D[r])
]=] },
		{ [=[
	self.run += (V[math.ceil(rows / 2)] or 0) * dt
	self.full = sum / rows
]=], [=[
	self.run += (V[math.ceil(rows / 2)] or 0) * dt
	self.full, self.wet = sum / rows, wet
]=] },
		{ [=[
	local X, Y, Z, NX, NY, NZ, W, M, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.white, self.much, self.u, self.v
]=], [=[
	local X, Y, Z, NX, NY, NZ, W, M, U, V = self.x, self.y, self.z, self.nx, self.ny, self.nz, self.white, self.much, self.u, self.v
	local T = self.thin
]=] },
		{ [=[
	local ux, uy, uz = ShipSim.toWorld(s, 0, 1, 0)
	ux, uy, uz = ux - x0, uy - y0, uz - z0
]=], [=[
	local ux, uy, uz = ShipSim.toWorld(s, 0, 1, 0)
	local ax, ay, az = ShipSim.toWorld(s, 1, 0, 0)
	local bx, by, bz = ShipSim.toWorld(s, 0, 0, 1)
	ux, uy, uz, ax, ay, az, bx, by, bz = ux - x0, uy - y0, uz - z0, ax - x0, ay - y0, az - z0, bx - x0, by - y0, bz - z0
]=] },
		{ [=[
			deep = max(deep - C.Camber * self.size * (1 - side * side) * min(h / (0.4 * self.size), 1), 0) -- her deck is higher in the middle: it bares first, and what is left runs along her sides to the scuppers
			X[c], Y[c], Z[c] = ShipSim.toWorld(s, across, self.floor[r] + (deep > 0.03 and deep + 0.08 or -0.6), self.at[r])
]=], [=[
			deep = max(deep - C.Camber * self.size * (1 - side * side) * min(h / (0.4 * self.size), 1), 0) -- her deck is higher in the middle: it bares first, and what is left runs along her sides to the scuppers
			local y, z = self.floor[r] + (deep > 0.03 and deep + 0.08 or self.damp[r] > 0 and 0.08 or -0.6), self.at[r]
			X[c], Y[c], Z[c] = x0 + ax * across + ux * y + bx * z, y0 + ay * across + uy * y + by * z, z0 + az * across + uz * y + bz * z
]=] },
		{ [=[
			M[c] = smooth(deep / C.Awash)
]=], [=[
			M[c] = smooth(deep / C.Awash)
			T[c] = min(deep / 0.3, 1)
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipSpray", {
		{ [=[
--!strict
-- Purpose: draws the water round the nearest hulls (ShipWash, ShipSkirt): a strip of finer sea along her planks, the foam on it, and one mesh for the wave she throws aside, the water running off her deck and the drops.
-- Dependencies: ShipConfig.Water/Wash/Skirt, ShipWash, ShipSkirt, the sea's SeaMesh and SeaRender (PlayerScripts), Sea, ElysiumTheme.Sea, workspace.GlobalWind. Client only.
-- Public: ShipSpray.frame(now, dt, eye, ships), .drop(ship), .has(ship), .setQuality(level), .stop(). ships: the client's list; each near one gets wake.port, wake.star, wake.fore, wake.splash and wake.press for the sea; ship.view.dips = where blades went in since the last frame.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipWash = require(Ships:WaitForChild("ShipWash")) :: any
local ShipSkirt = require(Ships:WaitForChild("ShipSkirt")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("HarbourSea")) :: any
local C, SKIRT = ShipConfig.Water, ShipConfig.Skirt
local clamp, max, min = math.clamp, math.max, math.min

-- A mesh of ours: what is written each step, corner by corner. normals, colors and alphas only where they change.
type Skin = { mesh: EditableMesh, part: MeshPart, ids: any, at: { Vector3 }, normal: { Vector3 }?, color: { Color3 }?, alpha: { number }?, spot: { Vector2 }? }
type Atlas = { image: EditableImage, wide: number, high: number, sheet: buffer, waves: { { x: number, y: number, w: number, h: number, dots: buffer } }, dropX: number, dropY: number, patchX: number, patchY: number }
type Drawn = { wash: any, skirt: any, level: number, thrown: Skin?, strip: Skin?, foam: Skin?, atlas: Atlas?, lace: EditableImage?, dots: buffer?, dead: boolean, busy: boolean, wait: number, paints: boolean, part: number, tone: { number }, laid: boolean }

local ShipSpray = {}
local quality = 2
local drawn: { [any]: Drawn } = {}
local folder: Folder?
local askAt = 0 -- when to look again for what is missing
local finish: any -- the sea's SeaMesh.finish; without it (an old sea) nothing is drawn here and ShipView's plain burst stays
local render: any -- the sea's SeaRender, if it can say how the water is drawn (SeaRender.at)
local clock, raised = 0, false

local function ready(): boolean
	if finish then
		return true
	elseif os.clock() < askAt then
		return false
	end
	askAt = os.clock() + 5
	local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("SeaMesh", true)
	if not module or not Theme.Sea then
		return false
	end
	local other = (scripts :: any):FindFirstChild("SeaRender", true)
	local drawnSea = other and require(other) :: any
	render = drawnSea and drawnSea.at and drawnSea or nil
	finish = (require(module) :: any).finish
	return true
end

local function build(corners: number, faces: { { number } }, reach: number, asks: { normals: boolean?, colors: boolean?, spots: boolean? }): (EditableMesh?, any)
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil, nil -- the device's memory for editable meshes is spent
	end
	local ids: any = { verts = table.create(corners), colors = table.create(corners), uvs = table.create(corners), normals = asks.normals and table.create(corners) or { mesh:AddNormal(Vector3.yAxis) } }
	for i = 1, corners do
		-- apart from each other for now, or the engine takes them for one corner
		ids.verts[i], ids.uvs[i] = mesh:AddVertex(Vector3.new(i % 24, i % 7, i / 24)), mesh:AddUV(Vector2.new(i / corners, 0))
		ids.colors[i] = mesh:AddColor(Color3.new(1, 1, 1), 1)
		if asks.normals then
			ids.normals[i] = mesh:AddNormal(Vector3.yAxis)
		end
	end
	for _, f in faces do
		local id = mesh:AddTriangle(ids.verts[f[1]], ids.verts[f[2]], ids.verts[f[3]])
		mesh:SetFaceColors(id, { ids.colors[f[1]], ids.colors[f[2]], ids.colors[f[3]] })
		mesh:SetFaceUVs(id, { ids.uvs[f[1]], ids.uvs[f[2]], ids.uvs[f[3]] })
		mesh:SetFaceNormals(id, asks.normals and { ids.normals[f[1]], ids.normals[f[2]], ids.normals[f[3]] } or { ids.normals[1], ids.normals[1], ids.normals[1] })
	end
	for _, d in { -reach, reach } do -- specks that keep the box centred on the ship while the water moves inside it
		mesh:AddTriangle(mesh:AddVertex(Vector3.new(d, d, d)), mesh:AddVertex(Vector3.new(d + 0.01, d, d)), mesh:AddVertex(Vector3.new(d, d, d + 0.01)))
	end
	return mesh, ids
end

local function skin(name: string, corners: number, faces: { { number } }, reach: number, asks: any, image: EditableImage?): Skin?
	local mesh, ids = build(corners, faces, reach, asks)
	if not mesh then
		return nil
	end
	local fixed, part = finish(mesh, ids)
	if not fixed or not part then
		return nil
	end
	part.Name, part.DoubleSided, part.Material = name, true, Enum.Material.SmoothPlastic
	if image then
		part.TextureContent = Content.fromObject(image)
	end
	return {
		mesh = fixed, part = part, ids = ids, at = table.create(corners, Vector3.zero), normal = asks.normals and table.create(corners, Vector3.yAxis) or nil,
		color = asks.colors and table.create(corners, Color3.new(1, 1, 1)) or nil, alpha = asks.alphas and table.create(corners, 0) or nil, spot = asks.spots and table.create(corners, Vector2.zero) or nil,
	}
end

local function picture(w: number, h: number): EditableImage?
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
	end)
	return ok and image or nil -- nil: no memory for it on this device
end

-- One picture for all that flies: the deck's run-off, a drop and a puff beside it, the waves of her sides below.
local function atlasOf(wash: any, level: number): Atlas?
	local sheet, dot = wash.sheet, C.Dot
	local patch = C.Spray
	local waves, y, wide = {}, max(sheet.height, 2 * dot + patch), sheet.width + patch + 2
	for _, wave in wash.waves do
		local w, h = wave:dots(C.Wave[level])
		table.insert(waves, { x = 0, y = y, w = w, h = h, dots = buffer.create(w * h * 4) })
		wide, y = max(wide, w), y + h
	end
	local image = picture(wide, y)
	if not image then
		return nil
	end
	local atlas = { image = image, wide = wide, high = y, sheet = buffer.create(sheet.width * sheet.height * 4), waves = waves, dropX = sheet.width + 2 + dot / 2, dropY = dot / 2, patchX = sheet.width + 2 + patch / 2, patchY = 2 * dot + patch / 2 }
	local drops = buffer.create(dot * dot * 2 * 4)
	for j = 0, 2 * dot - 1 do
		for i = 0, dot - 1 do
			local a, b = (i + 0.5) / dot * 2 - 1, (j % dot + 0.5) / dot * 2 - 1
			local r = math.sqrt(a * a + b * b)
			local solid = clamp((1 - r) / (j < dot and 0.45 or 1), 0, 1) -- a drop has an edge, a puff has none
			buffer.writeu32(drops, (j * dot + i) * 4, 0xFFFFFF + math.floor(255 * solid * solid * (3 - 2 * solid)) * 0x1000000)
		end
	end
	image:WritePixelsBuffer(Vector2.new(sheet.width + 2, 0), Vector2.new(dot, 2 * dot), drops)
	local spray = buffer.create(patch * patch * 4)
	for j = 0, patch - 1 do
		for i = 0, patch - 1 do -- a ragged white patch that ends in single drops
			local a, b = (i + 0.5) / patch * 2 - 1, (j + 0.5) / patch * 2 - 1
			local r = math.sqrt(a * a + b * b)
			local broad, fine = 0.5 + math.noise(a * 3.4, b * 1.8, 9.3), 0.5 + math.noise(a * 13, b * 8, 3.7)
			local thick = clamp((broad * 0.5 + fine * 0.75 - 0.12 - r * 0.62) / 0.3, 0, 1) * clamp((1 - r) / 0.2, 0, 1) * 0.92
			local white = math.floor(255 * clamp(0.84 + 0.3 * fine * broad, 0, 1))
			buffer.writeu32(spray, (j * patch + i) * 4, white * 0x010101 + math.floor(255 * thick) * 0x1000000)
		end
	end
	image:WritePixelsBuffer(Vector2.new(sheet.width + 2, 2 * dot), Vector2.new(patch, patch), spray)
	return atlas
end

local function throw(d: Drawn, id: string)
	local wash, reach = d.wash, ShipConfig.hull(id).length * 1.1
	local sheet = wash.sheet
	local corners, faces = sheet.corners, table.clone(sheet.faces)
	for _, wave in wash.waves do
		for _, f in wave.faces do
			table.insert(faces, { f[1] + corners, f[2] + corners, f[3] + corners })
		end
		corners += wave.corners
	end
	local atlas = atlasOf(wash, d.level)
	if not atlas then
		return
	end
	d.atlas = atlas
	local thrown = skin("Thrown", corners, faces, reach, { alphas = true, spots = true }, atlas.image)
	if not thrown then
		return
	end
	-- where each corner of a wave lies in the picture never changes
	local spot, o, k = thrown.spot :: { Vector2 }, sheet.corners, C.Wave[d.level]
	for q, wave in wash.waves do
		local w = wave.corners / wave.slices
		for i = 1, wave.corners do
			local place = atlas.waves[q]
			local x, y = math.floor((i - 1) / w) * k, (i - 1) % w * k
			spot[o + i] = Vector2.new((place.x + clamp(x, 0.5, place.w - 0.5)) / atlas.wide, (place.y + clamp(y, 0.5, place.h - 0.5)) / atlas.high)
			;(thrown.alpha :: { number })[o + i] = 1
		end
		o += wave.corners
	end
	if render and not d.dead then
		local skirt, S = d.skirt, wash.window.S
		local solid = table.move(skirt.faces, 1, skirt.solid, 1, {})
		local lace = picture(S, S)
		if lace then
			d.lace, d.dots = lace, buffer.create(S * S * 4)
			d.strip = skin("Skirt", skirt.corners, solid, reach, { normals = true, colors = true })
			d.foam = d.strip and skin("Foam", skirt.corners, table.move(skirt.faces, skirt.hung + 1, #skirt.faces, 1, {}), reach, { normals = true, alphas = true, spots = true }, lace) or nil
		end
	end
	d.thrown = thrown -- last: from now on she is drawn
end

local function free(d: Drawn)
	for _, s in { d.thrown or false, d.strip or false, d.foam or false } :: { any } do
		if s then
			s.part:Destroy()
			s.mesh:Destroy()
		end
	end
	for _, image in { d.atlas and d.atlas.image or false, d.lace or false } :: { any } do
		if image then
			image:Destroy()
		end
	end
end

local function away(ship: any)
	local d = drawn[ship]
	if d then
		drawn[ship], d.dead = nil, true
		if not d.busy then
			free(d)
		end
	end
	local wake = ship.wake
	wake.splash, wake.port, wake.star, wake.fore, wake.press = nil, nil, nil, nil, nil
end
ShipSpray.drop = away

-- What the bows push up, for the sea's own corners. Few windows are open at once.
local function rise(x: number, z: number): number
	local most = 0
	for _, d in drawn do
		most = max(most, (d.wash.window:rise(x, z)))
	end
	return most
end

local function seaAt(x: number, z: number): (number, number, number)
	if render then
		local y, rx, rz = render.at(x, z)
		if y then
			return y, rx, rz
		end
	end
	return (Sea.height(x, z, clock)), x, z
end

local function move(d: Drawn, pose: any, eye: Vector3)
	local x0, y0, z0 = pose.x, pose.y, pose.z
	local thrown, atlas, wash = d.thrown :: Skin, d.atlas :: Atlas, d.wash
	local s = wash.sheet
	s:lay(eye.X, eye.Y, eye.Z)
	local at, alpha, spot = thrown.at, thrown.alpha :: { number }, thrown.spot :: { Vector2 }
	local dot = C.Dot
	for i = 1, s.corners do
		at[i] = Vector3.new(s.x[i] - x0, s.y[i] - y0, s.z[i] - z0)
		alpha[i] = clamp(s.a[i], 0, 1)
		local u, v = s.u[i], s.v[i]
		if u < -4 then -- a patch of heavy spray
			spot[i] = Vector2.new((atlas.patchX + (u + 6) * (C.Spray / 2 - 0.5)) / atlas.wide, (atlas.patchY + v * (C.Spray / 2 - 0.5)) / atlas.high)
		elseif u < 0 then -- a loose drop, or a puff
			spot[i] = Vector2.new((atlas.dropX + (u + 2) * (dot / 2 - 0.5)) / atlas.wide, (atlas.dropY + (s.a[i] < 0.95 and dot or 0) + v * (dot / 2 - 0.5)) / atlas.high)
		else
			spot[i] = Vector2.new(u * s.width / atlas.wide, v % 1 * s.height / atlas.high)
		end
	end
	local o = s.corners
	for _, wave in wash.waves do
		wave:lay()
		for i = 1, wave.corners do
			at[o + i] = Vector3.new(wave.x[i] - x0, wave.y[i] - y0, wave.z[i] - z0)
		end
		o += wave.corners
	end
	thrown.mesh:BatchSetValues(thrown.ids.verts, at)
	thrown.mesh:BatchSetValues(thrown.ids.colors, alpha)
	thrown.mesh:BatchSetValues(thrown.ids.uvs, spot)
end

local function wrap(d: Drawn, ship: any, pose: any)
	local strip, foam, skirt = d.strip, d.foam, d.skirt
	if not (render and strip and foam) then
		return
	end
	d.laid = skirt:lay(pose, render.at, function(x: number, z: number): number
		return (d.wash.window:rise(x, z))
	end)
	if not d.laid then
		ship.wake.press = nil
		return
	end
	ship.wake.press = ship.wake.press or function(x: number, z: number, y: number): number
		return skirt:press(x, z, y)
	end
	local x0, y0, z0 = pose.x, pose.y, pose.z
	local at, over, normal, color, spot, alpha = strip.at, foam.at, strip.normal :: { Vector3 }, strip.color :: { Color3 }, foam.spot :: { Vector2 }, foam.alpha :: { number }
	local tone, studs, r, g, b = C.Tone, d.wash.window.studs, 0, 0, 0
	-- the picture repeats itself: count from a whole number of windows near her, or single precision tears it far out at sea
	local whole = Vector2.new(math.floor(x0 / studs), math.floor(z0 / studs))
	for i = 1, skirt.corners do
		at[i] = Vector3.new(skirt.x[i] - x0, skirt.y[i] - y0 + SKIRT.Lift, skirt.z[i] - z0)
		over[i] = at[i] + Vector3.new(0, SKIRT.FoamLift, 0)
		normal[i] = Vector3.new(skirt.nx[i], skirt.ny[i], skirt.nz[i])
		color[i] = Color3.new(clamp(skirt.r[i] * tone, 0, 1), clamp(skirt.g[i] * tone, 0, 1), clamp(skirt.b[i] * tone, 0, 1))
		spot[i] = Vector2.new(skirt.rx[i] / studs, skirt.rz[i] / studs) - whole
		alpha[i] = skirt.near[i]
		r, g, b = r + color[i].R, g + color[i].G, b + color[i].B
	end
	-- the thrown water has the sea's own colour round her
	for q, sum in { r, g, b } do
		local mean = sum / skirt.corners
		d.tone[q] += (mean - d.tone[q]) * 0.2
	end
	strip.mesh:BatchSetValues(strip.ids.verts, at)
	strip.mesh:BatchSetValues(strip.ids.normals, normal)
	strip.mesh:BatchSetValues(strip.ids.colors, color)
	foam.mesh:BatchSetValues(foam.ids.verts, over)
	foam.mesh:BatchSetValues(foam.ids.normals, normal)
	foam.mesh:BatchSetValues(foam.ids.uvs, spot)
	foam.mesh:BatchSetValues(foam.ids.colors, alpha)
end

local function paint(d: Drawn)
	local wash, atlas = d.wash, d.atlas :: Atlas
	local light = C.Lighter
	local tone = { min(d.tone[1] * light, 1), min(d.tone[2] * light, 1), min(d.tone[3] * light, 1) }
	for q, wave in wash.waves do
		local place = atlas.waves[q]
		wave:paint(place.dots, C.Wave[d.level], tone)
		atlas.image:WritePixelsBuffer(Vector2.new(place.x, place.y), Vector2.new(place.w, place.h), place.dots)
	end
	if wash.sheet.flying then
		wash.sheet:paint(atlas.sheet, tone)
		atlas.image:WritePixelsBuffer(Vector2.zero, Vector2.new(wash.sheet.width, wash.sheet.height), atlas.sheet)
	end
	local lace, dots = d.lace, d.dots
	if lace and dots then
		d.part = d.part % C.Slices + 1
		wash.window:paint(dots, tone, d.part, C.Slices)
		if d.part == C.Slices then
			lace:WritePixelsBuffer(Vector2.zero, Vector2.new(wash.window.S, wash.window.S), dots)
		end
	end
end

local function begin(ship: any, level: number): Drawn
	local first = Theme.Sea.orchard and Theme.Sea.orchard.mid or Theme.Sea.foam -- until the sea round her is known
	local d: Drawn = {
		wash = ShipWash.new(ship.hull, level), skirt = ShipSkirt.new(ship.hull, level), level = level, dead = false, busy = true, wait = C.Every, paints = false, part = 0, laid = false,
		tone = { first.R, first.G, first.B },
	}
	task.spawn(function()
		local ok, why = pcall(throw, d, ship.hull)
		d.busy = false
		if not ok then
			warn("ShipSpray: no water round " .. ship.hull .. ":", why)
		end
		if d.dead or not ok then
			free(d)
			d.thrown, d.strip, d.foam, d.atlas, d.lace = nil, nil, nil, nil, nil
		end
	end)
	return d
end

local function step(d: Drawn, ship: any, eye: Vector3, dt: number)
	local wash, pose, sim = d.wash, ship.pose, ship.predict.sim
	pose.u, pose.dig = sim.u, sim.dig
	local wind, dips = workspace.GlobalWind, ship.view and ship.view.dips
	wash.sheet.windX, wash.sheet.windZ = wind.X, wind.Z
	if dips then
		for _, p in dips do
			wash:dip(p.X, p.Y, p.Z, 1)
		end
		table.clear(dips)
	end
	wash:step(pose, seaAt, dt)
	local wake = ship.wake
	wake.splash, wake.port, wake.star, wake.fore = true, wash.port, wash.star, wash.fore
	if d.thrown then
		wrap(d, ship, pose)
		move(d, pose, eye)
	end
end

-- ships: { predict, wake, pose = where she is drawn, sinkingAt? } by id
function ShipSpray.frame(now: number, dt: number, eye: Vector3, ships: { [number]: any })
	if not ready() then
		return
	end
	clock = now
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "ShipSpray", workspace
		folder = f
	end
	local near: { { ship: any, d: number } } = {}
	for _, ship in ships do
		if ship.pose and not ship.sinkingAt then
			local d = (Vector3.new(ship.pose.x, ship.pose.y, ship.pose.z) - eye).Magnitude
			if d < C.Range then
				table.insert(near, { ship = ship, d = drawn[ship] and d * 0.85 or d }) -- who is drawn already keeps her place
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local kept = {}
	for i = 1, min(#near, C.Ships[quality]) do
		local ship = near[i].ship
		kept[ship] = true
		local level = i == 1 and quality or min(quality, C.Others)
		local d = drawn[ship]
		if d and i == 1 and d.level < level and not d.busy then -- she has become the nearest: cut anew, finer
			away(ship)
			d = nil :: any
		end
		if not d then
			d = begin(ship, level)
			drawn[ship] = d
		end
		d.wait += dt
		if d.wait >= C.Every then
			local passed = min(d.wait, 0.1)
			d.wait = 0
			step(d, ship, eye, passed)
			d.paints = true
		elseif d.paints and d.thrown then
			d.paints = false
			paint(d) -- in the frame after, so that no frame bears both
		end
		if d.paints and d.thrown and dt >= C.Every then
			d.paints = false
			paint(d)
		end
		-- between two steps the water stays with the hull that throws it
		local place = Vector3.new(ship.pose.x, ship.pose.y, ship.pose.z)
		for s, on in { [d.thrown or false] = true, [d.strip or false] = d.laid, [d.foam or false] = d.laid } :: { [any]: boolean } do
			if s and d.thrown then
				s.part.Position = place
				s.part.Parent = on and folder or nil
			end
		end
	end
	for ship in drawn :: any do
		if not kept[ship] then
			away(ship)
		end
	end
	local any = next(drawn) ~= nil
	if render and render.raise and any ~= raised then
		raised = any
		render.raise(any and rise or nil)
	end
end

-- Is the bow's water of this hull drawn here? Then ShipView leaves its plain burst away.
function ShipSpray.has(ship: any): boolean
	local d = drawn[ship]
	return d ~= nil and d.thrown ~= nil
end

function ShipSpray.setQuality(level: number)
	local new = clamp(level, 0, 3)
	if new ~= quality then
		quality = new
		ShipSpray.stop() -- finer or coarser water is cut anew
	end
end

function ShipSpray.stop()
	local all = {}
	for ship in drawn do
		table.insert(all, ship)
	end
	for _, ship in all do
		away(ship)
	end
	if raised and render then
		raised = false
		render.raise(nil)
	end
end

return ShipSpray
]=], [=[
--!strict
--!native
-- Purpose: draws the water round the nearest hulls (HullWater): a strip of finer sea along her planks, the foam on it, the wave she throws aside, green water on deck and spray.
-- Dependencies: ShipConfig.Water/Skirt, HullWater, WaterPictures, the sea's SeaFixed (or SeaMesh) and SeaRender (PlayerScripts), ElysiumTheme.Sea, workspace.GlobalWind. Client only.
-- Public: ShipSpray.frame(now, dt, eye, ships), .drop(ship), .has(ship), .setQuality(level), .stop(), .spent() -> seconds of the last frame. ships: the client's list; each near one gets wake.port, wake.star, wake.fore, wake.splash and wake.press for the sea; ship.view.dips = where blades went in since the last frame. Nothing runs while no ship is within Water.Range.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local HullWater = require(Ships:WaitForChild("HullWater")) :: any
local WaterPictures = require(Ships:WaitForChild("WaterPictures")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local C = ShipConfig.Water
local clamp, min = math.clamp, math.min

type Skin = { mesh: EditableMesh, part: MeshPart, verts: { any }, colors: { any }, uvs: { any }, normals: { any } }
-- A stretch of corners that wakes and sleeps by itself; shown = it was awake the last time it was written.
type Piece = { from: any, verts: { any }, colors: { any }, uvs: { any }, spot: { Vector2 }, bodyVerts: { any }?, bodyColors: { any }?, shown: boolean, hue: { Color3 }, light: { Color3 } }
type Drawn = { water: any, level: number, strip: Skin?, lace: Skin?, web: Skin?, body: Skin?, drops: Skin?, pieces: { Piece }, spray: Piece?, foamIds: any, color: { Color3 }, spot: { Vector2 }, tone: { number }, shade: { Color3 }, ready: boolean, dead: boolean, busy: boolean, wait: number, half: boolean, passed: number, laid: boolean, turn: number }

local ShipSpray = {}
local quality = 2
local drawn: { [any]: Drawn } = {}
local folder: Folder?
local STEPS = 10
local greys: { Color3 } = {} -- how light water is, from 0 to 1
for i = 0, STEPS do
	greys[i + 1] = Color3.new(i / STEPS, i / STEPS, i / STEPS)
end

-- The shades between the grey-green foot of thrown water and its white top, mixed anew when the sea's colour has drifted: no colour is made per corner.
local function shades(tone: { number }): { Color3 }
	local out, most = {}, math.max(tone[1], tone[2], tone[3], 0.05)
	local foot = Color3.new(0.25 + 0.3 * tone[1] / most, 0.25 + 0.31 * tone[2] / most, 0.25 + 0.3 * tone[3] / most)
	for i = 0, STEPS do
		out[i + 1] = foot:Lerp(Color3.new(1, 1, 1), i / STEPS)
	end
	return out
end

local function pick(from: { number }, shade: { Color3 }, into: { Color3 }, many: number)
	for i = 1, many do
		into[i] = shade[(from[i] * STEPS + 0.5) // 1 + 1]
	end
end
local askAt = 0 -- when to look again for what is missing
local finish: any -- the sea's own finish(mesh, ids); without it (an old sea) nothing is drawn here and ShipView's plain burst stays
local fresh: any -- the sea's own way to a new mesh, where it has one: meshes take turns, so that the water itself never goes short
local render: any -- the sea's SeaRender: how the water is drawn
local pictures: { [string]: EditableImage } = {}
local painting: { name: string, out: buffer, row: number }?
local spent = 0

local function ready(): boolean
	if finish then
		return true
	elseif os.clock() < askAt then
		return false
	end
	askAt = os.clock() + 5
	local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts") :: any
	local module = scripts and (scripts:FindFirstChild("SeaFixed", true) or scripts:FindFirstChild("SeaMesh", true))
	local other = scripts and scripts:FindFirstChild("SeaRender", true)
	if not module or not other or not Theme.Sea then
		return false
	end
	local sea = require(other) :: any
	if not sea.at then
		return false
	end
	local maker = require(module) :: any
	render, finish, fresh = sea, maker.finish, maker.new
	return true
end

-- The pictures are the same for every hull: painted once, a little each frame while the first ship is near.
local function paintAll(): boolean
	local till = os.clock() + C.Paints
	for _, name in { "Spray", "Glass", "Web", "Lace" } do
		if pictures[name] then
			continue
		end
		local size = WaterPictures[name]
		local job = painting
		if not job or job.name ~= name then
			job = { name = name, out = buffer.create(size * size * 4), row = 0 }
			painting = job
		end
		local now = job :: any
		while now.row < size do
			if os.clock() > till then
				return false
			end
			WaterPictures.paint(name, now.out, now.row)
			now.row += 1
		end
		painting = nil
		local ok, image = pcall(function()
			return AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
		end)
		if not ok or not image then
			askAt, finish = os.clock() + 30, nil -- no memory for it on this device now: ask again later
			return false
		end
		(image :: EditableImage):WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), now.out)
		pictures[name] = image :: EditableImage
		return false -- the rest in the next frame
	end
	return true
end

local function skin(name: string, corners: number, faces: { { number } }, reach: number, turns: boolean, image: EditableImage?): Skin?
	local mesh: EditableMesh? = nil
	if fresh then
		mesh = fresh()
	else
		mesh = AssetService:CreateEditableMesh()
	end
	if not mesh then
		return nil -- the device's memory for editable meshes is spent
	end
	local ids: any = { verts = table.create(corners), colors = table.create(corners), uvs = table.create(corners), normals = turns and table.create(corners) or { mesh:AddNormal(Vector3.yAxis) } }
	for i = 1, corners do
		-- apart from each other for now, or the engine takes them for one corner
		ids.verts[i], ids.uvs[i] = mesh:AddVertex(Vector3.new(i % 24, i % 7, i / 24)), mesh:AddUV(Vector2.new(i % 31 / 8, i % ShipConfig.Flow.Glass / 4 + i / 1e5))
		ids.colors[i] = mesh:AddColor(Color3.new(1, 1, 1), turns and 1 or 0)
		if turns then
			ids.normals[i] = mesh:AddNormal(Vector3.yAxis)
		end
		if i % C.Builds == 0 then
			task.wait()
		end
	end
	for n, f in faces do
		if n % C.Builds == 0 then
			task.wait()
		end
		local id = mesh:AddTriangle(ids.verts[f[1]], ids.verts[f[2]], ids.verts[f[3]])
		mesh:SetFaceColors(id, { ids.colors[f[1]], ids.colors[f[2]], ids.colors[f[3]] })
		mesh:SetFaceUVs(id, { ids.uvs[f[1]], ids.uvs[f[2]], ids.uvs[f[3]] })
		mesh:SetFaceNormals(id, turns and { ids.normals[f[1]], ids.normals[f[2]], ids.normals[f[3]] } or { ids.normals[1], ids.normals[1], ids.normals[1] })
	end
	for _, d in { -reach, reach } do -- specks that keep the box centred on the ship while the water moves inside it
		mesh:AddTriangle(mesh:AddVertex(Vector3.new(d, d, d)), mesh:AddVertex(Vector3.new(d + 0.01, d, d)), mesh:AddVertex(Vector3.new(d, d, d + 0.01)))
	end
	local fixed, part = finish(mesh, ids)
	if not fixed or not part then
		return nil
	end
	part.Name, part.DoubleSided, part.Material = name, true, Enum.Material.SmoothPlastic
	if image then
		part.TextureContent = Content.fromObject(image)
	end
	return { mesh = fixed, part = part, verts = ids.verts, colors = ids.colors, uvs = ids.uvs, normals = ids.normals }
end

local function cut(list: { any }, from: number, many: number): { any }
	return table.move(list, from + 1, from + many, 1, {})
end

-- Five meshes: the sea by her planks; closed foam and all broken water; the web foam opens into; whole water in the air and on deck; spray. One a frame.
local function build(d: Drawn, id: string)
	local water, reach = d.water, ShipConfig.hull(id).length * 1.1
	d.strip = skin("Skirt", water.strip.corners, water.strip.faces, reach, true)
	task.wait()
	local foam = water.foam
	local faces, corners, whole, bodies = table.clone(foam.faces), foam.corners, {}, 0
	for _, g in water.groups do
		for _, f in g.faces do
			table.insert(faces, { f[1] + corners, f[2] + corners, f[3] + corners })
			if g ~= water.spill then
				table.insert(whole, { f[1] + bodies, f[2] + bodies, f[3] + bodies })
			end
		end
		corners += g.corners
		bodies += g ~= water.spill and g.corners or 0
	end
	local lace = d.strip and not d.dead and skin("Foam", corners, faces, reach, true, pictures.Lace) or nil
	d.lace = lace
	task.wait()
	local web = lace and not d.dead and skin("Web", foam.corners, foam.faces, reach, true, pictures.Web) or nil
	d.web = web
	task.wait()
	local body = web and not d.dead and skin("Thrown", bodies, whole, reach, false, pictures.Glass) or nil
	d.body = body
	task.wait()
	local drops = water.drops
	d.drops = body and not d.dead and drops.many > 0 and skin("Spray", drops.corners, drops.faces, reach, false, pictures.Spray) or nil
	if not body or not lace then
		error("no memory for its meshes")
	end
	d.foamIds = { verts = cut(lace.verts, 0, foam.corners), colors = cut(lace.colors, 0, foam.corners), uvs = cut(lace.uvs, 0, foam.corners), normals = cut(lace.normals, 0, foam.corners) }
	corners, bodies = foam.corners, 0
	for _, g in water.groups do
		local n = g.corners
		local piece: Piece = { from = g, verts = cut(lace.verts, corners, n), colors = cut(lace.colors, corners, n), uvs = cut(lace.uvs, corners, n), spot = table.create(n, Vector2.zero), shown = true, hue = {}, light = {} }
		corners += n
		if g ~= water.spill then
			piece.bodyVerts, piece.bodyColors = cut(body.verts, bodies, n), cut(body.colors, bodies, n)
			bodies += n
		end
		table.insert(d.pieces, piece)
	end
	local s = d.drops
	if s then
		d.spray = { from = drops, verts = s.verts, colors = s.colors, uvs = s.uvs, spot = table.create(drops.corners, Vector2.zero), shown = true, hue = {}, light = {} }
	end
	d.ready = true -- last: from now on she is drawn
end

local function free(d: Drawn)
	for _, s in { d.strip or false, d.lace or false, d.web or false, d.body or false, d.drops or false } :: { any } do
		if s then
			s.part:Destroy()
			s.mesh:Destroy()
		end
	end
	d.strip, d.lace, d.web, d.body, d.drops, d.ready = nil, nil, nil, nil, nil, false
end

local function away(ship: any)
	local d = drawn[ship]
	if d then
		drawn[ship], d.dead = nil, true
		if not d.busy then
			free(d)
		end
	end
	local wake = ship.wake
	wake.splash, wake.port, wake.star, wake.fore, wake.press = nil, nil, nil, nil, nil
end
ShipSpray.drop = away

-- The strip and the foam on it: places every time, its colours and how thick the foam lies take turns.
local function writeSea(d: Drawn)
	local water, strip, lace, web = d.water, d.strip :: Skin, d.lace :: Skin, d.web :: Skin
	local s, foam, ids, spot = water.strip, water.foam, d.foamIds, d.spot
	strip.mesh:BatchSetValues(strip.verts, s.at)
	strip.mesh:BatchSetValues(strip.normals, s.normal)
	local U, V = foam.u, foam.v
	for i = 1, foam.corners do
		spot[i] = Vector2.new(U[i], V[i])
	end
	lace.mesh:BatchSetValues(ids.verts, foam.at)
	lace.mesh:BatchSetValues(ids.uvs, spot)
	web.mesh:BatchSetValues(web.verts, foam.at)
	web.mesh:BatchSetValues(web.uvs, spot)
	d.turn = (d.turn + 1) % 4
	if d.turn % 2 == 0 then
		lace.mesh:BatchSetValues(ids.colors, foam.a)
		web.mesh:BatchSetValues(web.colors, foam.b)
		if d.turn == 0 then
			lace.mesh:BatchSetValues(ids.normals, foam.normal)
			web.mesh:BatchSetValues(web.normals, foam.normal)
		end
		return
	end
	local color, tone, R, G, B = d.color, C.Tone, s.r, s.g, s.b
	for i = 1, s.corners do
		color[i] = Color3.new(clamp(R[i] * tone, 0, 1), clamp(G[i] * tone, 0, 1), clamp(B[i] * tone, 0, 1))
	end
	strip.mesh:BatchSetValues(strip.colors, color)
	-- thrown water has the sea's own colour round her
	local t, now = d.tone, water.tone
	if math.abs(t[1] - now[1]) + math.abs(t[2] - now[2]) + math.abs(t[3] - now[3]) > C.Changes then
		t[1], t[2], t[3] = now[1], now[2], now[3]
		d.shade = shades(t)
		local body = d.body :: Skin
		body.part.Color = Color3.new(min(t[1] * C.Lighter * 0.9, 1), min(t[2] * C.Lighter * 1.1, 1), min(t[3] * C.Lighter * 1.05, 1))
	end
end

-- What flies. A piece that sleeps is written once more, clear, and then left alone.
local function writeThrown(d: Drawn)
	local lace, body = (d.lace :: Skin).mesh, (d.body :: Skin).mesh
	local hues = d.turn % 2 == 0 -- how white it is changes slowly: every other time
	for _, piece in d.pieces do
		local g = piece.from
		if g.awake or piece.shown then
			local a, b = g.a, g.b
			if g.awake then
				local U, V, spot = g.u, g.v, piece.spot
				for i = 1, g.corners do
					spot[i] = Vector2.new(U[i], V[i])
				end
				lace:BatchSetValues(piece.verts, g.at)
				lace:BatchSetValues(piece.uvs, spot)
				if hues or not piece.shown then
					pick(g.w, d.shade, piece.hue, g.corners)
					lace:BatchSetValues(piece.colors, piece.hue)
					if piece.bodyColors and (g == d.water.deck or not piece.shown) then
						pick(g.s, greys, piece.light, g.corners)
						body:BatchSetValues(piece.bodyColors, piece.light)
					end
				end
				if piece.bodyVerts then
					body:BatchSetValues(piece.bodyVerts, g.at)
				end
			else
				for i = 1, g.corners do
					a[i], b[i] = 0, 0
				end
			end
			lace:BatchSetValues(piece.colors, a)
			if piece.bodyColors then
				body:BatchSetValues(piece.bodyColors, b)
			end
			piece.shown = g.awake
		end
	end
	local piece = d.spray
	if piece and d.drops and (piece.from.awake or piece.shown) then
		local g, mesh = piece.from, d.drops.mesh
		if g.fresh then
			g.fresh = false
			local U, V, spot = g.u, g.v, piece.spot
			for i = 1, g.corners do
				spot[i] = Vector2.new(U[i], V[i])
			end
			mesh:BatchSetValues(piece.uvs, spot)
		end
		if not g.awake then
			for i = 1, g.corners do
				g.a[i] = 0
			end
		end
		if g.awake and (hues or not piece.shown) then
			pick(g.w, d.shade, piece.hue, g.corners)
			mesh:BatchSetValues(piece.colors, piece.hue)
		end
		mesh:BatchSetValues(piece.verts, g.at)
		mesh:BatchSetValues(piece.colors, g.a)
		piece.shown = g.awake
	end
end

local function begin(ship: any, level: number): Drawn
	local d: Drawn = {
		water = HullWater.new(ship.hull, level), level = level, pieces = {}, foamIds = nil, color = {}, spot = {}, tone = { -1, -1, -1 }, shade = greys,
		ready = false, dead = false, busy = true, wait = C.Every, half = false, passed = 0, laid = false, turn = 0,
	}
	task.spawn(function()
		local ok, why = pcall(build, d, ship.hull)
		d.busy = false
		if not ok then
			warn("ShipSpray: no water round " .. ship.hull .. ":", why)
			task.delay(C.Again, function() -- the device may have room for it by then
				if drawn[ship] == d then
					drawn[ship] = nil
				end
			end)
		end
		if d.dead or not ok then
			free(d)
		end
	end)
	return d
end

-- First half of a step: the sea by her planks.
local function first(d: Drawn, ship: any, dt: number)
	local water, pose, sim = d.water, ship.pose, ship.predict.sim
	pose.u, pose.dig = sim.u, sim.dig
	local wind, dips = workspace.GlobalWind, ship.view and ship.view.dips
	water.windX, water.windZ, water.shed = wind.X, wind.Z, ship.shed or 1
	d.laid = water:sea(pose, render.at, dt)
	if dips and #dips > 0 then
		for _, p in dips do
			water:dip(p.X, p.Y, p.Z, 1)
		end
		table.clear(dips)
	end
	local wake = ship.wake
	if d.laid then
		wake.press = wake.press or function(x: number, z: number, y: number): number
			return water:press(x, z, y)
		end
		writeSea(d)
	else
		wake.press = nil -- no fine sea here
	end
end

-- Second half, in the frame after it, so that no frame bears both.
local function second(d: Drawn, ship: any, eye: Vector3, dt: number)
	local water, wake = d.water, ship.wake
	if d.laid then
		water:fly(eye, dt)
		writeThrown(d)
	end
	wake.splash, wake.port, wake.star, wake.fore = true, water.port, water.star, water.fore
end

-- ships: { predict, wake, pose = where she is drawn, sinkingAt? } by id
function ShipSpray.frame(_now: number, dt: number, eye: Vector3, ships: { [number]: any })
	spent = 0
	local near: { { ship: any, d: number, far: number } }? = nil
	for _, ship in ships do
		if ship.pose and not ship.sinkingAt then
			local far = (Vector3.new(ship.pose.x, ship.pose.y, ship.pose.z) - eye).Magnitude
			if far < C.Range then
				near = near or {}
				table.insert(near :: any, { ship = ship, far = far, d = drawn[ship] and far * 0.85 or far }) -- who is drawn already keeps her place
			end
		end
	end
	if not near then
		if next(drawn) then
			ShipSpray.stop()
		end
		return
	end
	local begun = os.clock()
	if not ready() or not paintAll() then
		spent = os.clock() - begun
		return
	end
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "ShipSpray", workspace
		folder = f
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local lens = workspace.CurrentCamera
	local look = lens and lens.CFrame.LookVector or Vector3.zero
	local kept = {}
	for i = 1, min(#near, C.Ships[quality]) do
		local ship, far = near[i].ship, near[i].far
		kept[ship] = true
		local level = i == 1 and quality or min(quality, C.Others)
		local d = drawn[ship]
		if d and i == 1 and d.level < level and not d.busy then -- she has become the nearest: cut anew, finer
			away(ship)
			d = nil :: any
		end
		if not d then
			d = begin(ship, level)
			drawn[ship] = d
		end
		if not d.ready then
			continue
		end
		local place = Vector3.new(ship.pose.x, ship.pose.y, ship.pose.z)
		d.wait += dt
		local water, sim = d.water, ship.predict.sim
		local every = i > 1 and (far > C.Far and C.Afar or C.Aside) or not water.busy and math.abs(sim.u) < C.Rests and math.abs(sim.vy or 0) < C.Rests and C.Still or C.Every
		if d.half then
			d.half = false
			second(d, ship, eye, d.passed)
		elseif d.wait >= every and not (water.pose and (place - eye):Dot(look) < -water.hull.length) then -- who is right behind the camera waits
			d.passed = min(d.wait, 0.1)
			d.wait = 0
			first(d, ship, d.passed)
			if dt >= every then
				second(d, ship, eye, d.passed)
			else
				d.half = true
			end
		end
		-- between two steps the water stays with the hull that throws it
		local home = d.laid and folder or nil
		for _, s in { d.strip, d.lace, d.web, d.body, d.drops } :: { any } do
			s.part.Position = place
			if s.part.Parent ~= home then
				s.part.Parent = home
			end
		end
	end
	for ship in drawn :: any do
		if not kept[ship] then
			away(ship)
		end
	end
	spent = os.clock() - begun
end

-- Is the bow's water of this hull drawn here? Then ShipView leaves its plain burst away.
function ShipSpray.has(ship: any): boolean
	local d = drawn[ship]
	return d ~= nil and d.ready and d.laid
end

function ShipSpray.setQuality(level: number)
	local new = clamp(level, 0, 3)
	if new ~= quality then
		quality = new
		ShipSpray.stop() -- finer or coarser water is cut anew
	end
end

function ShipSpray.stop()
	local all = {}
	for ship in drawn do
		table.insert(all, ship)
	end
	for _, ship in all do
		away(ship)
	end
end

-- Seconds of script the last frame took here, for checks in the game.
function ShipSpray.spent(): number
	return spent
end

return ShipSpray
]=] },
	} },
}
-- { folder, name, source } of scripts that are not in the file yet
local NEW: { { string } } = {
	{ "ReplicatedStorage.Ships", "HullWater", [=[
--!strict
--!native
--!optimize 2
-- Purpose: the water round one hull for the game, cheap enough for every frame: a strip of finer sea along her planks with the foam on it, the wave she throws aside (looked up in WaveShapes, where BowWave's water was recorded), green water on deck, what runs off it, and patches of spray. Pure maths, no instances.
-- Dependencies: ShipConfig (Lines, Wash, Skirt, Flow), ShipSim, WaveShapes, DeckWash. The drawn sea is passed in as drawn(x, z) -> height, rest x, rest z, r, g, b (nil outside the fine sea).
-- Public: new(hullId, level) -> water; :sea(pose with u and dig, drawn, dt) -> boolean (false: no fine sea here), then :fly(eye, dt); :dip(x, y, z, power) = a blade goes in; :press(x, z, y) -> y for the sea's own corners. To draw, all places counted from her own: .strip { at, normal, r, g, b, faces }, .foam { at, normal, u, v, a, b, faces } (a = closed foam, b = the web it opens into), .groups (each { at, u, v, a, b, w, s, faces, awake }: a = its foam, b = its water, w = how white that foam, s = how light that water), .drops { at, u, v, a, w, faces, awake }. .port .star .fore for the sea, .busy = she throws anything, .tone = the sea's mean colour round her.

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
local ShipSim = require(script.Parent:WaitForChild("ShipSim")) :: any
local WaveShapes = require(script.Parent:WaitForChild("WaveShapes")) :: any
local DeckWash = require(script.Parent:WaitForChild("DeckWash")) :: any
local W, S, F = ShipConfig.Wash, ShipConfig.Skirt, ShipConfig.Flow
local clamp, max, min, sin, cos, floor, sqrt, abs, exp, noise, acos = math.clamp, math.max, math.min, math.sin, math.cos, math.floor, math.sqrt, math.abs, math.exp, math.noise, math.acos
local vec = vector.create

export type Drawn = (number, number) -> (number?, number, number, number, number, number)

local ACROSS, HELD, FREE, PUSH = WaveShapes.Across, WaveShapes.Held, WaveShapes.Free, WaveShapes.Push
local MOST = PUSH[#PUSH]
local FRAMES, LAST = HELD + FREE, HELD + FREE - 1 -- a slice's age is counted in pictures, 0 to LAST; HELD - 1 is the wave that stands while she pushes
local GRAVITY = 31

local HullWater = {}
HullWater.__index = HullWater

local function smooth(a: number): number
	a = clamp(a, 0, 1)
	return a * a * (3 - 2 * a)
end

local function at(list: { number }, k: number): number -- k: 0 at the bow, 1 at the stern
	local p = clamp(k, 0, 1) * (#list - 1) + 1
	local i = min(floor(p), #list - 1)
	return list[i] + (list[i + 1] - list[i]) * (p - i)
end

local function roll(self: any): number
	self.count += 1
	local a = sin(self.count * 12.98) * 43758.5
	return a - floor(a)
end

local function zeros(n: number): { number }
	return table.create(n, 0)
end

local function grid(rows: number, cols: number): { { number } }
	local faces = {}
	for r = 0, rows - 2 do
		for i = 1, cols - 1 do
			local a = r * cols + i
			table.insert(faces, { a, a + 1, a + cols })
			table.insert(faces, { a + 1, a + cols + 1, a + cols })
		end
	end
	return faces
end

local function group(corners: number, faces: { { number } }): any
	return { at = table.create(corners, vec(0, 0, 0)), u = zeros(corners), v = zeros(corners), a = zeros(corners), b = zeros(corners), w = table.create(corners, 1), s = table.create(corners, 1), faces = faces, corners = corners, awake = false }
end

-- One ring round a hull (or one of two hulls): down one side and back up the other, with a fan at the stem and at the stern.
local function ringOf(line: any, level: number): any
	local along, fan = F.Along[level], F.Fan[level]
	local fore, aft = line.low[1] > S.Wall, line.low[#line.low] > S.Wall
	if fore or aft then
		fan *= 3
	end
	local m = 2 * (along + 2 * fan + 1)
	local long = line.stern - line.bow
	local ring: any = { m = m, fan = fan, half = m // 2 }
	for _, name in { "k", "side", "share", "ends", "walk", "z", "low", "more", "slant", "slantMore", "wide", "flare", "gap", "up", "sunk", "into", "push", "high", "pile", "foam", "px", "pz", "dx", "dz", "wave", "waveShare", "moved" } do
		ring[name] = zeros(m)
	end
	local blunt = clamp((at(line.low, 0) / (0.5 * line.beam) - W.Blunt[1]) / W.Blunt[2], 0, 1)
	for i = 1, m do
		local first = i <= m // 2
		local j = first and i - 1 or m - i -- counted from the stem
		local share = j < fan and j / fan or j > along + fan and (along + 2 * fan - j) / fan or 1
		local walk = 1
		if share < 1 and (j < fan and fore or j > fan and aft) then
			walk, share = min(share * 1.5, 1), max(share * 3 - 2, 0)
		end
		local k = 0.5 - 0.5 * cos(math.pi * clamp((j - fan) / along, 0, 1))
		local a, b = max(k - 0.04, 0), min(k + 0.04, 1)
		local low, high = at(line.low, k), at(line.high, k)
		ring.k[i], ring.side[i], ring.share[i], ring.ends[i], ring.walk[i], ring.z[i] = k, first and 1 or -1, share, j <= fan and -1 or 1, walk, line.bow + long * k
		ring.low[i], ring.more[i] = low, high - low
		ring.slant[i] = (at(line.low, b) - at(line.low, a)) / ((b - a) * long)
		ring.slantMore[i] = (at(line.high, b) - at(line.high, a)) / ((b - a) * long) - ring.slant[i]
		-- how bluntly she parts the sea there, how her side leans out
		local grow = max((at(line.low, k + 0.05) - at(line.low, k - 0.05)) / ((k + 0.05 - max(k - 0.05, 0)) * long), 0)
		ring.wide[i] = max(grow / sqrt(1 + grow * grow), blunt * (1 - k / W.Blunt[3]))
		ring.flare[i] = clamp((high - low) / line.up, 0, 1)
	end
	for i = 1, m do
		local before = i <= m // 2 and i - 1 or i + 1
		ring.gap[i] = before >= 1 and before <= m and max(abs(ring.z[i] - ring.z[before]), 3) or 3 -- studs the water runs from the place before it, towards the stern
	end
	return ring
end

function HullWater.new(id: string, level: number)
	local hull, lines = ShipConfig.hull(id), ShipConfig.lines(id)
	local line = table.clone(lines)
	line.beam = hull.beam
	local long = line.stern - line.bow
	local size = hull.length / 100
	local heavy = 1 + W.Great * smooth((size - W.GreatFrom) / (W.GreatFull - W.GreatFrom))
	local reach = W.Reach * (1 + W.Longer * (heavy - 1))
	local middles = line.x > 0 and { line.x, -line.x } or { 0 }
	local rows = F.Rows[level]
	local R, solid = #rows, 0
	for r, d in rows do
		if d <= S.Solid then
			solid = r
		end
	end
	local rings = {}
	for h in middles do
		rings[h] = ringOf(line, level)
		rings[h].foam = zeros(rings[h].m * R)
		rings[h].taken = { y = {}, x = {}, z = {}, dy = {}, dx = {}, dz = {} } -- the sea at the sampled rows, and how far each place differs from its two neighbours
	end
	local m = rings[1].m
	-- the strip: all rows that are water. The foam: all but the first, which hangs down inside the hull
	local water, foam = {}, {}
	for h = 0, #middles - 1 do
		for r = 0, R - 2 do
			for i = 0, m - 1 do
				local a, b = r * m + i + 1, r * m + (i + 1) % m + 1
				if r + 2 <= solid then
					local o = h * m * solid
					table.insert(water, { a + o, b + o, a + m + o })
					table.insert(water, { b + o, b + m + o, a + m + o })
				end
				if r >= 1 then
					local o = h * m * (R - 1) - m
					table.insert(foam, { a + o, b + o, a + m + o })
					table.insert(foam, { b + o, b + m + o, a + m + o })
				end
			end
		end
	end
	local many, over = #middles * m * solid, #middles * m * (R - 1)
	local up = vec(0, 1, 0)
	-- a wave for each side of each hull
	local n = F.Stations[level] // #middles
	local waves, groups = {}, {}
	local after = min(reach * F.After, 1.05)
	for h in middles do
		for turn = 1, 2 do
			local g: any = group(n * ACROSS, grid(n, ACROSS))
			g.ring, g.turn, g.seed = rings[h], turn == 1 and 1 or -1, (h * 2 + turn) * 17.3
			g.p, g.age, g.spot, g.along = zeros(n), table.create(n, LAST), zeros(n), zeros(n)
			g.gap, g.gone = after * long / (n - 1), 0 -- studs between two slices, and how far she has run since the last one was cut
			for j = 1, n do
				local k = after * (j - 1) / (n - 1)
				g.along[j] = k * long
				g.spot[j] = acos(1 - 2 * min(k, 1)) / math.pi * F.Along[level] + g.ring.fan -- between which places of the ring it stands, counted from the stem
			end
			table.insert(waves, g)
			table.insert(groups, g)
			-- and the other way about: which slice of the wave stands at a place of the ring
			for i = turn == 1 and 1 or m // 2 + 1, turn == 1 and m // 2 or m do
				local z = g.ring.k[i] * long
				local j = 1
				while j < n and g.along[j + 1] < z do
					j += 1
				end
				g.ring.wave[i], g.ring.waveShare[i] = j < n and j or 0, j < n and clamp((z - g.along[j]) / (g.along[j + 1] - g.along[j]), 0, 1) or 0
			end
		end
	end
	local green = DeckWash.new(id, F.Deck[level], W.Rail * hull.beam)
	local deck: any = nil
	if green then
		deck = group(green.corners, green.faces)
		deck.spot = {}
		for r = 1, green.rows do
			local j = acos(1 - 2 * clamp((green.at[r] - line.bow) / long, 0, 1)) / math.pi * F.Along[level] + rings[1].fan
			deck.spot[r] = floor(j + 0.5) + 1
		end
		table.insert(groups, deck)
	end
	-- the sea that breaks over a great bow
	local sheet: any = nil
	if heavy > 1.3 and level > 0 and line.x == 0 then
		local tall, wide = F.Sheets[level], 11
		sheet = group(tall * wide, grid(tall, wide))
		sheet.rows, sheet.wide, sheet.age, sheet.power, sheet.seed = tall, wide, math.huge, 0, 4.7
		sheet.roof = F.Roofs[id] or 0
		for c = 1, sheet.corners do
			sheet.s[c] = 0.72 -- whole water, darker than the thin stuff beside her
		end
		table.insert(groups, sheet)
	end
	-- what runs off a flooded deck: on each side a curtain that hangs from the rail
	local P = F.Spills[level]
	local spill: any = group(2 * P * 4, {})
	for side = 0, 1 do
		for _, f in grid(4, P) do
			table.insert(spill.faces, { f[1] + side * P * 4, f[2] + side * P * 4, f[3] + side * P * 4 })
		end
	end
	table.insert(groups, spill)
	local drops: any = group(F.Drops[level] * 4, {})
	for d = 0, F.Drops[level] - 1 do
		local a = d * 4 + 1
		table.insert(drops.faces, { a, a + 1, a + 2 })
		table.insert(drops.faces, { a + 1, a + 3, a + 2 })
	end
	for _, name in { "x", "y", "z", "vx", "vy", "vz", "born", "life", "size", "kind", "ground" } do
		drops[name] = zeros(F.Drops[level])
	end
	drops.many, drops.next, drops.last = F.Drops[level], 0, 0
	local mid: { number } = {}
	for r = 3, solid - 1 do
		mid[r] = (rows[r] - rows[2]) / (rows[solid] - rows[2])
	end
	return setmetatable({
		id = id, hull = hull, line = line, level = level, long = long, size = size, slow = sqrt(size), heavy = heavy, weight = (heavy - 1) / W.Great, set = heavy > 1.3 and 2 or 1, reach = reach,
		tame = 1 - W.Tame[1] * smooth((size - W.Tame[2]) / W.Tame[3]), grain = min(size, W.Tame[2]),
		middles = middles, rings = rings, rows = rows, R = R, solid = solid, mid = mid,
		strip = { at = table.create(many, up), normal = table.create(many, up), r = zeros(many), g = zeros(many), b = zeros(many), faces = water, corners = many },
		foam = { at = table.create(over, up), normal = table.create(over, up), u = zeros(over), v = zeros(over), a = zeros(over), b = zeros(over), faces = foam, corners = over },
		waves = waves, groups = groups, green = green, deck = deck, sheet = sheet, spill = spill, drops = drops,
		time = 0, run = 0, count = 0, turn = 0, first = true, busy = false, full = 0, over = 0, port = 0, star = 0, fore = 0, shed = 1, blow = zeros(#waves), dug = zeros(#waves), owed = zeros(#waves), lean = zeros(#waves), tone = { 0.2, 0.4, 0.4 },
		pose = nil :: any, windX = 0, windZ = 0,
	}, HullWater)
end

-- How hard she throws the sea aside at each place of her bow. Studs per second, as ShipWash has it.
local function pushes(self: any, h: number, dt: number)
	local ring, hull = self.rings[h], self.hull
	local slow, heavy, weight, reach, way = self.slow, self.heavy, self.weight, self.reach, self.way
	local K, sunk, into, push, high, wide, flare = ring.k, ring.sunk, ring.into, ring.push, ring.high, ring.wide, ring.flare
	local rail, draft, half = self.rail, hull.draft, ring.half
	local quick, calm = min(dt * W.Quick, 1), self.first
	local now, plank = ring.level, ring.plank
	local parts, most = W.Parts * slow, min(W.Most * slow * heavy ^ 1.2, W.Farthest * (1 + W.Walls * (ring.wide[1] > 0.5 and 1 or 0)))
	local drop = W.Drop * heavy ^ 1.7
	local idle = way < 4
	local third = ring.fan + F.Along[self.level] // 3
	local tilt = self.first and 0 or clamp((sunk[third] - sunk[ring.m + 1 - third]) / (W.Tilts * hull.beam), -1, 1)
	for turn = 1, 2 do
		local q = (h - 1) * 2 + turn
		local low = turn == 1 and tilt or -tilt -- 1: she leans onto this side, which throws wider and heavier
		self.lean[q] += (low - self.lean[q]) * min(dt * 4, 1)
		self.blow[q] *= exp(-dt / (W.BurstLasts * slow))
		local blow, fresh, digs, before = self.blow[q], 0, 0, math.huge
		for j = 1, half do
			local i = turn == 1 and j or ring.m + 1 - j
			local k = K[i]
			local s = now[i] - plank[i]
			local rate = calm and 0 or clamp((s - sunk[i]) / dt, -90, 90)
			local foot = plank[i]
			sunk[i] = s
			if s - rail > self.over then
				self.over = s - rail
			end
			if s > -0.15 * draft and -ring.z[i] > self.fore then
				self.fore = -ring.z[i]
			end
			if k >= reach then
				push[i] = 0
				high[i] = foot
				continue
			end
			into[i] += (rate - into[i]) * quick
			local wet = smooth((s + 0.35 * draft) / (0.5 * draft))
			local p = (min(way * wide[i] * W.Cut, parts) + max(into[i], 0) * (W.Flat + W.Flare * flare[i]) * drop) * (1 - 0.4 * smooth(k / reach)) * (1 - smooth((k / reach - 0.55) / 0.45)) * wet
			if weight > 0 and k < W.BurstTo then -- a great bow that falls in bursts the sea from her foremost point aft, all at once
				local hit = smooth((into[i] / slow - W.BurstFrom) / (W.BurstFull - W.BurstFrom)) * wet
				fresh = max(fresh, hit)
				if k < W.Falls[3] then
					digs = max(digs, hit * smooth(((high[i] - foot) / dt / slow + W.Falls[1]) / (W.Falls[1] + W.Falls[2])))
				end
				p = max(p, blow * weight * W.Burst * slow * (1 - 0.5 * smooth(k / W.BurstTo)) * wet)
			end
			high[i] = foot
			p = min(p, most) * (1 + W.Uneven * low)
			p = push[i] + (p - push[i]) * min(dt * (p > push[i] and 22 + 12 * low or 9), 1)
			p = min(p, before * 1.1 + 2 * slow) -- the stem cuts in first, the blow runs aft along her side
			push[i], before = p, p
			if idle then -- at anchor small waves only lap at her
				push[i] = p * clamp((p / slow - F.Laps[1]) / F.Laps[2], 0, 1)
			end
		end
		self.blow[q] = max(self.blow[q], fresh)
		self.dug[q] = max(self.dug[q] * exp(-dt / (W.BurstLasts * slow)), digs)
	end
end

-- The strip of finer sea and the foam on it. First of the two halves of a step.
function HullWater.sea(self: any, pose: any, drawn: Drawn, dt: number): boolean
	local x0, y0, z0 = pose.x, pose.y, pose.z
	if not drawn(x0, z0) then
		self.first = true
		return false
	end
	self.pose = pose
	self.time += dt
	local line, hull, size, slow = self.line, self.hull, self.size, self.slow
	local way = max(pose.u or 0, 0)
	self.way, self.run = way, self.run + way * dt
	self.rail = hull.deck - line.y + W.Rail * hull.beam
	self.over, self.fore = -1e9, -math.huge
	local a1, a2, a3 = ShipSim.toWorld(pose, 1, 0, 0) -- her three directions, once
	local b1, b2, b3 = ShipSim.toWorld(pose, 0, 1, 0)
	local c1, c2, c3 = ShipSim.toWorld(pose, 0, 0, 1)
	a1, a2, a3, b1, b2, b3, c1, c2, c3 = a1 - x0, a2 - y0, a3 - z0, b1 - x0, b2 - y0, b3 - z0, c1 - x0, c2 - y0, c3 - z0
	self.a1, self.a2, self.a3, self.b1, self.b2, self.b3, self.c1, self.c2, self.c3 = a1, a2, a3, b1, b2, b3, c1, c2, c3
	self.turn = 1 - self.turn
	local all, turn = self.first, self.turn
	local rows, R, solid, mid = self.rows, self.R, self.solid, self.mid
	local strip, foam = self.strip, self.foam
	local AT, NORMAL, CR, CG, CB = strip.at, strip.normal, strip.r, strip.g, strip.b
	local FAT, FN, FU, FV, FA, FB = foam.at, foam.normal, foam.u, foam.v, foam.a, foam.b
	local baseY, moreY, steep = line.y, line.up, max(b2, 0.3)
	local cover = (hull.deck + S.Over) * b2
	local studs, bows = F.Lace, self.reach
	-- its picture runs along her way and is drawn out by it; it stays in the water while she leaves it behind
	local stretched = studs * F.Drawn
	local ua, ub, va, vb, gone = a1 / studs, a3 / studs, c1 / stretched, c3 / stretched, self.run / stretched % 1
	local lift, foamLift = S.Lift, S.Lift + S.FoamLift
	local r0, g0, b0, tones = 0, 0, 0, 0
	for h, middle in self.middles do
		local ring = self.rings[h]
		local m = ring.m
		local K, SIDE, SHARE, ENDS, WALK, Z = ring.k, ring.side, ring.share, ring.ends, ring.walk, ring.z
		local LOW, MORE, SLANT, SLANTMORE, UP = ring.low, ring.more, ring.slant, ring.slantMore, ring.up
		local PX, PZ, DX, DZ = ring.px, ring.pz, ring.dx, ring.dz
		local taken = ring.taken
		ring.level, ring.plank = ring.level or zeros(m), ring.plank or zeros(m)
		ring.outer = ring.outer or zeros(m)
		local own = (h - 1) * m * solid
		for i = 1, m do
			local side, share, up = SIDE[i], SHARE[i], UP[i]
			local f = clamp((up - baseY) / moreY, -1, 1.6)
			local off = middle + side * max(LOW[i] + MORE[i] * f, 0.3) * WALK[i]
			local z = Z[i]
			PX[i], PZ[i] = a1 * off + b1 * up + c1 * z, a3 * off + b3 * up + c3 * z
			ring.plank[i] = y0 + a2 * off + b2 * baseY + c2 * z
			-- outwards: square to her side, fanned round at the ends
			local grow = SLANT[i] + SLANTMORE[i] * f
			local q = sqrt(1 + grow * grow)
			local oa, ob = side / q * share, -grow / q * share + (1 - share) * ENDS[i]
			local dx, dz = a1 * oa + c1 * ob, a3 * oa + c3 * ob
			q = max(sqrt(dx * dx + dz * dz), 1e-3)
			DX[i], DZ[i] = dx / q, dz / q
		end
		-- the sea is asked at a few rows, each time at every other place; the places between keep how far they differ from their neighbours
		local slot, MOVED = 0, ring.moved
		for r = 2, R do
			if r > 2 and r < solid then
				continue
			end
			slot += 1
			local d = rows[r]
			local o = (slot - 1) * m
			local Y, X, Q, EY, EX, EQ = taken.y, taken.x, taken.z, taken.dy, taken.dx, taken.dz
			local paints = r <= solid
			local row = own + (r - 1) * m
			-- farther out the sea is asked row by row in turn; meanwhile a row goes up and down with the one at the strip's edge. The last is always clear and needs no asking
			if r == R and r > solid or r > solid and not all and (r + turn) % 2 == 0 then
				local from = r == R and o - m or o
				for i = 1, m do
					Y[o + i], X[o + i], Q[o + i] = Y[from + i] + (r == R and 0 or MOVED[i]), X[from + i], Q[from + i]
				end
				continue
			end
			if slot == 2 and not all then
				for i = 1, m do
					MOVED[i] = -Y[o + i]
				end
			end
			for i = all and 1 or 1 + turn, m, all and 1 or 2 do
				local x, z = x0 + PX[i] + DX[i] * d, z0 + PZ[i] + DZ[i] * d
				local y, rx, rz, cr, cg, cb = drawn(x, z)
				if not y then
					self.first = true
					return false
				end
				Y[o + i], X[o + i], Q[o + i] = y, rx - x, rz - z
				if paints then
					CR[row + i], CG[row + i], CB[row + i] = cr, cg, cb
					if slot == 2 then
						r0, g0, b0, tones = r0 + cr, g0 + cg, b0 + cb, tones + 1
					end
				end
			end
			if not all then
				for i = 2 - turn, m, 2 do
					local a, b = o + (i - 2) % m + 1, o + i % m + 1
					if r == 2 and K[i] < bows then -- what she throws hangs on how fast the sea comes up here: no guessing
						local x, z = x0 + PX[i] + DX[i] * d, z0 + PZ[i] + DZ[i] * d
						local y, rx, rz = drawn(x, z)
						if not y then
							self.first = true
							return false
						end
						Y[o + i], X[o + i], Q[o + i] = y, rx - x, rz - z
						continue
					end
					Y[o + i], X[o + i], Q[o + i] = (Y[a] + Y[b]) * 0.5 + EY[o + i], (X[a] + X[b]) * 0.5 + EX[o + i], (Q[a] + Q[b]) * 0.5 + EQ[o + i]
				end
			end
			if slot == 2 and not all then
				for i = 1, m do
					MOVED[i] += Y[o + i]
				end
			end
			for i = all and 1 or 1 + turn, m, all and 1 or 2 do
				local a, b = o + (i - 2) % m + 1, o + i % m + 1
				EY[o + i], EX[o + i], EQ[o + i] = Y[o + i] - (Y[a] + Y[b]) * 0.5, X[o + i] - (X[a] + X[b]) * 0.5, Q[o + i] - (Q[a] + Q[b]) * 0.5
			end
			if paints and slot == 2 then
				for s = 3, solid - 1 do -- the rows between take a share of both
					local t, c, c0, c2_ = mid[s], own + (s - 1) * m, own + m, row
					for i = all and 1 or 1 + turn, m, all and 1 or 2 do
						CR[c + i], CG[c + i], CB[c + i] = CR[c0 + i] + (CR[c2_ + i] - CR[c0 + i]) * t, CG[c0 + i] + (CG[c2_ + i] - CG[c0 + i]) * t, CB[c0 + i] + (CB[c2_ + i] - CB[c0 + i]) * t
					end
				end
				for i = all and 1 or 1 + turn, m, all and 1 or 2 do
					CR[own + i], CG[own + i], CB[own + i] = CR[own + m + i], CG[own + m + i], CB[own + m + i]
				end
			end
		end
		local Y, X, Q = taken.y, taken.x, taken.z
		for i = 1, m do
			ring.level[i] = Y[i]
			ring.outer[i] = Y[min(slot - 1, 2) * m + i]
		end
		pushes(self, h, dt)
		-- where every corner stands now. The sea about her piles up where she rubs
		local PILE, PUSH_ = ring.pile, ring.push
		local rises, mostPile = min(dt * W.Rises * 0.5, 1), W.PileMost * size
		local ownF = (h - 1) * m * (R - 1)
		local laps = W.Laps * slow
		for i = 1, m do
			local p = PUSH_[i]
			PILE[i] += ((p > laps and min(p * p * W.Pile + 0.05 * p, mostPile) or 0) - PILE[i]) * rises
			local pile = PILE[i]
			local px, pz, dx, dz = PX[i], PZ[i], DX[i], DZ[i]
			local a, b = Y[i] - y0, Y[m + i] - y0
			local off = (ring.plank[i] - y0 - b2 * baseY)
			local cap = off + cover
			UP[i] = clamp((a + pile - off) / steep, -40, 40)
			local d = rows[1]
			local y = min(a + pile, cap)
			AT[own + i] = vec(px + dx * d, y - S.Under + lift, pz + dz * d)
			d = rows[2]
			AT[own + m + i] = vec(px + dx * d, y + lift, pz + dz * d)
			local rx, rz, rx2, rz2 = X[i], Q[i], X[m + i], Q[m + i]
			FAT[ownF + i] = vec(px + dx * d, y + foamLift, pz + dz * d)
			local ox, oz = px + dx * d + rx, pz + dz * d + rz
			FU[ownF + i], FV[ownF + i] = ox * ua + oz * ub, ox * va + oz * vb - gone
			for r = 3, solid - 1 do
				local t = mid[r]
				d = rows[r]
				y = a + (b - a) * t + pile * (1 - t * t)
				AT[own + (r - 1) * m + i] = vec(px + dx * d, y + lift, pz + dz * d)
				local c = ownF + (r - 2) * m + i
				FAT[c] = vec(px + dx * d, y + foamLift, pz + dz * d)
				ox, oz = px + dx * d + rx + (rx2 - rx) * t, pz + dz * d + rz + (rz2 - rz) * t
				FU[c], FV[c] = ox * ua + oz * ub, ox * va + oz * vb - gone
			end
			d = rows[solid]
			AT[own + (solid - 1) * m + i] = vec(px + dx * d, b + lift, pz + dz * d)
			local c = ownF + (solid - 2) * m + i
			FAT[c] = vec(px + dx * d, b + foamLift, pz + dz * d)
			ox, oz = px + dx * d + rx2, pz + dz * d + rz2
			FU[c], FV[c] = ox * ua + oz * ub, ox * va + oz * vb - gone
			for r = solid + 1, R do -- farther out only foam lies on the sea
				d = rows[r]
				c += m
				local o = (r - solid + 1) * m + i
				FAT[c] = vec(px + dx * d, Y[o] - y0 + foamLift * 2, pz + dz * d)
				ox, oz = px + dx * d + X[o], pz + dz * d + Q[o]
				FU[c], FV[c] = ox * ua + oz * ub, ox * va + oz * vb - gone
			end
		end
		-- which way each corner faces, for the light: half of them each time
		for r = 2, solid do
			local row = own + (r - 1) * m
			local o, n = r < solid and row + m or row, r > 2 and row - m or row
			for i = all and 1 or 1 + turn, m, all and 1 or 2 do
				local d = AT[row + i % m + 1] - AT[row + (i - 2) % m + 1]
				local e = AT[o + i] - AT[n + i]
				local v = vector.cross(d, e)
				local y = v.y
				local q = vector.magnitude(v)
				if q > 1e-4 then
					v = v / (y < 0 and -q or q)
					NORMAL[row + i] = v
					if r == 2 then
						NORMAL[own + i] = v
					end
					FN[ownF + (r - 2) * m + i] = v
					for out = r == solid and solid + 1 or R + 1, R do
						FN[ownF + (out - 2) * m + i] = v
					end
				end
			end
		end
		-- the foam: made where she rubs and where thrown water lands, carried aft along her, spread outwards, and gone after a while
		local FOAM, GAP, WAVE = ring.foam, ring.gap, ring.wave
		local fade, spread = exp(-dt / (F.Lasts * slow)), min(F.Spread * dt, 0.3)
		local froth, lands, rubs = F.Froth * self.tame * dt, F.Lands * dt, self.weight * min(way * F.Rubs, 0.8) * dt
		local first = (h - 1) * 2
		for way_ = 1, 2 do
			local g = self.waves[first + way_]
			local P, AGE, TIP = g.p, g.age, g.tip
			for j = ring.half, 1, -1 do
				local i = way_ == 1 and j or m + 1 - j
				local before = way_ == 1 and i - 1 or i + 1
				local carried = min(way * dt / GAP[i], 1)
				local p = PUSH_[i]
				local tip, hit = 0, 0
				local w = WAVE[i]
				if w > 0 and TIP and P[w] > 2 and AGE[w] > 3 and AGE[w] < LAST - 3 then
					tip, hit = TIP[w], lands * P[w]
				end
				local inner = 0
				for r = 2, R do
					local c = (r - 1) * m + i
					local f = FOAM[c]
					local from = j > 1 and FOAM[(r - 1) * m + before] or 0
					f += (from - f) * carried
					f += (inner - f) * spread
					if r <= 3 then
						f += p * froth + rubs
					end
					if hit > 0 then
						local near = 1 - abs(rows[r] - tip) / F.Mark
						if near > 0 then
							f += hit * near
						end
					end
					f = min(f * fade, 1.25)
					FOAM[c] = f
					local bare = j <= ring.fan + 6 and 1 / (1 + PILE[i] * PILE[i] * 0.6) or 1 -- the swell that stands before her stem is clear water
					inner = f
					local o = ownF + (r - 2) * m + i
					if r < R then
						if r > 2 and f > 0.06 then -- the farther from her the more it is torn, in patches that stay in the water
							f -= F.Torn * (r - 2) / (R - 2) * clamp(0.5 + 1.4 * noise(FV[o] * 11, FU[o] * 9, 4.4), 0, 1)
						end
						FA[o], FB[o] = clamp((f - 0.5) * 1.5, 0, 0.9) * bare, clamp((f - 0.06) * 1.7, 0, 0.95) * bare
					end -- its outer rim is always clear
				end
			end
		end
	end
	if tones > 0 then
		local t, k = self.tone, all and 1 or 0.1
		t[1] += (r0 / tones - t[1]) * k
		t[2] += (g0 / tones - t[2]) * k
		t[3] += (b0 / tones - t[3]) * k
	end
	self.first = false
	return true
end

-- Spray: a patch of it (kind 1) or a loose drop (2) leaves a place, counted in the world, and lands where the sea is now.
function HullWater.spray(self: any, x: number, y: number, z: number, vx: number, vy: number, vz: number, size: number, kind: number, ground: number)
	local d = self.drops
	if d.many == 0 then
		return
	end
	local i = d.next % d.many + 1
	d.next = i
	local life = (vy + sqrt(max(vy * vy + 2 * GRAVITY * max(y - ground, 0), 0))) / GRAVITY
	d.ground[i] = ground
	d.x[i], d.y[i], d.z[i], d.vx[i], d.vy[i], d.vz[i], d.born[i], d.life[i], d.size[i], d.kind[i] = x, y, z, vx, vy, vz, self.time, min(life + 0.1, 2.2 * self.slow), size, kind
	d.last = max(d.last, self.time + d.life[i])
end

function HullWater.dip(self: any, x: number, y: number, z: number, power: number)
	if power > 0.4 then
		for _ = 1, 2 do
			self:spray(x, y, z, (roll(self) - 0.5) * 6, (4 + 5 * roll(self)) * power, (roll(self) - 0.5) * 6, 0.5 + 0.5 * roll(self), 1, y)
		end
	end
end

-- Where the wave stands that she throws aside on one side.
local function wave(self: any, q: number, dt: number): number
	local g = self.waves[q]
	local ring, n = g.ring, #g.p
	local P, AGE, SPOT, ALONG, gap = g.p, g.age, g.spot, g.along, g.gap
	local TIP = g.tip or zeros(n)
	g.tip = TIP
		local PUSHED, slow, size, way = ring.push, self.slow, self.size, self.way
	local great = self.set == 2
	local fell, live = 0, false
	-- the slices stand still in the sea while she runs past them: at every gap a new one is cut at her stem and the last is let go
	g.gone += way * dt
	while g.gone >= gap do
		g.gone -= gap
		table.move(P, 1, n - 1, 2)
		table.move(AGE, 1, n - 1, 2)
		P[1], AGE[1] = 0, LAST
	end
	local part, farthest = g.gone / gap, ring.half - 1.001
	local head, step = g.turn == 1 and 1 or ring.m, g.turn
	for j = n, 1, -1 do
		local spot = min(SPOT[j] + (SPOT[min(j + 1, n)] - SPOT[j]) * part, farthest)
		local f = spot % 1
		local i = head + step * (spot - f)
		local p = (PUSHED[i] + (PUSHED[i + step] - PUSHED[i]) * f) / slow
		p = min(p * (F.Strong - F.Tamer * p), F.Most)
		local now, age = P[j], AGE[j]
		local free = max((age - HELD + 1) / FREE, 0) -- 0 while it is held, 1 when all of it is down
		local grows = (HELD - 1) / (WaveShapes.Hold(now) * slow * F.Rises) * dt
		if p > F.Least and p >= now * 0.97 * (1 - free) then
			if free > 0.3 or now < F.Least then
				P[j], AGE[j] = p, 0 -- what was there has nearly landed: fresh water goes up
			else
				P[j] = now + (p - now) * min(dt * (p > now and 25 or 2), 1)
				AGE[j] = free > 0 and age - (age - HELD + 1) * min(dt * 6, 1) or min(age + grows, HELD - 1)
			end
			live = true
		elseif now > F.Least and age < LAST then
			local later = min(age + (age < HELD - 1 and grows or FREE / (WaveShapes.Lasts(min(now, MOST), great) * slow * F.Falls) * dt), LAST)
			if age < F.Landed and later >= F.Landed then
				fell += min(now / 22, 1.3)
			end
			AGE[j] = later
			live = true
		else
			P[j], AGE[j] = 0, LAST
		end
	end
	if not live then
		g.awake = false
		return 0
	end
	g.awake = true
	local OUT, HIGH, STATE, MUCH = WaveShapes.out[self.set], WaveShapes.high[self.set], WaveShapes.state[self.set], WaveShapes.much[self.set]
	local AT, U, V, A, B, WHITE = g.at, g.u, g.v, g.a, g.b, g.w
	local heave = 1 + F.Heaves * self.dug[q] * self.weight -- a bow that plunges hard throws higher
	local y0, lace = self.pose.y, F.Lace * 0.5 * size ^ 0.5
	local turned = (self.run / lace) % 1
	local widest = self.rows[min(self.R, self.solid + 1)]
	local LEVEL, OUTER, PILE, PX, PZ, DX, DZ = ring.level, ring.outer, ring.pile, ring.px, ring.pz, ring.dx, ring.dz
	local low = self.lean[q]
	for j = 1, n do
		local spot = min(SPOT[j] + (SPOT[min(j + 1, n)] - SPOT[j]) * part, farthest)
		local f = spot % 1
		local i = head + step * (spot - f)
		local i2 = i + step
		local px, pz = PX[i] + (PX[i2] - PX[i]) * f, PZ[i] + (PZ[i2] - PZ[i]) * f
		local sea = LEVEL[i] + PILE[i] + (LEVEL[i2] + PILE[i2] - LEVEL[i] - PILE[i]) * f - y0
		local o = (j - 1) * ACROSS
		local p, age = P[j], AGE[j]
		if p < F.Least or age >= LAST - 0.5 then
			local hidden = vec(px, sea - 1.5 * size, pz)
			for c = o + 1, o + ACROSS do
				AT[c], A[c], B[c] = hidden, 0, 0
			end
			TIP[j] = 0
			continue
		end
		-- evened out against the slices beside it, so that her lip is a line and not a row of teeth
		local l1, l2 = max(j - 1, 1), min(j + 1, n)
		if P[l1] < F.Least then
			l1 = j
		end
		if P[l2] < F.Least then
			l2 = j
		end
		p, age = p * 0.5 + (P[l1] + P[l2]) * 0.25, age * 0.5 + (AGE[l1] + AGE[l2]) * 0.25
		local dx, dz = DX[i] + (DX[i2] - DX[i]) * f, DZ[i] + (DZ[i2] - DZ[i]) * f
		local slope = (OUTER[i] + (OUTER[i2] - OUTER[i]) * f - y0 - sea) / widest
		-- between which throws and which pictures of them it lies
		local l = 1
		while l < #PUSH - 1 and PUSH[l + 1] < p do
			l += 1
		end
		local fp = clamp((p - PUSH[l]) / (PUSH[l + 1] - PUSH[l]), 0, 1)
		local a0 = min(floor(age), LAST - 1)
		local fa = age - a0
		local w1, w2, w3, w4 = (1 - fp) * (1 - fa), (1 - fp) * fa, fp * (1 - fa), fp * fa
		local i1 = ((l - 1) * FRAMES + a0) * ACROSS
		local s2, s3 = i1 + ACROSS, i1 + FRAMES * ACROSS
		local s4 = s3 + ACROSS
		-- no wave is even: it goes in broad tongues, which stand still in the sea while she runs past
		local place = (ALONG[j] + g.gone - self.run) / size
		local wild = 1 + 0.5 * noise(place * 0.1, g.seed, 0.5) + 0.1 * low
		local tongue = F.Tongues * noise(place * 0.24, g.seed, 7.5)
		local fade = min((n - j + 1 - part) / 4, 1) * clamp((LAST - age) / 4, 0, 1) * ((l1 == j or l2 == j) and 0.1 or 1)
		local u = (ALONG[j] + g.gone) / lace - turned
		local pale, older = 1 / (F.Pales * p * size), max(age - HELD, 0) * 0.08
		local start, tip = (j - 0.8 + part) / 2.2, 0 -- its foremost end is ragged
		for c = 1, ACROSS do
			local q1, q2, q3, q4 = i1 + c, s2 + c, s3 + c, s4 + c
			local t = wild + tongue * c
			local e = (OUT[q1] * w1 + OUT[q2] * w2 + OUT[q3] * w3 + OUT[q4] * w4) * size * t
			local up = HIGH[q1] * w1 + HIGH[q2] * w2 + HIGH[q3] * w3 + HIGH[q4] * w4
			up *= up > 0 and heave or 1
			WHITE[o + c] = clamp(0.1 + up * size * pale + older, 0, 1) -- clear green at its foot, white at its lip, white all through once it comes down
			local state = STATE[q1] * w1 + STATE[q2] * w2 + STATE[q3] * w3 + STATE[q4] * w4
			local much = min(MUCH[q1] * w1 + MUCH[q2] * w2 + MUCH[q3] * w3 + MUCH[q4] * w4, 1) * fade
			if start < 1.5 then
				much *= clamp(start + 0.9 * noise(c * 0.45, start * 2.5, g.seed) * min(start * 4, 1), 0, 1)
			end
			local k = o + c
			AT[k] = vec(px + dx * e, sea + slope * (e < widest and e or widest) + (up > 0 and up * t or up) * size, pz + dz * e)
			U[k], V[k] = u, e / lace
			-- torn below 0.4: the water itself goes, its foam stays in webs and then goes too; from there to 1 it is whole and less and less white
			local lip = clamp((ACROSS - c) * 0.22 - older * 0.7 + 0.5 * noise(place * 0.8, c * 0.3, g.seed + 3), 0, 1) -- its rim is never a cut edge, and wears away while it falls
			local thin = clamp(0.5 + 1.3 * noise(place * 0.45, c * 0.4, g.seed), 0.1, 1) -- clear in some places, hardly there in others, never one pane
			B[k] = much * lip * thin * (state > 0.45 and 0.8 or state > 0.1 and (state - 0.1) * 2.28 or 0)
			A[k] = much * (0.04 + 0.96 * lip) * (0.3 + 0.7 * WHITE[k]) * (state < 0.25 and 0.4 + state * 2.4 or state < 0.38 and 1 or max(1 - (state - 0.38) * 2.8, 0))
			tip = e
		end
		TIP[j] = tip
		-- its lip crumbles into patches of spray
		if age > 2 and age < LAST - 5 and p > F.Crumbles and roll(self) < F.Crumbs * dt * p / 23 * (1 + 2 * self.weight) then
			local k = o + 5 + floor(roll(self) * 5)
			local v, r1 = AT[k], roll(self)
			self:spray(self.pose.x + v.x, y0 + v.y, self.pose.z + v.z, dx * p * slow * 0.45 * (0.6 + r1), (2 + 7 * r1) * slow * (age < HELD and 1.6 or 0.5), dz * p * slow * 0.45 * (0.6 + r1), (1.2 + 1.8 * r1) * self.grain * (1 + self.weight), 1, y0 + sea)
		end
	end
	return fell
end

-- Where a great bow digs in, white water goes up over her rail, on both sides of her stem.
local function plume(self: any, q: number, dt: number)
	local hard = max(self.dug[q] - W.Plume[9], 0) / (1 - W.Plume[9]) * self.weight
	self.owed[q] = hard > 0 and min(self.owed[q] + F.Plume * self.drops.many * hard * dt, 12) or 0
	local g, slow = self.waves[q], self.slow
	local ring = g.ring
	while self.owed[q] >= 1 do
		self.owed[q] -= 1
		local r1, r2, r3, r4 = roll(self), roll(self), roll(self), roll(self)
		local i = g.turn == 1 and ring.fan + 1 + floor(r1 * r1 * 6) or ring.m - ring.fan - floor(r1 * r1 * 6)
		local out = (r4 < W.Plume[8] and -0.5 or 0.4 + r2) * W.Plume[4] * slow
		local x, z, sea = self.pose.x + ring.px[i] + ring.dx[i], self.pose.z + ring.pz[i] + ring.dz[i], ring.level[i]
		self:spray(x, sea, z, ring.dx[i] * out - self.c1 * self.way * 0.8, (W.Plume[2] * (0.5 + 0.7 * r2) + W.Plume[3] * r3 * hard) * slow, ring.dz[i] * out - self.c3 * self.way * 0.8, (W.Plume[5] + W.Plume[6] * r4 * r4) * 1.5 * self.grain, 1, sea)
	end
end

-- A great bow that plunges hard goes through the sea: a sheet of it climbs over her stem from side to side, hangs there a moment and comes down on her deck.
local function breaks(self: any, dt: number)
	local g = self.sheet
	if not g then
		return
	end
	local hard = (max(self.dug[1], self.dug[2] or 0) - F.Breaks[1]) / (1 - F.Breaks[1])
	if hard > 0 and self.way > 4 then
		if g.age > F.Breaks[4] then
			g.age, g.power = 0, hard
		elseif g.age < F.Breaks[2] then
			g.power = max(g.power, hard)
		end
	end
	g.age += dt / self.slow
	g.awake = g.age < F.Breaks[4]
	if not g.awake then
		return
	end
	local hull, line, size, age = self.hull, self.line, self.size, g.age
	local rise, sinks = smooth(age / F.Breaks[2]), smooth((age - F.Breaks[3]) / (F.Breaks[4] - F.Breaks[3]))
	local high = F.Sheet[1] * size * (0.55 + 0.45 * g.power) * rise * (1 - 0.85 * sinks)
	local ahead = F.Sheet[3] * size
	local far = ahead + F.Sheet[2] * size * (0.35 + 0.65 * smooth(age / F.Breaks[3])) + sinks * 9 * size -- how far aft it reaches
	local a1, a2, a3, b1, b2, b3, c1, c2, c3 = self.a1, self.a2, self.a3, self.b1, self.b2, self.b3, self.c1, self.c2, self.c3
	local AT, U, V, A, B, WHITE, wide = g.at, g.u, g.v, g.a, g.b, g.w, g.wide
	local rail, deck, lace = line.y + self.rail, hull.deck + 0.4, F.Lace * 0.5
	local gone = self.run / lace % 1
	local there = rise * (1 - sinks * sinks)
	for r = 0, g.rows - 1 do
		local v = r / (g.rows - 1)
		local z = line.bow - ahead + far * v
		local half = at(line.high, (z - line.bow) / self.long)
		if z < line.bow then
			half *= max(1 - (line.bow - z) / (ahead * 1.6), 0.3)
		end
		local climbs = smooth(v / 0.3)
		local floor_ = line.y + (rail - line.y) * climbs + (deck - rail) * smooth((v - 0.45) / 0.55)
		local arch = sin(math.pi * v ^ 0.75)
		local covered = g.roof * smooth((v - 0.12) / 0.4)
		local torn = 0.5 + 0.9 * noise(v * 3, g.seed, self.time * 0.6)
		for i = 1, wide do
			local a = (i - 1) / (wide - 1) * 2 - 1
			local over = max(abs(a) - 0.7, 0) / 0.3 -- its outer edges hang over her rails into the wave beside her, so that nothing gapes there
			local x = a * (half + F.Sheet[4] * size * over)
			local lump = noise(a * 2.3 + g.seed, v * 2.6 - age * 0.8, 3.3)
			local y = floor_ + covered * (1 - 0.85 * a * a) + high * arch * (1 - 0.3 * a * a) * (1 + 1.1 * lump) - (floor_ - line.y) * 0.75 * over * over
			local c = r * wide + i
			AT[c] = vec(a1 * x + b1 * y + c1 * z, a2 * x + b2 * y + c2 * z, a3 * x + b3 * y + c3 * z)
			U[c], V[c] = x / lace, z / lace * 0.6 - gone
			local edge = (1 - (g.roof > 0 and 0.3 or 0.8) * over) * smooth(min((v - (g.roof > 0 and 0.04 or 0.16)) * 3, -- where it climbs steeply before her stem only spray shows
				 (1 - v) * 1.8, (1 - abs(a)) * 1.9, 0.9) + lump * 0.9 - 0.12) * (r > 0 and r < g.rows - 1 and i > 1 and i < wide and 1 or 0)
			local white = clamp(0.15 + arch * 0.9 + lump * 0.5 + sinks, 0, 1)
			WHITE[c] = white
			local shreds = noise(a * 4.5 + g.seed, v * 4 - age * 1.2, 8.1)
			B[c] = there * edge * clamp(0.6 + shreds * 1.6 - sinks * (0.5 + torn), 0, 1) * 0.55
			A[c] = there * edge * clamp(white * 1.25 - 0.1 + shreds * 1.3 - sinks * (0.3 + torn), 0, 1)
		end
	end
	if self.green and age > F.Breaks[2] and age < F.Breaks[4] then
		self.green:pour(line.bow - ahead + far * 0.85, F.Breaks[5] * g.power * dt * self.shed)
	end
end

-- Green water on her deck, and what runs off it over her low side. Nothing at all is done while she is dry.
local function aboard(self: any, dt: number)
	local green, deck, spill, pose = self.green, self.deck, self.spill, self.pose
	local hit = 0
	if green then -- thrown water that comes down on her own deck
		local ring = self.rings[1]
		for i = ring.fan + 1, ring.half do
			local p = max(ring.push[i], ring.push[ring.m + 1 - i]) / self.slow - W.Over
			if p > 0 and (pose.u or 0) > 2 then
				green:pour(ring.z[i], p * dt * F.Pours * self.shed)
				hit = p
			end
		end
	end
	if green and (self.over > 0 or green.full > 0 or hit > 0 or green.wet > 0) then
		local level, m = self.rings[1].level, self.rings[1].m
		local spot = deck.spot
		green.shed = self.shed
		green:step(pose, function(_: number, _: number, r: number): number
			local i = spot[r]
			return (level[i] + level[m + 1 - i]) * 0.5
		end, dt)
		self.full = max(self.full, green.full)
		deck.awake = green.full > 0.02 or green.wet > 0
		if deck.awake then
			green:lay()
			local AT, X, Y, Z, WHITE, MUCH, U, V, A, B, U0, V0 = deck.at, green.x, green.y, green.z, green.white, green.much, deck.u, deck.v, deck.a, deck.b, green.u, green.v
			local THIN, DAMP, SHADE, cols = green.thin, green.damp, deck.s, green.cols
			local x0, y0, z0, lace = pose.x, pose.y, pose.z, F.Lace * 0.5
			local turned, turnedAt = floor(U0[1] / lace), green.run / green.gap * 0.55 -- it runs along with the water
			for c = 1, deck.corners do
				AT[c] = vec(X[c] - x0, Y[c] - y0, Z[c] - z0)
				U[c], V[c] = V0[c] / lace, U0[c] / lace - turned
				-- a thin sheet hardly hides the boards; where it has run off they stay dark and shine until they are dry
				local row, col = (c - 1) // cols, (c - 1) % cols
				local much, thin, damp = MUCH[c], THIN[c], DAMP[row + 1]
				-- torn, and soft at all its ends: the boards' own edge is never the water's
				local ends = min(col, cols - 1 - col, row, 2) * 0.5
				local torn = clamp(ends * 1.1 + 1.3 * noise(row * 0.55 - turnedAt, col * 0.8, 2.7) - 0.15, 0, 1)
				B[c], A[c] = max(max(much * 0.88, thin * 0.5) * torn, damp * F.Damp * min(ends + 0.3, 1)), max(much, thin * 0.7) * WHITE[c] * torn * F.Milk
				SHADE[c] = F.Dark + (1 - F.Dark) * max(much, thin * 0.75)
			end
		end
	elseif deck then
		deck.awake = false
	end
	self.full = max(self.full - dt / W.Drain, clamp(self.over / (self.hull.beam * 0.2) + max((pose.dig or 0) - 0.5, 0), 0, 1))
	spill.awake = self.full > 0.06
	if not spill.awake then
		return
	end
	local AT, U, V, A = spill.at, spill.u, spill.v, spill.a
	local P, line, slow, ring = F.Spills[self.level], self.line, self.slow, self.rings[1]
	local a1, a2, a3, b1, b2, b3, c1, c2, c3 = self.a1, self.a2, self.a3, self.b1, self.b2, self.b3, self.c1, self.c2, self.c3
	local y, tilt = self.hull.deck + 0.2, sin(pose.roll or 0) * 2.5
	local fall = sqrt(2 * max(self.hull.deck - line.y, 1) / GRAVITY)
	for side = 0, 1 do
		local turn = side * 2 - 1
		local strong = self.full * max(1 - turn * tilt, 0)
		for i = 1, P do
			local k = W.Runs[1] + (W.Runs[2] - W.Runs[1]) * (i - 1) / (P - 1)
			local flow = clamp(strong * (0.35 + 0.65 * max(cos(i * 2.1), 0)) * (1 + 0.8 * noise(i * 0.7, self.time * 0.9, turn)), 0, 1)
			local x, z = turn * (line.x + at(line.high, k) + 0.4), line.bow + self.long * k
			local px, py, pz = a1 * x + b1 * y + c1 * z, a2 * x + b2 * y + c2 * z, a3 * x + b3 * y + c3 * z
			local out = turn * (1.5 + 5 * flow) * slow
			for r = 0, 3 do
				local t = fall * r / 3
				local c = (side * 4 + r) * P + i
				AT[c] = vec(px + a1 * out * t, py - GRAVITY / 2 * t * t, pz + a3 * out * t)
				U[c], V[c], A[c] = i * 0.13, r * 0.16 - self.time * 0.9 % 1, flow * (r == 3 and 0.5 or 1)
			end
		end
	end
	if ring and self.drops.many > 0 and roll(self) < self.full * 6 * dt then
		local c = P * 2 + 1 + floor(roll(self) * (P - 1)) + (roll(self) < 0.5 and 4 * P or 0)
		local v = AT[c]
		self:spray(pose.x + v.x, pose.y + v.y, pose.z + v.z, 0, 0, 0, 0.8 * self.grain, 1, pose.y)
	end
end

local function patches(self: any, eye: any)
	local d = self.drops
	d.awake = d.last > self.time
	if not d.awake then
		return
	end
	local AT, U, V, A, WHITE, GROUND = d.at, d.u, d.v, d.a, d.w, d.ground
	local clears = 1 / (F.Clears * self.slow)
	local X, Y, Z, VX, VY, VZ, BORN, LIFE, SIZE, KIND = d.x, d.y, d.z, d.vx, d.vy, d.vz, d.born, d.life, d.size, d.kind
	local now, x0, y0, z0 = self.time, self.pose.x, self.pose.y, self.pose.z
	local ex, ey, ez, windX, windZ = eye.X - x0, eye.Y - y0, eye.Z - z0, self.windX * 0.2, self.windZ * 0.2
	local nowhere = vec(0, 0, 0)
	for i = 1, d.many do
		local c = (i - 1) * 4
		local t = now - BORN[i]
		if t >= LIFE[i] then
			if A[c + 1] ~= 0 then
				AT[c + 1], AT[c + 2], AT[c + 3], AT[c + 4] = nowhere, nowhere, nowhere, nowhere
				A[c + 1], A[c + 2], A[c + 3], A[c + 4] = 0, 0, 0, 0
			end
			continue
		end
		local vx, vy, vz = VX[i], VY[i] - GRAVITY * t, VZ[i]
		local x, y, z = X[i] - x0 + (vx + windX * t) * t, Y[i] - y0 + (VY[i] - GRAVITY / 2 * t) * t, Z[i] - z0 + (vz + windZ * t) * t
		local old = t / LIFE[i]
		local size = SIZE[i] * (0.55 + 0.9 * old)
		-- turned to the eye, drawn out along its way
		local look = vec(ex - x, ey - y, ez - z)
		local far = vector.magnitude(look)
		local fast = vec(vx, vy, vz)
		local speed = vector.magnitude(fast) + 0.1
		local across = vector.cross(fast, look)
		local wide = across * (size / (vector.magnitude(across) + 1e-3))
		local along = fast * (size * (1.25 + speed * 0.006) / speed)
		local p = vec(x, y, z)
		local a = far < 14 and 0 or old > 0.45 and 1 - (old - 0.45) / 0.55 or 1
		AT[c + 1], AT[c + 2], AT[c + 3], AT[c + 4] = p - wide + along, p + wide + along, p - wide - along, p + wide - along
		if A[c + 1] == 0 or t < 0.1 then -- which of the four pictures it wears
			local u0, v0 = i % 2 * 0.5, KIND[i] == 1 and floor(i / 2) % 2 * 0.5 or 0
			U[c + 1], U[c + 2], U[c + 3], U[c + 4] = u0 + 0.01, u0 + 0.49, u0 + 0.01, u0 + 0.49
			V[c + 1], V[c + 2], V[c + 3], V[c + 4] = v0 + 0.01, v0 + 0.01, v0 + 0.49, v0 + 0.49
			d.fresh = true
		end
		a = max(a, 0.004)
		local foot = y0 + y - GROUND[i]
		for k = c + 1, c + 4 do
			local white = clamp(0.12 + (foot + (AT[k].y - y) * 0.8) * clears, 0, 1)
			WHITE[k], A[k] = white, a * (F.Foot + (1 - F.Foot) * white)
		end
	end
end

-- Everything that leaves the sea. Second half of a step, after :sea(), best in the frame after it.
function HullWater.fly(self: any, eye: any, dt: number)
	if not self.pose or self.first then
		return
	end
	local fell = { 0, 0 }
	local busy = false
	for q in self.waves do
		fell[(q - 1) % 2 + 1] += wave(self, q, dt)
		if self.weight > 0 then
			plume(self, q, dt)
		end
		busy = busy or self.waves[q].awake
	end
	breaks(self, dt)
	aboard(self, dt)
	patches(self, eye)
	local n = #self.waves[1].p
	-- turn 1 is her starboard side (+x)
	self.star = max(self.star * exp(-dt / 0.9), clamp(fell[1] * 3 / n, 0, 1))
	self.port = max(self.port * exp(-dt / 0.9), clamp(fell[2] * 3 / n, 0, 1))
	self.busy = busy or self.spill.awake or self.drops.awake or self.deck ~= nil and self.deck.awake or self.sheet ~= nil and self.sheet.awake
end

-- Where a corner of the sea's own grid has to go so that it stays under the strip and out of the hull.
function HullWater.press(self: any, x: number, z: number, y: number): number
	local pose, line = self.pose, self.line
	if not pose then
		return y
	end
	local lx, ly, lz = ShipSim.toShip(pose, x, y, z)
	local k = (lz - line.bow) / self.long
	local low, high = at(line.low, k), at(line.high, k)
	local half = max(low + (high - low) * clamp((ly - line.y) / line.up, -1, 1.6), 0.3)
	local past = max(-k, k - 1, 0) * self.long
	for _, middle in self.middles do
		local out = max(abs(lx - middle) - half, 0)
		if out * out + past * past < S.Press * S.Press then
			return min(y - S.Lower, out == 0 and past == 0 and y - ly + self.hull.deck - S.Lower or y)
		end
	end
	return y
end

return HullWater
]=] },
	{ "ReplicatedStorage.Ships", "WaveShapes", [=[
--!strict
-- Purpose: how a wave thrown aside by a hull flies and falls, recorded from BowWave by model/wave_shapes.lua (made, not written: run that again after a change there).
-- Dependencies: none.
-- Public: Push = throws recorded (studs/s, for 100 studs of hull), Held and Free = pictures while she pushes and after, Hold(push) = seconds the first take, Lasts(push, great) = seconds of the rest, Across = corners from the plank outwards, .out .high .state .much [set] = flat lists, set 1 a light hull, 2 a great one.
local WaveShapes = { Push = { 2, 5, 9, 15, 23, 33, 46, 60 }, Held = 7, Free = 18, Across = 11, out = {}, high = {}, state = {}, much = {} } :: any

function WaveShapes.Hold(push: number): number
	return math.min(0.2 + push * 0.018, 1)
end

function WaveShapes.Lasts(push: number, great: boolean): number
	return 0.25 + push * 0.042 * (great and 0.9 or 1)
end

local LETTERS = "#$%&()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{|}~"
local ROWS = {
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#x~#$D#x~#$a#x~#$}#x~#%>#w~#%Z#w~#%w#w~#&9#w~#&U#w~##J#w~##g#x~#$(#x~#$C#x~#$`#x~#$|#x~#%>#w~#%Z#w~#%w#w~#&8#w~#&T#w~##J#w~##f#x~#$&#x~#$B#y~#$_#x~#${#x~#%=#x~#%Y#w~#%v#w~#&7#w~#&S#w~##J#w~##f#x~#$%#y~#$A#y~#$^#y~#$z#x~#%;#x~#%W#w~#%t#w~#&6#w~#&R#w~##J#w~##f#x~#$$#y~#$@#z~#$]#z~#$y#y~#%:#x~#%V#w~#%s#w~#&4#w~#&P#w~##J#w~##f#x~#$%#x~#$A#y~#$^#y~#$z#x~#%;#x~#%W#w~#%t#w~#&5#w~#&Q#w~##J#w~##f#w~#$&#w~#$B#w~#$_#w~#${#w~#%<#w~#%Y#w~#%v#w~#&7#w~#&S#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%>#w~#%Z#w~#%w#w~#&8#w~#&T#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~#",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##e#y~#$$#|~#$?#~~#$Z#~~#$v#|~#%6#{~#%Q#z~#%n#y~#&/#y~#&K#x~##J#w~##`$$~##t$.~#$.$7~#$A$8~#$S$4~#$g$0~#${$,~#%8$)~#%P$%~#%j#~~##J#w~##[$-~##m$>~##~$N~$$1$R~$$=$O~$$H$M~$$U$I~#$e$D~#$s$>~#%&$9~##J#w~##]$2~##o$G~#$#$X~$$3$e~%$B$p~&$O$i~&$[$b~%$j$Y~$$z$P~$%/$H~##J#w~##a$:~##x$Z~$$3$|~*$E%(~+$V$}~*$i$p~($|$c~%%8$T~$%T$E~#%t$5~##J#w~##b$=~##x$b~%$3%*~+$I%8~2$^%3~0$q%$~+%+$p~(%C$^~%%b$I~$&.$4~##J#w~##a$<~##v$`~%$1%(~+$F%>~6$Z%<~4$n%/~.%&$z~)%>$g~&%Z$Q~$%|$;~##J#w~##`$;~##u$^~%$0%%~*$E%=~5$X%>~5$m%3~0%%%#~*%<$k~&%W$S~$%y$:~##J#w~##`$9~##v$Z~$$0$}~*$E%:~3$Y%=~5$m%4~1%%%#~*%<$i~&%Y$N~$%~$2~##J#w~##a$7~##w$W~$$2$x~)$G%5~1$[%9~2$p%0~/%($x~)%A$]~%%e$?~#&;#z~##J#w~##_$2~##r$J~$$+$g~%$?$~~*$R%8~1$d%2~/$u%%~,%+$l~&%C$P~$%_$2~##J#w~##]$-~##o$>~#$$$T~$$7$k~%$I$|~*$Z%2~/$i%&~,$w$w~)%-$_~%%>$F~##J#w~##_$,~##s$<~#$,$P~$$@$f~%$S$r~($g%#~*$v$i~&%)$S~$%K$8~#%m#x~##J#w~##^$(~##q$3~#$*$@~#$=$O~$$P$_~$$a$Y~$$q$T~$%+$G~$%E$2~#%`#x~##J#w~##]#~~##p$+~#$&$2~#$9$:~#$L$C~#$_$L~$$r$L~$%+$<~#%@$-~#%T#x~##J#w~##c#|~##|$$~#$9$)~#$Q$(~#$k$#~#%(#{~#%B#x~#%_#x~#%|#x~#&=#w~##J#w~##g#w~#$(#x~#$D#x~#$a#x~#$}#w~#%>#w~#%Z#w~#%x#w~#&9#w~#&U#w~##J#w~##g#x~#$(#x~#$D#y~#$a#y~#$}#x~#%>#x~#%Z#w~#%w#w~#&8#w~#&T#w~##J#w~##g#x~#$(#x~#$D#y~#$a#y~#$}#x~#%>#x~#%Z#w~#%w#w~#&8#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~#",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##_$&~##s$1~#$,$;~#$>$<~#$N$9~#$`$5~#$r$2~#%-$/~#%B$,~#%X$)~##J#w~##c$?~##z$`~%$5${~*$G$~~*$X$u~($l$k~&%$$`~%%<$U~$%V$J~$%t$@~##J#w~##d$K~$#}%$~+$;%H~=$U%M~A$p%A~8%0%2~/%L$|~*%l$i~&&4$T~$&d$>~##J#w~##|$ku&$9%Gx;$P%p|g$m%j~a%/%T~H%M%@~7%m%.~-&2$q~(&W$V~$(4$9~##J#w~##y${u*$=%WuK$Y&&zx$w&1~~%<%n~g%^%R~G&$%:~3&H${~*&t$Y~$(Z$2~##J#w~##m$px($4%UrI$U&+uz$w&P}~%>&3~~%c%i~a&-%H~?&U%*~-(($^~%(t$,~##J#w~##k$nz($0%TsI$Q&*rz$t&Wz~%;&L~~%_%|~u&(%V~L&O%6~2&{$j~&(c$3~##J#w~##k$mz($0%StH$Q&)qy$t&Tx~%;&]~~%^&.~}&%%`~V&K%;~5&w$k~&(`$-~##J#w~##k$k{&$1%PuE$R&%pw$u&Pv~%<&j~~%]&7~~&#%e~]&H%<~6&r$g~&(f$#~##J#w~##l$f{&$2%Kv@$R%zpr$v&Gt~%>&m}~%]&>~~%|%g~`&D%:}5&n$[}%(~#w}##J#w~##j$Z|$$-%=x5$L%fs[$l&0q}%1&Qw~%O&S}~%j&*~{&+%U|L&K%&{,&{$4{##J#w~##j$S|$$.%3y0$N%YuN$n%}rt%3&Au~%Q&K|~%l&&~z&+%OyF&J$px((6#xx##J#w~##h$G|#$*$|z)$G%Dw9$e%bsU%%%}qt%D&;x~%`&E{~%u%muf&0%<u5&P$Hu$#J#w~##i$?}#$+$m{&$I%7x0$g%PuC%*%iq_%G&$wv%e&9w~%x%bqY&3%+q-&[$+q##J#w~##k$8}#$0$^{$$Q%&y*$q%@v5%6%TsG%S%iq_%q%xks&&%Bk;&>$Sk$(F#wk##J#w~##j$/}#$.$G{#$M$az%$m$zx)%1%4v.%J%Bp8%b%PkE%u%LgD&,%*f2&@$7f##J#wj##r$*b#$>$:^#$f$L[$%2$`Z%%L$s[(%c%)]+%v%7^1&)$w_*&B$N`$&k#w`##J#wb##p#y]#$:#|X#$`#~U#%*$$T#%O$(T#%b$8U#%u$IV$&/$GW#&F$1W#&^#wW##J#wZ##g#xW#$(#xS#$D#yP#$a#yN#$}#zN#%>#zM#%Z#zM#%w#yN#&7#xO#&S#wP##J#wR##g#xN#$(#xK#$D#yH#$a#zF#$}#zF#%=#{F#%Y#{F#%u#zF#&6#xG#&Q#wH##J#wJ##g#wG#$(#wC#$D#w@#$a#w?#$~#w?#%?#w>#%[#w>#%w#w?#&8#w?#&T#w@##J#wB##g#w?#$(#w<#$D#w8#$a#w7#$~#w7#%?#w7#%[#w7#%x#w7#&9#w8#&U#w8##J#w9##g#w6#$(#w3#$D#w0#$a#w.#$~#w.#%?#w.#%[#w.#%x#w.#&9#w/#&U#w/##J#w1##g#w.#$(#w+#$D#w(#$a#w&#$~#w&#%?#w&#%[#w&#%x#w&#&9#w&#&U#w&#",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##c$A~##z$b~%$5${~)$H$}~*$Y$u~($m$l~&%$$b~%%<$X~$%U$O~$%q$E~##J#w~##}$su($<%VxK$W%{}r$x%o~g%?%W~L%c%B~9&,%/~.&P$t~(&|$Z~$(]$@~##J#w~##q$~w,$;%kqa$_&Lw~%(&m~~%P&=~~%z%o~h&K%M~B&y%0~/(P$j~&):$@~##J#w~#$)%:p7$I&6l~$o&{r~%>(D|~%g&q~~&7&6~~&f%c~Y(<%=~6(q$p~()a$:~##J#w~##~%:s7$L&9k~$u(2m~%I(qy~%v(Q~~&D&]~~&v%y~s(O%Gz=)1$rz(*8$*z##J#w~#$+%Bp=$P&Hk~$|(>l~%O))r~&&)2}~&M(<~~&x&F~~(O%bwX)-%.r/)s$Er##J#w~#$2%LpE$W&Ok~%&(Fl~%U)5n~&/)G{~&T(X~~&|&[~~(O%nrg),%4k3)p$Fk##J#w~#$8%JpC$_&Ll~%,(Em~%[)0n~&7)Wy~&](u}~&~&op~(L%wcq)%%6c4)q$6c##J#w~#$?%Cq=$f&Dl~%2(>m~%b)&n~&;)Sv~&f)-t~(&&|i~(J%{Zu(|%1Y3)y#{Y##J#w~#$I%5r6$p&7m~%:(2m~%i(un~&B)Ep~&r)8g~(-(*^~(J%|Sv(z$yN.*C#wN##J#w~#$S$qt+$w%uom%>&in~%f(Rn~&9)(c~&l)9W~(/(WN~(A&OG~([%LCH)5$3C##J#w~#$Y$`u&%#%cqX%H&On~%p(7c~&B(fS~&t({E~(;(J:~(I&D7~(`%:7=)]#w7##J#w~#$Z$Mv$%#%Hs?%H&+lz%m&f_~&:(8Q~&g(XC~(8(R5~(N&m-~(Y%l,i(o$G,$#J#w~#$]$Dv$%)%7t4%P%mee%x&DV~&F&mH~&s(,9~(C((+~(^&J#~(f%F#C(x#x###J#w~#$_$8w#%,$zo*%T%N_C%}%vOn&K&;@~&x&P2~(H&W#~(j&+#|(r%*#3)q#w###J#w~#$]$*w#%)$Tk$%Q%$[+%y%CM9&D%]?P&m%l1c(:%w#o(a%m#f(|%=#8)+#}###J#w##$W#{##%*$7##%W$S#$&*$q#&&V%.#-&w%5#0(;%9#2(Z%;#4(x$~#*)5$@###J#w###h#w##$*#w##$G#w##$d#x##%$#z##%@#{##%]#|##%y#~##&:$$##&U$%###J#w###h#w##$*#w##$G#w##$e#x##%&#y##%C#z##%a#{##%}#|##&?#}##&[#~###J#w###h#w##$*#w##$G#w##$e#x##%&#x##%D#y##%b#z##&##z##&@#{##&^#|###J#w###h#w##$*#w##$G#w##$e#w##%&#w##%D#w##%b#w##&##w##&B#w##&`#w###J#w###h#w##$*#w##$G#w##$e#w##%(#w##%E#w##%c#w##&$#w##&B#w##&`#w###J#w###h#w##$*#w##$G#w##$f#w##%(#w##%E#w##%c#w##&$#w##&B#w##&`#w###J#w###h#w##$*#w##$H#w##$f#w##%(#w##%E#w##%c#w##&$#w##&C#w##&a#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##z$fv&$9%QyE$T%t}l$w%e~[%?%O~D%c%=~5&,%+~,&R$q~((#$[~$(^$E~##J#w~##u%;w8$C&7l~$o(+u~%?(U~~%n&h~~&D&,~|&{%Z~P(X%7~1)<$j~&*;$:~##J#w~#$$%MsE$U&]j~%)(ol~%c)gz~&4(}~~&e&q~~(F%~~w).%F|=)y$i|&+T#{|##J#w~#$-%WoM$b&xk~%=)7l~%z*Ao~&[*@~~(#(h~~(Z&P~~)E%ZtS*:$rq),3#xq##J#w~#$6%kmb$k(5k~%J)Ll~&1*Sm~&|+3y~(@)o~~(d(8|~)E&&g{*5%3a2+V#}a##J#w~#$=%zlr$s(Ek~%T)]l~&@*^n~(2+Eo~(k*qh~(y),d~)H&VS~*2%NJG+?$8J##J#w~#$3%jqa$q(9k~%U)^l~&G*cn~(B+Bc~)0+/N~)5)8O~)Y&MB~*I%8;5,K#w;##J#w~#$2%lvd$t(4l~%X)^l~&J*dn~(G+6W~)A+=;~)M)f9~)Z&m5~*=%=+:,B#w+##J#w~#$3%hx`$w(-o~%`)Nm~&L*_h~(I+.K~)I+.-~)r*-#~)b(2$~*-%A#?,D#w###J#w~#$2%ZzR$u&os~%])&n~&D*;j~(5*~Q~)0*v5~***W#~*1)7#~)x&I#~*M$4###J#w~#$5%RzJ${&`u~%f(lp~&O)xg~(=*uO~)7*f3~*.*3#~*^)4#~*9&N#~*B$%###J#w~#$8%I{A%%&Mv~%p(Pr~&^)Rf~(J*XN~)B*S3~*5)g#~*x(o#~*d&<#~*D$%###J#w~#$;%<|7%-&7x~%y(.t~&j)$j~(Y){O~)M*55~*>)A#~+,(?#~+:%x#t*P#x###J#w~#$>%,|.%2%uym&%&^u~&u(Fh~(h)2K~)Z)a1~*J(u#~+1&d#~+f%F#D*Q#w###J#w~#$;$k}&%,%NzC%x&$ww&h&Ua~(X(+D~)G(e+~*4(l#~*u&p#~+Q%X#R+e#{###J#w~#$7$J}$%#%$|*%l%It=&X%hV^(E&+;{)2&I#~)x&x#~*^&j#~+;%k#f+i$/###J#w~#$6$/}#$~$G{#%j$b_%&V$|C)(B%5(/).%D#9)r%W#K*U%y#r+.%O#L+n$:###J#w##$=#w##%1#x##&##x##&r#x##(f#x##)U#{##*=$(##*n$C##+>$H#$+g$)###J#w###j#x##$.#x##$M#y##$n#y##%2#z##%Q#z##%q#{##&5#|##&U#|##&u#}###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%V#w##%w#w##&<#w##&^#w##&~#w###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%V#w##%w#w##&<#w##&]#w##&}#w###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%V#w##%x#w##&=#w##&^#w##&~#w###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%W#w##%x#w##&=#w##&^#w##&~#w###J#w###k#w##$0#w##$P#w##$q#w##%7#w##%W#w##%x#w##&=#w##&^#w##&~#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##z%9s6$I&6q~$r(*{~%D&r~~%v&8~~&P%f~^(-%D~:(f%%~+)O$]~%*W$6~##J#w~#$6%mlf$g(:j~%?)_l~%{*hy~&L){~~&x(K~~(]&B~~)K%V|M*B${|*+j$.|##J#w~#$C&4j~%%(}j~%i*al~&U,;m~(C,]}~(S*H~~(z(H~~)m%}ww*t%(n,-4#xn##J#w~#$A&;m~%0):k~&#+2l~&|,tm~)(.1r~)G,Pq~)C)yw~)v&ee~+#%?U:-U#wU##J#w~#$S&bj~%E)lk~&?+fl~(C-In~)S.fb~*G.*E~*3+ON~*&(tZ~*s%p?m,X#z8##J#w~#$O&Uj~%I)uk~&N,%m~(a-on~*&.~G~+C.s#~+/,0%~*T)J;~+2%t%r-m#w###J#w~#$L&es~%O*%k~&W,6m~(o-~n~*;/+F~+i/+#~+x,f#~+/*/+~++&B.~-3#w###J#w~#$O&hw~%U*+p~&_,Am~(z..o~*J/2J~+}.}#~,m-3#~+}*S#~+5&~4~,c#w###J#w~#$U&fy~%`*(s~&k,En~)+.9o~*[/4R~,6.p#~-L->#~,s*S#~+f(?.~,4#w###J#w~#$]&cz~%o)}u~(%,;q~)?.Co~*s/6X~,O.X%~-u,y#~-n*9#~,_&|#~+g$+B##J#w~#$d&Zz~%})mw~(;,#s~)U.5p~+./6^~,f.D+~./,Q#~.l){#~-n&B#~,0$+@##J#w~#$d&C{~%})>x~(;+8u~)T-3s~*s.sq~,I.[B~-l-$#~.{*p#~/U(3#~.P$F###J#w~#$j&4|~&.(zy~(M*ew~)m,Ot~+2.5r~,a.EF~.$,`#~/1*F#~0-&m#~.|$*###J#w~#$n%z|r&7(Pz~([*&x~*#+Xv~+H-.Y~,r-s+~.6,A#~/?*$#~08&J#~.{#y###J#w~#$l%^}R&2&sz~(R)-y~)t*Bw~+:+WU~,[,m)~.#,T#~/,*Q#~0$(1#~0v$;###J#w~#$n%D}9&5&@{~(X(<y~){)7x~+C*3I~,g+/#~./+a#~/=*%#~03&c#~0y#w###J#w}#$n$~|*&5%e{Z(X&Dy~){($o~+C(a?~,f)@#~..)|#~/I)H#~0@&6#~0+#w###J#wp#$f$Ip#&$$~o*(@%Fo<)[%emZ*v&&Cy,6&E#~-Q&c#~.l($#~0$&Q#~1)$/###J#w##$f#{##&$$$##(@$*##)Z$0##*v$6##,5$<##-P$C##.k$I##0($J#$17#x###J#w###l#x##$3#y##$T#y##$v#z##%=#{##%_#|##&$#}##&G#}##&i#~##(/$####J#w###m#x##$4#y##$V#y##$y#z##%@#{##%c#{##&*#|##&L#}##&o#~##(6#~###J#w###r#w##$=#w##$e#w##%1#w##%W#w##&##w##&K#w##&s#w##(>#w##(f#x###J#w###r#w##$=#w##$e#w##%1#w##%X#w##&##w##&K#w##&s#w##(?#w##(f#w###J#w###r#w##$>#w##$e#w##%1#w##%X#w##&$#w##&K#w##&s#w##(?#w##(g#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~#$6%olh$b(3j~%7)Ir~%j*+}~&;(w~~&q&l~~(W%~~w)C%K~A*4$|~*+9$G~##J#w~#$E&>j~%0)Jj~%z+Ok~&m-Mm~(].5|~(h+f}~)$)6~~)w&E}~+/%;t6-6#|t##J#w~#$X&ui~%Z*[k~&c-6l~(s/_m~*31Yj~*>/-i~*%+iv~*9(Xv~+U%MXI.}#wX##J#w~#$j(Kj~%x+Ik~(3.:l~)T0qn~+)2~S~,.2B0~+].e<~+$+4S~+5&oY~,|$@2##J#w~#$~)&j~&C,Il~(o/Wm~*P2Ao~,D4QA~-t3H#~-2/A%~,4+Q:~+f&}^~-~#w###J#w~#%-)?j~&^-,l~)E0Tn~+B3Kp~-X5<9~/[3m#~._/K#~-B+C2~,2&~p~0,#w###J#w~#%.)?n~&g->l~)W0tn~+b3op~.-5OH~0L4M#~0+/~#~.W+p.~,^(}m~/(#w,##J#w~#%7)Iu~&~-Jl~)q1>n~,+48p~.`5ZN~174U#~1X0##~/w+m$~-g)%O~.2#wh##J#w~#%E)Mx~(@-Qq~*:1Wo~,V4_q~/?5^Q~1{40#~2y/N#~1D++#~/1&t<~-4#w~##J#w~#%E)+y~(@,iu~*<0Jp~,94$p~.g5ar~1C4l%~3S1r#~41,{#~2K(~#~0$$BI##J#w~#%T(zz~(_,Pw~*i0&s~,o3bq~/?5`s~1z4>(~431.#~5@,<#~49&g#~1+$$?##J#w~#%b(d{~(y,#x~+5/?u~-J2_r~/j5Gs~2I3n.~4[0L#~65+u#~6+%s#w1z#y:##J#ws#%^(1q~(q*uo~+)-^l~-<0Fj~/H3@i~1j4?Q~3}1_#~5l-x#~73)U#~5[#}###J#wb#%g&ia~)&*-`~+C,L^~-`.m]~/z17[~253?J~4I0s#~63-,#~7](n#~5U#w###J#wQ#%l&=P~)2)1O~+S+$N~-u,uM~0;.iL~2M17,~4h0*#~6N,C#~7v(2#~4~#w###J#w@#%e%c?Z)$&}?~+?)<>~-Y*V>~/u+q>~23-46~4=.}#~69,d#~7a(x#~8`#w###J#w.#%c%-.-(|%t.l+9&[-~-R(C-~/k),-~2))o#~4<*r#~6?+=#~7u(-#~7P#w###J#w##%T$4##(`$S#$*j$t#(,t%3#/.~%F#;1.%X#L37%k#a5=&3#~72&~#~8{$,###J#w###z#x##$M#x##$}#y##%Q#z##&$#z##&T#{##()#|##(W#|##),#}##)[#~###J#w##$$#w##$Y#x##%4#x##%j#x##&C#x##&y#x##(R#x##)-#x##)c#x##*<#y###J#w###~#w##$W#w##%0#w##%d#w##&=#w##&q#w##(I#w##(~#w##)V#w##*/#w###J#w###~#w##$W#w##%0#w##%e#w##&=#w##&q#w##(J#w##(~#w##)V#w##*0#w###J#w###~#w##$W#w##%0#w##%e#w##&=#w##&r#w##(J#w##(~#w##)W#w##*0#w###J#w###~#w##$W#w##%0#w##%e#w##&=#w##&r#w##(J#w##)##w##)W#w##*1#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~#$2%ong$j(Mi~%F*+m~&)+F{~&U*/~~(-(M~~(x&<~~)s%Q~G*v$x~),F$6~##J#w~#$[(%i~%S*Vj~&N-&k~(M/Nl~)S18x~)I.-{~)I+#}~*((<~~+B%WsQ-?$5r##J#w~#$u(mj~&/,3k~(L/Jl~)p2Tm~+@5P]~+K2ZT~*{.Se~*Y*M}~+_&-_~.e#wT##J#w~#%():j~&W-=k~)510m~*z4in~,w7qJ~-Y6%0~,l19A~+t,Tf~+s&~|~/M#w.##J#w~#%C*+j~(+.Vl~){2jm~,$6`o~.?9{A~/t8n#~.q3T,~-h.B<~,?)`u~.($DT##J#w~#%T*Yj~(S/Zl~*d4<n~-08Ip~/v;Z?~1w9]#~0f3m$~/4.7<~-0)am~/{#wC##J#w~#%b*Vf~(g0(l~+-5%n~-l9?p~0p<KQ~3h;/#~2t5$#~1./25~.W*cS~.U#{~##J#w~#&5*]Y~)J0ni~+{6Po~/*:sq~2`=;B~5T:6#~4T3B#~2G-,6~/>(sR~2a#wE##J#w~#&c*6P~*60P[~,c6tn~/v;ar~3m=UE~72:9#~6a2k#~4S+~)~1C&9N~1]#w~##J#w~#&l)E]~*b.FP~,|4d`~/X:Op~3+=St~6q<B#~906^#~8?/L#~63)&#~/w#wp##J#w{#(#(V`~+J,,I~-g2GQ~018Sa~36=-q~7$<b(~9|7t#~;&0`#~9B)r#~5F$6U##J#wf#(:&_T~,*)tB~.`/Y@~1%6#B~3r;S^~7W<=7~:i7k#~<Z0s#~;k)m#~7_#x2##J#wP#(Z%ZGM,k&o:~/s,_6~2F3I6~5?9KI~9,:d(~<=5A#~>+-k#~==%g#h8z#|,##J#w:#.<$Z4;1/)u.~34.Q-~57381~7O7L7~:>8C#~<f4q#~>R/l#~?Q)w#~=T$-###J#w##.z$7#$2?(Z#~4L,)#~6V/Y#~8Z3>#~;$5a#~=E3B#~?./,#~@K*<#~?s#|###J#w##.S$(##2V&,#}4{).#~7C+6#~9Q.,#~;h0_#~>30M#~?y,g#~A@(A#~=b#w###J#w##-g#x##2B$T#$4a%F#<7$%|#t9=(##~;J)y#~=[+X#~?o+5#~AK&t#~@+#w###J#w##&X#w##*g#w##-u#w##1&#x##42#y##7<#{##:F#|##=<#~##?9$G##@o$C###J#w##(c#w##,{#w##19#w##5Q#w##9V#{##<y$4##?8$O#$@c$j#&A|$c#%BO#w###J#w##$3#w##$x#w##%b#w##&J#w##(4#w##(x#w##)b#w##*J#w##+4#w##+x#w###J#w##$3#w##$x#w##%a#w##&J#w##(3#w##(x#w##)a#w##*J#w##+3#w##+x#w###J#w##$4#w##$x#w##%b#w##&J#w##(4#w##(x#w##)b#w##*J#w##+4#w##+x#w###J#w##$4#w##$x#w##%b#w##&J#w##(4#w##(y#w##)b#w##*K#w##+4#w##+y#w###J#w##$4#w##$x#w##%b#w##&K#w##(4#w##(y#w##)c#w##*K#w##+5#w##+z#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~#",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##f#y~#$%#z~#$A#{~#$^#{~#$z#z~#%:#y~#%V#x~#%s#x~#&5#w~#&Q#w~##J#w~##b#}~##y$&~#$5$,~#$M$,~#$f$(~#$~$#~#%<#|~#%X#z~#%u#y~#&6#w~##J#w~##_$(~##s$4~#$-$?~#$?$?~#$O$:~#$a$4~#$u$.~#%2$)~#%K$#~#%e#y~##J#w~##[$*~##n$8~#$#$E~#$3$J~$$@$J~$$M$I~$$]$G~$$m$?~#$}$8~#%2$0~##J#w~##Y$)~##i$7~##x$D~#$+$M~$$8$U~$$E$]~%$R$`~%$_$W~%$k$P~$$v$H~$#J#w~##]$-~##o$=~#$$$O~$$6$b~&$H$t~)$U$m~($d$g~&$s$]~%%($Q~$%9$E~$#J#w~##a$0~##w$D~#$1$Z~%$F$r~($W$m~($j$i~($~$X~%%6$I~$%V$6~#%w#~~##J#w~##]$+~##o$:~#$$$J~$$7$]~%$H$n~($W$j~&$f$f~&$u$^~%%+$N~$%<$@~##J#w~##^$*~##q$8~#$)$G~$$<$W~%$O$h~&$_$a~%$n$X~%%$$K~$%;$:~#%P$(~##J#w~##Z$%~##l$/~##|$8~#$1$B~#$A$M~$$Q$W~%$a$Y~%$o$L~$$}$>~#%0$1~##J#w~##^$#~##q$,~#$)$4~#$;$8~#$M$:~#$`$<~#$t$:~#%0$0~#%H$%~#%`#w~##J#w~##c#|~##{$%~#$9$+~#$Q$*~#$k$$~#%)#{~#%C#w~#%a#w~#%}#w~#&>#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#x~#$(#x~#$D#y~#$a#x~#$}#x~#%>#x~#%Z#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~#",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##`$#~##v$,~#$0$4~#$D$5~#$X$1~#$l$.~#%&$+~#%?$(~#%W$%~#%q#~~##J#w~##b$7~##z$Q~$$2$`~%$F$n~($X$f~&$j$^~%$~$T~$%8$K~$%S$B~#%n$8~##J#w~##f$A~#$$$k~($>%0~2$X%=~=$r%0~3%2$}~,%N$l~(%p$X~%&<$E~$&o$/~##J#w~##y$Uw$$8%+x0$P%L|J$k%Q}P%+%D~C%H%2~4%h$y~+&/$a~&&Z$E~$(@$%~##J#w~##w$fv&$8%7u6$Q%VxT$k%l|o%+%f~k%F%O~O%c%9~:&%$~~-&H$c~&&u$B~##J#w~##m$]z$$2%;t5$O%[tW$m%yyy%0&(~~%N%e~j%n%G~H&5%,~2&[$g~((2$=~##J#w~##j$V{$$-%6v2$J%XqS$i%uvu%-&3}~%J%w~{%i%U~Y&/%7~:&T$t~*()$F~$#J#w~##j$R{$$-%1w/$I%SrM$h%otp%,&-{~%J&%~~%h%]~c&-%;~>&Q$v~+(&$A~##J#w~##j$M|$$-%*x,$J%KtD$i%gsg%.%~y}%L&)~~%i%^~e&-%9~=&R$m~)(.$-~##J#w~##k$G|#$/${y*$N%Au;$m%[rX%1%qxs%P&$~~%l%V~^&1%0~5&V$V~%(L#x~##J#w~##j$=|#$.$gz&$K%-w/$i%Et?%+%WvU%F%g{l%b%b~l%|%:~A&?$j~)&o$)~##J#w~##k$5|#$0$Tz$$O$rx)$m%0v0%-%@v;%E%LzJ%^%K}O%v%7~@&5$h~*&Y$&~##J#w~##o$/|#$7$Ez#$Z$^x%$z$tw)%7%(x.%L%4z4%c%;}>%w$}~0&8$T~&&a#y~##J#w~##r$#|#$?$,z#$d$8y#%-$Cx#%>$Qy$%O$_{%%b$]}%%t$Y~%&8$;~$&W#w~##J#w~##g#x}#$(#x|#$E#xz#$a#zz#$|#}z#%;$${#%V$%{#%p#~|#&/#z}#&I#w~##J#w~##g#x}#$(#x|#$D#y{#$a#yz#$}#z{#%>#z{#%Z#z{#%v#y|#&7#x}#&S#w~##J#w~##g#w}#$(#w|#$D#w{#$a#xz#$}#x{#%>#y{#%Z#y{#%w#x|#&8#x}#&T#w~##J#w~##g#w}#$(#w|#$D#w{#$a#w{#$~#w{#%?#w{#%[#w{#%x#w|#&9#w}#&U#w~##J#w~##g#w}#$(#w|#$D#w{#$a#w{#$~#w{#%?#w{#%[#w{#%x#w|#&9#w}#&U#w~##J#w~##g#w}#$(#w|#$D#w{#$a#w{#$~#w{#%?#w{#%[#w{#%x#w|#&9#w}#&U#w~##J#w~##g#w}#$(#w|#$D#w{#$a#w{#$~#w{#%?#w{#%[#w{#%x#w|#&9#w}#&U#w~##J#w~##g#w}#$(#w|#$D#w{#$a#w{#$~#w{#%?#w{#%[#w{#%x#w|#&9#w}#&U#w~##J#w~##g#w}#$(#w|#$D#w{#$a#w{#$~#w{#%?#w{#%[#w{#%x#w|#&9#w}#&U#w~##J#w~##g#w}#$(#w|#$D#w{#$a#w{#$~#w{#%?#w{#%[#w{#%x#w|#&9#w}#&U#w~#",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~##b$8~##x$U~$$1$e~&$D$t~)$U$m~($f$f~&$y$^~%%1$U~$%H$N~$%`$F~$#J#w~##}$cv%$;%@x;$U%g|h$t%d~g%9%M~M%Z%;~:%~%)~/&G$o~(&r$W~%(N$>~##J#w~##s$px)$<%TrO$_&)v~%&&L}~%L&0~~%t%f~l&B%F~G&o%)~0(G$c~&)2$8~##J#w~#$(%&r0$H%qnr$l&Oq~%9&vz~%b&d~~&.&.~~&Y%]~a(.%6{9(e$g{()[$,{##J#w~#$#%+u1$N%xnv$t&`n~%E(6v~%s(=~~&?&R|~&l%qox(C%>mB)&$em(*:#wm##J#w~#$+%-r3$P&$m|$y&gm~%I(Dp~%{(gy~&F(1o~&m&Ac~(@%]Ve(x%%Q1)i$3Q##J#w~#$1%3r7$V&(m~$~&lm~%O(In~&%(kf~&O(HZ~&r&QP~(A%gEp(v%*?4)f$4?##J#w~#$8%-r4$^%}n{%)&hd~%U(AV~&*(fJ~&X(V>~&w&]5~(A%k,u(u%%+3)t#y+##J#w~#$@$uq,$f%nbo%1&XT~%](2G~&0(X:~&a(N+~(#&_#~(E%f#q(x$n#-*7#w###J#w~#$C$[_&$h%RPP%1&5D~%V&j8~&&(3+~&V(D#~(#(*#~(9&0#~(Y%:#C)8$0###J#wz#$F$QS$$n%AE?%9%w8w%`&L,~&1&l#~&`&}#~(2&r#~(E%x#~(b$y#3)j#w###J#wr#$E$?L#$m$~?-%7%P2L%^%v%w&)&6#~&S&K#~(#&P#~(D&,#~([%A#H(}#~###J#wl#$H$2H#$r$c;%%@%0/1%h%M#G&6%c#b&`%r#t(.%t#y(U%W#a(o$j#,)f#w###J#w##$F$%##$v$A##%J$a#%%w$~#+&A%1#1&c%8#6((%>#=(K%2#6(p$v#,)<#w###J#w###g#x##$)#x##$E#x##$b#y##$~#z##%?#|##%[#}##%v$###&5$$##&P$&###J#w###g#x##$)#x##$E#x##$c#y##%##z##%@#{##%]#|##%y#}##&9#}##&U#~###J#w###h#w##$)#w##$F#x##$c#x##%$#x##%A#x##%_#y##%{#y##&<#z##&Y#{###J#w###h#w##$)#w##$F#w##$c#w##%$#w##%A#w##%_#w##%|#w##&=#w##&Z#w###J#w###h#w##$)#w##$F#w##$c#w##%$#w##%A#w##%_#w##%|#w##&=#w##&Z#w###J#w###h#w##$)#w##$F#w##$c#w##%$#w##%A#w##%_#w##%|#w##&=#w##&Z#w###J#w###h#w##$)#w##$F#w##$c#w##%$#w##%A#w##%_#w##%|#w##&=#w##&Z#w###J#w###h#w##$)#w##$F#w##$c#w##%$#w##%B#w##%_#w##%|#w##&=#w##&Z#w###J#w###h#w##$)#w##$F#w##$c#w##%$#w##%B#w##%_#w##%|#w##&=#w##&Z#w###J#w###h#w##$)#w##$F#w##$c#w##%$#w##%B#w##%_#w##%|#w##&>#w##&Z#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~#$#$gu&$A%IvE$`%jxl%&%_ya%L%HzG%s%5{6&@$}{,&k$h|&(B$Q|$)+$:~##J#w~#$,%3q7$O&+l~$x&mp~%H(<w~%s&ny~&F&3z~&x%_{d(S%9{:)4$o})*($@~##J#w~#$3%DpD$_&Jl~%4(Dl~%j),r~&B))y~&m&}z~(F&+w~))%HlK)s$lm)+:#}m##J#w~#$7%PoP$j&]l~%D(_m~&%)Nn~&i)wi~(5(za~(_&`U~)@%bHm*4$tG,+u#wG##J#w~#$8%RoR$m&bl~%I(gm~&/)Ud~&u*/N~(]*2:~(r(f7~)?&E,~*%%@#H+4$0###J#w~#$9%Zp^$u&ql~%Y(zZ~&F)iE~(:*<,~)0*Q#~)D)7#~)]&X#~*C%;#C,##w###J#w~#$?%`qh$z&yi~%a)$T~&O)j>~(E*7$~)<*M#~)e)c#~)f&~#~*;%M#S+g#w###J#w~#$H%Xrb%)&sf~%h)#Q~&W)i:~(N*)#~)G*4#~*))n#~){(>#~*8%Y#^+]#x###J#w~#$R%LtP%5&cd~%t(rO~&b)]8~(X)p#~)Q)j#~*F)Z#~*C(E#~*@%c#d+_#w###J#w~#$^%@u@%C&Pa~&)(ZK~&q)G4~(g)W#~)_)=#~*T(~#~*o(-#~*V%X#N+c#w###J#w~#$g%/v.%P&7^~&9(7F~(#(}/~(s)9#~)h(l#~*Z(?#~+8&_#~+#%B#4,&#w###J#w~#$i$rs(%R%kXo&;&WA~&~(>+~(l([#~)Z(I#~*D&j#~+2&2#}+b%D#3+<$%###J#wr#$f$TB$%M%?+<&4%r#z&u&G#~(Y&j#~)C&q#~*%&P#~*g%j#K+L$w#$+^$####J#wI#$]$4##%>$b#%%z%/#2&X%J#N(8%d#r(n%u#|)I%v#s**%d#P*`%2#&+E$C###J#w##$A#{##$~$)##%X$5##&3$C##&i$Q#$(C$`#&(w$f#()L$^#&)y$O#$*F$B###J#w###k#w##$0#x##$O#x##$p#x##%5#y##%T#y##%u#z##&9#z##&Y#{##&y#{###J#w###k#w##$0#x##$O#x##$p#x##%5#x##%U#x##%v#x##&:#y##&Z#y##&{#y###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%V#w##%w#w##&<#w##&]#w##&}#w###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%V#w##%w#w##&<#w##&]#w##&}#w###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%V#w##%w#w##&<#w##&^#w##&~#w###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%V#w##%x#w##&=#w##&^#w##&~#w###J#w###k#w##$0#w##$P#w##$q#w##%6#w##%W#w##%x#w##&=#w##&^#w##&~#w###J#w###k#w##$0#w##$P#w##$q#w##%7#w##%W#w##%x#w##&=#w##&^#w##&~#w###J#w###k#w##$0#w##$P#w##$r#w##%7#w##%W#w##%x#w##&=#w##&^#w##&~#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~#$1%6k9$Z&3d~%.&zd~%](Wf~&/&gj~&c&%m~(A%SqU)#%1z3)i$g~&*l$<~##J#w~#$C%agb%#&|d~%b)7d~&H*Ge~(5+=e~(Q*&j~(q(Fn~)S&+m~*L%7l<+f$Bl##J#w~#$R&&d}%D(`d~&:*3e~(5+Vb~)6,jH~*(,_8~)s*GE~)}(8I~*r%Q9[,M$09##J#w~#$`&@d~%`)5d~&f*ve~(q,GM~*,-W1~+G-}#~+I+z#~*m)]%~+%&3#~,^$-###J#w~#$l&Vd~%z)ae~(6+Ub~)T-,L~+$.0/~,W.K#~,~,W#~,(*8#~+O&j/~,z#w###J#w~#$r&ad~&5*)e~(`,.]~*;-_K~+{.K,~-j.J#~.Q,T#~-:*7#~,(($4~-y#w###J#w~#$t&qo~&B*;e~(u,FY~*[-tL~,H.N,~.>.5#~/a,c#~.B*;#~,e(V+~,m#w.##J#w~#%&(#t~&`*[i~)F,uU~+A.9F~-@.F#~/B-R#~0C+W#~.n):#~,~&X/~/(#w###J#w{#%3&~t~&v*Yj~)b-)R~+f.FE~-o.8#~/p,m#~1L*w#~/|(F#~-|%{#|.,#w###J#wg#%2&fc~&u*)]~)],FL~+O.:C~-P.@-~/H-(#~1:+0#~2>(q#~0X%f#l-{$.)##J#wR#%/&HP~&p)JM~)T+LE~+:-M;~-+.I9~.x-O#~0Z+]#~29)H#~35&1#~1=#~###J#w=#%+&*<~&g(h;~)F*J9~+&,-4~,b-d0~.G-q#~0#,H#~1P*=#~2u&t#~3|$A###J#w(#%0%o(r&p(<(~)U)e&~+;+1&~,z,Y#~.]-K#~09,-#~1b)x#~3%&H#~4-$$###J#w##%3%U#T&w&e#~)`(t#~+H*(#~-0+7#~.m,C#~0K+j#~1q)Y#~33&&#~3s#w###J#w##%-%5#4&j&%#~)L&q#~+.(`#~,l)O#~.G*>#~/}+.#~1N*1#~2i&v#~4.$.###J#w##%-$i#&&k%I#F)M%y#z+0&L#~,n&|#~.I(O#~/~(~#~1Y)8#~2s&O#~4b#w###J#w##%.$6##&l$Y#$)O${#++2%8#6,q%K#H.M%_#_/w%q#t1C&)#~2u%_#g4p#w###J#w###w#x##$G#x##$t#x##%E#y##%q#y##&B#y##&o#z##(?#z##(l#z##)<#{###J#w###q#x##$<#y##$d#y##%/#z##%U#{##%|#|##&H#|##&o#}##(:#~##(a$####J#w###x#w##$J#w##$y#w##%K#w##%y#w##&K#w##&z#w##(L#w##(z#w##)L#w###J#w###x#w##$K#w##$y#w##%K#w##%y#w##&L#w##&z#w##(L#w##({#w##)M#w###J#w###x#w##$K#w##$y#w##%K#w##%z#w##&L#w##&z#w##(M#w##({#w##)M#w###J#w###x#w##$K#w##$y#w##%L#w##%z#w##&L#w##&{#w##(M#w##(|#w##)N#w###J#w###x#w##$K#w##$y#w##%L#w##%z#w##&M#w##&{#w##(M#w##(|#w##)N#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~#$D%YYU%/&}P~%t)CQ~&`*`R~(H+AR~(`)gW~)/&}a~)~%j~t+,%&z0,]$:z##J#w~#%$&pP~&=*/Q~(X,@S~)v.HL~+>0FB~+s/X9~+:,QJ~*x)@b~+p%]am.~#wI##J#w~#%C(KP~((+IR~)o.8M~+_0oK~-S347~/A3r#~.T0J)~-F,b=~,<({k~-b$9X##J#w~#%q)AQ~)--.R~+Q0WK~.%3ZJ~0[6+.~2b5Q#~1A0n#~/P,GB~-F(`e~1U#w$##J#w~#&=*,Q~)y.FM~,k24K~/p5>J~2~7V-~5x6`#~4S1W#~20,y<~/A)LS~.c#w~##J#w~#&[*_R~*r/`L~.E3vJ~246}J~6/8Q#~946*#~6n0<#~3Z+WG~/v(WW~1P#w~##J#wd#&t+(I~+I0J@~/>4p?~3S7c?~7t8T#~;A5r#~8b/e#~5)*{A~0|(+E~/x#wd##J#wH#(3+9=~+y0~4~0-5V3~4c8,3~9E8>#~=N5V#~:w.x#~6{*%4~2W&+6~.[#wH##J#w,#(3*m*~+w07(~/k57&~448$&~8i8M&~=06K#~?E1+#~;j+_#~7l&P(~3($&*##J#w##(A*R#~,7/]#~0.4g#~4I8-#~9$85#~=I66#~A;1{#~?W+`#~;W&O#~3e#x###J#w##(9)v#~,(.H#~/r2v#~3c7B#~8$8_#~<56r#~@03]#~C_.h#~AS(d#~::#y###J#w##(J)X#~,J-i#~0K1y#~4K6.#~8c8[#~<w6N#~@p2e#~DA-S#~Do&N#~@L$H#$#J#w##(8(p#~,%,<#~/o/d#~3]31#~7J6W#~;C7e#~?(4l#~BJ0S#~ER+J#~G?$E###J#w##(A(D#~,8+A#~0..>#~4$1;#~7w47#~;j6m#~?S4W#~Ba/f#~En*m#~HF$5###J#w##(F&q#~,B*?#~0=,i#~49/6#~851`#~<)4.#~?p42#~C,/b#~Ev*3#~H`#w###J#w##(H&=#~,G)3#~0E+)#~4C,z#~8B.o#~<90e#~@&2Q#~CM/>#~F2)b#~H&#w###J#w##(G%d#g,C($#~0@)B#~4<*_#~89+{#~<.-<#~?v.X#~CX.U#~FQ)d#~G*#w###J#w##(E%)#/,@%o#r0<&U#~47(<#~82(~#~<%)e#~?l*J#~CV+6#~Fu(p#~F2#w###J#w##(<$-##,.$C##/|$[#%3n$s#)7`%,#/;L%:#8>v%G#DB5%T#SE<%[#dH($7###J#w##(X#}##,g$)##0u$0##5($8##96$A##=D$J#$AN$S#$E5$[#%Gm$Z#%HH#w###J#w##(T#}##,_$(##0i$0##4s$8##8}$@##=,$I#$A3$R#$Do$Y#%GZ$]#%HV#{###J#w##$B#w##%;#w##&3#w##(,#w##)##w##)x#w##*p#x##+h#x##,a#x##-X#x###J#w##$C#w##%;#w##&4#w##(-#w##)$#w##)y#w##*r#w##+j#w##,c#w##-[#w###J#w##$C#w##%<#w##&4#w##(-#w##)%#w##)z#w##*r#w##+k#w##,d#w##-]#w##",
	"#J#w~##g#w~#$(#w~#$D#w~#$a#w~#$}#w~#%?#w~#%[#w~#%x#w~#&9#w~#&U#w~##J#w~#$b&6Q~%Z(wP~&S*ZQ~(N,9Q~)A-&P~)B*vU~)`(Y`~*Y%v|}+y$|y-.?#}y##J#w~#%3(-P~&i+%Q~)G-rN~+$0YK~,f37F~-i3H6~,j/bG~+u+qX~+y&xx~.B$1T##J#w~#&#)bP~)>-eO~+a1VK~./52J~0Y8Q2~1t7l#~092r9~.V-xN~-,(vo~0v#wI##J#w~#&M*OQ~*J/TL~-S4<J~0l8WJ~40<=1~6/;(#~3o4x5~1K.~L~.m)OZ~2C#w~##J#w~#(.+`Q~+^1NK~/E6kJ~3A;GJ~7M?,/~:d=i#~7v6e&~4p07K~1B*bP~/E#w~##J#w}#(d,_Q~,~3KJ~1X9II~6Q>=I~;aAT#~>K=Q#~:p5V&~6f._K~2,)?T~4(#w}##J#wZ#)--/@~-p4a;~3$;#;~8Z?p;~>NBN#~B1=h#~>%5;#~97..<~3x(l?~2D#wZ##J#w7#)a-P.~.q5g,~4T<O,~:iA.,~A>Bi#~Ea=,#~AB3u#~;s,Q-~5{&>.~0j#w7##J#w##)n,}#~/64W#~4O<E#~:`@z#~A3Bi#~GJ@Z#~G`6w#~BR.o#~<u(L#~6?$(###J#w##*+,T#~/g3a#~5A:}#~;0A&#~AhBh#~H2@j#~LN9$#~HL/F#~Bi(s#~7-#x###J#w##*I,.#~0H2o#~6G9T#~<-@y#~BpB[#~IF@&#~Nx98#~Mb.5#~Gt&/#~@&$/###J#w##*Z+E#~0k1C#~6{7@#~<~=e#~C0BH#~I`?z#~OX:$#~R{/h#~N8&{#~CC#w###J#w##*L*?#~0N/5#~6P4,#~<R8~#~B3?+#~H$@:#~Mv<5#~S*52#~V.*}#~L=#~###J#w##*H)E#~0F-B#~6D1>#~<B5;#~B@98#~G_?,#~M9<P#~RK6I#~Vs.7#~Vd$2###J#w##*S(P#~0]+Y#~6e.c#~<n1k#~Bw4t#~HY9B#~M|;;#~S05A#~W_-A#~WE#w###J#w##*Z&Y#~0k)m#~6{,##~=0.6#~C@0H#~IF2k#~N^8/#~Sd3H#~XD+u#~W1#w###J#w##*X%[#^0h&r#~6w),#~=**@#~C9+U#~I@,k#~Nx/N#~T720#~Xb*[#~V;#w###J#w##*C$@##0<$n#(65%5#4<.%O#LB%%i#jGl&)#~MB&A#~RX)6#~W++a#~[4$<###J#w##$U#x##%a#x##&l#y##(w#z##*&#z##+1#{##,<#|##-G#|##.R#}##/^#~###J#w##+~#w##3V#w##;.#w##Bb#w##J:#w##Qn#w##W7$D##Z5$z#*],$x#+[N#w###J#w##$e#w##&$#w##(?#w##)Y#w##*t#w##,4#w##-N#w##.i#w##0(#w##1C#w###J#w##$e#w##&##w##(>#w##)X#w##*s#w##,2#w##-L#w##.g#w##0%#w##1@#w###J#w##$e#w##&$#w##(?#w##)Y#w##*u#w##,4#w##-N#w##.j#w##0)#w##1C#w###J#w##$f#w##&$#w##(@#w##)Z#w##*v#w##,5#w##-P#w##.k#w##0+#w##1F#w##",
}

local worth, base = {}, #LETTERS
for i = 1, base do
	worth[string.byte(LETTERS, i)] = i - 1
end
for set = 1, 2 do
	local out, high, state, much = {}, {}, {}, {}
	for p = 1, #WaveShapes.Push do
		local row = ROWS[(set - 1) * #WaveShapes.Push + p]
		for i = 1, #row, 6 do
			local a, b, c, d, e, f = string.byte(row, i, i + 5)
			table.insert(out, (worth[a] * base + worth[b]) / (base * base - 1) * 128 - 1)
			table.insert(high, (worth[c] * base + worth[d]) / (base * base - 1) * 64 - 1)
			table.insert(state, worth[e] / (base - 1))
			table.insert(much, worth[f] / (base - 1))
		end
	end
	WaveShapes.out[set], WaveShapes.high[set], WaveShapes.state[set], WaveShapes.much[set] = out, high, state, much
end

return WaveShapes
]=] },
	{ "ReplicatedStorage.Ships", "WaterPictures", [=[
--!strict
--!native
--!optimize 2
-- Purpose: the pictures worn by all water round the hulls, painted once and shared by every ship: closed foam and the web it opens into (the same pattern, so that one grows out of the other), patches of spray, and the faint streaks in thrown water. Plain numbers, no instances.
-- Dependencies: none.
-- Public: Lace, Web, Spray, Glass = dots across; paint(name, out, row) fills one row (from 0) of a picture, 4 bytes a dot, so that the work can be spread over many frames.

local floor, sqrt, clamp, min, noise = math.floor, math.sqrt, math.clamp, math.min, math.noise
local writeu32 = buffer.writeu32

local WaterPictures = { Lace = 256, Web = 256, Spray = 128, Glass = 64 }

-- Places and numbers for noise that joins up with itself.
local LATTICE = 64
local dice = table.create(LATTICE * LATTICE * 2, 0)
do
	local seed = 7
	for i = 1, #dice do
		seed = (seed * 16807) % 2147483647
		dice[i] = seed / 2147483647
	end
end

local function grain(u: number, v: number, many: number, layer: number): number -- u, v in 0..1, many cells across (64 at most)
	local x, y = u * many, v * many
	local X, Y = floor(x), floor(y)
	local f, e = x - X, y - Y
	f, e = f * f * (3 - 2 * f), e * e * (3 - 2 * e)
	local x0, x1, y0, y1 = X % many + layer, (X + 1) % many + layer, Y % many * LATTICE, (Y + 1) % many * LATTICE
	local a, b, c, d = dice[y0 + x0 % LATTICE + 1], dice[y0 + x1 % LATTICE + 1], dice[y1 + x0 % LATTICE + 1], dice[y1 + x1 % LATTICE + 1]
	return (a + (b - a) * f) * (1 - e) + (c + (d - c) * f) * e
end

-- 1 on the border between two bubbles, 0 in the middle of one.
local function bubbles(u: number, v: number, many: number, long: number, layer: number): number -- long: how many lie one behind the other, fewer makes them long
	local x, y = u * many, v * long
	local X, Y = floor(x), floor(y)
	local one, two = 9, 9
	for j = Y - 1, Y + 1 do
		local row = j % long * LATTICE
		for i = X - 1, X + 1 do
			local at = row + (i % many + layer) % LATTICE + 1
			local dx, dy = i + 0.15 + 0.7 * dice[at] - x, j + 0.15 + 0.7 * dice[at + LATTICE * LATTICE] - y
			local d = dx * dx + dy * dy
			if d < one then
				one, two = d, one
			elseif d < two then
				two = d
			end
		end
	end
	return 1 - min((sqrt(two) - sqrt(one)) * 1.7, 1)
end

local function dot(white: number, solid: number): number
	return floor(255 * clamp(white, 0, 1)) * 0x010101 + floor(255 * clamp(solid, 0, 1)) * 0x1000000
end

-- Foam: closed in patches, round holes beside them, thin lines between; white through and through, so that no edge turns grey.
local function lace(out: buffer, y: number, from: number, over: number)
	local size = WaterPictures.Lace
	local v = y / size
	for x = 0, size - 1 do
		local u = x / size
		local wu, wv = grain(u, v, 5, 41) - 0.5, grain(u, v, 5, 53) - 0.5 -- pulled about, so that no net is even
		local bu, bv = u + 0.11 * wu + 0.03 * (grain(u, v, 12, 3) - 0.5), v + 0.11 * wv + 0.03 * (grain(u, v, 12, 29) - 0.5)
		local patch = grain(bu, bv, 4, 11) * 0.6 + grain(bu, bv, 9, 17) * 0.4
		local wide = clamp((grain(u, v, 6, 7) - 0.38) * 5, 0, 1) -- here large holes, there small ones
		local holes = bubbles(bu, bv, 9, 3, 5) * wide + bubbles(bu, bv, 19, 6, 37) * (1 - wide)
		local field = 0.8 * patch + 0.5 * holes + 0.1 * bubbles(bu, bv, 40, 14, 19) + 0.16 * grain(bu, bv, 64, 23)
		local solid = clamp((field - from) / over, 0, 1)
		local lump = grain(bu, bv, 24, 9) * 0.6 + grain(bu, bv, 60, 1) * 0.4
		writeu32(out, (y * size + x) * 4, dot(0.84 + 0.24 * lump, solid * solid * (3 - 2 * solid) * (0.86 + 0.14 * lump)))
	end
end

-- Four patches of spray, two by two, drawn along the way they fly (up in the picture). Above: torn strands with holes between them. Below: thinner strands and a few big drops.
local function spray(out: buffer, y: number)
	local size = WaterPictures.Spray
	local half = size // 2
	local b = (y % half + 0.5) / half * 2 - 1
	local low = y >= half
	for x = 0, size - 1 do
		local a = (x % half + 0.5) / half * 2 - 1
		local twin = (x // half) * 7.3 + (low and 3.1 or 0)
		local bent = a + 0.28 * noise(b * 1.7 + twin, 2.2, 5.5) + 0.1 * noise(b * 5 + twin, a * 3, 8.5)
		local r = sqrt(a * a + b * b)
		local strand = 0.5 + 0.85 * noise(bent * 5.5 + twin, b * 1.1, 9.3) + 0.3 * noise(bent * 13 + twin, b * 2.6, 3.7)
		local bits = noise(a * 15 + twin, b * 13, 5.1)
		local solid = clamp((strand + 0.5 * bits - (low and 0.42 or 0.2) - r * r * 0.5) / 0.34, 0, 1)
		if low then
			for k = 1, 9 do
				local q = (k + x // half * 9) * 2
				local dx, dy = a - (dice[q + 40] * 1.7 - 0.85), b - (dice[q + 41] * 1.7 - 0.85)
				local big = 0.035 + 0.07 * dice[q + 90]
				solid = math.max(solid, clamp((big - sqrt(dx * dx + dy * dy * 0.45)) / 0.03, 0, 1))
			end
		end
		writeu32(out, (y * size + x) * 4, dot(0.82 + 0.3 * strand, solid * clamp((1 - r) / 0.16, 0, 1) * (0.72 + 0.22 * clamp(strand, 0, 1))))
	end
end

-- Whole water: nearly even, with long soft streaks the way it flies.
local function glass(out: buffer, y: number)
	local size = WaterPictures.Glass
	for x = 0, size - 1 do
		local u, v = x / size, y / size
		writeu32(out, (y * size + x) * 4, dot(0.72 + 0.2 * grain(u, v, 8, 21) + 0.16 * grain(u, v, 16, 41), 1))
	end
end

function WaterPictures.paint(name: string, out: buffer, row: number)
	if name == "Lace" then
		lace(out, row, 0.72, 0.14)
	elseif name == "Web" then
		lace(out, row, 0.88, 0.12)
	elseif name == "Spray" then
		spray(out, row)
	else
		glass(out, row)
	end
end

return WaterPictures
]=] },
}

local function find(path: string): any
	local at: any = game
	for n, part in string.split(path, ".") do
		at = n == 1 and game:GetService(part) or at and at:FindFirstChild(part)
	end
	return at
end
local function count(s: string, what: string): number
	local n, from = 0, 1
	while true do
		local a, b = string.find(s, what, from, true)
		if not a then
			return n
		end
		n, from = n + 1, b + 1
	end
end

local from, to = 1, 2
if MODE == "undo" then
	from, to = 2, 1
end
local wrong, writes, fresh, stands = {}, {}, 0, 0
for _, entry in PATCHES do
	local m = find(entry[1])
	if not m then
		table.insert(wrong, "no script " .. entry[1])
		continue
	end
	local src = m.Source
	local list = entry[2]
	for n = 1, #list do
		local p = list[MODE == "undo" and #list + 1 - n or n]
		local old, new = p[from], p[to]
		-- what was added holds the old lines too: the longer text tells whether a piece is in
		local there = #new >= #old and count(src, new) == 1 or #new < #old and count(src, old) == 0 and count(src, new) >= 1
		if there then
			stands += 1
		elseif count(src, old) == 1 then
			local a, b = string.find(src, old, 1, true)
			src = string.sub(src, 1, (a :: number) - 1) .. new .. string.sub(src, (b :: number) + 1)
			fresh += 1
		else
			table.insert(wrong, ("%s, piece %d: stands there %d times: %s"):format(entry[1], n, count(src, old), string.sub(old, 1, 90)))
		end
	end
	if #src >= 200000 then
		table.insert(wrong, entry[1] .. " would grow past 200,000 characters")
	end
	if src ~= m.Source then
		table.insert(writes, { m, src })
	end
end
local made = {}
for _, n in NEW do
	local folder = find(n[1])
	local now = folder and folder:FindFirstChild(n[2])
	if not folder then
		table.insert(wrong, "no folder " .. n[1])
	elseif MODE == "undo" then
		if now then
			table.insert(made, function()
				now:Destroy()
			end)
		end
	elseif not now or now.Source ~= n[3] then
		table.insert(made, function()
			local m = now or Instance.new("ModuleScript")
			m.Name, m.Source, m.Parent = n[2], n[3], folder
		end)
	end
end
if #wrong > 0 then
	for _, w in wrong do
		warn("[ShipWaterInstall] " .. w)
	end
	error(("[ShipWaterInstall] %d pieces do not fit, nothing was changed"):format(#wrong), 0)
end
print(("[ShipWaterInstall] %s: %d pieces to write in %d scripts, %d stand already, %d scripts to add or take out"):format(MODE, fresh, #writes, stands, #made))
if MODE ~= "check" then
	for _, w in writes do
		w[1].Source = w[2]
	end
	for _, make in made do
		make()
	end
	print("[ShipWaterInstall] done")
end
