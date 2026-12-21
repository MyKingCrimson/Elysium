-- Checks the hair data, the saved look fields, the NPC pools and the sway maths.
local Data, Race, Sway, Npc = require("HairData"), require("RaceBodies"), require("HairSway"), require("NpcHair")

local total = 0
for _, group in ipairs(Data.Groups) do
	assert(#Data.InGroup[group] > 0, "empty group " .. group)
	total += #Data.InGroup[group]
end
assert(total == #Data.Styles, "a style is outside the groups")
local seen = {}
for _, style in ipairs(Data.Styles) do
	assert(not seen[style.id], "twice: " .. style.id)
	seen[style.id] = true
	assert(style.tris <= 4000, style.id .. " has " .. style.tris .. " triangles")
	assert(#style.meshes > 0, style.id .. " has no mesh")
	for _, shape in ipairs(style.meshes) do
		assert(shape.channel ~= "Swing" or style.pivot, style.id .. " swings without a pivot")
	end
end

-- looks: a valid style is kept, anything else falls back to the avatar's own hair
local good = Race.cleanLook("Human", { hair = "Crew", hairDye = 5 })
assert(good.hair == "Crew" and good.hairDye == 5)
assert(Race.cleanLook("Human", { hair = "Bald" }).hair == "Bald")
for _, bad in { "NoSuch", 12, {}, true } do
	assert(Race.cleanLook("Orc", { hair = bad, hairDye = 999 }).hair == nil)
end
assert(Race.cleanLook("Orc", { hairDye = 999 }).hairDye == Data.MATCH_BROWS)
assert(Race.cleanLook("Orc", nil).hair == nil, "old saves keep the avatar's hair")
assert(Data.dye(Data.MATCH_BROWS, "brow") == "brow" and Data.dye(2, "brow") ~= "brow")

for people, pool in pairs(Npc.pools) do
	assert(people == "default" or Race.Races[people], "no such people: " .. people)
	for _, id in ipairs(pool) do assert(Data.isStyle(id), people .. " pool names " .. id) end
end

-- sway: settles on the wanted angle, stays inside its limits, survives a long frame
local s = { back = 0, side = 0, vBack = 0, vSide = 0 }
for _ = 1, 600 do Sway.step(s, 0.3, -0.1, 1 / 60) end
assert(math.abs(s.back - 0.3) < 0.01 and math.abs(s.side + 0.1) < 0.01, "does not settle")
for _ = 1, 200 do
	Sway.step(s, 50, 50, 2)
	assert(s.back <= Data.CFG.Sway.MaxBack and s.side <= Data.CFG.Sway.MaxSide, "outside its limits")
end
for _ = 1, 600 do Sway.step(s, 0, 0, 1 / 60) end
assert(math.abs(s.back) < 0.01 and math.abs(s.side) < 0.01, "does not come back to rest")
print(("hair tests passed: %d styles, %d dyes"):format(#Data.Styles, #Data.Dyes))
