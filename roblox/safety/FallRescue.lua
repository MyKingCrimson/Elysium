--!strict
-- Purpose: nobody stays stuck. Whoever falls out of the world, drops into a known hollow without a way out, or is wedged between shapes stands on their last firm spot again. The server alone decides.
-- Dependencies: MineConfig (Fall); ServerScriptService.StuckPlaces (known hollows, made by roblox/tools/stuck). Asks nothing of the client.
-- Public: start(); hopeless(root, char) -> true when nothing lies under them; wedged(root, char) -> true when no way is open; hollow(feet) -> the known hollow; pit(at) -> where one stands again after a pit in a mine; count (rescues so far)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local G = require(ReplicatedStorage:WaitForChild("Mines"):WaitForChild("MineConfig")) :: any
local F = G.Fall
local PLACES = require(script.Parent:WaitForChild("StuckPlaces")) :: any

local CFG = {
	Calm = 20, -- seconds since the last blow given or taken before a hollow or a wedge lets go: no way out of a fight. A fall out of the world never waits
	Again = 15, -- seconds between two of these rescues for one player
	Hollow = 3, -- seconds in a known hollow
	Hip = 3, -- studs from the root down to the feet
	Spots = 8, -- firm spots kept per player
	Apart = 6, -- studs between two of them
	Away = 10, -- studs the chosen spot lies from the last one: that may be the very edge they slipped off
	Leap = 150, -- studs between two firm spots: a journey, not a walk; the old spots are forgotten
	Flat = 0.7, -- the normal's height a firm spot needs (about 45 degrees)
	Under = 6, -- studs under the root in which the floor must lie
	Wedge = {
		Time = 8, -- seconds of trying to walk
		Move = 2.5, -- studs they got away from the place in that time at most
		Body = 0.8, -- radius of the body that looks for a way
		Reach = 3, -- studs a way must be open
		Heights = { -0.6, 5.4 }, -- over the root: walking, and after a pull-up onto a ledge
		Ways = 8,
	},
}
local BUSY = { windup = true, active = true, recovery = true, parry = true, stunned = true, knockdown = true, getup = true }
local DONE = { downed = true, dead = true } -- combat's business, not ours

type Watch = { char: Model, spots: { Vector3 }, turn: number, health: number, fought: number, rescued: number, hollowAt: number?, at: Vector3, tried: number }

local R = { count = 0 }
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

function R.hopeless(root: BasePart, char: Model): boolean
	params.FilterDescendantsInstances = { char }
	return workspace:Raycast(root.Position, Vector3.new(0, -F.Look, 0), params) == nil
end

-- no direction is open, neither on foot nor after pulling up onto a ledge: pushing against a house wall is not being wedged
function R.wedged(root: BasePart, char: Model): boolean
	params.FilterDescendantsInstances = { char }
	local w = CFG.Wedge
	for i, up in w.Heights do
		local from = root.Position + Vector3.new(0, up, 0)
		if i > 1 and workspace:Spherecast(root.Position, w.Body, Vector3.new(0, up, 0), params) then break end
		for n = 1, w.Ways do
			local a = n / w.Ways * 2 * math.pi
			if not workspace:Spherecast(from, w.Body, Vector3.new(math.cos(a), 0, math.sin(a)) * w.Reach, params) then return false end
		end
	end
	return true
end

-- the known hollow these feet stand in; boxes = { x0, low, z0, x1, high, z1, ... } (feet heights)
function R.hollow(feet: Vector3): any
	for _, place in PLACES do
		local r = place.rim
		if feet.X < r[1] or feet.Y < r[2] or feet.Z < r[3] or feet.X > r[4] or feet.Y > r[5] or feet.Z > r[6] then continue end
		local b = place.boxes
		for i = 1, #b, 6 do
			if feet.X >= b[i] and feet.X <= b[i + 3] and feet.Z >= b[i + 2] and feet.Z <= b[i + 5] and feet.Y >= b[i + 1] and feet.Y <= b[i + 4] then return place end
		end
	end
	return nil
end

-- in a pit of MineConfig.Fall.Pits: the place beside it to stand on again, else nil. Their mines stand in workspace.Mines and say where their mouth is
function R.pit(at: Vector3): Vector3?
	local mines = workspace:FindFirstChild("Mines")
	for _, b in F.Pits or {} do
		local mine = mines and mines:FindFirstChild(b[1])
		local origin = mine and mine:GetAttribute("Origin")
		if typeof(origin) == "CFrame" then
			local p = origin:PointToObjectSpace(at)
			if p.X > b[2] and p.Y > b[3] and p.Z > b[4] and p.X < b[5] and p.Y < b[6] and p.Z < b[7] then return origin * Vector3.new(b[8], b[9], b[10]) end
		end
	end
	return nil
end

-- solid ground that stays where it is, flat enough to stand on
local function firm(at: Vector3, char: Model): boolean
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(at, Vector3.new(0, -CFG.Under, 0), params)
	if not hit or hit.Normal.Y < CFG.Flat or hit.Material == Enum.Material.Water then return false end
	local part = hit.Instance
	return part:IsA("BasePart") and part.Anchored and part.AssemblyLinearVelocity.Magnitude < 0.5
