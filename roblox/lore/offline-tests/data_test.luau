-- Offline data test: every reference in the lore data resolves, every outfit item exists.
local LoreRegistry = require(ROOT:WaitForChild("LoreRegistry"))
local reg = LoreRegistry.get(require(ROOT:WaitForChild("LoreItems")))
local problems = LoreRegistry.validate(reg, function(id) return KNOWN_ITEMS[id] == true end)
for id, outfit in pairs(reg.outfits) do
	for slot, item in pairs(outfit) do
		if not KNOWN_ITEMS[item] then table.insert(problems, "outfit " .. id .. "." .. slot .. ": item " .. item .. " not found") end
	end
end
local known = {}
for _, id in ipairs(reg.spawnOrder) do known[id] = true end
for _, e in ipairs(reg.extras) do known[e.id] = true end
for id in pairs(require(ROOT:WaitForChild("LifeData")).standing) do
	if not known[id] then table.insert(problems, "LifeData.standing: nobody is called " .. id) end
end
local maps = require(ROOT:WaitForChild("LifeMaps"))
for _, e in ipairs(reg.extras) do
	if e.rest then
		local town, id = string.match(e.rest, "^([%w_]+)/([%w_]+)$")
		local found = false
		for _, spot in ipairs(maps[town] and maps[town].spots or {}) do found = found or spot.id == id end
		if not found then table.insert(problems, e.id .. ".rest: LifeMaps has no " .. e.rest) end
	end
end
local own = {}
for _, e in ipairs(reg.extras) do own[e.id] = true end
for what, list in pairs({ gear = reg.gear, people = reg.people }) do
	for id in pairs(list) do
		if not (reg.spawns[id] or reg.foes[id] or own[id]) then table.insert(problems, what .. " " .. id .. ": no such spawn, foe or extra") end
	end
end
local n = 0
for _ in pairs(reg.quests) do n += 1 end
print(("quests %d, spawns %d, extras %d, objects %d, scenes %d, foes %d, rules %d, factions %d, feuds %d"):format(
	n, #reg.spawnOrder, #reg.extras, #reg.objectOrder, #reg.scenes, #reg.foeOrder, #reg.rules, #reg.factionOrder, #reg.feudOrder))
for _, p in ipairs(problems) do print("PROBLEM", p) end
print(#problems == 0 and "DATA OK" or ("DATA PROBLEMS: " .. #problems))
