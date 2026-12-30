--!strict
-- Purpose: the player's side of a way: says what is loaded, makes the change between the two copies so that nobody sees it,
--   opens doors, slides the shaft past a lift.
-- Dependencies: PassageConfig, RemoteEvent PassageEvent, Workspace.Passages.
-- Public: start(), onShift(fn(delta, id)): for whatever remembers a place in the world (camera smoothing, a dash, an aim),
--   along(): (id?, 0..1), how far through the way you are, the same number in both copies: drive light, fog and sound from it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("PassageConfig")) :: any
local Core = require(script.Parent:WaitForChild("PassageCore")) :: any

local PassageView = {}

type Near = { id: string, parts: number, radius: number, ends: { [string]: Vector3 }, counts: { [string]: number }, level: { [string]: number }, rings: number, speed: number, path: { Vector3 }?, length: number }
type Cover = { root: BasePart, delta: CFrame, shown: CFrame, vel: Vector3, stop: number, raw: CFrame?, set: CFrame?, near: number }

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

local function shift(id: string, to: string, at: number, delta: CFrame, movers: { any })
	while workspace:GetServerTimeNow() < at do
		RunService.Heartbeat:Wait()
	end
	local target = copyOf(id, to)
	local origin = copyOf(id, if to == "A" then "B" else "A")
	local mine = false
	for _, entry in movers do
		local mover = entry.mover
		if typeof(mover) ~= "Instance" or not mover:IsA("PVInstance") or not mover:IsDescendantOf(workspace) then
			continue -- a thing this machine does not have
		end
		local root: BasePart? = if mover:IsA("BasePart") then mover else (mover:FindFirstChild("HumanoidRootPart") or (mover :: any).PrimaryPart) :: any
		if not root then
			continue
		end
		clearTrails(mover)
		if holds(mover) then
			mine = true
			local vel, spin = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
			mover:PivotTo(delta * mover:GetPivot())
			root.AssemblyLinearVelocity = delta.Rotation * vel
			root.AssemblyAngularVelocity = delta.Rotation * spin
		end
		if mover ~= player.Character then -- also the horse we only sit behind on: it is somebody else's to move
			local cf = if holds(mover) then root.CFrame else delta * root.CFrame
			covers[root] = { root = root, delta = delta, shown = cf, vel = if holds(mover) then root.AssemblyLinearVelocity else delta.Rotation * root.AssemblyLinearVelocity, stop = os.clock() + Config.Shift.Cover, near = 0 }
		end
	end
	if mine then
		local cam = workspace.CurrentCamera
		cam.CFrame = delta * cam.CFrame
		cam.Focus = delta * cam.Focus
		handSounds(origin, target)
		for _, fn in listeners do
			fn(delta, id)
		end
	end
end

-- Somebody else's move reaches this machine a moment later than our own. Until then they are drawn where they really are:
-- set just before the picture, put back before the physics, so nothing fights with their own machine.
local function drawCovers(dt: number)
	for root, c in covers do
		if not root.Parent or os.clock() > c.stop then
			covers[root] = nil
			continue
		end
		local raw = root.CFrame
		local guess = c.shown + c.vel * dt
		if (raw.Position - guess.Position).Magnitude < Config.Shift.Near then
			c.near += dt -- arrived by itself; watched a moment longer, a late message can still throw it back
			c.shown, c.raw, c.set = raw, nil, nil
			if c.near > 0.25 then
				covers[root] = nil
			end
			continue
		end
		local moved = c.delta * raw
		c.shown = if (moved.Position - guess.Position).Magnitude < Config.Shift.Near then moved else guess
		c.raw, c.set = raw, c.shown
		root.CFrame = c.shown
	end
end

local function putBack()
	for root, c in covers do
		if c.raw and c.set and root.CFrame == c.set then
			root.CFrame = c.raw
		end
		c.raw, c.set = nil, nil
	end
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
	RunService.Stepped:Connect(putBack) -- smooth: ok started once, lives as long as the game
end

return PassageView
