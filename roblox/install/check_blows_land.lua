-- Elysium: do blows do damage, and does a guard hold? Run in Play on the SERVER, sword drawn, on flat open ground with nobody near. About 40 s, nothing is saved.
-- Good: every "strikes" line says damage above 0 (sword 8), "behind" says 0, the guarded blow takes about a fifth of the open one.
-- Before install_close_blows.lua: 0 at about 1 stud and nearer.
local SS = game:GetService("ServerStorage")
local hook, spawn = SS.CombatTest, SS.SpawnDummy
local player = game:GetService("Players"):GetPlayers()[1]
local char = player.Character
local root, hum = char.HumanoidRootPart, char.Humanoid
local home = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(root.Orientation.Y), 0)
local out = { "weapon " .. tostring(char:GetAttribute("Weapon")) }

local function place(ahead) -- a standing target `ahead` studs in front (below 0: behind), looking at the player
	char:PivotTo(home)
	local at = (home * CFrame.new(0, 0, -ahead)).Position
	local m = spawn:Invoke(at, { mode = "passive", weapon = "Sword", respawn = false })
	m:PivotTo(CFrame.lookAt(at, at - home.LookVector * math.sign(ahead)))
	m.HumanoidRootPart.Anchored = true
	task.wait(0.4)
	char:PivotTo(home)
	task.wait(0.2)
	return m
end

for _, ahead in { 3, 1.5, 1, 0.5, -2 } do
	local m = place(ahead)
	local target, blows, near = m.Humanoid, {}, math.huge
	for _ = 1, 2 do
		local before = target.Health
		local went = hook:Invoke("attack", char, "Light")
		for _ = 1, 24 do
			task.wait(0.05)
			near = math.min(near, ((m.HumanoidRootPart.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude)
		end
		table.insert(blows, if went then ("%.1f"):format(before - target.Health) else "no blow")
		char:PivotTo(home)
		task.wait(0.8)
	end
	table.insert(out, ("%s %.1f studs (nearest %.1f): damage %s"):format(if ahead > 0 then "strikes at" else "behind, at", math.abs(ahead), near, table.concat(blows, ", ")))
	m:Destroy()
end

for _, guard in { false, true } do
	local m = place(3)
	if guard then hook:Invoke("block", char, true) task.wait(1) end
	local before = hum.Health
	hook:Invoke("attack", m, "Light")
	task.wait(1.2)
	table.insert(out, ("struck %s: lost %.1f, server says blocking = %s"):format(if guard then "with the guard up" else "without a guard", before - hum.Health, tostring(hook:Invoke("info", char).blocking)))
	if guard then hook:Invoke("block", char, false) end
	m:Destroy()
	task.wait(0.5)
end
return table.concat(out, "\n")
