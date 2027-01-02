#!/usr/bin/env python3
"""Runs installers one after another against the scripts of a saved place, outside Studio, and says what each one does.

  python3 installers_dry.py --place game.rbxl --out /tmp/after first.lua second.lua ...
  python3 installers_dry.py --scripts <dir with _index.json> --out /tmp/after ...

Needs the `luau` program (--luau, or on the PATH). Scripts only: no meshes, no parts, no physics. An installer that wants
imported models reports them as missing here; that is expected. Every installer with MODE "check" runs as check, then as
install. DOUBLED: a line marked [Elysium...] that stands there more often than before. The result of each step stands in <out>/<n>_<name>/ (changed scripts only) and <out>/final/ (all scripts).
"""
import argparse, json, os, re, shutil, subprocess, sys, tempfile
from collections import Counter

MOCK = r'''
local function newSignal() return { Connect = function() return { Disconnect = function() end } end, Once = function() end, Wait = function() end } end
local M, meta = {}, {}
local SCRIPT = { Script = true, LocalScript = true, ModuleScript = true }
local function make(class, name, parent)
	local d = setmetatable({}, meta)
	rawset(d, "_", { class = class, name = name or class, kids = {}, attrs = {}, props = {} })
	if parent then d.Parent = parent end
	return d
end
local function drop(d)
	local p = d._.parent
	if p then local k = p._.kids local i = table.find(k, d) if i then table.remove(k, i) end end
	d._.parent = nil
end
function M:FindFirstChild(n, deep)
	for _, c in self._.kids do if c._.name == n then return c end end
	if deep then for _, c in self._.kids do local f = c:FindFirstChild(n, true) if f then return f end end end
	return nil
end
function M:WaitForChild(n) return self:FindFirstChild(n) or error(n .. " is not a child of " .. self:GetFullName(), 2) end
function M:FindFirstChildOfClass(n) for _, c in self._.kids do if c._.class == n then return c end end return nil end
function M:FindFirstChildWhichIsA(n) for _, c in self._.kids do if c:IsA(n) then return c end end return nil end
function M:GetChildren() return table.clone(self._.kids) end
function M:GetDescendants() local o = {} local function w(d) for _, c in d._.kids do table.insert(o, c) w(c) end end w(self) return o end
function M:IsA(n) local c = self._.class return n == c or n == "Instance" or (n == "LuaSourceContainer" and SCRIPT[c] == true) or (n == "BaseScript" and (c == "Script" or c == "LocalScript")) or (n == "BasePart" and (c == "Part" or c == "MeshPart")) end
function M:IsDescendantOf(o) local p = self._.parent while p do if p == o then return true end p = p._.parent end return false end
function M:GetFullName() local p = self._.parent if not p or p == game then return self._.name end return p:GetFullName() .. "." .. self._.name end
function M:Destroy() drop(self) end
function M:Remove() drop(self) end
function M:ClearAllChildren() for _, c in self:GetChildren() do drop(c) end end
function M:SetAttribute(k, v) self._.attrs[k] = v end
function M:GetAttribute(k) return self._.attrs[k] end
function M:GetAttributes() return table.clone(self._.attrs) end
function M:Clone()
	local d = make(self._.class, self._.name)
	d._.props, d._.attrs = table.clone(self._.props), table.clone(self._.attrs)
	for _, c in self._.kids do c:Clone().Parent = d end
	return d
end
function M:GetPropertyChangedSignal() return newSignal() end
function M:GetService(n) local s = self:FindFirstChild(n) if not s then s = make(n, n, self) end return s end
function M:UpdateSourceAsync(s, f) s.Source = f(s.Source) end
function M:GetTagged() return {} end
function M:GetEditorSource(s) return s.Source end
function M:TryBeginRecording() return "rec" end
function M:FinishRecording() end
function M:SetWaypoint() end
function M:IsRunning() return false end
function M:IsEdit() return true end
function M:IsStudio() return true end
function M:GetPartBoundsInBox() return {} end
function M:Raycast() return nil end
function M:ReplaceMaterial() end
function M:ExpandToGrid() return self end
meta.__index = function(d, k)
	local i = rawget(d, "_")
	if k == "Name" then return i.name elseif k == "ClassName" then return i.class elseif k == "Parent" then return i.parent end
	if M[k] then return M[k] end
	if i.props[k] ~= nil then return i.props[k] end
	local c = M.FindFirstChild(d, k)
	if c then return c end
	if k == "Source" and SCRIPT[i.class] then return "" end
	if k == "Changed" or k == "ChildAdded" then return newSignal() end
	if SCRIPT[i.class] or i.class == "Folder" or i.class == "DataModel" then error(("%s is not a member of %s"):format(tostring(k), d:GetFullName()), 2) end
	return nil
end
meta.__newindex = function(d, k, v)
	if k == "Parent" then drop(d) d._.parent = v if v then table.insert(v._.kids, d) end
	elseif k == "Name" then d._.name = v
	else
		if k == "Source" and #v > 199999 then TOOBIG[#TOOBIG + 1] = d._.name .. " " .. #v end
		d._.props[k] = v
	end
end
meta.__tostring = function(d) return d._.name end
TOOBIG = {}
game = make("DataModel", "Elysium Playtest 24dec.rbxl")
workspace = make("Workspace", "Workspace", game)
do -- an empty terrain that can be read, written and copied
	local T = make("Terrain", "Terrain", workspace)
	T.ReadVoxels = function() return {}, {} end T.WriteVoxels = function() end T.PasteRegion = function() end
	T.CopyRegion = function() return make("TerrainRegion", "TerrainRegion") end
end
Instance = { new = function(c, p) return make(c, c, p) end }
local function bag(name) return setmetatable({}, { __index = function(_, k) return setmetatable({ Name = k }, { __index = function(_, j) return { Name = j, EnumType = k } end }) end }) end
Enum = bag("Enum")
local V = {} V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) elseif k == "Unit" then local m = v.Magnitude return Vector3.new(v.X / m, v.Y / m, v.Z / m) end return V[k] end
V.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end V.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end if type(b) == "number" then return Vector3.new(a.X * b, a.Y * b, a.Z * b) end return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
V.__div = function(a, b) return Vector3.new(a.X / b, a.Y / b, a.Z / b) end V.__unm = function(a) return a * -1 end
Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end }
Vector3.zero, Vector3.one, Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = Vector3.new(), Vector3.new(1, 1, 1), Vector3.new(1), Vector3.new(0, 1), Vector3.new(0, 0, 1)
local function dummy() local d = {} return setmetatable(d, { __index = function(_, k) return dummy() end, __call = function() return dummy() end, __mul = function() return dummy() end, __add = function() return dummy() end, __sub = function() return dummy() end }) end
for _, n in { "CFrame", "Color3", "UDim2", "UDim", "Vector2", "NumberSequence", "ColorSequence", "NumberRange", "OverlapParams", "RaycastParams", "BrickColor", "Rect", "TweenInfo", "Random", "Font", "PhysicalProperties", "NumberSequenceKeypoint", "ColorSequenceKeypoint", "DateTime" } do getfenv()[n] = dummy() end
task = { wait = function() return 0 end, spawn = function(f, ...) f(...) end, defer = function(f, ...) f(...) end, delay = function() end }
wait = task.wait
warn = function(...) print("WARN", ...) end
typeof = function(v) return type(v) == "table" and rawget(v, "_") and "Instance" or type(v) end
Region3 = { new = function(a, b) return { a = a, b = b } end } Region3int16, Vector3int16 = Region3, Vector3
tick = os.clock
_G = {}
local plainRequire = require
'''

