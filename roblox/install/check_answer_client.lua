-- Elysium: who makes the server's answer late? Step 2 of 2, in Play on the CLIENT right after check_answer_server.lua. About 22 s, needs no keys.
-- "echo" goes to the server and straight back. Combat's guard takes the same road through CombatServer. Nearly the same: it is the road (Studio itself), not our code. Combat much later: it is our server.
local RS = game:GetService("ReplicatedStorage")
local player = game:GetService("Players").LocalPlayer
local act = player.PlayerScripts:WaitForChild("CombatClient").CombatAction
local echo = RS:WaitForChild("AnswerCheck")
local function measure(event, mine, send, times, apart)
	local all = {}
	for _ = 1, times do
		local came
		local con = event.OnClientEvent:Connect(function(...) if mine(...) then came = came or os.clock() end end)
		local t0 = os.clock()
		send()
		while not came and os.clock() - t0 < 1 do task.wait() end
		con:Disconnect()
		if came then table.insert(all, (came - t0) * 1000) end
		act:Fire("BlockEnd")
		task.wait(apart)
	end
	table.sort(all)
	return #all > 0 and ("%.0f ms in the middle, %.0f to %.0f"):format(all[#all // 2 + 1], all[1], all[#all]) or "no answer"
end
local bare = measure(echo, function() return true end, function() echo:FireServer(1) end, 20, 0.1)
local guard = measure(RS:WaitForChild("CombatRemote"), function(what, who) return what == "Guard" and who == player.Character end, function() act:Fire("BlockStart") end, 8, 1.4)
local t0 = os.clock()
while not echo:GetAttribute("Beat") and os.clock() - t0 < 12 do task.wait(0.2) end
return ("echo %s | guard %s | GetNetworkPing %.0f ms | %s"):format(bare, guard, player:GetNetworkPing() * 1000, tostring(echo:GetAttribute("Beat")))
