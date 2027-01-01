--!strict
-- Purpose: using abilities on this client: keys, pad and touch, the slots on the screen, being moved by an ability, and what a spell does to your eyes, ears and legs. The server decides everything.
-- Dependencies: AbilityService (ReplicatedStorage.AbilityRemote), AbilityFX (drawing), ProgressionKit and ProgressionArt (slot pictures), AbilityDeck, ProgressionConfig; player attributes Slot1 to Slot6 (ProgressionService) and CD_<ability>.
-- Public API: none. Player attribute SupportSlot is read by MagicClient: with an ability in the support slot the old Mend key is that ability's.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer :: Player
local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = require(Folder:WaitForChild("ProgressionConfig")) :: any
local Deck = require(Folder:WaitForChild("AbilityDeck")) :: any
local LOW = (require(Folder:WaitForChild("BodyConfig")) :: any).Stance
local Kit = require(Folder:WaitForChild("ProgressionKit")) :: any
local Art = require(Folder:WaitForChild("ProgressionArt")) :: any
local FX = require(Folder:WaitForChild("AbilityFX")) :: any
local remote = ReplicatedStorage:WaitForChild("AbilityRemote") :: RemoteEvent
local UI = Kit.UI
local Col = UI.Color

local A = C.Abilities
local CAST = A.Cast
local SLOTS = #A.Slots
local SUPPORT = 5
local CFG = {
	Tile = 52, TouchTile = 88, Gap = 6, Bottom = 118, TouchBottom = 124, -- pixels at 1080p; the hotbar lies below
	Order = 6, -- above the other bars of the HUD
	Priority = Enum.ContextActionPriority.High.Value - 50, -- the wheel of a ship and open windows come first
	GlideFall = 9, -- studs a second
	WatchRange = 60, WatchEvery = 0.25, -- hiding, and marks over heads
	ForesightRange = 22, ForesightReach = 7,
	WallGap = 1.5,
	SealFrom = 0.35, -- False Seal: seconds of charge before the change (the server asks for 0.3)
	SoftStep = 10, Step = 150, -- Soft Feet: studs at which footsteps are heard, and those of everyone else
	Grey = -0.92,
}

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
type Held = { slot: number, id: string, at: number }
local held: Held? = nil

local function character(): (any, any, any)
	local char = player.Character :: any
	return char, char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
end
local function inSlot(slot: number): any
	local id = player:GetAttribute("Slot" .. slot)
	return type(id) == "string" and Deck.ById[id] or nil
end
local function left(id: string): number
	local at = player:GetAttribute("CD_" .. id)
	return typeof(at) == "number" and at - workspace:GetServerTimeNow() or 0
end
local function free(): boolean
	local char, root, hum = character()
	if not (char and root and hum) or hum.Health <= 0 or hum.Sit or char:GetAttribute("Swim") then return false end
	return player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end
local function aim(): Vector3
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
end

