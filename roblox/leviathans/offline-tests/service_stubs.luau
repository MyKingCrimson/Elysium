-- Stand-ins for the parts of Roblox, the sea and the ships that the leviathans touch. Reading an unknown member of an instance is an error.
local MODS, CACHE = {}, {}
local clock = 1000
local function signal()
	local s = { list = {} }
	function s:Connect(fn) table.insert(s.list, fn); return { Disconnect = function() local i = table.find(s.list, fn); if i then table.remove(s.list, i) end end } end
	function s:Fire(...) for _, fn in table.clone(s.list) do fn(...) end end
	return s
end
local V = {}
V.__add = function(a, b) return setmetatable({ X = a.X + b.X, Y = a.Y + b.Y, Z = a.Z + b.Z }, V) end
V.__div = function(a, n) return setmetatable({ X = a.X / n, Y = a.Y / n, Z = a.Z / n }, V) end
V.__index = function(v, k) if k == "Unit" then return v / v.Magnitude end if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end return V[k] end
V.__sub = function(a, b) return setmetatable({ X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }, V) end
local Vector3 = { new = function(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end }
Vector3.xAxis, Vector3.yAxis = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0)
local Vector2 = { new = function(x, y) return { X = x, Y = y } end }
local CF = { __mul = function(a) return a end }
local CFrame = { new = function(x, y, z) assert(x == x and y == y and z == z, "NaN place"); return setmetatable({ Position = Vector3.new(x, y, z) }, CF) end, Angles = function() return setmetatable({ Position = Vector3.new() }, CF) end, lookAt = function(a, b) assert((b - a).Magnitude > 0); return setmetatable({ Position = a }, CF) end }
local Color3 = { new = function(...) return { ... } end, fromHex = function(h) return h end }
local UDim2 = { new = function(...) return { ... } end, fromOffset = function(...) return { ... } end, fromScale = function(...) return { ... } end }
local Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
local PROPS = { Health = 0, CanTouch = 0, CastShadow = 0, TintColor = 0, Brightness = 0, Visible = 0, MeshType = 0, Name = "", ClassName = "", Size = 0, Color = 0, Material = 0, Transparency = 0, Shape = 0, CFrame = 0, Anchored = 0, CanCollide = 0, CanQuery = true, CanTouch = 0, CastShadow = 0, ActionText = 0, ObjectText = 0, KeyboardKeyCode = 0, GamepadKeyCode = 0,
	HoldDuration = 0, MaxActivationDistance = 0, RequiresLineOfSight = 0, Exclusivity = 0, UIOffset = 0, OnInvoke = 0, FillColor = 0, OutlineColor = 0, FillTransparency = 0, Adornee = 0, DisplayName = 0, Character = 0, UserId = 0 }
local I = {}
local tagged, tagOff = {}, 0
local function newInstance(class)
	local d = { ClassName = class, Name = class, CanQuery = true, attrs = {}, kids = {}, dead = false }
	if class == "ProximityPrompt" then d.Triggered = signal() end
	if class == "Folder" then d.AttributeChanged = signal() end
	if class == "BindableEvent" then d.Event = signal() end
	if class == "RemoteEvent" then d.OnServerEvent, d.OnClientEvent, d.sent = signal(), signal(), {} end
	return setmetatable({ d = d }, I)
end
I.__index = function(t, k)
	local d = rawget(t, "d")
	if I.m[k] then return I.m[k] end
	if k == "Position" then return d.CFrame and d.CFrame.Position or Vector3.new() end
	if k == "Parent" then return d.Parent end
	for _, c in d.kids do if c.Name == k then return c end end
	if d[k] == nil and PROPS[k] == nil then error("no member " .. tostring(k) .. " of " .. d.ClassName) end
	return d[k]
end
I.__newindex = function(t, k, v)
	local d = rawget(t, "d")
	if k == "Parent" then
		assert(not d.dead or v == nil, "parenting a destroyed instance")
		if d.Parent then local ks = rawget(d.Parent, "d").kids; table.remove(ks, table.find(ks, t)) end
		d.Parent = v; if v then table.insert(rawget(v, "d").kids, t) end
	elseif PROPS[k] == nil then error("cannot set " .. k .. " of " .. d.ClassName) else
		assert(not d.dead, "touching a destroyed " .. d.ClassName); d[k] = v
	end
