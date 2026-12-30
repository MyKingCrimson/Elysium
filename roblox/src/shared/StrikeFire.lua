--!strict
-- Purpose: the fire strike as a heavy one (client; owner, Dec 30: the feeling of Yamamoto's last sword, "fickle magic that burns uncontrolably", heat one can see, fire only on contact and behind the one who is hit; "cleaner", with the cuneiform in it). The blade chars and shows no flame: with every hit one more sign burns through the coal. Every hit drives fire out of the victim's back. The last cut stays in the air; its fire burns off and leaves the signs it was written in, they go out one by one from its ends, fire's own sign last, which falls into itself and is burnt into the ground.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, lights and loop (through StrikeCombos.install); numbers in StrikeComboData.fireHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Blade = { a0: Attachment, a1: Attachment, long: number, untilT: number, heat: number, want: number, most: number, next: number, still: boolean }
type Mark = { target: Model, hits: number, last: number, foot: Vector3, normal: Vector3, dry: number, holes: number, touch: any, over: boolean, spent: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit, around, aside = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside
local onGround, after, cutOf = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.cutOf
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeFire = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local blades: { [Model]: Blade } = setmetatable({}, { __mode = "k" }) :: any
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

-- Pictures that do not glow by themselves must not shine at night.
local function dull(c: Color3): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), 0.62) else c
end

local function eased(t: number): number
	return 1 - (1 - math.clamp(t, 0, 1)) ^ 2.4
end

-- Air that wavers, in the only way the engine offers: clear glass bends what lies behind it (transparency above 1 together with a
-- Highlight, from graphics level 8 up; below quality 2 there is none). Glass hides beams and
-- particles behind it, so it stands on the far side of what burns, seen from this player's eye, and comes when the flames have gone.
local air: { model: Model?, light: Highlight?, free: { BasePart }, alive: number } = { free = {}, alive = 0 }

local function lens(): BasePart
	local model = air.model
	if not model or not model.Parent then
		local made, light = Instance.new("Model"), Instance.new("Highlight")
		made.Name = "StrikeAir"
		light.FillTransparency, light.OutlineTransparency = 1, 1
		light.DepthMode = Enum.HighlightDepthMode.Occluded
		light.Parent = made
		made.Parent = workspace
		air.model, air.light, model = made, light, made
	end
	local part = table.remove(air.free)
	if not part then
		part = Instance.new("Part")
		part.Name, part.Shape, part.Material = "StrikeAir", Enum.PartType.Ball, Enum.Material.Glass
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	end
	part.Transparency = 4
	part.Parent = model
	return part
end

local function waver(row: any, at: () -> Vector3?, size: number, life: number)
	local A = row.Air
	local last = at()
	if not last then return end
	if air.alive >= A.Most[kit.host.level()] then return end
	air.alive += 1
	local part = lens()
	if air.light then air.light.Enabled = true end
	local t0, seed = os.clock(), math.random() * 9
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / life
			if u >= 1 then return false end
			last = at() or last
			local camera = workspace.CurrentCamera
			local sight = unit(last - (if camera then camera.CFrame.Position else last), UP)
			local far = size * math.max(0.05, math.max(0, math.sin(math.pi * u)) ^ 0.6)
			part.Size = Vector3.new(far, far, far)
			part.CFrame = CFrame.new(last + sight * (A.Beyond + far * 0.5) + UP * (A.Rise * (now - t0)) + aside(sight) * (0.3 * math.sin(now * 5 + seed)))
			return true
		end,
		done = function()
			air.alive -= 1
			part.Parent = nil
			table.insert(air.free, part)
			if air.alive <= 0 and air.light then air.light.Enabled = false end
		end,
	})
end

-- One straight piece of a picture between two points.
local function lay(link: any, a: Vector3, b: Vector3, wide0: number, wide1: number, y: Vector3?)
	local x = unit(b - a, UP)
	local side = if y then unit(y - x * y:Dot(x), aside(x)) else aside(x)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, x, side), CFrame.fromMatrix(b, x, side)
	link.beam.FaceCamera = y == nil
	local even = (b - a).Magnitude / 3 -- a third each: the only curve on which the picture is not squeezed towards the middle
	link.beam.CurveSize0, link.beam.CurveSize1 = even, even
	link.beam.Width0, link.beam.Width1 = wide0, wide1
	link.beam.Enabled = true
