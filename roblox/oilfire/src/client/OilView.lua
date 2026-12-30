--!strict
-- Purpose: draws what OilLook has chosen: upright flame pictures, far glows, one mesh of burning strokes, a few lamps. Makes everything once, then only moves it.
-- Dependencies: OilConfig, OilField, OilLook, QualityService, ElysiumTheme, Sea, SeaRender and SeaMesh (each used when there). Client only.
-- Public: start(), stop(), stats().

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local here = script.Parent :: any
local Config = require(here:WaitForChild("OilConfig")) :: any
local OilField = require(here:WaitForChild("OilField")) :: any
local OilLook = require(here:WaitForChild("OilLook")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local LOOK, SHEETS, NET = Config.Look, Config.Sheets, Config.Net
local TWIN = Config.Look.Mark.Twin
local TONES = Theme.OilFire
local AWAY = Vector3.new(0, -250, 0)
local BOX = 1020 -- half the stroke mesh's box: the engine's parts end at 2048 studs
local PLAIN = "rbxasset://textures/particles/sparkles_main.dds" -- stands in until the flame pictures are uploaded

local OilView = {}

type Flame = { at: Attachment, gui: BillboardGui, image: ImageLabel, sheet: any, frame: number, flip: boolean, clear: number }

local patches: { [number]: any } = {}
local folder: Folder? = nil
local look: any, flames: { Flame }, flares: { Flame }, lamps: { { at: Attachment, light: PointLight } } = nil, {}, {}, {}
local mesh: EditableMesh?, meshPart: MeshPart?, verts, spots = nil, nil, {} :: { number }, {} :: { Vector3 }
local Sea: any, SeaRender: any, Ships: any = nil, nil, nil
local whirls: { any } = {}
local links: { RBXScriptConnection } = {}
local beat: RBXScriptConnection? = nil
local clock = 0
local hulls: { number } = {}
local eyeX, eyeZ = 0, 0

local function whirlAt(x: number, z: number): any
	for _, w in whirls do
		if (x - w.x) ^ 2 + (z - w.z) ^ 2 < w.reach ^ 2 then
			return w
		end
	end
	return nil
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

local function picture(parent: Part, z: number): Flame
	local at = Instance.new("Attachment")
	local gui = Instance.new("BillboardGui")
	gui.LightInfluence, gui.Enabled, gui.ZIndexBehavior = 0, false, Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false
	gui.StudsOffset = Vector3.new(0, 0, z)
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Parent = gui
	gui.Parent = at
	at.Parent = parent
	return { at = at, gui = gui, image = image, sheet = nil, frame = -1, flip = false, clear = -1 }
end

local function asset(id: number): string
	return if id == 0 then PLAIN else "rbxassetid://" .. id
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
		part = AssetService:CreateMeshPartAsync(Content.fromObject(m :: any))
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

local function clean()
	if folder then
		folder:Destroy()
		folder = nil
	end
	if mesh then
		mesh:Destroy()
	end
	mesh, meshPart = nil, nil
	table.clear(flames)
	table.clear(flares)
	table.clear(lamps)
end

local function build()
	clean()
	look = OilLook.new(Quality.GetLevel())
	local f = Instance.new("Folder")
	f.Name = "OilView"
	folder = f
	local part = holder(f)
	for i in look.cards do
		flames[i] = picture(part, 0)
	end
	for i in look.flares do
		local g = picture(part, 0)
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

local function drawFlames()
	for i, c in look.cards do
		local g = flames[i]
		if c.clear <= 0 then
			hide(g)
			continue
		end
		local sheet = if c.pillar then SHEETS.pillar else SHEETS.wall
		if g.sheet ~= sheet then
			g.sheet, g.frame = sheet, -1
			g.image.Image = asset(sheet.image)
		end
		if sheet.image ~= 0 and (g.frame ~= c.frame or g.flip ~= c.flip) then
			g.frame, g.flip = c.frame, c.flip
			local x, y = c.frame % sheet.cols * sheet.w, c.frame // sheet.cols * sheet.h
			g.image.ImageRectOffset = Vector2.new(if c.flip then x + sheet.w else x, y)
			g.image.ImageRectSize = Vector2.new(if c.flip then -sheet.w else sheet.w, sheet.h)
		end
		g.at.Position = Vector3.new(c.cx, c.cy, c.cz)
		g.image.Rotation = -math.deg(c.tilt)
		g.gui.Size = UDim2.fromScale(c.w, c.h)
		-- nearer to the eye by a little, or the next wave would cut its feet
		g.gui.StudsOffset = Vector3.new(0, 0, c.pull)
		fade(g, c.clear)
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
	local home = Vector3.new(eye.X, 0, eye.Z)
	for i, s in look.marks do
		local n = i * 8 - 7
		if s.open > 0 then
			local mid = Vector3.new(s.x, s.y, s.z) - home
			if math.max(math.abs(mid.X), math.abs(mid.Z)) < BOX - 60 then
				-- its two broad corners stand apart along it: a torn sliver, not a lozenge
				local a, b = Vector3.new(s.ax, s.ay, s.az) * math.sqrt(s.open), Vector3.new(s.bx, 0, s.bz) * s.open
				local askew = a * s.skew
				spots[n], spots[n + 1], spots[n + 2], spots[n + 3] = mid - a, mid + a, mid + b + askew, mid - b - askew
				-- its twin: shorter, thinner, a little ahead
				local by = mid + b * TWIN + a * s.skew
				a, b, askew = a * 0.6, b * 0.6, askew * -0.6
				spots[n + 4], spots[n + 5], spots[n + 6], spots[n + 7] = by - a, by + a, by + b + askew, by - b - askew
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
	local e = OilLook.shineAt(look.shine, x, y, z, nx, ny, nz) * held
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
	local alive = false
	for id, p in patches do
		if OilField.left(p, clock) > 0 then
			alive = true
		else
			patches[id] = nil
		end
	end
	look:step(math.min(dt, 0.1), clock, patches, {
		x = at.X, y = at.Y, z = at.Z, fx = focus.X, fy = focus.Y, fz = focus.Z, lx = way.X, lz = way.Z, ly = cf.LookVector.Y, lh = math.sqrt(math.max(1 - cf.LookVector.Y ^ 2, 0)),
		tan = math.tan(math.rad(camera.FieldOfView / 2)), wide = screen.X / math.max(screen.Y, 1), hulls = hullsNow(),
	}, height, whirlAt)
	eyeX, eyeZ = at.X, at.Z
	drawFlames()
	drawStrokes(at)
	drawLamps()
	if not alive then
		sleep()
	end
end

-- Nothing exists and nothing runs until the first cask burns.
local function wake()
	if beat then
		return
	end
	build()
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
	if config then
		for _, w in (require(config) :: any).Whirls or {} do
			table.insert(whirls, w)
		end
	end
	local sea = ReplicatedStorage:FindFirstChild("Sea")
	Sea = sea and require(sea) :: any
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
