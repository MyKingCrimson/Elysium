local P=require("./player")
local E,w=P.E,P.E.world
local V3,Inst=E.lib.Vector3,E.lib.Instance
local check=[=====[-- Elysium: how soon does your own screen answer a key? Run in Play on the CLIENT, sword drawn, on flat open ground with nobody near. About 20 s, needs no keys, nothing is saved.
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
]=====]
P.start() P.go(V3.new(-6213,100,800)) E.play(3,1/60)
local function exec(s,name,side) local o=Inst.new("LocalScript") o.Name=name local f,err=loadstring(s,"@"..name) assert(f,err) setfenv(f,E.env(o,side.side)) local out E.run(function() out=table.pack(f()) end,side) return function() return out and out[1] end end
if P.click("close") then E.play(1) end
local g=exec(check,"check",P.client) E.play(24,1/60) print(g())
local function char() return E.player.Character end
local function peek() local o local cl=E.player.PlayerScripts.CombatClient E.run(function() o=cl.Peek:Invoke(char()) end,P.client) return o or {} end
local function state(what) local c=char() local h=c:FindFirstChildOfClass("Humanoid") local p=peek() print(("%-34s phase %s guard %s play %s turns %s walk %.1f"):format(what,tostring(c:GetAttribute("CombatPhase")),tostring(p.guard),tostring(p.kind),tostring(h.AutoRotate),h.WalkSpeed)) end
local r=Random and Random.new(5) math.randomseed(5)
local keys={"MouseButton1","MouseButton1","MouseButton1","MouseButton2","R","T","F","Q","Space","W","A","LeftControl"}
local down={}
for round=1,4 do
	for i=1,220 do
		local k=keys[math.random(#keys)]
		if down[k] then P.press(k,true) down[k]=nil else P.press(k) down[k]=true end
		E.play(math.random(1,9)/60,1/60)
	end
	for k in down do P.press(k,true) end table.clear(down)
	E.play(4,1/60) state("after round "..round)
end
P.press("F") E.play(.3,1/60) 
E.run(function() char():FindFirstChildOfClass("Humanoid").Health=0 end,P.server) E.play(1,1/60) P.press("F",true) E.play(12,1/60) state("died with the guard up, back")
P.tap("F") E.play(2,1/60) P.tap("MouseButton1") E.play(3,1/60) state("one guard, one blow after")
E.report()