end

---------------------------------------------------------------------------
-- The blade that holds it: from the first cut until a while after the last
---------------------------------------------------------------------------
local function ends(b: Blade): (Vector3, Vector3)
	local tip = b.a1.WorldPosition
	return tip + unit(b.a0.WorldPosition - tip, -UP) * b.long, tip
end

-- See-through from the hilt on, there from `far` of its length before the point: 0 = nothing, 1 = all of it.
local function fromPoint(far: number, soft: number, clear: number, rest: number?, cooled: number?): NumberSequence
	local dead = rest or 1 -- how see-through the other part is
	local old = math.max(clear, cooled or clear) -- and at the point, where it began
	if far >= 0.97 then return NumberSequence.new(clear, old) end
	if far <= 0.03 then return NumberSequence.new(dead) end
	local u = 0.95 - 0.91 * far
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, dead), NumberSequenceKeypoint.new(math.max(0.01, u - soft), dead), NumberSequenceKeypoint.new(math.min(0.99, u + 0.01), clear), NumberSequenceKeypoint.new(1, lerp(clear, old, far)) })
end

local function hold(row: any, body: Model, big: boolean)
	local B = row.Blade
	local now = os.clock()
	local b = blades[body]
	local function long(a0: Attachment, a1: Attachment): number
		return math.min(B.Most, (a0.WorldPosition - a1.WorldPosition).Magnitude / (if big then 1 else B.Shown))
	end
	if b then
		b.untilT = now + B.Stays
		b.long = math.max(0.5, math.min(b.long, long(b.a0, b.a1)))
		return
	end
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return end
	local blade: Blade = { a0 = base, a1 = tip, long = math.max(0.5, long(base, tip)), untilT = now + B.Stays, heat = 0, want = B.Heat[1], most = 0, next = now, still = false }
	blades[body] = blade
	local coal, edge = kit.takeLink(kit.image("FireBlade"), dull(B.Tint), 0, 0.28, 16), kit.takeLink(kit.image("FireEdge"), B.Tint, if kit.isNight() then 1 else B.Emission, 0.32, 16)
	local seed = math.random() * 9
	kit.host.run({
		step = function(t: number, dt: number): boolean
			if t >= blade.untilT + B.Leaves or not blade.a1:IsDescendantOf(workspace) then return false end
			local gone = math.clamp((t - blade.untilT) / B.Leaves, 0, 1)
			blade.heat += (blade.want - blade.heat) * math.min(1, dt * (if blade.want > blade.heat then 16 else 7))
			local heat = blade.heat * (1 - gone)
			local p, q = ends(blade)
			-- it is barely held in: the glow never burns evenly
			local flutter = 1 + 0.1 * math.sin(t * 9 + seed) + 0.06 * math.sin(t * 23 + seed * 2)
			lay(coal, p, q, B.Wide, B.Wide)
			-- it chars the weapon from the point down, a quarter with every hit: the rest is still the player's own blade
			blade.most = math.max(blade.most, heat)
			coal.beam.Transparency = fromPoint(blade.most, 0.1, gone ^ 2)
			lay(edge, p, q, B.Wide, B.Wide)
			-- and in each charred quarter one sign burns through; when it lets go they die down from the hilt on, to a last dull glow
			edge.beam.Transparency = fromPoint(heat, 0.02, gone, if blade.most >= 0.97 then lerp(B.Dull, 1, gone) else nil, B.Cooled) -- the newest burns brightest
			edge.beam.Brightness = lerp(B.Bright[1], B.Bright[2], heat) * flutter
			if blade.still or gone > 0 then return true end
			if t >= blade.next then
				-- no flame shows on it: only the air round it says how hot it is
				blade.next = t + B.HazeEvery[kit.host.level()] * lerp(1.5, 0.8, heat)
				local k = 0.25 + 0.65 * math.random()
				waver(row, function(): Vector3?
					if not blade.a1:IsDescendantOf(workspace) then return nil end
					local a, c = ends(blade)
					return a:Lerp(c, k)
				end, lerp(2.4, 4.6, heat), 0.55)
			end
			return true
		end,
		done = function()
			if blades[body] == blade then blades[body] = nil end
			kit.giveAll({ coal, edge })
		end,
	})
