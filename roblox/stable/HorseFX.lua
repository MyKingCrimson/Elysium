-- Elysium: Ringbearers - horse effects (client only, cosmetic)
-- Hoofprints, footstep sounds and the iconic horses' effects. Everything here
-- is pooled and capped, only runs for horses within range of the camera, and
-- thins out on lower graphics settings. Nothing here touches gameplay.
--   FX.footfall(horse, leg, "plant"|"lift", pos, gait)   from HorseGait.Footfall
--   FX.step(horse, dt, dist)                             every frame per horse
--   FX.hush(origin)                                      the world hush, from the server
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

local FX = {}

---------------------------------------------------------------------------
-- Config
---------------------------------------------------------------------------
FX.Config = {
	range = 150,              -- effects only for horses this close to the camera
	maxPrintsPerHorse = 28,   -- hard caps
	maxPrintsTotal = 160,
	maxFlowersTotal = 220,
	maxFeathersTotal = 70,
	maxLeavesTotal = 90,
	maxSpectres = 6,          -- per leader, and in all
	softGround = { Grass = true, LeafyGrass = true, Ground = true, Mud = true, Sand = true, Snow = true, Ice = false, Salt = true, Pavement = false },
	sound = { id = "rbxasset://sounds/action_footsteps_plastic.mp3", volume = { Walk = 0.25, Trot = 0.35, Canter = 0.45, Gallop = 0.6 },
		pitch = { Walk = 0.55, Trot = 0.6, Canter = 0.62, Gallop = 0.66 }, range = 70 },
	hush = { radius = 60, hold = 1.2, ringSize = 130, ringTime = 0.6, tint = Color3.fromRGB(176, 160, 214), saturation = -0.85 },
	spectre = { every = 4, chance = 0.35, count = { 2, 6 }, life = { 6, 9 }, spacing = 7, spread = 5, transparency = 0.72, color = Color3.fromRGB(255, 226, 170) },
}
local C = FX.Config

---------------------------------------------------------------------------
-- graphics density: 0.3 on the lowest settings, 1 on the highest
---------------------------------------------------------------------------
local function density()
	local ok, q = pcall(function() return UserSettings().GameSettings.SavedQualityLevel.Value end)
	if not ok or q == 0 then return 0.75 end -- automatic
	return math.clamp(q / 10, 0.3, 1)
end
local dens, densT = density(), 0

local folder = Instance.new("Folder")
folder.Name = "HorseFX"
folder.Parent = workspace

---------------------------------------------------------------------------
-- pools of anchored, non-colliding parts
---------------------------------------------------------------------------
local pools = {}
local live = { print = 0, flower = 0, feather = 0, leaf = 0 }
local function part(kind)
	local pool = pools[kind]
	if not pool then pool = {} pools[kind] = pool end
	local p = table.remove(pool)
	if not p then
		p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	end
	p.Transparency = 0
	p.Parent = folder
	return p
end
local function free(kind, p)
	for _, c in ipairs(p:GetChildren()) do c:Destroy() end
	p.Parent = nil
	table.insert(pools[kind], p)
end

-- timed jobs: fn(t 0..1) each frame, done() at the end
local jobs = {}
local function job(dur, fn, done)
	table.insert(jobs, { t = 0, dur = dur, fn = fn, done = done })
end

local function ground(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { folder }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then table.insert(skip, plr.Character) end
	end
	for _, h in ipairs(game:GetService("CollectionService"):GetTagged("ElysiumHorse")) do table.insert(skip, h) end
	params.FilterDescendantsInstances = skip
	return workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -6, 0), params)
end

local function flat(hit, size, color, material, yaw)
	local n = hit.Normal
	local cf = CFrame.lookAt(hit.Position, hit.Position + n) * CFrame.Angles(0, 0, yaw or 0)
	return cf * CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, size.Y / 2 + 0.01, 0)
end

---------------------------------------------------------------------------
-- hoofprints
---------------------------------------------------------------------------
local horseFx = {}   -- per-horse state
local function hstate(horse)
	local s = horseFx[horse]
	if not s then
		s = { prints = {}, clusters = {}, t = 0, spectreT = 0, spectres = {}, path = {} }
		horseFx[horse] = s
		horse.Destroying:Connect(function() horseFx[horse] = nil end)
	end
	return s
