--!strict
-- Purpose: where a character stands when that is not plain ground: on a ship's planks, or in water over its feet. Gives CombatClient what Locomotion needs for it. Client only, looks only.
-- Dependencies: DeckLegs, WaterEdge, WeaponAnims, CharacterLayers; ReplicatedStorage.Ships (ShipClient, ShipSim) and Sea + SeaClock when they are in the place. Without them everything here answers nil.
-- Public: DeckStand.legs(char) -> DeckLegs.State; .slip(char, free, floors, dt) -> dx, dz (ShipClient.carry adds it to my place on the planks); .frame(char, root, stand, grounded, dt) -> Stand?;
--   .ground(stand, fn) / .onFoot(stand, fn): the same functions in the space of the planks; .hands(char, root, joints, stand, freeR, freeL, dt); .wade(char, root, stand); .rail(hull, side, z) -> Vector3?; .HOLDS
--
-- A foot that stands still on a deck moves through the world with the ship. So the walk is worked out in ship space, where the plank stands still too.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeckLegs = require(ReplicatedStorage:WaitForChild("DeckLegs")) :: any
local WaterEdge = require(ReplicatedStorage:WaitForChild("WaterEdge")) :: any
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local Layers = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any

local DeckStand = {}

local CFG = {
	BodyWide = 0.9, BodyLong = 1.1, -- studs from the middle of a body to the rail that catches it, and to a cabin wall or mast in the way
	SlidesBy = 5, -- studs/s somebody else moves over the planks beyond their own walking: they are sliding
	Shoulder = Vector3.new(1, 0.56, 0), -- where an arm begins, from the middle of the chest
	Rest = Vector3.new(1.25, -0.1, -1.1), -- where a hand looks for a hold
}

type Hold = { ax: number, ay: number, az: number, bx: number, by: number, bz: number }
-- What hands find along each hull, in ship space: its rail as a line from point to point, and its shrouds. A hull without a list offers nothing.
DeckStand.HOLDS = {} :: { [string]: { Hold } }
local RAILS: { [string]: { { number } } } = {}
local INSET: { [string]: number } = {} -- studs from a bulwark's outer edge to its inner side, where that is a wall and no rail
local function both(hull: string, rail: { { number } }, shrouds: { { number } })
	local list: { Hold } = {}
	for _, side in { -1, 1 } do
		for i = 1, #rail - 1 do
			local p, q = rail[i], rail[i + 1]
			table.insert(list, { ax = side * p[2], ay = p[3], az = p[1], bx = side * q[2], by = q[3], bz = q[1] })
		end
		for _, r in shrouds do
			table.insert(list, { ax = side * r[1], ay = r[2], az = r[3], bx = side * r[4], by = r[5], bz = r[6] })
		end
	end
	DeckStand.HOLDS[hull], RAILS[hull] = list, rail
end
-- Measured on the models (tools/animlab/holds.py): the rail as { z, x, top }, each shroud from its foot to a place 8 studs higher.
both("Skiff", { { -9.6, 1.52, 3.83 }, { -7.4, 2.21, 3.41 }, { -5.2, 2.77, 3.13 }, { -3.0, 3.15, 2.96 }, { -0.8, 3.32, 2.90 }, { 1.4, 3.31, 2.91 }, { 3.6, 3.19, 2.96 }, { 5.8, 2.94, 3.06 }, { 8.0, 2.57, 3.20 }, { 10.2, 2.13, 3.39 } },
	{  })
both("Coaster", { { -16.6, 2.66, 7.08 }, { -12.8, 4.08, 5.87 }, { -9.0, 5.12, 5.04 }, { -5.2, 5.79, 4.57 }, { -1.4, 6.08, 4.39 }, { 2.4, 6.06, 4.41 }, { 6.2, 5.85, 4.55 }, { 10.0, 5.44, 4.81 }, { 13.8, 4.87, 5.19 }, { 17.6, 4.21, 5.70 } },
	{ { 6.06, 4.32, -4.59, 4.21, 12.32, -4.32 }, { 6.25, 4.21, -2.16, 4.34, 12.21, -2.75 } })
