-- Elysium: Ringbearers — Alchemy: the set VFX of the rare lore blooms (client)
-- Put this ModuleScript in ReplicatedStorage.Alchemy, named "AlchemyVFX". AlchemyClient drives it.
--
-- One effect per rare flower (AlchemyFlowers: rare = true, vfx = <kind>), built from parts, beams,
-- ParticleEmitters (built-in rbxasset textures only: nothing is uploaded) and, for two of them, a light.
-- Rules from the VFX master prompt and the critic's review of rare-blooms-v1 (Dec 17):
--   * every colour is an ElysiumTheme token (Sunless values); Neon off; LightEmission <= 0.3
--   * distance: full effect under CFG.Full studs, only the main glow to CFG.Glow, mesh alone past it
--     (AlchemyClient detaches the effect past CFG.Glow)
--   * quality (player attribute Quality 0..3): Q0 mesh + static glow, Q1 1 emitter (8 particles),
--     Q2 2 emitters (20), Q3 3 emitters (40); lights only on the Wick and the Anemone at Q2+, range <= 8,
--     never shadows
--   * motion is slow and ambient: these are finds in the world, not combat
--   * the far tier is a glint: one small sparkle in the bloom's token colour every 2.5-3.5 s from
--     CFG.Glint.From to CFG.Glow studs, at every quality, drawn in front of the grass (ZOffset)
--   * night things stay night things: the Moonwrit beam and the Ledger door show only at night (V.night)
--   * daylight strength comes from size and value contrast against the grass, never Neon
--
-- API:
--   V.attach(site, ctx) -> handle     ctx = { centre = Vector3 (ground), roots = { {cf, scale} },
--                                             parts = { Stem = {}, Bloom = {}, Heart = {} }, height = studs,
--                                             folder = Instance }
--   handle:update(dt, now, dist, quality)   every frame while attached
--   handle:destroy()                        puts every part it changed back as it was

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local C = Theme.Color

local V = {}

