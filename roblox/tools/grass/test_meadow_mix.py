"""Runs install-meadow-grass.lua and its undo on a stand-in: python3 test_meadow_mix.py LUAU OLD_DIR OUT_DIR"""
import os, subprocess, sys, tempfile
LUAU, OLD, OUT = sys.argv[1:4]; HERE = os.path.dirname(os.path.abspath(__file__)); N = ["GrassMeadow", "GrassRings", "GrassSystem"]
q = lambda t: "[=======[\n" + t + "]=======]"
new = {n: open(f"{HERE}/../../src/shared/{n}.lua").read() for n in N}; old = {n: open(f"{OLD}/{n}.lua").read() for n in N}
t = '''
local M = {}
local function inst(class) local o = { kids = {}, Name = class, Source = "" } return setmetatable(o, M) end
M.__index = function(o, k)
	if k == "FindFirstChild" then return function(s, n) for _, c in s.kids do if rawget(c, "Name") == n then return c end end end end
	if k == "Clone" then return function(s) local c = inst("x") c.Name, c.Source = s.Name, s.Source return c end end
	if k == "Destroy" then return function(s) s.Parent = nil end end
	for _, c in o.kids do if rawget(c, "Name") == k then return c end end
end
M.__newindex = function(o, k, v)
	if k == "Parent" then for _, p in ALL do local i = table.find(p.kids, o) if i then table.remove(p.kids, i) end end if v then table.insert(v.kids, o) end else rawset(o, k, v) end
end
RS, SS = inst("RS"), inst("SS") ALL = { RS, SS }
local running = false
game = { Name = "Elysium Playtest", GetService = function(_, n) return if n == "RunService" then { IsRunning = function() return running end } elseif n == "ReplicatedStorage" then RS else SS end }
Instance = { new = inst }
local OLD, NEW = {}, {}
'''
t = t.replace("local M = {}", "local RS, SS, ALL, game, Instance\nlocal M = {}")
for n in N: t += f"OLD.{n} = {q(old[n])}\nNEW.{n} = {q(new[n])}\n"
t += "local function install()\n" + open(OUT + "/install-meadow-grass.lua").read() + "\nend\nlocal function undo()\n" + open(OUT + "/undo-meadow-grass.lua").read() + '''
end
for n, s in OLD do local m = inst("m") m.Name, m.Source = n, string.gsub(s, "\\n", "\\r\\n") m.Parent = RS end
local function is(T) for n, s in T do if (string.gsub(RS[n].Source, "\\r\\n", "\\n")) ~= s then return false end end return true end
running = true print(install()) running = false assert(is(OLD))
game.Name = "Elysium Remake" print(install()) assert(is(OLD)) game.Name = "Elysium Playtest"
print(undo()) assert(is(OLD))
print(install()) assert(is(NEW), "every byte") print(install()) assert(is(NEW))
print(undo()) assert(is(OLD) and #SS.kids == 0)
RS.GrassRings.Source ..= " " print(install()) assert(not is(NEW))
print("all as expected")
'''
f = tempfile.mktemp(suffix=".lua"); open(f, "w").write(t); r = subprocess.run([LUAU, f], capture_output=True, text=True); print(r.stdout + r.stderr[:600]); sys.exit(r.returncode)
