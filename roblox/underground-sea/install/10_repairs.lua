-- 10_repairs.lua: run last. What only showed up in Play on Dec 31. Safe to run again.
-- 1 Four uploaded surfaces render plain white as a SurfaceAppearance although their pictures load: two are swapped for a sister, two become plain textures.
-- 2 Fire amber instead of pink and white. 3 Still and running water darker. 4 The core hall's rock above -3,110 goes (it reached into the world above).
-- NOT here: the invisible height tiles on hearth-spur.Top2__rock and coil.Mound2__rock (Footing folders, 1,073 and 743 tiles), which keep two ways
-- through closed rock free. They were laid in the playtest file. To bring the sea into another place, copy the finished folders (SYSTEMS.md), don't lay it anew.
local SISTER = { ["rbxassetid://121448428545263"] = "rbxassetid://95140132302376", ["rbxassetid://86560830428303"] = "rbxassetid://77096355428359" } -- band_foot, veil_foot
local PLAIN = { ["rbxassetid://92188177862870"] = true, ["rbxassetid://97154598113347"] = true } -- sinter, white
local FIRE = { core_fire = { Color3.fromRGB(255, 158, 84), 1.65 }, holder_hot = { Color3.fromRGB(255, 130, 60), nil } }
local WATER = { ["hearth-spur.Stream__palette"] = true, StairDoor__palette = true, StillPool__palette = true }
local CORE_TOP = -3110

local roots = { game.ServerStorage.BelowLibrary, workspace.Below }
local whole = {} -- picture -> a SurfaceAppearance that works
for _, r in roots do
	for _, d in r:GetDescendants() do
		if d:IsA("SurfaceAppearance") then whole[tostring(d.ColorMap)] = d end
	end
end

local n = { swapped = 0, plain = 0, fire = 0, water = 0, cut = 0 }
for _, r in roots do
	for _, d in r:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			local part, id = d.Parent :: MeshPart, tostring(d.ColorMap)
			local sister = SISTER[id] and whole[SISTER[id]]
			local fire = FIRE[part:GetAttribute("Surface") or part.Name:match("__(.*)$") or ""]
			if sister then
				d.Parent = nil
				sister:Clone().Parent = part
				n.swapped += 1
			elseif PLAIN[id] then
				part.TextureID = id
				d.Parent = nil
				n.plain += 1
			elseif fire then
				d.EmissiveTint = fire[1]
				if fire[2] then d.EmissiveStrength = fire[2] end
				n.fire += 1
			elseif WATER[part.Name] then
				d.Color = Color3.fromRGB(95, 100, 100)
				n.water += 1
			end
		end
	end
end

local core = workspace.Below:FindFirstChild("Below_CoreHall")
for _, p in if core then core:GetDescendants() else {} do
	if p:IsA("BasePart") and p.Position.Y + p.ExtentsSize.Y / 2 > CORE_TOP then
		p.Parent = nil
		n.cut += 1
	end
end
return ("swapped %d, plain %d, fire %d, water %d, cut %d"):format(n.swapped, n.plain, n.fire, n.water, n.cut)
