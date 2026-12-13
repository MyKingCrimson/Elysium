-- Elysium Game design system installer, part 4 of 4. Run in Studio (Edit mode),
-- parts in order. Built by roblox/tools/build_install_design.py: do not edit.
-- Writes a script only when its live source is the one this was built against
-- (or it is already installed); anything else is skipped and reported.
local FORCE = {} -- e.g. { ["ReplicatedStorage.ElysiumUI"] = true } to overwrite a changed script
local report = {}
local function hash(s)
	local h = 5381
	local started = false
	for i = 1, #s do
		local b = string.byte(s, i)
		if b ~= 13 and (started or b ~= 10) then
			started = true
			h = (h * 33 + b) % 4294967296
		end
	end
	return h
end
local function put(path, class, expected, source)
	local parts = string.split(path, ".")
	local parent = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		parent = parent and parent:FindFirstChild(parts[i])
	end
	if not parent then table.insert(report, "MISSING PARENT  " .. path) return end
	local name = parts[#parts]
	local s = parent:FindFirstChild(name)
	if not s then
		if expected ~= "new" then table.insert(report, "NOT FOUND, skipped  " .. path) return end
		s = Instance.new(class)
		s.Name = name
		s.Source = source
		s.Parent = parent
		table.insert(report, "created  " .. path)
		return
	end
	local live = hash(s.Source)
	if live == hash(source) then table.insert(report, "already installed  " .. path) return end
	if expected ~= "new" and live ~= expected and not FORCE[path] then
		table.insert(report, "CHANGED SINCE READ, skipped  " .. path)
		return
	end
	s.Source = source
	table.insert(report, "wrote  " .. path)
end
put("ServerScriptService.CraftWorld", "ModuleScript", 2570533865, [==========[
-- Elysium: Ringbearers — mining sites, caves, smithies and market halls (server)
-- Put this ModuleScript in ServerScriptService, named "CraftWorld".
--
-- Builds everything at server start from CraftConfig (same seed every server,
-- so vein ids match): workspace.CraftWorld
--   Veins/    one Model per vein: Rock + crystals. Attributes: VeinId, Ore, Mode
--             (static | active), Zone (1-3), Site
--   Caves/    carved terrain cave systems (lift, mine tunnel, three caverns, grottoes)
--   Stations/ furnaces, anvils, jeweller's benches, special forges, suppliers
--   Markets/  Trade Ledger halls with a trading counter and an NPC merchant
-- Surface veins and buildings are dropped onto the map by raycasts; buildings
-- look for a clear spot near their city marker.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumTheme"))

local D = require(ReplicatedStorage:WaitForChild("Craft"):WaitForChild("CraftData"))
local C = D.C

local W = {}
W.veins = {} -- [veinId] = model
W.caves = {} -- [siteId] = { entrance = CFrame, inside = CFrame, zones = {CFrame} }
W.hazards = {} -- { pos, radius, dps, label }

local root
local function folder(name, parent)
	local f = parent:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function hex(s) return Color3.fromHex(s) end

local function part(props)
	local p = Instance.new(props.Class or "Part")
	props.Class = nil
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Parent" then p[k] = v end
	end
	p.Parent = props.Parent
	return p
end

---------------------------------------------------------------------------
-- Map queries
---------------------------------------------------------------------------
local map = workspace:FindFirstChild("ElysiumMap")
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
local groundList = {}
if map then
	for _, n in ipairs({ "Terrain", "Roads", "Towns", "Landmarks" }) do
		local f = map:FindFirstChild(n)
		if f then table.insert(groundList, f) end
	end
end
table.insert(groundList, workspace.Terrain)
ground.FilterDescendantsInstances = groundList

local function anchorPos(name)
	local loc = map and map:FindFirstChild("Locations")
	local m = loc and loc:FindFirstChild(name)
	if not m then return nil end
	return m:IsA("BasePart") and m.Position or m:GetPivot().Position
end
W.anchorPos = anchorPos

local function dropTo(x, z, fromY)
	local hit = workspace:Raycast(Vector3.new(x, fromY or 3000, z), Vector3.new(0, -6000, 0), ground)
	if not hit then return nil end
	local inst = hit.Instance
	local water = map and map:FindFirstChild("Water")
	if water and inst:IsDescendantOf(water) then return nil end
	if hit.Material == Enum.Material.Water then return nil end
	return hit.Position, hit.Normal, inst
end
W.dropTo = dropTo

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local function clearSpot(center, footprint, height, maxR)
	local excl = { root }
	if map then
		for _, n in ipairs({ "Terrain", "Roads", "Water", "SafeZones", "Sky" }) do
			local f = map:FindFirstChild(n)
			if f then table.insert(excl, f) end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(excl, p.Character) end end
	overlap.FilterDescendantsInstances = excl
	local rng = Random.new(math.floor(center.X * 7 + center.Z * 13))
	for ring = 0, 10 do
		local r = ring * (maxR or 260) / 10
		local tries = ring == 0 and 1 or 10
		for i = 1, tries do
			local a = (i / tries) * math.pi * 2 + rng:NextNumber() * 0.6
			local x, z = center.X + math.cos(a) * r, center.Z + math.sin(a) * r
			local pos, normal = dropTo(x, z, center.Y + 400)
			if pos and normal.Y > 0.88 then
				local box = CFrame.new(pos + Vector3.new(0, height / 2 + 0.6, 0))
				local hits = workspace:GetPartBoundsInBox(box, Vector3.new(footprint.X, height, footprint.Z), overlap)
				if #hits == 0 then return pos end
			end
		end
	end
	return nil
end
W.clearSpot = clearSpot

---------------------------------------------------------------------------
-- Veins
---------------------------------------------------------------------------
local veinFolder
local veinCount = 0
local ROCK = { Enum.Material.Slate, Enum.Material.Basalt, Enum.Material.Rock }

function W.makeVein(siteId, oreId, mode, zone, cf, rng, embedded)
	local o = C.Ores[oreId]
	veinCount += 1
	local id = siteId .. "_" .. veinCount
	local model = Instance.new("Model")
	model.Name = "Vein_" .. oreId
	local size = Vector3.new(3.6 + rng:NextNumber() * 1.6, 2.6 + rng:NextNumber() * 1.2, 3.4 + rng:NextNumber() * 1.6)
	if oreId == "Adamante" or oreId == "GlacialObsidian" then size *= 1.25 end
	local rockCF = cf * CFrame.new(0, size.Y * 0.32, 0) * CFrame.Angles(rng:NextNumber() * 0.3 - 0.15, rng:NextNumber() * math.pi * 2, rng:NextNumber() * 0.3 - 0.15)
	local rockColor = oreId == "GlacialObsidian" and hex("#c9dbe6") or (oreId == "Obsidian" and hex("#2a2326") or hex("#5c5650"):Lerp(hex("#6f655a"), rng:NextNumber()))
	local rock = part({
		Name = "Rock", Size = size, CFrame = rockCF, Color = rockColor,
		Material = oreId == "GlacialObsidian" and Enum.Material.Glacier or ROCK[rng:NextInteger(1, #ROCK)], Parent = model,
	})
	part({
		Name = "Base", Size = Vector3.new(size.X * 1.15, size.Y * 0.45, size.Z * 0.9),
		CFrame = rockCF * CFrame.new(size.X * 0.12, -size.Y * 0.35, 0) * CFrame.Angles(0, 0.5, 0.1),
		Color = rockColor:Lerp(Color3.new(0, 0, 0), 0.15), Material = rock.Material, Parent = model,
	})
	-- ore crystals poking out of the rock
	local crystalColor = hex(o.color)
	local mat = o.gem and Enum.Material.Glass or (oreId == "Obsidian" and Enum.Material.Glass or (oreId == "Coal" and Enum.Material.Slate or Enum.Material.Metal))
	if oreId == "GlacialObsidian" then mat = Enum.Material.Ice end
	local nCrystal = rng:NextInteger(4, 6)
	for i = 1, nCrystal do
		local dir = Vector3.new(rng:NextNumber() - 0.5, rng:NextNumber() * 0.6 + 0.15, rng:NextNumber() - 0.5).Unit
		local local_ = Vector3.new(dir.X * size.X * 0.48, dir.Y * size.Y * 0.48, dir.Z * size.Z * 0.48)
		local s = 0.45 + rng:NextNumber() * 0.55
		local cp = part({
			Class = o.gem and "Part" or "Part",
			Name = "Crystal", Size = Vector3.new(s * 0.7, s * (o.gem and 1.6 or 0.9), s * 0.7),
			CFrame = rockCF * CFrame.new(local_) * CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(math.rad(90), rng:NextNumber() * 3, 0),
			Color = crystalColor, Material = mat, Reflectance = o.gem and 0.2 or 0.05,
			Transparency = o.gem and 0.15 or 0, CanCollide = false, Parent = model,
		})
		if i == 1 and o.glint > 0.4 then
			local light = Instance.new("PointLight")
			light.Color = crystalColor
			light.Brightness = 0.6 * o.glint
			light.Range = 7
			light.Shadows = false
			light.Parent = cp
		end
	end
	model.PrimaryPart = rock
	model:SetAttribute("VeinId", id)
	model:SetAttribute("Ore", oreId)
	model:SetAttribute("Mode", mode)
	model:SetAttribute("Zone", zone or 1)
	model:SetAttribute("Site", siteId)
	if embedded then model:SetAttribute("Embedded", true) end
	-- interaction: click (mouse/touch) or the prompt (keyboard/gamepad)
	local cd = Instance.new("ClickDetector")
	cd.MaxActivationDistance = C.Mining.Range + 8
	cd.Parent = rock
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = mode == "active" and "Strike" or "Mine"
	prompt.ObjectText = o.name .. (mode == "active" and " (active vein)" or "")
	prompt.MaxActivationDistance = C.Mining.Range
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.Parent = rock
	model.Parent = veinFolder
	W.veins[id] = model
	return model
end

local function weightedPick(weights, rng)
	local total = 0
	for _, w in pairs(weights) do total += w end
	local r = rng:NextNumber() * total
	local keys = {}
	for k in pairs(weights) do table.insert(keys, k) end
	table.sort(keys)
	for _, k in ipairs(keys) do
		r -= weights[k]
		if r <= 0 then return k end
	end
	return keys[#keys]
end
W.weightedPick = weightedPick

-- a cluster of veins of one ore, with rare embedded nodes, around cf
local function cluster(siteId, zone, weights, centerCF, rng, spread, modeFn)
	local ore = weightedPick(weights, rng)
	local n = rng:NextInteger(C.Caves.ClusterSize[1], C.Caves.ClusterSize[2])
	for i = 1, n do
		local a = rng:NextNumber() * math.pi * 2
		local r = (i == 1) and 0 or (4 + rng:NextNumber() * spread)
		local cf = centerCF * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r)
		local this, embedded = ore, false
		for _, e in ipairs(C.Caves.Embedded) do
			if e[1] ~= ore and rng:NextNumber() < e[2] * (C.Caves.EmbeddedDepth[zone] or 1) then
				this, embedded = e[1], true
				break
			end
		end
		W.makeVein(siteId, this, modeFn(rng), zone, cf, rng, embedded)
	end
end

local function modeRoll(rng)
	return rng:NextNumber() < C.Caves.ActiveShare and "active" or "static"
end

---------------------------------------------------------------------------
-- Caves: carved terrain cave systems (one 1000-stud cell each, deep under the map)
--   lift shaft -> timbered mine tunnel with rails -> cavern 1 (entrance zone)
--   -> winding descending tunnel -> cavern 2 (middle: pool, glowing fungi, side grotto)
--   -> winding tunnel -> cavern 3 (deep: crystals, lava cracks, side grotto)
-- Terrain gives rough rock walls, domed ceilings, stalactites and columns.
---------------------------------------------------------------------------
local caveFolder
local T = workspace.Terrain
local UP = Vector3.new(0, 1, 0)
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }

local function torch(parent, cf)
	local p = part({ Name = "Torch", Size = Vector3.new(0.4, 1.6, 0.4), CFrame = cf, Color = hex("#5a3d26"), Material = Enum.Material.Wood, CanCollide = false, Parent = parent })
	local flame = part({ Name = "Flame", Size = Vector3.new(0.5, 0.6, 0.5), CFrame = cf * CFrame.new(0, 1, 0), Color = hex("#ffb347"), Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	local l = Instance.new("PointLight")
	l.Color = hex("#ffb066")
	l.Range = 24
	l.Brightness = 1.4
	l.Shadows = true
	l.Parent = flame
	local fire = Instance.new("Fire")
	fire.Size = 2
	fire.Heat = 4
	fire.Parent = flame
	return p
end

local function lantern(parent, pos, range)
	part({ Name = "Chain", Size = Vector3.new(0.12, 1.2, 0.12), CFrame = CFrame.new(pos + Vector3.new(0, 0.9, 0)), Color = hex("#2b2b2b"), Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
	part({ Name = "LanternCap", Size = Vector3.new(0.8, 0.25, 0.8), CFrame = CFrame.new(pos + Vector3.new(0, 0.45, 0)), Color = hex("#2b2b2b"), Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
	local glass = part({ Name = "Lantern", Size = Vector3.new(0.6, 0.7, 0.6), CFrame = CFrame.new(pos), Color = hex("#ffc874"), Material = Enum.Material.Neon, Transparency = 0.15, CanCollide = false, Parent = parent })
	local l = Instance.new("PointLight")
	l.Color = hex("#ffbe73")
	l.Range = range or 18
	l.Brightness = 1.2
	l.Shadows = false
	l.Parent = glass
end

local function rotY(v, a)
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(v.X * c - v.Z * s, v.Y, v.X * s + v.Z * c)
end

local function pickMat(pal, rng)
	local total = 0
	for _, e in ipairs(pal) do total += e[2] end
	local r = rng:NextNumber() * total
	for _, e in ipairs(pal) do
		r -= e[2]
		if r <= 0 then return e[1] end
	end
	return pal[1][1]
end

local function caveWeights(site, zone)
	local Ty = C.Caves.Types[site.cave]
	local w
	if site.cave == "Gem" then
		w = ({ { [site.gem] = 3, Coal = 2, Copper = 1 }, { [site.gem] = 6, Iron = 1 }, { [site.gem] = 8 } })[zone]
	else
		w = {}
		for k, v in pairs(Ty.zones[zone]) do w[k] = v end
	end
	if zone == 3 and site.cave ~= "Gem" and site.cave ~= "PlatinumGold" then
		w.Mithral = (w.Mithral or 0) + C.Caves.UnderworldMithral
	end
	return w
end

-- a cave under construction: every carve is queued, then written shell -> air -> floor
local function newPlan()
	return { shell = {}, air = {}, floors = {}, tubes = {}, caverns = {} }
end

local function planCavern(plan, center, R, rng, zone, pal)
	local G = C.CaveGen.Cavern
	local cav = { center = center, R = R, zone = zone }
	local n = rng:NextInteger(G.balls[1], G.balls[2])
	for i = 1, n do
		local a = rng:NextNumber() * math.pi * 2
		local d = (i == 1) and 0 or rng:NextNumber() * R * 0.45
		local rb = R * (0.55 + rng:NextNumber() * 0.2)
		local c = center + Vector3.new(math.cos(a) * d, rb * (0.45 + rng:NextNumber() * 0.25), math.sin(a) * d)
		table.insert(plan.shell, { c, rb + C.CaveGen.Shell, pickMat(pal, rng) })
		table.insert(plan.air, { c, rb })
	end
	-- a dome or two above, so ceilings are uneven
	for _ = 1, 2 do
		local a = rng:NextNumber() * math.pi * 2
		local c = center + Vector3.new(math.cos(a) * R * 0.3, R * 0.9, math.sin(a) * R * 0.3)
		local rb = R * 0.42
		table.insert(plan.shell, { c, rb + C.CaveGen.Shell, pickMat(pal, rng) })
		table.insert(plan.air, { c, rb })
	end
	table.insert(plan.floors, { kind = "cyl", cf = CFrame.new(center - Vector3.new(0, 8, 0)), h = 16, r = R * 1.05, mat = pal.floor })
	table.insert(plan.caverns, cav)
	return cav
end

-- a tube along points { pos (floor point), r }
local function planTube(plan, pts, pal, rng)
	local tube = { samples = {} }
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local seg = b.pos - a.pos
		local len = seg.Magnitude
		local steps = math.max(1, math.ceil(len / 3))
		for s = 0, steps - 1 do
			local t = s / steps
			local p = a.pos:Lerp(b.pos, t)
			local r = a.r + (b.r - a.r) * t
			local c = p + UP * (r * 0.55)
			table.insert(plan.shell, { c, r + C.CaveGen.Shell, pickMat(pal, rng) })
			table.insert(plan.air, { c, r })
			table.insert(tube.samples, { p, r })
		end
		-- floor slab along the segment
		local flat = Vector3.new(seg.X, 0, seg.Z)
		if flat.Magnitude > 0.1 then
			local mid = (a.pos + b.pos) / 2
			local cf = CFrame.lookAt(mid, mid + seg) * CFrame.new(0, -5, 0)
			table.insert(plan.floors, { kind = "block", cf = cf, size = Vector3.new(math.min(a.r, b.r) * 1.7, 10, len + 4), mat = pal.floor })
		end
	end
	table.insert(plan.tubes, tube)
	return tube
end

-- path between two floor points: flat out of the first cavern, winding descent, flat into the next
local function windingPoints(from, to, flatA, flatB, rng)
	local G = C.CaveGen.Tunnel
	local dir = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dist = dir.Magnitude
	dir = dir.Unit
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local pts = {}
	local r0 = G.radius[1] + rng:NextNumber() * (G.radius[2] - G.radius[1])
	table.insert(pts, { pos = from, r = r0 })
	table.insert(pts, { pos = from + dir * flatA, r = r0 })
	local n = 5
	local phase = rng:NextNumber() * math.pi * 2
	local wig = G.wiggle * (dist - flatA - flatB) / 4
	for i = 1, n - 1 do
		local t = i / n
		local along = flatA + (dist - flatA - flatB) * t
		local y = from.Y + (to.Y - from.Y) * t
		local lateral = math.sin(phase + t * math.pi * 2) * wig
		local p = from + dir * along + side * lateral
		table.insert(pts, { pos = Vector3.new(p.X, y, p.Z), r = G.radius[1] + rng:NextNumber() * (G.radius[2] - G.radius[1]) })
	end
	table.insert(pts, { pos = to - dir * flatB, r = r0 })
	table.insert(pts, { pos = to, r = r0 })
	return pts
end

local function writePlan(plan)
	local ops = 0
	local function tick()
		ops += 1
		if ops % 150 == 0 then task.wait() end
	end
	for _, s in ipairs(plan.shell) do T:FillBall(s[1], s[2], s[3]) tick() end
	for _, a in ipairs(plan.air) do T:FillBall(a[1], a[2], Enum.Material.Air) tick() end
	for _, f in ipairs(plan.floors) do
		if f.kind == "cyl" then T:FillCylinder(f.cf, f.h, f.r, f.mat) else T:FillBlock(f.cf, f.size, f.mat) end
		tick()
	end
end

local function rayDown(pos, dist)
	return workspace:Raycast(pos, Vector3.new(0, -(dist or 40), 0), terrainOnly)
end

-- the timbered mine tunnel from the lift to the first cavern
local function mineTunnel(model, O, dir, L, pal)
	local G = C.CaveGen
	local look = CFrame.lookAt(O, O + dir)
	-- lift shaft and tunnel, cut as boxes into a rock block
	T:FillBlock(look * CFrame.new(0, 14, -L / 2 + 2), Vector3.new(32, 46, L + 28), pal[1][1])
	T:FillBlock(look * CFrame.new(0, 28, 0), Vector3.new(14, 56, 14), Enum.Material.Air) -- the shaft
	T:FillBlock(look * CFrame.new(0, 5.5, -L / 2), Vector3.new(11, 11, L), Enum.Material.Air)
	T:FillBlock(look * CFrame.new(0, -4, -L / 2), Vector3.new(12, 8, L + 6), pal.floor)
	local wood, dark = hex("#6b4a2e"), hex("#4a3320")
	-- timber sets every 8 studs, lanterns on every other one
	local k = 0
	for z = 6, L - 2, 8 do
		k += 1
		local base = look * CFrame.new(0, 0, -z)
		for _, sx in ipairs({ -1, 1 }) do
			part({ Name = "Post", Size = Vector3.new(1, 10, 1), CFrame = base * CFrame.new(sx * 4.6, 5, 0), Color = wood, Material = Enum.Material.Wood, Parent = model })
		end
		part({ Name = "Cap", Size = Vector3.new(10.6, 1.1, 1.2), CFrame = base * CFrame.new(0, 10.4, 0), Color = dark, Material = Enum.Material.Wood, Parent = model })
		part({ Name = "Lagging", Size = Vector3.new(10.6, 0.3, 6.8), CFrame = base * CFrame.new(0, 11.1, 3.4), Color = dark, Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = model })
		if k % 2 == 1 then lantern(model, (base * CFrame.new(0, 8.6, 0)).Position, 20) end
	end
	-- rails and sleepers
	local railCF = look * CFrame.new(0, 0.15, -L / 2 - 2)
	for _, sx in ipairs({ -1.5, 1.5 }) do
		part({ Name = "Rail", Size = Vector3.new(0.25, 0.3, L + 8), CFrame = railCF * CFrame.new(sx, 0.25, 0), Color = hex("#5d5a57"), Material = Enum.Material.Metal, CanCollide = false, Parent = model })
	end
	for z = 3, L + 4, 2.6 do
		part({ Name = "Sleeper", Size = Vector3.new(4.4, 0.25, 0.8), CFrame = look * CFrame.new(0, 0.1, -z), Color = dark, Material = Enum.Material.Wood, CanCollide = false, Parent = model })
	end
	-- a minecart of ore near the end
	local cart = look * CFrame.new(0, 1.6, -L + 6)
	part({ Name = "Cart", Size = Vector3.new(3.6, 2.2, 4.6), CFrame = cart, Color = hex("#4b3a2a"), Material = Enum.Material.WoodPlanks, Parent = model })
	part({ Name = "CartBand", Size = Vector3.new(3.8, 0.3, 4.8), CFrame = cart * CFrame.new(0, 0.9, 0), Color = hex("#3a3a3a"), Material = Enum.Material.Metal, CanCollide = false, Parent = model })
	part({ Name = "CartOre", Size = Vector3.new(3.1, 0.8, 4.1), CFrame = cart * CFrame.new(0, 1.2, 0), Color = hex("#4a4540"), Material = Enum.Material.Pebble, CanCollide = false, Parent = model })
	for _, sx in ipairs({ -1.5, 1.5 }) do
		for _, sz in ipairs({ -1.5, 1.5 }) do
			local w = part({ Name = "Wheel", Size = Vector3.new(0.3, 1, 1), CFrame = cart * CFrame.new(sx * 1.25, -1.1, sz), Color = hex("#2e2e2e"), Material = Enum.Material.Metal, CanCollide = false, Parent = model })
			w.Shape = Enum.PartType.Cylinder
		end
	end
	-- crates and a pick rack by the lift
	part({ Name = "Crate", Size = Vector3.new(2.6, 2.6, 2.6), CFrame = look * CFrame.new(4, 1.3, -9) * CFrame.Angles(0, 0.3, 0), Color = hex("#8a6a42"), Material = Enum.Material.WoodPlanks, Parent = model })
	part({ Name = "Crate", Size = Vector3.new(2, 2, 2), CFrame = look * CFrame.new(4.2, 3.6, -9.2) * CFrame.Angles(0, -0.2, 0), Color = hex("#7a5c38"), Material = Enum.Material.WoodPlanks, Parent = model })
	-- the lift: a cage at the shaft bottom, cables up into the dark, daylight far above
	local cageCF = look
	part({ Name = "LiftFloor", Size = Vector3.new(9, 0.8, 9), CFrame = cageCF * CFrame.new(0, -0.4, 0), Color = hex("#5a4632"), Material = Enum.Material.WoodPlanks, Parent = model })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part({ Name = "CagePost", Size = Vector3.new(0.5, 9, 0.5), CFrame = cageCF * CFrame.new(sx * 4.2, 4.5, sz * 4.2), Color = hex("#3c3c3c"), Material = Enum.Material.Metal, Parent = model })
		end
		part({ Name = "CageSide", Size = Vector3.new(0.2, 8, 8.4), CFrame = cageCF * CFrame.new(sx * 4.3, 4.5, 0), Color = hex("#3c3c3c"), Material = Enum.Material.DiamondPlate, Transparency = 0.55, CanCollide = true, Parent = model })
	end
	part({ Name = "CageBack", Size = Vector3.new(8.4, 8, 0.2), CFrame = cageCF * CFrame.new(0, 4.5, 4.3), Color = hex("#3c3c3c"), Material = Enum.Material.DiamondPlate, Transparency = 0.55, Parent = model })
	part({ Name = "CageTop", Size = Vector3.new(9, 0.6, 9), CFrame = cageCF * CFrame.new(0, 9.2, 0), Color = hex("#3c3c3c"), Material = Enum.Material.Metal, Parent = model })
	for _, sx in ipairs({ -2, 2 }) do
		part({ Name = "Cable", Size = Vector3.new(0.2, 48, 0.2), CFrame = cageCF * CFrame.new(sx, 33.5, 0), Color = hex("#9a8f7a"), Material = Enum.Material.Fabric, CanCollide = false, Parent = model })
	end
	local sky = part({ Name = "ShaftLight", Size = Vector3.new(10, 0.5, 10), CFrame = cageCF * CFrame.new(0, 55, 0), Color = hex("#dfe9f2"), Material = Enum.Material.Neon, CanCollide = false, Parent = model })
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Bottom
	beam.Angle = 35
	beam.Range = 60
	beam.Brightness = 1.6
	beam.Color = hex("#cfe0ee")
	beam.Parent = sky
	lantern(model, (cageCF * CFrame.new(0, 8.2, 0)).Position, 16)
	-- the lift lever: leave the cave
	local lever = part({ Name = "LiftLever", Size = Vector3.new(0.4, 2.4, 0.4), CFrame = cageCF * CFrame.new(-3.2, 2.2, 3.2) * CFrame.Angles(0.4, 0, 0), Color = hex("#8a2b1e"), Material = Enum.Material.Metal, Parent = model })
	return lever
end

local function decorate(model, cav, rng, site, pal, placed)
	local G = C.CaveGen
	local c, R, zone = cav.center, cav.R, cav.zone
	-- stalactites, stalagmites and the odd column
	for i = 1, G.Stalactites do
		local a = rng:NextNumber() * math.pi * 2
		local d = rng:NextNumber() * R * 0.85
		local p = c + Vector3.new(math.cos(a) * d, 7, math.sin(a) * d)
		local up = workspace:Raycast(p, UP * 80, terrainOnly)
		if up then
			local m = rng:NextInteger(1, 3) == 1 and Enum.Material.Limestone or pickMat(pal, rng)
			local len = 1 + rng:NextNumber() * 0.8
			T:FillBall(up.Position - UP * 1.5 * len, 3.4, m)
			T:FillBall(up.Position - UP * 4 * len, 2.6, m)
			T:FillBall(up.Position - UP * 6.2 * len, 2.1, m)
			if i % 4 == 0 and (up.Position.Y - c.Y) < 34 then -- a full column
				T:FillCylinder(CFrame.new((up.Position + Vector3.new(p.X, c.Y, p.Z)) / 2), up.Position.Y - c.Y, 3, m)
				table.insert(placed, Vector3.new(p.X, c.Y, p.Z))
			end
		end
	end
	for _ = 1, G.Stalagmites do
		local a = rng:NextNumber() * math.pi * 2
		local d = R * (0.35 + rng:NextNumber() * 0.55)
		local p = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local ok = true
		for _, q in ipairs(placed) do if (q - p).Magnitude < 7 then ok = false break end end
		if ok then
			local m = pickMat(pal, rng)
			T:FillBall(p + UP * 0.5, 3.2, m)
			T:FillBall(p + UP * 3, 2.4, m)
			T:FillBall(p + UP * 5, 2, m)
			table.insert(placed, p)
		end
	end
	-- wall torches (the miners lit the first two caverns better than the deep)
	for i = 1, G.Torches[zone] do
		local a = (i / G.Torches[zone]) * math.pi * 2 + rng:NextNumber() * 0.6
		local from = c + UP * 7
		local hit = workspace:Raycast(from, Vector3.new(math.cos(a), 0, math.sin(a)) * (R * 2), terrainOnly)
		if hit then
			local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
			if n.Magnitude > 0.3 then
				torch(model, CFrame.lookAt(hit.Position + n.Unit * 0.6, hit.Position + n.Unit * 2) * CFrame.Angles(math.rad(-20), 0, 0))
			end
		end
	end
	-- zone 2: a still pool and glowing fungi
	if zone == 2 then
		local a = rng:NextNumber() * math.pi * 2
		local p = c + Vector3.new(math.cos(a) * R * 0.45, 0, math.sin(a) * R * 0.45)
		T:FillBall(p - UP * 2, 8, Enum.Material.Air)
		T:FillBall(p - UP * 2.5, 7.5, Enum.Material.Water)
		T:FillCylinder(CFrame.new(p + UP * 5), 10, 10, Enum.Material.Air)
		cav.pool = p
		table.insert(placed, p)
		for k = 1, G.Fungi do
			local fa = a + (rng:NextNumber() - 0.5) * 2.2
			local fd = R * (0.5 + rng:NextNumber() * 0.4)
			local fp = c + Vector3.new(math.cos(fa) * fd, 6, math.sin(fa) * fd)
			local hit = rayDown(fp, 14)
			if hit and (hit.Position - p).Magnitude > 9 then
				local h = 0.8 + rng:NextNumber() * 1.6
				local col = hex(k % 3 == 0 and "#7fe0d0" or "#5fc6ff")
				part({ Name = "FungusStem", Size = Vector3.new(0.35, h, 0.35), CFrame = CFrame.new(hit.Position + UP * h / 2), Color = hex("#d9d2c0"), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = model })
				local cap = part({ Name = "FungusCap", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(hit.Position + UP * h), Color = col, Material = Enum.Material.Neon, CanCollide = false, Parent = model })
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Scale = Vector3.new(1.2 + h * 0.4, 0.45, 1.2 + h * 0.4)
				mesh.Parent = cap
				if k % 3 == 1 then
					local l = Instance.new("PointLight")
					l.Color = col
					l.Range = 12
					l.Brightness = 0.9
					l.Shadows = false
					l.Parent = cap
				end
			end
		end
	end
	-- zone 3: crystals on the walls; lava cracks in hot or iron caves
	if zone == 3 then
		local col = hex(site.gem and C.Ores[site.gem].color or (G.CrystalColor[site.cave] or "#9fd8ff"))
		for k = 1, G.Crystals do
			local a = rng:NextNumber() * math.pi * 2
			local from = c + UP * (6 + rng:NextNumber() * 6)
			local hit = workspace:Raycast(from, Vector3.new(math.cos(a), 0, math.sin(a)) * (R * 2), terrainOnly)
			if hit then
				local base = CFrame.lookAt(hit.Position, hit.Position + hit.Normal)
				for j = 1, 3 do
					local s = 0.6 + rng:NextNumber() * 0.8
					local cp = part({ Name = "Crystal", Size = Vector3.new(s * 0.6, s * 0.6, s * 2.6),
						CFrame = base * CFrame.Angles((rng:NextNumber() - 0.5) * 1.1, (rng:NextNumber() - 0.5) * 1.1, 0) * CFrame.new(0, 0, -s * 0.9),
						Color = col, Material = Enum.Material.Glass, Transparency = 0.2, Reflectance = 0.2, CanCollide = false, Parent = model })
					if j == 1 and k % 2 == 1 then
						local l = Instance.new("PointLight")
						l.Color = col
						l.Range = 14
						l.Brightness = 0.8
						l.Shadows = false
						l.Parent = cp
					end
				end
			end
		end
		if G.Lava[site.cave] then
			for _ = 1, 4 do
				local a = rng:NextNumber() * math.pi * 2
				local p = c + Vector3.new(math.cos(a) * R * 0.6, 0, math.sin(a) * R * 0.6)
				T:FillBall(p - UP * 2.2, 3.2, Enum.Material.CrackedLava)
				local glow = part({ Name = "LavaGlow", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(p + UP * 1), Transparency = 1, CanCollide = false, Parent = model })
				local l = Instance.new("PointLight")
				l.Color = hex("#ff6a2a")
				l.Range = 12
				l.Brightness = 1
				l.Shadows = false
				l.Parent = glow
			end
		end
	end
end

-- veins in a cavern: clusters on the floor along the walls and set into the walls
local function veinsIn(site, cav, count, rng, placed, keepClear)
	local zone = cav.zone
	local weights = caveWeights(site, zone)
	local c, R = cav.center, cav.R
	local made, tries = 0, 0
	cav.dbg = { noHit = 0, noFloor = 0, blocked = 0, wallSteep = 0 }
	local function clear(p)
		for _, q in ipairs(placed) do if (q - p).Magnitude < 6.5 then return false end end
		for _, s in ipairs(keepClear) do
			if (Vector3.new(s[1].X, 0, s[1].Z) - Vector3.new(p.X, 0, p.Z)).Magnitude < s[2] + 3 and math.abs(s[1].Y - p.Y) < 8 then return false end
		end
		if cav.pool and (cav.pool - p).Magnitude < 11 then return false end
		return true
	end
	while made < count and tries < 60 do
		tries += 1
		local ore = weightedPick(weights, rng)
		local n = math.min(rng:NextInteger(C.Caves.ClusterSize[1], C.Caves.ClusterSize[2]), count - made)
		local a0 = rng:NextNumber() * math.pi * 2
		local onWall = rng:NextNumber() < C.CaveGen.WallVeinShare
		for i = 1, n do
			local a = a0 + (i - 1) * 0.22 * (i % 2 == 0 and 1 or -1)
			local dirH = Vector3.new(math.cos(a), 0, math.sin(a))
			local hit = workspace:Raycast(c + UP * 7, dirH * (R * 2), terrainOnly)
			if hit and onWall then -- again at chest height, from just off the wall
				local d = (Vector3.new(hit.Position.X, c.Y, hit.Position.Z) - c).Magnitude
				hit = workspace:Raycast(c + dirH * math.max(d - 7, 0) + UP * (2.5 + rng:NextNumber() * 1.5), dirH * 14, terrainOnly) or hit
			end
			if hit then
				local cf
				if onWall then
					local n3 = hit.Normal
					if math.abs(n3.Y) < 0.6 then
						cf = CFrame.lookAt(hit.Position, hit.Position + n3) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.new(0, -0.8, 0)
					end
				else
					local fp = hit.Position - dirH * (4 + rng:NextNumber() * 3) + UP * 6
					local down = rayDown(fp, 16)
					if down and down.Normal.Y > 0.7 then cf = CFrame.new(down.Position) end
				end
				if not cf then
					if onWall then cav.dbg.wallSteep += 1 else cav.dbg.noFloor += 1 end
				elseif not clear(cf.Position) then
					cav.dbg.blocked += 1
				end
				if cf and clear(cf.Position) then
					local this, embedded = ore, false
					for _, e in ipairs(C.Caves.Embedded) do
						if e[1] ~= ore and rng:NextNumber() < e[2] * (C.Caves.EmbeddedDepth[zone] or 1) then
							this, embedded = e[1], true
							break
						end
					end
					W.makeVein(site.id, this, modeRoll(rng), zone, cf, rng, embedded)
					table.insert(placed, cf.Position)
					made += 1
				end
			else
				cav.dbg.noHit += 1
			end
		end
	end
	return made
end

-- where each cave's interior goes: its own cell of the underground grid
local caveSlot = 0
local function caveOrigin()
	local G = C.CaveGen.Grid
	local i = caveSlot
	caveSlot += 1
	return Vector3.new(G.origin[1] + (i % G.perRow) * G.cell, C.CaveDepth, G.origin[2] + math.floor(i / G.perRow) * G.cell)
end

function W.buildCave(site, entranceCF)
	local G = C.CaveGen
	local rng = Random.new(#site.id * 997 + (site.id:byte(1) or 0) * 31)
	local model = Instance.new("Model")
	model.Name = "Cave_" .. site.id
	model:SetAttribute("Site", site.id)
	model.Parent = caveFolder
	local deep = site.cave == "ColdIron" or site.cave == "PlatinumGold"
	local pals = {}
	for z = 1, 3 do
		local pal = {}
		for _, e in ipairs(G.Palettes[z]) do table.insert(pal, { Enum.Material[e[1]], e[2] }) end
		pal.floor = Enum.Material[G.Floors[z]]
		pals[z] = pal
	end
	if site.cave == "Gem" then
		pals[3] = { { Enum.Material.Basalt, 3 }, { Enum.Material.Slate, 2 }, { Enum.Material.Salt, 1 }, floor = Enum.Material.Slate }
	end
	-- layout
	local O = caveOrigin()
	local dir = Vector3.new(0, 0, 1)
	local L = G.MineTunnel
	local plan = newPlan()
	local R1 = G.Cavern.radius[1] + rng:NextNumber() * (G.Cavern.radius[2] - G.Cavern.radius[1])
	local tunnelEnd = O + dir * L
	local c1 = tunnelEnd + dir * (R1 * 0.9)
	local cav1 = planCavern(plan, c1, R1, rng, 1, pals[1])
	planTube(plan, { { pos = tunnelEnd - dir * 2, r = 6 }, { pos = c1, r = 7 } }, pals[1], rng)
	local prev, prevR, heading = c1, R1, 0
	local cavs = { cav1 }
	for z = 2, 3 do
		local R = G.Cavern.radius[1] + rng:NextNumber() * (G.Cavern.radius[2] - G.Cavern.radius[1])
		heading += (rng:NextNumber() - 0.5) * 2 * G.Tunnel.turn
		local len = G.Tunnel.length[1] + rng:NextNumber() * (G.Tunnel.length[2] - G.Tunnel.length[1])
		local drop = math.floor((G.Tunnel.drop[1] + rng:NextNumber() * (G.Tunnel.drop[2] - G.Tunnel.drop[1])) / 4 + 0.5) * 4 -- floors on the voxel grid
		local d = rotY(dir, heading)
		local cz = prev + d * (prevR + len + R) - UP * drop
		planTube(plan, windingPoints(prev, cz, prevR + 4, R + 4, rng), pals[z], rng)
		local cav = planCavern(plan, cz, R, rng, z, pals[z])
		table.insert(cavs, cav)
		-- a side passage to a small grotto
		local sideA = heading + (rng:NextInteger(0, 1) == 0 and -1 or 1) * (math.pi / 2 + (rng:NextNumber() - 0.5) * 0.6)
		local gr = G.Grotto.radius
		local gc = cz + rotY(dir, sideA) * (R + G.Grotto.length + gr) - UP * 4
		gc = Vector3.new(gc.X, cz.Y - 4, gc.Z)
		planTube(plan, windingPoints(cz, gc, R + 3, gr + 3, rng), pals[z], rng)
		local g = planCavern(plan, gc, gr, rng, z, pals[z])
		g.grotto = true
		table.insert(cavs, g)
		prev, prevR = cz, R
	end
	-- carve: the mine tunnel block first, then the natural rock
	writePlan({ shell = plan.shell, air = {}, floors = {} })
	local lever = mineTunnel(model, O, dir, L, pals[1])
	writePlan({ shell = {}, air = plan.air, floors = plan.floors })
	-- re-cut the timbered tunnel in case a cavern shell crossed it
	local look = CFrame.lookAt(O, O + dir)
	T:FillBlock(look * CFrame.new(0, 5.5, -L / 2), Vector3.new(11, 11, L), Enum.Material.Air)
	T:FillBlock(look * CFrame.new(0, 28, 0), Vector3.new(14, 56, 14), Enum.Material.Air)
	T:FillBlock(look * CFrame.new(0, -4, -L / 2), Vector3.new(12, 8, L + 6), pals[1].floor)
	-- decoration, then veins (keep tunnel mouths and the lift clear)
	local keepClear = { { O, 9 } }
	for _, tube in ipairs(plan.tubes) do
		for _, s in ipairs(tube.samples) do table.insert(keepClear, { s[1], s[2] }) end
	end
	local placed = {}
	for _, cav in ipairs(cavs) do decorate(model, cav, rng, site, pals[cav.zone], placed) end
	-- veins: the zone budget split between the cavern and its grotto
	local zones = {}
	for z = 1, 3 do
		local per = C.Caves.VeinsPerZone[z]
		local main, grotto
		for _, cav in ipairs(cavs) do
			if cav.zone == z then
				if cav.grotto then grotto = cav else main = cav end
			end
		end
		local inGrotto = grotto and math.min(G.Grotto.veins, per) or 0
		-- tube samples inside the cavern itself don't block veins
		local function clearFor(cav)
			local list = {}
			for _, kc in ipairs(keepClear) do
				if (Vector3.new(kc[1].X, cav.center.Y, kc[1].Z) - cav.center).Magnitude > cav.R * 0.75 then table.insert(list, kc) end
			end
			return list
		end
		local made = veinsIn(site, main, per - inGrotto, rng, placed, clearFor(main))
		if grotto then made += veinsIn(site, grotto, per - made, rng, placed, clearFor(grotto)) end
		zones[z] = CFrame.new(main.center)
	end
	-- the lift lever takes you back up
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = "Ride the lift up"
	pr.ObjectText = site.name
	pr.MaxActivationDistance = 9
	pr.RequiresLineOfSight = false
	pr.Parent = lever
	lever:SetAttribute("CaveExit", site.id)
	local inside = CFrame.lookAt(O + UP * 3.2 - dir * 1, O + UP * 3.2 + dir * 10)
	W.caves[site.id] = { entrance = entranceCF, inside = inside, zones = zones, name = site.name, origin = O, cavs = cavs, minLevel = (C.Caves.Types[site.cave] or {}).minLevel }
	return model
end

-- the mine head on the surface: a timbered adit in a rocky outcrop; coal at the mouth
function W.buildEntrance(site, pos, parent, rng)
	local m = Instance.new("Model")
	m.Name = "CaveEntrance_" .. site.id
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
	local stone, wood, dark = hex("#5d564f"), hex("#6b4a2e"), hex("#4a3320")
	-- outcrop: overlapping boulders behind and around the mouth
	for i = 1, 9 do
		local a = math.pi * (0.15 + 0.7 * (i - 1) / 8)
		local r = 7 + rng:NextNumber() * 3
		local s = 7 + rng:NextNumber() * 6
		part({ Name = "Outcrop", Size = Vector3.new(s, s * (0.8 + rng:NextNumber() * 0.5), s),
			CFrame = cf * CFrame.new(math.cos(a) * r, s * 0.3, -math.sin(a) * r * 0.6 - 3) * CFrame.Angles(rng:NextNumber() * 0.4, rng:NextNumber() * 3, rng:NextNumber() * 0.4),
			Color = stone:Lerp(hex("#4a443e"), rng:NextNumber()), Material = (i % 3 == 0) and Enum.Material.Slate or Enum.Material.Rock, Parent = m })
	end
	part({ Name = "OutcropTop", Size = Vector3.new(16, 7, 12), CFrame = cf * CFrame.new(0, 13, -4) * CFrame.Angles(0.15, 0.2, 0.05), Color = stone, Material = Enum.Material.Rock, Parent = m })
	-- timber frame
	for _, sx in ipairs({ -1, 1 }) do
		part({ Name = "Post", Size = Vector3.new(1.4, 11, 1.4), CFrame = cf * CFrame.new(sx * 4.6, 5.5, 0.5) * CFrame.Angles(0, 0, sx * 0.05), Color = wood, Material = Enum.Material.Wood, Parent = m })
	end
	part({ Name = "Lintel", Size = Vector3.new(12, 1.6, 1.8), CFrame = cf * CFrame.new(0, 11.2, 0.5), Color = dark, Material = Enum.Material.Wood, Parent = m })
	local mouth = part({ Name = "Mouth", Size = Vector3.new(8.2, 10.4, 1), CFrame = cf * CFrame.new(0, 5.2, -0.4), Color = Color3.new(0, 0, 0), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	-- rails out of the mouth and a tipped cart
	for _, sx in ipairs({ -1.5, 1.5 }) do
		part({ Name = "Rail", Size = Vector3.new(0.25, 0.3, 12), CFrame = cf * CFrame.new(sx, 0.2, 6), Color = hex("#5d5a57"), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end
	for z = 1, 11, 2.6 do
		part({ Name = "Sleeper", Size = Vector3.new(4.4, 0.25, 0.8), CFrame = cf * CFrame.new(0, 0.1, z), Color = dark, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	end
	part({ Name = "Cart", Size = Vector3.new(3.4, 2, 4.2), CFrame = cf * CFrame.new(5.5, 1.1, 9) * CFrame.Angles(0, 0.5, 0.25), Color = hex("#4b3a2a"), Material = Enum.Material.WoodPlanks, Parent = m })
	lantern(m, (cf * CFrame.new(-3.4, 9.6, 1.6)).Position, 22)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = "Go down the mine"
	pr.ObjectText = site.name
	pr.MaxActivationDistance = 10
	pr.RequiresLineOfSight = false
	pr.Parent = mouth
	mouth:SetAttribute("CaveEntrance", site.id)
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(220, 40)
	sign.StudsOffset = Vector3.new(0, 4, 0)
	sign.MaxDistance = 120
	sign.Parent = mouth
	local tl = Instance.new("TextLabel")
	tl.BackgroundTransparency = 1
	tl.Size = UDim2.fromScale(1, 1)
	Theme.worldLabel(tl, "Heading")
	tl.Text = site.name
	tl.Parent = sign
	m.Parent = parent
	-- coal at the mouth (mountain edges, cave entrances)
	for i = 1, 2 do
		W.makeVein(site.id .. "_mouth", "Coal", i == 1 and "static" or "active", 1, cf * CFrame.new((i == 1 and -1 or 1) * 13, 0, 4), rng)
	end
	return cf * CFrame.new(0, 3, 8) * CFrame.Angles(0, 0, 0)
end


---------------------------------------------------------------------------
-- Surface sites
---------------------------------------------------------------------------
local function ridgeSite(site, rng)
	local a = anchorPos(site.anchor)
	if not a then return 0 end
	local off = site.offset and Vector3.new(site.offset[1], 0, site.offset[3]) or Vector3.zero
	a += off
	local made, tries = 0, 0
	while made < site.count and tries < site.count * 12 do
		tries += 1
		local ang = rng:NextNumber() * math.pi * 2
		local r = (0.25 + 0.75 * math.sqrt(rng:NextNumber())) * site.radius
		local pos, normal = dropTo(a.X + math.cos(ang) * r, a.Z + math.sin(ang) * r)
		if pos and normal.Y > 0.55 then
			local before = veinCount
			cluster(site.id, 1, site.weights, CFrame.new(pos - Vector3.new(0, 0.6, 0)), rng, 4, modeRoll)
			made += veinCount - before
			if site.hazard then
				local hz = C.Mining.Hazard[site.hazard]
				table.insert(W.hazards, { pos = pos, radius = hz.radius, dps = hz.dps, label = hz.label })
			end
		end
	end
	return made
end

local function peakSite(site, rng)
	local x0, z0, x1, z1 = site.region[1], site.region[2], site.region[3], site.region[4]
	local samples = {}
	local step = 160
	for x = x0, x1, step do
		for z = z0, z1, step do
			local pos, normal = dropTo(x, z)
			if pos then table.insert(samples, pos) end
		end
	end
	table.sort(samples, function(a, b) return a.Y > b.Y end)
	local chosen = {}
	for _, p in ipairs(samples) do
		local far = true
		for _, q in ipairs(chosen) do
			if (Vector2.new(p.X, p.Z) - Vector2.new(q.X, q.Z)).Magnitude < 500 then far = false break end
		end
		if far then table.insert(chosen, p) end
		if #chosen >= site.count then break end
	end
	for _, p in ipairs(chosen) do
		local pos = dropTo(p.X, p.Z) or p
		W.makeVein(site.id, "Adamante", modeRoll(rng), 3, CFrame.new(pos - Vector3.new(0, 0.6, 0)), rng)
	end
	W.peaks = chosen
	return #chosen
end

---------------------------------------------------------------------------
-- Smithies and markets
---------------------------------------------------------------------------
local stationFolder, marketFolder

local function label(parent, text, offset, size)
	local b = Instance.new("BillboardGui")
	b.Size = size or UDim2.fromOffset(200, 34)
	b.StudsOffset = offset or Vector3.new(0, 3, 0)
	b.MaxDistance = 70
	b.Parent = parent
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	Theme.worldLabel(t, "CardTitle")
	t.Text = text
	t.Parent = b
	return b
end

local function prompt(parent, action, object, attrs)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Parent = parent
	for k, v in pairs(attrs or {}) do p:SetAttribute(k, v) end
	return p
end

local STATION_BUILD = {}
function STATION_BUILD.Furnace(m, cf, def, great)
	local brick = great and hex("#3d2f2a") or hex("#6b4d3a")
	local size = great and 1.4 or 1
	local body = part({ Name = "Body", Size = Vector3.new(6, 7, 6) * size, CFrame = cf * CFrame.new(0, 3.5 * size, 0), Color = brick, Material = Enum.Material.Brick, Parent = m })
	part({ Name = "Chimney", Size = Vector3.new(2.4, 6, 2.4) * size, CFrame = cf * CFrame.new(0, 10 * size, 1 * size), Color = brick, Material = Enum.Material.Brick, Parent = m })
	local mouth = part({ Name = "Glow", Size = Vector3.new(3, 2.4, 0.4) * size, CFrame = cf * CFrame.new(0, 2.2 * size, -3 * size), Color = hex("#ff7a1a"), Material = Enum.Material.Neon, Parent = m })
	local l = Instance.new("PointLight")
	l.Color = hex("#ff8a3a")
	l.Range = 16
	l.Brightness = 2
	l.Parent = mouth
	local smoke = Instance.new("Smoke")
	smoke.Size = 3
	smoke.RiseVelocity = 4
	smoke.Opacity = 0.15
	smoke.Color = hex("#4a4542")
	smoke.Parent = m:FindFirstChild("Chimney")
	return body
end
function STATION_BUILD.Anvil(m, cf)
	part({ Name = "Stump", Class = "Part", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 3, 3), CFrame = cf * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = hex("#5a3d26"), Material = Enum.Material.Wood, Parent = m })
	local top = part({ Name = "Body", Size = Vector3.new(1.4, 1.2, 3.2), CFrame = cf * CFrame.new(0, 3.2, 0), Color = hex("#3a3c3f"), Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Horn", Size = Vector3.new(0.8, 0.7, 1.4), CFrame = cf * CFrame.new(0, 3.35, -2.1), Color = hex("#3a3c3f"), Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Waist", Size = Vector3.new(1, 0.8, 1.6), CFrame = cf * CFrame.new(0, 2.4, 0), Color = hex("#2f3134"), Material = Enum.Material.Metal, Parent = m })
	-- quench trough beside it
	part({ Name = "Trough", Size = Vector3.new(2, 1.4, 4), CFrame = cf * CFrame.new(3.2, 0.7, 0), Color = hex("#4a3424"), Material = Enum.Material.Wood, Parent = m })
	part({ Name = "Water", Size = Vector3.new(1.6, 0.2, 3.6), CFrame = cf * CFrame.new(3.2, 1.35, 0), Color = hex("#2f4f63"), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false, Parent = m })
	return top
end
function STATION_BUILD.Jeweller(m, cf)
	local top = part({ Name = "Body", Size = Vector3.new(5, 0.4, 2.6), CFrame = cf * CFrame.new(0, 3, 0), Color = hex("#6b4a2e"), Material = Enum.Material.WoodPlanks, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part({ Name = "Leg", Size = Vector3.new(0.4, 3, 0.4), CFrame = cf * CFrame.new(sx * 2.2, 1.5, sz * 1.0), Color = hex("#5a3d26"), Material = Enum.Material.Wood, Parent = m })
		end
	end
	local lamp = part({ Name = "Lamp", Size = Vector3.new(0.5, 0.5, 0.5), CFrame = cf * CFrame.new(-1.8, 3.6, 0.6), Color = hex("#ffd27a"), Material = Enum.Material.Neon, Parent = m })
	local l = Instance.new("PointLight")
	l.Range = 9
	l.Brightness = 1.2
	l.Color = hex("#ffd9a0")
	l.Parent = lamp
	return top
end
function STATION_BUILD.GreatFurnace(m, cf, def) return STATION_BUILD.Furnace(m, cf, def, true) end
function STATION_BUILD.CrimsonForge(m, cf, def)
	local body = STATION_BUILD.Furnace(m, cf, def, false)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Body" then d.Color = hex("#5a1f22") end
	end
	part({ Name = "WineBasin", Size = Vector3.new(3.4, 1, 3.4), CFrame = cf * CFrame.new(4.6, 0.5, 0), Color = hex("#3a1416"), Material = Enum.Material.Slate, Parent = m })
	part({ Name = "Wine", Size = Vector3.new(3, 0.2, 3), CFrame = cf * CFrame.new(4.6, 1.05, 0), Color = hex("#7e2421"), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false, Parent = m })
	return body
end

-- (crafting framework) the Crafting skill's station
function STATION_BUILD.Workbench(m, cf)
	local top = part({ Name = "Body", Size = Vector3.new(5.4, 0.5, 2.8), CFrame = cf * CFrame.new(0, 3, 0), Color = hex("#8a6440"), Material = Enum.Material.WoodPlanks, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part({ Name = "Leg", Size = Vector3.new(0.45, 3, 0.45), CFrame = cf * CFrame.new(sx * 2.4, 1.5, sz * 1.1), Color = hex("#5a3d26"), Material = Enum.Material.Wood, Parent = m })
		end
	end
	-- a bolt of cloth, a coil of strap and a pair of shears on the top
	part({ Name = "Cloth", Class = "Part", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.8, 0.7, 0.7), CFrame = cf * CFrame.new(-1.4, 3.6, -0.4), Color = hex("#d9cdb4"), Material = Enum.Material.Fabric, Parent = m })
	part({ Name = "Strap", Class = "Part", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 0.9, 0.9), CFrame = cf * CFrame.new(0.6, 3.4, 0.5) * CFrame.Angles(0, 0, math.rad(90)), Color = hex("#7a5434"), Material = Enum.Material.Leather, Parent = m })
	part({ Name = "Shears", Size = Vector3.new(0.12, 0.08, 0.9), CFrame = cf * CFrame.new(1.7, 3.3, -0.5) * CFrame.Angles(0, math.rad(25), 0), Color = hex("#a3a9ae"), Material = Enum.Material.Metal, Parent = m })
	return top
end

-- (crafting framework) an NPC who teaches recipes (placeholder figure, RecipeConfig.Teachers)
function W.buildTeacher(npcId, T, cf, parent)
	local m = Instance.new("Model")
	m.Name = "Teacher_" .. npcId
	local cloak = T.color and hex(T.color) or hex("#55705c")
	part({ Name = "Legs", Size = Vector3.new(1.6, 2.4, 1), CFrame = cf * CFrame.new(0, 1.2, 0), Color = hex("#3a3128"), Material = Enum.Material.Fabric, Parent = m })
	local body = part({ Name = "Body", Size = Vector3.new(2, 2.2, 1.1), CFrame = cf * CFrame.new(0, 3.5, 0), Color = cloak, Material = Enum.Material.Fabric, Parent = m })
	part({ Name = "Head", Class = "Part", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1.3, 1.3), CFrame = cf * CFrame.new(0, 5.25, 0), Color = hex("#c99a76"), Material = Enum.Material.SmoothPlastic, Parent = m })
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Talk"
	p.ObjectText = T.title or T.name
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p:SetAttribute("Teacher", npcId)
	p.Parent = body
	label(body, T.name, Vector3.new(0, 3.4, 0))
	m.Parent = parent
	return m
end

local function supplier(m, cf)
	local stall = part({ Name = "Counter", Size = Vector3.new(5, 3, 2), CFrame = cf * CFrame.new(0, 1.5, 0), Color = hex("#7a5434"), Material = Enum.Material.WoodPlanks, Parent = m })
	part({ Name = "Awning", Size = Vector3.new(6, 0.3, 3.4), CFrame = cf * CFrame.new(0, 6, 0.4) * CFrame.Angles(math.rad(-10), 0, 0), Color = hex("#55705c"), Material = Enum.Material.Fabric, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		part({ Name = "Post", Size = Vector3.new(0.3, 6, 0.3), CFrame = cf * CFrame.new(sx * 2.8, 3, 1.5), Color = hex("#5a3d26"), Material = Enum.Material.Wood, Parent = m })
	end
	return stall
end

local smithyN = 0
function W.buildSmithy(entry)
	local a = anchorPos(entry.anchor)
	if not a then return nil, "no marker " .. entry.anchor end
	local pos = clearSpot(a, Vector3.new(30, 0, 16), 14, 300)
	if not pos then return nil, "no clear spot near " .. entry.anchor end
	smithyN += 1
	local m = Instance.new("Model")
	m.Name = "Smithy_" .. entry.anchor
	m:SetAttribute("City", entry.anchor)
	local face = CFrame.lookAt(pos, Vector3.new(a.X, pos.Y, a.Z))
	part({ Name = "Floor", Size = Vector3.new(30, 0.6, 16), CFrame = face * CFrame.new(0, 0.1, 0), Color = hex("#5e5750"), Material = Enum.Material.Cobblestone, Parent = m })
	local x = -11
	for _, kind in ipairs(entry.stations) do
		local def = C.Smithing.Stations[kind]
		local sm = Instance.new("Model")
		sm.Name = kind
		local cf = face * CFrame.new(x, 0.4, 2)
		local body = STATION_BUILD[kind](sm, cf, def)
		prompt(body, "Use", def.name, { Station = kind, City = entry.anchor })
		label(body, def.name, Vector3.new(0, 4, 0))
		sm.Parent = m
		x += (kind == "GreatFurnace") and 9 or 7
	end
	local sup = Instance.new("Model")
	sup.Name = "Supplier"
	local stall = supplier(sup, face * CFrame.new(0, 0.4, -6) * CFrame.Angles(0, math.pi, 0))
	prompt(stall, "Buy components", "Smithy supplier (placeholder)", { Supplier = true })
	label(stall, "Supplier", Vector3.new(0, 4.5, 0))
	sup.Parent = m
	-- (crafting framework) a workbench beside the supplier in every smithy (proposed)
	local wdef = C.Smithing.Stations.Workbench
	if wdef and STATION_BUILD.Workbench then
		local wm = Instance.new("Model")
		wm.Name = "Workbench"
		local wb = STATION_BUILD.Workbench(wm, face * CFrame.new(9, 0.4, -6) * CFrame.Angles(0, math.pi, 0))
		prompt(wb, "Use", wdef.name, { Station = "Workbench", City = entry.anchor })
		label(wb, wdef.name, Vector3.new(0, 3.5, 0))
		wm.Parent = m
	end
	-- (crafting framework) recipe teachers who stand by this city's smithy
	local okR, RC = pcall(function() return require(game:GetService("ReplicatedStorage").Craft.RecipeConfig) end)
	if okR and RC and RC.Teachers then
		local n = 0
		for npcId, T in pairs(RC.Teachers) do
			if T.besideSmithy and T.anchor == entry.anchor then
				-- between the supplier (x 0) and the workbench (x 9), clear of the stations' working spots
				local spots = { 4.5, -5.5, -9.5 }
				W.buildTeacher(npcId, T, face * CFrame.new(spots[n + 1] or (-9.5 - (n - 2) * 3), 0.4, -6.5) * CFrame.Angles(0, math.pi, 0), m)
				n += 1
			end
		end
	end
	m.Parent = stationFolder
	return m
end

function W.buildMarket(city)
	local a = anchorPos(city)
	if not a then return nil, "no marker " .. city end
	local pos = clearSpot(a + Vector3.new(30, 0, 30), Vector3.new(22, 0, 18), 16, 320)
	if not pos then return nil, "no clear spot near " .. city end
	local m = Instance.new("Model")
	m.Name = "Market_" .. city
	m:SetAttribute("City", city)
	local face = CFrame.lookAt(pos, Vector3.new(a.X, pos.Y, a.Z))
	local stone, wood, cloth = hex("#8c8173"), hex("#5a3d26"), hex("#7e2421")
	part({ Name = "Floor", Size = Vector3.new(22, 1, 18), CFrame = face * CFrame.new(0, 0.3, 0), Color = stone, Material = Enum.Material.Cobblestone, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part({ Name = "Pillar", Size = Vector3.new(1.4, 12, 1.4), CFrame = face * CFrame.new(sx * 10, 6.8, sz * 8), Color = stone, Material = Enum.Material.Slate, Parent = m })
		end
	end
	part({ Name = "Roof", Size = Vector3.new(24, 1, 20), CFrame = face * CFrame.new(0, 13.3, 0), Color = wood, Material = Enum.Material.WoodPlanks, Parent = m })
	part({ Name = "Banner", Size = Vector3.new(8, 3, 0.2), CFrame = face * CFrame.new(0, 11, -9.2), Color = cloth, Material = Enum.Material.Fabric, Parent = m })
	local counter = part({ Name = "Counter", Size = Vector3.new(10, 3.2, 2), CFrame = face * CFrame.new(0, 2.4, -2), Color = wood, Material = Enum.Material.WoodPlanks, Parent = m })
	prompt(counter, "Trade", C.Market.Name, { Market = city })
	label(counter, C.Market.Name, Vector3.new(0, 8, 0), UDim2.fromOffset(260, 40))
	local merchant = part({ Name = "MerchantTable", Size = Vector3.new(4, 3, 2), CFrame = face * CFrame.new(7, 1.8, 3), Color = wood, Material = Enum.Material.Wood, Parent = m })
	prompt(merchant, "Sell", "Merchant", { Merchant = city })
	label(merchant, "Merchant", Vector3.new(0, 3.5, 0))
	m.Parent = marketFolder
	return m
end

---------------------------------------------------------------------------
-- Studio gallery: one static and one active vein of every ore + cave doors
---------------------------------------------------------------------------
function W.buildGallery()
	local spawn = workspace:FindFirstChild("HearthholmSpawn", true)
	if not spawn then return end
	local a = spawn.Position + Vector3.new(C.Gallery.anchorOffset[1], 0, C.Gallery.anchorOffset[3])
	local pos = clearSpot(a, Vector3.new(80, 0, 30), 10, 260) or (a + Vector3.new(0, 40, 0))
	local m = Instance.new("Model")
	m.Name = "MiningGallery"
	local face = CFrame.new(pos)
	part({ Name = "Floor", Size = Vector3.new(4 * #C.OreOrder + 8, 1, 34), CFrame = face * CFrame.new(0, 0, 0), Color = hex("#5e5750"), Material = Enum.Material.Slate, Parent = m })
	m.Parent = root
	local rng = Random.new(77)
	local x0 = -2 * #C.OreOrder
	for i, oreId in ipairs(C.OreOrder) do
		local x = x0 + (i - 1) * 4 + 2
		W.makeVein("Gallery", oreId, "static", 2, face * CFrame.new(x, 0.5, -8), rng)
		W.makeVein("Gallery", oreId, "active", 3, face * CFrame.new(x, 0.5, 8), rng)
	end
	label(m.PrimaryPart or m:FindFirstChild("Floor"), "Mining gallery (Studio only): static row / active row", Vector3.new(0, 6, 0), UDim2.fromOffset(360, 36))
	W.gallery = face
	return face
end

---------------------------------------------------------------------------
-- Build everything
---------------------------------------------------------------------------
function W.build()
	local t0 = os.clock()
	root = folder("CraftWorld", workspace)
	root:ClearAllChildren()
	caveSlot = 0
	veinFolder = folder("Veins", root)
	caveFolder = folder("Caves", root)
	stationFolder = folder("Stations", root)
	marketFolder = folder("Markets", root)
	local entrances = folder("Entrances", root)
	local report = {}
	local studio = RunService:IsStudio()
	local galleryCF = studio and W.buildGallery()
	local doorN = 0
	for _, site in ipairs(C.Sites) do
		local rng = Random.new(#site.id * 131 + 7)
		local ok, err = pcall(function()
			if site.kind == "cave" then
				local pos
				if site.live and site.anchor then
					local a = anchorPos(site.anchor)
					if a then
						local off = site.offset and Vector3.new(site.offset[1], 0, site.offset[3]) or Vector3.zero
						pos = clearSpot(a + off, Vector3.new(20, 0, 10), 16, 200)
					end
				elseif site.studio and galleryCF then
					doorN += 1
					pos = (galleryCF * CFrame.new(-30 + doorN * 20, 0, 40)).Position
					local p2 = dropTo(pos.X, pos.Z, pos.Y + 30)
					pos = p2 or pos
				end
				if pos then
					local entryCF = W.buildEntrance(site, pos, entrances, rng)
					W.buildCave(site, entryCF)
					table.insert(report, ("cave %s at (%d, %d, %d)"):format(site.id, pos.X, pos.Y, pos.Z))
				else
					table.insert(report, "cave " .. site.id .. ": not placed")
				end
			elseif site.kind == "ridge" then
				table.insert(report, ("ridge %s: %d veins"):format(site.id, ridgeSite(site, rng)))
			elseif site.kind == "peaks" then
				table.insert(report, ("peaks %s: %d veins"):format(site.id, peakSite(site, rng)))
			end
		end)
		if not ok then table.insert(report, "site " .. site.id .. " failed: " .. tostring(err)) end
	end
	-- Studio: doors to live caves from the gallery too
	if galleryCF then
		for _, site in ipairs(C.Sites) do
			if site.kind == "cave" and site.live and W.caves[site.id] then
				doorN += 1
				local pos = (galleryCF * CFrame.new(-30 + doorN * 20, 0, 40)).Position
				pos = dropTo(pos.X, pos.Z, pos.Y + 30) or pos
				local door = part({ Name = "Door_" .. site.id, Size = Vector3.new(6, 9, 1), CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)), Color = hex("#2a2420"), Material = Enum.Material.Slate, Parent = entrances })
				local pr = Instance.new("ProximityPrompt")
				pr.ActionText = "Enter (test door)"
				pr.ObjectText = site.name
				pr.MaxActivationDistance = 9
				pr.RequiresLineOfSight = false
				pr.Parent = door
				door:SetAttribute("CaveEntrance", site.id)
				label(door, site.name, Vector3.new(0, 6, 0))
			end
		end
	end
	for _, entry in ipairs(C.Smithing.Smithies) do
		local m, err = W.buildSmithy(entry)
		table.insert(report, m and ("smithy " .. entry.anchor) or ("smithy " .. entry.anchor .. ": " .. tostring(err)))
	end
	for _, city in ipairs(C.Market.Cities) do
		local m, err = W.buildMarket(city)
		table.insert(report, m and ("market " .. city) or ("market " .. city .. ": " .. tostring(err)))
	end
	table.insert(report, ("veins: %d, built in %.1fs"):format(veinCount, os.clock() - t0))
	W.report = report
	return report
end

return W
]==========])
put("StarterPlayer.StarterPlayerScripts.StableClient", "LocalScript", 3940588377, [==========[
-- Elysium: Ringbearers — the Stablemaster's screen (client)
-- Put this LocalScript in StarterPlayerScripts, named "StableClient".
-- Opens from the Stablemaster's prompt. Left: the horse for sale (or one of
-- yours), turning in a preview, with its stats, traits and price; reroll or
-- buy. Right: your stable; pick the horse G calls, inspect, rename or sell.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local H = require(ReplicatedStorage:WaitForChild("HorseData"))
local RideStyles = require(ReplicatedStorage:WaitForChild("RideStyles"))
local Saddles = require(ReplicatedStorage:WaitForChild("SaddleData"))
local Look = require(ReplicatedStorage:WaitForChild("HorseLook"))
local template = ReplicatedStorage:WaitForChild("HorseModel")
local fn = ReplicatedStorage:WaitForChild("StableRemote")
local ev = ReplicatedStorage:WaitForChild("StableEvent")
local C = UI.Color

local RARITY = {
	common = { name = "Common", color = UI.Rarity.common.color },
	-- one scale for everything graded: the item grades' words and colours
	uncommon = { name = "Fine", color = UI.Rarity.uncommon.color },
	rare = { name = "Superior", color = UI.Rarity.rare.color },
	legendary = { name = "Masterwork", color = UI.Rarity.legendary.color },
	unique = { name = "Iconic", color = UI.Rarity.unique.color },
}

local state -- from the server
local shown -- { kind = "offer" | "owned", id = }
local isOpen = false

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumStable", 40)
gui.Enabled = false

local dim = UI.new("TextButton", {
	Name = "Dim", AutoButtonColor = false, Text = "", Modal = true,
	BackgroundColor3 = C.Bg, BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1), Parent = root,
})

local panel = UI.panel({
	Name = "Stable", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(1180, 700), Parent = root,
})
local panelScale = UI.new("UIScale", { Parent = panel })
UI.padding(panel, 22, 26)

-- header
local header = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), Parent = panel })
UI.text("Title", "Stables", { Size = UDim2.new(0.5, 0, 0, 44), Parent = header })
UI.text("Caption", "Maren Holt, Stablemaster of Hearthholm", { Position = UDim2.fromOffset(2, 42), Size = UDim2.new(0.6, 0, 0, 16), Parent = header })
local marksLabel = UI.text("Subheading", "", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 6), Size = UDim2.fromOffset(300, 30),
	TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Ink, Parent = header,
})
UI.text("Caption", "Silver Marks", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 36), Size = UDim2.fromOffset(300, 16),
	TextXAlignment = Enum.TextXAlignment.Right, Parent = header,
})
local closeBtn = UI.button("X", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.fromOffset(34, 34), Parent = header })
UI.divider({ Position = UDim2.fromOffset(0, 62), Parent = panel }, { align = "left" })

-- left: the horse card
local left = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 80), Size = UDim2.new(0, 700, 1, -80), Parent = panel })

local viewBox = UI.new("Frame", {
	BackgroundColor3 = C.Black, BackgroundTransparency = 0.2, BorderSizePixel = 0,
	Size = UDim2.new(0, 330, 0, 330), Parent = left,
})
UI.corner(viewBox)
local viewStroke = UI.stroke(viewBox, C.Line)
local vp = UI.new("ViewportFrame", {
	BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(150, 140, 125),
	LightColor = Color3.fromRGB(255, 240, 220), LightDirection = Vector3.new(-0.6, -1, -0.4), Parent = viewBox,
})
local vpCam = Instance.new("Camera")
vpCam.FieldOfView = 34
vpCam.Parent = vp
vp.CurrentCamera = vpCam
local world = Instance.new("WorldModel")
world.Parent = vp
local flash = UI.new("Frame", { BackgroundColor3 = C.Ink, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = viewBox })
UI.corner(flash)
local reveal = UI.text("Title", "", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 50),
	TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 5, Parent = viewBox,
})
local modeTag = UI.text("Caption", "For sale", { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 16), ZIndex = 3, Parent = viewBox })

-- details to the right of the preview
local info = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(350, 0), Size = UDim2.new(1, -350, 0, 330), Parent = left })
UI.list(info, 4)
local nameLabel = UI.text("Heading", "", { LayoutOrder = 1, TextSize = 32, Size = UDim2.new(1, 0, 0, 38), Parent = info })
local rarityLabel = UI.text("Label", "", { LayoutOrder = 2, Parent = info })
local breedLabel = UI.text("Small", "", { LayoutOrder = 3, TextColor3 = C.Ink, Parent = info })
local coatLabel = UI.text("Small", "", { LayoutOrder = 4, TextColor3 = C.Muted, TextWrapped = true, Size = UDim2.new(1, 0, 0, 34), TextYAlignment = Enum.TextYAlignment.Top, Parent = info })
UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 4), Parent = info })

local statRows = {}
for i, k in ipairs(H.StatOrder) do
	local row = UI.new("Frame", { BackgroundTransparency = 1, LayoutOrder = 10 + i, Size = UDim2.new(1, 0, 0, 26), Parent = info })
	UI.text("Label", k, { Size = UDim2.new(0, 120, 1, 0), TextColor3 = C.Ink, Parent = row })
	local bar = UI.bar(C.InkSoft, 10, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 124, 0.5, 0), Size = UDim2.new(1, -180, 0, 10), Parent = row })
	local grade = UI.text("Number", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 46, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 18, Parent = row })
	local hit = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), Parent = row })
	statRows[k] = { bar = bar, grade = grade, hit = hit }
