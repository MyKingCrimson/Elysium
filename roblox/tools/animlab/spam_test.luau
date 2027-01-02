-- Runs CombatServer itself against someone who only clicks: is there always time for a parry? python3 spam_test.py LUAU
require({ __mod = "CombatServer" })
for _, m in table.clone(workspace.kids) do m:Destroy() end
local combat = ss:FindFirstChild("CombatTest").OnInvoke
local BOX, WEAPONS = require({ __mod = "HitboxData" }), require({ __mod = "WeaponData" })
local function root(m) return m:FindFirstChild("HumanoidRootPart") end
local function hp(m) return m:FindFirstChild("Humanoid").Health end
local function pair(weapon, d)
	for _, m in table.clone(workspace.kids) do m:Destroy() end table.clear(logs)
	local a, b = combat("spawn", Vector3.new(0, 3, 0), { weapon = weapon }), combat("spawn", Vector3.new(0, 3, -(d or 3.5)), { weapon = "Sword" })
	root(a).CFrame = CFrame.lookAt(root(a).Position, root(b).Position) root(b).CFrame = CFrame.lookAt(root(b).Position, root(a).Position)
	combat("set", b, { immuneUntil = 1e9 })
	return a, b
end
local MS = require({ __mod = "Movesets" })
local B = BOX.Time
-- what has to lie between two contacts, worked out here once more from the table alone
local function owed(weapon, count, was, step)
	local c = BOX.Strings[weapon]
	if was and was >= count then return c.ending, "ending" end
	if step and was and step == was + 1 then
		local sum = 0 for _, n in c.strings do sum += n end
		if sum == count then
			local edge = 0
			for _, n in c.strings do edge += n if was == edge then return c.pause, "pause" end end
			return c.quick, "quick"
		elseif not BOX.opens(weapon, step, count) then return c.quick, "quick" end
	end
	return c.pause, "pause"
end
-- when each blow begins to wound, whatever `meddle` does between two clicks
local function contacts(weapon, seconds, meddle)
	local a, b = pair(weapon)
	local at, was = {}, nil
	run(seconds, function()
		combat("set", a, { resolve = 100 }) b:FindFirstChild("Humanoid").Health = 100
		root(a).CFrame = CFrame.lookAt(Vector3.new(0, 3, 0), root(b).Position)
		local i = combat("info", a)
		if i.state == "active" and was ~= "active" then table.insert(at, { os.clock() * 60, i.chain }) end
		was = i.state
		if meddle then meddle(a, i) end
		if combat("info", a).state == "idle" then combat("attack", a, "Light") end
	end)
	return at
