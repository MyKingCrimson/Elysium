--!strict
-- Purpose: turns a finished editable mesh into one of fixed size with its part. A growing mesh holds memory for 60,000 corners; a few of them
-- use up what the engine grants, and then the sky's own pictures vanish.
-- Dependencies: AssetService. Client only. Public: new(first) -> a growing mesh or nil, finish(mesh, ids) -> (mesh, part) or nil, drop(mesh); the ids (verts, normals, colors, uvs) are brought up to date in place.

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

-- A device holds only so many of them. Everything small waits its turn, so that one growing mesh is open at a time, and after a refusal all of it
-- leaves the room to the water itself for a while.
local AGAIN, LONGEST = 30, 10 -- seconds of rest after a refusal; the longest anybody keeps the turn
local rest, turn = -math.huge, -math.huge
local open: EditableMesh? = nil

local function done(mesh: EditableMesh)
	if open == mesh then
		open, turn = nil, -math.huge
	end
end

-- first = the water itself: it never waits and always asks. nil when there is no room; may yield.
function SeaFixed.new(first: boolean?): EditableMesh?
	if not first then
		while os.clock() < turn and os.clock() >= rest do
			task.wait()
		end
		if os.clock() < rest then
			return nil
		end
		turn = os.clock() + LONGEST
	end
	local ok, mesh = pcall(AssetService.CreateEditableMesh, AssetService)
	if not ok or not mesh then
		rest = os.clock() + AGAIN
		if not first then
			turn = -math.huge
		end
		return nil
	end
	if not first then
		open = mesh
	end
	return mesh
end

-- For a mesh that came to nothing.
function SeaFixed.drop(mesh: EditableMesh)
	done(mesh)
	mesh:Destroy()
end

-- nil when there is no room for the copy of something small: a growing mesh would hold on to far more than it needs.
local function fix(mesh: EditableMesh, ids: any): EditableMesh?
	local ok, copy = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(mesh), { FixedSize = true })
	if not ok or not copy then
		rest = os.clock() + AGAIN
		if open == mesh then
			return nil
		end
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
	done(mesh)
	if not fixed then
		mesh:Destroy()
		return nil, nil
	end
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
