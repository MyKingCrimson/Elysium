local n, bad = 0, 0
local function ok(name, v) n += 1 if not v then bad += 1 print("FAIL", name) end end
-- the neighbours
module(ReplicatedStorage, "SeaConfig", function() return { SunlessOurs = true, Whirls = { { x = 9770, z = 2260, reach = 2400, fade = 500, brim = 190, stream = 26000, pull = 34 } } } end)
local function water(level, pool)
	return { whirlpool = pool, height = function(x, z, t) return level + 3 * math.sin(x / 90 + t) end, place = function() return { shore = 9000, great = 0, level = level } end, ride = function(at, x, _, t) assert(at.level == level, "a place of another sea") return level + 3 * math.sin(x / 90 + t), 0, 0 end }
end
local UPPER = water(0, { x = 9770, z = 2260, reach = 2400, fade = 500, brim = 190, stream = 26000, pull = 34 })
if not OLDSEA then
	UPPER.under, UPPER.core = water(-3000), water(-6400)
	UPPER.at = function(y) return if y > -1500 then UPPER elseif y > -4100 then UPPER.under else UPPER.core end
end
module(ReplicatedStorage, "Sea", function() return UPPER end)
local changedLevel = signal()
local LEVEL = 3
module(ReplicatedStorage, "QualityService", function() return { GetLevel = function() return LEVEL end, OnChanged = function(f) return changedLevel:Connect(f) end } end)
module(ReplicatedStorage, "ElysiumTheme", function() return { OilFire = { oil = { 1, 2 }, hot = { 3, 4 }, glint = { 7, 8 }, film = (function() local t = {} for _, k in { "dark", "sheen", "lantern", "first", "young", "hot", "oil", "low" } do t[k] = { R = .5, G = .2, B = .1 } end return t end)(), lamp = 5, water = 6 } } end)
local ships = named("Folder", "Ships", ReplicatedStorage)
module(ships, "ShipConfig", function() return { hull = function() return { length = 90 } end } end)
local dropped = signal()
local ship = { id = 7, hull = "longship", state = { x = 0, z = 0, yaw = 0, u = 30 } }
module(ServerScriptService, "ShipService", function()
	return {
		OilDropped = dropped,
		get = function(id) return if id == 7 then ship else nil end,
		near = function(x, z, r) return if (x - ship.state.x) ^ 2 + (z - ship.state.z) ^ 2 < r * r then { ship } else {} end,
		pose = function() return ship.state.x, 0, ship.state.z, ship.state.yaw, 0, 0 end,
	}
end)
local me = named("Player", "Me", Players)
rawset(Players, "GetPlayers", function() return { me } end)
Players.LocalPlayer = me
local scripts = named("Folder", "PlayerScripts", me)
local shine
module(scripts, "SeaRender", function() return { at = function() return if workspace.CurrentCamera.CFrame.Position.Y < -1500 then -2999 else 1 end, shine = function(f) shine = f end } end)
local body = named("Model", "Body")
local human = named("Humanoid", "Humanoid", body)
human.Health = 100
body.PrimaryPart = { Position = V(4000, 0, 0), CFrame = { LookVector = V(0, 0, -1) } }
me.Character = body
workspace.CurrentCamera = { CFrame = { Position = V(0, 30, 260), LookVector = V(0, 0, -1) }, Focus = { Position = V(0, 10, 200) }, ViewportSize = { X = 1920, Y = 1080 }, FieldOfView = 70 }

local Service = require(ServerScriptService.OilService)
local View = require(OilFire.OilView)
Service.start()
View.start()
local function frames(count)
	for _ = 1, count do
		advance(1 / 60)
		RunService.RenderStepped:Fire(1 / 60)
	end
