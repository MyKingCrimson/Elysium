-- Elysium: Ringbearers — client weather effects: wind, rain/snow, lightning, wet ground, tree sway
-- Put this ModuleScript in ReplicatedStorage, named "WeatherFX".
-- Started by StarterPlayerScripts.WorldClient, after SkySystem.
--
--   * Wind: feeds the shared WindField (lulls, gust trains, travelling fronts,
--     calm nights) and sets workspace.GlobalWind from it every frame. Terrain grass, Roblox clouds, particles with WindAffectsDrag,
--     the custom grass (GrassSystem) and the tree sway below all read it, so
--     they move together.
--   * Rain: RainAir (in the air) and RainLands (where it lands) draw it; this
--     module only tells them how hard it rains. Where a device refuses them the
--     plain drops below fall instead.
--   * Snow (and plain rain): a pool of thin parts falling around the camera only, moved
--     with one BulkMoveTo per frame. Each drop is aimed at the first surface
--     under it (so roofs keep the rain off) and leaves a small splash. Above
--     CFG.SnowLine it snows instead.
--   * Lightning: the server sends strikes (WorldRemotes.Lightning). The sky
--     flashes (brighter the closer it is), a bolt is drawn when it is in range,
--     and thunder follows after distance / CFG.SoundSpeed seconds.
--   * Wet ground: terrain material colours darken while wet (Lighting's wet
--     sheen is in SkySystem), and puddles appear in flat low spots near the
--     player, growing with the rain and shrinking as the ground dries.
--   * Trees: models tagged "WindTree" near the player sway with the wind
--     (stronger in storms). Pivot = the model's pivot (put it at the trunk base);
--     parts with the attribute Foliage = true, or named Leaves/Crown/Canopy/
--     Foliage, sway further than the trunk.
--   * Sound: hooks only (CFG.Sounds). Fill in sound ids to turn them on.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local WeatherData = require(ReplicatedStorage:WaitForChild("WeatherData"))
local WindField = require(ReplicatedStorage:WaitForChild("WindField"))
local LightningBolt = require(ReplicatedStorage:WaitForChild("LightningBolt"))
local RainAir = require(ReplicatedStorage:WaitForChild("RainAir"))
local RainMesh = require(ReplicatedStorage:WaitForChild("RainMesh"))
local RainLands = require(ReplicatedStorage:WaitForChild("RainLands"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))

local FX = {}

