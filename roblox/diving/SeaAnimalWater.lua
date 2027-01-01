--!strict
-- Purpose: the water answers a sea animal near the eye: a wall of sand where it launches, swarms of small air, swirls that roll off tail and fins, the punch's ring, the kraken's dark cloud, lures that light the specks, eyes that give the lamp back, spout and rings where a back breaks the surface.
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

-- painted pictures take the soft drop's place once they are uploaded: one air bubble, one swirl of turned water, one ring. Their ids stand as attributes of the same names on ReplicatedStorage.SeaAnimals (studio_pictures.lua writes them)
Water.Bubble, Water.Swirl, Water.Ring = SOFT, SOFT, SOFT
Water.Near, Water.Gone = 120, 140 -- studs from the eye at which the water round an animal is drawn; at which that ends
Water.Most = { [0] = 1, 2, 4, 6 }
local LOOK = {
	Share = { [0] = 0.35, 0.6, 1, 1.3 }, -- of every number of specks and puffs
	Wake = 26, WakeFrom = 0.3, -- specks a second behind a full push; from which push on
	Silt = 15, SiltUp = 11, -- puffs a second over the ground; studs over it at which a passing body still stirs it (times its size)
	Lead = 0.24, -- seconds before its limb lands at which the body launches: there the ground bursts up
	Wall = 15, Grit = 30, -- puffs at each of three points under the body, and grains and torn weed, thrown up by a launch on the ground
	Lift = 15, -- studs over the ground at which a launch still tears it up (times its size)
	Bead = 120, Big = 7, Froth = 20, -- of a blow with burst = 1: small silver air, large bubbles, pale torn water
	Roll = 2.4, -- studs a tip sweeps sideways (times its size) for each swirl that rolls off it
	Pale = 0.36, -- share of light in stirred ground: it hangs in the water and catches more of it than the floor it came from
	Half = 30, -- studs (times its size) from the eye beyond which it is worked out every second picture
	Breath = { 7, 0.7 }, -- seconds from one string of bubbles to the next, and how long it lasts
	Shine = { 62, 0.28 }, -- studs at which an eye still gives the lamp back; the size of the spark
	Rings = 1.1, -- seconds between rings round a back that lies at the surface
}

