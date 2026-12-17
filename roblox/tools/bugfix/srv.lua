-- Play mode, SERVER command bar: server frame times for 15 s, unique errors and warnings, shown in a label.
local RS, LogService, Stats = game:GetService("RunService"), game:GetService("LogService"), game:GetService("Stats")
local dts, hitches, t0 = {}, {}, os.clock()
local con = RS.Heartbeat:Connect(function(dt)
	dts[#dts + 1] = dt
	if dt > 0.05 then hitches[#hitches + 1] = string.format("%.0f@%.1f", dt * 1000, os.clock() - t0) end
end)
task.wait(15)
con:Disconnect()
table.sort(dts)
local s = 0
for _, d in ipairs(dts) do s += d end
local lines = { string.format("SERVER 15s heartbeat %.1f Hz  p99 %.1f ms  max %.1f ms  hitches>50ms %d  instances %d  send %.1f KB/s", #dts / 15, (dts[math.floor(#dts * 0.99)] or 0) * 1000, (dts[#dts] or 0) * 1000, #hitches, Stats.InstanceCount, Stats.DataSendKbps),
	"hitches: " .. table.concat(hitches, " ", 1, math.min(#hitches, 20)), "-- server errors / warnings --" }
local seen = {}
for _, e in ipairs(LogService:GetLogHistory()) do
	local t = e.messageType
	if t == Enum.MessageType.MessageError or t == Enum.MessageType.MessageWarning then
		local k = (t == Enum.MessageType.MessageError and "E " or "W ") .. string.sub(e.message, 1, 160)
		if not seen[k] and not k:find("loadstring") then seen[k] = true; lines[#lines + 1] = k end
	end
end
local txt = table.concat(lines, "\n")
print(txt)
_G.SRVTXT = txt
local p = game:GetService("Players"):GetPlayers()[1]
if p then
	local g = Instance.new("ScreenGui"); g.Name = "SrvGui"; g.DisplayOrder = 1001; g.ResetOnSpawn = false
	local lb = Instance.new("TextLabel"); lb.Size = UDim2.fromOffset(1000, 620); lb.Position = UDim2.fromOffset(10, 40)
	lb.BackgroundColor3 = Color3.new(0.1, 0, 0); lb.TextColor3 = Color3.new(1, 1, 1); lb.TextSize = 13; lb.Font = Enum.Font.Code
	lb.TextWrapped = true; lb.TextXAlignment = Enum.TextXAlignment.Left; lb.TextYAlignment = Enum.TextYAlignment.Top
	lb.Text = txt; lb.Parent = g; g.Parent = p.PlayerGui
end
