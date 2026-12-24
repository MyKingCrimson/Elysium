-- Offline data test: every reference in the lore data resolves, every outfit item exists.
local LoreRegistry = require(ROOT:WaitForChild("LoreRegistry"))
local reg = LoreRegistry.get()
local problems = LoreRegistry.validate(reg, function(id) return KNOWN_ITEMS[id] == true end)
for id, outfit in pairs(reg.outfits) do
	for slot, item in pairs(outfit) do
		if not KNOWN_ITEMS[item] then table.insert(problems, "outfit " .. id .. "." .. slot .. ": item " .. item .. " not found") end
	end
end
for what, list in pairs({ gear = reg.gear, people = reg.people }) do
	for id in pairs(list) do
		if not (reg.spawns[id] or reg.foes[id]) then table.insert(problems, what .. " " .. id .. ": no such spawn or foe") end
	end
end
local n = 0
for _ in pairs(reg.quests) do n += 1 end
print(("quests %d, spawns %d, extras %d, objects %d, scenes %d, foes %d, rules %d, factions %d, feuds %d"):format(
	n, #reg.spawnOrder, #reg.extras, #reg.objectOrder, #reg.scenes, #reg.foeOrder, #reg.rules, #reg.factionOrder, #reg.feudOrder))
for _, p in ipairs(problems) do print("PROBLEM", p) end
print(#problems == 0 and "DATA OK" or ("DATA PROBLEMS: " .. #problems))
