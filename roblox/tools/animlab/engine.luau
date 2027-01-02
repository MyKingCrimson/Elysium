-- Stand-ins for the engine in which the server's own scripts run offline: instances, attributes, signals, tags, players, time. No physics;
Random = Random or { new = function() return { NextNumber = function(_, a, b) a, b = a or 0, b or 1 return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end } end }
-- walking is a straight line, the ground (if GROUND is set) flat at height 0. Put in front of a test: keeper/server_test, creatures/test.
math.randomseed(7)
local T, coros, logs = 0, {}, {}
os = { clock = function() return T end }
warn = function(...) error("warned: " .. table.concat({ ... }, " ")) end
CFrame.lookAt = CFrame.lookAt or function(at, to)
	local z = (at - to).Unit
	local x = Vector3.yAxis:Cross(z).Unit
	return CFrame.fromMatrix(at, x, z:Cross(x), z)
end
Color3.new = Color3.new or function() return Color3.fromRGB(0, 0, 0) end
RaycastParams = { new = function() return {} end }
local function resume(co, ...) local ok, err = coroutine.resume(co, ...) if not ok then error(tostring(err) .. "\n" .. debug.traceback(co)) end end
task = {
	spawn = function(f, ...) resume(coroutine.create(f), ...) end,
	delay = function(s, f, ...) local a = table.pack(...) table.insert(coros, { T + s, coroutine.create(function() f(table.unpack(a, 1, a.n)) end) }) end,
	wait = function(s) table.insert(coros, { T + (s or 1 / 60), coroutine.running() }) coroutine.yield() return s end,
}
local function signal()
	local s = { fns = {} }
	function s:Connect(f) local c = {} s.fns[c] = f function c.Disconnect() s.fns[c] = nil end return c end
	function s:Once(f) local c c = s:Connect(function(...) c.Disconnect() f(...) end) return c end
	function s:Fire(...) for _, f in table.clone(s.fns) do task.spawn(f, ...) end end
	return s
end
local tagged, taggings = {}, {}
local function tagging(tag) taggings[tag] = taggings[tag] or { added = signal(), removed = signal() } return taggings[tag] end
function UNTAGGED(tag) return tagging(tag).removed end
local I, SIGNALS = {}, { AncestryChanged = true, Event = true, Died = true, HealthChanged = true, AttributeChanged = true, OnServerEvent = true, PlayerAdded = true, CharacterAdded = true, Heartbeat = true, DescendantAdded = true, DescendantRemoving = true }
local made, kindOf = setmetatable({}, { __mode = "k" }), typeof
function typeof(x) return if made[x] then "Instance" else kindOf(x) end
local function new(class, name, parent, props)
	local o = setmetatable({}, { __index = nil })
	local v = { ClassName = class, Name = name or class, kids = {}, attrs = {}, sig = {} }
	made[o] = true
	setmetatable(o, { __index = function(_, k)
		if v[k] ~= nil then return v[k] end
		if SIGNALS[k] then v[k] = signal() return v[k] end
		if k == "Position" then return v.CFrame.Position end
		return I[k]
	end, __newindex = function(_, k, x)
		if k == "Parent" then
			local old = v.Parent
			if old then table.remove(old.kids, table.find(old.kids, o)) end
			v.Parent = x
			if x then table.insert(x.kids, o) end
			if v.AncestryChanged then v.AncestryChanged:Fire(o, x) end
			if x == nil then for _, tag in v.tags or {} do UNTAGGED(tag):Fire(o) end end
			return
		end
		if k == "Health" and v.Health then x = math.clamp(x, 0, v.MaxHealth) end
		v[k] = x
		if v.sig["@" .. k] then v.sig["@" .. k]:Fire() end
		if k == "Health" and v.HealthChanged then v.HealthChanged:Fire(x) end
		if k == "Health" and x == 0 and v.Died and v.EvaluateStateMachine ~= false then v.Died:Fire() end -- as in the engine: one that doesn't think never notices
	end })
	for k, x in props or {} do o[k] = x end
	if parent then o.Parent = parent end
	return o
