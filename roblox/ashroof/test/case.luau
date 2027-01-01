-- The roof of ash against the engine's stand-in (roblox/oilfire/test/stand_in.luau).
local checks = 0
local function ok(v, what) checks += 1 assert(v, what) end
local function near(a, b, what) ok(math.abs(a - b) < 1e-6, `{what}: {a} is not {b}`) end
vec.__unm = function(a) return V(-a.X, -a.Y, -a.Z) end
vec.__div = function(a, b) return V(a.X / b, a.Y / b, a.Z / b) end
local colour = {}
colour.__index = colour
function colour.Lerp(a, b, k) return setmetatable({ R = a.R + (b.R - a.R) * k, G = a.G + (b.G - a.G) * k, B = a.B + (b.B - a.B) * k }, colour) end
Color3 = { new = function(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, colour) end }
frame.__add = function(a, v) return CFrame.new(a.Position + v) end
CFrame.lookAlong = function(at, look) local f = CFrame.new(at) f.look = look return f end
Enum = setmetatable({ RenderPriority = { Camera = { Value = 200 } } }, { __index = function(_, k) return any[k] end })
Random = { new = function() return { NextNumber = function(_, a, b) return (a + b) / 2 end } end }
NumberSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
local Lighting = named("Lighting", "Light")
services.Lighting = Lighting
local bound
rawset(RunService, "BindToRenderStep", function(_, _, order, f) bound = f ok(order > 207, "after the towns' light") end)
rawset(RunService, "UnbindFromRenderStep", function() bound = nil end)
local moves = 0
rawset(workspace, "BulkMoveTo", function(_, parts, at) moves += 1 ok(#parts == #at, "parts and places") for i, p in parts do p.CFrame = at[i] end end)
local camera = named("Camera", "Cam", workspace)
workspace.CurrentCamera = camera
local function smoothstep(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local S = { x = 9560, z = 960, inner = 4700, outer = 5500, rim = 6900 }
local SeaConfig = { Sunless = S, Dark = { On = false, From = 0.45, Full = 0.9 } }
local Sea = { height = 0 }
local Under = {}
function Sea.at(y) return if y > -1500 then Sea else Under end
function Sea.place(x, z) return { weights = { 0, 1 - smoothstep((math.sqrt((x - S.x) ^ 2 + (z - S.z) ^ 2) - S.inner) / (S.outer - S.inner)) } } end
module(ReplicatedStorage, "Sea", function() return Sea end)
module(ReplicatedStorage, "SeaConfig", function() return SeaConfig end)
module(ReplicatedStorage, "SeaField", function() return { Index = { sunless = 2 } } end)
local level = 3
module(ReplicatedStorage, "QualityService", function() return { GetLevel = function() return level end, OnChanged = function() return { Disconnect = function() end } end } end)
module(ReplicatedStorage, "ElysiumTheme", function() return { AshRoof = { wall = Color3.new(), billow = { Color3.new(0.1, 0.1, 0.1), Color3.new(0.2, 0.2, 0.2) }, left = Color3.new(0.03, 0.04, 0.055) }, Sky = { CloudCards = { Images = { "a", "b" } } } } end)
local AshRoof, View = require(ReplicatedStorage.AshRoof), require(ReplicatedStorage.AshRoofView)
local air = named("Atmosphere", "Air", Lighting)

local function paint() -- the sky's own step
	Lighting.Brightness, Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = 3, Color3.new(0.4, 0.4, 0.4), Color3.new(0.5, 0.5, 0.5), Color3.new(1, 1, 1)
	Lighting.ExposureCompensation, Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.2, 0.3, 0.5
	air.Color, air.Decay, air.Glare, air.Haze, air.Density = Color3.new(0.8, 0.8, 0.8), Color3.new(0.5, 0.5, 0.5), 1, 2, 0.35
	AshRoof.written = true
end
local function at(r, y, painted) -- east of the middle
	camera.CFrame = CFrame.new(S.x + r, y or 20, S.z)
	if painted ~= false then paint() end
	bound(0.11)
	return AshRoof.sky, AshRoof.light
end

View.start()
ok(SeaConfig.Dark.On, "black water comes with the black sky")
at(5600)
near(AshRoof.sky, 0, "open sky outside") near(Lighting.Brightness, 3, "daylight outside")
ok(View.stats().wall and not View.stats().dome, "outside: the wall, no dome")
ok(AshRoof.behindWall(camera.CFrame.Position, V(-1, 0.02, 0)), "a low sun stands behind the wall")
ok(not AshRoof.behindWall(camera.CFrame.Position, V(-1, 1, 0)), "a high one does not")
ok(not AshRoof.behindWall(camera.CFrame.Position, V(1, 0.02, 0)), "nor one over the land")
ok(S.outer - AshRoof.Config.Wall.Inside + 120 + 24 < 4876, "the sky is closed before a ship meets the ash")
-- the way in: both only ever rise, sky first, no jump at 30 studs a second
local lastSky, lastLight, biggest = 0, 0, 0
for r = 5600, 4600, -0.5 do
	local s, l = at(r)
	ok(s >= lastSky - 1e-9 and l >= lastLight - 1e-9 and s >= l - 1e-9, "one way in")
	biggest = math.max(biggest, s - lastSky, l - lastLight)
	lastSky, lastLight = s, l
end
ok(biggest < 0.006, `no jump: {biggest}`)
near(lastSky, 1, "closed") near(lastLight, 1, "black")
near(Lighting.Brightness, 0, "no sun") near(Lighting.Ambient.R, 0.03, "hardly anything left") near(air.Color.R, 0, "black air") near(air.Density, 0.22, "thin air")
ok(View.stats().dome and not View.stats().wall, "inside: the dome, no wall")
ok(AshRoof.closed() and AshRoof.left() == 0 and AshRoof.dark(Color3.new(1, 1, 1)).R == 0, "clouds and land gone")
-- a minute in which the sky does not write (a cave has the light): nothing sinks
Lighting.Brightness = 2
for _ = 1, 60 do at(1000, 20, false) end
near(Lighting.Brightness, 2, "only darkened after the sky wrote")
-- lying still costs no moves
local was = moves
for _ = 1, 30 do at(1000) end
ok(moves <= was + 1, "a dome that lies still is left alone")
-- the sea under the ground is not under this roof
at(0, -2990) near(AshRoof.sky, 0, "not below") ok(not View.stats().dome and not View.stats().wall, "nothing drawn below")
-- and out again
at(0) at(6000) near(AshRoof.sky, 0, "open again") near(Lighting.Brightness, 3, "the day is back") near(air.Density, 0.35, "the air too") ok(not View.stats().dome, "dome gone")
-- the test switch
Lighting:SetAttribute("AshRoof", 1) at(20000) near(AshRoof.sky, 1, "switch on") Lighting:SetAttribute("AshRoof", 0) at(0) near(AshRoof.sky, 0, "switch off") ok(AshRoof.wall == nil, "no wall when switched off") Lighting:SetAttribute("AshRoof", nil)
local t0 = os.clock()
for i = 1, 2000 do at(4600 + i % 600) end
print(string.format("crossing, all pieces moved: %.3f ms a frame", (os.clock() - t0) / 2))
t0 = os.clock()
for i = 1, 20000 do camera.CFrame = CFrame.new(S.x, 20, S.z + i * 0.5) AshRoof.written = true bound(1 / 60) end
print(string.format("sailing inside: %.4f ms a frame; %d parts", (os.clock() - t0) / 20, View.stats().parts))
View.stop()
ok(SeaConfig.Dark.On == false and AshRoof.sky == 0 and bound == nil and workspace:FindFirstChild("ClientAshRoof") == nil, "all taken back")
print(checks .. " checks, 0 failed")
