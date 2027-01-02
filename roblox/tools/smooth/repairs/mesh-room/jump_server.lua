-- A jump that the game follows. Play, SERVER (not client): then the server knows where the player is and sends the land. Changes nothing that stays.
local X, Z = -6213, 800 -- Vessina's fields; the War Road outside the gate: -2634, 4150
local player = game:GetService("Players"):GetPlayers()[1]
local root = player.Character.HumanoidRootPart
local params = RaycastParams.new()
params.RespectCanCollide = true
params.FilterDescendantsInstances = { player.Character }
local hit = workspace:Raycast(Vector3.new(X, 900, Z), Vector3.new(0, -1500, 0), params)
if not hit then return "no ground there" end
root.Anchored = false
player.Character:PivotTo(CFrame.new(hit.Position + Vector3.new(0, 5, 0)))
root.AssemblyLinearVelocity = Vector3.zero
return ("stands at %.0f, %.0f, %.0f on %s; wait 30 s, then whyground.lua on the client"):format(X, hit.Position.Y, Z, hit.Instance:GetFullName())
