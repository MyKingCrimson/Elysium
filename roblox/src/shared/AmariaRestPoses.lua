--!strict
-- Purpose: how "to rest" looks at a moment on this client: the shadow that always shows its full width, the sleeper it drags over every step and sill, the strip that grows over the ground before it falls, and the flames that go out along it.
-- Dependencies: AmariaRestMotion, AmariaData. AmariaPoses hands the kinds AmariaRest1 to 4 on to it.
-- Public: of(kind) -> { Parts, new, update, show, drop } as CreaturePoses describes them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("AmariaData")) :: any
local MOTION = require(ReplicatedStorage:WaitForChild("AmariaRestMotion")) :: any

local CFG = {
	Follow = 8, Walks = 3.2, -- how fast its steps follow how fast it goes; studs of one pair of steps
	Ease = 0.18, -- seconds from one movement into the next
	GroundHz = 8, Up = 3.5, Down = 5, -- looks at the ground under the sleeper; studs over and under its feet that still count as the ground it lies on
	Aside = 32, Curl = 4, Settle = 0.5, -- degrees the sleeper lies to one side of straight behind, and bends with every link, so that whoever stands before the shadow sees them too; how fast they slide there
	Turn = 5, -- how fast its width turns to whoever looks
	Strip = 0.42, -- how clear the strip is at its darkest
	Dark = 6, -- seconds the flames along the strip stay out
	Flames = 12, -- at most so many at once
}
local PLAYS = { strike = "Strike", stunned = "Hit", dying = "Die" }
local N = MOTION.Links
local BEHIND = CFrame.Angles(0, math.rad(CFG.Aside), 0) * Vector3.zAxis
local CURL = CFrame.Angles(0, math.rad(CFG.Curl), 0)

local RestPoses = {}

-- The flames in the strip's way, nearest first.
local function flames(place: CFrame, long: number, wide: number): { { light: any, at: number } }
	local found = {}
	local params = OverlapParams.new()
	params.MaxParts = 400
	for _, piece in workspace:GetPartBoundsInBox(place * CFrame.new(0, 2, -long / 2), Vector3.new(wide, 6, long), params) do
		for _, light in piece:GetDescendants() do
			if #found >= CFG.Flames then break end
			if (light:IsA("Light") or light:IsA("Fire") or light:IsA("ParticleEmitter")) and light.Enabled then
				table.insert(found, { light = light, at = -place:PointToObjectSpace(piece.Position).Z })
			end
		end
	end
	return found
end