both("BellTender", { { -19.5, 4.55, 5.74 }, { -15.0, 6.74, 5.07 }, { -10.6, 7.98, 4.61 }, { -6.1, 8.56, 4.35 }, { -1.7, 8.73, 4.26 }, { 2.8, 8.71, 4.25 }, { 7.3, 8.54, 4.28 }, { 11.7, 8.19, 4.32 }, { 16.2, 7.66, 4.38 }, { 20.7, 6.96, 4.47 } },
	{ { 8.03, 4.48, -11.34, 5.12, 12.48, -11.83 }, { 8.51, 4.28, -8.64, 5.43, 12.28, -10.20 } })
both("StormCutter", { { -28.7, 2.08, 8.29 }, { -22.1, 4.11, 7.20 }, { -15.6, 5.82, 6.46 }, { -9.0, 7.07, 6.04 }, { -2.4, 7.72, 5.88 }, { 4.1, 7.73, 5.90 }, { 10.7, 7.41, 6.09 }, { 17.2, 6.83, 6.43 }, { 23.8, 6.06, 6.95 }, { 30.4, 5.21, 7.62 } },
	{ { 7.65, 5.73, -5.94, 6.60, 13.73, -5.65 }, { 7.84, 5.69, -3.65, 6.77, 13.69, -3.70 }, { 7.95, 5.67, -1.35, 6.86, 13.67, -1.76 } })
both("Cog", { { -33.3, 9.82, 16.89 }, { -25.7, 11.93, 14.97 }, { -18.1, 13.46, 13.67 }, { -10.4, 14.39, 12.92 }, { -2.8, 14.73, 12.63 }, { 4.8, 14.70, 12.70 }, { 12.4, 14.27, 13.16 }, { 20.0, 13.16, 14.03 }, { 27.6, 11.18, 15.31 }, { 35.2, 8.08, 16.99 } },
	{ { 14.94, 12.42, -1.35, 13.11, 20.42, -1.23 }, { 14.94, 12.43, 1.62, 13.11, 20.43, 1.36 }, { 14.91, 12.49, 4.59, 13.08, 20.49, 3.94 }, { 14.81, 12.62, 7.56, 12.99, 20.62, 6.52 }, { 14.63, 12.81, 10.53, 12.83, 20.81, 9.10 } })
both("Longship", { { -44.8, 3.49, 9.40 }, { -34.5, 5.96, 7.49 }, { -24.3, 7.81, 6.55 }, { -14.0, 8.97, 6.20 }, { -3.8, 9.44, 6.14 }, { 6.4, 9.38, 6.14 }, { 16.7, 8.74, 6.24 }, { 26.9, 7.39, 6.66 }, { 37.1, 5.38, 7.71 }, { 47.4, 2.77, 9.73 } },
	{ { 9.68, 5.94, 2.70, 8.32, 13.94, 2.53 }, { 9.63, 5.94, 5.40, 8.28, 13.94, 4.82 }, { 9.55, 5.95, 8.10, 8.20, 13.95, 7.11 } })
-- A bulwark higher than a hand reaches: its rail is for whoever stands on it; from the deck the hands go to its inner side. from, to: how far aft and forward the low deck runs.
local function wall(hull: string, rail: { { number } }, deck: number, inset: number, from: number, to: number)
	both(hull, rail, {})
	local list: { Hold } = {}
	for _, h in DeckStand.HOLDS[hull] do
		if h.az < to and h.bz > from then
			local side = math.sign(h.ax)
			table.insert(list, { ax = h.ax - side * inset, ay = deck + 3.3, az = h.az, bx = h.bx - side * inset, by = deck + 3.3, bz = h.bz })
		end
	end
	DeckStand.HOLDS[hull], INSET[hull] = list, inset
