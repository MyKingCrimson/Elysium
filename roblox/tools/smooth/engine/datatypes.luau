-- Roblox's value types for the strict offline engine: wrong argument types stop with an error, as they do in the engine.
-- Needs: nothing. API: a table of libraries (Vector3, CFrame, ...), plus kindOf(value), isNaN(value).
local D = {}
local function kindOf(v)
	local t = type(v)
	if t == "table" then
		local m = getmetatable(v)
		return if m and type(m) == "table" and m.__type then m.__type else "table"
	elseif t == "userdata" then return "userdata" end
	return t
end
D.kindOf = kindOf
local function want(v, kind, n, level)
	if kindOf(v) ~= kind then
		if kind == "number" and type(v) == "string" and tonumber(v) then return end
		error(("invalid argument #%d (%s expected, got %s)"):format(n, kind, if v == nil then "nil" else kindOf(v)), (level or 2) + 1)
	end
end
local function num(v, n, default)
	if v == nil then return default or 0 end
	if type(v) ~= "number" then
		if type(v) == "string" and tonumber(v) then return tonumber(v) end
		error(("invalid argument #%d (number expected, got %s)"):format(n, kindOf(v)), 4)
	end
	return v
end
local function class(name, methods, get, extra)
	local M = extra or {}
	M.__type = name
	M.__index = function(s, k)
		local m = methods[k]
		if m then return m end
		if get then
			local v = get(s, k)
			if v ~= nil then return v end
		end
		error(("%s is not a valid member of %s"):format(tostring(k), name), 2)
	end
	M.__newindex = function(_, k) error(("%s member %s is read-only and cannot be assigned to"):format(name, tostring(k)), 2) end
	return M
end

-- Vector3 / Vector2
local V3, V2
local function v3(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V3) end
local function v2(x, y) return setmetatable({ X = x, Y = y }, V2) end
local sqrt = math.sqrt
local vm = {}
function vm.Dot(a, b) want(b, "Vector3", 1) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function vm.Cross(a, b) want(b, "Vector3", 1) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function vm.Lerp(a, b, t) want(b, "Vector3", 1) want(t, "number", 2) return v3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t) end
function vm.Abs(a) return v3(math.abs(a.X), math.abs(a.Y), math.abs(a.Z)) end
function vm.Floor(a) return v3(math.floor(a.X), math.floor(a.Y), math.floor(a.Z)) end
function vm.Ceil(a) return v3(math.ceil(a.X), math.ceil(a.Y), math.ceil(a.Z)) end
function vm.Sign(a) return v3(math.sign(a.X), math.sign(a.Y), math.sign(a.Z)) end
function vm.Max(a, b) want(b, "Vector3", 1) return v3(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z)) end
function vm.Min(a, b) want(b, "Vector3", 1) return v3(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z)) end
function vm.FuzzyEq(a, b, e) want(b, "Vector3", 1) return (a - b).Magnitude <= (e or 1e-5) * (1 + a.Magnitude) end
function vm.Angle(a, b, axis)
	want(b, "Vector3", 1)
	local ang = math.atan2(vm.Cross(a, b).Magnitude, vm.Dot(a, b))
	return if axis and vm.Dot(vm.Cross(a, b), axis) < 0 then -ang else ang
end
local function arith(name, make, fields)
	local function both(f, op)
		return function(a, b)
			local ka, kb = kindOf(a), kindOf(b)
			if ka == name and kb == name then return f(a, b) end
			error(("attempt to perform arithmetic (%s) on %s and %s"):format(op, ka, kb), 2)
		end
	end
	return both