end

local function addPrint(horse, p, life, onFrame)
	local s = hstate(horse)
	if live.print >= C.maxPrintsTotal or #s.prints >= C.maxPrintsPerHorse then
		local old = table.remove(s.prints, 1)
		if old and old.Parent then old:SetAttribute("Dead", true) end
	end
	live.print += 1
	table.insert(s.prints, p)
	local base = p.Transparency
	job(life, function(t)
		if p:GetAttribute("Dead") then return true end
		if onFrame then onFrame(t) end
		if t > 0.7 then p.Transparency = base + (1 - base) * (t - 0.7) / 0.3 end
	end, function()
		p:SetAttribute("Dead", nil)
		live.print -= 1
		local i = table.find(s.prints, p)
		if i then table.remove(s.prints, i) end
		free("print", p)
	end)
end

local function hoofYaw(horse)
	local root = horse:FindFirstChild("HumanoidRootPart")
	return root and select(2, root.CFrame:ToEulerAnglesYXZ()) or 0
end

local function printPart(hit, horse, color, material, transparency, scale)
	local size = (horse:GetAttribute("Size") or 1) * (scale or 1)
	local p = part("print")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.05, 0.75 * size, 0.62 * size)
	local n = hit.Normal
	p.CFrame = CFrame.lookAt(hit.Position + n * 0.03, hit.Position + n * 2) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(hoofYaw(horse), 0, 0)
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	return p
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	for k, v in pairs(props) do e[k] = v end
	e.Parent = parent
	return e
end
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

-- Print profiles: plant(horse, hit, leg, gait), lift(horse, leg) optional.
FX.Profiles = {}

-- default: a faint dirt print on soft ground, nothing on stone
FX.Profiles.default = {
	plant = function(horse, hit)
		if not C.softGround[hit.Material.Name] then return end
		if math.random() > dens then return end
		local col = hit.Instance:IsA("Terrain") and workspace.Terrain:GetMaterialColor(hit.Material) or hit.Instance.Color
		local h, s, v = col:ToHSV()
		addPrint(horse, printPart(hit, horse, Color3.fromHSV(h, s, v * 0.6), Enum.Material.SmoothPlastic, 0.45), 9)
	end,
}

-- Emberhoof: a glowing ember print that burns into the grass for ~2 s, cools to char, gone by ~10 s
FX.Profiles.Emberhoof = {
	plant = function(horse, hit)
		local p = printPart(hit, horse, Color3.fromRGB(255, 110, 30), Enum.Material.Neon, 0)
		local a = Instance.new("Attachment")
		a.Parent = p
		local fire = emitter(a, { Texture = FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 160, 60), Color3.fromRGB(255, 70, 20)), LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }), Lifetime = NumberRange.new(0.35, 0.6),
			Speed = NumberRange.new(1.5, 3), Rate = 18 * dens, SpreadAngle = Vector2.new(12, 12), EmissionDirection = Enum.NormalId.Right })
		local smoke = emitter(a, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(60, 55, 52)), Transparency = NumberSequence.new(0.6, 1),
			Size = NumberSequence.new(0.6, 2), Lifetime = NumberRange.new(1.5, 2.5), Speed = NumberRange.new(1, 2), Rate = 5 * dens, EmissionDirection = Enum.NormalId.Right })
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 120, 40)
		light.Range = 6
		light.Brightness = 1.5
		light.Parent = p
		local ember, char = Color3.fromRGB(255, 110, 30), Color3.fromRGB(28, 22, 20)
		addPrint(horse, p, 10, function(t)
			local s = t * 10
			if s < 2 then return end
			fire.Enabled = false
			if s > 4 then smoke.Enabled = false end
			local k = math.clamp((s - 2) / 2, 0, 1)
			p.Color = ember:Lerp(char, k)
			light.Brightness = 1.5 * (1 - k)
			if k >= 1 then p.Material = Enum.Material.Slate end
		end)
	end,
}

-- Gilded Plenty: a golden print with a soft glint, gone after ~8 s
FX.Profiles.GildedPlenty = {
	plant = function(horse, hit)
		local p = printPart(hit, horse, Color3.fromRGB(240, 196, 80), Enum.Material.Foil, 0.05)
		if math.random() < 0.6 * dens then
			emitter(p, { Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 230, 150)), LightEmission = 1, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 0) }),
				Lifetime = NumberRange.new(0.6, 1), Rate = 1.5, Speed = NumberRange.new(0, 0.2) })
		end
		addPrint(horse, p, 8)
	end,
}

