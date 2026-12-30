--!strict
-- Purpose: the fire strike as a heavy one (client): fire is a hunger. It takes hold where the blade went in and eats its way over the victim from hit to hit; before the power move it draws in its breath, then it feeds and eats outward over the ground until it starves.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, lights and loop (through StrikeCombos.install); numbers in StrikeComboData.fireHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local MAX_DT = 1 / 30

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Wound = { limb: BasePart, at: Vector3, along: Vector3, out: Vector3, born: number }
type Tongue = { a: number, next: number, tall: number }
type Fire = {
	target: Model, from: Model?, foot: Vector3, normal: Vector3, way: Vector3, hits: number, last: number, heat: number, owed: number, ate: number,
	wounds: { Wound }, reach: number, want: number, pace: number, breath: number, fed: number?, edge: { Tongue }, touch: any, over: boolean, inner: number,
}

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, between, unit, around, aside = StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside
local onGround, shed, sprinkle = StrikeHeavy.onGround, StrikeHeavy.shed, StrikeHeavy.sprinkle
local after, gash, cutOf = StrikeHeavy.after, StrikeHeavy.gash, StrikeHeavy.cutOf
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeFire = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local fires: { [Model]: Fire } = setmetatable({}, { __mode = "k" }) :: any

-- A flame stands on the foot of its picture.
local function flame(row: any, name: string, foot: Vector3, size: number, carry: Vector3?)
	kit.burst(row, { name }, foot + UP * (row.Puffs[name].Size[1] * size * row.Foot), UP, carry or Vector3.zero, 1, size)
end

