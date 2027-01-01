--!strict
-- Purpose: the ash strike as a heavy one (client): it takes the colour out of you. Every hit draws strands of the victim's own colours out of their back; they go grey on the way and fall as flakes. The body, the grass round it and the picture of the two who fight lose colour hit by hit, the head hangs lower. The last one takes what is left.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.ashHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is slowed by it and no part of a body is recoloured (a Highlight lies over it); when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }
type Mark = { target: Model, foot: Vector3, normal: Vector3, away: Vector3, hits: number, last: number, size: number, want: number, grey: number, sad: number, share: number, colours: { Color3 }, over: boolean, drained: boolean, calm: () -> number, seen: (p: Vector3) -> number, sink: (p: Vector3) -> Vector3 }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, around, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.between
local onGround = StrikeHeavy.onGround
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

-- Only the one who is struck sees the world lose its colour, never the one who strikes (owner, Dec 30).
local function ownBody(body: Model): boolean
	local me = game:GetService("Players").LocalPlayer
	return me ~= nil and me.Character == body
end

local StrikeAsh = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local lights: { Highlight } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

---------------------------------------------------------------------------
-- A strand: colour that leaves a limb. It stays tied to it while it runs out, dies from its far end back, then breaks up into flakes.
---------------------------------------------------------------------------
-- The colours somebody is wearing: every part of them that has one, made as strong as colour in the air has to be. The row's own are always among them, or a body in warm colours would seem to burn.
local function coloursOf(row: any, body: Model): { Color3 }
	local T = row.Strand
	local found: { Color3 } = {}
	for _, part in body:GetDescendants() do
		if #found >= T.Most then break end
		if not part:IsA("BasePart") or part.Transparency == 1 then continue end
		local h, s, v = part.Color:ToHSV()
		if s < T.Least or v < 0.1 then continue end
		local red = h < 0.045 or h > 0.92 -- rose, never red: it must not look like blood
		local own = Color3.fromHSV(h, math.min(if red then T.Rose else 1, s * T.Rich[1]), math.clamp(v * T.Rich[2], if red then 0.9 else T.Rich[3], 1))
		local new = true
		for _, c in found do
			if math.abs(c.R - own.R) + math.abs(c.G - own.G) + math.abs(c.B - own.B) < 0.12 then new = false end
		end
		if new then table.insert(found, own) end
	end
	for i, c in row.Colours do table.insert(found, math.min(#found + 1, 2 * i), c) end
	return found
end

local function strand(row: any, limb: BasePart, colour: Color3, way: Vector3, long: number, wide: number, late: number, holds: number, m: Mark)
	local T = row.Strand
	local seen = m.seen
	local own = dull(colour, row.Night)
	local dead = dull(row.Dead, row.Night)
	local q = kit.host.level()
	local links = {}
	for i = 1, T.Parts[q] do links[i] = kit.takeLink(kit.image("AshInk"), own, 0, 0.5, T.Segments[q]) end
	local side = unit(way:Cross(UP), Vector3.xAxis) * (if math.random() < 0.5 then -1 else 1)
	local swing, seed = between(T.Swing), math.random() * 6
	local t0 = os.clock() + late
	local lives = T.Grows + holds + T.Dies
	local anchor = limb.Position
	local shed = 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t < 0 then return true end
			if t >= lives then return false end
			if limb:IsDescendantOf(workspace) and t < T.Grows + holds then anchor = limb.Position end
			local grown = 1 - (1 - math.min(1, t / T.Grows)) ^ 2.5
			local gone = math.clamp((t - T.Grows - holds) / T.Dies, 0, 1)
			local head, foot = grown * long * (1 + 0.15 * gone), long * 0.9 * gone ^ 1.6
			local function at(d: number): Vector3
				local u = d / long
				return m.sink(anchor + way * d + UP * (T.Rise * u * u - 1.4 * gone * gone * u) + side * (swing * math.sin(u * 4.2 + seed + t * 1.3) * u) + UP * (0.35 * math.sin(u * 5 + seed * 2 - t * 1.7) * u))
			end
			-- grey comes back along it towards the body
			local front = 1.35 - 1.75 * smooth((t / (T.Grows + holds) - 0.45) / 0.75)
			local n = #links
			for i, link in links do
				local d0, d1 = lerp(foot, head, i / n), lerp(foot, head, (i - 1) / n) -- the picture's foot is at the body: a beam runs from its far end in
				local p0, p1 = at(d0), at(d1)
				local e = 0.05
				local k = (d0 - d1) / 3
				local x0, x1 = (at(d0 - e) - at(d0 + e)) / (2 * e) * k, (at(d1 - e) - at(d1 + e)) / (2 * e) * k
				local u0, u1 = unit(x0, -way), unit(x1, -way)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(p0, u0, StrikeHeavy.aside(u0)), CFrame.fromMatrix(p1, u1, StrikeHeavy.aside(u1))
				link.beam.CurveSize0, link.beam.CurveSize1 = x0.Magnitude, x1.Magnitude
				link.beam.FaceCamera = true
				local function w(d: number): number return wide * (0.35 + 0.65 * math.sin(math.pi * math.clamp(0.1 + 0.75 * d / long, 0, 1))) * (1 - 0.3 * gone) end
				link.beam.Width0, link.beam.Width1 = w(d0), w(d1)
				link.beam.TextureLength = 1 / n
				link.beam:SetTextureOffset((n - i) / n)
				local function tint(d: number): Color3 return own:Lerp(dead, smooth((d / long - front) / 0.45 + 0.5)) end
				link.beam.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, tint(d0)), ColorSequenceKeypoint.new(0.5, tint((d0 + d1) / 2)), ColorSequenceKeypoint.new(1, tint(d1)) })
				link.beam.Transparency = NumberSequence.new(1 - (1 - gone ^ 1.5) * seen(p0), 1 - (1 - gone ^ 1.5) * seen(p1))
				link.beam.Enabled = true
			end
			if t > T.Grows * 0.6 and now > shed then
				shed = now + T.Sheds[q]
				local from = at(lerp(foot, head, 1 - 0.6 * math.random() * (0.4 + gone)))
				if seen(from) > 0.5 then kit.burst(row, { "Flake" }, from, way, Vector3.zero, 1, 1) end
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

