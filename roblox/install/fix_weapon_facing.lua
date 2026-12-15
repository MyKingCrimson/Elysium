-- Weapon facing fix (run in Edit mode; safe to run again). Contract with WeaponData: blade along +Y, cutting edge or axe bit on +X.
-- The FBX import put every edge on -X, so each weapon mesh is turned half a turn about its grip. Shields and the sheath keep their facing (face on -Z).
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local TURN = { "Dagger", "Karambit", "Sword", "Rapier", "Longsword", "Katana", "Sabre", "Gladius", "Greatsword", "Spear", "Qiang", "Dory", "Bo", "Greataxe", "BeardedAxe", "Mace", "KaliStick", "WillowBlade", "Twinsun", "Moonglaive" }
local STEEL = Color3.fromRGB(128, 135, 143)
local HALF = CFrame.Angles(0, math.pi, 0)
local meshes, weapons = RS.ItemMeshes, RS.Weapons
local turned, built = 0, 0
for _, name in ipairs(TURN) do
	local parts = {}
	for _, suffix in ipairs({ "", "_Tint" }) do
		local mesh = meshes:FindFirstChild(name .. suffix)
		if mesh then
			if not mesh:GetAttribute("FacingTurned") then
				mesh:SetAttribute("Rel", HALF * mesh:GetAttribute("Rel"))
				mesh:SetAttribute("FacingTurned", true)
				turned += 1
			end
			table.insert(parts, mesh)
		end
	end
	local old = weapons:FindFirstChild(name)
	if #parts > 0 and old and old:GetAttribute("MeshBuilt") then
		old.Parent = nil
		local model = Instance.new("Model")
		model.Name = name
		local grip = Instance.new("Part")
		grip.Name, grip.Size, grip.Transparency = "Grip", Vector3.new(0.2, 0.2, 0.2), 1
		grip.CanCollide, grip.CanQuery, grip.CanTouch, grip.Massless = false, false, false, true
		grip.Parent = model
		model.PrimaryPart = grip
		for _, mesh in ipairs(parts) do
			local copy = mesh:Clone()
			copy.CFrame = copy:GetAttribute("Rel")
			copy.Anchored = false
			if string.sub(copy.Name, -5) == "_Tint" then
				local surface = copy:FindFirstChildOfClass("SurfaceAppearance")
				if surface then surface.Color = STEEL end
				copy.Color = STEEL
			end
			copy.Parent = model
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = grip, copy
			weld.Parent = copy
		end
		model:SetAttribute("MeshBuilt", true)
		model.Parent = weapons
		built += 1
	end
end
local report = SS:FindFirstChild("WeaponFacingReport") or Instance.new("StringValue")
report.Name = "WeaponFacingReport"
report.Value = "meshes turned: " .. turned .. ", weapons rebuilt: " .. built
report.Parent = SS
if shared.L then shared.L.Text = report.Value end
print(report.Value)