V.CFG = {
	Full = 40, -- studs: the whole effect
	Glow = 60, -- studs: only the main glow (beam, light, colour); past it AlchemyClient detaches
	Detach = 66, -- hysteresis for the detach
	LightEmission = 0.3,
	Budget = { [0] = 0, 8, 20, 40 }, -- particles alive at once by quality
	Slots = { [0] = 0, 1, 2, 3 }, -- emitters allowed by quality
	Tex = {
		Mote = "rbxasset://textures/particles/sparkles_main.dds",
		Smoke = "rbxasset://textures/particles/smoke_main.dds",
		Fire = "rbxasset://textures/particles/fire_main.dds",
	},
	-- per kind (tuned for the critic's notes; seconds, studs)
	Ledger = { DoorWithin = 25, DoorAlpha = 0.45, DoorLine = 0.07, MoteEvery = 1.5, DoorW = 2.1, DoorH = 3 },
	Unstill = { Loop = 24 },
	Saltlight = { Pulse = 2.5, RingEvery = 3, RingFrom = 0.9, RingTo = 3.2, Segments = 16, LightRange = 7, RingWidth = 0.1 },
	-- night only: the beam is three soft layers (core, mid, outer), not one flat pane
	Moonwrit = { BeamHeight = 12, Layers = { { 0.22, 0.78 }, { 0.5, 0.86 }, { 0.95, 0.93 } }, WedgeEvery = 0.7, WedgeLife = 3.2, Wedges = { [0] = 0, 5, 9, 14 } },
	Wick = { Flicker = 0.08, LightRange = 7, LightBrightness = 0.9, FlameScale = 1.35 },
	Pact = { DomeAlpha = 0.93, Ring = 4 },
	Step = { RingEvery = 1.3, Segments = 12, HazeHeight = 0.8, RingWidth = 0.09, Ring = 1.25, Blush = 0.45, Bright = 0.25 },
	-- the far tier: one small glint in the bloom's token colour every 2.5-3.5 s, seen from Glint.From to
	-- Glow studs, at every quality (it is how a bloom is found, not decoration). A glint, never a beacon.
	Glint = { Every = { 2.5, 2.5 }, From = 16, Size = { 1.4, 2 }, Life = 1.3, FadeIn = 0.4, FadeOut = 0.6, Peak = 0.3, Lighten = 0.4, ZOffset = 2,
		-- per-kind end size: Tide on green grass has the least contrast (critic, Dec 17)
		SizeBy = { Saltlight = 2.5 } },
}

local CFG = V.CFG
local player = Players.LocalPlayer

---------------------------------------------------------------------------
-- small builders
---------------------------------------------------------------------------
local function part(props, parent)
	local p = Instance.new(props.Class or "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Class" then p[k] = v end
	end
	p.Parent = parent
	return p
end

local function seq(a, b) return NumberSequence.new(a, b) end

-- A ParticleEmitter in an effect slot (1 = Q1+, 2 = Q2+, 3 = Q3). Rates are scaled so the alive count fits the budget.
local function emitter(h, slot, holder, props)
	local e = Instance.new("ParticleEmitter")
	e.LightEmission = math.min(CFG.LightEmission, props.LightEmission or 0.2)
	e.LightInfluence = props.LightInfluence or 1
	e.Texture = props.Texture or CFG.Tex.Mote
	for k, v in pairs(props) do
		if k ~= "LightEmission" and k ~= "Texture" and k ~= "LightInfluence" and k ~= "Alive" then e[k] = v end
	end
	e.Enabled = false
	e.Parent = holder
	table.insert(h.emitters, { e = e, slot = slot, rate = props.Rate or 1, alive = props.Alive or ((props.Rate or 1) * ((props.Lifetime and props.Lifetime.Max) or 1)) })
	return e
end

local function light(h, holder, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = math.min(8, range)
	l.Brightness = brightness
	l.Shadows = false
	l.Enabled = false
	l.Parent = holder
	h.lights = h.lights or {}
	table.insert(h.lights, l)
	return l
end

-- remember a part's look, to put it back when the effect ends (plants come from a pool)
local function keep(h, p, prop)
	h.restore = h.restore or {}
	table.insert(h.restore, { p, prop, p[prop] })
end

-- ring of thin segments (no ring mesh is uploaded): placed with BulkMoveTo
local function newRing(h, n, color, folder, width)
	local segs = {}
	for i = 1, n do
		segs[i] = part({ Size = Vector3.new(width or 0.05, 0.03, 0.3), Color = color, Transparency = 1 }, folder)
	end
	segs.width = width or 0.05
	table.insert(h.owned, segs)
	return segs
end

local function placeRing(segs, centre, radius, alpha)
	local n = #segs
	local cfs = table.create(n)
	local len = 2 * math.pi * radius / n * 1.05
	for i = 1, n do
		local a = (i - 0.5) / n * math.pi * 2
		cfs[i] = CFrame.new(centre + Vector3.new(math.cos(a) * radius, 0.03, math.sin(a) * radius)) * CFrame.Angles(0, -a, 0)
		segs[i].Size = Vector3.new(segs.width or 0.05, 0.03, len)
		segs[i].Transparency = alpha
	end
	workspace:BulkMoveTo(segs, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function lerpColor(list, x)
	x = x % 1 * #list
	local i = math.floor(x)
	local a, b = list[i + 1], list[(i + 1) % #list + 1]
	return a:Lerp(b, x - i)
end

---------------------------------------------------------------------------
-- the seven blooms
---------------------------------------------------------------------------
local KINDS = {}

-- Ledger Lily (Thanatos): an ink doorway behind it within 25 studs; one counted mote every 1.5 s
KINDS.Ledger = function(h, ctx)
	local K = CFG.Ledger
	local back = (ctx.centre - (workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or ctx.centre)) * Vector3.new(1, 0, 1)
	back = back.Magnitude > 0.01 and back.Unit or Vector3.new(0, 0, 1)
	local base = CFrame.lookAt(ctx.centre + back * 1.3, ctx.centre + back * 2)
	-- the door's lines are Beams (not parts) so they keep their own light at night: LightInfluence 0
	local door = {}
	local doorAnchor = part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(ctx.centre) }, ctx.folder)
	table.insert(h.owned, { doorAnchor })
	local function seg(a, b)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = doorAnchor, doorAnchor
		a0.WorldPosition, a1.WorldPosition = a, b
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0, beam.Width1 = K.DoorLine, K.DoorLine
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(C.Ink)
		beam.LightEmission = CFG.LightEmission
		beam.LightInfluence = 0
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = doorAnchor
		table.insert(door, beam)
	end
	local w, hh = K.DoorW / 2, K.DoorH
	local function at(x, y) return (base * CFrame.new(x, y, 0)).Position end
	seg(at(-w, 0), at(-w, hh))
	seg(at(w, 0), at(w, hh))
	local prev = at(-w, hh)
	for i = 1, 6 do
		local a = math.pi - i / 6 * math.pi
		local p = at(math.cos(a) * w, hh + math.sin(a) * w)
		seg(prev, p)
		prev = p
	end
	h.door = door
	local top = part({ Size = Vector3.new(0.6, 0.1, 0.6), Transparency = 1, CFrame = CFrame.new(ctx.centre + Vector3.new(0, ctx.height + 0.9, 0)) }, ctx.folder)
	table.insert(h.owned, { top })
	emitter(h, 1, top, {
		Rate = 1 / K.MoteEvery, Lifetime = NumberRange.new(2.4, 2.8), Speed = NumberRange.new(0.55, 0.65),
		EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(4, 4), Drag = 0,
		Size = seq(0.07, 0.03), Color = ColorSequence.new(C.Ink), Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.2), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		LightEmission = 0.3,
	})
	local lastAlpha = -1
	h.tick = function(_, _, dist)
		-- the door is a night thing, like the lily (AlchemyFlowers: when = "night")
		local night = V.night()
		local alpha = (dist < K.DoorWithin and night > 0) and 1 - (1 - K.DoorAlpha) * night or 1
		if math.abs(alpha - lastAlpha) > 0.01 then
			lastAlpha = alpha
			for _, b in ipairs(door) do b.Transparency = NumberSequence.new(alpha) end
		end
	end
end

-- Unstill Rose (Lythania): the petals' colour walks the Theme's hues, one loop every 24 s or more
KINDS.Unstill = function(h, ctx)
	local hues = { C.Wine, C.Gold, C.Verdigris, C.Tide }
	for _, p in ipairs(ctx.parts.Bloom) do keep(h, p, "Color") end
	local holder = part({ Size = Vector3.new(1.4, 0.2, 1.4), Transparency = 1, CFrame = CFrame.new(ctx.centre + Vector3.new(0, ctx.height * 0.8, 0)) }, ctx.folder)
	table.insert(h.owned, { holder })
	local petals = emitter(h, 1, holder, {
		Rate = 0.5, Lifetime = NumberRange.new(3.5, 4.5), Speed = NumberRange.new(0.2, 0.4), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 0.08, 0), Drag = 0.6, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
		Size = seq(0.1, 0.06), Transparency = seq(0.1, 1), Texture = CFG.Tex.Smoke, LightEmission = 0,
	})
	local lastColor = 0
	h.tick = function(_, now, dist)
		if dist > CFG.Glow then return end
		for i, p in ipairs(ctx.parts.Bloom) do
			p.Color = lerpColor(hues, now / CFG.Unstill.Loop + i * 0.07)
		end
		if now - lastColor > 0.5 then
			lastColor = now
			petals.Color = ColorSequence.new(lerpColor(hues, now / CFG.Unstill.Loop + 0.05))
		end
	end
end

-- Salt-light Anemone (Thalasys): tide tips pulse over 2.5 s, one thin ring every 3 s, small bubbles
KINDS.Saltlight = function(h, ctx)
	local K = CFG.Saltlight
	-- tips pulse from deep sea to pale foam: value contrast against the grass in daylight
	local dark = C.Tide:Lerp(C.Abyss, 0.45)
	local bright = C.Tide:Lerp(C.Ink, 0.45)
	for _, p in ipairs(ctx.parts.Heart) do keep(h, p, "Color") end
	local ringSegs = newRing(h, K.Segments, C.Tide:Lerp(C.Ink, 0.25), ctx.folder, K.RingWidth)
	local holder = part({ Size = Vector3.new(0.8, 0.2, 0.8), Transparency = 1, CFrame = CFrame.new(ctx.centre + Vector3.new(0, ctx.height * 0.7, 0)) }, ctx.folder)
	table.insert(h.owned, { holder })
	emitter(h, 2, holder, {
		Rate = 1.2, Lifetime = NumberRange.new(1.8, 2.4), Speed = NumberRange.new(0.8, 1.1), SpreadAngle = Vector2.new(12, 12),
		Size = seq(0.05, 0.03), Transparency = seq(0.45, 1), Color = ColorSequence.new(C.Ink), LightEmission = 0.15,
	})
	light(h, holder, C.Tide, K.LightRange, 0.6)
	h.tick = function(_, now, dist)
		local pulse = 0.5 + 0.5 * math.sin(now / K.Pulse * math.pi * 2)
		local col = dark:Lerp(bright, pulse)
		for _, p in ipairs(ctx.parts.Heart) do p.Color = col end
		if h.lights then for _, l in ipairs(h.lights) do l.Brightness = 0.35 + 0.35 * pulse end end
		if dist < CFG.Full and h.quality >= 1 then
			local a = (now % K.RingEvery) / K.RingEvery
			placeRing(ringSegs, ctx.centre, K.RingFrom + (K.RingTo - K.RingFrom) * a, 0.25 + 0.75 * a)
		elseif ringSegs[1].Transparency < 1 then
			for _, s in ipairs(ringSegs) do s.Transparency = 1 end
		end
	end
end

-- Moonwrit (Aranyi; Vargos' debt paid): a 12-stud moonbeam fading upward; ink wedge-script lifts off and flakes
KINDS.Moonwrit = function(h, ctx)
	local K = CFG.Moonwrit
	local anchor = part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(ctx.centre) }, ctx.folder)
	table.insert(h.owned, { anchor })
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, K.BeamHeight, 0)
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0.05, 0)
	a1.Parent = anchor
	-- the moonbeam: night only, three soft layers (thin core, wider faint halo) fading upward
	local beams = {}
	for _, layer in ipairs(K.Layers) do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Width0, beam.Width1 = layer[1] * 1.3, layer[1]
		beam.FaceCamera = true
		beam.Color = ColorSequence.new(C.Ink)
		beam.LightEmission = CFG.LightEmission
		beam.LightInfluence = 0 -- moonlight is its own light: it must read in the dark
		beam.Segments = 2
		beam.Enabled = false
		beam.Parent = anchor
		table.insert(beams, { b = beam, alpha = layer[2] })
	end
	local lastNight = -1
	local function setBeams(night)
		if math.abs(night - lastNight) < 0.02 then return end
		lastNight = night
		for _, l in ipairs(beams) do
			local a = 1 - (1 - l.alpha) * night
			l.b.Enabled = night > 0.01
			l.b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, a + (1 - a) * 0.4), NumberSequenceKeypoint.new(1, a) })
		end
	end
	-- wedge-script marks: WedgeParts rising on a slow spiral; past halfway they shrink, tumble and fade (dry clay)
	local live, pool = {}, {}
	local nextAt = 0
	local function take()
		local w = table.remove(pool)
		if not w then
			w = part({ Class = "WedgePart", Size = Vector3.new(0.03, 0.16, 0.11), Color = C.Ink, Transparency = 1 }, ctx.folder)
			table.insert(h.owned, { w })
		end
		return w
	end
	h.tick = function(_, now, dist)
		setBeams(V.night())
		local cap = (dist < CFG.Full) and (K.Wedges[h.quality] or 0) or 0
		if cap > 0 and now >= nextAt and #live < cap then
			nextAt = now + K.WedgeEvery
			table.insert(live, { p = take(), t0 = now, a = math.random() * math.pi * 2, spin = (math.random() - 0.5) * 6 })
		end
		local parts, cfs = {}, {}
		for i = #live, 1, -1 do
			local w = live[i]
			local u = (now - w.t0) / K.WedgeLife
			if u >= 1 or cap == 0 then
				w.p.Transparency = 1
				table.insert(pool, w.p)
				table.remove(live, i)
			else
				local flake = math.max(0, (u - 0.55) / 0.45)
				local ang = w.a + u * 2.2
				local r = 0.75 + u * 0.5
				local pos = ctx.centre + Vector3.new(math.cos(ang) * r, ctx.height * 0.9 + u * 1.6, math.sin(ang) * r)
				local s = 1 - 0.5 * flake
				w.p.Size = Vector3.new(0.03, 0.16 * s, 0.11 * s)
				w.p.Transparency = 0.1 + 0.9 * flake
				table.insert(parts, w.p)
				table.insert(cfs, CFrame.new(pos) * CFrame.Angles(flake * w.spin, -ang, flake * w.spin * 0.5))
			end
		end
		if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	end
	-- a faint self-lit halo on the flower head at night (no Neon): slow soft puffs that hold still
	local halo = part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(ctx.centre + Vector3.new(0, ctx.height * 0.85, 0)) }, ctx.folder)
	table.insert(h.owned, { halo })
	local haloE = emitter(h, 1, halo, {
		Rate = 1.2, Lifetime = NumberRange.new(1.6, 2), Speed = NumberRange.new(0), Size = seq(0.9, 1.1),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.82), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(C.Tide:Lerp(C.Ink, 0.6)), Texture = CFG.Tex.Smoke, LightEmission = 0.3, LightInfluence = 0,
	})
	local tickBeams, haloNight = h.tick, -1
	h.tick = function(dt, now, dist)
		local night = V.night()
		if math.abs(night - haloNight) > 0.02 then
			haloNight = night
			haloE.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 1 - 0.18 * night), NumberSequenceKeypoint.new(1, 1) })
		end
		tickBeams(dt, now, dist)
	end
	emitter(h, 2, anchor, { -- moon dust, very faint
		Rate = 1.5, Lifetime = NumberRange.new(3, 4), Speed = NumberRange.new(0.15, 0.3), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 0.1, 0), Size = seq(0.05, 0.02), Transparency = seq(0.3, 1), Color = ColorSequence.new(C.Tide:Lerp(C.Ink, 0.5)), LightEmission = 0.3,
		LightInfluence = 0,
	})
