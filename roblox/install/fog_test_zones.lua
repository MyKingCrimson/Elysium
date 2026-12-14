-- Fog rework: test zones for a Studio check (Edit mode, command bar). Not for the real map:
-- the map remake places the real zones (contract in roblox/SYSTEMS.md, "Fog").
-- Puts Workspace.FogZones (Persistent) with three zones east of the spawn:
--   a Valley zone (always on, so it can be seen at noon), 200 studs east;
--   a FogWall ring 700 studs east (ball, 260 radius, fog builds 150 studs before the edge)
--   with a Clear ball (120 radius, Priority 1) in its centre.
-- Run again to rebuild; delete Workspace.FogZones.Test to remove them.
local CollectionService = game:GetService("CollectionService")
local spawnPart = workspace:FindFirstChild("HearthholmSpawn", true) or workspace:FindFirstChildOfClass("SpawnLocation")
local origin = spawnPart and spawnPart.Position or Vector3.zero
local root = workspace:FindFirstChild("FogZones")
if not root then
	root = Instance.new("Model")
	root.Name = "FogZones"
	root.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	root.Parent = workspace
end
local old = root:FindFirstChild("Test")
if old then old:Destroy() end
local test = Instance.new("Folder")
test.Name = "Test"
test.Parent = root
local function zone(name, shape, size, offset, attrs)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Position = origin + offset
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	for k, v in pairs(attrs) do p:SetAttribute(k, v) end
	CollectionService:AddTag(p, "FogZone")
	p.Parent = test
	return p
end
zone("TestValley", Enum.PartType.Block, Vector3.new(160, 80, 160), Vector3.new(200, 0, 0), { FogLook = "Valley", When = "Always", FeatherIn = 40 })
zone("TestFogWall", Enum.PartType.Ball, Vector3.new(520, 520, 520), Vector3.new(700, 0, 0), { FogLook = "FogWall", FeatherIn = 60, FeatherOut = 150 })
zone("TestClearCity", Enum.PartType.Ball, Vector3.new(240, 240, 240), Vector3.new(700, 0, 0), { FogLook = "Clear", Priority = 1, FeatherIn = 40 })
print("[fog test zones] placed round", origin)