end
V3 = class("Vector3", vm, function(s, k)
	if k == "Magnitude" or k == "magnitude" then return sqrt(s.X * s.X + s.Y * s.Y + s.Z * s.Z) end
	if k == "Unit" or k == "unit" then local m = sqrt(s.X * s.X + s.Y * s.Y + s.Z * s.Z) return v3(s.X / m, s.Y / m, s.Z / m) end
	if k == "x" then return s.X elseif k == "y" then return s.Y elseif k == "z" then return s.Z end
	return nil
end)
local function bad(op, a, b) error(("attempt to perform arithmetic (%s) on %s and %s"):format(op, kindOf(a), kindOf(b)), 3) end
V3.__add = function(a, b) if getmetatable(a) ~= V3 or getmetatable(b) ~= V3 then bad("add", a, b) end return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V3.__sub = function(a, b) if getmetatable(a) ~= V3 or getmetatable(b) ~= V3 then bad("sub", a, b) end return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V3.__mul = function(a, b)
	if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
	if type(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) end
	if getmetatable(a) ~= V3 or getmetatable(b) ~= V3 then bad("mul", a, b) end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V3.__div = function(a, b)
	if type(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end
	if type(a) == "number" then return v3(a / b.X, a / b.Y, a / b.Z) end
	if getmetatable(a) ~= V3 or getmetatable(b) ~= V3 then bad("div", a, b) end
	return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z)
end
V3.__idiv = function(a, b) local r = a / b return vm.Floor(r) end
V3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
V3.__tostring = function(a) return ("%g, %g, %g"):format(a.X, a.Y, a.Z) end
D.Vector3 = { new = function(x, y, z) return v3(num(x, 1), num(y, 2), num(z, 3)) end, zero = v3(0, 0, 0), one = v3(1, 1, 1), xAxis = v3(1, 0, 0), yAxis = v3(0, 1, 0), zAxis = v3(0, 0, 1) }
D.Vector3.FromNormalId = function(e) local t = { Right = v3(1, 0, 0), Left = v3(-1, 0, 0), Top = v3(0, 1, 0), Bottom = v3(0, -1, 0), Back = v3(0, 0, 1), Front = v3(0, 0, -1) } return t[e.Name] end

local m2 = {}
function m2.Dot(a, b) want(b, "Vector2", 1) return a.X * b.X + a.Y * b.Y end
function m2.Cross(a, b) want(b, "Vector2", 1) return a.X * b.Y - a.Y * b.X end
function m2.Lerp(a, b, t) want(b, "Vector2", 1) want(t, "number", 2) return v2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t) end
function m2.Max(a, b) return v2(math.max(a.X, b.X), math.max(a.Y, b.Y)) end
function m2.Min(a, b) return v2(math.min(a.X, b.X), math.min(a.Y, b.Y)) end
function m2.Abs(a) return v2(math.abs(a.X), math.abs(a.Y)) end
function m2.Floor(a) return v2(math.floor(a.X), math.floor(a.Y)) end
function m2.Ceil(a) return v2(math.ceil(a.X), math.ceil(a.Y)) end
V2 = class("Vector2", m2, function(s, k)
	if k == "Magnitude" then return sqrt(s.X * s.X + s.Y * s.Y) end
	if k == "Unit" then local m = sqrt(s.X * s.X + s.Y * s.Y) return v2(s.X / m, s.Y / m) end
	if k == "x" then return s.X elseif k == "y" then return s.Y end
	return nil
end)
V2.__add = function(a, b) if getmetatable(a) ~= V2 or getmetatable(b) ~= V2 then bad("add", a, b) end return v2(a.X + b.X, a.Y + b.Y) end
V2.__sub = function(a, b) if getmetatable(a) ~= V2 or getmetatable(b) ~= V2 then bad("sub", a, b) end return v2(a.X - b.X, a.Y - b.Y) end
V2.__unm = function(a) return v2(-a.X, -a.Y) end
V2.__mul = function(a, b) if type(b) == "number" then return v2(a.X * b, a.Y * b) elseif type(a) == "number" then return v2(a * b.X, a * b.Y) end if getmetatable(a) ~= V2 or getmetatable(b) ~= V2 then bad("mul", a, b) end return v2(a.X * b.X, a.Y * b.Y) end
V2.__div = function(a, b) if type(b) == "number" then return v2(a.X / b, a.Y / b) elseif type(a) == "number" then return v2(a / b.X, a / b.Y) end if getmetatable(a) ~= V2 or getmetatable(b) ~= V2 then bad("div", a, b) end return v2(a.X / b.X, a.Y / b.Y) end
V2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
V2.__tostring = function(a) return ("%g, %g"):format(a.X, a.Y) end
D.Vector2 = { new = function(x, y) return v2(num(x, 1), num(y, 2)) end, zero = v2(0, 0), one = v2(1, 1), xAxis = v2(1, 0), yAxis = v2(0, 1) }

