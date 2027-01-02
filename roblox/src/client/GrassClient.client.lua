-- Elysium: Ringbearers — starts the wind-and-footstep grass (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "GrassClient".
-- The system itself is ReplicatedStorage.GrassSystem.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Grass = require(ReplicatedStorage:WaitForChild("GrassSystem"))
Grass.start()
require(ReplicatedStorage:WaitForChild("GrassReactions")).start()
-- the woods' flowers, mushrooms and hanging things; does nothing while there are no shapes or recipes
if not game:IsLoaded() then game.Loaded:Wait() end
local Plants = ReplicatedStorage:FindFirstChild("PlantLayer")
if Plants then require(Plants).start() end
