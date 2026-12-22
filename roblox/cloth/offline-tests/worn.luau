-- The game's own ClothSim on a stock body that plays the game's own animations. ARGS: scene of animlab/scenes.luau, weapon, kinds (comma separated).
-- Printed: { frames = the body as animlab records it, cloth = { kind -> { cols, rows, frames } }, marks }, and per scene part how badly the sheets tear.
-- Needs FRAMES (a list of recorded bodies) from run.py.
local vector = { -- the native library, on the stand-in Vector3
	create = Vector3.new, magnitude = function(v) return v.Magnitude end, dot = function(a, b) return a:Dot(b) end, zero = Vector3.zero, normalize = function(v) return v.Unit end,
}
do -- it also answers to small letters
	local meta = getmetatable(Vector3.zero)
	local get = meta.__index
	meta.__index = function(v, k) if k == "x" then return v.X elseif k == "y" then return v.Y elseif k == "z" then return v.Z end return get(v, k) end
end
local FINE, KINDS = 2, string.split(ARGS[1], ",")
local SHAPE = {}
do -- models/cloth/cloth_meshes.py, in Studio's axes
	local function grid(cols, rows, at) local g = {} for r = 0, rows - 1 do for c = 0, cols - 1 do table.insert(g, at(c, r, r / (rows - 1))) end end return { cols = cols, rows = rows, rest = g } end
	SHAPE.Cape = grid(5, 7, function(c, r, t) return Vector3.new(-0.84 * (1 + 0.28 * t) * (c / 2 - 1), 0.7 - 0.56 * r, 0.6 + 0.16 * t + 0.05 * math.cos(math.pi * (c / 4 - 0.5))) end)
	local function pow(x) return math.sign(x) * math.abs(x) ^ 0.45 end
	SHAPE.CoatSkirt = grid(9, 5, function(c, r, t) local a = math.rad(-78 + 42 * c) return Vector3.new(-1.06 * (1 + 0.26 * t) * pow(math.cos(a)), 0.05 - 0.56 * r, 0.6 * (1 + 0.4 * t) * pow(math.sin(a))) end)
	local cuts = { -78, -40, 0, 0, 45, 90, 90, 135, 180, 180, 220, 258 }
	for name, q in pairs({ SplitSkirtKnee = { 4, 0.5 }, SplitSkirt = { 5, 0.56 }, SplitSkirtLong = { 6, 0.54 } }) do
		SHAPE[name] = grid(12, q[1], function(c, r, t)
			local a = cuts[c + 1]
			a = math.rad(a + 7 * t * (if a == cuts[c] then 1 elseif a == cuts[c + 2] then -1 else 0))
			return Vector3.new(-1.06 * (1 + 0.36 * t) * pow(math.cos(a)), 0.05 - q[2] * r, 0.6 * (1 + 0.6 * t) * pow(math.sin(a)))
		end)
		SHAPE[name].cuts = { [3] = true, [6] = true, [9] = true } -- cells the mesh leaves open
	end
	SHAPE.Tabard = grid(3, 5, function(c, r, t) return Vector3.new(-0.42 * (1 + 0.12 * t) * (c - 1), 0.12 - 0.42 * r, -(0.56 + 0.08 * t)) end)
	SHAPE.BackTabard = grid(3, 5, function(c, r, t) return Vector3.new(0.42 * (1 + 0.12 * t) * (c - 1), 0.12 - 0.42 * r, 0.56 + 0.08 * t) end)
end

-- instances --------------------------------------------------------------------------------------------------------------
local I = {}
I.__index = I
local function inst(class, name, parent, attributes)
	local o = setmetatable({ Class = class, Name = name, kids = {}, at = attributes or {}, Parent = parent }, I)
	if parent then table.insert(parent.kids, o) end
	return o
