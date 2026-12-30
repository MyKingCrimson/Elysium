--!strict
-- Purpose: the ash strike as a heavy one (client): smothering. Every hit drives heavy billows of ash out behind them and leaves them greyer; the last one buries them under a mountain of it, without a sound, and the cut opens as the only clear air in it.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.ashHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody is blinded or slowed by it; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Mark = { target: Model, foot: Vector3, normal: Vector3, hits: number, last: number, size: number, want: number, grey: number, over: boolean, buried: boolean }
type Billow = { link: any, at: Vector3, size: number, late: number, roll: number, turn: number, frame: number, flip: number }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, around, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.between
local onGround, after, cutOf, limbOf = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.cutOf, StrikeHeavy.limbOf
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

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
-- A billow: one of the four in the picture, turned to the eye, rolling slowly
---------------------------------------------------------------------------
local function billow(row: any, at: Vector3, size: number, late: number): Billow
	local link = kit.takeLink(kit.image("AshBillow"), dull(row.Tint:Lerp(row.Grey.Color, math.random() * 0.25), row.Night), 0, 0.2 + 0.4 * math.random(), 1)
	link.beam.TextureLength = 0.25
	return { link = link, at = at, size = size, late = late, roll = (math.random() - 0.5) * 0.9, turn = (math.random() - 0.5) * 0.9, frame = math.random(0, 3), flip = if math.random() < 0.5 then -1 else 1 }
end

-- It rests on the ground (floor) and is never cut off by it.
local function show(b: Billow, at: Vector3, size: number, roll: number, alpha: number, floor: number)
	local beam = b.link.beam
	at = Vector3.new(at.X, math.max(at.Y, floor + size * 0.4), at.Z)
	if alpha >= 0.99 or size < 0.05 then
		beam.Enabled = false
		return
	end
	local camera = workspace.CurrentCamera
	local look = if camera then unit(at - camera.CFrame.Position, Vector3.zAxis) else Vector3.zAxis
	local side = unit(look:Cross(UP), Vector3.xAxis)
	local down = side * math.sin(roll) - side:Cross(look).Unit * math.cos(roll)
	b.link.a0.WorldCFrame, b.link.a1.WorldCFrame = CFrame.fromMatrix(at - down * (size / 2), down, side), CFrame.fromMatrix(at + down * (size / 2), down, side)
	beam.FaceCamera = true
	beam.CurveSize0, beam.CurveSize1 = 0, 0
	beam.Width0, beam.Width1 = size * b.flip, size * b.flip
	beam:SetTextureOffset(b.frame * 0.25)
	beam.Transparency = NumberSequence.new(alpha)
	beam.Enabled = true
end

-- A light hit: ash bursts out of their back, slows at once, hangs heavy and comes down.
local function cough(row: any, at: Vector3, away: Vector3, n: number, floor: number)
	local P = row.Puff
	local side = UP:Cross(away)
	local all: { { b: Billow, to: Vector3 } } = {}
	local links = {}
	for i = 1, P.Count[kit.host.level()] do
		local f = i / P.Count[kit.host.level()]
		local b = billow(row, at, P.Size[n] * lerp(1.15, 0.7, f) * between({ 0.85, 1.15 }), 0.025 * i)
		table.insert(all, { b = b, to = away * lerp(P.Out[1], P.Out[2] * (0.8 + 0.15 * n), f) + side * (between({ -1, 1 }) * 1.1) + UP * between({ -0.3, 1.3 }) })
		table.insert(links, b.link)
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			for _, p in all do
				local u = math.max(0, t - p.b.late) / P.Life
				local out = 1 - math.exp(-7 * u)
				local falls = 1.6 * u * u
				show(p.b, at + p.to * out - UP * falls, p.b.size * (0.25 + 0.75 * out) * (1 + 0.15 * u), p.b.roll + p.b.turn * u, if u >= 1 or u <= 0 then 1 else smooth((u - 0.5) / 0.5), floor)
			end
			return t < P.Life + 0.25
		end,
		done = function() kit.giveAll(links) end,
	})
end

