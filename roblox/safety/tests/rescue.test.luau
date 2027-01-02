-- a made-up world: the ground is y = 0 for x < 100, a hollow (floor -18) for 100 <= x < 140, nothing at all beyond 200
local VM = {}
local function V(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, VM) end
VM.__add = function(a, b) return V(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
VM.__sub = function(a, b) return V(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
VM.__mul = function(a, k) return V(a.X * k, a.Y * k, a.Z * k) end
VM.__index = function(a, k) return if k == "Magnitude" then math.sqrt(a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) else nil end
local Vector3 = { new = V, zero = V(0, 0, 0) }
local CM = {}
CM.__mul = function(a) return a end
CM.__index = { ToOrientation = function() return 0, 0, 0 end }
local CFrame = { new = function(p) return setmetatable({ Position = p }, CM) end, Angles = function() return setmetatable({}, CM) end }
local Enum = { RaycastFilterType = { Exclude = 1 }, Material = { Air = "Air", Water = "Water", Grass = "Grass" } }
local RaycastParams = { new = function() return {} end }
local clock, step, warned = 1000, nil, {}
local os = { clock = function() return clock end }
local warn = function(s) table.insert(warned, s) end
local ground = { Anchored = true, AssemblyLinearVelocity = V(0, 0, 0), IsA = function() return true end }
local walls = false
local function floorAt(x) return if x < 100 then 0 elseif x < 140 then -18 elseif x < 200 then 0 else nil end
local MOUTH = setmetatable({ PointToObjectSpace = function(_, p) return p end }, { __mul = function(_, v) return v end })
local function typeof(v) return if v == MOUTH then "CFrame" else type(v) end
local MINE = { GetAttribute = function() return MOUTH end }
local workspace = {
	FindFirstChild = function() return { FindFirstChild = function(_, n) return if n == "CoalCave" then MINE else nil end } end,
	Raycast = function(_, from, d) local f = floorAt(from.X) if f and from.Y >= f and from.Y + d.Y <= f then return { Instance = ground, Normal = V(0, 1, 0), Material = "Grass" } end return nil end,
	Spherecast = function() return if walls then {} else nil end,
}
local attrs, pattrs, root, hum, char, player = {}, {}, {}, {}, {}, { Name = "Test" }
root.AssemblyLinearVelocity = V(0, 0, 0)
char.GetAttribute = function(_, k) return attrs[k] end
char.FindFirstChildOfClass = function() return hum end
char.PrimaryPart = root
local puts = 0
char.PivotTo = function(_, cf) root.Position = cf.Position puts += 1 end
player.GetAttribute = function(_, k) return pattrs[k] end
player.Character = char
local PL = { GetPlayers = function() return { player } end, PlayerRemoving = { Connect = function() end } }
local function inst(t) return { WaitForChild = function(_, n) return t[n] end } end
local RS = inst({ Mines = inst({ MineConfig = "cfg" }) })
local game = { GetService = function(_, n) return if n == "Players" then PL else RS end }
local require = function(m)
	if m == "cfg" then return { Fall = { Tick = 0.5, Speed = 120, Drop = 90, Look = 1200, Lift = 4, Pits = { { "CoalCave", 120, -60, -5, 130, -50, 5, 20, 0, 0 } } } } end
	return { { rim = { 100, -19, -50, 140, -16, 50 }, boxes = { 100, -19, -50, 140, -16, 50 }, out = V(80, 0, 0) } }
end
local task = { spawn = function(f) step = coroutine.wrap(f) end, wait = function() coroutine.yield() end }
--@MODULE
local R = MODULE({ Parent = inst({ StuckPlaces = "places" }) })
local good, bad = 0, 0
local function check(what, ok) if ok then good += 1 else bad += 1 print("FAILED", what) end end
R.start()
local function at(x, y, seconds, o)
	o = o or {}
	root.Position = V(x, y, 0)
	root.Anchored = false
	root.CFrame = setmetatable({}, CM)
	root.AssemblyLinearVelocity = V(0, o.speed or 0, 0)
	hum.FloorMaterial, hum.MoveDirection, hum.SeatPart = o.on or "Grass", V(if o.tries then 1 else 0, 0, 0), o.seat
	local before = puts
	for _ = 1, seconds * 2 do clock += 0.5 step() if puts > before then return true end end
	return false
end
local function walk() for x = 0, 95, 5 do at(x, 3, 0.5) end end
hum.Health = 100
walk()
check("walking moves nobody", puts == 0)
check("out of the world", at(210, -200, 1, { speed = -200, on = "Air" }) and root.Position.X <= 90 and root.Position.Y == 7)
clock += 60 walk()
check("three seconds in the hollow", not at(120, -15, 2.5) and at(120, -15, 2) and root.Position.X <= 90)
clock += 60 walk()
hum.Health = 90
check("a hollow is no way out of a fight", not at(120, -15, 18) and at(120, -15, 8))
clock += 60 walk()
attrs.CombatPhase = "active"
check("fighting in it neither", not at(120, -15, 30))
attrs.CombatPhase = nil
check("when it is over it is", at(120, -15, 25))
clock += 60 walk()
pattrs.InCave = "CoalCave"
check("inside a mine hollows don't count", not at(120, -15, 30))
check("but its own pits do", not at(125, -55, 2.5) and at(125, -55, 2) and root.Position.X == 20)
pattrs.InCave = nil
check("and only in there", R.pit(V(125, -55, 0)) ~= nil and R.pit(V(115, -55, 0)) == nil)
clock += 60 walk()
check("on a horse nothing happens", not at(120, -15, 30, { seat = {} }))
walk()
check("pushing against a wall", not at(50, 3, 30, { tries = true }))
walls = true
check("standing still between shapes", not at(50, 3, 30))
walls = false walk() walls = true
check("wedged and trying", not at(50, 3, 7, { tries = true }) and at(50, 3, 20, { tries = true }))
clock += 60 walls = false walk()
walls, attrs.Parkour = true, "climb"
check("climbing is not being wedged", not at(50, 3, 30, { tries = true }))
walls = false
check("whoever climbs out of a hollow is left alone", not at(120, -15, 30))
attrs.Parkour, attrs.Traverse = nil, "rope"
check("on a rope too", not at(120, -15, 30))
attrs.Traverse = nil
check("letting go in it counts again", at(120, -15, 4))
clock += 60 walk()
-- whoever wakes up in a hollow has no spot of their own
hum.Health = 0 step() hum.Health = 100
check("no spot yet: the place beside it", at(120, -15, 6) and root.Position.X == 80)
check("every rescue is written down", #warned == R.count and R.count == puts)
print(good .. " passed, " .. bad .. " failed")
if bad > 0 then error("failed") end
