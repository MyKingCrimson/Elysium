"""Runs the real SkySystem frame loop outside Roblox (mock instances, real sky modules) through a day and a
night at every quality level, and fails on any error. Prints the slowest frame's painting time.

    python3 roblox/tools/skylab/smoke_sky.py
"""
from luau_run import SRC, module, read
import os
import re
import subprocess
import sys
import tempfile

MOCK = r"""
local V3 = {}
local Vector3 = {}
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
Vector3.new = v3
local VM = {
	Dot = function(a, b) return a.X*b.X + a.Y*b.Y + a.Z*b.Z end,
	Cross = function(a, b) return v3(a.Y*b.Z - a.Z*b.Y, a.Z*b.X - a.X*b.Z, a.X*b.Y - a.Y*b.X) end,
	Lerp = function(a, b, t) return a + (b - a) * t end,
}
V3.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X^2 + t.Y^2 + t.Z^2) end
	if k == "Unit" then return t * (1 / t.Magnitude) end
	return VM[k]
end
V3.__add = function(a, b) return v3(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end
V3.__sub = function(a, b) return v3(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return v3(a.X*b, a.Y*b, a.Z*b) end
V3.__div = function(a, b) return v3(a.X/b, a.Y/b, a.Z/b) end
V3.__tostring = function(a) return a.X .. "," .. a.Y .. "," .. a.Z end
Vector3.zero, Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = v3(), v3(1), v3(0, 1), v3(0, 0, 1)

local Color3 = {}
local C3 = {}
C3.__index = { Lerp = function(a, b, t) return Color3.new(a.R+(b.R-a.R)*t, a.G+(b.G-a.G)*t, a.B+(b.B-a.B)*t) end }
C3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
function Color3.new(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3) end
function Color3.fromRGB(r, g, b) return Color3.new(r/255, g/255, b/255) end
function Color3.fromHex(h) h = string.gsub(h, "#", "") return Color3.fromRGB(tonumber(string.sub(h,1,2),16), tonumber(string.sub(h,3,4),16), tonumber(string.sub(h,5,6),16)) end

local realType = typeof
local function typeof(x)
	local m = getmetatable(x)
	return if m == C3 then "Color3" elseif m == V3 then "Vector3" else realType(x)
end

-- CFrame: position, right, up, back
local CF = {}
local CFrame = {}
local function cf(p, r, u, b) return setmetatable({ Position = p, r = r, u = u, b = b, LookVector = -b, RightVector = r, UpVector = u }, CF) end
CF.__mul = function(a, o)
	local function turn(v) return a.r * v.X + a.u * v.Y + a.b * v.Z end
	if getmetatable(o) == V3 then return a.Position + turn(o) end
	return cf(a.Position + turn(o.Position), turn(o.r), turn(o.u), turn(o.b))
end
function CFrame.new(at) return cf(at, Vector3.xAxis, Vector3.yAxis, Vector3.zAxis) end
function CFrame.lookAt(at, to)
	local b = (at - to).Unit
	local r = Vector3.yAxis:Cross(b).Unit
	return cf(at, r, b:Cross(r), b)
end
function CFrame.fromAxisAngle(axis, a)
	axis = axis.Unit
	local function rot(v) return v * math.cos(a) + axis:Cross(v) * math.sin(a) + axis * (axis:Dot(v) * (1 - math.cos(a))) end
	return cf(v3(), rot(Vector3.xAxis), rot(Vector3.yAxis), rot(Vector3.zAxis))
end
function CFrame.Angles(x, y, z) return CFrame.fromAxisAngle(Vector3.xAxis, x) * CFrame.fromAxisAngle(Vector3.yAxis, y) * CFrame.fromAxisAngle(Vector3.zAxis, z) end

local V2M = { __eq = function(a, b) return a.X == b.X and a.Y == b.Y end }
local Vector2 = { new = function(x, y) return setmetatable({ X = x, Y = y }, V2M) end }
Vector2.zero = Vector2.new(0, 0)
local function finite(...)
	for _, n in { ... } do assert(n == n, "NaN in a UDim2") end
	return { ... }
end
local UDim2 = { fromScale = finite, fromOffset = finite, new = finite }
local UDim = { new = finite }
local Any
Any = setmetatable({}, { __index = function() return Any end, __call = function() return Any end, __add = function() return Any end })
local Enum, Font, NumberSequence, ColorSequence, TweenInfo = Any, Any, Any, Any, Any
local NumberRange, NumberSequenceKeypoint, ColorSequenceKeypoint, Rect = Any, Any, Any, Any
local Content = { fromObject = function(o) return { object = o } end }
local RaycastParams = { new = function() return {} end }
math.randomseed(7) -- the same clouds in every run
local Random = { new = function()
	return {
		NextNumber = function(_, a, b) a, b = a or 0, b or 1 return a + (b - a) * math.random() end,
		NextInteger = function(_, a, b) return math.random(a, b) end,
		Shuffle = function(_, t) for i = #t, 2, -1 do local k = math.random(i) t[i], t[k] = t[k], t[i] end end,
	}
end }
local signal = { Connect = function() return { Disconnect = function() end } end }
local alive = 0
local IM = {}
local gradeEffect -- the last ColorCorrectionEffect made
local skyObject -- the last Sky made
local Instance = { new = function(class)
	alive += 1
	local made = setmetatable({ ClassName = class, _a = {} }, IM)
	if class == "ColorCorrectionEffect" then gradeEffect = made end
	if class == "Sky" then skyObject = made end
	return made
end }
local methods = {
	FindFirstChild = function() return nil end, FindFirstChildOfClass = function() return nil end,
	GetDescendants = function() return {} end, GetChildren = function() return {} end, IsA = function() return false end,
	GetAttribute = function(s, k) return s._a[k] end, SetAttribute = function(s, k, v) s._a[k] = v end,
	WaitForChild = function(s, n) return n end,
	Destroy = function(s) if not s.dead then s.dead = true alive -= 1 end end,
	GetPropertyChangedSignal = function() return signal end,
	Clone = function(s) local c = Instance.new(s.ClassName) for k, v in pairs(s) do if k ~= "_a" and k ~= "ClassName" then rawset(c, k, v) end end return c end,
}
IM.__index = function(_, k)
	if k == "ChildAdded" or k == "ChildRemoved" then return signal end
	return methods[k]
end
IM.__newindex = function(t, k, v)
	if (k == "ImageTransparency" or k == "BackgroundTransparency") and v ~= v then error("NaN " .. k) end
	rawset(t, k, v)
end

local Lighting = Instance.new("Lighting")
Lighting.ClockTime, Lighting.GeographicLatitude, Lighting.OutdoorAmbient = 12, 23, Color3.new(0.5, 0.5, 0.5)
Lighting.GetSunDirection = function(s)
	local h, l = math.rad((s.ClockTime - 12) * 15), math.rad(23)
	return v3(-math.sin(h), math.cos(h) * math.cos(l), math.cos(h) * math.sin(l))
end
local camera = { FieldOfView = 70, ViewportSize = Vector2.new(1280, 720), CFrame = nil }
function camera:WorldToViewportPoint(p)
	local d = p - self.CFrame.Position
	local z = d:Dot(self.CFrame.LookVector)
	local f = 360 / math.tan(math.rad(35))
	return v3(640 + d:Dot(self.CFrame.RightVector) / z * f, 360 - d:Dot(self.CFrame.UpVector) / z * f, z)
end
function camera:ViewportPointToRay(x, y)
	local f = 360 / math.tan(math.rad(35))
	return { Direction = (self.CFrame.LookVector * f + self.CFrame.RightVector * (x - 640) - self.CFrame.UpVector * (y - 360)).Unit }
end
local workspace = Instance.new("Workspace")
workspace.CurrentCamera, workspace.Terrain = camera, Instance.new("Terrain")
workspace.Raycast = function() return nil end
workspace.GetServerTimeNow = function() return 1000 end
workspace.BulkMoveTo = function() end
local stepped, cloudsStepped
local images = 0
local services = {
	Lighting = Lighting,
	ReplicatedStorage = Instance.new("ReplicatedStorage"),
	Players = { LocalPlayer = { WaitForChild = function() return Instance.new("PlayerGui") end } },
	RunService = { BindToRenderStep = function(_, name, _, f) if name == "ElysiumCloudCards" then cloudsStepped = f else stepped = f end end, UnbindFromRenderStep = function() end },
	AssetService = { CreateEditableImage = function(_, o)
		images += 1
		local e = { Size = o.Size }
		function e:WritePixelsBuffer(_, size, b) assert(size == self.Size and buffer.len(b) == size.X * size.Y * 4, "wrong picture size") end
		function e:Destroy() images -= 1 end
		return e
	end },
	ContentProvider = { PreloadAsync = function() end },
}
local game = { GetService = function(_, n) return services[n] or Any end }
local script = { Parent = { WaitForChild = function(_, n) return n end } }
local task = { spawn = function(f) local co = coroutine.create(f) assert(coroutine.resume(co)) end, wait = function() coroutine.yield() end, delay = function() end, defer = function() end }
local warned = {}
local function warn(m) table.insert(warned, m) end

local now = { clock = 12, phase = 4, season = 1, seasonProgress = 0.5, yearFraction = 0.1, moonLight = 1, cycle = 1 }
local WorldTime = { CFG = { DayStart = 6, DayEnd = 18, SeasonCycles = 4, Phases = 4 }, state = function() return now end }
local fog = { Thick = 0.1, Density = 0.3, Haze = 1, Offset = 0, StartDistance = 60, Color = Color3.new(0.7, 0.7, 0.7), Tint = 0.2 }
local WindField = { direction = function() return 1, 0 end, mean = function() return 9 end }
local QualityService = { GetLevel = function() return 3 end, OnChanged = function() return { Disconnect = function() end } end }
local FogService = { atmosphere = function() return fog end, hasStartDistance = function() return true end, setContribution = function() end }
local QualityService = { GetLevel = function() return 3 end, OnChanged = function() return { Disconnect = function() end } end }
"""

