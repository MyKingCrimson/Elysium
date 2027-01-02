--!strict
-- Purpose: your own body between water and ground: hauling out over an edge (a moving deck too), standing up out of the crawl, the flat dive from a run. Asks WaterEdge how, and shows it.
-- Dependencies: WaterEdge, WeaponAnims (armTo, legTo; without them hands and foot are only posed), DiveConfig.Climb. Called by DiveClient, which owns the triggers and the driver.
-- Public: ledge(root, surface, yaw, rays) -> Ledge?, climb(root, human, ledge, move, go), step(dt, go) -> Shape?, settle(pitch, roll), air(dt, far?, down, over), lying(), dive(velocity), diving(), sink(dt, below) -> velocity, lie, over?; pose() -> pose?, plant(dt, root, joints, loco, wet), clear()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local WaterEdge = require(ReplicatedStorage:WaitForChild("WaterEdge")) :: any
local CLIMB, FLAT = Config.Climb, Config.Flat

local Edge = {}

export type Ledge = { lip: Vector3, over: BasePart?, room: number, ground: number }
type Haul = { c: any, over: BasePart?, from: CFrame?, moved: CFrame, room: number, ahead: Vector3, run: number }

local haul: Haul? -- the climb that is going on
local shape: any -- where it has the body, hands and foot now, in the world
local stepping = false -- the first stride of this climb has begun
local rest: { pitch: number, roll: number, t: number }? -- the lying that is left after the water has let go
local lie = 0 -- how far the body lies forward in the air, on its way into a flat dive
local dive: { t: number, v: Vector3 }? -- the flat dive's glide under the surface

local anims: any = nil
local function hands(): any
	if anims == nil then
		local m = ReplicatedStorage:FindFirstChild("WeaponAnims")
		local a = m and (require :: any)(m)
		anims = if a and a.armTo and a.legTo then a else false
	end
	return anims
end

function Edge.clear()
	haul, shape, rest, dive, lie, stepping = nil, nil, nil, nil, 0, false
end

---------------------------------------------------------------------- hauling out

-- The edge straight ahead, how far beyond it the body has room, and the ground it will stand on.
function Edge.ledge(root: BasePart, surface: number, yaw: number, rays: RaycastParams): Ledge?
	local ahead = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local wall = workspace:Raycast(Vector3.new(root.Position.X, surface + 0.5, root.Position.Z), ahead * CLIMB.Reach, rays)
	if not wall or math.abs(wall.Normal.Y) > 0.6 then
		return nil
	end
	local function down(far: number): RaycastResult?
		local hit = workspace:Raycast(wall.Position + ahead * far + Vector3.new(0, CLIMB.High, 0), Vector3.new(0, -CLIMB.High - 1, 0), rays)
		return if hit and hit.Normal.Y >= 0.6 and hit.Distance >= 4 then hit else nil
	end
	local top = down(1.4)
	if not top then
		return nil
	end
	-- a rock leans back: the edge is where the ground on top begins
	local lip = top.Position
	for _, far in CLIMB.Feel do
		local hit = down(far)
		if hit and math.abs(hit.Position.Y - top.Position.Y) < 0.5 then
			lip = hit.Position - ahead * CLIMB.Feel[1]
			break
		end
	end
	local block = workspace:Raycast(lip + Vector3.new(0, 2.2, 0) - ahead * 0.3, ahead * (CLIMB.Room + 1.2), rays)
	local room = if block then math.max(0.5, block.Distance - 1.2) else CLIMB.Room
	local ground = workspace:Raycast(lip + ahead * math.min(room, 2.3) + Vector3.new(0, 2.5, 0), Vector3.new(0, -4, 0), rays)
	local on = top.Instance
	return { lip = lip, over = if on and on:IsA("BasePart") then on else nil, room = room, ground = if ground then ground.Position.Y else lip.Y }
end

function Edge.climb(root: BasePart, human: Humanoid, l: Ledge, move: { yaw: number, pitch: number }, go: number)
	Edge.clear()
	local stand = human.HipHeight + root.Size.Y / 2 + l.ground - l.lip.Y
	haul = {
		c = WaterEdge.climb(root.Position, l.lip, move.yaw, stand, move.pitch), over = l.over, from = l.over and l.over.CFrame:Inverse(), moved = CFrame.identity,
		room = l.room, ahead = Vector3.new(-math.sin(move.yaw), 0, -math.cos(move.yaw)), run = go,
	}
end