-- Points past the last joint of its neck, in the animal at rest (x ahead, y up, z to its right): mouth or nostrils, one eye (the other mirrors it; on = the joint it sits on, when that is not the neck's last one, and the other side's chain).
-- air = it lets go strings of bubbles; silt = how much ground it stirs; burst = how much air its blow tears loose; cone = also from its shoulders; punch = the limb whose blow is a knock: ring and splinters; ink = it hides in a cloud; hole = where it breathes out at the surface.
-- tips = { chain, joint, point seen from it } whose sweep rolls swirls off; feet = the same for what it steps with; lures = lights that show the specks; drags = its tail draws a cloud along the ground; specks = how much hanging stuff it carries with it; roll = how large its swirls are.
Water.Kinds = {
	cobbleshark = { mouth = v(3.4, -0.5, 0), eye = v(1.4, 1.12, 2.13), on = { "fore", 2 }, silt = 1.5, burst = 0.45, tips = { { "back", 6, v(-4, 0, 0) } } },
	seal = { mouth = v(3.5, -0.4, 0), eye = v(1.21, 0.46, 1.21), air = 12, silt = 0.3, burst = 0.85, cone = true, hole = v(3.2, 0.3, 0), tips = { { "back", 5, v(-3.6, 0, 0) }, { "finL", 2, v(-2.4, -0.6, 0) }, { "finR", 2, v(-2.4, -0.6, 0) } } },
	ray = { mouth = v(3.3, -0.2, 0), eye = v(4.5, 0.93, 0.78), on = { "wingR", 1, "wingL" }, silt = 1.1, roll = 1.25, burst = 0.4, tips = { { "wingL", 4, v(-2.4, 1, -3) }, { "wingR", 4, v(-2.4, 0.6, 3) }, { "back", 7, v(-5, -1, 0.7) } } },
	thresher = { mouth = v(3.3, -0.3, 0), eye = v(1.2, 0.39, 1.5), silt = 0.4, burst = 1.3, tips = { { "back", 10, v(-3, 0.9, 1.4) }, { "back", 7, v(0, 0, 0) } } },
	saltdrake = { mouth = v(3.2, 0.1, 0), eye = v(1.15, 0.56, 1.72), air = 12, silt = 1.4, burst = 0.5, drags = true, tips = { { "back", 8, v(-3.4, 0, 0.6) } },
		feet = { { "armL", 3, v(-3.2, -1.5, -0.6) }, { "armR", 3, v(-3.2, -1.5, 0.6) }, { "legL", 3, v(-4.8, -1.7, 0) }, { "legR", 3, v(-4.8, -1.7, 0) } } },
	viper = { mouth = v(5, -0.6, 0), eye = v(3.28, 0.96, 1.45), silt = 0.4, burst = 0.35, lures = { { "lure", 3, v(3, 0.4, -0.5) }, { "rod", 3, v(3, 1.9, 0) } }, tips = { { "back", 10, v(-4, 0, 0) } } },
	whale = { mouth = v(13, -1.5, 0), eye = v(-0.61, 1.23, 5.81), on = { "jaw", 1 }, air = 22, silt = 0.8, burst = 1, hole = v(0.6, 5, 0), specks = 2.6, roll = 1.9, tips = { { "back", 7, v(-2.5, 1.5, 8) }, { "back", 7, v(-2.5, 1.5, -8) }, { "finL", 2, v(-4, -1.5, -2) } } },
	caskbreaker = { mouth = v(2.6, 0, 0), silt = 1.3, burst = 1, punch = "clubR", tips = { { "back", 8, v(-4, 0, 0) } } },
	kraken = { mouth = v(1, -1.2, 0), eye = v(1.86, -0.17, 2.33), on = { "back", 1 }, silt = 0.5, burst = 0.5, ink = 24, tips = { { "whipL", 4, v(4, -1.5, 0) }, { "whipR", 4, v(4, -1.5, 0) }, { "arm0", 6, v(0, 0, 0) } } },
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
	local store = ReplicatedStorage:FindFirstChild("SeaAnimals")
	for _, name in { "Bubble", "Swirl", "Ring" } do
		local id = store and store:GetAttribute(name)
		if type(id) == "string" then
			Water[name] = id
		end
	end
	local own = Water.Kinds[kind]
	local holder = Instance.new("Part")
	holder.Name, holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = "SeaAnimalWater", true, false, false, false, false
	holder.Transparency, holder.Size, holder.CFrame = 1, Vector3.one, CFrame.new()
	local w = setmetatable({ kind = kind, own = own, size = size, holder = holder, eyes = {}, stands = {}, swept = {}, feet = {}, last = nil :: number?, acted = nil :: number?, fright = nil :: number?, ring = 0, rate = {}, many = 0 }, Self)
	local function point(): Attachment
		local a = Instance.new("Attachment")
		a.Parent = holder
		return a
	end
	local function puff(at: Attachment, color: Color3, sizes: NumberSequence, clear: NumberSequence, life: { number }, speed: { number }, wide: number, picture: string): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = picture -- the engine's own picture is a star: that is glitter, not water
		e.Rotation, e.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-14, 14)
		e.Color, e.Size, e.Transparency = ColorSequence.new(color), sizes, clear
		e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(life[1], life[2]), NumberRange.new(speed[1], speed[2]), Vector2.new(wide, wide)
		e.LightInfluence, e.LightEmission, e.Rate = 0.9, 0, 0
		e.Parent = at
		return e
	end
	local D = Theme.Dive
	w.mouth, w.tail, w.ground, w.tip, w.heart = point(), point(), point(), point(), point()
	-- air: a torn swarm of small silver, and a few large ones that wobble as they rise
	local function bead(at: Attachment, speed: { number }, life: { number }, wide: number): ParticleEmitter
		local e = puff(at, D.Bubble, uneven(0.7, 0, 0.1 * size, 0.25, 0.2 * size, 1, 0.1 * size), key(0, 0.05, 0.7, 0.25, 1, 1), life, speed, wide, SOFT)
		e.LightEmission, e.Acceleration, e.Drag = 0.25, v(0, 6, 0), 3.4
		return e
	end
	local function large(at: Attachment, speed: { number }): ParticleEmitter
		local e = puff(at, D.Bubble, uneven(0.6, 0, 0.25 * size, 0.3, 0.55 * size, 1, 0.75 * size), key(0, 0.15, 0.75, 0.35, 1, 1), { 1.2, 2.6 }, speed, 180, Water.Bubble)
		e.Acceleration, e.Drag, e.Rotation, e.RotSpeed = v(0, 7, 0), 2.6, NumberRange.new(-12, 12), NumberRange.new(-20, 20) -- it lies flat as it rises
		e.Squash = NumberSequence.new({ NumberSequenceKeypoint.new(0, -0.4, 0.3), NumberSequenceKeypoint.new(0.25, -0.7, 0.3), NumberSequenceKeypoint.new(0.5, -0.25, 0.3), NumberSequenceKeypoint.new(0.75, -0.75, 0.3), NumberSequenceKeypoint.new(1, -0.5, 0.3) })
		return e
	end
	w.air, w.airBig = bead(w.mouth, { 1, 4 }, { 1.6, 3.2 }, 32), large(w.mouth, { 0.5, 2 })
	w.burst, w.burstBig = bead(w.tip, { 2, 15 }, { 0.6, 2.2 }, 180), large(w.tip, { 2, 8 })
	w.froth = puff(w.tip, D.Bubble, key(0, 1.1 * size, 0.3, 3.2 * size, 1, 5.5 * size), key(0, 0.25, 0.3, 0.5, 1, 1), { 0.5, 1.3 }, { 2, 8 }, 180, SOFT)
	w.froth.Drag = 3
	if own.cone then
		w.side = point()
		w.sideAir = bead(w.side, { 2, 9 }, { 0.6, 1.8 }, 180)
		w.sideFroth = puff(w.side, D.Bubble, key(0, 1.4 * size, 1, 6 * size), key(0, 0.3, 0.3, 0.55, 1, 1), { 0.5, 1.3 }, { 1, 5 }, 180, SOFT)
	end
	-- specks that were hanging still and are dragged along
	w.wake = puff(w.tail, D.Mote, key(0, 0.1, 0.3, 0.26, 1, 0.1), key(0, 1, 0.15, 0.2, 1, 1), { 0.9, 2.6 }, { 1, 5 * (own.specks or 1) }, 180, SOFT)
	w.wake.Drag = 1.4
	local thick = if own.drags then 1.5 else 1 -- a tail drawn along the ground: fewer puffs, but broad and close ones
	w.silt = puff(w.ground, D.Floor.orchard, key(0, 1.4 * size * thick, 0.3, 4.4 * size * thick, 1, 8 * size * thick), key(0, 1, 0.08, 0.2 / thick ^ 4, 0.45, 0.5 / thick ^ 1.5, 1, 1), { 2.8, 5.2 }, { 2, 7 }, 62, SOFT)
	w.silt.EmissionDirection, w.silt.Drag, w.silt.Acceleration = Enum.NormalId.Top, 2.2, v(0, -0.35, 0)
	-- the launch: three points under the body burst up, grains and torn weed fly, a dark trough stays
	for i = 1, 3 do
		local at = point()
		w.stands[i] = at
		local e = puff(at, D.Floor.orchard, uneven(0.3, 0, 2 * size, 0.18, 6 * size, 1, 11 * size), key(0, 0.25, 0.1, 0.02, 0.45, 0.35, 1, 1), { 2.4, 5 }, { 8, 34 * size ^ 0.5 }, 42, SOFT)
		e.EmissionDirection, e.Drag, e.Acceleration = Enum.NormalId.Top, 2.9, v(0, -2.2, 0)
		w["wall" .. i] = e
	end
	if own.feet then
		w.foot = point()
		w.tread = puff(w.foot, D.Floor.orchard, uneven(0.3, 0, 1.2 * size, 0.2, 3.8 * size, 1, 6.5 * size), key(0, 0.1, 0.1, 0, 0.5, 0.25, 1, 1), { 1.2, 2.1 }, { 2, 8 }, 60, SOFT)
		w.tread.EmissionDirection, w.tread.Drag, w.tread.Acceleration = Enum.NormalId.Top, 2.8, v(0, -0.8, 0)
	end
	w.grit = puff(w.stands[2], D.Weed[2], uneven(0.7, 0, 0.22 * size, 1, 0.18 * size), key(0, 0.1, 0.8, 0.2, 1, 1), { 0.9, 2.4 }, { 9, 30 * size ^ 0.5 }, 52, SOFT)
	w.grit.EmissionDirection, w.grit.Drag, w.grit.Acceleration = Enum.NormalId.Top, 1.5, v(0, -11, 0)
	w.trough = puff(w.stands[2], D.Ink, key(0, 7 * size, 1, 9 * size), key(0, 1, 0.1, 0.5, 0.6, 0.62, 1, 1), { 8, 8 }, { 0.01, 0.01 }, 0, SOFT)
	w.trough.Orientation, w.trough.EmissionDirection = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top
	if own.punch then -- the knock: a flash of torn water, a ring pushed out round the fist, splinters
		w.shock = puff(w.tip, D.Bubble, key(0, 1.5 * size, 0.4, 5 * size, 1, 7 * size), key(0, 0.05, 0.4, 0.55, 1, 1), { 0.22, 0.3 }, { 0.1, 0.1 }, 0, SOFT)
		w.ringOut = puff(w.tip, D.Bubble, key(0, 2 * size, 0.3, 10 * size, 1, 16 * size), key(0, 0, 0.4, 0.35, 1, 1), { 0.55, 0.55 }, { 0.05, 0.05 }, 0, Water.Ring)
		w.ringOut.Orientation, w.ringOut.EmissionDirection = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Front
		w.chips = puff(w.tip, D.Bladder, uneven(0.6, 0, 0.42 * size, 1, 0.34 * size), key(0, 0, 0.8, 0.1, 1, 1), { 1, 2.4 }, { 8, 24 }, 180, SOFT)
		w.chips.Drag, w.chips.Acceleration = 2, v(0, -5, 0)
	end
	-- swirls: short, broad, turning, no two alike; one point and one emitter for each tip
	for i in own.tips or {} do
		local at = point()
		local wide = size * (own.roll or 1)
		local e = puff(at, D.Bubble, uneven(0.35, 0, 2 * wide, 0.35, 4.6 * wide, 1, 7 * wide), key(0, 1, 0.1, 0.15, 0.5, 0.45, 1, 1), { 0.9, 2 }, { 0.3, 2 }, 180, Water.Swirl)
		e.RotSpeed, e.Drag = NumberRange.new(60, 190), 1.2
		w["swirl" .. i], w["swirlAt" .. i] = e, at
		w["froths" .. i] = bead(at, { 1, 8 }, { 0.6, 1.5 }, 180)
	end
	for i in own.lures or {} do
		local at = point()
		local e = puff(at, D.Lamp, uneven(0.5, 0, 0.24, 1, 0.16), key(0, 1, 0.2, 0.05, 0.7, 0.3, 1, 1), { 2, 4.5 }, { 0.6, 3 }, 180, SOFT)
		e.Drag, e.LightEmission, e.LightInfluence, e.Acceleration = 1, 1, 0, v(0, 0.1, 0)
		w["lit" .. i], w["litAt" .. i] = e, at
	end
	if own.ink then
		w.ink = puff(w.heart, D.Ink, key(0, 2 * size, 0.2, 8 * size, 1, 15 * size), key(0, 0.25, 0.25, 0.08, 0.6, 0.4, 1, 1), { 4.5, 8 }, { 4, 17 }, 180, SOFT)
		w.ink.Drag, w.ink.LightInfluence = 2.4, 0.6
	end
	if own.hole then
		local high = if kind == "whale" then { 24, 40 } else { 7, 12 }
		w.blow = puff(w.mouth, Theme.Sea.foam, uneven(0.3, 0, 0.9 * size, 0.5, 3.4 * size, 1, 6.5 * size), key(0, 0.2, 0.45, 0.45, 1, 1), { 1, 2.1 }, high, 8, SOFT)
		w.blow.EmissionDirection, w.blow.Acceleration, w.blow.Drag = Enum.NormalId.Top, v(0, -11, 0), 1.3
		w.drops = puff(w.mouth, Theme.Sea.foam, uneven(0.5, 0, 0.22 * size, 1, 0.16 * size), key(0, 0.05, 0.8, 0.2, 1, 1), { 1.1, 2 }, high, 13, SOFT)
		w.drops.EmissionDirection, w.drops.Acceleration, w.drops.Drag = Enum.NormalId.Top, v(0, -26, 0), 0.5
		w.rings = puff(w.heart, Theme.Sea.foam, key(0, 16 * size, 1, 46 * size), key(0, 1, 0.12, 0.25, 0.5, 0.5, 1, 1), { 4.2, 4.2 }, { 0.01, 0.01 }, 0, Water.Ring)
		w.rings.Orientation, w.rings.EmissionDirection = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top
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
	w.riders = {}
	local function ride(list: { any }?, name: string)
		w[name] = #w.riders
		for _, on in list or {} do
			table.insert(w.riders, on)
		end
	end
	if own.eye then
		local on = own.on or { "fore", SeaAnimal.joints(kind, "fore") }
		ride({ { on[1], on[2], own.eye }, { on[3] or on[1], on[2], v(own.eye.X, own.eye.Y, -own.eye.Z) } }, "eyesFrom")
	end
	ride(own.tips, "tipsFrom")
	ride(own.feet, "feetFrom")
	ride(own.lures, "luresFrom")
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

