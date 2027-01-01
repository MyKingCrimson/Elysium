--!strict
-- Purpose: what perk cards show or do only for their owner: outlines behind walls, a name over a caster, bars and ready skills over an enemy, footprints, a warning tone, falling slowly under a cloak. Cosmetic, but for the cloak, which moves only the player's own body.
-- Dependencies: CardEffects (ReplicatedStorage.CardRemote says what to show), player attribute CardCloakOnTheWind (ProgressionService), character attribute WornCloak (EquipmentService), ProgressionConfig.Perks, AbilityDeck (names), ElysiumUI, ObjectPool, Parkour.
-- Public API: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local C = (require(Folder:WaitForChild("ProgressionConfig")) :: any)
local Deck = require(Folder:WaitForChild("AbilityDeck")) :: any
local BEASTS = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BeastLore")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local player = Players.LocalPlayer :: Player
local SIGHT, MOVE, SLOTS = C.Perks.Sight, C.Perks.Move, #C.Abilities.Slots

local function rootOf(char: any): BasePart? return typeof(char) == "Instance" and char.Parent and char:FindFirstChild("HumanoidRootPart") or nil end

---------------------------------------------------------------------------
-- Outlines through walls: people and animals in ink, veins in the pale colour of stone
---------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "CardSight"
folder.Parent = workspace
type Outline = { light: Highlight, by: { [string]: boolean } }
local outlines: { [any]: Outline } = {}
local spare: { Highlight } = {}

local function drop(model: any)
	local o = outlines[model]
	if not o then return end
	outlines[model] = nil
	o.light.Enabled, o.light.Adornee = false, nil
	table.insert(spare, o.light)
end
local function tone(at: Instance?): Sound
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.Parent = SIGHT.tone, SIGHT.volume, SIGHT.speed, at or folder
	s.Ended:Once(function() s:Destroy() end)
	s:Play()
	task.delay(4, function() if s.Parent then s:Destroy() end end)
	return s
end
local heard = false
-- Quiet Room: a soft tone from where they are, again and again while they stay
local hearing: { any } = {}
local function listen(list: { any })
	local begins = #hearing == 0 and #list > 0
	hearing = list
	if not begins then return end
	task.spawn(function()
		while #hearing > 0 do
			for _, model in pairs(hearing) do
				local root = rootOf(model)
				if root then
					local s = tone(root)
					s.RollOffMaxDistance = SIGHT.hearFar
				end
			end
			task.wait(SIGHT.hearEvery)
		end
	end)
end
local function see(what: string, list: { any })
	if what == "QuietRoom" then listen(list) end
	if what == "Canary" then
		-- a creature came near underground: one soft tone, not one for every step it takes
		if #list > 0 and not heard then tone() end
		heard = #list > 0
		return
	end
	local want, count = {}, 0
	for _, model in pairs(list) do -- a gap in the list: something that has not streamed in
		if typeof(model) == "Instance" and count < SIGHT.most then want[model] = true count += 1 end
	end
	for model, o in pairs(outlines) do
		if o.by[what] and not want[model] then
			o.by[what] = nil
			if next(o.by) == nil then drop(model) end
		end
	end
	for model in pairs(want) do
		local o = outlines[model]
		if not o then
			local light = table.remove(spare)
			if not light then
				light = Instance.new("Highlight")
				light.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				light.Parent = folder
			end
			local h = light :: Highlight
			local color = what == "StoneSense" and UI.Color.Tide or UI.Color.Ink
			h.FillColor, h.OutlineColor, h.FillTransparency, h.OutlineTransparency = color, color, SIGHT.fill, 0.35
			h.Adornee, h.Enabled = model, true
			o = { light = h, by = {} }
			outlines[model] = o
		end
		(o :: Outline).by[what] = true
	end
end

