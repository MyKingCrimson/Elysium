-- The six boulder crabs on the creature base, offline: run.py.
local BD, SITE, WAYS, INFO, BRIG = require({ __mod = "BoulderData" }), require({ __mod = "BoulderSites" }), require({ __mod = "BoulderWay" }), require({ __mod = "BoulderClips" }).Info, require({ __mod = "BoulderRig" })
require({ __mod = "BoulderTracks" })
local wake = ss:FindFirstChild("WakeBoulder")

local function find(kind) for _, m in folder.kids do if m:GetAttribute("Kind") == kind then return m end end return nil end
local function of(tag) local n = 0 for _, m in workspace.kids do if m.Name == tag then n += 1 end end return n end

-- where the foot of a leg is drawn: the root as the server has it, the weld, the bones
local function tipOf(model, who, leg)
	local skin = model:FindFirstChild("Boulder" .. who)
	local mesh = skin:FindFirstChild("Limbs")
	local cf, before = model:FindFirstChild("HumanoidRootPart").CFrame * mesh:FindFirstChild("ToRoot").C0, Vector3.zero
	for _, name in { "Body", leg .. "_1", leg .. "_2", leg .. "_3" } do
		local pivot = BRIG[who].Body[name].pivot
		cf = cf * CFrame.new(pivot - before) * mesh:FindFirstChild(name).Transform
		before = pivot
	end
	return cf * (BRIG[who].Feet[leg] - before)
end
local function frame() run(1 / 60) services.RunService.PreAnimation:Fire(1 / 60) end

-- One wakes at its site and walks all the way into the sea, somebody walking along beside it
function PARTS.life()
	local site = string.split(ARGS[1], ":")[2]
	for _ = 1, 30 do frame() end
	local place = SITE.Places[site]
	local who, k = SITE.Who[place.kind], find(place.kind)
	assert(k and k:GetAttribute("Mode") == "asleep", "it sleeps there") assert(SERVICE.count() == 6 and of("BoulderHusk") == 6 and of("BoulderSolid") == 6, "all six lie there")
	local info, way, root = INFO[who], WAYS.of(site), k:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	local function look() local at = root.Position cam.CFrame = CFrame.lookAt(at + Vector3.new(60, 40, 120), at) end
	look() for _ = 1, 60 do frame() end
	local limbs = k:FindFirstChild(place.kind):FindFirstChild("Limbs") assert(limbs.Transparency == 1, "asleep nothing of its legs shows")
	assert(wake:Invoke(site) == site) assert(wake:Invoke(site) == nil, "only once")
	local hung = 0
	local slide, off, jump, stretched, n, worstAt, last, was, stood = 0, 0, 0, 0, 0, "", {}, {}, {}
	local t0, set = T, nil
	while k.Parent and T - t0 < 1200 do
		look() frame()
		if not k.Parent then break end
		if k:GetAttribute("Mode") == "waking" and T - t0 > 1 then assert(limbs.Transparency == 0, "its legs show") end
		if k:GetAttribute("Mode") == "walking" then
			set = set or T
			local since = T - k:GetAttribute("At") - BD.Life.Set
			local gone = way:gone(since)
			for leg, f in info.feet do
				local tip = tipOf(k, who, leg)
				local at = f + gone / info.stride
				if last[leg] then jump = math.max(jump, (tip - last[leg]).Magnitude) end
				last[leg] = tip
				if since > 0 and at % 1 > info.swing then
					local turn = math.floor(at)
					if was[leg] ~= turn then was[leg], stood[leg] = turn, tip end
					local s = (tip - stood[leg]).Magnitude
					if gone < place.sea then
						if s > slide then slide, worstAt = s, string.format("%s at %d studs", leg, gone) end
						n += 1 if s > 1 then stretched += 1 end
						local gap = math.abs(tip.Y + 0.5 - LAND(tip.X, tip.Z)) off = math.max(off, gap) if gap > 3 then hung += 1 end
					end
				end
			end
		end
	end
	assert(not k.Parent, "it is gone") assert(SERVICE.count() == 5) assert(of("BoulderHusk") == 6 and of("BoulderSolid") == 5, "its stone lies there, its rock does not")
	print(string.format("%s (%s): %.0f s from waking to gone; a standing foot slides %.2f studs at most (%s), more than one stud in %.2f%% of the pictures; off the ground at most %.2f, more than 3 in %.2f%%; biggest step of a foot in one picture %.2f; puffs %d, rays %d", who, site, T - t0, slide, worstAt, 100 * stretched / n, off, 100 * hung / n, jump, PUFFS, RAYS))
	-- its prints are there for whoever comes later
	cam.CFrame = CFrame.lookAt(way:at(way.sea * 0.5).Position + Vector3.new(0, 20, 0), way:at(way.sea * 0.5 + 50).Position) for _ = 1, 40 do frame() end
	local prints = of("BoulderPrint") print("prints round the camera: " .. prints) assert(prints > 8)
	cam.CFrame = CFrame.new(0, 5000, 0) for _ = 1, 40 do frame() end assert(of("BoulderPrint") == 0)
	assert(stretched / n < 0.04, "feet slide") assert(jump < 6, "a foot jumps")
