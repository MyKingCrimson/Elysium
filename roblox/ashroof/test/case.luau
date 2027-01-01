-- The roof of ash against the engine's stand-in (roblox/oilfire/test/stand_in.luau).
local checks = 0
local function ok(v, what) checks += 1 assert(v, what) end
local function near(a, b, what) ok(math.abs(a - b) < 1e-6, `{what}: {a} is not {b}`) end
vec.__unm = function(a) return V(-a.X, -a.Y, -a.Z) end
vec.__div = function(a, b) return V(a.X / b, a.Y / b, a.Z / b) end
local born = {}
local make = Instance.new
Instance.new = function(kind, parent) local o = make(kind, parent) table.insert(born, o) return o end
function class:GetChildren() local out = {} for _, o in born do if o.__props.Parent == self then table.insert(out, o) end end return out end
function class:FindFirstChild(n, deep) for _, o in self:GetChildren() do if o.__props.Name == n then return o end end
	if deep then for _, o in self:GetChildren() do local f = o:FindFirstChild(n, true) if f then return f end end end return self.__children[n] end
vec.Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
vec.Cross = function(a, b) return V(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
local plainIndex = vec.__index
vec.__index = function(v, k) return if k == "Dot" or k == "Cross" then vec[k] else plainIndex(v, k) end
Vector3.zero = V()
ColorSequence = { new = function(c) return c end }
local colour = {}
colour.__index = colour
function colour.Lerp(a, b, k) return setmetatable({ R = a.R + (b.R - a.R) * k, G = a.G + (b.G - a.G) * k, B = a.B + (b.B - a.B) * k }, colour) end
Color3 = { new = function(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, colour) end }
frame.__add = function(a, v) return CFrame.new(a.Position + v) end
frame.__index = function(f, k) return if k == "LookVector" then V(0, 0, -1) else nil end
CFrame.lookAlong = function(at, look) local f = CFrame.new(at) f.look = look return f end
Enum = setmetatable({ RenderPriority = { Camera = { Value = 200 } } }, { __index = function(_, k) return any[k] end })
local fixed = true
Random = { new = function() local roll = 0 return { NextNumber = function(_, a, b) if fixed then return (a + b) / 2 end roll = (roll * 16807 + 11) % 2147483647 local u = roll / 2147483647 return if a then a + (b - a) * u else u end, NextInteger = function(_, a) return a end } end }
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
local Sea = {}
function Sea.height(x, z, t) return 2 * math.sin(z / 9 + t) end
function Sea.level() return 0 end
local Under = {}
function Sea.at(y) return if y > -1500 then Sea else Under end
function Sea.place(x, z) return { weights = { 0, 1 - smoothstep((math.sqrt((x - S.x) ^ 2 + (z - S.z) ^ 2) - S.inner) / (S.outer - S.inner)) } } end
module(ReplicatedStorage, "Sea", function() return Sea end)
module(ReplicatedStorage, "SeaConfig", function() return SeaConfig end)
module(ReplicatedStorage, "SeaField", function() return { Index = { sunless = 2 } } end)
local level = 3
module(ReplicatedStorage, "QualityService", function() return { GetLevel = function() return level end, OnChanged = function() return { Disconnect = function() end } end } end)
module(ReplicatedStorage, "ElysiumTheme", function() return { AshRoof = { wall = Color3.new(), billow = { Color3.new(0.1, 0.1, 0.1), Color3.new(0.2, 0.2, 0.2) }, left = Color3.new(0.03, 0.04, 0.055), hang = Color3.new(0.3, 0.3, 0.3), flake = Color3.new(0.5, 0.5, 0.5), glint = Color3.new(1, 0.5, 0.2), stain = Color3.new(0.36, 0.33, 0.31), stainNight = Color3.new(0.2, 0.2, 0.3), stainNightFoot = Color3.new(0.1, 0.1, 0.2) }, Sky = { CloudCards = { Images = { "a", "b" } } } } end)
module(ReplicatedStorage, "SeaClock", function() return { now = function() return NOW end } end)
module(ReplicatedStorage, "WindField", function() return { vector = function() return V(3, 0, 0) end } end)
local images = 0
function AssetService:CreateEditableImage() images += 1 return { WritePixelsBuffer = function(_, _, size, b) ok(buffer.len(b) == size.X * size.Y * 4, "a whole picture") end, Destroy = function() images -= 1 end } end
Content = { fromObject = function(o) return o end }
ColorSequenceKeypoint = { new = function(t, c) return { Time = t, Value = c } end }
local told
local hills = false
module(ReplicatedStorage, "HorizonRing", function() return { blocked = function() return hills end } end)
local scripts = named("Folder", "PlayerScripts", named("Player", "LocalPlayer", Players))
module(scripts, "SeaRender", function() return { lanterns = function(_, list) told = list end } end)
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
at(6200)
near(AshRoof.sky, 0, "open sky outside") near(Lighting.Brightness, 3, "daylight outside")
ok(View.stats().wall and not View.stats().dome, "outside: the wall, no dome")
ok(AshRoof.behindWall(camera.CFrame.Position, V(-1, 0.02, 0)), "a low sun stands behind the wall")
at(5800)
local dusk = Lighting.Brightness
ok(dusk < 3 and dusk > 1 and not AshRoof.closed(), "the day sinks before the edge, the sun still shows")
at(5060)
ok(Lighting.Brightness < dusk / 2, "the crossing is darker than the way there")
ok(AshRoof.grey() > 0.95 and AshRoof.light < 0.5, "the sea is grey before it is black")
at(5600)
ok(not AshRoof.behindWall(camera.CFrame.Position, V(-1, 1, 0)), "a high one does not")
ok(not AshRoof.behindWall(camera.CFrame.Position, V(1, 0.02, 0)), "nor one over the land")
ok(S.outer - AshRoof.Config.Wall.Inside + 120 + 24 < 4876, "the sky is closed before a ship meets the ash")
-- the way in: both only ever rise, sky first, no jump at 30 studs a second
local lastSky, lastLight, biggest, lastDay = 0, 0, 0, 4
for r = 6200, 4600, -0.5 do
	local s, l = at(r)
	ok(Lighting.Brightness <= lastDay + 1e-9, "never lighter again")
	lastDay = Lighting.Brightness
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
at(0, -2990) near(AshRoof.sky, 0, "not below") ok(not View.stats().stain.up, "no great cloud below") ok(not View.stats().dome and not View.stats().wall, "nothing drawn below")
-- and out again
at(0) at(6200) near(AshRoof.sky, 0, "open again") near(Lighting.Brightness, 3, "the day is back") near(air.Density, 0.35, "the air too") ok(not View.stats().dome, "dome gone")
local t0
-- the bank from Siren's End (1,400 to 2,050 studs off): low, and switched off at will
local function bank() for _, p in workspace:FindFirstChild("ClientAshRoof"):GetChildren() do if p.Name == "AshWall" then return p end end end
at(6727) ok(bank() ~= nil, "the bank is seen from Siren's End")
local b for _, p in workspace:FindFirstChild("ClientAshRoof"):GetChildren() do if p.Name == "AshBillow" then b = p end end
local low = b.CFrame.Position.Y
at(5400) ok(b.CFrame.Position.Y > low * 2.5, "and rises as one comes nearer")
Lighting:SetAttribute("AshBank", false) at(6727) ok(bank() == nil, "switched off from afar") at(5500) ok(bank() ~= nil, "near by it still stands") Lighting:SetAttribute("AshBank", nil)
-- close by: flakes before the edge, glints only in the dark, at a lantern, off the hull, and none left behind
local near_ = function() return View.stats().near end
at(6200) at(6200) ok(near_().flakes <= 0, "no ash in the open") at(5300) ok(near_().flakes > 0 and near_().glints == 0, "ash falls before the dark")
local ships = named("Folder", "ClientShips", workspace)
local ship = named("Model", "ship", ships)
local lantern = named("Attachment", "Lantern", ship)
local lampLight = named("PointLight", "PointLight", lantern)
lampLight.Enabled = true
function class:IsA(k) return self.ClassName == k end
function class:GetDescendants() local out = {} for _, o in self:GetChildren() do table.insert(out, o) for _, d in o:GetDescendants() do table.insert(out, d) end end return out end
function class:GetPivot() return CFrame.new(self.Spot) end
ship.Spot = V(S.x + 30, 0, S.z)
local prow = named("Attachment", "Lantern", ship)
named("PointLight", "PointLight", prow).Enabled = true
prow.WorldPosition = V(S.x + 30, 18, S.z - 120)
lantern.WorldPosition = V(S.x + 30, 18, S.z - 20)
fixed = false
local most, sum = 0, 0
for lv = 0, 3 do
	level = lv
	View.stop() View.start()
	most = 0
	for _ = 1, 200 do NOW += 1 / 30 at(0, 30) most = math.max(most, near_().glints) end
	ok(most <= AshRoof.Config.Glint.Count[lv + 1] and most >= 3, `glints at level {lv}: {most}`)
	ok(near_().flakes == AshRoof.Config.Fall.Rate[lv + 1], "flakes by level")
end
for _, f in workspace:FindFirstChild("ClientAshRoof"):GetChildren() do if f.Name == "Near" then for _, p in f:GetChildren() do if p.Name == "LanternGlint" and p.Transparency < 1 then
	sum += 1
	ok(math.min((p.CFrame.Position - lantern.WorldPosition).Magnitude, (p.CFrame.Position - prow.WorldPosition).Magnitude) < 62, "close to the lantern")
	ok(math.abs(p.CFrame.Position.Y - Sea.height(p.CFrame.Position.X, p.CFrame.Position.Z, NOW)) < 0.6, "on the water")
end end end end
ok(sum > 0, "some were looked at")
ok(near_().lanterns == 2, "both lanterns of a ship are found")
ok(told and #told == 2 and told[1].y == 18, "the sea is told of them")
local prowLight = prow:FindFirstChildOfClass("PointLight")
prowLight.Enabled = false
lampLight.Enabled = false
ship.Material = Enum.Material.Neon
for _ = 1, 80 do NOW += 1 / 30 at(0, 30) end
ok(near_().glints > 0, "lowest quality: the glass glows, the glints stay")
ship.Material = nil
for _ = 1, 80 do NOW += 1 / 30 at(0, 30) end
ok(near_().glints == 0, "a lantern put out takes its glints along")
lampLight.Enabled = true
t0 = os.clock()
for _ = 1, 3000 do NOW += 1 / 60 AshRoof.written = true bound(1 / 60) end
print(string.format("inside beside a lantern, level 3: %.3f ms a frame", (os.clock() - t0) / 3))
at(6200) at(6200)
ok(near_().glints == 0 and near_().flakes == 0, "nothing left outside") ok(told == nil, "and the sea forgets them")
-- the great cloud from the places of the map: true direction, never smaller on the way there, no jump
local Stain = require(ReplicatedStorage.AshStain)
local function pieces() local out = {} for _, f in workspace:FindFirstChild("ClientAshRoof"):GetChildren() do if f.Name == "AshStain" then for _, p in f:GetChildren() do if p.Name == "AshStain" then table.insert(out, p) end end end end return out end
local function look(x, y, z) -- where its middle and its top stand, as angles
	camera.CFrame = CFrame.new(x, y, z) paint() for _ = 1, 3 do bound(0.11) end
	local list, from, to = pieces(), nil, nil
	ok(#list == 6, `seen from {x}, {z}: {#list}`)
	local a, b = list[1], list[2]
	local m = a.CFrame.Position + (b.CFrame.Position - a.CFrame.Position) * (0.5 * 6 - 0.5)
	local d = m - V(x, y, z)
	local flat = math.sqrt(d.X ^ 2 + d.Z ^ 2)
	return math.atan2(d.Z, d.X), (d.Y + a.Size.Y / 2) / flat, (d.Y - a.Size.Y * (0.5 - 0.08 / 1.08)) / flat, a.Size.X
end
local spent, frames = 0, 0
repeat local t = os.clock() at(8000) spent += os.clock() - t frames += 1 until View.stats().stain.up or frames > 5000
print(string.format("first picture after %d frames, %.2f ms each; EditableImages %d", frames, spent / frames * 1000, images))
for name, p in { Hearthholm = { -6890, 170, 4850 }, Lumengard = { -2634, 347, 4925 }, Arrendell = { 1557, 279, 6439 }, SirensEnd = { 4480, 217, -3450 }, Vessina = { -6214, 60, 1631 }, Kairos = { 11954, 40, 8022 } } do
	local way, top, foot = look(p[1], p[2], p[3])
	local dx, dz = S.x - p[1], S.z - p[3]
	ok(math.abs((way - math.atan2(dz, dx) + math.pi) % (2 * math.pi) - math.pi) < 1e-6, name .. ": true direction")
	local dist = math.sqrt(dx * dx + dz * dz)
	ok(top + p[2] / dist >= 4676 / 1.15 / dist * 0.999 and top + p[2] / dist <= 4676 / 1.15 / dist * 1.36, name .. ": its size")
	near(foot, -p[2] / dist, name .. ": its foot is the sea")
	print(string.format("%-10s %6.0f studs away, top %.1f degrees high", name, dist, math.deg(math.atan(top))))
end
local lastTop, lastWide = 0, 0
for r = 18000, 5600, -40 do
	local _, top, _, wide = look(S.x - r, 20, S.z)
	ok(top >= lastTop - 1e-9 and (lastTop == 0 or top / lastTop < 1.02) and wide >= lastWide - 1e-6, `grows without a jump at {r}`)
	lastTop, lastWide = top, wide
end
look(1557, 279, 6439)
local dir = V(S.x - 1557, 0, S.z - 6439).Unit
ok(AshRoof.behindWall(camera.CFrame.Position, V(dir.X, 0.1, dir.Z)), "stars behind it are hidden") ok(not AshRoof.behindWall(camera.CFrame.Position, V(dir.X, 0.9, dir.Z)), "not those above it") ok(not AshRoof.behindWall(camera.CFrame.Position, V(-dir.X, 0.1, -dir.Z)), "nor the sunset")
-- a town behind its gate lies off the map: the cloud stands as from the gate
local way = look(-5795, 398, -6621)
near(look(-2363, 46, 23858), way, "as from the gate")
Lighting:SetAttribute("AshStain", false) at(9000) ok(#pieces() == 0, "switched off") Lighting:SetAttribute("AshStain", nil)
-- the change of pictures: together they never thin
local seen = math.huge
for _ = 1, 4000 do
	camera.CFrame = CFrame.new(0, 40, 0) bound(1 / 60)
	local best = 0
	for _, g in pieces()[1]:GetChildren() do for _, l in g:GetChildren() do best = math.max(best, 1 - l.ImageTransparency) end end
	seen = math.min(seen, best)
end
ok(seen > 0.999, `always fully there: {seen}`)
for lv = 0, 3 do
	level = lv
	View.stop() View.start() for _ = 1, 3000 do camera.CFrame = CFrame.new(0, 40, 0) bound(1 / 60) end
	ok(#pieces() == 6, "the same cloud at every level")
	local t, worst = os.clock(), 0
	for i = 1, 6000 do local a = os.clock() camera.CFrame = CFrame.new(i * 0.5, 40, 0) bound(1 / 60) worst = math.max(worst, os.clock() - a) end
	print(string.format("running on land, level %d: %.4f ms a frame", lv, (os.clock() - t) / 6))
end
-- the test switch
Lighting:SetAttribute("AshRoof", 1) at(20000) near(AshRoof.sky, 1, "switch on") Lighting:SetAttribute("AshRoof", 0) at(0) near(AshRoof.sky, 0, "switch off") ok(AshRoof.wall == nil, "no wall when switched off") Lighting:SetAttribute("AshRoof", nil)
t0 = os.clock()
for i = 1, 2000 do at(4600 + i % 600) end
print(string.format("crossing, all pieces moved: %.3f ms a frame", (os.clock() - t0) / 2))
t0 = os.clock()
for i = 1, 20000 do camera.CFrame = CFrame.new(S.x, 20, S.z + i * 0.5) AshRoof.written = true bound(1 / 60) end
print(string.format("sailing inside: %.4f ms a frame; %d parts", (os.clock() - t0) / 20, View.stats().parts))
View.stop()
ok(images == 0 and told == nil and SeaConfig.Dark.On == false and AshRoof.sky == 0 and bound == nil and workspace:FindFirstChild("ClientAshRoof") == nil, "all taken back")
print(checks .. " checks, 0 failed")