end
local derivedLabel = UI.text("Caption", "", { LayoutOrder = 20, TextWrapped = true, Size = UDim2.new(1, 0, 0, 32), TextYAlignment = Enum.TextYAlignment.Top, Parent = info })

-- traits
local traitBox = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 346), Size = UDim2.new(1, 0, 0, 96), Parent = left })
UI.text("Label", "Traits", { Size = UDim2.new(1, 0, 0, 18), Parent = traitBox })
local traitList = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 1, -24), Parent = traitBox })
local traitLayout = UI.new("UIGridLayout", { CellSize = UDim2.fromOffset(225, 32), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = traitList })
local descLabel = UI.text("Small", "", { Position = UDim2.fromOffset(0, 452), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, TextColor3 = C.Muted, TextYAlignment = Enum.TextYAlignment.Top, Font = nil, FontFace = UI.Font.BodyItalic, Parent = left })

-- actions
local actions = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 92), Parent = left })
local priceLabel = UI.text("Subheading", "", { Size = UDim2.new(0.5, 0, 0, 28), Parent = actions })
local pityLabel = UI.text("Caption", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.6, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Right, Parent = actions })
local btnRow = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 44), Parent = actions })
UI.list(btnRow, 10, Enum.FillDirection.Horizontal)
local btnA, btnALabel = UI.button("Reroll", nil, { LayoutOrder = 1, Size = UDim2.fromOffset(210, 44), Parent = btnRow })
local btnB, btnBLabel = UI.button("Buy", nil, { LayoutOrder = 2, Size = UDim2.fromOffset(210, 44), Parent = btnRow }, "primary")
local btnC, btnCLabel = UI.button("Back", nil, { LayoutOrder = 3, Size = UDim2.fromOffset(150, 44), Parent = btnRow })