end
both("Lifter", { { -37.7, 18.39, 9.14 }, { -31.2, 19.60, 8.40 }, { -24.8, 20.49, 7.83 }, { -18.3, 21.13, 7.42 }, { -11.9, 21.52, 7.17 }, { -5.4, 21.70, 7.04 }, { 1.1, 21.73, 7.02 }, { 7.5, 21.67, 7.07 }, { 13.9, 21.46, 7.20 }, { 20.4, 21.03, 7.41 }, { 26.9, 20.32, 7.69 }, { 33.3, 19.29, 8.05 } }, {}) -- the outer side of her two hulls
wall("WhiteOak", { { -58.5, 8.37, 26.22 }, { -48.4, 11.41, 23.18 }, { -38.4, 13.91, 20.86 }, { -28.4, 15.82, 19.20 }, { -18.4, 17.13, 18.16 }, { -8.4, 17.81, 17.65 }, { 1.6, 17.94, 17.55 }, { 11.7, 17.74, 17.78 }, { 21.7, 17.06, 18.34 }, { 31.7, 15.81, 19.25 }, { 41.7, 13.93, 20.49 }, { 51.7, 11.41, 22.08 }, { 61.7, 8.12, 24.01 } }, 11.8, 1.6, -31, 34)
wall("Ironside", { { -65.5, 1.60, 17.13 }, { -54.3, 7.26, 16.59 }, { -43.0, 10.52, 16.19 }, { -31.9, 12.62, 15.89 }, { -20.6, 13.89, 15.71 }, { -9.4, 14.48, 15.62 }, { 1.8, 14.60, 15.60 }, { 13.0, 14.22, 15.67 }, { 24.3, 13.26, 15.82 }, { 35.5, 11.82, 16.06 }, { 46.7, 10.07, 16.40 }, { 58.0, 8.22, 16.83 }, { 69.1, 6.43, 17.36 } }, 9.95, 1.0, -46, 39)
wall("Jaeger", { { -70.2, 8.44, 29.47 }, { -58.2, 11.72, 26.24 }, { -46.1, 14.45, 23.78 }, { -34.1, 16.59, 22.02 }, { -22.1, 18.07, 20.93 }, { -10.1, 18.83, 20.39 }, { 1.9, 18.98, 20.28 }, { 14.0, 18.79, 20.44 }, { 26.0, 18.24, 20.86 }, { 38.0, 17.36, 21.51 }, { 50.1, 16.22, 22.42 }, { 62.1, 14.86, 23.57 }, { 74.1, 13.37, 24.97 } }, 13.6, 1.1, -46.8, 39)
both("Bulwark", { { -122.7, 23.07, 48.78 }, { -101.7, 36.71, 48.52 }, { -80.7, 40.99, 48.33 }, { -59.7, 42.33, 48.19 }, { -38.7, 42.64, 48.10 }, { -17.6, 42.69, 48.06 }, { 3.4, 42.69, 48.05 }, { 24.5, 42.62, 48.08 }, { 45.5, 42.38, 48.15 }, { 66.5, 41.94, 48.27 }, { 87.5, 41.26, 48.43 }, { 108.5, 40.33, 48.64 }, { 129.6, 39.16, 48.89 } }, {})
wall("Deepmaw", { { -114.7, 10.38, 44.41 }, { -95.0, 14.64, 38.31 }, { -75.4, 18.40, 33.92 }, { -55.8, 21.53, 31.03 }, { -36.1, 23.84, 29.38 }, { -16.5, 25.15, 28.71 }, { 3.2, 25.45, 28.61 }, { 22.8, 25.11, 29.10 }, { 42.5, 24.14, 30.33 }, { 62.1, 22.56, 32.31 }, { 81.8, 20.50, 35.02 }, { 101.4, 18.08, 38.48 }, { 121.0, 15.47, 42.68 } }, 19.9, 1.25, -78, 52)

export type Stand = {
	root: { CFrame: CFrame, AssemblyLinearVelocity: Vector3 }, -- the body in the space of the planks
	legs: any, pose: any, hull: string, floor: number, tall: number, y: number, fresh: boolean, pace: number,
	grounded: boolean, wantX: number, wantZ: number, feltX: number, feltZ: number,
}
type Seen = { legs: any, stand: Stand?, x: number, y: number, z: number, last: { [string]: number }, hull: string }
local seen: { [Model]: Seen } = setmetatable({}, { __mode = "k" }) :: any

-- ships and sea come later than this module, or never
local found: { [string]: any } = {}
local function lazy(name: string, folder: string?): any
	if found[name] == nil then
		local at: Instance? = if folder then ReplicatedStorage:FindFirstChild(folder) else ReplicatedStorage
		local mod = at and at:FindFirstChild(name)
		if mod and mod:IsA("ModuleScript") then
			found[name] = false
			task.spawn(function() -- (whoever asks first may have to wait for what it needs; a frame never does)
				local ok, res = pcall(require, mod)
				found[name] = ok and res or false
			end)
		end
	end
	return found[name] or nil
end

