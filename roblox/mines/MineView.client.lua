--!strict
-- Purpose: what a player sees of the mines: the light and mist of each one, lamps, day falling in, everything that moves, eyes that learn the dark.
-- Dependencies: ReplicatedStorage.Mines (MineConfig, MineRules, Data, MineEvent); attributes NearMine and InCave set by MinePlace; Quality (0 to 3).
-- Public: none. It sleeps while no mine is near, and gives the sky back when the player leaves.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local folder = ReplicatedStorage:WaitForChild("Mines")
local G = require(folder:WaitForChild("MineConfig")) :: any
local R = require(folder:WaitForChild("MineRules"))
local player = Players.LocalPlayer

local function rgb(c: { number }): Color3 return Color3.fromRGB(c[1], c[2], c[3]) end
local function quality(): number
	local q = player:GetAttribute("Quality")
	return type(q) == "number" and math.clamp(q, 0, 3) or 2
end
local function rootPart(): BasePart?
	return player.Character and player.Character.PrimaryPart
end

type Moving = { origin: CFrame, pieces: { any }, parts: { any }, started: number, open: boolean, total: number, grow: number? }
type View = {
	site: string, data: any, cfg: any, model: Model, origin: CFrame, bin: { any }, home: Folder,
	lamps: { Vector3 }, power: { number }, tint: { [number]: { colour: Color3, when: string? } }, pool: { PointLight }, moving: { [any]: Moving },
	quiet: any?, spin: { any },
	join: { path: any, length: number, from: { number }, mine: string, goal: any, sea: boolean }?, -- a way to the sea below or to another mine: its light turns into that of the other end
}
local view: View? = nil

---------------------------------------------------------------------------
-- Light. While inside, the sky system is asked to keep its hands off (SkyOverride), as the older caves do
---------------------------------------------------------------------------
local saved: any = nil
-- a mine's own numbers, and the common ones for the rest
local own: { [string]: any } = {}
local function lightOf(site: string): any
	local found = own[site]
	if not found then
		found = setmetatable(table.clone(G.Light.Sites[site] or {}), { __index = G.Light })
		own[site] = found
	end
	return found
end
local toSea = 0 -- on a way: 0 at its mine, 1 at the other end, the sea or another mine
local depth, eyes = 0, 0 -- how deep in (0 to 1); how far the eyes have learned the dark (0 to 1)

local function air(): Atmosphere? return Lighting:FindFirstChildOfClass("Atmosphere") end

-- the sea's own light: its table if it is in the game
local function seaLook(): any
	local own = ReplicatedStorage:FindFirstChild("Below")
	local ok, B = pcall(function() return own and own:IsA("ModuleScript") and (require(own) :: any).Look end)
	local l = G.Join.Look
	local look = { ambient = rgb(l.ambient), exposure = l.exposure, shine = l.shine, density = l.density, haze = l.haze, mist = rgb(l.mist), far = rgb(l.far) }
	if ok and B then -- what the sea does not name keeps our own value: one missing name stopped all light in the mines
		for key, name in pairs({ ambient = "Ambient", exposure = "Exposure", shine = "Shine", density = "Density", haze = "Haze", mist = "Mist", far = "Far" }) do
			if B[name] ~= nil then look[key] = B[name] end
		end
	end
	look.outdoor = look.ambient
	return look
end
-- a mine's light in the same words, as it is deep inside
local function litBy(mist: { number }, f: number): Color3
	return Color3.fromRGB(math.min(255, mist[1] * f), math.min(255, mist[2] * f), math.min(255, mist[3] * f))
end
local SHINE = 0.15
local function mineLook(site: string, mist: { number }): any
	local l = lightOf(site)
	return { ambient = litBy(mist, l.Ambient), outdoor = litBy(mist, l.Outdoor), exposure = l.Exposure, shine = SHINE, density = l.Density, haze = l.Haze, mist = litBy(mist, l.Air), far = litBy(mist, l.Air) }
end

local grade: ColorCorrectionEffect? = nil
-- the sea's surface lies at height 0 under the whole land; a hall below it would fill with it. It is only made
-- unseen here: taken out of the world, the sea's own script puts it back every step, and that costs 170 ms
local sea: RBXScriptConnection? = nil
local function veil(d: Instance, on: boolean)
	if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = on and 1 or 0 end
end
local function below(k: number)
	if k > 0 and not grade then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name = "MineGrade"
		g.Parent = Lighting
		grade = g
	elseif k <= 0 and grade then
		grade:Destroy()
		grade = nil
	end
	if grade then grade.Saturation, grade.Contrast, grade.Brightness = G.Light.Grade.saturation * k, G.Light.Grade.contrast * k, G.Light.Grade.brightness * k end
	local own = workspace:FindFirstChild("ClientSea")
	if k > 0.5 and own and not sea then
		for _, d in ipairs(own:GetDescendants()) do veil(d, true) end
		sea = own.DescendantAdded:Connect(function(d) veil(d, true) end)
		own:SetAttribute("Unseen", true) -- SeaRender lets its waves rest meanwhile
	elseif k <= 0.5 and sea then
		sea:Disconnect()
		sea = nil
		if own then own:SetAttribute("Unseen", nil) end
		for _, d in ipairs(own and own:GetDescendants() or {}) do veil(d, false) end
	end