end
function I:IsA(c) return c == self.Class or c == "BasePart" and self.Class == "MeshPart" end
function I:GetAttribute(k) return self.at[k] end
function I:GetChildren() return self.kids end
function I:GetDescendants() return self.kids end
function I:FindFirstChild(n) for _, k in ipairs(self.kids) do if k.Name == n then return k end end return nil end
function I:FindFirstChildOfClass(n) for _, k in ipairs(self.kids) do if k.Class == n then return k end end return nil end
function I:IsDescendantOf() return true end
local world = inst("Workspace", "Workspace")
workspace = world
local char = inst("Model", "Tester", world)
inst("Humanoid", "Humanoid", char)
local ORDER = { "LowerTorso", "UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" }
local SIZE = { LowerTorso = { 2, 0.4, 1 }, UpperTorso = { 2, 1.6, 1 }, Head = { 1.2, 1.2, 1.2 }, UpperArm = { 1, 1.17, 1 }, LowerArm = { 1, 1.05, 1 }, Hand = { 1, 0.3, 1 }, UpperLeg = { 1, 1.22, 1 }, LowerLeg = { 1, 1.19, 1 }, Foot = { 1, 0.3, 1 } }
local limbs = {}
for i, name in ipairs(ORDER) do
	local s = SIZE[name] or SIZE[string.gsub(string.gsub(name, "Left", ""), "Right", "")]
	limbs[i] = inst("MeshPart", name, char)
	limbs[i].Size, limbs[i].CFrame = Vector3.new(s[1], s[2], s[3]), CFrame.identity
end
local function pose(f)
	for i, limb in ipairs(limbs) do
		local k = (i - 1) * 7
		local x, y, z, qw, qx, qy, qz = f[k + 1], f[k + 2], f[k + 3], f[k + 4], f[k + 5], f[k + 6], f[k + 7]
		local n = math.sqrt(qw * qw + qx * qx + qy * qy + qz * qz) qw, qx, qy, qz = qw / n, qx / n, qy / n, qz / n
		local function turn(v) local q = Vector3.new(qx, qy, qz) local t = q:Cross(v) * 2 return v + t * qw + q:Cross(t) end
		limb.CFrame = CFrame.fromMatrix(Vector3.new(x, y, z), turn(Vector3.xAxis), turn(Vector3.yAxis), turn(Vector3.zAxis))
		limb.Position = limb.CFrame.Position
	end
end
local anchors, worn = { Cape = "UpperTorso" }, {}
local function seat() for _, w in ipairs(worn) do w.part.CFrame = w.anchor.CFrame w.part.Position = w.part.CFrame.Position
	for c = 1, w.bones[1] and w.shape.cols or 0 do w.bones[c].WorldCFrame = w.part.CFrame * CFrame.new(w.shape.rest[c]) end -- the pinned row is part of the mesh