end

-- the newest spot that is not the edge they went over and still stands; a ship's deck that sailed on is no longer under it
local function back(w: Watch, char: Model): Vector3?
	local last: Vector3?, near: Vector3? = w.spots[#w.spots], nil
	for i = #w.spots, 1, -1 do
		local s = w.spots[i]
		if R.hollow(s - Vector3.new(0, CFG.Hip, 0)) or not firm(s, char) then continue end
		if last and (s - last).Magnitude >= CFG.Away then return s end
		near = s -- better than nothing: the oldest one close by
	end
	return near
end

local function put(player: Player, w: Watch, root: BasePart, to: Vector3, why: string)
	local was = root.Position
	root.AssemblyLinearVelocity = Vector3.zero
	w.char:PivotTo(CFrame.new(to + Vector3.new(0, F.Lift, 0)) * CFrame.Angles(0, w.turn, 0))
	w.rescued, w.hollowAt, w.at, w.tried = os.clock(), nil, to, 0
	R.count += 1
	warn(("[FallRescue] %s %s at %d, %d, %d"):format(player.Name, why, was.X, was.Y, was.Z)) -- the place belongs on the repair list
end

local function look(player: Player, w: Watch, root: BasePart, human: Humanoid, now: number)
	local char, phase = w.char, w.char:GetAttribute("CombatPhase")
	if human.Health < w.health - 0.01 or BUSY[phase] then w.fought = now end
	w.health = human.Health
	if human.SeatPart or root.Anchored or DONE[phase] then -- a horse, a helm, a lift or a scene carries them
		w.hollowAt, w.tried, w.at = nil, 0, root.Position
		return
	end
	local last = w.spots[#w.spots]
	local stands = human.FloorMaterial ~= Enum.Material.Air and human.FloorMaterial ~= Enum.Material.Water
	if not stands and root.AssemblyLinearVelocity.Y < -F.Speed and last and last.Y - root.Position.Y > F.Drop and R.hopeless(root, char) then
		local to = back(w, char)
		if to then put(player, w, root, to, "fell out of the world") end
		return
	end
	if char:GetAttribute("Parkour") or char:GetAttribute("Traverse") then -- on a wall, a rope, over an edge: they may rest there, and may climb out of a hollow by themselves
		w.hollowAt, w.tried, w.at = nil, 0, root.Position
		return
	end
	local calm = now - w.fought > CFG.Calm and now - w.rescued > CFG.Again
	local cave = player:GetAttribute("InCave") ~= nil
	local hollow = if cave then nil else R.hollow(root.Position - Vector3.new(0, CFG.Hip, 0))
	local pit = if cave then R.pit(root.Position) else nil
	if hollow or pit then
		w.hollowAt = w.hollowAt or now
		if calm and now - (w.hollowAt :: number) >= CFG.Hollow then
			put(player, w, root, pit or back(w, char) or hollow.out + Vector3.new(0, CFG.Hip, 0), "was in a hollow without a way out")
		end
		return
	end
	w.hollowAt = nil
	-- wedged: they keep trying and stay where they are
	if (root.Position - w.at).Magnitude > CFG.Wedge.Move then
		w.at, w.tried = root.Position, 0
	elseif human.MoveDirection.Magnitude > 0.1 and human.FloorMaterial ~= Enum.Material.Water then
		w.tried += F.Tick
		if w.tried >= CFG.Wedge.Time then
			w.tried = 0 -- the dear look at most once in that time
			local to = calm and R.wedged(root, char) and back(w, char)
			if to then put(player, w, root, to, "was wedged") return end
		end
	end
	if stands and (not last or (last - root.Position).Magnitude > CFG.Apart) and firm(root.Position, char) then
		if last and (last - root.Position).Magnitude > CFG.Leap then table.clear(w.spots) end
		table.insert(w.spots, root.Position)
		if #w.spots > CFG.Spots then table.remove(w.spots, 1) end
		local _, turn = root.CFrame:ToOrientation()
		w.turn = turn
	end
end

local started = false
function R.start()
	if started then return end
	started = true
	local watch: { [Player]: Watch } = {}
	Players.PlayerRemoving:Connect(function(p) watch[p] = nil end)
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local char = player.Character
				local root = char and char.PrimaryPart
				local human = char and char:FindFirstChildOfClass("Humanoid")
				if char and root and human and human.Health > 0 then
					local w = watch[player]
					if not w or w.char ~= char then -- a new character starts from its own spawn
						w = { char = char, spots = {}, turn = 0, health = human.Health, fought = -math.huge, rescued = -math.huge, at = root.Position, tried = 0 } :: Watch
						watch[player] = w
					end
					look(player, w, root, human, os.clock())
				else
					watch[player] = nil
				end
			end
			task.wait(F.Tick)
		end
	end)
end

return R
