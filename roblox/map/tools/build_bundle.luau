-- Build a one-file bundle of the map for an existing place (such as the playtest), so the map
-- can be swapped in without touching the game systems already installed there.
--   lune run roblox/map/tools/build_bundle.luau [outDir]
-- Writes <outDir>/ElysiumMapBundle.rbxm: a Folder "ElysiumMapBundle" holding the ElysiumMap
-- model, CityInstances and the three map scripts (disabled). Insert it into Workspace, then run
-- install/place_map_bundle.lua in the command bar to put each piece where it belongs.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")
local outDir = process.args[1] or "roblox/map/build"
local Builder = require("../src/MapBuilder")
local Towns = require("../src/MapTowns")
local Cities = require("../src/MapCities")
local Data = require("../src/MapData")
local game = roblox.Instance.new("DataModel")
local bundle = roblox.Instance.new("Folder")
bundle.Name = "ElysiumMapBundle"
local root, stats, cityStore = Builder.build(Data, {
	env = { Instance = roblox.Instance, Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum, UDim2 = roblox.UDim2, Font = roblox.Font },
	towns = Towns, cities = Cities, parent = bundle,
})
cityStore.Parent = bundle
local function script(class, name, path)
	local s = roblox.Instance.new(class)
	s.Name = name
	s.Source = fs.readFile(path)
	s.Disabled = true
	s.Parent = bundle
end
script("Script", "CityGates", "roblox/map/runtime/CityGates.server.lua")
script("LocalScript", "CityGatesClient", "roblox/map/runtime/CityGates.client.lua")
script("LocalScript", "ForestLife", "roblox/map/runtime/ForestLife.client.lua")
fs.writeFile(outDir .. "/ElysiumMapBundle.rbxm", roblox.serializeModel({ bundle }))
print(string.format("bundle: %d parts", stats.parts))