end

-- What it burns makes the blade hotter.
local function warm(body: Model?, heat: number)
	local b = if body then blades[body] else nil
	if b then b.want, b.next = math.max(b.want, heat), os.clock() + 0.45 end
end

---------------------------------------------------------------------------
-- What the edge touches is gone: a line, a hole that eats on like burning paper
---------------------------------------------------------------------------
local function cutLine(row: any, at: Vector3, along: Vector3, size: number)
	local L = row.Line
	local core, glow = kit.takeLink(kit.image("StrikeGlow"), L.Core, 1, 1.9, 1), kit.takeLink(kit.image("StrikeGlow"), L.Glow, L.Emission, 1.7, 1)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= L.Life then return false end
			local u = math.max(0, t - L.Holds) / (L.Life - L.Holds)
			local far = along * (L.Long * size * lerp(0.75, 1.1, eased(t / L.Life)))
			for i, link in { core, glow } do
				local wide = (if i == 1 then L.Wide else L.Wide * 5) * size * (1 - u) ^ 1.3
				lay(link, at - far, at + far, wide, wide)
				link.beam.Brightness = if i == 1 then 3 else 1.6
				link.beam.Transparency = NumberSequence.new(if i == 1 then 0 else 0.35 + 0.65 * u)
			end
			return true
		end,
		done = function() kit.giveAll({ core, glow }) end,
	})
end

local function eat(row: any, m: Mark, info: HitInfo, root: BasePart, along: Vector3, size: number)
	local H = row.Hole
	local limb, near = root, math.huge
	for _, name in H.Limbs do
		local part = info.target:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local d = (part.Position - info.position).Magnitude
			if d < near then limb, near = part, d end
		end
	end
	local out = unit((if info.attacker and kit.rootOf(info.attacker) then kit.rootOf(info.attacker).Position - root.Position else -info.blow) * FLAT, -info.blow)
	local place = limb.Position + out * (math.min(limb.Size.X, limb.Size.Z) * 0.5 + 0.07) + UP * math.clamp(info.position.Y - limb.Position.Y, -limb.Size.Y * 0.3, limb.Size.Y * 0.3)
	local at, x, z = limb.CFrame:PointToObjectSpace(place), limb.CFrame:VectorToObjectSpace(along), limb.CFrame:VectorToObjectSpace(out)
	local function where(): Vector3? return if limb:IsDescendantOf(workspace) then limb.CFrame:PointToWorldSpace(at) else nil end
	if m.holes >= H.Most then return end
	m.holes += 1
	local link = kit.takeLink(kit.image("FireEaten"), H.Tint, H.Emission, 0.06 + 0.03 * m.holes, 1)
	local cut, halo = kit.takeLink(kit.image("StrikeGlow"), row.Line.Core, 1, 0.24, 1), kit.takeLink(kit.image("StrikeGlow"), row.Line.Glow, 0.8, 0.2, 1)
	local t0 = os.clock()
	local ended: number? = nil
	kit.host.run({
		step = function(now: number): boolean
			local p = where()
			if not p then return false end
			local t = now - t0
			if m.over and not ended then ended = now end
			local leaves = if ended then (now - ended) / H.Leaves else 0
			if leaves >= 1 then return false end
			-- by jerks, as paper burns
			local grown = H.Size * size * (0.18 + 0.82 * eased(t / H.Grows + 0.05 * math.sin(t * 27))) * (1 - leaves ^ 2)
			local dir, face = unit(limb.CFrame:VectorToWorldSpace(x), UP), unit(limb.CFrame:VectorToWorldSpace(z), Vector3.zAxis)
			dir = unit(dir - face * dir:Dot(face), aside(face))
			lay(link, p - dir * grown * 1.35, p + dir * grown * 1.35, grown * 2, grown * 2, face:Cross(dir))
			local cold = math.clamp((t - H.Glows) / H.Cools, 0, 1)
			link.beam.Brightness = lerp(H.Bright, 0.8, cold)
			link.beam.Color = ColorSequence.new(H.Tint:Lerp(dull(H.Cold), cold))
			link.beam.Transparency = NumberSequence.new(leaves)
			-- the cut itself, white hot, sunk into them; it goes out from its ends
			local w = math.clamp(t / H.White, 0, 1)
			cut.beam.Enabled, halo.beam.Enabled = w < 1, w < 1
			if w < 1 then
				local far = H.Size * size * lerp(1.5, 0.5, w ^ 2)
				lay(halo, p - dir * far * 1.25, p + dir * far * 1.25, H.Cut * size * 5 * (1 - 0.5 * w), H.Cut * size * 5 * (1 - 0.5 * w), face:Cross(dir))
				lay(cut, p + face * 0.03 - dir * far, p + face * 0.03 + dir * far, H.Cut * size * 1.6 * (1 - w ^ 2), H.Cut * size * 1.6 * (1 - w ^ 2), face:Cross(dir))
				halo.beam.Brightness, cut.beam.Brightness = 2, 3
				halo.beam.Transparency = NumberSequence.new(0.1 + 0.9 * w ^ 2)
				cut.beam.Transparency = NumberSequence.new(0)
			end
			return true
		end,
		done = function()
			m.holes -= 1
			kit.giveAll({ link, cut, halo })
		end,
	})
