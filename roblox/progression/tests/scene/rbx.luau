-- the little of Roblox that CookModels, CampModels, CookScene and StancePoses ask for: vectors, frames, colours, instances
local V, C, Co = {}, {}, {}
local function vec(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end V.__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end
V.__mul = function(a, b) if type(a) == "number" then a, b = b, a end if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end V.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
local VF = { Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end, Cross = function(a, b) return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end }
V.__index = function(a, k) if k == "Magnitude" then return math.sqrt(a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) elseif k == "Unit" then return a / a.Magnitude end return VF[k] end
Vector3 = { new = vec, zero = vec(), xAxis = vec(1), yAxis = vec(0, 1), zAxis = vec(0, 0, 1) }
local plaintype = typeof typeof = function(x) return getmetatable(x) == V and "Vector3" or plaintype(x) end
local function cf(p, r) return setmetatable({ Position = p, r = r }, C) end
local I3 = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }
local function turn(r, v) return vec(r[1] * v.X + r[2] * v.Y + r[3] * v.Z, r[4] * v.X + r[5] * v.Y + r[6] * v.Z, r[7] * v.X + r[8] * v.Y + r[9] * v.Z) end
local function mm(a, b) local o = {} for i = 0, 2 do for j = 1, 3 do o[i * 3 + j] = a[i * 3 + 1] * b[j] + a[i * 3 + 2] * b[3 + j] + a[i * 3 + 3] * b[6 + j] end end return o end
local function inv(r) return { r[1], r[4], r[7], r[2], r[5], r[8], r[3], r[6], r[9] } end
C.__mul = function(a, b) if getmetatable(b) == V then return a.Position + turn(a.r, b) end return cf(a.Position + turn(a.r, b.Position), mm(a.r, b.r)) end
local CFN = { Inverse = function(a) local r = inv(a.r) return cf(turn(r, -a.Position), r) end }
function CFN.ToObjectSpace(a, b) return a:Inverse() * b end
function CFN.Lerp(a, b, t) -- by the axis of the turn between the two
	local d = mm(inv(a.r), b.r) local c = math.clamp((d[1] + d[5] + d[9] - 1) / 2, -1, 1) local ang = math.acos(c)
	local p = a.Position + (b.Position - a.Position) * t if ang < 1e-5 then return cf(p, b.r) end
	local ax = vec(d[8] - d[6], d[3] - d[7], d[4] - d[2]).Unit local s, co, x, y, z = math.sin(ang * t), math.cos(ang * t), ax.X, ax.Y, ax.Z local k = 1 - co
	return cf(p, mm(a.r, { co + x * x * k, x * y * k - z * s, x * z * k + y * s, y * x * k + z * s, co + y * y * k, y * z * k - x * s, z * x * k - y * s, z * y * k + x * s, co + z * z * k }))
