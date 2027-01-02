-- whole hunts through the patched HuntingService, HuntService and SkillData on a flat world with a clock of our own
local pass, fail = 0, 0
local function check(name, ok, detail) if ok then pass += 1 else fail += 1 print("FAIL", name, detail) end end
---------------------------------------------------------------- a small stand-in for the engine
local clock, queue = 100, {}
os = { clock = function() return clock end, time = function() return 0 end }
local function push(t, co) table.insert(queue, { at = clock + t, co = co }) end
local function go(co, ...)
	local ok, wait = coroutine.resume(co, ...)
	if not ok then error(debug.traceback(co, wait)) end
	if coroutine.status(co) ~= "dead" then push(wait or 0.03, co) end
end
task = { spawn = function(f, ...) go(coroutine.create(f), ...) end, wait = function(t) return coroutine.yield(t or 0.03) end, delay = function(t, f) push(t, coroutine.create(f)) end }
local V = {}
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0, __v3 = true }, V) end
V.__index = function(s, k)
	if k == "Magnitude" then return math.sqrt(s.X ^ 2 + s.Y ^ 2 + s.Z ^ 2) end
	if k == "Unit" then return s / s.Magnitude end
	if k == "Lerp" then return function(a, b, u) return a + (b - a) * u end end
	if k == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end end
end
V.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b)
	if type(a) == "number" then a, b = b, a end
	return type(b) == "number" and v3(a.X * b, a.Y * b, a.Z * b) or v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b) return v3(a.X / b, a.Y / b, a.Z / b) end
Vector3 = { new = v3, zero = v3() }
Vector2 = { new = function(x, y) return v3(x, y, 0) end }
typeof = function(v) return type(v) == "table" and v.__v3 and "Vector3" or type(v) end
local CF = {}
CF.__index = CF
CF.__mul = function(a) return a end
CF.__sub = function(a) return a end
local function cf(p) return setmetatable({ Position = p or v3(), LookVector = v3(0, 0, -1) }, CF) end
CFrame = { new = function(x, y, z) return cf(type(x) == "table" and x or v3(x, y, z)) end, Angles = function() return cf() end, lookAt = function(a, b) local c = cf(a) if b and (b - a).Magnitude > 0 then c.LookVector = (b - a).Unit end return c end }
local function signal() local fns = {} return { Connect = function(_, f) table.insert(fns, f) end, Fire = function(_, ...) for _, f in ipairs(fns) do f(...) end end } end
local function enum() return setmetatable({}, { __index = function(t, k) local v = enum and setmetatable({ Name = k }, { __index = function(_, n) return n end }) rawset(t, k, v) return v end }) end
Enum = enum()
RaycastParams = { new = function() return {} end }
local Inst = {}
Inst.__index = Inst
local function inst(class, props)
	local o = setmetatable(props or {}, Inst)
	o.ClassName, o.attr, o.kids = class, {}, {}
	o.Died, o.AncestryChanged, o.Triggered = signal(), signal(), signal()
	return o
end
function Inst:IsA(c) return self.ClassName == c or c == "BasePart" and self.ClassName == "Part" end
function Inst:GetAttribute(k) return self.attr[k] end
function Inst:SetAttribute(k, v) self.attr[k] = v end
function Inst:FindFirstChild(n) for _, k in ipairs(self.kids) do if k.Name == n then return k end end return nil end
function Inst:WaitForChild(n) return self:FindFirstChild(n) or { __mod = n } end
function Inst:FindFirstChildOfClass(c) for _, k in ipairs(self.kids) do if k.ClassName == c then return k end end return nil end
function Inst:GetDescendants() return self.kids end
function Inst:GetChildren() return self.kids end
function Inst:PivotTo(c) self.PrimaryPart.Position = c.Position end
function Inst:GetPivot() return cf(self.PrimaryPart.Position) end
function Inst:SetNetworkOwner() end
function Inst:Destroy() self.Parent = nil self.AncestryChanged:Fire(self, nil) end
function Inst:MoveTo(p) self.goal = p end
function Inst:Invoke(...) return self.fn(...) end
Instance = { new = function(c) return inst(c) end }
Color3 = { fromHex = function(h) return h end, new = function() return "c" end }
---------------------------------------------------------------- the world: flat ground at y 0, one zone
local players = {}
local services = {}
services.Players = { PlayerRemoving = signal(), GetPlayers = function() return players end }
services.Lighting = { ClockTime = 12 }
local RS = inst("ReplicatedStorage")
RS.attr.W_To, RS.attr.W_WindAngle = "Clear", 0
services.ReplicatedStorage = RS
local SS = inst("ServerStorage")
services.ServerStorage = SS
services.ServerScriptService = { WaitForChild = function(_, n) return { __mod = n } end }
game = { GetService = function(_, n) return services[n] end }
workspace = inst("Workspace")
workspace.Terrain = inst("Terrain")
function workspace:GetServerTimeNow() return clock end
local wall = false
function workspace:Raycast(from, dir)
	if dir.Y < -5 then return { Position = v3(from.X, 0, from.Z), Normal = v3(0, 1, 0), Material = "Grass", Instance = inst("Part") } end
	return wall and { Position = from, Normal = v3(1, 0, 0) } or nil
