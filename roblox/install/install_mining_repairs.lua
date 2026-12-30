-- Elysium mining repairs (Dec 30). Run in Studio (Edit mode). Safe to run twice.
--   1. Mithral and diamond ask for a cold iron pickaxe (tier 4). They asked for tier 5, the mithral
--      pickaxe, which is made of mithral: nothing from diamond up could be reached by playing.
--   2. Silver ore grows in the Lead Cave. It was placed nowhere, so electrum and adamantine had no source.
-- Changes three values in ReplicatedStorage.Craft.CraftConfig, all or nothing. Mining levels, xp, prices,
-- items and saves stay as they are. To undo: set UNDO = true and run again.
local UNDO = false
local EDITS = {
	{ "diamond", "lvl = 70, xp = 165, pick = 5", "lvl = 70, xp = 165, pick = 4" },
	{ "mithral", "lvl = 75, xp = 190, pick = 5", "lvl = 75, xp = 190, pick = 4" },
	{ "silver", "Lead = { zones = { { Lead = 8, Coal = 2 }, { Lead = 8, Iron = 1 }, { Lead = 6, ColdIron = 2 } } },",
		"Lead = { zones = { { Lead = 8, Coal = 2, Silver = 1 }, { Lead = 8, Iron = 1, Silver = 3 }, { Lead = 6, ColdIron = 2, Silver = 4 } } }, -- the only place silver grows" },
}
local craft = game:GetService("ReplicatedStorage"):FindFirstChild("Craft")
local module = craft and craft:FindFirstChild("CraftConfig")
if not module then
	warn("[mining repairs] ReplicatedStorage.Craft.CraftConfig not found, nothing changed")
	return
end
local source = module.Source
local report = {}
for _, e in ipairs(EDITS) do
	local from, to = e[2], e[3]
	if UNDO then from, to = to, from end
	local a, b = source:find(from, 1, true)
	if source:find(to, 1, true) then
		table.insert(report, e[1] .. ": already done")
	elseif a and not source:find(from, b + 1, true) then
		source = source:sub(1, a - 1) .. to .. source:sub(b + 1)
		table.insert(report, e[1] .. ": changed")
	else
		warn("[mining repairs] " .. e[1] .. " is written differently in this file, nothing changed")
		return
	end
end
if source ~= module.Source then module.Source = source end
print("[mining repairs] " .. table.concat(report, ", "))
