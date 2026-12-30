--!strict
-- Purpose: your own body up a ship's shrouds, on lookout, down the ropes again, and over to a ship lashed alongside; and how everybody else doing it is shown.
-- Dependencies: RigClimb, BoardLeap (how it looks), DeckStand (rails), WeaponAnims, TraverseLocal + TraverseData (who owns the body, the one remote); Ships.ShipClient and Ships.ShipSim, looked up later: without ships nothing here ever starts.
-- Public: Rigging.start(); .move(ship, dt) -> (CFrame?, shipId?, velocity?) for ShipClient.carry; .plant(char, root, joints, dt) for CombatClient; .busy() -> boolean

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
	Near = 4.2, -- studs along the deck from the place beside the last rope that offer the climb
	Beside = Vector3.new(-1.7, 0, 1.6), -- that place, from the foot of the rope: inboard and aft (starboard)
	FastAfter = 0.7, -- seconds of climbing without a stop until the body goes hand over hand as fast as it can
	LookAfter = 0.5, -- seconds of rest at the masthead before the lookout begins
	Jump = 0.22, -- one press counts once
	RailFrom = 6, -- studs before the own rail from which a jump becomes a leap
	RailPace = 4, -- studs/s towards the rail it takes
	Aside = { 0, 1.5, -1.5, 3, -3, 4.5, -4.5 }, -- places along her rail that are tried, nearest first, until one has room behind it
	Room = 5, Body = 1.1, -- studs free behind her rail, and half a body's width
	RailHigh = 2.4, -- over the deck, on hulls nobody has measured
	Fade = 0.2, -- seconds from the walk into the climb and back
	OthersFrom = 2.4, OthersTo = 4.5, -- how near its ropes somebody else's body must be to be shown on them
	ShowRange = 220, -- studs from the camera
	DropKey = Enum.KeyCode.C, DropPad = Enum.KeyCode.ButtonB,
}
local DROP = "RiggingLetGo"

local Rigging = {}

type Act = {
	kind: string, state: any, ship: number, hull: string, shape: any, tilt: CFrame, since: number, up: number, rest: number, leave: boolean, slide: boolean,
	to: any?, z: number, z2: number, side: number, side2: number, into: Vector3, tall: number, over: boolean, char: Model,
}
type Shown = { w: number, shape: any, tilt: CFrame, on: boolean, act: Act?, last: number, v: number, slide: number, look: number, still: number }

local act: Act? = nil
local shown: { [Model]: Shown } = setmetatable({}, { __mode = "k" }) :: any
local prompt: ProximityPrompt? = nil
local spot: BasePart? = nil
local offered: any = nil -- the ropes the prompt speaks of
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

local function deckY(hull: string, y: number): number
	local Deck = ships("ShipDeck")
	local best = y
	local far = math.huge
	for _, f in if Deck then Deck.floors(hull) else {} do
		if math.abs(f.y - y) < far then
			best, far = f.y, math.abs(f.y - y)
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
	return Vector3.new(side * (if Config then Config.hull(hull).beam / 2 else 8), deckY(hull, y) + CFG.RailHigh, z)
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
		to = nil, z = 0, z2 = 0, side = 1, side2 = 1, into = Vector3.xAxis, tall = tall, over = false, char = char,
	}
	act = a
	hold(human, true)
	Local.send(kind)
	return a
end

local function climbOn(ladder: any)
	local Client = ships("ShipClient")
	local ship = Client and Client.ship()
	local char, root, human = Local.body()
	if act or not ship or not char or not root or not human or not Local.able(human) or Client.atHelm() then
		return
	end
	local cf = frameOf(ship.predict.pose)
	local from = cf:Inverse() * root.CFrame
	local tall = human.HipHeight + root.Size.Y / 2
	if begin("rig", RigClimb.new(ladder, from.Position, yawOf(from.LookVector), cf:VectorToObjectSpace(root.AssemblyLinearVelocity) * Vector3.new(1, 0, 1)), ship, char, human, tall) then
		ContextActionService:BindAction(DROP, letGo, true, CFG.DropKey, CFG.DropPad)
		ContextActionService:SetTitle(DROP, "Let go")
	end
