-- Purpose: dressed people instead of the map's plain figures: takes the "Villager" models of a village out of the world and sets the marker
--   its daily life waits for. Studio, EDIT mode, AFTER install_town_people.lua; safe to run again.
--   Nothing is deleted: the figures lie in ServerStorage.OldVillagers.<village>. BACK = true puts them back and removes the marker.
-- Dependencies: Workspace.ElysiumMap (Locations, RemakeVillages), ReplicatedStorage.Lore.LifeMaps. Report: the output.
local BACK = false
local VILLAGE, TOWN, MARKER, AT = "Brewham", "brewham", "brewham.market", Vector3.new(-6615, 159.7, -2993.9)

local map = workspace:FindFirstChild("ElysiumMap") :: any
local village, places = map.RemakeVillages[VILLAGE], map.Locations
local SS = game:GetService("ServerStorage")
local all = SS:FindFirstChild("OldVillagers") or Instance.new("Folder")
all.Name, all.Parent = "OldVillagers", SS
local kept = all:FindFirstChild(VILLAGE) or Instance.new("Folder")
kept.Name, kept.Parent = VILLAGE, all

local n = 0
local marker = places:FindFirstChild(MARKER)
if BACK then
	for _, m in ipairs(kept:GetChildren()) do
		m.Parent, n = village, n + 1
	end
	if marker then
		marker:Destroy()
	end
else
	assert(string.find((game:GetService("ReplicatedStorage") :: any).Lore.LifeMaps.Source, "\t" .. TOWN .. " = {", 1, true), "install_town_people.lua first")
	for _, m in ipairs(village:GetChildren()) do
		if m:IsA("Model") and m.Name == "Villager" then
			m.Parent, n = kept, n + 1
		end
	end
	marker = marker or Instance.new("Part")
	marker.Name, marker.Size, marker.Position, marker.Transparency = MARKER, Vector3.one, AT, 1
	marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch, marker.CastShadow = true, false, false, false, false
	marker.Parent = places
end
print(string.format("[ElysiumLore] %s: %d figures %s, marker %s", VILLAGE, n, if BACK then "back" else "put away", if BACK then "removed" else "set"))
