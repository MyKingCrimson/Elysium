--!strict
-- Purpose: what the Cradle has beside her own body, on this client only: her feelers, the people asleep under them, the light that runs up the feelers, dust and pressed grass.
-- Dependencies: CradleRig, CreatureMeshes, CreatureDust, ObjectPool, QualityService, WeaponAnims (joints), CreatureSleepers (the bodies).
-- Public: new(origin, state) -> view; update(view, dt, now, { state, sleepers, dist, dark, fade, struck }); drop(view). She never moves, so all of it is anchored where she stands.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local MESHES = require(ReplicatedStorage:WaitForChild("CreatureMeshes")) :: any
local DUST = require(ReplicatedStorage:WaitForChild("CreatureDust")) :: any
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("CradleRig")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any

local CFG = {
	Pearl = Theme.Color.Ink, -- the light she draws from them
	Beads = { [0] = 0, 10, 28, 32 }, BeadsFar = 70, Bead = 1.5, Clear = 0.25, -- per quality level; studs; against the size the motion gives; how clear the brightest of them still is
	Lamp = { 2.2, 14 }, -- brightness and reach of the light in the unborn; from quality level 1 on
	Sleepers = { Hz = { [0] = 5, 8, 12, 15 }, Far = 60 }, -- times a second those who only breathe are moved, and studs from which on they are not
	Grass = { Size = 26, Every = 5, Seconds = 8 }, -- pressed down under her and the sleepers
	Floor = -20.5, Blade = 9, -- studs from the middle of her curl to the ground; the piece of a feeler from which on it lies on the ground after a blow
}
local KEYS = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }
local STRAND: { { name: string, pivot: CFrame } } = {}
for i = 1, 16 do table.insert(STRAND, { name = "Feeler" .. i, pivot = CFrame.new(RIG.Strand["Feeler" .. i]) }) end
local PAD = CFrame.new(RIG.Strand.Pad)

type Sleeper = { rig: Model, joints: { [string]: any }, age: number }
export type View = {
	folder: Folder, origin: CFrame, feelers: { any }, poses: { { [string]: CFrame } }, sleepers: { Sleeper }, looks: { any },
	beads: { Part }, lamp: PointLight, lampPart: Part, pressed: number, gone: boolean, faded: number,
}

local pool = POOL.new(function(): Instance
	local ball = Instance.new("Part")
	ball.Name, ball.Shape, ball.Material, ball.Color = "Pearl", Enum.PartType.Ball, Enum.Material.Neon, CFG.Pearl
	ball.Anchored, ball.CanCollide, ball.CanTouch, ball.CanQuery, ball.CastShadow = true, false, false, false, false
	return ball
end, CFG.Beads[3])

local CradleView = {}

local function feeler(view: View, template: Instance, seat: CFrame)
	local body = template:Clone()
	for _, piece in body:GetChildren() do
		if not piece:IsA("BasePart") then continue end
		piece.Anchored, piece.CanCollide, piece.CanTouch, piece.CanQuery = true, false, false, false
		piece.CFrame = view.origin * seat * (piece:GetAttribute("Rest") :: CFrame)
	end
	body.Parent = view.folder
	table.insert(view.feelers, MESHES.new(body, RIG.Strand))
	table.insert(view.poses, {})
end

local function sleeper(view: View, template: Model, seat: CFrame)
	local rig = template:Clone()
	local base, hum = rig:FindFirstChild("HumanoidRootPart") :: BasePart, rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	base.CFrame = view.origin * seat * CFrame.new(0, hum.HipHeight + base.Size.Y / 2, 0)
	local joints = {}
	for _, key in KEYS do
		local at = ANIM.Joints[key]
		local part = rig:FindFirstChild(at[1])
		joints[key] = part and part:FindFirstChild(at[2])
	end
	rig.Parent = view.folder
	for _, inst in rig:GetDescendants() do
		if inst:IsA("BasePart") or inst:IsA("Decal") then table.insert(view.looks, { inst = inst, clear = inst.Transparency }) end
	end
	table.insert(view.sleepers, { rig = rig, joints = joints, age = math.random() })
end

