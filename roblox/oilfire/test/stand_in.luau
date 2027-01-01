-- Just enough of the engine for OilService and OilView: objects with properties, attributes and signals, vectors, a clock moved by hand.
local NOW = 1000
local vec = {}
vec.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then return v * (1 / v.Magnitude) end
	return nil
end
local function V(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, vec) end
vec.__add = function(a, b) return V(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
vec.__sub = function(a, b) return V(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
vec.__mul = function(a, b) return V(a.X * b, a.Y * b, a.Z * b) end
local Vector3 = { new = V, one = V(1, 1, 1), yAxis = V(0, 1, 0), zAxis = V(0, 0, 1) }
local vector = { create = V, zero = V() } -- in the engine a Vector3 is this very type
local Vector2 = { new = function(x, y) return { X = x, Y = y } end, zero = { X = 0, Y = 0 } }
local Color3 = { new = function(r, g, b) return { R = r or 0, G = g or 0, B = b or 0 } end }
local function plain(...) return { ... } end
local NumberRange, NumberSequence, NumberSequenceKeypoint, ColorSequence = { new = plain }, { new = plain }, { new = plain }, { new = plain }
local UDim2 = { fromScale = function(x, y) return { X = x, Y = y } end }
local frame = {}
frame.__mul = function(a) return a end
local CFrame = {
	new = function(x, y, z) return setmetatable({ Position = if y then V(x, y, z) else x }, frame) end,
	fromRotationBetweenVectors = function() return setmetatable({ Position = V() }, frame) end,
	identity = setmetatable({ Position = V() }, frame),
}
local THROWN = 0
local any = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, j) return k .. j end }) end })
local Enum = any
local Content = { fromObject = function(o) return o end }
local waiting = {}
local task = {
	defer = function(f) table.insert(waiting, { at = NOW, co = coroutine.create(f) }) end,
	spawn = function(f, ...) coroutine.wrap(f)(...) end,
	wait = function(s) table.insert(waiting, { at = NOW + s, co = coroutine.running() }) return coroutine.yield() end,
}
local function advance(s)
	NOW += s
	local due = waiting
	waiting = {}
	for _, w in due do
		if w.at <= NOW + 1e-6 then assert(coroutine.resume(w.co)) else table.insert(waiting, w) end
	end
end
local function signal()
	local s = { list = {} }
	function s:Connect(f)
		local c = { Connected = true }
		s.list[c] = f
		function c:Disconnect() s.list[c] = nil end
		return c
	end
	function s:Fire(...) for _, f in table.clone(s.list) do f(...) end end
	return s
end
local count, alive = 0, 0
local WRITES = 0
local Instance = {}
local class = {}
function class.Emit(_, k) THROWN += k end
class.__index = function(self, k)
	local own = rawget(class, k)
	if own then return own end
	local p = self.__props[k]
	if p ~= nil then return p end
	return self.__children[k]
end
class.__newindex = function(self, k, v)
	WRITES += 1
	if k == "Parent" then
		if self.__props.Parent then self.__props.Parent.__children[self.__props.Name] = nil end
		self.__props.Parent = v
		if v then v.__children[self.__props.Name] = self end
		return
	end
	self.__props[k] = v
end
function Instance.new(kind, _parent)
	count += 1
	alive += 1
	local o = setmetatable({ __props = { Name = kind .. count, ClassName = kind }, __children = {}, __attr = {}, AttributeChanged = signal(), Event = signal() }, class)
	return o
end
function class:Fire(...) self.Event:Fire(...) end
function class:Destroy()
	alive -= 1
	for _, c in table.clone(self.__children) do c:Destroy() end
	self.Parent = nil
end
function class:FindFirstChild(n) return self.__children[n] end
function class:WaitForChild(n) return assert(self.__children[n], "no child " .. n) end
function class:FindFirstChildOfClass(n) for _, c in self.__children do if c.ClassName == n then return c end end return nil end
function class:SetAttribute(k, v)
	if self.__attr[k] == v then return end
	self.__attr[k] = v
	self.AttributeChanged:Fire(k)
end
function class:GetAttribute(k) return self.__attr[k] end
function class:GetAttributes() return table.clone(self.__attr) end
function class:TakeDamage(n) self.Health -= n end
local function named(kind, name, parent)
	local o = Instance.new(kind)
	o.Name = name
	o.Parent = parent
	return o
end
local ReplicatedStorage, ServerScriptService, ServerStorage = named("Folder", "RS"), named("Folder", "SSS"), named("Folder", "SS")
local Players, RunService, AssetService = named("Folder", "Players"), named("Folder", "Run"), {}
RunService.RenderStepped = signal()
local workspace = named("Folder", "Workspace")
workspace.GetServerTimeNow = nil
rawset(workspace, "GetServerTimeNow", function() return NOW end)
local services = { ReplicatedStorage = ReplicatedStorage, ServerScriptService = ServerScriptService, ServerStorage = ServerStorage, Players = Players, RunService = RunService, AssetService = AssetService }
local game = { GetService = function(_, n) return services[n] end }
local OilFire = named("Folder", "OilFire", ReplicatedStorage)
local MESH = { verts = 0, moved = 0 }
function AssetService:CreateEditableMesh()
	local m = {}
	function m:AddVertex(_) MESH.verts += 1 return MESH.verts end
	function m:AddNormal() return 1 end
	function m:AddColor() return 1 end
	function m:AddTriangle() return 1 end
	function m:SetFaceNormals() end
	function m:SetFaceColors() end
	function m:AddUV() return 1 end
	function m:SetFaceUVs() end
	function m:BatchSetValues(ids, spots) assert(#ids == #spots, "ids and places differ") MESH.moved += 1 end
	function m:Destroy() end
	return m
end
function AssetService:CreateMeshPartAsync() return Instance.new("MeshPart") end
local function module(parent, name, body)
	local m = named("ModuleScript", name, parent)
	rawset(m, "__body", body)
end
local function require(m)
	assert(m, "require of nothing")
	if rawget(m, "__done") == nil then rawset(m, "__done", rawget(m, "__body")(m)) end
	return rawget(m, "__done")
end