local CFG = {
	-- rain
	RainArea = 46, -- studs around the camera drops fall in
	RainTop = 42, -- studs above the camera drops start
	RainSpeed = 85, -- studs per second
	RainWindLean = 0.35, -- how much the wind slants the rain
	RainLocalLean = 1, -- the same in a place with a wind of its own (the whirlpool's storm)
	RainNear = 7, -- studs around the camera drops don't start in: up close they looked like white sticks (VFX critic, Dec 23)
	DropSize = Vector3.new(0.05, 2.4, 0.05),
	DropColor = Theme.Sky.Rain.Drop,
	DropTransparency = 0.55,
	SplashLife = 0.28,
	-- snow
	SnowLine = 670, -- matches the map's snowy ground (MapBuilder CFG.snowLine) -- camera height above which rain falls as snow
	SnowGroundCheck = 0.5, -- seconds between checks of the ground under the camera
	SnowSpeed = 7,
	FlakeSize = 0.22,
	-- lightning
	SoundSpeed = 1030, -- studs per second for thunder (343 m/s at 3 studs per metre)
	BoltRange = 4500, -- studs; further strikes only flash the sky
	BoltHeight = 900,
	BoltLean = 80, -- the top stands at most this far aside of the foot
	FlashRange = 6000,
	-- wet ground
	WetDarken = 0.28, -- terrain colours this much darker when soaked
	WetMaterials = { "Grass", "LeafyGrass", "Ground", "Mud", "Rock", "Slate", "Cobblestone", "Sand", "Pavement", "Brick", "Asphalt", "Limestone", "Sandstone" },
	PuddleMinWet = 0.25, -- puddles start at this wetness
	PuddleRadius = 72,
	PuddleCell = 11, -- grid spacing of puddle spots
	PuddleChance = 0.22, -- share of flat spots that can hold a puddle
	PuddleSize = { 3, 9 }, -- studs across, at full wetness
	PuddleColor = Theme.Sky.Rain.Puddle,
	PuddleReflectance = 0.32,
	PuddleTransparency = 0.3,
	-- trees
	TreeTag = "WindTree",
	TreeRadius = 140,
	TreeIndexPerFrame = 4000, -- trees filed per frame while the tree grid is first built
	TreeSway = 1.4, -- degrees of sway in a 10 studs/s wind
	TreeLean = 0.8, -- degrees of steady lean in a 10 studs/s wind
	FoliageExtra = 1.8, -- foliage sways this many times the trunk
	TreeStormMax = 7, -- degrees cap
	TreeLag = 0.8, -- seconds a tree takes to answer a change in the wind
	-- ambient sound hooks (asset ids such as "rbxassetid://123"); empty = off
	Sounds = {
		Rain = { Id = "", Volume = 0.5 }, -- loops, follows Rain
		Wind = { Id = "", Volume = 0.4 }, -- loops, follows wind speed
		Thunder = { Id = "", Volume = 0.9 },
		DayBirds = { Id = "", Volume = 0.3 },
		NightCrickets = { Id = "", Volume = 0.3 },
	},
}
FX.CFG = CFG

local QUALITY = {
	Low = { Drops = 160, Splashes = 30, Puddles = 10, Trees = 25 },
	Medium = { Drops = 300, Splashes = 50, Puddles = 18, Trees = 45 },
	High = { Drops = 480, Splashes = 80, Puddles = 28, Trees = 70 },
}

local Sky
local Q = QUALITY.Medium
local folder
local started = false
local rng = Random.new()
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
local wind = Vector3.new(7, 0, 2)
local clockFn -- WorldTime.clock, set at start

local function smoothstep(e0, e1, x)
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function newPart(name, size, color, transparency, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.Color = color
	p.Transparency = transparency
	if shape then p.Shape = shape end
	return p
end

local function cameraPos()
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position or Vector3.zero
end

local function localRoot()
	local c = Players.LocalPlayer and Players.LocalPlayer.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

---------------------------------------------------------------------------
-- Rain and snow
---------------------------------------------------------------------------
local drops = {} -- { part, pos, endY, alive }
local splashes = {} -- { part, t, pos }
local splashNext = 1
local FAR = CFrame.new(0, -1e5, 0)

local function buildRain()
	for i = 1, Q.Drops do
		local p = newPart("Drop", CFG.DropSize, CFG.DropColor, CFG.DropTransparency)
		p.CFrame = FAR
		p.Parent = folder
		drops[i] = { part = p, pos = Vector3.zero, endY = 0, alive = false }
	end
	for i = 1, Q.Splashes do
		local p = newPart("Splash", Vector3.new(0.05, 1, 1), CFG.DropColor, 1, Enum.PartType.Cylinder)
		p.CFrame = FAR
		p.Parent = folder
		splashes[i] = { part = p, t = 99, pos = Vector3.zero }
	end
end

local lean = CFG.RainWindLean -- this frame's
local function spawnDrop(d, cam, snowing)
	local a = rng:NextNumber() * math.pi * 2
	local near = CFG.RainNear / CFG.RainArea
	local r = CFG.RainArea * math.sqrt(rng:NextNumber(near * near, 1))
	-- start upwind so slanted rain still lands around the camera
	local fall = snowing and CFG.SnowSpeed or CFG.RainSpeed
	local t = CFG.RainTop / fall
	local drift = wind * (snowing and 0.6 or lean) * t * 0.5
	local x, z = cam.X + math.cos(a) * r - drift.X, cam.Z + math.sin(a) * r - drift.Z
	local top = cam.Y + CFG.RainTop * rng:NextNumber(0.5, 1)
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -CFG.RainTop * 3, 0), rayParams)
	d.pos = Vector3.new(x, top, z)
	d.endY = hit and hit.Position.Y or (cam.Y - CFG.RainTop * 2)
	d.alive = d.endY < top - 1
	d.phase = rng:NextNumber() * 6.28
end

local function splashAt(pos)
	local s = splashes[splashNext]
	splashNext = splashNext % #splashes + 1
	if s then
		s.t = 0
		s.pos = pos
	end
end

