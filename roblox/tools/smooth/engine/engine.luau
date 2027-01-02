-- A strict stand-in for the Roblox engine: runs the game's own scripts outside Studio and refuses what the engine refuses.
-- Needs: api.luau (make_api.py), tree.luau (make_tree.py), datatypes.luau. API: see README.md; the run itself is a play file (boot.luau).
-- Known limits: hardly any physics (walking and turning, no falling, no collisions), no drawing, a flat ground at height 0, no loading from the internet.
local api = require("./api")
local D = require("./datatypes")
local kindOf = D.kindOf
local E = { log = {}, count = {}, gaps = {}, now = 0, frame = 0, budget = 0 }
local clock0 = os.clock()

-- which side a thread runs on, and for which script
local threads = setmetatable({}, { __mode = "k" }) :: any
local current = { side = "server", name = "?" }
local function ctx() return threads[coroutine.running()] or current end

local function place(level)
	for l = level or 3, level and level + 25 or 28 do
		local s, n = debug.info(l, "sl")
		if not s then break end
		if n > 0 and not s:match("^[%./]") and not s:match("luau$") then return s .. ":" .. n end
	end
	return "?"
end
local function note(kind, text, at)
	if text:find("Requested module experienced", 1, true) then kind = "AFTER" end
	local key = kind .. "|" .. text:gsub("%d%d%d+", "N") .. "|" .. (at or "")
	local e = E.count[key]
	if e then e.n += 1 return end
	e = { kind = kind, text = text, at = at, n = 1, side = ctx().side, t = E.now }
	E.count[key] = e
	table.insert(E.log, e)
end
E.note = note
local function gap(what) if not E.gaps[what] then E.gaps[what] = place(3) end end

-- enums
local Enum = {}
local EnumMT = { __type = "Enum", __tostring = function(s) return rawget(s, "_name") end }
EnumMT.__index = function(s, k)
	if k == "GetEnumItems" then return function() return table.clone(rawget(s, "_list")) end end
	if k == "FromName" then return function(_, n) return rawget(s, "_items")[n] end end
	if k == "FromValue" then return function(_, n) for _, i in rawget(s, "_list") do if i.Value == n then return i end end return nil end end
	local i = rawget(s, "_items")[k]
	if not i then error(("%s is not a valid member of \"Enum.%s\""):format(tostring(k), rawget(s, "_name")), 2) end
	return i
end
local ItemMT = { __type = "EnumItem", __tostring = function(s) return "Enum." .. tostring(rawget(s, "EnumType")) .. "." .. rawget(s, "Name") end }
ItemMT.__index = function(s, k) if k == "IsA" then return function(_, n) return tostring(rawget(s, "EnumType")) == n end end error(tostring(k) .. " is not a valid member of EnumItem", 2) end
for name, list in api.enum do
	local e = { _name = name, _items = {}, _list = {} }
	setmetatable(e, EnumMT)
	for _, p in list do local i = setmetatable({ Name = p[1], Value = p[2], EnumType = e }, ItemMT) e._items[p[1]] = i table.insert(e._list, i) end
	Enum[name] = e
end
setmetatable(Enum, { __index = function(_, k) if k == "GetEnums" then return function() local o = {} for n, v in Enum do table.insert(o, v) end return o end end error(tostring(k) .. " is not a valid member of \"Enum\"", 2) end })
D.withEnums(Enum)
local function byValue(e, v) for _, i in rawget(e, "_list") do if i.Value == v then return i end end return nil end

-- members of a class, its own and inherited
local classes = api.class
local lookup = {}
local function member(class, k)
	local c = lookup[class]
	if not c then c = {} lookup[class] = c end
	local m = c[k]
	if m == nil then
		m = false
		local n = class
		while n do
			local d = classes[n]
			if not d then break end
			if d.p[k] then m = { "p", d.p[k][1], d.p[k][2] } break end
			if d.m[k] then m = { "m", d.m[k][1], d.m[k][2] } break end
			n = d.super
		end
		c[k] = m
	end
	return m
end
-- old names the engine still takes, and what @rbxts/types leaves out
local EXTRA = {
	Instance = { p = { Changed = { "RBXScriptSignal<>", true }, childAdded = { "RBXScriptSignal<>", true } }, m = { Remove = { {}, "void" }, clone = { {}, "Instance" }, destroy = { {}, "void" }, FindFirstAncestor = { { { "string", false, false } }, "Instance | undefined" } } },
	BasePart = { p = { Velocity = { "Vector3", false }, RotVelocity = { "Vector3", false }, BrickColor = { "BrickColor", false }, Rotation = { "Vector3", false } }, m = {} },
	MeshPart = { p = { MeshContent = { "Content", false }, MeshSize = { "Vector3", true } }, m = {} },
	GuiObject = { p = { Transparency = { "number", false }, BorderColor3 = { "Color3", false } }, m = {} },
	Humanoid = { p = {}, m = { LoadAnimation = { { { "Animation", false, false } }, "AnimationTrack" } } },
	Players = { p = { LocalPlayer = { "Player | undefined", true } }, m = {} },
	TextLabel = { p = { Font = { "Enum.Font", false }, FontSize = { "Enum.FontSize", false } }, m = {} },
	TextButton = { p = { Font = { "Enum.Font", false }, FontSize = { "Enum.FontSize", false } }, m = {} },
	TextBox = { p = { Font = { "Enum.Font", false }, FontSize = { "Enum.FontSize", false } }, m = {} },
	Workspace = { p = { Terrain = { "Terrain", true } }, m = {} },
	DataModel = { p = { Workspace = { "Workspace", true }, PrivateServerId = { "string", true }, PrivateServerOwnerId = { "number", true }, JobId = { "string", true }, PlaceVersion = { "number", true } }, m = {} },
	Player = { p = { CharacterAppearanceLoaded = { "RBXScriptSignal<>", true } }, m = {} },
}
for c, x in EXTRA do for k, v in x.p do if classes[c] then classes[c].p[k] = classes[c].p[k] or v end end for k, v in x.m do if classes[c] then classes[c].m[k] = classes[c].m[k] or v end end end
local isaCache = {}
local function isa(class, want)
	local key = class .. "|" .. want
	local v = isaCache[key]
	if v == nil then
		v = false
		local n = class
		while n do if n == want then v = true break end n = classes[n] and classes[n].super end
		isaCache[key] = v
	end
	return v
end

-- does a value fit a type of the list? returns fits, value as the engine would keep it
local Inst = {} -- the metatable of instances
local function isInst(v) return type(v) == "table" and getmetatable(v) == Inst end
local RECORD = { Vector3 = true, Vector2 = true, CFrame = true, Color3 = true, UDim = true, UDim2 = true, NumberRange = true, NumberSequence = true, ColorSequence = true, Rect = true, Font = true, Content = true, BrickColor = true, TweenInfo = true, RaycastParams = true, OverlapParams = true, PhysicalProperties = true, Region3 = true, Ray = true, DateTime = true, buffer = true }
local checkers = {}
local function checker(t)
	local c = checkers[t]
	if c then return c end
	local base = t:gsub("%s*|%s*undefined", "")
	local optional = base ~= t
	local en = base:match("^CastsToEnum<Enum%.(%w+)>$") or base:match("^Enum%.(%w+)$")
	local one
	if en then
		one = function(v)
			if kindOf(v) == "EnumItem" then return v.EnumType == Enum[en], v end
			if type(v) == "string" then local i = rawget(Enum[en], "_items")[v] return i ~= nil, i end
			if type(v) == "number" then local i = byValue(Enum[en], v) return i ~= nil, i end
			return false
		end
	elseif base == "number" then one = function(v) if type(v) == "string" and tonumber(v) then return true, tonumber(v) end return type(v) == "number", v end
	elseif base == "string" or base == "ContentId" or base == "ProtectedString" or base == "BinaryString" then one = function(v) if type(v) == "number" then return true, tostring(v) end return type(v) == "string", v end
	elseif base == "boolean" then one = function(v) return type(v) == "boolean", v end
	elseif base == "Callback" or base:match("=>") then one = function(v) return type(v) == "function", v end
	elseif base:match("^Array<") or base == "object" then
		local inner = base == "Array<Instance>"
		one = function(v) if kindOf(v) ~= "table" then return false end if inner then for _, x in v do if not isInst(x) then return false end end end return true, v end
	elseif base == "Content" then one = function(v) return kindOf(v) == "Content", v end
	elseif RECORD[base] then one = function(v) return kindOf(v) == base, v end
	elseif classes[base] then one = function(v) return isInst(v) and isa(v._.class, base), v end
	else one = function(v) return true, v end optional = true end
	c = { one = one, optional = optional, name = en and "Enum." .. en or base }
	checkers[t] = c
	return c
end
local function show(v) if v == nil then return "nil" end if isInst(v) then return v._.class end return kindOf(v) end

-- signals
local Sig = { __type = "RBXScriptSignal" } Sig.__index = Sig
local Con = { __type = "RBXScriptConnection" } Con.__index = Con
local function signal(name) return setmetatable({ name = name, list = {}, waits = {} }, Sig) end
E.signal = signal
local run
local function connect(s, f, once)
	if type(f) ~= "function" then error("Attempt to connect failed: Passed value is not a function", 3) end
	local c = setmetatable({ Connected = true, s = s, f = f, once = once, ctx = ctx() }, Con)
	table.insert(s.list, c)
	return c
end
function Sig:Connect(f) return connect(self, f) end
function Sig:ConnectParallel(f) return connect(self, f) end
function Sig:Once(f) return connect(self, f, true) end
function Sig:Wait() local co = coroutine.running() table.insert(self.waits, co) return coroutine.yield() end
function Con:Disconnect() if self.Connected then self.Connected = false local i = table.find(self.s.list, self) if i then self.s.list = table.clone(self.s.list) table.remove(self.s.list, i) end end end
function Sig:fire(...)
	if #self.list > 0 then
		for _, c in self.list do
			if c.Connected then if c.once then c:Disconnect() end run(c.f, c.ctx, ...) end
		end
	end
	if #self.waits > 0 then
		local w = self.waits
		self.waits = {}
		for _, co in w do E.resume(co, ...) end
	end
end
function Sig:fireFor(side, ...) for _, c in self.list do if c.Connected and c.ctx.side == side then if c.once then c:Disconnect() end run(c.f, c.ctx, ...) end end local w = self.waits self.waits = {} for _, co in w do if (threads[co] or current).side == side then E.resume(co, ...) else table.insert(self.waits, co) end end end

-- threads
local function clean(err) return (tostring(err):gsub('%[string "@?([^"]-)"%]', "%1"):gsub("^@", "")) end
E.clean = clean
function E.trace(tr) -- the two nearest lines of the game's own scripts
	local o = {}
	for l in tr:gmatch("[^\n]+") do local c = clean(l) if not c:match("^%./") and not c:match("^/") and not c:match("boot%.luau") and #o < 3 then table.insert(o, c) end end
	return table.concat(o, " < ")
end
local depth = 0
function E.resume(co, ...)
	local c = threads[co]
	local was = current
	if c then current = c end
	depth += 1
	local t = os.clock()
	if depth > 60 then depth -= 1 current = was note("ERROR", "Maximum event re-entrancy depth exceeded", c and c.name) return end
	local ok, err = coroutine.resume(co, ...)
	depth -= 1
	current = was
	local spent = os.clock() - t
	if depth == 0 and spent > 0.5 then note("SLOW", ("%.1f s in one go (stand-in time)"):format(spent), c and c.name) end
	if not ok then
		note("ERROR", clean(err), E.trace(debug.traceback(co)))
	end
	return ok, err
