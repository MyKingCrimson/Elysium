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
local function look()
	local busy = 0
	for _, k in people() do
		if k:FindFirstChild("Humanoid").Health <= 0 then continue end
		local s, off = spot(k)
		widest, lowest, highest = math.max(widest, off), math.min(lowest, s), math.max(highest, s)
		if mode(k) == "strike" then busy += 1 end
	end
	strikes += busy
	return busy
end
local function report(what) print(string.format("%s: farthest from the middle %.1f, between %.0f and %.0f", what, widest, lowest, highest)) widest, lowest, highest = 0, 99, 0 end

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
	assert(#people() == 6, "six live there: " .. #people())
	-- among themselves
	go(90, look)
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
	assert(taught and #people() == 7, "a seventh: " .. #people())
	report("a lesson")
	local young = people()[7]
	assert(young:GetAttribute("Kind") == "KoboldYoung") go(2, look) assert(math.abs(young:FindFirstChild("HumanoidRootPart").Position.Y - 1.1) < 0.2, "it stands: " .. young:FindFirstChild("HumanoidRootPart").Position.Y)
	-- hands in their heap
	put(foe, CFG.Nest.s, -2)
	go(CFG.Shy.Touch[2] - 0.7, look) assert(not HOME.state().angry) go(1.2, look) assert(HOME.state().angry, "robbed")
	local most, wounds = 0, 0
	go(12, function() most = math.max(most, look()) if hum.Health < 100 then wounds += 1 hum.Health = 100 end end)
	print(string.format("robbed: at most %d strike at once, %d wounds in 12 s", most, wounds))
	assert(wounds >= 2, "they mean it") assert(most <= CFG.Anger.AtOnce + 2)
	report("a fight")
	-- runs off down the stair: they let go
	for s = 44, 0, -0.27 do put(foe, s, 0, 16) go(1 / 60, look) hum.Health = 100 end
	foe.CFrame = CFrame.new(5000, 3, 5000)
	go(6, look) assert(not HOME.state().angry, "over") go(3, look)
	report("they let go")
	assert(widest < 4.2)
	-- a blow
	put(foe, 30) go(8, look) strikes = 0
	local k = people()[3] put(foe, spot(k) - 6) k:FindFirstChild("Humanoid").Health -= 20
	go(0.4) assert(HOME.state().angry, "struck")
	hum.Health = 100 go(10, function() look() hum.Health = 100 end) assert(strikes > 0)
	-- one falls, and it stays fewer
	k:FindFirstChild("Humanoid").Health = 0 go(DATA.Service.Remains + 5, function() hum.Health = 100 end)
	assert(#HOME.state().people == 6, "one fewer")
	-- nobody there: put away, remembered
	foe.CFrame = CFrame.new(5000, 3, 5000)
	pl:SetAttribute("InCave", nil) go(CFG.Linger + 1)
	assert(SERVICE.count() == 0 and #HOME.state().people == 6, "put away and remembered")
	HOME.empty() pl:SetAttribute("InCave", "CoalCave")
	assert(#people() == 1 and people()[1]:GetAttribute("Kind") == "KoboldYoung", "the piece that was left")
	HOME.reset() assert(#people() == 6)
	-- how they grow
	local list, know = DEN.grow({ "KoboldYoung" }, 0, 32, 0) assert(#list == 1 and list[1] ~= "KoboldYoung" and know == 0, "it grows up")
	list = DEN.grow(list, 0, 32, 0) assert(list[1] == "KoboldElder")
	list = DEN.grow(list, 0, 32, 0) assert(#list == 2)
	list = DEN.grow(list, 0, 1e5, 0) assert(#list == CFG.Most) for _, kind in list do assert(DATA.Kinds[kind]) end
	assert(#DEN.grow({}, 5, 999, 10) == 0 and #DEN.grow({}, 0, 999, 21) == 1)
	for _, s in { 32, 47, 54 } do print(s, DEN.side(s, -2.2), DEN.side(s, 2.2)) end
	clear()
end
