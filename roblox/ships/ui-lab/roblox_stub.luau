-- Stand-ins for the parts of Roblox the creator screen touches: instances, signals, vectors, frames. Not a renderer.
local function class(name, fields, methods, ops)
	local mt = ops or {}
	mt.__index = function(self, k)
		local f = fields[k]
		if f then return f(self) end
		return methods[k]
	end
	mt.__type = name
	return mt
end
local KIND = {}
local function tagged(mt, name) KIND[mt] = name return mt end
local rawtype = type
function typeof(v)
	local mt = rawtype(v) == "table" and getmetatable(v)
	return mt and KIND[mt] or rawtype(v)
end

local V3
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
local function both(f) return function(a, b)
	if rawtype(a) == "number" then a = v3(a, a, a) end
	if rawtype(b) == "number" then b = v3(b, b, b) end
	return v3(f(a.X, b.X), f(a.Y, b.Y), f(a.Z, b.Z))
end end
V3 = tagged(class("Vector3", {
	Magnitude = function(s) return math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2) end,
	Unit = function(s) local m = math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2) return v3(s.X / m, s.Y / m, s.Z / m) end,
}, {
	Abs = function(s) return v3(math.abs(s.X), math.abs(s.Y), math.abs(s.Z)) end,
	Lerp = function(a, b, t) return a + (b - a) * t end,
	Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end,
	Cross = function(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end,
}, { __add = both(function(a, b) return a + b end), __sub = both(function(a, b) return a - b end), __mul = both(function(a, b) return a * b end),
	__div = both(function(a, b) return a / b end), __unm = function(a) return v3(-a.X, -a.Y, -a.Z) end,
	__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end }), "Vector3")
Vector3 = { new = v3, zero = v3(), one = v3(1, 1, 1), xAxis = v3(1, 0, 0), yAxis = v3(0, 1, 0), zAxis = v3(0, 0, 1) }

