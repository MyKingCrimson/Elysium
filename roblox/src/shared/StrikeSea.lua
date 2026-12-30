--!strict
-- Purpose: the sea strike as a heavy one (client): the weight of the deep. Dark water lies tight round the blade and goes with it as one mass; where it strikes, the deep shuts round them for a moment and crushes inwards; every drop goes back into the blade. Nothing is spilled on land.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.seaHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is held by the water, the body is pressed on this client only; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Mark = { target: Model, root: BasePart, away: Vector3, hits: number, last: number, busy: number, over: boolean }
type Sleeve = { body: Model, hits: number, swing: any, ended: number?, swell: number }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, aside = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside
local after, waver = StrikeHeavy.after, StrikeHeavy.waver
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeSea = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local sleeves: { [Model]: Sleeve } = setmetatable({}, { __mode = "k" }) :: any

-- Water is paint, not light: it goes dark with the night.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------
-- The water on the blade: held tight, rigid with the steel, heavier with every hit
---------------------------------------------------------------------------
local function bladeOf(body: Model): (Attachment?, Attachment?)
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if base and tip and base:IsA("Attachment") and tip:IsA("Attachment") then return base, tip end
	return nil, nil
end

local function hold(s: any)
	local row = s.row
	local V = row.Sleeve
	local body: Model = s.body
	local before = sleeves[body]
	if before then
		before.swing, before.ended = s, nil
		return
	end
	local base, tip = bladeOf(body)
	if not base or not tip or not kit.claim(V) then return end
	local own: Sleeve = { body = body, hits = 0, swing = s, ended = nil, swell = 0 }
	sleeves[body] = own
	local link = kit.takeLink(kit.image("SeaWhip"), dull(V.Tint, V.Night), V.Emission, 0.35, 6)
	local t0, thick, last = os.clock(), 0, os.clock()
	kit.host.run({
		step = function(now: number): boolean
			if not tip:IsDescendantOf(workspace) then return false end
			if own.swing.done and not own.ended then own.ended = now end
			local lost = if own.ended then math.clamp((now - own.ended - V.Stays) / V.Ebbs, 0, 1) else 0
			if lost >= 1 then return false end
			local dt = math.min(now - last, 0.05)
			last = now
			own.swell = math.max(0, own.swell - dt / V.Settles)
			thick += (V.Wide[math.min(#V.Wide, own.hits + 1)] - thick) * (1 - math.exp(-dt * V.Grows))
			local head = tip.WorldPosition
			local hilt = base.WorldPosition:Lerp(head, -0.6) -- the trail's inner point sits half way up the blade
			local x = unit(head - hilt, UP)
			local from, to = hilt + (head - hilt) * lost ^ 1.5, head + x * V.Over
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(from, x, aside(x)), CFrame.fromMatrix(to, x, aside(x))
			link.beam.FaceCamera = true
			local wide = thick * (1 + V.Swell * own.swell) * (1 - 0.7 * lost)
			link.beam.Width0, link.beam.Width1 = wide * 0.8, wide
			link.beam.TextureLength = (to - from).Magnitude / V.Picture
			link.beam:SetTextureOffset((-V.Runs * (now - t0) / V.Picture) % 1)
			link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.17, V.Alpha), NumberSequenceKeypoint.new(0.84, V.Alpha), NumberSequenceKeypoint.new(1, 1) })
			link.beam.Enabled = true
			return true
		end,
		done = function()
			kit.giveAll({ link })
			if sleeves[body] == own then sleeves[body] = nil end
			kit.release(V)
		end,
	})
end

-- What has pressed them runs back into the blade, from the body to the steel and gone.
local function home(row: any, root: BasePart, sleeve: Sleeve?, count: number, wide: number)
	local H = row.Home
	local body = if sleeve then sleeve.body else nil
	if not body then return end
	local base, tip = bladeOf(body)
	if not base or not tip then return end
	for i = 1, count do
		local link = kit.takeLink(kit.image("SeaWhip"), dull(row.Sleeve.Tint, row.Sleeve.Night), row.Sleeve.Emission, 0.5, 10)
		local t0 = os.clock() + H.Apart * (i - 1)
		local a = 2 * math.pi * (i - 0.5) / count
		kit.host.run({
			step = function(now: number): boolean
				local t = now - t0
				if t < 0 then return true end
				local u = t / H.Seconds
				if u >= 1 or not tip:IsDescendantOf(workspace) then return false end
				local goal = base.WorldPosition:Lerp(tip.WorldPosition, 0.25 + 0.6 * i / count)
				local axis = unit(goal - root.Position, UP)
				local n = aside(axis)
				local bow = (n * math.cos(a) + axis:Cross(n) * math.sin(a)) * H.Bow
				local start = root.Position + bow * 0.5
				local function at(k: number): Vector3 return start:Lerp(goal, k) + bow * (4 * k * (1 - k) * 0.6) end
				local head, tail = 1 - (1 - math.min(1, u / 0.55)) ^ 2, smooth((u - 0.3) / 0.7)
				local p, q = at(tail), at(math.max(head, tail + 0.02))
				local x0, x1 = unit(at(tail + 0.05) - at(tail - 0.05), axis), unit(at(head + 0.05) - at(head - 0.05), axis)
				local long = (q - p).Magnitude
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p, x0, aside(x0)), CFrame.fromMatrix(q, x1, aside(x1))
				link.beam.CurveSize0, link.beam.CurveSize1 = long / 3, long / 3
				link.beam.FaceCamera = true
				link.beam.Width0, link.beam.Width1 = wide * (1 - 0.6 * u), wide * 0.6
				link.beam.TextureLength = math.max(long / row.Sleeve.Picture, 0.01)
				link.beam:SetTextureOffset((-t * 60 / row.Sleeve.Picture) % 1)
				link.beam.Transparency = NumberSequence.new(0)
				link.beam.Enabled = true
				return true
			end,
			done = function()
				kit.giveAll({ link })
				if sleeve then sleeve.swell = 1 end
			end,
		})
	end
