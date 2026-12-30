-- Passage: lifts, stairs and bends without a loading screen. One undo step. Without ways in Workspace.Passages it does nothing.
local JOBS = {
	{ "ReplicatedStorage", "Passage", "ModuleScript", "PassageConfig", [===[
--!strict
-- Purpose: every number of the Passage service, and the ways of the world with their planned places.
-- Dependencies: none.
-- Public: a table. Heights marked PLANNED come from WORLD-JOINS-PLAN-v3-1.md and are read again in Studio.

export type Way = {
	kind: string, -- "Bend" (walked, closed, exists twice) | "Cabin" (closed lift, exists twice) | "Open" (a floor that really moves)
	from: Vector3?, to: Vector3?, -- PLANNED places, for whoever builds the two models
	link: number?, core: { number }?, width: number?, -- Bend, see Bend below
	length: number?, shortest: number?, -- Cabin and Open: studs of shaft, seconds the ride lasts at least
	radius: number?, -- studs round the exit that must be there: 320 for a room or street, 640 for a view
}

local Config = {
	Folder = "Passages", -- Workspace.Passages.<id> with the models A and B
	CarryTag = "PassageCarry", -- things that go through with people: foes, carts, loot bags
	-- what counts when a machine compares its world with the server's: only what the map puts there
	MapRoots = { "ElysiumMap", "LiveCities", "Passages" },

	-- PLANNED heights of the layers. The four lowest are proposals of the underground sea thread. Nothing reads them yet but
	-- the map builders. Everything under Workspace.FallenPartsDestroyHeight is destroyed: it has to be FallHeight first.
	Layers = {
		MineFloor = -366, UnderRoof = -2640, UnderWater = -3000, UnderFloor = -3240, UnderDeepest = -3400, CoreWater = -6400, CoreFloor = -8000,
		FallHeight = -9000,
	},

	Ask = 100, -- studs from a way at which its far end starts to load
	LetGo = 200, -- studs at which the far end is let go again
	NearEvery = 0.5, -- seconds between looks at who is near a way
	Tick = 0.1, -- seconds between decisions inside a way, only while somebody is in one
	TwinShare = 0.95, -- share of the server's parts that must be on a player's machine
	CountEvery = 60, -- seconds the server keeps a count of the parts round an exit
	ReadyEvery = 0.5, -- seconds between checks on the player's machine
	Radius = 320,

	Bend = {
Link = 90, -- studs: people closer than this along the way are brought into one copy. The longest sight inside may be 45: two
		-- riders racing at each other come 45 nearer before both machines have made the change
		Margin = 45, -- studs of way before and after the core that exist twice as well
		Width = 14, -- studs from the middle line that still count as inside
		Stick = 15, -- studs by which another gap must be larger before a long row of people is cut there instead
		Patience = 0.8, -- seconds a group waits for one of them whose machine has not loaded the other copy
	},
	Shift = {
		Lead = { 0.15, 0.5 }, -- seconds between the order and the move: the slowest ping plus LeadExtra, within these
		LeadExtra = 0.08,
		Wait = 1, -- seconds a player's machine gets to move itself before the server does it
		Cover = 1.5, -- seconds somebody else is drawn in the right copy while their own move is still on its way
		Near = 25, -- studs within which an incoming position is believed
	},
	Ride = {
		Cruise = 16, Slow = 6, -- studs a second
		Closing = 1.2, -- seconds the doors need
		Grace = 10, -- seconds a cabin waits at the end for the slowest once somebody is ready
		GiveUp = 45, -- seconds late after which it goes back: a fault, and logged
		Rings = 12, -- studs between two rings of a shaft that slides past
	},

	Ways = {
		AxholmGallery = { kind = "Bend", from = Vector3.new(-12250, -366, -2900), to = Vector3.new(-12250, -2640, -2900) },
		RopeWinch = { kind = "Open", from = Vector3.new(-12400, -2640, -2400), to = Vector3.new(-12400, -2980, -2400), length = 340, shortest = 13, radius = 640 },
		LongStair = { kind = "Bend", to = Vector3.new(-1710, -3000, -6150) },
		DrownedStair = { kind = "Bend", to = Vector3.new(-5990, -2960, 4040) },
		SmugglersRope = { kind = "Bend", to = Vector3.new(1232, -2856, -2590) },
		WallLift = { kind = "Open", length = 320, shortest = 5 },
		HearthholmDelve = { kind = "Cabin", length = 130, shortest = 8 }, -- the first test in the playtest file
	} :: { [string]: Way },
}

return Config
]===] },
	{ "ReplicatedStorage", "Passage", "ModuleScript", "PassageCore", [===[
--!strict
-- Purpose: who belongs in which copy of a way that exists twice. Pure sums, no instances, tested outside Studio.
-- Dependencies: none.
-- Public: PassageCore.measure(path), along(path, p), check(shape), plan(members, shape), lead(pings, cfg).
--
-- A bend exists twice, A above and B below. People never notice as long as three things hold:
-- whoever leaves at A's end is in copy A, whoever leaves at B's end is in copy B, and two people who
-- could see each other are in the same copy. plan() works out who has to change for that.

local PassageCore = {}

export type Member = { id: any, side: string, s: number, passive: boolean?, ready: boolean? } -- s: studs along the way
export type Shape = { length: number, core: { number }, link: number, stick: number }
export type Move = { id: any, to: string, ready: boolean }

function PassageCore.measure(path: { Vector3 }): number
	local sum = 0
	for i = 2, #path do
		sum += (path[i] - path[i - 1]).Magnitude
	end
	return sum
end

-- how far along the way a place is, and how far off its middle line
function PassageCore.along(path: { Vector3 }, p: Vector3): (number, number)
	local best, bestS, run = (p - path[1]).Magnitude, 0, 0
	for i = 2, #path do
		local a, ab = path[i - 1], path[i] - path[i - 1]
		local len = ab.Magnitude
		if len > 0 then
			local u = math.clamp((p - a):Dot(ab) / (len * len), 0, 1)
			local off = (p - (a + ab * u)).Magnitude
			if off < best then
				best, bestS = off, run + u * len
			end
		end
		run += len
	end
	return bestS, best
end

-- a bend that is too short cannot keep two people together: say so when the map is loaded, not in a fight
function PassageCore.check(shape: Shape, margin: number): string?
	local c1, c2 = shape.core[1], shape.core[2]
	if c2 - c1 <= shape.link then
		return ("the core is %d studs, it must be longer than the link of %d"):format(c2 - c1, shape.link)
	elseif c1 < margin or shape.length - c2 < margin then
		return ("before and after the core %d studs must exist twice, there are %d and %d"):format(margin, c1, shape.length - c2)
	end
	return nil
end

-- cuts a row of people (sorted by s) at its widest gap until no piece reaches out at both ends.
-- A gap where the copies already differ wins by `stick`, so nobody in the middle is sent to and fro.
local function pieces(row: { Member }, from: number, to: number, shape: Shape, out: { { number } })
	local atA, atB = false, false
	for i = from, to do
		if not row[i].passive then
			atA = atA or row[i].s < shape.core[1]
			atB = atB or row[i].s > shape.core[2]
		end
	end
	if not (atA and atB) then
		table.insert(out, { from, to, if atA then -1 elseif atB then 1 else 0 })
		return
	end
	local cut, widest = from, -1
	for i = from, to - 1 do
		local gap = row[i + 1].s - row[i].s + (if row[i].side ~= row[i + 1].side then shape.stick else 0)
		if gap > widest then
			cut, widest = i, gap
		end
	end
	pieces(row, from, cut, shape, out)
	pieces(row, cut + 1, to, shape, out)
end

function PassageCore.plan(members: { Member }, shape: Shape): { Move }
	local row = table.clone(members)
	table.sort(row, function(a, b) return a.s < b.s end)
	local moves: { Move } = {}
	local first = 1
	for i = 1, #row do
		if i == #row or row[i + 1].s - row[i].s > shape.link then
			local cut: { { number } } = {}
			pieces(row, first, i, shape, cut)
			for _, piece in cut do
				local side: string? = if piece[3] < 0 then "A" elseif piece[3] > 0 then "B" else nil
				if not side then
					-- nobody is on the way out: the fewest have to change, and things alone stay where they are
					local a, b = 0, 0
					for k = piece[1], piece[2] do
						if not row[k].passive then
							if row[k].side == "A" then a += 1 else b += 1 end
						end
					end
					side = if a + b == 0 then nil elseif b > a then "B" else "A"
				end
				for k = piece[1], piece[2] do
					if side and row[k].side ~= side then
						table.insert(moves, { id = row[k].id, to = side, ready = row[k].ready ~= false })
					end
				end
			end
			first = i + 1
		end
	end
	return moves
end

-- seconds between the order to move and the move: long enough to reach the slowest of them first
function PassageCore.lead(pings: { number }, cfg: { Lead: { number }, LeadExtra: number }): number
	local worst = 0
	for _, ping in pings do
		worst = math.max(worst, ping)
	end
	return math.clamp(worst + cfg.LeadExtra, cfg.Lead[1], cfg.Lead[2])
end

return PassageCore
]===] },
	{ "ReplicatedStorage", "Passage", "ModuleScript", "PassageRide", [===[
--!strict
-- Purpose: one lift ride as a sum: doors, speed, slowing while the world loads, turning round, giving up.
-- Dependencies: none. Pure, tested outside Studio.
-- Public: PassageRide.new(settings) -> ride; ride:start(), ride:turnBack(), ride:step(dt, seen) -> event?

local PassageRide = {}
PassageRide.__index = PassageRide

export type Settings = { length: number, shortest: number, cruise: number, slow: number, closing: number, grace: number, giveUp: number, twin: boolean }
-- what the server sees: is the other copy there for everybody in the cabin, is the place at an end there for all, for anyone
export type Seen = { twin: boolean, all: { [string]: boolean }, any: { [string]: boolean }, riders: number, gone: number? }
export type Ride = typeof(setmetatable({} :: {
	set: Settings, phase: string, side: string, from: string, to: string, gone: number, speed: number, clock: number, late: number,
}, PassageRide))

local function other(side: string): string
	return if side == "A" then "B" else "A"
end

function PassageRide.new(set: Settings): Ride
	return setmetatable({ set = set, phase = "Idle", side = "A", from = "A", to = "A", gone = 0, speed = 0, clock = 0, late = 0 }, PassageRide)
end

function PassageRide.top(self: Ride): number -- never faster than the shortest ride allows
	return math.min(self.set.cruise, self.set.length / self.set.shortest)
end

function PassageRide.start(self: Ride): boolean
	if self.phase ~= "Idle" then
		return false
	end
	self.phase, self.from, self.to, self.gone, self.clock, self.late = "Closing", self.to, other(self.to), 0, 0, 0
	return true
end

-- the lever inside, pulled halfway: back as far as it came
function PassageRide.turnBack(self: Ride): boolean
	if self.phase == "Closing" then
		self.phase, self.to = "Opening", self.from
		self.clock = 0
		return true
	elseif self.phase ~= "Riding" then
		return false
	end
	self.from, self.to = self.to, self.from
	self.gone, self.late, self.speed = self.set.length - self.gone, 0, 0
	return true
end

-- events: "shift" (everybody in the cabin goes to copy ride.side now), "arrived", "fault" (late for too long, goes back)
function PassageRide.step(self: Ride, dt: number, seen: Seen): string?
	local set = self.set
	if self.phase == "Closing" or self.phase == "Opening" then
		self.clock += dt
		if self.clock >= set.closing then
			local opened = self.phase == "Opening"
			self.phase = if opened then "Idle" else "Riding"
			return if opened then "arrived" else nil
		end
		return nil
	elseif self.phase ~= "Riding" then
		return nil
	end
	if set.twin and self.side ~= self.to and self.gone >= set.length / 2 and (seen.twin or seen.riders == 0) then
		self.side = self.to
		return "shift"
	end
	local there = (self.side == self.to or not set.twin) and (seen.all[self.to] or seen.riders == 0)
	if not there and self.late > set.grace and seen.any[self.to] and (self.side == self.to or not set.twin) then
		there = true -- the ones who are ready get out, the slow one's own door opens a little later
	end
	local want = self:top()
	local left = set.length - self.gone
	if not there then
		want = math.clamp(want * left / (set.length / 2), math.min(set.slow, want), want)
	end
	if there then
		want = math.min(want, math.max(math.sqrt(2 * 7 * left), 1.5)) -- brakes before the end, so the shaft never stops dead
	end
	self.speed += math.clamp(want - self.speed, -8 * dt, 8 * dt) -- gently, nobody is thrown about
	self.gone = seen.gone or self.gone + self.speed * dt
	local last = set.length - set.slow -- as long as the end is not there, the shaft simply goes on
	if not there and self.gone >= last then
		self.gone = last
		self.late += dt
		if seen.gone then
			self.speed = 0 -- a floor that really moves has no endless shaft: it waits just before the end
		end
		if self.late >= set.giveUp then
			self:turnBack()
			return "fault"
		end
	elseif self.gone >= set.length - (if seen.gone then 0.3 else 0.05) then
		self.gone, self.speed, self.phase, self.clock = set.length, 0, "Opening", 0
	end
	return nil
end

return PassageRide
]===] },
	{ "ReplicatedStorage", "Passage", "ModuleScript", "PassageStandIn", [===[
--!strict
-- Purpose: a likeness of somebody else (or a thing), shown in the copy of a way we have just changed to, for the fraction of a second
--   until their own move reaches this machine. The real body is never touched: Studio showed (Dec 30) that a machine which writes the
--   place of a body it does not own stops hearing where that body goes, for as long as it writes and 0.2 s longer.
-- Dependencies: none.
-- Public: make(sources) -> standIn; standIn:show(offset): stands where offset * the real parts are, with their pose; :hide(); :destroy().

local CollectionService = game:GetService("CollectionService")

local PassageStandIn = {}
PassageStandIn.__index = PassageStandIn

export type StandIn = typeof(setmetatable({} :: { models: { Instance }, real: { BasePart }, like: { BasePart }, at: { CFrame }, up: boolean }, PassageStandIn))

local folder: Folder?
local function home(): Folder
	local now = folder
	if not now or not now.Parent then
		now = Instance.new("Folder")
		now.Name = "PassageStandIns"
		now.Parent = workspace
		folder = now
	end
	return now :: Folder
end

-- everything that acts by itself goes: what is left only shows
local function still(d: Instance): boolean
	return not (d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Constraint") or d:IsA("NoCollisionConstraint") or d:IsA("JointInstance")
		or d:IsA("WeldConstraint") or d:IsA("Animator") or d:IsA("ProximityPrompt") or d:IsA("Trail"))
end

local function pair(real: Instance, like: Instance, a: { BasePart }, b: { BasePart })
	if real:IsA("BasePart") and like:IsA("BasePart") then
		like.Anchored, like.CanCollide, like.CanTouch, like.CanQuery = true, false, false, false
		table.insert(a, real)
		table.insert(b, like)
	elseif like:IsA("Humanoid") then -- stays for the clothes it draws
		like.EvaluateStateMachine, like.BreakJointsOnDeath, like.RequiresNeck = false, false, false
		like.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	for _, tag in CollectionService:GetTags(like) do
		CollectionService:RemoveTag(like, tag)
	end
	-- a copy keeps the order of the children and leaves out those that may not be copied
	local theirs = like:GetChildren()
	local n = 0
	for _, child in real:GetChildren() do
		if child.Archivable then
			n += 1
			local twin = theirs[n]
			if not twin or twin.ClassName ~= child.ClassName then
				break
			elseif still(twin) then
				pair(child, twin, a, b)
			else
				twin:Destroy()
			end
		end
	end
end

function PassageStandIn.make(sources: { Instance }): StandIn
	local self = setmetatable({ models = {}, real = {}, like = {}, at = {}, up = false }, PassageStandIn)
	for _, source in sources do
		local may = source.Archivable
		source.Archivable = true
		local model = source:Clone()
		source.Archivable = may
		if model then
			model.Name = "StandIn"
			pair(source, model, self.real, self.like)
			table.insert(self.models, model)
		end
	end
	return self
end

function PassageStandIn.show(self: StandIn, offset: CFrame)
	for i, part in self.real do
		self.at[i] = offset * part.CFrame
	end
	workspace:BulkMoveTo(self.like, self.at, Enum.BulkMoveMode.FireCFrameChanged)
	if not self.up then
		self.up = true
		for _, model in self.models do
			model.Parent = home()
		end
	end
end

function PassageStandIn.hide(self: StandIn)
	if self.up then
		self.up = false
		for _, model in self.models do
			model.Parent = nil
		end
	end
end

function PassageStandIn.destroy(self: StandIn)
	for _, model in self.models do
		model:Destroy()
	end
	table.clear(self.models)
	table.clear(self.real)
	table.clear(self.like)
end

return PassageStandIn
]===] },
	{ "ReplicatedStorage", "Passage", "ModuleScript", "PassageView", [===[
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
]===] },
	{ "ServerScriptService", "", "ModuleScript", "PassageService", [===[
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
]===] },
	{ "ServerScriptService", "", "Script", "PassageServer", [===[
--!strict
-- Purpose: starts the Passage service.
-- Dependencies: ServerScriptService.PassageService.
-- Public: none. Put this Script in ServerScriptService, named "PassageServer".

require(script.Parent:WaitForChild("PassageService")).start()
]===] },
	{ "StarterPlayerScripts", "", "LocalScript", "PassageClient", [===[
--!strict
-- Purpose: starts the player's side of the Passage service.
-- Dependencies: ReplicatedStorage.Passage.PassageView.
-- Public: none. Put this LocalScript in StarterPlayerScripts, named "PassageClient".

require(game:GetService("ReplicatedStorage"):WaitForChild("Passage"):WaitForChild("PassageView")).start()
]===] },
}
local CH = game:GetService("ChangeHistoryService")
local rec = CH:TryBeginRecording("Install Passage")
for _, job in JOBS do
	local at: Instance = if job[1] == "StarterPlayerScripts" then game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts") else game:GetService(job[1])
	if job[2] ~= "" then
		local folder = at:FindFirstChild(job[2]) or Instance.new("Folder")
		folder.Name, folder.Parent = job[2], at
		at = folder
	end
	local it: any = at:FindFirstChild(job[4])
	if it and it.ClassName ~= job[3] then
		print("PASSAGE left alone, something else has the name", job[4])
	else
		if not it then
			it = Instance.new(job[3])
			it.Name = job[4]
		end
		it.Source, it.Parent = job[5], at
		print("PASSAGE installed", job[4])
	end
end
if not workspace:FindFirstChild("Passages") then
	local ways = Instance.new("Folder")
	ways.Name, ways.Parent = "Passages", workspace
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