---------------------------------------------------------------------------
-- Over an enemy: the name of the spell they charge, their stamina and poise, their ready skills
---------------------------------------------------------------------------
type Board = { gui: BillboardGui, name: TextLabel, skills: TextLabel, bars: Frame, fills: { [string]: Frame }, spell: string?, reads: boolean?, who: Player?, beast: any, beasts: TextLabel?, clean: { RBXScriptConnection } }
local boards: { [any]: Board } = {}

local function refresh(char: any)
	local b = boards[char]
	if not b then return end
	if b.spell and char:GetAttribute("Ability") ~= b.spell and char:GetAttribute("CombatState") ~= "casting" then b.spell = nil end
	b.name.Text = b.spell and Deck.ById[b.spell].name or ""
	b.name.Visible = b.spell ~= nil
	b.bars.Visible = b.reads == true
	for name, fill in pairs(b.fills) do
		local most = char:GetAttribute("Max" .. name) or 100
		fill.Size = UDim2.fromScale(math.clamp((char:GetAttribute(name) or 0) / math.max(1, most), 0, 1), 1)
	end
	local who = b.who
	if who then
		local now, ready = workspace:GetServerTimeNow(), {}
		for i = 1, SLOTS do
			local id = who:GetAttribute("Slot" .. i) :: any
			if id and Deck.ById[id] and ((who:GetAttribute("CD_" .. id) :: any) or 0) <= now then table.insert(ready, Deck.ById[id].name) end
		end
		b.skills.Text = #ready > 0 and "Ready: " .. table.concat(ready, ", ") or "Nothing ready"
	end
	b.skills.Visible = who ~= nil
	local beast = b.beast
	local hum = beast and char:FindFirstChildOfClass("Humanoid")
	if beast and (os.clock() > beast.till or hum and hum.Health <= 0) then
		b.beast, beast = nil, nil
	end
	if b.beasts then b.beasts.Visible = beast ~= nil end
	if beast then
		b.name.Visible, b.skills.Visible = true, true
		b.name.Text = ("%s, health %d of %d"):format(beast.name, hum and math.ceil(hum.Health) or 0, hum and math.ceil(hum.MaxHealth) or 0)
		b.skills.Text = "Weak to: " .. BEASTS.line(beast.weak)
		if b.beasts then b.beasts.Text = "Resists: " .. BEASTS.line(beast.resists) end
	end
	if not (b.spell or b.reads or b.who or b.beast) or not char.Parent then
		boards[char] = nil
		for _, c in ipairs(b.clean) do c:Disconnect() end
		b.gui:Destroy()
	end
end
local function boardOf(char: any): Board?
	if boards[char] then return boards[char] end
	local root = rootOf(char)
	if not root then return nil end
	local gui = UI.new("BillboardGui", { Size = UDim2.fromOffset(260, 56), StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0), AlwaysOnTop = true, LightInfluence = 0, MaxDistance = SIGHT.tag, Adornee = root, Parent = folder })
	UI.list(gui, 2, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Bottom)
	local centre = Enum.TextXAlignment.Center
	local name = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 18), TextXAlignment = centre, TextColor3 = UI.Color.Ink, LayoutOrder = 1, Parent = gui })
	local skills = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 16), TextXAlignment = centre, TextColor3 = UI.Color.InkSoft, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = 2, Parent = gui })
	UI.halo(name)
	UI.halo(skills)
	local bars = UI.new("Frame", { Size = UDim2.fromOffset(90, 9), BackgroundTransparency = 1, LayoutOrder = 3, Parent = gui })
	local fills = {}
	for i, id in ipairs({ "Resolve", "Poise" }) do
		local back = UI.new("Frame", { Position = UDim2.fromOffset(0, (i - 1) * 5), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = UI.Color.Bg, BackgroundTransparency = 0.35, BorderSizePixel = 0, Parent = bars })
		fills[id] = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Color[id], BorderSizePixel = 0, Parent = back })
	end
	local b: Board = { gui = gui, name = name, skills = skills, bars = bars, fills = fills, clean = {} }
	boards[char] = b
	for _, id in ipairs({ "Resolve", "Poise", "Ability", "CombatState" }) do table.insert(b.clean, char:GetAttributeChangedSignal(id):Connect(function() refresh(char) end)) end
	table.insert(b.clean, char.AncestryChanged:Connect(function() refresh(char) end))
	return b
