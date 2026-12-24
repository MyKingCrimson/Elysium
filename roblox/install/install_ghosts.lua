-- Elysium: Ghosts installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[GhostsInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.DashGhosts', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the fading copies of the body a dash leaves behind; client only, looks only.
-- Dependencies: ObjectPool, QualityService, AnimConfig (colours).
-- Public: DashGhosts.dash(char, kind, arriveAt?), DashGhosts.stats() -> { live, parts, made }.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService"))
local HUE = require(ReplicatedStorage:WaitForChild("AnimConfig")).Hue

local CFG = {
	Life = 0.32, -- seconds from the first look to nothing
	Gap = 0.06, -- between two copies of one dash
	Transparency = 0.45,
	BlinkTransparency = 0.3,
	Near = 50, -- studs from the camera; beyond it one copy of the largest parts
	Far = 120, -- nothing beyond this
	FarParts = 10,
	BehindCamera = 14, -- closer than this a copy is made even when it is out of view
	PartsPerFrame = 90, -- the rest waits for the next frame...
	MaxWait = 0.05, -- ...and is dropped when it is this late (the body has moved on)
	SmallestPart = 0.3, -- longest side in studs; rivets and buckles do not show in a copy
	SparePerShape = 48, -- pooled copies kept of one mesh
	-- per quality level: copies per dash, bodies shown at once, parts per body
	Quality = {
		[0] = { copies = 1, live = 6, parts = 10 },
		[1] = { copies = 2, live = 12, parts = 16 },
		[2] = { copies = 3, live = 18, parts = 28 },
		[3] = { copies = 3, live = 24, parts = 40 },
	},
}

type Outer = { part: BasePart, mesh: SpecialMesh?, key: string?, cover: BasePart? }
type Body = { outer: { Outer }?, links: { RBXScriptConnection } }
type Wish = { char: Model, root: BasePart, at: number, index: number, own: boolean, blink: boolean, dist: number }
type Copy = { inst: BasePart, key: string? }
type Ghost = { copies: { Copy }, born: number, from: number }

local DashGhosts = {}
local bodies: { [Model]: Body } = {}
local pools: { [string]: any } = {}
local wishes: { Wish } = {}
local ghosts: { Ghost } = {}
local parts, made = 0, 0
local beat: RBXScriptConnection? = nil

local folder = Instance.new("Folder")
folder.Name = "DashGhosts"
folder.Parent = workspace

---------------------------------------------------------------------------
-- What of a body can be seen from outside. Worked out once per body, again
-- when a part comes or goes (weapon, armour, hair).
---------------------------------------------------------------------------
-- Parts with the same key can take each other's place. nil: a shape that cannot be shared.
local function shapeKey(part: BasePart, mesh: SpecialMesh?): string?
	if mesh then return "S" .. mesh.MeshType.Name .. mesh.MeshId end
	if part:IsA("MeshPart") then
		return if part.MeshId ~= "" then "M" .. part.MeshId .. tostring(part.DoubleSided) else nil
	end
	if part:IsA("Part") then return "P" .. part.Shape.Name end
	return if part:IsA("WedgePart") or part:IsA("CornerWedgePart") then part.ClassName else nil
end

local function longest(size: Vector3): number
	return math.max(size.X, size.Y, size.Z)
end

local function volume(size: Vector3): number
	return size.X * size.Y * size.Z
end

-- Whether `inner` lies wholly in the box of `outer`, and that box fits it closely
-- (so a cape or a wide skirt never counts as covering a body).
local function covers(outer: BasePart, inner: BasePart): boolean
	if volume(outer.Size) > volume(inner.Size) * 2.2 then return false end
	local half = outer.Size / 2 + Vector3.new(0.02, 0.02, 0.02)
	local rel = outer.CFrame:ToObjectSpace(inner.CFrame)
	local s = inner.Size / 2
	local x, y, z = rel.XVector * s.X, rel.YVector * s.Y, rel.ZVector * s.Z
	local p = rel.Position
	return math.abs(p.X) + math.abs(x.X) + math.abs(y.X) + math.abs(z.X) <= half.X
		and math.abs(p.Y) + math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y) <= half.Y
		and math.abs(p.Z) + math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z) <= half.Z
end

local function findOuter(char: Model): { Outer }
	local list: { Outer } = {}
	for _, part in char:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and longest(part.Size) >= CFG.SmallestPart then
			local mesh = part:FindFirstChildOfClass("SpecialMesh")
			table.insert(list, { part = part, mesh = mesh, key = shapeKey(part, mesh) })
		end
	end
	table.sort(list, function(a, b)
		return longest(a.part.Size) > longest(b.part.Size)
	end)
	for _, inner in list do
		-- the head always stays: a helm or hair may leave the face open.
		-- A SpecialMesh draws at its own size, so its part's box says nothing.
		if inner.part.Name == "Head" or inner.mesh then continue end
		for _, outer in list do
			-- larger only, so two equal parts never hide each other
			if outer.mesh == nil and volume(outer.part.Size) > volume(inner.part.Size) * 1.01 and covers(outer.part, inner.part) then
				inner.cover = outer.part
				break
			end
		end
	end
	return list
