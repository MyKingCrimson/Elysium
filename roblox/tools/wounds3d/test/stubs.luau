-- Enough of Roblox to run SpellFX and WoundPieces in the Luau CLI, with true frames, so what the game would show can be drawn elsewhere.
local clock = 100
local V3, CF, C3 = {}, {}, {}
local function vec(x, y, z) assert(x == x and y == y and z == z, "NaN vector") return setmetatable({ X = x, Y = y, Z = z }, V3) end
local function typeof(v) return if type(v) == "table" and getmetatable(v) == V3 then "Vector3" else type(v) end
V3.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v:Dot(v)) elseif k == "Unit" then return v / v.Magnitude end return V3[k] end
V3.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end
	return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
function V3.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V3.Cross(a, b) return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function V3.Lerp(a, b, t) return a + (b - a) * t end
local Vector3 = { new = function(x, y, z) return vec(x or 0, y or 0, z or 0) end, zero = vec(0, 0, 0), one = vec(1, 1, 1), xAxis = vec(1, 0, 0), yAxis = vec(0, 1, 0), zAxis = vec(0, 0, 1) }
local V2 = {}
V2.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y) end return V2[k] end
V2.__mul = function(a, b) return setmetatable({ X = a.X * b, Y = a.Y * b }, V2) end
local Vector2 = { new = function(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end }
local function frame(p, x, y, z) return setmetatable({ Position = p, XVector = x, YVector = y, ZVector = z }, CF) end
CF.__index = function(c, k)
	if k == "RightVector" then return c.XVector elseif k == "UpVector" then return c.YVector elseif k == "LookVector" then return -c.ZVector
	elseif k == "Rotation" then return frame(vec(0, 0, 0), c.XVector, c.YVector, c.ZVector) end
	return CF[k]
end
local function turned(c, v) return c.XVector * v.X + c.YVector * v.Y + c.ZVector * v.Z end
CF.__mul = function(a, b)
	if getmetatable(b) == V3 then return a.Position + turned(a, b) end
	return frame(a.Position + turned(a, b.Position), turned(a, b.XVector), turned(a, b.YVector), turned(a, b.ZVector))
end
function CF.Inverse(c)
	local x, y, z = c.XVector, c.YVector, c.ZVector
	local r = frame(vec(0, 0, 0), vec(x.X, y.X, z.X), vec(x.Y, y.Y, z.Y), vec(x.Z, y.Z, z.Z))
	return frame(-turned(r, c.Position), r.XVector, r.YVector, r.ZVector)
end
function CF.ToObjectSpace(a, b) return a:Inverse() * b end
function CF.PointToObjectSpace(c, p) return c:Inverse() * p end
function CF.VectorToWorldSpace(c, v) return turned(c, v) end
function CF.VectorToObjectSpace(c, v) return vec(c.XVector:Dot(v), c.YVector:Dot(v), c.ZVector:Dot(v)) end
function CF.Lerp(a, b, t) -- good enough for small turns: the axes are mixed and squared up again
	local x, y = a.XVector:Lerp(b.XVector, t), a.YVector:Lerp(b.YVector, t).Unit
	local z = x:Cross(y).Unit
	return frame(a.Position:Lerp(b.Position, t), y:Cross(z), y, z)
end
local CFrame = {
	new = function(x, y, z) return frame(if type(x) == "table" then x else vec(x or 0, y or 0, z or 0), vec(1, 0, 0), vec(0, 1, 0), vec(0, 0, 1)) end,
	fromMatrix = function(p, x, y, z) return frame(p, x, y, z or x:Cross(y)) end,
	fromAxisAngle = function(k, angle)
		local c, s, d = math.cos(angle), math.sin(angle), 1 - math.cos(angle)
		return frame(vec(0, 0, 0), vec(c + k.X * k.X * d, k.Y * k.X * d + k.Z * s, k.Z * k.X * d - k.Y * s), vec(k.X * k.Y * d - k.Z * s, c + k.Y * k.Y * d, k.Z * k.Y * d + k.X * s), vec(k.X * k.Z * d + k.Y * s, k.Y * k.Z * d - k.X * s, c + k.Z * k.Z * d))
	end,
	Angles = function(x, y, z)
		local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
		local o = vec(0, 0, 0)
		return frame(o, vec(1, 0, 0), vec(0, cx, sx), vec(0, -sx, cx)) * frame(o, vec(cy, 0, -sy), vec(0, 1, 0), vec(sy, 0, cy)) * frame(o, vec(cz, sz, 0), vec(-sz, cz, 0), vec(0, 0, 1))
	end,
}
CFrame.identity = CFrame.new()
C3.__index = C3
local function rgb(r, g, b) return setmetatable({ R = r, G = g, B = b }, C3) end
C3.Lerp = function(a, b, t) return rgb(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
local Color3 = { new = function(r, g, b) return rgb(r or 0, g or 0, b or 0) end, fromRGB = function(r, g, b) return rgb(r / 255, g / 255, b / 255) end, fromHex = function(h) return rgb(tonumber(string.sub(h, 1, 2), 16) / 255, tonumber(string.sub(h, 3, 4), 16) / 255, tonumber(string.sub(h, 5, 6), 16) / 255) end }
local any = { new = function(...) return { ... } end, fromScale = function(x, y) return { x, y } end }
local UDim2, NumberSequence, NumberSequenceKeypoint, ColorSequence, NumberRange = any, any, any, any, any
local Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
local Random = { new = function() return { NextNumber = function(_, a, b) return (a + b) / 2 end } end }
local function signal() local s = { fns = {} } s.Connect = function(_, fn) table.insert(s.fns, fn) return { Disconnect = function() table.remove(s.fns, table.find(s.fns, fn)) end } end return s end
local Inst = {}
Inst.__index = function(self, k)
	if k == "Parent" then return rawget(self, "_parent") end
	if k == "LocalTransparencyModifier" then return rawget(self, "_hidden") or 0 end
	if k == "AttributeChanged" then if not rawget(self, "_told") then rawset(self, "_told", signal()) end return self._told end
	if k == "ChildAdded" or k == "ChildRemoved" then local key = "_on" .. k if not rawget(self, key) then rawset(self, key, signal()) end return rawget(self, key) end
	return Inst[k]
end
Inst.__newindex = function(self, k, v)
	if k == "Parent" then
		local old = rawget(self, "_parent")
		if old then table.remove(old._kids, table.find(old._kids, self)) end
		rawset(self, "_parent", v)
		if v then table.insert(v._kids, self) end
		if old and old ~= v and rawget(old, "_onChildRemoved") then for _, fn in table.clone(old._onChildRemoved.fns) do fn(self) end end
		if v and old ~= v and rawget(v, "_onChildAdded") then for _, fn in table.clone(v._onChildAdded.fns) do fn(self) end end
	else
		if k == "Transparency" and type(v) == "number" then assert(v >= -1e-6 and v <= 1 + 1e-6, k .. " out of range " .. v) end
		if k == "Size" and getmetatable(v) == V3 then assert(v.X >= 0 and v.Y >= 0 and v.Z >= 0, "negative size") end
		if k == "CFrame" then rawset(self, "Position", v.Position) end
		rawset(self, if k == "LocalTransparencyModifier" then "_hidden" else k, v) -- kept aside, so every change comes through here
		for _, f in rawget(self, "_heard") and self._heard[k] or {} do f() end
	end
end
function Inst:GetPropertyChangedSignal(k)
	if not rawget(self, "_heard") then rawset(self, "_heard", {}) end
	self._heard[k] = self._heard[k] or {}
	local list = self._heard[k]
	return { Connect = function(_, f) table.insert(list, f) return { Disconnect = function() table.remove(list, table.find(list, f)) end } end }
end
function Inst:FindFirstChild(name) for _, kid in self._kids do if kid.Name == name then return kid end end return nil end
function Inst:FindFirstChildOfClass(class) for _, kid in self._kids do if kid.ClassName == class then return kid end end return nil end
Inst.WaitForChild = Inst.FindFirstChild
function Inst:GetChildren() return table.clone(self._kids) end
function Inst:GetDescendants()
	local all = {}
	local function walk(o) for _, kid in o._kids do table.insert(all, kid) walk(kid) end end
	walk(self) return all
end
local BASE = { Part = true, MeshPart = true, WedgePart = true }
function Inst:IsA(class) return self.ClassName == class or (class == "BasePart" and BASE[self.ClassName] == true) or (class == "Decal" and self.ClassName == "Texture") end
function Inst:GetAttribute(name) return self._attrs[name] end
function Inst:SetAttribute(name, value)
	local old = self._attrs[name]
	self._attrs[name] = value
	if old ~= value and rawget(self, "_told") then for _, fn in table.clone(self._told.fns) do fn(name) end end
end
function Inst:Clear() end
function Inst:Emit() end
function Inst:Destroy() self.Parent = nil end
local Instance = {}
Instance.new = function(class) return setmetatable({ _kids = {}, _attrs = {}, ClassName = class, Name = class, C0 = if class == "Weld" then CFrame.identity else nil }, Inst) end
function Inst:Clone()
	local copy = Instance.new(self.ClassName)
	for k, v in self do if string.sub(k, 1, 1) ~= "_" then rawset(copy, k, v) end end
	for _, kid in self._kids do kid:Clone().Parent = copy end
	return copy
end
local os = { clock = function() return clock end }
local Run = { Heartbeat = signal(), RenderStepped = signal(), PreRender = signal(), PreSimulation = signal() }
local ReplicatedStorage = Instance.new("Folder")
local workspace = Instance.new("Folder")
rawset(workspace, "CurrentCamera", { CFrame = CFrame.new(0, 3, 12) })
rawset(workspace, "BulkMoveTo", function(_, parts, frames) for i, p in parts do p.CFrame = frames[i] end end)
rawset(workspace, "Terrain", Instance.new("Terrain"))
local later = {}
local task = { spawn = function(fn, ...) fn(...) end, delay = function(wait, fn, ...) local with = table.pack(...) table.insert(later, { clock + wait, function() fn(table.unpack(with)) end }) end, defer = function(fn, ...) fn(...) end }
local Collection = { GetTagged = function() return {} end, GetInstanceAddedSignal = signal, GetInstanceRemovedSignal = signal }
local warn = function(text) error(text) end
local game = { GetService = function(_, name) if name == "RunService" then return Run elseif name == "ReplicatedStorage" then return ReplicatedStorage elseif name == "CollectionService" then return Collection end return setmetatable({}, { __index = function() return function() end end }) end }
local function tick(dt)
	clock += dt
	for i = #later, 1, -1 do if later[i][1] <= clock then table.remove(later, i)[2]() end end
	for _, s in Run do for _, fn in table.clone(s.fns) do fn(dt) end end
end
