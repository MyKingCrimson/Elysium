-- Elysium playtest: back from round 2 of the grass to round 1 (step 2b). Edit mode.
if game:GetService("RunService"):IsRunning() then return "stopped, Play is running" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, this file is not the playtest: " .. game.Name end
local RS, bak = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"):FindFirstChild("GrassBefore2c")
local oldParts = bak and bak:FindFirstChild("GrassMeadowParts")
if not oldParts then return "stopped, there is no backup GrassBefore2c" end
local NAMES = { "GrassMeadow", "GrassRings", "GrassTouch", "GrassSystem", "GrassMeadowMeshes" }
for _, n in NAMES do
	if not (bak:FindFirstChild(n) and RS:FindFirstChild(n)) then return "stopped, nothing changed: missing " .. n end
end
local said = {}
for _, n in NAMES do
	RS[n].Source = bak[n].Source
	table.insert(said, n .. " " .. #RS[n].Source)
end
local parts = RS:FindFirstChild("GrassMeadowParts")
if parts then parts:Destroy() end
oldParts:Clone().Parent = RS
bak:Destroy()
return "step 2c out, round 1 is back: " .. table.concat(said, ", ")
