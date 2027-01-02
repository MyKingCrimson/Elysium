-- Elysium playtest: a copy of every script that install_diving.lua touches, taken just before it runs, so that this one step can be taken back (undo_diving.lua takes ALL of diving out).
-- MODE "keep" before the installer. MODE "undo" puts them back: only as long as nothing else went into these scripts after it; later than that, take the backup of the file. Edit mode, Play stopped.
local MODE: string = MODE or "keep"
local PATHS = {
	"ReplicatedStorage.Diving", "ReplicatedStorage.MorayMotion", "ReplicatedStorage.MorayRig", "ReplicatedStorage.WaterEdge",
	"ReplicatedStorage.ElysiumTheme", "ReplicatedStorage.ItemData", "ReplicatedStorage.ControlsData", "ReplicatedStorage.Locomotion",
	"ReplicatedStorage.Craft.RecipeConfig", "ReplicatedStorage.Craft.CraftData", "ReplicatedStorage.Craft.Recipes",
	"ServerScriptService.DiveService", "ServerScriptService.DiveServer", "ServerScriptService.GameServer", "ServerScriptService.LootService",
	"ServerScriptService.CombatServer", "ServerScriptService.AdminServer",
	"StarterPlayer.StarterPlayerScripts.SeaSwim", "StarterPlayer.StarterPlayerScripts.AdminClient", "StarterPlayer.StarterPlayerScripts.CombatClient",
}
local ServerStorage = game:GetService("ServerStorage")
local NAME = "OpenSeaScripts"
local function find(path: string): (any, any)
	local node, above: any, any = game, nil
	for part in string.gmatch(path, "[^.]+") do
		above, node = node, node and node:FindFirstChild(part)
	end
	return node, above
end
local keep = ServerStorage:FindFirstChild(NAME)
if MODE == "keep" then
	assert(not keep, "already kept: undo it or throw ServerStorage." .. NAME .. " away first")
	local new = Instance.new("Folder")
	new.Name = NAME
	for _, path in PATHS do
		local s = find(path)
		assert(s, "missing " .. path)
		local copy = s:Clone()
		copy.Name = path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = new
	end
	new.Parent = ServerStorage
	return "kept " .. #PATHS .. " scripts"
end
assert(MODE == "undo" and keep, "nothing kept")
for _, path in PATHS do assert(find(path) and keep:FindFirstChild(path), "missing " .. path) end
for _, path in PATHS do
	local now, above = find(path)
	local old = keep:FindFirstChild(path)
	if path == "ReplicatedStorage.Diving" then -- with its parts, of which there are more now
		now:Destroy()
		old.Name = "Diving"
		old.Parent = above
	else
		now.Source = old.Source
	end
end
keep:Destroy()
return "undone: " .. #PATHS .. " scripts as they were"
