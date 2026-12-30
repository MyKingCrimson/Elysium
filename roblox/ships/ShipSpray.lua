--!strict
-- Purpose: draws the water the nearest hulls throw up (ShipSplash): one editable mesh per hull with the torn picture painted at the start, and pooled drops and mist.
-- Dependencies: ShipConfig.Splash, ShipSplash, the sea's SeaMesh (PlayerScripts), Sea, ObjectPool, ElysiumTheme.Sea.foam, workspace.GlobalWind. Client only.
-- Public: ShipSpray.frame(now, dt, eye, ships), .drop(ship), .setQuality(level), .stop(). ships: the client's list; each near one gets wake.port, wake.star and wake.splash for the sea.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSplash = require(Ships:WaitForChild("ShipSplash")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local C = ShipConfig.Splash
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

type Sheet = { mesh: EditableMesh, part: MeshPart, verts: { number }, colors: { number }, uvs: { number }, at: { Vector3 }, alpha: { number }, spot: { Vector2 } }
type Drawn = { splash: any, sheet: Sheet?, building: boolean, dead: boolean, wait: number }

local ShipSpray = {}
local quality = 2
local drawn: { [any]: Drawn } = {}
local folder: Folder?
local picture: Content?
local askAt = 0 -- when to look again for what is missing
local finish: any -- the sea's SeaMesh.finish; without it (an old sea) nothing is drawn here and ShipView's plain burst stays

local function ready(): boolean
	if finish and picture then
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
	local size = Vector2.new(C.Picture[1], C.Picture[2])
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = size })
	end)
	if not ok or not image then
		return false -- no memory for it on this device; asked again later
	end
	image:WritePixelsBuffer(Vector2.zero, size, ShipSplash.paint(C.Picture[1], C.Picture[2]))
	picture, finish = Content.fromObject(image), (require(module) :: any).finish
	return true
end

local function build(splash: any, reach: number): Sheet?
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil -- the device's memory for editable meshes is spent
	end
	local n = splash.corners
	local verts, colors, uvs, normal = table.create(n), table.create(n), table.create(n), mesh:AddNormal(Vector3.yAxis)
	for i = 1, n do
		-- apart from each other for now, or the engine takes them for one corner
		verts[i], colors[i], uvs[i] = mesh:AddVertex(Vector3.new(i % 24, i % 7, i / 24)), mesh:AddColor(Theme.Sea.foam, 0), mesh:AddUV(Vector2.new(i / n, 0))
	end
	for _, f in splash.faces do
		local id = mesh:AddTriangle(verts[f[1]], verts[f[2]], verts[f[3]])
		mesh:SetFaceNormals(id, { normal, normal, normal })
		mesh:SetFaceColors(id, { colors[f[1]], colors[f[2]], colors[f[3]] })
		mesh:SetFaceUVs(id, { uvs[f[1]], uvs[f[2]], uvs[f[3]] })
	end
	for _, d in { -reach, reach } do -- specks that keep the box centred on the ship while the water moves inside it
		mesh:AddTriangle(mesh:AddVertex(Vector3.new(d, d, d)), mesh:AddVertex(Vector3.new(d + 0.01, d, d)), mesh:AddVertex(Vector3.new(d, d, d + 0.01)))
	end
	local fixed, part = finish(mesh, { verts = verts, colors = colors, uvs = uvs })
	if not fixed or not part then
		return nil
	end
	part.Name, part.DoubleSided, part.TextureContent, part.Material = "Splash", true, picture :: Content, Enum.Material.SmoothPlastic
	return { mesh = fixed, part = part, verts = verts, colors = colors, uvs = uvs, at = table.create(n, Vector3.zero), alpha = table.create(n, 0), spot = table.create(n, Vector2.zero) }
end

local pool = ObjectPool.new(function(): Instance
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "Drops", Vector3.one, 1
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.LightInfluence, e.Texture, e.Drag = false, 1, SMOKE, 0.6
	e.Color = ColorSequence.new(Theme.Sea.foam)
	e.EmissionDirection = Enum.NormalId.Front
	e.Parent = p
	return p
end, 24)

