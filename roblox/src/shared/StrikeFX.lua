--!strict
-- Purpose: the look of strikes landing (client): sword wind that leaves the blade, blood thrown by a hit, cracks where a body is driven into a wall or the floor.
-- Dependencies: StrikeData, ObjectPool, LimbData, GrassSystem (optional, wind lays the grass); the combat client's swing trails (SwingTrail) and CombatRemote "Hit".
-- Public: StrikeFX.start(), .stop(), .stats(), .crack(position, normal, colour?, material?), .blood(target, attacker, region?, kind).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local LimbData = require(ReplicatedStorage:WaitForChild("LimbData")) :: any

local WIND, BLOOD, CRACK, DEBRIS = CFG.Wind, CFG.Blood, CFG.Crack, CFG.Debris
local UP = Vector3.yAxis
local TAU = math.pi * 2

local StrikeFX = {}

type Effect = { step: (now: number, dt: number) -> boolean, done: () -> () }
type Sampling = { trail: Trail, a0: Attachment, a1: Attachment, tips: { Vector3 }, bases: { Vector3 }, body: Model? }

local player = Players.LocalPlayer
local effects: { Effect } = {}
local sampling: { [Trail]: Sampling } = {}
local hooked: { [Trail]: RBXScriptConnection } = {}
local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil
local started = false
local folder: Folder? = nil
local windAlive, dropsAlive = 0, 0
local splats: { { part: Part, born: number } } = {}
local cracks: { { parts: { Part }, born: number, retire: boolean } } = {}
local grass: any = nil

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function level(): number
	local value = player and player:GetAttribute("Quality")
	if typeof(value) == "number" then return math.clamp(math.floor(value), 0, 3) end
	return 3
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function pick(range: { number }, rng: Random?): number
	local u = if rng then rng:NextNumber() else math.random()
	return range[1] + (range[2] - range[1]) * u
end

local function fxFolder(): Folder
	if folder and folder.Parent then return folder end
	local f = Instance.new("Folder")
	f.Name = "StrikeFX"
	f.Parent = workspace
	folder = f
	return f
end

local function tooFar(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return not camera or (camera.CFrame.Position - position).Magnitude > CFG.Range
end

local function plain(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.Locked = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local blockPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeBlock"
	plain(part)
	return part
end, 160)

local ballPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeDrop"
	part.Shape = Enum.PartType.Ball
	plain(part)
	return part
end, 80)

local discPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeDisc"
	part.Shape = Enum.PartType.Cylinder
	plain(part)
	return part
end, 60)

local function take(pool: any, colour: Color3, material: Enum.Material, transparency: number): Part
	local part = pool:take() :: Part
	part.Color = colour
	part.Material = material
	part.Transparency = transparency
	part.Parent = fxFolder()
	return part
end

local function give(part: Part)
	if part.Name == "StrikeDrop" then
		ballPool:give(part)
	elseif part.Name == "StrikeDisc" then
		discPool:give(part)
	else
		blockPool:give(part)
	end
end

local function run(effect: Effect)
	table.insert(effects, effect)
end

local function grassSystem(): any
	if grass == nil then
		local module = ReplicatedStorage:FindFirstChild("GrassSystem")
		local ok, result = pcall(function() return module and (require :: any)(module) end)
		grass = ok and result or false
	end
	return grass
end

-- the character a part belongs to (a model with a Humanoid), or nil
local function bodyOf(inst: Instance): Model?
	local node: Instance? = inst
	while node and node ~= workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return node end
		node = node.Parent
	end
	return nil
end

local worldParams = RaycastParams.new()
worldParams.FilterType = Enum.RaycastFilterType.Exclude
worldParams.RespectCanCollide = true
worldParams.IgnoreWater = true

-- a ray that only stops on the fixed world: bodies and anything loose are passed through
local function worldRay(origin: Vector3, direction: Vector3, ignore: { Instance }): RaycastResult?
	worldParams.FilterDescendantsInstances = ignore
	for _ = 1, 3 do
		local hit = workspace:Raycast(origin, direction, worldParams)
		if not hit then return nil end
		local inst = hit.Instance
		if inst:IsA("Terrain") or (inst.Anchored and not bodyOf(inst)) then return hit end
		table.insert(ignore, bodyOf(inst) or inst)
		worldParams.FilterDescendantsInstances = ignore
	end
	return nil
