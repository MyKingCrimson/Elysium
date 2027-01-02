-- The breath of a creature (BreathFX), at every quality level: does it start, keep to its limits, stop at once when told, and clean up?
local M, StrikeFX, BreathFX, DATA, Theme, makeDrake = ...
local vec = M.vec
local ws, me = M.env.workspace, M.service("Players").LocalPlayer
local now = 100
local beat = M.service("RunService").Heartbeat
local remote = M.new("RemoteEvent")
remote.Name = "CombatRemote"
remote.OnClientEvent = M.signal()
remote.Parent = M.service("ReplicatedStorage")
ws.CurrentCamera.CFrame = M.CFrame.lookAt(vec(20, 12, 45), vec(20, 3, 0))
StrikeFX.start()
BreathFX.start()
me:SetAttribute("Quality", 3)
local drake = makeDrake(function() return now end)

local thrown = 0
M.onEmit(function(_, n) thrown += n end)
local worst = {}
local function go(seconds, dt)
	for _ = 1, math.ceil(seconds / dt) do
		now += dt
		M.set(now)
		drake.move()
		beat:fire(dt)
		assert(#M.errors == 0, tostring(M.errors[1]))
		local q = me:GetAttribute("Quality")
		local s = BreathFX.stats()
		assert(s.breaths <= DATA.Breaths[q] and s.ice <= DATA.Rows.frost.Ice.Count[q], "over the limit")
		local beams = 0
		for _, d in ws:GetDescendants() do if d.ClassName == "Beam" and d.Enabled then beams += 1 end end
		worst.beams, worst.ice = math.max(worst.beams or 0, beams), math.max(worst.ice or 0, s.ice)
	end
end
go(12, 1 / 20) -- the image warm-up

for q = 0, 3 do
	me:SetAttribute("Quality", q)
	for _, kind in { "fire", "frost" } do
		for _, dt in { 1 / 60, 1 / 20 } do
			worst, thrown = {}, 0
			drake.breathe(kind)
			go(0.5, dt)
			assert(BreathFX.stats().breaths == 1 and thrown > 0, kind .. " did not start at level " .. q)
			go(1.7, dt)
			local blown = thrown
			assert(worst.beams > 2, kind .. " left no mark on the ground: " .. worst.beams)
			assert(kind == "fire" or worst.ice >= DATA.Rows.frost.Ice.Count[q] * 0.5, "hardly any ice: " .. worst.ice)
			go(12, dt)
			local s = BreathFX.stats()
			assert(s.breaths == 0 and s.ice == 0 and StrikeFX.stats().effects == 0, kind .. " left something behind")
			print(string.format("level %d %s at %d fps: %d particles in 2.2 s, at most %d ground beams, %d ice points", q, kind, 1 / dt, blown, worst.beams, worst.ice))
		end
	end
end

-- he is killed in the middle of it: the breath ends at once
drake.breathe("fire")
go(0.6, 1 / 60)
drake.stop()
go(0.1, 1 / 60)
local before = thrown
drake.model:FindFirstChild("HumanoidRootPart") -- the ground may still burn; nothing may come out of the mouth
M.onEmit(function(e) assert(not e.Name:find("Flame") and not e.Name:find("Heart") and not e.Name:find("Roll"), "still breathing after the stop: " .. e.Name) end)
go(3, 1 / 60)
M.onEmit(function(_, n) thrown += n end)
go(10, 1 / 60)
assert(BreathFX.stats().breaths == 0, "a stopped breath never ended")

-- a second breath while the ground of the first still burns, another kind, and a body that is taken away in the middle
drake.breathe("fire")
go(2.3, 1 / 60)
drake.breathe("frost")
go(1, 1 / 60)
assert(BreathFX.stats().breaths == 2, "the second breath was not drawn")
drake.model:Destroy()
go(14, 1 / 60)
assert(BreathFX.stats().breaths == 0 and BreathFX.stats().ice == 0, "a removed creature left its breath behind")
drake.model:RemoveTag(DATA.Tag)

-- too far away, unknown kind
drake = makeDrake(function() return now end)
drake.breathe("acid")
go(0.2, 1 / 60)
assert(BreathFX.stats().breaths == 0, "an unknown breath was drawn")
ws.CurrentCamera.CFrame = M.CFrame.lookAt(vec(900, 12, 45), vec(20, 3, 0))
drake.breathe("fire")
go(0.2, 1 / 60)
assert(BreathFX.stats().breaths == 0, "a breath out of sight was drawn")
ws.CurrentCamera.CFrame = M.CFrame.lookAt(vec(20, 12, 45), vec(20, 3, 0))

-- the whole thing stopped in the middle
drake.breathe("frost")
go(1.2, 1 / 60)
StrikeFX.stop()
BreathFX.stop()
assert(#M.errors == 0, tostring(M.errors[1]))
print("BREATH PASSED")
