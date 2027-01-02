-- Elysium mines: the Coal Cave's lowest lift stop, the Old Workings, can be used (1 January 2027). Studio, Edit mode, playtest file. Safe to run again.
-- Made by roblox/mines/build_lift.py. Runs after mine_faults.lua.
-- Six boards were part of a big piece of timber and shut the stop for good, and the cage had a rail on that side.
-- Before: import LiftStop.glb (scale 1, "Import only as a model") and put the model LiftStop into ServerStorage.MineImport.
-- 1 The timber without the boards, with a door frame. 2 A door of two leaves with a bar (moving pieces). 3 The cage, open on that side.
-- 4 Scripts: the bar is lifted from inside the Workings; who rides down later is let out by himself.
-- First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local PIECES = { -- name in the file, surface, place, size, moving piece
--PIECES
}
local PATCHES = {
--PATCHES
}
assert(not game:GetService("RunService"):IsRunning(), "Edit mode only")
local ServerStorage, AssetService, SES = game:GetService("ServerStorage"), game:GetService("AssetService"), game:GetService("ScriptEditorService")
local mine = ServerStorage:FindFirstChild("MineModels") and ServerStorage.MineModels:FindFirstChild("CoalCave")
assert(mine and mine:FindFirstChild("Pieces"), "ServerStorage.MineModels.CoalCave is missing")
local pieces, kept = mine.Pieces, ServerStorage:FindFirstChild("LiftStopUndo")
local said, wrong, todo = {}, {}, {}
local function at_(path: string): any
	local at: any = game
	for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end
	return at
end
local function once(s: string, t: string): number?
	local a, b = s:find(t, 1, true)
	return (a and not s:find(t, b + 1, true)) and a or nil
end
for _, c in ipairs(PATCHES) do
	local at, from, to = at_(c[1]), c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if not at then table.insert(wrong, c[1] .. " is missing")
	elseif (at.Source:find(c[3], 1, true) == nil) == (MODE == "undo") and at.Source:find(to, 1, true) then table.insert(said, at.Name .. ": already done")
	elseif once(at.Source, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once (did mine_faults.lua run first?): " .. from:sub(1, 70)) end
end
local found = {}
if MODE ~= "undo" and not kept then
	local box = ServerStorage:FindFirstChild("MineImport")
	local raw = box and box:FindFirstChild("LiftStop")
	for _, d in ipairs(raw and raw:GetDescendants() or {}) do if d:IsA("MeshPart") then found[(d.Name:gsub("%.%d+$", ""))] = d end end
	for _, q in ipairs(PIECES) do
		local p = found[q[1]]
		if not p then table.insert(wrong, q[1] .. " is not in ServerStorage.MineImport.LiftStop")
		elseif (p.Size - Vector3.new(q[6], q[7], q[8])).Magnitude > 0.1 then table.insert(wrong, q[1] .. " has another size: import it at scale 1") end
	end
	if not mine:FindFirstChild("Timber_wood_01") or not pieces:FindFirstChild("cage") then table.insert(wrong, "the old timber or the old cage is missing") end
end
if MODE == "undo" and not kept then table.insert(wrong, "nothing to undo: ServerStorage.LiftStopUndo is missing") end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
if MODE == "check" then return ("ready: %d texts to change, %s\n%s"):format(#todo, kept and "the pieces are in" or #PIECES .. " pieces to put in", table.concat(said, "\n")) end

if MODE == "undo" then
	for _, n in ipairs({ "leafleft", "leafright", "doorbar", "cage" }) do
		local p = pieces:FindFirstChild(n)
		if p then p:Destroy() end
	end
	mine.Timber_wood_01:Destroy()
	kept.Timber_wood_01.Parent = mine
	kept.cage.Parent = pieces
	kept:Destroy()
elseif not kept then
	local G = loadstring((at_("ReplicatedStorage.Mines.MineConfig").Source:gsub("^%-%-!strict", "")))()
	local SOLID = { exact = Enum.CollisionFidelity.PreciseConvexDecomposition, hull = Enum.CollisionFidelity.Hull, none = Enum.CollisionFidelity.Box }
	local old, cage = mine.Timber_wood_01, pieces.cage
	local like = { Timber = old, Iron = cage:FindFirstChild("Move_cage_iron") }
	local fresh = {}
	for _, q in ipairs(PIECES) do -- first make them all, then change the mine
		local s, size = G.Surfaces[q[2]], Vector3.new(q[6], q[7], q[8])
		local p = found[q[1]]:Clone()
		p:ClearAllChildren()
		local made = AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = SOLID[s.solid], RenderFidelity = Enum.RenderFidelity.Automatic }) -- the property alone does not change the real collision
		p:ApplyMesh(made)
		p.Name, p.Size = q[1]:gsub("^CoalCave__", ""), size
		p.CFrame = CFrame.new(q[3], q[4], q[5]) * CFrame.Angles(0, math.pi, 0) -- the importer lays every shape down half a turn round
		for _, k in ipairs({ "Color", "Material", "MaterialVariant", "Reflectance" }) do p[k] = (like[q[2]] :: any)[k] end
		for _, c in ipairs((like[q[2]] :: any):GetChildren()) do c:Clone().Parent = p end
		p.Anchored, p.CanTouch, p.Massless = true, false, false
		p.CanCollide = s.solid ~= "none"
		p.CanQuery, p.CastShadow = p.CanCollide, p.CanCollide
		table.insert(fresh, { p, q[9] })
	end
	kept = Instance.new("Folder")
	kept.Name = "LiftStopUndo"
	kept.Parent = ServerStorage
	old.Parent, cage.Parent = kept, kept
	for _, f in ipairs(fresh) do
		local p, move = f[1], f[2]
		if move then
			local m = pieces:FindFirstChild(move)
			if not m then
				m = Instance.new("Model")
				m.Name, m.WorldPivot = move, CFrame.new()
				m.Parent = pieces
			end
			p:SetAttribute("Solid", p.CanCollide or nil)
			p.Parent = m
		else
			p.Parent = mine
		end
	end
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	table.insert(said, t[1].Name .. ": changed")
end
return MODE .. " done\n" .. table.concat(said, "\n")