---------------------------------------------------------------------------
-- The slots on the screen
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("AbilityHUD", CFG.Order)
local bar = UI.new("Frame", { Name = "Slots", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Parent = hudRoot })
UI.list(bar, CFG.Gap, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
type Tile = { id: string, button: any, shade: any, count: any, charge: any, picture: any, stroke: any, total: number }
local tiles: { [number]: Tile } = {}

local press: (number) -> boolean
local letGo: (number) -> ()

local function buildTile(slot: number, def: any): Tile
	local touch = UI.isTouch()
	local size = touch and CFG.TouchTile or CFG.Tile
	local b = UI.new("TextButton", {
		Name = def.id, LayoutOrder = slot, Text = "", AutoButtonColor = false, Selectable = false, Active = touch,
		Size = UDim2.fromOffset(size, size), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = bar,
	})
	local stroke = UI.stroke(b, Col.Rule)
	local picture = Kit.picture(Art.ability(def), { Size = UDim2.fromScale(1, 1), Parent = b })
	local shade = UI.new("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Col.Bg, BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 2, Parent = b })
	local charge = UI.new("Frame", { Name = "Charge", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(0, 0.09), BackgroundColor3 = Col.Ink, BorderSizePixel = 0, ZIndex = 3, Parent = b })
	local count = UI.text("Number", "", { TextSize = 22, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4, Parent = b })
	UI.halo(count)
	if not touch then UI.keycap(Kit.abilityKey(slot), { Position = UDim2.fromOffset(-4, -8), Size = UDim2.fromOffset(18, 16), TextSize = 10, ZIndex = 5, Parent = b }) end
	if touch then
		b.InputBegan:Connect(function(input: InputObject) if input.UserInputType == Enum.UserInputType.Touch then press(slot) end end)
		b.InputEnded:Connect(function(input: InputObject) if input.UserInputType == Enum.UserInputType.Touch then letGo(slot) end end)
	end
	return { id = def.id, button = b, shade = shade, count = count, charge = charge, picture = picture, stroke = stroke, total = def.cooldown }
end

local MEND = Deck.ById.Mend
local function build()
	for slot, t in pairs(tiles) do
		t.button:Destroy()
		tiles[slot] = nil
	end
	local touch = UI.isTouch()
	local size, shown = touch and CFG.TouchTile or CFG.Tile, 0
	for slot = 1, SLOTS do
		-- with nothing in the support slot its key still mends, as before (MagicService)
		local def = inSlot(slot) or slot == SUPPORT and MEND or nil
		if def then
			tiles[slot] = buildTile(slot, def)
			shown += 1
		end
	end
	bar.Size = UDim2.fromOffset(shown * (size + CFG.Gap), size)
	bar.Position = UDim2.new(0.5, 0, 1, -(touch and CFG.TouchBottom or CFG.Bottom))
	local support = inSlot(SUPPORT)
	player:SetAttribute("SupportSlot", support and support.id or nil)
end

local function price(def: any): number
	local char = player.Character :: any
	return def.cost * (def.magic and char and char:GetAttribute("SkillSpellCost") or 1)
end
local function put(o: any, name: string, v: any) if o[name] ~= v then o[name] = v end end -- a resting bar writes nothing
local function paint()
	local char = player.Character :: any
	for slot, t in pairs(tiles) do
		local def = Deck.ById[t.id]
		local wait = left(t.id)
		put(t.shade, "Size", UDim2.fromScale(1, wait > 0 and math.clamp(wait / t.total, 0, 1) or 0))
		local words = wait > 0 and (wait >= 1 and tostring(math.ceil(wait)) or ("%.1f"):format(wait)) or ""
		if t.count.Text ~= words then t.count.Text = words end
		local have = char and char:GetAttribute(def.magic and "Mana" or "Resolve")
		local poor = type(have) == "number" and have < price(def)
		local dim = (poor or not C.Abilities.Castable[t.id]) and 0.6 or 0
		if t.picture:IsA("ImageLabel") and t.picture.ImageTransparency ~= dim then t.picture.ImageTransparency = dim end
		local h = held
		local mine = h ~= nil and h.slot == slot and def.magic
		local u = mine and math.clamp((os.clock() - (h :: Held).at) / CAST.Full, 0, 1) or 0
		put(t.charge, "Size", UDim2.fromScale(u, 0.09))
		put(t.stroke, "Color", u >= 1 and Col.Ink or mine and Col.InkSoft or Col.Rule)
	end
end

local function refreshHUD()
	local char = player.Character
	hudGui.Enabled = char ~= nil and player:GetAttribute("CharacterName") ~= nil and not UI.anyOverlay("SkillsHUD")
end

---------------------------------------------------------------------------
-- Keys: down = begin (a spell charges while it is held), up = let go
---------------------------------------------------------------------------
function press(slot: number): boolean
	local def = inSlot(slot)
	if not def or not free() then return false end
	local wait = left(def.id)
	local char = player.Character :: any
	-- False Seal: another spell key halfway through a charge changes the spell, the charge goes on
	local h = held
	if h and def.magic and h.slot ~= slot and wait <= 0 and Deck.ById[h.id].magic and player:GetAttribute("CardFalseSeal") and left("FalseSeal") <= 0 and os.clock() - h.at >= CFG.SealFrom then
		remote:FireServer("hold", slot, aim())
		held = { slot = slot, id = def.id, at = h.at }
		return true
	end
	if held then letGo((held :: Held).slot) end
	-- a second press of the same ability may mean something while it runs, so a cooldown does not stop the message
	if wait > 0 and wait < def.cooldown - 15 then return true end
	remote:FireServer("hold", slot, aim())
	if wait <= 0 and char then held = { slot = slot, id = def.id, at = os.clock() } end
	return true
end
function letGo(slot: number)
	local h = held
	if not h or h.slot ~= slot then return end
	held = nil
	remote:FireServer("release", nil, aim())
end

local padHeld: { [number]: boolean } = {}
for slot = 1, SLOTS do
	ContextActionService:BindActionAtPriority("Ability" .. slot, function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			return press(slot) and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
		end
		letGo(slot)
		return Enum.ContextActionResult.Pass
	end, false, CFG.Priority, (Enum.KeyCode :: any)[A.Keys[slot]])
	-- on a pad: the button together with the left trigger; the support slot has a button of its own
	local pad = (Enum.KeyCode :: any)[A.Pads[slot]]
	ContextActionService:BindActionAtPriority("AbilityPad" .. slot, function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			local with = slot == SUPPORT or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2)
			if not with or not press(slot) then return Enum.ContextActionResult.Pass end
			padHeld[slot] = true
			return Enum.ContextActionResult.Sink
		end
		if not padHeld[slot] then return Enum.ContextActionResult.Pass end
		padHeld[slot] = nil
		letGo(slot)
		return Enum.ContextActionResult.Sink
	end, false, CFG.Priority + 5, pad)
end
UserInputService.WindowFocusReleased:Connect(function() if held then letGo((held :: Held).slot) end end)

---------------------------------------------------------------------------
-- Being moved by an ability (your own body moves on your own machine)
---------------------------------------------------------------------------
type Move = { dir: Vector3, dist: number, time: number, t0: number, last: number }
local move: Move? = nil
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.RespectCanCollide = true

local function startMove(d: any)
	local _, root = character()
	if not root or typeof(d.dir) ~= "Vector3" then return end
	local f = Vector3.new(d.dir.X, 0, d.dir.Z)
	if d.dist and d.dist > 0 and f.Magnitude > 0.01 then move = { dir = f.Unit, dist = d.dist, time = math.max(0.05, d.time or 0.3), t0 = os.clock(), last = 0 } end
	if d.up and d.up ~= 0 then
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, d.up, v.Z)
	end