end

---------------------------------------------------------------------------
-- The deep: a ball of it shuts round them, inwards, and crushes
---------------------------------------------------------------------------
local function crush(row: any, m: Mark, n: number, sleeve: Sleeve?, much: number)
	local D = row.Deep
	local q = kit.host.level()
	local from, to, shuts, holds = D.From[n], D.To[n], D.Shuts[n], D.Holds[n]
	local links = {}
	for i, spec in D.Layers do
		if q >= spec.Level then links[i] = kit.takeLink(kit.image(spec.Picture), dull(D.Tint, D.Night), 0, spec.Z, 1) end
	end
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	local t0 = os.clock()
	local shut = false
	m.busy = t0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local out = (t - shuts - holds) / D.Ends
			if out >= 1 or not m.root:IsDescendantOf(workspace) then return false end
			-- it comes in from all sides at once, stops dead on them, gives a hand's breadth and presses on
			local k = math.clamp(t / shuts, 0, 1)
			local size = lerp(from, to, k ^ 3)
			if k >= 1 then
				local p = (t - shuts) / holds
				size = to * (1 + D.Gives * math.sin(math.min(1, p * 2.5) * math.pi) * math.max(0, 1 - p) - D.Presses * math.clamp(p, 0, 1) ^ 2)
			end
			size *= 1 - smooth(out) ^ 1.3
			local camera = workspace.CurrentCamera
			if camera then
				-- it rises behind them, clear of the one who strikes, and shuts on them; its skin gives a little, never round as glass
				local middle = m.root.Position + m.away * (D.Behind * from * (1 - k ^ 2))
				local bend = 0.035 * math.sin(now * 23) * (1 - 0.5 * k)
				local up, right = camera.CFrame.UpVector, camera.CFrame.RightVector
				for i, link in links do
					local spec = D.Layers[i]
					-- it is wound tighter as it shuts
					local a = spec.Turns * (1 - (1 - k) ^ 2) + spec.Turns * 0.5 * math.max(0, t - shuts)
					local v = up * math.cos(a) + right * math.sin(a)
					local w = right * math.cos(a) - up * math.sin(a)
					link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(middle + v * size * (1 - bend), -v, w), CFrame.fromMatrix(middle - v * size * (1 - bend), -v, w)
					link.beam.FaceCamera = true
					link.beam.Width0, link.beam.Width1 = size * 2 * (1 + bend), size * 2 * (1 + bend)
					link.beam.Transparency = NumberSequence.new(lerp(spec.Alpha[1], spec.Alpha[2], k))
					link.beam.Enabled = true
				end
			end
			if k >= 1 and not shut then
				shut = true
				kit.burst(row, { "Bead" }, m.root.Position, m.away, Vector3.zero, 0.5 + 0.3 * n, 1)
				waver(row, function(): Vector3? return m.root.Position + m.away * 14 * (os.clock() - t0) end, to * 2.4, 0.3)
			end
			-- the body is pressed together: arms in, head down, knees give
			local weight = D.Press[n] * k * (1 - smooth(out))
			if m.busy == t0 then
				for key, angles in row.Pressed do StrikeHeavy.pull(m.target, key, angles, weight) end
				StrikeHeavy.buckle(m.target, D.Sinks[n] * k * (1 - smooth(out)))
			end
			if b then
				b.dark = much * k * (1 - smooth(out))
				grade()
			end
			return true
		end,
		done = function()
			local all = {}
			for _, link in links do table.insert(all, link) end
			kit.giveAll(all)
			if b then
				shades[m] = nil
				grade()
			end
			if m.busy == t0 then StrikeHeavy.letGo(m.target) end
		end,
	})
	after(shuts + holds, function()
		if m.root:IsDescendantOf(workspace) then home(row, m.root, sleeve, row.Home.Count[n][q], row.Home.Wide[n]) end
	end)
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeSea.element = {
	start = function(s: any)
		local mine = sleeves[s.body]
		s.wide = 1 + s.row.Sleeve.Swells * math.min(3, if mine then mine.hits else 0) -- the more hits, the more of the sea goes with the blade
		StrikeHeavy.band(s)
		hold(s)
	end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if not m or m.over then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, away = away, hits = 0, last = now, busy = 0, over = false }
			m = made
			marks[info.target] = made
			after(row.Lasts, function()
				local function free()
					if os.clock() - made.last < row.Lasts then
						after(row.Lasts - (os.clock() - made.last), free)
						return
					end
					made.over = true
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end
				free()
			end)
		end
		m.hits += 1
		m.last, m.away = now, away
		local n = if big then 4 else math.min(3, m.hits)
		local sleeve = if info.attacker then sleeves[info.attacker] else nil
		if sleeve then sleeve.hits = math.min(3, m.hits) end
		crush(row, m, n, sleeve, if big then share(row, root.Position, info) else 0)
		if big then m.hits = 0 end
		local foot = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		after(row.Deep.Shuts[n], function() help.touch("Press", foot, { Size = row.Send.Size * n / 4, Strength = if big then row.Send.Strength else 0.25 + 0.1 * n, Seconds = row.Send.Seconds }) end)
	end,
}

function StrikeSea.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeSea.stats(): { waters: number }
	local n = 0
	for _ in marks do n += 1 end
	return { waters = n }
end

function StrikeSea.stop()
	table.clear(marks)
	table.clear(sleeves)
end

return StrikeSea