end
-- Read the Beast, Lecture: what a long look at a creature told
local function readBeast(d: any)
	local b = boardOf(d.char)
	if not b then return end
	if not b.beasts then
		local line = UI.text("Small", "", { Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.InkSoft, LayoutOrder = 4, Parent = b.gui })
		UI.halo(line)
		b.beasts = line
		b.gui.Size = UDim2.fromOffset(300, 74)
		local hum = d.char:FindFirstChildOfClass("Humanoid")
		if hum then table.insert(b.clean, hum.HealthChanged:Connect(function() refresh(d.char) end)) end
	end
	b.beast = { name = d.name, weak = d.weak, resists = d.resists, till = os.clock() + d.time }
	refresh(d.char)
	task.delay(d.time + 0.1, refresh, d.char)
end
-- skills come back by the clock, nothing tells it: looked at while such a board stands
local ticking = false
local function watchClock()
	if ticking then return end
	ticking = true
	task.spawn(function()
		while true do
			local any = false
			for char, b in pairs(boards) do if b.who then any = true refresh(char) end end
			if not any then break end
			task.wait(0.5)
		end
		ticking = false
	end)
end
local function clearAll(field: string)
	for char, b in pairs(boards) do
		(b :: any)[field] = nil
		refresh(char)
	end
end

---------------------------------------------------------------------------
-- Red Thread: footprints
---------------------------------------------------------------------------
local prints: { Part } = {}
local nextPrint, threads = 0, {} :: { [any]: number }
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local function step(root: BasePart, char: any, left: boolean, till: number)
	rays.FilterDescendantsInstances = { char, folder }
	local side = root.CFrame.RightVector * (left and -0.5 or 0.5)
	local hit = workspace:Raycast(root.Position + side, Vector3.new(0, -8, 0), rays)
	if not hit then return end
	nextPrint = nextPrint % SIGHT.steps + 1
	local p = prints[nextPrint]
	if not p then
		p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Size = Enum.Material.Neon, UI.Strike.BloodEdge, Vector3.new(SIGHT.stepSize * 0.45, 0.05, SIGHT.stepSize)
		prints[nextPrint] = p
	end
	local look = root.CFrame.LookVector
	local ahead = look - hit.Normal * look:Dot(hit.Normal)
	if ahead.Magnitude < 0.05 then return end
	p.CFrame = CFrame.lookAt(hit.Position + hit.Normal * 0.03, hit.Position + hit.Normal * 0.03 + ahead, hit.Normal)
	p.Transparency, p.Parent = 0.25, folder
	local stamp = os.clock()
	p:SetAttribute("Made", stamp)
	task.delay(math.max(0.5, till - stamp), function() if p:GetAttribute("Made") == stamp then p.Parent = nil end end)
end
local function thread(char: any, seconds: number)
	local running = threads[char] ~= nil
	threads[char] = os.clock() + seconds
	if running then return end
	task.spawn(function()
		local last: Vector3? = nil
		local left = false
		while threads[char] and os.clock() < threads[char] do
			local root = rootOf(char)
			if not root then break end
			if not last or (root.Position - last).Magnitude > 2.2 then
				last, left = root.Position, not left
				step(root, char, left, threads[char])
			end
			task.wait(SIGHT.step / 3)
		end
		threads[char] = nil
	end)
end

---------------------------------------------------------------------------
-- Cloak on the Wind: hold jump in the air
---------------------------------------------------------------------------
local gliding: RBXScriptConnection? = nil
local used = 0 -- seconds of this fall already carried
local function stopGlide()
	if gliding then gliding:Disconnect() end
	gliding = nil
