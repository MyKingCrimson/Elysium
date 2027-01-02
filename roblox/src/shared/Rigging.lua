--!strict
-- Purpose: your own body up a ship's shrouds, on lookout, down the ropes again, and over to a ship lashed alongside; and how everybody else doing it is shown.
-- Dependencies: RigClimb, BoardLeap (how it looks), DeckStand (rails), WeaponAnims, TraverseLocal + TraverseData (who owns the body, the one remote); Ships.ShipClient and Ships.ShipSim, looked up later: without ships nothing here ever starts.
-- Public: Rigging.start(); .aboard(ship?, lens) and .move(ship, dt) -> (CFrame?, shipId?, velocity?) for ShipClient.carry; .sight() -> Vector3? for its sails; .plant(char, root, joints, dt) for CombatClient; .busy() -> "rig" | "board" | nil

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local RigClimb = require(ReplicatedStorage:WaitForChild("RigClimb"))
local BoardLeap = require(ReplicatedStorage:WaitForChild("BoardLeap"))
local DeckStand = require(ReplicatedStorage:WaitForChild("DeckStand"))
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local Data = require(ReplicatedStorage:WaitForChild("TraverseData"))
local Local = require(ReplicatedStorage:WaitForChild("TraverseLocal"))

local CFG = {
	Near = 4.2, -- studs along the deck from the place where the climb begins that offer it
	Beside = 1.7, Before = 1.5, -- that place: inboard of the rope one swings round, or of the steps inside a bulwark
	OfferEvery = 0.12, -- seconds between two looks at what is near
	FastAfter = 0.7, -- seconds of climbing without a stop until the body goes hand over hand as fast as it can
	LookAfter = 0.5, -- seconds of rest at the masthead before the lookout begins
	Jump = 0.22, -- one press counts once
	RailFrom = 6, -- studs before the own rail from which a jump becomes a leap
	RailPace = 4, -- studs/s towards the rail it takes
	Aside = { 0, 1.5, -1.5, 3, -3, 4.5, -4.5 }, -- places along her rail that are tried, nearest first, until one has room behind it
	Room = 5, Body = 1.1, -- studs free behind her rail, and half a body's width
	RailHigh = 2.4, -- over the deck, on hulls nobody has measured
	RailUp = 4.2, -- a rail this far above the feet is a wall: over it one goes by the steps
	BodyUp = 2.6, -- the middle of a body that crosses a rail, over the rail
	MainMast = 5, -- studs between the top of the shrouds and the mast that breaks (ShipConfig mast.z): these ropes come down with it
	Soft = 0.16, -- share of a limb's length over which it stretches softly
	Cross = 0.15, -- seconds from one way of moving into the next
	SightAft = 30, -- the sails this far aft of a climber and everything before them turn see-through for the climber
	RungFrom = 70, RungTo = 90, RungsAFrame = 8, -- studs from the camera at which the rungs the models leave out are drawn, and no longer; how many a frame
	RungWide = 0.13, StepWide = 0.3, RungColor = Color3.fromRGB(92, 76, 55), StepColor = Color3.fromRGB(74, 56, 40), -- tarred rope, oiled wood: the models' own colours
	Fade = 0.2, -- seconds from the walk into the climb and back
	OthersFrom = 2.4, OthersTo = 4.5, -- how near its ropes somebody else's body must be to be shown on them
	ShowRange = 220, -- studs from the camera
	LandSeconds = 0.6, LandDeep = 1.0, -- behind her rail: into the knees with one hand down, and up again, while one already runs on
	ViewOut = 0.9, ViewAft = 0.55, ViewRate = 2.4, ViewMost = 1.3, ViewSeconds = 3, -- the view goes once to the open sea side of a climber (shares outboard and aft; how fast; radians/s; seconds), until a hand moves it
	ViewFar = 17, ViewPace = 6, -- and back to this many studs; studs/s
	DropKey = Enum.KeyCode.C, DropPad = Enum.KeyCode.ButtonB,
}
local DROP = "RiggingLetGo"

local Rigging = {}

type Act = {
	kind: string, state: any, ship: number, hull: string, shape: any, tilt: CFrame, since: number, up: number, rest: number, leave: boolean, slide: boolean,
	to: any?, z: number, z2: number, side: number, side2: number, into: Vector3, tall: number, over: boolean, char: Model, board: boolean, turn: CFrame, cross: number, look: number?,
}
type Shown = { w: number, shape: any, tilt: CFrame, on: boolean, act: Act?, last: number, v: number, slide: number, look: number, still: number, kind: string?, cross: number, was: { [string]: CFrame }, land: number? }

local act: Act? = nil
local shown: { [Model]: Shown } = setmetatable({}, { __mode = "k" }) :: any
local prompt: ProximityPrompt? = nil
local spot: BasePart? = nil
local offered: any = nil -- the ropes the prompt speaks of
local offersBoard, lookAt = false, 0
local jumpedAt = 0
local rays = RaycastParams.new()
rays.FilterType, rays.RespectCanCollide = Enum.RaycastFilterType.Exclude, true

