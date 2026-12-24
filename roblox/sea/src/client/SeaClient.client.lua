--!strict
-- Purpose: starts the drawn sea, swimming and the tide's warning on this client.
-- Dependencies: SeaRender, SeaSwim, Sea, ElysiumUI (toast), the server's SeaTurns attribute. Installed as StarterPlayerScripts.SeaClient.
-- Public: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local here = script.Parent :: any
local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaClock = require(shared:WaitForChild("SeaClock"))
local SeaRender = require(here:WaitForChild("SeaRender"))
local SeaSwim = require(here:WaitForChild("SeaSwim"))
local UI = require(shared:WaitForChild("ElysiumUI")) :: any

SeaClock.start()
SeaSwim.start()
if not SeaRender.start() then
	warn("SeaClient: this device cannot draw the moving sea")
end
-- ships leave wakes and keep their decks dry, once the sailing system is in the place
local function board(ships: Instance)
	SeaRender.useShips((require :: any)(ships:WaitForChild("ShipClient")))
end
local ships = ReplicatedStorage:FindFirstChild("Ships")
if ships then
	task.spawn(board, ships)
end
RunService:BindToRenderStep("ElysiumSea", Enum.RenderPriority.Camera.Value + 1, function(dt)
	SeaRender.step(dt)
	SeaSwim.step(dt)
end)

-- Only those who stand on the bared reef are told; everybody else hears nothing.
local function warnReef()
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local ends = ReplicatedStorage:GetAttribute("SeaTurns")
	if not root or not root:IsA("BasePart") or type(ends) ~= "number" then
		return
	end
	local p = root.Position
	local left = math.floor(ends - SeaClock.now() + 0.5)
	if left > 0 and Sea.shore(p.X, p.Z) > Config.Bared.From and p.Y < Config.Bared.Below + 4 then
		UI.toast("SeaTurns", "The sea is coming back", ("The water turns in %d seconds. Make for the green land."):format(left), "warn")
	end
end
ReplicatedStorage:GetAttributeChangedSignal("SeaTurns"):Connect(warnReef)
