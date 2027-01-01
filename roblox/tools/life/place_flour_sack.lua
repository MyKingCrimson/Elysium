-- Purpose: the baker's flour sack in Brewham as a tied sack with folds, in the place of the map's white block.
--   Studio, EDIT mode; safe to run again. Dependencies: Workspace.ElysiumMap.RemakeVillages.Brewham.LivedIn.FlourSack.
local PIECES = { -- x, y, z over the counter, size x, y, z, turn (y, then z), colour
	{ 0, 0.36, 0, 1, 0.86, 0.9, 0, 0, "B8A888" },
	{ 0.3, 0.46, 0, 0.44, 0.98, 0.33, -0, 27, "B8A888" },
	{ 0.233, 0.46, 0.159, 0.44, 1.03, 0.37, -41.4, 30, "C6B898" },
	{ 0.064, 0.46, 0.238, 0.44, 0.98, 0.41, -82.8, 27, "B8A888" },
	{ -0.053, 0.46, 0.228, 0.44, 1.03, 0.33, -108, 30, "B09F7E" },
	{ -0.202, 0.46, 0.122, 0.44, 0.98, 0.37, -149.4, 27, "B8A888" },
	{ -0.235, 0.46, -0.045, 0.44, 1.03, 0.41, -190.8, 30, "C6B898" },
	{ -0.188, 0.46, -0.141, 0.44, 0.98, 0.33, -216, 27, "B8A888" },
	{ -0.029, 0.46, -0.234, 0.44, 1.03, 0.37, -257.4, 30, "B09F7E" },
	{ 0.16, 0.46, -0.21, 0.44, 0.98, 0.41, -298.8, 27, "B8A888" },
	{ 0.248, 0.46, -0.141, 0.44, 1.03, 0.33, -324, 30, "C6B898" },
	{ 0.05, 0.96, 0, 0.27, 0.3, 0.25, 0, 4, "B8A888" },
	{ 0.055, 0.99, 0, 0.33, 0.09, 0.31, 0, 4, "6E5638" },
	{ 0.055, 1.03, 0, 0.31, 0.07, 0.29, 0, 9, "6E5638" },
	{ 0.175, 1.15, 0.035, 0.1, 0.3, 0.17, -17.2, -28, "B8A888" },
	{ 0.104, 1.18, 0.112, 0.1, 0.3, 0.17, -68.6, -28, "C6B898" },
	{ -0, 1.15, 0.104, 0.1, 0.3, 0.17, -120, -28, "B8A888" },
	{ -0.059, 1.18, 0.018, 0.1, 0.3, 0.17, -171.5, -28, "C6B898" },
	{ -0.028, 1.15, -0.082, 0.1, 0.3, 0.17, -222.9, -28, "B8A888" },
	{ 0.069, 1.18, -0.12, 0.1, 0.3, 0.17, -274.3, -28, "C6B898" },
	{ 0.159, 1.15, -0.068, 0.1, 0.3, 0.17, -325.8, -28, "B8A888" },
}
local map = workspace.ElysiumMap
local lived = map.RemakeVillages.Brewham.LivedIn
local folder = map:FindFirstChild("BrewhamFlourSack")
local blocks = {}
for _, p in ipairs(lived:GetChildren()) do
	if p.Name == "FlourSack" then
		table.insert(blocks, p)
	end
end
if #blocks > 0 then
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "BrewhamFlourSack"
	for _, block in ipairs(blocks) do
		local foot = CFrame.new(block.Position - Vector3.new(0, block.Size.Y / 2, 0)) * CFrame.Angles(0, math.rad(block.Orientation.Y), 0)
		for _, r in ipairs(PIECES) do
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material = "Sack", Vector3.new(r[4], r[5], r[6]), Color3.fromHex(r[9]), Enum.Material.SmoothPlastic -- Fabric comes out black on these round meshes
			p.CFrame = foot * CFrame.new(r[1], r[2], r[3]) * CFrame.Angles(0, math.rad(r[7]), 0) * CFrame.Angles(0, 0, math.rad(r[8]))
			p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, false, false
			local round = Instance.new("SpecialMesh")
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = p
			p.Parent = folder
		end
		block:Destroy()
	end
	folder.Parent = map
end
print("[ElysiumLore] flour sacks tied: " .. #blocks)