end

-- One from the F2 menu, on flat ground: sleeps, wakes, walks off, is gone with all it left; and beside a sleeper it wakes that one
function PARTS.menu()
	WHERE = {} frame()
	for _, kind in BD.Order do
		local k = assert(spawnHook:Invoke(kind, Vector3.new(3000, 3, 3000)), kind)
		workspace.CurrentCamera.CFrame = CFrame.new(3000, 60, 3200)
		for _ = 1, 60 do frame() end assert(k:GetAttribute("Mode") == "asleep")
		for _ = 1, 60 * 60 * 2 do frame() if not k.Parent then break end end
		assert(not k.Parent, kind .. " goes") assert(of("BoulderHusk") == 6 and of("BoulderSolid") == 6, "nothing of it stays")
	end
	local at = SITE.Places.Hearthholm.way[1] local n = SERVICE.count()
	spawnHook:Invoke("BoulderYoung", Vector3.new(at[1] + 60, at[2], at[3])) for _ = 1, 60 do frame() end
	assert(SERVICE.count() == n and find("BoulderYoung"):GetAttribute("Mode") == "waking", "the sleeper wakes instead")
	-- cleared away: sleepers come back
	SERVICE.clear() for _ = 1, 60 * (BD.Life.Again + 4) do frame() end
	assert(SERVICE.count() == 5, "five sleep again: " .. SERVICE.count())
	SERVICE.clear()
end

-- what a picture costs on this machine: six asleep; one that walks
function PARTS.cost()
	for _ = 1, 30 do frame() end
	local k = find("BoulderForest") local root = k:FindFirstChild("HumanoidRootPart")
	local function measure() local c = CLOCK() for _ = 1, 600 do T += 1 / 60 services.RunService.PreAnimation:Fire(1 / 60) end return (CLOCK() - c) / 600 * 1000 end
	workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 30, 150), root.Position)
	print(string.format("asleep: %.4f ms a picture", measure()))
	wake:Invoke("OldWarWood") for _ = 1, 60 * 45 do frame() end
	workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 30, 150), root.Position) assert(mode(k) == "walking")
	print(string.format("one walking close by: %.3f ms a picture", measure()))
	SERVICE.clear()
end

-- The poses the game plays, for check.py
function PARTS.look()
	local out = {}
	for who, info in INFO do
		local books = require({ __mod = "BoulderClips" }).of(who)
		for id, frames in info.frames do
			for _, u in { 0, 0.13, 0.31, 0.5, 0.77, 1 } do
				local pose, f = {}, math.floor(frames * u)
				books[if id == "Break" then "husk" else "body"]:sample(id, f, pose)
				for name, cf in pose do local x, y, z = cf:VectorToWorldSpace(Vector3.new(1, 0, 0)), cf:VectorToWorldSpace(Vector3.new(0, 1, 0)), cf:VectorToWorldSpace(Vector3.new(0, 0, 1)) table.insert(out, string.format("P %s %s %d %s %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f", who, id, f, name, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)) end
			end
		end
	end
	print(table.concat(out, "\n"))
	SERVICE.clear()
end