-- right: your stable
local right = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 80), Size = UDim2.new(0, 400, 1, -80), Parent = panel })
local stableTitle = UI.text("Label", "Your stable", { Size = UDim2.new(1, 0, 0, 18), Parent = right })
local cards = UI.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 3 * 106), Parent = right })
UI.list(cards, 10)
local oddsLabel = UI.text("Caption", "", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 28), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Bottom, Parent = right })
local noticeLabel = UI.text("Small", "", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 26), TextWrapped = true, TextColor3 = C.Accent2, TextYAlignment = Enum.TextYAlignment.Bottom, Parent = right })

-- riding style: how you sit a horse, rolled like a horse and kept once found
local styleBox = UI.panel({ Position = UDim2.fromOffset(0, 356), Size = UDim2.new(1, 0, 0, 104), Parent = right }, { raised = true })
UI.padding(styleBox, 10, 14)
UI.text("Caption", "RIDING STYLE", { Size = UDim2.new(1, -80, 0, 16), Parent = styleBox })
local styleName = UI.text("Subheading", "", { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, -80, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = styleBox })
local styleInfo = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = styleBox })
local stylePrev = UI.button("<", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -38, 0, 10), Size = UDim2.fromOffset(32, 32), Parent = styleBox })
local styleNext = UI.button(">", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 10), Size = UDim2.fromOffset(32, 32), Parent = styleBox })
local styleRoll, styleRollLabel = UI.button("Roll style", nil, { Position = UDim2.fromOffset(0, 62), Size = UDim2.fromOffset(176, 30), Parent = styleBox })
local styleCount = UI.text("Caption", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 62), Size = UDim2.fromOffset(180, 30), TextXAlignment = Enum.TextXAlignment.Right, Parent = styleBox })
local styleHit = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.new(1, -80, 0, 58), Parent = styleBox })