end

-- Agni's Wick (the First Flame): the flame flickers in size, never in brightness; embers rise and go out
KINDS.Wick = function(h, ctx)
	local K = CFG.Wick
	for _, p in ipairs(ctx.parts.Heart) do keep(h, p, "Size") end
	local base = {}
	for i, p in ipairs(ctx.parts.Heart) do
		base[i] = p.Size * K.FlameScale -- a bigger flame: it must read at noon
		p.Size = base[i]
	end
	local holder = part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(ctx.centre + Vector3.new(0, ctx.height * 0.92, 0)) }, ctx.folder)
	table.insert(h.owned, { holder })
	emitter(h, 1, holder, { -- flame wisps off the tip
		Rate = 10, Lifetime = NumberRange.new(0.35, 0.5), Speed = NumberRange.new(0.6, 0.9), SpreadAngle = Vector2.new(8, 8),
		Size = seq(0.32, 0.04), Transparency = seq(0.15, 1), Color = ColorSequence.new(C.Alarm, C.Gold), Texture = CFG.Tex.Fire, LightEmission = 0.3,
		LightInfluence = 0.3, -- keeps its own colour in full sun
	})
	emitter(h, 2, holder, { -- embers
		Rate = 3, Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(0.8, 1.3), SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0, 0.3, 0), Drag = 0.4, Size = seq(0.07, 0.02), Transparency = seq(0, 1), Color = ColorSequence.new(C.Alarm), LightEmission = 0.3,
	})
	light(h, holder, C.Alarm, K.LightRange, K.LightBrightness)
	local seed = math.random() * 100
	h.tick = function(_, now, dist)
		if dist > CFG.Full then return end
		local f = 1 + K.Flicker * math.noise(now * 3.1, seed)
		local g = 1 + K.Flicker * 1.6 * math.noise(now * 4.3, seed + 7)
		for i, p in ipairs(ctx.parts.Heart) do
			p.Size = Vector3.new(base[i].X * f, base[i].Y * g, base[i].Z * f)
		end
	end