local function throw(kind: any, e: any, big: number)
	local count = kind.Count[quality]
	if count == 0 then
		return
	end
	local part = pool:take() :: BasePart
	local emitter = part:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	local from = Vector3.new(e.x, e.y + 0.6, e.z)
	part.Size = Vector3.new(C.Patch * big, C.Patch * big, 0.5) -- the face they leave from, so they never rise from one point
	part.CFrame = CFrame.lookAt(from, from + Vector3.new(e.vx, e.vy, e.vz))
	part.Parent = folder
	emitter.Speed = NumberRange.new(e.speed * kind.Speed[1], e.speed * kind.Speed[2])
	emitter.Lifetime = NumberRange.new(kind.Life[1], kind.Life[2])
	emitter.SpreadAngle = Vector2.new(kind.Spread, kind.Spread)
	emitter.Size = NumberSequence.new(kind.Size[1] * big, kind.Size[2] * big)
	local wind = workspace.GlobalWind
	emitter.Acceleration = Vector3.new(wind.X * 0.4, -kind.Fall, wind.Z * 0.4)
	-- drops are drawn out along their way, mist is round
	local drops = kind == C.Drops
	emitter.Transparency = drops and NumberSequence.new(kind.Clear, 1) or NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, kind.Clear), NumberSequenceKeypoint.new(1, 1) })
	emitter.Orientation = drops and Enum.ParticleOrientation.VelocityParallel or Enum.ParticleOrientation.FacingCamera
	emitter.Squash = NumberSequence.new(drops and -1.2 or 0)
	emitter:Emit(math.ceil(count * (0.4 + 0.6 * e.share)))
	task.delay(kind.Life[2] + 0.1, function()
		pool:give(part)
	end)
end

local function away(ship: any)
	local d = drawn[ship]
	if d then
		drawn[ship], d.dead = nil, true
		if d.sheet then
			d.sheet.part:Destroy()
			d.sheet.mesh:Destroy()
		end
	end
	ship.wake.splash, ship.wake.port, ship.wake.star = nil, nil, nil
end
ShipSpray.drop = away

local function show(d: Drawn, pose: any)
	local s, sheet = d.splash, d.sheet :: Sheet
	if not s.busy then
		sheet.part.Parent = nil
		return
	end
	s:lay()
	local x, y, z = pose.x, pose.y, pose.z
	for i = 1, s.corners do
		sheet.at[i] = Vector3.new(s.x[i] - x, s.y[i] - y, s.z3[i] - z)
		sheet.alpha[i] = s.a[i]
		sheet.spot[i] = Vector2.new(s.u[i], s.v[i])
	end
	sheet.mesh:BatchSetValues(sheet.verts, sheet.at)
	sheet.mesh:BatchSetValues(sheet.colors, sheet.alpha)
	sheet.mesh:BatchSetValues(sheet.uvs, sheet.spot)
	sheet.part.Parent = folder
end

-- ships: { predict, wake, pose = where she is drawn, sinkingAt? } by id
function ShipSpray.frame(now: number, dt: number, eye: Vector3, ships: { [number]: any })
	if C.Ships[quality] == 0 or not ready() then
		return
	end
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
	for i = 1, math.min(#near, C.Ships[quality]) do
		local ship = near[i].ship
		kept[ship] = true
		local d = drawn[ship]
		if not d then
			d = { splash = ShipSplash.new(ship.hull, quality), sheet = nil, building = true, dead = false, wait = 0 } :: Drawn
			drawn[ship] = d
			task.spawn(function()
				local made = build(d.splash, ShipConfig.hull(ship.hull).length * 0.85)
				if made and d.dead then
					made.part:Destroy()
					made.mesh:Destroy()
				else
					d.sheet = made -- nil: no memory for it, the drops alone must do
				end
				d.building = false
			end)
		end
		d.wait += dt
		if d.wait >= C.Every then
			local step = math.min(d.wait, 0.1)
			d.wait = 0
			local s = d.splash
			local pose, sim = ship.pose, ship.predict.sim
			pose.u, pose.dig = sim.u, sim.dig
			s:step(pose, function(x: number, z: number): number
				return Sea.height(x, z, now)
			end, now, step)
			local big = (ShipConfig.hull(ship.hull).length / 100) ^ 0.9
			for _, e in s.events do
				throw(C.Drops, e, big)
				if e.mist then
					throw(C.Haze, e, big)
				end
			end
			ship.wake.splash, ship.wake.port, ship.wake.star = true, s.port, s.star
			if d.sheet then
				show(d, pose)
			end
		end
		if d.sheet and d.splash.busy then -- between two steps the water stays with the hull that throws it
			d.sheet.part.Position = Vector3.new(ship.pose.x, ship.pose.y, ship.pose.z)
		end
	end
	for ship in drawn do
		if not kept[ship] then
			away(ship)
		end
	end
end

-- Is the bow's water of this hull drawn here? Then ShipView leaves its plain burst away.
function ShipSpray.has(ship: any): boolean
	return drawn[ship] ~= nil
end

function ShipSpray.setQuality(level: number)
	local new = math.clamp(level, 0, 3)
	if new ~= quality then
		quality = new
		ShipSpray.stop() -- finer or coarser sheets are cut anew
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

return ShipSpray
