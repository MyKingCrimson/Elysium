-- Gate exit test (Play client): from inside a city, walks out through the nearest exit trigger.
local RS, CS = game:GetService("RunService"), game:GetService("CollectionService")
local char = plr.Character
local hum, hrp = char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
local lines = { "GATE OUT TEST" }
local best, bd
for _, t in ipairs(CS:GetTagged("CityGateExit")) do
	if t:IsA("BasePart") then
		local d = (t.Position - hrp.Position).Magnitude
		if not bd or d < bd then best, bd = t, d end
	end
end
if not best then show("GATE OUT: no exit trigger streamed") return end
table.insert(lines, string.format("exit %s/%s at %.0f studs, size %s", tostring(best:GetAttribute("City")), tostring(best:GetAttribute("Gate")), bd, tostring(best.Size)))
local inDir = ((hrp.Position - best.Position) * Vector3.new(1, 0, 1))
if inDir.Magnitude < 1 then inDir = -best.CFrame.LookVector * Vector3.new(1, 0, 1) end
inDir = inDir.Unit
local params = RaycastParams.new() params.FilterType = Enum.RaycastFilterType.Exclude params.FilterDescendantsInstances = { char }
local function groundY(p) local h = workspace:Raycast(p + Vector3.new(0, 30, 0), Vector3.new(0, -100, 0), params) return h and h.Position.Y or p.Y end
local start = best.Position + inDir * 18
start = Vector3.new(start.X, groundY(start) + 3.2, start.Z)
hrp.CFrame = CFrame.lookAt(start, start - inDir)
hrp.AssemblyLinearVelocity = Vector3.zero
task.wait(2)
local target = best.Position - inDir * 30
local hopped, last, info, camLast = false, hrp.Position, "", workspace.CurrentCamera.CFrame.Position
local t0, maxDt, hopT, hopY, afterY = os.clock(), 0, nil, nil, nil
local conn = RS.Heartbeat:Connect(function(dt)
	local p, cp = hrp.Position, workspace.CurrentCamera.CFrame.Position
	if (p - last).Magnitude > 100 then
		hopped, hopT, hopY = true, os.clock(), p.Y
		info = string.format("hop at %.1fs: moved %.0f studs, camera off by %.1f, frame %.0f ms", os.clock() - t0, (p - last).Magnitude, ((cp - camLast) - (p - last)).Magnitude, dt * 1000)
	end
	if hopT and os.clock() - hopT < 1.5 then maxDt = math.max(maxDt, dt) afterY = math.min(afterY or p.Y, p.Y) end
	last, camLast = p, cp
end)
hum:MoveTo(target)
local stop = os.clock() + 7
while os.clock() < stop and not hopped do task.wait(0.25) end
task.wait(1.6)
hum:MoveTo(hrp.Position)
conn:Disconnect()
table.insert(lines, "OUT: " .. (hopped and info or ("NO HOP, ended " .. string.format("%.0f", (hrp.Position - best.Position).Magnitude) .. " studs from trigger")))
if hopped then table.insert(lines, string.format("   worst frame 1.5 s after: %.0f ms; lowest %.1f below arrival", maxDt * 1000, hopY - (afterY or hopY))) end
show(table.concat(lines, "\n"))
