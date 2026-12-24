-- Runs CombatServer itself with the FieldKeeper in it: spawning, the three attacks at every distance, block, parry, dodge,
-- its armour, its larger body, how it hunts, 0 health, several at once. The engine is ../animlab/engine.luau.
-- python3 run.py LUAU RIG.json server
require({ __mod = "CombatServer" })
for _, m in table.clone(workspace.kids) do m:Destroy() end -- the training dummy at the spawn
local spawnDummy, combat = ss:FindFirstChild("SpawnDummy").OnInvoke, ss:FindFirstChild("CombatTest").OnInvoke
local HIT = { radius = 1.8, below = 2.7, above = 5.2, back = 0.8 }
local ATTACKS = require({ __mod = "KeeperAttacks" })

local function keeper(mode, x, z) -- as AdminServer spawns it
	local m = spawnDummy(Vector3.new(x or 0, 3, z or 0), { mode = mode or "passive", weapon = "KeeperTendrils", respawn = false, knockdown = false, yields = true, hit = HIT })
	assert(m and m:GetAttribute("Weapon") == "KeeperTendrils")
	return m
end
local function prey(x, z, weapon) return combat("spawn", Vector3.new(x, 3, z), { weapon = weapon or "Sword" }) end
local function hp(m) return m:FindFirstChild("Humanoid").Health end
local function turn(m, at) local r = m:FindFirstChild("HumanoidRootPart") r.CFrame = CFrame.lookAt(r.Position, Vector3.new(at.X, r.Position.Y, at.Z)) end
local function clear() for _, m in table.clone(workspace.kids) do m:Destroy() end table.clear(logs) end
local function sent(what) for _, l in logs do if l[1] == what then return l end end return nil end
local start = ATTACKS.start
local function strike(k, id) -- one chosen attack
	ATTACKS.start = function(kind) if id == "Embrace" then return start("Heavy") end return start(kind, id == "Lash" and "Sweep" or "Lash") end
	assert(combat("attack", k, id == "Embrace" and "Heavy" or "Light"), "it attacks")
	assert(combat("info", k).move == id)
end

-- each attack against someone who stands still: from where to where it wounds, once, for its own damage
for _, id in { "Lash", "Sweep", "Embrace" } do
	local near, far
	for d = 2, 11, 0.25 do
		clear()
		local k, p = keeper(), prey(0, -d)
		turn(k, Vector3.new(0, 3, -50)) strike(k, id) run(3)
		local lost = 100 - hp(p)
		if lost > 0 then near = near or d far = d assert(math.abs(lost - require({ __mod = "WeaponData" }).KeeperTendrils.Attacks[id].damage) < 0.01, id .. " wounds once: " .. lost) end
		assert(combat("info", k).state == "idle", id .. " ends")
	end
	print(string.format("%s: wounds someone %.2f to %.2f studs straight ahead", id, near, far))
	assert(far >= 5 and far <= 9)
end
-- behind it nobody is wounded
for _, id in { "Lash", "Sweep", "Embrace" } do clear() local k, p = keeper(), prey(0, 5) turn(k, Vector3.new(0, 3, -50)) strike(k, id) run(3) assert(hp(p) == 100, id .. " behind") end
-- a guard takes most of it, a parry staggers the Keeper, a dodge avoids it
do
	clear() local k, p = keeper(), prey(0, -4.8) turn(p, Vector3.new()) strike(k, "Lash") combat("block", p, true, true) run(3)
	assert(sent("Blocked") and hp(p) > 95, "blocked: " .. hp(p))
	local hitAt = require({ __mod = "KeeperMotion" }).Moves.Lash.hit[1] / 60
	local parried = false
	for early = 0, 14, 2 do
		clear() local k2, p2 = keeper(), prey(0, -4.8) turn(p2, Vector3.new()) strike(k2, "Lash")
		run(hitAt - early / 60 + 0.05) combat("block", p2, true) run(0.35)
		if sent("Parry") then parried = true assert(hp(p2) == 100 and combat("info", k2).state == "stunned") run(3) assert(combat("info", k2).state == "idle") end
	end
	assert(parried, "can be parried")
	clear() local k3, p3 = keeper(), prey(0, -4.8) turn(p3, Vector3.new()) strike(k3, "Lash") run(hitAt - 0.03) combat("dodge", p3, -1, 0) run(2)
	assert(hp(p3) == 100, "dodged: " .. hp(p3))
