-- a small stand-in for Roblox: enough numbers, instances, signals and time to run the mines' server code in the luau CLI
local V = {}
V.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then return v / v.Magnitude end
	return rawget(V, k)
end
Vector3 = {}
function Vector3.new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, t = "Vector3" }, V) end
V.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	if type(b) == "number" then return Vector3.new(a.X * b, a.Y * b, a.Z * b) end
	return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b) return type(b) == "table" and Vector3.new(a.X / b.X, a.Y / b.Y, a.Z / b.Z) or a * (1 / b) end
function V.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V.Cross(a, b) return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function V.Lerp(a, b, k) return a + (b - a) * k end
Vector3.zero, Vector3.one, Vector3.xAxis, Vector3.yAxis, Vector3.zAxis = Vector3.new(), Vector3.new(1, 1, 1), Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
Vector2 = { new = function(x, y) return { X = x, Y = y, t = "Vector2" } end }

local F = {}
local function cf(p, r) return setmetatable({ p = p, r = r, t = "CFrame" }, F) end
CFrame = {}
function CFrame.new(x, y, z, ...)
	if type(x) == "table" then return cf(x, { 1, 0, 0, 0, 1, 0, 0, 0, 1 }) end
	local r = { ... }
	if #r ~= 0 and #r ~= 9 then error("CFrame.new with " .. #r + 3 .. " numbers") end
	return cf(Vector3.new(x, y, z), #r == 9 and r or { 1, 0, 0, 0, 1, 0, 0, 0, 1 })
end
CFrame.identity = CFrame.new(0, 0, 0)
function CFrame.Angles(a, b, c)
	local function x(q) return cf(Vector3.zero, { 1, 0, 0, 0, math.cos(q), -math.sin(q), 0, math.sin(q), math.cos(q) }) end
	local function y(q) return cf(Vector3.zero, { math.cos(q), 0, math.sin(q), 0, 1, 0, -math.sin(q), 0, math.cos(q) }) end
	local function z(q) return cf(Vector3.zero, { math.cos(q), -math.sin(q), 0, math.sin(q), math.cos(q), 0, 0, 0, 1 }) end
	return x(a) * y(b) * z(c)
end
function CFrame.lookAt(a, b, up)
	local k = (a - b).Unit
	local i = (up or Vector3.new(0, 1, 0)):Cross(k).Unit
	local j = k:Cross(i)
	return cf(a, { i.X, j.X, k.X, i.Y, j.Y, k.Y, i.Z, j.Z, k.Z })
end
local function turn(r, v) return Vector3.new(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z) end
function F.VectorToWorldSpace(c, v) return turn(c.r, v) end
function F.VectorToObjectSpace(c, v) local r = c.r return turn({ r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] }, v) end
F.__mul = function(a, b)
	if b.t == "Vector3" then return turn(a.r, b) + a.p end
	local m = {}
	for i = 0, 2 do for j = 1, 3 do m[i * 3 + j] = a.r[i * 3 + 1] * b.r[j] + a.r[i * 3 + 2] * b.r[3 + j] + a.r[i * 3 + 3] * b.r[6 + j] end end
	return cf(turn(a.r, b.p) + a.p, m)
end
F.__add = function(a, b) return cf(a.p + b, a.r) end
F.__index = function(c, k)
	if k == "Position" then return c.p elseif k == "X" or k == "Y" or k == "Z" then return c.p[k]
	elseif k == "Rotation" then return cf(Vector3.zero, c.r) end
	return rawget(F, k)
end
function F.Inverse(c) local r = c.r local t = { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] } return cf(turn(t, c.p) * -1, t) end
function F.PointToObjectSpace(c, v) return c:Inverse() * v end
function F.ToOrientation(c) return math.asin(-c.r[6]), math.atan2(c.r[3], c.r[9]), math.atan2(c.r[4], c.r[5]) end
local K = {} K.__index = K function K.Lerp(a, b, u) return setmetatable({ a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u }, K) end
Color3 = { fromRGB = function(r, g, b) return setmetatable({ r, g, b }, K) end, new = function(r, g, b) return setmetatable({ (r or 0) * 255, (g or 0) * 255, (b or 0) * 255 }, K) end }
function F.Lerp(a, b, u) return cf(a.p + (b.p - a.p) * u, u < 0.5 and a.r or b.r) end
Enum = setmetatable({}, { __index = function(t, k) local e = setmetatable({}, { __index = function(q, n) local v = k .. "." .. n rawset(q, n, v) return v end }) rawset(t, k, e) return e end })
rawset(Enum, "RenderPriority", { Camera = { Value = 200 } })
PhysicalProperties = { new = function() return {} end }