-- saddle: found by rolling, kept once found, worn on any horse that is not an Iconic
local saddleBox = UI.panel({ Position = UDim2.fromOffset(0, 464), Size = UDim2.new(1, 0, 0, 100), Parent = right }, { raised = true })
UI.padding(saddleBox, 10, 14)
UI.text("Caption", "SADDLE", { Size = UDim2.new(1, -80, 0, 16), Parent = saddleBox })
local saddleName = UI.text("Subheading", "", { Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, -80, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = saddleBox })
local saddleInfo = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = saddleBox })
local saddlePrev = UI.button("<", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -38, 0, 10), Size = UDim2.fromOffset(32, 32), Parent = saddleBox })
local saddleNext = UI.button(">", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 10), Size = UDim2.fromOffset(32, 32), Parent = saddleBox })
local saddleRoll, saddleRollLabel = UI.button("Roll saddle", nil, { Position = UDim2.fromOffset(0, 62), Size = UDim2.fromOffset(176, 30), Parent = saddleBox })
local saddleCount = UI.text("Caption", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 62), Size = UDim2.fromOffset(180, 30), TextXAlignment = Enum.TextXAlignment.Right, Parent = saddleBox })

do
	local parts = {}
	for _, k in ipairs(H.RarityOrder) do
		table.insert(parts, ('<font color="#%s">%s %s%%</font>'):format(RARITY[k].color:ToHex(), RARITY[k].name, tostring(H.Rarity[k].odds)))
	end
	oddsLabel.Text = string.upper("Odds per roll:  ") .. table.concat(parts, "   ")
