--!strict
-- Purpose: how "to rest" looks at a moment on this client: the shadow that always shows its full width, the sleeper it drags over every step and sill and who finds the pillow of a bed near by, the strip that grows over the ground before it falls, and the flames that go out along it.
-- Dependencies: AmariaRestMotion, AmariaData, the tag AmariaPillow (a part: here a head may lie). AmariaPoses hands the kinds AmariaRest1 to 4 on to it.
-- Public: of(kind) -> { Parts, new, update, show, drop } as CreaturePoses describes them.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DATA = require(ReplicatedStorage:WaitForChild("AmariaData")) :: any
local MOTION = require(ReplicatedStorage:WaitForChild("AmariaRestMotion")) :: any

local CFG = {
	Follow = 8, Walks = 3.2, -- how fast its steps follow how fast it goes; studs of one pair of steps
	Ease = 0.18, -- seconds from one movement into the next
	GroundHz = 8, Up = 3.5, Down = 5, -- looks at the ground under the sleeper; studs over and under its feet that still count as the ground it lies on
	Aside = 32, Settle = 0.5, -- degrees the sleeper lies to one side of straight behind, in one calm line, so that whoever stands before the shadow sees them too; how fast they slide there
	Steep = 0.7, Edge = 0.1, -- studs from one look to the next that are a step or the side of a bed: there the sleeper folds, this far before it
	Bed = { Most = 1.12, Least = 0.4, Past = 0.7, Settle = 1.6, Roll = 20, From = 7, Lift = 0.12, Every = 0.5 }, -- a pillow this near (in lengths of the sleeper) draws the head to it, the crown studs past its middle; there the face turns these degrees to whoever looks, from this link on, lifted by this much of its width; seconds between two looks for one
	Turn = 5, -- how fast its width turns to whoever looks
	Strip = 0.08, -- how clear the strip is at its darkest: nearly as dark as the shadow, on every quality level
	Dark = 6, -- seconds the flames along the strip stay out
	Flames = 12, -- at most so many at once
}
local PLAYS = { strike = "Strike", stunned = "Hit", dying = "Die" }
local N = MOTION.Links
local BEHIND = CFrame.Angles(0, math.rad(CFG.Aside), 0) * Vector3.zAxis
local BED, LEVEL = CFG.Bed, Vector3.new(1, 0, 1)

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

	local plain = if s.sleeper then s.sleeper.long / N else 0 -- studs of a link on level ground

	-- The pillow the head lies on, if a bed is near: the one it has, until the shadow has drawn it off.
	local function pillow(own: any, feet: Vector3, dt: number): Vector3?
		own.sought = (own.sought or BED.Every) + dt
		if own.sought < BED.Every then return own.pillow end
		own.sought = 0
		local best, found = s.sleeper.long * BED.Most, nil
		for _, part in CollectionService:GetTagged("AmariaPillow") do
			local far = ((part.Position - feet) * LEVEL).Magnitude
			if part.Position == own.pillow then far *= 0.9 end
			if far < best and far > s.sleeper.long * BED.Least and math.abs(part.Position.Y - feet.Y) < CFG.Down then best, found = far, part.Position end
		end
		own.pillow = found
		return found
	end

	-- The ground under it as a line of corners { links from the feet, height }: a step or the side of a bed gives two at one place.
	local function profile(body: any, trail: { Vector3 }, feet: Vector3): { { number } }
		local corners: { { number } } = { { 0, feet.Y } }
		local function height(u: number, before: number): number
			local i = math.min(math.floor(u), N - 1)
			local at = trail[i + 1]:Lerp(trail[i + 2], u - i)
			local hit = body.ground(Vector3.new(at.X, before, at.Z), CFG.Up)
			return if hit and hit.Position.Y > before - CFG.Down then hit.Position.Y else before
		end
		local before = feet.Y
		for i = 1, N do
			local y = height(i, before)
			if math.abs(y - before) > CFG.Steep then
				local low, high = i - 1, i
				for _ = 1, 4 do
					local middle = (low + high) / 2
					if math.abs(height(middle, before) - before) > math.abs(y - before) / 2 then high = middle else low = middle end
				end
				local u = math.clamp(if y > before then low - CFG.Edge / plain else high + CFG.Edge / plain, i - 1, i)
				table.insert(corners, { u, before, 1 })
				table.insert(corners, { u, y, 1 })
			end
			table.insert(corners, { i, y })
			before = y
		end
		return corners
	end

	-- The sleeper is dragged by the feet: every part follows the one before it, over whatever lies there.
	local function dragged(body: any, place: CFrame, dt: number)
		local own = body.own
		local feet = place.Position
		local trail: { Vector3 } = own.trail
		if not trail or (trail[1] - feet).Magnitude > 12 then
			trail = table.create(N + 1)
			for i = 0, N do trail[i + 1] = place * (BEHIND * plain * i) end
			own.trail, own.looked, own.gap, own.off, own.roll = trail, 1, plain, table.create(N + 1, Vector3.zero), 0
		end
		local bed = pillow(own, feet, dt)
		local want = plain
		if bed then want = math.min((((bed - feet) * LEVEL).Magnitude + BED.Past) / N, plain * BED.Most) end
		own.gap += (want - own.gap) * (1 - math.exp(-BED.Settle * dt))
		trail[1] = feet
		local settle = 1 - math.exp(-(if bed then BED.Settle else CFG.Settle) * dt)
		for i = 2, N + 1 do
			local way = (trail[i] - trail[i - 1]) * LEVEL
			way = if way.Magnitude > 0.01 then way.Unit else -place.LookVector
			local goal = if bed then (bed - feet) * LEVEL elseif i == 2 then place:VectorToWorldSpace(BEHIND) else (trail[i - 1] - trail[i - 2]) * LEVEL
			local turn = math.atan2(way.Z * goal.X - way.X * goal.Z, way:Dot(goal)) * settle -- by its angle, so that one lying the other way round comes round too
			local cos, sin = math.cos(turn), math.sin(turn)
			way = Vector3.new(way.X * cos + way.Z * sin, 0, way.Z * cos - way.X * sin)
			trail[i] = Vector3.new(trail[i - 1].X, feet.Y, trail[i - 1].Z) + way * own.gap
		end
		own.looked += dt * CFG.GroundHz
		if own.looked >= 1 then own.looked, own.corners = 0, profile(body, trail, feet) end

		-- laid along that line, its links as long as each other, with one at every fold
		local line, along, total = table.create(N + 6), table.create(N + 6), 0
		for k, corner in own.corners do
			local i = math.min(math.floor(corner[1]), N - 1)
			local at = trail[i + 1]:Lerp(trail[i + 2], corner[1] - i)
			line[k] = Vector3.new(at.X, corner[2], at.Z)
			if k > 1 then total += (line[k] - line[k - 1]).Magnitude end
			along[k] = total
		end
		local stops, fixed = table.create(N + 1), {}
		for i = 0, N do stops[i + 1] = total * i / N end
		for k, corner in own.corners do
			local i = math.clamp(math.round(along[k] / total * N), 1, N - 1) + 1
			if corner[3] and not fixed[i] then stops[i], fixed[i] = along[k], true end
		end
		local places, ways, sides = own.places or table.create(N + 1), own.ways or table.create(N + 1), own.sides or table.create(N + 1)
		own.places, own.ways, own.sides = places, ways, sides
		local calm, k = 1 - math.exp(-10 * dt), 1
		for i = 1, N + 1 do
			while k < #line - 1 and along[k + 1] < stops[i] do k += 1 end
			local at = line[k]:Lerp(line[k + 1], math.clamp((stops[i] - along[k]) / math.max(along[k + 1] - along[k], 1e-3), 0, 1))
			own.off[i] += (at - trail[i] - own.off[i]) * calm
			places[i] = place:PointToObjectSpace(trail[i] + own.off[i] + Vector3.new(0, 0.08, 0))
		end
		local level = (places[2] - places[1]) * LEVEL
		level = if level.Magnitude > 0.01 then level.Unit else Vector3.zAxis
		local side = Vector3.new(-level.Z, 0, level.X)
		-- on its pillow the face turns a little to whoever looks
		local camera = workspace.CurrentCamera
		local eye = if camera then place:PointToObjectSpace(camera.CFrame.Position) - places[N] else Vector3.zero
		own.roll += ((if bed then -math.sign(eye:Dot(side)) else 0) - own.roll) * (1 - math.exp(-2 * dt))
		for i = 1, N + 1 do
			local u = math.clamp((i - BED.From) / 3, 0, 1) * own.roll
			local turn = math.rad(BED.Roll) * u
			sides[i] = side * math.cos(turn) + Vector3.yAxis * math.sin(turn)
			places[i] += Vector3.new(0, math.abs(u) * BED.Lift * s.sleeper.wide, 0)
		end
		for i = 1, N + 1 do
			local way = places[math.min(i + 1, N + 1)] - places[math.max(i - 1, 1)]
			ways[i] = if way.Magnitude > 0.01 then way.Unit else level
		end
		MOTION.put(body.state.pose, stage, "Z", places, ways, nil, sides)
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
