-- Elysium: Ringbearers — keeps every face whole when a picture does not load (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "FaceGuardClient".
-- The system itself is ReplicatedStorage.FaceGuard.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("FaceGuard")).start()