end

-- her rail, the way over and her planks, seen from the ship the leap began on
local function live(a: Act, mine: CFrame, hers: CFrame, x: number): any
	local lip = mine:Inverse() * (hers * railOf(a.to.hull, a.side2, a.z2, 0))
	local rail = railOf(a.hull, a.side, a.z, 0)
	local way = (lip - rail) * Vector3.new(1, 0, 1)
	-- the plank under the body, or the first one behind her rail
	local spotOn = hers:Inverse() * (mine * Vector3.new(x, lip.Y, a.z))
	local inside = railOf(a.to.hull, a.side2, a.z2, 0)
	local planks = Vector3.new(a.side2 * math.min(a.side2 * spotOn.X, a.side2 * inside.X - BoardLeap.CFG.Over), deckY(a.to.hull, inside.Y - CFG.RailHigh), a.z2)
	return { rail = rail, lip = lip, into = if way.Magnitude > 0.5 then way.Unit else a.into, deck = (mine:Inverse() * (hers * planks)).Y }
end

-- A jump towards the rail beside a ship that is lashed to mine. True: it has become a leap.
local function leap(): boolean
	local Client = ships("ShipClient")
	local ship = Client and Client.ship()
	local other = ship and ship.lashed and Client.byId(ship.lashed)
	local char, root, human = Local.body()
	if act or not ship or not other or other.sinkingAt or not char or not root or not human or human.FloorMaterial == Enum.Material.Air or not Local.able(human) or Client.atHelm() then
		return false
	end
	local mine, hers = frameOf(ship.predict.pose), frameOf(other.predict.pose)
	local at, v = mine:PointToObjectSpace(root.Position), mine:VectorToObjectSpace(root.AssemblyLinearVelocity)
	local side = if mine:PointToObjectSpace(hers.Position).X > 0 then 1 else -1
	local tall = human.HipHeight + root.Size.Y / 2
	local rail = railOf(ship.hull, side, at.Z, at.Y - tall)
	if v.X * side < CFG.RailPace or rail.X * side - at.X * side > CFG.RailFrom then
		return false
	end
	local side2 = if hers:PointToObjectSpace(mine.Position).X > 0 then 1 else -1
	local over = hers:PointToObjectSpace(mine * rail)
	rays.FilterDescendantsInstances = { char }
	for _, aside in CFG.Aside do
		local lip = railOf(other.hull, side2, over.Z + aside, 0)
		local gap = (mine:PointToObjectSpace(hers * lip) - rail) * Vector3.new(1, 0, 1)
		local kind = BoardLeap.reach(gap.Magnitude, (mine:PointToObjectSpace(hers * lip)).Y - rail.Y)
		if kind and gap.X * side > 0 and not workspace:Spherecast(hers * (lip + Vector3.new(0, 2.6, 0)), CFG.Body, hers:VectorToWorldSpace(Vector3.new(-side2 * CFG.Room, 0, 0)), rays) then
			local a = begin("board", BoardLeap.new(at, gap.Magnitude, (mine:PointToObjectSpace(hers * lip)).Y - rail.Y, tall), ship, char, human, tall)
			if a then
				a.to, a.side, a.side2, a.z, a.z2, a.into = other, side, side2, at.Z, over.Z + aside, gap.Unit
				return true
			end
			return false
		end
	end
	return false
end

---------------------------------------------------------------------- one frame, from ShipClient.carry

