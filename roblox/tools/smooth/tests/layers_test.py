"""Runs a made installer against a stand-in for Studio: every row must find its part, move it, and be undone.
Usage: python3 layers_test.py fix.lua [path to luau]"""
import json, re, subprocess, sys, tempfile
src = open(sys.argv[1]).read(); luau = sys.argv[2] if len(sys.argv) > 2 else 'luau'
rows = json.loads(re.search(r'\[==\[(.*?)\]==\]', src, re.S).group(1))
def lua(v):
    if isinstance(v, dict): return '{' + ','.join(f'[{json.dumps(k)}]={lua(x)}' for k, x in v.items()) + '}'
    if isinstance(v, list): return '{' + ','.join(map(lua, v)) + '}'
    return json.dumps(v)
sample = {k: v[:3000] for k, v in rows.items()}; total = sum(map(len, sample.values()))
stub = '''
local V = {}
V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X^2 + v.Y^2 + v.Z^2) end end
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
local Vector3 = { new = vec }
local C = {}
local cf
C.__add = function(a, q) return cf(a.Position + q) end
function cf(p) local c = setmetatable({ Position = p }, C) c.Rotation = setmetatable({}, { __add = function(_, q) return cf(q) end }) return c end
local DATA = ''' + lua(sample) + '''
local all = {}
local function node(name) return { Name = name, kids = {}, FindFirstChild = function(s, n) return s.kids[n] end } end
local top = node("game")
for path, rows in DATA do
	local at = top
	for n in string.gmatch(path, "[^/]+") do at.kids[n] = at.kids[n] or node(n) at = at.kids[n] end
	local list = {}
	for i, r in rows do
		local e = (i % 3 - 1) * 0.0004 -- a saved number is rounded
		local d = setmetatable({ Name = r[13], Anchored = true, Size = vec(r[4], r[5], r[6]), CFrame = cf(vec(r[1] + e, r[2] - e, r[3] + e)), IsA = function() return true end }, { __index = function(s, k) if k == "Position" then return s.CFrame.Position end end })
		d.was = d.CFrame.Position
		table.insert(list, d) table.insert(all, d)
	end
	at.GetDescendants = function() return list end
end
local JSON = DATA
local services = { HttpService = { JSONDecode = function() return JSON end }, ChangeHistoryService = { TryBeginRecording = function() return nil end } }
top.GetService = function(_, n) return services[n] end
local game, task, _G = top, { wait = function() end }, {}
local loose = 0
'''
body = src.replace(re.search(r'\[==\[.*?\]==\]', src, re.S).group(0), '""')
tail = '''
local moved = 0
for _, d in all do if (d.Position - d.was).Magnitude > 0 then moved += 1 end end
_G.LAYERS_UNDO()
for _, d in all do if (d.Position - d.was).Magnitude > 1e-9 then loose += 1 end end
print("MOVED", moved, "NOT UNDONE", loose)
'''
with tempfile.NamedTemporaryFile('w', suffix='.luau', delete=False) as f: f.write(stub + body + tail)
out = subprocess.run([luau, f.name], capture_output=True, text=True); print(out.stdout[-400:], out.stderr[-600:])
sys.exit(0 if f'moved={total} not found=0' in out.stdout and 'NOT UNDONE\t0' in out.stdout else 1)