end

-- The heat alone kills the ground round them: it dries, no flame touches it.
local function parch(row: any, m: Mark)
	local G = row.Dry
	local size = 0.4
	local ended: number? = nil
	onGround("FireDry", dull(G.Tint), 0, 1, 0, m.foot, m.normal, function(_: number): number?
		size += (m.dry - size) * 0.07
		if m.over then ended = ended or os.clock() end
		return if ended and os.clock() - ended > G.Stays then nil else size
	end, function(t: number): number
		return lerp(1 - G.Strong * math.min(1, t / 0.4), 1, if ended then ((os.clock() - ended) / G.Stays) ^ 2 else 0)
	end)
end

---------------------------------------------------------------------------
-- Fire: only where a blow lands, and only out of the back of the one it hit
---------------------------------------------------------------------------
local function awayFrom(info: HitInfo, root: BasePart): Vector3
	local from = if info.attacker then kit.rootOf(info.attacker) else nil
	return unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
end

-- A blow drives the flames through them: a spray of tongues that leaves on the far side.
local function spray(row: any, root: BasePart, away: Vector3, along: Vector3, count: number, size: number)
	for i = 1, count do
		after(0.05 * (i - 1) / count, function()
			if not root:IsDescendantOf(workspace) then return end
			local side = (2 * (i - 0.5) / count - 1)
			local way = unit(away + along * side * 0.75 + UP * (0.25 + 0.5 * math.random()), away)
			kit.burst(row, { "Jet" }, root.Position + away * (0.9 + size * 0.35) + along * side * 0.7 + UP * (math.random() - 0.3), way, Vector3.zero, 1, size * lerp(0.7, 1.2, math.random()))
		end)
	end
end

local function outBehind(row: any, info: HitInfo, root: BasePart, along: Vector3, n: number)
	local J = row.Jets
	local away = awayFrom(info, root)
	spray(row, root, away, along, J.Count[kit.host.level()] + n, J.Size[n])
	-- and the air behind them wavers after it
	for i = 1, J.Haze[kit.host.level()] do
		local at = root.Position + away * (0.8 + i) + UP * 1.8
		after(0.3 + 0.12 * i, function() waver(row, function(): Vector3? return at end, 3.2 + 0.8 * n, 1.1) end)
	end
end