end

-- Pact Bloom (the smog pact): ash falls on a ring outside it, never inside; a near-invisible tide dome at Q2+
KINDS.Pact = function(h, ctx)
	local K = CFG.Pact
	local r = K.Ring
	-- the emitter's Cylinder shape stands on the part's Y axis: a flat holder, radius from X / Z
	-- ash falls from just over the bloom, inside a 6-stud radius, and is gone before it lands: falling ash, not smoke
	local ring = part({ Size = Vector3.new(r * 2, 0.2, r * 2), Transparency = 1, CFrame = CFrame.new(ctx.centre + Vector3.new(0, ctx.height + 0.8, 0)) }, ctx.folder)
	table.insert(h.owned, { ring })
	for slot = 1, 3 do
		emitter(h, slot, ring, {
			Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			Rate = ({ 1.2, 1.5, 2.2 })[slot], Lifetime = NumberRange.new(2.2, 2.6), Speed = NumberRange.new(0.05, 0.15),
			Acceleration = Vector3.new(0, -1.1, 0), Drag = 0.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
			Size = seq(0.2, 0.14), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(0.8, 0.4), NumberSequenceKeypoint.new(1, 1) }),
			Color = ColorSequence.new(C.Fog:Lerp(C.Abyss, 0.3)), -- dark flakes read on light grass
			Texture = CFG.Tex.Smoke, LightEmission = 0, LightInfluence = 1,
		})
	end
	local dome = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(r * 1.8, r * 1.8, r * 1.8), Color = C.Tide, Transparency = 1,
		CFrame = CFrame.new(ctx.centre) }, ctx.folder)
	table.insert(h.owned, { dome })
	h.tick = function()
		dome.Transparency = (h.quality >= 2 and h.dist < CFG.Glow) and K.DomeAlpha or 1
	end
