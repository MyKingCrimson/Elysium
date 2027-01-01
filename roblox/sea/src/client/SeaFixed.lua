--!strict
-- Purpose: turns a finished editable mesh into one of fixed size with its part. A growing mesh holds memory for 60,000 corners; a few of them
-- use up what the engine grants, and then the sky's own pictures vanish.
-- Dependencies: AssetService. Client only. Public: finish(mesh, ids) -> (mesh, part) or nil; the ids (verts, normals, colors, uvs) are brought up to date in place.

local AssetService = game:GetService("AssetService")

local SeaFixed = {}

local LISTS = { verts = "GetVertices", normals = "GetNormals", colors = "GetColors", uvs = "GetUVs" }

-- What each id of the first mesh is called in its copy; nil when the two don't match corner for corner.
local function translate(old: any, new: any, ids: any): { [string]: { number } }?
	local out = {}
	for key, get in LISTS do
		local mine = ids[key]
		if not mine then
			continue
		end
		local a, b = old[get](old), new[get](new)
		if #a ~= #b then
			return nil
		end
		local name = {}
		for i, id in a do
			if key == "verts" and (old:GetPosition(id) - new:GetPosition(b[i])).Magnitude > 0.01 then
				return nil
			end
			name[id] = b[i]
		end
		local list = table.create(#mine)
		for i, id in mine do
			list[i] = name[id]
		end
		out[key] = list
	end
	return out
end

local function fix(mesh: EditableMesh, ids: any): EditableMesh
	local ok, copy = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(mesh), { FixedSize = true })
	if not ok or not copy then
		warn("SeaFixed: the mesh keeps its growing size:", copy)
		return mesh
	end
	local names = translate(mesh, copy, ids)
	if not names then
		warn("SeaFixed: the copy differs, the mesh keeps its growing size")
		copy:Destroy()
		return mesh
	end
	for key, list in names do
		table.move(list, 1, #list, 1, ids[key])
	end
	mesh:Destroy()
	return copy
end

function SeaFixed.finish(mesh: EditableMesh, ids: any): (EditableMesh?, MeshPart?)
	local fixed = fix(mesh, ids)
	local ok, part = pcall(AssetService.CreateMeshPartAsync, AssetService, Content.fromObject(fixed), { CollisionFidelity = Enum.CollisionFidelity.Box })
	if not ok then
		warn("SeaFixed: no part for the mesh:", part)
		fixed:Destroy()
		return nil, nil
	end
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	return fixed, part
end

return SeaFixed
