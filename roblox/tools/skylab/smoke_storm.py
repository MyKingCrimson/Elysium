"""Runs the whirlpool's real storm (WhirlStorm, LightningBolt, WeatherData, WindField) outside Roblox over the real sea and checks it.

    SEA=<folder with the sea's shared modules> python3 roblox/tools/skylab/smoke_storm.py            # the checks
    SEA=... python3 roblox/tools/skylab/smoke_storm.py cams.json out.json [t0] [level] [sun]             # what stands where, frame by frame

cams.json = [[x, y, z, yaw, pitch], ...] at 24 a second. out.json holds every streak, bolt, fleck and cloud the game's code placed.
"""
import json
import os
import re
import subprocess
import sys
import tempfile

from luau_run import module
from smoke_sky import MOCK

SEA = os.environ.get("SEA", os.path.join(os.path.dirname(__file__), "..", "..", "sea", "src", "shared"))
SEA_MODULES = ("SeaConfig", "SeaShoreData", "SeaBedData", "SeaField", "SeaWhirl", "Sea")

EXTRA = r"""
Vector3.one = v3(1, 1, 1)
local plainCFrame = CFrame.new
function CFrame.new(a, b, c) return plainCFrame(if b then v3(a, b, c) else a) end
CFrame.identity = CFrame.new(v3())
CF.__index = function(t, k) return if k == "Rotation" then cf(v3(), t.r, t.u, t.b) else nil end
CF.__add = function(a, v) return cf(a.Position + v, a.r, a.u, a.b) end
Random = { new = function(seed)
	local s = (seed or 7) * 7919 % 2147483647 + 1
	local r = {}
	function r:NextNumber(a, b) s = s * 48271 % 2147483647 a, b = a or 0, b or 1 return a + (b - a) * (s / 2147483647) end
	function r:NextInteger(a, b) return math.floor(self:NextNumber(a, b + 1)) end
	return r
end }
local clockNow, level = 1000, 3
workspace.GetServerTimeNow = function() return clockNow end
workspace.BulkMoveTo = function(_, parts, frames)
	assert(#parts == #frames, "parts and places differ")
	for i, p in parts do p.CFrame = frames[i] end
end
local bursts, emittersMade, preRender = {}, {}, {}
local all = {}
methods.Destroy = function(s)
	if s.dead then return end
	s.dead = true alive -= 1 all[s] = nil
	for i in table.clone(all) do if i.Parent == s then i:Destroy() end end
end
do -- a ParticleEmitter remembers what it threw
	local make = Instance.new
	Instance.new = function(class)
		local i = make(class)
		all[i] = true
		if class == "ParticleEmitter" then emittersMade[i] = 0 end
		return i
	end
	NumberRange = { new = function(a, b) return { Min = a, Max = b or a } end }
end
services.RunService.PreRender = { Connect = function(_, f)
	preRender[f] = true
	return { Disconnect = function() preRender[f] = nil end }
end }
local steps = {}
services.RunService.BindToRenderStep = function(_, name, _, f) steps[name] = f end
services.RunService.UnbindFromRenderStep = function(_, name) steps[name] = nil end
Lighting.ClockTime = 13
Lighting.GetMoonDirection = function(s) return -s:GetSunDirection() end
QualityService.GetLevel = function() return level end
local SeaClock = { now = function() return clockNow end }
WindField = nil
"""

DRIVE = r"""
SeaConfig.SunlessOurs = true
services.ReplicatedStorage.FindFirstChild = function(_, n) return if n == "SeaConfig" then SeaConfig else nil end
local flashes, thunder = {}, 0
local Sky = { softGlow = function() return true end, flash = function(s, d) table.insert(flashes, { t = clockNow, s = s, d = d }) end, cloudLook = function() return 1, Color3.new(0.55, 0.58, 0.62), 0 end }
local FX = { thunder = function() thunder += 1 end }
local W = SeaConfig.Whirls.upper
local folderOf = {}
local function look(x, y, z, yaw, pitch)
	yaw, pitch = yaw or 0, pitch or 0
	local at = v3(x, y, z)
	camera.CFrame = CFrame.lookAt(at, at + v3(-math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch)))
end
local slow, total, frames = 0, 0, 0
local function frame(dt)
	clockNow += dt
	WindField.update(32, 0.9, 20, 13, dt, camera.CFrame.Position.X, camera.CFrame.Position.Z)
	local t = os.clock()
	for _, f in steps do f(dt) end
	for f in preRender do f(dt) end
	t = os.clock() - t
	for e, owed in emittersMade do -- the engine's part: Rate flecks a second while it is on
		if e.dead then emittersMade[e] = nil continue end
		if e.Enabled then
			owed += e.Rate * dt
			while owed >= 1 do
				owed -= 1
				table.insert(bursts, { e = e, n = 1, at = e.Parent.WorldCFrame, t = clockNow, a = e.Acceleration, v = e.Speed })
			end
			emittersMade[e] = owed
		end
	end
	slow, total, frames = math.max(slow, t), total + t, frames + 1
end
"""

