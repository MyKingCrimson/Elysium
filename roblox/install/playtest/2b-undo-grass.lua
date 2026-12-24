-- Elysium playtest: takes the new grass (step 2b) out again. Edit mode.
if game:GetService("RunService"):IsRunning() then return "stopped, Play is running" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, this file is not the playtest: " .. game.Name end
local RS, bak = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"):FindFirstChild("GrassBefore2b")
if not bak then return "stopped, there is no backup GrassBefore2b" end
local said = {}
for _, n in { "WorldTouch", "GrassMeadowMeshes", "GrassMeadow", "GrassRings", "GrassTouch", "GrassSystem", "GrassReactions" } do
	local m, b = RS:FindFirstChild(n), bak:FindFirstChild(n)
	if b and m then
		m.Source = b.Source
		table.insert(said, n .. " " .. #m.Source)
	elseif m then
		m:Destroy()
		table.insert(said, n .. " removed")
	end
end
local parts = RS:FindFirstChild("GrassMeadowParts")
if parts then parts:Destroy() end
local b = bak:FindFirstChild("MistAweExtra_before")
if b then
	for _, d in game:GetService("StarterPlayer"):GetDescendants() do
		if d:IsA("LocalScript") and d.Name == "MistAweExtra" then d.Source = b.Source end
	end
end
return "step 2b out: " .. table.concat(said, ", ")
