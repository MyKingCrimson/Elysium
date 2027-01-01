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
	go(90, function()
		look()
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
	print(string.format("on average %.1f and %.1f studs between the two of a pair, %.1f, %.1f, %.1f from the Elder; alone %.1f%% of the time", apart[1] / n, apart[2] / n, apart[6] / n, apart[7] / n, apart[8] / n, alone / n / 8 * 100))
	assert(apart[1] / n < 4 and apart[2] / n < 4 and alone / n / 8 < 0.05, "never alone")
	report("90 s among themselves")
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
