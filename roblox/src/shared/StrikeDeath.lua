--!strict
-- Purpose: the death strike as a heavy one (client): entropy, the force death claims souls through. Every hit rules straight bounds through them that go in whole and come out in pieces; the body turns black and runs out along them, one way only; the last hit turns every bound the same way, all of it is taken in one light, and the body drops.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.deathHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: the black lies over the body, no part of it is changed, and the one who drops is posed on this client only and never while they strike or guard; who dies is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }
type Rot = { limb: BasePart, link: any, born: number, start: number }
type Bound = { link: any, way: Vector3, through: Vector3, level: Vector3, born: number, run: number }
type Mark = { target: Model, root: BasePart, away: Vector3, course: Vector3, behind: number, bounds: { Bound }, hits: number, last: number, weight: number, rots: { Rot }, ends: number?, share: number, over: boolean, crit: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, between, after = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.between, StrikeHeavy.after
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeDeath = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local lights: { Highlight } = {}
local around4 = { Vector3.xAxis, Vector3.zAxis, -Vector3.xAxis, -Vector3.zAxis }

local function cutAlong(info: HitInfo): Vector3
	local _, along = StrikeHeavy.cutOf(info)
	return along
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------
-- The bounds: the oldest law, ruled dead straight through them. Each goes in whole on one side and comes out in pieces on the other, all of them the same way; the disorder climbs up the line.
---------------------------------------------------------------------------
local function draw(row: any, m: Mark, at: Vector3, count: number, over: number)
	local B = row.Bound
	local side = m.course:Cross(UP)
	for i = 1, count do
		if #m.bounds >= B.Most[kit.host.level()] then return end
		local k = #m.bounds
		-- each new one leans another way: over, under, from behind, never through the one who strikes
		local lean = B.Leans[k % #B.Leans + 1]
		local way = unit(m.course + UP * (lean[1] + between({ -0.05, 0.05 })) + side * lean[2] * m.behind, m.course)
		local through = at:Lerp(m.root.Position, if k == 0 then 0.35 else 0.75) + UP * lean[3] - m.root.Position
		table.insert(m.bounds, { link = kit.takeLink(kit.image("DeathBound"), WHITE, 0, 1.1, 8), way = way, through = through, born = os.clock() + over * (i - 1) / math.max(1, count), run = 0, level = UP * (((k * 0.618) % 1) * 3.4 - 1.9) + m.course * between({ -2.5, 2.5 }) })
	end
end

local function rule(row: any, m: Mark, now: number, dt: number, going: number)
	local B = row.Bound
	-- between two strings they pale, so that whoever is held sees the weapon that is raised against them
	if not m.ends then going = math.max(going, B.Pale * smooth((now - m.last - B.Calm) / 0.25)) end
	local close = if m.ends then smooth(1 - (m.ends - B.Snap - now) / B.Turns) else 0 -- the last blow turns them all one way
	for _, b in m.bounds do
		local age = now - b.born
		local link = b.link
		link.beam.Enabled = age > 0 and going < 1 and not (m.ends and now >= m.ends)
		if not link.beam.Enabled then continue end
		b.run = math.min(1, b.run + dt * (if m.ends then B.Runs[2] else B.Runs[1]))
		local way = unit(b.way:Lerp(m.course, close), m.course)
		local middle = m.root.Position + b.through:Lerp(b.level, close)
		local long = B.Long * math.min(1, age / B.Draws)
		-- at the very end they are pulled through and out
		local slip = if m.ends then math.clamp((now - m.ends + B.Snap) / B.Snap, 0, 1) ^ 2 else 0
		local from = middle + way * (-B.Before + (B.Before + 1) * slip)
		local to = middle + way * (long - B.Before)
		local x = unit(to - from, way)
		link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(from, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(to, x, StrikeHeavy.aside(x))
		link.beam.FaceCamera = true
		link.beam.Width0, link.beam.Width1 = B.Wide, B.Wide
		local span = (to - from).Magnitude / B.Picture
		link.beam.TextureLength = span
		link.beam:SetTextureOffset(math.min((1 - B.Long / B.Picture) * b.run + (from - middle + way * B.Before).Magnitude / B.Picture, 0.999 - span))
		link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, going), NumberSequenceKeypoint.new(1, going) })
	end
