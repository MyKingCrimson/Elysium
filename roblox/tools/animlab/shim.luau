-- Stand-ins for the Roblox types and services the animation modules touch, so the
-- real game code (Locomotion, Clips, Movesets ...) runs in the Luau command line.
--!nocheck
local V, C = {}, {}
local sqrt, sin, cos, abs = math.sqrt, math.sin, math.cos, math.abs
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
Vector3 = { new = v3 }
local VM = {}
function VM.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function VM.Cross(a, b) return v3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function VM.Lerp(a, b, t) return v3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t) end
function VM.Angle(a, b, axis)
	local c = VM.Cross(a, b)
	local angle = math.atan2(sqrt(VM.Dot(c, c)), VM.Dot(a, b))
	return if axis and VM.Dot(c, axis) < 0 then -angle else angle
end
V.__index = function(a, k)
	if k == "Magnitude" then return sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z) end
	if k == "Unit" then local m = sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z) return v3(a.X / m, a.Y / m, a.Z / m) end
	return VM[k]
end
V.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V.__mul = function(a, b)
	if type(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b)
	if type(b) ~= "number" then return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end
	return v3(a.X / b, a.Y / b, a.Z / b)
end
V.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
Vector3.zero, Vector3.xAxis, Vector3.yAxis, Vector3.zAxis, Vector3.one = v3(), v3(1), v3(0, 1), v3(0, 0, 1), v3(1, 1, 1)
Vector2 = { new = function(x, y) return { X = x, Y = y } end }

-- CFrame: p + 3x3 rows
local function cf(x, y, z, a, b, c, d, e, f, g, h, i)
	return setmetatable({ X = x, Y = y, Z = z, a = a, b = b, c = c, d = d, e = e, f = f, g = g, h = h, i = i }, C)
end
CFrame = {}
function CFrame.new(x, y, z, a, b, c, d) -- a, b, c, d: a quaternion, of any length
	if type(x) == "table" then x, y, z = x.X, x.Y, x.Z end
	if d then
		local s = 2 / (a * a + b * b + c * c + d * d)
		return cf(x, y, z, 1 - s * (b * b + c * c), s * (a * b - c * d), s * (a * c + b * d), s * (a * b + c * d), 1 - s * (a * a + c * c), s * (b * c - a * d), s * (a * c - b * d), s * (b * c + a * d), 1 - s * (a * a + b * b))
	end
	return cf(x or 0, y or 0, z or 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
end
CFrame.identity = CFrame.new()
function CFrame.fromMatrix(p, x, y, z)
	z = z or VM.Cross(x, y).Unit
	return cf(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end
local function mul(p, q)
	return cf(p.a * q.X + p.b * q.Y + p.c * q.Z + p.X, p.d * q.X + p.e * q.Y + p.f * q.Z + p.Y, p.g * q.X + p.h * q.Y + p.i * q.Z + p.Z,
		p.a * q.a + p.b * q.d + p.c * q.g, p.a * q.b + p.b * q.e + p.c * q.h, p.a * q.c + p.b * q.f + p.c * q.i,
		p.d * q.a + p.e * q.d + p.f * q.g, p.d * q.b + p.e * q.e + p.f * q.h, p.d * q.c + p.e * q.f + p.f * q.i,
		p.g * q.a + p.h * q.d + p.i * q.g, p.g * q.b + p.h * q.e + p.i * q.h, p.g * q.c + p.h * q.f + p.i * q.i)
end
function CFrame.Angles(x, y, z) -- Rx * Ry * Rz, as Roblox does
	local cx, sx, cy, sy, cz, sz = cos(x), sin(x), cos(y), sin(y), cos(z), sin(z)
	return cf(0, 0, 0, cy * cz, -cy * sz, sy, cx * sz + sx * sy * cz, cx * cz - sx * sy * sz, -sx * cy, sx * sz - cx * sy * cz, sx * cz + cx * sy * sz, cx * cy)
end
function CFrame.fromAxisAngle(u, t)
	local c, s = cos(t), sin(t) local k = 1 - c local x, y, z = u.X, u.Y, u.Z
	return cf(0, 0, 0, c + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, c + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, c + z * z * k)
end
local CM = {}
function CM.Inverse(m)
	return cf(-(m.a * m.X + m.d * m.Y + m.g * m.Z), -(m.b * m.X + m.e * m.Y + m.h * m.Z), -(m.c * m.X + m.f * m.Y + m.i * m.Z), m.a, m.d, m.g, m.b, m.e, m.h, m.c, m.f, m.i)
end
function CM.ToObjectSpace(m, o) return mul(CM.Inverse(m), o) end
function CM.VectorToWorldSpace(m, v) return v3(m.a * v.X + m.b * v.Y + m.c * v.Z, m.d * v.X + m.e * v.Y + m.f * v.Z, m.g * v.X + m.h * v.Y + m.i * v.Z) end
function CM.VectorToObjectSpace(m, v) return v3(m.a * v.X + m.d * v.Y + m.g * v.Z, m.b * v.X + m.e * v.Y + m.h * v.Z, m.c * v.X + m.f * v.Y + m.i * v.Z) end
function CM.PointToWorldSpace(m, v) return CM.VectorToWorldSpace(m, v) + m.Position end
function CM.PointToObjectSpace(m, v) return CM.VectorToObjectSpace(m, v - m.Position) end
function CM.ToEulerAnglesXYZ(m) return math.atan2(-m.f, m.i), math.asin(math.clamp(m.c, -1, 1)), math.atan2(-m.b, m.a) end
function CM.ToEulerAnglesYXZ(m) return math.asin(math.clamp(-m.f, -1, 1)), math.atan2(m.c, m.i), math.atan2(m.d, m.e) end
function CM.ToAxisAngle(m) -- the axis only away from half turns
	local t = math.acos(math.clamp((m.a + m.e + m.i - 1) / 2, -1, 1))
	local v = v3(m.h - m.f, m.c - m.g, m.d - m.b)
	return v.Magnitude > 1e-6 and v.Unit or v3(1, 0, 0), t
end
local function quat(m)
	local t = m.a + m.e + m.i
	if t > 0 then local s = sqrt(t + 1) * 2 return 0.25 * s, (m.h - m.f) / s, (m.c - m.g) / s, (m.d - m.b) / s end
	if m.a > m.e and m.a > m.i then local s = sqrt(1 + m.a - m.e - m.i) * 2 return (m.h - m.f) / s, 0.25 * s, (m.b + m.d) / s, (m.c + m.g) / s end
	if m.e > m.i then local s = sqrt(1 + m.e - m.a - m.i) * 2 return (m.c - m.g) / s, (m.b + m.d) / s, 0.25 * s, (m.f + m.h) / s end
	local s = sqrt(1 + m.i - m.a - m.e) * 2 return (m.d - m.b) / s, (m.c + m.g) / s, (m.f + m.h) / s, 0.25 * s
end
QuatOf = quat
function CM.Lerp(p, q, t)
	local w0, x0, y0, z0 = quat(p) local w1, x1, y1, z1 = quat(q)
	local d = w0 * w1 + x0 * x1 + y0 * y1 + z0 * z1
	if d < 0 then w1, x1, y1, z1, d = -w1, -x1, -y1, -z1, -d end
	local a, b = 1 - t, t
	if d < 0.9995 then local th = math.acos(d) a, b = sin((1 - t) * th) / sin(th), sin(t * th) / sin(th) end
	local w, x, y, z = w0 * a + w1 * b, x0 * a + x1 * b, y0 * a + y1 * b, z0 * a + z1 * b
	local n = sqrt(w * w + x * x + y * y + z * z) w, x, y, z = w / n, x / n, y / n, z / n
	return cf(p.X + (q.X - p.X) * t, p.Y + (q.Y - p.Y) * t, p.Z + (q.Z - p.Z) * t,
		1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y), 2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x), 2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y))
