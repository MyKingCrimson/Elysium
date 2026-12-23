-- Sky v5 photo helper (Play, SERVER command bar): noon. Freezes the clock at 12, full moon, aims the camera (sun).
local RS = game:GetService("ReplicatedStorage")
local WT = require(RS:WaitForChild("WorldTime"))
WT.setScale(0.001)
WT.setMoonPhase(4)
WT.setClock(12)
RS:SetAttribute("SkyShot", "sun")
print("SKYSHOT noon set")
