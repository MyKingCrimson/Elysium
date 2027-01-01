-- HairClient: starts the sway of tails and braids on this player's machine. Logic lives in ReplicatedStorage.HairSway.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("HairSway")).start()
