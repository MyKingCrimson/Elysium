-- Elysium mines: the Coal Cave's lowest lift stop, the Old Workings, can be used (1 January 2027). Studio, Edit mode, playtest file. Safe to run again.
-- Made by roblox/mines/build_lift.py. Runs after mine_faults.lua.
-- Six boards were part of a big piece of timber and shut the stop for good, and the cage had a rail on that side.
-- Before: import LiftStop.glb (scale 1, "Import only as a model") and put the model LiftStop into ServerStorage.MineImport.
-- 1 The timber without the boards, with a door frame. 2 A door of two leaves with a bar (moving pieces). 3 The cage, open on that side.
-- 4 Scripts: the bar is lifted from inside the Workings; who rides down later is let out by himself.
-- First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local PIECES = { -- name in the file, surface, place, size, moving piece
	{ "CoalCave__Timber_wood_01", "Timber", 22.356, -251.575, -25.5, 57.31, 20.85, 63.6 },
	{ "CoalCave__Move_leafleft_wood", "Timber", 1.857, 3.9, -0.14, 3.78, 6.8, 0.52, "leafleft" },
	{ "CoalCave__Move_leafleft_iron", "Iron", 1.2, 3.95, -0.675, 2.7, 4.8, 1.45, "leafleft" },
	{ "CoalCave__Move_leafright_wood", "Timber", -1.857, 3.874, -0.14, 3.79, 6.85, 0.52, "leafright" },
	{ "CoalCave__Move_leafright_iron", "Iron", -1.2, 3.95, -0.675, 2.7, 4.8, 1.45, "leafright" },
	{ "CoalCave__Move_doorbar_wood", "Timber", 0.0, 0.0, -0.0, 6.4, 0.66, 0.6, "doorbar" },
	{ "CoalCave__Move_doorbar_iron", "Iron", 0.0, 0.0, -0.0, 6.22, 0.74, 0.68, "doorbar" },
	{ "CoalCave__Move_cage_wood", "Timber", 0.0, 4.65, -0.0, 10.28, 10.1, 9.5, "cage" },
	{ "CoalCave__Move_cage_iron", "Iron", 0.0, 7.037, -0.0, 8.96, 14.07, 8.96, "cage" },
}
local PATCHES = {
	{ "ReplicatedStorage.Mines.MineConfig", [==[
			{ id = "grate", pieces = { "grate" }, solid = "shut", ask = { 28, -195, 12 }, near = { 32.5, -187, 12 }, text = "Lift the grate", thing = "Iron grate", hold = 1, open = 20, saved = true },
		},
		rides = {
			cage = { thing = "The lift", wheel = "wheel", floor = { 9.4, 9.4, 0 }, rail = 4.4, gate = 1,
				far = "workings", farOnly = true, -- the lift stops at the Old Workings only for those who once took it from there
				stops = { head = { at = { -7.6, 3, 0 }, name = "the yard" }, day = { at = { 7.6, -35, 0 }, name = "the Day Level" }, steps = { at = { 7.6, -187, 0 }, name = "the Black Steps" },
					workings = { at = { 0, -247, -7.8 }, name = "the Old Workings" } } },
		},
]==], [==[
			{ id = "grate", pieces = { "grate" }, solid = "shut", ask = { 28, -195, 12 }, near = { 32.5, -187, 12 }, text = "Lift the grate", thing = "Iron grate", hold = 1, open = 20, saved = true },
			{ id = "boards", pieces = { "doorbar", "leafleft", "leafright" }, solid = "shut", ask = { 0, -246.6, -9.5 }, text = "Lift the bar", thing = "Boarded up door", hold = 2, open = 60 },
		},
		rides = {
			cage = { thing = "The lift", wheel = "wheel", floor = { 9.4, 9.4, 0 }, rail = 4.4, gate = 3,
				far = "workings", farOnly = true, -- the lift stops at the Old Workings only for those who once took it from there
				stops = { head = { at = { -7.6, 3, 0 }, name = "the yard" }, day = { at = { 7.6, -35, 0 }, name = "the Day Level" }, steps = { at = { 7.6, -187, 0 }, name = "the Black Steps" },
					workings = { at = { 3.6, -246.6, -12 }, name = "the Old Workings", opens = "boards" } } },
		},
]==] },
	{ "ServerScriptService.MineWorks", [==[
local GUARD = 9 -- height of the unseen sides of a ride on its way
local function addRide(rec: any, id: string, r: any)
	local way = rec.data.rides[id]
]==], [==[
local GUARD = 9 -- height of the unseen sides of a ride on its way
local function addRide(rec: any, id: string, r: any, runs: { [string]: Running })
	local way = rec.data.rides[id]
]==] },
	{ "ServerScriptService.MineWorks", [==[
	for _, s in ipairs({ { fw / 2, 0, 0.3, fd }, { -fw / 2, 0, 0.3, fd }, { 0, fd / 2, fw, 0.3 }, { 0, -fd / 2, fw, 0.3 } }) do
		if r.gate and s[1] ~= 0 then continue end -- the open sides of the cage, where people step in and out
		plate(Vector3.new(s[3], r.rail, s[4]), base * CFrame.new(s[1], fy + r.rail / 2, s[2]))
]==], [==[
	for _, s in ipairs({ { fw / 2, 0, 0.3, fd }, { -fw / 2, 0, 0.3, fd }, { 0, fd / 2, fw, 0.3 }, { 0, -fd / 2, fw, 0.3 } }) do
		if r.gate and (s[1] ~= 0 or r.gate == 3 and s[2] < 0) then continue end -- the open sides of the cage, where people step in and out
		plate(Vector3.new(s[3], r.rail, s[4]), base * CFrame.new(s[1], fy + r.rail / 2, s[2]))
]==] },
	{ "ServerScriptService.MineWorks", [==[
		body:SetAttribute("Moving", false)
	end
]==], [==[
		body:SetAttribute("Moving", false)
		local door = runs[r.stops[order[i].name].opens]
		if door and not door.open and aboard() then move(door, true) end -- barred from the far side; whoever may ride there is let out
	end
]==] },
	{ "ServerScriptService.MineWorks", [==[
		local a, at = button(rec, info.at or { w[1], w[2] + 3, w[3] }, "Call it", r.thing, 0)
		a.Triggered:Connect(function(player)
]==], [==[
		local a, at = button(rec, info.at or { w[1], w[2] + 3, w[3] }, "Call it", r.thing, 0)
		-- a pump or a door often stands beside it: with one key for both, the camera chose which of them offered itself
		a.KeyboardKeyCode, a.GamepadKeyCode, a.Exclusivity, a.UIOffset = Enum.KeyCode.G, Enum.KeyCode.ButtonY, Enum.ProximityPromptExclusivity.AlwaysShow, Vector2.new(0, -110)
		a.Triggered:Connect(function(player)
]==] },
	{ "ServerScriptService.MineWorks", [==[
			for _, w in ipairs(cfg.works or {}) do runs[w.id] = addWork(rec, w, home) end
			for name, r in pairs(cfg.rides or {}) do addRide(rec, name, r) end
			if cfg.notes then addNotes(rec, cfg.notes, runs) end
]==], [==[
			for _, w in ipairs(cfg.works or {}) do runs[w.id] = addWork(rec, w, home) end
			for name, r in pairs(cfg.rides or {}) do addRide(rec, name, r, runs) end
			if cfg.notes then addNotes(rec, cfg.notes, runs) end
]==] },
	{ "ReplicatedStorage.Mines.Data.CoalCave", [==[
87.048, 12, -0.178, -0.984, 0, 0.984, -0.178, 0, 0, 0, 1 } } },
]==], [==[
87.048, 12, -0.178, -0.984, 0, 0.984, -0.178, 0, 0, 0, 1 } }, leafleft = { { 0, -3.85, -250, -7.15, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.9, -3.85, -250, -7.15, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 1.15, -3.85, -250, -7.15, 0.992, 0, 0.126, 0, 1, 0, -0.126, 0, 0.992 }, { 1.4, -3.85, -250, -7.15, 0.903, 0, 0.429, 0, 1, 0, -0.429, 0, 0.903 }, { 1.65, -3.85, -250, -7.15, 0.656, 0, 0.755, 0, 1, 0, -0.755, 0, 0.656 }, { 1.9, -3.85, -250, -7.15, 0.299, 0, 0.954, 0, 1, 0, -0.954, 0, 0.299 }, { 2.15, -3.85, -250, -7.15, -0.013, 0, 1, 0, 1, 0, -1, 0, -0.013 }, { 2.4, -3.85, -250, -7.15, -0.139, 0, 0.99, 0, 1, 0, -0.99, 0, -0.139 } }, leafright = { { 0, 3.85, -250, -7.15, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.9, 3.85, -250, -7.15, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 1.15, 3.85, -250, -7.15, 0.992, 0, -0.126, 0, 1, 0, 0.126, 0, 0.992 }, { 1.4, 3.85, -250, -7.15, 0.903, 0, -0.429, 0, 1, 0, 0.429, 0, 0.903 }, { 1.65, 3.85, -250, -7.15, 0.656, 0, -0.755, 0, 1, 0, 0.755, 0, 0.656 }, { 1.9, 3.85, -250, -7.15, 0.299, 0, -0.954, 0, 1, 0, 0.954, 0, 0.299 }, { 2.15, 3.85, -250, -7.15, -0.013, 0, -1, 0, 1, 0, 1, 0, -0.013 }, { 2.4, 3.85, -250, -7.15, -0.139, 0, -0.99, 0, 1, 0, 0.99, 0, -0.139 } }, doorbar = { { 0, 0, -246.13, -8.05, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.15, 0, -245.719, -8.342, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.3, 0, -245.464, -9.077, 1, 0, 0, 0, 1, 0, 0, 0, 1 }, { 0.45, -0.157, -245.519, -10.048, 0.997, -0.074, 0, 0.074, 0.997, 0, 0, 0, 1 }, { 0.6, -0.572, -245.877, -11.044, 0.964, -0.265, 0, 0.265, 0.964, 0, 0, 0, 1 }, { 0.75, -1.158, -246.32, -11.858, 0.856, -0.517, 0, 0.517, 0.856, 0, 0, 0, 1 }, { 0.9, -1.83, -246.43, -12.28, 0.653, -0.758, 0, 0.758, 0.653, 0, 0, 0, 1 }, { 1.05, -2.502, -246.54, -12.3, 0.385, -0.923, 0, 0.923, 0.385, 0, 0, 0, 1 }, { 1.2, -3.088, -246.636, -12.3, 0.12, -0.993, 0, 0.993, 0.12, 0, 0, 0, 1 }, { 1.35, -3.503, -246.704, -12.3, -0.074, -0.997, 0, 0.997, -0.074, 0, 0, 0, 1 }, { 1.5, -3.66, -246.73, -12.3, -0.148, -0.989, 0, 0.989, -0.148, 0, 0, 0, 1 } } },
]==] },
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