local function of(char: Model): Seen
	local s = seen[char]
	if not s then
		s = { legs = DeckLegs.new(), stand = nil, x = 0, y = 0, z = 0, last = {}, hull = "" }
		seen[char] = s
	end
	return s
end

function DeckStand.legs(char: Model): any
	return of(char).legs
end

-- Once per frame, before Locomotion. `fresh` = the body has only just come aboard: whatever it remembers of the ground belongs to another space.
function DeckStand.frame(char: Model, root: BasePart, tall: number, grounded: boolean, dt: number): Stand?
	local Ship, Sim = lazy("ShipClient", "Ships"), lazy("ShipSim", "Ships")
	local deck = Ship and Sim and Ship.deck and char:GetAttribute("SeaSwim") == nil and Ship.deck(char) or nil
	local s = of(char)
	if not deck then
		if s.stand then
			seen[char] = nil
		end
		return nil
	end
	local pose, at = deck.pose, root.Position
	local x, y, z = Sim.toShip(pose, at.X, at.Y - tall, at.Z)
	local stand = s.stand
	local fresh = not stand or s.hull ~= deck.hull
	if fresh or not stand then
		stand = { root = { CFrame = CFrame.identity, AssemblyLinearVelocity = Vector3.zero }, legs = s.legs, pose = pose, hull = deck.hull, floor = y, tall = tall, y = y, fresh = true, pace = 0, grounded = false, wantX = 0, wantZ = 0, feltX = 0, feltZ = 0 }
		s.stand, s.hull, s.x, s.y, s.z = stand, deck.hull, x, y, z
		s.legs.seen = false
		s.legs.slidX, s.legs.slidZ = 0, 0
		table.clear(s.last)
	end
	assert(stand)
	stand.fresh, stand.pose, stand.tall, stand.y = fresh, pose, tall, at.Y
	if grounded then
		stand.floor = y
	end
	local legs = s.legs
	local c, n = math.cos(pose.yaw), math.sin(pose.yaw)
	local vel = root.AssemblyLinearVelocity
	local wx, wz = vel.X * c - vel.Z * n, vel.X * n + vel.Z * c -- their own walking, over the planks
	-- somebody else's slide is seen, not told: they move and do not walk
	if char ~= Players.LocalPlayer.Character and not fresh then
		local mx, mz = x - s.x, z - s.z
		local dx, dz = mx - wx * dt, mz - wz * dt
		local by = math.sqrt(dx * dx + dz * dz) / dt
		legs.sliding = grounded and math.abs(deck.slope) > DeckLegs.CFG.SlideTo and by > CFG.SlidesBy and by < DeckLegs.CFG.SlideMost * 2
		if legs.sliding then
			legs.slidX += dx
			legs.slidZ += dz
		end
	end
	s.x, s.y, s.z = x, y, z
	-- the plank underfoot: how it lies, and how it moved since the last frame
	local ox, oy, oz = Sim.toWorld(pose, x, stand.floor, z)
	local _, ax = Sim.toWorld(pose, x + 1, stand.floor, z)
	local _, az = Sim.toWorld(pose, x, stand.floor, z + 1)
	local lx, ly, lz = 0, 0, 0
	if s.last.yaw then
		local px, py, pz = Sim.toWorld(s.last, x, stand.floor, z)
		lx, ly, lz = (ox - px) / dt, (oy - py) / dt, (oz - pz) / dt
	end
	for k, v in pose do
		if type(v) == "number" then
			s.last[k] = v
		end
	end
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z) - pose.yaw
	stand.pace = math.sqrt(wx * wx + wz * wz)
	stand.grounded, stand.wantX, stand.wantZ, stand.feltX, stand.feltZ = grounded, wx, wz, -math.sin(deck.slope), az - oy
	DeckLegs.step(legs, dt, { x = x, z = z, yaw = yaw, upX = ax - oy, upZ = az - oy, feltX = stand.feltX, feltZ = stand.feltZ, vx = wx, vz = wz,
		liftX = lx * c - lz * n, liftY = ly, liftZ = lx * n + lz * c, brace = deck.brace == true, grounded = grounded })
	local up = if grounded then 0 else at.Y - oy - tall
	stand.root.CFrame = CFrame.new(x - legs.slidX, stand.floor + tall + up, z - legs.slidZ) * CFrame.Angles(0, yaw, 0)
	stand.root.AssemblyLinearVelocity = Vector3.new(wx, if grounded then 0 else vel.Y, wz)
	return stand
