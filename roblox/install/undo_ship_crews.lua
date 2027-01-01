-- Elysium: puts the ship scripts back as they were before install_ship_crews.lua. Run in Edit mode from the command bar.
local backup = game:GetService("ServerStorage"):FindFirstChild("ShipCrewsInstallBackup")
assert(backup, "no backup, nothing was changed")
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
-- shared with other installers: what this one did there is harmless and stays, so that nobody else's later lines are lost
local SHARED = { ["ServerScriptService.GameServer"] = true, ["ServerScriptService.NpcService"] = true, ["ReplicatedStorage.ItemData"] = true, ["ReplicatedStorage.ControlsData"] = true }
local put, gone = 0, 0
for _, was in backup:GetChildren() do
	local s = not SHARED[was.Name] and find(was.Name)
	if s then
		s.Source = was.Source
		put += 1
	end
end
for _, path in { "ReplicatedStorage.Ships.ShipFigures", "ServerScriptService.ShipSailors" } do
	local s = find(path)
	if s then
		s:Destroy()
		gone += 1
	end
end
print(("[ShipCrewsUndo] done: %d scripts put back, %d taken out"):format(put, gone))
