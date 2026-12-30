-- A small stand-in for the engine: one server and several machines, each with its own late view of the others.
-- The real PassageService and PassageView run in it unchanged (bundled in by run.py as SRC).
local Sim = {}
local V, CF = {}, {}
local function vec(x, y, z) return setmetatable({ X = x, Y = y, Z = z }, V) end
V.__index = function(a, k)
	if k == "Magnitude" then return math.sqrt(a.X ^ 2 + a.Y ^ 2 + a.Z ^ 2) end
	if k == "Dot" then return function(p, q) return p.X * q.X + p.Y * q.Y + p.Z * q.Z end end
	return nil
end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end return vec(b.X * a, b.Y * a, b.Z * a) end
V.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
V.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
-- a turn about the upright axis and a place are enough here
local function cf(p, r) return setmetatable({ Position = p, r = r or 0 }, CF) end
local function spin(v, r) local c, s = math.cos(r), math.sin(r) return vec(c * v.X + s * v.Z, v.Y, -s * v.X + c * v.Z) end
local M = {}
function M.PointToObjectSpace(a, p) return spin(p - a.Position, -a.r) end
function M.Inverse(a) return cf(spin(a.Position * -1, -a.r), -a.r) end
CF.__index = function(a, k) if k == "Rotation" then return cf(vec(0, 0, 0), a.r) end return M[k] end
CF.__mul = function(a, b) if getmetatable(b) == V then return a.Position + spin(b, a.r) end return cf(a.Position + spin(b.Position, a.r), a.r + b.r) end
CF.__add = function(a, v) return cf(a.Position + v, a.r) end
CF.__eq = function(a, b) return a.Position == b.Position and a.r == b.r end
Sim.vec, Sim.cf = vec, cf
Sim.now = 0

-- threads
local waiting = {}
local function resume(co, ...) local ok, err = coroutine.resume(co, ...) if not ok then error(tostring(err) .. "\n" .. debug.traceback(co)) end end
local task_ = {
	spawn = function(f, ...) local co = coroutine.create(f) resume(co, ...) return co end,
	wait = function(t) table.insert(waiting, { co = coroutine.running(), at = Sim.now + math.max(t or 0, 1 / 120), from = Sim.now }) return coroutine.yield() end,
	delay = function(t, f, ...) local a = { ... } table.insert(waiting, { co = coroutine.create(function() f(table.unpack(a)) end), at = Sim.now + t, from = Sim.now }) end,
}
local function runWaiting()
	local due, rest = {}, {}
	for _, w in waiting do table.insert(if w.at <= Sim.now + 1e-9 then due else rest, w) end
	waiting = rest
	for _, w in due do resume(w.co, Sim.now - w.from) end
end
local function signal()
	local s = { fns = {}, cos = {} }
	function s.Connect(_, f) table.insert(s.fns, f) return { Disconnect = function() end } end
	function s.Wait() table.insert(s.cos, coroutine.running()) return coroutine.yield() end
	function s.Fire(_, ...) local cos = s.cos s.cos = {} for _, f in s.fns do task_.spawn(f, ...) end for _, co in cos do resume(co, ...) end end
	return s
end
Sim.signal = signal

-- things
local Inst = {}
local PARTS = { Part = true, BasePart = true }
local methods = {}
function methods.IsA(i, c) return i.ClassName == c or c == "Instance" or (c == "BasePart" and PARTS[i.ClassName] == true) or (c == "PVInstance" and (PARTS[i.ClassName] or i.ClassName == "Model") == true) end
function methods.GetChildren(i) return table.clone(rawget(i, "kids")) end
function methods.GetDescendants(i) local o = {} local function go(x) for _, k in rawget(x, "kids") do table.insert(o, k) go(k) end end go(i) return o end
function methods.FindFirstChild(i, n, deep) for _, k in rawget(i, "kids") do if k.Name == n then return k end end if deep then for _, k in i:GetDescendants() do if k.Name == n then return k end end end return nil end
function methods.WaitForChild(i, n) return (assert(i:FindFirstChild(n), "no " .. n)) end
function methods.FindFirstChildOfClass(i, c) for _, k in rawget(i, "kids") do if k.ClassName == c then return k end end return nil end
function methods.FindFirstAncestorWhichIsA(i, c) local p = i.Parent while p do if p:IsA(c) then return p end p = p.Parent end return nil end
function methods.IsDescendantOf(i, a) local p = i while p do p = rawget(p, "up") if p == a then return true end end return false end
function methods.GetAttribute(i, n) return rawget(i, "attr")[n] end
function methods.SetAttribute(i, n, v) rawget(i, "attr")[n] = v end
function methods.Destroy(i) i.Parent = nil end
function methods.GetPivot(i) return if i.ClassName == "Model" then i.PrimaryPart.CFrame else i.CFrame end
function methods.PivotTo(i, c)
	if i.ClassName ~= "Model" then i.CFrame = c return end
	local d = c * i.PrimaryPart.CFrame:Inverse()
	for _, p in i:GetDescendants() do if p:IsA("BasePart") then p.CFrame = d * p.CFrame end end
