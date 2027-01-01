-- The kobolds' home offline: home.py. Uses what creatures/test.luau sets up (player, go, where, spawnHook). The gallery lies flat at height 0 here; there are no walls,
-- so the test measures how far from the middle of the way each of them gets.
local DEN, HOME = require({ __mod = "KoboldDen" }), require({ __mod = "KoboldHome" })
local CFG = DEN.CFG
for _, p in CFG.Way do p[2] = -250 end
local WAY = DEN.way(CFG.Way)
local origin = MINE.origin -- a quarter turn, as in the world
local widest, lowest, highest = 0, 99, 0
local function someone()
	local pl, char, root, hum = player(0, 0)
	pl.attrs, pl.sig, pl.CharacterAdded = {}, {}, signal()
	for _, n in { "GetAttribute", "SetAttribute", "GetAttributeChangedSignal" } do pl[n] = function(_, ...) return I[n](pl, ...) end end
	services.Players.PlayerAdded:Fire(pl)
	return pl, char, root, hum
end
local function put(root, s, side, speed)
	local at = origin:PointToWorldSpace(WAY:at(s, side or 0)) + Vector3.new(0, 3, 0)
	root.CFrame = CFrame.lookAt(at, at + origin:VectorToWorldSpace(WAY:turn(s)))
	root.AssemblyLinearVelocity = Vector3.new(speed or 0, 0, 0)
end
local function people() return folder:GetChildren() end
local function spot(k) return WAY:of(origin:PointToObjectSpace(k:FindFirstChild("HumanoidRootPart").Position)) end
local strikes = 0
local where_ = ""
local function look()
	local busy = 0
	for _, k in people() do
		if k:FindFirstChild("Humanoid").Health <= 0 then continue end
		local s, off = spot(k)
		if off > widest and off > 3.5 then where_ = string.format("%.1f at %.0f %s %s", off, s, mode(k), k:GetAttribute("Kind")) end
		widest, lowest, highest = math.max(widest, off), math.min(lowest, s), math.max(highest, s)
		if mode(k) == "strike" then busy += 1 end
	end
	strikes += busy
	return busy
end
local function report(what) print(string.format("%s: farthest from the middle %.1f, between %.0f and %.0f", what, widest, lowest, highest) .. " " .. where_) where_ = "" widest, lowest, highest = 0, 99, 0 end

