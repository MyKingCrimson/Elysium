-- Elysium: Labbu moves by LeviathanLivingLabbu from now on. No new pieces: this only looks whether the ones in the file carry the joints the ring needs, and then sets the switch.
-- Run in Edit mode, playtest file, AFTER install_leviathans.lua and install_leviathan_moves.lua. All or nothing.
local RS = game:GetService("ReplicatedStorage")
local home = RS:FindFirstChild("Leviathans")
assert(home and home:FindFirstChild("LeviathanLivingLabbu") and home:FindFirstChild("LeviathanRigLabbu") and home:FindFirstChild("LeviathanBoxesLive"), "install_leviathans.lua and install_leviathan_moves.lua first")
local store = RS:FindFirstChild("LeviathanMeshes") and RS.LeviathanMeshes:FindFirstChild("Labbu")
assert(store, "Labbu's pieces are not in this place")
local known, seen, strange, pieces = {}, {}, {}, 0
for name in string.gmatch(string.match(home.LeviathanRigLabbu.Source, "names%s*=%s*(%b{})") or "", '"([%w_]+)"') do
	known[name] = true
end
for _, mesh in store:GetChildren() do
	if mesh:IsA("MeshPart") then
		pieces += 1
		for _, d in mesh:GetDescendants() do
			if d:IsA("Bone") and d.Name ~= "Root" then
				seen[d.Name] = true
				if not known[d.Name] then
					strange[d.Name] = true
				end
			end
		end
	end
end
local lost = {}
for _, name in { "Mouth", "Eye1", "Stone1", "Stone8", "Leg1A", "Leg1C", "Leg16C", "Fold1", "S00", "S18" } do
	if not (known[name] and seen[name]) then
		table.insert(lost, name)
	end
end
if #lost > 0 or next(strange) then
	warn("[LeviathanLiving] nothing changed. Joints missing: " .. table.concat(lost, ", ") .. "; joints nobody knows: " .. tostring(next(strange)))
	return
end
store:SetAttribute("Living", true)
print("[LeviathanLiving] Labbu lives: " .. pieces .. " pieces")