-- time
local clock, queue = 0, {}
local realOs = os
os = setmetatable({ clock = function() return clock end }, { __index = realOs })
local function at(t, co, ...) table.insert(queue, { t = t, co = co, args = { ... }, n = #queue }) end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then print("ERROR " .. tostring(err)) FAILED = true end
end
task = {
	wait = function(s) at(clock + math.max(s or 0, 1 / 60), coroutine.running()) coroutine.yield() return s end,
	spawn = function(f, ...) local co = type(f) == "function" and coroutine.create(f) or f resume(co, ...) return co end,
	defer = function(f, ...) at(clock, coroutine.create(f), ...) end,
	delay = function(s, f, ...) at(clock + s, coroutine.create(f), ...) end,
}
local beats = {}
function RUN(seconds)
	local stop = clock + seconds
	while clock < stop do
		clock += 1 / 60
		local due = {}
		for i = #queue, 1, -1 do if queue[i].t <= clock then table.insert(due, table.remove(queue, i)) end end
		table.sort(due, function(a, b) return a.t < b.t end)
		for _, d in ipairs(due) do resume(d.co, unpack(d.args)) end
		local b = beats
		beats = {}
		for _, co in ipairs(b) do resume(co, 1 / 60) end
		if EVERY then EVERY(1 / 60) end
	end
end

-- instances
local PART = { Part = true, MeshPart = true, TrussPart = true }
local function signal()
	local s = { list = {} }
	function s:Connect(f) table.insert(s.list, f) return { Disconnect = function() local i = table.find(s.list, f) if i then table.remove(s.list, i) end end } end
	function s:Fire(...) for _, f in ipairs(table.clone(s.list)) do task.spawn(f, ...) end end
	return s
end
local I = {}
I.__index = function(o, k)
	local v = rawget(I, k)
	if v then return v end
	local p = rawget(o, "props")
	if p[k] ~= nil then return p[k] end
	if k == "Position" and p.CFrame then return p.CFrame.p end
	if k == "WorldPosition" then return p.Parent.CFrame * p.Position end
	if k == "Triggered" or k == "DescendantAdded" or k == "AncestryChanged" or k == "PreSimulation" or k == "PlayerRemoving" or k == "OnClientEvent" then p[k] = signal() return p[k] end
	if k == "PrimaryPart" or k == "Parent" or k == "Character" or k == "OnInvoke" then return nil end
	for _, c in ipairs(rawget(o, "kids")) do if c.Name == k then return c end end
	error("no " .. tostring(k) .. " on " .. tostring(p.ClassName) .. " " .. tostring(p.Name), 2)
end
I.__newindex = function(o, k, v)
	local p = rawget(o, "props")
	if k == "Parent" then
		if p.Parent then local q = rawget(p.Parent, "kids") local i = table.find(q, o) if i then table.remove(q, i) end end
		p.Parent = v
		if v then table.insert(rawget(v, "kids"), o) end
		return
	end
	if k == "Position" and PART[p.ClassName] then p.CFrame = cf(v, p.CFrame.r) return end
	if k == "CFrame" and v.t ~= "CFrame" then error("not a CFrame") end
	p[k] = v
end
Instance = {}
function Instance.new(class)
	local o = setmetatable({ props = { ClassName = class, Name = class, Anchored = false, Transparency = 0, CanCollide = true, MeshContent = "", Size = Vector3.new(4, 1, 2), CFrame = CFrame.identity, WorldPivot = CFrame.identity, Enabled = true, Brightness = class:find("Light") and 1 or nil }, kids = {}, attrs = {} }, I)
	return o
end
function I.IsA(o, c) return o.ClassName == c or c == "BasePart" and PART[o.ClassName] == true end
function I.GetChildren(o) return table.clone(rawget(o, "kids")) end
function I.GetDescendants(o) local out = {} local function f(q) for _, c in ipairs(rawget(q, "kids")) do table.insert(out, c) f(c) end end f(o) return out end
function I.FindFirstChild(o, n) for _, c in ipairs(rawget(o, "kids")) do if c.Name == n then return c end end return nil end
function I.WaitForChild(o, n) return I.FindFirstChild(o, n) or error("no child " .. n) end
function I.FindFirstChildOfClass(o, n) for _, c in ipairs(rawget(o, "kids")) do if c.ClassName == n then return c end end return nil end
function I.SetAttribute(o, k, v)
	local old = rawget(o, "attrs")[k]
	rawget(o, "attrs")[k] = v
	local s = rawget(o, "props")["changed_" .. k]
	if s and old ~= v then s:Fire() end
end
function I.GetAttributeChangedSignal(o, k) local p = rawget(o, "props") p["changed_" .. k] = p["changed_" .. k] or signal() return p["changed_" .. k] end
function I.Play() end
function I.BindAction(_, name, f) BOUND = f end
function I.SetTitle() end
function I.UnbindAction() BOUND = nil end
function I.GetAttribute(o, k) return rawget(o, "attrs")[k] end
function I.Destroy(o) o.Parent = nil end
function I.Clone(o)
	local c = Instance.new(o.ClassName)
	for k, v in pairs(rawget(o, "props")) do if k ~= "Parent" then rawget(c, "props")[k] = v end end
	for k, v in pairs(rawget(o, "attrs")) do rawget(c, "attrs")[k] = v end
	for _, q in ipairs(rawget(o, "kids")) do I.Clone(q).Parent = c end
	return c
end
KEPT = {} -- which model stays loaded for whom
function I.AddPersistentPlayer(o, p) KEPT[p] = o end
function I.RemovePersistentPlayer(o, p) if KEPT[p] == o then KEPT[p] = nil end end
function I.PivotTo(o, to)
	local from = o.PrimaryPart and o.PrimaryPart.CFrame or o.WorldPivot
	local m = to * from:Inverse()
	for _, p in ipairs(o:GetDescendants()) do
		if p:IsA("BasePart") then p.CFrame = m * p.CFrame elseif p.ClassName == "Model" then p.WorldPivot = m * p.WorldPivot end
	end
	o.WorldPivot = to
end
function I.CanSetNetworkOwnership() return true end
function I.SetNetworkOwner() end
function I.FireClient(_, ...) SENT = { ... } end
function I.FireAllClients(_, ...) SENT = { ... } end

local services = {}
game = { GetService = function(_, n)
	if not services[n] then services[n] = Instance.new(n) services[n].Name = n end
	return services[n]
end }
workspace = game:GetService("Workspace")
I.CreateMeshPartAsync = function() return Instance.new("MeshPart") end
I.ApplyMesh = function() end
I.BindToRenderStep = function(_, name) BOUNDSTEP = name end
I.UnbindFromRenderStep = function() BOUNDSTEP = nil end
BLOCKS = { Air = 0, Water = 0 }
local terrain = Instance.new("Terrain")
rawget(workspace, "props").Terrain = terrain
I.FillBlock = function(_, c, size, what)
	if c.t ~= "CFrame" or size.X <= 0 or size.Y <= 0 then error("bad block") end
	BLOCKS[what:match("%.(%w+)$")] += size.X * size.Y * size.Z
end
I.GetServerTimeNow = function() return clock end
PLAYERS = {}
I.GetPlayers = function() return PLAYERS end
-- physics: the floor of a ride follows its AlignPosition at once
rawget(game:GetService("RunService"), "props").Heartbeat = { Wait = function()
	table.insert(beats, coroutine.running())
	coroutine.yield()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d.ClassName == "AlignPosition" then
			local f = d.Parent
			if not f.Anchored then f.CFrame = cf(d.Position - turn(f.CFrame.r, d.Attachment0.Position), f.CFrame.r) end
		end
	end
	return 1 / 60
end }
local LOADED = {}
function require(m)
	if LOADED[m] == nil then LOADED[m] = MODS[m.Name]() end
	return LOADED[m]
end
function I.ClearAllChildren(o) for _, c in ipairs(o:GetChildren()) do c.Parent = nil end end
function warn(...) print("WARN", ...) FAILED = true end
Random = { new = function() return { NextNumber = function() return math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end } end }
function I.IsDescendantOf(o, a) while o do if o == a then return true end o = o.Parent end return false end
FAILED = false

do -- what the player's machine has
	local L = game:GetService("Lighting")
	local p = rawget(L, "props")
	p.Ambient, p.OutdoorAmbient, p.Brightness, p.ExposureCompensation, p.EnvironmentDiffuseScale, p.EnvironmentSpecularScale = Color3.fromRGB(90, 90, 90), Color3.fromRGB(120, 120, 130), 2, 0, 1, 1
	local a = Instance.new("Atmosphere") a.Density, a.Haze, a.Color, a.Decay, a.Glare = 0.3, 1, Color3.fromRGB(200, 200, 210), Color3.fromRGB(90, 90, 100), 0.2 a.Parent = L
	game:GetService("SoundService").AmbientReverb = "none"
	workspace.CurrentCamera = Instance.new("Camera")
end
RaycastParams = { new = function() return {} end }
OverlapParams = { new = function() return {} end }
rawset(workspace, "GetPartsInPart", function() return {} end)
do -- what the light shafts, cut chips and tinted crystals ask for
	local function plain(_, ...) return { ... } end
	local maker = { new = function(...) return { ... } end }
	NumberSequence, NumberSequenceKeypoint, NumberRange, ColorSequence = maker, maker, maker, maker
	Content = { fromObject = function(o) return o end }
	local mesh = { GetFaces = plain, GetColors = plain, GetFaceVertices = plain }
	I.CreateEditableMeshAsync = function() return mesh end
	I.MeshId, I.MeshSize, I.CollisionFidelity = "mesh", Vector3.one, "Hull"
end
