--!strict
-- Purpose: starts the strike effects on this client: sword wind off swings, blood from hits, cracks where bodies are driven into walls and floors.
-- Dependencies: ReplicatedStorage.StrikeFX (reads the Quality attribute itself, so no setting hook is needed here).
-- Public: none. Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "StrikeClient".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StrikeFX = require(ReplicatedStorage:WaitForChild("StrikeFX"))
local BreathFX = require(ReplicatedStorage:WaitForChild("BreathFX"))

StrikeFX.start()
BreathFX.start() -- a creature's breath, drawn with the same pieces
