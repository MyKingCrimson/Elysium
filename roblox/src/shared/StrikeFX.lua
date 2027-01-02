--!strict
-- Purpose: the look of strikes (client): the ink stroke each blade draws (its own swing trail, restyled), the crescent that flies off
-- the real arc, the contact stack where a hit lands, blood thrown by a hit, cracks where a body is driven into a wall or the floor.
-- Dependencies: StrikeData, StrikeSchools (fire, storm, sea, holy, blood on top of the white strike), ObjectPool, LimbData, GrassSystem (optional, wind lays the grass); the combat client's swing trails (SwingTrail) and CombatRemote "Hit".
-- Public: StrikeFX.start(), .stop(), .stats(), .crack(position, normal, colour?, material?), .blood(target, attacker, region?, kind). Asset ids and numbers: StrikeData.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CFG = require(ReplicatedStorage:WaitForChild("StrikeData"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local Schools = require(ReplicatedStorage:WaitForChild("StrikeSchools"))
local Critical = require((script.Parent :: Instance):WaitForChild("StrikeCritical")) :: any
local Guard = require((script.Parent :: Instance):WaitForChild("StrikeGuard")) :: any
local LimbData = require(ReplicatedStorage:WaitForChild("LimbData")) :: any

local WIND, BLOOD, CRACK, DEBRIS = CFG.Wind, CFG.Blood, CFG.Crack, CFG.Debris
local ASSETS, TRAIL, CRES, CONTACT, COLORS, RIB, CUT = CFG.Assets, CFG.Trail, CFG.Crescent, CFG.Contact, CFG.Colors, CFG.Ribbon, CFG.Cut
local UP = Vector3.yAxis
-- the combat's own knowledge of a swing between two frames; a place without it gets the guess in `follow`
local swingWay = (function(): any
	local module = ReplicatedStorage:FindFirstChild("SwingWay")
	return if module then require(module) :: any else nil
end)()
local TAU = math.pi * 2

local StrikeFX = {}

type Effect = { step: (now: number, dt: number) -> boolean, done: () -> () }
-- Everything a blade did while its trail was on, and which part of that is the cut (follow, below).
-- speeds = of every step between two points; first, last = the cut's points; over = it has ended, and what follows is not
-- drawn; round = how level the blade circled at its fastest moment (levelOf); waited = seconds since it last moved;
-- least = the speed a cut of this move must reach, 0 = not known
type Path = { tips: { Vector3 }, bases: { Vector3 }, speeds: { number }, first: number, last: number, over: boolean, round: number, waited: number, least: number }
-- frame = the move's frame at the last point (SwingWay), seen = the blade on the last frame before the cut began; tips, bases = the cut so far; fed = the last point of the path the school has been told about
type Sampling = { trail: Trail, a0: Attachment, a1: Attachment, root: BasePart?, path: Path, tips: { Vector3 }, bases: { Vector3 }, fed: number, frame: number?, held: number?, stopped: boolean?, seen: { frame: number, tip: Vector3, base: Vector3 }?, body: Model?, life: number, colours: Colours, ribbon: Ribbon?, school: Schools.Swing? }
type Ribbon = { body: { Beam }, rim: { Beam }, inner: { Attachment }, outer: { Attachment }, edge: { Attachment }, grain: number } -- grain = where a burning cut opens first
type Swing = { tip: Vector3, base: Vector3, dir: Vector3?, thrust: boolean, at: number }
type Colours = { body: Color3, rim: Color3, cut: any } -- cut = the school's Cut table, nil for a plain strike
type Slot = { hit: Attachment, ground: Attachment, emitters: { [string]: ParticleEmitter } }

local player = Players.LocalPlayer
local effects: { Effect } = {}
local sampling: { [Trail]: Sampling } = {}
local answered: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- whose last cut was parried, blocked or broke a guard: what is left of it goes at once
local hooked: { [Trail]: RBXScriptConnection } = {}
local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil
local started = false
local folder: Folder? = nil
local windAlive, dropsAlive = 0, 0
local splats: { { part: Part, born: number } } = {}
local cracks: { { parts: { Part }, born: number, retire: boolean } } = {}
local grass: any = nil
local lastSwing: { [Model]: Swing } = setmetatable({}, { __mode = "k" }) :: any
local meshPools: { [string]: any } = {}
local slots: { Slot } = {}
local nextSlot = 0
local holder: Part? = nil
local ribbonHolder: Part? = nil
local freeRibbons: { Ribbon } = {}
local ribbonsAlive = 0
local hideTrail: (trail: Trail) -> ()
local flashes: { Highlight } = {}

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

local crackPool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeCrack"
	plain(part)
	part.Transparency = 1
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Parent = part
	return part
end, 12)

-- "rbxassetid://..." for an uploaded image, nil while its id is still 0
local function assetId(id: any): string?
	if type(id) == "number" and id > 0 then return "rbxassetid://" .. tostring(id) end
	return nil
end

local function colourAttr(body: Model?, name: string): Color3?
	local value = body and body:GetAttribute(name)
	return if typeof(value) == "Color3" then value else nil
end

-- The strike colours of a body: its own attributes, then the school it strikes in, then FxColor (rim), then its weapon's entry, then the defaults.
-- combatTint is the combat client's swing colour (a heavy's alarm), mixed into a default rim only.
local function coloursOf(body: Model?, combatTint: Color3?): Colours
	local weapon = body and body:GetAttribute("Weapon")
	local own = if type(weapon) == "string" then COLORS.Weapons[weapon] else nil
	local row = Schools.rowOf(body)
	local cut = row and row.Cut
	local rim = colourAttr(body, COLORS.Attributes.Rim) or (cut and cut.Rim) or colourAttr(body, "FxColor") or (own and own.Rim)
	if not rim then
		rim = if combatTint then COLORS.Rim:Lerp(combatTint, TRAIL.KeepTint) else COLORS.Rim
	end
	return {
		body = colourAttr(body, COLORS.Attributes.Body) or (cut and cut.Body) or (own and own.Body) or COLORS.Body,
		rim = rim :: Color3,
		cut = cut,
	}
end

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
	elseif part.Name == "StrikeCrack" then
		crackPool:give(part)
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

-- A thrust drives the point along the blade; a cut sweeps it sideways, however short or straight its path is.
local function isThrust(tips: { Vector3 }, bases: { Vector3 }): boolean
	local along, total = 0, 0
	for i = 2, #tips do
		local step, blade = tips[i] - tips[i - 1], tips[i] - bases[i]
		total += step.Magnitude
		if blade.Magnitude > 1e-3 then along += math.abs(step:Dot(blade.Unit)) end
	end
	return total > 1e-3 and along / total >= WIND.Thrust
end

