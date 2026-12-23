-- Purpose: puts the imported pole, tub and barrel where daily life looks for them: MeshParts PropPole, PropTub, PropBarrel in
--   ReplicatedStorage.LifePropModels. Studio, EDIT mode, after importing harbour_props.fbx (3D Importer); safe to run again.
-- Dependencies: none. Report: ServerStorage.HarbourPropsReport.
local SIZES = { PropPole = Vector3.new(0.185, 0.185, 10.15), PropTub = Vector3.new(1.62, 2.835, 1.62), PropBarrel = Vector3.new(2.5, 1.958, 1.985) }

local RS, report = game:GetService("ReplicatedStorage"), {}
local folder = RS:FindFirstChild("LifePropModels") or Instance.new("Folder")
folder.Name, folder.Parent = "LifePropModels", RS

local imported = {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("MeshPart") and SIZES[d.Name] then
		imported[d.Name] = d
	end
end
for name, size in pairs(SIZES) do
	local p = imported[name]
	if p then
		local holder = p.Parent
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
		p.CollisionFidelity = Enum.CollisionFidelity.Box
		p.CFrame, p.Parent = CFrame.identity, folder
		if holder:IsA("Model") and #holder:GetChildren() == 0 then
			holder:Destroy()
		end
	end
	local now = folder:FindFirstChild(name)
	if not now then
		table.insert(report, name .. " MISSING: import harbour_props.fbx first")
	else
		local off = (now.Size - size).Magnitude
		local painted = now:FindFirstChildOfClass("SurfaceAppearance") or now.TextureID ~= ""
		table.insert(report, name .. (if off < 0.05 then " in place" else " WRONG SIZE " .. tostring(now.Size)) .. (if painted then "" else ", NO TEXTURE"))
	end
end
table.sort(report)
local out = game:GetService("ServerStorage"):FindFirstChild("HarbourPropsReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "HarbourPropsReport", table.concat(report, "\n"), game:GetService("ServerStorage")
print("[ElysiumLore] harbour props:\n" .. out.Value)