end

local function light(v: View?)
	if not v or depth <= 0.001 then
		if saved and player:GetAttribute("UnderSea") then -- came out at the sea: the day is given back when they are above again, the water at once
			below(0)
			Lighting.Brightness = 0.01 -- BelowClient takes any light but its own for a stranger's and writes the sea's again
			return
		end
		if saved then
			local s, a = saved, air()
			saved = nil
			below(0)
			Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness = s.ambient, s.outdoor, s.brightness
			Lighting.ExposureCompensation, Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = s.exposure, s.diffuse, s.specular
			SoundService.AmbientReverb = s.reverb
			if a and s.air then a.Density, a.Haze, a.Color, a.Decay, a.Glare = s.air[1], s.air[2], s.air[3], s.air[4], s.air[5] end
			Lighting:SetAttribute("SkyOverride", nil)
		end
		return
	end
	local a = air()
	if not saved then
		saved = {
			ambient = Lighting.Ambient, outdoor = Lighting.OutdoorAmbient, brightness = Lighting.Brightness, exposure = Lighting.ExposureCompensation,
			diffuse = Lighting.EnvironmentDiffuseScale, specular = Lighting.EnvironmentSpecularScale, reverb = SoundService.AmbientReverb,
			air = a and { a.Density, a.Haze, a.Color, a.Decay, a.Glare } or nil,
		}
		Lighting:SetAttribute("SkyOverride", true)
	end
	local s, L, k = saved, lightOf(v.join and v.join.mine or v.site), depth
	local mist = v.data.look.mist
	local w = v.join and toSea or 0
	local goal = v.join and v.join.goal
	local function lit(f: number, key: string): Color3
		local c = litBy(mist, f)
		return w > 0 and c:Lerp(goal[key], w) or c
	end
	local function mix(own: number, key: string): number return w > 0 and own + (goal[key] - own) * w or own end
	local quiet = v.quiet and eyes * v.cfg.quiet.exposure or 0
	below(k)
	Lighting.Ambient = s.ambient:Lerp(lit(L.Ambient, "ambient"), k)
	Lighting.OutdoorAmbient = s.outdoor:Lerp(lit(L.Outdoor, "outdoor"), k)
	Lighting.Brightness = s.brightness + (L.Brightness - s.brightness) * k
	Lighting.ExposureCompensation = s.exposure + (mix(L.Exposure, "exposure") + quiet - s.exposure) * k
	Lighting.EnvironmentDiffuseScale = s.diffuse * (1 - k)
	Lighting.EnvironmentSpecularScale = s.specular + (mix(SHINE, "shine") - s.specular) * k
	SoundService.AmbientReverb = k > 0.5 and Enum.ReverbType.Cave or s.reverb
	if a and s.air then
		a.Density = s.air[1] + (mix(L.Density, "density") - s.air[1]) * k
		a.Haze = s.air[2] + (mix(L.Haze, "haze") - s.air[2]) * k
		a.Color, a.Decay, a.Glare = s.air[3]:Lerp(lit(L.Air, "mist"), k), s.air[4]:Lerp(lit(L.Air, "far"), k), s.air[5] * (1 - k)
	end
end

-- how far inside: studs from the mouth, measured only while the player is under the rock
local function depthOf(v: View): number
	local root = rootPart()
	if not root or player:GetAttribute("InCave") ~= v.site then return 0 end
	if v.join then return 1 end
	local q = v.origin:PointToObjectSpace(root.Position)
	if not R.inside(v.data.air, q.X, q.Y, q.Z) then
		for _, join in pairs(G.Joins) do -- the first studs of a way down still belong to its mine
			local other = join.to
			local to = join.mine == v.site and join.at or other and other.mine == v.site and other.at
			if to and (q - Vector3.new(to[1], to[2], to[3])).Magnitude < G.Join.Keep + 10 then return 1 end
		end
		return 0
	end
	local m = G.Door[v.site] or v.data.mouth
	local u = math.clamp((q - Vector3.new(m[1], m[2], m[3])).Magnitude / G.Light.Blend, 0, 1)
	return u * u * (3 - 2 * u)
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
local function cframe(p: { number }): CFrame
	return CFrame.new(p[2], p[3], p[4], p[5], p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13])
end