end
C.__index = function(m, k)
	if k == "Position" then return v3(m.X, m.Y, m.Z) end
	if k == "Rotation" then return cf(0, 0, 0, m.a, m.b, m.c, m.d, m.e, m.f, m.g, m.h, m.i) end
	if k == "RightVector" then return v3(m.a, m.d, m.g) end
	if k == "UpVector" then return v3(m.b, m.e, m.h) end
	if k == "LookVector" then return v3(-m.c, -m.f, -m.i) end
	return CM[k]
end
C.__mul = function(p, q) if q.a then return mul(p, q) end return CM.PointToWorldSpace(p, q) end
C.__add = function(p, v) local o = mul(p, CFrame.identity) o.X += v.X o.Y += v.Y o.Z += v.Z return o end
C.__sub = function(p, v) return p + v * -1 end

local function col(r, g, b) return { r = r, g = g, b = b, hex = string.format("#%02x%02x%02x", r, g, b), Lerp = function(a, o, t) return Color3.fromRGB(a.r + (o.r - a.r) * t, a.g + (o.g - a.g) * t, a.b + (o.b - a.b) * t) end } end
Color3 = { fromRGB = function(r, g, b) return col(math.floor(r), math.floor(g), math.floor(b)) end,
	fromHex = function(h) return col(tonumber(string.sub(h, 2, 3), 16), tonumber(string.sub(h, 4, 5), 16), tonumber(string.sub(h, 6, 7), 16)) end }
local EN = setmetatable({}, { __index = function(t, k) return { Name = k } end })
Enum = setmetatable({}, { __index = function() return EN end })
warn = print
function typeof(x) if type(x) == "table" and getmetatable(x) == V then return "Vector3" end if type(x) == "table" and getmetatable(x) == C then return "CFrame" end return type(x) end

MODS, CACHE, CHILDREN = {}, {}, {}
local function mk(n)
	local m = { __mod = n, Name = n }
	function m.FindFirstChild(_, k) return MODS[n .. '.' .. k] and mk(n .. '.' .. k) or nil end
	function m.IsA(_, c) return c == "ModuleScript" end
	function m.GetChildren() local o = {} for _, c in ipairs(CHILDREN[n] or {}) do table.insert(o, mk(c)) end return o end
	m.Parent = { FindFirstChild = function(_, k) return MODS[k] and mk(k) or nil end, WaitForChild = function(_, k) return mk(k) end }
	return m
end
local RS = { WaitForChild = function(_, n) return mk(n) end, FindFirstChild = function(_, n) return MODS[n] and mk(n) or nil end }
game = { GetService = function(_, n) return RS end }
function require(x)
	local n = x.__mod
	if CACHE[n] == nil then
		if not MODS[n] then error("no module " .. n) end
		CACHE[n] = MODS[n](mk(n))
	end
	return CACHE[n]
end