---------------------------------------------------------------------------
-- On the one who was hit
---------------------------------------------------------------------------
-- The cut itself keeps glowing on the body, and cools from its ends inward.
local function wound(row: any, f: Fire, info: HitInfo, root: BasePart, along: Vector3)
	local W = row.Wound
	local best, near = root, math.huge
	for _, name in row.Limbs do
		local limb = info.target:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local d = (limb.Position - info.position).Magnitude
			if d < near then best, near = limb, d end
		end
	end
	local out = unit((info.position - best.Position) * FLAT, -info.blow)
	local at = best.Position + out * (math.min(best.Size.X, best.Size.Z) * 0.5 + 0.06) + UP * math.clamp(info.position.Y - best.Position.Y, -best.Size.Y * 0.35, best.Size.Y * 0.35)
	local mine: Wound = { limb = best, at = best.CFrame:PointToObjectSpace(at), along = best.CFrame:VectorToObjectSpace(along), out = best.CFrame:VectorToObjectSpace(out), born = os.clock() }
	table.insert(f.wounds, mine)
	if #f.wounds > W.Most then table.remove(f.wounds, 1) end
	local links = { kit.takeLink(kit.image("StrikeGlow"), W.Char, 0, 0.05, 1), kit.takeLink(kit.image("StrikeGlow"), W.Tint, if kit.isNight() then 1 else W.Emission, 0.12, 1) }
	kit.host.run({
		step = function(now: number): boolean
			if not mine.limb:IsDescendantOf(workspace) then return false end
			local t = now - mine.born
			-- it glows as long as the fire has something to eat here
			local cold = math.clamp((t - W.Glows) / W.Cools, 0, 1)
			if cold >= 1 and f.over then return false end -- the char stays until the fire is gone
			local frame = mine.limb.CFrame
			local p, x, z = frame:PointToWorldSpace(mine.at), frame:VectorToWorldSpace(mine.along), frame:VectorToWorldSpace(mine.out)
			x = unit(x - z * x:Dot(z), aside(z))
			local open = math.min(1, t / 0.05)
			for i, link in links do
				local far = W.Long * open * (if i == 1 then 1.15 else 1 - 0.65 * cold)
				local y = z:Cross(x)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p - x * far, x, y), CFrame.fromMatrix(p + x * far, x, y)
				link.beam.FaceCamera = false
				local wide = if i == 1 then W.Wide * 2.2 else W.Wide * (1 - 0.5 * cold) * (1 + 0.2 * math.sin(now * 23 + mine.born))
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.Brightness = if i == 1 then 1 else W.Bright
				link.beam.Transparency = NumberSequence.new(if i == 1 then 0.15 else cold ^ 2)
				link.beam.Enabled = true
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

-- It eats outward from the wounds: only what lies within its reach of one of them burns.
local function burning(row: any, f: Fire): (Vector3?, BasePart?)
	local w = f.wounds[math.random(math.max(1, #f.wounds))]
	if not w or not w.limb:IsDescendantOf(workspace) then return nil, nil end
	local from = w.limb.CFrame:PointToWorldSpace(w.at)
	for _ = 1, 4 do
		local limb = f.target:FindFirstChild(row.Limbs[math.random(#row.Limbs)])
		if limb and limb:IsA("BasePart") then
			local size = limb.Size
			local side = if math.random() < 0.5 then -1 else 1
			-- the back and the sides burn: the face stays clear to read the fighter
			local at = limb.CFrame * Vector3.new(size.X * 0.45 * side * math.random(), size.Y * (math.random() - 0.45), size.Z * lerp(0.15, 0.55, math.random()))
			if (at - from).Magnitude < f.ate then return at, limb end
		end
	end
	return from, w.limb
end

---------------------------------------------------------------------------
-- On the ground: burnt earth, embers in its cracks, and the edge that eats on
---------------------------------------------------------------------------
local function ground(row: any, f: Fire)
	local G = row.Ground
	local gone: number? = nil
	local function far(): number?
		if f.over then
			gone = gone or os.clock()
			if os.clock() - (gone :: number) >= G.Stays then return nil end
		end
		return math.max(0.05, f.reach) * G.Picture
	end
	local function left(): number return if gone then math.clamp((os.clock() - gone) / G.Stays, 0, 1) else 0 end
	local q = kit.host.level()
	local foot = f.foot
	if q >= G.CharFrom then
		onGround("FireChar", G.Tint, 0, 1, G.Under, foot, f.normal, far, function(): number return lerp(G.CharAlpha, 1, left() ^ 3) end, f.way)
	end
	if q >= G.VeinsFrom then
		onGround("FireVeins", G.Tint, if kit.isNight() then 0.8 else 0.35, 1, G.Under + 0.1, foot + f.normal * 0.02, f.normal, far, function(): number
			-- embers breathe, and go out long before the char does
			local heat = math.clamp(f.heat, 0, 1) ^ 1.6
			return 1 - heat * G.Embers * (0.85 + 0.15 * math.sin(os.clock() * 7))
		end, f.way)
	end
	onGround("FireRim", G.Tint, if kit.isNight() then 0.7 else 0.25, G.Bright, G.Under + 0.2, foot + f.normal * 0.04, f.normal, far, function(): number
		local starve = math.clamp((f.want - f.reach) / math.max(f.want, 0.1) * 6, 0, 1) -- hot while it still eats
		local live = if f.fed then math.max(starve, f.heat - 0.55) else math.max(starve, f.heat)
		return 1 - math.clamp(live, 0, 1) ^ 0.7 * (if f.breath > 0 then 1 - 0.7 * f.breath else 1)
	end, f.way)
end

-- Does a flame here stand between the camera and a fighter?
local function hides(at: Vector3, eye: Vector3, root: BasePart?): boolean
	if not root then return false end
	local to, on = (root.Position - eye) * FLAT, (at - eye) * FLAT
	local far = to.Magnitude
	if far < 1e-3 then return false end
	local along = on:Dot(to) / far
	return along < far + 0.3 and (on - to * (along / far)).Magnitude < 1.8
end

local function burn(row: any, f: Fire)
	ground(row, f)
	kit.shine(row, function(): Vector3?
		local root = kit.rootOf(f.target)
		return if f.heat > 0.04 and not f.over then (if root then root.Position + UP else f.foot + UP * 2) else nil
	end, true)
	kit.host.run({
		step = function(now: number, dt: number): boolean
			dt = math.min(dt, MAX_DT)
			local q = kit.host.level()
			local since = now - f.last
			f.heat = math.max(0, f.heat - dt * (if since > row.Starve then row.Cool else 0.12))
			f.ate += dt * row.Eats
			-- the edge runs out fast and slows as it starves
			local gap = f.want * (1 - 0.45 * f.breath) - f.reach
			f.reach += gap * math.min(1, dt * f.pace)
			local root = kit.rootOf(f.target)
			local carry = if root then root.AssemblyLinearVelocity * 0.35 else Vector3.zero
			if root and f.breath <= 0 then
				f.owed += dt * row.Body[q] * math.min(1.5, f.heat) * (if kit.isMe(f.target) then row.Own else 1)
				while f.owed >= 1 do
					f.owed -= 1
					local at = burning(row, f)
					if at then
						local big = math.random() < 0.3 + 0.1 * f.hits
						flame(row, if big then "LickL" else "LickS", at - UP * 0.35, lerp(0.75, 1.2, math.random()) * (0.8 + 0.12 * math.min(f.hits, 4)), carry)
						if math.random() < 0.4 then kit.burst(row, { "Fly" }, at, UP, carry, 1, 1) end
					end
				end
			end
			-- the edge on the ground carries the flames, taller while it is still running
			if f.breath <= 0 and f.heat > 0.05 then
				local camera = workspace.CurrentCamera
				local eye = if camera then camera.CFrame.Position else f.foot + UP * 1000
				local striker = if f.from then kit.rootOf(f.from) else nil
				local count = row.Edge.Count[q] * math.clamp(f.reach / row.Reach[4], 0.25, 1)
				-- once it has fed the flames are down to embers within a second: burnt ground does not hurt and must not look as if
				local spent = if f.fed then math.clamp((now - (f.fed :: number) - row.Edge.Full) / row.Edge.Dies, 0, 1) else 0
				count *= 1 - spent
				for i, t in f.edge do
					if i > count then break end
					if now < t.next then continue end
					t.next = now + between(row.Edge.Again)
					local r = f.reach * (0.93 + 0.08 * math.sin(t.a * 5) + 0.05 * math.sin(t.a * 11))
					-- some of what is left inside still burns
					if i % 4 == 0 then r *= lerp(0.35, 0.8, math.random()) end
					local at = help.onSlope(f.foot, f.normal, f.foot.X + math.cos(t.a) * r, f.foot.Z + math.sin(t.a) * r)
					t.a += (math.random() - 0.5) * 0.25
					local size = t.tall * lerp(row.Edge.Low, 1, math.clamp(gap / math.max(f.want, 1) * 3, 0, 1)) * math.clamp(f.heat * 1.6, 0.45, 1)
					-- low where it burns between this player's eye and the fight, tall behind it
					local before = math.clamp(((f.foot - eye) * FLAT).Magnitude - ((at - eye) * FLAT).Magnitude, 0, 3) / 3
					size *= lerp(1, row.Edge.Before, before)
					if hides(at, eye, root) or hides(at, eye, striker) then size = math.min(size, row.Edge.Before) end
					if striker and ((striker.Position - at) * FLAT).Magnitude < row.Clear then size *= 0.5 end -- it eats the victim, not the one who struck
					flame(row, "Ground", at, size * (1 - 0.6 * spent))
					if math.random() < 0.35 then kit.burst(row, { "Fly" }, at + UP * 0.4, UP, Vector3.zero, 1, 1) end
				end
			end
			-- what it has eaten: ash that floats up, smoke
			if f.fed and now >= f.inner then
				f.inner = now + row.AshEvery[q]
				local a, d = math.random() * 6.28, f.reach * math.sqrt(math.random())
				local at = help.onSlope(f.foot, f.normal, f.foot.X + math.cos(a) * d, f.foot.Z + math.sin(a) * d)
				kit.burst(row, { "Ash", "Fly" }, at + UP * 0.2, UP, Vector3.zero, 1, 1)
				if math.random() < 0.3 then kit.burst(row, { "Smoke" }, at + UP * 0.5, UP, Vector3.zero, 1, 0.55) end
				if root and math.random() < 0.35 then kit.burst(row, { "Smoke" }, root.Position + UP * 1.2 + around(a) * 0.5, UP, Vector3.zero, 1, 0.6) end
			end
			return f.heat > 0 or since < 0.5
		end,
		done = function()
			f.heat, f.over = 0, true
			if fires[f.target] == f then fires[f.target] = nil end
			kit.release(row)
		end,
	})
end

---------------------------------------------------------------------------
-- The hits
---------------------------------------------------------------------------
-- The blade goes in: a hot lens, the flames are blown on through them the way it went, and molten sparks.
local function bite(row: any, f: Fire?, info: HitInfo, root: BasePart, n: number)
	local _, along = cutOf(info)
	local at = info.position
	gash(row, at, along, row.HitSize[n])
	kit.burst(row, { "Bite" }, at + info.blow * 0.8, along, Vector3.zero, 1, row.HitSize[n])
	kit.burst(row, { "Molten" }, at, unit(along * 0.8 + info.blow * 0.6 + UP * 0.25, UP), Vector3.zero, 0.45 + 0.25 * n, 1)
	-- tongues that the blow drives out behind them, longest along the cut
	local count = row.Driven[kit.host.level()]
	for i = 1, count do
		local lean = lerp(-1, 1, (i - 0.5) / count)
		local way = unit(info.blow + along * (0.45 + 0.35 * lean) + UP * (0.25 + 0.3 * math.abs(lean)), UP)
		kit.burst(row, { "Driven" }, at + way * lerp(0.5, 1.2, math.random()), way, Vector3.zero, 1, lerp(0.7, 1.15, math.random()) * row.HitSize[n])
	end
	if f then
		wound(row, f, info, root, along)
		shed(row, f.foot, f.normal, row.Pool.Size[n], 0.4)
	end
end

-- It has all it needs: the blaze goes up behind them and out from under them, and the edge runs.
local function feedOn(row: any, info: HitInfo, f: Fire, s: any)
	local q = kit.host.level()
	local now = os.clock()
	local root = kit.rootOf(info.target)
	if root then
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		f.foot, f.normal = foot, normal
	end
	local foot = f.foot
	local heart = if root then root.Position else foot + UP * 3
	local camera = workspace.CurrentCamera
	local away = unit((heart - (if camera then camera.CFrame.Position else heart - info.blow)) * FLAT, info.blow) -- behind them as this player sees it
	f.breath, f.heat, f.fed, f.last, f.ate = 0, row.Feast, now, now, 99
	f.want, f.pace = row.Reach[4] * (1 + row.PerHit * (math.min(f.hits, 4) - 4)), row.Pace[2]
	local own = if kit.isMe(info.target) then row.OwnSize else 1 -- whoever burns must still see the one who struck
	kit.burst(row, { "Bloom" }, heart + away * 1.8 + UP * 0.6, UP, Vector3.zero, 1, own)
	kit.burst(row, { "Molten" }, heart, UP, Vector3.zero, 2, 1.4)
	-- a few broad flames thrown out of them, no two alike, away from the blow and up
	local count = row.Thrown[q]
	local across = away:Cross(UP)
	local lean = info.blow:Dot(across)
	for i = 1, count do
		local a = lerp(-1.35, 1.35, (i - 0.5 + (math.random() - 0.5) * 0.9) / count) + lean * 0.5
		local way = unit(UP * math.cos(a) + across * math.sin(a) + away * 0.45, UP)
		local size = lerp(0.35, 1.45, ((i * 0.618) % 1) ^ 1.5)
		after(0.02 + 0.09 * math.random(), function()
			kit.burst(row, { "Thrown" }, heart + way * 1.4 + away * 1.2 - UP, way, Vector3.zero, 1, size * own)
		end)
	end
	-- it stands tall behind them for a moment
	for i, side in { 0, -1, 1, -1.9, 1.9 } do
		if i > row.Tower[q] then break end
		after(0.03 + 0.05 * math.abs(side), function()
			local at = foot + away * lerp(2, 1.2, math.abs(side) / 2) + across * (side * 1.9)
			flame(row, "Tower", help.onSlope(foot, f.normal, at.X, at.Z), lerp(1.1, 0.62, math.abs(side) / 1.9) * lerp(0.92, 1.08, math.random()) * own)
		end)
	end
	-- the edge: every place on it has its own height, a few high ones among low ones
	table.clear(f.edge)
	local most = row.Edge.Count[q]
	for i = 1, most do
		f.edge[i] = { a = 2 * math.pi * (i + (math.random() - 0.5) * 0.7) / most, next = now + 0.05 + 0.12 * math.random(), tall = lerp(0.6, 1.5, math.random() ^ 2.2) }
	end
	f.touch = help.touch("Burn", foot, { Size = f.want, Strength = 1, Seconds = 1.2, Id = f }) or f.touch
	shed(row, foot, f.normal, row.Pool.Size[4], 0.9)
	kit.shine(row, function(): Vector3? return if os.clock() - now < 0.15 then heart + UP * 2 + away * 2 else nil end, true)
	after(0.12, function() sprinkle(row, "Wave", foot, row.WaveRing[q], 2, 0.05, 1) end)
	after(0.3, function()
		for i = 1, row.Plume[q] do kit.burst(row, { "Smoke" }, foot + away * 2.2 + around(i * 2.4) + UP * lerp(2, 4, math.random()), UP, Vector3.zero, 1, 1.6) end
	end)
	-- the light comes back
	local dark, seen = s.dark, share(row, foot, info)
	kit.host.run({
		step = function(t: number): boolean
			local since = t - now
			s.dark = dark * math.max(0, 1 - since / 0.08)
			s.ease = seen * math.max(0, 1 - since / row.Screen.AfterFor) ^ 1.5
			grade()
			return since < row.Screen.AfterFor
		end,
		done = function()
			shades[s] = nil
			grade()
		end,
	})
end

-- Before that it draws in its breath: every flame bends into them, the ground goes dim, one coal is left in their chest.
local function inhale(row: any, info: HitInfo, root: BasePart, f: Fire)
	local P = row.Power
	local q = kit.host.level()
	local s = { dark = 0, hard = 0, ease = 0, look = row.Screen }
	shades[s] = s
	local seen = share(row, f.foot, info)
	local t0 = os.clock()
	local coal = kit.takeLink(kit.image("StrikeGlow"), P.Coal, if kit.isNight() then 1 else 0.7, 1.1, 1)
	local drawn, turn = 0, math.random() * 6
	local striker = if info.attacker then kit.rootOf(info.attacker) else nil
	local clear = unit(((if striker then root.Position - striker.Position else info.blow)) * FLAT, Vector3.xAxis)
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local u = math.clamp(t / P.Wait, 0, 1)
			f.breath, f.last = math.min(1, t / (P.Wait * 0.6)), now
			s.dark = seen * u * (2 - u)
			grade()
			local body = kit.rootOf(info.target)
			local heart = if body then body.Position + UP * 0.4 else f.foot + UP * 3
			while t < P.Hush and drawn < P.Drawn[q] * t / P.Hush do
				drawn += 1
				turn += 2.4
				-- off the burning ground and out of the air, in one bend to the heart
				-- from the sides and from behind them: nothing crosses the one who struck
				local out = around(turn)
				if clear:Dot(out) < 0.25 then out = unit(out - clear * (2 * clear:Dot(out)) + clear * 0.3, clear) end
				local from = f.foot + out * lerp(3.2, 6.5, math.random()) + UP * lerp(0.3, 4.5, math.random())
				local way = heart - from
				local far = way.Magnitude
				local speed = far / 0.2
				kit.burst(row, { if drawn % 3 == 0 then "Pulled" else "Drawn" }, from, unit(way + UP:Cross(way) * (if turn % 2 < 1 then 0.12 else -0.12), UP), Vector3.zero, 1, lerp(0.8, 1.2, math.random()) * speed / 25)
			end
			-- the coal: it swells, and just before it lets go it is small and white hot
			local size = if t < P.Hush then lerp(0.6, P.CoalSize, u) * (1 + 0.12 * math.sin(now * 38)) else P.CoalSize * lerp(0.8, 0.35, (t - P.Hush) / (P.Wait - P.Hush))
			local camera = workspace.CurrentCamera
			local x = if camera then camera.CFrame.RightVector else Vector3.xAxis
			if striker and camera then
				-- behind the back of the one who struck it would be lost: it shows past their shoulder
				local eye = camera.CFrame.Position
				local to = unit((heart - eye) * FLAT, x)
				local past = ((heart - striker.Position) * FLAT):Dot(x)
				if (striker.Position - eye):Dot(to) < (heart - eye):Dot(to) and math.abs(past) < P.Past then heart += x * (if past < 0 then -P.Past - past else P.Past - past) end
			end
			coal.a0.WorldCFrame, coal.a1.WorldCFrame = CFrame.fromMatrix(heart - x * size, x, UP), CFrame.fromMatrix(heart + x * size, x, UP)
			coal.beam.FaceCamera = true
			coal.beam.CurveSize0, coal.beam.CurveSize1 = 0, 0
			coal.beam.Width0, coal.beam.Width1 = size * 2, size * 2
			coal.beam.Color = ColorSequence.new(if t < P.Hush then P.Coal else P.CoalHot)
			coal.beam.Brightness = if t < P.Hush then 1.6 else 3
			coal.beam.Transparency = NumberSequence.new(0)
			coal.beam.Enabled = true
			if t < P.Wait then return true end
			feedOn(row, info, f, s)
			return false
		end,
		done = function() kit.giveAll({ coal }) end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeFire.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3)
		local before, now_ = StrikeHeavy.feed(s, at, base)
		if not before then return end
		local row = s.row
		local C = row.Shed
		-- small flames come loose from the cut and rise where it has been
		while now_ >= (s.nextLoose or C.First) do
			s.nextLoose = (s.nextLoose or C.First) + between(C.Apart)
			s.loose = (s.loose or 0) + 1
			if s.loose > C.Count[kit.host.level()] then return end
			local k = #s.tips
			local back = unit(s.tips[math.max(1, k - 1)] - at, UP)
			local p = at:Lerp(base, 0.12) + back * 0.6
			kit.burst(row, { "Loose" }, p, unit(back * 0.9 + UP * lerp(0.4, 1.2, math.random()), UP), Vector3.zero, 1, lerp(0.6, 1.25, math.random()))
			kit.burst(row, { "Fly" }, p, back, Vector3.zero, 1, 1)
		end
	end,
	-- the cut does not fade: it breaks up into flames that go their own way
	stop = function(s: any)
		local tips = s.tips
		if not tips or #tips < 4 then return end
		local row = s.row
		local count = row.Shed.Last[kit.host.level()]
		for i = 1, count do
			local k = math.clamp(math.floor(#tips * lerp(0.3, 1, i / count)), 2, #tips)
			after(0.05 * math.random() + 0.06 * (1 - i / count), function()
				kit.burst(row, { "Loose" }, tips[k]:Lerp(s.insides[k], 0.15 * math.random()), unit(UP + (tips[k - 1] - tips[k]) * 0.4, UP), Vector3.zero, 1, lerp(0.7, 1.3, math.random()))
			end)
		end
	end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local big = help.isBig(row, info)
		local f = fires[info.target]
		-- a new fire where the old one has fed, or where they have run away from it
		if f and (f.fed or f.breath > 0 or ((f.foot - foot) * FLAT).Magnitude > row.Rejoin) then
			f.heat = math.min(f.heat, 0.3)
			if f.breath > 0 then
				bite(row, nil, info, root, 2)
				return
			end
			f = nil :: any
		end
		if not f then
			if not kit.claim(row) then
				bite(row, nil, info, root, if big then 3 else 1)
				return
			end
			f = {
				target = info.target, from = info.attacker, foot = foot, normal = normal, way = unit(info.blow * FLAT, Vector3.xAxis), hits = 0, last = now, heat = row.Heat[1], owed = 1, ate = 0.7,
				wounds = {}, reach = 0.2, want = 0.2, pace = row.Pace[1], breath = 0, fed = nil, edge = {}, touch = nil, over = false, inner = 0,
			}
			fires[info.target] = f
			for i = 1, row.Edge.Count[kit.host.level()] do f.edge[i] = { a = i * 2.4, next = now + 0.1 * math.random(), tall = lerp(0.35, 0.8, math.random() ^ 2) } end
			burn(row, f)
		end
		f.hits += 1
		f.last, f.from = now, info.attacker
		local n = math.min(f.hits, 3)
		bite(row, f, info, root, n)
		f.heat = row.Heat[n]
		f.want = math.max(f.want, row.Reach[n])
		if big then
			inhale(row, info, root, f)
		else
			f.touch = help.touch("Burn", f.foot, { Size = f.want, Strength = 0.35 + 0.1 * n, Seconds = 0.6, Id = f }) or f.touch
		end
	end,
}

function StrikeFire.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeFire.stats(): { fires: number }
	local n = 0
	for _ in fires do n += 1 end
	return { fires = n }
end

function StrikeFire.stop()
	table.clear(fires)
end

return StrikeFire