end
function run(f, c, ...)
	local co = coroutine.create(f)
	threads[co] = c
	E.resume(co, ...)
	return co
end
E.run = run
local timers, later = {}, {}
local cancelled = setmetatable({}, { __mode = "k" }) :: any
local function thread(f, c) if type(f) == "thread" then return f end if type(f) ~= "function" then error("invalid argument #1 (function or thread expected, got " .. kindOf(f) .. ")", 3) end local co = coroutine.create(f) threads[co] = c return co end
local task = {}
function task.spawn(f, ...) local co = thread(f, ctx()) E.resume(co, ...) return co end
function task.defer(f, ...) local co = thread(f, ctx()) table.insert(later, { co, table.pack(...) }) return co end
function task.delay(t, f, ...) if type(t) ~= "number" then error("invalid argument #1 to 'delay' (number expected, got " .. kindOf(t) .. ")", 2) end local co = thread(f, ctx()) table.insert(timers, { E.now + math.max(t, 0), co, table.pack(...) }) return co end
function task.wait(t) if t ~= nil and type(t) ~= "number" then error("invalid argument #1 to 'wait' (number expected, got " .. kindOf(t) .. ")", 2) end local co = coroutine.running() local from = E.now table.insert(timers, { E.now + math.max(t or 0, 1e-4), co, nil, from }) return coroutine.yield() end
function task.cancel(co) if type(co) ~= "thread" then error("invalid argument #1 to 'cancel' (thread expected, got " .. kindOf(co) .. ")", 2) end cancelled[co] = true if coroutine.status(co) == "suspended" then coroutine.close(co) end end
function task.synchronize() end task.desynchronize = task.synchronize
E.task = task

-- instances
local world
local sources = {}
local tags, tagSignals = {}, {}
local debugId = 0
local DEFAULT = { number = 0, string = "", ContentId = "", boolean = false, Vector3 = D.Vector3.zero, Vector2 = D.Vector2.zero, CFrame = D.CFrame.identity, Color3 = D.Color3.new(1, 1, 1), UDim = D.UDim.new(0, 0), UDim2 = D.UDim2.new(0, 0, 0, 0), Content = D.Content.none, NumberRange = D.NumberRange.new(0, 0), NumberSequence = D.NumberSequence.new(1), ColorSequence = D.ColorSequence.new(D.Color3.new(1, 1, 1)), Rect = D.Rect.new(0, 0, 0, 0), BrickColor = D.BrickColor.new(194), Font = D.Font.new("rbxasset://fonts/families/SourceSansPro.json"), ProtectedString = "", BinaryString = "" }
local FIRST = { -- what a new one starts with where nought would be wrong
	BasePart = { Size = D.Vector3.new(4, 1, 2), CanCollide = true, CanTouch = true, CanQuery = true, CastShadow = true, Color = D.Color3.new(0.64, 0.64, 0.65), CollisionGroup = "Default", Material = Enum.Material.Plastic, Mass = 10, AssemblyMass = 10 },
	MeshPart = { Size = D.Vector3.one, MeshSize = D.Vector3.one }, SpecialMesh = { Scale = D.Vector3.one },
	GuiObject = { Visible = true, BackgroundTransparency = 0, ZIndex = 1, AbsoluteSize = D.Vector2.new(100, 100) }, LayerCollector = { Enabled = true, AbsoluteSize = D.Vector2.new(1920, 1080) },
	Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 16, JumpPower = 50, HipHeight = 2, AutoRotate = true, FloorMaterial = Enum.Material.Grass, RigType = Enum.HumanoidRigType.R15 },
	Camera = { ViewportSize = D.Vector2.new(1920, 1080), FieldOfView = 70, NearPlaneZ = -0.1, CameraType = Enum.CameraType.Custom }, Sound = { Volume = 0.5, PlaybackSpeed = 1, IsLoaded = true, TimeLength = 1 },
	Workspace = { Gravity = 196.2, StreamingEnabled = true, StreamingTargetRadius = 1024, StreamingMinRadius = 64 }, ProximityPrompt = { Enabled = true, MaxActivationDistance = 10 }, ScreenGui = { Enabled = true }, ParticleEmitter = { Enabled = true, TimeScale = 1, Rate = 20 }, Beam = { Enabled = true, Segments = 10, Width0 = 1, Width1 = 1 },
	Trail = { Enabled = true }, Highlight = { Enabled = true }, Light = { Enabled = true, Brightness = 1 }, AnimationTrack = { Length = 1, Speed = 1 }, EditableImage = { Size = D.Vector2.new(64, 64) }, UIScale = { Scale = 1 }, Player = { UserId = 1234, DisplayName = "Tester" }, Motor6D = { Enabled = true }, Constraint = { Enabled = true }, AlignOrientation = { Responsiveness = 10, MaxAngularVelocity = 1e9 }, AnimationConstraint = { Enabled = true }, Model = {}, Atmosphere = { Density = 0.3 }, UserInputService = { KeyboardEnabled = true, MouseEnabled = true }, Lighting = { ClockTime = 12 }, UserGameSettings = { SavedQualityLevel = Enum.SavedQualitySetting.Automatic }, DataModel = { PlaceId = 1, GameId = 1, JobId = "test", PrivateServerId = "" }, IKControl = { Enabled = true, Weight = 1 }, WrapTarget = {}, TextLabel = { TextBounds = D.Vector2.new(50, 14), TextSize = 14 }, TextButton = { TextBounds = D.Vector2.new(50, 14), TextSize = 14, AutoButtonColor = true, Active = true }, TextBox = { TextBounds = D.Vector2.new(50, 14), TextSize = 14 }, UIGridStyleLayout = { AbsoluteContentSize = D.Vector2.new(100, 100) }, Mouse = { X = 960, Y = 540 },
}
local firsts = {}
local function first(class, k)
	local f = firsts[class]
	if not f then f = {} local chain = {} local n = class while n do table.insert(chain, 1, n) n = classes[n] and classes[n].super end for _, c in chain do if FIRST[c] then for a, b in FIRST[c] do f[a] = b end end end firsts[class] = f end
	return f[k]
end
local M = {} -- methods by name; the class list decides who has them
local PER = {} -- methods by class.name where one name means two things
local GET = {} -- computed properties by name
local byClass = {} -- every living instance of a class that the loop needs
local function raw(class, name)
	debugId += 1
	return setmetatable({ _ = { class = class, name = name or class, kids = {}, p = {}, at = {}, id = debugId } }, Inst)
end
local function full(o) local n = { o._.name } local p = o._.parent while p and p ~= world do table.insert(n, 1, p._.name) p = p._.parent end return table.concat(n, ".") end
E.full = full
local function sigOf(o, k) local s = o._.sig if not s then s = {} o._.sig = s end local x = s[k] if not x then x = signal(k) s[k] = x end return x end
local function hear(o, k, ...) local s = o._.sig if s and s[k] then s[k]:fire(...) end end
local function changed(o, k) local s = o._.sig if s then if s["~" .. k] then s["~" .. k]:fire() end if s.Changed then if isa(o._.class, "ValueBase") then if k == "Value" then s.Changed:fire(o._.p.Value) end else s.Changed:fire(k) end end end end
local function inWorld(o) local n = o while n do if n == world then return true end n = n._.parent end return false end
local function eachTag(o, f) if o._.tags then for t in o._.tags do f(t) end end for _, c in o._.kids do eachTag(c, f) end end
local function tagged(name) local t = tags[name] if not t then t = {} tags[name] = t end return t end
local function tagSig(name, k) local t = tagSignals[name] if not t then t = { add = signal("tag+" .. name), rem = signal("tag-" .. name) } tagSignals[name] = t end return t[k] end
local function setTagged(o, on) -- an instance and what hangs under it came into the world, or left it
	local function w(x)
		if x._.tags then for t in table.clone(x._.tags) do if on then if not tagged(t)[x] then tagged(t)[x] = true tagSig(t, "add"):fire(x) end elseif tagged(t)[x] then tagged(t)[x] = nil tagSig(t, "rem"):fire(x) end end end
		for _, c in table.clone(x._.kids) do w(c) end
	end
	w(o)
end
local function up(o, k, d) local n = o while n do hear(n, k, d) n = n._.parent end end
-- Joints. A part that is not anchored and hangs (also through others) on one that is, goes where that one goes. Only while both are in the world, as in the engine.
local function holds(part) -- is it carried by something anchored?
	local n = 0
	while part and n < 50 do if part._.p.Anchored then return true end local j = part._.joint part = j and j._.p.Part0 if part == E.NIL then part = nil end n += 1 end
	return false
end
E.holds = holds
E.writes = { parts = 0, joints = 0, by = {} } -- what the client's own scripts moved (see E.moved)
local function moved(kind, n) if E.player and E.writes then local w = E.writes w[kind] += n if w.by then local k = place(4) w.by[k] = (w.by[k] or 0) + n end end end
E.moved = moved
local follow
local function seat(j)
	local a, b = j._.p.Part0, j._.p.Part1
	if not a or not b or a == E.NIL or b == E.NIL or j._.dead or b._.p.Anchored or not inWorld(a) or not inWorld(b) or not inWorld(j) or not holds(a) then return end
	local I = D.CFrame.identity
	b._.p.CFrame = (a._.p.CFrame or I) * (j._.p.C0 or I) * (j._.p.Transform or I) * (j._.p.C1 or I):Inverse()
	changed(b, "CFrame")
	follow(b)
end
function follow(a) local r = a._.rides if r then for j in r do seat(j) end end end
local function join(j, k, old, new)
	if k == "Part0" then
		if old and old ~= E.NIL and old._.rides then old._.rides[j] = nil end
		if new and new ~= E.NIL then new._.rides = new._.rides or {} new._.rides[j] = true end
	elseif k == "Part1" then
		if old and old ~= E.NIL and old._.joint == j then old._.joint = nil end
		if new and new ~= E.NIL then new._.joint = j end
	end
	seat(j)
end
local function enter(o) if isa(o._.class, "BasePart") then if o._.joint then seat(o._.joint) end follow(o) elseif isa(o._.class, "JointInstance") then seat(o) end for _, c in o._.kids do enter(c) end end
local function setParent(o, p, quiet)
	local i = o._
	if p == i.parent then return end
	if i.dead then error(("The Parent property of %s is locked, current parent: NULL, new parent %s"):format(i.name, p and p._.name or "NULL"), 3) end
	if p == o then error("Attempt to set " .. full(o) .. " as its own parent", 3) end
	local n = p
	while n do if n == o then error(("Attempt to set parent of %s to %s would result in circular reference"):format(full(o), full(p)), 3) end n = n._.parent end
	local old, was = i.parent, inWorld(o)
	if old then
		local function w(d) up(old, "DescendantRemoving", d) for _, c in d._.kids do w(c) end end
		if not quiet then w(o) end
		local k = old._.kids
		local at = table.find(k, o) if at then table.remove(k, at) end
		hear(old, "ChildRemoved", o)
	end
	i.parent = p
	if p then
		table.insert(p._.kids, o)
		hear(p, "ChildAdded", o)
		local function w(d) up(p, "DescendantAdded", d) for _, c in table.clone(d._.kids) do w(c) end end
		if not quiet then w(o) end
	end
	local is = p and inWorld(p) or false
	if was ~= is then setTagged(o, is) if is and E.player then enter(o) end end
	changed(o, "Parent") hear(o, "AncestryChanged", o, p)
	if E.onParent then E.onParent(o, p) end
