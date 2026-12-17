-- Elysium: Alchemy — move the imported flower meshes into ReplicatedStorage.Alchemy.FlowerParts.
-- 1. Studio: Home > Import 3D > roblox/assets/flowers/flowers_all.obj (one Model, 45 MeshParts
--    named <Id>_<Part>), insert it into the Workspace.  2. Run this from the command bar (Edit mode).
local RS = game:GetService("ReplicatedStorage")
local alchemy = RS:FindFirstChild("Alchemy") or Instance.new("Folder")
alchemy.Name = "Alchemy"
alchemy.Parent = RS
local fp = alchemy:FindFirstChild("FlowerParts") or Instance.new("Folder")
fp.Name = "FlowerParts"
fp.Parent = alchemy
local moved, models = 0, {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("MeshPart") and string.match(d.Name, "^%a+_(%a+)$") then
		local part = string.match(d.Name, "_(%a+)$")
		if part == "Stem" or part == "Bloom" or part == "Heart" then
			local old = fp:FindFirstChild(d.Name)
			if old then old:Destroy() end
			local m = d:FindFirstAncestorOfClass("Model")
			if m then models[m] = true end
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			pcall(function() d.DoubleSided = true end)
			for _, c in ipairs(d:GetChildren()) do c:Destroy() end -- importer's SurfaceAppearance / welds
			d.Parent = fp
			moved += 1
		end
	end
end
for m in pairs(models) do
	if #m:GetDescendants() == 0 then m:Destroy() end
end
print(("[Alchemy] FlowerParts: %d meshes (want 45)"):format(moved))