end
local function stepMove(root: any)
	local m = move
	if not m then return end
	local u = math.clamp((os.clock() - m.t0) / m.time, 0, 1)
	local e = 1 - (1 - u) * (1 - u)
	local step = (e - m.last) * m.dist
	m.last = e
	rays.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(root.Position, m.dir * (step + CFG.WallGap), rays)
	if hit then
		step = math.min(step, math.max(0, hit.Distance - CFG.WallGap))
		u = 1 -- a wall ends it
	end
	if step > 0 then root.CFrame += m.dir * step end
	if u >= 1 then move = nil end
end

---------------------------------------------------------------------------
-- What lies on you: legs, eyes, ears
---------------------------------------------------------------------------
local grey: ColorCorrectionEffect? = nil
local dulled: { [any]: boolean } = {}
local function colourless(on: boolean)
	if on and not grey then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name, g.Parent = "AbilityColourless", Lighting
		grey = g
		UI.tween(g, UI.Motion.Panel, { Saturation = CFG.Grey })
	elseif not on and grey then
		local g = grey
		grey = nil
		UI.tween(g, UI.Motion.Panel, { Saturation = 0 })
		task.delay(UI.Motion.Panel, function() g:Destroy() end)
	end
	-- names and health bars over other heads go away with the colours
	for _, p in ipairs(Players:GetPlayers()) do
		local hum = p ~= player and p.Character and p.Character:FindFirstChildOfClass("Humanoid") :: any
		if hum and on and not dulled[hum] and hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
			dulled[hum] = hum.DisplayDistanceType
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	if not on then
		for hum, was in pairs(dulled) do hum.DisplayDistanceType = was end
		table.clear(dulled)
	end