-- The swing the blade is making (or just made): where its tip is, which way it travels, and whether it is a thrust.
local function swingOf(body: Model?): Swing?
	if not body then return nil end
	for _, s in sampling do
		local tips = s.tips
		if s.body == body and #tips >= 2 then
			local travel = tips[#tips] - tips[#tips - 1]
			return {
				tip = tips[#tips],
				base = s.bases[#tips],
				dir = if travel.Magnitude > 1e-3 then travel.Unit else nil,
				thrust = isThrust(tips, s.bases),
				at = os.clock(),
			}
		end
	end
	local last = lastSwing[body]
	if last and os.clock() - last.at <= CONTACT.Remember then return last end
	return nil
end

-- The weapon's own trail becomes the ink stroke: it is drawn wherever the blade goes, on every weapon and move.
-- Called after the combat client has set the swing's colour, lifetime and transparency.
-- The rim layer of a split stroke: a second trail on the same attachments, made once per weapon part.
local function rimTrailOf(trail: Trail): Trail
	local parent = trail.Parent :: Instance
	local rim = parent:FindFirstChild("SwingTrailRim")
	if rim and rim:IsA("Trail") then return rim end
	local made = Instance.new("Trail")
	made.Name = "SwingTrailRim"
	made.Attachment0, made.Attachment1 = trail.Attachment0, trail.Attachment1
	made.MinLength = 0
	made.LightInfluence = 0
	made.FaceCamera = false
	made.Enabled = false
	made.Parent = parent
	return made
end

local function inkLayer(trail: Trail, texture: string, colour: Color3, life: number)
	trail.Texture = texture
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.TextureLength = 1
	trail.LightEmission = TRAIL.LightEmission
	trail.Color = ColorSequence.new(colour)
	trail.Lifetime = life
	trail.Transparency = TRAIL.Transparency
	trail.WidthScale = TRAIL.WidthScale
end

-- The weapon's own trail becomes the ink stroke. Split masks: the trail draws the body and a twin draws the rim,
-- each in its own colour; else the baked two-value stroke, tinted by the rim colour.
local function restyle(trail: Trail, colours: Colours)
	local life = trail.Lifetime * TRAIL.LifeScale
	local body, rim = assetId(ASSETS.InkBody), assetId(ASSETS.InkRim)
	if body and rim then
		inkLayer(trail, body, colours.body, life)
		local twin = rimTrailOf(trail)
		inkLayer(twin, rim, colours.rim, life)
		twin.Enabled = true
		return
	end
	local baked = assetId(ASSETS.InkTrail)
	if baked then inkLayer(trail, baked, Color3.new(1, 1, 1):Lerp(colours.rim, TRAIL.KeepTint), life) end
end

-- A SurfaceAppearance template that can be tinted (its Color property), or nil.
local tintable: boolean? = nil
local function lookOf(name: string?): SurfaceAppearance?
	local templates = ReplicatedStorage:FindFirstChild(CRES.Folder)
	local look = name and templates and templates:FindFirstChild(name)
	if not (look and look:IsA("SurfaceAppearance")) then return nil end
	if tintable == nil then
		tintable = pcall(function() return (look :: any).Color end)
	end
	return if tintable then look else nil
end

-- A pooled copy of a crescent mesh, wearing the named look (or its own TextureID without one).
local function takeMesh(name: string, lookName: string?): MeshPart?
	local templates = ReplicatedStorage:FindFirstChild(CRES.Folder)
	local template = templates and templates:FindFirstChild(name)
	if not (template and template:IsA("MeshPart")) then return nil end
	local look = lookOf(lookName)
	local key = name .. ":" .. (if look then look.Name else "")
	local pool = meshPools[key]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part = (template :: MeshPart):Clone()
			plain(part)
			part.Material = CRES.Material
			if look then
				part.TextureID = ""
				look:Clone().Parent = part
			end
			return part
		end, CRES.Pool)
		meshPools[key] = pool
	end
	local part = pool:take() :: MeshPart
	part:SetAttribute("StrikePool", key)
	part.Parent = fxFolder()
	return part
end

local function tint(part: MeshPart, colour: Color3)
	local look = part:FindFirstChildOfClass("SurfaceAppearance")
	if look then (look :: any).Color = colour end
end

local function giveMesh(part: MeshPart)
	local pool = meshPools[part:GetAttribute("StrikePool") :: string]
	if pool then pool:give(part) else part:Destroy() end
end

-- The point the blade turned about: closest to every sampled blade line (base -> tip), by least squares.
-- The trail's base sits partway up the blade, so the bases alone would put the centre far too close to the tips.
local function pivotOf(points: { Vector3 }, roots: { Vector3 }): Vector3?
	local m11, m12, m13, m22, m23, m33 = 0, 0, 0, 0, 0, 0
	local b = Vector3.zero
	for i, a in roots do
		local d = points[i] - a
		if d.Magnitude > 1e-3 then
			d = d.Unit
			m11 += 1 - d.X * d.X
			m12 -= d.X * d.Y
			m13 -= d.X * d.Z
			m22 += 1 - d.Y * d.Y
			m23 -= d.Y * d.Z
			m33 += 1 - d.Z * d.Z
			b += a - d * d:Dot(a)
		end
	end
	local det = m11 * (m22 * m33 - m23 * m23) - m12 * (m12 * m33 - m23 * m13) + m13 * (m12 * m23 - m22 * m13)
	if math.abs(det) < 1e-4 then return nil end
	local x = (b.X * (m22 * m33 - m23 * m23) - m12 * (b.Y * m33 - m23 * b.Z) + m13 * (b.Y * m23 - m22 * b.Z)) / det
	local y = (m11 * (b.Y * m33 - m23 * b.Z) - b.X * (m12 * m33 - m23 * m13) + m13 * (m12 * b.Z - b.Y * m13)) / det
	local z = (m11 * (m22 * b.Z - b.Y * m23) - m12 * (m12 * b.Z - b.Y * m13) + b.X * (m12 * m23 - m22 * m13)) / det
	return Vector3.new(x, y, z)
end

-- The plane, centre, middle and radius of the arc the tip travelled (nil for a path with no turn in it).
local function fitArc(points: { Vector3 }, roots: { Vector3 }): (Vector3?, Vector3, Vector3, number)
	local centre = Vector3.zero
	for _, p in roots do centre += p end
	centre /= #roots
	local pivot = pivotOf(points, roots)
	-- trust the pivot only when it lies behind the bases, within a long blade's reach of the tips
	if pivot and (points[1] - pivot).Magnitude <= CRES.MaxRadius and (pivot - centre):Dot(points[math.ceil(#points / 2)] - centre) < 0 then
		centre = pivot
	end
	local normal = Vector3.zero
	for i = 1, #points - 1 do normal += (points[i] - centre):Cross(points[i + 1] - centre) end
	if normal.Magnitude < 1e-4 then return nil, UP, UP, 0 end
	normal = normal.Unit
	local radius = 0
	for _, p in points do
		local d = p - centre
		radius += (d - normal * d:Dot(normal)).Magnitude
	end
	radius /= #points
	local middle = points[math.ceil(#points / 2)] - centre
	middle -= normal * middle:Dot(normal)
	if middle.Magnitude < 1e-3 or radius < 1e-2 then return nil, UP, UP, 0 end
	return centre, normal, middle.Unit, radius
end

-- The crescent mesh laid on the real arc (head where the blade ended), then flown on. False when no template.
local function emitCrescent(points: { Vector3 }, roots: { Vector3 }, strength: number, thrust: boolean, heading: Vector3, colours: Colours): boolean
	local name = if thrust then "SlashThrust" elseif strength >= CRES.HeavyFrom then "SlashHeavy" else "SlashLight"
	local shape = CRES.Shapes[name]
	local frameAt: (spread: number, shift: Vector3) -> (CFrame, Vector3)
	if thrust then
		local start = points[1]
		local dir = (points[#points] - points[1]).Unit
		local width = lerp(CRES.ThrustWidth[1], CRES.ThrustWidth[2], strength)
		local length = (points[#points] - points[1]).Magnitude * CRES.ThrustLength
		frameAt = function(spread: number, shift: Vector3): (CFrame, Vector3)
			local scale = Vector3.new(width, width, length * spread)
			return CFrame.lookAt(start + shift, start + shift + dir) * CFrame.new(shape.Centre * scale), shape.Size * scale
		end
	else
		local centre, normal, middle, radius = fitArc(points, roots)
		if not centre then return false end
		-- the mesh runs tail (+X) to head (-X) turning about +Y, the way a swing turns about its own normal
		local turn = CFrame.lookAt(Vector3.zero, middle, if CRES.Flip then -normal else normal)
		local r = radius * CRES.Out * lerp(CRES.Scale[1], CRES.Scale[2], strength)
		frameAt = function(spread: number, shift: Vector3): (CFrame, Vector3)
			local R = r * spread
			return CFrame.new(centre + shift) * turn * CFrame.new(shape.Centre * R), shape.Size * R
		end
	end
	-- split looks: a body copy and a rim copy drawn over it, each in its own colour; else one baked copy
	local parts: { MeshPart } = {}
	local first = takeMesh(name, if thrust then CRES.Looks.Thrust else CRES.Looks.Body)
	if not first then return false end
	table.insert(parts, first)
	if first:FindFirstChildOfClass("SurfaceAppearance") then
		tint(first, if thrust then colours.rim else colours.body)
		if not thrust then
			local rim = takeMesh(name, CRES.Looks.Rim)
			if rim and rim:FindFirstChildOfClass("SurfaceAppearance") then
				tint(rim, colours.rim)
				table.insert(parts, rim)
			elseif rim then
				giveMesh(rim)
			end
		end
	end
	local travel = lerp(WIND.Travel[1], WIND.Travel[2], strength)
	local grow = lerp(WIND.Grow[1], WIND.Grow[2], strength)
	local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
	local alpha = lerp(CRES.Alpha[1], CRES.Alpha[2], strength)
	local function place(u: number)
		local frame, size = frameAt(1 + (grow - 1) * u, heading * travel * (1 - (1 - u) * (1 - u)))
		local camera = workspace.CurrentCamera
		local toward = if camera then (camera.CFrame.Position - frame.Position).Unit * CRES.RimLift else Vector3.zero
		for i, part in parts do
			part.Size = size
			part.CFrame = if i == 1 then frame else frame + toward
			part.Transparency = alpha + (1 - alpha) * u ^ 1.2
		end
	end
	place(0)
	windAlive += 1
	local t0 = os.clock()
	run({
		step = function(now: number): boolean
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			place(u)
			return true
		end,
		done = function()
			for _, part in parts do giveMesh(part) end
			windAlive -= 1
		end,
	})
	return true
end

local function emitShape(s: Sampling)
	local tips, bases = s.tips, s.bases
	if #tips < 3 or windAlive >= (WIND.Max[level()] or 0) then return end
	local points, arc = resample(tips, WIND.Points)
	if arc < WIND.MinArc then return end
	local roots = resample(bases, WIND.Points)
	local strength = math.clamp((s.life - WIND.Life[1]) / (WIND.Life[2] - WIND.Life[1]), 0, 1)
	local low = level() == 0
	if low and strength < WIND.Level0MinStrength then return end
	local chord = (points[#points] - points[1]).Magnitude
	local thrust = isThrust(tips, bases)
	-- the way it flies: where the body faces, else along the cut
	local root = s.body and s.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heading = if root then root.CFrame.LookVector else (points[#points] - points[1]).Unit
	if thrust then heading = (points[#points] - points[1]).Unit end
	local field = grassSystem()
	if emitCrescent(points, roots, strength, thrust, heading, s.colours) then
		if field and field.sweep then
			local width = lerp(WIND.Width[1], WIND.Width[2], strength)
			local seconds = lerp(WIND.Seconds[1], WIND.Seconds[2], strength)
			field.sweep(points[1], heading, lerp(WIND.Travel[1], WIND.Travel[2], strength) + chord, width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
		end
		return
	end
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

---------------------------------------------------------------------------
-- Slash ribbon: a band of Beams on the exact path the blade swept
---------------------------------------------------------------------------
local function ribbonParent(): Part
	if ribbonHolder and ribbonHolder.Parent then return ribbonHolder end
	local part = Instance.new("Part")
	part.Name = "StrikeRibbons"
	plain(part)
	part.Transparency = 1
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = CFrame.identity
	part.Parent = fxFolder()
	ribbonHolder = part
	table.clear(freeRibbons) -- their attachments went with the old holder
	return part
end

local function newBeam(a0: Attachment, a1: Attachment, texture: string?, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = false
	beam.LightInfluence = 0
	beam.LightEmission = RIB.LightEmission
	beam.Segments = RIB.Segments
	local id = if texture then assetId((ASSETS :: any)[texture]) else nil
	if id then
		beam.Texture = id
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
	end
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

local function takeRibbon(): Ribbon?
	if ribbonsAlive >= (WIND.Max[level()] or 0) then return nil end
	local parent = ribbonParent()
	local ribbon = table.remove(freeRibbons)
	if not ribbon then
		local made: Ribbon = { body = {}, rim = {}, inner = {}, outer = {}, edge = {}, grain = 0 }
		for k = 1, RIB.Keys do
			for _, list in { made.inner, made.outer, made.edge } do
				local a = Instance.new("Attachment")
				a.Parent = parent
				list[k] = a
			end
		end
		for k = 1, RIB.Keys - 1 do
			made.body[k] = newBeam(made.inner[k], made.inner[k + 1], RIB.Textures.Body, parent)
			made.rim[k] = newBeam(made.edge[k], made.edge[k + 1], nil, parent)
			made.rim[k].ZOffset = RIB.RimZ
		end
		ribbon = made
	end
	ribbon.grain = math.random() * 40
	ribbonsAlive += 1
	return ribbon
end

local function giveRibbon(ribbon: Ribbon)
	for _, beam in ribbon.body do beam.Enabled = false end
	for _, beam in ribbon.rim do beam.Enabled = false end
	ribbonsAlive -= 1
	if #freeRibbons < RIB.Pool and ribbon.inner[1].Parent == ribbonHolder then
		table.insert(freeRibbons, ribbon)
	else
		for _, list in { ribbon.body, ribbon.rim, ribbon.inner, ribbon.outer, ribbon.edge } do
			for _, inst in list :: { Instance } do inst:Destroy() end
		end
	end
end

-- Base and tip pairs evenly spaced along the tip's path (by distance), so both stay matched.
local function resamplePairs(tips: { Vector3 }, bases: { Vector3 }, count: number): ({ Vector3 }, { Vector3 })
	local lengths = { 0 }
	for i = 2, #tips do lengths[i] = lengths[i - 1] + (tips[i] - tips[i - 1]).Magnitude end
	local total = lengths[#tips]
	local outTips: { Vector3 }, outBases: { Vector3 } = {}, {}
	local j = 1
	for k = 1, count do
		local want = total * (k - 1) / (count - 1)
		while j < #tips - 1 and lengths[j + 1] < want do j += 1 end
		local span = lengths[j + 1] - lengths[j]
		local t = math.clamp(if span > 1e-6 then (want - lengths[j]) / span else 0, 0, 1)
		outTips[k] = tips[j]:Lerp(tips[j + 1], t)
		outBases[k] = bases[j]:Lerp(bases[j + 1], t)
	end
	return outTips, outBases
end

-- A frame whose X runs along the path (Beam curves bend along X) and whose width axis runs along the blade.
local function keyFrame(at: Vector3, along: Vector3, blade: Vector3): CFrame?
	if along.Magnitude < 1e-4 then return nil end
	local x = along.Unit
	local w = blade - x * blade:Dot(x)
	if w.Magnitude < 1e-4 then return nil end
	w = if RIB.Mirror then -w.Unit else w.Unit
	if RIB.WidthAxis == "Y" then return CFrame.fromMatrix(at, x, w, x:Cross(w)) end
	return CFrame.fromMatrix(at, x, w:Cross(x), w)
end

-- Lays the ribbon on the swept path. u: 0 while live, then 0..1 while it dissolves; centre/shift spread and drift it.
-- A cut that burns like paper (fire): holes open along it, each with a glowing lip and a charred edge. u runs 0 to 1.
local BURN_KEYS = 9
local function burnAway(beam: Beam, burn: any, alpha: number, s0: number, s1: number, u: number, grain: number)
	local clear: { NumberSequenceKeypoint }, tint: { ColorSequenceKeypoint } = {}, {}
	for k = 0, BURN_KEYS do
		local t = k / BURN_KEYS
		local s = lerp(s0, s1, t)
		-- what is left of this spot's life; the start of the cut goes first
		local rough = 0.5 + 0.3 * math.sin(s * burn.Grain * 6.3 + grain) + 0.2 * math.sin(s * burn.Grain * 17 + grain * 2.7)
		local left = 0.15 + 0.45 * rough + 0.5 * s - u * 1.15
		local colour = if left < burn.LipWide then burn.Lip:Lerp(burn.Hot, math.clamp(1 - left / burn.LipWide, 0, 1)) elseif left < burn.CharWide then burn.Char else burn.Paper
		clear[k + 1] = NumberSequenceKeypoint.new(t, if left <= 0 then 1 else alpha)
		tint[k + 1] = ColorSequenceKeypoint.new(t, colour)
	end
	beam.Transparency = NumberSequence.new(clear)
	beam.Color = ColorSequence.new(tint)
end

local function layRibbon(ribbon: Ribbon, tips: { Vector3 }, bases: { Vector3 }, strength: number, colours: Colours, u: number, centre: Vector3?, shift: Vector3)
	if #tips < 2 then return end
	-- few samples (a fast swing, a slow frame rate): use them as they are, so the curves bend through the blade's
	-- real positions instead of along straight chords between them
	local keys = math.min(#tips, RIB.Keys)
	local tipsK, basesK = tips, bases
	if #tips > RIB.Keys then tipsK, basesK = resamplePairs(tips, bases, keys) end
	local cut = colours.cut
	local still = cut ~= nil and cut.Still == true
	local grow = if still then 1 else 1 + (lerp(RIB.Grow[1], RIB.Grow[2], strength) - 1) * u
	local thin = if cut then cut.Width or 1 else 1
	local length = 0
	for i = 2, #tips do length += (tips[i] - tips[i - 1]).Magnitude end
	-- a whirl flat round the fighter would be a line from the side: its inner side is lifted a little, all along the same
	local flat = 0
	for k = 2, keys do
		local round = (tipsK[k] - basesK[k]):Cross(tipsK[k] - tipsK[k - 1])
		if round.Magnitude > 1e-3 then flat += math.abs(round.Unit.Y) / (keys - 1) end
	end
	local lift = RIB.Tilt * math.clamp((flat - 0.8) / 0.15, 0, 1)
	local mids: { Vector3 }, blades: { Vector3 }, widths: { number } = {}, {}, {}
	for k = 1, keys do
		local base, tip = basesK[k], tipsK[k]
		if centre then
			base = centre + (base - centre) * grow
			tip = centre + (tip - centre) * grow
		end
		base += UP * ((tip - base).Magnitude * lift)
		local blade = tip - base
		local a = base + blade * RIB.Inner + shift
		local b = base + blade * RIB.Outer + shift
		local s = (k - 1) / (keys - 1)
		local taper = lerp(RIB.Taper[1], RIB.Taper[2], s ^ RIB.TaperCurve) * thin
		taper *= 1 - math.min(u / RIB.Close, 1) * math.clamp((s - RIB.Head) / (1 - RIB.Head), 0, 1) -- the blade has gone: the head closes to a point
		taper = math.min(taper, length * RIB.Slim / math.max((b - a).Magnitude, 1e-3)) -- a cut that has only begun is a sliver
		mids[k] = b + (a - b) * (taper / 2) -- the band hugs the outer edge; the tail is thin there
		blades[k] = blade
		widths[k] = (b - a).Magnitude * taper
	end
	local alpha = lerp(RIB.Alpha[1], RIB.Alpha[2], strength)
	local bodyAlpha = if assetId((ASSETS :: any)[RIB.Textures.Body]) then alpha else math.max(alpha, RIB.FlatAlpha)
	-- a soft cut (holy) is one band with a hot core down its middle; the others carry a rim on their outer edge
	local soft = if cut and cut.Soft then assetId((ASSETS :: any)[cut.Soft]) else nil
	local rimShare = if soft then cut.Core else RIB.Rim
	local bodyImage = soft or assetId((ASSETS :: any)[RIB.Textures.Body]) or ""
	local frames: { CFrame? } = {}
	local tangents: { Vector3 } = {}
	for k = 1, keys do
		local prev, nxt = mids[math.max(1, k - 1)], mids[math.min(keys, k + 1)]
		tangents[k] = (nxt - prev) / (if k == 1 or k == keys then 1 else 2)
		frames[k] = keyFrame(mids[k], tangents[k], blades[k])
	end
	for k = 1, keys do
		local frame = frames[k] or frames[k - 1] or frames[k + 1]
		if frame then
			local w = widths[k]
			local out = if RIB.WidthAxis == "Y" then frame.UpVector else frame.LookVector
			-- the band's outer edge points along the blade; flip so it does
			local sign = if out:Dot(blades[k]) >= 0 then 1 else -1
			ribbon.inner[k].WorldCFrame = frame
			ribbon.edge[k].WorldCFrame = frame + (if soft then Vector3.zero else out * sign * (w / 2 - w * rimShare / 2))
		end
	end
	for k = keys, RIB.Keys - 1 do
		ribbon.body[k].Enabled = false
		ribbon.rim[k].Enabled = false
	end
	for k = 1, keys - 1 do
		local body, rim = ribbon.body[k], ribbon.rim[k]
		local s0, s1 = (k - 1) / (keys - 1), k / (keys - 1)
		local curve = (mids[k + 1] - mids[k]).Magnitude / 3
		local c0 = (tangents[k].Magnitude > 0 and curve) or 0
		local c1 = (tangents[k + 1].Magnitude > 0 and curve) or 0
		-- dissolve: the tail goes first; a still cut hangs, then dims as one line
		local f0 = math.clamp(u * 1.6 - s0 * 0.6, 0, 1) ^ 1.2
		local f1 = math.clamp(u * 1.6 - s1 * 0.6, 0, 1) ^ 1.2
		if still then
			f0 = math.clamp((u - 0.4) / 0.6, 0, 1)
			f1 = f0
		end
		local burns = cut ~= nil and cut.Burn ~= nil and u > 0
		for _, beam in { body, rim } do
			beam.CurveSize0, beam.CurveSize1 = c0, c1
			local a = if beam == body then bodyAlpha else alpha
			if burns and beam == rim then
				-- the hot edge stays under the flames, whole, and cools from the start of the cut
				local g0, g1 = math.clamp(u * 1.7 - s0 * 0.7, 0, 1), math.clamp(u * 1.7 - s1 * 0.7, 0, 1)
				beam.Transparency = NumberSequence.new(g0 ^ 3, g1 ^ 3)
				beam.Color = ColorSequence.new(cut.Burn.Lip:Lerp(cut.Burn.Hot, g0), cut.Burn.Lip:Lerp(cut.Burn.Hot, g1))
			elseif burns then
				burnAway(beam, cut.Burn, a, s0, s1, math.min(u / cut.Burn.Over, 1), ribbon.grain)
			else
				beam.Transparency = NumberSequence.new(a + (1 - a) * f0, a + (1 - a) * f1)
			end
		end
		body.FaceCamera, rim.FaceCamera = false, false -- a gust may have used them before
		if body.Texture ~= bodyImage then body.Texture = bodyImage end
		if rim.Texture ~= (soft or "") then
			rim.Texture = soft or ""
			rim.TextureMode = Enum.TextureMode.Stretch
			rim.TextureLength = 1
		end
		body.Width0, body.Width1 = widths[k], widths[k + 1]
		rim.Width0, rim.Width1 = widths[k] * rimShare, widths[k + 1] * rimShare
		body.LightEmission = if cut then cut.Emission or RIB.LightEmission else RIB.LightEmission
		rim.LightEmission = body.LightEmission
		if not burns then
			body.Color = ColorSequence.new(colours.body)
			rim.Color = ColorSequence.new(colours.rim)
		end
		body.Enabled = true
		rim.Enabled = level() > 0
	end
end

-- A thrust: one narrow gust of air along the shaft, closing to a bright point at the tip. It uses two beams of the
-- ribbon the swing already holds, turned to the camera. u: 0 while live, then 0..1 while it dissolves.
local function layGust(ribbon: Ribbon, tip: Vector3, along: Vector3, strength: number, colours: Colours, u: number, root: BasePart?)
	local G = CFG.Gust
	local length = lerp(G.Length[1], G.Length[2], strength)
	local front = tip + along * G.Ahead
	local full = length
	-- it begins before the chest of the one who thrusts: a short blade has a short gust, never one out behind their back
	if root then length = math.clamp((front - root.Position):Dot(along) - G.Chest, G.Least, length) end
	local width = lerp(G.Width[1], G.Width[2], strength) * (0.5 + 0.5 * length / full) * (1 - 0.5 * u)
	local points = { front - along * length, front - along * (length * G.Shoulder), front }
	local widths = { 0, width, 0 }
	local clear = { 1, lerp(G.Alpha, 1, u), u }
	local soft = assetId((ASSETS :: any)[G.Texture]) or ""
	for k, at in points do
		local frame = CFrame.new(at)
		ribbon.inner[k].WorldCFrame = frame
		ribbon.edge[k].WorldCFrame = frame
	end
	for k = 1, RIB.Keys - 1 do
		local shown = k <= 2
		local body, rim = ribbon.body[k], ribbon.rim[k]
		body.Enabled = shown
		rim.Enabled = shown and level() > 0
		if shown then
			for _, beam in { body, rim } do
				local share = if beam == body then 1 else G.Core
				beam.FaceCamera = true
				beam.CurveSize0, beam.CurveSize1 = 0, 0
				beam.Width0, beam.Width1 = widths[k] * share, widths[k + 1] * share
				beam.Transparency = NumberSequence.new(clear[k], clear[k + 1])
				beam.LightEmission = RIB.LightEmission
				if beam.Texture ~= soft then
					beam.Texture = soft
					beam.TextureMode = Enum.TextureMode.Stretch
					beam.TextureLength = 1
				end
			end
			body.Color = ColorSequence.new(colours.body)
			rim.Color = ColorSequence.new(colours.rim)
		end
	end
end

-- The way a thrust points: along the shaft, or nil when its point is pulled back.
local function thrustWay(tips: { Vector3 }, bases: { Vector3 }): Vector3?
	local shaft = tips[#tips] - bases[#bases]
	return if shaft.Magnitude > 1e-3 and shaft:Dot(tips[#tips] - tips[1]) > 0 then shaft.Unit else nil
end

-- How level the blade circles in one step of its way: 1 = flat round to the left, -1 = flat round to the right, 0 = up or down.
local function levelOf(tips: { Vector3 }, bases: { Vector3 }, i: number): number
	local blade, way = tips[i] - bases[i], tips[i + 1] - tips[i]
	local axis = blade:Cross(way)
	-- a step along the blade is a thrust, which circles no way round
	return if axis.Magnitude > 0.5 * blade.Magnitude * way.Magnitude and way.Magnitude > 1e-3 then axis.Unit.Y else 0
end

-- The combat client keeps the trail on from before the cut until after the follow-through, and a heavy's blade draws almost
-- a closed loop in that time. The cut is the part round its fastest moment: it ends where the blade slows down or has
-- turned back; a whirl round the body keeps its circle. after = the step from which that moment counts: a wind-up can be faster than its blow. Returns its first and last sample (nil while nothing fast has happened), whether the cut is over, and how level it is.
local function cutOf(tips: { Vector3 }, bases: { Vector3 }, speeds: { number }, least: number, after: number?): (number?, number?, boolean, number)
	local since = math.min(after or 1, #speeds)
	local peak = if #speeds > 0 then math.max(table.unpack(speeds, since)) else 0
	if peak < (if after or least > 0 then math.max(CUT.Known, least) else CUT.Speed) then return nil, nil, false, 0 end
	-- the middle of its fastest frame, which can hold several steps
	local from = since
	while speeds[from] < peak * 0.99 do from += 1 end
	local to = from
	while speeds[to + 1] and speeds[to + 1] >= peak * 0.99 do to += 1 end
	local fastest = (from + to) // 2
	local function wayAt(i: number): Vector3
		local way = tips[i + 1] - tips[i]
		return if way.Magnitude > 1e-3 then way.Unit else Vector3.zero
	end
	local function axisOf(i: number): Vector3
		local axis = (tips[i] - bases[i]):Cross(tips[i + 1] - tips[i])
		return if axis.Magnitude > 1e-3 then axis.Unit else Vector3.zero
	end
	local main, round, turn = wayAt(fastest), levelOf(tips, bases, fastest), axisOf(fastest)
	-- the last step that still belongs to the cut, going from the fastest one to its start (-1) or its end (1)
	local function reach(side: number, anyWay: boolean): number
		local at, turned = fastest, 0
		while (speeds[at + side] or 0) >= peak * CUT.Slow do
			if side < 0 and speeds[at - 1] > peak * CUT.Faster then
				-- faster than the blow: still the wind-up, and the cut begins where that had slowed down
				while at < fastest and speeds[at + 1] < speeds[at] do at += 1 end
				break
			end
			local way = wayAt(at + side)
			turned += math.deg(math.acos(math.clamp(way:Dot(wayAt(at)), -1, 1)))
			if anyWay then
				-- only its speed counts
			elseif math.abs(round) >= CUT.Whirl then
				-- a whirl: only what circles level, so not the blade coming down into it
				if levelOf(tips, bases, at + side) * math.sign(round) < CUT.Whirl or turned > CUT.Round then break end
			elseif way:Dot(main) < CUT.Turn then
				-- a big blow starts behind the shoulder: its beginning may go on round the same way
				if side > 0 or turned > CUT.Behind or axisOf(at + side):Dot(turn) < 0.5 then break end
			end
			at += side
		end
		return at
	end
	local first, last = reach(-1, false), reach(1, false)
	-- a short thrust wavers more than it travels: all of its fast part is the cut
	local studs = 0
	for i = first, last do studs += (tips[i + 1] - tips[i]).Magnitude end
	if studs < CUT.Short then first, last = reach(-1, true), reach(1, true) end
	return first, last + 1, last < #speeds, round
end

-- After a cut: does its last step carry a whirl of that way round (round, from cutOf) into the next circle?
local function whirlsOn(tips: { Vector3 }, bases: { Vector3 }, speeds: { number }, round: number): boolean
	return math.abs(round) >= CUT.Whirl and levelOf(tips, bases, #speeds) * math.sign(round) >= CUT.Whirl
		and speeds[#speeds] >= math.max(CUT.Speed, CUT.Again * math.max(table.unpack(speeds)))
end

-- One point between two, on the arc round the pivot.
local function onArc(pivot: Vector3, a: Vector3, b: Vector3, share: number): Vector3
	local from, to = a - pivot, b - pivot
	if from.Magnitude < 1e-3 or to.Magnitude < 1e-3 then return a:Lerp(b, share) end
	local angle = math.acos(math.clamp(from.Unit:Dot(to.Unit), -1, 1))
	if angle < 0.02 or angle > 3.1 then return a:Lerp(b, share) end
	local way = (from.Unit * math.sin((1 - share) * angle) + to.Unit * math.sin(share * angle)) / math.sin(angle)
	return pivot + way * lerp(from.Magnitude, to.Magnitude, share)
end

local function newPath(): Path
	return { tips = {}, bases = {}, speeds = {}, first = 0, last = 0, over = false, round = 0, waited = 0, least = 0 }
end

-- The blade one frame on. Returns whether the cut (path.first to path.last) is another one than the last time ("new"), has
-- changed ("more"), or that there is nothing to draw (nil). frames, between, peak = how many frames of its animation that
-- were, where the animation had the blade at a share of them, and how far the tip goes in the move's fastest frame; without these the way is guessed as an arc round the pivot.
local function follow(path: Path, pivot: Vector3?, tip: Vector3, base: Vector3, dt: number, frames: number?, between: ((share: number) -> (Vector3?, Vector3?))?, peak: number?): string?
	local tips, bases, speeds = path.tips, path.bases, path.speeds
	path.waited += dt
	local before, hilt = tips[#tips], bases[#bases]
	local steps = 1
	if before then
		if (tip - before).Magnitude < CUT.Still and path.waited < CUT.Wait then return nil end -- a frame in which the animation did not move is no end
		local a, b = before - (pivot or before), tip - (pivot or tip)
		if between and frames then
			steps = math.clamp(math.ceil(frames * CUT.Fine), 1, CUT.FineMost)
			path.waited = frames / 60 -- the animation's own time: a hit freeze or a slow frame rate does not slow the cut
			path.least = (if path.first == 0 then CUT.Slow else CUT.More) * (peak or 0) * 60
		elseif pivot and a.Magnitude > 1 and b.Magnitude > 1 then
			local angle = math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
			if angle < 170 then steps = math.max(1, math.ceil(angle / CUT.Step), math.ceil((tip - before).Magnitude / CUT.Way)) end -- half a circle in one frame: no telling which way round
		end
		local at = before
		for i = 1, steps do
			local share = i / steps
			local root: Vector3?, point: Vector3? = base, tip
			if i < steps then
				if between then
					root, point = between(share)
				else
					root, point = onArc(pivot :: Vector3, hilt, base, share), onArc(pivot :: Vector3, before, tip, share)
				end
			end
			local here = point or before:Lerp(tip, share)
			table.insert(tips, here)
			table.insert(bases, root or hilt:Lerp(base, share))
			table.insert(speeds, (here - at).Magnitude * steps / path.waited)
			at = here
		end
	else
		table.insert(tips, tip)
		table.insert(bases, base)
	end
	path.waited = 0
	if path.over and whirlsOn(tips, bases, speeds, path.round) then
		-- the next round starts with this frame
		tips = table.move(tips, #tips - steps, #tips, 1, {})
		bases = table.move(bases, #bases - steps, #bases, 1, {})
		speeds = table.move(speeds, #speeds - steps + 1, #speeds, 1, {})
		path.tips, path.bases, path.speeds = tips, bases, speeds
	end
	local first, last, over, round = cutOf(tips, bases, speeds, path.least)
	if not first or not last or path.over and first == path.first and last == path.last then return nil end -- after a cut only a faster one counts: that was its wind-up
	local new = path.over or path.first == 0
	path.first, path.last, path.over, path.round = first, last, over, round
	return if new then "new" else "more"
end

-- Where in the whole way of a move its cut begins (a point of the list), and how far the tip goes in its fastest frame.
-- tips, bases = the blade at every CUT.Fine-th of a frame; after = the point from which its fastest moment is looked for.
local function beginOf(tips: { Vector3 }, bases: { Vector3 }, after: number?): (number, number)
	local speeds = {}
	for i = 2, #tips do speeds[i - 1] = (tips[i] - tips[i - 1]).Magnitude * CUT.Fine * 60 end
	local first = cutOf(tips, bases, speeds, 0, after)
	return first or after or 1, math.max(table.unpack(speeds, math.min(after or 1, #speeds))) / 60
end

-- When a school's own strike took over from the cut (storm: the bolt fell), or nil: from then on the cut fades.
local function letGoOf(s: Sampling): number?
	local cut, school = s.colours.cut, s.school
	return if cut and cut.Yields and school then school.spentAt else nil
end

-- The blade has stopped: the ribbon stays where it was cut, spreads a little and dissolves tail first.
local function lingerRibbon(s: Sampling, ribbon: Ribbon, strength: number, heading: Vector3)
	local tips, bases = table.clone(s.tips), table.clone(s.bases)
	local centre = nil
	if #tips >= 3 then
		local p, r = resample(tips, WIND.Points), resample(bases, WIND.Points)
		centre = pivotOf(p, r)
		if centre and (tips[#tips] - centre).Magnitude > CRES.MaxRadius then centre = nil end
	end
	local cut = s.colours.cut
	local linger = if cut then cut.Linger else RIB.Linger
	local seconds = lerp(linger[1], linger[2], strength)
	local drift = if cut and cut.Still then 0 else lerp(RIB.Drift[1], RIB.Drift[2], strength)
	local t0 = letGoOf(s) or os.clock()
	windAlive += 1
	run({
		step = function(now: number): boolean
			if s.body and answered[s.body] then return false end
			local u = (now - t0) / seconds
			if u >= 1 then return false end
			layRibbon(ribbon, tips, bases, strength, s.colours, u, centre, heading * drift * (1 - (1 - u) * (1 - u)))
			return true
		end,
		done = function()
			giveRibbon(ribbon)
			windAlive -= 1
		end,
	})
end

local function strengthOf(life: number): number
	return math.clamp((life - WIND.Life[1]) / (WIND.Life[2] - WIND.Life[1]), 0, 1)
end

-- The thrust has landed: its gust pushes on a little and is gone.
local function lingerGust(s: Sampling, ribbon: Ribbon, way: Vector3)
	local tip, strength = s.tips[#s.tips], strengthOf(s.life)
	local t0 = os.clock()
	windAlive += 1
	run({
		step = function(now: number): boolean
			if s.body and answered[s.body] then return false end
			local u = (now - t0) / CFG.Gust.Seconds
			if u >= 1 then return false end
			layGust(ribbon, tip + way * (CFG.Gust.Travel * u), way, strength, s.colours, u, s.root)
			return true
		end,
		done = function()
			giveRibbon(ribbon)
			windAlive -= 1
		end,
	})
	local field = grassSystem()
	if field and field.sweep then
		field.sweep(tip - way * CFG.Gust.Length[1], way, CFG.Gust.Length[1] + CFG.Gust.Travel, lerp(CFG.Gust.Width[1], CFG.Gust.Width[2], strength) * 2, lerp(WIND.Grass[1], WIND.Grass[2], strength), CFG.Gust.Seconds * 2)
	end
end

-- The blade stopped: a swing keeps its ribbon where it was cut; a thrust (or a ribbon-less swing) gets the shaped crescent.
local function emitWind(s: Sampling)
	local ribbon = s.ribbon
	s.ribbon = nil
	if not ribbon then
		emitShape(s)
		return
	end
	local tips = s.tips
	local arc = 0
	for i = 2, #tips do arc += (tips[i] - tips[i - 1]).Magnitude end
	local thrust = isThrust(tips, s.bases)
	if #tips < 3 or arc < WIND.MinArc or thrust then
		local way = if thrust and arc >= WIND.MinArc then thrustWay(tips, s.bases) else nil
		if way then lingerGust(s, ribbon, way) else giveRibbon(ribbon) end
		return
	end
	local strength = strengthOf(s.life)
	local root = s.body and s.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local heading = if root then root.CFrame.LookVector else (tips[#tips] - tips[1]).Unit
	lingerRibbon(s, ribbon, strength, heading)
	local field = grassSystem()
	if field and field.sweep then
		local width = lerp(WIND.Width[1], WIND.Width[2], strength)
		local seconds = lerp(RIB.Linger[1], RIB.Linger[2], strength)
		field.sweep(tips[1], heading, (tips[#tips] - tips[1]).Magnitude + lerp(RIB.Drift[1], RIB.Drift[2], strength), width * 4, lerp(WIND.Grass[1], WIND.Grass[2], strength), seconds * 2)
	end
end

local function dropSampling(trail: Trail)
	local s = sampling[trail]
	if s and s.ribbon then giveRibbon(s.ribbon) end
	if s and s.school then Schools.finish(s.school) end
	sampling[trail] = nil
end

-- The ribbon draws the stroke: the weapon's own trail (straight segments between frames) and its rim twin stay hidden.
local HIDDEN = NumberSequence.new(1)
hideTrail = function(trail: Trail)
	if trail.Transparency ~= HIDDEN then trail.Transparency = HIDDEN end
	local twin = trail.Parent and trail.Parent:FindFirstChild("SwingTrailRim")
	if twin and twin:IsA("Trail") and twin.Enabled then twin.Enabled = false end
end

local function beginSwing(trail: Trail)
	if not trail.Enabled or sampling[trail] or not trail.Parent then return end
	local life = trail.Lifetime -- the combat client's, before restyle lengthens it: it says how strong the move is
	local body = bodyOf(trail)
	local colours = coloursOf(body, trail.Color.Keypoints[1].Value)
	restyle(trail, colours)
	if body then answered[body] = nil end
	local a0, a1 = trail.Attachment0, trail.Attachment1
	if not (a0 and a1) or tooFar(a1.WorldPosition) then return end
	local ribbon = if RIB.Enabled then takeRibbon() else nil
	if ribbon then hideTrail(trail) end
	sampling[trail] = { trail = trail, a0 = a0, a1 = a1, root = if body then body:FindFirstChild("HumanoidRootPart") :: BasePart? else nil, path = newPath(), tips = {}, bases = {}, fed = 0, frame = nil, seen = nil, body = body, life = life, colours = colours, ribbon = ribbon, school = nil }
end

local function onTrailEnabled(trail: Trail)
	if trail.Enabled then
		-- deferred: a new trail is born enabled, and its colour and lifetime are set just after
		task.defer(beginSwing, trail)
	else
		local twin = trail.Parent and trail.Parent:FindFirstChild("SwingTrailRim")
		if twin and twin:IsA("Trail") then twin.Enabled = false end
		local s = sampling[trail]
		if not s then return end
		if s.body then
			local swing = swingOf(s.body) -- while it is still sampled: a hit can arrive just after the trail stops
			if swing then lastSwing[s.body] = swing end
		end
		sampling[trail] = nil
		if not s.path.over then emitWind(s) end
		if s.school then Schools.finish(s.school) end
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
		dropSampling(trail)
	end)
	if trail.Enabled then onTrailEnabled(trail) end
end

---------------------------------------------------------------------------
-- Blood
---------------------------------------------------------------------------
local function splat(hit: RaycastResult, size: number, joined: boolean?)
	local cap = BLOOD.MaxSplats[level()] or 0
	if cap <= 0 then return end
	while #splats >= cap do
		local old = table.remove(splats, 1)
		if old then give(old.part) end
	end
	local S = BLOOD.Splat
	local part = take(discPool, BLOOD.Color:Lerp(Color3.new(0, 0, 0), 1 - S.Darken), Enum.Material.SmoothPlastic, 0.05)
	local d = lerp(S.Size[1], S.Size[2], math.clamp(size / BLOOD.Size[2], 0, 1)) * pick(S.Vary) * (if joined then 0.6 else 1)
	local u, v = across(hit.Normal)
	local turn = math.random() * TAU
	local along = u * math.cos(turn) + v * math.sin(turn)
	local at = hit.Position + along * (if joined then S.Size[2] * 0.4 else 0)
	part.Size = Vector3.new(S.Thick, d, d * pick(S.Long))
	part.CFrame = CFrame.fromMatrix(at + hit.Normal * (S.Thick / 2 + 0.005), hit.Normal, along)
	table.insert(splats, { part = part, born = os.clock() })
	if not joined and math.random() < S.Join and level() > 1 then splat(hit, size, true) end -- a smaller one runs into it
end

-- The body part a hit landed on: the region's first limb part, else the torso.
local function hostOf(target: Model, region: string?): BasePart?
	local names = region and LimbData.Parts and LimbData.Parts[region]
	local host = (names and target:FindFirstChild(names[1])) or target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")
	if host and host:IsA("BasePart") and not tooFar(host.Position) then return host end
	return nil
end

function StrikeFX.blood(target: Model, attacker: Model?, region: string?, kind: string)
	local drops = BLOOD.Drops[kind] or BLOOD.Drops.light
	local count = math.floor(drops * (BLOOD.Share[level()] or 0) + 0.5)
	local underOnly = count <= 0 and drops > 0 and level() == 0 and BLOOD.Level0Splat
	if count <= 0 and not underOnly then return end
	local host = hostOf(target, region)
	if not host then return end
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
local slotAt, emitterFor -- the points and emitters of a contact, below
local function chips(position: Vector3, normal: Vector3, colour: Color3, material: Enum.Material)
	local q = level()
	local count = DEBRIS.Count[q] or 0
	local gravity = workspace.Gravity * 0.8
	for _ = 1, count do
		local size = pick(DEBRIS.Size)
		local chip = take(blockPool, colour, material, 0)
		chip.Size = Vector3.new(size, size * pick(DEBRIS.Flat), size * pick(DEBRIS.Long))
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
	local puffs = D.Count[q] or 0
	if puffs <= 0 then return end
	nextSlot = nextSlot % CONTACT.Slots + 1
	local slot = slotAt(nextSlot)
	slot.hit.WorldCFrame = CFrame.fromMatrix(position + normal * 0.3, (across(normal)), normal)
	local e = emitterFor(slot, "Rubble", D)
	if not e then return end
	-- toward fog, but never darker than the surface (a dark halo reads as soot)
	local toward = colour:Lerp(D.Color, D.TowardFog)
	e.Color = ColorSequence.new(Color3.new(math.max(colour.R, toward.R), math.max(colour.G, toward.G), math.max(colour.B, toward.B)))
	e.Size = NumberSequence.new(D.Size[1], D.Size[2])
	e:Emit(puffs)
end

-- A painted crack: one decal that grows out from the centre over Draw, stays, then fades.
local function decalCrack(image: string, position: Vector3, normal: Vector3, u: Vector3, v: Vector3, tint: Color3)
	local part = crackPool:take() :: Part
	local decal = part:FindFirstChildOfClass("Decal") :: Decal
	decal.Texture = image
	decal.Color3 = tint
	decal.Transparency = 0
	local angle = math.random() * TAU
	local frame = CFrame.fromMatrix(position + normal * CRACK.Lift, u * math.cos(angle) + v * math.sin(angle), normal)
	local size = pick(CRACK.DecalSize)
	local function grow(g: number)
		part.Size = Vector3.new(size * g, CRACK.Thick, size * g)
		part.CFrame = frame
	end
	grow(CRACK.DecalFrom)
	part.Parent = fxFolder()
	local entry = { parts = { part }, born = os.clock(), retire = false }
	table.insert(cracks, entry)
	run({
		step = function(now: number): boolean
			local age = now - entry.born
			if entry.retire and age < CRACK.Stay then entry.born = now - CRACK.Stay end
			if age <= CRACK.Draw + 0.05 then
				local t = math.clamp(age / CRACK.Draw, 0, 1)
				grow(CRACK.DecalFrom + (1 - CRACK.DecalFrom) * (1 - (1 - t) * (1 - t)))
			end
			if age < CRACK.Stay then return true end
			local fade = (age - CRACK.Stay) / CRACK.Fade
			if fade >= 1 then return false end
			decal.Transparency = fade
			return true
		end,
		done = function()
			give(part)
			local i = table.find(cracks, entry)
			if i then table.remove(cracks, i) end
		end,
	})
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
	local images: { string } = {}
	for _, id in ASSETS.Cracks do
		local image = assetId(id)
		if image then table.insert(images, image) end
	end
	if CRACK.Painted and #images > 0 then
		decalCrack(images[math.random(#images)], position, normal, u, v, base) -- the image carries its own dark; tinted by the surface
		if level() > 0 then chips(position, normal, base, material or Enum.Material.Slate) end
		return
	end
	local parts: { Part } = {}
	local reach: { number } = {} -- each piece's share of the way out, for drawing the crack outward
	local rays = math.random(CRACK.Rays[1], CRACK.Rays[2])
	local turn = math.random() * TAU
	for r = 1, rays do
		-- one long break through the point, the others shorter and unevenly spaced: equal legs all round read as a spider
		local angle = turn + (if r == 1 then 0 elseif r == 2 then math.pi + (math.random() - 0.5) * 0.7 else math.random() * TAU)
		local dir = u * math.cos(angle) + v * math.sin(angle)
		local share = if r <= 2 then 1 else pick(CRACK.Side)
		local length = pick(CRACK.Length) * share
		local at = if r <= 2 then position else position + (u * math.cos(turn) + v * math.sin(turn)) * ((math.random() - 0.5) * CRACK.Length[1])
		local width = pick(CRACK.Width) * share
		for b = 1, CRACK.Bends do
			local bend = math.rad((math.random() * 2 - 1) * CRACK.Bend)
			dir = (dir * math.cos(bend) + normal:Cross(dir) * math.sin(bend)).Unit
			local seg = length / CRACK.Bends
			local nextAt = at + dir * seg
			local w = width * (1 - (b - 1) / CRACK.Bends * 0.85) * (0.75 + 0.5 * math.random())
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

---------------------------------------------------------------------------
-- Contact: the short stack of layers where a hit lands
---------------------------------------------------------------------------
function slotAt(index: number): Slot
	local slot = slots[index]
	if slot and slot.hit.Parent and slot.ground.Parent then return slot end
	if not (holder and holder.Parent) then
		local part = Instance.new("Part")
		part.Name = "StrikeEmitters"
		plain(part)
		part.Transparency = 1
		part.Size = Vector3.new(0.1, 0.1, 0.1)
		part.CFrame = CFrame.identity
		part.Parent = fxFolder()
		holder = part
		table.clear(slots)
	end
	local hit = Instance.new("Attachment")
	hit.Name = "Hit" .. index
	hit.Parent = holder
	local ground = Instance.new("Attachment")
	ground.Name = "Ground" .. index
	ground.Parent = holder
	slot = { hit = hit, ground = ground, emitters = {} }
	slots[index] = slot
	return slot
end

function emitterFor(slot: Slot, layer: string, spec: any): ParticleEmitter?
	local made = slot.emitters[layer]
	if made then return made end
	local texture = assetId(ASSETS[spec.Asset])
	if not texture then return nil end
	local e = Instance.new("ParticleEmitter")
	e.Name = layer
	e.Enabled = false
	e.Rate = 0
	e.Texture = texture
	e.Color = ColorSequence.new(spec.Color)
	e.LightEmission = 0
	e.LightInfluence = spec.LightInfluence or 0
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
	e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	e.Drag = spec.Drag or 0
	e.Acceleration = spec.Acceleration or Vector3.zero
	e.Transparency = NumberSequence.new(spec.Alpha[1], spec.Alpha[2])
	e.ZOffset = spec.ZOffset or 0
	e.EmissionDirection = Enum.NormalId.Top
	if spec.Spin then e.Rotation = NumberRange.new(0, 360) end
	if spec.Velocity then e.Orientation = Enum.ParticleOrientation.VelocityParallel end
	if spec.Flipbook then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	e.Parent = if spec.Ground then slot.ground else slot.hit
	slot.emitters[layer] = e
	return e
end

-- The body that was hit flashes in the strike's colour for an instant (a smooth swell, not a hard flash).
local function flash(target: Model, colour: Color3, alpha: number?, holds: number?, rim: Color3?, edge: number?)
	local F = CONTACT.Flash
	local cap = F.Max[level()] or 0
	local h: Highlight? = nil
	for _, free in flashes do
		if free.Adornee == nil then
			h = free
			break
		end
	end
	if not h then
		if #flashes >= cap then return end
		local made = Instance.new("Highlight")
		made.Name = "StrikeFlash"
		made.OutlineTransparency = 1
		made.DepthMode = Enum.HighlightDepthMode.Occluded
		table.insert(flashes, made)
		h = made
	end
	local light = h :: Highlight
	light.FillColor = colour
	local peak = alpha or 1 - (if Schools.reduced() then F.Reduced else F.Alpha)
	local stays = F.In + (holds or 0)
	light.FillTransparency, light.OutlineTransparency = 1, 1
	if rim then light.OutlineColor = rim end
	light.Adornee = target
	light.Parent = fxFolder()
	local t0 = os.clock()
	run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= stays + F.Out or not target.Parent then return false end
			local a = if t < F.In then t / F.In elseif t < stays then 1 else 1 - (t - stays) / F.Out
			light.FillTransparency = 1 - peak * a
			if rim then light.OutlineTransparency = 1 - (edge or 1) * a end
			return true
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency, light.OutlineTransparency = 1, 1
		end,
	})
end

-- Heavies: ink speed lines shoot along the ground under the striker.
local function speedLines(attacker: Model, strength: number, colour: Color3)
	local L = CONTACT.Lines
	local count = L.Count[level()] or 0
	local root = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	if count <= 0 or strength < L.From or not root then return end
	local ground = worldRay(root.Position, -UP * L.Down, { attacker, fxFolder() })
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if not ground or flat.Magnitude < 1e-3 then return end
	flat = flat.Unit
	local side = flat:Cross(UP)
	for _ = 1, count do
		local part = take(blockPool, if L.Tint == "Rim" then colour else L.Color, Enum.Material.SmoothPlastic, 0)
		part.Size = Vector3.new(pick(L.Width), L.Thick, pick(L.Length))
		local base = ground.Position + UP * L.Lift + side * ((math.random() * 2 - 1) * L.Side) + flat * pick(L.Start)
		local t0 = os.clock()
		run({
			step = function(now: number): boolean
				local u = (now - t0) / L.Seconds
				if u >= 1 then return false end
				local at = base + flat * L.Travel * (1 - (1 - u) * (1 - u))
				part.CFrame = CFrame.lookAt(at, at + flat)
				part.Transparency = u ^ 0.7
				return true
			end,
			done = function() give(part) end,
		})
	end
end

-- Where a hit lands: where the blade touches, thrown along the blade's travel (else along the line between the two bodies).
-- True when the strike's school draws its own blood.
local function contact(target: Model, attacker: Model?, region: string?, kind: string, critical: { blow: string, stop: number }?): boolean
	local strength = CONTACT.Kinds[kind]
	if not strength then return false end
	local host = hostOf(target, region)
	if not host then return false end
	local q = level()
	local swing = swingOf(attacker)
	local colours = coloursOf(attacker)
	local from = attacker and attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	local line = if from then (host.Position - from.Position) else host.CFrame.LookVector
	local blow = if swing and swing.dir then swing.dir elseif line.Magnitude > 1e-3 then line.Unit else UP
	local position = host.Position - blow * 0.6
	if swing then
		-- the point of the blade nearest to the limb: that is where it touches
		local blade = swing.tip - swing.base
		local along = if blade.Magnitude > 1e-3 then math.clamp((host.Position - swing.base):Dot(blade) / blade:Dot(blade), 0, 1) else 1
		local reach = swing.base + blade * along - host.Position
		position = host.Position + (if reach.Magnitude > CONTACT.Reach then reach.Unit * CONTACT.Reach else reach)
	end
	nextSlot = nextSlot % CONTACT.Slots + 1
	local slot = slotAt(nextSlot)
	slot.hit.WorldCFrame = CFrame.fromMatrix(position, (across(blow)), blow)
	local finisher = kind == "finisher"
	if finisher then
		local below = worldRay(host.Position, -UP * 8, { target, fxFolder() })
		if below then
			slot.ground.WorldCFrame = CFrame.new(below.Position)
			if q > 0 then chips(below.Position, below.Normal, surfaceColour(below), below.Material) end
		end
	end
	local bright = Schools.allowFlash(attacker) -- one big flash per strike, few per second on the whole screen
	local ownBlood, ownHit = Schools.hit(attacker, target, position, blow, strength, finisher, bright, critical)
	local school = Schools.rowOf(attacker)
	local bleeds = not ownBlood and (BLOOD.Drops[kind] or 0) > 0
	for layer, spec in CONTACT.Layers do
		local count = spec.Count[q] or 0
		local wanted = count > 0
			and (not spec.Blood or bleeds)
			and (not spec.Finisher or finisher)
			and (not spec.Flash or bright)
			and not (spec.Star and ownHit)
			and not (spec.Dust and school and school.NoDust)
			and not (layer == "Sparks" and school and school.NoSparks)
		local e = if wanted then emitterFor(slot, layer, spec) else nil
		if e and spec.Tint == "Rim" then e.Color = ColorSequence.new(colours.rim) end
		if e then
			local k = lerp(1, spec.Heavy, strength)
			e.Size = NumberSequence.new(spec.Size[1] * k, spec.Size[2] * k)
			e:Emit(math.max(1, math.floor(count * (0.5 + 0.5 * strength) + 0.5)))
		end
	end
	if critical and critical.blow == "last" then
		local dark, alpha, rim, edge = Critical.still()
		flash(target, dark, alpha, critical.stop, rim, edge)
	else
		flash(target, colours.rim)
	end
	if attacker and not (school and school.NoLines) then speedLines(attacker, strength, colours.rim) end
	return ownBlood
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
	local where = if type(region) == "string" then region else nil
	local blow = if by then Critical.blowOf(by:GetAttribute("Weapon"), info) else nil
	local critical = if blow then { blow = blow, stop = (tonumber(info.stop) or 0) / 60 } else nil -- hit-stops are counted in frames of 60 a second
	if not contact(target, by, where, kind, critical) then StrikeFX.blood(target, by, where, kind) end
	if finisher == true or (reaction and CRACK.Reactions[reaction]) then
		watchThrow(target, by, if finisher == true then "knockdown" else reaction)
	end
end

local BREAKER = 12 -- studs: a blade farther off did not break this guard
local DEFENCE: { [any]: boolean } = { Parry = true, Blocked = true, GuardBreak = true, Dodged = true, Dash = true }
-- The server's word that a blow was answered: (who answered, who struck, heavy), only the broken one for "GuardBreak".
local function onDefence(event: string, body: any, by: any, heavy: any)
	local function model(v: any): Model?
		return if typeof(v) == "Instance" and v:IsA("Model") and v.Parent then v else nil
	end
	local one, other = model(body), model(by)
	local root = one and one:FindFirstChild("HumanoidRootPart")
	if not one or not root or tooFar((root :: BasePart).Position) then return end
	-- the cut ends where it was answered: nothing of it goes on through the one who held it
	if event == "GuardBreak" then
		-- the server names only the one who was broken: it was the one whose blade is on its way at them
		local best = BREAKER
		for _, s in sampling do
			local far = if s.root and s.body ~= one then (s.root.Position - (root :: BasePart).Position).Magnitude else math.huge
			if far < best then best, other = far, s.body end
		end
	end
	if other and event ~= "Dodged" and event ~= "Dash" then
		answered[other] = true
		for _, s in sampling do
			if s.body ~= other then continue end
			s.stopped, s.path.over = true, true
			if s.ribbon then giveRibbon(s.ribbon) end
			s.ribbon = nil
			if s.school then s.school.halted, s.school.quick = true, Guard.quick() end
		end
	end
	if event == "Parry" then
		Guard.parry(one, other)
	elseif event == "Dash" then
		Guard.step(one)
	elseif event == "Blocked" then
		Guard.block(one, other, heavy == true)
	elseif event == "GuardBreak" then
		Guard.broke(one, other)
	else
		if other then
			for _, s in sampling do
				if s.body == other and s.school then s.school.faint = Guard.faint() end
			end
		end
		Guard.dodge(one)
	end
end

---------------------------------------------------------------------------
-- The one loop: runs only while something is alive
---------------------------------------------------------------------------
-- Where the animation had the blade between two frames on screen, joined to where the screen really showed it at both.
local function betweenOf(body: Model, root: BasePart, from: number, to: number, tip0: Vector3, base0: Vector3, tip1: Vector3, base1: Vector3): ((share: number) -> (Vector3?, Vector3?))?
	local frame = root.CFrame
	local a0, b0 = swingWay.at(body, from)
	local a1, b1 = swingWay.at(body, to)
	if not (a0 and b0 and a1 and b1) then return nil end
	local baseOff0, baseOff1 = base0 - frame * a0, base1 - frame * a1
	local tipOff0, tipOff1 = tip0 - frame * b0, tip1 - frame * b1
	return function(share: number): (Vector3?, Vector3?)
		local a, b = swingWay.at(body, from + (to - from) * share)
		if not a or not b then return nil, nil end
		return frame * a + baseOff0:Lerp(baseOff1, share), frame * b + tipOff0:Lerp(tipOff1, share)
	end
end

local begins: { [any]: { frame: number, peak: number } } = setmetatable({}, { __mode = "k" }) :: any -- by clip
-- The frame of the move at which its cut begins, so that nothing before it is drawn, and its fastest frame's way.
local function beginFor(body: Model): { frame: number, peak: number }?
	local clip, from, to, strikes = swingWay.clip(body)
	if not clip then return nil end
	local known = begins[clip]
	if not known then
		local tips, bases = {}, {}
		for i = 0, math.floor((to - from) * CUT.Fine) do
			local base, tip = swingWay.at(body, from + i / CUT.Fine)
			if not base or not tip then return nil end
			tips[i + 1], bases[i + 1] = tip, base
		end
		if #tips < 2 then return nil end
		local first, peak = beginOf(tips, bases, if strikes then math.max(1, math.floor((strikes - from) * CUT.Fine) + 1) else nil)
		known = { frame = from + (first - 1) / CUT.Fine, peak = peak }
		begins[clip] = known
	end
	return known
end

-- One more frame of a swing: follows the blade, and draws the part of its way that cuts.
local function sample(s: Sampling, now: number, dt: number)
	if s.stopped then return hideTrail(s.trail) end
	local tip, base = s.a1.WorldPosition, s.a0.WorldPosition
	if s.ribbon then hideTrail(s.trail) end
	local path, root = s.path, s.root
	local whole = path.tips
	local frame, between, begin = nil, nil, nil
	if swingWay and s.body and root then
		frame = swingWay.frame(s.body)
		begin = beginFor(s.body)
		local seen = s.seen
		if frame and begin and #whole == 0 then
			s.seen = { frame = frame, tip = tip, base = base }
			if frame <= begin.frame then return end -- still the wind-up
			local join = if seen then betweenOf(s.body, root, seen.frame, frame, seen.tip, seen.base, tip, base) else nil
			if seen and join then
				-- the cut began since the last frame: from there
				local share = (begin.frame - seen.frame) / (frame - seen.frame)
				local b, t = join(share)
				if b and t then
					follow(path, nil, t, b, 0)
					s.frame = begin.frame
					dt *= 1 - share
				end
			end
		end
		if frame and s.frame and #whole > 0 and frame - s.frame < 0.01 then
			-- the blow has landed and the animation holds still for a moment: the cut goes on after it
			s.held = (s.held or 0) + dt
			if s.held < CUT.Freeze then return end
		else
			s.held = 0
		end
		if frame and s.frame and frame > s.frame and #whole > 0 then between = betweenOf(s.body, root, s.frame, frame, whole[#whole], path.bases[#whole], tip, base) end
	end
	local change = follow(path, if root then root.Position + UP * CUT.Pivot else nil, tip, base, dt, if between then frame - s.frame else nil, between, if begin then begin.peak else nil)
	if path.waited == 0 then s.frame = frame end
	if path.tips ~= whole then s.fed = 1 end -- a whirl's next round: the path starts anew
	if not change then return end
	if change == "new" and not s.ribbon and RIB.Enabled then s.ribbon = takeRibbon() end
	local first, last = path.first, path.last
	s.tips = table.move(path.tips, first, last, 1, {})
	s.bases = table.move(path.bases, first, last, 1, {})
	local school = s.school or Schools.begin(s.body, strengthOf(s.life), s.tips[1])
	s.school = school
	if school then
		-- they need no finer steps than CUT.Way
		local way, seconds = 0, 0
		local top = math.max(if begin then begin.peak * 60 else 0, 1e-3, table.unpack(path.speeds, first, last - 1)) -- the cut's top speed, known beforehand where the animation is
		for i = math.max(first, s.fed + 1), last do
			local before = path.tips[i - 1]
			local studs = if before then (path.tips[i] - before).Magnitude else 0
			way += studs
			seconds += if before then studs / math.max(path.speeds[i - 1], 1e-3) else dt
			if way >= CUT.Way or i == last or i == first then
				school.pace = math.clamp((path.speeds[i - 1] or 0) / top, 0, 1)
				Schools.feed(school, path.tips[i], path.bases[i], seconds)
				way, seconds = 0, 0
			end
		end
		s.fed = math.max(s.fed, last)
	end
	local ribbon = s.ribbon
	if ribbon and #s.tips >= 2 then
		local gone = letGoOf(s)
		local u = if gone then math.min((now - gone) / s.colours.cut.Linger[1], 1) else 0
		local way = if isThrust(s.tips, s.bases) then thrustWay(s.tips, s.bases) else nil
		if way then
			layGust(ribbon, s.tips[#s.tips], way, strengthOf(s.life), s.colours, u, s.root)
		else
			layRibbon(ribbon, s.tips, s.bases, strengthOf(s.life), s.colours, u, nil, Vector3.zero)
		end
	end
	if path.over then emitWind(s) end
end

local function step(dt: number)
	local now = os.clock()
	for trail, s in sampling do
		-- a fighter removed mid-swing takes the trail along inside its model: the trail still has a parent then
		if not trail:IsDescendantOf(workspace) then
			dropSampling(trail)
		elseif #s.path.tips < CUT.Most then
			sample(s, now, dt)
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
	Schools.init({ run = run, folder = fxFolder, ray = worldRay, level = level })
	Guard.install(Schools.lend(), flash)
	stepConnection = RunService.Heartbeat:Connect(step)
	-- Arrivals (smoothness thread) hands over new trails only; without it every object that streams in would be looked at
	local arrivals = game:GetService("ReplicatedStorage"):FindFirstChild("Arrivals")
	table.insert(connections, if arrivals then (require(arrivals) :: any).now("Trail", hookTrail) else workspace.DescendantAdded:Connect(hookTrail))
	for _, other in Players:GetPlayers() do
		if other.Character then
			for _, inst in other.Character:GetDescendants() do hookTrail(inst) end
		end
	end
	local remote = ReplicatedStorage:WaitForChild("CombatRemote", 30)
	if remote and remote:IsA("RemoteEvent") then
		table.insert(connections, remote.OnClientEvent:Connect(function(event: any, ...: any)
			if event == "Hit" then
				onHit(...)
			elseif event == "Swing" then
				local body, _, _, _, startup, _, info = ...
				if typeof(body) == "Instance" and body:IsA("Model") then Schools.tell(body, if type(info) == "table" and info.slot == "Skill" and type(startup) == "number" then startup else nil) end
			elseif DEFENCE[event] and Guard.on() then
				onDefence(event, ...)
			end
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
	for trail in sampling do dropSampling(trail) end
	if stepConnection then stepConnection:Disconnect() end
	stepConnection = nil
	for _, effect in effects do effect.done() end
	table.clear(effects)
	Schools.stop()
	Guard.stop()
	for _, entry in splats do give(entry.part) end
	table.clear(splats)
	for _, light in flashes do light:Destroy() end
	table.clear(flashes)
	if holder then holder:Destroy() end
	holder = nil
	if ribbonHolder then ribbonHolder:Destroy() end
	ribbonHolder = nil
	table.clear(freeRibbons)
	ribbonsAlive = 0
	table.clear(slots)
	table.clear(lastSwing)
end

StrikeFX.newPath, StrikeFX.follow, StrikeFX.beginOf = newPath, follow, beginOf -- for the test on the real moves (strikeschools/test/moves)

function StrikeFX.stats(): { effects: number, wind: number, drops: number, splats: number, cracks: number }
	return { effects = #effects, wind = windAlive, drops = dropsAlive, splats = #splats, cracks = #cracks }
end

return StrikeFX