end
for weapon, c in BOX.Strings do
	assert(#c.strings >= 2 and c.quick >= B.Quick and c.pause >= B.Pause and c.ending >= B.Ending and c.ending > c.pause and c.pause > c.quick + 15, weapon .. ": a pause inside, an end after it")
	local w = BOX.Weapons[weapon]
	if w then
		local sum = 0 for _, n in c.strings do sum += n end assert(sum == #w.light, weapon .. ": as many blows as the strings have")
		for i, row in w.light do
			local open = BOX.opens(weapon, i, #w.light)
			assert(not open or BOX.sight(row) >= B.Sight, row.id .. " is seen long enough")
			local need = owed(weapon, #w.light, (i - 2) % #w.light + 1, i)
			local prev = w.light[(i - 2) % #w.light + 1]
			assert(BOX.gap(prev, row) >= need, string.format("%s: %.1f of %d", row.id, BOX.gap(prev, row), need))
			assert(open or BOX.gap(prev, row) < need + 4, row.id .. " is quick")
		end
	end
end
for _, weapon in WEAPONS.All do
	if not WEAPONS[weapon].Creature and ARGS[1] and (ARGS[1] == "all" or ARGS[1] == weapon) then
		assert(BOX.Strings[weapon], weapon .. " has its strings")
		local count = MS.forWeapon(WEAPONS[weapon]).Chain
		local row = {}
		for name, meddle in {
			clicks = false,
			dash = function(a, i) if i.state == "recovery" then combat("dodge", a, 1, 0) end end,
			feint = function(a, i) if i.state == "windup" and i.frame > 3 and math.random() < 0.3 then combat("feint", a) end end,
			swap = function(a, i) if i.state == "idle" then ss:FindFirstChild("CombatEquip").OnInvoke(a, weapon == "Dagger" and "Sword" or "Dagger") ss:FindFirstChild("CombatEquip").OnInvoke(a, weapon) end end,
			again = function(a, i) if i.state == "recovery" and i.chain == 1 then combat("dodge", a, 0, 0) combat("set", a, { chain = 0 }) end end, -- blow 1, and at once blow 1 again
		} do
			local at = contacts(weapon, 10, meddle or nil)
			assert(#at >= 4, weapon .. " " .. name .. ": still attacks " .. #at)
			local least = {}
			for i = 2, #at do
				local d = at[i][1] - at[i - 1][1]
				local need, what = owed(weapon, count, at[i - 1][2], at[i][2])
				assert(d >= need - 1.01, string.format("%s %s: blow %d to %d %.1f frames apart, %s is %d", weapon, name, at[i - 1][2], at[i][2], d, what, need))
				least[what] = math.min(least[what] or 1e9, d)
			end
			if not meddle then assert(least.pause and least.ending, weapon .. " pauses and ends")  end
			table.insert(row, string.format("%s %.0f/%.0f/%.0f", name, least.quick or 0, least.pause or 0, least.ending or 0))
		end
		table.sort(row) print(weapon, count, "quick/pause/end", table.concat(row, ", "))
	end
end
if ARGS[1] then print("spam: all ok") return end
-- What can the struck one do? He presses `lead` frames before the blow's hitbox opens (less than 0: after), or holds the key all along (lead nil:
-- the guard comes up as soon as he can move again, as it does for a player). far: studs between them.
local function answer(weapon, blow, lead, far, idle)
	local a, b = pair(weapon, far)
	combat("set", b, { immuneUntil = 0 })
	combat("attack", a, "Light")
	local set = MS.forWeapon(WEAPONS[weapon])
	local clip = MS.clip(weapon, WEAPONS[weapon], set, MS.move(set, "Light", blow))
	local up, first, turned
	run(5, function()
		local i, d = combat("info", a), combat("info", b)
		if idle and up and not first and b:FindFirstChild("Humanoid").Health < 97 then first = "Hurt" end
		combat("set", b, { resolve = 100, immuneUntil = i.chain == blow and 0 or 1e9 }) b:FindFirstChild("Humanoid").Health = 100 -- (the blows before it pass him by, or he would still be stunned)
		if clip.side then -- a weapon's own style steps aside: it turns to its opponent as each blow begins, and the server moves it
			if i.chain ~= turned then turned = i.chain root(a).CFrame = CFrame.lookAt(Vector3.new(0, 3, root(a).Position.Z), Vector3.new(0, 3, -far)) end
		else
			root(a).CFrame = CFrame.lookAt(Vector3.new(0, 3, math.max(root(a).Position.Z, -0.4)), Vector3.new(0, 3, -9)) -- a step ends at arm's length, as a player's does
		end
		root(b).CFrame = CFrame.lookAt(Vector3.new(0, 3, -far), Vector3.new(0, 3, 0))
		for _, l in logs do if up and not first and (l[1] == "Parry" or l[1] == "Blocked") then first = l[1] end end
		if first then return end
		if i.state == "idle" then combat("attack", a, "Light") end
		if up and i.state == "windup" and i.chain ~= blow then first = "nothing" end -- the next blow already: this one went past
		if i.chain ~= blow then return end
		if (i.state == "windup" or i.state == "active") and not up and d.state == "idle" and (not lead or clip.marks.HitStart - i.frame <= lead) then
			up = true table.clear(logs) if not idle then combat("block", b, true) end
		end
	end)
	return first or "nothing"
end
for _, weapon in WEAPONS.All do
	if WEAPONS[weapon].Creature or not BOX.Strings[weapon] then continue end
	local set, line = MS.forWeapon(WEAPONS[weapon]), {}
	for i = 2, set.Chain do
		local far -- old swings do not all meet somebody who stands close
		for _, d in { 3, 4, 5, 2.4 } do if answer(weapon, i, 3, d, true) == "Hurt" then far = d break end end
		if not far then table.insert(line, i .. " does not reach him, not measured") continue end
		local parried, held = {}, answer(weapon, i, nil, far)
		for lead = 10, -16, -2 do if answer(weapon, i, lead, far) == "Parry" then table.insert(parried, lead) end end
		table.insert(line, string.format("%s%d parry at %s..%s, held %s", BOX.opens(weapon, i, set.Chain) and "pause " or "", i, tostring(parried[1]), tostring(parried[#parried]), held))
		assert(#parried > 0, weapon .. ": blow " .. i .. " can be parried")
		assert(held == "Blocked" or held == "Parry", weapon .. ": the guard stops blow " .. i .. ", " .. held)
	end
	print(weapon, table.concat(line, "; "))
end
-- A heavy blow against the parry key pressed too early: a parry close to the blow, before that a block, never a hole between the two.
-- And whoever parries owns the next blow: the other one is still held when it lands.
for _, weapon in WEAPONS.All do
	if WEAPONS[weapon].Creature or not BOX.Strings[weapon] then continue end
	local seen, sure = {}, nil
	for lead = 16, 1, -1 do
		local a, b = pair("Sword", 3.2) -- the striker, always the same; the one who answers holds the weapon
		ss:FindFirstChild("CombatEquip").OnInvoke(b, weapon)
		combat("set", b, { immuneUntil = 0 })
		local heavy = MS.forWeapon(WEAPONS.Sword)
		local hit = MS.clip("Sword", WEAPONS.Sword, heavy, MS.move(heavy, "Heavy", 1)).marks.HitStart
		combat("attack", a, "Heavy")
		local what, up, struck
		run(2, function()
			root(a).CFrame = CFrame.lookAt(Vector3.new(0, 3, 0), Vector3.new(0, 3, -9)) root(b).CFrame = CFrame.lookAt(Vector3.new(0, 3, -3.2), Vector3.new(0, 3, 0))
			local i = combat("info", a)
			if not up and i.state == "windup" and hit - i.frame <= lead then up = true combat("block", b, true) end
			for _, l in logs do if not what and (l[1] == "Parry" or l[1] == "Blocked" or l[1] == "Hit") then what = l[1] end end
			if what == "Parry" and sure == nil then
				combat("block", b, false)
				if combat("info", b).state == "idle" then combat("attack", b, "Light") end
				if combat("info", b).state == "active" then sure = i.state == "stunned" end
			end
		end)
		table.insert(seen, what or "nothing")
	end
	local line = table.concat(seen, " ")
	assert(not string.find(line, "Hit") and not string.find(line, "nothing"), weapon .. ": a hole in the guard against a heavy: " .. line)
	assert(string.find(line, "Parry"), weapon .. ": a heavy can be parried")
	assert(sure, weapon .. ": the parry earns a blow")
end
for _, l in logs do assert(l[1] ~= "Box") end -- nothing is sent unless an admin asked to see it
print("spam: all ok")
