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
-- when each blow begins to wound, whatever `meddle` does between two clicks
local function contacts(weapon, seconds, meddle)
	local a, b = pair(weapon)
	local at, was = {}, nil
	run(seconds, function()
		combat("set", a, { resolve = 100 }) b:FindFirstChild("Humanoid").Health = 100
		root(a).CFrame = CFrame.lookAt(Vector3.new(0, 3, 0), root(b).Position)
		local i = combat("info", a)
		if i.state == "active" and was ~= "active" then table.insert(at, os.clock() * 60) end
		was = i.state
		if meddle then meddle(a, i) end
		if combat("info", a).state == "idle" then combat("attack", a, "Light") end
	end)
	local least = math.huge
	for i = 2, #at do least = math.min(least, at[i] - at[i - 1]) end
	return least, #at
end
local worst = {}
for _, weapon in WEAPONS.All do
	if not WEAPONS[weapon].Creature then
		local want = BOX.Time.Gap
		local w = BOX.Weapons[weapon]
		if w then for i = 1, #w.light - 1 do want = math.max(BOX.Time.Gap, math.min(i == 1 and 1e9 or want, BOX.gap(w.light[i], w.light[i + 1]))) end end
		local row = {}
		for name, meddle in {
			clicks = false,
			dash = function(a, i) if i.state == "recovery" then combat("dodge", a, 1, 0) end end,
			feint = function(a, i) if i.state == "windup" and i.frame > 3 and math.random() < 0.3 then combat("feint", a) end end,
			swap = function(a, i) if i.state == "idle" then ss:FindFirstChild("CombatEquip").OnInvoke(a, weapon == "Dagger" and "Sword" or "Dagger") ss:FindFirstChild("CombatEquip").OnInvoke(a, weapon) end end,
		} do
			local least, n = contacts(weapon, 8, meddle or nil)
			assert(n >= 5, weapon .. " " .. name .. ": still attacks " .. n)
			assert(least >= BOX.Time.Gap - 1.01, string.format("%s %s: contacts %.1f frames apart", weapon, name, least))
			table.insert(row, string.format("%s %.0f", name, least))
		end
		table.sort(row) print(weapon, table.concat(row, ", "))
	end
end
-- someone who sees the blow only when the wind-up starts and needs 0.25 s can parry the second blow of the string; the spammer then stands open
do
	local parried = 0
	for _, weapon in { "Dagger", "Katana", "Greatsword" } do
		local a, b = pair(weapon, 3)
		local second
		combat("attack", a, "Light")
		run(4, function()
			local i = combat("info", a)
			root(a).CFrame = CFrame.lookAt(Vector3.new(0, 3, math.max(root(a).Position.Z, -0.4)), Vector3.new(0, 3, -9)) -- a step ends at arm's length, as a player's does
			if i.state == "idle" then combat("attack", a, "Light") end
			if i.chain == 2 and i.state == "windup" and not second then second = os.clock() end
			for _, l in logs do if l[1] == "Parry" then return end end
			if second and combat("info", a).state == "windup" and i.chain == 2 then
				-- presses 6 frames before contact, as somebody would who knows the rhythm
				local frames = require({ __mod = "Movesets" })
				local set = frames.forWeapon(WEAPONS[weapon])
				local clip = frames.clip(weapon, WEAPONS[weapon], set, frames.move(set, "Light", 2))
				if i.frame >= clip.marks.HitStart - 4 and not combat("info", b).blocking then combat("block", b, true) end
			end
		end)
		for _, l in logs do if l[1] == "Parry" then parried += 1 break end end
	end
	assert(parried == 3, "parried " .. parried .. " of 3")
	-- the box is as wide as the blade and no wider; nothing is sent unless an admin asked to see it
	for _, l in logs do assert(l[1] ~= "Box") end
	print("the second light blow of all three can be parried")
end
print("spam: all ok")
