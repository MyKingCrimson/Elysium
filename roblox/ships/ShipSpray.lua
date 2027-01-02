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