end
-- blows on it: they land on its body, wound no limb of the sleeper, never floor it; light ones do not stop the Embrace
do
	clear() limbs = 0
	local k, p = keeper(), prey(0, -4.4, "Greatsword") turn(p, Vector3.new()) turn(k, Vector3.new(0, 3, -50))
	for _ = 1, 6 do combat("attack", p, "Heavy") run(2.2) end
	assert(hp(k) < 100 and limbs == 0, "struck without wounds") 
	for _, l in logs do assert(not (l[1] == "React" and l[2] == k and (l[3] == "knockdown" or l[3] == "downed" or l[3] == "death")), "never floored") end
	clear() k, p = keeper(), prey(0, -4, "Dagger") turn(p, Vector3.new()) turn(k, Vector3.new(0, 3, -50)) strike(k, "Embrace") run(0.15) combat("attack", p, "Light") run(0.6)
	assert(hp(k) < 100 and combat("info", k).move == "Embrace", "a light blow does not stop the Embrace") run(3)
end
-- 0 health: it yields, does nothing more, and is hit no more
do
	clear() local k, p = keeper("bandit"), prey(0, -4.4, "Greatsword") turn(p, Vector3.new()) turn(k, Vector3.new(0, 3, -50)) k:FindFirstChild("Humanoid").Health = 3
	combat("attack", p, "Heavy") run(2.5)
	assert(k:GetAttribute("Yielded") and hp(k) == 1 and k.Parent, "yields") table.clear(logs)
	combat("attack", p, "Heavy") run(12) assert(hp(k) == 1 and k:GetAttribute("CombatPhase") == "dead")
	for _, l in logs do assert(l[2] ~= k, "still after yielding: " .. l[1]) end
	assert(not combat("attack", k, "Light"))
end
-- nobody can hold its arms
do clear() local p = prey(0, 0) assert(ss:FindFirstChild("CombatEquip").OnInvoke(p, "KeeperTendrils") == false) end
-- hunting: it comes, stops at its reach, uses all three attacks, wounds; and gives up when the player is gone
ATTACKS.start = start
do
	clear()
	local char = body(workspace)
	char:FindFirstChild("HumanoidRootPart").CFrame = CFrame.new(0, 3, -20)
	local pl = new("Player", "Tester", nil, { Character = char, CharacterAdded = signal() })
	table.insert(players, pl) services.Players.PlayerAdded:Fire(pl) pl.CharacterAdded:Fire(char)
	local k = keeper("bandit") local hum = char:FindFirstChild("Humanoid")
	local used, hits, closest, worst = {}, 0, 99, 0
	run(180, function()
		if hum.Health < 60 then hum.Health = 100 end
		closest = math.min(closest, (char:FindFirstChild("HumanoidRootPart").Position - k:FindFirstChild("HumanoidRootPart").Position).Magnitude)
	end)
	for _, l in logs do if l[1] == "Swing" then used[l[8].creature] = (used[l[8].creature] or 0) + 1 elseif l[1] == "Hit" and l[2] == char then hits += 1 end end
	print(string.format("hunting a still player for three minutes: Lash %d, Sweep %d, Embrace %d, hits %d, comes to %.1f studs", used.Lash or 0, used.Sweep or 0, used.Embrace or 0, hits, closest))
	assert(used.Lash and used.Sweep and used.Embrace and hits >= (used.Lash + used.Sweep + used.Embrace) * 0.8)
	-- several at once: what the server spends on them
	for i = 1, 7 do keeper("bandit", i * 3 - 12, 6) end
	local c0 = CLOCK() run(20, function() hum.Health = 100 end)
	print(string.format("eight Keepers hunting: %.3f ms a server frame here", (CLOCK() - c0) / 1200 * 1000))
	pl.Character = nil char:Destroy() run(25) table.clear(logs) run(5) assert(not sent("Swing"), "gives up")
end
print("server: all pass")
