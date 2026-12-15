-- ClothClient: starts the cloth simulation on this player's machine. Logic lives in ReplicatedStorage.ClothSim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("ClothSim")).start()
