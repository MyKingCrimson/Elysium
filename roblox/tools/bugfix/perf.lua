-- Play mode, client command bar: errors seen so far + 20 s of frame times. Shown in a PlayerGui label.
local RS, Stats, LogService = game:GetService("RunService"), game:GetService("Stats"), game:GetService("LogService")
local plr = game:GetService("Players").LocalPlayer
local secs = _G.PERF_SECS or 20
local g = plr.PlayerGui:FindFirstChild("PerfGui") or Instance.new("ScreenGui")
g.Name = "PerfGui"; g.ResetOnSpawn = false; g.DisplayOrder = 1000; g.Parent = plr.PlayerGui
local lb = g:FindFirstChild("L") or Instance.new("TextLabel")
lb.Name = "L"; lb.Size = UDim2.fromOffset(980, 600); lb.Position = UDim2.fromOffset(10, 40)
lb.BackgroundColor3 = Color3.new(0, 0, 0); lb.BackgroundTransparency = 0.15; lb.TextColor3 = Color3.new(1, 1, 1)
lb.TextSize = 14; lb.Font = Enum.Font.Code; lb.TextWrapped = true
lb.TextXAlignment = Enum.TextXAlignment.Left; lb.TextYAlignment = Enum.TextYAlignment.Top; lb.Parent = g
lb.Text = "measuring " .. secs .. " s ..."; lb.Visible = false -- hidden while measuring
local dts, hitches, t0 = {}, {}, os.clock()
local con = RS.RenderStepped:Connect(function(dt)
	dts[#dts + 1] = dt
	if dt > 0.035 then hitches[#hitches + 1] = string.format("%.1f@%.1fs", dt * 1000, os.clock() - t0) end
end)
task.wait(secs)
con:Disconnect()
table.sort(dts)
local sum = 0
for _, d in ipairs(dts) do sum += d end
local avg = sum / math.max(#dts, 1)
local p99 = dts[math.max(1, math.floor(#dts * 0.99))] or 0
local lines = {
	string.format("PERF %ds  fps %.1f  avg %.1f ms  p99 %.1f ms  max %.1f ms  hitches>35ms %d", secs, 1 / avg, avg * 1000, p99 * 1000, (dts[#dts] or 0) * 1000, #hitches),
	"hitches: " .. table.concat(hitches, " ", 1, math.min(#hitches, 30)),
	string.format("mem %.0f MB  instances %d  parts(ws) ~%d  ping %.0f ms  recv %.1f KB/s  send %.1f KB/s",
		Stats:GetTotalMemoryUsageMb(), Stats.InstanceCount, #workspace:GetDescendants(), plr:GetNetworkPing() * 1000, Stats.DataReceiveKbps, Stats.DataSendKbps),
	"-- errors/warnings (unique, newest last) --",
}
local seen, errs = {}, {}
for _, e in ipairs(LogService:GetLogHistory()) do
	if e.messageType == Enum.MessageType.MessageError or (_G.PERF_WARN and e.messageType == Enum.MessageType.MessageWarning) then
		local k = string.sub(e.message, 1, 150)
		if not seen[k] then seen[k] = true; errs[#errs + 1] = k end
	end
end
for i = math.max(1, #errs - 24), #errs do lines[#lines + 1] = errs[i] end
local txt = table.concat(lines, "\n")
print(txt)
lb.Text = txt; lb.Visible = true
