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
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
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
			if d.wash.green then
				d.wash.green.shed = ship.shed or 1
			end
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
