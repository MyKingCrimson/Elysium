--!strict
-- Purpose: ship materials and ship parts in ItemData's shape, so the pack, the F2 menu and GiveItem know them.
-- Dependencies: CompanyData. ItemData merges .Items (patch marker [ElysiumShips]).
-- Public: .Items { [itemId] = def }.

local Data = require("./CompanyData")

local M = { Items = {} :: { [string]: any } }

for id, d in Data.Items do
	local def = table.clone(d)
	def.iconColor, def.color = Color3.fromHex(d.color), nil
	M.Items[id] = def
end
for id, p in Data.Parts :: any do
	M.Items[id] = {
		name = p.name, kind = "material", rarity = p.rarity, stack = 1, weight = 20, icon = p.icon, iconColor = Color3.fromHex(p.color),
		caption = "Ship part", desc = p.desc .. " " .. p.note .. ".",
	}
end

return M
