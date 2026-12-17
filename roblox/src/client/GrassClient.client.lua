-- Elysium: Ringbearers — starts the wind-and-footstep grass (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "GrassClient".
-- The system itself is ReplicatedStorage.GrassSystem.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Grass = require(ReplicatedStorage:WaitForChild("GrassSystem"))
Grass.start()
require(ReplicatedStorage:WaitForChild("GrassReactions")).start()
