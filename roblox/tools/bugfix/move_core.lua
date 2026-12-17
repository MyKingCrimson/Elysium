-- Play mode, client: moves the own character (root anchored, stepped along the ground) and
-- records frame times; shows fps, hitches with where they happened, grass timings and errors.
local RS, Stats, LogService = game:GetService("RunService"), game:GetService("Stats"), game:GetService("LogService")
local plr = game:GetService("Players").LocalPlayer
local char = plr.Character
local root = char and char:FindFirstChild("HumanoidRootPart")
local g = plr.PlayerGui:FindFirstChild("PerfGui") or Instance.new("ScreenGui")
g.Name = "PerfGui"; g.ResetOnSpawn = false; g.DisplayOrder = 1000; g.Parent = plr.PlayerGui
local lb = g:FindFirstChild("L") or Instance.new("TextLabel")
lb.Name = "L"; lb.Size = UDim2.fromOffset(980, 600); lb.Position = UDim2.fromOffset(10, 40)
lb.BackgroundColor3 = Color3.new(0, 0, 0); lb.BackgroundTransparency = 0.15; lb.TextColor3 = Color3.new(1, 1, 1)
lb.TextSize = 14; lb.Font = Enum.Font.Code; lb.TextWrapped = true
lb.TextXAlignment = Enum.TextXAlignment.Left; lb.TextYAlignment = Enum.TextYAlignment.Top; lb.Parent = g
lb.Visible = false
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { char }
local function ground(p)
	local hit = workspace:Raycast(Vector3.new(p.X, p.Y + 300, p.Z), Vector3.new(0, -900, 0), params)
	return hit and hit.Position.Y + 3 or p.Y
end
local CFG = _G.MOVE or {}
if CFG.start then
	root.Anchored = true
	root.CFrame = CFrame.new(CFG.start.X, ground(CFG.start), CFG.start.Z)
	task.wait(CFG.settle or 8)
end
root.Anchored = true
local cg = workspace:FindFirstChild("ClientGrass")
local dts, hitches, t0, ang = {}, {}, os.clock(), 0
local sums = { StepMs = 0, PlanMs = 0, ShowMs = 0 }
local con = RS.Heartbeat:Connect(function(dt)
	dts[#dts + 1] = dt
	local p = root.Position
	if dt > 0.035 then hitches[#hitches + 1] = string.format("%.0f@%.0f,%.0f", dt * 1000, p.X, p.Z) end
	local dir
	if CFG.target then
		local d = (CFG.target - p) * Vector3.new(1, 0, 1)
		dir = d.Magnitude > 5 and d.Unit or Vector3.xAxis
	else -- circle
		ang += dt * (CFG.speed or 16) / (CFG.radius or 60)
		dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
	end
	local np = p + dir * (CFG.speed or 16) * math.min(dt, 0.1)
	root.CFrame = CFrame.lookAt(Vector3.new(np.X, ground(np), np.Z), Vector3.new(np.X, ground(np), np.Z) + dir)
	if cg then for k in pairs(sums) do sums[k] += (cg:GetAttribute(k) or 0) end end
end)
task.wait(CFG.secs or 20)
con:Disconnect()
root.Anchored = false
local n = #dts
table.sort(dts)
local sum = 0
for _, d in ipairs(dts) do sum += d end
local avg = sum / math.max(n, 1)
local lines = {
	string.format("MOVE %s speed %d  %ds  fps %.1f  avg %.1f ms  p99 %.1f  max %.1f  hitches>35ms %d", CFG.name or "?", CFG.speed or 16, CFG.secs or 20, 1 / avg, avg * 1000, (dts[math.max(1, math.floor(n * 0.99))] or 0) * 1000, (dts[n] or 0) * 1000, #hitches),
	string.format("grass avg ms: step %.2f plan %.2f show %.2f", sums.StepMs / math.max(n, 1), sums.PlanMs / math.max(n, 1), sums.ShowMs / math.max(n, 1)),
	"hitches (ms@x,z): " .. table.concat(hitches, "  ", 1, math.min(#hitches, 40)),
	string.format("mem %.0f MB  instances %d  recv %.1f KB/s", Stats:GetTotalMemoryUsageMb(), Stats.InstanceCount, Stats.DataReceiveKbps),
	"-- client errors --",
}
local seen = {}
for _, e in ipairs(LogService:GetLogHistory()) do
	if e.messageType == Enum.MessageType.MessageError then
		local k = string.sub(e.message, 1, 150)
		if not seen[k] and not k:find("loadstring") then seen[k] = true; lines[#lines + 1] = k end
	end
end
local txt = table.concat(lines, "\n")
print(txt)
lb.Text = txt; lb.Visible = true
