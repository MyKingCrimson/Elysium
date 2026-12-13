-- Elysium: put the map bundle in place. Run in Studio's command bar (edit mode, not Play)
-- after ElysiumMapBundle.rbxm has been inserted into Workspace.
-- Replaces only the map: Workspace.ElysiumMap, ServerStorage.CityInstances, Workspace.LiveCities
-- and the CityGates / CityGatesClient / ForestLife scripts. Every other script, the UI, combat,
-- weather, water, grass, horses, Lighting and the menu are left as they are.
local SS = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")
local SP = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local b = workspace:FindFirstChild("ElysiumMapBundle")
assert(b, "Insert ElysiumMapBundle.rbxm into Workspace first")
local function swap(name, newParent)
	local new = b:FindFirstChild(name)
	assert(new, "bundle is missing " .. name)
	for _, p in ipairs({ workspace, SS, SSS, SP }) do
		local old = p:FindFirstChild(name)
		if old and old ~= new then old:Destroy() print("MAP removed old " .. p.Name .. "." .. name) end
	end
	new.Parent = newParent
	if new:IsA("BaseScript") then new.Disabled = false end
	print("MAP placed " .. newParent.Name .. "." .. name)
end
local lc = workspace:FindFirstChild("LiveCities") if lc then lc:Destroy() end
swap("ElysiumMap", workspace)
swap("CityInstances", SS)
swap("CityGates", SSS)
swap("CityGatesClient", SP)
swap("ForestLife", SP)
b:Destroy()
-- 650k parts: streaming must be on (the map place used these values)
workspace.StreamingEnabled = true
workspace.StreamingMinRadius = 256
workspace.StreamingTargetRadius = 1280
-- other spawn points would compete with Hearthholm's
for _, s in ipairs(workspace:GetDescendants()) do
	if s:IsA("SpawnLocation") and s.Name ~= "HearthholmSpawn" then
		warn("MAP note: extra SpawnLocation at " .. s:GetFullName() .. " (left in place)")
	end
end
print("MAP done: the quality-pass map is in. Save the place (Ctrl+S).")
