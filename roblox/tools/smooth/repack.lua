--!strict
-- Purpose: have Studio make the combined texture pack of a surface again when the old pack cannot be loaded. The surface's own pictures stay the same; nothing of ours is uploaded.
-- Dependencies: none. Run in Edit, as a ModuleScript or pasted into the command bar; then watch the Output and save.
-- Public: repack({ MaterialVariant | SurfaceAppearance }) -> what was done, one line each

local PAUSE = 8 -- seconds between two surfaces: Studio is refused (429) when it asks for many packs at once
local MAPS = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" }

return function(surfaces: { any }): { string }
	local said = {}
	for _, surface in surfaces do
		local map = nil
		for _, name in MAPS do
			if surface[name] ~= "" then map = name break end
		end
		if not map then
			table.insert(said, surface.Name .. ": has no pictures")
			continue
		end
		local id = surface[map]
		local ok, why = pcall(function() surface[map] = "" end)
		task.wait(0.5)
		if ok then surface[map] = id end
		table.insert(said, ("%s: %s %s"):format(surface.Name, map, ok and "set again" or tostring(why)))
		task.wait(PAUSE)
	end
	return said
end
