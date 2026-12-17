-- Sky v5 photo helper (Play, SERVER command bar): north. Freezes the clock at 15, full moon, aims the camera (north).
local RS = game:GetService("ReplicatedStorage")
local WT = require(RS:WaitForChild("WorldTime"))
WT.setScale(0.001)
WT.setMoonPhase(4)
WT.setClock(15)
RS:SetAttribute("SkyShot", "north")
print("SKYSHOT north set")