-- Where every bone is, in the world, at some moments of a crab's life at its site (seconds after it wakes; negative: asleep), for pictures: run.py LUAU MAPDIR shots:<Site>:-1:30
function PARTS.shots()
	local args, out = string.split(ARGS[1], ":"), {}
	for _ = 1, 30 do frame() end
	local kind = SITE.Places[args[2]].kind
	local k, who = find(kind), SITE.Who[kind]
	local rig = BRIG[who]
	local t0, seen = nil, ""
	local DUST, thrown = require({ __mod = "BoulderDust" }), {}
	for _, what in { "shed", "puff" } do -- what flies at that moment, too: D moment kind x y z age strength size
		local real = DUST[what]
		DUST[what] = function(at, strength, size) table.insert(thrown, { what, at, T, strength, if what == "shed" then size else 1 }) real(at, strength, size) end
	end
	local function write(at)
		local root = k:FindFirstChild("HumanoidRootPart")
		workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + Vector3.new(60, 40, 120), root.Position)
		for _ = 1, if seen == mode(k) and seen == "idle" then 1 else 90 do frame() end
		seen = mode(k)
		for _, d in thrown do if T - d[3] < 2.2 then table.insert(out, string.format("D %s %s %.2f %.2f %.2f %.3f %.2f %.2f", at, d[1], d[2].X, d[2].Y, d[2].Z, T - d[3], d[4], d[5])) end end
		local mesh = k:FindFirstChild(kind):FindFirstChild(if at < 0 then "Rock" else "Limbs") -- hidden meshes are not posed
		local base = root.CFrame * mesh:FindFirstChild("ToRoot").C0
		local function put(set, bones, from, transform)
			local world: any = {}
			local function of_(name)
				if world[name] then return world[name] end
				local b = bones[name]
				local up, before = from, Vector3.zero
				if b.parent and bones[b.parent] then up, before = of_(b.parent), bones[b.parent].pivot end
				world[name] = up * CFrame.new(b.pivot - before) * transform(name)
				return world[name]
			end
			for name, b in bones do
				local cf = of_(name) * CFrame.new(-b.pivot)
				local x, y, z = cf:VectorToWorldSpace(Vector3.new(1, 0, 0)), cf:VectorToWorldSpace(Vector3.new(0, 1, 0)), cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
				table.insert(out, string.format("S %s %s %s %.3f %.3f %.3f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f", at, set, name, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z))
			end
		end
		put("body", rig.Body, base, function(name) return mesh:FindFirstChild(name).Transform end)
		for _, m in workspace.kids do
			if m.Name == "BoulderHusk" and m:GetAttribute("Who") == who then
				local piece = m:FindFirstChild("Near")
				put("husk", rig.Husk, m:GetAttribute("Lies"), function(name) return piece:FindFirstChild(name).Transform end)
			end
		end
		-- the unseen hitboxes of this moment
		local HITS, way, info = require({ __mod = "BoulderHits" }), WAYS.of(args[2]), INFO[who]
		local function box(p, q, radius) table.insert(out, string.format("B %s %.2f %.2f %.2f %.2f %.2f %.2f %.2f", at, p.X, p.Y, p.Z, q.X, q.Y, q.Z, radius)) end
		if mode(k) == "waking" then for _, l in HITS.lines(who, T - k:GetAttribute("At")) do box(way:lies() * l.a, way:lies() * l.b, l.radius) end
		elseif mode(k) == "walking" then
			local gone = way:gone(T - k:GetAttribute("At") - BD.Life.Set)
			for leg in info.feet do
				local p, q, radius = HITS.foot(who, leg, way:at(gone), way, gone, function(x) return Vector3.new(x.X, LAND(x.X, x.Z), x.Z) end)
				if p and q then box(p, q, radius) end
			end
		end
		for _, m in workspace.kids do
			if m.Name == "BoulderPrint" then table.insert(out, string.format("F %s %.2f %.2f %.2f", at, m.CFrame.Position.X, m.CFrame.Position.Y, m.CFrame.Position.Z)) end
		end
	end
	local due = {}
	for i = 3, #args do table.insert(due, tonumber(args[i])) end
	for _, at in due do
		if at >= 0 and not t0 then wake:Invoke(args[2]) t0 = T end
		while t0 and T - t0 < at do frame() if (T * 60) % 30 < 1 then local r = k:FindFirstChild("HumanoidRootPart") workspace.CurrentCamera.CFrame = CFrame.lookAt(r.Position + Vector3.new(60, 40, 120), r.Position) end end
		write(at)
	end
	print(table.concat(out, "\n"))
	SERVICE.clear()
end

