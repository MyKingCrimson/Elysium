--!strict
-- Purpose: how a kobold looks at a moment on this client: stands, walks, runs as fast as it goes, looks at whom it hunts, strikes, is struck, falls; what it does at home (KoboldTasks); its glowing crack or lamp.
-- Dependencies: KoboldData, KoboldRig, KoboldClips, KoboldLiving, KoboldTasks, CreatureClips, ObjectPool, QualityService. CreaturePoses.Kobold<Name> are made here.
-- Public: of(kind) -> { Parts, new, update, show, drop } as CreaturePoses describes them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("KoboldData")) :: any
local RIG = require(ReplicatedStorage:WaitForChild("KoboldRig")) :: any
local BOOKS = require(ReplicatedStorage:WaitForChild("KoboldClips")) :: any
local CLIPS = require(ReplicatedStorage:WaitForChild("CreatureClips")) :: any
local LIVING = require(ReplicatedStorage:WaitForChild("KoboldLiving")) :: any
local TASKS = require(ReplicatedStorage:WaitForChild("KoboldTasks")) :: any
local STRIKE = require(ReplicatedStorage:WaitForChild("StrikeData")) :: any
local POOL = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local QualityService = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local CFG = {
	Ease = { Idle = 0.28, Walk = 0.22, Run = 0.18, Strike = 0.12, Hit = 0.05, Die = 0.06 }, -- seconds into each clip
	Follow = 9, -- how fast its steps follow how fast it goes
	Away = 1.6, -- studs a second: faster than this, and it forgets the blow
	Go = 0.7, Stop = 0.4, -- studs a second from which on it walks, and under which it stands again
	Trot = 1.75, Slow = 1.45, -- times its walking pace from which on it runs, and under which it walks again
	Turning = 0.9, -- studs a second its feet go for every radian a second it turns on the spot, far off
	Lives = 130, -- studs up to which it moves more than its clips do (KoboldLiving)
	Shine = { Crack = 0.9, Lamp = 1 }, -- how clearly the light shows
	Out = { Crack = { 1.7, 2.6 } }, -- seconds into its death in which that light goes; a lamp goes on burning
	Chips = { [0] = 2, 4, 6, 9, Far = 70, Seconds = 0.8 }, -- what flies off the rock at a blow, per quality level; up to so many studs away
	Kick = { [0] = 1, 2, 2, 3, From = 3.5, Far = 45, Seconds = 0.7, Most = 12 }, -- puffs under a running foot, per quality level; from how many studs a second, how near; how long, how many at once
	Lamp = { Range = 11, Brightness = 1.1, Far = 70, From = 1 }, -- a small light, up to so many studs away, from this quality level on
}
local HOLDS, MOVES = TASKS.Holds, TASKS.Moves
local SIDES: { [string]: number } = { L = -1, R = 1 } -- which way its left and its right is
local PLAYS = { strike = "Strike", stunned = "Hit", dying = "Die" } -- the clip that belongs to a mode

local lamps = POOL.new(function(): Instance
	local at = Instance.new("Attachment")
	at.Name = "KoboldLamp"
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Shadows = CFG.Lamp.Range, CFG.Lamp.Brightness, DATA.Glow.Lamp, false
	light.Parent = at
	return at
end, 8)

local chips = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = "KoboldChips", true, 1, Vector3.one * 0.2
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local fly = Instance.new("ParticleEmitter")
	fly.Name, fly.Enabled, fly.LightInfluence, fly.Texture = "Fly", false, 1, "rbxassetid://" .. STRIKE.Assets.Dust
	fly.Color, fly.Size, fly.Transparency = ColorSequence.new(DATA.Coal), NumberSequence.new(0.16, 0.08), NumberSequence.new(0)
	fly.Speed, fly.SpreadAngle, fly.Lifetime, fly.Acceleration = NumberRange.new(3, 8), Vector2.new(50, 50), NumberRange.new(0.4, CFG.Chips.Seconds), Vector3.new(0, -30, 0)
	fly.EmissionDirection = Enum.NormalId.Front
	fly.Parent = part
	return part
end, 2)