-- CFrame: p and the three columns
local CF
local function cf(p, x, y, z) return setmetatable({ Position = p, XVector = x, YVector = y, ZVector = z }, CF) end
local X, Y, Z, O = D.Vector3.xAxis, D.Vector3.yAxis, D.Vector3.zAxis, D.Vector3.zero
local function turn(c, v)
	local x, y, z, a, b, d = c.XVector, c.YVector, c.ZVector, v.X, v.Y, v.Z
	return v3(x.X * a + y.X * b + z.X * d, x.Y * a + y.Y * b + z.Y * d, x.Z * a + y.Z * b + z.Z * d)
end
local function back(c, v) -- into c's own axes
	local x, y, z = c.XVector, c.YVector, c.ZVector
	return v3(v.X * x.X + v.Y * x.Y + v.Z * x.Z, v.X * y.X + v.Y * y.Y + v.Z * y.Z, v.X * z.X + v.Y * z.Y + v.Z * z.Z)
end
local function mul(a, b) local p = turn(a, b.Position) local q = a.Position return cf(v3(p.X + q.X, p.Y + q.Y, p.Z + q.Z), turn(a, b.XVector), turn(a, b.YVector), turn(a, b.ZVector)) end
local function inv(c)
	local x, y, z = c.XVector, c.YVector, c.ZVector
	return cf(-back(c, c.Position), v3(x.X, y.X, z.X), v3(x.Y, y.Y, z.Y), v3(x.Z, y.Z, z.Z))
end
local function axisAngle(axis, a)
	local u = axis.Unit
	if axis.Magnitude == 0 then u = X end
	local c, s, t = math.cos(a), math.sin(a), 1 - math.cos(a)
	local x, y, z = u.X, u.Y, u.Z
	return cf(O, v3(t * x * x + c, t * x * y + s * z, t * x * z - s * y), v3(t * x * y - s * z, t * y * y + c, t * y * z + s * x), v3(t * x * z + s * y, t * y * z - s * x, t * z * z + c))
end
local function toAxisAngle(c)
	local m00, m11, m22 = c.XVector.X, c.YVector.Y, c.ZVector.Z
	local ang = math.acos(math.clamp((m00 + m11 + m22 - 1) / 2, -1, 1))
	if ang < 1e-5 then return X, 0 end
	local v = v3(c.YVector.Z - c.ZVector.Y, c.ZVector.X - c.XVector.Z, c.XVector.Y - c.YVector.X)
	if v.Magnitude < 1e-6 then
		local x = sqrt(math.max(0, (m00 + 1) / 2)) local y = sqrt(math.max(0, (m11 + 1) / 2)) local z = sqrt(math.max(0, (m22 + 1) / 2))
		if x >= y and x >= z then y = if c.YVector.X < 0 then -y else y z = if c.ZVector.X < 0 then -z else z elseif y >= z then x = if c.YVector.X < 0 then -x else x z = if c.ZVector.Y < 0 then -z else z else x = if c.ZVector.X < 0 then -x else x y = if c.ZVector.Y < 0 then -y else y end
		return v3(x, y, z).Unit, math.pi
	end
	return v.Unit, ang
end
local cm = {}
function cm.Inverse(a) return inv(a) end
function cm.ToWorldSpace(a, ...) local o = {} for i, b in { ... } do want(b, "CFrame", i) o[i] = mul(a, b) end return table.unpack(o) end
function cm.ToObjectSpace(a, ...) local n, o = inv(a), {} for i, b in { ... } do want(b, "CFrame", i) o[i] = mul(n, b) end return table.unpack(o) end
function cm.PointToWorldSpace(a, v) want(v, "Vector3", 1) return turn(a, v) + a.Position end
function cm.PointToObjectSpace(a, v) want(v, "Vector3", 1) return back(a, v - a.Position) end
function cm.VectorToWorldSpace(a, v) want(v, "Vector3", 1) return turn(a, v) end
function cm.VectorToObjectSpace(a, v) want(v, "Vector3", 1) return back(a, v) end
function cm.Lerp(a, b, t)
	want(b, "CFrame", 1) want(t, "number", 2)
	local axis, ang = toAxisAngle(mul(inv(a), b))
	local r = axisAngle(axis, ang * t)
	local q = mul(cf(O, a.XVector, a.YVector, a.ZVector), r)
	return cf(vm.Lerp(a.Position, b.Position, t), q.XVector, q.YVector, q.ZVector)