end


---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local noticeToken = 0
local function notice(text, color)
	noticeToken += 1
	local t = noticeToken
	noticeLabel.Text = text or ""
	noticeLabel.TextColor3 = color or C.InkSoft
	noticeLabel.TextTransparency = 0
	task.delay(5, function()
		if noticeToken == t then UI.tween(noticeLabel, UI.Motion.Slow, { TextTransparency = 1 }) end
	end)
end

local function fmt(n)
	local s = tostring(math.floor(n))
	while true do
		local k
		s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return s
end

local function findOwned(id)
	for _, h in ipairs(state and state.horses or {}) do
		if h.id == id then return h end
	end
end

local function shownHorse()
	if not state then return nil end
	if shown and shown.kind == "owned" then
		local h = findOwned(shown.id)
		if h then return h, "owned" end
	end
	return state.offer, "offer"
end

-- preview model
local previewModel, previewKey
local function setPreview(h)
	local key = h and h.id
	if key == previewKey then return end
	previewKey = key
	if previewModel then previewModel:Destroy() previewModel = nil end
	if not h then return end
	local m = template:Clone()
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ProximityPrompt") then d:Destroy() end
	end
	Look.apply(m, h.look, h.breed)
	m:PivotTo(CFrame.new(0, 3.8 * (m:GetAttribute("Scale") or 1), 0))
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = true end
	end
	m.Parent = world
	previewModel = m
end
local spin = 0
RunService.RenderStepped:Connect(function(dt)
	if not isOpen then return end
	spin += dt * 0.35
	local k = Look.Size or 1
	local target = Vector3.new(0, 3.3 * k, 0)
	local dist = 15.5 * k
	vpCam.CFrame = CFrame.lookAt(target + Vector3.new(math.sin(spin) * dist, 2.2 * k, math.cos(spin) * dist), target)
end)

-- a trait chip with its description on hover
local function traitChip(id, order)
	local T = H.Traits[id]
	if not T then return end
	-- a quirk is trouble; everything else is ink. Gold is not spent on a trait.
	local color = (T.quirk and C.Alarm) or C.Ink
	local chip = UI.new("TextButton", {
		AutoButtonColor = false, LayoutOrder = order, Text = "", BackgroundColor3 = C.Panel2, BackgroundTransparency = 0.2, BorderSizePixel = 0,
		Parent = traitList,
	})
	UI.corner(chip, 2)
	UI.stroke(chip, (T.golden or T.signature) and C.WineSoft or C.Rule)
	UI.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(3, 9), BackgroundColor3 = color, BorderSizePixel = 0, Parent = chip })
	UI.text("Label", T.name, { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -28, 1, 0), TextColor3 = color, TextTruncate = Enum.TextTruncate.AtEnd, Parent = chip })
	chip.MouseEnter:Connect(function()
		UI.showTooltip({
			title = T.name, titleColor = color,
			caption = T.signature and "Signature trait" or (T.golden and "Legendary trait" or (T.quirk and "Fault" or "Trait")),
			body = T.desc,
		})
	end)
	chip.MouseLeave:Connect(function() UI.hideTooltip() end)
	return chip
end

local function derivedText(h)
	local s = H.derive(h)
	return ("Canter %.0f  ·  Gallop %.0f  ·  Gallop for %.0fs  ·  Full speed in %.1fs  ·  %d health"):format(s.canter, s.gallop, s.staminaSecs, s.accelTime, s.vitality)
end

---------------------------------------------------------------------------
-- Render
---------------------------------------------------------------------------
local cardEntries = {}
local sellArmed -- id armed for a second click
local renameBox

local function render()
	if not state then return end
	marksLabel.Text = fmt(state.marks)
	local h, kind = shownHorse()
	if not h then return end
	local R = RARITY[h.rarity] or RARITY.common
	setPreview(h)
	modeTag.Text = string.upper(kind == "offer" and "For sale" or (h.id == state.active and "Yours  ·  called with G" or "Yours"))
	nameLabel.Text = h.name
	nameLabel.TextColor3 = R.color
	rarityLabel.Text = string.upper(R.name .. (h.iconic and "  ·  one of a kind" or ""))
	rarityLabel.TextColor3 = R.color
	viewStroke.Color = (h.rarity == "legendary" or h.rarity == "unique") and R.color or C.Line
	local B = H.Breeds[h.breed]
	breedLabel.Text = B.name .. ("  ·  size %d%%"):format(math.floor((h.look.scale or 1) * 100 + 0.5))
	coatLabel.Text = h.iconic and H.describeLook(h.look):gsub("^Rare coat", "Its own coat") or H.describeLook(h.look)
	for _, k in ipairs(H.StatOrder) do
		local r = h.stats[k]
		statRows[k].bar.set(r / 1.15)
		statRows[k].bar.fill.BackgroundColor3 = r >= 0.8 and C.Ink or C.InkSoft
		statRows[k].grade.Text = H.grade(r)
		statRows[k].grade.TextColor3 = r >= 0.8 and C.Ink or C.InkSoft
	end
	derivedLabel.Text = derivedText(h)
	for _, c in ipairs(traitList:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	if #h.traits == 0 then
		UI.text("Small", "None", { TextColor3 = C.Muted, Parent = traitList })
	end
	for i, id in ipairs(h.traits) do traitChip(id, i) end
	descLabel.Text = h.iconic and H.Iconic[h.iconic].desc or B.desc

	if kind == "offer" then
		priceLabel.Text = fmt(h.price) .. " Marks"
		pityLabel.Text = ("A legendary or iconic horse is certain within %d rolls"):format(state.pityLeft)
		btnALabel.Text = ("REROLL  ·  %d"):format(H.RollCost)
		btnBLabel.Text = #state.horses >= H.MaxHorses and "STABLE FULL" or "BUY"
		btnC.Visible = false
	else
		local refund = math.max(25, math.floor(h.price * 0.4 / 5 + 0.5) * 5)
		priceLabel.Text = ("Sells for %s Marks"):format(fmt(refund))
		pityLabel.Text = ""
		btnALabel.Text = h.id == state.active and "CALLED WITH G" or "RIDE THIS ONE"
		btnBLabel.Text = sellArmed == h.id and "CONFIRM SELL" or "SELL"
		btnC.Visible = true
	end

	-- riding style
	local st = RideStyles.get(state.style)
	local SR = RARITY[st.rarity] or RARITY.common
	styleName.Text = st.name
	styleName.TextColor3 = SR.color
	styleInfo.Text = SR.name .. "  ·  after " .. st.inspired
	styleRollLabel.Text = ("ROLL STYLE  ·  %d"):format(RideStyles.RollCost)
	styleCount.Text = ("%d / %d found  ·  sure within %d"):format(#(state.styles or {}), #RideStyles.Order, state.stylePityLeft or RideStyles.Pity)
	local styleStroke = styleBox:FindFirstChildOfClass("UIStroke")
	if styleStroke then styleStroke.Color = (st.rarity == "legendary" or st.rarity == "unique") and SR.color or C.Line end

	-- saddle
	local sd = Saddles.get(state.saddle)
	local SDR = sd and (RARITY[sd.rarity] or RARITY.common)
	saddleName.Text = sd and sd.name or "Plain saddle"
	saddleName.TextColor3 = sd and SDR.color or C.Ink
	saddleInfo.Text = sd and (SDR.name .. "  ·  after " .. sd.after) or "The stable's own tack"
	saddleRollLabel.Text = ("ROLL SADDLE  ·  %d"):format(Saddles.RollCost)
	saddleCount.Text = ("%d / %d found  ·  sure within %d"):format(#(state.saddles or {}), #Saddles.Order, state.saddlePityLeft or Saddles.Pity)
	local saddleStroke = saddleBox:FindFirstChildOfClass("UIStroke")
	if saddleStroke then saddleStroke.Color = (sd and (sd.rarity == "legendary" or sd.rarity == "unique")) and SDR.color or C.Line end

	-- stable cards
	stableTitle.Text = ("YOUR STABLE  ·  %d / %d"):format(#state.horses, H.MaxHorses)
	for _, e in ipairs(cardEntries) do e:Destroy() end
	cardEntries = {}
	for i = 1, H.MaxHorses do
		local o = state.horses[i]
		local card = UI.panel({ LayoutOrder = i, Size = UDim2.new(1, 0, 0, 96), Parent = cards }, { raised = true, ornament = o ~= nil and o.id == state.active })
		table.insert(cardEntries, card)
		if not o then
			UI.text("Small", "Empty stall", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Muted, Parent = card })
			card.BackgroundTransparency = 0.6
		else
			local OR = RARITY[o.rarity] or RARITY.common
			UI.padding(card, 10, 14)
			UI.text("Subheading", o.name, { Size = UDim2.new(1, -90, 0, 26), TextColor3 = OR.color, Parent = card })
			UI.text("Caption", OR.name .. "  ·  " .. H.Breeds[o.breed].name, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 16), Parent = card })
			local grades = {}
			for _, k in ipairs(H.StatOrder) do table.insert(grades, k:sub(1, 3):upper() .. " " .. H.grade(o.stats[k])) end
			UI.text("Caption", table.concat(grades, "   "), { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 16), TextColor3 = C.Ink, Parent = card })
			local traitNames = {}
			for _, id in ipairs(o.traits) do table.insert(traitNames, H.Traits[id] and H.Traits[id].name or id) end
			UI.text("Caption", #traitNames > 0 and table.concat(traitNames, ", ") or "No traits", { Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
			if o.id == state.active then
				UI.text("Caption", "Active", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(90, 20), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.Accent, Parent = card })
			end
			local hit = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = card })
			local stroke = card:FindFirstChildOfClass("UIStroke")
			if shown and shown.kind == "owned" and shown.id == o.id and stroke then stroke.Color = C.Accent end
			hit.MouseEnter:Connect(function() if stroke then stroke.Color = C.LineHi end end)
			hit.MouseLeave:Connect(function() if stroke then stroke.Color = (shown and shown.id == o.id) and C.Accent or C.Line end end)
			hit.Activated:Connect(function()
				shown = { kind = "owned", id = o.id }
				sellArmed = nil
				render()
			end)
		end
	end
end