end end
pose(FRAMES[1])
local tagged = {}
for _, kind in ipairs(KINDS) do
	local shape = SHAPE[kind]
	local part = inst("MeshPart", kind, char, { ClothKind = kind })
	local w = { kind = kind, shape = shape, part = part, anchor = char:FindFirstChild(anchors[kind] or "LowerTorso"), bones = {} }
	table.insert(worn, w)
	seat()
	for i, p in ipairs(shape.rest) do
		local bone = inst("Bone", string.format("C%d_%d", (i - 1) % shape.cols + 1, (i - 1) // shape.cols + 1), part)
		bone.WorldCFrame = part.CFrame * CFrame.new(p)
		w.bones[i] = bone
	end
	table.insert(tagged, part)
end
world.CurrentCamera = { CFrame = CFrame.new(0, 5, 10) }
local tick
local signal = { Connect = function(_, f) tick = f return { Disconnect = function() end } end }
local quiet = { Connect = function() return { Disconnect = function() end } end }
local services = {
	CollectionService = { GetTagged = function() return tagged end, GetInstanceAddedSignal = function() return quiet end, GetInstanceRemovedSignal = function() return quiet end },
	Players = { LocalPlayer = { GetAttribute = function() return 3 end } },
	-- a third argument is the wind, studs a second, from behind and one side, in gusts, during the scene's part "... wind" (or all of it when it has none)
	ReplicatedStorage = { FindFirstChild = function() return ARGS[2] and { IsA = function() return true end, __mod = "WindField" } or nil end },
	RunService = { PreRender = signal },
}
game = { GetService = function(_, n) return services[n] end }
VECTOR = vector
local gust, blows = 0, true
MODS.WindField = function() return { vector = function() gust += 1 / 60 return Vector3.new(0.6, 0, 0.8) * (blows and 1 or 0) * tonumber(ARGS[2]) * (0.7 + 0.3 * math.sin(gust * 1.3)) end } end
local Sim = require({ __mod = "ClothSim" })
Sim.start()

-- the drawn sheet: every corner of the mesh follows its four bones -----------------------------------------------------------
local function sheet(w)
	local s, out = w.shape, {}
	for r = 0, (s.rows - 1) * FINE do
		for c = 0, (s.cols - 1) * FINE do
			local u, v = c / FINE, r / FINE
			local c0, r0 = math.min(math.floor(u), s.cols - 2), math.min(math.floor(v), s.rows - 2)
			u -= c0 v -= r0
			local rest, at = Vector3.zero, Vector3.zero
			local four = { { 0, 0, (1 - u) * (1 - v) }, { 1, 0, u * (1 - v) }, { 0, 1, (1 - u) * v }, { 1, 1, u * v } }
			for _, q in ipairs(four) do rest += s.rest[(r0 + q[2]) * s.cols + c0 + q[1] + 1] * q[3] end
			for _, q in ipairs(four) do
				local i = (r0 + q[2]) * s.cols + c0 + q[1] + 1
				if q[3] > 0 then at += (w.bones[i].WorldCFrame * (rest - s.rest[i])) * q[3] end
			end
			table.insert(out, at)
		end
	end
	return out
end
local function inside(p)
	local deep = 0
	for _, l in ipairs(limbs) do
		local q = l.CFrame:PointToObjectSpace(p)
		deep = math.max(deep, math.min(l.Size.X / 2 - math.abs(q.X), l.Size.Y / 2 - math.abs(q.Y), l.Size.Z / 2 - math.abs(q.Z)))
	end
	return deep
end
for _ = 1, 40 do tick(1 / 60) end
local spent, tears = 0, {}
for n, f in ipairs(FRAMES) do
	blows = n >= WINDY
	pose(f)
	seat()
	world.CurrentCamera.CFrame = limbs[1].CFrame -- always near: far cloth is stepped less often
	local t0 = os.clock()
	tick(1 / 60)
	spent += os.clock() - t0
	for _, w in ipairs(worn) do
		local points, wide = sheet(w), (w.shape.cols - 1) * FINE + 1
		w.first = w.first or sheet({ shape = w.shape, bones = (function() local b = {} for i, p in ipairs(w.shape.rest) do b[i] = { WorldCFrame = CFrame.new(p) } end return b end)() })
		w.frames = w.frames or {}
		local flat = {}
		local torn, poked, sunk, fast = 1, 0, 0, 0
		for i, p in ipairs(points) do
			for _, x in ipairs({ p.X, p.Y, p.Z }) do table.insert(flat, string.format("%.3f", x)) end
			if (i - 1) % wide > 0 and not (w.shape.cuts and w.shape.cuts[((i - 1) % wide + FINE - 1) // FINE]) then torn = math.max(torn, (p - points[i - 1]).Magnitude / math.max((w.first[i] - w.first[i - 1]).Magnitude, 0.05)) end
			if i > wide then torn = math.max(torn, (p - points[i - wide]).Magnitude / (w.first[i] - w.first[i - wide]).Magnitude) end
			local deep = inside(p)
			sunk = math.max(sunk, deep)
			if deep > 0.02 and i > wide * FINE then poked += 1 end -- below the first row, where the body cannot hide it
			if w.last then fast = math.max(fast, (p - w.last[i]).Magnitude * 60) end
		end
		w.last = points
		table.insert(w.frames, "[" .. table.concat(flat, ",") .. "]")
		w.stats = w.stats or {}
		table.insert(w.stats, { torn, sunk, fast, poked / #points * 100 })
	end
end
local out = {}
for _, w in ipairs(worn) do table.insert(out, string.format('"%s":{"cols":%d,"rows":%d,"cuts":[%s],"frames":[%s],"stats":[%s]}', w.kind, (w.shape.cols - 1) * FINE + 1, (w.shape.rows - 1) * FINE + 1, if w.shape.cuts then "4,5,10,11,16,17" else "", table.concat(w.frames, ","),
	(function() local s = {} for i, q in ipairs(w.stats) do s[i] = string.format("[%.2f,%.2f,%.1f,%.2f]", q[1], q[2], q[3], q[4]) end return table.concat(s, ",") end)())) end
print(string.format('{"us":%.1f,"cloth":{%s}}', spent / #FRAMES * 1e6, table.concat(out, ",")))
