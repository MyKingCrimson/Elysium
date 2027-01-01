--!strict
-- Purpose: what moves while somebody cooks, on every client near a fire: the ladle follows the cook's hand and goes round, the roast turns on its bar, the pot hisses; the light of every campfire flickers. Also the camera over the cook's shoulder.
-- Dependencies: CookConfig (View), CampConfig (Fire; tag "CampFlames": CampModels), QualityService, StancePoses (the arm), CookModels (tag "CookPot"; attributes Goal, Stir, Spit, Turn, Cook; parts Ladle, Scoop, Food, Bone, String, Piece).
-- Public API: watch(); stir(kitchen) (at once for who pressed; the others see it through the attribute Turn); hiss(kitchen); look(fire, seat) -> release() (the camera), pull(far).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Folder = ReplicatedStorage:WaitForChild("Progression")
local V = (require(Folder:WaitForChild("CookConfig")) :: any).View
local CAMP = require(Folder:WaitForChild("CampConfig")) :: any
local FIRE = CAMP.Fire
local QUALITY = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local POSES = require(Folder:WaitForChild("StancePoses")) :: any

type Kitchen = { m: Model, goal: Vector3, wide: number, spit: boolean, turned: number, toward: number, rest: { [BasePart]: CFrame }, at: number, conns: { RBXScriptConnection } }

local M = {}
local pots: { [Model]: Kitchen } = {}
local frame: RBXScriptConnection? = nil
local TURNS = { Food = true, Bone = true, String = true, Piece = true }

local function cook(k: Kitchen): Model?
	local id = k.m:GetAttribute("Cook")
	local p = id and Players:GetPlayerByUserId(id :: number)
	local char = p and p.Character
	return char and char:GetAttribute("Hands") == "ladle" and char or nil
end
local function ladle(k: Kitchen, char: Model?)
	local rod, scoop = k.m:FindFirstChild("Ladle") :: BasePart?, k.m:FindFirstChild("Scoop") :: BasePart?
	if not rod then return end
	local hand = char and char:FindFirstChild("RightHand") :: BasePart?
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local right, back = Vector3.xAxis, Vector3.zAxis
	if root then right, back = root.CFrame.RightVector, -root.CFrame.LookVector end
	local a = 0
	if char then a = POSES.stirred(char) else
		local t = math.clamp((os.clock() - k.at) / V.Stir, 0, 1)
		a = t * t * (3 - 2 * t) * 2 * math.pi
	end
	local low = k.goal + right * math.cos(a) * k.wide + back * math.sin(a) * k.wide - Vector3.new(0, V.Dip, 0)
	local top = hand and hand.CFrame * Vector3.new(0, -0.15, 0) or k.goal + back * 1.3 + Vector3.new(0, 0.7, 0)
	local way = top - low
	if way.Magnitude < 0.1 or way.Magnitude > V.Longest then return end -- the cook sits elsewhere or has gone
	local long = way.Magnitude + V.Past
	if not scoop then -- the carved ladle is one piece: its origin is the scoop, the stem goes up
		rod.CFrame = CFrame.lookAt(low, top) * CFrame.Angles(math.rad(-90), 0, 0) * CFrame.new(-rod.PivotOffset.Position)
		return
	end
	rod.Size = Vector3.new(long, rod.Size.Y, rod.Size.Z)
	rod.CFrame = CFrame.lookAt(low + way.Unit * long / 2, low + way.Unit * (long + 1)) * CFrame.Angles(0, math.rad(90), 0)
	scoop.CFrame = CFrame.new(low)
end
local function roast(k: Kitchen, dt: number)
	if k.turned == k.toward and next(k.rest) then return end
	k.turned = math.abs(k.toward - k.turned) < 0.01 and k.toward or k.turned + (k.toward - k.turned) * (1 - math.exp(-dt * 5))
	local bar = k.m:FindFirstChild("Bar") :: BasePart?
	if not bar then return end
	local axis = bar.CFrame
	for _, p in ipairs(k.m:GetChildren()) do
		if p:IsA("BasePart") and TURNS[p.Name] then
			if not k.rest[p] then k.rest[p] = CFrame.Angles(-k.turned, 0, 0) * axis:ToObjectSpace(p.CFrame) end
			p.CFrame = axis * CFrame.Angles(k.turned, 0, 0) * k.rest[p]
		end
	end