local function playReveal(rarity)
	local R = RARITY[rarity] or RARITY.common
	flash.BackgroundColor3 = R.color
	flash.BackgroundTransparency = (rarity == "legendary" or rarity == "unique") and 0.1 or 0.55
	UI.tween(flash, 0.6, { BackgroundTransparency = 1 })
	if rarity == "legendary" or rarity == "unique" then
		reveal.Text = string.upper(R.name)
		reveal.TextColor3 = R.color
		reveal.TextTransparency = 0
		reveal.TextStrokeTransparency = 0.4
		reveal.Size = UDim2.new(1, 0, 0, 40)
		UI.tween(reveal, 0.35, { Size = UDim2.new(1, 0, 0, 58) }, Enum.EasingStyle.Back)
		task.delay(1.4, function()
			UI.tween(reveal, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end)
	end
end

local function request(action, arg)
	local ok, result = pcall(function() return fn:InvokeServer(action, arg) end)
	if not ok or not result then
		notice("The Stablemaster didn't hear you. Try again.", C.Danger)
		return nil
	end
	if result.state then state = result.state end
	if result.msg and result.msg ~= "" then notice(result.msg, result.ok and C.InkSoft or C.Alarm) end
	return result
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
btnA.Activated:Connect(function()
	local h, kind = shownHorse()
	if not h then return end
	if kind == "offer" then
		local r = request("Reroll")
		if r and r.ok then
			sellArmed = nil
			render()
			playReveal(r.rolled)
		end
	elseif h.id ~= state.active then
		request("SetActive", h.id)
		render()
	end
end)

btnB.Activated:Connect(function()
	local h, kind = shownHorse()
	if not h then return end
	if kind == "offer" then
		local r = request("Buy")
		if r and r.ok and r.bought then
			shown = { kind = "owned", id = r.bought }
			render()
			playReveal(findOwned(r.bought) and findOwned(r.bought).rarity or "common")
		else
			render()
		end
	else
		if sellArmed ~= h.id then
			sellArmed = h.id
			render()
			return
		end
		sellArmed = nil
		local r = request("Sell", h.id)
		if r and r.ok then shown = nil end
		render()
	end
end)

btnC.Activated:Connect(function()
	shown = nil
	sellArmed = nil
	render()
end)

local function ownedStyles()
	local list = {}
	for _, id in ipairs(RideStyles.Order) do
		if state and table.find(state.styles or {}, id) then table.insert(list, id) end
	end
	return list
end
local function stepStyle(dir)
	local list = ownedStyles()
	if #list < 2 then
		notice("Roll to find more riding styles.", C.Muted)
		return
	end
	local i = table.find(list, state.style) or 1
	request("SetStyle", list[(i - 1 + dir) % #list + 1])
	render()
end
stylePrev.Activated:Connect(function() stepStyle(-1) end)
styleNext.Activated:Connect(function() stepStyle(1) end)
styleRoll.Activated:Connect(function()
	local r = request("RollStyle")
	if r and r.ok then
		render()
		playReveal(r.rolled)
	end
end)
local function stepSaddle(dir)
	-- the plain saddle first, then every saddle found, in catalogue order
	local list = { "" }
	for _, id in ipairs(Saddles.Order) do
		if state and table.find(state.saddles or {}, id) then table.insert(list, id) end
	end
	if #list < 2 then
		notice("Roll to find saddles.", C.Muted)
		return
	end
	local i = table.find(list, state.saddle or "") or 1
	request("SetSaddle", list[(i - 1 + dir) % #list + 1])
	render()
end
saddlePrev.Activated:Connect(function() stepSaddle(-1) end)
saddleNext.Activated:Connect(function() stepSaddle(1) end)
saddleRoll.Activated:Connect(function()
	local r = request("RollSaddle")
	if r and r.ok then
		render()
		playReveal(r.rolled)
	end
end)
styleHit.MouseEnter:Connect(function()
	if not state then return end
	local st = RideStyles.get(state.style)
	local SR = RARITY[st.rarity] or RARITY.common
	UI.showTooltip({ title = st.name, titleColor = SR.color, caption = SR.name .. " riding style  ·  after " .. st.inspired, body = st.desc })
end)
styleHit.MouseLeave:Connect(function() UI.hideTooltip() end)

-- rename: double-click the name of one of your horses
local nameEdit = UI.new("TextBox", {
	Visible = false, ClearTextOnFocus = false, BackgroundColor3 = C.Panel2, BorderSizePixel = 0,
	FontFace = UI.Font.Display, TextSize = 30, TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Left,
	Size = UDim2.new(1, 0, 0, 38), Position = UDim2.fromOffset(350, 0), ZIndex = 6, Parent = left,
})
UI.stroke(nameEdit, C.Accent)
local nameHit = UI.new("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.new(1, 0, 1, 0), Parent = nameLabel })
local lastClick = 0
nameHit.Activated:Connect(function()
	local h, kind = shownHorse()
	if kind ~= "owned" or h.iconic then return end
	if os.clock() - lastClick < 0.4 then
		nameEdit.Size = UDim2.new(0, 330, 0, 38)
		nameEdit.Text = h.name
		nameEdit.Visible = true
		nameEdit:CaptureFocus()
	end
	lastClick = os.clock()
end)
nameHit.MouseEnter:Connect(function()
	local h, kind = shownHorse()
	if kind == "owned" and not h.iconic then UI.showTooltip({ title = "Rename", body = "Double-click to give this horse a new name." }) end
end)
nameHit.MouseLeave:Connect(function() UI.hideTooltip() end)
nameEdit.FocusLost:Connect(function(enter)
	nameEdit.Visible = false
	local h, kind = shownHorse()
	if enter and kind == "owned" and nameEdit.Text ~= h.name then
		request("Rename", { id = h.id, name = nameEdit.Text })
		render()
	end
end)

---------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------
local function setOpen(open)
	if open == isOpen then return end
	if open and UI.anyOverlay("Stable") then return end
	isOpen = open
	UI.setOverlay("Stable", open)
	UI.hideTooltip()
	if open then
		shown = nil
		sellArmed = nil
		gui.Enabled = true
		local r = request("Get")
		if r then render() end
	else
		gui.Enabled = false
	end
end
_G.ElysiumStableOpen = setOpen

closeBtn.Activated:Connect(function() setOpen(false) end)
dim.Activated:Connect(function() setOpen(false) end)
UserInputService.InputBegan:Connect(function(input)
	if isOpen and input.KeyCode == Enum.KeyCode.Escape then setOpen(false) end
end)

ev.OnClientEvent:Connect(function(event, arg)
	if event == "Open" then
		setOpen(true)
	elseif event == "Close" then
		setOpen(false)
	elseif event == "Notice" then
		if isOpen then notice(arg, C.Muted) end
		-- out in the world, show it above the hotbar
		local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
		local t = pg:FindFirstChild("ElysiumStableToast")
		if not t then
			local r2, g2 = UI.screen("ElysiumStableToast", 30)
			g2.Name = "ElysiumStableToast"
			UI.text("Body", "", {
				Name = "Toast", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150),
				Size = UDim2.fromOffset(800, 24), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.5, Parent = r2,
			})
			t = g2
		end
		local label = t:FindFirstChild("Toast", true)
		label.Text = arg
		label.TextTransparency = 0
		label.TextStrokeTransparency = 0.5
		local token = os.clock()
		label:SetAttribute("T", token)
		task.delay(3.5, function()
			if label:GetAttribute("T") == token then UI.tween(label, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
		end)
	end
end)
]==========])
put("StarterPlayer.StarterPlayerScripts.MountClient", "LocalScript", 245266196, [==========[
-- Elysium: Ringbearers - horse mount (client)
-- Steers the horse you ride (it is simulated on your machine, by the stats the
-- server put on it) and animates every horse near the camera:
--   HorseGait  legs, body, head, ears and idle habits, blended by speed
--   HorseHair  mane, tail and forelock springs
--   HorseFX    hoofprints, footsteps and the iconic horses' effects
-- Riding has momentum: the horse builds speed by its acceleration, eases off
-- by its braking, slides to a halt when let go at speed, can't spin round at a
-- gallop, and loses turn rate as it speeds up (TurnFalloff). G calls the
-- horse, Left Ctrl toggles the gallop, F dashes, Space jumps, X gets off.
-- It reads the ground ahead and rises over slopes and bumps instead of
-- running into them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("MountRemote")
local stableEvent = ReplicatedStorage:WaitForChild("StableEvent")
local controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
local Gait = require(ReplicatedStorage:WaitForChild("HorseGait"))
local Hair = require(ReplicatedStorage:WaitForChild("HorseHair"))
local FX = require(ReplicatedStorage:WaitForChild("HorseFX"))
local H = require(ReplicatedStorage:WaitForChild("HorseData"))
local MOM = H.Momentum

local CANTER, GALLOP = 26, 44
local CONFIG = {
	reverseAngle = 120,   -- asking to go back the way it came, past this angle, brakes first
	reverseBelow = 8,     -- ...until it is slower than this (studs/s)
	pushOff = 12,         -- studs/s it steps off at from a standstill
	accelScale = 5,       -- AccelTime x this = seconds from a walk to full gallop
	stopBelow = 15,       -- under this speed (a trot) it stops within a step or two...
	stopDecel = 70,       -- ...at this many studs/s^2
	backKey = Enum.KeyCode.C,  -- held at a standstill: rein-back (proposed key)
	backSpeed = 3.5,      -- studs/s stepping back (proposed)
	grip = true,          -- planted: velocity follows the heading exactly, no sideways drift
	-- terrain: look ahead and climb before the body meets the slope
	lookAhead = 0.14,     -- seconds of travel to look ahead (at least lookMin studs)
	lookMin = 2,
	climbMax = 1.3,       -- fastest climb, as a share of ground speed
	-- jumping
	jumpHeight = 7.5,     -- studs (clears a fence with a rider)
	jumpCooldown = 0.9,
	jumpStamina = 0.05,
	takeoff = 0.12,       -- seconds of crouch before it leaves the ground
	-- wind when galloping
	windFrom = 0.55,      -- share of the way from canter to gallop speed where the wind starts
	windRate = 60,        -- streaks per second at full speed
	fovBoost = 7,         -- extra field of view at full gallop
}
local TESTING = RunService:IsStudio()
local galloping = false
local wantDash = false
local wantJump = false

-- Space jumps and X gets off while mounted (bound only while riding)
local mounted = false
local function onRideKey(name, state)
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
	if name == "HorseJump" then wantJump = true
	elseif name == "HorseDismount" then
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.Sit = false hum.Jump = true end
	end
	return Enum.ContextActionResult.Sink
end
local function setMounted(on)
	if on == mounted then return end
	mounted = on
	if on then
		ContextActionService:BindActionAtPriority("HorseJump", onRideKey, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
		ContextActionService:BindActionAtPriority("HorseDismount", onRideKey, false, 3000, Enum.KeyCode.X, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction("HorseJump")
		ContextActionService:UnbindAction("HorseDismount")
	end
end

-- ground probe
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundAt(pos, horse, depth)
	local skip = { horse }
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then table.insert(skip, pl.Character) end
	end
	groundParams.FilterDescendantsInstances = skip
	return workspace:Raycast(pos, Vector3.new(0, -depth, 0), groundParams)
end

-- wind streaks rushing past the camera at a gallop (local rider only)
local windPart = Instance.new("Part")
windPart.Name = "RideWind"
windPart.Anchored, windPart.CanCollide, windPart.CanQuery, windPart.CanTouch = true, false, false, false
windPart.Transparency = 1
windPart.Size = Vector3.new(26, 14, 1)
local wind = Instance.new("ParticleEmitter")
wind.Texture = "rbxasset://textures/particles/smoke_main.dds"
wind.Color = ColorSequence.new(Color3.fromRGB(235, 240, 245))
wind.LightEmission = 0.4
wind.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) })
wind.Size = NumberSequence.new(0.1)
wind.Squash = NumberSequence.new(2.6)
wind.Orientation = Enum.ParticleOrientation.VelocityParallel
wind.Lifetime = NumberRange.new(0.35, 0.6)
wind.Speed = NumberRange.new(24, 34)
wind.EmissionDirection = Enum.NormalId.Back
wind.Shape = Enum.ParticleEmitterShape.Box
wind.Rate = 0
wind.Parent = windPart
local fovSet, fovBase = nil, nil

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.G then
		remote:FireServer("Summon")
	elseif input.KeyCode == Enum.KeyCode.LeftControl or input.KeyCode == Enum.KeyCode.ButtonL3 then
		galloping = not galloping
	elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR3 then
		wantDash = true
	end
end)

Gait.Footfall:Connect(FX.footfall)
stableEvent.OnClientEvent:Connect(function(kind, a)
	if kind == "Hush" and typeof(a) == "Vector3" then FX.hush(a) end
end)

CollectionService:GetInstanceRemovedSignal("ElysiumHorse"):Connect(function(h)
	Gait.forget(h)
	Hair.forget(h)
end)

local function ridden()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat:GetAttribute("MountSeat") then
		return seat.Parent, seat.Parent:FindFirstChildOfClass("Humanoid")
	end
end

---------------------------------------------------------------------------
-- the riding bar
---------------------------------------------------------------------------
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local rideRoot, rideGui = UI.screen("ElysiumRide", 6)
rideGui.Enabled = false
local rideBox = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -128), Size = UDim2.fromOffset(300, 58), Parent = rideRoot })
local rideName = UI.text("Label", "", { Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Ink, Parent = rideBox })
local staminaBar = UI.bar(UI.Color.Stamina, 7, { Position = UDim2.fromOffset(0, 22), Parent = rideBox })
local healthBar = UI.bar(UI.Color.Health, 5, { Position = UDim2.fromOffset(0, 34), Parent = rideBox })
local dashBar = UI.bar(UI.Color.Ink, 3, { Position = UDim2.fromOffset(0, 44), Parent = rideBox })

local ride = {}
local function flat(v)
	v = Vector3.new(v.X, 0, v.Z)
	return v.Magnitude > 1e-3 and v.Unit or Vector3.new(0, 0, -1)
end

local function steer(dt)
	local horse, hh = ridden()
	setMounted(horse ~= nil and hh ~= nil)
	if not (horse and hh) then
		galloping = false
		wantDash = false
		wantJump = false
		wind.Rate = 0
		local cam = workspace.CurrentCamera
		if fovSet and math.abs(cam.FieldOfView - fovSet) < 0.5 then cam.FieldOfView = fovBase end
		fovSet = nil
		rideGui.Enabled = false
		ride.on = false
		if ride.horse and not ride.horse.Parent then ride = {} end
		if ride.horse then ride.stamina = math.min(1, (ride.stamina or 1) + dt / 8) end
		return
	end
	local hroot = horse:FindFirstChild("HumanoidRootPart")
	local cs = horse:GetAttribute("CanterSpeed") or CANTER
	local gs = horse:GetAttribute("GallopSpeed") or GALLOP
	local accel = horse:GetAttribute("AccelTime") or 0.8
	local turn = horse:GetAttribute("TurnRate") or 260
	local falloff = horse:GetAttribute("TurnFalloff") or MOM.turnFalloff
	local brake = horse:GetAttribute("BrakeDecel") or MOM.brake
	local stamSecs = horse:GetAttribute("StaminaSecs") or 12
	local regenSecs = horse:GetAttribute("RegenSecs") or 10
	if ride.horse ~= horse or not ride.on then
		local keep = ride.horse == horse
		ride = { horse = horse, on = true, speed = keep and ride.speed or 0, stamina = keep and ride.stamina or 1, winded = keep and ride.winded or false,
			facing = flat(hroot.CFrame.LookVector), dir = flat(hroot.CFrame.LookVector) }
		rideName.Text = string.upper(horse:GetAttribute("HorseName") or "Horse")
	end
	rideGui.Enabled = true

	local cam = workspace.CurrentCamera
	local mv = controls:GetMoveVector()
	-- Studio test hook: a "TestMove" Vector3 attribute on the player stands in for the stick
	if TESTING then
		local t = player:GetAttribute("TestMove")
		if typeof(t) == "Vector3" then mv = t end
		if player:GetAttribute("TestGallop") ~= nil then galloping = player:GetAttribute("TestGallop") end
		if player:GetAttribute("TestDash") then player:SetAttribute("TestDash", nil) wantDash = true end
		if player:GetAttribute("TestJump") then player:SetAttribute("TestJump", nil) wantJump = true end
	end
	local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
	local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
	local dir = (look.Magnitude > 0 and look.Unit or Vector3.zero) * -mv.Z + (right.Magnitude > 0 and right.Unit or Vector3.zero) * mv.X
	if dir.Magnitude > 1 then dir = dir.Unit end
	local moving = dir.Magnitude > 0.05

	-- dash: asked of the server, which keeps the cooldown
	if wantDash then
		wantDash = false
		if moving and not ride.winded then remote:FireServer("Dash") end
	end
	local now = workspace:GetServerTimeNow()
	local dashing = now < (horse:GetAttribute("DashUntil") or 0)
	local ready = horse:GetAttribute("DashReadyAt") or 0
	local cd = horse:GetAttribute("DashCooldown") or MOM.dashCooldown
	dashBar.set(math.clamp(1 - (ready - now) / cd, 0, 1))
	if dashing and not ride.dashed then
		ride.dashed = true
		ride.stamina -= MOM.dashStamina
	elseif not dashing then
		ride.dashed = false
	end

	-- stamina
	local wantGallop = galloping and moving and not ride.winded
	if (wantGallop and ride.speed > cs + 1) or dashing then
		ride.stamina -= dt / stamSecs
	else
		ride.stamina += dt / regenSecs
	end
	ride.stamina = math.clamp(ride.stamina, 0, 1)
	if ride.stamina <= 0 and not ride.winded then
		ride.winded = true
		galloping = false
	elseif ride.winded and ride.stamina >= 0.33 then
		ride.winded = false
	end
	horse:SetAttribute("Winded", ride.winded or ride.stamina < 0.15)
	staminaBar.set(ride.stamina)
	staminaBar.fill.BackgroundColor3 = ride.winded and UI.Color.Alarm or UI.Color.Stamina
	healthBar.set(hh.MaxHealth > 0 and hh.Health / hh.MaxHealth or 0)

	-- where the rider asks to go, and how far that is from where it's heading
	local want = moving and dir.Unit or ride.facing
	local f = ride.facing
	local ang = math.atan2(f:Cross(want).Y, f:Dot(want))
	local reversing = moving and math.abs(math.deg(ang)) > CONFIG.reverseAngle and ride.speed > CONFIG.reverseBelow

	-- speed with momentum
	local top = (wantGallop and gs or cs) * (dashing and MOM.dashBoost or 1)
	local target = (moving and not reversing) and top or 0
	local halting = false
	if target > ride.speed then
		if ride.speed < CONFIG.pushOff then ride.speed = math.min(target, CONFIG.pushOff) end
		-- strong off the mark, easing as it nears top speed
		local a = gs / (accel * CONFIG.accelScale) * (1 - 0.55 * (ride.speed / math.max(top, 1)) ^ 2) * (dashing and 3 or 1)
		ride.speed = math.min(target, ride.speed + a * dt)
	else
		-- let go at speed: weight back, a sliding halt
		-- only a real gallop ends in a sliding halt
		halting = (not moving or reversing) and ride.speed > (cs + gs) / 2
		local b = brake * (halting and MOM.haltBrake or 1)
		if target > 0 then b *= 0.6 end -- just easing to a slower gait
		if ride.speed < CONFIG.stopBelow and target == 0 then b = math.max(b, CONFIG.stopDecel) end
		ride.speed = math.max(target, ride.speed - b * dt)
	end
	horse:SetAttribute("Halting", halting)

	-- turning: at its own rate, less and less of it as speed builds
	local frac = math.clamp(ride.speed / math.max(gs, 1), 0, 1)
	local rate = math.rad(turn) * (1 - falloff * frac ^ 1.5)
	if TESTING then horse:SetAttribute("RideSpeed", ride.speed) horse:SetAttribute("RideTurn", math.deg(rate)) end
	if moving and not reversing then
		local step = rate * dt
		ride.facing = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(ang, -step, step)):VectorToWorldSpace(f)
	elseif reversing then
		-- still turning a little while it brakes
		local step = rate * 0.4 * dt
		ride.facing = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(ang, -step, step)):VectorToWorldSpace(f)
	end
	local ws = ride.speed
	if hh:GetState() == Enum.HumanoidStateType.Swimming and not horse:GetAttribute("Swimmer") then ws *= 0.55 end

	-- standing on something?
	local hip = hh.HipHeight + hroot.Size.Y / 2
	local here = groundAt(hroot.Position, horse, hip + 1.2)
	local onGround = here ~= nil
	-- jump: a short crouch, then up
	local clock = os.clock()
	if wantJump then
		wantJump = false
		if onGround and not ride.jumpAt and clock >= (ride.jumpReady or 0) and not ride.winded and hh:GetState() ~= Enum.HumanoidStateType.Swimming then
			ride.jumpAt = clock + CONFIG.takeoff
			ride.jumpReady = clock + CONFIG.jumpCooldown
			horse:SetAttribute("JumpCue", clock)
			ride.stamina = math.max(0, ride.stamina - CONFIG.jumpStamina)
		end
	end
	local launched = false
	if ride.jumpAt and clock >= ride.jumpAt then
		ride.jumpAt = nil
		launched = true
		local size = horse:GetAttribute("Size") or 1
		local vUp = math.sqrt(2 * workspace.Gravity * (horse:GetAttribute("JumpHeight") or CONFIG.jumpHeight) * math.sqrt(size))
		hh:ChangeState(Enum.HumanoidStateType.Jumping)
		local v = hroot.AssemblyLinearVelocity
		hroot.AssemblyLinearVelocity = Vector3.new(v.X, vUp, v.Z)
	end
	ride.airborne = not onGround
	if ws > 0.3 then
		hh.WalkSpeed = ws
		hh:Move(ride.facing, false)
		if CONFIG.grip then
			-- the body points where it goes and the ground carries it there: no skating sideways
			hh.AutoRotate = false
			local v = hroot.AssemblyLinearVelocity
			local vy = v.Y
			-- the ground ahead: rise over slopes and bumps before the body meets them
			if onGround and not launched then
				local look = math.max(CONFIG.lookMin, ws * CONFIG.lookAhead)
				local ahead = groundAt(hroot.Position + ride.facing * look + Vector3.new(0, hip, 0), horse, hip * 2 + 4)
				if ahead then
					local rise = ahead.Position.Y - here.Position.Y
					local slope = math.deg(math.atan2(rise, look))
					if rise > 0.05 and slope <= hh.MaxSlopeAngle then
						local want = (ahead.Position.Y + hip - hroot.Position.Y) / (look / math.max(ws, 1))
						vy = math.max(vy, math.min(want, ws * CONFIG.climbMax))
					end
				end
			end
			hroot.AssemblyLinearVelocity = Vector3.new(ride.facing.X * ws, vy, ride.facing.Z * ws)
			hroot.CFrame = CFrame.lookAt(hroot.Position, hroot.Position + ride.facing)
		end
	else
		ride.speed = 0
		-- rein-back: from a standstill, hold the key and it steps straight back, still facing forward
		local backKey = UserInputService:IsKeyDown(CONFIG.backKey) and not UserInputService:GetFocusedTextBox()
		if TESTING and player:GetAttribute("TestBack") then backKey = true end
		local backing = backKey and not moving and onGround and not launched and hh:GetState() ~= Enum.HumanoidStateType.Swimming
		if backing then
			hh.AutoRotate = false
			hh.WalkSpeed = CONFIG.backSpeed
			hh:Move(-ride.facing, false)
			local v = hroot.AssemblyLinearVelocity
			hroot.AssemblyLinearVelocity = Vector3.new(-ride.facing.X * CONFIG.backSpeed, v.Y, -ride.facing.Z * CONFIG.backSpeed)
			hroot.AssemblyAngularVelocity = Vector3.zero
			hroot.CFrame = CFrame.lookAt(hroot.Position, hroot.Position + ride.facing)
		else
			hh:Move(Vector3.zero, false)
		end
		if CONFIG.grip and not launched and not backing then
			local v = hroot.AssemblyLinearVelocity
			hroot.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
			hroot.AssemblyAngularVelocity = Vector3.zero
		end
		if not moving then ride.facing = flat(hroot.CFrame.LookVector) end
		-- turning on the spot when asked from a standstill
		if moving then
			local step = math.rad(turn) * 0.5 * dt
			ride.facing = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(ang, -step, step)):VectorToWorldSpace(f)
			hroot.CFrame = CFrame.lookAt(hroot.Position, hroot.Position + ride.facing)
		end
	end

	-- wind at a gallop: streaks rushing past and a slightly wider view
	local cam2 = workspace.CurrentCamera
	local g = math.clamp((ride.speed - cs) / math.max(gs - cs, 1), 0, 1)
	local k = math.min(1, math.clamp((g - CONFIG.windFrom) / (1 - CONFIG.windFrom), 0, 1) + (dashing and 0.5 or 0))
	windPart.Parent = k > 0 and cam2 or nil
	if k > 0 then
		windPart.CFrame = CFrame.lookAt(cam2.CFrame.Position + ride.facing * 16, cam2.CFrame.Position + ride.facing * 32)
		wind.Speed = NumberRange.new(ride.speed * 0.5, ride.speed * 0.7)
	end
	wind.Rate = CONFIG.windRate * k
	-- only nudge the field of view if nothing else has changed it since we last did
	if not fovSet or math.abs(cam2.FieldOfView - fovSet) > 0.5 then fovBase = cam2.FieldOfView end
	local fovWant = fovBase + CONFIG.fovBoost * k
	cam2.FieldOfView += (fovWant - cam2.FieldOfView) * (1 - math.exp(-3 * dt))
	fovSet = cam2.FieldOfView