end
function cm.ToAxisAngle(a) return toAxisAngle(a) end
function cm.Orthonormalize(a) local x = a.XVector.Unit local z = vm.Cross(x, a.YVector).Unit return cf(a.Position, x, vm.Cross(z, x), z) end
function cm.GetComponents(a) local p, x, y, z = a.Position, a.XVector, a.YVector, a.ZVector return p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z end
cm.components = cm.GetComponents
function cm.ToEulerAnglesXYZ(a) -- R = Rx*Ry*Rz
	local m02 = a.ZVector.X
	local y = math.asin(math.clamp(m02, -1, 1))
	if math.abs(m02) < 0.999999 then return math.atan2(-a.ZVector.Y, a.ZVector.Z), y, math.atan2(-a.YVector.X, a.XVector.X) end
	return math.atan2(a.YVector.Z, a.YVector.Y), y, 0
end
function cm.ToEulerAnglesYXZ(a) -- R = Ry*Rx*Rz
	local m12 = a.ZVector.Y
	local x = math.asin(math.clamp(-m12, -1, 1))
	if math.abs(m12) < 0.999999 then return x, math.atan2(a.ZVector.X, a.ZVector.Z), math.atan2(a.XVector.Y, a.YVector.Y) end
	return x, math.atan2(-a.XVector.Z, a.XVector.X), 0
end
cm.ToOrientation = cm.ToEulerAnglesYXZ
function cm.FuzzyEq(a, b, e) return vm.FuzzyEq(a.Position, b.Position, e) and vm.FuzzyEq(a.XVector, b.XVector, e) and vm.FuzzyEq(a.YVector, b.YVector, e) end
function cm.AngleBetween(a, b) local _, t = toAxisAngle(mul(inv(a), b)) return t end
CF = class("CFrame", cm, function(s, k)
	if k == "LookVector" then return -s.ZVector elseif k == "RightVector" then return s.XVector elseif k == "UpVector" then return s.YVector end
	if k == "Rotation" then return cf(O, s.XVector, s.YVector, s.ZVector) end
	if k == "X" or k == "Y" or k == "Z" then return s.Position[k] end
	if k == "p" then return s.Position end
	return nil
end)
CF.__mul = function(a, b)
	if getmetatable(a) ~= CF then bad("mul", a, b) end
	local m = getmetatable(b)
	if m == CF then return mul(a, b) elseif m == V3 then return turn(a, b) + a.Position end
	return bad("mul", a, b)
end
CF.__add = function(a, v) if getmetatable(a) ~= CF or getmetatable(v) ~= V3 then bad("add", a, v) end return cf(a.Position + v, a.XVector, a.YVector, a.ZVector) end
CF.__sub = function(a, v) if getmetatable(a) ~= CF or getmetatable(v) ~= V3 then bad("sub", a, v) end return cf(a.Position - v, a.XVector, a.YVector, a.ZVector) end
CF.__eq = function(a, b) return a.Position == b.Position and a.XVector == b.XVector and a.YVector == b.YVector and a.ZVector == b.ZVector end
CF.__tostring = function(a) local o = { cm.GetComponents(a) } for i, v in o do o[i] = ("%g"):format(v) end return table.concat(o, ", ") end
local C = {}
D.CFrame = C
C.identity = cf(O, X, Y, Z)
local function lookAt(a, b, up)
	local z = (a - b)
	if z.Magnitude < 1e-9 then return cf(a, X, Y, Z) end
	z = z.Unit
	local x = vm.Cross(up or Y, z)
	x = if x.Magnitude < 1e-5 then (if math.abs(z.Y) > 0.99 then vm.Cross(v3(0, 0, if z.Y > 0 then 1 else -1), z).Unit else X) else x.Unit
	return cf(a, x, vm.Cross(z, x), z)
