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
for place, list in pairs(reg.barks) do
	local speakers = {}
	for _, s in pairs(reg.spawns) do if s.barks == place then speakers[s.id] = 0 end end
	for _, e in ipairs(reg.extras) do if e.barks == place then speakers[e.id] = 0 end end
	for _, b in ipairs(list) do
		for _, id in ipairs(b.by or {}) do if not speakers[id] then table.insert(problems, "line of " .. place .. ": " .. id .. " says nothing there") end end
		for _, id in ipairs(b.never or {}) do if not speakers[id] then table.insert(problems, "line of " .. place .. ": " .. id .. " is not there") end end
		for id in pairs(speakers) do
			if (not b.by or table.find(b.by, id)) and not (b.never and table.find(b.never, id)) and not b.when then speakers[id] += 1 end
		end
	end
	for id, n in pairs(speakers) do if n == 0 then table.insert(problems, id .. " has no line of their own in " .. place) end end
end
for what, list in pairs({ gear = reg.gear, people = reg.people, drawn = reg.drawn }) do
	for id in pairs(list) do
		if not (reg.spawns[id] or reg.foes[id] or own[id]) then table.insert(problems, what .. " " .. id .. ": no such spawn, foe or extra") end
	end
end
-- a piece hangs on a part of the body by its real name: a cuff on "LowerArm" (no side) hangs on nobody and nobody notices
do
	local BODY = { Head = true, UpperTorso = true, LowerTorso = true, HumanoidRootPart = true }
	for _, side in ipairs({ "Left", "Right" }) do
		for _, limb in ipairs({ "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" }) do BODY[side .. limb] = true end
	end
	for id, pieces in pairs(reg.gear) do
		for _, g in ipairs(pieces) do
			if not BODY[g.part] then table.insert(problems, id .. ": " .. g.model .. " hangs on " .. tostring(g.part)) end
		end
	end
end
-- whoever works or sits in stiff cloth needs that cut of it, or the legs come through
do
	local Acts = require(ROOT:WaitForChild("LifeActs"))
	for town, t in pairs(require(ROOT:WaitForChild("LifeData")).towns) do
		for id, p in pairs(t.people) do
			for _, g in ipairs(reg.gear[id] or {}) do
				for _, day in ipairs((g.skirt or g.apron) and (p.days or { p.day or {} }) or {}) do
					for _, row in ipairs(day) do
						local a = Acts[row[3]]
						local cut = a and (a.sit and "Sit" or a.kneel and "Kneel" or a.planted and not a.upright and "Work") or nil
						if cut and not table.find(g.cuts or {}, cut) then table.insert(problems, ("%s %s: %s in %s has no cut %s"):format(town, id, g.model, row[3], cut)) end
					end
				end
			end
		end
	end
end
-- the same for those who only stand somewhere (LifeData.standing); nothing stands around them there, so they cannot sit
do
	local Acts = require(ROOT:WaitForChild("LifeActs"))
	for id, plan in pairs(require(ROOT:WaitForChild("LifeData")).standing) do
		if not (reg.spawns[id] or own[id]) then table.insert(problems, "standing " .. id .. ": nobody of that name") end
		for _, row in ipairs(plan) do
			local a = Acts[row[2]]
			if not a or a.sit or (a.set and not a.hands) then table.insert(problems, id .. " cannot " .. row[2] .. " where they stand") end
			for _, g in ipairs(a and a.planted and not a.upright and reg.gear[id] or {}) do
				if (g.skirt or g.apron) and not table.find(g.cuts or {}, "Work") then table.insert(problems, id .. ": " .. g.model .. " has no cut for " .. row[2]) end
			end
			for _, g in ipairs(a and a.kneel and reg.gear[id] or {}) do
				if g.skirt and not table.find(g.cuts or {}, "Kneel") then table.insert(problems, id .. ": " .. g.model .. " has no cut for " .. row[2]) end
			end
		end
	end
	for id, n in pairs(reg.plain.who) do
		if not (reg.spawns[id] or own[id]) or not reg.plain.legs[n] then table.insert(problems, "trousers of " .. id) end
	end
end
local n = 0
for _ in pairs(reg.quests) do n += 1 end
print(("quests %d, spawns %d, extras %d, objects %d, scenes %d, foes %d, rules %d, factions %d, feuds %d"):format(
	n, #reg.spawnOrder, #reg.extras, #reg.objectOrder, #reg.scenes, #reg.foeOrder, #reg.rules, #reg.factionOrder, #reg.feudOrder))
for _, p in ipairs(problems) do print("PROBLEM", p) end
print(#problems == 0 and "DATA OK" or ("DATA PROBLEMS: " .. #problems))
