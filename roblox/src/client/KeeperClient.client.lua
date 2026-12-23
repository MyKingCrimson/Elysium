--!strict
-- Purpose: moves every FieldKeeper this player can see: the creature's pieces and the sleeper under it. Looks only.
-- Dependencies: KeeperMotion (the motion), KeeperRig (the bones), CharacterLayers (holds the sleeper), QualityService, WorldTime (day or night), ElysiumTheme, AnimConfig (sounds),
--   the tag KeeperBody on the creature's model inside the sleeper's rig (CreatureVisuals.attach: skinned meshes in up to three details), the rig's attribute KeeperState, CombatRemote "Swing", "SwingCancel", "Hit", "React".
-- Public: none.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local MOTION = require(ReplicatedStorage:WaitForChild("KeeperMotion")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local WorldTime = require(ReplicatedStorage:WaitForChild("WorldTime")) :: any
local THEME = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local SOUNDS = (require(ReplicatedStorage:WaitForChild("AnimConfig")) :: any).Sounds

local CFG = {
	Tag = "KeeperBody",
	Day = { 6, 18 }, -- game hours with the sun up
	Far = 140, -- studs from the camera; beyond it nothing moves
	Near = 60, -- closer than this it moves every frame, further away at FarHz
	FarHz = 20,
	-- per quality level: updates a second close by (the motion itself, and so every warning, stays)
	NearHz = { [0] = 30, [1] = 45, [2] = 240, [3] = 240 },
	-- the lighter meshes come this much nearer on the lower quality levels; and a body changes back only when it is this much closer again
	Detail = { [0] = 0.5, [1] = 0.75, [2] = 1, [3] = 1 }, Keep = 0.9,
	Behind = 25, -- studs: a body out of view still moves when it is this close
	LookFrom = 80, -- its eye follows the nearest player within this range
	Walk = 3, -- studs a second from which the sleeper's legs are its own
	-- while it backs away into the dark: a light behind it that catches the edge of the shell (not on Lowest)
	Rim = { At = Vector3.new(0.6, 6.6, 5), Color = THEME.Color.Tide, Brightness = 6, Range = 9.5, From = 0.05 },
	Unseen = 0.25, -- seconds without CombatClient posing the sleeper before this script does it
}

type Swing = { id: string, t0: number, rate: number, sounded: boolean, stopFrame: number, stopUntil: number }
type Look = { inst: BasePart | SurfaceAppearance, color: Color3 }
-- One set of the creature's meshes: Near, Mid or Far. Only one shows, and only its bones move.
type Set = { bones: { [string]: { Bone } }, pieces: { BasePart }, eyes: { BasePart } }
type Body = {
	model: Model, rig: Model, root: BasePart, chest: BasePart, rest: CFrame, state: any,
	sets: { [string]: Set }, detail: string, joints: { [string]: Motor6D },
	puppet: any, legs: number, waited: number, swing: Swing?, hurt: boolean, lit: boolean?, shown: { number },
	tints: { Look }, sound: Sound?, rim: PointLight?, links: { RBXScriptConnection },
}

local bodies: { [Model]: Body } = {}
local byRig: { [Model]: Body } = {}

---------------------------------------------------------------------------
-- Finding a body and its meshes. They may stream in later, or go.
---------------------------------------------------------------------------
local DETAILS = { "Near", "Mid", "Far" }

local function setOf(body: Body, mesh: Instance?): Set
	local detail = mesh and mesh:GetAttribute("Detail")
	return body.sets[if type(detail) == "string" and body.sets[detail] then detail else "Near"]
end

local function isEye(mesh: Instance): boolean
	return string.find(mesh.Name, "Eye", 1, true) ~= nil
end

-- What shows now has the transparency of the moment, the other sets are hidden.
local function reveal(body: Body)
	for detail, set in body.sets do
		local here = detail == body.detail
		for _, part in set.pieces do part.Transparency = if here then body.shown[2] else 1 end
		for _, part in set.eyes do part.Transparency = if here then body.shown[3] else 1 end
	end
end

local function take(body: Body, inst: Instance)
	if inst:IsA("Bone") then
		if RIG.Parts[inst.Name] then
			local bones = setOf(body, inst:FindFirstAncestorWhichIsA("BasePart")).bones
			bones[inst.Name] = bones[inst.Name] or {}
			table.insert(bones[inst.Name], inst)
		end
	elseif inst:IsA("BasePart") then
		local set = setOf(body, inst)
		table.insert(if isEye(inst) then set.eyes else set.pieces, inst)
		if not isEye(inst) then table.insert(body.tints, { inst = inst, color = inst.Color }) end
		inst.Transparency = if set == body.sets[body.detail] then body.shown[if isEye(inst) then 3 else 2] else 1
	elseif inst:IsA("SurfaceAppearance") and inst.Parent and not isEye(inst.Parent) then
		table.insert(body.tints, { inst = inst, color = inst.Color })
	end
end

local function lose(body: Body, inst: Instance)
	if not (inst:IsA("Bone") or inst:IsA("BasePart") or inst:IsA("SurfaceAppearance")) then return end
	for _, set in body.sets do
		for _, list in { set.pieces :: { any }, set.eyes :: { any }, set.bones[inst.Name] or {} :: { any } } do
			local at = table.find(list, inst)
			if at then table.remove(list, at) end
		end
	end
	for i = #body.tints, 1, -1 do
		if body.tints[i].inst == inst then table.remove(body.tints, i) end
	end
end

-- The mesh set for this distance; one that has not arrived is passed over for the next finer, or any that has.
local function choose(body: Body, dist: number)
	local scale = CFG.Detail[QualityService.GetLevel()] or 1
	local model = body.model
	local from = { 0, (model:GetAttribute("MidFrom") or math.huge) :: number, (model:GetAttribute("FarFrom") or math.huge) :: number }
	local wanted = 1
	for i = 2, 3 do
		local keep = if i <= (table.find(DETAILS, body.detail) or 1) then CFG.Keep else 1
		if dist > from[i] * scale * keep then wanted = i end
	end
	while wanted > 1 and #body.sets[DETAILS[wanted]].pieces == 0 do wanted -= 1 end
	while wanted < 3 and #body.sets[DETAILS[wanted]].pieces == 0 do wanted += 1 end
	if body.detail ~= DETAILS[wanted] then
		body.detail = DETAILS[wanted]
		reveal(body)
	end
end

local function drop(model: Model)
	local body = bodies[model]
	if not body then return end
	bodies[model] = nil
	if byRig[body.rig] == body then byRig[body.rig] = nil end
	for _, link in body.links do link:Disconnect() end
	local layer = LAYERS.peek(body.rig)
	if layer and layer.puppet == body.puppet then layer.puppet = nil end
	if body.sound then body.sound:Destroy() end
	if body.rim and body.rim.Parent then body.rim.Parent:Destroy() end
end

local function add(model: Instance)
	if not model:IsA("Model") or bodies[model] then return end
	local rig = model:FindFirstAncestorOfClass("Model")
	if not rig then return end
	local root = rig:WaitForChild("HumanoidRootPart", 20) :: BasePart?
	local chest = rig:WaitForChild("UpperTorso", 20) :: BasePart?
	local hips = rig:WaitForChild("LowerTorso", 20)
	local rootJoint = hips and hips:WaitForChild("Root", 20)
	local waist = chest and chest:WaitForChild("Waist", 20)
	if not (root and chest and rootJoint and waist and rootJoint:IsA("Motor6D") and waist:IsA("Motor6D")) then return end
	if bodies[model] or not model:IsDescendantOf(workspace) then return end
	local body: Body = {
		model = model, rig = rig, root = root, chest = chest,
		rest = (rootJoint.C0 * rootJoint.C1:Inverse() * waist.C0 * waist.C1:Inverse()):Inverse(),
		state = MOTION.new(RIG.Parts), sets = {}, detail = "Near", joints = {},
		puppet = { angles = {}, drop = 0, legs = 1, seen = 0 }, legs = 1, waited = 0, swing = nil, hurt = false, shown = { 0, 0, 0 },
		tints = {}, sound = nil, rim = nil, links = {},
	}
	for _, detail in DETAILS do body.sets[detail] = { bones = {}, pieces = {}, eyes = {} } end
	for key, j in ANIM.Joints do
		local part = rig:FindFirstChild(j[1])
		local joint = part and part:FindFirstChild(j[2])
		if joint and joint:IsA("Motor6D") then body.joints[key] = joint end
	end
	for _, inst in model:GetDescendants() do take(body, inst) end
	table.insert(body.links, model.DescendantAdded:Connect(function(inst) take(body, inst) end))
	table.insert(body.links, model.DescendantRemoving:Connect(function(inst) lose(body, inst) end))
	bodies[model] = body
	byRig[rig] = body
	LAYERS.get(rig).puppet = body.puppet
end

---------------------------------------------------------------------------
-- One body, one update
---------------------------------------------------------------------------
-- A lone eye hangs in the dark at the end; in the light it goes with the body.
local function daylight(): boolean
	local hour = WorldTime.clock() % 24
	return hour > CFG.Day[1] and hour < CFG.Day[2]
end

local function nearestHead(from: Vector3): Vector3?
	local best: Vector3? = nil
	local least = CFG.LookFrom
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local dist = (head.Position - from).Magnitude
			if dist < least then best, least = head.Position, dist end
		end
	end
	return best
end

local function whoosh(body: Body)
	local def = SOUNDS.SwingHeavy
	local sound = body.sound
	if not sound then
		sound = Instance.new("Sound")
		sound.SoundId, sound.Volume, sound.PlaybackSpeed = def.id, def.volume, def.speed * 0.8
		sound.RollOffMaxDistance = 90
		sound.Parent = body.root
		body.sound = sound
	end
	sound:Play()
end

-- The light sits behind the trunk and leaves with it. It exists only while the creature is dark.
local function rim(body: Body, power: number, trunk: CFrame?)
	local light = body.rim
	if power < CFG.Rim.From or QualityService.GetLevel() == 0 or not trunk then
		if light and light.Parent then light.Parent:Destroy() end
		body.rim = nil
		return
	end
	if not light then
		local at = Instance.new("Attachment")
		at.Name = "KeeperRim"
		at.Parent = body.root
		light = Instance.new("PointLight")
		light.Color, light.Range, light.Shadows = CFG.Rim.Color, CFG.Rim.Range, false
		light.Parent = at
		body.rim = light
	end
	local pivot = RIG.Parts.Trunk.pivot
	;((light :: PointLight).Parent :: Attachment).CFrame = CFrame.new(pivot) * trunk * CFrame.new(CFG.Rim.At - pivot);
	(light :: PointLight).Brightness = CFG.Rim.Brightness * power
end

-- Only while it lets go: the meshes turn dark, then go; the eye goes last.
local function show(body: Body, dark: number, fade: number, eyeFade: number, trunk: CFrame?)
	local was = body.shown
	if was[1] ~= dark then
		for _, look in body.tints do (look.inst :: any).Color = look.color:Lerp(Color3.new(), dark) end
	end
	local changed = was[2] ~= fade or was[3] ~= eyeFade
	was[1], was[2], was[3] = dark, fade, eyeFade
	if changed then reveal(body) end
	local power = dark * (1 - fade)
	if power > 0 or body.rim then rim(body, power, trunk) end
end

local function update(body: Body, dt: number, now: number)
	local rig, root = body.rig, body.root
	local mode = rig:GetAttribute("KeeperState")
	local move: string?, frame = nil, 0
	local swing = body.swing
	if swing then
		frame = if now < swing.stopUntil then swing.stopFrame else (now - swing.t0) * 60 * swing.rate
		local def = MOTION.Moves[swing.id]
		if frame >= def.frames then
			body.swing = nil
		else
			move = swing.id
			if not swing.sounded and frame >= def.hit[1] - 4 then
				swing.sounded = true
				whoosh(body)
			end
		end
	end
	if mode ~= "letting_go" then body.lit = nil elseif body.lit == nil then body.lit = daylight() end
	local head = nearestHead(root.Position)
	local pose, s = MOTION.update(body.state, dt, {
		mode = if type(mode) == "string" then mode else "still",
		look = if head then root.CFrame:PointToObjectSpace(head) else nil,
		move = move, frame = frame, hurt = body.hurt, lit = body.lit,
		torso = root.CFrame:Inverse() * body.chest.CFrame * body.rest,
	})
	body.hurt = false
	-- every bone rests with the axes of the sleeper's root, so the pose is its Transform as it is
	for name, list in body.sets[body.detail].bones do
		local cf = pose[name]
		if cf then
			for _, bone in list do bone.Transform = cf end
		end
	end

	-- the sleeper: its legs are its own while it is walked about
	local v = root.AssemblyLinearVelocity
	local walking = mode == "fighting" and math.clamp(math.sqrt(v.X * v.X + v.Z * v.Z) / CFG.Walk, 0, 1) or 0
	body.legs += (1 - walking - body.legs) * (1 - math.exp(-10 * dt))
	local puppet = body.puppet
	puppet.angles, puppet.drop, puppet.legs = s, s.drop, body.legs
	if now - puppet.seen > CFG.Unseen then
		for key, joint in body.joints do joint.Transform = LAYERS.hold(puppet, key, joint, CFrame.identity) end
	end
	show(body, s.dark, s.fade, s.eyeFade, pose.Trunk)
end

local function step(dt: number)
	if next(bodies) == nil then return end
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye, now = camera.CFrame, os.clock()
	local nearHz = CFG.NearHz[QualityService.GetLevel()] or 240
	for _, body in bodies do
		body.waited += dt
		local at = body.root.Position
		local dist = (at - eye.Position).Magnitude
		if dist > CFG.Far or (dist > CFG.Behind and (at - eye.Position):Dot(eye.LookVector) < -8) then continue end
		-- a little early rather than a frame late
		if body.waited < 1 / (if dist < CFG.Near then nearHz else CFG.FarHz) - 0.004 then continue end
		local passed = body.waited
		body.waited = 0
		choose(body, dist)
		update(body, passed, now)
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
local handlers: { [string]: (...any) -> () } = {
	Swing = function(char: Model, _weapon, _kind, _index, _windup, _recovery, info)
		local body = byRig[char]
		if body and info and info.creature and MOTION.Moves[info.creature] then
			body.swing = { id = info.creature, t0 = os.clock(), rate = info.rate or 1, sounded = false, stopFrame = 0, stopUntil = 0 }
		end
	end,
	SwingCancel = function(char: Model)
		if byRig[char] then byRig[char].swing = nil end
	end,
	-- a blow lands: the struck body flinches, the striking arm stops for a few frames, as on the server
	Hit = function(char: Model, by: Model, _region, _kind, _finisher, info)
		if byRig[char] then byRig[char].hurt = true end
		local swing = by and byRig[by] and byRig[by].swing
		local stop = info and info.stop or 0
		if swing and stop > 0 then
			local now = os.clock()
			swing.stopFrame = (now - swing.t0) * 60 * swing.rate
			swing.stopUntil = now + stop / 60
			swing.t0 += stop / 60
		end
	end,
	React = function(char: Model)
		if byRig[char] then byRig[char].hurt = true end
	end,
}
local remote = ReplicatedStorage:WaitForChild("CombatRemote") :: RemoteEvent
remote.OnClientEvent:Connect(function(event: string, char: any, ...)
	local handle = handlers[event]
	if handle and char then handle(char, ...) end
end)

CollectionService:GetInstanceAddedSignal(CFG.Tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(CFG.Tag):Connect(function(model)
	drop(model :: Model)
end)
for _, model in CollectionService:GetTagged(CFG.Tag) do task.spawn(add, model) end
RunService.PreAnimation:Connect(step)
