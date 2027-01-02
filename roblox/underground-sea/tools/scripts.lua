-- Elysium, the underground sea: darkness, travel rows, nobody falls out of the world. Built by /underground-sea/studio-turn/src/gen.py. Edit mode, after the islands; safe to run again.
-- Undo: _G.BelowUndo = true, then run again: every changed script gets its old text back.
--@BASE
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do node = node and (node == game and game:GetService(part) or node:FindFirstChild(part)) end
	return node
end
local NEW = {
	{ "ReplicatedStorage", "Below", "ModuleScript", [==[
@DATA]==] },
	{ "ReplicatedStorage", "BelowRoof", "ModuleScript", [==[
@ROOF]==] },
	{ "ServerScriptService", "BelowServer", "Script", [==[
@SERVER]==] },
	{ "StarterPlayer.StarterPlayerScripts", "BelowClient", "LocalScript", [==[
@CLIENT]==] },
}
local PATCHES = {
	{ "ServerScriptService.DiveService", "if not d.human.Sit and p.Y < SeaConfig.Look.Reach and Sea.covers(p.X, p.Z) then",
		"if not d.human.Sit and p.Y > -1500 and p.Y < SeaConfig.Look.Reach and Sea.covers(p.X, p.Z) then -- [ElysiumBelow] under the continent this sea ends" },
	{ "ServerScriptService.AdminServer", "-- Test hook: ServerStorage.AdminDebug", [==[
-- [ElysiumBelow] to the islands of the underground sea and back
handlers.Below = function(player, op, name)
	local hook = ServerStorage:FindFirstChild("BelowAdmin")
	if not hook then return { ok = false, msg = "The underground sea is not installed." } end
	return hook:Invoke(op, player, name)
end -- [ElysiumBelow] end

-- Test hook: ServerStorage.AdminDebug]==] },
	{ "StarterPlayer.StarterPlayerScripts.AdminClient", "\tend -- [ElysiumLore] end\n", [==[
	end -- [ElysiumLore] end
	do -- [ElysiumBelow] every island of ReplicatedStorage.Below is listed here by itself
		local set = game:GetService("ReplicatedStorage"):FindFirstChild("Below")
		local okBelow, below = pcall(function() return require(set) end)
		if okBelow and below then
			local bt = addTab("Below", 12)
			local bl = scroller(bt, { Size = UDim2.fromScale(1, 1) })
			row(bl, "Back above ground", nil, "WHERE YOU STOOD BEFORE", { { text = "Up", variant = "primary", onClick = function() call("Below", "up") end } }, 1)
			for i, extra in ipairs(below.Calls or {}) do
				row(bl, extra.title, nil, extra.text, { { text = extra.button, onClick = function() call("Below", extra.op) end } }, 100 + i)
			end
			for i, place in ipairs(below.Islands) do
				row(bl, place.title, nil, "ISLAND OF THE UNDERGROUND SEA", { { text = "Go", onClick = function() call("Below", "go", place.name) end } }, 1 + i)
			end
		end
	end -- [ElysiumBelow] end
]==] },
}
local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local backup = ServerStorage:FindFirstChild("BelowBackup")
if undo then
	assert(backup, "no BelowBackup, nothing to undo")
	for _, p in PATCHES do
		local s, old = find(p[1]), backup:FindFirstChild(p[1])
		if s and old then
			local at = string.find(s.Source, p[3], 1, true) -- only our own lines go: later changes of other threads stay
			if at then s.Source = s.Source:sub(1, at - 1) .. p[2] .. s.Source:sub(at + #p[3]) log("restored " .. p[1]) else log("NOT restored, changed since: " .. p[1]) end
		end
	end
	for _, n in NEW do local s = find(n[1] .. "." .. n[2]) if s then s.Parent = nil end end
	workspace.FallenPartsDestroyHeight = backup:GetAttribute("FallHeight") or -500
	backup.Parent = nil
	return done("Scripts")
end
-- 1. every anchor first; one missing stops everything before a letter is changed
local plan = {}
for _, p in PATCHES do
	local s = find(p[1])
	assert(s, "missing script " .. p[1])
	local src = s.Source:gsub("\r\n", "\n")
	if string.find(src, p[3], 1, true) then log("already patched: " .. p[1])
	else
		local at = string.find(src, p[2], 1, true)
		assert(at, "anchor not found in " .. p[1])
		assert(not string.find(src, p[2], at + 1, true), "anchor twice in " .. p[1])
		table.insert(plan, { s, src:sub(1, at - 1) .. p[3] .. src:sub(at + #p[2]), p[1] })
	end
end
-- 2. keep what was
if not backup then
	backup = Instance.new("Folder")
	backup.Name, backup.Parent = "BelowBackup", ServerStorage
	backup:SetAttribute("FallHeight", workspace.FallenPartsDestroyHeight)
end
for _, p in plan do
	if not backup:FindFirstChild(p[3]) then
		local copy = p[1]:Clone()
		copy.Name = p[3]
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. write
for _, n in NEW do
	local parent = find(n[1])
	local s = parent:FindFirstChild(n[2])
	if not s then s = Instance.new(n[3]) s.Name = n[2] s.Parent = parent end
	s.Source = n[4]
	log("wrote " .. n[1] .. "." .. n[2])
end
for _, p in plan do p[1].Source = p[2] log("patched " .. p[3]) end
workspace.FallenPartsDestroyHeight = -9000
log("FallenPartsDestroyHeight is " .. workspace.FallenPartsDestroyHeight)
return done("Scripts")
