-- Purpose: takes the "Markings: Beard" row away for a female dwarf in the character creator of Dec 23 2026: it did nothing. Studio, EDIT mode; safe to run again.
-- Dependencies: the creator (install_creator.lua). A later full install brings the same. Report: ServerStorage.CreatorMarksReport.
local OLD = [[	if raceId ~= "Human" then table.insert(out, markings(r, look)) end]]
local NEW = [[
	-- a people whose only marking is its beard (Dwarf): a woman has none, so the row would do nothing
	local none = raceId == "Human" or look.body == "Female" and r.marks[1].name == "Beard"
	if not none then table.insert(out, markings(r, look)) end]]

local found, said = nil, "CreatorOptions is not in this place"
for _, s in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
	if s:IsA("ModuleScript") and s.Name == "CreatorOptions" then
		found = s
	end
end
if found then
	local text = found.Source
	local a, b = string.find(text, OLD, 1, true)
	if a then
		found.Source = string.sub(text, 1, a - 1) .. NEW .. string.sub(text, b + 1)
		said = "written"
	else
		said = if string.find(text, NEW, 1, true) then "already in" else "NOT CHANGED: the script is another one"
	end
end
local out = game:GetService("ServerStorage"):FindFirstChild("CreatorMarksReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "CreatorMarksReport", said, game:GetService("ServerStorage")
print("[ElysiumCreator] female dwarf's row: " .. said)