local kicks = POOL.new(function(): Instance
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.Transparency, part.Size = "KoboldKick", true, 1, Vector3.new(0.6, 0.1, 0.6)
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	local dust = Instance.new("ParticleEmitter")
	dust.Name, dust.Enabled, dust.LightInfluence, dust.Texture = "Dust", false, 1, "rbxassetid://" .. STRIKE.Assets.Dust
	dust.Color, dust.Transparency = ColorSequence.new(DATA.Coal), NumberSequence.new(0.6, 1)
	dust.Speed, dust.SpreadAngle, dust.Drag, dust.Lifetime = NumberRange.new(1, 2.5), Vector2.new(60, 60), 3, NumberRange.new(0.35, CFG.Kick.Seconds)
	dust.Rotation, dust.EmissionDirection = NumberRange.new(0, 360), Enum.NormalId.Top
	dust.Parent = part
	return part
end, 4)
local kicking = 0
local function kick(at: CFrame, size: number)
	local K = CFG.Kick
	if kicking >= K.Most then return end
	kicking += 1
	local part = kicks:take() :: Part
	part.CFrame = at * CFrame.new(0, 0.1, 0)
	part.Parent = workspace
	local dust = part:FindFirstChild("Dust") :: ParticleEmitter
	dust.Size = NumberSequence.new(0.5 * size, 1.6 * size)
	dust:Emit(K[QualityService.GetLevel()] or K[3])
	task.delay(K.Seconds, function()
		kicking -= 1
		kicks:give(part)
	end)
end

-- What two of them pull at gets longer and thinner; its long side is the longest one it has.
local function stretch(thing: BasePart, long: number, thin: number)
	local base = (thing:GetAttribute("Whole") or thing.Size) :: Vector3
	local most = math.max(base.X, base.Y, base.Z)
	thing.Size = Vector3.new(base.X * (if base.X == most then long else thin), base.Y * (if base.Y == most then long else thin), base.Z * (if base.Z == most then long else thin))
end

local KoboldPoses = {}

-- Which way it goes on its feet now, with a gap between two paces so that it never flutters between them.
local function gait(was: string, pace: number, walk: number): string
	if pace < (if was == "Idle" then CFG.Go else CFG.Stop) then return "Idle" end
	return if pace > walk * (if was == "Run" then CFG.Slow else CFG.Trot) then "Run" else "Walk"
end

-- The turn that brings one direction onto another.
local function arc(from: Vector3, to: Vector3): CFrame
	local axis, dot = from:Cross(to), from:Dot(to)
	return if axis.Magnitude < 1e-4 then CFrame.identity else CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, dot))
end

