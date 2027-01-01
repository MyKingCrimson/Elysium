--!strict
-- [ElysiumProgression] Purpose: opens and closes the character window (stats, abilities, perks, jobs), the card draw and the level gained plate. The server decides; this shows its state and sends requests.
-- Dependencies: ProgressionKit, ProgressionPages, ProgressionDraw, ProgressionRules, SkillRemote / SkillEvent (SkillServer), SkillsClient.ToggleSkills.
-- Public API: none. Key J, the "Skills" button of the character menu, or the plate above the spell bar.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer :: Player
local Folder = ReplicatedStorage:WaitForChild("Progression")
local Kit = require(Folder:WaitForChild("ProgressionKit")) :: any
local Pages = require(Folder:WaitForChild("ProgressionPages")) :: any
local Draw = require(Folder:WaitForChild("ProgressionDraw")) :: any
local R = require(Folder:WaitForChild("ProgressionRules")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local remote = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local event = ReplicatedStorage:WaitForChild("SkillEvent") :: RemoteEvent
local UI = Kit.UI
local Col = UI.Color
local new, text = UI.new, Kit.text

local NAME = "ElysiumSkills" -- the overlay's name, known to MenuMouse
local ORDER = 33
local TABS = { "Character", "Abilities", "Perks", "Jobs" }
local CFG = {
	Key = "J",
	Camera = { Distance = 7.5, Nearest = 4, Height = 0.4, Turn = 0.006, Yaws = { 0, 25, -25, 50, -50, 80, -80, 120, -120, 180 } },
	Leave = 5, -- studs walked that close the window
	PlateSeconds = 4,
	Vitals = 0.25, -- the bars of the window follow at most this often
}

local state: any = nil
local knife: any = nil
local busy = false
local open: any = nil -- { tab, page, draw, tabs, back }
local lastTab = "Character"

local function playing(): boolean return player:GetAttribute("CharacterName") ~= nil end

---------------------------------------------------------------------------
-- What pages may use
---------------------------------------------------------------------------
local refresh: () -> ()
local ctx: any = { player = player }
function ctx.state(): any return state end
function ctx.jobLevel(id: string): number
	local v = player:GetAttribute(id .. "Level")
	return type(v) == "number" and v or 1
end
-- how much of the current level is done, 0 to 1
function ctx.jobPart(id: string): number
	local xp = player:GetAttribute(id .. "XP")
	return type(xp) == "number" and (D.progress(id, xp)) or 0
end
function ctx.who(): any
	local jobs = {}
	for id in pairs(R.C.Jobs.Live) do jobs[id] = ctx.jobLevel(id) end
	return { rating = state.rating, stats = state.stats, jobs = jobs, perks = state.perks }
end
function ctx.knife(): any return knife end
function ctx.spellKey(spell: any): string
	if spell.keyCode then
		local ok, s = pcall(UserInputService.GetStringForKeyCode, UserInputService, spell.keyCode)
		if ok and type(s) == "string" and s ~= "" then return string.upper(s) end
	end
	return spell.key
end
function ctx.ask(action: string, value: any)
	if busy then return end
	busy = true
	task.spawn(function()
		local sent, ok, message, now = pcall(function(): (any, any, any) return remote:InvokeServer(action, value) end)
		busy = false
		if not sent then
			UI.toast("Skills", "The server did not answer. Try again.", nil, "warn")
		elseif not ok and type(message) == "string" then
			UI.toast("Skills", message, nil, "warn")
		end
		if sent and type(now) == "table" then state = now end
		refresh()
	end)
end

---------------------------------------------------------------------------
-- The camera stands in front of the character
---------------------------------------------------------------------------
local view: any = nil -- { yaw, distance, from, t, before, at }
local function rootOf(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function viewAt(root: BasePart, yaw: number, distance: number): CFrame
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local flat = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local dir = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(flat)
	local focus = root.Position + Vector3.new(0, CFG.Camera.Height, 0)
	return CFrame.lookAt(focus + dir * distance + Vector3.new(0, 0.6, 0), focus)
end
local function startView()
	local camera, root = workspace.CurrentCamera, rootOf()
	if not (camera and root) or camera.CameraType == Enum.CameraType.Scriptable then return end
	-- the first side with room for the camera, else the roomiest
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local best, room = 0, 0
	for _, degrees in ipairs(CFG.Camera.Yaws :: { number }) do
		local yaw = math.rad(degrees)
		local target = viewAt(root, yaw, CFG.Camera.Distance).Position
		local way = target - root.Position
		local hit = workspace:Raycast(root.Position, way, params)
		local free = hit and hit.Distance - 0.6 or way.Magnitude
		if free > room + 0.01 then best, room = yaw, free end
		if not hit then break end
	end
	view = { yaw = best, distance = math.clamp(room, CFG.Camera.Nearest, CFG.Camera.Distance), from = camera.CFrame, t = 0, before = camera.CameraType, at = root.Position }
	camera.CameraType = Enum.CameraType.Scriptable
end
local function endView()
	local camera = workspace.CurrentCamera
	if view and camera and camera.CameraType == Enum.CameraType.Scriptable then camera.CameraType = view.before end
	view = nil
end

---------------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------------
local root, gui = UI.screen(NAME, ORDER)
gui.Enabled = false
local hidden: { ScreenGui } = {}
local whileOpen: { any } = {}
local show: (string) -> ()
local bindKeys: () -> ()
local close: () -> ()

-- the HUD makes room, and comes back exactly as it was
local function hideOthers()
	for _, g in ipairs((player:WaitForChild("PlayerGui") :: any):GetChildren() :: { any }) do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.DisplayOrder < ORDER then
			g.Enabled = false
			table.insert(hidden, g)
		end
	end
end
local function showOthers()
	for _, g in ipairs(hidden) do if g.Parent then g.Enabled = true end end
	table.clear(hidden)
end

local function badges(): { [string]: number }
	return {
		Character = state.free, Abilities = state.abilityHand and 1 or 0,
		Perks = state.hand and math.max(1, state.owed) or 0, Jobs = Pages.jobChoices(ctx),
	}
end

local function paintTabs()
	if not (open and open.tabs) then return end
	local waiting = badges()
	for id, t in pairs(open.tabs :: { [string]: any }) do
		t.set(id == open.tab)
		local n = waiting[id]
		t.badge.Visible = n > 0
		t.count.Text = n > 99 and "99" or tostring(n)
	end
end

local function buildTabs(stage: any, L: any)
	local width = L.phone and 116 or 122
	local gap = 6
	local side = (UI.isTouch() or L.phone) and 0 or 34
	local bar = new("Frame", { Name = "Tabs", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, L.phone and -40 or -46, 0, L.phone and 1 or L.top), Size = UDim2.fromOffset(#TABS * width + (#TABS - 1) * gap + 2 * side, 44), Parent = stage })
	local tabs = {}
	for i, id in ipairs(TABS) do
		local b, set = UI.tabButton(id, bar)
		b.Name, b.TextSize = id, L.phone and 11 or 12
		b.Position, b.Size = UDim2.fromOffset(side + (i - 1) * (width + gap), 0), UDim2.fromOffset(width, 44)
		Kit.ground(b)
		b.Activated:Connect(function() show(id) end)
		local badge = new("Frame", { Name = "Badge", BackgroundColor3 = Col.Alarm, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(20, 16), ZIndex = 3, Parent = b })
		UI.corner(badge, UI.RadiusXS)
		local count = text(L, "Figure", "", { Size = UDim2.fromScale(1, 1), TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.OnAlarm, ZIndex = 3, Parent = badge })
		tabs[id] = { set = set, badge = badge, count = count }
	end
	if side > 0 then
		local pad = UI.isGamepad()
		UI.keycap(pad and "LB" or "Q", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(24, 24), Parent = bar })
		UI.keycap(pad and "RB" or "E", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(24, 24), Parent = bar })
	end
	return tabs
end

-- builds what is open anew: on opening, on another tab, when the screen changes shape
local function build()
	for _, child in ipairs(root:GetChildren()) do if child.Name == "Stage" then child:Destroy() end end
	local stage, L = Kit.stage(root)
	ctx.stage, ctx.L = stage, L
	open.page, open.draw, open.tabs = nil, nil, nil
	if open.kind then
		open.draw = Draw.build(ctx, open.kind, function()
			if open.back then
				open.kind = nil
				build()
			else
				close()
			end
		end)
		open.draw.update()
		if not open then return end -- the hand was empty: it closed itself
		if open.draw then UI.select(open.draw.first) end
		return
	end
	open.page = Pages[open.tab](ctx)
	open.tabs = buildTabs(stage, L)
	local shut = Kit.button(L, "Close", close, { AnchorPoint = Vector2.new(1, 0), Position = L.phone and UDim2.new(1, -6, 0, 1) or UDim2.new(1, -L.margin - L.right - 12, 0, L.top), Size = UDim2.fromOffset(L.phone and 76 or 84, 44), Parent = stage })
	Kit.ground(shut)
	open.page.update()
	paintTabs()
	UI.select(open.page.first)
end

refresh = function()
	if not (open and state) then return end
	if open.draw then
		open.draw.update()
	elseif open.page then
		open.page.update()
		paintTabs()
	end
end

local function start(tab: string, kind: string?)
	if not (playing() and state) then return end
	open = { tab = tab, kind = kind, back = kind ~= nil } -- Later leads to the pages, never straight out
	hideOthers()
	gui.Enabled = true
	UI.setOverlay(NAME, true)
	bindKeys()
	startView()
	build()
	if not open then return end
	-- a blow, a walk or a lost body ends it
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local due = false
	local function vitals()
		if due then return end
		due = true
		task.delay(CFG.Vitals, function()
			due = false
			if open and open.page and open.page.vitals then open.page.vitals() end
		end)
	end
	if char and hum then
		local health = hum.Health
		-- points taken out of Vigor lower the health too, which is no blow
		local mine, resized = open, 0
		table.insert(whileOpen, hum:GetPropertyChangedSignal("MaxHealth"):Connect(function() resized = os.clock() end))
		table.insert(whileOpen, hum.HealthChanged:Connect(function(now: number)
			local fell = now < health - 0.5
			health = now
			vitals()
			if fell then
				task.delay(0.1, function() if open == mine and os.clock() - resized > 0.4 then close() end end)
			end
		end))
		for _, name in ipairs({ "Mana", "Resolve" }) do table.insert(whileOpen, char:GetAttributeChangedSignal(name):Connect(vitals)) end
	end
	for id in pairs(R.C.Jobs.Live) do
		table.insert(whileOpen, player:GetAttributeChangedSignal(id .. "XP"):Connect(function()
			if open and open.tab == "Jobs" then refresh() end
		end))
	end
	local at = rootOf()
	local from = at and at.Position
	table.insert(whileOpen, RunService.RenderStepped:Connect(function(dt: number)
		local r, camera = rootOf(), workspace.CurrentCamera
		if not r or (from and (r.Position - from).Magnitude > CFG.Leave) then close() return end
		if not (view and camera) then return end
		local travel = UI.dur(UI.Motion.Travel)
		view.t += dt
		local a = travel > 0 and math.min(1, view.t / travel) or 1
		camera.CFrame = view.from:Lerp(viewAt(r, view.yaw, view.distance), 1 - (1 - a) ^ 3)
	end))
	-- the knife is only known to the server
	task.spawn(function()
		local ok, snap = pcall(function(): any return remote:InvokeServer("snapshot") end)
		knife = ok and type(snap) == "table" and snap.knife or nil
		if open and open.tab == "Jobs" then refresh() end
	end)
end

close = function()
	if not open then return end
	if not open.kind then lastTab = open.tab end
	open = nil
	for _, c in ipairs(whileOpen) do c:Disconnect() end
	table.clear(whileOpen)
	endView()
	ContextActionService:UnbindAction(NAME)
	gui.Enabled = false
	UI.clearSelection()
	showOthers()
	UI.setOverlay(NAME, false)
	for _, child in ipairs(root:GetChildren()) do if child.Name == "Stage" then child:Destroy() end end
end

show = function(tab: string)
	if not open then
		start(tab)
	elseif open.kind or open.tab ~= tab then
		open.tab, open.kind = tab, nil
		build()
	end
end

function ctx.openDraw(kind: string)
	if open then
		open.kind, open.back = kind, true
		build()
	else
		start(kind == "perk" and "Perks" or "Abilities", kind)
	end
end

-- the empty middle of the screen turns the character
local ground = new("TextButton", { Name = "Ground", AutoButtonColor = false, Text = "", Modal = true, BackgroundTransparency = 1, Selectable = false, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = root })
local drag: InputObject? = nil
ground.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then drag = input end
end)
UserInputService.InputChanged:Connect(function(input: InputObject)
	if not (drag and view) then return end
	if input == drag or (drag.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
		view.yaw -= input.Delta.X * CFG.Camera.Turn
	end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseButton1) then drag = nil end
end)

---------------------------------------------------------------------------
-- On the HUD: what waits, and a level gained
---------------------------------------------------------------------------
local hudRoot, hudGui = UI.screen("ElysiumProgress", 13)
local prompt: any, plate: any = nil, nil
local function waiting(): (string?, string?)
	if not state then return nil, nil end
	if state.hand then return "Draw a card", "perk" end
	if state.abilityHand then return "Choose an ability", "ability" end
	if state.free > 0 then return "Place " .. Kit.count(state.free, "point", "points"), nil end
	return nil, nil
end
local function openWaiting()
	local words, kind = waiting()
	if kind then ctx.openDraw(kind) elseif words then show("Character") end
end
local function refreshPrompt()
	if prompt then prompt:Destroy() prompt = nil end
	local words = waiting()
	hudGui.Enabled = playing() and not UI.anyOverlay()
	if not words or not hudGui.Enabled then return end
	local stage, L = Kit.stage(hudRoot)
	prompt = stage
	local b = Kit.press({ Name = "Waiting", BackgroundColor3 = Col.HudPlate, AnchorPoint = Vector2.new(if L.phone then 0.5 else 0, if L.phone then 0 else 1), Position = if L.phone then UDim2.new(0.5, 0, 0, 44) else UDim2.new(0, 22, 1, -190), Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, Parent = stage }, openWaiting)
	b.Selectable = false
	UI.padding(b, 0, 16)
	UI.list(b, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	if not (UI.isTouch() or UI.isGamepad()) then UI.keycap(CFG.Key, { LayoutOrder = 1, Parent = b }) end
	text(L, "StatName", words, { LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = b })
end

local function levelGained(level: number)
	if plate then plate:Destroy() end
	local stage, L = Kit.stage(hudRoot)
	plate = stage
	stage.Name = "Level"
	local h = L.phone and 104 or 176
	local p = UI.panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, L.phone and 92 or 96), Size = UDim2.fromOffset(L.phone and 260 or 380, h), Parent = stage }, { plate = true })
	UI.topRule(p, Col.Gold)
	text(L, "Key", "Combat Rating", { Position = UDim2.fromOffset(0, L.phone and 8 or 16), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, Parent = p })
	text(L, "LevelNumber", tostring(level), { Position = UDim2.fromOffset(0, L.phone and 24 or 36), Size = UDim2.new(1, 0, 0, L.phone and 48 or 88), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.Gold, Parent = p })
	local gains = {}
	if state.free > 0 then table.insert(gains, Kit.count(state.free, "point", "points") .. " to place") end
	if state.hand then table.insert(gains, "a card") end
	if state.abilityHand then table.insert(gains, "an ability") end
	local words = table.concat(gains, ", ")
	text(L, "Soft", words, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, L.phone and -8 or -16), Size = UDim2.new(1, 0, 0, L.phone and 18 or 24), TextXAlignment = Enum.TextXAlignment.Center, Parent = p })
	Kit.arrive(p, 0, -8)
	task.delay(CFG.PlateSeconds, function()
		if plate == stage then
			plate = nil
			stage:Destroy()
		end
	end)
