--!strict
-- Purpose: what a defence looks like (client). Parry: a ring of steel that the two crossed blades cut open. Block: half an arc pressed against the one who holds, by the form of the weapon, and their heels in the ground. Guard break: that arc in splinters. Dodge: one thin line from where they stood to where they stand.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop; numbers in StrikeComboData.guard; StrikeFX hands over the combat server's events.
-- Public: take(), on(), parry(parrier, attacker), block(target, attacker, heavy), broke(body, striker?), step(body), dodge(target), quick(), faint(), install(kit, flash), stats(), stop(). Looks only: windows, stuns and damage are the server's; the stop of both bodies is CombatClient's.

local UP = Vector3.yAxis
local parent = script.Parent :: Instance
local StrikeHeavy = require(parent:WaitForChild("StrikeHeavy")) :: any
local G = (require(parent:WaitForChild("StrikeComboData")) :: any).guard
local SCHOOLS = (require(parent:WaitForChild("StrikeData")) :: any).Schools
local lerp, unit, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.between
local FLAT = Vector3.new(1, 0, 1)

local StrikeGuard = {}
local kit: any
local flash: any
local alive = { parries = 0, blocks = 0, breaks = 0, dodges = 0 }
-- who stood against whom last: the server's "GuardBreak" names only the one who was broken
local against: { [Model]: { by: Model, at: number, parried: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- CombatClient calls this once when it starts: from then on it leaves these looks to this module. Until a version of it does, its own
-- effects are shown and nothing here is, so that no parry is ever drawn twice.
local handed = false
function StrikeGuard.take()
	handed = true
end

-- While this is true CombatClient leaves its own light, wave and sparks of a parry and a block out.
function StrikeGuard.on(): boolean
	if not kit or not handed then return false end
	local look = workspace:GetAttribute(SCHOOLS.LookAttribute)
	return look == nil or look == "heavy"
end

-- How much of a cut is left when it went through nobody.
function StrikeGuard.faint(): number
	return G.Dodge.Cut
end

-- The share of its usual time an answered cut still hangs.
function StrikeGuard.quick(): number
	return G.Quick
end

local function open(name: string, row: any): boolean
	if (alive :: any)[name] >= row.Most[kit.host.level()] then return false end
	(alive :: any)[name] += 1
	return true
end

local function shade(tint: Color3): Color3
	return if kit.isNight() then tint:Lerp(Color3.new(), G.Night) else tint
end

-- The weapon in somebody's hand as a line, or nil.
local function blade(body: Model?): (Vector3?, Vector3?)
	local base = if body then body:FindFirstChild("TrailBase", true) else nil
	local tip = if body then body:FindFirstChild("TrailTip", true) else nil
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return nil, nil end
	local a, b = base.WorldPosition, tip.WorldPosition
	if (b - a).Magnitude < 0.2 then return nil, nil end
	return a - (b - a).Unit * G.Hilt, b -- the trail begins above the hilt
end

-- The place on the first line that is closest to the second one, and how far apart they are there.
local function crossing(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3): (Vector3, Vector3)
	local u, v, w = a1 - a0, b1 - b0, a0 - b0
	local a, b, c, d, e = u:Dot(u), u:Dot(v), v:Dot(v), u:Dot(w), v:Dot(w)
	local den = a * c - b * b
	local s = if den > 1e-4 then math.clamp((b * e - c * d) / den, 0, 1) else 0.5
	local t = math.clamp((b * s + e) / c, 0, 1)
	s = math.clamp((b * t - d) / a, G.Blade[1], G.Blade[2])
	return a0 + u * s, b0 + v * t
end

-- The place where the two weapons meet: on the weapon of the one who answers, past their hands. Between the two fighters when it cannot be seen.
local function meeting(one: Model, other: Model?, mine: BasePart, theirs: BasePart?): Vector3
	local a0, a1 = blade(one)
	local b0, b1 = blade(other)
	if a0 and a1 and b0 and b1 then
		local p, q = crossing(a0, a1, b0, b1)
		return if (p - q).Magnitude < G.Gap then (p + q) / 2 else p
	end
	return if theirs then mine.Position:Lerp(theirs.Position, G.Between) + UP * G.Chest else mine.Position + mine.CFrame.LookVector * 1.6 + UP * G.Chest
end

-- One piece of steel through points: a grey body, a thin bright rim on its outer side, a dark inner edge. Thick in its middle and nothing at both ends, unless its form says otherwise.
type Steel = { body: { any }, rim: { any }, dark: { any } }
local function steel(count: number, z: number, whole: boolean, dull: number?): Steel
	local made: Steel = { body = {}, rim = {}, dark = {} }
	local grey = shade(G.Body:Lerp(G.Back, dull or 0))
	for i = 1, count do
		made.body[i] = kit.takeLink(nil, grey, 0, z, 5)
		made.rim[i] = kit.takeLink(nil, shade(G.Steel:Lerp(G.Body, (dull or 0) * 1.5)), if kit.isNight() then G.Emission[2] else G.Emission[1], z + 0.1, 5)
		if whole then made.dark[i] = kit.takeLink(nil, G.Back, 0, z - 0.1, 5) end
	end
	return made
end

local function swell(s: number): number
	return math.sin(math.pi * math.clamp(s, 0, 1)) ^ 0.75
end

-- a ring keeps its thickness and ends short: cut through, not faded
local function hoop(s: number): number
	return math.min(1, math.min(s, 1 - s) * 14 + 0.3)
end

local function draw(s: Steel, points: { Vector3 }, heart: Vector3, wide: number, alpha: number, shape: ((s: number) -> number)?, straight: boolean?)
	local form = shape or swell
	local function layer(links: { any }, off: number, share: number, clear: number)
		if #links == 0 then return end
		local moved = table.create(#points)
		for i, p in points do moved[i] = p + unit(heart - p, UP) * (wide * off * form((i - 1) / (#points - 1))) end
		kit.lay(links, moved, not straight, function(k: number): number return wide * share * form(k) end, function(): number return clear end)
	end
	layer(s.body, 0, 1, alpha)
	layer(s.rim, -0.5, G.RimWide, alpha)
	layer(s.dark, 0.5, G.BackWide, alpha)
end

local function giveSteel(s: Steel)
	kit.giveAll(s.body)
	kit.giveAll(s.rim)
	kit.giveAll(s.dark)
end

-- A thin line of one colour.
local function hair(count: number, z: number): { any }
	local links = {}
	for i = 1, count do links[i] = kit.takeLink(nil, shade(G.Steel), 0, z, 5) end
	return links
end

local function formOf(attacker: Model?): (string, number)
	local weapon = if attacker then attacker:GetAttribute("Weapon") else nil
	if type(weapon) ~= "string" then return "edge", 1 end
	return SCHOOLS.WeaponForm[weapon] or "edge", SCHOOLS.WeaponSize[weapon] or 1
end

local function awayFrom(body: BasePart, other: BasePart?): Vector3
	return unit((if other then body.Position - other.Position else -body.CFrame.LookVector) * FLAT, -body.CFrame.LookVector)
end

local function footOf(root: BasePart, ignore: { Instance }): (Vector3?, Vector3)
	local hit = kit.host.ray(root.Position, -UP * 8, ignore)
	return if hit then hit.Position else nil, if hit then hit.Normal else UP
end

-- Two heels that are pushed over the ground: the marks follow the one who slides as far as the server lets them.
local function heels(root: BasePart, ignore: { Instance }, away: Vector3, deep: number)
	local H = G.Heels
	local foot, normal = footOf(root, ignore)
	if not foot or not kit.uploaded("PlainLine") or kit.host.level() < H.From then return end
	local from = root.Position
	local links = {}
	for i = 1, 2 do
		for _, tint in { H.Lip, H.Soil } do
			table.insert(links, kit.takeLink(kit.image("PlainLine"), if kit.isNight() then tint:Lerp(Color3.new(), 0.6) else tint, 0, 0.05 * #links, 1))
		end
	end
	local far, thrown = 0, 0
	local way = away
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= H.Stays + H.Sinks or not root.Parent then return false end
			if t < H.Slides then
				local gone = (root.Position - from) * FLAT
				if gone:Dot(away) > far then
					far = gone:Dot(away)
					if far > 0.3 then way = unit(gone, away) end
				end
			end
			local long = far + H.Least
			local across = normal:Cross(way)
			while thrown < far and t < H.Slides do
				for side = -1, 1, 2 do kit.burst(G, { "Grit" }, foot + way * thrown + across * (H.Apart * side) + UP * 0.2, unit(way + UP * 0.9, UP), Vector3.zero, 1, deep) end
				thrown += H.Every
			end
			local sinks = math.max(0, (t - H.Stays) / H.Sinks)
			for i, link in links do
				local side = if i <= 2 then -1 else 1
				local lip = i % 2 == 1
				local lift = normal * (if lip then 0.06 else 0.09)
				-- the one in front was set back a little: nobody stands with both feet on one line
				local start = foot + across * (H.Apart * side) + way * (if side < 0 then 0.5 else -0.35) + lift
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(start + way * long, -way, across), CFrame.fromMatrix(start, -way, across)
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.FaceCamera = false
				local wide = H.Wide * deep * (if lip then 1.7 else 1)
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.Transparency = NumberSequence.new(sinks)
				link.beam.Enabled = true
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

---------------------------------------------------------------------------
-- Parry: the ring is hollow and open where the blades leave it, so both stay free to read
---------------------------------------------------------------------------
function StrikeGuard.parry(parrier: Model, attacker: Model?)
	local P = G.Parry
	local mine = kit.rootOf(parrier)
	local camera = workspace.CurrentCamera
	if not mine or not camera or not open("parries", P) then return end
	local theirs = if attacker then kit.rootOf(attacker) else nil
	if attacker then against[attacker] = { by = parrier, at = os.clock(), parried = true } end
	local at = meeting(parrier, attacker, mine, theirs)
	local _, size = formOf(attacker)
	size = lerp(1, size, 0.5)
	local q = kit.host.level()
	-- it stands across the sight of whoever looks, leaning a little with the blow
	local look = unit(at - camera.CFrame.Position, camera.CFrame.LookVector)
	-- longer along the weapon that turned the blow away, and heavier on the side the blow came from: struck steel, not a drawn circle
	local a0, a1 = blade(parrier)
	local mineWay = if a0 and a1 then a1 - a0 else UP
	local top = unit(mineWay - look * mineWay:Dot(look), UP)
	local side = look:Cross(top) * P.Narrow
	local _, cut = StrikeHeavy.cutOf({ attacker = attacker, blow = look })
	local heavy = math.atan2(-cut:Dot(top), -cut:Dot(side))
	-- the four ends of the two blades, as this player sees them: the ring has a gap at each
	local rays: { { at: number, gap: number } } = {}
	local full = P.Radius * size
	for _, body in { parrier, attacker :: any } do
		local a, b = blade(body)
		if a and b then
			for _, p in { a, b } do
				local off = p - at
				local x, y = off:Dot(side) / (P.Narrow * P.Narrow), off:Dot(top)
				if x * x + y * y > 0.16 then table.insert(rays, { at = math.atan2(y, x) % (2 * math.pi), gap = P.Gap }) end
			end
		end
		-- and where a hand lies over it
		for _, name in { "RightHand", "LeftHand" } do
			local hand = body and body:FindFirstChild(name)
			if not hand or not hand:IsA("BasePart") then continue end
			local off = hand.Position - at
			local x, y = off:Dot(side) / (P.Narrow * P.Narrow), off:Dot(top)
			if math.abs(math.sqrt(x * x + y * y) - full) < P.Hand then table.insert(rays, { at = math.atan2(y, x) % (2 * math.pi), gap = P.Hand / full }) end
		end
	end
	if #rays < 2 then rays = { { at = 0.7, gap = P.Gap }, { at = 0.7 + math.pi, gap = P.Gap } } end
	table.sort(rays, function(a, b): boolean return a.at < b.at end)
	local arcs: { { from: number, to: number, steel: Steel, echo: { any }?, form: (s: number) -> number } } = {}
	for i, ray in rays do
		local following = rays[i % #rays + 1]
		local from, to = ray.at + ray.gap, following.at + (if i == #rays then 2 * math.pi else 0) - following.gap
		if to - from < P.Least then continue end
		local share = math.clamp((to - from) / math.pi, 0.35, 1)
		local count = math.max(2, math.ceil(P.Links[q] * share))
		table.insert(arcs, { from = from, to = to, steel = steel(count, P.Z, q >= 1), echo = if q >= 2 then hair(math.max(2, math.ceil(count * 0.6)), P.Z - 0.2) else nil, form = function(s: number): number return hoop(s) * lerp(P.Light, 1, (1 + math.cos(lerp(from, to, s) - heavy)) / 2) end })
	end
	local function ring(arc: any, count: number, radius: number, turn: number): { Vector3 }
		local points = table.create(count + 1)
		for k = 0, count do
			local a = lerp(arc.from, arc.to, k / count) + turn
			points[k + 1] = at + (side * math.cos(a) + top * math.sin(a)) * radius
		end
		return points
	end
	if q >= 1 then
		-- what flies off goes back along the blow, never at the one who parried
		local back = if theirs then unit((theirs.Position - mine.Position) * FLAT, mine.CFrame.LookVector) else mine.CFrame.LookVector
		kit.burst(G, { "Spark" }, at, unit(back * 0.5 + UP * 0.7 + look:Cross(top) * between({ -0.8, 0.8 }), UP), Vector3.zero, 1, 1)
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= P.Gone then return false end
			local out = 1 - (1 - math.min(1, t / P.Opens)) ^ 3
			local ends = math.clamp((t - P.Holds) / (P.Gone - P.Holds), 0, 1)
			local radius = P.Radius * size * (lerp(P.Starts, 1, out) + P.Drifts * math.min(1, t / P.Gone))
			local rung = math.clamp((t - P.Echo.After) / (P.Gone - P.Echo.After), 0, 1)
			for _, arc in arcs do
				-- while it ends, every arc draws back from its ends
				local short = (arc.to - arc.from) * 0.3 * ends
				local now_ = { from = arc.from + short, to = arc.to - short }
				draw(arc.steel, ring(now_, #arc.steel.body, radius, 0), at, P.Wide * size * (1 - ends) ^ 1.2, 0, arc.form)
				if arc.echo then
					if t < P.Echo.After then continue end
					kit.lay(arc.echo, ring(arc, #arc.echo, radius * lerp(1.12, P.Echo.Far, 1 - (1 - rung) ^ 2), 0), true, function(): number return P.Echo.Wide * size * (1 - rung) end, function(): number return P.Echo.Alpha end)
				end
			end
			return true
		end,
		done = function()
			for _, arc in arcs do
				giveSteel(arc.steel)
				if arc.echo then kit.giveAll(arc.echo) end
			end
			alive.parries -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- The arc of a block: bent round the one who holds, open where the weapons meet
---------------------------------------------------------------------------
type Arc = { at: Vector3, along: Vector3, back: Vector3, half: number, deep: number }
local function bent(arc: Arc, from: number, to: number, count: number, pressed: number): { Vector3 }
	local points = table.create(count + 1)
	for k = 0, count do
		local a = lerp(from, to, k / count)
		points[k + 1] = arc.at + arc.along * (arc.half * math.sin(a)) + arc.back * (arc.half * arc.deep * (1 - math.cos(a)) + pressed)
	end
	return points
end

-- Which way an arc bends: round the one who holds and a little to the side the eye is on, so that it is an arc from the front and from behind too, never a straight line.
local function bendOf(at: Vector3, along: Vector3, away: Vector3): Vector3
	local camera = workspace.CurrentCamera
	local side = unit(along:Cross(away), away)
	local look = if camera then unit(at - camera.CFrame.Position, away) else away
	local across = unit(along:Cross(look), side)
	if across:Dot(away) < 0 then across = -across end
	return unit(away + across * G.Block.Turn, away)
end

-- Square to the push: along the cut, but never so flat that it cannot be told from a line on the ground.
local function alongOf(attacker: Model?, away: Vector3, form: string): Vector3
	if form == "point" then return unit(UP * 0.9 + away:Cross(UP) * 0.45, UP) end
	local _, cut = StrikeHeavy.cutOf({ attacker = attacker, blow = away })
	cut = unit(cut - away * cut:Dot(away), UP)
	local stands = G.Block.Stands
	if math.abs(cut.Y) < stands then cut = unit(cut * FLAT + UP * (if cut.Y < 0 then -stands else stands), UP) end
	return cut
end

function StrikeGuard.block(target: Model, attacker: Model?, heavy: boolean?)
	local B = G.Block
	local root = kit.rootOf(target)
	if not root or not open("blocks", B) then return end
	local theirs = if attacker then kit.rootOf(attacker) else nil
	if attacker then against[target] = { by = attacker, at = os.clock(), parried = false } end
	local form, size = formOf(attacker)
	local F = B.Forms[form]
	local big = if heavy then B.Heavy else 1
	local away = awayFrom(root, theirs)
	local at = meeting(target, attacker, root, theirs)
	local along = alongOf(attacker, away, form)
	-- before the weapon, never over the hands that hold it
	local front = (root.Position - at):Dot(away)
	if front < B.Before then at -= away * (B.Before - front) end
	at = Vector3.new(at.X, math.min(at.Y, root.Position.Y + B.Top), at.Z)
	-- who looks over the back of the one who holds sees it beside them, on the side the blow came to, not hidden by them or across their head
	local camera = workspace.CurrentCamera
	local sight = if camera then unit((root.Position - camera.CFrame.Position) * FLAT, away) else away
	if sight:Dot(away) < -0.5 then
		local side = sight:Cross(UP)
		local off = (at - root.Position):Dot(side)
		if math.abs(off) < B.Beside then at += side * ((if off < 0 then -B.Beside else B.Beside) - off) end
	end
	local offset = at - root.Position
	local arc: Arc = { at = at, along = along, back = bendOf(at, along, away), half = F.Half * size * big, deep = F.Deep }
	local q = kit.host.level()
	local count = B.Links[q]
	local dull = if heavy then B.Dull * 0.5 else B.Dull
	local horns = { steel(count, B.Z, q >= 1, dull), steel(count, B.Z, q >= 1, dull) }
	local wide = F.Wide * big
	local ignore: { Instance } = if attacker then { target, attacker } else { target }
	if q >= 1 then
		kit.burst(G, { F.Puff }, at, unit(along * (if form == "blunt" then 0.2 else 1) + UP * 0.25 - away * 0.25, UP), Vector3.zero, big, big)
	end
	local foot = footOf(root, ignore)
	if foot then kit.burst(G, { "Dust" }, foot + away * 0.5 + UP * 0.3, unit(away + UP * 0.35, UP), Vector3.zero, if heavy then 2 * F.Ground else F.Ground, if heavy then 1.3 else 0.8) end
	if heavy or form == "blunt" then heels(root, ignore, away, if heavy then F.Heel else F.Heel * 0.7) end
	local gone = B.Gone * F.Lasts * (if heavy then 1.25 else 1)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= gone or not root.Parent then return false end
			arc.at = root.Position + offset -- it goes along with the one who is pushed
			local u = t / gone
			local hit = math.min(1, t / B.Opens)
			-- it arrives thick, is pressed in and thins: weight that was taken, not thrown back
			local pressed = B.Pressed * F.Push * big * (1 - (1 - u) ^ 3)
			local thin = wide * (1 - u ^ 1.6)
			for i, horn in horns do
				local way = if i == 1 then 1 else -1
				local reach = F.Open * lerp(0.45, 1, hit)
				-- a thin blade slides: one horn runs on, the other is left behind
				if F.Slides then reach *= if i == 1 then 1 + 0.35 * u else 1 - 0.55 * u end
				draw(horn, bent(arc, way * B.Gap / arc.half, way * math.max(reach, B.Gap / arc.half + 0.1), count, pressed), arc.at + arc.back * 9, thin, 0, function(k: number): number return math.min(1, k * 9 + 0.5) * (1 - k ^ 1.5) ^ 0.8 end)
			end
			return true
		end,
		done = function()
			for _, horn in horns do giveSteel(horn) end
			alive.blocks -= 1
		end,
	})
end

---------------------------------------------------------------------------
-- Guard break: the arc bursts into uneven iron splinters that are flung outward and fall
---------------------------------------------------------------------------
local function shatter(body: Model, root: BasePart, by: Model?)
	local K = G.Break
	if not body.Parent or not open("breaks", K) then return end
	local theirs = if by then kit.rootOf(by) else nil
	local away = awayFrom(root, theirs)
	local side = away:Cross(UP)
	local at = root.Position - away * K.Before + UP * 0.5
	local q = kit.host.level()
	local count = K.Pieces[q]
	local along = unit(UP + side * K.Lean, UP)
	local across = unit(along:Cross(away), side)
	local pieces: { { steel: Steel, mid: Vector3, points: { Vector3 }, heart: Vector3, fly: Vector3, axis: Vector3, spin: number, wide: number, form: (s: number) -> number } } = {}
	local arc: Arc = { at = at, along = along, back = bendOf(at, along, away), half = K.Half, deep = K.Deep }
	local from = -K.Open
	for i = 1, count do
		-- no two alike: long and short, each broken off with a corner in it and a blunt end
		local long = 2 * K.Open / count * between(K.Uneven)
		local points = bent(arc, from, math.min(K.Open, from + long), 2, 0)
		from += 2 * K.Open / count
		local mid = (points[1] + points[3]) / 2
		local out = unit(mid - at - away * (mid - at):Dot(away), along * (if math.random() < 0.5 then 1 else -1))
		points[2] += out * (between(K.Corner) * (if i % 2 == 0 then 1 else -0.7)) + across * between({ -0.2, 0.2 })
		for n, p in points do points[n] = p - mid end
		local ends = { between({ 0.3, 0.6 }), 1, between({ 0.12, 0.45 }) }
		if math.random() < 0.5 then ends[1], ends[3] = ends[3], ends[1] end
		table.insert(pieces, {
			steel = steel(2, K.Z, q >= 1, K.Dull), mid = mid, points = points, heart = -out * 9, wide = K.Wide * between({ 0.65, 1.2 }),
			fly = out * between(K.Out) + across * (between(K.Aside) * (if i % 2 == 0 then 1 else -1)) + away * between(K.Past) + UP * between(K.Up),
			axis = unit(away + across * between({ -0.8, 0.8 }) + along * between({ -0.5, 0.5 }), away), spin = between(K.Spin) * (if math.random() < 0.5 then -1 else 1),
			form = function(s: number): number return if s < 0.5 then lerp(ends[1], ends[2], s * 2) else lerp(ends[2], ends[3], s * 2 - 1) end,
		})
	end
	local ignore: { Instance } = if by then { body, by } else { body }
	local foot, normal = footOf(root, ignore)
	if foot then
		for i = 1, K.Dust do
			local a = (i - 0.5) / K.Dust * math.pi - math.pi / 2
			local way = away * math.cos(a) + side * math.sin(a)
			kit.burst(G, { "Dust" }, foot + way * 0.8 + UP * 0.3, unit(way + UP * 0.3, UP), Vector3.zero, 2, 1.5)
		end
	end
	heels(root, ignore, away, 1.3)
	if q >= 1 then kit.burst(G, { "Spark" }, at, unit(away + UP * 0.6, UP), Vector3.zero, 1.6, 1.2) end
	-- as long as the guard is open a thin pale edge stands round them
	if flash then flash(body, G.Back, K.Rim.Fill, K.Rim.Holds, shade(G.Steel), K.Rim.Alpha) end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= K.Gone then return false end
			local free = math.max(0, t - K.Whole)
			local u = free / (K.Gone - K.Whole)
			local run = (1 - 2 ^ (-K.Drag * free)) / (K.Drag * 0.693)
			for _, p in pieces do
				local turn = CFrame.fromAxisAngle(p.axis, p.spin * run)
				local mid = p.mid + p.fly * run - UP * (K.Falls * free * free / 2)
				if normal and foot then mid = Vector3.new(mid.X, math.max(mid.Y, foot.Y + 0.25), mid.Z) end
				local points = table.create(#p.points)
				for n, q_ in p.points do points[n] = mid + turn * q_ end
				draw(p.steel, points, mid + turn * p.heart, p.wide * (1 - u ^ 3), 0, p.form, true)
			end
			return true
		end,
		done = function()
			for _, p in pieces do giveSteel(p.steel) end
			alive.breaks -= 1
		end,
	})
end

function StrikeGuard.broke(body: Model, striker: Model?)
	local root = kit.rootOf(body)
	if not root then return end
	local last = against[body]
	local fresh = last ~= nil and os.clock() - last.at < G.Break.Remember
	local by = if fresh then last.by else striker
	-- a parry broke it: first the ring, then the guard, one loud thing at a time
	if fresh and last.parried then
		StrikeHeavy.after(math.max(0, G.Parry.Holds - (os.clock() - last.at)), function() shatter(body, root, by) end)
	else
		shatter(body, root, by)
	end
end

---------------------------------------------------------------------------
-- Dodge: quiet. One thin line from where they stood to where they stand, and the dust of the step
---------------------------------------------------------------------------
local steps: { [Model]: { from: Vector3, at: number } } = setmetatable({}, { __mode = "k" }) :: any

-- Somebody starts to dash: if a blow misses them for it, the line begins here.
function StrikeGuard.step(body: Model)
	local root = kit.rootOf(body)
	if root then steps[body] = { from = root.Position, at = os.clock() } end
end

function StrikeGuard.dodge(target: Model)
	local D = G.Dodge
	local root = kit.rootOf(target)
	if not root or not open("dodges", D) then return end
	local step = steps[target]
	-- their own dash is not always sent to them: then from where their speed says they come
	local from = if step and os.clock() - step.at < D.Remember then step.from else root.Position - root.AssemblyLinearVelocity * FLAT * D.Back
	local foot, normal = footOf(root, { target })
	local low = if foot then root.Position.Y - foot.Y - D.High else 2
	local links = { kit.takeLink(nil, shade(G.Steel), 0, 0.3, 1), kit.takeLink(nil, shade(G.Steel), 0, 0.3, 1) }
	local way = unit((root.Position - from) * FLAT, root.CFrame.LookVector)
	if foot then
		for i = 0, 1 do kit.burst(G, { "Low" }, Vector3.new(from.X, foot.Y + 0.3, from.Z) + way * (0.9 * i), unit(-way + normal * 0.25, UP), Vector3.zero, 1, 1) end
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / D.Gone
			if u >= 1 or not root.Parent then return false end
			-- it lets go where they stood first
			local a, b = from - UP * low, root.Position - UP * low
			local tail = a:Lerp(b, 0.85 * u ^ 1.5)
			kit.lay(links, { tail, tail:Lerp(b, 0.6), b }, false, function(s: number): number return D.Wide * (if s < 0.01 then 0 elseif s < 0.7 then 1 else 0.5) end, function(): number return lerp(D.Alpha, 1, u ^ 2) end)
			return true
		end,
		done = function()
			kit.giveAll(links)
			alive.dodges -= 1
		end,
	})
end

function StrikeGuard.install(lent: any, flashes: any)
	kit, flash = lent, flashes
end

function StrikeGuard.stats(): { parries: number, blocks: number, breaks: number, dodges: number }
	return table.clone(alive)
end

function StrikeGuard.stop()
	kit = nil
	alive.parries, alive.blocks, alive.breaks, alive.dodges = 0, 0, 0, 0
	table.clear(against)
	table.clear(steps)
end

return StrikeGuard