end

RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(steer, dt)
	if not ok and TESTING and player:GetAttribute("MountError") ~= err then
		player:SetAttribute("MountError", err)
		warn("[MountClient] " .. tostring(err))
	end
	local camPos = workspace.CurrentCamera.CFrame.Position
	local t = os.clock()
	for _, h in ipairs(CollectionService:GetTagged("ElysiumHorse")) do
		if h:IsDescendantOf(workspace) then
			local pivot = h:GetPivot().Position
			local dist = (pivot - camPos).Magnitude
			Gait.step(h, dt, dist)
			Hair.step(h, dt, dist)
			FX.step(h, dt, dist)
			-- the Horsemen's aura breathes slowly
			local aura = dist < 150 and h:FindFirstChild("Aura", true)
			if aura and aura:IsA("Attachment") then
				local light = aura:FindFirstChildOfClass("PointLight")
				if light then light.Brightness = (aura:GetAttribute("Pulse") or 0.55) * (0.7 + 0.3 * math.sin(t * 1.3)) end
			end
		end
	end
end)
]==========])
put("ServerScriptService.MountServer", "Script", 3444049495, [==========[
-- Elysium: Ringbearers — stables and horses (server)
-- Put this Script in ServerScriptService, named "MountServer" (it replaces the old one).
--
-- Every Ringbearer keeps a stable of up to HorseData.MaxHorses horses. The
-- Stablemaster in Hearthholm always has one horse for sale, rolled for you:
-- pay to reroll it, buy it if you like it. G calls your active horse (G again
-- beside it sends it away), E rides, Space gets off.
-- Horses, Silver Marks and the pity count are saved in a DataStore when the
-- place is published with API access; in an unpublished place they last for
-- the session.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumTheme"))
local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")

local H = require(ReplicatedStorage:WaitForChild("HorseData"))
local RideStyles = require(ReplicatedStorage:WaitForChild("RideStyles"))
local Saddles = require(ReplicatedStorage:WaitForChild("SaddleData"))
local Look = require(ReplicatedStorage:WaitForChild("HorseLook"))
local template = ReplicatedStorage:WaitForChild("HorseModel")
local mountRemote = ReplicatedStorage:WaitForChild("MountRemote")
local stableFn = ReplicatedStorage:WaitForChild("StableRemote") -- RemoteFunction
local stableEvent = ReplicatedStorage:WaitForChild("StableEvent") -- RemoteEvent

local START_MARKS = 2500 -- playtest purse
local rng = Random.new()

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
local store
pcall(function() store = DataStoreService:GetDataStore("ElysiumStable_v1") end)

local data = {} -- [player] = { marks, horses, active, offer, pity, rolls }
local dirty = {}

local function newData()
	local starter = H.roll(rng, { rarity = "common", breed = "Cob", free = true })
	starter.price = 120
	return { marks = START_MARKS, horses = { starter }, active = starter.id, offer = H.roll(rng), pity = 0, rolls = 0,
		style = RideStyles.Default, styles = { RideStyles.Default }, stylePity = 0, saddles = {}, saddlePity = 0 }
end

local function load(player)
	local d
	if store then
		local ok, saved = pcall(function() return store:GetAsync("u" .. player.UserId) end)
		if ok and type(saved) == "table" and saved.horses then d = saved end
	end
	d = d or newData()
	d.offer = d.offer or H.roll(rng)
	d.styles = d.styles or { RideStyles.Default }
	d.style = (d.style and RideStyles.Styles[d.style]) and d.style or RideStyles.Default
	d.stylePity = d.stylePity or 0
	d.saddles = d.saddles or {}
	d.saddlePity = d.saddlePity or 0
	if d.saddle and not (Saddles.Saddles[d.saddle] and table.find(d.saddles, d.saddle)) then d.saddle = nil end
	data[player] = d
	player:SetAttribute("Marks", d.marks)
	player:SetAttribute("RideStyle", d.style)
	if player.Character then player.Character:SetAttribute("RideStyle", d.style) end
end

local function save(player)
	local d = data[player]
	if not (store and d) then return end
	dirty[player] = nil
	pcall(function() store:SetAsync("u" .. player.UserId, d) end)
end

task.spawn(function()
	while true do
		task.wait(60)
		for p in pairs(dirty) do
			if p.Parent then save(p) end
		end
	end
end)

local function changed(player)
	dirty[player] = true
	local d = data[player]
	if d then
		player:SetAttribute("Marks", d.marks)
		player:SetAttribute("RideStyle", d.style)
		if player.Character then player.Character:SetAttribute("RideStyle", d.style) end
	end
end

local function find(d, id)
	for i, h in ipairs(d.horses) do
		if h.id == id then return h, i end
	end
end

---------------------------------------------------------------------------
-- Riding: summon the active horse
---------------------------------------------------------------------------
local horses = {} -- [player] = model
local lastCall = {}
local resting = {} -- [horseId] = os.clock() when it can be called again

local function riderOf(horse)
	local seat = horse:FindFirstChild("Saddle Seat")
	return seat and seat.Occupant
end

local function dismiss(player)
	local h = horses[player]
	horses[player] = nil
	if h then h:Destroy() end
end

local function groundBelow(pos, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -60, 0), params)
	return hit and hit.Position or pos
end

local function nameTag(horse, h)
	local head = horse:FindFirstChild("Head")
	if not head then return end
	local gui = Instance.new("BillboardGui")
	gui.Name = "HorseTag"
	gui.Size = UDim2.fromOffset(200, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.Parent = head
	-- text on the world: ink with the world halo. Rarity is not shown by colour alone.
	local n = Instance.new("TextLabel")
	n.BackgroundTransparency = 1
	n.Size = UDim2.new(1, 0, 0, 22)
	Theme.worldLabel(n, "CardTitle")
	n.Text = h.name
	n.Parent = gui
	local b = Instance.new("TextLabel")
	b.BackgroundTransparency = 1
	b.Position = UDim2.fromOffset(0, 21)
	b.Size = UDim2.new(1, 0, 0, 16)
	Theme.worldLabel(b, "HudLabel")
	b.Text = string.upper(h.iconic and "Iconic · " .. H.Breeds[h.breed].name or H.Breeds[h.breed].name)
	b.Parent = gui
end

local function summon(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local d = data[player]
	if not d or not root or not hum or hum.Health <= 0 or hum.SeatPart then return end
	local h = find(d, d.active)
	if not h then
		stableEvent:FireClient(player, "Notice", "You have no horse. Buy one from the Stablemaster in Hearthholm.")
		return
	end
	local stats = H.derive(h)
	local now = os.clock()
	local cooldown = stats.loyal and 0.6 or 4
	if lastCall[player] and now - lastCall[player] < 0.6 then return end

	local current = horses[player]
	if current and current.Parent and not riderOf(current) then
		local dist = (current:GetPivot().Position - root.Position).Magnitude
		if dist < 12 then dismiss(player) lastCall[player] = now return end
	end
	if lastCall[player] and now - lastCall[player] < cooldown then
		stableEvent:FireClient(player, "Notice", ("%s is on the way. Try again in a moment."):format(h.name))
		return
	end
	if resting[h.id] and now < resting[h.id] then
		stableEvent:FireClient(player, "Notice", ("%s is hurt and resting (%ds)."):format(h.name, math.ceil(resting[h.id] - now)))
		return
	end
	lastCall[player] = now
	dismiss(player)

	local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if flatLook.Magnitude < 0.1 then flatLook = Vector3.new(0, 0, -1) end
	flatLook = flatLook.Unit
	local side = flatLook:Cross(Vector3.yAxis) * 5
	local spot = groundBelow(root.Position + side, { char })

	local horse = template:Clone()
	local look = h.look
	local dd = data[player]
	if dd and dd.saddle and not h.iconic then
		look = table.clone(h.look)
		look.saddle = dd.saddle
	end
	Look.apply(horse, look, h.breed)
	local scale = horse:GetAttribute("Scale") or 1
	horse.Name = player.Name .. "'s Horse"
	horse:SetAttribute("Owner", player.UserId)
	horse:SetAttribute("HorseId", h.id)
	horse:SetAttribute("HorseName", h.name)
	horse:SetAttribute("Rarity", h.rarity)
	horse:SetAttribute("CanterSpeed", stats.canter)
	horse:SetAttribute("GallopSpeed", stats.gallop)
	horse:SetAttribute("StaminaSecs", stats.staminaSecs)
	horse:SetAttribute("RegenSecs", stats.regenSecs)
	horse:SetAttribute("AccelTime", stats.accelTime)
	horse:SetAttribute("TurnRate", stats.turnRate)
	horse:SetAttribute("Swimmer", stats.swimmer)
	horse:SetAttribute("Embers", h.look.embers or false)
	-- momentum (gameplay state the rider's client follows)
	horse:SetAttribute("TurnFalloff", stats.turnFalloff)
	horse:SetAttribute("BrakeDecel", stats.brake)
	horse:SetAttribute("JumpHeight", stats.jumpHeight)
	horse:SetAttribute("DashCooldown", stats.dashCooldown)
	horse:SetAttribute("Hush", stats.hush)
	horse:PivotTo(CFrame.lookAt(spot, spot + flatLook) * CFrame.new(0, 3.8 * scale, 0))
	nameTag(horse, h)
	horse.Parent = workspace
	CollectionService:AddTag(horse, "ElysiumHorse")
	horses[player] = horse
	pcall(function() horse.HumanoidRootPart:SetNetworkOwner(player) end)
	-- a round body slides over bumps and field edges instead of catching on them
	local hr = horse.HumanoidRootPart
	local d = math.min(hr.Size.X, hr.Size.Y, hr.Size.Z)
	hr.Shape = Enum.PartType.Ball
	hr.Size = Vector3.new(d, d, d)

	local hh = horse:FindFirstChildOfClass("Humanoid")
	hh.MaxHealth = stats.vitality
	hh.Health = stats.vitality
	hh.MaxSlopeAngle = stats.slope
	hh.WalkSpeed = stats.canter
	for _, s in ipairs({ Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.Seated }) do
		hh:SetStateEnabled(s, false)
	end
	-- damage reduction from traits: give back part of every hit
	local last = hh.Health
	hh.HealthChanged:Connect(function(hp)
		if hp < last and hp > 0 and stats.guard > 0 then
			local back = (last - hp) * stats.guard
			last = math.min(hh.MaxHealth, hp + back)
			hh.Health = last
			return
		end
		last = hp
	end)
	hh.Died:Connect(function()
		resting[h.id] = os.clock() + 45
		stableEvent:FireClient(player, "Notice", ("%s is down. It needs 45 seconds of rest."):format(h.name))
		task.wait(2)
		if horses[player] == horse then dismiss(player) else horse:Destroy() end
	end)

	local prompt = horse:FindFirstChild("RidePrompt", true)
	prompt.ObjectText = h.name
	prompt.Triggered:Connect(function(who)
		if who ~= player then return end
		local c = who.Character
		local ch = c and c:FindFirstChildOfClass("Humanoid")
		local seat = horse:FindFirstChild("Saddle Seat")
		if ch and ch.Health > 0 and seat and not seat.Occupant then seat:Sit(ch) end
	end)
	local seat = horse:FindFirstChild("Saddle Seat")
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
		if not seat.Occupant then hh:Move(Vector3.zero) end
	end)
end

-- Dash: the server keeps every cooldown. A horse with the world hush stills
-- the world round it (purely visual, on each nearby client) on its own longer cooldown.
local hushReady = {} -- [horseId] = time
local function dash(player)
	local horse = horses[player]
	if not (horse and horse.Parent) then return end
	local occ = riderOf(horse)
	if not (occ and occ.Parent == player.Character) then return end
	local now = workspace:GetServerTimeNow()
	if now < (horse:GetAttribute("DashReadyAt") or 0) then return end
	local M = H.Momentum
	horse:SetAttribute("DashUntil", now + M.dashTime)
	horse:SetAttribute("DashReadyAt", now + (horse:GetAttribute("DashCooldown") or M.dashCooldown))
	if horse:GetAttribute("Hush") then
		local id = horse:GetAttribute("HorseId")
		if now >= (hushReady[id] or 0) then
			hushReady[id] = now + M.hushCooldown
			local pos = horse:GetPivot().Position
			for _, p in ipairs(Players:GetPlayers()) do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if r and (r.Position - pos).Magnitude <= M.hushRadius then
					stableEvent:FireClient(p, "Hush", pos)
				end
			end
		end
	end
end

mountRemote.OnServerEvent:Connect(function(player, action)
	if action == "Summon" then summon(player)
	elseif action == "Dash" then dash(player) end
end)

-- For the boss fight (not built yet): ServerStorage.StableGrant:Invoke(player, "Primordial")
-- puts a one-of-a-kind horse in the player's stable. Returns true or a reason.
local grant = game:GetService("ServerStorage"):FindFirstChild("StableGrant") or Instance.new("BindableFunction")
grant.Name = "StableGrant"
grant.OnInvoke = function(player, iconicId)
	local d = data[player]
	if not d then return "That player's stable has not loaded." end
	if not H.Iconic[iconicId] then return "No such horse." end
	for _, h in ipairs(d.horses) do
		if h.iconic == iconicId then return "Already owned." end
	end
	if #d.horses >= H.MaxHorses then return ("The stable is full (%d)."):format(H.MaxHorses) end
	local h = H.roll(rng, { rarity = "unique", iconic = iconicId, free = true })
	table.insert(d.horses, h)
	changed(player)
	save(player)
	stableEvent:FireClient(player, "Notice", ("%s is in your stable."):format(h.name))
	return true
end
grant.Parent = game:GetService("ServerStorage")

---------------------------------------------------------------------------
-- The Stablemaster
---------------------------------------------------------------------------
local function rollOffer(d)
	d.rolls += 1
	d.pity += 1
	local opts = {}
	if d.pity >= H.Pity then
		opts.rarity = rng:NextNumber() < 0.12 and "unique" or "legendary"
	end
	local horse = H.roll(rng, opts)
	if horse.rarity == "legendary" or horse.rarity == "unique" then d.pity = 0 end
	d.offer = horse
	return horse
end

local function view(player)
	local d = data[player]
	if not d then return nil end
	return {
		marks = d.marks,
		horses = d.horses,
		active = d.active,
		offer = d.offer,
		pityLeft = math.max(1, H.Pity - d.pity),
		style = d.style,
		styles = d.styles,
		stylePityLeft = math.max(1, RideStyles.Pity - d.stylePity),
		saddle = d.saddle,
		saddles = d.saddles,
		saddlePityLeft = math.max(1, Saddles.Pity - d.saddlePity),
		rolls = d.rolls,
		out = horses[player] ~= nil,
	}
end

local function cleanName(player, text)
	if type(text) ~= "string" then return nil end
	text = text:gsub("[^%a%s'%-]", ""):gsub("%s+", " "):match("^%s*(.-)%s*$")
	if #text < 2 or #text > 16 then return nil end
	local ok, result = pcall(function()
		local f = TextService:FilterStringAsync(text, player.UserId)
		return f:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then return nil end
	return result
end

local busy = {}
local function handle(player, action, arg)
	local d = data[player]
	if not d then return { ok = false, msg = "Still loading." } end
	if busy[player] then return { ok = false, msg = "" } end
	busy[player] = true
	local result = { ok = true }
	local ok, err = pcall(function()
		if action == "Get" then
			-- nothing to change
		elseif action == "Reroll" then
			if d.marks < H.RollCost then
				result = { ok = false, msg = ("A reroll costs %d Marks."):format(H.RollCost) }
			else
				d.marks -= H.RollCost
				local h = rollOffer(d)
				result.rolled = h.rarity
				changed(player)
			end
		elseif action == "Buy" then
			local h = d.offer
			if not h then
				result = { ok = false, msg = "Nothing for sale." }
			elseif #d.horses >= H.MaxHorses then
				result = { ok = false, msg = ("Your stable is full (%d). Sell a horse first."):format(H.MaxHorses) }
			elseif d.marks < h.price then
				result = { ok = false, msg = ("You need %d more Marks."):format(h.price - d.marks) }
			else
				d.marks -= h.price
				table.insert(d.horses, h)
				if not find(d, d.active) then d.active = h.id end
				d.offer = H.roll(rng)
				result.msg = ("%s is yours."):format(h.name)
				result.bought = h.id
				changed(player)
			end
		elseif action == "SetActive" then
			if find(d, arg) then
				d.active = arg
				dismiss(player)
				result.msg = ("%s is now the horse you call with G."):format((find(d, arg)).name)
				changed(player)
			end
		elseif action == "Sell" then
			local h, i = find(d, arg)
			if h then
				if #d.horses <= 1 then
					result = { ok = false, msg = "Keep at least one horse." }
				else
					local refund = math.max(25, math.floor(h.price * 0.4 / 5 + 0.5) * 5)
					table.remove(d.horses, i)
					d.marks += refund
					if d.active == h.id then
						d.active = d.horses[1].id
						dismiss(player)
					end
					result.msg = ("Sold %s for %d Marks."):format(h.name, refund)
					changed(player)
				end
			end
		elseif action == "RollStyle" then
			if d.marks < RideStyles.RollCost then
				result = { ok = false, msg = ("A new riding style costs %d Marks."):format(RideStyles.RollCost) }
			else
				d.marks -= RideStyles.RollCost
				d.stylePity += 1
				local opts = {}
				if d.stylePity >= RideStyles.Pity then opts.rarity = rng:NextNumber() < 0.12 and "unique" or "legendary" end
				local id = RideStyles.roll(rng, opts)
				local st = RideStyles.Styles[id]
				if st.rarity == "legendary" or st.rarity == "unique" then d.stylePity = 0 end
				result.rolledStyle = id
				result.rolled = st.rarity
				if table.find(d.styles, id) then
					d.marks += 10
					result.msg = ("%s again. You already ride this way (10 Marks back)."):format(st.name)
				else
					table.insert(d.styles, id)
					d.style = id
					result.msg = ("New riding style: %s."):format(st.name)
				end
				changed(player)
			end
		elseif action == "RollSaddle" then
			if d.marks < Saddles.RollCost then
				result = { ok = false, msg = ("A saddle roll costs %d Marks."):format(Saddles.RollCost) }
			else
				d.marks -= Saddles.RollCost
				d.saddlePity += 1
				local opts = {}
				if d.saddlePity >= Saddles.Pity then opts.rarity = rng:NextNumber() < 0.12 and "unique" or "legendary" end
				local id = Saddles.roll(rng, opts)
				local sd = Saddles.Saddles[id]
				if sd.rarity == "legendary" or sd.rarity == "unique" then d.saddlePity = 0 end
				result.rolledSaddle = id
				result.rolled = sd.rarity
				if table.find(d.saddles, id) then
					d.marks += Saddles.DupeRefund
					result.msg = ("%s again. You already own it (%d Marks back)."):format(sd.name, Saddles.DupeRefund)
				else
					table.insert(d.saddles, id)
					d.saddle = id
					result.msg = ("New saddle: %s. It goes on your horse the next time you call it."):format(sd.name)
				end
				changed(player)
			end
		elseif action == "SetSaddle" then
			-- a saddle you own, or "" for the plain tack
			if arg == "" or arg == nil then
				d.saddle = nil
				result.msg = "Back to the plain saddle."
				changed(player)
			elseif type(arg) == "string" and table.find(d.saddles, arg) then
				d.saddle = arg
				result.msg = ("Saddle: %s. It goes on your horse the next time you call it."):format(Saddles.Saddles[arg].name)
				changed(player)
			end
		elseif action == "SetStyle" then
			if type(arg) == "string" and table.find(d.styles, arg) then
				d.style = arg
				result.msg = ("You now ride in the %s."):format(RideStyles.Styles[arg].name)
				changed(player)
			end
		elseif action == "Rename" then
			local h = find(d, type(arg) == "table" and arg.id)
			local name = h and cleanName(player, arg.name)
			if h and name and not h.iconic then
				h.name = name
				if horses[player] and horses[player]:GetAttribute("HorseId") == h.id then dismiss(player) end
				changed(player)
			elseif h and h.iconic then
				result = { ok = false, msg = "An iconic horse keeps its name." }
			else
				result = { ok = false, msg = "Names are 2 to 16 letters." }
			end
		end
	end)
	busy[player] = nil
	if not ok then
		warn("Stable:", err)
		result = { ok = false, msg = "Something went wrong." }
	end
	result.state = view(player)
	return result
end
stableFn.OnServerInvoke = handle

---------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------
local function onPlayer(p)
	load(p)
	p.CharacterRemoving:Connect(function() dismiss(p) end)
	p.CharacterAdded:Connect(function(ch)
		local d = data[p]
		ch:SetAttribute("RideStyle", d and d.style or RideStyles.Default)
	end)
	if p.Character then p.Character:SetAttribute("RideStyle", p:GetAttribute("RideStyle")) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(onPlayer, p) end
Players.PlayerRemoving:Connect(function(p)
	dismiss(p)
	save(p)
	data[p] = nil
	dirty[p] = nil
	lastCall[p] = nil
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do save(p) end
end)

-- the Stablemaster's prompt opens the stable on that player's screen
local function hookPrompt(prompt)
	prompt.Triggered:Connect(function(who) stableEvent:FireClient(who, "Open") end)
end
for _, p in ipairs(CollectionService:GetTagged("StablePrompt")) do hookPrompt(p) end
CollectionService:GetInstanceAddedSignal("StablePrompt"):Connect(hookPrompt)

-- for testing in Studio: ServerStorage.StableDebug:Invoke("offer", { rarity = "unique", iconic = "Emberhoof" })
local ServerStorage = game:GetService("ServerStorage")
local dbg = ServerStorage:FindFirstChild("StableDebug") or Instance.new("BindableFunction")
dbg.Name = "StableDebug"
dbg.Parent = ServerStorage
dbg.OnInvoke = function(cmd, opts)
	local p = Players:GetPlayers()[1]
	local d = p and data[p]
	if not d then return "no player" end
	if cmd == "offer" then
		d.offer = H.roll(rng, opts)
		d.marks = math.max(d.marks, 9000)
		changed(p)
		return d.offer.name
	elseif cmd == "open" then
		stableEvent:FireClient(p, "Open")
		return "open"
	elseif cmd == "summon" then
		summon(p)
		local h = horses[p]
		if h and opts and opts.sit then
			task.wait(0.5)
			h:FindFirstChild("Saddle Seat"):Sit(p.Character:FindFirstChildOfClass("Humanoid"))
		end
		return tostring(h and h:GetAttribute("HorseName"))
	elseif cmd == "close" then
		stableEvent:FireClient(p, "Close")
		return "close"
	elseif cmd == "do" then
		local r = handle(p, opts.action, opts.arg == "offer" and d.offer.id or (opts.arg == "last" and d.horses[#d.horses].id or opts.arg))
		return tostring(r.ok) .. " " .. tostring(r.msg) .. " horses=" .. #d.horses .. " marks=" .. d.marks
	elseif cmd == "saddle" then
		-- give and wear a saddle: StableDebug:Invoke("saddle", "TourneyWar"); "" takes it off
		if opts == "" then d.saddle = nil changed(p) return "plain" end
		if Saddles.Saddles[opts] and Saddles.Saddles[opts].rarity ~= "iconic" then
			if not table.find(d.saddles, opts) then table.insert(d.saddles, opts) end
			d.saddle = opts
			changed(p)
		end
		return tostring(d.saddle)
	elseif cmd == "style" then
		-- give and wear a style: StableDebug:Invoke("style", "lowline")
		if RideStyles.Styles[opts] then
			if not table.find(d.styles, opts) then table.insert(d.styles, opts) end
			d.style = opts
			changed(p)
		end
		return d.style
	elseif cmd == "stats" then
		local h = find(d, d.active)
		return h and game:GetService("HttpService"):JSONEncode(H.derive(h)) or "none"
	end
end

-- [ElysiumAdmin] for AdminServer: ServerStorage.StableAdmin:Invoke("give", player, horse) -> true or a reason
local adminHook = ServerStorage:FindFirstChild("StableAdmin") or Instance.new("BindableFunction")
adminHook.Name = "StableAdmin"
adminHook.OnInvoke = function(cmd, player, horse)
	local d = data[player]
	if not d then return "That player's stable has not loaded." end
	if cmd == "give" then
		if type(horse) ~= "table" or not horse.id or not H.Breeds[horse.breed] then return "Not a horse." end
		if #d.horses >= H.MaxHorses then return ("The stable is full (%d). Sell a horse first."):format(H.MaxHorses) end
		table.insert(d.horses, horse)
		if not find(d, d.active) then d.active = horse.id end
		changed(player)
		stableEvent:FireClient(player, "Notice", ("%s is in your stable."):format(horse.name))
		return true
	elseif cmd == "marks" then
		d.marks = math.max(0, d.marks + math.floor(tonumber(horse) or 0))
		changed(player)
		return d.marks
	end
	return "Unknown command."
end
adminHook.Parent = ServerStorage]==========])
put("StarterPlayer.StarterPlayerScripts.CityGatesClient", "LocalScript", 1916466957, [==========[
--!strict
-- Elysium: city gates, the player's side (LocalScript in StarterPlayerScripts).
--
-- Fades the screen on the way through a gate, shows the city's name while you wait in the
-- gatehouse, swings the gatehouse doors open when the server says the city is ready, gives
-- each city its own light (StormWall's storm, Kairos's violet dusk...), and names each point of
-- interest the first time you walk up to it.
--
-- The inner doors are this player's own copies: the map holds invisible templates (tag
-- CityGateDoor, attributes City, Gate, Hinge = "L" or "R"), and each player shuts or opens their
-- copies, so someone still waiting never sees the doors open for someone else. Portcullis bars
-- use the same mechanism with Kind = "Lift" (and LiftHeight): they rise instead of swinging.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local event = ReplicatedStorage:WaitForChild("CityGateEvent") :: RemoteEvent

local SUBTITLE = {
	["Auramvale"] = "Where four roads cross and every knife is out",
	["Vessina Sangrata"] = "City of the Ten Houses, on the River of Wine",
	["Lumengard"] = "The bulwark that keeps the Wall standing",
	["Astorre City"] = "Two crowns, two bloods, one mountain",
	["Arrendell"] = "The Verdant Veil",
	["Siren's End"] = "Built on the bones of what it has killed",
	["StormWall"] = "Beneath the permanent sky",
	["The City of Kairos"] = "Every visitor is offered the Contract of Second Life",
}

-- light presets per city: only the values given are changed, and all are put back on leaving
local PRESETS = {
	["StormWall"] = { Ambient = Color3.fromRGB(60, 66, 90), OutdoorAmbient = Color3.fromRGB(70, 78, 104), Brightness = 0.8, ClockTime = 18.2,
		atmo = { Density = 0.48, Color = Color3.fromRGB(96, 104, 130), Decay = Color3.fromRGB(54, 60, 84), Haze = 3 }, tint = Color3.fromRGB(196, 206, 236) },
	["The City of Kairos"] = { Ambient = Color3.fromRGB(70, 56, 90), OutdoorAmbient = Color3.fromRGB(90, 72, 116), ClockTime = 18.6,
		atmo = { Density = 0.4, Color = Color3.fromRGB(140, 110, 170), Decay = Color3.fromRGB(70, 46, 96), Haze = 2 }, tint = Color3.fromRGB(226, 212, 246) },
	["Vessina Sangrata"] = { ClockTime = 17.6, atmo = { Density = 0.34, Color = Color3.fromRGB(200, 150, 150), Decay = Color3.fromRGB(120, 60, 70), Haze = 1.6 },
		tint = Color3.fromRGB(255, 232, 228) },
	["Siren's End"] = { Brightness = 1.6, atmo = { Density = 0.4, Color = Color3.fromRGB(170, 180, 190), Decay = Color3.fromRGB(90, 100, 110), Haze = 2.2 },
		tint = Color3.fromRGB(226, 234, 240) },
	["Arrendell"] = { atmo = { Density = 0.36, Color = Color3.fromRGB(190, 220, 200), Decay = Color3.fromRGB(110, 150, 130), Haze = 1.8 } },
}

---------------------------------------------------------------- screen
local gui = Instance.new("ScreenGui")
gui.Name = "CityGates"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.Parent = player:WaitForChild("PlayerGui")

local fade = Instance.new("Frame")
fade.Size = UDim2.fromScale(1, 1)
fade.BackgroundColor3 = Theme.Color.Abyss
fade.BackgroundTransparency = 1
fade.BorderSizePixel = 0
fade.Parent = gui

-- text drawn straight on the world: the type style's font and size, ink, and the world halo
local function label(y: number, kind: string): TextLabel
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, y)
	t.Size = UDim2.new(0.8, 0, 0, Theme.Type[kind].size + 8)
	t.BackgroundTransparency = 1
	Theme.worldLabel(t, kind)
	t.TextTransparency = 1
	t.Text = ""
	t.Parent = gui
	return t
end
local title = label(0.2, "RegionTitle")
local subtitle = label(0.2 + 0.065, "Lede")
local status = label(0.86, "Small")
local toastTitle = label(0.74, "Heading")
local toastText = label(0.74 + 0.045, "Small")
for _, l in ipairs({ subtitle, status, toastText }) do
	l.TextColor3 = Theme.Color.Ink -- no plate behind them: ink only
end

local function tween(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Theme.Motion.Ease, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function showText(lbl: TextLabel, text: string, t: number)
	lbl.Text = text
	tween(lbl, t, { TextTransparency = 0 })
end
local function hideText(lbl: TextLabel, t: number)
	tween(lbl, t, { TextTransparency = 1 })
end

---------------------------------------------------------------- the player's own gatehouse doors
type Leaf = { part: BasePart, closed: CFrame, open: CFrame, city: string }
local leaves: { [BasePart]: Leaf } = {}
local localDoors = Instance.new("Folder")
localDoors.Name = "LocalGateDoors"
localDoors.Parent = workspace
local cityOpen: { [string]: boolean } = {}

local function addDoor(template: Instance)
	if not template:IsA("BasePart") or leaves[template] then
		return
	end
	local city = template:GetAttribute("City") :: string?
	if not city then
		return
	end
	local copy = template:Clone()
	copy:RemoveTag("CityGateDoor")
	copy.Transparency = (template:GetAttribute("ShownTransparency") :: number?) or 0
	copy.CanCollide = true
	copy.Anchored = true
	copy.Name = "GateDoorLeaf"
	local openCF: CFrame
	if template:GetAttribute("Kind") == "Lift" then
		-- a portcullis bar: rises straight up into the gate's lintel
		openCF = template.CFrame + Vector3.new(0, (template:GetAttribute("LiftHeight") :: number?) or 12, 0)
	else
		local w = template.Size.X
		local hinge = (template:GetAttribute("Hinge") :: string?) == "R" and 1 or -1
		-- swing inward (toward the city, the leaf's -Z side) about the hinge edge
		openCF = template.CFrame * CFrame.new(hinge * w / 2, 0, 0) * CFrame.Angles(0, math.rad(-hinge * 100), 0) * CFrame.new(-hinge * w / 2, 0, 0)
	end
	local leaf = { part = copy, closed = template.CFrame, open = openCF, city = city }
	copy.CFrame = cityOpen[city] and openCF or template.CFrame
	copy.Parent = localDoors -- made on this client, so only this player has it
	leaves[template] = leaf
	template.AncestryChanged:Connect(function()
		if not template:IsDescendantOf(workspace) and leaves[template] then
			leaves[template].part:Destroy()
			leaves[template] = nil
		end
	end)
end
for _, d in ipairs(CollectionService:GetTagged("CityGateDoor")) do
	addDoor(d)
end
CollectionService:GetInstanceAddedSignal("CityGateDoor"):Connect(addDoor)

local function setDoors(city: string, open: boolean, animate: boolean)
	cityOpen[city] = open
	for _, leaf in pairs(leaves) do
		if leaf.city == city then
			if animate then
				tween(leaf.part, 2.4, { CFrame = open and leaf.open or leaf.closed }, Enum.EasingStyle.Sine)
			else
				leaf.part.CFrame = open and leaf.open or leaf.closed
			end
		end
	end
end

---------------------------------------------------------------- city light
local saved: { [string]: any }? = nil
local function atmosphere(): Atmosphere?
	return Lighting:FindFirstChildOfClass("Atmosphere")
end
local function colorCorrection(): ColorCorrectionEffect?
	return Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
end
local function applyPreset(city: string)
	local p = PRESETS[city]
	if not p then
		return
	end
	-- tell the weather / day-night sky to stop writing the light while the city's preset holds it
	Lighting:SetAttribute("SkyOverride", true)
	local atmo, cc = atmosphere(), colorCorrection()
	saved = {
		Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
		atmo = atmo and { Density = atmo.Density, Color = atmo.Color, Decay = atmo.Decay, Haze = atmo.Haze } or nil,
		tint = cc and cc.TintColor or nil,
	}
	local props = {}
	for _, k in ipairs({ "Ambient", "OutdoorAmbient", "Brightness", "ClockTime" }) do
		if p[k] ~= nil then
			props[k] = p[k]
		end
	end
	tween(Lighting, 3, props)
	if atmo and p.atmo then
		tween(atmo, 3, p.atmo)
	end
	if cc and p.tint then
		tween(cc, 3, { TintColor = p.tint })
	end
end
local function restoreLight()
	local s = saved
	if not s then
		return
	end
	saved = nil
	Lighting:SetAttribute("SkyOverride", nil)
	Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.Brightness, Lighting.ClockTime = s.Ambient, s.OutdoorAmbient, s.Brightness, s.ClockTime
	local atmo, cc = atmosphere(), colorCorrection()
	if atmo and s.atmo then
		for k, v in pairs(s.atmo) do
			(atmo :: any)[k] = v
		end
	end
	if cc and s.tint then
		cc.TintColor = s.tint
	end
end

---------------------------------------------------------------- points of interest
type POI = { name: string, pos: Vector3, radius: number, blurb: string }
local pois: { POI } = {}
local seen: { [string]: boolean } = {}
local toastUntil = 0
local function toast(p: POI)
	showText(toastTitle, p.name, 0.6)
	showText(toastText, p.blurb, 0.6)
	toastUntil = os.clock() + 5
end
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.4 then
		return
	end
	acc = 0
	if toastUntil > 0 and os.clock() > toastUntil then
		toastUntil = 0
		hideText(toastTitle, 1)
		hideText(toastText, 1)
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or #pois == 0 then
		return
	end
	for _, p in ipairs(pois) do
		if not seen[p.name] and (hrp.Position - p.pos).Magnitude < p.radius then
			seen[p.name] = true
			toast(p)
			break
		end
	end
end)

---------------------------------------------------------------- server messages
local current: string? = nil
local dots: thread? = nil

event.OnClientEvent:Connect(function(kind: string, city: string?, gate: string?, list: any)
	if kind == "fadeOut" then
		tween(fade, 0.4, { BackgroundTransparency = 0 })
	elseif kind == "gatehouse" and city then
		setDoors(city, false, false)
		title.Text = string.upper(city)
		subtitle.Text = SUBTITLE[city] or ""
		showText(title, title.Text, 1.2)
		showText(subtitle, subtitle.Text, 1.6)
		showText(status, "The gates are opening", 0.8)
		tween(fade, 1.2, { BackgroundTransparency = 1 })
		if dots then
			task.cancel(dots)
		end
		dots = task.spawn(function()
			local n = 0
			while true do
				task.wait(0.5)
				n = (n + 1) % 4
				status.Text = "The gates are opening" .. string.rep(".", n)
			end
		end)
	elseif kind == "open" and city then
		if dots then
			task.cancel(dots)
			dots = nil
		end
		current = city
		setDoors(city, true, true)
		hideText(status, 0.8)
		task.delay(2.5, function()
			hideText(title, 1.5)
			hideText(subtitle, 1.5)
		end)
		applyPreset(city)
		pois = {}
		seen = {}
		for _, p in ipairs(list or {}) do
			table.insert(pois, { name = p.name, pos = p.pos, radius = p.radius, blurb = p.blurb })
		end
	elseif kind == "left" or kind == "abort" or kind == "reset" then
		if dots then
			task.cancel(dots)
			dots = nil
		end
		if city then
			setDoors(city, false, false)
		end
		if current and kind ~= "abort" then
			setDoors(current, false, false)
			current = nil
		end
		restoreLight()
		pois = {}
		hideText(title, 0.3)
		hideText(subtitle, 0.3)
		hideText(status, 0.3)
		tween(fade, 0.8, { BackgroundTransparency = 1 })
	end
end)
]==========])

local text = table.concat(report, "\n")
local out = game:GetService("ServerStorage"):FindFirstChild("DesignInstallReport4") or Instance.new("StringValue")
out.Name = "DesignInstallReport4"
out.Value = text
out.Parent = game:GetService("ServerStorage")
print("Elysium design system, part 4:\n" .. text)