-- Ashwalker: a puff of ash with every footfall
FX.Profiles.Ashwalker = {
	plant = function(horse, hit)
		local p = printPart(hit, horse, Color3.fromRGB(70, 68, 66), Enum.Material.Slate, 0.4)
		local e = emitter(p, { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(120, 116, 112), Color3.fromRGB(60, 58, 56)),
			Transparency = NumberSequence.new(0.45, 1), Size = NumberSequence.new(0.8, 2.6), Lifetime = NumberRange.new(1.6, 2.6),
			Speed = NumberRange.new(0.6, 1.4), SpreadAngle = Vector2.new(80, 80), Drag = 2, Rate = 0, EmissionDirection = Enum.NormalId.Right })
		e:Emit(math.max(1, math.floor(5 * dens)))
		addPrint(horse, p, 7)
	end,
}

-- Everbloom: a cluster of strange flowers bursts from each print, and withers when that hoof lifts again
local FLOWER = { Color3.fromRGB(80, 255, 220), Color3.fromRGB(255, 70, 200), Color3.fromRGB(220, 255, 60), Color3.fromRGB(150, 90, 255), Color3.fromRGB(255, 150, 60) }
FX.Profiles.Everbloom = {
	plant = function(horse, hit, leg)
		local s = hstate(horse)
		local size = horse:GetAttribute("Size") or 1
		local n = math.floor((5 + math.random(0, 4)) * dens)
		local cluster = { parts = {} }
		local up = hit.Normal
		for i = 1, n do
			if live.flower >= C.maxFlowersTotal then break end
			live.flower += 1
			local off = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.3 * size
			local base = hit.Position + off
			local h = (0.35 + math.random() * 0.6) * size
			local stem = part("flower")
			stem.Shape = Enum.PartType.Block
			stem.Material = Enum.Material.SmoothPlastic
			stem.Color = Color3.fromRGB(70, 140, 90)
			stem.Size = Vector3.new(0.06, h, 0.06)
			local tilt = CFrame.Angles((math.random() - 0.5) * 0.6, math.random() * 6.28, (math.random() - 0.5) * 0.6)
			stem.CFrame = CFrame.lookAt(base, base + up) * CFrame.Angles(-math.pi / 2, 0, 0) * tilt * CFrame.new(0, h / 2, 0)
			local head = part("flower")
			local col = FLOWER[math.random(#FLOWER)]
			head.Shape = (i % 3 == 0) and Enum.PartType.Ball or Enum.PartType.Block
			head.Material = Enum.Material.Neon
			head.Color = col
			head.Transparency = 0.15
			local hs = (0.22 + math.random() * 0.2) * size
			head.Size = i % 3 == 1 and Vector3.new(hs * 1.6, 0.05, hs) or Vector3.new(hs, hs * (i % 2 == 0 and 1.6 or 0.8), hs)
			head.CFrame = stem.CFrame * CFrame.new(0, h / 2, 0) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
			table.insert(cluster.parts, { stem, h, head, head.Size, col })
			-- burst: grow from the ground
			stem.Size = Vector3.new(0.06, 0.01, 0.06)
		end
		local grown = false
		job(0.25, function(t)
			for _, f in ipairs(cluster.parts) do
				local stem, h = f[1], f[2]
				local cf = stem.CFrame * CFrame.new(0, -stem.Size.Y / 2, 0)
				stem.Size = Vector3.new(0.06, math.max(0.01, h * t), 0.06)
				stem.CFrame = cf * CFrame.new(0, stem.Size.Y / 2, 0)
				f[3].CFrame = stem.CFrame * CFrame.new(0, stem.Size.Y / 2, 0) * (f[3].CFrame - f[3].CFrame.Position).Rotation
				f[3].Size = f[4] * math.max(0.05, t)
			end
		end, function() grown = true end)
		if s.clusters[leg] then FX.wither(s.clusters[leg]) end
		s.clusters[leg] = cluster
	end,
	lift = function(horse, leg)
		local s = hstate(horse)
		local c = s.clusters[leg]
		if c then
			s.clusters[leg] = nil
			FX.wither(c)
		end
	end,
}
function FX.wither(cluster)
	if cluster.withering then return end
	cluster.withering = true
	local brown = Color3.fromRGB(90, 70, 45)
	job(1.5, function(t)
		for _, f in ipairs(cluster.parts) do
			f[3].Color = f[5]:Lerp(brown, t)
			f[3].Material = t > 0.4 and Enum.Material.SmoothPlastic or Enum.Material.Neon
			f[3].Size = f[4] * (1 - 0.7 * t)
			f[1].Transparency = t > 0.6 and (t - 0.6) / 0.4 or 0
			f[3].Transparency = 0.15 + 0.85 * math.max(0, (t - 0.5) / 0.5)
			f[3].CFrame = f[3].CFrame * CFrame.new(0, -0.6 * (1 / 60), 0)
		end
	end, function()
		for _, f in ipairs(cluster.parts) do
			free("flower", f[1])
			free("flower", f[3])
			live.flower -= 1
		end
	end)
end

-- the Primordial Steed: front hooves leave frost, hind hooves scatter fallen leaves
local LEAF = { Color3.fromRGB(181, 101, 29), Color3.fromRGB(217, 138, 43), Color3.fromRGB(168, 58, 30), Color3.fromRGB(122, 74, 34), Color3.fromRGB(201, 162, 39) }
local function leafPart(pos, size)
	if live.leaf >= C.maxLeavesTotal then return nil end
	live.leaf += 1
	local p = part("leaf")
	p.Shape = Enum.PartType.Block
	p.Material = Enum.Material.SmoothPlastic
	p.Color = LEAF[math.random(#LEAF)]
	p.Size = Vector3.new(0.35, 0.03, 0.22) * size
	p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	return p
end
local function dropLeaf(pos, size, life)
	local p = leafPart(pos, size)
	if not p then return end
	local hit = ground(pos)
	local floorY = hit and hit.Position.Y + 0.03 or pos.Y - 3
	local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6
	local drift = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.5
	local landed = false
	local s0 = p.Size
	job(life, function(t)
		local dt = 1 / 60
		if not landed then
			local y = p.Position.Y - 2.2 * dt
			local sway = Vector3.new(math.sin(os.clock() * 3 + s0.X * 9), 0, math.cos(os.clock() * 2.6)) * 0.9 * dt
			local np = Vector3.new(p.Position.X, y, p.Position.Z) + drift * dt + sway
			if y <= floorY then landed = true np = Vector3.new(np.X, floorY, np.Z) end
			p.CFrame = CFrame.new(np) * (p.CFrame - p.Position).Rotation * CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
		else
			p.CFrame = CFrame.new(p.Position) * CFrame.Angles(0, select(2, p.CFrame:ToEulerAnglesYXZ()), 0)
		end
		-- crumbles into the ground
		if t > 0.6 then
			local k = (t - 0.6) / 0.4
			p.Size = s0 * (1 - 0.8 * k)
			p.Transparency = k
		end
	end, function() free("leaf", p) live.leaf -= 1 end)
end
FX.dropLeaf = dropLeaf
FX.Profiles.Primordial = {
	plant = function(horse, hit, leg)
		local size = horse:GetAttribute("Size") or 1
		if leg:sub(1, 1) == "F" then
			local p = printPart(hit, horse, Color3.fromRGB(215, 240, 250), Enum.Material.Ice, 0.15, 1.3)
			addPrint(horse, p, 9)
		else
			for _ = 1, math.floor(4 * dens) do
				dropLeaf(hit.Position + Vector3.new((math.random() - 0.5) * 1.4, 0.4, (math.random() - 0.5) * 1.4) * size, size, 6)
			end
		end
	end,
}

---------------------------------------------------------------------------
-- footsteps
---------------------------------------------------------------------------
local soundPool = {}
local function footstep(pos, gait, muffled)
	local a = table.remove(soundPool)
	if not a then
		a = Instance.new("Attachment")
		local snd = Instance.new("Sound")
		snd.SoundId = C.sound.id
		snd.RollOffMaxDistance = C.sound.range
		snd.RollOffMinDistance = 8
		snd.Parent = a
	end
	a.Parent = workspace.Terrain
	a.WorldPosition = pos
	local snd = a:FindFirstChildOfClass("Sound")
	snd.Volume = (C.sound.volume[gait] or 0.3) * (muffled and 0.35 or 1)
	snd.PlaybackSpeed = (C.sound.pitch[gait] or 0.6) * (muffled and 0.8 or 1) * (0.94 + math.random() * 0.12)
	snd:Play()
	task.delay(1, function()
		a.Parent = nil
		table.insert(soundPool, a)
	end)
end

---------------------------------------------------------------------------
-- footfall entry point
---------------------------------------------------------------------------
local cam = workspace.CurrentCamera
function FX.footfall(horse, leg, ev, pos, gait)
	if (pos - cam.CFrame.Position).Magnitude > C.range then return end
	local id = horse:GetAttribute("Iconic") or (horse:GetAttribute("Body") == "Primordial" and "Primordial")
	local prof = FX.Profiles[id] or FX.Profiles.default
	if ev == "plant" then
		local hit = ground(pos)
		if not hit then return end
		footstep(hit.Position, gait, id == "Ashwalker")
		if prof.plant then prof.plant(horse, hit, leg, gait) end
		if prof ~= FX.Profiles.default and not prof.noDirt then FX.Profiles.default.plant(horse, hit) end
	elseif prof.lift then
		prof.lift(horse, leg)
	end
end

---------------------------------------------------------------------------
-- Body effects: set up once per horse, driven by speed every frame
---------------------------------------------------------------------------
local function bodyParts(horse, segs)
	local out = {}
	for _, p in ipairs(horse:GetDescendants()) do
		if p:IsA("MeshPart") and p.Transparency < 1 then
			local seg = p:GetAttribute("Seg")
			if not segs or (seg and segs[seg]) then table.insert(out, p) end
		end
	end
	return out
end

local Body = {}

-- Ashwalker: a constant drifting ash cloud, a heavier plume at speed
Body.Ashwalker = function(horse, s)
	local b = horse:FindFirstChild("Body")
	if not b then return end
	local col = ColorSequence.new(Color3.fromRGB(140, 136, 130), Color3.fromRGB(55, 52, 50))
	s.ash = emitter(b, { Texture = SMOKE, Color = col, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new(1.2, 3.6), Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.2, 0.6), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 0.25, 0), Drag = 1.2, RotSpeed = NumberRange.new(-8, 8), Rotation = NumberRange.new(0, 360), Rate = 6 * dens,
		Shape = Enum.ParticleEmitterShape.Box, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward })
	s.plume = emitter(b, { Texture = SMOKE, Color = col, Transparency = NumberSequence.new(0.5, 1), Size = NumberSequence.new(2, 6),
		Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(0.1, 0.4), Drag = 0.6, Rate = 0, Rotation = NumberRange.new(0, 360) })
	-- fine glowing cinders deep in the ash
	s.cinder = emitter(b, { Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 140, 80)), LightEmission = 0.6, Size = NumberSequence.new(0.12),
		Lifetime = NumberRange.new(1.5, 3), Speed = NumberRange.new(0.1, 0.4), Acceleration = Vector3.new(0, -0.4, 0), Rate = 2 * dens,
		Shape = Enum.ParticleEmitterShape.Box })
	s.tick = function(dt, speed, wG)
		s.ash.Rate = (6 + speed * 0.3) * dens
		s.plume.Rate = (wG * 14 + speed * 0.15) * dens
	end