end
function workspace:FindFirstChildWhichIsA() return nil end
workspace.FindFirstChild = function(self, n) return Inst.FindFirstChild(self, n) end

-- combat: what it takes off it takes off; a kill ends in Died
local ledger = {}
local service -- the stand-in SkillService
local attacks = 0
local npc = inst("BindableFunction", { Name = "CombatNPC" })
local damaged
npc.fn = function(what, a, b, n)
	if what == "register" then a.attr.CombatState = "idle" return true end
	if what == "attack" then attacks += 1 return true end
	local hum = b:FindFirstChildOfClass("Humanoid")
	local took = math.min(hum.Health, n)
	hum.Health -= took
	local player = players[1]
	for _, p in ipairs(players) do if p.Character == a then player = p end end
	local l = ledger[b] or { dealt = {}, maxHp = hum.MaxHealth }
	ledger[b] = l
	l.dealt[player] = (l.dealt[player] or 0) + took
	damaged({ char = b }, { char = a, player = player })
	if hum.Health <= 0 then hum.Died:Fire() end
	return took
end
local given = {}
local give = inst("BindableFunction", { Name = "GiveItem" })
give.fn = function(_, id, n) given[id] = (given[id] or 0) + n return 0 end
SS.kids = { npc, give }

MODS.ItemData = function()
	local items = setmetatable({}, { __index = function(t, k) return rawget(t, k) end })
	require({ __mod = "SkillData" }).install(items)
	items.Knife = { craft = { type = "SkinningKnife", mat = "Steel" } }
	return { Items = items }
end
MODS.CreatureModels = function()
	return { build = function(id, def)
		local root = inst("Part", { Name = "HumanoidRootPart", Position = v3(), Size = v3(1.7, 1.9, 4.2), AssemblyLinearVelocity = v3() })
		root.CFrame = cf()
		local hum = inst("Humanoid", { Health = def.hp, MaxHealth = def.hp, WalkSpeed = def.speed })
		local m = inst("Model", { Name = def.name, PrimaryPart = root, look = def.look })
		m.kids = { root, hum }
		root.Parent = m
		return m
	end }
end
MODS.CardEffects = function() return { cowed = function() return false end, skinTime = function(_, t) return t end, steady = function() return false end } end
MODS.JobPerkService = function() return { skin = function(_, loot) return loot end } end
MODS.ProgressionService = function() return { skinned = function() end } end
local function shared(_, n) return { __mod = n } end
-- the sea floor of the diving thread: none here
MODS.SeaFloat = function() return setmetatable({}, { __index = function() return function() return nil end end }) end
RS.WaitForChild = function(_, n) return (n == "Hunting" or n == "Skills") and { WaitForChild = shared } or { __mod = n } end

local D = require({ __mod = "SkillData" })
local C, R = require({ __mod = "HuntConfig" }), require({ __mod = "HuntRules" })
local HUNT = require({ __mod = "HuntService" })
local H = require({ __mod = "HuntingService" })
check("items: prime hides, bows and the journal are in the game's list", D.Items.PrimeDeerHide and D.Items.HuntingBow.bow == "HuntingBow" and D.Items.HuntersJournal.huntBook and D.Items.DeerHide ~= nil)