local found: { [string]: any } = {}
local function ships(name: string): any
	if found[name] == nil then
		local folder = ReplicatedStorage:FindFirstChild("Ships")
		local mod = folder and folder:FindFirstChild(name)
		if mod and mod:IsA("ModuleScript") then
			found[name] = false
			task.spawn(function() -- (a frame never waits for it)
				local ok, res = pcall(require, mod)
				found[name] = ok and res or false
			end)
		end
	end
	return found[name] or nil
end

-- the ship as a CFrame, from her own maths, so that nobody hangs beside the ropes that are drawn
local function frameOf(pose: any): CFrame
	local Sim = ships("ShipSim")
	local o = Vector3.new(Sim.toWorld(pose, 0, 0, 0))
	local function axis(x: number, y: number, z: number): Vector3
		return Vector3.new(Sim.toWorld(pose, x, y, z)) - o
	end
	return CFrame.fromMatrix(o, axis(1, 0, 0), axis(0, 1, 0), axis(0, 0, 1))
end

local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

-- The root stands upright and turns; how the body leans goes into the hips. So the camera stays calm, and others are drawn the same way.
local function split(root: CFrame): (CFrame, CFrame)
	local look = root.LookVector
	if math.abs(look.Y) > 0.98 then
		look = root.UpVector * -math.sign(look.Y)
	end
	local level = CFrame.new(root.Position) * CFrame.Angles(0, yawOf(look), 0)
	return level, level:Inverse() * root
end

-- The highest deck at a place that lies under `below`; nil where she has none.
local function deckAt(hull: string, x: number, z: number, below: number): number?
	local Deck = ships("ShipDeck")
	local best: number? = nil
	for _, f in if Deck then Deck.floors(hull) else {} do
		if x > f.x0 - 1 and x < f.x1 + 1 and z > f.z0 + 1 and z < f.z1 - 1 and f.y < below and (best == nil or f.y > best) then
			best = f.y
		end
	end
	return best
end

local function railOf(hull: string, side: number, z: number, y: number): Vector3
	local at = DeckStand.rail(hull, side, z)
	if at then
		return at
	end
	local Config = ships("ShipConfig")
	return Vector3.new(side * (if Config then Config.hull(hull).beam / 2 else 8), (deckAt(hull, 0, z, y + 3) or 0) + CFG.RailHigh, z)
end

---------------------------------------------------------------------- beginning and ending

local function hold(human: Humanoid, on: boolean)
	human.AutoRotate = not on
	human:ChangeState(if on then Enum.HumanoidStateType.Physics else Enum.HumanoidStateType.Freefall)
end

local function finish(velocity: Vector3?)
	local a = act
	if not a then
		return
	end
	act = nil
	ContextActionService:UnbindAction(DROP)
	local human = a.char:FindFirstChildOfClass("Humanoid")
	if human then
		hold(human, false)
	end
	Local.send(nil)
	Local.release(velocity)
end

