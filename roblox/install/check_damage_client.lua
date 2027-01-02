-- Elysium: step 2 of 2 of the damage check. Run in Play on the CLIENT right after check_damage_server.lua. 20 s: looks at the Bandit and strikes twice a second, through the same door as the mouse button. Needs no keys.
-- Good: "blows begun" about 20 and damage well above 0 (a sword does about 8 a hit; the Bandit may die, that is a pass). Before install_first_word.lua: 2 hits in 44 s offline, because blows went where one last walked.
local player = game:GetService("Players").LocalPlayer
local char = player.Character
local client = player.PlayerScripts:WaitForChild("CombatClient")
local act, peek = client.CombatAction, client.Peek
local cam = workspace.CurrentCamera
local root = char.HumanoidRootPart
local bandit
for _, m in workspace:GetChildren() do if m:GetAttribute("DamageCheck") then bandit = m end end
if not bandit then return "no Bandit: run check_damage_server.lua first" end
local hum = bandit:FindFirstChildOfClass("Humanoid")
local was, damage, hits, blows, longest, last = hum.Health, 0, 0, 0, 0, nil
local before = cam.CameraType
cam.CameraType = Enum.CameraType.Scriptable
local t0, next = os.clock(), 0
while os.clock() - t0 < 20 and hum.Health > 0 and bandit.Parent do
	local to = (bandit.HumanoidRootPart.Position - root.Position) * Vector3.new(1, 0, 1)
	if to.Magnitude > 0.1 then cam.CFrame = CFrame.lookAt(root.Position - to.Unit * 12 + Vector3.new(0, 5, 0), root.Position) end
	if os.clock() >= next then next = os.clock() + 0.5 act:Fire("Light") end
	longest = math.max(longest, (task.wait()))
	if hum.Health < was then damage += was - hum.Health hits += 1 end
	was = hum.Health
	local p = peek:Invoke(char)
	local move = p and p.kind == "attack" and p.move or nil
	if move and move ~= last then blows += 1 end
	last = move
end
cam.CameraType = before
return ("weapon %s, blows begun %d, hits %d, damage %.0f, bandit has %.0f left, you %.0f, longest frame %.0f ms"):format(
	tostring(char:GetAttribute("Weapon")), blows, hits, damage, hum.Health, char.Humanoid.Health, longest * 1000)