local function drain(row: any, body: Model, colours: { Color3 }, away: Vector3, count: number, long: { number }, wide: number, holds: number, up: number, m: Mark)
	local side = UP:Cross(away)
	local first = math.random(#row.Limbs)
	for i = 1, count do
		local limb = body:FindFirstChild(row.Limbs[(first + i) % #row.Limbs + 1])
		if not limb or not limb:IsA("BasePart") then continue end
		local f = if count > 1 then 2 * (i - 1) / (count - 1) - 1 else 0
		strand(row, limb, colours[(first + i) % #colours + 1], unit(away + side * (f * 0.75) + UP * (up + 0.3 * math.random()), away), between(long), wide * between({ 0.8, 1.2 }), 0.02 * (i - 1), holds, m)
	end
end

---------------------------------------------------------------------------
-- One who is being drained: their colour, their back, the grass and the picture, in one loop
---------------------------------------------------------------------------
local function wither(row: any, m: Mark)
	local G, A = row.Ground, row.Grey
	onGround("AshGround", dull(Color3.new(1, 1, 1), row.Night), 0, 1, 0.05, m.foot, m.normal, function(_: number): number?
		return if m.over then nil else math.max(0.05, m.size)
	end, function(_: number): number
		return lerp(G.Alpha, 1, smooth((os.clock() - m.last - G.Stays) / G.Sinks))
	end)
	local light = table.remove(lights)
	if not light then
		light = Instance.new("Highlight")
		light.Name = "StrikeAsh"
		light.OutlineTransparency = 1
		light.DepthMode = Enum.HighlightDepthMode.Occluded
	end
	light.FillColor = dull(A.Color, row.Night)
	light.FillTransparency = 1
	light.Adornee = m.target
	light.Parent = kit.host.folder()
	local shade = if m.share > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if shade then shades[m] = shade end
	local shown, slumped, flake, seep = 0, 0, 0, os.clock() + row.Seep.Every[1]
	-- the light round them goes with it
	local S = row.Shadow
	onGround("StrikeGlow", Color3.new(), 0, 1, 0.08, m.foot, m.normal, function(_: number): number?
		return if m.over then nil else S.Size
	end, function(_: number): number return 1 - S.Dark * shown / A.Weight[4] end)
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local t = now - m.last
			m.size += (m.want - m.size) * math.min(1, dt * G.Pace)
			local back = 1 - smooth((t - row.Lasts) / A.Leaves) -- it all comes back
			local calm = m.calm()
			shown += (m.grey * back * lerp(1, A.Rests, calm) - shown) * math.min(1, dt * lerp(A.Pace, A.Eases, calm)) -- a little of their colour fights its way back, so that the one behind them stands out
			light.FillTransparency = 1 - shown
			slumped += (m.sad * (1 - smooth((t - row.SadFor) / 0.4)) - slumped) * math.min(1, dt * row.SadPace)
			for key, angles in row.Sad do StrikeHeavy.pull(m.target, key, angles, slumped) end
			if shade then
				-- the picture follows late: first their colour is seen leaving, then it is missed
				local goal = if t < A.Late then shade.dark else m.share * shown / A.Weight[4]
				shade.dark += (goal - shade.dark) * math.min(1, dt * 7)
				grade()
			end
			-- between the hits it goes on leaving them, a wisp at a time, more of it the more hits there were
			local W = row.Seep
			if t < (if m.drained then W.For else row.Reads.Calm) and now > seep then
				local n = if m.drained then 4 else math.min(3, m.hits)
				seep = now + W.Every[n] * between({ 0.8, 1.2 }) / math.max(0.3, W.Share[kit.host.level()])
				drain(row, m.target, m.colours, m.away, 1, W.Long, W.Wide * between({ 0.7, 1.1 }), W.Holds, W.Up, m)
			end
			-- after the last blow it comes down like the first snow of a bad winter
			if m.drained and t < row.Fall.For and now > flake then
				flake = now + row.Fall.Every[kit.host.level()]
				kit.burst(row, { "Snow" }, m.foot + around(math.random() * 6.3) * (6 * math.sqrt(math.random())) + UP * between({ 4, 8 }), -UP, Vector3.zero, 1, 1)
			end
			return t < math.max(G.Stays + G.Sinks, row.Lasts + A.Leaves) and m.target.Parent ~= nil
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency = 1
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
StrikeAsh.element = {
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
		if m and (m.over or m.drained or ((root.Position - m.foot) * FLAT).Magnitude > row.Rejoin) then
			-- two of them on one body would fight over its colour
			m.grey, m.sad, m.share = 0, 0, 0
			m = nil :: any
		end
		if not m then
			if not kit.claim(row) then return end
			local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
			local under, normal = help.groundUnder(root.Position, ignore)
			local made: Mark = { target = info.target, foot = under, normal = normal or UP, away = away, hits = 0, last = now, size = 0.3, want = 0.3, grey = 0, sad = 0, share = if ownBody(info.target) then share(row, root.Position, info) else 0, colours = coloursOf(row, info.target), over = false, drained = false, calm = function(): number return 0 end, seen = function(): number return 1 end, sink = function(p: Vector3): Vector3 return p end }
			local reads = StrikeHeavy.reads(row.Reads, info.attacker)
			local function resting(): number
				return if made.drained then 0 else smooth((os.clock() - made.last - row.Reads.Calm) / row.Rests.Takes)
			end
			made.calm = resting
			made.seen = function(p: Vector3): number -- between two hits nothing of it stands before the one who strikes
				local calm = resting()
				return if calm > 0 then lerp(1, reads(p) * row.Rests.Left, calm) else 1
			end
			made.sink = function(p: Vector3): Vector3 -- and what there is has come down to the ground round them
				local calm = resting()
				return if calm > 0 then p - UP * math.max(0, (p.Y - under.Y - row.Rests.High) * calm * 0.9) else p
			end
			m = made
			marks[info.target] = made
			wither(row, made)
		end
		m.hits += 1
		m.last, m.away = now, away
		local n = if big then 4 else math.min(3, m.hits)
		m.drained = big
		local K = row.Crit
		if info.critical then m.colours = if kit.isNight() then K.Night else K.Day end
		m.grey, m.sad, m.want = row.Grey.Weight[n], row.SadBy[n], row.Ground.Size[n]
		local D = row.Drain
		drain(row, info.target, m.colours, away, D.Count[n][q] + (if info.critical then K.More[q] else 0), D.Long[n], D.Wide[n] * (if info.critical then K.Wide else 1), D.Holds[n], row.Drain.Up, m)
		-- small and clear: here it struck. What comes off them is dark from the first blow on, torn along the cut
		local _, along = StrikeHeavy.cutOf(info)
		kit.burst(row, { "Tick" }, info.position, unit(away + UP * 0.2, UP), Vector3.zero, 1, 1)
		kit.burst(row, { "Torn" }, info.position + away * 0.6, unit(along + away * 0.9 + UP * 0.25, away), Vector3.zero, 0.8 + 0.2 * n, 1)
		if info.critical then
			for _, k in K.Burst do kit.burst(row, { "Shower", "ShowerPale" }, info.position + away * 0.7 * k, unit(away + UP * 0.45 * k, away), Vector3.zero, k, 1) end
		end
		if big then help.touch("Press", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) end
	end,
}

function StrikeAsh.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeAsh.stats(): { marks: number }
	local n = 0
	for _ in marks do n += 1 end
	return { marks = n }
end

function StrikeAsh.stop()
	table.clear(marks)
	for _, light in lights do light:Destroy() end
	table.clear(lights)
end

return StrikeAsh