end
I.m = {}
function I.m.FindFirstChild(t, n) for _, c in rawget(t, "d").kids do if c.Name == n then return c end end return nil end
function I.m.GetChildren(t) return table.clone(rawget(t, "d").kids) end
function I.m.IsA(t, c) return c == "BasePart" and rawget(t, "d").ClassName == "Part" or rawget(t, "d").ClassName == c end
function I.m.WaitForChild(t, n) return assert(I.m.FindFirstChild(t, n), "waits for ever for " .. n) end
function I.m.SetAttribute(t, k, v) local d = rawget(t, "d"); d.attrs[k] = v; if d.AttributeChanged then d.AttributeChanged:Fire(k) end end
function I.m.GetAttribute(t, k) return rawget(t, "d").attrs[k] end
function I.m.Destroy(t) for _, c in table.clone(rawget(t, "d").kids) do c:Destroy() end; t.Parent = nil; rawget(t, "d").dead = true; tagged[t] = nil end
function I.m.Fire(t, ...) rawget(t, "d").Event:Fire(...) end
function I.m.Invoke(t, ...) return rawget(t, "d").OnInvoke(...) end
function I.m.FireClient(t, player, ...) table.insert(rawget(t, "d").sent, { player, ... }); rawget(t, "d").OnClientEvent:Fire(...) end
function I.m.FireAllClients(t, ...) rawget(t, "d").OnClientEvent:Fire(...) end
function I.m.FireServer(t, ...) rawget(t, "d").OnServerEvent:Fire(ME, ...) end
local Instance = { new = function(c, parent) local i = newInstance(c); if parent then i.Parent = parent end; return i end }
local function named(class, name, parent) local i = newInstance(class); i.Name = name; if parent then i.Parent = parent end; return i end

local workspace = named("Workspace", "Workspace")
function I.m.FindFirstChildOfClass(t, c) for _, k in rawget(t, "d").kids do if k.ClassName == c then return k end end return nil end
function I.m.TakeDamage(t, n) assert(n > 0 and n <= 80); t.Health -= n end
I.m.GetServerTimeNow = function() return clock end
I.m.BulkMoveTo = function(_, parts, frames) assert(#parts == #frames); for i, p in parts do p.CFrame = frames[i] end end
local services = { ReplicatedStorage = named("Folder", "RS"), ServerScriptService = named("Folder", "SSS"), ServerStorage = named("Folder", "SS") }
local players = { list = {}, PlayerRemoving = signal() }
function players:GetPlayers() return players.list end
services.Players = players
services.RunService = { Heartbeat = signal() }
services.Lighting = named("Folder", "Lighting")
services.TweenService = { Create = function() return { Play = function() end } end }
services.UserInputService = { InputBegan = signal() }
services.CollectionService = { AddTag = function(_, p) tagged[p] = true end, GetTagged = function() local o = {} for p in tagged do table.insert(o, p) end return o end }
local TweenInfo = { new = function() return {} end }
local game = { GetService = function(_, n) return assert(services[n], n) end }
local os = { time = function() return math.floor(clock) end, clock = function() return clock end }
local later = {}
local task = { delay = function(s, fn) table.insert(later, { clock + s, fn }) end, spawn = function(fn) local co = coroutine.create(fn); local function go() local ok, s = coroutine.resume(co); assert(ok, s); if coroutine.status(co) ~= "dead" then table.insert(later, { clock + s, go }) end end; go() end, wait = function(s) coroutine.yield(s) end }
local function warn(...) error(table.concat({ ... }, " ")) end
local _G = {}

local function module(name, parent, api) local m = named("ModuleScript", name, parent); if api then CACHE[m] = api end; return m end
local function require(m)
	if type(m) == "string" then m = services.ReplicatedStorage.Leviathans:FindFirstChild(string.sub(m, 3)) end
	if CACHE[m] == nil then CACHE[m] = MODS[m.Name](m, game, workspace, require) end
	return CACHE[m]
end
