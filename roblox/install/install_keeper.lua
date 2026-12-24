-- Elysium: Keeper installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[KeeperInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.MotionMath', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: small tools for creatures that are moved by code: easing, soft following, turns, and a limb of two parts that reaches a point.
-- Dependencies: none.
-- Public: smooth, between, swell, pulse, chance, follow, align, limb, bend (see each).

local MotionMath = {}

export type Spring = { x: number, v: number }

-- 0 to 1 without a jerk: speed and acceleration are nothing at both ends.
function MotionMath.smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (6 * u - 15) + 10)
end

function MotionMath.between(t: number, from: number, to: number): number
	return MotionMath.smooth((t - from) / (to - from))
end

-- Up and down again: 0 at the ends, 1 in the middle part.
function MotionMath.swell(t: number, from: number, hold: number, release: number, to: number): number
	return MotionMath.between(t, from, hold) * (1 - MotionMath.between(t, release, to))
end

-- A start: up at once, down slowly. 0 before 0 and after rise + fall.
function MotionMath.pulse(t: number, rise: number, fall: number): number
	if t <= 0 or t >= rise + fall then return 0 end
	if t < rise then return MotionMath.smooth(t / rise) end
	return 1 - MotionMath.smooth((t - rise) / fall)
end

-- The same number between 0 and 1 for the same n, every time.
function MotionMath.chance(n: number): number
	return (math.sin(n * 127.1 + 3421.4) * 43758.5453) % 1
end

-- A value that follows another softly: it never starts, stops or turns round at once.
function MotionMath.follow(s: Spring, goal: number, speed: number, dt: number): number
	local off, fade = s.x - goal, math.exp(-speed * dt)
	local push = (s.v + speed * off) * dt
	s.v = (s.v - speed * push) * fade
	s.x = goal + (off + push) * fade
	return s.x
end