end

-- fn(x, z, y) -> height a body would stand higher there, and the ground's normal, all in the world (CombatClient's own feeler). The same for the planks.
function DeckStand.ground(s: Stand, fn: (number, number, number) -> (number?, Vector3?)): (number, number, number) -> (number?, Vector3?)
	local plane = DeckLegs.ground(s.legs, s.tall)
	return function(x: number, z: number, y: number): (number?, Vector3?)
		local Sim = lazy("ShipSim", "Ships")
		local wx, _, wz = Sim.toWorld(s.pose, x + s.legs.slidX, s.floor, z + s.legs.slidZ)
		local h, normal = fn(wx, wz, s.y)
		if not h or not normal then
			return plane(x, z, y - s.floor)
		end
		local c, n = math.cos(s.pose.yaw), math.sin(s.pose.yaw)
		return h, Vector3.new(normal.X * c - normal.Z * n, normal.Y, normal.X * n + normal.Z * c)
	end
end

function DeckStand.onFoot(s: Stand, fn: (number, number, number, number, string, number) -> ()): (number, number, number, number, string, number) -> ()
	return function(side: number, x: number, z: number, y: number, kind: string, strength: number)
		local wx, wy, wz = lazy("ShipSim", "Ships").toWorld(s.pose, x + s.legs.slidX, s.floor, z + s.legs.slidZ)
		fn(side, wx, wz, wy + s.tall, kind, strength)
	end
end

local function after(base: CFrame, joint: any): CFrame
	local c0, c1
	if joint:IsA("Motor6D") then
		c0, c1 = joint.C0, joint.C1
	else
		c0, c1 = joint.Attachment0.CFrame, joint.Attachment1.CFrame
	end
	return base * c0 * joint.Transform * c1:Inverse()
end

-- how far out the rail stands at z
local function railAt(hull: string, z: number): number
	local rail = RAILS[hull]
	if not rail then
		return math.huge
	end
	for i = 1, #rail - 1 do
		local p, q = rail[i], rail[i + 1]
		if z <= q[1] or i == #rail - 1 then
			return p[2] + (q[2] - p[2]) * math.clamp((z - p[1]) / (q[1] - p[1]), 0, 1) - (INSET[hull] or 0)
		end
	end
	return math.huge
end

