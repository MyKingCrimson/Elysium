-- Stand-ins for the parts of Roblox that diving touches. Reading an unknown member of an instance is an error.
clock = 5000
local clock_ = function() return clock end
function check(ok, what) if not ok then error("FAILED: " .. tostring(what), 2) end CHECKS += 1 end
CHECKS = 0
KNOWN = { PathCoin = true, SeaPearl = true, SeaCoral = true, WhaleOil = true, Comp_ClothWrap = true, Comp_LeatherStrap = true, Bar_Iron = true }
function signal()
	local s = { list = {} }
	function s:Connect(fn) table.insert(s.list, fn) return { Disconnect = function() table.remove(s.list, table.find(s.list, fn)) end } end
	function s:Fire(...) for _, fn in table.clone(s.list) do fn(...) end end
	return s
end
local V = {}
MOVED = 0
V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) elseif k == "Unit" then local m = v.Magnitude return Vector3.new(v.X / m, v.Y / m, v.Z / m) end return V[k] end
V.__add = function(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end if type(b) == "table" then return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end return Vector3.new(a.X * b, a.Y * b, a.Z * b) end
V.__div = function(a, b) return Vector3.new(a.X / b, a.Y / b, a.Z / b) end
V.__unm = function(a) return a * -1 end
function V.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V.Cross(a, b) return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function V.Lerp(a, b, t) return a + (b - a) * t end
Vector3 = { new = function(x, y, z) x, y, z = x or 0, y or 0, z or 0 assert(x == x and y == y and z == z, "NaN vector") return setmetatable({ X = x, Y = y, Z = z }, V) end }
Vector3.zero, Vector3.one, Vector3.yAxis = Vector3.new(), Vector3.new(1, 1, 1), Vector3.new(0, 1, 0)
Vector3.xAxis, Vector3.zAxis = Vector3.new(1, 0, 0), Vector3.new(0, 0, 1)
Vector2 = { new = function(x, y) return { X = x, Y = y } end }
-- frames: a place and three axes
local CF = {}
local function frame(p, r, u, b) return setmetatable({ Position = p, RightVector = r, UpVector = u, back = b, LookVector = b * -1 }, CF) end
CF.__index = function(t, k) if k == "X" or k == "Y" or k == "Z" then return t.Position[k] end if k == "Rotation" then return frame(Vector3.zero, t.RightVector, t.UpVector, t.back) end return CF[k] end
CF.__add = function(a, v) return frame(a.Position + v, a.RightVector, a.UpVector, a.back) end
CF.__mul = function(a, b)
	local function turn(v) return a.RightVector * v.X + a.UpVector * v.Y + a.back * v.Z end
	if getmetatable(b) == V then return a.Position + turn(b) end
	return frame(a.Position + turn(b.Position), turn(b.RightVector), turn(b.UpVector), turn(b.back))
end
function CF.VectorToObjectSpace(a, v) return Vector3.new(v:Dot(a.RightVector), v:Dot(a.UpVector), v:Dot(a.back)) end
function CF.ToOrientation(a) return 0, math.atan2(a.back.X, a.back.Z), 0 end
local X, Y, Z = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1)
CFrame = { new = function(x, y, z, a, b, c, d, e, f, g, h, i) if a then return frame(Vector3.new(x, y, z), Vector3.new(a, d, g), Vector3.new(b, e, h), Vector3.new(c, f, i)) end if type(x) == "table" then return frame(x, X, Y, Z) end return frame(Vector3.new(x, y, z), X, Y, Z) end }
function CFrame.Angles(x, y, z)
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	local o = Vector3.zero
	return frame(o, X, Vector3.new(0, cx, sx), Vector3.new(0, -sx, cx)) * frame(o, Vector3.new(cy, 0, -sy), Y, Vector3.new(sy, 0, cy)) * frame(o, Vector3.new(cz, sz, 0), Vector3.new(-sz, cz, 0), Z)
end
function CFrame.fromMatrix(p, x, y, z) return frame(p, x, y, z or x:Cross(y)) end
CFrame.identity = CFrame.new(0, 0, 0)
function CFrame.fromAxisAngle(a, r)
	local c, s = math.cos(r), math.sin(r)
	local function turn(v) return v * c + a:Cross(v) * s + a * (a:Dot(v) * (1 - c)) end
	return frame(Vector3.zero, turn(X), turn(Y), turn(Z))