---------------------------------------------------------------------------
-- The mountain
---------------------------------------------------------------------------
local function bury(row: any, m: Mark, info: HitInfo, root: BasePart, away: Vector3, along: Vector3, much: number)
	local M = row.Mountain
	local count = M.Count[kit.host.level()]
	local side = UP:Cross(away)
	local all: { Billow }, links = {}, {}
	for i = 1, count do
		-- from the foot up: wide below, one or two at the top
		local f = (i - 0.5) / count
		local h = f ^ 1.35
		local wide = M.Wide * (1 - h) ^ 0.75
		local a = i * 2.39996
		local r = wide * math.sqrt(0.25 + 0.75 * math.random())
		local at = m.foot + away * (M.Behind + math.cos(a) * r * 0.75) + side * (math.sin(a) * r) + UP * (0.9 + M.High * h)
		local b = billow(row, at, lerp(M.Size[2], M.Size[1], h) * between({ 0.85, 1.1 }), M.Grows * 0.55 * h + 0.04 * math.random())
		table.insert(all, b)
		table.insert(links, b.link)
	end
	-- your cut: a slot from edge to edge, straight through them
	local camera = workspace.CurrentCamera
	local look = if camera then unit(root.Position - camera.CFrame.Position, away) else away
	-- always a slope as this player sees it: upright it would hide behind the one who cuts, level it would hide in the grass
	local right = unit(look:Cross(UP), side)
	local above = right:Cross(look).Unit
	local rise = if along:Dot(right) * along:Dot(above) < 0 then -M.Slope else M.Slope
	local line = right * math.cos(rise) + above * math.sin(rise)
	local across = look:Cross(line).Unit
	local cut = kit.takeLink(kit.image("StrikeGlow"), dull(row.Line.Tint, row.Night * 0.5), 0.2, 2, 1)
	table.insert(links, cut)
	local middle = root.Position + UP * 0.4
	local lasts = M.Holds + M.Clear + M.Falls
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	local opened = false
	local flake = 0
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= math.max(lasts, row.Fall.For + 0.1) then return false end
			local open = 1 - (1 - math.clamp((t - M.Holds) / M.Parts, 0, 1)) ^ 3
			local slump = math.clamp((t - M.Holds - M.Clear) / M.Falls, 0, 1)
			for _, p in all do
				local k = math.max(0, t - p.late)
				local grown = 1 - math.exp(-k * 4 / M.Grows)
				local from = m.foot + away * M.Behind * 0.5 + UP * 0.6
				local at = from:Lerp(p.at, 0.35 + 0.65 * grown)
				local size = p.size * grown * (1 + 0.12 * k)
				-- pushed apart: whatever reaches into the slot moves out of it
				local d = (at - middle):Dot(across)
				local s = if d < 0 then -1 else 1
				local need = M.Gap * 0.5 + size * 0.36
				if math.abs(d) < need then at += across * (s * (need - math.abs(d)) * open * (1 - 0.35 * slump)) end
				at -= UP * ((at.Y - m.foot.Y) * 0.75 * slump ^ 1.6)
				show(p, at + across * (s * 0.8 * slump), size * (1 + 0.25 * slump), p.roll + p.turn * 0.6 * k, if k <= 0 then 1 else smooth((slump - 0.35) / 0.65), m.foot.Y)
			end
			if t >= M.Holds and not opened then
				opened = true
				m.want = row.Ground.Size[4]
				help.touch("Press", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
			end
			-- the line itself, there for a moment, before the ash gives way to it
			local u = (t - M.Holds + 0.03) / row.Line.Life
			if u > 0 and u < 1 then
				local far = line * (M.Wide * 1.7 * (0.5 + 0.5 * math.min(1, u * 3)))
				cut.a0.WorldCFrame, cut.a1.WorldCFrame = CFrame.fromMatrix(middle - far, line, across), CFrame.fromMatrix(middle + far, line, across)
				cut.beam.FaceCamera = true
				cut.beam.CurveSize0, cut.beam.CurveSize1 = 0, 0
				cut.beam.Width0, cut.beam.Width1 = row.Line.Wide * (1 - u), row.Line.Wide * (1 - u)
				cut.beam.Transparency = NumberSequence.new(0)
				cut.beam.Enabled = true
			else
				cut.beam.Enabled = false
			end
			if t < row.Fall.For and now > flake then
				flake = now + row.Fall.Every[kit.host.level()]
				kit.burst(row, { "Flake" }, m.foot + around(math.random() * 6.3) * (6 * math.sqrt(math.random())) + UP * between({ 4, 9 }), -UP, Vector3.zero, 1, 1)
			end
			if b then
				b.dark = much * smooth(t / 0.25) * (1 - smooth((t - M.Holds - M.Clear) / M.Falls))
				grade()
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if b then
				shades[m] = nil
				grade()
			end
		end,
	})
end

---------------------------------------------------------------------------
-- One who is being smothered: the ash on the ground and on them
---------------------------------------------------------------------------
local function settle(row: any, m: Mark)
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
	local shown = 0
	light.FillColor = dull(A.Color, row.Night)
	light.FillTransparency = 1
	light.Adornee = m.target
	light.Parent = kit.host.folder()
	local puff = 0
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local t = now - m.last
			m.size += (m.want - m.size) * math.min(1, dt * G.Pace)
			local goal = m.grey * (1 - smooth((t - row.Lasts) / A.Leaves))
			shown += (goal - shown) * math.min(1, dt * 12)
			light.FillTransparency = 1 - shown
			-- it runs off them while it leaves
			if shown > 0.1 and now > puff then
				puff = now + 0.16
				local limb = limbOf(row, m.target)
				if limb then kit.burst(row, { "Shed" }, limb.Position, -UP, Vector3.zero, 1, 1) end
			end
			return t < G.Stays + G.Sinks and m.target.Parent ~= nil
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency = 1
			table.insert(lights, light)
			m.over = true
			if marks[m.target] == m then marks[m.target] = nil end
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
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and (m.over or m.buried or ((root.Position - m.foot) * FLAT).Magnitude > row.Rejoin) then
			-- two of them on one body would fight over its colour
			m.grey = 0
			m = nil :: any
		end
		if not m then
			if not kit.claim(row) then return end
			local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
			local under, normal = help.groundUnder(root.Position, ignore)
			local made: Mark = { target = info.target, foot = under, normal = normal or UP, hits = 0, last = now, size = 0.3, want = 0.3, grey = 0, over = false, buried = false }
			m = made
			marks[info.target] = made
			settle(row, made)
		end
		m.hits += 1
		m.last = now
		local n = math.min(3, m.hits)
		local _, along = cutOf(info)
		if big then
			m.buried = true
			m.grey = row.Grey.Weight[4]
			m.want = row.Ground.Size[3]
			bury(row, m, info, root, away, along, share(row, root.Position, info))
		else
			m.grey = row.Grey.Weight[n]
			m.want = row.Ground.Size[n]
			cough(row, root.Position + UP * 0.5 + away * 0.6, away, n, m.foot.Y)
			after(0.12, function() kit.burst(row, { "Flake" }, root.Position + UP * 4 + away * 2, -UP, Vector3.zero, 2, 1) end)
		end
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
