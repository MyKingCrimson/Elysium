-- Build the Elysium map with Lune (https://lune-org.github.io) and save it as Roblox files.
--   lune run roblox/map/tools/build_place.luau [outDir]
-- Writes <outDir>/ElysiumMap.rbxl (a whole place: map, lighting, streaming on)
-- and <outDir>/ElysiumMap.rbxm (just the map model, to drop into another place).

local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")

local outDir = process.args[1] or "build"
local Builder = require("../src/MapBuilder")
local Towns = require("../src/MapTowns")
local Data = require("../src/MapData")

local game = roblox.Instance.new("DataModel")
local workspace = game:GetService("Workspace")
local lighting = game:GetService("Lighting")

local t0 = os.clock()
local root, stats = Builder.build(Data, {
	env = {
		Instance = roblox.Instance,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		Enum = roblox.Enum,
	},
	towns = Towns,
	parent = workspace,
	lighting = lighting,
	workspace = workspace,
})

if not fs.isDir(outDir) then
	fs.writeDir(outDir)
end
fs.writeFile(outDir .. "/ElysiumMap.rbxl", roblox.serializePlace(game))
fs.writeFile(outDir .. "/ElysiumMap.rbxm", roblox.serializeModel({ root }))
print(string.format("built in %.1fs: %d parts (%d terrain triangles, %d trees and props, %d towns, %d houses)",
	os.clock() - t0, stats.parts, stats.triangles, stats.trees, stats.towns, stats.houses))
print(string.format("parts: towns and landmarks %d, nature %d, other %d", stats.townParts, stats.natureParts,
	stats.parts - stats.townParts - stats.natureParts))
local kinds = {}
for k, v in pairs(stats.byKind or {}) do
	table.insert(kinds, { k, v })
end
table.sort(kinds, function(a, b) return a[2] > b[2] end)
for _, kv in ipairs(kinds) do
	print(string.format("  %-14s %d", kv[1], kv[2]))
end