-- go: 0..1, how much the player wants to go on forward. The climb is worked out where the edge stood at its start; what the deck has done since is laid over it.
function Edge.step(dt: number, go: number): any
	local h = haul
	if not h then
		return nil
	end
	h.run += (go - h.run) * (1 - math.exp(-8 * dt))
	local s = WaterEdge.step(h.c, dt, h.run)
	local far = (s.root.Position - h.c.lip):Dot(h.ahead) - h.room
	if far > 0 then -- something stands behind the edge
		s.root += h.ahead * -far
		s.speed = 0
	end
	if h.over and h.from and h.over.Parent then
		h.moved = h.over.CFrame * h.from
	end
	local m = h.moved
	s.root, s.handR, s.handL, s.footR = m * s.root, m * s.handR, m * s.handL, m * s.footR
	s.way, s.lean = m:VectorToWorldSpace(h.ahead), math.asin(math.clamp(s.root.UpVector:Dot(h.ahead), -1, 1))
	shape = s
	return s
end

---------------------------------------------------------------------- lying that is left, and lying that begins

-- The root stands upright from one frame to the next; what the eye sees gets up after it.
function Edge.settle(pitch: number, roll: number)
	Edge.clear()
	if pitch > 0.12 then
		rest = { pitch = pitch, roll = roll, t = 0 }
	end
end

-- In the air towards deep water at a run: far = studs the body still falls, down and over = studs/s. Without them the lying goes again.
function Edge.air(dt: number, far: number?, down: number, over: number)
	local want = 0
	if far then
		local g = workspace.Gravity
		local w, pitch = WaterEdge.flat((-down + math.sqrt(math.max(0, down * down + 2 * g * math.max(far, 0)))) / g, down, over)
		want = if w > 0.01 then pitch else 0
	end
	lie += (want - lie) * (1 - math.exp(-16 * dt))
	if lie < 0.01 then
		lie = 0
	end
end

function Edge.lying(): number
	return lie
end

function Edge.dive(v: Vector3)
	dive = { t = 0, v = v }
end

function Edge.diving(): boolean
	return dive ~= nil
end

-- Through the water in one line: the fall turns into a rise, the way over it is only slowly lost. -> velocity, how far it lies, is it over?
function Edge.sink(dt: number, below: number): (Vector3, number, boolean)
	local d = dive :: { t: number, v: Vector3 }
	d.t += dt
	local k, y = math.exp(-FLAT.Drag * dt), d.v.Y
	y += (FLAT.Rise - y) * (1 - math.exp(-FLAT.Turn * dt))
	d.v = Vector3.new(d.v.X * k, y, d.v.Z * k)
	lie += (math.pi / 2 - math.atan2(y, math.sqrt(d.v.X * d.v.X + d.v.Z * d.v.Z)) - lie) * (1 - math.exp(-16 * dt))
	local v, lying, over = d.v, lie, d.t > FLAT.Seconds or below < 0.7 and y > 0
	if over then
		dive, lie = nil, 0
	end
	return v, lying, over
end

---------------------------------------------------------------------- what is seen

-- nil: nothing of this is going on. SwimPose eases it in and out.
function Edge.pose(): any
	return if haul and shape then shape.pose elseif lie > 0.05 or dive then WaterEdge.FLAT else nil
end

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

-- Once a frame, after every joint of your own body has its pose. wet: the root itself lies as the body does.
function Edge.plant(dt: number, root: BasePart, joints: { [string]: any }, loco: any, wet: boolean)
	local tilt: CFrame? = nil
	local r = rest
	if r then
		r.t += dt
		local left = WaterEdge.stand(r.t)
		if left <= 0 then
			rest = nil
		else
			tilt = CFrame.Angles(-r.pitch * left, 0, 0) * CFrame.Angles(0, r.roll * left, 0)
		end
	elseif not wet and lie > 0 then
		tilt = CFrame.Angles(-lie, 0, 0)
	end
	if not joints.R then
		return
	end
	if tilt then -- about the middle of the body, as the root lay in the water
		local c0 = ends(joints.R)
		joints.R.Transform = c0:Inverse() * tilt * c0 * joints.R.Transform
	end
	local s, h = shape, haul
	if not s or not h then
		return
	end
	if s.speed > 0 and not stepping then
		stepping = true
		if loco then
			loco.phase = math.pi -- the stride goes on with the foot that comes over the edge next
		end
	end
	local ik = hands()
	if not ik or not joints.W then
		return
	end
	local hips = after(root.CFrame, joints.R)
	if s.hands > 0.01 then
		local chest = after(hips, joints.W)
		for _, right in { true, false } do
			local up, low = joints[if right then "RS" else "LS"], joints[if right then "RE" else "LE"]
			local a, b
			if up and low then
				a, b = ik.armTo(root.Parent, right, if right then s.handR else s.handL, chest)
			end
			if a and b then
				up.Transform, low.Transform = up.Transform:Lerp(a, s.hands), low.Transform:Lerp(b, s.hands)
			end
		end
	end
	if s.foot > 0.01 and joints.RH and joints.RK then
		local a, b = ik.legTo(root.Parent, true, s.footR, hips, 0.15)
		if a and b then
			joints.RH.Transform, joints.RK.Transform = joints.RH.Transform:Lerp(a, s.foot), joints.RK.Transform:Lerp(b, s.foot)
		end
	end
end

return Edge
