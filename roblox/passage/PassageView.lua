--!strict
-- Purpose: the player's side of a way: says what is loaded, makes the change between the two copies so that nobody sees it,
--   opens doors, slides the shaft past a lift.
-- Dependencies: PassageConfig, PassageCore, PassageStandIn, RemoteEvent PassageEvent, Workspace.Passages.
-- Public: start(), onShift(fn(delta, id)): for whatever remembers a place in the world (camera smoothing, a dash, an aim),
--   drawnAt(root) -> CFrame, where somebody else is drawn,
--   along(): (id?, 0..1), how far through the way you are, the same number in both copies: drive light, fog and sound from it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("PassageConfig")) :: any
local Core = require(script.Parent:WaitForChild("PassageCore")) :: any
local StandIn = require(script.Parent:WaitForChild("PassageStandIn")) :: any

local PassageView = {}

type Near = { id: string, parts: number, radius: number, ends: { [string]: Vector3 }, counts: { [string]: number }, level: { [string]: number }, rings: number, speed: number, path: { Vector3 }?, length: number }
type Cover = { root: BasePart, delta: CFrame, shown: CFrame, vel: Vector3, stop: number, near: number, stand: any }

local player = Players.LocalPlayer
local event: RemoteEvent
local near: Near?
local prepare: { place: Vector3, radius: number, count: number }?
local covers: { [BasePart]: Cover } = {}
local listeners: { (CFrame, string) -> () } = {}
local doorState: { [BasePart]: boolean } = {}
local token = 0

local function folderOf(id: string): Instance?
	local all = workspace:FindFirstChild(Config.Folder)
	return all and all:FindFirstChild(id)
end

local function copyOf(id: string, side: string): Model?
	local folder = folderOf(id)
	local m = folder and folder:FindFirstChild(if folder:GetAttribute("Kind") == "Open" then "A" else side)
	return if m and m:IsA("Model") then m else nil
end

function PassageView.onShift(fn: (CFrame, string) -> ())
	table.insert(listeners, fn)
end

function PassageView.along(): (string?, number)
	local now = near
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (now and root and root:IsA("BasePart")) then
		return nil, 0
	end
	for _, side in { "A", "B" } do
		local model = copyOf(now.id, side)
		local base, path = model and model.PrimaryPart, model and model:FindFirstChild("Path")
		if base and path and not now.path then
			local points, n = {}, 1
			while path:FindFirstChild(tostring(n)) do
				table.insert(points, base.CFrame:PointToObjectSpace((path:FindFirstChild(tostring(n)) :: BasePart).Position))
				n += 1
			end
			now.path, now.length = points, Core.measure(points) -- the same line in both copies
		end
		if base and now.path and now.length > 0 then
			local s, off = Core.along(now.path, base.CFrame:PointToObjectSpace(root.Position))
			if off <= Config.Bend.Width then
				return now.id, s / now.length
			end
		end
	end
	return nil, 0
end

---------------------------------------------------------------------------
-- What is loaded
---------------------------------------------------------------------------
local function countAround(place: Vector3, radius: number): number
	local roots = {}
	for _, name in Config.MapRoots do
		table.insert(roots, workspace:FindFirstChild(name))
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = roots
	return #workspace:GetPartBoundsInRadius(place, radius, params)
end

-- 0 not there, 1 the copy itself is there, 2 the place behind its door too
local function levelOf(now: Near, side: string): number
	local model = copyOf(now.id, side)
	if not (model and model.PrimaryPart) then
		return 0
	end
	local parts = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	if parts < now.parts * Config.TwinShare then
		return 0
	end
	return if countAround(now.ends[side], now.radius) >= now.counts[side] * Config.TwinShare then 2 else 1
end

local function moveDoor(door: BasePart, open: boolean)
	if doorState[door] == open then
		return
	end
	doorState[door] = open
	local shut = door:GetAttribute("Shut")
	if typeof(shut) ~= "CFrame" then
		shut = door.CFrame
		door:SetAttribute("Shut", shut)
	end
	door.CanCollide = not open
	TweenService:Create(door, TweenInfo.new(Config.Ride.Closing, Enum.EasingStyle.Quad), {
		CFrame = if open then (shut :: CFrame) * CFrame.new(0, door.Size.Y * 0.95, 0) else shut,
	}):Play()
end