DRIVER = r'''
for _, n in { "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterPlayer", "StarterGui", "Lighting", "ReplicatedFirst", "StarterPack" } do game:GetService(n) end
for _, e in TREE do
	local at = game
	for i = 1, #e.p - 1 do
		local nx = at:FindFirstChild(e.p[i])
		if not nx then nx = make("Folder", e.p[i], at) end
		at = nx
	end
	local name = e.p[#e.p]
	local d = at:FindFirstChild(name)
	if d and e.s and d._.class == "Folder" and not d._.script then d._.class = e.c else d = make(e.c, name, at) end
	if e.s then d._.props.Source, d._.script = e.s, true end
end
local function photo()
	local o, n = {}, {}
	for _, d in game:GetDescendants() do
		if SCRIPT[d._.class] then
			local k = d:GetFullName()
			n[k] = (n[k] or 0) + 1
			o[n[k] > 1 and k .. "#" .. n[k] or k] = { s = d._.props.Source or "", c = d._.class }
		end
	end
	return o
end
local before = photo()
for _, s in STEPS do
	print("@@STEP " .. s.name)
	TOOBIG = {}
	local f, e = loadstring(s.source, s.name)
	if not f then print("@@FAIL does not compile: " .. tostring(e)) continue end
	setfenv(f, setmetatable({}, { __index = getfenv() }))
	local ok, err = xpcall(f, function(x) return tostring(x) .. "\n" .. debug.traceback() end)
	if not ok then print("@@FAIL " .. tostring(err)) elseif err ~= nil then print("    returned: " .. (string.gsub(tostring(err), "\n.*", ""))) end
	for _, b in TOOBIG do print("@@TOOBIG " .. b) end
	local after = photo()
	for k, v in after do
		if not before[k] then print(("@@NEW %s %s %d"):format(v.c, k, #v.s)) elseif before[k].s ~= v.s then print(("@@CHANGED %s %d %d"):format(k, #before[k].s, #v.s)) end
		if not before[k] or before[k].s ~= v.s then
			print("@@SRC " .. k) local hex = {} for i = 1, #v.s, 4096 do table.insert(hex, (v.s:sub(i, i + 4095):gsub(".", function(c) return ("%02x"):format(c:byte()) end):gsub("\n", "0a"))) end print(table.concat(hex)) print("@@END")
		end
	end
	for k in before do if not after[k] then print("@@GONE " .. k) end end
	before = after
end
'''

