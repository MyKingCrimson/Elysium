#!/usr/bin/env python3
"""python3 weapon_styles_dryrun.py LUAU LIVE_DIR INSTALLER [JOINED_DIR]   Runs the installer itself on a copy of the game's scripts outside Studio:
check, install, install again, undo. Nothing may be changed by the check, the second install finds everything in place, undo gives every script back letter by letter."""
import pathlib, re, subprocess, sys, tempfile
luau, live, inst = sys.argv[1], pathlib.Path(sys.argv[2]), pathlib.Path(sys.argv[3]).read_text()
backup = re.search(r'"(WeaponStyles\w*Backup\w*)"', inst)[1]
joined = pathlib.Path(sys.argv[4]) if len(sys.argv) > 4 else None
quote = lambda s: f"[========[\n{s}]========]"
read = lambda p: p.read_bytes().decode().replace("\r\n", "\n")
names = re.findall(r'table\.insert\(PATCHES, \{ path = "([^"]+)"', inst)
new = re.findall(r'table\.insert\(NEW, \{ path = "([^"]+)"', inst)
s = """
local function node(class, name) local o = { ClassName = class, Name = name, kids = {}, Source = "" }
	local m = {} m.__index = function(t, k)
		if k == "FindFirstChild" then return function(_, n) for _, c in t.kids do if c.Name == n then return c end end end end
		if k == "GetService" then return function(_, n) return t:FindFirstChild(n) end end
		if k == "IsA" then return function(_, c) return c == t.ClassName or c == "LuaSourceContainer" and t.ClassName == "ModuleScript" end end
		if k == "IsRunning" then return function() return false end end
		if k == "Parent" then return rawget(t, "up") end
		if k == "Clone" then return function() local c = node(t.ClassName, t.Name) c.Source = t.Source return c end end
		if k == "Destroy" then return function() t.Parent = nil end end
	end
	m.__newindex = function(t, k, v)
		if k ~= "Parent" then rawset(t, k, v) return end
		local up = rawget(t, "up") if up then table.remove(up.kids, table.find(up.kids, t)) end
		rawset(t, "up", v) if v then table.insert(v.kids, t) end
	end
	return setmetatable(o, m) end
Instance = { new = function(c) return node(c, c) end }
game = node("DataModel", "game")
for _, n in { "RunService", "ServerStorage", "ReplicatedStorage", "ServerScriptService", "StarterPlayer" } do node("Service", n).Parent = game end
local function at(path) local o = game for part in string.gmatch(path, "[^%.]+") do local k = o:FindFirstChild(part) if not k then k = node("ModuleScript", part) k.Parent = o end o = k end return o end
LIVE, JOINED, NEW = {}, {}, {}
"""
for n in names:
    s += f'LIVE["{n}"] = {quote(read(live / (n + ".lua")))}\n'
    if joined: s += f'JOINED["{n}"] = {quote(read(joined / (n + ".lua")))}\n'
s += "PARENTS = {" + ",".join(f'"{n.rsplit(".", 1)[0]}"' for n in new if "." in n and n.rsplit(".", 1)[0] not in new) + "}\n"
s += "local function run(mode)\n" + "".join(f'if mode == "{m}" then return (function()\n{inst.replace(chr(10) + "local MODE = " + chr(34) + "check" + chr(34), chr(10) + "local MODE = " + chr(34) + m + chr(34))}\nend)() end\n' for m in ("check", "install", "undo")) + "end\n"
s += """
for n, src in LIVE do at(n).Source = src end
for _, n in PARENTS do at(n) end -- what an earlier installer has made
local function same(t, what) for n, src in t do assert(at(n).Source == src, what .. ": " .. n) end end
assert(string.find(run("check"), "everything fits")) same(LIVE, "the check changed something") assert(not game:FindFirstChild("ServerStorage"):FindFirstChild("WeaponStylesInstallBackup"))
assert(string.find(run("install"), "read back")) same(JOINED, "not the joined script")
for n, src in LIVE do assert(game:FindFirstChild("ServerStorage"):FindFirstChild("WeaponStylesInstallBackup"):FindFirstChild(n).Source == src, "backup of " .. n) end
assert(string.find(run("check"), ": 0 places to change in 0 scripts")) run("install") same(JOINED, "changed twice")
assert(string.find(run("undo"), "taken out")) same(LIVE, "undo left something")
-- a script somebody else has changed at one of the places: nothing at all is written
local one = next(LIVE) local hit = at(one) hit.Source = "-- something else"
assert(string.find(run("install"), "STOPPED")) for n, src in LIVE do assert(n == one or at(n).Source == src) end
print("dry run: all ok")
"""
s = s.replace('FindFirstChild("WeaponStylesInstallBackup")', f'FindFirstChild("{backup}")')
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f: f.write(s)
r = subprocess.run([luau, f.name], capture_output=True, text=True); t = r.stdout + r.stderr
print("\n".join(l[:220] for l in t.splitlines()[:6] + ["..."] + t.splitlines()[-6:])); sys.exit("dry run: all ok" not in t)