DRIVE = r"""
local mods = 0
SkySystem.start()
CloudCards.start(SkySystem)
local covered = { RedGiant = 0, BlueDwarf = 0, Moon = 0 }
local slow, frames, heavy = 0, 0, 0
local function frame(yaw, pitch)
	local a = math.rad(yaw)
	camera.CFrame = CFrame.lookAt(v3(-2910, 300, 1917), v3(-2910 + math.sin(a) * math.cos(pitch), 300 + math.sin(pitch), 1917 - math.cos(a) * math.cos(pitch)))
	local t = os.clock()
	stepped(1 / 60)
	cloudsStepped(1 / 60)
	for name, b in SkySystem._bodies do if b.inView and b.cover > 0.02 then covered[name] += 1 end end
	local took = os.clock() - t
	slow = math.max(slow, took)
	if took > 0.0045 then heavy += 1 end -- more than both painters' budgets plus the sky's own work
	frames += 1
end
for q = 0, 3 do
	SkySystem.setQuality(q)
	HorizonRing.setQuality(q)
	for hour = 0, 23 do
		now.clock, now.phase, now.moonLight = hour + 0.4, hour % 4 + 1, hour % 4 / 3
		Lighting:SetAttribute("SkyOverride", hour == 13)
		local d = SkySystem.directions()
		local at = if hour > 5 and hour < 18 then d.red else d.moon
		local yaw = math.deg(math.atan2(at.X, -at.Z))
		for _ = 1, 60 do frame(yaw, math.asin(math.clamp(at.Y, -0.3, 0.9))) end
	end
	for _ = 1, 400 do frame(0, 0.05) end
end
-- the shade: by day and dusk brighter and cooler where the sky is hidden, the night untouched (owner), never brighter than the open land, and nothing changes when it is off
Lighting:SetAttribute("SkyOverride", false)
local function shadeLight(hour, strength)
	now.clock, now.phase, now.moonLight = hour, 4, 1
	Lighting:SetAttribute("ShadeStrength", strength)
	for _ = 1, 3 do frame(0, 0.05) end
	return Lighting.Ambient, Lighting.OutdoorAmbient, gradeEffect.Contrast
end
for _, hour in { 0.5, 6.3, 12, 17.6, 22 } do
	local plain, plainOut, plainContrast = shadeLight(hour, 0)
	local night = hour < 5.2 or hour > 18.9
	for _, strength in { 1, 2 } do
		local amb, out, contrast = shadeLight(hour, strength)
		if night then
			assert(amb == plain and out == plainOut and contrast == plainContrast, "the night must not change at " .. hour)
			continue
		end
		assert(amb.G > plain.G and amb.B > plain.B, "shade not lighter at " .. hour)
		assert(amb.B - amb.R > plain.B - plain.R, "shade not cooler at " .. hour)
		assert(amb.R <= out.R + 1e-6 and amb.G <= out.G + 1e-6 and amb.B <= out.B + 1e-6, "ambient spills onto the open land")
		assert(contrast < plainContrast, "contrast not lowered")
		if strength == 1 then
			local function text(c) return string.format("%d %d %d", c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5) end
			print(string.format("shade at %4.1f: ambient %s, was %s; outdoor %s, was %s", hour, text(amb), text(plain), text(out), text(plainOut)))
		end
	end
end
Lighting:SetAttribute("ShadeStrength", nil)
-- a painted sunset: its warm side stands where the red sun is, the hills take its colour before the veil lifts, and the next sky drifts again
do
	local sky = skyObject
	local look = ElysiumTheme.Sky
	local was = look.MistSkies.ClearDusk
	local dusk = { Lf = "a", Bk = "b", Rt = "c", Ft = "d", Up = "e", Haze = Color3.new(0, 0, 1), HazeSun = Color3.new(1, 0.5, 0), HazeAway = Color3.new(0.2, 0.2, 1), Cloud = Color3.new(1, 1, 1), SunAt = 238 }
	look.MistSkies.ClearDusk = dusk
	Lighting:SetAttribute("MistSky", 1)
	for _, hour in { 17.4, 17.9 } do
		now.clock = hour
		for _ = 1, 900 do frame(0, 0.05) end
		local red = SkySystem.directions().red
		local painted = (math.deg(math.atan2(red.X, -red.Z)) - 90 + sky.SkyboxOrientation.Y) % 360
		assert(sky.SkyboxLf == "a", "the evening sky did not come at " .. hour)
		assert(math.abs(painted - 238) < 0.1, "the painted sunset is not under the red sun: " .. painted)
	end
	now.clock = 12
	for _ = 1, 900 do frame(0, 0.05) end
	assert(sky.SkyboxLf ~= "a", "the evening sky stayed until noon")
	-- a painted storm: its rain hangs to the right of the wind
	do
		local row, wind = look.MistSkies.ClearDay, WindField.direction
		row.RainAt = 290
		WindField.direction = function() return 0.6, -0.8 end
		frame(0, 0.05)
		local side = assert(SkySystem.rainSide(), "no side for the rain")
		assert(math.abs(side.X - 0.8) < 0.01 and math.abs(side.Z - 0.6) < 0.01, "the rain is not to the right of the wind")
		local painted = (math.deg(math.atan2(side.X, -side.Z)) - 90 + sky.SkyboxOrientation.Y) % 360
		assert(math.abs(painted - 290) < 0.1, "the painted rain is not at the rain side: " .. painted)
		row.RainAt, WindField.direction = nil, wind
		frame(0, 0.05)
		assert(SkySystem.rainSide() == nil, "rain without a storm")
	end
	look.MistSkies.ClearDusk = was
	-- at dawn: a card straight in front of a painted giant counts as over it, one in the open blue does not, and the giant hides the sun behind it
	now.clock = 7.5
	for _ = 1, 900 do frame(0, 0.05) end
	-- the dawn keeps its open place for the suns: the red one is not gone behind clouds for long
	local gone = 0
	for hour = 6.3, 7.95, 0.05 do
		now.clock = hour
		frame(0, 0.05)
		local d = SkySystem.directions().red
		if SkySystem._veil(d.X, d.Y, d.Z) > 0.6 then gone += 3 end
	end
	print("red sun behind the dawn's painted clouds for " .. gone .. " game minutes of 99")
	assert(gone <= 40, "the dawn hides its sun")
	now.clock = 7.5
	frame(0, 0.05)
	local dawnAt = look.MistSkies.ClearDawn.SunAt
	look.MistSkies.ClearDawn.SunAt = nil
	local north = math.deg(SkySystem._cfg.SkyDrift.North)
	local giant = NightClouds.Giants.MistClearDawn[1]
	local function toward(painted, high)
		local a = math.rad(painted - north - sky.SkyboxOrientation.Y)
		return Vector3.new(math.sin(a), high, -math.cos(a)) * 1200
	end
	assert(SkySystem.giantBehind(toward(giant[1], 0.4), 800, 400) > 0.9, "a cloud in front of a giant is not seen")
	assert(SkySystem.giantBehind(toward(giant[1] + 65, 0.4), 800, 400) < 0.3, "a cloud in the open blue counts as in front of a giant")
	assert(SkySystem.giantBehind(toward(giant[1], 1.2), 800, 400) == 0, "a cloud high over a giant counts as in front of it")
	local red = SkySystem.directions().red
	local time = workspace.GetServerTimeNow
	local function turnTo(painted)
		workspace.GetServerTimeNow = function() return (painted - north - math.deg(math.atan2(red.X, -red.Z))) % 360 * 60 / SkySystem._cfg.SkyDrift.DegreesPerMinute end
		frame(0, 0.05)
	end
	local function hidden() return SkySystem._veil(red.X, math.tan(math.rad(12)) * math.sqrt(red.X ^ 2 + red.Z ^ 2), red.Z) end
	turnTo(giant[1])
	assert(hidden() > 0.4, "a painted giant hides no sun: " .. hidden())
	turnTo(giant[1] + 60)
	assert(hidden() < 0.2, "open sky hides the sun: " .. hidden())
	workspace.GetServerTimeNow = time
	look.MistSkies.ClearDawn.SunAt = dawnAt
	Lighting:SetAttribute("MistSky", nil)
end
-- how far apart the two suns stand through the day
local gaps = {}
for h = 6.25, 17.75, 0.5 do
	now.clock = h
	local d = SkySystem.directions()
	table.insert(gaps, math.floor(math.deg(math.acos(d.red:Dot(d.blue))) * 10) / 10)
end
assert(HorizonRing.blocked(v3(0, -0.02, -1).Unit), "the far land should hide the sky just under level")
assert(not HorizonRing.blocked(v3(0, 0.5, -1).Unit), "open sky reads as blocked")
assert(images > 10, "pictures not painted")
CloudCards.stop()
SkySystem.stop()
assert(covered.RedGiant > 0 and covered.Moon > 0, "no cloud ever crossed a sun or the moon")
assert(images == 0, images .. " pictures left behind after stop()")
assert(#warned == 0, warned[1])
print(string.format("ok: %d frames (behind a cloud: red sun %d, blue sun %d, moon %d), slowest %.1f ms, %d over 4.5 ms; suns apart (degrees) %s", frames, covered.RedGiant, covered.BlueDwarf, covered.Moon, slow * 1000, heavy, table.concat(gaps, " ")))
"""


def sources(tails={}, more=()):
    parts = [module(n, tail=tails.get(n, "")) for n in ("ElysiumTheme", "WeatherData", "ConstellationData", "StarSky", "NightClouds", "HorizonData", "HorizonRing", "SkyPainter", "SkyOutline", "SkyDisc", "SkySystem", *more)]
    return re.sub(r'require\(ReplicatedStorage:WaitForChild\("(\w+)"\)\)', r"\1", "".join(parts))


def bundle():
    return MOCK + sources({"SkySystem": "Sky._bodies, Sky._cfg, Sky._veil = bodies, CFG, paintedVeil"}, ("CloudShapes", "CloudPaint", "CloudCards")) + DRIVE


if __name__ == "__main__":
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
        f.write(bundle())
    r = subprocess.run([os.environ.get("LUAU", "luau"), "-O2", f.name], capture_output=True, text=True)
    print((r.stdout + r.stderr)[-1500:])
    sys.exit(r.returncode)