end

local function forget(char: Model)
	local body = bodies[char]
	if not body then return end
	bodies[char] = nil
	for _, link in body.links do link:Disconnect() end
end

local function outerOf(char: Model): { Outer }
	local body = bodies[char]
	if not body then
		local fresh: Body = { outer = nil, links = {} }
		local function changed(inst: Instance)
			if inst:IsA("BasePart") then fresh.outer = nil end
		end
		fresh.links = {
			char.DescendantAdded:Connect(changed),
			char.DescendantRemoving:Connect(changed),
			char.AncestryChanged:Connect(function()
				if not char:IsDescendantOf(workspace) then forget(char) end
			end),
		}
		bodies[char] = fresh
		body = fresh
	end
	local outer = body.outer or findOuter(char)
	body.outer = outer
	return outer
end

local function visible(part: BasePart): boolean
	return part.Transparency < 0.9
end

---------------------------------------------------------------------------
-- Copies
---------------------------------------------------------------------------
local function strip(part: BasePart): BasePart
	local copy = part:Clone()
	for _, child in copy:GetChildren() do
		if not child:IsA("DataModelMesh") then child:Destroy() end
	end
	local mesh = copy:FindFirstChildOfClass("SpecialMesh")
	if mesh then mesh.TextureId = "" end
	copy.Name = "Ghost"
	copy.Anchored = true
	copy.CanCollide, copy.CanQuery, copy.CanTouch = false, false, false
	copy.CastShadow = false
	copy.LocalTransparencyModifier = 0
	if copy:IsA("MeshPart") then copy.TextureID = "" end
	made += 1
	return copy
end

local function take(outer: Outer): BasePart
	local key = outer.key
	if not key then return strip(outer.part) end
	local pool = pools[key]
	if not pool then
		local template = strip(outer.part)
		pool = ObjectPool.new(function(): Instance
			made += 1
			return template:Clone()
		end, CFG.SparePerShape)
		pools[key] = pool
	end
	return pool:take() :: BasePart
end

local function release(ghost: Ghost)
	for _, copy in ghost.copies do
		if copy.key then pools[copy.key]:give(copy.inst) else copy.inst:Destroy() end
	end
	parts -= #ghost.copies
end

-- Copies the body as it stands now. Returns how many parts that took.
local function make(wish: Wish, limit: number): number
	local color = if wish.blink then HUE.tide else HUE.fog
	local material = if wish.blink then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local from = if wish.blink then CFG.BlinkTransparency else CFG.Transparency
	local copies: { Copy } = {}
	for _, outer in outerOf(wish.char) do
		if #copies >= limit then break end
		local part = outer.part
		local cover = outer.cover
		if visible(part) and not (cover and visible(cover)) then
			local inst = take(outer)
			if inst.Size ~= part.Size then inst.Size = part.Size end
			if outer.mesh then
				local mesh = inst:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
				mesh.Scale, mesh.Offset = outer.mesh.Scale, outer.mesh.Offset
			end
			inst.Color = color
			inst.Material = material
			inst.Transparency = from
			inst.CFrame = part.CFrame
			inst.Parent = folder
			table.insert(copies, { inst = inst, key = outer.key })
		end
	end
	table.insert(ghosts, { copies = copies, born = os.clock(), from = from })
	parts += #copies
	return #copies
end

---------------------------------------------------------------------------
-- One loop, connected only while something waits or fades
---------------------------------------------------------------------------
-- Your own dash first, then the first copy of every other dash, then the nearest.
local function before(a: Wish, b: Wish): boolean
	if a.own ~= b.own then return a.own end
	if a.index ~= b.index then return a.index < b.index end
	return a.dist < b.dist
end

-- Whether this copy would be seen; also notes how far off it is.
local function worthIt(wish: Wish, camera: Camera): boolean
	if not wish.char.Parent or not wish.root.Parent then return false end
	local to = wish.root.Position - camera.CFrame.Position
	wish.dist = to.Magnitude
	if wish.own then return true end
	if wish.dist > CFG.Far then return false end
	if wish.dist > CFG.Near and wish.index > 1 and not wish.blink then return false end
	return wish.dist < CFG.BehindCamera or to:Dot(camera.CFrame.LookVector) > 0
end

local function fade(now: number)
	local kept = 0
	for i, ghost in ghosts do
		local u = (now - ghost.born) / CFG.Life
		if u >= 1 then
			release(ghost)
			ghosts[i] = nil :: any
		else
			local transparency = 1 - (1 - ghost.from) * (1 - u) * (1 - u) -- quad out
			for _, copy in ghost.copies do copy.inst.Transparency = transparency end
			kept += 1
			if kept ~= i then
				ghosts[kept], ghosts[i] = ghost, nil :: any
			end
		end
	end
