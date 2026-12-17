local plr = game:GetService("Players").LocalPlayer
local function show(txt)
	local g = plr.PlayerGui:FindFirstChild("PerfGui") or Instance.new("ScreenGui")
	g.Name = "PerfGui"; g.ResetOnSpawn = false; g.DisplayOrder = 1000; g.Enabled = true; g.Parent = plr.PlayerGui
	local lb = g:FindFirstChild("L") or Instance.new("TextLabel")
	lb.Name = "L"; lb.Size = UDim2.fromOffset(980, 420); lb.Position = UDim2.fromOffset(10, 40)
	lb.BackgroundColor3 = Color3.new(0, 0, 0); lb.BackgroundTransparency = 0.15; lb.TextColor3 = Color3.new(1, 1, 1)
	lb.TextSize = 14; lb.Font = Enum.Font.Code; lb.TextWrapped = true
	lb.TextXAlignment = Enum.TextXAlignment.Left; lb.TextYAlignment = Enum.TextYAlignment.Top; lb.Parent = g
	lb.Text = txt; lb.Visible = true
	print(txt)
end
local ok, err = pcall(function()
-- Gate crossing test (Play client): walks through a city gate and back out, logging the hop.
local RS, CS = game:GetService("RunService"), game:GetService("CollectionService")
local char = plr.Character
local hum, hrp = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
local CITY = _G.GATECITY or "Auramvale"
local lines = { "GATE TEST " .. CITY }
local pg = plr.PlayerGui:FindFirstChild("PerfGui") if pg then pg.Enabled = false end
hrp.CFrame = CFrame.new(_G.GATEAT or Vector3.new(-3780, 260, -1550))
task.wait(8)
local best, bd
for _, t in ipairs(CS:GetTagged("CityGateEntry")) do
	if t:IsA("BasePart") and t:GetAttribute("City") == CITY then
		local d = (t.Position - hrp.Position).Magnitude
		if not bd or d < bd then best, bd = t, d end
	end
end
if not best then show("GATE TEST: no streamed entry trigger for " .. CITY) return end
local shells = workspace:FindFirstChild("ElysiumMap") and workspace.ElysiumMap:FindFirstChild("CityShells")
local shell = shells and shells:FindFirstChild(CITY)
local center = (shell and shell:IsA("Model")) and shell:GetBoundingBox().Position or (_G.GATEAT or Vector3.new(-3780, 260, -1550))
local out = (best.Position - center) * Vector3.new(1, 0, 1)
out = out.Unit
local params = RaycastParams.new() params.FilterType = Enum.RaycastFilterType.Exclude params.FilterDescendantsInstances = { char }
local function groundY(p) local h = workspace:Raycast(p + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), params) return h and h.Position.Y or p.Y end
local start = best.Position + out * 40
start = Vector3.new(start.X, groundY(start) + 3.2, start.Z)
hrp.CFrame = CFrame.lookAt(start, start - out)
hrp.AssemblyLinearVelocity = Vector3.zero
task.wait(3)
local function walkThrough(target, secs, label)
	local hopped, last, info = false, hrp.Position, ""
	local camLast = workspace.CurrentCamera.CFrame.Position
	local t0 = os.clock()
	local maxDt, afterY, hopY, hopT = 0, nil, nil, nil
	local conn = RS.Heartbeat:Connect(function(dt)
		local p = hrp.Position
		local cp = workspace.CurrentCamera.CFrame.Position
		if (p - last).Magnitude > 100 then
			hopped = true
			hopY, hopT = p.Y, os.clock()
			local camJump = (cp - camLast) - (p - last)
			info = string.format("hop at %.1fs: moved %.0f studs, camera off by %.1f studs, frame %.0f ms", os.clock() - t0, (p - last).Magnitude, camJump.Magnitude, dt * 1000)
		end
		if hopT and os.clock() - hopT < 1.5 then
			maxDt = math.max(maxDt, dt)
			afterY = math.min(afterY or p.Y, p.Y)
		end
		last, camLast = p, cp
	end)
	hum:MoveTo(target)
	local stop = os.clock() + secs
	while os.clock() < stop do
		task.wait(0.25)
		if (hrp.Position - target).Magnitude < 3 then hum:MoveTo(hrp.Position + hrp.CFrame.LookVector * 20) end
	end
	conn:Disconnect()
	table.insert(lines, label .. ": " .. (hopped and info or "NO HOP"))
	if hopped then table.insert(lines, string.format("   worst frame in 1.5 s after: %.0f ms; lowest point %.1f studs below arrival", maxDt * 1000, hopY - (afterY or hopY))) end
	return hopped
end
local inGone = walkThrough(best.Position - out * 30, 7, "IN")
if inGone then
	local look = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = look.Unit
	hum:MoveTo(hrp.Position + look * 26)
	task.wait(3)
	local exitPos = hrp.Position - look * 26
	walkThrough(exitPos - look * 30, 7, "OUT")
end
task.wait(9)
local cg = plr.PlayerGui:FindFirstChild("CityGates")
if cg then
	for _, l in ipairs(cg:GetChildren()) do
		if l:IsA("TextLabel") and l.Text ~= "" then
			local h = l:FindFirstChildOfClass("UIStroke")
			table.insert(lines, string.format("label '%s' text %.2f halo %s", string.sub(l.Text, 1, 30), l.TextTransparency, h and string.format("%.2f", h.Transparency) or "-"))
		end
	end
end
show(table.concat(lines, "\n"))
end)
if not ok then show("ERROR " .. tostring(err)) end
