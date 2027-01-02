-- Plays strikes through the real StrikeFX and StrikeSchools at every quality level and checks that nothing errors, every effect
-- ends and gives its pieces back, the caps hold and the flash gate lets at most three big flashes through in a second.
local M, StrikeFX, Schools, DATA, ONLY = ...
local vec, CFrame = M.vec, M.CFrame
local storage, players, heartbeat = M.service("ReplicatedStorage"), M.service("Players"), M.service("RunService").Heartbeat
local ws = M.env.workspace
local now = 100
local remote = M.new("RemoteEvent")
remote.Name = "CombatRemote"
remote.OnClientEvent = M.signal()
remote.Parent = storage

local function fighter(name, at, look)
	local m = M.new("Model")
	m.Name = name
	M.new("Humanoid").Parent = m
	for _, part in { "HumanoidRootPart", "UpperTorso" } do
		local p = M.new("Part")
		p.Name = part
		p.CFrame = CFrame.lookAt(at, at + look)
		p.Parent = m
	end
	local blade = M.new("Part")
	blade.Name = "Blade"
	blade.CFrame = CFrame.new(at)
	blade.Parent = m
	local angle = { v = 0 }
	local function along(r) return function()
		local a = angle.v
		return at + look * (math.sin(a) * r) + look:Cross(vec(0, 1)) * (-math.cos(a) * r) + vec(0, 1 - a * 0.9, 0)
	end end
	local trail = M.new("Trail")
	trail.Name = "SwingTrail"
	trail.Color = M.env.ColorSequence.new(M.env.Color3.new(1, 0.5, 0.2))
	for _, e in { { "TrailBase", 1.5, "Attachment0" }, { "TrailTip", 5, "Attachment1" } } do
		local a = M.new("Attachment")
		a.Name = e[1]
		a.d.follow = along(e[2])
		a.Parent = blade
		trail[e[3]] = a
	end
	trail.Parent = blade
	m.Parent = ws
	ws.DescendantAdded:fire(trail)
	return { model = m, trail = trail, angle = angle }
end

local LOOK = if ONLY[1] == "heavy" then "heavy" else "combo"
if LOOK == "heavy" then table.remove(ONLY, 1) end
ws:SetAttribute(DATA.Schools.LookAttribute, LOOK) -- the new looks, also of schools that still wait for a yes
local peakBeams, peakLights = 0, 0
local flashes = {}
local function frame(dt)
	now += dt
	M.set(now)
	heartbeat:fire(dt)
	local beams, lights = 0, 0
	for _, d in ws:GetDescendants() do
		if d.d.ClassName == "Beam" and d.Enabled then beams += 1 end
		if d.d.ClassName == "PointLight" then
			lights += 1
			-- the hard flash is the storm light's, told apart by its colour: a fire's glow may be as bright but swells softly
			local bolt = (if LOOK == "heavy" then DATA.Schools.Combo.stormHeavy else DATA.Schools.Combo.storm).Light
			if d.Color == bolt.Color and d.Brightness >= bolt.Brightness - 0.01 and not d.d.seen then
				d.d.seen = true
				table.insert(flashes, now)
			end
		end
	end
	peakBeams, peakLights = math.max(peakBeams, beams), math.max(peakLights, lights)
end
local function rest(seconds, dt) for _ = 1, math.ceil(seconds / dt) do frame(dt) end end
local function swing(list, target, kind, dt, hitAt)
	for _, f in list do
		f.angle.v = 0
		f.trail.Lifetime = if kind == "light" then 0.11 else 0.26
		f.trail.Enabled = true
	end
	local steps = math.max(3, math.floor(0.16 / dt))
	for i = 1, steps do
		for _, f in list do f.angle.v = math.pi * i / steps end
		frame(dt)
		if hitAt == i then for _, f in list do remote.OnClientEvent:fire("Hit", target.model, f.model, "Torso", "L", kind == "finisher", { kind = kind, reaction = "flinch" }) end end
	end
	for _, f in list do f.trail.Enabled = false end
	if hitAt == "late" then
		frame(dt)
		for _, f in list do remote.OnClientEvent:fire("Hit", target.model, f.model, "Torso", "L", kind == "finisher", { kind = kind, reaction = "stagger" }) end
	end