local function doors(now: Near)
	local folder = folderOf(now.id)
	if not folder then
		return
	end
	local bend = folder:GetAttribute("Kind") == "Bend"
	for _, side in { "A", "B" } do
		local model = folder:FindFirstChild(side)
		local door = model and model:FindFirstChild("Door", true)
		if door and door:IsA("BasePart") then
			moveDoor(door, now.level[side] >= 2 and (bend or folder:GetAttribute("Open") == side))
		end
	end
end

-- twice a second while something is still missing, and never while nobody asks
local function watch(mine: number)
	while token == mine and (near or prepare) do
		local want = prepare
		if want and countAround(want.place, want.radius) >= want.count * Config.TwinShare then
			prepare = nil
			event:FireServer("prepared")
		end
		local now = near
		if now then
			local changed = false
			for _, side in { "A", "B" } do
				local level = if now.level[side] >= 2 and copyOf(now.id, side) then 2 else levelOf(now, side)
				changed = changed or level ~= now.level[side]
				now.level[side] = level
			end
			if changed then
				event:FireServer("ready", now.id, now.level.A, now.level.B)
			end
			doors(now)
		end
		task.wait(Config.ReadyEvery)
	end
end

local function look()
	token += 1
	task.spawn(watch, token)
end

---------------------------------------------------------------------------
-- The change
---------------------------------------------------------------------------
-- fires, drips and hums run on: the same sound of the other copy goes on where this one is
local function handSounds(from: Model?, to: Model?)
	if not (from and to) then
		return
	end
	local at: { [string]: { Sound } } = {}
	for _, d in from:GetDescendants() do
		if d:IsA("Sound") then
			local key = (d.Parent :: Instance).Name .. "/" .. d.Name
			at[key] = at[key] or {}
			table.insert(at[key], d)
		end
	end
	for _, d in to:GetDescendants() do
		if d:IsA("Sound") then
			local list = at[(d.Parent :: Instance).Name .. "/" .. d.Name]
			local twin = list and table.remove(list, 1)
			if twin then
				d.TimePosition = twin.TimePosition
			end
		end
	end
end

local function clearTrails(mover: Instance)
	for _, d in mover:GetDescendants() do
		if d:IsA("Trail") then
			d:Clear() -- else the ribbon of a blade is drawn from one end of the world to the other
		end
	end
end

local function holds(mover: Instance): boolean
	local char = player.Character
	if not char then
		return false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	return mover == char or (hum ~= nil and hum.SeatPart ~= nil and (hum.SeatPart :: Instance):IsDescendantOf(mover))
end

-- who sits on it, for a horse or a cart
local function riders(mover: Instance): { Instance }
	local list: { Instance } = { mover }
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		if char and char ~= mover and seat and seat:IsDescendantOf(mover) then
			table.insert(list, char)
		end
	end
	return list
end

local function shift(id: string, to: string, at: number, delta: CFrame, movers: { any })
	local own: { { mover: PVInstance, root: BasePart } }, waiting: { Cover } = {}, {}
	for _, entry in movers do
		local mover = entry.mover
		if typeof(mover) ~= "Instance" or not mover:IsA("PVInstance") or not mover:IsDescendantOf(workspace) then
			continue -- a thing this machine does not have
		end
		local root: BasePart? = if mover:IsA("BasePart") then mover else (mover:FindFirstChild("HumanoidRootPart") or (mover :: any).PrimaryPart) :: any
		if not root then
			continue
		elseif holds(mover) then
			table.insert(own, { mover = mover, root = root })
			continue
		end
		-- the likeness is made before the change, one a frame, and waits where it will be needed: nobody looks there yet
		local stand = StandIn.make(riders(mover))
		stand:show(delta)
		table.insert(waiting, { root = root, delta = delta, shown = root.CFrame, vel = root.AssemblyLinearVelocity, stop = at, near = 0, stand = stand })
		if workspace:GetServerTimeNow() < at then
			RunService.Heartbeat:Wait()
		end
	end
	while workspace:GetServerTimeNow() < at do
		RunService.Heartbeat:Wait()
	end
	local target = copyOf(id, to)
	local origin = copyOf(id, if to == "A" then "B" else "A")
	for _, o in own do
		clearTrails(o.mover)
		local vel, spin = o.root.AssemblyLinearVelocity, o.root.AssemblyAngularVelocity
		o.mover:PivotTo(delta * o.mover:GetPivot())
		o.root.AssemblyLinearVelocity = delta.Rotation * vel
		o.root.AssemblyAngularVelocity = delta.Rotation * spin
	end
	for _, c in waiting do
		if covers[c.root] then
			covers[c.root].stand:destroy()
		end
		-- a message that came late: they may be over there already
		local there = target and target.PrimaryPart and origin and origin.PrimaryPart
			and (c.root.Position - target.PrimaryPart.Position).Magnitude < (c.root.Position - origin.PrimaryPart.Position).Magnitude
		c.shown = if there then c.root.CFrame else delta * c.root.CFrame
		c.vel = if there then c.root.AssemblyLinearVelocity else delta.Rotation * c.root.AssemblyLinearVelocity
		c.stop = os.clock() + Config.Shift.Cover
		covers[c.root] = c
	end
	if #own > 0 then
		local cam = workspace.CurrentCamera
		cam.CFrame = delta * cam.CFrame
		cam.Focus = delta * cam.Focus
		handSounds(origin, target)
		for _, fn in listeners do
			fn(delta, id)
		end
	end