local function letGo(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	local a = act
	if state ~= Enum.UserInputState.Begin or not a or a.kind ~= "rig" then
		return Enum.ContextActionResult.Pass
	end
	if a.state.mode == "climb" and a.state.s <= a.state.ladder.first + 1 then
		a.leave = true
	elseif a.state.mode ~= "on" and a.state.mode ~= "off" then
		finish(Vector3.zero)
	end
	return Enum.ContextActionResult.Sink
end

local function begin(kind: string, state: any, ship: any, char: Model, human: Humanoid, tall: number): Act?
	if not Local.take(kind) then
		return nil
	end
	local a: Act = {
		kind = kind, state = state, ship = ship.id, hull = ship.hull, shape = nil, tilt = CFrame.identity, since = os.clock(), up = 0, rest = 0, leave = false, slide = false,
		to = nil, z = 0, z2 = 0, side = 1, side2 = 1, into = Vector3.xAxis, tall = tall, over = false, char = char, board = false, turn = CFrame.identity, cross = 1,
	}
	act = a
	hold(human, true)
	Local.send(kind)
	return a
end

local function climbOn(ladder: any, board: boolean)
	local Client = ships("ShipClient")
	local ship = Client and Client.ship()
	local char, root, human = Local.body()
	if act or not ship or not char or not root or not human or not Local.able(human) or Client.atHelm() then
		return
	end
	local cf = frameOf(ship.predict.pose)
	local from = cf:Inverse() * root.CFrame
	local tall = human.HipHeight + root.Size.Y / 2
	local a = begin("rig", RigClimb.new(ladder, from.Position, yawOf(from.LookVector), cf:VectorToObjectSpace(root.AssemblyLinearVelocity) * Vector3.new(1, 0, 1)), ship, char, human, tall)
	if a then
		a.board = board
		ContextActionService:BindAction(DROP, letGo, true, CFG.DropKey, CFG.DropPad)
		ContextActionService:SetTitle(DROP, "Let go")
	end
end

-- her rail, the way over and her planks, seen from the ship the leap began on
local function live(a: Act, mine: CFrame, hers: CFrame, x: number): any
	local inside = railOf(a.to.hull, a.side2, a.z2, 0)
	local lip = mine:Inverse() * (hers * inside)
	local rail = railOf(a.hull, a.side, a.z, 0)
	local way = (lip - rail) * Vector3.new(1, 0, 1)
	-- the plank under the body, or the first one behind her rail
	local under = hers:Inverse() * (mine * Vector3.new(x, lip.Y, a.z))
	local px = a.side2 * math.min(a.side2 * under.X, a.side2 * inside.X - BoardLeap.CFG.Over)
	local planks = Vector3.new(px, deckAt(a.to.hull, px, a.z2, inside.Y + 1) or inside.Y - CFG.RailHigh, a.z2)
	return { rail = rail, lip = lip, into = if way.Magnitude > 0.5 then way.Unit else a.into, deck = (mine:Inverse() * (hers * planks)).Y }
end

type Plan = { to: any, side: number, side2: number, z: number, z2: number, into: Vector3, gap: number, rise: number, high: number }

-- The way over to the ship lashed to mine from a place beside my rail: the nearest one that is free on both sides; nil where there is none.
local function way(ship: any, at: Vector3, side: number, char: Model): Plan?
	local Client = ships("ShipClient")
	local other = ship.lashed and Client.byId(ship.lashed)
	if not other or other.sinkingAt or not ships("ShipDeck") then
		return nil
	end
	local mine, hers = frameOf(ship.predict.pose), frameOf(other.predict.pose)
	if mine:PointToObjectSpace(hers.Position).X * side <= 0 then
		return nil
	end
	local side2 = if hers:PointToObjectSpace(mine.Position).X > 0 then 1 else -1
	rays.FilterDescendantsInstances = { char }
	local up = Vector3.new(0, CFG.BodyUp, 0)
	for _, aside in CFG.Aside do
		local rail = railOf(ship.hull, side, at.Z + aside, at.Y)
		local z2 = hers:PointToObjectSpace(mine * rail).Z
		local lip = railOf(other.hull, side2, z2, 0)
		local to = mine:PointToObjectSpace(hers * lip)
		local gap, deck = (to - rail) * Vector3.new(1, 0, 1), deckAt(other.hull, lip.X - side2 * BoardLeap.CFG.Over, z2, lip.Y + 1)
		local high = if deck then lip.Y - deck else math.huge
		if gap.X * side > 0 and BoardLeap.reach(gap.Magnitude, to.Y - rail.Y, high) then
			local from = mine * (Vector3.new(at.X, rail.Y, rail.Z) + up)
			if not workspace:Spherecast(from, CFG.Body, mine * (rail + up + Vector3.new(side * 1.5, 0, 0)) - from, rays)
				and not workspace:Spherecast(hers * (lip + up), CFG.Body, hers:VectorToWorldSpace(Vector3.new(-side2 * CFG.Room, 0, 0)), rays) then
				return { to = other, side = side, side2 = side2, z = rail.Z, z2 = z2, into = gap.Unit, gap = gap.Magnitude, rise = to.Y - rail.Y, high = high }
			end
		end
	end
	return nil
end

local function over(a: Act, p: Plan, at: Vector3)
	a.kind, a.state = "board", BoardLeap.new(at, p.gap, p.rise, a.tall, p.high)
	a.to, a.side, a.side2, a.z, a.z2, a.into = p.to, p.side, p.side2, p.z, p.z2, p.into
end

-- A jump towards the rail beside a ship that is lashed to mine. True: it has become a leap.
local function leap(): boolean
	local Client = ships("ShipClient")
	local ship = Client and Client.ship()
	local char, root, human = Local.body()
	if act or not ship or not ship.lashed or not char or not root or not human or human.FloorMaterial == Enum.Material.Air or not Local.able(human) or Client.atHelm() then
		return false
	end
	local mine = frameOf(ship.predict.pose)
	local at, v = mine:PointToObjectSpace(root.Position), mine:VectorToObjectSpace(root.AssemblyLinearVelocity)
	local side = if v.X > 0 then 1 else -1
	local tall = human.HipHeight + root.Size.Y / 2
	local rail = railOf(ship.hull, side, at.Z, at.Y - tall)
	if v.X * side < CFG.RailPace or (rail.X - at.X) * side > CFG.RailFrom or rail.Y - (at.Y - tall) > CFG.RailUp then
		return false
	end
	local p = way(ship, at, side, char)
	local a = p and begin("board", nil, ship, char, human, tall)
	if not a then
		return false
	end
	over(a, p :: Plan, at)
	return true
end

---------------------------------------------------------------------- one frame, from ShipClient.carry

function Rigging.busy(): string?
	return if act then act.kind else nil
end

-- True while the mast these ropes lead to lies over the side.
function Rigging.fallen(ship: any, ladder: any): boolean
	local Config = ships("ShipConfig")
	local mast = Config and Config.hull(ship.hull).mast
	return ship.view ~= nil and ship.view.mast ~= nil and mast ~= nil and math.abs(ladder.top.Z - mast.z) < CFG.MainMast
end

-- For ShipView.clear: everything before this place turns see-through, as it does for the captain; nil when I am not aloft.
function Rigging.sight(): Vector3?
	local a = act
	if not a or a.kind ~= "rig" or not a.shape then
		return nil
	end
	local at = a.shape.root.Position
	return Vector3.new(0, at.Y, at.Z + CFG.SightAft)
end

-- The sails would hide a climber from a view over the deck: once, as they begin, the view swings out over the open sea and a little further back. A hand on
-- the camera ends it at once. The zoom goes back where it was at the end.
local zoom: { was: number, min: number, max: number, at: number, back: boolean }? = nil
local function calm(): boolean
	local m = ReplicatedStorage:FindFirstChild("ElysiumUI")
	local ok, UI = pcall(require :: any, m)
	return ok and type(UI) == "table" and type(UI.Settings) == "table" and UI.Settings.ReducedMotion == true
end
local function far(cam: Camera): number
	return (cam.CFrame.Position - cam.Focus.Position).Magnitude
end
local function view(a: Act, mine: CFrame, side: number, dt: number)
	local cam = workspace.CurrentCamera
	local t = os.clock() - a.since
	if not cam or a.look == math.huge or cam.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local now = yawOf(cam.CFrame.LookVector)
	local function turn(x: number): number
		return (x + math.pi) % (2 * math.pi) - math.pi
	end
	local last = a.look
	if t > CFG.ViewSeconds or far(cam) < 2 or last and math.abs(turn(now - last)) > 0.03 or not last and calm() then
		a.look = math.huge
		return
	end
	local to = -mine:VectorToWorldSpace(Vector3.new(side * CFG.ViewOut, 0, CFG.ViewAft))
	local by = math.clamp(turn(yawOf(to) - now) * CFG.ViewRate, -CFG.ViewMost, CFG.ViewMost) * math.min(1, t * 2.5) * dt
	local focus = cam.Focus.Position
	cam.CFrame = CFrame.new(focus) * CFrame.Angles(0, by, 0) * CFrame.new(-focus) * cam.CFrame
	a.look = now + by
	if not zoom and far(cam) < CFG.ViewFar then
		local p = Players.LocalPlayer
		zoom = { was = far(cam), min = p.CameraMinZoomDistance, max = p.CameraMaxZoomDistance, at = far(cam), back = false }
	end
end
local zoomAt = 0
local function zooming(dt: number)
	zoomAt = os.clock()
	local z = zoom
	if not z then
		return
	end
	local p = Players.LocalPlayer
	if not z.back then -- out, and then the player has it again
		z.at = math.min(z.at + CFG.ViewPace * dt, CFG.ViewFar, z.max)
		p.CameraMinZoomDistance = if z.at < math.min(CFG.ViewFar, z.max) and act then z.at else z.min
		if not act then
			z.back = true
			z.at = if workspace.CurrentCamera then math.min(far(workspace.CurrentCamera), CFG.ViewFar) else z.was
		end
	else
		z.at -= CFG.ViewPace * dt
		p.CameraMaxZoomDistance = math.max(z.at, z.was, z.min)
		if z.at <= z.was or act then
			p.CameraMaxZoomDistance, zoom = z.max, nil
		end
	end
end

-- ship: the one I stand on. -> where my root is now, and at the end of a leap: the ship I am on, and how fast I run on (world).
function Rigging.move(ship: any, dt: number): (CFrame?, number?, Vector3?)
	local a = act
	if not a then
		return nil, nil, nil
	end
	if a.char ~= Players.LocalPlayer.Character or ship.id ~= a.ship or ship.sinkingAt then
		finish(nil)
		return nil, nil, nil
	end
	local mine = frameOf(ship.predict.pose)
	local s: any
	if a.kind == "rig" then
		view(a, mine, a.state.main.side, dt)
		local st = a.state
		if Rigging.fallen(ship, st.main) and st.mode ~= "wall" then -- the ropes come down with the mast
			finish(Vector3.zero)
			return nil, nil, nil
		end
		local go = Local.moveInput()
		if a.slide or a.leave then
			go = 0
		end
		a.up = if go > 0.5 then a.up + dt else 0
		local ladder = st.ladder
		local atTop, atFoot = st.s >= ladder.last - 0.1, st.s <= ladder.first + 0.1
		a.rest = if atTop and math.abs(go) < 0.2 then a.rest + dt else 0
		if st.mode == "climb" and a.slide and atFoot then
			a.slide, a.leave = false, true -- down is where they wanted to be
		end
		-- the ropes hang free on the side the ship leans to
		local lean = -math.asin(math.clamp(mine.RightVector.Y, -1, 1)) * ladder.side
		if a.board and st.mode == "wall" then
			go = 1
		end
		s = RigClimb.step(st, dt, { over = a.board, climb = go, fast = a.up > CFG.FastAfter, slide = a.slide, look = a.rest > CFG.LookAfter, off = a.leave or atFoot and go < -0.3, roll = lean })
		if s.mode == "top" then -- on top of the bulwark: over to her, or, if she has torn loose, on to the ropes
			local p = way(ship, s.root.Position, ladder.side, a.char)
			a.board, st.mode, s.done = false, "wall", false
			if p then
				over(a, p, s.root.Position)
				ContextActionService:UnbindAction(DROP)
				Local.send("board")
				a.turn, a.cross = s.root, 0
			end
		end
	else
		local hers = frameOf(a.to.predict.pose)
		local st = a.state
		local x = if a.shape then a.shape.root.Position.X else st.from.X
		local go = Local.body()
		local human = go and go:FindFirstChildOfClass("Humanoid")
		local way = mine:VectorToWorldSpace(a.into)
		s = BoardLeap.step(st, dt, live(a, mine, hers, x), if human then math.clamp(human.MoveDirection:Dot(way), 0, 1) else 0)
	end
	a.shape = s
	if a.cross < 1 then -- (the body turns from the bulwark's steps to her)
		a.cross = math.min(1, a.cross + dt / CFG.Cross)
		s.root = s.root * CFrame.identity:Lerp(s.root.Rotation:Inverse() * a.turn.Rotation, 1 - a.cross)
	end
	local level, tilt = split(mine * s.root)
	a.tilt = tilt
	if s.done then
		local v = level.LookVector * (s.speed or 0)
		local to = a.to and a.to.id
		finish(v)
		return level, to, v
	end
	return level, nil, nil
end

---------------------------------------------------------------------- what is seen

local function ends(joint: any): (CFrame, CFrame)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	return joint.Attachment0.CFrame, joint.Attachment1.CFrame
end
local function after(base: CFrame, joint: any): CFrame
	local c0, c1 = ends(joint)
	return base * c0 * joint.Transform * c1:Inverse()
end

-- A limb nearly straight bends and stretches very fast for a little way: so the last tenth of its length is given out softer and softer.
local function soft(base: CFrame, up: any, low: any, tip: any, more: number, target: Vector3): Vector3
	local c0, c1 = ends(up)
	local m0, m1 = ends(low)
	local t0 = ends(tip)
	local from = (base * c0).Position
	local most = (m0.Position - c1.Position).Magnitude + (t0.Position - m1.Position).Magnitude + more
	local way = target - from
	local far, free = way.Magnitude / most, 1 - CFG.Soft
	if far <= free then
		return target
	end
	return from + way.Unit * (most * (free + CFG.Soft * (1 - math.exp(-(far - free) / CFG.Soft))))
end

-- the whole body as the shape has it, over whatever else it was about to do; cf: the ship the shape is on
local function wear(char: Model, root: BasePart, joints: { [string]: any }, s: any, tilt: CFrame, w: number, cf: CFrame?)
	for key, angles in s.pose do
		local joint = joints[key]
		if joint then
			local want = Anims.toJoint(joint, angles)
			if key == "R" then
				local c0 = ends(joint)
				want = c0:Inverse() * tilt * c0 * want
			end
			joint.Transform = joint.Transform:Lerp(want, w)
		end
	end
	if not cf or not joints.R or not joints.W then
		return
	end
	local hips = after(root.CFrame, joints.R)
	local chest = after(hips, joints.W)
	-- A limb on its way to a hold goes there as a hand does, through the air: where the pose has it, then nearer and nearer to the hold. (Turning the joints
	-- over instead takes them the short way round, and that changes sides in the middle.)
	for _, right in { true, false } do
		local q = if right then "R" else "L"
		local hand, foot = (s["onHand" .. q] or s.hands) * w, s["onFoot" .. q] * w
		local up, low, tip = joints[q .. "S"], joints[q .. "E"], joints[q .. "W"]
		if hand > 0.01 and up and low and tip then
			local own = (after(after(chest, up), low) * ends(tip) * CFrame.new(0, -0.25, 0)).Position
			local x, y = Anims.armTo(char, right, soft(chest, up, low, tip, 0.25, own:Lerp(cf * s["hand" .. q], hand)), chest)
			if x then
				local k = math.min(1, hand * 4)
				up.Transform, low.Transform = up.Transform:Lerp(x, k), low.Transform:Lerp(y, k)
			end
		end
		up, low, tip = joints[q .. "H"], joints[q .. "K"], joints[q .. "A"]
		if foot > 0.01 and up and low and tip then
			local own = (after(after(hips, up), low) * ends(tip)).Position
			local x, y = Anims.legTo(char, right, soft(hips, up, low, tip, 0, own:Lerp(cf * s["foot" .. q], foot)), hips, if s.onHandR then 0.55 else 0.1)
			if x then
				local k = math.min(1, foot * 4)
				up.Transform, low.Transform = up.Transform:Lerp(x, k), low.Transform:Lerp(y, k)
			end
		end
	end
end

-- Down behind her rail: the knees take it, one hand goes to the planks; the feet stay where the run has them. u: 0..1
local function settle(char: Model, root: BasePart, joints: { [string]: any }, u: number)
	local function ease(t: number): number
		t = math.clamp(t, 0, 1)
		return t * t * (3 - 2 * t)
	end
	local w = ease(u / 0.2) * (1 - ease((u - 0.34) / 0.66))
	local R, W = joints.R, joints.W
	if not R or not W or w <= 0.01 then
		return
	end
	local feet = {}
	local hips = after(root.CFrame, R)
	local floor = math.huge
	for _, q in { "R", "L" } do
		local up, low, tip = joints[q .. "H"], joints[q .. "K"], joints[q .. "A"]
		if up and low and tip then
			feet[q] = (after(after(hips, up), low) * ends(tip)).Position
			floor = math.min(floor, feet[q].Y)
		end
	end
	local c0 = ends(R)
	R.Transform = c0:Inverse() * CFrame.new(0, -CFG.LandDeep * w, 0.25 * w) * CFrame.Angles(-0.35 * w, 0, 0) * c0 * R.Transform
	W.Transform *= CFrame.Angles(-0.38 * w, 0.25 * w, 0)
	hips = after(root.CFrame, R)
	for q, at in feet do
		at -= Vector3.new(0, (at.Y - floor) * 0.85 * w, 0) -- a foot still in the air comes down with the hips, or its knee ends up behind the back
		local x, y = Anims.legTo(char, q == "R", at, hips, 0.9)
		if x then
			joints[q .. "H"].Transform, joints[q .. "K"].Transform = x, y
		end
	end
	local up, low, tip = joints.LS, joints.LE, joints.LW
	if up and low and tip and floor < math.huge then
		local chest = after(hips, W)
		local own = (after(after(chest, up), low) * ends(tip) * CFrame.new(0, -0.25, 0)).Position
		local down = root.Position + root.CFrame.LookVector * 1.2 - root.CFrame.RightVector * 0.8
		local x, y = Anims.armTo(char, false, soft(chest, up, low, tip, 0.25, own:Lerp(Vector3.new(down.X, floor, down.Z), ease(w * 1.3))), chest)
		if x then
			up.Transform, low.Transform = x, y
		end
	end
end

-- Somebody else: their place on the ship says how far up they are, and that says where every hand and foot is.
local function other(char: Model, root: BasePart, kind: string, o: Shown, dt: number): (any, CFrame?)
	local Client = ships("ShipClient")
	local deck = Client and ships("ShipSim") and Client.deck(char)
	if not deck then
		return nil, nil
	end
	local cf = frameOf(deck.pose)
	local at = cf:PointToObjectSpace(root.Position)
	if kind == "rig" then
		local best: any, far = nil, CFG.OthersTo
		for _, l in RigClimb.ladders(deck.hull) do
			local d = at - l.foot
			local off = (d - l.up * d:Dot(l.up)).Magnitude
			if off < far and d:Dot(l.up) > 0 then
				best, far = l, off
			end
			local w = l.wall -- the steps inside her bulwark
			if w then
				d = at - w.foot
				off = (d - w.up * d:Dot(w.up)).Magnitude
				if off < far and d:Dot(w.up) < w.last + 1 then
					best, far = w, off
				end
			end
		end
		if not best then
			return nil, nil
		end
		local up = (at - best.foot):Dot(best.up)
		local v = if o.on then (up - o.last) / math.max(dt, 1 / 240) else 0
		o.v += (v - o.v) * (1 - math.exp(-10 * dt))
		o.last = up
		o.still = if math.abs(o.v) < 0.8 then o.still + dt else 0
		o.slide += ((if o.v < -RigClimb.CFG.Down * 1.25 then 1 else 0) - o.slide) * (1 - math.exp(-9 * dt))
		o.look += ((if up > best.last - 0.5 and o.still > CFG.LookAfter then 1 else 0) - o.look) * (1 - math.exp(-6 * dt))
		local s = RigClimb.show(best, up, o.v, o.slide, o.look)
		local _, tilt = split(s.root)
		o.tilt = tilt
		return s, cf
	end
	-- a leap: they have told where they are, the rest is the same for everybody
	local a = o.act
	if not a then
		local id = Client.under and Client.under(char)
		local ship = id and Client.byId(id)
		local to = ship and ship.lashed and Client.byId(ship.lashed)
		if not ship or not to then
			return nil, nil
		end
		local p = way(ship, at, if cf:PointToObjectSpace(frameOf(to.predict.pose).Position).X > 0 then 1 else -1, char)
		if not p then
			return nil, nil
		end
		a = { kind = "board", state = nil, ship = ship.id, hull = ship.hull, shape = nil, tilt = CFrame.identity, since = 0, up = 0, rest = 0, leave = false, slide = false,
			to = to, z = at.Z, z2 = 0, side = 1, side2 = 1, into = p.into, tall = 3, over = false, char = char, board = false, turn = CFrame.identity, cross = 1 }
		over(a :: Act, p, at)
		o.act = a
	end
	local b = a :: Act
	if b.over then
		return nil, nil
	end
	local s = BoardLeap.step(b.state, dt, live(b, cf, frameOf(b.to.predict.pose), at.X), 1)
	b.over = s.done
	local _, tilt = split(s.root)
	o.tilt = tilt
	return s, nil -- (their hands are not laid on the rail: the body arrives a little late)
end

-- Once a frame, for every character near the camera, after all its joints have their pose.
function Rigging.plant(char: Model, root: BasePart, joints: { [string]: any }, dt: number)
	local a = act
	local own = a ~= nil and a.char == char and a.shape ~= nil
	local kind = if own then (a :: Act).kind else char:GetAttribute(Data.Net.Attribute)
	local mine = char == Players.LocalPlayer.Character
	local want = own or not mine and (kind == "rig" or kind == "board")
	local o = shown[char]
	if not want and not o then
		return
	end
	if not o then
		o = { w = 0, shape = nil, tilt = CFrame.identity, on = false, act = nil, last = 0, v = 0, slide = 0, look = 0, still = 0, kind = nil, cross = 1, was = {} }
		shown[char] = o
	end
	local now = if own and (a :: Act).shape.mode == "wall" then "wall" else kind
	if want and o.kind ~= now then -- from one into the next: the pose goes over, it does not jump
		o.cross, o.act = if o.kind then 0 else 1, if kind == "board" then o.act else nil
		o.kind = now
	end
	local cf: CFrame? = nil
	if own then
		local Client = ships("ShipClient")
		local ship = Client.byId((a :: Act).ship)
		o.shape, o.tilt, o.on = (a :: Act).shape, (a :: Act).tilt, true
		cf = ship and frameOf(ship.predict.pose)
	elseif want then
		local lens = workspace.CurrentCamera
		local s: any = nil
		if lens and (lens.CFrame.Position - root.Position).Magnitude < CFG.ShowRange then
			s, cf = other(char, root, kind :: string, o, dt)
		end
		o.on = s ~= nil
		o.shape = s or o.shape
	else
		if o.on then
			o.cross = 0 -- (the hands let go; the arms follow softly)
		end
		if o.kind == "board" then o.land = 0 end
		o.on, o.kind = false, nil
	end
	o.w = math.clamp(o.w + (if o.on then dt else -dt) / CFG.Fade, 0, 1)
	if o.w <= 0 and not o.land then
		if not want then
			shown[char] = nil
		end
		return
	end
	if o.shape and o.w > 0 then
		wear(char, root, joints, o.shape, o.tilt, o.w, if o.on then cf else nil)
		if o.cross < 1 then
			o.cross = math.min(1, o.cross + dt / CFG.Cross)
			for key, joint in joints do
				local was = o.was[key]
				if was then
					joint.Transform = was:Lerp(joint.Transform, o.cross * o.cross * (3 - 2 * o.cross))
				end
			end
		end
		for key, joint in joints do
			o.was[key] = joint.Transform
		end
	end
	if o.land then
		o.land = (o.land :: number) + dt
		if want or (o.land :: number) >= CFG.LandSeconds then o.land = nil else settle(char, root, joints, (o.land :: number) / CFG.LandSeconds) end
	end
end

---------------------------------------------------------------------- the rungs the models leave out

type Strung = { ship: number, part: Part, ladder: any, rungs: { { Vector3 } }, made: number, wide: number, color: Color3 }
local strung: { [string]: Strung } = {} -- the ropes near the camera, on my ship and on the one lashed to her
local hung = {} -- (reused every frame)

local function rope(s: Strung)
	s.made += 1
	local ends = s.rungs[s.made]
	local beam = Instance.new("Beam")
	beam.Color, beam.Transparency, beam.LightInfluence = ColorSequence.new(s.color), NumberSequence.new(0), 1
	beam.Width0, beam.Width1, beam.Segments, beam.FaceCamera = s.wide, s.wide, 1, true
	for n, at in ends do
		local a = Instance.new("Attachment")
		a.Position = at
		a.Parent = s.part
		if n == 1 then beam.Attachment0 = a else beam.Attachment1 = a end
	end
	beam.Parent = s.part
end

local function string(ship: any, lens: Vector3)
	if ship.sinkingAt then
		return
	end
	local cf = frameOf(ship.predict.pose)
	local eye = cf:PointToObjectSpace(lens)
	for n, l in RigClimb.ladders(ship.hull) do
		local d = eye - l.foot
		local far = (d - l.up * math.clamp(d:Dot(l.up), 0, l.last)).Magnitude
		for k, on in { if l.strung then false else l, l.wall or false } do
			local key = ship.id .. "/" .. n .. "/" .. k
			local s = strung[key]
			if on and far < (if s then CFG.RungTo else CFG.RungFrom) and not (k == 1 and Rigging.fallen(ship, l)) then
				if not s then
					local part = Instance.new("Part")
					part.Name, part.Size, part.Transparency = "Ratlines", Vector3.one * 0.2, 1
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
					part.CFrame = cf
					part.Parent = workspace
					s = { ship = ship.id, part = part, ladder = on, rungs = RigClimb.rungs(on), made = 0, wide = if k == 1 then CFG.RungWide else CFG.StepWide, color = if k == 1 then CFG.RungColor else CFG.StepColor }
					strung[key] = s
				end
				for _ = 1, math.min(CFG.RungsAFrame, #s.rungs - s.made) do
					rope(s)
				end
				s.part.CFrame = cf
				hung[key] = true
			end
		end
	end
end

---------------------------------------------------------------------- what is offered

-- Where one stands to begin: beside the rope one swings round, or before the steps inside a bulwark.
local function beside(l: any): Vector3
	if l.wall then
		return l.wall.foot + l.wall.out * CFG.Before
	end
	return l.foot + l.along * l.gate + Vector3.new(-CFG.Beside * l.side, 0, 1.6 * l.entry)
end

local function offer(ship: any, cf: CFrame)
	local char, root = Local.body()
	local best: any, board = nil, false
	if root and char and not act and not ships("ShipClient").atHelm() and Local.owner == nil then
		local at = cf:PointToObjectSpace(root.Position)
		local far = CFG.Near
		for _, l in RigClimb.ladders(ship.hull) do
			local d = at - beside(l)
			local off = (d * Vector3.new(1, 0, 1)).Magnitude
			if off < far and math.abs(d.Y) < 6 then
				best, far = l, off
			end
		end
		if best and best.wall then -- the steps of the side she lies at lead over to her
			board = ship.lashed ~= nil and way(ship, best.wall.top + Vector3.new(0, CFG.BodyUp, 0), best.side, char) ~= nil
			if not board and Rigging.fallen(ship, best) then
				best = nil
			end
		elseif best and Rigging.fallen(ship, best) then
			best = nil
		end
	end
	offered, offersBoard = best, board
	local p = prompt :: ProximityPrompt
	local words = if board then "Board her" else "Climb"
	if best and p.ActionText ~= words then
		p.ActionText, p.ObjectText = words, if board then "Bulwark" else "Shrouds"
	end
end

-- Once a frame: the ship I stand on, or nil. lens: where the camera is.
function Rigging.aboard(ship: any, lens: Vector3)
	if zoom then
		zooming(math.min(os.clock() - zoomAt, 0.1))
	end
	local part = spot
	if not part or not (ships("ShipSim") and ships("ShipDeck") and ships("ShipConfig") and ships("ShipClient")) then
		return
	end
	table.clear(hung)
	if ship then
		string(ship, lens)
		local other = ship.lashed and ships("ShipClient").byId(ship.lashed)
		if other then
			string(other, lens)
		end
		local now = os.clock()
		local cf = frameOf(ship.predict.pose)
		if now > lookAt then
			lookAt = now + CFG.OfferEvery
			offer(ship, cf)
		end
		if offered and not act then
			local l = offered.wall or offered
			part.CFrame = CFrame.new(cf * (l.foot + l.along * l.gate + l.up * 2.2))
		end
	else
		offered = nil
	end
	local parent = if offered and not act then workspace else nil
	if part.Parent ~= parent then
		part.Parent = parent
	end
	for key, s in strung do
		if not hung[key] then
			s.part:Destroy()
			strung[key] = nil
		end
	end
end

local started = false
function Rigging.start()
	if started then
		return
	end
	started = true
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = "ShroudFoot", Vector3.one * 0.4, 1
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText, p.HoldDuration = "Climb", "Shrouds", 0
	p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	p.RequiresLineOfSight, p.MaxActivationDistance = false, 9
	p.Parent = part
	spot, prompt = part, p
	p.Triggered:Connect(function()
		if offered then
			climbOn(offered, offersBoard)
		end
	end)
	Local.onJump(function()
		local now = os.clock()
		if now - jumpedAt < CFG.Jump then
			return
		end
		jumpedAt = now
		local a = act
		if a then
			if a.kind == "rig" and a.state.mode == "climb" then
				a.slide = true
			end
		else
			leap()
		end
	end)
	Local.onRefuse(function()
		finish(Vector3.zero)
	end)
end

return Rigging