-- The top of the rail at z, in ship space; nil where nobody has measured it. side: 1 starboard, -1 port.
function DeckStand.rail(hull: string, side: number, z: number): Vector3?
	local rail = RAILS[hull]
	if not rail or z < rail[1][1] or z > rail[#rail][1] then
		return nil
	end
	for i = 1, #rail - 1 do
		local p, q = rail[i], rail[i + 1]
		if z <= q[1] then
			local u = (z - p[1]) / (q[1] - p[1])
			return Vector3.new(side * (p[2] + (q[2] - p[2]) * u), p[3] + (q[3] - p[3]) * u, z)
		end
	end
	return nil
end

local bumps = RaycastParams.new()
bumps.FilterType, bumps.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
local edge: DeckLegs.Floor = { x0 = 0, x1 = 0, z0 = 0, z1 = 0, y = 0 }

-- My own slide down a steep deck, in ship space, for this frame. free: not at a wheel, a post or a repair. floors: ShipDeck.floors of the hull.
-- ReplicatedStorage attribute DeckSlide = false switches the rule off for everybody.
function DeckStand.slip(char: Model, free: boolean, floors: { DeckLegs.Floor }, dt: number): (number, number)
	local s = seen[char]
	local stand = s and s.stand
	if not s or not stand then
		return 0, 0
	end
	local legs = s.legs
	local under: DeckLegs.Floor? = nil
	for _, f in floors do
		if s.x >= f.x0 - 1 and s.x <= f.x1 + 1 and s.z >= f.z0 - 1 and s.z <= f.z1 + 1 and math.abs(f.y - stand.floor) < 2 then
			under = f
			break
		end
	end
	free = free and under ~= nil and stand.grounded and char:GetAttribute("Parkour") == nil and ReplicatedStorage:GetAttribute("DeckSlide") ~= false
	if not free and not legs.sliding and legs.slideVX == 0 and legs.slideVZ == 0 then
		legs.steepFor = 0
		return 0, 0
	end
	if legs.sliding then -- a cabin or a mast in the way stops me as the rail does
		local at, way = stand.root.CFrame, Vector3.new(legs.slideVX, 0, legs.slideVZ)
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local Sim = lazy("ShipSim", "Ships")
		if root and Sim and way.Magnitude > 1 then
			local to = Vector3.new(s.x, at.Position.Y, s.z) + way.Unit * CFG.BodyLong
			local target = Vector3.new(Sim.toWorld(stand.pose, to.X, to.Y, to.Z))
			local from = Vector3.new(Sim.toWorld(stand.pose, s.x, to.Y, s.z))
			bumps.FilterDescendantsInstances = { char }
			if workspace:Raycast(from, target - from, bumps) then
				legs.caught = if way.Magnitude > 3 then 1 else legs.caught
				legs.sliding, legs.steepFor, legs.slideVX, legs.slideVZ = false, -DeckLegs.CFG.SlideAfter, 0, 0
				return 0, 0
			end
		end
	end
	local f = under or floors[1]
	local rail = railAt(stand.hull, s.z) - CFG.BodyWide
	edge.x0, edge.x1, edge.z0, edge.z1, edge.y = math.max(f.x0, -rail), math.min(f.x1, rail), f.z0, f.z1, f.y
	return DeckLegs.slide(legs, stand.feltX, stand.feltZ, stand.wantX, stand.wantZ, free, s.x, s.z, edge, dt)
end

-- After every joint has its pose: a free hand near a rail or a shroud takes it.
function DeckStand.hands(char: Model, root: BasePart, joints: { [string]: any }, s: Stand, freeR: boolean, freeL: boolean, dt: number)
	local holds = DeckStand.HOLDS[s.hull]
	local Sim = lazy("ShipSim", "Ships")
	if not holds or not (joints.R and joints.W) then
		return
	end
	local layer = Layers.peek(char)
	local busy = layer and layer.work and layer.work.weight or 0 -- a post on the ship has its own work for them (ShipHands)
	local chest = after(after(root.CFrame, joints.R), joints.W)
	for _, right in { true, false } do
		local free, sg = if right then freeR else freeL, if right then 1 else -1
		local shoulder, elbow = joints[if right then "RS" else "LS"], joints[if right then "RE" else "LE"]
		if not (shoulder and elbow) then
			continue
		end
		local function place(v: Vector3): Vector3
			local p = chest * Vector3.new(v.X * sg, v.Y, v.Z)
			return Vector3.new(Sim.toShip(s.pose, p.X, p.Y, p.Z))
		end
		-- (a hand that is needed elsewhere lets go softly: for it every hold is out of reach)
		local reach = if free and busy < 0.5 then place(CFG.Shoulder) else Vector3.new(0, 1e4, 0)
		local spot, w = DeckLegs.grab(s.legs, right, reach, place(CFG.Rest), holds, s.pace, dt)
		if free and busy < 0.5 then
			spot, w = DeckLegs.plank(s.legs, right, reach, s.floor, spot, w)
		end
		w *= 1 - busy
		if spot and w > 0.01 then
			local up, low = Anims.armTo(char, right, Vector3.new(Sim.toWorld(s.pose, spot.X, spot.Y, spot.Z)), chest)
			if up then
				shoulder.Transform = shoulder.Transform:Lerp(up, w)
				elbow.Transform = elbow.Transform:Lerp(low, w)
			end
		end
	end
end

-- Standing in the sea: how deep, and what that does to the walk. Nil on dry land, while swimming, or in a place without the sea.
function DeckStand.wade(char: Model, root: BasePart, tall: number): any
	local Sea, Clock = lazy("Sea"), lazy("SeaClock")
	local p = root.Position
	local who = Players:GetPlayerFromCharacter(char)
	if not Sea or not Clock or char:GetAttribute("SeaSwim") ~= nil or p.Y < -1500 or who and who:GetAttribute("InCave") or not Sea.covers(p.X, p.Z) then
		return nil
	end
	local depth = Sea.height(p.X, p.Z, Clock.now()) - (p.Y - tall)
	return if depth > 0.1 and depth < tall * 2 then WaterEdge.wade(depth) else nil -- (looks only; the slower walk comes from the server. Far below the surface is a dry cave, which the sea's map doesn't know)
end

return DeckStand