-- The power move's fire: a fan that opens away from the one who was struck.
local function fan(row: any, info: HitInfo, root: BasePart, m: Mark, along: Vector3, away: Vector3)
	local F = row.Fan
	local q = kit.host.level()
	local own = kit.isMe(info.target)
	spray(row, root, away, along, F.Jets[q], F.JetSize)
	for _, line in F.Rows do
		local count = line.Count[q]
		for i = 1, count do
			local u = 2 * (i - 0.5) / count - 1
			after(line.At + 0.04 * math.random(), function()
				local p = m.foot + away * (line.Away * (1 - 0.18 * u * u) + math.random() - 0.5) + along * (u * line.Wide + (math.random() - 0.5) * 1.2)
				local at = help.onSlope(m.foot, m.normal, p.X, p.Z)
				local size = between(line.Size) * lerp(1.1, 0.55, math.abs(u) ^ 1.2) * (if math.random() < 0.25 then 0.65 else 1)
				local camera = workspace.CurrentCamera
				local eye = if camera then camera.CFrame.Position else nil
				if own then size *= F.Own end
				if eye then size *= math.clamp((eye - at).Magnitude / F.Close, 0.45, 1) end -- right before the camera: small and fine
				if eye and (eye - root.Position):Dot(away) > 0 then size *= F.Before end -- between this player's eye and the fight it stays low
				kit.burst(row, { "Pillar" }, at + UP * (size * F.Foot), UP, away * F.Leans, 1, size / 10)
			end)
		end
	end
	local t0 = os.clock()
	kit.shine(row, function(): Vector3? return if os.clock() - t0 < 0.4 then root.Position + away * 3 + UP else nil end, true)
	local G = row.Pool
	onGround("StrikeGlow", G.Tint, if kit.isNight() then 1 else G.Emission, G.Bright, 0.02, m.foot + away * 4, m.normal, function(t: number): number?
		return if t < G.Lives then G.Size else nil
	end, function(t: number): number
		return 1 - (1 - G.Alpha) * math.min(1, t / G.Rises) * (1 - math.max(0, t - G.Rises) / (G.Lives - G.Rises)) ^ 0.8 * (1 + 0.06 * math.sin(t * 40))
	end)
	for i = 1, F.Haze[q] do
		after(0.85 + 0.06 * i, function() -- where it burnt, the ground gives the heat back
			local p = m.foot + away * lerp(2, 9, math.random()) + along * ((math.random() - 0.5) * 11)
			local at = help.onSlope(m.foot, m.normal, p.X, p.Z) + UP * lerp(1.5, 4, math.random())
			waver(row, function(): Vector3? return at end, lerp(5, 7, math.random()), lerp(1.1, 1.7, math.random()))
		end)
	end
end

---------------------------------------------------------------------------
-- The last cut stays in the air, draws everything into itself and is gone
---------------------------------------------------------------------------
-- A bow between two points that swells toward `away`.
local function bow(link: any, middle: Vector3, along: Vector3, away: Vector3, half: number, swell: number, wide: number)
	local a, c = middle - along * half - away * swell * 0.5, middle + along * half - away * swell * 0.5
	local x0, x1 = unit(along * half + away * swell * 1.9, along), unit(along * half - away * swell * 1.9, along)
	local up = unit(along:Cross(away), UP)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, x0, up:Cross(x0)), CFrame.fromMatrix(c, x1, up:Cross(x1))
	link.beam.FaceCamera = true
	link.beam.CurveSize0, link.beam.CurveSize1 = half * 0.7, half * 0.7
	link.beam.Width0, link.beam.Width1 = wide, wide
	link.beam.Enabled = true
end

-- There only between two places left and right of its middle: 0 = nothing, 1 = all of it. Hard ends.
local function middlePart(far: number): NumberSequence
	if far >= 1 then return NumberSequence.new(0) end
	if far <= 0 then return NumberSequence.new(1) end
	local a = 0.5 - far * 0.5
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(math.max(0.001, a - 0.012), 1), NumberSequenceKeypoint.new(a + 0.012, 0), NumberSequenceKeypoint.new(1 - a - 0.012, 0), NumberSequenceKeypoint.new(math.min(0.999, 1 - a + 0.012), 1), NumberSequenceKeypoint.new(1, 1) })
end

