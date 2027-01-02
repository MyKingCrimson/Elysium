-- Elysium: who makes the server's answer late? Step 1 of 2, in Play on the SERVER. Puts up a bare echo that answers at once and measures the server's own beat for 20 s. Nothing is saved; the echo goes away by itself.
local Run = game:GetService("RunService")
local echo = Instance.new("RemoteEvent")
echo.Name = "AnswerCheck"
echo.OnServerEvent:Connect(function(player, n) echo:FireClient(player, n) end)
echo.Parent = game:GetService("ReplicatedStorage")
task.spawn(function()
	local beats, longest, sum = 0, 0, 0
	local con = Run.Heartbeat:Connect(function(dt) beats += 1 sum += dt longest = math.max(longest, dt) end)
	task.wait(20)
	con:Disconnect()
	echo:SetAttribute("Beat", ("server: %.1f beats a second, longest %.0f ms"):format(beats / sum, longest * 1000))
	task.wait(30)
	echo:Destroy()
end)
return "echo is up, lag switch AnimConfig.Net.SimPing = " .. tostring(require(game:GetService("ReplicatedStorage").AnimConfig).Net.SimPing)
