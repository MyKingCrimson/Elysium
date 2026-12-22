-- Purpose: puts daily life to sleep, or wakes it, after install_lore.lua (Studio, EDIT mode, command bar or import). Set ON below.
--   Off: nobody walks a day plan, works, looks up or waves, and no smoke or sparks; quest people, talk, barks and the journal stay as they are.
--   Nothing is removed: running it again with ON = true restores the same text. A new install_lore.lua also wakes it.
-- Dependencies: ReplicatedStorage.Lore (LifeData, LifeActs, LoreUiConfig). Report: printed, one line per script.

local ON = false

local EDITS = { -- script, awake, asleep
	{ "LifeData", "return { towns = towns, standing = standing, walk = WALK }", "return { towns = {}, standing = {}, walk = WALK }" },
	{ "LifeActs", "return acts", "return { stand = acts.stand, greet = { pose = {} } }" },
	{ "LoreUiConfig", "LookRange = 12, LookDegrees", "LookRange = 0, LookDegrees" },
}

local lore = game:GetService("ReplicatedStorage"):WaitForChild("Lore", 5)
assert(lore, "life_switch: run install_lore.lua first")
local plan = {}
for _, e in ipairs(EDITS) do -- first look, then write: all three or none
	local s = lore:FindFirstChild(e[1])
	assert(s, "life_switch: no " .. e[1])
	local from, to = if ON then e[3] else e[2], if ON then e[2] else e[3]
	local at, stop = string.find(s.Source, from, 1, true)
	assert(at or string.find(s.Source, to, 1, true), "life_switch: " .. e[1] .. " looks different; nothing written")
	table.insert(plan, { s, at, stop, to })
end
for _, p in ipairs(plan) do
	local s, at, stop, to = p[1], p[2], p[3], p[4]
	if at then
		s.Source = string.sub(s.Source, 1, at - 1) .. to .. string.sub(s.Source, stop + 1)
	end
	print("life_switch: " .. s.Name .. (at and (ON and " awake" or " asleep") or " already so"))
end
