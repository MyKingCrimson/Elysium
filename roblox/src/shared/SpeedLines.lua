--!strict
-- Purpose: streaks drawn from the screen edge towards the middle while the local player moves fast (sprint momentum, swings, the rope).
-- Dependencies: ReplicatedStorage.TraverseData, TraverseLocal, ElysiumTheme.
-- Public: SpeedLines.start(), .stop(), .stats().

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(ReplicatedStorage:WaitForChild("TraverseData"))
local Local = require(ReplicatedStorage:WaitForChild("TraverseLocal"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local LINES = Data.SpeedLines

local SpeedLines = {}

local player = Players.LocalPlayer :: Player
local gui: ScreenGui? = nil
local frames: { Frame } = {}
local connection: RBXScriptConnection? = nil
local random = Random.new()
local strength = 0
local sinceRedraw = 0

local function build(count: number): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.Name = "SpeedLines"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = LINES.DisplayOrder
	screen.Enabled = false
	for _ = 1, count do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0, 0.5)
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = Theme.Color.Ink
		frame.Active = false
		frame.Parent = screen
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		fade.Parent = frame
		table.insert(frames, frame)
	end
	screen.Parent = player:WaitForChild("PlayerGui")
	return screen
end

-- Puts every streak at a fresh angle round the screen, pointing at the middle.
local function shuffle(screen: ScreenGui, amount: number)
	local size = screen.AbsoluteSize
	local half = math.min(size.X, size.Y) / 2
	local long = LINES.Length[1] + (LINES.Length[2] - LINES.Length[1]) * amount
	local thick = LINES.Thick[1] + (LINES.Thick[2] - LINES.Thick[1]) * amount
	for _, frame in frames do
		-- a point on an oval that fits the screen, so wide screens get streaks on every side
		local angle = random:NextNumber(0, math.pi * 2)
		local outer = random:NextNumber(LINES.Inner, 1) + long
		local x, y = math.cos(angle) * size.X / 2 * outer, math.sin(angle) * size.Y / 2 * outer
		local length = half * long * random:NextNumber(0.6, 1)
		-- the frame's left end is the outer end; it is turned to point at the middle and fades towards it
		frame.Position = UDim2.fromOffset(size.X / 2 + x, size.Y / 2 + y)
		frame.Size = UDim2.fromOffset(length, thick)
		frame.Rotation = math.deg(math.atan2(-y, -x))
		frame.BackgroundTransparency = 1 - LINES.Alpha * amount * random:NextNumber(0.5, 1)
	end
end

local function step(dt: number)
	local screen = gui
	if not screen then return end
	local speed = Local.speed()
	local target = math.clamp((speed - LINES.From) / (LINES.Full - LINES.From), 0, 1)
	strength += math.clamp(target - strength, -dt / LINES.Fade, dt / LINES.Fade)
	if strength <= 0.01 then
		if screen.Enabled then screen.Enabled = false end
		return
	end
	screen.Enabled = true
	sinceRedraw += dt
	if sinceRedraw >= LINES.Redraw then
		sinceRedraw = 0
		shuffle(screen, strength)
	end
end

function SpeedLines.start()
	if connection then return end
	gui = build(LINES.Count[Local.quality() + 1] or LINES.Count[1])
	connection = RunService.Heartbeat:Connect(step)
end

function SpeedLines.stop()
	if connection then connection:Disconnect() end
	connection = nil
	if gui then gui:Destroy() end
	gui = nil
	table.clear(frames)
	strength = 0
end

function SpeedLines.stats(): { [string]: any }
	return { lines = #frames, strength = strength }
end

return SpeedLines