end
function C.new(a, b, c, ...)
	local k = kindOf(a)
	local n = select("#", ...)
	if a == nil then return C.identity end
	if k == "Vector3" then
		if b == nil then return cf(a, X, Y, Z) end
		want(b, "Vector3", 2) return lookAt(a, b)
	end
	local p = v3(num(a, 1), num(b, 2), num(c, 3))
	if b == nil or c == nil then error("Invalid number of arguments: " .. (if b == nil then 1 else 2), 2) end
	if n == 0 then return cf(p, X, Y, Z) end
	local r = { ... }
	if n == 4 then
		local x, y, z, w = r[1], r[2], r[3], r[4]
		local m = sqrt(x * x + y * y + z * z + w * w) x /= m y /= m z /= m w /= m
		return cf(p, v3(1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w)), v3(2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w)), v3(2 * (x * z + y * w), 2 * (y * z - x * w), 1 - 2 * (x * x + y * y)))
	elseif n == 9 then
		for i, v in r do want(v, "number", i + 3) end
		return cf(p, v3(r[1], r[4], r[7]), v3(r[2], r[5], r[8]), v3(r[3], r[6], r[9]))
	end
	error("Invalid number of arguments: " .. (n + 3), 2)
end
function C.lookAt(a, b, up) want(a, "Vector3", 1) want(b, "Vector3", 2) if up ~= nil then want(up, "Vector3", 3) end return lookAt(a, b, up) end
function C.lookAlong(a, d, up) want(a, "Vector3", 1) want(d, "Vector3", 2) if up ~= nil then want(up, "Vector3", 3) end return lookAt(a, a + d, up) end
function C.fromMatrix(p, x, y, z) want(p, "Vector3", 1) want(x, "Vector3", 2) want(y, "Vector3", 3) if z ~= nil then want(z, "Vector3", 4) end return cf(p, x, y, z or vm.Cross(x, y).Unit) end
function C.fromAxisAngle(v, r) want(v, "Vector3", 1) want(r, "number", 2) return axisAngle(v, r) end
function C.fromEulerAnglesXYZ(x, y, z) return mul(mul(axisAngle(X, num(x, 1)), axisAngle(Y, num(y, 2))), axisAngle(Z, num(z, 3))) end
C.Angles = C.fromEulerAnglesXYZ
function C.fromEulerAnglesYXZ(x, y, z) return mul(mul(axisAngle(Y, num(y, 2)), axisAngle(X, num(x, 1))), axisAngle(Z, num(z, 3))) end
C.fromOrientation = C.fromEulerAnglesYXZ
function C.fromRotationBetweenVectors(a, b)
	want(a, "Vector3", 1) want(b, "Vector3", 2)
	local c = vm.Cross(a, b)
	if c.Magnitude < 1e-7 then return if vm.Dot(a, b) >= 0 then C.identity else axisAngle(if math.abs(a.X) < 0.9 * a.Magnitude then vm.Cross(a, X) else vm.Cross(a, Y), math.pi) end
	return axisAngle(c, math.atan2(c.Magnitude, vm.Dot(a, b)))
end

-- colours
local C3
local function c3(r, g, b) return setmetatable({ R = r, G = g, B = b }, C3) end
local km = {}
function km.Lerp(a, b, t) want(b, "Color3", 1) want(t, "number", 2) return c3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
function km.ToHSV(c)
	local hi, lo = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
	local d = hi - lo
	local h = if d == 0 then 0 elseif hi == c.R then ((c.G - c.B) / d) % 6 elseif hi == c.G then (c.B - c.R) / d + 2 else (c.R - c.G) / d + 4
	return h / 6, if hi == 0 then 0 else d / hi, hi
end
function km.ToHex(c) local function b(x) return math.clamp(math.round(x * 255), 0, 255) end return ("%02x%02x%02x"):format(b(c.R), b(c.G), b(c.B)) end
C3 = class("Color3", km, function(s, k) if k == "r" then return s.R elseif k == "g" then return s.G elseif k == "b" then return s.B end return nil end)
C3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
C3.__tostring = function(a) return ("%g, %g, %g"):format(a.R, a.G, a.B) end
D.Color3 = {
	new = function(r, g, b) return c3(num(r, 1), num(g, 2), num(b, 3)) end,
	fromRGB = function(r, g, b) return c3(num(r, 1) / 255, num(g, 2) / 255, num(b, 3) / 255) end,
	fromHSV = function(h, s, v) want(h, "number", 1) want(s, "number", 2) want(v, "number", 3) local function f(n) local k = (n + h * 6) % 6 return v - v * s * math.max(0, math.min(k, 4 - k, 1)) end return c3(f(5), f(3), f(1)) end,
	fromHex = function(s)
		want(s, "string", 1)
		local h = s:gsub("^#", "")
		if #h == 3 then h = h:gsub(".", "%0%0") end
		if #h ~= 6 or h:find("%X") then error("Unable to convert characters to hex value", 2) end
		return c3(tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255)
	end,
}
local BC = class("BrickColor", {}, nil) BC.__eq = function(a, b) return a.Number == b.Number end BC.__tostring = function(a) return a.Name end
local function brick(a) return setmetatable({ Name = if type(a) == "string" then a else "Medium stone grey", Number = if type(a) == "number" then a else 194, Color = c3(0.64, 0.64, 0.65) }, BC) end
D.BrickColor = { new = brick, random = brick, palette = brick, White = brick, Gray = brick, Black = brick, Red = brick, Yellow = brick, Green = brick, Blue = brick }