-- the ground bursts up: a wall of it from three points, grains and torn weed, a dark trough left behind
local function burstUp(w: any, hard: number, share: number)
	for i = 1, 3 do
		throw(w["wall" .. i], LOOK.Wall * hard, math.min(share, 1))
	end
	throw(w.grit, LOOK.Grit * hard, if share < 0.5 then 0 else share)
	if hard > 0.3 then
		w.trough:Emit(1)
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
	local lines = SeaAnimal.points(w.kind, turns, if striking then w.fierce else w.calm, w.riders)
	local function world(p: Vector3): Vector3
		return where * (p * size)
	end
	local fore, back, riders = lines.fore, lines.back, lines.riders
	local n = #fore
	local mouth, tail = world(fore[n - 1]), world(back[#back - (if striking and hit.line.back then #hit.line.back else 0)])
	local up = Will.Kinds[w.kind].high * size
	local heart = where.Position
	w.tail.WorldPosition, w.heart.WorldPosition = tail, heart

	-- behind a push
	local push = math.max(life.drive, if act then 0.9 * math.clamp(1 - math.abs(act - hit.from) / 0.8, 0, 1) else 0)
	flow(w, "wake", if level > 0 then LOOK.Wake * (own.specks or 1) * share * size * math.clamp((push - LOOK.WakeFrom) / (1 - LOOK.WakeFrom), 0, 1) else 0)

	-- swirls roll off whatever sweeps sideways through the water
	for i in own.tips or {} do
		local at = world(riders[w.tipsFrom + i])
		local was = w.swept[i]
		w["swirlAt" .. i].WorldPosition = at
		if not was then
			was = { at = at, far = 0 }
			w.swept[i] = was
		end
		local move = at - was.at
		was.at = at
		local ahead = where.RightVector
		was.far += math.min((move - ahead * move:Dot(ahead)).Magnitude, 6 * size)
		if was.far > LOOK.Roll * size * (own.roll or 1) / math.max(share, 0.5) / (if striking then 1.5 else 1) then
			was.far = 0
			if since > 0 and since < 0.2 then
				w["swirl" .. i]:Emit(1)
				throw(w["froths" .. i], if striking then 5 else 2, share)
			end
		end
	end
	for i in own.lures or {} do
		w["litAt" .. i].WorldPosition = world(riders[w.luresFrom + i])
		flow(w, "lit" .. i, 24 * share)
	end

	-- the ground under it: stirred by whoever pushes close over it
	local stir, near = 0, 0
	if ground then
		local low = math.min(tail.Y, heart.Y - up * 0.6)
		local close = 1 - math.clamp((low - ground) / (LOOK.SiltUp * size), 0, 1)
		stir = close ^ 0.6 * own.silt
		near = 1 - math.clamp((low - ground) / (LOOK.Lift * size), 0, 1)
		local under = if own.drags then tail else (tail + heart) / 2
		w.ground.WorldPosition = v(under.X, ground + 0.4, under.Z)
		for i, at in w.stands do
			local p = heart:Lerp(tail, (i - 1) / 2)
			at.WorldPosition = v(p.X, ground + 0.3, p.Z)
		end
		for i in own.feet or {} do -- a foot that has come down lifts a puff
			local at = world(riders[w.feetFrom + i])
			local was = w.feet[i]
			if not was then
				was = { y = at.Y, down = false }
				w.feet[i] = was
			end
			local down = at.Y < was.y - 0.002
			if was.down and not down and at.Y - ground < LOOK.SiltUp * size and (level > 1 or i <= 2 and (level == 1 or not act)) then -- at the two lowest levels only the front feet
				w.foot.WorldPosition = v(at.X, ground + 0.3, at.Z)
				w.tread:Emit(if level == 3 then 2 else 1) -- one soft cloud a foot
			end
			was.y, was.down = at.Y, down
		end
		if tone and w.tone ~= tone then
			w.tone = tone
			local pale = ColorSequence.new(tone:Lerp(Theme.Dive.Bubble, LOOK.Pale + (if own.drags then 0.3 else 0)))
			w.silt.Color, w.wall1.Color, w.wall2.Color, w.wall3.Color = pale, pale, ColorSequence.new(tone:Lerp(Theme.Dive.Ink, 0.12)), pale -- the middle one darker: a cloud has a shaded side
			if w.tread then
				w.tread.Color = pale
			end
			w.trough.Color = ColorSequence.new(tone:Lerp(Theme.Dive.Ink, 0.55))
		end
	end
	flow(w, "silt", LOOK.Silt * share * (if level == 0 then 0.4 elseif not own.drags then 1 elseif act then 0.2 else 0.5) * stir * math.clamp(push * 1.4 - (if own.drags and level > 0 then -0.05 else 0.3), 0, 1))

	-- the launch: the ground it pushes off from bursts up under and behind it, never before its jaws
	local launched = act ~= nil and act > hit.from - LOOK.Lead
	if launched and not w.launched and near > 0 and (act :: number) < hit.to then
		burstUp(w, near * math.min(own.silt + 0.3, 1.3), share)
	end
	w.launched = launched

	-- its blow: what the limb tears loose
	w.acted = striking
	if striking then
		local chain = lines[own.punch or "none"] -- any point that strikes: the jaws, or the end of a limb
		for name in hit.line do
			if not chain and name ~= "fore" and name ~= "jaw" and lines[name] and #hit.line[name] > 0 then
				chain = lines[name]
				break
			end
		end
		local tip = if chain then world(chain[#chain]) else mouth
		if (tip - heart).Magnitude > 0.1 then
			w.tip.WorldCFrame = CFrame.lookAt(tip, tip + (tip - (w.tipWas or heart)) + where.RightVector * 0.01)
		end
		w.tipWas = tip
		if own.cone then
			w.side.WorldPosition = world(fore[1])
		end
		w.torn = (w.torn or 0) + own.burst * share * since / (hit.to - hit.from)
		local part = w.torn
		if part > 0.06 then
			w.torn = 0
			throw(w.burst, LOOK.Bead * part, 1)
			w.many += LOOK.Big * part
			if w.many >= 1 then
				throw(w.burstBig, w.many, 1)
				w.many = 0
			end
			throw(w.froth, LOOK.Froth * part, 1)
			if own.cone then
				throw(w.sideAir, if level > 0 then LOOK.Bead * 0.8 * part else 0, 1)
				throw(w.sideFroth, LOOK.Froth * part, 1)
			end
		end
		if own.punch and not w.shocked and (act :: number) > hit.from * 0.45 + hit.to * 0.55 then
			w.shocked = true
			w.shock:Emit(2)
			w.ringOut:Emit(1)
			throw(w.burst, 45, share)
			throw(w.chips, 16, share)
		end
	else
		w.shocked, w.tipWas, w.torn = false, nil, 0
	end

	-- startled: a start throws up the ground; the kraken leaves a cloud where it was
	if w.fright and life.fright ~= w.fright then
		burstUp(w, near * math.min(own.silt, 1.2) * 0.7, share)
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
		local out = if risen < 0.5 and u < LOOK.Breath[2] * (1 + push) then own.air * share else 0
		flow(w, "air", out * 2)
		flow(w, "airBig", out / 5)
	end
	w.mouth.WorldPosition = if risen > 0.9 then hole else mouth
	if own.hole then
		local top = Sea.height(heart.X, heart.Z, now)
		if risen >= 1 and (w.risen or 1) < 1 then
			w.spout = now + 0.75
		end
		local out = if w.spout and now < w.spout then math.max(share, 0.6) else 0
		flow(w, "blow", 44 * out)
		flow(w, "drops", 90 * out)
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
		local at = world(riders[w.eyesFrom + i])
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
