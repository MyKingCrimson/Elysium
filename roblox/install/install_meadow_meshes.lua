-- Files the meadow grass meshes. Edit mode, after importing roblox/assets/grass_meadow.fbx into Workspace.
-- Changes nothing unless all 35 meshes are there. It touches no script and no grass that is in the game now:
-- the meshes wait in ReplicatedStorage.GrassMeadowParts until the new grass code reads them.
local RS = game:GetService("ReplicatedStorage")
local WANT = {}
for _, name in { "Clump1", "Clump2", "Clump3", "Tuft1", "Tuft2", "Sward1", "Sward2", "Stand1", "Stand2", "Broad1", "Broad2",
	"Horizon1", "Horizon2", "Lawn1", "Lawn2", "Clump1Single", "Sward1Single" } do WANT[name] = true end
for _, name in { "Dock", "Thistle", "Nettle", "Parsley", "Bracken", "Bramble", "Dandelion", "Mullein", "Poppy" } do
	WANT[name], WANT[name .. "Far"] = true, true
end
local found, models, missing, count = {}, {}, {}, 0
for _, d in workspace:GetDescendants() do
	local name = d:IsA("MeshPart") and string.match(d.Name, "^MW_(%w+)$")
	if name and WANT[name] and not found[name] then
		found[name] = d
		count += 1
		local m = d:FindFirstAncestorOfClass("Model")
		if m and m ~= workspace then models[m] = true end
	end
end
for name in WANT do if not found[name] then table.insert(missing, name) end end
if #missing > 0 then
	print("MEADOW MESHES: nothing changed, missing " .. #missing .. ": " .. table.concat(missing, ", "))
	return true
end
local folder = Instance.new("Folder")
folder.Name = "GrassMeadowParts"
for name, d in found do
	for _, c in d:GetChildren() do c:Destroy() end
	d.Name = name
	d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
	d.Color, d.Material = Color3.new(1, 1, 1), Enum.Material.Plaster -- matt: SmoothPlastic mirrors a low sun and turns grass white
	pcall(function() d.CollisionFidelity = Enum.CollisionFidelity.Box end)
	pcall(function() d.RenderFidelity = Enum.RenderFidelity.Performance end)
	pcall(function() d.DoubleSided = string.sub(name, -6) == "Single" end)
	d.Parent = folder
end
local old = RS:FindFirstChild("GrassMeadowParts")
if old then old:Destroy() end
folder.Parent = RS
for m in models do
	if m.Parent and not m:FindFirstChildWhichIsA("BasePart", true) then m:Destroy() end
end
local function size(name) local s = folder[name].Size return ("%s %.2f %.2f %.2f"):format(name, s.X, s.Y, s.Z) end
-- expected: Clump1 2.52 1.48 2.64, Horizon1 36.39 1.92 36.11
print(("MEADOW MESHES: %d filed. %s, %s"):format(count, size("Clump1"), size("Horizon1")))
return true