end
function CF.Inverse(a)
	local r, u, b, p = a.RightVector, a.UpVector, a.back, a.Position
	return frame(Vector3.new(-p:Dot(r), -p:Dot(u), -p:Dot(b)), Vector3.new(r.X, u.X, b.X), Vector3.new(r.Y, u.Y, b.Y), Vector3.new(r.Z, u.Z, b.Z))
end
function CF.Lerp(a, b, t) return if t < 0.5 then a else b end -- (enough to see that somebody asked)
function CF.PointToObjectSpace(a, p) return a:VectorToObjectSpace(p - a.Position) end
function CF.ToObjectSpace(a, b) return a:Inverse() * b end
function CF.VectorToWorldSpace(a, v) return a.RightVector * v.X + a.UpVector * v.Y + a.back * v.Z end
function CFrame.lookAt(a, b, up) local back = (a - b).Unit local right = (up or Y):Cross(back) right = if right.Magnitude > 0.01 then right.Unit else X return frame(a, right, back:Cross(right), back) end
Color3 = {}
Color3.new = function(r, g, b) local c = { R = r or 0, G = g or 0, B = b or 0 } function c:Lerp(o, t) return Color3.new(c.R + (o.R - c.R) * t, c.G + (o.G - c.G) * t, c.B + (o.B - c.B) * t) end return c end
Color3.fromHex = function(h) h = h:gsub("#", "") return Color3.new(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255) end
UDim2 = { new = function(...) return { ... } end, fromOffset = function(...) return { ... } end, fromScale = function(...) return { ... } end }
local any = { new = function(...) return { ... } end }
Vector2.zero = Vector2.new(0, 0)
NumberSequence, NumberSequenceKeypoint, ColorSequence, ColorSequenceKeypoint, NumberRange = any, any, any, any, any
Content = { fromObject = function(o) return o end }
RaycastParams = any
local enums = {}
Enum = setmetatable({}, { __index = function(_, k) enums[k] = enums[k] or setmetatable({}, { __index = function(t, v) t[v] = k .. "." .. v return t[v] end }) return enums[k] end })
Random = { new = function() return { NextNumber = function(_, a, b) if a then return a + (b - a) * math.random() end return math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end } end }

local I = { m = {} }
KEEPS = {} -- how many instances of a class are alive
local READ = { Parent = true, MoveDirection = true }
local EVENTS = { ProximityPrompt = { "Triggered", "PromptButtonHoldBegan" }, BindableEvent = { "Event" }, RemoteEvent = { "OnServerEvent", "OnClientEvent" }, Folder = { "ChildAdded", "ChildRemoved" }, TextButton = { "InputBegan", "InputEnded" } }
function make(class, name, parent)
	local d = { ClassName = class, Name = name or class, attrs = {}, kids = {}, dead = false }
	for _, e in EVENTS[class] or {} do d[e] = signal() end
	if class == "MeshPart" or class == "Part" or class == "WedgePart" then d.Size, d.CFrame, d.Transparency, d.AssemblyLinearVelocity, d.AssemblyMass, d.Anchored, d.LocalTransparencyModifier = Vector3.one, CFrame.new(0, 0, 0), 0, Vector3.zero, 12, false, 0 end
	if class == "MeshPart" or class == "Part" or class == "WedgePart" then d.Color, d.Material, d.MaterialVariant = Color3.new(1, 1, 1), "Enum.Material.Plastic", "" end
	if class == "ScreenGui" then d.Enabled = true end
	if class == "Attachment" then d.WorldPosition, d.Position = Vector3.zero, Vector3.zero end
	if class == "Humanoid" then d.Health, d.MaxHealth, d.HipHeight, d.Sit, d.MoveDirection, d.CameraOffset, d.state = 100, 100, 2, false, Vector3.zero, Vector3.zero, "x" d.RigType, d.AutomaticScalingEnabled = Enum.HumanoidRigType.R15, true end
	KEEPS[class] = (KEEPS[class] or 0) + 1
	local i = setmetatable({ d = d }, I)
	if parent then i.Parent = parent end
	return i
