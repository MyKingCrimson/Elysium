-- Flicker recorder, part 1. Play, SERVER. Lets part 2 jump the player (a jump on the client never brings the land). Gone when Play stops.
local RS, Players = game:GetService("ReplicatedStorage"), game:GetService("Players")
local old = RS:FindFirstChild("FlickerJump")
if old then old:Destroy() end
local jump = Instance.new("RemoteFunction")
jump.Name = "FlickerJump"
jump.OnServerInvoke = function(player, x, y, z, water)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return nil end
	if hum.SeatPart then hum.Sit = false task.wait(0.3) end
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { char }
	local top = if y then y + 30 else 900
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, if y then -90 else -1500, 0), params)
	local at = if water then Vector3.new(x, y, z) elseif hit then hit.Position + Vector3.new(0, 4, 0) else Vector3.new(x, (y or 200) + 4, z)
	if at.Y < -1000 then player:SetAttribute("InCave", "Below") char:SetAttribute("Below", "Way") else player:SetAttribute("InCave", nil) char:SetAttribute("Below", nil) end
	root.Anchored = false
	char:PivotTo(CFrame.new(at))
	root.AssemblyLinearVelocity = Vector3.zero
	-- nobody dies or drowns on the trip
	hum.MaxHealth, hum.Health = 1e6, 1e6
	return at, hit ~= nil
end
jump.Parent = RS
return "ready: now part 2 on the client"