end
C.__index = function(a, k) if k == "LookVector" then return vec(-a.r[3], -a.r[6], -a.r[9]) elseif k == "RightVector" then return vec(a.r[1], a.r[4], a.r[7]) elseif k == "Rotation" then return cf(vec(), a.r) end return CFN[k] end
CFrame = { identity = cf(vec(), I3), new = function(x, y, z) if type(x) == "table" then return cf(x, I3) end return cf(vec(x, y, z), I3) end }
function CFrame.Angles(a, b, c) local ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c) return cf(vec(), mm({ 1, 0, 0, 0, ca, -sa, 0, sa, ca }, mm({ cb, 0, sb, 0, 1, 0, -sb, 0, cb }, { cc, -sc, 0, sc, cc, 0, 0, 0, 1 }))) end
function CFrame.lookAt(a, b) local f = (b - a).Unit local up = math.abs(f.Y) > 0.999 and vec(1) or vec(0, 1) local r = f:Cross(up).Unit local u = r:Cross(f) return cf(a, { r.X, u.X, -f.X, r.Y, u.Y, -f.Y, r.Z, u.Z, -f.Z }) end
Co.__index = Co function Co.Lerp(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
Color3 = { new = function(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Co) end } Color3.fromRGB = function(r, g, b) return Color3.new(r / 255, g / 255, b / 255) end
Color3.fromHex = function(h) h = h:gsub("#", "") return Color3.fromRGB(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16)) end
local any = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, n) return n end }) end }) Enum = any
Vector2 = { new = function() return {} end } Vector2.new = function(x, y) return { X = x, Y = y } end
NumberRange = { new = function(a, b) return { a, b or a } end } ColorSequence = { new = function(a, b) return { a, b or a } end } NumberSequenceKeypoint = { new = function(t, v) return { t, v } end } NumberSequence = { new = function(a, b) return type(a) == 'table' and a or { { 0, a }, { 1, b or a } } end }
RaycastParams = Vector2 Font = { new = function() return {} end, fromId = function() return {} end, fromEnum = function() return {} end } UDim = Vector2 UDim2 = Vector2 TweenInfo = Vector2 task = { spawn = function(f, ...) f(...) end }
local function signal() local s = { fns = {} } function s:Connect(f) s.fns[f] = true return { Disconnect = function() s.fns[f] = nil end } end function s:Fire(...) for f in pairs(s.fns) do f(...) end end return s end
local N = {}
Instance = { new = function(class) local o = setmetatable({ Class = class, Name = class, kids = {}, attrs = {}, sigs = {}, ChildAdded = signal() }, N) return o end }
local IF = {}
function IF:GetChildren() return table.clone(self.kids) end
function IF:FindFirstChild(n, deep) for _, k in ipairs(self.kids) do if k.Name == n then return k end if deep then local x = k:FindFirstChild(n, true) if x then return x end end end end
IF.WaitForChild = function(s, n) return s:FindFirstChild(n) end
function IF:GetPivot() return self.CFrame * (self.PivotOffset or CFrame.identity) end
IF.FindFirstChildWhichIsA = function() return nil end
function IF:Clone() local c = Instance.new(self.Class) for k, v in pairs(self) do if rawget(c, k) == nil or k == 'Name' then rawset(c, k, v) end end return c end
function IF:IsA(c) return self.Class == c or c == "BasePart" and (self.Class == "Part" or self.Class == "MeshPart") end
function IF:GetAttribute(k) return self.attrs[k] end
function IF:SetAttribute(k, v) self.attrs[k] = v if self.sigs[k] then self.sigs[k]:Fire() end end
function IF:GetAttributeChangedSignal(k) self.sigs[k] = self.sigs[k] or signal() return self.sigs[k] end
function IF:IsDescendantOf() return true end function IF:Emit() end function IF:Play() end function IF:Destroy() local p = rawget(self, "parent") if p then table.remove(p.kids, table.find(p.kids, self)) end end
N.__index = function(s, k) if k == "Parent" then return rawget(s, "parent") end return IF[k] end
N.__newindex = function(s, k, v) if v == nil and k ~= "Parent" and k ~= "PrimaryPart" then error(s.Name .. "." .. k .. " is set to nil", 2) end if k == "Parent" then rawset(s, "parent", v) if v then table.insert(v.kids, s) v.ChildAdded:Fire(s) end else rawset(s, k, v) end end

-- the carved pieces, as if they had been imported: shapes only, scene.html fetches the meshes
TweenInfo = { new = function() return {} end }
TWEENS = { Create = function(_, x) return { Play = function() x.beats = (x.beats or 0) + 1 end, Cancel = function() x.beats -= 1 end } end }
function campSet(there)
	local store = Instance.new("Folder") local set = Instance.new("Folder") set.Name = "CampSet"
	if there then set.Parent = store end
	for id in pairs(require({ __mod = "CampConfig" }).Set) do local p = Instance.new("MeshPart") p.Name, p.Material, p.Color = id, "Carved", Color3.new(1, 1, 1) p.Parent = set end
	return store
end