CHECKS = r"""
look(W.x + 5000, 30, W.z)
assert(WhirlStorm.start(Sky, FX), "the storm did not start")
local empty = alive
frame(1 / 60)
assert(alive == empty, "something is kept while the player is elsewhere")
assert(WeatherData.current().name == "Clear", "the storm reaches too far")
local far = WindField.vector(W.x + 5000, W.z)
look(W.x + 600, 10, W.z)
local w = WeatherData.current()
assert(w.name == "Storm" and w.Rain == 1 and w.to == "Storm" and w.alpha == 1, "no storm over the hole")
look(W.x + 2500, 30, W.z)
w = WeatherData.current()
assert(w.Rain > 0.1 and w.Rain < 0.9, "the storm has a hard edge")
-- the wind turns with the water, and never jumps
for turn = 0, 6, 0.5 do
	local x, z = W.x + math.cos(turn) * 600, W.z + math.sin(turn) * 600
	local v = WindField.vector(x, z)
	local sx, sz = SeaWhirl.current(W, x, z, clockNow)
	assert(v.X * sx + v.Z * sz > 0.9 * v.Magnitude * math.sqrt(sx * sx + sz * sz), "the wind goes against the water")
	assert(v.Magnitude > 30 and v.Magnitude < 100, "wind of " .. v.Magnitude)
end
local last
for r = 200, 3300, 5 do -- (the world's own gust fronts come through at the rim)
	local v = WindField.vector(W.x + r, W.z)
	assert(not last or (v - last).Magnitude < (if r < 1800 then 2 else 4), "the wind jumps at " .. r)
	last = v
end
local report = {}
for q = 0, 3 do
	level = q
	table.clear(bursts) table.clear(flashes) thunder = 0
	slow, total, frames = 0, 0, 0
	look(W.x + 600, 10, W.z)
	local before, jump = alive, 0
	for _ = 1, 90 do local was = alive frame(1 / 60) jump = math.max(jump, alive - was) end
	assert(jump <= 90, jump .. " instances made in one frame")
	slow, total, frames = 0, 0, 0
	local most, flecks = 0, 0
	for i = 1, 60 * 120 do
		local a = i / 60 / 31 * 2 * math.pi
		local x, z = W.x + math.cos(a) * 560, W.z + math.sin(a) * 560
		look(x, Sea.height(x, z, clockNow) + 45, z, -a, -0.1)
		frame(1 / 60)
		most = math.max(most, alive)
	end
	for _, b in bursts do
		flecks += b.n
		local p = b.at.Position
		assert((p - v3(W.x, p.Y, W.z)).Magnitude <= 1501, "torn water outside the hole")
	end
	assert(#flashes >= 8 and #flashes <= 18, #flashes .. " flashes in two minutes")
	for i = 3, #flashes do assert(flashes[i].t - flashes[i - 2].t > 1, "three flashes in a second") end
	assert(thunder == #flashes, "a flash without thunder")
	assert(#bursts > 60, "no torn water at level " .. q)
	table.insert(report, string.format("level %d: %d instances at most, %.2f ms a frame (slowest %.1f), %d flashes in 2 min, %.0f flecks alive", q, most - empty, total / frames * 1000, slow * 1000, #flashes, flecks / 120 * 2.15))
end
-- everybody sees the same strikes, at the same moment
for n = 1, 400 do
	local a, b = WhirlStorm.strike(n), WhirlStorm.strike(n)
	assert((a == nil) == (b == nil) and (not a or (a.at == b.at and a.seed == b.seed)), "strikes differ")
end
look(W.x + 5000, 30, W.z)
for _ = 1, 60 do frame(1 / 60) end
WhirlStorm.stop()
assert(WeatherData.current().name == "Clear" and WindField.localShare(W.x, W.z) == 0, "the storm stays after stop()")
assert(next(steps) == nil and next(preRender) == nil, "a loop runs on")
assert(alive - empty <= LightningBolt.CFG.PoolCap + 1, (alive - empty) .. " instances left behind")
print("ok\n" .. table.concat(report, "\n"))
"""

