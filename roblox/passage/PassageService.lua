--!strict
-- Purpose: takes people from one part of the world to another without a cut: loads the far end ahead, runs lifts, and moves
--   everybody who can see each other at one moment between the two equal copies of a way.
-- Dependencies: ReplicatedStorage.Passage (PassageConfig, PassageCore, PassageRide), Workspace.Passages (built by the map).
-- Public: start(), register(id, folder, way?), ride(id), turnBack(id), prepare(player, place, radius?, timeout?) -> boolean,
--   setGuard(id, canEnter), samePlace(a, b) -> Vector3, onShifted(fn(mover, delta, id)), onRide(fn(id, event, side)).
--
-- What the map builds: Workspace.Passages.<id> (Folder) with two equal Models A and B, each ModelStreamingMode Atomic, with a
-- PrimaryPart at the same spot of both. Inside each: Path (invisible parts named 1, 2, 3 ... along the way, A's end first),
-- Door (closed until the place behind it is there), Lever (a ProximityPrompt), Rings (models that slide past).
-- For a Cabin the PrimaryPart is the box of the cabin itself. An "Open" way has only A (the floor, not anchored, at A's end)
-- and two parts EndA and EndB in the folder.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared_ = ReplicatedStorage:WaitForChild("Passage")
local Config = require(shared_:WaitForChild("PassageConfig")) :: any
local Core = require(shared_:WaitForChild("PassageCore")) :: any
local Ride = require(shared_:WaitForChild("PassageRide")) :: any

local PassageService = {}

type Copy = { model: Model, cf: CFrame, door: Vector3 }
type Way = {
	id: string, def: any, folder: Instance, copies: { [string]: Copy }, path: { Vector3 }, shape: any, width: number,
	ride: any, align: any, ends: { [string]: Vector3 }, radius: number, twinParts: number, around: { [string]: { at: number, count: number } },
	waiting: number?, guard: ((Player) -> boolean)?, carried: { PVInstance }, carriedAt: number,
}
type Seat = { way: Way?, side: string, focus: BasePart?, focused: boolean, ready: { [string]: number }, heard: { [string]: number } }
type Going = { mover: PVInstance, root: BasePart, way: Way, to: string, at: number, delta: CFrame, player: Player?, asked: boolean }

local ways: { [string]: Way } = {}
local seats: { [Player]: Seat } = {}
local going: { [BasePart]: Going } = {}
local preparing: { [Player]: { place: Vector3, ready: boolean } } = {}
local shifted: { (PVInstance, CFrame, string) -> () } = {}
local rideHeard: { (string, string, string) -> () } = {}
local event: RemoteEvent
local focusFolder: Folder
local started = false

local function other(side: string): string
	return if side == "A" then "B" else "A"
end

local function log(id: string, text: string)
	warn(("[Passage] %s: %s"):format(id, text))
end

---------------------------------------------------------------------------
-- Who is where
---------------------------------------------------------------------------
local function bodyOf(player: Player): (Model?, BasePart?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if char and root and root:IsA("BasePart") then
		return char, root
	end
	return nil, nil
end

-- what has to be moved for this part: whatever it is fastened to counts as one (a rider and the horse, a carried friend)
local function moverOf(model: Model, root: BasePart): (PVInstance, BasePart)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local mount = seat and seat:FindFirstAncestorWhichIsA("Model")
	if mount and mount ~= model and mount:IsDescendantOf(workspace) then
		return mount, (mount.PrimaryPart or seat) :: BasePart
	end
	return model, root
end

-- the copy a place lies in, and how far along the way
local function placeIn(way: Way, p: Vector3): (string?, number)
	for side, copy in way.copies do
		local s, off = Core.along(way.path, copy.cf:PointToObjectSpace(p))
		if off <= way.width then
			return side, s
		end
	end
	return nil, 0
end

local function inCabin(way: Way, side: string, p: Vector3): boolean
	local model = way.copies[side].model
	local box = model.PrimaryPart :: BasePart
	local l, h = box.CFrame:PointToObjectSpace(p), box.Size / 2
	return math.abs(l.X) <= h.X and math.abs(l.Z) <= h.Z and l.Y >= -h.Y - 1 and l.Y <= h.Y + 8
end

local function distanceTo(way: Way, p: Vector3): (number, string)
	local best, at = math.huge, "A"
	for side, copy in way.copies do
		local _, off = Core.along(way.path, copy.cf:PointToObjectSpace(p))
		local d = math.min(off, (way.ends[side] - p).Magnitude)
		if d < best then
			best, at = d, side
		end
	end
	return best, at
end

-- Where `a` would be if it stood in the same copy as `b`. For anything that measures between two people (a blow, an aim):
-- in the tenth of a second in which one move has reached the server and the other hasn't, they are still beside each other.
function PassageService.samePlace(a: Vector3, b: Vector3): Vector3
	if (a - b).Magnitude < 500 then
		return a
	end
	for _, way in ways do
		if way.shape or (way.ride and way.def.kind == "Cabin") then
			local sideA, sideB = placeIn(way, a), placeIn(way, b)
			if sideA and sideB and sideA ~= sideB then
				return way.copies[sideB].cf * way.copies[sideA].cf:PointToObjectSpace(a)
			end
		end
	end
	return a
end

---------------------------------------------------------------------------
-- Ways
---------------------------------------------------------------------------
local function countParts(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function copyOf(folder: Instance, side: string): Copy?
	local model = folder:FindFirstChild(side)
	if not (model and model:IsA("Model") and model.PrimaryPart) then
		return nil
	end
	local door = model:FindFirstChild("Door", true)
	local cf = model.PrimaryPart.CFrame
	return { model = model, cf = cf, door = if door and door:IsA("BasePart") then door.Position else cf.Position }
end

function PassageService.register(id: string, folder: Instance, given: any?): boolean
	local def = given or Config.Ways[id] or { kind = "Bend" }
	local a = copyOf(folder, "A")
	local b = if def.kind == "Open" then a else copyOf(folder, "B")
	if not (a and b) then
		log(id, "models A and B with a PrimaryPart are missing")
		return false
	end
	local way: Way = {
		id = id, def = def, folder = folder, copies = { A = a, B = b }, path = {}, shape = nil, width = def.width or Config.Bend.Width,
		ride = nil, align = nil, ends = { A = a.door, B = b.door }, radius = def.radius or Config.Radius, twinParts = countParts(b.model),
		around = {}, waiting = nil, guard = nil, carried = {}, carriedAt = -1,
	}
	if def.kind ~= "Open" and countParts(a.model) ~= way.twinParts then
		log(id, "A and B are not equal: the change will show")
	end
	if def.kind == "Bend" then
		local path = a.model:FindFirstChild("Path")
		local n = 1
		while path and path:FindFirstChild(tostring(n)) do
			table.insert(way.path, a.cf:PointToObjectSpace((path:FindFirstChild(tostring(n)) :: BasePart).Position))
			n += 1
		end
		if #way.path < 2 then
			log(id, "Path needs at least two parts, named 1 and 2")
			return false
		end
		local length, margin = Core.measure(way.path), Config.Bend.Margin
		way.shape = { length = length, core = def.core or { margin, length - margin }, link = def.link or Config.Bend.Link, stick = Config.Bend.Stick }
		local wrong = Core.check(way.shape, margin)
		if wrong then
			log(id, wrong)
			return false
		end
		way.ends = { A = a.cf * way.path[1], B = b.cf * way.path[#way.path] }
	else
		local R = Config.Ride
		way.ride = Ride.new({
			length = def.length, shortest = def.shortest or 8, cruise = R.Cruise, slow = R.Slow, closing = R.Closing,
			grace = R.Grace, giveUp = R.GiveUp, twin = def.kind == "Cabin",
		})
		way.path = { Vector3.zero }
		if def.kind == "Open" then
			local endA, endB = folder:FindFirstChild("EndA"), folder:FindFirstChild("EndB")
			local floor = a.model.PrimaryPart :: BasePart
			if not (endA and endA:IsA("BasePart") and endB and endB:IsA("BasePart")) or floor.Anchored then
				log(id, "an open way needs EndA, EndB and a floor that is not anchored")
				return false
			end
			way.ends = { A = endA.Position, B = endB.Position }
			local hold = Instance.new("Attachment")
			hold.Parent = floor
			local level = Instance.new("AlignOrientation")
			level.Mode, level.Attachment0, level.RigidityEnabled, level.CFrame = Enum.OrientationAlignmentMode.OneAttachment, hold, true, endA.CFrame.Rotation
			level.Parent = floor
			local pull = Instance.new("AlignPosition")
			pull.Mode, pull.Attachment0, pull.ApplyAtCenterOfMass = Enum.PositionAlignmentMode.OneAttachment, hold, true
			pull.MaxForce, pull.Responsiveness, pull.Position, pull.MaxVelocity = math.huge, 200, endA.Position, 0
			pull.Parent = floor
			floor:SetNetworkOwner(nil)
			way.align = pull
		end
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Name == "Lever" then
			d.RequiresLineOfSight = false -- in a cabin the camera stands behind a wall, and the lever would never show
			d.Triggered:Connect(function(player)
				if way.guard and not way.guard(player) then
					return
				end
				local _, root = bodyOf(player)
				if way.ride and not PassageService.ride(id) and root and inCabin(way, way.ride.side, root.Position) then
					PassageService.turnBack(id) -- only for who rides, not for somebody at a lever outside
				end
			end)
		end
	end
	folder:SetAttribute("Kind", def.kind)
	folder:SetAttribute("Open", "A")
	folder:SetAttribute("Speed", 0)
	ways[id] = way
	return true
end

function PassageService.setGuard(id: string, canEnter: (Player) -> boolean)
	if ways[id] then
		ways[id].guard = canEnter
	end
end

function PassageService.onShifted(fn: (PVInstance, CFrame, string) -> ())
	table.insert(shifted, fn)
end

function PassageService.onRide(fn: (string, string, string) -> ())
	table.insert(rideHeard, fn)
end

---------------------------------------------------------------------------
-- Loading ahead
---------------------------------------------------------------------------
local function mapParams(): OverlapParams
	local roots = {}
	for _, name in Config.MapRoots do
		table.insert(roots, workspace:FindFirstChild(name))
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = roots
	return params
end

local function countAround(way: Way, side: string): number
	local known = way.around[side]
	if known and os.clock() - known.at < Config.CountEvery then
		return known.count
	end
	local n = #workspace:GetPartBoundsInRadius(way.ends[side], way.radius, mapParams())
	way.around[side] = { at = os.clock(), count = n }
	return n
end

-- one extra focus for each player at most: every one costs the server about as much as another player
local function setFocus(player: Player, seat: Seat, place: Vector3?)
	local part = seat.focus
	if not place then
		if part and seat.focused then
			seat.focused = false
			pcall(function() (player :: any):RemoveReplicationFocus(part) end)
		end
		return
	end
	if not part then
		local new = Instance.new("Part")
		new.Name, new.Anchored, new.CanCollide, new.CanTouch, new.CanQuery = "Focus", true, false, false, false
		new.Transparency, new.Size, new.Parent = 1, Vector3.one, focusFolder
		seat.focus, part = new, new
	end
	(part :: BasePart).Position = place
	if not seat.focused then
		local ok, why = pcall(function() (player :: any):AddReplicationFocus(part) end)
		seat.focused = ok
		if not ok then
			log("focus", tostring(why))
		end
	end
end

local function enterWay(player: Player, seat: Seat, way: Way, side: string)
	if seat.way ~= way then
		seat.ready = { A = 0, B = 0 }
		event:FireClient(player, "near", way.id, way.twinParts, way.radius,
			{ A = way.ends.A, B = way.ends.B }, { A = countAround(way, "A"), B = countAround(way, "B") })
	end
	seat.way, seat.side = way, side
	if not preparing[player] then
		setFocus(player, seat, way.ends[other(side)])
	end
end

local function leaveWay(player: Player, seat: Seat)
	if seat.way then
		seat.way = nil
		event:FireClient(player, "far")
	end
	if not preparing[player] then
		setFocus(player, seat, nil)
	end
end

local function lookNear()
	for player, seat in seats do
		local _, root = bodyOf(player)
		if not root then
			leaveWay(player, seat)
			continue
		end
		local best: Way?, bestD, bestSide = nil, math.huge, "A"
		for _, way in ways do
			local d, side = distanceTo(way, root.Position)
			-- the way you are at keeps you until you are well away, unless another one is really closer
			local reach = if seat.way == way then Config.LetGo else Config.Ask
			if d < reach and d < bestD then
				best, bestD, bestSide = way, d, side
			end
		end
		if best then
			enterWay(player, seat, best, bestSide)
		else
			leaveWay(player, seat)
		end
	end
end

-- Loads a place for a player who is about to stand there (waking up, the first Carriage). Yields. false: not there in time.
function PassageService.prepare(player: Player, place: Vector3, radius: number?, timeout: number?): boolean
	local seat = seats[player]
	if not seat then
		return false
	end
	local wait_ = { place = place, ready = false }
	preparing[player] = wait_
	setFocus(player, seat, place)
	local r = radius or Config.Radius
	event:FireClient(player, "prepare", place, r, #workspace:GetPartBoundsInRadius(place, r, mapParams()))
	local stop = os.clock() + (timeout or Config.Ride.GiveUp)
	while player.Parent and preparing[player] == wait_ and not wait_.ready and os.clock() < stop do
		task.wait(Config.Tick)
	end
	if preparing[player] == wait_ then
		preparing[player] = nil
		if not seat.way then
			-- the body stands there from the next moment on, so the focus may go a little later
			task.delay(3, function()
				if seats[player] == seat and not seat.way and not preparing[player] then
					setFocus(player, seat, nil)
				end
			end)
		end
	end
	return wait_.ready
end

---------------------------------------------------------------------------
-- The change between the two copies
---------------------------------------------------------------------------
local function turn(root: BasePart, delta: CFrame, vel: Vector3, spin: Vector3)
	root.AssemblyLinearVelocity = delta.Rotation * vel
	root.AssemblyAngularVelocity = delta.Rotation * spin
end

local function serverMove(g: Going)
	local vel, spin = g.root.AssemblyLinearVelocity, g.root.AssemblyAngularVelocity
	g.mover:PivotTo(g.delta * g.mover:GetPivot())
	turn(g.root, g.delta, vel, spin)
end

local function order(way: Way, to: string, list: { { mover: PVInstance, root: BasePart, player: Player? } })
	if #list == 0 then
		return
	end
	local delta = way.copies[to].cf * way.copies[other(to)].cf:Inverse()
	local pings, movers = {}, {}
	for _, m in list do
		table.insert(movers, { mover = m.mover }) -- wrapped: a thing one machine lacks arrives as nil and would cut a plain list short
		if m.player then
			table.insert(pings, m.player:GetNetworkPing())
		end
	end
	local at = workspace:GetServerTimeNow() + Core.lead(pings, Config.Shift)
	for _, m in list do
		going[m.root] = { mover = m.mover, root = m.root, way = way, to = to, at = at, delta = delta, player = m.player, asked = false }
	end
	for player, seat in seats do
		if seat.way == way then
			event:FireClient(player, "shift", way.id, to, at, delta, movers)
		end
	end
end

local function settle()
	local now = workspace:GetServerTimeNow()
	for root, g in going do
		if not root.Parent then
			going[root] = nil
			continue
		end
		if now < g.at then
			continue
		end
		if not g.asked then
			g.asked = true
			for _, fn in shifted do
				task.spawn(fn, g.mover, g.delta, g.way.id)
			end
			if not g.player then
				serverMove(g)
			end
		end
		local from, to = g.way.copies[other(g.to)].cf, g.way.copies[g.to].cf
		if (root.Position - to.Position).Magnitude < (root.Position - from.Position).Magnitude then
			going[root] = nil
		elseif now > g.at + Config.Shift.Wait then
			log(g.way.id, "a machine did not move itself, the server did")
			serverMove(g)
			going[root] = nil
		end
	end
end

-- everybody and everything inside a way right now, one entry for whatever is fastened together
type Inside = { mover: PVInstance, root: BasePart, player: Player?, side: string, s: number, passive: boolean, ready: boolean }
local function inside(way: Way): { Inside }
	local list: { Inside }, seen: { [BasePart]: boolean } = {}, {}
	local function add(mover: PVInstance, root: BasePart, player: Player?, passive: boolean, ready: boolean)
		local whole = root.AssemblyRootPart or root
		if seen[whole] then
			return
		end
		local side, s = placeIn(way, root.Position)
		if side then
			seen[whole] = true
			local g = going[root]
			table.insert(list, { mover = mover, root = root, player = player, side = if g then g.to else side, s = s, passive = passive, ready = ready })
		end
	end
	for player, seat in seats do
		if seat.way == way then
			local char, root = bodyOf(player)
			if char and root then
				local mover, moverRoot = moverOf(char, root)
				local owner = Players:GetPlayerFromCharacter(mover :: any) or player
				add(mover, moverRoot, owner, false, seat.ready[other(seat.side)] >= 1)
			end
		end
	end
	if os.clock() - way.carriedAt > Config.NearEvery then
		way.carriedAt, way.carried = os.clock(), {}
		for _, inst in CollectionService:GetTagged(Config.CarryTag) do
			if inst:IsA("PVInstance") and inst:IsDescendantOf(workspace) and placeIn(way, inst:GetPivot().Position) then
				table.insert(way.carried, inst)
			end
		end
	end
	for _, inst in way.carried do
		local root = if inst:IsA("Model") then inst.PrimaryPart else inst
		if root and root:IsA("BasePart") and root:IsDescendantOf(workspace) then
			add(inst, root, nil, inst:FindFirstChildOfClass("Humanoid") == nil, true)
		end
	end
	return list
end

local function stepBend(way: Way)
	local list = inside(way)
	if #list == 0 then
		return
	end
	local members, byRoot = {}, {}
	for _, m in list do
		byRoot[m.root] = m
		table.insert(members, { id = m.root, side = m.side, s = m.s, passive = m.passive, ready = m.ready })
	end
	local moves = Core.plan(members, way.shape)
	local allReady = true
	for _, move in moves do
		allReady = allReady and move.ready
	end
	if #moves == 0 or allReady then
		way.waiting = nil
	else
		way.waiting = way.waiting or os.clock()
		if os.clock() - (way.waiting :: number) < Config.Bend.Patience then
			return
		end
	end
	local to = { A = {}, B = {} }
	for _, move in moves do
		-- somebody still on their way is left alone until they have arrived
		if move.ready and not going[move.id] then
			table.insert(to[move.to], byRoot[move.id])
		end
	end
	order(way, "A", to.A)
	order(way, "B", to.B)
end

---------------------------------------------------------------------------
-- Lifts
---------------------------------------------------------------------------
local function show(way: Way)
	local ride = way.ride
	local toB = ride.to == "B"
	way.folder:SetAttribute("Open", if ride.phase == "Idle" or ride.phase == "Opening" then ride.to else "")
	way.folder:SetAttribute("Speed", if ride.phase == "Riding" then math.round(ride.speed * 2) / 2 * (if toB then 1 else -1) else 0)
	if way.align then
		way.align.Position = way.ends[ride.to]
		way.align.MaxVelocity = if ride.phase == "Riding" then ride.speed else 0
	end
end

local function tell(way: Way, what: string)
	for _, fn in rideHeard do
		task.spawn(fn, way.id, what, way.ride.to)
	end
end

function PassageService.ride(id: string): boolean
	local way = ways[id]
	if not (way and way.ride and way.ride:start()) then
		return false
	end
	show(way)
	tell(way, "departed")
	return true
end

function PassageService.turnBack(id: string): boolean
	local way = ways[id]
	if not (way and way.ride and way.ride:turnBack()) then
		return false
	end
	show(way)
	tell(way, "turned")
	return true
end

local function stepRide(way: Way, dt: number)
	local ride = way.ride
	if ride.phase == "Idle" then
		return
	end
	local seen = { twin = true, all = { A = true, B = true }, any = { A = false, B = false }, riders = 0, gone = nil :: number? }
	local list: { Inside } = {}
	for player, seat in seats do
		local char, root = bodyOf(player)
		if seat.way == way and char and root and inCabin(way, ride.side, root.Position) then
			local mover, moverRoot = moverOf(char, root)
			table.insert(list, { mover = mover, root = moverRoot, player = player, side = ride.side, s = 0, passive = false, ready = true })
			seen.riders += 1
			seen.twin = seen.twin and seat.ready[other(ride.side)] >= 1
			for _, side in { "A", "B" } do
				seen.all[side] = seen.all[side] and seat.ready[side] >= 2
				seen.any[side] = seen.any[side] or seat.ready[side] >= 2
			end
		end
	end
	if way.align then
		local floor = way.copies.A.model.PrimaryPart :: BasePart
		if ride.phase == "Riding" then
			seen.gone = way.def.length * (1 - (way.ends[ride.to] - floor.Position).Magnitude / (way.ends.A - way.ends.B).Magnitude)
		end
	elseif ride.phase == "Riding" then
		for _, inst in CollectionService:GetTagged(Config.CarryTag) do
			local root = if inst:IsA("Model") then inst.PrimaryPart else inst
			if root and root:IsA("BasePart") and root:IsDescendantOf(workspace) and inCabin(way, ride.side, root.Position) then
				table.insert(list, { mover = inst :: any, root = root, player = nil, side = ride.side, s = 0, passive = true, ready = true })
			end
		end
	end
	local happened = ride:step(dt, seen)
	if happened == "shift" then
		order(way, ride.side, list)
	elseif happened == "fault" then
		log(way.id, "the far end did not load in time, the lift goes back")
		tell(way, "fault")
	elseif happened then
		tell(way, happened)
	end
	show(way)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
local function addPlayer(player: Player)
	seats[player] = { way = nil, side = "A", focus = nil, focused = false, ready = { A = 0, B = 0 }, heard = {} }
end

local function removePlayer(player: Player)
	local seat = seats[player]
	seats[player], preparing[player] = nil, nil
	if seat and seat.focus then
		seat.focus:Destroy()
	end
end

-- A machine only says what it has loaded. A false answer harms nobody but the player who sends it.
local function heard(player: Player, what: unknown, id: unknown, a: unknown, b: unknown)
	local seat = seats[player]
	if not seat or (what ~= "prepared" and what ~= "ready") or os.clock() - (seat.heard[what :: string] or -1) < 0.1 then
		return
	end
	seat.heard[what :: string] = os.clock()
	if what == "prepared" and preparing[player] then
		preparing[player].ready = true
	elseif what == "ready" and seat.way and id == seat.way.id and typeof(a) == "number" and typeof(b) == "number" then
		seat.ready = { A = math.clamp(math.floor(a), 0, 2), B = math.clamp(math.floor(b), 0, 2) }
	end
end

function PassageService.start()
	if started then
		return
	end
	started = true
	event = Instance.new("RemoteEvent")
	event.Name = "PassageEvent"
	event.Parent = ReplicatedStorage
	event.OnServerEvent:Connect(heard)
	focusFolder = Instance.new("Folder")
	focusFolder.Name = "PassageFocus"
	focusFolder.Parent = workspace
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
	local folder = workspace:FindFirstChild(Config.Folder)
	for _, child in if folder then folder:GetChildren() else {} do
		PassageService.register(child.Name, child)
	end
	-- the game has no shared Scheduler yet: one Heartbeat for everything here, idle while nobody is near a way
	local sinceNear, sinceTick = 0, 0
	RunService.Heartbeat:Connect(function(dt) -- smooth: ok started once, lives as long as the game
		sinceNear += dt
		sinceTick += dt
		if sinceNear >= Config.NearEvery then
			sinceNear = 0
			if next(ways) then
				lookNear()
			end
		end
		if next(going) then
			settle() -- every frame, but only during the moment of a change
		end
		if sinceTick >= Config.Tick then
			local step = sinceTick
			sinceTick = 0
			local used: { [Way]: boolean } = {}
			for _, seat in seats do
				if seat.way then
					used[seat.way] = true
				end
			end
			for _, way in ways do
				if way.ride then
					stepRide(way, step)
				elseif used[way] then
					stepBend(way)
				end
			end
		end
	end)
end

return PassageService
