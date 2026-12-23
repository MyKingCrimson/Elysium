-- Sky v5 photo helper (Play, SERVER command bar): night. Freezes the clock at 0.5, full moon, aims the camera (moon).
local RS = game:GetService("ReplicatedStorage")
local WT = require(RS:WaitForChild("WorldTime"))
WT.setScale(0.001)
WT.setMoonPhase(4)
WT.setClock(0.5)
RS:SetAttribute("SkyShot", "moon")
print("SKYSHOT night set")
