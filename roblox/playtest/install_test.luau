-- Offline test of install_playtest_tools.lua with Lune:  lune run install_test.luau <installer> <folder>
-- The folder holds AdminServer.base, AdminClient.base, SkillService.base (before) and optionally the same names with .theirs (expected after).
local fs, luau, process = require("@lune/fs"), require("@lune/luau"), require("@lune/process")
local installer, dir = fs.readFile(process.args[1]), process.args[2]
local function norm(s) return (s:gsub("\r", ""):gsub("%s+$", "") .. "\n") end

local Inst = {}
Inst.__index = function(t, k)
	if k == "Parent" then return rawget(t, "_p") end
	return Inst[k]
end
Inst.__newindex = function(t, k, v)
	if k == "Parent" then
		local old = rawget(t, "_p")
		if old then table.remove(old.kids, table.find(old.kids, t)) end
		rawset(t, "_p", v)
		if v then table.insert(v.kids, t) end
	else rawset(t, k, v) end
end
local function new(class, name, parent, source)
	local t = setmetatable({ class = class, Name = name, kids = {}, attrs = {}, Source = source }, Inst)
	if parent then t.Parent = parent end
	return t
end
function Inst.FindFirstChild(t, n) for _, k in t.kids do if k.Name == n then return k end end return nil end
function Inst.GetDescendants(t) local o = {} for _, k in t.kids do table.insert(o, k) for _, d in k:GetDescendants() do table.insert(o, d) end end return o end
function Inst.IsA(t, c) return t.class == c or (c == "LuaSourceContainer" and (t.class:find("Script") ~= nil)) end
function Inst.GetAttribute(t, a) return t.attrs[a] end
function Inst.SetAttribute(t, a, v) t.attrs[a] = v end

local function world(mastery: boolean)
	local g = {}
	for _, n in { "ServerScriptService", "ReplicatedStorage", "StarterPlayer", "StarterGui", "Workspace" } do g[n] = new("Folder", n) end
	local ps = new("Folder", "StarterPlayerScripts", g.StarterPlayer)
	new("Script", "AdminServer", g.ServerScriptService, norm(fs.readFile(dir .. "/AdminServer.base")))
	new("ModuleScript", "SkillService", g.ServerScriptService, norm(fs.readFile(dir .. "/SkillService.base")))
	new("LocalScript", "AdminClient", ps, norm(fs.readFile(dir .. "/AdminClient.base")))
	new("ModuleScript", "SkillConfig", new("Folder", "Skills", g.ReplicatedStorage), mastery and "Mastery = {}" or "")
	local map = new("Folder", "ElysiumMap", g.Workspace)
	for i = 1, 3 do new("MeshPart", "VineRow2", map).Color = { R = if i == 1 then 0.6 else 0.1, G = 0.3 } end
	return g
end
local function run(g, undo: boolean)
	local src = installer
	if undo then src = src:gsub("local UNDO = false", "local UNDO = true", 1) end
	local said = ""
	local env = {
		game = { GetService = function(_, n) return g[n] end }, workspace = g.Workspace,
		Instance = { new = function(c) return new(c, c) end },
		Color3 = { fromRGB = function(r, gg, b) return { R = r / 255, G = gg / 255, B = b / 255 } end },
		print = function(s) said = s end,
	}
	local f = luau.load(src, { debugName = "installer", environment = env })
	local ok, err = pcall(f)
	return ok, if ok then said else tostring(err)
end
local function snap(g)
	local o = {}
	for _, s in g do for _, d in s:GetDescendants() do if d.Source then o[d.Name] = d.Source end end end
	return o
end
local function same(a, b) for k, v in a do if b[k] ~= v then return false, k end end for k in b do if a[k] == nil then return false, k end end return true end

local g = world(true)
local before = snap(g)
local ok, msg = run(g, false)
print("install", ok, msg)
if not ok then process.exit(1) end
local after = snap(g)
for name, text in after do luau.compile(text) end
for _, n in { "AdminServer", "AdminClient", "SkillService" } do
	if fs.isFile(dir .. "/" .. n .. ".theirs") then
		assert(after[n] == norm(fs.readFile(dir .. "/" .. n .. ".theirs")), n .. " differs from the expected text")
		print(n, "exactly as expected")
	end
end
print("second run", run(g, false))
assert(same(after, snap(g)), "a second run changed something")
print("undo", run(g, true))
assert(same(before, snap(g)), "undo left something behind")
local bare = world(false)
local was = snap(bare)
local ok2, why = run(bare, false)
assert(not ok2 and same(was, snap(bare)), "must refuse and change nothing without weapon mastery")
print("refuses without mastery:", (why:gsub("\n", " ")))
print("ALL GOOD")
