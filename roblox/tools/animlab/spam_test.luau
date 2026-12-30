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
			local at = contacts(weapon, 7, meddle or nil)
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
-- What can the struck one do? press(i, state of the defender, frames until contact) says when he raises his guard.
local function answer(weapon, blow, press)
	local a, b = pair(weapon, 3)
	combat("set", b, { immuneUntil = 0 })
	combat("attack", a, "Light")
	local set = MS.forWeapon(WEAPONS[weapon])
	local up, first
	run(5, function()
		local i = combat("info", a)
		combat("set", b, { resolve = 100 }) b:FindFirstChild("Humanoid").Health = 100
		root(a).CFrame = CFrame.lookAt(Vector3.new(0, 3, math.max(root(a).Position.Z, -0.4)), Vector3.new(0, 3, -9)) -- a step ends at arm's length, as a player's does
		root(b).CFrame = CFrame.lookAt(Vector3.new(0, 3, -3), Vector3.new(0, 3, 0))
		if first then return end
		if i.state == "idle" then combat("attack", a, "Light") end
		if i.chain == blow and i.state == "windup" and not up then
			local clip = MS.clip(weapon, WEAPONS[weapon], set, MS.move(set, "Light", blow))
			if press(combat("info", b), clip.marks.HitStart - i.frame) then up = true combat("block", b, true) end
		end
		if i.chain == blow and i.state == "recovery" or combat("info", a).state ~= "windup" and up then
			for _, l in logs do if l[1] == "Parry" or l[1] == "Blocked" then first = l[1] end end
		end
	end)
	return first or "struck"
end
for _, weapon in { "Dagger", "Katana", "Greatsword", "Sword", "Rapier", "Mace" } do
	local set = MS.forWeapon(WEAPONS[weapon])
	local opener
	for i = 2, set.Chain do if BOX.opens(weapon, i, set.Chain) then opener = i break end end
	local after = answer(weapon, opener, function(_, left) return left <= 5 end)
	assert(after == "Parry", weapon .. ": the blow after the pause is parried, " .. after)
	local quick
	for i = 2, set.Chain do if not BOX.opens(weapon, i, set.Chain) then quick = i break end end
	local early = answer(weapon, quick, function() return true end)
	local timed = answer(weapon, quick, function(_, left) return left <= 5 end)
	print(weapon, "blow " .. opener .. " after the pause: " .. after, "blow " .. quick .. " inside a string, guard up at once: " .. early .. ", pressed on the beat: " .. timed)
end
for _, l in logs do assert(l[1] ~= "Box") end -- nothing is sent unless an admin asked to see it
print("spam: all ok")
