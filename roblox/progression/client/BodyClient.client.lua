--!strict
-- Purpose: crouching and sitting with the key, the pad and the touch button; the lower camera; what fear, dazzling and darkness look like; running away while afraid; seeing in the dark (Night Eyes).
-- Dependencies: BodyConfig, ElysiumUI, Parkour, SkillRemote ("stance"), CardRemote (Dread, Firm, Flee, Blind), character attribute Stance, player attributes CardNightEyes and InCave.
-- Public API: none. The server decides the stance and the fear (StanceService, FearService).

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local B = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("BodyConfig")) :: any
local N, BLIND = B.Stance, B.Blind
local CAMP = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("CampConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local PARKOUR = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local player = Players.LocalPlayer :: Player
local PRIORITY = 1900 -- under the cards (CardKeyClient), over the plain buttons of the pad

local function body(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return char, hum, root and root:IsA("BasePart") and root or nil
end

---------------------------------------------------------------------------
-- The key: a tap crouches or stands up, holding sits down
---------------------------------------------------------------------------
local askedAt, hinted = 0, false
local function ask(want: string)
	if os.clock() - askedAt < N.Every then return end
	askedAt = os.clock()
	task.spawn(function()
		local sent, ok, words = pcall(function(): (any, any) return skills:InvokeServer("stance", { want = want }) end)
		if sent and not ok and words then UI.toast(want == "camp" and "Camp" or "Stance", words, nil, nil, 2) end
		if sent and ok and want == "sit" and not hinted then
			hinted = true
			UI.toast("Camp", "Hold the same key again to light a fire, or to cook at one.", nil, nil, 4)
		end
	end)
end
-- the slide, climbs, ropes, the saddle and the water keep the key
local function free(): boolean
	local char, hum, root = body()
	if not (char and hum and root) or UI.anyOverlay() then return false end
	if hum.SeatPart or PARKOUR.Local.busy or char:GetAttribute("Swim") or char:GetAttribute("Traverse") or char:GetAttribute("Parkour") then return false end
	if hum.FloorMaterial == Enum.Material.Air then return false end
	return char:GetAttribute("Stance") ~= nil or not PARKOUR.fastEnough(root, hum)
end
local down: number? = nil
local function press(state: Enum.UserInputState): boolean
	if state == Enum.UserInputState.Begin then
		if not free() then return false end
		local at = os.clock()
		down = at
		local char = player.Character
		local stance = char and char:GetAttribute("Stance")
		local sitting = stance == "sit" or stance == "lie"
		task.delay(sitting and CAMP.Hold or N.Hold, function()
			if down ~= at then return end
			down = nil
			if not free() then return end
			local cook = sitting and B.value("CookOn") == 1 and _G.CookUI
			if cook and cook.near() then cook.open() else ask(sitting and "camp" or "sit") end
		end)
		return true
	end
	if down then
		down = nil
		local char = player.Character
		if state == Enum.UserInputState.End and char then ask(char:GetAttribute("Stance") and "stand" or "crouch") end
	end
	return false
end
ContextActionService:BindActionAtPriority("BodyLow", function(_, state: Enum.UserInputState): Enum.ContextActionResult
	press(state)
	return Enum.ContextActionResult.Pass -- others use this key in the air, in the water and on a ship
end, true, PRIORITY, (Enum.KeyCode :: any)[N.Key])
ContextActionService:SetTitle("BodyLow", "Crouch")
ContextActionService:BindActionAtPriority("BodyLowPad", function(_, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin and not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then return Enum.ContextActionResult.Pass end
	return press(state) and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
end, false, PRIORITY, (Enum.KeyCode :: any)[N.Pad])
UserInputService.JumpRequest:Connect(function()
	local char = player.Character
	local stance = char and char:GetAttribute("Stance")
	if stance == "crouch" or stance == "sit" or stance == "lie" then ask("stand") end
end)

---------------------------------------------------------------------------
-- The lamp at the belt: in the dark under the open sky here, in the mines by MineView
---------------------------------------------------------------------------
local offered = false
local function lampKey(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	local pad = input.KeyCode == (Enum.KeyCode :: any)[B.Lamp.Pad]
	if state ~= Enum.UserInputState.Begin or UI.anyOverlay() or pad and not UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2) then return Enum.ContextActionResult.Pass end
	local char = player.Character
	if char then ask(char:GetAttribute("Lamp") and "lampOff" or "lampOn") end
	return pad and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
end
local function offerLamp()
	local hour = Lighting.ClockTime
	local want = B.value("LampOn") == 1 and (hour > B.Lamp.Night[1] or hour < B.Lamp.Night[2]) and player:GetAttribute("InCave") == nil
	if want == offered then return end
	offered = want
	if not want then return ContextActionService:UnbindAction("BodyLamp") end
	ContextActionService:BindActionAtPriority("BodyLamp", lampKey, true, PRIORITY, (Enum.KeyCode :: any)[B.Lamp.Key], (Enum.KeyCode :: any)[B.Lamp.Pad])
	ContextActionService:SetTitle("BodyLamp", "Lamp")
end
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(offerLamp)
player:GetAttributeChangedSignal("InCave"):Connect(offerLamp)
B.Changed("LampOn", offerLamp)
offerLamp()
-- in the mines MineView already lights the way for its own player: not twice
local function ownLamp()
	local char = player.Character
	local light = char and char:FindFirstChild("BeltLight", true)
	if light and light:IsA("PointLight") then light.Enabled = player:GetAttribute("InCave") == nil end
end
local function watchLamp(char: Model)
	char.ChildAdded:Connect(function(x)
		if x.Name ~= "BeltLamp" then return end
		local glass = x:WaitForChild("Glass", 2)
		if glass and glass:WaitForChild("BeltLight", 2) then ownLamp() end
	end)
end
if player.Character then watchLamp(player.Character) end
player.CharacterAdded:Connect(watchLamp)
player:GetAttributeChangedSignal("InCave"):Connect(ownLamp)

---------------------------------------------------------------------------
-- The picture: dark edges before a fear, a pale or dark veil when blinded
---------------------------------------------------------------------------
local root = UI.screen("ElysiumBody", 3)
local function veil(name: string, props: any): Frame
	props.Name, props.BorderSizePixel, props.BackgroundTransparency, props.Visible, props.Parent = name, 0, 1, false, root
	return UI.new("Frame", props)
end
local EDGE = 0.34 -- of the screen, from each side
local edges: { Frame } = {}
for i, turn in ipairs({ 0, 90, 180, 270 }) do
	local flat = turn % 180 == 0
	local e = veil("Edge" .. i, {
		BackgroundColor3 = UI.Color.Scrim, Size = flat and UDim2.fromScale(EDGE, 1) or UDim2.fromScale(1, EDGE),
		AnchorPoint = Vector2.new(turn == 180 and 1 or 0, turn == 270 and 1 or 0), Position = UDim2.fromScale(turn == 180 and 1 or 0, turn == 270 and 1 or 0),
	})
	UI.new("UIGradient", { Rotation = turn, Transparency = NumberSequence.new(0, 1), Parent = e })
	table.insert(edges, e)
end
local cover = veil("Cover", { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
local words = UI.text("Judgement", "", { Name = "Words", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.8, 0.08), TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, ZIndex = 3, Parent = root })
UI.halo(words)

local EDGES_AT = 0.4 -- how see-through the edges are at their darkest
local turns: { [any]: number } = {}
-- fades something in, keeps it, and lets it go; a newer call wins
local function swell(key: any, things: { Frame }, peak: number, inFor: number, stay: number, outFor: number)
	local mine = (turns[key] or 0) + 1
	turns[key] = mine
	for _, t in ipairs(things) do
		t.Visible = true
		UI.tween(t, inFor, { BackgroundTransparency = peak })
	end
	task.delay(inFor + stay, function()
		if turns[key] ~= mine then return end
		for _, t in ipairs(things) do UI.tween(t, outFor, { BackgroundTransparency = 1 }) end
		task.wait(outFor + 0.05)
		if turns[key] == mine then for _, t in ipairs(things) do t.Visible = false end end
	end)
end
local spoken = 0
local function say(text: string, seconds: number)
	spoken += 1
	local mine = spoken
	words.Text = UI.styleText("Judgement", text)
	UI.tween(words, UI.Motion.Panel, { TextTransparency = 0 })
	task.delay(seconds, function() if spoken == mine then UI.tween(words, UI.Motion.Panel, { TextTransparency = 1 }) end end)
end

---------------------------------------------------------------------------
-- What the server tells
---------------------------------------------------------------------------
local flee: { from: Vector3, till: number }? = nil
local SHOW: { [string]: (any) -> () } = {
	Dread = function(d)
		swell("edges", edges, EDGES_AT, d.time, 0.2, 0.5)
		say("Raise your guard", d.time)
	end,
	Firm = function() say("You stand firm", 1.2) end,
	Flee = function(d)
		flee = { from = d.from, till = os.clock() + d.time }
		swell("edges", edges, EDGES_AT, 0.1, math.max(0, d.time - 0.4), 0.4)
		say("Fear takes you", d.time)
	end,
	Blind = function(d)
		cover.BackgroundColor3 = d.kind == "Bright" and UI.Color.Ink or UI.Color.Abyss
		swell("cover", { cover }, 1 - BLIND.Cover, BLIND.In, d.time * 0.4, d.time * 0.6)
	end,
}
-- the prompts on the fallen: for their own group only
local CollectionService = game:GetService("CollectionService")
local mates: { [Instance]: boolean } = {}
local members: { any } = {}
local function known(p: Instance)
	if not p:IsA("ProximityPrompt") then return end
	local char = p:FindFirstAncestorOfClass("Model")
	-- the server hides both while somebody is carried; here only the distance says no
	p.MaxActivationDistance = char and char ~= player.Character and mates[char] and B.Rescue.Reach or 0
end
local function sort()
	table.clear(mates)
	for _, m in ipairs(members) do
		local who = m.id and Players:GetPlayerByUserId(m.id)
		local char = m.char or who and who.Character
		if char then mates[char] = true end
	end
	for _, p in ipairs(CollectionService:GetTagged("Fallen")) do known(p) end
end
CollectionService:GetInstanceAddedSignal("Fallen"):Connect(sort)
SHOW.Group = function(d)
	members = d.members or {}
	sort()
end
SHOW.LetGo = function() for _, p in ipairs(CollectionService:GetTagged("Fallen")) do if p:IsA("ProximityPrompt") then p:InputHoldEnd() end end end
task.spawn(function()
	local wire = ReplicatedStorage:WaitForChild("CardRemote", 60)
	if not (wire and wire:IsA("RemoteEvent")) then return end
	wire.OnClientEvent:Connect(function(kind: string, d: any)
		local fn = SHOW[kind]
		if fn and type(d) == "table" then fn(d) end
	end)
end)

-- after the controls of the game have spoken, fear has the last word on where the feet go
RunService:BindToRenderStep("ElysiumBodyFlee", Enum.RenderPriority.Input.Value + 1, function()
	local f = flee
	if not f then return end
	local char, hum, at = body()
	if os.clock() > f.till or not (char and hum and at) or char:GetAttribute("Afraid") == nil and os.clock() > f.till - 0.8 then
		flee = nil
		return
	end
	local off = (at.Position - f.from) * Vector3.new(1, 0, 1)
	if off.Magnitude > 0.1 then hum:Move(off.Unit, false) end
end)

---------------------------------------------------------------------------
-- The camera goes down with the body; steps end the sitting
---------------------------------------------------------------------------
local low = 0
RunService:BindToRenderStep("ElysiumBodyCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local char, hum = body()
	local stance = char and char:GetAttribute("Stance")
	local goal = stance == "crouch" and N.Crouch.camera or stance == "lie" and N.Lie.camera or (stance == "sit" or stance == "crawl") and N.Sit.camera or 0
	if (stance == "sit" or stance == "lie") and hum and hum.MoveDirection.Magnitude > 0.3 then ask("stand") end
	if goal == 0 and low < 0.01 then
		low = 0
		return
	end
	low += (goal - low) * (1 - math.exp(-dt * 3 / N.Ease))
	local cam = workspace.CurrentCamera
	if cam and cam.CameraType ~= Enum.CameraType.Scriptable then cam.CFrame += Vector3.new(0, -low, 0) end
end)

---------------------------------------------------------------------------
-- Night Eyes: the dark is less dark, for this player only
---------------------------------------------------------------------------
local eyes: ColorCorrectionEffect? = nil
local lit = false
local function see()
	local hour = Lighting.ClockTime
	local want = player:GetAttribute("CardNightEyes") ~= nil and (player:GetAttribute("InCave") ~= nil or hour > BLIND.Night[1] or hour < BLIND.Night[2])
	if want == lit then return end
	lit = want
	local e = eyes
	if not e then
		e = Instance.new("ColorCorrectionEffect")
		e.Name, e.Parent = "NightEyes", Lighting
		eyes = e
	end
	UI.tween(e, BLIND.Eyes.ease, { Brightness = want and BLIND.Eyes.brightness or 0, Contrast = want and BLIND.Eyes.contrast or 0 })
end
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(see)
player:GetAttributeChangedSignal("InCave"):Connect(see)
player:GetAttributeChangedSignal("CardNightEyes"):Connect(see)
see()
