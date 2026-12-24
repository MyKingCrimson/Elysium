-- Just enough of Roblox to run SigilFX in the Luau CLI: instances are tables that refuse unknown reads only where it matters.
local clock = 0
local V3, V2, CF, C3 = {}, {}, {}, {}
V3.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
	if k == "Unit" then return v / v.Magnitude end
	return V3[k]
end
local function vec(x, y, z) assert(x == x and y == y and z == z, "NaN vector") return setmetatable({ X = x, Y = y, Z = z }, V3) end
V3.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__mul = function(a, b) if type(a) == "number" then a, b = b, a end return vec(a.X * b, a.Y * b, a.Z * b) end
V3.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
V3.Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
V3.Lerp = function(a, b, t) return a + (b - a) * t end
local Vector3 = { new = function(x, y, z) return vec(x or 0, y or 0, z or 0) end, zero = vec(0, 0, 0) }
V2.__mul = function(a, b) return setmetatable({ X = a.X * b, Y = a.Y * b }, V2) end
local Vector2 = { new = function(x, y) return setmetatable({ X = x, Y = y }, V2) end }
local function frame(p) return setmetatable({ Position = p, RightVector = vec(1, 0, 0), UpVector = vec(0, 1, 0), LookVector = vec(0, 0, -1) }, CF) end
CF.__index = function(c, k) if k == "Rotation" then return frame(vec(0, 0, 0)) end end
CF.__mul = function(a, b) if getmetatable(b) == V3 then return a.Position + b end return frame(a.Position + b.Position) end
local CFrame = { new = function(x, y, z) return frame(if type(x) == "table" then x else vec(x or 0, y or 0, z or 0)) end, Angles = function() return frame(vec(0, 0, 0)) end }
C3.__index = C3
local function rgb(r, g, b) return setmetatable({ R = r, G = g, B = b }, C3) end
C3.Lerp = function(a, b, t) return rgb(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
local Color3 = { new = function(r, g, b) return rgb(r or 0, g or 0, b or 0) end, fromRGB = function(r, g, b) return rgb(r / 255, g / 255, b / 255) end }
local any = { new = function(...) return { ... } end, fromScale = function(x, y) assert(x == x and y == y, "NaN size") return { x, y } end }
local UDim2, NumberSequence, NumberSequenceKeypoint, ColorSequence, NumberRange = any, any, any, any, any
local Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
local Inst = {}
local made = 0
Inst.__index = function(self, k)
	if k == "Parent" then return rawget(self, "_parent") end
	return Inst[k]
end
Inst.__newindex = function(self, k, v)
	if k == "Parent" then
		local old = rawget(self, "_parent")
		if old then table.remove(old._kids, table.find(old._kids, self)) end
		rawset(self, "_parent", v)
		if v then table.insert(v._kids, self) end
	else
		if k == "Transparency" and type(v) == "number" or k == "ImageTransparency" then assert(v >= -1e-6 and v <= 1 + 1e-6, k .. " out of range " .. v) end
		if k == "CFrame" then rawset(self, "Position", v.Position) end
		rawset(self, k, v)
	end
end
function Inst:FindFirstChild(name) for _, kid in self._kids do if kid.Name == name then return kid end end return nil end
function Inst:Clear() end
function Inst:Emit(n) assert(n >= 0) end
function Inst:Destroy() self.Parent = nil end
local Instance = { new = function(class) made += 1 return setmetatable({ _kids = {}, ClassName = class, Name = class }, Inst) end }
local os = { clock = function() return clock end }
local workspace = { CurrentCamera = { CFrame = CFrame.new(0, 3, 12) }, BulkMoveTo = function(_, parts, frames)
	assert(#parts == #frames, "BulkMoveTo lists differ")
	for i, p in parts do p.CFrame = frames[i] end
end }