end
I.__index = function(t, k)
	local d = rawget(t, "d")
	if I.m[k] then return I.m[k] end
	if d[k] ~= nil then return d[k] end
	if k == "Position" and d.CFrame then return d.CFrame.Position end
	if k == "RootPart" then return I.m.FindFirstChild(d.Parent, "HumanoidRootPart") end
	for _, c in d.kids do if c.Name == k then return c end end
	if READ[k] or k == "PrimaryPart" or k == "Character" then return nil end
	error("no member " .. tostring(k) .. " of " .. d.ClassName .. " " .. d.Name, 2)
end
I.__newindex = function(t, k, v)
	local d = rawget(t, "d")
	if k == "Parent" then
		assert(not d.dead or v == nil, "parenting a destroyed " .. d.ClassName)
		local was = d.Parent
		if was == v then return end
		if was then local ks = rawget(was, "d").kids table.remove(ks, table.find(ks, t)) if rawget(was, "d").ChildRemoved then rawget(was, "d").ChildRemoved:Fire(t) end end
		d.Parent = v
		if v then table.insert(rawget(v, "d").kids, t) if rawget(v, "d").ChildAdded then rawget(v, "d").ChildAdded:Fire(t) end end
	else
		assert(not d.dead, "touching a destroyed " .. d.ClassName .. " " .. d.Name)
		if k == "Position" and d.CFrame then d.CFrame = CFrame.new(v) else d[k] = v end
	end
end
local m = I.m
function m.FindFirstChild(t, n, deep) for _, c in rawget(t, "d").kids do if c.Name == n then return c end if deep then local f = m.FindFirstChild(c, n, true) if f then return f end end end return nil end
function m.FindFirstChildOfClass(t, n) for _, c in rawget(t, "d").kids do if c.ClassName == n then return c end end return nil end
function m.FindFirstChildWhichIsA(t, n, deep) for _, c in rawget(t, "d").kids do if m.IsA(c, n) then return c end if deep then local f = m.FindFirstChildWhichIsA(c, n, true) if f then return f end end end return nil end
function m.WaitForChild(t, n, most) return m.FindFirstChild(t, n) or (if most then nil else error("waits for ever for " .. n)) end
function m.IsA(t, n) local c = t.ClassName return c == n or n == "BasePart" and (c == "Part" or c == "MeshPart" or c == "WedgePart") end
function m.GetDescendants(t) local out = {} for _, c in rawget(t, "d").kids do table.insert(out, c) for _, g in m.GetDescendants(c) do table.insert(out, g) end end return out end
function m.FindFirstAncestorOfClass(t, n) local p = t.Parent while p do if p.ClassName == n then return p end p = p.Parent end return nil end
function m.IsDescendantOf(t, of) local p = t.Parent while p do if p == of then return true end p = p.Parent end return false end
function m.GetChildren(t) return table.clone(rawget(t, "d").kids) end
function m.SetAttribute(t, k, v) rawget(t, "d").attrs[k] = v end
function m.GetAttribute(t, k) return rawget(t, "d").attrs[k] end
function m.Destroy(t) local d = rawget(t, "d") if d.dead then return end for _, c in table.clone(d.kids) do c:Destroy() end t.Parent = nil d.dead = true KEEPS[d.ClassName] -= 1 end
function m.Clone(t) local i = make(t.ClassName) local d = rawget(i, "d") for k, v in rawget(t, "d") do if k ~= "kids" and k ~= "Parent" and k ~= "attrs" then d[k] = v end end d.attrs = table.clone(rawget(t, "d").attrs) for _, c in rawget(t, "d").kids do m.Clone(c).Parent = i end return i end
function m.PivotTo(t, cf) local p = t.PrimaryPart if p then p.CFrame = cf end end
function m.ScaleTo(t, k) assert(k > 0 and k < 5) end
function m.GetPivot(t) return t.PrimaryPart.CFrame end
function m.Invoke(t, ...) return rawget(t, "d").OnInvoke(...) end
function m.FireClient(t, player, ...) SENT = { player, ... } rawget(t, "d").OnClientEvent:Fire(...) end
function m.FireServer(t, ...) rawget(t, "d").OnServerEvent:Fire(ME, ...) end
EMITTED = 0
function m.Emit(_, n) assert(n == math.floor(n) and n > 0, "emits whole specks") EMITTED += n end
function m.Clear() end
function m.SetStateEnabled() end
function m.ChangeState(t, s) rawget(t, "d").state = s end
function m.GetState(t) return rawget(t, "d").state end
Instance = { new = function(c) return make(c) end }

