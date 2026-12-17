"""Run FogService's blending logic outside Roblox (stubbed engine) and print the look per scenario.

Usage: python3 roblox/tools/test_fog_logic.py <path to the luau CLI>
The luau CLI comes from https://github.com/luau-lang/luau/releases (luau-ubuntu.zip).
"""
import pathlib, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
SHARED = ROOT / "roblox/src/shared"
HARNESS = r'''local t0 = 0
local _clk = function() t0 += 0.016 return t0 end
os = { clock = _clk }

local clock, attrs = 12, {}
local zonesTagged = {}
local function sig() return { Connect = function() return { Disconnect = function() end } end } end
local mistAmount = 0
Color3 = { new = function(r,g,b) local c = { R=r, G=g, B=b } function c:Lerp(o,t) return Color3.new(r+(o.R-r)*t, g+(o.G-g)*t, b+(o.B-b)*t) end return c end }
local mods = {}
useData = false
ZONEDATA = { IsA = function(_, c) return c == "ModuleScript" end }
local zoneRows = (function() @@ZONEDATA@@ end)()
mods.WorldTime = { state = function() return { clock = clock } end }
mods.ElysiumTheme = { Sky = { Fog = { Dawn = Color3.new(0.64,0.6,0.56), Day = Color3.new(0.77,0.74,0.7), Night = Color3.new(0.3,0.27,0.25) } } }
mods.QualityService = { GetLevel = function() return 3 end, OnChanged = function() return { Disconnect = function() end } end }
mods.GroundMist = { setAmount = function(a) mistAmount = a end, start = function() end, stop = function() end, setQuality = function() end, stats = function() return {} end }
local V3mt = {}
Vector3 = { new = function(x,y,z) return setmetatable({ X=x, Y=y, Z=z, Magnitude = math.sqrt(x*x+y*y+z*z) }, V3mt) end }
V3mt.__mul = function(a, k) return Vector3.new(a.X*k, a.Y*k, a.Z*k) end
V3mt.__sub = function(a, b) return Vector3.new(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
Enum = { PartType = { Ball = "Ball", Block = "Block" } }
local RS = { WaitForChild = function(_, n) return n end, GetAttribute = function(_, k) return attrs[k] end, FindFirstChild = function(_, n) if n == "FogZoneData" and useData then return ZONEDATA end return nil end }
workspace = { GetServerTimeNow = function() return 1000 end, CurrentCamera = { CFrame = { Position = Vector3.new(0,0,0) } } }
CFrame = { new = function(x,y,z) local c = { Position = Vector3.new(x,y,z) } setmetatable(c, { __mul = function(a, _) return a end }) function c:PointToObjectSpace(p) return p - self.Position end return c end, Angles = function() return {} end }
local services = {
	ReplicatedStorage = RS,
	Lighting = { FindFirstChildOfClass = function() return { StartDistance = 0 } end },
	CollectionService = { GetTagged = function() return zonesTagged end, GetInstanceAddedSignal = sig, GetInstanceRemovedSignal = sig },
}
game = { GetService = function(_, n) return services[n] end }
local realRequire = require
local WeatherData
require = function(n) if n == "WeatherData" then return WeatherData end if n == ZONEDATA then return zoneRows end return mods[n] end
WeatherData = (function() @@WEATHERDATA@@ end)()
local Fog = (function() @@FOGSERVICE@@ end)()
local function zone(look, size, shape, prio)
	local z = { Name = look, Size = Vector3.new(size,size,size), Shape = shape, attrs = { FogLook = look, Priority = prio } }
	z.CFrame = { Position = Vector3.new(0,0,0), PointToObjectSpace = function(_, p) return p end }
	function z:IsA(c) return c == "BasePart" or c == "Part" end
	function z:GetAttribute(k) return self.attrs[k] end
	return z
end
local function scen(name, w, h, boost, zs)
	clock = h
	attrs = { W_From = w, W_To = w, W_Start = 0, W_Len = 1, W_FogBoost = boost or 0, W_Wet = 0 }
	zonesTagged = zs or {}
	Fog.stop() Fog.start()
	local s
	for i = 1, 60 do s = Fog.atmosphere() end -- let zones ease in (about 1 s of calls)
	for i = 1, 400 do s = Fog.atmosphere() end
	print(string.format("%-34s D %.2f H %.2f Off %.2f Start %3d Tint %.2f Thick %.2f Mist %.2f", name, s.Density, s.Haze, s.Offset, s.StartDistance, s.Tint, s.Thick, mistAmount))
end
scen("Clear noon", "Clear", 12)
scen("Cloudy noon", "Cloudy", 12)
scen("Rain noon", "Rain", 12)
scen("Storm noon", "Storm", 12)
scen("Fog weather noon", "Fog", 12)
scen("Clear dawn 5:30, no rain", "Clear", 5.8)
scen("Clear dawn 5:30, after rain", "Clear", 5.8, 1)
scen("Storm dawn after rain", "Storm", 5.8, 1)
scen("Clear 9:00 after rain (lifted)", "Clear", 9, 1)
useData = true
local function at(name, x, y, z, w, h, boost)
	workspace.CurrentCamera.CFrame.Position = Vector3.new(x, y, z)
	scen(name, w, h, boost)
end
at("World: Vessina river, dawn", -6213, 100, 1651, "Clear", 5.8, 0)
at("World: Vessina river, noon", -6213, 100, 1651, "Clear", 12, 0)
at("World: Arrendell jungle, noon", 1555, 200, 6443, "Clear", 12, 0)
at("World: Kairos, outside the wall", 11954 - 1500, 150, 8022, "Clear", 12, 0)
at("World: Kairos, in the wall", 11954 - 1000, 150, 8022, "Clear", 12, 0)
at("World: Kairos, in the city", 11954, 150, 8022, "Clear", 12, 0)
at("World: northern peaks at 1,500", -1600, 1500, -11200, "Clear", 12, 0)
at("World: ash lands", 4480, 900, -10640, "Clear", 12, 0)
at("World: Hearthholm ravine floor, dawn", -1886, 214, 2723, "Clear", 5.8, 0)
at("World: Sunless Wastes", 6560, 300, 9760, "Clear", 12, 0)
at("World: pilot forest grove, noon", -4700, 240, 2250, "Clear", 12, 0)
at("World: pilot forest grove, dawn after rain", -4700, 240, 2250, "Clear", 5.8, 1)
useData = false
workspace.CurrentCamera.CFrame.Position = Vector3.new(0, 0, 0)
scen("Inside FogWall (Kairos ring)", "Clear", 12, 0, { zone("FogWall", 2000, "Ball", 0) })
scen("Inside Clear city in FogWall", "Clear", 12, 0, { zone("FogWall", 2000, "Ball", 0), zone("Clear", 600, "Ball", 1) })
-- a city gate's contribution (Kairos preset as CityGatesClient sends it): eases in, then out after nil
Fog.stop() Fog.start()
clock = 12
attrs = { W_From = "Clear", W_To = "Clear", W_Start = 0, W_Len = 1, W_FogBoost = 0, W_Wet = 0 }
zonesTagged = {}
Fog.setContribution("City", { Density = 0.34 * 0.6, Haze = 1.2 * 0.5, Offset = 0, Glare = 0, Color = Color3.new(70/255, 130/255, 108/255), Weight = 10 })
local s
for i = 1, 460 do s = Fog.atmosphere() end
print(string.format("%-34s D %.2f H %.2f Off %.2f Start %3d Tint %.2f", "City contribution in (Kairos)", s.Density, s.Haze, s.Offset, s.StartDistance, s.Tint))
Fog.setContribution("City", nil)
for i = 1, 460 do s = Fog.atmosphere() end
print(string.format("%-34s D %.2f H %.2f Off %.2f Start %3d Tint %.2f", "City contribution out", s.Density, s.Haze, s.Offset, s.StartDistance, s.Tint))
'''

code = HARNESS.replace("@@WEATHERDATA@@", (SHARED / "WeatherData.lua").read_text())
code = code.replace("@@ZONEDATA@@", (SHARED / "FogZoneData.lua").read_text().split("\n", 2)[2].replace("return {", "return {", 1))
code = code.replace("@@FOGSERVICE@@", (SHARED / "FogService.lua").read_text().replace("--!strict", ""))
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f:
    f.write(code)
sys.exit(subprocess.run([sys.argv[1], f.name]).returncode)
