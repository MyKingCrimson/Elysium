local MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these places out again
-- Elysium: room for the meshes that move. Built by roblox/tools/smooth/repairs/mesh-room/build_install.py. Edit mode, playtest file, AFTER the whale oil and the sea.
-- Painted land, rough coast and recoloured crystals become plain content once they are finished; the whale oil's meshes get the size they need. Nothing looks different.
local RS = game:GetService("ReplicatedStorage")
if game:GetService("RunService"):IsRunning() then return "stopped, end Play first" end
local STILL = [=[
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
]=]
local PLACES = {
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
local MeadowMap: any = require(ReplicatedStorage:WaitForChild("MeadowMap"))
]=], [=[
local MeadowMap: any = require(ReplicatedStorage:WaitForChild("MeadowMap"))
local StillMesh: any = require(ReplicatedStorage:WaitForChild("StillMesh")) -- [ElysiumMeshRoom]
]=] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
		m.part:Destroy()
		m.mesh:Destroy()
	end
	table.clear(cell.meshes)]=], [=[
		m.part:Destroy()
		if m.mesh then m.mesh:Destroy() end
	end
	table.clear(cell.meshes)]=] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
	local spare = AssetService:CreateEditableMesh()]=], [=[
	if StillMesh.works() then return { mesh = mesh, middle = middle, triangles = 0 } end -- finished land takes no room any more: nothing to keep free
	local spare = AssetService:CreateEditableMesh()]=] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
	local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(m.mesh), { FixedSize = true })
	if slimmed and slim then m.mesh:Destroy() m.mesh = slim end
	local ok, part = pcall(]=], [=[
	local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }
	local still = StillMesh.part(m.mesh, options) -- land never changes again: as plain content it takes no room at all
	if still then
		m.mesh = nil
	else
		local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(m.mesh), { FixedSize = true })
		if slimmed and slim then m.mesh:Destroy() m.mesh = slim end
	end
	local ok, part = true, still
	if not still then ok, part = pcall(]=] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