-- The unseen hitboxes: they lie where claw and foot are drawn; whoever stands in one is hurt once by that blow, whoever stands clear or dodges is not.
function PARTS.hits()
	local KIN = require({ __mod = "Kinematics" })
	local HITS, REACH = require({ __mod = "BoulderHits" }), require({ __mod = "BoulderReach" })
	local site = string.split(ARGS[1], ":")[2]
	for _ = 1, 30 do frame() end
	local place = SITE.Places[site]
	local who, k = SITE.Who[place.kind], find(place.kind)
	local info, way, root = INFO[who], WAYS.of(site), k:FindFirstChild("HumanoidRootPart")
	local lies, skin = way:lies(), k:FindFirstChild(place.kind)
	local function look() workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + Vector3.new(60, 40, 120), root.Position) end
	local function wristOf(side)
		local mesh = skin:FindFirstChild("Limbs")
		local cf, before = root.CFrame * mesh:FindFirstChild("ToRoot").C0, Vector3.zero
		local chain, name = {}, "Claw" .. side
		while name do table.insert(chain, 1, name) name = BRIG[who].Body[name].parent end
		for _, n in chain do local pivot = BRIG[who].Body[n].pivot cf = cf * CFrame.new(pivot - before) * mesh:FindFirstChild(n).Transform before = pivot end
		return cf.Position
	end
	-- people: one in the first claw's way, one a little out of everything's reach, one in the first big stone's way, one who dodges there
	local first, slab = nil, nil
	for i, blow in REACH[who].Wake do
		local n = #blow
		for r = 1, n do
			local at = Vector3.new((blow[r][1] + blow[r][4]) / 2, (blow[r][2] + blow[r][5]) / 2, (blow[r][3] + blow[r][6]) / 2)
			if math.abs(at.Y - 3) < blow.radius then
				if not first and string.sub(blow.by, 1, 4) == "Claw" then first = at elseif not slab and blow.by == "Slab" then slab = at end
			end
		end
	end
	local far = BD.Kinds[place.kind].wide
	local function stand(at) local pl, char, r, hum = player(0, 0) r.CFrame = CFrame.new(at) return { char = char, root = r, hum = hum, at = at, hurt = {}, was = hum.Health } end
	local function on(at) local w = lies * at return Vector3.new(w.X, LAND(w.X, w.Z) + 3, w.Z) end
	local folk = { claw = stand(on(first or Vector3.new(0, 0, -far * 0.5))), slab = stand(on(slab or Vector3.new(0, 0, far * 0.4))), clear = stand(on(Vector3.new(0, 0, far * 1.35))) }
	local function watch() for name, p in folk do p.root.CFrame = CFrame.new(p.at) if p.hum.Health < p.was then table.insert(p.hurt, { T, p.was - p.hum.Health }) p.hum.Health = 1e4 end p.hum.MaxHealth = 1e4 p.hum.Health = 1e4 p.was = 1e4 end end
	watch() for _, p in folk do p.hurt = {} end
	wake:Invoke(site)
	local t0, off, n = T, 0, 0
	while mode(k) ~= "walking" do
		look() frame() watch()
		if mode(k) == "waking" then
			for _, l in HITS.lines(who, T - t0) do
				if string.sub(l.by, 1, 4) == "Claw" then off = math.max(off, (lies * l.a - wristOf(string.sub(l.by, 5, 5))).Magnitude) n += 1 end
			end
		end
	end
	local function told(p) local s = "" for _, h in p.hurt do s ..= string.format(" %.1f s: %d", h[1] - t0, h[2]) end return if s == "" then " nothing" else s end
	print(string.format("%s waking: claw boxes at most %.2f studs off the drawn claw (%d pictures); in the claw's way:%s; by the bursting rock:%s; a step out of reach:%s", who, off, n, told(folk.claw), told(folk.slab), told(folk.clear)))
	assert(#folk.clear.hurt == 0, "clear") assert(#folk.claw.hurt > 0 or #folk.slab.hurt > 0) assert(off < 1.5, "claw box off")
	-- a server that is held up, four beats a second: the claw that passes in a tenth of a second still meets him once
	local slow = 0
	local held = { own = { at = lies }, kind = place.kind, model = k, root = root }
	folk.claw.root.CFrame = CFrame.new(folk.claw.at)
	for beat = 0, 40 do HITS.beat({ around = function() return { folk.claw.char } end, combat = function() slow += 1 end }, held, nil, beat * 0.25) end
	print(string.format("%s held-up server: %d blows on him in the claw's way", who, slow)) assert(slow > 0, "slow server")
	-- on the road: each foot's box against the drawn foot; one stands under a foot's third step, one beside it, one dodges
	local leg for name in info.feet do if not leg or name < leg then leg = name end end
	local spot = way:foot(info, leg, 3) spot = Vector3.new(spot.X, LAND(spot.X, spot.Z) + 3, spot.Z)
	local radius = REACH[who].Walk[leg].radius
	local settle = function(at) local y = LAND(at.X, at.Z) return if math.abs(y - at.Y) < 16 then Vector3.new(at.X, y, at.Z) else at end
	-- the place nearest to it that no box passes
	local lines = {}
	for gone = 0, 10 * info.stride, info.stride / 250 do
		for name in info.feet do
			local p, q = HITS.foot(who, name, way:at(gone), way, gone, settle)
			if q and (q - spot).Magnitude < 40 then table.insert(lines, { p, q }) end
		end
	end
	local beside, away = nil, radius + 2
	while not beside do
		for a = 0, 35 do
			local at, free = spot + CFrame.Angles(0, a / 36 * 2 * math.pi, 0) * Vector3.new(away, 0, 0), true
			for _, l in lines do if KIN.segDist(l[1], l[2], at - Vector3.new(0, 2.7, 0), at + Vector3.new(0, 2.2, 0)) < radius + 1.35 + 0.4 then free = false break end end
			if free then beside = at break end
		end
		away += 0.5
	end
	folk = { under = stand(spot), beside = stand(beside), dodges = stand(spot) }
	watch() for _, p in folk do p.hurt = {} end
	local worst, m, sum = 0, 0, 0
	local s0 = T
	while T - s0 < BD.Life.Set + 3 + 7 * info.stride / info.speed and k.Parent do
		if #folk.under.hurt == 0 then combat("set", folk.dodges.char, { iStart = T, iEnd = T + 0.03 }) end -- it dodges until the blow has landed on the other
		look() frame() watch()
		local since = T - k:GetAttribute("At") - BD.Life.Set
		if since > 0 then
			local gone = way:gone(since)
			for name in info.feet do
				local p, q = HITS.foot(who, name, way:at(gone), way, gone, settle)
				if q then local d = (q - tipOf(k, who, name)).Magnitude worst = math.max(worst, d) sum += d m += 1 end
			end
		end
	end
	t0 = s0
	print(string.format("%s walking: foot boxes %.2f studs off the drawn foot at most, %.2f in the middle (%d); under the foot:%s; %.1f studs beside it:%s", who, worst, sum / m, m, told(folk.under), away - 0.5, told(folk.beside)))
	assert(#folk.under.hurt > 0, "the foot hurts") assert(#folk.beside.hurt == 0, "beside it")
	assert(#folk.dodges.hurt == #folk.under.hurt - 1, "the dodged blow is spent, the next is not")
	local c = CLOCK() for _ = 1, 600 do HITS.beat({ around = function() return { folk.under.char, folk.beside.char } end, combat = function() end }, { own = { at = lies }, kind = place.kind, model = k, root = root }, nil, 7) end
	print(string.format("cost: %.4f ms a beat, waking, two people near", (CLOCK() - c) / 600 * 1000))
	SERVICE.clear()
end

-- alive:<Site>: while it stands and walks nothing is still, nothing jumps, its feet and claws stay where the clip has them
function PARTS.alive()
	local site = string.split(ARGS[1], ":")[2]
	for _ = 1, 30 do frame() end
	local kind = SITE.Places[site].kind
	local who, k = SITE.Who[kind], find(kind)
	local rig, info = BRIG[who].Body, INFO[who]
	local LIVING, CLAWS = require({ __mod = "BoulderLiving" }), require({ __mod = "BoulderData" }).Look.Claws
	local living = LIVING.new(rig, info, #kind * 7 + string.byte(kind, 8)) -- as BoulderPoses makes it
	local function BoulderGround(at) return (require({ __mod = "BoulderDust" }).ground(at)) or at.Y end
	local root, mesh = k:FindFirstChild("HumanoidRootPart"), k:FindFirstChild(kind):FindFirstChild("Limbs")
	local function look() workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + Vector3.new(60, 40, 120), root.Position) end
	look()
	local sum: any = {}
	local function run(name, seconds)
		local was, rate, low, high, still, n, pull, worst, stood, slide, at = nil, {}, {}, {}, {}, 0, 0, "", {}, 0, 0
		local t0, down, slid, up = T, {}, 0, 0
		local feels: any = {}
		local slip, rested, lowest, edges = '', 0, 1e9, { 1e9, -1e9 }
		while T - t0 < seconds and mode(k) == name do
			look() frame()
			local base = root.CFrame * mesh:FindFirstChild("ToRoot").C0
			local world: any = {}
			local function of_(b)
				if not world[b] then
					local part = rig[b]
					world[b] = (if part.parent then of_(part.parent) else base) * CFrame.new(part.pivot - (if part.parent then rig[part.parent].pivot else Vector3.zero)) * mesh:FindFirstChild(b).Transform
				end
				return world[b]
			end
			for b in rig do of_(b) end
			n += 1
			if was then
				for b, cf in world do
					if b == "Core" then continue end
					local _, a = was[b].Rotation:ToObjectSpace(cf.Rotation):ToAxisAngle()
					local v = (cf.Position - was[b].Position) * 60
					if math.abs(a) * 60 < 0.0015 and v.Magnitude < 0.05 then still[b] = (still[b] or 0) + 1 end
					if rate[b] and (b == "Body" or string.sub(b, -2) == "_3") then
						local p = (v - rate[b]).Magnitude * 60
						if p > pull then pull, worst, at = p, b, T - t0 end
					end
					rate[b] = v
				end
			end
			if name == "idle" and T - t0 > 2.2 then
				for leg in info.feet do
					local tip = tipOf(k, who, leg)
					down[leg] = down[leg] or tip
					local off = tip - down[leg]
					LIVING.foot(living, workspace:GetServerTimeNow() - k:GetAttribute("At"), feels)
					if feels.leg == leg and (feels.high > 0 or feels.by.Magnitude > 0) then up = math.max(up, off.Y) continue end
					if off.Y < 0.2 * living.size then slid = math.max(slid, off.Magnitude) else up = math.max(up, off.Y) end
				end
			end
			for _, side in { "L", "R" } do -- a claw that is down stays where it is
				local hand, arm: any = {}, "Claw" .. side
				LIVING.claw(living, k:GetAttribute("At") and workspace:GetServerTimeNow() - k:GetAttribute("At") or T - t0, side, hand)
				local tip = world[arm] * (CLAWS[who][side] - rig[arm].pivot)
				if name ~= mode(k) then continue end
				if name == "idle" and T - t0 > 2.2 and hand.press > 0.999 and math.abs(tip.Y - BoulderGround(tip)) < 1 then
					if not stood[side] or stood[side].key ~= hand.key then stood[side] = { at = tip, key = hand.key } rested += 1 end
					if (tip - stood[side].at).Magnitude > slide then slide, slip = (tip - stood[side].at).Magnitude, string.format('%s %.1f s key %d over %.1f', side, T - t0, hand.key, tip.Y - BoulderGround(tip)) end
				elseif name == "idle" then lowest = math.min(lowest, tip.Y - BoulderGround(tip)) end
			end
			local edge = (world.Body * Vector3.new(40 * living.size, 0, 0)).Y - (root.CFrame * mesh:FindFirstChild("ToRoot").C0 * CFrame.new(rig.Body.pivot) * Vector3.new(40 * living.size, 0, 0)).Y
			edges[1], edges[2] = math.min(edges[1], edge), math.max(edges[2], edge)
			local body = world.Body.Position
			for _, a in { "X", "Y", "Z" } do low[a], high[a] = math.min(low[a] or 1e9, (body :: any)[a]), math.max(high[a] or -1e9, (body :: any)[a]) end
			was = world
		end
		local most, which = 0, ""
		for b, c in still do if c / n > most then most, which = c / n, b end end
		print(string.format("%s %s %.1f s: body goes %.1f / %.1f / %.1f studs (x, y, z), its stillest part (%s) is still %.0f%% of the time, hardest pull %.0f studs/s2 (%s at %.1f s), a claw is put down %d times and slides %.2f studs (%s), in the air it is %.1f over the ground at least, one side of the shell goes %.1f down and %.1f up, standing feet slide %.2f, a foot is lifted %.1f", who, name, T - t0, high.X - low.X, high.Y - low.Y, high.Z - low.Z, which, most * 100, pull, worst, at, rested, slide, slip, lowest, edges[1], edges[2], slid, up))
		assert(slide < 0.3, "a claw slides")
		assert(slid < 0.6, "feet slide")
		sum[name] = { still = most, pull = pull }
	end
	wake:Invoke(site)
	while mode(k) ~= "idle" do look() frame() end
	run("idle", 90) run("walking", 25)
	SERVICE.clear()
	assert(sum.walking.still < 0.25, "something stands still")
end
