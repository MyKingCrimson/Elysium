-- Elysium: Ringbearers — Alchemy: flowers in the world and picking them (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "AlchemyClient".
--
-- Asks AlchemyServer for the flower sites of the 256-stud cells around the player ("Cells"),
-- draws the plants near the camera from pooled parts (ReplicatedStorage.Alchemy.FlowerParts
-- templates, see AlchemyData.newPart), and keeps ONE ProximityPrompt on the nearest open site:
-- hold E to pick. A pick asks the server ("Pick"); on success the site disappears for this
-- player until it regrows, petals fly and a notice says what went into the pack.
-- Everyone who picks kneels: the server stamps the character attribute AlchemyPick and every
-- client plays the kneel-and-pick pose through the CharacterLayers "pick" layer.
--
-- Budget: plants are anchored, no collision / query / touch / shadow, drawn only within
-- CFG.ViewRadius, placed once when they come into view (no per-frame work per plant).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local folder = ReplicatedStorage:WaitForChild("Alchemy")
local A = require(folder:WaitForChild("AlchemyData"))
local F = A.Flowers
local CFG = A.CFG
local remote = folder:WaitForChild("AlchemyRemote")
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers"))
local VFX = require(folder:WaitForChild("AlchemyVFX"))

local WorldTime
pcall(function() WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime", 10)) end)
local UI
pcall(function() UI = require(ReplicatedStorage:WaitForChild("ElysiumUI", 10)) end)
-- the grass keeps short and sparse around a shown site (GrassSystem.clear), so flowers are not drowned
local Grass
pcall(function() Grass = require(ReplicatedStorage:WaitForChild("GrassSystem", 10)) end)

local C = {
	Refresh = 1.0, -- seconds between cell checks
	Show = 0.25, -- seconds between show / hide passes
	Prompt = 0.12, -- seconds between nearest-site checks
	PromptReach = 9, -- studs: the prompt follows the nearest site within this
	WaitRetry = 2, -- the server's site index is not ready yet
	Petals = 9,
	Clear = { More = 0.3, Tall = 2.6, ForLow = 0.8, Print = 1.7 }, -- studs of short grass round a plant past its leaves, more the lower it is; round a print
	Far = { From = 70, Back = 66.5 }, -- studs: one light part per plant from here on, and near parts again from here (the effects let go at 66)
	Rise = 0.6, -- seconds a plant needs to come up at the edge of sight, and to sink again
	-- the kneel-and-pick pose (WeaponAnims angles, degrees, parent space); tuned in Play
	Pose = {
		kneel = {
			R = { -8, 0, 0 }, W = { 18, 0, 0 }, N = { 14, 0, 0 },
			RH = { -15, 0, 0 }, RK = { -100, 0, 0 },
			LH = { 85, 0, 0 }, LK = { -85, 0, 0 },
			RS = { 45, 0, 8 }, RE = { 25, 0, 0 },
			LS = { 10, 0, -10 }, LE = { 30, 0, 0 },
		},
		reach = { RS = { 70, 0, 6 }, RE = { 8, 0, 0 }, RW = { -20, 0, 0 } },
		pluck = { RS = { 40, 0, 4 }, RE = { 70, 0, 0 }, RW = { 10, 0, 0 } },
		Drop = 1.0, -- studs the body sinks while kneeling
		In = 0.22, Out = 0.3, -- fade seconds
	},
}

local plantsFolder = Instance.new("Folder")
plantsFolder.Name = "AlchemyFlowers"
plantsFolder.Parent = workspace

local function serverNow() return workspace:GetServerTimeNow() end

---------------------------------------------------------------------------
-- Sites
---------------------------------------------------------------------------
local cells = {} -- [key] = { ids = {...} } | "pending"
local sites = {} -- [id] = { id, f, pos, n, seed, admin, gone, shown, parts }
local waitUntil = 0

local pool = {} -- ["<flower>_<Part>"] = { parts }

local function takePart(id, name, scale)
	local key = id .. "_" .. name
	local list = pool[key]
	local p = list and table.remove(list)
	if p then
		local spec = name == "Far" and F[id].far or F[id].parts[name]
		local size = spec.size * scale
		if not A.partTemplate(id, name) and name == "Stem" then size = Vector3.new(0.12, size.Y, 0.12) * scale end
		p.Size = size
		return p
	end
	return A.newPart(id, name, scale)
end

local function giveBack(id, p)
	local key = id .. "_" .. p.Name
	pool[key] = pool[key] or {}
	p.Parent = nil
	table.insert(pool[key], p)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function groundAt(x, y, z)
	local hit = workspace:Raycast(Vector3.new(x, y + 3, z), Vector3.new(0, -7, 0), rayParams)
	return hit and hit.Position.Y or y
end

-- the parts of a site for near or far: { part, its place } in s.parts; the same plants in the same places
local FAR = { "Far" }
local function dress(s, far)
	if far and not A.partTemplate(s.f, "Far") then far = false end -- before the new models: near parts everywhere
	if s.parts and s.far == far then return end
	for _, q in ipairs(s.parts or {}) do giveBack(s.f, q[1]) end
	s.far = far
	s.parts = {}
	s.byPart = { Stem = {}, Bloom = {}, Heart = {}, Far = {} }
	for _, r in ipairs(s.roots) do
		for _, name in ipairs(far and FAR or A.PartOrder) do
			local p = takePart(s.f, name, r.scale)
			if p then
				local at = A.partCFrame(s.f, name, r.cf, r.scale)
				p.CFrame = at - Vector3.new(0, s.down or 0, 0)
				p.Parent = plantsFolder
				table.insert(s.parts, { p, at })
				table.insert(s.byPart[name], p)
			end
		end
	end
end

local moving = {} -- sites on their way up or down
local function showSite(s, far)
	if s.shown then
		if s.sinks then s.sinks = false end
		if s.far ~= far and not s.vfx then dress(s, far) end
		return
	end
	s.shown = true
	s.roots = {}
	s.clears = {}
	s.top = 0
	local f = F[s.f]
	local exclude = { plantsFolder }
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl.Character then table.insert(exclude, pl.Character) end
	end
	rayParams.FilterDescendantsInstances = exclude
	for _, plant in ipairs(A.plantsOf(s)) do
		local x, z = s.pos.X + plant.dx, s.pos.Z + plant.dz
		local y = groundAt(x, s.pos.Y, z)
		if math.abs(y - s.pos.Y) > 2 then y = s.pos.Y end
		local root = CFrame.new(x, y - 0.05, z) * CFrame.Angles(0, plant.yaw, 0)
		table.insert(s.roots, { cf = root, scale = plant.scale })
		s.top = math.max(s.top, f.height * plant.scale)
		if Grass and Grass.clear then
			local r = C.Clear.Print
			if f.vfx ~= "Step" then r = f.reach * plant.scale + C.Clear.More + C.Clear.ForLow * math.max(0, C.Clear.Tall - f.height * plant.scale) end
			table.insert(s.clears, Grass.clear(root.Position, r, f.low == true))
		end
	end
	s.up = s.admin and 1 or 0
	s.down = (1 - s.up) * (s.top + 0.3)
	dress(s, far)
	if s.up < 1 then moving[s] = true end
end

local function detachVFX(s)
	if s.vfx then
		s.vfx:destroy()
		s.vfx = nil
	end
end

local function hideSite(s)
	if not s.shown then return end
	detachVFX(s)
	moving[s] = nil
	s.sinks = false
	if s.clears and Grass then
		for _, id in ipairs(s.clears) do Grass.unclear(id) end
	end
	s.clears = nil
	s.shown = false
	for _, q in ipairs(s.parts) do giveBack(s.f, q[1]) end
	s.parts = nil
end

-- plants at the edge of sight come out of the ground and go back into it; they never blink on and off
local function rise(dt)
	for s in pairs(moving) do
		s.up = math.clamp(s.up + (s.sinks and -dt or dt) / C.Rise, 0, 1)
		s.down = (1 - s.up * s.up * (3 - 2 * s.up)) * (s.top + 0.3)
		for _, q in ipairs(s.parts) do q[1].CFrame = q[2] - Vector3.new(0, s.down, 0) end
		if s.up >= 1 then
			moving[s] = nil
		elseif s.up <= 0 and s.sinks then
			hideSite(s)
		end
	end
end

local function dropCell(key)
	local c = cells[key]
	if type(c) == "table" then
		for _, id in ipairs(c.ids) do
			local s = sites[id]
			if s then
				hideSite(s)
				sites[id] = nil
			end
		end
	end
	cells[key] = nil
end

local function addCell(key, data)
	local ids = {}
	for _, r in ipairs(data.rows or {}) do
		local id = r[1]
		if F[r[2]] then
			local old = sites[id]
			if old then hideSite(old) end
			sites[id] = {
				id = id, f = r[2], pos = Vector3.new(r[3], r[4], r[5]), n = r[6], seed = r[7], admin = r[8] == true,
				gone = data.gone and data.gone[id] or nil, shown = false,
			}
			table.insert(ids, id)
		end
	end
	cells[key] = { ids = ids }
end

local function focus()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then return root.Position end
	local cam = workspace.CurrentCamera
	return cam and cam.Focus.Position
end

local function refreshCells()
	local p = focus()
	if not p or os.clock() < waitUntil then return end
	local cx, cz = A.cellOf(p.X, p.Z)
	local want, ask = {}, {}
	for dx = -CFG.CellReach, CFG.CellReach do
		for dz = -CFG.CellReach, CFG.CellReach do
			local key = A.cellKey(cx + dx, cz + dz)
			want[key] = true
			if cells[key] == nil then
				cells[key] = "pending"
				table.insert(ask, key)
			end
		end
	end
	-- forget cells two away (keeps a margin so walking along a border does not thrash)
	for key in pairs(cells) do
		if not want[key] then
			local kx, kz = string.match(key, "^(%-?%d+):(%-?%d+)$")
			if math.max(math.abs(tonumber(kx) - cx), math.abs(tonumber(kz) - cz)) > CFG.CellReach + 1 then dropCell(key) end
		end
	end
	if #ask == 0 then return end
	local ok, out = pcall(function() return remote:InvokeServer("Cells", ask) end)
	if not ok or type(out) ~= "table" or out.wait then
		for _, key in ipairs(ask) do if cells[key] == "pending" then cells[key] = nil end end
		waitUntil = os.clock() + C.WaitRetry
		return
	end
	for _, key in ipairs(ask) do
		if out[key] then addCell(key, out[key]) elseif cells[key] == "pending" then cells[key] = nil end
	end
end

-- Admin "grow" and the like bump the remote's Version: ask again for everything.
remote:GetAttributeChangedSignal("Version"):Connect(function()
	for key in pairs(cells) do dropCell(key) end
end)

local function openNow(s, state)
	if s.admin then return true end
	local f = F[s.f]
	-- Unstill Rose: only while the player is still growing (Alchemy XP lately)
	if f.vfx == "Unstill" and (player:GetAttribute("AlchemyUnstillUntil") or 0) < serverNow() then return false end
	return A.isOpen(f, state)
end

-- A new Alchemy level can reveal lore blooms: ask the server for the cells again.
player:GetAttributeChangedSignal(CFG.Skill .. "Level"):Connect(function()
	for key in pairs(cells) do dropCell(key) end
end)

local function showPass()
	local p = focus()
	if not p then return end
	local state = WorldTime and WorldTime.state() or nil
	local t = serverNow()
	local r2 = CFG.ViewRadius * CFG.ViewRadius
	for _, s in pairs(sites) do
		if s.gone and s.gone <= t then s.gone = nil end
		local d = s.pos - p
		local d2 = d.X * d.X + d.Z * d.Z
		if not s.gone and openNow(s, state) and d2 < r2 then
			local line = (s.shown and s.far) and C.Far.Back or C.Far.From
			showSite(s, d2 > line * line)
			if s.up < 1 then moving[s] = true end
		elseif s.shown and not s.gone and d2 < (CFG.ViewRadius + 60) ^ 2 then
			detachVFX(s)
			s.sinks = true
			moving[s] = true
		else
			hideSite(s)
		end
	end
end

---------------------------------------------------------------------------
-- The prompt
---------------------------------------------------------------------------
local anchor = Instance.new("Part")
anchor.Name = "PickPrompt"
anchor.Size = Vector3.new(0.2, 0.2, 0.2)
anchor.Transparency = 1
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Parent = plantsFolder
local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Pick"
prompt.HoldDuration = CFG.HoldSeconds
prompt.MaxActivationDistance = C.PromptReach
prompt.RequiresLineOfSight = false
prompt.KeyboardKeyCode = Enum.KeyCode.E
prompt.Enabled = false
prompt.Parent = anchor

local target -- the site the prompt is on
local busy = false

local function promptPass()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or busy then
		prompt.Enabled = false
		target = nil
		return
	end
	local best, bestD = nil, C.PromptReach
	for _, s in pairs(sites) do
		if s.shown and not s.sinks then
			local d = (s.pos - root.Position).Magnitude
			if d < bestD then best, bestD = s, d end
		end
	end
	if best ~= target then
		target = best
		if best then
			local f = F[best.f]
			anchor.Position = best.pos + Vector3.new(0, math.clamp(best.top * 0.7, 1, 2), 0)
			prompt.ObjectText = ("%s  ·  Alchemy %d"):format(f.name, f.level)
		end
	end
	prompt.Enabled = target ~= nil
end

---------------------------------------------------------------------------
-- Feedback: petals and notices
---------------------------------------------------------------------------
local function petals(s)
	local f = F[s.f]
	local color = f.parts.Bloom.color
	local origin = s.pos + Vector3.new(0, math.max(0.6, s.top * 0.7), 0)
	for i = 1, C.Petals do
		local p = Instance.new("Part")
		p.Size = Vector3.new(0.22, 0.04, 0.16)
		p.Color = (i % 3 == 0) and f.parts.Heart.color or color
		p.Material = f.parts.Bloom.glow > 0 and Enum.Material.Neon or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		local a = (i / C.Petals) * math.pi * 2 + math.random() * 0.5
		p.CFrame = CFrame.new(origin) * CFrame.Angles(math.random() * 6, a, math.random() * 6)
		p.Parent = plantsFolder
		local to = origin + Vector3.new(math.cos(a) * 1.8, 1.4 + math.random() * 1.2, math.sin(a) * 1.8)
		local tw = TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(to) * CFrame.Angles(math.random() * 6, a * 2, math.random() * 6),
			Transparency = 1,
		})
		tw:Play()
		task.delay(0.75, function() p:Destroy() end)
	end
