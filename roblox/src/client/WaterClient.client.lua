-- Elysium: Ringbearers — starts the sea, tides and rivers (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "WaterClient".
-- The system itself is ReplicatedStorage.WaterSystem.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Water = require(ReplicatedStorage:WaitForChild("WaterSystem"))
Water.start()