end

-- The Pale Courser: sheds feathers, mostly white and one in eight gold
Body.PaleCourser = function(horse, s)
	local b = horse:FindFirstChild("Body")
	if not b then return end
	local acc = 0
	s.tick = function(dt, speed)
		if speed < 2 then return end
		acc += dt * (1.5 + speed * 0.22) * dens
		while acc >= 1 do
			acc -= 1
			if live.feather >= C.maxFeathersTotal then return end
			live.feather += 1
			local size = horse:GetAttribute("Size") or 1
			local p = part("feather")
			p.Shape = Enum.PartType.Block
			p.Material = Enum.Material.SmoothPlastic
			local gold = math.random(8) == 1
			p.Color = gold and Color3.fromRGB(235, 196, 92) or Color3.fromRGB(250, 248, 240)
			if gold then p.Material = Enum.Material.Foil end
			p.Size = Vector3.new(0.12, 0.02, 0.55) * size
			local start = b.CFrame * CFrame.new((math.random() - 0.5) * b.Size.X, math.random() * b.Size.Y * 0.5, (math.random() - 0.2) * b.Size.Z * 0.6)
			p.CFrame = start * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			local hit = ground(p.Position)
			local floorY = hit and hit.Position.Y + 0.02 or p.Position.Y - 5
			local ph = math.random() * 6
			local landed = false
			job(7, function(t)
				local d = 1 / 60
				if not landed then
					local tt = os.clock() * 2.4 + ph
					local np = p.Position + Vector3.new(math.sin(tt) * 1.6, -1.1, math.cos(tt * 0.7) * 0.8) * d
					if np.Y <= floorY then landed = true np = Vector3.new(np.X, floorY, np.Z) end
					p.CFrame = CFrame.new(np) * CFrame.Angles(math.sin(tt) * 0.9, tt * 0.3, math.cos(tt) * 0.5)
				end
				if t > 0.65 then p.Transparency = (t - 0.65) / 0.35 end
			end, function() free("feather", p) live.feather -= 1 end)
		end
	end
