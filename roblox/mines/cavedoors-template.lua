-- Elysium caves after the owner's playtest (2 January 2027). Studio, Edit mode, playtest file, after mine_faults.lua and lift_stop.lua. Safe to run again.
-- Made by roblox/mines/build_cavedoors.py; holes found and tried out by roblox/tools/mines/faults (close.py, a walking body half a stud wide).
-- 1 Lids and plugs: unseen parts where one fell out of a cave, mostly behind the entrance rocks of Ruby and Amethyst (folder Lids_caves in each mine model).
-- 2 F2 Travel: "Caves" lists every cave and sets one down before its real door, looking at it (MineConfig.Stands). Until now it listed five old entrance pieces.
-- 3 A mine loads as one and stays loaded for whoever is near it (MinePlace); each old entrance piece loads as one.
-- No uploads. First "check", then "install"; "undo" puts everything back.
local MODE = "check"
local LIDS = {
--DATA
}
local PATCHES = {
--PATCHES
}
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "STOP: this is not the playtest file: " .. game.Name end
if game:GetService("RunService"):IsRunning() then return "STOP: end Play first" end
local SES = game:GetService("ScriptEditorService")
local models = game:GetService("ServerStorage"):FindFirstChild("MineModels")
local map = workspace:FindFirstChild("ElysiumMap")
local doors = map and map:FindFirstChild("CaveEntrances")
local said, wrong, todo = {}, {}, {}
local function script_(path: string): any
	local at: any = game
	for i, n in ipairs(string.split(path, ".")) do at = at and (i == 1 and game:GetService(n) or at:FindFirstChild(n)) end
	return at
end
local function once(s: string, t: string): number?
	local a, b = s:find(t, 1, true)
	return (a and not s:find(t, b + 1, true)) and a or nil
end
if not models then table.insert(wrong, "ServerStorage.MineModels is missing") end
if not doors then table.insert(wrong, "ElysiumMap.CaveEntrances is missing") end
for site in pairs(LIDS) do if models and not models:FindFirstChild(site) then table.insert(wrong, site .. " is missing") end end
for _, c in ipairs(PATCHES) do
	local at = script_(c[1])
	if not at then table.insert(wrong, c[1] .. " is missing") continue end
	local src = at.Source:gsub("\r\n", "\n")
	local inside = once(src, c[3]) ~= nil
	local from, to = c[2], c[3]
	if MODE == "undo" then from, to = to, from end
	if inside ~= (MODE == "undo") then table.insert(said, at.Name .. ": already done")
	elseif once(src, from) then table.insert(todo, { at, from, to })
	else table.insert(wrong, at.Name .. ": the text to change is not there once: " .. from:sub(1, 70)) end
end
if #wrong > 0 then return "NOTHING CHANGED. " .. table.concat(wrong, "\n") end
local n = 0
for _, list in pairs(LIDS) do n += #list end
if MODE == "check" then return ("ready: %d texts to change, %d lids\n%s"):format(#todo, n, table.concat(said, "\n")) end

for site, list in pairs(LIDS) do
	local old = models[site]:FindFirstChild("Lids_caves")
	if old then old:Destroy() end
	if MODE == "undo" then continue end
	local home = Instance.new("Folder")
	home.Name = "Lids_caves"
	for _, b in ipairs(list) do -- the models lie with the mouth of the mine in the middle of the world
		local p = Instance.new("Part")
		p.Size, p.CFrame = Vector3.new(b[4], b[5], b[6]), CFrame.new(b[1], b[2], b[3])
		p.Transparency, p.Anchored, p.CanTouch, p.CastShadow, p.Material = 1, true, false, false, Enum.Material.Rock
		p.Parent = home
	end
	home.Parent = models[site]
end
for _, m in doors:GetChildren() do
	if m:IsA("Model") then m.ModelStreamingMode = if MODE == "undo" then Enum.ModelStreamingMode.Default else Enum.ModelStreamingMode.Atomic end
end
for _, t in ipairs(todo) do
	SES:UpdateSourceAsync(t[1], function(s: string)
		s = s:gsub("\r\n", "\n")
		local a = once(s, t[2])
		return a and s:sub(1, a - 1) .. t[3] .. s:sub(a + #t[2]) or s
	end)
	table.insert(said, t[1].Name .. ": changed")
end
return ("%s done, %d lids\n%s"):format(MODE, if MODE == "undo" then 0 else n, table.concat(said, "\n"))