end
local function same(a, b) return a == b end
local function setProp(o, k, v, level)
	local i = o._
	if k == "Parent" then if v ~= nil and not isInst(v) then error(("Invalid argument #3 (Instance expected, got %s)"):format(show(v)), level + 1) end return setParent(o, v) end
	local m = member(i.class, k)
	if not m then error(("%s is not a valid member of %s \"%s\""):format(tostring(k), i.class, full(o)), level + 1) end
	if m[1] == "m" then
		if k == "OnServerInvoke" or k == "OnClientInvoke" or k == "OnInvoke" then i.p[k] = v i.p[k .. "@"] = ctx() return end
		error(("%s is not a valid member of %s \"%s\" (it is a function)"):format(k, i.class, full(o)), level + 1)
	end
	if k == "OnServerInvoke" or k == "OnClientInvoke" or k == "OnInvoke" or m[2]:match("=>") and not m[2]:match("^RBX") then i.p[k] = v i.p[k .. "@"] = ctx() return end
	if m[2]:match("^RBXScriptSignal") then error(("%s is a signal of %s"):format(k, i.class), level + 1) end
	if m[3] and not E.edit then error(("Unable to assign property %s. Property is read only"):format(k), level + 1) end
	local c = checker(m[2])
	if v == nil then
		if not c.optional and not classes[c.name] then error(("Invalid argument #3 (%s expected, got nil) [%s.%s]"):format(c.name, i.class, k), level + 1) end
	else
		local ok, kept = c.one(v)
		if not ok then error(("Unable to assign property %s. %s expected, got %s"):format(k, c.name, show(v)), level + 1) end
		v = kept
		if D.isNaN(v) then note("NAN", ("%s.%s set to a number that is none (NaN)"):format(i.class, k), place(3)) end
	end
	if k == "Name" then i.name = v changed(o, k) return end
	if isa(i.class, "BasePart") then
		if k == "Position" then k = "CFrame" local was = i.p.CFrame or D.CFrame.identity v = D.CFrame.fromMatrix(v, was.XVector, was.YVector, was.ZVector)
		elseif k == "Orientation" or k == "Rotation" then k = "CFrame" v = D.CFrame.fromEulerAnglesYXZ(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)) + o.Position
		elseif k == "BrickColor" then k = "Color" v = v.Color end
	elseif isa(i.class, "Attachment") then
		if k == "Position" then k = "CFrame" v = (i.p.CFrame or D.CFrame.identity).Rotation + v
		elseif k == "WorldCFrame" then local p = i.parent k = "CFrame" v = (if p then p.CFrame else D.CFrame.identity):Inverse() * v
		elseif k == "WorldPosition" then local p = i.parent k = "CFrame" v = (if p then p.CFrame else D.CFrame.identity):Inverse() * D.CFrame.new(v) end
	end
	local was = i.p[k]
	i.p[k] = if v == nil then E.NIL else v
	if isa(i.class, "JointInstance") and (k == "Part0" or k == "Part1") then join(o, k, was, v) elseif isa(i.class, "JointInstance") and (k == "C0" or k == "C1" or k == "Transform") then moved("joints", 1) seat(o)
	elseif k == "CFrame" and isa(i.class, "BasePart") then
		moved("parts", 1)
		if i.joint and not i.p.Anchored and holds(o) then note("WARN", "CFrame set on a part that hangs on a joint: the whole body would jump", place(3)) end
		follow(o)
	elseif k == "Anchored" and i.joint then seat(i.joint) end
	if was ~= v then changed(o, k) if k == "Health" and i.class == "Humanoid" then hear(o, "HealthChanged", v) if v <= 0 and not i.p.died then i.p.died = true hear(o, "Died") end end end
end
E.NIL = setmetatable({}, { __type = "nil" })
local function zero(t)
	local d = DEFAULT[t]
	if d ~= nil then return d end
	local e = t:match("^Enum%.(%w+)$")
	if e then return rawget(Enum[e], "_list")[1] end
	return nil
end
local function getProp(o, k, level)
	local i = o._
	if k == "Name" then return i.name elseif k == "ClassName" then return i.class elseif k == "Parent" then return i.parent end
	local m = member(i.class, k)
	if m and m[1] == "m" then return (E.method(i.class, k, m)) end
	if m then
		local v = i.p[k]
		if v ~= nil then if v == E.NIL then return nil end return v end
		local g = GET[k]
		if g then local x = g(o) if x ~= nil then if x == E.NIL then return nil end return x end end
		if m[2]:match("^RBXScriptSignal") or k == "Changed" then return sigOf(o, k) end
		if k:match("^On%w*Invoke$") then error(k .. " is a callback member of " .. i.class .. "; you can only set the callback value, get is not available", level + 1) end
		local f = first(i.class, k)
		if f ~= nil then return f end
		local z = zero(m[2])
		if z == nil and not m[2]:match("undefined") and not classes[m[2]] then gap(("value of %s.%s (%s)"):format(i.class, k, m[2])) end
		return z
	end
	for _, c in i.kids do if c._.name == k then return c end end
	error(("%s is not a valid member of %s \"%s\""):format(tostring(k), i.class, full(o)), level + 1)
end
Inst.__type = "Instance"
Inst.__index = function(o, k) return getProp(o, k, 2) end
Inst.__newindex = function(o, k, v) setProp(o, k, v, 2) end
Inst.__tostring = function(o) return o._.name end
Inst.__eq = function(a, b) return rawequal(a, b) end