end

-- Hollowstar: a ghost between life and death; legs and flanks dissolve and re-form, fog wraps it
Body.Hollowstar = function(horse, s)
	local b = horse:FindFirstChild("Body")
	if not b then return end
	local parts = bodyParts(horse)
	s.ghost = {}
	for i, p in ipairs(parts) do
		p.Material = Enum.Material.Glass
		local seg = p:GetAttribute("Seg") or ""
		local fades = seg:match("Upper") or seg:match("Lower") or seg == "Body"
		table.insert(s.ghost, { p = p, base = 0.35, amp = fades and 0.55 or 0.15, ph = i * 1.7, rate = 0.25 + (i % 5) * 0.06 })
	end
	local fog = { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(190, 210, 235)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.7), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new(2.5, 6), Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.1, 0.5), SpreadAngle = Vector2.new(180, 30),
		Drag = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-6, 6), Rate = 8 }
	s.fog = emitter(b, fog)
	local low = Instance.new("Attachment")
	low.Parent = b
	low.WorldPosition = horse:GetPivot().Position
	s.lowfog = emitter(low, fog)
	s.lowfog.Size = NumberSequence.new(4, 9)
	s.tick = function(dt, speed, wG)
		local still = math.clamp(1 - speed / 12, 0, 1)
		s.fog.Rate = (5 + 10 * still) * dens
		s.lowfog.Rate = (3 + 9 * still + 6 * wG) * dens
		s.lowfog.Speed = NumberRange.new(0.1 + wG * 0.2, 0.4 + wG * 0.6)
		local t = os.clock()
		for _, g in ipairs(s.ghost) do
			local n = math.noise(t * g.rate, g.ph)
			g.p.Transparency = math.clamp(g.base + g.amp * (0.5 + n), 0.25, 0.92)
		end
	end
