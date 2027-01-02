-- Elysium: how the player holds the weapon at rest. Read only. Run in Play on the CLIENT, with the weapon drawn and nobody near.
-- Needs about 15 s: 8 s standing (the guard stays up 6 s after the last fight), then walk yourself or let it walk 3 s.
-- Good: "up" between -0.4 and -0.7 standing and walking. Before install_resting_sword.lua: about 0, "right" about 0.95, standing.
local player = game:GetService("Players").LocalPlayer
local char = player.Character
local root, hum = char.HumanoidRootPart, char.Humanoid
local out = {}
local function look(what)
	local weld = char:FindFirstChild("GripWeld", true)
	if not weld then table.insert(out, what .. ": no weapon in the hand") return end
	local b = root.CFrame:VectorToObjectSpace((weld.Part0.CFrame * weld.C0).UpVector)
	local tracks = hum:FindFirstChildOfClass("Animator") and #hum.Animator:GetPlayingAnimationTracks() or 0
	table.insert(out, ("%s: %s, blade right %.2f up %.2f forward %.2f, speed %.1f, tracks %d"):format(what, tostring(char:GetAttribute("Weapon")), b.X, b.Y, -b.Z, root.AssemblyLinearVelocity.Magnitude, tracks))
end
task.wait(8)
look("standing")
local till = os.clock() + 3
while os.clock() < till do hum:Move(-root.CFrame.RightVector) task.wait() end
look("walking")
hum:Move(Vector3.zero)
task.wait(3)
look("standing again")
return table.concat(out, "\n")