workspace = make("Workspace", "Workspace")
rawget(workspace, "d").Gravity = 196
rawget(workspace, "d").CurrentCamera = { CFrame = CFrame.new(0, 10, 0), FieldOfView = 70 }
m.GetServerTimeNow = clock_
m.BulkMoveTo = function(_, parts, frames) assert(#parts == #frames) MOVED = #parts for i, p in parts do p.CFrame = frames[i] end end
typeof = function(v) return if type(v) == "table" and v.UpVector and v.Position and v.back then "CFrame" elseif type(v) == "table" and v.X and v.Magnitude then "Vector3" else type(v) end
GROUND = nil -- function(from, by) -> hit
m.Raycast = function(_, from, by, params) return GROUND and GROUND(from, by) end
services = { ReplicatedStorage = make("Folder", "RS"), ServerScriptService = make("Folder", "SSS"), ServerStorage = make("Folder", "SS"), Lighting = make("Lighting", "Lighting"), SoundService = make("SoundService", "SoundService"), MaterialService = make("Folder", "MaterialService") }
services.Lighting.ClockTime, services.Lighting.FogEnd, services.Lighting.FogStart, services.Lighting.FogColor = 12, 1e5, 0, Color3.new(1, 1, 1)
players = { list = {}, PlayerRemoving = signal() }
function players:GetPlayers() return players.list end
services.Players = players
RENDER = nil
services.RunService = { Heartbeat = signal(), BindToRenderStep = function(_, _, _, fn) RENDER = fn end, UnbindFromRenderStep = function() RENDER = nil end }
services.ContentProvider = { PreloadAsync = function() end }
services.StarterGui = { SetCoreGuiEnabled = function() end }
services.Stats = { GetTotalMemoryUsageMb = function() return 900 end }
KEYS = {}
services.ProximityPromptService = { PromptButtonHoldBegan = signal(), PromptButtonHoldEnded = signal(), PromptTriggered = signal() }
services.UserInputService = { InputBegan = signal(), GetFocusedTextBox = function() return nil end, IsKeyDown = function(_, k) return KEYS[k] == true end, IsGamepadButtonDown = function() return false end }
meshes = 0
services.AssetService = {
	CreateEditableMesh = function() meshes += 1 local n = 0 local function id() n += 1 return n end return { AddVertex = id, AddNormal = id, AddColor = id, AddTriangle = id, SetFaceNormals = id, SetFaceColors = id, SetNormal = id, SetColor = id, SetPosition = function(_, _, v) assert(v.Y == v.Y and v.Y > -400 and v.Y < 120, "floor corner at " .. v.Y) end, Destroy = function() meshes -= 1 end } end,
	CreateMeshPartAsync = function() return make("MeshPart") end,
}
game = { GetService = function(_, n) return assert(services[n], n) end }
os = { time = function() return math.floor(clock) end, clock = clock_ }
later = {}
task = { delay = function(s, fn, ...) table.insert(later, { clock + s, fn, { ... } }) end, defer = function(fn, ...) fn(...) end, spawn = function(fn, ...) fn(...) end }
function tick(dt) clock += dt for i = #later, 1, -1 do if clock >= later[i][1] then local l = table.remove(later, i) l[2](table.unpack(l[3])) end end services.RunService.Heartbeat:Fire(dt) end
function warn(...) error(table.concat({ ... }, " ")) end

local MADE = {}
function lib(name) if MADE[name] == nil then assert(MODS[name], "no module " .. tostring(name)) MADE[name] = MODS[name](HOLD[name], lib2) end return MADE[name] end
HOLD = {}
function lib2(what) if type(what) == "string" then return lib(what:sub(3)) end if rawget(what, "d") and rawget(what, "d").api then return rawget(what, "d").api end return lib(what.Name) end
function place(name, parent, api) local i = make("ModuleScript", name, parent) HOLD[name] = i if api then rawget(i, "d").api = api end return i end