end

-- the Primordial Steed: pollen drifting off its summer back, a trail of shed leaves, frost breath
Body.Primordial = function(horse, s)
	local b = horse:FindFirstChild("Body")
	if not b then return end
	s.pollen = emitter(b, { Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(245, 225, 120)), LightEmission = 0.4, Size = NumberSequence.new(0.1, 0.18),
		Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.1, 0.4), Acceleration = Vector3.new(0, 0.15, 0), SpreadAngle = Vector2.new(180, 180), Rate = 6 * dens,
		Shape = Enum.ParticleEmitterShape.Box })
	local tailPart
	for _, p in ipairs(horse:GetDescendants()) do
		if p:IsA("BasePart") and (p:GetAttribute("Seg") or ""):match("^TF%d") then tailPart = p end
	end
	local acc = 0
	s.tick = function(dt, speed)
		if not tailPart then return end
		acc += dt * (0.8 + speed * 0.12) * dens
		while acc >= 1 do
			acc -= 1
			dropLeaf(tailPart.Position + Vector3.new((math.random() - 0.5), (math.random() - 0.5), (math.random() - 0.5)), horse:GetAttribute("Size") or 1, 9)
		end
	end
end

---------------------------------------------------------------------------
-- Accord: spectral riders that fall in behind it in a wedge while it gallops
---------------------------------------------------------------------------
local spectresAlive = 0
local function makeSpectre(horse, rider)
	local m = Instance.new("Model")
	m.Name = "Spectre"
	local srcs, copies = {}, {}
	local function take(model)
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "HumanoidRootPart" then
				local c = p:Clone()
				for _, k in ipairs(c:GetChildren()) do
					if not (k:IsA("SpecialMesh") or k:IsA("DataModelMesh")) then k:Destroy() end
				end
				c.Anchored = true
				c.CanCollide = false
				c.CanQuery = false
				c.CanTouch = false
				c.CastShadow = false
				c.Material = Enum.Material.ForceField
				c.Color = C.spectre.color
				c.Transparency = 1
				if c:IsA("MeshPart") then c.TextureID = "" end
				c.Parent = m
				table.insert(srcs, p)
				table.insert(copies, c)
			end
		end
	end
	take(horse)
	if rider then take(rider) end
	m.Parent = folder
	return m, srcs, copies