RECORD = r"""
clockNow, level = T0 - 5, LEVEL
if SUN then Lighting.GetSunDirection = function() return v3(math.cos(math.rad(SUN)), 0.5, math.sin(math.rad(SUN))).Unit end end
look(table.unpack(CAMS[1]))
WhirlStorm.start(Sky, FX)
for _ = 1, 120 do frame(1 / 24) end -- flecks are in the air when the film begins
table.clear(flashes)
local function n(v) return string.format("%.4g", v) end
local function place(p)
	local c = p.CFrame
	local s = p.Size
	return string.format("[%.2f,%.2f,%.2f,%s,%s,%s,%s,%s,%s,%s]", c.Position.X, c.Position.Y, c.Position.Z, n(c.b.X), n(c.b.Y), n(c.b.Z), n(s.X), n(s.Y), n(s.Z), n(p.Transparency or 0))
end
for f, c in CAMS do
	look(table.unpack(c))
	if f > 1 then frame(1 / 24) end
	local rain, bolt, cloud = {}, {}, {}
	for _, p in WhirlStorm._parts() do
		if p.CFrame.Position.Y > c[2] - 2500 then table.insert(rain, place(p)) end
	end
	for _, b in LightningBolt._live() do
		for _, p in b.parts do table.insert(bolt, place(p)) end
	end
	for _, k in WhirlStorm._cards() do
		table.insert(cloud, string.format("[%.1f,%.1f,%.1f,%.1f,%.1f,%s,%d]", k.part.CFrame.Position.X, k.part.CFrame.Position.Y, k.part.CFrame.Position.Z, k.part.Size.X, k.part.Size.Y, n(1 - k.image.ImageTransparency), k.which))
	end
	local wind = WindField.vector(c[1], c[3])
	local g, left = WhirlStorm._glow()
	local lit = "null"
	if g and g.image.ImageTransparency < 1 then
		local p = g.part.CFrame.Position
		lit = string.format("[%.1f,%.1f,%.1f,%.1f,%.1f,%s]", p.X, p.Y, p.Z, g.part.Size.X, g.part.Size.Y, n(1 - g.image.ImageTransparency))
	end
	print(string.format('{"glow":%s,"left":%s,"wind":[%s,%s],"rain":[%s],"bolt":[%s],"cloud":[%s]}', lit, n(left), n(wind.X), n(wind.Z), table.concat(rain, ","), table.concat(bolt, ","), table.concat(cloud, ",")))
end
local list = {}
for _, b in bursts do
	local p, d = b.at.Position, b.at.b
	table.insert(list, string.format("[%.3f,%d,%.1f,%.1f,%.1f,%s,%s,%s,%s,%s,%s,%s,%s]", b.t - T0, b.n, p.X, p.Y, p.Z, n(-d.X), n(-d.Y), n(-d.Z), n(b.v.Min), n(b.v.Max), n(b.a.X), n(b.a.Y), n(b.a.Z)))
end
print("[" .. table.concat(list, ",") .. "]")
list = {}
for _, b in flashes do table.insert(list, string.format("[%.3f,%s,%s]", b.t - T0, n(b.s), n(b.d))) end
print("[" .. table.concat(list, ",") .. "]")
"""


def bundle(tail):
    """The mock, the sea's modules, the storm's modules, then `tail`."""
    def fit(code):
        code = re.sub(r'\t(Sea\w*) = require\(ReplicatedStorage:WaitForChild\("\w+"\)\)', r"\t\1 = Outer.\1", code)
        code = re.sub(r'require\((?:ReplicatedStorage|here):WaitForChild\("(\w+)"\)\)', r"\1", code)
        return re.sub(r"require\(config\)", "SeaConfig", code)
    here = "".join(fit(module(n)) for n in ("ElysiumTheme", "WeatherData", "ObjectPool"))
    sea = []
    for n in SEA_MODULES:
        code = open(os.path.join(SEA, n + ".lua")).read().replace("--!strict", "").replace("--!native", "")
        code = re.sub(r"\nexport type", "\ntype", code)
        sea.append(f"local {n} = (function()\n{fit(code)}\nend)()\n")
    storm = "".join(fit(module(n, tail=t)) for n, t in (
        ("WindField", ""), ("LightningBolt", "LightningBolt._live = function() return live end"),
        ("WhirlStorm", "WhirlStorm._parts = function() return rainParts end WhirlStorm._cards = function() for i, c in cards do c.which = i end return cards end WhirlStorm._glow = function() return glow, glowLeft end")))
    # Theme.Sea comes from the sea's own patch of the theme
    theme = "ElysiumTheme.Sea = ElysiumTheme.Sea or { foam = Color3.fromHex('#E6EDEB') }\n"
    return MOCK + EXTRA + here + theme + "".join(sea) + "local Outer = { Sea = Sea, SeaWhirl = SeaWhirl, SeaClock = SeaClock }\n" + storm.replace("local WindField = (", "WindField = (", 1) + DRIVE + tail


def run(code):
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(code)
    r = subprocess.run([os.environ.get("LUAU", "luau"), "-O2", "--codegen", f.name], capture_output=True, text=True)
    if r.returncode or r.stderr:
        sys.exit((r.stderr or r.stdout)[-2500:])
    os.unlink(f.name)
    return r.stdout


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(run(bundle(CHECKS)))
        sys.exit()
    cams = json.load(open(sys.argv[1]))
    t0, level = (sys.argv[3:] + ["1000", "3"][len(sys.argv) - 3:])[:2]
    sun = sys.argv[5] if len(sys.argv) > 5 else "nil"
    head = "local CAMS = {%s}\nlocal T0, LEVEL, SUN = %s, %s, %s\n" % (",".join("{%s}" % ",".join("%.4f" % v for v in c[:5]) for c in cams), t0, level, sun)
    lines = [json.loads(x) for x in run(bundle(head + RECORD)).splitlines()]
    json.dump({"frames": lines[:-2], "torn": lines[-2], "flash": lines[-1]}, open(sys.argv[2], "w"))
    print(len(lines) - 2, "frames,", len(lines[-2]), "bursts, flashes", lines[-1])
