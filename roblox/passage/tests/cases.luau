local vec, cf, new = Sim.vec, Sim.cf, Sim.new
local failed = 0
local function check(name, ok, note)
	if not ok then failed += 1 end
	print((if ok then "ok    " else "WRONG ") .. name .. (if note then "  (" .. note .. ")" else ""))
end
local BASE = { A = cf(vec(0, -366, 0)), B = cf(vec(500, -2640, -300), math.pi / 2) }
local PATH = { vec(0, 0, 0), vec(0, 0, 60), vec(50, 0, 60), vec(50, 0, 120), vec(100, 0, 120) } -- 220 long, core 45 to 175
local function pointAt(s)
	if s < 0 then return PATH[1] + vec(0, 0, s) end
	for i = 2, #PATH do
		local d = PATH[i] - PATH[i - 1]
		if s <= d.Magnitude or i == #PATH then return PATH[i - 1] + d * (s / d.Magnitude) end
		s -= d.Magnitude
	end
	return PATH[#PATH]
end

local function world(kind, lat, opts)
	opts = opts or {}
	Sim.now = 0
	local W = { machines = {}, byUid = {}, mail = {}, lat = lat, who = {} }
	local function send(delay, fn) table.insert(W.mail, { at = Sim.now + delay, fn = fn }) end
	local function build(name)
		local m, load_, loaded = Sim.machine(name)
		m.uid = {}
		local function own(uid, inst) inst:SetAttribute("uid", uid) m.uid[uid] = inst return inst end
		m.own = own
		m.remote = new("RemoteEvent") m.remote.OnServerEvent = Sim.task and Sim.signal() m.remote.OnClientEvent = Sim.signal()
		local all = new("Folder", m.workspace, { Name = "Passages" })
		local way = new("Folder", all, { Name = "Test" }) m.way = way
		for _, side in { "A", "B" } do
			local model = new("Model", nil, { Name = side })
			local base = new("Part", model, { Name = "Base", CFrame = BASE[side], Size = vec(12, 10, 12) }) model.PrimaryPart = base
			if kind == "Bend" then
				local path = new("Folder", model, { Name = "Path" })
				for i, p in PATH do new("Part", path, { Name = tostring(i), CFrame = cf(BASE[side] * p) }) end
			else
				local rings = new("Folder", model, { Name = "Rings" })
				local ring = new("Model", rings, { Name = "R" }) ring.PrimaryPart = new("Part", ring, { CFrame = BASE[side] })
			end
			new("Part", model, { Name = "Door", CFrame = BASE[side] * cf(if kind == "Bend" then pointAt(if side == "A" then 0 else 220) else vec(6, 0, 0)), Size = vec(8, 10, 1), CanCollide = true })
			local fire = new("Part", model, { Name = "Fire", CFrame = BASE[side] }) new("Sound", fire, { Name = "Burn", TimePosition = if side == "A" then 1 else 7 })
			own(side, model) model.Parent = way
		end
		local mods = {}
		local function req(inst)
			local n = inst.Name
			if mods[n] == nil then mods[n] = SRC[n](m.env, inst, req) end
			return mods[n]
		end
		for _, n in { "PassageConfig", "PassageCore", "PassageRide", "PassageStandIn", "PassageService", "PassageView" } do local s = load_(n) m[n] = s end
		m.req = req
		m.addPlayer = function(uid)
			local p = own(uid, new("Player", m.rs, { Name = uid }))
			local char = own(uid .. ".char", new("Model", m.workspace, { Name = uid }))
			local root = own(uid .. ".root", new("Part", char, { Name = "HumanoidRootPart" })) char.PrimaryPart = root
			new("Humanoid", char) new("Trail", root)
			p.Character = char
			rawget(p, "p").GetNetworkPing = function() return W.lat[uid] * 2 end
			rawget(p, "p").AddReplicationFocus = function() W.foci = (W.foci or 0) + 1 end
			rawget(p, "p").RemoveReplicationFocus = function() W.foci -= 1 end
			table.insert(m.players.list, p)
			return p
		end
		table.insert(W.machines, m) W[name] = m
		return m
	end
	-- arguments that name a thing arrive as that machine's own thing, or as nil when it has none
	local function map(v, m)
		if type(v) ~= "table" then return v end
		if getmetatable(v) == getmetatable(m.workspace) then return m.uid[v:GetAttribute("uid")] end
		if getmetatable(v) then return v end
		local o = {} for k, x in v do o[k] = map(x, m) end return o
	end
	local S = build("server")
	for uid in lat do S.addPlayer(uid) end
	rawget(S.remote, "p").FireClient = function(_, p, ...)
		local a, n, c = { ... }, select("#", ...), W[p.Name]
		if c then send(W.lat[p.Name], function() local o = {} for i = 1, n do o[i] = map(a[i], c) end c.remote.OnClientEvent:Fire(table.unpack(o, 1, n)) end) end
	end
	for uid in lat do
		local c = build(uid)
		for other in lat do c.addPlayer(other) end
		c.players.LocalPlayer = c.uid[uid]
		c.remote.Name = "PassageEvent" c.remote.Parent = c.rs
		rawget(c.remote, "p").FireServer = function(_, ...) local a = { ... } send(W.lat[uid], function() S.remote.OnServerEvent:Fire(S.uid[uid], table.unpack(a)) end) end
		if opts.loadAt and opts.loadAt[uid] then
			local late, B = opts.loadAt[uid], c.uid.B
			B.Parent = nil
			c.around = function(p) return if p.Y < -1000 and Sim.now < late.exit then 100 else 1000 end
			Sim.task.delay(late.twin, function() B.Parent = c.way end)
		end
	end
	W.setup = opts.setup if W.setup then W.setup(W) end
	S.service = S.req(S.PassageService) S.service.start()
	if kind ~= "Bend" then S.service.register("Test", S.way, opts.def) end
	for uid in lat do W[uid].view = W[uid].req(W[uid].PassageView) W[uid].view.start() end
	-- folder attributes reach everybody
	function W.sync() for uid in lat do for _, k in { "Kind", "Open", "Speed" } do W[uid].way:SetAttribute(k, S.way:GetAttribute(k)) end end end
	function W.frame(dt)
		Sim.now += dt
		local due, rest = {}, {}
		for _, x in W.mail do table.insert(if x.at <= Sim.now then due else rest, x) end
		W.mail = rest for _, x in due do x.fn() end
		W.sync() Sim.runWaiting()
		for _, m in W.machines do m.run.Stepped:Fire(Sim.now, dt) end
		if W.walk then W.walk(dt) end
		-- a machine tells the server where its own body is, twenty times a second; the server tells the others
		W.net = (W.net or 0) + dt
		if W.net >= 1 / 20 then
			W.net = 0
			for uid in lat do
				local r = W[uid].uid[uid .. ".root"] local c, v = r.CFrame, r.AssemblyLinearVelocity
				send(W.lat[uid], function()
					local sr = S.uid[uid .. ".root"] sr.CFrame = c sr.AssemblyLinearVelocity = v
					for o in lat do if o ~= uid then send(W.lat[o], function() local x = W[o].uid[uid .. ".root"] x.CFrame = c x.AssemblyLinearVelocity = v end) end end
				end)
			end
			for _, id in W.things or {} do local c = S.uid[id].CFrame for o in lat do send(W.lat[o], function() W[o].uid[id].CFrame = c end) end end
		end
		for _, m in W.machines do m.run.Heartbeat:Fire(dt) end
		for _, m in W.machines do m.run.RenderStepped:Fire(dt) end
		if W.look then W.look() end if W.lookToo then W.lookToo() end
	end
	function W.run(t) local stop = Sim.now + t while Sim.now < stop do W.frame(1 / 60) end end
	return W, S
end
local function sideOf(p) return if p.Y > -1500 then "A" else "B" end
local function rootOn(W, m, uid) return W[m].uid[uid .. ".root"] end

-- people walk by themselves; whichever copy they stand in is the module's business alone
local function chase(label, lat, plan, seconds, opts)
	local W, S = world("Bend", lat, opts)
	local s, last, lost, longest, run, jumps, camBad, drift = {}, {}, 0, 0, {}, 0, 0, 0
	for uid in lat do
		s[uid] = plan[uid](0)
		for _, m in W.machines do m.uid[uid .. ".root"].CFrame = cf(BASE[opts and opts.start and opts.start[uid] or "A"] * pointAt(s[uid])) end
	end
	W.walk = function(dt)
		for uid in lat do
			local want = plan[uid](Sim.now)
			local r = rootOn(W, uid, uid)
			local side = sideOf(r.Position)
			-- the copy ends behind the last bend: a wall in A, a wall in B
			if side == "A" then want = math.min(want, 220) else want = math.max(want, 0) end
			local before = pointAt(s[uid]) s[uid] = want
			r.AssemblyLinearVelocity = BASE[side].Rotation * ((pointAt(want) - before) * (1 / dt))
			r.CFrame = cf(BASE[side] * pointAt(want), BASE[side].r)
			W[uid].workspace.CurrentCamera.CFrame = r.CFrame * cf(vec(0, 5, 12)) -- a camera that follows
		end
	end
	local trueHits, badHits = 0, 0
	W.look = function()
		for me in lat do
			local mine = rootOn(W, me, me)
			for o in lat do
				if o ~= me and math.abs(s[o] - s[me]) < 45 and s[me] > 20 and s[me] < 200 then
					local seen = W[me].view.drawnAt(rootOn(W, me, o))
					local key = me .. o
					local gone = sideOf(seen.Position) ~= sideOf(mine.Position)
					if not gone then
						-- how far from where they should be drawn, in the copy we stand in
						local at = BASE[sideOf(mine.Position)] * pointAt(s[o])
						drift = math.max(drift, (at - seen.Position).Magnitude)
					end
					run[key] = if gone then (run[key] or 0) + 1 else 0
					if gone then lost += 1 longest = math.max(longest, run[key]) end
				end
			end
		end
		local ids = {} for uid in lat do table.insert(ids, uid) end table.sort(ids)
		if #ids >= 2 and math.abs(s[ids[1]] - s[ids[2]]) < 45 then
			local a, b = rootOn(W, "server", ids[1]).Position, rootOn(W, "server", ids[2]).Position
			trueHits += 1
			if (S.service.samePlace(a, b) - b).Magnitude > 60 then badHits += 1 end
		end
	end
	local changes = 0 S.service.onShifted(function() changes += 1 end)
	W.run(seconds)
	check(label .. ": nobody vanishes", lost == 0, lost .. " pictures, longest " .. longest)
	check(label .. ": drawn where they are", drift < 25, ("%.0f studs off at most, the delay of the net included"):format(drift))
	check(label .. ": blows on the server still measure right", badHits == 0, badHits .. " of " .. trueHits)
	for _, w in S.warned do print("      server says: " .. w) end
	return W, S, s, changes
end

-- the rules alone
do
	local W, S = world("Bend", { p = 0.03 })
	local Core = S.req(S.PassageCore)
	local shape = { length = 220, core = { 45, 175 }, link = 90, stick = 15 }
	local function plan(list) local o = {} for _, m in Core.plan(list, shape) do o[m.id] = m.to end return o end
	local function m(id, side, s, passive) return { id = id, side = side, s = s, passive = passive } end
	check("alone in the middle: stays", next(plan({ m("a", "A", 110) })) == nil)
	check("alone at the far end: goes over", plan({ m("a", "A", 180) }).a == "B")
	check("a pair goes together", plan({ m("a", "A", 176), m("b", "A", 130) }).b == "B")
	check("two far apart stay apart", next(plan({ m("a", "B", 180), m("b", "A", 50) })) == nil)
	check("from both sides: one side in the end", (function() local r = plan({ m("a", "B", 130), m("b", "A", 90) }) return (r.a ~= nil) ~= (r.b ~= nil) end)())
	local long = plan({ m("a", "A", 20), m("b", "A", 70), m("c", "A", 120), m("d", "A", 178) })
	check("a row out at both ends is cut once, at the widest gap", long.d == "B" and not long.c and not long.b and not long.a)
	check("things alone never move", next(plan({ m("bag", "A", 180, true) })) == nil)
	check("things go with people", plan({ m("a", "A", 180), m("bag", "A", 150, true) }).bag == "B")
	local calm = true
	for i = 1, 500 do -- after one plan is carried out the next must be empty, whoever stands where
		local rng = math.random local list = {}
		for k = 1, rng(1, 8) do table.insert(list, m(k, if rng() < 0.5 then "A" else "B", rng() * 220, rng() < 0.2)) end
		for _, mv in Core.plan(list, shape) do list[mv.id].side = mv.to end
		if #Core.plan(list, shape) > 0 then calm = false end
	end
	check("500 random groups: settled after one change", calm)
	check("too short a bend is refused", Core.check({ length = 120, core = { 45, 75 }, link = 60 }, 45) ~= nil)
end

local run = 25
chase("chase down, 40 and 120 ms", { ann = 0.04, bob = 0.12 }, { ann = function(t) return -60 + run * t end, bob = function(t) return -75 + run * t end }, 12)
chase("chase up, 120 and 40 ms", { ann = 0.12, bob = 0.04 }, { ann = function(t) return 280 - run * t end, bob = function(t) return 300 - run * t end }, 13, { start = { ann = "B", bob = "B" } })
chase("meeting head on", { ann = 0.05, bob = 0.09 }, { ann = function(t) return math.min(-60 + run * t, 110) end, bob = function(t) return math.max(280 - run * t, 118) end }, 12, { start = { bob = "B" } })
do
	local W, S, s, n = chase("a fight to and fro over the edge", { ann = 0.05, bob = 0.05 }, {
		ann = function(t) return if t < 9 then math.min(-40 + run * t, 170) else 172 + 12 * math.sin(t * 1.7) end,
		bob = function(t) return if t < 9 then math.min(-50 + run * t, 160) else 164 + 10 * math.sin(t * 2.3) end }, 40)
	check("a fight to and fro: one change, not many", n == 2, n .. " bodies moved")
end
chase("two horses head on", { ann = 0.05, bob = 0.09 }, { ann = function(t) return math.min(-60 + 46 * t, 110) end, bob = function(t) return math.max(280 - 46 * t, 118) end }, 9, { start = { bob = "B" } })
chase("four in a row", { a = 0.03, b = 0.06, c = 0.09, d = 0.12 }, { a = function(t) return -40 + 20 * t end, b = function(t) return -60 + 20 * t end, c = function(t) return -80 + 20 * t end, d = function(t) return -100 + 20 * t end }, 17)
chase("very late net, 250 ms", { ann = 0.25, bob = 0.1 }, { ann = function(t) return -60 + run * t end, bob = function(t) return -72 + run * t end }, 12)
chase("two horses at 46", { ann = 0.05, bob = 0.08 }, { ann = function(t) return -90 + 46 * t end, bob = function(t) return -110 + 46 * t end }, 8)
do
	local W, S, s = chase("turning round halfway", { ann = 0.05 }, { ann = function(t) return if t < 11 then math.min(-60 + run * t, 190) else 190 - run * (t - 11) end }, 24)
	check("turning round halfway: back in A", sideOf(rootOn(W, "server", "ann").Position) == "A")
	check("the ribbon of the blade is cleared", W.ann.uid["ann.root"]:FindFirstChild("Trail"):GetAttribute("cleared") == true)
	check("a fire burns on in the other copy", W.ann.uid.B:FindFirstChild("Fire").Burn == nil and W.ann.uid.B:FindFirstChild("Fire"):FindFirstChild("Burn").TimePosition == 1)
end
do -- a cart and a foe that the server moves
	local W, S = chase("a foe that hunts, moved by the server", { ann = 0.08 }, { ann = function(t) return -60 + 20 * t end }, 13, { setup = function(W)
		W.things = { "foe.root" }
		for _, m in W.machines do
			local foe = m.own("foe", new("Model", m.workspace, { Name = "foe" })) local r = m.own("foe.root", new("Part", foe, { Name = "HumanoidRootPart", CFrame = cf(BASE.A * pointAt(0)) }))
			foe.PrimaryPart = r new("Humanoid", foe) m.tags.PassageCarry = { foe }
		end
		local r = W.server.uid["foe.root"]
		W.server.run.Heartbeat:Connect(function() local x = 20 * Sim.now - 75 if x > 0 then local b = BASE[sideOf(r.Position)] r.CFrame = cf(b * pointAt(x), b.r) end end)
		W.foeLost = 0
		W.lookToo = function() local x = 20 * Sim.now - 75 if x > 5 and x < 195 and sideOf(W.ann.view.drawnAt(W.ann.uid["foe.root"]).Position) ~= sideOf(rootOn(W, "ann", "ann").Position) then W.foeLost += 1 end end
	end })
	check("the foe never vanishes", W.foeLost == 0, W.foeLost .. " pictures")
end
do -- one machine has not loaded the other copy yet
	local W = chase("one slow machine", { ann = 0.05, bob = 0.08 }, { ann = function(t) return math.min(-60 + 20 * t, 150) end, bob = function(t) return math.min(-70 + 20 * t, 140) end }, 14, { loadAt = { bob = { twin = 6, exit = 9 } } })
end

-- a floor that really moves tells the ride where it is
do
	local W, S = world("Bend", { ann = 0.05 })
	local ride = S.req(S.PassageRide).new({ length = 340, shortest = 13, cruise = 16, slow = 6, closing = 1.2, grace = 10, giveUp = 45, twin = false })
	ride:start()
	local gone, t, arrived = 0, 0, nil
	while t < 60 and not arrived do
		local there = t > 35
		local e = ride:step(0.1, { twin = true, all = { A = true, B = there }, any = { A = true, B = there }, riders = 1, gone = gone })
		if ride.phase == "Riding" then gone += ride.speed * 0.1 end
		if not there and gone > 339 then break end
		t += 0.1 if e == "arrived" then arrived = t end
	end
	check("open floor: waits before the end, then arrives", arrived ~= nil and arrived > 35 and arrived < 40, ("%.1f s"):format(arrived or -1))
end

-- lifts
local function lift(label, lat, def, opts)
	local W, S = world("Cabin", lat, { def = def, loadAt = opts.loadAt })
	for uid in lat do for _, m in W.machines do m.uid[uid .. ".root"].CFrame = cf(BASE.A * vec(1, 0, 1)) end end
	local heard = {} S.service.onRide(function(_, what) table.insert(heard, ("%s@%.0f"):format(what, Sim.now)) end)
	W.run(1.5)
	check(label .. ": leaves", S.service.ride("Test"))
	return W, S, heard
end
do
	local W, S, heard = lift("lift, quick machines", { ann = 0.05, bob = 0.1 }, { kind = "Cabin", length = 130, shortest = 8 }, {})
	local t0 = Sim.now
	while S.way:GetAttribute("Open") ~= "B" and Sim.now < 90 do W.frame(1 / 60) end
	check("lift, quick machines: at least the shortest ride", Sim.now - t0 >= 8 and Sim.now - t0 < 16, ("%.1f s"):format(Sim.now - t0))
	W.run(1)
	check("lift: both are below", sideOf(rootOn(W, "server", "ann").Position) == "B" and sideOf(rootOn(W, "server", "bob").Position) == "B", table.concat(heard, " "))
	check("lift: the lower door is open, the upper one shut", not W.ann.uid.B:FindFirstChild("Door").CanCollide and W.ann.uid.A:FindFirstChild("Door").CanCollide)
end
do
	local W, S, heard = lift("lift, slow machine", { ann = 0.05, bob = 0.1 }, { kind = "Cabin", length = 130, shortest = 8 }, { loadAt = { bob = { twin = 6, exit = 25 } } })
	local t0, early, slowest = Sim.now, false, 99
	while S.way:GetAttribute("Open") ~= "B" and Sim.now < 90 do W.frame(1 / 60) local v = S.way:GetAttribute("Speed") if v > 0 and Sim.now - t0 > 4 and Sim.now < 25 then slowest = math.min(slowest, v) end end
	check("lift, slow machine: longer, never empty, never stopped", Sim.now >= 25 and Sim.now < 32 and slowest >= 5.5, ("open at %.0f s, loaded at 25 s, slowest %.1f"):format(Sim.now, slowest))
end
do
	local W, S, heard = lift("lift, turned round", { ann = 0.05 }, { kind = "Cabin", length = 130, shortest = 8 }, {})
	W.run(9) local below = sideOf(rootOn(W, "ann", "ann").Position)
	check("lift, turned round after the change", below == "B" and S.service.turnBack("Test"))
	W.run(14)
	check("lift, turned round: home again, upper door open", sideOf(rootOn(W, "server", "ann").Position) == "A" and S.way:GetAttribute("Open") == "A", table.concat(heard, " "))
end
do
	local W, S, heard = lift("lift, nothing ever loads", { ann = 0.05 }, { kind = "Cabin", length = 130, shortest = 8 }, { loadAt = { ann = { twin = 6, exit = 1e9 } } })
	W.run(85)
	check("lift, nothing ever loads: back up, and logged", S.way:GetAttribute("Open") == "A" and #S.warned > 0 and sideOf(rootOn(W, "ann", "ann").Position) == "A", table.concat(heard, " "))
end
do -- waking up in a place that is not there yet
	local W, S = world("Bend", { ann = 0.05 }, { loadAt = { ann = { twin = 1, exit = 4 } } })
	local got, at
	Sim.task.spawn(function() got = S.service.prepare(S.uid.ann, vec(0, -3000, 0), 320, 20) at = Sim.now end)
	W.run(6)
	check("waking: waits until the place is there", got == true and at >= 4 and at < 5.2, ("%.1f s"):format(at or -1))
	W.run(5) check("waking: the extra focus is let go", (W.foci or 0) == 0, tostring(W.foci))
end
print(if failed == 0 then "ALL PASSED" else failed .. " WRONG")