-- The shortest turn that brings direction a onto direction b.
function MotionMath.align(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local size = axis.Magnitude
	if size < 1e-6 then return CFrame.new() end
	return CFrame.fromAxisAngle(axis / size, math.atan2(size, a:Dot(b)))
end

-- A frame with x along `way`, and the bend in its xy plane.
local function plane(way: Vector3, bend: Vector3): CFrame
	local x = way.Unit
	local z = x:Cross(bend).Unit
	return CFrame.fromMatrix(Vector3.new(), x, z:Cross(x), z)
end

export type Limb = { upper: Vector3, lower: Vector3, l1: number, l2: number, back: CFrame }

-- What stays the same of a limb a-b-c (points, at rest), for `bend`: made once.
function MotionMath.limb(a: Vector3, b: Vector3, c: Vector3): Limb
	local upper, lower = b - a, c - b
	return { upper = upper, lower = lower, l1 = upper.Magnitude, l2 = lower.Magnitude, back = plane(c - a, upper):Inverse() }
end

-- A limb whose first joint is now at `from` and whose end must be at `to`. `held` is how its parent has turned
-- (it carries the bend along), `roll` swings the bend round the straight line from end to end. Returns how each part turns from rest.
function MotionMath.bend(limb: Limb, from: Vector3, to: Vector3, held: CFrame, roll: number): (CFrame, CFrame)
	local upper, l1, l2 = limb.upper, limb.l1, limb.l2
	local way = to - from
	local far = math.clamp(way.Magnitude, math.abs(l1 - l2) + 0.01, l1 + l2 - 0.01) -- out of reach: as far as it goes
	local unit = way.Unit
	local bend = held:VectorToWorldSpace(upper)
	if roll ~= 0 then bend = CFrame.fromAxisAngle(unit, roll) * bend end
	local now = plane(way, bend)
	local along = (l1 * l1 + far * far - l2 * l2) / (2 * far)
	local knee = now * Vector3.new(along, math.sqrt(math.max(l1 * l1 - along * along, 0)), 0)
	local carried = now * limb.back
	local first = MotionMath.align((carried * upper).Unit, knee.Unit) * carried
	local second = MotionMath.align((carried * limb.lower).Unit, (unit * far - knee).Unit) * carried
	return first, second
end

return MotionMath
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.EyeCluster', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the eyes of a mindflayer: a small cluster that finds you one after another, and whose cold lights come on in the same order as a strike builds up. Maths only.
-- Dependencies: MotionMath.
-- Public: EyeCluster.new(parts, seed?, on?) -> state; EyeCluster.groups(parts, seed?) -> one state for each piece that carries eyes (its name: state.on);
--   EyeCluster.update(state, dt, pose, look?, wind?, lit?) writes the eyes and lights into pose.
--
-- What it needs is in the parts: `eye` (which eye a joint belongs to, 1 notices first), `most` (degrees it may turn), `looks` (where the eye looks at rest);
-- `light` (whose light it is) and `rise` (how far it slides until all of it shows). The first eye is the deepest, a chain of joints from its rim down to its floor.
-- look: whom it watches, in the axes of what the eyes sit on and from where the pivots count; nil: nobody. wind: 0 to 1, how near a strike is.
-- lit: 1, or less as they go out: the last to notice first, the deepest last.
local MM = require(script.Parent:WaitForChild("MotionMath")) :: any

export type Part = { parent: string?, pivot: Vector3, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3? }

local EyeCluster = {}

local CFG = {
	Later = 0.13, -- seconds from one eye noticing you to the next
	Step = 2.5, StepMore = 0.8, -- degrees you move before an eye turns after you, and more for each later eye: they never turn all at once
	Hold = 0.16, -- seconds it looks before it turns again
	Quick = 19, Slow = 0.62, -- how fast the floor of an eye turns, and each ring above it as a share of the one below
	Wander = { 1.3, 3.1 }, WanderWide = 0.7, -- alone: seconds from one look to the next, and how far, in shares of the most
	Calm = 0.34, CalmBreath = 0.1, Breath = 5.2, -- how much of its light the first eye, or the deepest of a group, shows with nobody near; the others are dark
	Seen = 0.42, -- how much of its light an eye shows once it has found you
	Light = 9, -- how fast a light comes and goes
}

type Joint = { name: string, most: number, x: { any } }
type Eye = { n: number, joints: { Joint }, pivot: Vector3, looks: Vector3, most: number, aim: Vector3, at: number, wait: number, glow: any, light: string?, rise: Vector3 }
export type State = { on: string?, last: number, eyes: { Eye }, t: number, seed: number, seen: boolean, since: number }

-- on: only the eyes that sit on this piece.
function EyeCluster.new(parts: { [string]: Part }, seed: number?, on: string?): State
	local found: { [number]: Eye } = {}
	local function eyeOf(n: number): Eye
		local known = found[n]
		if known then return known end
		local e: Eye = { n = n, joints = {}, pivot = Vector3.new(), looks = Vector3.new(0, 0, -1), most = 0, aim = Vector3.new(0, 0, -1), at = 0, wait = 0, glow = { x = 0, v = 0 }, light = nil, rise = Vector3.new() }
		found[n] = e
		return e
	end
	for name, part in parts do
		if part.eye and part.most and part.looks then
			local e = eyeOf(part.eye)
			table.insert(e.joints, { name = name, most = part.most, x = { { x = 0, v = 0 }, { x = 0, v = 0 }, { x = 0, v = 0 } } })
			e.most += part.most
			e.looks, e.aim = part.looks.Unit, part.looks.Unit
		elseif part.light and part.rise then
			local e = eyeOf(part.light)
			e.light, e.rise = name, part.rise
		end
	end
	local state: State = { on = on, last = 0, eyes = {}, t = 0, seed = seed or 1, seen = false, since = -10 }
	for _, e in found do
		table.sort(e.joints, function(a, b) return a.name < b.name end) -- from the rim to the floor
		local first = e.joints[1] and parts[e.joints[1].name]
		if first then
			e.pivot = first.pivot
			state.last = math.max(state.last, e.n)
			if not on or first.parent == on then table.insert(state.eyes, e) end
		end
	end
	table.sort(state.eyes, function(a, b) return a.n < b.n end)
	return state
end

function EyeCluster.groups(parts: { [string]: Part }, seed: number?): { State }
	local on: { string }, list: { State } = {}, {}
	for name, part in parts do
		local up = part.parent and parts[part.parent]
		if part.eye and part.parent and up and not up.eye and not table.find(on, part.parent) then table.insert(on, part.parent) end
	end
	table.sort(on)
	for _, name in on do table.insert(list, EyeCluster.new(parts, seed, name)) end
	return list
end

-- Where an eye with nobody to look at turns next.
local function somewhere(state: State, e: Eye): Vector3
	local n = state.seed * 7 + e.n * 13 + math.floor(state.t * 10)
	local side = e.looks:Cross(Vector3.new(0, 1, 0)).Unit
	local around = CFrame.fromAxisAngle(e.looks, 2 * math.pi * MM.chance(n)) * side
	return CFrame.fromAxisAngle(around, math.rad(e.most * CFG.WanderWide * MM.chance(n + 0.5))) * e.looks
end

function EyeCluster.update(state: State, dt: number, pose: { [string]: CFrame }, look: Vector3?, wind: number?, lit: number?)
	state.t += dt
	local t, count = state.t, state.last
	local sees = look ~= nil
	if sees ~= state.seen then state.seen, state.since = sees, t end
	for _, e in state.eyes do
		local i = e.n
		-- it has found you, or lost you, a moment after the eye before it
		local found = sees == (t - state.since >= CFG.Later * (i - 1))
		if found and look then
			local way = (look - e.pivot).Unit
			local off = math.deg(math.acos(math.clamp(way:Dot(e.aim), -1, 1)))
			if off > CFG.Step + CFG.StepMore * (i - 1) and t - e.at > CFG.Hold then e.aim, e.at, e.wait = way, t, 0 end
		elseif t - e.at > e.wait then
			e.aim, e.at = somewhere(state, e), t
			e.wait = CFG.Wander[1] + (CFG.Wander[2] - CFG.Wander[1]) * MM.chance(state.seed + e.n + t)
		end
		local axis = e.looks:Cross(e.aim)
		local size = axis.Magnitude
		local turn = if size > 1e-5 then axis / size * math.min(math.deg(math.atan2(size, e.looks:Dot(e.aim))) / e.most, 1) else Vector3.new()
		-- the floor of the eye turns first, ring after ring follows
		local quick = CFG.Quick
		for k = #e.joints, 1, -1 do
			local j = e.joints[k]
			local now = Vector3.new(MM.follow(j.x[1], turn.X, quick, dt), MM.follow(j.x[2], turn.Y, quick, dt), MM.follow(j.x[3], turn.Z, quick, dt))
			local far = now.Magnitude
			pose[j.name] = if far > 1e-5 then CFrame.fromAxisAngle(now / far, math.rad(j.most * far)) else CFrame.new()
			quick *= CFG.Slow
		end
		if e.light then
			local calm = if i == 1 or #e.joints > 1 then CFG.Calm + CFG.CalmBreath * math.sin(t * 2 * math.pi / CFG.Breath) else 0
			local glow = if found then CFG.Seen else calm
			glow += (1 - glow) * MM.smooth(((wind or 0) * (count + 1) - (i - 1)) / 2)
			glow *= math.clamp((lit or 1) * count - (i - 1), 0, 1)
			pose[e.light] = CFrame.new(e.rise * MM.follow(e.glow, glow, CFG.Light, dt))
		end
	end
end

return EyeCluster
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.CreatureMeshes', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the skinned meshes of one creature on this client: which of its shapes and details show, their bones, tint and fade. They may stream in later, or go.
-- Dependencies: QualityService, CreatureEyeLights. Meshes as roblox/install/install_creatures.lua files them (attributes Detail, Shape, Rest; the model's MidFrom, FarFrom).
-- Public: new(model, known, glow?) -> view; choose(view, dist); pose(view, pose); place(view, root, origin); shape(view, { [shape]: true }?); tint(view, dark); fade(view, fade); drop(view).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local LIGHTS = require(ReplicatedStorage:WaitForChild("CreatureEyeLights")) :: any

local CFG = {
	-- the lighter meshes come this much nearer on the lower quality levels; and a body changes back only when it is this much closer again
	Detail = { [0] = 0.5, [1] = 0.75, [2] = 1, [3] = 1 }, Keep = 0.9,
	Glow = 3, -- EmissiveStrength of the points of light in its eyes; the engine shows nothing of it in this place, so CreatureEyeLights draws them
}
local NONE = {}
local DETAILS = { "Near", "Mid", "Far" }

type Look = { inst: BasePart | SurfaceAppearance, color: Color3, glow: number? } -- glow: its lights, drawn in its emissive mask
export type Set = { bones: { [string]: { Bone } }, pieces: { BasePart } }
export type Shape = { sets: { [string]: Set }, detail: string }
export type View = {
	model: Model, known: { [string]: any }, shapes: { [string]: Shape }, on: { [string]: boolean }?,
	glow: number, lights: any, tints: { Look }, dark: number, faded: number, links: { RBXScriptConnection },
}

local CreatureMeshes = {}

local function shapeOf(view: View, mesh: Instance?): (Shape, string)
	local name = (mesh and mesh:GetAttribute("Shape") or "") :: string
	local shape = view.shapes[name]
	if not shape then
		shape = { sets = {}, detail = "Near" }
		for _, detail in DETAILS do shape.sets[detail] = { bones = {}, pieces = {} } end
		view.shapes[name] = shape
	end
	return shape, name
end

local function setOf(view: View, mesh: Instance?): Set
	local shape = shapeOf(view, mesh)
	local detail = mesh and mesh:GetAttribute("Detail")
	return shape.sets[if type(detail) == "string" and shape.sets[detail] then detail else "Near"]
end

local function shows(view: View, name: string): boolean
	local on = view.on
	return on == nil or name == "" or on[name] == true
end

-- What shows now has the transparency of the moment, everything else is hidden.
local function reveal(view: View, name: string)
	local shape = view.shapes[name]
	for detail, set in shape.sets do
		local seen = if detail == shape.detail and shows(view, name) then view.faded else 1
		for _, part in set.pieces do part.Transparency = seen end
	end
end

local function take(view: View, inst: Instance)
	if inst:IsA("Bone") then
		if view.known[inst.Name] then
			local bones = setOf(view, inst:FindFirstAncestorWhichIsA("BasePart")).bones
			bones[inst.Name] = bones[inst.Name] or {}
			table.insert(bones[inst.Name], inst)
		end
	elseif inst:IsA("BasePart") then
		local shape, name = shapeOf(view, inst)
		local set = setOf(view, inst)
		table.insert(set.pieces, inst)
		table.insert(view.tints, { inst = inst, color = inst.Color })
		inst.Transparency = if set == shape.sets[shape.detail] and shows(view, name) then view.faded else 1
	elseif inst:IsA("SurfaceAppearance") then
		local glow = if inst.EmissiveMaskContent ~= Content.none then view.glow else nil
		if glow then inst.EmissiveStrength = glow * (1 - view.dark) end
		table.insert(view.tints, { inst = inst, color = inst.Color, glow = glow })
	end
end

local function lose(view: View, inst: Instance)
	if not (inst:IsA("Bone") or inst:IsA("BasePart") or inst:IsA("SurfaceAppearance")) then return end
	for _, shape in view.shapes do
		for _, set in shape.sets do
			for _, list in { set.pieces :: { any }, set.bones[inst.Name] or {} :: { any } } do
				local at = table.find(list, inst)
				if at then table.remove(list, at) end
			end
		end
	end
	for i = #view.tints, 1, -1 do
		if view.tints[i].inst == inst then table.remove(view.tints, i) end
	end
end

-- known: the names of the bones that will be moved. glow: how strongly its lights shine.
function CreatureMeshes.new(model: Model, known: { [string]: any }, glow: number?): View
	local view: View = { model = model, known = known, shapes = {}, on = nil, glow = glow or CFG.Glow, lights = LIGHTS.new(known), tints = {}, dark = 0, faded = 0, links = {} }
	for _, inst in model:GetDescendants() do take(view, inst) end
	table.insert(view.links, model.DescendantAdded:Connect(function(inst) take(view, inst) end))
	table.insert(view.links, model.DescendantRemoving:Connect(function(inst) lose(view, inst) end))
	return view
end

-- The meshes for this distance; a set that has not arrived is passed over for the next finer, or any that has.
function CreatureMeshes.choose(view: View, dist: number)
	local scale = CFG.Detail[QualityService.GetLevel()] or 1
	local model = view.model
	local from = { 0, (model:GetAttribute("MidFrom") or math.huge) :: number, (model:GetAttribute("FarFrom") or math.huge) :: number }
	for name, shape in view.shapes do
		local wanted = 1
		for i = 2, 3 do
			local keep = if i <= (table.find(DETAILS, shape.detail) or 1) then CFG.Keep else 1
			if dist > from[i] * scale * keep then wanted = i end
		end
		-- a set is whole once it has as many meshes as the fullest one: never a body without its head
		local all = 0
		for _, set in shape.sets do all = math.max(all, #set.pieces) end
		while wanted > 1 and #shape.sets[DETAILS[wanted]].pieces < all do wanted -= 1 end
		while wanted < 3 and #shape.sets[DETAILS[wanted]].pieces < all do wanted += 1 end
		if shape.detail ~= DETAILS[wanted] then
			shape.detail = DETAILS[wanted]
			reveal(view, name)
		end
	end
end

-- Every bone rests with the axes of the creature, so the pose is its Transform as it is. Only the meshes that show are moved.
function CreatureMeshes.pose(view: View, pose: { [string]: CFrame })
	local eyes: { [string]: { Bone } } = NONE
	for name, shape in view.shapes do
		if not shows(view, name) then continue end
		local bones = shape.sets[shape.detail].bones
		for bone, list in bones do
			local cf = pose[bone]
			if cf then
				for _, one in list do one.Transform = cf end
			end
		end
		if bones.Light1 then eyes = bones end
	end
	if view.lights then LIGHTS.draw(view.lights, eyes, pose, math.max(view.dark, view.faded)) end
end

-- Puts the meshes where this client sees the creature: `origin` is the point its model was made about. The server's own place of the root stays as it is.
function CreatureMeshes.place(view: View, root: BasePart, origin: CFrame)
	local off = root.CFrame:Inverse() * origin
	for name, shape in view.shapes do
		if not shows(view, name) then continue end
		for _, piece in shape.sets[shape.detail].pieces do
			local weld, rest = piece:FindFirstChild("ToRoot"), piece:GetAttribute("Rest")
			if weld and weld:IsA("Weld") and typeof(rest) == "CFrame" then weld.C0 = off * rest end
		end
	end
end

-- Which shapes show (nil: all of them).
function CreatureMeshes.shape(view: View, on: { [string]: boolean }?)
	if view.on == on then return end
	view.on = on
	for name in view.shapes do reveal(view, name) end
end

function CreatureMeshes.tint(view: View, dark: number)
	if view.dark == dark then return end
	view.dark = dark
	for _, look in view.tints do
		local inst = look.inst :: any
		inst.Color = look.color:Lerp(Color3.new(), dark)
		if look.glow then inst.EmissiveStrength = look.glow * (1 - dark) end
	end
end

function CreatureMeshes.fade(view: View, faded: number)
	if view.faded == faded then return end
	view.faded = faded
	for name in view.shapes do reveal(view, name) end
end

function CreatureMeshes.drop(view: View)
	for _, link in view.links do link:Disconnect() end
	table.clear(view.links)
	if view.lights then LIGHTS.drop(view.lights) end
end

return CreatureMeshes
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KeeperMotion', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: how the FieldKeeper moves: feeding, listening, speaking through its sleeper, attacking, letting go. Maths only.
-- Dependencies: EyeCluster.
-- Public: KeeperMotion.new(parts) -> state; KeeperMotion.update(state, dt, input) -> pose, sleeper; KeeperMotion.reach(state, move, frame); KeeperMotion.Moves, ReleaseSeconds.
--
-- parts: name -> { parent, pivot, centre, along?, hinge? and what EyeCluster needs }, in studs from the sleeper's HumanoidRootPart, at rest (= feeding).
-- pose: name -> CFrame about the pivot, axes as at rest: exactly a Bone's or a Motor6D's Transform. sleeper: R15 joint -> degrees, drop (studs), and for
-- the creature: dark (0 to Dark, tint toward black), fade (transparency), swallow (0 to 1 while a mouthful goes down, else nil).
-- A piece that is missing is skipped, so a lighter model still moves.

local EYES = require(script.Parent:WaitForChild("EyeCluster")) :: any

export type Part = { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, light: number?, open: number? }
export type Input = {
	mode: string, -- "still" | "speaking" | "fighting" | "letting_go"
	look: Vector3?, -- the nearest player's head, from the sleeper's root in its own axes
	move: string?, -- a name in Moves, while an attack plays
	flare: number?, -- 0 to 1: how far the plates open for an attack somebody else plays (KeeperCrawl)
	wind: number?, -- 0 to 1: and how far that one has built up; the eyes light up with it
	frame: number?, -- its frame, 60 a second
	hurt: boolean?, -- true on the frame a blow lands on it
	torso: CFrame?, -- how the sleeper's upper body has moved from rest; the creature goes with it
}

local KeeperMotion = {}

local CFG = {
	Breath = 4.6, -- seconds a breath
	BreathLag = 1.1, -- the creature breathes this long after its sleeper
	Notice = 26, -- studs: closer than this it listens to you
	Blend = 5, -- how fast one state gives way to the next
	Meal = 12, -- seconds from one swallow to the next; between them one small thing moves
	SwallowAt = 4, -- it starts this far into the round
	SwallowStep = 0.5, -- seconds from one row of plates to the next, head to tail
	SwallowWide = 0.95, -- seconds before and after its middle that a row feels the mouthful: neighbours move together
	SwallowOpen = 2, -- degrees a row of plates opens as the skin under it swells; little, so it is not taken for a warning
	-- how far plates may open, as roblox/models/creatures/test_plates.py proves that none cuts another: never quite flat, ...
	Shut = 1, Open = 3.5, -- ...and never so far that you see under it (degrees; tools/keeper/gaps.py)
	OpenMiddle = 1.5, -- ...and the middle one of three, which lies on top of its two neighbours, hardly at all
	Wave = 24, -- how fast a piece of the listening arm follows the piece before it
	Down = 26, Side = 22, -- how fast a row of plates follows the row before it, and a side plate the middle of its row
	Dark = 0.86, -- how far its colours go toward black as it leaves: never flat black, the shell keeps its shape
	SwallowSwell = 0.9, -- studs the bones under the bare skin at the throat push out (the skin comes about half as far)...
	SwallowSide = 0.8, -- ...and beside and behind, with the plates riding on it; far less down the trunk
	Flinch = 0.45, -- seconds a blow shakes it: plates clap shut, it ducks; the sleeper does not feel it
	Cut = 13, -- how fast the pose left behind by an attack that begins, ends or is cut short dies away
	Talk = 3.2, -- seconds of speech, then...
	Listen = 3.4, -- ...it waits for the answer
	SpareLift = 11, -- degrees the idle legs stand off the sleeper's shoulders
	LegsBelow = 4, -- pairs of legs above this one hold the sleeper's arms, the rest its legs
	Clear = { 0.4, 0.22, -0.1, -0.06 }, -- how much further out the first pieces of a resting arm point than the model has them: clear of the crown
	Round = 8, -- degrees the folds at the back stand off, round the back of the sleeper's head
	Seed = 11,
	Neck = Vector3.new(0, 0.97, 0), Nod = -8.4, -- where the sleeper's neck turns, from its root, and how far its head hangs while the creature feeds
}

-- Seconds of letting go; the body is gone at the end (fade = 1).
KeeperMotion.ReleaseSeconds = 9

local rad, sin, pi = math.rad, math.sin, math.pi
local ARM = 7
local ROWS = 7 -- of plates: 7 at the head, 1 at the tail

-- 0 to 1 without a jerk: speed and acceleration are nothing at both ends.
local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (6 * u - 15) + 10)
end

-- A value that follows another softly: it never starts, stops or turns round at once.
type Spring = { x: number, v: number }
local function follow(s: Spring, goal: number, speed: number, dt: number): number
	local off, fade = s.x - goal, math.exp(-speed * dt)
	local push = (s.v + speed * off) * dt
	s.v = (s.v - speed * push) * fade
	s.x = goal + (off + push) * fade
	return s.x
end

local function between(t: number, from: number, to: number): number
	return smooth((t - from) / (to - from))
end

-- Up and down again: 0 at the ends, 1 in the middle part.
local function swell(t: number, from: number, hold: number, release: number, to: number): number
	return between(t, from, hold) * (1 - between(t, release, to))
end

local function chance(n: number): number
	return (sin(n * 127.1 + CFG.Seed * 311.7) * 43758.5453) % 1
end

-- The shortest turn that brings direction a onto direction b.
local function align(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local size = axis.Magnitude
	if size < 1e-5 then return CFrame.new() end
	return CFrame.fromAxisAngle(axis / size, math.atan2(size, a:Dot(b)))
end

---------------------------------------------------------------------------
-- Shapes of a long arm: the direction of each of its seven pieces, for the arm
-- on the sleeper's right (+X). The other arm mirrors it. -Z is forward.
---------------------------------------------------------------------------
type Shape = { Vector3 }

local function shape(list: { { number } }): Shape
	local out = {}
	for i, v in list do out[i] = Vector3.new(v[1], v[2], v[3]).Unit end
	return out
end

local SHAPES: { [string]: Shape } = {
	-- drawn back like a whip: one even round curve, out from the shoulder, up, and over above the crown; the tip trails behind
	Coil = shape({ { 0.98, 0.17, -0.12 }, { 0.87, 0.47, 0 }, { 0.6, 0.78, 0.18 }, { 0.22, 0.93, 0.3 }, { -0.2, 0.9, 0.38 }, { -0.5, 0.78, 0.4 }, { -0.7, 0.6, 0.4 } }),
	-- on its way up there: swung out to the side, bent a little downward
	Lift = shape({ { 0.96, 0.05, -0.28 }, { 0.98, 0.1, -0.2 }, { 0.98, 0, -0.18 }, { 0.95, -0.2, -0.15 }, { 0.93, -0.33, -0.12 }, { 0.92, -0.4, -0.05 }, { 0.95, -0.3, 0 } }),
	-- raised a little, while it waits for its turn
	Ready = shape({ { 1, 0.3, -0.1 }, { 1, 0.5, 0.05 }, { 0.55, 0.75, -0.4 }, { 0, 0.4, -1 }, { -0.15, -0.5, -0.85 }, { -0.1, -0.95, -0.05 }, { 0, -0.5, 0.85 } }),
	-- past the side of the head and then straight out in front at chest height
	Reach = shape({ { 0.95, 0, -0.3 }, { 0.72, -0.15, -0.72 }, { 0, -0.35, -0.95 }, { -0.33, -0.3, -0.95 }, { -0.35, -0.1, -0.95 }, { -0.2, 0, -1 }, { 0, 0.05, -1 } }),
	-- far out to the side, low, all of it in sight from the front
	Wide = shape({ { 0.87, -0.22, -0.44 }, { 0.91, -0.36, -0.2 }, { 0.68, -0.68, -0.25 }, { 0.73, -0.66, -0.17 }, { 0.94, -0.34, -0.04 }, { 0.99, 0, 0.12 }, { 0.94, 0.24, 0.24 } }),
	-- round at hip height, an arm's length in front of the sleeper
	Across = shape({ { 0.8, -0.1, -0.6 }, { 0.84, -0.15, -0.51 }, { 0.5, -0.61, -0.61 }, { -0.07, -0.77, -0.64 }, { -0.49, -0.62, -0.62 }, { -0.82, -0.38, -0.44 }, { -0.95, -0.1, -0.29 } }),
	-- halfway round: out to the front at hip height, clear of the sleeper's own arm
	Round = shape({ { 0.8, -0.1, -0.6 }, { 0.86, -0.19, -0.48 }, { 0.55, -0.59, -0.59 }, { 0.17, -0.75, -0.64 }, { -0.07, -0.67, -0.74 }, { -0.12, -0.35, -0.93 }, { 0, -0.11, -0.99 } }),
	-- both arms spread as wide as they go
	Spread = shape({ { 0.95, 0.45, 0.05 }, { 1, 0.4, -0.05 }, { 1, 0.2, -0.15 }, { 1, 0, -0.2 }, { 0.95, -0.1, -0.3 }, { 0.9, 0.05, -0.45 }, { 0.85, 0.3, -0.5 } }),
	-- both thrown forward, each on its own side, the tips a little inward so nobody is safe right in front; they never meet
	-- and never cross the sleeper
	Fork = shape({ { 0.95, 0.05, -0.4 }, { 0.85, -0.25, -0.65 }, { 0.5, -0.35, -0.9 }, { 0.12, -0.25, -1 }, { -0.4, -0.1, -1 }, { -0.85, 0, -1 }, { -0.8, 0.05, -1 } }),
	-- the tip turns up and out, toward a voice
	Hark = shape({ { 0.72, 0.1, -0.6 }, { 0.42, -0.6, -0.72 }, { 0.25, -0.85, -0.5 }, { 0.2, -0.75, -0.7 }, { 0.1, -0.2, -1 }, { 0, 0.55, -0.85 }, { -0.1, 0.95, -0.35 } }),
	-- out of the way at both sides, so nothing brushes the sleeper as the creature leaves
	Part = shape({ { 0.95, 0.1, -0.2 }, { 0.95, -0.4, -0.25 }, { 0.5, -0.85, -0.1 }, { 0.25, -0.95, 0 }, { 0.15, -1, 0.05 }, { 0.05, -1, 0.15 }, { -0.1, -0.85, 0.4 } }),
}

---------------------------------------------------------------------------
-- Attacks. Each opens the plates first, and holds its last warning pose
-- perfectly still (still = from, to) before it strikes: that is what a player reads.
-- keys: frame, shape of the striking arm (nil = rest), lag in frames from one
-- piece to the next (the tip comes last, like a whip), via = a shape it swings past on the way there.
---------------------------------------------------------------------------
-- An arm is grown with a bend; where a shape bends the other way it has to roll about itself as it goes, or it looks like
-- bent wire. Degrees each piece has rolled, by shape.
local ROLLED = { 20, 70, 125, 165, 180, 180, 180 }
local ROLL: { [string]: { number } } = { Coil = ROLLED, Reach = ROLLED } -- it only rolls back on the way home

type Key = { at: number, to: string?, via: string?, lag: number }
type Move = { frames: number, hit: { number }, arms: string, keys: { Key }, flare: { number }, lean: { { number } }, still: { number } }

local MOVES: { [string]: Move } = { -- lean: frame, pitch, twist, turn of the head
	Lash = { -- one arm rears up over the head, hangs there, and strikes straight out
		frames = 98, hit = { 46, 56 }, arms = "right", still = { 31, 42 },
		keys = { { at = 0, lag = 0.6 }, { at = 27, to = "Coil", via = "Lift", lag = 0.6 }, { at = 42, to = "Coil", lag = 0 }, { at = 50, to = "Reach", lag = 0.7 }, { at = 60, to = "Reach", lag = 0.4 }, { at = 92, lag = 1 } },
		flare = { 4, 28, 48, 76 },
		lean = { { 0, 0, 0, 0 }, { 30, 7, -10, 0 }, { 42, 7, -10, 0 }, { 56, -13, 12, 0 }, { 67, -9, 8, 0 }, { 96, 0, 0, 0 } },
	},
	Sweep = { -- the other arm goes far out to the side, low, the head follows it; then it swings round at hip height and goes back the way it came
		frames = 108, hit = { 50, 66 }, arms = "left", still = { 34, 46 },
		keys = { { at = 0, lag = 0.6 }, { at = 29, to = "Wide", lag = 0.7 }, { at = 46, to = "Wide", lag = 0 }, { at = 55, to = "Round", lag = 0.6 }, { at = 63, to = "Across", lag = 0.8 }, { at = 69, to = "Across", lag = 0 }, { at = 84, to = "Round", lag = 0.8 }, { at = 104, lag = 0.6 } },
		flare = { 4, 30, 54, 86 },
		lean = { { 0, 0, 0, 0 }, { 32, 2, 16, 24 }, { 46, 2, 16, 24 }, { 64, -8, -20, -16 }, { 74, -6, -15, -12 }, { 106, 0, 0, 0 } },
	},
	Embrace = { -- both arms spread wide, everything stops, then both are thrown forward
		frames = 132, hit = { 70, 82 }, arms = "both", still = { 45, 66 },
		keys = { { at = 0, lag = 0.6 }, { at = 38, to = "Spread", lag = 0.8 }, { at = 66, to = "Spread", lag = 0 }, { at = 77, to = "Fork", lag = 0.6 }, { at = 92, to = "Fork", lag = 0 }, { at = 126, lag = 1 } },
		flare = { 4, 42, 76, 110 },
		lean = { { 0, 0, 0, 0 }, { 43, 10, 0, 0 }, { 66, 10, 0, 0 }, { 80, -15, 0, 0 }, { 96, -12, 0, 0 }, { 130, 0, 0, 0 } },
	},
}
KeeperMotion.Moves = MOVES

---------------------------------------------------------------------------
-- Setting up
---------------------------------------------------------------------------
type Hinge = { name: string, axis: Vector3, rank: number, front: number, side: boolean, share: number, holds: boolean }
type Limb = { names: { string }, rest: { Vector3 }, idle: { Vector3 }, lengths: { number }, side: number, right: boolean }
type Carry = { x: Vector3, v: Vector3 } -- what is left of the pose an attack broke off, as a turn
export type State = {
	parts: { [string]: Part }, pose: { [string]: CFrame }, sleeper: { [string]: any },
	plates: { Hinge }, folds: { Hinge }, grips: { Hinge }, tips: { Hinge }, spares: { Hinge }, limbs: { Limb },
	swells: { { name: string, out: Vector3, row: number, size: number } }, sway: number, lung: number,
	springs: { [string]: Spring }, rows: { Spring }, hark: { Spring }, carried: { string }, off: { [string]: Carry }, was: { [string]: CFrame }, before: { [string]: CFrame },
	lean: { [string]: number }, t: number, letGo: number?, hurt: number, move: string?, eyes: any, talkAt: number, mode: string,
}

-- The axis a piece turns about to swing its free end outward.
local function hinge(name: string, part: Part, outward: Vector3): Hinge?
	local axis = part.hinge or (part.centre - part.pivot):Cross(outward)
	if axis.Magnitude < 1e-4 then return nil end
	return { name = name, axis = axis.Unit, rank = 0, front = 0, side = string.match(name, "Left$") ~= nil or string.match(name, "Right$") ~= nil, share = 1, holds = false }
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function KeeperMotion.new(parts: { [string]: Part }): State
	local state: State = {
		parts = parts, pose = {}, sleeper = {}, plates = {}, folds = {}, grips = {}, tips = {}, spares = {}, limbs = {},
		swells = {}, sway = 0, lung = 0,
		springs = {}, rows = {}, hark = {}, carried = {}, off = {}, was = {}, before = {}, lean = { pitch = 0, twist = 0, head = 0 },
		t = 0, letGo = nil, hurt = 0, move = nil, eyes = EYES.new(parts), talkAt = 0, mode = "still",
	}
	local rim, count = Vector3.new(), 0
	for name, part in parts do
		if string.match(name, "^Fold%d$") then
			rim += part.pivot
			count += 1
		end
	end
	if count > 0 then rim /= count end
	for name, part in parts do
		local list: { Hinge }? = nil
		local outward, middleOne = Vector3.new(), false
		if string.match(name, "^Plate") then
			list = state.plates
			local parent = part.parent and parts[part.parent]
			outward = part.centre - (if parent then parent.centre else Vector3.new())
			middleOne = string.match(name, "Mid$") ~= nil
		elseif string.match(name, "^Fold%d$") then
			list, outward = state.folds, flat(part.pivot - rim)
		elseif string.match(name, "^Grip") then
			-- the far half opens forward, clear of the arm, and only then the near half swings out
			local side = if part.pivot.X > 0 then 1 else -1
			if string.match(name, "Tip$") then
				list, outward = state.tips, Vector3.new(0.25 * side, 0, -1)
			else
				list, outward = state.grips, Vector3.new(side, 0.1, 0.6)
			end
		elseif string.match(name, "^Spare") then
			list, outward = state.spares, Vector3.new(if part.pivot.X > 0 then 1 else -1, 0.3, 0)
		end
		if list then
			local made = hinge(name, part, outward)
			if made then
				if middleOne then made.share = CFG.OpenMiddle / CFG.Open end
				made.rank = tonumber(string.match(name, "%d+")) or 0
				made.holds = part.parent == "Tail" and made.rank < CFG.LegsBelow
				made.front = -outward.Z / math.max(outward.Magnitude, 1e-4)
				table.insert(list, made)
			end
		end
		state.pose[name] = CFrame.new()
	end
	for _, list in { state.plates, state.folds, state.grips, state.tips, state.spares } do
		table.sort(list, function(a, b)
			return a.name < b.name
		end)
	end
	-- the bones that swell the skin: Swell<row><side>, row 7 at the head to 2 at the tail; each pushes away from the
	-- middle of its row
	local middle: { [string]: Vector3 } = {}
	for name, part in parts do
		local row = string.match(name, "^Swell(%d)")
		local right, left = row and parts["Swell" .. row .. "Right"], row and parts["Swell" .. row .. "Left"]
		if row and right and left then
			middle[row] = middle[row] or (right.pivot + left.pivot) / 2
			local away = part.pivot - middle[row]
			if away.Magnitude > 1e-3 then
				local r = tonumber(row) :: number
				local size = if string.match(name, "Under$") then CFG.SwallowSwell * math.clamp((r - 1) / 3, 0.15, 1) else CFG.SwallowSide * math.clamp((r - 2) / 3, 0.1, 1)
				table.insert(state.swells, { name = name, out = away.Unit, row = r, size = size })
			end
		end
	end
	for _, side in { "Right", "Left" } do
		local names, rest, idle, lengths = {}, {}, {}, {}
		for k = 1, ARM do
			local name = "Arm" .. side .. k
			local part = parts[name]
			if not part then break end
			local after = parts["Arm" .. side .. (k + 1)]
			names[k] = name
			lengths[k] = if after then (after.pivot - part.pivot).Magnitude else 2 * (part.centre - part.pivot).Magnitude
			rest[k] = (part.along or (if after then after.pivot else part.centre) - part.pivot).Unit
			idle[k] = (rest[k] + Vector3.new(if part.pivot.X > 0 then CFG.Clear[k] or 0 else -(CFG.Clear[k] or 0), 0, 0)).Unit
		end
		if #names > 0 then
			table.insert(state.limbs, { names = names, rest = rest, idle = idle, lengths = lengths, side = if parts[names[1]].pivot.X > 0 then 1 else -1, right = parts[names[1]].pivot.X > 0 })
		end
	end
	for row = 1, ROWS do state.rows[row] = { x = CFG.Shut, v = 0 } end
	for k = 1, ARM do state.hark[k] = { x = 0, v = 0 } end
	for name, part in parts do
		if not (string.match(name, "^Plate") or string.match(name, "^Swell") or part.eye or part.light or part.open or name == "Head") then table.insert(state.carried, name) end
	end
	return state
end

---------------------------------------------------------------------------
-- Pieces of motion
---------------------------------------------------------------------------
-- One named value of the state, following its goal softly.
local function soft(state: State, name: string, goal: number, speed: number, dt: number): number
	local s = state.springs[name]
	if not s then
		s = { x = 0, v = 0 }
		state.springs[name] = s
	end
	return follow(s, goal, speed, dt)
end

local function toTurn(cf: CFrame): Vector3
	local axis, angle = cf:ToAxisAngle()
	return if math.abs(angle) < 1e-6 then Vector3.new() else axis * angle
end

-- An attack begins, ends or is cut short: the new motion runs at once, and the difference with the pose and the
-- speed on screen dies away, so nothing jumps. Plates, skin and eyes follow softly by themselves.
local function carry(state: State, changed: boolean, dt: number)
	local fade = math.exp(-CFG.Cut * dt)
	for _, name in state.carried do
		local now = state.pose[name]
		local was, before, off = state.was[name], state.before[name], state.off[name]
		if changed and was and before and dt > 0 then
			off = { x = toTurn(was.Rotation * now.Rotation:Inverse()), v = toTurn(was.Rotation * before.Rotation:Inverse()) / dt }
			state.off[name] = off
		end
		if off then
			local push = (off.v + off.x * CFG.Cut) * dt
			off.v = (off.v - push * CFG.Cut) * fade
			off.x = (off.x + push) * fade
			local size = off.x.Magnitude
			if size > 1e-4 then
				state.pose[name] = CFrame.new(now.Position) * CFrame.fromAxisAngle(off.x / size, size) * now.Rotation
			elseif off.v.Magnitude < 1e-3 then
				state.off[name] = nil
			end
		end
		state.before[name], state.was[name] = was, state.pose[name]
	end
end

-- The same for one number: what an attack that begins, ends or is cut short leaves over dies away.
local function evenOut(state: State, name: string, now: number, changed: boolean, dt: number): number
	local s = state.springs[name]
	if not s then
		s = { x = 0, v = 0 }
		state.springs[name] = s
	end
	if changed then s.x += state.lean[name] - now end
	state.lean[name] = now
	return now + follow(s, 0, CFG.Cut, dt)
end

local function swing(state: State, h: Hinge, degrees: number)
	state.pose[h.name] = CFrame.fromAxisAngle(h.axis, rad(degrees))
end

local function turn(state: State, name: string, x: number, y: number, z: number)
	if state.parts[name] then state.pose[name] = CFrame.Angles(rad(x), rad(y), rad(z)) end
end

-- The direction of piece k of an arm in a shape (nil: at rest).
local function direction(limb: Limb, name: string?, k: number): Vector3
	if not name then return limb.idle[k] end
	local v = SHAPES[name][k]
	return Vector3.new(v.X * limb.side, v.Y, v.Z)
end

-- Part of the way from direction a to direction b, at an even pace.
local function mix(a: Vector3, b: Vector3, u: number): Vector3
	if u <= 0 then return a end
	if u >= 1 then return b end
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-3 then
		if a:Dot(b) > 0 then return b end
		axis = Vector3.xAxis -- opposite: go round in the upright plane
	end
	return CFrame.fromAxisAngle(axis.Unit, u * math.acos(math.clamp(a:Dot(b), -1, 1))) * a
end

local function apart(a: Vector3, b: Vector3): number
	return math.acos(math.clamp(a:Dot(b), -1, 1))
end

-- Where piece k is in the keys of an attack: from this key to the next, and how far.
local function keyAt(move: Move, frame: number, k: number): (Key, Key?, number)
	local keys = move.keys
	for i = #keys, 1, -1 do
		local key = keys[i]
		local late = key.lag * (k - 1)
		if frame >= key.at + late or i == 1 then
			local after = keys[i + 1]
			if not after then return key, nil, 0 end
			local from, to = key.at + late, after.at + after.lag * (k - 1)
			-- a strike speeds up all the way into the hit; everything else eases
			local u = math.clamp((frame - from) / math.max(to - from, 1), 0, 1)
			local ease = smooth(u)
			if key.at < move.hit[1] and after.at > move.hit[1] then
				ease = u ^ 2.2
			elseif key.at >= move.hit[1] and key.at < move.hit[2] and after.at <= move.hit[2] then
				ease = 1 - (1 - u) ^ 1.6 -- and swings on without stopping
			elseif after.via then
				ease = u * u * (3 - 2 * u) -- a long way round: gentler in the middle
			end
			return key, after, ease
		end
	end
	return keys[1], nil, 0
end

local function strikeAt(limb: Limb, move: Move, frame: number, k: number): (Vector3, number)
	local key, after, ease = keyAt(move, frame, k)
	local from = direction(limb, key.to, k)
	local rolled = key.to and ROLL[key.to] and ROLL[key.to][k] or 0
	if not after then return from, rolled end
	local to = direction(limb, after.to, k)
	local rollTo = after.to and ROLL[after.to] and ROLL[after.to][k] or 0
	local roll = rolled + (rollTo - rolled) * ease
	if after.via then
		local past = direction(limb, after.via, k)
		local first, second = apart(from, past), apart(past, to)
		local gone = ease * (first + second) -- along both parts of the way, one after the other
		if gone < first then return mix(from, past, gone / first), roll end
		return mix(past, to, (gone - first) / math.max(second, 1e-3)), roll
	end
	return mix(from, to, ease), roll
end

-- The same, evened out over a few frames: an arm that lands or swings on does so without a jolt. The server counts with it too.
local EVEN = { { -4, 1 }, { -2, 2 }, { 0, 3 }, { 2, 2 }, { 4, 1 } }
local function strikeDirection(limb: Limb, move: Move, frame: number, k: number): (Vector3, number)
	local sum, roll = Vector3.new(), 0
	for _, e in EVEN do
		local way, r = strikeAt(limb, move, frame + e[1], k)
		sum += way * e[2]
		roll += r * e[2] / 9
	end
	return sum.Unit, roll
end

-- Leans of an attack: frame -> pitch, twist, turn of the head (degrees), eased between keys.
local function lean(move: Move, frame: number): (number, number, number)
	local keys = move.lean
	for i = #keys, 1, -1 do
		local key = keys[i]
		if frame >= key[1] then
			local after = keys[i + 1]
			if not after then return key[2], key[3], key[4] end
			local u = smooth((frame - key[1]) / (after[1] - key[1]))
			return key[2] + (after[2] - key[2]) * u, key[3] + (after[3] - key[3]) * u, key[4] + (after[4] - key[4]) * u
		end
	end
	return 0, 0, 0
end

-- The voice: uneven syllables with gaps, 0 to 1.
local function syllables(t: number): number
	local word = math.clamp(sin(t * 2.3) + sin(t * 1.13 + 1) + 0.9, 0, 1)
	return word * (0.5 + 0.5 * sin(t * 13 + 2.2 * sin(t * 3.1)))
end

-- When a leg lets go: the lowest pair first.
local function releaseAt(h: Hinge): number
	return 2.7 + 0.35 * (4 - h.rank)
end

-- The striking arms of an attack without sway or breath, for the server: one line of points per arm, in the
-- sleeper's root axes. Pieces before `from` stay close to the body and hit nothing.
function KeeperMotion.reach(state: State, name: string, frame: number, from: number?): { { Vector3 } }
	local move = MOVES[name]
	local out: { { Vector3 } } = {}
	if not move then return out end
	local pitch, twist = lean(move, frame)
	local turned = CFrame.Angles(rad(pitch), rad(twist), 0)
	for _, limb in state.limbs do
		if move.arms == "both" or (move.arms == "right") == limb.right then
			local at = turned * state.parts[limb.names[1]].pivot
			local line = {}
			for k = 1, #limb.names do
				if k >= (from or 1) then table.insert(line, at) end
				at += turned * (strikeDirection(limb, move, frame, k) * limb.lengths[k])
			end
			table.insert(line, at)
			table.insert(out, line)
		end
	end
	return out
end

---------------------------------------------------------------------------
-- One frame
---------------------------------------------------------------------------
function KeeperMotion.update(state: State, dt: number, input: Input): ({ [string]: CFrame }, { [string]: any })
	state.t += dt
	local t = state.t
	if input.mode ~= state.mode then
		if input.mode == "letting_go" then state.letGo = 0 end
		if input.mode == "speaking" then state.talkAt = t end
		state.mode = input.mode
	end
	if input.mode ~= "letting_go" then state.letGo = nil end
	local changed = input.move ~= state.move
	state.move = input.move
	state.hurt = if input.hurt then 1 else math.max(0, state.hurt - dt / CFG.Flinch)
	local hurt = soft(state, "hurt", state.hurt, 28, dt)
	local look = input.look
	local close = look ~= nil and look.Magnitude < CFG.Notice
	local speak = soft(state, "speak", if input.mode == "speaking" then 1 else 0, CFG.Blend, dt)
	local fight = soft(state, "fight", if input.mode == "fighting" then 1 else 0, CFG.Blend, dt)
	local near = soft(state, "near", if close and input.mode ~= "letting_go" then 1 else 0, CFG.Blend, dt)
	local gone = state.letGo
	if gone then
		gone += dt
		state.letGo = gone
	end
	local go: number = gone or 0
	local move = input.move and MOVES[input.move] or nil
	local frame = input.frame or 0

	-- a round of feeding: one small thing moves, a swallow goes down, then it is completely still
	local round = math.floor(t / CFG.Meal)
	local stir = t - round * CFG.Meal
	local which = 2 + math.floor(chance(round) * 3)
	local passes = 6.6 * CFG.SwallowStep
	local down = stir - CFG.SwallowAt
	local fed = (1 - fight) * (1 - speak) * (if gone then 1 - between(go, 0, 0.9) else 1)
	local held = swell(down, passes, passes + 0.35, CFG.Meal - CFG.SwallowAt - 0.9, CFG.Meal - CFG.SwallowAt) * fed
	local poise = if move then swell(frame, move.still[1] - 14, move.still[1], move.still[2], move.still[2] + 10) else 0

	-- breath: the sleeper first, the creature a beat later; both stop while a strike hangs in the air
	state.lung += dt * (1 + 0.5 * fight) * (1 - poise)
	state.sway += dt * (1 - math.max(poise, held))
	local w = state.sway
	local breath = sin(state.lung * 2 * pi / CFG.Breath)
	local echo = sin((state.lung - CFG.BreathLag) * 2 * pi / CFG.Breath) * (1 - held)

	-- speech and the pause to listen
	local turnOf = (t - state.talkAt) % (CFG.Talk + CFG.Listen)
	local talking = soft(state, "talking", speak * swell(turnOf, 0, 0.9, CFG.Talk - 0.8, CFG.Talk), 14, dt)
	local voice = soft(state, "voice", talking * syllables(t), 20, dt)
	local harking = soft(state, "harking", math.max(speak - talking, near * (1 - speak) * 0.55, 0) * (1 - fight), 8, dt)

	local quiet = fed * (1 - talking)
	local once = swell(stir, 0.6, 1.1, 2, 2.9) * quiet
	-- the mouthful as one wave down the back: how much of it row r (8 = the folds, 1 = the tail) feels at this moment
	local function passing(r: number): number
		return smooth(1 - math.abs(down - (8 - r) * CFG.SwallowStep) / CFG.SwallowWide) * fed
	end

	-- letting go, in order: folds open, head lifts, folds close, legs, then it backs away in three pulls
	local headUp = between(go, 1.9, 4)
	local shut = between(go, 4.2, 5.4)
	local lower = between(go, 3.9, 5.9)
	-- three pulls that run into one another: it slows between them and never stops
	local gait = 6 * pi * between(go, 5, 8.9)
	local away = (gait - 0.75 * sin(gait)) / (6 * pi)
	local crawl = (0.5 - 0.5 * math.cos(gait)) * swell(go, 5, 5.8, 8, 8.9)

	-- plates: what opens them starts at the head and runs down the back, each row after the one before it
	local flare = 0
	if move then flare = swell(frame, move.flare[1], move.flare[2], move.flare[3], move.flare[4]) elseif input.flare then flare = input.flare end
	local slack = if gone then swell(go, 0.4, 1.6, 4.6, 6.2) else 0
	local wanted = 1.2 + 1.2 * echo + 6 * harking + talking * (3 + 1.5 * sin(w * 0.9)) + fight * (3 + 1.2 * sin(w * 1.4)) + 6 * slack
	local lead = math.clamp(wanted + (CFG.Open - wanted) * flare, CFG.Shut, CFG.Open) * (1 - math.min(hurt, 1))
	for row = ROWS, 1, -1 do lead = follow(state.rows[row], lead, CFG.Down, dt) end
	for _, h in state.plates do
		local row = state.rows[h.rank]
		local open = (if row then row.x else 0) * (0.5 + 0.5 * math.min(h.rank / 4, 1)) + CFG.SwallowOpen * passing(h.rank)
		if h.side then open = soft(state, h.name, open, CFG.Side, dt) end -- the sides after the middle
		swing(state, h, math.clamp(open, CFG.Shut, CFG.Open) * h.share)
	end

	-- folds: shut tight while it feeds, the front ones part when it speaks
	for _, h in state.folds do
		-- they draw in, then swell as the mouthful goes up into the head
		local gulp = -1 * swell(down, -1.9, -1.2, -1.2, -0.5) * fed + 7 * passing(8)
		local part = math.clamp(0.35 + h.front, 0, 1)
		local open = part * (9 * talking + 30 * voice) + 2.5 * flare
		if gone then
			local from = 0.9 - 0.4 * h.front -- the front ones first, then round to the back
			open += (52 + 5 * h.front) * between(go, from, from + 1.3) * (1 - shut)
				+ 3 * sin(go * 2.4 + 1.2 * h.front) * between(go, 2, 3) * (1 - shut)
			open -= 4 * shut * h.front
		end
		-- the ones at the back lie round the corners of the sleeper's head, which must not show between them
		swing(state, h, open + gulp + 0.7 * (1 + echo) + CFG.Round * math.clamp(1 - 2 * h.front, 0, 1) * (1 - headUp))
	end

	-- legs that hold the sleeper: one lifts and settles again; they open from the bottom up at the end
	for _, h in state.grips do
		local from = releaseAt(h) + 0.45
		local open = if gone then 38 * between(go, from, from + 1.1) * (1 - 0.5 * shut) else 0
		swing(state, h, open + 16 * crawl * (if h.rank % 2 == 0 then 1 else 0.4))
	end
	for i, h in state.tips do
		local tap = if which == 2 and i == 1 + math.floor(chance(round + 7) * #state.tips) then 13 * once else 0
		local from = releaseAt(h)
		local open = if gone then 105 * between(go, from, from + 1.1) * (1 - 0.45 * shut) else 0
		swing(state, h, open + tap + 0.9 * breath * (if gone then 1 - headUp else 1))
	end
	for i, h in state.spares do
		local idle = 2 * sin(w * 0.7 + i * 2.1) * (0.3 + fight)
		swing(state, h, CFG.SpareLift + idle + 12 * flare + 6 * harking * chance(i + 80) - 14 * shut + 20 * crawl * (if i % 2 == 0 then 1 else 0.3))
	end

	-- body: it goes with the sleeper's chest until it lets go
	local trunk = state.parts.Trunk
	local hub = CFrame.new(if trunk then trunk.pivot else Vector3.new())
	local ride = (hub:Inverse() * (input.torso or CFrame.new()) * hub):Lerp(CFrame.new(), if gone then between(go, 3.4, 4.2) else 0)
	local back = CFrame.new(0, -0.8 * away - 0.25 * crawl, 9 * away) * CFrame.Angles(rad(3 * headUp - 6 * away - 3 * crawl), 0, 0)
	if trunk then state.pose.Trunk = back * ride * CFrame.new(0, 0.05 * echo, 0) * CFrame.Angles(rad(1.1 * echo), 0, 0) end
	local bent = back * ride
	local up = bent.UpVector
	local pitch = math.deg(math.atan2(up.Z, up.Y))
	-- the spine is one wave: what the chest does reaches neck, crown and tail a beat later each, and so does the breath
	local pitchTo, twistTo, headTo = 0, 0, 0
	if move then pitchTo, twistTo, headTo = lean(move, frame) end
	pitchTo, twistTo, headTo = evenOut(state, "pitch", pitchTo, changed, dt), evenOut(state, "twist", twistTo, changed, dt), evenOut(state, "head", headTo, changed, dt)
	local neckLate = soft(state, "neckLate", pitchTo, 16, dt)
	local crownLate = soft(state, "crownLate", neckLate, 16, dt)
	local tailLate = soft(state, "tailLate", twistTo, 9, dt)
	local tipLate = soft(state, "tipLate", tailLate, 9, dt)
	local phase = (state.lung - CFG.BreathLag) * 2 * pi / CFG.Breath
	local calm = (1 - held) * (1 - headUp)
	local drag = 5 * sin(gait / 2) * swell(go, 5, 6, 8, 8.9)
	local dragLate = soft(state, "dragLate", drag, 7, dt)
	turn(state, "Tail", -0.8 * pitch, 2 * sin(w * 0.5) * fight + drag + 0.4 * (tailLate - twistTo), 0)
	-- the legs round the sleeper's arms sit on the tail but keep the trunk's way: they hold on while the tail swings
	local tailTurn = state.pose.Tail
	for _, h in state.grips do
		if h.holds and tailTurn then state.pose[h.name] = tailTurn:Inverse() * state.pose[h.name] end
	end
	turn(state, "TailEnd", -0.2 * pitch, (if which == 3 then 9 * once else 0) + 7 * sin(w * 0.9 - 0.8) * fight + 1.6 * dragLate + 0.5 * (tipLate - tailLate), 0)
	turn(state, "Neck", 31 * headUp - 12 * away + 0.6 * sin(phase - 0.5) * calm + 0.35 * (neckLate - pitchTo), 0, 0)
	turn(state, "Crown", 1.2 * sin(phase - 1) * calm - 3 * headUp - 4 * away - 5 * hurt + 0.35 * (crownLate - neckLate), 0, 0)
	local tilt = (if which == 4 then 2.5 * once else 0) + 5 * harking
	turn(state, "Head", -7 * headUp, headTo, tilt)
	-- its eyes light up one by one with whatever is coming, and go out one by one before the dark takes it
	local wind = if move then swell(frame, 4, move.still[2], move.hit[1], move.hit[2] + 10) else input.wind or 0
	EYES.update(state.eyes, dt, state.pose, if close then look else nil, math.max(wind, 0.3 * voice), 1 - between(go, 7.2, 8.5))

	-- the mouthful: the skin swells and sinks back, row after row, and less toward the tail
	local swallow: number? = nil
	for _, b in state.swells do
		state.pose[b.name] = CFrame.new(b.out * (b.size * passing(b.row)))
	end
	if fed > 0.5 and down > -0.6 and down < passes then swallow = math.clamp(down / passes, 0, 1) end

	-- long arms; one that strikes hardly sways, so it lands where the server counts it
	local strikeCalm = if move then swell(frame, move.still[1] - 14, move.still[1], move.hit[2], move.hit[2] + 14) else 0
	for index, limb in state.limbs do
		local lead = if index == 1 then 1 else 0
		local strikes = move ~= nil and (move.arms == "both" or (move.arms == "right") == limb.right)
		local before, rolled = CFrame.new(), 0
		local heard = harking
		local calmer = if strikes then 1 - 0.75 * strikeCalm else 1
		for k, name in limb.names do
			local aim, roll = limb.idle[k], 0
			if strikes and move then
				aim, roll = strikeDirection(limb, move, frame, k)
			else
				if lead > 0 then
					heard = follow(state.hark[k], heard, CFG.Wave, dt) -- from the shoulder to the tip, one piece after the other
					aim = mix(aim, direction(limb, "Hark", k), heard)
				end
				local ready = fight * (0.32 + 0.06 * sin(w * 1.3 - k * 0.5 + index))
				aim = mix(aim, direction(limb, "Ready", k), ready)
			end
			if gone then
				aim = mix(aim, direction(limb, "Part", k), between(go, 0.6 + 0.08 * k, 2.6 + 0.1 * k))
			end
			-- never quite at rest: a slow wave toward the tip
			local size = (0.8 + 0.5 * k) * (0.6 + 0.9 * fight + 0.5 * talking) * calmer
			local sway = CFrame.Angles(rad(size * sin(w * 0.8 - k * 0.55 + index * 2)), rad(size * 0.7 * sin(w * 0.61 - k * 0.5 + index)), 0)
			if which == 2 and lead == 0 and k > 4 then sway *= CFrame.Angles(rad(16 * once), 0, 0) end
			-- the least turn from where the piece before it already points
			local way = sway * aim
			local world = align(before * limb.rest[k], way) * before
			if roll ~= rolled then world = CFrame.fromAxisAngle(way, rad((roll - rolled) * limb.side)) * world end
			rolled = roll
			state.pose[name] = before:Inverse() * world
			before = world
		end
	end

	carry(state, changed, dt)

	-- the sleeper: breathes, hangs its head, and once in a while a finger moves
	local s = state.sleeper
	local slump = if gone then headUp else 0
	s.drop = 0.05 * (1 - breath) + 1.72 * lower
	s.R = { 1.5 * talking + 0.35 * pitchTo, 0.4 * twistTo, 0 }
	s.W = { 2.6 * breath + 0.65 * pitchTo - 9 * slump - 6 * lower, 0.6 * twistTo, 0 }
	s.N = { -7 - 1.4 * breath - 20 * slump - 0.65 * pitchTo * (1 - slump), -0.6 * twistTo + headTo, tilt * 0.8 }
	-- its folds close round the sleeper's head, so its own head stays on that head, whatever neck and crown do, until it lifts
	local mouth, crown, neck = state.parts.Head, state.parts.Crown, state.parts.Neck
	if mouth and crown and neck and trunk and headUp < 1 then
		local nod = CFrame.Angles(rad(s.N[1]), rad(s.N[2]), rad(s.N[3])) * CFrame.Angles(rad(-CFG.Nod), 0, 0)
		local sits = (input.torso or CFrame.new()) * CFrame.new(CFG.Neck) * nod * CFrame.new(mouth.pivot - CFG.Neck)
		local up = CFrame.new(trunk.pivot) * state.pose.Trunk
			* CFrame.new(neck.pivot - trunk.pivot) * state.pose.Neck
			* CFrame.new(crown.pivot - neck.pivot) * state.pose.Crown
			* CFrame.new(mouth.pivot - crown.pivot)
		state.pose.Head = (up:Inverse() * sits):Lerp(state.pose.Head, headUp)
	end
	local limp = 0.15 * pitchTo
	s.RS = { 3 - limp + 6 * lower, 0, 3 + 2.2 * breath + 0.1 * twistTo }
	s.LS = { 3 - limp + 6 * lower, 0, -3 - 2.2 * breath + 0.1 * twistTo }
	s.RE, s.LE = { 7 + 12 * lower, 0, 0 }, { 7 + 12 * lower, 0, 0 }
	local finger = if which == 3 then once * (0.5 + 0.5 * sin(stir * 21)) else 0
	s.RW, s.LW = { 14 * finger + 5 * voice, 0, 0 }, { 4 * voice, 0, 0 }
	local knee = 104 * lower
	s.RH, s.LH = { 14 * lower - 0.35 * pitchTo, 0, 2 + 4 * lower }, { 14 * lower - 0.35 * pitchTo, 0, -2 - 4 * lower }
	s.RK, s.LK = { -knee, 0, 0 }, { -knee, 0, 0 }
	s.RA, s.LA = { -45 * lower, 0, 0 }, { -45 * lower, 0, 0 }
	-- it goes dark as it backs away, not see-through; the light in its deepest eye is the last of it
	s.dark = CFG.Dark * between(go, 5.7, 7.7)
	s.fade = between(go, 8.45, KeeperMotion.ReleaseSeconds)
	s.swallow = swallow
	return state.pose, s
end

return KeeperMotion
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KeeperRig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the pieces of the FieldKeeper: what each hangs on, its pivot and its middle, in studs from the sleeper's HumanoidRootPart, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from FieldKeeper.json (keeper-v5) after hinges.py; do not edit.
-- Public: KeeperRig.Parts (what KeeperMotion.new takes).
return {
	Parts = {
		ArmLeft1 = { parent = "Trunk", pivot = Vector3.new(0.45, 2.95, 1.415), centre = Vector3.new(0.5928, 2.953, 1.2871), along = Vector3.new(0.3507, 0.0097, -0.3134) },
		ArmLeft2 = { parent = "ArmLeft1", pivot = Vector3.new(0.8007, 2.9597, 1.1016), centre = Vector3.new(1.2932, 2.9781, 0.6628), along = Vector3.new(0.9864, -0.039, -0.8954) },
		ArmLeft3 = { parent = "ArmLeft2", pivot = Vector3.new(1.7872, 2.9207, 0.2062), centre = Vector3.new(2.0797, 2.4368, -0.1629), along = Vector3.new(0.5035, -1.0727, -0.7039) },
		ArmLeft4 = { parent = "ArmLeft3", pivot = Vector3.new(2.2907, 1.848, -0.4978), centre = Vector3.new(2.2402, 1.1529, -0.7244), along = Vector3.new(-0.1367, -1.3987, -0.3975) },
		ArmLeft5 = { parent = "ArmLeft4", pivot = Vector3.new(2.154, 0.4493, -0.8953), centre = Vector3.new(2.1568, -0.1697, -0.8636), along = Vector3.new(-0.0079, -1.1988, 0.094) },
		ArmLeft6 = { parent = "ArmLeft5", pivot = Vector3.new(2.1461, -0.7495, -0.8013), centre = Vector3.new(1.9892, -1.1847, -0.7708), along = Vector3.new(-0.3514, -0.7945, 0.0498) },
		ArmLeft7 = { parent = "ArmLeft6", pivot = Vector3.new(1.7948, -1.544, -0.7515), centre = Vector3.new(1.4975, -1.6267, -0.7784), along = Vector3.new(-0.4948, -0.106, -0.0485) },
		ArmRight1 = { parent = "Trunk", pivot = Vector3.new(-0.55, 3.015, 1.38), centre = Vector3.new(-0.6929, 3.0323, 1.267), along = Vector3.new(-0.3509, 0.0447, -0.2767) },
		ArmRight2 = { parent = "ArmRight1", pivot = Vector3.new(-0.9009, 3.0597, 1.1033), centre = Vector3.new(-1.394, 3.1254, 0.7156), along = Vector3.new(-0.9827, 0.0594, -0.8032) },
		ArmRight3 = { parent = "ArmRight2", pivot = Vector3.new(-1.8836, 3.1192, 0.3001), centre = Vector3.new(-2.154, 2.689, -0.1115), along = Vector3.new(-0.4579, -0.9728, -0.7941) },
		ArmRight4 = { parent = "ArmRight3", pivot = Vector3.new(-2.3415, 2.1463, -0.4939), centre = Vector3.new(-2.2916, 1.4593, -0.7004), along = Vector3.new(0.1391, -1.3969, -0.353) },
		ArmRight5 = { parent = "ArmRight4", pivot = Vector3.new(-2.2024, 0.7495, -0.847), centre = Vector3.new(-2.1566, 0.0804, -0.8374), along = Vector3.new(0.1053, -1.2989, 0.0465) },
		ArmRight6 = { parent = "ArmRight5", pivot = Vector3.new(-2.0972, -0.5494, -0.8004), centre = Vector3.new(-1.9332, -0.9852, -0.7723), along = Vector3.new(0.351, -0.7972, 0.0488) },
		ArmRight7 = { parent = "ArmRight6", pivot = Vector3.new(-1.7462, -1.3466, -0.7516), centre = Vector3.new(-1.505, -1.4861, -0.7787), along = Vector3.new(0.3962, -0.2034, -0.0484) },
		Crown = { parent = "Neck", pivot = Vector3.new(-0.2288, 4.6844, 0.6437), centre = Vector3.new(-0.1885, 3.3655, -0.0075) },
		Eye1_1 = { parent = "Head", pivot = Vector3.new(-0.0771, 1.6324, -1.7251), centre = Vector3.new(-0.0869, 1.6624, -1.6473), eye = 1, most = 3, looks = Vector3.new(0.0619, -0.3336, -0.9407) },
		Eye1_2 = { parent = "Eye1_1", pivot = Vector3.new(-0.0868, 1.6861, -1.5528), centre = Vector3.new(-0.0824, 1.6927, -1.5213), eye = 1, most = 6, looks = Vector3.new(0.0619, -0.3336, -0.9407) },
		Eye1_3 = { parent = "Eye1_2", pivot = Vector3.new(-0.0755, 1.7073, -1.4626), centre = Vector3.new(-0.0897, 1.7328, -1.419), eye = 1, most = 6, looks = Vector3.new(0.0619, -0.3336, -0.9407) },
		Eye1_4 = { parent = "Eye1_3", pivot = Vector3.new(-0.1161, 1.7753, -1.3575), centre = Vector3.new(-0.1162, 1.7861, -1.3269), eye = 1, most = 6, looks = Vector3.new(0.0619, -0.3336, -0.9407) },
		Eye2 = { parent = "Head", pivot = Vector3.new(-0.0786, 2.6033, -1.3097), centre = Vector3.new(-0.0708, 2.619, -1.1006), eye = 2, most = 8, looks = Vector3.new(-0.0335, -0.0689, -0.9971) },
		Eye3 = { parent = "Head", pivot = Vector3.new(-0.1206, 1.1189, -1.4572), centre = Vector3.new(-0.1318, 1.2192, -1.3135), eye = 3, most = 8, looks = Vector3.new(0.0667, -0.5721, -0.8175) },
		Eye4 = { parent = "Head", pivot = Vector3.new(-0.5123, 1.4496, -1.4835), centre = Vector3.new(-0.4915, 1.5186, -1.3724), eye = 4, most = 8, looks = Vector3.new(-0.1606, -0.5223, -0.8375) },
		Eye5 = { parent = "Head", pivot = Vector3.new(0.2237, 1.2842, -1.512), centre = Vector3.new(0.2213, 1.3484, -1.4305), eye = 5, most = 8, looks = Vector3.new(0.0241, -0.6143, -0.7887) },
		Fold1 = { parent = "Head", pivot = Vector3.new(-0.0535, 1.3935, -1.2747), centre = Vector3.new(0.1055, 1.3493, -1.4122), shut = Vector3.new(-0.0002, -0.0641, 0.0977) },
		Fold1Hem = { parent = "Fold1Tip", pivot = Vector3.new(-0.05, 0.5335, -1.1284), centre = Vector3.new(-0.0546, 0.5833, -1.1918), shut = Vector3.new(-0.0087, -0.13, 0.4536) },
		Fold1Tip = { parent = "Fold1", pivot = Vector3.new(-0.05, 0.8586, -1.3194), centre = Vector3.new(-0.0414, 0.8354, -1.2039), shut = Vector3.new(-0.0024, -0.1896, 0.3514) },
		Fold2 = { parent = "Head", pivot = Vector3.new(-0.8533, 1.5454, -1.0897), centre = Vector3.new(-0.8673, 1.5173, -1.1734), shut = Vector3.new(0.0047, -0.0335, 0.0167) },
		Fold2Hem = { parent = "Fold2Tip", pivot = Vector3.new(-0.7552, 0.645, -1.1077), centre = Vector3.new(-0.6935, 0.6962, -1.012), shut = Vector3.new(0.3531, -0.1504, 0.4263) },
		Fold2Tip = { parent = "Fold2", pivot = Vector3.new(-0.8968, 0.9511, -1.278), centre = Vector3.new(-0.7824, 1.0449, -1.0432), shut = Vector3.new(0.2766, -0.1178, 0.33) },
		Fold3 = { parent = "Head", pivot = Vector3.new(-1.0302, 2.2584, -0.4592), centre = Vector3.new(-1.0723, 1.701, -0.6298), shut = Vector3.new(0.0151, -0.0136, 0.013) },
		Fold3Hem = { parent = "Fold3Tip", pivot = Vector3.new(-0.885, 0.8666, -0.4952), centre = Vector3.new(-0.8899, 0.8709, -0.4911), shut = Vector3.new(0.4134, -0.0645, 0.1498) },
		Fold3Tip = { parent = "Fold3", pivot = Vector3.new(-0.9718, 1.199, -0.5101), centre = Vector3.new(-0.9759, 1.252, -0.5212), shut = Vector3.new(0.3303, -0.0511, 0.0963) },
		Fold4 = { parent = "Head", pivot = Vector3.new(-0.9622, 2.2613, 0.2735), centre = Vector3.new(-0.9966, 1.85, 0.0383), shut = Vector3.new(0.0322, -0.0128, 0.0005) },
		Fold4Hem = { parent = "Fold4Tip", pivot = Vector3.new(-0.9478, 0.8966, 0.3476), centre = Vector3.new(-0.824, 0.9314, 0.2401), shut = Vector3.new(0.4776, -0.0584, -0.3055) },
		Fold4Tip = { parent = "Fold4", pivot = Vector3.new(-0.8549, 1.2958, 0.294), centre = Vector3.new(-0.8759, 1.3777, 0.2588), shut = Vector3.new(0.2565, -0.0468, -0.1891) },
		Fold5 = { parent = "Head", pivot = Vector3.new(-0.424, 2.2562, 0.6928), centre = Vector3.new(-0.4311, 1.9473, 0.4557), shut = Vector3.new(0.0048, -0.013, -0.0054) },
		Fold5Hem = { parent = "Fold5Tip", pivot = Vector3.new(-0.4814, 0.9044, 0.7161), centre = Vector3.new(-0.3595, 0.9505, 0.6301), shut = Vector3.new(0.2178, -0.0598, -0.4543) },
		Fold5Tip = { parent = "Fold5", pivot = Vector3.new(-0.4478, 1.3205, 0.625), centre = Vector3.new(-0.4312, 1.386, 0.6365), shut = Vector3.new(0.1518, -0.0475, -0.3148) },
		Fold6 = { parent = "Head", pivot = Vector3.new(0.2864, 2.2565, 0.6997), centre = Vector3.new(0.3296, 1.9603, 0.4075), shut = Vector3.new(-0.005, -0.0129, 0.0044) },
		Fold6Hem = { parent = "Fold6Tip", pivot = Vector3.new(0.3839, 0.9027, 0.7227), centre = Vector3.new(0.3041, 0.9532, 0.614), shut = Vector3.new(-0.2195, -0.0598, -0.4378) },
		Fold6Tip = { parent = "Fold6", pivot = Vector3.new(0.3652, 1.3091, 0.6721), centre = Vector3.new(0.3353, 1.3626, 0.6284), shut = Vector3.new(-0.148, -0.0477, -0.3268) },
		Fold7 = { parent = "Head", pivot = Vector3.new(0.8663, 2.2549, 0.2618), centre = Vector3.new(0.8532, 1.836, 0.0325), shut = Vector3.new(-0.0105, -0.0129, 0.0115) },
		Fold7Hem = { parent = "Fold7Tip", pivot = Vector3.new(0.6881, 0.9005, 0.2554), centre = Vector3.new(0.7356, 0.9347, 0.2975), shut = Vector3.new(-0.4297, -0.0597, -0.2714) },
		Fold7Tip = { parent = "Fold7", pivot = Vector3.new(0.7536, 1.289, 0.2932), centre = Vector3.new(0.8143, 1.3511, 0.2754), shut = Vector3.new(-0.3294, -0.046, -0.2303) },
		Fold8 = { parent = "Head", pivot = Vector3.new(0.9334, 2.256, -0.4263), centre = Vector3.new(0.9766, 1.6908, -0.6856), shut = Vector3.new(-0.022, -0.0131, 0.0155) },
		Fold8Hem = { parent = "Fold8Tip", pivot = Vector3.new(0.8668, 0.8631, -0.5092), centre = Vector3.new(0.7964, 0.8796, -0.4573), shut = Vector3.new(-0.4409, -0.062, 0.13) },
		Fold8Tip = { parent = "Fold8", pivot = Vector3.new(1.1926, 1.1609, -0.5652), centre = Vector3.new(0.915, 1.2276, -0.4964), shut = Vector3.new(-0.336, -0.0535, 0.1012) },
		Fold9 = { parent = "Head", pivot = Vector3.new(0.6774, 1.5099, -1.1365), centre = Vector3.new(0.7554, 1.5164, -1.2269), shut = Vector3.new(-0.0088, -0.0354, 0.0227) },
		Fold9Hem = { parent = "Fold9Tip", pivot = Vector3.new(0.5465, 0.6496, -0.977), centre = Vector3.new(0.5502, 0.694, -1.0007), shut = Vector3.new(-0.3053, -0.159, 0.4091) },
		Fold9Tip = { parent = "Fold9", pivot = Vector3.new(0.7257, 0.9507, -1.1925), centre = Vector3.new(0.6654, 1.0292, -1.0443), shut = Vector3.new(-0.272, -0.1089, 0.3204) },
		Grip1Left = { parent = "Trunk", pivot = Vector3.new(0.557, 0.4391, 1.005), centre = Vector3.new(1.4086, 0.7251, 0.7266) },
		Grip1LeftTip = { parent = "Grip1Left", pivot = Vector3.new(2.2, 0.55, 0.35), centre = Vector3.new(1.5297, 0.2676, -0.4874) },
		Grip1Right = { parent = "Trunk", pivot = Vector3.new(-0.5744, 0.4572, 0.9786), centre = Vector3.new(-1.4664, 0.7283, 0.7234) },
		Grip1RightTip = { parent = "Grip1Right", pivot = Vector3.new(-2.2, 0.55, 0.35), centre = Vector3.new(-1.524, 0.2658, -0.4903) },
		Grip2Left = { parent = "Tail", pivot = Vector3.new(0.4952, -0.0472, 0.9245), centre = Vector3.new(1.41, 0.2121, 0.6268) },
		Grip2LeftTip = { parent = "Grip2Left", pivot = Vector3.new(2.2, 0.05, 0.35), centre = Vector3.new(1.5569, -0.2048, -0.4843) },
		Grip2Right = { parent = "Tail", pivot = Vector3.new(-0.5271, -0.0422, 0.8848), centre = Vector3.new(-1.4644, 0.2091, 0.6251) },
		Grip2RightTip = { parent = "Grip2Right", pivot = Vector3.new(-2.2, 0.05, 0.35), centre = Vector3.new(-1.5525, -0.2053, -0.4842) },
		Grip3Left = { parent = "Tail", pivot = Vector3.new(0.4073, -0.561, 0.9239), centre = Vector3.new(1.4036, -0.3333, 0.5757) },
		Grip3LeftTip = { parent = "Grip3Left", pivot = Vector3.new(2.2, -0.45, 0.35), centre = Vector3.new(1.5444, -0.686, -0.4714) },
		Grip3Right = { parent = "Tail", pivot = Vector3.new(-0.4905, -0.5356, 0.8829), centre = Vector3.new(-1.4647, -0.3297, 0.5717) },
		Grip3RightTip = { parent = "Grip3Right", pivot = Vector3.new(-2.2, -0.45, 0.35), centre = Vector3.new(-1.5374, -0.6878, -0.476) },
		Grip4Left = { parent = "Tail", pivot = Vector3.new(0.453, -1.8545, 1.2388), centre = Vector3.new(1.388, -1.9101, 0.8042) },
		Grip4LeftTip = { parent = "Grip4Left", pivot = Vector3.new(2, -2.05, 0.5), centre = Vector3.new(1.3239, -2.0627, -0.2881) },
		Grip4Right = { parent = "Tail", pivot = Vector3.new(-0.4092, -1.8268, 1.2002), centre = Vector3.new(-1.404, -1.894, 0.7986) },
		Grip4RightTip = { parent = "Grip4Right", pivot = Vector3.new(-2, -2.05, 0.5), centre = Vector3.new(-1.3153, -2.0636, -0.2932) },
		HalfLeft = { parent = "Head", pivot = Vector3.new(0.3728, 3.1877, -0.4532), centre = Vector3.new(0.4742, 2.286, -1.5307), axis = Vector3.new(0, -1, 0), open = 88, at = Vector3.new(0.75, 3, -0.46) },
		HalfRight = { parent = "Head", pivot = Vector3.new(-0.4668, 3.1968, -0.4297), centre = Vector3.new(-0.7718, 2.2962, -1.4995), axis = Vector3.new(0, 1, 0), open = 88, at = Vector3.new(-0.75, 3, -0.46) },
		Head = { parent = "Crown", pivot = Vector3.new(-0.0545, 2.5891, -0.4759), centre = Vector3.new(-0.0896, 1.925, -1.0187) },
		Light1 = { parent = "Eye1_4", pivot = Vector3.new(-0.1151, 1.7883, -1.3205), centre = Vector3.new(-0.1176, 1.8015, -1.2832), light = 1, rise = Vector3.new(0.0024, -0.0132, -0.0371) },
		Light2 = { parent = "Eye2", pivot = Vector3.new(-0.0618, 2.6195, -0.9537), centre = Vector3.new(-0.0607, 2.6216, -0.9221), light = 2, rise = Vector3.new(-0.0011, -0.0022, -0.0314) },
		Light3 = { parent = "Eye3", pivot = Vector3.new(-0.1378, 1.2861, -1.2137), centre = Vector3.new(-0.1403, 1.302, -1.1899), light = 3, rise = Vector3.new(0.0019, -0.0164, -0.0234) },
		Light4 = { parent = "Eye4", pivot = Vector3.new(-0.4783, 1.5747, -1.298), centre = Vector3.new(-0.4765, 1.5832, -1.2849), light = 4, rise = Vector3.new(-0.0025, -0.0082, -0.0131) },
		Light5 = { parent = "Eye5", pivot = Vector3.new(0.224, 1.3897, -1.3736), centre = Vector3.new(0.223, 1.4, -1.3599), light = 5, rise = Vector3.new(0.0004, -0.0105, -0.0134) },
		Neck = { parent = "Trunk", pivot = Vector3.new(-0.1532, 3.2484, 2.1928), centre = Vector3.new(-0.3585, 4.4322, 1.4053) },
		Plate1 = { parent = "Tail", pivot = Vector3.new(-0.0501, 0.1796, 1.674), centre = Vector3.new(-0.0771, -1.2344, 1.5524), hinge = Vector3.new(-1, 0.009, 0.0022) },
		Plate2 = { parent = "Trunk", pivot = Vector3.new(-0.0772, 1.6783, 2.2718), centre = Vector3.new(-0.0986, 0.2316, 1.5866), hinge = Vector3.new(-0.9989, -0.042, -0.0184) },
		Plate3Left = { parent = "Trunk", pivot = Vector3.new(0.8325, 3.4689, 2.5442), centre = Vector3.new(0.8976, 1.688, 1.9169), hinge = Vector3.new(-0.7445, 0.0608, 0.6649) },
		Plate3Mid = { parent = "Trunk", pivot = Vector3.new(-0.2016, 3.4537, 2.793), centre = Vector3.new(-0.1475, 1.5348, 2.4198), hinge = Vector3.new(-0.9983, -0.0584, 0.0087) },
		Plate3Right = { parent = "Trunk", pivot = Vector3.new(-1.5032, 3.3281, 2.5258), centre = Vector3.new(-1.1874, 1.5663, 1.8741), hinge = Vector3.new(-0.7964, -0.1374, -0.589) },
		Plate4Left = { parent = "Neck", pivot = Vector3.new(0.6235, 5.1841, 2.0768), centre = Vector3.new(0.7338, 3.4909, 2.5591), hinge = Vector3.new(-0.9278, 0.2904, 0.2341) },
		Plate4Right = { parent = "Neck", pivot = Vector3.new(-1.6135, 5.0775, 2.0967), centre = Vector3.new(-1.4176, 3.3561, 2.5486), hinge = Vector3.new(-0.9233, -0.3342, -0.189) },
		Plate5Left = { parent = "Neck", pivot = Vector3.new(0.8483, 5.1318, 0.3111), centre = Vector3.new(1.302, 4.6932, 1.8203), hinge = Vector3.new(-0.683, 0.6028, -0.4126) },
		Plate5Mid = { parent = "Neck", pivot = Vector3.new(-0.2668, 5.4034, 0.0791), centre = Vector3.new(-0.4322, 5.2308, 2.34), hinge = Vector3.new(-0.9992, -0.0166, -0.0352) },
		Plate5Right = { parent = "Neck", pivot = Vector3.new(-1.7508, 5.0556, 0.2423), centre = Vector3.new(-2.2882, 4.6044, 1.9375), hinge = Vector3.new(-0.7748, -0.5481, 0.315) },
		Plate6Left = { parent = "Crown", pivot = Vector3.new(0.4683, 3.9034, -0.792), centre = Vector3.new(0.6733, 5.074, 0.2633), hinge = Vector3.new(-0.9025, -0.0308, -0.4297) },
		Plate6Right = { parent = "Crown", pivot = Vector3.new(-1.1086, 3.7433, -0.7687), centre = Vector3.new(-1.5029, 5.0239, 0.2046), hinge = Vector3.new(-0.9049, -0.1471, 0.3995) },
		Plate7Left = { parent = "Crown", pivot = Vector3.new(0.6495, 2.8838, -0.6943), centre = Vector3.new(0.972, 3.9781, -0.2785), hinge = Vector3.new(-0.6864, -0.2081, -0.6968) },
		Plate7Mid = { parent = "Crown", pivot = Vector3.new(-0.0915, 2.8207, -0.9074), centre = Vector3.new(-0.2459, 3.9418, -0.972), hinge = Vector3.new(-0.9985, -0.0534, -0.0113) },
		Plate7Right = { parent = "Crown", pivot = Vector3.new(-1.0846, 2.7959, -0.6782), centre = Vector3.new(-1.6774, 3.732, -0.3392), hinge = Vector3.new(-0.7972, 0.1097, 0.5937) },
		Root = { pivot = Vector3.new(-0, 0, 0), centre = Vector3.new(-0, 0, 0) },
		Spare1Left = { parent = "Trunk", pivot = Vector3.new(0.4724, 1.4954, 1.2874), centre = Vector3.new(1.951, 1.7308, 0.8853) },
		Spare1Right = { parent = "Trunk", pivot = Vector3.new(-0.596, 1.6347, 1.3175), centre = Vector3.new(-2.1815, 1.8326, 0.8947) },
		Spare2Left = { parent = "Trunk", pivot = Vector3.new(0.5593, 2.4869, 1.6739), centre = Vector3.new(2.2764, 2.7944, 0.9492) },
		Spare2Right = { parent = "Trunk", pivot = Vector3.new(-0.6243, 2.6048, 1.7237), centre = Vector3.new(-2.5299, 2.8643, 0.9489) },
		Swell2Left = { parent = "Trunk", pivot = Vector3.new(-0.8003, 0.9551, 1.5406), centre = Vector3.new(-0.8678, 0.9087, 1.4988) },
		Swell2Right = { parent = "Trunk", pivot = Vector3.new(0.7063, 0.9679, 1.5445), centre = Vector3.new(0.7043, 0.9098, 1.4468) },
		Swell2Under = { parent = "Trunk", pivot = Vector3.new(-0.047, 1.0519, 1.2482), centre = Vector3.new(-0.0836, 0.9028, 1.1315) },
		Swell3Left = { parent = "Trunk", pivot = Vector3.new(-0.9964, 2.4959, 2.119), centre = Vector3.new(-1.2, 2.4759, 1.9895) },
		Swell3Right = { parent = "Trunk", pivot = Vector3.new(0.7679, 2.5856, 2.1392), centre = Vector3.new(0.8579, 2.5882, 1.9541) },
		Swell3Under = { parent = "Trunk", pivot = Vector3.new(-0.1142, 2.6208, 1.774), centre = Vector3.new(-0.0816, 2.4502, 1.6312) },
		Swell4Left = { parent = "Neck", pivot = Vector3.new(-1.303, 3.9695, 2.0835), centre = Vector3.new(-1.8622, 3.8428, 1.9178) },
		Swell4Right = { parent = "Neck", pivot = Vector3.new(0.906, 4.076, 2.0397), centre = Vector3.new(1.1618, 3.9706, 1.7907) },
		Swell4Under = { parent = "Neck", pivot = Vector3.new(-0.1985, 3.8315, 1.5962), centre = Vector3.new(-0.2114, 3.7131, 1.5937) },
		Swell5Left = { parent = "Neck", pivot = Vector3.new(-1.4316, 4.8035, 1.1729), centre = Vector3.new(-2.0971, 4.502, 1.127) },
		Swell5Right = { parent = "Neck", pivot = Vector3.new(0.9517, 4.8029, 1.1789), centre = Vector3.new(1.2083, 4.5264, 1.1346) },
		Swell5Under = { parent = "Neck", pivot = Vector3.new(-0.24, 4.197, 1.111), centre = Vector3.new(-0.4361, 4.1928, 1.1416) },
		Swell6Left = { parent = "Crown", pivot = Vector3.new(-1.0555, 4.2372, 0.0591), centre = Vector3.new(-1.6835, 4.0168, 0.1303) },
		Swell6Right = { parent = "Crown", pivot = Vector3.new(0.667, 4.347, 0.1422), centre = Vector3.new(1.0135, 4.1798, 0.2976) },
		Swell6Under = { parent = "Crown", pivot = Vector3.new(-0.1943, 3.9638, 0.5344), centre = Vector3.new(-0.2062, 3.8458, 0.5179) },
		Swell7Left = { parent = "Crown", pivot = Vector3.new(-0.8922, 3.183, -0.2358), centre = Vector3.new(-1.2874, 3.3042, -0.2) },
		Swell7Right = { parent = "Crown", pivot = Vector3.new(0.7095, 3.2979, -0.2131), centre = Vector3.new(0.8275, 3.4341, -0.0806) },
		Swell7Under = { parent = "Crown", pivot = Vector3.new(-0.0914, 3.1424, 0.273), centre = Vector3.new(-0.1121, 3.1792, 0.317) },
		Tail = { parent = "Trunk", pivot = Vector3.new(-0.0515, 0.089, 1.3046), centre = Vector3.new(-0.0299, -1.1227, 1.4338) },
		TailEnd = { parent = "Tail", pivot = Vector3.new(0.0938, -2.2056, 2.0031), centre = Vector3.new(0.2213, -2.6363, 2.9197) },
		Trunk = { parent = "Root", pivot = Vector3.new(-0.0689, 1.679, 1.8036), centre = Vector3.new(-0.1467, 1.8205, 1.769) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number?, at: Vector3? } },
}
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.KeeperAttacks', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the FieldKeeper's three attacks as CombatServer fights them: numbers, frames, and what the long arms touch.
-- Dependencies: KeeperMotion (the same motion the players see), KeeperRig (measured pieces), Kinematics, WeaponData.KeeperTendrils (numbers).
-- Public: KeeperAttacks.start(kind, last?) -> Attack; KeeperAttacks.touch(id, from, to, root, q0, q1, radius, scale?) -> frame?.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics")) :: any
local MOTION = require(ReplicatedStorage:WaitForChild("KeeperMotion")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData")) :: any

local CFG = {
	FPS = 60,
	Sample = 0.5, -- frames between two looks at the arms; the tip moves under 1.5 studs in that time
	From = 3, -- the first two pieces of an arm hang beside the body and wound nobody
	Thick = 0.3, -- studs, half an arm
	Aside = { Embrace = math.rad(20) }, -- how far it turns off its target before the attack
	FreeAfter = 14, -- frames after the last hit frame until it may turn and walk again
}

export type Attack = { id: string, kind: string, atk: any, move: any, clip: any, aside: number? }

local KeeperAttacks = {}
local motion = MOTION.new(RIG.Parts)
local made: { [string]: Attack } = {}
local lines: { [string]: { [number]: { { Vector3 } } } } = {}

local function build(id: string): Attack
	local n = WEAPONS.KeeperTendrils.Attacks[id]
	local m = MOTION.Moves[id]
	local from, to = m.hit[1], m.hit[2]
	return {
		id = id, kind = n.kind, aside = CFG.Aside[id],
		-- the fields every attack of the game has (Movesets.attackOf)
		atk = {
			Damage = n.damage, Poise = n.poise, Cost = 0, Stun = n.stun, Knockback = n.knockback, Lift = 0,
			Windup = from / CFG.FPS, Active = (to - from) / CFG.FPS, Recovery = (m.frames - to) / CFG.FPS,
			HyperArmor = n.armor == true, Zone = "mid", Kind = n.kind, Move = id, Anim = { id }, Range = 8, Cone = 0.35,
		},
		move = { id = id, kind = n.kind, type = "blunt", armor = n.armor, zone = "mid" },
		clip = { len = m.frames, startup = from, recovery = m.frames - to,
			marks = { HitStart = from, HitEnd = to, Cancel = math.min(to + CFG.FreeAfter, m.frames) } },
	}
end

-- The attack for an input ("Light" or "Heavy"); two lights never repeat themselves.
function KeeperAttacks.start(kind: string, last: string?): Attack
	local id = if kind == "Heavy" then "Embrace" elseif last == "Lash" then "Sweep" elseif last == "Sweep" then "Lash"
		elseif math.random() < 0.5 then "Lash" else "Sweep"
	local attack = made[id] or build(id)
	made[id] = attack
	return attack
end

-- Where the arms are at a sample; the same for every Keeper, so worked out once.
local function armsAt(id: string, sample: number): { { Vector3 } }
	local of = lines[id] or {}
	lines[id] = of
	local found = of[sample]
	if not found then
		found = MOTION.reach(motion, id, sample * CFG.Sample, CFG.From)
		of[sample] = found
	end
	return found
end

-- The first frame between `from` and `to` at which an arm meets the capsule q0 q1 (world), or nil.
function KeeperAttacks.touch(id: string, from: number, to: number, root: CFrame, q0: Vector3, q1: Vector3, radius: number, scale: number?): number?
	local size = scale or 1
	local a, b = root:PointToObjectSpace(q0) / size, root:PointToObjectSpace(q1) / size
	local near = radius / size + CFG.Thick
	for sample = math.floor(from / CFG.Sample), math.floor(to / CFG.Sample) do
		for _, line in armsAt(id, sample) do
			for i = 1, #line - 1 do
				if KIN.segDist(line[i], line[i + 1], a, b) <= near then return math.clamp(sample * CFG.Sample, from, to) end
			end
		end
	end
	return nil
end

return KeeperAttacks
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.KeeperClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: moves every FieldKeeper this player can see: the creature's pieces and the sleeper under it. Looks only.
-- Dependencies: KeeperMotion (the motion), KeeperRig (the bones), CreatureMeshes (its meshes), CharacterLayers (holds the sleeper), QualityService, ElysiumTheme, AnimConfig (sounds),
--   the tag KeeperBody on the creature's model inside the sleeper's rig (CreatureVisuals.attach: skinned meshes in up to three details), the rig's attribute KeeperState, CombatRemote "Swing", "SwingCancel", "Hit", "React".
-- Public: none.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local MOTION = require(ReplicatedStorage:WaitForChild("KeeperMotion")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KeeperRig")) :: any
local MESHES = require(ReplicatedStorage:WaitForChild("CreatureMeshes")) :: any
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any
local THEME = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local SOUNDS = (require(ReplicatedStorage:WaitForChild("AnimConfig")) :: any).Sounds

local CFG = {
	Tag = "KeeperBody",
	Far = 140, -- studs from the camera; beyond it nothing moves
	Near = 60, -- closer than this it moves every frame, further away at FarHz
	FarHz = 20,
	-- per quality level: updates a second close by (the motion itself, and so every warning, stays)
	NearHz = { [0] = 30, [1] = 45, [2] = 240, [3] = 240 },
	Behind = 25, -- studs: a body out of view still moves when it is this close
	LookFrom = 80, -- its eye follows the nearest player within this range
	Walk = 3, -- studs a second from which the sleeper's legs are its own
	-- while it backs away into the dark: a light behind it that catches the edge of the shell (not on Lowest)
	Rim = { At = Vector3.new(0.6, 6.6, 5), Color = THEME.Color.Tide, Brightness = 6, Range = 9.5, From = 0.05 },
	Unseen = 0.25, -- seconds without CombatClient posing the sleeper before this script does it
}

type Swing = { id: string, t0: number, rate: number, sounded: boolean, stopFrame: number, stopUntil: number }
type Body = {
	model: Model, rig: Model, root: BasePart, chest: BasePart, rest: CFrame, state: any,
	meshes: any, joints: { [string]: Motor6D },
	puppet: any, legs: number, waited: number, swing: Swing?, hurt: boolean, sound: Sound?, rim: PointLight?,
}

local bodies: { [Model]: Body } = {}
local byRig: { [Model]: Body } = {}

---------------------------------------------------------------------------
-- Finding a body
---------------------------------------------------------------------------
local function drop(model: Model)
	local body = bodies[model]
	if not body then return end
	bodies[model] = nil
	if byRig[body.rig] == body then byRig[body.rig] = nil end
	MESHES.drop(body.meshes)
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
		state = MOTION.new(RIG.Parts), meshes = MESHES.new(model, RIG.Parts), joints = {},
		puppet = { angles = {}, drop = 0, legs = 1, seen = 0 }, legs = 1, waited = 0, swing = nil, hurt = false, sound = nil, rim = nil,
	}
	for key, j in ANIM.Joints do
		local part = rig:FindFirstChild(j[1])
		local joint = part and part:FindFirstChild(j[2])
		if joint and joint:IsA("Motor6D") then body.joints[key] = joint end
	end
	bodies[model] = body
	byRig[rig] = body
	LAYERS.get(rig).puppet = body.puppet
end

---------------------------------------------------------------------------
-- One body, one update
---------------------------------------------------------------------------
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

-- Only while it lets go: the meshes turn dark, then go.
local function show(body: Body, dark: number, fade: number, trunk: CFrame?)
	MESHES.tint(body.meshes, dark)
	MESHES.fade(body.meshes, fade)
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
	local head = nearestHead(root.Position)
	local pose, s = MOTION.update(body.state, dt, {
		mode = if type(mode) == "string" then mode else "still",
		look = if head then root.CFrame:PointToObjectSpace(head) else nil,
		move = move, frame = frame, hurt = body.hurt,
		torso = root.CFrame:Inverse() * body.chest.CFrame * body.rest,
	})
	body.hurt = false
	MESHES.pose(body.meshes, pose)

	-- the sleeper: its legs are its own while it is walked about
	local v = root.AssemblyLinearVelocity
	local walking = mode == "fighting" and math.clamp(math.sqrt(v.X * v.X + v.Z * v.Z) / CFG.Walk, 0, 1) or 0
	body.legs += (1 - walking - body.legs) * (1 - math.exp(-10 * dt))
	local puppet = body.puppet
	puppet.angles, puppet.drop, puppet.legs = s, s.drop, body.legs
	if now - puppet.seen > CFG.Unseen then
		for key, joint in body.joints do joint.Transform = LAYERS.hold(puppet, key, joint, CFrame.identity) end
	end
	show(body, s.dark, s.fade, pose.Trunk)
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
		MESHES.choose(body.meshes, dist)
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
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.CombatServer', hunks = { { [=[
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
]=], [=[
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local TENDRILS = require(ReplicatedStorage:WaitForChild("KeeperAttacks")) -- [ElysiumKeeper]
]=] }, { [=[
local function stun(f, duration, tell, reaction, dir)
]=], [=[
local function stun(f, duration, tell, reaction, dir)
	if f.state == "dead" then return end -- the blow that broke the guard also ended the fight
]=] }, { [=[

-- [ElysiumSkills] attacker and attack go along for skill scaling, shields and XP.
]=], [=[

-- A fighter that yields (SpawnDummy opts.yields) is out of the fight at 0 health:
-- not downed, not executed, no death; whoever spawned it plays the ending and removes it.
local function yield(f)
	cancelSwing(f, "hit")
	f.blocking, f.parryAt, f.dash, f.buffered, f.stateUntil, f.stateNext = false, nil, nil, nil, nil, nil
	f.hum.Health = 1
	f.hum:MoveTo(f.root.Position)
	setState(f, "dead")
	setTell(f, nil)
	updateSpeed(f)
	f.char:SetAttribute("Yielded", true)
end

-- [ElysiumSkills] attacker and attack go along for skill scaling, shields and XP.
]=] }, { [=[
			elseif target.state ~= "downed" then
				down(target)
]=], [=[
			elseif target.state ~= "downed" and target.state ~= "dead" then
				if target.yields then yield(target) else down(target) end
]=] }, { [=[
		LIMBS.hit(target.char, attacker.char, atk, lk, 1, true) -- [ElysiumFight]
]=], [=[
		if not target.unhurt then LIMBS.hit(target.char, attacker.char, atk, lk, 1, true) end -- [ElysiumFight]
]=] }, { [=[
	local region = LIMBS.hit(target.char, attacker.char, atk, lk, 1, false) -- [ElysiumFight]
]=], [=[
	local region = target.unhurt and "Torso" or LIMBS.hit(target.char, attacker.char, atk, lk, 1, false) -- [ElysiumFight]
]=] }, { [=[
		elseif move and move.knockdown then
]=], [=[
		elseif move and move.knockdown and not target.noKnockdown then
]=] }, { [=[
		elseif HEAVY_KIND[kind] or kind == "sprint" then
]=], [=[
		elseif HEAVY_KIND[kind] or kind == "sprint" or (move and move.knockdown) then
]=] }, { [=[
	local s = target.scale or 1
]=], [=[
	local s = target.scale or 1
	local body = target.hitBody
	if body then -- a body larger than its rig (SpawnDummy opts.hit)
		local mid = pos - target.root.CFrame.LookVector * body.back
		return mid - Vector3.new(0, body.below, 0), mid + Vector3.new(0, body.above, 0), body.radius
	end
]=] }, { [=[
	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
]=], [=[
	local rewind = math.min(pingOf(f) + (f.player and ACFG.Net.InterpDelay or 0), ACFG.Net.MaxRewind)
	if a.creature then -- [ElysiumKeeper] its arms, not a blade
		for _, target in ipairs(cands) do
			local q0, q1, radius = capsuleOf(target, rewind > 0.001 and posAt(target, t - rewind) or target.root.Position)
			local fr = TENDRILS.touch(a.creature, f0, f1, rootCF, q0, q1, radius, f.scale)
			if fr then queueHit(f, target, a, fr) end
			if f.atk ~= a then return end -- parried
		end
		return
	end
]=] }, { [=[

function attack(f, kind)
]=], [=[

-- [ElysiumKeeper] the FieldKeeper: its own three attacks (KeeperAttacks), then the same steps as every other
local function creatureAttack(f, kind)
	local c = TENDRILS.start(kind, f.lastCreatureMove)
	f.lastCreatureMove = c.id
	if c.aside and not f.player then -- both arms pass beside someone straight ahead: it turns a little, so that one meets them
		f.root.CFrame *= CFrame.Angles(0, if math.random() < 0.5 then c.aside else -c.aside, 0)
	end
	f.atk = { creature = c.id, move = c.move, clip = c.clip, atk = c.atk, kind = c.kind, slot = kind, wdef = WEAPONS[f.weapon],
		t0 = now(), rate = 1, hits = {}, lastFrame = 0, dmgMul = 1, charge = 0 }
	f.lastAttackAt = f.atk.t0
	setState(f, "windup")
	setTell(f, legacyKind(c.kind), c.atk.Windup)
	updateSpeed(f)
	send("Swing", f.char, f.weapon, legacyKind(c.kind), 1, c.atk.Windup, c.atk.Recovery, { creature = c.id, rate = 1 })
	return true
end

function attack(f, kind)
]=] }, { [=[
	local wdef = styledWeapon(f)
]=], [=[
	local wdef = styledWeapon(f)
	if wdef and wdef.Creature then return creatureAttack(f, kind) end -- [ElysiumKeeper]
]=] }, { [=[
	if not WEAPONS[name] or f.state ~= "idle" or f.blocking or name == f.weapon then return end
]=], [=[
	if not WEAPONS[name] or WEAPONS[name].Creature or f.state ~= "idle" or f.blocking or name == f.weapon then return end
]=] }, { [=[
	if not f or not WEAPONS[name] then return false end
]=], [=[
	if not f or not WEAPONS[name] or WEAPONS[name].Creature then return false end
]=] }, { [=[
	f.build = opts.build
]=], [=[
	f.build = opts.build
	f.noKnockdown = opts.knockdown == false
	f.yields = opts.yields == true
	if opts.hit then
		f.unhurt = true -- blows land on the creature: the body it sits on takes no wounds
		f.hitBody = { radius = opts.hit.radius or 1.35, below = opts.hit.below or 2.7, above = opts.hit.above or 2.2, back = opts.hit.back or 0 }
	end
]=] }, { [=[
						local roll = math.random()
]=], [=[
						local roll = math.random()
						local beast = WEAPONS[f.weapon].Creature -- [ElysiumKeeper] no guard, one attack at a time
						if beast then roll *= 0.7 end
]=] }, { [=[
							local hits = math.random() < 0.5 and styledWeapon(f).Chain or math.random(1, 3)
]=], [=[
							local hits = beast and 1 or math.random() < 0.5 and styledWeapon(f).Chain or math.random(1, 3)
]=] }, { [=[
--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false }) -> model
]=], [=[
--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false,
--     knockdown = false,  -- blows that would floor it only stagger it
--     yields = true,      -- at 0 health it leaves the fight unharmed (attribute Yielded) instead of being downed
--     hit = { radius = 1.8, below = 2.7, above = 5.2, back = 0.8 },  -- its body for blades, studs from the HumanoidRootPart
--   }) -> model
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.WeaponData', hunks = { { [=[
		Damage = 4, Poise = 8, HeavyDamage = 11, HeavyPoise = 22, HeavyCost = 10, FinisherPoise = 14, Stun = 0.55, Tag = { STR = 60, DEX = 40 } },
]=], [=[
		Damage = 4, Poise = 8, HeavyDamage = 11, HeavyPoise = 22, HeavyCost = 10, FinisherPoise = 14, Stun = 0.55, Tag = { STR = 60, DEX = 40 } },

	-- [ElysiumKeeper] The long arms of the FieldKeeper. Creature: nobody can hold it, it is no item and in no list. No moveset:
	-- its motion is KeeperMotion, its hits KeeperAttacks. Numbers are a first proposal, not tuned in a fight.
	KeeperTendrils = { Name = "Long arms", Class = "creature", Carry = "none", NoModel = true, Creature = true, Id = "KeeperTendrils",
		Reach = 3.3, Butt = 0, EdgeMode = "blunt", Edge = Z, WalkSpeed = 8, ParryBonus = 0, Chain = 1, Tag = {},
		Damage = 11, Poise = 16, HeavyDamage = 20, HeavyPoise = 45, Stun = 0.65,
		Attacks = {
			Lash = { kind = "light", damage = 11, poise = 16, stun = 0.65 }, -- straight out
			Sweep = { kind = "light", damage = 9, poise = 20, stun = 0.65 }, -- round at hip height
			Embrace = { kind = "heavy", damage = 20, poise = 45, stun = 0.75, knockback = 30, armor = true }, -- both arms; light blows do not stop it
		} },
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.CharacterLayers', hunks = { { [=[
--             Kept apart from add and drop, which ConditionClient rebuilds every frame
]=], [=[
--             Kept apart from add and drop, which ConditionClient rebuilds every frame
--   puppet    [ElysiumKeeper] the whole body held by something else (KeeperClient): s.puppet = { angles = {[key] = {x, y, z}},
--             drop, legs = 0..1 (how much of the legs it holds; the rest walks) }. Wins over every other layer
]=] }, { [=[

-- Called by CombatClient for each joint after it has built  movement * combat.
]=], [=[

-- [ElysiumKeeper] A joint of a body that is held (see puppet above).
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
function L.hold(puppet, key, joint, cf)
	local held = ANIM.toJoint(joint, puppet.angles[key] or { 0, 0, 0 })
	if LEGS[key] then return cf:Lerp(held, puppet.legs) end
	if key == "R" then return ANIM.offset(joint, Vector3.new(0, -puppet.drop, 0)) * held end
	return held
end

-- Called by CombatClient for each joint after it has built  movement * combat.
]=] }, { [=[
	if not s then return cf end
]=], [=[
	if not s then return cf end
	local puppet = s.puppet
	if puppet then -- [ElysiumKeeper]
		puppet.seen = os.clock()
		return L.hold(puppet, key, joint, cf)
	end
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("KeeperInstallBackup") or Instance.new("Folder")
backup.Name = "KeeperInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("KeeperInstallReport") or Instance.new("StringValue")
rv.Name = "KeeperInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[KeeperInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

