--!strict
-- Purpose: starts pole swinging, the grappling hook and speed lines on this client, in that order.
-- Dependencies: ReplicatedStorage.TraverseLocal, PoleSwing, Grapple, SpeedLines.
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "TraverseClient".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpeedLines = require(ReplicatedStorage:WaitForChild("SpeedLines"))

require(ReplicatedStorage:WaitForChild("TraverseLocal")).start()
require(ReplicatedStorage:WaitForChild("PoleSwing")).start()
require(ReplicatedStorage:WaitForChild("Grapple")).start()
SpeedLines.start()

-- the number of streaks follows the graphics setting
local player = Players.LocalPlayer :: Player
player:GetAttributeChangedSignal("Quality"):Connect(function()
	SpeedLines.stop()
	SpeedLines.start()
end)