local V2
local function v2(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end
local function both2(f) return function(a, b)
	if rawtype(a) == "number" then a = v2(a, a) end
	if rawtype(b) == "number" then b = v2(b, b) end
	return v2(f(a.X, b.X), f(a.Y, b.Y))
end end
V2 = tagged(class("Vector2", { Magnitude = function(s) return math.sqrt(s.X ^ 2 + s.Y ^ 2) end }, {}, {
	__add = both2(function(a, b) return a + b end), __sub = both2(function(a, b) return a - b end),
	__mul = both2(function(a, b) return a * b end), __div = both2(function(a, b) return a / b end),
	__eq = function(a, b) return a.X == b.X and a.Y == b.Y end }), "Vector2")
Vector2 = { new = v2, zero = v2(), one = v2(1, 1) }

-- a frame = position + the three columns of its rotation
local CF
local function cf(p, x, y, z) return setmetatable({ p = p, x = x, y = y, z = z }, CF) end
local function turn(f, v) return f.x * v.X + f.y * v.Y + f.z * v.Z end
local function mul(a, b)
	if typeof(b) == "Vector3" then return a.p + turn(a, b) end
	return cf(a.p + turn(a, b.p), turn(a, b.x), turn(a, b.y), turn(a, b.z))
end
local function inverse(f)
	local x, y, z = v3(f.x.X, f.y.X, f.z.X), v3(f.x.Y, f.y.Y, f.z.Y), v3(f.x.Z, f.y.Z, f.z.Z)
	local r = cf(v3(), x, y, z)
	return cf(-turn(r, f.p), x, y, z)
end
CF = tagged(class("CFrame", {
	Position = function(s) return s.p end, X = function(s) return s.p.X end, Y = function(s) return s.p.Y end, Z = function(s) return s.p.Z end,
	XVector = function(s) return s.x end, YVector = function(s) return s.y end, ZVector = function(s) return s.z end, RightVector = function(s) return s.x end, UpVector = function(s) return s.y end, LookVector = function(s) return -s.z end,
	Rotation = function(s) return cf(v3(), s.x, s.y, s.z) end,
}, {
	Inverse = inverse,
	ToOrientation = function(s) return math.asin(math.clamp(-s.z.Y, -1, 1)), math.atan2(s.z.X, s.z.Z), math.atan2(s.x.Y, s.y.Y) end,
	ToObjectSpace = function(a, b) return inverse(a) * b end,
	ToWorldSpace = function(a, b) return a * b end,
	PointToObjectSpace = function(a, v) return inverse(a) * v end,
	PointToWorldSpace = function(a, v) return a * v end,
	VectorToWorldSpace = function(a, v) return turn(a, v) end,
	VectorToObjectSpace = function(a, v) return turn(inverse(a), v) end,
	Lerp = function(a, b, t) -- near enough to the engine's for turns well under 180 degrees
		if t >= 1 then return b end
		local x, y = a.x:Lerp(b.x, t), a.y:Lerp(b.y, t)
		if x.Magnitude < 1e-3 then return b end
		x = x.Unit
		y = (y - x * y:Dot(x)).Unit
		return cf(a.p:Lerp(b.p, t), x, y, x:Cross(y))
	end,
}, { __mul = mul, __add = function(a, v) return cf(a.p + v, a.x, a.y, a.z) end, __sub = function(a, v) return cf(a.p - v, a.x, a.y, a.z) end }), "CFrame")
local ID = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local function rx(a) local c, s = math.cos(a), math.sin(a) return cf(v3(), v3(1, 0, 0), v3(0, c, s), v3(0, -s, c)) end
local function ry(a) local c, s = math.cos(a), math.sin(a) return cf(v3(), v3(c, 0, -s), v3(0, 1, 0), v3(s, 0, c)) end
local function rz(a) local c, s = math.cos(a), math.sin(a) return cf(v3(), v3(c, s, 0), v3(-s, c, 0), v3(0, 0, 1)) end
CFrame = {
	new = function(x, y, z) return cf(typeof(x) == "Vector3" and x or v3(x, y, z), ID[1], ID[2], ID[3]) end,
	Angles = function(x, y, z) return rx(x) * ry(y) * rz(z) end,
	lookAt = function(from, to)
		local back = (from - to).Unit
		local right = Vector3.yAxis:Cross(back).Unit
		return cf(from, right, back:Cross(right), back)
	end,
}
CFrame.fromEulerAnglesYXZ = function(x, y, z) return ry(y) * rx(x) * rz(z) end
CFrame.lookAlong = function(from, dir) return CFrame.lookAt(from, from + dir) end
CFrame.fromEulerAnglesXYZ, CFrame.identity = CFrame.Angles, CFrame.new()
CFrame.fromAxisAngle = function(axis, a)
	local c, s = math.cos(a), math.sin(a)
	local function around(v) return v * c + axis:Cross(v) * s + axis * (axis:Dot(v) * (1 - c)) end
	return cf(v3(), around(ID[1]), around(ID[2]), around(ID[3]))
end
CFrame.fromMatrix = function(p, x, y, z) return cf(p, x, y, z or x:Cross(y)) end

local C3
local function c3(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C3) end
C3 = tagged(class("Color3", {}, {
	Lerp = function(a, b, t) return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end,
	ToHSV = function(s) return 0, 0, math.max(s.R, s.G, s.B) end,
	ToHex = function(s) return ("%02x%02x%02x"):format(s.R * 255, s.G * 255, s.B * 255) end,
}, { __eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end }), "Color3")
Color3 = { new = c3, fromRGB = function(r, g, b) return c3(r / 255, g / 255, b / 255) end, fromHSV = function(_, _, v) return c3(v, v, v) end,
	fromHex = function(h) h = h:gsub("#", "") return c3(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255) end }

local function bag(name)
	local mt = tagged({ __index = {} }, name)
	return function(...) return setmetatable({ ... }, mt) end
end
UDim = { new = bag("UDim") }
local ud2 = bag("UDim2")
UDim2 = { new = ud2, fromScale = function(x, y) return ud2(x, 0, y, 0) end, fromOffset = function(x, y) return ud2(0, x, 0, y) end }
Font = { new = bag("Font"), fromEnum = bag("Font"), fromName = bag("Font") }
Rect = { new = bag("Rect") }
TweenInfo = { new = bag("TweenInfo") }
ColorSequence = { new = bag("ColorSequence") }
NumberSequence = { new = bag("NumberSequence") }
ColorSequenceKeypoint, NumberSequenceKeypoint, NumberRange = ColorSequence, ColorSequence, ColorSequence
RaycastParams, OverlapParams = { new = function() return {} end }, { new = function() return {} end }
Random = { new = function() return { NextInteger = function(_, a, b) return math.random(a, b) end, NextNumber = function(_, a, b) return (a or 0) + math.random() * ((b or 1) - (a or 0)) end } end }

local enums = {}
Enum = setmetatable({}, { __index = function(_, group)
	enums[group] = enums[group] or setmetatable({}, { __index = function(t, k)
		if k == "GetEnumItems" then return function() return {} end end
		local item = { Name = k, Value = 0, EnumType = group }
		rawset(t, k, item)
		return item
	end })
	return enums[group]
end })

---------------------------------------------------------------------------
-- Signals and instances
---------------------------------------------------------------------------
LIVE = 0 -- connections that nobody has disconnected
local function signal()
	local s = { list = {} }
	function s.Connect(_, fn)
		assert(fn, "Connect without a function")
		LIVE += 1
		local c = { fn = fn, Connected = true }
		function c.Disconnect() if c.Connected then c.Connected = false LIVE -= 1 s.list[c] = nil end end
		s.list[c] = true
		return c
	end
	s.Once = s.Connect
	function s.Fire(_, ...)
		local now = {}
		for c in pairs(s.list) do table.insert(now, c) end
		for _, c in ipairs(now) do if c.Connected then c.fn(...) end end
	end
	return s
end
local SIGNALS = {}
for name in ("Activated MouseEnter MouseLeave InputBegan InputChanged InputEnded Focused FocusLost SelectionGained SelectionLost Changed Completed ChildAdded ChildRemoved DescendantAdded AncestryChanged Destroying RenderStepped Heartbeat TouchPinch TouchMoved LastInputTypeChanged PlayerRemoving PlayerAdded CharacterAdded Event OnClientEvent OnServerEvent Triggered GetInstanceAddedSignal"):gmatch("%S+") do SIGNALS[name] = true end
local ISA = {
	PVInstance = { Part = true, MeshPart = true, Model = true }, BasePart = { Part = true, MeshPart = true, WedgePart = true }, GuiButton = { TextButton = true, ImageButton = true },
	GuiObject = { Frame = true, TextButton = true, TextLabel = true, TextBox = true, ImageLabel = true, ImageButton = true, ViewportFrame = true, ScrollingFrame = true },
}
ISA.PVInstance = { Part = true, MeshPart = true, Model = true, WorldModel = true }
local DEFAULT = {
	Size = { Part = function() return v3(4, 1, 2) end, MeshPart = function() return v3(1, 1, 1) end }, 
}
local I = {}
local IM
local function make(className, name)
	local self = setmetatable({ _p = { ClassName = className, Name = name or className, Archivable = true }, _c = {}, _s = {}, _a = {} }, IM)
	local p = self._p
	if ISA.BasePart[className] then p.Size, p.CFrame, p.Transparency, p.Color = v3(1, 1, 1), CFrame.identity, 0, c3(1, 1, 1) end
	if ISA.GuiObject[className] then p.Visible, p.AbsoluteSize, p.AbsolutePosition = true, v2(100, 100), v2() end
	if className == "ScreenGui" then p.Enabled, p.AbsoluteSize, p.AbsolutePosition = true, SCREEN, v2() end
	if className == "Motor6D" or className == "Weld" then p.C0, p.C1, p.Enabled = CFrame.identity, CFrame.identity, true end
	if className == "Attachment" then p.CFrame = CFrame.identity end
	if className == "Camera" then p.CFrame, p.FieldOfView, p.ViewportSize = CFrame.identity, 70, SCREEN end
	if className == "ScrollingFrame" then p.CanvasPosition = v2() end
	if className == "TextButton" or className == "TextBox" or className == "ImageButton" then p.Active = true end
	return self
end
IM = tagged({
	__index = function(self, k)
		if I[k] then return I[k] end
		for _, c in ipairs(self._c) do if c._p.Name == k then return c end end -- children by name, as in the engine
		if SIGNALS[k] then
			self._s[k] = self._s[k] or signal()
			return self._s[k]
		end
		local p = rawget(self, "_p")
		if (k == "Position" or k == "CFrame") and p.CFrame and ISA.BasePart[p.ClassName] then
			local j = p.Joint and p.Joint._p -- carried by what it is joined to
			local cf = if j and not j.Dead and not p.Anchored and j.Part0 then j.Part0.CFrame * j.C0 else p.CFrame
			return if k == "CFrame" then cf else cf.p
		end
		if p[k] ~= nil then return p[k] end
		return nil
	end,
	__newindex = function(self, k, v)
		local p = rawget(self, "_p")
		assert(not p.Dead or k ~= "Parent" or v == nil, "Parent of a destroyed " .. p.ClassName .. " set: " .. p.Name)
		assert(k ~= "Enabled" or not p.ClassName:match("^Frame$") and not p.ClassName:match("^Text") and p.ClassName ~= "ScrollingFrame", "Enabled is not a property of " .. p.ClassName .. " (" .. p.Name .. ")")
		if k == "Parent" then
			local old = p.Parent
			if old then table.remove(old._c, table.find(old._c, self)) end
			p.Parent = v
			if v then table.insert(v._c, self) end
			return
		end
		if k == "Part1" and v then v._p.Joint = self end
		if k == "Position" and ISA.BasePart[p.ClassName] then p.CFrame = CFrame.new(v) * p.CFrame.Rotation return end
		assert(not (ISA.GuiObject[p.ClassName] and (k == "Size" or k == "Position") and typeof(v) ~= "UDim2"), p.Name .. "." .. k .. " is no UDim2")
		assert(not (k:match("Color3$") and typeof(v) ~= "Color3"), p.Name .. "." .. k .. " is no Color3")
		assert(k ~= "Text" or rawtype(v) == "string", p.Name .. ".Text is " .. rawtype(v))
		p[k] = v
		local s = self._s["prop:" .. k]
		if s then s:Fire() end
	end,
	__tostring = function(self) return self._p.Name end,
}, "Instance")
function I.GetChildren(self) return table.clone(self._c) end
function I.GetDescendants(self)
	local out = {}
	local function walk(n) for _, c in ipairs(n._c) do table.insert(out, c) walk(c) end end
	walk(self)
	return out
end
function I.FindFirstChild(self, name, deep)
	for _, c in ipairs(deep and self:GetDescendants() or self._c) do if c.Name == name then return c end end
	return nil
end
function I.FindFirstChildOfClass(self, name) for _, c in ipairs(self._c) do if c.ClassName == name then return c end end return nil end
function I.FindFirstChildWhichIsA(self, name, deep) for _, c in ipairs(deep and self:GetDescendants() or self._c) do if c:IsA(name) then return c end end return nil end
function I.FindFirstAncestorWhichIsA(self, name) local n = self.Parent while n do if n:IsA(name) then return n end n = n.Parent end return nil end
I.FindFirstAncestorOfClass = I.FindFirstAncestorWhichIsA
function I.WaitForChild(self, name) return self:FindFirstChild(name) or error("WaitForChild: " .. name) end
function I.IsA(self, name) local c = self.ClassName return c == name or name == "Instance" or (ISA[name] ~= nil and ISA[name][c] == true) end
function I.IsDescendantOf(self, other) local n = self.Parent while n do if n == other then return true end n = n.Parent end return false end
function I.Destroy(self)
	for _, c in ipairs(self:GetChildren()) do c:Destroy() end
	self.Parent = nil
	for _, s in pairs(self._s) do for c in pairs(s.list) do c.Disconnect() end end
	self._p.Dead = true
end
function I.ClearAllChildren(self) for _, c in ipairs(self:GetChildren()) do c:Destroy() end end
function I.Clone(self)
	local map = {}
	local function copy(n)
		local new = make(n.ClassName)
		for k, v in pairs(n._p) do if k ~= "Parent" then new._p[k] = v end end
		new._a = table.clone(n._a)
		map[n] = new
		for _, c in ipairs(n._c) do copy(c).Parent = new end
		return new
	end
	local out = copy(self)
	for _, new in pairs(map) do for k, v in pairs(new._p) do if k ~= "Parent" and map[v] then new._p[k] = map[v] end end end
	return out
end
function I.Clear() end
function I.GetAttribute(self, k) return self._a[k] end
function I.SetAttribute(self, k, v) self._a[k] = v end
function I.GetPropertyChangedSignal(self, k) local key = "prop:" .. k self._s[key] = self._s[key] or signal() return self._s[key] end
I.GetAttributeChangedSignal = I.GetPropertyChangedSignal
function I.GetBoundingBox(self) return CFrame.identity, v3(4, 5.5, 2) end
function I.GetScale() return 1 end
function I.Fire(self, ...) self.Event:Fire(...) end
Instance = { new = function(name, parent) local i = make(name) if parent then i.Parent = parent end return i end }

---------------------------------------------------------------------------
-- The game, its services, and the module loader
---------------------------------------------------------------------------
SCREEN = v2(1920, 1080)
local SERVICE = {}
local EXTRA = {
	UserInputService = { GetLastInputType = function() return Enum.UserInputType.MouseMovement end, GetFocusedTextBox = function() return nil end, GetMouseLocation = function() return v2() end, TouchEnabled = false, GetStringForKeyCode = function() return "" end },
	GuiService = { GetGuiInset = function() return v2(), v2() end },
	StarterGui = { GetCoreGuiEnabled = function() return true end, SetCoreGuiEnabled = function() end },
	RunService = { IsServer = function() return false end, IsClient = function() return true end, IsStudio = function() return false end },
	CollectionService = { GetTagged = function() return {} end, HasTag = function() return false end, AddTag = function() end, GetInstanceAddedSignal = signal, GetInstanceRemovedSignal = signal },
	TweenService = { Create = function(_, inst, _, goal) return { Completed = signal(), Cancel = function() end, Play = function() for k, v in pairs(goal) do inst[k] = v end end } end },
	TextService = {}, ContentProvider = {}, HttpService = {}, SoundService = {},
	ContextActionService = { BOUND = {}, BindActionAtPriority = function(self, name, fn) self.BOUND[name] = fn end, UnbindAction = function(self, name) self.BOUND[name] = nil end, BindAction = function(self, name, fn) self.BOUND[name] = fn end },
}
game = make("DataModel", "game")
rawset(I, "GetService", function(_, name)
	if not SERVICE[name] then
		SERVICE[name] = make(name)
		for k, v in pairs(EXTRA[name] or {}) do rawset(SERVICE[name], k, v) end
		SERVICE[name].Parent = game
	end
	return SERVICE[name]
end)
workspace = game:GetService("Workspace")
workspace.CurrentCamera = Instance.new("Camera", workspace)
local me = Instance.new("Player", game:GetService("Players"))
rawset(game:GetService("Players"), "LocalPlayer", me)
Instance.new("Folder", me).Name = "PlayerGui"

LATER = {}
task = {
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) table.insert(LATER, { fn, ... }) end,
	delay = function(_, fn, ...) table.insert(LATER, { fn, ... }) end,
	wait = function() return 0 end, cancel = function() end,
}
function settle()
	for _ = 1, 20 do
		local now = LATER
		if #now == 0 then return end
		LATER = {}
		for _, j in ipairs(now) do j[1](table.unpack(j, 2)) end
	end
end
warn = print

local storage = game:GetService("ReplicatedStorage")
local LOADED = {}
MODS = setmetatable({}, { __newindex = function(t, name, fn)
	rawset(t, name, fn)
	Instance.new("ModuleScript", storage).Name = name
end })
function require(module)
	local name = module.Name
	if LOADED[name] == nil then
		script = module
		LOADED[name] = MODS[name]()
	end
	return LOADED[name]
end
