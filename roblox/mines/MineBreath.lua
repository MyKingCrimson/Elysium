--!strict
-- Purpose: the Diamond Cave's breath: warm air that carries people up the chimney to the gallery, and the hot crust below. The server times it and decides who is carried.
-- Dependencies: MineRules (lift, the sums), MinePlace's record of the mine, MineConfig.Mines.<Site>.breath. BreathView draws it from the model's attributes BreathAt and BreathFor.
-- Public: start(rec, breath), now(site) for the admin menu and tests. A carried character has the attribute Lifted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local R = require(ReplicatedStorage:WaitForChild("Mines"):WaitForChild("MineRules")) :: any

type Ride = { char: Model, root: BasePart, force: LinearVelocity, hook: Attachment, phase: string, spot: { number }, since: number }
local M = {}
local wanted: { [string]: boolean } = {}
local STEP, IDLE = 0.1, 0.5 -- seconds between two looks while it blows, and while it rests

local function inside(site: string): { { player: Player, char: Model, root: BasePart, hum: Humanoid } }
	local out = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player:GetAttribute("InCave") == site and player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if char and hum and hum.Health > 0 and char.PrimaryPart then table.insert(out, { player = player, char = char, root = char.PrimaryPart, hum = hum }) end
	end
	return out
end

function M.now(site: string) wanted[site] = true end

function M.start(rec: any, b: any)
	local rides: { [Player]: Ride } = {}
	local hot: { [Player]: number } = {}
	local next_, blowAt, seat = os.clock() + b.every, 0, 0
	local params = RaycastParams.new()
	params.FilterType, params.RespectCanCollide = Enum.RaycastFilterType.Include, true
	params.FilterDescendantsInstances = { rec.model }

	local function free(player: Player)
		local ride = rides[player]
		if not ride then return end
		rides[player] = nil
		ride.force:Destroy()
		ride.hook:Destroy()
		if ride.char.Parent then ride.char:SetAttribute("Lifted", nil) end
	end
	Players.PlayerRemoving:Connect(function(p)
		free(p)
		hot[p] = nil
	end)

	local function take(player: Player, char: Model, root: BasePart, late: boolean)
		local hook = Instance.new("Attachment")
		hook.Name = "BreathHook"
		hook.Parent = root
		local v = Instance.new("LinearVelocity")
		v.Name, v.Attachment0, v.RelativeTo, v.MaxForce = "Breath", hook, Enum.ActuatorRelativeTo.World, b.force
		v.VectorVelocity = Vector3.new(0, late and b.down or b.rise * 0.5, 0)
		v.Parent = root
		seat = seat % #b.spots + 1
		rides[player] = { char = char, root = root, force = v, hook = hook, phase = late and "late" or "rise", spot = b.spots[seat], since = os.clock() }
		char:SetAttribute("Lifted", true)
	end

	local function look()
		local now = os.clock()
		local blowing = blowAt > 0 and now >= blowAt and now < blowAt + b.blow
		local here = inside(rec.site)
		local seen: { [Player]: boolean } = {}
		for _, p in here do
			seen[p.player] = true
			local q = rec.origin:PointToObjectSpace(p.root.Position)
			local dx, dz = q.X - b.axis[1], q.Z - b.axis[2]
			local r = math.sqrt(dx * dx + dz * dz)
			local ride = rides[p.player]
			if ride and ride.char ~= p.char then
				free(p.player)
				ride = nil
			end
			if blowing and not ride and r < b.reach and q.Y < b.crown[2] then
				take(p.player, p.char, p.root, now > blowAt + b.blow - b.late)
				ride = rides[p.player]
			end
			if ride then
				if ride.phase == "late" then
					if not blowing then ride.phase = "sink" end
				else
					if now - ride.since > b.most then ride.phase = "sink" end
					local ground = ride.phase ~= "rise" and ride.phase ~= "carry" and workspace:Raycast(p.root.Position, Vector3.new(0, -3.6, 0), params) ~= nil
					local phase, x, y, z = R.lift(b, ride.phase, q.X, q.Y, q.Z, ride.spot, ground)
					ride.phase = phase
					if phase == "done" then
						free(p.player)
					else
						ride.force.VectorVelocity = rec.origin:VectorToWorldSpace(Vector3.new(x, y, z))
					end
				end
				hot[p.player] = nil
			elseif q.Y < b.heat.top and r < b.heat.r then -- the crust is hot: one cannot stay long
				hot[p.player] = hot[p.player] or now
				local least = p.hum.MaxHealth * b.heat.leave
				if now - hot[p.player] > b.heat.grace and p.hum.Health > least then
					p.hum:TakeDamage(math.min(b.heat.hurt * (next(rides) and STEP or IDLE), p.hum.Health - least))
				end
			else
				hot[p.player] = nil
			end
		end
		for player in pairs(table.clone(rides)) do if not seen[player] then free(player) end end -- died, or taken away by something else
		if wanted[rec.site] then
			wanted[rec.site] = nil
			next_ = now
		end
		if now >= next_ and #here > 0 and (blowAt == 0 or now > blowAt + b.blow) then
			blowAt, next_ = now + b.warn, now + b.every
			local at = workspace:GetServerTimeNow() + b.warn
			rec.model:SetAttribute("BreathFor", b.blow)
			rec.model:SetAttribute("BreathAt", at)
		end
		return (blowing or next(rides) ~= nil) and STEP or IDLE
	end
	task.spawn(function()
		while rec.model.Parent do task.wait(look()) end
		for player in pairs(table.clone(rides)) do free(player) end
	end)
end

return M