end
function methods.SetNetworkOwner() end
function methods.Clear(i) rawget(i, "attr").cleared = true end
Inst.__index = function(i, k)
	if k == "Parent" then return rawget(i, "up") end
	if k == "Position" and rawget(i, "p").CFrame then return i.CFrame.Position end
	if k == "AssemblyRootPart" then return rawget(i, "p").AssemblyRootPart or i end
	local m = methods[k] if m then return m end
	return rawget(i, "p")[k]
end
Inst.__newindex = function(i, k, v)
	if k == "Parent" then
		local up = rawget(i, "up")
		if up then local kids = rawget(up, "kids") local at = table.find(kids, i) if at then table.remove(kids, at) end end
		rawset(i, "up", v) if v then table.insert(rawget(v, "kids"), i) end
	elseif k == "Position" then local was = rawget(i, "p").CFrame rawget(i, "p").CFrame = cf(v, was and was.r or 0)
	else rawget(i, "p")[k] = v end
end
local function new(class, parent, props)
	local i = setmetatable({ ClassName = class, kids = {}, attr = {}, p = { Name = class } }, Inst)
	if PARTS[class] then i.CFrame = cf(vec(0, 0, 0)) i.AssemblyLinearVelocity = vec(0, 0, 0) i.AssemblyAngularVelocity = vec(0, 0, 0) i.Size = vec(1, 1, 1) end
	if class == "ProximityPrompt" then i.Triggered = signal() end
	for k, v in props or {} do (i :: any)[k] = v end
	if parent then i.Parent = parent end
	return i
end
Sim.new = new

-- one machine (or the server): its own world, its own copy of the scripts
function Sim.machine(name, build)
	local m = { name = name, around = 1000, warned = {} }
	local game_ = new("Game") game_.Name = "game"
	m.workspace = new("Workspace", game_)
	m.workspace.CurrentCamera = { CFrame = cf(vec(0, 0, 0)), Focus = cf(vec(0, 0, 0)) }
	rawget(m.workspace, "p").GetServerTimeNow = function() return Sim.now end
	rawget(m.workspace, "p").GetPartBoundsInRadius = function(_, p) local n = if type(m.around) == "function" then m.around(p) else m.around return table.create(n, true) end
	m.rs = new("ReplicatedStorage", game_)
	m.run = { Heartbeat = signal(), RenderStepped = signal(), Stepped = signal() }
	m.players = { PlayerAdded = signal(), PlayerRemoving = signal(), list = {}, GetPlayers = function(s) return table.clone(s.list) end,
		GetPlayerFromCharacter = function(s, c) for _, p in s.list do if p.Character == c then return p end end return nil end }
	m.tags = {}
	local services = { Players = m.players, ReplicatedStorage = m.rs, RunService = m.run,
		CollectionService = { GetTagged = function(_, t) return m.tags[t] or {} end },
		TweenService = { Create = function(_, inst, _, goal) return { Play = function() inst.CFrame = goal.CFrame end } end } }
	rawget(game_, "p").GetService = function(_, n) return services[n] end
	local folder = new("Folder", m.rs, { Name = "Passage" })
	local loaded = {}
	local function load_(n)
		local s = new("ModuleScript", folder, { Name = n })
		m.env = m.env or {
			game = game_, workspace = m.workspace, task = task_, os = { clock = function() return Sim.now end }, warn = function(t) table.insert(m.warned, t) end,
			typeof = function(v) local mt = type(v) == "table" and getmetatable(v) return if mt == V then "Vector3" elseif mt == CF then "CFrame" elseif mt == Inst then "Instance" else type(v) end,
			Vector3 = { new = vec, zero = vec(0, 0, 0), one = vec(1, 1, 1) }, CFrame = { new = function(a, b, c) return if type(a) == "number" then cf(vec(a, b, c)) else cf(a) end },
			Instance = { new = function(c) if c == "RemoteEvent" then return m.remote end return new(c) end },
			OverlapParams = { new = function() return {} end }, TweenInfo = { new = function() return {} end },
			Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end }),
		}
		loaded[s] = false
		return s
	end
	return m, load_, loaded, folder
end

Sim.task, Sim.runWaiting = task_, runWaiting
return Sim