end
local deaf = false
local function setDeaf(on: boolean)
	if on == deaf then return end
	deaf = on
	-- the ears are put far away: every sound of the world falls silent, the interface stays
	if on then SoundService:SetListener(Enum.ListenerType.CFrame, CFrame.new(0, 1e6, 0)) else SoundService:SetListener(Enum.ListenerType.Camera) end
end
local function setJump(char: any, hum: any)
	local phase = char:GetAttribute("CombatPhase") or "idle"
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, not char:GetAttribute("NoJump") and (phase == "idle" or phase == "dash"))
end

local links: { RBXScriptConnection } = {}
local function watchSelf(char: any)
	for _, l in ipairs(links) do l:Disconnect() end
	table.clear(links)
	held, move = nil, nil
	setDeaf(false)
	colourless(false)
	local hum = char:WaitForChild("Humanoid", 20)
	if not hum then return end
	local function on(name: string, fn: () -> ())
		table.insert(links, char:GetAttributeChangedSignal(name):Connect(fn))
	end
	on("NoJump", function() setJump(char, hum) end)
	on("Deaf", function() setDeaf(char:GetAttribute("Deaf") ~= nil) end)
	on("Colourless", function() colourless(char:GetAttribute("Colourless") ~= nil) end)
	refreshHUD()
end

-- the things that need every physics step, and only while one of them is on
local function stepBody(dt: number)
	local char, root, hum = character()
	if not (root and hum) then move = nil return end
	stepMove(root)
	local gliding, heavy, gazer = char:GetAttribute("Glide"), char:GetAttribute("Heavier"), char:GetAttribute("GazeOf")
	if not (gliding or heavy == 2 or gazer) then return end
	local v = root.AssemblyLinearVelocity
	if gliding and v.Y < -CFG.GlideFall then
		root.AssemblyLinearVelocity = Vector3.new(v.X, -CFG.GlideFall, v.Z)
	elseif heavy == 2 and hum.FloorMaterial == Enum.Material.Air and v.Y < 0 then
		root.AssemblyLinearVelocity = Vector3.new(v.X, v.Y - workspace.Gravity * dt, v.Z)
	end
	if gazer then
		-- you can't turn your back on them
		local who = nil
		for _, p in ipairs(Players:GetPlayers()) do if p.Character and p.Character.Name == gazer then who = p.Character:FindFirstChild("HumanoidRootPart") end end
		if who then
			local to = (who.Position - root.Position) * Vector3.new(1, 0, 1)
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			if to.Magnitude > 0.5 and look.Magnitude > 0.01 and look.Unit:Dot(to.Unit) < 0 then
				local side = Vector3.new(-to.Unit.Z, 0, to.Unit.X)
				if side:Dot(look) < 0 then side = -side end
				root.CFrame = CFrame.lookAt(root.Position, root.Position + side)
			end
		end
	end
end
RunService.Heartbeat:Connect(stepBody)

