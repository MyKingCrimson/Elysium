--!strict
-- Purpose: draws what OilLook and OilSheet have chosen: the film of oil on the water, upright flame pictures, far glows, one mesh of burning strokes, sparks, low flames on the film, a few lamps. Makes everything once, then only moves it.
-- Dependencies: OilConfig, OilField, OilLook, OilSheet, OilWater, QualityService, ElysiumTheme, Sea, SeaRender and SeaMesh (each used when there). Client only.
-- Public: start(), stop(), stats().

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("OilConfig")) :: any
local OilField = require(here:WaitForChild("OilField")) :: any
local OilLook = require(here:WaitForChild("OilLook")) :: any
local OilSheet = require(here:WaitForChild("OilSheet")) :: any
local OilWater = require(here:WaitForChild("OilWater")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local LOOK, SHEETS, NET = Config.Look, Config.Sheets, Config.Net
local TWIN, MARKBEND = Config.Look.Mark.Twin, Config.Look.Mark.Bend
local TONES = Theme.OilFire
local AWAY = Vector3.new(0, -250, 0)
local BOX = 1020 -- half the stroke mesh's box: the engine's parts end at 2048 studs
local PLAIN = "rbxasset://textures/particles/sparkles_main.dds" -- stands in until the flame pictures are uploaded

local OilView = {}

type Flame = { at: Attachment, gui: BillboardGui, image: ImageLabel, next: ImageLabel?, mix: number, sheet: any, frame: number, flip: boolean, clear: number }

local patches: { [number]: any } = {}
local folder: Folder? = nil
-- one patch's film of oil: its own mesh, with a corner and a colour for every number OilSheet gives
type Film = { mesh: EditableMesh, part: MeshPart, verts: { number }, colors: { number }, uvs: { number }, spots: { Vector3 }, tones: { Color3 }, tiles: { Vector2 }, key: number, last: number }
local sheet: any, films: { Film } = nil, {}
local licks: { { at: Attachment, throw: ParticleEmitter } } = {}
local embers: { { at: Attachment, throw: ParticleEmitter, key: number, half: number } } = {}
local look: any, flames: { Flame }, flares: { Flame }, lamps: { { at: Attachment, light: PointLight } } = nil, {}, {}, {}
local mesh: EditableMesh?, meshPart: MeshPart?, verts, spots = nil, nil, {} :: { number }, {} :: { Vector3 }
local Sea: any, SeaRender: any, Ships: any = nil, nil, nil
-- the seas, the one the eye is at (its number), and the oil that lies on it: fires on another sea are neither seen nor worked out
local waters: any, on, mine: { [number]: any } = OilWater.new(nil, nil), 1, {}
local links: { RBXScriptConnection } = {}
local beat: RBXScriptConnection? = nil
local clock = 0
local waking = false
local hulls: { number } = {}
local eyeX, eyeY, eyeZ = 0, 0, 0

local function whirlAt(x: number, z: number): any
	return waters:whirl(on, x, z)
end

-- The drawn water where it is drawn finely, else the sum behind it.
local function height(x: number, z: number, ahead: number?): number
	if not ahead and SeaRender then
		local y = SeaRender.at(x, z)
		if y then
			return y
		end
	end
	return if Sea then Sea.height(x, z, clock + (ahead or 0)) else 0
end

local function holder(parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = "OilHolder"
	p.Size, p.Transparency = Vector3.one, 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.CFrame = CFrame.identity
	p.Parent = parent
	return p
end

local function label(gui: BillboardGui): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Parent = gui
	return image
end

local function picture(parent: Part, z: number, melts: boolean): Flame
	local at = Instance.new("Attachment")
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence, gui.Enabled, gui.ZIndexBehavior = 0, false, Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false
	gui.StudsOffset = Vector3.new(0, 0, z)
	local image = label(gui)
	local over = if melts then label(gui) else nil
	if over then
		over.ZIndex = 2
	end
	gui.Parent = at
	at.Parent = parent
	return { at = at, gui = gui, image = image, next = over, mix = 0, sheet = nil, frame = -1, flip = false, clear = -1 }
end

local function asset(id: number): string
	return if id == 0 then PLAIN else "rbxassetid://" .. id
end

-- The mesh as a part, or nil when the device has no memory left for it: then it is thrown away and the rest still shows the fire.
local function partOf(m: any): MeshPart?
	local done, part = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(m))
	end)
	if not done then
		m:Destroy()
		return nil
	end
	return part