-- calls, with their arguments checked against the list
local RETURNS = { number = 0, string = "", boolean = false, Vector3 = D.Vector3.zero, Vector2 = D.Vector2.zero, CFrame = D.CFrame.identity }
local made = {}
function E.method(class, k, m)
	local key = class .. "." .. k
	local f = made[key]
	if f then return f end
	local args, ret = {}, m[3]
	for i, a in m[2] do args[i] = { checker(a[1]), a[2], a[3] } end
	local body = nil
	local n = class
	while n and not body do body = PER[n .. "." .. k] n = classes[n] and classes[n].super end
	body = body or M[k]
	if not body then
		local r = RETURNS[ret]
		if ret:match("^Array<") or ret == "object" then body = function() return {} end
		elseif ret == "void" or ret:match("undefined") then body = function() return nil end
		elseif r ~= nil then body = function() return r end
		elseif ret:match("^RBXScriptSignal") then body = function(s, x) return sigOf(s, k .. tostring(x)) end
		elseif classes[ret] then body = function() return raw(ret) end
		else body = function() return nil end end
		local inner = body
		body = function(...) gap("call " .. key .. " answers nothing real") return inner(...) end
	end
	local needs = 0
	for i, a in args do if not a[2] and not a[1].optional then needs = i end end
	f = function(self, ...)
		if not isInst(self) then error(("Expected ':' not '.' calling member function %s"):format(k), 2) end
		if not isa(self._.class, class) and not member(self._.class, k) then error(("%s is not a valid member of %s"):format(k, self._.class), 2) end
		local n = select("#", ...)
		if n == 0 and needs == 0 then return body(self) end
		local v = { ... }
		for i, a in args do
			if a[3] then break end
			local x = v[i]
			if x == nil then if not a[2] and not a[1].optional then error(("Argument %d missing or nil (%s:%s, %s expected)"):format(i, class, k, a[1].name), 2) end
			else
				local ok, kept = a[1].one(x)
				if not ok then error(("Unable to cast %s to %s (argument %d of %s:%s)"):format(show(x), a[1].name, i, class, k), 2) end
				if D.isNaN(x) then note("NAN", ("argument %d of %s:%s is a number that is none (NaN)"):format(i, class, k), place(3)) end
				v[i] = kept
			end
		end
		return body(self, table.unpack(v, 1, math.max(n, #args)))
	end
	made[key] = f
	return f
end
E.M, E.PER, E.GET, E.raw, E.isa, E.member, E.sigOf, E.hear, E.isInst = M, PER, GET, raw, isa, member, sigOf, hear, isInst

local function new(class, parent)
	if type(class) ~= "string" then error("invalid argument #1 to 'new' (string expected, got " .. kindOf(class) .. ")", 2) end
	local c = classes[class]
	if not c or not c.made then error(("Unable to create an Instance of type \"%s\""):format(class), 2) end
	local o = raw(class)
	if class:match("Value$") and c.p.Value then o._.p.Value = zero(c.p.Value[1]) end
	if class == "Part" then o._.p.Anchored = false end
	if parent ~= nil then if not isInst(parent) then error("invalid argument #2 to 'new' (Instance expected, got " .. kindOf(parent) .. ")", 2) end setParent(o, parent) end
	return o
end
E.new = new

function M.IsA(o, c) return isa(o._.class, c) end
function M.GetChildren(o) return table.clone(o._.kids) end
function M.GetDescendants(o) local out = {} local function w(d) for _, c in d._.kids do table.insert(out, c) w(c) end end w(o) return out end
function M.FindFirstChild(o, n, deep) for _, c in o._.kids do if c._.name == n then return c end end if deep then for _, c in o._.kids do local f = M.FindFirstChild(c, n, true) if f then return f end end end return nil end
M.FindFirstDescendant = function(o, n) return M.FindFirstChild(o, n, true) end
function M.FindFirstChildOfClass(o, n) for _, c in o._.kids do if c._.class == n then return c end end return nil end
function M.FindFirstChildWhichIsA(o, n, deep) for _, c in o._.kids do if isa(c._.class, n) then return c end if deep then local f = M.FindFirstChildWhichIsA(c, n, true) if f then return f end end end return nil end
function M.FindFirstAncestor(o, n) local p = o._.parent while p do if p._.name == n then return p end p = p._.parent end return nil end
function M.FindFirstAncestorOfClass(o, n) local p = o._.parent while p do if p._.class == n then return p end p = p._.parent end return nil end
function M.FindFirstAncestorWhichIsA(o, n) local p = o._.parent while p do if isa(p._.class, n) then return p end p = p._.parent end return nil end
function M.WaitForChild(o, n, t)
	local c = M.FindFirstChild(o, n)
	if c then return c end
	local from, warned = E.now, false
	while true do
		task.wait(0.05)
		c = M.FindFirstChild(o, n)
		if c then return c end
		if t and E.now - from >= t then return nil end
		if not t and not warned and E.now - from > 5 then warned = true note("WAITS", ("Infinite yield possible on '%s:WaitForChild(\"%s\")'"):format(full(o), n), ctx().name) end
		if not t and E.now - from > 12 then coroutine.yield() end -- parked for good
	end
end
function M.GetFullName(o) return full(o) end
function M.IsDescendantOf(o, a) if a == nil then return not inWorld(o) end local p = o._.parent while p do if p == a then return true end p = p._.parent end return false end
function M.IsAncestorOf(o, a) return M.IsDescendantOf(a, o) end
function M.Destroy(o)
	if o._.dead then return end
	hear(o, "Destroying")
	setParent(o, nil)
	local function w(x) x._.dead = true local pj = x._.p if isa(x._.class, "JointInstance") then local a, b = pj.Part0, pj.Part1 if a and a ~= E.NIL and a._.rides then a._.rides[x] = nil end if b and b ~= E.NIL and b._.joint == x then b._.joint = nil end end for _, c in table.clone(x._.kids) do hear(c, "Destroying") c._.parent = nil w(c) end x._.kids = {} if x._.sig then for _, s in x._.sig do for _, c in s.list do c.Connected = false end s.list = {} end end end
	w(o)
end
M.destroy = M.Destroy
function M.Remove(o) setParent(o, nil) end
function M.ClearAllChildren(o) for _, c in table.clone(o._.kids) do M.Destroy(c) end end
function M.Clone(o)
	local map = {}
	local function w(x)
		if x._.p.Archivable == false then return nil end
		local n = raw(x._.class, x._.name)
		n._.p, n._.at = table.clone(x._.p), table.clone(x._.at)
		n._.p.died = nil
		if x._.tags then n._.tags = table.clone(x._.tags) end
		n._.src = x._.src or x
		map[x] = n
		for _, c in x._.kids do local d = w(c) if d then d._.parent = n table.insert(n._.kids, d) end end
		return n
	end
	local r = w(o)
	for _, n in map do for k, v in n._.p do if isInst(v) and map[v] then n._.p[k] = map[v] end end end
	for _, n in map do if isa(n._.class, "JointInstance") then for _, k in { "Part0", "Part1" } do local v = n._.p[k] if v and v ~= E.NIL then if k == "Part0" then v._.rides = v._.rides or {} v._.rides[n] = true else v._.joint = n end end end end end
	return r
end
M.clone = M.Clone
local ATTR = { string = true, boolean = true, number = true, Vector3 = true, Vector2 = true, CFrame = true, Color3 = true, UDim = true, UDim2 = true, BrickColor = true, NumberSequence = true, ColorSequence = true, NumberRange = true, Rect = true, Font = true, EnumItem = true }
function M.SetAttribute(o, k, v)
	if v ~= nil and not ATTR[kindOf(v)] then error(("%s is not a supported attribute type"):format(if isInst(v) then "Instance" else kindOf(v)), 3) end
	if #k > 100 or k:find("[^%w_%.%-/]") or k:sub(1, 3) == "RBX" then error("Attribute name \"" .. k .. "\" is not valid", 3) end
	if D.isNaN(v) then note("NAN", "attribute " .. k .. " set to NaN", place(3)) end
	if o._.at[k] == v then return end
	o._.at[k] = v
	hear(o, "@" .. k) hear(o, "AttributeChanged", k)
end
function M.GetAttribute(o, k) return o._.at[k] end
function M.GetAttributes(o) return table.clone(o._.at) end
function M.GetAttributeChangedSignal(o, k) return sigOf(o, "@" .. k) end
function M.GetPropertyChangedSignal(o, k)
	local m = member(o._.class, k)
	if type(k) ~= "string" or not m or m[1] == "m" or m[2]:match("^RBXScriptSignal") then error(("%s is not a valid property name."):format(tostring(k)), 3) end
	return sigOf(o, "~" .. k)
end
function M.AddTag(o, a, b) local x, t = o, a if b ~= nil then x, t = a, b end x._.tags = x._.tags or {} if x._.tags[t] then return end x._.tags[t] = true if inWorld(x) then tagged(t)[x] = true tagSig(t, "add"):fire(x) end end
function M.RemoveTag(o, a, b) local x, t = o, a if b ~= nil then x, t = a, b end if x._.tags and x._.tags[t] then x._.tags[t] = nil if tagged(t)[x] then tagged(t)[x] = nil tagSig(t, "rem"):fire(x) end end end
function M.HasTag(o, a, b) local x, t = o, a if b ~= nil then x, t = a, b end return x._.tags ~= nil and x._.tags[t] == true end
function M.GetTags(o, a) local x = a or o local out = {} for t in x._.tags or {} do table.insert(out, t) end return out end
function M.GetTagged(_, t) local out = {} for x in tagged(t) do table.insert(out, x) end table.sort(out, function(a, b) return a._.id < b._.id end) return out end
function M.GetInstanceAddedSignal(_, t) return tagSig(t, "add") end
function M.GetInstanceRemovedSignal(_, t) return tagSig(t, "rem") end
function M.GetDebugId(o) return tostring(o._.id) end
function M.GetActor() return nil end

-- places and poses
function GET.Position(o) if isa(o._.class, "BasePart") or isa(o._.class, "Attachment") then return (o._.p.CFrame or D.CFrame.identity).Position end return nil end
function GET.Orientation(o) if isa(o._.class, "BasePart") or isa(o._.class, "Attachment") then local x, y, z = (o._.p.CFrame or D.CFrame.identity):ToOrientation() return D.Vector3.new(math.deg(x), math.deg(y), math.deg(z)) end return nil end
GET.Rotation = function(o) if isa(o._.class, "BasePart") then return GET.Orientation(o) end return nil end
GET.ExtentsSize = function(o) return o._.p.Size end
GET.CenterOfMass = function() return D.Vector3.zero end
GET.AssemblyRootPart = function(o) local n = 0 while n < 50 and not o._.p.Anchored do local j = o._.joint local up = j and j._.p.Part0 if not up or up == E.NIL then break end o = up n += 1 end return o end
GET.AssemblyCenterOfMass = GET.Position
local function worldOf(o) -- an attachment or bone in the world
	local p = o._.parent
	local c = o._.p.CFrame or D.CFrame.identity
	if o._.p.Transform then c = c * o._.p.Transform end
	if not p then return c end
	if isa(p._.class, "Attachment") then return worldOf(p) * c end
	return (if isa(p._.class, "BasePart") then p._.p.CFrame or D.CFrame.identity else D.CFrame.identity) * c
end
GET.WorldCFrame = function(o) return worldOf(o) end
GET.TransformedWorldCFrame = function(o) return worldOf(o) end
GET.TransformedCFrame = function(o) return (o._.p.CFrame or D.CFrame.identity) * (o._.p.Transform or D.CFrame.identity) end
GET.WorldPosition = function(o) return worldOf(o).Position end
GET.WorldAxis = function(o) return worldOf(o).RightVector end
GET.RootPart = function(o) local p = o._.parent return p and M.FindFirstChild(p, "HumanoidRootPart") or E.NIL end
GET.CurrentCamera = function(o) local c = M.FindFirstChildOfClass(o, "Camera") if not c then c = raw("Camera") setParent(c, o) end return c end
GET.Terrain = function(o) local c = M.FindFirstChildOfClass(o, "Terrain") if not c then c = raw("Terrain") setParent(c, o) end return c end
GET.Workspace = function(o) return o:GetService("Workspace") end
GET.LocalPlayer = function() return if ctx().side == "client" then E.player else E.NIL end
GET.Source = function(o) if E.edit then return sources[(o._.src or o)._.key] or "" end error("The current thread cannot read 'Source' (lacking capability Plugin)", 4) end
GET.TextBounds = function(o) return D.Vector2.new(#(o._.p.Text or "") * 7, 14) end
GET.Resolution = function() return D.Vector2.new(1920, 1080) end
local function box(o) -- the box round a model
	local lo, hi
	local function w(x) if isa(x._.class, "BasePart") then local c, s = x._.p.CFrame or D.CFrame.identity, (x.Size) / 2 local function a(n) return math.abs(c.XVector[n]) * s.X + math.abs(c.YVector[n]) * s.Y + math.abs(c.ZVector[n]) * s.Z end local h = D.Vector3.new(a("X"), a("Y"), a("Z")) local p = c.Position lo = if lo then lo:Min(p - h) else p - h hi = if hi then hi:Max(p + h) else p + h end for _, c in x._.kids do w(c) end end
	w(o)
	if not lo then return D.CFrame.identity, D.Vector3.zero end
	return D.CFrame.new((lo + hi) / 2), hi - lo
end
function M.GetBoundingBox(o) return box(o) end
function M.GetExtentsSize(o) local _, s = box(o) return s end
function M.GetPivot(o)
	if isa(o._.class, "BasePart") then return (o._.p.CFrame or D.CFrame.identity) * (o._.p.PivotOffset or D.CFrame.identity) end
	local pp = o._.p.PrimaryPart
	if pp and pp ~= E.NIL then return M.GetPivot(pp) end
	return o._.p.WorldPivot or (box(o))
end
function M.PivotTo(o, c)
	local d = c * M.GetPivot(o):Inverse()
	local function w(x) if isa(x._.class, "BasePart") then x._.p.CFrame = (d * (x._.p.CFrame or D.CFrame.identity)):Orthonormalize() changed(x, "CFrame") end for _, k in x._.kids do w(k) end end
	w(o)
	if not isa(o._.class, "BasePart") then o._.p.WorldPivot = c end
end
function M.SetPrimaryPartCFrame(o, c) M.PivotTo(o, c) end
function M.MoveTo(o, v) if isa(o._.class, "Humanoid") then if kindOf(v) ~= "Vector3" then error("Argument 1 missing or nil", 3) end o._.goal, o._.dir = v, nil return end M.PivotTo(o, M.GetPivot(o).Rotation + v) end
function M.TranslateBy(o, v) M.PivotTo(o, M.GetPivot(o) + v) end
function M.ScaleTo(o, s) if s <= 0 then error("Scale must be > 0", 3) end o._.p.scale = s end
function M.GetScale(o) return o._.p.scale or 1 end
function M.BulkMoveTo(_, parts, frames, mode)
	if #parts ~= #frames then error(("Workspace:BulkMoveTo() partList and cframeList must have the same size (%d and %d)"):format(#parts, #frames), 3) end
	for k in parts do if type(k) ~= "number" or k < 1 or k > #parts or k % 1 ~= 0 then error("Unable to cast to Array (the part list has a hole or a key " .. tostring(k) .. ")", 3) end end
	for i, p in parts do
		if not isa(p._.class, "BasePart") then error(("Can only call BulkMoveTo on BaseParts, partList[%d] is a %s"):format(i, p._.class), 3) end
		if kindOf(frames[i]) ~= "CFrame" then error(("Unable to cast %s to CFrame (cframeList[%d])"):format(show(frames[i]), i), 3) end
		if D.isNaN(frames[i]) then note("NAN", "BulkMoveTo: cframeList holds NaN", place(3)) end
		if p._.joint and not p._.p.Anchored and holds(p) then note("WARN", "BulkMoveTo on a part that hangs on a joint: the whole body would jump", place(3)) end
		p._.p.CFrame = frames[i]
		changed(p, "CFrame")
		follow(p)
	end
	moved("parts", #parts)
end
-- a flat ground at height 0, and nothing else in the way
local function result(o, d, dist)
	local h = if o.Y >= 0 or not E.deep then 0 else E.deep -- E.deep: the floor of a mine, for whoever is below the ground
	if d.Y < 0 and o.Y >= h and o.Y + d.Y <= h then
		local k = (o.Y - h) / -d.Y
		return setmetatable({ Instance = E.ground, Position = o + d * k, Normal = D.Vector3.yAxis, Material = Enum.Material.Grass, Distance = d.Magnitude * k }, { __type = "RaycastResult", __index = function(_, x) error(tostring(x) .. " is not a valid member of RaycastResult", 2) end })
	end
	return nil
end
function PER.WorldRoot() end
PER["WorldRoot.Raycast"] = function(_, o, d) if d.Magnitude > 15000 then note("WARN", "Raycast longer than 15000: the rest is not looked at", place(3)) end return result(o, d) end
PER["WorldRoot.Spherecast"] = function(_, o, r, d) if r > 256 then error("Spherecast radius too large", 3) end return result(o, d) end
PER["WorldRoot.Blockcast"] = function(_, c, s, d) return result(c.Position, d) end
PER["WorldRoot.Shapecast"] = function(_, p, d) return result(p.Position, d) end
local function bodies(at, far, params) -- parts of whoever has a Humanoid, within reach
	local out = {}
	for h in byClass.Humanoid or {} do
		local m = h._.parent
		if m and not h._.dead then
			for _, p in m._.kids do
				if isa(p._.class, "BasePart") and (p.Position - at).Magnitude <= far + p.Size.Magnitude / 2 and p.CanQuery then
					local hit = false
					if params then for _, f in params.FilterDescendantsInstances do if f == p or M.IsDescendantOf(p, f) then hit = true break end end if params.FilterType == Enum.RaycastFilterType.Include then hit = not hit end end
					if not hit then table.insert(out, p) end
				end
			end
		end
	end
	return out
end
PER["WorldRoot.GetPartBoundsInRadius"] = function(_, at, r, p) return bodies(at, r, p) end
PER["WorldRoot.GetPartBoundsInBox"] = function(_, c, s, p) return bodies(c.Position, s.Magnitude / 2, p) end
PER["WorldRoot.GetPartsInPart"] = function(_, q, p) return bodies(q.Position, q.Size.Magnitude / 2, p) end
function M.GetServerTimeNow() return 1.8e9 + E.now end
function M.GetRealPhysicsFPS() return 60 end
GET.DistributedGameTime = function() return E.now end
function M.WorldToViewportPoint(o, v) return D.Vector3.new(960, 540, 10), true end
M.WorldToScreenPoint = M.WorldToViewportPoint
function M.ViewportPointToRay(o) local c = o.CFrame return D.Ray.new(c.Position, c.LookVector) end
M.ScreenPointToRay = M.ViewportPointToRay
function M.GetRenderCFrame(o) return o.CFrame end
function M.GetMass() return 10 end

-- services
function M.GetService(o, n)
	if not classes[n] then error(("'%s' is not a valid Service name"):format(n), 3) end
	local s = M.FindFirstChildOfClass(o, n)
	if not s then s = raw(n) s._.parent = o table.insert(o._.kids, s) end
	return s
end
function M.FindService(o, n) return M.FindFirstChildOfClass(o, n) end
function M.BindToClose(_, f) E.closers = E.closers or {} table.insert(E.closers, { f, ctx() }) end
function M.IsLoaded() return true end
function M.IsServer() return ctx().side == "server" end
function M.IsClient() return ctx().side == "client" end
function M.IsStudio() return true end
function M.IsRunning() return true end
function M.IsRunMode() return false end
function M.IsEdit() return false end
E.steps = {}
function M.BindToRenderStep(_, n, pr, f) if ctx().side ~= "client" then error("BindToRenderStep can only be called from the client", 3) end table.insert(E.steps, { n, pr, f, ctx() }) table.sort(E.steps, function(a, b) return a[2] < b[2] end) end
function M.UnbindFromRenderStep(_, n) for i = #E.steps, 1, -1 do if E.steps[i][1] == n then table.remove(E.steps, i) return end end note("WARN", "UnbindFromRenderStep removed no functions: " .. n, place(3)) end
E.others = {} -- more players on the server (E.mate): their machines are not played, what is sent to them is counted
function M.GetPlayers() local l = if E.player and E.player._.parent then { E.player } else {} for _, p in E.others do if p._.parent then table.insert(l, p) end end return l end
function M.GetPlayerFromCharacter(_, c) for _, p in M.GetPlayers() do if c and p._.p.Character == c then return p end end return nil end
function M.GetPlayerByUserId(_, u) for _, p in M.GetPlayers() do if p.UserId == u then return p end end return nil end
function M.GetNetworkPing() return 0.05 end
function M.IsFriendsWith() return false end
M.IsFriendsWithAsync = M.IsFriendsWith
function M.GetRankInGroup() return 0 end
function M.IsInGroup() return false end
function M.Kick(p, why) note("KICK", tostring(why), ctx().name) end
function M.LoadCharacter(p) E.character(p) end
M.LoadCharacterAsync, M.LoadCharacterWithHumanoidDescription, M.LoadCharacterWithHumanoidDescriptionAsync = M.LoadCharacter, M.LoadCharacter, M.LoadCharacter
function M.GetMouse(p) p._.mouse = p._.mouse or raw("Mouse") return p._.mouse end
local function plainCopy(v, seen) -- what survives a remote
	local k = kindOf(v)
	if k == "function" or k == "thread" then return nil end
	if k ~= "table" then return v end
	if seen[v] then error("tables cannot be cyclic", 0) end
	seen[v] = true
	local o, num, str = {}, 0, 0
	for a, b in v do
		if type(a) == "number" then num += 1 elseif type(a) == "string" then str += 1 else note("REMOTE", ("a table with %s as key goes over a remote: the key arrives as text"):format(show(a)), place(4)) a = tostring(a) end
		if type(b) == "function" then note("REMOTE", "a function goes over a remote: it arrives as nil", place(4)) end
		if type(a) == "number" and a ~= a then note("NAN", "NaN key over a remote", place(4)) end
		o[a] = plainCopy(b, seen)
	end
	if num > 0 and str > 0 then note("REMOTE", "a table with numbers and names as keys goes over a remote: the named ones are lost", place(4)) for a in o do if type(a) == "string" then o[a] = nil end end
	elseif num > 0 and #v ~= num then note("REMOTE", ("a list with holes goes over a remote (%d of %d arrive)"):format(#v, num), place(4)) end
	seen[v] = nil
	return o
end
local function wire(...) local t = table.pack(...) for i = 1, t.n do t[i] = plainCopy(t[i], {}) end return t end
local function toClient(r, ...) local a = wire(...) E.wires = (E.wires or 0) + 1 local s = sigOf(r, "OnClientEvent") if #s.list + #s.waits == 0 then r._.queue = r._.queue or {} if #r._.queue < 256 then table.insert(r._.queue, a) end return end task.defer(function() s:fire(table.unpack(a, 1, a.n)) end) end
function M.FireClient(r, p, ...) if ctx().side ~= "server" then error("FireClient can only be called from the server", 3) end if not isInst(p) or p._.class ~= "Player" then error("FireClient: player argument must be a Player object", 3) end if p ~= E.player then E.mail = (E.mail or 0) + 1 return end toClient(r, ...) end
function M.FireAllClients(r, ...) if ctx().side ~= "server" then error("FireAllClients can only be called from the server", 3) end if E.player then toClient(r, ...) end end
function M.FireServer(r, ...) if ctx().side ~= "client" then error("FireServer can only be called from the client", 3) end local a = wire(...) task.defer(function() sigOf(r, "OnServerEvent"):fire(E.player, table.unpack(a, 1, a.n)) end) end
function PER.x() end
local function call(r, k, ...)
	local from = E.now
	while r._.p[k] == nil do task.wait(0.05) if E.now - from > 10 then note("WAITS", k .. " of " .. full(r) .. " is never set", place(4)) coroutine.yield() end end
	local a = wire(...)
	local co, done, out = coroutine.running(), false, nil
	local waiting = false
	run(function() out = table.pack(pcall(r._.p[k], table.unpack(a, 1, a.n))) done = true if waiting then E.resume(co) end end, r._.p[k .. "@"])
	if not done then waiting = true coroutine.yield() end
	if not out[1] then note("ERROR", clean(out[2]) .. " [in " .. k .. " of " .. full(r) .. "]") error(out[2], 0) end
	return table.unpack(out, 2, out.n)
end
function M.InvokeServer(r, ...) if ctx().side ~= "client" then error("InvokeServer can only be called from the client", 3) end return call(r, "OnServerInvoke", E.player, ...) end
function M.InvokeClient(r, p, ...) return call(r, "OnClientInvoke", ...) end
function M.Invoke(r, ...) return call(r, "OnInvoke", ...) end
function M.Fire(r, ...) sigOf(r, "Event"):fire(...) end
-- saving
local stores = {}
local function store(name) local s = stores[name] if not s then s = raw("DataStore", name) s._.data = {} stores[name] = s end return s end
function M.GetDataStore(_, n, scope) return store(n .. "/" .. (scope or "")) end
function M.GetOrderedDataStore(_, n) local s = store("o/" .. n) s._.class = "OrderedDataStore" return s end
function M.GetGlobalDataStore() return store("global") end
local function keepable(v) local function w(x, d) local k = kindOf(x) if k == "table" then local n, s = false, false for a, b in x do if type(a) == "number" then n = true else s = true end w(b, d + 1) end if n and s then error("Cannot store Dictionary with mixed keys in data store", 0) end elseif k ~= "string" and k ~= "number" and k ~= "boolean" and k ~= "buffer" and k ~= "nil" then error("Cannot store " .. k .. " in data store. Data stores can only accept valid UTF-8 characters.", 0) end if D.isNaN(x) then note("NAN", "NaN goes into the save", place(5)) end end w(v, 0) end
local function deep(v) if kindOf(v) ~= "table" then return v end local o = {} for a, b in v do o[a] = deep(b) end return o end
for _, n in { "GlobalDataStore", "MemoryStoreSortedMap", "MemoryStoreHashMap" } do local c = classes[n] if c then
	for k, a in { GetAsync = 1, SetAsync = 2, UpdateAsync = 2, RemoveAsync = 1, IncrementAsync = 1 } do local l = {} for i = 1, a do l[i] = { if i == 1 then "string" else "unknown", false, false } end if c.m[k] == nil then c.m[k] = { l, "unknown" } end c.p[k] = nil end
end end
function M.GetAsync(s, k) s._.data = s._.data or {} return deep(s._.data[k]) end
function M.SetAsync(s, k, v) keepable(v) s._.data = s._.data or {} s._.data[k] = deep(v) end
function M.UpdateAsync(s, k, f) s._.data = s._.data or {} local v = f(deep(s._.data[k])) if v ~= nil then keepable(v) s._.data[k] = deep(v) end return v end
function M.RemoveAsync(s, k) s._.data = s._.data or {} local v = s._.data[k] s._.data[k] = nil return v end
function M.IncrementAsync(s, k, n) s._.data = s._.data or {} s._.data[k] = (s._.data[k] or 0) + (n or 1) return s._.data[k] end
function M.GetSortedAsync() return raw("DataStorePages") end
function M.GetCurrentPage() return {} end
GET.IsFinished = function() return true end
-- tweens
local LERP = { number = function(a, b, t) return a + (b - a) * t end, UDim = function(a, b, t) return b end, boolean = function(a, b, t) return if t >= 1 then b else a end, Rect = function(a, b) return b end }
local tweens = {}
function M.Create(_, o, info, goal)
	if not isInst(o) then error("Unable to cast " .. show(o) .. " to Object", 3) end
	for k, v in goal do
		local m = member(o._.class, k)
		if not m or m[1] == "m" then error(("TweenService:Create no property named '%s' for object '%s'"):format(tostring(k), o._.name), 3) end
		local c = checker(m[2])
		if not c.one(v) or c.name:match("^Enum") or c.name == "string" then error(("TweenService:Create property named '%s' cannot be tweened due to type mismatch (property is a '%s', but given type is '%s')"):format(k, c.name, show(v)), 3) end
	end
	local t = raw("Tween")
	t._.p.Instance, t._.p.TweenInfo = o, info
	t._.goal = table.clone(goal)
	return t
end
PER["TweenBase.Play"] = function(t) t._.from = E.now + t._.p.TweenInfo.DelayTime t._.start = nil t._.p.PlaybackState = Enum.PlaybackState.Playing tweens[t] = true end
PER["TweenBase.Cancel"] = function(t) if tweens[t] then tweens[t] = nil t._.p.PlaybackState = Enum.PlaybackState.Cancelled hear(t, "Completed", Enum.PlaybackState.Cancelled) end end
PER["TweenBase.Pause"] = function(t) tweens[t] = nil t._.p.PlaybackState = Enum.PlaybackState.Paused end
M.GetValue = function(_, a) return math.clamp(a, 0, 1) end
local function stepTweens()
	for t in table.clone(tweens) do
		local o, info = t._.p.Instance, t._.p.TweenInfo
		local k = if info.Time <= 0 then 1 else (E.now - t._.from) / info.Time
		if k >= 0 then
			if not t._.start then t._.start = {} for n in t._.goal do t._.start[n] = o[n] end end
			local round = math.floor(k)
			local fin = info.RepeatCount >= 0 and k >= (info.RepeatCount + 1) * (if info.Reverses then 2 else 1)
			local a = if fin then (if info.Reverses then 0 else 1) elseif info.Reverses and round % 2 == 1 then 1 - (k - round) else k - round
			for n, g in t._.goal do
				local s = t._.start[n]
				local l = LERP[kindOf(g)]
				local m = member(o._.class, n)
				o[n] = if a >= 1 then g elseif s == nil then g elseif l then l(s, g, a) else s:Lerp(g, a)
			end
			if fin then tweens[t] = nil t._.p.PlaybackState = Enum.PlaybackState.Completed hear(t, "Completed", Enum.PlaybackState.Completed) end
		end
	end
end
-- animation, sound, meshes
function M.LoadAnimation(o, a) local t = raw("AnimationTrack", a._.name) t._.p.Animation = a return t end
PER["AnimationTrack.Play"] = function(t) t._.p.IsPlaying = true end
PER["AnimationTrack.Stop"] = function(t) t._.p.IsPlaying = false hear(t, "Stopped") end
function M.GetPlayingAnimationTracks() return {} end
function M.GetMarkerReachedSignal(t, n) return sigOf(t, "mark" .. n) end
function M.GetState() return Enum.HumanoidStateType.Running end
function M.GetStateEnabled() return true end
function M.TakeDamage(h, n) h.Health = h.Health - n end
function M.GetMoveVelocity() return D.Vector3.zero end
function M.GetAccessories() return {} end
function M.Play(s) if s._.class == "Sound" then s._.p.IsPlaying = true end end
function M.Stop(s) if s._.class == "Sound" then s._.p.IsPlaying = false end end
function M.PreloadAsync(_, l, f) for _, x in l do if type(x) ~= "string" and kindOf(x) ~= "Content" and not isInst(x) then error("PreloadAsync: Unable to cast " .. show(x), 3) end end end
GET.RequestQueueSize = function() return 0 end
function M.GetAssetFetchStatus() return Enum.AssetFetchStatus.Success end
function M.GetAssetFetchStatusChangedSignal(o, x) return sigOf(o, "fetch" .. tostring(x)) end
local function editable(class) return function(_, from) -- a copy of an editable mesh keeps its ids
	local m = raw(class)
	local old = kindOf(from) == "Content" and from.Object
	m._.n, m._.v, m._.p.FixedSize = old and old._.n or 0, old and old._.v and table.clone(old._.v) or {}, false
	return m
end end
for _, k in { "CreateEditableMesh", "CreateEditableMeshAsync" } do M[k] = editable("EditableMesh") end
function M.CreateEditableImage(_, o) local m = raw("EditableImage") local s = o and o.Size or D.Vector2.new(512, 512) if kindOf(s) ~= "Vector2" then error("CreateEditableImage: Size must be a Vector2", 3) end if s.X > 1024 or s.Y > 1024 then error("EditableImage size cannot exceed 1024x1024", 3) end m._.p.Size = s return m end
M.CreateEditableImageAsync = editable("EditableImage")
function M.CreateMeshPartAsync(_, c) local p = raw("MeshPart") p._.p.MeshContent = c p._.p.Size = D.Vector3.one return p end
function M.CreateDataModelContentAsync(_, c) return Enum.CreateContentResult.Success, D.Content.fromUri("rbxasset://made") end
local function nextId(m, v) m._.n += 1 m._.v[m._.n] = v return m._.n end
for _, k in { "AddVertex", "AddNormal", "AddColor", "AddUV", "AddTriangle", "AddBone" } do M[k] = function(m, v) return nextId(m, v) end end
local function known(m, id, k) if m._.v[id] == nil then error(("%s: invalid id %s"):format(k, tostring(id)), 4) end end
for _, k in { "SetPosition", "SetNormal", "SetColor", "SetUV" } do M[k] = function(m, id, v) known(m, id, k) m._.v[id] = v end end
M.GetPosition = function(m, id) known(m, id, "GetPosition") return m._.v[id] end
PER["EditableMesh.AddTriangle"] = function(m, a, b, c) known(m, a, "AddTriangle") known(m, b, "AddTriangle") known(m, c, "AddTriangle") return nextId(m, { a, b, c }) end
M.BatchSetValues = function(m, ids, values) if #ids ~= #values then error(("BatchSetValues: %d ids and %d values"):format(#ids, #values), 3) end for i, id in ids do known(m, id, "BatchSetValues") m._.v[id] = values[i] end end
M.BatchAdd = function(m, kind, values) local out = {} for i, v in values do out[i] = nextId(m, v) end return out end
M.BatchGetValues = function(m, ids) local out = {} for i, id in ids do out[i] = m._.v[id] end return out end
M.ReadPixelsBuffer = function(m, p, s) return buffer.create(s.X * s.Y * 4) end
M.WritePixelsBuffer = function(m, p, s, b) if buffer.len(b) ~= s.X * s.Y * 4 then error(("WritePixelsBuffer: the buffer holds %d bytes, %d expected"):format(buffer.len(b), s.X * s.Y * 4), 3) end if p.X < 0 or p.Y < 0 or p.X + s.X > m.Size.X or p.Y + s.Y > m.Size.Y then error("WritePixelsBuffer: outside the image", 3) end end
M.SetCore, M.SetCoreGuiEnabled = function() end, function() end
M.GenerateGUID = function() debugId += 1 return ("%08x-0000-4000-8000-000000000000"):format(debugId) end
local json
function M.JSONEncode(_, v) local function w(x) local k = kindOf(x) if k == "table" then local o = {} if #x > 0 then for _, y in x do table.insert(o, w(y)) end return "[" .. table.concat(o, ",") .. "]" end for a, y in x do table.insert(o, '"' .. tostring(a) .. '":' .. w(y)) end return "{" .. table.concat(o, ",") .. "}" elseif k == "string" then return ("%q"):format(x):gsub("\\\n", "\\n") elseif k == "nil" then return "null" end return tostring(x) end return (w(v)) end
function M.JSONDecode(_, s)
	local i = 1
	local function sp() i = s:find("%S", i) or #s + 1 end
	local function val()
		sp() local c = s:sub(i, i)
		if c == "{" then local o = {} i += 1 sp() if s:sub(i, i) == "}" then i += 1 return o end while true do sp() local k = val() sp() i += 1 o[k] = val() sp() local d = s:sub(i, i) i += 1 if d == "}" then return o end if d ~= "," then error("Can't parse JSON", 0) end end
		elseif c == "[" then local o = {} i += 1 sp() if s:sub(i, i) == "]" then i += 1 return o end while true do table.insert(o, val()) sp() local d = s:sub(i, i) i += 1 if d == "]" then return o end if d ~= "," then error("Can't parse JSON", 0) end end
		elseif c == '"' then local o = {} i += 1 while true do local d = s:sub(i, i) if d == "" then error("Can't parse JSON", 0) elseif d == '"' then i += 1 return table.concat(o) elseif d == "\\" then local e = s:sub(i + 1, i + 1) i += 2 if e == "u" then table.insert(o, utf8.char(tonumber(s:sub(i, i + 3), 16))) i += 4 else table.insert(o, ({ n = "\n", t = "\t", r = "\r", b = "\b", f = "\f" })[e] or e) end else table.insert(o, d) i += 1 end end
		end
		local w = s:match("^[%w%.%+%-]+", i) if not w then error("Can't parse JSON", 0) end i += #w
		if w == "true" then return true elseif w == "false" then return false elseif w == "null" then return nil end return tonumber(w) or error("Can't parse JSON", 0)
	end
	return val()
end
function M.FilterStringAsync(_, t) local r = raw("TextFilterResult") r._.text = t return r end
function M.GetNonChatStringForBroadcastAsync(r) return r._.text end
M.GetNonChatStringForUserAsync, M.GetChatForUserAsync = M.GetNonChatStringForBroadcastAsync, M.GetNonChatStringForBroadcastAsync
for k, want in { GetVertices = "Vector3", GetUVs = "Vector2", GetColors = "Color3" } do M[k] = function(m) local o = {} for i = 1, m._.n do if kindOf(m._.v[i]) == want and not (m._.normal and m._.normal[i]) then table.insert(o, i) end end return o end end
M.GetNormals = function(m) local o = {} for i in m._.normal or {} do table.insert(o, i) end table.sort(o) return o end
function M.AddNormal(m, v) local i = nextId(m, v or D.Vector3.yAxis) m._.normal = m._.normal or {} m._.normal[i] = true return i end
function M.GetFaces(m) local o = {} for i = 1, m._.n do if kindOf(m._.v[i]) == "table" then table.insert(o, i) end end return o end
function M.GetFaceVertices(m, f) known(m, f, "GetFaceVertices") return table.clone(m._.v[f]) end
for _, k in { "SetFaceColors", "SetFaceNormals", "SetFaceUVs" } do M[k] = function(m, f, ids) known(m, f, k) if #ids ~= 3 then error(k .. ": three ids expected", 3) end for _, i in ids do known(m, i, k) end end end
function M.SetNetworkOwner(p) local a = p while a do if isa(a._.class, "BasePart") and a._.p.Anchored then error("Network Ownership API cannot be called on Anchored parts or parts welded to Anchored parts.", 3) end a = nil end end
function M.Move(o, v) if o._.class == "Humanoid" then if kindOf(v) ~= "Vector3" then error("Argument 1 missing or nil", 3) end o._.dir, o._.goal = v, nil end end
function M.GetLastInputType() return Enum.UserInputType.Keyboard end
function M.CreateHumanoidModelFromDescription() return E.body("Model", D.CFrame.identity) end
M.CreateHumanoidModelFromDescriptionAsync, M.CreateHumanoidModelFromUserIdAsync, M.CreateHumanoidModelFromUserId = M.CreateHumanoidModelFromDescription, M.CreateHumanoidModelFromDescription, M.CreateHumanoidModelFromDescription
function M.GetMaterialColor() return D.Color3.new(0.4, 0.5, 0.3) end
function M.SetTextureOffset(_, x) if x ~= nil and (x < 0 or x > 1) then error("SetTextureOffset: offset must be in [0, 1]", 3) end end
local bound = 0
function M.BindAction(_, name, f, touch, ...) if select("#", ...) == 0 then error("BindAction needs at least one input", 3) end for _, k in { ... } do if kindOf(k) ~= "EnumItem" then error("Invalid input type passed to BindAction: " .. show(k), 3) end end E.binds = E.binds or {} bound = (bound or 0) + 1 E.binds[name] = { f = f, ctx = ctx(), keys = { ... }, pr = E.pr or 2000, n = bound } end
function M.BindActionAtPriority(s, name, f, touch, pr, ...) if type(pr) ~= "number" then error("BindActionAtPriority: priority must be a number", 3) end E.pr = pr M.BindAction(s, name, f, touch, ...) E.pr = nil end
function M.UnbindAction(_, name) if E.binds then E.binds[name] = nil end end
function M.GetSunDirection() local a = (M.GetService(world, "Lighting").ClockTime - 6) / 12 * math.pi return D.Vector3.new(math.cos(a), math.sin(a), 0.1).Unit end
M.GetMoonDirection = function() return -M.GetSunDirection() end
function M.GetMouseLocation() return D.Vector2.new(960, 540) end
function M.GetFocusedTextBox() return nil end
function M.GetGuiInset() return D.Vector2.new(0, 36), D.Vector2.zero end
function M.GetStringForKeyCode(_, k) return k.Name end
function M.GetPlayerPlaybackLoudness() return 0 end
function M.GetTextSize(_, t, s) return D.Vector2.new(#t * s * 0.5, s) end
M.GetTextBoundsAsync = function(_, p) return D.Vector2.new(#(p.Text or "") * (p.Size or 14) * 0.5, p.Size or 14) end
M.UserOwnsGamePassAsync = function() return false end
function M.SetStateEnabled() end
M.AddItem = function(_, o, t) task.delay(t or 10, function() M.Destroy(o) end) end
M.ReadVoxels = function() return {}, {} end
M.SaveAsync = function() end

-- which functions ever ran: E.cover = E.counting before the scripts start, E.unused(pattern) at the end
local ran, known_ = {}, {}
function E.counting(name, src)
	local lines = src:split("\n")
	local hits = known_[name]
	if not hits then hits = {} known_[name] = hits end
	local wants, block = nil, false
	for i, l in lines do
		if wants and l:match("%S") and not block then lines[i] = ("__hit(%q); "):format(name .. ":" .. wants) .. l hits[wants] = lines[wants]:match("function%s*([%w_.:]*)") wants = nil end
		if l:match("%[=*%[") and not l:match("%]=*%]") then block = true elseif block and l:match("%]=*%]") then block = false end
		if not block and l:match("function[^%w_].*%)[^()]*$") and not l:match("[%s%)]end[%s,%)}]*") and not l:match("^%s*%-%-") and not l:match("%f[%w]return%f[%W]") and (l:match("%)%s*$") or l:match("%)%s*:%s*[%w_%.{}%[%]%?| ]+$")) then wants = i end
	end
	return table.concat(lines, "\n")
end
function E.unused(pattern)
	for name, hits in known_ do
		if name:match(pattern) then
			local all, no = 0, {}
			for l, fn in hits do all += 1 if not ran[name .. ":" .. l] then table.insert(no, (if fn == "" then "?" else fn) .. ":" .. l) end end
			table.sort(no)
			print(("COVER %s %d of %d functions ran; not: %s"):format(name, all - #no, all, table.concat(no, " ")))
		end
	end
end
-- the globals a script sees
local requires = { server = {}, client = {} }
local function loadScript(o, side)
	local src = sources[(o._.src or o)._.key]
	if not src then error("Attempted to call require with invalid argument(s): no source for " .. full(o), 0) end
	local name = full(o)
	if E.cover then src = E.cover(name, src) end
	local f, err = loadstring(src, "@" .. name)
	if not f then error("does not compile: " .. clean(err), 0) end
	setfenv(f, E.env(o, side))
	return f, name
end
local function byPath(path) -- require("./Sibling"), ("../Uncle"), ("@self/Child")
	local from = getfenv(3).script
	local at = from._.parent
	if path:sub(1, 5) == "@self" then at = from path = path:sub(6) elseif path:sub(1, 2) ~= "./" and path:sub(1, 3) ~= "../" then error("error requiring module \"" .. path .. "\": unknown alias", 3) end
	for bit in path:gmatch("[^/]+") do if bit == ".." then at = at._.parent elseif bit ~= "." then at = at and M.FindFirstChild(at, bit) end end
	return at or error("error requiring module \"" .. path .. "\": could not resolve child component", 3)
end
local function req(o)
	if type(o) == "string" then o = byPath(o) end
	if not isInst(o) then error("Attempted to call require with invalid argument(s).", 2) end
	if o._.class ~= "ModuleScript" then error("Attempted to call require with a " .. o._.class, 2) end
	local side = ctx().side
	local c = requires[side]
	local r = c[o]
	if r == nil then
		r = { state = "loading" }
		c[o] = r
		local f, name = loadScript(o, side)
		local co = coroutine.running()
		local waiting = false
		run(function()
			local out = table.pack(xpcall(f, function(e) return clean(e) .. " <" .. E.trace(debug.traceback(nil, 2)) .. ">" end))
			if out[1] and out.n ~= 2 then out[1], out[2] = false, name .. ": Module code did not return exactly one value" end
			r.state, r.out = if out[1] then "ok" else "bad", out[2]
			if not out[1] then note("ERROR", tostring(out[2]) .. " [while loading the module]", name) end
			for _, w in r.waits or {} do E.resume(w) end
			if waiting then E.resume(co) end
		end, { side = side, name = name })
		if r.state == "loading" then waiting = true coroutine.yield() end
	elseif r.state == "loading" then
		r.waits = r.waits or {} table.insert(r.waits, coroutine.running()) coroutine.yield()
	end
	if r.state == "bad" then error("Requested module experienced an error while loading (" .. full(o) .. ")", 2) end
	return r.out
end
E.require = req
function E.addSource(o, src) o._.key = "own" .. o._.id sources[o._.key] = src end
local co = table.clone(coroutine)
co.create = function(f) local c = ctx() local t = coroutine.create(f) threads[t] = c return t end
co.wrap = function(f) local t = co.create(f) return function(...) local r = table.pack(coroutine.resume(t, ...)) if not r[1] then error(r[2], 0) end return table.unpack(r, 2, r.n) end end
local function one(a) if kindOf(a) ~= "Vector3" then error("invalid argument #1 (vector expected, got " .. kindOf(a) .. ")", 3) end return a end
local function vm(k) return function(a, ...) return one(a)[k](a, ...) end end
local KIND = { Instance = "userdata", Vector3 = "vector", table = "table" }
local lib = {
	Enum = Enum, Instance = { new = new, fromExisting = function(o) return M.Clone(o) end }, task = task, require = req, coroutine = co,
	typeof = kindOf, type = function(...) if select("#", ...) == 0 then error("missing argument #1 to 'type'", 2) end local v = ... local t = type(v) if t ~= "table" then return t end local k = kindOf(v) return KIND[k] or "userdata" end,
	print = function(...) if E.verbose then print(ctx().name, ...) end end, warn = function(...) local o = { ... } for i = 1, select("#", ...) do o[i] = tostring(o[i]) end note("WARN", table.concat(o, " "), place(3)) end,
	tick = function() return 1.8e9 + E.now end, time = function() return E.now end, elapsedTime = function() return E.now end, wait = task.wait, spawn = task.defer, delay = task.delay,
	settings = function() return setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function() return Enum.QualityLevel.Level10 end }) end }) end, UserSettings = function() local g = raw("UserGameSettings") return { GameSettings = g, GetService = function(_, n) return g end } end,
	os = { clock = function() return E.now + (os.clock() - clock0) * 1e-6 end, time = function(t) if t then return os.time(t) end return 1800000000 + math.floor(E.now) end, date = os.date, difftime = os.difftime },
	debug = { traceback = debug.traceback, info = debug.info, profilebegin = function() end, profileend = function() end, setmemorycategory = function() end, resetmemorycategory = function() end, getmemorycategory = function() return "" end },
	pcall = function(f, ...)
		local r = table.pack(pcall(f, ...))
		if not r[1] then note("CAUGHT", clean(r[2]), place(3)) end
		return table.unpack(r, 1, r.n)
	end,
	vector = { create = function(x, y, z) return D.Vector3.new(x, y, z) end, dot = vm("Dot"), cross = vm("Cross"), min = vm("Min"), max = vm("Max"), lerp = vm("Lerp"), abs = vm("Abs"), floor = vm("Floor"), ceil = vm("Ceil"), sign = vm("Sign"), angle = vm("Angle"), magnitude = function(a) return one(a).Magnitude end, normalize = function(a) return one(a).Unit end, zero = D.Vector3.zero, one = D.Vector3.one },
	__hit = function(k) ran[k] = true end,
	SharedTable = { new = function(t) return t or {} end },
}
for _, n in { "Vector3", "Vector2", "CFrame", "Color3", "BrickColor", "UDim", "UDim2", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "Rect", "TweenInfo", "PhysicalProperties", "Region3", "Ray", "Font", "Content", "RaycastParams", "OverlapParams", "Random", "DateTime" } do
	lib[n] = setmetatable({}, { __index = function(_, k) local v = D[n][k] if v == nil then error(tostring(k) .. " is not a valid member of " .. n, 2) end return v end })
end
lib.Vector3int16, lib.Vector2int16 = lib.Vector3, lib.Vector2
local shared_ = { server = {}, client = {} }
local base = getfenv()
function E.env(o, side)
	local G = shared_[side]
	local e = { script = o, game = world, workspace = world:GetService("Workspace"), _G = G, shared = G }
	return setmetatable(e, { __index = function(_, k) local v = lib[k] if v ~= nil then return v end v = base[k] if v == nil and not E.nils then note("GLOBAL", "reads the unknown global '" .. tostring(k) .. "'", place(3)) end return v end })
end
E.lib = lib

-- the saved place
local VALUE = {
	n = tonumber, b = function(s) return s == "1" end, s = function(s) return (s:gsub("\\(.)", function(c) return if c == "n" then "\n" elseif c == "t" then "\t" elseif c == "r" then "\r" else c end)) end,
	v = function(s) local a = s:split(",") return D.Vector3.new(tonumber(a[1]), tonumber(a[2]), tonumber(a[3])) end, w = function(s) local a = s:split(",") return D.Vector2.new(tonumber(a[1]), tonumber(a[2])) end, k = function(s) local a = s:split(",") return D.Color3.new(tonumber(a[1]), tonumber(a[2]), tonumber(a[3])) end,
	c = function(s) local a = s:split(",") for i, x in a do a[i] = tonumber(x) end return D.CFrame.new(table.unpack(a)) end,
}
function E.load(tree)
	world = raw("DataModel", "Game")
	local function folder(name, parent) local f = raw("Folder", name) f._.parent = parent table.insert(parent._.kids, f) end
	E.world = world
	local all, refs = {}, {}
	for n, line in tree.tree:split("\n") do
		local f = line:split("\31")
		local o = raw(f[2], VALUE.s(f[3]))
		all[n] = o
		local i = o._
		for k = 4, #f do
			local name, v = f[k]:match("^([^=]+)=(.*)$")
			if not name then continue end
			local t, rest = v:sub(1, 1), v:sub(2)
			if name:sub(1, 1) == "#" then i.tags = i.tags or {} i.tags[name:sub(2)] = true
			elseif name:sub(1, 1) == "@" then i.at[name:sub(2)] = VALUE[t](rest)
			elseif t == "r" then table.insert(refs, { i, name, tonumber(rest) })
			elseif t == "e" then local m = member(i.class, name) i.p[name] = byValue(Enum[m[2]:match("Enum%.(%w+)")], tonumber(rest))
			else i.p[name] = VALUE[t](rest) end
		end
		if tree.src[n] then i.key = n sources[n] = tree.src[n] end
		local p = tonumber(f[1])
		local par = if p == 0 then world else all[p]
		i.parent = par
		table.insert(par._.kids, o)
	end
	folder("CityInstances", world:GetService("ServerStorage"))
	for _, r in refs do r[1].p[r[2]] = all[r[3]] end
	setTagged(world, true)
	E.ground = raw("Part", "Ground") E.ground._.p.Anchored = true E.ground._.p.Size = D.Vector3.new(2048, 1, 2048) setParent(E.ground, world:GetService("Workspace"), true)
	byClass.Humanoid, byClass.AlignOrientation = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
	for _, d in M.GetDescendants(world) do if d._.class == "Humanoid" then byClass.Humanoid[d] = true end end
	return world
end
local wasRaw = raw
raw = function(class, name) local o = wasRaw(class, name) if byClass[class] then byClass[class][o] = true end return o end
E.raw = raw
-- start a Script or LocalScript
function E.start(o, side)
	if o._.p.Disabled == true or o._.p.Enabled == false then return end
	local ok, f, name = pcall(loadScript, o, side)
	if not ok then note("ERROR", tostring(f), full(o)) return end
	run(f, { side = side, name = name })
end
local function lookFrom(c) return D.CFrame.lookAt(c * D.Vector3.new(0, 5, 14), c.Position + D.Vector3.new(0, 2, 0)) end
-- one frame
-- The least of physics: a Humanoid goes where it is sent, level and through everything; an AlignOrientation turns its part. Nothing falls, nothing collides.
local function feet(dt)
	for h in byClass.Humanoid or {} do
		local m, goal, dir = h._.parent, h._.goal, h._.dir
		if not m or h._.dead or not (goal or dir) or h.Health <= 0 then continue end
		local r = M.FindFirstChild(m, "HumanoidRootPart")
		if not r or r.Anchored then continue end
		local v = dir or D.Vector3.new(goal.X - r.Position.X, 0, goal.Z - r.Position.Z)
		local far = v.Magnitude
		if far < 0.05 then h._.goal = nil if goal then hear(h, "MoveToFinished", true) end continue end
		local go = if dir then v * h.WalkSpeed * dt else v / far * math.min(far, h.WalkSpeed * dt)
		local to = r.CFrame + go
		if h.AutoRotate then to = D.CFrame.lookAt(to.Position, to.Position + D.Vector3.new(v.X, 0, v.Z)) end
		M.PivotTo(m, to * r.CFrame:Inverse() * M.GetPivot(m))
	end
	for a in byClass.AlignOrientation or {} do
		local at = a._.p.Attachment0
		local p = at and at ~= E.NIL and not a._.dead and at._.parent
		if not p or not a.Enabled or not isa(p._.class, "BasePart") or p.Anchored then continue end
		local _, full = (p.CFrame.Rotation:Inverse() * a.CFrame.Rotation):ToAxisAngle()
		if full < 0.001 then continue end
		local m, most = M.FindFirstAncestorOfClass(p, "Model") or p, if a.RigidityEnabled then math.pi else math.min(a.MaxAngularVelocity, 50) * dt
		local to = D.CFrame.new(p.Position) * p.CFrame.Rotation:Lerp(a.CFrame.Rotation, math.min(1, most / full))
		M.PivotTo(m, to * p.CFrame:Inverse() * M.GetPivot(m))
	end
end
function E.step(dt)
	E.now += dt
	E.frame += 1
	local rs = world:GetService("RunService")
	if E.player then
		local c = E.player._.p.Character
		local b = c and c ~= E.NIL and M.FindFirstChild(c, "HumanoidRootPart")
		local cam = M.GetService(world, "Workspace").CurrentCamera
		if b and cam.CameraType == Enum.CameraType.Custom then cam._.p.CFrame = lookFrom(b.CFrame) cam._.p.Focus = b.CFrame changed(cam, "CFrame") end
		hear(rs, "PreRender", dt) hear(rs, "RenderStepped", dt)
		for _, s in table.clone(E.steps) do run(s[3], s[4], dt) end
	end
	hear(rs, "PreAnimation", dt) hear(rs, "Stepped", E.now, dt) hear(rs, "PreSimulation", dt)
	local due = {}
	for i = #timers, 1, -1 do if timers[i][1] <= E.now then table.insert(due, 1, timers[i]) timers[i] = timers[#timers] timers[#timers] = nil end end
	table.sort(due, function(a, b) return a[1] < b[1] end)
	for _, d in due do
		if not cancelled[d[2]] and coroutine.status(d[2]) == "suspended" then
			if d[3] then E.resume(d[2], table.unpack(d[3], 1, d[3].n)) else E.resume(d[2], E.now - d[4]) end
		end
	end
	stepTweens()
	feet(dt)
	hear(rs, "PostSimulation", dt) hear(rs, "Heartbeat", dt)
	local rounds = 0
	while #later > 0 and rounds < 20 do rounds += 1 local l = later later = {} for _, d in l do if not cancelled[d[1]] and coroutine.status(d[1]) == "suspended" then E.resume(d[1], table.unpack(d[2], 1, d[2].n)) end end end
end
function E.play(seconds, dt) dt = dt or 1 / 30 for _ = 1, math.ceil(seconds / dt) do E.step(dt) end end
-- hand over what was sent before anybody listened
function E.deliver() for _, d in M.GetDescendants(world) do local q = d._.queue if q then local s = d._.sig and d._.sig.OnClientEvent if s and #s.list > 0 then d._.queue = nil for _, a in q do s:fire(table.unpack(a, 1, a.n)) end end end end end

-- A player's machine gets the parts first and what hangs in them later, in any order: takes meshes, pictures and bones of the shared storage away
-- and hands them back over some seconds. Call it once, before the client starts (the server shares this tree, so its own complaints then don't count).
function E.late(seconds, pattern)
	local out = {}
	for _, d in M.GetDescendants(world:GetService("ReplicatedStorage")) do
		local p = d._.parent
		if p and isa(p._.class, "BasePart") and not isa(d._.class, "LuaSourceContainer") and full(d):match(pattern or "") then table.insert(out, { d, p }) end
	end
	local rng = D.Random.new(5)
	for _, o in out do
		setParent(o[1], nil, true)
		run(function() task.wait(rng:NextNumber(0.2, seconds)) if not o[2]._.dead and not o[1]._.dead then setParent(o[1], o[2]) end end, { side = "client", name = "arrival" })
	end
	return #out
end

-- a player with an R15 body
local BODY = { HumanoidRootPart = { 2, 2, 1, 0, 3, 0 }, LowerTorso = { 2, 0.4, 1, 0, 2.2, 0 }, UpperTorso = { 2, 1.6, 1, 0, 3.2, 0 }, Head = { 1.2, 1.2, 1.2, 0, 4.6, 0 }, LeftUpperArm = { 1, 1.2, 1, -1.5, 3.4, 0 }, LeftLowerArm = { 1, 1, 1, -1.5, 2.6, 0 }, LeftHand = { 1, 0.3, 1, -1.5, 2, 0 }, RightUpperArm = { 1, 1.2, 1, 1.5, 3.4, 0 }, RightLowerArm = { 1, 1, 1, 1.5, 2.6, 0 }, RightHand = { 1, 0.3, 1, 1.5, 2, 0 }, LeftUpperLeg = { 1, 1.2, 1, -0.5, 1.5, 0 }, LeftLowerLeg = { 1, 1.2, 1, -0.5, 0.8, 0 }, LeftFoot = { 1, 0.3, 1, -0.5, 0.15, 0 }, RightUpperLeg = { 1, 1.2, 1, 0.5, 1.5, 0 }, RightLowerLeg = { 1, 1.2, 1, 0.5, 0.8, 0 }, RightFoot = { 1, 0.3, 1, 0.5, 0.15, 0 } }
local JOINT = { Root = { "HumanoidRootPart", "LowerTorso" }, Waist = { "LowerTorso", "UpperTorso" }, Neck = { "UpperTorso", "Head" }, LeftShoulder = { "UpperTorso", "LeftUpperArm" }, LeftElbow = { "LeftUpperArm", "LeftLowerArm" }, LeftWrist = { "LeftLowerArm", "LeftHand" }, RightShoulder = { "UpperTorso", "RightUpperArm" }, RightElbow = { "RightUpperArm", "RightLowerArm" }, RightWrist = { "RightLowerArm", "RightHand" }, LeftHip = { "LowerTorso", "LeftUpperLeg" }, LeftKnee = { "LeftUpperLeg", "LeftLowerLeg" }, LeftAnkle = { "LeftLowerLeg", "LeftFoot" }, RightHip = { "LowerTorso", "RightUpperLeg" }, RightKnee = { "RightUpperLeg", "RightLowerLeg" }, RightAnkle = { "RightLowerLeg", "RightFoot" } }
function E.body(name, at)
	local m = raw("Model", name)
	local parts = {}
	for n, b in BODY do local p = raw("MeshPart", n) p._.p.Size = D.Vector3.new(b[1], b[2], b[3]) p._.p.CFrame = at * D.CFrame.new(b[4], b[5] - 3, b[6]) parts[n] = p setParent(p, m) end
	for n, j in JOINT do local k = raw("Motor6D", n) local a, b = parts[j[1]], parts[j[2]] k._.p.Part0, k._.p.Part1 = a, b k._.p.C0 = a.CFrame:Inverse() * b.CFrame k._.p.C1 = D.CFrame.identity setParent(k, b) end
	for n, p in { RootRigAttachment = "HumanoidRootPart", RightGripAttachment = "RightHand", LeftGripAttachment = "LeftHand", WaistRigAttachment = "UpperTorso", NeckRigAttachment = "Head", BodyBackAttachment = "UpperTorso", HatAttachment = "Head" } do setParent(raw("Attachment", n), parts[p]) end
	local h = raw("Humanoid") h._.p.RigType = Enum.HumanoidRigType.R15 setParent(h, m)
	setParent(raw("Animator"), h)
	setParent(raw("BodyColors", "Body Colors"), m) setParent(raw("HumanoidDescription"), h)
	m._.p.PrimaryPart = parts.HumanoidRootPart
	return m
end
function E.character(p)
	local old = p._.p.Character
	if old and old ~= E.NIL then hear(p, "CharacterRemoving", old) M.Destroy(old) end
	local m = E.body(p._.name, D.CFrame.new(E.at or D.Vector3.new(0, 3, 0)))
	p._.p.Character = m
	setParent(m, world:GetService("Workspace"))
	changed(p, "Character")
	hear(p, "CharacterAdded", m)
	local s = world:GetService("StarterPlayer"):FindFirstChild("StarterCharacterScripts")
	if s and E.clientOn then for _, c in s:GetChildren() do local d = M.Clone(c) setParent(d, m) if d._.class == "LocalScript" then E.start(d, "client") elseif d._.class == "Script" then E.start(d, "server") end end end
	task.defer(function() hear(p, "CharacterAppearanceLoaded", m) end)
end
function E.join(name)
	local p = raw("Player", name or "Tester")
	for _, n in { "PlayerGui", "PlayerScripts", "Backpack" } do setParent(raw(n), p) end
	setParent(raw("StarterGear"), p)
	local players = world:GetService("Players")
	E.player = p
	setParent(p, players)
	hear(players, "PlayerAdded", p)
	return p
end
function E.mate(name, id, at)
	local p = raw("Player", name) p._.p.UserId, p._.p.DisplayName = id, name
	local players = world:GetService("Players") table.insert(E.others, p) setParent(p, players) hear(players, "PlayerAdded", p)
	local m = E.body(name, D.CFrame.new(at)) p._.p.Character = m setParent(m, world:GetService("Workspace")) changed(p, "Character") hear(p, "CharacterAdded", m)
	return p
end
function E.mateLeaves(p) local players = world:GetService("Players") hear(players, "PlayerRemoving", p) setParent(p, nil) table.remove(E.others, table.find(E.others, p)) end
function E.says(p, r, ...) sigOf(r, "OnServerEvent"):fire(p, ...) end
function E.report(only)
	local order = { ERROR = 1, AFTER = 12, CAUGHT = 2, NAN = 3, GLOBAL = 4, REMOTE = 5, WAITS = 6, WARN = 7, SLOW = 8, KICK = 9 }
	table.sort(E.log, function(a, b) local x, y = order[a.kind] or 20, order[b.kind] or 20 if x ~= y then return x < y end return a.n > b.n end)
	for _, e in E.log do print(("%s %dx [%s %.1fs] %s  @ %s"):format(e.kind, e.n, e.side, e.t, e.text, e.at or "")) end
	print("--- what the stand-in does not really do:")
	local g = {} for k, v in E.gaps do table.insert(g, k .. "  @ " .. v) end table.sort(g) for _, l in g do print("GAP " .. l) end
end
return E