-- What stays of it: fire's seal, burnt into the ash. It glows for a moment, cools to coal, and the wind takes it.
local function sealed(row: any, at: Vector3, normal: Vector3, ahead: Vector3)
	local Z = row.Seal
	local function size(ends: number): (number) -> number?
		return function(t: number): number? return if t < ends then Z.Size else nil end
	end
	local function even(beam: Beam) -- enough pieces to be written along it, all equally long
		beam.Segments, beam.CurveSize0, beam.CurveSize1 = 12, Z.Size * 2 / 3, Z.Size * 2 / 3
	end
	onGround("FireSeal", dull(Z.Coal), 0, 1, 0.08, at, normal, size(Z.Stays), function(): number return 0 end, ahead, 1, function(beam: Beam, t: number)
		even(beam)
		local u = 1.3 * (t - Z.Stays + Z.Leaves) / Z.Leaves -- blown away from one side
		beam.Transparency = if u <= 0 then NumberSequence.new(1 - Z.Strong * math.clamp((t - Z.Runs) / 0.2, 0, 1)) else NumberSequence.new({ NumberSequenceKeypoint.new(0, math.min(1, 1 - Z.Strong + u * 3)), NumberSequenceKeypoint.new(math.clamp(u, 0.01, 0.98), 1 - Z.Strong * math.clamp(1.3 - u, 0, 1)), NumberSequenceKeypoint.new(1, 1 - Z.Strong * math.clamp(1.3 - u, 0, 1)) })
	end)
	onGround("FireSeal", Z.Hot, if kit.isNight() then 1 else 0.6, Z.Bright, 0.14, at + normal * 0.03, normal, size(Z.Glows), function(): number return 0 end, ahead, 1, function(beam: Beam, t: number)
		even(beam)
		local cold = math.clamp(t / Z.Glows, 0, 1)
		beam.Color = ColorSequence.new(if cold < 0.3 then Z.Hot:Lerp(Z.Warm, cold / 0.3) else Z.Warm:Lerp(Z.Dying, (cold - 0.3) / 0.7))
		local runs = 1.15 * t / Z.Runs -- it is written from the near side to the far one
		beam.Transparency = if runs >= 1.1 then NumberSequence.new(cold ^ 2.2) else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(math.clamp(runs - 0.08, 0.001, 0.99), 0), NumberSequenceKeypoint.new(math.clamp(runs, 0.01, 0.999), 1), NumberSequenceKeypoint.new(1, if runs >= 1 then 0 else 1) })
	end)
end