end

event.OnClientEvent:Connect(function(kind: string, now: any, news: any)
	if kind ~= "Progress" or type(now) ~= "table" then return end
	state = now
	refresh()
	refreshPrompt()
	if type(news) ~= "table" then return end
	if type(news.level) == "number" then levelGained(news.level) end
	for _, mark in ipairs((news.marks or {}) :: { any }) do
		for _, row in ipairs(R.opens(mark[1]) :: { any }) do
			if row.at == mark[2] and row.cards > 0 and mark[1] ~= "Willpower" then
				UI.toast(mark[1], mark[1] .. " " .. mark[2], Kit.count(row.cards, "new card", "new cards") .. " in your deck", "hope")
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------
local function step(by: number)
	if not open or open.kind then return end
	local i = table.find(TABS, open.tab) or 1
	show(TABS[(i - 1 + by) % #TABS + 1])
end
local function toggle()
	if open then close() elseif playing() and state then
		local _, kind = waiting()
		if kind then ctx.openDraw(kind) else start(state.free > 0 and "Character" or lastTab) end
	end
end
local function back()
	if open and open.kind and open.back then
		open.kind = nil
		build()
	else
		close()
	end
end
-- While the window is open its keys belong to it: Q would dodge otherwise. Every letter and number is held back except
-- the walking keys, unless one of those carries the printed Q or E (on AZERTY, Q sits where A is).
local WALK = { W = true, A = true, S = true, D = true }
local PAD = { Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2 }
bindKeys = function()
	local keys: { any } = table.clone(PAD)
	for code = string.byte("A"), string.byte("Z") do
		local letter = string.char(code)
		local key = (Enum.KeyCode :: any)[letter]
		local printed = { KeyCode = key }
		if not WALK[letter] or UI.keyIs(printed, "Q") or UI.keyIs(printed, "E") then table.insert(keys, key) end
	end
	for _, digit in ipairs({ "One", "Two", "Three", "Four", "Five", "Six" }) do table.insert(keys, (Enum.KeyCode :: any)[digit]) end
	ContextActionService:BindActionAtPriority(NAME, function(_: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		if inputState ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
		local key = input.KeyCode
		if key == Enum.KeyCode.ButtonB then back()
		elseif key == Enum.KeyCode.ButtonL1 then step(-1)
		elseif key == Enum.KeyCode.ButtonR1 then step(1)
		elseif input.UserInputType == Enum.UserInputType.Keyboard then
			if UI.keyIs(input, CFG.Key) then close()
			elseif UI.keyIs(input, "Q") then step(-1)
			elseif UI.keyIs(input, "E") then step(1) end
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, table.unpack(keys))
end
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if UserInputService:GetFocusedTextBox() then return end
	if open then
		if input.KeyCode == Enum.KeyCode.Escape then back() end
	elseif not processed and input.UserInputType == Enum.UserInputType.Keyboard and UI.keyIs(input, CFG.Key) and not UI.anyOverlay() then
		toggle()
	end
end)
-- the "Skills" button of the character menu
task.spawn(function()
	local client = script.Parent:WaitForChild("SkillsClient")
	local hook = client:WaitForChild("ToggleSkills") :: BindableEvent
	hook.Event:Connect(function() if open then close() else start(lastTab) end end)
end)

---------------------------------------------------------------------------
-- Life of the character and the screen
---------------------------------------------------------------------------
player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	if not playing() then close() end
	refreshPrompt()
end)
player.CharacterRemoving:Connect(function() close() end)
UI.OverlayChanged:Connect(refreshPrompt)
UI.InputModeChanged:Connect(function()
	if open and open.page then build() end
	refreshPrompt()
end)
local shape = ""
local function reshape()
	local L, scale = Kit.layout()
	local now = ("%s %.3f"):format(tostring(L.phone), scale)
	if now == shape then return end
	shape = now
	if open then build() end
	refreshPrompt()
end
local camera = workspace.CurrentCamera
if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(function() task.defer(reshape) end) end
UI.SettingsChanged:Connect(function() task.defer(reshape) end)
reshape()

task.spawn(function()
	local ok, _, _, now = pcall(function(): (any, any, any) return remote:InvokeServer("progress") end)
	if ok and type(now) == "table" and not state then state = now refreshPrompt() end
end)