end

local function strokes(parent: Instance, count: number)
	local m = AssetService:CreateEditableMesh()
	if not m then
		return -- the device has no memory left for editable meshes: flames, glows and lamps still show the fire
	end
	local normal = m:AddNormal(Vector3.yAxis)
	local tones = {}
	for k, two in { TONES.hot, TONES.oil, TONES.glint } do
		tones[k] = { m:AddColor(two[1], 1), m:AddColor(two[2], 1) }
	end
	local ids: { number } = {}
	for i = 1, count do
		local v = {}
		for c = 1, 8 do
			v[c] = m:AddVertex(AWAY)
			table.insert(ids, v[c])
		end
		local tone = tones[look.marks[i].kind][i % 2 + 1]
		for _, t in { { v[1], v[2], v[3] }, { v[1], v[4], v[2] }, { v[5], v[6], v[7] }, { v[5], v[8], v[6] } } do
			local f = m:AddTriangle(t[1], t[2], t[3])
			m:SetFaceNormals(f, { normal, normal, normal })
			m:SetFaceColors(f, { tone, tone, tone })
		end
	end
	-- two specks far apart hold the mesh's box, so that its middle stays the part's middle
	for _, side in { -1, 1 } do
		local v = {}
		for k = 0, 2 do
			v[k + 1] = m:AddVertex(Vector3.new(side * BOX, side * BOX / 4, side * BOX) + Vector3.new(k % 2, 0, k // 2) * 0.01)
		end
		m:AddTriangle(v[1], v[2], v[3])
	end
	local list = { verts = ids }
	local part: MeshPart?
	local finisher = Players.LocalPlayer:FindFirstChild("PlayerScripts") and Players.LocalPlayer.PlayerScripts:FindFirstChild("SeaMesh", true)
	if finisher then
		m, part = (require(finisher) :: any).finish(m, list)
	else
		part = partOf(m)
	end
	if not m or not part then
		return
	end
	part.Name = "OilStrokes"
	part.Material = Enum.Material.Neon -- light, not something that is lit
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Parent = parent
	mesh, meshPart, verts, spots = m, part, list.verts, table.create(count * 8, AWAY)
end

-- The films of oil: each a net of corners that OilSheet moves. Without room for them the streaks still show where the oil lies.
local function filmFor(parent: Instance): Film?
	local m = AssetService:CreateEditableMesh()
	if not m then
		return nil
	end
	local normal = m:AddNormal(Vector3.yAxis)
	local list, colors, uvs = {}, {}, {}
	for i = 1, sheet.count do
		list[i], colors[i], uvs[i] = m:AddVertex(AWAY), m:AddColor(Color3.new(), 1), m:AddUV(Vector2.zero)
	end
	for _, t in sheet.faces do
		local f = m:AddTriangle(list[t[1]], list[t[2]], list[t[3]])
		m:SetFaceNormals(f, { normal, normal, normal })
		m:SetFaceColors(f, { colors[t[1]], colors[t[2]], colors[t[3]] })
		m:SetFaceUVs(f, { uvs[t[1]], uvs[t[2]], uvs[t[3]] })
	end
	for _, side in { -1, 1 } do
		local v = {}
		for k = 0, 2 do
			v[k + 1] = m:AddVertex(Vector3.new(side * BOX, side * BOX / 4, side * BOX) + Vector3.new(k % 2, 0, k // 2) * 0.01)
		end
		m:AddTriangle(v[1], v[2], v[3])
	end
	local part = partOf(m)
	if not part then
		return nil
	end
	part.Name, part.Material = "OilFilm", Enum.Material.Neon
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	if SHEETS.film.image ~= 0 then
		part.TextureID = asset(SHEETS.film.image)
	end
	part.Parent = parent
	return { mesh = m, part = part, verts = list, colors = colors, uvs = uvs, spots = table.create(sheet.count, AWAY), tones = table.create(sheet.count, Color3.new()), tiles = table.create(sheet.count, Vector2.zero), key = 0, last = -1 }
end

local function sparks(parent: Part)
	local n = Quality.GetLevel() + 1
	for i = 1, LOOK.Embers[n] do
		local at = Instance.new("Attachment")
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Enabled, e.Rate = PLAIN, false, LOOK.EmberRate[n]
		e.Lifetime = NumberRange.new(LOOK.EmberLife[1], LOOK.EmberLife[2])
		e.Speed, e.SpreadAngle = NumberRange.new(LOOK.EmberUp * 0.6, LOOK.EmberUp * 1.5), Vector2.new(38, 38)
		e.Acceleration = Vector3.new(LOOK.EmberWind * 0.6, 0, LOOK.EmberWind * 0.8)
		e.Orientation, e.LightInfluence, e.LightEmission = Enum.ParticleOrientation.VelocityParallel, 0, 1
		e.Size, e.Squash = NumberSequence.new(0.6, 0.2), NumberSequence.new(2)
		e.Color = ColorSequence.new(TONES.hot[1], TONES.oil[2])
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1) })
		e.Parent = at
		at.Parent = parent
		embers[i] = { at = at, throw = e, key = 0, half = 0 }
	end
end

-- The low flames: sixteen moments in one picture that the particles play once from birth to death. They are thrown by hand, one where and when OilSheet says.
local function lowFlames(parent: Part)
	for i = 1, LOOK.LickWays do
		local at = Instance.new("Attachment")
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Enabled = asset(if i % 2 == 0 then SHEETS.lick.image2 else SHEETS.lick.image), false
		if SHEETS.lick.image ~= 0 then
			e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
		end
		e.Lifetime = NumberRange.new(LOOK.LickLife[1], LOOK.LickLife[2])
		e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Top, Vector2.zero
		e.LightInfluence, e.LightEmission, e.ZOffset, e.Transparency = 0, 0, SHEETS.lick.pull, NumberSequence.new(0)
		e.Parent = at
		at.Parent = parent
		licks[i] = { at = at, throw = e }
	end
end

local function clean()
	for _, f in films do
		f.part:Destroy() -- hidden ones have no parent to go with
		f.mesh:Destroy()
	end
	table.clear(films)
	if folder then
		folder:Destroy()
		folder = nil
	end
	if mesh then
		mesh:Destroy()
	end
	mesh, meshPart = nil, nil
	table.clear(embers)
	table.clear(licks)
	table.clear(flames)
	table.clear(flares)
	table.clear(lamps)
end

local function build()
	clean()
	look = OilLook.new(Quality.GetLevel())
	local tones = {}
	for name, c in TONES.film do
		tones[name] = Vector3.new(c.R, c.G, c.B)
	end
	sheet = OilSheet.new(Quality.GetLevel(), tones)
	local f = Instance.new("Folder")
	f.Name = "OilView"
	folder = f
	local part = holder(f)
	for i in look.cards do
		flames[i] = picture(part, 0, Quality.GetLevel() >= SHEETS.great.soft)
	end
	for i in look.flares do
		local g = picture(part, 0, false)
		g.image.Image = asset(SHEETS.glow.image)
		flares[i] = g
	end
	for i in look.lamps do
		local at = Instance.new("Attachment")
		local light = Instance.new("PointLight")
		light.Range, light.Shadows, light.Enabled, light.Color = LOOK.LampRange, false, false, TONES.lamp
		light.Parent = at
		at.Parent = part
		lamps[i] = { at = at, light = light }
	end
	strokes(f, #look.marks)
	for _ in sheet.slots do
		local film = filmFor(f)
		if not film then
			break
		end
		table.insert(films, film)
	end
	sparks(part)
	lowFlames(part)
	f.Parent = workspace
end

local function hide(g: Flame)
	if g.gui.Enabled then
		g.gui.Enabled = false
	end
end

local function fade(g: Flame, clear: number)
	if math.abs(clear - g.clear) > 0.004 then
		g.clear = clear
		g.image.ImageTransparency = 1 - clear
	end
	if not g.gui.Enabled then
		g.gui.Enabled = true
	end
end

-- One picture of the great fire; its frames run on over three sheets.
local function show(image: ImageLabel, frame: number, flip: boolean)
	local s = SHEETS.great
	local each = s.cols * s.rows
	local page = asset(if frame < each then s.image elseif frame < each * 2 then s.image2 else s.image3)
	if image.Image ~= page then
		image.Image = page
	end
	if s.image ~= 0 then
		local at = frame % each
		local x, y = at % s.cols * s.w, at // s.cols * s.h
		image.ImageRectOffset = Vector2.new(if flip then x + s.w else x, y)
		image.ImageRectSize = Vector2.new(if flip then -s.w else s.w, s.h)
	end
end

local function drawFlames()
	for i, c in look.cards do
		local g = flames[i]
		if c.clear <= 0 then
			hide(g)
			continue
		end
		if g.frame ~= c.frame or g.flip ~= c.flip then
			g.frame, g.flip = c.frame, c.flip
			show(g.image, c.frame, c.flip)
			if g.next then
				show(g.next, (c.frame + 1) % SHEETS.great.frames, c.flip)
			end
		end
		g.at.Position = Vector3.new(c.cx, c.cy, c.cz)
		g.image.Rotation = -math.deg(c.tilt)
		g.gui.Size = UDim2.fromScale(c.w, c.h)
		-- nearer to the eye by a little, or the next wave would cut its feet
		g.gui.StudsOffset = Vector3.new(0, 0, c.pull)
		if g.next then
			-- the next picture comes over the old one, then the old one goes: the fire never thins on the way
			g.next.ImageTransparency = 1 - c.clear * math.min(c.mix * 2, 1)
			g.next.Rotation = g.image.Rotation
			fade(g, c.clear * math.min(2 - c.mix * 2, 1))
		else
			fade(g, c.clear)
		end
	end
	for i, c in look.flares do
		local g = flares[i]
		if c.clear <= 0 then
			hide(g)
			continue
		end
		g.at.Position = Vector3.new(c.x, c.y + c.w * 0.12, c.z)
		g.gui.Size = UDim2.fromScale(c.w, c.w)
		g.gui.StudsOffset = Vector3.new(0, 0, c.pull)
		fade(g, c.clear)
	end
end

local function drawStrokes(eye: Vector3)
	local m, part = mesh, meshPart
	if not m or not part then
		return
	end
	local home = Vector3.new(eye.X, if on == 1 then 0 else height(eye.X, eye.Z), eye.Z) -- the seas below lie thousands of studs under nought
	for i, s in look.marks do
		local n = i * 8 - 7
		if s.open > 0 then
			local mid = Vector3.new(s.x, s.y, s.z) - home
			if math.max(math.abs(mid.X), math.abs(mid.Z)) < BOX - 60 then
				-- its two broad corners stand apart along it: a torn sliver, not a lozenge
				local a, b = Vector3.new(s.ax, s.ay, s.az) * math.sqrt(s.open), Vector3.new(s.bx, 0, s.bz) * s.open
				local askew = a * s.skew
				-- both broad corners lie to one side: it bends with the wave
				local bend = b * (if i % 2 == 0 then MARKBEND else -MARKBEND)
				spots[n], spots[n + 1], spots[n + 2], spots[n + 3] = mid - a, mid + a, mid + b + askew + bend, mid - b - askew + bend
				-- its twin: shorter, thinner, a little ahead
				local by = mid + b * TWIN + a * s.skew
				a, b, askew = a * 0.6, b * 0.6, askew * -0.6
				bend *= -0.6
				spots[n + 4], spots[n + 5], spots[n + 6], spots[n + 7] = by - a, by + a, by + b + askew + bend, by - b - askew + bend
				continue
			end
		end
		if spots[n] ~= AWAY then
			for k = n, n + 7 do
				spots[k] = AWAY
			end
		end
	end
	part.CFrame = CFrame.new(home)
	m:BatchSetValues(verts, spots)
end

local function drawFilms()
	for i, f in films do
		local slot = sheet.slots[i]
		if not slot.open then
			if f.key ~= 0 then
				f.key = 0
				f.part.Parent = nil
			end
			continue
		end
		if f.key ~= slot.key then
			f.key, f.last = slot.key, -1
			f.part.Parent = folder
		end
		local mid = slot.at[1]
		local home = Vector3.new(mid.X, if on == 1 then 0 else mid.Y, mid.Z)
		for k = 1, sheet.count do
			f.spots[k] = slot.at[k] - home
			local c = slot.tone[k]
			f.tones[k] = Color3.new(math.min(c.X, 1), math.min(c.Y, 1), math.min(c.Z, 1))
		end
		f.part.CFrame = CFrame.new(home)
		f.mesh:BatchSetValues(f.verts, f.spots)
		f.mesh:BatchSetValues(f.colors, f.tones)
		if f.last ~= slot.last then
			f.last = slot.last
			for k = 1, sheet.count do
				f.tiles[k] = Vector2.new(slot.uv[k].X, slot.uv[k].Y)
			end
			f.mesh:BatchSetValues(f.uvs, f.tiles)
		end
	end
end

local function drawSparks()
	for i, g in embers do
		local e = look.embers[i]
		if e then
			-- they rise from all over the fire: the emitter wanders within it
			local a = clock * 7.3 % (2 * math.pi)
			g.at.Position = Vector3.new(e.x + math.cos(a) * e.half * 0.7, e.y + 12, e.z + math.sin(a * 1.7) * e.half * 0.7)
			g.throw.Rate = LOOK.EmberRate[Quality.GetLevel() + 1] * e.power
		end
		if g.throw.Enabled ~= (e ~= nil) then
			g.throw.Enabled = e ~= nil
		end
	end
end

local function drawLicks()
	for i, born in sheet.licks do
		local g = licks[i]
		if not g then
			break
		end
		-- it goes with the water: thrown along the stream, as fast as the stream
		local way = Vector3.new(born.vx, born.vy, born.vz)
		local fast = way.Magnitude
		g.at.CFrame = CFrame.new(born.x, born.y + born.half * SHEETS.lick.up, born.z) * (if fast > 0.1 then CFrame.fromRotationBetweenVectors(Vector3.yAxis, way.Unit) else CFrame.identity)
		g.throw.Speed = NumberRange.new(fast)
		g.throw.Size = NumberSequence.new(born.half)
		g.throw.Squash = NumberSequence.new(-born.flat)
		g.throw:Emit(1)
	end
end

local function drawLamps()
	for i, l in look.lamps do
		local g = lamps[i]
		local on = l.power > 0.02
		if on then
			g.at.Position = Vector3.new(l.x, l.y, l.z)
			g.light.Brightness = l.power
		end
		if g.light.Enabled ~= on then
			g.light.Enabled = on
		end
	end
end

-- For the sea's own shading pass: how red a corner of the water is, and the foam on it.
local function shine(x: number, y: number, z: number, nx: number, ny: number, nz: number): (number, number)
	local held, open = OilLook.held(x, z, eyeX, eyeZ)
	local e, path = OilLook.shineAt(look.shine, x, y, z, nx, ny, nz, eyeX, eyeY, eyeZ)
	e = e * held + path * LOOK.Shine.Path
	local burn = OilLook.burnAt(look.burns, x, z, hulls) * open
	return e * LOOK.Shine.Water + burn * LOOK.Shine.Burn, e * LOOK.Shine.Foam + burn * LOOK.Shine.BurnFoam
end

local function sleep()
	if beat then
		beat:Disconnect()
		beat = nil
	end
	if SeaRender and SeaRender.shine then
		SeaRender.shine(nil)
	end
	clean()
end

-- Where the ships are, six numbers each, from the list the sea already reads.
local function hullsNow(): { number }
	table.clear(hulls)
	for _, w in (Ships and Ships.Wakes) or {} do
		for _, v in { w.x, w.z, -math.sin(w.yaw), -math.cos(w.yaw), w.length / 2, w.beam / 2 } do
			table.insert(hulls, v)
		end
	end
	return hulls
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	clock = workspace:GetServerTimeNow()
	local cf, focus, screen = camera.CFrame, camera.Focus.Position, camera.ViewportSize
	local at, way = cf.Position, Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	way = if way.Magnitude > 0.01 then way.Unit else Vector3.zAxis
	on = waters:index(at.Y)
	Sea = waters:of(on)
	table.clear(mine)
	local alive = false
	for id, p in patches do
		if OilField.left(p, clock) > 0 then
			alive = true
			if p.water == on then
				mine[id] = p
			end
		else
			patches[id] = nil
		end
	end
	local view = {
		x = at.X, y = at.Y, z = at.Z, fx = focus.X, fy = focus.Y, fz = focus.Z, lx = way.X, lz = way.Z, ly = cf.LookVector.Y, lh = math.sqrt(math.max(1 - cf.LookVector.Y ^ 2, 0)),
		tan = math.tan(math.rad(camera.FieldOfView / 2)), wide = screen.X / math.max(screen.Y, 1), hulls = hullsNow(),
	}
	look:step(math.min(dt, 0.1), clock, mine, view, height, whirlAt)
	sheet:step(math.min(dt, 0.1), clock, look.rows, view, height, look.shine, Sea)
	eyeX, eyeY, eyeZ = at.X, at.Y, at.Z
	drawFilms()
	drawFlames()
	drawSparks()
	drawLicks()
	drawStrokes(at)
	drawLamps()
	if not alive then
		sleep()
	end
end

-- Nothing exists and nothing runs until the first cask burns.
local function wake()
	if beat or waking then
		return
	end
	-- the engine takes a moment to make the meshes: a second cask in that moment must not build all of it again
	waking = true
	build()
	waking = false
	if SeaRender and SeaRender.shine then
		SeaRender.shine(shine)
	end
	beat = RunService.RenderStepped:Connect(step)
end

local function take(net: Instance, name: string)
	local id = tonumber(string.match(name, "^" .. NET.Prefix .. "(%d+)$"))
	if not id then
		return
	end
	local text = net:GetAttribute(name)
	patches[id] = if type(text) == "string" then OilField.read(id, text) else nil
	if patches[id] then
		wake()
	end
end

function OilView.start()
	if #links > 0 then
		return
	end
	local config = ReplicatedStorage:FindFirstChild("SeaConfig")
	local sea = ReplicatedStorage:FindFirstChild("Sea")
	waters = OilWater.new(sea and require(sea), config and require(config))
	Sea = waters:of(1)
	local render = Players.LocalPlayer:WaitForChild("PlayerScripts"):FindFirstChild("SeaRender", true)
	SeaRender = render and require(render) :: any
	local ships = ReplicatedStorage:FindFirstChild("Ships")
	local client = ships and ships:FindFirstChild("ShipClient")
	Ships = client and require(client) :: any
	local net = ReplicatedStorage:WaitForChild(NET.Folder)
	table.insert(links, net.AttributeChanged:Connect(function(name)
		take(net, name)
	end))
	table.insert(links, Quality.OnChanged(function()
		if beat then
			build()
		end
	end))
	for name in net:GetAttributes() do
		take(net, name)
	end
end

function OilView.stop()
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	table.clear(patches)
	sleep()
end

function OilView.stats(): { [string]: number }
	local n = 0
	for _ in patches do
		n += 1
	end
	return { patches = n, flames = if look then look.stats.flames else 0, screens = if look then look.stats.area else 0 }
end

return OilView
