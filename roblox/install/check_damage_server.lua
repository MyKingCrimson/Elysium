-- Elysium: step 1 of 2 of the damage check. Run in Play on the SERVER, on flat open ground with nobody near. Gives you a drawn sword and puts a Bandit 7 studs in front of you. Nothing is saved.
-- Then run check_damage_client.lua on the CLIENT at once (the Bandit strikes back).
local SS = game:GetService("ServerStorage")
local char = game:GetService("Players"):GetPlayers()[1].Character
local root = char.HumanoidRootPart
local drawn = SS.CombatEquip:Invoke(char, "Sword")
char.Humanoid.Health = char.Humanoid.MaxHealth
local at = (CFrame.new(root.Position) * CFrame.Angles(0, math.rad(root.Orientation.Y), 0) * CFrame.new(0, 0, -7)).Position
local bandit = SS.SpawnDummy:Invoke(at, { mode = "bandit", weapon = "Sword", respawn = false })
bandit:SetAttribute("DamageCheck", true)
return ("sword drawn: %s, held: %s, bandit has %d health"):format(tostring(drawn), tostring(char:GetAttribute("Weapon")), bandit.Humanoid.Health)