-- Snow where the ground is snowy too (snow pines of Beleth, frosted peaks
-- below the snow line): white, unsaturated ground or Snow/Glacier material.
local snowGround, snowCheckAt = false, 0
local function overSnow(cam)
	local now = os.clock()
	if now < snowCheckAt then return snowGround end
	snowCheckAt = now + CFG.SnowGroundCheck
	local hit = workspace:Raycast(cam, Vector3.new(0, -400, 0), rayParams)
	snowGround = false
	if hit then
		if hit.Material == Enum.Material.Snow or hit.Material == Enum.Material.Glacier then
			snowGround = true
		elseif hit.Instance:IsA("BasePart") then
			local c = hit.Instance.Color
			local lo, hi = math.min(c.R, c.G, c.B), math.max(c.R, c.G, c.B)
			snowGround = lo > 0.78 and hi - lo < 0.12
		end
	end
	return snowGround
end

local rainParts, rainCFs = {}, {}
local function stepRain(dt, w, cam)
	local snowing = cam.Y > CFG.SnowLine or (w.Rain > 0 and overSnow(cam))
	local rain = if snowing then 0 else math.clamp(w.Rain, 0, 1)
	RainAir.step(dt, cam, rain, Sky.flashLevel())
	RainLands.step(dt, cam)
	local want = if not snowing and RainAir.ready() then 0 else math.floor(#drops * math.clamp(w.Rain, 0, 1))
	local fallV = snowing and CFG.SnowSpeed or CFG.RainSpeed
	lean = CFG.RainWindLean + (CFG.RainLocalLean - CFG.RainWindLean) * WindField.localShare(cam.X, cam.Z)
	local vel = Vector3.new(0, -fallV, 0) + wind * (snowing and 0.6 or lean)
	local rot = CFrame.lookAt(Vector3.zero, vel.Unit) * CFrame.Angles(math.pi / 2, 0, 0)
	local n = 0
	local now = os.clock()
	for i, d in ipairs(drops) do
		if i <= want then
			if not d.alive then spawnDrop(d, cam, snowing) end
			if d.alive then
				local p = d.pos + vel * dt
				if snowing then
					p += Vector3.new(math.sin(now * 1.3 + d.phase), 0, math.cos(now * 1.1 + d.phase)) * dt * 1.2
				end
				-- drops that fall far behind the camera are recycled early
				local off = Vector3.new(p.X - cam.X, 0, p.Z - cam.Z)
				if p.Y <= d.endY then
					if not snowing and off.Magnitude < CFG.RainArea * 0.7 then
						splashAt(Vector3.new(p.X, d.endY + 0.05, p.Z))
					end
					d.alive = false
					p = FAR.Position
				elseif off.Magnitude > CFG.RainArea * 1.4 then
					d.alive = false
					p = FAR.Position
				end
				d.pos = p
				n += 1
				rainParts[n] = d.part
				rainCFs[n] = CFrame.new(p) * rot
			end
		elseif d.alive or d.shown then
			d.alive = false
			n += 1
			rainParts[n] = d.part
			rainCFs[n] = FAR
		end
		d.shown = i <= want
	end
	-- splashes: a quick ring that grows and fades
	for _, s in ipairs(splashes) do
		if s.t < CFG.SplashLife then
			s.t += dt
			local k = math.min(1, s.t / CFG.SplashLife)
			local size = 0.3 + k * 1.3
			s.part.Size = Vector3.new(0.05, size, size)
			s.part.Transparency = 0.45 + 0.55 * k
			n += 1
			rainParts[n] = s.part
			rainCFs[n] = CFrame.new(s.pos) * CFrame.Angles(0, 0, math.pi / 2)
		elseif s.t < 90 then
			s.t = 99
			n += 1
			rainParts[n] = s.part
			rainCFs[n] = FAR
		end
	end
	for i = n + 1, #rainParts do
		rainParts[i] = nil
		rainCFs[i] = nil
	end
	if n > 0 then
		workspace:BulkMoveTo(rainParts, rainCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- snow looks different from rain
	if snowing ~= FX.snowing then
		FX.snowing = snowing
		for _, d in ipairs(drops) do
			d.part.Size = snowing and Vector3.new(CFG.FlakeSize, CFG.FlakeSize, CFG.FlakeSize) or CFG.DropSize
			d.part.Color = snowing and Color3.new(1, 1, 1) or CFG.DropColor
			d.part.Transparency = snowing and 0.15 or CFG.DropTransparency
			d.alive = false
		end
	end
end

---------------------------------------------------------------------------
-- Lightning
---------------------------------------------------------------------------
local sounds = {}

local function playOnce(key, delay)
	local cfg = CFG.Sounds[key]
	if not cfg or cfg.Id == "" then return end
	task.delay(delay or 0, function()
		local s = Instance.new("Sound")
		s.SoundId = cfg.Id
		s.Volume = cfg.Volume
		s.Parent = SoundService
		s:Play()
		s.Ended:Once(function() s:Destroy() end)
		task.delay(20, function() if s.Parent then s:Destroy() end end)
	end)
end

-- Thunder of a strike this many studs away, late by the way it has to come.
function FX.thunder(distance)
	playOnce("Thunder", distance / CFG.SoundSpeed)
end

local function onLightning(pos, seed)
	local cam = cameraPos()
	local flat = Vector3.new(pos.X - cam.X, 0, pos.Z - cam.Z).Magnitude
	if flat > CFG.FlashRange then return end
	local strength = math.clamp(1.15 - flat / CFG.FlashRange, 0.15, 1)
	Sky.flash(strength) -- one hard flash that fades: a second one right behind it is a flicker
	if flat < CFG.BoltRange then
		local hit = workspace:Raycast(Vector3.new(pos.X, cam.Y + 1500, pos.Z), Vector3.new(0, -4000, 0), rayParams)
		local foot = hit and hit.Position or Vector3.new(pos.X, cam.Y - 20, pos.Z)
		local r = Random.new(seed)
		local lean = CFG.BoltLean
		LightningBolt.strike(foot + Vector3.new(r:NextNumber(-lean, lean), CFG.BoltHeight, r:NextNumber(-lean, lean)), foot, seed)
	end
	FX.thunder((pos - cam).Magnitude)
end

---------------------------------------------------------------------------
-- Wet ground
---------------------------------------------------------------------------
local terrainColors = {}
local lastWet = -1

local function stepTerrainWet(wet)
	if math.abs(wet - lastWet) < 0.02 then return end
	lastWet = wet
	local t = workspace.Terrain
	for _, name in ipairs(CFG.WetMaterials) do
		local mat = Enum.Material[name]
		local ok = pcall(function()
			terrainColors[name] = terrainColors[name] or t:GetMaterialColor(mat)
			local c = terrainColors[name]
			local k = 1 - CFG.WetDarken * wet
			t:SetMaterialColor(mat, Color3.new(c.R * k, c.G * k, c.B * k))
		end)
		if not ok then terrainColors[name] = nil end
	end
end

local puddles = {} -- pool of parts
local spots = {} -- current spots { pos, size, part }
local scanCenter, scanning = nil, false
local lastPuddleWet = -1

local function hash(x, z)
	local n = math.sin(x * 12.9898 + z * 78.233) * 43758.5453
	return n - math.floor(n)
end

local function scanPuddles(center, feetY)
	scanning = true
	local found = {}
	local cell = CFG.PuddleCell
	local r = CFG.PuddleRadius
	local c0x, c0z = math.floor(center.X / cell), math.floor(center.Z / cell)
	local reach = math.ceil(r / cell)
	local rays = 0
	for dx = -reach, reach do
		for dz = -reach, reach do
			local cx, cz = c0x + dx, c0z + dz
			if dx * dx + dz * dz <= reach * reach and hash(cx, cz) < CFG.PuddleChance then
				local x = (cx + 0.2 + hash(cz, cx) * 0.6) * cell
				local z = (cz + 0.2 + hash(cx + 7, cz - 3) * 0.6) * cell
				local hit = workspace:Raycast(Vector3.new(x, feetY + 30, z), Vector3.new(0, -60, 0), rayParams)
				rays += 1
				if hit and hit.Normal.Y > 0.97 and math.abs(hit.Position.Y - feetY) < 12 and hit.Material ~= Enum.Material.Water then
					-- flat or a little bowl: no neighbour lower than the spot
					local y = hit.Position.Y
					local low = true
					for _, o in ipairs({ { 4, 0 }, { -4, 0 }, { 0, 4 }, { 0, -4 } }) do
						local h2 = workspace:Raycast(Vector3.new(x + o[1], y + 6, z + o[2]), Vector3.new(0, -12, 0), rayParams)
						rays += 1
						if not h2 or h2.Position.Y < y - 0.08 then
							low = false
							break
						end
					end
					if low then
						local grassy = hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.LeafyGrass
						if not grassy or hash(cx * 3, cz * 5) < 0.35 then
							local s = CFG.PuddleSize[1] + (CFG.PuddleSize[2] - CFG.PuddleSize[1]) * hash(cx - 11, cz + 17)
							table.insert(found, { pos = hit.Position, size = s, d = (Vector3.new(x - center.X, 0, z - center.Z)).Magnitude })
						end
					end
				end
				if rays > 60 then
					rays = 0
					task.wait()
					if not started then scanning = false return end
				end
			end
		end
	end
	table.sort(found, function(a, b) return a.d < b.d end)
	for i = Q.Puddles + 1, #found do found[i] = nil end
	spots = found
	for i, p in ipairs(puddles) do
		local s = spots[i]
		if s then
			s.part = p
		else
			p.CFrame = FAR
		end
	end
	scanCenter = center
	lastPuddleWet = -1 -- place the new spots on the next frame
	scanning = false
end

local function stepPuddles(wet)
	local root = localRoot()
	if not root then return end
	local here = root.Position
	local amount = smoothstep(CFG.PuddleMinWet, 1, wet)
	if amount <= 0 then
		if lastPuddleWet ~= 0 then
			for _, p in ipairs(puddles) do p.CFrame = FAR end
			lastPuddleWet = 0
		end
		return
	end
	if not scanning and (not scanCenter or (Vector3.new(here.X - scanCenter.X, 0, here.Z - scanCenter.Z)).Magnitude > 26) then
		task.spawn(scanPuddles, here, here.Y - 3)
	end
	if math.abs(amount - lastPuddleWet) < 0.01 then return end
	lastPuddleWet = amount
	for _, s in ipairs(spots) do
		if s.part then
			local d = s.size * (0.35 + 0.65 * amount)
			s.part.Size = Vector3.new(0.06, d, d * 0.8)
			s.part.CFrame = CFrame.new(s.pos + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, s.size * 1.7, math.pi / 2)
		end
	end
end

---------------------------------------------------------------------------
-- Trees
---------------------------------------------------------------------------
local FOLIAGE_NAMES = { "leaves", "leaf", "crown", "canopy", "foliage" }
local swaying = {} -- [model] = tree record

local function isFoliage(p)
	if p:GetAttribute("Foliage") then return true end
	local n = string.lower(p.Name)
	for _, k in ipairs(FOLIAGE_NAMES) do
		if string.find(n, k, 1, true) then return true end
	end
	return false
end

local function recordTree(m)
	local pivot = m:IsA("Model") and m:GetPivot() or m.CFrame
	local rec = { model = m, pivot = pivot, parts = {}, phase = rng:NextNumber() * 6.28 }
	local list = m:IsA("BasePart") and { m } or m:GetDescendants()
	for _, p in ipairs(list) do
		if p:IsA("BasePart") then
			table.insert(rec.parts, { part = p, rest = p.CFrame, off = pivot:ToObjectSpace(p.CFrame), leaf = isFoliage(p) })
		end
	end
	return rec
end

local function restoreTree(rec)
	local ps, cs = {}, {}
	for _, e in ipairs(rec.parts) do
		if e.part.Parent then
			table.insert(ps, e.part)
			table.insert(cs, e.rest)
		end
	end
	if #ps > 0 then workspace:BulkMoveTo(ps, cs, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- Trees are filed in a coarse grid (cells TreeRadius wide) as they stream in
-- and out, so the refresh reads the 3x3 cells round the player instead of
-- every tagged tree in the world (47,843 trees cost ~50 ms, once a second).
local treeCells = {} -- [cell key] = { [tree] = position }
local treeCellOf = {} -- [tree] = cell key
local treeConns = {}
local function treeKey(cx, cz)
	return (cx + 32768) * 65536 + (cz + 32768)
end
local function fileTree(m)
	if treeCellOf[m] or not (m:IsA("Model") or m:IsA("BasePart")) then return end
	local pos = m:IsA("Model") and m:GetPivot().Position or m.Position
	local k = treeKey(math.floor(pos.X / CFG.TreeRadius), math.floor(pos.Z / CFG.TreeRadius))
	local cell = treeCells[k]
	if not cell then
		cell = {}
		treeCells[k] = cell
	end
	cell[m] = pos
	treeCellOf[m] = k
end
local function unfileTree(m)
	local k = treeCellOf[m]
	if not k then return end
	treeCellOf[m] = nil
	local cell = treeCells[k]
	if cell then cell[m] = nil end
end
local function startTreeIndex()
	table.insert(treeConns, CollectionService:GetInstanceAddedSignal(CFG.TreeTag):Connect(fileTree))
	table.insert(treeConns, CollectionService:GetInstanceRemovedSignal(CFG.TreeTag):Connect(unfileTree))
	task.spawn(function()
		-- the first pass is spread over frames so joining does not hitch
		for i, m in ipairs(CollectionService:GetTagged(CFG.TreeTag)) do
			if not started then return end
			fileTree(m)
			if i % CFG.TreeIndexPerFrame == 0 then task.wait() end
		end
	end)
end
local function stopTreeIndex()
	for _, c in ipairs(treeConns) do c:Disconnect() end
	table.clear(treeConns)
	table.clear(treeCells)
	table.clear(treeCellOf)
end

local function refreshTrees()
	local root = localRoot()
	local here = root and root.Position or cameraPos()
	local near = {}
	local cx, cz = math.floor(here.X / CFG.TreeRadius), math.floor(here.Z / CFG.TreeRadius)
	for dx = -1, 1 do
		for dz = -1, 1 do
			local cell = treeCells[treeKey(cx + dx, cz + dz)]
			if cell then
				for m, pos in pairs(cell) do
					local d = (Vector3.new(pos.X - here.X, 0, pos.Z - here.Z)).Magnitude
					if d < CFG.TreeRadius and m.Parent then table.insert(near, { m = m, d = d }) end
				end
			end
		end
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	local keep = {}
	for i = 1, math.min(#near, Q.Trees) do
		local m = near[i].m
		keep[m] = true
		if not swaying[m] then swaying[m] = recordTree(m) end
	end
	for m, rec in pairs(swaying) do
		if not keep[m] then
			restoreTree(rec)
			swaying[m] = nil
		end
	end
end

local treeParts, treeCFs = {}, {}
local function stepTrees(t, dt)
	local dx, dz = WindField.direction()
	local axis = Vector3.new(dz, 0, -dx) -- horizontal, at right angles to the wind
	local follow = 1 - math.exp(-dt / CFG.TreeLag)
	local n = 0
	for _, rec in pairs(swaying) do
		-- each tree feels the wind where it stands, a moment late (a crown is heavy)
		local p = rec.pivot.Position
		local target = WindField.at(p.X, p.Z) / 10
		rec.k = (rec.k or target) + (target - (rec.k or target)) * follow
		local k = rec.k
		local s = math.sin(t * 1.3 + rec.phase) * 0.6 + math.sin(t * 2.3 + rec.phase * 1.7) * 0.4
		local angle = math.min(CFG.TreeStormMax, (CFG.TreeLean + CFG.TreeSway * s) * k)
		local trunkRot = CFrame.fromAxisAngle(axis, math.rad(angle * 0.5))
		local leafRot = CFrame.fromAxisAngle(axis, math.rad(angle * CFG.FoliageExtra * 0.5 + math.sin(t * 4.1 + rec.phase) * 0.4 * k))
		for _, e in ipairs(rec.parts) do
			n += 1
			treeParts[n] = e.part
			treeCFs[n] = rec.pivot * (e.leaf and leafRot or trunkRot) * e.off
		end
	end
	for i = n + 1, #treeParts do
		treeParts[i] = nil
		treeCFs[i] = nil
	end
	if n > 0 then workspace:BulkMoveTo(treeParts, treeCFs, Enum.BulkMoveMode.FireCFrameChanged) end
end

---------------------------------------------------------------------------
-- Ambient loops
---------------------------------------------------------------------------
local function loop(key)
	local cfg = CFG.Sounds[key]
	if not cfg or cfg.Id == "" then return nil end
	local s = Instance.new("Sound")
	s.Name = "Weather" .. key
	s.SoundId = cfg.Id
	s.Looped = true
	s.Volume = 0
	s.Parent = SoundService
	s:Play()
	return s
end

local function stepSound(w, isDay)
	local function set(key, v)
		local s = sounds[key]
		if s then s.Volume = s.Volume + ((CFG.Sounds[key].Volume * v) - s.Volume) * 0.05 end
	end
	set("Rain", w.Rain)
	set("Wind", WindField.level())
	set("DayBirds", isDay and (1 - w.Rain) or 0)
	set("NightCrickets", (not isDay) and (1 - w.Rain) or 0)
end

---------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------
local function step(dt)
	local w = WeatherData.current()
	local lp = Players.LocalPlayer
	if lp and lp:GetAttribute("InCave") then -- [ElysiumCraft] no weather underground
		w = table.clone(w)
		w.Rain = 0
	end
	local t = os.clock()
	-- wind: feed the shared field, then read it at the camera. The field gives
	-- the rhythm (lulls, gust trains, travelling fronts, calm nights).
	local cam = cameraPos()
	local clock = clockFn and clockFn() or 12
	local d = w.windDir
	WindField.update(w.Wind, w.Gust, math.deg(math.atan2(d.Z, d.X)), clock, dt, cam.X, cam.Z)
	wind = WindField.vector(cam.X, cam.Z)
	workspace.GlobalWind = wind

	stepRain(dt, w, cam)
	stepTerrainWet(w.wet)
	stepPuddles(w.wet)
	stepTrees(t, dt)
	stepSound(w, clock >= 6 and clock < 18)
end

local function autoQuality()
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if not ok or level == 0 then return "Medium" end
	if level <= 3 then return "Low" end
	if level <= 7 then return "Medium" end
	return "High"
end

function FX.wind()
	return wind
end

function FX.start(skySystem)
	if started then return end
	started = true
	Sky = skySystem or require(ReplicatedStorage:WaitForChild("SkySystem"))
	local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime"))
	clockFn = WorldTime.clock
	Q = QUALITY[autoQuality()]
	folder = Instance.new("Folder")
	folder.Name = "ClientWeather"
	folder.Parent = workspace
	buildRain()
	RainAir.setRays(rayParams)
	RainLands.setRays(rayParams)
	RainAir.start(folder)
	RainLands.start(folder)
	for i = 1, Q.Puddles do
		local p = newPart("Puddle", Vector3.new(0.06, 4, 4), CFG.PuddleColor, CFG.PuddleTransparency, Enum.PartType.Cylinder)
		p.Reflectance = CFG.PuddleReflectance
		p.Material = Enum.Material.Glass
		p.CFrame = FAR
		p.Parent = folder
		puddles[i] = p
	end
	for key in pairs(CFG.Sounds) do
		if key ~= "Thunder" then sounds[key] = loop(key) end
	end

	startTreeIndex()
	-- the rain should land on the world, not on players, grass or itself
	task.spawn(function()
		while started do
			local list = { folder }
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.Character then table.insert(list, plr.Character) end
			end
			for _, n in ipairs({ "ClientGrass", "ClientMist" }) do
				local f = workspace:FindFirstChild(n)
				if f then table.insert(list, f) end
			end
			rayParams.FilterDescendantsInstances = list
			refreshTrees()
			task.wait(1)
		end
	end)

	task.spawn(function()
		local remotes = ReplicatedStorage:WaitForChild("WorldRemotes", 60)
		local ev = remotes and remotes:WaitForChild("Lightning", 30)
		if ev then ev.OnClientEvent:Connect(onLightning) end
	end)

	RunService:BindToRenderStep("ElysiumWeather", Enum.RenderPriority.Camera.Value + 4, step)
end

function FX.stop()
	if not started then return end
	started = false
	RunService:UnbindFromRenderStep("ElysiumWeather")
	for _, rec in pairs(swaying) do restoreTree(rec) end
	table.clear(swaying)
	stopTreeIndex()
	RainLands.stop()
	RainAir.stop()
	RainMesh.free()
	for _, s in pairs(sounds) do s:Destroy() end
	table.clear(sounds)
	if folder then folder:Destroy() end
	table.clear(drops)
	table.clear(splashes)
	table.clear(puddles)
	stepTerrainWet(0)
end

return FX
