-- Elysium: how soon does your own screen answer a key? Run in Play on the CLIENT, sword drawn, on flat open ground with nobody near. About 20 s, needs no keys, nothing is saved.
-- Good: "shown" is 1 to 3 frames in every line, also with lag; "server" grows with the lag. Before install_first_word.lua "shown" of guard, dash, heavy and feint grew with it.
local Run = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local char = player.Character
local client = player.PlayerScripts:WaitForChild("CombatClient")
local act, peek = client.CombatAction, client.Peek
local remote = game:GetService("ReplicatedStorage"):WaitForChild("CombatRemote")
local out = { ("weapon %s, ping %d ms"):format(tostring(char:GetAttribute("Weapon")), player:GetNetworkPing() * 1000) }

local function try(name, press, shown, word, after)
	task.wait(1.6)
	local heard
	local con = remote.OnClientEvent:Connect(function(event, who) if who == char and event == word then heard = heard or os.clock() end end)
	if after then act:Fire("Light") task.wait(after) end
	heard = nil
	local t0, frames, seen = os.clock(), 0, nil
	act:Fire(press)
	repeat
		Run.PreRender:Wait()
		frames += 1
		if not seen and shown(peek:Invoke(char) or {}) then seen = frames end
	until frames >= 60 or seen and heard
	con:Disconnect()
	if press == "BlockStart" then act:Fire("BlockEnd") end
	table.insert(out, ("%-28s shown after %s frames, server's word after %s ms"):format(name, seen and tostring(seen) or "never", heard and ("%d"):format((heard - t0) * 1000) or "no"))
end

local function strikes(p) return p.kind == "attack" end
local function guards(p) return p.guard == "parry" or p.guard == "block" end
try("light", "Light", strikes, "Swing")
try("heavy", "Heavy", strikes, "Swing")
try("feint (0.1 s into a light)", "Feint", function(p) return p.kind ~= "attack" end, "SwingCancel", 0.1)
try("guard", "BlockStart", guards, "Guard")
task.wait(1.6)
local at = char.HumanoidRootPart.Position
try("dash", "Dodge", function() return ((char.HumanoidRootPart.Position - at) * Vector3.new(1, 0, 1)).Magnitude > 0.1 end, "Dash")
task.wait(1.5)
local hum = char:FindFirstChildOfClass("Humanoid")
table.insert(out, ("after it: turns by itself %s, walk speed %.1f, guard %s"):format(tostring(hum.AutoRotate), hum.WalkSpeed, tostring((peek:Invoke(char) or {}).guard)))
return table.concat(out, "\n")
