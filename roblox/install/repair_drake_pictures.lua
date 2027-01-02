-- The feral Drake's pictures, turned the right way up. His meshes read them from the bottom row, the files count from the top: every patch of skin showed another one's colour.
-- Run in Edit mode, playtest file. FIRST upload the six Drake_*_turned.png and write their numbers here. With a 0 left in, it only prints what he wears now and changes nothing. Safe to run again.
-- Undo: run it once with UNDO = true.
local IDS = {
	Body = { Color = 0, Roughness = 0 },
	Wings = { Color = 0, Roughness = 0 },
	Ends = { Color = 0, Roughness = 0 },
}
local UNDO = false

local creatures = game:GetService("ReplicatedStorage"):FindFirstChild("Creatures")
local drake = creatures and creatures:FindFirstChild("Drake")
assert(drake, "no ReplicatedStorage.Creatures.Drake")
local ready, looks, used = true, {}, {}
for group, ids in pairs(IDS) do
	for map, id in pairs(ids) do
		if id == 0 then ready = false else
			assert(not used[id], ("number %s stands there twice"):format(tostring(id)))
			used[id] = group .. map
		end
	end
	for _, detail in ipairs({ "", "Mid", "Far" }) do
		local mesh = drake:FindFirstChild(group .. detail)
		local look = mesh and mesh:FindFirstChildOfClass("SurfaceAppearance")
		assert(look, group .. detail .. " or its SurfaceAppearance is missing")
		table.insert(looks, { look = look, ids = ids, name = group .. detail })
		print(("Drake.%s%s: colour %s, roughness %s, alpha %s, mesh picture '%s'"):format(group, detail, look.ColorMap, look.RoughnessMap, look.AlphaMode.Name, mesh.TextureID))
	end
end
if not (ready or UNDO) then
	print("Drake pictures: only looked, nothing changed (numbers missing)")
	return
end
for _, one in ipairs(looks) do
	for _, map in ipairs({ "Color", "Roughness" }) do
		local property, before = map .. "Map", "Before" .. map
		local old = one.look:GetAttribute(before)
		if UNDO then
			if old then
				one.look[property] = old
				one.look:SetAttribute(before, nil)
			end
		else
			if old == nil then one.look:SetAttribute(before, one.look[property]) end
			one.look[property] = "rbxassetid://" .. tostring(one.ids[map])
		end
	end
end
print(("Drake pictures: %s on %d meshes"):format(UNDO and "the old ones are back" or "turned", #looks))