-- plain records
local function record(name, fields, more)
	local M = class(name, more or {}, nil)
	local index, has = M.__index, {}
	for _, f in fields do has[f] = true end
	M.__index = function(s, k) if has[k] then return nil end return index(s, k) end
	M.__eq = function(a, b) for _, f in fields do if a[f] ~= b[f] then return false end end return true end
	M.__tostring = function(a) local o = {} for i, f in fields do o[i] = tostring(rawget(a, f)) end return table.concat(o, ", ") end
	return function(...) local t = {} for i, f in fields do t[f] = (select(i, ...)) end return setmetatable(t, M) end, M
end
local ud, UDm = record("UDim", { "Scale", "Offset" })
UDm.__add = function(a, b) return ud(a.Scale + b.Scale, a.Offset + b.Offset) end UDm.__sub = function(a, b) return ud(a.Scale - b.Scale, a.Offset - b.Offset) end
D.UDim = { new = function(s, o) return ud(num(s, 1), num(o, 2)) end }
local um = {}
local ud2, U2 = record("UDim2", { "X", "Y" }, um)
function um.Lerp(a, b, t) want(b, "UDim2", 1) want(t, "number", 2) local function l(p, q) return ud(p.Scale + (q.Scale - p.Scale) * t, p.Offset + (q.Offset - p.Offset) * t) end return ud2(l(a.X, b.X), l(a.Y, b.Y)) end
U2.__index = function(s, k) if um[k] then return um[k] end if k == "Width" then return s.X elseif k == "Height" then return s.Y end error(tostring(k) .. " is not a valid member of UDim2", 2) end
U2.__add = function(a, b) if getmetatable(a) ~= U2 or getmetatable(b) ~= U2 then bad("add", a, b) end return ud2(a.X + b.X, a.Y + b.Y) end
U2.__sub = function(a, b) if getmetatable(a) ~= U2 or getmetatable(b) ~= U2 then bad("sub", a, b) end return ud2(a.X - b.X, a.Y - b.Y) end
D.UDim2 = {
	new = function(a, b, c, d)
		if kindOf(a) == "UDim" then return ud2(a, b or ud(0, 0)) end
		return ud2(ud(num(a, 1), num(b, 2)), ud(num(c, 3), num(d, 4)))
	end,
	fromScale = function(x, y) return ud2(ud(num(x, 1), 0), ud(num(y, 2), 0)) end,
	fromOffset = function(x, y) return ud2(ud(0, num(x, 1)), ud(0, num(y, 2))) end,
}
local nr = record("NumberRange", { "Min", "Max" })
D.NumberRange = { new = function(a, b) want(a, "number", 1) b = b or a want(b, "number", 2) if b < a then error("NumberRange: invalid range", 2) end return nr(a, b) end }
local rect, RM = record("Rect", { "Min", "Max" })
RM.__index = function(s, k) if k == "Width" then return s.Max.X - s.Min.X elseif k == "Height" then return s.Max.Y - s.Min.Y end error(tostring(k) .. " is not a valid member of Rect", 2) end
D.Rect = { new = function(a, b, c, d) if kindOf(a) == "Vector2" then return rect(a, b) end return rect(v2(num(a, 1), num(b, 2)), v2(num(c, 3), num(d, 4))) end }
local nk, ck = record("NumberSequenceKeypoint", { "Time", "Value", "Envelope" }), record("ColorSequenceKeypoint", { "Time", "Value" })
D.NumberSequenceKeypoint = { new = function(t, v, e) want(t, "number", 1) want(v, "number", 2) return nk(t, v, e or 0) end }
D.ColorSequenceKeypoint = { new = function(t, v) want(t, "number", 1) want(v, "Color3", 2) return ck(t, v) end }
local function sequence(name, make, kind, point)
	return { new = function(a, b)
		if type(a) == "table" and kindOf(a) == "table" then
			if #a < 2 then error(name .. ": requires at least 2 keypoints", 2) end
			if #a > 20 then error(name .. ": requires at most 20 keypoints", 2) end
			for i, k in a do
				if kindOf(k) ~= name .. "Keypoint" then error(name .. ".new(): table must be an array of keypoints", 2) end
				if i > 1 and k.Time < a[i - 1].Time then error(name .. ": all keypoints must be ordered by time", 2) end
			end
			if a[1].Time ~= 0 then error(name .. " must start at time=0.0", 2) end
			if math.abs(a[#a].Time - 1) > 1e-4 then error(name .. " must end at time=1.0", 2) end
			return make(table.clone(a))
		end
		want(a, kind, 1) if b ~= nil then want(b, kind, 2) end
		return make({ point(0, a, 0), point(1, if b == nil then a else b, 0) })
	end }
end
D.NumberSequence = sequence("NumberSequence", (record("NumberSequence", { "Keypoints" })), "number", nk)
D.ColorSequence = sequence("ColorSequence", (record("ColorSequence", { "Keypoints" })), "Color3", ck)
local ti = record("TweenInfo", { "Time", "EasingStyle", "EasingDirection", "RepeatCount", "Reverses", "DelayTime" })
D.TweenInfo = { new = function(t, s, d, r, v, w)
	t = num(t, 1, 1)
	if s ~= nil then want(s, "EnumItem", 2) if tostring(s.EnumType) ~= "EasingStyle" then error("TweenInfo.new: EasingStyle expected", 2) end end
	if d ~= nil then want(d, "EnumItem", 3) if tostring(d.EnumType) ~= "EasingDirection" then error("TweenInfo.new: EasingDirection expected", 2) end end
	if r ~= nil then want(r, "number", 4) end if v ~= nil then want(v, "boolean", 5) end if w ~= nil then want(w, "number", 6) end
	return ti(t, s, d, r or 0, v or false, w or 0)
end }
local pp = record("PhysicalProperties", { "Density", "Friction", "Elasticity", "FrictionWeight", "ElasticityWeight" })
D.PhysicalProperties = { new = function(a, b, c, d, e) return pp(if type(a) == "number" then a else 1, b or 0.3, c or 0.5, d or 1, e or 1) end }
local region = record("Region3", { "CFrame", "Size" }, { ExpandToGrid = function(s) return s end })
D.Region3 = { new = function(a, b) want(a, "Vector3", 1) want(b, "Vector3", 2) return region(C.new((a + b) / 2), b - a) end }
local ray = record("Ray", { "Origin", "Direction" })
D.Ray = { new = ray }
local face = record("Font", { "Family", "Weight", "Style" })
D.Font = { new = function(f, w, s) want(f, "string", 1) if w ~= nil then want(w, "EnumItem", 2) end return face(f, w, s) end, fromEnum = function(e) want(e, "EnumItem", 1) return face("rbxasset://fonts/families/" .. e.Name .. ".json") end, fromName = function(n, w, s) want(n, "string", 1) return face(n, w, s) end, fromId = function(n, w, s) return face("rbxassetid://" .. n, w, s) end }
local content = record("Content", { "SourceType", "Uri", "Object" })
D.Content = { none = content("None"), fromUri = function(u) want(u, "string", 1) return content("Uri", u) end, fromAssetId = function(n) return content("Uri", "rbxassetid://" .. n) end,
	fromObject = function(o) if kindOf(o) ~= "Instance" and kindOf(o) ~= "Object" then error("Content.fromObject: Object expected, got " .. kindOf(o), 2) end return content("Object", nil, o) end }
local function params(name, fields)
	local M = { __type = name }
	M.__index = function(s, k)
		if k == "AddToFilter" and fields.FilterDescendantsInstances then return function(self, x) for _, i in (if kindOf(x) == "table" then x else { x }) do want(i, "Instance", 1) local f = table.clone(self.FilterDescendantsInstances) table.insert(f, i) self.v.FilterDescendantsInstances = f end end end
		if fields[k] == nil then error(("%s is not a valid member of %s"):format(tostring(k), name), 2) end
		return rawget(s, "v")[k]
	end
	M.__newindex = function(s, k, v)
		local d = fields[k]
		if d == nil then error(("%s is not a valid member of %s"):format(tostring(k), name), 2) end
		if kindOf(v) ~= kindOf(d) then error(("Unable to assign property %s. %s expected, got %s"):format(k, kindOf(d), kindOf(v)), 2) end
		if k == "FilterDescendantsInstances" then for i, x in v do if kindOf(x) ~= "Instance" then error("FilterDescendantsInstances: entry " .. tostring(i) .. " is " .. kindOf(x), 2) end end v = table.clone(v) end
		rawget(s, "v")[k] = v
	end
	return { new = function() return setmetatable({ v = table.clone(fields) }, M) end }
end
function D.withEnums(Enum)
	D.RaycastParams = params("RaycastParams", { FilterDescendantsInstances = {}, FilterType = Enum.RaycastFilterType.Exclude, IgnoreWater = false, CollisionGroup = "Default", RespectCanCollide = false, BruteForceAllSlow = false })
	D.OverlapParams = params("OverlapParams", { FilterDescendantsInstances = {}, FilterType = Enum.RaycastFilterType.Exclude, MaxParts = 0, CollisionGroup = "Default", Tolerance = 0, RespectCanCollide = false, BruteForceAllSlow = false })
end
-- Random: a small generator, the same numbers every run
local rm = {}
local RA
local function step(s) rawset(s, "s", (rawget(s, "s") * 1103515245 + 12345) % 2147483648) return rawget(s, "s") / 2147483648 end
function rm.NextNumber(s, a, b) if a ~= nil then want(a, "number", 1) want(b, "number", 2) return a + (b - a) * step(s) end return step(s) end
function rm.NextInteger(s, a, b) want(a, "number", 1) want(b, "number", 2) a, b = math.floor(a), math.floor(b) if b < a then error("invalid argument #2 to 'NextInteger' (interval is empty)", 2) end return a + math.min(b - a, math.floor(step(s) * (b - a + 1))) end
function rm.NextUnitVector(s) return v3(step(s) - 0.5, step(s) - 0.5, step(s) - 0.5).Unit end
function rm.Shuffle(s, t) want(t, "table", 1) for i = #t, 2, -1 do local j = rm.NextInteger(s, 1, i) t[i], t[j] = t[j], t[i] end end
function rm.Clone(s) return setmetatable({ s = rawget(s, "s") }, RA) end
RA = class("Random", rm)
D.Random = { new = function(seed) if seed ~= nil then want(seed, "number", 1) end return setmetatable({ s = math.floor(math.abs((seed or 7) * 2654435.761)) % 2147483648 }, RA) end }
local dm = {}
local date = record("DateTime", { "UnixTimestamp", "UnixTimestampMillis" }, dm)
function dm.ToUniversalTime(s) return os.date("!*t", s.UnixTimestamp) end dm.ToLocalTime = dm.ToUniversalTime
function dm.ToIsoDate(s) return os.date("!%Y-%m-%dT%H:%M:%SZ", s.UnixTimestamp) end
function dm.FormatUniversalTime(s) return dm.ToIsoDate(s) end dm.FormatLocalTime = dm.FormatUniversalTime
D.DateTime = { now = function() local t = os.time() return date(t, t * 1000) end, fromUnixTimestamp = function(t) return date(t, t * 1000) end }
function D.isNaN(v)
	local k = kindOf(v)
	if k == "number" then return v ~= v elseif k == "Vector3" then return v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z elseif k == "Vector2" then return v.X ~= v.X or v.Y ~= v.Y
	elseif k == "CFrame" then return D.isNaN(v.Position) or D.isNaN(v.XVector) or D.isNaN(v.YVector) or D.isNaN(v.ZVector) elseif k == "Color3" then return v.R ~= v.R or v.G ~= v.G or v.B ~= v.B end
	return false
end
return D