end
local function connected() local c = 0 for _ in RunService.RenderStepped.list do c += 1 end return c end
ok("nothing runs before the first cask", connected() == 0 and workspace:FindFirstChild("OilView") == nil and #waiting == 0)
local touches, share = 0, 0
Service.Touched:Connect(function(id, s) touches += 1 share = math.max(share, s) ok("ship id", id == 7) end)
dropped:Fire(0, 0, 0, 180, 7)
ok("the ship's cask burns", Service.count() == 1)
ok("the screen woke", connected() == 1 and workspace:FindFirstChild("OilView") ~= nil)
frames(240)
ok("flames drawn", View.stats().flames > 0)
ok("low flames thrown on the film, never more than it may hold", THROWN > 20 and THROWN < 1500)
ok("strokes moved", MESH.moved >= 200)
ok("the sea is told", shine ~= nil and shine(0, 0, 30, 0, 1, 0) > 0)
ok("hull touched twice a second once the oil has caught", touches >= 3 and touches <= 6)
ok("share of the hull", share > 0 and share <= 1)
body.PrimaryPart.Position = V(0, 0, 0)
local before = human.Health
frames(120)
ok("a swimmer burns", human.Health < before and human.Health > before - 25)
ok("heat for the ships' captains", Service.heat(0, 0) > 0.06 and Service.heat(3000, 0) == 0)
body.PrimaryPart.Position = V(0, 60, 0)
before = human.Health
frames(60)
ok("high above the water nobody burns", human.Health == before)
LEVEL = 0
changedLevel:Fire(0)
frames(60)
ok("still drawn at the lowest quality", View.stats().flames > 0 and View.stats().screens <= 0.75)
-- the sea below: the same place on the map, another water
if not OLDSEA then
	body.PrimaryPart.Position = V(0, -3000, 0)
	before = human.Health
	frames(60)
	ok("the fire above spares a swimmer below", human.Health == before and Service.heat(0, 0, -3000) == 0 and Service.heat(0, 0) > 0)
	workspace.CurrentCamera.CFrame.Position = V(0, -2970, 260)
	workspace.CurrentCamera.Focus.Position = V(0, -2990, 200)
	frames(90)
	ok("fires of the upper sea are not seen below", View.stats().flames == 0)
	local id = Service.spill(0, 0, 1, nil, 0, 0, -2990)
	ok("a cask below burns beside the one above, not into it", id ~= nil and Service.count() == 2)
	frames(240)
	ok("it is drawn there", View.stats().flames > 0)
	local low, any = true, false
	local function walk(o)
		if o.ClassName == "BillboardGui" and o.Enabled then
			local y = o.Parent.Position.Y
			any = true
			low = low and y < -2800 and y > -3100
		end
		for _, c in o.__children do walk(c) end
	end
	walk(workspace.OilView)
	ok("its flames stand on that water", any and low)
	ok("a swimmer below burns", human.Health < before and Service.heat(0, 0, -3000) > 0.06)
	workspace.CurrentCamera.CFrame.Position = V(0, 30, 260)
	workspace.CurrentCamera.Focus.Position = V(0, 10, 200)
	Service.clear()
	advance(5)
	dropped:Fire(0, 0, 0, 180, 7)
	frames(240)
end
-- the admin menu's cask, and all out
rawset(ServerStorage.OilAdmin, "Invoke", function(s, ...) return s.OnInvoke(...) end)
advance(5)
local said = ServerStorage.OilAdmin:Invoke(me, "drop")
ok("the admin's cask", said == true and Service.count() == 2)
ServerStorage.OilAdmin:Invoke(me, "clear")
frames(60)
ok("all out", Service.count() == 0)
ok("everything asleep and taken away", connected() == 0 and workspace:FindFirstChild("OilView") == nil and #waiting == 0 and shine == nil)
local left = alive
for _ = 1, 5 do
	advance(20)
	dropped:Fire(0, 0, 0, 180, 7)
	frames(5)
	ServerStorage.OilAdmin:Invoke(me, "clear")
	frames(60)
end
ok("nothing piles up", alive == left)
print(string.format("%d checks, %d failed", n, bad))
if bad > 0 then error("tests failed") end
