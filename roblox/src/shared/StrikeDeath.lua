--!strict
-- Purpose: the death strike as a heavy one (client): a door. Every hit opens it a bit further behind the one who is hit; the last blow knocks their shade out of them, the door takes it and shuts.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.deathHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: nobody dies of it; when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Gate = {
	target: Model, foot: Vector3, across: Vector3, out: Vector3, hits: number, last: number,
	open: number, want: number, pace: number, up: number, taken: number?, slam: number?, over: boolean, jolt: number, touch: any,
}

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit = StrikeHeavy.lerp, StrikeHeavy.unit
local onGround, after, cutOf = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.cutOf
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeDeath = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local gates: { [Model]: Gate } = setmetatable({}, { __mode = "k" }) :: any

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

-- A picture standing upright: its top edge `high` studs over `foot`, `wide` studs along `across`.
local function stand(link: any, foot: Vector3, across: Vector3, wide: number, high: number)
	local n = across:Cross(UP)
	-- a beam's width runs along the second axis of its ends
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(foot + UP * high, -UP, across, n), CFrame.fromMatrix(foot, -UP, across, n)
	link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
	link.beam.Width0, link.beam.Width1 = wide, wide
	link.beam.FaceCamera = false
	link.beam.Transparency = NumberSequence.new(0)
	link.beam.Enabled = true
end

---------------------------------------------------------------------------
-- The door
---------------------------------------------------------------------------
local function raise(row: any, g: Gate)
	local D = row.Door
	local q = kit.host.level()
	local tint = dull(WHITE, D.Night)
	local arch = kit.takeLink(kit.image("DeathDoor"), tint, 0, 0, 1)
	local left, right = kit.takeLink(kit.image("DeathLeaf"), tint, 0, 0.12, 1), kit.takeLink(kit.image("DeathLeaf"), tint, 0, 0.12, 1)
	local mists = {}
	for i = 1, D.Mists[q] do mists[i] = kit.takeLink(kit.image("DeathMist"), dull(D.MistTint, D.Night * 0.5), if kit.isNight() then 0.5 else 0.15, 0.04 + 0.03 * i, 1) end
	local all = { arch, left, right }
	for _, link in mists do table.insert(all, link) end
	local before = os.clock()
	local born = before
	kit.host.run({
		step = function(now: number): boolean
			local dt = math.min(0.05, now - before)
			before = now
			-- it comes out of the ground and goes back into it
			local gone = if g.slam then now - g.slam - D.Rests elseif now - g.last > row.Lasts then now - g.last - row.Lasts else -1
			if gone > 0 and not g.slam and g.want > 0 then g.want, g.pace = 0, D.Slams end
			g.up = smooth((now - born) / D.Rises) * (1 - smooth(gone / D.Sinks) ^ 1.4)
			if gone > D.Sinks then return false end
			g.open += (g.want - g.open) * math.min(1, dt * g.pace)
			g.jolt *= math.exp(-9 * dt)
			local shake = g.across * (0.12 * g.jolt * math.sin(now * 80))
			local foot = g.foot + shake - UP * (D.High * (1 - g.up) + 0.15)
			stand(arch, foot, g.across, D.Wide, D.High)
			-- two leaves on their hinges; they open towards the one who is to go through
			for i, link in { left, right } do
				local s = if i == 1 then -1 else 1
				local way = -g.across * (s * math.cos(g.open)) + g.out * -math.sin(g.open)
				local hinge = foot + g.across * (s * D.Hole) - g.out * 0.06
				stand(link, hinge + way * (D.Hole / 2), way, D.Hole, D.High)
			end
			local wide = math.min(1, math.sin(math.min(g.open, math.pi / 2)) * 1.1)
			for i, link in mists do
				stand(link, foot + UP * 0.3 - g.out * (0.03 * i), g.across * (if i == 2 then -1 else 1), D.Hole * 2 * 0.96, D.Spring)
				link.beam.TextureLength = 1.4
				link.beam:SetTextureOffset((now * (0.16 + 0.12 * i) + 0.4 * i) % 1)
				link.beam.Transparency = NumberSequence.new(1 - D.Mist * wide)
			end
			return true
		end,
		done = function()
			kit.giveAll(all)
			g.over = true
			if gates[g.target] == g then gates[g.target] = nil end
			kit.release(row)
		end,
	})
	-- what shines out of it over the grass, as far as it stands open
	onGround("StrikeGlow", D.Glow, if kit.isNight() then 0.8 else 0.25, 0.8, 0.02, g.foot - g.out * 1.6, UP, function(_: number): number?
		return if g.over then nil else 1.2 + 3.4 * math.min(1, g.open)
	end, function(_: number): number return 1 - 0.55 * math.min(1, g.open) * g.up end, g.across, 1.3)
end