end

-- Horseman's Step (Amaria's Horseman of Life): one gold ring at a time in walking order, gold motes, low wine-soft haze
KINDS.Step = function(h, ctx)
	local K = CFG.Step
	local ringSegs = newRing(h, K.Segments, C.Gold, ctx.folder, K.RingWidth)
	-- corruption is not healing: the pale petals take a wine-soft blush, the hearts a light gold (their size stays: they sit in the blossoms)
	for _, p in ipairs(ctx.parts.Bloom) do
		keep(h, p, "Color")
		p.Color = p.Color:Lerp(C.WineSoft, K.Blush)
	end
	for _, p in ipairs(ctx.parts.Heart) do
		keep(h, p, "Color")
		p.Color = C.Gold:Lerp(C.Ink, K.Bright)
	end
	local holder = part({ Size = Vector3.new(0.8, 0.2, 0.8), Transparency = 1, CFrame = CFrame.new(ctx.centre) }, ctx.folder)
	table.insert(h.owned, { holder })
	local motes = emitter(h, 1, holder, {
		Rate = 2, Lifetime = NumberRange.new(1.6, 2.2), Speed = NumberRange.new(0.4, 0.7), SpreadAngle = Vector2.new(20, 20),
		Size = seq(0.1, 0.03), Transparency = seq(0.05, 1), Color = ColorSequence.new(C.Gold), LightEmission = 0.3,
	})
	local hazeHolder = part({ Size = Vector3.new(5, 0.1, 5), Transparency = 1, CFrame = CFrame.new(ctx.centre + Vector3.new(0, 0.1, 0)) }, ctx.folder)
	table.insert(h.owned, { hazeHolder })
	emitter(h, 2, hazeHolder, {
		Shape = Enum.ParticleEmitterShape.Box, Rate = 0.6, Lifetime = NumberRange.new(4, 5), Speed = NumberRange.new(0.02, 0.06),
		Size = seq(1.2, 1.6), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.9), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(C.WineSoft), Texture = CFG.Tex.Smoke, LightEmission = 0, LightInfluence = 1,
		Acceleration = Vector3.new(0, 0, 0),
	})
	local prints = ctx.roots
	h.tick = function(_, now, dist)
		if #prints == 0 then return end
		local stepT = now / K.RingEvery
		local i = math.floor(stepT) % #prints + 1
		local u = stepT % 1
		local at = prints[i].cf.Position
		holder.CFrame = CFrame.new(at + Vector3.new(0, 0.5, 0))
		h.glintAt = at + Vector3.new(0, ctx.height + 0.25, 0)
		if dist < CFG.Full then
			placeRing(ringSegs, at, K.Ring, 0.45 + 0.55 * math.abs(u * 2 - 1))
		elseif ringSegs[1].Transparency < 1 then
			for _, s in ipairs(ringSegs) do s.Transparency = 1 end
		end
	end
