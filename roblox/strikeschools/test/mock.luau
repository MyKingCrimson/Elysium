-- The small part of the Roblox API that StrikeFX and StrikeSchools touch, for running them outside Studio (run.py).
-- It checks what the engine would refuse: values that are not finite, transparency outside 0..1, badly built sequences.
local clock = 100
local function finite(n, what)
	if type(n) ~= "number" or n ~= n or math.abs(n) == math.huge then error("not a finite number: " .. what, 3) end
	return n
end

local V = {}
local function vec(x, y, z) return setmetatable({ X = finite(x or 0, "X"), Y = finite(y or 0, "Y"), Z = finite(z or 0, "Z"), kind = "Vector3" }, V) end
local methods = {
	Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end,
	Cross = function(a, b) return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end,
	Lerp = function(a, b, t) return a + (b - a) * t end,
}
V.__index = function(a, k)
	if k == "Magnitude" then return math.sqrt(a.X * a.X + a.Y * a.Y + a.Z * a.Z) end
	if k == "Unit" then
		local m = a.Magnitude
		if m < 1e-9 then error("Unit of a zero vector", 2) end
		return vec(a.X / m, a.Y / m, a.Z / m)
	end
	return methods[k]
end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end
V.__mul = function(a, b)
	if type(a) == "number" then return vec(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end
	return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
local Vector3 = { new = vec, zero = vec(), xAxis = vec(1), yAxis = vec(0, 1), zAxis = vec(0, 0, 1) }

local C = {}
local function cf(p, x, y, z) return setmetatable({ Position = p, XVector = x, YVector = y, ZVector = z, UpVector = y, RightVector = x, LookVector = -z, kind = "CFrame" }, C) end
C.__index = function(a, k)
	if k == "Rotation" then return cf(vec(), a.XVector, a.YVector, a.ZVector) end
	if k == "Inverse" then return function(c)
		local x, y, z = c.XVector, c.YVector, c.ZVector
		return cf(vec(-c.Position:Dot(x), -c.Position:Dot(y), -c.Position:Dot(z)), vec(x.X, y.X, z.X), vec(x.Y, y.Y, z.Y), vec(x.Z, y.Z, z.Z))
	end end
	if k == "PointToObjectSpace" then return function(c, v) return c:Inverse() * v end end
	if k == "PointToWorldSpace" then return function(c, v) return c * v end end
	if k == "VectorToObjectSpace" then return function(c, v) local i = c:Inverse() return i * v - i.Position end end
	if k == "VectorToWorldSpace" then return function(c, v) return c * v - c.Position end end
	if k == "ToObjectSpace" then return function(c, d) return c:Inverse() * d end end
	return nil
end
C.__add = function(a, v) return cf(a.Position + v, a.XVector, a.YVector, a.ZVector) end
C.__sub = function(a, v) return cf(a.Position - v, a.XVector, a.YVector, a.ZVector) end
C.__mul = function(a, b)
	local function turn(v) return a.XVector * v.X + a.YVector * v.Y + a.ZVector * v.Z end
	if b.kind == "Vector3" then return a.Position + turn(b) end
	return cf(a.Position + turn(b.Position), turn(b.XVector), turn(b.YVector), turn(b.ZVector))
end
local CFrame = {}
CFrame.new = function(a, b, c) return cf(if type(a) == "number" then vec(a, b, c) else a or vec(), vec(1), vec(0, 1), vec(0, 0, 1)) end
CFrame.identity = CFrame.new()
CFrame.fromMatrix = function(p, x, y, z) return cf(p, x.Unit, y.Unit, (z or x:Cross(y)).Unit) end
CFrame.lookAt = function(a, b, up)
	local z = (a - b).Unit
	local x = (up or vec(0, 1)):Cross(z)
	x = if x.Magnitude < 1e-6 then vec(1) else x.Unit
	return cf(a, x, z:Cross(x), z)
end
CFrame.Angles = function(x, y, z)
	local a = cf(vec(), vec(1), vec(0, math.cos(x), math.sin(x)), vec(0, -math.sin(x), math.cos(x)))
	local b = cf(vec(), vec(math.cos(y), 0, -math.sin(y)), vec(0, 1), vec(math.sin(y), 0, math.cos(y)))
	return a * b * cf(vec(), vec(math.cos(z), math.sin(z)), vec(-math.sin(z), math.cos(z)), vec(0, 0, 1))
end
CFrame.fromAxisAngle = function() return CFrame.identity end
CFrame.fromEulerAnglesXYZ = CFrame.Angles

local K = {}
local function colour(r, g, b)
	r, g, b = r or 0, g or 0, b or 0
	for _, c in { r, g, b } do if c < 0 or c > 1 then error("colour outside 0..1", 3) end end
	return setmetatable({ R = r, G = g, B = b, kind = "Color3" }, K)
end
K.__index = { Lerp = function(a, b, t) return colour(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end }
K.__index.ToHSV = function(c)
	local hi, lo = math.max(c.R, c.G, c.B), math.min(c.R, c.G, c.B)
	local d = hi - lo
	local h = if d == 0 then 0 elseif hi == c.R then ((c.G - c.B) / d) % 6 elseif hi == c.G then (c.B - c.R) / d + 2 else (c.R - c.G) / d + 4
	return h / 6, if hi == 0 then 0 else d / hi, hi
end
local function fromHSV(h, s, v)
	local function f(n) local k = (n + h * 6) % 6 return v - v * s * math.max(0, math.min(k, 4 - k, 1)) end
	return colour(f(5), f(3), f(1))
end
local Color3 = { new = colour, fromHSV = fromHSV, fromRGB = function(r, g, b) return colour(r / 255, g / 255, b / 255) end,
	fromHex = function(s) s = s:gsub("#", "") return colour(tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255) end }

local function keypoint(t, v)
	if type(v) == "number" and (v < 0 or v ~= v) then error("keypoint below 0", 2) end
	return { Time = t, Value = v }
end
local function sequence(a, b)
	if type(a) == "table" and a.kind == nil then
		assert(#a >= 2 and #a <= 20 and a[1].Time == 0 and math.abs(a[#a].Time - 1) < 1e-6, "sequence must run 0..1 with 2..20 keys")
		return { Keypoints = a }
	end
	return { Keypoints = { keypoint(0, a), keypoint(1, if b == nil then a else b) } }
end

local function signal()
	local s = { list = {} }
	function s:Connect(f)
		self.list[f] = true
		return { Disconnect = function() self.list[f] = nil end }
	end
	function s:fire(...) for f in table.clone(self.list) do f(...) end end
	return s
end

local I = {}
local made = {}
local IS = { Part = "BasePart", MeshPart = "BasePart", CornerWedgePart = "BasePart" }
local function new(class)
	local inst = setmetatable({ kind = "Instance", d = { ClassName = class, Name = class }, kids = {}, attrs = {}, changed = {} }, I)
	made[class] = (made[class] or 0) + 1
	if IS[class] then inst.d.Size, inst.d.CFrame = vec(1, 1, 1), CFrame.identity end
	if IS[class] then inst.d.Transparency = 0 end
	if IS[class] then inst.d.Color = colour(0.64, 0.64, 0.65) end
	if class == "Trail" then inst.d.Enabled = false end
	if class == "Highlight" then inst.d.Adornee = nil end
	return inst
end
local calls = {}
local emitted -- viewer/record.luau listens to every burst
function calls:IsA(c) return self.d.ClassName == c or IS[self.d.ClassName] == c or c == "Instance" end
function calls:GetChildren() local out = {} for k in self.kids do table.insert(out, k) end return out end
function calls:GetDescendants()
	local out = {}
	for k in self.kids do
		table.insert(out, k)
		for _, g in k:GetDescendants() do table.insert(out, g) end
	end
	return out
end
function calls:FindFirstChild(name, deep)
	for k in self.kids do if k.d.Name == name then return k end end
	if deep then for k in self.kids do local f = k:FindFirstChild(name, true) if f then return f end end end
	return nil
end
function calls:FindFirstChildOfClass(c) for k in self.kids do if k.d.ClassName == c then return k end end return nil end
function calls:WaitForChild(name) return assert(self:FindFirstChild(name), "no child " .. name) end
function calls:FindFirstAncestorWhichIsA(c) local n = self.Parent while n do if n:IsA(c) then return n end n = n.Parent end return nil end
local near = {} -- what stands in the world round a point (viewer/record_duel.luau fills it)
function calls:GetPartBoundsInRadius(at, far) local out = {} for _, p in near do if (p.CFrame.Position - at).Magnitude < far then table.insert(out, p) end end return out end
function calls:IsDescendantOf(other) local n = self.Parent while n do if n == other then return true end n = n.Parent end return false end
function calls:GetAttribute(k) return self.attrs[k] end
function calls:SetAttribute(k, v)
	local other = self.attrs[k] ~= v
	self.attrs[k] = v
	if other and self.changed["@" .. k] then self.changed["@" .. k]:fire() end
end
function calls:GetAttributeChangedSignal(k) return self:GetPropertyChangedSignal("@" .. k) end
function calls:GetServerTimeNow() return clock + 5000 end -- the server's clock is not this machine's
local tagged = {}
local function tagSignal(name)
	tagged[name] = tagged[name] or { all = {}, added = signal(), removed = signal() }
	return tagged[name]
end
function calls:AddTag(name) tagSignal(name).all[self] = true tagSignal(name).added:fire(self) end
function calls:RemoveTag(name) tagSignal(name).all[self] = nil tagSignal(name).removed:fire(self) end
function calls:GetInstanceAddedSignal(name) return tagSignal(name).added end
function calls:GetInstanceRemovedSignal(name) return tagSignal(name).removed end
function calls:GetTagged(name) local out = {} for k in tagSignal(name).all do table.insert(out, k) end return out end
function calls:GetPropertyChangedSignal(k) self.changed[k] = self.changed[k] or signal() return self.changed[k] end
function calls:GetPivot() return self:FindFirstChild("HumanoidRootPart").CFrame end
function calls:Destroy() for _, k in self:GetChildren() do k:Destroy() end self.Parent = nil self.d.dead = true end
function calls:SetTextureOffset(o) assert(self.d.ClassName == "Beam" and o >= 0 and o <= 1, "texture offset outside 0..1") self.d.offset = o end
function calls:Clone()
	local copy = new(self.d.ClassName)
	for k, v in self.d do if k ~= "Parent" and k ~= "bones" then copy.d[k] = v end end
	for _, k in self:GetChildren() do k:Clone().Parent = copy end
	if self.d.bones then copy.d.bones = {} for i, b in self.d.bones do copy.d.bones[i] = copy:FindFirstChild(b.d.Name) end end
	return copy
end
-- a skinned mesh as the importer leaves it: a MeshPart with one Bone per joint
local function skinned(name, names, rest)
	local part = new("MeshPart")
	part.Name = name
	part.d.bones = {}
	for i, n in names do
		local b = new("Bone")
		b.Name = n
		b.WorldCFrame = CFrame.new(vec(rest[i][1], rest[i][2], rest[i][3]))
		b.Parent = part
		part.d.bones[i] = b
	end
	return part
end
function calls:Emit(n) assert(n == math.floor(n) and n > 0, "Emit wants a whole number") if emitted then emitted(self, n) end self.d.emitted = (self.d.emitted or 0) + n end
I.__index = function(self, k)
	if calls[k] then return calls[k] end
	if k == "WorldPosition" then return if self.d.follow then self.d.follow() else self.d.WorldPosition or vec() end
	if k == "Position" and self:IsA("BasePart") then return self.d.CFrame.Position end
	if k == "Destroying" then self.d.Destroying = self.d.Destroying or signal() end
	if k == "AssemblyLinearVelocity" then return self.d[k] or vec() end
	return self.d[k]
end
local UNIT = { Transparency = true, LightEmission = true }
I.__newindex = function(self, k, v)
	if self.d.dead and k ~= "Parent" then error("write to a destroyed " .. self.d.ClassName .. "." .. k, 2) end
	if k == "Parent" then
		assert(not (self.d.dead and v), "parenting a destroyed " .. self.d.ClassName)
		if self.d.Parent then self.d.Parent.kids[self] = nil end
		if v then v.kids[self] = true end
		self.d.Parent = v
		return
	end
	if type(v) == "number" then finite(v, k) end
	if UNIT[k] then
		if type(v) == "number" then assert(v >= -1e-6 and (v <= 1 + 1e-6 or self.d.Name == "StrikeAir"), k .. " outside 0..1: " .. tostring(v))
		else for _, key in v.Keypoints do assert(key.Value >= 0 and key.Value <= 1 + 1e-6, k .. " key outside 0..1") end end
	end
	if k == "WorldCFrame" then self.d.WorldPosition = v.Position end
	self.d[k] = v
	if self.changed[k] then self.changed[k]:fire() end
end

local services = {}
local function service(name)
	if not services[name] then
		services[name] = new(name)
		services[name].Name = name
	end
	return services[name]
end
local workspace = service("Workspace")
workspace.DescendantAdded = signal()
workspace.Gravity = 196
workspace.CurrentCamera = new("Camera")
workspace.CurrentCamera.CFrame = CFrame.lookAt(vec(0, 7, 14), vec(0, 3, 0))
calls.BulkMoveTo = function(_, parts, frames) for i, p in parts do p.CFrame = frames[i] end end
local ground = new("Part")
ground.Anchored = true
ground.Color = colour(0.4, 0.5, 0.3)
-- a level look meets what stands there: its triangles if the viewer gave them, else its box
local function look(o, v)
	local best, hit = 1, nil
	for _, p in near do
		local c, h = p.CFrame.Position, p.Size / 2
		local t0, t1, face = 0, 1, nil
		for _, a in { "X", "Y", "Z" } do
			local from, along = o[a] - c[a], v[a]
			if math.abs(along) < 1e-9 then if math.abs(from) > h[a] then t1 = -1 end continue end
			local x, y = (-h[a] - from) / along, (h[a] - from) / along
			if math.min(x, y) > t0 then t0, face = math.min(x, y), { a, if along > 0 then -1 else 1 } end
			t1 = math.min(t1, math.max(x, y))
		end
		if t0 >= t1 or t0 >= best or not face then continue end
		local tris = p.d.tris
		if not tris or #tris == 0 then
			best, hit = t0, { Position = o + v * t0, Normal = vec(if face[1] == "X" then face[2] else 0, if face[1] == "Y" then face[2] else 0, if face[1] == "Z" then face[2] else 0), Instance = p, Material = "Material.Wood" }
			continue
		end
		local r = o - c
		for i = 1, #tris, 9 do
			local a = vec(tris[i], tris[i + 1], tris[i + 2])
			local e1, e2 = vec(tris[i + 3], tris[i + 4], tris[i + 5]) - a, vec(tris[i + 6], tris[i + 7], tris[i + 8]) - a
			local q = v:Cross(e2)
			local det = e1:Dot(q)
			if math.abs(det) < 1e-9 then continue end
			local s = r - a
			local u = s:Dot(q) / det
			if u < 0 or u > 1 then continue end
			local w = s:Cross(e1)
			local k = v:Dot(w) / det
			if k < 0 or u + k > 1 then continue end
			local t = e2:Dot(w) / det
			if t > 0 and t < best then
				local normal = e1:Cross(e2).Unit
				best, hit = t, { Position = o + v * t, Normal = if normal:Dot(v) > 0 then -normal else normal, Instance = p, Material = "Material.Wood" }
			end
		end
	end
	return hit
end
calls.Raycast = function(_, origin, dir)
	if math.abs(dir.Y) < 1e-6 then return look(origin, dir) end
	if dir.Y < 0 and origin.Y > 0 and origin.Y + dir.Y <= 0 then
		local k = origin.Y / -dir.Y
		return { Position = vec(origin.X + dir.X * k, 0, origin.Z + dir.Z * k), Normal = vec(0, 1), Instance = ground, Material = "Material.Grass" }
	end
	return nil
end
service("Lighting").ClockTime = 12
service("ContentProvider").PreloadAsync = function() end
service("RunService").Heartbeat = signal()
service("RunService").PreAnimation = signal()
calls.GetPlayers = function() return {} end
calls.HasTag = function() return false end

local anything
anything = setmetatable({}, { __index = function(_, k) return setmetatable({ name = k }, { __index = function(_, j) return k .. "." .. j end }) end })
local errors = {}
return {
	set = function(t) clock = t end, near = near, onEmit = function(f) emitted = f end, errors = errors, made = made, new = new, skinned = skinned, service = service, signal = signal, vec = vec, CFrame = CFrame,
	env = {
		Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Vector2 = { new = function(x, y) return { X = x, Y = y } end },
		Enum = anything, workspace = workspace, Instance = { new = new }, game = { GetService = function(_, n) return if n == "Workspace" then workspace else service(n) end },
		NumberSequence = { new = sequence }, ColorSequence = { new = sequence }, NumberSequenceKeypoint = { new = keypoint }, ColorSequenceKeypoint = { new = keypoint },
		NumberRange = { new = function(a, b) return { Min = a, Max = b or a } end }, UDim2 = { new = function() return {} end, fromOffset = function() return {} end },
		Rect = { new = function() return {} end }, UDim = { new = function() return {} end }, Font = { new = function() return {} end, fromEnum = function() return {} end }, TweenInfo = { new = function() return {} end },
		OverlapParams = { new = function() return {} end }, RaycastParams = { new = function() return {} end }, typeof = function(v) return if type(v) == "table" and v.kind then v.kind else type(v) end,
		os = { clock = function() return clock end }, task = { spawn = function(f, ...) f(...) end, defer = function(f, ...) f(...) end, delay = function(_, f, ...) f(...) end },
		pcall = function(f, ...)
			local out = { pcall(f, ...) }
			if not out[1] then table.insert(errors, tostring(out[2])) end
			return table.unpack(out)
		end,
	},
}
