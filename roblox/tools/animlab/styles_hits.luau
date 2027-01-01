-- CombatServer itself with the blows of WeaponStyles: does every one of them reach somebody who stands still, from how far, and does a critical of two
-- strikes wound twice? The attacker walks as the server lets him (lead, side step). python3 styles_hits.py LUAU
require({ __mod = "CombatServer" })
for _, m in table.clone(workspace.kids) do m:Destroy() end
local combat = ss:FindFirstChild("CombatTest").OnInvoke
local WEAPONS, MS = require({ __mod = "WeaponData" }), require({ __mod = "Movesets" })
local function root(m) return m:FindFirstChild("HumanoidRootPart") end
local weapon = ARGS[1]
local wdef = WEAPONS[weapon]
local set = MS.forWeapon(wdef)
-- the frames (counted from the start of the move) at which the struck one lost health
local function strike(slot, want, far)
	for _, m in table.clone(workspace.kids) do m:Destroy() end table.clear(logs)
	local a, b = combat("spawn", Vector3.new(0, 3, 0), { weapon = weapon }), combat("spawn", Vector3.new(0, 3, -far), { weapon = "Sword" })
	combat("set", a, { immuneUntil = 0 }) combat("set", b, { immuneUntil = 0 })
	local there = Vector3.new(0, 3, -far)
	root(a).CFrame = CFrame.lookAt(root(a).Position, there)
	local at, near, aside, began, done = {}, math.huge, 0, nil, false
	run(12, function()
		if done then return end
		local hum, i = b:FindFirstChild("Humanoid"), combat("info", a)
		local now = slot ~= "Light" and began or i.chain == want
		if hum.Health < 100 and now and began then table.insert(at, math.floor((os.clock() - began) * 60 + 0.5)) end
		hum.Health = 100
		combat("set", b, { resolve = 100, poise = 100, state = "idle", stunUntil = 0, immuneUntil = 0 }) combat("set", a, { resolve = 100 })
		root(b).CFrame = CFrame.lookAt(there, Vector3.new(0, 3, 0))
		if i.state == "idle" or i.state == "recovery" then
			if began and i.state == "idle" then done = true return end
			if not began and i.state == "idle" or slot == "Light" and (i.chain or 0) < want then
				if i.state == "idle" then root(a).CFrame = CFrame.lookAt(root(a).Position, there) end
				combat("attack", a, slot)
			end
		end
		i = combat("info", a)
		if not began and i.state == "windup" and (slot ~= "Light" or i.chain == want) then began = os.clock() root(a).CFrame = CFrame.lookAt(Vector3.new(0, 3, root(a).Position.Z), there) end -- (where the blows before it have brought him)
		if began then
			local p = root(a).Position
			near, aside = math.min(near, (Vector3.new(p.X, 3, p.Z) - there).Magnitude), math.max(aside, math.abs(p.X))
		end
	end)
	return at, near, aside
end
local bad = false
local function try(slot, want, move)
	local clip, line, misses = MS.clip(weapon, wdef, set, move), {}, 0
	local blows = move.windows and #move.windows or 1
	for _, far in { 2.4, 3.5, 5, 6.5, 8, 10 } do
		local at, near, aside = strike(slot, want, far)
		table.insert(line, string.format("%.1f: %s (%.1f near, %.1f aside)", far, #at > 0 and table.concat(at, "+") or "-", near, aside))
		if far <= 5 and #at ~= blows then misses += 1 end
	end
	bad = bad or misses > 0
	print((misses > 0 and "OFF  " or "ok   ") .. move.id .. " wounds at " .. clip.marks.HitStart .. ".." .. clip.marks.HitEnd .. "  " .. table.concat(line, "  "))
end
for i, move in set.Light do try("Light", i, move) end
try("Heavy", 1, set.Heavy)
try("Skill", 1, set.Skill)
print(bad and "FAILED" or "hits: all ok")