Content.fromObject(m.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
]=], [=[
Content.fromObject(m.mesh), options) end
]=] },
	{ "StarterPlayer.StarterPlayerScripts.MeadowGround", [=[
		for _, m in done do m.part:Destroy() m.mesh:Destroy() end]=], [=[
		for _, m in done do m.part:Destroy() if m.mesh then m.mesh:Destroy() end end]=] },
	{ "StarterPlayer.StarterPlayerScripts.SeaFixed", [=[
local AssetService = game:GetService("AssetService")
]=], [=[
local AssetService = game:GetService("AssetService")
local StillMesh = require(game:GetService("ReplicatedStorage"):WaitForChild("StillMesh")) :: any -- [ElysiumMeshRoom]
]=] },
	{ "StarterPlayer.StarterPlayerScripts.SeaFixed", [=[
-- For a mesh that came to nothing.]=], [=[
-- For a mesh that never changes again: its part alone, without an editable mesh that holds room. nil = it stays editable, use finish.
function SeaFixed.still(mesh: EditableMesh): MeshPart?
	local part = StillMesh.part(mesh, { CollisionFidelity = Enum.CollisionFidelity.Box })
	if part then
		done(mesh)
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	end
	return part
end

-- For a mesh that came to nothing.]=] },
	{ "StarterPlayer.StarterPlayerScripts.SeaCoast", [=[
	return SeaFixed.finish(mesh, {})]=], [=[
	local still = SeaFixed.still(mesh)
	if still then
		return nil, still
	end
	return SeaFixed.finish(mesh, {})]=] },
	{ "StarterPlayer.StarterPlayerScripts.SeaCoast", [=[
		if not mesh or not part then
			self.rest]=], [=[
		if not part then
			self.rest]=] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [=[
				for id, p in pairs(chip) do em:SetPosition]=], [=[
				local still = require(ReplicatedStorage:WaitForChild("StillMesh")) :: any -- [ElysiumMeshRoom] nothing moves in it again
				for id, p in pairs(chip) do em:SetPosition]=] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [=[
				new = (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise })
				mended[]=], [=[
				new = still.part(em, { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise }) or (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise })
				mended[]=] },
	{ "StarterPlayer.StarterPlayerScripts.MineView", [=[
				new = (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise })
				tinted[]=], [=[
				new = (require(ReplicatedStorage:WaitForChild("StillMesh")) :: any).part(em, { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise }) or (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), { CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise }) -- [ElysiumMeshRoom]
				tinted[]=] },
	{ "ReplicatedStorage.OilFire.OilView", [=[
local function strokes(parent: Instance, count: number)]=], [=[
-- [ElysiumMeshRoom] The sea's own way to a mesh of fixed size (its module was once called SeaMesh): a growing one holds room for 60,000 corners.
local function fixed(m: any, ids: any): (any, MeshPart?)
	local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts") :: any
	local finisher = scripts and (scripts:FindFirstChild("SeaFixed", true) or scripts:FindFirstChild("SeaMesh", true))
	if not finisher then
		return m, partOf(m)
	end
	for i, id in ids.verts do -- apart from each other while it is copied, or the engine may take them for one corner
		m:SetPosition(id, Vector3.new(i % 24, i % 7, i / 24))
	end
	for i, id in ids.uvs or {} do
		m:SetUV(id, Vector2.new(i % 31 / 31, i / 1e4))
	end
	local copy, part = (require(finisher) :: any).finish(m, ids)
	if copy then
		copy:BatchSetValues(ids.verts, table.create(#ids.verts, AWAY))
	end
	return copy, part
end

local function strokes(parent: Instance, count: number)]=] },
	{ "ReplicatedStorage.OilFire.OilView", [=[
	local finisher = Players.LocalPlayer:FindFirstChild("PlayerScripts") and Players.LocalPlayer.PlayerScripts:FindFirstChild("SeaMesh", true)
	if finisher then
		m, part = (require(finisher) :: any).finish(m, list)
	else
		part = partOf(m)
	end
]=], [=[
	m, part = fixed(m, list)
]=] },
	{ "ReplicatedStorage.OilFire.OilView", [=[
	local part = partOf(m)
	if not part then
		return nil
	end
	part.Name, part.Material = "OilFilm"]=], [=[
	local copy, part = fixed(m, { verts = list, colors = colors, uvs = uvs })
	if not copy or not part then
		return nil
	end
	m = copy
	part.Name, part.Material = "OilFilm"]=] },
}
local function find(path: string): any
	local node: any = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (if node == game then game:GetService(part :: any) else node:FindFirstChild(part))
	end
	return node
end
local function count(text: string, what: string): number
	local n, at = 0, 1
	while true do
		local a, b = string.find(text, what, at, true)
		if not a then return n end
		n, at = n + 1, (b :: number) + 1
	end
end
local function swap(text: string, a: string, b: string): string
	local from, to = string.find(text, a, 1, true)
	return string.sub(text, 1, (from :: number) - 1) .. b .. string.sub(text, (to :: number) + 1)
end
local text: { [string]: string }, order, todo, done, wrong, absent = {}, {}, 0, 0, {}, {}
local from, to, step = 1, #PLACES, 1
if MODE == "undo" then from, to, step = #PLACES, 1, -1 end
for i = from, to, step do
	local path, old, new = PLACES[i][1], PLACES[i][2], PLACES[i][3]
	local script = find(path)
	if not script then absent[path] = true continue end -- a part of the game that is not in this file (the whale oil, say)
	if not text[path] then text[path] = script.Source table.insert(order, path) end
	if MODE == "undo" then old, new = new, old end
	local has, is = count(text[path], new), count(text[path], old)
	local inside = string.find(new, old, 1, true) ~= nil -- the new text may hold the old one, and the other way round
	local already = if inside then has == 1 else has == 1 and is == 0
	if MODE == "undo" and is == 0 then already = true elseif MODE == "undo" then already = false end
	if already then
		done += 1
	elseif is == 1 then
		text[path] = swap(text[path], old, new)
		todo += 1
	else
		table.insert(wrong, path .. ", place " .. i .. " (found " .. is .. " times)")
	end
end
local names = {}
for path in absent do table.insert(names, path) end
local say = ("%s: %d places to change, %d already done, %d don't fit%s"):format(MODE, todo, done, #wrong, if #names > 0 then ", not in this file: " .. table.concat(names, ", ") else "")
if #wrong > 0 then return say .. "\nDOES NOT FIT, nothing was changed:\n" .. table.concat(wrong, "\n") end
if MODE ~= "install" and MODE ~= "undo" then return say .. "\neverything fits, nothing was changed" end
local module = RS:FindFirstChild("StillMesh")
if MODE == "install" then
	if not module then
		module = Instance.new("ModuleScript")
		module.Name = "StillMesh"
		module.Parent = RS
	end
	module.Source = STILL
end
for _, path in order do
	local script = find(path)
	if script.Source ~= text[path] then script.Source = text[path] end
end
if MODE == "undo" and module then module:Destroy() end
for _, path in order do
	if find(path).Source ~= text[path] then return say .. "\nSTOPPED: " .. path .. " does not read back" end
end
return say .. "\n" .. (if MODE == "undo" then "taken out" else "installed") .. " and read back"
