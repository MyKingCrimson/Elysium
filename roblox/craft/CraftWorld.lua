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
local WM = require(script.Parent:WaitForChild("WorkplaceModels")) -- [Workplaces] modelled looks over the plain parts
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
	-- Built at run time, so it takes the world tone here (lights stay as they are).
	if p.Material ~= Enum.Material.Neon then p.Color = Theme.worldTone(p.Color) end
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
	for _, n in ipairs({ "Ground", "Terrain", "Roads", "Towns", "Landmarks" }) do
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
		for _, n in ipairs({ "Ground", "Terrain", "Roads", "Water", "SafeZones", "Sky" }) do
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

function W.makeVein(siteId, oreId, mode, zone, cf, rng, embedded, kind) -- [Workplaces] kind: "Face" (on the floor, looks along cf), "Wall" (cf on the wall's plane, looking out) or a seam by name ("CopperWall")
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
	-- [Workplaces]
	local growth = WM.vein(model, rock, oreId, kind == "Face" and cf * CFrame.Angles(0, rng:NextNumber() * 0.7 - 0.35, 0) or kind and cf or cf * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0), kind)
	if growth and o.glint > 0.4 then
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = crystalColor, 0.6 * o.glint, 9, false
		light.Parent = growth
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
	cd.Parent = model -- [Workplaces] a click on the stone or the ore counts too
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
		local span = WM.span(ore) -- [Workplaces]
		if span > 0 and i > 1 then a, r = (i + a / 20) * 2 * math.pi / (n - 1), math.max(r, span * 1.15) end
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
	if WM.put("MineTorch", cf, parent) then p.Transparency, flame.Transparency = 1, 1 end -- [Workplaces] the fire itself is the flame
	return p
end

local function lantern(parent, pos, range)
	part({ Name = "Chain", Size = Vector3.new(0.12, 1.2, 0.12), CFrame = CFrame.new(pos + Vector3.new(0, 0.9, 0)), Color = hex("#2b2b2b"), Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
	part({ Name = "LanternCap", Size = Vector3.new(0.8, 0.25, 0.8), CFrame = CFrame.new(pos + Vector3.new(0, 0.45, 0)), Color = hex("#2b2b2b"), Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
	local glass = part({ Name = "Lantern", Size = Vector3.new(0.6, 0.7, 0.6), CFrame = CFrame.new(pos), Color = hex("#ffc874"), Material = Enum.Material.Neon, Transparency = 0.15, CanCollide = false, Parent = parent })
	if WM.put("MineLantern", CFrame.new(pos), parent) then -- [Workplaces]
		WM.clear(parent, { "Chain", "LanternCap" })
		glass.Size = Vector3.new(0.42, 0.62, 0.42)
	end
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
		if WM.put("MineFrame", base, model, { shadow = true }) then -- [Workplaces]
			WM.veil(model, { "Post" })
			WM.clear(model, { "Cap" })
		end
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
	-- [Workplaces]
	if WM.put("MineCart", look * CFrame.new(0, 0.55, -L + 6), model, { shadow = true }) then
		WM.veil(model, { "Cart" })
		WM.clear(model, { "CartBand", "CartOre", "Wheel" })
	end
	if WM.put("MineCrate", look * CFrame.new(4, 0, -9) * CFrame.Angles(0, 0.3, 0), model, { scale = 1.06, shadow = true }) then
		WM.put("MineCrate", look * CFrame.new(4.2, 2.52, -9.2) * CFrame.Angles(0, -0.2, 0), model, { scale = 0.82, shadow = true })
		WM.veil(model, { "Crate" })
	end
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
	-- [Workplaces]
	if WM.put("MineFrame", cf * CFrame.new(0, 0, 0.5), m, { scale = Vector3.new(1.02, 1.06, 1.3), shadow = true }) then
		WM.veil(m, { "Post" })
		WM.clear(m, { "Lintel" })
	end
	if WM.put("MineCart", cf * CFrame.new(5.5, 1.1, 9) * CFrame.Angles(0, 0.5, 0.25) * CFrame.new(0, -1.05, 0), m, { shadow = true }) then
		WM.veil(m, { "Cart" })
	end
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
	-- [Workplaces] the old glow keeps the light and carries the flames
	if WM.put("Furnace", cf, m, { scale = size, tint = great and WM.CFG.GreatBrick or nil, shadow = true }) then
		WM.veil(m, { "Body", "Chimney" })
		mouth.CanCollide, mouth.Transparency = false, 1
		mouth.Size = Vector3.new(1.6, 0.2, 1) * size
		mouth.CFrame = cf * CFrame.new(0, 1.3 * size, -1.3 * size)
		local fire = Instance.new("Fire") -- the flames; the coals and the white heart are meshes
		fire.Size, fire.Heat = 4 * size, 5
		fire.Color, fire.SecondaryColor = hex("#ff9a3c"), hex("#7a1e08")
		fire.Parent = mouth
	end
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
	-- [Workplaces]
	if WM.put("SmithAnvil", cf, m, { shadow = true }) then
		WM.veil(m, { "Stump", "Body" })
		WM.clear(m, { "Horn", "Waist" })
	end
	if WM.put("QuenchTrough", cf * CFrame.new(3.2, 0, 0), m, { shadow = true }) then
		WM.veil(m, { "Trough" })
		local water = m:FindFirstChild("Water")
		water.Size, water.CFrame = Vector3.new(1.6, 0.1, 3.5), cf * CFrame.new(3.2, 1.2, 0)
	end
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
	-- [Workplaces]
	if WM.put("JewellerBench", cf, m, { shadow = true }) then
		WM.veil(m, { "Body" })
		WM.clear(m, { "Leg" })
		lamp.CanCollide = false
		lamp.Size, lamp.CFrame = Vector3.new(0.28, 0.4, 0.28), cf * CFrame.new(1.8, 3.95, 0.6)
	end
	return top
end
function STATION_BUILD.GreatFurnace(m, cf, def) return STATION_BUILD.Furnace(m, cf, def, true) end
function STATION_BUILD.CrimsonForge(m, cf, def)
	local body = STATION_BUILD.Furnace(m, cf, def, false)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Body" then d.Color = hex("#5a1f22") end
	end
	local brick = m:FindFirstChild("Look") -- [Workplaces]
	if brick then WM.tint(brick, WM.CFG.Crimson) end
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
	-- [Workplaces]
	if WM.put("Workbench", cf, m, { shadow = true }) then
		WM.veil(m, { "Body" })
		WM.clear(m, { "Leg", "Cloth", "Strap", "Shears" })
	end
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
	-- [Workplaces]
	if WM.put("SupplyStall", cf * CFrame.Angles(0, math.pi, 0), m, { shadow = true }) then
		WM.veil(m, { "Counter" })
		WM.clear(m, { "Awning", "Post" })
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
	-- [Workplaces] what a smith keeps at hand: the crucible before the furnace, the tools behind the anvil
	WM.put("Crucible", face * CFrame.new(-12, 0.4, -5), m, { shadow = true })
	WM.put("ToolRack", face * CFrame.new(-4, 0.4, 6.6), m, { shadow = true })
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
						pos = clearSpot(a + off, Vector3.new(20, 0, 10), 16, 200) or clearSpot(a + off, Vector3.new(20, 0, 10), 16, 700)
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
