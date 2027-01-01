-- Where Amaria's corrupted live, offline: life.py. The nights, who stands where, the greeting, the fall, the burning, the keepsakes, F2, and the lines a client draws.
local LIFE, HOMES = require({ __mod = "AmariaLife" }), require({ __mod = "AmariaPlaces" })
local function rules()
	local all = {}
	for _, honest in { true, false } do
		local s = LIFE.new()
		local seen = {}
		for _ = 1, 8 do table.insert(seen, LIFE.night(s, function() return if honest then 0.3 else 0.9 end) or "-") end
		table.insert(all, table.concat(seen, " ") .. " = " .. s.stage)
	end
	assert(all[1] == "wish stage stage - - - - - = 2", all[1]) -- an honest one stops at II
	assert(all[2] == "wish stage stage stage last - - - = 4", all[2])
	local s = LIFE.new() s.stage = 3 LIFE.fallen(s)
	assert(s.patch and s.stage == 0) LIFE.night(s, math.random) LIFE.night(s, math.random) assert(s.stage == 0 and not s.wish, "it rests")
	assert(LIFE.night(s, math.random) == "stage" and s.stage == 1 and not s.patch, "nobody burned: one stage further")
	s = LIFE.new() s.stage = 1 LIFE.fallen(s) assert(LIFE.burned(s) and not LIFE.burned(s)) for _ = 1, 3 do LIFE.night(s, math.random) end assert(s.stage == 0 and s.wish)
	assert(LIFE.saved(s) and not LIFE.saved(s) and s.rest == 3)
	for _, place in LIFE.Places do
		assert(LIFE.Items[LIFE.Keepsake[place.id]].keepsakeOf == place.id and LIFE.Items[LIFE.Wish[place.id]].wishOf == place.id)
		for stage = 1, 4 do
			assert(DATA.Kinds[LIFE.kindOf(place.id, stage)], "a row")
			for _, d in LIFE.drops(place.id, stage, function() return 0 end) do assert(d.id == "PathCoin" or LIFE.Items[d.id], d.id) end
		end
		assert(#LIFE.drops(place.id, 1, math.random) == 1 and #LIFE.drops(place.id, 4, math.random) == 4)
	end
end
local function people() return folder:GetChildren() end
local function prompts(part, word) for _, k in part:GetChildren() do if k.ActionText == word then return k end end end
local function night() for _, f in NIGHT do f() end end
local function lines() local n = 0 for _, k in workspace.kids do if k.Name == "AmariaLine" then n += 1 end end return n end

function PARTS.amaria_life()
	rules()
	require({ __mod = "AmariaPatches" })
	local pl, char, root, hum = player(0, 0)
	local homes = HOMES.state()
	assert(homes.Back and homes.Seen and not homes.Held and not homes.Known, "only where the map has a marker")
	local home = homes.Back
	local function stand(off) root.CFrame = CFrame.new(1000, 3, off) hum.Health = 100 end
	go(3) assert(#people() == 0)
	-- the wish: lines at the door, somebody to sit with
	home.state.honest = false CHANCE = 0.9
	assert(home.room and not home.set and not homes.Seen.room)
	stand(30) night() go(3) assert(home.state.wish and home.sign and #people() == 0 and not home.set, "not before their eyes") stand(75) go(3) local set = home.set
	assert(set and set.Parent == workspace and set.CFrame.Position.X == 1012, "the signs inside") go(3) assert(home.set == set)
	stand(5) prompts(home.sign, "Stay a while").Triggered:Fire(pl)
	assert(STANDING.hearthholm == 30 and not home.sign and home.state.stage == 0, "saved")
	assert(home.set == set, "still there while somebody is in the room") stand(75) go(3) assert(not home.set and not set.Parent, "a room again")
	prompts(home.door, "Return a keepsake").Triggered:Fire(pl) assert(STANDING.hearthholm == 30, "nothing to return")
	for _ = 1, 4 do night() end assert(home.state.wish) night() assert(home.state.stage == 1)
	-- I: only while somebody is near, never before their eyes
	stand(20) go(3) assert(#people() == 0, "not before their eyes")
	stand(400) go(3) assert(#people() == 0) stand(150) go(3) assert(#people() == 1)
	local k = people()[1] assert(k:GetAttribute("Kind") == "AmariaBack1")
	home.state.stage = 1
	local function kr() return k:FindFirstChild("HumanoidRootPart").Position end
	local function beside(far) local at = kr() root.CFrame = CFrame.new(at.X, 3, at.Z + far) end
	-- it greets
	beside(12) go(8) assert(mode(k) == "roam" and hum.Health == 100 and (kr() - root.Position).Magnitude > 8, "it greets") 
	beside(5) go(3) assert(mode(k) == "roam", "patient") go(8) assert(mode(k) ~= "roam", "too close for too long")
	-- a fight: nobody moves up
	assert(home.beast.prey) night() assert(home.state.stage == 1, "not in a fight")
	-- they leave; it forgives
	stand(260) go(30) assert(home.beast and mode(home.beast.model) == "roam", "forgiven")
	-- away and back: as wounded as before
	home.beast.hum.Health = home.beast.hum.MaxHealth / 2 stand(500) go(3) assert(#people() == 0) stand(150) go(3)
	k = people()[1] assert(math.abs(home.beast.hum.Health / home.beast.hum.MaxHealth - 0.5) < 0.05, "still wounded")
	-- struck from afar: it strikes back
	stand(260) go(1) beside(14) go(1) assert(mode(k) == "roam") home.beast.hum.Health -= 5 go(1) assert(mode(k) ~= "roam", "struck")
	stand(260) go(30)
	-- II, and III only at night
	night() stand(150) go(4) assert(people()[1]:GetAttribute("Kind") == "AmariaBack2") night() go(4) assert(home.state.stage == 3 and #people() == 0, "III stays in by day")
	CLOCK_NOW = 22 go(3) assert(people()[1]:GetAttribute("Kind") == "AmariaBack3")
	-- it falls
	k = people()[1] local fell = kr() k:FindFirstChild("Humanoid").Health = 0
	assert(#BAGS == 1 and BAGS[1].items[1].count == 10 and BAGS[1].items[2].id == "SecondBowl" and BAGS[1].items[3].id == "LinedCloth" and #BAGS[1].items == 3, "bag")
	assert(home.ground, "ground") assert(home.state.patch and home.state.stage == 0, "state")
	-- the lines, drawn and burned
	assert(lines() == 0, "none yet") workspace.CurrentCamera.CFrame = CFrame.new(fell + Vector3.new(0, 5, 10)) go(1) local n = lines()
	print("pieces of the patch on a client", n) assert(n > 20 and n < 90, "pieces")
	stand(400) prompts(home.ground, "Burn").Triggered:Fire(pl) assert(home.ground, "too far off to burn it")
	root.CFrame = CFrame.new(fell.X, 3, fell.Z) prompts(home.ground, "Burn").Triggered:Fire(pl)
	assert(not home.ground and not home.state.patch and STANDING.inquisition == 10) go(2) assert(lines() == n) go(4) assert(lines() == 0, "burned away, but " .. lines() .. " " .. #services.CollectionService:GetTagged("AmariaPatch"))
	-- the keepsake: to the family, or to the Inquisition
	PACK.SecondBowl = 2 stand(-6) root.CFrame = home.door.CFrame prompts(home.door, "Return a keepsake").Triggered:Fire(pl) assert(STANDING.hearthholm == 70 and PACK.SecondBowl == 1)
	local box for _, p in workspace.kids do if p.Name == "AmariaBurnBox" then box = p end end
	root.CFrame = box.CFrame prompts(box, "Hand in a keepsake").Triggered:Fire(pl) prompts(box, "Hand in a keepsake").Triggered:Fire(pl) assert(STANDING.inquisition == 50 and PACK.SecondBowl == 0, "once only")
	-- F2, where the map has no marker
	local hook = ss:FindFirstChild("AmariaPlaces")
	root.CFrame = CFrame.new(8000, 3, 0) pl.Character = char
	assert(not hook:Invoke("go:Held", pl).ok and hook:Invoke("here:Held", pl).ok)
	assert(homes.Held.set and (homes.Held.set.CFrame.Position - root.Position).Magnitude < 26, "F2 shows the signs at once") local old = homes.Held.set assert(hook:Invoke("here:Held", pl).ok and not old.Parent and homes.Held.set)
	for stage = 1, 4 do
		assert(hook:Invoke("night", pl).ok) go(0.1)
		assert(homes.Held.beast.kind == "AmariaHeld" .. stage, "before your eyes") homes.Held.beast.calm = true World = nil homes.Held.beast.prey = nil
	end
	assert(hook:Invoke("here:Rest", pl).ok) print(hook:Invoke("state").msg) assert(hook:Invoke("go:Back", pl).ok and not hook:Invoke("nonsense", pl).ok and not hook:Invoke("night", nil).msg:find("Unknown"))
	hum.Health = 100
	clear()
end
