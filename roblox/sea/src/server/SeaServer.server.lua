--!strict
-- Purpose: starts the sea on the server and answers the F2 menu.
-- Dependencies: SeaService, SeaFinds, SeaFocus. Installed as ServerScriptService.SeaServer.
-- Public: ServerStorage.SeaAdmin (BindableFunction): op, player, argument -> ok, message.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local SeaService = require(here:WaitForChild("SeaService"))
local SeaFinds = require(here:WaitForChild("SeaFinds"))
local SeaFocus = require(here:WaitForChild("SeaFocus"))
local SeaClock = require((ReplicatedStorage :: any):WaitForChild("SeaClock"))
local Config = require((ReplicatedStorage :: any):WaitForChild("SeaConfig"))

SeaFinds.start()
SeaService.start()
SeaFocus.start()

-- ships a leviathan takes come ashore in pieces, once that system is in the place
local leviathans = game:GetService("ServerScriptService"):FindFirstChild("LeviathanService")
if leviathans then
	task.spawn(function()
		(require :: any)(leviathans).Ended:Connect(function(_, how, _, x, z)
			if how == "taken" and type(x) == "number" and type(z) == "number" then
				SeaFinds.wash(x, z)
			end
		end)
	end)
end

local HOURS = { low = 17, high = 12, ebb = 14, flood = 20 }
local ops: { [string]: (Player, any) -> (boolean, string) } = {}

function ops.tide(_, state)
	local hook = ServerStorage:FindFirstChild("SetClock")
	if not HOURS[state] or not hook then
		return false, "Unknown tide."
	end
	(hook :: BindableFunction):Invoke(HOURS[state])
	return true, "The sea is at " .. state .. " water."
end

function ops.find(player, kind)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, "You have no character."
	end
	SeaFinds.spawnAt(root.Position + root.CFrame.LookVector * 7, kind)
	return true, "It lies ahead of you."
end

function ops.disturb(player, kind)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false, "You have no character."
	end
	local now = SeaClock.now()
	local look = root.CFrame.LookVector
	local at = root.Position + look * 500
	local id = SeaService.disturb({
		kind = kind, x = at.X, z = at.Z, t0 = now, t1 = now + 40, radius = if kind == "hush" then 700 else 90,
		height = 30, dirX = -look.X, dirZ = -look.Z, speed = 30, span = 900, spin = 2, strength = 1,
	})
	return id ~= nil, if id then "The water stirs." else "The sea carries enough already."
end

function ops.beach(player, id)
	for _, beach in Config.Beaches do
		if beach.id == id and player.Character then
			local hit = workspace:Raycast(Vector3.new(beach.x, 300, beach.z), Vector3.new(0, -400, 0))
			player.Character:PivotTo(CFrame.new(beach.x, (if hit then hit.Position.Y else 0) + 6, beach.z))
			return true, beach.name
		end
	end
	return false, "Unknown beach."
end

local hook = Instance.new("BindableFunction")
hook.Name = "SeaAdmin"
hook.OnInvoke = function(op: string, player: Player, arg: any)
	local run = ops[op]
	if not run then
		return false, "Unknown request."
	end
	return run(player, arg)
end
hook.Parent = ServerStorage