end

-- Somebody else's move reaches this machine a moment later than our own. Until then their likeness goes on where they really are.
local function drawCovers(dt: number)
	for root, c in covers do
		if not root.Parent or os.clock() > c.stop then
			c.stand:destroy()
			covers[root] = nil
			continue
		end
		local raw = root.CFrame
		local guess = c.shown + c.vel * dt
		if (raw.Position - guess.Position).Magnitude < Config.Shift.Near then
			if c.near == 0 then
				clearTrails(if root.Parent:IsA("Model") then root.Parent else root) -- the blade's ribbon would hang between the two places
			end
			c.near += dt -- arrived by itself; watched a moment longer, a late message can still throw it back
			c.shown, c.vel = raw, root.AssemblyLinearVelocity
			c.stand:hide()
			if c.near > 0.25 then
				c.stand:destroy()
				covers[root] = nil
			end
			continue
		end
		local moved = c.delta * raw
		if (moved.Position - guess.Position).Magnitude < Config.Shift.Near then
			c.shown, c.vel = moved, c.delta.Rotation * root.AssemblyLinearVelocity
		else
			c.shown = guess -- between the two places: the engine glides from one to the other for a picture or two
		end
		c.stand:show(c.shown * raw:Inverse())
	end
end

-- Where somebody is drawn at this moment. For anything on this machine that measures to somebody else (an aim, a name over a head).
function PassageView.drawnAt(root: BasePart): CFrame
	local c = covers[root]
	return if c then c.shown else root.CFrame
end

-- the cabin stands still, the shaft slides past: nobody has to be carried, so nobody shakes
local function slide(dt: number)
	local now = near
	local folder = now and folderOf(now.id)
	local speed = folder and folder:GetAttribute("Speed")
	if not (now and folder and typeof(speed) == "number" and folder:GetAttribute("Kind") == "Cabin") then
		return
	end
	now.speed += (speed - now.speed) * math.min(dt * 8, 1) -- the server speaks ten times a second, the eye sees sixty
	if math.abs(now.speed) < 0.05 then
		return
	end
	local gap = Config.Ride.Rings
	local before = now.rings
	now.rings = (before + now.speed * dt) % gap
	for _, side in { "A", "B" } do
		local model = folder:FindFirstChild(side)
		local rings = model and model:FindFirstChild("Rings")
		for _, ring in if rings then rings:GetChildren() else {} do
			if ring:IsA("PVInstance") then
				ring:PivotTo(ring:GetPivot() + Vector3.new(0, now.rings - before, 0))
			end
		end
	end
end

function PassageView.start()
	event = ReplicatedStorage:WaitForChild("PassageEvent") :: RemoteEvent
	event.OnClientEvent:Connect(function(kind: string, ...: any)
		if kind == "near" then
			local id, parts, radius, ends, counts = ...
			near = { id = id, parts = parts, radius = radius, ends = ends, counts = counts, level = { A = 0, B = 0 }, rings = 0, speed = 0, path = nil, length = 0 }
			look()
		elseif kind == "far" then
			near = nil
			table.clear(doorState)
		elseif kind == "prepare" then
			local place, radius, count = ...
			prepare = { place = place, radius = radius, count = count }
			look()
		elseif kind == "shift" then
			shift(...)
		end
	end)
	RunService.RenderStepped:Connect(function(dt) -- smooth: ok started once, lives as long as the game
		if next(covers) then
			drawCovers(dt)
		end
		slide(dt)
	end)
end

return PassageView