end
local function step(dt: number)
	local cam = workspace.CurrentCamera
	for m, k in pairs(pots) do
		if cam and (cam.CFrame.Position - k.goal).Magnitude <= V.Far then
			ladle(k, cook(k))
			if k.spit then roast(k, dt) end
		end
	end
end
function M.stir(m: Model?)
	local k = m and pots[m]
	if not k or os.clock() - k.at < V.Stir * 0.6 then return end -- the server tells the cook what the cook already saw
	k.at = os.clock()
	k.toward += math.pi
	local char = cook(k)
	if char then POSES.stir(char) end
end
function M.hiss(m: Model?)
	local food = m and m:FindFirstChild("Food")
	if not food then return end
	local s = food:FindFirstChild("Hiss") :: Sound?
	if not s then
		local new = Instance.new("Sound")
		new.Name, new.SoundId, new.Volume, new.PlaybackSpeed, new.RollOffMaxDistance, new.Parent = "Hiss", V.Hiss.id, V.Hiss.volume, V.Hiss.speed, V.Far, food
		s = new
	end
	(s :: Sound):Play()
end
local function add(x: Instance)
	local goal = x:GetAttribute("Goal")
	if not x:IsA("Model") or not x:IsDescendantOf(workspace) or typeof(goal) ~= "Vector3" or pots[x] then return end
	local k: Kitchen = { m = x, goal = goal :: Vector3, wide = x:GetAttribute("Stir") :: number? or 0.3, spit = x:GetAttribute("Spit") == true, turned = 0, toward = 0, rest = {}, at = -math.huge, conns = {} }
	pots[x] = k
	table.insert(k.conns, x:GetAttributeChangedSignal("Turn"):Connect(function() M.stir(x) end))
	table.insert(k.conns, x.ChildAdded:Connect(function(p) if k.spit and p:IsA("BasePart") and TURNS[p.Name] then k.rest[p] = CFrame.Angles(-k.turned, 0, 0) * ((x:FindFirstChild("Bar") :: BasePart).CFrame:ToObjectSpace(p.CFrame)) end end))
	frame = frame or RunService.RenderStepped:Connect(step)
end
local function remove(x: Instance)
	local k = pots[x :: Model]
	if not k then return end
	for _, c in ipairs(k.conns) do c:Disconnect() end
	pots[x :: Model] = nil
	if frame and not next(pots) then
		frame:Disconnect()
		frame = nil
	end
end
---------------------------------------------------------------------------
-- Every campfire near you lives: flames, sparks, smoke, and two slow beats on its lamp that never meet (the engine
-- runs them, no frame of ours). Far away only the lamp burns
---------------------------------------------------------------------------
type Fire = { lamp: PointLight, shown: number, beats: { Tween } }
local fires: { [BasePart]: Fire } = {}
local looking = false
local function still(f: Fire)
	for _, t in ipairs(f.beats) do t:Cancel() end
	f.beats = {}
	f.lamp.Brightness, f.lamp.Range = FIRE.power, CAMP.Light
end
-- level: of the quality, or -1 for a fire too far away
local function show(core: BasePart, f: Fire, level: number)
	if f.shown == level then return end
	f.shown = level
	for _, name in ipairs({ "Flame", "Sparks", "Smoke" }) do
		local e = core:FindFirstChild(name) :: ParticleEmitter?
		if e then
			e.Enabled = level >= (name == "Smoke" and 2 or 0)
			e.Rate = FIRE[name].rate * (name == "Smoke" and 1 or FIRE.Share[math.max(level, 0)] or 1)
		end
	end
	still(f)
	if level < 1 then return end
	local F = FIRE.Flicker
	local function beat(seconds: number, goal: { [string]: any })
		local t = TweenService:Create(f.lamp, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), goal)
		t:Play()
		table.insert(f.beats, t)
	end
	beat(F.every, { Brightness = FIRE.power * (1 - F.power) })
	beat(F.beat, { Range = CAMP.Light * (1 - F.reach) })