end

local function spectreTick(horse, s, dt, wG)
	local root = horse:FindFirstChild("HumanoidRootPart")
	if not root then return end
	-- the leader's path, so followers ride where it rode
	table.insert(s.path, { t = os.clock(), cf = root.CFrame })
	while #s.path > 0 and os.clock() - s.path[1].t > 3 do table.remove(s.path, 1) end
	s.spectreT += dt
	if wG > 0.7 and s.spectreT >= C.spectre.every and #s.spectres == 0 then
		s.spectreT = 0
		if math.random() < C.spectre.chance and spectresAlive < C.maxSpectres then
			local seat = horse:FindFirstChild("Saddle Seat", true)
			local occ = seat and seat:IsA("Seat") and seat.Occupant
			local rider = occ and occ.Parent
			local n = math.min(math.random(C.spectre.count[1], C.spectre.count[2]), C.maxSpectres - spectresAlive)
			if dens < 0.5 then n = math.min(n, 2) end
			for i = 1, n do
				local m, srcs, copies = makeSpectre(horse, rider)
				local row = math.ceil(i / 2)
				local side = (i % 2 == 0) and 1 or -1
				spectresAlive += 1
				table.insert(s.spectres, { m = m, srcs = srcs, copies = copies, back = row * C.spectre.spacing, side = side * row * C.spectre.spread,
					delay = row * 0.35, life = C.spectre.life[1] + math.random() * (C.spectre.life[2] - C.spectre.life[1]), t = 0 })
			end
		end
	end
	local leaderRoot = root.CFrame
	for i = #s.spectres, 1, -1 do
		local sp = s.spectres[i]
		sp.t += dt
		-- the leader's pose at a moment just past, carried back into formation
		local past = s.path[1]
		local want = os.clock() - sp.delay
		for _, e in ipairs(s.path) do if e.t <= want then past = e end end
		local base = past.cf * CFrame.new(sp.side, 0, sp.back)
		local fade = math.min(1, sp.t / 1, (sp.life - sp.t) / 1.5)
		if wG < 0.3 then sp.life = math.min(sp.life, sp.t + 1.5) end
		local tr = 1 - (1 - C.spectre.transparency) * math.clamp(fade, 0, 1)
		local cfs = table.create(#sp.copies)
		for k, src in ipairs(sp.srcs) do
			if src.Parent then
				cfs[k] = base * leaderRoot:ToObjectSpace(src.CFrame)
			else
				cfs[k] = sp.copies[k].CFrame
			end
			sp.copies[k].Transparency = tr
		end
		workspace:BulkMoveTo(sp.copies, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if sp.t >= sp.life then
			sp.m:Destroy()
			table.remove(s.spectres, i)
			spectresAlive -= 1
		end
	end
end

---------------------------------------------------------------------------
-- per frame, per horse
---------------------------------------------------------------------------
function FX.step(horse, dt, dist)
	local s = hstate(horse)
	if dist > C.range then
		-- out of range: drop followers and quiet the emitters
		for _, sp in ipairs(s.spectres) do sp.m:Destroy() spectresAlive -= 1 end
		table.clear(s.spectres)
		-- once, on leaving range (this used to walk the whole horse every frame)
		if not s.off then
			for _, e in ipairs(horse:GetDescendants()) do
				if e:IsA("ParticleEmitter") and e.Parent and e:GetAttribute("FX") then e.Enabled = false end
			end
		end
		s.off = true
		return
	end
	if s.off then
		for _, e in ipairs(horse:GetDescendants()) do
			if e:IsA("ParticleEmitter") and e:GetAttribute("FX") then e.Enabled = true end
		end
		s.off = false
	end
	local id = horse:GetAttribute("Iconic") or (horse:GetAttribute("Body") == "Primordial" and "Primordial")
	if not s.body then
		s.body = true
		local fn = Body[id]
		if fn then
			local before = {}
			for _, e in ipairs(horse:GetDescendants()) do before[e] = true end
			fn(horse, s)
			for _, e in ipairs(horse:GetDescendants()) do
				if not before[e] and e:IsA("ParticleEmitter") then e:SetAttribute("FX", true) end
			end
		end
	end
	local speed = horse:GetAttribute("GroundSpeed") or 0
	local wG = horse:GetAttribute("W_Gallop") or 0
	if s.tick then s.tick(dt, speed, wG) end
	if id == "Accord" then spectreTick(horse, s, dt, wG) end
end

---------------------------------------------------------------------------
-- the world hush: a ring goes out, colour drains to grey-violet, the world
-- goes quiet for a moment, then everything snaps back. Time does not stop.
---------------------------------------------------------------------------
local hushing = false
function FX.hush(origin)
	local H = C.hush
	local char = Players.LocalPlayer.Character
	local me = char and char:FindFirstChild("HumanoidRootPart")
	if not me or (me.Position - origin).Magnitude > H.radius or hushing then return end
	hushing = true
	-- the ring
	local ring = part("print")
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = H.tint
	ring.Transparency = 0.3
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.CFrame = CFrame.new(origin) * CFrame.Angles(0, 0, math.rad(90))
	local shell = part("print")
	shell.Shape = Enum.PartType.Ball
	shell.Material = Enum.Material.ForceField
	shell.Color = H.tint
	shell.Size = Vector3.new(2, 2, 2)
	shell.CFrame = CFrame.new(origin)
	job(H.ringTime, function(t)
		local d = 2 + H.ringSize * t
		ring.Size = Vector3.new(0.3, d, d)
		ring.Transparency = 0.3 + 0.7 * t
		shell.Size = Vector3.new(d, d, d)
		shell.Transparency = t
	end, function() free("print", ring) free("print", shell) end)
	-- colour drains
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Hush"
	cc.Parent = Lighting
	TweenService:Create(cc, TweenInfo.new(0.15), { Saturation = H.saturation, TintColor = H.tint, Contrast = 0.1 }):Play()
	-- sound cuts out
	local muted = {}
	-- world sounds play through the PerceptionWorld group (ConditionClient), so muting
	-- the group covers them; ambience lives under SoundService. This used to walk
	-- every instance in the game (~265k on a client) on each hush.
	local SoundService = game:GetService("SoundService")
	local group = SoundService:FindFirstChild("PerceptionWorld")
	if group and group:IsA("SoundGroup") and group.Volume > 0 then
		table.insert(muted, { group, group.Volume })
		group.Volume = 0
	end
	for _, snd in ipairs(SoundService:GetDescendants()) do
		if snd:IsA("Sound") and snd.IsPlaying and snd.Volume > 0 then
			table.insert(muted, { snd, snd.Volume })
			snd.Volume = 0
		end
		if #muted > 200 then break end
	end
	task.delay(H.hold, function()
		local tw = TweenService:Create(cc, TweenInfo.new(0.12), { Saturation = 0, TintColor = Color3.new(1, 1, 1), Contrast = 0 })
		tw:Play()
		tw.Completed:Connect(function() cc:Destroy() end)
		for _, m in ipairs(muted) do
			if m[1].Parent then m[1].Volume = m[2] end
		end
		hushing = false
	end)
end

---------------------------------------------------------------------------
RunService.Heartbeat:Connect(function(dt)
	densT += dt
	if densT > 5 then densT = 0 dens = density() end
	for i = #jobs, 1, -1 do
		local j = jobs[i]
		j.t += dt
		local stop = j.fn(math.min(1, j.t / j.dur))
		if stop or j.t >= j.dur then
			table.remove(jobs, i)
			if j.done then j.done() end
		end
	end
end)

return FX
