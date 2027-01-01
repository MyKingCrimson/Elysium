--!strict
-- Purpose: the water answers a sea animal near the eye: silt it throws up, air it lets go, specks dragged along behind a push, the streak of a limb that strikes, the kraken's dark cloud, eyes that give the lamp's light back, spray where a back breaks the surface.
-- Dependencies: SeaAnimal (where its bones are), SeaAnimalBlows (when which limb strikes), SeaAnimalLiving (when it breathes), Sea, ElysiumTheme.Dive, QualityService. Client only.
-- Public: new(kind, size, parent) -> w; w:step(life, where, turns, now, act, seed, open, ground, tone, lit, eye); w:destroy(); Kinds, Near, Most (animals at once by quality level).
--
-- Everything follows from what the body does this moment (its push, its blow, how near the ground it is); nothing here decides anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent :: any
local SeaAnimal = require(here:WaitForChild("SeaAnimal")) :: any
local Blows = require(here:WaitForChild("SeaAnimalBlows")) :: any
local Living = require(here:WaitForChild("SeaAnimalLiving")) :: any
local Will = require(here:WaitForChild("SeaAnimalWill")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local Water = {}
local v = Vector3.new
local SOFT = "rbxasset://textures/particles/smoke_main.dds"

Water.Bubble = SOFT -- small it is a soft round drop; a painted bubble takes its place once one may be uploaded
Water.Near, Water.Gone = 120, 140 -- studs from the eye at which the water round an animal is drawn; at which that ends
Water.Most = { [0] = 1, 2, 4, 6 }
local LOOK = {
	Share = { [0] = 0.35, 0.6, 1, 1.3 }, -- of every number of specks and puffs
	Wake = 26, WakeFrom = 0.3, -- specks a second behind a full push; from which push on
	Silt = 15, SiltUp = 11, -- puffs a second over the ground; studs over it at which a passing body still stirs it (times its size)
	Pale = 0.22, -- share of light in stirred ground: it hangs in the water and catches more of it than the floor it came from
	Edge = 1.7, -- how wide that streak is at the tip
	Half = 30, -- studs (times its size) from the eye beyond which it is worked out every second picture
	Streak = 0.34, -- seconds the streak of a striking limb stays
	Breath = { 7, 0.7 }, -- seconds from one string of bubbles to the next, and how long it lasts
	Shine = { 62, 0.28 }, -- studs at which an eye still gives the lamp back; the size of the spark
	Vortex = { 0.5, 0.55 }, -- from which push on the tail leaves a thin thread of turned water; how long it hangs there
	Rings = 1.1, -- seconds between rings round a back that lies at the surface
}

-- Points past the last joint of its neck, in the animal at rest (x ahead, y up, z to its right): mouth or nostrils, one eye (the other mirrors it; on = the joint it sits on, when that is not the neck's last one, and the other side's chain).
-- air = it lets go strings of bubbles; silt = how much ground it stirs; burst = bubbles torn loose by its blow; streak = limbs that draw a line through the water; ink = it hides in a cloud; hole = where it breathes out at the surface.
Water.Kinds = {
	cobbleshark = { mouth = v(3.4, -0.5, 0), eye = v(1.4, 1.12, 2.13), on = { "fore", 2 }, silt = 1.5, burst = 8 },
	seal = { mouth = v(3.5, -0.4, 0), eye = v(1.21, 0.46, 1.21), air = 9, silt = 0.3, burst = 16, hole = v(3.2, 0.3, 0) },
	ray = { mouth = v(3.3, -0.2, 0), eye = v(4.5, 0.93, 0.78), on = { "wingR", 1, "wingL" }, silt = 1.1, burst = 5, streak = { "back" } },
	thresher = { mouth = v(3.3, -0.3, 0), eye = v(1.2, 0.39, 1.5), silt = 0.4, burst = 30, streak = { "back" } },
	saltdrake = { mouth = v(3.2, 0.1, 0), eye = v(1.15, 0.56, 1.72), air = 5, silt = 0.9, burst = 12 },
	viper = { mouth = v(5, -0.6, 0), eye = v(3.28, 0.96, 1.45), silt = 0.4, burst = 6 },
	whale = { mouth = v(13, -1.5, 0), eye = v(-0.61, 1.23, 5.81), on = { "jaw", 1 }, air = 14, silt = 0.8, burst = 34, streak = { "back" }, hole = v(0.6, 5, 0) },
	caskbreaker = { mouth = v(2.6, 0, 0), silt = 1.3, burst = 40 },
	kraken = { mouth = v(1, -1.2, 0), eye = v(1.86, -0.17, 2.33), on = { "back", 1 }, silt = 0.5, burst = 10, streak = { "whipL", "whipR" }, ink = 24 },
} :: { [string]: any }

local spread = 0 -- how far each speck's own size may lie from the line, as a share of it: no two bubbles are alike
local function key(...: number): NumberSequence
	local list, all = {}, { ... }
	for i = 1, #all, 2 do
		table.insert(list, NumberSequenceKeypoint.new(all[i], all[i + 1], all[i + 1] * spread))
	end
	return NumberSequence.new(list)
end

local function uneven(share: number, ...: number): NumberSequence
	spread = share
	local s = key(...)
	spread = 0
	return s
end

local Self = {}
Self.__index = Self

function Water.new(kind: string, size: number, parent: Instance): any
	local own = Water.Kinds[kind]
	local holder = Instance.new("Part")
	holder.Name, holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = "SeaAnimalWater", true, false, false, false, false
	holder.Transparency, holder.Size, holder.CFrame = 1, Vector3.one, CFrame.new()
	local w = setmetatable({ kind = kind, own = own, size = size, holder = holder, streaks = {}, eyes = {}, last = nil :: number?, acted = nil :: number?, fright = nil :: number?, ring = 0, stirred = 0, rate = {} }, Self)
	local function point(): Attachment
		local a = Instance.new("Attachment")
		a.Parent = holder
		return a
	end
	local function puff(at: Attachment, color: Color3, sizes: NumberSequence, clear: NumberSequence, life: { number }, speed: { number }, wide: number, soft: boolean): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = if soft then SOFT else Water.Bubble -- the engine's own picture is a star: that is glitter, not water
		if soft then
			e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-14, 14)
		end
		e.Color, e.Size, e.Transparency = ColorSequence.new(color), sizes, clear
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(life[1], life[2]), NumberRange.new(speed[1], speed[2]), Vector2.new(wide, wide)
		e.LightInfluence, e.LightEmission, e.Rate = 0.9, 0, 0
		e.Parent = at
		return e
	end
	local D = Theme.Dive
	w.mouth, w.tail, w.ground, w.tip, w.heart = point(), point(), point(), point(), point()
	-- air: small, rising, a little to the sides
	w.air = puff(w.mouth, D.Bubble, uneven(0.6, 0, 0.25 * size, 1, 0.75 * size), key(0, 0.25, 0.8, 0.45, 1, 1), { 1.8, 3.2 }, { 1, 2.5 }, 26, false)
	w.burst = puff(w.tip, D.Bubble, uneven(0.65, 0, 0.3 * size, 0.2, 0.75 * size, 1, 0.45 * size), key(0, 0.1, 0.6, 0.4, 1, 1), { 0.7, 1.9 }, { 2, 9 }, 180, false)
	w.air.Acceleration, w.burst.Acceleration, w.burst.Drag = v(0, 6, 0), v(0, 5, 0), 3
	-- specks that were hanging still and are dragged along
	w.wake = puff(w.tail, D.Mote, key(0, 0.1, 0.3, 0.26, 1, 0.1), key(0, 1, 0.15, 0.2, 1, 1), { 0.9, 2.2 }, { 1, 4 }, 180, false)
	w.wake.Drag, w.wake.VelocityInheritance = 1.4, 0
	w.silt = puff(w.ground, D.Floor.orchard, key(0, 1.4 * size, 0.3, 4.4 * size, 1, 8 * size), key(0, 1, 0.08, 0.2, 0.45, 0.5, 1, 1), { 2.8, 5.2 }, { 2, 7 }, 62, true)
	w.silt.EmissionDirection, w.silt.Drag, w.silt.Acceleration = Enum.NormalId.Top, 2.2, v(0, -0.35, 0)
	w.shock = puff(w.tip, D.Bubble, key(0, 1.2 * size, 1, 11 * size), key(0, 0.35, 0.4, 0.7, 1, 1), { 0.26, 0.34 }, { 0.1, 0.1 }, 0, true) -- the water struck aside
	if own.ink then
		w.ink = puff(w.heart, D.Ink, key(0, 2 * size, 0.2, 8 * size, 1, 15 * size), key(0, 0.25, 0.25, 0.08, 0.6, 0.4, 1, 1), { 4.5, 8 }, { 4, 17 }, 180, true)
		w.ink.Drag, w.ink.LightInfluence = 2.4, 0.6
	end
	if own.hole then
		w.blow = puff(w.mouth, Theme.Sea.foam, key(0, 0.7 * size, 1, 4.4 * size), key(0, 0.45, 0.4, 0.68, 1, 1), { 0.9, 1.7 }, if kind == "whale" then { 15, 25 } else { 4, 7 }, 9, true)
		w.blow.EmissionDirection, w.blow.Acceleration, w.blow.Drag = Enum.NormalId.Top, v(0, -9, 0), 1.3
		w.rings = puff(w.heart, Theme.Sea.foam, key(0, 2 * size, 1, 15 * size), key(0, 0.5, 1, 1), { 2.4, 2.4 }, { 0.01, 0.01 }, 0, false)
		w.rings.Orientation, w.rings.EmissionDirection = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top
	end
	for _, chain in own.streak or {} do
		local a, b, t = point(), point(), Instance.new("Trail")
		t.Attachment0, t.Attachment1, t.Lifetime, t.MinLength, t.FaceCamera = a, b, LOOK.Streak, 0.2, false
		t.Color, t.LightInfluence, t.LightEmission = ColorSequence.new(D.Bubble), 0.7, 0.25
		t.Transparency, t.WidthScale, t.Enabled = key(0, 0.2, 0.35, 0.55, 1, 1), key(0, 1, 1, 0.15), false
		t.Parent = holder
		w.streaks[chain] = { a = a, b = b, trail = t }
	end
	do -- the thin thread behind the tail
		local a, b, t = point(), point(), Instance.new("Trail")
		t.Attachment0, t.Attachment1, t.Lifetime, t.MinLength, t.FaceCamera = a, b, LOOK.Vortex[2], 0.3, true
		t.Color, t.LightInfluence, t.LightEmission = ColorSequence.new(D.Bubble), 0.8, 0.15
		t.Transparency, t.WidthScale, t.Enabled = key(0, 0.6, 1, 1), key(0, 0.5, 1, 1.6), false
		t.Parent = holder
		w.thread = { a = a, b = b, trail = t }
	end
	if own.eye then
		for i = 1, 2 do
			local spark = Instance.new("Part")
			spark.Name, spark.Shape, spark.Material, spark.Color = "Eye", Enum.PartType.Ball, Enum.Material.Neon, D.Eyes
			spark.Anchored, spark.CanCollide, spark.CanTouch, spark.CanQuery, spark.CastShadow, spark.Transparency = true, false, false, false, false, 1
			spark.Size = Vector3.one * LOOK.Shine[2] * size
			spark.Parent = holder
			w.eyes[i] = spark
		end
	end
	-- the points asked of the body every picture: made once
	local past = { own.mouth, own.hole or own.mouth }
	if own.eye then
		local on = own.on or { "fore", SeaAnimal.joints(kind, "fore") }
		w.riders = { { on[1], on[2], own.eye }, { on[3] or on[1], on[2], v(own.eye.X, own.eye.Y, -own.eye.Z) } }
	end
	w.calm = { fore = past, back = {} }
	w.fierce = { fore = past, back = {} }
	for chain, ends in Blows.Kinds[kind].line do
		if chain ~= "fore" then
			w.fierce[chain] = ends
		end
	end
	holder.Parent = parent
	return w