function RestPoses.of(kind: string): any
	local stage = DATA.Rest[kind]
	local s = MOTION.Stages[stage]
	local fades = MOTION.fades(stage)
	local Looks = { Parts = MOTION.rig(stage) }

	function Looks.new(seed: number): any
		return { pose = {}, last = {}, was = {}, idle = seed * 1.7 % s.idle, step = 0, clip = "Idle", eased = 1 }
	end

	-- The sleeper is dragged by the feet, every part of it over the ground the part before it came by.
	local function dragged(body: any, place: CFrame, dt: number)
		local own, gap = body.own, s.sleeper.long / N
		local feet = place.Position
		local trail: { Vector3 } = own.trail
		if not trail or (trail[1] - feet).Magnitude > 12 then
			trail = table.create(N + 1)
			for i = 0, N do trail[i + 1] = place * Vector3.new(0, 0, gap * i) end
			own.trail, own.heights, own.looked = trail, table.create(N + 1, feet.Y), 1
		end
		trail[1] = feet
		local settle = 1 - math.exp(-CFG.Settle * dt)
		for i = 2, N + 1 do
			local way = (trail[i] - trail[i - 1]) * Vector3.new(1, 0, 1)
			way = if way.Magnitude > 0.01 then way.Unit else -place.LookVector
			local want = if i == 2 then place:VectorToWorldSpace(BEHIND) else CURL * ((trail[i - 1] - trail[i - 2]) * Vector3.new(1, 0, 1)).Unit
			way = (way + (want - way) * settle).Unit
			trail[i] = trail[i - 1] + way * gap
		end
		own.looked += dt * CFG.GroundHz
		local look = own.looked >= 1
		if look then own.looked = 0 end
		local places, ways = own.places or table.create(N + 1), own.ways or table.create(N + 1)
		own.places, own.ways = places, ways
		local before = feet.Y
		for i = 1, N + 1 do
			if look then
				local hit = body.ground(Vector3.new(trail[i].X, before, trail[i].Z), CFG.Up)
				local y = if hit and hit.Position.Y > before - CFG.Down then hit.Position.Y else before
				own.goals = own.goals or table.create(N + 1, feet.Y)
				own.goals[i], before = y, y
			end
			own.heights[i] += ((own.goals and own.goals[i] or feet.Y) - own.heights[i]) * (1 - math.exp(-10 * dt))
			trail[i] = Vector3.new(trail[i].X, own.heights[i], trail[i].Z)
			places[i] = place:PointToObjectSpace(trail[i] + Vector3.new(0, 0.08, 0))
		end
		for i = 1, N + 1 do ways[i] = (places[math.min(i + 1, N + 1)] - places[math.max(i - 1, 1)]).Unit end
		local way = ways[1]
		MOTION.put(body.state.pose, stage, "Z", places, ways, Vector3.new(-way.Z, 0, way.X))
	end

	local function strip(body: any, place: CFrame, t: number)
		local own = body.own
		local long, dark = MOTION.strip(stage, t)
		own.strip = dark
		if dark <= 0 then return end
		local places, ways = table.create(N + 1), table.create(N + 1)
		local aim = s.base.X
		for i = 0, N do
			local at = Vector3.new(aim, 0, -long * i / N)
			local hit = body.ground(place * at, 2)
			local y = if hit then place:PointToObjectSpace(hit.Position).Y else 0
			places[i + 1] = Vector3.new(aim, math.clamp(y, -3, 2) + 0.05, at.Z)
		end
		for i = 1, N + 1 do ways[i] = (places[math.min(i + 1, N + 1)] - places[math.max(i - 1, 1)]) + Vector3.new(0, 0, -0.01) ways[i] = ways[i].Unit end
		MOTION.put(body.state.pose, stage, "T", places, ways)
		-- the flames it reaches go out, one by one
		if own.flamesAt ~= body.model:GetAttribute("At") then
			own.flamesAt = body.model:GetAttribute("At")
			own.flames = flames(place, s.long, s.wide * 0.8)
		end
		for i = #own.flames, 1, -1 do
			local flame = own.flames[i]
			if flame.at > long then continue end
			table.remove(own.flames, i)
			flame.light.Enabled = false
			task.delay(CFG.Dark, function()
				if flame.light.Parent then flame.light.Enabled = true end
			end)
		end
	end

	function Looks.update(body: any, dt: number, since: number): ({ [string]: CFrame }, CFrame)
		local own, state, model = body.own, body.state, body.model
		local place = body.root.CFrame * CFrame.new(0, -body.lift, 0)
		own.pace = own.pace or 0
		if own.place and dt > 0 then
			own.pace += (math.clamp(-own.place:PointToObjectSpace(place.Position).Z / dt, -6, 14) - own.pace) * (1 - math.exp(-CFG.Follow * dt))
		end
		own.place = place
		state.idle = (state.idle + dt) % (s.idle * 19) -- 19: the wave that runs up it joins too
		state.step = (state.step + own.pace * dt / CFG.Walks) % 1

		local clip = if body.hum.Health <= 0 then "Die" else PLAYS[model:GetAttribute("Mode")] or "Idle"
		local t = since
		if clip ~= "Idle" and clip ~= "Die" and t >= MOTION.length(stage, clip) then clip = "Idle" end
		if clip == "Idle" then t = state.idle else t = math.min(t, MOTION.length(stage, clip)) end
		if clip ~= state.clip then
			state.clip, state.eased = clip, 0
			for name, cf in state.pose do state.was[name] = cf end
		end
		local pose = state.pose
		MOTION.person(pose, stage, clip, t, if stage == 2 then 0 else own.pace, state.step)
		local shape = MOTION.shadow(stage, clip, t, own.pace)
		local places, ways = MOTION.points(shape)
		-- upright it turns its width to the camera, as a shadow shows the same to everybody; to strike it turns to where it falls
		local camera = workspace.CurrentCamera
		local eye = if camera then place:PointToObjectSpace(camera.CFrame.Position) else Vector3.new(0, 0, -1)
		local want = math.atan2(-eye.X, -eye.Z)
		if clip == "Strike" or clip == "Die" then want = 0 end
		own.turn = own.turn or want
		local about = want - own.turn
		about -= math.round(about / math.pi) * math.pi -- its back is as good as its front
		own.turn += about * (1 - math.exp(-CFG.Turn * (if clip == "Strike" then 2.4 else 1) * dt))
		own.turn -= math.round(own.turn / (2 * math.pi)) * 2 * math.pi
		MOTION.put(pose, stage, "S", places, ways, Vector3.new(math.cos(own.turn), 0, -math.sin(own.turn)))
		if s.sleeper then dragged(body, place, dt) end
		own.strip = 0
		if clip == "Strike" then strip(body, place, t) end
		-- from one movement into the next: only the shadow and the person, the ground stays where it is
		if state.eased < 1 then
			state.eased = math.min(1, state.eased + dt / CFG.Ease)
			for name, cf in state.was do
				local first = string.sub(name, 1, 1)
				if first ~= "Z" and first ~= "T" then pose[name] = cf:Lerp(pose[name], state.eased) end
			end
		end
		own.seconds = t
		return pose, place
	end

	local function gone(state: any, name: string, t: number, strip_: number): number
		if name == "Strip" then return 1 - strip_ * (1 - CFG.Strip) end
		local dying = state.clip == "Die"
		if name == "Person" and not dying then return 1 end
		if not dying then return 0 end
		local span = fades[if name == "" then "Body" else name]
		local away = math.clamp((t - span[1]) / (span[2] - span[1]), 0, 1)
		if name == "Person" then away = math.max(away, 1 - math.clamp((t - MOTION.Wakes[1]) / (MOTION.Wakes[2] - MOTION.Wakes[1]), 0, 1)) end
		return away
	end

	function Looks.show(body: any, _dt: number, _now: number, _dist: number, _dark: number, faded: number)
		for name, shape in body.meshes.shapes do
			local wanted = math.floor(math.max(faded, gone(body.state, name, body.own.seconds or 0, body.own.strip or 0)) * 40 + 0.5) / 40
			for _, piece in shape.sets[shape.detail].pieces do
				if piece.Transparency ~= wanted then piece.Transparency = wanted end
			end
		end
	end

	return Looks
end

return RestPoses
