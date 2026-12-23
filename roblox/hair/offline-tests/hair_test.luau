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
-- under an open helm: every listed style exists, keeps only channels it has, and its trimmed mesh stays inside the helm's width
local Caps = require("HairCaps")
local trimmed = 0
for id, cap in pairs(Caps) do
	local style = assert(Data.ById[id], "cap for an unknown style " .. id)
	assert(not cap.as or Data.ById[cap.as] and not (Caps[cap.as] and Caps[cap.as].as), id .. " is worn like an unknown style")
	local has = {}
	for _, shape in ipairs(style.meshes) do has[shape.channel] = true end
	for channel in pairs(cap.keep) do assert(has[channel], id .. " keeps " .. channel .. " but has none") end
	if cap.size then
		trimmed += 1
		assert(cap.offset[2] + cap.size[2] / 2 < 0.37, id .. " reaches above the brow band")
	end
end

-- HairVisuals on a stand-in character: whole, trimmed, whole again, hidden
local Visuals = require("HairVisuals")
local function part(name)
	local p = { Name = name, Transparency = 0, IsA = function(_, class) return class == "BasePart" end }
	p.Destroy = function() p.gone = true end
	return p
end
local function character(styleId, attribute)
	local list, attrs = {}, { Style = styleId }
	for _, shape in ipairs(Data.ById[styleId].meshes) do table.insert(list, part("Hair_" .. styleId .. "_" .. shape.channel)) end
	local model = { IsA = function() return true end, GetChildren = function() return list end,
		GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end,
		FindFirstChild = function(_, name)
			for _, p in ipairs(list) do if p.Name == name and not p.gone then return p end end
			return nil
		end }
	local char = { attribute = attribute }
	char.GetAttribute = function() return char.attribute end
	char.FindFirstChild = function(_, name) return name == Data.CFG.ModelName and model or nil end
	return char, model, list
end
local function shown(list)
	local out = {}
	for _, p in ipairs(list) do if p.Transparency == 0 then table.insert(out, string.match(p.Name, "_(%a+)$")) end end
	table.sort(out)
	return table.concat(out, " ")
end
local char, model, list = character("Quiff", "cap")
Visuals.setHidden(char, false)
assert(shown(list) == "Stubble", "a quiff under an open helm shows " .. shown(list))
Visuals.setHidden(char, true)
assert(shown(list) == "", "hidden hair shows")
char.attribute = "all"
Visuals.setHidden(char, false)
assert(shown(list) == "Hair Stubble", "a diadem leaves all hair in sight")
char, model, list = character("LongWaves", "cap")
local extra = part("HairCap_LongWaves")
table.insert(list, extra)
Visuals.setHidden(char, false)
assert(list[1].Transparency == 1 and extra.Transparency == 0 and not extra.gone, "the trimmed mesh stands in for the hair")
char.attribute = nil
Visuals.setHidden(char, false)
assert(list[1].Transparency == 0 and extra.gone, "without the helm the whole style is back")
-- a high tail borrows the low style: what shows has a name of that style, the own meshes hide, and nothing stays behind
assert(Caps.HighTail.as == "LowTail")
char, model, list = character("HighTail", "cap")
Visuals.setHidden(char, false)
assert(shown(list) == "", "the high tail itself hides")
print(("hair caps passed: %d trimmed"):format(trimmed))
print(("hair tests passed: %d styles, %d dyes"):format(#Data.Styles, #Data.Dyes))