end

---------------------------------------------------------------------------
-- runtime
---------------------------------------------------------------------------
local Handle = {}
Handle.__index = Handle

-- 0 by day, 1 at night, easing through the hour around 06:00 and 18:00 (as GrassSystem's motes);
-- read at most twice a second
local WorldTime, nightAt, nightVal = nil, -1, 0
function V.night()
	local t = os.clock()
	if t - nightAt < 0.5 then return nightVal end
	nightAt = t
	if WorldTime == nil then
		local m = ReplicatedStorage:FindFirstChild("WorldTime")
		local ok, mod = pcall(function() return m and require(m) end)
		WorldTime = ok and mod or false
	end
	local clock
	if WorldTime then
		local ok, c = pcall(WorldTime.clock)
		if ok and type(c) == "number" then clock = c end
	end
	clock = clock or game:GetService("Lighting").ClockTime
	local toDusk = math.min(math.abs(clock - 6), math.abs(clock - 18))
	local dark = (clock < 6 or clock > 18) and 1 or 0
	nightVal = toDusk >= 0.5 and dark or (0.5 + (dark - 0.5) * toDusk * 2)
	return nightVal
end

-- the glint colour of each kind (Theme tokens)
local GLINT = {
	Ledger = "Ink", Unstill = "Verdigris", Saltlight = "Tide", Moonwrit = "Ink", Wick = "Alarm", Pact = "Tide", Step = "Gold",
}

local function addGlint(h, ctx, kind)
	local G = CFG.Glint
	local holder = part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1,
		CFrame = CFrame.new(ctx.centre + Vector3.new(0, (ctx.height or 1) + 0.25, 0)) }, ctx.folder)
	table.insert(h.owned, { holder })
	local e = Instance.new("ParticleEmitter")
	e.Texture = CFG.Tex.Mote
	e.Rate = 0
	e.Lifetime = NumberRange.new(G.Life)
	e.Speed = NumberRange.new(0)
	e.Rotation = NumberRange.new(0, 90)
	e.RotSpeed = NumberRange.new(-30, 30)
	-- slow, so it is on screen about half the time: fades in, grows Size[1] -> Size[2], fades out
	e.Size = NumberSequence.new(G.Size[1], (G.SizeBy and G.SizeBy[kind]) or G.Size[2])
	local inT, outT = G.FadeIn / G.Life, 1 - G.FadeOut / G.Life
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(inT, G.Peak),
		NumberSequenceKeypoint.new(math.max(inT, outT), G.Peak), NumberSequenceKeypoint.new(1, 1) })
	local token = C[GLINT[kind] or "Ink"] or C.Ink
	e.Color = ColorSequence.new(token:Lerp(C.Ink, G.Lighten)) -- lighter than its token: it must part from green grass
	e.LightEmission = CFG.LightEmission
	e.LightInfluence = 0 -- its own colour by day and by night
	e.ZOffset = G.ZOffset -- drawn in front of the grass blades around it
	e.LockedToPart = true
	e.Parent = holder
	h.glint = { e = e, holder = holder, nextAt = os.clock() + math.random() * G.Every[2] }