---------------------------------------------------------------------------
-- What lies on others: hidden ones, marks over heads
---------------------------------------------------------------------------
local hidden: { [any]: { [any]: number } } = {}
local function setHidden(char: any, on: number?)
	local parts = hidden[char]
	if on and not parts then
		parts = {}
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") then
				parts[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = on
			end
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and on >= 1 then
			parts[hum] = hum.NameDisplayDistance
			hum.NameDisplayDistance = 0
		end
		hidden[char] = parts
	elseif not on and parts then
		for d, was in pairs(parts) do
			if d.Parent then if d:IsA("Humanoid") then d.NameDisplayDistance = was else d.LocalTransparencyModifier = was end end
		end
		hidden[char] = nil
	end
end
local watched: { [any]: () -> () } = {}
local softened: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function look()
	local cam = workspace.CurrentCamera
	local mine, root = character()
	if not cam then return end
	local eye = root and root.Position or cam.CFrame.Position
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character :: any
		local r = char and char:FindFirstChild("HumanoidRootPart")
		if r then
			local far = (r.Position - eye).Magnitude
			local close = far <= CFG.WatchRange
			if close and not watched[char] then watched[char] = FX.watch(char) elseif not close and watched[char] then
				watched[char]()
				watched[char] = nil
			end
			local veil = char:GetAttribute("Veil")
			local apart = char:GetAttribute("Apart")
			local gone = apart or veil and char ~= mine and far > veil
			setHidden(char, gone and 1 or nil)
			local low = char:GetAttribute("SoftFeet") or char:GetAttribute("Stance") == "crouch"
			if char ~= mine and (low or softened[char]) then
				local steps = r:FindFirstChild("Running")
				local soft = low and not char:GetAttribute("Sprinting")
				softened[char] = low and true or nil
				if steps and steps:IsA("Sound") then steps.RollOffMaxDistance = if not soft then CFG.Step elseif char:GetAttribute("SoftFeet") then CFG.SoftStep elseif char:GetAttribute("Loud") then LOW.Plate.step else LOW.Crouch.step end
			end
		end
	end
	for char, stop in pairs(watched) do
		if not char.Parent then
			stop()
			watched[char] = nil
		end
	end
	for char in pairs(hidden) do if not char.Parent then hidden[char] = nil end end
end
task.spawn(function()
	while true do
		task.wait(CFG.WatchEvery)
		look()
	end
end)

---------------------------------------------------------------------------
-- From the server
---------------------------------------------------------------------------
local SHOW: { [string]: (any) -> () } = {
	Charge = FX.charge, Sign = FX.sign, Land = FX.land, Zone = FX.zone, Quake = FX.quake, Crawl = FX.crawl, Spark = FX.spark, Blink = FX.blink, Parried = FX.parried, Tether = FX.tether, Smoke = FX.smoke, Unzone = FX.unzone,
	Decoy = function(d)
		d.faded = player:GetAttribute("CardLookTwice") == true and d.char ~= player.Character
		FX.decoy(d)
	end,
	Mended = function(d) FX.spark({ target = d.target, id = "Mend" }) end,
	Move = startMove,
	Drop = function(d)
		FX.drop(d)
		if d.char == player.Character then held = nil end
	end,
	Cooldown = function(d)
		for slot, t in pairs(tiles) do if t.id == d.id then t.total = math.max(0.1, d.time) end end
		if held and held.id == d.id and d.time > 0 then held = nil end
	end,
}
remote.OnClientEvent:Connect(function(kind: string, d: any)
	local fn = SHOW[kind]
	if fn and type(d) == "table" then fn(d) end
end)

-- "Where It Will Be": a line under every swing near you
local combat = ReplicatedStorage:WaitForChild("CombatRemote", 60) :: RemoteEvent?
if combat then
	combat.OnClientEvent:Connect(function(kind: string, char: any, _: any, _: any, _: any, windup: any)
		if kind ~= "Swing" or type(windup) ~= "number" or typeof(char) ~= "Instance" then return end
		local mine, root = character()
		if not root or char == mine or not mine:GetAttribute("Foresight") then return end
		local r = char:FindFirstChild("HumanoidRootPart") :: any
		if r and (r.Position - root.Position).Magnitude <= CFG.ForesightRange then FX.line(char, CFG.ForesightReach, windup) end
	end)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
for slot = 1, SLOTS do player:GetAttributeChangedSignal("Slot" .. slot):Connect(build) end
player:GetAttributeChangedSignal("CharacterName"):Connect(refreshHUD)
UI.OverlayChanged:Connect(function()
	refreshHUD()
	if held and not free() then letGo((held :: Held).slot) end
end)
UI.InputModeChanged:Connect(build)
player.CharacterAdded:Connect(watchSelf)
if player.Character then task.spawn(watchSelf, player.Character) end
build()
refreshHUD()
RunService.RenderStepped:Connect(function() if hudGui.Enabled then paint() end end)