local function drawWork(v: View, m: Moving, now: number): boolean
	local t = math.min(now - m.started, m.total)
	local at = m.open and t or m.total - t
	for k, piece in ipairs(m.pieces) do
		if m.grow then -- a root that grows link by link
			local u = math.clamp((at - (k - 1) * m.grow) / 1.1, 0, 1)
			for _, p in ipairs(piece.parts) do
				p.part.Transparency = u <= 0.02 and 1 or 0
				p.part.Size = p.size * math.max(0.05, u)
			end
		else
			local a, b, u = R.frameAt(piece.poses, at)
			piece.model:PivotTo(m.origin * cframe(piece.poses[a]):Lerp(cframe(piece.poses[b]), u))
		end
	end
	return t < m.total
end

local function watchWork(v: View, node: Instance)
	local cfg
	for _, w in ipairs(v.cfg.works or {}) do if w.id == node.Name then cfg = w end end
	local model = node.Parent and node.Parent.Parent -- the mine, or one of the two copies of a way
	if not (cfg and model and model:IsA("Model")) then return end
	local function started()
		local names = {}
		for _, n in ipairs(cfg.pieces) do
			if n:sub(1, 1) == "@" then for _, q in ipairs(v.data.groups[n:sub(2)] or {}) do table.insert(names, q) end else table.insert(names, n) end
		end
		local pieces, total = {}, 0.6
		local box = model:FindFirstChild("Pieces")
		for _, n in ipairs(names) do
			local piece, poses = box and box:FindFirstChild(n), v.data.poses[n]
			if piece and piece:IsA("Model") and poses then
				total = math.max(total, poses[#poses][1])
				local parts = {}
				if cfg.grow then
					for _, p in ipairs(piece:GetDescendants()) do
						if p:IsA("BasePart") then
							if not p:GetAttribute("Full") then p:SetAttribute("Full", p.Size) end
							table.insert(parts, { part = p, size = p:GetAttribute("Full") })
						end
					end
				end
				table.insert(pieces, { model = piece, poses = poses, parts = parts })
			end
		end
		if cfg.vanish or #pieces == 0 then pieces = {} end
		if cfg.grow then total = cfg.grow * #pieces + 1.2 end
		v.moving[node] = { origin = model:GetAttribute("Origin") or v.origin, pieces = pieces, parts = {}, started = node:GetAttribute("At") or workspace:GetServerTimeNow(), open = node:GetAttribute("Open") == true, total = total, grow = cfg.grow }
	end
	table.insert(v.bin, node:GetAttributeChangedSignal("At"):Connect(function() task.defer(started) end)) -- after Open has come too
end

-- wheels, crane and the second bucket follow the ride itself, so they can never be out of step
local function watchRide(v: View, body: Model)
	local id = body:GetAttribute("Ride")
	local cfg, way = v.cfg.rides and v.cfg.rides[id], v.data.rides[id]
	local box = v.model:FindFirstChild("Pieces")
	if not (cfg and way and box) then return end
	local function piece(name: string?): (Model?, CFrame?)
		local m = name and box:FindFirstChild(name)
		return m and m:IsA("Model") and m or nil, name and v.data.poses[name] and v.origin * cframe(v.data.poses[name][1]) or nil
	end
	local wheel, wheelAt = piece(cfg.wheel)
	local arm, armAt = piece(cfg.arm)
	local other, otherAt = piece(way.counter)
	-- the floor arrives here in small jolts: whoever stands on it keeps their place on it, and may walk about slowly
	local stand: Vector3?, at = nil, os.clock()
	local function carry(floor: BasePart)
		local root = rootPart()
		local human = root and (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
		local now = os.clock()
		local dt = math.min(now - at, 0.1)
		at = now
		if not (root and human) or human.Health <= 0 then stand = nil return end
		local high, x, z = human.HipHeight + root.Size.Y / 2 + floor.Size.Y / 2, cfg.floor[1] / 2, cfg.floor[2] / 2
		if not stand then
			local q = floor.CFrame:PointToObjectSpace(root.Position)
			if math.abs(q.X) > x + 0.3 or math.abs(q.Z) > z + 0.3 or math.abs(q.Y - high) > 2.5 then return end
			stand = q
		end
		local walk = floor.CFrame:VectorToObjectSpace(human.MoveDirection) * human.WalkSpeed * 0.5 * dt
		local s = stand :: Vector3
		s = Vector3.new(math.clamp(s.X + walk.X, 1.2 - x, x - 1.2), high, math.clamp(s.Z + walk.Z, 1.2 - z, z - 1.2))
		stand = s
		root.CFrame = root.CFrame.Rotation + floor.CFrame * s
		root.AssemblyLinearVelocity = floor.AssemblyLinearVelocity
	end
	table.insert(v.spin, function()
		local floor = body.PrimaryPart
		if not floor or not body:GetAttribute("Moving") then
			stand = nil
			return
		end
		carry(floor)
		local q = v.origin:PointToObjectSpace(floor.Position)
		local down = way.path[1][2] - q.Y
		if wheel and wheelAt then wheel:PivotTo(wheelAt * (way.counter and CFrame.Angles(-down / 19, 0, 0) or CFrame.Angles(0, 0, down / 5))) end
		if arm and armAt then arm:PivotTo(v.origin * CFrame.Angles(0, math.atan2(-q.Z, q.X), 0)) end
		if other and otherAt then other:PivotTo(otherAt + Vector3.new(0, down, 0)) end
	end)
end

local function sound(id: string, at: Vector3, speed: number, volume: number)
	local p = Instance.new("Attachment")
	p.WorldPosition = at
	p.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId, s.PlaybackSpeed, s.Volume, s.RollOffMaxDistance = id, speed, volume, 220
	s.Parent = p
	s:Play()
	task.delay(6, function() p:Destroy() end)
end

local function ring(v: View, at: Vector3, colour: Color3, range: number, power: number, seconds: number)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
	p.Position = at
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Shadows = colour, range, false
	l.Parent = p
	p.Parent = v.home
	task.spawn(function()
		local t = 0
		while t < seconds and p.Parent do
			t += RunService.Heartbeat:Wait()
			l.Brightness = power * (1 - t / seconds) ^ 2
		end
		p:Destroy()
	end)
end

local function note(v: View, i: number, good: boolean)
	local n, p = v.cfg.notes, v.data.marks.notes[i]
	if not (n and p) then return end
	local at = v.origin * Vector3.new(p[1], p[2] + 1, p[3])
	local k = i >= n.tune[1] and i - n.tune[1] + 1 or math.min(i, #n.pitch)
	sound("rbxasset://sounds/electronicpingshort.wav", at, n.pitch[k] * (good and 1 or 0.94), good and 0.8 or 0.5)
	ring(v, at, good and Color3.fromRGB(190, 140, 255) or Color3.fromRGB(120, 90, 130), good and 40 or 14, good and 3 or 1, good and 1.8 or 0.5)
	if good and i <= n.cross then -- the top that answers lights up for as long as it carries
		local top = v.data.steps[("Step%02d"):format(i)]
		if top then ring(v, v.origin * Vector3.new(top[1], top[2] + top[5] / 2 + 2, top[3]), Color3.fromRGB(170, 120, 255), 24, 2.6, n.hold) end
	end
end

local function sinkTops(v: View, home: Instance)
	local n = v.cfg.notes
	for i = 1, n.cross do
		local rest: { [BasePart]: CFrame } = {}
		table.insert(v.bin, home:GetAttributeChangedSignal("Sink" .. i):Connect(function()
			local name = ("Step%02d"):format(i)
			local parts = {}
			for _, p in ipairs(v.model:GetDescendants()) do
				if p:IsA("BasePart") and p.Name:sub(1, 6) == name then
					rest[p] = rest[p] or p.CFrame
					table.insert(parts, p)
				end
			end
			local t = 0
			while t < n.down and v.home.Parent do
				t += RunService.Heartbeat:Wait()
				local u = math.min(t / n.down, 1)
				for _, p in ipairs(parts) do p.CFrame = rest[p] * CFrame.new(0, -n.sink * u * u, 0) end
			end
		end))
	end
end

---------------------------------------------------------------------------
-- The Quiet: put the lamp out and the hall appears
---------------------------------------------------------------------------
local lampOut = false
local hand: PointLight? = nil

local function handLamp(on: boolean)
	local root = rootPart()
	if on and root then
		if not hand or hand.Parent ~= root then
			local l = Instance.new("PointLight")
			l.Name, l.Color, l.Range, l.Brightness, l.Shadows = "MineHandLamp", rgb(G.Light.Hand.colour), G.Light.Hand.range, 0, false
			l.Parent = root
			hand = l
		end
		local h = hand :: PointLight
		h.Brightness += ((lampOut and 0 or G.Light.Hand.power * depth * (1 - (view and view.join and view.join.sea and toSea or 0))) - h.Brightness) * 0.35 -- on the way down the sea's dark takes over
	elseif hand then
		hand:Destroy()
		hand = nil
	end
end

local bound = false
local function offerLamp(on: boolean)
	if on == bound then return end
	bound = on
	if on then
		ContextActionService:BindAction("MineLamp", function(_, state: Enum.UserInputState): Enum.ContextActionResult
			if state == Enum.UserInputState.Begin then lampOut = not lampOut end
			return Enum.ContextActionResult.Pass
		end, true, (Enum.KeyCode :: any)[G.LampKey], (Enum.KeyCode :: any)[G.LampPad])
		ContextActionService:SetTitle("MineLamp", "Lamp")
	else
		ContextActionService:UnbindAction("MineLamp")
		lampOut = false
	end
end

local function buildQuiet(v: View)
	local c = v.cfg.quiet
	local function glow(at: { number }, spec: any): PointLight
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
		p.Position = v.origin * Vector3.new(at[1], at[2], at[3])
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = rgb(spec.colour), spec.range, 0, false
		l.Parent = p
		p.Parent = v.home
		return l
	end
	local q: any = { caps = {}, eyes = {}, gills = {} }
	for i, at in ipairs(v.data.marks.caps) do
		if i <= ({ [0] = 3, [1] = 5, [2] = 8, [3] = 11 })[quality()] then table.insert(q.caps, glow({ at[1], at[2] - 6, at[3] }, c.cap)) end
	end
	q.seam = glow(c.seam.at, c.seam)
	for _, at in ipairs(c.eyes) do
		for s = -1, 1, 2 do
			local e = Instance.new("Part")
			e.Shape, e.Size, e.Material, e.Color = Enum.PartType.Ball, Vector3.one * 0.16, Enum.Material.Neon, Color3.fromRGB(196, 214, 150)
			e.Anchored, e.CanCollide, e.CanQuery, e.CanTouch, e.CastShadow, e.Transparency = true, false, false, false, false, 1
			e.Position = v.origin * Vector3.new(at[1] + s * 0.26, at[2], at[3])
			e.Parent = v.home
			table.insert(q.eyes, e)
		end
	end
	v.quiet = q
end

local function stepQuiet(v: View, dt: number)
	local q, c = v.quiet, v.cfg.quiet
	local root = rootPart()
	local here = root ~= nil and v.origin:PointToObjectSpace(root.Position).Y < c.below
	offerLamp(here)
	local goal = here and lampOut and 1 or 0
	eyes += math.clamp(goal - eyes, -dt * 1.5, dt / c.learn)
	for i, l in ipairs(q.caps) do -- first overhead, then farther and farther
		l.Brightness = c.cap.power * math.clamp(eyes * (1 + #q.caps * 0.12) - (i - 1) * 0.12, 0, 1)
	end
	q.seam.Brightness = c.seam.power * math.clamp(eyes * 2.2 - 1.2, 0, 1)
	local blink = os.clock() % 5.3 < 0.16
	for i, e in ipairs(q.eyes) do
		local p = math.ceil(i / 2)
		local on = math.clamp(eyes * 3 - 1.9 - p * 0.08, 0, 1)
		e.Transparency = (blink and p % 2 == 0) and 1 or 1 - on
	end
end

---------------------------------------------------------------------------
-- Waking and sleeping
---------------------------------------------------------------------------
-- keep: another mine or a way down begins at once, so the light must not jump back to the day in between
local function close(keep: boolean?)
	local v = view
	if not v then return end
	view = nil
	for _, c in ipairs(v.bin) do c:Disconnect() end
	v.home:Destroy()
	eyes = 0
	offerLamp(false)
	if keep then return end
	depth, toSea = 0, 0
	light(nil)
	handLamp(false)
end

-- the day falling in, as one sees it: a few soft beams from the hole to the ground, and dust drifting in them
local function shaftOf(v: View, a: Vector3, b: Vector3, shaft: any, colour: Color3, strength: number)
	local way = b - a
	local home = Instance.new("Part")
	home.Anchored, home.CanCollide, home.CanQuery, home.CanTouch, home.Transparency, home.Size = true, false, false, false, 1, Vector3.one
	home.CFrame = CFrame.lookAt(a, b, Vector3.xAxis)
	home.Parent = v.home
	local beams = ({ [0] = 1, [1] = 2, [2] = 3, [3] = 4 })[quality()]
	for i = 1, beams do
		local turn = i * 2.4
		local side = i == 1 and Vector3.zero or Vector3.new(math.cos(turn), math.sin(turn), 0) * shaft.width * 0.22
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Position, to.Position = side * 0.6, side * 1.3 + Vector3.new(0, 0, -way.Magnitude)
		from.Parent, to.Parent = home, home
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = from, to, true, 1
		local w = i == 1 and shaft.width or shaft.width * (0.22 + 0.1 * i)
		beam.Width0, beam.Width1 = w * 0.75, w * 1.25
		beam.Texture, beam.TextureMode, beam.TextureSpeed, beam.TextureLength = "rbxasset://textures/particles/smoke_main.dds", Enum.TextureMode.Stretch, 0, 1
		beam.LightEmission, beam.LightInfluence, beam.Color = 1, 0, ColorSequence.new(colour)
		local clear = 1 - shaft.haze * strength * (i == 1 and 0.7 or 0.5)
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, clear), NumberSequenceKeypoint.new(0.6, clear + (1 - clear) * 0.35), NumberSequenceKeypoint.new(1, 1) })
		beam.Parent = home
	end
	if quality() >= 1 then
		local box = Instance.new("Part")
		box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.Transparency = true, false, false, false, 1
		box.Size, box.CFrame = Vector3.new(shaft.width * 0.7, shaft.width * 0.7, math.min(way.Magnitude, 60)), CFrame.lookAt(a + way * 0.5, b, Vector3.xAxis)
		box.Parent = v.home
		local dust = Instance.new("ParticleEmitter")
		dust.Texture, dust.Rate, dust.Lifetime, dust.Speed = "rbxasset://textures/particles/sparkles_main.dds", shaft.dust, NumberRange.new(6, 10), NumberRange.new(0.1, 0.5)
		dust.Size, dust.Color, dust.LightEmission = NumberSequence.new(0.09), ColorSequence.new(colour), 0.6
		dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
		dust.Acceleration, dust.SpreadAngle = Vector3.new(0.03, -0.06, 0.02), Vector2.new(180, 180)
		dust.Parent = box
	end
end

local function day(v: View)
	for _, d in ipairs(v.data.day) do -- one lamp of daylight at each hole
		local a, b = v.origin * Vector3.new(d.at[1], d.at[2], d.at[3]), v.origin * Vector3.new(d.to[1], d.to[2], d.to[3])
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
		p.CFrame = CFrame.lookAt(a, b, Vector3.xAxis)
		local s = Instance.new("SpotLight")
		local shaft = lightOf(v.site).shaft
		s.Face, s.Angle, s.Range, s.Brightness = Enum.NormalId.Front, d.angle, 60, (shaft and shaft.power or 2.4) * d.e
		local c = d.colour or { 214, 226, 240 }
		s.Color, s.Shadows = Color3.fromRGB(c[1], c[2], c[3]), not d.soft and quality() >= 2
		s.Parent = p
		p.Parent = v.home
		if shaft then shaftOf(v, a, b, shaft, s.Color, d.e) end
	end
end

-- a loose chip that hangs in the way is cut out of the rock on this machine: the picture and what stops a player both
local mended: { [string]: MeshPart } = {}
local function mend(part: MeshPart, m: any, origin: CFrame)
	if part:GetAttribute("Mended") then return end
	part:SetAttribute("Mended", true)
	task.spawn(function()
		local ok, why = pcall(function()
			local new = mended[part.MeshId]
			if not new then
				local assets = game:GetService("AssetService")
				local em = (assets :: any):CreateEditableMeshAsync((part :: any).MeshContent)
				local at = part.CFrame:PointToObjectSpace(origin * Vector3.new(m.at[1], m.at[2], m.at[3]))
				at *= (part :: any).MeshSize / part.Size
				local away = part.CFrame:VectorToObjectSpace(Vector3.yAxis * m.up) * (part :: any).MeshSize / part.Size
				local chip: { [number]: Vector3 } = {}
				for _, f in ipairs(em:GetFaces()) do
					local sum = Vector3.zero
					local ids = em:GetFaceVertices(f)
					for _, id in ipairs(ids) do sum += em:GetPosition(id) end
					if (sum / #ids - at).Magnitude < m.r then
						for _, id in ipairs(ids) do chip[id] = em:GetPosition(id) end
					end
				end
				for id, p in pairs(chip) do em:SetPosition(id, at + away + (p - at) * 0.02) end -- faces can't be taken out of a running game's mesh: it goes, tiny, into the rock above
				new = (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise })
				mended[part.MeshId] = new
			end
			(part :: any):ApplyMesh(new)
		end)
		if not ok then warn("[Mines] a loose chip stays in the way: " .. tostring(why)) end
	end)
end

-- the closed heart and the crystal bridge came with working numbers in their vertex colours (red and green): they get the
-- amethyst of the crystals around them, dark at the root, bright at the edges
local tinted: { [string]: MeshPart } = {}
local function tint(part: MeshPart, t: any)
	if part:GetAttribute("Tinted") then return end
	part:SetAttribute("Tinted", true)
	task.spawn(function()
		local ok, why = pcall(function()
			local new = tinted[part.MeshId]
			if not new then
				local assets = game:GetService("AssetService")
				local em = (assets :: any):CreateEditableMeshAsync((part :: any).MeshContent)
				local dark, bright = Color3.fromRGB(unpack(t.dark)), Color3.fromRGB(unpack(t.bright))
				for _, id in ipairs(em:GetColors()) do em:SetColor(id, dark:Lerp(bright, em:GetColor(id).R)) end
				new = (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise })
				tinted[part.MeshId] = new
			end
			(part :: any):ApplyMesh(new)
		end)
		if not ok then warn("[Mines] a crystal keeps its wrong colour: " .. tostring(why)) end
	end)
end

-- the copy of a way in which the player stands
local function standsIn(site: string): Model?
	local all = workspace:FindFirstChild("Passages")
	local home, root = all and all:FindFirstChild(site), rootPart()
	local best: Model?, far = nil, math.huge
	for _, m in ipairs(home and root and home:GetChildren() or {}) do
		local at = m:IsA("Model") and m:GetAttribute("Origin")
		if at and root then
			local d = (at.Position - root.Position).Magnitude
			if d < far then best, far = m :: Model, d end
		end
	end
	return best
end

-- how far the light of the other end has come: 0 to 1
local function onTheWay(v: View): number
	local root, join = rootPart(), v.join
	if not (root and join) then return 0 end
	local q = v.origin:PointToObjectSpace(root.Position)
	local u = math.clamp((R.nearestOn(join.path, q.X, q.Y, q.Z) - G.Join.Keep) / (join.length - G.Join.Keep * 2), 0, 1)
	return u * u * (3 - 2 * u)
end

local function openJoin(site: string)
	local model, dataModule, join = standsIn(site), (folder :: any).Data:FindFirstChild(site), G.Joins[site]
	local from = join and (folder :: any).Data:FindFirstChild(join.mine)
	if not (model and dataModule and from) then return end
	local data = require(dataModule) :: any
	local other = join.to and (folder :: any).Data:FindFirstChild(join.to.mine)
	local own = Instance.new("Folder")
	own.Name = "MineView"
	own.Parent = workspace.CurrentCamera
	local v: View = {
		site = site, data = { air = data.air, look = (require(from) :: any).look, poses = data.poses, groups = data.groups }, cfg = { works = join.works }, model = model, origin = model:GetAttribute("Origin"), bin = {}, home = own,
		lamps = {}, power = {}, tint = {}, pool = {}, moving = {}, quiet = nil, spin = {},
		join = { path = data.path, length = R.pathLength(data.path, 1, #data.path), from = data.path[1], mine = join.mine, sea = other == nil,
			goal = other and mineLook(join.to.mine, (require(other) :: any).look.mist) or seaLook() },
	}
	view = v
	if not other then return end
	toSea = onTheWay(v) -- it may begin at either end
	local home = model.Parent :: Instance
	local function came(d: Instance)
		if view == v and d:IsA("Configuration") and d.Parent and d.Parent.Name == "Works" then watchWork(v, d) end
	end
	for _, d in ipairs(home:GetDescendants()) do came(d) end
	table.insert(v.bin, home.DescendantAdded:Connect(function(d) task.defer(came, d) end))
end

local function open(site: string)
	if G.Joins[site] then return openJoin(site) end
	local home = workspace:FindFirstChild("Mines")
	local model = home and home:FindFirstChild(site)
	local cfg, dataModule = G.Mines[site], (folder :: any).Data:FindFirstChild(site)
	if not (model and model:IsA("Model") and cfg and dataModule) then return end
	local data = require(dataModule) :: any
	local own = Instance.new("Folder")
	own.Name = "MineView"
	own.Parent = workspace.CurrentCamera
	local v: View = {
		site = site, data = data, cfg = cfg, model = model, origin = model:GetAttribute("Origin"), bin = {}, home = own,
		lamps = {}, power = {}, tint = {}, pool = {}, moving = {}, quiet = nil, spin = {},
	}
	view = v
	for _, l in ipairs(data.lamps) do
		local at = v.origin * Vector3.new(l[1], l[2], l[3])
		table.insert(v.lamps, at)
		table.insert(v.power, l[4])
		v.tint[#v.lamps] = l[5] and { colour = rgb(l[5]), when = l[6] } or nil
		if l[5] then continue end -- light that comes out of the stone itself has no lamp
		local g = Instance.new("Part") -- the amber glass
		g.Shape, g.Size, g.Material, g.Color = Enum.PartType.Cylinder, Vector3.new(1.1, 0.74, 0.74), Enum.Material.Neon, rgb(G.Light.Lamp.glass)
		g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = true, false, false, false, false
		g.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
		g.Parent = own
	end
	for i = 1, math.min(#v.lamps, G.Light.Pool[quality()]) do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.one
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Shadows, l.Brightness = rgb(G.Light.Lamp.colour), G.Light.Lamp.range, false, 0
		l.Parent = p
		p.Parent = own
		v.pool[i] = l
	end
	day(v)
	if cfg.quiet then buildQuiet(v) end
	-- anything may stream in later
	local function came(d: Instance)
		if d:IsA("Configuration") and d.Parent and d.Parent.Name == "Works" then watchWork(v, d)
		elseif d:IsA("Configuration") and d.Name == "Notes" and cfg.notes then sinkTops(v, d)
		elseif d:IsA("Model") and d:GetAttribute("Ride") then watchRide(v, d)
		elseif d:IsA("MeshPart") then
			local wrong = G.Tints[site]
			if wrong and d:IsA("MeshPart") and d.Name:match(wrong.match) and d.Name ~= wrong.skip then tint(d, wrong) end
			for _, m in ipairs(G.Mends[site] or {}) do if d.Name == m.part then mend(d, m, v.origin) end end
		end
	end
	for _, d in ipairs(model:GetDescendants()) do came(d) end
	table.insert(v.bin, model.DescendantAdded:Connect(function(d) task.defer(came, d) end))
	table.insert(v.bin, model.AncestryChanged:Connect(function() if not model:IsDescendantOf(workspace) then close() end end))
end

-- which lamps burn: the nearest ones, chosen again twice a second; the rest are only glass
local function chooseLamps(v: View)
	local root = rootPart()
	if not root then return end
	local list = {}
	for i, at in ipairs(v.lamps) do
		local d = (at - root.Position).Magnitude
		if d < G.Light.Sight then table.insert(list, { d, i }) end
	end
	table.sort(list, function(a, b) return a[1] < b[1] end)
	local want: { [number]: boolean } = {}
	for k = 1, math.min(#list, #v.pool) do want[list[k][2]] = true end
	local free = {}
	for _, l in ipairs(v.pool) do -- a lamp that still counts keeps its light, so nothing blinks while walking
		local has = l.Enabled and l:GetAttribute("Seed")
		if has and want[has] then want[has] = nil else table.insert(free, l) end
	end
	for _, l in ipairs(free) do
		local i = next(want)
		l.Enabled = i ~= nil
		if i then
			want[i] = nil
			local part = l.Parent :: BasePart
			part.Position = v.lamps[i]
			l.Color = v.tint[i] and v.tint[i].colour or rgb(v.data.look.lamp or G.Light.Lamp.colour)
			l.Brightness = 0 -- and a new one comes up softly
			l:SetAttribute("Power", v.power[i])
			l:SetAttribute("Seed", i)
		end
	end
end

local function frame(v: View)
	local now = workspace:GetServerTimeNow()
	for node, m in pairs(v.moving) do
		if not drawWork(v, m, now) then v.moving[node] = nil end
	end
	for _, fn in ipairs(v.spin) do fn() end
end

local running = false
local function run()
	if running then return end
	running = true
	local render = RunService.PreSimulation:Connect(function() if view then frame(view) end end)
	local last, slow = os.clock(), 0
	while true do
		local site = player:GetAttribute("NearMine")
		if view and view.site ~= site then close(site ~= nil and (G.Joins[site] ~= nil or view.join ~= nil)) end
		if not site then break end
		if not view then open(site) end
		local v = view
		local now = os.clock()
		local dt = now - last
		last = now
		if v then
			depth += (depthOf(v) - depth) * math.min(1, dt * 3)
			local root, goal = rootPart(), 0
			if v.join and root then
				local here = standsIn(v.site) -- the Passage service may have moved us to the other copy: the same place on the way
				if here then v.model, v.origin = here, here:GetAttribute("Origin") end
				goal = onTheWay(v)
			end
			toSea += (goal - toSea) * math.min(1, dt * 3)
			if depth < 0.002 then depth = 0 end
			if v.quiet then stepQuiet(v, dt) end
			light(v)
			handLamp(depth > 0.05)
			slow += dt
			if slow > 0.5 then
				slow = 0
				chooseLamps(v)
			end
			local L, live = G.Light.Lamp, quality() >= 1
			for _, l in ipairs(v.pool) do
				local s = l:GetAttribute("Seed") or 0
				local tint = v.tint[s]
				local on = 1
				if tint and tint.when then -- burns only while that work is open: the heart, the bowl
					local home = v.model:FindFirstChild("Works")
					local node = home and home:FindFirstChild(tint.when)
					on = node and node:GetAttribute("Open") and 1 or 0
				end
				local wave = not live and 0 or tint and 0.1 * (0.5 + 0.5 * math.sin(now * 0.8 + s)) or L.flicker * (0.5 + 0.5 * math.sin(now * 7.1 + s * 2.3) * math.sin(now * 3.7 + s))
				l.Brightness += (L.power * (tint and lightOf(v.site).Crystal or 1) * (l:GetAttribute("Power") or 1) * on * (1 - wave) - l.Brightness) * math.min(1, dt * 5)
			end
		end
		task.wait(v and 0.05 or 0.5)
	end
	render:Disconnect()
	running = false
end

player:GetAttributeChangedSignal("UnderSea"):Connect(function() -- up again by another way
	if not view and not player:GetAttribute("UnderSea") then light(nil) end
end)
player:GetAttributeChangedSignal("NearMine"):Connect(function() task.spawn(run) end)
task.spawn(run)

local humming = 0 -- a new tune ends the one before
local event = folder:WaitForChild("MineEvent") :: RemoteEvent
event.OnClientEvent:Connect(function(what: string, a: any, b: any, c: any)
	local v = view
	if not v then return end
	if what == "Note" and a == v.site then
		note(v, b, c)
	elseif what == "Tune" and v.cfg.notes then -- the heart hums: its seven crystals light one after another
		humming += 1
		local mine = humming
		for _, k in ipairs(a) do
			if view ~= v or humming ~= mine then return end
			note(v, v.cfg.notes.tune[1] + k - 1, true)
			task.wait(0.85)
		end
	end
end)