local perks, level, xp, sent, notes = {}, 30, 0, {}, {}
local function newPlayer(name)
	local root = inst("Part", { Name = "HumanoidRootPart", Position = v3(0, 3, 0), AssemblyLinearVelocity = v3(), CFrame = cf() })
	local head = inst("Part", { Name = "Head", Position = v3(0, 5, 0) })
	local hum = inst("Humanoid", { Health = 100, MaxHealth = 100, Sit = false })
	local char = inst("Model", { PrimaryPart = root, Parent = workspace })
	char.kids = { root, head, hum }
	root.Parent, head.Parent = char, char
	char.attr.CombatState = "idle"
	local p = { Name = name, UserId = #players + 1, Parent = true, Character = char, skills = {}, root = root, head = head }
	p.inv = { bar = { { id = "HuntingBow", count = 1 }, { id = "Knife", count = 1 } }, bag = {} }
	for i = 1, 20 do p.inv.bag[i] = false end
	table.insert(players, p)
	return p
end
service = { D = D, K = D.K, level = function() return level end, data = function(p) return p.skills end, current = function(p) return { inv = p.inv } end,
	notify = function(_, t) table.insert(notes, t) end, addXP = function(_, _, n) xp += n end, ledger = function(m) return ledger[m] end,
	onCreatureDamaged = function(f) damaged = f end, PROG = { jobPerk = function(_, n) return perks[n] == true end },
	fire = function(p, kind, what, data) table.insert(sent, { p = p, kind = kind, what = what, data = data }) end }
D.K.Zones = {}
H.init(service)
H.zones()[1].ring, H.zones()[1].weights, H.zones()[1].cap = { 0, 5000 }, { Deer = 1 }, 0
local me = newPlayer("Me")

-- moves everything on by dt: animals towards their goal, the player towards theirs
local goal, pace = nil, 16
local function tick(dt)
	local till = clock + dt
	while clock < till do
		clock += 0.05
		local p = me.root.Position
		local way = goal and (goal - p) * v3(1, 0, 1)
		if way and way.Magnitude > 1 then
			me.root.AssemblyLinearVelocity = way.Unit * pace
			me.root.Position = p + way.Unit * math.min(way.Magnitude, pace * 0.05)
			me.head.Position = me.root.Position + v3(0, 2, 0)
		else
			me.root.AssemblyLinearVelocity = v3()
		end
		for _, st in pairs(H.creatures()) do
			local g = st.hum.goal
			local w = g and (g - st.root.Position) * v3(1, 0, 1)
			if w and w.Magnitude > 1 then st.root.Position += w.Unit * st.hum.WalkSpeed * 0.05 end
		end
		for i = #queue, 1, -1 do
			local q = queue[i]
			if q and q.at <= clock then table.remove(queue, i) go(q.co) end
		end
	end
end
local function last(what) for i = #sent, 1, -1 do if sent[i].kind == "Hunt" and sent[i].what == what and (what ~= "Watch" or sent[i].p == me) then return sent[i].data, i end end end
local function forget() sent = {} end
local function till(what, seconds) for _ = 1, seconds * 10 do if last(what) then return last(what) end tick(0.1) end return nil end

-- walks a whole trail; wrong = how many wrong lines to take on the way. Returns the animal
local function track(wrong)
	goal, pace = me.root.Position + v3(0, 0, -4000), 16
	local sign = till("Sign", 60)
	assert(sign, "no trail showed")
	local from, seconds = clock, 0
	goal = sign[1].at
	while true do
		local near = last("Near")
		if near then break end
		local read = till("Read", 30)
		assert(read or last("Near"), "no sign read")
		if last("Near") then break end
		sent = {}
		for _, l in ipairs(read.lines) do
			if wrong > 0 and l[2] == 0 then
				wrong -= 1
				sent = {}
				goal = l[1]
				check("a wrong line goes cold", till("Cold", 20) ~= nil)
				goal = read.at
				tick(1)
			end
		end
		for _, l in ipairs(read.lines) do if l[2] == 1 then goal = l[1] end end
	end
	seconds = clock - from
	goal = nil
	local st = H.creatures()[last("Near").model]
	return st, seconds
end
-- up to `near` studs: walks while it feeds, stands while it does not
local function stalk(st, near)
	for _ = 1, 600 do
		local d = ((st.root.Position - me.root.Position) * v3(1, 0, 1)).Magnitude
		if d <= near then goal = nil tick(0.2) return d end
		goal = st.mood == "feed" and st.root.Position or nil
		tick(0.05)
		if not st.mood then return nil end
	end
end
local function shoot(st, late)
	goal = nil
	for _ = 1, 1500 do -- the arrow waits for the moment its head goes down
		if st.mood == "feed" and st.moodTo - os.clock() > C.Bow.Period + (late or 0) + 0.1 then break end
		tick(0.05)
	end
	local t = clock
	check("draw", HUNT.request(me, "draw", t) == true)
	tick(C.Bow.Period + (late or 0))
	return HUNT.request(me, "loose", { clock, (st.root.Position - me.head.Position).Unit })
end
local function skin(st, cuts)
	goal = nil
	me.root.Position = st.root.Position + v3(2, 3, 0)
	tick(0.1)
	forget()
	check("skinning starts", H.startSkin(me, st.model) == true, notes[#notes])
	local s = H.session(me)
	if cuts then
		for i = 1, C.Seam.Points do
			tick(s.seam.t0 + s.seam.points[i] * s.seam.beat - clock)
			local res = HUNT.request(me, "cut", clock)
			check("a cut on the point", res and res.i == i and res.word == "clean", res and res.word)
			check("one cut a point", HUNT.request(me, "cut", clock) == nil)
		end
	end
	tick(s.dur)
	return last("Count")
end

---------------------------------------------------------------- 1. a clean hunt from the first print to the count
tick(3)
check("no bow, no raise in a fight", (function() me.Character.attr.CombatState = "windup" HUNT.raise(me, { bow = "HuntingBow" }) me.Character.attr.CombatState = "idle" return me.Character.attr.HuntBow == nil end)())
local st, secs = track(0)
check("the trail is a deer's and ends at a living one", st and st.id == "Deer" and st.q.by == me and st.hum.Health == 60)
check("something every few seconds", secs < 20, secs)
HUNT.raise(me, { bow = "HuntingBow" })
check("the bow is up", me.Character.attr.HuntBow == "HuntingBow")
local d = stalk(st, 30)
check("walking while it feeds and standing while it listens brings you near", d ~= nil and d <= 31, d)
local before = clock
local res = shoot(st)
check("a release on the ring is clean, and the deer falls", res and res.word == "clean" and res.hit and st.hum.Health <= 0, res and res.word)
check("the trail closes", last("End") and last("End").why == "taken")
given, xp = {}, 0
HUNT.raise(me, { bow = "HuntingBow" })
check("down again", me.Character.attr.HuntBow == nil)
local count = skin(st, true)
check("the count", count and count.grade ~= "common" and count.flawless and count.chain == 1 and count.xp > 0, count and count.grade)
check("prime hides handed over with the ordinary one", (given.PrimeDeerHide or 0) >= 1 and given.DeerHide == 1, given.PrimeDeerHide)
check("experience: kill, skin and hunt", xp == 50 or xp > 50 + count.xp - 1, xp)
check("the journal holds it", me.skills.hunt.kinds.Deer.n == 1 and me.skills.hunt.chain == 1)

---------------------------------------------------------------- 2. wrong lines, a startled deer, its fresh sign, then lost
forget()
st = track(2)
check("wrong lines are faults, the trail goes on", st ~= nil and st.q.faults == 2, st and st.q.faults)
goal, pace = st.root.Position, 16
for _ = 1, 400 do if not st.mood then break end tick(0.05) end
check("walking on while it listens startles it", st.mood == nil and last("Gone") ~= nil)
forget()
goal = nil
local fresh = till("Sign", 8)
check("it leaves one fresh sign", fresh and fresh[1].fresh == true and fresh[1].lasts == C.Trail.Heels)
if fresh then goal, pace = fresh[1].at, 22 end
local near = till("Near", 15)
st = near and H.creatures()[near.model]
check("the same animal again", st and st.q.spooked == 1 and st.q.faults == 2)
check("reached at a run: it is out of breath", near and near.winded == true and st.winded and st.q.heels == true)
pace = 16
goal = st.root.Position
for _ = 1, 400 do if not st.mood then break end tick(0.05) end
goal = nil
tick(8)
check("the second time it is gone, one step of the chain with it", last("End") and last("End").why == "lost" and me.skills.hunt.chain == 0)

---------------------------------------------------------------- 3. an arrow gone wide; a boar that turns on you; no seam at all
forget()
H.zones()[1].weights = { Boar = 1 }
st = track(0)
check("an older animal for a better hunter", st.q.rank == 2 and st.model.Name:find("Old") ~= nil, st.model.Name)
tick(1)
HUNT.raise(me, { bow = "HuntingBow" })
stalk(st, 35)
res = shoot(st, 0.3)
check("off the ring is wide, and it comes for you", res.word == "miss" and st.target ~= nil and st.mood == nil and st.hum.Health == 140, res.word)
me.Character.attr.CombatState = "stunned"
tick(0.3)
check("a blow lowers the bow", me.Character.attr.HuntBow == nil)
me.Character.attr.CombatState = "idle"
-- it stands and warns, comes straight and past you, and needs a moment to turn
goal = me.root.Position + v3(0.1, 0, 0)
local seen, blows = {}, {}
for _ = 1, 160 do
	local before, was = attacks, st.model.attr.Temper
	tick(0.05)
	local p = st.model.attr.Temper
	if p and seen[#seen] ~= p then table.insert(seen, p) seen[p] = seen[p] or clock end
	if attacks > before then table.insert(blows, was) end
end
check("the boar warns, charges, turns", table.concat(seen, " "):find("warn charge turn") ~= nil, table.concat(seen, " "))
check("it warns long enough to see", seen.charge and seen.charge - seen.warn >= 0.7 and seen.charge - seen.warn < 1.3, seen.charge and seen.charge - seen.warn)
check("it attacks, and only out of its charge", #blows > 0 and blows[1] == "charge", table.concat(blows, " "))
given = {}
npc.fn("damage", me.Character, st.model, 999)
count = skin(st, false)
check("no cut at all still gives a common hide", count and count.grade == "common" and given.BoarHide == 1 and given.PrimeBoarHide == nil, count and count.grade)

---------------------------------------------------------------- 4. what a client must not get away with
tick(2)
check("no draw without a bow", HUNT.request(me, "draw", clock) == false)
HUNT.raise(me, { bow = "HuntingBow" })
check("bad values", HUNT.request(me, "draw", 0 / 0) == false and HUNT.request(me, "loose", "x") == nil and HUNT.request(me, "nonsense") == nil and HUNT.request(me, 5) == nil)
local other = newPlayer("Other")
other.root.Position, other.head.Position = me.root.Position + v3(0, 0, -20), me.root.Position + v3(0, 2, -20)
tick(1)
HUNT.request(me, "draw", clock)
tick(1)
res = HUNT.request(me, "loose", { clock, v3(0, 0, -1) })
check("an arrow at a player hits nobody", res.hit == false and other.Character:FindFirstChildOfClass("Humanoid").Health == 100)
tick(1)
HUNT.request(me, "draw", clock - 50)
res = HUNT.request(me, "loose", { clock + 50, v3(0, 0, -1) })
check("a made-up time is cut to what a delay can be", res.word ~= "clean" and res.word ~= "hit", res.word)
tick(1)
local hare = H.creatures()[H.spawn("Hare", me.root.Position + v3(0, 0, -30))]
hare.fleeUntil = 0
wall = true
HUNT.request(me, "draw", clock)
tick(1)
res = HUNT.request(me, "loose", { clock, (hare.root.Position - me.head.Position).Unit })
check("not through a wall", res.hit == false and hare.hum.Health == 20)
wall = false

---------------------------------------------------------------- 4b. while it looks at you: no shot, and the ring starts anew when it feeds
tick(6)
H.zones()[1].weights = { Deer = 1 }
other.root.Position = me.root.Position + v3(0, 0, 300)
local deer = H.creatures()[H.spawn("Deer", me.root.Position + v3(0, 0, -40))]
if not me.Character.attr.HuntBow then HUNT.raise(me, { bow = "HuntingBow" }) end
for _ = 1, 100 do if deer.mood == "rise" or deer.mood == "listen" then break end tick(0.05) end
tick(0.15)
check("its eyes are on you", last("Watch") and last("Watch").on == true)
HUNT.request(me, "draw", clock)
tick(1)
if deer.mood ~= "feed" then
	res = HUNT.request(me, "loose", { clock, (deer.root.Position - me.head.Position).Unit })
	check("nothing flies while it looks at you", res.word == "watched" and deer.mood ~= nil and deer.hum.Health > 0, res.word)
end
for _ = 1, 100 do if deer.mood == "rise" then break end tick(0.05) end
HUNT.request(me, "draw", clock)
tick(0.15)
for _ = 1, 100 do if deer.mood == "feed" then break end tick(0.05) end
tick(0.15)
local w = last("Watch")
check("the string was held and the ring is a new one", w.on == false and w.draw and clock - w.draw < 0.5 and deer.mood == "feed", w.draw and ("%s %.2f %s"):format(tostring(w.on), clock - w.draw, tostring(deer.mood)))
local hare2 = H.creatures()[H.spawn("Hare", me.root.Position + v3(0, 0, 60))]
hare2.fleeUntil = 0
tick(0.1)
hare2.mood, hare2.moodFrom, hare2.moodTo, hare2.hears = "listen", clock, clock + 60, me
local held = last("Watch")
check("one ring fits in every time it feeds", deer.moodTo - w.draw > C.Bow.Period)
tick(w.draw + C.Bow.Period - clock)
res = HUNT.request(me, "loose", { w.draw + C.Bow.Period, (deer.root.Position - me.head.Position).Unit })
check("and it can be met, though a hare behind you looks up", res.word == "clean" and res.hit and held.on == false, res.word)
H.despawn(hare2)
me.Character.attr.Stance, me.Character.attr.NoticeWild = "crouch", 0.5
deer = H.creatures()[H.spawn("Deer", me.root.Position + v3(0, 0, -45))]
pace = 8
tick(0.3)
for _ = 1, 100 do if deer.mood == "listen" then break end tick(0.05) end
goal = deer.root.Position
tick(0.8)
check("crouched it takes you for further away", deer.mood ~= nil)
goal, me.Character.attr.Stance, me.Character.attr.NoticeWild, pace = nil, nil, nil, 16
H.despawn(deer)

---------------------------------------------------------------- 4c. two trails to choose from; the rarest coat, once it has been seen
if me.Character.attr.HuntBow then HUNT.raise(me, { bow = "HuntingBow" }) end
local function fresh2() -- walks until a trail shows, without going to it
	forget()
	goal, pace = me.root.Position + v3(0, 0, -4000), 16
	local s = till("Sign", 60)
	goal = nil
	return s
end
local function leave(s) -- far away from it, until it is given up
	me.root.Position = me.root.Position + v3(0, 0, 900)
	check("a trail left behind ends without a fault", till("End", 40) and last("End").why == "far")
end
me.skills.hunt.kinds.Deer.n = 5
me.skills.hunt.ask = { id = "clean", species = "Deer" }
H.zones()[1].weights = { Deer = 1 }
local pair = fresh2()
check("two trails show, and one is older and deeper", pair and #pair == 2 and pair[2].deep == true and not pair[1].deep and pair[1].name == "Deer" and (pair[1].at - pair[2].at).Magnitude > 2 * C.Trail.Arrive, pair and #pair)
goal = pair[2].at
local told = till("Read", 10)
check("the deep one has one more sign", told and told.need == 4 and told.print == "hoof", told and told.need)
leave()
me.skills.hunt.kinds.Deer.tale, me.skills.hunt.kinds.Deer.found = C.Tale.First, 0
pair = fresh2()
check("seen, but not its hour: no strange prints", pair and not pair[2].strange)
leave()
RS.attr.W_To = "Fog"
pair = fresh2()
check("in the fog its prints are there", pair and pair[2] and pair[2].strange == true)
goal = pair[2].at
told = till("Read", 10)
for _ = 1, 6 do
	if last("Near") then break end
	local read = till("Read", 20)
	if not (read and read.lines) then break end
	for _, l in ipairs(read.lines) do if l[2] == 1 then goal = l[1] end end
	forget()
end
goal = nil
deer = H.creatures()[till("Near", 5).model]
check("it is the white one, and a large one", deer.q.coat == 3 and deer.q.size >= C.Tale.Size)
deer.q.spooked = 2
goal = deer.root.Position
for _ = 1, 400 do if not deer.mood then break end tick(0.05) end
goal = nil
tick(8)
check("lost, the tale goes on", last("End") and last("End").why == "lost" and me.skills.hunt.kinds.Deer.tale == C.Tale.First - C.Tale.Slip, me.skills.hunt.kinds.Deer.tale)
RS.attr.W_To = "Clear"
me.skills.hunt.kinds.Deer.n = 1

---------------------------------------------------------------- 5. admin, a rare coat, leaving
forget()
check("F2: a trail of any kind with any coat", HUNT.admin(me, "Wolf", 3) == true and HUNT.admin(me, "Dragon") == false)
goal = last("Sign")[1].at
st = nil
for _ = 1, 8 do
	local read = till("Read", 20)
	if last("Near") or not read.lines then break end
	if read.coat then check("the coat shows before the end", read.coat == "Alpha") end
	forget()
	for _, l in ipairs(read.lines) do if l[2] == 1 then goal = l[1] end end
end
st = H.creatures()[till("Near", 5).model]
check("the coat is on it", st.q.coat == 3 and st.model.look.color == C.Species.Wolf.coats[3][3] and st.model.Name:find("Alpha") ~= nil, st.model.Name)
-- a wolf circles, and springs when you look away
HUNT.hurt(st)
goal = nil
me.root.Position = st.root.Position + v3(0, 0, 12)
st.home = st.root.Position
st.target = { player = me, root = me.root, char = me.Character }
me.root.CFrame = cf() -- its LookVector is -Z: at the wolf
local order, far, moved, was = {}, 0, 0, st.root.Position
for _ = 1, 30 do tick(0.05) if order[#order] ~= st.model.attr.Temper then table.insert(order, st.model.attr.Temper) end moved += (st.root.Position - was).Magnitude was = st.root.Position
	me.root.CFrame.LookVector = ((st.root.Position - me.root.Position) * v3(1, 0, 1)).Unit end
check("it circles while you look at it, and never stands", st.model.attr.Temper == "circle" and moved > 12 and (st.root.Position - me.root.Position).Magnitude > 7, st.model.attr.Temper)
local n0 = attacks
me.root.CFrame.LookVector = ((me.root.Position - st.root.Position) * v3(1, 0, 1)).Unit
local sprang
for _ = 1, 60 do
	tick(0.05)
	me.root.CFrame.LookVector = ((me.root.Position - st.root.Position) * v3(1, 0, 1)).Unit
	sprang = sprang or st.model.attr.Temper == "spring"
	if attacks > n0 then break end
end
check("your back is turned: it springs and bites", sprang and attacks > n0)
tick(0.5)
check("then it circles again", st.model.attr.Temper == "circle", st.model.attr.Temper)
st.target, st.def = nil, setmetatable({ behaviour = "defend" }, { __index = st.def })
tick(0.6)
check("nobody left: its temper cools", st.model.attr.Temper == nil and st.temper == nil)
-- a bear stands up, comes after you, and does not stop to threaten as long as it reaches you
goal = nil
local bear = H.creatures()[H.spawn("Bear", me.root.Position + v3(0, 0, 18))]
bear.home, bear.target = bear.root.Position, { player = me, root = me.root, char = me.Character }
for _ = 1, 20 do if bear.model.attr.Temper then break end tick(0.05) end
local stood = bear.root.Position
check("the bear stands up first", bear.model.attr.Temper == "warn", bear.model.attr.Temper)
n0 = attacks
tick(C.Temper.Bear.Warn - 0.2)
check("and stays where it is", bear.model.attr.Temper == "warn" and (bear.root.Position - stood).Magnitude < 0.5 and attacks == n0)
local stands, last_ = 0, bear.model.attr.Temper
for _ = 1, 200 do tick(0.05) if bear.model.attr.Temper == "warn" and last_ ~= "warn" then stands += 1 end last_ = bear.model.attr.Temper end
check("then it hunts you, blow after blow, without standing up again", attacks >= n0 + 2 and stands == 0, `{attacks - n0} blows, stood {stands}`)
H.despawn(bear)
services.Players.PlayerRemoving:Fire(me)
check("a leaving hunter's quarry goes too", H.creatures()[st.model] == nil)
table.remove(players, 1)
local saved = R.book(me.skills.hunt)
check("the save reads back", saved.kinds.Deer.n == 1 and saved.kinds.Boar.n == 1)
tick(5)
print(("%d passed, %d failed"):format(pass, fail))
if fail > 0 then error("failed") end