end

local function surfaceColour(hit: RaycastResult): Color3
	if hit.Instance:IsA("Terrain") then return workspace.Terrain:GetMaterialColor(hit.Material) end
	return (hit.Instance :: BasePart).Color
end

local function across(normal: Vector3): (Vector3, Vector3)
	local u = if math.abs(normal.Y) < 0.9 then normal:Cross(UP).Unit else normal:Cross(Vector3.xAxis).Unit
	return u, normal:Cross(u).Unit
end

---------------------------------------------------------------------------
-- Sword wind
---------------------------------------------------------------------------
-- Even points along a sampled path, by distance travelled.
local function resample(path: { Vector3 }, count: number): ({ Vector3 }, number)
	local lengths = { 0 }
	for i = 2, #path do
		lengths[i] = lengths[i - 1] + (path[i] - path[i - 1]).Magnitude
	end
	local total = lengths[#path]
	local out: { Vector3 } = {}
	local j = 1
	for k = 1, count do
		local want = total * (k - 1) / (count - 1)
		while j < #path - 1 and lengths[j + 1] < want do j += 1 end
		local span = lengths[j + 1] - lengths[j]
		local t = if span > 1e-6 then (want - lengths[j]) / span else 0
		out[k] = path[j]:Lerp(path[j + 1], math.clamp(t, 0, 1))
	end
	return out, total
end

local function emitWind(s: Sampling)
	local tips, bases = s.tips, s.bases
	if #tips < 3 or windAlive >= (WIND.Max[level()] or 0) then return end
	local points, arc = resample(tips, WIND.Points)
	if arc < WIND.MinArc then return end
	local roots = resample(bases, WIND.Points)
	local life = s.trail.Lifetime -- read now: a new trail is born enabled before its lifetime is set
	local strength = math.clamp((life - WIND.Life[1]) / (WIND.Life[2] - WIND.Life[1]), 0, 1)
	local low = level() == 0
	if low and strength < WIND.Level0MinStrength then return end
	local chord = (points[#points] - points[1]).Magnitude
	local thrust = chord / arc >= WIND.Thrust
	-- the way it flies: where the body faces, else along the cut
	local root = s.body and s.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heading = if root then root.CFrame.LookVector else (points[#points] - points[1]).Unit
	if thrust then heading = (points[#points] - points[1]).Unit end
	local centre = Vector3.zero
	for _, p in roots do centre += p end
	centre /= #roots
	local width = lerp(WIND.Width[1], WIND.Width[2], strength)
	local travel = lerp(WIND.Travel[1], WIND.Travel[2], strength)
	local grow = lerp(WIND.Grow[1], WIND.Grow[2], strength)
	local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
	local alpha = lerp(WIND.Alpha[1], WIND.Alpha[2], strength)
	-- the crescent sits just off the edge: the air the blade pushed, not the blade
	local edge: { Vector3 } = {}
	for i, p in points do
		local out = p - roots[i]
		edge[i] = p + (if out.Magnitude > 1e-3 then out.Unit * width * 0.6 else Vector3.zero)
	end
	local parts: { Part } = {}
	local rims: { Part } = {}
	for _ = 1, #edge - 1 do
		table.insert(parts, take(blockPool, WIND.Color, if low then WIND.Level0Material else WIND.Material, alpha))
		if not low then table.insert(rims, take(blockPool, WIND.Rim.Color, Enum.Material.SmoothPlastic, 1 - (1 - WIND.Rim.Alpha) * (1 - alpha))) end
	end
	windAlive += 1
	local t0 = os.clock()
	local moved: { BasePart } = {}
	local frames: { CFrame } = {}
	local function place(u: number)
		local spread = 1 + (grow - 1) * u
		local shift = heading * travel * (1 - (1 - u) * (1 - u))
		table.clear(moved)
		table.clear(frames)
		for i, part in parts do
			local a = centre + (edge[i] - centre) * spread + shift
			local b = centre + (edge[i + 1] - centre) * spread + shift
			local along = b - a
			local length = along.Magnitude
			if length > 1e-3 then
				local mid = (a + b) / 2
				local radial = (mid - (centre + shift))
				radial -= along.Unit * radial:Dot(along.Unit)
				if radial.Magnitude < 1e-3 then radial = along:Cross(UP) end
				local taper = math.sin(math.pi * (i - 0.5) / #parts)
				local w = math.max(0.02, width * taper * spread)
				part.Size = Vector3.new(w, WIND.Thick, length + 0.05)
				local frame = CFrame.lookAt(mid, b, radial.Unit:Cross(along.Unit))
				table.insert(moved, part)
				table.insert(frames, frame)
				local rim = rims[i]
				if rim then
					-- on the inner (trailing) edge, a little behind the core
					rim.Size = Vector3.new(WIND.Rim.Width, WIND.Thick, length + 0.05)
					table.insert(moved, rim)
					table.insert(frames, frame * CFrame.new(-(w / 2), 0, 0) - heading * WIND.Rim.Behind)
				end
			end
		end
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	place(0)
	local field = grassSystem()
	if field and field.sweep then
		field.sweep(centre, heading, travel + chord, width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
	end
	run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			place(u)
			local fade = alpha + (1 - alpha) * u ^ 1.2
			for _, part in parts do part.Transparency = fade end
			for _, rim in rims do rim.Transparency = 1 - (1 - WIND.Rim.Alpha) * (1 - fade) end
			return true
		end,
		done = function()
			for _, part in parts do give(part) end
			for _, rim in rims do give(rim) end
			windAlive -= 1
		end,
	})
end

local function onTrailEnabled(trail: Trail)
	if trail.Enabled then
		local a0, a1 = trail.Attachment0, trail.Attachment1
		if not (a0 and a1) or tooFar(a1.WorldPosition) then return end
		sampling[trail] = { trail = trail, a0 = a0, a1 = a1, tips = {}, bases = {}, body = bodyOf(trail) }
	else
		local s = sampling[trail]
		sampling[trail] = nil
		if s then emitWind(s) end
	end
end

local function hookTrail(inst: Instance)
	if not inst:IsA("Trail") or inst.Name ~= "SwingTrail" or hooked[inst] then return end
	local trail = inst :: Trail
	hooked[trail] = trail:GetPropertyChangedSignal("Enabled"):Connect(function()
		onTrailEnabled(trail)
	end)
	trail.Destroying:Connect(function()
		local c = hooked[trail]
		if c then c:Disconnect() end
		hooked[trail] = nil
		sampling[trail] = nil
	end)
	if trail.Enabled then onTrailEnabled(trail) end
end

---------------------------------------------------------------------------
-- Blood
---------------------------------------------------------------------------
local function splat(hit: RaycastResult, size: number)
	local cap = BLOOD.MaxSplats[level()] or 0
	if cap <= 0 then return end
	while #splats >= cap do
		local old = table.remove(splats, 1)
		if old then give(old.part) end
	end
	local S = BLOOD.Splat
	local part = take(discPool, BLOOD.Color:Lerp(Color3.new(0, 0, 0), 1 - S.Darken), Enum.Material.SmoothPlastic, 0.05)
	local d = lerp(S.Size[1], S.Size[2], math.clamp(size / BLOOD.Size[2], 0, 1))
	local u = across(hit.Normal)
	part.Size = Vector3.new(S.Thick, d, d * (0.7 + math.random() * 0.5))
	part.CFrame = CFrame.fromMatrix(hit.Position + hit.Normal * (S.Thick / 2 + 0.005), hit.Normal, u)
	table.insert(splats, { part = part, born = os.clock() })
end

function StrikeFX.blood(target: Model, attacker: Model?, region: string?, kind: string)
	local drops = BLOOD.Drops[kind] or BLOOD.Drops.light
	local count = math.floor(drops * (BLOOD.Share[level()] or 0) + 0.5)
	local underOnly = count <= 0 and drops > 0 and level() == 0 and BLOOD.Level0Splat
	if count <= 0 and not underOnly then return end
	local names = region and LimbData.Parts and LimbData.Parts[region]
	local host = (names and target:FindFirstChild(names[1])) or target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")
	if not host or not host:IsA("BasePart") or tooFar(host.Position) then return end
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dir = if from then (host.Position - from.Position) * Vector3.new(1, 0, 1) else host.CFrame.LookVector
	dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.xAxis
	local gravity = workspace.Gravity * BLOOD.Gravity
	local ignore: { Instance } = { target, fxFolder() }
	if attacker then table.insert(ignore, attacker) end
	if underOnly then
		local below = worldRay(host.Position + dir, -UP * 8, table.clone(ignore))
		if below then splat(below, BLOOD.Size[2]) end
		return
	end
	for _ = 1, count do
		if dropsAlive >= BLOOD.MaxDrops then break end
		local size = pick(BLOOD.Size)
		local drop = take(ballPool, BLOOD.Color, Enum.Material.SmoothPlastic, 0)
		drop.Size = Vector3.new(size, size, size)
		local side = dir:Cross(UP)
		local v = dir * pick(BLOOD.Speed) + UP * pick(BLOOD.Rise) + side * ((math.random() * 2 - 1) * BLOOD.Spread)
		local pos = host.Position + dir * (host.Size.Z / 2)
		drop.CFrame = CFrame.new(pos)
		dropsAlive += 1
		local t0 = os.clock()
		run({
			step = function(now: number, dt: number): boolean
				if now - t0 > BLOOD.DropLife then return false end
				local nextPos = pos + v * dt
				v -= UP * gravity * dt
				local hit = worldRay(pos, nextPos - pos, table.clone(ignore))
				if hit then
					splat(hit, size)
					return false
				end
				pos = nextPos
				drop.CFrame = CFrame.new(pos)
				return true
			end,
			done = function()
				give(drop)
				dropsAlive -= 1
			end,
		})
	end
end

---------------------------------------------------------------------------
-- Cracks, chips and dust
---------------------------------------------------------------------------
local function chips(position: Vector3, normal: Vector3, colour: Color3, material: Enum.Material)
	local q = level()
	local count = DEBRIS.Count[q] or 0
	local gravity = workspace.Gravity * 0.8
	for _ = 1, count do
		local size = pick(DEBRIS.Size)
		local chip = take(blockPool, colour, material, 0)
		chip.Size = Vector3.new(size, size * 0.7, size * 0.9)
		local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.2
		local v = (normal + spread).Unit * pick(DEBRIS.Speed)
		local spin = Vector3.new(math.random(), math.random(), math.random()) * 12
		local pos, t0 = position + normal * 0.2, os.clock()
		run({
			step = function(now: number, dt: number): boolean
				local t = now - t0
				if t >= DEBRIS.Life then return false end
				v -= UP * gravity * dt
				pos += v * dt
				chip.CFrame = CFrame.new(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				chip.Transparency = math.max(0, (t / DEBRIS.Life - 0.6) / 0.4)
				return true
			end,
			done = function() give(chip) end,
		})
	end
	local D = DEBRIS.Dust
	if q < 2 then return end
	for _ = 1, D.Count do
		-- toward fog, but never darker than the surface (a dark halo reads as soot)
		local toward = colour:Lerp(D.Color, D.TowardFog)
		local tint = Color3.new(math.max(colour.R, toward.R), math.max(colour.G, toward.G), math.max(colour.B, toward.B))
		local puff = take(ballPool, tint, Enum.Material.SmoothPlastic, D.Alpha)
		local size = pick(D.Size)
		local drift = (normal + Vector3.new(math.random() - 0.5, math.random() * 0.4, math.random() - 0.5)).Unit * 2.2
		local t0 = os.clock()
		run({
			step = function(now: number): boolean
				local u = (now - t0) / D.Life
				if u >= 1 then return false end
				local d = size * (0.5 + u)
				puff.Size = Vector3.new(d, d, d)
				puff.CFrame = CFrame.new(position + normal * 0.4 + drift * u)
				puff.Transparency = D.Alpha + (1 - D.Alpha) * u
				return true
			end,
			done = function() give(puff) end,
		})
	end
end

-- Breaks a surface at a point: jagged dark lines running out from a dark dent, with chips and dust.
function StrikeFX.crack(position: Vector3, normal: Vector3, colour: Color3?, material: Enum.Material?)
	local cap = CRACK.Max[level()] or 0
	if cap <= 0 or tooFar(position) then return end
	for i = 1, #cracks - cap + 1 do
		local old = cracks[i]
		if old then old.retire = true end
	end
	local base = colour or CRACK.Fallback
	local dark = base:Lerp(Color3.new(0, 0, 0), 1 - CRACK.Darken)
	local u, v = across(normal)
	local parts: { Part } = {}
	local reach: { number } = {} -- each piece's share of the way out, for drawing the crack outward
	local dent = take(discPool, dark, Enum.Material.SmoothPlastic, 0)
	dent.Size = Vector3.new(CRACK.Thick, CRACK.Dent, CRACK.Dent)
	dent.CFrame = CFrame.fromMatrix(position + normal * CRACK.Lift, normal, u)
	table.insert(parts, dent)
	table.insert(reach, 0)
	local rays = math.random(CRACK.Rays[1], CRACK.Rays[2])
	for r = 1, rays do
		local angle = (r - 1 + math.random() * 0.6) / rays * TAU
		local dir = u * math.cos(angle) + v * math.sin(angle)
		local length = pick(CRACK.Length)
		local at = position
		local width = pick(CRACK.Width)
		for b = 1, CRACK.Bends do
			local bend = math.rad((math.random() * 2 - 1) * 28)
			dir = (dir * math.cos(bend) + normal:Cross(dir) * math.sin(bend)).Unit
			local seg = length / CRACK.Bends
			local nextAt = at + dir * seg
			local w = width * (1 - (b - 1) / CRACK.Bends * 0.7)
			local part = take(blockPool, dark, Enum.Material.SmoothPlastic, 0)
			part.Size = Vector3.new(w, CRACK.Thick, seg + w * 0.5)
			part.CFrame = CFrame.lookAt((at + nextAt) / 2 + normal * CRACK.Lift, nextAt + normal * CRACK.Lift, normal)
			table.insert(parts, part)
			table.insert(reach, b / CRACK.Bends)
			part.Transparency = 1
			at = nextAt
		end
	end
	local entry = { parts = parts, born = os.clock(), retire = false }
	table.insert(cracks, entry)
	if level() > 0 then chips(position, normal, base, material or Enum.Material.Slate) end
	run({
		step = function(now: number): boolean
			local age = now - entry.born
			if entry.retire and age < CRACK.Stay then entry.born = now - CRACK.Stay end
			if age <= CRACK.Draw + 0.05 then
				local out = age / CRACK.Draw
				for i, part in parts do part.Transparency = if reach[i] <= out then 0 else 1 end
			end
			if age < CRACK.Stay then return true end
			local u2 = (age - CRACK.Stay) / CRACK.Fade
			if u2 >= 1 then return false end
			for _, part in parts do part.Transparency = u2 end
			return true
		end,
		done = function()
			for _, part in parts do give(part) end
			local i = table.find(cracks, entry)
			if i then table.remove(cracks, i) end
		end,
	})
end

-- A body thrown by a hit: the first wall it meets cracks; a knockdown also cracks the floor it lands on.
local function watchThrow(target: Model, attacker: Model?, reaction: string?)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or tooFar(root.Position) or (CRACK.Max[level()] or 0) <= 0 then return end
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local dir = if from then (root.Position - from.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	if dir.Magnitude < 1e-3 then return end
	dir = dir.Unit
	local t0 = os.clock()
	local walled, floored = false, reaction ~= "knockdown"
	local function hitsWorld(hit: RaycastResult?): boolean
		return hit ~= nil and not CollectionService:HasTag(hit.Instance, CRACK.NeverTag)
	end
	run({
		step = function(now: number): boolean
			local t = now - t0
			if not root.Parent then return false end
			if not walled and t <= CRACK.Watch then
				local ignore: { Instance } = { target, fxFolder() }
				if attacker then table.insert(ignore, attacker) end
				local hit = worldRay(root.Position, dir * CRACK.Reach, ignore)
				if hit and hitsWorld(hit) and math.abs(hit.Normal.Y) < 0.55 then
					walled = true
					StrikeFX.crack(hit.Position, hit.Normal, surfaceColour(hit), hit.Material)
				end
			end
			if not floored and t >= CRACK.FloorAfter then
				floored = true
				local hit = worldRay(root.Position, -UP * 6, { target, fxFolder() })
				if hit and hitsWorld(hit) and hit.Normal.Y >= 0.55 then
					StrikeFX.crack(hit.Position, hit.Normal, surfaceColour(hit), hit.Material)
				end
			end
			return (not walled and t <= CRACK.Watch) or not floored
		end,
		done = function() end,
	})
end

local function onHit(target: any, attacker: any, region: any, _: any, finisher: any, info: any)
	if typeof(target) ~= "Instance" or not target:IsA("Model") then return end
	local kind = if type(info) == "table" and type(info.kind) == "string" then info.kind else "light"
	local reaction = if type(info) == "table" and type(info.reaction) == "string" then info.reaction else nil
	local by = if typeof(attacker) == "Instance" and attacker:IsA("Model") and attacker ~= target then attacker else nil
	if finisher == true then kind = "finisher" end
	StrikeFX.blood(target, by, if type(region) == "string" then region else nil, kind)
	if finisher == true or (reaction and CRACK.Reactions[reaction]) then
		watchThrow(target, by, if finisher == true then "knockdown" else reaction)
	end
end

---------------------------------------------------------------------------
-- The one loop: runs only while something is alive
---------------------------------------------------------------------------
local function step(dt: number)
	local now = os.clock()
	for trail, s in sampling do
		if not trail.Parent then
			sampling[trail] = nil
		elseif #s.tips < 60 then
			table.insert(s.tips, s.a1.WorldPosition)
			table.insert(s.bases, s.a0.WorldPosition)
		end
	end
	local i = 1
	while i <= #effects do
		local effect = effects[i]
		local ok, alive = pcall(effect.step, now, dt)
		if ok and alive then
			i += 1
		else
			effect.done()
			effects[i] = effects[#effects]
			effects[#effects] = nil
		end
	end
	-- splats fade out on their own clock (they are not effects: nothing moves)
	local S = BLOOD.Splat
	local j = 1
	while j <= #splats do
		local entry = splats[j]
		local age = now - entry.born
		if age >= S.Stay + S.Fade then
			give(entry.part)
			table.remove(splats, j)
		else
			if age > S.Stay then entry.part.Transparency = 0.05 + 0.95 * (age - S.Stay) / S.Fade end
			j += 1
		end
	end
end

function StrikeFX.start()
	if started then return end
	started = true
	stepConnection = RunService.Heartbeat:Connect(step)
	table.insert(connections, workspace.DescendantAdded:Connect(hookTrail))
	for _, other in Players:GetPlayers() do
		if other.Character then
			for _, inst in other.Character:GetDescendants() do hookTrail(inst) end
		end
	end
	local remote = ReplicatedStorage:WaitForChild("CombatRemote", 30)
	if remote and remote:IsA("RemoteEvent") then
		table.insert(connections, remote.OnClientEvent:Connect(function(event: any, ...: any)
			if event == "Hit" then onHit(...) end
		end))
	end
end

function StrikeFX.stop()
	started = false
	for _, c in connections do c:Disconnect() end
	table.clear(connections)
	for trail, c in hooked do
		c:Disconnect()
		hooked[trail] = nil
	end
	table.clear(sampling)
	if stepConnection then stepConnection:Disconnect() end
	stepConnection = nil
	for _, effect in effects do effect.done() end
	table.clear(effects)
	for _, entry in splats do give(entry.part) end
	table.clear(splats)
end

function StrikeFX.stats(): { effects: number, wind: number, drops: number, splats: number, cracks: number }
	return { effects = #effects, wind = windAlive, drops = dropsAlive, splats = #splats, cracks = #cracks }
end

return StrikeFX