end

local function notice(title, detail, kind)
	if UI and UI.toast then
		pcall(UI.toast, "alchemy", title, detail, kind, 2.5)
	end
end

---------------------------------------------------------------------------
-- The kneel-and-pick pose (every character with a fresh AlchemyPick attribute)
---------------------------------------------------------------------------
local posing = {} -- [char] = { t0, holding }
local lastStamp = setmetatable({}, { __mode = "k" }) -- [char] = attribute value already played

local function lerpPose(a, b, e)
	local out = {}
	for k, v in pairs(a) do out[k] = v end
	for k, v in pairs(b) do
		local f = a[k] or { 0, 0, 0 }
		out[k] = { f[1] + (v[1] - f[1]) * e, f[2] + (v[2] - f[2]) * e, f[3] + (v[3] - f[3]) * e }
	end
	return out
end

local function smooth(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end

local function startPose(char, holding)
	local st = posing[char]
	if st and not holding and st.holding then
		st.holding = false
		st.t0 = os.clock()
		st.fromW = st.w or 0
		return
	end
	posing[char] = { t0 = os.clock(), holding = holding, fromW = st and st.w or 0, w = st and st.w or 0 }
end

local function stopPose(char)
	local st = posing[char]
	if st then
		st.holding = false
		st.cancel = true
		st.t0 = os.clock()
	end
end

-- the held weapon is put away while kneeling (it fades out instead of pointing at the sky)
local function setHeld(char, st, w)
	local hide = math.clamp((w - 0.2) / 0.35, 0, 1)
	if st.hide == hide then return end
	st.hide = hide
	local m = char:FindFirstChild("EquippedWeapon")
	if not m then return end
	if not st.held or st.heldModel ~= m then
		st.heldModel = m
		st.held = {}
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then table.insert(st.held, d) end
		end
	end
	for _, d in ipairs(st.held) do d.LocalTransparencyModifier = hide end
end

local function poseStep()
	-- other players' picks (and our own, the first time the stamp is seen)
	for _, pl in ipairs(Players:GetPlayers()) do
		local char = pl.Character
		if char then
			local stamp = char:GetAttribute("AlchemyPick")
			if stamp and stamp ~= lastStamp[char] then
				lastStamp[char] = stamp
				local at = tonumber(string.match(stamp, "@([%d%.]+)$"))
				if at and serverNow() - at < 1 and pl ~= player then startPose(char, false) end
			end
		end
	end
	local P = C.Pose
	for char, st in pairs(posing) do
		local s = char.Parent and LAYERS.get(char)
		if not s then
			posing[char] = nil
		else
			local t = os.clock() - st.t0
			local pose, w
			if st.cancel then
				w = st.w * (1 - smooth(t / P.Out))
				pose = s.pick or P.kneel
				if t >= P.Out then w = 0 end
			elseif st.holding then
				-- crouching while E is held: half way down
				w = st.fromW + (0.55 - st.fromW) * smooth(t / P.In)
				pose = P.kneel
			else
				local dur = CFG.PickSeconds
				local rise = math.max(0, t - dur)
				w = (st.fromW + (1 - st.fromW) * smooth(t / P.In)) * (1 - smooth(rise / P.Out))
				local a = t / dur
				if a < 0.45 then
					pose = lerpPose(P.kneel, P.reach, smooth(a / 0.45))
				elseif a < 0.75 then
					pose = lerpPose(lerpPose(P.kneel, P.reach, 1), P.pluck, smooth((a - 0.45) / 0.3))
				else
					pose = lerpPose(P.kneel, P.pluck, 1)
				end
				if rise >= P.Out then w = 0 end
			end
			st.w = w
			setHeld(char, st, w)
			s.pick = pose
			s.pickW = w
			s.pickDrop = P.Drop * w
			if w <= 0 and not st.holding then
				s.pickW = 0
				s.pickDrop = 0
				posing[char] = nil
			end
		end
	end
end

---------------------------------------------------------------------------
-- Picking
---------------------------------------------------------------------------
prompt.PromptButtonHoldBegan:Connect(function()
	if player.Character and target then startPose(player.Character, true) end
end)
prompt.PromptButtonHoldEnded:Connect(function()
	-- also fires when the hold completes: let Triggered take over first
	task.delay(0.1, function()
		local char = player.Character
		local st = char and posing[char]
		if st and st.holding and not busy then stopPose(char) end
	end)
end)

prompt.Triggered:Connect(function()
	local s = target
	local char = player.Character
	if not s or busy or not char then return end
	busy = true
	prompt.Enabled = false
	local ok, done, info = pcall(function() return remote:InvokeServer("Pick", s.id) end)
	if ok and done and type(info) == "table" then
		startPose(char, false)
		lastStamp[char] = char:GetAttribute("AlchemyPick")
		s.gone = info.untilT
		petals(s)
		hideSite(s)
		local f = F[info.flower] or F[s.f]
		local title = ("+%d %s"):format(info.n, f.name)
		local detail = ("+%d Alchemy XP%s"):format(math.floor(info.xp + 0.5), info.fine and "  ·  a fine bloom" or "")
		if info.full then detail ..= "  ·  your pack is full" end
		if info.watched then detail ..= "  ·  the Inquisition will hear of this" end
		notice(title, detail, info.fine and "hope" or nil)
		task.wait(CFG.PickSeconds)
	else
		stopPose(char)
		local why = ok and info or nil
		if type(why) == "string" then notice("Alchemy", why, "warn") end
		task.wait(0.3)
	end
	busy = false
	target = nil
end)

---------------------------------------------------------------------------
-- Loops
---------------------------------------------------------------------------
task.spawn(function()
	while true do
		pcall(refreshCells)
		task.wait(C.Refresh)
	end
end)

task.spawn(function()
	while true do
		showPass()
		task.wait(C.Show)
	end
end)

task.spawn(function()
	while true do
		promptPass()
		task.wait(C.Prompt)
	end
end)

RunService.RenderStepped:Connect(poseStep)

-- Rare blooms' VFX: attached to shown rare sites within AlchemyVFX.CFG.Glow, updated every frame.
local vfxClock = 0
RunService.Heartbeat:Connect(function(dt)
	local p = focus()
	if not p then return end
	local now = os.clock()
	vfxClock += dt
	local scan = vfxClock > 0.25
	if scan then vfxClock = 0 end
	rise(dt)
	local q = VFX.quality()
	for _, s in pairs(sites) do
		if s.shown and not s.far and not s.sinks and F[s.f].rare then
			local dist = (s.pos - p).Magnitude
			if scan then
				if not s.vfx and dist < VFX.CFG.Glow then
					s.vfx = VFX.attach(s, { centre = s.pos, roots = s.roots, parts = s.byPart, height = s.top, folder = plantsFolder })
				elseif s.vfx and dist > VFX.CFG.Detach then
					detachVFX(s)
				end
			end
			if s.vfx then s.vfx:update(dt, now, dist, q) end
		end
	end
end)

Players.PlayerRemoving:Connect(function(pl)
	if pl.Character then
		posing[pl.Character] = nil
		lastStamp[pl.Character] = nil
	end
end)