end

function V.attach(site, ctx)
	local f = site and require(script.Parent:WaitForChild("AlchemyFlowers"))[site.f]
	local build = f and f.vfx and KINDS[f.vfx]
	if not build then return nil end
	local h = setmetatable({ emitters = {}, owned = {}, quality = 2, dist = 0 }, Handle)
	build(h, ctx)
	addGlint(h, ctx, f.vfx)
	return h
end

function Handle:update(dt, now, dist, quality)
	self.quality = quality
	self.dist = dist
	-- emitters: on only within Full, by quality slot, rates scaled to the particle budget
	local slots = CFG.Slots[quality] or 0
	local budget = CFG.Budget[quality] or 0
	local want = 0
	for _, e in ipairs(self.emitters) do
		if e.slot <= slots then want += e.alive end
	end
	local scale = (want > budget and want > 0) and budget / want or 1
	for _, e in ipairs(self.emitters) do
		local on = dist < CFG.Full and e.slot <= slots
		if on and e.e.Rate ~= e.rate * scale then e.e.Rate = e.rate * scale end
		if e.e.Enabled ~= on then e.e.Enabled = on end
	end
	if self.lights then
		local on = quality >= 2 and dist < CFG.Glow
		for _, l in ipairs(self.lights) do
			if l.Enabled ~= on then l.Enabled = on end
		end
	end
	-- the glint: the far tier, any quality
	local g = self.glint
	if g and now >= g.nextAt then
		local G = CFG.Glint
		g.nextAt = now + G.Every[1] + math.random() * (G.Every[2] - G.Every[1])
		if dist >= G.From and dist < CFG.Glow then
			if self.glintAt then g.holder.CFrame = CFrame.new(self.glintAt) end
			g.e:Emit(1)
		end
	end
	if self.tick then self.tick(dt, now, dist) end
end

function Handle:destroy()
	for _, group in ipairs(self.owned) do
		for _, p in ipairs(group) do p:Destroy() end
	end
	self.owned = {}
	if self.restore then
		for _, r in ipairs(self.restore) do
			r[1][r[2]] = r[3]
		end
		self.restore = nil
	end
	self.tick = nil
end

function V.quality()
	local q = player and player:GetAttribute("Quality")
	return type(q) == "number" and math.clamp(math.floor(q), 0, 3) or 2
end

return V