end
local function tend()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye, level = cam.CFrame.Position, QUALITY.GetLevel()
	for core, f in pairs(fires) do
		local far = (core.Position - eye).Magnitude
		-- a little slack, so that nobody at the edge sees it start and stop
		show(core, f, far <= FIRE.Far + (f.shown >= 0 and FIRE.Slack or 0) and level or -1)
	end
end
local function dies(core: Instance)
	local f = fires[core :: BasePart]
	if f then still(f) end
	fires[core :: BasePart] = nil
end
local function lives(core: Instance)
	local lamp = core:WaitForChild("PointLight", 5) :: PointLight?
	if not (lamp and core:IsA("BasePart") and core.Parent) or fires[core] then return end
	fires[core] = { lamp = lamp, shown = -2, beats = {} }
	tend()
	if looking then return end
	looking = true
	task.spawn(function() -- only while there is a fire anywhere
		while next(fires) do
			task.wait(FIRE.Look)
			tend()
		end
		looking = false
	end)
end
function M.watch()
	CollectionService:GetInstanceAddedSignal("CampFlames"):Connect(lives)
	CollectionService:GetInstanceRemovedSignal("CampFlames"):Connect(dies)
	QUALITY.OnChanged(tend)
	for _, x in ipairs(CollectionService:GetTagged("CampFlames")) do task.spawn(lives, x) end
	CollectionService:GetInstanceAddedSignal("CookPot"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("CookPot"):Connect(remove)
	for _, x in ipairs(CollectionService:GetTagged("CookPot")) do add(x) end
end

---------------------------------------------------------------------------
-- The camera: over the right shoulder, the pot in the middle, whoever sits across from you behind it
---------------------------------------------------------------------------
local held: { cam: Camera, kind: Enum.CameraType, fov: number, from: CFrame, to: CFrame, t: number, conn: RBXScriptConnection }? = nil
function M.release()
	local h = held
	held = nil
	if not h then return end
	h.conn:Disconnect()
	if h.cam.CameraType == Enum.CameraType.Scriptable then h.cam.CameraType, h.cam.FieldOfView = h.kind, h.fov end -- unless a menu has taken it since
end
-- fire: on the ground; seat: where the cook's root is
function M.look(fire: Vector3, seat: Vector3, skip: { Instance })
	M.release()
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType == Enum.CameraType.Scriptable then return end
	local out = (seat - fire) * Vector3.new(1, 0, 1)
	if out.Magnitude < 0.1 then return end
	local way = out.Unit
	local right = Vector3.new(way.Z, 0, -way.X) -- of somebody who looks at the fire
	local at = fire + Vector3.new(0, V.At, 0) + right * V.Beside
	local eye = fire + way * (out.Magnitude + V.Behind) + right * V.Right + Vector3.new(0, V.Up, 0)
	local rules = RaycastParams.new()
	rules.FilterType, rules.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, skip
	local hit = workspace:Raycast(at, eye - at, rules)
	if hit then eye = at + (eye - at).Unit * math.max(V.Least, (hit.Position - at).Magnitude - 0.5) end
	local h: any = { cam = cam, kind = cam.CameraType, fov = cam.FieldOfView, from = cam.CFrame, to = CFrame.lookAt(eye, at), t = 0 }
	cam.CameraType = Enum.CameraType.Scriptable
	h.conn = RunService.RenderStepped:Connect(function(dt: number)
		if cam.CameraType ~= Enum.CameraType.Scriptable then return M.release() end
		if h.t >= 1 then return end
		h.t = math.min(1, h.t + dt / V.Ease)
		local w = h.t * h.t * (3 - 2 * h.t)
		cam.CFrame, cam.FieldOfView = h.from:Lerp(h.to, w), cam.FieldOfView + (V.Fov - cam.FieldOfView) * w
	end)
	held = h
end
-- a little further back, for the moment when the bowls go round
function M.pull(far: number)
	local h = held
	if h then h.from, h.to, h.t = h.cam.CFrame, h.to * CFrame.new(0, far * 0.25, far), 0 end
end

return M