function Rigging.busy(): boolean
	return act ~= nil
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
	local s
	if a.kind == "rig" then
		local st = a.state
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
		s = RigClimb.step(st, dt, { climb = go, fast = a.up > CFG.FastAfter, slide = a.slide, look = a.rest > CFG.LookAfter, off = a.leave or atFoot and go < -0.3, roll = lean })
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
	for _, right in { true, false } do
		local q = if right then "R" else "L"
		local hand, foot = (s["onHand" .. q] or s.hands) * w, s["onFoot" .. q] * w
		local up, low = joints[q .. "S"], joints[q .. "E"]
		if hand > 0.01 and up and low then
			local x, y = Anims.armTo(char, right, cf * s["hand" .. q], chest)
			if x then
				up.Transform, low.Transform = up.Transform:Lerp(x, hand), low.Transform:Lerp(y, hand)
			end
		end
		up, low = joints[q .. "H"], joints[q .. "K"]
		if foot > 0.01 and up and low then
			local x, y = Anims.legTo(char, right, cf * s["foot" .. q], hips, if s.onHandR then 0.55 else 0.1)
			if x then
				up.Transform, low.Transform = up.Transform:Lerp(x, foot), low.Transform:Lerp(y, foot)
			end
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
			if off < far then
				best, far = l, off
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
	local Net = Client.ship and Client.byId
	local a = o.act
	if not a then
		local id = Client.under and Client.under(char)
		local ship = id and Net(id)
		local to = ship and ship.lashed and Net(ship.lashed)
		if not ship or not to then
			return nil, nil
		end
		local hers = frameOf(to.predict.pose)
		local side = if cf:PointToObjectSpace(hers.Position).X > 0 then 1 else -1
		local side2 = if hers:PointToObjectSpace(cf.Position).X > 0 then 1 else -1
		local rail = railOf(ship.hull, side, at.Z, at.Y - 3)
		local z2 = hers:PointToObjectSpace(cf * rail).Z
		local gap = (cf:PointToObjectSpace(hers * railOf(to.hull, side2, z2, 0)) - rail) * Vector3.new(1, 0, 1)
		a = { kind = "board", state = BoardLeap.new(at, gap.Magnitude, 0, 3), ship = ship.id, hull = ship.hull, shape = nil, tilt = CFrame.identity, since = 0, up = 0, rest = 0, leave = false, slide = false,
			to = to, z = at.Z, z2 = z2, side = side, side2 = side2, into = gap.Unit, tall = 3, over = false, char = char }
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
		o = { w = 0, shape = nil, tilt = CFrame.identity, on = false, act = nil, last = 0, v = 0, slide = 0, look = 0, still = 0 }
		shown[char] = o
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
		o.on = false
	end
	o.w = math.clamp(o.w + (if o.on then dt else -dt) / CFG.Fade, 0, 1)
	if o.w <= 0 then
		if not want then
			shown[char] = nil
		end
		return
	end
	if o.shape then
		wear(char, root, joints, o.shape, o.tilt, o.w, if o.on then cf else nil)
	end
end

---------------------------------------------------------------------- what is offered

local function offer()
	local Client = ships("ShipClient")
	local ship = Client and ships("ShipSim") and Client.ship()
	local _, root = Local.body()
	local best: any = nil
	if ship and root and not act and not Client.atHelm() and Local.owner == nil then
		local cf = frameOf(ship.predict.pose)
		local at = cf:PointToObjectSpace(root.Position)
		local far = CFG.Near
		for _, l in RigClimb.ladders(ship.hull) do
			local rope = l.foot + l.along * l.half
			local beside = rope + CFG.Beside * Vector3.new(l.side, 1, 1)
			local d = ((at - beside) * Vector3.new(1, 0, 1)).Magnitude
			if d < far and math.abs(at.Y - beside.Y) < 6 then
				best, far = l, d
			end
		end
		if best then
			local part = spot :: BasePart
			part.CFrame = CFrame.new(cf * (best.foot + best.along * best.half + best.up * 1.5))
			if part.Parent == nil then
				part.Parent = workspace
			end
		end
	end
	offered = best
	if not best and spot and spot.Parent then
		spot.Parent = nil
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
			climbOn(offered)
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
	game:GetService("RunService").Heartbeat:Connect(offer)
end

return Rigging