end
local function jumpHeld(hum: Humanoid): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA) or hum.Jump
end
local function glide(char: Model, hum: Humanoid)
	local root = rootOf(char)
	if gliding or not root or player:GetAttribute("CardCloakOnTheWind") ~= true or not char:GetAttribute("WornCloak") then return end
	local fallen = 0
	gliding = RunService.Heartbeat:Connect(function(dt: number)
		if hum.FloorMaterial ~= Enum.Material.Air or hum.Health <= 0 or not root.Parent or char:GetAttribute("Swim") then
			used = 0
			return stopGlide()
		end
		local v = root.AssemblyLinearVelocity
		if v.Y >= 0 or PARKOUR.Local.busy or used >= MOVE.cloak or not jumpHeld(hum) then
			fallen = 0
			return
		end
		used += dt
		-- a third of the speed they would fall at
		fallen = math.max(fallen, -v.Y / 3) + workspace.Gravity * dt / 9
		root.AssemblyLinearVelocity = Vector3.new(v.X, -fallen, v.Z)
	end)
end
local function onCharacter(char: Model)
	stopGlide()
	local hum = char:WaitForChild("Humanoid", 20) :: Humanoid?
	if not hum then return end
	hum.StateChanged:Connect(function(_, new) if new == Enum.HumanoidStateType.Freefall then glide(char, hum) end end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then task.spawn(onCharacter, player.Character) end

---------------------------------------------------------------------------
-- The Long Hunt: the one who hunts you can't be heard
---------------------------------------------------------------------------
local hushed: { [any]: { link: RBXScriptConnection, was: { [Sound]: number } } } = {}
local function hush(char: any, on: boolean)
	local h = hushed[char]
	if h then
		hushed[char] = nil
		h.link:Disconnect()
		for s, v in pairs(h.was) do if s.Parent then s.Volume = v end end
	end
	if not on or typeof(char) ~= "Instance" then return end
	local was: { [Sound]: number } = {}
	local function mute(x: Instance)
		if x:IsA("Sound") then
			was[x] = x.Volume
			x.Volume = 0
		end
	end
	for _, x in ipairs(char:GetDescendants()) do mute(x) end
	hushed[char] = { link = char.DescendantAdded:Connect(mute), was = was }
end

---------------------------------------------------------------------------
-- From the server
---------------------------------------------------------------------------
local SHOW: { [string]: (any) -> () } = {
	See = function(d) see(d.what, d.list) end,
	Named = function(d)
		local b = Deck.ById[d.id] and d.char and boardOf(d.char)
		if not b then return end
		b.spell = d.id
		b.name.Text, b.name.Visible = Deck.ById[d.id].name, true
		-- the charge may never be seen here (it came and went between two messages)
		task.delay(6, function() if b.spell == d.id then b.spell = nil refresh(d.char) end end)
		task.delay(0.4, function() refresh(d.char) end)
	end,
	Bars = function(d)
		if not d.on then return clearAll("reads") end
		local b = d.char and boardOf(d.char)
		if b then b.reads = true refresh(d.char) end
	end,
	Skills = function(d)
		if not d.on then return clearAll("who") end
		local b = d.char and boardOf(d.char)
		if b then
			b.who = d.player
			refresh(d.char)
			watchClock()
		end
	end,
	Beast = function(d) if typeof(d.char) == "Instance" and d.char:IsA("Model") then readBeast(d) end end,
	Thread = function(d) if d.char then thread(d.char, d.time) end end,
	Hush = function(d) if d.char then hush(d.char, d.on == true) end end,
}
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent?
if remote then
	remote.OnClientEvent:Connect(function(kind: string, d: any)
		local fn = SHOW[kind]
		if fn and type(d) == "table" then fn(d) end
	end)
end