end
function I.Destroy(o) if o.Parent then o.Parent = nil end end
function I.IsA(o, c) return o.ClassName == c or c == "BasePart" and (o.ClassName == "Part" or o.ClassName == "MeshPart") end
function I.FindFirstChild(o, n) for _, k in o.kids do if k.Name == n then return k end end return nil end
I.WaitForChild = function(o, n) return assert(I.FindFirstChild(o, n), n) end
function I.FindFirstChildOfClass(o, c) for _, k in o.kids do if k.ClassName == c then return k end end return nil end
function I.FindFirstChildWhichIsA() return nil end
function I.GetAttribute(o, n) return o.attrs[n] end
function I.SetAttribute(o, n, x) o.attrs[n] = x if o.sig[n] then o.sig[n]:Fire() end end
function I.GetAttributeChangedSignal(o, n) o.sig[n] = o.sig[n] or signal() return o.sig[n] end
function I.GetPropertyChangedSignal(o, n) return I.GetAttributeChangedSignal(o, "@" .. n) end
function I.PivotTo(o, cf) o:FindFirstChild("HumanoidRootPart").CFrame = cf end
function I.GetPivot(o) return o:FindFirstChild("HumanoidRootPart").CFrame end
function I.GetScale() return 1 end
function I.GetExtentsSize(o) return o:FindFirstChild("HumanoidRootPart").Size or Vector3.new(4, 5, 1) end
function I.SetNetworkOwner() end
function I.Emit() end
function I.TakeDamage(o, x) o.Health -= x end
function I.MoveTo(o, p) o.goal, o.way = p, nil end
function I.Move(o, way) o.goal, o.way = nil, if way.Magnitude > 0.01 then way else nil end
function I.Raycast(_, from, way) -- flat ground at 0
	if GROUND and from.Y > 0 and from.Y + way.Y < 0 then return { Position = from + way * (from.Y / -way.Y), Normal = Vector3.yAxis } end
	return nil
end
function I.GetChildren(o) return table.clone(o.kids) end
function I.GetDescendants(o) local r = {} local function walk(x) for _, k in x.kids do table.insert(r, k) walk(k) end end walk(o) return r end
function I.IsDescendantOf(o, x) local a = o.Parent while a and a ~= x do a = a.Parent end return a == x end
function I.FindFirstAncestorWhichIsA(o, c) local a = o.Parent while a and not a:IsA(c) do a = a.Parent end return a end
function I.SetStateEnabled() end
function I.AddTag() end
function I.GetServerTimeNow() return T end
function I.Invoke(o, ...) return o.OnInvoke(...) end
function I.GetNetworkPing() return 0 end
function I.FireAllClients(_, ...) table.insert(logs, table.pack(...)) end
function I.FireClient() end
function I.Fire(o, ...) o.Event:Fire(...) end

workspace = new("Workspace")
Instance = { new = function(c) return new(c) end }
local rs, ss, sss = new("ReplicatedStorage"), new("ServerStorage"), new("ServerScriptService")
local function body(parent)
	local m = new("Model", "Body", parent)
	new("Part", "HumanoidRootPart", m, { CFrame = CFrame.new(0, 3, 0), AssemblyLinearVelocity = Vector3.zero })
	new("Humanoid", "Humanoid", m, { Health = 100, MaxHealth = 100, WalkSpeed = 16, FloorMaterial = "Ground" })
	return m
end
local players = {}
local services = {
	Players = { PlayerAdded = signal(), GetPlayers = function() return players end, CreateHumanoidModelFromDescription = function() return body(nil) end },
	RunService = { Heartbeat = signal(), PreAnimation = signal(), IsStudio = function() return true end },
	CollectionService = { GetTagged = function(_, tag) return tagged[tag] or {} end,
		GetInstanceAddedSignal = function(_, tag) return tagging(tag).added end, GetInstanceRemovedSignal = function(_, tag) return tagging(tag).removed end,
		AddTag = function(_, o, tag) o.tags = o.tags or {} table.insert(o.tags, tag) tagged[tag] = tagged[tag] or {} table.insert(tagged[tag], o) tagging(tag).added:Fire(o) end },
	ReplicatedStorage = { WaitForChild = function(_, n) return { __mod = n } end, FindFirstChild = function(_, n) return rs:FindFirstChild(n) end },
	ServerScriptService = { WaitForChild = function(_, n) return { __mod = n } end, FindFirstChild = function() return nil end },
	ServerStorage = ss,
}
game = { GetService = function(_, n) return services[n] end }
local limbs = 0
CACHE.LimbService = { track = function() end, fought = function() end, hit = function() limbs += 1 return "Torso" end }
CACHE.StyleService = true
CACHE.WeaponModels = { ensure = function() end }
services.ReplicatedStorage.kids = rs.kids

local function run(seconds, each)
	for _ = 1, math.round(seconds * 60) do
		T += 1 / 60
		for i = #coros, 1, -1 do
			local c = coros[i]
			if T >= c[1] - 1e-6 then table.remove(coros, i) resume(c[2]) end
		end
		for _, m in workspace.kids do -- walking
			local hum, root = m:FindFirstChild("Humanoid"), m:FindFirstChild("HumanoidRootPart")
			if hum and hum.goal then
				local to = (hum.goal - root.Position) * Vector3.new(1, 0, 1)
				if to.Magnitude < 0.2 then hum.goal = nil else root.CFrame += to.Unit * math.min(to.Magnitude, hum.WalkSpeed / 60) end
			end
		end
		services.RunService.Heartbeat:Fire(1 / 60)
		if each then each() end
	end
end