end

---------------------------------------------------------------------------
-- The shattering: plates break out of their limbs in the limb's own colour, hang where they broke for a moment, turn black and run out along the bounds, less and less with every jerk
---------------------------------------------------------------------------
type Plate = { part: Part, limb: BasePart, off: Vector3, out: Vector3, size: Vector3, seat: CFrame, spin: Vector3, born: number, goes: number, lives: number, far: number, own: Color3, step: number }

local plates: any = nil
local broken: Model? = nil
local loose = 0

local function newPlate(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikePlate"
	part.Shape = Enum.PartType.Wedge
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material, part.Transparency = Enum.Material.SmoothPlastic, 0
	return part
end

-- All pieces lie in one model, so that one Highlight draws the edge of every one of them.
local function wreck(row: any): Model
	if broken and broken.Parent then return broken end
	local model = Instance.new("Model")
	model.Name = "StrikePlates"
	local edge = Instance.new("Highlight")
	edge.DepthMode = Enum.HighlightDepthMode.Occluded
	edge.FillTransparency, edge.OutlineTransparency = 1, row.Shatter.Edge
	edge.OutlineColor = row.Hide.Edge
	edge.Adornee = model
	edge.Parent = model
	model.Parent = kit.host.folder()
	broken = model
	return model
end

local function shatter(row: any, m: Mark, n: number, at: Vector3?, ends: number?, attacker: Model?)
	local way: Vector3? = nil
	local S = row.Shatter
	local count, big, far = S.Count[n][kit.host.level()], S.Big[n], S.Lift[n]
	local most = S.Most[kit.host.level()]
	local made: { Plate } = {}
	local now = os.clock()
	if not plates then plates = kit.pool(newPlate, S.Most[3]) end
	local limbs = {}
	for _, name in row.Limbs do
		local limb = m.target:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then table.insert(limbs, limb) end
	end
	if #limbs == 0 then return end
	-- nothing breaks loose between them and the one who strikes: the weapon and the hand that holds it stay in sight
	local beyond: { BasePart } = {}
	for _, limb in limbs do
		if (limb.Position - m.root.Position):Dot(m.away) > -0.5 then table.insert(beyond, limb) end
	end
	if #beyond > 0 then limbs = beyond end
	-- where the blade went in it breaks first
	if at then table.sort(limbs, function(a: BasePart, b: BasePart): boolean return (a.Position - at).Magnitude < (b.Position - at).Magnitude end) end
	local span = if at then math.min(#limbs, S.Near) else #limbs
	for i = 1, count do
		if loose >= most then break end
		local limb = limbs[(i - 1) % span + 1]
		local half = limb.Size / 2
		-- on one of its four sides
		local side = around4[(i + math.floor(i / 4)) % 4 + 1]
		if limb.CFrame:VectorToWorldSpace(side):Dot(m.away) < -0.3 then side = -side end
		local off = side * half * 1.02 + Vector3.new(1 - math.abs(side.X), 1, 1 - math.abs(side.Z)) * half * Vector3.new(between({ -0.8, 0.8 }), between({ -0.85, 0.85 }), between({ -0.8, 0.8 }))
		local wide = between(S.Size) * big
		local part = plates:take() :: Part
		loose += 1
		part.Parent = wreck(row)
		table.insert(made, {
			part = part, limb = limb, off = off, out = side, size = Vector3.new(S.Thick, wide * between({ 0.8, 1.5 }), wide * between({ 0.7, 1.1 })),
			seat = CFrame.lookAt(Vector3.zero, side) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.random() * 6.3, 0, 0), spin = Vector3.new(between({ -1, 1 }), between({ -1, 1 }), between({ -1, 1 })) * S.Spin,
			born = now + math.random() * S.Spreads, goes = if ends then ends - S.Lives[1] * between({ 0.9, 1.25 }) else now + between(S.Hangs), lives = if ends then S.Lives[1] else between(S.Lives), far = between(S.Far), own = limb.Color:Lerp(row.Hide.Fill, 0.3), step = -1,
		})
	end
	local ended: { [Plate]: { at: Vector3, turn: CFrame } } = {}
	kit.host.run({
		step = function(t: number): boolean
			local parts: { BasePart }, frames: { CFrame } = {}, {}
			local left = false
			for _, p in made do
				local age = t - p.born
				local u = (t - p.goes) / p.lives
				if u >= 1 or age < 0 or p.limb.Parent == nil then
					table.insert(parts, p.part)
					table.insert(frames, CFrame.new(0, -500, 0))
					left = left or (age < 0 and p.limb.Parent ~= nil)
					continue
				end
				left = true
				-- it breaks out at once and stands off the body
				local lift = far * (1 - (1 - math.min(1, age / S.Breaks)) ^ 3)
				local gone = ended[p]
				if u <= 0 or not gone then
					local turn = p.limb.CFrame.Rotation
					gone = { at = p.limb.CFrame:PointToWorldSpace(p.off + p.out * lift) + m.away * (S.Behind * lift / far), turn = turn * p.seat }
					ended[p] = gone
				end
				local k = math.max(0, u)
				if k > 0 and not way then
					-- where they run out to: never past the weapon that hangs there between two blows
					way = m.course
					local right = UP:Cross(m.away)
					local aside_ = m.course:Dot(right)
					if not ends and aside_ * StrikeHeavy.armed(attacker, m.root.Position, right) > 0 then way = unit(m.course - right * (1.6 * aside_) + m.away * 0.5, m.away) end
				end
				local place = gone.at + (way or m.course) * (p.far * k ^ 1.7) + (gone.at - m.root.Position) * (0.35 * k)
				table.insert(parts, p.part)
				table.insert(frames, CFrame.new(place) * gone.turn * CFrame.Angles(p.spin.X * k, p.spin.Y * k, p.spin.Z * k))
				-- less and less of it, in jerks, never smoothly
				local step = math.floor(k * S.Steps)
				if step ~= p.step then
					p.step = step
					p.part.Size = p.size * Vector3.new(1, 1 - 0.8 * step / S.Steps, 1 - 0.7 * step / S.Steps)
				end
				local black = smooth((age - S.Holds) / S.Blackens)
				p.part.Color = p.own:Lerp(row.Hide.Fill, black)
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return left
		end,
		done = function()
			for _, p in made do
				plates:give(p.part)
				loose -= 1
			end
		end,
	})
end

---------------------------------------------------------------------------
-- The body as it comes apart: black over one limb after another, pieces torn off it in jerks
---------------------------------------------------------------------------
local function spread(row: any, m: Mark)
	local R = row.Rot
	local q = kit.host.level()
	local want = math.min(R.Most[q], R.Limbs[math.min(m.hits, #R.Limbs)])
	local now = os.clock()
	for _, name in row.Limbs do
		if #m.rots >= want then break end
		local limb = m.target:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then continue end
		local has = false
		for _, r in m.rots do has = has or r.limb == limb end
		if has then continue end
		table.insert(m.rots, { limb = limb, link = kit.takeLink(kit.image("DeathRot"), WHITE, 0, R.Z, 1), born = now + 0.03 * #m.rots, start = math.random() })
	end
end

local function decay(row: any, m: Mark)
	local R, E, H = row.Rot, row.End, row.Hide
	local light = table.remove(lights)
	if not light then
		light = Instance.new("Highlight")
		light.Name = "StrikeDeath"
		light.DepthMode = Enum.HighlightDepthMode.Occluded
	end
	light.FillColor, light.OutlineColor = H.Fill, H.Edge
	light.FillTransparency, light.OutlineTransparency = 1, 1
	light.Adornee = m.target
	light.Parent = kit.host.folder()
	local shade = if m.share > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if shade then shades[m] = shade end
	local shown, torn, jerk = 0, 0, {} :: { [string]: { number } }
	local lit = false
	local flash: any, heart: any = nil, nil
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local e = if m.ends then now - m.ends else -1 -- since the light
			local t = now - m.last
			local going = if m.ends then 0 else smooth((t - row.Lasts) / R.Leaves)
			if (m.ends and e > E.Still + E.Rises) or going >= 1 or m.target.Parent == nil then return false end
			if e < 0 then
				-- it keeps eating while they stand, in jerks, never evenly
				shown += (m.weight * (1 - going) - shown) * math.min(1, dt * (if m.ends then 16 else 10))
				if now > torn and going <= 0 then
					torn = now + between(R.Every) * (if m.ends then 0.35 else 1)
					local r = m.rots[math.random(math.max(1, #m.rots))]
					if r then
						r.start = math.random()
						kit.burst(row, { if m.ends then "Drawn" else "Shred" }, r.limb.Position, m.course, Vector3.zero, 1, 1)
						for _, b in m.bounds do b.run += row.Bound.Jumps * math.random() end
					end
					for key, most in row.Jerk do jerk[key] = { (math.random() - 0.5) * most, (math.random() - 0.5) * most, (math.random() - 0.5) * most } end
				end
				local hold = math.clamp((torn - now) / R.Every[2], 0, 1) * (1 - going)
				for key, angles in jerk do StrikeHeavy.pull(m.target, key, angles, 0.8 * hold * m.weight) end
				light.FillTransparency = 1 - shown
				light.OutlineTransparency = 1 - H.Rim * math.min(1, shown * 1.6)
			end
			rule(row, m, now, dt, going)
			for _, r in m.rots do
				local age = now - r.born
				r.link.beam.Enabled = e < 0 and age > 0 and r.limb:IsDescendantOf(workspace)
				if r.link.beam.Enabled then
					local size = r.limb.Size
					local long, wide = size.Y * R.Over, math.max(size.X, size.Z) * R.Over
					local x = -r.limb.CFrame.YVector
					local grown = smooth(age / R.Grows)
					local middle = r.limb.Position
					r.link.a0.WorldCFrame, r.link.a1.WorldCFrame = CFrame.fromMatrix(middle - x * long / 2, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(middle + x * long / 2, x, StrikeHeavy.aside(x))
					r.link.beam.FaceCamera = true
					r.link.beam.Width0, r.link.beam.Width1 = wide * grown, wide * grown
					r.link.beam.TextureLength = long / R.Picture
					r.link.beam:SetTextureOffset(r.start)
					-- on the arm they hold out it thins between two blows: behind it is the hand that holds the weapon
					local front = if m.ends then 0 else row.Bound.Pale * smooth((t - row.Bound.Calm) / 0.25) * smooth(((m.root.Position - middle):Dot(m.away) - 0.3) / 0.5)
					r.link.beam.Transparency = NumberSequence.new(math.max(going, front))
				end
			end
			if shade then
				shade.dark += ((if e >= 0 then m.share * (1 - smooth((e - E.Quiet) / E.Rises)) elseif m.ends then m.share * 0.6 else 0) - shade.dark) * math.min(1, dt * 18)
				grade()
			end
			if e >= 0 then
				-- one light. Then it is over, all of it, at once
				if not lit then
					lit = true
					kit.shine(row, function(): Vector3? return if os.clock() - (m.ends :: number) < E.Light then m.root.Position else nil end, true)
					local K = row.Crit
					flash = kit.takeLink(kit.image("DeathFlash"), if m.crit then K.Tint else WHITE, 1, if m.crit then K.Behind else 2.2, 1)
					if m.crit then heart = kit.takeLink(kit.image("StrikeGlow"), H.Fill, 0, K.Behind + 0.5, 1) end
				end
				if flash then
					local u = e / E.Light
					local camera = workspace.CurrentCamera
					if u >= 1 or not camera then
						kit.giveAll({ flash })
						if heart then kit.giveAll({ heart }) end
						flash, heart = nil, nil
					else
						local size = E.Size * lerp(0.75, 1.1, u ^ 0.4) / 2 * (if m.crit then row.Crit.Size else 1)
						local up = camera.CFrame.UpVector
						flash.a0.WorldCFrame, flash.a1.WorldCFrame = CFrame.fromMatrix(m.root.Position + up * size, -up, camera.CFrame.RightVector), CFrame.fromMatrix(m.root.Position - up * size, -up, camera.CFrame.RightVector)
						flash.beam.FaceCamera = true
						flash.beam.Width0, flash.beam.Width1 = size * 2, size * 2
						flash.beam.Transparency = NumberSequence.new(math.clamp((u - 0.35) / 0.65, 0, 1) ^ 0.7)
						flash.beam.Enabled = true
						if heart then
							local dark = size * row.Crit.Heart
							heart.a0.WorldCFrame, heart.a1.WorldCFrame = CFrame.fromMatrix(m.root.Position + up * dark, -up, camera.CFrame.RightVector), CFrame.fromMatrix(m.root.Position - up * dark, -up, camera.CFrame.RightVector)
							heart.beam.FaceCamera = true
							heart.beam.Width0, heart.beam.Width1 = dark * 2, dark * 2
							heart.beam.Transparency = NumberSequence.new(math.clamp((u - 0.6) / 0.4, 0, 1)) -- the dark is the last to go
							heart.beam.Enabled = true
						end
					end
				end
				light.FillColor = if m.crit then H.Fill else H.Flash
				light.FillTransparency = lerp(0.05, 1, smooth((e - 0.05) / (E.Light - 0.05)))
				light.OutlineTransparency = if m.crit then light.FillTransparency else 1
				if m.crit then light.OutlineColor = row.Crit.Rim end
				-- the strings are cut
				local limp = smooth(e / E.Drops) * (1 - smooth((e - E.Still) / E.Rises))
				StrikeHeavy.buckle(m.target, E.Sinks * limp)
				for key, angles in row.Limp do StrikeHeavy.pull(m.target, key, angles, limp) end
			end
			return true
		end,
		done = function()
			for _, r in m.rots do kit.giveAll({ r.link }) end
			for _, b in m.bounds do kit.giveAll({ b.link }) end
			if flash then kit.giveAll({ flash }) end
			if heart then kit.giveAll({ heart }) end
			light.Adornee = nil
			light.FillTransparency, light.OutlineTransparency = 1, 1
			table.insert(lights, light)
			if shade then
				shades[m] = nil
				grade()
			end
			m.over = true
			-- the same body may already be a new mark
			if marks[m.target] == m then
				StrikeHeavy.letGo(m.target)
				marks[m.target] = nil
			end
			kit.release(row)
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeDeath.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and m.ends then
			if now < m.ends then return end -- it is being taken in already
			m.last = now
			m = nil :: any
		end
		if not m then
			if not kit.claim(row) then return end
			-- everything runs out the way the first blade went, across the fight
			local across = away:Cross(UP)
			local course = unit((if cutAlong(info):Dot(across) < 0 then -across else across) + UP * row.Bound.Up, across)
			local made: Mark = { target = info.target, root = root, away = away, course = course, behind = if course:Cross(UP):Dot(away) > 0 then 1 else -1, bounds = {}, hits = 0, last = now, weight = 0, rots = {}, ends = nil, share = share(row, root.Position, info), over = false, crit = false }
			m = made
			marks[info.target] = made
			decay(row, made)
		end
		m.hits += 1
		m.last = now
		m.away = away
		local n = math.min(m.hits, 3)
		local B = row.Bound
		if big then
			m.hits = #row.Rot.Limbs
			m.weight = row.Rot.Weight[4]
			m.crit = info.critical == true
			m.ends = now + row.End.Waits
			spread(row, m)
			draw(row, m, info.position, B.Count[4][q], B.Over)
			shatter(row, m, 4, nil, m.ends)
			after(row.End.Waits, function() help.touch("Bless", root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) end)
		else
			m.weight = row.Rot.Weight[n]
			spread(row, m)
			draw(row, m, info.position, B.Count[n][q], 0.05)
			shatter(row, m, n, info.position, nil, info.attacker)
			kit.burst(row, { "Shred" }, info.position, m.course, Vector3.zero, 1 + n, 1)
		end
	end,
}

function StrikeDeath.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeDeath.stats(): { marks: number }
	local n = 0
	for _ in marks do n += 1 end
	return { marks = n }
end

function StrikeDeath.stop()
	table.clear(marks)
	for _, light in lights do light:Destroy() end
	table.clear(lights)
	if plates then plates:destroy() end
	if broken then broken:Destroy() end
	plates, broken, loose = nil, nil, 0
end

return StrikeDeath
