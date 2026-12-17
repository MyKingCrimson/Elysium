--!strict
-- Purpose: starts the lens flares and the eye adaptation on this client and keeps them on the graphics setting.
-- Dependencies: ReplicatedStorage.LensFX.
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "LensClient".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LensFX = require(ReplicatedStorage:WaitForChild("LensFX"))

LensFX.start()

local player = Players.LocalPlayer :: Player
player:GetAttributeChangedSignal("Quality"):Connect(function()
	local level = player:GetAttribute("Quality")
	if type(level) == "number" then LensFX.setQuality(level) end
end)
