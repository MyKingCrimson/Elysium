--!strict
-- Purpose: turns a finished editable mesh that never changes again into plain content. A screen has room for only about eight growing editable meshes; land, rough coast and crystals stood still and kept it full.
-- Dependencies: AssetService. Client only. Switch: workspace attribute StillMesh = 0 leaves every mesh editable, as before.
-- Public: part(mesh, options) -> MeshPart? (the editable mesh is destroyed then; nil = nothing happened to it, go on as before), works() -> has the last one succeeded.

local AssetService = game:GetService("AssetService")

local AGAIN = 20 -- seconds of rest after a refusal

local StillMesh = {}
local rest, good = -math.huge, false

function StillMesh.works(): boolean
	return good
end

function StillMesh.part(mesh: EditableMesh, options: { [string]: any }?): MeshPart?
	if workspace:GetAttribute("StillMesh") == 0 then
		good = false
		return nil
	end
	if os.clock() < rest then
		return nil
	end
	local ok, part = pcall(function(): MeshPart
		local status, content = (AssetService :: any):CreateDataModelContentAsync(Content.fromObject(mesh))
		if status ~= Enum.CreateContentResult.Success then
			error(tostring(status), 0)
		end
		return AssetService:CreateMeshPartAsync(content, options :: any)
	end)
	if not ok or not part then
		if good or rest == -math.huge then
			warn("StillMesh: the meshes stay editable for now:", part)
		end
		good, rest = false, os.clock() + AGAIN
		return nil
	end
	good = true
	mesh:Destroy()
	return part
end

return StillMesh
