-- A small stand-in for the engine with the device's budget: a growing mesh = one room, a fixed one what it uses, plain content nothing.
-- Filled in by test.py: the land's script, StillMesh.lua or "-", and mode "refuse" (plain content is refused).
--SOURCES--
local V = {}
V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+(v.Z or 0)*(v.Z or 0)) elseif k == "Unit" then return v / v.Magnitude end return V[k] end
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__add = function(a, b) return v3(a.X+b.X, a.Y+b.Y, a.Z+b.Z) end V.__sub = function(a, b) return v3(a.X-b.X, a.Y-b.Y, a.Z-b.Z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return v3(a.X*b, a.Y*b, a.Z*b) end V.__div = function(a, b) return v3(a.X/b, a.Y/b, a.Z/b) end
V.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
function V.Cross(a, b) return v3(a.Y*b.Z-a.Z*b.Y, a.Z*b.X-a.X*b.Z, a.X*b.Y-a.Y*b.X) end function V.Dot(a, b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
function V.Min(a, b) return v3(math.min(a.X,b.X), math.min(a.Y,b.Y), math.min(a.Z,b.Z)) end function V.Max(a, b) return v3(math.max(a.X,b.X), math.max(a.Y,b.Y), math.max(a.Z,b.Z)) end
local CF = {} CF.__index = function(c, k) if k == "RightVector" then return v3(c.r[1], c.r[4], c.r[7]) elseif k == "Position" then return c.p end end
CF.__mul = function(c, v) local r = c.r return v3(c.p.X+r[1]*v.X+r[2]*v.Y+r[3]*v.Z, c.p.Y+r[4]*v.X+r[5]*v.Y+r[6]*v.Z, c.p.Z+r[7]*v.X+r[8]*v.Y+r[9]*v.Z) end
local Col = {} Col.__index = Col function Col.Lerp(a) return a end
local color = setmetatable({ R = .4, G = .4, B = .3 }, Col)
local clock, used, most, refused, lost, meshes, growing, worstGrowing = 0, 0, 0, 0, 0, {}, 0, 0
local ROOM = 8
local function share(m) return if m.dead then 0 elseif m.fixed then math.max(m.v / 60000, m.t / 20000) else 1 end
local function add(m) used += share(m) most = math.max(most, used) if not m.fixed then growing += 1 worstGrowing = math.max(worstGrowing, growing) end return m end
local Mesh = {} Mesh.__index = Mesh
function Mesh.AddVertex(m) m.v += 1 return m.v end function Mesh.AddNormal(m) return 1 end function Mesh.AddColor(m) return 1 end
function Mesh.AddTriangle(m) m.t += 1 return m.t end function Mesh.SetFaceNormals() end function Mesh.SetFaceColors() end
function Mesh.Destroy(m) assert(not m.dead, "destroyed twice") used -= share(m) if not m.fixed then growing -= 1 end m.dead = true end
local assets = {}
function assets.CreateEditableMesh(_) if used + 1 > ROOM then refused += 1 return nil end return add(setmetatable({ v = 0, t = 0, fixed = false }, Mesh)) end
function assets.CreateEditableMeshAsync(_, c, o) local m = setmetatable({ v = c.m.v, t = c.m.t, fixed = true }, Mesh) if used + share(m) > ROOM then refused += 1 error("budget") end return add(m) end
function assets.CreateDataModelContentAsync(_, c) if mode == "refuse" then return "NoRoom" end return "Success", { plain = true, t = c.m.t } end
local painted = 0
function assets.CreateMeshPartAsync(_, c) local t = c.t or c.m.t painted += t local p = { t = t } function p.Destroy() painted -= t end return p end
local signal = { Connect = function() end }
local list = {}
for _, w in require("./wedges") do
	local a = {}
	table.insert(list, { CFrame = setmetatable({ p = v3(w[1], w[2], w[3]), r = { w[4], w[5], w[6], w[7], w[8], w[9], w[10], w[11], w[12] } }, CF), Position = v3(w[1], w[2], w[3]), Size = v3(w[13], w[14], w[15]), Color = color, Parent = true, IsA = function(_, c) return c == "WedgePart" end, SetAttribute = function() end })
end
local ground = { DescendantRemoving = signal, GetDescendants = function() return list end }
local where = v3(-6214, 60, 1631)
local env
local stillModule
local RS = { WaitForChild = function(_, n) return n end }
env = setmetatable({
	Vector3 = { new = v3, zero = v3() }, Vector2 = { new = function(x, y) return setmetatable({ X = x, Y = y, Z = 0 }, V) end }, CFrame = { new = function() return {} end }, Color3 = { new = function() return color end },
	Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return n end }) end }),
	Content = { fromObject = function(m) return { m = m } end }, Instance = { new = function() return {} end }, warn = function(...) print("warn", ...) end,
	workspace = { GetAttribute = function() return nil end, CurrentCamera = { CFrame = { Position = where } }, WaitForChild = function(s) return { WaitForChild = function() return ground end } end },
	getfenv = nil, os = { clock = function() clock += 1e-7 return clock end }, task = { wait = function(t) coroutine.yield(t or 1 / 60) end },
	game = { GetService = function(_, n) return if n == "AssetService" then assets elseif n == "ReplicatedStorage" then RS elseif n == "Lighting" then { GetAttribute = function() return nil end, SetAttribute = function() end, GetAttributeChangedSignal = function() return signal end } else { FindFirstChild = function() return true end } end },
	require = function(n)
		if n == "MeadowMap" then return { AREAS = { { x = -6214, z = 1631, r = 1100 } }, colour = function() return .3, .3, .2, .5 end, at = function(x, z) return if math.noise(x / 90, z / 90) > .1 then "earth" else nil, .8 end } end
		if n == "Arrivals" then return { parts = function() end } end
		if n == "StillMesh" then return stillModule end
	end,
}, { __index = getfenv() })
do
	local function load(text, name) return setfenv(assert(loadstring(text, name)), env) end
	if still ~= "-" then stillModule = load(still, "StillMesh")() end
	local run = coroutine.create(load(src, "land"))
	local till = clock + 900
	while clock < till do
		local ok, wait = coroutine.resume(run)
		assert(ok, wait)
		clock += wait or 1
	end
	print(("refused %d times, most room used %.1f of %d, room used at the end %.1f, growing at once %d, painted triangles %d"):format(refused, most, ROOM, used, worstGrowing, painted))
end