function PARTS.kobold_home()
	clear()
	local _, _, foe, hum
	local pl
	pl, _, foe, hum = someone()
	local char = pl.Character
	put(foe, 0)
	assert(#people() == 0, "nobody while nobody is there")
	foe.CFrame = CFrame.new(5000, 3, 5000)
	pl:SetAttribute("InCave", "CoalCave")
	assert(#people() == 8, "eight live there: " .. #people())
	-- among themselves, somebody close by who is not with them: they think as often as when they are seen
	put(foe, 44) foe.CFrame += Vector3.new(0, 30, 0)
	local apart, alone, n = {}, 0, 0
	local open, does = 0, {}
	go(150, function()
		look()
		local low, high = { -4.9, -4.9, -4.9 }, { 4.9, 4.9, 4.9 } -- how wide the way stays past each company
		for _, k in people() do
			does[mode(k)] = (does[mode(k)] or 0) + 1
			local at = origin:PointToObjectSpace(k:FindFirstChild("HumanoidRootPart").Position)
			local s = WAY:of(at)
			local d, t = at - WAY:at(s), WAY:turn(s)
			local side = d.X * t.Z - d.Z * t.X
			local i = if s < 40 then 1 elseif s < 53 then 2 else 3
			if side > 0 then high[i] = math.min(high[i], side - 0.6) else low[i] = math.max(low[i], side + 0.6) end
		end
		for i = 1, 3 do open += (high[i] - low[i]) / 3 end
		local list = people()
		for a, b in { { 1, 2 }, { 3, 4 } } do apart[a] = (apart[a] or 0) + math.abs(spot(list[b[1]]) - spot(list[b[2]])) end
		for i = 6, 8 do apart[i] = (apart[i] or 0) + math.abs(spot(list[i]) - spot(list[5])) end
		for i, k in list do
			local least = 99
			for j, o in list do if i ~= j then least = math.min(least, math.abs(spot(k) - spot(o))) end end
			if least > 6 then alone += 1 end
		end
		n += 1
	end)
	print(string.format("the way past them is %.1f studs wide; tugging %.0f%%, showing %.0f%% of the time", open / n, (does.tug or 0) / n / 2 * 100, (does.show or 0) / n * 100))
	for _, one in { "tug", "show", "dig", "light", "doze", "sneak", "copy", "write", "sort", "roll" } do assert(does[one], "nobody comes to " .. one) end
	do -- who leads in each company, and what each of them is seen at
		local who = {}
		for _, k in people() do table.insert(who, string.sub(k.Name, 1, 14)) end
		print("they are", table.concat(who, " "))
		for m, c in does do io_line = string.format("%s %s %.0f%%", io_line or "", m, c / n * 100) end
		print("at any time:", io_line)
	end assert(open / n > 5, "two can pass")
	print(string.format("on average %.1f and %.1f studs between the two of a pair, %.1f, %.1f, %.1f from the Elder; alone %.1f%% of the time", apart[1] / n, apart[2] / n, apart[6] / n, apart[7] / n, apart[8] / n, alone / n / 8 * 100))
	assert(apart[1] / n < 4 and apart[2] / n < 4 and alone / n / 8 < 0.05, "never alone")
	report("150 s among themselves")
	assert(strikes == 0)
	-- somebody comes down the stair, slowly
	for s = 0, 20, 0.05 do put(foe, s, 0, 8) go(1 / 60, look) end
	local near = 99
	for _, k in people() do near = math.min(near, math.abs(spot(k) - 20)) end
	print(string.format("walked in to 20: the nearest is %.1f away", near))
	assert(near > 5, "they keep away from who walks")
	report("somebody walks in")
	-- and stands still: they come and look
	put(foe, 20)
	local closest = 99
	go(45, function() look() for _, k in people() do closest = math.min(closest, math.abs(spot(k) - 20)) end end)
	print(string.format("stands still: the nearest comes to %.1f", closest))
	assert(closest < 14 and closest > 6, "curious, and careful")
	assert(strikes == 0 and hum.Health == 100, "they do nothing to who does nothing")
	report("somebody stands still")
	-- to the lift, right through them
	for s = 20, 84, 0.14 do put(foe, s, 0.8, 8.4) go(1 / 60, look) end
	assert(strikes == 0, "who walks through is left alone")
	go(5, look)
	report("walks through to the lift")
	-- what they learned, and a lesson
	HOME.learn()
	put(foe, 20)
	local taught = false
	go(40, function() look() taught = taught or HOME.state().lesson end)
	assert(taught and #people() == 9, "a ninth: " .. #people())
	report("a lesson")
	local young = people()[9]
	assert(young:GetAttribute("Kind") == "KoboldYoungSmall") go(2, look) assert(math.abs(young:FindFirstChild("HumanoidRootPart").Position.Y - 0.79) < 0.2, "it stands: " .. young:FindFirstChild("HumanoidRootPart").Position.Y)
	CFG.Know.Need = 99 -- no more lessons while the rest is counted
	-- hands in their heap
	put(foe, CFG.Nest.s, -2)
	go(CFG.Shy.Touch[2] - 0.7, look) assert(not HOME.state().angry) go(1.2, look) assert(HOME.state().angry, "robbed")
	local most, wounds = 0, 0
	local sides = 0
	go(12, function()
		local front, back = false, false
		for _, k in people() do local at = spot(k) - CFG.Nest.s if math.abs(at) < 6 then if at > 0 then front = true else back = true end end end
		if front and back then sides += 1 end
		most = math.max(most, look()) if hum.Health < 100 then wounds += 1 hum.Health = 100 end end)
	print(string.format("on both sides %.0f%% of the time", sides / 7.2))
	print(string.format("robbed: at most %d strike at once, %d wounds in 12 s", most, wounds))
	assert(wounds >= 2, "they mean it") assert(most <= CFG.Anger.AtOnce + 2)
	report("a fight")
	-- runs off down the stair: they let go
	for s = 44, 0, -0.27 do put(foe, s, 0, 16) go(1 / 60, look) hum.Health = 100 end
	for _, k in people() do local h = k:FindFirstChild("Humanoid") assert(h.Health == h.MaxHealth, "they wounded one of their own") end
	foe.CFrame += Vector3.new(0, 30, 0)
	go(6, look) assert(not HOME.state().angry, "over") go(3, look)
	report("they let go")
	assert(widest < 5)
	-- a blow
	put(foe, 30) go(8, look) strikes = 0
	local k = people()[3] put(foe, spot(k) - 6) k:FindFirstChild("Humanoid").Health -= 20
	go(0.4) assert(HOME.state().angry, "struck")
	hum.Health = 100 go(10, function() look() hum.Health = 100 end) assert(strikes > 0)
	-- one falls, and it stays fewer
	k:FindFirstChild("Humanoid").Health = 0 go(DATA.Service.Remains + 5, function() hum.Health = 100 end)
	assert(#HOME.state().people == 8, "one fewer: " .. table.concat(HOME.state().people, " ") .. HOME.state().know)
	-- nobody there: put away, remembered
	foe.CFrame = CFrame.new(5000, 3, 5000)
	pl:SetAttribute("InCave", nil) go(CFG.Linger + 1)
	assert(SERVICE.count() == 0 and #HOME.state().people == 8, "put away and remembered: " .. #HOME.state().people)
	HOME.empty() pl:SetAttribute("InCave", "CoalCave")
	assert(#people() == 1 and people()[1]:GetAttribute("Kind") == "KoboldYoungSmall", "the piece that was left")
	HOME.reset() assert(#people() == 8)
	-- hands on what they have: each comes to its grip, whoever it is
	local POSES, RIG = require({ __mod = "KoboldPoses" }), require({ __mod = "KoboldRig" })
	local thing = { Parent = true, attrs = { Whole = Vector3.new(2.4, 0.8, 0.8) } }
	function thing:GetAttribute(n) return self.attrs[n] end
	thing.Size = Vector3.new(2.4, 0.8, 0.8)
	function thing:IsA(n) return n == "BasePart" end
	local find = workspace.FindFirstChild
	workspace.FindFirstChild = function(w, n, ...) if n == "KoboldCorner" then return { FindFirstChild = function() return thing end } end return find(w, n, ...) end
	-- the Elder where it stands, turned as it stands, seen from there
	local E, C = CFG.Bands.Hearth.Scenes[1][1], CFG.Corner
	local from, to = WAY:at(E.at[1], E.at[2]), WAY:at(E.to[1], E.to[2])
	local stands = CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z))
	local function seen(one) return stands:ToObjectSpace(CFrame.new(WAY:at(one.s, one.side) + Vector3.new(0, one.up, 0))) end
	local ELDER, lies, high = Vector3.zero, seen(C.Find), seen(C.Held)
	for what, grip in { tug = { Vector3.new(0, 0, 2.02), Vector3.new(0, 0.15, 0), 0.93, 0.13 }, show = { ELDER, lies.Position, 0, 0.14 } } do
		for _, kind in { "KoboldClawSmall", "KoboldHornSmall", "KoboldScaleSmall", "KoboldTailSmall", "KoboldElderSmall", "KoboldYoungSmall" } do
			if (what == "show") ~= (kind == "KoboldElderSmall") then continue end
			local looks, size = POSES.of(kind), DATA.Kinds[kind].size
			local root = { CFrame = CFrame.new(grip[1]) }
			local model = { GetAttribute = function(_, n) return if n == "Mode" then what else 0 end }
			local body = { own = {}, state = looks.new(3), model = model, hum = { Health = 9 }, root = root, lift = 0 }
			thing.attrs.Rest = CFrame.new(grip[2])
			thing.attrs.Held = if what == "show" then high else nil
			local most, sum, c = 0, 0, 0
			for i = 1, 900 do
				local pose = looks.update(body, 1 / 60, i / 60)
				if i < 150 then continue end
				local cf, before, at = CFrame.identity, Vector3.zero, {}
				for _, name in { "Hips", "Waist", "Chest" } do cf = cf * CFrame.new(looks.Parts[name].pivot - before) * (pose[name] or CFrame.identity) before = looks.Parts[name].pivot end
				for side, way in { L = -1, R = 1 } do
					local c2, b2 = cf, before
					for _, name in { "Arm" .. side, "Fore" .. side } do c2 = c2 * CFrame.new(looks.Parts[name].pivot - b2) * (pose[name] or CFrame.identity) b2 = looks.Parts[name].pivot end
					local hand = root.CFrame * (c2 * (looks.Parts["Hand" .. side].pivot - b2))
					local want = root.CFrame * (root.CFrame:PointToObjectSpace((thing.CFrame * CFrame.new(0, 0, grip[3] * (if what == "tug" then thing.Size.X / 2.4 else 1))).Position) + Vector3.new(way * grip[4], 0, 0))
					local off = (hand - want).Magnitude
					most, sum, c = math.max(most, off), sum + off, c + 1
				end
			end
			print(string.format("%s %s: its hands are %.2f studs off their grip on average, at most %.2f", what, kind, sum / c, most))
		end
	end
	-- the rest of what they do, each where it stands at home: hands on it as long as they have it, every move whole and in motion
	local TASKS = require({ __mod = "KoboldTasks" })
	local blows = 0
	function I.Emit() blows += 1 end
	for _, one in { { "roll", "Hearth", 2, 3, "Young", "Lump", "Ends" }, { "roll", "Hearth", 2, 4, "Young", "Lump", "Ends" }, { "sort", "Hearth", 2, 2, "Tail", "Stone", "Eye" }, { "sneak", "Carriers", 2, 2, "Scale", "Sack" }, { "doze", "Carriers", 2, 1, "Horn" },
		{ "dig", "Scouts", 1, 1, "Claw" }, { "light", "Scouts", 1, 2, "Tail" }, { "write", "Hearth", 2, 1, "Elder" }, { "copy", "Hearth", 1, 3, "Young" } } do
		local mode, kind = one[1], "Kobold" .. one[5] .. "Small"
		local S = CFG.Bands[one[2]].Scenes[one[3]][one[4]]
		assert(S.does == mode, mode)
		local looks = POSES.of(kind)
		local p, q = WAY:at(S.at[1], S.at[2]), WAY:at(S.to[1], S.to[2])
		local root = { CFrame = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z)) }
		local hold = TASKS.Holds[mode]
		if hold then
			local function spotOf(o) return CFrame.new(WAY:at(o.s, o.side) + Vector3.new(0, o.up or 0, 0)) end
			local rest, high
			if mode == "sneak" then -- it lies between the two, along the line from one to the other
				local other = CFG.Bands.Carriers.Scenes[1][1].at
				local o = WAY:at(other[1], other[2])
				rest = CFrame.lookAt((p + o) / 2 + Vector3.new(0, 0.15, 0), Vector3.new(o.X, p.Y + 0.15, o.Z))
			else rest, high = spotOf(C[one[6]]), spotOf(C[one[7]]) end
			if mode == "roll" then rest, high = CFrame.lookAt(rest.Position, high.Position), CFrame.lookAt(high.Position, high.Position * 2 - rest.Position) end
			thing.attrs.Rest, thing.attrs.Held = rest, high
		end
		local model = { GetAttribute = function(_, n) return if n == "Mode" then mode else 0 end }
		local body = { own = { dist = 20 }, state = looks.new(3), model = model, hum = { Health = 9 }, root = root, lift = 0 }
		local most, sum, c, span, jump, last, lo, hi = 0, 0, 0, 0, 0, nil, {}, {}
		local clock = workspace.GetServerTimeNow
		local now = 0
		workspace.GetServerTimeNow = function() return now end
		for i = 1, 1800 do
			now = i / 60
			local pose = looks.update(body, 1 / 60, now)
			if i < 200 then continue end
			for name, cf in pose do
				assert(cf == cf and cf.Position.Magnitude < 20, mode .. " " .. name)
				if last and last[name] and string.sub(name, 1, 3) ~= "Lid" then jump = math.max(jump, ({ last[name]:ToObjectSpace(cf):ToAxisAngle() })[2]) end
			end
			last = table.clone(pose)
			local function joint(names)
				local cf, before = CFrame.identity, Vector3.zero
				for _, name in names do cf = cf * CFrame.new(looks.Parts[name].pivot - before) * (pose[name] or CFrame.identity) before = looks.Parts[name].pivot end
				return cf, before
			end
			for side, way in { L = -1, R = 1 } do
				local cf, b = joint({ "Hips", "Waist", "Chest", "Arm" .. side, "Fore" .. side })
				local at = cf * (looks.Parts["Hand" .. side].pivot - b)
				local l, h = lo[side] or at, hi[side] or at
				lo[side], hi[side] = Vector3.new(math.min(l.X, at.X), math.min(l.Y, at.Y), math.min(l.Z, at.Z)), Vector3.new(math.max(h.X, at.X), math.max(h.Y, at.Y), math.max(h.Z, at.Z))
				if hold then
					local _, _, near, far = TASKS.held(mode, thing.attrs.Rest, thing.attrs.Held, now, 1)
					local away = if thing.attrs.Rest:PointToObjectSpace(root.CFrame.Position).Z > 0 then 1 else -1
					if (if away > 0 then near else far) > 0.99 then
						local want = root.CFrame:PointToObjectSpace((thing.CFrame * CFrame.new(0, 0, hold.Grip * away)).Position) + Vector3.new(way * hold.Wide, 0, 0)
						local off = (at - want).Magnitude
						most, sum, c = math.max(most, off), sum + off, c + 1
					end
				end
			end
		end
		workspace.GetServerTimeNow = clock
		if mode == "dig" then print("blows on the rock in 30 s:", blows) assert(blows > 16 and blows < 48, "it digs") end
		print(string.format("%s %s: hands go %.2f / %.2f studs; the fastest turn of a joint %.2f rad a picture%s", mode, kind, (hi.L - lo.L).Magnitude, (hi.R - lo.R).Magnitude, jump, if hold then string.format("; off their grip %.2f, at most %.2f, held %.0f%%", sum / math.max(c, 1), most, c / 32) else ""))
	end
	-- STILLS: for pictures, { scene, seconds } each: all eight where they stand, in the mine's own studs: "W picture number kind size bone place turn", and "O picture thing place turn"
	local STILLS = {}
	for _, still in STILLS do
		local function write(what, cf)
			local x, y, z = cf.XVector or cf:VectorToWorldSpace(Vector3.new(1, 0, 0)), cf.YVector or cf:VectorToWorldSpace(Vector3.new(0, 1, 0)), cf.ZVector or cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
			print(string.format("%s %.4f %.4f %.4f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f", what, cf.Position.X, cf.Position.Y, cf.Position.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z))
		end
		local function up(o) return CFrame.new(WAY:at(o.s, o.side) + Vector3.new(0, o.up or 0, 0)) end
		local things, n = {}, 0
		local one, two = up(C.Lump).Position, up(C.Ends).Position
		for name, rh in { KoboldFind = { up(C.Find), up(C.Held) }, KoboldStone = { up(C.Stone), up(C.Eye) }, KoboldLump = { CFrame.lookAt(one, two), CFrame.lookAt(two, two * 2 - one) } } do things[name] = rh end
		do
			local a_, b_ = CFG.Bands.Carriers.Scenes[1][1].at, CFG.Bands.Carriers.Scenes[1][2].at
			local a, b = WAY:at(a_[1], a_[2]), WAY:at(b_[1], b_[2])
			things.KoboldSack = { CFrame.lookAt((a + b) / 2 + Vector3.new(0, 0.43, 0), Vector3.new(a.X, (a.Y + b.Y) / 2 + 0.43, a.Z)) }
		end
		for name, rh in things do
			local o = { Parent = true, CFrame = rh[1], Size = Vector3.new(2.4, 0.8, 0.8) }
			function o:GetAttribute(k) return if k == "Rest" then rh[1] elseif k == "Held" then rh[2] elseif k == "Whole" then Vector3.new(2.4, 0.8, 0.8) else nil end
			function o:IsA(k) return k == "BasePart" end
			things[name] = o
		end
		workspace.FindFirstChild = function(w, k, ...) if k == "KoboldCorner" then return { FindFirstChild = function(_, name) return things[name] end } end return find(w, k, ...) end
		local now, clock = 0, workspace.GetServerTimeNow
		workspace.GetServerTimeNow = function() return now end
		local crew = {}
		for band, whos in { Scouts = { "ClawSmall", "TailSmall" }, Carriers = { "HornSmall", "ScaleSmall" }, Hearth = { "ElderSmall", "TailSmall", "YoungSmall", "YoungTiny" } } do
			for rank, who in whos do
				local S = CFG.Bands[band].Scenes[still[1]][rank]
				local p, q = WAY:at(S.at[1], S.at[2]), WAY:at(S.to[1], S.to[2])
				n += 1
				table.insert(crew, { who = who, n = n, looks = POSES.of("Kobold" .. who), size = DATA.Kinds["Kobold" .. who].size, body = { own = { dist = 20 }, hum = { Health = 9 }, lift = 0, root = { CFrame = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z)) },
					state = POSES.of("Kobold" .. who).new(n * 7 + rank), model = { GetAttribute = function(_, k) return if k == "Mode" then S.does or "roam" else 0 end } } })
			end
		end
		for i = 1, math.floor(still[2] * 60) do
			now = i / 60
			for _, k in crew do k.pose = k.looks.update(k.body, 1 / 60, now) end
		end
		local label = still[1] .. "_" .. still[2]
		for _, k in crew do
			local bones, out = RIG[(string.gsub(string.gsub(k.who, "Small", ""), "Tiny", ""))], {}
			local function of(name)
				if not out[name] then
					local part, own = bones[name], k.body.state.pose[name] or CFrame.identity
					out[name] = if part.parent then of(part.parent) * (own + (part.pivot - bones[part.parent].pivot)) else own + part.pivot
				end
				return out[name]
			end
			for name in bones do
				local cf = of(name)
				write(string.format("W %s %d %s %.3f %s", label, k.n, k.who, k.size, name), k.body.root.CFrame * (cf.Rotation + cf.Position * k.size))
			end
		end
		for name, o in things do write("O " .. label .. " " .. name, o.CFrame) end
		print(string.format("X %s %.4f %.4f", label, things.KoboldSack.Size.X / 2.4, things.KoboldSack.Size.Y / 0.8))
		workspace.GetServerTimeNow = clock
	end
	workspace.FindFirstChild = find
	-- who keeps company with whom
	local function bands(list, was) return table.concat(DEN.bands(list, was), " ") end
	assert(bands(CFG.People) == "Scouts Scouts Carriers Carriers Hearth Hearth Hearth Hearth", bands(CFG.People))
	assert(bands({ "KoboldClaw", "KoboldHorn", "KoboldElder" }, { "Scouts", "Carriers", "Hearth" }) == "Scouts Scouts Hearth", "the two that are left go together")
	assert(bands({ "KoboldClaw", "KoboldElder" }, { "Scouts", "Hearth" }) == "Hearth Hearth")
	CFG.Know.Need = 8
	-- how they grow
	local list, know = DEN.grow({ "KoboldYoung" }, 0, 32, 0) assert(#list == 1 and list[1] ~= "KoboldYoung" and know == 0, "it grows up")
	list = DEN.grow(list, 0, 32, 0) assert(list[1] == "KoboldElder")
	list = DEN.grow(list, 0, 32, 0) assert(#list == 2)
	list = DEN.grow(list, 0, 1e5, 0) assert(#list == CFG.Most) for _, kind in list do assert(DATA.Kinds[kind]) end
	assert(#DEN.grow({}, 5, 999, 10) == 0 and #DEN.grow({}, 0, 999, 21) == 1)
	for _, s in { 32, 47, 54 } do print(s, DEN.side(s, -2.2), DEN.side(s, 2.2)) end
	clear()
end
