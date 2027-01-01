--!strict
-- Purpose: how the feral Drake looks at a moment on this client: walk, look, tails, his moves from the clips, the light of whoever leads, and the snow that trembles before his tail comes.
-- Dependencies: DrakeRig, DrakeLiving (what he does between his moves), DrakeData, DrakeClips, CreatureClips, CreatureDust, ObjectPool, QualityService. CreaturePoses.Drake is this.
-- Public: Parts, new(seed), update(body, dt, since) -> pose, origin, nil, dark, fade; show(...), drop(body): as CreaturePoses describes them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RIG = require(ReplicatedStorage:WaitForChild("DrakeRig")) :: any
local LIFE = require(ReplicatedStorage:WaitForChild("DrakeLiving")) :: any
local DRAKE = require(ReplicatedStorage:WaitForChild("DrakeData")) :: any
local BOOK = require(ReplicatedStorage:WaitForChild("DrakeClips")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local DUST = require(ReplicatedStorage:WaitForChild("CreatureDust")) :: any
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local EARTH = ReplicatedStorage:FindFirstChild("BoulderDust") -- the boulder crabs' dust, if the place has it
local EARTH_ = if EARTH then require(EARTH) :: any else nil

local CFG = {
	Treads = { [0] = 4, 6, 8, 10, Wide = { 5.4, 6.2 }, Rim = { [0] = 0, 4, 6, 7 }, Seconds = 11, Puff = 0.42, Dark = 0.22 }, -- hollows his paws leave at once, per quality level; studs, lumps of snow pushed up round each, how long they stay, how strong the puff, how much darker than the ground
	Ease = { Move = 0.3, Rest = 0.45 }, -- seconds into a move, and back out of it
	Follow = 5, -- how fast the walk follows how fast he goes
	Sets = { Off = 2.4, Down = 2, At = { 14 / 162, 95 / 162 } }, -- how fast he goes over into the walk and out of it, shares a second; where in the walk his first step begins, left or right paw: his others stand there as they do at rest
	Full = 4, Turning = 26, -- studs a second from which on he walks with his whole weight; studs from his middle to his feet, for steps on the spot
	Aim = 0.2, -- radians his gaze goes lower than his neck points, to look at you and not over you
	Efforts = { strike = 1, roar = 0.6, flinch = 0.8, shift = 0.4 }, -- how much out of breath each leaves him
	Tails = { Rest = 0.82, Effort = 0.45, Drift = 0.14 }, -- how fast his tails go about, against the film: at rest, more after a blow, and never quite evenly
	Warm = 0.9, Cool = 0.6, -- seconds in which the light in him grows and goes
	Heap = 24, Sigh = 9, -- studs round him that the snow flies up as he falls, and that his last breath runs over it
	Last = 0.8, -- how brightly each of the four burns before it goes out
	Rest = 0.3, Angry = 0.45, Own = 0.55, Cover = 0.85, -- how brightly whoever leads shines when nothing happens, and how much more when his mood is angry; his own two eyes; how much of the painted eye the full light hides
	Clods = { [0] = 10, 18, 30, 42 }, Clod = 0.7, Hop = 0.9, -- pieces of trembling snow per quality level, their size and how high they hop, studs
	Dead = 0.3, -- how much darker he is once the light has left him
	Far = 200, -- studs from which on no snow trembles
}
local MOUTH = { "Hips", "Waist", "Rib", "Chest", "Neck1", "Neck2", "Neck3", "Neck4", "Neck5", "Neck6", "Head", "Jaw" }
-- the clip that belongs to a mode; a strike has its own in the attribute Move
local PLAYS = { roar = "Roar", shift = "Shift", flinch = "Flinch", stunned = "Flinch", dying = "Death" }

local DrakePoses = { Parts = RIG.Parts }

function DrakePoses.new(seed: number): any
	return {
		pose = {}, mix = CLIPS.mix(), seed = seed, tails = seed * 137 % BOOK.Frames.Tails, steps = 0, life = LIFE.new(seed), sense = { speed = 0, turn = 0, walk = 0, effort = 0 },
		glow = { Red = 0, Blue = 0, Green = 0, Ochre = 0 }, clip = nil, at = nil,
	}
end

-- Where he stands: under his root, or on the path of the clip that carries him.
local function origin(body: any, clip: string?, since: number): CFrame
	local model = body.model
	local from, to = model:GetAttribute("From"), model:GetAttribute("To")
	local path = clip and BOOK.Paths[clip]
	if path and typeof(from) == "CFrame" and typeof(to) == "CFrame" then
		local by = DRAKE.Fits[clip]
		local low = (to.Y - from.Y) * math.clamp(since * 60 / BOOK.Frames[clip], 0, 1)
		return from * CLIPS.place(path, since * 60, if by then CLIPS.fitted(path, by.by, from, to) else nil) + Vector3.new(0, low, 0)
	end
	return body.root.CFrame * CFrame.new(0, -body.lift, 0)
end

-- His mouth, seen from the spot on the ground under him.
local function mouth(pose: { [string]: CFrame }): CFrame
	local parts, cf, before = RIG.Parts, CFrame.identity, Vector3.zero
	for _, name in MOUTH do
		local pivot = parts[name].pivot
		cf = cf * CFrame.new(pivot - before) * (pose[name] or CFrame.identity)
		before = pivot
	end
	return cf * RIG.Mouth
end

function DrakePoses.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?)
	local own, state, model = body.own, body.state, body.model
	local mode, at = model:GetAttribute("Mode") :: string, model:GetAttribute("At")
	local dying = body.hum.Health <= 0
	local clip: string? = if dying then PLAYS.dying elseif mode == "strike" then model:GetAttribute("Move") else PLAYS[mode]
	if clip and since * 60 >= BOOK.Frames[clip] and not dying then clip = nil end
	local key = clip and at
	if clip ~= state.clip or key ~= state.at then
		CLIPS.start(state.mix, if clip then CFG.Ease.Move else CFG.Ease.Rest)
		state.clip, state.at = clip, key
	end
	local only = own.only
	local pose = state.pose
	local place = origin(body, clip, since)

	-- how fast he goes and turns, from where he is drawn
	local was = own.place
	local moved = was and was:ToObjectSpace(place)
	if was and dt > 0 and not clip then
		local way = was:PointToObjectSpace(place.Position)
		local _, about = was:ToObjectSpace(place):ToEulerAnglesYXZ()
		local ease = 1 - math.exp(-CFG.Follow * dt)
		own.speed += (math.clamp(-way.Z / dt, -20, 40) - own.speed) * ease
		own.turn += (math.clamp(about / dt, -3, 3) - own.turn) * ease
	else
		own.speed, own.turn = own.speed or 0, own.turn or 0
	end
	own.place = place
	local pace = if own.speed < -0.5 then own.speed else own.speed + math.abs(own.turn) * CFG.Turning * 0.5
	state.steps = (state.steps + pace * dt / DRAKE.Stride) % 1

	local walk = 0
	if clip then
		BOOK.Book:sample(clip, math.min(since * 60, BOOK.Frames[clip] - 1), pose, only) -- a dead one keeps his last picture
	else
		-- standing and walking, by how fast he goes
		walk = math.clamp(math.abs(pace) / CFG.Full, 0, 1)
		own.walk = math.clamp(walk, (own.walk or walk) - CFG.Sets.Down * dt, (own.walk or walk) + CFG.Sets.Off * dt)
		walk = own.walk
		walk = walk * walk * (3 - 2 * walk)
		if walk <= 0.001 then state.steps = CFG.Sets.At[if state.life.sway[1] > 0 then 1 else 2] end
		if walk > 0.001 then BOOK.Book:sample("Walk", state.steps * BOOK.Frames.Walk, pose, only) end
		if walk < 0.999 then
			local stand = own.stand or {}
			own.stand = stand
			BOOK.Book:sample("Stand", 0, stand, only)
			for name, cf in stand do pose[name] = if walk > 0.001 then cf:Lerp(pose[name], walk) else cf end
		end
		local T = CFG.Tails
		local rate = T.Rest + T.Effort * state.life.effort + T.Drift * (math.sin(state.life.t * 0.31 + state.seed) + math.sin(state.life.t * 0.83 + 2 * state.seed)) * 0.5
		state.tails = (state.tails + dt * 60 * rate) % BOOK.Frames.Tails
		BOOK.Book:sample("Tails", state.tails, pose, only)
	end

	-- he lives on under every clip, and shows it when none has the word
	local sense = state.sense
	local head = body.prey and body.prey:FindFirstChild("Head")
	sense.yaw, sense.pitch, sense.lead = nil, nil, model:GetAttribute("Lead")
	if head then
		local to = place:PointToObjectSpace(head.Position) - RIG.Parts.Neck1.pivot
		sense.yaw = math.atan2(-to.X, -to.Z)
		sense.pitch = math.atan2(to.Y, Vector3.new(to.X, 0, to.Z).Magnitude) + CFG.Aim
	end
	sense.moved = if clip then nil else moved
	sense.speed, sense.turn, sense.walk, sense.effort = own.speed, own.turn, walk, if clip then (CFG.Efforts :: any)[mode] or 0 else 0
	if not dying then LIFE.step(state.life, dt, sense) end
	if not clip then
		LIFE.draw(state.life, pose, 1)
		for _, i in state.life.landed do own.trod = own.trod or {} table.insert(own.trod, { place * state.life.balls[i], i }) end
	end

	CLIPS.apply(state.mix, pose, dt)
	own.since = since
	if not dying then return pose, place end
	return pose, place, nil, CFG.Dead * math.clamp((since - DRAKE.Ends.Own[2]) / 1.3, 0, 1)