end

local me = players.LocalPlayer

StrikeFX.start()
me.CharacterAdded:fire(fighter("Me", vec(0, 3, 40), vec(1)).model) -- the images are drawn once after a spawn
rest(15, 1 / 30)
local a = {}
for i = 1, 4 do a[i] = fighter("A" .. i, vec(-4, 3, (i - 2.5) * 2), vec(1)) end
local foe = fighter("Foe", vec(0, 3, 0), vec(-1))

print(("%-7s %5s  %9s %7s"):format("school", "level", "beams", "lights"))
for _, school in ONLY do
	for q = 0, 3 do
		for _, clockTime in { 12, 23 } do
			M.service("Lighting").ClockTime = clockTime
			for _, dt in { 1 / 60, 1 / 20 } do
				me:SetAttribute("Quality", q)
				me.Character = if clockTime == 23 then foe.model else nil -- once as the one being hit
				for _, f in a do f.model:SetAttribute("StrikeSchool", if school == "plain" then nil else school) end
				peakBeams, peakLights = 0, 0
				table.clear(flashes)
				-- a full combo by four fighters at once, late hits and a finisher; then a miss; then a broken combo
				for _, kind in { "light", "light", "heavy", "finisher" } do
					swing(a, foe, kind, dt, if kind == "heavy" then "late" else 3)
					rest(0.3, dt)
				end
				swing({ a[1] }, foe, "light", dt, nil)
				rest(0.4, dt)
				swing({ a[1] }, foe, "light", dt, 3)
				rest(12, dt)
				local s, t = StrikeFX.stats(), Schools.stats()
				local where = school .. " level " .. q
				assert(#M.errors == 0, where .. ": " .. tostring(M.errors[1]))
				assert(s.effects == 0 or s.cracks > 0, where .. ": effects never ended: " .. s.effects)
				assert(t.lights == 0 and t.splashes == 0, where .. ": lights or splashes left")
				for name, n in t.elements do assert(n == 0, where .. ": " .. name .. " places not given back: " .. n) end
				assert(peakLights <= DATA.Schools.Lights[q], where .. ": too many lights " .. peakLights)
				for i = 4, #flashes do assert(flashes[i] - flashes[i - 3] >= 1 - 1e-6, where .. ": more than three flashes in a second") end
				local live = 0
				for _, d in ws:GetDescendants() do if d.d.ClassName == "Beam" and d.Enabled then live += 1 end end
				assert(live == 0, where .. ": beams left on: " .. live)
				if clockTime == 12 and dt < 0.02 then print(("%-7s %5d  %9d %7d"):format(school, q, peakBeams, peakLights)) end
			end
		end
	end
end
-- a school that waits for the owner's yes keeps the older look until the attribute asks for the new one
ws:SetAttribute(DATA.Schools.LookAttribute, nil)
for school in DATA.Schools.Rows do
	local combo = DATA.Schools.Combo[school .. "Heavy"] or DATA.Schools.Combo[school]
	if not combo then continue end
	a[1].model:SetAttribute("StrikeSchool", school)
	local shown = Schools.rowOf(a[1].model)
	local row = DATA.Schools.Rows[school]
	assert(shown == (if DATA.Schools.Waiting[school] then row else combo), school .. ": wrong look")
end
ws:SetAttribute(DATA.Schools.LookAttribute, LOOK)
-- reduced flashing: no storm flash at all
me:SetAttribute("ReducedFlashing", true)
for _, f in a do f.model:SetAttribute("StrikeSchool", "storm") end
table.clear(flashes)
swing(a, foe, "light", 1 / 60, 3)
rest(1, 1 / 60)
assert(#flashes == 0 and #M.errors == 0, "reduced flashing still flashes")
-- far away: only the cut
ws.CurrentCamera.CFrame = CFrame.lookAt(vec(0, 7, 90), vec(0, 3, 0))
for school in DATA.Schools.Rows do
	for _, f in a do f.model:SetAttribute("StrikeSchool", school) end
	swing(a, foe, "light", 1 / 60, 3)
	for _, n in Schools.stats().elements do assert(n == 0, "an element was drawn beyond Far") end
	rest(1, 1 / 60)
end
-- stopped in the middle of everything, then started again
ws.CurrentCamera.CFrame = CFrame.lookAt(vec(0, 7, 14), vec(0, 3, 0))
for i, school in { "fire", "sea", "blood", "storm" } do a[i].model:SetAttribute("StrikeSchool", school) end
swing(a, foe, "heavy", 1 / 60, 3)
StrikeFX.stop()
StrikeFX.start()
for _, f in a do ws.DescendantAdded:fire(f.trail) end
swing(a, foe, "heavy", 1 / 60, 3)
rest(10, 1 / 60)
assert(#M.errors == 0, tostring(M.errors[1]))
-- creatures: one that is hit has only its root and Humanoid; one that strikes has no blade and says so with "Swing"
local beast = M.new("Model")
beast.Name = "Drake"
M.new("Humanoid").Parent = beast
local beastRoot = M.new("Part")
beastRoot.Name = "HumanoidRootPart"
beastRoot.CFrame = CFrame.lookAt(vec(0, 3, 0), vec(-1, 3, 0))
beastRoot.Parent = beast
beast.Parent = ws
remote.OnClientEvent:fire("Swing", beast, { creature = "Bite" })
remote.OnClientEvent:fire("Hit", a[1].model, beast, "Torso", "L", false, { kind = "heavy", reaction = "stagger" })
rest(1, 1 / 60)
local touches = storage:FindFirstChild("WorldTouch") and require(storage:FindFirstChild("WorldTouch"))
local expected = { fire = { "Burn", "Burn", "Burn" }, storm = { "Charge", "Bolt" }, sea = { "Water" }, holy = { "Bless" }, nature = { "Bless" }, death = { "Bless" }, force = { "Press" }, ash = { "Press" }, corruption = { "Press" } }
if LOOK == "heavy" then
	expected.plain = { "Wind" }
	expected.sea = { "Press" } -- the heavy sea spills nothing: it only presses
end
for _, school in ONLY do
	a[1].model:SetAttribute("StrikeSchool", if school == "plain" then nil else school)
	local told, power = {}, false
	local stop = touches and touches.listen(function(t, widened) table.insert(told, { t.kind, widened, t.size, t.strength, power }) end)
	for _, kind in { "light", "light", "finisher" } do
		power = kind == "finisher"
		swing({ a[1] }, { model = beast }, kind, 1 / 60, 3)
		rest(0.45, 1 / 60)
	end
	rest(8, 1 / 60)
	assert(#M.errors == 0, school .. " on a creature: " .. tostring(M.errors[1]))
	assert(StrikeFX.stats().effects == 0 or StrikeFX.stats().cracks > 0, school .. " on a creature never ended")
	if stop then
		stop()
		local names = {}
		for _, t in told do table.insert(names, t[1] .. (if t[2] then "+" else "") .. string.format("(%.1f, %.2f)", t[3], t[4])) end
		print(school .. " tells the ground: " .. table.concat(names, " "))
		local last = expected[school] or {}
		for i, kind in last do
			local t = told[#told - #last + i]
			assert(t and t[1] == kind, school .. ": expected " .. kind .. " as touch " .. i .. " of the last " .. #last)
			assert(school ~= "fire" or i == 1 or t[2], "a second fire was started instead of feeding the first")
		end
		assert(#last > 0 or #told == 0, school .. " told the ground something")
		for _, t in told do assert((t[4] >= touches.POWER) == t[5], school .. ": only a power move strikes the ground hard, and always does") end
	end
end
-- Amaria's five wishes: each granted on the third line, at every quality, on both screens, and nothing of it left behind
if table.find(ONLY, "corruption") then
	local Corruption = require(storage:FindFirstChild("StrikeCorruption"))
	local me = M.service("Players").LocalPlayer
	local own, level = me.Character, me:GetAttribute("Quality")
	table.insert(M.near, M.new("Part"))
	M.near[1].Anchored, M.near[1].Size, M.near[1].CFrame = true, vec(4, 4, 4), CFrame.new(vec(12, 2, 4))
	a[1].model:SetAttribute("StrikeSchool", "corruption")
	local made
	for round = 1, 2 do
		for q = 0, 3 do
			me:SetAttribute("Quality", q)
			for _, wish in { "back", "held", "known", "seen", "rest" } do
				a[1].model:SetAttribute("StrikeWish", wish)
				for _, screen in { a[1], foe } do
					me.Character = screen.model
					for _, kind in { "light", "light", "finisher" } do
						swing({ a[1] }, foe, kind, 1 / 60, 3)
						rest(0.3, 1 / 60)
					end
					assert(Corruption.stats().marks == 1, wish .. " left no mark")
					assert(q > 0 or Corruption.stats().slips == 0, wish .. ": pieces at the lowest quality")
					rest(9, 1 / 60)
					assert(#M.errors == 0, wish .. ": " .. tostring(M.errors[1]))
					assert(Corruption.stats().marks == 0 and Corruption.stats().slips == 0, wish .. " never ended at quality " .. q)
					for _, d in ws:GetDescendants() do
						assert(not (d.Name == "StrikeSlip" or d.Name == "StrikeTile" or d.Name == "StrikeTileCopy" or d.Name == "StrikeTwinPart"), wish .. " left a " .. d.Name)
						assert(d.ClassName ~= "Beam" or not d.Enabled, wish .. " left a beam")
					end
				end
			end
		end
		-- the second round makes nothing new but the copies of houses
		if made then assert(M.made.Beam == made.Beam and M.made.Decal == made.Decal, "the second round made new pieces") end
		made = table.clone(M.made)
	end
	print("the five wishes: done, nothing left")
	me.Character = own
	me:SetAttribute("Quality", level)
end
-- Criticals of two blows: the gleam, a first blow that is only a light hit, the breath held on the last one, and nothing left behind
do
	local Critical = require(storage:FindFirstChild("StrikeCritical"))
	local me = M.service("Players").LocalPlayer
	local level = me:GetAttribute("Quality")
	local model = a[1].model
	local before = model:GetAttribute("Weapon")
	model:SetAttribute("Weapon", "Longsword")
	assert(Critical.blowOf("Longsword", { kind = "skill", frame = 2 }) == "first" and Critical.blowOf("Longsword", { kind = "skill", frame = 40 }) == "last", "which blow of a longsword's critical")
	assert(Critical.blowOf("Spear", { kind = "skill", frame = 2 }) == "last" and Critical.blowOf("Longsword", { kind = "light", frame = 2 }) == nil, "a critical of one blow, or none at all")
	for q = 0, 3 do
		me:SetAttribute("Quality", q)
		for _, school in ONLY do
			model:SetAttribute("StrikeSchool", if school == "plain" then nil else school)
			remote.OnClientEvent:fire("Swing", model, "Longsword", "heavy", 1, 0.5, 0.5, { slot = "Skill" })
			rest(0.3, 1 / 60)
			assert(Critical.stats().tells == 1, school .. ": no gleam before a critical")
			rest(0.4, 1 / 60)
			assert(Critical.stats().tells == 0, school .. ": the gleam stayed")
			remote.OnClientEvent:fire("Hit", foe.model, model, "Torso", "L", false, { kind = "skill", reaction = "stagger", stop = 6, frame = 2 })
			rest(1 / 60, 1 / 60)
			assert(Critical.stats().breaths == 0, school .. ": the first blow held the breath")
			rest(0.5, 1 / 60)
			remote.OnClientEvent:fire("Hit", foe.model, model, "Torso", "L", true, { kind = "skill", reaction = "knockdown", stop = 6, frame = 40 })
			rest(1 / 60, 1 / 60)
			assert(Critical.stats().breaths == 1 or school == "plain" and LOOK ~= "heavy", school .. ": the last blow held no breath")
			rest(9, 1 / 60)
			assert(#M.errors == 0, school .. " critical: " .. tostring(M.errors[1]))
			assert(Critical.stats().breaths == 0, school .. ": the breath never ended")
		end
	end
	model:SetAttribute("Weapon", before)
	me:SetAttribute("Quality", level)
	print("criticals: done, nothing left")
end
-- A blow that is answered: the cut stops, each answer is drawn at every quality, never more at once than its cap, and nothing is left behind
do
	local Guard = require(storage:FindFirstChild("StrikeGuard"))
	local me = M.service("Players").LocalPlayer
	local level = me:GetAttribute("Quality")
	local model = a[1].model
	local before = model:GetAttribute("Weapon")
	assert(not Guard.on(), "the defence is drawn before CombatClient has handed it over")
	Guard.take()
	assert(Guard.on() == (LOOK == "heavy"), "who draws the defence")
	local function drawn()
		local s = Guard.stats()
		return s.parries + s.blocks + s.breaks + s.dodges
	end
	local made
	for round = 1, 2 do
		for q = 0, 3 do
			me:SetAttribute("Quality", q)
			for _, weapon in { "Longsword", "Sabre", "Rapier", "Mace", "Unknown" } do
				model:SetAttribute("Weapon", weapon)
				for _, e in { { "Parry", foe.model, model }, { "Blocked", foe.model, model, false }, { "Blocked", foe.model, model, true }, { "GuardBreak", foe.model }, { "Dodged", foe.model, model } } do
					remote.OnClientEvent:fire(table.unpack(e))
					frame(1 / 60)
					local want = if LOOK ~= "heavy" then 0 else 1
					assert(drawn() == want, e[1] .. " at quality " .. q .. ": " .. drawn())
					rest(2.5, 1 / 60)
					assert(#M.errors == 0, e[1] .. ": " .. tostring(M.errors[1]))
					assert(drawn() == 0, e[1] .. " never ended")
				end
			end
			-- a parry that breaks the guard of the one who was parried: first the ring, then the break
			remote.OnClientEvent:fire("Parry", foe.model, model)
			remote.OnClientEvent:fire("GuardBreak", model)
			frame(1 / 60)
			assert(Guard.stats().breaks == 0, "ring and break at once")
			for _ = 1, 20 do
				remote.OnClientEvent:fire("Parry", foe.model, model)
				remote.OnClientEvent:fire("Blocked", foe.model, model, true)
			end
			assert(Guard.stats().parries <= 4 and Guard.stats().blocks <= 5, "no cap")
			remote.OnClientEvent:fire("Parry", nil, model)
			remote.OnClientEvent:fire("Blocked", foe.model, nil, true)
			rest(3, 1 / 60)
			assert(#M.errors == 0 and drawn() == 0, "a crowd of answers: " .. tostring(M.errors[1]))
			for _, d in ws:GetDescendants() do assert(d.ClassName ~= "Beam" or not d.Enabled, "a defence left a beam") end
		end
		if made then assert(M.made.Beam == made, "the second round made new beams") end
		made = M.made.Beam
	end
	model:SetAttribute("Weapon", before)
	me:SetAttribute("Quality", level)
	print("defence: done, nothing left")
end
print("beams made in all: " .. (M.made.Beam or 0) .. ", emitters: " .. (M.made.ParticleEmitter or 0))
print("ALL PASSED")
