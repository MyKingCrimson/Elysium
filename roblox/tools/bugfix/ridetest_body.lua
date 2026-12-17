-- Dismount test (Play client): stable horse, ride at a gallop, get off, watch the landing.
local RS, CS, RepS = game:GetService("RunService"), game:GetService("CollectionService"), game:GetService("ReplicatedStorage")
local char = plr.Character
local hum, hrp = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
local lines = { "DISMOUNT TEST" }
local pg = plr.PlayerGui:FindFirstChild("PerfGui") if pg then pg.Enabled = false end
-- open road outside the Auramvale gate, facing away from the city
do
	hrp.CFrame = CFrame.new(_G.GATEAT or Vector3.new(-3780, 260, -1550))
	task.wait(6)
	local best, bd
	for _, t in ipairs(CS:GetTagged("CityGateEntry")) do
		if t:IsA("BasePart") and t:GetAttribute("City") == "Auramvale" then
			local d = (t.Position - hrp.Position).Magnitude
			if not bd or d < bd then best, bd = t, d end
		end
	end
	if best then
		local out = ((best.Position - (_G.GATEAT or Vector3.new(-3780, 260, -1550))) * Vector3.new(1, 0, 1)).Unit
		local p = best.Position + out * 70
		local params = RaycastParams.new() params.FilterType = Enum.RaycastFilterType.Exclude params.FilterDescendantsInstances = { char }
		local h = workspace:Raycast(p + Vector3.new(0, 80, 0), Vector3.new(0, -250, 0), params)
		p = Vector3.new(p.X, (h and h.Position.Y or p.Y) + 3.5, p.Z)
		hrp.CFrame = CFrame.lookAt(p, p + out)
		table.insert(lines, "start on road " .. tostring(Vector3.new(math.floor(p.X), math.floor(p.Y), math.floor(p.Z))))
		task.wait(3)
	end
end
if not hum.SeatPart then
	local r = RepS.AdminRemote:InvokeServer("GiveHorse", {})
	table.insert(lines, "give: " .. tostring(r and r.msg))
	task.wait(1.6)
	RepS.MountRemote:FireServer("Summon")
	task.wait(5)
	local horse, hd
	for _, h in ipairs(CS:GetTagged("ElysiumHorse")) do
		local d = (h:GetPivot().Position - hrp.Position).Magnitude
		if not hd or d < hd then horse, hd = h, d end
	end
	if not horse then show("DISMOUNT TEST: no horse came") return end
	horse:PivotTo(CFrame.lookAt(hrp.Position + hrp.CFrame.RightVector * 5, hrp.Position + hrp.CFrame.RightVector * 5 + hrp.CFrame.LookVector))
	task.wait(1)
	hrp.CFrame = horse:GetPivot() * CFrame.new(-4, 0, 0)
	task.wait(1)
	local prompt = horse:FindFirstChild("RidePrompt", true)
	if prompt then prompt:InputHoldBegin() task.wait((prompt.HoldDuration or 0) + 0.2) prompt:InputHoldEnd() end
	task.wait(2)
end
if not hum.SeatPart then show(table.concat(lines, "\n") .. "\ncould not mount") return end
local horse = hum.SeatPart.Parent
local hroot = horse:FindFirstChild("HumanoidRootPart")
for run = 1, (_G.RUNS or 2) do
	if not hum.SeatPart then
		hrp.CFrame = horse:GetPivot() * CFrame.new(-4, 0, 0)
		task.wait(0.5)
		local prompt = horse:FindFirstChild("RidePrompt", true)
		if prompt then prompt:InputHoldBegin() task.wait((prompt.HoldDuration or 0) + 0.2) prompt:InputHoldEnd() end
		task.wait(1.5)
	end
	if not hum.SeatPart then table.insert(lines, "run " .. run .. ": not mounted") break end
	plr:SetAttribute("TestGallop", true)
	plr:SetAttribute("TestMove", Vector3.new(0, 0, -1))
	task.wait(6)
	local speed = (hroot.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	hum.Sit = false
	hum.Jump = true
	plr:SetAttribute("TestMove", nil)
	plr:SetAttribute("TestGallop", false)
	local maxV, maxSpin, maxUp, minDist, maxDist = 0, 0, 0, math.huge, 0
	local y0 = hrp.Position.Y
	local t0 = os.clock()
	while os.clock() - t0 < 2.5 do
		RS.Heartbeat:Wait()
		local v = hrp.AssemblyLinearVelocity
		if os.clock() - t0 > 0.05 then
			maxV = math.max(maxV, v.Magnitude)
			maxSpin = math.max(maxSpin, hrp.AssemblyAngularVelocity.Magnitude)
			maxUp = math.max(maxUp, hrp.Position.Y - y0)
		end
		local d = (hrp.Position - hroot.Position).Magnitude
		minDist, maxDist = math.min(minDist, d), math.max(maxDist, d)
	end
	table.insert(lines, string.format("run %d: horse %.0f studs/s -> rider max speed %.1f, max spin %.1f rad/s, rose %.1f studs, distance to horse %.1f..%.1f, state %s, upright %.2f",
		run, speed, maxV, maxSpin, maxUp, minDist, maxDist, hum:GetState().Name, hrp.CFrame.UpVector.Y))
	task.wait(1)
end
show(table.concat(lines, "\n"))