end

local function step()
	local now = os.clock()
	fade(now)
	local camera = workspace.CurrentCamera
	local due: { Wish } = {}
	for i = #wishes, 1, -1 do
		local wish = wishes[i]
		if now >= wish.at then
			if camera and (wish.own or now - wish.at <= CFG.MaxWait) and worthIt(wish, camera) then
				table.insert(due, wish)
			else
				table.remove(wishes, i)
			end
		end
	end
	table.sort(due, before)
	local quality = CFG.Quality[QualityService.GetLevel()]
	local spent = 0
	for _, wish in due do
		if spent >= CFG.PartsPerFrame then break end
		table.remove(wishes, table.find(wishes, wish))
		if wish.own or #ghosts < quality.live then
			local near = wish.own or wish.dist <= CFG.Near
			spent += make(wish, if near then quality.parts else math.min(quality.parts, CFG.FarParts))
		end
	end
	if beat and #wishes == 0 and #ghosts == 0 then
		beat:Disconnect()
		beat = nil
	end
end

-- Leaves the copies of one dash. arriveAt: seconds until a blink's body stands at the far end.
function DashGhosts.dash(char: Model, kind: string, arriveAt: number?)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then return end
	local now = os.clock()
	local own = Players.LocalPlayer ~= nil and char == Players.LocalPlayer.Character
	local blink = kind == "blink"
	-- a blink always shows both ends: that is how an opponent reads it
	local count = if blink then 2 else math.min(CFG.Quality[QualityService.GetLevel()].copies, if kind == "charge" then 2 else 3)
	for index = 1, count do
		local wait = (index - 1) * (if blink then arriveAt or CFG.Gap else CFG.Gap)
		table.insert(wishes, { char = char, root = root, at = now + wait, index = index, own = own, blink = blink, dist = 0 })
	end
	if not beat then beat = RunService.Heartbeat:Connect(step) end
end

function DashGhosts.stats(): { live: number, parts: number, made: number }
	return { live = #ghosts, parts = parts, made = made }
end

return DashGhosts
]=] })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.CombatClient', hunks = { { [=[
local afterimages, fovKick
]=], [=[
local fovKick
]=] }, { [=[
---------------------------------------------------------------------------
-- Dash effects
---------------------------------------------------------------------------
local ghostFolder = Instance.new("Folder")
ghostFolder.Name = "DashGhosts"
ghostFolder.Parent = workspace

-- A fading copy of the body left behind along the dash.
local function ghost(char, color, transparency)
	local fade = {}
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 0.9 then
			local g = part:Clone()
			for _, c in ipairs(g:GetChildren()) do
				if not (c:IsA("SpecialMesh") or c:IsA("DataModelMesh")) then c:Destroy() end
			end
			g.Anchored = true
			g.CanCollide, g.CanQuery, g.CanTouch = false, false, false
			g.CastShadow = false
			g.Material = color and Enum.Material.Neon or Enum.Material.SmoothPlastic
			g.Color = color or ACFG.Hue.fog
			g.Transparency = transparency or 0.45
			if g:IsA("MeshPart") then g.TextureID = "" end
			g.CFrame = part.CFrame
			g.Parent = ghostFolder
			table.insert(fade, g)
		end
	end
	local info = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, g in ipairs(fade) do
		TweenService:Create(g, info, { Transparency = 1 }):Play()
	end
	task.delay(0.35, function()
		for _, g in ipairs(fade) do g:Destroy() end
	end)
end

afterimages = function(char, kind)
	if kind == "blink" then
		-- a trail at the start and at the end of the step
		local def = ACFG.Dash.Kinds.blink
		local color = ACFG.Hue.tide
		ghost(char, color, 0.3)
		playSound(ACFG.Sounds.Blink, char:FindFirstChild("HumanoidRootPart"))
		task.delay((def.teleportAt + 1) / FPS, function()
			if char.Parent then ghost(char, color, 0.3) end
		end)
		return
	end
	for i = 0, (kind == "charge" and 1 or 2) do
		task.delay(i * 0.06, function()
			if char.Parent then ghost(char) end
		end)
	end
end

]=], [=[
---------------------------------------------------------------------------
-- Camera feel
---------------------------------------------------------------------------
]=] }, { [=[
	afterimages(char, kind)
]=], [=[
	GHOSTS.dash(char, kind, def.teleportAt and (def.teleportAt + 1) / FPS)
	if kind == "blink" then playSound(ACFG.Sounds.Blink, char:FindFirstChild("HumanoidRootPart")) end
]=] }, { [=[
local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
]=], [=[
local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
local GHOSTS = require(ReplicatedStorage:WaitForChild("DashGhosts"))
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("GhostsInstallBackup") or Instance.new("Folder")
backup.Name = "GhostsInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("GhostsInstallReport") or Instance.new("StringValue")
rv.Name = "GhostsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[GhostsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

