-- Elysium: Ringbearers — draws every face as one picture instead of four to six (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "FaceBakeClient".
-- The system itself is ReplicatedStorage.FaceBake.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("FaceBake")).start()