local function lastCut(row: any, info: HitInfo, root: BasePart, m: Mark, along: Vector3, seen: number)
	local P = row.Last
	local q = kit.host.level()
	local away = awayFrom(info, root)
	local across = unit(away:Cross(UP), Vector3.xAxis)
	if across:Dot(along) < 0 then across = -across end
	-- it keeps the slope of the blow, but never stands on end
	local line = unit(across + UP * math.clamp(along.Y / math.max(0.3, math.abs(along:Dot(across))), -P.Tilt, P.Tilt), across)
	-- the signs stand upright for this player, whichever way the blow went
	local camera = workspace.CurrentCamera
	if camera and line:Dot(camera.CFrame.RightVector) < 0 then line = -line end
	local cutWay = line
	local middle = Vector3.new(root.Position.X, math.max(info.position.Y, m.foot.Y + 2.6) + P.Up, root.Position.Z) + away * P.Behind
	local body, script = kit.takeLink(kit.image("FireSlash"), P.Tint, P.Emission, 0.6, 21), kit.takeLink(kit.image("FireScript"), P.Tint, if kit.isNight() then 1 else P.Emission, 0.7, 21)
	local strip = kit.takeLink(kit.image("StrikeGlow"), P.Glow, if kit.isNight() then 1 else 0.7, 0.06, 1)
	local b = if info.attacker then blades[info.attacker] else nil
	if b then b.still, b.want = true, 1 end
	local s = { dark = 0, hard = 0, ease = 0, look = row.Screen }
	shades[s] = s
	fan(row, info, root, m, across, away)
	m.dry = row.Dry.Size[4]
	m.touch = help.touch("Burn", m.foot + away * 4, { Size = row.TouchSize, Strength = 1, Seconds = 1.2, Id = m }) or m.touch
	local t0, last = os.clock(), middle
	local pairs_ = (P.Signs - 1) // 2
	local alone = P.Falls + pairs_ * P.Each -- from here on only the middle sign is left
	local falls = alone + P.Alone
	kit.shine(P, function(): Vector3? return if os.clock() - t0 < falls then last else nil end, true)
	local hazeAt, out, gone = P.Dark + 0.3, 0, false
	local dodge, free = 0, 0
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local t = now - t0
			if t >= falls + P.In + row.Screen.AfterFor then return false end
			-- the fire dies, the world goes dark, and only the cut is left
			local dim = math.clamp((t - P.Dark) / 0.16, 0, 1) * (1 - math.clamp((t - falls - P.In) / row.Screen.AfterFor, 0, 1))
			s.dark = seen * dim
			grade()
			if b and t > 0.1 then b.want = 0 end -- it has let go of all of it: the blade is only coal now
			if t < falls + P.In then
				local open = eased(t / P.Opens)
				local ready, w = math.clamp((t - alone) / P.Alone, 0, 1), math.clamp((t - falls) / P.In, 0, 1)
				-- one breath in the last sign, then it falls into its own middle, faster and faster
				local scale = open * (1 + 0.22 * math.sin(math.pi * 0.5 * ready)) * (1 - w ^ 1.8)
				-- once its fire is off it is light, and floats up over them, where it can be read
				local up = math.clamp((t - P.Bares[1]) / (P.Falls - P.Holds - P.Bares[1]), 0, 1)
				local k = up * up * (3 - 2 * up)
				if camera and up < 1 then line = unit(cutWay:Lerp((camera.CFrame.RightVector * FLAT + UP * cutWay.Y * 0.5).Unit, k * P.Turns), cutWay) end -- and turns to who looks at it
				if up > 0 and t < falls and b and b.a1:IsDescendantOf(workspace) and camera then
					-- where the striker's weapon would stand before it, the last sign floats to the free side
					local eye = camera.CFrame.Position
					local ray = b.a1.WorldPosition:Lerp(b.a0.WorldPosition, 0.45) - eye
					local want = 0
					if ray:Dot(away) > 1 then
						local side = (eye + ray * ((middle - eye):Dot(away) / ray:Dot(away)) - middle):Dot(line)
						if free == 0 and up > 0.4 then free = if side > 0 then -1 else 1 end
						want = free * math.clamp(P.Clears + free * side, 0, P.Clears * 1.5)
					end
					dodge += (want - dodge) * math.min(1, dt * 7)
				end
				local drift = middle + away * 0.5 * t + UP * (P.Floats * k) + line * dodge
				last = drift
				local half, wide = math.max(0.05, P.Half * scale), P.Wide * scale
				local swell = P.Swell * scale * (1 - 0.7 * k)
				bow(body, drift, line, away, half, swell, wide)
				bow(script, drift, line, away, half, swell, wide)
				-- its fire burns off from the ends and bares what it was written in
				body.beam.Transparency = middlePart(1 - math.clamp((t - P.Bares[1]) / (P.Bares[2] - P.Bares[1]), 0, 1))
				body.beam.Brightness = 1.7
				-- the signs go out in pairs; the light of each runs to the middle
				local lost = if t < P.Falls then 0 else math.min(pairs_, math.floor((t - P.Falls) / P.Each) + 1)
				script.beam.Transparency = if t < P.Bares[1] then NumberSequence.new(1) else middlePart((P.Signs - 2 * lost) / P.Signs)
				script.beam.Brightness = lerp(P.Bright[1], P.Bright[2], math.max(lost / pairs_ * 0.5, ready))
				local low = UP * (drift.Y - m.foot.Y - 0.14)
				local lit = P.Half * (P.Signs - 2 * lost) / P.Signs
				lay(strip, drift - low - across * lit, drift - low + across * lit, P.Strip, P.Strip, m.normal:Cross(across))
				strip.beam.Transparency = NumberSequence.new(lerp(1, 0.45, dim))
				while out < lost do
					out += 1
					local far = P.Half * (P.Signs + 1 - 2 * out) / P.Signs
					for side = -1, 1, 2 do
						local from = drift + line * (side * far * 0.97) - away * (P.Swell * 0.5 * (far / P.Half) ^ 2 - P.Swell * 0.2)
						for _ = 1, P.Runs[q] do
							kit.burst(row, { "Ember" }, from + line * (math.random() - 0.5) * 1.2 + UP * (math.random() * 1.1), unit(-line * side + UP * (math.random() - 0.5) * 0.12, UP), Vector3.zero, 1, far / 5)
						end
					end
				end
				if t > hazeAt then
					hazeAt = t + P.HazeEvery[q]
					local at = drift + line * ((math.random() - 0.5) * 1.5 * P.Half) + UP * 0.6
					waver(row, function(): Vector3? return at end, 3.4, 0.7)
				end
				return true
			end
			if not gone then
				gone = true
				body.beam.Enabled, script.beam.Enabled, strip.beam.Enabled = false, false, false
				local at = last
				-- nothing flies out of it but heat
				for i = 1, P.Shakes[q] do
					local way = line * (2 * i / (P.Shakes[q] + 1) - 1)
					local born = os.clock()
					waver(row, function(): Vector3? return at + UP + way * (1 + 5 * eased((os.clock() - born) / 0.8)) end, lerp(5, 7.5, math.random()), 1.2)
				end
				local p = m.foot + away * row.Seal.Behind
				sealed(row, help.onSlope(m.foot, m.normal, p.X, p.Z), m.normal, away)
			end
			return true
		end,
		done = function()
			shades[s] = nil
			grade()
			kit.giveAll({ body, script, strip })
			if b then b.still, b.want = false, 0 end
			m.spent = true
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeFire.element = {
	start = function(s: any)
		hold(s.row, s.body, s.strength >= s.row.BigFrom)
		StrikeHeavy.band(s)
	end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.spent or m.over or ((m.foot - foot) * FLAT).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, hits = 0, last = now, foot = foot, normal = normal, dry = 0.4, holes = 0, touch = nil, over = false, spent = false }
			m = made
			marks[info.target] = made
			parch(row, made)
			kit.host.run({
				step = function(t: number): boolean return t - made.last < row.Lasts end,
				done = function()
					made.over = true
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		local n = math.min(m.hits, 3)
		local _, along = cutOf(info)
		cutLine(row, info.position, along, if big then 1.4 else 0.75 + 0.25 * n)
		eat(row, m, info, root, along, if big then 1.4 else 0.7 + 0.2 * n)
		if big then
			lastCut(row, info, root, m, along, share(row, m.foot, info))
		else
			m.dry = math.max(m.dry, row.Dry.Size[n])
			-- its light falls on their whole side and on the grass, further with every hit
			local G = row.Glow[n]
			onGround("StrikeGlow", G.Light.Color, if kit.isNight() then 1 else 0.7, 0.8, 0.02, foot, normal, function(t: number): number?
				return if t < G.Lives then G.Size * lerp(0.8, 1, eased(t / G.Lives)) else nil
			end, function(t: number): number return 1 - G.Strong * math.min(1, t / 0.04) * (1 - t / G.Lives) end)
			kit.shine(G, function(): Vector3? return if os.clock() - now < 0.12 then info.position - info.blow else nil end, true)
			warm(info.attacker, row.Blade.Heat[n + 1])
			outBehind(row, info, root, along, n)
			m.touch = help.touch("Burn", m.foot, { Size = row.Dry.Size[n] * 0.5, Strength = 0.3 + 0.1 * n, Seconds = 0.6, Id = m }) or m.touch
		end
	end,
}

function StrikeFire.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeFire.stats(): { fires: number }
	local n = 0
	for _ in marks do n += 1 end
	return { fires = n }
end

function StrikeFire.stop()
	table.clear(marks)
	table.clear(blades)
	if air.model then air.model:Destroy() end
	for _, part in air.free do part:Destroy() end
	air = { free = {}, alive = 0 }
end

return StrikeFire