function KoboldPoses.of(kind: string): any
	local who = DATA.Who[kind]
	local size = DATA.Kinds[kind].size or 1
	local parts = RIG[who]
	if size ~= 1 then -- the same bones, nearer together
		parts = {}
		for name, bone in RIG[who] do parts[name] = { parent = bone.parent, pivot = bone.pivot * size } end
	end
	local Looks = { Parts = parts }

	-- the bones from the ground to its lamp
	local chain: { string } = {}
	local link = if parts.Lamp then "Lamp" else nil
	while link do
		table.insert(chain, 1, link)
		link = parts[link].parent
	end

	-- Both hands take hold of something: shoulder and elbow turn so that each hand comes to its spot, as far as the arm reaches. Everything in studs of the small one, seen from the ground under it.
	local bones = RIG[who]
	local heavy = DATA.Heavy[who]
	local able = { heavy = if heavy then heavy.side else nil, tail = {}, lamp = parts.Lamp ~= nil, shut = nil, seed = 0 } :: any -- KoboldTasks.Who
	while bones["T" .. #able.tail + 1] do table.insert(able.tail, "T" .. #able.tail + 1) end
	local function lids(clips: any): { [string]: CFrame } -- how its eyes are when they are shut: the farthest its lids go in a blink
		local shut, most, pose = {}, {}, {}
		for f = 0, clips.frames.Idle - 1, 3 do
			clips.book:sample("Idle", f, pose)
			for _, lid in { "LidL", "LidR" } do
				if not pose[lid] then continue end
				local _, a = pose[lid]:ToAxisAngle()
				if math.abs(a) > (most[lid] or 0) then shut[lid], most[lid] = pose[lid], math.abs(a) end
			end
		end
		return shut
	end
	local function grasp(pose: { [string]: CFrame }, spots: { L: Vector3, R: Vector3 }, lean: number, w: number)
		local hips = pose.Hips or CFrame.identity
		pose.Hips = CFrame.new(hips.Position) * CFrame.Angles(lean * w, 0, 0) * hips.Rotation
		for _, name in { "ThighL", "ThighR" } do -- its feet stay where they are
			local cf = pose[name]
			if cf then pose[name] = CFrame.new(cf.Position) * CFrame.Angles(-lean * w, 0, 0) * cf.Rotation end
		end
		local chest, before = CFrame.identity, Vector3.zero
		for _, name in { "Hips", "Waist", "Chest" } do
			chest = chest * CFrame.new(bones[name].pivot - before) * (pose[name] or CFrame.identity)
			before = bones[name].pivot
		end
		for side, way in SIDES do
			local arm, fore, hand = bones["Arm" .. side].pivot, bones["Fore" .. side].pivot, bones["Hand" .. side].pivot
			local upper, lower = fore - arm, hand - fore
			local to = (chest * CFrame.new(arm - before)):PointToObjectSpace((spots :: any)[side] / size)
			local a, c = upper.Magnitude, lower.Magnitude
			local far = math.clamp(to.Magnitude, math.abs(a - c) + 0.03, a + c - 0.02)
			local ahead = to.Unit
			local out = Vector3.new(way * 0.8, -1, 0.3)
			out = (out - ahead * out:Dot(ahead)).Unit -- its elbows go out and down
			local cos = math.clamp((a * a + far * far - c * c) / (2 * a * far), -1, 1)
			local elbow = (ahead * cos + out * math.sqrt(1 - cos * cos)) * a
			local first = arc(upper, elbow)
			local second = arc(lower, first:VectorToObjectSpace(ahead * far - elbow))
			local one, two = "Arm" .. side, "Fore" .. side
			pose[one] = (pose[one] or CFrame.identity):Lerp(first, w)
			pose[two] = (pose[two] or CFrame.identity):Lerp(second, w)
		end
	end

	function Looks.new(seed: number): any
		return { seed = seed, pose = {}, drawn = if size == 1 then nil else {}, mix = CLIPS.mix(), clips = BOOKS.of(who), clip = "", at = nil, step = seed * 0.37 % 1, idle = seed * 137 % 480, living = LIVING.new(bones, seed, DATA.Heavy[who]), sense = { pace = 0, turn = 0, still = true, free = true } }
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame, any, number?, number?)
		local own, state, model = body.own, body.state, body.model
		local clips: any, pose, only = state.clips, state.pose, own.only
		local frames = clips.frames
		local dying = body.hum.Health <= 0
		local place = body.root.CFrame * CFrame.new(0, -body.lift, 0)

		-- how fast it goes, from where it is drawn
		local was = own.place
		if was and dt > 0 then
			local way = was:PointToObjectSpace(place.Position)
			local _, about = was:ToObjectSpace(place):ToEulerAnglesYXZ()
			local pace = math.clamp(-way.Z / dt, -14, 20)
			if (own.dist or 0) >= CFG.Lives then pace += math.abs(math.clamp(about / dt, -5, 5)) * CFG.Turning end -- nearer by it steps round (KoboldLiving)
			local ease = 1 - math.exp(-CFG.Follow * dt)
			own.pace += (pace - own.pace) * ease
			own.turn = (own.turn or 0) + (math.clamp(about / dt, -6, 6) - (own.turn or 0)) * ease
		else
			own.pace = own.pace or 0
		end
		own.place = place

		-- coal dust under its feet while it runs, twice a step
		local half = math.floor(state.step * 2)
		if own.half ~= half then
			own.half = half
			if math.abs(own.pace) > CFG.Kick.From and (own.dist or 0) < CFG.Kick.Far then kick(place * CFrame.new((half * 2 - 1) * 0.5 * size, 0, 0), size) end
		end

		local mode = model:GetAttribute("Mode")
		local clip = if dying then PLAYS.dying else PLAYS[mode]
		-- struck: it finishes what the blow began, unless it has to go somewhere or strikes
		if mode == "stunned" and not dying then
			own.struck, own.struckAt = since, model:GetAttribute("At")
		elseif own.struck then
			own.struck += dt
			if clip or own.pace > CFG.Away or own.struck * 60 >= frames.Hit then own.struck = nil else clip, since = "Hit", own.struck end
		end
		if clip and not dying and since * 60 >= frames[clip] then clip = nil end
		local played = clip ~= nil
		clip = clip or gait(state.clip, own.pace, clips.walk * size)
		local key = if clip == "Hit" then own.struckAt elseif played then model:GetAttribute("At") else nil
		if clip ~= state.clip or key ~= state.at then
			CLIPS.start(state.mix, CFG.Ease[clip])
			state.clip, state.at = clip, key
		end

		if played then
			clips.book:sample(clip, math.min(since * 60, frames[clip]), pose, only) -- a dead one keeps the last picture
		elseif clip == "Idle" then
			state.idle = (state.idle + dt * 60) % frames.Idle
			clips.book:sample("Idle", state.idle, pose, only)
		else -- its feet hold the ground: the clip goes on by the way it has gone
			state.step = (state.step + own.pace / ((if clip == "Walk" then clips.walk else clips.run) * size) * dt * 60 / frames[clip]) % 1
			clips.book:sample(clip, state.step * frames[clip], pose, only)
		end

		CLIPS.apply(state.mix, pose, dt)
		own.since = since

		-- it lives on over the clip, and looks at whom it hunts
		if (own.dist or 0) < CFG.Lives then
			local head = body.prey and body.prey:FindFirstChild("Head")
			local sense = state.sense
			sense.yaw, sense.nod = nil, nil
			if head then
				local to = place:PointToObjectSpace(head.Position) - parts.Head.pivot
				sense.yaw = math.atan2(-to.X, -to.Z)
				sense.nod = math.atan2(to.Y, Vector3.new(to.X, 0, to.Z).Magnitude) * 0.6
			end
			sense.pace, sense.turn, sense.still, sense.free = own.pace, own.turn or 0, clip == "Idle", not played
			local task = if clip == "Idle" and not head then mode else nil
			if MOVES[task] or HOLDS[task] then -- it minds what it does
				sense.yaw, sense.nod = own.minds or 0, if HOLDS[task] then own.mindsDown or 0 else TASKS.nod(task)
				if task == "doze" then sense.free = false end
				local heeds, way = TASKS.heed(task, workspace:GetServerTimeNow(), task == "light" or task == "copy" or own.behind == true) -- a sound: the head goes up and round, its work stops
				own.heeds = heeds
				if heeds > 0 then sense.yaw, sense.nod = way, 0.15 end
			end
			if not dying then LIVING.step(state.living, dt, sense) LIVING.draw(state.living, pose) end
		end

		-- at home: what it does there
		local now = workspace:GetServerTimeNow()
		local does = if clip == "Idle" and not dying and MOVES[mode] then mode else nil
		if does and (own.task == nil or (own.taskW or 0) <= 0) then own.task = does end
		if own.task then
			own.taskW = math.clamp((own.taskW or 0) + dt * (if does == own.task then 1.4 else -2.5), 0, 1)
			able.heed = own.heeds or 0
			if own.task == "doze" and not able.shut then able.shut = lids(clips) end
			TASKS.move(own.task, pose, now, own.taskW * own.taskW * (3 - 2 * own.taskW), if own.task == "doze" then able else { heavy = able.heavy, tail = able.tail, lamp = able.lamp, shut = {}, seed = state.seed, heed = able.heed })
			if does == "dig" and (own.dist or 0) < CFG.Chips.Far and own.was and own.was < now and TASKS.hits(own.was, now) then
				local chip = chips:take() :: Part
				chip.CFrame = place * CFrame.new(0, 0.5 * size, -2.9 * size) * CFrame.Angles(0, math.pi, 0) -- off the rock, back at it
				chip.Parent = workspace
				kick(place, size)
				;(chip:FindFirstChild("Fly") :: ParticleEmitter):Emit(CFG.Chips[QualityService.GetLevel()] or CFG.Chips[3])
				task.delay(CFG.Chips.Seconds, function() chips:give(chip) end)
			end
			own.was = now
			if own.taskW <= 0 then own.task = nil end
		end
		local hold = if clip == "Idle" and not dying then HOLDS[mode] else nil
		if hold and (own.thing == nil or own.thing.Parent == nil or own.holds ~= mode and (own.grip or 0) <= 0) then
			local corner = workspace:FindFirstChild("KoboldCorner")
			own.thing, own.holds = corner and corner:FindFirstChild(hold.Thing), mode
		end
		local thing = own.thing
		if thing then
			local at = HOLDS[own.holds]
			own.grip = math.clamp((own.grip or 0) + dt * (if hold and own.holds == mode then at.Ease / 3 else -2.5), 0, 1)
			local w = own.grip * own.grip * (3 - 2 * own.grip)
			local rest = thing:GetAttribute("Rest")
			if rest and w > 0 then
				local cf, pull, near, far = TASKS.held(own.holds, rest, thing:GetAttribute("Held"), now, w)
				if thing:IsA("Model") then thing:PivotTo(cf) else thing.CFrame = cf * (thing:GetAttribute("Sits") or CFrame.identity) end
				local away = if rest:PointToObjectSpace(place.Position).Z > 0 then 1 else -1 -- which end is its own
				own.behind = away < 0
				local long, thin = TASKS.stretch(own.holds, now, w)
				if thing:IsA("BasePart") and own.long ~= long then own.long = long stretch(thing, long, thin) end
				local middle = place:PointToObjectSpace((cf * CFrame.new(0, 0, at.Grip * long * away)).Position)
				local wide = Vector3.new(at.Wide, 0, 0)
				local has = if away > 0 then near else far
				local sees = place:PointToObjectSpace(cf.Position) - parts.Head.pivot
				local much = TASKS.minds(own.holds, now)
				own.minds, own.mindsDown = math.clamp(math.atan2(-sees.X, -sees.Z), -0.9, 0.9) * much, math.max(-0.45, math.atan2(sees.Y, Vector3.new(sees.X, 0, sees.Z).Magnitude) * 0.5) * much
				if has > 0.001 then grasp(pose, { L = middle - wide, R = middle + wide }, at.Lean - pull * away * 0.5, w * has) end
			elseif w == 0 then
				if rest then
					if own.long and own.long ~= 1 then stretch(thing, 1, 1) end
					own.long = nil
					if thing:IsA("Model") then thing:PivotTo(rest) else thing.CFrame = rest * (thing:GetAttribute("Sits") or CFrame.identity) end
				end
				own.thing, own.minds, own.mindsDown = nil, nil, nil
			end
		end
		local drawn = state.drawn
		if not drawn then return pose, place end
		for name, cf in pose do drawn[name] = cf.Rotation + cf.Position * size end
		return drawn, place
	end

	local function lampOf(pose: { [string]: CFrame }): CFrame
		local cf, before = CFrame.identity, Vector3.zero
		for _, name in chain do
			local pivot = parts[name].pivot
			cf = cf * CFrame.new(pivot - before) * (pose[name] or CFrame.identity)
			before = pivot
		end
		return cf * CFrame.new(0, -0.4 * size, 0)
	end

	function Looks.show(body: any, _dt: number, _now: number, dist: number, dark: number, faded: number)
		local own = body.own
		own.dist = dist
		local shape = body.meshes.shapes[""]
		if shape then
			for _, piece in shape.sets[shape.detail].pieces do
				local glows = piece:GetAttribute("Glows")
				if not glows then continue end
				local out = (CFG.Out :: any)[glows]
				local value = (CFG.Shine :: any)[glows] * (1 - math.max(dark, faded))
				if out and body.hum.Health <= 0 then value *= 1 - math.clamp((own.since - out[1]) / (out[2] - out[1]), 0, 1) end
				local shown = math.floor(value * 20 + 0.5) / 20
				if own.shown ~= shown or own.piece ~= piece or piece.Transparency == 0 then
					own.shown, own.piece = shown, piece
					piece.Color, piece.Transparency = DATA.Glow[glows], 1 - shown
				end
			end
			-- the bones of the mesh for this distance, for the next picture
			own.only = if next(shape.sets[shape.detail].bones) then shape.sets[shape.detail].bones else nil
		end
		if #chain == 0 then return end
		local lit = dist < CFG.Lamp.Far and faded < 0.5 and QualityService.GetLevel() >= CFG.Lamp.From
		if lit and not own.lamp then
			own.lamp = lamps:take()
			own.lamp.Parent = body.root
		elseif not lit and own.lamp then
			lamps:give(own.lamp)
			own.lamp = nil
		end
		if own.lamp then own.lamp.CFrame = body.root.CFrame:ToObjectSpace(own.place * lampOf(body.state.drawn or body.state.pose)) end
	end

	function Looks.drop(body: any)
		if body.own.lamp then lamps:give(body.own.lamp) end
		body.own.lamp = nil
	end

	return Looks
end

return KoboldPoses
