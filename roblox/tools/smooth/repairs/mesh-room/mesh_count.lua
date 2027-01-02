-- Counts the editable meshes on this screen and how many more growing ones fit. Play, CLIENT, standing still 60 s after arriving. Changes nothing that stays.
local AssetService = game:GetService("AssetService")
local seen, rows = {}, {}
for _, root in { workspace, game:GetService("ReplicatedStorage") } do
	for _, p in root:GetDescendants() do
		if not p:IsA("MeshPart") then continue end
		local ok, mesh = pcall(function() return p.MeshContent.Object end)
		if not ok or not mesh or seen[mesh] or not mesh:IsA("EditableMesh") then continue end
		seen[mesh] = true
		local row = rows[p.Name] or { n = 0, v = 0, t = 0, grow = 0 }
		rows[p.Name] = row
		row.n += 1
		row.v += #mesh:GetVertices()
		row.t += #mesh:GetFaces()
		if not mesh.FixedSize then row.grow += 1 end
	end
end
local out = {}
for name, r in rows do table.insert(out, ("%s: %d meshes, %d corners, %d triangles, %d still growing"):format(name, r.n, r.v, r.t, r.grow)) end
table.sort(out)
local spare = {}
for _ = 1, 10 do
	local ok, mesh = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not mesh then break end
	table.insert(spare, mesh)
end
for _, mesh in spare do mesh:Destroy() end
table.insert(out, 1, ("room for %d more growing meshes"):format(#spare))
return table.concat(out, "\n")
