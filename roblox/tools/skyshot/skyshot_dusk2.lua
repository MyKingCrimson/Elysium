-- Sky v5 photo helper (Play, SERVER command bar): dusk. Freezes the clock at 16.9, full moon, aims the camera (sun).
local RS = game:GetService("ReplicatedStorage")
local WT = require(RS:WaitForChild("WorldTime"))
WT.setScale(0.001)
WT.setMoonPhase(4)
WT.setClock(16.9)
RS:SetAttribute("SkyShot", "sun")
print("SKYSHOT dusk2 set")