---------------------------------------------------------------------------
-- The shade: knocked out of the body, dragged backwards, taken
---------------------------------------------------------------------------
local function take(row: any, g: Gate, info: HitInfo, root: BasePart, much: number)
	local T = row.Shade
	local q = kit.host.level()
	local links = {}
	for i = 1, T.Copies[q] do links[i] = kit.takeLink(kit.image("DeathShade"), dull(T.Tint, T.Night), if kit.isNight() then T.Emission[2] else T.Emission[1], 0.6 - 0.1 * i, 1) end
	local threads = {}
	for i = 1, T.Threads[q] do threads[i] = kit.takeLink(kit.image("DeathWisp"), dull(T.Tint, T.Night), if kit.isNight() then T.Emission[2] else T.Emission[1], 0.3, 8) end
	local t0 = os.clock()
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[g] = b end
	local from = root.Position
	-- the picture looks to its left: towards the one it was torn out of
	local camera = workspace.CurrentCamera
	local flip = camera ~= nil and g.out:Dot(camera.CFrame.RightVector) < 0
	local slammed = false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > T.Out + T.Fades + 0.5 then return false end
			if root:IsDescendantOf(workspace) and t < T.Holds then from = root.Position end
			local goal = g.foot + UP * 3
			-- a jerk out of the body, a moment in which it holds on, then it is gone
			local function where(k: number): number
				local u = math.clamp(k / T.Out, 0, 1)
				return 0.26 * smooth(u / 0.22) + 0.74 * math.max(0, (u - 0.35) / 0.65) ^ 2.4
			end
			for i, link in links do
				local k = t - 0.08 * (i - 1)
				local u = where(k)
				if k <= 0 or u >= 1 then
					link.beam.Enabled = false
					continue
				end
				local at = from:Lerp(goal, u) + UP * (0.5 * math.sin(math.min(1, u * 1.3) * math.pi))
				local tall = T.High * lerp(1, 0.72, u)
				local sway = g.out * (0.7 * smooth(u * 3) * (1 - u)) -- its head is dragged first
				local up = UP * (tall / 2)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(at + up + sway, unit(-up - sway, -UP), g.across), CFrame.fromMatrix(at - up - sway * 0.5, unit(-up - sway, -UP), g.across)
				link.beam.FaceCamera = true
				link.beam.Width0, link.beam.Width1 = (if flip then -1 else 1) * tall / 2, (if flip then -1 else 1) * tall / 2
				link.beam.Transparency = NumberSequence.new(math.clamp(1 - (1 - T.Alpha) * (if i == 1 then 1 else 0.4) * smooth(k / 0.05), 0, 1))
				link.beam.Enabled = true
			end
			local u = where(t)
			local tail = smooth((t - T.Out * 0.75) / (T.Out * 0.4))
			for i, link in threads do
				local s = (i - 0.5) / #threads * 2 - 1
				local a = from + g.across * (0.5 * s) + UP * (1.3 * math.sin(i * 2.1))
				local z = from:Lerp(goal, u) + g.across * (0.35 * s) + UP * (0.9 * math.sin(i * 1.7))
				a = a:Lerp(z, tail)
				local way = z - a
				if way.Magnitude < 0.2 then
					link.beam.Enabled = false
					continue
				end
				local x = way.Unit
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(z, x, StrikeHeavy.aside(x))
				link.beam.CurveSize0, link.beam.CurveSize1 = way.Magnitude * 0.35, way.Magnitude * 0.35
				link.beam.FaceCamera = true
				link.beam.Width0, link.beam.Width1 = 0.9, 1.7
				link.beam.TextureLength = 0.6
				link.beam:SetTextureOffset((i * 0.31 - 2.4 * t) % 1)
				link.beam.Transparency = NumberSequence.new(0.1 + 0.9 * tail)
				link.beam.Enabled = true
			end
			if b then
				b.dark = much * smooth(t / 0.18) * (1 - smooth((t - T.Out - 0.12) / T.Fades))
				grade()
			end
			if not slammed and t >= T.Out then
				slammed = true
				g.want, g.pace = 0, row.Door.Slams
				after(row.Door.Shuts, function()
					g.slam, g.jolt, g.open = os.clock(), 1, 0
					kit.burst(row, { "Dust", "Cold" }, g.foot + UP * 0.4 - g.out * 0.4, unit(UP - g.out, UP), Vector3.zero, 1.5, 1)
					g.touch = help.touch("Bless", g.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) or g.touch
				end)
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			kit.giveAll(threads)
			if b then
				shades[g] = nil
				grade()
			end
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
		local D = row.Door
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local g = gates[info.target]
		if g and (g.over or g.taken or ((root.Position - g.foot) * FLAT).Magnitude > row.Rejoin) then g = nil :: any end
		if not g then
			if not kit.claim(row) then return end
			local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
			local under = help.groundUnder(root.Position + away * D.Behind + UP * 2, ignore)
			-- it faces them, turned a little to the one who looks on, so that it is never seen on its edge
			local out = away
			local camera = workspace.CurrentCamera
			local eye = if camera then unit((under - camera.CFrame.Position) * FLAT, away) else away
			local turn = math.atan2(away:Cross(eye).Y, away:Dot(eye))
			if turn > math.pi / 2 then turn -= math.pi elseif turn < -math.pi / 2 then turn += math.pi end
			out = CFrame.fromAxisAngle(UP, math.clamp(turn, -D.Turns, D.Turns)):VectorToWorldSpace(away)
			local made: Gate = { target = info.target, foot = under, across = UP:Cross(out).Unit, out = out, hits = 0, last = now, open = 0, want = 0, pace = D.Pace, up = 0, taken = nil, slam = nil, over = false, jolt = 0, touch = nil }
			g = made
			gates[info.target] = made
			raise(row, made)
			kit.burst(row, { "Dust" }, under + UP * 0.3, UP, Vector3.zero, 1, 1)
		end
		g.hits += 1
		g.last = now
		g.jolt = 0.6
		local _, along = cutOf(info)
		kit.burst(row, { "Cold" }, info.position, unit(away + along * 0.4, UP), Vector3.zero, if big then 1.5 else 0.5 + 0.2 * g.hits, 1)
		if big then
			g.taken = now
			g.want, g.pace = D.Open[4], D.Pace * 1.4
			g.last = now + 5 -- it waits for nothing any more
			take(row, g, info, root, share(row, root.Position, info))
		else
			g.want = D.Open[math.min(3, g.hits)]
		end
	end,
}

function StrikeDeath.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeDeath.stats(): { gates: number }
	local n = 0
	for _ in gates do n += 1 end
	return { gates = n }
end

function StrikeDeath.stop()
	table.clear(gates)
end

return StrikeDeath