end

---------------------------------------------------------------------------
-- The light in him, his mouth, and the snow
---------------------------------------------------------------------------
local clods = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Material = "Clod", true, Enum.Material.Snow
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	return part
end, 64)

local hollows = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Shape, part.Anchored, part.Material = "PawPrint", Enum.PartType.Cylinder, true, Enum.Material.Snow
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	return part
end, 10)

local heaps = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Material = "PawHeap", true, Enum.Material.Snow
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType, mesh.Parent = Enum.MeshType.Sphere, part
	return part
end, 40)

local function lift(print_: any)
	hollows:give(print_.hollow)
	for _, heap in print_.rim do heaps:give(heap) end
end

-- Where a paw came down: the snow pressed flat, pushed up round it, and a puff of it.
local function tread(own: any, dist: number)
	local T, now = CFG.Treads, os.clock()
	own.prints = own.prints or {}
	local prints, level = own.prints, QualityService.GetLevel()
	while prints[1] and (now - prints[1].at > T.Seconds or #prints > (T[level] or T[3])) do lift(table.remove(prints, 1)) end
	local last = prints[1]
	if last and now - last.at > T.Seconds - 1 then last.hollow.Transparency = 0.45 + 0.55 * (now - last.at - T.Seconds + 1) end
	local lumps = T.Rim[level] or 6
	for _, one in own.trod or {} do
		if dist > CFG.Far then continue end
		local at, i = one[1] :: Vector3, one[2] :: number
		local high, colour
		if EARTH_ then
			high, colour = EARTH_.ground(at)
			EARTH_.puff(Vector3.new(at.X, high or at.Y - 0.8, at.Z), T.Puff, colour)
		end
		local ground = Vector3.new(at.X, high or at.Y - 0.8, at.Z)
		local shade = colour or Color3.fromRGB(206, 212, 222)
		local hollow = hollows:take() :: Part
		local wide = T.Wide[if i <= 2 then 2 else 1]
		hollow.Size, hollow.CFrame = Vector3.new(0.12, wide, wide * 0.9), CFrame.new(ground + Vector3.new(0, 0.02, 0)) * CFrame.Angles(0, one[2], math.pi / 2)
		hollow.Color, hollow.Transparency = shade:Lerp(Color3.new(), T.Dark), 0.45
		hollow.Parent = workspace
		local rim = {}
		for k = 1, lumps do
			local heap = heaps:take() :: Part
			local way, big = k * 2 * math.pi / lumps + i + at.X % 1, 0.7 + 0.5 * ((at.Z * 7 + k * 3.3) % 1)
			heap.Size, heap.Color = Vector3.new(4.2, 1.3, 1.9) * big, shade
			heap.CFrame = CFrame.new(ground + Vector3.new(math.cos(way), 0, math.sin(way)) * wide * 0.52) * CFrame.Angles(0.25, -way + math.pi / 2, 0.1)
			heap.Parent = workspace
			table.insert(rim, heap)
		end
		table.insert(prints, { hollow = hollow, rim = rim, at = now })
	end
	if own.trod then table.clear(own.trod) end
end

local function mouthOf(body: any): Attachment
	local at = body.root:FindFirstChild("BreathMouth")
	if not at then
		at = Instance.new("Attachment")
		at.Name = "BreathMouth"
		at.Parent = body.root
	end
	return at :: Attachment
end

-- How brightly each of the four shines now.
local function shine(body: any, dt: number, dark: number, faded: number)
	local own, state, model = body.own, body.state, body.model
	local mode, lead, move = model:GetAttribute("Mode"), model:GetAttribute("Lead") or DRAKE.Order[1], model:GetAttribute("Move")
	local breath = if mode == "strike" then DRAKE.Breaths[move] else nil
	local since = own.since or 0
	local dying = body.hum.Health <= 0
	for name, value in state.glow do
		local want = if dying then (if since >= DRAKE.Ends[name][1] and since < DRAKE.Ends[name][2] then CFG.Last else 0) elseif name == lead then CFG.Rest + CFG.Angry * math.clamp(state.life.body.anger, 0, 1) else 0
		if not dying and name == lead and breath and since >= breath.warm and since < breath.to then want = 1 end
		if mode == "roar" and name == lead then want = 0.8 end
		if mode == "shift" then want = if name == model:GetAttribute("Next") and since > 0.5 then 1 else 0 end
		local rate = dt / (if want > value then CFG.Warm else CFG.Cool)
		state.glow[name] = value + math.clamp(want - value, -rate, rate)
	end
	local most, colour = 0, Color3.new()
	for name, value in state.glow do
		if value > most then most, colour = value, DRAKE.Colors[name] end
	end
	-- the meshes of light lie over the painted cracks and eyes: clear when nothing stirs there. Only those of the detail that shows; CreatureMeshes hides the rest
	local shape = body.meshes.shapes[""]
	if not shape then return end
	own.lights = own.lights or {}
	for _, piece in shape.sets[shape.detail].pieces do
		local who = piece:GetAttribute("Glows")
		if not who then continue end
		local value = if who == "Own" then (if dying and since > DRAKE.Ends.Own[2] then 0 else CFG.Own) elseif who == "Lead" then most else (state.glow[who] or 0) * CFG.Cover
		local shade = if who == "Own" then DRAKE.Eyes elseif who == "Lead" then colour else DRAKE.Colors[who]
		local shown = math.floor(value * (1 - math.max(dark, faded)) * 24 + 0.5) / 24
		if own.lights[piece] ~= shown or own.detail ~= shape.detail then
			own.lights[piece] = shown
			piece.Color, piece.Transparency = shade, 1 - shown
		end
	end
	own.detail = shape.detail
end

-- Where the tail will pass the snow shivers and slides, half a second before it.
local function tremble(body: any, dist: number)
	local own, model = body.own, body.model
	local arc = BOOK.Arcs[model:GetAttribute("Move") :: string]
	local on = model:GetAttribute("Mode") == "strike" and arc ~= nil and dist < CFG.Far and body.hum.Health > 0
	local since = own.since or 0
	if own.clods and (not on or own.clodsOf ~= model:GetAttribute("At") or since > arc.to + 0.1) then
		for _, clod in own.clods do clods:give(clod.part) end
		own.clods = nil
	end
	if not on or since < arc.from - DRAKE.ArcSeconds or since > arc.to then return end
	local from = model:GetAttribute("From")
	if typeof(from) ~= "CFrame" then return end
	if not own.clods then
		own.clods, own.clodsOf = {}, model:GetAttribute("At")
		local many = CFG.Clods[QualityService.GetLevel()] or CFG.Clods[3]
		local random = Random.new(math.floor((own.clodsOf or 0) * 10) % 100000)
		for k = 1, many do
			local along = (k - 0.5) / many * (#arc.points - 1)
			local i = math.floor(along)
			local inner, outer = arc.points[i + 1], arc.points[math.min(i + 2, #arc.points)]
			local u, out = along - i, random:NextNumber()
			local n = if random:NextNumber() < 0.4 then 0 else 4 -- the stretch near him, or his tip: between them the tail arches over you
			local a = Vector3.new(inner[n + 1], 0, inner[n + 2]):Lerp(Vector3.new(inner[n + 3], 0, inner[n + 4]), out)
			local b = Vector3.new(outer[n + 1], 0, outer[n + 2]):Lerp(Vector3.new(outer[n + 3], 0, outer[n + 4]), out)
			local hit = body.ground(from * a:Lerp(b, u), 10)
			if not hit then continue end
			local part = clods:take() :: Part
			local size = CFG.Clod * random:NextNumber(0.5, 1.5)
			part.Size, part.Color, part.Material = Vector3.new(size, size * 0.6, size), hit.Instance.Color, hit.Material
			if hit.Instance:IsA("Terrain") then part.Color = hit.Instance:GetMaterialColor(hit.Material) end
			part.Parent = workspace
			local way = (from * b - from * a)
			table.insert(own.clods, { part = part, at = hit.Position, when = arc.from + (arc.to - arc.from) * along / (#arc.points - 1), way = if way.Magnitude > 0.1 then way.Unit else Vector3.zero, phase = random:NextNumber(0, 6) })
		end
	end
	for _, clod in own.clods do
		local left = clod.when - since -- seconds until the tail is here
		local near = math.clamp(1 - left / DRAKE.ArcSeconds, 0, 1)
		local hop = math.abs(math.sin(since * 34 + clod.phase)) * near * CFG.Hop
		if left <= 0 then -- and it is swept along
			clod.part.Transparency = 1
			if not clod.gone then
				clod.gone = true
				if clod.phase < 2.4 then DUST.line(clod.at, clod.at + clod.way * 9) end
			end
		else
			clod.part.Transparency = 0
			clod.part.CFrame = CFrame.new(clod.at + clod.way * near * near * 2.5 + Vector3.new(0, hop, 0)) * CFrame.Angles(hop, clod.phase, near)
		end
	end
end

-- What his death does to the snow: his weight comes down, and at the very end one breath goes out over it.
local function settle(body: any, before: number)
	local own = body.own
	local since, place = own.since or 0, own.place :: CFrame
	if before < DRAKE.Falls and since >= DRAKE.Falls then DUST.round(place, CFG.Heap) end
	if before < DRAKE.Sigh and since >= DRAKE.Sigh then
		local at = (place * mouth(body.state.pose)).Position
		local ahead = Vector3.new(place.LookVector.X, 0, place.LookVector.Z).Unit
		local low = Vector3.new(at.X, place.Position.Y + 0.3, at.Z)
		DUST.line(low, low + ahead * CFG.Sigh)
	end
end

function DrakePoses.show(body: any, dt: number, _now: number, dist: number, dark: number, faded: number)
	local own = body.own
	shine(body, dt, dark, faded)
	if body.hum.Health <= 0 then settle(body, own.settled or 0) own.settled = own.since end
	mouthOf(body).CFrame = body.root.CFrame:ToObjectSpace(own.place * mouth(body.state.pose))
	tremble(body, dist)
	tread(own, dist)
	-- the bones of the mesh for this distance, for the next picture
	local shape = body.meshes.shapes[""]
	own.only = if shape and next(shape.sets[shape.detail].bones) then shape.sets[shape.detail].bones else nil
end

function DrakePoses.drop(body: any)
	for _, clod in body.own.clods or {} do clods:give(clod.part) end
	body.own.clods = nil
	for _, one in body.own.prints or {} do lift(one) end
	body.own.prints = nil
end

return DrakePoses
