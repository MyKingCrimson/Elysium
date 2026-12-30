--!strict
-- Purpose: the diver's screen: breath, which water this is and how deep, cold, what the sea has given; one line of warning; touch buttons.
-- Dependencies: DiveConfig, DiveRules (band, limit), ElysiumUI, ElysiumTheme.Dive. Client only; hidden on land.
-- Public: start({ up, down, strong, kick }), step(dt, view), warn(text).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Rules = require(here:WaitForChild("DiveRules")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local DIVE = UI.Theme.Dive

local Hud = {}
local WIDTH, BOTTOM = 380, 250
local PLATE = 0.35 -- lighter than the theme's own plate: the sea stays in sight
local STEP = 0.1 -- the numbers change ten times a second at most

local gui: ScreenGui
local breath: any, cold: any
local waterName: TextLabel, depthText: TextLabel, line: TextLabel, given: TextLabel
local buttons: Frame
local linePlate: Frame -- under the warning, so that it is read against any water
local wait, said, saidUntil = 0, "", 0
local low = false

local function set(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

function Hud.warn(text: string)
	said, saidUntil = text, os.clock() + 3
end

-- The one thing the diver must know now.
local function warning(v: any): string
	if os.clock() < saidUntil then
		return said
	elseif v.held and v.heed >= Config.Guard.Turns then
		return ("%s has heard you. Lie still, or get out."):format(v.held)
	elseif v.under and v.breath <= 0 then
		return "Up. Now."
	elseif v.turn then
		return if v.broken then "Turn back now. The deep is breaking your ribs." elseif v.squeezed > 0 then "Turn back now. You are too deep for these lungs." else "Turn back now. This breath only just reaches the air."
	elseif v.squeezed > Config.Pressure.HurtFrom then
		return "Your ribs are giving way."
	elseif v.under and v.breath < v.full * Config.Breath.Low then
		return "Your chest is burning."
	elseif v.held and v.heed >= Config.Guard.Stirs then
		return ("%s is listening. She hears strokes, light, and taking."):format(v.held)
	elseif v.squeezed > 0 then
		return "The sea leans on you. Every breath is shorter here."
	elseif v.cold >= 1 then
		return "You have stopped shivering."
	elseif v.cold > Config.Cold.Numb then
		return "You can't feel your hands."
	end
	return ""
end

function Hud.step(dt: number, v: any)
	local show = v.swimming or (v.rules ~= nil and v.breath < v.full * 0.98)
	if gui.Enabled ~= show then
		gui.Enabled = show
	end
	if not show then
		return
	end
	wait -= dt
	if wait > 0 then
		return
	end
	wait = STEP
	local share = v.breath / math.max(v.full, 1)
	breath.set(share)
	local isLow = v.turn or v.under and share < Config.Breath.Low
	if isLow ~= low then
		low = isLow
		breath.fill.BackgroundColor3 = if low then DIVE.Low else DIVE.Breath
	end
	cold.set(v.cold)
	cold.frame.Visible = v.cold > 0.02
	set(waterName, Config.Bands[(Rules.band(v.depth))].name)
	set(depthText, tostring(math.floor(v.depth + 0.5)))
	set(line, warning(v))
	linePlate.Visible = line.Text ~= ""
	linePlate.BackgroundTransparency = if v.turn then PLATE * (0.5 + 0.5 * math.cos(os.clock() * 6)) else PLATE -- the one that saves a life beats like a heart
	local left = Config.Given.Finds - v.taken
	set(given, if v.taken == 0 then "" elseif left > 0 then ("%d more is given"):format(left) elseif left == 0 then "No more is given" else ("%d more than was given"):format(-left))
	buttons.Visible = UI.isTouch() and v.swimming
end

local function touch(text: string, y: number, x: number, down: (boolean) -> ())
	local b = UI.button(text, nil, { Size = UDim2.fromOffset(104, 72), Position = UDim2.new(1, x, 1, y), AnchorPoint = Vector2.new(1, 1), Parent = buttons })
	b.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			down(true)
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			down(false)
		end
	end)
end

function Hud.start(on: { up: (boolean) -> (), down: (boolean) -> (), strong: () -> (), kick: () -> () })
	local root, screen = UI.screen("Dive", 4)
	gui = screen
	gui.Enabled = false
	local box = UI.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -BOTTOM), Size = UDim2.fromOffset(WIDTH, 92), Parent = root })
	-- a dark plate, so the words stand out against bright water and pale sand
	UI.new("Frame", { BackgroundColor3 = UI.Theme.Color.HudPlate, BackgroundTransparency = PLATE, Position = UDim2.fromOffset(-12, -6), Size = UDim2.new(1, 24, 0, 60), ZIndex = 0, Parent = box })
	linePlate = UI.new("Frame", { BackgroundColor3 = UI.Theme.Color.HudPlate, BackgroundTransparency = PLATE, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -8), Size = UDim2.fromOffset(WIDTH + 40, 30), Visible = false, ZIndex = 0, Parent = box })
	line = UI.text("Prose", "", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(WIDTH + 200, 30), TextXAlignment = Enum.TextXAlignment.Center, Parent = box })
	waterName = UI.text("HudLabel", "", { Size = UDim2.new(0.6, 0, 0, 22), Parent = box })
	depthText = UI.text("HudValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Right, Parent = box })
	breath = UI.bar(DIVE.Breath, 10, { Position = UDim2.fromOffset(0, 28), Parent = box })
	cold = UI.bar(DIVE.Cold, 4, { Position = UDim2.fromOffset(0, 43), Parent = box })
	cold.set(0)
	given = UI.text("Small", "", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, Parent = box })
	for _, label in { line, waterName, depthText, given } do
		UI.halo(label)
	end
	buttons = UI.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = root })
	touch("Up", -330, -40, on.up)
	touch("Down", -250, -40, on.down)
	touch("Strong", -330, -154, function(pressed)
		if pressed then
			on.strong()
		end
	end)
	touch("Kick", -250, -154, function(pressed)
		if pressed then
			on.kick()
		end
	end)
end

return Hud
