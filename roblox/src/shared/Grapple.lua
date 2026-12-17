--!strict
-- Purpose: the rope grappling hook. Hold to swing on the line and be thrown on when you let go; tap to zip to the point. Every nearby rope is drawn.
-- Dependencies: ReplicatedStorage.TraverseData, TraverseLocal, ObjectPool, ElysiumTheme. TraverseService checks each throw (item, range, sight, cooldown).
-- Public: Grapple.start(), .stop(), .stats().

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(ReplicatedStorage:WaitForChild("TraverseData"))
local Local = require(ReplicatedStorage:WaitForChild("TraverseLocal"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local GRAPPLE, NET = Data.Grapple, Data.Net
local ROPE, SWING, ZIP, FIND, TREES = GRAPPLE.Rope, GRAPPLE.Swing, GRAPPLE.Zip, GRAPPLE.Find, GRAPPLE.Trees
local UP = Vector3.yAxis
local ACTION = "Grapple"
local PRESS_GAP = 0.15 -- seconds between throws the client even asks for
local WORLD_RAY_TRIES = 4 -- bodies in the way a ray will pass through before it gives up
local COOLDOWN_MARGIN = 0.12 -- on top of the cooldown, for the trip to the server
local SLACK_FLYING, SLACK_TAUT = 0.2, 0.03 -- how far the rope hangs below the straight line, as a share of its length

local Grapple = {}

type Throw = { character: Model, root: BasePart, groundedAt: number?, part: BasePart, point: Vector3, startedAt: number, length: number, zip: boolean, held: boolean }
type Rope = { kit: Part, hand: BasePart, point: Vector3, startedAt: number, flyTime: number, taut: boolean }

local player = Players.LocalPlayer :: Player
local connections: { RBXScriptConnection } = {}
local stepConnection: RBXScriptConnection? = nil
local drawConnection: RBXScriptConnection? = nil
local throw: Throw? = nil
local ropes: { [Model]: Rope } = {}
local ropeCount = 0
local lastPress = 0
local lastRelease = 0
local thrown = 0
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.RespectCanCollide = true

-- One rope: an unseen anchored part that carries both ends and the beam between them.
local ropePool = ObjectPool.new(function(): Instance
	local part = Instance.new("Part")
	part.Name = "GrappleRope"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	local near = Instance.new("Attachment")
	near.Name = "Near"
	near.Parent = part
	local far = Instance.new("Attachment")
	far.Name = "Far"
	far.Parent = part
	local beam = Instance.new("Beam")
	beam.Name = "Line"
	beam.Attachment0 = near
	beam.Attachment1 = far
	beam.FaceCamera = true
	beam.Segments = ROPE.Segments
	beam.Width0 = ROPE.Width
	beam.Width1 = ROPE.Width
	beam.Color = ColorSequence.new(Theme.Color.InkSoft :: Color3)
	beam.LightInfluence = 1
	beam.Transparency = NumberSequence.new(0)
	beam.Parent = part
	return part
end, 8)

local function ropeFolder(): Instance
	local folder = workspace:FindFirstChild("ClientRopes")
	if folder then return folder end
	local made = Instance.new("Folder")
	made.Name = "ClientRopes"
	made.Parent = workspace
	return made
end

local function handOf(character: Model): BasePart?
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("HumanoidRootPart")
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function drawRope(rope: Rope, now: number)
	local kit = rope.kit
	local near = kit:FindFirstChild("Near") :: Attachment
	local far = kit:FindFirstChild("Far") :: Attachment
	local beam = kit:FindFirstChild("Line") :: Beam
	local from = rope.hand.Position
	local flown = if rope.flyTime > 0 then math.clamp((now - rope.startedAt) / rope.flyTime, 0, 1) else 1
	local tip = from:Lerp(rope.point, flown)
	local span = tip - from
	local length = span.Magnitude
	if length < 0.05 then
		beam.Enabled = false
		return
	end
	local dir = span / length
	local slack = if rope.taut and flown >= 1 then SLACK_TAUT else SLACK_FLYING * (1 - flown * 0.5)
	-- the beam bends towards each end's right vector, so both are tipped below the line to make the rope hang
	near.WorldCFrame = CFrame.lookAlong(from, (dir - UP * slack).Unit) * CFrame.Angles(0, math.rad(90), 0)
	far.WorldCFrame = CFrame.lookAlong(tip, (dir + UP * slack).Unit) * CFrame.Angles(0, math.rad(90), 0)
	beam.CurveSize0 = length / 3
	beam.CurveSize1 = length / 3
	beam.Enabled = true
end

local removeRope: (Model) -> ()

local function drawAll()
	local now = os.clock()
	for character, rope in ropes do
		if rope.hand.Parent and character.Parent then
			drawRope(rope, now)
		else
			-- the body it hung from is gone
			removeRope(character)
		end
	end
end

removeRope = function(character: Model)
	local rope = ropes[character]
	if not rope then return end
	ropes[character] = nil
	ropeCount -= 1
	ropePool:give(rope.kit)
	if ropeCount <= 0 and drawConnection then
		drawConnection:Disconnect()
		drawConnection = nil
	end
end

local function addRope(character: Model, point: Vector3, flyTime: number): Rope?
	removeRope(character)
	local hand = handOf(character)
	if not hand then return nil end
	local kit = ropePool:take() :: Part
	kit.CFrame = CFrame.new(point)
	kit.Parent = ropeFolder()
	local rope: Rope = { kit = kit, hand = hand, point = point, startedAt = os.clock(), flyTime = flyTime, taut = false }
	ropes[character] = rope
	ropeCount += 1
	if not drawConnection then drawConnection = RunService.PreRender:Connect(drawAll) end
	return rope
end

-- Other players: a rope while their character says it is reeling and they are near enough to see.
local function watchOther(character: Instance)
	if not character:IsA("Model") or character == player.Character then return end
	local function refresh()
		local at = character:GetAttribute(NET.Point)
		local camera = workspace.CurrentCamera
		local point = if typeof(at) == "Vector3" then at :: Vector3 else nil
		if point and camera and character:GetAttribute(NET.Attribute) == "reel" and (camera.CFrame.Position - point).Magnitude <= ROPE.Range then
			if not ropes[character] and ropeCount < (ROPE.Max[Local.quality() + 1] or ROPE.Max[1]) then
				local hand = handOf(character)
				local distance = if hand then (hand.Position - point).Magnitude else 0
				local rope = addRope(character, point, math.min(distance / GRAPPLE.RopeSpeed, GRAPPLE.RopeFly))
				if rope then rope.taut = true end
			end
		else
			removeRope(character)
		end
	end
	local connection = character:GetAttributeChangedSignal(NET.Attribute):Connect(refresh)
	local gone: RBXScriptConnection
	gone = CollectionService:GetInstanceRemovedSignal(NET.Tag):Connect(function(instance)
		if instance ~= character then return end
		connection:Disconnect()
		gone:Disconnect()
		removeRope(character)
	end)
	refresh()
end

local function setTurning(root: BasePart, on: boolean)
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	local _, turn = Local.holders(root)
	turn.Responsiveness = GRAPPLE.Turn
	turn.Enabled = on
	humanoid.AutoRotate = not on
end

local function finish(velocity: Vector3?)
	local t = throw
	if not t then return end
	throw = nil
	lastRelease = os.clock()
	if stepConnection then
		stepConnection:Disconnect()
		stepConnection = nil
	end
	setTurning(t.root, false)
	removeRope(t.character)
	Local.send(nil)
	Local.release(velocity)
end

local function capped(velocity: Vector3): Vector3
	return if velocity.Magnitude > GRAPPLE.MaxSpeed then velocity.Unit * GRAPPLE.MaxSpeed else velocity
end

-- The throw you leave a swing with: the speed you have, a kick forward, and lift if you were already rising.
local function swingRelease(root: BasePart): Vector3
	local velocity = root.AssemblyLinearVelocity
	local flat = velocity * Vector3.new(1, 0, 1)
	local out = velocity * SWING.ReleaseBoost
	if flat.Magnitude > 1 then out += flat.Unit * SWING.ReleaseKick end
	if velocity.Y > -4 then out += UP * SWING.ReleaseUp end
	return capped(out)
end

local function zipRelease(root: BasePart, lift: number): Vector3
	return capped(root.AssemblyLinearVelocity * ZIP.ReleaseBoost + UP * lift)
end

local function step(dt: number)
	local t = throw
	local character, root, humanoid = Local.body()
	if not t then return end
	if not character or not root or not humanoid or root ~= t.root or not t.part.Parent or not Local.able(humanoid) then
		finish(nil)
		return
	end
	local now = os.clock()
	local elapsed = now - t.startedAt
	-- feet back on the ground end a swing: a taut rope and a walking body only fight each other
	if not t.zip and humanoid.FloorMaterial ~= Enum.Material.Air and elapsed > SWING.GroundGrace then
		local since = t.groundedAt or now
		t.groundedAt = since
		if now - since > SWING.GroundGrace then
			finish(nil)
			return
		end
	else
		t.groundedAt = nil
	end
	local to = t.point - root.Position
	local distance = to.Magnitude
	if elapsed > GRAPPLE.MaxTime then
		finish(if t.zip then zipRelease(root, 0) else swingRelease(root))
		return
	end
	if t.zip and distance <= ZIP.Arrive then
		finish(zipRelease(root, ZIP.ArriveHop))
		return
	end
	local dir = to / distance
	local velocity = root.AssemblyLinearVelocity
	if not t.zip and dir.Y < SWING.AutoRelease and velocity.Y > 0 and elapsed > GRAPPLE.TapTime then
		-- the top of the upswing: holding on any longer would only drag you back
		finish(swingRelease(root))
		return
	end
	t.length = math.max(GRAPPLE.MinLength, math.min(t.length, distance) - (if t.zip then ZIP.ReelSpeed else SWING.Shorten) * dt)
	if distance > t.length then
		-- the rope is taut: the body comes in at least as fast as the rope is stretched
		local inward = velocity:Dot(dir)
		local needed = math.min(GRAPPLE.MaxSpeed, (distance - t.length) * GRAPPLE.Tighten)
		if inward < needed then velocity += dir * (needed - inward) end
		if t.zip then velocity += dir * (ZIP.Pull * dt) end
	end
	local camera = workspace.CurrentCamera
	local flat = velocity * Vector3.new(1, 0, 1)
	local heading = if flat.Magnitude > 3 then flat.Unit elseif camera then (camera.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit else root.CFrame.LookVector
	if not t.zip and velocity.Magnitude < SWING.BoostTo then
		-- along the swing, not through the rope: the push follows the arc
		local along = heading - dir * heading:Dot(dir)
		if along.Magnitude > 0.05 then velocity += along.Unit * (SWING.Boost * dt) end
	end
	local _, right = Local.moveInput()
	if camera and right ~= 0 then velocity += camera.CFrame.RightVector * (GRAPPLE.Steer * right * dt) end
	velocity = capped(velocity)
	root.AssemblyLinearVelocity = velocity
	-- the body turns into the swing and leans along the rope, eased by the constraint
	local _, turn = Local.holders(root)
	local lean = UP:Lerp(dir, GRAPPLE.Lean)
	if heading == heading and lean.Magnitude > 0.01 and math.abs(heading:Dot(lean.Unit)) < 0.98 then
		turn.CFrame = CFrame.lookAlong(Vector3.zero, heading, lean.Unit)
	end
end

-- A ray that looks only at the fixed world: bodies, mounts and loose things in the way are passed through.
local function worldRay(origin: Vector3, direction: Vector3, params: RaycastParams): RaycastResult?
	local skipped: { Instance }? = nil
	local base = params.FilterDescendantsInstances
	local hit: RaycastResult? = nil
	for _ = 1, WORLD_RAY_TRIES do
		hit = workspace:Raycast(origin, direction, params)
		if not hit or hit.Instance.Anchored or hit.Instance:IsA("Terrain") then break end
		local list = skipped or table.clone(base)
		skipped = list
		-- a whole body when it is one (it has a Humanoid), else just the loose part: a model can also be the map itself
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		table.insert(list, if model and model:FindFirstChildOfClass("Humanoid") then model else hit.Instance)
		params.FilterDescendantsInstances = list
		hit = nil
	end
	if skipped then params.FilterDescendantsInstances = base end
	return hit
end

local function validHold(root: BasePart, hit: RaycastResult?): boolean
	if not hit or not hit.Instance:IsA("BasePart") or CollectionService:HasTag(hit.Instance, GRAPPLE.NeverTag) then return false end
	-- only the fixed world holds a hook: never a player, a horse, a creature or anything loose (the server checks the same)
	if not hit.Instance.Anchored and not hit.Instance:IsA("Terrain") then return false end
	local distance = (hit.Position - root.Position).Magnitude
	return distance <= GRAPPLE.Range and distance >= GRAPPLE.MinRange
end

-- A hold found for you: rays ahead and up from the body; the highest one ahead wins.
local function findHold(root: BasePart, look: Vector3): (BasePart?, Vector3?)
	local flat = look * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.01 then return nil, nil end
	local ahead = CFrame.lookAlong(root.Position, flat.Unit)
	local bestPart: BasePart? = nil
	local bestPoint: Vector3? = nil
	local bestScore = -math.huge
	for _, pitch in FIND.Pitch do
		for _, yaw in FIND.Yaw do
			local direction = (ahead * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)).LookVector
			local hit = worldRay(root.Position, direction * FIND.Range, aimParams)
			if hit and validHold(root, hit) then
				local offset = hit.Position - root.Position
				local score = offset.Y * FIND.HeightWeight + offset:Dot(flat.Unit) * FIND.AheadWeight
				if score > bestScore then
					bestScore, bestPart, bestPoint = score, hit.Instance :: BasePart, hit.Position
				end
			end
		end
	end
	return bestPart, bestPoint
end

-- The point of a box nearest to a world point, pulled `inset` studs back towards the box's middle.
local function intoBox(part: BasePart, point: Vector3, inset: number): Vector3
	local half = part.Size / 2
	local p = part.CFrame:Inverse() * point
	local function clampAxis(v: number, h: number): number
		local room = math.max(0, h - inset)
		return math.clamp(v, -room, room)
	end
	return part.CFrame * Vector3.new(clampAxis(p.X, half.X), clampAxis(p.Y, half.Y), clampAxis(p.Z, half.Z))
end

-- A tree near the aim: the part of it nearest to a spot up among its boughs, and that spot.
-- Runs on a press, never per frame; only trees streamed in near you are looked at.
local function treeHold(root: BasePart, origin: Vector3, look: Vector3, cone: number): (BasePart?, Vector3?)
	local best: BasePart? = nil
	local bestPoint: Vector3? = nil
	local bestOff = cone
	local checked = 0
	-- one tree: a Model (its anchored part nearest the spot holds) or a lone part (it holds itself)
	local function consider(tree: Instance)
		local isModel = tree:IsA("Model")
		if not (isModel or tree:IsA("BasePart")) or not tree:IsDescendantOf(workspace) then return end
		local base = if isModel then (tree :: Model):GetPivot().Position else (tree :: BasePart).Position
		local flatGap = (base - root.Position) * Vector3.new(1, 0, 1)
		if flatGap.Magnitude > GRAPPLE.Range then return end
		checked += 1
		local box: CFrame, size: Vector3
		if isModel then
			box, size = (tree :: Model):GetBoundingBox()
		else
			box, size = (tree :: BasePart).CFrame, (tree :: BasePart).Size
		end
		local spot = box.Position + UP * (size.Y * (TREES.Height - 0.5))
		local off = 1 - (spot - origin).Unit:Dot(look)
		if off >= bestOff or spot.Y - root.Position.Y < TREES.MinHeight then return end
		local holder: BasePart? = nil
		if isModel then
			local holderGap = math.huge
			for _, part in tree:GetDescendants() do
				if part:IsA("BasePart") and part.Anchored and not CollectionService:HasTag(part, GRAPPLE.NeverTag) then
					local gap = (intoBox(part, spot, 0) - spot).Magnitude
					if gap < holderGap then holder, holderGap = part, gap end
				end
			end
		elseif (tree :: BasePart).Anchored and not CollectionService:HasTag(tree, GRAPPLE.NeverTag) then
			holder = tree :: BasePart
		end
		if holder then
			local point = intoBox(holder, spot, TREES.Inset)
			local distance = (point - root.Position).Magnitude
			if distance <= GRAPPLE.Range and distance >= GRAPPLE.MinRange then
				best, bestPoint, bestOff = holder, point, off
			end
		end
	end
	for _, tree in CollectionService:GetTagged(TREES.Tag) do
		if checked >= TREES.MaxChecked then break end
		consider(tree)
	end
	-- forests whose trees carry no tag: the children of the map's forest folders
	local map = workspace:FindFirstChild("ElysiumMap")
	for _, name in TREES.Folders do
		local forest = map and map:FindFirstChild(name)
		if forest then
			for _, tree in forest:GetChildren() do
				if checked >= TREES.MaxChecked then break end
				consider(tree)
			end
		end
	end
	return best, bestPoint
end

-- Where the hook bites: a marked point near the aim, else the surface you look up at, else a tree near the aim,
-- else a hold found ahead and above.
local function aim(character: Model, root: BasePart): (BasePart?, Vector3?)
	local camera = workspace.CurrentCamera
	if not camera then return nil, nil end
	local origin, look = camera.CFrame.Position, camera.CFrame.LookVector
	aimParams.FilterDescendantsInstances = { character, ropeFolder() }
	local best: BasePart? = nil
	local bestOff = GRAPPLE.AimSnap
	for _, part in CollectionService:GetTagged(GRAPPLE.PointTag) do
		if part:IsA("BasePart") and part.Anchored and part:IsDescendantOf(workspace) then
			local distance = (part.Position - root.Position).Magnitude
			if distance <= GRAPPLE.Range and distance >= GRAPPLE.MinRange then
				local off = 1 - (part.Position - origin).Unit:Dot(look)
				if off < bestOff then
					local hit = worldRay(root.Position, part.Position - root.Position, aimParams)
					if not hit or hit.Instance == part then
						best, bestOff = part, off
					end
				end
			end
		end
	end
	if best then return best, best.Position end
	local reach = GRAPPLE.Range + (origin - root.Position).Magnitude
	local looked = worldRay(origin, look * reach, aimParams)
	local lookedOk = validHold(root, looked)
	if looked and lookedOk and looked.Position.Y - root.Position.Y >= GRAPPLE.AimAbove then return looked.Instance :: BasePart, looked.Position end
	local treePart, treePoint = treeHold(root, origin, look, TREES.AimCone)
	if treePart then return treePart, treePoint end
	local part, point = findHold(root, look)
	if part then return part, point end
	treePart, treePoint = treeHold(root, origin, look, TREES.WideCone)
	if treePart then return treePart, treePoint end
	if looked and lookedOk then return looked.Instance :: BasePart, looked.Position end
	return nil, nil
end

-- How long the rope may be so that the bottom of the swing clears the ground under you.
local function swingLength(root: BasePart, point: Vector3, distance: number): number
	local ground = worldRay(root.Position, -UP * (GRAPPLE.Range * 2), aimParams)
	if not ground then return distance end
	return math.clamp(point.Y - ground.Position.Y - SWING.GroundClear, GRAPPLE.MinLength, distance)
end

local function tryThrow()
	local now = os.clock()
	if now - lastPress < PRESS_GAP then return end
	lastPress = now
	-- the server would refuse a throw inside the cooldown; never start one it will take back
	if now - lastRelease < GRAPPLE.Cooldown + COOLDOWN_MARGIN then return end
	local readyAt = player:GetAttribute("CD_Grapple")
	if typeof(readyAt) == "number" and readyAt > workspace:GetServerTimeNow() then return end
	local character, root, humanoid = Local.body()
	if not character or not root or not humanoid or not Local.able(humanoid) then return end
	local part, point = aim(character, root)
	if not part or not point or not Local.take("rope") then return end
	local distance = (point - root.Position).Magnitude
	-- the pull starts with the press; only the drawn line takes a moment to arrive
	throw = { character = character, root = root, groundedAt = nil, part = part, point = point, startedAt = now, length = swingLength(root, point, distance), zip = false, held = true }
	thrown += 1
	local rope = addRope(character, point, math.min(distance / GRAPPLE.RopeSpeed, GRAPPLE.RopeFly))
	if rope then rope.taut = true end
	Local.send("reel", part, point)
	-- feet on the ground grip it: leave the ground first
	if humanoid.FloorMaterial ~= Enum.Material.Air then humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
	setTurning(root, true)
	if not stepConnection then stepConnection = RunService.Heartbeat:Connect(step) end
end

local function letGo()
	local t = throw
	local _, root = Local.body()
	if not t then return end
	if not root then
		finish(nil)
	elseif t.zip then
		finish(zipRelease(root, ZIP.ReleaseUp))
	else
		finish(swingRelease(root))
	end
end

-- The key came up: a quick tap turns the throw into a zip, a hold ends the swing.
local function onKeyUp()
	local t = throw
	if not t or not t.held then return end
	t.held = false
	if t.zip then return end
	if os.clock() - t.startedAt < GRAPPLE.TapTime then
		local _, root = Local.body()
		t.zip = true
		if root then t.length = (t.point - root.Position).Magnitude end
		return
	end
	letGo()
end

function Grapple.start()
	if #connections > 0 then return end
	ContextActionService:BindAction(ACTION, function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			if throw then letGo() else tryThrow() end
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			onKeyUp()
		else
			return Enum.ContextActionResult.Pass
		end
		return Enum.ContextActionResult.Sink
	end, true, GRAPPLE.Key, GRAPPLE.Pad)
	ContextActionService:SetTitle(ACTION, "Hook")
	for _, connection in Local.onJump(function()
		local t = throw
		if t and os.clock() - t.startedAt > GRAPPLE.TapTime then letGo() end
	end) do table.insert(connections, connection) end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(NET.Tag):Connect(watchOther))
	for _, character in CollectionService:GetTagged(NET.Tag) do watchOther(character) end
	Local.onRefuse(function()
		if throw then finish(nil) end
	end)
end

function Grapple.stop()
	if throw then finish(nil) end
	ContextActionService:UnbindAction(ACTION)
	for _, connection in connections do connection:Disconnect() end
	table.clear(connections)
	for character in ropes do removeRope(character) end
end

function Grapple.stats(): { [string]: any }
	return { ropes = ropeCount, thrown = thrown, active = throw ~= nil }
end

return Grapple