local function people(view: View, state: any)
	local bodies = ReplicatedStorage:WaitForChild("CreatureSleepers", 20)
	if not bodies then return end
	while not bodies:GetAttribute("Ready") do bodies:GetAttributeChangedSignal("Ready"):Wait() end
	local kinds = bodies:GetChildren()
	if #kinds == 0 then return end
	table.sort(kinds, function(a, b) return a.Name < b.Name end)
	for k, s in state.feelers do
		if view.gone then return end
		sleeper(view, kinds[(k * 7 + k // 4) % #kinds + 1] :: Model, s.seat)
		if k % 3 == 0 then task.wait() end -- a few in each frame
	end
end

-- origin: the middle of her curl; state: CradleMotion's.
function CradleView.new(origin: CFrame, state: any): View
	local folder = Instance.new("Folder")
	folder.Name = "CradleView"
	local lampPart = Instance.new("Part")
	lampPart.Name, lampPart.Transparency, lampPart.Size = "Lamp", 1, Vector3.one
	lampPart.Anchored, lampPart.CanCollide, lampPart.CanTouch, lampPart.CanQuery, lampPart.CastShadow = true, false, false, false, false
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Brightness, lamp.Range, lamp.Shadows = CFG.Pearl, 0, CFG.Lamp[2], false
	lamp.Parent = lampPart
	lampPart.Parent = folder
	local view: View = {
		folder = folder, origin = origin, feelers = {}, poses = {}, sleepers = {}, looks = {},
		beads = {}, lamp = lamp, lampPart = lampPart, pressed = -math.huge, gone = false, faded = 0,
	}
	folder.Parent = workspace
	local bodies = ReplicatedStorage:FindFirstChild("Creatures")
	local template = bodies and bodies:FindFirstChild("CradleFeeler")
	if template then
		for _, s in state.feelers do feeler(view, template, s.seat) end
	end
	task.spawn(people, view, state)
	return view
end

local function pose(one: Sleeper, s: any)
	for _, key in KEYS do
		local joint = one.joints[key]
		if joint then joint.Transform = if s[key] then ANIM.toJoint(joint, s[key]) else CFrame.identity end
	end
	local hips, waist = one.joints.R, one.joints.W
	if not (hips and waist and s.hips) then return end
	local frame = (if hips:IsA("Motor6D") then hips.C0 else hips.Attachment0.CFrame).Rotation
	hips.Transform = frame:Inverse() * s.hips * frame
	if s.chest.Magnitude > 0.001 then -- the chest lifts alone: what hangs on it stays
		waist.Transform *= ANIM.offset(waist, s.chest)
		for _, key in { "N", "RS", "LS" } do
			local joint = one.joints[key]
			if joint then joint.Transform = ANIM.offset(joint, -s.chest) * joint.Transform end
		end
	end
end

local function light(view: View, state: any, near: boolean, level: number)
	local n = 0
	if near then
		local most = CFG.Beads[level] or CFG.Beads[3]
		for _, bead in state.beads do
			if not bead[4] or bead[3] < 0.05 then continue end -- the others are her own skin's
			if n >= most then break end
			n += 1
			local ball = view.beads[n]
			if not ball then
				ball = pool:take() :: Part
				ball.Parent = view.folder
				view.beads[n] = ball
			end
			local size = CFG.Bead * bead[2]
			ball.Size = Vector3.new(size, size, size)
			ball.CFrame = view.origin * CFrame.new(bead[1])
			ball.Transparency = 1 - (1 - CFG.Clear) * math.min(1, bead[3]) * (1 - view.faded)
		end
	end
	for i = #view.beads, n + 1, -1 do pool:give(table.remove(view.beads) :: Part) end
	view.lamp.Brightness = if level > 0 then CFG.Lamp[1] * state.glow * (1 - view.faded) else 0
	view.lampPart.CFrame = view.origin * CFrame.new(state.glowAt)
end

type Input = { state: any, sleepers: { any }, dist: number, dark: number, fade: number, struck: number? } -- struck: the feeler that comes down on the ground in this frame

function CradleView.update(view: View, dt: number, now: number, input: Input)
	local state, level = input.state, QualityService.GetLevel()
	for k, meshes in view.feelers do
		MESHES.choose(meshes, input.dist)
		MESHES.tint(meshes, input.dark)
		MESHES.fade(meshes, input.fade)
		local s = state.feelers[k]
		if not s.fresh then continue end
		s.fresh = false
		local bones, seat = view.poses[k], s.seat
		bones.Pad = (seat * PAD):ToObjectSpace(s.pad)
		for i, one in STRAND do bones[one.name] = (seat * one.pivot):ToObjectSpace(s.at[i]) end
		MESHES.pose(meshes, bones)
	end
	local rate = 1 / (CFG.Sleepers.Hz[level] or 15)
	for k, one in view.sleepers do
		one.age += dt
		local free = state.feelers[k].free
		if free == 0 and (one.age < rate or input.dist > CFG.Sleepers.Far) and one.rig:GetAttribute("Posed") then continue end
		one.age = if free > 0 then rate else one.age % rate
		if input.sleepers[k].hips then
			pose(one, input.sleepers[k])
			one.rig:SetAttribute("Posed", true)
		end
	end
	if input.fade ~= view.faded then
		view.faded = input.fade
		for _, look in view.looks do look.inst.Transparency = look.clear + (1 - look.clear) * input.fade end
	end
	light(view, state, input.dist < CFG.BeadsFar, level)
	if now - view.pressed > CFG.Grass.Every and input.fade == 0 then
		view.pressed = now
		DUST.grass("Press", view.origin * Vector3.new(0, CFG.Floor, 0), { Size = CFG.Grass.Size, Strength = 0.8, Seconds = CFG.Grass.Seconds, Id = view.folder })
	end
	local struck = input.struck and state.feelers[input.struck]
	if struck then
		local from, to = view.origin * struck.points[CFG.Blade], view.origin * struck.points[1]
		DUST.line(from, to)
	end
end

function CradleView.drop(view: View)
	view.gone = true
	for _, ball in view.beads do pool:give(ball) end
	table.clear(view.beads)
	for _, meshes in view.feelers do MESHES.drop(meshes) end
	view.folder:Destroy()
end

return CradleView
