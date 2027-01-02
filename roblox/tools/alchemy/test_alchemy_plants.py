#!/usr/bin/env python3
"""Runs the plants' side of Alchemy (AlchemyData, AlchemyFlowers, AlchemyVFX, AlchemyClient) under the Luau command line tool:
how the plants of a site stand, near and far parts, rising and sinking, cleared grass, the effects.

    python3 roblox/tools/alchemy/test_alchemy_plants.py [path to luau]
"""
import pathlib, subprocess, sys, tempfile

R = pathlib.Path(__file__).resolve().parents[2]
STUBS = (R / "tools/grass/test_meadow.py").read_text().split('STUBS = r"""', 1)[1].split('"""', 1)[0]
MORE = r"""
F.__sub = function(a, v) return cf(a.p - v, a.x, a.y, a.z) end
F.__add = function(a, v) return cf(a.p + v, a.x, a.y, a.z) end
CFrame.lookAt = function(a, b) local z = (a - b).Unit local x = v3(0, 1, 0):Cross(z).Unit return cf(a, x, z:Cross(x), z) end
local function ev(self) return { Connect = function(_, fn) self.fn = fn return { Disconnect = function() end } end } end
M.GetAttributeChangedSignal = function(o, n) local e = {} o._.ev = o._.ev or {} o._.ev[n] = e return ev(e) end
function M.Emit() end
Players.PlayerRemoving = ev({})
local TweenService = { Create = function() return { Play = function() end } end }
services.TweenService = TweenService
services.RunService.RenderStepped = ev({})
local TweenInfo = { new = function() return {} end }
ColorSequence = { new = function(a) return a end } NumberSequenceKeypoint = { new = function(a, b) return { a, b } end }
NumberSequence = { new = function(a, b) return { a, b } end } NumberRange = { new = function(a, b) return { Min = a, Max = b or a } end }
Instance = { new = function(class)
	local o = inst(class) o._.many = true
	if class == "ProximityPrompt" then for _, n in { "PromptButtonHoldBegan", "PromptButtonHoldEnded", "Triggered" } do o._[n] = ev({}) end end
	return o
end }
do
	local hex = Color3.fromHex
	Color3.fromHex = function(h) return hex((h:gsub("#", ""))) end
	local clone, set = M.Clone, I.__newindex
	M.Clone = function(o) local c = clone(o) c._.many = true return c end
	I.__newindex = function(o, k, v)
		if k == "Parent" and o._.many then
			local old = o._.Parent
			if old then old._.children[o] = nil end
			if v then v._.children[o] = o end
			o._.Parent = v
			return
		end
		set(o, k, v)
	end
	M.BulkMoveTo = function(_, l, c) for i, p in ipairs(l) do p._.CFrame = c[i] end end
	M.Destroy = function(o) o.Parent = nil end
end
local loops = {}
task = { spawn = function(fn) local co = coroutine.create(fn) table.insert(loops, { co = co, at = 0 }) end, wait = function(s) coroutine.yield(s or 0) end, delay = function() end, defer = function(fn) fn() end }
function M.GetServerTimeNow() return clock end
"""
TESTS = r"""
local fails, checks = 0, 0
local function check(ok, what) checks += 1 if not ok then fails += 1 if fails < 20 then print("FAILED", what) end end end
local home = inst("Folder", "Alchemy", ReplicatedStorage)
for _, n in { "AlchemyData", "AlchemyFlowers", "AlchemyVFX" } do inst("ModuleScript", n, home) end
local remote = inst("RemoteFunction", "AlchemyRemote", home)
script = { Parent = home }
inst("ModuleScript", "CharacterLayers", ReplicatedStorage) loaders.CharacterLayers = function() return { get = function() end } end
inst("ModuleScript", "GrassSystem", ReplicatedStorage)
local cleared, clearId, most = {}, 0, 0
loaders.GrassSystem = function() return { clear = function(p, r, flat) clearId += 1 cleared[clearId] = { p = p, r = r, flat = flat } return clearId end, unclear = function(id) assert(cleared[id]) cleared[id] = nil end } end
local night = 0
inst("ModuleScript", "WorldTime", ReplicatedStorage) loaders.WorldTime = function() return { state = function() return { isDay = night == 0, fullMoon = true, seasonName = "x", seasonProgress = 0 } end, clock = function() return night == 1 and 0 or 12 end } end
local white = c3(1, 1, 1)
loaders.ElysiumTheme = function() return { Color = setmetatable({}, { __index = function(_, k) return c3(0.5, 0.6, 0.7) end }) } end
local A = require(home.AlchemyData)
local F_ = A.Flowers
-- the imported parts
local tpl = inst("Folder", "FlowerParts", home)
for _, id in F_.Order do for _, n in { "Stem", "Bloom", "Heart", "Far" } do local p = inst("MeshPart", id .. "_" .. n, tpl) p._.Transparency, p._.Material = 0, Enum.Material.Plaster end end
-- how the plants of a site stand
local close, wide, n = 0, 0, 0
for _, id in F_.Order do
	local f = F_[id]
	for seed = 1, 60 do
		local l = A.plantsOf({ f = id, n = if f.vfx == "Step" then 5 else 3 + seed % 3, seed = seed * 7 })
		for i, a in l do
			n += 1
			wide = math.max(wide, math.sqrt(a.dx ^ 2 + a.dz ^ 2))
			for j = 1, i - 1 do
				local b = l[j]
				local d = math.sqrt((a.dx - b.dx) ^ 2 + (a.dz - b.dz) ^ 2)
				if f.vfx == "Step" then
					if j == i - 1 then check(d > 2 and d < 2.45, "prints stand 2 to 2.4 studs apart: " .. d) end
				elseif d < 0.72 * f.reach * (a.scale + b.scale) then close += 1 end
			end
		end
	end
end
print("plants", n, "too close", close, "farthest from the middle", wide)
check(close < n * 0.01 and wide <= 4.8, "room between them, inside reach of the hand")
-- the client
local rows, seq = {}, 0
local function site(id, x, z, k) seq += 1 table.insert(rows, { "s" .. seq, id, x, groundY(x, z), z, k or 4, seq * 31, false }) return "s" .. seq end
for i, id in F_.Order do site(id, 60 + i * 3, 12 + (i % 5) * 9, if id == "HorsemansStep" then 5 elseif F_[id].rare then 2 else 4) end
M.InvokeServer = function(_, what, list)
	if what ~= "Cells" then return false end
	local out = {} for i, k in list do out[k] = { rows = if k == "0:0" then rows else {} } end return out
end
root.Name = "HumanoidRootPart"
me._.attributes.AlchemyUnstillUntil = 1e9
loaders.AlchemyClient = CLIENT
local function at(x) root._.CFrame = CFrame.new(x, 8, 30) workspace.CurrentCamera.CFrame = CFrame.new(x, 12, 30) end
at(-400)
require(inst("LocalScript", "AlchemyClient"))
local plants = nil
for _, c in workspace:GetChildren() do if c.Name == "AlchemyFlowers" then plants = c end end
local was, jump, both = {}, 0, 0
local watch = false
local function tick(dt)
	clock += dt
	for _, l in loops do if clock >= l.at and coroutine.status(l.co) ~= "dead" then local ok, s = coroutine.resume(l.co) if not ok then error(s) end l.at = clock + (s or 0) end end
	for fn in beats do fn(dt) end
	local now = {}
	local kinds = {}
	for _, p in plants:GetChildren() do
		if p:IsA("MeshPart") then
			now[p] = p.Position
			local o = was[p]
			if watch and o and math.abs(o.X - p.Position.X) < 0.01 then jump = math.max(jump, math.abs(o.Y - p.Position.Y)) end
		end
	end
	if watch then -- what comes new comes from below, or takes the place of its other version
		local a, b = 0, 0
		for p in now do if not was[p] then a += 1 end end
	end
	was = now
	local c = 0 for _ in cleared do c += 1 end
	most = math.max(most, c)
end
local function go(s, v) for _ = 1, s * 60 do if v then at(root.Position.X + v / 60) end tick(1 / 60) end end
local function count() local near, far, low, fx = 0, 0, 0, 0 for _, p in plants:GetChildren() do if p:IsA("MeshPart") then if p.Name == "Far" then far += 1 else near += 1 end if p.Position.Y < groundY(p.Position.X, p.Position.Z) - 0.6 then low += 1 end elseif p.Name ~= "PickPrompt" then fx += 1 end end return near, far, low, fx end
go(3)
local near, far = count()
check(near + far == 0, "nothing stands beyond sight")
watch = true
go(5.6, 55) go(1)
near, far = count()
print("150 studs off: near", near, "far", far)
check(far > 10 and near == 0, "far parts only, seen from afar")
go(4.6, 40) go(1)
near, far = count()
local low
near, far, low, _ = count()
local _, _, _, fx = count()
print("close: near", near, "far", far, "below ground", low, "effect parts", fx, "clearings", most)
check(near > 120 and near % 3 == 0 and low == 0, "near parts, all up")
check(fx > 20, "the rare ones have their effects")
check(jump < 0.25, "they rise, never jump: " .. jump)
for _, c in cleared do check(c.r >= 1 and c.r <= 3.2, "a clearing of its plant's size: " .. c.r) end
local flat = 0 for _, c in cleared do if c.flat then flat += 1 end end
check(flat >= 5 + 4 * 4, "flat round what is low: " .. flat)
night = 1 go(3)
local n2 = count()
check(n2 > near, `the night flowers come up at night: {near}, {n2}`)
night = 0 go(3)
check(count() == near, "and sink again at dawn: " .. count())
go(8, 60) go(2)
near, far = count()
local left = 0 for _ in cleared do left += 1 end
print("gone by: near", near, "far", far, "clearings left", left, "most at once", most)
check(near + far == 0 and left == 0, "nothing stays behind")
print(`{checks} checks, {fails} failed`)
if fails > 0 then error("failed") end
"""
luau = sys.argv[1] if len(sys.argv) > 1 else "luau"
out = [STUBS, MORE]
for name in ["AlchemyData", "AlchemyFlowers", "AlchemyVFX"]:
    out.append(f"loaders.{name} = function()\n{(R / 'alchemy' / (name + '.lua')).read_text()}\nend\n")
client = (R / "alchemy/AlchemyClient.client.lua").read_text()
out.append(f"local CLIENT = function()\n{client}\nreturn true\nend\n")
with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as f:
    f.write("\n".join(out) + "\ndo\n" + TESTS + "\nend\n")
r = subprocess.run([luau, f.name], capture_output=True, text=True)
print(r.stdout + r.stderr)
sys.exit(r.returncode)