end

-- an emitter's rate is only written when it changes: every write goes to the engine
local function flow(w: any, name: string, rate: number)
	rate = math.round(rate)
	if w.rate[name] ~= rate then
		w.rate[name] = rate
		w[name].Rate = rate
	end
end

local function throw(e: ParticleEmitter, n: number, share: number)
	local many = math.floor(n * share + 0.5)
	if many > 0 then
		e:Emit(many)
	end
end

function Self.step(w: any, life: any, where: CFrame, turns: { { number } }, now: number, act: number?, seed: number, open: boolean?, ground: number?, tone: Color3?, lit: boolean, eye: Vector3)
	local own, size, hit = w.own, w.size, Blows.Kinds[w.kind]
	local striking = act ~= nil and act > hit.from - 0.06 and act < hit.to + 0.05
	w.odd = not w.odd
	if w.odd and not striking and not w.acted and (eye - where.Position).Magnitude > LOOK.Half * size then
		return -- further off and only swimming: every second picture is enough
	end
	local level = Quality.GetLevel()
	local share = LOOK.Share[level]
	local since = math.min(now - (w.last or now), 0.2)
	w.last = now
	local lines = SeaAnimal.points(w.kind, turns, if striking then w.fierce else w.calm, if lit then w.riders else nil)
	local function world(p: Vector3): Vector3
		return where * (p * size)
	end
	local fore, back = lines.fore, lines.back
	local n = #fore
	local mouth, tail = world(fore[n - 1]), world(back[#back - (if striking and hit.line.back then #hit.line.back else 0)])
	local up = Will.Kinds[w.kind].high * size
	local heart = where.Position
	w.tail.WorldPosition, w.heart.WorldPosition = tail, heart

	-- behind a push
	local push = math.max(life.drive, if act then 0.9 * math.clamp(1 - math.abs(act - hit.from) / 0.8, 0, 1) else 0)
	flow(w, "wake", if level > 0 then LOOK.Wake * share * size * math.clamp((push - LOOK.WakeFrom) / (1 - LOOK.WakeFrom), 0, 1) else 0)

	local thread, drawn = w.thread, level > 0 and push > LOOK.Vortex[1]
	thread.a.WorldPosition, thread.b.WorldPosition = tail + v(0, 0.22 * size, 0), tail - v(0, 0.22 * size, 0)
	if thread.trail.Enabled ~= drawn then
		thread.trail.Enabled = drawn
	end

	-- the ground under it: stirred by whoever pushes close over it
	local stir = 0
	if ground then
		local low = math.min(tail.Y, heart.Y - up * 0.6)
		local close = 1 - math.clamp((low - ground) / (LOOK.SiltUp * size), 0, 1)
		stir = close ^ 0.6 * own.silt
		w.ground.WorldPosition = v((tail.X + heart.X) / 2, ground + 0.4, (tail.Z + heart.Z) / 2)
		if tone and w.tone ~= tone then
			w.tone = tone
			w.silt.Color = ColorSequence.new(tone:Lerp(Theme.Dive.Bubble, LOOK.Pale))
		end
	end
	flow(w, "silt", LOOK.Silt * share * stir * math.clamp(push * 1.4 - 0.3, 0, 1))

	-- its blow: what the limb tears loose, and the line it draws
	local began = striking and not w.acted
	w.acted = striking
	for chain, s in w.streaks do
		local line = lines[chain]
		if striking and line then
			local many = #line
			local tip, root = world(line[many]), world(line[math.max(1, many - 2)])
			local off = root - tip -- a narrow streak off the very end, never a sail as wide as the limb
			s.a.WorldPosition, s.b.WorldPosition = tip, tip + off * math.min(1, LOOK.Edge * size / math.max(off.Magnitude, 0.01))
		end
		if s.trail.Enabled ~= striking then
			if striking then
				s.trail:Clear() -- nothing is left of the last blow
			end
			s.trail.Enabled = striking
		end
	end
	if striking and not w.shocked and (act :: number) > hit.from * 0.35 + hit.to * 0.65 then
		w.shocked = true
		w.shock:Emit(1)
	elseif not striking then
		w.shocked = false
	end
	if striking then
		local _, chain = next(hit.line) -- any point that strikes: the jaws, or the end of a limb
		for name in hit.line do
			if name ~= "fore" and lines[name] then
				chain = lines[name]
				break
			end
		end
		w.tip.WorldPosition = if hit.line.fore or type(chain) ~= "table" or not chain[1] then mouth else world(chain[#chain])
		w.torn = (w.torn or 0) + own.burst * share * since / (hit.to - hit.from)
		local whole = math.floor(w.torn)
		if whole > 0 then
			w.torn -= whole
			w.burst:Emit(whole)
		end
	end
	if began and stir > 0 then
		throw(w.silt, 16 * stir, share)
	end

	-- startled: a start throws up the ground; the kraken leaves a cloud where it was
	if w.fright and life.fright ~= w.fright then
		throw(w.silt, 16 * stir, share)
		if w.ink then
			throw(w.ink, own.ink, math.max(share, 0.6))
		end
	end
	w.fright = life.fright

	-- breath
	local risen = if open then Living.air(w.kind, seed, now) else 0
	local hole = world(fore[n])
	if own.air then
		local u = (now + seed * 3.1) % LOOK.Breath[1]
		flow(w, "air", if risen < 0.5 and u < LOOK.Breath[2] * (1 + push) then own.air * share else 0)
	end
	w.mouth.WorldPosition = if risen > 0.9 then hole else mouth
	if own.hole then
		local top = Sea.height(heart.X, heart.Z, now)
		if risen >= 1 and (w.risen or 1) < 1 then
			w.spout = now + 0.75
		end
		flow(w, "blow", if w.spout and now < w.spout then 34 * math.max(share, 0.6) else 0)
		if heart.Y + up > top and now > w.ring then
			w.ring = now + LOOK.Rings
			w.heart.WorldPosition = v(heart.X, top + 0.15, heart.Z)
			w.rings:Emit(1)
		end
	end
	w.risen = risen

	-- its eyes give the light of your own lamp back, when they look your way
	for i, spark in w.eyes do
		if not lit then
			if spark.Transparency ~= 1 then
				spark.Transparency = 1
			end
			continue
		end
		local at = world(lines.riders[i])
		local to = eye - at
		local far = to.Magnitude
		local out = where:VectorToWorldSpace(v(0.55, 0.1, if i == 1 then 0.83 else -0.83))
		local bright = if far < LOOK.Shine[1] then math.clamp(out:Dot(to / math.max(far, 0.1)) * 1.6, 0, 1) * (1 - far / LOOK.Shine[1]) ^ 0.5 else 0
		local clear = 1 - math.floor(bright * 8 + 0.5) / 8 * 0.85
		if spark.Transparency ~= clear then
			spark.Transparency = clear
		end
		if clear < 1 then
			spark.CFrame = CFrame.new(at + out * 0.1 * size)
		end
	end
end

function Self.destroy(w: any)
	w.holder:Destroy()
end

return Water