def q(s):
    n = 1
    while ']' + '=' * n + ']' in s or s.endswith(']' + '=' * n): n += 1
    return '[' + '=' * n + '[\n' + s + ']' + '=' * n + ']'

def main():
    a = argparse.ArgumentParser()
    a.add_argument('--place'); a.add_argument('--scripts'); a.add_argument('--out', required=True)
    a.add_argument('--luau', default=shutil.which('luau') or '/tmp/luau/luau'); a.add_argument('steps', nargs='+')
    o = a.parse_args()
    if not (o.place or o.scripts): a.error('give --place or --scripts')
    if o.place:
        o.scripts = tempfile.mkdtemp(prefix='scripts_')
        subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'place_scripts.py'), o.place, o.scripts], check=True)
    idx = json.load(open(os.path.join(o.scripts, '_index.json')))
    idx.sort(key=lambda e: e['path'].count('.'))
    parts = [MOCK, 'local TREE = {\n']
    for e in idx:
        src = open(os.path.join(o.scripts, e['file']), encoding='utf-8', errors='surrogateescape', newline='').read()
        parts.append('{ c = %s, p = { %s }, s = %s },\n' % (json.dumps(e['class']), ', '.join(q(x).replace('\n', '', 0) for x in e['path'].split('.')), q(src)))
    parts.append('}\nlocal STEPS = {\n')
    for s in o.steps:
        src = open(s, encoding='utf-8', errors='surrogateescape').read()
        name = os.path.basename(s).replace('.lua', '')
        if re.search(r'^local MODE = "check"', src, re.M):
            parts.append('{ name = %s, source = %s },\n' % (json.dumps(name + '.check'), q(src)))
            src = re.sub(r'^local MODE = "check"', 'local MODE = "install"', src, count=1, flags=re.M)
        parts.append('{ name = %s, source = %s },\n' % (json.dumps(name), q(src)))
    parts.append('}\n' + DRIVER)
    shutil.rmtree(o.out, ignore_errors=True); os.makedirs(o.out)
    run = os.path.join(o.out, '_run.luau')
    open(run, 'w', encoding='utf-8', errors='surrogateescape', newline='').write(''.join(parts))
    r = subprocess.run([o.luau, run], capture_output=True)
    text = r.stdout.decode('utf-8', 'replace').split('\n')
    def marks(b): return Counter(l.strip() for l in b.decode('utf-8', 'replace').split('\n') if '[Elysium' in l and len(l.strip()) > 25)
    first, low = {e['path']: e['file'] for e in idx}, {} # low: the fewest times a marked line stood in a script so far
    step, n, i, now, bad = None, 0, 0, {}, 0
    while i < len(text):
        l = text[i]
        if l.startswith('@@STEP '):
            n += 1; step = os.path.join(o.out, '%02d_%s' % (n, l[7:])); os.makedirs(step); print('\n== ' + l[7:])
        elif l.startswith('@@SRC '):
            b = bytes.fromhex(text[i + 1]); k = l[6:]; now[k] = b
            if k in first and 'Backup' not in k:
                m = marks(b); was = low.setdefault(k, marks(open(os.path.join(o.scripts, first[k]), 'rb').read()))
                for l2, c in m.items():
                    if c > 1 and c > was[l2]: print('  DOUBLED %s: %d times, was %d: %s' % (k, c, was[l2], l2[:90])); bad += 1
                    was[l2] = min(c, was[l2]) if l2 in was else c
            open(os.path.join(step, k.replace('/', '_').replace(' ', '_') + '.lua'), 'wb').write(b); i += 2
        elif l.startswith('@@'):
            if l.startswith('@@FAIL') or l.startswith('@@TOOBIG'): bad += 1
            print('  ' + l[2:])
        elif l.strip(): print('    ' + l[:260])
        i += 1
    if r.returncode or r.stderr: print(r.stderr.decode()[:3000]); bad += 1
    fin = os.path.join(o.out, 'final'); os.makedirs(fin)
    for e in idx: shutil.copy(os.path.join(o.scripts, e['file']), fin)
    for k, b in now.items():
        if 'Backup' not in k: open(os.path.join(fin, k.replace(' ', '_') + '.lua'), 'wb').write(b)
    sys.exit(1 if bad else 0)
main()
